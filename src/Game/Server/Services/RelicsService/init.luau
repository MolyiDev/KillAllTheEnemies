-- The run's relics (PlanRelics.md): what each player holds, given here (Grant, GrantRolled) and kept for the run, each
-- copy stacking; an Ammo relic held one at a time. What the copies add to the passives is written into
-- Utils/relicsHeld (read by Utils/passives and armour); what a relic does is its kind's (Kinds/, one module a
-- TData.TRelicKind), handed the hooks below for its holders only. Every client hears every holding (Relics.Held) and
-- works the stats out itself (RelicsCore). A player may throw a copy on the floor (the squad screen's DROP), where
-- anyone in the run picks it up (its GRAB prompt); what lies there lasts the run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local CharacterService = require(script.Parent.CharacterService)
local DebuffsService = require(script.Parent.DebuffsService)
local EnemiesService = require(script.Parent.EnemiesService)
local RoundService = require(script.Parent.RoundService)
local Arc = require(script.Kinds.Arc)
local BlastRounds = require(script.Kinds.BlastRounds)
local Bomb = require(script.Kinds.Bomb)
local Brimstone = require(script.Kinds.Brimstone)
local Candle = require(script.Kinds.Candle)
local Club = require(script.Kinds.Club)
local Fleas = require(script.Kinds.Fleas)
local Hoard = require(script.Kinds.Hoard)
local Idol = require(script.Kinds.Idol)
local Keg = require(script.Kinds.Keg)
local Lantern = require(script.Kinds.Lantern)
local Proc = require(script.Kinds.Proc)
local Purse = require(script.Kinds.Purse)
local Shell = require(script.Kinds.Shell)
local Tally = require(script.Kinds.Tally)
local Thorns = require(script.Kinds.Thorns)
local Tusk = require(script.Kinds.Tusk)
local Shared = require(script.Kinds.Shared)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Types = require(script.Types)
local relicsHeld = require(script.Parent.Parent.Utils.relicsHeld)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

type TEntity = jecs.Entity<any>
type TRelic = TData.TRelic
type THook = "Hit" | "Killed" | "Guard" | "Cast" | "WaveCleared" | "Laid" | "Afflicted" | "Exploded" | "Step"

local ServerNetworkRelics = Network.Server.Relics
local ClientNetworkRelics = Network.Client.Relics

local RELICS = DataCore.Relics.ById
local HOOKS: { THook } = { "Hit", "Killed", "Guard", "Cast", "WaveCleared", "Laid", "Afflicted", "Exploded", "Step" }
local NOWHERE = Vector3.zero

local KINDS: { [TData.TRelicKind]: Types.TKind } = table.freeze({
	Proc = Proc,
	Shell = Shell,
	Arc = Arc,
	Bomb = Bomb,
	Fleas = Fleas,
	Thorns = Thorns,
	Purse = Purse,
	Lantern = Lantern,
	BlastRounds = BlastRounds,
	Tally = Tally,
	Hoard = Hoard,
	Brimstone = Brimstone,
	Tusk = Tusk,
	Club = Club,
	Candle = Candle,
	Keg = Keg,
	Idol = Idol,
})

-- A blast weapon's hit counts as an explosion this wide where its splash names none.
local BLAST_RADIUS = 8

-- A dropped relic lands this far in front of its dropper, on the floor under it if that is within FLOOR_STEP of their
-- feet (never down a ledge), else at their feet; tried round them, a turn at a time, until it lies SPREAD from every
-- other. The server takes a grab from GRAB_SLACK past the prompt's reach.
local Drop = table.freeze({
	AHEAD = 3,
	FLOOR_STEP = 2.5,
	SPREAD = 2.2,
	TRIES = 8,
	GRAB_SLACK = 4,
	-- The floor under a root: down this far from it (a body's root is about 3 studs over its feet).
	DOWN = 8,
})

type TDrop = { Relic: TRelic, At: Vector3, By: string }

local RelicsService = {}

-- (player, relic data Id): a copy of a relic was given to `player` (a find, or the console's): the index's count
-- (IndexService).
RelicsService.OnFound = Signal.new()

-- Each hook's holders: the relics of each player whose kind answers it, rebuilt on every change of their holding.
local hooks: { [THook]: { [Player]: { TRelic } } } = {}
for _, hook in HOOKS do
	hooks[hook] = {}
end
-- The game clock each player's boost (a Blood Moon's) ends at.
local boostUntil: { [Player]: number } = {}
local random = Random.new()
local one: { TEntity } = table.create(1)
-- The relics lying on the floor, by drop id (a u16 on the wire, wrapping).
local drops: { [number]: TDrop } = {}
local lastDropId = 0

-- Every kind with a hook `player` holds, rebuilt from their holding.
local function rehook(player: Player)
	local held = relicsHeld.Held(player)
	for _, hook in HOOKS do
		local list: { TRelic }? = nil
		if held then
			for id in held do
				local relic = RELICS[id]
				local kind = if relic and relic.Kind then KINDS[relic.Kind] else nil
				if not relic or not kind or (kind :: any)[hook] == nil then continue end
				list = list or {}
				table.insert(list :: { TRelic }, relic)
			end
		end
		if list and hook == "Guard" then
			table.sort(list, function(a: TRelic, b: TRelic): boolean
				return (KINDS[a.Kind :: TData.TRelicKind].GuardOrder or 0)
					< (KINDS[b.Kind :: TData.TRelicKind].GuardOrder or 0)
			end)
		end
		hooks[hook][player] = list
	end
end

-- A standing body's max health follows what its relics add (a Frog Heart's), as a bought HEALTH level would: `before`
-- is what they added before the change.
local function followMaxHealth(player: Player, before: number)
	local after = relicsHeld.Stat(player, "MaxHealth")
	if after == before then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	if characterEntity then CharacterService.AddMaxHealth(characterEntity, after - before) end
end

-- `player`'s copies of `relic` set to `copies` (0 takes it), its kind told, every client told `how` (`from`: where
-- it came from, for its flight).
local function setCopies(player: Player, relic: TRelic, copies: number, how: number, from: Vector3?)
	local before = relicsHeld.Stat(player, "MaxHealth")
	relicsHeld.Set(player, relic.Id, copies)
	rehook(player)
	followMaxHealth(player, before)
	local kind = if relic.Kind then KINDS[relic.Kind] else nil
	if kind and kind.Changed then kind.Changed(player, relic, relicsHeld.Copies(player, relic.Id)) end

	if copies > 0 then
		ServerNetworkRelics.Held.FireAll(player, relic.Id, copies, how, from or NOWHERE)
	else
		ServerNetworkRelics.Lost.FireAll(player, relic.Id, how)
	end
end

-- One more copy of `relic` for `player`, with no find counted: Grant's, and a grab's off the floor. False when it
-- cannot be held.
local function give(player: Player, relic: TRelic, how: number, from: Vector3?): boolean
	if not player.Parent then return false end
	local held = relicsHeld.Held(player)
	local copies = if held then held[relic.Id] or 0 else 0
	if copies >= RelicsCore.MOST_COPIES then return false end

	if relic.Slot == "Ammo" and held then
		for id in table.clone(held) do
			local other = RELICS[id]
			if id ~= relic.Id and other and other.Slot == "Ammo" then setCopies(player, other, 0, how) end
		end
	end
	setCopies(player, relic, copies + 1, how, from)

	return true
end

-- One more copy of `relic` for `player` (`how`: RelicsCore.HOW; `from`: where it flies out of, a chest's mouth). An
-- Ammo relic takes the place of another Ammo relic held. False when it cannot be held (no such player in the run, the
-- most copies already).
function RelicsService.Grant(player: Player, relic: TRelic, how: number, from: Vector3?): boolean
	if not give(player, relic, how, from) then return false end
	RelicsService.OnFound:Fire(player, relic.Id)

	return true
end

-- A relic rolled on `odds` (RelicsCore) given to `player`: the one given, or nil.
function RelicsService.GrantRolled(player: Player, odds: RelicsCore.TOdds, how: number, from: Vector3?): TRelic?
	local relic = RelicsCore.Roll(odds, random)
	if not relic or not RelicsService.Grant(player, relic, how, from) then return nil end
	return relic
end

-- `player`'s copies of `relic` (their own, never a boost's).
function RelicsService.CopiesOf(player: Player, relic: TRelic): number
	local held = relicsHeld.Held(player)
	return if held then held[relic.Id] or 0 else 0
end

-- One copy of `relic` taken from `player` (`how`: RelicsCore.HOW, a sale). False when they hold none of their own.
function RelicsService.TakeOne(player: Player, relic: TRelic, how: number): boolean
	local held = relicsHeld.Held(player)
	local copies = if held then held[relic.Id] or 0 else 0
	if copies <= 0 then return false end
	setCopies(player, relic, copies - 1, how)
	return true
end

-- Every copy of `relic` taken from `player` (the console).
function RelicsService.Take(player: Player, relic: TRelic)
	if relicsHeld.Copies(player, relic.Id) == 0 then return end
	setCopies(player, relic, 0, RelicsCore.HOW.Console)
end

-- A blow of a weapon's (`gun`) or an ability's (nil) from `caster` landed on `enemyEntities` for `damage` each: the
-- caster's hit relics answer it. Called where weapons and abilities deal (WeaponService/Hit, the abilities' field),
-- never by a relic's own blow.
function RelicsService.Hit(caster: TEntity?, gun: TData.TGun?, enemyEntities: { TEntity }, damage: number)
	if not caster or damage <= 0 then return end
	local player = getPlayerFromCharacterEntity(caster)
	if not player then return end
	local hitters = hooks.Hit[player]
	if hitters then
		for _, relic in hitters do
			local hit = KINDS[relic.Kind :: TData.TRelicKind].Hit :: any
			hit(player, relic, relicsHeld.Copies(player, relic.Id), caster, enemyEntities, damage)
		end
	end
	-- A Blast weapon's hit is an explosion of its holder's (a Boom Barrel counts them).
	if not gun or not hooks.Exploded[player] or not table.find(gun.Kinds, "Blast") then return end

	local at: vector? = nil
	for _, enemyEntity in enemyEntities do
		at = Shared.PositionOf(enemyEntity)
		if at then break end
	end
	if at then Shared.Boom:Fire(player, at, gun.SplashRadius or BLAST_RADIUS, damage) end
end

-- One body: RelicsService.Hit with a list of one.
function RelicsService.HitOne(caster: TEntity?, gun: TData.TGun?, enemyEntity: TEntity, damage: number)
	one[1] = enemyEntity
	RelicsService.Hit(caster, gun, one, damage)
	one[1] = nil
end

-- A new run: every relic gone. Before CharacterService's reset, which sets each body's max health from its passives.
function RelicsService.ResetRun()
	for _, kind in KINDS do
		if kind.Clear then kind.Clear() end
	end
	relicsHeld.ClearAll()
	table.clear(boostUntil)
	for _, hook in HOOKS do
		table.clear(hooks[hook])
	end
	Shared.Forget(nil)
	table.clear(drops)
	ServerNetworkRelics.Reset.FireAll()
end

-- Every kind of `player`'s told what its relic counts now (a boost begun or ended changes them all), or with `isGone`
-- that it is gone (the player left).
local function tellCounts(player: Player, isGone: boolean?)
	local held = relicsHeld.Held(player)
	if not held then return end
	for id in held do
		local relic = RELICS[id]
		local kind = if relic and relic.Kind then KINDS[relic.Kind] else nil
		if not relic or not kind or not kind.Changed then continue end
		kind.Changed(player, relic, if isGone then 0 else relicsHeld.Copies(player, id))
	end
end

-- Ends `player`'s boost: every relic back to its own copies.
local function endBoost(player: Player)
	if not boostUntil[player] then return end
	boostUntil[player] = nil
	local before = relicsHeld.Stat(player, "MaxHealth")
	relicsHeld.SetBoost(player, nil)
	followMaxHealth(player, before)
	tellCounts(player)
	ServerNetworkRelics.Boost.FireAll(player, 0, 0)
end

-- Every other relic of `player`'s counts one more copy for `seconds` (`boosterId`'s doing), from now.
local function boost(player: Player, boosterId: number, seconds: number)
	boostUntil[player] = TimeCore.GameClock + seconds
	local before = relicsHeld.Stat(player, "MaxHealth")
	relicsHeld.SetBoost(player, boosterId)
	followMaxHealth(player, before)
	tellCounts(player)
	ServerNetworkRelics.Boost.FireAll(player, boosterId, seconds)
end

-- `player`'s guards, in their kinds' GuardOrder: what is left of a blow of `amount`.
local function guard(characterEntity: TEntity, player: Player, amount: number): number
	local list = hooks.Guard[player]
	if not list then return amount end
	for _, relic in list do
		local answer = KINDS[relic.Kind :: TData.TRelicKind].Guard :: any
		amount = answer(player, relic, relicsHeld.Copies(player, relic.Id), characterEntity, amount)
		if amount <= 0 then return 0 end
	end

	return amount
end

-- The floor under `at` within FLOOR_STEP of `feet`'s height, or nil (a ledge, a wall, thin air).
local function floorNear(at: Vector3, feet: number): Vector3?
	local hit = sightCast(Vector3.new(at.X, feet + Drop.FLOOR_STEP, at.Z), Vector3.new(0, -2 * Drop.FLOOR_STEP, 0))
	return if hit then hit.Position else nil
end

-- Whether `at` lies SPREAD from every relic on the floor.
local function isClear(at: Vector3): boolean
	for _, drop in drops do
		if (drop.At - at).Magnitude < Drop.SPREAD then return false end
	end

	return true
end

-- Where a relic the body on `root` drops lands: AHEAD in front of it on the floor, else round it a turn at a time,
-- clear of the others; at its feet when none is clear. Nil with no floor under it at all.
local function landingOf(root: BasePart): Vector3?
	local under = sightCast(root.Position, Vector3.new(0, -Drop.DOWN, 0))
	if not under then return nil end
	local feet = under.Position
	local look = root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z).Unit * Drop.AHEAD
	local turn = CFrame.Angles(0, 2 * math.pi / Drop.TRIES, 0)
	for _ = 1, Drop.TRIES do
		local at = floorNear(feet + ahead, feet.Y)
		if at and isClear(at) then return at end
		ahead = turn:VectorToWorldSpace(ahead)
	end

	return feet
end

-- Every relic `player` holds, told to them alone as already there (silently), and every one on the floor.
local function sync(player: Player)
	for _, other in Players:GetPlayers() do
		local held = relicsHeld.Held(other)
		if not held then continue end
		for id, copies in held do
			ServerNetworkRelics.Held.Fire(player, other, id, copies, RelicsCore.HOW.Synced, NOWHERE)
		end
		local untilAt = boostUntil[other]
		local booster = relicsHeld.BoosterOf(other)
		if untilAt and booster then
			ServerNetworkRelics.Boost.Fire(player, other, booster, untilAt - TimeCore.GameClock)
		end
	end
	for id, drop in drops do
		ServerNetworkRelics.Dropped.Fire(player, id, drop.Relic.Id, drop.By, drop.At, NOWHERE)
	end
end

-- `player`'s Afflicted relics told a body their `debuff` was on died at `at`.
local function afflicted(player: Player?, at: vector, debuff: TData.TDebuff, strength: number)
	local list = if player then hooks.Afflicted[player] else nil
	if not player or not list then return end
	for _, relic in list do
		local answer = KINDS[relic.Kind :: TData.TRelicKind].Afflicted :: any
		answer(player, relic, relicsHeld.Copies(player, relic.Id), at, debuff, strength)
	end
end

RelicsService.OnStart = function()
	CharacterService.AddGuard(function(characterEntity: TEntity, player: Player, amount: number, _: any): number
		return guard(characterEntity, player, amount)
	end)
end

RelicsService.OnPlayerConnected = function(player: Player)
	sync(player)
end :: TPlayerEvents.OnPlayerConnected

RelicsService.OnPlayerDisconnected = function(player: Player)
	tellCounts(player, true)
	relicsHeld.Clear(player)
	boostUntil[player] = nil
	for _, hook in HOOKS do
		hooks[hook][player] = nil
	end
	Shared.Forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

EnemiesService.OnEnemyDied:Connect(function(position: vector, enemyData: TData.TEnemy, killer: Player?)
	local list = if killer then hooks.Killed[killer] else nil
	if not killer or not list then return end
	for _, relic in list do
		local killed = KINDS[relic.Kind :: TData.TRelicKind].Killed :: any
		killed(killer, relic, relicsHeld.Copies(killer, relic.Id), position, enemyData)
	end
end)

RoundService.OnRoundCleared:Connect(function()
	for player, list in hooks.WaveCleared do
		for _, relic in list do
			local cleared = KINDS[relic.Kind :: TData.TRelicKind].WaveCleared :: any
			cleared(player, relic, relicsHeld.Copies(player, relic.Id))
		end
	end
end)

AbilityService.OnCast:Connect(function(player: Player, _: TData.TAbility, isUltimate: boolean, root: BasePart)
	local list = hooks.Cast[player]
	if not list then return end
	for _, relic in list do
		local cast = KINDS[relic.Kind :: TData.TRelicKind].Cast :: any
		local seconds = cast(player, relic, relicsHeld.Copies(player, relic.Id), isUltimate, root)
		if seconds and seconds > 0 then boost(player, relic.Id, seconds) end
	end
end)

DebuffsService.OnLaid:Connect(function(caster: TEntity, debuff: TData.TDebuff, enemyEntities: { TEntity }, blow: number)
	local player = getPlayerFromCharacterEntity(caster)
	local list = if player then hooks.Laid[player] else nil
	if not player or not list then return end
	for _, relic in list do
		local laid = KINDS[relic.Kind :: TData.TRelicKind].Laid :: any
		laid(player, relic, relicsHeld.Copies(player, relic.Id), caster, debuff, enemyEntities, blow)
	end
end)

DebuffsService.OnAfflictedDied:Connect(
	function(at: vector, burnCaster: TEntity?, burnDps: number, poisonCaster: TEntity?, poisonShare: number)
		if burnCaster then afflicted(getPlayerFromCharacterEntity(burnCaster), at, "Burn", burnDps) end
		if poisonCaster then afflicted(getPlayerFromCharacterEntity(poisonCaster), at, "Poison", poisonShare) end
	end
)

Shared.Boom:Connect(function(player: Player, at: vector, radius: number, damage: number)
	local list = hooks.Exploded[player]
	if not list then return end
	for _, relic in list do
		local exploded = KINDS[relic.Kind :: TData.TRelicKind].Exploded :: any
		exploded(player, relic, relicsHeld.Copies(player, relic.Id), at, radius, damage)
	end
end)

RunService.Heartbeat:Connect(function()
	if TimeCore.IsPaused then return end
	local now = TimeCore.GameClock
	for player, untilAt in boostUntil do
		if now >= untilAt then endBoost(player) end
	end
	for player, list in hooks.Step do
		for _, relic in list do
			local step = KINDS[relic.Kind :: TData.TRelicKind].Step :: any
			step(player, relic, relicsHeld.Copies(player, relic.Id))
		end
	end
end)

-- One copy of a relic thrown on the floor. Guards: the sender stands, holds a copy of their own (never only a boost's),
-- and there is floor under them.
ClientNetworkRelics.DropRelic.On(function(player: Player, relicId: number)
	local relic = RELICS[relicId]
	local held = relicsHeld.Held(player)
	local copies = if held then held[relicId] or 0 else 0
	if not relic or copies <= 0 then return end
	local _, root = Shared.Standing(player)
	if not root then return end
	local at = landingOf(root)
	if not at then return end

	lastDropId = lastDropId % 65535 + 1
	while drops[lastDropId] do
		lastDropId = lastDropId % 65535 + 1
	end
	local by = player.DisplayName
	drops[lastDropId] = { Relic = relic, At = at, By = by }
	setCopies(player, relic, copies - 1, RelicsCore.HOW.Dropped)
	ServerNetworkRelics.Dropped.FireAll(lastDropId, relic.Id, by, at, root.Position)
end)

-- A relic on the floor picked up. Guards: it is still there, the sender stands within its prompt's reach and can hold
-- one more copy. It counts as no find: it was found once already.
ClientNetworkRelics.GrabRelic.On(function(player: Player, dropId: number)
	local drop = drops[dropId]
	if not drop then return end
	local _, root = Shared.Standing(player)
	if not root or (root.Position - drop.At).Magnitude > RelicsCore.GRAB_REACH + Drop.GRAB_SLACK then return end
	local held = relicsHeld.Held(player)
	if held and (held[drop.Relic.Id] or 0) >= RelicsCore.MOST_COPIES then return end

	drops[dropId] = nil
	ServerNetworkRelics.Taken.FireAll(dropId, player)
	give(player, drop.Relic, RelicsCore.HOW.Grabbed, drop.At)
end)

return Ignis.Register(RelicsService)
