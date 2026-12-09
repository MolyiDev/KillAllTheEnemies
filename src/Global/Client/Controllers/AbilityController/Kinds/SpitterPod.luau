-- Spitter Pod as every client sees it (Utils/podFx): its Mandrake tossing a seed, the pod bursting out of the floor
-- where it lands, swaying, turning and spitting thorns, flinching when bitten, growing when fed and withering. This
-- kind also gives podFx, biteFx and bogFx their sounds (Cues), their shakes and where bodies and characters are, and steps
-- them: every Mandrake kind draws through them. A seed is thrown with a flick of the arm; aimed at one of the local
-- player's own pods that can still grow, the press feeds it (its Gold the server's: Price).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local biteFx = require(script.Parent.Parent.Parent.Parent.Utils.biteFx)
local bogFx = require(script.Parent.Parent.Parent.Parent.Utils.bogFx)
local podFx = require(script.Parent.Parent.Parent.Parent.Utils.podFx)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The throw: the chest pitched forward and the head down with a flick, given back STANCE_SECONDS later.
	THROW_CHEST = -0.18,
	THROW_NOD = -0.12,
	STANCE_SECONDS = 0.3,
	KICK = 1.6,
	SHAKE_NEAR = 14,
	SHAKE_REACH = 110,
	CHEST = 2.5,
	-- The caster's pad as their own pod comes up.
	LAND_BUZZ = 0.35,
	-- A pod cue heard again within its gap (s) only from at most half as far from the camera as the last: a dozen pods
	-- spitting in step are a rattle, not a dozen sounds.
	CUE_GAPS = table.freeze({
		PodSpit = 0.07,
		GiantSpit = 0.1,
		PodThornHit = 0.05,
		PodHurt = 0.15,
		PodLand = 0.1,
		PodSprout = 0.1,
	}),
})

local SpitterPod = {}

local backsAt: { [Model]: number } = {}
local cuePlayedAt: { [string]: number } = {}
local cueDistSq: { [string]: number } = {}

local function throw(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.THROW_CHEST, 0, Tune.THROW_NOD)
	BodyPoseController.Kick(model, Tune.KICK)
	EquipmentWearController.SpittersCue(model, "Toss")
	backsAt[model] = os.clock() + Tune.STANCE_SECONDS
end

local function isHeard(name: string, at: Vector3): boolean
	local gap = Tune.CUE_GAPS[name]
	if not gap then return true end
	local now = os.clock()
	local offset = at - Workspace.CurrentCamera.CFrame.Position
	local distSq = offset:Dot(offset)
	local last = cuePlayedAt[name]
	if last and now - last < gap and distSq * 4 >= cueDistSq[name] then return false end
	cuePlayedAt[name] = now
	cueDistSq[name] = distSq
	return true
end

-- Aimed at one of the local player's own pods that can still grow, the press feeds it: the point on it is sent.
function SpitterPod.AimAt(_: TData.TAbility, aim: Vector3): Vector3
	local eye, direction = WeaponController.PointerRay()
	return podFx.Hit(eye, direction, (aim - eye).Magnitude, Local.Id) or aim
end

-- What feeding the pod aimed at costs, as the server prices it (nil: a seed, the slot's own price).
function SpitterPod.Price(_: TData.TAbility, aim: Vector3, _: BasePart): number?
	local eye, direction = WeaponController.PointerRay()
	local point = podFx.Hit(eye, direction, (aim - eye).Magnitude + 1, Local.Id)
	if not point then return nil end
	local level = podFx.LevelAt(point)
	return if level then BogCore.UpgradeCost(level) else nil
end

function SpitterPod.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("PodThrowCall", root)
	throw(Local.Character)
end

function SpitterPod.Step(_: number, dt: number)
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	podFx.Scale = GraphicsQualityController.Scale()
	podFx.Step(dt)
	biteFx.Step()
end

local function cue(name: string, at: Vector3)
	if isHeard(name, at) then Cues.Play(name, at) end
end

local function shakeAt(at: Vector3, strength: number, seconds: number)
	Cues.ShakeBy(at, strength, seconds, Tune.SHAKE_NEAR, Tune.SHAKE_REACH)
end

local function bodyChest(id: number): Vector3?
	local frame = Bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = Bodies.Shape(id)
	return frame.Position + Vector3.yAxis * (if shape then shape.x else Tune.CHEST)
end

podFx.OnCue = cue
podFx.OnShake = shakeAt
podFx.BodyChest = bodyChest
bogFx.BodyChest = bodyChest
podFx.CharacterHand = function(id: number): Vector3?
	local model = Cues.ModelOf(id)
	if not model then return nil end
	local arm = model:FindFirstChild("Right Arm")
	if arm and arm:IsA("BasePart") then return (arm.CFrame * CFrame.new(0, -1, 0)).Position end
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position + Vector3.yAxis * 1.5 else nil
end
biteFx.OnCue = cue
biteFx.OnShake = shakeAt
biteFx.BodyChest = bodyChest
-- Looked up at each call: the place writes Bodies' functions as it starts, after this loads.
biteFx.GetCFrame = function(id: number): CFrame?
	return Bodies.GetCFrame(id)
end
biteFx.Drive = function(id: number, driver: (() -> CFrame?)?)
	Bodies.Drive(id, driver)
end

ServerNetworkAbilities.PodSprouted.On(
	function(id: number, ownerId: number, at: Vector3, yaw: number, level: number, seconds: number)
		podFx.Sprout(id, ownerId, at, yaw, level, seconds)
		if ownerId == Local.Id then
			GamepadController.Rumble(Tune.LAND_BUZZ * 0.5, 0.08)
			return
		end
		throw(Cues.ModelOf(ownerId))
	end
)

ServerNetworkAbilities.PodGlobbed.On(function(id: number, at: Vector3, seconds: number)
	podFx.Glob(id, at, seconds)
end)

ServerNetworkAbilities.PodGrown.On(function(id: number, level: number)
	podFx.Grow(id, level)
end)

ServerNetworkAbilities.PodWorn.On(function(id: number, health: number, isBitten: boolean)
	podFx.Worn(id, health / 255, isBitten)
end)

ServerNetworkAbilities.PodWithered.On(function(id: number, isQuiet: boolean)
	podFx.Wither(id, isQuiet)
end)

-- A frame's spits: a pod's volley is its run of entries, handed on as a list of its own (podFx keeps it until it is
-- spat).
ServerNetworkAbilities.PodsSpat.On(function(podIds: { number }, bodyIds: { number })
	local first = 1
	for index, podId in podIds do
		if podIds[index + 1] == podId then continue end
		podFx.Spit(podId, table.move(bodyIds, first, index, 1, {}))
		first = index + 1
	end
end)

return SpitterPod :: Types.TKind
