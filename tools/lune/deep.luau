-- A deep solo run with every way a player grows stronger counted (Balance.md sections 9, 18 and 19): the free gun
-- ladder, the pod's cards and the stall's, relics from the shop's chests, the boss's chest, the stall and the hunt, a
-- class's abilities bought cast by cast, the run weapon levels sold past the ladder's top (GunsCore.RunLevelPrice) and
-- the waves' Gems as RoundCore pays them (growing past wave 20, more for each boss beaten). Made on 2026-12-19 to weigh
-- the levels and the growing Gems before they went in (Balance.md section 9, "Weapon levels", and 18).
-- Run from the repo root:
--   lune run tools/lune/deep.luau "$PWD" [last wave] [free|best] [configs]
-- configs: a comma list of base (no run weapon levels) and A (the game's, the default both). best: the Shark Launcher
-- at its top level in tier 4 and the class's abilities at their top level, where free has the Minigun and level 1.
-- Environment:
--   CLASS (Human; "none": the gun alone), SKILL (pro), PACE (0.5), SKIP (1), SEEDS (1: each crowd fight's), PLAY_SEED (7:
--   the run's own draws of relics, hands and chests: another seed is another run of the same player), POTIONS (none);
--   LEVEL_DAMAGE, LEVEL_PRICE, LEVEL_BASE (GunsCore's RUN_LEVEL_DAMAGE, RUN_LEVEL_CLIMB, RUN_LEVEL_BASE, to try others),
--   LEVELS_FROM (0: the first wave levels are sold on, the ladder done), SAVER (0; 1: the next level's Gold kept back
--   from chests and the stall), KEEP_CHESTS (0: chests' Gold kept back from the levels for the next wave's chests);
--   CACHE (the crowd fights measured, a JSON file; delete it after changing a gun, an enemy, a class or RoundCore).
--
-- How it is worked out, and what it leaves out:
--   * Up to wave CROWD_UP_TO each wave is fought in crowd.luau as run.luau fights it. Past it a wave's seconds are its
--     health over the throughput crowd.luau measured for the gun at a grid of waves and damage multipliers (cached),
--     plus the class's abilities' throughput measured beside it at the multiplier 1 (their blows grow with the Damage
--     passive and fall off with the casts the Gold pays for).
--   * Every power is one multiplier on the gun: (1 + Damage) (1 + FireRate) and crits, the cards' and the stat relics'
--     summed as passives.luau sums them, times each other relic's measured speed-up (relics.luau's Minigun column at 1,
--     3 and 6 copies, held past 6 for a relic with a Most, carried on in a line for one without). Relics relics.luau
--     does not play (Gold, walking, defenses, downings, the ultimate, poison alone) add nothing here.
--   * A boss is timed as run.luau times it (BOSS_UPTIME of the fight on its body, its shields), on the gun alone.
--   * POTIONS="Gold Hunter:Common,Fast Shots:Mythic" drinks those as the run starts (PotionsCore.Effects), summed
--     with the cards as upgradeStats sums them: their damage, fire rate, haste, Gold and discount count here.
--   * The player is never hurt here: dodging, downs, revives and equipment are left out. Events pay their
--     average (EVENT_GEMS of a Gem Zombie's pot, EVENT_GOLD of a Gold Zombie's), a hunt's chest every eighth.
--   * A buyer who splits the Gold: CAST_SHARE of every wave's for the casts, the rest for the ladder, the health
--     levels, every chest on the map and every stall good, then (A) weapon levels with what is left (KEEP_CHESTS: but
--     that many chests' price).
--   * A wave is never quicker than its bodies can spawn (RoundCore.SPAWNS_PER_SECOND), whatever the pace.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])

local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
local ChestsCore = H.require("ReplicatedStorage/Shared/Core/ChestsCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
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
local CLASS_LEVEL = if IS_BEST then 6 else 1
local PACE = tonumber(process.env.PACE) or 0.5
local IS_SKIP = (process.env.SKIP or "1") == "1"
local SEEDS = tonumber(process.env.SEEDS) or 1
-- The run's own draws (relics, hands, chests' grades): another seed is another run of the same player.
local PLAY_SEED = tonumber(process.env.PLAY_SEED) or 7
local LEVEL_DAMAGE = tonumber(process.env.LEVEL_DAMAGE) or GunsCore.RUN_LEVEL_DAMAGE
local LEVEL_PRICE = tonumber(process.env.LEVEL_PRICE) or GunsCore.RUN_LEVEL_CLIMB
local KEEP_CHESTS = tonumber(process.env.KEEP_CHESTS) or 0
local LEVELS_FROM = tonumber(process.env.LEVELS_FROM) or 0
local LEVEL_BASE = tonumber(process.env.LEVEL_BASE) or GunsCore.RUN_LEVEL_BASE
local IS_SAVER = process.env.SAVER == "1"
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
local MAP = "Baseplate"

-- Waves fought whole in crowd.luau; past it, the measured throughput.
local CROWD_UP_TO = 24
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
	["Fire Beetle"] = { { 1.12, 1.17, 1.21 }, { 1.10, 1.10, 1.10 } },
	["Toad Venom"] = { { 1.09, 1.16, 1.21 }, { 1.13, 1.13, 1.13 } },
	["Frost Feather"] = { { 1.07, 1.24, 1.29 }, { 1, 1, 1 } },
	["Eel Spine"] = { { 1.11, 1.19, 1.26 }, { 1, 1, 1 } },
	["Imp Bomb"] = { { 1.08, 1.18, 1.28 }, { 1, 1, 1 } },
	["Thorn Collar"] = { { 1.08, 1.12, 1.16 }, { 1, 1, 1 } },
	["Blast Rounds"] = { { 1.14, 1.29, 1.45 }, { 1.25, 1.55, 2.00 } },
	["Silver Rounds"] = { { 1.02, 1.03, 1.09 }, { 1, 1, 1 } },
	["Hunter's Tally"] = { { 1.13, 1.27, 1.48 }, { 1.24, 1.54, 1.99 } },
	["Boar Tusk"] = { { 1.12, 1.23, 1.40 }, { 1, 1, 1 } },
	["Giant's Club"] = { { 1.16, 1.40, 1.57 }, { 1.27, 1.54, 1.94 } },
}
-- The stat relics summed as passives: the passive each adds to.
local STATS = { Damage = true, FireRate = true, CritChance = true, BossDamage = true, Haste = true }

local basic = DataCore.Enemies.ById[EEnemiesIds.Basic]
local goldZombie = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local gemZombie = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local JACKPOT_FACTOR = 1 + RoundCore.JACKPOT_CHANCE * (RoundCore.JACKPOT_GOLD - 1)
local ladder = GunsCore.STARTER_LADDER
local shark = nil
for _, gun in DataCore.Weapons.All do
	if gun.Name == "Shark Launcher" then shark = gun end
end

local function gunOf(tier: number)
	local base = DataCore.Weapons.ById[ladder[tier].Gun]
	if IS_BEST and tier == #ladder and shark then
		local top = table.clone(shark)
		top.Damage = shark.Damage * LoadoutCore.DamageScale(LoadoutCore.MAX_LEVEL)
		return top
	end
	return base
end

local function scaled(gun, damage: number, rate: number)
	local out = table.clone(gun)
	out.Damage = gun.Damage * damage
	out.FireInterval = gun.FireInterval / rate
	return out
end

-- (Gold, health) of one body of `round`'s mix on average.
local function mixOf(round: number): (number, number)
	local pool = {}
	local weight = RoundCore.GetPool(round, MAP, DataCore.Enemies.All, pool)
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
local function waveSeconds(gun, round: number, withClass: boolean): (number, { [string]: number })
	local casts = {}
	local total = 0
	for seed = 1, SEEDS do
		local worn = if withClass then Classes.New(CLASS, CLASS_LEVEL, SKILL) else Worn.New(nil)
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
		local _, health = mixOf(round)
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
		local _, health = mixOf(round)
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
	local wayNeeded = RoundCore.GetWayNeeded(0, 1)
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
		return LEVEL_BASE + LEVEL_PRICE * n ^ 2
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
		local sums = { Damage = 0, FireRate = 0, CritChance = 0, BossDamage = 0, Haste = 0 }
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
		if isLevels then
			sums.Damage += LEVEL_DAMAGE * levels
		end
		return sums, faster, bossFaster
	end

	for round = 1, LAST_WAVE do
		for _ = 1, owedHands do
			pickHand()
		end
		owedHands = 0

		local sums, faster, bossFaster = powers()
		local gun = gunOf(tier)
		local critRelative = (1 + (GunsCore.Tune.CRIT_CHANCE + sums.CritChance) * (GunsCore.Tune.CRIT_MULTIPLIER - 1))
			/ (1 + GunsCore.Tune.CRIT_CHANCE * (GunsCore.Tune.CRIT_MULTIPLIER - 1))
		local multiplier = (1 + sums.Damage) * (1 + sums.FireRate) * critRelative * faster
		local count = RoundCore.GetCount(round, 1)
		local killGold, bodyHealth = mixOf(round)
		local health = bodyHealth * count

		-- The class's casts this wave, paid one by one while the Gold lasts (Discount off the price).
		local discount = math.min(cardSums[EUpgradesIds.Discount] or 0, UpgradesCore.MAX_DISCOUNT)
		local fightSeconds, castShare = 0, 1
		if round <= CROWD_UP_TO then
			local carried = scaled(gun, (1 + sums.Damage) * critRelative * faster, 1 + sums.FireRate)
			local ran, castsRun = waveSeconds(carried, round, CLASS ~= nil)
			fightSeconds = ran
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
			local gunThroughput = throughput(gun, round, multiplier)
			local classThroughput, castRates = 0, {}
			if CLASS then
				classThroughput, castRates = classNear(gun, round)
			end
			-- First as if every cast were paid, then as many as the Gold pays for over those seconds.
			local guess = health / (gunThroughput + classThroughput * (1 + sums.Damage))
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
			fightSeconds = health / (gunThroughput + classThroughput * (1 + sums.Damage) * castShare)
		end

		-- No quicker than the bodies can come (RoundService meters them), whatever the pace.
		local fight = math.max(fightSeconds * PACE, count / RoundCore.SPAWNS_PER_SECOND)
		local countdown = RoundCore.PREPARE_SECONDS
		if IS_SKIP then countdown = math.max(countdown + RoundCore.GetSkipAfterSeconds(round) - fight, 0) end
		local took = countdown + fight

		-- The way (run.luau's): whether its boss comes in this wave.
		local function isFullAt(share: number): boolean
			local fraction = math.clamp((took * share - countdown) / math.max(fight, 1e-6), 0, 1)
			return RoundCore.GetWayShare(wayKills + count * fraction, wayNeeded, waySeconds + took * share, wayNumber)
				>= 1
		end
		local isBoss = isFullAt(1)
		if not isBoss then
			wayKills += count
			waySeconds += took
		end

		-- Gold and Gems of the wave.
		local clearGold, waveGems = RoundCore.GetClearRewards(round, isBoss, bossesBeaten)
		local greed = cardSums[EUpgradesIds.Greed] or 0
		local earned = (killGold * count + clearGold) * (1 + greed)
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
			while chestBank >= 1 do
				chestBank -= 1
				local grade = if random:NextNumber() < ChestsCore.Tune.RARE_CHANCE then 2 else 1
				local price = ChestsCore.Price(round, grade, chestsOpened)
				if spendable() - reserve() >= price then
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
			wayNeeded = RoundCore.GetWayNeeded(round, 1)
			local boss = RoundCore.GetBoss(number, MAP, DataCore.Enemies.ById)
			if boss then
				local held = gunOf(tier)
				local dps = held.Damage
					/ held.FireInterval
					* Crowd.CritFactor(held)
					* (1 + sums.Damage)
					* (1 + sums.FireRate)
					* critRelative
					* (1 + sums.BossDamage)
					* bossFaster
				local bossHealth = boss.BaseMaxHealth * RoundCore.GetBossHealthScale(round, 1)
				local summonScale = RoundCore.GetSummonHealthScale(round, 1)
				bossSeconds = bossHealth / (dps * BOSS_UPTIME)
				for _, attack in boss.Attacks do
					local lines, summons = attack.HealthLines, attack.Summons
					if not lines or not summons then continue end
					local summon = DataCore.Enemies.ById[summons]
					local shield = (attack.Count or 4) * (summon.BaseMaxHealth * summonScale / dps + SUMMON_SECONDS)
					bossSeconds += #lines * (math.min(shield, attack.ShieldSeconds or 25) + SHIELD_EXTRA_SECONDS)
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
				gems += chestGems
				bossGemsTotal += chestGems
				addRelic(rollRelic(RelicsCore.CHEST_ODDS[4], random))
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
						local price = StallCore.RelicPrice(round, relic)
						if spendable() - reserve() < price then break end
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
				kept += ChestsCore.Price(round, 1, chestsOpened + index)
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
			/ (gun.Damage / gun.FireInterval * Crowd.CritFactor(gun) * multiplier)
		rows[round] = {
			Took = took,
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
		"A solo run to wave %d, %s, %s, pace %.2f%s, seeds %d. A: +%.2f damage a level, the n-th %d + %d n^2 Gold.",
		LAST_WAVE,
		if IS_BEST then "best (Shark Launcher top level)" else "free guns",
		if CLASS then string.format("%s level %d (%s)", CLASS, CLASS_LEVEL, SKILL) else "no class",
		PACE,
		if IS_SKIP then " skipping" else "",
		SEEDS,
		LEVEL_DAMAGE,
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
	print("casts paid: " .. table.concat(castCells, ", "))
	print(
		string.format(
			"Gems (Normal): waves %.0f, events %.0f, boss chests %.0f",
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
