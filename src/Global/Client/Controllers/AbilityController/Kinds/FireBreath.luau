-- Fire Breath as every client sees it (Utils/dragonFireFx): the flame out of a caster's own mouth, or their dragon's jaws,
-- swept after where they look; the floor it leaves burning, and the bodies alight, whoever's ability lit them. The
-- caster's own is drawn from the press and steered by their camera every frame, the server told as it goes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local dragonFireFx = require(script.Parent.Parent.Parent.Parent.Utils.dragonFireFx)
local dragonWorn = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonWorn)
local springStep = require(script.Parent.Parent.Parent.Parent.Utils.springStep)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkFire = NetworkClasses.Server.DragonFire
local ClientNetworkFire = NetworkClasses.Client.DragonFire
local Breath = DragonFireCore.Breath
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The body leans into it: the chest forward, the head up (radians).
	LEAN = -0.2,
	FILL_LEAN = 0.14,
	NOD = 0.14,
	-- The caster's view: a kick as it leaves, the lens held wider, a rumble every RUMBLE_EVERY seconds, more while it is on
	-- somebody; the pad with it.
	KICK = 9,
	POSE_KICK = 1.4,
	FOV = 7,
	FOV_IN = 0.16,
	FOV_OUT = 0.3,
	START_SHAKE = 1.5,
	RUMBLE = 0.45,
	RUMBLE_EVERY = 0.13,
	BUZZ = 0.35,
	START_BUZZ = 0.7,
	-- A crosshair's point nearer than this (flat) steers by the camera's way: so near, the way to it swings wildly.
	AIM_NEAR = 4,
	-- The view this near the caster's root is in their own head: the flame leaves UNDER the eye and AHEAD of it, thin, and comes
	-- down END_LOWER under where it is dealt: the crosshair is kept clear.
	HEAD = 3,
	UNDER = 1,
	AHEAD = 0.8,
	END_LOWER = 3.2,
	-- Anywhere else it leaves the mouth of the head as it is drawn, so far under its middle and before it, and goes level to
	-- OVER more than the END_UP it is dealt at (DragonFireCore), or the front row hides it; it sags by SAG: as good as straight.
	MOUTH_UNDER = 0.24,
	MOUTH_AHEAD = 0.66,
	OVER = 1.3,
	SAG = 0.4,
	CLOSE_SAG = 0.4,
	-- The hose follows the sweep on a spring: a quick turn leaves it behind and it swings past as the turn stops.
	SWING = 15,
	SWING_DAMPING = 0.55,
	-- Another's breath follows the server's word at this rate (a second).
	EASE = 14,
	-- One never confirmed, or whose end never came, is let go this long after.
	CONFIRM = 1.2,
	LOST = 0.6,
	-- Its end's floor is looked for this often.
	FLOOR_SECONDS = 0.1,
	-- Bodies catching are heard once in this long.
	CATCH_GAP = 0.18,
	LOOP_FADE = 0.45,
	-- Over, it goes on leaving their mouth for this long as it dies.
	CARRIED = 1.1,
	-- The floor's fires are one bed, heard from the nearest of them to the caster's body: looked for this often, whole with
	-- FLOOR_WHOLE of them within FLOOR_REACH, never under FLOOR_LEAST of it, coming and going over FLOOR_FADE.
	FLOOR_LOOK = 0.3,
	FLOOR_WHOLE = 9,
	FLOOR_REACH = 45,
	FLOOR_LEAST = 0.5,
	FLOOR_FADE = 0.8,
})

type TBreath = {
	Root: BasePart,
	Head: BasePart?,
	Model: Model,
	Way: Vector3,
	Wanted: Vector3,
	-- Where it is drawn going, on its spring after Way.
	Drawn: Vector3,
	Swing: Vector3,
	HasOpened: boolean,
	Reach: number,
	Width: number,
	-- The mouth as it is this frame, and the height its flame comes down to at its reach.
	Frame: CFrame,
	EndY: number,
	LookAt: number,
	EndsAt: number,
	IsOwn: boolean,
	IsConfirmed: boolean,
	BeganAt: number,
	SentAt: number,
	RumbleAt: number,
	Sound: Sound?,
	-- It came out of a dragon's jaws.
	IsJaws: boolean,
}

local FireBreath = {}

local breaths: { [number]: TBreath } = {}
-- Over, and still burning out at the mouth.
local dying: { { CasterId: number, Breath: TBreath, Until: number } } = {}
local caughtAt = 0
local gameNow = 0

local floorBed: { Sound: Sound, Holder: Attachment, Volume: number, Share: number }? = nil
local floorLookAt = 0

local function endFloorBed()
	local bed = floorBed
	if not bed then return end
	floorBed = nil
	Cues.FadeOut(bed.Sound, Tune.FLOOR_FADE, bed.Holder)
end

-- One sound for every burning floor there is, never one a patch: it goes to the nearest, louder the more of them are about.
local function stepFloorBed(now: number)
	if now < floorLookAt then return end
	floorLookAt = now + Tune.FLOOR_LOOK
	local root = Local.Character and Local.Character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then root.Position else Workspace.CurrentCamera.CFrame.Position
	local at, count = dragonFireFx.FloorNear(from, Tune.FLOOR_REACH)
	if not at then
		endFloorBed()
		return
	end
	local bed = floorBed
	if not bed then
		local holder = Instance.new("Attachment")
		holder.Name = "FloorFireSound"
		holder.WorldPosition = at
		holder.Parent = Workspace.Terrain
		local sound = Cues.Loop("FireFloorLoop", holder)
		if not sound then
			holder:Destroy()
			return
		end
		bed = { Sound = sound, Holder = holder, Volume = sound.Volume, Share = 0 }
		sound.Volume = 0
		floorBed = bed
	end
	local one = bed :: typeof(assert(bed))
	one.Holder.WorldPosition = at
	-- In tenths, so it is told only as it changes.
	local share = math.ceil(math.clamp(count / Tune.FLOOR_WHOLE, Tune.FLOOR_LEAST, 1) * 10) / 10
	if share == one.Share then return end
	one.Share = share
	TweenService
		:Create(one.Sound, TweenInfo.new(Tune.FLOOR_FADE, Enum.EasingStyle.Sine), { Volume = one.Volume * share })
		:Play()
end

local function flatWay(toward: Vector3, otherwise: Vector3): Vector3
	local flat = Vector3.new(toward.X, 0, toward.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else otherwise
end

-- Where the local player looks, across the floor.
local function aimWay(root: BasePart, otherwise: Vector3): Vector3
	local aimPoint = Local.AimAlong
	if aimPoint then
		local toAim = (aimPoint(root) - root.Position) * Vector3.new(1, 0, 1)
		if toAim.Magnitude > Tune.AIM_NEAR then return toAim.Unit end
	end
	return flatWay(Workspace.CurrentCamera.CFrame.LookVector, otherwise)
end

local function isInHead(breath: TBreath): boolean
	if not breath.IsOwn then return false end
	return (Workspace.CurrentCamera.CFrame.Position - breath.Root.Position).Magnitude < Tune.HEAD
end

-- The mouth where the head is now, its dragon's or its own, looking down its aim.
local function aimFrame(casterId: number, breath: TBreath, isClose: boolean)
	local mouth = dragonFireFx.Mouths[casterId]
	breath.IsJaws = mouth ~= nil
	if mouth then
		breath.Reach, breath.Width = mouth.Reach, mouth.Width
		breath.Frame = mouth.Frame()
		return
	end
	local root, way = breath.Root.Position, breath.Drawn
	local head = breath.Head
	local from
	if isClose then
		from = Workspace.CurrentCamera.CFrame.Position - UP * Tune.UNDER + way * Tune.AHEAD
	elseif head then
		from = head.CFrame * Vector3.new(0, -Tune.MOUTH_UNDER, -Tune.MOUTH_AHEAD)
	else
		from = DragonFireCore.SourceOf(root, way)
	end
	if gameNow >= breath.LookAt then
		breath.LookAt = gameNow + Tune.FLOOR_SECONDS
		local ends = dragonFireFx.FloorUnder(from + way * breath.Reach, 4, 14)
		breath.EndY = if ends then ends.Y else root.Y - 3
	end
	if isClose then
		local toward = DragonFireCore.WayOf(from, way, breath.Reach, breath.EndY - Tune.END_LOWER, root.Y - 3)
		breath.Frame = CFrame.lookAt(from, from + toward)
		return
	end
	-- To the middle of what is dealt.
	local lands = root + way * breath.Reach
	local y = math.clamp(breath.EndY, root.Y - 3 - Breath.FLOOR_STEP, root.Y - 3 + Breath.FLOOR_STEP)
		+ Breath.END_UP
		+ Tune.OVER
	breath.Frame = CFrame.lookAt(from, Vector3.new(lands.X, y, lands.Z))
end

local function draw(casterId: number, breath: TBreath)
	local isClose = isInHead(breath)
	aimFrame(casterId, breath, isClose)
	local arc = if breath.IsJaws then nil elseif isClose then Tune.CLOSE_SAG else Tune.SAG
	dragonFireFx.Breath(casterId, function()
		return breath.Frame
	end, breath.Reach, breath.Width, isClose, arc)
end

local function letGo(casterId: number)
	local breath = breaths[casterId]
	if not breath then return end
	breaths[casterId] = nil
	dragonFireFx.BreathEnd(casterId, true)
	table.insert(dying, { CasterId = casterId, Breath = breath, Until = gameNow + Tune.CARRIED })
	BodyPoseController.Stance(breath.Model, 0, 0, 0)
	dragonWorn.Glow(breath.Model, 0)
	dragonWorn.StopCue(breath.Model)
	if breath.Sound then Cues.FadeOut(breath.Sound, Tune.LOOP_FADE) end
	Cues.PlayOnPart("FireBreathEnd", breath.Root)
	if breath.IsOwn then fovPunch.Hold("FireBreath", 0, Tune.FOV_OUT) end
end

local function begin(casterId: number, way: Vector3, seconds: number, reach: number, width: number, isOwn: boolean)
	local model = if isOwn then Local.Character else Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not model or not root or not root:IsA("BasePart") then return end
	local head = model:FindFirstChild("Head")
	local breath: TBreath = {
		Root = root,
		Head = if head and head:IsA("BasePart") then head else nil,
		Model = model,
		Way = way,
		Wanted = way,
		Drawn = way,
		Swing = Vector3.zero,
		HasOpened = false,
		Reach = reach,
		Width = width,
		Frame = CFrame.identity,
		EndY = root.Position.Y - 3,
		LookAt = 0,
		EndsAt = gameNow + seconds,
		IsOwn = isOwn,
		IsConfirmed = not isOwn,
		BeganAt = gameNow,
		SentAt = 0,
		RumbleAt = gameNow + Tune.RUMBLE_EVERY,
		Sound = nil,
		IsJaws = false,
	}
	breaths[casterId] = breath
	draw(casterId, breath)
	-- Back as the chest fills; it opens in FireBreath.Step.
	BodyPoseController.Stance(model, Tune.FILL_LEAN, 0, 0)
	-- The fire in the worn chest, and the wings braced against it.
	dragonWorn.Glow(model, 1)
	dragonWorn.Cue(model, "Breath", seconds)
	-- (the air first: its flame comes in as it opens)
	Cues.PlayOnPart("FireBreathStart", root)
end

function FireBreath.CastAhead(ability: TData.TAbility, root: BasePart, aim: Vector3)
	if Local.Id == 0 then return end
	letGo(Local.Id)
	local mouth = dragonFireFx.Mouths[Local.Id]
	local reach = if mouth then mouth.Reach else ability.Range
	local width = if mouth then mouth.Width else 2 * reach * math.tan(math.rad((ability.AngleDeg or 0) / 2))
	begin(Local.Id, flatWay(aim - root.Position, root.CFrame.LookVector), ability.Duration, reach, width, true)
end

-- The flame breaks out of the filled chest: the body thrown into it, and the caster's view with it.
local function opens(breath: TBreath)
	breath.HasOpened = true
	BodyPoseController.Stance(breath.Model, Tune.LEAN, 0, Tune.NOD)
	BodyPoseController.Kick(breath.Model, Tune.POSE_KICK)
	breath.Sound = Cues.Loop("FireBreathLoop", breath.Root)
	if not breath.IsOwn then return end
	CameraController.AddRecoil(Tune.KICK, 0)
	CameraController.Shake(Tune.START_SHAKE, Cues.SHAKE_ROUGHNESS, 0.25)
	fovPunch.Hold("FireBreath", Tune.FOV, Tune.FOV_IN)
	GamepadController.Rumble(Tune.START_BUZZ, 0.15)
end

local function stepOwn(breath: TBreath, now: number)
	breath.Wanted = aimWay(breath.Root, breath.Way)
	if now - breath.SentAt >= 1 / Breath.STEERS_PER_SECOND then
		breath.SentAt = now
		ClientNetworkFire.BreathSteer.Fire(breath.Wanted)
	end
	if now < breath.RumbleAt then return end
	breath.RumbleAt = now + Tune.RUMBLE_EVERY
	CameraController.Shake(Tune.RUMBLE, Cues.SHAKE_ROUGHNESS, Tune.RUMBLE_EVERY * 1.6)
	GamepadController.Rumble(Tune.BUZZ, Tune.RUMBLE_EVERY)
end

function FireBreath.Step(now: number, dt: number)
	-- The match's clock starts again with each run.
	if now < gameNow then
		for casterId in breaths do
			letGo(casterId)
		end
		table.clear(dying)
		floorLookAt = 0
	end
	gameNow = now
	for casterId, breath in breaths do
		local isLost = now > breath.EndsAt + Tune.LOST
			or (not breath.IsConfirmed and now > breath.BeganAt + Tune.CONFIRM)
		if isLost or not breath.Root:IsDescendantOf(Workspace) then
			letGo(casterId)
			continue
		end
		if breath.IsOwn then
			stepOwn(breath, now)
			breath.Way = DragonFireCore.Turned(breath.Way, breath.Wanted, Breath.TURN_DEG * dt)
		else
			local eased = breath.Way:Lerp(breath.Wanted, 1 - math.exp(-dt * Tune.EASE))
			breath.Way = flatWay(eased, breath.Way)
		end
		if not breath.HasOpened and now - breath.BeganAt >= Breath.DRAW_IN then opens(breath) end
		if dt > 0 then
			local drawn, swing = springStep(breath.Drawn, breath.Swing, breath.Way, Tune.SWING, Tune.SWING_DAMPING, dt)
			breath.Drawn, breath.Swing = flatWay(drawn, breath.Way), swing
		end
		draw(casterId, breath)
	end
	for index = #dying, 1, -1 do
		local one = dying[index]
		if now >= one.Until or not one.Breath.Root:IsDescendantOf(Workspace) then
			table.remove(dying, index)
			continue
		end
		-- (jaws that are gone stay where they were)
		if one.Breath.IsJaws and not dragonFireFx.Mouths[one.CasterId] then continue end
		aimFrame(one.CasterId, one.Breath, isInHead(one.Breath))
	end
	dragonFireFx.Step(now, dt)
	stepFloorBed(now)
end

function FireBreath.SelfRemoving()
	if Local.Id ~= 0 then letGo(Local.Id) end
end

dragonFireFx.FrameOf = function(id: number): CFrame?
	return Bodies.GetCFrame(id)
end
dragonFireFx.ShapeOf = function(id: number): vector?
	local shape = Bodies.Shape(id)
	return shape
end

ServerNetworkFire.BreathBegan.On(function(casterId: number, way: Vector3, seconds: number, reach: number, width: number)
	local breath = breaths[casterId]
	if casterId == Local.Id and breath and breath.IsOwn then
		breath.IsConfirmed = true
		breath.EndsAt = gameNow + seconds
		breath.Reach, breath.Width = reach, width
		return
	end
	letGo(casterId)
	begin(casterId, way, seconds, reach, width, casterId == Local.Id)
	local begun = breaths[casterId]
	if begun then begun.IsConfirmed = true end
end)

ServerNetworkFire.BreathSteered.On(function(casterId: number, way: Vector3)
	local breath = breaths[casterId]
	if breath and not breath.IsOwn then breath.Wanted = way end
end)

ServerNetworkFire.BreathEnded.On(letGo)

ServerNetworkFire.FireLaid.On(dragonFireFx.Lay)

ServerNetworkFire.FiresOut.On(function(ids: { number })
	for _, id in ids do
		dragonFireFx.PutOut(id)
	end
end)

ServerNetworkFire.FiresCleared.On(function()
	dragonFireFx.Clear()
end)

-- Only the bodies this client draws; a volley catching is heard once.
ServerNetworkFire.Alight.On(function(ids: { number }, seconds: number)
	local heardAt: Vector3? = nil
	for _, id in ids do
		if heardAt or dragonFireFx.IsAlight(id) then continue end
		local frame = Bodies.GetCFrame(id)
		if frame then heardAt = frame.Position end
	end
	dragonFireFx.Alight(ids, seconds)
	if not heardAt or os.clock() - caughtAt < Tune.CATCH_GAP then return end
	caughtAt = os.clock()
	Cues.Play("FireBreathCatch", heardAt)
end)

Bodies.Killed:Connect(dragonFireFx.Died)

return FireBreath :: Types.TKind
