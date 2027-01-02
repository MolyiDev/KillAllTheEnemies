--!strict
-- Bravo's faces drawn into tables of packed colours, pixel for pixel what Assets/models/Bravo/faces/face.py draws
-- (its face() and portrait(); `lune run tools/lune/bravo_face.luau` compares the two). No engine in it.
-- A colour is packed as WritePixelsBuffer reads a pixel little-endian: R, G, B, A in order. Data's rows of letters are
-- read once, at load, into cells and packed grids; a draw only copies and writes numbers.
local Data = require(script.Parent.Data)

local Draw = {}

-- What the face shows at a moment (Clock.Sample's). Gaze -1, 0, 1: the pupils' column. Blink 0 open, 1 half, 2 shut.
-- Open 0 to 3: the mouth talking. Lift: rows the brows go up. Phase: the step a drop of sweat or a tear is at.
-- Shine: the column a glint crosses Doc's glasses at (NONE). Visor: the column the visor's glint is at (NONE).
-- FaceDy: rows the face sits under its place in the helmet. Breath: 1 with the shoulders up.
export type TLook = {
	Mood: string,
	Gaze: number,
	Blink: number,
	Open: number,
	Lift: number,
	Phase: number,
	Shine: number,
	Visor: number,
	FaceDy: number,
	Breath: number,
}

-- A letter at a place: x and y in the face (a mouth's), or in the eye's own 4 x 4 (an eye's).
type TCell = { X: number, Y: number, Letter: string }
type TEye = { Cells: { TCell }, IsOpen: { [number]: boolean }, Lid: number }

local N = Data.N
local W, H = Data.W, Data.H
local TOP = Data.TOP
local EYE_X, EYE_Y = Data.EYE_AT[1], Data.EYE_AT[2]
local PORTRAIT_X, PORTRAIT_Y = Data.PORTRAIT_AT[1], Data.PORTRAIT_AT[2]
local NONE = -99
-- In a packed helmet: the face shows through here, or the ground does.
local FACE, GROUND = -1, -2
-- A blink's half step lowers these eyes' lids; shut, it closes every eye but these (already shut in a smile or a
-- strain). Lashes go over these.
local HALVES = table.freeze({ open = true, wide = true, angry = true, sad = true })
local SHUT_ALREADY = table.freeze({ happy = true, squeeze = true })
local LASHED = table.freeze({ open = true, wide = true, half = true, sad = true })
local BLUSH_X = table.freeze({ 4, 5, 14, 15 })
local LENSES_X = table.freeze({ 3, 11 })
local SWEAT = 150 + 226 * 256 + 255 * 65536 + 0xFF000000
local SWEAT_LIGHT = 236 + 250 * 256 + 255 * 65536 + 0xFF000000
local OUTLINE = 10 + 12 * 256 + 20 * 65536 + 0xFF000000
local DARK = 14 + 15 * 256 + 22 * 65536 + 0xFF000000
-- A cut voice: torn rows of static for CUT_SECONDS, then dark.
local CUT_SECONDS = 0.45
local STATIC = table.freeze({ 40, 90, 150, 220 })
local SPECKS = table.freeze({ 30, 44, 60 })

Draw.W, Draw.H, Draw.N = W, H, N
Draw.NONE = NONE
Draw.CUT_SECONDS = CUT_SECONDS

local function pack(rgb: { number }): number
	return rgb[1] + rgb[2] * 256 + rgb[3] * 65536 + 0xFF000000
end

local function grey(v: number): number
	return v + v * 256 + v * 65536 + 0xFF000000
end

local function packed(inks: { [string]: { number } }): { [string]: number }
	local out = {}
	for letter, rgb in inks do
		out[letter] = pack(rgb)
	end
	return out
end

-- Where x, y (from 0) is in a grid `width` wide.
local function at(x: number, y: number, width: number): number
	return y * width + x + 1
end

-- Every letter of `rows` but `skip`, as cells.
local function cellsOf(rows: { string }, skip: string): { TCell }
	local cells = {}
	for r, row in rows do
		for c = 1, #row do
			local letter = string.sub(row, c, c)
			if letter ~= skip then table.insert(cells, { X = c - 1, Y = r - 1, Letter = letter }) end
		end
	end
	return cells
end

-- Trooper `index`'s bare face, packed: `jaw` 1 with the chin dropped a row (its rows go down and the cheek's row is
-- drawn again). Over TOP is under the helmet: its shadow.
local function baseOf(index: number, jaw: number): { number }
	local base = Data.TROOPERS[index].Base
	local ink = packed(Data.TROOPERS[index].Ink)
	local grid = table.create(N * N, 0)
	for y = 0, N - 1 do
		local row = if y < TOP then string.rep("d", N) elseif y == N - 1 then base[#base] else base[y - TOP + 1]
		if jaw == 1 and (y == N - 3 or y == N - 2) then row = base[y - TOP] end
		for x = 0, N - 1 do
			grid[at(x, y, N)] = ink[string.sub(row, x + 1, x + 1)]
		end
	end
	return grid
end

-- Each trooper's inks, their bare faces (jaw shut and dropped) and their rows over the mouth.
local INKS: { { [string]: number } } = {}
local BASES: { { { number } } } = {}
local OVERS: { { TCell } } = {}
for index, trooper in Data.TROOPERS do
	INKS[index] = packed(trooper.Ink)
	BASES[index] = { baseOf(index, 0), baseOf(index, 1) }
	local over = {}
	for _, row in trooper.Over do
		for _, cell in cellsOf({ row.Row }, ".") do
			table.insert(over, { X = cell.X, Y = row.Y, Letter = cell.Letter })
		end
	end
	OVERS[index] = over
end

-- Each eye shape: its lid and whites, which of its cells are open, and its lid's row (-1 none).
local EYES: { [string]: TEye } = {}
for shape, rows in Data.EYES do
	local isOpen = {}
	local lid = -1
	for r, row in rows do
		for c = 1, #row do
			if string.sub(row, c, c) == "W" then isOpen[(r - 1) * 8 + c - 1] = true end
		end
		if lid < 0 and string.sub(row, 1, 1) == "L" then lid = r - 1 end
	end
	EYES[shape] = { Cells = cellsOf(rows, "."), IsOpen = isOpen, Lid = lid }
end

-- Each mouth's cells, placed in the face; and whether it drops the jaw.
local MOUTHS: { [string]: { TCell } } = {}
local DROPS: { [string]: boolean } = {}
for name, rows in Data.MOUTHS do
	local cells = cellsOf(rows, ".")
	for _, cell in cells do
		cell.X += Data.MOUTH_AT[1]
		cell.Y += Data.MOUTH_AT[2]
	end
	MOUTHS[name] = cells
	DROPS[name] = #rows >= 5
end

-- The helmet packed, at rest and with the shoulders up; and where its glass's top two rows are.
local HELMET_INKS = packed(Data.HELMET_INK)
local function helmetOf(rows: { string }): { number }
	local out = table.create(W * H, 0)
	for y, row in rows do
		for x = 1, #row do
			local letter = string.sub(row, x, x)
			out[(y - 1) * W + x] = if letter == " " then FACE elseif letter == "." then GROUND else HELMET_INKS[letter]
		end
	end
	return out
end
local breathing = table.clone(Data.HELMET)
for i, row in Data.BREATH do
	breathing[H - #Data.BREATH + i] = row
end
local HELMETS = { helmetOf(Data.HELMET), helmetOf(breathing) }
local GLASS_TOP: { [number]: boolean } = {}
local GLASS_LOW: { [number]: boolean } = {}
for x = 0, W - 1 do
	local top, low = string.sub(Data.HELMET[8], x + 1, x + 1), string.sub(Data.HELMET[9], x + 1, x + 1)
	GLASS_TOP[x] = top == "C" or top == "c"
	GLASS_LOW[x] = low == "C" or low == "k"
end

local function drawEye(
	grid: { number },
	ink: { [string]: number },
	shape: string,
	side: number,
	gaze: number,
	pupil: number,
	hasLashes: boolean
)
	local eye = EYES[shape]
	local isOpen = eye.IsOpen
	local px = 1 + (if side == 0 then gaze else -gaze)
	local function put(c: number, r: number, color: number)
		local x = if side == 0 then EYE_X + c else N - 1 - (EYE_X + c)
		grid[at(x, EYE_Y + r, N)] = color
	end

	for _, cell in eye.Cells do
		put(cell.X, cell.Y, ink[cell.Letter])
	end
	-- The pupil, inside what is open: 2 x 2 at the eye's middle with its lit corner, or one pixel for a fright.
	if pupil == 2 then
		for dc = 0, 1 do
			for dr = 2, 3 do
				if isOpen[dr * 8 + px + dc] then put(px + dc, dr, ink.K) end
			end
		end
		if isOpen[2 * 8 + px] then put(px, 2, ink.G) end
	else
		local spot = px + (if side == 0 then 0 else 1)
		if isOpen[2 * 8 + spot] then put(spot, 2, ink.K) end
	end
	if hasLashes and LASHED[shape] and eye.Lid >= 0 then put(0, eye.Lid - 1, ink.L) end
end

local function drawBrow(grid: { number }, index: number, shape: string, side: number, lift: number)
	local brow = Data.TROOPERS[index].Brow
	local ink = INKS[index]
	local offsets = Data.BROWS[shape]
	if #offsets == 0 then offsets = brow.Rest end
	for i, offset in offsets do
		if offset == NONE or (side == 0 and brow.Notch == i - 1) then continue end
		local x = if side == 0 then 4 + i - 1 else N - 1 - (4 + i - 1)
		local y = math.max(TOP, Data.BROW_ROW + offset - lift)
		grid[at(x, y, N)] = ink[brow.Color]
		if brow.IsThick and y + 1 <= Data.BROW_ROW + 1 then grid[at(x, y + 1, N)] = ink.J end
	end
end

local function drawCells(grid: { number }, ink: { [string]: number }, cells: { TCell })
	for _, cell in cells do
		grid[at(cell.X, cell.Y, N)] = ink[cell.Letter]
	end
end

-- A dark bar over each lens, a thin rim round the rest of it, and the glint across the glass at `shine`.
local function drawGlasses(grid: { number }, ink: { [string]: number }, shine: number)
	local frame, rim = ink.F, ink.R
	for _, x0 in LENSES_X do
		for x = x0 + 1, x0 + 4 do
			grid[at(x, 13, N)] = rim
		end
		for y = 10, 12 do
			grid[at(x0, y, N)] = rim
			grid[at(x0 + 5, y, N)] = rim
		end
		for x = x0, x0 + 5 do
			grid[at(x, 9, N)] = frame
		end
	end
	grid[at(9, 9, N)], grid[at(10, 9, N)] = frame, frame
	if shine == NONE then return end
	for step = 0, 2 do
		local x, y = shine + step, 12 - step
		if not ((x >= 4 and x <= 7) or (x >= 12 and x <= 15)) then continue end
		local here = grid[at(x, y, N)]
		if here ~= ink.K and here ~= ink.L then grid[at(x, y, N)] = ink.E end
	end
end

-- Trooper `index`'s face (1 Reyes to 4 Doc) as `look` has it, into `grid` (N x N, reused by the caller).
function Draw.Face(index: number, look: TLook, grid: { number })
	local trooper = Data.TROOPERS[index]
	local ink = INKS[index]
	local mood = Data.MOODS[look.Mood] or Data.MOODS.Neutral
	local mouth = Data.TALK[mood.Mouth][look.Open + 1]
	table.move(BASES[index][if DROPS[mouth] then 2 else 1], 1, N * N, 1, grid)

	if mood.Blush then
		for _, x in BLUSH_X do
			grid[at(x, 13, N)] = ink["*"]
		end
	end
	local gaze = look.Gaze + mood.Gaze
	for side = 0, 1 do
		local shape: string = mood.Eyes[side + 1]
		if look.Blink == 2 and not SHUT_ALREADY[shape] then
			shape = "shut"
		elseif look.Blink == 1 and HALVES[shape] then
			shape = "half"
		end
		drawEye(grid, ink, shape, side, gaze, mood.Pupil, trooper.HasLashes)
		drawBrow(grid, index, mood.Brows[side + 1], side, look.Lift)
	end
	drawCells(grid, ink, MOUTHS[mouth])
	drawCells(grid, ink, OVERS[index])
	if trooper.HasGlasses then drawGlasses(grid, ink, look.Shine) end

	if mood.Sweat then
		local y = 9 + look.Phase % 5
		grid[at(16, y, N)] = SWEAT
		grid[at(16, y + 1, N)] = SWEAT_LIGHT
	end
	if mood.Tear then grid[at(8, 13 + look.Phase % 4, N)] = SWEAT end
end

-- The helmeted head (W x H) round `face` (Draw.Face's grid) into `out`; `ground` under it (0: clear).
function Draw.Portrait(face: { number }, look: TLook, out: { number }, ground: number)
	local helmet = HELMETS[look.Breath + 1]
	local dy = PORTRAIT_Y + look.FaceDy
	for y = 0, H - 1 do
		local fy = math.clamp(y - dy, 0, N - 1)
		for x = 0, W - 1 do
			local i = at(x, y, W)
			local here = helmet[i]
			out[i] = if here == FACE then face[at(x - PORTRAIT_X, fy, N)] elseif here == GROUND then ground else here
		end
	end
	-- The visor's glint, two pixels that slide along its top row.
	local visor = look.Visor
	if visor == NONE then return end
	for x = visor, visor + 1 do
		if x >= 7 and x <= 24 and GLASS_TOP[x] then out[at(x, 7, W)] = HELMET_INKS.c end
		if x - 1 >= 7 and x - 1 <= 24 and GLASS_LOW[x - 1] then out[at(x - 1, 8, W)] = HELMET_INKS.C end
	end
end

-- `source` (w x h) with a pixel's dark ring round what is drawn in it, into `out` ((w + 2) x (h + 2)): the lettered
-- look's outline, for a portrait drawn on a card.
function Draw.Outline(source: { number }, w: number, h: number, out: { number })
	local ow = w + 2
	for y = 0, h + 1 do
		for x = 0, ow - 1 do
			local inside = x >= 1 and x <= w and y >= 1 and y <= h
			local here = if inside then source[at(x - 1, y - 1, w)] else 0
			if here ~= 0 then
				out[at(x, y, ow)] = here
				continue
			end
			local isEdge = false
			for sy = math.max(y - 2, 0), math.min(y, h - 1) do
				for sx = math.max(x - 2, 0), math.min(x, w - 1) do
					if source[at(sx, sy, w)] ~= 0 then isEdge = true end
				end
			end
			out[at(x, y, ow)] = if isEdge then OUTLINE else 0
		end
	end
end

-- A voice cut over `pixels` (w x h, in place), `since` seconds in: rows torn into static, then dark with a few specks.
-- `seed` picks the frame's tear (the same seed, the same tear).
function Draw.Cut(pixels: { number }, w: number, h: number, since: number, seed: number)
	local random = Random.new(seed)
	if since >= CUT_SECONDS then
		for i = 1, w * h do
			pixels[i] = DARK
		end
		for _ = 1, 14 do
			pixels[at(random:NextInteger(0, w - 1), random:NextInteger(0, h - 1), w)] =
				grey(SPECKS[random:NextInteger(1, 3)])
		end
		return
	end

	local share = 0.25 + since * 1.6
	local row = table.create(w, 0)
	for y = 0, h - 1 do
		if random:NextNumber() >= share then continue end
		local shift = random:NextInteger(-3, 3)
		table.move(pixels, at(0, y, w), at(w - 1, y, w), 1, row)
		for x = 0, w - 1 do
			pixels[at(x, y, w)] = if random:NextNumber() < 0.5
				then grey(STATIC[random:NextInteger(1, 4)])
				else row[(x - shift) % w + 1]
		end
	end
end

-- `pixels` (w x h) into `into` at `scale` texels a pixel, as WritePixelsBuffer takes them.
function Draw.Blit(pixels: { number }, w: number, h: number, scale: number, into: buffer)
	local rowBytes = w * scale * 4
	for y = 0, h - 1 do
		local rowStart = y * scale * rowBytes
		for x = 0, w - 1 do
			local color = pixels[y * w + x + 1]
			local start = rowStart + x * scale * 4
			for step = 0, scale - 1 do
				buffer.writeu32(into, start + step * 4, color)
			end
		end
		for copy = 1, scale - 1 do
			buffer.copy(into, rowStart + copy * rowBytes, into, rowStart, rowBytes)
		end
	end
end

return Draw
