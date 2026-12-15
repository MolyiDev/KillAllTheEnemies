-- Headless model of a whole run (Balance.md section 9): how long each wave and each boss takes, when each gun step is
-- afforded, how hard the waves press and how many blows a player stands. One player (or a party, each with the same
-- gun) who buys the next gun step the moment the Gold is there and takes every card the pod brings. Waves are fought
-- as guns.luau fights a crowd (crowd.luau: standing still, shooting the nearest), so the seconds are a gun's best and
-- the share of bodies that reach the player is a worst case. Three card hands are read side by side:
--   * none: no card ever adds damage;
--   * average: every card picked as often as any other, at the average rarity;
--   * gunner: Damage or Fire Rate whenever a hand shows one (53% of hands), at the average rarity.
-- A boss is not fought here, only timed: its health over the gun's damage a second while it can be shot
-- (BOSS_UPTIME, an estimate) plus each shield (its summons' health over the same gun, or the shield's own seconds).
-- Crits are in the waves (crowd.luau) and at their average on a boss; kill Gold counts jackpots at their average.
-- A boss's whole set worn (worn.luau: Tyrant, Brood) plays in every wave, and on a boss adds its damage a second at the
-- guns' distance (the boss table) and within its tricks' reach (near); its last table is what the set did all run.
-- Run from the repo root:
-- A class (classes.luau) plays its abilities in every wave instead of a set; its spend comes off the run's Gold
-- (GOLD=free: none), and its boss fights are the gun's alone.
--   lune run tools/lune/run.luau "$PWD" [players] [last wave] [set|none] [class] [level] [pro|normal|noob]
-- Shards (TEnemy.Shard, the Game place's MutationService): each wave body's type at its share of the wave's mix, at
-- its drop chance, to the player who killed it (a party's own share of the wave); a boss's to every player at its own
-- chance. The last table is a player's shards of each kind and Gems at every 20th wave: the black market's prices.
-- TREASURE=1 kills every treasure body (EventsService: from wave 4 every 2 or 3 waves, never a boss wave, a Gem Zombie
-- one in four from its IntroRound), each paying its pot (RoundCore.GetTreasurePot) at its odds' average: the party
-- shares the damage evenly, so each player is paid one player's worth.
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local UpgradesCore = H.require("ReplicatedStorage/GlobalShared/Core/UpgradesCore")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local EUpgradesIds = H.require("ReplicatedStorage/Types/Enums/Data/EUpgradesIds")
local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")
local healthUpgrades = H.require("ReplicatedStorage/Shared/Utils/healthUpgrades")
local Crowd = require("./crowd")(H)
local Worn = require("./worn")(H)
local Classes = require("./classes")(H)

local PLAYERS = tonumber(process.args[2]) or 1
local LAST_WAVE = tonumber(process.args[3]) or 45
local SET = if process.args[4] == "none" then nil else process.args[4]
local CLASS = process.args[5]
local CLASS_LEVEL = tonumber(process.args[6]) or 1
local SKILL = process.args[7] or "normal"
local IS_TREASURE = process.env.TREASURE == "1"
-- EventsService's schedule, its gaps taken in turn (2, 3, 2, ...) for their average; and its Gem share.
local TREASURE_FIRST, TREASURE_GAPS, TREASURE_GEM_CHANCE = 4, { 2, 3 }, 0.25
-- The share of each wave's Gold a class's abilities may spend (SHARE=0.3 in the environment) while a gun step is left to
-- buy; the rest climbs the ladder. Once the last step is bought every coin is theirs.
local SHARE = tonumber(process.env.SHARE) or 0.3
assert(SET == nil or SET == "Tyrant" or SET == "Brood", "a set worn is Tyrant or Brood")
local MAP = "Baseplate"
local SEEDS = 3
-- The share of picks taken while the upgrade pod is hot (one rarity higher, UpgradesCore.RarityAt): it lands among the
-- players, so most are. An estimate, not measured.
local HOT_SHARE = 0.7
-- The share of a boss fight its body can be shot and the player is shooting it: the rest is its dives, leaps and
-- hangs, and the player running from a warning with their back to it. An estimate, not measured.
local BOSS_UPTIME = 0.7
-- Seconds lost to each summon besides shooting it: turning to it, walking to it, its rise.
local SUMMON_SECONDS = 1.5
-- The roar that raises a shield and the body coming back from it.
local SHIELD_EXTRA_SECONDS = 4
-- A hand of three out of ten different cards shows Damage or Fire Rate this often: 1 - C(8,3) / C(10,3).
local GUNNER_SHARE = 1 - 56 / 120
-- CharacterService's Tune: health back a second, once nothing has hit for this long. Keep them in step.
local REGEN_PER_SECOND = 5
local REGEN_DELAY_SECONDS = 4

-- The average of UpgradesCore's rarity multipliers by its weights (kept in step with RARITY_WEIGHTS there), each card
-- taken HOT_SHARE of the time one rarity higher.
local function averageOf(shift: number): number
	local function at(rarity: number): number
		return UpgradesCore.MULTIPLIERS[math.min(rarity + shift, ERarities.Mythic)]
	end
	return (
		450 * at(ERarities.Common)
		+ 250 * at(ERarities.Uncommon)
		+ 150 * at(ERarities.Rare)
		+ 100 * at(ERarities.Epic)
		+ 40 * at(ERarities.Legendary)
		+ 10 * at(ERarities.Mythic)
	) / 1000
end
local AVERAGE_RARITY = averageOf(0) * (1 - HOT_SHARE) + averageOf(1) * HOT_SHARE

local UPGRADES = DataCore.Upgrades.ById
local UPGRADE_COUNT = #DataCore.Upgrades.All

-- The cards picked before wave `round` is fought: UpgradesCore.HANDS_PER_POD hands every UpgradesCore.WAVES_PER_POD
-- waves, picked at the pod (a boss's after its fall).
local function cardsBy(round: number): number
	return (round - 1) // UpgradesCore.WAVES_PER_POD * UpgradesCore.HANDS_PER_POD
end

-- What `picks` picks of a card add up to, at the average rarity (UpgradesCore.Amount).
local function cardSum(upgradeId: number, picks: number): number
	local data = UPGRADES[upgradeId]
	return data.Value * UpgradesCore.PICK_SCALE * AVERAGE_RARITY * math.min(picks, data.MaxLevel)
end

-- (damage, fire rate, armor) a hand adds after `cards` cards.
local HANDS = {
	{
		Name = "none",
		Of = function(_: number)
			return 0, 0, 0
		end,
	},
	{
		Name = "average",
		Of = function(cards: number)
			local each = cards / UPGRADE_COUNT
			return cardSum(EUpgradesIds.Damage, each),
				cardSum(EUpgradesIds.FireRate, each),
				cardSum(EUpgradesIds.Armor, each)
		end,
	},
	{
		Name = "gunner",
		Of = function(cards: number)
			local each = cards * GUNNER_SHARE / 2
			return cardSum(EUpgradesIds.Damage, each), cardSum(EUpgradesIds.FireRate, each), 0
		end,
	},
}

local function gunWith(gun, damage: number, rate: number)
	local out = table.clone(gun)
	out.Damage = gun.Damage * (1 + damage)
	out.FireInterval = gun.FireInterval / (1 + rate)
	return out
end

-- What jackpots add to a body's kill Gold on average (RoundCore.JACKPOT_*: never a boss's, and a pool holds none).
local JACKPOT_FACTOR = 1 + RoundCore.JACKPOT_CHANCE * (RoundCore.JACKPOT_GOLD - 1)

-- The Gold one body of `round`'s mix pays on average, jackpots counted, and the health of one.
local function mixOf(round: number): (number, number)
	local pool = {}
	local weight = RoundCore.GetPool(round, MAP, DataCore.Enemies.All, pool)
	local healthScale = RoundCore.GetScales(round)
	local gold, health = 0, 0
	for _, enemyData in pool do
		local share = enemyData.SpawnWeight / weight
		gold += RoundCore.GetKillGold(enemyData, round) * share * JACKPOT_FACTOR
		-- A guard's front takes its share of each blow (TEnemy.FrontGuard), as crowd.luau's standing player meets it.
		health += enemyData.BaseMaxHealth * healthScale * share / (enemyData.FrontGuard or 1)
	end

	return gold, health
end

-- Seconds a boss of `round` lasts against `dps` a player.
local function bossSeconds(boss, round: number, dps: number): number
	local health = boss.BaseMaxHealth * RoundCore.GetBossHealthScale(round, PLAYERS)
	local summonScale = RoundCore.GetSummonHealthScale(round, PLAYERS)
	local party = dps * PLAYERS
	local seconds = health / (party * BOSS_UPTIME)
	for _, attack in boss.Attacks do
		local lines = attack.HealthLines
		local summons = attack.Summons
		if not lines or not summons then continue end
		local summon = DataCore.Enemies.ById[summons]
		local count = attack.Count or 4
		local shield = count * (summon.BaseMaxHealth * summonScale / party + SUMMON_SECONDS)
		seconds += #lines * (math.min(shield, attack.ShieldSeconds or 25) + SHIELD_EXTRA_SECONDS)
	end

	return seconds
end

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- The hand the waves are fought with.
local AVERAGE = HANDS[2]
local ladder = GunsCore.STARTER_LADDER
local basic = DataCore.Enemies.ById[EEnemiesIds.Basic]

local worn = if CLASS then Classes.New(CLASS, CLASS_LEVEL, SKILL) else Worn.New(SET)
local isClass = CLASS ~= nil

print(
	string.format(
		"A run of %d, %d player(s), starter guns, the average hand of cards, %s set worn. Ladder prices: %s. Health levels: %s (+%d each).",
		LAST_WAVE,
		PLAYERS,
		worn.Name,
		table.concat(GunsCore.LADDER_PRICES, " / "),
		table.concat(healthUpgrades.PRICES, " / "),
		healthUpgrades.GAIN
	)
)
print(
	"\nwave  bodies  health  gun              Basic: shots, s   wave s  reach  hurt   gold: wave  held    clock   bought"
)

local gold, tier, seconds = 0, 1, 0
local goldZombie = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local gemZombie = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local nextTreasure, treasureGap = TREASURE_FIRST, 1
-- What the run's waves and its treasure bodies paid: Gold, Gems.
local waveGold, waveGems, treasureGold, treasureGems = 0, 0, 0, 0
-- What the class's abilities may still spend of it (SHARE).
local purse = 0
-- A player's shards of each kind so far (enemy Name -> count), and at every SHARD_EVERY-th wave with the Gems then.
local shards: { [string]: number } = {}
local shardRows = {}
local SHARD_EVERY = 20
local sinceBoss = 0
local bossRows = {}
-- The gun each wave was fought with, cards counted: the event bodies' table times them with it.
local gunAt = {}
for round = 1, LAST_WAVE do
	local damage, rate = AVERAGE.Of(cardsBy(round))
	local step = ladder[tier]
	local base = DataCore.Weapons.ById[step.Gun]
	local gun = gunWith(base, damage, rate)
	gunAt[round] = gun
	local count = RoundCore.GetCount(round, PLAYERS)
	-- A party shares the wave: each fights their share of it.
	local own = math.max(math.floor(count / PLAYERS + 0.5), 1)

	local waveSeconds, reach, hurt = 0, 0, 0
	local spent = 0
	local saved = if isClass then worn.Save() else nil
	local purseNow = if ladder[tier + 1] then math.min(purse, gold) else gold
	for seed = 1, SEEDS do
		if isClass then
			worn.Restore(saved)
			worn.Round, worn.DamageBonus, worn.Gold = round, damage, purseNow
		end
		local ran, reached, taken = Crowd.Wave(gun, round, own, seed, worn)
		waveSeconds += ran / SEEDS
		reach += reached / SEEDS
		hurt += taken / SEEDS
		if isClass then
			spent += (purseNow - worn.Gold) / SEEDS
		end
	end
	gold -= spent
	purse -= spent

	local killGold, bodyHealth = mixOf(round)
	local clearGold, clearGems = RoundCore.GetClearRewards(round)
	local earned = killGold * own + clearGold
	waveGold += earned
	waveGems += clearGems
	if IS_TREASURE and round >= nextTreasure and not RoundCore.IsBossRound(round) then
		nextTreasure = round + TREASURE_GAPS[treasureGap]
		treasureGap = treasureGap % #TREASURE_GAPS + 1
		local gemShare = if round >= gemZombie.IntroRound then TREASURE_GEM_CHANCE else 0
		local loot = RoundCore.GetTreasurePot(goldZombie.Treasure, round, PLAYERS) / PLAYERS * (1 - gemShare)
		earned += loot
		treasureGold += loot
		treasureGems += RoundCore.GetTreasurePot(gemZombie.Treasure, round, PLAYERS) / PLAYERS * gemShare
	end
	gold += earned
	purse += earned * SHARE

	local pool = {}
	local poolWeight = RoundCore.GetPool(round, MAP, DataCore.Enemies.All, pool)
	for _, enemyData in pool do
		local drop = enemyData.Shard
		if not drop then continue end
		local name = DataCore.Shards.ById[drop.Type].Name
		shards[name] = (shards[name] or 0) + own * enemyData.SpawnWeight / poolWeight * drop.Chance
	end

	local healthScale = RoundCore.GetScales(round)
	local basicHealth = basic.BaseMaxHealth * healthScale
	-- A shotgun's pellets on one body at fighting distance: all of them.
	local shots = math.ceil(basicHealth / gun.Damage)

	local bought = {}
	while ladder[tier + 1] and gold >= ladder[tier + 1].Price do
		tier += 1
		gold -= ladder[tier].Price
		bought[#bought + 1] = ladder[tier].Label
	end

	seconds += RoundCore.PREPARE_SECONDS + waveSeconds
	sinceBoss += RoundCore.PREPARE_SECONDS + waveSeconds
	print(
		string.format(
			"%-5d %-7d %-7.0f %-16s %2d, %-4.2f         %-7.1f %3.0f%%   %-6.0f %-11.0f %-7.0f %-7s %s",
			round,
			count,
			bodyHealth * count,
			base.Name,
			shots,
			(shots - 1) * gun.FireInterval,
			waveSeconds,
			reach * 100,
			hurt,
			earned,
			gold,
			clock(seconds),
			table.concat(bought, ", ")
		)
	)

	if not RoundCore.IsBossRound(round) then continue end
	local boss = RoundCore.GetBoss(round, MAP, DataCore.Enemies.ById)
	if not boss then continue end
	-- The gun held as the boss arrives: what the wave just bought counts.
	local held = DataCore.Weapons.ById[ladder[tier].Gun]
	local health = boss.BaseMaxHealth * RoundCore.GetBossHealthScale(round, PLAYERS)
	local row = { Round = round, Boss = boss, Gun = held, Way = sinceBoss, Health = health, Hands = {} }
	for index, hand in HANDS do
		local handDamage, handRate = hand.Of(cardsBy(round))
		local carried = gunWith(held, handDamage, handRate)
		local dps = carried.Damage / carried.FireInterval * Crowd.CritFactor(carried)
		local near = dps + Worn.BossDps(SET, carried, health, true)
		dps += Worn.BossDps(SET, carried, health, false)
		row.Hands[index] = { Dps = dps, Seconds = bossSeconds(boss, round, dps), Near = bossSeconds(boss, round, near) }
		if hand == AVERAGE then
			seconds += row.Hands[index].Seconds
		end
	end

	bossRows[#bossRows + 1] = row
	sinceBoss = 0
	gold += RoundCore.GetKillGold(boss, round)
	if boss.Shard then
		local name = DataCore.Shards.ById[boss.Shard.Type].Name
		shards[name] = (shards[name] or 0) + boss.Shard.Chance
	end
	if round % SHARD_EVERY == 0 then
		shardRows[#shardRows + 1] = { Round = round, Shards = table.clone(shards), Gems = waveGems + treasureGems }
	end
end

if LAST_WAVE % SHARD_EVERY ~= 0 then
	shardRows[#shardRows + 1] = { Round = LAST_WAVE, Shards = table.clone(shards), Gems = waveGems + treasureGems }
end

print(
	"\nbodies: the wave's count. health: all of them together. Basic: the gun's shots and seconds on one Basic Zombie."
)
print("reach: the share of the wave that got to a player who never moved. hurt: the health their blows took from them")
print(
	string.format(
		"(a player has %d, to %d with every level, and gets %d back a second after %d s unhurt). held: Gold after buying.",
		healthUpgrades.BASE,
		healthUpgrades.BASE + healthUpgrades.GAIN * healthUpgrades.MAX_LEVEL,
		REGEN_PER_SECOND,
		REGEN_DELAY_SECONDS
	)
)

print(
	"\nboss            wave  health   gun              way there  | hand: damage a second, the fight, against the way there"
)
for _, row in bossRows do
	local cells = {}
	for index, hand in HANDS do
		local own = row.Hands[index]
		cells[#cells + 1] = string.format(
			"%s %4.0f %s x%.2f%s",
			hand.Name,
			own.Dps,
			clock(own.Seconds),
			own.Seconds / row.Way,
			if SET then string.format(" (near %s)", clock(own.Near)) else ""
		)
	end
	print(
		string.format(
			"%-15s %-5d %-8.0f %-16s %-10s | %s",
			row.Boss.Name,
			row.Round,
			row.Health,
			row.Gun.Name,
			clock(row.Way),
			table.concat(cells, " | ")
		)
	)
end

print(
	string.format(
		"\nwaves paid %.0f Gold and %.0f Gems a player; the treasure bodies %.0f Gold (+%.0f%%) and %.1f Gems (+%.0f%%).",
		waveGold,
		waveGems,
		treasureGold,
		100 * treasureGold / waveGold,
		treasureGems,
		100 * treasureGems / waveGems
	)
)

-- The events' bodies a player shoots down (EventsService/Kinds), on a boss summon's scale: seconds of the gun the wave
-- is fought with, the average hand's cards and crits counted, on one standing body (a shotgun's pellets all in), the
-- party's guns together. Each data file says what it is set to.
local EVENT_BODIES = {
	EEnemiesIds.GoldZombie,
	EEnemiesIds.GemZombie,
	EEnemiesIds.DirtMound,
	EEnemiesIds.MeteorCrystal,
	EEnemiesIds.CursedTotem,
}
local eventHeader = { "wave  gun             " }
for _, id in EVENT_BODIES do
	eventHeader[#eventHeader + 1] = string.format("%-22s", DataCore.Enemies.ById[id].Name)
end
print("\nevent bodies: health, and seconds of the gun held (average hand) | " .. table.concat(eventHeader, " "))
for _, round in { 5, 8, 10, 13, 16, 19, 22, 25, 30, 35, 39, 45, 50, 55, 59 } do
	local gun = gunAt[round]
	if not gun then continue end
	local dps = gun.Damage / gun.FireInterval * Crowd.CritFactor(gun) * PLAYERS
	local scale = RoundCore.GetSummonHealthScale(round, PLAYERS)
	local cells = { string.format("%-5d %-15s", round, gun.Name) }
	for _, id in EVENT_BODIES do
		local health = DataCore.Enemies.ById[id].BaseMaxHealth * scale
		cells[#cells + 1] = string.format("%6.0f, %5.1f s         ", health, health / dps)
	end
	print(table.concat(cells, " "))
end

-- The set's (or class's) run: every wave's seeds summed, so each total is over SEEDS.
print(
	string.format(
		"\nthe run with %s%s: %s in all, a player of %d health who never moves takes %.0f from blows, gets %.0f back from bites and heals and %.0f from regeneration, and goes down %.1f times.",
		worn.Name,
		if isClass then "" else " worn",
		clock(seconds),
		worn.MaxHealth,
		worn.Hurt / SEEDS,
		worn.Healed / SEEDS,
		worn.Regen / SEEDS,
		worn.Downs / SEEDS
	)
)
if isClass then
	-- Its abilities over the run: casts, what each dealt (to what the bodies had left), the Gold paid.
	local lines = {}
	for name, dealt in worn.Dealt do
		local casts = worn.Casts[name]
		lines[#lines + 1] = if casts
			then string.format("%s: %.0f casts, %.0f dealt", name, casts / SEEDS, dealt / SEEDS)
			else string.format("%s: %.0f dealt", name, dealt / SEEDS)
	end
	for name, casts in worn.Casts do
		if not worn.Dealt[name] then lines[#lines + 1] = string.format("%s: %.0f casts", name, casts / SEEDS) end
	end
	table.sort(lines)
	print("the class: " .. table.concat(lines, "; "))
	print(string.format("Gold on abilities: %.0f", worn.Spent / SEEDS))
else
	print(string.format("Its tricks dealt %.0f.", worn.Dealt / SEEDS))
	local firedNames = {}
	for name, times in worn.Fired do
		firedNames[#firedNames + 1] = string.format("%s %.0f", name, times / SEEDS)
	end
	table.sort(firedNames)
	if #firedNames > 0 then print("went off: " .. table.concat(firedNames, ", ")) end
end

print(
	"\nblows to down a player (bare: base health, no armor | built: every health level, the average hand's armor), never one: a blow at full health leaves 1 (CharacterService.Damage)"
)
print("wave  " .. (function()
	local names = {}
	for _, enemyData in DataCore.Enemies.All do
		if enemyData.BaseDamage > 0 then names[#names + 1] = string.format("%-18s", enemyData.Name) end
	end
	return table.concat(names, " ")
end)())
local builtHealth = healthUpgrades.BASE + healthUpgrades.GAIN * healthUpgrades.MAX_LEVEL
for _, round in { 1, 5, 10, 20, 40, 60 } do
	if round > LAST_WAVE then continue end
	local _, damageScale = RoundCore.GetScales(round)
	local _, _, armor = AVERAGE.Of(cardsBy(round))
	local cells = {}
	for _, enemyData in DataCore.Enemies.All do
		if enemyData.BaseDamage <= 0 then continue end
		-- Its hardest single blow.
		local scale = 0
		for _, attack in enemyData.Attacks do
			scale = math.max(scale, attack.DamageScale)
		end

		local blow = enemyData.BaseDamage * damageScale * scale
		cells[#cells + 1] = string.format(
			"%3.0f: %2d | %2d       ",
			blow,
			math.max(math.ceil(healthUpgrades.BASE / blow), 2),
			math.max(math.ceil(builtHealth / (blow * (1 - math.min(armor, UpgradesCore.MAX_ARMOR)))), 2)
		)
	end
	print(string.format("%-5d %s", round, table.concat(cells, " ")))
end

-- The shards a player has from the run's start (the waves' and the bosses' drops), each type with how many a Gem: the
-- black market's prices (Balance.md, the black market).
local shardTypes = DataCore.Shards.All
local shardHeader = { "\nshards a player, from the start (and a Gem's worth) | wave  Gems  " }
for _, shard in shardTypes do
	shardHeader[#shardHeader + 1] = string.format("%-22s", shard.Name)
end
print(table.concat(shardHeader, " "))
for _, row in shardRows do
	local cells = { string.format("%-5d %-5.0f", row.Round, row.Gems) }
	for _, shard in shardTypes do
		local count = row.Shards[shard.Name] or 0
		cells[#cells + 1] = string.format("%6.1f (%.4f)        ", count, count / row.Gems)
	end
	print(table.concat(cells, " "))
end
