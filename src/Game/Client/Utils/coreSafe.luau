-- The ground a giant's blow leaves safe, told on the floor as the players' own landing zones are (floorWarning, upgradePodFx's): its rim whole round it, a
-- fill that runs out over it and is full as the blow lands, the flash as it is over; and over it an arrow that points down at it (podGuide's and the
-- lobby pads'). A strip (a way out between two hands), a wedge (a gap in a ring, what stands in a crystal's shadow) or a ring round his pool. With his
-- tide up it lies on the platforms alone, a rim round each: light over lava would send them into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local floorRims = require(script.Parent.floorRims)
local floorSign = require(script.Parent.floorSign)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)

local coreSafe = {}

local Look = floorWarning.Look
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PARKED = CFrame.new(0, -500, 0)

local Tune = table.freeze({
	-- Over an enemy's warning and its fill, so it is read on top of it (on a platform by less: one stands in it); the rim over the fill.
	LIFT = 0.42,
	PLATFORM_LIFT = 0.16,
	RIM_LIFT = 0.04,
	-- With no tide up it is cut in rows this deep and each in lengths this wide, laid on the highest of what is under them; a step higher than STEP is a
	-- wall.
	ROW = 5,
	WIDE = 10,
	STEP = 1.6,
	-- On platforms: rows this deep, each as wide as the platform is on the whole of it (the rim covers its ends), and at least LEAST.
	PLATFORM_ROW = 1.05,
	LEAST = 0.8,
	UNDER_RIM = 0.7,
	-- TelegraphController's own steps over lava, and how high of it is no step any more.
	CRUST_STEP = 0.35,
	CRUST = 8,
	-- The crust is felt for this often: a plate of it is little wider.
	FEELS = 2.2,
	-- Neighbours as near in height lie as one.
	MERGE = 0.35,
	-- How many pieces' work is done a frame, every mark together.
	A_FRAME = 7,
	-- The fill's bright front is so deep, of a picture this long.
	FRONT = 12,
	-- How see-through it is: the platform's own studs stay seen under it.
	FILL_CLEAR = 0.38,
	-- Of a whole platform, before any blow: its own floor is seen, coloured.
	TOP_CLEAR = 0.68,
	-- How bright: the arrow's own is Arrow.GLOW.
	RIM_GLOW = 1.25,
	FILL_GLOW = 1,
	-- The fill's front is so much brighter, going by its depth behind it.
	FRONT_GLOW = 0.7,
	-- How see-through the rim of ground is that a blow has still to go over before it is safe.
	WAITS_CLEAR = 0.5,
	-- Blown over or taken back.
	GOES = 0.18,
	SEEN = 260,
	STEPS = 24,
})
-- The arrow over it: podGuide's picture and its beat.
local Arrow = table.freeze({
	IMAGE = "rbxassetid://97160171812538",
	SIZE = Vector2.new(5.6, 5),
	-- Over whole platforms, four at once and one right by: smaller.
	SMALL = 0.62,
	LAYERS = 3,
	-- How high its tip stands over the floor (a player is 5), how far it bobs, and how high it drops in from.
	TIP = 6.6,
	BOB = 1.1,
	DROP = 9,
	DROPS_IN = 0.26,
	-- podGuide's: a pass of its light, how much of one it is lit, how it glows then and at rest.
	WAVE = 1.15,
	LIT_SHARE = 0.3,
	GLOW = 1.1,
	GLOW_LIT = 1.6,
	-- It goes to another place where that is this much nearer to the player, so fast (seconds to close two thirds).
	NEARER = 5,
	FOLLOW = 0.1,
	-- Not nearer to the end of the ground than this, where there is more of it.
	ASIDE = 3,
})
coreSafe.Color = floorSign.SAFE

-- What runs out over it from `Middle`: its ground is safe no sooner than the blow before has gone by there (`Opens`, seconds from now that one is `From`
-- studs out; nil: none before it), and no longer than till its own is by (`Closes`): what is filled is never struck. Till then its rim alone
-- lies there, dim: without it whoever waits for the one before has too little time to the next.
export type TFront = { Middle: Vector3, From: number, Speed: number, Deep: number, Opens: number?, Closes: number }

-- `Strip` and `Wedge` run along the frame's +Z from its origin, `Ring` lies round it.
export type TShape =
	{ Kind: "Strip", Long: number, Wide: number, Flow: number? }
	| { Kind: "Wedge", Long: number, Near: number, Far: number, Front: TFront? }
	| { Kind: "Ring", Inner: number, Outer: number }
	-- Whole platforms, all round, before any blow.
	| { Kind: "Platforms", Slabs: { coreTide.TSlab } }

type TStrip = floorSign.TStrip
-- A row of the fill, from where to where of its way, in the mark's frame; `Side` of a ring's quarter.
type TRow = { Strips: { TStrip }, X0: number, X1: number, Z0: number, Z1: number, Top: number, To: number, Far: number }
-- A place on it where a player can stand, and how much of it is round that.
type TSpot = { At: Vector3, Area: number, Far: number }
type TArrow = {
	Part: Part,
	Layers: { Beam },
	Color: Color3,
	Bright: number,
	Clear: number,
	Scale: number,
	Top: Attachment,
	Frame: CFrame,
}
type TMark = {
	Shape: TShape,
	Frame: CFrame,
	Lift: number,
	Rims: { TStrip },
	-- How far from its front's middle each of them reaches.
	RimFars: { number },
	Rows: { TRow },
	-- Of whole platforms: their tops.
	Tops: { TStrip },
	Spots: { TSpot },
	From: number,
	-- When it is over; when the blow lands (its fill is full).
	EndsAt: number?,
	BlowAt: number,
	GoesAt: number?,
	-- Whether it goes with the blow's flash, or is taken back.
	IsBlown: boolean,
	Phase: number,
	Owed: { () -> () },
	Arrow: TArrow?,
	ArrowAt: Vector3?,
	-- Since when it has one.
	ArrowFrom: number,
}

local marks: { [any]: TMark } = {}
local leaving: { TMark } = {}
local spareArrows: { TArrow } = {}
local folder: Folder? = nil
local host: BasePart? = nil
local clock = 0
local openRims: { TStrip }, waitingRims: { TStrip } = {}, {}
local movedParts: { BasePart }, movedFrames: { CFrame } = {}, {}
-- The platforms that stand with a giant's tide up, nil with none on.
local platformsOf: (() -> { coreTide.TSlab }?)? = nil

-- A giant on his feet has stepped them since this was last asked: the map does it in the frames that he does not.
local hasStepped = false

function coreSafe.BindPlatforms(get: () -> { coreTide.TSlab }?)
	platformsOf = get
end

local function platforms(): { coreTide.TSlab }?
	return if platformsOf then platformsOf() else nil
end

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "CoreSafe"
	made.Parent = Workspace
	folder = made
	return made
end

-- The highest of the ground under a piece `w` by `d` round `at` (its middle rules: what stands far over it is a wall), nil over a drop.
local function heightOf(frame: CFrame, x: number, z: number, w: number, d: number): number?
	local _, floor = coreGiantGround.At(frame * Vector3.new(x, 4, z), true)
	if not floor then return nil end
	local top = floor.Y
	for corner = 0, 3 do
		local at = Vector3.new(x + (corner % 2 - 0.5) * w * 0.9, 4, z + (corner // 2 - 0.5) * d * 0.9)
		local _, beside = coreGiantGround.At(frame * at, true)
		if beside and beside.Y > top and beside.Y - floor.Y < Tune.STEP then top = beside.Y end
	end
	-- Lava and its crust are uneven, and a warning goes up over them in steps: never under it.
	local highest = top
	local across, along = math.ceil((w + 1.5) / Tune.FEELS), math.ceil((d + 1.5) / Tune.FEELS)
	for i = 0, across do
		for j = 0, along do
			local at = frame * Vector3.new(x + (i / across - 0.5) * (w + 1.5), 0, z + (j / along - 0.5) * (d + 1.5))
			local crust = coreLava.MarkAt(at.X, at.Z)
			if crust and crust > highest and crust - floor.Y < Tune.CRUST then highest = crust end
		end
	end
	return if highest > top then top + math.ceil((highest - top) / Tune.CRUST_STEP) * Tune.CRUST_STEP else top
end

-- What carries the strips: in the world's own place and turn, so where they lie is where they are.
local function hostOf(): BasePart
	local found = host
	if found and found.Parent then return found end
	local made = Instance.new("Part")
	made.Name = "SafeGround"
	made.Anchored = true
	made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = false, false, false, false
	made.Transparency = 1
	made.Size = Vector3.one * 0.2
	made.CFrame = CFrame.identity
	made.Parent = folderOf()
	host = made
	return made
end

-- How far from the middle of what runs over it, and whether that spares a place there now.
local function farOf(mark: TMark, at: Vector3): number
	local front = if mark.Shape.Kind == "Wedge" then mark.Shape.Front else nil
	return if front then ((at - front.Middle) * FLAT).Magnitude else 0
end

-- `waits`: the blow before is still to go by there.
local function isOpen(mark: TMark, far: number): (boolean, boolean)
	local front = if mark.Shape.Kind == "Wedge" then mark.Shape.Front else nil
	if not front then return true, false end
	local age = clock - mark.From
	local isLeft = front.From + (age - front.Closes) * front.Speed < far
	if front.Opens and front.From + (age - front.Opens) * front.Speed - front.Deep < far then return false, isLeft end
	return isLeft, false
end

-- ============================== The rim

-- A strip of it from `a` to `b` (world, on the floor), the safe side on `inner`'s.
local function layRim(mark: TMark, a: Vector3, b: Vector3, inner: Vector3, top: number)
	local way = (b - a) * FLAT
	local long = way.Magnitude
	if long < 0.2 then return end
	local lift = mark.Lift + Tune.RIM_LIFT + #mark.Rims % 3 * 0.012
	local strip = floorRims.Strip(hostOf(), "SafeRim", a, b, inner, top, lift)
	table.insert(mark.Rims, strip)
	table.insert(mark.RimFars, math.max(farOf(mark, a), farOf(mark, b)))
end

local function layRims(mark: TMark, slabs: { coreTide.TSlab }, outline: { Vector3 })
	floorRims.Around(slabs, outline, function(a, b, inner, top)
		layRim(mark, a, b, inner, top)
	end)
end

-- With no tide up: along `a` to `b` in lengths, each as high as the floor there.
local function layRimOnFloor(mark: TMark, a: Vector3, b: Vector3, inner: Vector3)
	local way = (b - a) * FLAT
	local count = math.max(math.round(way.Magnitude / (Tune.ROW * 1.5)), 1)
	local turned = CFrame.lookAlong(Vector3.zero, way.Unit)
	for index = 1, count do
		local p, q = a:Lerp(b, (index - 1) / count), a:Lerp(b, index / count)
		local height = heightOf(turned + (p + q) / 2, 0, 0, floorRims.WIDE, way.Magnitude / count)
		if height then layRim(mark, p, q, inner, height) end
	end
end

-- ============================== The fill

-- A row of it from `x0` to `x1` at `z`, `deep` along, on ground `top` high.
local function layRow(mark: TMark, x0: number, x1: number, z: number, deep: number, top: number)
	local strip = floorSign.New(hostOf(), false, "SafeFill")
	table.insert(mark.Rows, {
		Strips = { strip },
		X0 = x0,
		X1 = x1,
		Z0 = z - deep / 2,
		Z1 = z + deep / 2,
		Top = top,
		To = -1,
		Far = math.max(
			farOf(mark, mark.Frame * Vector3.new(x0, 0, z + deep / 2)),
			farOf(mark, mark.Frame * Vector3.new(x1, 0, z + deep / 2))
		),
	})
end

-- Where the line at `z` crosses the four corners of a block (in the frame), nil where it does not.
local function crossed(corners: { Vector3 }, z: number): (number?, number?)
	local low: number?, high: number? = nil, nil
	for index, a in corners do
		local b = corners[index % 4 + 1]
		if (a.Z < z) == (b.Z < z) then continue end
		local x = a.X + (b.X - a.X) * (z - a.Z) / (b.Z - a.Z)
		low, high = math.min(low or x, x), math.max(high or x, x)
	end
	return low, high
end

-- What it reaches, and where a row on it begins and ends.
type TRun = { From: number, To: number, Left: number, Right: number, Top: number }

-- Where one stands best on it: the middle of each platform's share of it. Told of row after row.
local function stand(mark: TMark, run: TRun, z: number, deep: number)
	local at = mark.Frame * Vector3.new((run.Left + run.Right) / 2, 0, z)
	at = Vector3.new(at.X, run.Top, at.Z)
	local area = (run.Right - run.Left) * deep
	for _, spot in mark.Spots do
		-- As long as its rows go on over one floor.
		local reach = math.sqrt(spot.Area) / 2 + deep + 2.5
		if ((spot.At - at) * FLAT).Magnitude > reach or math.abs(spot.At.Y - at.Y) > Tune.STEP then continue end
		spot.At = (spot.At * spot.Area + at * area) / (spot.Area + area)
		spot.Area += area
		spot.Far = farOf(mark, spot.At)
		return
	end
	table.insert(mark.Spots, { At = at, Area = area, Far = farOf(mark, at) })
end

-- What a row has of the platforms, blocks of one floor joined.
local function layRowOnPlatforms(mark: TMark, slabs: { coreTide.TSlab }, z: number, half: number, deep: number)
	local frame = mark.Frame
	local runs: { TRun } = {}
	for _, slab in slabs do
		local middle = frame:PointToObjectSpace(Vector3.new(slab.X, slab.Y, slab.Z))
		if math.abs(middle.Z - z) > slab.Reach + deep or math.abs(middle.X) > slab.Reach + half then continue end
		local corners = floorRims.TopsOf(slab)
		local top = math.max(corners[1].Y, corners[2].Y, corners[3].Y, corners[4].Y)
		for index, corner in corners do
			corners[index] = frame:PointToObjectSpace(corner)
		end
		-- Where its edge runs aslant, a row ends by its shorter side, as far as the rim covers; blocks are joined by all they reach.
		local a0, b0 = crossed(corners, z - deep / 2)
		local a1, b1 = crossed(corners, z + deep / 2)
		local x0, x1 = crossed(corners, z)
		x0, x1 = x0 or a0 or a1, x1 or b0 or b1
		if not x0 or not x1 then continue end
		local from, to = math.min(a0 or x0, a1 or x0, x0), math.max(b0 or x1, b1 or x1, x1)
		for _, corner in corners do
			if math.abs(corner.Z - z) < deep / 2 then
				from, to = math.min(from, corner.X), math.max(to, corner.X)
			end
		end
		local left = math.min(math.max(a0 or x0, a1 or x0), x0 + Tune.UNDER_RIM)
		local right = math.max(math.min(b0 or x1, b1 or x1), x1 - Tune.UNDER_RIM)
		left, right = math.max(left, -half), math.min(right, half)
		if math.min(to, half) > math.max(from, -half) then
			table.insert(runs, { From = from, To = to, Left = left, Right = right, Top = top })
		end
	end
	table.sort(runs, function(a, b)
		return a.From < b.From
	end)
	local open: TRun? = nil
	local function close()
		local run = open
		if not run or run.Right - run.Left < Tune.LEAST then return end
		layRow(mark, run.Left, run.Right, z, deep, run.Top)
		stand(mark, run, z, deep)
	end
	for _, run in runs do
		local last = open
		if last and run.From <= last.To + floorRims.SEAM and math.abs(run.Top - last.Top) < Tune.STEP then
			last.To, last.Top = math.max(last.To, run.To), math.max(last.Top, run.Top)
			last.Left, last.Right = math.min(last.Left, run.Left), math.max(last.Right, run.Right)
			continue
		end
		close()
		open = run
	end
	close()
end

-- A row `half` to either side at `z`, `deep` along, in as few pieces as its heights allow.
local function layRowOnFloor(mark: TMark, z: number, half: number, deep: number)
	local count = math.max(math.ceil(half * 2 / Tune.WIDE), 1)
	local each = half * 2 / count
	local from, top = nil :: number?, 0
	local function close(to: number)
		if from then layRow(mark, from, to, z, deep, top) end
		from = nil
	end
	for index = 1, count do
		local x0 = -half + (index - 1) * each
		local height = heightOf(mark.Frame, x0 + each / 2, z, each, deep)
		if from and (not height or math.abs(height - top) > Tune.MERGE) then close(x0) end
		if height then
			if from then
				top = math.max(top, height)
			else
				from, top = x0, height
			end
		end
	end
	close(half)
end

-- A ring round his pool, in short straight strips: his shelf's rim is not all of one height. No fill: it is no way to run to.
local SIDES = 20
local function around(frame: CFrame, far: number, turn: number): Vector3
	return frame.Position + Vector3.new(math.cos(turn * 2 * math.pi), 0, math.sin(turn * 2 * math.pi)) * far
end

local function layRing(mark: TMark, outer: number)
	for side = 1, SIDES do
		table.insert(mark.Owed, function()
			local a, b = around(mark.Frame, outer, (side - 1) / SIDES), around(mark.Frame, outer, side / SIDES)
			local out = ((a + b) / 2 - mark.Frame.Position) * FLAT
			layRimOnFloor(mark, a, b, -out.Unit)
		end)
	end
end

local function owe(mark: TMark)
	local shape, frame, owed = mark.Shape, mark.Frame, mark.Owed
	if shape.Kind == "Platforms" then
		table.insert(owed, function()
			for index, slab in shape.Slabs do
				local own = slab.Frame * CFrame.new(0, slab.HalfY + mark.Lift + index * 0.008, 0)
				table.insert(mark.Spots, { At = own.Position, Area = slab.HalfX * slab.HalfZ, Far = 0 })
				local strip = floorSign.New(hostOf(), false, "SafeTop")
				local half = own.ZVector * slab.HalfZ
				floorSign.Lay(strip, own.Position - half, own.Position + half, own.YVector, slab.HalfX * 2)
				floorSign.Show(strip, true)
				table.insert(mark.Tops, strip)
			end
			layRims(mark, shape.Slabs, floorRims.ALL)
		end)
		return
	end
	local slabs = platforms()
	if shape.Kind == "Ring" then
		-- Round his pool it is all lava then.
		if not slabs then layRing(mark, shape.Outer) end
		return
	end
	local long = shape.Long
	local near = if shape.Kind == "Strip" then shape.Wide / 2 else shape.Near / 2
	local far = if shape.Kind == "Strip" then shape.Wide / 2 else shape.Far / 2
	local outline = {
		frame * Vector3.new(-near, 0, 0),
		frame * Vector3.new(near, 0, 0),
		frame * Vector3.new(far, 0, long),
		frame * Vector3.new(-far, 0, long),
	}
	if slabs then
		-- The rim first: it is what is read.
		table.insert(owed, function()
			layRims(mark, slabs, outline)
		end)
	else
		local middle = frame * Vector3.new(0, 0, long / 2)
		for index, a in outline do
			local b = outline[index % 4 + 1]
			local way = ((b - a) * FLAT).Unit
			local inner = Vector3.new(way.Z, 0, -way.X)
			if inner:Dot((middle - a) * FLAT) < 0 then inner = -inner end
			table.insert(owed, function()
				layRimOnFloor(mark, a, b, inner)
			end)
		end
	end
	local rows = math.max(math.round(long / (if slabs then Tune.PLATFORM_ROW else Tune.ROW)), 1)
	local deep = long / rows
	for index = 1, rows do
		table.insert(owed, function()
			-- As wide as its narrower end: the rim covers the rest.
			local half = near + (far - near) * (if far > near then index - 1 else index) / rows
			local z = (index - 0.5) * deep
			if slabs then
				layRowOnPlatforms(mark, slabs, z, half, deep)
			else
				layRowOnFloor(mark, z, half, deep)
			end
		end)
	end
end

-- ============================== The arrow

-- Upright Beams: they turn to the camera round the vertical by themselves, and take none of the place's light, so it is the same sign under any. Its
-- picture is see-through in its middle, so it is laid LAYERS times.
local function newArrow(): TArrow
	local part = Instance.new("Part")
	part.Name = "SafeArrow"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = PARKED
	local tip, top = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = UP * Arrow.SIZE.Y
	tip.Parent, top.Parent = part, part
	local layers = {}
	for index = 1, Arrow.LAYERS do
		local beam = Instance.new("Beam")
		-- The picture's own tip is at its start.
		beam.Attachment0, beam.Attachment1 = tip, top
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightInfluence, beam.LightEmission = 0, 0
		beam.Texture = Arrow.IMAGE
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength, beam.TextureSpeed = 1, 0
		beam.Width0, beam.Width1 = Arrow.SIZE.X, Arrow.SIZE.X
		beam.Color = ColorSequence.new(coreSafe.Color)
		beam.Transparency = NumberSequence.new(1)
		beam.ZOffset = index * 0.02
		beam.Parent = part
		layers[index] = beam
	end
	part.Parent = folderOf()
	return {
		Part = part,
		Layers = layers,
		Color = coreSafe.Color,
		Bright = 1,
		Clear = 1,
		Scale = 1,
		Top = top,
		Frame = PARKED,
	}
end

local function drawArrow(arrow: TArrow, frame: CFrame, bright: number, clear: number, scale: number)
	if scale ~= arrow.Scale then
		arrow.Scale = scale
		arrow.Top.Position = UP * Arrow.SIZE.Y * scale
		for _, beam in arrow.Layers do
			beam.Width0, beam.Width1 = Arrow.SIZE.X * scale, Arrow.SIZE.X * scale
		end
	end
	clear = math.round(clear * Tune.STEPS) / Tune.STEPS
	if clear ~= arrow.Clear then
		arrow.Clear = clear
		for _, beam in arrow.Layers do
			beam.Transparency = NumberSequence.new(clear)
		end
	end
	if bright ~= arrow.Bright then
		arrow.Bright = bright
		for _, beam in arrow.Layers do
			beam.Brightness = bright
		end
	end
	if arrow.Color ~= coreSafe.Color then
		arrow.Color = coreSafe.Color
		for _, beam in arrow.Layers do
			beam.Color = ColorSequence.new(coreSafe.Color)
		end
	end
	if frame ~= arrow.Frame then
		arrow.Frame = frame
		table.insert(movedParts, arrow.Part)
		table.insert(movedFrames, frame)
	end
end

local function freeArrow(mark: TMark)
	local arrow = mark.Arrow
	if not arrow then return end
	mark.Arrow = nil
	drawArrow(arrow, PARKED, 1, 1, arrow.Scale)
	table.insert(spareArrows, arrow)
end

-- The place on it nearest to the player: of the platforms', or along its middle.
local function standsAt(mark: TMark): Vector3?
	local camera = Workspace.CurrentCamera
	local player = if camera then camera.Focus.Position else mark.Frame.Position
	local shape = mark.Shape
	if shape.Kind == "Ring" then return nil end
	if shape.Kind ~= "Platforms" and not platforms() then
		local row = mark.Rows[1]
		if not row then return nil end
		local along = mark.Frame:PointToObjectSpace(player).Z
		local at = mark.Frame
			* Vector3.new(0, 0, math.clamp(along, Arrow.ASIDE, math.max(shape.Long - Arrow.ASIDE, Arrow.ASIDE)))
		return Vector3.new(at.X, row.Top, at.Z)
	end
	local most = 0
	for _, spot in mark.Spots do
		most = math.max(most, spot.Area)
	end
	local best: Vector3?, far = nil, math.huge
	for _, spot in mark.Spots do
		-- No corner of a platform where there is a whole one.
		if spot.Area < most * 0.3 or not isOpen(mark, spot.Far) then continue end
		local off = ((spot.At - player) * FLAT).Magnitude
		if mark.ArrowAt and ((spot.At - mark.ArrowAt) * FLAT).Magnitude < Arrow.NEARER then
			off -= Arrow.NEARER
		end
		if off < far then
			best, far = spot.At, off
		end
	end
	return best
end

local function stepArrow(mark: TMark, dt: number, clear: number)
	local wants = if mark.GoesAt then mark.ArrowAt else standsAt(mark)
	if not wants then
		freeArrow(mark)
		mark.ArrowAt = nil
		return
	end
	local last = mark.ArrowAt
	if not last then mark.ArrowFrom = clock end
	local at = if last then last:Lerp(wants, 1 - math.exp(-dt / Arrow.FOLLOW)) else wants
	if (at - wants).Magnitude < 0.02 then at = wants end
	mark.ArrowAt = at
	local arrow = mark.Arrow
	if not arrow then
		arrow = table.remove(spareArrows) or newArrow()
		mark.Arrow = arrow
	end
	local age = clock - mark.ArrowFrom
	local comes = math.clamp(age / Arrow.DROPS_IN, 0, 1)
	-- Down with the light and slowly up again.
	local phase = age / Arrow.WAVE % 1
	local lit = if phase < Arrow.LIT_SHARE then 1 - phase / Arrow.LIT_SHARE else 0
	lit = math.round(lit * lit * Tune.STEPS) / Tune.STEPS
	local high = Arrow.TIP + Arrow.BOB * (0.5 - 0.5 * math.cos(2 * math.pi * phase)) + Arrow.DROP * (1 - comes) ^ 2
	local bright = Arrow.GLOW + (Arrow.GLOW_LIT - Arrow.GLOW) * math.max(lit, 1 - comes)
	drawArrow(
		arrow :: TArrow,
		CFrame.new(at + UP * high),
		bright,
		math.max(clear, 1 - comes),
		if mark.Shape.Kind == "Platforms" then Arrow.SMALL else 1
	)
end

-- ============================== All of it

local function drop(mark: TMark)
	for _, strip in mark.Rims do
		floorSign.Drop(strip)
	end
	for _, row in mark.Rows do
		floorSign.Drop(row.Strips[1])
	end
	for _, strip in mark.Tops do
		floorSign.Drop(strip)
	end
	table.clear(mark.Tops)
	table.clear(mark.Rims)
	table.clear(mark.Rows)
	freeArrow(mark)
end

-- `shape` lies in `frame` (level, its height only where to look for the floor) from now on; with `seconds` it is over then. The blow lands in `blow`
-- seconds (nil: as it is over): its fill is full by then. The same `id` again takes the last one's place.
function coreSafe.Show(id: any, shape: TShape, frame: CFrame, seconds: number?, blow: number?)
	coreSafe.Hide(id)
	if not creatureFx.IsNear(frame.Position, Tune.SEEN) then return end
	local ahead = frame.ZVector
	local flat = CFrame.new(frame.Position) * CFrame.Angles(0, math.atan2(ahead.X, ahead.Z), 0)
	local mark: TMark = {
		Shape = shape,
		Frame = flat,
		Lift = if platforms() or shape.Kind == "Platforms" then Tune.PLATFORM_LIFT else Tune.LIFT,
		Rims = {},
		RimFars = {},
		Rows = {},
		Tops = {},
		Spots = {},
		From = clock,
		EndsAt = if seconds then clock + seconds else nil,
		BlowAt = clock + math.max(blow or seconds or 0, 0),
		GoesAt = nil,
		IsBlown = false,
		Phase = 0,
		Owed = {},
		Arrow = nil,
		ArrowAt = nil,
		ArrowFrom = clock,
	}
	marks[id] = mark
	owe(mark)
end

-- It is over in `seconds`.
function coreSafe.Warn(id: any, seconds: number)
	local mark = marks[id]
	if mark then mark.EndsAt = clock + seconds end
end

function coreSafe.Hide(id: any)
	local mark = marks[id]
	if not mark then return end
	marks[id] = nil
	mark.GoesAt = clock
	mark.IsBlown = clock >= mark.BlowAt
	table.insert(leaving, mark)
end

function coreSafe.Clear()
	for _, mark in marks do
		drop(mark)
	end
	for _, mark in leaving do
		drop(mark)
	end
	table.clear(marks)
	table.clear(leaving)
end

-- All of them let go of, each to go out by itself: a scene that begins with no cut.
function coreSafe.LetGo()
	for id in marks do
		coreSafe.Hide(id)
	end
end

-- The fill as far as `front` studs along it.
local function fillTo(mark: TMark, front: number)
	for _, row in mark.Rows do
		if front <= row.Z0 + 0.05 then continue end
		floorSign.Show(row.Strips[1], (isOpen(mark, row.Far)))
		if row.To >= row.Z1 then continue end
		row.To = math.min(row.Z1, front)
		local frame, x = mark.Frame, (row.X0 + row.X1) / 2
		local up = UP * (row.Top + mark.Lift - frame.Y)
		floorSign.Lay(
			row.Strips[1],
			frame * Vector3.new(x, 0, row.Z0) + up,
			frame * Vector3.new(x, 0, row.To) + up,
			UP,
			row.X1 - row.X0
		)
	end
end

local function paint(mark: TMark, clear: number, glow: number, fillClear: number, front: number, heat: number)
	table.clear(openRims)
	table.clear(waitingRims)
	for index, strip in mark.Rims do
		local isOn, waits = isOpen(mark, mark.RimFars[index])
		floorSign.Show(strip, isOn or waits)
		table.insert(if waits then waitingRims else openRims, strip)
	end
	floorSign.Paint(openRims, coreSafe.Color, clear, Tune.RIM_GLOW * glow, heat)
	-- Where to go next, and no safe ground yet: its line alone, dim.
	floorSign.Paint(waitingRims, coreSafe.Color, math.max(clear, Tune.WAITS_CLEAR), 1, 0)
	floorSign.Paint(mark.Tops, coreSafe.Color, math.max(clear, Tune.TOP_CLEAR), 1, 0)
	for _, row in mark.Rows do
		-- The bright front, in a few steps of depth.
		local near = math.round(math.clamp(1 - (front - row.Z1) / Tune.FRONT, 0, 1) * 4) / 4
		floorSign.Paint(row.Strips, coreSafe.Color, fillClear, Tune.FILL_GLOW + Tune.FRONT_GLOW * near * near, heat)
	end
end

local function stepMark(mark: TMark, dt: number)
	local shape = mark.Shape
	local age, left = clock - mark.From, mark.BlowAt - clock
	local share = if mark.BlowAt > mark.From then math.clamp(age / (mark.BlowAt - mark.From), 0, 1) else 1
	local front = share * (if shape.Kind == "Strip" or shape.Kind == "Wedge" then shape.Long else 0)
		+ (if share >= 1 then Tune.FRONT else 0)
	fillTo(mark, front)
	mark.Phase += 2 * math.pi * floorWarning.PulseHz(share) * dt
	-- White-hot as it lands, and its own again while the blow goes over.
	local heat = if left > 0 then floorWarning.Heat(left) else Look.WARN_HEAT * math.exp(left * 11)
	heat = math.round(heat * Tune.STEPS) / Tune.STEPS
	local glow = Look.GLOW_BASE + Look.GLOW_PULSE * (0.5 + 0.5 * math.cos(math.round(mark.Phase * 4) / 4))
	paint(mark, floorWarning.PopClear(age), glow, Tune.FILL_CLEAR, front, heat)
	stepArrow(mark, dt, 0)
end

-- Gone with the blow's flash, or taken back. False once it is.
local function stepLeaving(mark: TMark, dt: number): boolean
	local gone = clock - (mark.GoesAt or clock)
	local t = gone / (if mark.IsBlown then Look.IMPACT_SECONDS else Tune.GOES)
	if t >= 1 then return false end
	local heat, clear = 0, t
	if mark.IsBlown then
		-- The blow's flash: white-hot, back to its colour as it fades.
		local _, _, faded = floorWarning.Impact(coreSafe.Color, t)
		heat, clear = 1 - t, faded
	end
	heat, clear = math.round(heat * Tune.STEPS) / Tune.STEPS, math.round(clear * Tune.STEPS) / Tune.STEPS
	paint(mark, clear, 1 + heat, math.max(clear, Tune.FILL_CLEAR), math.huge, heat)
	stepArrow(mark, dt, t)
	return true
end

-- Once a frame, `dt` of the enemies' time.
function coreSafe.Step(dt: number)
	hasStepped = true
	clock += dt
	if dt <= 0 then return end
	local left = Tune.A_FRAME
	for id, mark in marks do
		while left > 0 and #mark.Owed > 0 do
			left -= 1
			local lay = table.remove(mark.Owed, 1)
			if lay then lay() end
		end
		stepMark(mark, dt)
		if mark.EndsAt and clock >= mark.EndsAt then coreSafe.Hide(id) end
	end
	for index = #leaving, 1, -1 do
		if stepLeaving(leaving[index], dt) then continue end
		drop(leaving[index])
		table.remove(leaving, index)
	end
	if #movedParts == 0 then return end
	Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(movedParts)
	table.clear(movedFrames)
end

-- Once a frame, for a mark that stands with no giant to step it.
function coreSafe.StepAlone(dt: number)
	if not hasStepped then coreSafe.Step(dt) end
	hasStepped = false
end

return coreSafe
