-- Headless check of the economy (Balance.md): what an hour of play pays three players (a new one, a regular, a good
-- one) in Gems and shards, source by source, and how many hours every weapon, level, class and market price asks of
-- each, with what its Robux price saves. Every price and prize is read off the Cores; only how people play is a guess
-- (PLAYERS and the notes under each table). The seconds of a run are run.luau's, run here as it stands.
-- Run from the repo root after changing a Gem prize, a Gem price, a shard drop or anything that changes a run's length:
--   lune run tools/lune/economy.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)

for _, name in { "LevelRewardsCore", "DailyRewardsCore", "FreeRewardsCore", "AfkCore", "SpinsCore" } do
	H.Replace(`ReplicatedStorage/Shared/Core/{name}`, `{ROOT}/src/Lobby/Shared/Core/{name}.luau`)
end
local function global(name: string)
	return H.require(`ReplicatedStorage/GlobalShared/Core/{name}`)
end
local function place(name: string)
	return H.require(`ReplicatedStorage/Shared/Core/{name}`)
end

local DataCore = global("DataCore")
local LoadoutCore = global("LoadoutCore")
local AbilitiesCore = global("AbilitiesCore")
local BlackMarketCore = global("BlackMarketCore")
local MissionsCore = global("MissionsCore")
local OrdersCore = global("OrdersCore")
local AchievementsCore = global("AchievementsCore")
local PotionsCore = global("PotionsCore")
local PrizesCore = global("PrizesCore")
local ShopCore = global("ShopCore")
local RoundCore = place("RoundCore")
local ChestsCore = place("ChestsCore")
local RestCore = place("RestCore")
local LevelRewardsCore = place("LevelRewardsCore")
local DailyRewardsCore = place("DailyRewardsCore")
local FreeRewardsCore = place("FreeRewardsCore")
local AfkCore = place("AfkCore")
local SpinsCore = place("SpinsCore")
local doubleGems = H.require("ReplicatedStorage/Shared/Utils/doubleGems")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")

-- DEEP=1: the run after wave 20 as DeepCore has it for who stays (deepway.luau), on the Spider Cave.
local IS_DEEP = process.env.DEEP == "1"
local MAP = if IS_DEEP then "SpiderCave" else "Baseplate"
local Deep = require("./deepway")(H, MAP)
-- How people play: the wave a run ends on; Pace, the share of run.luau's wave seconds they take (they skip waves and
-- have classes, paid guns and cards: the user's own run took 0.42 of the model's; bosses are not shortened); minutes
-- between two runs (results, lobby, teleport, the pods); the share of their runs they extract from; and casts of an
-- ability a wave.
local PLAYERS = {
	{ Name = "new", Wave = 12, Pace = 1, LobbyMinutes = 3, Extracts = 0.25, CastsAWave = 0.6 },
	{ Name = "regular", Wave = 25, Pace = 0.8, LobbyMinutes = 2.5, Extracts = 0.5, CastsAWave = 1 },
	{ Name = "good", Wave = 45, Pace = 0.6, LobbyMinutes = 2, Extracts = 0.75, CastsAWave = 1.5 },
}
local ULTIMATE_KILLS = 110
local HOURS_A_DAY = 1
-- The day each rarity's achievements are done by (the hardest ones never counted).
local ACHIEVED_BY = { Common = 2, Uncommon = 10, Rare = 40, Epic = 90 }
-- The player who gets better: new for this many hours, then a regular, then good.
local LEARNS = { 5, 30 }
local MAX_DAYS = 3000

local function readNumber(file: string, key: string): number
	local value = string.match(fs.readFile(`{ROOT}/{file}`), key .. " = ([%d%.]+)")
	return assert(tonumber(value), `no {key} in {file}`)
end

-- The events' Gems, as shares of a Gem Zombie's pot, every kind as likely as any other (the Hot Potato pays a
-- holder who goes down for the squad, so a player alone nothing).
local KINDS = "src/Game/Server/Services/EventsService/Kinds/"
local eventShare = 0
local kindCount = 9
eventShare += readNumber(KINDS .. "Treasure.luau", "GEM_CHANCE") / kindCount
for _, name in { "Hunt", "Meteor", "Drill", "Crusher", "Boulder", "Siege" } do
	eventShare += readNumber(`{KINDS}{name}.luau`, "GEMS_SHARE") / kindCount
end
local EVENTS = "src/Game/Server/Services/EventsService/init.luau"
local EVENT_FIRST = readNumber(EVENTS, "FIRST_ROUND")
local EVENT_GAP = (readNumber(EVENTS, "GAP_MIN") + readNumber(EVENTS, "GAP_MAX")) / 2
local GEM_TREASURE = DataCore.Enemies.ById[EEnemiesIds.GemZombie].Treasure

-- run.luau's table at `pace` (its PACE: when the bosses come follows how fast the waves go, RoundCore.GetWayShare):
-- each wave's seconds at the model's pace (countdown in), and each boss's fight by the wave it came in.
local runCache: { [number]: { any } } = {}
local function runSeconds(last: number, pace: number): ({ number }, { [number]: number })
	if not runCache[pace] then
		local out = process.exec(
			"lune",
			{ "run", `{ROOT}/tools/lune/run.luau`, ROOT, "1", "60", "none" },
			{ env = { PACE = tostring(pace), DEEP = if IS_DEEP then "1" else "0", MAP = MAP } }
		)
		assert(out.ok, out.stderr)
		local waves, bosses = {}, {}
		for line in string.gmatch(out.stdout, "[^\n]+") do
			local wave, seconds = string.match(line, "^(%d+)%s+%d+%s+%d+%s+.-%d+, [%d%.]+%s+([%d%.]+)%s+%d+%%")
			if wave then waves[tonumber(wave)] = tonumber(seconds) + RoundCore.PREPARE_SECONDS end
			local bossWave, minutes, rest =
				string.match(line, "^%d+ [%a%s%-]-%s+(%d+)%s+%d+%s+%d+%s.-average%s+%d+%s+(%d+):(%d+)")
			if bossWave then bosses[tonumber(bossWave)] = tonumber(minutes) * 60 + tonumber(rest) end
		end
		runCache[pace] = { waves, bosses }
	end
	assert(runCache[pace][1][last], "run.luau's table was not read")
	return runCache[pace][1], runCache[pace][2]
end

-- Every player's runs side by side (a minute or more each), so the tables below find them made.
local running = #PLAYERS
local failed: string?
for _, player in PLAYERS do
	task.spawn(function()
		local ok, problem = pcall(runSeconds, player.Wave, player.Pace)
		if not ok then failed = tostring(problem) end
		running -= 1
	end)
end
while running > 0 do
	task.wait(0.1)
end
assert(not failed, failed)

-- One run to `last`: hours with its lobby time, Gems by source, kills by enemy, shards by type.
local function runOf(last: number, pace: number, lobbyMinutes: number, extracts: number, difficulty: number)
	local waves, bosses = runSeconds(last, pace)
	local scale = MissionsCore.PRIZE_SCALES[difficulty]
	local run = {
		Seconds = lobbyMinutes * 60,
		Wave = 0,
		Event = 0,
		Boss = 0,
		BossChest = 0,
		Extract = 0,
		Mission = 0,
		Xp = 0,
		Kills = 0,
		ByEnemy = {},
		Shards = {},
		Bosses = 0,
		BossKills = {},
	}
	local nextEvent = EVENT_FIRST
	for round = 1, last do
		run.Seconds += waves[round] * pace + (bosses[round] or 0)
		local isBoss = bosses[round] ~= nil
		local _, gems, xp = RoundCore.GetClearRewards(round)
		local _, _, moreGems = Deep.Scales(round)
		run.Wave += gems * moreGems * scale
		run.Xp += xp
		if round >= nextEvent and not isBoss then
			nextEvent += EVENT_GAP
			run.Event += RoundCore.GetTreasurePot(GEM_TREASURE, round, 1) * eventShare * scale
		end
		local pool = {}
		local weight = RoundCore.GetPool(round, MAP, DataCore.Enemies.All, pool)
		local count = RoundCore.GetCount(round, 1)
		run.Kills += count
		for _, enemy in pool do
			local killed = count * enemy.SpawnWeight / weight
			run.ByEnemy[enemy.Id] = (run.ByEnemy[enemy.Id] or 0) + killed
			if enemy.Shard then
				run.Shards[enemy.Shard.Type] = (run.Shards[enemy.Shard.Type] or 0) + killed * enemy.Shard.Chance
			end
		end
		local boss = if isBoss then RoundCore.GetBoss(run.Bosses + 1, MAP, DataCore.Enemies.ById) else nil
		if boss then
			run.Bosses += 1
			run.BossKills[boss.Id] = (run.BossKills[boss.Id] or 0) + 1
			run.Boss += RoundCore.GetBossKillGems(boss.Id) * scale
			local tune = ChestsCore.Tune
			run.BossChest += RoundCore.GetTreasurePot(GEM_TREASURE, round, 1) * tune.BOSS_GEMS * tune.BOSS_PAY[ChestsCore.BossGrade(
				1,
				1
			)] * scale
			if boss.Shard then run.Shards[boss.Shard.Type] = (run.Shards[boss.Shard.Type] or 0) + boss.Shard.Chance end
		end
	end
	run.Extract = RestCore.BonusGems(run.Wave + run.Event + run.Boss + run.BossChest, run.Bosses) * extracts
	local mission = MissionsCore.LIST[1]
	if last >= mission.StageRounds[#mission.StageRounds] then
		local gems, xp = MissionsCore.PrizeOf(mission, difficulty)
		run.Mission = gems * extracts
		run.Xp += xp * extracts
	end
	run.Gems = run.Wave + run.Event + run.Boss + run.BossChest + run.Extract + run.Mission
	return run
end

-- What a board of `kind` pays (Gems, Xp) a player who does `perDay` runs of `run` for `days` days: each group's average
-- over its orders, a order counted when its goal is reached in the period.
local function boardOf(kind: string, run, player, runsADay: number, days: number): (number, number)
	local groups = {}
	for _, order in OrdersCore.ById do
		if (kind == "Daily") ~= (order.Id < 100) then continue end
		local runs = runsADay * days
		local done
		if order.Metric == "Kills" then
			done = runs * (if order.Enemy then run.ByEnemy[order.Enemy] or 0 else run.Kills)
		elseif order.Metric == "Bosses" then
			done = runs * (if order.Enemy then run.BossKills[order.Enemy] or 0 else run.Bosses)
		elseif order.Metric == "Waves" then
			done = runs * player.Wave
		elseif order.Metric == "BestWave" then
			done = player.Wave
		elseif order.Metric == "Runs" then
			done = runs
		elseif order.Metric == "Abilities" then
			done = runs * player.Wave * player.CastsAWave
		else
			done = runs * run.Kills / ULTIMATE_KILLS
		end
		local group = groups[order.Group] or { Count = 0, Gems = 0, Xp = 0 }
		groups[order.Group] = group
		group.Count += 1
		if done >= order.Goal then
			group.Gems += PrizesCore.AmountOf(order.Prizes, "Gems")
			group.Xp += PrizesCore.AmountOf(order.Prizes, "Xp")
		end
	end
	local gems, xp = 0, 0
	for _, group in groups do
		gems += group.Gems / group.Count
		xp += group.Xp / group.Count
	end
	return gems, xp
end

local spinGems, spinXp, spinWeight = 0, 0, 0
for _, prize in SpinsCore.PRIZES do
	spinWeight += prize.Weight
	if prize.Kind == "Gems" then
		spinGems += prize.Amount * prize.Weight
	else
		spinXp += prize.Amount * prize.Weight
	end
end
spinGems /= spinWeight
spinXp /= spinWeight

local freeGems = FreeRewardsCore.GemsOf(FreeRewardsCore.GRAND)
for index in FreeRewardsCore.STEPS do
	freeGems += FreeRewardsCore.GemsOf(index)
end

-- What a day of each player's play pays, that does not change from day to day.
local profiles = {}
for _, player in PLAYERS do
	local run = runOf(player.Wave, player.Pace, player.LobbyMinutes, player.Extracts, 1)
	local runsAnHour = 3600 / run.Seconds
	local runsADay = runsAnHour * HOURS_A_DAY
	local dailyGems, dailyXp = boardOf("Daily", run, player, runsADay, 1)
	local weeklyGems, weeklyXp = boardOf("Weekly", run, player, runsADay, 7)
	profiles[player.Name] = {
		Player = player,
		Run = run,
		RunsAnHour = runsAnHour,
		RunGems = run.Gems * runsADay,
		Daily = dailyGems,
		Weekly = weeklyGems / 7,
		Xp = run.Xp * runsADay + dailyXp + weeklyXp / 7 + SpinsCore.FREE_PER_DAY * spinXp,
		Spins = SpinsCore.FREE_PER_DAY * spinGems,
	}
end

local achievementGems = {}
for _, entry in AchievementsCore.LIST do
	local by = if entry.IsHardest then nil else ACHIEVED_BY[entry.Rarity]
	if not by then continue end
	achievementGems[by] = (achievementGems[by] or 0) + PrizesCore.AmountOf(entry.Prizes, "Gems")
end

-- Every day of a player's play: the Gems they have made by its end, and that day's by source. `pick` gives the profile
-- of a day.
local function simulate(pick: (day: number) -> any)
	local made, days, level, xp = 0, {}, 1, 0
	for day = 1, MAX_DAYS do
		local own = pick(day)
		local row = { Run = own.RunGems, Daily = own.Daily, Weekly = own.Weekly, Spins = own.Spins }
		xp += own.Xp
		local levelGems = 0
		while xp >= PrizesCore.XpOf(level) do
			xp -= PrizesCore.XpOf(level)
			level += 1
			local reward = LevelRewardsCore.RewardAt(level, "Free", false)
			levelGems += PrizesCore.AmountOf(reward, "Gems") + PrizesCore.AmountOf(reward, "Spins") * spinGems
		end
		row.Level = levelGems
		-- The gun is new the first time round, and its Gems instead after.
		row.Login = DailyRewardsCore.GemsOf((day - 1) % DailyRewardsCore.DAYS + 1, day > DailyRewardsCore.DAYS)
			+ PrizesCore.AmountOf(DailyRewardsCore.REWARDS[(day - 1) % DailyRewardsCore.DAYS + 1], "Spins")
				* spinGems
		row.Free = if day == 2 then freeGems else 0
		row.Achievement = 0
		for by, gems in achievementGems do
			local from = if by == ACHIEVED_BY.Common
				then 1
				elseif by == ACHIEVED_BY.Uncommon then ACHIEVED_BY.Common + 1
				elseif by == ACHIEVED_BY.Rare then ACHIEVED_BY.Uncommon + 1
				else ACHIEVED_BY.Rare + 1
			if day >= from and day <= by then
				row.Achievement += gems / (by - from + 1)
			end
		end
		for _, gems in row do
			made += gems
		end
		row.Made, row.Level_ = made, level
		days[day] = row
	end
	return days
end

local paths = {}
for _, player in PLAYERS do
	local own = profiles[player.Name]
	paths[#paths + 1] = {
		Name = player.Name,
		Days = simulate(function()
			return own
		end),
	}
end
paths[#paths + 1] = {
	Name = "learns",
	Days = simulate(function(day: number)
		local hours = (day - 1) * HOURS_A_DAY
		return if hours < LEARNS[1] then profiles.new elseif hours < LEARNS[2] then profiles.regular else profiles.good
	end),
}

local function hoursTo(path, gems: number): string
	for day, row in path.Days do
		if row.Made < gems then continue end
		local before = if day > 1 then path.Days[day - 1].Made else 0
		return string.format("%.1f", (day - 1 + (gems - before) / (row.Made - before)) * HOURS_A_DAY)
	end
	return "-"
end

print("Runs (Normal, solo, lobby time in), and what one pays")
print(
	"player    wave  minutes  runs/h | waves events bosses boss chest extract mission = Gems  | Gems/h of runs | kills"
)
for _, player in PLAYERS do
	local own = profiles[player.Name]
	local run = own.Run
	print(
		string.format(
			"%-9s %-5d %-8.1f %-6.1f | %-5.0f %-6.0f %-6.0f %-10.0f %-7.0f %-7.0f = %-5.0f | %-14.0f | %.0f",
			player.Name,
			player.Wave,
			run.Seconds / 60,
			own.RunsAnHour,
			run.Wave,
			run.Event,
			run.Boss,
			run.BossChest,
			run.Extract,
			run.Mission,
			run.Gems,
			run.Gems * own.RunsAnHour,
			run.Kills
		)
	)
end

print(
	"\nGems an hour of runs by the wave they end on (0.6 of the model's seconds, extracted every time, 2.5 min between runs), Normal and Hell; the"
)
print("last wave's own Gems an hour while it is fought")
for _, wave in { 5, 12, 20, 25, 30, 40, 45, 60 } do
	local run = runOf(wave, 0.6, 2.5, 1, 1)
	local waves = runSeconds(wave, 0.6)
	local _, gems = RoundCore.GetClearRewards(wave)
	print(
		string.format(
			"wave %-3d %5.1f min  %5.0f Gems  %5.0f Gems/h  Hell %5.0f  | that wave %4.0f Gems/h",
			wave,
			run.Seconds / 60,
			run.Gems,
			run.Gems / run.Seconds * 3600,
			runOf(wave, 0.6, 2.5, 1, 4).Gems / run.Seconds * 3600,
			gems * select(3, Deep.Scales(wave)) / (waves[wave] * 0.6) * 3600
		)
	)
end

print(`\nGems a day at {HOURS_A_DAY} h a day, the average of days 1-7, 8-28 and 29-84`)
local SOURCES = { "Run", "Daily", "Weekly", "Level", "Login", "Spins", "Achievement", "Free" }
print("player    days     " .. (function()
	local names = {}
	for _, name in SOURCES do
		names[#names + 1] = string.format("%-11s", name)
	end
	return table.concat(names, " ")
end)() .. " total  level")
for _, path in paths do
	for _, span in { { 1, 7 }, { 8, 28 }, { 29, 84 } } do
		local cells, total = {}, 0
		for _, name in SOURCES do
			local sum = 0
			for day = span[1], span[2] do
				sum += path.Days[day][name]
			end
			sum /= span[2] - span[1] + 1
			total += sum
			cells[#cells + 1] = string.format("%-11.0f", sum)
		end
		print(
			string.format(
				"%-9s %2d-%-5d %s %-6.0f %d",
				path.Name,
				span[1],
				span[2],
				table.concat(cells, " "),
				total,
				path.Days[span[2]].Level_
			)
		)
	end
end
local rates = AfkCore.DEFAULTS
local afkGems, afkXp = AfkCore.Payout(rates, false)
local afkPremium = AfkCore.Payout(rates, true)
local afkHour = 3600 / rates.IntervalSeconds
print(
	string.format(
		"AFK an hour: %.0f Gems (Premium %.0f), %.0f%% of a level; a night of 8 h %.0f (Premium %.0f)",
		afkGems * afkHour,
		afkPremium * afkHour,
		afkXp * afkHour,
		afkGems * afkHour * 8,
		afkPremium * afkHour * 8
	)
)

-- What some players have on top of the day above: the world left on overnight, the passes, the harder difficulties.
print("\nOn top of a day after the first month (Gems, and how much more of the day it is)")
local AFK_NIGHT = 8
for _, path in paths do
	local day = 0
	for at = 29, 84 do
		for _, name in SOURCES do
			day += path.Days[at][name] / 56
		end
	end
	local runs = 0
	for at = 29, 84 do
		runs += path.Days[at].Run / 56
	end
	local cells = {}
	for _, extra in
		{
			{ `AFK {AFK_NIGHT} h`, afkGems * afkHour * AFK_NIGHT },
			{ "AFK Premium", afkPremium * afkHour * AFK_NIGHT },
			{ "VIP's runs", runs * ShopCore.VIP_GEMS },
			{ "Double Gems", runs },
			{ "runs on Hard", runs * (MissionsCore.PRIZE_SCALES[2] - 1) },
			{ "runs on Hell", runs * (MissionsCore.PRIZE_SCALES[4] - 1) },
		}
	do
		cells[#cells + 1] = string.format("%s +%.0f (+%.0f%%)", extra[1], extra[2], 100 * extra[2] / day)
	end
	print(string.format("%-9s %5.0f a day | %s", path.Name, day, table.concat(cells, " | ")))
end

local function levelsOf(gun): number
	local total = 0
	for level = 1, LoadoutCore.MAX_LEVEL - 1 do
		total += LoadoutCore.UpgradeCost(gun, level)
	end
	return total
end

print("\nHours to each, from a new save, every Gem saved for it alone")
local header = { string.format("%-44s %8s", "", "Gems") }
for _, path in paths do
	header[#header + 1] = string.format("%8s", path.Name)
end
print(table.concat(header, " "))
local function milestone(name: string, gems: number)
	local cells = { string.format("%-44s %8d", name, gems) }
	for _, path in paths do
		cells[#cells + 1] = string.format("%8s", hoursTo(path, gems))
	end
	print(table.concat(cells, " "))
end

local uncommons, gemsGuns, gemsLevels, allLevels = 0, 0, 0, 0
for tier = 1, LoadoutCore.TIERS do
	local first = true
	for _, gun in LoadoutCore.ByTier[tier] do
		local levels = levelsOf(gun)
		allLevels += levels
		if gun.Price == 0 then
			milestone(`T{tier} {gun.Name} to level {LoadoutCore.MAX_LEVEL}`, levels)
			gemsLevels += levels
			continue
		end
		-- One an achievement gives costs nothing to get, and its levels what any other's do.
		if gun.Achievement and not gun.IsBlackMarket then
			gemsLevels += levels
		end
		if not LoadoutCore.IsForGems(gun) then continue end
		if gun.Rarity == "Uncommon" then
			uncommons += gun.Price
		end
		gemsGuns += gun.Price
		gemsLevels += levels
		if first then
			milestone(`T{tier} {gun.Name} ({gun.Rarity}), the tier's first`, gun.Price)
			milestone(`T{tier} {gun.Name} to level {LoadoutCore.MAX_LEVEL}`, gun.Price + levels)
			first = false
		end
	end
end
milestone("every Uncommon weapon", uncommons)
local classes = 0
for _, class in AbilitiesCore.ClassesByRarity do
	if not AbilitiesCore.GemsPrice(class) then continue end
	classes += class.Price
	milestone(`class {class.Name} ({class.Rarity})`, class.Price)
end
milestone("every class", classes)
local classLevels = 0
for _, class in AbilitiesCore.ClassesByRarity do
	local own = 0
	for level = 1, AbilitiesCore.MAX_LEVEL - 1 do
		own += AbilitiesCore.UpgradeCost(class, level) * AbilitiesCore.UltimateSlot(class)
	end
	classLevels += own
	milestone(`{class.Name}'s abilities, all to the last level`, own)
end
milestone("every weapon and level Gems sell", gemsGuns + gemsLevels)
milestone("everything (weapons, classes, all levels)", gemsGuns + gemsLevels + classes + classLevels)

print(
	"\nThe market: hours of runs until every shard type its price asks for is in (nothing brewed), and its Gems' worth"
)
print(
	string.format(
		"%-18s %-10s %5s | %8s %8s %8s | %6s %9s | %s",
		"",
		"",
		"Gems",
		"new",
		"regular",
		"good",
		"Robux",
		"Gems worth",
		"Robux/h of the good player"
	)
)
-- The hours of runs each player takes to have every type of `costs`, side by side.
local function shardHours(costs: { any }): string
	local cells = {}
	for _, player in PLAYERS do
		local own = profiles[player.Name]
		local most = 0
		for _, cost in costs do
			local each = (own.Run.Shards[cost.Shard.Id] or 0) * own.RunsAnHour
			most = math.max(most, if each > 0 then cost.Amount / each else math.huge)
		end
		cells[#cells + 1] = if most == math.huge then "   never" else string.format("%8.1f", most)
	end
	return table.concat(cells, " ")
end
for _, gun in BlackMarketCore.Pool do
	local robux = BlackMarketCore.ROBUX[gun.Name]
	print(
		string.format(
			"T%d %-15s %-10s %5d | %s | %s",
			gun.Tier,
			gun.Name,
			gun.Rarity,
			gun.Price,
			shardHours(BlackMarketCore.PriceOf(gun)),
			if robux
				then string.format("%6d %9d", robux.Price, ShopCore.RobuxToGems(robux.Price))
				else "     -         -"
		)
	)
end
print("shards an hour: " .. (function()
	local lines = {}
	for _, player in PLAYERS do
		local own = profiles[player.Name]
		local cells = {}
		for _, shard in DataCore.Shards.All do
			cells[#cells + 1] = string.format("%s %.1f", shard.Name, (own.Run.Shards[shard.Id] or 0) * own.RunsAnHour)
		end
		lines[#lines + 1] = `{player.Name}: {table.concat(cells, ", ")}`
	end
	return table.concat(lines, "\n                ")
end)())
local brewCost = {}
for _, shard in DataCore.Shards.All do
	brewCost[#brewCost + 1] = `{shard.Name} {shard.Cost}`
end
print("a brew takes, of each of its two types: " .. table.concat(brewCost, ", "))

-- A Robux price beside what it gives, in Gems and in the regular player's hours (the third week's pace).
local regular = paths[2].Days
local gemsAnHour = (regular[84].Made - regular[28].Made) / 56 / HOURS_A_DAY
print(
	string.format(
		"\nRobux, and the hours of play they save a regular (%.0f Gems an hour after the first month)",
		gemsAnHour
	)
)
print(
	string.format(
		"%-26s %6s %9s %10s %12s %s",
		"",
		"Robux",
		"Gems",
		"Gems/Robux",
		"hours saved",
		"against the small pack"
	)
)
local base = ShopCore.RobuxToGems(1000) / 1000
local function sold(name: string, robux: number, gems: number)
	print(
		string.format(
			"%-26s %6d %9.0f %10.1f %12.1f x%.2f",
			name,
			robux,
			gems,
			gems / robux,
			gems / gemsAnHour,
			gems / robux / base
		)
	)
end
for _, offer in ShopCore.OFFERS do
	local gems = ShopCore.GemsWorth(offer)
	if gems > 0 then sold(ShopCore.FullTitle(offer), offer.Robux, gems) end
end
for _, count in SpinsCore.COUNTS do
	sold(`{count} spins (Gems alone)`, SpinsCore.PRICES[count], count * spinGems)
end
for _, gun in BlackMarketCore.Exclusive do
	sold(`market {gun.Name}`, BlackMarketCore.ROBUX[gun.Name].Price, gun.Price)
end
for _, player in PLAYERS do
	local gems = profiles[player.Name].Run.Gems
	local robux = doubleGems.GetTier(math.floor(gems)).Robux
	sold(`double a {player.Name}'s run`, robux, gems)
end
local doublePass = ShopCore.ByName.DoubleGems
print(
	string.format(
		"DOUBLE GEMS (%d Robux) pays a regular %.0f Gems a day: as many as the small pack's for the same Robux after %.0f days; VIP's 10%% %.0f a day.",
		doublePass.Robux,
		profiles.regular.RunGems - profiles.regular.Run.Mission * profiles.regular.RunsAnHour * HOURS_A_DAY,
		doublePass.Robux * base / profiles.regular.RunGems,
		profiles.regular.RunGems * ShopCore.VIP_GEMS
	)
)

-- What each free weapon's levels cost beside its tier's first paid one: raised to the top, it is worth about that one.
print("\nA free weapon's levels, all of them, against its tier's first paid weapon")
for tier = 1, LoadoutCore.TIERS do
	local free, paid = LoadoutCore.Starters[tier], LoadoutCore.ByTier[tier][2]
	print(string.format("T%d %-14s %6d | %-14s %6d", tier, free.Name, levelsOf(free), paid.Name, paid.Price))
end

print(
	"\nThe last levels' shards: each level's, how many in all, the hours of runs both levels take (nothing else bought)"
)
-- `levels` out of `costsOf` (level -> its costs, nil for none), `times` over: both levels' costs, summed by type.
local function shardLevels(name: string, maxLevel: number, times: number, costsOf: (level: number) -> { any }?)
	local words, sums, byShard, count = {}, {}, {}, 0
	for level = 1, maxLevel - 1 do
		local costs = costsOf(level)
		if not costs then continue end
		local parts = {}
		for _, cost in costs do
			parts[#parts + 1] = `{cost.Amount} {cost.Shard.Name}`
			local sum = byShard[cost.Shard.Id]
			if not sum then
				sum = { Shard = cost.Shard, Amount = 0 }
				byShard[cost.Shard.Id] = sum
				sums[#sums + 1] = sum
			end
			sum.Amount += cost.Amount * times
			count += cost.Amount * times
		end
		words[#words + 1] = `L{level + 1} {table.concat(parts, " + ")}`
	end
	if count == 0 then return end
	print(string.format("%-32s %-52s %5d | %s", name, table.concat(words, ", "), count, shardHours(sums)))
end
for tier = 1, LoadoutCore.TIERS do
	for _, gun in LoadoutCore.ByTier[tier] do
		local way = gun.Bundle or (if gun.IsBlackMarket then "market" else "")
		shardLevels(`T{tier} {gun.Name} ({gun.Rarity}) {way}`, LoadoutCore.MAX_LEVEL, 1, function(level)
			return LoadoutCore.UpgradeShards(gun, level)
		end)
	end
end
for _, class in AbilitiesCore.ClassesByRarity do
	local count = AbilitiesCore.UltimateSlot(class)
	shardLevels(`{class.Name}'s {count} abilities`, AbilitiesCore.MAX_LEVEL, count, function(level)
		return AbilitiesCore.UpgradeShards(class, level)
	end)
end
