-- The warning of the crystal giant's Sweep: a band of a ring round him, which no shape of TelegraphController's covers (its rings are whole
-- and its sectors start at the middle, and here the middle is the way out). In the game's own language (floorWarning: the outline from the
-- first frame, the fill growing to full as the blow comes, white-hot as it lands), laid in cells round the band, so that it fills the way
-- the hand will come and each cell is struck as the hand is over it. What is drawn is what is dealt: from `inner` to `outer` studs from his middle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local coreGiantBand = {}

local UP = Vector3.yAxis
local Look = floorWarning.Look

-- Assets/effects/core/giantfx/textures/make_textures.py draws them for a band from INNER to OUTER; a nearer one wears them drawn in (SweepIn's 17 to
-- 29 is 0.03 studs off at its sides).
coreGiantBand.IMAGES = {
	Mid = "rbxassetid://91100602627552",
	Left = "rbxassetid://79614454055103",
	Right = "rbxassetid://132913141902181",
	Fill = "rbxassetid://83240001587259",
}

local Tune = table.freeze({
	INNER = 19,
	OUTER = 33,
	-- From this many degrees to his left round to this many (less than 0: to his right).
	FROM = 76,
	TO = -40,
	CELLS = 12,
	PIECES = 3,
	MARGIN = 1,
	-- A cell fills in this long, from white.
	FILLS = 0.12,
	SEEN = 260,
	-- The lava under it is shut in this many circles along its middle.
	SHADES = 7,
})
-- TelegraphController's, for a boss.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local COLOR = Color3.new(0.6, 0.15, 1.5)
local GLOW_PULSE = 0.6

local HALF = math.rad((Tune.FROM - Tune.TO) / Tune.CELLS / 2)
-- The band shown: half a cell's width at its far end, and where its cells begin and end, margins in.
local wide, low, high = 0, 0, 0

-- What is higher than this over the rest of a piece is a wall or a ledge, not its floor.
local STEP = 1.2
-- A cell whose floor differs by less lies in one piece.
local EDGE = 0.6
-- Its middle first: what the rest is held against.
local CORNERS = table.freeze({
	Vector2.zero,
	Vector2.new(-0.95, -0.45),
	Vector2.new(0.95, -0.45),
	Vector2.new(-0.95, 0.45),
	Vector2.new(0.95, 0.45),
})

-- One piece where the floor under it is level, PIECES of them end to end where it is not, each on its own.
type TCell = {
	Bodies: { floorWarning.TPiece },
	Fills: { floorWarning.TPiece },
	Used: number,
	IsFilled: boolean,
	FillsAt: number,
	HitAt: number,
}

local cells: { TCell } = {}
local folder: Folder? = nil
local startedAt, phase, clock = 0, 0, 0
local isShown = false
local shadeIds: { string } = table.create(Tune.SHADES)
for index = 1, Tune.SHADES do
	shadeIds[index] = `CoreGiantBand{index}`
end

local function build()
	local made = Instance.new("Folder")
	made.Name = "CoreGiantBand"
	made.Parent = Workspace
	folder = made
	for index = 1, Tune.CELLS do
		cells[index] = { Bodies = {}, Fills = {}, Used = 0, IsFilled = false, FillsAt = 0, HitAt = 0 }
	end
end

local function hideCell(cell: TCell, into: Folder)
	for at = 1, cell.Used do
		floorWarning.ShowPiece(cell.Bodies[at], false, into)
		floorWarning.ShowPiece(cell.Fills[at], false, into)
	end
	cell.Used, cell.IsFilled = 0, false
end

local heights: { number? } = {}

-- Lays `cell`, the `index`th, over its floor. Nothing is drawn over a drop or inside a wall: nobody can stand there.
local function lay(cell: TCell, index: number, ground: CFrame, into: Folder)
	local frame = ground * CFrame.Angles(0, math.rad(Tune.FROM) - HALF * (2 * index - 1), 0)
	local long = (high - low) / Tune.PIECES
	local least, most, isWhole = math.huge, -math.huge, true
	for part = 1, Tune.PIECES do
		-- The highest of what stands in it, by its middle and its corners, so that no low step of the floor (his shelf's edge above all)
		-- comes up through it: the lava and its crust too.
		local highest: number? = nil
		for _, corner in CORNERS do
			local z = low + long * (part - 0.5 + corner.Y)
			local _, floor = coreGiantGround.At(frame * Vector3.new(corner.X * wide * z / high, 4, z), true)
			if not floor then continue end
			local top = floor.Y
			if not highest or top - highest < STEP then highest = math.max(highest or top, top) end
		end
		heights[part] = highest
		isWhole = isWhole and highest ~= nil
		least, most = math.min(least, highest or math.huge), math.max(most, highest or -math.huge)
	end
	local images = coreGiantBand.IMAGES
	-- Over his shelf's edge in one piece, at its height: split there, the edge would show as a line through it.
	local isLevel = isWhole and most - least < EDGE
	if isLevel then heights[1] = most end
	local count = if isLevel then 1 else Tune.PIECES
	local reach = (high - low) / count
	for part = 1, count do
		local height = heights[part]
		if not height then continue end
		local used = cell.Used + 1
		if not cell.Bodies[used] then
			local edge = if index == 1 then images.Left elseif index == Tune.CELLS then images.Right else images.Mid
			cell.Bodies[used] = floorWarning.NewPiece(edge, "CoreGiantBand")
			cell.Fills[used] = floorWarning.NewPiece(images.Fill, "CoreGiantBand")
		end
		cell.Used = used
		local down = frame + UP * (height - frame.Y + Look.LIFT + index % 2 * 0.005)
		local z0 = low + reach * (part - 1)
		local body, fill = cell.Bodies[used], cell.Fills[used]
		floorWarning.PlacePiece(body, down, -wide, wide, z0, z0 + reach, 0)
		floorWarning.MapTexture(body.Texture, wide, z0 + reach, -wide, wide, low, high)
		floorWarning.PlacePiece(fill, down, -wide, wide, z0, z0 + reach, Look.SWEEP_LIFT)
		floorWarning.MapTexture(fill.Texture, wide, z0 + reach, -wide, wide, low, high)
		floorWarning.PaintPiece(body, COLOR, 1)
		floorWarning.ShowPiece(body, true, into)
	end
end

local function paint(pieces: { floorWarning.TPiece }, used: number, tint: Color3, clear: number)
	for at = 1, used do
		floorWarning.PaintPiece(pieces[at], tint, clear)
	end
end

-- Laid round `ground` (his Root's place): the hand is on its first cell in `from` seconds and off its last in `to`.
function coreGiantBand.Show(ground: CFrame, from: number, to: number, inner: number, outer: number)
	if not creatureFx.IsNear(ground.Position, Tune.SEEN) then return end
	if #cells == 0 then build() end
	local into = folder
	if not into then return end
	startedAt, phase, isShown = clock, 0, true
	local drawnIn = (outer - inner) / (Tune.OUTER - Tune.INNER)
	wide = outer * math.sin(HALF)
	low = inner - (Tune.INNER * (1 - math.cos(HALF)) + Tune.MARGIN) * drawnIn
	high = outer + Tune.MARGIN * drawnIn
	for index, cell in cells do
		hideCell(cell, into)
		lay(cell, index, ground, into)
		cell.HitAt = from + (to - from) * (index - 0.5) / Tune.CELLS
		-- The front of the fill runs round the band and is at its end as the hand comes down at its beginning.
		cell.FillsAt = from * (index - 1) / Tune.CELLS
	end
	for index, id in shadeIds do
		local turn = math.rad(Tune.FROM + (Tune.TO - Tune.FROM) * (index - 0.5) / Tune.SHADES)
		local at = ground * (CFrame.Angles(0, turn, 0) * Vector3.new(0, 0, (inner + outer) / 2))
		coreLava.Shade(id, ETelegraphs.Circle, at, 0, (outer - inner) / 2 + 1, 0)
	end
end

function coreGiantBand.Hide()
	local into = folder
	if not isShown or not into then return end
	isShown = false
	for _, cell in cells do
		hideCell(cell, into)
	end
	for _, id in shadeIds do
		coreLava.Unshade(id)
	end
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantBand.Step(dt: number)
	clock += dt
	local into = folder
	if not isShown or not into then return end
	local age = clock - startedAt
	local first, last = cells[1], cells[Tune.CELLS]
	if age > last.HitAt + Look.IMPACT_SECONDS then
		coreGiantBand.Hide()
		return
	end
	phase += 2 * math.pi * floorWarning.PulseHz(math.min(age / first.HitAt, 1)) * dt
	for _, cell in cells do
		local used = cell.Used
		if used == 0 then continue end
		local struck = age - cell.HitAt
		if struck >= 0 then
			local t = struck / Look.IMPACT_SECONDS
			if t >= 1 then
				hideCell(cell, into)
				continue
			end
			local _, tint, clear = floorWarning.Impact(COLOR, t)
			paint(cell.Bodies, used, tint, clear)
			paint(cell.Fills, used, tint, clear)
			continue
		end
		local heat = floorWarning.Heat(-struck)
		local outline = floorWarning.OutlineTint(COLOR, phase, GLOW_PULSE, heat)
		paint(cell.Bodies, used, outline, floorWarning.PopClear(age))
		local filled = (age - cell.FillsAt) / Tune.FILLS
		if filled < 0 then continue end
		if not cell.IsFilled then
			cell.IsFilled = true
			for at = 1, used do
				floorWarning.ShowPiece(cell.Fills[at], true, into)
			end
		end
		paint(cell.Fills, used, floorWarning.FillTint(COLOR, math.max(heat, 0.9 * (1 - filled))), 0)
	end
end

return coreGiantBand
