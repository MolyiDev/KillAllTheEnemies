-- What opens a mission (MissionsCore, PlanMissions.md "The ladder"): the one before it finished (its goal and its boss), then its level or its
-- Robux, for everybody; one out of the game skipped; what is for sale and what is not. The missions still off and the
-- products not made yet are taken as if they were, on copies. Run after changing a mission's level, what opens one or
-- what it costs:
--   lune run tools/lune/story.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local GLOBAL = "ReplicatedStorage/GlobalShared/Core/"
local products = table.clone(H.require("ReplicatedStorage/Types/Enums/EProducts"))
products.MissionDrill, products.MissionBravo, products.MissionTRex = 900001, 900002, 900003
H.Stub("ReplicatedStorage/Types/Enums/EProducts", products)
local real = H.require(GLOBAL .. "DataCore").Missions
local missions = { Every = {}, ById = {}, All = {} }
local byName = {}
for _, mission in real.Every do
	local copy = table.clone(mission)
	copy.Enabled = true
	missions.Every[copy.Id], missions.ById[copy.Id], byName[copy.Name] = copy, copy, copy
end
H.Stub(GLOBAL .. "DataCore", setmetatable({ Missions = missions }, { __index = H.require(GLOBAL .. "DataCore") }))
local MapsCore = H.require(GLOBAL .. "MapsCore")
local SwitchesCore = H.require(GLOBAL .. "SwitchesCore")
local MissionsCore = H.require(GLOBAL .. "MissionsCore")

local checks, failed = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

local function profile(level: number)
	return { Level = level, Missions = nil :: any, DifficultyBest = nil :: any }
end
local function kill(of: any, name: string, difficulty: string?)
	of.DifficultyBest = of.DifficultyBest or {}
	of.DifficultyBest[MapsCore.DifficultyKey(name, difficulty or "Normal")] = MapsCore.BossBest(1)
end
local function finish(of: any, name: string)
	MissionsCore.Mark(of, name, "IsDone")
	kill(of, name)
end
local function lockOf(name: string, of: any): string?
	return MissionsCore.LockOf(byName[name], MissionsCore.StandingOf(of))
end
local function priceOf(name: string, of: any): number?
	local robux = MissionsCore.PriceFor(byName[name], MissionsCore.StandingOf(of))
	return if robux then robux.Price else nil
end
local function first(of: any): string
	return MissionsCore.FirstFor(MissionsCore.StandingOf(of)).Name
end

local order = {}
for index, mission in MissionsCore.STORY do
	order[index] = mission.Name
end
check(table.concat(order, " ") == "Crystals Drill Bravo TRex", `the story's order: {table.concat(order, " ")}`)

-- A new player: the first is open, nothing is for sale until it is finished.
local new = profile(1)
check(lockOf("Crystals", new) == nil and first(new) == "Crystals", "the first is open from the start")
for _, name in { "Drill", "Bravo", "TRex" } do
	check(lockOf(name, new) == "Story" and priceOf(name, new) == nil, `{name} asks for the story, with no price`)
end
check(MissionsCore.FirstFor().Name == "Crystals", "nobody's standing gives the first")

-- The payer: every step asks for the one before it finished, however much they pay.
local spent = 0
for index = 2, #order do
	local before, name = order[index - 1], order[index]
	MissionsCore.Mark(new, before, "IsDone")
	check(lockOf(name, new) == "Story" and priceOf(name, new) == nil, `{name} waits for {before}'s boss, unsold`)
	check(MissionsCore.LeftOf(byName[before], MissionsCore.StandingOf(new)) == "Boss", `{before} has its boss left`)
	check(MissionsCore.BossOf(byName[before]) ~= nil, `{before} has a boss to name`)
	kill(new, before)
	check(lockOf(name, new) == "Level", `{name} asks for its level once {before} is finished`)
	check(priceOf(name, new) == MissionsCore.ROBUX[name].Price, `{name} is for sale once {before} is finished`)
	if order[index + 1] then check(priceOf(order[index + 1], new) == nil, `{order[index + 1]} is not for sale yet`) end
	spent += priceOf(name, new) or 0
	MissionsCore.Mark(new, name, "IsBought")
	check(lockOf(name, new) == nil and first(new) == name, `{name} is open once bought, and shown first`)
	check(priceOf(name, new) == nil, `{name} is not sold twice`)
end
check(spent == 197, `the whole story costs {spent} Robux`)

-- The level alone opens nothing past the first; level and story do, with nothing paid.
local free = profile(99)
check(first(free) == "Crystals" and lockOf("TRex", free) == "Story", "a level alone skips no chapter")
for index = 2, #order do
	finish(free, order[index - 1])
	check(lockOf(order[index], free) == nil, `{order[index]} opens by level and story`)
	check(priceOf(order[index], free) == nil, `{order[index]} is not sold to who has its level`)
end

-- A guest who finished a later one: it counts for what comes after it, never for what they skipped.
local guest = profile(99)
finish(guest, "Bravo")
check(lockOf("TRex", guest) == nil, "a guest's Bravo opens the T-Rex")
check(lockOf("Bravo", guest) == "Story" and lockOf("Drill", guest) == "Story", "and nothing they skipped")

-- The boss in one run and the goal in another, on whatever difficulty, is finished; the boss alone is not.
local two = profile(99)
kill(two, "Crystals", "Hell")
check(MissionsCore.LeftOf(byName.Crystals, MissionsCore.StandingOf(two)) == "Goal", "a boss alone leaves the goal")
MissionsCore.Mark(two, "Crystals", "IsDone")
check(lockOf("Drill", two) == nil, "a goal and a boss of two runs finish it")

-- One out of the game: the next asks for the nearest left before it, and it shuts itself.
byName.Drill.Enabled = false
local skipped = profile(99)
finish(skipped, "Crystals")
check(lockOf("Drill", skipped) == "Soon" and lockOf("Bravo", skipped) == nil, "one switched off is skipped over")
byName.Drill.Enabled = true

-- One switched off live: shut, unsold, skipped by the story, and what was finished past it still counts.
local closed = profile(1)
finish(closed, "Crystals")
MissionsCore.Mark(closed, "Drill", "IsBought")
finish(closed, "Drill")
SwitchesCore.Set({ Missions = { Bravo = true } })
check(lockOf("Bravo", closed) == "Soon" and priceOf("Bravo", closed) == nil, "a mission off live is shut and unsold")
check(lockOf("TRex", closed) == "Level" and priceOf("TRex", closed) == 99, "the next asks for the one before it")
check(first(closed) == "Drill", "the furthest one left open is shown first")
SwitchesCore.Set({})
check(lockOf("Bravo", closed) == "Level" and lockOf("TRex", closed) == "Story", "and back on it is asked for again")

-- A product off live, or not made yet, is for sale to nobody.
local buyer = profile(1)
finish(buyer, "Crystals")
SwitchesCore.Set({ Products = { MissionDrill = true } })
SwitchesCore.Settle()
check(priceOf("Drill", buyer) == nil, "a product switched off is not for sale")
SwitchesCore.Set({})
SwitchesCore.Settle()
check(priceOf("Drill", buyer) == 49, "and back on is")

print(`{checks} checks, {failed} failed`)
if failed > 0 then process.exit(1) end
