-- Readies Matt's fossil dig before tools/maps/build.luau bakes its floor (Maps.md, section 18): the ways a crowd walks
-- (stairs, the pit's steps, the alley behind the mountains shut), the canyon's colours, the edge and the sea.
-- The wave is what is looked at, not the map: nothing is added to the floor enemies walk but a thin green edge.
--
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local kit = require("../kit")

local Instance, Vector3, CFrame, Color3, Enum =
	roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local V = Vector3.new

local RIPPLE = "Assets/models/Maps/FossilDig/ripple.rbxm"
-- The T-Rex's fossil heap (Assets/models/Bosses/TRex/pixel/upload_heap.py): what the bones in the pit are now.
local HEAP_IDS = "Assets/models/Bosses/TRex/pixel/fbx_heap/ids.json"
-- Where it lies: its footprint's middle on the pit's floor, and its turn about up from the uploaded model (whose
-- skull is toward its +Z: the importer turns the FBX half round). Its crystal asleep: a dull grey (fossil_glow.py).
local HEAP = { At = Vector3.new(-3.5, 13.4, 1.5), Yaw = 36, Asleep = Color3.fromRGB(150, 160, 155) }
local CAUSTICS = "rbxassetid://6126332496"
-- The trader robot's stall (PlanMonetization.md section 8): where its pieces stand, written back from Studio by
-- tools/maps/stall.py after the user moves them, and each piece's built model (its foot at the origin, facing -Z).
local STALL = "tools/maps/dress/FossilDig.stall.json"
local STALL_ORDER = {
	"TraderRobot",
	"Counter",
	"CardStand",
	"AbilityStand",
	"Shredder",
	"MythicChest",
	"ChestHole",
	"SellRing",
	"PotionTable",
}
local STALL_MODELS: { [string]: { Path: string, Model: string } } = {
	TraderRobot = { Path = "Assets/models/TraderRobot/trader_robot.rbxm", Model = "TraderRobot" },
	Counter = { Path = "Assets/models/TraderRobot/Stands/stands.rbxm", Model = "Counter" },
	CardStand = { Path = "Assets/models/TraderRobot/Stands/stands.rbxm", Model = "Stand" },
	AbilityStand = { Path = "Assets/models/TraderRobot/Stands/stands.rbxm", Model = "Stand" },
	Shredder = { Path = "Assets/models/TraderRobot/Shredder/shredder.rbxm", Model = "Shredder" },
	PotionTable = { Path = "Assets/models/TraderRobot/PotionTable/table.rbxm", Model = "PotionTable" },
	MythicChest = { Path = "Assets/models/Events/MythicChest/mythic_chest.rbxm", Model = "MythicChest" },
}
-- A piece with no model yet, or none ever (the hole's and the sell ring's marks), is a half-clear box this size.
local STALL_STAND_INS = {
	TraderRobot = V(7, 12, 5),
	Counter = V(23.3, 3.46, 4.3),
	CardStand = V(14.3, 3.46, 4.3),
	AbilityStand = V(14.3, 3.46, 4.3),
	Shredder = V(4.7, 4.2, 5.1),
	MythicChest = V(6, 5, 5),
	ChestHole = V(16, 0.2, 16),
	SellRing = V(9.6, 0.2, 9.6),
}
-- The chest's hole: this many ground cells across (4: the chest's wings are 15.4 studs across as it comes up). What is
-- seen in it is the hole's own model (Assets/models/TraderRobot/ChestHole, StallController's Pieces), shown while a
-- client hides the Lid. With an even count its middle is between two cells (ChestHole's pivot on an odd x and z of 3
-- past a multiple of 4).
local HOLE_CELLS = 4
local stallLayout = serde.decode("json", fs.readFile(STALL))

local INK, part, group, sweep = kit.INK, kit.Part, kit.Group, kit.Sweep
type TLook = kit.TLook

-- The sea's surface, and the plateau's floor.
local SEA = 1.4
local FLOOR = 22
-- The decks' floor: over every end of Matt's own, which are buried in them.
local DECK = 46.8
-- How deep the ground and the rock go: under the seabed's first step.
local BOTTOM = -8

-- The same map every build.
local seed = 7
local function roll(low: number, high: number): number
	seed = (seed * 48271) % 2147483647
	return low + (high - low) * (seed / 2147483647)
end
local function wave(x: number, z: number, size: number, at: number): number
	return math.noise(x / size + at, z / size - at, at * 1.7)
end

return function(map: any, island: any, backdrop: any)
	local added = Instance.new("Folder")
	added.Name = "Dig"
	added.Parent = island
	-- What stands in the Boulder Run's way and a player's, never a monster's: one invisible box each (ArenaCore's Posts).
	local posts = Instance.new("Folder")
	posts.Name = "Posts"
	posts.Parent = map

	-- His floor is thirty slabs at 21.93, 21.99 and 22.39 with their edges anywhere: the steps between them showed, their
	-- studs did not line up and there were holes to the sea at their corners. Their footprint is kept and laid again below
	-- as one ground. His two ramps (seven crooked slabs each, at 35 degrees) and the pit's loose steps go too.
	local slabs = {}
	local cranes, masts = {}, {}
	for _, piece in island:GetDescendants() do
		if not piece:IsA("BasePart") then continue end
		local hex = piece.Color:ToHex():lower()
		local frame, size = piece.CFrame, piece.Size
		local at = frame.Position
		local isGround = piece.Name == "sand" and frame.UpVector.Y > 0.999
		local top = at.Y + size.Y / 2
		local isInPit = math.abs(at.X + 5) < 50 and math.abs(at.Z - 3) < 42
		if isGround and ((top > 20.9 and top < 22.6) or (isInPit and top > 10 and top < 25)) then
			local isTurned = math.abs(frame.LookVector.X) > 0.5
			table.insert(slabs, {
				X = at.X,
				Z = at.Z,
				HalfX = (if isTurned then size.Z else size.X) / 2,
				HalfZ = (if isTurned then size.X else size.Z) / 2,
				IsSand = hex == "ffae4b",
			})
			piece:Destroy()
		elseif hex == "aa4f38" and piece.Name == "sand" then
			piece:Destroy()
		elseif hex == "7bdf0a" and frame.UpVector.Y < 0.98 then
			piece:Destroy()
		elseif hex == "ffb000" then
			-- A crane stops a body at its mast alone, one plain post: a body fitted in between its bars. What hangs from
			-- it was five floors one over another, more than a column of the bake holds (ArenaCore.MAX_LAYERS), so the
			-- pit's floor under it was no floor: a square no enemy could enter.
			local crane = piece.Parent
			while crane.Parent ~= island do
				crane = crane.Parent
			end
			if not cranes[crane] then
				cranes[crane] = true
				for _, bar in crane:GetDescendants() do
					if not bar:IsA("BasePart") then continue end
					bar.CanCollide = false
					if bar.Name ~= "primary" then continue end
					local foot = bar.CFrame
					table.insert(masts, CFrame.new(0, 32, 0) * foot)
				end
			end
		end
	end
	for _, frame in masts do
		part(posts, "Mast", V(5, 64, 5), frame, "Yellow", { Solid = true, Clear = 1, Shade = false, Flat = true })
	end

	-- His colours.
	local bodies, solids = {}, {}
	for _, piece in island:GetDescendants() do
		if not piece:IsA("BasePart") then continue end
		local hex = piece.Color:ToHex():lower()
		local at, size = piece.CFrame.Position, piece.Size
		local top = at.Y + size.Y / 2
		-- A cactus, a dead tree, a bone, a pebble stops nobody and no shot: a body caught on them, or stood on their tips.
		if
			hex == "1f801d"
			or hex == "aa5500"
			or hex == "e7e7ec"
			or (hex == "aa4f38" and piece.Name ~= "sand")
			or (piece.Name == "terrain" and #piece.Parent:GetChildren() < 3)
		then
			piece.CanCollide = false
			piece.CanQuery = false
		end
		if piece.CanCollide then table.insert(solids, { piece.CFrame, size / 2 }) end
		-- A crane's lattice, a bone, a twig: a shadow caster each, for a shadow nobody looks for.
		if math.min(size.X, size.Y, size.Z) < 1.3 and size.X * size.Y * size.Z < 14 then piece.CastShadow = false end
		local isRock = hex == "ff8c3a" or hex == "da7232" or hex == "a25325"
		if hex == "ffae4b" then
			piece.Color = if top < 23 then INK.Sand else INK.Cap
		elseif hex == "ab5727" then
			piece.Color = INK.DirtDeep
		elseif isRock and top < 23 then
			piece.Color = INK.Dirt
		elseif isRock then
			piece.Color = if hex == "da7232" then INK.Rust else INK.Terracotta
			if size.Y > 7 and piece.CFrame.UpVector.Y > 0.99 then table.insert(bodies, piece) end
		elseif hex == "7bdf0a" then
			piece.Color = INK.Scrub
		elseif hex == "1f801d" then
			piece.Color = INK.Leaf
		elseif hex == "aa4f38" or hex == "aa5500" or hex == "a05f35" then
			piece.Color = INK.WoodDark
		elseif hex == "d5733d" then
			piece.Color = INK.Wood
		elseif hex == "61759c" then
			piece.Color = INK.Rock
		elseif hex == "7891c2" then
			piece.Color = INK.RockLight
		elseif hex == "e7e7ec" then
			piece.Color = INK.Bone
		elseif hex == "ffb000" then
			piece.Color = INK.Yellow
		end
	end

	-- The top of what stands over a point, and the lowest bottom there.
	local bins = {}
	for _, solid in solids do
		local frame, half = solid[1], solid[2]
		local at = frame.Position
		local reachX = math.abs(frame.RightVector.X) * half.X
			+ math.abs(frame.UpVector.X) * half.Y
			+ math.abs(frame.LookVector.X) * half.Z
		local reachZ = math.abs(frame.RightVector.Z) * half.X
			+ math.abs(frame.UpVector.Z) * half.Y
			+ math.abs(frame.LookVector.Z) * half.Z
		for bx = math.floor((at.X - reachX) / 16), math.floor((at.X + reachX) / 16) do
			for bz = math.floor((at.Z - reachZ) / 16), math.floor((at.Z + reachZ) / 16) do
				local key = bx * 4096 + bz
				bins[key] = bins[key] or {}
				table.insert(bins[key], solid)
			end
		end
	end
	local function column(x: number, z: number): (number, number)
		local best, low = -math.huge, math.huge
		for _, solid in bins[math.floor(x / 16) * 4096 + math.floor(z / 16)] or {} do
			local frame, half = solid[1], solid[2]
			local at = frame.Position
			local from, to = -math.huge, math.huge
			for _, axis in { { frame.RightVector, half.X }, { frame.UpVector, half.Y }, { frame.LookVector, half.Z } } do
				local rise = axis[1].Y
				local flat = (x - at.X) * axis[1].X + (z - at.Z) * axis[1].Z
				if math.abs(rise) < 1e-5 then
					if math.abs(flat) > axis[2] then to = -math.huge end
				else
					local a, b = (-axis[2] - flat) / rise, (axis[2] - flat) / rise
					from, to = math.max(from, math.min(a, b)), math.min(to, math.max(a, b))
				end
			end
			if from > to then continue end
			best, low = math.max(best, at.Y + to), math.min(low, at.Y + from)
		end
		return best, low
	end

	-- Clears his small props from where something is to stand.
	local function clear(x: number, z: number, reach: number)
		for _, prop in island:GetDescendants() do
			if not prop:IsA("Model") or not prop.Parent or prop.Name == "bones" then continue end
			-- One inside another model is a boulder of a mountain's own, or a piece of a thing that stays.
			if prop.Parent ~= island and not prop:FindFirstChild("terrain") then continue end
			local sum, count = V(0, 0, 0), 0
			for _, piece in prop:GetDescendants() do
				if piece:IsA("BasePart") then
					sum += piece.CFrame.Position
					count += 1
				end
			end
			if count == 0 or count > 45 then continue end
			local at = sum / count
			if at.Y < 45 and math.sqrt((at.X - x) ^ 2 + (at.Z - z) ^ 2) < reach then prop:Destroy() end
		end
	end

	------------------------------------------------------------------------------------------------------------------
	-- The ways up: one stair to each deck, as wide as a crowd (30 studs), so it is never a neck. A tread is one cell deep
	-- with its edges on odd studs, so every sample falls mid-tread, and a riser is under half of what an enemy steps
	-- (ArenaCore.MAX_STEP). His decks were turned a few degrees (2.5 to the south), so a straight stair met them in a
	-- wedge of nothing: each deck's front is one square block now, his own ends buried in it, and the stair sits flush.
	------------------------------------------------------------------------------------------------------------------
	local ways = group(added, "Ways")
	-- From the deck's edge at `head` down along `down` (1: to +Z, -1: to -Z), between two odd X.
	local function stairs(x0: number, x1: number, head: number, down: number, deck: number)
		local long = math.ceil((deck - FLOOR) / 1.22)
		clear((x0 + x1) / 2, head + down * long, 14)
		clear((x0 + x1) / 2, head + down * long * 2, 12)
		kit.Stairs(ways, FLOOR, x0, x1, head, down, deck)
	end
	-- What shuts a gap between two mountains, built as his cliffs are and down to the seabed: one that stopped at the
	-- floor hung in the air past its edge.
	local function bluff(x0: number, x1: number, z0: number, z1: number, tops: { number })
		local alongX = x1 - x0 > z1 - z0
		local long = if alongX then x1 - x0 else z1 - z0
		for index, top in tops do
			local from = math.floor((index - 1) / #tops * long / 2) * 2
			local to = if index == #tops then long else math.floor(index / #tops * long / 2) * 2
			-- Every other block stands a little back, or the fill reads as one wall.
			local back = if #tops > 1 and index % 2 == 0 then 2 else 0
			local size = if alongX
				then V(to - from, top - BOTTOM, z1 - z0 - back)
				else V(x1 - x0 - back, top - BOTTOM, to - from)
			local middle = if alongX
				then V(x0 + (from + to) / 2, (top + BOTTOM) / 2, (z0 + z1) / 2)
				else V((x0 + x1) / 2, (top + BOTTOM) / 2, z0 + (from + to) / 2)
			local rock = part(
				ways,
				"Rock",
				size,
				CFrame.new(middle),
				if index % 2 == 0 then "Rust" else "Terracotta",
				{ Solid = true }
			)
			table.insert(bodies, rock)
			part(
				ways,
				"Cap",
				V(size.X, 1.2, size.Z),
				CFrame.new(middle.X, top + 0.6, middle.Z),
				"Cap",
				{ Solid = true }
			)
		end
	end
	for _, way in
		{
			{ X0 = -113, X1 = -51, Z0 = -151, Z1 = -125, Head = -125, Down = 1 },
			{ X0 = -83, X1 = -21, Z0 = 135, Z1 = 161, Head = 135, Down = -1 },
		}
	do
		local middle = (way.X0 + way.X1) / 2
		local wide, deep = way.X1 - way.X0, way.Z1 - way.Z0
		table.insert(
			bodies,
			part(
				ways,
				"Deck",
				V(wide, DECK - 1.2 - BOTTOM, deep),
				CFrame.new(middle, (DECK - 1.2 + BOTTOM) / 2, (way.Z0 + way.Z1) / 2),
				"Terracotta",
				{ Solid = true }
			)
		)
		part(
			ways,
			"DeckTop",
			V(wide, 1.2, deep),
			CFrame.new(middle, DECK - 0.6, (way.Z0 + way.Z1) / 2),
			"Cap",
			{ Solid = true }
		)
		stairs(middle - 15, middle + 15, way.Head, way.Down, DECK)
	end

	-- His ledges past each deck's side, a step over it and leading nowhere: a body that came up there stayed there.
	bluff(-129, -113, -151, -137, { 54 })
	bluff(-99, -83, 147, 161, { 54 })

	-- The alley behind the mountains went all the way round the map: whoever stood in it was ten times as far to walk
	-- to as they were. Its ways in are shut, and the rest of it with them (build.luau walls off what is not reached).
	bluff(-217, -181, -153, -143, { 36, 44, 40 })
	bluff(45, 67, -185, -171, { 46, 52 })
	bluff(-111, -81, 149, 159, { 40, 46 })
	bluff(-211, -155, 151, 161, { 30, 38, 34, 42 })

	------------------------------------------------------------------------------------------------------------------
	-- The ground: one field of 4-stud cells, each with one top, laid as few boxes with their edges on odd studs (the bake
	-- samples even ones). Nothing lies ON it, so nothing hangs past it or flickers with it: the scrub where it ends is
	-- its own cells in another colour, the pit its own cells lower down. Every box is a multiple of 4, so studs line up
	-- from one to the next.
	------------------------------------------------------------------------------------------------------------------
	do
		local ground = group(added, "Ground")
		local LOW, HIGH = -62, 58
		local kind: { [number]: { [number]: string } } = {}
		for cx = LOW, HIGH do
			kind[cx] = {}
			for cz = LOW, HIGH do
				local x, z = cx * 4 + 1, cz * 4 + 1
				for _, slab in slabs do
					-- Any of the cell on the slab: the ground may reach a little further, never leave a slit.
					if math.abs(x - slab.X) < slab.HalfX + 1.7 and math.abs(z - slab.Z) < slab.HalfZ + 1.7 then
						local isWhole = math.abs(x - slab.X) < slab.HalfX and math.abs(z - slab.Z) < slab.HalfZ
						if slab.IsSand and (isWhole or kind[cx][cz] ~= "Dirt") then
							kind[cx][cz] = "Sand"
						elseif not kind[cx][cz] then
							-- Bare earth is the dig's alone: a base past its sand anywhere else is the plateau's rim.
							kind[cx][cz] = if math.abs(x + 5) < 75 and math.abs(z - 3) < 70 then "Dirt" else "Sand"
						end
					end
				end
			end
		end
		-- A hole with ground all round it was never meant.
		local outside = {}
		do
			local queue, index = { { LOW - 1, LOW - 1 } }, 1
			outside[(LOW - 1) * 4096 + LOW - 1] = true
			while queue[index] do
				local at = queue[index]
				index += 1
				for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local cx, cz = at[1] + way[1], at[2] + way[2]
					if cx < LOW - 1 or cx > HIGH + 1 or cz < LOW - 1 or cz > HIGH + 1 then continue end
					local key = cx * 4096 + cz
					if outside[key] or (kind[cx] and kind[cx][cz]) then continue end
					outside[key] = true
					table.insert(queue, { cx, cz })
				end
			end
		end
		-- The pit: three steps down all the way round, so what is dropped into is climbed out of on every side.
		local PIT = { X0 = -10, X1 = 7, Z0 = -7, Z1 = 8 }
		local TOPS = { 19.4, 17.4, 15.4 }
		local tops, caps = {}, {}
		for cx = LOW, HIGH do
			tops[cx], caps[cx] = {}, {}
			for cz = LOW, HIGH do
				if not kind[cx][cz] then
					if outside[cx * 4096 + cz] then continue end
					kind[cx][cz] = "Dirt"
				end
				local ring = math.min(cx - PIT.X0, PIT.X1 - cx, cz - PIT.Z0, PIT.Z1 - cz) + 1
				if ring >= 1 then
					tops[cx][cz] = TOPS[ring] or 13.4
					continue
				end
				tops[cx][cz] = FLOOR - 0.6
				if kind[cx][cz] == "Dirt" then continue end
				local near = math.huge
				for dx = -2, 2 do
					for dz = -2, 2 do
						if outside[(cx + dx) * 4096 + cz + dz] then
							near = math.min(near, math.max(math.abs(dx), math.abs(dz)))
						end
					end
				end
				local x, z = cx * 4 + 1, cz * 4 + 1
				local rough = wave(x, z, 11, 4.4)
				local isOpen = column(x, z) < FLOOR + 0.5
				caps[cx][cz] = if isOpen
						and near == 1
						and rough > -0.6
					then if wave(x, z, 14, 8.8) > 0.05 then "Grass" else "Scrub"
					elseif isOpen and near == 2 and rough > 0.22 then "Scrub"
					else "Sand"
			end
		end
		-- The trader robot's chest comes up out of a shaft here (PlanMonetization.md section 8): no ground in its cells,
		-- and a Lid of the floor's own look over it, never taken away (the bake and the server see plain floor: a client
		-- hides it while the chest is out and shows the hole's model in the shaft).
		do
			local at = stallLayout.pieces.ChestHole.at
			-- Its first cell each way: HOLE_CELLS of them about its middle.
			local lowX = math.round((at[1] - 1 - (HOLE_CELLS - 1) * 2) / 4)
			local lowZ = math.round((at[3] - 1 - (HOLE_CELLS - 1) * 2) / 4)
			local top, ink = tops[lowX][lowZ], caps[lowX][lowZ]
			for cx = lowX, lowX + HOLE_CELLS - 1 do
				for cz = lowZ, lowZ + HOLE_CELLS - 1 do
					assert(
						tops[cx][cz] == FLOOR - 0.6,
						`the chest's hole at {at[1]}, {at[3]} is not on the plain floor`
					)
					tops[cx][cz] = nil
					caps[cx][cz] = nil
				end
			end
			local hole = group(added, "StallHole")
			local wide = HOLE_CELLS * 4
			local middle = V(lowX * 4 + 1 + (HOLE_CELLS - 1) * 2, 0, lowZ * 4 + 1 + (HOLE_CELLS - 1) * 2)
			if ink then
				part(hole, "Lid", V(wide, 0.6, wide), CFrame.new(middle.X, FLOOR - 0.3, middle.Z), ink, {
					Solid = true,
					Shade = false,
				})
			else
				part(
					hole,
					"Lid",
					V(wide, 0.6, wide),
					CFrame.new(middle.X, top - 0.3, middle.Z),
					"Dirt",
					{ Solid = true }
				)
			end
		end
		sweep(tops, LOW, HIGH, LOW, HIGH, function(top, x0, x1, z0, z1)
			part(
				ground,
				"Earth",
				V((x1 - x0 + 1) * 4, top - BOTTOM, (z1 - z0 + 1) * 4),
				CFrame.new((x0 + x1) * 2 + 1, (top + BOTTOM) / 2, (z0 + z1) * 2 + 1),
				if top < 18 then "DirtDeep" else "Dirt",
				{ Solid = true }
			)
		end)
		sweep(caps, LOW, HIGH, LOW, HIGH, function(ink, x0, x1, z0, z1)
			part(
				ground,
				"Ground",
				V((x1 - x0 + 1) * 4, 0.6, (z1 - z0 + 1) * 4),
				CFrame.new((x0 + x1) * 2 + 1, FLOOR - 0.3, (z0 + z1) * 2 + 1),
				ink,
				{ Solid = true, Shade = false }
			)
		end)
	end
	-- What lay in the pit lay on its old steps.
	clear(-5, 3, 30)
	clear(-29, -21, 6)
	-- His boulders that stood by a cliff, a stair or on a beach: each left a neck one body wide, and the horde jammed in
	-- it. The one in the open stays, gone round on every side.
	for _, at in
		{
			{ 2, -87 },
			{ -72, -119 },
			{ 84, -38 },
			{ -223, -113 },
			{ -207, -144 },
			{ -202, -10 },
			{ -175, 153 },
			{ -30, -181 },
			{ 36, 107 },
			{ -155, 132 },
		}
	do
		clear(at[1], at[2], 5)
	end

	-- Each dead tree on the floor stops a player and the boulder at its trunk alone (the user's, 2026-12-17: the Boulder
	-- Run had nothing in the open to be lured into), its bark and branches still nothing (Maps.md 5): a box round the
	-- trunk's foot, turned with it, buried a stud so no face meets the ground's and standing out of a jump's reach.
	for _, tree in island:GetDescendants() do
		if tree.Name ~= "dead tree" or not tree:IsA("Model") then continue end
		local trunk, bottom = nil, math.huge
		for _, piece in tree:GetDescendants() do
			if not piece:IsA("BasePart") then continue end
			local frame, half = piece.CFrame, piece.Size / 2
			local reachY = math.abs(frame.RightVector.Y) * half.X
				+ math.abs(frame.UpVector.Y) * half.Y
				+ math.abs(frame.LookVector.Y) * half.Z
			if reachY > 1.5 and frame.Position.Y - reachY < bottom then
				trunk, bottom = piece, frame.Position.Y - reachY
			end
		end
		if not trunk or math.abs(bottom - FLOOR) > 0.5 then continue end
		-- The trunk stands along its own Z: across it are its X and Y.
		local frame, size = trunk.CFrame, trunk.Size
		local right = frame.RightVector
		local at = frame.Position
		part(
			posts,
			"Trunk",
			V(size.X, 13, size.Y),
			CFrame.new(at.X, FLOOR + 5.5, at.Z) * CFrame.Angles(0, math.atan2(-right.Z, right.X), 0),
			"WoodDark",
			{ Solid = true, Clear = 1, Shade = false, Flat = true }
		)
	end

	-- One dark layer low and one high, at the same world height on every cliff.
	local bands = group(added, "Bands")
	for index, body in bodies do
		local frame, size = body.CFrame, body.Size
		local at = frame.Position
		for _, band in { { 30, 3.4 }, { 58, 4.4 } } do
			local from, to = band[1] + (index % 5) * 0.06, band[1] + band[2] + (index % 3) * 0.08
			if from < at.Y - size.Y / 2 + 0.5 or to > at.Y + size.Y / 2 - 2 then continue end
			local proud = 0.4 + index % 9 * 0.04
			part(
				bands,
				"Band",
				V(size.X + proud, to - from, size.Z + proud),
				CFrame.new(0, (from + to) / 2 - at.Y, 0) * frame,
				"Maroon"
			)
		end
	end

	-- His heap in the pit, the thing this map is named for: the T-Rex as his Rebuild starts (the user's, 2026-12-18:
	-- "add the model onto the game map and remove the current one"), so the boss can stand in for it with nothing moving.
	-- Matt's bones go. Two MeshParts out of the uploaded heap (its ids.json: mesh ids, sizes, each part's middle), turned
	-- so it lies wholly on the pit's floor, the skull toward the spawn (searched: no piece in a step; his lowest bone is
	-- the heap's own 0.3 under the floor). It stops no one. The crystal sleeps: the game wakes it (Color, EmissiveStrength).
	for _, prop in island:GetChildren() do
		if prop.Name == "bones" then prop:Destroy() end
	end
	do
		local ids = serde.decode("json", fs.readFile(HEAP_IDS))
		local heap = Instance.new("Model")
		heap.Name = "TRexFossil"
		heap.Parent = added
		local c, s = math.cos(math.rad(HEAP.Yaw)), math.sin(math.rad(HEAP.Yaw))
		local place = CFrame.new(HEAP.At.X, HEAP.At.Y, HEAP.At.Z, c, 0, -s, 0, 1, 0, s, 0, c)
		for _, name in { "Bone", "Crystal" } do
			local info = ids.Parts[name]
			local part = Instance.new("MeshPart") :: any
			part.Name = name
			part.MeshId = info.MeshId
			part.InitialSize = V(info.InitialSize[1], info.InitialSize[2], info.InitialSize[3])
			part.Size = V(info.Size[1], info.Size[2], info.Size[3])
			part.CFrame = place * CFrame.new(info.CFrame[1], info.CFrame[2], info.CFrame[3])
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Material = Enum.Material.SmoothPlastic
			part.Color = Color3.new(1, 1, 1)
			local look = Instance.new("SurfaceAppearance") :: any
			local color = `rbxassetid://{ids.Color.image}`
			look.ColorMapContent = (roblox :: any).Content.fromUri(color)
			look.ColorMap = color
			if name == "Crystal" then
				local glow = `rbxassetid://{ids.Emissive.image}`
				look.EmissiveMaskContent = (roblox :: any).Content.fromUri(glow)
				look.Color = HEAP.Asleep
				look.EmissiveStrength = 0
			end
			look.ResampleMode = Enum.ResamplerMode.Pixelated
			look.Parent = part
			part.Parent = heap
		end
		heap.PrimaryPart = heap:FindFirstChild("Bone")
	end

	-- The trader robot's stall: its pieces in the map's Stall folder, which arenaMap takes out before the bake and
	-- StallService sets up at a rest. Nothing in it is solid, so this build's bake never sees it either.
	do
		local stall = Instance.new("Folder")
		stall.Name = "Stall"
		stall.Parent = map
		for _, name in STALL_ORDER do
			local place = stallLayout.pieces[name]
			if not place then continue end
			local frame = CFrame.new(place.at[1], place.at[2], place.at[3]) * CFrame.Angles(0, math.rad(place.yaw), 0)
			local file = STALL_MODELS[name]
			local piece
			if file and fs.isFile(file.Path) then
				-- A file holds the model, or a folder of several (the stands').
				local root = roblox.deserializeModel(fs.readFile(file.Path))[1]
				piece = if root.Name == file.Model then root else root:FindFirstChild(file.Model)
				assert(piece and piece:IsA("Model"), `{file.Path} holds no model {file.Model}`)
				piece.Name = name
				-- A built model stands about the origin at its foot: carried whole to its place.
				for _, made in piece:GetDescendants() do
					if not made:IsA("BasePart") then continue end
					made.CFrame = frame * made.CFrame
					made.Anchored = true
					made.CanCollide = false
					made.CanQuery = false
					made.CanTouch = false
				end
			else
				local size = STALL_STAND_INS[name]
				piece = Instance.new("Model")
				piece.Name = name
				part(
					piece,
					"StandIn",
					size,
					frame * CFrame.new(0, size.Y / 2, 0),
					"Yellow",
					{ Flat = true, Clear = 0.5 }
				)
			end
			piece.WorldPivotData = frame
			piece.Parent = stall
		end
	end

	------------------------------------------------------------------------------------------------------------------
	-- The sea, Pirate Cove's idea made cheap: ONE clear sheet over a seabed that steps down from the beach, each step
	-- bluer, where that map lays four clear sheets one over another (a phone pays every one over the whole screen).
	------------------------------------------------------------------------------------------------------------------
	for _, old in backdrop:GetChildren() do
		old:Destroy()
	end
	local sea = group(backdrop, "Sea")
	local REACH = 34
	local CELL = 8
	local land = {}
	for x = -REACH, REACH do
		land[x] = {}
		for z = -REACH, REACH do
			-- Sampled a little inside the cell's corners: any land in it makes it shore.
			for _, at in { { 0, 0 }, { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
				local top, low = column(x * CELL + at[1], z * CELL + at[2])
				if top > SEA and low < SEA + 4 then land[x][z] = true end
			end
		end
	end
	local coast = {}
	for x = -REACH + 1, REACH - 1 do
		for z = -REACH + 1, REACH - 1 do
			if land[x][z] and not (land[x + 1][z] and land[x - 1][z] and land[x][z + 1] and land[x][z - 1]) then
				table.insert(coast, { x * CELL, z * CELL })
			end
		end
	end
	local BEDS = { { 14, 0, "Bed1" }, { 38, -3, "Bed2" } }
	local beds = {}
	for x = -REACH, REACH do
		beds[x] = {}
		for z = -REACH, REACH do
			local near = math.huge
			for _, at in coast do
				near = math.min(near, (at[1] - x * CELL) ^ 2 + (at[2] - z * CELL) ^ 2)
			end
			near = math.sqrt(near) * (1 + wave(x, z, 8, 5.5) * 0.6)
			if land[x][z] and near > 14 then continue end
			for index, bed in BEDS do
				if near < bed[1] then
					beds[x][z] = index
					break
				end
			end
		end
	end
	sweep(beds, -REACH, REACH, -REACH, REACH, function(index, x0, x1, z0, z1)
		local bed = BEDS[index]
		part(
			sea,
			"Bed",
			V((x1 - x0 + 1) * CELL, bed[2] + 9, (z1 - z0 + 1) * CELL),
			CFrame.new((x0 + x1) * CELL / 2, (bed[2] - 9) / 2, (z0 + z1) * CELL / 2),
			bed[3]
		)
	end)
	-- One sheet each, drawn twice a part's greatest size by its mesh: four side by side met in a dark line.
	local function spread(name: string, size: any, y: number, ink: string, look: TLook?): any
		local sheet = part(sea, name, size, CFrame.new(0, y, 0), ink, look)
		local mesh = Instance.new("BlockMesh")
		mesh.Scale = V(2, 1, 2)
		mesh.Parent = sheet
		return sheet
	end
	spread("Deep", V(2048, 2, 2048), -9, "Bed3")
	local top = spread(
		"Water",
		V(2048, 0.4, 2048),
		SEA - 0.2,
		"Sea",
		{ Flat = true, Clear = 0.4, Material = Enum.Material.SmoothPlastic }
	)
	local shine = Instance.new("Texture")
	shine.Name = "Shine"
	shine.Texture = CAUSTICS
	shine.Face = Enum.NormalId.Top
	shine.StudsPerTileU = 48
	shine.StudsPerTileV = 48
	shine.Transparency = 0.88
	shine.Parent = top

	-- Six of Pirate Cove's leaning stacks, in this canyon's rock, each with that map's own ripple rings at its foot.
	local ripple = roblox.deserializeModel(fs.readFile(RIPPLE))[1]
	for _, at in
		{
			{ -330, -130, 28, 80 },
			{ -372, 70, 36, 112 },
			{ -300, 210, 24, 64 },
			{ -60, -330, 30, 92 },
			{ 300, -60, 32, 100 },
			{ 60, 350, 30, 84 },
		}
	do
		local x, z, wide, tall = at[1], at[2], at[3], at[4]
		local stack = group(sea, "Stack")
		local turn = roll(0, math.pi)
		local lean = CFrame.Angles(roll(-0.05, 0.05), 0, roll(-0.05, 0.05))
		local frame = CFrame.new(x, -6, z) * CFrame.Angles(0, turn, 0)
		local y = 0
		for index, share in { 0.24, 0.36, 0.4 } do
			local high = (tall + 6) * share
			local across = wide * (1.2 - index * 0.24)
			frame *= lean
			local here = frame * CFrame.new(0, y + high / 2, 0) * CFrame.Angles(0, index * 0.13, 0)
			part(stack, "Rock", V(across, high + 2, across * 0.92), here, if index == 2 then "Terracotta" else "Rust")
			if index > 1 then
				part(
					stack,
					"Band",
					V(across + 0.7, high * 0.16, across * 0.92 + 0.7),
					here * CFrame.new(0, high * 0.1, 0),
					"Maroon"
				)
			end
			part(stack, "Cap", V(across + 1, 1.4, across * 0.92 + 1), here * CFrame.new(0, high / 2 + 1, 0), "Cap")
			y += high
		end
		local holder = part(sea, "Lap", V(1, 0.2, 1), CFrame.new(x, SEA + 0.4, z), "Foam", { Flat = true, Clear = 1 })
		local point = Instance.new("Attachment")
		point.Parent = holder
		local rings = ripple:Clone()
		rings.Size = roblox.NumberSequence.new({
			roblox.NumberSequenceKeypoint.new(0, wide * 0.9),
			roblox.NumberSequenceKeypoint.new(1, wide * 2.1),
		})
		rings.Lifetime = roblox.NumberRange.new(3, 3)
		rings.Rate = 0.7
		rings.Speed = roblox.NumberRange.new(0.05, 0.05)
		rings.Parent = point
	end

	local counts = {}
	for _, root in { added, backdrop } do
		for _, child in root:GetChildren() do
			local count = 0
			for _, piece in child:GetDescendants() do
				if piece:IsA("BasePart") then
					count += 1
				end
			end
			table.insert(counts, `{child.Name} {count}`)
		end
	end
	print("dressed: " .. table.concat(counts, ", "))
end
