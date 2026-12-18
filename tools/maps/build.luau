-- Makes a map out of the place file its builder sends: the island's parts moved to the origin, with what the game asks
-- of a map round them (Maps.md sections 1 and 3): Blockers, Caps, Backdrop and a SpawnLocation. Writes a model file with
-- the map and the MaterialVariants its parts are drawn with; tools/maps/import.py puts it in the Game place.
--
--   lune run tools/maps/build.luau "$PWD" <sent.rbxl> <out.rbxm> <Map>
--
-- The floor is baked here as ArenaCore.Bake does, and flooded from the spawn: a spot enemies can both walk to and walk
-- back from is the play area. Everywhere else is closed to players: Blockers where nothing under is walked on (cliffs,
-- the beaches past the plateau, the sea), Caps over what stands on the floor and can be climbed (a boulder, a tree).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("../lune/harness")(process.args[1])
local stands = require("./stands")
local zfight = require("./zfight")
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

type TMade = {
	-- The folder of the sent Workspace its parts are in, and the scenery round it.
	Folder: string,
	Backdrop: { string },
	-- The sent place's point that becomes the map's origin (even numbers: the bake samples even coordinates).
	Origin: { number },
	-- Where players arrive, in the map's own coordinates.
	Spawn: { number },
	-- What we add to the sent map before its floor is baked (tools/maps/dress).
	Dress: ((map: any, island: any, backdrop: any) -> ())?,
}

local MAPS: { [string]: TMade } = {
	FossilDig = {
		Folder = "Map1",
		-- Its Baseplate is under an opaque sea: left out.
		Backdrop = { "Water" },
		Origin = { 492, -554 },
		Spawn = { -62, 70 },
		Dress = require("./dress/FossilDig"),
	},
}

local CELL = ArenaCore.CELL_SIZE
-- How high the walls and caps stand.
local TOP = 220
-- What a player gets up by a jump, with room to spare (CharacterJumpHeight is 7.2).
local CLIMB = 8.5

local made = MAPS[process.args[4]]
assert(made, "no such map in MAPS: " .. tostring(process.args[4]))
local sent = roblox.deserializePlace(fs.readFile(process.args[2]))
local workspace = sent:GetService("Workspace")
local shift = Vector3.new(-made.Origin[1], 0, -made.Origin[2])

local map = Instance.new("Model")
map.Name = process.args[4]
local island = workspace:FindFirstChild(made.Folder)
island.Name = "Island"
island.Parent = map
local backdrop = Instance.new("Folder")
backdrop.Name = "Backdrop"
backdrop.Parent = map
for _, name in made.Backdrop do
	workspace:FindFirstChild(name).Parent = backdrop
end
for _, part in map:GetDescendants() do
	if not part:IsA("BasePart") then continue end
	part.CFrame += shift
	part.Anchored = true
end
-- PLAIN=1: as its builder sent it, to see what is wrong with it.
if made.Dress and process.env.PLAIN ~= "1" then
	made.Dress(map, island, backdrop)
	local settled, left = zfight.Settle(map, function(part)
		return part.Name == "Ground" or part.Name == "Earth" or part.Name == "Tread"
	end)
	print(`z-fights: {settled} settled, {left} left`)
end
for _, part in backdrop:GetDescendants() do
	if not part:IsA("BasePart") then continue end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- Every solid part by the cells it may cover.
local bins: { [string]: { any } } = {}
local reachCells = 0
for _, part in island:GetDescendants() do
	if not part:IsA("BasePart") or not part.CanCollide then continue end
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
			local key = `{x},{z}`
			bins[key] = bins[key] or {}
			table.insert(bins[key], { At = at, Axes = axes })
			reachCells = math.max(reachCells, math.abs(x), math.abs(z))
		end
	end
end

-- Where the upright line over (x, z) goes into and out of a part, and how level the face on top is.
local function cross(solid: any, x: number, z: number): (number?, number, number)
	local low, high, level = -math.huge, math.huge, 0
	for _, axis in solid.Axes do
		local way, half = axis[1], axis[2]
		local flat = (x - solid.At.X) * way.X + (z - solid.At.Z) * way.Z
		if math.abs(way.Y) < 1e-5 then
			if math.abs(flat) > half then return nil, 0, 0 end
			continue
		end
		local a, b = (-half - flat) / way.Y, (half - flat) / way.Y
		if a > b then
			a, b = b, a
		end
		if b < high then
			high, level = b, math.abs(way.Y)
		end
		low = math.max(low, a)
	end
	if low > high then return nil, 0, 0 end
	return solid.At.Y + high, solid.At.Y + low, level
end

-- Two cells of margin: the wall round an edge cell, and the grid's own.
local REACH = reachCells + 2
local WIDTH = REACH * 2 + 1
local function cellOf(x: number, z: number): number
	return (z + REACH) * WIDTH + x + REACH
end

local floors: { { number } } = table.create(WIDTH * WIDTH)
-- The highest solid thing in each cell, floor or not.
local tops: { [number]: number } = {}
for z = -REACH, REACH do
	for x = -REACH, REACH do
		local hits = {}
		for _, solid in bins[`{x},{z}`] or {} do
			local top, bottom, level = cross(solid, x * CELL, z * CELL)
			if top then table.insert(hits, { Top = top, Bottom = bottom, Level = level }) end
		end
		table.sort(hits, function(a, b)
			return a.Top > b.Top
		end)
		local column = {}
		local ceiling = math.huge
		for _, hit in hits do
			if #column >= ArenaCore.MAX_LAYERS then break end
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
		floors[cellOf(x, z) + 1] = column
		tops[cellOf(x, z)] = if hits[1] then hits[1].Top else nil
	end
end

local nav = ArenaCore.Build(WIDTH, WIDTH, CELL, -REACH * CELL, -REACH * CELL, floors)
local function heightOf(node: number): number
	return buffer.readf32(nav.NodeHeight, node * 4)
end
local function nodesOf(cell: number): (number, number)
	local first = buffer.readu32(nav.CellFirstNode, cell * 4)
	return first, first + buffer.readu8(nav.CellLayerCount, cell) - 1
end

local function flood(start: number, each: (node: number, visit: (number) -> ()) -> ()): { [number]: boolean }
	local seen, queue, index = { [start] = true }, { start }, 1
	local function visit(node: number)
		if node < 0 or seen[node] then return end
		seen[node] = true
		table.insert(queue, node)
	end
	while queue[index] do
		each(queue[index], visit)
		index += 1
	end
	return seen
end

local spawnCell = cellOf(made.Spawn[1] / CELL, made.Spawn[2] / CELL)
local spawnNode = nodesOf(spawnCell)
assert(#floors[spawnCell + 1] > 0, "no floor at the spawn")
local ahead = flood(spawnNode, function(node, visit)
	for d = 0, 7 do
		visit(buffer.readi32(nav.NodeLinks, node * 32 + d * 4))
	end
end)
local behind = flood(spawnNode, function(node, visit)
	for at = buffer.readu32(nav.IncomingStart, node * 4), buffer.readu32(nav.IncomingStart, node * 4 + 4) - 1 do
		visit(buffer.readi32(nav.IncomingNode, at * 4))
	end
end)

-- The play area: cells with a floor enemies walk to and back from, and that floor's height.
local open: { [number]: number } = {}
local openCount = 0
for cell = 0, WIDTH * WIDTH - 1 do
	local first, last = nodesOf(cell)
	for node = first, last do
		if not (ahead[node] and behind[node]) then continue end
		open[cell] = math.min(open[cell] or math.huge, heightOf(node))
	end
	if open[cell] then
		openCount += 1
	end
end

-- A floor under three cells (6 studs) wide is none: a player fits in a crevice between two cliffs, and the horde does
-- not. What such a neck alone leads to goes with it.
do
	local wide = {}
	for cell in open do
		local isBlock = true
		for dz = -1, 1 do
			for dx = -1, 1 do
				if not open[cell + dz * WIDTH + dx] then isBlock = false end
			end
		end
		if not isBlock then continue end
		for dz = -1, 1 do
			for dx = -1, 1 do
				wide[cell + dz * WIDTH + dx] = true
			end
		end
	end
	local kept, queue, index = { [spawnCell] = true }, { spawnNode }, 1
	local seen = { [spawnNode] = true }
	while queue[index] do
		local node = queue[index]
		index += 1
		for d = 0, 7 do
			local to = buffer.readi32(nav.NodeLinks, node * 32 + d * 4)
			if to < 0 or seen[to] or not behind[to] then continue end
			local cell = buffer.readu32(nav.NodeCell, to * 4)
			if not wide[cell] then continue end
			seen[to] = true
			kept[cell] = true
			table.insert(queue, to)
		end
	end
	local narrow = 0
	for cell in open do
		if kept[cell] then continue end
		open[cell] = nil
		narrow += 1
	end
	print(`{narrow} cells of floor too narrow for a crowd, shut`)
end

-- The borders: what enemies cannot walk on top of gets an invisible wall of its OWN shape and turn, from its top up, as
-- the Baseplate's have. Boxes of cells stuck out of a turned rock on one side and let a player onto it on the other.
-- Left out: what has a floor enemies walk over it (a beach that runs on under the plateau), which the cells below close.
local shapes: { any } = {}
do
	local walkedOver: { [number]: { { number } } } = {}
	for cell in open do
		local x, z = (cell % WIDTH - REACH) * CELL, (cell // WIDTH - REACH) * CELL
		local key = math.floor(x / 16) * 4096 + math.floor(z / 16)
		walkedOver[key] = walkedOver[key] or {}
		local first, last = nodesOf(cell)
		for node = first, last do
			if ahead[node] and behind[node] then table.insert(walkedOver[key], { x, heightOf(node), z }) end
		end
	end

	for _, part in island:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide then continue end
		-- Which of its axes stands up; a leaning part has none and is left to the perches.
		local frame, size = part.CFrame, part.Size
		local axes = { { frame.RightVector, size.X }, { frame.UpVector, size.Y }, { frame.LookVector, size.Z } }
		local up
		for index, axis in axes do
			if math.abs(axis[1].Y) > 0.999 then up = index end
		end
		if not up then continue end
		local a, b = axes[up % 3 + 1], axes[(up + 1) % 3 + 1]
		local at = frame.Position
		local top = at.Y + axes[up][2] / 2
		local reach = math.sqrt(a[2] ^ 2 + b[2] ^ 2) / 2
		-- With a margin: a trim 0.7 thick buried in a deck has no cell's middle over it, and its wall stood across the deck.
		local isNear, isWalked = false, false
		for bx = math.floor((at.X - reach - 12) / 16), math.floor((at.X + reach + 12) / 16) do
			for bz = math.floor((at.Z - reach - 12) / 16), math.floor((at.Z + reach + 12) / 16) do
				for _, floor in walkedOver[bx * 4096 + bz] or {} do
					isNear = true
					local away = Vector3.new(floor[1] - at.X, 0, floor[3] - at.Z)
					if
						floor[2] > top - 0.5
						and math.abs(away:Dot(a[1])) < a[2] / 2 + 1.2
						and math.abs(away:Dot(b[1])) < b[2] / 2 + 1.2
					then
						isWalked = true
					end
				end
			end
		end
		-- A boulder is gone round, never up: half of one is a step, and a body that took it stood there.
		if isNear and (not isWalked or part.Name == "terrain") then
			table.insert(shapes, {
				At = at,
				A = a[1],
				B = b[1],
				HalfA = a[2] / 2,
				HalfB = b[2] / 2,
				Top = top,
				Bottom = at.Y - axes[up][2] / 2,
			})
		end
	end
end
local function isOver(shape: any, x: number, z: number, room: number): boolean
	local away = Vector3.new(x - shape.At.X, 0, z - shape.At.Z)
	return math.abs(away:Dot(shape.A)) <= shape.HalfA + room and math.abs(away:Dot(shape.B)) <= shape.HalfB + room
end
-- One inside another's says nothing new.
do
	table.sort(shapes, function(a, b)
		return a.HalfA * a.HalfB > b.HalfA * b.HalfB
	end)
	local kept = {}
	for _, shape in shapes do
		local isInside = false
		for _, other in kept do
			if other.Bottom > shape.Top then continue end
			local isCovered = true
			for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
				local point = shape.At + shape.A * corner[1] * shape.HalfA + shape.B * corner[2] * shape.HalfB
				if not isOver(other, point.X, point.Z, 0.02) then isCovered = false end
			end
			if isCovered then
				isInside = true
				break
			end
		end
		if not isInside then table.insert(kept, shape) end
	end
	shapes = kept
end

-- What is closed, as the height its box starts at by cell: 0 where nothing shows it, the top of a cliff's edge (its box
-- may lean a stud past the rock, so there it only starts over it, or over a jump's height up a tall one).
local closed: { [number]: number } = {}
for z = -REACH + 1, REACH - 1 do
	for x = -REACH + 1, REACH - 1 do
		local cell = cellOf(x, z)
		if open[cell] then continue end
		local isShaped = false
		for _, shape in shapes do
			if isOver(shape, x * CELL, z * CELL, 0) then
				isShaped = true
				break
			end
		end
		if isShaped then continue end
		local beside = math.huge
		for dz = -1, 1 do
			for dx = -1, 1 do
				beside = math.min(beside, open[cellOf(x + dx, z + dz)] or math.huge)
			end
		end
		local top = tops[cell]
		if beside == math.huge then
			if top then closed[cell] = 0 end
		else
			closed[cell] = if top and top > beside + 0.5 then math.floor(math.min(top, beside + CLIMB) * 2) / 2 else 0
		end
	end
end

-- What stands over the play area's own floor and enemies do not walk (a boulder, a branch, a wall's top), whatever its
-- height: some movement always jumps higher than the last one did. Never what lies UNDER that floor: a cap goes up from
-- it, through the floor everybody walks (it shut the stairs once).
local climbed = {}
for cell in open do
	local first, last = nodesOf(cell)
	local floor = -math.huge
	for node = first, last do
		if ahead[node] and behind[node] then floor = math.max(floor, heightOf(node)) end
	end
	for node = first, last do
		if heightOf(node) <= floor then continue end
		local isShaped = false
		for _, shape in shapes do
			if isOver(shape, (cell % WIDTH - REACH) * CELL, (cell // WIDTH - REACH) * CELL, 0) then isShaped = true end
		end
		if isShaped then continue end
		climbed[cell] = math.floor(math.min(climbed[cell] or math.huge, heightOf(node)) * 4 + 0.5) / 4
	end
end

-- Boxes over every cell of `cells`, as few as a greedy sweep gives, each over cells that start at one height.
local function fill(cells: { [number]: number }, folderName: string): number
	local folder = Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = map
	local done = {}
	local boxes = {}
	local lowX, highX, lowZ, highZ = math.huge, -math.huge, math.huge, -math.huge
	for z = -REACH, REACH do
		for x = -REACH, REACH do
			local from = cells[cellOf(x, z)]
			if not from or done[cellOf(x, z)] then continue end
			local function fits(cx: number, cz: number): boolean
				local cell = cellOf(cx, cz)
				return cx <= REACH and cz <= REACH and cells[cell] == from and not done[cell]
			end
			local toX, toZ = x, z
			while fits(toX + 1, z) do
				toX += 1
			end
			while true do
				local isRow = true
				for cx = x, toX do
					if not fits(cx, toZ + 1) then
						isRow = false
						break
					end
				end
				if not isRow then break end
				toZ += 1
			end
			for cz = z, toZ do
				for cx = x, toX do
					done[cellOf(cx, cz)] = true
				end
			end
			table.insert(boxes, { x * CELL - 1, toX * CELL + 1, z * CELL - 1, toZ * CELL + 1, from })
			lowX, highX = math.min(lowX, x * CELL - 1), math.max(highX, toX * CELL + 1)
			lowZ, highZ = math.min(lowZ, z * CELL - 1), math.max(highZ, toZ * CELL + 1)
		end
	end
	for _, box in boxes do
		-- The bake's grid starts at the Blockers' footprint: a stud wider each way, its samples fall on even coordinates.
		local x0, x1 = if box[1] == lowX then lowX - 1 else box[1], if box[2] == highX then highX + 1 else box[2]
		local z0, z1 = if box[3] == lowZ then lowZ - 1 else box[3], if box[4] == highZ then highZ + 1 else box[4]
		local part = Instance.new("Part")
		part.Name = if folderName == "Caps" then "Cap" else "Barrier"
		part.Size = Vector3.new(x1 - x0, TOP - box[5], z1 - z0)
		part.CFrame = CFrame.new((x0 + x1) / 2, (TOP + box[5]) / 2, (z0 + z1) / 2)
		part.Anchored = true
		part.Transparency = 1
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = folder
	end
	return #boxes
end
local walls = fill(closed, "Blockers")
local caps = fill(climbed, "Caps")
for _, shape in shapes do
	if shape.Top > TOP - 2 then continue end
	local border = Instance.new("Part")
	border.Name = "Border"
	border.Size = Vector3.new(shape.HalfA * 2, TOP - shape.Top, shape.HalfB * 2)
	border.CFrame = CFrame.fromMatrix(
		Vector3.new(shape.At.X, (TOP + shape.Top) / 2, shape.At.Z),
		shape.A,
		Vector3.new(0, 1, 0),
		shape.A:Cross(Vector3.new(0, 1, 0))
	)
	border.Anchored = true
	border.Transparency = 1
	border.CanTouch = false
	border.CastShadow = false
	-- In Blockers, not Caps: the bake then sees no floor on top of it.
	border.Parent = map:FindFirstChild("Blockers")
end
print(`{#shapes} borders of a part's own shape`)

local spawn = Instance.new("SpawnLocation")
spawn.Size = Vector3.new(12, 1, 12)
spawn.CFrame = CFrame.new(made.Spawn[1], open[spawnCell] + 0.5, made.Spawn[2])
spawn.Anchored = true
spawn.CanCollide = false
spawn.CanQuery = false
spawn.CastShadow = false
spawn.Transparency = 1
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = map

-- What the 2-stud cells above are too coarse for (a post's top, a twig, a ledge a stud wide): every spot left that a
-- player can stand on out of every enemy's reach gets a cap of its own, and it is asked again, as one shut may have
-- been the way to another.
do
	local folder = map:FindFirstChild("Caps")
	local before
	for _ = 1, 8 do
		local found = stands(H, map, made.Spawn[1], made.Spawn[2], 0)
		before = before or #found.Safe
		if #found.Safe == 0 then break end
		-- Side by side at one height, they are one wall: a stud each, they were posts a falling body caught on.
		local grid, done = {}, {}
		for _, spot in found.Safe do
			grid[`{spot[1]},{spot[3]}`] = spot
		end
		local function same(x: number, z: number, as: any): boolean
			local spot = grid[`{x},{z}`]
			return spot ~= nil and not done[spot] and math.abs(spot[2] - as[2]) < 0.05 and spot[5] == as[5]
		end
		table.sort(found.Safe, function(a, b)
			return if a[1] == b[1] then a[3] < b[3] else a[1] < b[1]
		end)
		for _, spot in found.Safe do
			if done[spot] then continue end
			local x0, z0 = spot[1], spot[3]
			local x1, z1 = x0, z0
			while same(x1 + 1, z0, spot) do
				x1 += 1
			end
			while true do
				local isRow = true
				for x = x0, x1 do
					if not same(x, z1 + 1, spot) then isRow = false end
				end
				if not isRow then break end
				z1 += 1
			end
			for x = x0, x1 do
				for z = z0, z1 do
					done[grid[`{x},{z}`]] = true
				end
			end
			-- Up to what is over it and no further.
			local roof = math.min(TOP, spot[5])
			local wall = Instance.new("Part")
			wall.Name = "Edge"
			wall.Size = Vector3.new(x1 - x0 + 1, roof - spot[2], z1 - z0 + 1)
			wall.CFrame = CFrame.new((x0 + x1) / 2, (roof + spot[2]) / 2, (z0 + z1) / 2)
			wall.Anchored = true
			wall.Transparency = 1
			wall.CanTouch = false
			wall.CastShadow = false
			wall.Parent = folder
			print(
				string.format(
					"  edge shut: %.0f x %.0f studs at %.1f, %.1f, %.1f on %s",
					x1 - x0 + 1,
					z1 - z0 + 1,
					(x0 + x1) / 2,
					spot[2],
					(z0 + z1) / 2,
					spot[4]
				)
			)
		end
	end
	local left = stands(H, map, made.Spawn[1], made.Spawn[2], 0)
	print(`{before} studs out of every enemy's reach, now {#left.Safe}`)
	-- The other way about: a floor enemies walk that a player cannot walk to is one of our own walls across the way.
	local walk = stands(H, map, made.Spawn[1], made.Spawn[2], 0.9)
	local cut, crossed = walk.Cut, walk.Crossed
	print(`{#crossed} steps between two floors with an invisible wall across them`)
	for index = 1, math.min(#crossed, 12) do
		print(string.format("  CROSSED %.0f, %.1f, %.0f", crossed[index][1], crossed[index][2], crossed[index][3]))
	end
	print(`{#cut} of the enemies' floor cells a player cannot walk to`)
	for index = 1, math.min(#cut, 12) do
		print(string.format("  CUT %.0f, %.1f, %.0f", cut[index][1], cut[index][2], cut[index][3]))
	end
	if #cut >= 20 or #crossed > 0 then print("SHUT to players") end
end

local variants = Instance.new("Folder")
variants.Name = "MaterialVariants"
local used = {}
for _, part in map:GetDescendants() do
	if part:IsA("BasePart") and part.MaterialVariant ~= "" then used[part.MaterialVariant] = true end
end
for name in used do
	local variant = sent:GetService("MaterialService"):FindFirstChild(name)
	assert(variant, "no MaterialVariant " .. name)
	variant.Parent = variants
end

fs.writeFile(process.args[3], roblox.serializeModel({ map, variants }))
print(
	string.format(
		"%s: %d parts and all; play area %d cells (%d x %d studs of grid); %d Blockers, %d Caps; spawn %d %d, floor %.2f",
		map.Name,
		#island:GetDescendants(),
		openCount,
		WIDTH * CELL,
		WIDTH * CELL,
		walls,
		caps,
		made.Spawn[1],
		made.Spawn[2],
		open[spawnCell]
	)
)
