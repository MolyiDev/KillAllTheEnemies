-- Frenzy as every client sees it (Utils/frenzyFx): the leap's kick and trail, the landing's blow and crater, the aura
-- and footfalls of the giant, and the frenzy leaving. The caster's own client flies their body through the leap
-- (FrenzyCore's arc, its landing steered with the keys), draws it, where it will land (moved as it is steered) and
-- its landing ahead of the server's word, and
-- keeps what the frenzy does to their abilities (Local.Empowered*) and where their camera looks from (a body twice
-- the size carries its head twice as high). Every client turns the leaping body the way it flies, never where it aims
-- (BodyPoseController.Ahead), and shapes the giant's weapons with the Area the frenzy adds (wornEquipment.SetBoosts),
-- as the server deals them.
-- The body's growth is drawn here, on every client for every caster (Utils/bodyScale), never by the server: its
-- scaling pulls a moving body back to its own copy of it, and the leap never left the floor (GlobalServer/Utils/
-- bodySize). A client that comes in mid-frenzy draws that body at its own size until the frenzy ends.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local bodyFit = require(script.Parent.Parent.Parent.Parent.Utils.bodyFit)
local bodyScale = require(script.Parent.Parent.Parent.Parent.Utils.bodyScale)
local frenzyFx = require(script.Parent.Parent.Parent.Parent.Utils.frenzyFx)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local minotaurFx = require(script.Parent.Parent.Parent.Parent.Utils.minotaurFx)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local FrenzyCore = require(ReplicatedStorage.GlobalShared.Core.FrenzyCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local Steer = require(script.Parent.Parent.Steer)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local FrenzyTune = FrenzyCore.Tune
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- The leap's stance (the chest arched back, the head up: with the roar the body bellows through the air), and the
	-- landing's (thrown forward and sunk onto the floor), given back LAND_STANCE_SECONDS after.
	LEAP_CHEST = 0.3,
	LEAP_NOD = 0.25,
	LAND_CHEST = -0.32,
	LAND_DROP = 0.6,
	LAND_NOD = -0.12,
	LAND_STANCE_SECONDS = 0.4,
	-- The caster's view: the lens opened LEAP_FOV wider through the leap (easing there over LEAP_FOV_SECONDS, so it
	-- is still opening as they come down) and closed again over LAND_FOV_SECONDS as they land, their pad's buzz. The
	-- landing shakes every view within LAND_REACH of it, hardest at LAND_NEAR or closer; each footfall of the giant
	-- the views within STEP_REACH.
	LEAP_FOV = 14,
	LEAP_FOV_SECONDS = 0.45,
	LAND_FOV_SECONDS = 0.14,
	LAND_SHAKE = 6,
	LAND_SHAKE_SECONDS = 0.8,
	LAND_NEAR = 30,
	LAND_REACH = 260,
	LAND_BUZZ_SECONDS = 0.4,
	STEP_SHAKE = 1.1,
	STEP_SHAKE_SECONDS = 0.25,
	STEP_NEAR = 8,
	STEP_REACH = 60,
	-- The local leap lands on the floor it meets once past this share of its flight (a wall or a deck in its way), and
	-- its flat speed is worked out over no less than this many seconds left.
	LAND_FROM = 0.55,
	LEFT_MIN = 0.08,
	-- An avatar's head rides this far over its root: the camera looks from that much higher for each time bigger the
	-- body is, written when it has moved CAMERA_STEP.
	HEAD_OVER_ROOT = 1.5,
	CAMERA_STEP = 0.02,
	-- What the landing kills is thrown out of a blast this far under it.
	BLAST_UNDER = 2,
	-- A growing body is scaled again once its size has moved SIZE_STEP and SIZE_SECONDS have passed: each write is
	-- every part of it, and its whole body drawn again (performance/17). The leap's fast middle moves 0.035 a frame at
	-- 60 fps, so 60 fps still writes every frame there, and 144 or 240 Hz write 30 to 36 times a growth, not 69 to 78.
	-- SIZE_SECONDS is a tenth under a 60 fps frame: at 1/60 exactly, every frame a hair short skipped its write.
	SIZE_STEP = 0.02,
	SIZE_SECONDS = 0.9 / 60,
})

local Frenzy = {}

-- The local player's own leap: where the root leaves from and comes down (steered), the GameClock it began, its
-- flight and arc, the walk speed the body had as it left, and whether it has landed.
local own: {
	From: Vector3,
	To: Vector3,
	StartAt: number,
	Flight: number,
	Apex: number,
	Walk: number,
	Ability: TData.TAbility,
	HasLanded: boolean,
}? =
	nil
-- A body this client grows or shrinks: its model and the Model scale it had before (its class's), how many times
-- that it is drawn now, and the stretch it is on: from `From` to `To` times its own over `Seconds` from the GameClock
-- `StartAt`, growing on FrenzyCore's curve through a leap or shrinking back. A tool put in its hands meanwhile is
-- grown to it (`Tools`: the server builds one for the body's own size).
type TGrowth = {
	Model: Model,
	Base: number,
	Size: number,
	From: number,
	To: number,
	StartAt: number,
	Seconds: number,
	IsShrinking: boolean,
	Tools: RBXScriptConnection,
	-- When it was last drawn at a new size (GameClock), and whether its held tools are kept in for it
	-- (bodyScale.Growing).
	WrittenAt: number,
	IsGrowing: boolean,
}

local growths: { [number]: TGrowth } = {}
-- The casters whose stance is theirs for now, by the os.clock it is given back.
local stances: { [number]: number } = {}
-- The camera offset last written on the local body.
local cameraRise = 0

local function partsOf(casterId: number): (Model?, BasePart?, BasePart?, BasePart?)
	local model = Cues.ModelOf(casterId)
	if not model then return nil, nil, nil, nil end
	local root, head, torso =
		model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Head"), model:FindFirstChild("Torso")
	return model,
		if root and root:IsA("BasePart") then root else nil,
		if head and head:IsA("BasePart") then head else nil,
		if torso and torso:IsA("BasePart") then torso else nil
end

-- Character `casterId`'s body starts toward `to` times its own size over `seconds`: growing through a leap, or
-- (`isShrinking`) back as the frenzy leaves it.
local function resize(casterId: number, model: Model, to: number, seconds: number, isShrinking: boolean)
	local growth = growths[casterId]
	if growth and growth.Model ~= model then
		growth.Tools:Disconnect()
		if growth.IsGrowing then bodyScale.Growing(growth.Model, false) end
		growth = nil
	end
	if not growth then
		local made: TGrowth
		made = {
			Model = model,
			Base = model:GetScale(),
			Size = 1,
			From = 1,
			To = 1,
			StartAt = 0,
			Seconds = 0,
			IsShrinking = false,
			WrittenAt = -math.huge,
			IsGrowing = false,
			Tools = model.ChildAdded:Connect(function(child: Instance)
				if not child:IsA("Tool") then return end
				-- Once its parts have come with it.
				task.defer(function()
					if child.Parent ~= model or made.Size == 1 then return end
					-- Its model is drawn outside the body (wornLooks), and grows only inside the Tool.
					wornLooks.WithToolsIn(model, function()
						child:ScaleTo(child:GetScale() * made.Size)
					end)
				end)
			end),
		}
		growth = made
		growths[casterId] = made
	end
	growth.From = growth.Size
	growth.To = to
	growth.StartAt = TimeCore.GameClock
	growth.Seconds = seconds
	growth.IsShrinking = isShrinking
	if growth.IsGrowing then return end
	growth.IsGrowing = true
	bodyScale.Growing(model, true)
end

-- Every body this client is growing or shrinking, drawn at its size now; one back at its own size is let go.
local function stepGrowths(now: number)
	for casterId, growth in growths do
		local model = growth.Model
		if not model.Parent then
			growth.Tools:Disconnect()
			if growth.IsGrowing then bodyScale.Growing(model, false) end
			growths[casterId] = nil
			continue
		end

		local share = math.clamp((now - growth.StartAt) / math.max(growth.Seconds, 1e-3), 0, 1)
		local eased = if growth.IsShrinking then 1 - (1 - share) * (1 - share) else FrenzyCore.Growth(share)
		local size = growth.From + (growth.To - growth.From) * eased
		local isDone = share >= 1
		if isDone then size = growth.To end
		local isDue = math.abs(size - growth.Size) >= Tune.SIZE_STEP and now - growth.WrittenAt >= Tune.SIZE_SECONDS
		if isDue or (isDone and size ~= growth.Size) then
			growth.Size = size
			growth.WrittenAt = now
			bodyScale.Set(model, growth.Base * size)
		end
		if not isDone then continue end
		if growth.IsGrowing then
			growth.IsGrowing = false
			bodyScale.Growing(model, false)
		end
		if not growth.IsShrinking then continue end
		growth.Tools:Disconnect()
		growths[casterId] = nil
	end
end

local function leap(casterId: number, flight: number, size: number)
	local model, root, head, torso = partsOf(casterId)
	if not model or not root or not torso then return end
	resize(casterId, model, size, flight, false)
	frenzyFx.Leap(casterId, root, head, torso)
	stances[casterId] = math.huge
	BodyPoseController.Stance(model, Tune.LEAP_CHEST, 0, Tune.LEAP_NOD)
	BodyPoseController.Ahead(model, true)
	BodyPoseController.Roar(model, flight)
	Cues.PlayOnPart("FrenzyLeap", root)
end

local function land(casterId: number, at: Vector3, radius: number)
	local isMine = casterId == Local.Id
	frenzyFx.Land(casterId, at, radius, isMine and BodyPoseController.IsFirstPerson)
	blasts.Add(at - UP * Tune.BLAST_UNDER, radius * 1.3)
	Cues.Play("FrenzyLand", at)
	Cues.ShakeBy(at, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_NEAR, Tune.LAND_REACH)
	local model = Cues.ModelOf(casterId)
	if model then
		stances[casterId] = os.clock() + Tune.LAND_STANCE_SECONDS
		BodyPoseController.Stance(model, Tune.LAND_CHEST, Tune.LAND_DROP, Tune.LAND_NOD)
		BodyPoseController.Ahead(model, false)
	end
	if not isMine then return end
	fovPunch.Hold("Frenzy", 0, Tune.LAND_FOV_SECONDS)
	GamepadController.Rumble(1, Tune.LAND_BUZZ_SECONDS)
end

-- The local leap is down: the body is the keys' again, the landing is drawn where it stands, and the frenzy's hold on
-- the abilities begins.
local function landOwn()
	local mine = own
	if not mine or mine.HasLanded then return end
	mine.HasLanded = true
	Steer.Run(nil)
	local ability = mine.Ability
	Local.EmpoweredUntil = mine.StartAt + mine.Flight + ability.Duration
	Local.EmpoweredCooldown = ability.EmpoweredCooldown or 0
	Local.EmpoweredSize = ability.Size or 1
	local character = Local.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		frenzyFx.Aimed(Local.Id, nil)
		return
	end

	-- The warning flashes where the body came down (a wall or a deck can stop it short of where it was steered).
	local floor = minotaurFx.Floor(root.Position)
	frenzyFx.Aimed(Local.Id, floor)
	land(Local.Id, floor, ability.Radius)
end

-- One frame of the local leap: toward its landing across the floor at the speed that gets it there on time, up and
-- down FrenzyCore's arc, the landing moved by the keys.
local function flyOwn(now: number, dt: number)
	local mine = own
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not mine or mine.HasLanded then return end
	if not humanoid or not root or not root:IsA("BasePart") then
		own = nil
		Steer.Run(nil)
		frenzyFx.Unaim(Local.Id)
		fovPunch.Hold("Frenzy", 0, Tune.LAND_FOV_SECONDS)
		return
	end

	local share = (now - mine.StartAt) / mine.Flight
	local hasMetFloor = share > Tune.LAND_FROM and humanoid.FloorMaterial ~= Enum.Material.Air
	if share >= 1 or hasMetFloor then
		landOwn()
		return
	end

	mine.To += Steer.Keys * (FrenzyTune.STEER * dt)
	local left = math.max((1 - share) * mine.Flight, Tune.LEFT_MIN)
	-- Where it will come down, drawn as an enemy's warning is, moved as the keys steer it.
	frenzyFx.Aim(Local.Id, minotaurFx.Floor(mine.To), mine.Ability.Radius, share, (1 - share) * mine.Flight, dt)
	local position = root.Position
	local across = (mine.To - position) * FLAT
	local speed = across.Magnitude / left
	local way = if across.Magnitude > 0.05 then across.Unit else root.CFrame.LookVector * FLAT
	Steer.Run(if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis, speed / math.max(mine.Walk, 1))

	-- The arc's own rise and fall, in place of the engine's gravity: the body's speed is real seconds', the arc the
	-- match's.
	local climb = ((mine.To.Y - mine.From.Y) + 4 * mine.Apex * (1 - 2 * share)) / mine.Flight
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, climb * TimeCore.TimeScale, velocity.Z)
end

-- The local camera looks from the local body's head, however big the body is: the PlayerModule takes an R6 head to
-- be HEAD_OVER_ROOT over its root.
local function followCamera()
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not humanoid or not root then return end
	local rise = Tune.HEAD_OVER_ROOT * (bodyFit.Of(root) - 1)
	if math.abs(rise - cameraRise) < Tune.CAMERA_STEP then return end
	cameraRise = rise
	humanoid.CameraOffset = Vector3.new(0, rise, 0)
end

function Frenzy.CastAhead(ability: TData.TAbility, root: BasePart, aim: Vector3)
	local character = Local.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or Local.Id == 0 then return end
	local from = root.Position
	local target = AbilitiesCore.ClampAim(from, aim, ability.Range)
	local across = (target - from) * FLAT
	if across.Magnitude < FrenzyTune.LEAP_MIN then
		local look = root.CFrame.LookVector * FLAT
		local way = if across.Magnitude > 0.5
			then across.Unit
			elseif look.Magnitude > 1e-3 then look.Unit
			else Vector3.zAxis
		target = from + way * FrenzyTune.LEAP_MIN
		across = way * FrenzyTune.LEAP_MIN
	end
	-- The root comes down as far over the floor there as the grown body stands.
	local floorHere = minotaurFx.Floor(from)
	local floorThere = minotaurFx.Floor(Vector3.new(target.X, aim.Y, target.Z))
	local standing = (from.Y - floorHere.Y) * (ability.Size or 1)
	local now = TimeCore.GameClock
	local flight = ability.FlightSeconds or 1
	own = {
		From = from,
		To = Vector3.new(target.X, floorThere.Y + standing, target.Z),
		StartAt = now,
		Flight = flight,
		Apex = FrenzyCore.Apex(across.Magnitude),
		Walk = humanoid.WalkSpeed,
		Ability = ability,
		HasLanded = false,
	}
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	Local.UltimateUntil = now + flight + ability.Duration
	Local.UltimateSeconds = flight + ability.Duration
	fovPunch.Hold("Frenzy", Tune.LEAP_FOV, Tune.LEAP_FOV_SECONDS)
	leap(Local.Id, flight, ability.Size or 1)
end

function Frenzy.Step(now: number, dt: number)
	flyOwn(now, dt)
	stepGrowths(now)
	followCamera()

	local clock = os.clock()
	for casterId, untilAt in stances do
		if clock < untilAt then continue end
		stances[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
	end
	frenzyFx.Step(dt, TimeCore.TimeScale)
end

-- What the frenzy adds to the Area passive of the player whose character is `casterId` (0: it is over), laid on
-- their weapons as every client draws them.
local function boost(casterId: number, area: number)
	local model = Cues.ModelOf(casterId)
	local player = if model then Players:GetPlayerFromCharacter(model) else nil
	if not player then return end
	wornEquipment.SetBoosts(player, if area > 0 then table.freeze({ Area = area }) else nil)
end

function Frenzy.SelfRemoving()
	fovPunch.Hold("Frenzy", 0, Tune.LAND_FOV_SECONDS)
	if own and not own.HasLanded then Steer.Run(nil) end
	if Local.Id ~= 0 then boost(Local.Id, 0) end
	own = nil
	cameraRise = 0
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
	if Local.Id ~= 0 then frenzyFx.Drop(Local.Id) end
end

frenzyFx.OnFootfall = function(_: number, at: Vector3)
	Cues.Play("FrenzyStep", at)
	Cues.ShakeBy(at, Tune.STEP_SHAKE, Tune.STEP_SHAKE_SECONDS, Tune.STEP_NEAR, Tune.STEP_REACH)
end

ServerNetworkAbilities.FrenzyLeapt.On(
	function(casterId: number, _: Vector3, _: Vector3, flight: number, seconds: number, size: number)
		-- The caster drew their own as they pressed.
		if casterId == Local.Id and own then return end
		leap(casterId, flight, size)
		if casterId ~= Local.Id then return end
		local now = TimeCore.GameClock
		Local.UltimateUntil = now + flight + seconds
		Local.UltimateSeconds = flight + seconds
	end
)

ServerNetworkAbilities.FrenzyLanded.On(function(casterId: number, at: Vector3, radius: number, area: number)
	boost(casterId, area)
	if casterId ~= Local.Id then
		land(casterId, at, radius)
		return
	end

	-- The local leap is drawn where this client brought it down; one still in the air comes down now.
	local mine = own
	if mine then
		landOwn()
	else
		land(casterId, at, radius)
	end
end)

ServerNetworkAbilities.FrenzyEnded.On(function(casterId: number)
	local model, root = partsOf(casterId)
	if root then Cues.PlayOnPart("FrenzyEnd", root) end
	if model and growths[casterId] then resize(casterId, model, 1, FrenzyTune.SHRINK_SECONDS, true) end
	frenzyFx.End(casterId)
	boost(casterId, 0)
	BodyPoseController.Ahead(model, false)
	if stances[casterId] then
		stances[casterId] = nil
		BodyPoseController.Stance(Cues.ModelOf(casterId), 0, 0, 0)
	end
	if casterId ~= Local.Id then return end
	if own and not own.HasLanded then
		Steer.Run(nil)
		frenzyFx.Unaim(Local.Id)
		fovPunch.Hold("Frenzy", 0, Tune.LAND_FOV_SECONDS)
	end
	own = nil
	Local.UltimateUntil = 0
	Local.EmpoweredUntil = 0
end)

return Frenzy :: Types.TKind
