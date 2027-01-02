-- Headless check of the guns: how fast each kills. Every gun must score above the cheaper guns of its tier and every
-- gun of the tiers below (the last table), so each step of a run's ladder (GunsCore.Ladder) is a step up whatever
-- the player equipped, and no paid gun may deal a boss less than its tier's free gun. Shots are resolved as
-- WeaponService resolves them (GunsCore's pellets against the bodies' aim shapes, the pierce, the splash), from a
-- player standing still who aims at the chest of the nearest body, as the aim assist does, with the shot lined up
-- through the bodies behind it as the game lines it up (GunsCore.LineUp). A shove is only a step back here: the second
-- a shoved body then takes to get back up to speed (enemiesUpdate) is not modelled, so a shoving gun holds a crowd off
-- better than this shows. A trigger pull is a crit as the game rolls it, and a pellet that pulverizes a body goes on
-- (crowd.luau). Four readings:
--   * one Basic alone at a distance: seconds to put it down (the starters' ladder);
--   * a crowd of the round's own mix walking in from the spawn ring, kept at a count: kills a second (the same);
--   * every gun by tier and price: the geometric mean of its kills a second over five crowds, so a gun that only
--     shines in one (a sniper's pierce in a thick crowd) cannot top the list on it;
--   * beside it, its damage a second into one boss, where pierce and splash count for nothing.
-- The crowd fight itself is crowd.luau's, shared with run.luau.
-- Run from the repo root:
--   lune run tools/lune/guns.luau "$PWD" [overrides.luau]
-- `overrides.luau` returns { [gun Name] = { field = value } }, to try numbers before they go into Data/Weapons.
-- TIER=2 prints that tier's rows of the last table alone: the four side by side take a third of the time.
-- The Boulder is scored with every press timed; BOULDER_PLAIN=1 scores it on the plain rhythm (a held trigger).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local Crowd = require("./crowd")(H)
local Score = require("./score")(H, Crowd)
Crowd.BoulderTimed = process.env.BOULDER_PLAIN == nil

local SEEDS = 4
local ONLY_TIER = tonumber(process.env.TIER)

local overrides = {}
if process.args[2] then overrides = luau.load(luau.compile(fs.readFile(process.args[2])))() end

local function gunOf(step)
	local gun = table.clone(DataCore.Weapons.ById[step.Gun])
	for field, value in overrides[gun.Name] or {} do
		gun[field] = value
	end
	return Score.Shape(gun)
end

-- Seconds to kill one Basic standing `distance` away in `round`, averaged.
local function timeToKill(gun, round, distance)
	local basic = DataCore.Enemies.ById[1]
	local healthScale = RoundCore.GetScales(round)
	local total, trials = 0, 300
	local critRandom = H.Random.new(round * 101 + distance)
	for trial = 1, trials do
		local body = Crowd.NewBody(basic, healthScale, 1, 0, -distance)
		local crowd = { body }
		local shots = 0
		while body.hp > 0 and shots < 200 do
			shots += 1
			local isCrit = Crowd.RollCrit(critRandom)
			body.hp -= Crowd.Resolve(gun, crowd, Crowd.ChestOf(body), trial * 977 + shots, isCrit)[body] or 0
		end
		total += (shots - 1) * gun.FireInterval
	end

	return total / trials
end

local ladder = {}
for index, step in GunsCore.STARTER_LADDER do
	ladder[index] = { Label = step.Label, Price = step.Price, Gun = gunOf(step) }
end

if not ONLY_TIER then
	print("gun        dmg  x  pellets  every   spread  range  pierce  shove   dps (all hit)")
	for _, entry in ladder do
		local gun = entry.Gun
		print(
			string.format(
				"%-9s %5.1f  x  %2d      %.2f s  %4.1f    %3d    %d       %-4s    %.0f",
				entry.Label,
				gun.Damage / gun.Pellets,
				gun.Pellets,
				gun.FireInterval,
				gun.SpreadDeg,
				gun.Range,
				gun.Pierce or 0,
				tostring(gun.Knockback or "-"),
				gun.Damage / gun.FireInterval
			)
		)
	end

	print("\nseconds to kill one Basic alone (0 = the first shot)")
	print("round  studs   " .. (function()
		local names = {}
		for _, entry in ladder do
			names[#names + 1] = string.format("%-8s", entry.Label)
		end
		return table.concat(names, " ")
	end)())
	for _, round in { 1, 4, 8 } do
		for _, distance in { 8, 20, 35, 50, 70 } do
			local cells = {}
			for _, entry in ladder do
				cells[#cells + 1] = string.format("%-8.2f", timeToKill(entry.Gun, round, distance))
			end
			print(string.format("%-6d %-7d %s", round, distance, table.concat(cells, " ")))
		end
	end

	print("\nkills a second against the round's mix (overkills a second), and the step up from the gun before")
	for _, round in { 1, 4, 8, 12 } do
		for _, alive in { 6, 20, 45 } do
			local cells = {}
			local previous = nil
			for _, entry in ladder do
				local kills, overkills = 0, 0
				for seed = 1, SEEDS do
					local k, o = Crowd.Hold(entry.Gun, round, alive, seed)
					kills += k / SEEDS
					overkills += o / SEEDS
				end
				local stepUp = if previous then string.format("x%.2f", kills / previous) else "     "
				cells[#cells + 1] = string.format("%-8s %4.2f (%4.2f) %s", entry.Label, kills, overkills, stepUp)
				previous = kills
			end
			print(string.format("round %-2d alive %-2d | %s", round, alive, table.concat(cells, " | ")))
		end
	end

	print("\neach step of the free ladder on the wave it is bought, its cards counted: kills a second, the step up")
	for tier = 2, #ladder do
		local crowd = Score.STEPS[tier]
		local before, after = Score.Kills(ladder[tier - 1].Gun, crowd), Score.Kills(ladder[tier].Gun, crowd)
		print(
			string.format(
				"wave %-2d, %2d alive | %s %.2f -> %s %.2f: x%.2f",
				crowd[1],
				crowd[2],
				ladder[tier - 1].Label,
				before,
				ladder[tier].Label,
				after,
				after / before
			)
		)
	end
end

local all = {}
for _, data in DataCore.Weapons.Every do
	if ONLY_TIER and data.Tier ~= ONLY_TIER then continue end
	all[#all + 1] = gunOf({ Gun = data.Id })
end
table.sort(all, function(a, b)
	if a.Tier ~= b.Tier then return a.Tier < b.Tier end
	return a.Price < b.Price
end)

print(
	"\nevery gun by tier, then price: score on its tier's crowds | kills a second in each | at the top level | damage a"
		.. " second into a boss | the wave its next step is bought: its kills, at the top level, the next free gun's"
)
-- The free gun's damage into a boss, by tier, and the best score so far in the tier.
local starterBoss = {}
local best, bestTier = 0, 0
for _, gun in all do
	if gun.Tier ~= bestTier then
		best, bestTier = 0, gun.Tier
		local names = {}
		for _, crowd in Score.CROWDS[gun.Tier] do
			table.insert(names, string.format("%d/%d", crowd[1], crowd[2]))
		end
		print(string.format("tier %d: waves/alive %s", gun.Tier, table.concat(names, "  ")))
	end
	local score, kills = Score.Of(gun)
	local top = Score.Grown(gun, LoadoutCore.DamageScale(LoadoutCore.MAX_LEVEL), 1)
	local topScore = Score.Of(top)
	local cells = {}
	for index, count in kills do
		cells[index] = string.format("%5.2f", count)
	end

	local boss = Score.BossDps(gun)
	if gun.Price == 0 then starterBoss[gun.Tier] = boss end
	local mark = if score <= best then "  <- not above the gun before it" else ""
	if boss < (starterBoss[gun.Tier] or 0) then
		mark ..= "  <- under its tier's free gun on a boss"
	end
	best = math.max(best, score)

	local nextStep = ""
	local crowd = Score.STEPS[gun.Tier + 1]
	if crowd then
		local own, topOwn = Score.Kills(gun, crowd), Score.Kills(top, crowd)
		local nextGun = Score.Kills(ladder[gun.Tier + 1].Gun, crowd)
		nextStep = string.format(" | %5.2f %5.2f %5.2f", own, topOwn, nextGun)
		if own >= nextGun then
			mark ..= "  <- no step up after it"
		end
	end
	print(
		string.format(
			"%d  %-16s %6d  %5.2f | %s | %5.2f | %4.0f%s%s",
			gun.Tier,
			gun.Name,
			gun.Price,
			score,
			table.concat(cells, " "),
			topScore,
			boss,
			nextStep,
			mark
		)
	)
end
