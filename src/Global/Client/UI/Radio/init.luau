-- The radio line in a scene's bottom bar, no box: a voice meter that jumps with each letter (or the speaker's own
-- face, GOOBER's screen, in its place, booting on, talking and switching off with the line), the speaker's name, a thin
-- rule and the words typing in, all centred in the bar; out of a scene (bare) it stands over the HUD's Gold counter
-- with no bar. Name and words are lettered as the billboards are (TypedLine): the name's letters stamp in one after
-- another in its colour and hop when the same speaker goes on, the words stamp in as they are typed, and a light
-- crosses them once they are whole. A line comes in on a trace drawn out along the bar's top edge from the rule; it
-- falls out letter by letter once held, or breaks up as the meter flatlines when the voice is cut. Laid out in screen
-- px from its parent's size, so every edge is a whole pixel; its own clock (Step) drives the typing too, so a story
-- mounts it alone.
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local sceneBar = require(script.sceneBar)

local Font = Theme.Font

-- A face drawn in the meter's place (32 x 24 of its pixels), told what its line does as the line does it.
export type TPortrait = {
	Frame: GuiObject,
	-- The line comes in (`isSlam`: after silence or another speaker) with `mood`, the face's own word for it.
	Arrive: (text: string, mood: string?, isSlam: boolean) -> (),
	-- Whether the line is in a letterbox's bar, which nothing of the face may leave (told before Arrive).
	SetInBar: ((isInBar: boolean) -> ())?,
	-- The line falls out and nothing follows it.
	Leave: () -> (),
	-- The voice cut off mid-word.
	Cut: () -> (),
	Step: (now: number) -> (),
}

export type TRadio = {
	-- `text` is rich text (`<font color>` words bob); `speaker` the name, `color` theirs; `hold` the seconds it stays
	-- once whole; `portrait` a face drawn in the meter's place, in `mood`. A line already up falls out (or finishes
	-- breaking up) first.
	Say: (text: string, speaker: string, color: Color3, hold: number?, portrait: TPortrait?, mood: string?) -> (),
	-- The voice cut off: the words break up, the meter flatlines.
	Cut: () -> (),
	-- Gone at once.
	Clear: () -> (),
	-- Falls out now, wherever it was.
	Leave: () -> (),
	-- The bottom bar's height as drawn, a share of the screen's; or `bare`, the px over the screen's bottom the line's
	-- lowest edge stands at with no bar drawn (a line out of a scene, over the HUD), no trace running along its edge.
	-- `room` keeps a bare line to a part of the screen (the lobby's, between a page's panels): its middle and the most
	-- it takes across, in px; its words then keep to a bar's rows, drawn smaller if they must.
	SetBar: (bar: () -> number, bare: (() -> number)?, room: TRoom?) -> (),
	-- One frame at `now` (UiClock time); returns whether it is still up.
	Step: (now: number) -> boolean,
}

export type TRoom = () -> (number, number)

type TState = "Hidden" | "Typing" | "Held" | "Swapping" | "Leaving" | "Cutting"
type TPending = {
	Text: string,
	Speaker: string,
	Color: Color3,
	Hold: number,
	Portrait: TPortrait?,
	Mood: string?,
}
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
	-- What the portrait slams in from, so as not to leave the bar.
	Slam: number,
	-- The least room the line takes in a bar (sceneBar.Least).
	Room: number,
}

local Tune = table.freeze({
	-- Sizes in px at 1080, scaled by Theme.HudScale (the words', a row's and the face's are sceneBar's).
	NAME = 32,
	-- In a bar, words that would take more than its rows (a longer language) are drawn smaller, down to this.
	TEXT_LEAST = 22,
	METER_BARS = 4,
	METER_WIDTH = 5,
	METER_GAP = 3,
	METER_HEIGHT = 34,
	METER_MIN = 4,
	-- A portrait in the meter's place slams in from PORTRAIT_SLAM with the name (from less where its bar is low, so it
	-- never leaves it: PORTRAIT_CLEAR px are kept to the bar's edges) and leaves shrinking to PORTRAIT_OUT as the line
	-- fades.
	-- Over the HUD the face is smaller: the line stands between the Gold counter and the toast.
	PORTRAIT_PIXEL_BARE = 3,
	PORTRAIT_SLAM = 1.15,
	PORTRAIT_CLEAR = 2,
	PORTRAIT_OUT = 0.85,
	PORTRAIT_GAP_AFTER = 16,
	-- meter | name | rule | words.
	METER_GAP_AFTER = 10,
	RULE_GAP = 18,
	RULE_WIDTH = 2,
	RULE_HEIGHT = 40,
	-- The words' column at most, in a bar and over the HUD, and the room kept clear at the screen's right: HOLD TO SKIP
	-- rides the bar's right end (CutsceneController). A line is centred, moved left only where it would reach that
	-- room (a narrow screen), as far as EDGE from the left (GOOBER's sign stands there). Over the HUD both sides keep
	-- SIDE.
	COLUMN = 1100,
	COLUMN_BARE = 900,
	SIDE = 470,
	EDGE = 100,
	-- Seconds a letter, and before the first types (the name's slam).
	LETTER = 0.018,
	TYPE_AFTER = 0.12,
	HOLD = 2.6,
	-- The name's letters stamp in NAME_STAGGER apart as the line comes in (the face slams over SLAM_IN with them); a new
	-- line by the same speaker hops them.
	NAME_STAGGER = 0.035,
	SLAM_IN = 0.22,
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

-- The radio line, drawn under `parent` (a frame filling the screen), timed on `clock` (UiClock.Now); `placed` is told
-- where a bare line's top stands in px over the screen's bottom whenever that changes (its lowest edge moves with what
-- it stands on: the Gold stepping up over the bought abilities), and nil as it goes, for what must make room for it. `sizeOf` is
-- the screen's size in px (`parent`'s own unless given).
function Radio.New(
	parent: GuiObject,
	clock: () -> number,
	placed: ((top: number?) -> ())?,
	sizeOf: (() -> Vector2)?
): TRadio
	local function screenSize(): Vector2
		return if sizeOf then sizeOf() else parent.AbsoluteSize
	end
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
	local lastNow: number? = nil
	-- The screen's size the line up was laid out for (layout).
	local laidAt = Vector2.zero
	-- When the line came in, and whether it slams in (a new speaker) or goes on (the same one again).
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
		Slam = 1,
		Room = 0,
	}
	local portrait: TPortrait? = nil
	local bare: (() -> number)? = nil
	local room: TRoom? = nil
	-- The speaker whose name is up, and how many of its letters have stamped in.
	local nameText = ""
	local nameShown = 0
	local traceX = 0
	local nameW = 0
	-- The words' column at most, and their widest row as placed.
	local columnW = 0
	local wordsW = 0
	local groupW = 0
	local groupH = 0
	local meterLevels = table.create(Tune.METER_BARS, 0)
	local meterFloor = 0
	-- What the draw last wrote, so a line at rest writes nothing.
	local drawn = {
		RuleH = -1,
		RuleAlpha = -1,
		TraceW = -1,
		TraceAlpha = -1,
		MeterAlpha = -1,
		Meter = table.create(Tune.METER_BARS, -1),
		PortraitScale = -1,
		IsPortraitShown = false,
		Top = nil :: number?,
		Center = Vector2.zero,
		WindowH = -1,
	}

	-- ===== The instances =====

	local root = frame("Radio", 1)
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false

	local group = frame("Group", 1)
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.BackgroundTransparency = 1
	-- The bar as drawn (with the trace on its edge): a letter or a sign's cube landing never shows past it.
	local window = frame("Bar", 1)
	window.AnchorPoint = Vector2.new(0, 1)
	window.Position = UDim2.fromScale(0, 1)
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	window.Parent = root
	group.Parent = window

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

	local name = TypedLine.new(Font.Display, 9, "Deep")
	name.Root.Name = "Speaker"
	name.Root.Parent = group

	local rule = frame("Rule", 3)
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Parent = group

	local line = TypedLine.new(Font.Display, 5)
	line.Root.Name = "Words"
	line.Root.Parent = group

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

	-- Everything but the words sized for the line up and the screen as it is: their column, the pieces left of it.
	local function layout(speaker: string)
		local size = screenSize()
		laidAt = size
		scale = Theme.HudScale(size.Y)
		sizes.Name = px(Tune.NAME)
		sizes.MeterTall = px(Tune.METER_HEIGHT)
		sizes.MeterLow = px(Tune.METER_MIN)
		sizes.MeterBar = px(Tune.METER_WIDTH)
		sizes.RuleW = px(Tune.RULE_WIDTH)
		sizes.RuleTall = px(Tune.RULE_HEIGHT)
		sizes.TraceH = px(Tune.TRACE_HEIGHT)
		local facePixel = sceneBar.FacePixel(if bare then Tune.PORTRAIT_PIXEL_BARE else sceneBar.PORTRAIT_PIXEL, scale)
		sizes.PortraitW = sceneBar.PORTRAIT.X * facePixel
		sizes.PortraitH = sceneBar.PORTRAIT.Y * facePixel
		sizes.Room = sceneBar.Least(size.Y)
		sizes.Slam = if bare
			then Tune.PORTRAIT_SLAM
			else math.clamp((sizes.Room - 2 * Tune.PORTRAIT_CLEAR) / sizes.PortraitH, 1, Tune.PORTRAIT_SLAM)
		name.Layout({
			Width = math.huge,
			TextSize = sizes.Name,
			LineHeight = math.round(sizes.Name * sceneBar.LINE_HEIGHT),
		})
		-- As the name's line draws it (TypedLine translates what it is given).
		nameW = math.ceil(TypedLine.Width(Translate.T(speaker), Font.Display, sizes.Name))
		local leftW = leadW() + leadGap() + nameW + 2 * px(Tune.RULE_GAP) + px(Tune.RULE_WIDTH)
		local column = if bare
			then math.min(px(Tune.COLUMN_BARE), size.X - 2 * px(Tune.SIDE) - leftW)
			else math.min(px(Tune.COLUMN), size.X - px(Tune.SIDE) - px(Tune.EDGE) - leftW)
		if bare and room then
			local _, most = room()
			column = most - leftW
		end
		columnW = math.max(px(sceneBar.TEXT) * 6, column)
	end

	-- The words laid out in their column, smaller until they take no more rows than a bar holds and no row is wider than
	-- the column (a word longer than it).
	local function fit()
		local textSize = px(sceneBar.TEXT)
		local least = px(Tune.TEXT_LEAST)
		local mostRows = if bare and not room then math.huge else sceneBar.ROWS
		while true do
			sizes.LineH = math.round(textSize * sceneBar.LINE_HEIGHT)
			line.Layout({ Width = columnW, TextSize = textSize, LineHeight = sizes.LineH })
			local isFitting = line.Rows() <= mostRows and line.Width() <= columnW
			if isFitting or textSize <= least then return end
			textSize -= 1
		end
	end

	-- Places the pieces along the group once the line is set: the group's width is the words' widest row.
	local function place()
		wordsW = line.Width()
		local wordsH = line.Rows() * sizes.LineH
		local lead = leadW()
		local ruleX = lead + leadGap() + nameW + px(Tune.RULE_GAP)
		local wordsX = ruleX + sizes.RuleW + px(Tune.RULE_GAP)
		groupW = wordsX + math.ceil(wordsW)
		local leadH = if portrait then sizes.PortraitH else sizes.MeterTall
		groupH = math.max(wordsH, leadH)
		group.Size = UDim2.fromOffset(groupW, groupH)
		sizes.TraceW = groupW + 2 * px(Tune.TRACE_PAST)

		local barGap = px(Tune.METER_GAP)
		for index, meterBar in meterBars do
			meterBar.Position = UDim2.new(0, (index - 1) * (sizes.MeterBar + barGap) + sizes.MeterBar / 2, 0.5, 0)
		end
		portraitSlot.Position = UDim2.new(0, lead / 2, 0.5, 0)
		portraitSlot.Size = UDim2.fromOffset(sizes.PortraitW, sizes.PortraitH)
		name.Root.Position = UDim2.new(0, lead + leadGap(), 0.5, 0)
		traceX = ruleX + sizes.RuleW / 2
		rule.Position = UDim2.new(0, traceX, 0.5, 0)
		line.Root.Position = UDim2.new(0, wordsX, 0.5, 0)
		drawn.Center = Vector2.zero
		drawn.TraceW = -1
		table.clear(drawn.Meter)
	end

	-- ===== Drawing =====

	local function setColor(color: Color3)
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
		local size = screenSize()
		local barH = math.round(size.Y * bar() / 2) * 2
		-- A bar sliding in or away carries the line with it: its middle never nearer the bar's top than the line needs.
		local roomH = math.max(barH, sizes.Room)
		local center = if bare
			then Vector2.new(math.round(if room then (room()) else size.X / 2), size.Y - bare() - math.ceil(groupH / 2))
			else Vector2.new(
				math.min(math.round(size.X / 2), size.X - px(Tune.SIDE) - math.ceil(groupW / 2)),
				size.Y - barH + math.ceil(roomH / 2)
			)
		local windowH = if bare then size.Y else barH + sizes.TraceH
		local top = if bare then bare() + groupH else nil
		if placed and top ~= drawn.Top then
			drawn.Top = top
			placed(top)
		end
		if center ~= drawn.Center or windowH ~= drawn.WindowH then
			drawn.Center, drawn.WindowH = center, windowH
			window.Size = UDim2.new(1, 0, 0, windowH)
			group.Position = UDim2.fromOffset(center.X, center.Y - (size.Y - windowH))
			trace.Position = UDim2.new(0, traceX, 0.5, size.Y - barH - center.Y)
		end

		local age = now - arrivedAt
		local slam = easeOut(age / Tune.SLAM_IN)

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
		local traceW = if traceU < 1 and not bare then math.round(sizes.TraceW * easeOut(traceU)) else 0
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
		local shown = if isSlam then sizes.Slam + (1 - sizes.Slam) * slam else 1
		shown *= 1 - (1 - Tune.PORTRAIT_OUT) * fade
		-- In hundredths: a slam is a few writes, never one a frame at rest.
		shown = math.round(shown * 100) / 100
		if shown ~= drawn.PortraitScale then
			drawn.PortraitScale = shown
			portraitScale.Scale = shown
		end
		local isShown = fade < 1
		if isShown ~= drawn.IsPortraitShown then
			drawn.IsPortraitShown = isShown
			portraitSlot.Visible = isShown
		end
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

	-- A swap from a line still up only hops the name when the same speaker goes on; anything else stamps it in.
	local function arrive(now: number, given: TPending)
		isSlam = state ~= "Swapping" or nameText ~= given.Speaker
		state = "Typing"
		pending = nil
		lastNow = now
		root.Visible = true
		arrivedAt = now
		hold = given.Hold
		if portrait and portrait ~= given.Portrait then portrait.Frame.Parent = nil end
		local shown = given.Portrait
		if shown then
			shown.Frame.Size = UDim2.fromScale(1, 1)
			shown.Frame.Parent = portraitSlot
			-- Kept to a part of the screen, something stands over it: the face's sign goes beside it there too.
			if shown.SetInBar then shown.SetInBar(bare == nil or room ~= nil) end
			shown.Arrive(given.Text, given.Mood, isSlam or portrait ~= shown)
		end
		portrait = shown
		portraitSlot.Visible = shown ~= nil
		drawn.IsPortraitShown = shown ~= nil
		drawn.PortraitScale = -1
		for _, meterBar in meterBars do
			meterBar.Visible = shown == nil
		end
		setColor(given.Color)
		layout(given.Speaker)
		if isSlam then
			nameText = given.Speaker
			nameShown = 0
			name.Set(given.Speaker, given.Color)
		else
			name.Hop()
		end
		line.Set(given.Text, given.Color)
		fit()
		place()
		nextAt = now + Tune.TYPE_AFTER
		meterFloor = Tune.TALKING
		kick(3)
	end

	local function hideAll()
		state = "Hidden"
		pending = nil
		line.Hide()
		root.Visible = false
		silenceMeter()
		if portrait then portrait.Frame.Parent = nil end
		portrait = nil
		name.Hide()
		nameText = ""
		drawn.Top = nil
		if placed then placed(nil) end
	end

	local function leave(now: number)
		state = "Leaving"
		leaveAt = now
		line.FallOut()
		name.FallOut()
		meterFloor = 0
		if portrait and not pending then portrait.Leave() end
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

		-- The screen's size or its scale is another than the line was laid out at.
		local size = screenSize()
		local isUp = state == "Typing" or state == "Held"
		if isUp and (size ~= laidAt or Theme.HudScale(size.Y) ~= scale) then
			layout(nameText)
			fit()
			place()
		end
		-- Letters a translation brought were laid out on a stand-in width, and have been measured since.
		if isUp and line.Width() ~= wordsW then
			fit()
			place()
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
				line.Shine()
			end
		end
		if (state == "Typing" or state == "Held") and nameShown < name.Count() then
			local due = math.floor((now - arrivedAt) / Tune.NAME_STAGGER) + 1
			if due > nameShown then
				nameShown = due
				name.Reveal(due)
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
		if name.Step(dt) then isMoving = true end
		draw(now, fade)
		if portrait then portrait.Step(now) end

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
		Say = function(
			text: string,
			speaker: string,
			color: Color3,
			holdSeconds: number?,
			shown: TPortrait?,
			mood: string?
		)
			local given = {
				Text = text,
				Speaker = speaker,
				Color = color,
				Hold = holdSeconds or Tune.HOLD,
				Portrait = shown,
				Mood = mood,
			}
			local now = clock()
			if state == "Hidden" then
				arrive(now, given)
				return
			end
			pending = given
			-- Already going out: it comes in once the old line is gone (step).
			if state == "Swapping" or state == "Leaving" or state == "Cutting" then return end
			line.FallOut()
			if speaker ~= nameText then name.FallOut() end
			state = "Swapping"
			swapUntil = now + TypedLine.FALL_SECONDS
		end,
		Cut = function()
			if state == "Hidden" or state == "Cutting" then return end
			state = "Cutting"
			pending = nil
			leaveAt = clock()
			line.Cut()
			name.Cut()
			meterFloor = 0
			silenceMeter()
			if portrait then portrait.Cut() end
		end,
		Clear = hideAll,
		Leave = function()
			if state == "Hidden" or state == "Leaving" or state == "Cutting" then return end
			pending = nil
			leave(clock())
		end,
		SetBar = function(nextBar: () -> number, nextBare: (() -> number)?, nextRoom: TRoom?)
			bar = nextBar
			bare = nextBare
			room = nextRoom
		end,
		Step = step,
	}
end

return Radio
