-- Bull Rush as every client sees it (Utils/bullRushFx): the charge's ribbons, bow wave and dust, the heap piled on the
-- horns (each body of it drawn where the charge is, Bodies.Drive, since the charge outruns the crowd's
-- packets), the skid as it brakes, and its end: the heap thrown into its clump as the charger roars, or crushed in the
-- slam against a wall or a boss. The caster's own client runs their body (Steer: the charge goes where the camera
-- looks, turning only so fast, on BullRushCore's pace; pressed again, it skids to a stop and roars) and draws the
-- charge ahead of the server's word, its slam against a wall too. Every client leans the body head down
-- (BodyPoseController.Stance) and turns it the way it runs, never where it aims (Ahead), until its roar is over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local bullRushFx = require(script.Parent.Parent.Parent.Parent.Utils.bullRushFx)
local BullRushCore = require(ReplicatedStorage.GlobalShared.Core.BullRushCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Steer = require(script.Parent.Parent.Steer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities
local ClientNetworkAbilities = Network.Client.Abilities

local RushTune = BullRushCore.Tune
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The charge's stance: the chest thrown forward, the torso sunk, the head kept up enough to see (radians, studs).
	-- Braking, the body sits back on its heels (BRAKE_*). Run out, the horns throw the heap and the charger roars: the
	-- chest whipped back and the head up (TOSS_*) for ROAR_SECONDS, BodyPoseController's roar on top. Stopped by a
	-- wall or a boss, the body is thrown back off it (RECOIL_*) for RECOIL_SECONDS.
	CHARGE_CHEST = -0.62,
	CHARGE_DROP = 0.3,
	CHARGE_NOD = 0.2,
	BRAKE_CHEST = 0.16,
	BRAKE_DROP = 0.55,
	BRAKE_NOD = 0.05,
	TOSS_CHEST = 0.34,
	TOSS_NOD = 0.42,
	ROAR_SECONDS = 0.75,
	RECOIL_CHEST = 0.5,
	RECOIL_DROP = 0.2,
	RECOIL_NOD = 0.3,
	RECOIL_SECONDS = 0.45,
	-- The caster's view: the lens opened START_FOV wider through the charge (easing there over START_FOV_SECONDS) and
	-- closed over END_FOV_SECONDS as it ends, a rumble every RUMBLE_EVERY seconds of it, a jolt
	-- and a buzz for each volley of bodies taken, and the end's shake (the roar's, or a slam's against a wall or a
	-- boss), felt by every view within DUMP_REACH of it.
	START_FOV = 10,
	START_FOV_SECONDS = 0.3,
	RUMBLE = 0.7,
	RUMBLE_EVERY = 0.16,
	RUMBLE_SECONDS = 0.22,
	GORE_SHAKE = 1.1,
	GORE_SECONDS = 0.18,
	GORE_BUZZ = 0.35,
	DUMP_SHAKE = 3.2,
	HARD_SHAKE = 4.4,
	DUMP_SECONDS = 0.5,
	HARD_SECONDS = 0.65,
	DUMP_NEAR = 16,
	DUMP_REACH = 110,
	END_FOV_SECONDS = 0.18,
	DUMP_BUZZ = 0.8,
	HARD_BUZZ = 1,
	END_BUZZ_SECONDS = 0.25,
	-- What the end kills is thrown up and out of a blast this far under its shockwave.
	BLAST_UNDER = 2,
	-- The caster's client stops running the body this long after its own count of the charge, with no word of its end.
	END_GRACE = 0.3,
	-- A crosshair point nearer the body than this (flat) steers by the camera's way instead: so near, the way to it
	-- swings wildly.
	AIM_NEAR = 3,
	-- A body is brought onto the heap from where it stood over CATCH_SECONDS, and flies from the heap to its place in
	-- the clump over the dump (BullRushCore's DUMP_SECONDS), THROW_RISE studs up at the top, tumbling THROW_TURNS; a
	-- slam crushes it there in SLAM_SECONDS, CRUSH_RISE up.
	CATCH_SECONDS = 0.14,
	THROW_RISE = 4.5,
	THROW_TURNS = 1,
	CRUSH_RISE = 1,
	-- A volley of bodies taken draws at most this many bursts on the horns.
	GORE_MOST = 3,
	-- A charge whose end never came is dropped this long past its time.
	LOST_SECONDS = 2,
	-- The local body moving slower than this (studs a second) has met something; the floor under it is looked for this
	-- far down. Running into a wall it is to slam, it stops running STOP_SECONDS short of it: it slides about a stud
	-- to a stop at full speed (measured), so it comes to rest against the wall.
	WAY_SPEED = 4,
	STOP_SECONDS = 0.025,
	FLOOR_DOWN = 60,
})

-- How a charge ends, as the server tells it: the clump's middle, the way it ran, why (BullRushCore's END_ values), and
-- its shockwave's middle and reach (0: gone with nothing dealt).
type TEnding = {
	Clump: Vector3,
	Way: Vector3,
	Cause: number,
	ShockAt: Vector3,
	ShockRadius: number,
}

-- A charge this client draws: its caster, the bodies of its heap in the order they ride (by their ids, with the frame
-- each was drawn at and the os.clock it was caught), when it should be over, and its dump once it has ended.
type TCharge = {
	CasterId: number,
	Model: Model,
	-- Its caster's root, which the cues that ride the body play on.
	Root: BasePart,
	HalfWidth: number,
	Size: number,
	Heap: { number },
	From: { [number]: CFrame },
	CaughtAt: { [number]: number },
	OverAt: number,
	-- The os.clock it starts to brake, and whether its body has sat back for it.
	BrakeAt: number,
	IsBraking: boolean,
	-- Its end: the os.clock the heap was thrown, how long it flies and how high, the clump's middle, and where each
	-- body was as it left the heap.
	ThrownAt: number?,
	ThrowSeconds: number,
	ThrowRise: number,
	Clump: Vector3,
	Left: { [number]: CFrame },
	-- The os.clock its caster's roar (or recoil) ends and their body is given back.
	TossUntil: number,
	-- An end told ahead of its landing (a wall the charge has yet to reach), and the os.clock it lands by.
	Ending: TEnding?,
	EndAt: number,
}

local BullRush = {}

local charges: { [number]: TCharge } = {}
-- The local player's own charge: their root, the flat way it runs now, its full pace over their walk, the GameClock it
-- began, how long it lasts by its own count and the seconds it brakes over before, when the view next rumbles, and
-- whether it has claimed the wall ahead (it runs straight on at it from then) and whether its slam is on its way (it
-- runs on into the wall until STOP_SECONDS before it).
local own: {
	Root: BasePart,
	Way: Vector3,
	Pace: number,
	StartAt: number,
	Seconds: number,
	BrakeSeconds: number,
	NextRumbleAt: number,
	HasClaimed: boolean,
	IsSlamming: boolean,
}? =
	nil
-- The keys have the local body back, still turned the way it charged until its roar is over (drop).
-- The flat way from the local body to what the crosshair is over (Local.AimPoint), or the camera's when the point is
-- under the body or there is none; zero when neither has a flat way.
local function aimWay(): Vector3
	local character = Local.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local aimPoint = Local.AimPoint
	if root and root:IsA("BasePart") and aimPoint then
		local point = aimPoint(root)
		local toAim = Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z)
		if toAim.Magnitude > Tune.AIM_NEAR then return toAim end
	end
	local look = Workspace.CurrentCamera.CFrame.LookVector
	return Vector3.new(look.X, 0, look.Z)
end

-- The floor under (x, z) where the local player plays, looked for down from `fromY`.
local function floorY(x: number, z: number, fromY: number): number?
	local sight = Local.Sight
	local hit = if sight then sight(Vector3.new(x, fromY, z), -UP * Tune.FLOOR_DOWN) else nil
	return if hit then hit.Position.Y else nil
end

-- The local body's velocity across the floor.
local function flatVelocity(root: BasePart): Vector3
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z)
end

-- The seconds until the local body meets a wall it reaches within `seconds`, or nil: as the server looks for one
-- (BullRushCore.WallAhead) but from where the body really is, the front of the heap drawn on its horns meeting it.
local function wallAhead(root: BasePart, seconds: number): number?
	local sight = Local.Sight
	local charge = charges[Local.Id]
	if not sight or not charge then return nil end
	local velocity = flatVelocity(root)
	local speed = velocity.Magnitude
	if speed <= Tune.WAY_SPEED then return nil end
	local position = root.Position
	local feetY = floorY(position.X, position.Z, position.Y)
	-- In the air (a jump, a ledge): nothing to run into yet.
	if not feetY then return nil end
	local way = velocity / speed
	local feet = Vector3.new(position.X, feetY, position.Z)
	local front = BullRushCore.WallReach(#charge.Heap, charge.HalfWidth, charge.Size)
	local wallAt = BullRushCore.WallAhead(feet, way, front + speed * seconds, sight, floorY)
	return if wallAt then BullRushCore.ContactSeconds(feet, way, wallAt, front, speed) else nil
end

-- How far ahead the local charge claims a wall: far enough that the server's grant is back in time to throw the slam
-- so it lands BUMP_LEAD before the body gets there. GetNetworkPing is the round trip.
local function lookSeconds(): number
	local trip = math.min(Players.LocalPlayer:GetNetworkPing(), RushTune.PROBE_LATEST)
	local seconds = trip + RushTune.SLAM_SECONDS + RushTune.BUMP_LEAD + RushTune.LOOK_MARGIN
	return math.clamp(seconds, RushTune.LOOK_LEAST, RushTune.LOOK_MOST)
end

local function stopOwn()
	local mine = own
	if not mine then return end
	own = nil
	Steer.Run(nil)
	Steer.Hold(mine.Way)
	fovPunch.Hold("BullRush", 0, Tune.END_FOV_SECONDS)
end

-- Body `enemyId` of `charge` as it is drawn now: brought onto the heap, riding it, or flying to the clump; nil once
-- the charge has let it go.
local function driven(charge: TCharge, enemyId: number): CFrame?
	if charges[charge.CasterId] ~= charge then return nil end
	local index = table.find(charge.Heap, enemyId)
	if not index then return nil end
	local now = os.clock()
	local feet, way = bullRushFx.Frame(charge.CasterId)
	local riding = if feet and way
		then bullRushFx.HeapFrame(index, feet, way, charge.HalfWidth, charge.Size, now)
		else nil

	local thrownAt = charge.ThrownAt
	if thrownAt then
		local left = charge.Left[enemyId]
		if not left then
			left = riding or charge.From[enemyId]
			charge.Left[enemyId] = left
		end
		local share = (now - thrownAt) / charge.ThrowSeconds
		if share >= 1 then return nil end
		local x, z = BullRushCore.ClumpSpot(index)
		local to = charge.Clump + Vector3.new(x, 0, z)
		local at = left.Position:Lerp(to, share) + UP * (4 * charge.ThrowRise * share * (1 - share))
		return CFrame.new(at) * left.Rotation * CFrame.Angles(-share * Tune.THROW_TURNS * 2 * math.pi, 0, 0)
	end
	if not riding then return nil end

	local share = (now - charge.CaughtAt[enemyId]) / Tune.CATCH_SECONDS
	if share >= 1 then return riding end
	return charge.From[enemyId]:Lerp(riding, share * share * (3 - 2 * share))
end

local function begin(casterId: number, way: Vector3, seconds: number, halfWidth: number, size: number)
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not model or not root or not root:IsA("BasePart") then return end
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("Torso")
	bullRushFx.Start(
		casterId,
		root,
		if head and head:IsA("BasePart") then head else nil,
		if torso and torso:IsA("BasePart") then torso else nil,
		way,
		halfWidth,
		size
	)
	-- Head down and square on its run, every client's picture of the body.
	BodyPoseController.Stance(model, Tune.CHARGE_CHEST, Tune.CHARGE_DROP, Tune.CHARGE_NOD)
	BodyPoseController.Ahead(model, true)
	local clock = os.clock()
	charges[casterId] = {
		CasterId = casterId,
		Model = model,
		Root = root,
		HalfWidth = halfWidth,
		Size = size,
		Heap = {},
		From = {},
		CaughtAt = {},
		OverAt = clock + seconds + RushTune.DUMP_SECONDS + Tune.LOST_SECONDS,
		BrakeAt = clock + seconds - RushTune.BRAKE_SECONDS,
		IsBraking = false,
		ThrownAt = nil,
		ThrowSeconds = RushTune.DUMP_SECONDS,
		ThrowRise = Tune.THROW_RISE,
		Clump = root.Position,
		Left = {},
		TossUntil = math.huge,
		Ending = nil,
		EndAt = math.huge,
	}
	Cues.PlayOnPart("BullRushCharge", root)
end

local function drop(casterId: number)
	local charge = charges[casterId]
	if not charge then return end
	charges[casterId] = nil
	for _, enemyId in charge.Heap do
		Bodies.Drive(enemyId, nil)
	end
	BodyPoseController.Stance(charge.Model, 0, 0, 0)
	BodyPoseController.Ahead(charge.Model, false)
	bullRushFx.Drop(casterId)
	if casterId == Local.Id and not own then Steer.Hold(nil) end
end

function BullRush.CastAhead(ability: TData.TAbility, root: BasePart, aim: Vector3)
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or Local.Id == 0 then return end
	local toAim = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
	local look = root.CFrame.LookVector
	local way = if toAim.Magnitude > 0.5 then toAim.Unit else Vector3.new(look.X, 0, look.Z).Unit
	local now = TimeCore.GameClock
	local size = if now < Local.EmpoweredUntil then Local.EmpoweredSize else 1
	local pace = (ability.Speed or 0) / math.max(humanoid.WalkSpeed, 1)
	own = {
		Root = root,
		Way = way,
		Pace = pace,
		StartAt = now,
		Seconds = ability.Duration,
		BrakeSeconds = RushTune.BRAKE_SECONDS,
		NextRumbleAt = 0,
		HasClaimed = false,
		IsSlamming = false,
	}
	Steer.Run(way, pace * BullRushCore.Pace(0, ability.Duration, RushTune.BRAKE_SECONDS))
	fovPunch.Hold("BullRush", Tune.START_FOV, Tune.START_FOV_SECONDS)
	begin(Local.Id, way, ability.Duration, BullRushCore.HalfWidth(ability, size), size)
end

-- A charge told to skid to a stop now, `seconds` before it ends: it sits back on its next step.
local function cut(charge: TCharge, seconds: number)
	local clock = os.clock()
	if charge.ThrownAt or charge.BrakeAt <= clock then return end
	charge.BrakeAt = clock
	charge.OverAt = clock + seconds + RushTune.DUMP_SECONDS + Tune.LOST_SECONDS
end

-- The second press: the charge skids to a stop and roars, ahead of the server's word (BullRushCore.Cut).
function BullRush.Recast(_: TData.TAbility, _: BasePart, _: Vector3): boolean?
	local mine = own
	if not mine then return nil end
	if mine.HasClaimed then return false end
	local age = TimeCore.GameClock - mine.StartAt
	local duration = BullRushCore.Cut(age, mine.Seconds)
	if not duration then return false end
	mine.Seconds = duration
	mine.BrakeSeconds = RushTune.CUT_BRAKE_SECONDS
	local charge = charges[Local.Id]
	if charge then cut(charge, RushTune.CUT_BRAKE_SECONDS) end
	return true
end

-- `charge` ends: its heap is thrown (or crushed, a slam) and its caster roars (or is thrown back). The local body runs
-- on into a wall it is to slam (Step stops it).
local function land(charge: TCharge, ending: TEnding)
	local casterId = charge.CasterId
	local mine = own
	if casterId == Local.Id and mine then
		if ending.Cause == BullRushCore.END_WALL then
			mine.IsSlamming = true
		else
			stopOwn()
		end
	end
	local isSlam = ending.Cause ~= BullRushCore.END_TIME
	local held = #charge.Heap
	local now = os.clock()
	local seconds = if isSlam then RushTune.SLAM_SECONDS else RushTune.DUMP_SECONDS
	charge.ThrownAt = now
	charge.ThrowSeconds = seconds
	charge.ThrowRise = if isSlam then Tune.CRUSH_RISE else Tune.THROW_RISE
	charge.Clump = ending.Clump
	bullRushFx.End(casterId, ending.Clump, held, seconds, isSlam, ending.ShockAt, ending.ShockRadius, ending.Way)
	-- Gone with nothing dealt (its caster went down): the body is given back at once.
	if ending.ShockRadius <= 0 then
		charge.TossUntil = now
		return
	end

	local model = charge.Model
	if isSlam then
		-- Thrown back off what stopped it.
		charge.TossUntil = now + Tune.RECOIL_SECONDS
		BodyPoseController.Stance(model, Tune.RECOIL_CHEST, Tune.RECOIL_DROP, Tune.RECOIL_NOD)
		return
	end
	-- The horns throw the heap and the charger roars: the chest whips back and the head up, then the body is given
	-- back (Step).
	charge.TossUntil = now + Tune.ROAR_SECONDS
	BodyPoseController.Stance(model, Tune.TOSS_CHEST, 0, Tune.TOSS_NOD)
	BodyPoseController.Roar(model, Tune.ROAR_SECONDS)
	Cues.PlayOnPart("BullRushRoar", charge.Root)
end

-- The local charge meets the wall it is to slam within `seconds`, or has stopped running (it has met something).
local function isMeeting(seconds: number): boolean
	local mine = own
	if not mine or flatVelocity(mine.Root).Magnitude <= Tune.WAY_SPEED then return true end
	local contact = wallAhead(mine.Root, seconds)
	return contact ~= nil and contact <= seconds
end

function BullRush.Step(now: number, dt: number)
	-- The local body's charge: toward what the crosshair is over (as every ability aims), turning only so fast,
	-- braking as it runs out.
	local mine = own
	if mine then
		local age = now - mine.StartAt
		if age >= mine.Seconds + Tune.END_GRACE or (mine.IsSlamming and isMeeting(Tune.STOP_SECONDS)) then
			stopOwn()
		else
			-- A wall a round trip ahead is claimed now, so the server's word is back before the body gets there; it
			-- runs straight on at it from then.
			if not mine.HasClaimed then
				local contact = wallAhead(mine.Root, lookSeconds())
				if contact then
					mine.HasClaimed = true
					ClientNetworkAbilities.BullRushWall.Fire(contact)
				end
			end
			local wanted = if mine.HasClaimed then Vector3.zero else aimWay()
			if wanted.Magnitude > 1e-3 then
				local way = mine.Way
				local turn = math.atan2(way.X * wanted.Z - way.Z * wanted.X, way.X * wanted.X + way.Z * wanted.Z)
				local step = math.sign(turn) * math.min(math.abs(turn), math.rad(RushTune.TURN_DEG) * dt)
				local cos, sin = math.cos(step), math.sin(step)
				mine.Way = Vector3.new(way.X * cos - way.Z * sin, 0, way.X * sin + way.Z * cos).Unit
			end
			Steer.Run(mine.Way, mine.Pace * BullRushCore.Pace(age, mine.Seconds, mine.BrakeSeconds))
			if now >= mine.NextRumbleAt then
				mine.NextRumbleAt = now + Tune.RUMBLE_EVERY
				CameraController.Shake(Tune.RUMBLE, Cues.SHAKE_ROUGHNESS, Tune.RUMBLE_SECONDS)
			end
		end
	end
	-- A charge sits back as it brakes, and is kept through its end and its caster's roar, then dropped; its heap is
	-- let go as it lands.
	local clock = os.clock()
	-- The local slam is thrown as long before the wall as the heap takes to crush there, so it lands BUMP_LEAD before
	-- the body meets it.
	local throwLead = RushTune.SLAM_SECONDS + RushTune.BUMP_LEAD
	for casterId, charge in charges do
		local ending = charge.Ending
		if ending and (clock >= charge.EndAt or (casterId == Local.Id and isMeeting(throwLead))) then
			charge.Ending = nil
			land(charge, ending)
		elseif clock >= charge.TossUntil or clock >= charge.OverAt then
			drop(casterId)
		elseif not charge.IsBraking and not charge.ThrownAt and clock >= charge.BrakeAt then
			charge.IsBraking = true
			BodyPoseController.Stance(charge.Model, Tune.BRAKE_CHEST, Tune.BRAKE_DROP, Tune.BRAKE_NOD)
			bullRushFx.Brake(casterId)
			Cues.PlayOnPart("BullRushBrake", charge.Root)
		end
	end
	bullRushFx.Step(dt, TimeCore.TimeScale)
end

function BullRush.SelfRemoving()
	own = nil
	Steer.Run(nil)
	if Local.Id ~= 0 then drop(Local.Id) end
end

-- A charge's end has landed: what it kills is thrown up and out of it, and every view near it shakes.
bullRushFx.OnLanded = function(casterId: number, at: Vector3, radius: number, isSlam: boolean)
	blasts.Add(at - UP * Tune.BLAST_UNDER, radius + Tune.BLAST_UNDER)
	Cues.Play(if isSlam then "BullRushCrash" else "BullRushDump", at)
	Cues.ShakeBy(
		at,
		if isSlam then Tune.HARD_SHAKE else Tune.DUMP_SHAKE,
		if isSlam then Tune.HARD_SECONDS else Tune.DUMP_SECONDS,
		Tune.DUMP_NEAR,
		Tune.DUMP_REACH
	)
	if casterId ~= Local.Id then return end
	fovPunch.Hold("BullRush", 0, Tune.END_FOV_SECONDS)
	GamepadController.Rumble(if isSlam then Tune.HARD_BUZZ else Tune.DUMP_BUZZ, Tune.END_BUZZ_SECONDS)
end

ServerNetworkAbilities.BullRushStarted.On(
	function(casterId: number, way: Vector3, seconds: number, halfWidth: number, size: number)
		-- The caster drew their own as they pressed.
		if casterId == Local.Id and charges[casterId] then return end
		begin(casterId, way, seconds, halfWidth, size)
	end
)

-- The caster cut it short (the caster's own client did as they pressed).
ServerNetworkAbilities.BullRushBraking.On(function(casterId: number, seconds: number)
	local charge = charges[casterId]
	if charge then cut(charge, seconds) end
end)

-- Only the bodies this client draws: the rest it was never shown.
ServerNetworkAbilities.BullRushCaught.On(function(casterId: number, enemyIds: { number })
	local charge = charges[casterId]
	if not charge or charge.ThrownAt then return end
	local _, way = bullRushFx.Frame(casterId)
	local now = os.clock()
	local drawn = 0
	local heardAt: Vector3? = nil
	for _, enemyId in enemyIds do
		local at = Bodies.GetCFrame(enemyId)
		if not at or table.find(charge.Heap, enemyId) then continue end
		charge.Heap[#charge.Heap + 1] = enemyId
		charge.From[enemyId] = at
		charge.CaughtAt[enemyId] = now
		Bodies.Drive(enemyId, function()
			return driven(charge, enemyId)
		end)
		heardAt = heardAt or at.Position
		if drawn >= Tune.GORE_MOST or not way then continue end
		drawn += 1
		bullRushFx.Gore(at.Position + UP * 2.5, way)
	end

	if not heardAt then return end
	Cues.Play("BullRushGore", heardAt)
	if casterId ~= Local.Id then return end
	CameraController.Shake(Tune.GORE_SHAKE, Cues.SHAKE_ROUGHNESS, Tune.GORE_SECONDS)
	GamepadController.Rumble(Tune.GORE_BUZZ, Tune.GORE_SECONDS)
end)

-- A wall the charge has yet to reach is slammed as it gets there: on the caster's own client as their body does, on the
-- others when the server says.
ServerNetworkAbilities.BullRushEnded.On(
	function(
		casterId: number,
		clump: Vector3,
		way: Vector3,
		_: number,
		cause: number,
		shockAt: Vector3,
		shockRadius: number,
		landsIn: number
	)
		local charge = charges[casterId]
		if not charge or charge.ThrownAt then
			if casterId == Local.Id then stopOwn() end
			return
		end
		local ending: TEnding =
			{ Clump = clump, Way = way, Cause = cause, ShockAt = shockAt, ShockRadius = shockRadius }
		local isOwnWall = casterId == Local.Id and own ~= nil and cause == BullRushCore.END_WALL
		local throwIn = landsIn - RushTune.SLAM_SECONDS - RushTune.BUMP_LEAD
		if throwIn <= 0 and not isOwnWall then
			land(charge, ending)
			return
		end

		charge.Ending = ending
		charge.EndAt = os.clock() + (if isOwnWall then RushTune.LOOK_MOST else throwIn)
		charge.OverAt = math.max(charge.OverAt, charge.EndAt + RushTune.SLAM_SECONDS + Tune.LOST_SECONDS)
	end
)

-- A body of a heap that died leaves it, and the rest close up as the server's do.
Bodies.Killed:Connect(function(instanceId: number)
	for _, charge in charges do
		local index = table.find(charge.Heap, instanceId)
		if not index or charge.ThrownAt then continue end
		table.remove(charge.Heap, index)
		charge.From[instanceId] = nil
		charge.CaughtAt[instanceId] = nil
	end
end)

return BullRush :: Types.TKind
