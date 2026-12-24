-- How a crowd gets about a built map (tools/maps/build.luau's output): the floor baked as ArenaCore does, then what
-- stands in its way. For every floor it prints how wide its ways up are, and how much longer the walk between places is
-- than the straight line. Writes a row a node for tools/maps/routes.py's picture.
--
--   lune run tools/maps/routes.luau "$PWD" <map.rbxm> <out.txt> <spawn x> <spawn z>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("../lune/harness")(process.args[1])
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local floorsOf = require("./floors")

local map = roblox.deserializeModel(fs.readFile(process.args[2]))[1]
local CELL = ArenaCore.CELL_SIZE
local REACH = 130
local WIDTH = REACH * 2 + 1

local function columnsOf(roots: { any }): { [number]: { any } }
	local bins = {}
	local parts = {}
	for _, root in roots do
		for _, part in root:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then table.insert(parts, part) end
		end
	end
	for _, part in parts do
		local frame, half = part.CFrame, part.Size / 2
		local axes = { { frame.RightVector, half.X }, { frame.UpVector, half.Y }, { frame.LookVector, half.Z } }
		local extentX, extentZ = 0, 0
		for _, axis in axes do
			extentX += math.abs(axis[1].X) * axis[2]
			extentZ += math.abs(axis[1].Z) * axis[2]
		end
		local at = frame.Position
		for x = math.ceil((at.X - extentX) / CELL), math.floor((at.X + extentX) / CELL) do
			for z = math.ceil((at.Z - extentZ) / CELL), math.floor((at.Z + extentZ) / CELL) do
				if math.abs(x) > REACH or math.abs(z) > REACH then continue end
				local low, high, level = -math.huge, math.huge, 0
				for _, axis in axes do
					local way, reach = axis[1], axis[2]
					local flat = (x * CELL - at.X) * way.X + (z * CELL - at.Z) * way.Z
					if math.abs(way.Y) < 1e-5 then
						if math.abs(flat) > reach then low = math.huge end
						continue
					end
					local a, b = (-reach - flat) / way.Y, (reach - flat) / way.Y
					if a > b then
						a, b = b, a
					end
					if b < high then
						high, level = b, math.abs(way.Y)
					end
					low = math.max(low, a)
				end
				if low > high then continue end
				local cell = (z + REACH) * WIDTH + x + REACH
				bins[cell] = bins[cell] or {}
				table.insert(bins[cell], { Top = at.Y + high, Bottom = at.Y + low, Level = level })
			end
		end
	end

	return bins
end

local solid = columnsOf(floorsOf.Grounds(map))
local blocked = columnsOf({ map:FindFirstChild("Blockers") })
local floors = table.create(WIDTH * WIDTH)
local ledges = ArenaCore.LedgesOf(map:FindFirstChild("Ledges"), WIDTH, WIDTH, CELL, -REACH * CELL, -REACH * CELL)
for cell = 0, WIDTH * WIDTH - 1 do
	local hits = solid[cell] or {}
	for _, wall in blocked[cell] or {} do
		table.insert(hits, { Top = wall.Top, Bottom = wall.Bottom, Level = 0, IsWall = true })
	end
	table.sort(hits, function(a, b)
		return a.Top > b.Top
	end)
	local column, ceiling = {}, math.huge
	local ledge = if ledges then ledges[cell] or -math.huge else -math.huge
	for _, hit in hits do
		-- A wall hides everything under it.
		if hit.IsWall then break end
		if #column >= ArenaCore.MAX_LAYERS then break end
		if hit.Top <= ledge then break end
		local y = hit.Top
		local isFloor = hit.Level >= ArenaCore.FLOOR_NORMAL_Y and ceiling - y >= ArenaCore.CLEARANCE
		if isFloor and ceiling ~= math.huge then
			for _, other in hits do
				if other.Top > y + 0.3 and other.Bottom < y + ArenaCore.CLEARANCE - 0.3 then isFloor = false end
			end
		end
		if isFloor then table.insert(column, y) end
		ceiling = y
	end
	floors[cell + 1] = column
end
local nav = ArenaCore.Build(WIDTH, WIDTH, CELL, -REACH * CELL, -REACH * CELL, floors)

local function nodeAt(x: number, z: number): number
	return buffer.readu32(
		nav.CellFirstNode,
		(math.round(z / CELL) + REACH) * WIDTH * 4 + (math.round(x / CELL) + REACH) * 4
	)
end
local function placeOf(node: number): (number, number, number)
	local cell = buffer.readu32(nav.NodeCell, node * 4)
	return (cell % WIDTH - REACH) * CELL, buffer.readf32(nav.NodeHeight, node * 4), (cell // WIDTH - REACH) * CELL
end
-- Steps to a place, as NavService floods it: backwards over the links.
local function flood(target: number): { [number]: number }
	local dist = { [target] = 0 }
	local rings = { [0] = { target } }
	local cost, left = 0, 1
	while left > 0 do
		for _, node in rings[cost] or {} do
			left -= 1
			if dist[node] < cost then continue end
			for at = buffer.readu32(nav.IncomingStart, node * 4), buffer.readu32(nav.IncomingStart, node * 4 + 4) - 1 do
				local from = buffer.readi32(nav.IncomingNode, at * 4)
				local total = cost + buffer.readu8(nav.IncomingCost, at)
				if total < (dist[from] or math.huge) then
					dist[from] = total
					rings[total] = rings[total] or {}
					table.insert(rings[total], from)
					left += 1
				end
			end
		end
		rings[cost] = nil
		cost += 1
	end
	return dist
end

local spawn = nodeAt(tonumber(process.args[4]) :: number, tonumber(process.args[5]) :: number)
local home = flood(spawn)
local open = {}
for node in home do
	table.insert(open, node)
end
table.sort(open)

-- The detour from everywhere to a spread of places a player may stand, and where a crowd's routes pile up.
local picks, worst = {}, {}
for index = 1, 24 do
	table.insert(picks, open[math.floor((index - 0.5) / 24 * #open) + 1])
end
local load_ = {}
local sum, count, long = 0, 0, 0
for _, target in picks do
	local dist = flood(target)
	local tx, _, tz = placeOf(target)
	for index = 1, #open, 23 do
		local node = open[index]
		if not dist[node] then continue end
		local x, _, z = placeOf(node)
		local straight = math.sqrt((x - tx) ^ 2 + (z - tz) ^ 2)
		if straight < 30 then continue end
		local ratio = dist[node] / 10 * CELL / straight
		sum += ratio
		count += 1
		if ratio > 1.6 then
			long += 1
		end
		table.insert(worst, { ratio, x, z, tx, tz })
		-- Walk it down.
		local at = node
		while at ~= target do
			load_[at] = (load_[at] or 0) + 1
			local best, bestCost = nil, dist[at]
			for d = 0, 7 do
				local to = buffer.readi32(nav.NodeLinks, at * 32 + d * 4)
				if to >= 0 and dist[to] and dist[to] < bestCost then
					best, bestCost = to, dist[to]
				end
			end
			if not best then break end
			at = best
		end
	end
end
print(
	string.format(
		"%d nodes, %d reached; a walk is %.2f times the straight line, %.0f%% of them over 1.6",
		nav.NodeCount,
		#open,
		sum / count,
		long / count * 100
	)
)
table.sort(worst, function(a, b)
	return a[1] > b[1]
end)
for index = 1, math.min(#worst, 400), 80 do
	local w = worst[index]
	print(string.format("  %.1fx from %d,%d to %d,%d", w[1], w[2], w[3], w[4], w[5]))
end

local rows = {}
for node = 0, nav.NodeCount - 1 do
	local x, y, z = placeOf(node)
	local links = 0
	for d = 0, 7 do
		if buffer.readi32(nav.NodeLinks, node * 32 + d * 4) >= 0 then
			links += 1
		end
	end
	table.insert(rows, string.format("%d %.1f %d %d %d %d", x, y, z, home[node] or -1, links, load_[node] or 0))
end
fs.writeFile(process.args[3], table.concat(rows, "\n"))
