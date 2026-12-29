-- Headless check of GOOBER's loaners (LoanerCore, LoanerService; PlanLoaner.md). Three parts, each on its own or all through
-- tools/lune/loaners.sh, side by side (its floor is loaners_floor.luau's):
--   rows    what each weapon is worth, as LoanerCore.ROWS holds it: fails when a row is not what is measured now. WRITE=1
--           writes the rows to copy in instead. How hard a gun hits is the damage it needs (as a share of its own) for
--           KILLS a second into a few and into many of wave WORTH_WAVE's monsters, and its damage a second into a boss for a
--           tough one; a loan's with its passives on, for LIFT times those.
--   pairs   every weapon lent in place of every gun, at its first level, its top one and three times that (run weapon levels),
--           over the crowds below: a loan must kill twice as fast as the gun it replaces, or most of what comes as it comes (a
--           gun that already kills everything is beaten by nothing). Prints the worst.
--   game    the real LoanerService over the real RoundService, EventsService and WeaponService: who gets what and when, the
--           holds, the charge, a fall, a leaver, a step bought meanwhile (loaners_game.luau).
-- The fights are crowd.luau's, one player standing still, so a melee weapon waits for the crowd to walk in: worse than a
-- player who goes to meet it.
--   lune run tools/lune/loaners.luau "$PWD" <rows|pairs|game> [part] [of how many]
-- WEAPON="Spatula" measures one weapon alone (rows and pairs), after changing it.
local process = require("@lune/process")
local ROOT, MODE = process.args[1], process.args[2] or "game"
local PART, PARTS = tonumber(process.args[3]) or 1, tonumber(process.args[4]) or 1
if MODE == "game" then
	require("./loaners_game")(ROOT)
	return
end

local H = require("./harness")(ROOT)
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local PassivesCore = H.require("ReplicatedStorage/GlobalShared/Core/PassivesCore")
local LoanerCore = H.require("ReplicatedStorage/Shared/Core/LoanerCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local Crowd = require("./crowd")(H)
local Score = require("./score")(H, Crowd)

-- The kills a second a gun is measured at, into few and many, and how many times that a loan is.
local WORTH_WAVE, FEW, MANY = 28, 10, 60
local KILLS_FEW, KILLS_MANY = 0.5, 1
-- Over the 3 it is meant to be: a loan stands beside guns that do better in some crowds than in these, in a big one above all.
local LIFT, LIFT_MANY, LIFT_TOUGH = 3.4, 4.2, 2.6
-- How far a row may be from what is measured.
local SLACK = 0.03

-- A few and many of a wave a run is on as a loan comes, and later ones.
local CROWDS = {
	{ 3, 10 },
	{ 8, 10 },
	{ 8, 26 },
	{ 13, 10 },
	{ 13, 50 },
	{ 18, 10 },
	{ 18, 60 },
	{ 28, 10 },
	{ 28, 60 },
	{ 43, 10 },
	{ 43, 60 },
}
-- A gun's first level, its top one and thrice as much, which only a run past its ladder's top has.
local SCALES = { 1, LoadoutCore.DamageScale(LoadoutCore.MAX_LEVEL), 3 * LoadoutCore.DamageScale(LoadoutCore.MAX_LEVEL) }
local LATE_WAVE = 28
-- A loan passes killing this many times as fast as the gun it replaces, or this share of the monsters as they come.
local LEAST, OF_ARRIVALS = 2, 0.8

local guns = {}
for tier = 1, LoadoutCore.TIERS do
	for _, gun in LoadoutCore.ByTier[tier] do
		table.insert(guns, gun)
	end
end

-- `gun` as a loan hands it over, at its own damage.
local function lentOf(gun)
	local added = LoanerCore.PassivesOf(gun)
	local shaped = PassivesCore.Shape(gun, function(name)
		return added[name] or 0
	end, nil, 1)
	return Score.Grown(shaped, 1, 1 + (added.FireRate or 0))
end

local function killsOf(gun, scale: number, crowd, seeds: number): number
	local held = Score.Grown(Score.WithCards(gun, crowd[1]), scale, 1)
	local kills = 0
	for seed = 1, seeds do
		kills += Crowd.Hold(held, crowd[1], crowd[2], seed) / seeds
	end
	return kills
end

-- ============================== rows ==============================

-- One over the damage (a share of its own) with which `gun` kills `target` a second in `crowd`.
local function worthOf(gun, crowd, target: number): number
	local scale, low, high = 1, nil, nil
	for _ = 1, 16 do
		local kills = killsOf(gun, scale, crowd, 3)
		if kills < target then
			low = { scale, kills }
			scale *= 2
		else
			high = { scale, kills }
			scale /= 2
		end
		if low and high then break end
	end
	assert(low and high, `{gun.Name} never kills {target} a second`)
	for _ = 1, 2 do
		local middle = math.sqrt(low[1] * high[1])
		local kills = killsOf(gun, middle, crowd, 3)
		if kills < target then
			low = { middle, kills }
		else
			high = { middle, kills }
		end
	end
	local from = math.max(low[2], 0.01)
	local along = math.clamp(math.log(target / from) / math.log(high[2] / from), 0, 1)
	return 1 / (low[1] * (high[1] / low[1]) ^ along)
end

local function rowsPart()
	local few, many = { WORTH_WAVE, FEW }, { WORTH_WAVE, MANY }
	local bad = 0
	for index, gun in guns do
		if process.env.WEAPON then
			if gun.Name ~= process.env.WEAPON then continue end
		elseif index % PARTS ~= PART % PARTS then
			continue
		end
		local held = LoanerCore.ROWS[gun.Name]
		assert(held, `{gun.Name} has no row in LoanerCore.ROWS`)
		local plain, lent = Score.Shape(gun), lentOf(gun)
		local now = {
			Own = { worthOf(plain, few, KILLS_FEW), worthOf(plain, many, KILLS_MANY), Score.BossDps(plain) },
			Lent = if held.Lent
				then {
					worthOf(lent, few, KILLS_FEW * LIFT),
					worthOf(lent, many, KILLS_MANY * LIFT_MANY),
					Score.BossDps(lent) / LIFT_TOUGH,
				}
				else nil,
		}
		if process.env.WRITE == "1" then
			local passives = {}
			for _, name in LoanerCore.BOOSTED do
				if held.Passives[name] then table.insert(passives, `{name} = {held.Passives[name]}`) end
			end
			local function words(list)
				return string.format("{ %.3f, %.3f, %.0f }", list[1], list[2], list[3])
			end
			local key = if string.match(gun.Name, "^%a+$") then gun.Name else `["{gun.Name}"]`
			local last = if now.Lent then `, {words(now.Lent)}, \{ {table.concat(passives, ", ")} }` else ""
			print(`\t{key} = row({words(now.Own)}{last}),`)
			continue
		end
		for side, list in now do
			for place, name in { "Few", "Many", "Tough" } do
				local copied = held[side][name]
				-- Written to a thousandth, or to a whole for the tough one's.
				local rounding = if name == "Tough" then 0.5 else 0.0005
				if math.abs(copied - list[place]) <= list[place] * SLACK + rounding then continue end
				bad += 1
				print(
					string.format("OLD ROW: %s %s.%s is %.3f now, not %.3f", gun.Name, side, name, list[place], copied)
				)
			end
		end
	end
	if process.env.WRITE == "1" then return end
	print(if bad == 0 then `rows {PART} of {PARTS}: as measured` else `rows {PART} of {PARTS}: {bad} OLD`)
	if bad > 0 then process.exit(1) end
end

-- ============================== pairs ==============================

-- How many of `crowd` come within reach a second, killed at once each time.
local function arrivals(crowd): number
	local pool = {}
	local weight = RoundCore.GetPool(crowd[1], "Baseplate", DataCore.Enemies.All, pool)
	local _, _, speedScale = RoundCore.GetScales(crowd[1])
	local random = H.Random.new(5)
	local seconds, draws = 0, 2000
	for _ = 1, draws do
		-- From the middle of the spawn ring to where a melee weapon has it.
		local enemyData = RoundCore.Draw(pool, weight, random:NextNumber())
		seconds += (72.5 - 15) / (enemyData.BaseMovementSpeed * speedScale) / draws
	end
	return crowd[2] / seconds
end

local STEPS = 11
local function pairsPart()
	local worst, bad, count = {}, 0, 0
	local times3 = {}
	for index, crowd in CROWDS do
		if index % PARTS ~= PART % PARTS then continue end
		local come = arrivals(crowd)
		local own = {}
		for _, gun in guns do
			own[gun.Name] = {}
			for each, scale in SCALES do
				if each == 3 and crowd[1] < LATE_WAVE then continue end
				own[gun.Name][each] = killsOf(Score.Shape(gun), scale, crowd, 2)
			end
		end
		for _, gun in guns do
			if not LoanerCore.IsLent(gun) then continue end
			if process.env.WEAPON and gun.Name ~= process.env.WEAPON then continue end
			local lent, curve = lentOf(gun), {}
			-- Its kills at 1, 2, 4... times its damage, read between: each pair asks for a damage of its own.
			local function killsAt(damage: number): number
				local at = math.min(math.log(damage, 2), STEPS - 1.001)
				local below = math.floor(at)
				for step = below, below + 1 do
					curve[step] = curve[step] or killsOf(lent, 2 ^ step, crowd, 2)
				end
				return curve[below] + (curve[below + 1] - curve[below]) * (at - below)
			end
			for _, theirs in guns do
				if theirs == gun then continue end
				for each, kills in own[theirs.Name] do
					local damage = LoanerCore.DamageOf(gun, theirs, SCALES[each])
					local lentKills = killsAt(damage)
					local times = lentKills / math.max(kills, 1e-6)
					count += 1
					-- Where the gun is far from killing all that comes and the loan is made stronger than it is by itself:
					-- how many times as fast it is meant to be.
					if kills * 4 < come and damage > 1 then table.insert(times3, times) end
					local share = math.max(times / LEAST, lentKills / (come * OF_ARRIVALS))
					if share < 1 then
						bad += 1
					end
					table.insert(worst, {
						Share = share,
						Words = string.format(
							"x%.2f  %s in place of %s at x%.1f, wave %d, %d alive: %.1f a second for %.1f of %.1f that come (damage x%.1f)",
							times,
							gun.Name,
							theirs.Name,
							SCALES[each],
							crowd[1],
							crowd[2],
							lentKills,
							kills,
							come,
							damage
						),
					})
				end
			end
		end
	end
	table.sort(worst, function(a, b)
		return a.Share < b.Share
	end)
	for index = 1, math.min(if bad > 0 then 25 else 3, #worst) do
		print(`  {if worst[index].Share < 1 then "FAILED: " else ""}{worst[index].Words}`)
	end
	table.sort(times3)
	print(
		string.format(
			"pairs %d of %d: %d pairs, %d too weak; made stronger, with room to be: x%.1f at the least, x%.1f in the middle, x%.1f for one in ten",
			PART,
			PARTS,
			count,
			bad,
			times3[1] or 0,
			times3[math.ceil(#times3 / 2)] or 0,
			times3[math.ceil(#times3 * 0.9)] or 0
		)
	)
	if bad > 0 then process.exit(1) end
end

if MODE == "rows" then
	rowsPart()
elseif MODE == "pairs" then
	pairsPart()
else
	error(`no part {MODE}: rows, pairs or game`)
end
