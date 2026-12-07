-- Awakening as every client sees it (Utils/statueFx): its Gargoyle roaring to the sky, and every statue of theirs
-- coming alive, eyes blazing, tearing free of its plinth, swooping onto the crowds and settling back down. For the
-- caster it fills their ultimate's bar and makes Stone Ward free and quick until it is over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local statueFx = require(script.Parent.Parent.Parent.Parent.Utils.statueFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The call: chest thrown back and head up to the sky, held ROAR_SECONDS.
	ROAR_CHEST = 0.34,
	ROAR_NOD = 0.5,
	ROAR_SECONDS = 0.9,
	KICK = 3.5,
	-- The caster's lens held wider through the roar and let go as the statues wake (fovPunch.Hold).
	FOV = 7,
	FOV_IN = 0.25,
	FOV_OUT = 0.6,
	-- Stone Ward comes back this soon meanwhile when the data names no time (AbilityService's Awakening).
	WARD_SECONDS = 0.5,
	BUZZ = 0.8,
	BUZZ_SECONDS = 0.35,
})

local Awakening = {}

-- Each caster's roar, given back at an os.clock; and when the local player's lens is let go.
local backsAt: { [Model]: number } = {}
local fovUntil = 0

local function roar(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.ROAR_CHEST, 0, Tune.ROAR_NOD)
	BodyPoseController.Kick(model, Tune.KICK)
	EquipmentWearController.WingsCue(model, "Awaken", Tune.ROAR_SECONDS)
	backsAt[model] = os.clock() + Tune.ROAR_SECONDS
end

local function empower(ability: TData.TAbility?, seconds: number)
	local now = TimeCore.GameClock
	Local.UltimateUntil = now + seconds
	Local.UltimateSeconds = seconds
	Local.EmpoweredUntil = now + seconds
	Local.EmpoweredCooldown = if ability then ability.EmpoweredCooldown or Tune.WARD_SECONDS else Tune.WARD_SECONDS
	Local.EmpoweredSize = 1
	Local.EmpoweredKinds = { StoneWard = true }
end

function Awakening.CastAhead(ability: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("AwakeningCall", root)
	roar(Local.Character)
	empower(ability, ability.Duration)
	fovPunch.Hold("Awakening", Tune.FOV, Tune.FOV_IN)
	fovUntil = os.clock() + Tune.ROAR_SECONDS
	GamepadController.Rumble(Tune.BUZZ, Tune.BUZZ_SECONDS)
end

function Awakening.Step(_: number, dt: number)
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	if fovUntil > 0 and now >= fovUntil then
		fovUntil = 0
		fovPunch.Hold("Awakening", 0, Tune.FOV_OUT)
	end
	statueFx.Step(dt)
end

ServerNetworkAbilities.StatuesWoke.On(function(casterId: number, ids: { number }, seconds: number)
	statueFx.Wake(ids)
	if casterId == 0 then return end
	if casterId == Local.Id then
		empower(nil, seconds)
		return
	end
	local caster = Cues.ModelOf(casterId)
	roar(caster)
	local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then Cues.PlayOnPart("AwakeningCall", root) end
end)

ServerNetworkAbilities.StatueFlew.On(function(id: number, from: Vector3, to: Vector3, seconds: number)
	statueFx.Fly(id, from, to, seconds)
end)

ServerNetworkAbilities.StatueSwooped.On(function(id: number, from: Vector3, to: Vector3, isLeft: boolean, reach: number)
	statueFx.Swoop(id, from, to, isLeft, reach)
end)

ServerNetworkAbilities.StatueSettled.On(function(id: number)
	statueFx.Settle(id)
end)

return Awakening :: Types.TKind
