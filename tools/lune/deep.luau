-- A deep run with every way a player grows stronger counted (Balance.md sections 9, 18 and 19): the free gun
-- ladder, the pod's cards and the stall's, relics from the shop's chests, the boss's chest, the stall and the hunt, a
-- class's abilities bought cast by cast, the run weapon levels sold past the ladder's top (GunsCore.RunLevelPrice) and
-- the waves' Gems as RoundCore pays them (growing past wave 20, more for each boss beaten). Made on 2026-12-19 to weigh
-- the levels and the growing Gems before they went in (Balance.md section 9, "Weapon levels", and 18).
-- Run from the repo root:
--   lune run tools/lune/deep.luau "$PWD" [last wave] [free|best] [configs]
-- configs: a comma list of base (no run weapon levels) and A (the game's, the default both). best: the Shark Launcher
-- at its top level in tier 4 and the class's abilities at their top level, where free has the Minigun and level 1.
-- Environment:
--   CLASS (Human; "none": the gun alone), CLASS_LEVEL (1; best 6), SKILL (pro), PACE (0.5), SKIP (1), SEEDS (1: each
--   crowd fight's), PLAY_SEED (7: the run's own draws of relics, hands and chests: another seed is another run of the
--   same player), MAP (SpiderCave; Baseplate adds the T-Rex), PLAYERS (1: a squad built alike);
--   BOSS_PER_PLAYER, COUNT_PER_PLAYER (trying a squad's boss and bodies: below);
--   DEEP (1, on SpiderCave or FossilDig: the run after wave 20 as DeepCore has it for who stays, deepway.luau);
--   WAVES (1: each wave's own fight printed, in seconds at pace 1);
--   the kit: GUN4 (the tier 4 gun by name; best: Shark Launcher), LOADOUT_LEVEL (every ladder gun's, 1 to 6), POTIONS
--   ("Gold Hunter:Mythic,..."), SET (Tyrant or Brood, played by worn.luau), EQUIP (pieces by name: KillGold, kind damage,
--   MaxHealth, Armor);
--   Robux in the run: MYTHIC_CHEST (1: one at every rest), GOLD_PACKS ($99,999 packs at every rest), NUKE (1: every
--   boss nuked);
--   LEVEL_DAMAGE, LEVEL_FIRST, LEVEL_GROWTH, LEVEL_BASE, LEVEL_PRICE (GunsCore's RUN_LEVEL_DAMAGE, _FIRST, _GROWTH, _BASE
--   and _CLIMB, to try others), LATE_WAVES (ChestsCore's, to try another; 0: relics never climb),
--   BUYER (even: the ladder done, a relic is bought only while it gives more a Gold than the next weapon level;
--   chests: every relic that can be paid for first, the levels with what is left),
--   LEVELS_FROM (0: the first wave levels are sold on, the ladder done), SAVER (0; 1: the next level's Gold kept back
--   from chests and the stall), KEEP_CHESTS (0: chests' Gold kept back from the levels for the next wave's chests);
--   CACHE (the crowd fights measured, a JSON file; delete it after changing a gun, an enemy, a class or RoundCore).
--
-- How it is worked out, and what it leaves out:
--   * Up to wave CROWD_UP_TO each wave is fought in crowd.luau as run.luau fights it. Past it a wave's seconds are its
--     health over the throughput crowd.luau measured for the gun at a grid of waves and damage multipliers (cached),
--     plus the class's abilities' throughput measured beside it at the multiplier 1 (their blows grow with the Damage
--     passive and fall off with the casts the Gold pays for).
--   * A weapon level multiplies all the rest, as in the game (WeaponService's levelScaleOf). Until 2026-12-27 it was
--     added to the Damage cards here, which made it look worth less than it is.
--   * Every power is one multiplier on the gun: (1 + Damage) (1 + FireRate) and crits, the cards' and the stat relics'
--     summed as passives.luau sums them, times each other relic's measured speed-up (relics.luau's Minigun column at 1,
--     3 and 6 copies, held past 6 for a relic with a Most, carried on in a line for one without). Relics relics.luau
--     does not play (Gold, walking, defenses, downings, the ultimate, poison alone) add nothing here.
--   * A boss is timed as run.luau times it (BOSS_UPTIME of the fight on its body, its shields), on the gun alone.
--   * POTIONS="Gold Hunter:Common,Fast Shots:Mythic" drinks those as the run starts (PotionsCore.Effects), summed
--     with the cards as upgradeStats sums them: their damage, fire rate, haste, Gold and discount count here.
--   * The player is never hurt here: dodging, downs and revives are left out, and how many blows down them is printed
--     instead (Hell's, no mercy). A set's tricks are played for a player who never moves. Events pay their average
--     (EVENT_GEMS of a Gem Zombie's pot, EVENT_GOLD of a Gold Zombie's), a hunt's chest every eighth.
--   * Not played: the class's abilities, its ultimate and the set on a boss (the gun alone, the Lich's Doom on it), the stall's and the Mythic Chest's
--     one-use abilities, the dice and selling, redeals.
--   * A buyer who splits the Gold: CAST_SHARE of every wave's for the casts, the rest for the ladder, the health
--     levels, every chest on the map and every stall good, then (A) weapon levels with what is left (KEEP_CHESTS: but
--     that many chests' price).
--   * A wave is never quicker than its bodies can spawn (RoundCore.SPAWNS_PER_SECOND, a squad's as much faster as its
--     wave is bigger), whatever the pace.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])

local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
local ChestsCore = H.require("ReplicatedStorage/Shared/Core/ChestsCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local DebuffsCore = H.require("ReplicatedStorage/GlobalShared/Core/DebuffsCore")
local LichCore = H.require("ReplicatedStorage/GlobalShared/Core/LichCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local PassivesCore = H.require("ReplicatedStorage/GlobalShared/Core/PassivesCore")
local PotionsCore = H.require("ReplicatedStorage/GlobalShared/Core/PotionsCore")
local RelicsCore = H.require("ReplicatedStorage/GlobalShared/Core/RelicsCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local StallCore = H.require("ReplicatedStorage/Shared/Core/StallCore")
local UpgradesCore = H.require("ReplicatedStorage/GlobalShared/Core/UpgradesCore")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local EUpgradesIds = H.require("ReplicatedStorage/Types/Enums/Data/EUpgradesIds")
local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")
local healthUpgrades = H.require("ReplicatedStorage/Shared/Utils/healthUpgrades")
local Crowd = require("./crowd")(H)
local Worn = require("./worn")(H)
local Classes = require("./classes")(H)

local LAST_WAVE = tonumber(process.args[2]) or 200
local IS_BEST = process.args[3] == "best"
local CONFIGS = {}
for name in string.gmatch(process.args[4] or "base,A", "[^,]+") do
	table.insert(CONFIGS, name)
end
local CLASS = if process.env.CLASS == "none" then nil else (process.env.CLASS or "Human")
local SKILL = process.env.SKILL or "pro"
local CLASS_LEVEL = tonumber(process.env.CLASS_LEVEL) or (if IS_BEST then 6 else 1)
local PACE = tonumber(process.env.PACE) or 0.5
local IS_SKIP = (process.env.SKIP or "1") == "1"
local SEEDS = tonumber(process.env.SEEDS) or 1
-- The run's own draws (relics, hands, chests' grades): another seed is another run of the same player.
local PLAY_SEED = tonumber(process.env.PLAY_SEED) or 7
local LEVEL_DAMAGE = tonumber(process.env.LEVEL_DAMAGE) or GunsCore.RUN_LEVEL_DAMAGE
local LEVEL_FIRST = tonumber(process.env.LEVEL_FIRST) or GunsCore.RUN_LEVEL_FIRST
local LEVEL_GROWTH = tonumber(process.env.LEVEL_GROWTH) or GunsCore.RUN_LEVEL_GROWTH
local LEVEL_PRICE = tonumber(process.env.LEVEL_PRICE) or GunsCore.RUN_LEVEL_CLIMB
local LATE_WAVES = tonumber(process.env.LATE_WAVES)
local IS_EVEN = (process.env.BUYER or "even") == "even"
local KEEP_CHESTS = tonumber(process.env.KEEP_CHESTS) or 0
local LEVELS_FROM = tonumber(process.env.LEVELS_FROM) or 0
local LEVEL_BASE = tonumber(process.env.LEVEL_BASE) or GunsCore.RUN_LEVEL_BASE
local IS_SAVER = process.env.SAVER == "1"
-- The map the run is on: its bodies' mix and its bosses (SpiderCave, where the first missions are; Baseplate
-- adds the T-Rex). The crowd fights themselves are measured on Baseplate's mix, as health a second.
local MAP = process.env.MAP or "SpiderCave"
-- The loadout: every ladder gun's level (1 to 6), and the tier 4 gun the ladder ends on (GUN4, by name).
local LOADOUT_LEVEL = tonumber(process.env.LOADOUT_LEVEL) or (if IS_BEST then LoadoutCore.MAX_LEVEL else 1)
local GUN4_NAME = process.env.GUN4 or (if IS_BEST then "Shark Launcher" else nil)
-- The squad: every player built the same, the waves and the bosses grown for them (RoundCore), each player's own
-- Gold, chests and stall.
local PLAYERS = tonumber(process.env.PLAYERS) or 1
-- Trying the squad's numbers: BOSS_PER_PLAYER is the boss's health per extra player in place of RoundCore's.
local BOSS_PER_PLAYER = tonumber(process.env.BOSS_PER_PLAYER)
-- COUNT_PER_PLAYER: a squad's wave grows by this share of a solo one for each extra player, in place of RoundCore's.
local COUNT_PER_PLAYER = tonumber(process.env.COUNT_PER_PLAYER)
-- What LATE_WAVES makes of a relic's price at `round`, against the game's own climb.
local function lateScale(round: number): number
	if not LATE_WAVES then return 1 end
	local climb = if LATE_WAVES > 0 then 1 + math.max(round - ChestsCore.Tune.LATE_FROM, 0) / LATE_WAVES else 1
	return climb / ChestsCore.RelicClimb(round)
end
-- The squad's bodies in wave `round`.
local function squadCount(round: number): number
	if not COUNT_PER_PLAYER then return RoundCore.GetCount(round, PLAYERS) end
	return math.floor(RoundCore.GetCount(round, 1) * (1 + COUNT_PER_PLAYER * (PLAYERS - 1)) + 0.5)
end
-- The bodies the way to a boss takes after `startRound`: its next BOSS_EVERY waves'.
local function wayNeededFrom(startRound: number): number
	local needed = 0
	for round = startRound + 1, startRound + RoundCore.BOSS_EVERY do
		needed += squadCount(round)
	end
	return needed
end
-- A boss's (and its summons') health scale for the squad, at `round` (RoundCore's, or BOSS_PER_PLAYER's).
local function bossScales(round: number): (number, number)
	if not BOSS_PER_PLAYER then
		return RoundCore.GetBossHealthScale(round, PLAYERS), RoundCore.GetSummonHealthScale(round, PLAYERS)
	end
	local party = (1 + BOSS_PER_PLAYER * (PLAYERS - 1)) / RoundCore.GetBossPartyScale(1)
	return RoundCore.GetBossHealthScale(round, 1) * party, RoundCore.GetSummonHealthScale(round, 1) * party
end
-- Worn: a boss's whole set played beside the gun (SET: worn.luau's Tyrant or Brood) and the pieces' stats (EQUIP, a
-- comma list of names: their KillGold, kind damage, MaxHealth and Armor count).
local SET = process.env.SET
local EQUIP_STATS: { [string]: number } = {}
for named in string.gmatch(process.env.EQUIP or "", "[^,]+") do
	local found = nil
	for _, piece in DataCore.Equipment.All do
		if piece.Name == named then found = piece end
	end
	assert(found, `no piece {named}`)
	for _, stat in found.Stats do
		EQUIP_STATS[stat.Stat] = (EQUIP_STATS[stat.Stat] or 0) + stat.Value
	end
end
-- Robux: a Mythic Chest at every rest (MYTHIC_CHEST=1), GOLD_PACKS of $99,999 at every rest, every boss nuked (NUKE=1).
local IS_MYTHIC_CHEST = process.env.MYTHIC_CHEST == "1"
local GOLD_PACKS = tonumber(process.env.GOLD_PACKS) or 0
local IS_NUKE = process.env.NUKE == "1"
local ROBUX = {
	Chest = 99,
	GoldPack = 367,
	Nuke = 49,
	GoldPackAmount = 99999,
}
-- What the potions drunk (POTIONS) add to each upgrade, by its id.
local DRUNK: { [number]: number } = {}
for named, rarity in string.gmatch(process.env.POTIONS or "", "([^,:]+):(%a+)") do
	local recipe = nil
	for _, potion in DataCore.Potions.All do
		if potion.Name == named then recipe = potion end
	end
	assert(recipe and ERarities[rarity], `no potion {named}:{rarity}`)
	for _, effect in PotionsCore.Effects(recipe, ERarities[rarity]) do
		DRUNK[effect.Upgrade] = (DRUNK[effect.Upgrade] or 0) + effect.Amount
	end
end
local CACHE = process.env.CACHE or "/tmp/katm_deep_cache.json"

-- Waves fought whole in crowd.luau; past it, the measured throughput.
local CROWD_UP_TO = 24
-- The relics rolled to weigh a chest (chestGain).
local GAIN_ROLLS = 60
-- The grid the throughput is measured on: waves, and damage multipliers (powers of two from 1).
local GRID_WAVES = { 25, 40, 60, 80, 100, 130, 160, 200, 250, 300, 400, 500 }
local GRID_POWERS = 10
-- run.luau's: the share of a boss fight its body is shot, a summon's seconds besides its health, a shield's roar.
local BOSS_UPTIME = 0.7
local SUMMON_SECONDS = 1.5
local SHIELD_EXTRA_SECONDS = 4
-- run.luau's event timing (EventsService), its treasure schedule.
local EVENT_SECONDS, EVENT_GAP_SECONDS, EVENT_EVERY_SECONDS = 40, 45, 60
local EVENT_FIRST, EVENT_GAPS = 4, { 2, 3 }
-- An event's pay, solo, the kinds averaged (the Hot Potato needs a squad): Gems as a share of a Gem Zombie's pot (the
-- treasure's quarter of Gem Zombies at 1, the Totem 0, the hunt and the shower 0.5, the drill, the Crusher, the Boulder
-- and the siege 0.6, over eight), Gold as a Gold Zombie's pot at the treasure's three quarters (a guess for the rest).
local EVENT_GEMS = (0.25 + 0 + 0.5 + 0.5 + 0.6 * 4) / 8
local EVENT_GOLD = 0.75
-- The shop's chests (ChestsCore): one every EVERY_MIN to EVERY_MAX seconds of fighting, none with a boss up.
local CHEST_EVERY = (ChestsCore.Tune.EVERY_MIN + ChestsCore.Tune.EVERY_MAX) / 2
-- The share of each wave's Gold the casts may spend (run.luau's SHARE); the rest goes on the ladder, chests, the stall
-- and levels.
local CAST_SHARE = 0.3
-- The pod's picks while it is hot (one rarity higher), cards.luau's estimate.
local HOT_SHARE = 0.7
-- The Lich's Doom on a boss: its curse's stacks on it, every blow on it the more (LichCore.Doom, DebuffsCore). The only
-- part of a class counted on a boss.
local BOSS_CURSE = if CLASS == "Lich" then 1 + DebuffsCore.Tune.CURSE_PER_STACK * LichCore.Doom.BOSS_STACKS else 1
-- A hand's pick, best first: what makes the gun faster, then Gold, then the rest.
local CARD_ORDER = {
	EUpgradesIds.Damage,
	EUpgradesIds.FireRate,
	EUpgradesIds.Greed,
	EUpgradesIds.Haste,
	EUpgradesIds.Discount,
	EUpgradesIds.Overcharge,
	EUpgradesIds.Armor,
	EUpgradesIds.Lifesteal,
	EUpgradesIds.Regeneration,
	EUpgradesIds.Speed,
}
-- The Gem packs (ShopCore) and DOUBLE YOUR GEMS' tiers, the three before 2026-12-19 and the seven since: (least
-- Gems, Robux).
local PACKS = { { 2500, 99 }, { 7000, 249 }, { 15000, 499 }, { 33000, 999 }, { 95000, 2499 } }
local DOUBLE_TODAY = { { 825, 33 }, { 550, 22 }, { 1, 11 } }
local DOUBLE_C = { { 33000, 999 }, { 15000, 499 }, { 7000, 249 }, { 2500, 99 }, { 825, 33 }, { 550, 22 }, { 1, 11 } }

-- relics.luau's Minigun column (waves 26 and 36, boss wave 40) on 2026-12-19: (faster, boss faster) at 1, 3 and 6
-- copies of each relic it plays that is not a plain stat (those are summed below). Run it again after changing a relic.
local MEASURED = {
	["Fire Bug"] = { { 1.12, 1.17, 1.21 }, { 1.10, 1.10, 1.10 } },
	["Toad Poison"] = { { 1.09, 1.16, 1.21 }, { 1.13, 1.13, 1.13 } },
	["Ice Feather"] = { { 1.07, 1.24, 1.29 }, { 1, 1, 1 } },
	["Zap Bones"] = { { 1.11, 1.19, 1.26 }, { 1, 1, 1 } },
	["Evil Bomb"] = { { 1.08, 1.18, 1.28 }, { 1, 1, 1 } },
	["Spiky Collar"] = { { 1.08, 1.12, 1.16 }, { 1, 1, 1 } },
	["Boom Bullets"] = { { 1.14, 1.29, 1.45 }, { 1.25, 1.55, 2.00 } },
	["Silver Bullets"] = { { 1.02, 1.03, 1.09 }, { 1, 1, 1 } },
	["Kill Counter"] = { { 1.13, 1.27, 1.48 }, { 1.24, 1.54, 1.99 } },
	["Angry Tusk"] = { { 1.12, 1.23, 1.40 }, { 1, 1, 1 } },
	["Giant's Club"] = { { 1.16, 1.40, 1.57 }, { 1.27, 1.54, 1.94 } },
}
-- The stat relics summed as passives: the passive each adds to.
local STATS = {
	Damage = true,
	FireRate = true,
	CritChance = true,
	BossDamage = true,
	Haste = true,
	Armor = true,
	MaxHealth = true,
}

local basic = DataCore.Enemies.ById[EEnemiesIds.Basic]
local goldZombie = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local gemZombie = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local JACKPOT_FACTOR = 1 + RoundCore.JACKPOT_CHANCE * (RoundCore.JACKPOT_GOLD - 1)
local ladder = GunsCore.STARTER_LADDER

local gun4 = nil
if GUN4_NAME then
	for _, gun in DataCore.Weapons.All do
		if gun.Name == GUN4_NAME then gun4 = gun end
	end
	assert(gun4, `no gun {GUN4_NAME}`)
end

-- The gun of ladder step `tier` at the loadout's level (the Minigun's tier is GUN4 when one is named).
local function gunOf(tier: number)
	local base = if tier == #ladder and gun4 then gun4 else DataCore.Weapons.ById[ladder[tier].Gun]
	if LOADOUT_LEVEL <= 1 then return base end
	local out = table.clone(base)
	out.Damage = base.Damage * LoadoutCore.DamageScale(LOADOUT_LEVEL)
	return out
end

-- What the worn pieces' kind damage (EQUIP) makes of `gun`'s blows: each of its kinds its share.
local function kindScaleOf(gun): number
	local kinds = gun.Kinds or {}
	if #kinds == 0 then return 1 end
	local total = 0
	for _, kind in kinds do
		local passive = PassivesCore.KIND_DAMAGE[kind]
		total += 1 + (if passive then EQUIP_STATS[passive] or 0 else 0)
	end
	return total / #kinds
end

local function scaled(gun, damage: number, rate: number)
	local out = table.clone(gun)
	out.Damage = gun.Damage * damage
	out.FireInterval = gun.FireInterval / rate
	return out
end

-- (Gold, health) of one body of `round`'s mix on `map` (MAP) on average.
local function mixOf(round: number, map: string?): (number, number)
	local pool = {}
	local weight = RoundCore.GetPool(round, map or MAP, DataCore.Enemies.All, pool)
	local healthScale = RoundCore.GetScales(round)
	local gold, health = 0, 0
	for _, enemyData in pool do
		local share = enemyData.SpawnWeight / weight
		gold += RoundCore.GetKillGold(enemyData, round) * share * JACKPOT_FACTOR
		health += enemyData.BaseMaxHealth * healthScale * share / (enemyData.FrontGuard or 1)
	end

	return gold, health
end

-- ============================== The crowd fights, measured and cached

local cache = {}
if fs.isFile(CACHE) then cache = serde.decode("json", fs.readFile(CACHE)) end
local dirty = false

local function fought(key: string, run: () -> number): number
	local known = cache[key]
	if known then return known end
	local value = run()
	cache[key] = value
	dirty = true
	fs.writeFile(CACHE, serde.encode("json", cache))
	return value
end

-- Seconds crowd.luau takes over a whole wave `round` with `gun` (and the class at `level`, its Gold unlimited).
local function waveSeconds(gun, round: number, withClass: boolean, setName: string?): (number, { [string]: number })
	local casts = {}
	local total = 0
	for seed = 1, SEEDS do
		local worn = if withClass then Classes.New(CLASS, CLASS_LEVEL, SKILL) else Worn.New(setName)
		if withClass then
			worn.Round, worn.Gold, worn.Power = round, 1e15, RoundCore.GetAbilityScale(round)
		end
		local ran = Crowd.Wave(gun, round, RoundCore.GetCount(round, 1), seed, worn)
		total += ran / SEEDS
		if withClass then
			for name, count in worn.Casts do
				casts[name] = (casts[name] or 0) + count / SEEDS
			end
		end
	end

	return total, casts
end

-- Health a second the gun takes off wave `round`'s crowd at damage multiplier 2^`power`.
local function throughputAt(gun, round: number, power: number): number
	local key = string.format("%s|%g|%d|%d|%d", gun.Name, gun.Damage, round, power, SEEDS)
	return fought(key, function()
		local _, health = mixOf(round, "Baseplate")
		local seconds = waveSeconds(scaled(gun, 2 ^ power, 1), round, false)
		return health * RoundCore.GetCount(round, 1) / math.max(seconds, 1e-3)
	end)
end

-- What the class adds at wave `round` beside the gun at multiplier 1: health a second, and casts a second of each
-- ability (by name).
local classAdds: { [string]: { Throughput: number, Casts: { [string]: number } } } = {}
local function classAt(gun, round: number)
	local key =
		string.format("class|%s|%g|%d|%s|%d|%d", gun.Name, gun.Damage, round, CLASS or "none", CLASS_LEVEL, SEEDS)
	local known = classAdds[key]
	if known then return known end
	local stored = cache[key]
	if not stored then
		local _, health = mixOf(round, "Baseplate")
		local total = health * RoundCore.GetCount(round, 1)
		local plain = waveSeconds(gun, round, false)
		local with, casts = waveSeconds(gun, round, true)
		local perSecond = {}
		for name, count in casts do
			perSecond[name] = count / math.max(with, 1e-3)
		end
		stored = { Throughput = math.max(total / with - total / plain, 0), Casts = perSecond }
		cache[key] = stored
		fs.writeFile(CACHE, serde.encode("json", cache))
	end
	classAdds[key] = stored
	return stored
end

-- Linear between the grid's waves (past its last, on in a line), in log2 of the multiplier between powers.
local function throughput(gun, round: number, multiplier: number): number
	local power = math.clamp(math.log(math.max(multiplier, 1), 2), 0, GRID_POWERS)
	local low = math.floor(power)
	local high = math.min(low + 1, GRID_POWERS)
	local t = power - low
	local function atRound(p: number): number
		local index = 1
		while index < #GRID_WAVES - 1 and round > GRID_WAVES[index + 1] do
			index += 1
		end
		local a, b = GRID_WAVES[index], GRID_WAVES[index + 1]
		local u = math.clamp((round - a) / (b - a), 0, 1)
		return throughputAt(gun, a, p) * (1 - u) + throughputAt(gun, b, p) * u
	end
	local tLow = atRound(low)
	local base = if t > 0 then tLow * (atRound(high) / tLow) ^ t else tLow
	-- Past the measured top a doubling still doubles it (the shots are many on every body that deep).
	if multiplier > 2 ^ GRID_POWERS then
		base *= multiplier / 2 ^ GRID_POWERS
	end
	return base
end

local function classNear(gun, round: number)
	local index = 1
	while index < #GRID_WAVES - 1 and round > GRID_WAVES[index + 1] do
		index += 1
	end
	local a, b = GRID_WAVES[index], GRID_WAVES[index + 1]
	local u = math.clamp((round - a) / (b - a), 0, 1)
	local lo, hi = classAt(gun, a), classAt(gun, b)
	local casts = {}
	for name, rate in lo.Casts do
		casts[name] = rate * (1 - u) + (hi.Casts[name] or rate) * u
	end
	return lo.Throughput * (1 - u) + hi.Throughput * u, casts
end

-- What the worn set (SET) adds at wave `round` beside the gun at multiplier 1: health a second (its stomps, stabs,
-- bites and bursts as worn.luau plays them for a player who never moves).
local function setAt(gun, round: number): number
	local key = string.format("set|%s|%s|%g|%d|%d", SET or "none", gun.Name, gun.Damage, round, SEEDS)
	return fought(key, function()
		local _, health = mixOf(round, "Baseplate")
		local total = health * RoundCore.GetCount(round, 1)
		local plain = waveSeconds(gun, round, false)
		local with = waveSeconds(gun, round, false, SET)
		return math.max(total / with - total / plain, 0)
	end)
end

local function setNear(gun, round: number): number
	if not SET then return 0 end
	local index = 1
	while index < #GRID_WAVES - 1 and round > GRID_WAVES[index + 1] do
		index += 1
	end
	local a, b = GRID_WAVES[index], GRID_WAVES[index + 1]
	local u = math.clamp((round - a) / (b - a), 0, 1)
	return setAt(gun, a) * (1 - u) + setAt(gun, b) * u
end

-- ============================== The run's pieces

-- A relic's measured (faster, boss faster) at `copies`.
local function measuredAt(relic, copies: number): (number, number)
	local row = MEASURED[relic.Name]
	if not row or copies <= 0 then return 1, 1 end
	local function along(values: { number }): number
		if copies <= 1 then return 1 + (values[1] - 1) * copies end
		if copies <= 3 then return values[1] + (values[2] - values[1]) * (copies - 1) / 2 end
		if copies <= 6 then return values[2] + (values[3] - values[2]) * (copies - 3) / 3 end
		if relic.Numbers and relic.Numbers.Most then return values[3] end
		return values[3] + (values[3] - values[2]) * (copies - 6) / 3
	end
	return along(row[1]), along(row[2])
end

local function rollRelic(odds, random)
	return RelicsCore.Roll(odds, random)
end

local function cardAmount(upgradeId: number, rarity: number): number
	local data = DataCore.Upgrades.ById[upgradeId]
	return data.Value * UpgradesCore.PICK_SCALE * (UpgradesCore.MULTIPLIERS[rarity] or 1)
end

local function priceOf(tiers, gems: number): number
	for _, tier in tiers do
		if gems >= tier[1] then return tier[2] end
	end
	return 0
end

-- Robux the Gems are worth in packs: the dearest pack's rate below them, the smallest pack's rate for less.
local function robuxOf(gems: number): number
	local rate = PACKS[1][1] / PACKS[1][2]
	for _, pack in PACKS do
		if gems >= pack[1] then rate = pack[1] / pack[2] end
	end
	return gems / rate
end

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 3600, seconds % 3600 // 60)
end

-- ============================== One run

local function play(config: string)
	local isLevels = string.find(config, "A") ~= nil
	local random = H.Random.new(PLAY_SEED)
	-- Its own draws, so weighing a chest leaves the run's luck as it is.
	local gainRandom = H.Random.new(PLAY_SEED + 1000)
	local classData = nil
	for _, class in DataCore.Classes.All do
		if class.Name == CLASS then classData = class end
	end
	local abilities = {}
	if classData then
		for _, ability in classData.Abilities do
			table.insert(abilities, AbilitiesCore.AtLevel(ability, CLASS_LEVEL))
		end
	end

	local gold, tier, seconds, healthLevel = 0, 1, 0, 0
	local spentOn = { Ladder = 0, Health = 0, Abilities = 0, Chests = 0, Stall = 0, Levels = 0 }
	local earnedGold = 0
	local cardLevels: { [number]: number } = {}
	local cardSums: { [number]: number } = table.clone(DRUNK)
	local cardCount = 0
	local copies: { [number]: number } = {}
	local relicCount = 0
	local casts: { [string]: number } = {}
	local levels = 0
	local firstLevelAt = nil
	local chestsOpened, chestBank = 0, 0
	local gems, waveGemsTotal, eventGemsTotal, bossGemsTotal = 0, 0, 0, 0
	local bossesBeaten = 0
	local wayNumber, wayKills, waySeconds = 1, 0, 0
	local wayNeeded = wayNeededFrom(0)
	local robux = 0
	local owedHands, wavesSincePod, podSeconds = 0, 0, 0
	local eventSince, nextEvent, eventGap, eventCount = 0, EVENT_FIRST, 1, 0
	local rows, bossRows = {}, {}
	local hourMarks = {}
	-- What the casts may spend: CAST_SHARE of every wave's Gold, kept while unspent.
	local castPurse = 0
	-- What the rest may spend: the Gold not kept for the casts.
	local function spendable(): number
		return gold - math.min(castPurse, gold)
	end
	-- A's n-th level.
	local function levelPrice(n: number): number
		return math.min(LEVEL_FIRST * LEVEL_GROWTH ^ (n - 1), LEVEL_BASE + LEVEL_PRICE * n ^ 2)
	end
	-- A saver (SAVER=1) keeps the next weapon level's Gold back from the chests and the stall once the ladder is done.
	local function reserve(): number
		if not IS_SAVER or not isLevels or ladder[tier + 1] then return 0 end
		return levelPrice(levels + 1)
	end

	local function addRelic(relic)
		if not relic then return end
		copies[relic.Id] = (copies[relic.Id] or 0) + 1
		relicCount += 1
	end
	local function upgradeLeft(id: number): boolean
		return (cardLevels[id] or 0) < DataCore.Upgrades.ById[id].MaxLevel
	end
	local function takeCard(id: number, rarity: number)
		cardLevels[id] = (cardLevels[id] or 0) + 1
		cardSums[id] = (cardSums[id] or 0) + cardAmount(id, rarity)
		cardCount += 1
	end
	-- A hand of three of what is left, the best of it taken.
	local function pickHand()
		local left = {}
		for _, upgrade in DataCore.Upgrades.All do
			if upgradeLeft(upgrade.Id) then table.insert(left, upgrade.Id) end
		end
		if #left == 0 then return end
		local hand = {}
		for _ = 1, math.min(UpgradesCore.HAND_SIZE, #left) do
			table.insert(hand, table.remove(left, random:NextInteger(1, #left)))
		end
		for _, id in CARD_ORDER do
			if table.find(hand, id) then
				local rarity = UpgradesCore.RollRarity(random:NextNumber())
				if random:NextNumber() < HOT_SHARE then rarity = math.min(rarity + 1, ERarities.Mythic) end
				takeCard(id, rarity)
				return
			end
		end
	end
	-- What every relic and card add: (passive sums by name, wave speed-up, boss speed-up) of the kinds measured.
	local function powers()
		local sums = { Damage = 0, FireRate = 0, CritChance = 0, BossDamage = 0, Haste = 0, Armor = 0, MaxHealth = 0 }
		local faster, bossFaster = 1, 1
		for id, count in copies do
			local relic = DataCore.Relics.ById[id]
			local stats = relic.Stats
			if stats then
				for _, stat in stats do
					if STATS[stat.Stat] then
						sums[stat.Stat] += RelicsCore.Amount(stat.Value, stat.PerCopy or 0, count, stat.Most)
					end
				end
			end
			local f, b = measuredAt(relic, count)
			faster *= f
			bossFaster *= b
		end
		sums.Damage += cardSums[EUpgradesIds.Damage] or 0
		sums.FireRate += cardSums[EUpgradesIds.FireRate] or 0
		sums.Haste += cardSums[EUpgradesIds.Haste] or 0
		sums.Armor += cardSums[EUpgradesIds.Armor] or 0
		if isLevels then
			local scale = 1 + LEVEL_DAMAGE * levels
			faster *= scale
			bossFaster *= scale
		end
		return sums, faster, bossFaster
	end
	-- How the gun's power stands now, for weighing one buy against another.
	local function power(): number
		local sums, faster = powers()
		return (1 + sums.Damage) * (1 + sums.FireRate) * (1 + GunsCore.Tune.CRIT_CHANCE + sums.CritChance) * faster
	end
	-- What one more of `relic` adds to the power, as a share of it.
	local function relicGain(relic): number
		local before = power()
		local had = copies[relic.Id]
		copies[relic.Id] = (had or 0) + 1
		local gain = power() / before - 1
		copies[relic.Id] = had
		return gain
	end
	-- What a chest of `odds` adds on average.
	local function chestGain(odds): number
		local total = 0
		for _ = 1, GAIN_ROLLS do
			local relic = rollRelic(odds, gainRandom)
			if relic then
				total += relicGain(relic)
			end
		end
		return total / GAIN_ROLLS
	end
	-- Whether a relic bought at `price` for `gain` is the better buy than the next weapon level.
	local function isWorth(gain: number, price: number): boolean
		if not IS_EVEN or not isLevels or ladder[tier + 1] then return true end
		local before = power()
		levels += 1
		local levelGain = power() / before - 1
		levels -= 1
		return gain / price >= levelGain / levelPrice(levels + 1)
	end

	local Deep = require("./deepway")(H, MAP)
	for round = 1, LAST_WAVE do
		for _ = 1, owedHands do
			pickHand()
		end
		owedHands = 0

		local sums, faster, bossFaster = powers()
		local gun = gunOf(tier)
		local critRelative = (1 + (GunsCore.Tune.CRIT_CHANCE + sums.CritChance) * (GunsCore.Tune.CRIT_MULTIPLIER - 1))
			/ (1 + GunsCore.Tune.CRIT_CHANCE * (GunsCore.Tune.CRIT_MULTIPLIER - 1))
		local kindScale = kindScaleOf(gun)
		local multiplier = (1 + sums.Damage) * (1 + sums.FireRate) * critRelative * faster * kindScale
		-- The squad's wave, each player's share of it.
		local whole = squadCount(round)
		local count = Deep.Size(round, whole, wayNumber, waySeconds)
		local perPlayer = count / PLAYERS
		local moreHealth, _, moreGems = Deep.Scales(round)
		local killGold, bodyHealth = mixOf(round)
		killGold *= math.max(whole / count, 1)
		local health = bodyHealth * perPlayer

		-- The class's casts this wave, paid one by one while the Gold lasts (Discount off the price).
		local discount = math.min(cardSums[EUpgradesIds.Discount] or 0, UpgradesCore.MAX_DISCOUNT)
		local fightSeconds, castShare = 0, 1
		if round <= CROWD_UP_TO then
			local carried = scaled(gun, (1 + sums.Damage) * critRelative * faster * kindScale, 1 + sums.FireRate)
			local ran, castsRun = waveSeconds(carried, round, CLASS ~= nil, if CLASS then nil else SET)
			fightSeconds = ran * perPlayer / RoundCore.GetCount(round, 1)
			if CLASS then
				local wanted, paid = 0, 0
				for _, ability in abilities do
					local want = castsRun[ability.Name] or 0
					wanted += want
					local done = 0
					while done < want do
						local cost = AbilitiesCore.CastCost(ability, casts[ability.Name] or 0) * (1 - discount)
						if math.min(gold, castPurse) < cost then break end
						gold -= cost
						castPurse -= cost
						spentOn.Abilities += cost
						casts[ability.Name] = (casts[ability.Name] or 0) + 1
						done += 1
					end
					paid += done
				end
				castShare = if wanted > 0 then paid / wanted else 1
			end
		else
			local gunThroughput = throughput(gun, round, multiplier / moreHealth)
			local classThroughput, castRates = 0, {}
			if CLASS then
				classThroughput, castRates = classNear(gun, round)
				classThroughput /= moreHealth
			end
			-- First as if every cast were paid, then as many as the Gold pays for over those seconds.
			local setThroughput = setNear(gun, round) * multiplier / moreHealth
			local guess = health / (gunThroughput + classThroughput * (1 + sums.Damage) + setThroughput)
			if CLASS then
				local wanted, paid = 0, 0
				for _, ability in abilities do
					local want = math.floor((castRates[ability.Name] or 0) * guess * (1 + sums.Haste) + 0.5)
					wanted += want
					local done = 0
					while done < want do
						local cost = AbilitiesCore.CastCost(ability, casts[ability.Name] or 0) * (1 - discount)
						if math.min(gold, castPurse) < cost then break end
						gold -= cost
						castPurse -= cost
						spentOn.Abilities += cost
						casts[ability.Name] = (casts[ability.Name] or 0) + 1
						done += 1
					end
					paid += done
				end
				castShare = if wanted > 0 then paid / wanted else 1
			end
			fightSeconds = health / (gunThroughput + classThroughput * (1 + sums.Damage) * castShare + setThroughput)
		end

		-- No quicker than the bodies can come (RoundService meters them), whatever the pace.
		-- A squad's wave spawns as many times faster as it has more bodies than a solo one (RoundService's squadPour).
		local spawnRate = RoundCore.SPAWNS_PER_SECOND * whole / RoundCore.GetCount(round, 1)
		local fight = math.max(fightSeconds * PACE, count / spawnRate)
		local countdown = RoundCore.PREPARE_SECONDS
		if IS_SKIP then countdown = math.max(countdown + RoundCore.GetSkipAfterSeconds(round) - fight, 0) end
		local took = countdown + fight

		-- The way (run.luau's): whether its boss comes in this wave.
		local function isFullAt(share: number): boolean
			local fraction = math.clamp((took * share - countdown) / math.max(fight, 1e-6), 0, 1)
			return RoundCore.GetWayShare(wayKills + count * fraction, wayNeeded, waySeconds + took * share, wayNumber)
				>= 1
		end
		local isBoss = if Deep.IsOn then Deep.IsBossWave(round, wayNumber) else isFullAt(1)
		Deep.Took(round, fight, isBoss)
		if not isBoss then
			wayKills += count
			waySeconds += took
		end

		-- Gold and Gems of the wave.
		local clearGold, waveGems = RoundCore.GetClearRewards(round, bossesBeaten)
		waveGems *= moreGems
		local greed = cardSums[EUpgradesIds.Greed] or 0
		-- Kill Gold takes every KillGold (the cards' and potions' Greed, the pieces'); a clear's, Greed alone.
		local earned = killGold * perPlayer * (1 + greed + (EQUIP_STATS.KillGold or 0)) + clearGold * (1 + greed)
		gems += waveGems
		waveGemsTotal += waveGems

		-- Events (run.luau's schedule): their average pay, a hunt's chest every eighth.
		eventSince += took
		local isDue = round >= nextEvent or eventSince >= EVENT_EVERY_SECONDS
		if round >= EVENT_FIRST and isDue and eventSince >= EVENT_GAP_SECONDS and not isBoss then
			-- A long wave holds more than one.
			local times = math.max(math.floor(eventSince / (EVENT_SECONDS + EVENT_EVERY_SECONDS)), 1)
			eventSince = -EVENT_SECONDS
			nextEvent = round + EVENT_GAPS[eventGap]
			eventGap = eventGap % #EVENT_GAPS + 1
			for _ = 1, times do
				eventCount += 1
				local eventGems = EVENT_GEMS * RoundCore.GetTreasurePot(gemZombie.Treasure, round, 1)
				gems += eventGems
				eventGemsTotal += eventGems
				earned += EVENT_GOLD * RoundCore.GetTreasurePot(goldZombie.Treasure, round, 1)
				if eventCount % 8 == 0 then addRelic(rollRelic(RelicsCore.HUNT_ODDS, random)) end
			end
		end
		gold += earned
		earnedGold += earned
		-- What the casts left unspent goes back to the rest past three waves' share (a cooldown, not Gold, held them).
		castPurse = math.min(castPurse + earned * CAST_SHARE, earned * CAST_SHARE * 3)

		-- Buying: the ladder, the health levels, the chests on the map, then weapon levels.
		while ladder[tier + 1] and gold >= ladder[tier + 1].Price do
			tier += 1
			gold -= ladder[tier].Price
			spentOn.Ladder += ladder[tier].Price
		end
		while healthLevel < healthUpgrades.MAX_LEVEL and gold >= healthUpgrades.PRICES[healthLevel + 1] do
			healthLevel += 1
			gold -= healthUpgrades.PRICES[healthLevel]
			spentOn.Health += healthUpgrades.PRICES[healthLevel]
		end
		if round >= ChestsCore.Tune.FIRST_ROUND then
			chestBank += fight / CHEST_EVERY
			local gains = if IS_EVEN and chestBank >= 1
				then { chestGain(RelicsCore.CHEST_ODDS[1]), chestGain(RelicsCore.CHEST_ODDS[2]) }
				else { 0, 0 }
			while chestBank >= 1 do
				chestBank -= 1
				local grade = if random:NextNumber() < ChestsCore.Tune.RARE_CHANCE then 2 else 1
				local price = ChestsCore.Price(round, grade, chestsOpened) * lateScale(round)
				if spendable() - reserve() >= price and isWorth(gains[grade], price) then
					gold -= price
					spentOn.Chests += price
					chestsOpened += 1
					addRelic(rollRelic(RelicsCore.CHEST_ODDS[grade], random))
				end
			end
		end

		-- The pod (run.luau's): two hands every five waves' kills or 120 s of waves.
		seconds += took
		wavesSincePod += 1
		podSeconds += took
		if wavesSincePod >= UpgradesCore.WAVES_PER_POD or podSeconds >= UpgradesCore.POD_EVERY_SECONDS then
			owedHands += UpgradesCore.HANDS_PER_POD
			wavesSincePod, podSeconds = 0, 0
		end

		-- The boss: timed on the gun, then its chest and the stall at the rest.
		local bossSeconds = 0
		if isBoss then
			local number = wayNumber
			wayNumber += 1
			wayKills, waySeconds = 0, 0
			wayNeeded = wayNeededFrom(round)
			local boss = RoundCore.GetBoss(number, MAP, DataCore.Enemies.ById)
			if boss then
				local held = gunOf(tier)
				-- The whole squad's fire on it, every player built the same.
				local dps = held.Damage
					/ held.FireInterval
					* Crowd.CritFactor(held)
					* (1 + sums.Damage)
					* (1 + sums.FireRate)
					* critRelative
					* (1 + sums.BossDamage)
					* bossFaster
					* kindScaleOf(held)
					* PLAYERS
					* BOSS_CURSE
				local bossScale, summonScale = bossScales(round)
				local bossHealth = boss.BaseMaxHealth * bossScale
				bossSeconds = bossHealth / (dps * BOSS_UPTIME)
				for _, attack in boss.Attacks do
					local lines, summons = attack.HealthLines, attack.Summons
					if not lines or not summons then continue end
					local summon = DataCore.Enemies.ById[summons]
					local each = summon.BaseMaxHealth * (if attack.Raised then attack.Raised.Health else 1)
					local shield = (attack.Count or 4) * (each * summonScale / dps + SUMMON_SECONDS)
					bossSeconds += #lines * (math.min(shield, attack.ShieldSeconds or 25) + SHIELD_EXTRA_SECONDS)
				end
				if IS_NUKE then
					bossSeconds = 0
					robux += ROBUX.Nuke
				end
				seconds += bossSeconds
				bossesBeaten += 1
				table.insert(bossRows, { Round = round, Name = boss.Name, Seconds = bossSeconds, Clock = seconds })
				gold += RoundCore.GetKillGold(boss, round)
				earnedGold += RoundCore.GetKillGold(boss, round)
				-- Solo, the whole boss is a fair share: the Legendary chest, its Gold and Gems.
				local pay = ChestsCore.Tune.BOSS_PAY[4]
				local chestGold = RoundCore.GetTreasurePot(goldZombie.Treasure, round, 1) * pay
				local chestGems = RoundCore.GetTreasurePot(gemZombie.Treasure, round, 1)
					* ChestsCore.Tune.BOSS_GEMS
					* pay
				gold += chestGold
				earnedGold += chestGold
				local bossGems = chestGems + RoundCore.GetBossKillGems(boss.Id)
				gems += bossGems
				bossGemsTotal += bossGems
				addRelic(rollRelic(RelicsCore.CHEST_ODDS[4], random))
				-- Robux at the rest: the Mythic Chest (its first good a relic of at least Epic, each other a one-use
				-- ability ABILITY_SHARE of the time, not played here, else a relic) and the Gold packs.
				if IS_MYTHIC_CHEST then
					local chest = StallCore.Chest
					addRelic(rollRelic(chest.EPIC_ODDS, random))
					for _ = 1, 2 do
						if random:NextNumber() >= chest.ABILITY_SHARE then
							addRelic(rollRelic(chest.GOOD_ODDS, random))
						end
					end
					local poured = ChestsCore.WaveGold(round) * chest.GOLD_WAVES
					gold += poured
					earnedGold += poured
					robux += ROBUX.Chest
				end
				if GOLD_PACKS > 0 then
					gold += GOLD_PACKS * ROBUX.GoldPackAmount
					earnedGold += GOLD_PACKS * ROBUX.GoldPackAmount
					robux += GOLD_PACKS * ROBUX.GoldPack
				end
				-- The stall: six different relics, four cards, two of each a player.
				local seen = {}
				for _ = 1, StallCore.RELICS do
					local relic = nil
					for _ = 1, 20 do
						relic = rollRelic(StallCore.Tune.RELIC_ODDS, random)
						if relic and not seen[relic.Id] then break end
					end
					if not relic then continue end
					seen[relic.Id] = true
					for _ = 1, StallCore.Tune.STOCK do
						local price = StallCore.RelicPrice(round, relic) * lateScale(round)
						if spendable() - reserve() < price or not isWorth(relicGain(relic), price) then break end
						gold -= price
						spentOn.Stall += price
						addRelic(relic)
					end
				end
				local pool = {}
				for _, upgrade in DataCore.Upgrades.All do
					table.insert(pool, upgrade.Id)
				end
				for _ = 1, StallCore.CARDS do
					local id = table.remove(pool, random:NextInteger(1, #pool))
					local rarity = UpgradesCore.RollRarity(random:NextNumber())
					for _ = 1, StallCore.Tune.STOCK do
						if not upgradeLeft(id) then break end
						local price = StallCore.CardPrice(round, rarity)
						if spendable() - reserve() < price then break end
						gold -= price
						spentOn.Stall += price
						takeCard(id, rarity)
					end
				end
			end
		end

		-- A: weapon levels with what is left.
		if isLevels and not ladder[tier + 1] and round >= LEVELS_FROM then
			-- KEEP_CHESTS chests' Gold is kept for the ones the next wave brings.
			local kept = 0
			for index = 0, KEEP_CHESTS - 1 do
				kept += ChestsCore.Price(round, 1, chestsOpened + index) * lateScale(round)
			end
			while spendable() - kept >= levelPrice(levels + 1) do
				levels += 1
				firstLevelAt = firstLevelAt or round
				local price = levelPrice(levels)
				gold -= price
				spentOn.Levels += price
			end
		end

		local hour = seconds // 3600
		if not hourMarks[hour] then hourMarks[hour] = { Round = round, Gems = gems } end
		local basicSeconds = basic.BaseMaxHealth
			* RoundCore.GetScales(round)
			* moreHealth
			/ (gun.Damage / gun.FireInterval * Crowd.CritFactor(gun) * multiplier)
		rows[round] = {
			Took = took,
			Fight = fight,
			Count = count,
			Boss = bossSeconds,
			Basic = basicSeconds,
			Earned = earned,
			Gold = gold,
			Relics = relicCount,
			Cards = cardCount,
			Levels = levels,
			Multiplier = multiplier,
			CastShare = castShare,
			Clock = seconds,
			Gems = gems,
			MaxHealth = healthUpgrades.BASE
				+ healthUpgrades.GAIN * healthLevel
				+ sums.MaxHealth
				+ (EQUIP_STATS.MaxHealth or 0),
			Armor = 1 - (1 - math.min(sums.Armor, UpgradesCore.MAX_ARMOR)) * (1 - (EQUIP_STATS.Armor or 0)),
			Robux = robux,
		}
	end

	return {
		Rows = rows,
		Bosses = bossRows,
		Spent = spentOn,
		Earned = earnedGold,
		Gems = gems,
		WaveGems = waveGemsTotal,
		EventGems = eventGemsTotal,
		BossGems = bossGemsTotal,
		Casts = casts,
		FirstLevelAt = firstLevelAt,
	}
end

-- ============================== Report

print(
	string.format(
		"A run of %d to wave %d on %s, %s at loadout level %d, %s, pace %.2f%s, seeds %d. A: +%.2f damage a level, the n-th %d x %g^(n-1) Gold, at most %d + %d n^2.",
		PLAYERS,
		LAST_WAVE,
		MAP,
		GUN4_NAME or "the free ladder",
		LOADOUT_LEVEL,
		if CLASS then string.format("%s level %d (%s)", CLASS, CLASS_LEVEL, SKILL) else "no class",
		PACE,
		if IS_SKIP then " skipping" else "",
		SEEDS,
		LEVEL_DAMAGE,
		LEVEL_FIRST,
		LEVEL_GROWTH,
		LEVEL_BASE,
		LEVEL_PRICE
	)
)

local MARKS = { 20, 40, 60, 100, 150, 200, 250, 300, 400, 500 }
for _, config in CONFIGS do
	local result = play(config)
	local rows = result.Rows
	print(string.format("\n=== %s", config))
	print(
		"wave  clock   wave s  Basic s  power x  casts paid  Gold: wave  unspent    relics  cards  levels  Gems so far  Gems/h since last"
	)
	local previous = 0
	for _, wave in MARKS do
		local row = rows[wave]
		if not row then continue end
		local before = rows[math.max(previous, 1)]
		previous = wave
		local perHour = (row.Gems - before.Gems) / math.max(row.Clock - before.Clock, 1) * 3600
		print(
			string.format(
				"%-5d %-7s %-7.0f %-8.2f %-8.1f %-11s %-11.0f %-10.0f %-7d %-6d %-7d %-12.0f %.0f",
				wave,
				clock(row.Clock),
				row.Took,
				row.Basic,
				row.Multiplier,
				string.format("%.0f%%", row.CastShare * 100),
				row.Earned,
				row.Gold,
				row.Relics,
				row.Cards,
				row.Levels,
				row.Gems,
				perHour
			)
		)
	end
	local cells = {}
	local passTen, passThirty = nil, nil
	for _, boss in result.Bosses do
		table.insert(cells, string.format("%d:%.1f", boss.Round, boss.Seconds / 60))
		if not passTen and boss.Seconds > 600 then passTen = boss.Round end
		if not passThirty and boss.Seconds > 1800 then passThirty = boss.Round end
	end
	print("bosses (wave:minutes): " .. table.concat(cells, " "))
	print(
		string.format(
			"a boss fight first passes 10 minutes at wave %s, 30 at %s",
			if passTen then tostring(passTen) else "none",
			if passThirty then tostring(passThirty) else "none"
		)
	)
	if result.FirstLevelAt then print(`the first weapon level bought at wave {result.FirstLevelAt}`) end
	-- How many blows down the player from full health on Hell (no mercy): a blow at full health leaves 1
	-- (CharacterService), so never fewer than two. A boss's is its BaseDamage; some of its moves hit harder.
	local mapBoss = RoundCore.GetBoss(1, MAP, DataCore.Enemies.ById)
	local heavy = DataCore.Enemies.ById[EEnemiesIds.Heavy]
	local function blows(maxHealth: number, armor: number, base: number, round: number): number
		local _, damageScale = RoundCore.GetScales(round)
		local blow = base * damageScale * (1 - armor)
		return math.max(math.ceil(maxHealth / blow), 2)
	end
	local survival = {}
	for _, wave in MARKS do
		local row = rows[wave]
		if not row then continue end
		table.insert(
			survival,
			string.format(
				"%d: %d HP, %.0f%% armor, %d/%d/%d",
				wave,
				row.MaxHealth,
				row.Armor * 100,
				blows(row.MaxHealth, row.Armor, basic.BaseDamage, wave),
				blows(row.MaxHealth, row.Armor, heavy.BaseDamage, wave),
				if mapBoss then blows(row.MaxHealth, row.Armor, mapBoss.BaseDamage, wave) else 0
			)
		)
	end
	print(
		`blows to down on Hell (Basic/Heavy/{if mapBoss then mapBoss.Name else "boss"}): `
			.. table.concat(survival, "; ")
	)
	if rows[LAST_WAVE].Robux > 0 then print(`Robux spent in the run: {rows[LAST_WAVE].Robux}`) end
	local spent = result.Spent
	local last = rows[LAST_WAVE]
	print(
		string.format(
			"Gold earned %.0f: ladder %.0f, health %.0f, abilities %.0f, chests %.0f, stall %.0f, levels %.0f, unspent %.0f",
			result.Earned,
			spent.Ladder,
			spent.Health,
			spent.Abilities,
			spent.Chests,
			spent.Stall,
			spent.Levels,
			last.Gold
		)
	)
	local castCells = {}
	for name, count in result.Casts do
		table.insert(castCells, string.format("%s %d", name, count))
	end
	if process.env.WAVES == "1" then
		-- Every wave's own fight, at pace 1.
		for round, row in rows do
			print(string.format("WAVE %d %.1f %d", round, row.Fight / PACE, row.Count))
		end
	end
	print("casts paid: " .. table.concat(castCells, ", "))
	print(
		string.format(
			"Gems (Normal): waves %.0f, events %.0f, bosses and their chests %.0f",
			result.WaveGems,
			result.EventGems,
			result.BossGems
		)
	)
	print("run to wave  clock   Gems Normal  /hour   Gems Hell  pack Robux (Hell)  double before  double now")
	for _, wave in { 45, 100, 150, 200, 300, 500 } do
		local row = rows[wave]
		if not row then continue end
		local hell = row.Gems * 3
		print(
			string.format(
				"%-12d %-7s %-12.0f %-7.0f %-11.0f %-18.0f %-14d %d",
				wave,
				clock(row.Clock),
				row.Gems,
				row.Gems / (row.Clock / 3600),
				hell,
				robuxOf(hell),
				priceOf(DOUBLE_TODAY, hell),
				priceOf(DOUBLE_C, hell)
			)
		)
	end
end

if dirty then print("\n(crowd fights measured and cached in " .. CACHE .. ")") end
