-- Classes and their abilities on the server: the class each player plays this run, their cooldowns, the ultimate's
-- meter (filled by kills, never by time) and the cast request. The client sends a slot and where it aimed
-- (Abilities.Cast); what that slot is and whether it is ready are worked out here, and what the cast does is its
-- kind's (Kinds/, one module a TAbilityKind).
--
-- Every area hit is one EnemiesService.DamageMultiple a blow, never a call per body.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local CharacterService = require(script.Parent.CharacterService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local QuestProgressService = require(script.Parent.QuestProgressService)
local Decoy = require(script.Kinds.Decoy)
local FoamCannon = require(script.Kinds.FoamCannon)
local OrbitalCannon = require(script.Kinds.OrbitalCannon)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.Shared.Core.UpgradesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local upgradeStats = require(script.Parent.Parent.Utils.upgradeStats)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local Types = require(script.Types)

local ServerNetworkAbilities = Network.Server.Abilities
local ClientNetworkAbilities = Network.Client.Abilities

-- The code behind each TAbilityKind: a new kind is a module in Kinds/ and its line here (and in AbilityController's).
-- The analyzer checks each entry's key and shape, not that every kind has one.
local KINDS: { [TData.TAbilityKind]: Types.TKind } = table.freeze({
	Decoy = Decoy,
	FoamCannon = FoamCannon,
	OrbitalCannon = OrbitalCannon,
})

local Tune = table.freeze({
	-- A cast is accepted this much early against its cooldown: the caster's client counts it down on its own clock.
	COOLDOWN_TOLERANCE = 0.9,
})

type TLoadout = {
	Class: TData.TClass,
	-- Each slot's level (the ultimate last), and the ability it casts at that level.
	Levels: { number },
	Abilities: { TData.TAbility },
	-- TimeCore.GameClock each slot can next be cast at.
	ReadyAt: { [number]: number },
	-- Casts each slot has paid for this run: its price (AbilitiesCore.CastCost).
	Casts: { number },
	-- Kills banked toward the ultimate.
	Charge: number,
}

local AbilityService = {}

local loadouts: { [Player]: TLoadout } = {}

local function sendState(player: Player, loadout: TLoadout)
	ServerNetworkAbilities.State.Fire(player, loadout.Class.Id, loadout.Levels, loadout.Casts, loadout.Charge)
end

-- The class a player plays, and its abilities' levels, are the profile's the first time it is asked this run: the
-- lobby is where they change. Asked before the profile is open (a friend coming into a run, whose line on the squad
-- screen goes out at once), it is everybody's default and not kept, or the run would play it.
local function loadoutOf(player: Player): TLoadout
	local loadout = loadouts[player]
	if loadout then return loadout end

	local profile = DatabaseService.Get(player)
	local class = AbilitiesCore.ClassOf(if profile then profile.SelectedClass else nil)
	local levels = AbilitiesCore.SlotLevels(if profile then profile.AbilityLevels else nil, class)
	local abilities = table.create(#levels)
	for slot, level in levels do
		abilities[slot] = AbilitiesCore.AtLevel(AbilitiesCore.AbilityAt(class, slot) :: TData.TAbility, level)
	end

	local made: TLoadout = {
		Class = class,
		Levels = levels,
		Abilities = abilities,
		ReadyAt = {},
		Casts = table.create(#levels, 0),
		Charge = 0,
	}
	if profile then loadouts[player] = made end
	return made
end

-- Whether `player`'s last cast of `ability` is still out (a beam burning).
local function isOut(player: Player, ability: TData.TAbility): boolean
	local isOutOf = KINDS[ability.Kind].IsOut
	return isOutOf ~= nil and isOutOf(player)
end

-- A new run: every meter empty, every cooldown over, nothing left standing from the last one.
function AbilityService.ResetRun()
	for _, kind in KINDS do
		if kind.Clear then kind.Clear() end
	end

	table.clear(loadouts)
	for _, player in Players:GetPlayers() do
		sendState(player, loadoutOf(player))
	end
end

-- The class `player` plays this run. Asked before the run starts, it is the profile's as it stands; the run's start
-- asks again.
function AbilityService.GetClass(player: Player): TData.TClass
	return loadoutOf(player).Class
end

local function ultimateOf(loadout: TLoadout): TData.TAbility
	return loadout.Abilities[AbilitiesCore.UltimateSlot(loadout.Class)]
end

-- The kills `player`'s ultimate needs, after their Overcharge.
local function chargeKillsOf(player: Player, loadout: TLoadout): number
	local kills = ultimateOf(loadout).ChargeKills or 0
	return UpgradesCore.ChargeKills(kills, upgradeStats.Get(player, EUpgradesIds.Overcharge))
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

-- The intent only: a slot and where the crosshair was. The guards are this side's: the match not paused, a standing
-- character every client knows that is not picking an upgrade (it cannot be hurt meanwhile), a slot its class has,
-- its last cast no longer out, and that slot ready (its cooldown over and its Gold paid in the same step, or the meter
-- full). The reach is clamped by the kind.
ClientNetworkAbilities.Cast.On(function(player: Player, slot: number, aimPoint: Vector3)
	if TimeCore.IsPaused then return end
	if aimPoint.X ~= aimPoint.X or aimPoint.Y ~= aimPoint.Y or aimPoint.Z ~= aimPoint.Z then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return end
	if World:has(characterEntity, Tags.Picking) then return end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	local instanceId = World:get(characterEntity, Components.InstanceId)
	if not root or not instanceId then return end

	local loadout = loadoutOf(player)
	local ability = loadout.Abilities[slot]
	if not ability or isOut(player, ability) then return end
	local now = TimeCore.GameClock
	local cooldown = ability.Cooldown
	if cooldown then
		if now < (loadout.ReadyAt[slot] or 0) then return end
		local price = AbilitiesCore.CastCost(ability, loadout.Casts[slot])
		local cost = UpgradesCore.Cost(price, upgradeStats.Get(player, EUpgradesIds.Discount))
		if not EconomyService.TrySpendGold(player, cost) then return end
		local haste = upgradeStats.Get(player, EUpgradesIds.Haste) + EquipmentService.StatOf(player, "Haste")
		loadout.ReadyAt[slot] = now + UpgradesCore.Cooldown(cooldown, haste) * Tune.COOLDOWN_TOLERANCE
		loadout.Casts[slot] += 1
		sendState(player, loadout)
	else
		if loadout.Charge < chargeKillsOf(player, loadout) then return end
		loadout.Charge = 0
		sendState(player, loadout)
	end

	QuestProgressService.Add(player, if cooldown then "Abilities" else "Ultimates", 1)
	local caster: Types.TCaster =
		{ Player = player, CharacterEntity = characterEntity, InstanceId = instanceId, Root = root }
	KINDS[ability.Kind].Cast(caster, ability, aimPoint)
end)

-- Kills fill the meter, a volley at a time. Not while the ultimate is out: it would refill itself.
EnemiesService.OnEnemyKilled:Connect(function(killerPlayer: Player?, count: number)
	if not killerPlayer then return end
	local loadout = loadoutOf(killerPlayer)
	if isOut(killerPlayer, ultimateOf(loadout)) then return end
	local needed = chargeKillsOf(killerPlayer, loadout)
	if loadout.Charge >= needed then return end
	loadout.Charge = math.min(loadout.Charge + count, needed)
	sendState(killerPlayer, loadout)
end)

-- A fresh character's client learns its class and what its meter holds: both outlive a death.
CharacterService.OnCharacterReady:Connect(function(_, player: Player)
	sendState(player, loadoutOf(player))
end)

-- The profile is open: the class asked for before it is the real one now.
AbilityService.OnDataLoaded = function(player: Player)
	sendState(player, loadoutOf(player))
end :: TPlayerEvents.OnDataLoaded

AbilityService.OnPlayerDisconnected = function(player: Player)
	for _, kind in KINDS do
		if kind.PlayerLeft then kind.PlayerLeft(player) end
	end

	loadouts[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local now = TimeCore.GameClock
	local gameDt = TimeCore.GetDeltaTime(dt)
	for _, kind in KINDS do
		if kind.Step then kind.Step(now, gameDt, dt) end
	end
end)

return Ignis.Register(AbilityService)
