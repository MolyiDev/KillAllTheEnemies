-- Classes and their abilities on the server: the class each player plays, their cooldowns, the ultimate's meter
-- (filled by kills, never by time) and the cast request, on the field the place sets (SetField: a match's arena, or
-- the lobby's shooting range). The client sends a slot and where it aimed (Abilities.Cast); what that slot is and
-- whether it is ready are worked out here, and what the cast does is its kind's (Kinds/, one module a TAbilityKind),
-- which reaches bodies only through the field.
--
-- Every area hit is one Field.Damage a blow, never a call per body.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local CharacterIdsService = require(ServerScriptService.GlobalServer.Services.CharacterIdsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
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
local SlimeBall = require(script.Kinds.SlimeBall)
local BouncePad = require(script.Kinds.BouncePad)
local GiantSlime = require(script.Kinds.GiantSlime)
local FireBreath = require(script.Kinds.FireBreath)
local FireTornado = require(script.Kinds.FireTornado)
local DragonForm = require(script.Kinds.DragonForm)
local Doom = require(script.Passives.Doom)
local Horns = require(script.Passives.Horns)
local StoneHeart = require(script.Passives.StoneHeart)
local Wildfire = require(script.Passives.Wildfire)
local Corpses = require(script.Corpses)
local Empower = require(script.Empower)
local Field = require(script.Field)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)
local Types = require(script.Types)

local ServerNetworkAbilities = Network.Server.Abilities
local ClientNetworkAbilities = Network.Client.Abilities
local ServerNetworkStall = NetworkMeta.Server.Stall
local ServerNetworkHeld = NetworkMeta.Server.Held

-- The code behind each TAbilityKind: a new kind is a module in Kinds/ and its line here (and in AbilityController's).
-- The analyzer checks each entry's key and shape, not that every kind has one.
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
	SlimeBall = SlimeBall,
	BouncePad = BouncePad,
	GiantSlime = GiantSlime,
	FireBreath = FireBreath,
	FireTornado = FireTornado,
	DragonForm = DragonForm,
})

-- The code behind each class passive that does something: a module in Passives/ and its line here.
local PASSIVES: { [TData.TPassiveKind]: Types.TPassive } = table.freeze({
	Doom = Doom,
	Horns = Horns,
	StoneHeart = StoneHeart,
	Wildfire = Wildfire,
})

local Tune = table.freeze({
	-- A cast is accepted this much early against its cooldown: the caster's client counts it down on its own clock.
	COOLDOWN_TOLERANCE = 0.9,
	-- A meter this near full is full: its charge goes out rounded (f32), and the client must never read full first.
	CHARGE_TOLERANCE = 0.001,
})

type TLoadout = {
	Class: TData.TClass,
	-- Each slot's level (the ultimate last), and the ability it casts at that level.
	Levels: { number },
	Abilities: { TData.TAbility },
	-- The field's clock each slot can next be cast at, and was last cast at (empowered, a slot comes back by its last
	-- cast alone: Empower).
	ReadyAt: { [number]: number },
	CastAt: { [number]: number },
	-- Casts each slot has paid for this run: its price (AbilitiesCore.CastCost).
	Casts: { number },
	-- What the kills have charged the ultimate so far, against its ChargeKills.
	Charge: number,
	-- On a quick field: the slots whose last cast is not done yet, and when the ultimate's meter fills again (nil: it
	-- is not waiting).
	Pending: { [number]: true },
	ChargeAt: number?,
}

local AbilityService = {}

-- The class every player plays this run whatever their save says (the tutorial's Human), nil for their own: set before
-- the run's loadouts are read (ResetRun).
AbilityService.RunClass = nil :: number?

-- (player, ability, isUltimate, root) A cast went out, paid and its kind told: what a cast sets off beside it (a
-- relic's).
AbilityService.OnCast = Signal.new()
-- (player, pose) A player's Decoy stands and does that pose or dance (a decoyPose name).
AbilityService.OnDecoyStood = Decoy.OnStood

local loadouts: { [Player]: TLoadout } = {}
-- Each player's bought abilities on the hotbar (AbilitiesCore.CHARGED_SLOT on): a slot an ability, its copies stacked in
-- it, at the level it was bought at, in the hotbar's order (the newest last), the field's clock the next can go at, and
-- the last one cast (a press of any of them while it is still out is its kind's: Recast).
type TCharges = {
	Abilities: { TData.TAbility },
	Levels: { number },
	Counts: { number },
	ReadyAt: number,
	Last: TData.TAbility?,
}
local charges: { [Player]: TCharges } = {}
-- Whose hotbar copies everybody was last told are there (Held.Charges): an empty list is told once, then no more.
local chargesTold: { [Player]: true? } = {}
-- Whoever the console's `cooldowns off` set free: casts that cost nothing and wait for nothing (SetCooldownFree).
local cooldownFree: { [Player]: true } = {}
-- Each passive's standing holders this frame, and the records they are written in: both reused.
local holders: { Types.TCaster } = {}
local holderRecords: { Types.TCaster } = {}
-- The field's clock at the last step.
local lastClock: number? = nil

local function sendState(player: Player, loadout: TLoadout)
	ServerNetworkAbilities.State.Fire(
		player,
		loadout.Class.Id,
		loadout.Levels,
		loadout.Casts,
		loadout.Charge,
		cooldownFree[player] == true
	)
end

local function ultimateOf(loadout: TLoadout): TData.TAbility
	return loadout.Abilities[AbilitiesCore.UltimateSlot(loadout.Class)]
end

-- The kills `player`'s ultimate needs, after their Overcharge.
local function chargeKillsOf(player: Player, loadout: TLoadout): number
	local kills = ultimateOf(loadout).ChargeKills or 0
	local field = Field.Current
	return UpgradesCore.ChargeKills(kills, if field then field.Stat(player, "UltimateCharge") else 0)
end

-- The class `profile` plays (the default with none, or with its own switched off), each slot's level and the ability it casts at that level.
local function classOf(profile: TProfile.TProfile?): (TData.TClass, { number }, { TData.TAbility })
	local class = AbilitiesCore.PlayedClass(
		if AbilityService.RunClass then AbilityService.RunClass elseif profile then profile.SelectedClass else nil
	)
	local levels = AbilitiesCore.SlotLevels(if profile then profile.AbilityLevels else nil, class)
	local abilities = table.create(#levels)
	for slot, level in levels do
		abilities[slot] = AbilitiesCore.AtLevel(AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility, level)
	end

	return class, levels, abilities
end

-- The class a player plays, and its abilities' levels, are the profile's the first time it is asked this run: the
-- lobby is where they change. Asked before the profile is open (a friend coming into a run, whose line on the squad
-- screen goes out at once), it is everybody's default and not kept, or the run would play it. On a quick field the
-- ultimate starts full.
local function loadoutOf(player: Player): TLoadout
	local loadout = loadouts[player]
	if loadout then return loadout end

	local profile = DatabaseService.Get(player)
	local class, levels, abilities = classOf(profile)
	local made: TLoadout = {
		Class = class,
		Levels = levels,
		Abilities = abilities,
		ReadyAt = {},
		CastAt = {},
		Casts = table.create(#levels, 0),
		Charge = 0,
		Pending = {},
		ChargeAt = nil,
	}
	local field = Field.Current
	if field and field.QuickSeconds then made.Charge = chargeKillsOf(player, made) end
	if profile then loadouts[player] = made end
	return made
end

-- Whether `player`'s last cast of `ability` is still out (a beam burning).
local function isOut(player: Player, ability: TData.TAbility): boolean
	local kind = KINDS[ability.Kind]
	local isOutOf = if kind then kind.IsOut else nil
	return isOutOf ~= nil and isOutOf(player)
end

-- Whether `player`'s last cast of `ability` is still at work: out, or busy (a doll standing).
local function isBusy(player: Player, ability: TData.TAbility): boolean
	if isOut(player, ability) then return true end
	local kind = KINDS[ability.Kind]
	local isBusyOf = if kind then kind.IsBusy else nil
	return isBusyOf ~= nil and isBusyOf(player)
end

-- Tells `player`'s client what their bought abilities' slots hold, and where the newest came from (`from`, a stall's
-- pad).
local function sendCharges(player: Player, from: Vector3?)
	local held = charges[player]
	local list = {}
	local shown = {}
	if held then
		for index, ability in held.Abilities do
			list[index] = { Id = ability.Id, Level = held.Levels[index], Count = held.Counts[index] }
			shown[index] = { Id = ability.Id, Count = held.Counts[index] }
		end
	end
	ServerNetworkStall.Charges.Fire(player, list, from or Vector3.zero)
	-- Everybody's squad screen, once this player has held any (a place that never gives them, the lobby, never sends
	-- it: nobody there listens).
	if #shown == 0 and not chargesTold[player] then return end
	chargesTold[player] = #shown > 0 or nil
	ServerNetworkHeld.Charges.FireAll(player, shown)
end

-- Whether `player`'s hotbar has room for one more of `ability`: its stack's, or a free slot.
function AbilityService.CanTakeCharge(player: Player, ability: TData.TAbility): boolean
	local held = charges[player]
	return held == nil or AbilitiesCore.HasRoomFor(held.Abilities, held.Counts, ability.Id)
end

-- The hotbar slot `held` keeps `ability`'s copies in, or nil.
local function stackOf(held: TCharges, ability: TData.TAbility): number?
	for index, bought in held.Abilities do
		if bought.Id == ability.Id then return index end
	end
	return nil
end

-- `ability` (any class's own, never an ultimate) on `player`'s hotbar, at their own level of it (1 unless they upgraded
-- it in the lobby), its client told where it came `from`: one more on its stack, or a slot of its own after the last, so
-- no slot already bought changes its key. False with no room (CanTakeCharge).
function AbilityService.GiveCharge(player: Player, ability: TData.TAbility, from: Vector3?): boolean
	local class = AbilitiesCore.OwnerOf(ability)
	if not class or not AbilityService.CanTakeCharge(player, ability) then return false end
	local held = charges[player]
	if not held then
		held = { Abilities = {}, Levels = {}, Counts = {}, ReadyAt = 0, Last = nil }
		charges[player] = held
	end
	local index = stackOf(held, ability)
	if index then
		held.Counts[index] += 1
	else
		local profile = DatabaseService.Get(player)
		local level = AbilitiesCore.LevelOf(if profile then profile.AbilityLevels else nil, class, ability)
		table.insert(held.Abilities, AbilitiesCore.AtLevel(ability, level))
		table.insert(held.Levels, level)
		table.insert(held.Counts, 1)
	end
	sendCharges(player, from)
	return true
end

-- Where abilities play from now on: the place's own, set once as it starts.
function AbilityService.SetField(field: Types.TField)
	Field.Current = field
end

-- A new run: every meter empty, every cooldown over, nothing left standing from the last one.
function AbilityService.ResetRun()
	for _, kind in KINDS do
		if kind.Clear then kind.Clear() end
	end
	for _, passive in PASSIVES do
		if passive.Clear then passive.Clear() end
	end

	Corpses.Clear()
	table.clear(loadouts)
	table.clear(charges)
	for _, player in Players:GetPlayers() do
		sendState(player, loadoutOf(player))
		sendCharges(player)
	end
end

-- What `player` placed on the field (statues, pods) breaks: they walked off it (out of the shooting range) or play
-- another class now.
function AbilityService.Withdraw(player: Player)
	for _, kind in KINDS do
		if kind.Withdraw then kind.Withdraw(player) end
	end
end

-- Tells `player`'s client its class and what its meter holds (a place's moment for it: the range walked into, a class
-- or level picked there). On a quick field the class and levels are read again, as they change in the lobby. With a
-- cast still at work the slots and meter keep waiting (walking out and back in skips no wait) and only the levels
-- change, unless the class did: nothing would ask again once the cast is done, and the old class's casts run out on
-- their own while what it placed breaks at once (Withdraw).
function AbilityService.Sync(player: Player)
	local field = Field.Current
	local loadout = loadouts[player]
	if field and field.QuickSeconds and loadout then
		local class, levels, abilities = classOf(DatabaseService.Get(player))
		local isAtWork = next(loadout.Pending) ~= nil or loadout.ChargeAt ~= nil
		local isNewClass = class ~= loadout.Class
		if isAtWork and not isNewClass then
			loadout.Levels, loadout.Abilities = levels, abilities
		else
			loadouts[player] = nil
		end
		if isNewClass then AbilityService.Withdraw(player) end
	end

	sendState(player, loadoutOf(player))
end

-- `player` plays what their save says from now on, in a run too, where it is otherwise read once (the benchmark's
-- change of class): what they had placed breaks.
function AbilityService.Reload(player: Player)
	AbilityService.Withdraw(player)
	loadouts[player] = nil
	sendState(player, loadoutOf(player))
end

-- `player`'s abilities take the levels their save has now (the console's `level class`), each slot keeping its
-- cooldown and the meter what it holds. A class changed meanwhile is Reload's.
function AbilityService.Relevel(player: Player)
	local loadout = loadouts[player]
	if not loadout then return end
	local class, levels, abilities = classOf(DatabaseService.Get(player))
	if class ~= loadout.Class then return end
	loadout.Levels, loadout.Abilities = levels, abilities
	sendState(player, loadout)
end

-- With `isFree`, `player`'s casts cost nothing and wait for nothing, and their ultimate is full again as soon as its
-- last cast is over (the console's `cooldowns off`), until they leave or it is turned back on. Their client is told
-- and counts down the same.
function AbilityService.SetCooldownFree(player: Player, isFree: boolean)
	cooldownFree[player] = if isFree then true else nil
	local loadout = loadoutOf(player)
	if isFree then table.clear(loadout.ReadyAt) end
	sendState(player, loadout)
end

function AbilityService.IsCooldownFree(player: Player): boolean
	return cooldownFree[player] == true
end

-- The class `player` plays this run. Asked before the run starts, it is the profile's as it stands; the run's start
-- asks again.
function AbilityService.GetClass(player: Player): TData.TClass
	return loadoutOf(player).Class
end

-- Fills `player`'s ultimate (the console's `ult`, and CHARGE NOW). A bought fill is told first, so the client shows it
-- filling instead of the meter jumping.
function AbilityService.FillUltimate(player: Player, isBought: boolean?)
	local loadout = loadoutOf(player)
	if isBought then ServerNetworkAbilities.UltimateBought.Fire(player, loadout.Charge) end
	loadout.Charge = chargeKillsOf(player, loadout)
	sendState(player, loadout)
end

-- Whether a fill would do anything: the meter not full yet, and the ultimate not out (kills do not fill it meanwhile
-- either).
function AbilityService.CanFillUltimate(player: Player): boolean
	local loadout = loadoutOf(player)
	if isOut(player, ultimateOf(loadout)) then return false end
	return loadout.Charge < chargeKillsOf(player, loadout)
end

-- Kills fill the meter, a volley at a time: `charge` is what `killerPlayer`'s are worth together (the match's
-- RoundCore.GetUltimateCharge: an ability's more than a gun's, each less in later waves). Not while the ultimate is out:
-- it would refill itself. Never on a quick field, whose meter fills by itself.
function AbilityService.Killed(killerPlayer: Player?, charge: number)
	local field = Field.Current
	if not killerPlayer or not field or field.QuickSeconds then return end
	local loadout = loadoutOf(killerPlayer)
	if isOut(killerPlayer, ultimateOf(loadout)) then return end
	local needed = chargeKillsOf(killerPlayer, loadout)
	if loadout.Charge >= needed then return end
	local filled = loadout.Charge + charge
	loadout.Charge = if filled >= needed - Tune.CHARGE_TOLERANCE then needed else filled
	sendState(killerPlayer, loadout)
end

-- A body is leaving the field: what the kinds keep on it goes.
function AbilityService.BodyRemoving(body: Types.TBody)
	for _, kind in KINDS do
		if kind.BodyRemoving then kind.BodyRemoving(body) end
	end
	for _, passive in PASSIVES do
		if passive.BodyRemoving then passive.BodyRemoving(body) end
	end
	-- After the Doom passive, which reads the body's Grasp stamp to lay its bones.
	Corpses.Forget(body)
end

-- A blow landing on `player`'s character, through what their casts do to blows (Frenzy's): what is left of it.
function AbilityService.Guard(player: Player, amount: number): number
	for _, kind in KINDS do
		if kind.Guard then amount = kind.Guard(player, amount) end
	end

	return amount
end

-- Monster `body` struck `player`'s character: every blow it aims, whether or not it hurts (the Stone Heart's).
function AbilityService.Struck(player: Player, body: Types.TBody)
	for _, passive in PASSIVES do
		if passive.Struck then passive.Struck(player, body) end
	end
end

-- A press on an ability refused on a quick field: the client waits for the slot's word, so it is told when it can
-- try again (nothing while its last cast is still at work: it hears once that is done). The ultimate's word is its
-- meter (Abilities.State).
local function refuse(player: Player, loadout: TLoadout, slot: number, now: number)
	local field = Field.Current
	local ability = loadout.Abilities[slot]
	if not field or not field.QuickSeconds or not ability or not ability.Cooldown or loadout.Pending[slot] then
		return
	end
	ServerNetworkAbilities.Cooling.Fire(player, slot, math.max((loadout.ReadyAt[slot] or 0) - now, 0))
end

-- What empowers `player`'s `ability` at `now` (an ultimate's, for its kinds), or nil. Never their ultimate itself.
local function empowerOf(player: Player, ability: TData.TAbility, now: number): Empower.TEmpower?
	if not ability.Cooldown then return nil end
	local empower = Empower.Of(player, now)
	if not empower or (empower.Kinds and not empower.Kinds[ability.Kind]) then return nil end
	return empower
end

-- When `slot` can be cast again: by its own wait, or while `empower` holds (empowerOf), by its last cast and the
-- ultimate's cooldown, whichever is sooner.
local function readyAtOf(loadout: TLoadout, slot: number, empower: Empower.TEmpower?): number
	local readyAt = loadout.ReadyAt[slot] or 0
	if not empower then return readyAt end
	return math.min(readyAt, (loadout.CastAt[slot] or -math.huge) + empower.Cooldown * Tune.COOLDOWN_TOLERANCE)
end

-- A quick field's cast: free, and the slot (the ultimate's meter too) waits for it to be done (stepQuick), unless an
-- ultimate empowers it.
local function castQuick(player: Player, loadout: TLoadout, slot: number, ability: TData.TAbility, now: number): boolean
	if now < readyAtOf(loadout, slot, empowerOf(player, ability, now)) then return false end
	if not ability.Cooldown then
		if loadout.Charge < chargeKillsOf(player, loadout) then return false end
		loadout.Charge = 0
		sendState(player, loadout)
	end
	loadout.ReadyAt[slot] = math.huge
	loadout.CastAt[slot] = now
	loadout.Pending[slot] = true
	return true
end

-- A match's cast: its cooldown over and its Gold paid in the same step (free and quick while empowered, unless its kind
-- prices this cast itself: Price; free and at once for a player set free of cooldowns), or the meter full.
local function castPaid(
	player: Player,
	loadout: TLoadout,
	slot: number,
	ability: TData.TAbility,
	now: number,
	aimPoint: Vector3
): boolean
	local field = Field.Get()
	local cooldown = ability.Cooldown
	if not cooldown then
		if loadout.Charge < chargeKillsOf(player, loadout) then return false end
		loadout.Charge = 0
		sendState(player, loadout)
		return true
	end
	if cooldownFree[player] then
		loadout.ReadyAt[slot] = now
		loadout.CastAt[slot] = now
		return true
	end

	local empower = empowerOf(player, ability, now)
	if now < readyAtOf(loadout, slot, empower) then return false end
	local kind = KINDS[ability.Kind]
	local own = if kind and kind.Price then kind.Price(player, ability, aimPoint) else nil
	if own then
		local cost = UpgradesCore.Cost(own, field.Stat(player, "Discount"))
		if not field.Pay(player, cost, ability.Name) then return false end
	elseif not empower then
		local price = AbilitiesCore.CastCost(ability, loadout.Casts[slot])
		local cost = UpgradesCore.Cost(price, field.Stat(player, "Discount"))
		if not field.Pay(player, cost, ability.Name) then return false end
		loadout.Casts[slot] += 1
	end
	local haste = field.Stat(player, "Haste")
	loadout.ReadyAt[slot] = now + UpgradesCore.Cooldown(cooldown, haste) * Tune.COOLDOWN_TOLERANCE
	loadout.CastAt[slot] = now
	sendState(player, loadout)
	return true
end

-- The standing players whose class has passive `name`, as casters (one list, reused: read it before the next call).
local function holdersOf(name: TData.TPassiveKind): { Types.TCaster }
	local field = Field.Get()
	local count = 0

	table.clear(holders)
	for player, loadout in loadouts do
		local passive = loadout.Class.Passive
		if not passive or passive.Kind ~= name then continue end
		local characterEntity = getCharacterEntityFromPlayer(player)
		local root = if characterEntity then field.Root(characterEntity) else nil
		local instanceId = if characterEntity then World:get(characterEntity, Components.InstanceId) else nil
		if not characterEntity or not root or not instanceId then continue end
		count += 1
		local record = holderRecords[count]
		if record then
			record.Player, record.CharacterEntity, record.InstanceId, record.Root =
				player, characterEntity, instanceId, root
		else
			record = { Player = player, CharacterEntity = characterEntity, InstanceId = instanceId, Root = root }
			holderRecords[count] = record
		end
		holders[count] = record
	end

	return holders
end

-- A cooldown-free player's meter, full again once their ultimate's last cast is no longer out.
local function refillFree()
	for player in cooldownFree do
		local loadout = loadouts[player]
		if not loadout then continue end
		local needed = chargeKillsOf(player, loadout)
		if loadout.Charge >= needed or isOut(player, ultimateOf(loadout)) then continue end
		loadout.Charge = needed
		sendState(player, loadout)
	end
end

-- A quick field's slots: one whose cast is done comes back QuickSeconds later, an ability's client told at once and
-- the ultimate's meter filling then.
local function stepQuick(now: number, quickSeconds: number)
	for player, loadout in loadouts do
		for slot in loadout.Pending do
			local ability = loadout.Abilities[slot]
			if isBusy(player, ability) then continue end
			loadout.Pending[slot] = nil
			loadout.ReadyAt[slot] = now + quickSeconds
			if ability.Cooldown then
				ServerNetworkAbilities.Cooling.Fire(player, slot, quickSeconds)
			else
				loadout.ChargeAt = now + quickSeconds
			end
		end

		local chargeAt = loadout.ChargeAt
		if not chargeAt or now < chargeAt then continue end
		loadout.ChargeAt = nil
		loadout.Charge = chargeKillsOf(player, loadout)
		sendState(player, loadout)
	end
end

-- The bought ability in slot `index` cast, for nothing but one of its copies (its last closes the slot up behind it);
-- never empowered (an
-- ultimate's free casts are its own class's). A press while the last one's cast, or that ability's, is still out is its
-- kind's to take (Recast), as a class's slot's is. A cast or a refusal is answered with the slots as they stand: the
-- client waits for that word before its next cast, so the index it sends names the slot it saw.
local function castCharge(player: Player, caster: Types.TCaster, aimPoint: Vector3, now: number, index: number)
	local held = charges[player]
	if not held then
		sendCharges(player)
		return
	end
	local last = held.Last
	local lastKind = if last then KINDS[last.Kind] else nil
	if last and lastKind and isOut(player, last) then
		if lastKind.Recast then lastKind.Recast(caster, last, aimPoint) end
		return
	end
	local ability = held.Abilities[index]
	local kind = if ability then KINDS[ability.Kind] else nil
	if not ability or not kind then
		sendCharges(player)
		return
	end
	if isOut(player, ability) then
		if kind.Recast then kind.Recast(caster, ability, aimPoint) end
		return
	end
	if now < held.ReadyAt then
		sendCharges(player)
		return
	end

	held.ReadyAt = now + AbilitiesCore.CHARGE_GAP
	held.Counts[index] -= 1
	if held.Counts[index] <= 0 then
		table.remove(held.Abilities, index)
		table.remove(held.Levels, index)
		table.remove(held.Counts, index)
	end
	held.Last = ability
	sendCharges(player)
	Field.Get().Count(player, "Abilities")
	kind.Cast(caster, ability, aimPoint)
	AbilityService.OnCast:Fire(player, ability, false, caster.Root)
end

-- A cast of `slot` at `aimPoint`. The guards are this side's: the field not paused, a character
-- the field lets cast (standing where abilities play, every client knowing it, not picking an upgrade), a slot its
-- class has, its last cast no longer out (a press meanwhile is its kind's to take: Recast), and that slot ready
-- (castPaid's or castQuick's). The reach is clamped by the kind.
local function cast(player: Player, slot: number, aimPoint: Vector3, isScripted: boolean)
	local field = Field.Current
	if not field or field.IsPaused() then return end
	if not isRealPoint(aimPoint) then return end
	local loadout = loadoutOf(player)
	local now = field.Clock()
	local characterEntity, root, instanceId = field.Caster(player)
	if not characterEntity or not root or not instanceId then
		refuse(player, loadout, slot, now)
		return
	end

	local chargeIndex = AbilitiesCore.ChargeIndex(slot)
	if chargeIndex then
		if domes.IsAny() then aimPoint = domes.Clip(root.Position, aimPoint, 0.25) :: any end
		castCharge(
			player,
			{ Player = player, CharacterEntity = characterEntity, InstanceId = instanceId, Root = root },
			aimPoint,
			now,
			chargeIndex
		)
		return
	end
	local ability = loadout.Abilities[slot]
	if not ability then return end
	local kind = KINDS[ability.Kind]
	-- An ability designed and not built yet (a class whose kinds are still to come) casts nothing and costs nothing.
	if not kind then
		refuse(player, loadout, slot, now)
		return
	end
	local caster: Types.TCaster =
		{ Player = player, CharacterEntity = characterEntity, InstanceId = instanceId, Root = root }
	if domes.IsAny() then aimPoint = domes.Clip(root.Position, aimPoint, 0.25) :: any end
	if isOut(player, ability) then
		if kind.Recast then kind.Recast(caster, ability, aimPoint) end
		return
	end

	-- A scripted ability (the tutorial's Decoy out of the pod) is the story's to give: nothing paid, no cooldown.
	local isFree = isScripted and ability.Cooldown ~= nil
	local isCast = if isFree
		then true
		elseif field.QuickSeconds then castQuick(player, loadout, slot, ability, now)
		else castPaid(player, loadout, slot, ability, now, aimPoint)
	if not isCast then
		refuse(player, loadout, slot, now)
		return
	end

	field.Count(player, if ability.Cooldown then "Abilities" else "Ultimates")
	kind.Cast(caster, ability, aimPoint)
	AbilityService.OnCast:Fire(player, ability, ability.Cooldown == nil, root)
end

-- `ability` cast at `aimPoint` by somebody who is no player (a party's bot: `caster.Player` is its stand-in, standIns), with
-- its kind's own rules alone: when, and how strong an ability, is the caller's. False while the last one is still out.
function AbilityService.CastAs(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3): boolean
	local field = Field.Current
	local kind = KINDS[ability.Kind]
	if not field or field.IsPaused() or not kind or not isRealPoint(aimPoint) then return false end
	if isOut(caster.Player, ability) then return false end
	if domes.IsAny() then aimPoint = domes.Clip(caster.Root.Position, aimPoint, 0.25) :: any end
	kind.Cast(caster, ability, aimPoint)
	return true
end

-- Sets off what `player`'s cast of the ability in `slot` left out (a doll standing), its whole effect as at its end: a
-- story's (the tutorial's Decoy popping in the shot that watches it). Nothing for a kind with nothing to set off.
function AbilityService.Detonate(player: Player, slot: number)
	local ability = AbilitiesCore.AbilityAt(AbilityService.GetClass(player), slot)
	local kind = if ability then KINDS[ability.Kind] else nil
	local detonate = if kind then kind.Detonate else nil
	if detonate then detonate(player) end
end

-- A story has `player`'s next cast of slot `slot` stand `seconds`, whatever lands on it, reaching `reach` studs (its
-- kind's Keep); nil seconds takes it back.
function AbilityService.Keep(player: Player, slot: number, seconds: number?, reach: number?)
	local ability = AbilitiesCore.AbilityAt(AbilityService.GetClass(player), slot)
	local kind = if ability then KINDS[ability.Kind] else nil
	local keep = if kind then kind.Keep else nil
	if keep then keep(player, seconds, reach) end
end

-- `player`'s `slot` cast for them at `aimPoint` by the server (the tutorial: the Decoy thrown out of the pod's door, the
-- Cannon called when its prompt was never pressed), with every guard a press has; an ability is free, an ultimate
-- spends its meter.
function AbilityService.CastFor(player: Player, slot: number, aimPoint: Vector3)
	cast(player, slot, aimPoint, true)
end

-- The intent only: a slot and where the crosshair was.
ClientNetworkAbilities.Cast.On(function(player: Player, slot: number, aimPoint: Vector3)
	cast(player, slot, aimPoint, false)
end)

-- A fresh character's client learns its class and what its meter holds: both outlive a death. Sent once every client
-- knows its id, which is where the client reads its own.
CharacterIdsService.OnCharacterReady:Connect(function(_, player: Player)
	AbilityService.Sync(player)
end)

-- The profile is open: the class asked for before it is the real one now.
AbilityService.OnDataLoaded = function(player: Player)
	sendState(player, loadoutOf(player))
end :: TPlayerEvents.OnDataLoaded

AbilityService.OnPlayerDisconnected = function(player: Player)
	for _, kind in KINDS do
		if kind.PlayerLeft then kind.PlayerLeft(player) end
	end
	for _, passive in PASSIVES do
		if passive.PlayerLeft then passive.PlayerLeft(player) end
	end

	Empower.Set(player, nil)
	loadouts[player] = nil
	charges[player] = nil
	chargesTold[player] = nil
	cooldownFree[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- On the field's clock: a stopped match holds every cast. The game seconds a step are the clock's own steps (never
-- back: a new run starts the match's clock again at 0).
RunService.Heartbeat:Connect(function(dt: number)
	local field = Field.Current
	if not field then return end
	local now = field.Clock()
	local gameDt = math.max(now - (lastClock or now), 0)
	lastClock = now
	if field.IsPaused() then return end
	for _, kind in KINDS do
		if kind.Step then kind.Step(now, gameDt, dt) end
	end
	for name, passive in PASSIVES do
		passive.Step(now, gameDt, holdersOf(name))
	end
	refillFree()

	local quickSeconds = field.QuickSeconds
	if quickSeconds then stepQuick(now, quickSeconds) end
end)

return Ignis.Register(AbilityService)
