-- Every spot a player can stand on in a built map, and whether an enemy's blow reaches them there (Maps.md section 3).
-- A player is let up anything JUMP high and over any gap LEAP wide, which is more than the body does, a stud at a time;
-- `room`: how far from a wall its middle must be (0.9 for a body square on; 0 asks more than any body can do).
-- An enemy stands on its own floors and strikes as enemiesUpdate's sweepSwing does, with the shortest reach of the horde.
local floorsOf = require("./floors")

type TSpot = { any }
export type TStands = {
	Total: number,
	Safe: { TSpot },
	-- Every one a player gets to: where, whether the crowd's own floor is under it, from how many of 16 ways it is struck, and
	-- on how many of 16 sides, NEAR round it, the crowd has floor to come from (told of rocks alone: 16 on floor).
	Spots: { { X: number, Y: number, Z: number, Ways: number, Sides: number, IsFloor: boolean } },
	Awkward: { TSpot },
	Cut: { TSpot },
	Crossed: { TSpot },
	-- The heights the crowd walks at in the grid's cell at (x, z), its middle on even numbers.
	WalkedAt: (x: number, z: number) -> { number },
	Arm: number,
	Head: number,
}

-- How far round a player the crowd is asked for, to tell on how many sides of them it comes.
local NEAR = 9

-- `least`: a rock the crowd comes to from fewer of 16 sides than this is told among the Safe (nil: none is). By a wall it is
-- half of them: few of a crowd get at who stands there, and all from the front. In the open it is all 16, however few reach.
return function(H: any, map: any, spawnX: number, spawnZ: number, room: number, least: number?): TStands
	local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
	local floors = floorsOf.Of(H, map)
	local nav, ArenaCore = floors.Nav, floors.ArenaCore

	local JUMP, LEAP, TALL = 8, 14, 5
	local REACH = 250
	local WIDTH = REACH * 2 + 1
	-- enemiesUpdate's own.
	local PLAYER_RADIUS, UNDERREACH = 2, 2

	-- The shortest arm and the lowest head of the bodies that walk in to strike.
	local arm, head = math.huge, math.huge
	for _, enemy in DataCore.Enemies.All do
		if (enemy.SpawnWeight or 0) < 1 or not floorsOf.IsWalker(enemy, map) then continue end
		for _, attack in enemy.Attacks do
			if attack.Kind ~= "Melee" then continue end
			arm = math.min(arm, enemy.CollisionSize.Z / 2 + PLAYER_RADIUS + attack.Range)
			head = math.min(head, enemy.CollisionSize.Y + attack.Range)
		end
	end

	local SIDES = if room > 0 then { { room, 0 }, { -room, 0 }, { 0, room }, { 0, -room } } else {}
	local function hasRoom(x: number, z: number, y: number): boolean
		for _, side in SIDES do
			for _, hit in floors.SolidAt(x + side[1], z + side[2]) do
				if hit.Bottom < y + TALL - 0.5 and hit.Top > y + 2.6 then return false end
			end
		end
		return true
	end

	-- Where a body's feet may be over a point, each with the air over it.
	local function standsAt(x: number, z: number): { { number } }
		local hits = floors.SolidAt(x, z)
		local out = {}
		local ceiling = math.huge
		for _, hit in hits do
			-- Its shoulders' room too: half a stud from a wall is no place to stand.
			if ceiling - hit.Top >= TALL and hit.Level > 0.3 and hasRoom(x, z, hit.Top) then
				table.insert(out, { hit.Top, ceiling, hit.Name })
			end
			ceiling = math.min(ceiling, hit.Bottom)
		end
		return out
	end
	local stands = table.create(WIDTH * WIDTH)
	for z = -REACH, REACH do
		for x = -REACH, REACH do
			stands[(z + REACH) * WIDTH + x + REACH + 1] = standsAt(x + 0.5, z + 0.5)
		end
	end

	local reached: { [number]: { [number]: boolean } } = {}
	local queue, index = {}, 1
	local function enter(cell: number, order: number)
		reached[cell] = reached[cell] or {}
		if reached[cell][order] then return end
		reached[cell][order] = true
		table.insert(queue, { cell, order })
	end
	enter((spawnZ + REACH) * WIDTH + spawnX + REACH, 1)
	-- Whether a body passes over a column with its feet somewhere from `low` to `high`.
	local function isClear(cell: number, low: number, high: number): boolean
		for _, stand in stands[cell + 1] do
			local from, to = math.max(stand[1], low), math.min(stand[2] - TALL, high)
			if from <= to then return true end
		end
		return false
	end
	while queue[index] do
		local cell, order = queue[index][1], queue[index][2]
		index += 1
		local here = stands[cell + 1][order]
		local x, z = cell % WIDTH, cell // WIDTH
		local isEdge = false
		for dx = -1, 1 do
			for dz = -1, 1 do
				if x + dx < 0 or x + dx >= WIDTH or z + dz < 0 or z + dz >= WIDTH then continue end
				local beside = (z + dz) * WIDTH + x + dx
				local best = -math.huge
				for other, stand in stands[beside + 1] do
					local foot = math.max(here[1], stand[1])
					if stand[1] > here[1] + JUMP or foot + TALL > stand[2] or foot + TALL > here[2] then continue end
					best = math.max(best, stand[1])
					enter(beside, other)
				end
				if best < here[1] - 2.5 then isEdge = true end
			end
		end
		if not isEdge then continue end
		-- A leap off an edge, its feet anywhere up to a jump over here.
		for turn = 0, 15 do
			local wayX, wayZ = math.cos(turn * math.pi / 8), math.sin(turn * math.pi / 8)
			for far = 1, LEAP do
				local cx, cz = math.round(x + wayX * far), math.round(z + wayZ * far)
				if cx < 0 or cx >= WIDTH or cz < 0 or cz >= WIDTH then break end
				local beside = cz * WIDTH + cx
				for other, stand in stands[beside + 1] do
					if stand[1] <= here[1] + JUMP and math.max(here[1], stand[1]) + TALL <= stand[2] then
						enter(beside, other)
					end
				end
				if not isClear(beside, here[1] - 3, here[1] + JUMP) then break end
			end
		end
	end

	local walked = floors.WalkedFrom(spawnX, spawnZ)
	local byCell = {}
	for node in walked do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local key = math.round(x / 2) * 4096 + math.round(z / 2)
		byCell[key] = byCell[key] or {}
		table.insert(byCell[key], ArenaCore.NodeHeight(nav, node))
	end

	local total, safe = 0, {}
	local awkward = {}
	local spots = {}
	for cell, list in reached do
		local x, z = cell % WIDTH - REACH + 0.5, cell // WIDTH - REACH + 0.5
		for order in list do
			local y = stands[cell + 1][order][1]
			total += 1
			local isHit, gap = false, math.huge
			local ways, count = {}, 0
			local isRim = false
			for cx = math.floor((x - arm) / 2), math.ceil((x + arm) / 2) do
				for cz = math.floor((z - arm) / 2), math.ceil((z + arm) / 2) do
					local far = math.sqrt((cx * 2 - x) ^ 2 + (cz * 2 - z) ^ 2)
					if far > arm then continue end
					for _, height in byCell[cx * 4096 + cz] or {} do
						local dy = y - height
						if far < 1.5 then gap = math.min(gap, math.abs(dy)) end
						-- The rim of the crowd's own floor, whose cell has its middle past the edge.
						if far < 2.6 and math.abs(dy) < 0.3 then isRim = true end
						-- Half a stud in hand: a body is never quite on its floor's height.
						if dy < -UNDERREACH + 0.5 or dy > head - 0.5 then continue end
						isHit = true
						-- Right under them it strikes from anywhere: no way of its own.
						local way = math.floor(math.atan2(cz * 2 - z, cx * 2 - x) / math.pi * 8 + 0.5) % 16
						if far >= 1 and not ways[way] then
							ways[way] = true
							count += 1
						end
					end
				end
			end
			local isFloor = gap <= 0.76 or isRim or floorsOf.IsLaid(stands[cell + 1][order][3])
			-- Nor where the crowd passes: a stone beside its way, among two or more of its cells.
			local passes = 0
			for cx = math.floor(x / 2), math.floor(x / 2) + 1 do
				for cz = math.floor(z / 2), math.floor(z / 2) + 1 do
					for _, height in byCell[cx * 4096 + cz] or {} do
						if math.abs(height - y) < ArenaCore.MAX_STEP then
							passes += 1
						end
					end
				end
			end
			isFloor = isFloor or passes >= 2
			local sides = 16
			if not isFloor then
				local open = {}
				sides = 0
				for cx = math.floor((x - NEAR) / 2), math.ceil((x + NEAR) / 2) do
					for cz = math.floor((z - NEAR) / 2), math.ceil((z + NEAR) / 2) do
						local side = math.floor(math.atan2(cz * 2 - z, cx * 2 - x) / math.pi * 8 + 0.5) % 16
						local far = math.sqrt((cx * 2 - x) ^ 2 + (cz * 2 - z) ^ 2)
						if open[side] or far > NEAR or far < 2 then continue end
						for _, height in byCell[cx * 4096 + cz] or {} do
							if y - height < -UNDERREACH + 0.5 or y - height > head - 0.5 then continue end
							open[side] = true
							sides += 1
							break
						end
					end
				end
			end
			table.insert(spots, { X = x, Y = y, Z = z, Ways = count, Sides = sides, IsFloor = isFloor })
			local isWeak = isHit and not isFloor and least ~= nil and (sides < least or count < 2)
			if isWeak then isHit = false end
			if not isHit then
				-- A slit between two floors is filled to the lower of them, not walled to the sky across both.
				local brim = stands[cell + 1][order][2]
				for cx = math.floor((x - 2) / 2), math.ceil((x + 2) / 2) do
					for cz = math.floor((z - 2) / 2), math.ceil((z + 2) / 2) do
						if math.max(math.abs(cx * 2 - x), math.abs(cz * 2 - z)) > 2 then continue end
						for _, height in if isWeak then {} else byCell[cx * 4096 + cz] or {} do
							if height > y then brim = math.min(brim, height) end
						end
					end
				end
				table.insert(safe, { x, y, z, stands[cell + 1][order][3], brim })
			elseif gap > 0.76 then
				table.insert(awkward, { x, y, z, stands[cell + 1][order][3], stands[cell + 1][order][2] })
			end
		end
	end

	-- Walked to from the spawn, no jump: up what a Humanoid steps up (WALK_STEP: it took a shelf 2.4 high in a playtest), down
	-- anything.
	local WALK_STEP = 2.5
	local onFoot, line = {}, {}
	local function tread(cell: number, order: number)
		local key = cell * 8 + order
		if onFoot[key] then return end
		onFoot[key] = true
		table.insert(line, { cell, order })
	end
	tread((spawnZ + REACH) * WIDTH + spawnX + REACH, 1)
	local at = 1
	while line[at] do
		local cell, order = line[at][1], line[at][2]
		at += 1
		local here = stands[cell + 1][order]
		for _, way in { 1, -1, WIDTH, -WIDTH } do
			for other, stand in stands[cell + way + 1] or {} do
				local foot = math.max(here[1], stand[1])
				if stand[1] > here[1] + WALK_STEP or foot + TALL > stand[2] or foot + TALL > here[2] then continue end
				tread(cell + way, other)
			end
		end
	end
	local cut = {}
	for node in walked do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local y = ArenaCore.NodeHeight(nav, node)
		local isWalked = false
		-- By a wall the body stands a little off the cell's middle.
		for dx = -2, 1 do
			for dz = -2, 1 do
				local cell = (z + dz + REACH) * WIDTH + x + dx + REACH
				for order, stand in stands[cell + 1] or {} do
					if onFoot[cell * 8 + order] and math.abs(stand[1] - y) < 2.6 then isWalked = true end
				end
			end
		end
		-- A rock's top is hopped onto, and one the crowd alone gets to shuts nothing a player needs.
		for _, hit in floors.SolidAt(x, z) do
			if math.abs(hit.Top - y) < 0.1 and not floorsOf.IsLaid(hit.Name) then isWalked = true end
		end
		if not isWalked then table.insert(cut, { x, y, z }) end
	end

	-- An invisible wall standing between two floors enemies step from one to the other of, however thin: a player walks
	-- into nothing there, and gets round it, so `Cut` does not tell.
	local crossed = {}
	for node in walked do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local y = ArenaCore.NodeHeight(nav, node)
		for d = 1, 4 do
			local to = ArenaCore.Link(nav, node, d)
			if to < 0 or not walked[to] then continue end
			local foot = math.max(y, ArenaCore.NodeHeight(nav, to))
			local isCrossed = false
			for step = 0, 8 do
				for _, wall in floors.WallsAt(x + ArenaCore.DX[d] * step / 4, z + ArenaCore.DZ[d] * step / 4) do
					if wall.Bottom < foot + TALL - 0.5 and wall.Top > foot + 0.5 then isCrossed = true end
				end
			end
			if isCrossed then table.insert(crossed, { x, y, z }) end
		end
	end

	return {
		Total = total,
		Safe = safe,
		Spots = spots,
		Awkward = awkward,
		Cut = cut,
		Crossed = crossed,
		WalkedAt = function(x: number, z: number): { number }
			return byCell[math.round(x / 2) * 4096 + math.round(z / 2)] or {}
		end,
		Arm = arm,
		Head = head,
	}
end
