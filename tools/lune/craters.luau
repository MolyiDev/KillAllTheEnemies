-- What a fight's craters cost the pool they are made from (brokenFloor, motorParts), the real modules with the engine's
-- parts stood in for: how many slabs each blow builds and destroys in its own frame, which is all a crater costs (0.1 ms
-- from slabs already there, 5.8 with 52 of each on a PC, 2026-12-26), and how far off the size asked for its slabs are.
-- Run after changing either, or a pool's limits.
--   lune run tools/lune/craters.luau "$PWD" [another brokenFloor.luau]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)
local Vector3 = roblox.Vector3

local UTILS = "StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/"
local problems = 0
local function check(isRight: any, what: string)
	print(if isRight then "  ok  " else "  FAIL", what)
	if not isRight then
		problems += 1
	end
end

local now = 0
H.Os = {
	clock = function()
		return now
	end,
}
local built, destroyed = 0, 0

-- A pool's parts, as motorParts keeps them, with nothing behind them.
local parts = {}
function parts.NewPool(name: string, limit: number)
	return { Name = name, Free = {}, Count = 0, Limit = limit }
end
local function make(pool: any, template: any): any
	built += 1
	pool.Count += 1
	return { Part = {}, Joint = {}, Size = template.Size, Template = template }
end
function parts.Take(pool: any, template: any): any
	local free = pool.Free[template]
	if free and free[1] then return table.remove(free) end
	if pool.Count >= pool.Limit then
		local isMade = false
		for _, list in pool.Free do
			if not list[1] then continue end
			table.remove(list)
			destroyed += 1
			pool.Count -= 1
			isMade = true
			break
		end
		if not isMade then return nil end
	end
	return make(pool, template)
end
function parts.Warm(pool: any, template: any, target: number, most: number): boolean
	for _ = 1, math.min(most, math.min(target, pool.Limit) - pool.Count) do
		pool.Free[template] = pool.Free[template] or {}
		table.insert(pool.Free[template], make(pool, template))
	end
	return pool.Count >= math.min(target, pool.Limit)
end
function parts.Release(pool: any, mover: any)
	pool.Free[mover.Template] = pool.Free[mover.Template] or {}
	table.insert(pool.Free[mover.Template], mover)
end
H.Stub(UTILS .. "motorParts", parts)
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function() end)
if process.args[2] then H.Replace(UTILS .. "brokenFloor", process.args[2]) end
local brokenFloor = H.require(UTILS .. "brokenFloor")

-- The kits' chunks: six widths, four shapes of each (Effects.TRexFx.Rubble, narrowest first).
local templates = {}
for _, width in { 2, 3, 4, 5, 6.5, 8 } do
	for _, shape in { { 0.55, 0.65 }, { 0.6, 1 }, { 0.95, 0.6 }, { 1, 0.95 } } do
		local template: any = { Size = Vector3.new(width, width * shape[1], width * shape[2]) }
		template.Material, template.TopSurface, template.BottomSurface = "Plastic", "Studs", "Inlet"
		table.insert(templates, template)
	end
end

-- The T-Rex's own blows (radius, seconds it stands, seconds till the next), his moves one after another.
local FIGHT = {
	{ Name = "steps", { 4.5, 1.2, 0.5 }, { 4.5, 1.2, 0.5 }, { 4.5, 1.2, 0.5 }, { 4.5, 1.2, 2 } },
	{ Name = "dive", { 3, 1.2, 0.3 }, { 5, 1.2, 0.3 }, { 7, 1.2, 0.2 }, { 10, 1.2, 0.2 }, { 15, 3, 3 } },
	{ Name = "quake", { 6, 2.2, 0.7 }, { 8, 2.2, 1.1 }, { 10, 2.2, 3 } },
	{ Name = "stomp", { 14, 2.2, 4 } },
	{
		Name = "barrage",
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 0.09 },
		{ 3.4, 1.2, 3 },
	},
}

-- `rounds` of the fight from a pool of `limit`, `warmed` of it built ahead. The most built and the most destroyed by one blow.
local function fight(limit: number, warmed: number, rounds: number): (number, number, number, number)
	local pool = brokenFloor.NewPool("Check", limit, nil, { Floor = 0, Parent = nil })
	while not brokenFloor.Warm(pool, templates, warmed, 2) do
	end
	local mostBuilt, mostDestroyed, whole, slabs = 0, 0, 0, 0
	for _ = 1, rounds do
		for _, move in FIGHT do
			for _, blow in ipairs(move :: any) do
				local b, d, s = built, destroyed, #pool.Slabs
				brokenFloor.Crater(pool, templates, Vector3.new(0, 0, 0), nil :: any, blow[1], blow[2])
				mostBuilt, mostDestroyed = math.max(mostBuilt, built - b), math.max(mostDestroyed, destroyed - d)
				whole += built - b
				slabs += #pool.Slabs - s
				local untilAt = now + blow[3]
				while now < untilAt do
					now += 1 / 30
					brokenFloor.Step(pool, 1)
				end
			end
		end
	end
	return mostBuilt, mostDestroyed, whole, slabs
end

for _, case in { { "T-Rex", 320, 320 }, { "Spider Queen", 200, 200 } } do
	local most, gone, whole, slabs = fight(case[2] :: number, case[3] :: number, 6)
	print(
		string.format(
			"%s: %d slabs stood, %d built as they were wanted, %d the most by one blow, %d destroyed",
			case[1] :: string,
			slabs,
			whole,
			most,
			gone
		)
	)
	check(gone <= 4, "none destroys more than 4 to make room")
	check(most <= 12, "none builds more than 12")
end
print(`{problems} problems`)
if problems > 0 then process.exit(1) end
