-- The radio line in a scene's bottom bar, no box: a voice meter that jumps with each letter (or the speaker's own
-- face, ECHO's screen, in its place), the speaker's name, a thin rule and the words typing in (TypedLine), all centred
-- in the bar. A line comes in on a trace drawn out along
-- the bar's top edge from the rule, the name slamming in white and cooling to its colour; it falls out letter by
-- letter once held, or breaks up as the meter flatlines when the voice is cut. Laid out in screen px from its parent's
-- size, so every edge is a whole pixel; its own clock (Step) drives the typing too, so a story mounts it alone.
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

local Font = Theme.Font

export type TRadio = {
	-- `text` is rich text (`<font color>` words bob); `speaker` the name, `color` theirs; `hold` the seconds it stays
	-- once whole; `portrait` a face drawn in the meter's place (EchoFace's frame: 32 x 24 of its pixels), the caller
	-- making it talk. A line already up falls out (or finishes breaking up) first.
	Say: (text: string, speaker: string, color: Color3, hold: number?, portrait: GuiObject?) -> (),
	-- The voice cut off: the words break up, the meter flatlines.
	Cut: () -> (),
	-- Gone at once.
	Clear: () -> (),
	-- Falls out now, wherever it was.
	Leave: () -> (),
	-- The bottom bar's height as drawn, a share of the screen's.
	SetBar: (bar: () -> number) -> (),
	-- One frame at `now` (UiClock time); returns whether it is still up.
	Step: (now: number) -> boolean,
}

type TState = "Hidden" | "Typing" | "Held" | "Swapping" | "Leaving" | "Cutting"
type TPending = { Text: string, Speaker: string, Color: Color3, Hold: number, Portrait: GuiObject? }
-- Every size the draw uses, in screen px, worked out once a line.
type TSizes = {
	LineH: number,
	Name: number,
	MeterTall: number,
	MeterLow: number,
	MeterBar: number,
	RuleW: number,
	RuleTall: number,
	TraceH: number,
	TraceW: number,
	PortraitW: number,
	PortraitH: number,
}

local Tune = table.freeze({
	-- Sizes in px at 1080, scaled by Theme.HudScale.
	TEXT = 32,
	LINE_HEIGHT = 1.2,
	NAME = 24,
	METER_BARS = 4,
	METER_WIDTH = 5,
	METER_GAP = 3,
	METER_HEIGHT = 26,
	METER_MIN = 4,
	-- A portrait in the meter's place: its pixels (32 x 24 of them) PORTRAIT_PIXEL screen px each at 1080, never
	-- fewer than 2 (whole px, so a face pixel stays square); it slams in from PORTRAIT_SLAM with the name and leaves
	-- shrinking to PORTRAIT_OUT as the line fades.
	PORTRAIT = Vector2.new(32, 24),
	PORTRAIT_PIXEL = 4,
	PORTRAIT_SLAM = 1.15,
	PORTRAIT_OUT = 0.85,
	PORTRAIT_GAP_AFTER = 16,
	-- meter | name | rule | words.
	METER_GAP_AFTER = 10,
	RULE_GAP = 18,
	RULE_WIDTH = 2,
	RULE_HEIGHT = 30,
	-- The words' column at most, and the room kept clear at each side of the screen: HOLD TO SKIP rides the bar's
	-- right end (CutsceneController), and the line stays centred.
	COLUMN = 900,
	SIDE = 470,
	-- Seconds a letter, and before the first types (the name's slam).
	LETTER = 0.018,
	TYPE_AFTER = 0.12,
	HOLD = 2.6,
	-- The name's slam: from NAME_SLAM times its size over NAME_IN, in over NAME_ALPHA, white to its colour over
	-- NAME_COOL. A new line by the same speaker punches it by NAME_PUNCH.
	NAME_SLAM = 1.3,
	NAME_PUNCH = 1.15,
	NAME_IN = 0.22,
	NAME_ALPHA = 0.08,
	NAME_COOL = 0.35,
	-- The rule grows from its middle over RULE_IN, RULE_AFTER in.
	RULE_IN = 0.2,
	RULE_AFTER = 0.05,
	RULE_ALPHA = 0.45,
	-- The trace: a line in the speaker's colour on the bar's top edge, drawn out both ways from over the rule over
	-- TRACE_SECONDS to TRACE_PAST past the line's ends, fading from TRACE_ALPHA. On the edge, never through the words.
	TRACE_SECONDS = 0.5,
	TRACE_PAST = 160,
	TRACE_ALPHA = 0.1,
	TRACE_HEIGHT = 2,
	-- The meter: a letter kicks a bar to KICK_MIN..1 and its neighbours to half of it; each falls back FALL a second to
	-- the floor (TALKING while typing, IDLE once whole).
	KICK_MIN = 0.55,
	FALL = 4.5,
	TALKING = 0.22,
	IDLE = 0.12,
	-- Leaving: the name, the rule and the meter fade over FADE.
	FADE = 0.25,
})

local WHITE = Color3.new(1, 1, 1)

local Radio = {}

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function frame(name: string, zIndex: number): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BackgroundColor3 = WHITE
	made.BorderSizePixel = 0
	made.ZIndex = zIndex
	return made
end

-- The radio line, drawn under `parent` (a frame filling the screen), timed on `clock` (UiClock.Now).
function Radio.New(parent: GuiObject, clock: () -> number): TRadio
	local state: TState = "Hidden"
	local bar = function(): number
		return 0.1
	end
	local pending: TPending? = nil

	-- The line up: the next letter due at, how long it holds, when it went or goes; who says it.
	local nextAt = 0
	local holdUntil = 0
	local swapUntil = 0
	local leaveAt = 0
	local hold = Tune.HOLD
	local speakerColor = WHITE
	local lastNow: number? = nil
	-- When the line came in, and whether its name slams (a new speaker) or punches (the same one again).
	local arrivedAt = -math.huge
	local isSlam = true

	local scale = 1
	local sizes: TSizes = {
		LineH = 0,
		Name = 0,
		MeterTall = 0,
		MeterLow = 0,
		MeterBar = 0,
		RuleW = 0,
		RuleTall = 0,
		TraceH = 0,
		TraceW = 0,
		PortraitW = 0,
		PortraitH = 0,
	}
	local portrait: GuiObject? = nil
	local traceX = 0
	local nameW = 0
	local meterLevels = table.create(Tune.METER_BARS, 0)
	local meterFloor = 0
	-- What the draw last wrote, so a line at rest writes nothing.
	local drawn = {
		NameSize = -1,
		NameAlpha = -1,
		NameColor = nil :: Color3?,
		RuleH = -1,
		RuleAlpha = -1,
		TraceW = -1,
		TraceAlpha = -1,
		MeterAlpha = -1,
		Meter = table.create(Tune.METER_BARS, -1),
		PortraitScale = -1,
		Center = Vector2.zero,
	}

	-- ===== The instances =====

	local root = frame("Radio", 1)
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false

	local group = frame("Group", 1)
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.BackgroundTransparency = 1
	group.Parent = root

	local trace = frame("Trace", 1)
	-- Its bottom on the bar's top edge.
	trace.AnchorPoint = Vector2.new(0.5, 1)
	trace.Parent = group

	local meterBars: { Frame } = table.create(Tune.METER_BARS)
	for index = 1, Tune.METER_BARS do
		local meterBar = frame(`Meter{index}`, 3)
		meterBar.AnchorPoint = Vector2.new(0.5, 0.5)
		meterBar.Parent = group
		meterBars[index] = meterBar
	end

	-- Where a portrait sits: grown from its middle as it slams in.
	local portraitSlot = frame("Portrait", 3)
	portraitSlot.AnchorPoint = Vector2.new(0.5, 0.5)
	portraitSlot.BackgroundTransparency = 1
	portraitSlot.Visible = false
	local portraitScale = Instance.new("UIScale")
	portraitScale.Parent = portraitSlot
	portraitSlot.Parent = group

	local nameCap = Instance.new("UITextSizeConstraint")
	local nameStroke = Instance.new("UIStroke")
	nameStroke.Color = Theme.Palette.Ink
	nameStroke.LineJoinMode = Enum.LineJoinMode.Miter
	local name = Instance.new("TextLabel")
	name.Name = "Speaker"
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.AutoLocalize = false
	name.BackgroundTransparency = 1
	name.FontFace = Font.Display
	name.ZIndex = 4
	-- Its own cap before it reaches PlayerGui: TextSizeController leaves it alone while its size slams.
	nameCap.Parent = name
	nameStroke.Parent = name
	name.Parent = group

	local rule = frame("Rule", 3)
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Parent = group

	local line = TypedLine.new(Font.Bold, 5)
	line.Ink.Parent = group
	line.Fill.Parent = group

	root.Parent = parent

	-- ===== Layout =====

	local function px(design: number): number
		return math.max(1, math.round(design * scale))
	end

	local function meterW(): number
		return Tune.METER_BARS * px(Tune.METER_WIDTH) + (Tune.METER_BARS - 1) * px(Tune.METER_GAP)
	end

	-- What leads the line: the portrait if there is one, or the meter; and the gap after it.
	local function leadW(): number
		return if portrait then sizes.PortraitW else meterW()
	end

	local function leadGap(): number
		return px(if portrait then Tune.PORTRAIT_GAP_AFTER else Tune.METER_GAP_AFTER)
	end

	-- Everything sized for the line up and the screen as it is: the column, the words in it, the pieces left of it.
	local function layout(speaker: string)
		local size = parent.AbsoluteSize
		scale = Theme.HudScale(size.Y)
		local textSize = px(Tune.TEXT)
		sizes.LineH = math.round(textSize * Tune.LINE_HEIGHT)
		sizes.Name = px(Tune.NAME)
		sizes.MeterTall = px(Tune.METER_HEIGHT)
		sizes.MeterLow = px(Tune.METER_MIN)
		sizes.MeterBar = px(Tune.METER_WIDTH)
		sizes.RuleW = px(Tune.RULE_WIDTH)
		sizes.RuleTall = px(Tune.RULE_HEIGHT)
		sizes.TraceH = px(Tune.TRACE_HEIGHT)
		local facePixel = math.max(2, math.round(Tune.PORTRAIT_PIXEL * scale))
		sizes.PortraitW = Tune.PORTRAIT.X * facePixel
		sizes.PortraitH = Tune.PORTRAIT.Y * facePixel
		nameW = math.ceil(TypedLine.Width(speaker, Font.Display, sizes.Name))
		local leftW = leadW() + leadGap() + nameW + 2 * px(Tune.RULE_GAP) + px(Tune.RULE_WIDTH)
		local column = math.min(px(Tune.COLUMN), size.X - 2 * px(Tune.SIDE) - leftW)
		line.Layout({
			Width = math.max(textSize * 6, column),
			TextSize = textSize,
			LineHeight = sizes.LineH,
		})
	end

	-- Places the pieces along the group once the line is set: the group's width is the words' widest row.
	local function place()
		local wordsW = math.ceil(line.Width())
		local wordsH = line.Rows() * sizes.LineH
		local lead = leadW()
		local ruleX = lead + leadGap() + nameW + px(Tune.RULE_GAP)
		local wordsX = ruleX + sizes.RuleW + px(Tune.RULE_GAP)
		local groupW = wordsX + wordsW
		local leadH = if portrait then sizes.PortraitH else sizes.MeterTall
		group.Size = UDim2.fromOffset(groupW, math.max(wordsH, leadH))
		sizes.TraceW = groupW + 2 * px(Tune.TRACE_PAST)

		local barGap = px(Tune.METER_GAP)
		for index, meterBar in meterBars do
			meterBar.Position = UDim2.new(0, (index - 1) * (sizes.MeterBar + barGap) + sizes.MeterBar / 2, 0.5, 0)
		end
		portraitSlot.Position = UDim2.new(0, lead / 2, 0.5, 0)
		portraitSlot.Size = UDim2.fromOffset(sizes.PortraitW, sizes.PortraitH)
		name.Position = UDim2.new(0, lead + leadGap() + nameW / 2, 0.5, 0)
		-- Room round the name for its slam and its ink: its box centres the letters.
		name.Size = UDim2.fromOffset(nameW + 8, math.ceil(sizes.Name * Tune.NAME_SLAM) + 4)
		traceX = ruleX + sizes.RuleW / 2
		rule.Position = UDim2.new(0, traceX, 0.5, 0)
		line.Ink.Position = UDim2.new(0, wordsX, 0.5, 0)
		line.Fill.Position = UDim2.new(0, wordsX, 0.5, 0)
		drawn.Center = Vector2.zero
		drawn.TraceW = -1
		table.clear(drawn.Meter)
	end

	-- ===== Drawing =====

	local function setColor(color: Color3)
		speakerColor = color
		for _, meterBar in meterBars do
			meterBar.BackgroundColor3 = color
		end
		rule.BackgroundColor3 = color
		trace.BackgroundColor3 = color
	end

	local function drawMeter(alpha: number)
		local tall, low, barW = sizes.MeterTall, sizes.MeterLow, sizes.MeterBar
		for index, meterBar in meterBars do
			-- Even heights, so a bar grown from its middle stays on whole pixels.
			local h = math.max(low, math.round(meterLevels[index] * tall / 2) * 2)
			if h == drawn.Meter[index] then continue end
			drawn.Meter[index] = h
			meterBar.Size = UDim2.fromOffset(barW, h)
		end
		if alpha == drawn.MeterAlpha then return end
		drawn.MeterAlpha = alpha
		for _, meterBar in meterBars do
			meterBar.BackgroundTransparency = alpha
		end
	end

	local function draw(now: number, fade: number)
		local size = parent.AbsoluteSize
		local barH = math.round(size.Y * bar() / 2) * 2
		local center = Vector2.new(math.round(size.X / 2), size.Y - barH / 2)
		if center ~= drawn.Center then
			drawn.Center = center
			group.Position = UDim2.fromOffset(center.X, center.Y)
			trace.Position = UDim2.new(0, traceX, 0.5, -barH / 2)
		end

		local age = now - arrivedAt
		local slam = easeOut(age / Tune.NAME_IN)
		local from = if isSlam then Tune.NAME_SLAM else Tune.NAME_PUNCH
		local nameSize = math.round(sizes.Name * (from + (1 - from) * slam))
		if nameSize ~= drawn.NameSize then
			drawn.NameSize = nameSize
			name.TextSize = nameSize
			nameCap.MaxTextSize = nameSize
			nameStroke.Thickness = math.max(1, math.round(nameSize * Theme.INK_SHARE))
		end
		local nameIn = if isSlam then math.clamp(age / Tune.NAME_ALPHA, 0, 1) else 1
		local nameAlpha = 1 - nameIn * (1 - fade)
		if nameAlpha ~= drawn.NameAlpha then
			drawn.NameAlpha = nameAlpha
			name.TextTransparency = nameAlpha
			nameStroke.Transparency = nameAlpha
		end
		-- Stepped in quarters: four steps read as a cooling and cost four writes.
		local cool = math.ceil(easeOut(age / Tune.NAME_COOL) * 4) / 4
		local nameColor = if cool >= 1 then speakerColor else WHITE:Lerp(speakerColor, cool)
		if nameColor ~= drawn.NameColor then
			drawn.NameColor = nameColor
			name.TextColor3 = nameColor
		end

		local ruleGrow = if isSlam then easeOut((age - Tune.RULE_AFTER) / Tune.RULE_IN) else 1
		local ruleH = math.round(sizes.RuleTall * ruleGrow / 2) * 2
		if ruleH ~= drawn.RuleH then
			drawn.RuleH = ruleH
			rule.Size = UDim2.fromOffset(sizes.RuleW, ruleH)
		end
		local ruleAlpha = 1 - (1 - Tune.RULE_ALPHA) * (1 - fade)
		if ruleAlpha ~= drawn.RuleAlpha then
			drawn.RuleAlpha = ruleAlpha
			rule.BackgroundTransparency = ruleAlpha
		end

		local traceU = age / Tune.TRACE_SECONDS
		local traceW = if traceU < 1 then math.round(sizes.TraceW * easeOut(traceU)) else 0
		if traceW ~= drawn.TraceW then
			drawn.TraceW = traceW
			trace.Size = UDim2.fromOffset(traceW, sizes.TraceH)
		end
		local traceAlpha = if traceU < 1 then 1 - (1 - Tune.TRACE_ALPHA) * (1 - traceU * traceU) else 1
		if traceAlpha ~= drawn.TraceAlpha then
			drawn.TraceAlpha = traceAlpha
			trace.BackgroundTransparency = traceAlpha
		end

		drawMeter(fade)

		if not portrait then return end
		local shown = if isSlam then Tune.PORTRAIT_SLAM + (1 - Tune.PORTRAIT_SLAM) * slam else 1
		shown *= 1 - (1 - Tune.PORTRAIT_OUT) * fade
		-- In hundredths: a slam is a few writes, never one a frame at rest.
		shown = math.round(shown * 100) / 100
		if shown ~= drawn.PortraitScale then
			drawn.PortraitScale = shown
			portraitScale.Scale = shown
		end
		portraitSlot.Visible = fade < 1
	end

	-- ===== Changes =====

	local function kick(letterCount: number)
		for _ = 1, letterCount do
			local index = math.random(Tune.METER_BARS)
			local level = Tune.KICK_MIN + (1 - Tune.KICK_MIN) * math.random()
			meterLevels[index] = math.max(meterLevels[index], level)
			if index > 1 then meterLevels[index - 1] = math.max(meterLevels[index - 1], level / 2) end
			if index < Tune.METER_BARS then meterLevels[index + 1] = math.max(meterLevels[index + 1], level / 2) end
		end
	end

	local function silenceMeter()
		for index = 1, Tune.METER_BARS do
			meterLevels[index] = 0
		end
	end

	-- A swap from a line still up only punches the name when the same speaker goes on; anything else slams it in.
	local function arrive(now: number, given: TPending)
		isSlam = state ~= "Swapping" or name.Text ~= given.Speaker
		state = "Typing"
		pending = nil
		lastNow = now
		root.Visible = true
		arrivedAt = now
		hold = given.Hold
		if portrait and portrait ~= given.Portrait then portrait.Parent = nil end
		portrait = given.Portrait
		local shown = given.Portrait
		if shown then
			shown.Size = UDim2.fromScale(1, 1)
			shown.Parent = portraitSlot
		end
		portraitSlot.Visible = shown ~= nil
		drawn.PortraitScale = -1
		for _, meterBar in meterBars do
			meterBar.Visible = shown == nil
		end
		name.Text = given.Speaker
		setColor(given.Color)
		layout(given.Speaker)
		line.Set(given.Text, WHITE:Lerp(given.Color, 0.6))
		place()
		nextAt = now + Tune.TYPE_AFTER
		meterFloor = Tune.TALKING
		kick(3)
		drawn.NameColor = nil
		drawn.NameSize = -1
	end

	local function hideAll()
		state = "Hidden"
		pending = nil
		line.Hide()
		root.Visible = false
		silenceMeter()
		if portrait then portrait.Parent = nil end
		portrait = nil
		name.Text = ""
	end

	local function leave(now: number)
		state = "Leaving"
		leaveAt = now
		line.FallOut()
		meterFloor = 0
	end

	local function step(now: number): boolean
		local dt = if lastNow then math.clamp(now - lastNow, 0, 0.1) else 0
		lastNow = now
		if state == "Hidden" then return false end

		if state == "Swapping" and now >= swapUntil then
			local given = pending
			if given then
				arrive(now, given)
			else
				hideAll()
				return false
			end
		end

		if state == "Typing" then
			local count = line.Count()
			local revealed = line.Revealed()
			while revealed < count and now >= nextAt do
				revealed += 1
				nextAt += Tune.LETTER + line.HoldAfter(revealed)
			end
			kick(line.Reveal(revealed))
			if revealed >= count then
				state = "Held"
				holdUntil = now + hold
				meterFloor = Tune.IDLE
			end
		end
		if state == "Held" and now >= holdUntil then leave(now) end

		local fall = Tune.FALL * dt
		for index, level in meterLevels do
			meterLevels[index] = if level > meterFloor then math.max(meterFloor, level - fall) else meterFloor
		end

		local fade = 0
		if state == "Leaving" then
			fade = math.clamp((now - leaveAt) / Tune.FADE, 0, 1)
		elseif state == "Cutting" then
			-- Flickers out with the words.
			local u = (now - leaveAt) / TypedLine.CUT_SECONDS
			fade = if u >= 1 then 1 elseif math.random() < u then 1 else 0.2 * math.random()
		end
		local isMoving = line.Step(dt)
		draw(now, fade)

		local isOut = (state == "Leaving" and now - leaveAt >= math.max(Tune.FADE, TypedLine.FALL_SECONDS))
			or (state == "Cutting" and now - leaveAt >= TypedLine.CUT_SECONDS)
		if isOut and not isMoving then
			-- A line said while this one went out comes in now.
			local given = pending
			if not given then
				hideAll()
				return false
			end
			state = "Hidden"
			arrive(now, given)
		end

		return true
	end

	return {
		Say = function(text: string, speaker: string, color: Color3, holdSeconds: number?, shown: GuiObject?)
			local given =
				{ Text = text, Speaker = speaker, Color = color, Hold = holdSeconds or Tune.HOLD, Portrait = shown }
			local now = clock()
			if state == "Hidden" then
				arrive(now, given)
				return
			end
			pending = given
			-- Already going out: it comes in once the old line is gone (step).
			if state == "Swapping" or state == "Leaving" or state == "Cutting" then return end
			line.FallOut()
			state = "Swapping"
			swapUntil = now + TypedLine.FALL_SECONDS
		end,
		Cut = function()
			if state == "Hidden" or state == "Cutting" then return end
			state = "Cutting"
			pending = nil
			leaveAt = clock()
			line.Cut()
			meterFloor = 0
			silenceMeter()
		end,
		Clear = hideAll,
		Leave = function()
			if state == "Hidden" or state == "Leaving" or state == "Cutting" then return end
			pending = nil
			leave(clock())
		end,
		SetBar = function(nextBar: () -> number)
			bar = nextBar
			drawn.CenterY = -1
		end,
		Step = step,
	}
end

return Radio
