-- A built map (tools/maps/build.luau's output) read for the headless checks: its solid boxes by column, and its nav
-- grid baked from them as ArenaCore.Bake does. Takes the harness and the map (read: floors.Read(path)).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

-- What a dress lays to be walked on, by its parts' names: everything else stood on is a rock or a prop.
local LAID = table.freeze({ Ground = true, Earth = true, Tread = true, Lid = true })

export type THit = { Top: number, Bottom: number, Level: number, Name: string }

local floors = {}

function floors.Read(path: string): any
	return roblox.deserializeModel(fs.readFile(path))[1]
end

-- The folders of a map that are walked on: its island, and the Lids over the holes in its floor (bores.luau). Every check and
-- the build ask here: with the Lids left out, each place a pod lands was a pit to all of them, walled off, and all passed.
function floors.Grounds(map: any): { any }
	local grounds = { map:FindFirstChild("Island"), map:FindFirstChild("Bores") }
	-- What the ground after wave 20 lays (DeepService/Ground), in tools/lune/deepfloor.luau alone.
	local deep = map:FindFirstChild("Deep")
	if deep then table.insert(grounds, deep) end
	return grounds
end

-- Whether a part (its name, or a THit's: its parent's, a slash and its own) is ground the dress laid.
function floors.IsLaid(name: string): boolean
	return LAID[string.match(name, "[^/]+$") :: string] == true
end

-- Whether a type of the horde walks up to its player on this map (TEnemy.Maps; none named: on every one).
function floors.IsWalker(enemy: any, map: any): boolean
	if enemy.IsBoss or enemy.Boss or enemy.Treasure or enemy.Flight or enemy.StandOff then return false end
	return enemy.Maps == nil or table.find(enemy.Maps, map.Name) ~= nil
end

function floors.Of(H: any, map: any): any
	local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
	local BIN = 8

	local function load(folder: any, bins: { [number]: { any } })
		if not folder then return end
		for _, part in folder:GetDescendants() do
			if not part:IsA("BasePart") or not part.CanCollide then continue end
			local frame, half = part.CFrame, part.Size / 2
			local axes = { { frame.RightVector, half.X }, { frame.UpVector, half.Y }, { frame.LookVector, half.Z } }
			local reachX, reachZ = 0, 0
			for _, axis in axes do
				reachX += math.abs(axis[1].X) * axis[2]
				reachZ += math.abs(axis[1].Z) * axis[2]
			end
			local at = frame.Position
			local solid = { At = at, Axes = axes, Name = part.Parent.Name .. "/" .. part.Name }
			for bx = math.floor((at.X - reachX) / BIN), math.floor((at.X + reachX) / BIN) do
				for bz = math.floor((at.Z - reachZ) / BIN), math.floor((at.Z + reachZ) / BIN) do
					local key = bx * 4096 + bz
					bins[key] = bins[key] or {}
					table.insert(bins[key], solid)
				end
			end
		end
	end
	local island, blockers, caps = {}, {}, {}
	for _, ground in floors.Grounds(map) do
		load(ground, island)
	end
	load(map:FindFirstChild("Blockers"), blockers)
	load(map:FindFirstChild("Caps"), caps)

	local function hitsOf(bins: any, x: number, z: number, out: { THit })
		for _, solid in bins[math.floor(x / BIN) * 4096 + math.floor(z / BIN)] or {} do
			local low, high, level = -math.huge, math.huge, 0
			for _, axis in solid.Axes do
				local way, reach = axis[1], axis[2]
				local flat = (x - solid.At.X) * way.X + (z - solid.At.Z) * way.Z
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
			table.insert(out, {
				Top = solid.At.Y + high,
				Bottom = solid.At.Y + low,
				Level = level,
				Name = solid.Name,
			})
		end
	end

	-- What a player meets over a point: the island, the Blockers and the Caps, highest first.
	local function solidAt(x: number, z: number): { THit }
		local out = {}
		hitsOf(island, x, z, out)
		hitsOf(blockers, x, z, out)
		hitsOf(caps, x, z, out)
		table.sort(out, function(a, b)
			return a.Top > b.Top
		end)
		return out
	end

	-- The invisible walls alone, over a point.
	local function wallsAt(x: number, z: number): { THit }
		local out = {}
		hitsOf(blockers, x, z, out)
		hitsOf(caps, x, z, out)
		return out
	end

	local CELL = ArenaCore.CELL_SIZE
	local REACH = 130
	local WIDTH = REACH * 2 + 1
	local columns = table.create(WIDTH * WIDTH)
	local ledges = ArenaCore.LedgesOf(map:FindFirstChild("Ledges"), WIDTH, WIDTH, CELL, -REACH * CELL, -REACH * CELL)
	for cz = -REACH, REACH do
		for cx = -REACH, REACH do
			local x, z = cx * CELL, cz * CELL
			local hits, walls = {}, {}
			hitsOf(island, x, z, hits)
			hitsOf(blockers, x, z, walls)
			local roof = -math.huge
			for _, wall in walls do
				roof = math.max(roof, wall.Top)
			end
			-- No floor at a low rock's top either, though a player may stand there.
			local ledge = if ledges then ledges[(cz + REACH) * WIDTH + cx + REACH] else nil
			if ledge then roof = math.max(roof, ledge) end
			table.sort(hits, function(a, b)
				return a.Top > b.Top
			end)
			local column, ceiling = {}, math.huge
			for _, hit in hits do
				-- A wall hides everything under its top.
				if hit.Top <= roof or #column >= ArenaCore.MAX_LAYERS then break end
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
			columns[(cz + REACH) * WIDTH + cx + REACH + 1] = column
		end
	end
	local nav = ArenaCore.Build(WIDTH, WIDTH, CELL, -REACH * CELL, -REACH * CELL, columns)

	local function flood(start: number, isBack: boolean): { [number]: boolean }
		local seen, queue, index = { [start] = true }, { start }, 1
		while queue[index] do
			local node = queue[index]
			index += 1
			local function visit(to: number)
				if to < 0 or seen[to] then return end
				seen[to] = true
				table.insert(queue, to)
			end
			if isBack then
				for at = buffer.readu32(nav.IncomingStart, node * 4), buffer.readu32(nav.IncomingStart, node * 4 + 4) - 1 do
					visit(buffer.readi32(nav.IncomingNode, at * 4))
				end
			else
				for d = 0, 7 do
					visit(buffer.readi32(nav.NodeLinks, node * 32 + d * 4))
				end
			end
		end
		return seen
	end
	-- The floors enemies walk to from (x, z) and back.
	local function walkedFrom(x: number, z: number): { [number]: boolean }
		local start = ArenaCore.NodeAt(nav, x, math.huge, z, 0)
		local ahead, behind = flood(start, false), flood(start, true)
		for node in ahead do
			if not behind[node] then ahead[node] = nil end
		end
		return ahead
	end

	return { Map = map, Nav = nav, SolidAt = solidAt, WallsAt = wallsAt, WalkedFrom = walkedFrom, ArenaCore = ArenaCore }
end

return floors
