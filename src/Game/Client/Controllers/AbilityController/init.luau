-- The local player's class: its ability keys and what the HUD shows of them (cooldowns, the ultimate's meter). It tells
-- the server only a slot and where it aimed (Abilities.Cast); what happens is AbilityService's. How every player's
-- casts look is their kind's (Kinds/, one module a TAbilityKind), the caster's own drawn ahead of the server's word so
-- the hands answer at once.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CharacterController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CharacterController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local MatchController = require(script.Parent.MatchController)
local UpgradePickController = require(script.Parent.UpgradePickController)
local burstLayers = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.burstLayers)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local Decoy = require(script.Kinds.Decoy)
local FoamCannon = require(script.Kinds.FoamCannon)
local OrbitalCannon = require(script.Kinds.OrbitalCannon)
local Local = require(script.Local)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.Shared.Core.UpgradesCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Types)

local ServerNetworkAbilities = Network.Server.Abilities
local ClientNetworkAbilities = Network.Client.Abilities

-- The client side of each TAbilityKind: a new kind is a module in Kinds/ and its line here (and in AbilityService's).
local KINDS: { [TData.TAbilityKind]: Types.TKind } = table.freeze({
	Decoy = Decoy,
	FoamCannon = FoamCannon,
	OrbitalCannon = OrbitalCannon,
})

local Tune = table.freeze({
	AIM_RANGE = 400,
})

-- One slot as the HUD draws it.
export type TSlot = {
	Ability: TData.TAbility,
	-- When its cooldown is over (TimeCore.GameClock), and the last time it was used and the last time a press was
	-- refused (os.clock, the HUD's gestures).
	ReadyAt: number,
	UsedAt: number,
	DeniedAt: number,
	-- Casts paid for this run, as the server last said: the slot's price.
	Casts: number,
}

local AbilityController = {}

-- The abilities' keys by slot, and the ultimate's.
AbilityController.KEYS = table.freeze({ Enum.KeyCode.Q, Enum.KeyCode.E })
AbilityController.ULTIMATE_KEY = Enum.KeyCode.G
-- On a pad: the face buttons A leaves free (it jumps), the ultimate on the top one.
AbilityController.PAD_KEYS = table.freeze({ Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonB })
AbilityController.PAD_ULTIMATE_KEY = Enum.KeyCode.ButtonY
-- The class the server has this player on, its slots (the ultimate last) and the ultimate's meter.
AbilityController.Class = AbilitiesCore.ClassOf(nil)
AbilityController.Slots = {} :: { TSlot }
AbilityController.Charge = 0
-- os.clock the meter last filled, and the GameClock until which this player's own ultimate is out (0 for none) and
-- how long it lasts (Local's, copied each frame for the HUD).
AbilityController.ChargedAt = -math.huge
AbilityController.BeamUntil = 0
AbilityController.BeamSeconds = 0
-- os.clock CHARGE NOW last filled the meter, and the kills it held before.
AbilityController.BoughtAt = -math.huge
AbilityController.BoughtFrom = 0

local selfRoot: BasePart? = nil
local selfHumanoid: Humanoid? = nil

-- `class`'s ability in `slot` at its level in `levels` (each slot's, the ultimate last).
local function leveledAt(class: TData.TClass, levels: { number }, slot: number): TData.TAbility
	return AbilitiesCore.AtLevel(AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility, levels[slot] or 1)
end

local function setClass(class: TData.TClass, levels: { number })
	-- The same class re-levelled in place, so a State that only brings the levels keeps each slot's cooldown.
	if AbilityController.Class == class and #AbilityController.Slots > 0 then
		for slot, state in AbilityController.Slots do
			state.Ability = leveledAt(class, levels, slot)
		end
		return
	end

	AbilityController.Class = class
	local slots = table.create(#class.Abilities + 1)
	for slot = 1, #class.Abilities + 1 do
		slots[slot] = {
			Ability = leveledAt(class, levels, slot),
			ReadyAt = 0,
			UsedAt = -math.huge,
			DeniedAt = -math.huge,
			Casts = 0,
		}
	end

	AbilityController.Slots = slots
end

-- What the crosshair is over on the arena (never an enemy: a doll and a beam come down on the floor), or the floor's
-- height under the ray where it meets nothing.
local function aimPoint(root: BasePart): Vector3
	local eye, direction = WeaponController.PointerRay()
	local result = sightCast(eye, direction * Tune.AIM_RANGE)
	if result then return result.Position end

	local feetY = root.Position.Y - 3
	if direction.Y < -0.01 then return eye + direction * math.min((feetY - eye.Y) / direction.Y, Tune.AIM_RANGE) end
	local out = eye + direction * Tune.AIM_RANGE
	return Vector3.new(out.X, feetY, out.Z)
end

-- What `slot`'s next cast costs, and what an ability cools for and needs, after the local player's cards, worked out
-- as the server does.
function AbilityController.CostOf(slot: TSlot): number
	local price = AbilitiesCore.CastCost(slot.Ability, slot.Casts)
	return UpgradesCore.Cost(price, UpgradePickController.GetStat(EUpgradesIds.Discount))
end

function AbilityController.CooldownOf(ability: TData.TAbility): number
	local haste = UpgradePickController.GetStat(EUpgradesIds.Haste) + wornEquipment.StatOf("Haste")
	return UpgradesCore.Cooldown(ability.Cooldown or 0, haste)
end

function AbilityController.ChargeKillsOf(ability: TData.TAbility): number
	return UpgradesCore.ChargeKills(
		ability.ChargeKills or math.huge,
		UpgradePickController.GetStat(EUpgradesIds.Overcharge)
	)
end

-- Uses the ability in `slot` where the crosshair is. Refused here, for the HUD to show it, when the match is stopped,
-- the body is down, the ultimate is already out, the slot is not ready or its Gold is short; the server checks them
-- all again.
function AbilityController.Cast(slot: number)
	local state = AbilityController.Slots[slot]
	if not state then return end
	local ability = state.Ability
	local root, humanoid = selfRoot, selfHumanoid
	local now = os.clock()
	local gameNow = TimeCore.GameClock
	local isStanding = root ~= nil and humanoid ~= nil and humanoid.Health > 0 and Local.Id ~= 0
	local isCharged = AbilityController.Charge >= AbilityController.ChargeKillsOf(ability)
	local isReady = if ability.Cooldown then gameNow >= state.ReadyAt else gameNow >= Local.UltimateUntil and isCharged
	local canPay = MatchController.Gold >= AbilityController.CostOf(state)
	if TimeCore.IsPaused or not isStanding or not isReady or not canPay then
		state.DeniedAt = now
		return
	end

	local aim = aimPoint(root :: BasePart)
	ClientNetworkAbilities.Cast.Fire(slot, aim)
	state.UsedAt = now
	state.ReadyAt = gameNow + AbilityController.CooldownOf(ability)
	CameraController.SetRecoilSpring(18, 0.6, 0.25)
	KINDS[ability.Kind].CastAhead(ability, root :: BasePart, aim)
end

-- On the match's clock, as the server's are: a pick's hold or the console's time scale slows them with everything else.
local function step(dt: number)
	local now = TimeCore.GameClock
	local gameDt = TimeCore.GetDeltaTime(dt)
	for _, kind in KINDS do
		if kind.Step then kind.Step(now, gameDt) end
	end

	AbilityController.BeamUntil = Local.UltimateUntil
	AbilityController.BeamSeconds = Local.UltimateSeconds
end

ServerNetworkAbilities.State.On(function(classId: number, levels: { number }, casts: { number }, charge: number)
	-- Sent as each character is ready, which is once every client knows its id: this is where the local one is read.
	Local.Id = CharacterController.GetLocalCharacterId() or 0
	setClass(AbilitiesCore.ClassOf(classId), levels)
	for slot, state in AbilityController.Slots do
		state.Casts = casts[slot] or 0
	end

	local ultimate = AbilityController.Slots[AbilitiesCore.UltimateSlot(AbilityController.Class)]
	local needed = AbilityController.ChargeKillsOf(ultimate.Ability)
	if charge >= needed and AbilityController.Charge < needed then AbilityController.ChargedAt = os.clock() end
	AbilityController.Charge = charge
end)

-- Comes just before the State that fills the meter.
ServerNetworkAbilities.UltimateBought.On(function(from: number)
	AbilityController.BoughtAt = os.clock()
	AbilityController.BoughtFrom = from
end)

-- What the clock does not hold by itself: the particles already thrown.
TimeCore.OnTimeScaleChange:Connect(function(scale: number)
	burstLayers.SetTimeScale(scale)
end)

AbilityController.OnSelfCharacterAdded = function(character)
	Local.Character = character
	selfRoot = character.HumanoidRootPart
	selfHumanoid = character.Humanoid
	Local.Id = 0
end :: TCharacterEvents.OnCharacterAdded

AbilityController.OnSelfCharacterRemoving = function()
	for _, kind in KINDS do
		if kind.SelfRemoving then kind.SelfRemoving() end
	end

	Local.Character = nil
	selfRoot = nil
	selfHumanoid = nil
	Local.Id = 0
end :: TCharacterEvents.OnCharacterRemoving

-- A pad's ability button pressed while a menu or the pad's selection is up belongs to the menu (B going back out of
-- the settings, X on a screen's own action): it never casts. The menus sink these already; this holds if a menu's bind
-- and the press cross in one frame.
local function isPadKeyBusy(input: InputObject): boolean
	if string.sub(input.UserInputType.Name, 1, 7) ~= "Gamepad" then return false end
	return GamepadController.IsMenuOpen() or GuiService.SelectedObject ~= nil
end

AbilityController.OnStart = function()
	setClass(AbilityController.Class, {})
	for slot, key in AbilityController.KEYS do
		ContextActionService:BindAction(`Ability{slot}`, function(_, state, input: InputObject)
			if state == Enum.UserInputState.Begin and not isPadKeyBusy(input) then AbilityController.Cast(slot) end
			return Enum.ContextActionResult.Sink
		end, false, key, AbilityController.PAD_KEYS[slot])
	end

	ContextActionService:BindAction("Ultimate", function(_, state, input: InputObject)
		if state == Enum.UserInputState.Begin and not isPadKeyBusy(input) then
			AbilityController.Cast(AbilitiesCore.UltimateSlot(AbilityController.Class))
		end
		return Enum.ContextActionResult.Sink
	end, false, AbilityController.ULTIMATE_KEY, AbilityController.PAD_ULTIMATE_KEY)

	-- After WeaponController's PreRender, so the aim is the view as shown.
	RunService.PreRender:Connect(step)
end

return Ignis.Register(AbilityController)
