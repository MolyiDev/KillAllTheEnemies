-- Midnight Ride as every client sees it (Utils/rideFx), and the broom ridden by every body whose Movement look is Broom
-- Ride (EquipmentWearController.MovementOf, the server's word); a caster riding none is lent one for the ride (an
-- ability borrows its part: PlanCosmetics.md). The broom is drawn only: a body up and shown has it under her, a body that goes
-- down throws it, and her next body calls it back. The caster's own client flies her body through the ride: lifted off
-- the floor as the broom climbs, then on at the ability's Speed, steered toward where the camera looks (WitchCore.Steer: eased, never swung past it) and held HEIGHT over the floor under it,
-- brought down over its last DISMOUNT seconds; the server follows the root. Her abilities' empowerment (Potion Toss
-- free, quick and doubled) is the caster's to keep. Heard: the ride's loop (RideFly) on the rider; on foot, the broom's
-- hover (BroomHover, a loop in place of her hushed steps, its level and pitch following her speed).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local rideFx = require(script.Parent.Parent.Parent.Parent.Utils.rideFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Steer = require(script.Parent.Parent.Steer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local RideTune = WitchCore.Ride
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local EMPOWERED_KINDS = table.freeze({ PotionToss = true })

local Tune = table.freeze({
	-- Who rides a broom, and on which body, is looked at this often (real seconds); a body going down is seen the
	-- frame it does.
	WEAR_EVERY = 0.25,
	-- A broom lent for a ride (to a caster riding none) stays this long past the ride, so it is seen landing.
	LEND_SECONDS = 1.5,
	-- The rider's stance: leaning into the flight, head up; landing, she sits up for a moment.
	RIDE_CHEST = -0.3,
	RIDE_NOD = 0.25,
	LAND_CHEST = 0.15,
	LAND_SECONDS = 0.35,
	-- The caster's lens: opened RIDE_FOV wider through the ride (eased there over RIDE_FOV_SECONDS), closed as she
	-- lands; the pad's buzz as she goes up and as she lands.
	RIDE_FOV = 9,
	RIDE_FOV_SECONDS = 0.5,
	LAND_FOV_SECONDS = 0.25,
	MOUNT_BUZZ = 0.5,
	MOUNT_BUZZ_SECONDS = 0.18,
	LAND_BUZZ = 0.4,
	LAND_BUZZ_SECONDS = 0.15,
	-- The floor under the broom is looked for this far down; height is held by a pull of CLIMB_PULL a second on what
	-- is left to climb (at most WitchCore's CLIMB), the mount's eased in.
	FLOOR_LOOK = 120,
	CLIMB_PULL = 5,
	-- Through the mount she goes on at this share of the ride's speed, coming up to it; brought down, at LAND_PACE.
	MOUNT_PACE = 0.25,
	LAND_PACE = 0.45,
	-- The first pass shakes the views near where she took off.
	WAVE_SHAKE = 1.2,
	WAVE_SHAKE_SECONDS = 0.3,
	WAVE_NEAR = 20,
	WAVE_REACH = 120,
	-- The first pass reaching the local player: a breath of the lens.
	HEALED_FOV = 2.5,
	HEALED_FOV_RETURN = 0.35,
	-- The ride's loop fades out over this as she lands.
	FLY_FADE = 0.4,
	-- The hover on foot: at its level (the bank's Volume) from HOVER_FULL studs a second, silent standing; its pitch
	-- HOVER_PITCH_LOW to HOVER_PITCH_HIGH with it; eased up over HOVER_RISE seconds, down over HOVER_FALL.
	HOVER_FULL = 16,
	HOVER_PITCH_LOW = 0.9,
	HOVER_PITCH_HIGH = 1.1,
	HOVER_RISE = 0.15,
	HOVER_FALL = 0.4,
})

local MidnightRide = {}

-- The local player's own ride: the GameClock it began, its ability, the flat way the broom heads, where the root
-- stands over the floor, the walk speed the body had, and whether the first pass has gone.
local own: {
	StartAt: number,
	Ability: TData.TAbility,
	Heading: Vector3,
	Stand: number,
	Walk: number,
	HasWaved: boolean,
}? =
	nil
-- The riders by character model, and the os.clock a landing's stance is given back.
local riding: { [Model]: true } = {}
local landsAt: { [Model]: number } = {}
-- When the wearers are next looked at, and the os.clock of the last step (the step itself is handed the match's time).
local lookAt = 0
local steppedAt = os.clock()
-- Every rider's body as last looked at (its Humanoid, to see it go down) and whether it went down, and the os.clock
-- until which a broom lent for a ride (mount) is kept.
type TWearer = { Character: Model?, Humanoid: Humanoid?, IsDown: boolean }
local wearers: { [Player]: TWearer } = {}
local seen: { [Player]: true } = {}
local lentUntil: { [Player]: number } = {}
-- Each rider's flight loop, by character model.
local flights: { [Model]: Sound } = {}
-- Each Witch's broom as heard on foot: its hover loop (under the broom part it is on), how far in it is (0 standing, 1
-- at HOVER_FULL) and the share last written to it, and the hover's own Volume.
type THeard = {
	Hover: Sound?,
	Body: BasePart?,
	Base: number,
	Share: number,
	Written: number,
}
local HEARD_STUB: THeard = table.freeze({
	Hover = nil,
	Body = nil,
	Base = 0,
	Share = 0,
	Written = -1,
})
-- The hover's level and pitch are written only when its share moves this much (an engine write a Witch a frame).
local HOVER_WRITE_STEP = 0.002
local heard: { [Player]: THeard } = {}

-- Up and drawn: not down, not hidden (a revived body is built from its pile before it shows), and not held in a clip's
-- pose (a lobby drop pod's seat: the broom waits for it out of the pod).
local function isUp(character: Model?, humanoid: Humanoid?): boolean
	if not character or not character.Parent or not humanoid or humanoid.Health <= 0 then return false end
	if BodyPoseController.IsHeld(character) then return false end
	local torso = character:FindFirstChild("Torso")
	return torso ~= nil and torso:IsA("BasePart") and torso.Transparency < 0.99
end

-- Every body whose movement is Broom Ride rides one, and a caster lent one keeps it through the ride.
local function lookAtWearers()
	table.clear(seen)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local isLent = (lentUntil[player] or 0) > now
		if not isLent then lentUntil[player] = nil end
		if EquipmentWearController.MovementOf(player) ~= "BroomRide" and not isLent then continue end
		seen[player] = true
		local character = player.Character
		local wearer = wearers[player]
		if not wearer or wearer.Character ~= character then
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			wearer = { Character = character, Humanoid = humanoid, IsDown = false }
			wearers[player] = wearer
		end
		local current = wearer :: TWearer
		rideFx.Wear(player, if isUp(character, current.Humanoid) then character else nil)
	end
	for player in wearers do
		if seen[player] then continue end
		wearers[player] = nil
		rideFx.Unwear(player)
	end
end

-- A Witch's body going down throws her broom the frame it does.
local function lookForDowns()
	for player, wearer in wearers do
		local humanoid = wearer.Humanoid
		if wearer.IsDown or not humanoid or humanoid.Health > 0 then continue end
		wearer.IsDown = true
		rideFx.Throw(player)
	end
end

local function mount(model: Model, seconds: number)
	riding[model] = true
	local player = Players:GetPlayerFromCharacter(model)
	if player and not wearers[player] then
		lentUntil[player] = os.clock() + seconds + Tune.LEND_SECONDS
		rideFx.Wear(player, model)
	end
	rideFx.Mount(model, seconds)
	BodyPoseController.Stance(model, Tune.RIDE_CHEST, 0, Tune.RIDE_NOD)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	Cues.PlayOnPart("RideRise", root)
	local old = flights[model]
	if old then old:Destroy() end
	flights[model] = Cues.Loop("RideFly", root)
end

local function dismount(model: Model)
	if not riding[model] then return end
	riding[model] = nil
	rideFx.Dismount(model)
	BodyPoseController.Stance(model, Tune.LAND_CHEST, 0, 0)
	landsAt[model] = os.clock() + Tune.LAND_SECONDS
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then Cues.PlayOnPart("RideLand", root) end
	local flight = flights[model]
	flights[model] = nil
	if flight then Cues.FadeOut(flight, Tune.FLY_FADE) end
end

-- The floor's height under `position`, or nil over none.
local function floorUnder(position: Vector3): number?
	local sight = Local.Sight
	if not sight then return nil end
	local result = sight(position, -UP * Tune.FLOOR_LOOK)
	return if result then result.Position.Y else nil
end

local function endOwn()
	if not own then return end
	own = nil
	Steer.Run(nil)
	fovPunch.Hold("MidnightRide", 0, Tune.LAND_FOV_SECONDS)
	GamepadController.Rumble(Tune.LAND_BUZZ, Tune.LAND_BUZZ_SECONDS)
end

-- One frame of the local ride: on along the broom's heading, steered toward the camera's look, held over the floor.
local function flyOwn(now: number, dt: number)
	local mine = own
	if not mine then return end
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not humanoid or not root or humanoid.Health <= 0 then
		endOwn()
		return
	end

	local age = now - mine.StartAt
	local ride = RideTune.MOUNT + mine.Ability.Duration
	if age >= ride then
		endOwn()
		return
	end

	local look = Workspace.CurrentCamera.CFrame.LookVector * FLAT
	if look.Magnitude > 1e-3 then mine.Heading = WitchCore.Steer(mine.Heading, look.Unit, dt) end
	local landing = ride - RideTune.DISMOUNT
	local pace = if age < RideTune.MOUNT
		then Tune.MOUNT_PACE + (1 - Tune.MOUNT_PACE) * (age / RideTune.MOUNT)
		elseif age > landing then Tune.LAND_PACE
		else 1
	local speed = (mine.Ability.Speed or 30) * pace
	Steer.Run(mine.Heading, speed / math.max(mine.Walk, 1))

	-- Up to its height through the mount (eased), held there, then down onto the floor.
	local position = root.Position
	local floor = floorUnder(position)
	local height = if age < RideTune.MOUNT
		then RideTune.HEIGHT * (1 - (1 - age / RideTune.MOUNT) ^ 2)
		elseif age > landing then 0
		else RideTune.HEIGHT
	local climb = 0
	if floor then
		local wanted = floor + mine.Stand + height
		climb = math.clamp((wanted - position.Y) * Tune.CLIMB_PULL, -RideTune.CLIMB, RideTune.CLIMB)
	end
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, climb * TimeCore.TimeScale, velocity.Z)

	if not mine.HasWaved and age >= RideTune.MOUNT then
		mine.HasWaved = true
		GamepadController.Rumble(Tune.MOUNT_BUZZ, Tune.MOUNT_BUZZ_SECONDS)
	end
end

function MidnightRide.CastAhead(ability: TData.TAbility, root: BasePart, _: Vector3)
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or Local.Id == 0 then return end
	local now = TimeCore.GameClock
	local seconds = RideTune.MOUNT + ability.Duration
	local look = root.CFrame.LookVector * FLAT
	local floor = floorUnder(root.Position)
	own = {
		StartAt = now,
		Ability = ability,
		Heading = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis,
		Stand = if floor then math.max(root.Position.Y - floor, 2) else 3,
		Walk = humanoid.WalkSpeed,
		HasWaved = false,
	}
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	Local.UltimateUntil = now + seconds
	Local.UltimateSeconds = seconds
	Local.EmpoweredUntil = now + seconds
	Local.EmpoweredCooldown = ability.EmpoweredCooldown or 0
	Local.EmpoweredKinds = EMPOWERED_KINDS
	fovPunch.Hold("MidnightRide", Tune.RIDE_FOV, Tune.RIDE_FOV_SECONDS)
	GamepadController.Rumble(Tune.MOUNT_BUZZ, Tune.MOUNT_BUZZ_SECONDS)
	mount(character, ability.Duration)
end

-- One Witch's broom on foot, heard: its hover loop's level and pitch from her speed.
local function hearBroom(player: Player, dt: number)
	local body, speed = rideFx.Motion(player)
	local state = heard[player]
	if not state then
		state = table.clone(HEARD_STUB)
		heard[player] = state
	end
	-- On another broom part (or none): a fresh hover.
	if body ~= state.Body then
		if state.Hover then state.Hover:Destroy() end
		state.Hover = if body then Cues.Loop("BroomHover", body) else nil
		state.Base = if state.Hover then state.Hover.Volume else 0
		state.Body = body
		state.Share, state.Written = 0, -1
	end
	if not body then return end

	local want = math.clamp(speed / Tune.HOVER_FULL, 0, 1)
	local seconds = if want > state.Share then Tune.HOVER_RISE else Tune.HOVER_FALL
	state.Share += (want - state.Share) * (1 - math.exp(-dt / seconds))
	local hover = state.Hover
	if hover and math.abs(state.Share - state.Written) > HOVER_WRITE_STEP then
		state.Written = state.Share
		hover.Volume = state.Base * state.Share
		hover.PlaybackSpeed = Tune.HOVER_PITCH_LOW + (Tune.HOVER_PITCH_HIGH - Tune.HOVER_PITCH_LOW) * state.Share
	end
end

-- Every broom ridden heard on foot; a broom whose Witch is gone is silenced, and a flight whose body went (its loop
-- with it) forgotten.
local function hearBrooms(dt: number)
	for player in wearers do
		hearBroom(player, dt)
	end
	for player, entry in heard do
		if wearers[player] then continue end
		heard[player] = nil
		if entry.Hover then entry.Hover:Destroy() end
	end
	for model, flight in flights do
		if not flight.Parent then flights[model] = nil end
	end
end

function MidnightRide.Step(now: number, dt: number)
	flyOwn(now, dt)

	-- On real time: a body comes and goes, and the broom is drawn, while the match's time is held too. rideFx scales
	-- what it draws by the time scale itself.
	local clock = os.clock()
	local realDt = math.min(clock - steppedAt, 0.25)
	steppedAt = clock
	lookForDowns()
	hearBrooms(realDt)
	if clock >= lookAt then
		lookAt = clock + Tune.WEAR_EVERY
		lookAtWearers()
	end
	for model, at in landsAt do
		if clock < at then continue end
		landsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	rideFx.Step(realDt, TimeCore.TimeScale)
end

function MidnightRide.SelfRemoving()
	endOwn()
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
	Local.EmpoweredKinds = nil
end

ServerNetworkAbilities.RideStarted.On(function(casterId: number, seconds: number)
	-- The caster mounted as they pressed.
	if casterId == Local.Id and own then return end
	local model = Cues.ModelOf(casterId)
	if model then mount(model, seconds) end
end)

rideFx.OnSeat = function(character: Model, isSeated: boolean)
	-- One of the Animal Box's rides under them (a broom only lent, or one just changed for it) has the seat.
	if not isSeated and animalBox.IsRidden(character) then return end
	BodyPoseController.Seat(character, isSeated)
	FootstepsController.Hush(character, isSeated)
end

rideFx.OnCue = function(name: string, at: Vector3)
	Cues.Play(name, at)
end

BodyPoseController.AddSeat(rideFx.SeatPose)

rideFx.OnWave = function(at: Vector3)
	Cues.Play("RideWave", at)
	Cues.ShakeBy(at, Tune.WAVE_SHAKE, Tune.WAVE_SHAKE_SECONDS, Tune.WAVE_NEAR, Tune.WAVE_REACH)
end

ServerNetworkAbilities.RideHealed.On(function(_: number, ids: { number }, isFull: boolean)
	local roots = {}
	for _, id in ids do
		local model = Cues.ModelOf(id)
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then roots[#roots + 1] = root end
	end
	rideFx.Healed(roots, isFull)
	if not isFull then return end
	for _, root in roots do
		Cues.PlayOnPart("RideHeal", root)
		if root.Parent ~= Local.Character then continue end
		fovPunch.Punch(Tune.HEALED_FOV, Tune.HEALED_FOV_RETURN)
		GamepadController.Rumble(Tune.MOUNT_BUZZ, Tune.MOUNT_BUZZ_SECONDS)
	end
end)

ServerNetworkAbilities.RideMended.On(function(tops: { Vector3 }, isFull: boolean)
	rideFx.Mended(tops, isFull)
	if isFull and tops[1] then Cues.Play("RideHeal", tops[1]) end
end)

ServerNetworkAbilities.RideEnded.On(function(casterId: number)
	local model = Cues.ModelOf(casterId)
	if model then dismount(model) end
	if casterId ~= Local.Id then return end
	endOwn()
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
	Local.EmpoweredKinds = nil
end)

-- Looked at again on the next step, so a body sat in a pod never sits on its broom there.
BodyPoseController.HeldChanged:Connect(function()
	lookAt = 0
end)

return MidnightRide :: Types.TKind
