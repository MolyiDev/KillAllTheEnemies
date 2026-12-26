-- How big, how hard and how rewarding each round is (GDD 5, 14). Pure functions of the round number and the party,
-- so RoundService and any client readout agree without being told, and the numbers can be checked in lune: wave
-- sizes, health and Gold are set against the guns and the bosses with tools/lune/run.luau (Balance.md section 9), so
-- run it after changing one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TData = require(ReplicatedStorage.Types.TData)

local RoundCore = {}

-- A body's health by wave, in straight lines between these: slow until the second gun, then steeper on each gun's
-- stretch of the run, so every gun step is a jump in power that the waves then wear down until the next one. The waves
-- are the ones the steps are bought after (GunsCore.LADDER_PRICES), so move them together (Balance.md section 9).
local HEALTH = table.freeze({
	{ Round = 1, Scale = 1 },
	{ Round = 4, Scale = 1.45 },
	{ Round = 10, Scale = 3.3 },
	{ Round = 23, Scale = 12.5 },
	{ Round = 60, Scale = 64 },
})

-- The bodies of a solo player's first waves, one entry a wave: fewer than Tune's line, which takes over after them. On that
-- line from wave 1 a player on the first gun who skips (auto-skip) had 40 to 50 alive by wave 6, before the second gun
-- could be bought (Balance.md section 9, "Fewer, slower monsters to start").
local OPENING_COUNTS = table.freeze({ 5, 7, 8, 10, 13, 17, 21, 26, 31, 36, 41, 46, 52 })

-- How many times its wave's health a boss of the first two ways has, by wave, in straight lines between these: up to the
-- last gun's coming (GunsCore.LADDER_PRICES: about wave 17) nothing more, then enough that the first boss lasts against it;
-- past the last of these LATER_BOSS_HEALTH alone (Balance.md section 9).
local BOSS_HEALTH = table.freeze({
	{ Round = 16, Scale = 1 },
	{ Round = 20, Scale = 1.6 },
	{ Round = 40, Scale = 1.36 },
})

-- How many times faster than in wave 10 a player's kills come, by wave, in straight lines between these: a kill's charge
-- is divided by it (GetUltimateCharge), so an ultimate takes as long to fill in wave 60 as in wave 10. The jump is the
-- last guns' coming; after it a wave's bodies and its seconds grow together (Balance.md section 15, "The ultimate's
-- charge").
local KILL_PACE = table.freeze({
	{ Round = 1, Scale = 1 },
	{ Round = 10, Scale = 1 },
	{ Round = 22, Scale = 2.6 },
	{ Round = 60, Scale = 3 },
})

local Tune = table.freeze({
	-- Past OPENING_COUNTS.
	BASE_COUNT = 6,
	COUNT_PER_ROUND = 4,
	-- Each extra player adds this share of a solo round (GDD 7: scale pressure for party size). A whole one (0.5 until
	-- 2026-12-22): each player of an even squad kills and earns what a solo player does, never more, and the squad's
	-- guns on a boss carry it a little further than one alone (Balance.md section 9, "The highest wave"); at 0.5 every
	-- player of four was left with 0.63 of a solo player's Gold and got less far than alone.
	COUNT_PER_EXTRA_PLAYER = 1,
	-- What an ability's damage was set against: health growing this much a wave all run long (GetAbilityScale).
	ABILITY_HEALTH_PER_ROUND = 0.15,
	-- What a kill no ability made (a gun's, a relic's, a trick's) charges the ultimate, against an ability's 1.
	OTHER_KILL_CHARGE = 0.5,
	-- Each extra player adds this share of a solo boss's health.
	BOSS_HEALTH_PER_EXTRA_PLAYER = 0.75,
	-- A boss has this many times more health, on top of its wave's, for every BOSS_EVERY waves past the BOSS_EVERY-th it
	-- comes in (none before it).
	LATER_BOSS_HEALTH = 1.36,
	DAMAGE_PER_ROUND = 0.04,
	SPEED_PER_ROUND = 0.01,
	MAX_SPEED_SCALE = 1.4,
	-- A body of wave 1 walks at this share of its speed, climbing evenly to all of it by OPENING_SPEED_ROUND.
	OPENING_SPEED = 0.8,
	OPENING_SPEED_ROUND = 10,
	-- Rewards for a cleared round.
	ROUND_GOLD = 25,
	ROUND_GOLD_PER_ROUND = 5,
	ROUND_GEMS = 6,
	-- Past GEMS_GROW_FROM a wave pays ROUND_GEMS times (its bodies / GEMS_GROW_FROM's)^GEMS_GROW_POWER, and
	-- GEMS_BOSS_BONUS more of that for every boss the run has beaten (Balance.md section 18, "Deeper pays more"): its
	-- bodies grow with the wave, so a flat pay made every hour deeper worth less (2,800 Gems an hour over waves 1 to 20,
	-- 890 over 150 to 200). Under the bodies' own growth, so a run to 45 pays a little more and deep play about 1.4 to 1.8
	-- times a short run's hour, not more (tools/lune/deep.luau).
	GEMS_GROW_FROM = 20,
	GEMS_GROW_POWER = 0.75,
	GEMS_BOSS_BONUS = 0.03,
	-- With a boss every BOSS_EVERY waves, a run pays about ROUND_GEMS + BOSS_ROUND_GEMS / BOSS_EVERY a wave to wave 20:
	-- 10 (more a wave for a squad whose bosses come early, the same an hour: tools/lune/economy.luau). The boss's part
	-- (BOSS_ROUND_GEMS - ROUND_GEMS) does not grow.
	BOSS_ROUND_GEMS = 80,
	-- XP is a percentage of a level (GDD 5: percentage-based XP).
	ROUND_XP_PERCENT = 4,
	-- Kill Gold grows slowly with the round so late rounds keep paying for late prices.
	KILL_GOLD_PER_ROUND = 0.05,
	SKIP_AFTER_SECONDS = 5,
	FAST_START_ROUNDS = 5,
	-- A Gold Zombie carries this many waves' worth of the party's Gold: its kills at the Gold a body drops on average,
	-- and its clear, rounded to TREASURE_GOLD_STEP (Balance.md section 9: killing every one keeps the Minigun after the
	-- first boss).
	TREASURE_GOLD_WAVES = 0.7,
	TREASURE_KILL_GOLD = 3,
	TREASURE_GOLD_STEP = 5,
	-- A Gem Zombie's Gems a player: this many, and this many more a wave (rounded down).
	TREASURE_GEMS = 10,
	TREASURE_GEMS_PER_ROUND = 0.5,
})

-- A treasure body (TEnemy.Treasure) gives this share of one player's part of its loot to whoever hurts it, in up to this
-- many even spills as its health runs down; its kill splits the rest by damage (RoundCore.GetTreasureSpill).
RoundCore.TREASURE_SPILL_SHARE = 0.4
-- The waves of the party's Gold a Gold Zombie carries (Tune's): a price set in waves of Gold divides its pot by it.
RoundCore.TREASURE_GOLD_WAVES = Tune.TREASURE_GOLD_WAVES
RoundCore.TREASURE_SPILLS = 10

RoundCore.BOSS_EVERY = MapsCore.BOSS_EVERY
RoundCore.PREPARE_SECONDS = 5
-- With this many bodies or fewer left to kill, nothing still to come, they are shown to everyone and outlined.
RoundCore.LAST_SHOWN = 2
-- Spawns are metered so a round pours in rather than appearing at once, times the squad's scale (GetSquadScale: 80 a
-- second for four); the client attaches up to eight rigs a frame (EnemiesController), so even that is in step at 10
-- frames a second.
RoundCore.SPAWNS_PER_SECOND = 20

-- Game seconds between the kill that ends a boss's way and its arrival: the HUD's strip fills, charges, and lets it in.
RoundCore.BOSS_ARRIVE_SECONDS = 1.6
-- A kill that is no boss's is a jackpot this often: it pays this many times its Gold, thrown as a fountain of coins.
RoundCore.JACKPOT_CHANCE = 0.02
RoundCore.JACKPOT_GOLD = 5

-- The way to a boss fills from the kills on it and from time (Balance.md section 9, "The boss at any wave"): a squad
-- killing fast meets it once it has killed the bodies of the BOSS_EVERY waves after the last boss's, one taking its
-- time after WAY_GRACE_SECONDS of the way and its time's share of WAY_FILL_SECONDS more, as Survive a Million Monkeys
-- brought its first boss at wave 22 to a player skipping and at wave 14 to one who was not. Each way after the first
-- allows WAY_TIME_GROWTH times the one before's seconds: its waves are longer.
RoundCore.WAY_GRACE_SECONDS = 330
RoundCore.WAY_FILL_SECONDS = 120
RoundCore.WAY_TIME_GROWTH = 1.5

-- The bodies the way that starts after `startRound` takes: the BOSS_EVERY waves after it, at `sizeOf` (a wave already
-- opened, at the party it opened for; nil: counted for `playerCount`).
function RoundCore.GetWayNeeded(startRound: number, playerCount: number, sizeOf: { [number]: number }?): number
	local needed = 0
	for round = startRound + 1, startRound + RoundCore.BOSS_EVERY do
		needed += (if sizeOf then sizeOf[round] else nil) or RoundCore.GetCount(round, playerCount)
	end

	return needed
end

-- How full the way to boss `bossNumber` of the run is (1 or more: its boss comes) after `kills` of the `needed` and
-- `seconds` of game time on it.
function RoundCore.GetWayShare(kills: number, needed: number, seconds: number, bossNumber: number): number
	local scale = RoundCore.WAY_TIME_GROWTH ^ (math.max(bossNumber, 1) - 1)
	local timed = math.max(seconds - RoundCore.WAY_GRACE_SECONDS * scale, 0) / (RoundCore.WAY_FILL_SECONDS * scale)
	return (if needed > 0 then kills / needed else 1) + timed
end

-- Seconds `round` must run before everyone's vote can skip it (no boss up); the next opens beside it (GDD 21). The
-- opening waves can be skipped the moment they start, so a party that wants a fast start waits out only the
-- countdown.
function RoundCore.GetSkipAfterSeconds(round: number): number
	return if round <= Tune.FAST_START_ROUNDS then 0 else Tune.SKIP_AFTER_SECONDS
end

-- How many times a solo wave's bodies a squad of `playerCount` gets (GetCount), and spawns as many times as fast
-- (RoundService), so a squad's wave takes no longer to pour in than one alone's.
function RoundCore.GetSquadScale(playerCount: number): number
	return 1 + Tune.COUNT_PER_EXTRA_PLAYER * math.max(playerCount - 1, 0)
end

-- Ordinary bodies in `round`, a boss's wave's too: its boss is brought on by its way (RoundService), not counted.
-- `playerCount`: the players the wave is sized for (squadShare.Squad: an idle one is not).
function RoundCore.GetCount(round: number, playerCount: number): number
	local solo = OPENING_COUNTS[round] or Tune.BASE_COUNT + Tune.COUNT_PER_ROUND * (round - 1)
	return math.floor(solo * RoundCore.GetSquadScale(playerCount) + 0.5)
end

-- `lines` at `round`; past the last of its waves the last line goes on.
local function scaleOn(lines: { { Round: number, Scale: number } }, round: number): number
	local index = 2
	while index < #lines and round > lines[index].Round do
		index += 1
	end
	local from, to = lines[index - 1], lines[index]
	return from.Scale + (to.Scale - from.Scale) * (round - from.Round) / (to.Round - from.Round)
end

-- A body's health in `round`.
local function healthScaleOf(round: number): number
	return scaleOn(HEALTH, round)
end

-- (health, damage, speed) multipliers for a body spawned in `round`. A boss also scales with the party, since it
-- is the one body everyone shoots at.
function RoundCore.GetScales(round: number): (number, number, number)
	local step = round - 1
	local speed = math.min(1 + Tune.SPEED_PER_ROUND * step, Tune.MAX_SPEED_SCALE)
	local opening = math.min(step / (Tune.OPENING_SPEED_ROUND - 1), 1)
	speed *= Tune.OPENING_SPEED + (1 - Tune.OPENING_SPEED) * opening
	return healthScaleOf(round), 1 + Tune.DAMAGE_PER_ROUND * step, speed
end

-- What an ability's damage is times in `round`. A gun keeps up with the waves by its steps; an ability has none, so its
-- damage takes what the bodies' health has grown past the even line it was set against (Balance.md section 15).
function RoundCore.GetAbilityScale(round: number): number
	return healthScaleOf(round) / (1 + Tune.ABILITY_HEALTH_PER_ROUND * (round - 1))
end

-- What one kill in `round` charges its killer's ultimate (TAbility.ChargeKills): 1 for an ability's to wave 10, less in
-- later waves as kills come faster (KILL_PACE), and a share of that for any other kill.
function RoundCore.GetUltimateCharge(round: number, isAbility: boolean): number
	return (if isAbility then 1 else Tune.OTHER_KILL_CHARGE) / scaleOn(KILL_PACE, round)
end

-- What a boss come in `round` takes: its summons' scale, times BOSS_HEALTH's, and past its waves LATER_BOSS_HEALTH for
-- every BOSS_EVERY waves past the BOSS_EVERY-th. The wave's scale grows in a straight line while a player's damage grows faster (a gun step and the
-- cards), so on it alone every boss after the first would fall quicker than the one before (Balance.md section 9). By
-- the wave, not by the bosses before: a squad whose bosses come early meets more of them, never tougher ones.
function RoundCore.GetBossHealthScale(round: number, playerCount: number): number
	local scale = RoundCore.GetSummonHealthScale(round, playerCount)
	if round <= BOSS_HEALTH[1].Round then return scale end
	if round < BOSS_HEALTH[#BOSS_HEALTH].Round then return scale * scaleOn(BOSS_HEALTH, round) end
	return scale * Tune.LATER_BOSS_HEALTH ^ (round / RoundCore.BOSS_EVERY - 1)
end

-- What a boss's summons and young take on `round`: the wave's and the party's, never a later boss's extra, so a shield
-- asks the same of the guns at every boss (Balance.md section 8).
function RoundCore.GetSummonHealthScale(round: number, playerCount: number): number
	return healthScaleOf(round) * RoundCore.GetBossPartyScale(playerCount)
end

-- How many times a solo boss's health a party of `playerCount` faces.
function RoundCore.GetBossPartyScale(playerCount: number): number
	return 1 + Tune.BOSS_HEALTH_PER_EXTRA_PLAYER * math.max(playerCount - 1, 0)
end

function RoundCore.GetKillGold(enemyData: TData.TEnemy, round: number): number
	return math.floor(enemyData.GoldDrop * (1 + Tune.KILL_GOLD_PER_ROUND * (round - 1)) + 0.5)
end

-- What a treasure body that comes on in `round` carries for a party of `playerCount`: Gold or Gems by its currency
-- (Treasure.Currency). Gold is a share of the party's wave (its bodies, shared, and a clear each), so a party split
-- evenly pays each player what one wave of theirs is worth to them.
function RoundCore.GetTreasurePot(treasure: TData.TEnemyTreasure, round: number, playerCount: number): number
	local players = math.max(playerCount, 1)
	if treasure.Currency == "Gems" then
		return (Tune.TREASURE_GEMS + math.floor(Tune.TREASURE_GEMS_PER_ROUND * round)) * players
	end
	local growth = 1 + Tune.KILL_GOLD_PER_ROUND * (round - 1)
	local kills = RoundCore.GetCount(round, players) * Tune.TREASURE_KILL_GOLD * growth
	local clear = (Tune.ROUND_GOLD + Tune.ROUND_GOLD_PER_ROUND * (round - 1)) * players
	local step = Tune.TREASURE_GOLD_STEP
	return math.max(math.floor((kills + clear) * Tune.TREASURE_GOLD_WAVES / step + 0.5) * step, step)
end

-- The spills of a treasure carrying `pot` for a party of `playerCount`: (what one pays, at least 1; how many, one each
-- 1/count of its health). A pot too small for TREASURE_SPILLS of 1 spills fewer, so the jackpot stays most of it (a
-- Gem Zombie's 13 Gems: five spills, not ten of its thirteen).
function RoundCore.GetTreasureSpill(pot: number, playerCount: number): (number, number)
	local spilled = pot / math.max(playerCount, 1) * RoundCore.TREASURE_SPILL_SHARE
	local amount = math.max(math.floor(spilled / RoundCore.TREASURE_SPILLS), 1)
	return amount, math.min(math.floor(spilled / amount), RoundCore.TREASURE_SPILLS)
end

-- The Gems an ordinary wave `round` pays once the run has beaten `bossesBeaten` bosses (GEMS_GROW_FROM): a fraction
-- past wave 20, which EconomyService carries into the next pay.
function RoundCore.GetWaveGems(round: number, bossesBeaten: number?): number
	if round <= Tune.GEMS_GROW_FROM then return Tune.ROUND_GEMS end
	local bodies = RoundCore.GetCount(round, 1) / RoundCore.GetCount(Tune.GEMS_GROW_FROM, 1)
	return Tune.ROUND_GEMS * bodies ^ Tune.GEMS_GROW_POWER * (1 + Tune.GEMS_BOSS_BONUS * (bossesBeaten or 0))
end

-- What every player present earns for clearing `round` with `bossesBeaten` of the run's bosses down: (Gold, Gems, XP
-- percent). A wave a boss came in (`isBoss`) pays the boss's Gems too: the game pays them at its kill
-- (GetBossKillGems), so its clear pays an ordinary wave's, and this sum stays what such a wave pays in all.
function RoundCore.GetClearRewards(round: number, isBoss: boolean?, bossesBeaten: number?): (number, number, number)
	local gems = RoundCore.GetWaveGems(round, bossesBeaten)
		+ (if isBoss then Tune.BOSS_ROUND_GEMS - Tune.ROUND_GEMS else 0)
	return Tune.ROUND_GOLD + Tune.ROUND_GOLD_PER_ROUND * (round - 1), gems, Tune.ROUND_XP_PERCENT
end

-- The Gems every player present is paid as a boss is killed, thrown at them out of its body.
function RoundCore.GetBossKillGems(): number
	return Tune.BOSS_ROUND_GEMS - Tune.ROUND_GEMS
end

-- Whether `enemyData` comes on `mapName` (TEnemy.Maps).
function RoundCore.IsOnMap(enemyData: TData.TEnemy, mapName: string): boolean
	local maps = enemyData.Maps
	return maps == nil or table.find(maps, mapName) ~= nil
end

-- Whether `enemyData` is one a wave of `mapName` can draw at all.
local function isOrdinary(enemyData: TData.TEnemy, mapName: string): boolean
	return not enemyData.IsBoss and enemyData.SpawnWeight > 0 and RoundCore.IsOnMap(enemyData, mapName)
end

-- The type that stands in for a wave whose every type is switched off (SwitchesCore), so one never comes empty and the
-- run never hangs on it: the earliest of the map's still on, its wave come or not; with all of them off, the map's
-- first whatever its switch says. nil on a map no type comes on.
local function standIn(mapName: string, all: { TData.TEnemy }): TData.TEnemy?
	local first: TData.TEnemy? = nil
	local firstOn: TData.TEnemy? = nil
	for _, enemyData in all do
		if not isOrdinary(enemyData, mapName) then continue end
		if not first or enemyData.IntroRound < first.IntroRound then first = enemyData end
		if not SwitchesCore.IsEnemyOn(enemyData) then continue end
		if not firstOn or enemyData.IntroRound < firstOn.IntroRound then firstOn = enemyData end
	end

	return firstOn or first
end

-- Every ordinary type that can appear in `round` on `mapName` into `out` (cleared first), with its weight summed into
-- the return. None switched off, but for the one that stands in when they all are (standIn).
function RoundCore.GetPool(round: number, mapName: string, all: { TData.TEnemy }, out: { TData.TEnemy }): number
	table.clear(out)
	local totalWeight = 0
	for _, enemyData in all do
		if enemyData.IntroRound > round or not isOrdinary(enemyData, mapName) then continue end
		if not SwitchesCore.IsEnemyOn(enemyData) then continue end
		out[#out + 1] = enemyData
		totalWeight += enemyData.SpawnWeight
	end
	if #out > 0 then return totalWeight end

	local only = standIn(mapName, all)
	if not only then return 0 end
	out[1] = only
	return only.SpawnWeight
end

-- The ones of `ids` that can come: `isReady` (its rig is in the place) and switched on (SwitchesCore).
local function readyOf(
	ids: { number },
	byId: { [number]: TData.TEnemy },
	isReady: ((TData.TEnemy) -> boolean)?
): { TData.TEnemy }
	local ready: { TData.TEnemy } = {}
	for _, id in ids do
		local enemyData = byId[id]
		if not enemyData or not enemyData.Enabled or not SwitchesCore.IsEnemyOn(enemyData) then continue end
		if isReady and not isReady(enemyData) then continue end
		ready[#ready + 1] = enemyData
	end

	return ready
end

-- Boss `bossNumber` of a run on `mapName`: the run's `mission`'s own (TMission.Bosses), or with none of those able to come
-- the map's (MapsCore), taking turns in their order. nil with none: its ways end with no boss.
function RoundCore.GetBoss(
	bossNumber: number,
	mapName: string,
	byId: { [number]: TData.TEnemy },
	isReady: ((TData.TEnemy) -> boolean)?,
	mission: TData.TMission?
): TData.TEnemy?
	local ready = if mission and mission.Bosses then readyOf(mission.Bosses, byId, isReady) else {}
	if #ready == 0 then
		local map = MapsCore.MAPS[mapName]
		ready = if map then readyOf(map.Bosses, byId, isReady) else {}
	end
	if #ready == 0 then return nil end
	return ready[(math.max(bossNumber, 1) - 1) % #ready + 1]
end

-- One weighted draw from a pool built by GetPool. `roll` is in [0, 1).
function RoundCore.Draw(pool: { TData.TEnemy }, totalWeight: number, roll: number): TData.TEnemy?
	local pick = roll * totalWeight
	for _, enemyData in pool do
		pick -= enemyData.SpawnWeight
		if pick < 0 then return enemyData end
	end

	return pool[#pool]
end

return RoundCore
