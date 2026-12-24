-- Makes a map out of the place file its builder sends: the island's parts moved to the origin, with what the game asks
-- of a map round them (Maps.md sections 1 and 3): Blockers, Caps, Backdrop and a SpawnLocation. Writes a model file with
-- the map and the MaterialVariants its parts are drawn with; tools/maps/import.py puts it in the Game place.
--
--   lune run tools/maps/build.luau "$PWD" <sent.rbxl> <out.rbxm> <Map>
--
-- SENT=1: the map exactly as its builder sent it, only moved to the origin, as <Map>Backup (import.py --backup).
--
-- The floor is baked here as ArenaCore.Bake does, and flooded from the spawn: a spot enemies can both walk to and walk
-- back from is the play area. Everywhere else is closed to players: Blockers where nothing under is walked on (cliffs,
-- the beaches past the plateau, the sea), Caps over what stands on the floor and can be climbed (a boulder, a tree).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("../lune/harness")(process.args[1])
local floorsOf = require("./floors")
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
	-- Whether low rocks out in the open are stood on (Ledges), or walled off as every other rock is.
	HasLedges: boolean?,
}

local MAPS: { [string]: TMade } = {
	FossilDig = {
		Folder = "Map1",
		-- Its Baseplate is under an opaque sea: left out.
		Backdrop = { "Water" },
		Origin = { 492, -554 },
		Spawn = { -62, 70 },
		Dress = require("./dress/FossilDig"),
		HasLedges = true,
	},
	SpiderCave = {
		Folder = "Map2",
		Backdrop = {},
		Origin = { 484, -22 },
		Spawn = { 60, -40 },
		Dress = require("./dress/SpiderCave"),
		HasLedges = true,
	},
}

local CELL = ArenaCore.CELL_SIZE
-- How high the walls and caps stand.
local TOP = 220
-- What a player gets up by a jump, with room to spare (CharacterJumpHeight is 7.2).
local CLIMB = 8.5
-- Open floor this far every way from the middle of a place something lands on.
local PLACE_ROOM = 9
-- The low rocks (HasLedges). One this much over the floor beside it, or less, may be stood on.
local LEDGE = 5.6
-- It is where the crowd comes from this many of 16 sides (stands.luau), out in the open. One by a wall is part of the wall:
-- hit from half the sides, a player there had it easier than on any floor (the user: "being on top of something close to a
-- wall makes less enemies can target you"). Shut whole when MOSTLY of its bare top is not so; else a strip under TIGHT is.
local SIDES, TIGHT = 11, 8
local MOSTLY = 0.4
-- The horde walks onto a rock this wide both ways, with more than this many studs of its top bare; it goes round the rest.
local WIDE, ROOMY = 4.5, 40
-- What a jump gets a player onto, with room to spare; and the bare studs from which a rock's wall is worth telling of.
local FELT, SHELF = 7.4, 40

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
if process.env.SENT == "1" then
	map.Name ..= "Backup"
	fs.writeFile(process.args[3], roblox.serializeModel({ map }))
	print(`{map.Name}: {#island:GetDescendants()} parts and all, as sent`)
	return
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

-- What is stood on.
local ground: { any } = {}
for _, root in floorsOf.Grounds(map) do
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then table.insert(ground, part) end
	end
end

-- Every solid part by the cells it may cover.
local bins: { [string]: { any } } = {}
local reachCells = 0
for _, part in ground do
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
			-- + 0: a part from -1 starts at math.ceil(-0.5), which is -0, and `{-0}` is "-0": every cell on the axis had
			-- no floor, and an invisible wall stood along it.
			local key = `{x + 0},{z + 0}`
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
		for _, solid in bins[`{x + 0},{z + 0}`] or {} do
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
-- The floors a crowd walks: there and back, and wide enough.
local crowded: { [number]: boolean } = {}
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
	crowded = seen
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

	for _, part in ground do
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
		-- The highest floor beside it that it stands over.
		local beside = -math.huge
		for bx = math.floor((at.X - reach - 12) / 16), math.floor((at.X + reach + 12) / 16) do
			for bz = math.floor((at.Z - reach - 12) / 16), math.floor((at.Z + reach + 12) / 16) do
				for _, floor in walkedOver[bx * 4096 + bz] or {} do
					isNear = true
					local away = Vector3.new(floor[1] - at.X, 0, floor[3] - at.Z)
					if
						floor[2] <= top - 0.5
						and math.abs(away:Dot(a[1])) < a[2] / 2 + 4
						and math.abs(away:Dot(b[1])) < b[2] / 2 + 4
					then
						beside = math.max(beside, floor[2])
					end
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
				Over = top - beside,
				IsLaid = floorsOf.IsLaid(part.Name),
				IsShut = true,
			})
		end
	end
end
local function isOver(shape: any, x: number, z: number, room: number): boolean
	local away = Vector3.new(x - shape.At.X, 0, z - shape.At.Z)
	return math.abs(away:Dot(shape.A)) <= shape.HalfA + room and math.abs(away:Dot(shape.B)) <= shape.HalfB + room
end
-- The cells whose middle `shape` is under, or within `room` of being.
local function cellsOver(shape: any, room: number): { number }
	local reach = math.sqrt(shape.HalfA ^ 2 + shape.HalfB ^ 2)
	local cells = {}
	for x = math.ceil((shape.At.X - reach) / CELL), math.floor((shape.At.X + reach) / CELL) do
		for z = math.ceil((shape.At.Z - reach) / CELL), math.floor((shape.At.Z + reach) / CELL) do
			if isOver(shape, x * CELL, z * CELL, room) then table.insert(cells, cellOf(x, z)) end
		end
	end
	return cells
end
-- One inside another's says nothing new: `list` without those.
local function outermost(list: { any }): { any }
	table.sort(list, function(a, b)
		return a.HalfA * a.HalfB > b.HalfA * b.HalfB
	end)
	local kept = {}
	for _, shape in list do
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
	return kept
end
-- Every one, and those nothing covers.
local rocks = shapes
shapes = outermost(table.clone(rocks))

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

-- A box nobody sees and nothing touches, but bodies and shots.
local function unseen(parent: any, name: string, size: any, frame: any): any
	local box = Instance.new("Part")
	box.Name = name
	box.Size = size
	box.CFrame = frame
	box.Anchored = true
	box.Transparency = 1
	box.CanTouch = false
	box.CastShadow = false
	box.Parent = parent
	return box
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
		unseen(
			folder,
			if folderName == "Caps" then "Cap" else "Barrier",
			Vector3.new(x1 - x0, TOP - box[5], z1 - z0),
			CFrame.new((x0 + x1) / 2, (TOP + box[5]) / 2, (z0 + z1) / 2)
		)
	end
	return #boxes
end

-- Where the map has something land (places.luau), a squad stands and the horde comes: open floor, PLACE_ROOM round it.
do
	local folder = map:FindFirstChild("Places")
	for _, place in if folder then folder:GetChildren() else {} do
		local at = place.WorldPivotData.Position
		local shut = 0
		for x = math.ceil((at.X - PLACE_ROOM) / CELL), math.floor((at.X + PLACE_ROOM) / CELL) do
			for z = math.ceil((at.Z - PLACE_ROOM) / CELL), math.floor((at.Z + PLACE_ROOM) / CELL) do
				if not open[cellOf(x, z)] then
					shut += 1
				end
			end
		end
		if shut > 0 then print(`PLACE SHUT: {shut} cells round {place.Name} at {at.X}, {at.Z} are not open floor`) end
	end
end

local walls = fill(closed, "Blockers")
local caps = fill(climbed, "Caps")

-- The borders: a wall over each rock that is shut, from its top up. In Blockers, not Caps: the bake sees no floor on top.
local borders: { any } = {}
local function layBorders()
	for _, one in borders do
		one:Destroy()
	end
	table.clear(borders)
	local shut = {}
	for _, rock in rocks do
		-- A buried one's wall would come up through the rock over it, which may be walked on.
		if rock.IsShut and not rock.IsBuried then table.insert(shut, rock) end
	end
	for _, rock in outermost(shut) do
		if rock.Top > TOP - 2 then continue end
		local up = Vector3.new(0, 1, 0)
		local middle = Vector3.new(rock.At.X, (TOP + rock.Top) / 2, rock.At.Z)
		table.insert(
			borders,
			unseen(
				map:FindFirstChild("Blockers"),
				"Border",
				Vector3.new(rock.HalfA * 2, TOP - rock.Top, rock.HalfB * 2),
				CFrame.fromMatrix(middle, rock.A, up, rock.A:Cross(up))
			)
		)
	end
end

-- The low rocks: a wall over one a player could step or hop onto is felt as a wall in the air (the user, 2026-12-23). So the
-- crowd walks onto each it can step up and has room on; the rest (a boulder, a stalagmite's steps) are Ledges, gone round,
-- with a blow from the floor beside to reach who is up there; and what is out of a blow's reach, or by a wall, is shut: the
-- rock whole when that is most of its top, else those studs alone (the edges, below).
local function openLowRocks()
	local ledges = Instance.new("Folder")
	ledges.Name = "Ledges"
	ledges.Parent = map

	-- By cell: the tops of small rocks, half steps the horde snagged on, never its floor.
	local small: { [number]: { number } } = {}
	local function add(to: { [number]: { number } }, cell: number, top: number)
		to[cell] = to[cell] or {}
		table.insert(to[cell], top)
	end
	local function isAmong(heights: { number }?, height: number): boolean
		for _, one in heights or {} do
			if math.abs(one - height) < 0.1 then return true end
		end
		return false
	end
	for _, rock in rocks do
		rock.IsShut = rock.Over > LEDGE
		rock.Cells = cellsOver(rock, 0)
		-- The studs of its top that nothing stands on.
		local bare = 0
		for _, cell in rock.Cells do
			if (tops[cell] or math.huge) <= rock.Top + 0.1 then
				bare += CELL * CELL
			end
		end
		rock.IsBuried = bare == 0
		rock.Bare = math.max(bare, CELL * CELL)
		if rock.IsLaid or (math.min(rock.HalfA, rock.HalfB) * 2 >= WIDE and bare > ROOMY) then continue end
		for _, cell in rock.Cells do
			add(small, cell, rock.Top)
		end
	end

	-- What the last look at the map found (stands.luau); nil before the first.
	local found
	local function walkedAt(cell: number): { number }
		return found.WalkedAt((cell % WIDTH - REACH) * CELL, (cell // WIDTH - REACH) * CELL)
	end

	-- Lays the Ledges over the low rocks' tops the crowd does not walk; `isAll`: over every floor it does not get to, too. One
	-- left under a player's feet is where the crowd would be sent, and none would come.
	local function layLedges(isAll: boolean)
		local lows: { [number]: { number } } = {}
		local isWalled: { [number]: boolean } = {}
		for _, rock in rocks do
			for _, cell in rock.Cells do
				if not rock.IsShut then
					add(lows, cell, rock.Top)
				elseif not rock.IsBuried then
					isWalled[cell] = true
				end
			end
		end
		-- The top of the Ledge over `cell`: its highest floor the crowd does not walk; nil for none.
		local function topOver(cell: number): number?
			-- A wall hides what is under it already.
			if isWalled[cell] then return nil end
			local first, last = nodesOf(cell)
			local top: number?
			for node = first, last do
				local height = heightOf(node)
				local isWalked = open[cell] ~= nil
					and crowded[node]
					and not isAmong(small[cell], height)
					and (not found or isAmong(walkedAt(cell), height))
				if isWalked then continue end
				top = height
				break
			end
			if not top or isAmong(lows[cell], top) then return top end
			if not isAll or closed[cell] then return nil end
			-- It would hide a floor that is walked, under it.
			for _, height in walkedAt(cell) do
				if height < top then return nil end
			end
			return top
		end

		ledges:ClearAllChildren()
		for z = -REACH, REACH do
			-- A box a run of cells along X.
			local from, top = nil :: number?, nil :: number?
			for x = -REACH, REACH + 1 do
				local here = if x <= REACH then topOver(cellOf(x, z)) else nil
				if here == top then continue end
				if from and top then
					local long = (x - 1 - from) * CELL
					local box = unseen(
						ledges,
						"Ledge",
						Vector3.new(long + 1, 1, 1),
						CFrame.new(from * CELL + long / 2, top - 0.5, z * CELL)
					)
					box.CanCollide = false
					box.CanQuery = false
				end
				from, top = x, here
			end
		end
	end

	-- Each rock with most of its top out of reach, or by a wall, is shut, until there is none: one shut may have been what the
	-- crowd came to another by.
	for round = 1, 10 do
		layBorders()
		layLedges(false)
		found = stands(H, map, made.Spawn[1], made.Spawn[2], 0, SIDES)
		local out: { [any]: number } = {}
		for _, spot in found.Safe do
			for _, rock in rocks do
				if rock.IsShut or math.abs(rock.Top - spot[2]) > 0.3 then continue end
				if isOver(rock, spot[1], spot[3], 0.3) then out[rock] = (out[rock] or 0) + 1 end
			end
		end
		local shut = 0
		for rock, count in out do
			if count / rock.Bare < MOSTLY then continue end
			-- Over a part of it the crowd walks, and its wall would stand across that: its studs alone, then.
			local isWalked = false
			for _, cell in cellsOver(rock, 0.3) do
				for _, height in walkedAt(cell) do
					if height > rock.Top - 0.05 then isWalked = true end
				end
			end
			if isWalked then continue end
			rock.IsShut = true
			rock.Out = count
			shut += 1
		end
		print(`low rocks, round {round}: {#found.Safe} studs out of reach or by a wall, {shut} rocks shut for it`)
		if shut == 0 then break end
	end
	layLedges(true)

	local count = 0
	for _, rock in rocks do
		if not rock.IsShut then
			count += 1
			continue
		end
		-- A dress lets it down to a step for all, or raises it to the wall it is.
		if rock.Over > FELT or rock.Bare < SHELF then continue end
		print(
			string.format(
				"  WALLED LOW: top %.1f, %.1f over the floor, %.1f x %.1f studs at %.1f, %.1f, %d studs bare, %d out of reach",
				rock.Top,
				rock.Over,
				rock.HalfA * 2,
				rock.HalfB * 2,
				rock.At.X,
				rock.At.Z,
				rock.Bare,
				rock.Out or rock.Bare
			)
		)
	end
	print(`{count} of {#rocks} rocks open, {#ledges:GetChildren()} Ledges`)
end

if made.HasLedges then
	openLowRocks()
else
	layBorders()
end
print(`{#borders} borders of a part's own shape`)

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
	local least = if made.HasLedges then TIGHT else nil
	for _ = 1, 8 do
		local found = stands(H, map, made.Spawn[1], made.Spawn[2], 0, least)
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
			-- A little in from the studs it shuts, or it stands out past the rock into the way beside it.
			unseen(
				folder,
				"Edge",
				Vector3.new(x1 - x0 + 0.4, roof - spot[2], z1 - z0 + 0.4),
				CFrame.new((x0 + x1) / 2, (roof + spot[2]) / 2, (z0 + z1) / 2)
			)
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
	local left = stands(H, map, made.Spawn[1], made.Spawn[2], 0, least)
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
