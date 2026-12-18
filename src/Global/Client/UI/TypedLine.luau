-- A line of text that types itself in, a label pair per letter (every outline in a layer under every fill, so a
-- letter's ink never paints over the one before it). A letter revealed slams into place a size over its own, rising
-- the last of the way and cooling from the line's hot colour to its own; the words in a `<font color>` bob; the line
-- falls out letter by letter, or breaks up as a voice cut off. The caller reveals letters at its own pace and steps
-- the motion from its clock, so a line at rest writes nothing.
--
-- Each character's advance in a font is measured once (`Warm`), and lines are laid out from those: no measure yields.
-- Every letter carries its own UITextSizeConstraint, so TextSizeController leaves it alone while its size moves.
local TextService = game:GetService("TextService")
local TextSizeBoost = require(script.Parent.TextSizeBoost)
local Theme = require(script.Parent.Theme)

export type TLayout = {
	-- The column the rows wrap to, the letters' size and a row's height, in screen px.
	Width: number,
	TextSize: number,
	LineHeight: number,
}

export type TLine = {
	-- The outlines' layer and the fills' layer: the caller parents both and places them at the same spot. They are
	-- anchored at their left middle and sized to the rows.
	Ink: Frame,
	Fill: Frame,
	Layout: (layout: TLayout) -> (),
	-- Puts a line on with nothing revealed and lays it out; `hot` is the colour a plain letter is born in.
	Set: (richText: string, hot: Color3) -> (),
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
	FallOut: () -> (),
	Cut: () -> (),
	Hide: () -> (),
	-- One frame of the motion; returns whether any letter is still moving.
	Step: (dt: number) -> boolean,
}

type TGlyphState = "Hidden" | "Appearing" | "Shown" | "Falling" | "Cutting"

type TGlyph = {
	Fill: TextLabel,
	Ink: TextLabel,
	FillCap: UITextSizeConstraint,
	InkCap: UITextSizeConstraint,
	InkStroke: UIStroke,
	State: TGlyphState,
	-- Seconds into its pop, its fall or its break-up; a fall waits out a negative age first.
	Age: number,
	-- Its resting centre in the layers, in px.
	X: number,
	Y: number,
	Letter: string,
	Color: Color3,
	Hot: Color3,
	IsWave: boolean,
	IsMoving: boolean,
	Index: number,
	DrawnX: number,
	DrawnY: number,
	DrawnSize: number,
	DrawnAlpha: number,
	DrawnColor: Color3?,
	DrawnText: string,
}

local WHITE = Color3.new(1, 1, 1)
local INK = Theme.Palette.Ink

local SENTENCE_MARKS = table.freeze({ ["."] = true, ["!"] = true, ["?"] = true })
local CLAUSE_MARKS = table.freeze({ [","] = true, [";"] = true, [":"] = true })
-- What a cut voice's letters flicker to.
local STATIC = table.freeze({ "#", "%", "/", "_", "=", "-", "+", "*", "\\", ":" })

local Tune = table.freeze({
	-- Advance as a share of the TextSize: a generous stand-in until a character is measured.
	Advance = 0.62,
	MeasureSize = 100,
	-- A letter's arrival: its size slams from PopSize times its own down to it over PopSeconds, easing to a stop, while
	-- it rises the last PopRise of its size and comes in over AlphaSeconds; its colour cools from hot over CoolSeconds.
	PopSeconds = 0.2,
	PopSize = 1.45,
	PopRise = 0.28,
	AlphaSeconds = 0.07,
	CoolSeconds = 0.4,
	-- The highlighted words bob this share of their size, the bob travelling along the word (radians a second, and
	-- between letters).
	WaveShare = 0.06,
	WaveFrequency = 6,
	WavePhase = 0.5,
	-- Falling out: the letters start FallSpread apart in all, each dropping FallShare of its size over FallSeconds,
	-- faster as it goes, and fading.
	FallSpread = 0.14,
	FallSeconds = 0.22,
	FallShare = 0.4,
	-- A cut voice: for CutSeconds every letter jitters up to JitterShare of its size, flickers to static and drops out,
	-- more of them as it goes, changing CutRate times a second.
	CutSeconds = 0.34,
	CutRate = 24,
	JitterShare = 0.16,
	StaticChance = 0.4,
	-- The pause after a sentence and after a clause: a voiced line is timed to its voice, so they stay short.
	SentenceHold = 0.1,
	ClauseHold = 0.05,
})

-- A letter is still arriving until both its slam and its cooling are over.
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

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function layer(name: string, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.BackgroundTransparency = 1
	frame.ZIndex = zIndex
	return frame
end

local function letterLabel(name: string, color: Color3, font: Font, parent: Frame): (TextLabel, UITextSizeConstraint)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.AutoLocalize = false
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.Text = ""
	label.TextColor3 = color
	label.Visible = false
	label.ZIndex = parent.ZIndex
	-- Its own cap, in before the label reaches PlayerGui: TextSizeController skips a label that has one.
	local cap = Instance.new("UITextSizeConstraint")
	cap.Parent = label
	label.Parent = parent
	return label, cap
end

-- A line of letters in `font`, in two layers at `zIndex` (outlines) and `zIndex + 1` (fills).
function TypedLine.new(font: Font, zIndex: number): TLine
	local inkLayer = layer("Ink", zIndex)
	local fillLayer = layer("Fill", zIndex + 1)
	local advances = advancesOf(font)

	-- The line, per letter (reused between lines); `count` of them are live.
	local letters: { string } = {}
	local colors: { Color3 | false } = {}
	local count = 0
	local revealed = 0
	local rows = 1
	local widest = 0
	local glyphs: { TGlyph } = {}
	-- Letters mid-pop, mid-fall or breaking up: the only ones a step writes besides the wave.
	local moving: { TGlyph } = {}
	-- The line's highlighted letters, which bob once they have landed.
	local waving: { TGlyph } = {}
	local waveClock = 0
	local cutTick = 0

	local width = 0
	local textSize = 0
	local lineH = 0

	local function newGlyph(index: number): TGlyph
		local fill, fillCap = letterLabel("Letter", WHITE, font, fillLayer)
		local inkStroke = Instance.new("UIStroke")
		inkStroke.Color = INK
		inkStroke.LineJoinMode = Enum.LineJoinMode.Miter
		local ink, inkCap = letterLabel("Outline", INK, font, inkLayer)
		inkStroke.Parent = ink
		return {
			Fill = fill,
			Ink = ink,
			FillCap = fillCap,
			InkCap = inkCap,
			InkStroke = inkStroke,
			State = "Hidden",
			Age = 0,
			X = 0,
			Y = 0,
			Letter = "",
			Color = WHITE,
			Hot = WHITE,
			IsWave = false,
			IsMoving = false,
			Index = index,
			DrawnX = 0 / 0,
			DrawnY = 0 / 0,
			DrawnSize = -1,
			DrawnAlpha = -1,
			DrawnColor = nil,
			DrawnText = "",
		}
	end

	local function setShown(glyph: TGlyph, isShown: boolean)
		glyph.Fill.Visible = isShown
		glyph.Ink.Visible = isShown
	end

	-- Draws a letter `dx`, `dy` px off its rest at `size` px, `alpha` clear and `color`, writing only what changed.
	local function draw(glyph: TGlyph, dx: number, dy: number, size: number, alpha: number, color: Color3)
		if dx ~= glyph.DrawnX or dy ~= glyph.DrawnY then
			glyph.DrawnX = dx
			glyph.DrawnY = dy
			local position = UDim2.fromOffset(glyph.X + dx, glyph.Y + dy)
			glyph.Fill.Position = position
			glyph.Ink.Position = position
		end
		if size ~= glyph.DrawnSize then
			glyph.DrawnSize = size
			glyph.Fill.TextSize = size
			glyph.Ink.TextSize = size
			glyph.FillCap.MaxTextSize = size
			glyph.InkCap.MaxTextSize = size
			glyph.InkStroke.Thickness = math.max(1, math.round(size * Theme.INK_SHARE))
		end
		if alpha ~= glyph.DrawnAlpha then
			glyph.DrawnAlpha = alpha
			glyph.Fill.TextTransparency = alpha
			glyph.Ink.TextTransparency = alpha
			glyph.InkStroke.Transparency = alpha
		end
		if color ~= glyph.DrawnColor then
			glyph.DrawnColor = color
			glyph.Fill.TextColor3 = color
		end
	end

	local function setText(glyph: TGlyph, text: string)
		if text == glyph.DrawnText then return end
		glyph.DrawnText = text
		glyph.Fill.Text = text
		glyph.Ink.Text = text
	end

	local function startMoving(glyph: TGlyph)
		if glyph.IsMoving then return end
		glyph.IsMoving = true
		table.insert(moving, glyph)
	end

	local function advance(index: number): number
		return (advances[letters[index]] or Tune.Advance) * textSize
	end

	-- Wraps the line at whole words to the column and puts every letter at its resting centre, rows from the left.
	local function lay()
		-- Pass one: every letter's row. A word goes whole onto the next row when it does not fit.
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

		-- Pass two: the centres.
		local currentRow = 0
		for letterIndex = 1, count do
			local glyph = glyphs[letterIndex]
			local letterRow = rowOf[letterIndex]
			if letterRow ~= currentRow then
				currentRow = letterRow
				x = 0
			end
			local w = advance(letterIndex)
			-- Room for the slam's size round the letter: a label clips nothing, but its box centres the glyph.
			local box = UDim2.fromOffset(math.ceil(w * Tune.PopSize) + 4, math.ceil(lineH * Tune.PopSize))
			glyph.X = math.round(x + w / 2)
			glyph.Y = math.round((letterRow - 0.5) * lineH)
			glyph.Fill.Size = box
			glyph.Ink.Size = box
			glyph.DrawnX = 0 / 0
			if glyph.State == "Shown" then draw(glyph, 0, 0, textSize, 0, glyph.Color) end
			x += w
		end

		local size = UDim2.fromOffset(math.ceil(widest), rows * lineH)
		inkLayer.Size = size
		fillLayer.Size = size
	end

	local function hide()
		table.clear(moving)
		for _, glyph in glyphs do
			glyph.State = "Hidden"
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
			draw(glyph, 0, math.round(textSize * Tune.PopRise), math.round(textSize * Tune.PopSize), 1, glyph.Hot)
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
		draw(glyph, math.random(-jitter, jitter), math.random(-1, 1), textSize, alpha, glyph.Color)
		return false
	end

	local function step(dt: number): boolean
		local cutBefore = cutTick
		cutTick += dt * Tune.CutRate
		local isCutTick = math.floor(cutTick) ~= math.floor(cutBefore)

		local index = 1
		while index <= #moving do
			local glyph = moving[index]
			local isDone = true
			glyph.Age += dt
			local state = glyph.State
			if state == "Appearing" then
				if glyph.Age >= ARRIVE_SECONDS then
					glyph.State = "Shown"
					draw(glyph, 0, 0, textSize, 0, glyph.Color)
				else
					local pop = easeOut(glyph.Age / Tune.PopSeconds)
					local size = math.round(textSize * (Tune.PopSize + (1 - Tune.PopSize) * pop))
					local rise = math.round(textSize * Tune.PopRise * (1 - pop))
					local alpha = 1 - math.clamp(glyph.Age / Tune.AlphaSeconds, 0, 1)
					-- Stepped in quarters: a colour write is a write, and four steps read as a cooling.
					local cool = math.ceil(easeOut(glyph.Age / Tune.CoolSeconds) * 4) / 4
					draw(glyph, 0, rise, size, alpha, glyph.Hot:Lerp(glyph.Color, cool))
					isDone = false
				end
			elseif state == "Falling" then
				if glyph.Age >= Tune.FallSeconds then
					glyph.State = "Hidden"
					setShown(glyph, false)
				else
					if glyph.Age >= 0 then
						local u = glyph.Age / Tune.FallSeconds
						draw(glyph, 0, math.round(u * u * Tune.FallShare * textSize), textSize, u, glyph.Color)
					end
					isDone = false
				end
			elseif state == "Cutting" then
				isDone = stepCut(glyph, isCutTick)
			end
			if isDone then
				glyph.IsMoving = false
				moving[index] = moving[#moving]
				moving[#moving] = nil
			else
				index += 1
			end
		end

		local isWaving = false
		if #waving > 0 then
			waveClock += dt
			local amplitude = textSize * Tune.WaveShare
			for _, glyph in waving do
				if glyph.State ~= "Shown" then
					if glyph.State == "Appearing" then isWaving = true end
					continue
				end
				isWaving = true
				local wave = math.sin(waveClock * Tune.WaveFrequency - glyph.Index * Tune.WavePhase)
				draw(glyph, 0, -math.round(wave * amplitude), textSize, 0, glyph.Color)
			end
		end

		return #moving > 0 or isWaving
	end

	return {
		Ink = inkLayer,
		Fill = fillLayer,
		Layout = function(nextLayout: TLayout)
			width = nextLayout.Width
			textSize = nextLayout.TextSize
			lineH = nextLayout.LineHeight
			lay()
		end,
		Set = function(richText: string, hot: Color3)
			hide()
			count = read(richText, letters, colors)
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
				setText(glyph, glyph.Letter)
				glyph.Color = if typeof(own) == "Color3" then own else WHITE
				-- A highlighted letter is born white and cools to its own colour; the rest are born in the line's.
				glyph.Hot = if isLit then WHITE else hot
				glyph.DrawnColor = nil
				glyph.DrawnAlpha = -1
				glyph.DrawnSize = -1
				glyph.IsWave = isLit and letter ~= " "
				if glyph.IsWave then table.insert(waving, glyph) end
			end
			lay()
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
				startMoving(glyph)
			end
		end,
		Hide = hide,
		Step = step,
	}
end

return TypedLine
