-- A line of text that types itself in, lettered as the world's billboard words are (WorldWords): each letter four
-- labels, its block's ink, its block in the deep tone, its face's ink and its face, white over its middle and its
-- colour under it, every kind in a layer of its own so no letter's ink or block paints over its neighbour's face. A
-- letter revealed stamps down from over its place a size over its own, its face lifted off its block and white hot,
-- landing on it and cooling to its colours; the words in a `<font color>` take their own colour and bob along the word,
-- rocking; a light can cross the line (Shine) and its letters can hop (Hop); it falls out letter by letter, tipping,
-- or breaks up as a voice cut off. The caller reveals letters at its own pace and steps the motion from its clock, so a
-- line at rest writes nothing.
--
-- Each character's advance in a font is measured once (`Warm`), and lines are laid out from those: no measure yields.
-- Every letter carries its own UITextSizeConstraint, so TextSizeController leaves it alone while its size moves.
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local TextSizeBoost = require(script.Parent.TextSizeBoost)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

export type TLayout = {
	-- The column the rows wrap to, the letters' size and a row's height, in screen px.
	Width: number,
	TextSize: number,
	LineHeight: number,
}

-- How far a plain letter's lower half goes toward white: "Pale", the billboards' own (calm words under lit ones), or
-- "Deep", the lettered words' at a card's size (a name in its speaker's colour). A lit word's is always Deep.
export type TPalette = "Pale" | "Deep"

export type TLine = {
	-- The four layers in one frame: the caller parents and places it. Anchored at its left middle, sized to the rows.
	Root: Frame,
	Layout: (layout: TLayout) -> (),
	-- Puts a line on with nothing revealed and lays it out; `accent` colours its plain letters.
	Set: (richText: string, accent: Color3) -> (),
	Rows: () -> number,
	-- The widest row, in px.
	Width: () -> number,
	Count: () -> number,
	Revealed: () -> number,
	-- The extra seconds after letter `index` before the next one types: a sentence holds longer than a clause, and a
	-- run of marks ("?!", "...") holds once, at its end.
	HoldAfter: (index: number) -> number,
	-- Reveals the first `count` letters; returns how many of the new ones are not spaces.
	Reveal: (count: number) -> number,
	-- Every letter up jumps, one after another along the line, flashing white.
	Hop: () -> (),
	-- A light crosses the letters up, left to right, once.
	Shine: () -> (),
	FallOut: () -> (),
	Cut: () -> (),
	Hide: () -> (),
	-- One frame of the motion; returns whether any letter is still moving.
	Step: (dt: number) -> boolean,
}

type TGlyphState = "Hidden" | "Appearing" | "Shown" | "Falling" | "Cutting"

type TGlyph = {
	-- Its block's ink, its block, its face's ink and its face, each with its cap; the two inks' strokes; the face's
	-- gradient, whose Offset pushes the white down over the whole face (hot). Empty until it is first revealed (dress).
	Labels: { TextLabel },
	Caps: { UITextSizeConstraint },
	Strokes: { UIStroke },
	Gradient: UIGradient?,
	State: TGlyphState,
	-- Seconds into its stamp, its fall or its break-up; a fall waits out a negative age first.
	Age: number,
	-- Seconds into its hop (nil: none), which waits out a negative age first.
	HopAge: number?,
	-- Its resting centre in the layers, in px.
	X: number,
	Y: number,
	Letter: string,
	-- Its labels' size, the gradient its face is in and its block's tone, and the size it stamps down from.
	Box: UDim2,
	Sequence: ColorSequence?,
	Tone: Color3,
	Pop: number,
	-- What the light crossing tints its face to at its middle.
	Shine: Color3,
	IsWave: boolean,
	IsMoving: boolean,
	Index: number,
	DrawnX: number,
	DrawnY: number,
	DrawnLift: number,
	DrawnRotation: number,
	DrawnSize: number,
	DrawnAlpha: number,
	DrawnHot: number,
	DrawnShine: number,
	DrawnText: string,
	DrawnBox: UDim2?,
	DrawnSequence: ColorSequence?,
}

local WHITE = Color3.new(1, 1, 1)
-- The billboards' ink (WorldWords, Lettered).
local INK = Color3.fromRGB(14, 12, 18)
local LAYER_NAMES = table.freeze({ "BlockInk", "Block", "FaceInk", "Face" })

local SENTENCE_MARKS = table.freeze({ ["."] = true, ["!"] = true, ["?"] = true })
local CLAUSE_MARKS = table.freeze({ [","] = true, [";"] = true, [":"] = true })
-- Marks that land harder: a shout or a question.
local LOUD_MARKS = table.freeze({ ["!"] = true, ["?"] = true })
-- What never starts a row in Japanese or Chinese: closing marks, small kana and the long vowel's stroke.
local NEVER_FIRST: { [string]: boolean } = {}
for _, code in
	utf8.codes(
		"、。，．・：；！？）」』】〕》〉…ー々ぁぃぅぇぉっゃゅょァィゥェォッャュョ,.!?:;)"
	)
do
	NEVER_FIRST[utf8.char(code)] = true
end
-- What a cut voice's letters flicker to.
local STATIC = table.freeze({ "#", "%", "/", "_", "=", "-", "+", "*", "\\", ":" })

local Tune = table.freeze({
	-- Advance as a share of the TextSize: a generous stand-in until a character is measured.
	Advance = 0.62,
	MeasureSize = 100,
	-- How many 0.05 s waits a line gives its new letters to be measured before it is laid out on what it has.
	MeasureTries = 40,
	-- The billboards' lettering (WorldWords, Lettered): the block DeepShare of the size under the face, in the accent
	-- DeepTone of the way to ink; the ink InkShare of the size, InkMax px at most; the face's lower half Pale..Paler of
	-- the way to white (Pale), or DeepPale..DeepPaler (Deep, and a lit word).
	DeepShare = 7 / 84,
	DeepTone = 0.45,
	InkMax = 4,
	Pale = 0.62,
	Paler = 0.45,
	DeepPale = 0.3,
	DeepPaler = 0.1,
	-- A letter's stamp: from PopSize times its own (LitPop in a lit word, LoudPop for a ! or ?) down to it over
	-- PopSeconds, easing to a stop, falling the last Drop of its size with its face Lift of it off its block, in over
	-- AlphaSeconds, white cooling over CoolSeconds.
	PopSize = 1.5,
	LitPop = 1.7,
	LoudPop = 2,
	PopSeconds = 0.2,
	Drop = 0.35,
	Lift = 0.12,
	AlphaSeconds = 0.06,
	CoolSeconds = 0.35,
	-- The lit words bob WaveShare of their size, the bob travelling along the word (radians a second, and between
	-- letters), each letter rocking Rock degrees with it.
	WaveShare = 0.07,
	WaveFrequency = 5,
	WavePhase = 0.55,
	Rock = 3,
	-- A hop: each letter jumps HopShare of its size over HopSeconds, HopStagger after the one before, its face
	-- HopLift of it off its block at the top, growing HopGrow, flashing white.
	HopShare = 0.3,
	HopLift = 0.06,
	HopGrow = 0.1,
	HopSeconds = 0.3,
	HopStagger = 0.035,
	-- A light crossing (Lettered's Shine): its middle runs from ShineBand before the first letter to ShineBand past the
	-- last over ShineSeconds, tinting a face its colour ShinePale of the way to white at its middle and not at all
	-- ShineBand (in letters' sizes) off it, in ShineStep steps.
	ShineSeconds = 0.55,
	ShineBand = 2.2,
	ShinePale = 0.2,
	ShineStep = 0.25,
	-- Falling out: the letters start FallSpread apart in all, each dropping FallShare of its size over FallSeconds,
	-- faster as it goes, tipping FallTip degrees (every other one the other way), and fading.
	FallSpread = 0.14,
	FallSeconds = 0.22,
	FallShare = 0.45,
	FallTip = 14,
	-- A cut voice: for CutSeconds every letter jitters up to JitterShare of its size, flickers to static and drops out,
	-- more of them as it goes, changing CutRate times a second.
	CutSeconds = 0.34,
	CutRate = 24,
	JitterShare = 0.16,
	StaticChance = 0.4,
	-- The pause after a sentence and after a clause: a voiced line is timed to its voice, so they stay short.
	SentenceHold = 0.1,
	ClauseHold = 0.05,
	-- Written in steps: degrees, white.
	RotationStep = 0.5,
	HotStep = 0.125,
})

-- A letter is still arriving until both its stamp and its cooling are over.
local ARRIVE_SECONDS = math.max(Tune.PopSeconds, Tune.CoolSeconds)

local TypedLine = {}

-- How long a line takes to fall out, the last letter's start included, and to break up.
TypedLine.FALL_SECONDS = Tune.FallSpread + Tune.FallSeconds
TypedLine.CUT_SECONDS = Tune.CutSeconds

-- ===== Measuring =====

-- Each character's advance as a share of the TextSize, by font.
local advancesByFont: { [string]: { [string]: number } } = {}

local function fontKey(font: Font): string
	return `{font.Family}|{font.Weight.Name}|{font.Style.Name}`
end

local function advancesOf(font: Font): { [string]: number }
	local key = fontKey(font)
	local existing = advancesByFont[key]
	if existing then return existing end
	local made: { [string]: number } = {}
	advancesByFont[key] = made
	return made
end

local function measureWidth(params: GetTextBoundsParams, text: string): number?
	params.Text = text
	local isOk, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return if isOk then bounds.X else nil
end

-- Fonts whose ASCII set is measured or being measured, and letters outside it being measured, by font.
local warmFonts: { [string]: boolean } = {}
local measuring: { [string]: { [string]: boolean } } = {}

-- Measures the printable ASCII set in `font` on a thread of its own (GetTextBoundsAsync yields while the font is
-- fetched). Lines set before it ends are laid out with the stand-in for what is not measured yet.
function TypedLine.Warm(font: Font)
	local key = fontKey(font)
	if warmFonts[key] then return end
	warmFonts[key] = true
	local advances = advancesOf(font)
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = font
		-- The measure gets the Text Size setting's boost and the drawn letters do not (each holds its own cap).
		params.Size = math.max(1, Tune.MeasureSize - TextSizeBoost())
		params.Width = 1e6
		for code = 33, 126 do
			local letter = string.char(code)
			local width = measureWidth(params, letter)
			if width then advances[letter] = width / Tune.MeasureSize end
		end
		-- A space alone measures as nothing: it is the gap it opens between two letters.
		local spaced, packed = measureWidth(params, "I I"), measureWidth(params, "II")
		if spaced and packed then advances[" "] = (spaced - packed) / Tune.MeasureSize end
		params:Destroy()
	end)
end

-- Measures the letters of `text` (plain) that are not measured in `font` yet, the ASCII set's outsiders (a times sign,
-- an arrow) too, on a thread of its own; returns whether every one of them is measured now.
function TypedLine.Measure(text: string, font: Font): boolean
	TypedLine.Warm(font)
	local advances = advancesOf(font)
	local key = fontKey(font)
	local pending = measuring[key]
	if not pending then
		pending = {}
		measuring[key] = pending
	end
	local isMeasured = true
	local asked: { string } = {}
	for _, code in utf8.codes(text) do
		local letter = utf8.char(code)
		if advances[letter] then continue end
		isMeasured = false
		-- The ASCII set (the space too) is the warm's to measure.
		if code <= 126 or pending[letter] then continue end
		pending[letter] = true
		table.insert(asked, letter)
	end
	if #asked == 0 then return isMeasured end

	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = font
		params.Size = math.max(1, Tune.MeasureSize - TextSizeBoost())
		params.Width = 1e6
		for _, letter in asked do
			-- Measured as nothing (a failed fetch) it keeps the stand-in for good rather than being asked again.
			local width = measureWidth(params, letter)
			advances[letter] = if width then width / Tune.MeasureSize else Tune.Advance
		end
		params:Destroy()
	end)

	return false
end

-- How wide `letter` is in `font` at `size` px (a stand-in until it is measured).
function TypedLine.Advance(letter: string, font: Font, size: number): number
	return (advancesOf(font)[letter] or Tune.Advance) * size
end

-- How wide `text` (plain) is in `font` at `size` px.
function TypedLine.Width(text: string, font: Font, size: number): number
	local advances = advancesOf(font)
	local width = 0
	for _, code in utf8.codes(text) do
		width += (advances[utf8.char(code)] or Tune.Advance) * size
	end
	return width
end

-- ===== Reading =====

-- Splits a line into its letters as they are drawn and revealed, and each letter's colour from a `<font color>` round
-- it (false outside one): a `<br/>` is a letter (its row break), other tags are not.
local function read(richText: string, letters: { string }, colors: { Color3 | false }): number
	table.clear(letters)
	table.clear(colors)
	local count = 0
	local colorStack: { Color3 } = {}

	local position = 1
	while position <= #richText do
		local tagStart, tagEnd = string.find(richText, "<[^>]+>", position)
		local run = string.sub(richText, position, if tagStart then tagStart - 1 else #richText)
		for _, code in utf8.codes(run) do
			count += 1
			letters[count] = utf8.char(code)
			colors[count] = colorStack[#colorStack] or false
		end
		if not tagStart or not tagEnd then break end

		local tag = string.sub(richText, tagStart, tagEnd)
		local hex = string.match(tag, "^<font[^>]*color%s*=%s*[\"']#?(%x%x%x%x%x%x)")
		if hex then
			table.insert(colorStack, Color3.fromHex(hex))
		elseif string.match(tag, "^<font") then
			table.insert(colorStack, colorStack[#colorStack] or WHITE)
		elseif tag == "</font>" then
			table.remove(colorStack)
		elseif string.match(tag, "^<br") then
			count += 1
			letters[count] = "\n"
			colors[count] = false
		end
		position = tagEnd + 1
	end

	return count
end

-- ===== A line =====

-- Whether `letter` is kana or a Han character (U+3000 to U+9FFF, by its first byte): they are written with no spaces.
local function isUnspaced(letter: string): boolean
	local lead = string.byte(letter)
	return lead ~= nil and lead >= 0xE3 and lead <= 0xE9
end

-- Whether a row may end between two letters with no space there.
local function canBreak(before: string, after: string): boolean
	return (isUnspaced(before) or isUnspaced(after)) and not NEVER_FIRST[after]
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function stepped(value: number, step: number): number
	return math.round(value / step) * step
end

local function layer(name: string, zIndex: number, parent: Frame): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

-- The face's gradient: white over its middle, `accent` `pale` to `paler` of the way to white under it.
local function faceColors(accent: Color3, pale: number, paler: number): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.51, accent:Lerp(WHITE, pale)),
		ColorSequenceKeypoint.new(1, accent:Lerp(WHITE, paler)),
	})
end

-- A line of letters in `font`, its four layers at `zIndex` to `zIndex + 3`; `palette` its plain letters' (Pale when
-- nil).
function TypedLine.new(font: Font, zIndex: number, palette: TPalette?): TLine
	local root = Instance.new("Frame")
	root.Name = "TypedLine"
	root.AnchorPoint = Vector2.new(0, 0.5)
	root.BackgroundTransparency = 1
	root.ZIndex = zIndex
	local layers = table.create(4)
	for slot, name in LAYER_NAMES do
		layers[slot] = layer(`{name}s`, zIndex + slot - 1, root)
	end
	local advances = advancesOf(font)
	local isDeep = palette == "Deep"

	-- The line, per letter (reused between lines); `count` of them are live.
	local letters: { string } = {}
	local colors: { Color3 | false } = {}
	local count = 0
	local revealed = 0
	-- Counts the lines set, so a measure that comes back for an older one lays nothing out.
	local setAt = 0
	local rows = 1
	local widest = 0
	local glyphs: { TGlyph } = {}
	-- Letters mid-stamp, mid-hop, mid-fall or breaking up: the only ones a step writes besides the wave and the light.
	local moving: { TGlyph } = {}
	-- The line's lit letters, which bob once they are up.
	local waving: { TGlyph } = {}
	local waveClock = 0
	local cutTick = 0
	-- Seconds into the light's crossing (none past ShineSeconds).
	local shineAge = math.huge

	local width = 0
	local textSize = 0
	local lineH = 0
	local deep = 0
	-- Where the light's middle is along the line now (far off while none crosses).
	local shineMiddle = math.huge
	-- Each face's gradient, made once, by its colour's hex and palette: a Color3 key is its object, and each line reads
	-- its lit colours afresh.
	local gradients: { [string]: ColorSequence } = {}

	local function gradientOf(accent: Color3, isLit: boolean): ColorSequence
		local isDeepFace = isLit or isDeep
		local key = if isDeepFace then accent:ToHex() .. "D" else accent:ToHex()
		local existing = gradients[key]
		if existing then return existing end
		local sequence = if isDeepFace
			then faceColors(accent, Tune.DeepPale, Tune.DeepPaler)
			else faceColors(accent, Tune.Pale, Tune.Paler)
		gradients[key] = sequence
		return sequence
	end

	-- Its four labels, made as it is first revealed.
	local function build(glyph: TGlyph)
		local labels, caps, strokes = glyph.Labels, glyph.Caps, glyph.Strokes
		for slot, name in LAYER_NAMES do
			local label = Instance.new("TextLabel")
			label.Name = name
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.AutoLocalize = false
			label.BackgroundTransparency = 1
			label.FontFace = font
			label.Text = ""
			label.TextColor3 = if slot == 4 then WHITE else INK
			label.Visible = false
			label.ZIndex = zIndex + slot - 1
			-- Its own cap, in before the label reaches PlayerGui: TextSizeController skips a label that has one.
			local cap = Instance.new("UITextSizeConstraint")
			cap.Parent = label
			if slot == 1 or slot == 3 then
				local stroke = Instance.new("UIStroke")
				stroke.Color = INK
				stroke.LineJoinMode = Enum.LineJoinMode.Round
				stroke.Parent = label
				table.insert(strokes, stroke)
			end
			label.Parent = layers[slot]
			labels[slot] = label
			caps[slot] = cap
		end
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Parent = labels[4]
		glyph.Gradient = gradient
		glyph.DrawnText = ""
	end

	local function newGlyph(index: number): TGlyph
		return {
			Labels = {},
			Caps = {},
			Strokes = {},
			Gradient = nil,
			State = "Hidden",
			Age = 0,
			HopAge = nil,
			X = 0,
			Y = 0,
			Letter = "",
			Box = UDim2.new(),
			Sequence = nil,
			Tone = INK,
			Pop = Tune.PopSize,
			Shine = WHITE,
			IsWave = false,
			IsMoving = false,
			Index = index,
			DrawnX = 0 / 0,
			DrawnY = 0 / 0,
			DrawnLift = 0 / 0,
			DrawnRotation = 0 / 0,
			DrawnSize = -1,
			DrawnAlpha = -1,
			DrawnHot = -1,
			DrawnShine = 0,
			DrawnText = "",
			DrawnBox = nil,
			DrawnSequence = nil,
		}
	end

	local function setShown(glyph: TGlyph, isShown: boolean)
		for _, label in glyph.Labels do
			label.Visible = isShown
		end
	end

	-- Draws a letter `dx`, `dy` px off its rest with its face `lift` px over its block, turned `rotation`, at `size` px,
	-- `alpha` clear, `hot` of the way to white and `shine` of the way to the light's tint, writing only what changed.
	local function draw(
		glyph: TGlyph,
		dx: number,
		dy: number,
		lift: number,
		rotation: number,
		size: number,
		alpha: number,
		hot: number,
		shine: number
	)
		local labels = glyph.Labels
		-- A space, never revealed.
		if not labels[1] then return end
		local x = math.round(glyph.X + dx)
		local y = math.round(glyph.Y + dy)
		lift = math.round(lift)
		rotation = stepped(rotation, Tune.RotationStep)
		size = math.round(size)
		alpha = math.clamp(alpha, 0, 1)
		hot = math.clamp(stepped(hot, Tune.HotStep), 0, 1)
		if x ~= glyph.DrawnX or y ~= glyph.DrawnY or lift ~= glyph.DrawnLift then
			glyph.DrawnX, glyph.DrawnY, glyph.DrawnLift = x, y, lift
			local block = UDim2.fromOffset(x, y + deep)
			local face = UDim2.fromOffset(x, y - lift)
			labels[1].Position = block
			labels[2].Position = block
			labels[3].Position = face
			labels[4].Position = face
		end
		if rotation ~= glyph.DrawnRotation then
			glyph.DrawnRotation = rotation
			for _, label in labels do
				label.Rotation = rotation
			end
		end
		if size ~= glyph.DrawnSize then
			glyph.DrawnSize = size
			for slot, label in labels do
				label.TextSize = size
				glyph.Caps[slot].MaxTextSize = size
			end
			local ink = math.clamp(math.round(size * Theme.INK_SHARE), 1, Tune.InkMax)
			for _, stroke in glyph.Strokes do
				stroke.Thickness = ink
			end
		end
		if alpha ~= glyph.DrawnAlpha then
			glyph.DrawnAlpha = alpha
			for _, label in labels do
				label.TextTransparency = alpha
			end
			for _, stroke in glyph.Strokes do
				stroke.Transparency = alpha
			end
		end
		if hot ~= glyph.DrawnHot then
			glyph.DrawnHot = hot
			local gradient = glyph.Gradient
			if gradient then gradient.Offset = Vector2.new(0, 0.5 * hot) end
		end
		shine = math.clamp(stepped(shine, Tune.ShineStep), 0, 1)
		if shine ~= glyph.DrawnShine then
			glyph.DrawnShine = shine
			labels[4].TextColor3 = WHITE:Lerp(glyph.Shine, shine)
		end
	end

	local function setText(glyph: TGlyph, text: string)
		if text == glyph.DrawnText then return end
		glyph.DrawnText = text
		for _, label in glyph.Labels do
			label.Text = text
		end
	end

	local function drawBox(glyph: TGlyph)
		local box = glyph.Box
		if box == glyph.DrawnBox then return end
		glyph.DrawnBox = box
		for _, label in glyph.Labels do
			label.Size = box
		end
	end

	-- Puts its letter on its labels, as it is revealed: a whole line's at once, as it was said, were 70 ms of one frame on
	-- a phone (performance/bench/LOOP.md).
	local function dress(glyph: TGlyph)
		if not glyph.Labels[1] then build(glyph) end
		setText(glyph, glyph.Letter)
		drawBox(glyph)
		local sequence, gradient = glyph.Sequence, glyph.Gradient
		if not sequence or not gradient or sequence == glyph.DrawnSequence then return end
		glyph.DrawnSequence = sequence
		gradient.Color = sequence
		glyph.Labels[2].TextColor3 = glyph.Tone
	end

	local function startMoving(glyph: TGlyph)
		if glyph.IsMoving then return end
		glyph.IsMoving = true
		table.insert(moving, glyph)
	end

	local function advance(index: number): number
		return (advances[letters[index]] or Tune.Advance) * textSize
	end

	-- How far the light tints a letter now.
	local function shineOn(glyph: TGlyph): number
		local band = Tune.ShineBand * textSize
		-- Down a row it comes a little later, so the light runs on along the line.
		local across = glyph.X + (glyph.Y / math.max(lineH, 1) - 0.5) * band
		return math.max(0, 1 - math.abs(across - shineMiddle) / band)
	end

	-- Draws a letter where everything on it puts it now (stamp, fall, hop, wave, light); returns whether it still
	-- moves on its own (a wave and a light are the line's).
	local function pose(glyph: TGlyph, dt: number): boolean
		local state = glyph.State
		local dy, lift, rotation, scale, alpha, hot = 0, 0, 0, 1, 0, 0
		local isMoving = false
		if glyph.IsWave and state ~= "Falling" then
			local phase = waveClock * Tune.WaveFrequency - glyph.Index * Tune.WavePhase
			dy -= math.sin(phase) * Tune.WaveShare * textSize
			rotation += math.cos(phase) * Tune.Rock
		end

		local hopAge = glyph.HopAge
		if hopAge then
			hopAge += dt
			if hopAge >= Tune.HopSeconds then
				glyph.HopAge = nil
			else
				glyph.HopAge = hopAge
				isMoving = true
				if hopAge > 0 then
					local u = hopAge / Tune.HopSeconds
					local arc = math.sin(math.pi * u)
					dy -= arc * Tune.HopShare * textSize
					lift += arc * Tune.HopLift * textSize
					scale += Tune.HopGrow * arc
					hot = math.max(hot, 1 - u)
				end
			end
		end

		if state == "Appearing" then
			local age = glyph.Age
			if age >= ARRIVE_SECONDS then
				glyph.State = "Shown"
			else
				isMoving = true
				local pop = easeOut(age / Tune.PopSeconds)
				scale *= glyph.Pop + (1 - glyph.Pop) * pop
				dy -= Tune.Drop * textSize * (1 - pop)
				lift += Tune.Lift * textSize * (1 - pop)
				alpha = 1 - math.clamp(age / Tune.AlphaSeconds, 0, 1)
				hot = math.max(hot, 1 - easeOut(age / Tune.CoolSeconds))
			end
		elseif state == "Falling" then
			local age = glyph.Age
			if age >= Tune.FallSeconds then
				glyph.State = "Hidden"
				setShown(glyph, false)
				return false
			end
			isMoving = true
			-- Waiting its turn it stays where it was.
			if age >= 0 then
				local u = age / Tune.FallSeconds
				dy += u * u * Tune.FallShare * textSize
				rotation += u * Tune.FallTip * (if glyph.Index % 2 == 0 then 1 else -1)
				alpha = u
			end
		end
		draw(glyph, 0, dy, lift, rotation, textSize * scale, alpha, hot, shineOn(glyph))
		return isMoving
	end

	-- Wraps the line at whole words to the column and puts every letter at its resting centre, rows from the left.
	local function lay()
		-- Pass one: every letter's row. A word goes whole onto the next row when it does not fit; where a language is
		-- written with no spaces each letter is a word, with the marks that close it.
		local rowOf = table.create(count)
		local row = 1
		local x = 0
		local index = 1
		widest = 0
		while index <= count do
			local letter = letters[index]
			if letter == "\n" then
				rowOf[index] = row
				row += 1
				x = 0
				index += 1
			elseif letter == " " then
				rowOf[index] = row
				x += advance(index)
				index += 1
			else
				local wordEnd = index
				local wordW = 0
				while wordEnd <= count and letters[wordEnd] ~= " " and letters[wordEnd] ~= "\n" do
					if wordEnd > index and canBreak(letters[wordEnd - 1], letters[wordEnd]) then break end
					wordW += advance(wordEnd)
					wordEnd += 1
				end
				if x > 0 and x + wordW > width then
					row += 1
					x = 0
				end
				for letterIndex = index, wordEnd - 1 do
					rowOf[letterIndex] = row
					x += advance(letterIndex)
				end
				widest = math.max(widest, x)
				index = wordEnd
			end
		end
		rows = row

		-- Pass two: the centres. A letter's box is its advance and its ink by its size: the gradient spans the box, so
		-- its white ends at the letter's middle. The face rides DEEP over the row's middle, its block under it.
		local ink = math.clamp(math.round(textSize * Theme.INK_SHARE), 1, Tune.InkMax)
		local currentRow = 0
		for letterIndex = 1, count do
			local glyph = glyphs[letterIndex]
			local letterRow = rowOf[letterIndex]
			if letterRow ~= currentRow then
				currentRow = letterRow
				x = 0
			end
			local w = advance(letterIndex)
			glyph.Box = UDim2.fromOffset(math.ceil(w) + 2 * ink, textSize)
			glyph.X = math.round(x + w / 2)
			glyph.Y = math.round((letterRow - 0.5) * lineH - deep / 2)
			if glyph.State ~= "Hidden" and glyph.Labels[1] then drawBox(glyph) end
			glyph.DrawnX = 0 / 0
			if glyph.State == "Shown" then pose(glyph, 0) end
			x += w
		end

		root.Size = UDim2.fromOffset(math.ceil(widest), rows * lineH)
	end

	local function hide()
		table.clear(moving)
		shineAge = math.huge
		shineMiddle = math.huge
		for _, glyph in glyphs do
			glyph.State = "Hidden"
			glyph.HopAge = nil
			glyph.IsMoving = false
			setShown(glyph, false)
		end
	end

	-- Starts letters `from` to `to` arriving.
	local function reveal(from: number, to: number): number
		local letterCount = 0
		for index = from, to do
			local glyph = glyphs[index]
			if glyph.State ~= "Hidden" then continue end
			local letter = letters[index]
			if letter == " " or letter == "\n" then
				glyph.State = "Shown"
				continue
			end
			letterCount += 1
			glyph.State = "Appearing"
			glyph.Age = 0
			dress(glyph)
			pose(glyph, 0)
			setShown(glyph, true)
			startMoving(glyph)
		end
		return letterCount
	end

	local function stepCut(glyph: TGlyph, isTick: boolean): boolean
		local u = glyph.Age / Tune.CutSeconds
		if u >= 1 then
			glyph.State = "Hidden"
			setShown(glyph, false)
			setText(glyph, glyph.Letter)
			return true
		end
		if not isTick then return false end
		local jitter = math.round(textSize * Tune.JitterShare)
		local isGone = math.random() < u
		local isStatic = math.random() < Tune.StaticChance
		setText(glyph, if isStatic then STATIC[math.random(#STATIC)] else glyph.Letter)
		local alpha = if isGone then 1 else math.random() * 0.5 * u
		draw(glyph, math.random(-jitter, jitter), math.random(-1, 1), 0, 0, textSize, alpha, 0, 0)
		return false
	end

	local function step(dt: number): boolean
		local cutBefore = cutTick
		cutTick += dt * Tune.CutRate
		local isCutTick = math.floor(cutTick) ~= math.floor(cutBefore)
		local isShining = shineAge < Tune.ShineSeconds
		shineAge += dt
		if shineAge < Tune.ShineSeconds then
			local band = Tune.ShineBand * textSize
			shineMiddle = -band + (widest + 2 * band) * (shineAge / Tune.ShineSeconds)
		else
			shineMiddle = math.huge
		end
		if #waving > 0 then
			waveClock += dt
		end

		local index = 1
		while index <= #moving do
			local glyph = moving[index]
			glyph.Age += dt
			local isDone = if glyph.State == "Cutting" then stepCut(glyph, isCutTick) else not pose(glyph, dt)
			if isDone then
				glyph.IsMoving = false
				moving[index] = moving[#moving]
				moving[#moving] = nil
			else
				index += 1
			end
		end

		-- The line's own motion, on letters at rest: the wave, and the light while it crosses (and once past, to put
		-- the last of its warmth back).
		local isWaving = false
		if isShining then
			for letterIndex = 1, count do
				local glyph = glyphs[letterIndex]
				if glyph.State == "Shown" and not glyph.IsMoving then pose(glyph, dt) end
			end
		elseif #waving > 0 then
			for _, glyph in waving do
				if glyph.State == "Appearing" then isWaving = true end
				if glyph.State ~= "Shown" or glyph.IsMoving then continue end
				isWaving = true
				pose(glyph, dt)
			end
		end

		return #moving > 0 or isWaving or isShining
	end

	return {
		Root = root,
		Layout = function(nextLayout: TLayout)
			width = nextLayout.Width
			textSize = nextLayout.TextSize
			lineH = nextLayout.LineHeight
			deep = math.max(2, math.round(textSize * Tune.DeepShare))
			lay()
		end,
		Set = function(richText: string, accent: Color3)
			hide()
			-- Translated whole, its <font> runs in it (a line built with Translate.F comes back as it is).
			count = read(Translate.T(richText), letters, colors)
			revealed = 0
			waveClock = 0
			for index = #glyphs + 1, count do
				glyphs[index] = newGlyph(index)
			end
			table.clear(waving)
			for index = 1, count do
				local glyph = glyphs[index]
				local letter = letters[index]
				local own = colors[index]
				local isLit = typeof(own) == "Color3"
				glyph.Letter = if letter == "\n" then "" else letter
				local color = if typeof(own) == "Color3" then own else accent
				glyph.Sequence = gradientOf(color, isLit)
				glyph.Tone = color:Lerp(INK, Tune.DeepTone)
				glyph.Shine = color:Lerp(WHITE, Tune.ShinePale)
				glyph.Pop = if LOUD_MARKS[letter] then Tune.LoudPop elseif isLit then Tune.LitPop else Tune.PopSize
				glyph.DrawnAlpha = -1
				glyph.DrawnSize = -1
				glyph.DrawnHot = -1
				glyph.DrawnShine = -1
				glyph.DrawnRotation = 0 / 0
				glyph.IsWave = isLit and letter ~= " "
				if glyph.IsWave then table.insert(waving, glyph) end
			end
			lay()
			-- A translation brings letters outside the measured ASCII set (an accent, Cyrillic): laid out on the stand-in
			-- width until they are measured, then again (unless another line came meanwhile).
			local plain = table.concat(letters, "", 1, count)
			if TypedLine.Measure(plain, font) then return end
			setAt += 1
			local this = setAt
			task.spawn(function()
				for _ = 1, Tune.MeasureTries do
					task.wait(0.05)
					if this ~= setAt then return end
					if TypedLine.Measure(plain, font) then break end
				end
				if this == setAt then lay() end
			end)
		end,
		Rows = function(): number
			return rows
		end,
		Width = function(): number
			return widest
		end,
		Count = function(): number
			return count
		end,
		Revealed = function(): number
			return revealed
		end,
		HoldAfter = function(index: number): number
			local nextLetter = letters[index + 1]
			if nextLetter and (SENTENCE_MARKS[nextLetter] or CLAUSE_MARKS[nextLetter]) then return 0 end
			local letter = letters[index]
			if SENTENCE_MARKS[letter] then return Tune.SentenceHold end
			if CLAUSE_MARKS[letter] then return Tune.ClauseHold end
			return 0
		end,
		Reveal = function(upTo: number): number
			local shown = math.min(upTo, count)
			if shown <= revealed then return 0 end
			local letterCount = reveal(revealed + 1, shown)
			revealed = shown
			return letterCount
		end,
		Hop = function()
			local order = 0
			for index = 1, count do
				local glyph = glyphs[index]
				if glyph.State == "Hidden" or glyph.State == "Falling" or glyph.State == "Cutting" then continue end
				if letters[index] == " " or letters[index] == "\n" then continue end
				glyph.HopAge = -Tune.HopStagger * order
				order += 1
				startMoving(glyph)
			end
		end,
		Shine = function()
			shineAge = 0
		end,
		FallOut = function()
			local last = math.max(1, count - 1)
			for index = 1, count do
				local glyph = glyphs[index]
				if glyph.State == "Hidden" then continue end
				glyph.State = "Falling"
				glyph.Age = -Tune.FallSpread * (index - 1) / last
				startMoving(glyph)
			end
		end,
		Cut = function()
			for index = 1, count do
				local glyph = glyphs[index]
				if glyph.State == "Hidden" then continue end
				glyph.State = "Cutting"
				glyph.Age = 0
				glyph.HopAge = nil
				startMoving(glyph)
			end
		end,
		Hide = hide,
		Step = step,
	}
end

return TypedLine
