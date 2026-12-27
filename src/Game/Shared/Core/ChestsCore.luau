-- The run's chests that are no event's (PlanEvents.md section 12), both sides: the chests that turn up on the map for
-- a while to be bought with run Gold (at a price that follows the wave), and the chest a boss
-- leaves each player by their share of its damage. A chest is told apart by its model (ReplicatedStorage.Models.Events,
-- the treasure hunt's and the Crystal Siege's), its relic rolled on RelicsCore.CHEST_ODDS[grade].
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local ChestsCore = {}

ChestsCore.Tune = table.freeze({
	-- A chest is bought only from this wave on (the first gun step comes first: Balance.md section 9).
	FIRST_ROUND = 3,
	-- One turns up every EVERY_MIN to EVERY_MAX game seconds while the fight is on and fewer than MOST_BASE plus one
	-- each MOST_PLAYERS players stand on the map; it stays LIFE game seconds, its last WARN of them warned, and sinks
	-- unbought. None comes while a boss is coming or up.
	EVERY_MIN = 30,
	EVERY_MAX = 50,
	MOST_BASE = 2,
	MOST_PLAYERS = 2,
	LIFE = 75,
	WARN = 10,
	-- The first comes FIRST_WAIT game seconds into its first wave.
	FIRST_WAIT = 12,
	-- A chest on the map is a Rare one this often (the rest the Wooden): its model tells which before it is bought.
	RARE_CHANCE = 0.15,
	-- Its price: PRICE_WAVES waves of one player's Gold at the wave it came on (a Gold Zombie's pot for one player is
	-- RoundCore.TREASURE_GOLD_WAVES of one), times PRICE_GRADE by its grade, PRICE_CLIMB more for each chest its buyer
	-- opened before in the run (none since 2026-12-25: a chest costs what its wave says, however many were bought), rounded
	-- to PRICE_STEP. Past wave LATE_FROM every LATE_WAVES waves add the whole price once more (RelicClimb).
	PRICE_WAVES = 0.75,
	PRICE_GRADE = table.freeze({ 1, 2.2, 4, 7 }),
	PRICE_CLIMB = 0,
	PRICE_STEP = 5,
	LATE_FROM = 40,
	LATE_WAVES = 30,
	-- Bought, its Gold flies into it over COIN_SECONDS, then it rattles and pops open OPENS[grade] after (chestFx's
	-- Build each must be over); a boss's opens OPENS[grade] after its prompt. Both sides time it alike: the server
	-- grants its relic as it pops.
	COIN_SECONDS = 0.6,
	OPENS = table.freeze({ 1.3, 1.6, 2.1, 2.7 }),
	-- Its prompt (F, a pad's L3, held HOLD seconds) within REACH studs of it.
	REACH = 11,
	HOLD = 0.25,
	-- A boss's chests come down by the trader's stall as its rest opens, one a player, each facing its player, and stand
	-- the whole rest (REST_LIFE: past any): one still shut as it ends opens itself for its player wherever they are (a
	-- whole prize is never lost to a timer). A boss with no rest to come leaves them BOSS_DELAY game seconds after its
	-- fall (its slow motion) round where it fell, BOSS_RING studs out, for BOSS_LIFE.
	BOSS_DELAY = 2.4,
	BOSS_RING = 15,
	BOSS_LIFE = 45,
	REST_LIFE = 36000,
	-- A boss's chest by its player's share of the damage against a fair one (1 / players): grade i from BOSS_SHARES[i]
	-- of a fair share (anyone there gets the Wooden; solo, the whole boss is a fair share: the Legendary). Each pays
	-- BOSS_PAY[grade] times a player's part of the Gold Zombie's pot, and of BOSS_GEMS of a Gem Zombie's in Gems, out
	-- of its mouth as it opens. The Gold goes by the damage alone (ChestsService): a teammate to heal never adds any.
	BOSS_SHARES = table.freeze({ 0, 0.3, 0.6, 1 }),
	BOSS_PAY = table.freeze({ 0.7, 1, 1.4, 2 }),
	BOSS_GEMS = 0.6,
	-- Healing a teammate under a boss is worth HEAL_BAR of a fair share for each whole bar given back (only what was
	-- missing), up to HEAL_MOST: on its own a Rare chest, and never the Legendary without half a fair share of damage.
	HEAL_BAR = 0.1,
	HEAL_MOST = 0.5,
	-- Who has a part of the boss's own Gold: this much of a fair share.
	BOSS_PART = 0.1,
	-- A chest opening (bought, opened at its prompt, dug out of a hunt's mound) throws the crowd round it out at once and
	-- stands a ward WARD_RADIUS studs round its feet (past its prompt's REACH and slack, so its opener is inside) that no
	-- monster walks into and nothing hurts a player in, while shots and blows cross it, until its find has landed and
	-- WARD_AFTER more (ChestsService.Ward).
	WARD_RADIUS = 14,
	WARD_AFTER = 0.3,
})

local Tune = ChestsCore.Tune

-- Each grade's model (1 the Wooden up to 4 the Legendary). Never named on a screen: its model, light and sounds tell it
-- (the user, 2026-12-12: a player learns it by playing).
ChestsCore.NAMES = table.freeze({ "WoodenChest", "RareChest", "EpicChest", "LegendaryChest" })
ChestsCore.GRADES = #ChestsCore.NAMES

-- The prompt's name (PromptController draws it).
ChestsCore.PROMPT = "ChestOpen"

local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]

-- One player's Gold in wave `round` (a Gold Zombie's pot for one player is RoundCore.TREASURE_GOLD_WAVES of it): what the
-- run's prices are set in.
function ChestsCore.WaveGold(round: number): number
	local treasure = GOLD_ZOMBIE and GOLD_ZOMBIE.Treasure
	if not treasure then return 100 end
	return RoundCore.GetTreasurePot(treasure, math.max(round, 1), 1) / RoundCore.TREASURE_GOLD_WAVES
end

-- How many times its price in waves of Gold a relic costs at wave `round`, in a chest or on the stall's counter (never
-- what one sells for): 1 to wave LATE_FROM, then climbing in a line. Without it a deep run buys every relic that comes
-- and its bosses stop lasting longer (Balance.md section 9, "The Gold past the ladder").
function ChestsCore.RelicClimb(round: number): number
	return 1 + math.max(round - Tune.LATE_FROM, 0) / Tune.LATE_WAVES
end

-- What chest `grade` that came on wave `round` costs a player who opened `bought` chests before it this run.
function ChestsCore.Price(round: number, grade: number, bought: number): number
	local wave = ChestsCore.WaveGold(round)
	local grown = ChestsCore.RelicClimb(round) * (1 + Tune.PRICE_CLIMB) ^ bought
	local price = wave * Tune.PRICE_WAVES * (Tune.PRICE_GRADE[grade] or 1) * grown
	return math.max(math.floor(price / Tune.PRICE_STEP + 0.5) * Tune.PRICE_STEP, Tune.PRICE_STEP)
end

-- What a player did under a boss against a fair share (1): their `share` of its damage (0 to 1) among `players`, and
-- the health `bars` of teammates they healed.
function ChestsCore.FairShare(share: number, players: number, bars: number?): number
	return share * math.max(players, 1) + math.min((bars or 0) * Tune.HEAL_BAR, Tune.HEAL_MOST)
end

-- The grade of a boss's chest for a player who dealt `share` of its damage among `players` and healed `bars`.
function ChestsCore.BossGrade(share: number, players: number, bars: number?): number
	local fair = ChestsCore.FairShare(share, players, bars)
	local grade = 1
	for index, needed in Tune.BOSS_SHARES do
		if fair >= needed - 1e-6 then grade = index end
	end
	return grade
end

-- Game seconds a chest's ward stands from its opening, `opensIn` before it pops, for a find of `odds`.
function ChestsCore.WardSeconds(opensIn: number, odds: RelicsCore.TOdds): number
	return opensIn + RelicsCore.FoundSeconds(odds) + Tune.WARD_AFTER
end

-- Game seconds from a chest's opening to its pop: a bought one's coins fly in first.
function ChestsCore.OpensIn(grade: number, isBought: boolean): number
	return (Tune.OPENS[grade] or Tune.OPENS[1]) + (if isBought then Tune.COIN_SECONDS else 0)
end

return table.freeze(ChestsCore)
