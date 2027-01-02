-- The equipment's tricks as every client draws them, in a match and in the lobby's shooting range
-- (EquipmentTricksService decides them): what each one does on
-- anybody's body as the server says it went off (Tricks.Fired), the local player's readiness (Tricks.Charged), and the
-- pieces' crystal glow. What a trick draws is its kind's (Tricks/, one module a TEquipmentTrick).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local WeaponController = require(script.Parent.WeaponController)
local hatchlingFx = require(script.Parent.Parent.Utils.hatchlingFx)
local spiderFx = require(script.Parent.Parent.Utils.spiderFx)
local trexFx = require(script.Parent.Parent.Utils.trexFx)
local warHornFx = require(script.Parent.Parent.Utils.warHornFx)
local Local = require(script.Local)
local Bite = require(script.Tricks.Bite)
local BoneShield = require(script.Tricks.BoneShield)
local CrystalPull = require(script.Tricks.CrystalPull)
local Hatch = require(script.Tricks.Hatch)
local Hoard = require(script.Tricks.Hoard)
local Impale = require(script.Tricks.Impale)
local Roar = require(script.Tricks.Roar)
local Service = require(script.Tricks.Service)
local SilkTrail = require(script.Tricks.SilkTrail)
local SoulJar = require(script.Tricks.SoulJar)
local Stomp = require(script.Tricks.Stomp)
local Trophies = require(script.Tricks.Trophies)
local WarCall = require(script.Tricks.WarCall)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkTricks = Network.Server.Tricks

local LocalPlayer = Players.LocalPlayer

-- The code behind each TEquipmentTrick: a new trick is a module in Tricks/ and its line here (and in
-- EquipmentTricksService's).
local TRICKS: { [TData.TEquipmentTrick]: Types.TTrick } = table.freeze({
	Roar = Roar,
	BoneShield = BoneShield,
	Stomp = Stomp,
	Impale = Impale,
	Bite = Bite,
	SilkTrail = SilkTrail,
	SoulJar = SoulJar,
	Trophies = Trophies,
	Service = Service,
	CrystalPull = CrystalPull,
	Hatch = Hatch,
	WarCall = WarCall,
	Hoard = Hoard,
})
-- Which trick draws each thing that can go off (TricksCore.FIRED).
local FIRED_BY: { [number]: Types.TTrick } = {
	[TricksCore.FIRED.Roar] = Roar,
	[TricksCore.FIRED.ShieldGrown] = BoneShield,
	[TricksCore.FIRED.ShieldBurst] = BoneShield,
	[TricksCore.FIRED.Stomp] = Stomp,
	[TricksCore.FIRED.ShieldGone] = BoneShield,
	[TricksCore.FIRED.Stab] = Impale,
	[TricksCore.FIRED.Impale] = Impale,
	[TricksCore.FIRED.Hunger] = Impale,
	[TricksCore.FIRED.Bite] = Bite,
	[TricksCore.FIRED.Web] = SilkTrail,
	[TricksCore.FIRED.Soul] = SoulJar,
	[TricksCore.FIRED.SoulTwice] = SoulJar,
	[TricksCore.FIRED.Release] = SoulJar,
	[TricksCore.FIRED.SoulRay] = SoulJar,
	[TricksCore.FIRED.SoulFill] = SoulJar,
	[TricksCore.FIRED.TrophyTaken] = Trophies,
	[TricksCore.FIRED.TrophyBroke] = Trophies,
	[TricksCore.FIRED.Trophies] = Trophies,
	[TricksCore.FIRED.ServeMedKit] = Service,
	[TricksCore.FIRED.ServeBomb] = Service,
	[TricksCore.FIRED.ServeGoldBag] = Service,
	[TricksCore.FIRED.ServiceFill] = Service,
	[TricksCore.FIRED.CrystalStood] = CrystalPull,
	[TricksCore.FIRED.CrystalSank] = CrystalPull,
	[TricksCore.FIRED.CrystalPull] = CrystalPull,
	[TricksCore.FIRED.CrystalFill] = CrystalPull,
	[TricksCore.FIRED.SacFill] = Hatch,
	[TricksCore.FIRED.SacHatch] = Hatch,
	[TricksCore.FIRED.HatchlingsGone] = Hatch,
	[TricksCore.FIRED.HornFill] = WarCall,
	[TricksCore.FIRED.HornBlow] = WarCall,
	[TricksCore.FIRED.HoardFill] = Hoard,
	[TricksCore.FIRED.HoardCoin] = Hoard,
	[TricksCore.FIRED.HoardJackpot] = Hoard,
	[TricksCore.FIRED.HoardGather] = Hoard,
	[TricksCore.FIRED.HoardBurst] = Hoard,
	[TricksCore.FIRED.HoardThrow] = Hoard,
}
for which = 0, TricksCore.TRICKS.Hatch.COUNT - 1 do
	FIRED_BY[TricksCore.FIRED.HatchlingRuns + which] = Hatch
	FIRED_BY[TricksCore.FIRED.HatchlingStays + which] = Hatch
	FIRED_BY[TricksCore.FIRED.HatchlingPops + which] = Hatch
end
table.freeze(FIRED_BY)

local EquipmentTricksController = {}

local function frame(dt: number)
	local now = os.clock()
	for _, trick in TRICKS do
		if trick.Step then trick.Step(dt, now) end
	end
	Local.StepGlows(dt, now)
	-- In the lobby nothing else steps the boss kit the tricks draw with; in a match BossController does.
	local root = Local.SelfRoot
	trexFx.StepUnlessDriven(dt, now, if root then root.Position else nil)
	spiderFx.StepUnlessDriven(dt, now)
end

-- How a place with corpses gives one up to be spun in silk (EnemiesController, RangeController): see Local.TakeBody.
function EquipmentTricksController.SetBodyTaker(take: (at: Vector3) -> Local.TBody?)
	Local.TakeBody = take
end

-- Where a place draws the body of an id on the wire (its feet, facing its way), nil for one it does not: what a
-- hatchling runs at and holds on to, and what the War Horn's front goes through.
function EquipmentTricksController.SetBodyFinder(find: (id: number) -> CFrame?)
	hatchlingFx.BodyOf = find
	warHornFx.BodyOf = find
end

-- The ids of the bodies a place has standing within `radius` of `center` across the floor.
function EquipmentTricksController.SetBodiesNear(find: (center: Vector3, radius: number) -> { number })
	warHornFx.BodiesNear = find
end

EquipmentTricksController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("EquipmentTricksController", frame))
	WeaponController.OnFlash = WarCall.Shot
end

EquipmentTricksController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	Local.SelfRoot = character.HumanoidRootPart
	for _, trick in TRICKS do
		if trick.SelfCharacter then trick.SelfCharacter(character) end
	end
end :: TCharacterEvents.OnCharacterAdded

EquipmentTricksController.OnSelfCharacterRemoving = function()
	Local.SelfRoot = nil
	for _, trick in TRICKS do
		if trick.SelfCharacter then trick.SelfCharacter(nil) end
	end
end

ServerNetworkTricks.Fired.On(function(characterId: number, what: number, at: Vector3, body: number?)
	local trick = FIRED_BY[what]
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	if not trick or not entity then return end
	local model = World:get(entity, Components.Model)
	local root = World:get(entity, Components.HumanoidRootPart)
	if not model or not root then return end
	trick.Fired(what, model, root, at, model == LocalPlayer.Character, body)
end)

ServerNetworkTricks.Charged.On(function(index: number, seconds: number)
	local name = TricksCore.ORDER[index]
	local trick = if name then TRICKS[name] else nil
	if trick and trick.Charged then trick.Charged(seconds) end
end)

return Ignis.Register(EquipmentTricksController)
