-- Rows of big letters lettered as the billboards are (WorldWords: a white face whose lower half turns to the colour, an
-- ink outline, a block of the colour's deep tone under it), every letter a piece of its own so its owner can land them
-- one by one: what a name or a title presented over a scene is built from (UI/NameCard, UI/GameTitle). The owner poses
-- each letter (`Place`) from its scene's clock; nothing here runs on its own. Sizes are px of a 1080-tall screen.
--
-- Each kind of piece is a layer of its own (echo, blocks' ink, blocks, faces' ink, faces, shine), so no letter's ink or
-- block paints over its neighbour's face. A row that splits its faces draws them in two clipped halves, and never
-- turns a letter (ClipsDescendants does not clip a turned piece).
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

local LetterRows = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(14, 12, 18)
local FONT = Theme.Font.Display

LetterRows.WHITE = WHITE
LetterRows.INK = INK
LetterRows.FONT = FONT

local Tune = table.freeze({
	-- WorldWords' block, deep tone and face. Their ink is a share of the letter up to INK_MAX px: past it, on
	-- letters this big, it swallowed the block under them and the words read as all outline.
	DEEP_SHARE = 7 / 84,
	INK_MAX = 5,
	DEEP = 0.45,
	PALE = 0.62,
	PALER = 0.45,
	SMALL = 40,
	SMALL_PALE = 0.3,
	SMALL_PALER = 0.1,
	-- The shine's band: the colour this far to white, this many px either side of its middle on letters SHINE_SIZE
	-- px tall (in step with the size).
	SHINE_PALE = 0.2,
	SHINE_HALF = 34,
	SHINE_SIZE = 120,
	-- Written in steps: px, scale, see-through, white.
	PX_STEP = 0.5,
	SCALE_STEP = 0.01,
	ALPHA_STEP = 0.05,
	HOT_STEP = 0.1,
	-- The engine draws text no bigger than this: a bigger letter is drawn at it and scaled up.
	MAX_TEXT = 100,
	-- Room round a clipped half for what slides and scales in it, and round the echoes' group for how far they grow.
	CLIP_ROOM = 2400,
	ECHO_ROOM = 90,
})
LetterRows.Tune = Tune

export type TPose = {
	X: number,
	Y: number,
	Scale: number,
	Alpha: number,
	Hot: number,
	Lift: number,
	-- The block's share of its depth under the face (0: tucked under it), and how solid it is.
	Block: number,
	BlockAlpha: number,
}

export type TGlyph = {
	X: number,
	BoxWidth: number,
	Letter: string,
	-- A space takes its width in the row and draws nothing.
	IsSpace: boolean,
	-- Its order among the row's letters (spaces left out), from 0.
	Order: number,
	Blocks: { TextLabel },
	Faces: { TextLabel },
	Echoes: { TextLabel },
	EchoStrokes: { UIStroke },
	-- The inks round the block and round the face, which fade with them.
	BlockStrokes: { UIStroke },
	FaceStrokes: { UIStroke },
	Scales: { UIScale },
	-- The faces' gradients that turn hot (every face's; a top half's is white whatever it is).
	Gradients: { UIGradient },
	Shine: TextLabel?,
	ShineGradient: UIGradient?,
	Drawn: TPose,
	-- Each echo's stroke as last written.
	DrawnEcho: { number },
	DrawnShine: number,
}

export type TRow = {
	Frame: Frame,
	Scale: UIScale,
	Glyphs: { TGlyph },
	Text: string,
	Size: number,
	-- Its letters' scale over the size they are drawn at (MAX_TEXT).
	TextScale: number,
	Track: number,
	Deep: number,
	Ink: number,
	Width: number,
	Color: Color3,
	IsSmall: boolean,
	IsMeasured: boolean,
	-- The face's colours at each step of white (HOT_STEP), made once for every letter.
	HotColors: { [number]: ColorSequence },
	-- The echoes' groups, and how see-through each was last drawn.
	EchoGroups: { CanvasGroup },
	DrawnEchoSee: { number },
	-- The clipped halves' inner frames (a row that splits).
	Top: Frame?,
	Bottom: Frame?,
	-- Where its middle and its top rest in its parent, before what PlaceRow adds.
	BaseX: number,
	BaseY: number,
	DrawnHalves: Vector2,
	DrawnScale: number,
	DrawnOffset: Vector2,
}

export type TRowOptions = {
	Echoes: number,
	HasShine: boolean,
	HasHalves: boolean,
	-- Drawn as it is, never translated (the game's name); anything else is translated here, before it is cut into
	-- letters (UI/Translate's T).
	IsVerbatim: boolean?,
}

export type TSpark = {
	Frame: Frame,
	Stroke: UIStroke,
	From: Vector2,
	Velocity: Vector2,
	Life: number,
	Size: number,
	IsShown: boolean,
}

function LetterRows.Clamp01(value: number): number
	return math.clamp(value, 0, 1)
end
local clamp01 = LetterRows.Clamp01

function LetterRows.Decelerate(t: number): number
	local u = 1 - clamp01(t)
	return 1 - u * u * u
end

function LetterRows.Accelerate(t: number): number
	local u = clamp01(t)
	return u * u * u
end

function LetterRows.Bump(t: number): number
	if t <= 0 or t >= 1 then return 0 end
	return math.sin(math.pi * t)
end

function LetterRows.Stepped(value: number, step: number): number
	return math.round(value / step) * step
end
local stepped = LetterRows.Stepped

-- A shake that dies off from `at`: px either way on each axis.
function LetterRows.Shake(age: number, at: number, size: number, rate: number): Vector2
	local t = age - at
	if t < 0 then return Vector2.zero end
	local fade = math.exp(-t * rate)
	if fade < 0.02 then return Vector2.zero end
	return Vector2.new(math.sin(t * 61) * size * fade, math.sin(t * 47 + 1.3) * size * 0.7 * fade)
end

function LetterRows.Frame(name: string, zIndex: number, parent: Instance?): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BackgroundTransparency = 1
	made.BorderSizePixel = 0
	made.Size = UDim2.fromScale(1, 1)
	made.ZIndex = zIndex
	made.Parent = parent
	return made
end
local frame = LetterRows.Frame

-- A filled frame, hidden until its owner shows it.
function LetterRows.Solid(name: string, color: Color3, zIndex: number, parent: Instance): Frame
	local made = frame(name, zIndex, parent)
	made.BackgroundColor3 = color
	made.Visible = false
	return made
end

-- A plain bar lettered as the words are: a face of the colour's pale in ink, on a block of its deep tone.
function LetterRows.Bar(name: string, color: Color3, height: number, zIndex: number, parent: Instance): Frame
	local holder = frame(name, zIndex, parent)
	holder.Size = UDim2.fromOffset(0, height)
	local deep = math.max(2, math.round(height * 0.5))
	local blockFrame = frame("Block", zIndex, holder)
	blockFrame.BackgroundTransparency = 0
	blockFrame.BackgroundColor3 = color:Lerp(INK, Tune.DEEP)
	blockFrame.Position = UDim2.fromOffset(0, deep)
	local blockStroke = Instance.new("UIStroke")
	blockStroke.Color = INK
	blockStroke.Thickness = 3
	blockStroke.Parent = blockFrame
	local face = frame("Face", zIndex + 1, holder)
	face.BackgroundTransparency = 0
	face.BackgroundColor3 = color:Lerp(WHITE, Tune.PALE)
	local faceStroke = Instance.new("UIStroke")
	faceStroke.Color = INK
	faceStroke.Thickness = 3
	faceStroke.Parent = face
	return holder
end

function LetterRows.NewPose(): TPose
	return { X = 0, Y = 0, Scale = 1, Alpha = 0, Hot = 0, Lift = 0, Block = 1, BlockAlpha = 0 }
end

-- `pose` back to a letter at rest, solid and cool.
function LetterRows.ResetPose(pose: TPose): TPose
	pose.X, pose.Y, pose.Scale = 0, 0, 1
	pose.Alpha, pose.Hot, pose.Lift, pose.Block, pose.BlockAlpha = 1, 0, 0, 1, 1
	return pose
end

local function faceColors(color: Color3, hot: number, isSmall: boolean): ColorSequence
	local pale = color:Lerp(WHITE, if isSmall then Tune.SMALL_PALE else Tune.PALE):Lerp(WHITE, hot)
	local paler = color:Lerp(WHITE, if isSmall then Tune.SMALL_PALER else Tune.PALER):Lerp(WHITE, hot)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.51, pale),
		ColorSequenceKeypoint.new(1, paler),
	})
end

local function letterLabel(
	name: string,
	letter: string,
	textSize: number,
	color: Color3,
	zIndex: number,
	parent: Instance,
	glyph: TGlyph
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.AutoLocalize = false
	label.Text = letter
	label.TextSize = textSize
	label.TextColor3 = color
	label.TextTransparency = 1
	label.ZIndex = zIndex
	local scale = Instance.new("UIScale")
	scale.Parent = label
	table.insert(glyph.Scales, scale)
	label.Parent = parent
	return label
end

local function addStroke(label: TextLabel, thickness: number, color: Color3, list: { UIStroke }?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Transparency = 1
	stroke.Parent = label
	if list then table.insert(list, stroke) end
	return stroke
end

-- A row of lettered letters in its own frame (anchored at its top middle), hidden until posed; lay it out (`Lay`)
-- before the first pose.
function LetterRows.Build(
	parent: Instance,
	text: string,
	size: number,
	track: number,
	color: Color3,
	zIndex: number,
	options: TRowOptions
): TRow
	if not options.IsVerbatim then text = Translate.T(text) end
	local deep = math.max(1, math.round(size * Tune.DEEP_SHARE))
	local ink = math.clamp(math.round(size * Theme.INK_SHARE), 1, Tune.INK_MAX)
	local isSmall = size <= Tune.SMALL
	local deepColor = color:Lerp(INK, Tune.DEEP)
	local textSize = math.min(size, Tune.MAX_TEXT)
	local textScale = size / textSize
	local inkDrawn = ink / textScale

	local rowFrame = frame("Row", zIndex, parent)
	rowFrame.AnchorPoint = Vector2.new(0.5, 0)
	local rowScale = Instance.new("UIScale")
	rowScale.Parent = rowFrame

	local function layer(name: string, offset: number): Frame
		return frame(name, zIndex + offset, rowFrame)
	end
	-- Each echo in a group of its own: its letters' shapes merge there and the group fades as one, where letters
	-- fading one by one doubled up where they overlap.
	local echoGroups = {}
	local echoLayers = {}
	for index = 1, options.Echoes do
		local group = Instance.new("CanvasGroup")
		group.Name = "Echo" .. index
		group.BackgroundTransparency = 1
		group.BorderSizePixel = 0
		group.GroupTransparency = 1
		group.Visible = false
		group.ZIndex = zIndex
		group.Position = UDim2.fromOffset(-Tune.ECHO_ROOM, -Tune.ECHO_ROOM)
		group.Size = UDim2.new(1, 2 * Tune.ECHO_ROOM, 1, 2 * Tune.ECHO_ROOM)
		group.Parent = rowFrame
		local inner = frame("Inner", zIndex, group)
		inner.Position = UDim2.fromOffset(Tune.ECHO_ROOM, Tune.ECHO_ROOM)
		inner.Size = UDim2.new(1, -2 * Tune.ECHO_ROOM, 1, -2 * Tune.ECHO_ROOM)
		echoGroups[index] = group
		echoLayers[index] = inner
	end
	local blockInk = layer("BlockInk", 1)
	local block = layer("Block", 2)
	-- The faces' layers: whole, or a pair in each clipped half.
	local faceSets: { { Frame } } = {}
	local top, bottom = nil, nil
	if options.HasHalves then
		local function half(name: string, offset: number, isTop: boolean): Frame
			local clip = layer(name, offset)
			clip.ClipsDescendants = true
			local inner = frame("Inner", zIndex + offset, clip)
			if isTop then
				-- To the middle and a px past it: the lower half is drawn over that px.
				clip.Position = UDim2.fromOffset(-Tune.CLIP_ROOM, -size)
				clip.Size = UDim2.new(1, 2 * Tune.CLIP_ROOM, 0, size + size / 2 + 1)
				inner.Position = UDim2.fromOffset(Tune.CLIP_ROOM, size)
			else
				clip.Position = UDim2.fromOffset(-Tune.CLIP_ROOM, size / 2)
				clip.Size = UDim2.new(1, 2 * Tune.CLIP_ROOM, 0, size)
				inner.Position = UDim2.fromOffset(Tune.CLIP_ROOM, -size / 2)
			end
			inner.Size = UDim2.new(1, 0, 0, size + deep)
			return inner
		end
		top = half("Top", 3, true)
		bottom = half("Bottom", 5, false)
		faceSets = {
			{ frame("FaceInk", zIndex + 3, top), frame("Face", zIndex + 4, top) },
			{ frame("FaceInk", zIndex + 5, bottom), frame("Face", zIndex + 6, bottom) },
		}
	else
		faceSets = { { layer("FaceInk", 3), layer("Face", 4) } }
	end
	local shineLayer = if options.HasShine then layer("Shine", 7) else nil

	local row: TRow = {
		Frame = rowFrame,
		Scale = rowScale,
		Glyphs = {},
		Text = text,
		Size = size,
		TextScale = textScale,
		Track = track,
		Deep = deep,
		Ink = ink,
		Width = 0,
		Color = color,
		IsSmall = isSmall,
		IsMeasured = false,
		HotColors = {},
		EchoGroups = echoGroups,
		DrawnEchoSee = {},
		Top = top,
		Bottom = bottom,
		BaseX = 0,
		BaseY = 0,
		DrawnHalves = Vector2.zero,
		DrawnScale = 1,
		DrawnOffset = Vector2.zero,
	}

	local order = 0
	for _, code in utf8.codes(text) do
		local letter = utf8.char(code)
		local glyph: TGlyph = {
			X = 0,
			BoxWidth = 0,
			Letter = letter,
			IsSpace = letter == " ",
			Order = order,
			Blocks = {},
			Faces = {},
			Echoes = {},
			EchoStrokes = {},
			BlockStrokes = {},
			FaceStrokes = {},
			Scales = {},
			Gradients = {},
			Shine = nil,
			ShineGradient = nil,
			Drawn = LetterRows.NewPose(),
			DrawnEcho = {},
			DrawnShine = -2,
		}
		table.insert(row.Glyphs, glyph)
		if glyph.IsSpace then continue end
		order += 1

		for index, echoLayer in echoLayers do
			local echo = letterLabel("Echo" .. index, letter, textSize, WHITE, zIndex, echoLayer, glyph)
			echo.TextTransparency = 0
			local stroke = addStroke(echo, inkDrawn, WHITE)
			stroke.Transparency = 0
			glyph.Echoes[index] = echo
			glyph.EchoStrokes[index] = stroke
		end
		local blockInkLabel = letterLabel("BlockInk", letter, textSize, INK, zIndex + 1, blockInk, glyph)
		addStroke(blockInkLabel, inkDrawn, INK, glyph.BlockStrokes)
		table.insert(glyph.Blocks, blockInkLabel)
		table.insert(glyph.Blocks, letterLabel("Block", letter, textSize, deepColor, zIndex + 2, block, glyph))
		for _, set in faceSets do
			local faceInk = letterLabel("FaceInk", letter, textSize, INK, set[1].ZIndex, set[1], glyph)
			addStroke(faceInk, inkDrawn, INK, glyph.FaceStrokes)
			table.insert(glyph.Faces, faceInk)
			local face = letterLabel("Face", letter, textSize, WHITE, set[2].ZIndex, set[2], glyph)
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = 90
			gradient.Color = faceColors(color, 0, isSmall)
			gradient.Parent = face
			table.insert(glyph.Gradients, gradient)
			table.insert(glyph.Faces, face)
		end
		if shineLayer then
			local shine = letterLabel("Shine", letter, textSize, WHITE, zIndex + 7, shineLayer, glyph)
			shine.Visible = false
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(color:Lerp(WHITE, Tune.SHINE_PALE))
			gradient.Parent = shine
			glyph.Shine = shine
			glyph.ShineGradient = gradient
		end
		for _, uiScale in glyph.Scales do
			uiScale.Scale = textScale
		end
	end

	return row
end

-- Every letter's place along the row and its boxes' width, from the measures so far: again until `IsMeasured`.
function LetterRows.Lay(row: TRow)
	row.IsMeasured = TypedLine.Measure(row.Text, FONT)
	local size, ink = row.Size, row.Ink
	local x = 0
	for _, glyph in row.Glyphs do
		local advance = TypedLine.Advance(glyph.Letter, FONT, size)
		glyph.X = x + advance / 2
		x += advance + row.Track
		local boxWidth = math.ceil(advance) + 2 * ink
		if boxWidth == glyph.BoxWidth then continue end
		glyph.BoxWidth = boxWidth
		-- In the px the letters are drawn at, before their scale.
		local box = UDim2.fromOffset(boxWidth / row.TextScale, size / row.TextScale)
		for _, list in { glyph.Blocks, glyph.Faces, glyph.Echoes } do
			for _, label in list do
				label.Size = box
			end
		end
		local shine = glyph.Shine
		if shine then
			shine.Size = box
			-- The band is SHINE_HALF px either side of its middle, whatever the letter's width.
			local half = math.min(Tune.SHINE_HALF * size / Tune.SHINE_SIZE / boxWidth, 0.49)
			local gradient = glyph.ShineGradient :: UIGradient
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5 - half, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.5 + half, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		-- Moved: drawn again.
		glyph.Drawn.X = math.huge
	end
	row.Width = math.max(x - row.Track, 0)
	row.Frame.Size = UDim2.fromOffset(math.ceil(row.Width), size + row.Deep)
end

-- One letter drawn as `pose`, writing only what changed.
function LetterRows.Place(row: TRow, glyph: TGlyph, pose: TPose)
	if glyph.IsSpace then return end
	local drawn = glyph.Drawn
	local x = stepped(pose.X, Tune.PX_STEP)
	local y = stepped(pose.Y, Tune.PX_STEP)
	local scale = stepped(pose.Scale, Tune.SCALE_STEP)
	local alpha = stepped(clamp01(pose.Alpha), Tune.ALPHA_STEP)
	local hot = math.ceil(clamp01(pose.Hot) / Tune.HOT_STEP) * Tune.HOT_STEP
	local lift = stepped(pose.Lift, Tune.PX_STEP)
	local blockShare = stepped(clamp01(pose.Block), Tune.SCALE_STEP)
	local blockAlpha = stepped(clamp01(pose.BlockAlpha), Tune.ALPHA_STEP)

	local isMoved = x ~= drawn.X
		or y ~= drawn.Y
		or scale ~= drawn.Scale
		or lift ~= drawn.Lift
		or blockShare ~= drawn.Block
	if isMoved then
		local middle = row.Size / 2
		local centreX = glyph.X + x
		local face = UDim2.fromOffset(centreX, middle + y - lift * scale)
		for _, label in glyph.Faces do
			label.Position = face
		end
		local echo = UDim2.fromOffset(centreX, middle + y)
		for _, label in glyph.Echoes do
			label.Position = echo
		end
		local blockAt = UDim2.fromOffset(centreX, middle + y + row.Deep * blockShare * scale)
		for _, label in glyph.Blocks do
			label.Position = blockAt
		end
		local shine = glyph.Shine
		if shine then shine.Position = face end
	end
	if scale ~= drawn.Scale then
		local scaled = scale * row.TextScale
		for _, uiScale in glyph.Scales do
			uiScale.Scale = scaled
		end
	end
	if alpha ~= drawn.Alpha or blockAlpha ~= drawn.BlockAlpha then
		local faceSee = 1 - alpha
		local blockSee = 1 - alpha * blockAlpha
		for _, label in glyph.Faces do
			label.TextTransparency = faceSee
		end
		for _, label in glyph.Blocks do
			label.TextTransparency = blockSee
		end
		for _, stroke in glyph.FaceStrokes do
			stroke.Transparency = faceSee
		end
		for _, stroke in glyph.BlockStrokes do
			stroke.Transparency = blockSee
		end
		local shine = glyph.Shine
		if shine then shine.TextTransparency = faceSee end
	end
	if hot ~= drawn.Hot then
		local colors = row.HotColors[hot]
		if not colors then
			colors = faceColors(row.Color, hot, row.IsSmall)
			row.HotColors[hot] = colors
		end
		for _, gradient in glyph.Gradients do
			gradient.Color = colors
		end
	end

	drawn.X, drawn.Y, drawn.Scale = x, y, scale
	drawn.Alpha, drawn.Hot, drawn.Lift, drawn.Block, drawn.BlockAlpha = alpha, hot, lift, blockShare, blockAlpha
end

-- A white silhouette round the row, grown `grow` px past its ink and `alpha` solid: an echo thrown off it grows by the
-- same px on every side.
function LetterRows.Echo(row: TRow, index: number, grow: number, alpha: number)
	local group = row.EchoGroups[index]
	if not group then return end
	local see = 1 - stepped(clamp01(alpha), Tune.ALPHA_STEP)
	if see ~= row.DrawnEchoSee[index] then
		row.DrawnEchoSee[index] = see
		group.GroupTransparency = see
		group.Visible = see < 1
	end
	if see >= 1 then return end

	local thickness = stepped(row.Ink + math.max(grow, 0), 1)
	for _, glyph in row.Glyphs do
		local stroke = glyph.EchoStrokes[index]
		if not stroke or glyph.DrawnEcho[index] == thickness then continue end
		glyph.DrawnEcho[index] = thickness
		stroke.Thickness = thickness / row.TextScale
	end
end

-- The light across the row: its middle `at` px along it (gone off either end: hidden).
function LetterRows.ShineAt(row: TRow, at: number?)
	for _, glyph in row.Glyphs do
		local shine = glyph.Shine
		if not shine then continue end
		local value = -2
		if at then
			local u = (at - (glyph.X - glyph.BoxWidth / 2)) / glyph.BoxWidth
			if u > -0.6 and u < 1.6 then value = stepped(u - 0.5, 0.01) end
		end
		if value == glyph.DrawnShine then continue end
		glyph.DrawnShine = value
		shine.Visible = value > -2
		if value > -2 then (glyph.ShineGradient :: UIGradient).Offset = Vector2.new(value, 0) end
	end
end

-- The row moved `offset` px off its rest (BaseX, BaseY) and scaled whole; set DrawnOffset's X to math.huge after moving
-- its rest.
function LetterRows.PlaceRow(row: TRow, offset: Vector2, scale: number)
	offset = Vector2.new(stepped(offset.X, Tune.PX_STEP), stepped(offset.Y, Tune.PX_STEP))
	scale = stepped(scale, Tune.SCALE_STEP / 2)
	if offset ~= row.DrawnOffset then
		row.DrawnOffset = offset
		row.Frame.Position = UDim2.fromOffset(row.BaseX + offset.X, row.BaseY + offset.Y)
	end
	if scale ~= row.DrawnScale then
		row.DrawnScale = scale
		row.Scale.Scale = scale
	end
end

-- A row that splits: its faces' top halves `topX` px along, their lower halves `bottomX`.
function LetterRows.Halves(row: TRow, topX: number, bottomX: number)
	local value = Vector2.new(stepped(topX, Tune.PX_STEP), stepped(bottomX, Tune.PX_STEP))
	if value == row.DrawnHalves then return end
	row.DrawnHalves = value
	local top, bottom = row.Top, row.Bottom
	if top then top.Position = UDim2.fromOffset(Tune.CLIP_ROOM + value.X, row.Size) end
	if bottom then bottom.Position = UDim2.fromOffset(Tune.CLIP_ROOM + value.Y, -row.Size / 2) end
end

-- A pixel thrown off a landing: a square of `color` in ink, born at `from` px with `velocity`, gone after `life` s.
function LetterRows.Spark(
	parent: Instance,
	color: Color3,
	zIndex: number,
	from: Vector2,
	velocity: Vector2,
	life: number,
	size: number
): TSpark
	local spark = LetterRows.Solid("Spark", color, zIndex, parent)
	spark.AnchorPoint = Vector2.new(0.5, 0.5)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 2
	stroke.Transparency = 1
	stroke.Parent = spark
	return {
		Frame = spark,
		Stroke = stroke,
		From = from,
		Velocity = velocity,
		Life = life,
		Size = size,
		IsShown = false,
	}
end

-- Sparks `since` seconds after they were thrown (negative: not yet), against `drag`, falling at `gravity` px/s².
function LetterRows.StepSparks(sparks: { TSpark }, since: number, drag: number, gravity: number)
	local travel = (1 - math.exp(-drag * since)) / drag
	local fall = Vector2.new(0, 0.5 * gravity * since * since)
	for _, spark in sparks do
		local life = since / spark.Life
		local sparkFrame = spark.Frame
		local isShown = since >= 0 and life < 1
		if isShown ~= spark.IsShown then
			spark.IsShown = isShown
			sparkFrame.Visible = isShown
		end
		if not isShown then continue end
		local at = spark.From + spark.Velocity * travel + fall
		local fade = clamp01((life - 0.4) / 0.6)
		local see = stepped(fade * fade, Tune.ALPHA_STEP)
		local size = stepped(spark.Size * (1 - 0.35 * life), 1)
		sparkFrame.Position = UDim2.fromOffset(stepped(at.X, 1), stepped(at.Y, 1))
		sparkFrame.Size = UDim2.fromOffset(size, size)
		sparkFrame.BackgroundTransparency = see
		spark.Stroke.Transparency = see
	end
end

return LetterRows
