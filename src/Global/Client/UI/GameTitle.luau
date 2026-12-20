-- The game's name slammed over a scene (the tutorial's landing): KILL ALL, then THE MONSTERS, each falling at the
-- screen from far over its size and hitting on its own beat, lettered as the name card is (UI/LetterRows). A hit lands
-- white hot and cools, throws two echoes and pixels off its edges and shakes the whole title; a later hit knocks the
-- words already down and warms them again, and once all are down a light crosses them. The owner steps it from its
-- scene's clock (`Step(age, out)`) and plays each hit's sound at `FALL + (beat - 1) * GAP`. Sizes are px of a
-- 1080-tall screen.
local StarterPlayer = game:GetService("StarterPlayer")
local LetterRows = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LetterRows)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

type TRow = LetterRows.TRow
type TSpark = LetterRows.TSpark

local WHITE = LetterRows.WHITE
local SCALE_STEP = LetterRows.Tune.SCALE_STEP
local clamp01 = LetterRows.Clamp01
local decelerate = LetterRows.Decelerate
local accelerate = LetterRows.Accelerate
local bump = LetterRows.Bump
local stepped = LetterRows.Stepped
local shake = LetterRows.Shake
local frame = LetterRows.Frame
local place = LetterRows.Place
local echo = LetterRows.Echo
local placeRow = LetterRows.PlaceRow
local resetPose = LetterRows.ResetPose

local GameTitle = {}

local STEEL = Color3.fromRGB(150, 176, 214)
local RED = Color3.fromRGB(255, 84, 70)

local Tune = table.freeze({
	-- From the title's start to its first hit (the fall), and between one beat's hit and the next's.
	FALL = 0.12,
	GAP = 0.28,
	-- Between one word's block and the face of the word under it.
	LINE_GAP = 8,
	-- The widest the title runs before it is drawn smaller.
	MAX_WIDTH = 1640,
	BLOCK_SECONDS = 0.08,
	-- Each letter dips under the hit, the dip running out from the middle of its word.
	PRESS = 0.14,
	PRESS_DIP = 0.06,
	RIPPLE = 0.1,
	COOL = 0.45,
	-- A later hit knocks what is already down up this many px and warms it this far to white again.
	KNOCK = 14,
	KNOCK_SECONDS = 0.16,
	REHEAT = 0.5,
	REHEAT_SECONDS = 0.3,
	SHAKE_RATE = 9,
	ECHO_SECONDS = 0.42,
	ECHO_GROW = 44,
	ECHO2_AFTER = 0.07,
	ECHO2_GROW = 76,
	SPARK_SPEED = 760,
	SPARK_SPREAD = 380,
	SPARK_DRAG = 4.5,
	SPARK_GRAVITY = 700,
	SPARK_LIFE = 0.55,
	SPARK_LIFE_SPREAD = 0.35,
	SPARK_SIZE = 20,
	-- After the last hit, a light crosses each word in turn.
	SHINE_AFTER = 0.4,
	SHINE_SECONDS = 0.5,
	SHINE_STAGGER = 0.1,
	-- The whole title grows this much over SETTLE from its first hit, as the camera creeps in under it.
	SWELL = 0.04,
	SETTLE = 2.4,
	-- It goes word by word, each growing at the screen as it fades.
	OUT_SECONDS = 0.22,
	OUT_STAGGER = 0.06,
	OUT_GROW = 0.3,
})
GameTitle.FALL = Tune.FALL
GameTitle.GAP = Tune.GAP

-- Each beat's weight: the scale its words fall from, its shake (px) and the pixels it throws. The last hit is the
-- biggest.
local BEATS = table.freeze({
	table.freeze({ From = 1.9, Shake = 12, Sparks = 12 }),
	table.freeze({ From = 2.2, Shake = 18, Sparks = 20 }),
})

type TWordSpec = {
	Text: string,
	Size: number,
	Color: Color3,
	Beat: number,
}

-- Top to bottom, each centred: THE small between the two words that matter (the user's pick, 2026-12-19, over two
-- lines).
local WORDS: { TWordSpec } = {
	{ Text = "KILL ALL", Size = 144, Color = STEEL, Beat = 1 },
	{ Text = "THE", Size = 80, Color = RED, Beat = 2 },
	{ Text = "MONSTERS", Size = 236, Color = RED, Beat = 2 },
}

type TWord = {
	Row: TRow,
	Spec: TWordSpec,
	-- Its order in the title, from 0: the shine and the exit go in this order.
	Order: number,
	HitAt: number,
}

export type TTitle = {
	-- Fills its parent: the owner parents it (a ScreenGui with ScreenInsets None) and steps it.
	Root: Frame,
	-- `age`: seconds since it started falling (negative: not yet, hidden). `out`: seconds since it began to go (nil:
	-- staying).
	Step: (age: number, out: number?) -> (),
	-- How long its exit takes: drawn nothing once `out` passes it.
	OutSeconds: number,
	Destroy: () -> (),
}

local function hitOf(beat: number): number
	return Tune.FALL + (beat - 1) * Tune.GAP
end

-- Every word's rest under the card's middle, the whole stack centred on it; gives back the widest word.
local function layOut(words: { TWord }): number
	local height, widest = Tune.LINE_GAP * (#words - 1), 0
	for _, word in words do
		height += word.Row.Size + word.Row.Deep
		widest = math.max(widest, word.Row.Width)
	end

	local top = -height / 2
	for _, word in words do
		local row = word.Row
		row.BaseY = top
		row.DrawnOffset = Vector2.new(math.huge, 0)
		top += row.Size + row.Deep + Tune.LINE_GAP
	end

	return widest
end

-- The pixels a beat throws off its biggest word: from its ends, mostly sideways, and from under it.
local function buildSparks(word: TWord, count: number, zIndex: number, parent: Instance, seed: number): { TSpark }
	local row = word.Row
	local random = Random.new(seed)
	local sparks = table.create(count)
	local middle = Vector2.new(row.BaseX, row.BaseY + row.Size / 2)
	for index = 1, count do
		local side = if index % 2 == 0 then 1 else -1
		local from, velocity
		if index <= count * 0.4 then
			from = middle + Vector2.new(side * (row.Width / 2 + 40), (random:NextNumber() - 0.3) * row.Size * 0.6)
			velocity = Vector2.new(side * Tune.SPARK_SPEED * random:NextNumber(0.6, 1.1), -random:NextNumber(50, 320))
		else
			from = middle + Vector2.new((random:NextNumber() - 0.5) * row.Width, row.Size * 0.5 + row.Deep + 30)
			velocity = Vector2.new(side * random:NextNumber(150, Tune.SPARK_SPREAD), random:NextNumber(-280, -80))
		end
		sparks[index] = LetterRows.Spark(
			parent,
			row.Color:Lerp(WHITE, 0.45),
			zIndex,
			from,
			velocity,
			Tune.SPARK_LIFE + random:NextNumber() * Tune.SPARK_LIFE_SPREAD,
			Tune.SPARK_SIZE * random:NextNumber(0.7, 1.25)
		)
	end
	return sparks
end

-- One word at `age`: falling, down and cooling, knocked by later hits, or going (`out`).
local function stepWord(word: TWord, pose: LetterRows.TPose, age: number, out: number?, shook: Vector2)
	local row, hitAt, beat = word.Row, word.HitAt, word.Spec.Beat
	local since = age - hitAt
	local t = (since + Tune.FALL) / Tune.FALL
	local scale, alpha, hot, block = 1, 1, 0, 0
	local knock = 0
	if t < 1 then
		local from = BEATS[beat].From
		scale = from + (1 - from) * clamp01(t) ^ 2
		-- Faint through most of the fall: that big, the letters' ink runs together into a slab.
		alpha = clamp01(t * 1.6) ^ 2
		hot = 1
	else
		hot = 1 - clamp01(since / Tune.COOL)
		block = decelerate(since / Tune.BLOCK_SECONDS)
		for later = beat + 1, #BEATS do
			local after = age - hitOf(later)
			if after < 0 then break end
			hot = math.max(hot, Tune.REHEAT * (1 - clamp01(after / Tune.REHEAT_SECONDS)))
			knock -= Tune.KNOCK * bump(after / Tune.KNOCK_SECONDS)
		end
	end
	if out then
		local u = clamp01((out - word.Order * Tune.OUT_STAGGER) / Tune.OUT_SECONDS)
		scale *= 1 + Tune.OUT_GROW * accelerate(u)
		alpha *= 1 - u
	end

	local half = math.max(row.Width / 2, 1)
	for _, glyph in row.Glyphs do
		resetPose(pose)
		local dip = 0
		if since >= 0 then
			local spread = math.abs(glyph.X - row.Width / 2) / half
			dip = Tune.PRESS_DIP * bump((since - spread * Tune.RIPPLE) / Tune.PRESS)
		end
		pose.Alpha = alpha
		pose.Hot = hot
		pose.Block = block
		pose.BlockAlpha = if block > 0 then 1 else 0
		-- Scaled about the word's middle, not each letter's; a dip presses the letter down where it stands.
		pose.X = (glyph.X - row.Width / 2) * (scale - 1)
		pose.Y = dip * row.Size * 0.4
		pose.Scale = scale * (1 - dip)
		place(row, glyph, pose)
	end
	placeRow(row, shook + Vector2.new(0, knock), 1)

	local grow = row.Size / 150
	local e1 = clamp01(since / Tune.ECHO_SECONDS)
	echo(row, 1, Tune.ECHO_GROW * grow * decelerate(e1), if since < 0 or e1 >= 1 then 0 else 0.9 * (1 - e1) ^ 2)
	local second = since - Tune.ECHO2_AFTER
	local e2 = clamp01(second / Tune.ECHO_SECONDS)
	echo(row, 2, Tune.ECHO2_GROW * grow * decelerate(e2), if second < 0 or e2 >= 1 then 0 else 0.45 * (1 - e2) ^ 2)
end

function GameTitle.new(zIndex: number?, centreY: number?): TTitle
	local base = zIndex or 1
	-- Measured long before the title shows, so its letters never move as it lands.
	TypedLine.Warm(LetterRows.FONT)

	local root = frame("GameTitle", base, nil)
	root.Visible = false
	local card = frame("Card", base, root)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, centreY or 0.5)
	card.Size = UDim2.fromOffset(0, 0)
	local fit = Instance.new("UIScale")
	fit.Parent = card

	local words: { TWord } = table.create(#WORDS)
	-- The biggest word of each beat throws its sparks.
	local biggestOfBeat: { TWord } = {}
	for order, spec in WORDS do
		-- Later beats in front: a falling word passes over the ones already down.
		local row = LetterRows.Build(
			card,
			spec.Text,
			spec.Size,
			0,
			spec.Color,
			base + 2 + spec.Beat * 10,
			-- The game's name reads the same in every language.
			{ Echoes = 2, HasShine = true, HasHalves = false, IsVerbatim = true }
		)
		LetterRows.Lay(row)
		local word: TWord = { Row = row, Spec = spec, Order = order - 1, HitAt = hitOf(spec.Beat) }
		words[order] = word
		local biggest = biggestOfBeat[spec.Beat]
		if not biggest or spec.Size > biggest.Spec.Size then biggestOfBeat[spec.Beat] = word end
	end
	local widest = layOut(words)
	local isMeasured = false
	-- Thrown from where the words rest, so made once they are measured (or at the first hit, whatever they are).
	local sparksOfBeat: { { TSpark } }? = nil

	local pose = LetterRows.NewPose()
	local isShown = false
	local drawnHeight = Theme.DESIGN_HEIGHT
	local drawnFit = -1
	local lastHit = hitOf(#BEATS)
	local outSeconds = Tune.OUT_SECONDS + Tune.OUT_STAGGER * (#words - 1)

	local function step(age: number, out: number?)
		local shown = age >= 0 and not (out and out > outSeconds)
		if shown ~= isShown then
			isShown = shown
			root.Visible = shown
		end
		if not shown then return end

		-- Laid out again until the letters are measured.
		if not isMeasured then
			isMeasured = true
			for _, word in words do
				LetterRows.Lay(word.Row)
				isMeasured = isMeasured and word.Row.IsMeasured
			end
			widest = layOut(words)
		end
		if not sparksOfBeat and (isMeasured or age >= Tune.FALL) then
			local made = {}
			for beat, word in biggestOfBeat do
				made[beat] = buildSparks(word, BEATS[beat].Sparks, base + 1, card, 10 + beat)
			end
			sparksOfBeat = made
		end
		local size = root.AbsoluteSize
		if size.Y > 0 then drawnHeight = size.Y end
		local swell = 1 + Tune.SWELL * clamp01((age - Tune.FALL) / Tune.SETTLE)
		local fitScale = stepped(
			drawnHeight / Theme.DESIGN_HEIGHT * math.min(1, Tune.MAX_WIDTH / math.max(widest, 1)) * swell,
			SCALE_STEP / 4
		)
		if fitScale ~= drawnFit then
			drawnFit = fitScale
			fit.Scale = fitScale
		end

		local shook = Vector2.zero
		for beat, weight in BEATS do
			shook += shake(age, hitOf(beat), weight.Shake, Tune.SHAKE_RATE)
		end
		for _, word in words do
			stepWord(word, pose, age, out, shook)
		end
		if sparksOfBeat then
			for beat, sparks in sparksOfBeat do
				LetterRows.StepSparks(sparks, age - hitOf(beat), Tune.SPARK_DRAG, Tune.SPARK_GRAVITY)
			end
		end
		for _, word in words do
			local s = (age - lastHit - Tune.SHINE_AFTER - word.Order * Tune.SHINE_STAGGER) / Tune.SHINE_SECONDS
			local row = word.Row
			LetterRows.ShineAt(row, if s > 0 and s < 1 and not out then -60 + (row.Width + 120) * s else nil)
		end
	end

	return {
		Root = root,
		Step = step,
		OutSeconds = outSeconds,
		Destroy = function()
			root:Destroy()
		end,
	}
end

return GameTitle
