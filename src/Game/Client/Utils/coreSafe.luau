-- The ground a giant's blow leaves safe, told on the floor: a honeycomb of pale light on dark glass, which hides the warning and the lava
-- under it, so that where to run is read at once. A strip (a gap in a ring, a way out between two hands), a wedge (what stands in a prism's
-- shadow) or a ring round his pool. Cut over the floor's heights like a warning, laid once and a few pieces a frame, and free while it stands but
-- for its breath; on its last second it blinks. With his tide up it lies on the platforms alone: green over lava would send
-- them into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)

local coreSafe = {}

-- Assets/effects/core/shatteredfx/textures/make_textures.py: the cells and the edge repeat, the ring is one picture.
coreSafe.IMAGES = {
	Cells = "rbxassetid://136951507263977",
	Edge = "rbxassetid://116009658791542",
	Flow = "rbxassetid://115572454650668",
	Ring = "rbxassetid://106566138114063",
}

local Tune = table.freeze({
	-- Over a warning's own fill, so it is read on top of it.
	LIFT = 0.45,
	EDGE_LIFT = 0.03,
	-- A mark is cut in rows this deep and each in lengths this wide, laid on the highest of what is under them; a step higher than STEP is a wall.
	ROW = 5,
	WIDE = 10,
	STEP = 1.6,
	-- On platforms: rows this deep, each only as wide as there is platform under the whole of it, and at least LEAST.
	PLATFORM_ROW = 2.5,
	LEAST = 1,
	-- Two blocks of one platform this near are one floor.
	SEAM = 0.4,
	-- TelegraphController's own steps over lava, and how high of it is no step any more.
	CRUST_STEP = 0.35,
	CRUST = 8,
	-- The crust is felt for this often: a plate of it is little wider.
	FEELS = 2.2,
	-- Neighbours as near in height lie as one.
	MERGE = 0.35,
	-- How many pieces are laid a frame, every mark together.
	A_FRAME = 2,
	-- The pictures' sizes in studs.
	CELL_U = 3,
	CELL_V = 5.25,
	EDGE_WIDE = 1.25,
	EDGE_LONG = 2,
	FLOW = 4,
	RING_ACROSS = 42,
	RING_OUTER = 20,
	-- The chevrons run this fast, a pixel at a time.
	FLOW_SPEED = 9,
	PIXEL = 1 / 8,
	-- It comes up out of white in COMES, goes in GOES, breathes at BREATH and blinks at BLINK for its last WARN seconds.
	COMES = 0.16,
	GOES = 0.18,
	BREATH = 0.8,
	DEPTH = 0.18,
	BLINK = 6,
	WARN = 1,
	STEPS = 12,
	SEEN = 260,
})
-- Pale mint: none of the violet that strikes, the red of the crowd nor the orange that burns.
-- Over 1: the place's own light is dark, and this is read as light. Little red in it: under the later stages' red light more of it came out white.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local COLOR = Color3.new(0.4, 2, 1.15)
local GLASS = Color3.fromRGB(12, 34, 38)
local GLASS_CLEAR = 0.1

-- `Strip` and `Wedge` run along the frame's +Z from its origin, `Ring` lies round it. Flow: chevrons along a strip, 1 its way or -1 back.
export type TShape =
	{ Kind: "Strip", Long: number, Wide: number, Flow: number? }
	| { Kind: "Wedge", Long: number, Near: number, Far: number }
	| { Kind: "Ring", Inner: number, Outer: number }

type TPiece = { Part: Part, Light: Texture, Flow: Texture? }
type TMark = {
	Shape: TShape,
	Pieces: { TPiece },
	From: number,
	EndsAt: number?,
	GoesAt: number?,
	Shown: number,
	Drifted: number,
	-- What is still to be laid.
	Owed: { () -> () },
	Laid: number,
}

local marks: { [any]: TMark } = {}
local leaving: { TMark } = {}
local folder: Folder? = nil
local clock = 0
-- The platforms that stand with a giant's tide up, nil with none on.
local platformsOf: (() -> { coreTide.TSlab }?)? = nil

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

local function newPiece(mark: TMark, picture: string, size: Vector3, frame: CFrame, isGlass: boolean): TPiece
	local part = Instance.new("Part")
	part.Name = "Safe"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = GLASS
	part.Transparency = if isGlass then GLASS_CLEAR else 1
	part.Size = size
	part.CFrame = frame
	local light = Instance.new("Texture")
	light.Face = Enum.NormalId.Top
	light.Texture = picture
	light.Color3 = COLOR
	light.Transparency = 1
	light.Parent = part
	local piece = { Part = part, Light = light, Flow = nil }
	table.insert(mark.Pieces, piece)
	part.Parent = folderOf()
	return piece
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

local function lifted(frame: CFrame, x: number, y: number, z: number): CFrame
	local at = frame * Vector3.new(x, 0, z)
	return CFrame.new(at.X, y, at.Z) * frame.Rotation
end

-- Cells from `x0` to `x1` at `z`, `deep` along, on ground `top` high; `flow` as TShape's.
local function layCells(
	mark: TMark,
	frame: CFrame,
	x0: number,
	x1: number,
	z: number,
	deep: number,
	top: number,
	flow: number?
)
	local piece = newPiece(
		mark,
		coreSafe.IMAGES.Cells,
		Vector3.new(x1 - x0, 0.05, deep),
		lifted(frame, (x0 + x1) / 2, top + Tune.LIFT, z),
		true
	)
	floorWarning.MapTexture(piece.Light, x1, z + deep / 2, 0, Tune.CELL_U, 0, Tune.CELL_V)
	if not flow then return end
	local arrows = piece.Light:Clone()
	arrows.Texture = coreSafe.IMAGES.Flow
	-- One of them across, in the middle.
	floorWarning.MapTexture(arrows, x1, z + deep / 2, -Tune.FLOW / 2, Tune.FLOW / 2, 0, Tune.FLOW * flow)
	arrows.StudsPerTileV = Tune.FLOW
	arrows.ZIndex = 2
	arrows.Parent = piece.Part
	piece.Flow = arrows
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

type TRun = { From: number, To: number, Top: number }

-- What a row has of the platforms, blocks of one floor joined.
local function layRowOnPlatforms(
	mark: TMark,
	slabs: { coreTide.TSlab },
	frame: CFrame,
	z: number,
	half: number,
	deep: number,
	flow: number?
)
	local runs: { TRun } = {}
	for _, slab in slabs do
		local middle = frame:PointToObjectSpace(Vector3.new(slab.X, slab.Y, slab.Z))
		if math.abs(middle.Z - z) > slab.Reach + deep or math.abs(middle.X) > slab.Reach + half then continue end
		local x, y, long = slab.HalfX, slab.HalfY, slab.HalfZ
		local corners = {
			frame:PointToObjectSpace(slab.Frame * Vector3.new(x, y, long)),
			frame:PointToObjectSpace(slab.Frame * Vector3.new(x, y, -long)),
			frame:PointToObjectSpace(slab.Frame * Vector3.new(-x, y, -long)),
			frame:PointToObjectSpace(slab.Frame * Vector3.new(-x, y, long)),
		}
		local a0, b0 = crossed(corners, z - deep / 2)
		local a1, b1 = crossed(corners, z + deep / 2)
		if not (a0 and b0 and a1 and b1) then continue end
		local from, to = math.max(a0, a1, -half), math.min(b0, b1, half)
		if to <= from then continue end
		local top = math.max(corners[1].Y, corners[2].Y, corners[3].Y, corners[4].Y) + frame.Position.Y
		table.insert(runs, { From = from, To = to, Top = top })
	end
	table.sort(runs, function(a, b)
		return a.From < b.From
	end)
	local open: TRun? = nil
	local function close()
		local run = open
		if run and run.To - run.From >= Tune.LEAST then
			layCells(mark, frame, run.From, run.To, z, deep, run.Top, flow)
		end
	end
	for _, run in runs do
		local last = open
		if last and run.From <= last.To + Tune.SEAM and math.abs(run.Top - last.Top) < Tune.STEP then
			last.To, last.Top = math.max(last.To, run.To), math.max(last.Top, run.Top)
			continue
		end
		close()
		open = run
	end
	close()
end

-- A row of cells `half` to either side at `z`, `deep` along, in as few pieces as its heights allow.
local function layRow(mark: TMark, frame: CFrame, z: number, half: number, deep: number, flow: number?)
	local slabs = platforms()
	if slabs then
		layRowOnPlatforms(mark, slabs, frame, z, half, deep, flow)
		return
	end
	local count = math.max(math.ceil(half * 2 / Tune.WIDE), 1)
	local each = half * 2 / count
	local from, top = nil :: number?, 0
	local function close(to: number)
		if from then layCells(mark, frame, from, to, z, deep, top, flow) end
		from = nil
	end
	for index = 1, count do
		local x0 = -half + (index - 1) * each
		local height = heightOf(frame, x0 + each / 2, z, each, deep)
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

-- The edge from `a` to `b` (studs in the frame, x and z), its inside on the left of that way, seen from above with x to the right.
local function layEdge(mark: TMark, frame: CFrame, a: Vector2, b: Vector2)
	local long = (b - a).Magnitude
	local slabs = platforms()
	local each = if slabs then Tune.PLATFORM_ROW else Tune.ROW * 1.5
	local count = math.max(math.round(long / each), 1)
	local way = (b - a) / long
	local yaw = math.atan2(way.X, way.Y)
	for index = 1, count do
		local mid = a + way * long * (index - 0.5) / count
		-- Inside of the line it draws.
		local inside = mid + Vector2.new(-way.Y, way.X) * (Tune.EDGE_WIDE / 2 - 0.3)
		local turned = frame * CFrame.new(inside.X, 0, inside.Y) * CFrame.Angles(0, yaw, 0)
		local height: number?
		if slabs then
			-- On one platform from end to end.
			local tip = turned.ZVector * (long / count / 2)
			local one, top = coreTide.SlabAt(slabs, turned.X + tip.X, turned.Z + tip.Z)
			local other, otherTop = coreTide.SlabAt(slabs, turned.X - tip.X, turned.Z - tip.Z)
			height = if one and other and one.Number == other.Number then math.max(top, otherTop) else nil
		else
			height = heightOf(turned, 0, 0, Tune.EDGE_WIDE, long / count)
		end
		if not height then continue end
		local piece = newPiece(
			mark,
			coreSafe.IMAGES.Edge,
			Vector3.new(Tune.EDGE_WIDE, 0.05, long / count),
			lifted(turned, 0, height + Tune.LIFT + Tune.EDGE_LIFT, 0),
			false
		)
		piece.Light.StudsPerTileU, piece.Light.StudsPerTileV = Tune.EDGE_WIDE, Tune.EDGE_LONG
	end
end

local function owe(mark: TMark, frame: CFrame, shape: TShape)
	local owed = mark.Owed
	local slabs = platforms()
	if shape.Kind == "Ring" then
		-- Round his pool it is all lava then.
		if slabs then return end
		local across = shape.Outer * 2 * Tune.RING_ACROSS / (Tune.RING_OUTER * 2)
		-- In quarters: his shelf's rim is not all of one height.
		for quarter = 0, 3 do
			table.insert(owed, function()
				local x, z = (quarter % 2 - 0.5) * across / 2, (quarter // 2 - 0.5) * across / 2
				local middle = (shape.Inner + shape.Outer) / 2 * 0.707
				local top: number? = nil
				for turn = 0, 2 do
					local angle = math.pi / 4 * turn
					local at = Vector3.new(
						math.sign(x) * middle * 1.41 * math.cos(angle),
						4,
						math.sign(z) * middle * 1.41 * math.sin(angle)
					)
					local _, floor = coreGiantGround.At(frame * at, true)
					if floor then top = math.max(top or floor.Y, floor.Y) end
				end
				if not top then return end
				local piece = newPiece(
					mark,
					coreSafe.IMAGES.Ring,
					Vector3.new(across / 2, 0.05, across / 2),
					lifted(frame, x, top + Tune.LIFT, z),
					false
				)
				local half = across / 2
				floorWarning.MapTexture(piece.Light, x + across / 4, z + across / 4, -half, half, -half, half)
			end)
		end
		return
	end
	local long = shape.Long
	local near = if shape.Kind == "Strip" then shape.Wide / 2 else shape.Near / 2
	local far = if shape.Kind == "Strip" then shape.Wide / 2 else shape.Far / 2
	local rows = math.max(math.round(long / (if slabs then Tune.PLATFORM_ROW else Tune.ROW)), 1)
	local deep = long / rows
	for index = 1, rows do
		table.insert(owed, function()
			-- As wide as its narrower end: the edge covers the rest.
			local half = near + (far - near) * (index - 1) / rows
			layRow(mark, frame, (index - 0.5) * deep, half, deep, if shape.Kind == "Strip" then shape.Flow else nil)
		end)
	end
	table.insert(owed, function()
		layEdge(mark, frame, Vector2.new(near, long * 0), Vector2.new(far, long))
		layEdge(mark, frame, Vector2.new(-far, long), Vector2.new(-near, 0))
	end)
	table.insert(owed, function()
		layEdge(mark, frame, Vector2.new(-near, 0), Vector2.new(near, 0))
		layEdge(mark, frame, Vector2.new(far, long), Vector2.new(-far, long))
	end)
end

local function drop(mark: TMark)
	for _, piece in mark.Pieces do
		piece.Part:Destroy()
	end
	table.clear(mark.Pieces)
end

-- `shape` lies in `frame` (level, its height only where to look for the floor) from now on; with `seconds` it blinks for the last of them and goes.
-- The same `id` again takes the last one's place.
function coreSafe.Show(id: any, shape: TShape, frame: CFrame, seconds: number?)
	coreSafe.Hide(id)
	if not creatureFx.IsNear(frame.Position, Tune.SEEN) then return end
	local ahead = frame.ZVector
	local flat = CFrame.new(frame.Position) * CFrame.Angles(0, math.atan2(ahead.X, ahead.Z), 0)
	local mark: TMark = {
		Shape = shape,
		Pieces = {},
		From = clock,
		EndsAt = if seconds then clock + seconds else nil,
		GoesAt = nil,
		Shown = -1,
		Drifted = 0,
		Owed = {},
		Laid = 0,
	}
	marks[id] = mark
	owe(mark, flat, shape)
end

-- It blinks from now on for `seconds` and goes.
function coreSafe.Warn(id: any, seconds: number)
	local mark = marks[id]
	if mark then mark.EndsAt = clock + seconds end
end

function coreSafe.Hide(id: any)
	local mark = marks[id]
	if not mark then return end
	marks[id] = nil
	mark.GoesAt = clock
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

-- How bright it is now, 0 to over 1.
local function brightOf(mark: TMark): number
	local bright = 1 - Tune.DEPTH * (0.5 - 0.5 * math.cos(2 * math.pi * Tune.BREATH * (clock - mark.From)))
	local endsAt = mark.EndsAt
	if endsAt and endsAt - clock < Tune.WARN then
		bright = if (endsAt - clock) * Tune.BLINK % 1 < 0.5 then 1 else 0.3
	end
	return bright * math.min((clock - mark.From) / Tune.COMES, 1)
end

local function paint(mark: TMark, bright: number)
	local shown = math.round(bright * Tune.STEPS)
	if shown ~= mark.Shown or mark.Laid ~= #mark.Pieces then
		mark.Shown, mark.Laid = shown, #mark.Pieces
		for _, piece in mark.Pieces do
			piece.Light.Transparency = 1 - shown / Tune.STEPS
			if piece.Flow then piece.Flow.Transparency = 1 - shown / Tune.STEPS end
		end
	end
	local shape = mark.Shape
	if shape.Kind ~= "Strip" or not shape.Flow then return end
	local drift = math.floor((clock - mark.From) * Tune.FLOW_SPEED / Tune.PIXEL)
	if drift == mark.Drifted then return end
	local by = (drift - mark.Drifted) * Tune.PIXEL * shape.Flow
	mark.Drifted = drift
	for _, piece in mark.Pieces do
		if piece.Flow then
			piece.Flow.OffsetStudsV += by
		end
	end
end

-- Once a frame, `dt` of the enemies' time.
function coreSafe.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	local left = Tune.A_FRAME
	for id, mark in marks do
		while left > 0 and #mark.Owed > 0 do
			left -= 1
			local lay = table.remove(mark.Owed, 1)
			if lay then lay() end
		end
		paint(mark, brightOf(mark))
		if mark.EndsAt and clock >= mark.EndsAt then coreSafe.Hide(id) end
	end
	for index = #leaving, 1, -1 do
		local mark = leaving[index]
		local gone = (clock - (mark.GoesAt or clock)) / Tune.GOES
		if gone < 1 then
			paint(mark, 1 - gone)
			for _, piece in mark.Pieces do
				if piece.Part.Transparency < 1 then
					piece.Part.Transparency = GLASS_CLEAR + (1 - GLASS_CLEAR) * math.min(gone, 0.99)
				end
			end
			continue
		end
		drop(mark)
		table.remove(leaving, index)
	end
end

return coreSafe
