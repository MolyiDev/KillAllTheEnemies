-- The local player's class: its ability keys and what the HUD shows of them (cooldowns, the ultimate's meter), in a
-- match or in the lobby's shooting range, whichever set the field (SetField). It tells the server only a slot and where
-- it aimed (Abilities.Cast); what happens is the server's (the match's AbilityService, the range's
-- RangeAbilitiesService). How every player's casts look is their kind's (Kinds/, one module a TAbilityKind), the
-- caster's own drawn ahead of the server's word so the hands answer at once.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local CharacterController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CharacterController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local cannotAfford = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cannotAfford)
local burstLayers = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.burstLayers)
local domeFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.domeFx)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local BullRush = require(script.Kinds.BullRush)
local Cauldron = require(script.Kinds.Cauldron)
local CorpseLance = require(script.Kinds.CorpseLance)
local Decoy = require(script.Kinds.Decoy)
local Doomsday = require(script.Kinds.Doomsday)
local FoamCannon = require(script.Kinds.FoamCannon)
local Frenzy = require(script.Kinds.Frenzy)
local GhostAxe = require(script.Kinds.GhostAxe)
local GraveGrasp = require(script.Kinds.GraveGrasp)
local MidnightRide = require(script.Kinds.MidnightRide)
local OrbitalCannon = require(script.Kinds.OrbitalCannon)
local PotionToss = require(script.Kinds.PotionToss)
local Shatter = require(script.Kinds.Shatter)
local StoneWard = require(script.Kinds.StoneWard)
local Awakening = require(script.Kinds.Awakening)
local BigBite = require(script.Kinds.BigBite)
local Overgrowth = require(script.Kinds.Overgrowth)
local SpitterPod = require(script.Kinds.SpitterPod)
local Doom = require(script.Passives.Doom)
local Horns = require(script.Passives.Horns)
local StoneHeart = require(script.Passives.StoneHeart)
local ToadRide = require(script.Movements.ToadRide)
local Local = require(script.Local)
local Steer = require(script.Steer)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Types)

local ServerNetworkAbilities = Network.Server.Abilities
local ClientNetworkAbilities = Network.Client.Abilities
-- The PlayerModule's controls say where the keys point while an ability runs the body (Steer.Keys).
local PlayerModule = require(Players.LocalPlayer.PlayerScripts:WaitForChild("PlayerModule") :: ModuleScript) :: any
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

-- The client side of each TAbilityKind: a new kind is a module in Kinds/ and its line here (and in AbilityService's).
local KINDS: { [TData.TAbilityKind]: Types.TKind } = table.freeze({
	BullRush = BullRush,
	Cauldron = Cauldron,
	CorpseLance = CorpseLance,
	Decoy = Decoy,
	Doomsday = Doomsday,
	FoamCannon = FoamCannon,
	Frenzy = Frenzy,
	GhostAxe = GhostAxe,
	GraveGrasp = GraveGrasp,
	MidnightRide = MidnightRide,
	OrbitalCannon = OrbitalCannon,
	PotionToss = PotionToss,
	StoneWard = StoneWard,
	Shatter = Shatter,
	Awakening = Awakening,
	BigBite = BigBite,
	SpitterPod = SpitterPod,
	Overgrowth = Overgrowth,
})

-- The client side of each class passive that does something: a module in Passives/ and its line here.
local PASSIVES: { [TData.TPassiveKind]: Types.TPassive } = table.freeze({
	Doom = Doom,
	Horns = Horns,
	StoneHeart = StoneHeart,
})

-- A Movement look whose class has no passive of its own to draw it from: a module in Movements/ and its line here.
local MOVEMENTS: { Types.TPassive } = table.freeze({ ToadRide })

local Tune = table.freeze({
	AIM_RANGE = 400,
	-- An ability's move is handed to the body just after the PlayerModule's own (its ControlModule's render step).
	STEER_PRIORITY = Enum.RenderPriority.Input.Value + 1,
})

-- One slot as the HUD draws it.
export type TSlot = {
	Ability: TData.TAbility,
	-- When it can next be cast (TimeCore.GameClock: step works it out from the two below), and the last time it was
	-- used and the last time a press was refused (os.clock, the HUD's gestures).
	ReadyAt: number,
	-- TimeCore.GameClock it was last cast and its own cooldown from then is over: empowered by an ultimate
	-- (Local.EmpoweredUntil), it is ready by its last cast and the ultimate's cooldown instead.
	CastAt: number,
	CooledAt: number,
	UsedAt: number,
	DeniedAt: number,
	-- Casts paid for this run, as the server last said: the slot's price.
	Casts: number,
}

local AbilityController = {}

-- The abilities' actions by slot (their keys are the player's, KeybindsCore), and the ultimate's.
AbilityController.ACTIONS = table.freeze({ EKeybinds.AbilityOne, EKeybinds.AbilityTwo })
AbilityController.ULTIMATE_ACTION = EKeybinds.Ultimate
-- The class the server has this player on, its slots (the ultimate last) and the ultimate's meter.
AbilityController.Class = AbilitiesCore.ClassOf(nil)
AbilityController.Slots = {} :: { TSlot }
AbilityController.Charge = 0
-- Casts cost nothing and wait for nothing: the console's `cooldowns off`, as the server last said.
AbilityController.IsCooldownFree = false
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
local field: Types.TField? = nil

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
			CastAt = -math.huge,
			CooledAt = 0,
			UsedAt = -math.huge,
			DeniedAt = -math.huge,
			Casts = 0,
		}
	end

	AbilityController.Slots = slots
end

-- What the crosshair is over on the arena or the range's hall (WeaponController.SightParams: never an enemy, a doll
-- and a beam come down on the floor), or the floor's height under the ray where it meets nothing.
local function aimPoint(root: BasePart): Vector3
	local eye, direction = WeaponController.PointerRay()
	local result = sightCast(eye, direction * Tune.AIM_RANGE, WeaponController.SightParams)
	local point: Vector3
	if result then
		point = result.Position
	else
		local feetY = root.Position.Y - 3
		if direction.Y < -0.01 then
			point = eye + direction * math.min((feetY - eye.Y) / direction.Y, Tune.AIM_RANGE)
		else
			local out = eye + direction * Tune.AIM_RANGE
			point = Vector3.new(out.X, feetY, out.Z)
		end
	end
	if domes.IsAny() then point = domes.Clip(root.Position, point, 0.25) :: any end
	return point
end

local function sight(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, WeaponController.SightParams)
end

Local.AimPoint = aimPoint
Local.Sight = sight

-- Sets where abilities are cast (the place's own, as it starts): until then nothing casts.
function AbilityController.SetField(next: Types.TField)
	field = next
end

-- Whether an ultimate empowers `ability` for the local player now: free, and back by the ultimate's own cooldown.
local function isEmpowered(ability: TData.TAbility): boolean
	if not ability.Cooldown or TimeCore.GameClock >= Local.EmpoweredUntil then return false end
	local kinds = Local.EmpoweredKinds
	return kinds == nil or kinds[ability.Kind] == true
end

-- What the local player's run cards add up to for `upgradeId`.
local function cardStat(upgradeId: number): number
	return if field then field.Stat(upgradeId) else 0
end

-- What `slot`'s next cast costs, and what an ability cools for and needs, after the local player's cards, worked out
-- as the server does. Free where the field pays nothing.
function AbilityController.CostOf(slot: TSlot): number
	if not field or not field.Gold or AbilityController.IsCooldownFree then return 0 end
	if isEmpowered(slot.Ability) then return 0 end
	local price = AbilitiesCore.CastCost(slot.Ability, slot.Casts)
	return UpgradesCore.Cost(price, cardStat(EUpgradesIds.Discount) + wornEquipment.StatOf("Discount"))
end

-- An ability's own cooldown, whatever an ultimate does to it.
local function ownCooldown(ability: TData.TAbility): number
	if AbilityController.IsCooldownFree then return 0 end
	local haste = cardStat(EUpgradesIds.Haste) + wornEquipment.StatOf("Haste")
	return UpgradesCore.Cooldown(ability.Cooldown or 0, haste)
end

function AbilityController.CooldownOf(ability: TData.TAbility): number
	if isEmpowered(ability) then return Local.EmpoweredCooldown end
	return ownCooldown(ability)
end

function AbilityController.ChargeKillsOf(ability: TData.TAbility): number
	return UpgradesCore.ChargeKills(
		ability.ChargeKills or math.huge,
		cardStat(EUpgradesIds.Overcharge) + wornEquipment.StatOf("UltimateCharge")
	)
end

-- Uses the ability in `slot` where the crosshair is. Refused here, for the HUD to show it, when the field allows no
-- cast, the match is stopped, the body is down, the ultimate is already out, the slot is not ready or its Gold is
-- short; the server checks them all again. A press while the slot's last cast is still out is its kind's to take
-- (Recast). On a quick field the slot waits for the server's word once cast (Abilities.Cooling).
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
	local gold = if field then field.Gold else nil
	local kind = KINDS[ability.Kind]
	local own = if kind and kind.Price and root then kind.Price(ability, aimPoint(root), root) else nil
	local cost = if AbilityController.IsCooldownFree
		then 0
		elseif own then UpgradesCore.Cost(own, cardStat(EUpgradesIds.Discount) + wornEquipment.StatOf("Discount"))
		else AbilityController.CostOf(state)
	local canPay = gold == nil or gold() >= cost
	local canCast = field ~= nil and field.CanCast()
	-- An ability designed and not built yet has no kind: its press does nothing.
	if not kind then return end
	local recast = kind.Recast
	if recast and canCast and isStanding and not TimeCore.IsPaused then
		local aim = aimPoint(root :: BasePart)
		local isTaken = recast(ability, root :: BasePart, aim)
		if isTaken then ClientNetworkAbilities.Cast.Fire(slot, aim) end
		if isTaken ~= nil then return end
	end
	if not canCast or TimeCore.IsPaused or not isStanding or not isReady or not canPay then
		state.DeniedAt = now
		if canCast and isStanding and isReady and not canPay then cannotAfford("RunAbility", ability.Id) end
		return
	end
	local aim = aimPoint(root :: BasePart)
	local aimAt = kind.AimAt
	if aimAt then aim = aimAt(ability, aim, root :: BasePart) end
	local shelter = if domes.IsAny() then domes.Around((root :: BasePart).Position) else nil
	if shelter then
		local clipped, wasClipped = domes.ClipTo(shelter, (root :: BasePart).Position, aim, 0.25)
		if wasClipped then
			aim = clipped :: any
			domeFx.StrikeDome(shelter, aim, 1.35)
		elseif vector.magnitude(aim - shelter.Center) >= shelter.Radius - 1.5 then
			domeFx.StrikeDome(shelter, aim, 1.35)
		end
	end
	ClientNetworkAbilities.Cast.Fire(slot, aim)
	state.UsedAt = now
	state.CastAt = gameNow
	if field and field.IsQuick then
		state.CooledAt = math.huge
		state.ReadyAt = math.huge
	else
		state.CooledAt = gameNow + ownCooldown(ability)
		state.ReadyAt = gameNow + AbilityController.CooldownOf(ability)
	end
	CameraController.SetRecoilSpring(18, 0.6, 0.25)
	kind.CastAhead(ability, root :: BasePart, aim)
end

-- The slot the local player has `kindName` in (a kind asking for its own press: Wants), or nil.
local function slotOf(kindName: TData.TAbilityKind): number?
	for slot, state in AbilityController.Slots do
		if state.Ability.Kind == kindName then return slot end
	end
	return nil
end

-- On the match's clock, as the server's are: a pick's hold or the console's time scale slows them with everything else.
local function step(dt: number)
	local now = TimeCore.GameClock
	local gameDt = TimeCore.GetDeltaTime(dt)
	for name, kind in KINDS do
		if kind.Step then kind.Step(now, gameDt) end
		local wants = kind.Wants
		local slot = if wants and wants() then slotOf(name) else nil
		if slot then AbilityController.Cast(slot) end
	end
	for _, passive in PASSIVES do
		if passive.Step then passive.Step(now, gameDt) end
	end
	for _, movement in MOVEMENTS do
		if movement.Step then movement.Step(now, gameDt) end
	end

	-- An ability is ready by its own cooldown, or empowered by its last cast and the ultimate's.
	for _, state in AbilityController.Slots do
		if not state.Ability.Cooldown then continue end
		state.ReadyAt = if isEmpowered(state.Ability)
			then math.min(state.CooledAt, state.CastAt + Local.EmpoweredCooldown)
			else state.CooledAt
	end

	AbilityController.BeamUntil = Local.UltimateUntil
	AbilityController.BeamSeconds = Local.UltimateSeconds
end

ServerNetworkAbilities.State.On(
	function(classId: number, levels: { number }, casts: { number }, charge: number, isCooldownFree: boolean)
		-- Sent as each character is ready, which is once every client knows its id: this is where the local one is read.
		Local.Id = CharacterController.GetLocalCharacterId() or 0
		setClass(AbilitiesCore.ClassOf(classId), levels)
		-- Set free, every slot cooling is ready now, as the server has it.
		local isFreed = isCooldownFree and not AbilityController.IsCooldownFree
		AbilityController.IsCooldownFree = isCooldownFree
		for slot, state in AbilityController.Slots do
			state.Casts = casts[slot] or 0
			if isFreed then state.CooledAt = 0 end
		end

		local ultimate = AbilityController.Slots[AbilitiesCore.UltimateSlot(AbilityController.Class)]
		local needed = AbilityController.ChargeKillsOf(ultimate.Ability)
		if charge >= needed and AbilityController.Charge < needed then AbilityController.ChargedAt = os.clock() end
		AbilityController.Charge = charge
	end
)

-- A quick field's word on an ability's slot: it can be cast again in `seconds` (its last cast is over, or a press was
-- refused).
ServerNetworkAbilities.Cooling.On(function(slot: number, seconds: number)
	local state = AbilityController.Slots[slot]
	if not state then return end
	state.CooledAt = TimeCore.GameClock + seconds
	state.ReadyAt = state.CooledAt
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

	Steer.Run(nil)
	Local.Character = nil
	Local.EmpoweredUntil = 0
	Local.EmpoweredKinds = nil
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
	for slot, action in AbilityController.ACTIONS do
		KeybindsController.Bind(action, function(isDown: boolean, input: InputObject)
			if isDown and not isPadKeyBusy(input) then AbilityController.Cast(slot) end
		end)
	end

	KeybindsController.Bind(AbilityController.ULTIMATE_ACTION, function(isDown: boolean, input: InputObject)
		if isDown and not isPadKeyBusy(input) then
			AbilityController.Cast(AbilitiesCore.UltimateSlot(AbilityController.Class))
		end
	end)

	-- An ability running the body (Steer) has the last word on where it walks, and it does not jump meanwhile.
	RunService:BindToRenderStep("AbilitySteer", Tune.STEER_PRIORITY, function()
		local way = Steer.Way
		if not way then return end
		local keys = PlayerModule:GetControls():GetMoveVector()
		local view = Workspace.CurrentCamera.CFrame
		local ahead = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
		local right = Vector3.new(view.RightVector.X, 0, view.RightVector.Z)
		Steer.Keys = if ahead.Magnitude > 1e-3 and right.Magnitude > 1e-3
			then right.Unit * keys.X - ahead.Unit * keys.Z
			else Vector3.zero
		Players.LocalPlayer:Move(way, false)
		local humanoid = selfHumanoid
		if humanoid then humanoid.Jump = false end
	end)

	-- After WeaponController's PreRender, so the aim is the view as shown.
	RunService.PreRender:Connect(frameLabel("AbilityController", step))
end

return Ignis.Register(AbilityController)
