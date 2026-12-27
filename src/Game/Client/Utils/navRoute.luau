--!native
--!optimize 2
-- The walk from this client's player to one place of the arena that stays put, for the arrows on the floor to it
-- (goalGuide): round the rock and up the stairs, where a straight line went through both. Each place keeps its own cost
-- field, flooded once over the client's nav grid (ArenaCore.Nav, baked with no reversed links: each step is asked of
-- the node it comes from) a slice of a frame at a time, and the way is read down it from wherever the player is, then
-- pulled straight into a few corners. What stands on that floor without the grid knowing (the trader's stall) is told
-- here (Block), and gone round. With no grid, or from where no walk leads there, there are no corners: the way is
-- the straight line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)

local readu8 = buffer.readu8
local readu32 = buffer.readu32
local readi32 = buffer.readi32
local readf32 = buffer.readf32
local writeu32 = buffer.writeu32

local navRoute = {}

local INF = 0xFFFFFFFF
local NO_NODE = ArenaCore.NO_NODE
local DX, DZ = ArenaCore.DX, ArenaCore.DZ
local STRAIGHT, DIAGONAL = ArenaCore.COST_ORTHOGONAL, ArenaCore.COST_DIAGONAL
-- A step off a node with a wall or a drop beside it costs this much more, so the way keeps to the middle of a passage.
local WALL = 6
-- One bucket for each cost a step can have (Dial's algorithm).
local BUCKETS = DIAGONAL + WALL + 1
-- How many costs a flood goes between looks at the clock.
local COSTS_A_LOOK = 4
-- A stretch is walked in steps of STRIDE studs, and either SIDE of it too: an arrow is wide.
local STRIDE = 1
local SIDE = 1.5
-- The furthest a way is read, in nodes, and how many nodes on each corner is first looked for.
local MOST_NODES = 600
local LOOK_ON = 4
-- A corner this near is walked past though the stretch after it is a narrow one, and this near, stood on.
local AT_CORNER = 2.5
local ON_CORNER = 0.8
-- A player's feet are found on the grid this far over them.
local FEET_OVER = 1

export type TRoute = {
	To: Vector3,
	-- Each node's cost to walk there (INF: none), whole once IsReady.
	Dist: buffer,
	IsReady: boolean,
	-- Which floors were blocked as it was flooded (blockedAs).
	BlockedAs: number,
	Nav: ArenaCore.TNavGrid?,
	Cost: number,
	Pending: number,
	Lists: { { number } },
	Counts: { number },
}

local reusableWay: { number } = {}
-- What stands on the floor by its owner's key: boxes, each its frame on the floor and its half size there; the nodes
-- under them (nil: none), marked for the grid they were marked on, and a number that is another each time they change.
export type TBox = { Frame: CFrame, HalfX: number, HalfZ: number }
local boxes: { [string]: { TBox } } = {}
local blocked: buffer? = nil
local blockedNav: ArenaCore.TNavGrid? = nil
local blockedAs = 0
-- A box takes in this much floor round it, and only floor this near its height.
local BOX_AIR = 1.5
local BOX_RISE = 3

-- The nodes under the boxes, on `nav`.
local function markBlocked(nav: ArenaCore.TNavGrid)
	blockedNav, blocked = nav, nil
	if next(boxes) == nil then return end
	local marks = buffer.create(nav.NodeCount)
	for _, list in boxes do
		for _, box in list do
			local at = box.Frame.Position
			local halfX, halfZ = box.HalfX + BOX_AIR, box.HalfZ + BOX_AIR
			local reach = math.sqrt(halfX * halfX + halfZ * halfZ)
			local fromX, fromZ = ArenaCore.CellOf(nav, at.X - reach, at.Z - reach)
			local toX, toZ = ArenaCore.CellOf(nav, at.X + reach, at.Z + reach)
			for cz = math.max(fromZ, 0), math.min(toZ, nav.Depth - 1) do
				for cx = math.max(fromX, 0), math.min(toX, nav.Width - 1) do
					local cell = cz * nav.Width + cx
					local first = readu32(nav.CellFirstNode, cell * 4)
					for node = first, first + readu8(nav.CellLayerCount, cell) - 1 do
						local y = readf32(nav.NodeHeight, node * 4)
						if math.abs(y - at.Y) > BOX_RISE then continue end
						local x, z = ArenaCore.NodeXZ(nav, node)
						local off = box.Frame:PointToObjectSpace(Vector3.new(x, at.Y, z))
						if math.abs(off.X) <= halfX and math.abs(off.Z) <= halfZ then buffer.writeu8(marks, node, 1) end
					end
				end
			end
		end
	end
	blocked = marks
end

-- `list` stands on the floor from now on (nil: no more), by its owner's `key`: every way is worked out again round it.
function navRoute.Block(key: string, list: { TBox }?)
	if not list and not boxes[key] then return end
	boxes[key] = list :: any
	blockedNav = nil
	blockedAs += 1
end

-- The node a body with its feet at `at` stands on, or the nearest beside it.
local function nodeOf(nav: ArenaCore.TNavGrid, at: Vector3): number
	local node = ArenaCore.NodeAt(nav, at.X, at.Y + FEET_OVER, at.Z, 0)
	if node ~= NO_NODE and at.Y - readf32(nav.NodeHeight, node * 4) <= ArenaCore.MAX_DROP then return node end
	return ArenaCore.NodeBeside(nav, at.X, at.Y, at.Z)
end

local function pointOf(nav: ArenaCore.TNavGrid, node: number): Vector3
	local x, z = ArenaCore.NodeXZ(nav, node)
	return Vector3.new(x, readf32(nav.NodeHeight, node * 4), z)
end

-- A way to `to` (a place on the floor), its field still to be flooded (Step).
function navRoute.New(to: Vector3): TRoute
	return {
		To = to,
		Dist = buffer.create(0),
		IsReady = false,
		BlockedAs = -1,
		Nav = nil,
		Cost = 0,
		Pending = 0,
		Lists = {},
		Counts = {},
	}
end

local function begin(route: TRoute, nav: ArenaCore.TNavGrid)
	route.Nav = nav
	route.Dist = buffer.create(nav.NodeCount * 4)
	buffer.fill(route.Dist, 0, 0xFF, nav.NodeCount * 4)
	route.Lists = table.create(BUCKETS)
	route.Counts = table.create(BUCKETS, 0)
	for i = 1, BUCKETS do
		route.Lists[i] = {}
	end
	route.Cost, route.Pending = 0, 0
	local goal = nodeOf(nav, route.To)
	if goal == NO_NODE then return end
	writeu32(route.Dist, goal * 4, 0)
	route.Lists[1][1] = goal
	route.Counts[1], route.Pending = 1, 1
end

-- Floods `route` on until it is whole or the clock is past `untilAt`. Returns whether it is whole. A grid baked anew
-- floods it over.
function navRoute.Step(route: TRoute, untilAt: number): boolean
	local nav = ArenaCore.Nav
	if not nav then return false end
	if blockedNav ~= nav then markBlocked(nav) end
	if route.Nav ~= nav or route.BlockedAs ~= blockedAs then
		route.IsReady = false
		route.BlockedAs = blockedAs
		begin(route, nav)
	end
	if route.IsReady then return true end

	local dist, lists, counts = route.Dist, route.Lists, route.Counts
	local links, height = nav.NodeLinks, nav.CellLayerCount
	local first, cellOf = nav.CellFirstNode, nav.NodeCell
	local width, depth = nav.Width, nav.Depth
	local marks = blocked
	local cost, pending = route.Cost, route.Pending
	while pending > 0 do
		if cost % COSTS_A_LOOK == 0 and os.clock() >= untilAt then
			route.Cost, route.Pending = cost, pending
			return false
		end
		local slot = cost % BUCKETS + 1
		local list = lists[slot]
		for index = 1, counts[slot] do
			local node = list[index]
			pending -= 1
			if readu32(dist, node * 4) ~= cost then continue end
			local cell = readu32(cellOf, node * 4)
			local cx, cz = cell % width, cell // width
			-- Under a box a way only leads out of it, so who stands against a stand still has one and nobody's goes
			-- through.
			local isUnder = marks ~= nil and cost > 0 and readu8(marks, node) ~= 0
			local onto = cost
			for d = 1, 4 do
				if readi32(links, node * 32 + (d - 1) * 4) ~= NO_NODE then continue end
				onto += WALL
				break
			end
			for d = 1, 8 do
				local fromX, fromZ = cx - DX[d], cz - DZ[d]
				if fromX < 0 or fromX >= width or fromZ < 0 or fromZ >= depth then continue end
				local fromCell = fromZ * width + fromX
				local start = readu32(first, fromCell * 4)
				local total = onto + (if d <= 4 then STRAIGHT else DIAGONAL)
				for from = start, start + readu8(height, fromCell) - 1 do
					if readi32(links, from * 32 + (d - 1) * 4) ~= node then continue end
					if readu32(dist, from * 4) <= total then continue end
					if isUnder and marks and readu8(marks, from) == 0 then continue end
					writeu32(dist, from * 4, total)
					local target = total % BUCKETS + 1
					counts[target] += 1
					lists[target][counts[target]] = from
					pending += 1
				end
			end
		end
		counts[slot] = 0
		cost += 1
	end
	route.Cost, route.Pending = cost, 0
	route.IsReady = true
	-- Its lists are done with: the field is what is kept.
	route.Lists, route.Counts = {}, {}
	return true
end

-- Whether `route` is whole for the floor as it is now: else Step has it to work out.
function navRoute.IsFresh(route: TRoute): boolean
	return route.IsReady and route.BlockedAs == blockedAs and route.Nav == ArenaCore.Nav
end

-- How far it is to walk there from `from`, about, in studs (nil: not known yet, or no walk leads there).
function navRoute.Far(route: TRoute, from: Vector3): number?
	local nav = route.Nav
	if not route.IsReady or not nav or nav ~= ArenaCore.Nav then return nil end
	local node = nodeOf(nav, from)
	if node == NO_NODE then return nil end
	local cost = readu32(route.Dist, node * 4)
	return if cost == INF then nil else cost / STRAIGHT * nav.CellSize
end

-- Whether a body walks straight from floor to floor along (`x`, `z`) + `way` * `length`, from a floor at `y`; and the
-- height it ends at.
local function isOpen(
	nav: ArenaCore.TNavGrid,
	x: number,
	y: number,
	z: number,
	wayX: number,
	wayZ: number,
	length: number
): (boolean, number)
	local cx, cz = ArenaCore.CellOf(nav, x, z)
	for along = STRIDE, math.ceil(length / STRIDE) * STRIDE, STRIDE do
		local far = math.min(along, length)
		local nextX, nextZ = ArenaCore.CellOf(nav, x + wayX * far, z + wayZ * far)
		if nextX == cx and nextZ == cz then continue end
		cx, cz = nextX, nextZ
		local node = ArenaCore.StepTarget(nav, cx, cz, y)
		if node == NO_NODE or blocked and readu8(blocked, node) ~= 0 then return false, y end
		y = readf32(nav.NodeHeight, node * 4)
	end
	return true, y
end

-- Whether it is walked straight from `from` to `to` (both on the floor), an arrow's width of it when `isWide`.
local function canWalk(nav: ArenaCore.TNavGrid, from: Vector3, to: Vector3, isWide: boolean): boolean
	local way = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = way.Magnitude
	if length < STRIDE then return true end
	local unit = way / length
	local isClear, y = isOpen(nav, from.X, from.Y, from.Z, unit.X, unit.Z, length)
	-- The same place on another floor is not there.
	if not isClear or math.abs(y - to.Y) > ArenaCore.MAX_STEP then return false end
	if not isWide then return true end
	for side = -SIDE, SIDE, SIDE * 2 do
		local x, z = from.X - unit.Z * side, from.Z + unit.X * side
		if not isOpen(nav, x, from.Y, z, unit.X, unit.Z, length) then return false end
	end
	return true
end

-- The nodes of the way from `node` down the field, into reusableWay. Returns how many.
local function readWay(route: TRoute, nav: ArenaCore.TNavGrid, node: number): number
	table.clear(reusableWay)
	local dist, marks = route.Dist, blocked
	local count = 0
	while node ~= NO_NODE and count < MOST_NODES do
		count += 1
		reusableWay[count] = node
		local least, nextNode = readu32(dist, node * 4), NO_NODE
		if least == 0 then break end
		local isUnder = marks and readu8(marks, node) ~= 0
		for d = 1, 8 do
			local to = readi32(nav.NodeLinks, node * 32 + (d - 1) * 4)
			if to == NO_NODE then continue end
			local cost = readu32(dist, to * 4)
			-- In under a box only from under one, or to the place itself.
			if marks and not isUnder and cost > 0 and readu8(marks, to) ~= 0 then continue end
			if cost < least then
				least, nextNode = cost, to
			end
		end
		node = nextNode
	end
	return count
end

-- Where the way from `from` (a body's feet) turns, the nearest first, written over `corners`; none when it is straight
-- or no walk leads there.
local function lay(route: TRoute, nav: ArenaCore.TNavGrid, from: Vector3, corners: { Vector3 })
	table.clear(corners)
	local start = nodeOf(nav, from)
	if start == NO_NODE or readu32(route.Dist, start * 4) == INF then return end
	local count = readWay(route, nav, start)
	local index = 1
	while index < count do
		local at = pointOf(nav, reusableWay[index])
		if canWalk(nav, at, route.To, true) then return end
		-- The furthest on that is walked straight to: a few nodes at a time, then one by one.
		local reached, stride = index + 1, LOOK_ON
		while stride > 0 do
			local try = reached + stride
			if try <= count and canWalk(nav, at, pointOf(nav, reusableWay[try]), true) then
				reached = try
			else
				stride = stride // 2
			end
		end
		if reached >= count then return end
		index = reached
		table.insert(corners, pointOf(nav, reusableWay[index]))
	end
end

-- `corners` kept up with a body whose feet are at `from`: one is dropped once the next is walked straight to, so the
-- rest stay where they lie, and the way is read anew only when it has left it. Returns whether they changed.
function navRoute.Follow(route: TRoute, from: Vector3, corners: { Vector3 }): boolean
	local nav = route.Nav
	if not route.IsReady or not nav or nav ~= ArenaCore.Nav then return false end
	local node = nodeOf(nav, from)
	-- In the air, or on a rock: as it was.
	if node == NO_NODE then return false end
	local feet = Vector3.new(from.X, readf32(nav.NodeHeight, node * 4), from.Z)
	local isChanged = false
	while #corners > 0 do
		local away = corners[1] - feet
		local awaySq = away.X * away.X + away.Z * away.Z
		-- By it, the stretch on need be no wider than a body; on it, it is done with whatever comes after.
		local isWide = awaySq > AT_CORNER * AT_CORNER
		if awaySq > ON_CORNER * ON_CORNER and not canWalk(nav, feet, corners[2] or route.To, isWide) then break end
		table.remove(corners, 1)
		isChanged = true
	end
	if isChanged or canWalk(nav, feet, corners[1] or route.To, false) then return isChanged end
	local had = #corners
	lay(route, nav, feet, corners)
	return had > 0 or #corners > 0
end

-- The floor's height on the grid at `at`, of a cell's several the nearest to it: under a bridge, the one the way is on.
function navRoute.FloorAt(at: Vector3): number?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local cx, cz = ArenaCore.CellOf(nav, at.X, at.Z)
	if cx < 0 or cx >= nav.Width or cz < 0 or cz >= nav.Depth then return nil end
	local cell = cz * nav.Width + cx
	local first = readu32(nav.CellFirstNode, cell * 4)
	local best: number?, least = nil, math.huge
	for node = first, first + readu8(nav.CellLayerCount, cell) - 1 do
		local y = readf32(nav.NodeHeight, node * 4)
		if math.abs(y - at.Y) >= least then continue end
		best, least = y, math.abs(y - at.Y)
	end
	return best
end

return navRoute
