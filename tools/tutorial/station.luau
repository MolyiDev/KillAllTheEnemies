-- The tutorial's station set: the bridge the commander hears Bravo go dark on, and the last pod they leave in, as one
-- room on one axis (PlanTutorial.md section 2, shots 3 to 5; Maps.md section 19). A raised deck under the big screen,
-- three steps down to the drop floor, Bravo's four empty hatches either side of the lane, and the last pod at its end
-- before a window. Built in the lobby's own kit (its stud, greys, neon and hatches): after the tutorial the player lands there.
--
--   lune run tools/tutorial/station.luau <out.rbxm> [--local <assets dir>]     "z-fights: 0, loose: 0" or it does not ship
--
-- `--local` points the stud at its file in the dir, for ror (research/LobbyAssets: it is private to the universe).
--
-- Room space: the origin is the deck's floor under the desk's middle; the screen is at -Z, the pods at +Z, the drop floor
-- at y -2.4. The code that plays the room finds pieces by name:
--   Origin; Screen.Face, Screen.Frame*; Sides.SquadsFace / DigFace; Desk.* (Edge1..3, Key*, Mug, Slate, SlateGlow,
--   Lid (the whole top over the dent), Dent*, Wing*Face); Racks.Rack1..4 (Rim, Conduit, SignFrame, Sign, Lamp,
--   LampLight, LeafLeft / LeafRight, and Wall: the cornice's light over it); Last (Rim, LeafLeft, LeafRight,
--   Halo*, Header, Key, Well); Lane.Run1..8 and Step1..3 (lit one after another toward the pod); Lines (Blue and Cream);
--   Beacons.Beacon1..4 (Lamp); Fill.
--
-- The lobby's way of building, measured off its PLAY hall (Maps.md section 19): a light is never a bar on a wall, it sits
-- in a pocket with bevelled edges, its face just under the panel's (`pocket`); a screen has a bevelled bezel (`surround`);
-- walls have a heavy foot and a sloped cornice with cream light in its face; flags hang clear of the wall from a pole.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local kit = require("../maps/kit")
local zfight = require("../maps/zfight")

local Instance, Vector3, CFrame, Color3, Enum =
	roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local V = Vector3.new

-- The plaza's stud and palette (Maps.md section 9).
local STUD = "7447638591"
local INK = {}
for name, hex in
	{
		Wall = "5b5d69",
		Dark = "3e4048",
		Panel = "4b4c56",
		PanelLight = "787a8a",
		Flag = "004890",
		Pole = "a3a2a5",
		Plate = "63667a",
		Pillar = "5b5d69",
		Trim = "63667a",
		Floor = "767a93",
		Deck = "767a93",
		Lane = "4a6296",
		Ceiling = "5b5d69",
		Leaf = "4b4c56",
		Black = "14161e",
		Metal = "8a8fa6",
		Hazard = "f0b428",
		Blue = "5978ce",
		Green = "6db665",
		Cream = "b0ae92",
		-- Lit, not alight: a key as bright as a line of neon hides the desk.
		KeyLight = "3f8496",
		Cyan = "3fa9be",
		Red = "ff322c",
		Mug = "e2e2dc",
		Glass = "9cc8ff",
	}
do
	INK[name] = Color3.fromHex(hex)
end

-- The room's faces: half its width, the screen's wall, the deck's edge, the far wall, the ceiling, the drop floor.
local WIDE, SCREEN, EDGE, FAR, TOP, FLOOR = 24, -18, 8, 78, 22, -2.4
-- Half a hatch (a pod's folded legs reach 5.26), the racks' middles, the last one's.
local HATCH = 6
local RACKS = { { -14, 40 }, { 14, 40 }, { -14, 22 }, { 14, 22 } }
local LAST = 58
-- The room is four bays of one length between five pairs of pillars, and whatever stands in a bay stands in its middle: the
-- side windows over the desk, Bravo's two pairs of hatches, the last pod between its flags (the user's: "I like symmetry").
local PILLARS = { -5, 13, 31, 49, 67 }
local BAYS = { 4, 22, 40, 58 }
-- From a bay's middle to its pillars' faces.
local BAY = 7.4
-- The lane's half width, where it starts (the steps' foot) and ends (the last hatch's rim).
local LANE, LANE_FROM, LANE_TO = 4, 12, 52
local LINE = 0.3
-- The side windows over the deck and the far one.
local SIDE_WINDOW = { Z0 = -2.4, Z1 = 10.4, Y0 = 2.5, Y1 = 14.8 }
local FAR_WINDOW = { X = 12, Y0 = 1, Y1 = 17 }
local DESK_TOP = 2.35
-- Where the fist lands, and half the dent's hole.
local DENT, DENT_X, DENT_Z = V(0.75, DESK_TOP, -6.3), 1, 0.8

local args = process.args
local out = args[1]
assert(out, "usage: station.luau <out.rbxm> [--local <assets dir>]")
local assets = if args[2] == "--local" then args[3] else nil
local studId = if assets then `file://{assets}/{STUD}` else `rbxassetid://{STUD}`

type TLook = {
	Studs: string?,
	Tile: number?,
	Material: any?,
	Clear: number?,
	Shadow: boolean?,
	Shape: any?,
	Class: string?,
	-- The axes its studs are counted in (the room's when left out; a panel's own for a turned one).
	Base: any?,
}

local room = Instance.new("Model")
room.Name = "Station"

local function group(name: string, parent: any?): any
	local made = Instance.new("Model")
	made.Name = name
	made.Parent = parent or room
	return made
end

-- Where a face's studs start, along the face's own two axes, as the engine counts them: from its top left corner (Top:
-- from +X, +Z). With every piece offset by it, studs run on across any cut in one plane.
local function studStart(face: string, at: any, half: any): (number, number)
	if face == "Top" then return -(at.X + half.X), -(at.Z + half.Z) end
	if face == "Bottom" then return at.X - half.X, -(at.Z + half.Z) end
	local down = -(at.Y + half.Y)
	if face == "Front" then return -(at.X + half.X), down end
	if face == "Back" then return at.X - half.X, down end
	if face == "Right" then return -(at.Z + half.Z), down end
	return at.Z - half.Z, down
end

local function piece(parent: any, name: string, size: any, at: any, ink: string, look: TLook?): any
	local how: TLook = look or {}
	local made = Instance.new(how.Class or "Part")
	made.Name = name
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = how.Shadow == true
	made.Size = size
	made.CFrame = at
	made.Color = INK[ink]
	made.Material = how.Material or Enum.Material.SmoothPlastic
	made.Transparency = how.Clear or 0
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	if how.Shape then made.Shape = how.Shape end
	for face in string.gmatch(how.Studs or "", "%a+") do
		local stud = Instance.new("Texture")
		stud.Name = "Stud"
		stud.Texture = studId
		stud.Face = (Enum.NormalId :: any)[face]
		local tile = how.Tile or 2
		stud.StudsPerTileU, stud.StudsPerTileV = tile, tile
		local middle = if how.Base then how.Base:PointToObjectSpace(at.Position) else at.Position
		local u, v = studStart(face, middle, size / 2)
		stud.OffsetStudsU, stud.OffsetStudsV = u % tile, v % tile
		stud.Parent = made
	end
	made.Parent = parent
	return made
end

-- By its corners.
local function box(parent: any, name: string, low: any, high: any, ink: string, look: TLook?): any
	return piece(parent, name, high - low, CFrame.new((low + high) / 2), ink, look)
end

local function neon(parent: any, name: string, low: any, high: any, ink: string): any
	return box(parent, name, low, high, ink, { Material = Enum.Material.Neon })
end

local function neonAt(parent: any, name: string, size: any, at: any, ink: string): any
	return piece(parent, name, size, at, ink, { Material = Enum.Material.Neon })
end

local function light(parent: any, name: string, class: string, props: { [string]: any })
	local made = Instance.new(class)
	made.Name = name
	made.Shadows = false
	for key, value in props do
		made[key] = value
	end
	made.Parent = parent
	return made
end

-- Four neon bars round a rectangle in `frame`'s own plane (x across, y up, its -Z the way it faces): the uprights run
-- the whole height and the others stop at them, so the corners are square and no two pieces share a face.
local function ring(
	parent: any,
	name: string,
	frame: any,
	wide: number,
	tall: number,
	bar: number,
	deep: number,
	ink: string
)
	for _, side in { -1, 1 } do
		neonAt(parent, name, V(bar, tall, deep), frame * CFrame.new(side * (wide - bar) / 2, 0, 0), ink)
		neonAt(parent, name, V(wide - bar * 2, bar, deep), frame * CFrame.new(0, side * (tall - bar) / 2, 0), ink)
	end
end

-- The slope along an edge: a wedge with its upright side rising along `up` at its `back`, `length` long, `deep` high and
-- `wide` out. `at` is the middle of its box.
local function slope(
	parent: any,
	name: string,
	at: any,
	up: any,
	back: any,
	length: number,
	deep: number,
	wide: number,
	ink: string
)
	return piece(
		parent,
		name,
		V(length, deep, wide),
		CFrame.fromMatrix(at, up:Cross(back), up, back),
		ink,
		{ Class = "WedgePart" }
	)
end

-- A frame standing `deep` on `frame`'s plane (its -Z the way it faces) round a hole of `wide` by `tall`: its bars as wide as
-- `bars` says (left, right, low, high), the hole's edges bevelled by `bevel`.
local function surround(
	parent: any,
	name: string,
	frame: any,
	wide: number,
	tall: number,
	bars: { number },
	deep: number,
	bevel: number,
	ink: string,
	studs: string?
)
	local look = { Studs = studs, Base = frame }
	local function bar(x0: number, x1: number, y0: number, y1: number)
		if x1 - x0 < 0.01 or y1 - y0 < 0.01 then return end
		piece(
			parent,
			name,
			V(x1 - x0, y1 - y0, deep),
			frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, -deep / 2),
			ink,
			look
		)
	end
	local x, y = wide / 2, tall / 2
	bar(-x - bars[1], -x, -y - bars[3], y + bars[4])
	bar(x, x + bars[2], -y - bars[3], y + bars[4])
	bar(-x, x, -y - bars[3], -y)
	bar(-x, x, y, y + bars[4])
	if bevel <= 0 then return end
	local front = -frame.ZVector
	for _, side in { -1, 1 } do
		slope(
			parent,
			"Bevel",
			(frame * CFrame.new(side * (x - bevel / 2), 0, -deep / 2)).Position,
			front,
			frame.XVector * side,
			tall,
			deep,
			bevel,
			ink
		)
		slope(
			parent,
			"Bevel",
			(frame * CFrame.new(0, side * (y - bevel / 2), -deep / 2)).Position,
			front,
			frame.YVector * side,
			wide,
			deep,
			bevel,
			ink
		)
	end
end

-- The lobby's light: a panel of `wide` by `tall` standing on `frame`'s plane, a pocket through it, and in the pocket a light
-- of `lit` ({ width, height }) whose face is just under the panel's. Returns the light.
local POCKET = { Deep = 0.32, Bevel = 0.26, Room = 0.3, Under = 0.06 }
local function pocket(
	panels: any,
	parent: any,
	name: string,
	frame: any,
	wide: number,
	tall: number,
	lit: { number },
	ink: string,
	panel: string
)
	local edge = (POCKET.Bevel + POCKET.Room) * 2
	local holeX, holeY = lit[1] + edge, lit[2] + edge
	local x, y = (wide - holeX) / 2, (tall - holeY) / 2
	surround(panels, "Panel", frame, holeX, holeY, { x, x, y, y }, POCKET.Deep, POCKET.Bevel, panel, "Front")
	local thick = POCKET.Deep - POCKET.Under
	return neonAt(parent, name, V(lit[1], lit[2], thick), frame * CFrame.new(0, 0, -thick / 2), ink)
end

local origin = piece(room, "Origin", V(1, 1, 1), CFrame.new(), "Black", { Clear = 1 })
room.PrimaryPart = origin

----------------------------------------------------------------------------------------------------------------------
-- The floors: the deck, its steps, the drop floor cut round its five hatches. Every edge is on an even stud, so the
-- studs run on from piece to piece.
----------------------------------------------------------------------------------------------------------------------
local shell = group("Shell")
local lines = group("Lines")
local lane = group("Lane")

box(shell, "Deck", V(-WIDE, FLOOR - 1, SCREEN - 2), V(WIDE, 0, EDGE), "Deck", { Studs = "Top Back", Shadow = true })
-- Two treads: three rises of 0.8 from the drop floor, half the width of the aisle between the racks.
for index, z in { EDGE, EDGE + 2 } do
	local top = -0.8 * index
	box(shell, "Tread", V(-8, FLOOR, z), V(8, top, z + 2), "Deck", { Studs = "Top Back", Shadow = true })
end
-- A line of light under each nosing, lit in turn as the signal runs down to the pod.
for index = 1, 3 do
	local top, z = -0.8 * (index - 1), EDGE + (index - 1) * 2
	neon(lane, `Step{index}`, V(-8, top - 0.26, z), V(8, top - 0.08, z + 0.08), "Blue")
end
-- A low wall along the deck's edge either side of the steps, its cap lit, and the steps' own cheeks.
for _, side in { -1, 1 } do
	local x0, x1 = math.min(side * 8, side * 9), math.max(side * 8, side * 9)
	box(
		shell,
		"Cheek",
		V(x0, FLOOR, EDGE),
		V(x1, 0.6, LANE_FROM + 1),
		"Pillar",
		{ Studs = "Left Right Back Top", Tile = 1 }
	)
	local r0, r1 = math.min(side * 8, side * WIDE), math.max(side * 8, side * WIDE)
	box(shell, "Rail", V(r0, 0, EDGE - 1), V(r1, 1.2, EDGE), "Pillar", { Studs = "Front Back", Tile = 1 })
	box(shell, "RailCap", V(r0, 1.2, EDGE - 1.15), V(r1, 1.45, EDGE + 0.15), "Trim")
	neon(lines, "Blue", V(r0, 1.0, EDGE), V(r1, 1.12, EDGE + 0.1), "Blue")
end

local CELL = 2
local cells = {}
for cx = -WIDE / CELL, WIDE / CELL - 1 do
	cells[cx] = {}
	for cz = EDGE / CELL, FAR / CELL - 1 do
		local x, z = cx * CELL + 1, cz * CELL + 1
		local isHole = math.abs(x) < HATCH and math.abs(z - LAST) < HATCH
		for _, spot in RACKS do
			isHole = isHole or (math.abs(x - spot[1]) < HATCH and math.abs(z - spot[2]) < HATCH)
		end
		if isHole then continue end
		-- A darker plate round each pair of hatches, as the hall's floor has under its pads.
		local isPlate = math.abs(x) > 6 and math.abs(x) < 22 and z > 14 and z < 48
		cells[cx][cz] = if math.abs(x) < LANE
				and z > LANE_FROM
				and z < LANE_TO
			then "Lane"
			elseif isPlate then "Plate"
			else "Floor"
	end
end
kit.Sweep(cells, -WIDE / CELL, WIDE / CELL - 1, EDGE / CELL, FAR / CELL - 1, function(ink, x0, x1, z0, z1)
	box(
		shell,
		ink,
		V(x0 * CELL, FLOOR - 1, z0 * CELL),
		V((x1 + 1) * CELL, FLOOR, (z1 + 1) * CELL),
		ink,
		{ Studs = "Top", Shadow = true }
	)
end)

-- The lane's edges, in runs: the light that says somebody is alive goes down them to the pod.
local RUNS = 8
local long = (LANE_TO - LINE - LANE_FROM) / RUNS
for index = 1, RUNS do
	local z = LANE_FROM + (index - 1) * long
	for _, side in { -1, 1 } do
		neon(
			lane,
			`Run{index}`,
			V(side * LANE - LINE / 2, FLOOR, z),
			V(side * LANE + LINE / 2, FLOOR + 0.08, z + long),
			"Blue"
		)
	end
end

----------------------------------------------------------------------------------------------------------------------
-- The hatches, the lobby's bays' (Maps.md section 15): two leaves hinged along their outer edges, a line round the hole.
-- `left` is the way across them.
----------------------------------------------------------------------------------------------------------------------
local function hatch(parent: any, x: number, z: number, ink: string)
	for _, side in { -1, 1 } do
		local name = if side < 0 then "LeafLeft" else "LeafRight"
		local x0, x1 = math.min(x, x + side * HATCH), math.max(x, x + side * HATCH)
		box(
			parent,
			name,
			V(x0, FLOOR - 0.3, z - HATCH),
			V(x1, FLOOR, z + HATCH),
			"Leaf",
			{ Studs = "Top Bottom", Shadow = true }
		)
		-- The rim lies on the floor outside the hole: the long sides run past the corners, the others stop at them.
		local edge = x + side * (HATCH + LINE / 2)
		neon(
			parent,
			"Rim",
			V(edge - LINE / 2, FLOOR, z - HATCH - LINE),
			V(edge + LINE / 2, FLOOR + 0.08, z + HATCH + LINE),
			ink
		)
		local across = z + side * (HATCH + LINE / 2)
		neon(parent, "Rim", V(x - HATCH, FLOOR, across - LINE / 2), V(x + HATCH, FLOOR + 0.08, across + LINE / 2), ink)
	end
end

-- A hole's own walls, seen as it opens.
local function chute(parent: any, x: number, z: number)
	local wall, deep = 0.6, 5
	for _, side in { -1, 1 } do
		local a, b = x + side * HATCH, x + side * (HATCH + wall)
		box(
			parent,
			"Chute",
			V(math.min(a, b), FLOOR - 1 - deep, z - HATCH - wall),
			V(math.max(a, b), FLOOR - 1, z + HATCH + wall),
			"Dark",
			{ Studs = "Left Right" }
		)
		a, b = z + side * HATCH, z + side * (HATCH + wall)
		box(
			parent,
			"Chute",
			V(x - HATCH, FLOOR - 1 - deep, math.min(a, b)),
			V(x + HATCH, FLOOR - 1, math.max(a, b)),
			"Dark",
			{ Studs = "Front Back" }
		)
	end
	-- A line of light round its lip, on the walls' own faces.
	for _, side in { -1, 1 } do
		local a, b = x + side * HATCH, x + side * (HATCH - 0.1)
		neon(
			parent,
			"Well",
			V(math.min(a, b), FLOOR - 2.2, z - HATCH),
			V(math.max(a, b), FLOOR - 1.9, z + HATCH),
			"Blue"
		)
		a, b = z + side * HATCH, z + side * (HATCH - 0.1)
		neon(
			parent,
			"Well",
			V(x - HATCH + 0.1, FLOOR - 2.2, math.min(a, b)),
			V(x + HATCH - 0.1, FLOOR - 1.9, math.max(a, b)),
			"Blue"
		)
	end
end

-- A frame on the ceiling, looking down: its x along the room's.
local function ceilingAt(x: number, z: number): any
	return CFrame.fromMatrix(V(x, TOP, z), V(1, 0, 0), V(0, 0, -1), V(0, 1, 0))
end

local panels = group("Panels")
-- A lamp in the ceiling: cream, in a pocket.
local function lamp(parent: any, name: string, x: number, z: number, wide: number, deep: number)
	return pocket(panels, parent, name, ceilingAt(x, z), wide + 2.4, deep + 2.2, { wide, deep }, "Cream", "Panel")
end

-- The walls' foot: how high, and how far it stands out; the cornice: how far out, and where its slope comes down to.
-- (The foot's top is on a stud's edge.)
local FOOT, FOOT_OUT = 0, 0.5
local CORNICE = { Out = 2.6, Low = 16.8, High = 20 }

local racks = group("Racks")
for index, spot in RACKS do
	local x, z = spot[1], spot[2]
	local side = math.sign(x)
	local rack = group(`Rack{index}`, racks)
	hatch(rack, x, z, "Green")
	-- Closed for good, and nothing seen through the seam.
	box(rack, "Pan", V(x - HATCH, FLOOR - 1, z - HATCH), V(x + HATCH, FLOOR - 0.3, z + HATCH), "Black")
	-- Its own light: from the rim over the floor, up a duct on the wall to the sign, one line.
	local rim, wall = x + side * (HATCH + LINE), side * WIDE
	local sign = { Y = 6.4, Tall = 5.8, Wide = 10.4 }
	local bezel = 0.5
	local face = wall - side * 0.7
	local foot = sign.Y - sign.Tall / 2 - 0.55 - bezel
	box(
		panels,
		"Duct",
		V(math.min(wall, face), FLOOR, z - 0.9),
		V(math.max(wall, face), foot, z + 0.9),
		"Panel",
		{ Studs = "Left Right Front Back", Tile = 1 }
	)
	neon(
		rack,
		"Conduit",
		V(math.min(rim, face), FLOOR, z - LINE / 2),
		V(math.max(rim, face), FLOOR + 0.08, z + LINE / 2),
		"Green"
	)
	neon(
		rack,
		"Conduit",
		V(math.min(face, face - side * 0.12), FLOOR + 0.08, z - LINE / 2),
		V(math.max(face, face - side * 0.12), foot, z + LINE / 2),
		"Green"
	)
	-- Over the bezel's edge and down into the light round the name.
	local ringFoot = sign.Y - sign.Tall / 2 - 0.3
	neon(
		rack,
		"Conduit",
		V(math.min(wall - side * 0.4, wall - side * 0.97), foot, z - LINE / 2),
		V(math.max(wall - side * 0.4, wall - side * 0.97), ringFoot, z + LINE / 2),
		"Green"
	)
	-- The sign: a bevelled bezel, the light round it inside, the name deeper still.
	local at = CFrame.lookAt(V(wall, sign.Y, z), V(0, sign.Y, z))
	surround(
		panels,
		"Bezel",
		at,
		sign.Wide + 1.1,
		sign.Tall + 1.1,
		{ bezel, bezel, bezel, bezel },
		0.85,
		0.2,
		"Panel",
		"Front"
	)
	piece(rack, "Sign", V(sign.Wide, sign.Tall, 0.2), at * CFrame.new(0, 0, -0.1), "Black")
	ring(rack, "SignFrame", at * CFrame.new(0, 0, -0.2), sign.Wide + 0.6, sign.Tall + 0.6, 0.3, 0.4, "Green")
	lamp(rack, "Lamp", x, z, 5.6, 1.6)
	local bulb = piece(rack, "LampLight", V(0.4, 0.4, 0.4), CFrame.new(x, TOP - 1.2, z), "Black", { Clear = 1 })
	light(
		bulb,
		"Spot",
		"SpotLight",
		{ Face = Enum.NormalId.Bottom, Angle = 84, Range = 34, Brightness = 1.1, Color = Color3.fromRGB(246, 248, 255) }
	)
end

local last = group("Last")
hatch(last, 0, LAST, "Blue")
chute(last, 0, LAST)
-- Over the last pod, a square of light in a dark tray, as wide as the pod.
-- It is a frame of light sunk between a heavy edge and a plate.
surround(panels, "Panel", ceilingAt(0, LAST), 10, 10, { 1.4, 1.4, 1.4, 1.4 }, 1.1, 0.3, "PanelLight", "Front")
box(last, "Tray", V(-5, TOP - 0.3, LAST - 5), V(5, TOP, LAST + 5), "Dark", { Studs = "Bottom" })
for _, side in { -1, 1 } do
	neon(last, "Halo", V(side * 4 - 0.35, TOP - 0.6, LAST - 4.35), V(side * 4 + 0.35, TOP - 0.3, LAST + 4.35), "Cream")
	neon(last, "Halo", V(-3.65, TOP - 0.6, LAST + side * 4 - 0.35), V(3.65, TOP - 0.3, LAST + side * 4 + 0.35), "Cream")
end
local keyFrom, keyTo = V(3, 15, LAST - 15), V(0, 2.2, LAST - 1)
local keyLamp = piece(last, "Key", V(0.4, 0.4, 0.4), CFrame.lookAt(keyFrom, keyTo), "Black", { Clear = 1 })
light(keyLamp, "Spot", "SpotLight", {
	Face = Enum.NormalId.Front,
	Angle = 44,
	Range = 34,
	Brightness = 0,
	Color = Color3.fromRGB(255, 244, 226),
	Shadows = true,
})
-- The planet's light up the hole, as it opens.
local wellAt = piece(last, "WellLight", V(0.4, 0.4, 0.4), CFrame.new(0, FLOOR - 4, LAST), "Black", { Clear = 1 })
light(
	wellAt,
	"Spot",
	"SpotLight",
	{ Face = Enum.NormalId.Top, Angle = 110, Range = 40, Brightness = 0, Color = Color3.fromRGB(120, 190, 255) }
)

----------------------------------------------------------------------------------------------------------------------
-- The walls. The screen's end and the far end narrow in, so the room is a hull and never a box.
----------------------------------------------------------------------------------------------------------------------
local LOW = FLOOR - 1
-- A wall from one floor point to another, `deep` thick behind its face; its Front looks into the room.
local function wallBetween(name: string, from: any, to: any, low: number, high: number, studs: string): any
	local middle = (from + to) / 2
	local along = to - from
	local face = V(-along.Z, 0, along.X).Unit
	-- Into the room, whichever way round it was given.
	local inward = V(0, 0, 28) - middle
	if face:Dot(inward) < 0 then face = -face end
	local at = V(middle.X, (low + high) / 2, middle.Z)
	local frame = CFrame.lookAt(at, at + face)
	piece(
		shell,
		name,
		V(along.Magnitude, high - low, 2),
		frame * CFrame.new(0, 0, 1),
		"Wall",
		{ Studs = studs, Base = frame, Shadow = true }
	)
	return frame
end

-- What stands on a wall: `frame` on its face (its x along it), heights in the room's.
local function onWall(frame: any, along: number, y: number): any
	return frame * CFrame.new(along, y - frame.Y, 0)
end

-- Its foot: a course standing out of it, its top edge bevelled.
local function foot(frame: any, from: number, to: number)
	local length, middle = to - from, (from + to) / 2
	piece(
		shell,
		"Foot",
		V(length, FOOT - FLOOR, FOOT_OUT),
		onWall(frame, middle, (FOOT + FLOOR) / 2) * CFrame.new(0, 0, -FOOT_OUT / 2),
		"Panel",
		{ Studs = "Front Left Right", Base = frame }
	)
	local edge = onWall(frame, middle, FOOT + FOOT_OUT / 2) * CFrame.new(0, 0, -FOOT_OUT / 2)
	slope(shell, "Foot", edge.Position, V(0, 1, 0), frame.ZVector, length, FOOT_OUT, FOOT_OUT, "Panel")
end

-- Its cornice: out over the room, then down a slope back to the wall.
local function cornice(frame: any, from: number, to: number)
	local length, middle = to - from, (from + to) / 2
	local out_, low, high = CORNICE.Out, CORNICE.Low, CORNICE.High
	piece(
		shell,
		"Cornice",
		V(length, TOP - high, out_),
		onWall(frame, middle, (TOP + high) / 2) * CFrame.new(0, 0, -out_ / 2),
		"Panel",
		{ Studs = "Front", Base = frame }
	)
	slope(
		shell,
		"Cornice",
		(onWall(frame, middle, (high + low) / 2) * CFrame.new(0, 0, -out_ / 2)).Position,
		V(0, -1, 0),
		frame.ZVector,
		length,
		high - low,
		out_,
		"Panel"
	)
	piece(
		shell,
		"Belt",
		V(length, 1, 0.3),
		onWall(frame, middle, low - 0.5) * CFrame.new(0, 0, -0.15),
		"PanelLight",
		{ Studs = "Front", Tile = 1, Base = frame }
	)
end

-- The cream light in the cornice's slope, from `from` to `to` along the wall.
local function corniceLight(parent: any, name: string, frame: any, from: number, to: number)
	local out_, drop = CORNICE.Out, CORNICE.High - CORNICE.Low
	local at = (onWall(frame, (from + to) / 2, (CORNICE.High + CORNICE.Low) / 2) * CFrame.new(0, 0, -out_ / 2)).Position
	local back = (frame.ZVector * drop + V(0, 1, 0) * out_).Unit
	local across = frame.XVector
	pocket(
		panels,
		parent,
		name,
		CFrame.fromMatrix(at, across, back:Cross(across), back),
		to - from,
		2.6,
		{ to - from - 3, 0.8 },
		"Cream",
		"Panel"
	)
end

-- A flag on a pole, clear of the wall, its foot cut on a slant with its long side toward `lean`; a line of light round it
-- set in from its edge.
local FLAG_OUT = 1.3
local function flag(frame: any, along: number, top: number, wide: number, long_: number, lean: number)
	local at = onWall(frame, along, top) * CFrame.new(0, 0, -FLAG_OUT)
	-- The straight part ends on a stud's edge: the slant is a piece of its own, and a stud across the two is broken.
	local short, thick = math.round((long_ - wide * 0.75) / 2) * 2, 0.08
	local hung = group("Flag", panels)
	piece(
		hung,
		"Cloth",
		V(wide, short, thick),
		at * CFrame.new(0, -short / 2, 0),
		"Flag",
		{ Studs = "Front Back", Base = at }
	)
	-- The slant: a wedge whose flat face is the cloth's.
	local fall = long_ - short
	local middle = (at * CFrame.new(0, -short - fall / 2, 0)).Position
	local up, over = -at.YVector, at.XVector * lean
	local tail = piece(
		hung,
		"Cloth",
		V(thick, fall, wide),
		CFrame.fromMatrix(middle, up:Cross(over), up, over),
		"Flag",
		{ Class = "WedgePart" }
	)
	for _, face in { "Left", "Right" } do
		local stud = hung.Cloth.Stud:Clone()
		stud.Face = (Enum.NormalId :: any)[face]
		-- Upside down, its studs are counted up from the flag's tip.
		stud.OffsetStudsU, stud.OffsetStudsV = -wide / 2 % 2, -long_ % 2
		stud.Parent = tail
	end
	local inset, bar, deep = 0.35, 0.16, 0.06
	local x, front = wide / 2 - inset, -thick / 2 - deep / 2
	local function line(x0: number, y0: number, x1: number, y1: number)
		local from, to = V(x0, y0, front), V(x1, y1, front)
		local way = (to - from).Unit
		neonAt(
			lines,
			"Blue",
			V((to - from).Magnitude, bar, deep),
			at * CFrame.fromMatrix((from + to) / 2, way, V(-way.Y, way.X, 0), V(0, 0, 1)),
			"Blue"
		)
	end
	-- Where the slant's line crosses each side's: as far in from the cut as the others are from their edges.
	local slant = fall / wide
	local rise = inset * math.sqrt(1 + slant * slant)
	local function cutAt(px: number): number
		return -short - slant * (px * lean + wide / 2) + rise
	end
	local shortY, longY = cutAt(-lean * x), cutAt(lean * x)
	line(-x - bar / 2, -inset, x + bar / 2, -inset)
	line(-lean * x, -inset - bar / 2, -lean * x, shortY)
	line(lean * x, -inset - bar / 2, lean * x, longY)
	local ease = V(2 * x, math.abs(longY - shortY), 0).Unit * bar * 0.3
	line(-lean * (x - ease.X), shortY - ease.Y, lean * (x - ease.X), longY + ease.Y)
	-- The pole, and an arm to the wall at each end.
	piece(
		hung,
		"Pole",
		V(wide + 1.4, 0.36, 0.36),
		at * CFrame.new(0, 0.1, 0),
		"Pole",
		{ Shape = Enum.PartType.Cylinder }
	)
	for _, side in { -1, 1 } do
		piece(hung, "Arm", V(0.24, 0.24, FLAG_OUT), at * CFrame.new(side * (wide / 2 + 0.4), 0.1, FLAG_OUT / 2), "Pole")
	end
end

box(shell, "ScreenWall", V(-19, -0.5, SCREEN - 1.9), V(19, TOP, SCREEN), "Wall", { Studs = "Back", Shadow = true })
local wings = {}
for _, side in { -1, 1 } do
	wings[side] = wallBetween("WingWall", V(side * WIDE, 0, PILLARS[1]), V(side * 17.3, 0, SCREEN), 0, TOP, "Front")
	local window = SIDE_WINDOW
	local face = if side < 0 then "Right" else "Left"
	local x0, x1 = math.min(side * WIDE, side * (WIDE + 2)), math.max(side * WIDE, side * (WIDE + 2))
	local function wall(z0: number, z1: number, y0: number, y1: number, also: string)
		box(shell, "SideWall", V(x0, y0, z0), V(x1, y1, z1), "Wall", { Studs = `{face} {also}`, Shadow = true })
	end
	wall(-8, window.Z0, LOW, TOP, "Back")
	wall(window.Z1, FAR - 8, LOW, TOP, "Front")
	wall(window.Z0, window.Z1, LOW, window.Y0, "Top")
	wall(window.Z0, window.Z1, window.Y1, TOP, "Bottom")

	-- The wall's frame: its x runs along the room, `z(...)` a place down the room on it.
	local frame = CFrame.lookAt(V(side * WIDE, 0, 0), V(0, 0, 0))
	local function z(place: number): number
		return place * frame.XVector.Z
	end
	local function span(from: number, to: number): (number, number)
		local a, b = z(from), z(to)
		return math.min(a, b), math.max(a, b)
	end

	-- The window: a heavy frame round it, the light inside the opening, the glass behind.
	local middle, high = (window.Z0 + window.Z1) / 2, (window.Y0 + window.Y1) / 2
	local wide, tall = window.Z1 - window.Z0, window.Y1 - window.Y0
	local look = onWall(frame, z(middle), high)
	surround(panels, "Panel", look, wide, tall, { 0.9, 0.9, 0.9, 0.9 }, 0.6, 0, "Panel", "Front")
	ring(lines, "Blue", look * CFrame.new(0, 0, 0.4), wide, tall, 0.35, 0.3, "Blue")
	piece(shell, "Glass", V(wide, tall, 0.2), look * CFrame.new(0, 0, 1), "Glass", { Clear = 0.93 })

	foot(frame, span(EDGE, PILLARS[5] + 1.4))
	cornice(frame, span(-10.1, 71.3))
	for bay, middle_ in BAYS do
		-- A pair of hatches' own light over them; the desk's and the last pod's are the room's.
		local rack = if bay == 2
			then racks:FindFirstChild(if side < 0 then "Rack3" else "Rack4")
			elseif bay == 3 then racks:FindFirstChild(if side < 0 then "Rack1" else "Rack2")
			else nil
		corniceLight(rack or lines, if rack then "Wall" else "Cream", frame, span(middle_ - BAY, middle_ + BAY))
	end

	-- A tall blue light up each pillar, in the pale grey.
	for _, place in PILLARS do
		local a, b = side * WIDE, side * (WIDE - 1.4)
		box(
			shell,
			"Pilaster",
			V(math.min(a, b), FLOOR, place - 1.6),
			V(math.max(a, b), TOP, place + 1.6),
			"Panel",
			{ Studs = "Left Right Front Back" }
		)
		local at = onWall(frame, z(place), 8.4) * CFrame.new(0, 0, -1.4)
		pocket(panels, lines, "Blue", at, 3.2, 11, { 0.9, 8.6 }, "Blue", "PanelLight")
	end
	flag(frame, z(LAST), 15.2, 7, 12.6, z(1))

	-- The corners by the far window, a flag on each, its long side away from the pod.
	local corner =
		wallBetween("CornerWall", V(side * WIDE, 0, FAR - 10), V(side * 16, 0, FAR), FLOOR - 0.5, TOP, "Front")
	foot(corner, -6.6, 6.6)
	flag(corner, 0, 17.4, 6.4, 14.6, if (corner.XVector.X > 0) == (side > 0) then 1 else -1)
end
for _, place in PILLARS do
	box(
		shell,
		"Truss",
		V(-WIDE, TOP - 1.6, place - 0.9),
		V(WIDE, TOP, place + 0.9),
		"Panel",
		{ Studs = "Front Back Bottom", Tile = 1 }
	)
end

local far = FAR_WINDOW
box(shell, "FarWall", V(-18, LOW, FAR), V(-far.X, TOP, FAR + 2), "Wall", { Studs = "Front Right", Shadow = true })
box(shell, "FarWall", V(far.X, LOW, FAR), V(18, TOP, FAR + 2), "Wall", { Studs = "Front Left", Shadow = true })
box(shell, "FarWall", V(-far.X, LOW, FAR), V(far.X, far.Y0, FAR + 2), "Wall", { Studs = "Front Top", Shadow = true })
box(shell, "FarWall", V(-far.X, far.Y1, FAR), V(far.X, TOP, FAR + 2), "Wall", { Studs = "Front Bottom", Shadow = true })
box(shell, "Glass", V(-far.X, far.Y0, FAR + 0.9), V(far.X, far.Y1, FAR + 1.1), "Glass", { Clear = 0.93 })
for _, x in { -4, 4 } do
	box(shell, "Mullion", V(x - 0.4, far.Y0, FAR + 0.75), V(x + 0.4, far.Y1, FAR + 1.5), "Dark")
end
local farAt = CFrame.lookAt(V(0, (far.Y0 + far.Y1) / 2, FAR), V(0, (far.Y0 + far.Y1) / 2, 0))
surround(panels, "Panel", farAt, far.X * 2, far.Y1 - far.Y0, { 1.2, 1.2, 0.8, 0.6 }, 0.7, 0, "Panel", "Front")
ring(lines, "Blue", farAt * CFrame.new(0, 0, 0.4), far.X * 2, far.Y1 - far.Y0, 0.5, 0.3, "Blue")
-- What the last pod is for, over the window, on a band of its own.
local header = CFrame.lookAt(V(0, 19.6, FAR), V(0, 19.6, 0))
surround(panels, "Bezel", header, 14.4, 2.6, { 2, 2, 0.5, 0.6 }, 0.9, 0.2, "PanelLight", "Front")
piece(last, "Header", V(14.4, 2.6, 0.3), header * CFrame.new(0, 0, -0.15), "Black")

box(
	shell,
	"Ceiling",
	V(-WIDE - 2, TOP, SCREEN - 2),
	V(WIDE + 2, TOP + 1, FAR + 2),
	"Ceiling",
	{ Studs = "Bottom", Shadow = true }
)
-- Blue lights down the ceiling between the trusses, in the pale grey, from over the desk to the last pod's own.
for _, x in { -8.2, 8.2 } do
	for _, middle in BAYS do
		pocket(panels, lines, "Blue", ceilingAt(x, middle), 3.2, BAY * 2, { 0.9, BAY * 2 - 3 }, "Blue", "PanelLight")
	end
end
for _, x in { -14, 14 } do
	lamp(lines, "Cream", x, BAYS[1], 5.6, 1.6)
end

-- The lobby's own planters, lifted from its dressing room, at the steps' foot and under the far window.
do
	local source = roblox.deserializeModel(
		fs.readFile(if assets then args[4] else "Assets/models/Lobby/DressingRoom/DressingRoom.rbxm")
	)[1]
	local pot = source.Planters.Planter
	local base = pot.Plane.CFrame.Position - V(0, pot.Plane.Size.Y / 2, 0)
	local kept = group("Planters")
	for _, at in { V(-11.2, FLOOR, 9.9), V(11.2, FLOOR, 9.9), V(-14.2, FLOOR, FAR - 2.4), V(14.2, FLOOR, FAR - 2.4) } do
		local copy = pot:Clone()
		for _, item in copy:GetDescendants() do
			if item:IsA("BasePart") then
				item.CFrame = item.CFrame - base + at
				item.CanCollide, item.CanQuery, item.CanTouch, item.CastShadow, item.Anchored =
					false, false, false, false, true
			elseif item:IsA("Attachment") or item:IsA("Light") then
				item:Destroy()
			end
		end
		copy.Parent = kept
	end
end

----------------------------------------------------------------------------------------------------------------------
-- The big screen, set in a frame of its own light, and the two beside it on the wings.
----------------------------------------------------------------------------------------------------------------------
local screen = group("Screen")
local screenAt = CFrame.new(0, 10, -15.7) * CFrame.Angles(-0.08, 0, 0)
-- Narrower than the wall between the wings, so the side screens stand clear of it from anywhere up the room.
piece(screen, "Case", V(30.4, 14.6, 0.5), screenAt * CFrame.new(0, 0, -0.6), "Black")
surround(
	panels,
	"Bezel",
	screenAt * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, 0.35),
	29,
	13.4,
	{ 1, 1, 0.8, 0.8 },
	1.15,
	0.3,
	"Panel",
	"Front"
)
piece(screen, "Arm", V(22, 8, 1.6), CFrame.new(0, 9.6, -17.3), "Dark")
-- Its Front faces the room.
piece(screen, "Face", V(27, 11.6, 0.3), screenAt * CFrame.Angles(0, math.pi, 0), "Black")
ring(screen, "Frame", screenAt * CFrame.Angles(0, math.pi, 0), 28.4, 12.8, 0.35, 0.34, "Cyan")
-- A lip under it, studded, that the light catches.
box(screen, "Lip", V(-19, 1.4, SCREEN), V(19, 2.4, SCREEN + 1.8), "Pillar", { Studs = "Top Back", Tile = 1 })
neon(screen, "Frame", V(-15, 1.2, SCREEN + 1.5), V(15, 1.4, SCREEN + 1.7), "Cyan")

local sides = group("Sides")
for side, name in { [-1] = "SquadsFace", [1] = "DigFace" } do
	local frame = wings[side]
	-- Clear of the pillar it starts behind.
	local at = frame * CFrame.new(-0.9 * math.sign(frame.XVector.Z), -2, 0)
	surround(panels, "Bezel", at, 10, 7, { 0.7, 0.7, 0.7, 0.7 }, 0.9, 0.2, "Panel", "Front")
	piece(sides, "Case", V(10, 7, 0.1), at * CFrame.new(0, 0, -0.05), "Black")
	piece(sides, name, V(9, 6, 0.2), at * CFrame.new(0, 0, -0.2), "Black")
	ring(sides, "Frame", at * CFrame.new(0, 0, -0.25), 9.8, 6.8, 0.25, 0.3, "Cyan")
end

----------------------------------------------------------------------------------------------------------------------
-- The desk: a slab the length of the commander's reach, two wings turned in to them, the keys, the slate, the mug. The
-- top is cut where the fist lands: the Lid fills it until then, the Dent is the pit under it.
----------------------------------------------------------------------------------------------------------------------
local desk = group("Desk")
local THICK = 0.5
local slab = { Studs = "Top", Tile = 1, Shadow = true }
local FRONT, BACK = -5.3, -9.9
local dx0, dx1 = DENT.X - DENT_X, DENT.X + DENT_X
local dz0, dz1 = DENT.Z - DENT_Z, DENT.Z + DENT_Z
for _, cut in
	{
		{ -8.5, dx0, BACK, FRONT },
		{ dx1, 8.5, BACK, FRONT },
		{ dx0, dx1, BACK, dz0 },
		{ dx0, dx1, dz1, FRONT },
	}
do
	box(desk, "Slab", V(cut[1], DESK_TOP - THICK, cut[3]), V(cut[2], DESK_TOP, cut[4]), "Metal", slab)
end
box(desk, "Lid", V(dx0, DESK_TOP - THICK, dz0), V(dx1, DESK_TOP, dz1), "Metal", slab)
-- The pit: four plates falling from the hole's edges to its middle. The highest of them at any point is the pit's own
-- surface, so they may cross underneath. Hidden (clear) until the fist lands.
local SINK = 0.26
for _, side in { -1, 1 } do
	local tilt = math.atan(SINK / DENT_X)
	piece(
		desk,
		"Dent",
		V(DENT_X * 2 / math.cos(tilt), 0.1, DENT_Z * 2),
		CFrame.new(DENT.X + side * DENT_X, DESK_TOP, DENT.Z)
			* CFrame.Angles(0, 0, side * tilt)
			* CFrame.new(-side * DENT_X / math.cos(tilt), -0.05, 0),
		"Trim",
		{ Clear = 1 }
	)
	tilt = math.atan(SINK / DENT_Z)
	piece(
		desk,
		"Dent",
		V(DENT_X * 2, 0.1, DENT_Z * 2 / math.cos(tilt)),
		CFrame.new(DENT.X, DESK_TOP, DENT.Z + side * DENT_Z)
			* CFrame.Angles(-side * tilt, 0, 0)
			* CFrame.new(0, -0.05, -side * DENT_Z / math.cos(tilt)),
		"Pillar",
		{ Clear = 1 }
	)
end
-- Its legs, its apron and the light along its front edge, in three: the middle one goes out with the blow.
for _, x in { -6.6, 6.6 } do
	box(
		desk,
		"Leg",
		V(x - 1.5, 0, -9.6),
		V(x + 1.5, DESK_TOP - THICK, -5.9),
		"Dark",
		{ Studs = "Back Left Right", Tile = 1, Shadow = true }
	)
end
box(desk, "Apron", V(-5.1, 0.3, -9.6), V(5.1, DESK_TOP - THICK, -9.3), "Dark", { Studs = "Front Back", Tile = 1 })
for index, span in { { -8.5, -2.4 }, { -2.4, 3.6 }, { 3.6, 8.5 } } do
	neon(desk, `Edge{index}`, V(span[1], DESK_TOP - 0.36, FRONT), V(span[2], DESK_TOP - 0.2, FRONT + 0.1), "Cyan")
end
-- The wings, a hair lower than the slab they run under.
for side, name in { [-1] = "WingLeftFace", [1] = "WingRightFace" } do
	local at = CFrame.new(side * 8, DESK_TOP - 0.12, -7.6)
		* CFrame.Angles(0, -side * 0.56, 0)
		* CFrame.new(side * 3.6, 0, 0)
	piece(desk, "Wing", V(7.2, 0.34, 4), at * CFrame.new(0, -0.17, 0), "Metal", slab)
	piece(
		desk,
		"Leg",
		V(3, DESK_TOP - 0.46, 3.2),
		at * CFrame.new(side * 1.2, -0.34 - (DESK_TOP - 0.46) / 2, 0),
		"Dark",
		{ Studs = "Back Left Right", Tile = 1, Shadow = true }
	)
	neonAt(desk, "Edge", V(7.2, 0.16, 0.1), at * CFrame.new(0, -0.16, 2.05), "Cyan")
	-- Its own small screen, leant back.
	local lean = at * CFrame.new(side * 0.6, 1.15, -0.9) * CFrame.Angles(-0.42, 0, 0)
	piece(desk, "WingCase", V(5.4, 2.6, 0.36), lean, "Black", { Shadow = true })
	piece(desk, name, V(5, 2.2, 0.1), lean * CFrame.new(0, 0, 0.2) * CFrame.Angles(0, math.pi, 0), "Black")
	piece(desk, "WingFoot", V(1.4, 0.5, 1), at * CFrame.new(side * 0.6, 0.2, -1.1), "Dark")
end
-- The keys, one row in a tray at the back of the slab: two rows read as one smear from as low as the lens goes.
box(desk, "Tray", V(-4.6, DESK_TOP, -9.5), V(4.6, DESK_TOP + 0.14, -8.4), "Dark")
for index = 0, 9 do
	local x = -4.05 + index * 0.9
	box(desk, "Key", V(x - 0.31, DESK_TOP + 0.14, -9.26), V(x + 0.31, DESK_TOP + 0.3, -8.64), "KeyLight")
end
local slate = CFrame.new(-5.8, DESK_TOP + 0.07, -6.7) * CFrame.Angles(0, 0.3, 0)
piece(desk, "Slate", V(2.2, 0.14, 1.5), slate, "Black")
neonAt(desk, "SlateGlow", V(1.9, 0.04, 1.2), slate * CFrame.new(0, 0.08, 0), "KeyLight")
local mug = CFrame.new(-3.7, DESK_TOP + 0.45, -7.4)
piece(
	desk,
	"Mug",
	V(0.9, 0.74, 0.74),
	mug * CFrame.Angles(0, 0, math.pi / 2),
	"Mug",
	{ Shape = Enum.PartType.Cylinder }
)
piece(desk, "MugHandle", V(0.14, 0.5, 0.36), mug * CFrame.Angles(0, 0.7, 0) * CFrame.new(0, 0, 0.5), "Mug")

----------------------------------------------------------------------------------------------------------------------
-- The alarm's beacons, under the trusses and over the screen's ends, and the one soft light on the deck.
----------------------------------------------------------------------------------------------------------------------
local beacons = group("Beacons")
for index, at in { V(-11, TOP, -12), V(11, TOP, -12), V(-11, TOP - 1.6, 49), V(11, TOP - 1.6, 49) } do
	local beacon = group(`Beacon{index}`, beacons)
	box(beacon, "Base", at + V(-0.9, -0.4, -0.9), at + V(0.9, 0, 0.9), "Dark")
	local bulb = box(beacon, "Lamp", at + V(-0.55, -1.4, -0.55), at + V(0.55, -0.4, 0.55), "Red")
	light(bulb, "Glow", "PointLight", { Color = INK.Red, Brightness = 0, Range = 30 })
	local turner = piece(beacon, "Turner", V(0.3, 0.3, 0.3), CFrame.new(at - V(0, 0.9, 0)), "Black", { Clear = 1 })
	for _, face in { "Front", "Back" } do
		light(
			turner,
			face,
			"SpotLight",
			{ Face = (Enum.NormalId :: any)[face], Angle = 62, Range = 56, Brightness = 0, Color = INK.Red }
		)
	end
end
local fill = piece(room, "Fill", V(0.3, 0.3, 0.3), CFrame.new(-4, 8, 3), "Black", { Clear = 1 })
light(fill, "Glow", "PointLight", { Color = Color3.fromRGB(130, 170, 230), Brightness = 0.5, Range = 26 })
local glow = piece(room, "ScreenGlow", V(0.3, 0.3, 0.3), CFrame.new(0, 9, -13), "Black", { Clear = 1 })
light(glow, "Glow", "PointLight", { Color = Color3.fromRGB(170, 220, 240), Brightness = 0.8, Range = 42 })

----------------------------------------------------------------------------------------------------------------------
-- The checks.
----------------------------------------------------------------------------------------------------------------------
-- It reads a wedge as the whole of its box: a bevel's is inside the panel it edges.
local fights = {}
for _, fight in zfight.Find(room) do
	if fight.A.Part.ClassName ~= "WedgePart" and fight.B.Part.ClassName ~= "WedgePart" then
		table.insert(fights, fight)
	end
end
for index, fight in fights do
	if index > 40 then break end
	print(
		`z-fight: {fight.A.Part.Parent.Name}.{fight.A.Part.Name} / {fight.B.Part.Parent.Name}.{fight.B.Part.Name} at {fight.At} ({string.format(
			"%.2f",
			fight.Area
		)})`
	)
end

-- A drawn piece nothing touches hangs in the air.
local drawn = {}
for _, item in room:GetDescendants() do
	if item:IsA("BasePart") and (item.Transparency < 1 or item.Name == "Dent") then table.insert(drawn, item) end
end
local function reach(part: any): any
	local frame, half = part.CFrame, part.Size / 2
	local r, u, l = frame.RightVector * half.X, frame.UpVector * half.Y, frame.LookVector * half.Z
	return V(
		math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
		math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
		math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
	)
end
local loose = 0
for i, a in drawn do
	local isHeld = false
	local at, half = a.CFrame.Position, reach(a)
	for j, b in drawn do
		if i == j then continue end
		local away, other = b.CFrame.Position - at, reach(b)
		if
			math.abs(away.X) <= half.X + other.X + 0.02
			and math.abs(away.Y) <= half.Y + other.Y + 0.02
			and math.abs(away.Z) <= half.Z + other.Z + 0.02
		then
			isHeld = true
			break
		end
	end
	if not isHeld then
		loose += 1
		print(`loose: {a.Parent.Name}.{a.Name} at {at}`)
	end
end

local counts = {}
for _, item in room:GetDescendants() do
	counts[item.ClassName] = (counts[item.ClassName] or 0) + 1
end
local told = {}
for class, count in counts do
	table.insert(told, `{class} {count}`)
end
table.sort(told)
print(`z-fights: {#fights}, loose: {loose}`)
print(table.concat(told, ", "))
fs.writeFile(out, roblox.serializeModel({ room }))
