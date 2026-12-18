--!nonstrict
-- The scrollbar every scroll draws beside its window (the engine's own hidden on every ScrollingFrame by
-- EngineBarHidden): his slim accent pill in a dark groove. It follows the scroll on a spring, widens and glows under the
-- hand, is dragged or clicked to a place, squashes against an end the player scrolled into, and is gone while nothing
-- overflows. It unrolls out of its middle once its panel is in, the thumb riding it swollen and lit, and rolls up the
-- same way; content that takes the bar's room back while nothing overflows (spec.Room) makes way for it first and
-- closes up after it.
--
-- Window is every grid's scroll (the index's pages, the weapons list, the equipment grid, the classes list): the
-- window under a panel's header with the bar in the margin right of it, so every list scrolls, clips and makes room
-- for its bar alike. Follow glides one to keep something that moved in view.
--
-- The canvas's offset is in design px, but CanvasPosition is in screen px: under a screen's UIScale the scroll ends at
-- the canvas's height times that scale, so on a screen under 1080 a bar worked from design px stopped part way down
-- with the list at its end. Every read and write of CanvasPosition goes through Units. The canvas must be sized in
-- offset (not AutomaticCanvasSize). The window's height is read from its offset where it has one; otherwise it is
-- worked out from the absolute pair, which a UIScale changes on both at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PixelSnap = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PixelSnap)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette

local Scrollbar = {}

-- How many screen px (CanvasPosition's) one of `frame`'s design px is: the UIScales over it. Read off the window's
-- offset height where it has one, else off the canvas's; 1 until it is laid out.
function Scrollbar.Units(frame: ScrollingFrame): number
	local window = frame.Size.Y
	if window.Scale == 0 and window.Offset > 0 and frame.AbsoluteSize.Y > 0 then
		return frame.AbsoluteSize.Y / window.Offset
	end
	local canvas = frame.CanvasSize.Y.Offset
	local absolute = frame.AbsoluteCanvasSize.Y
	return if canvas > 0 and absolute > 0 then absolute / canvas else 1
end

-- Sizes in design px, periods in seconds.
local Tune = table.freeze({
	-- The drawn thumb, and under the hand or held.
	WIDTH = 8,
	HOT_WIDTH = 12,
	GROOVE = 4,
	-- What takes the hand: wider than what is drawn, so a finger can catch it. It must stop short of the list.
	GRAB = 28,
	MIN_THUMB = 48,
	FOLLOW = 0.1,
	FOLLOW_DAMPING = 0.85,
	LIGHT = 0.12,
	SHOW = 0.22,
	-- Reaching an end squashes the thumb this many px against it, and it rings back.
	SQUASH = 10,
	SQUASH_PERIOD = 0.3,
	SQUASH_DAMPING = 0.45,
	-- A wheel or touch pan this recent makes an end squash: a page that resets its scroll just slides.
	PLAYER_SCROLL = 0.35,
	-- Its way in: the groove unrolls out of its middle, a touch past its length and back (1.5%), the thumb riding it
	-- swollen and lit with one flash that settles with no ring; it rolls up into its middle the same way out. The
	-- thumb shows over the first share of the unroll, so a sliver never pops in.
	UNROLL = 0.28,
	UNROLL_DAMPING = 0.8,
	THUMB_FROM = 0.25,
	ARRIVE_PERIOD = 0.4,
	-- A list that grows or shrinks under a bar already drawn: its thumb eases to its new length with half the flash.
	RESIZE_FLASH = 0.5,
	-- The content's room (spec.Room) opens and closes on its own glide, overlapping the bar: the bar starts unrolling
	-- once the room is this far open, and the room starts closing once the bar is this far rolled up.
	ROOM = 0.3,
	ROOM_DAMPING = 0.9,
	BAR_AFTER_ROOM = 0.45,
	ROOM_AFTER_BAR = 0.35,
	-- Follow's glide.
	GLIDE = 0.45,
})

-- Every Window's room, in design px: how far its clip reaches past the panel's sides (the cards' glow, about 30 px,
-- is not cut off flat along them), the bar's margin at either end of the window, the window's bottom over the panel's
-- (scrolled content is cut off above its inset line, the 3 px edge, 7 in, 1 thick, and a px clear, never across it),
-- the room a canvas keeps under its last row (a press's brackets reach 17 out), and from the panel's right edge the
-- bar's middle and the content's right edge: the bar stands clear of a card's brackets at a press and, under the hand
-- (12 wide), of the panel's inset line. With no bar the content takes its room back, to WIDE_FROM_RIGHT in from the
-- panel's right, as far in as every panel's content starts from its left.
Scrollbar.Room = table.freeze({
	GLOW = 16,
	BAR_MARGIN = 12,
	BOTTOM = 12,
	UNDER = 17,
	BAR_FROM_RIGHT = 18,
	CONTENT_FROM_RIGHT = 41,
	WIDE_FROM_RIGHT = 24,
})

-- Every ScrollingFrame's props for the engine's own bar, put in among its others: a thickness of 0 alone still draws its
-- thumb as a 1 px line down the frame's edge, a second bar beside ours (past the panel's, where a window reaches out
-- for its cards' glow).
Scrollbar.EngineBarHidden = table.freeze({
	ScrollBarThickness = 0,
	ScrollBarImageTransparency = 1,
})

-- How much wider a Window's content grows with no bar.
local WINDOW_REACH = Scrollbar.Room.CONTENT_FROM_RIGHT - Scrollbar.Room.WIDE_FROM_RIGHT
local GROOVE_COLOR = Color3.fromRGB(30, 22, 54)
local GROOVE_EDGE = Color3.fromRGB(72, 56, 112)
-- The glide under way on each window (Follow), so a newer one takes over and a player's own scroll stops it.
local glides: { [ScrollingFrame]: { From: number, To: number, At: number, Written: number } } = setmetatable(
	{},
	{ __mode = "k" }
)

-- How much wider content laid out for the bar grows without it, at `room` (spec.Room's value, 1 with the bar and 0
-- without): by `reach` (design px), a Window's own room when nil.
function Scrollbar.Widen(room: number, reach: number?): number
	return (reach or WINDOW_REACH) * (1 - room)
end

-- `x` (design px) in content laid out for the bar, spread over the bar's room as it goes (Widen): `first` stays put
-- and `last` moves out by the whole room, so a grid's first column holds and its last ends where the panel's header
-- rule does; a point between moves in proportion.
function Scrollbar.Spread(x: number, first: number, last: number, room: number, reach: number?): number
	if last <= first then return x end
	return x + Scrollbar.Widen(room, reach) * (x - first) / (last - first)
end

export type TSpec = {
	-- The bar's length in design px: the window's height, less any margin the caller keeps. A source for a window
	-- whose height follows something else (the lobby's panels follow the top bar).
	Length: number | () -> number,
	Accent: Color3?,
	-- 0 to 1, the screen's own fade, for a bar not inside a group that fades it. Nil for always.
	Shown: (() -> number)?,
	-- Where the content's room for the bar goes, for content that takes it back while nothing overflows: written 1 with
	-- the bar and 0 without, gliding between while the screen is in (placed while it is not, so a screen opens where it
	-- lands). The bar unrolls into the room once it is opening and rolls up before it closes.
	Room: ((number) -> ())?,
	-- A bar across under a window that scrolls sideways (a squad row's relics): the same bar laid along X, `Length` its
	-- width.
	IsAcross: boolean?,
}

-- The bar for `frame`, sized `Tune.GRAB` x `spec.Length` (`spec.Length` x `Tune.GRAB` across): `props` places it
-- (AnchorPoint, Position, ZIndex).
function Scrollbar.Build(frame: ScrollingFrame, spec: TSpec, props: { [any]: any }): TextButton
	local accent = spec.Accent or Palette.Pink
	-- The axis it runs along: Y down a window, X across one.
	local isAcross = spec.IsAcross == true
	local function axis(value: Vector2): number
		return if isAcross then value.X else value.Y
	end
	local function axisOf(value: UDim2): UDim
		return if isAcross then value.X else value.Y
	end
	-- A UDim2 of `long` along the bar and `thick` across it.
	local function rect(longScale: number, long: number, thickScale: number, thick: number): UDim2
		if isAcross then return UDim2.new(longScale, long, thickScale, thick) end
		return UDim2.new(thickScale, thick, longScale, long)
	end
	local given = spec.Length
	local length = if type(given) == "function"
		then given
		else function(): number
			return given :: number
		end
	local outer = spec.Shown

	-- The canvas, the window and the scroll, in the canvas's own px.
	local canvasUnits = source(0)
	local windowUnits = source(0)
	local scrolled = source(0)
	-- Screen px a design px (Units) as the UIScales over the frame say, followed without reading AbsoluteSize: read
	-- after a write anywhere in the screen, that lays the whole ScreenGui out again there and then (performance/18).
	local uiScale = PixelSnap.Scale(frame)
	local function units(): number
		local current = uiScale()
		return if current > 0 then current else 1
	end
	-- Everything read before anything is written, for the same reason: the sources' effects write the bar.
	local function measure()
		local canvas = axisOf(frame.CanvasSize).Offset
		local window = axisOf(frame.Size).Offset
		if axisOf(frame.Size).Scale ~= 0 then
			local absoluteCanvas = axis(frame.AbsoluteCanvasSize)
			window = if absoluteCanvas > 0 then canvas * axis(frame.AbsoluteWindowSize) / absoluteCanvas else 0
		end
		local y = axis(frame.CanvasPosition) / units()
		vide.batch(function()
			canvasUnits(canvas)
			windowUnits(window)
			scrolled(y)
		end)
	end

	local range = derive(function(): number
		return math.max(canvasUnits() - windowUnits(), 0)
	end)
	local isNeeded = derive(function(): boolean
		return windowUnits() > 0 and range() > 1
	end)
	local thumbLength = derive(function(): number
		local canvas = canvasUnits()
		local long = length()
		if canvas <= 0 then return long end
		-- A window shorter than the shortest thumb (a list folding away) takes a thumb its own length.
		return math.clamp(long * windowUnits() / canvas, math.min(Tune.MIN_THUMB, long), long)
	end)
	local thumbTop = derive(function(): number
		local share = if range() > 0 then math.clamp(scrolled() / range(), 0, 1) else 0
		return share * (length() - thumbLength())
	end)

	local isHovered = source(false)
	local isHeld = source(false)
	local top = Hand.Spring(thumbTop, Tune.FOLLOW, Tune.FOLLOW_DAMPING)
	local size = Hand.Spring(thumbLength, Tune.FOLLOW, Tune.FOLLOW_DAMPING)
	local light = Hand.Spring(function(): number
		return if isHovered() or isHeld() then 1 else 0
	end, Tune.LIGHT)
	-- Its panel is in (the screen's fade near full): the bar draws only then, so its way in is seen rather than spent
	-- under the panel's own fade. Derived: the fade changes every frame of an open, the answer once.
	local isIn = derive(function(): boolean
		return not outer or outer() > 0.99
	end)
	-- The content's room for the bar: open while it is needed or still drawn, so the bar rolls up before it closes.
	-- The room and the unroll each wait on the other, so the unroll's answer comes back through a source.
	local isBarOut = source(false)
	local roomTarget = derive(function(): number
		return if isNeeded() or isBarOut() then 1 else 0
	end)
	local roomOpen = Hand.Spring(roomTarget, Tune.ROOM, Tune.ROOM_DAMPING)
	vide.effect(function()
		local target = roomTarget()
		if isIn() then return end
		vide.untrack(function()
			roomOpen(target)
		end)
	end)
	local giveRoom = spec.Room
	vide.effect(function()
		if not giveRoom then return end
		giveRoom(roomOpen())
	end)
	-- It unrolls once its room is opening (the content making way for it, where the content takes its room back).
	local isDrawing = derive(function(): boolean
		return isNeeded() and isIn() and (not giveRoom or roomOpen() >= Tune.BAR_AFTER_ROOM)
	end)
	local unroll = Hand.Spring(function(): number
		return if isDrawing() then 1 else 0
	end, Tune.UNROLL, Tune.UNROLL_DAMPING)
	-- How much of its length is drawn, a touch past 1 at the unroll's overshoot.
	local unrolled = function(): number
		return math.max(unroll(), 0)
	end
	local isUnrolled = derive(function(): boolean
		return unrolled() > Tune.ROOM_AFTER_BAR
	end)
	vide.effect(function()
		isBarOut(isUnrolled())
	end)
	local shown = function(): number
		local value = math.clamp(unrolled() / Tune.THUMB_FROM, 0, 1)
		return if outer then value * outer() else value
	end
	-- The flash and swell it lands with, struck as it starts to unroll.
	local arrive, strikeArrive = Hand.Kick(Tune.ARRIVE_PERIOD, 1)
	vide.effect(function()
		if not isDrawing() then return end
		vide.untrack(function()
			strikeArrive(1)
		end)
	end)
	-- Half of it again when the list grows or shrinks under a bar already drawn.
	local lastCanvas = 0
	vide.effect(function()
		local canvas = canvasUnits()
		vide.untrack(function()
			if math.abs(canvas - lastCanvas) > 1 and lastCanvas > 0 and unrolled() > 0.99 and isNeeded() then
				strikeArrive(Tune.RESIZE_FLASH)
			end
			lastCanvas = canvas
		end)
	end)
	local squash, strike = Hand.Kick(Tune.SQUASH_PERIOD, Tune.SQUASH_DAMPING)
	-- Which end the squash pins the thumb to: -1 the top, 1 the bottom.
	local squashEnd = 1
	local lastEnd = 0
	local lastPlayerScroll = -math.huge

	-- A bar that appears is placed where it belongs, not slid in from where it was.
	vide.effect(function()
		if not isNeeded() then return end
		vide.untrack(function()
			top(thumbTop())
			size(thumbLength())
		end)
	end)

	local function onScrolled()
		local y = axis(frame.CanvasPosition) / units()
		scrolled(y)
		local most = range()
		local atEnd = if most <= 0 then 0 elseif y <= 0.5 then -1 elseif y >= most - 0.5 then 1 else 0
		local isPlayers = isHeld() or os.clock() - lastPlayerScroll < Tune.PLAYER_SCROLL
		if atEnd ~= 0 and atEnd ~= lastEnd and isPlayers then
			squashEnd = atEnd
			strike(1)
		end
		lastEnd = atEnd
	end

	local connections = {
		frame:GetPropertyChangedSignal("CanvasSize"):Connect(measure),
		frame:GetPropertyChangedSignal("Size"):Connect(measure),
		frame:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(measure),
		frame:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(measure),
		frame:GetPropertyChangedSignal("CanvasPosition"):Connect(onScrolled),
		frame.InputChanged:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseWheel or kind == Enum.UserInputType.Touch then
				lastPlayerScroll = os.clock()
			end
		end),
	}
	measure()

	-- The drag: where along the bar the hand is, in design px, from the bar's place on screen (an InputObject and
	-- AbsolutePosition are in the same space). The bar's own rect, not the groove's, which is short while it draws.
	local bar: TextButton
	local grabOffset = 0
	local dragConnections: { RBXScriptConnection } = {}
	local function along(input: InputObject): number
		local scale = axis(bar.AbsoluteSize) / length()
		if scale <= 0 then return 0 end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		return (axis(at) - axis(bar.AbsolutePosition)) / scale
	end
	local function dragTo(input: InputObject)
		local room = length() - thumbLength()
		if room <= 0 then return end
		local share = math.clamp((along(input) - grabOffset) / room, 0, 1)
		local to = share * range() * (if isAcross then units() else Scrollbar.Units(frame))
		local position = frame.CanvasPosition
		frame.CanvasPosition = if isAcross then Vector2.new(to, position.Y) else Vector2.new(position.X, to)
	end
	local function release()
		for _, connection in dragConnections do
			connection:Disconnect()
		end
		table.clear(dragConnections)
		if isHeld() then isHeld(false) end
	end
	local function grab(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
		-- Not a finger sliding in, which fires InputBegan too: it would jump the list to itself.
		if input.UserInputState ~= Enum.UserInputState.Begin then return end
		if not isNeeded() then return end
		-- On the thumb, it is held where it was caught; on the groove, the thumb's middle jumps to the hand.
		local at = along(input)
		local from = thumbTop()
		grabOffset = if at >= from and at <= from + thumbLength() then at - from else thumbLength() / 2
		isHeld(true)
		SoundsCore.PlayClick()
		dragTo(input)
		table.insert(
			dragConnections,
			UserInputService.InputChanged:Connect(function(moved: InputObject)
				local movedKind = moved.UserInputType
				if movedKind == Enum.UserInputType.MouseMovement or movedKind == Enum.UserInputType.Touch then
					dragTo(moved)
				end
			end)
		)
		table.insert(
			dragConnections,
			UserInputService.InputEnded:Connect(function(ended: InputObject)
				local endedKind = ended.UserInputType
				if endedKind == Enum.UserInputType.MouseButton1 or endedKind == Enum.UserInputType.Touch then
					release()
				end
			end)
		)
	end

	vide.cleanup(function()
		release()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)

	-- The thumb's rect with its squash: the end it hit holds still, the far end gives.
	local squashPx = function(): number
		return Tune.SQUASH * squash()
	end
	-- The arrival's flash lights it as the hand does.
	local lit = function(): number
		return math.max(light(), arrive())
	end
	local width = function(): number
		return Tune.WIDTH + (Tune.HOT_WIDTH - Tune.WIDTH) * lit()
	end

	local groove = create("Frame")({
		Name = "Groove",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			return rect(unrolled(), 0, 0, Tune.GROOVE)
		end,
		BackgroundColor3 = GROOVE_COLOR,
		BackgroundTransparency = function()
			return 1 - 0.85 * shown()
		end,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke")({
			Color = GROOVE_EDGE,
			Thickness = 1,
			Transparency = function()
				return 1 - 0.5 * shown()
			end,
		}),
	}) :: Frame

	local thumb = create("Frame")({
		Name = "Thumb",
		AnchorPoint = if isAcross then Vector2.new(0, 0.5) else Vector2.new(0.5, 0),
		-- It rides the groove as it unrolls: its place and length taken into the share drawn, round the middle.
		Position = function()
			local offset = if squashEnd > 0 then squashPx() else 0
			local share = unrolled()
			local at = math.round(length() * (1 - share) / 2 + (top() + offset) * share)
			return if isAcross then UDim2.new(0, at, 0.5, 0) else UDim2.new(0.5, 0, 0, at)
		end,
		Size = function()
			local long = math.max(size() - math.abs(squashPx()), 8) * unrolled()
			return rect(0, math.round(long), 0, math.round(width()))
		end,
		BackgroundColor3 = function()
			return accent:Lerp(Palette.White, 0.2 * light() + 0.5 * arrive())
		end,
		BackgroundTransparency = function()
			return 1 - shown()
		end,
		BorderSizePixel = 0,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		-- Lit down its left (across, along its top), as his slabs are lit from the upper left.
		create("UIGradient")({
			Rotation = if isAcross then 90 else 0,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.45, Color3.new(0.92, 0.92, 0.92)),
				ColorSequenceKeypoint.new(1, Color3.new(0.62, 0.62, 0.62)),
			}),
		}),
		create("UIShadow")({
			Name = "Glow",
			BlurRadius = UDim.new(0, 14),
			Color = accent,
			Offset = UDim2.new(),
			Spread = UDim2.new(),
			Transparency = function()
				return 1 - (0.3 + 0.45 * lit()) * shown()
			end,
			ZIndex = -1,
		}),
	})

	bar = create("TextButton")({
		Name = "Scrollbar",
		Size = function()
			return rect(0, length(), 0, Tune.GRAB)
		end,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Selectable = false,
		Visible = function()
			return shown() > 0.01
		end,
		InputBegan = grab,
		MouseEnter = function()
			if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then return end
			isHovered(true)
			SoundsCore.PlayHover()
		end,
		MouseLeave = function()
			isHovered(false)
		end,
		groove,
		thumb,
		props,
	}) :: TextButton

	return bar
end

export type TWindowSpec = {
	-- The window's name.
	Name: string,
	-- The panel's width, and the window's top in it (under the header), in design px.
	Width: number,
	Top: number,
	-- The window's height, the panel's less Top and Room.BOTTOM: a source where the panel follows the top bar.
	Height: () -> number,
	-- The canvas's height: its last row's bottom and Room.UNDER. A source for content that moves.
	Canvas: number | () -> number,
	Accent: Color3?,
	-- The screen's fade (Build's Shown): the bar draws out once it is near full.
	Shown: (() -> number)?,
	-- Build's Room: content laid out with Spread or Widen takes the bar's room back while nothing overflows.
	Room: ((number) -> ())?,
	ZIndex: number?,
}

-- A grid's scroll: the window from `spec.Top` to Room.BOTTOM over the panel's bottom, reaching Room.GLOW past its
-- sides, and the bar in the margin right of it. `content` is laid out in the panel's x (its right edge
-- Room.CONTENT_FROM_RIGHT in from the panel's) and the canvas's y. Returns the holder, the size of the panel, and the
-- window.
function Scrollbar.Window(spec: TWindowSpec, content: { any }): (Frame, ScrollingFrame)
	local Room = Scrollbar.Room
	local given = spec.Canvas
	local canvas = if type(given) == "function"
		then given
		else function(): number
			return given :: number
		end
	local zIndex = spec.ZIndex or 2

	local window = create("ScrollingFrame")({
		Name = spec.Name,
		Position = UDim2.fromOffset(-Room.GLOW, spec.Top),
		Size = function()
			return UDim2.fromOffset(spec.Width + 2 * Room.GLOW, spec.Height())
		end,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = function()
			return UDim2.fromOffset(0, math.ceil(canvas()))
		end,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Scrollbar.EngineBarHidden,
		ZIndex = zIndex,
		create("Frame")({
			Name = "Content",
			Position = UDim2.fromOffset(Room.GLOW, 0),
			Size = UDim2.new(1, -2 * Room.GLOW, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = zIndex,
			content,
		}),
	}) :: ScrollingFrame

	local holder = create("Frame")({
		Name = `{spec.Name}Window`,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		window,
		Scrollbar.Build(window, {
			Length = function(): number
				return spec.Height() - 2 * Room.BAR_MARGIN
			end,
			Accent = spec.Accent,
			Shown = spec.Shown,
			Room = spec.Room,
		}, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(spec.Width - Room.BAR_FROM_RIGHT, spec.Top + Room.BAR_MARGIN),
			ZIndex = zIndex + 1,
		}),
	})

	return holder, window
end

-- Whether a piece of a window's canvas, from `top` to `bottom` (design px), is in view as its screen's pieces start
-- coming in (`from`, read so the answer is worked out again each time, and only then): one out of view stands as it
-- will end and reads no clock while the rest come in (the achievements' 43 cards scaled together every frame lagged
-- their open, 2026-12-17). `window` is nil until built: `opensAt` (design px, the canvas's top by default) is in view
-- then. `height` is the window's, in design px.
function Scrollbar.Seen(
	window: () -> ScrollingFrame?,
	height: () -> number,
	from: () -> any,
	opensAt: number?
): (top: number, bottom: number) -> boolean
	-- A Vector2, so the pieces hear of it only when it changed.
	local span = derive(function(): Vector2
		from()
		return vide.untrack(function(): Vector2
			local frame = window()
			local viewTop = if frame then frame.CanvasPosition.Y / Scrollbar.Units(frame) else opensAt or 0
			return Vector2.new(viewTop, viewTop + height())
		end)
	end)

	return function(top: number, bottom: number): boolean
		local shown = span()
		return bottom > shown.X and top < shown.Y
	end
end

-- Glides `frame` the least way that brings its canvas from `top` to `bottom` (design px) into view, over Tune.GLIDE on
-- a decelerating curve: something that moved out of view (a gun bought gliding into OWNED) is followed. A scroll of
-- the player's own meanwhile (the position no longer the one written) lets it go.
function Scrollbar.Follow(frame: ScrollingFrame, top: number, bottom: number)
	local units = Scrollbar.Units(frame)
	if units <= 0 then return end
	local window = frame.AbsoluteWindowSize.Y / units
	local most = math.max(frame.CanvasSize.Y.Offset - window, 0)
	local from = frame.CanvasPosition.Y / units
	local to = from
	if top < from then
		to = top
	elseif bottom > from + window then
		to = bottom - window
	end
	to = math.clamp(to, 0, most)
	if math.abs(to - from) < 1 then return end

	local glide = { From = from, To = to, At = UiClock.Now(), Written = frame.CanvasPosition.Y }
	glides[frame] = glide
	UiClock.Wake(function(now: number): boolean
		if glides[frame] ~= glide or not frame.Parent then return false end
		if math.abs(frame.CanvasPosition.Y - glide.Written) > 0.5 then
			glides[frame] = nil
			return false
		end
		local t = Motion.Progress(now, glide.At, Tune.GLIDE)
		local y = Motion.Lerp(glide.From, glide.To, Motion.Decelerate(t)) * Scrollbar.Units(frame)
		frame.CanvasPosition = Vector2.new(frame.CanvasPosition.X, y)
		-- The engine clamps what it is given: compare against what it kept.
		glide.Written = frame.CanvasPosition.Y
		if t >= 1 then glides[frame] = nil end
		return t < 1
	end)
end

return Scrollbar
