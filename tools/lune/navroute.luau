-- Headless check of the arrows' way over a built map (Client/Utils/navRoute, the real file): from places all over the
-- map to places a mission or an event stands on, the way read, then walked with its corners kept up (Follow). Every
-- stretch must be floor all along, the way no much longer than the crowd's own, and the corners must not change back
-- and forth. Prints how much a straight line would have been wrong, and what a field and a way cost. Run after changing
-- navRoute or a map:
--
--   lune run tools/lune/navroute.luau "$PWD" <map.rbxm> [out.json]      (out.json: the floor and some ways, to draw)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")

local Vector3 = roblox.Vector3
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local navRoute = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/navRoute")
local GOALS = tonumber(process.env.GOALS) or 12
local WALKS = tonumber(process.env.WALKS) or 25

local nav = floorsOf.Of(H, floorsOf.Read(process.args[2])).Nav
ArenaCore.Nav = nav
math.randomseed(tonumber(process.env.SEED) or 4)

local function pointOf(node: number): any
	local x, z = ArenaCore.NodeXZ(nav, node)
	return Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
end

-- The biggest piece of floor walked all through, where a run is played: the most that walk to one of a few nodes.
local open = {}
for try = 1, 6 do
	local hub = navRoute.New(pointOf(nav.NodeCount * try // 7))
	navRoute.Step(hub, math.huge)
	local reached = {}
	for node = 0, nav.NodeCount - 1 do
		if navRoute.Far(hub, pointOf(node)) then table.insert(reached, node) end
	end
	if #reached > #open then open = reached end
end
print(`{nav.NodeCount} nodes, {#open} of them walk together`)

-- Whether the straight line between two floors is floor all along; a corner of a wall it only grazes is let by.
local function isFloor(from: any, to: any): boolean
	local way = (to - from) * Vector3.new(1, 0, 1)
	local steps = math.ceil(way.Magnitude / 1)
	local y, off = from.Y, 0
	for step = 1, steps do
		local at = from + way * (step / steps)
		local cx, cz = ArenaCore.CellOf(nav, at.X, at.Z)
		local node = ArenaCore.StepTarget(nav, cx, cz, y)
		off = if node == ArenaCore.NO_NODE then off + 1 else 0
		if off > 1 then return false end
		if off == 0 then y = ArenaCore.NodeHeight(nav, node) end
	end
	return true
end

local ways, lengths, own = 0, 0, 0
local lost = 0
local blockedStraight, badLegs, flips, noWay, most, relaid = 0, 0, 0, 0, 0, 0
local floodSeconds, laySeconds, followSeconds, follows = 0, 0, 0, 0
local drawn = {}
for _ = 1, GOALS do
	local goal = pointOf(open[math.random(1, #open)])
	local route = navRoute.New(goal)
	local from = os.clock()
	navRoute.Step(route, math.huge)
	floodSeconds += os.clock() - from
	for _ = 1, WALKS do
		local at = pointOf(open[math.random(1, #open)])
		local far = navRoute.Far(route, at)
		if not far then
			noWay += 1
			continue
		end
		ways += 1
		if not isFloor(at, goal) then
			blockedStraight += 1
		end
		local corners = {}
		from = os.clock()
		navRoute.Follow(route, at, corners)
		laySeconds += os.clock() - from
		most = math.max(most, #corners)
		local last, length = at, 0
		local all = table.clone(corners)
		table.insert(all, goal)
		for _, corner in all do
			if not isFloor(last, corner) then
				badLegs += 1
				if badLegs <= 6 then print("  off the floor", last, corner) end
			end
			length += ((corner - last) * Vector3.new(1, 0, 1)).Magnitude
			last = corner
		end
		lengths += length
		own += far
		if #drawn < 40 then
			local row = { { at.X, at.Z } }
			for _, corner in all do
				table.insert(row, { corner.X, corner.Z })
			end
			table.insert(drawn, row)
		end
		-- Walked: straight at the next corner, a tenth of a second at a time.
		local spot = at
		for _ = 1, 400 do
			local aim = corners[1] or goal
			local way = (aim - spot) * Vector3.new(1, 0, 1)
			if way.Magnitude < 2 and #corners == 0 then break end
			local moved = spot + (if way.Magnitude > 1.6 then way.Unit * 1.6 else way)
			local node = ArenaCore.NodeAt(nav, moved.X, spot.Y + 2.5, moved.Z, 0)
			if node ~= ArenaCore.NO_NODE then moved = Vector3.new(moved.X, ArenaCore.NodeHeight(nav, node), moved.Z) end
			spot = moved
			local had, first = #corners, corners[1]
			from = os.clock()
			local isChanged = navRoute.Follow(route, spot, corners)
			followSeconds += os.clock() - from
			follows += 1
			if isChanged and #corners >= had and had > 0 then
				relaid += 1
			end
			if isChanged and #corners > had and first then
				flips += 1
			end
		end
		if ((spot - goal) * Vector3.new(1, 0, 1)).Magnitude > 4 then
			lost += 1
			if lost <= 4 then print("  never arrived", at, goal, "stopped at", spot, "toward", corners[1]) end
		end
	end
end

print(`{ways} ways ({noWay} with no walk): a straight line leaves the floor on {blockedStraight}`)
print(`length against the crowd's own cost {string.format("%.2f", lengths / own)}, at most {most} corners`)
print(`stretches off the floor: {badLegs}, never arrived: {lost}; read again on the way: {relaid}, longer: {flips}`)
print(
	string.format(
		"a field %.1f ms, a way %.2f ms, kept up %.3f ms (lune, no native code)",
		floodSeconds / GOALS * 1000,
		laySeconds / math.max(ways, 1) * 1000,
		followSeconds / math.max(follows, 1) * 1000
	)
)
if process.args[3] then
	local cells = {}
	for node = 0, nav.NodeCount - 1 do
		local at = pointOf(node)
		table.insert(cells, { at.X, at.Z, math.round(at.Y * 10) / 10 })
	end
	fs.writeFile(process.args[3], serde.encode("json", { Cells = cells, Ways = drawn }))
end
if badLegs + lost > 0 then process.exit(1) end
