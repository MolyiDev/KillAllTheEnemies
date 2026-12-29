-- The lava's field of a map (Assets/effects/core/field/<Map>.json) read ready for use, the same on both sides: which way
-- each box is poured and when its front is where, so that what the client draws hot (coreLava) is what the server burns.
local coreField = {}

-- Fronts run this fast where the next box does not say (studs a second), and a box is never filled quicker or slower than
-- FILL.
local SPEED = 18
-- The great pool, where it breaks out, is filled this fast.
local FIRST_SPEED = 26
-- A front is this share of the box's width as it comes in, and all of it by this share of the way.
local NECK, NECK_BY = 0.3, 0.45
local FILL = NumberRange.new(0.22, 1.1)
-- Two boxes touch when their edges are this near.
local HAIR = 0.05
-- The cells TopAt and LavaAt answer by (the lava's own: every box's edge is on an odd stud), how their two numbers make one
-- key, and how finely a block's top is read into them.
local CELL, PHASE, ROW, STEP = 2, 1, 4096, 0.9
coreField.CELL = CELL
-- A box goes at least this far under its top (a floor's low steps are crossed whole), and this far under a lower neighbour's.
local LEAST_DEEP, UNDER = 1.2, 0.3
-- A shelf's or a bed's box goes this far into the floor under it.
local BED_IN = 0.3
-- The ground of the great pool is heaved up by the last blows from under (coreLava's KNOCKS): when, and how much of its way
-- each does. The blow runs out from the middle at HEAVE_PACE, and each takes HEAVE_SECONDS.
coreField.HEAVES = table.freeze({
	table.freeze({ 1.65, 0.16 }),
	table.freeze({ 2.2, 0.24 }),
	table.freeze({ 2.6, 0.28 }),
	table.freeze({ 2.88, 0.32 }),
})
coreField.HEAVE_PACE = 75
-- When the great pool has fallen back from its crest and lies at rest. What stands this far over it there is a step.
coreField.EBBED = 6.1
-- A later stage's own times are read as this many seconds on; what stood before it, as there from the start.
coreField.LATER = 100
local STEPPED = 0.1
coreField.HEAVES_FROM = 1.65
local HEAVE_SECONDS = 0.3
-- Past its level it swells into a ring, highest RING out and this wide, over the middle too (DOME); then the middle falls in.
local RING, RING_WIDE, RING_UP, DOME_UP = 19, 8, 3.4, 4.6
local SWELLS, SINKS = NumberRange.new(2.55, 3.02), NumberRange.new(3.16, 3.75)
local FALLS_IN, FALL_PULL = 2.98, 230
-- The lava's top over the floor it lies on.
coreField.DEEP = 0.24

export type TBox = {
	X0: number,
	X1: number,
	Z0: number,
	Z1: number,
	Y: number,
	Heat: number,
	-- The front comes in at At and is across after Fill. Way is where it runs to (zero: out of its middle each way).
	At: number,
	Fill: number,
	Way: Vector3,
	-- Of those it breaks out in: filled by one square growing round the origin.
	IsFirst: boolean,
	-- How far under its top it goes: down past the lava a step lower beside it.
	Deep: number,
	-- The floor it lies on: this near under its top, but for a pit it fills (the client finds that one's).
	Floor: number,
	-- How high it comes up before it falls back to Y (the great pool, whose edge is broken steps), and which picture its cooled edge is on.
	Rise: number,
	Picture: number?,
	-- The picture itself, of lava kept from the stage before.
	Image: string?,
	-- And when it is gone, all of it covered.
	Gone: number?,
	-- A river's: what runs down it is its skin (Flow).
	IsRiver: boolean,
	-- The sides of it that are seen; IsStep: over a step down, not a hair over what is beside it.
	Sides: { { Face: Enum.NormalId, IsStep: boolean } }?,
}
-- What is laid in a cell of the floor: its highest top, the lava's own (nil: crust alone), what a mark lies on there where that is not its top, and
-- when it is there.
type TCell = { Top: number, Lava: number?, Mark: number?, At: number }
-- The raised ground round the great pool: a solid box (the server's too), `High` down from its top. Tone 0 and 1: rock, 2: the ground's own.
export type TShelf =
	{ X0: number, X1: number, Z0: number, Z1: number, Y: number, High: number, Tone: number, At: number }
export type TRow = { [string]: any }
-- How the great pool ends (coreLava/Rims, made by Assets/effects/core/lava/rim/layout.py): what the client draws at rest and what of it these answers need.
export type TRim = {
	Level: number,
	Lava: number,
	Proud: number,
	Ground: Vector2,
	Floor: { number },
	Bricks: { { any } },
	Floors: { { number } },
	Gone: { { any } },
	Steps: { { number } },
	Loose: { { any } },
	Tops: { { number } },
	Arms: { { number } },
	Sides: { { any } },
	Crumbs: { number },
	-- The flood's sides that are seen: its row's number, the face.
	Edges: { { any } }?,
	-- The burnt bricks round the last islands: x, y, z, yaw, long, wide, lean, how burnt.
	Broken: { { number } }?,
	-- The great plates' feet: x, y, z, long, along X (1) or Z (0). And their sides that are torn rock: the block's number, the face.
	Feet: { { number } }?,
	Torn: { { any } }?,
}
-- The floor's great plates (a later stage's): blocks that move as one, up out of the ground and over, about the middle of them.
export type TPlate = {
	Rows: { TRow },
	Sizes: { Vector3 },
	Rests: { CFrame },
	-- Its blocks' numbers in the field.
	Numbers: { number },
	Middle: Vector3,
	Axis: Vector3,
	Rock: number,
	At: number,
	-- It stood before this stage.
	IsOld: boolean,
}
export type TField = {
	Origin: Vector3,
	Lava: { TBox },
	Crust: { TRow },
	Falls: { TRow },
	Pools: { TRow },
	Crystals: { TRow },
	Hide: { TRow },
	-- A later stage's: the middle lines its rivers run along, the living crystal's roots over the ground, what falls, what the floor comes apart in, and
	-- what lifts off.
	Rivers: { TRow },
	Arches: { TRow },
	Fall: { TRow },
	Cut: { TRow },
	Flood: { TRow },
	-- The stones to stand behind that come up with a level of it.
	Stones: { TRow },
	-- By the Flood row's number: its sides that stand over a step down.
	Edges: { [number]: { Enum.NormalId } },
	-- The holes in the roof with the living crystal hung in them: the middle of what hangs, when it comes, whether an earlier stage's.
	Holes: { { At: Vector3, When: number, IsOld: boolean } },
	-- The map's sea, where it is lava too.
	Sea: { Middle: Vector3, Top: number, Size: number, At: number }?,
	-- Burnt bricks round the last islands (TRim).
	Broken: { { number } },
	-- Broken bricks in the lava along the edges of what stays dry, up with a level of it.
	Shards: { TRow },
	Plates: { TPlate },
	Lifted: { TRow },
	-- At is when it stands. Bed: what is solid under the pool's lava, never seen (the lava closes it): its floor is what it fills.
	Shelf: { TShelf },
	Bed: { TShelf },
	-- Rock that goes down into the ground whole (Hide's `thing`): from `at` to `gone`, leaning to `turn`.
	Sunk: { TRow },
	-- The clock its last front is across at.
	Full: number,
	-- By cell, what TopAt and LavaAt answer.
	Tops: { [number]: TCell },
}

-- How far along their shared side two boxes touch, and the way from `from` into `to`.
local function touch(from: TBox, to: TBox): (number, Vector3)
	local alongX = math.min(from.X1, to.X1) - math.max(from.X0, to.X0)
	local alongZ = math.min(from.Z1, to.Z1) - math.max(from.Z0, to.Z0)
	if alongX > HAIR and math.abs(alongZ) < HAIR then
		return alongX, if to.Z0 > from.Z0 then Vector3.zAxis else -Vector3.zAxis
	end
	if alongZ > HAIR and math.abs(alongX) < HAIR then
		return alongZ, if to.X0 > from.X0 then Vector3.xAxis else -Vector3.xAxis
	end
	return 0, Vector3.zero
end

-- The boxes near enough to each to touch it, by their numbers, in order: every two of hundreds measured was most of a read.
local function nearOf(boxes: { TBox }, rest: () -> ()): { { number } }
	local near: { { number } } = table.create(#boxes)
	local order: { number } = table.create(#boxes)
	for i in boxes do
		near[i], order[i] = {}, i
	end
	table.sort(order, function(a, b)
		return boxes[a].X0 < boxes[b].X0
	end)
	for a, i in order do
		rest()
		local box, mine = boxes[i], near[i]
		local far, z0, z1 = box.X1 + HAIR, box.Z0 - HAIR, box.Z1 + HAIR
		for b = a + 1, #order do
			local j = order[b]
			local other = boxes[j]
			if other.X0 > far then break end
			if other.Z1 < z0 or other.Z0 > z1 then continue end
			table.insert(mine, j)
			table.insert(near[j], i)
		end
	end
	for _, list in near do
		table.sort(list)
	end
	return near
end

-- The field's origin (one field is in play at a time).
local origin = Vector3.zero

-- How far the square round the origin has to grow to cover `box`.
local function reachOf(box: TBox): number
	return math.max(
		math.abs(box.X0 - origin.X),
		math.abs(box.X1 - origin.X),
		math.abs(box.Z0 - origin.Z),
		math.abs(box.Z1 - origin.Z)
	)
end

local function keyOf(x: number, z: number): number
	return math.floor((x - PHASE) / CELL) * ROW + math.floor((z - PHASE) / CELL)
end

-- The near edge of the cell `at` is in, along X or Z.
function coreField.CellFrom(at: number): number
	return math.floor((at - PHASE) / CELL) * CELL + PHASE
end

local function raise(tops: { [number]: TCell }, x: number, z: number, top: number, at: number): TCell
	local key = keyOf(x, z)
	local cell = tops[key]
	if not cell then
		cell = { Top = top, Lava = nil, Mark = nil, At = at }
		tops[key] = cell
	else
		cell.Top, cell.At = math.max(cell.Top, top), math.min(cell.At, at)
	end
	return cell
end

local function shelvesOf(rows: { TRow }): { TShelf }
	local shelves: { TShelf } = {}
	for i, row in rows do
		local far = math.sqrt((row.x - origin.X) ^ 2 + (row.z - origin.Z) ^ 2)
		shelves[i] = {
			X0 = row.x - row.w / 2,
			X1 = row.x + row.w / 2,
			Z0 = row.z - row.d / 2,
			Z1 = row.z + row.d / 2,
			Y = row.y,
			High = row.h,
			Tone = row.tone or 0,
			At = coreField.StandsAt(far + math.max(row.w, row.d) / 2),
		}
	end
	return shelves
end

local function boxAt(shelves: { TShelf }, x: number, z: number): TShelf?
	for _, shelf in shelves do
		if x >= shelf.X0 and x <= shelf.X1 and z >= shelf.Z0 and z <= shelf.Z1 then return shelf end
	end
	return nil
end

local function topsOf(
	boxes: { TBox },
	crust: { TRow },
	shelves: { TShelf },
	rim: TRim?,
	rest: () -> ()
): { [number]: TCell }
	local tops: { [number]: TCell } = {}
	for _, shelf in shelves do
		rest()
		for x = shelf.X0 + CELL / 2, shelf.X1, CELL do
			for z = shelf.Z0 + CELL / 2, shelf.Z1, CELL do
				raise(tops, x, z, shelf.Y, shelf.At)
			end
		end
	end
	for _, box in boxes do
		rest()
		for x = box.X0 + CELL / 2, box.X1, CELL do
			for z = box.Z0 + CELL / 2, box.Z1, CELL do
				local cell = raise(tops, x, z, box.Y, box.At)
				cell.Lava = math.max(cell.Lava or box.Y, box.Y)
			end
		end
	end
	for _, row in if rim then rim.Tops else {} do
		local cell = tops[keyOf(row[1], row[2])]
		if cell then
			cell.Top, cell.Mark = math.max(cell.Lava or row[3], row[3]), row[4]
		end
	end
	for _, row in crust do
		rest()
		-- Its top face walked in steps finer than a cell, tilted as it lies.
		local frame = CFrame.new(row.x, row.y, row.z)
			* CFrame.Angles(0, math.rad(row.yaw), 0)
			* CFrame.Angles(math.rad(row.tilt), 0, 0)
		local wide, deep = math.max(math.ceil(row.w / STEP), 1), math.max(math.ceil(row.d / STEP), 1)
		for i = 0, wide do
			for j = 0, deep do
				local at = frame * Vector3.new((i / wide - 0.5) * row.w, row.h / 2, (j / deep - 0.5) * row.d)
				raise(tops, at.X, at.Z, at.Y, row.at)
			end
		end
	end
	return tops
end

local function eased(t: number, from: number, to: number): number
	local u = math.clamp((t - from) / (to - from), 0, 1)
	return u * u * (3 - 2 * u)
end

-- How much of its way up the ground `far` from the middle has come at `clock` (0 to 1).
function coreField.ShareAt(far: number, clock: number): number
	local t = clock - far / coreField.HEAVE_PACE
	local share = 0
	for _, heave in coreField.HEAVES do
		local u = math.clamp((t - heave[1]) / HEAVE_SECONDS, 0, 1)
		share += heave[2] * (1 - (1 - u) ^ 3)
	end
	return share
end

-- When it stands at its level.
function coreField.StandsAt(far: number): number
	local heaves = coreField.HEAVES
	return heaves[#heaves][1] + HEAVE_SECONDS + far / coreField.HEAVE_PACE
end

-- How far over its level it swells, on its way.
function coreField.SwellAt(far: number, clock: number): number
	local t = clock - far / coreField.HEAVE_PACE
	local swell = eased(t, SWELLS.Min, SWELLS.Max) * (1 - eased(t, SINKS.Min, SINKS.Max))
	if swell <= 0 then return 0 end
	return swell * math.max(RING_UP * math.exp(-((far - RING) / RING_WIDE) ^ 2), DOME_UP * (1 - far / RING))
end

-- How loose the ground lies there (0 to 1): broken up as it rises, closed again as it settles.
function coreField.LooseAt(far: number, clock: number): number
	local t = clock - far / coreField.HEAVE_PACE
	return eased(t, 1.65, 2.6) * (1 - eased(t, SINKS.Min, SINKS.Max + 0.15))
end

-- How far over the pool's floor its ground is carried at `clock`: up with the ring, then let go, and down again.
function coreField.CapAt(field: TField, x: number, z: number, clock: number): number
	local bed = boxAt(field.Bed, x, z)
	if not bed then return 0 end
	local far = math.sqrt((x - field.Origin.X) ^ 2 + (z - field.Origin.Z) ^ 2)
	local falls = FALLS_IN + far / 110
	local at = math.min(clock, falls)
	local lift = bed.High * coreField.ShareAt(far, at) + coreField.SwellAt(far, at)
	return math.max(lift - FALL_PULL / 2 * math.max(clock - falls, 0) ^ 2, 0)
end

-- A plate jars this long, by so much, and comes up out of the ground from SUNK under its rest; it lies still SETTLES after that.
local JARS, JAR = 0.7, 0.05
local SUNK, SETTLES = 2.7, 3.2
-- How fast it comes up and over, how fast it rocks and how fast each dies, and how far it rocks at first (radians; one no wider than SMALL more).
local LIFTS, LIFT_DIES = 5.2, 3
local ROCKS, ROCK_DIES = 3.3, 1.1
local ROCK, ROCK_SMALL, SMALL = 0.026, 0.07, 22
coreField.JARS = JARS

local function platesOf(rows: { TRow }): { TPlate }
	local plates: { TPlate } = {}
	local byKey: { [string]: TPlate } = {}
	for index, row in rows do
		-- The great ones by their number; the odd blocks (0) each by itself.
		local key = if (row.plate or 0) > 0 then tostring(row.plate) else `odd {index}`
		local plate = byKey[key]
		if not plate then
			local made: TPlate = {
				Rows = {},
				Sizes = {},
				Rests = {},
				Numbers = {},
				Middle = Vector3.zero,
				Axis = Vector3.xAxis,
				Rock = 0,
				At = row.at,
				IsOld = row.IsNew == false,
			}
			plate, byKey[key] = made, made
			table.insert(plates, made)
		end
		table.insert(plate.Rows, row)
		table.insert(plate.Numbers, index)
		table.insert(plate.Sizes, Vector3.new(row.size[1], row.size[2], row.size[3]))
		table.insert(plate.Rests, CFrame.new(unpack(row.rest, 1, 12)))
	end
	for _, plate in plates do
		local middle, reach = Vector3.zero, 0
		for _, rest in plate.Rests do
			middle += rest.Position / #plate.Rests
		end
		for index, rest in plate.Rests do
			reach = math.max(reach, (rest.Position - middle).Magnitude + plate.Sizes[index].Magnitude / 2)
		end
		-- It rocks the way it is going to lie; a level one toward the great pool.
		local up = plate.Rests[1].UpVector
		local lean = Vector3.new(up.X, 0, up.Z)
		if lean.Magnitude < 0.004 then lean = Vector3.new(origin.X - middle.X, 0, origin.Z - middle.Z) end
		plate.Middle = middle
		if lean.Magnitude > 0 then plate.Axis = Vector3.yAxis:Cross(lean.Unit) end
		-- As many studs at its edge, however wide it is.
		plate.Rock = if reach < SMALL then ROCK_SMALL else ROCK * math.min(60 / reach, 1.3)
	end
	return plates
end

-- Whether a plate has yet to begin, moves, or lies still.
function coreField.PlateState(plate: TPlate, clock: number): "Waiting" | "Moving" | "Still"
	if plate.IsOld or clock >= plate.At + JARS + SETTLES then return "Still" end
	return if clock < plate.At then "Waiting" else "Moving"
end

-- What takes a moving plate's blocks from their rest to where they are at `clock`.
function coreField.PlateMove(plate: TPlate, clock: number): CFrame
	local since = clock - plate.At - JARS
	local down, lean = SUNK, 0
	if since < 0 then
		down = SUNK - math.max(math.sin(clock * 64), 0) * JAR * (since + JARS) / JARS
	else
		-- What is left of either is taken out by the end, so it never stops short.
		local left = math.clamp((SETTLES - since) / 1.2, 0, 1)
		down = SUNK
			* math.exp(-LIFT_DIES * since)
			* (math.cos(LIFTS * since) + LIFT_DIES / LIFTS * math.sin(LIFTS * since))
		down *= left
		lean = plate.Rock * math.exp(-ROCK_DIES * since) * math.sin(ROCKS * since) * left
	end
	return CFrame.new(plate.Middle - Vector3.yAxis * down)
		* CFrame.fromAxisAngle(plate.Axis, lean)
		* CFrame.new(-plate.Middle)
end

-- How high the plates stand at (x, z), as they are drawn: nil where there is none, or none yet.
local function plateTop(field: TField, x: number, z: number, clock: number): number?
	local best: number? = nil
	for _, plate in field.Plates do
		local state = coreField.PlateState(plate, clock)
		if state == "Waiting" then continue end
		local move = nil :: CFrame?
		for index, rest in plate.Rests do
			local size = plate.Sizes[index]
			local reach = (size.X + size.Z) / 2 + 1
			if math.abs(rest.X - x) > reach or math.abs(rest.Z - z) > reach then continue end
			if state == "Moving" and not move then move = coreField.PlateMove(plate, clock) end
			local at = if move then move * rest else rest
			local up = at.UpVector
			local top = at.Position + up * (size.Y / 2)
			local y = top.Y - (up.X * (x - top.X) + up.Z * (z - top.Z)) / up.Y
			local off = at:PointToObjectSpace(Vector3.new(x, y, z))
			if math.abs(off.X) > size.X / 2 or math.abs(off.Z) > size.Z / 2 then continue end
			best = math.max(best or y, y)
		end
	end
	return best
end

-- The last second any ground of it moves: the shelf's, or the last plate's.
function coreField.StillAt(field: TField): number
	local last = if #field.Shelf > 0 then coreField.EBBED else 0
	for _, plate in field.Plates do
		if not plate.IsOld then last = math.max(last, plate.At + JARS + SETTLES) end
	end
	return last
end

-- How high the ground stands at (x, z) while it is heaved up and after: the pool's or the shelf's, nil outside both. For
-- who stands on it (the server lifts them with it).
function coreField.GroundAt(field: TField, x: number, z: number, clock: number): number?
	local bed = boxAt(field.Bed, x, z)
	if bed then
		local floor = bed.Y - bed.High + BED_IN + coreField.CapAt(field, x, z, clock)
		-- Its broken steps, once the lava has let go of them.
		local cell = field.Tops[keyOf(x, z)]
		if not cell or not cell.Lava or not cell.Mark or clock < coreField.EBBED then return floor end
		return if cell.Top > cell.Lava + STEPPED then math.max(floor, cell.Top) else floor
	end
	local plate = plateTop(field, x, z, clock)
	local shelf = boxAt(field.Shelf, x, z)
	if not shelf or plate then return plate end
	local far = math.sqrt((x - field.Origin.X) ^ 2 + (z - field.Origin.Z) ^ 2)
	return shelf.Y - shelf.High * (1 - coreField.ShareAt(far, clock)) + coreField.SwellAt(far, clock)
end

-- The pool's floor under its lava, as the map has it; nil outside it.
function coreField.PoolFloor(field: TField, x: number, z: number): number?
	local bed = boxAt(field.Bed, x, z)
	return if bed then bed.Y - bed.High + BED_IN else nil
end

-- The shelf over (x, z).
function coreField.ShelfAt(field: TField, x: number, z: number): TShelf?
	return boxAt(field.Shelf, x, z)
end

-- A later stage's file on the one clock.
local TIMED = {
	"Lava",
	"Crust",
	"Falls",
	"Pools",
	"Crystals",
	"Hide",
	"Sunk",
	"Rivers",
	"Arches",
	"Toppled",
	"Cut",
	"Plates",
	"Lifted",
}
-- `isPast`: the field of an earlier stage, played on: all of it stood before.
local function later(raw: TRow, isPast: boolean): TRow
	local read = table.clone(raw)
	read.IsPast = isPast
	for _, name in TIMED do
		local rows = {}
		for index, row in raw[name] or {} do
			local own = table.clone(row)
			own.at = if type(row.at) == "table"
				then row.at
				elseif row.old or isPast then 0
				else (row.at or 0) + coreField.LATER
			if row.gone then own.gone = if row.old or isPast then 0.1 else row.gone + coreField.LATER end
			if row.lands then own.lands = if row.old or isPast then 0.1 else row.lands + coreField.LATER end
			own.IsNew = not (row.old or isPast)
			rows[index] = own
		end
		read[name] = rows
	end
	return read
end

-- When the map's own blocks are changed for their pieces: as the first of those that come down or go up lets go.
function coreField.SplitAt(field: TField): number
	local at = math.huge
	for _, rows in { field.Fall, field.Lifted } do
		for _, row in rows do
			if row.IsNew and #(row.blocks or {}) > 0 then at = math.min(at, row.at) end
		end
	end
	return at
end

-- The straight runs of the rivers, each with its widths and what it reaches at most: asked of by every box of lava.
type TRun = {
	X: number,
	Z: number,
	WayX: number,
	WayZ: number,
	LongSq: number,
	Wide: number,
	Wider: number,
	-- Half of its widest, and its ends' bounds.
	Most: number,
	X0: number,
	X1: number,
	Z0: number,
	Z1: number,
}
local function runsOf(rivers: { TRow }): { TRun }
	local runs: { TRun } = {}
	for _, river in rivers do
		for i = 1, #river.points - 1 do
			local a, b = river.points[i], river.points[i + 1]
			local wayX, wayZ = b[1] - a[1], b[3] - a[3]
			table.insert(runs, {
				X = a[1],
				Z = a[3],
				WayX = wayX,
				WayZ = wayZ,
				LongSq = wayX * wayX + wayZ * wayZ,
				Wide = river.wide[i],
				Wider = river.wide[i + 1] - river.wide[i],
				Most = math.max(river.wide[i], river.wide[i + 1]) / 2,
				X0 = math.min(a[1], b[1]),
				X1 = math.max(a[1], b[1]),
				Z0 = math.min(a[3], b[3]),
				Z1 = math.max(a[3], b[3]),
			})
		end
	end
	return runs
end

-- Whether a box of lava, `reach` from its middle to its sides, is under what a river carries: all of it well inside the river's width.
local function isOnRiver(runs: { TRun }, x: number, z: number, reach: number): boolean
	for _, run in runs do
		local room = run.Most - reach
		if room <= 0 or x < run.X0 - room or x > run.X1 + room or z < run.Z0 - room or z > run.Z1 + room then
			continue
		end
		local offX, offZ = x - run.X, z - run.Z
		local u = math.clamp((offX * run.WayX + offZ * run.WayZ) / run.LongSq, 0, 1)
		local wide = run.Wide + run.Wider * u
		if (offX - run.WayX * u) ^ 2 + (offZ - run.WayZ * u) ^ 2 < math.max(wide / 2 - reach, 0) ^ 2 then
			return true
		end
	end
	return false
end

-- What hangs (its way points down), big enough to light the air; those this near each other are in one hole.
local HANGS, HANGS_SIZE, ONE_HOLE = -0.5, 2.4, 20

local function holesOf(crystals: { TRow }): { any }
	local holes: { any } = {}
	for _, row in crystals do
		if not row.up or (row.up.y or row.up[2]) > HANGS or row.size < HANGS_SIZE then continue end
		local at = Vector3.new(row.x, row.y, row.z)
		local isIn = false
		for _, hole in holes do
			if (hole.At - at).Magnitude > ONE_HOLE then continue end
			isIn = true
			hole.At = hole.At:Lerp(at, 0.5)
			hole.When = math.min(hole.When, row.at)
			break
		end
		if isIn then continue end
		table.insert(holes, { At = at, When = row.at, IsOld = row.old == true })
	end
	return holes
end

-- `isPast` (later): it lay there before.
local function seaOf(raw: TRow): any
	local row = if raw.Sea then raw.Sea[1] else nil
	if not row then return nil end
	return {
		Middle = Vector3.new(row.at[1], row.at[2], row.at[3]),
		Top = row.top,
		Size = row.size,
		At = if raw.IsPast then 0 else row.when + coreField.LATER,
	}
end

-- Read in one go.
local function go() end

-- `rim`: how the client draws the pool's end (the server reads the field without it: what burns is the same).
-- `stage`: 2 and on, a file that is the whole of that stage, its `at`s from its own coming.
function coreField.Read(raw: TRow, rim: TRim?, stage: number?, wait: (() -> ())?): TField
	local rest = wait or go
	if stage and stage > 1 then raw = later(raw, (raw.Stage or 1) < stage) end
	rest()
	local pictures: { [string]: number } = {}
	for _, row in if rim then rim.Arms else {} do
		pictures[`{row[1]} {row[2]}`] = row[3]
	end
	local sides: { [string]: { { Face: Enum.NormalId, IsStep: boolean } } } = {}
	for _, row in if rim then rim.Sides else {} do
		local key = `{row[1]} {row[2]}`
		sides[key] = sides[key] or {}
		table.insert(sides[key], { Face = (Enum.NormalId :: any)[row[3]], IsStep = row[4] })
	end
	local edges: { [number]: { Enum.NormalId } } = {}
	for _, row in if rim and rim.Edges then rim.Edges else {} do
		edges[row[1]] = edges[row[1]] or {}
		table.insert(edges[row[1]], (Enum.NormalId :: any)[row[2]])
	end
	local runs = runsOf(raw.Rivers or {})
	local boxes: { TBox } = table.create(#raw.Lava)
	for i, row in raw.Lava do
		rest()
		local top = row.y
		if rim then top = if row.pool then rim.Lava else row.y - coreField.DEEP + rim.Proud end
		boxes[i] = {
			X0 = row.x - row.w / 2,
			X1 = row.x + row.w / 2,
			Z0 = row.z - row.d / 2,
			Z1 = row.z + row.d / 2,
			Y = top,
			Heat = row.heat,
			At = row.at,
			Fill = 0,
			Way = Vector3.zero,
			IsFirst = row.pool == true,
			Deep = math.max(LEAST_DEEP, row.h or 0),
			Floor = row.y - coreField.DEEP,
			Rise = if row.pool then row.y else top,
			Picture = pictures[`{row.x} {row.z}`],
			Sides = sides[`{row.x} {row.z}`],
			IsRiver = isOnRiver(runs, row.x, row.z, math.max(row.w, row.d) * 0.35),
		}
	end
	table.sort(boxes, function(a, b)
		return a.At < b.At
	end)

	origin = Vector3.new(raw.Origin.x, raw.Origin.y or boxes[1].Y, raw.Origin.z)
	local first = boxes[1].At
	local near = nearOf(boxes, rest)
	local full = 0
	for i, box in boxes do
		rest()
		if box.IsFirst then
			box.IsFirst = true
			box.At = first
			box.Fill = reachOf(box) / FIRST_SPEED
			full = math.max(full, box.At + box.Fill)
			continue
		end
		-- From the earliest it touches, by the longest side of those as early.
		local best, from = 0, math.huge
		for _, j in near[i] do
			local other = boxes[j]
			if j > i or other.At >= box.At then break end
			local along, way = touch(other, box)
			if along <= 0 then continue end
			if other.At < from - 0.12 or (other.At < from + 0.12 and along > best) then
				best, from = along, other.At
				box.Way = way
			end
		end
		local long = if box.Way.X ~= 0
			then box.X1 - box.X0
			elseif box.Way.Z ~= 0 then box.Z1 - box.Z0
			else math.max(box.X1 - box.X0, box.Z1 - box.Z0) / 2
		box.Fill = math.clamp(long / SPEED, FILL.Min, FILL.Max)
		full = math.max(full, box.At + box.Fill)
	end
	-- The great pool is filled from its floor.
	local beds = shelvesOf(raw.Bed or {})
	for _, box in boxes do
		if not box.IsFirst then continue end
		for _, bed in beds do
			if bed.X1 <= box.X0 or bed.X0 >= box.X1 or bed.Z1 <= box.Z0 or bed.Z0 >= box.Z1 then continue end
			box.Floor = math.min(box.Floor, bed.Y - bed.High + BED_IN)
		end
		-- On flat ground it has none: what it lies on is its floor.
		if #(raw.Bed or {}) == 0 then
			table.insert(beds, {
				X0 = box.X0,
				X1 = box.X1,
				Z0 = box.Z0,
				Z1 = box.Z1,
				Y = box.Rise,
				High = coreField.DEEP + BED_IN,
				Tone = 0,
				At = box.At,
			})
		end
		box.Deep = math.max(box.Deep, box.Y - box.Floor + BED_IN)
	end
	for i, box in boxes do
		rest()
		for _, j in near[i] do
			local other = boxes[j]
			if other.Y >= box.Y or touch(other, box) <= 0 then continue end
			box.Deep = math.max(box.Deep, box.Y - other.Y + UNDER)
		end
	end
	-- A pool opens as the lava reaches its middle.
	local pools: { TRow } = {}
	for i, row in raw.Pools or {} do
		local pool = table.clone(row)
		for _, box in boxes do
			if row.x < box.X0 or row.x > box.X1 or row.z < box.Z0 or row.z > box.Z1 then continue end
			pool.at = coreField.FrontAt(box, row.x, row.z)
			break
		end
		pools[i] = pool
	end
	local shelves = shelvesOf(raw.Shelf or {})
	local crust = raw.Crust or {}
	if rim then
		crust = table.clone(crust)
		for i = #rim.Crumbs, 1, -1 do
			table.remove(crust, rim.Crumbs[i])
		end
	end
	rest()
	return {
		Shelf = shelves,
		Bed = beds,
		Sunk = raw.Sunk or {},
		Origin = origin,
		Lava = boxes,
		Crust = crust,
		Falls = raw.Falls or {},
		Pools = pools,
		Crystals = raw.Crystals or {},
		Hide = raw.Hide or {},
		Rivers = raw.Rivers or {},
		Arches = raw.Arches or {},
		Fall = raw.Toppled or {},
		Cut = raw.Cut or {},
		Flood = raw.Flood or {},
		Stones = raw.Shade or {},
		Edges = edges,
		Broken = if rim and rim.Broken then rim.Broken else {},
		Holes = holesOf(raw.Crystals or {}),
		Sea = seaOf(raw),
		Shards = raw.Rim or {},
		Plates = platesOf(raw.Plates or {}),
		Lifted = raw.Lifted or {},
		Full = full,
		Tops = topsOf(boxes, crust, shelves, rim, rest),
	}
end

-- How high what is laid at (x, z) stands at `clock`: the lava's top or the highest of the crust over it in that 2-stud cell.
-- Nil where there is nothing (yet). A table read a point.
function coreField.TopAt(field: TField, x: number, z: number, clock: number): number?
	local cell = field.Tops[keyOf(x, z)]
	return if cell and clock >= cell.At then cell.Top else nil
end

-- What a mark on the floor (an enemy's warning) lies on there: as TopAt, but level with the ground over all of the great pool, or its far half would
-- be behind the pool's edge from a player's eye, and over a brick where one stands higher.
function coreField.MarkAt(field: TField, x: number, z: number, clock: number): number?
	local cell = field.Tops[keyOf(x, z)]
	return if cell and clock >= cell.At then cell.Mark or cell.Top else nil
end

-- MarkAt at `clock` for thousands of places asked in one go (a wide warning cut over the ground): the same answers, no
-- call into another module each.
function coreField.Marks(field: TField, clock: number): (x: number, z: number) -> number?
	local tops = field.Tops
	return function(x: number, z: number): number?
		local cell = tops[(x - PHASE) // CELL * ROW + (z - PHASE) // CELL]
		return if cell and clock >= cell.At then cell.Mark or cell.Top else nil
	end
end

-- The lava's own top there, crust over it or not.
function coreField.LavaAt(field: TField, x: number, z: number, clock: number): number?
	local cell = field.Tops[keyOf(x, z)]
	return if cell and clock >= cell.At then cell.Lava else nil
end

-- The hot part of `box` at `clock`: x from, x to, z from, z to. Empty (all 0) before its front.
function coreField.HotRect(box: TBox, clock: number): (number, number, number, number)
	local share = math.clamp((clock - box.At) / box.Fill, 0, 1)
	if share <= 0 then return 0, 0, 0, 0 end
	-- A front slows as it spreads.
	share = share * (1.4 - 0.4 * share)
	local x0, x1, z0, z1 = box.X0, box.X1, box.Z0, box.Z1
	if box.IsFirst then
		local reach = share * reachOf(box)
		local a0, a1 = math.max(x0, origin.X - reach), math.min(x1, origin.X + reach)
		local b0, b1 = math.max(z0, origin.Z - reach), math.min(z1, origin.Z + reach)
		if a1 <= a0 or b1 <= b0 then return 0, 0, 0, 0 end
		return a0, a1, b0, b1
	end
	local way = box.Way
	-- Narrow as it comes in, spreading as it runs.
	local neck = NECK + (1 - NECK) * math.min(share / NECK_BY, 1)
	if way.X ~= 0 then
		local middle, half = (z0 + z1) / 2, (z1 - z0) / 2 * neck
		z0, z1 = middle - half, middle + half
	elseif way.Z ~= 0 then
		local middle, half = (x0 + x1) / 2, (x1 - x0) / 2 * neck
		x0, x1 = middle - half, middle + half
	end
	if way.X > 0 then return x0, x0 + (x1 - x0) * share, z0, z1 end
	if way.X < 0 then return x1 - (x1 - x0) * share, x1, z0, z1 end
	if way.Z > 0 then return x0, x1, z0, z0 + (z1 - z0) * share end
	if way.Z < 0 then return x0, x1, z1 - (z1 - z0) * share, z1 end
	local midX, midZ, halfX, halfZ = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2 * share, (z1 - z0) / 2 * share
	return midX - halfX, midX + halfX, midZ - halfZ, midZ + halfZ
end

-- When the front reaches (x, z) of `box`.
function coreField.FrontAt(box: TBox, x: number, z: number): number
	local way = box.Way
	local share = if box.IsFirst
		then math.max(math.abs(x - origin.X), math.abs(z - origin.Z)) / reachOf(box)
		elseif way.X > 0 then (x - box.X0) / (box.X1 - box.X0)
		elseif way.X < 0 then (box.X1 - x) / (box.X1 - box.X0)
		elseif way.Z > 0 then (z - box.Z0) / (box.Z1 - box.Z0)
		elseif way.Z < 0 then (box.Z1 - z) / (box.Z1 - box.Z0)
		else math.max(
			math.abs(x - (box.X0 + box.X1) / 2) / (box.X1 - box.X0),
			math.abs(z - (box.Z0 + box.Z1) / 2) / (box.Z1 - box.Z0)
		) * 2
	-- HotRect's slowing, turned round.
	return box.At + box.Fill * (1.4 - math.sqrt(1.96 - 1.6 * math.clamp(share, 0, 1))) / 0.8
end

return coreField
