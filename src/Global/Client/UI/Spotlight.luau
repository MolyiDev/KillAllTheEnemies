-- A story's spotlight on one button in its own place: the screen dimmed everywhere but the target, a ring pulsing round
-- the hole in the speaker's colour, the call beside it (the key that presses it, drawn as its own HUD piece draws it, and
-- what it does: the user's, 2026-12-21, "it may be too little on the actual square of the ability"), and squares marching
-- from the speaker's face to the key. The hole is one Frame the target's size wearing a huge UIStroke in the dim's
-- colour, so the target stays pressable through it. It irises onto the target and back out, never pops, and glides from
-- one target to the next. Drawing only: its owner says what to light. Stepped on UiClock while it is up.
-- Point is its light way, for a button explained and never asked for (the first run's lessons): no dim and no call, a
-- ring closing on the button from near it, an arrow hopping beside it and the squares to the arrow, with the fight going
-- on behind; Leave lets it go with nothing pressed.
-- The key never moves on its own: a cap dipping by itself reads as a press the player did not make. Its light breathes
-- with the ring's, and it moves for a hand (Press, Clear).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

export type TTarget = GuiObject | () -> Vector3?

-- Where Point's arrow stands by its target.
export type TSide = "Left" | "Right" | "Under"

-- What is written beside the target.
export type TCall = {
	-- What the press does: "THROW THE DECOY".
	Word: string,
	-- The key that presses it, on a keyboard and on a pad, as the target's own badge is given them (sources: a key bound
	-- again, or a pad picked up, is drawn at once). With neither the word stands alone (a button for the mouse: the ring
	-- says to click it); a touch screen says TAP.
	Key: (() -> Enum.KeyCode?)?,
	PadKey: (() -> Enum.KeyCode?)?,
	-- A press on the call itself: it reads as a button, on a touch screen above all.
	Press: (() -> ())?,
	-- Px at 1080 (on the HUD's scale) kept clear beside the target before the call: a bar the HUD draws there.
	Clear: number?,
	-- The call over its target, for one along the screen's foot with others beside it.
	IsAbove: boolean?,
	-- The call under its target, for one along the screen's top with others beside it: over it where the speaker's line
	-- leaves no room under.
	IsBelow: boolean?,
	-- Nothing to press: the word alone, on a touch screen and with a pad too, so what is only shown never reads as a button.
	IsNote: boolean?,
	-- How far right of the screen's middle a call over or under its target may reach, px at 1080: a panel stands there.
	Right: number?,
}

export type TSpotlight = {
	-- Lights `target`, ringed in `color`, `call` beside it. With words close by, the ring reaches no further out of it than
	-- `room` px at 1080. `dark` is how see-through the dark round it is (Tune.DIM_TRANSPARENCY), for one lit a moment only.
	Focus: (target: TTarget, color: Color3, call: TCall?, room: number?, dark: number?) -> (),
	-- Points at `target` in `color` with nothing else touched: the arrow on its `side`, pointing at it, clear of `clear`
	-- px at 1080 beside it (a bar the HUD draws there).
	Point: (target: TTarget, color: Color3, side: TSide, clear: number?) -> (),
	-- The squares run from the middle of this GuiObject (the speaker's face) to the target while it is on screen; nil
	-- hides them.
	SetLineFrom: (from: GuiObject?) -> (),
	-- Grows the ring and the word: the press is overdue.
	SetUrgent: (isUrgent: boolean) -> (),
	-- Its press went in, whatever comes of it: the key goes down.
	Press: () -> (),
	-- The press was taken: the call punched out and a ring thrown off the target, as it irises back out.
	Clear: () -> (),
	-- Lets go with nothing pressed (Point's end): it irises out and no more.
	Leave: () -> (),
	-- Gone: now, or once its iris is out if it is irising out (Clear).
	Destroy: () -> (),
}

local Tune = table.freeze({
	-- In the run, a cold night blue: the house lights down.
	DIM = Color3.fromRGB(8, 10, 26),
	DIM_TRANSPARENCY = 0.42,
	-- The iris's spring (Hz, damping): about a fifth of a second onto the target, a little overshoot; and back out once
	-- the button is taken, slower and with none (half open in 0.2 s, the dim gone by 0.7 s), so the light lets go of it
	-- rather than snapping off.
	IRIS_HZ = 3.6,
	IRIS_DAMPING = 0.72,
	LEAVE_HZ = 1.4,
	LEAVE_DAMPING = 1,
	URGENT_HZ = 4,
	URGENT_DAMPING = 0.6,
	-- Sizes in px at 1080: a world target's hole, the room round a target, the ring and its breath.
	WORLD_HOLE = 220,
	PAD = 10,
	RING = 4,
	-- The most the ring grows as it breathes, over the pad; a third of it at the least.
	BREATH = 6,
	RING_PULSE_HZ = 2.2,
	DOT = 8,
	DOT_GAP = 22,
	DOT_SPEED = 80,
	-- The line ends this far off the key. A square fades in over its first DOT_IN and out over its last DOT_OUT, or this
	-- share of a short line, which would never be solid: one hidden whole at the end left a hole until the next came up,
	-- and the tip blinked 4 times a second.
	DOT_CLEAR = 8,
	DOT_IN = 14,
	DOT_OUT = 66,
	DOT_OUT_MOST = 0.4,
	-- How far over the speaker's face they rise before they turn for the key.
	DOT_RISE = 34,
	WORD = 46,
	KEY = 78,
	KEY_GAP = 20,
	TAP_PAD = 22,
	WORD_GAP = 30,
	-- The call stands beside the target, on the side with the most room, never under it: under a card at the screen's
	-- edge it lay across the squares from the speaker's face. Drawn smaller where a long language outgrows that room, and
	-- under the target only where neither side has this share of its size.
	LEAST_BESIDE = 0.6,
	EDGE = 24,
	URGENT_SCALE = 1.25,
	URGENT_RING = 1.3,
	-- The call lands this much bigger, and taken it punches out this much and is gone.
	CALL_FROM = 0.45,
	TAKEN_PUNCH = 0.22,
	TAKEN_PUNCH_SECONDS = 0.09,
	TAKEN_SECONDS = 0.3,
	-- The key under a press: how far down, and how long it is coming back.
	KEY_DIP = 0.2,
	KEY_SECONDS = 0.22,
	-- The ring thrown off the target as its press is taken.
	ECHO_REACH = 150,
	ECHO_SECONDS = 0.45,
	ECHO_RING = 14,
	-- Point: the ring comes in from this far round the target; the arrow's longer side, its gap to the target at its
	-- nearest, and how far and how often it hops off.
	POINT_FROM = 70,
	ARROW = 84,
	-- Its ink outline, as a share of the picture's cell.
	ARROW_OUTLINE = 0.035,
	ARROW_GAP = 26,
	ARROW_HOP = 20,
	ARROW_HOP_HZ = 1.7,
	-- Point's squares lead the eye there and are gone, since they cross the fight: up this long, then faded over this.
	POINT_LINE = 1.3,
	POINT_LINE_FADE = 0.35,
	STROKE = 6000,
	-- A target lost for less than this keeps its hole: a FadeGroup hides its content for a frame as it moves it out of
	-- its CanvasGroup (the HUD's kept column at the end of its fade in), and one frame of goal 0 flung the iris open
	-- most of the way to the screen's edges and back.
	MISS_GRACE = 0.2,
})

local WHITE = Color3.new(1, 1, 1)
local TAP = Translate.Mark("TAP")
-- Where the call waits while it is not up: its first frame can be drawn before what is written to it that frame (a phone
-- showed it whole at the screen's corner).
local OFF_SCREEN = UDim2.fromScale(2, 2)
local create = vide.create

type TSpring = { X: number, V: number, Goal: number, Hz: number, Damping: number }

local function spring(hz: number, damping: number): TSpring
	return { X = 0, V = 0, Goal = 0, Hz = hz, Damping = damping }
end

local function stepSpring(s: TSpring, dt: number)
	local w = s.Hz * 2 * math.pi
	-- Semi-implicit Euler in small steps: a 24 Hz UI clock would overshoot a stiff spring in one.
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	for _ = 1, steps do
		s.V += (w * w * (s.Goal - s.X) - 2 * s.Damping * w * s.V) * h
		s.X += s.V * h
	end
end

local function settled(s: TSpring): boolean
	return math.abs(s.X - s.Goal) < 1e-3 and math.abs(s.V) < 1e-3
end

-- `origin` is the gui's own top left in AbsolutePosition space: every GuiObject's AbsolutePosition shares that space
-- whatever its gui's insets, so taking it off is exact.
local function rectOf(target: TTarget, unit: number, origin: Vector2): (Vector2?, Vector2?)
	if typeof(target) == "Instance" then
		if not target.Parent then return nil, nil end
		local node: Instance? = target
		while node and node:IsA("GuiObject") do
			if not node.Visible then return nil, nil end
			node = node.Parent
		end
		return target.AbsolutePosition - origin, target.AbsoluteSize
	end
	local point = (target :: () -> Vector3?)()
	if not point then return nil, nil end
	local screen, isOnScreen = Workspace.CurrentCamera:WorldToViewportPoint(point)
	if not isOnScreen then return nil, nil end
	local side = Tune.WORLD_HOLE * unit
	return Vector2.new(screen.X - side / 2, screen.Y - side / 2), Vector2.new(side, side)
end

-- How far a line from the middle of a box (half its size) runs along `direction` (a unit) before it leaves the box.
local function edgeDistance(half: Vector2, direction: Vector2): number
	local alongX = if math.abs(direction.X) > 1e-6 then half.X / math.abs(direction.X) else math.huge
	local alongY = if math.abs(direction.Y) > 1e-6 then half.Y / math.abs(direction.Y) else math.huge
	return math.min(alongX, alongY)
end

-- Where the call stands by a target of `size` at `at`, its size at a scale of 1 `natural` and its scale `wanted` at the
-- most: the point of it that is held (its AnchorPoint), where, and its scale.
local function placeCall(
	call: TCall,
	at: Vector2,
	size: Vector2,
	natural: Vector2,
	wanted: number,
	viewport: Vector2,
	unit: number
): (Vector2, Vector2, number)
	local gap, edge = Tune.WORD_GAP * unit, Tune.EDGE * unit
	local clear = (call.Clear or 0) * Theme.HudScale(viewport.Y)
	local leftRoom = at.X - gap - clear - edge
	local rightRoom = viewport.X - (at.X + size.X) - gap - clear - edge
	local room = math.max(leftRoom, rightRoom)
	local width = math.max(natural.X, 1)
	if not call.IsAbove and not call.IsBelow and room >= width * unit * Tune.LEAST_BESIDE then
		-- Held by the end at the target, so it grows away from it.
		local isLeft = leftRoom >= rightRoom
		local x = if isLeft then at.X - gap - clear else at.X + size.X + gap + clear
		return Vector2.new(if isLeft then 1 else 0, 0.5),
			Vector2.new(x, at.Y + size.Y / 2),
			math.min(wanted, room / width)
	end

	-- Under it, or over one with no room under, held inside the screen.
	local fit = math.min(wanted, (viewport.X - edge * 2) / width)
	local tall = natural.Y * fit
	local isAbove = call.IsAbove or at.Y + size.Y + gap + tall + edge > viewport.Y
	local half = width * fit / 2 + edge
	local x = math.clamp(at.X + size.X / 2, half, math.max(half, viewport.X - half))
	if call.Right then x = math.min(x, viewport.X / 2 + call.Right * unit - width * fit / 2) end
	local y = if isAbove then at.Y - gap - tall / 2 else at.Y + size.Y + gap + tall / 2
	return Vector2.new(0.5, 0.5), Vector2.new(x, y), fit
end

-- The call drawn: the target's own key badge (Components.KeyBadge, the pad's glyph on a pad) grown, or TAP on the
-- same cap on a touch screen, lit in `tint` as far as `glow`, then the word lettered. `dip` (0 to 1) is the key pressed.
-- Returns it and its size at a scale of 1, worked out and never left to AutomaticSize: Press is as wide as the whole
-- row, and such a child widens a self-sizing frame under a scale (UI.md, "A story's spotlight").
local function callRow(
	call: () -> TCall?,
	tint: () -> Color3,
	alpha: () -> number,
	dip: () -> number,
	glow: () -> number
): (Frame, () -> Vector2)
	local function keyOf(name: "Key" | "PadKey"): Enum.KeyCode?
		local current = call()
		local key = if current then current[name] else nil
		return if key then key() else nil
	end
	local function key(): Enum.KeyCode?
		return keyOf("Key")
	end
	local function padKey(): Enum.KeyCode?
		return keyOf("PadKey")
	end
	local isRound = function(): boolean
		return Pad.IsActive() and not Pad.IsTouch()
	end
	local tapSize = math.round(Tune.KEY * 0.5)
	local width = vide.derive(function(): number
		if not Pad.IsTouch() then return Tune.KEY end
		return math.max(Tune.KEY, TextFit.Width(Translate.T(TAP), tapSize) + Tune.TAP_PAD * 2)
	end)

	local isKeyUp = vide.derive(function(): boolean
		local current = call()
		if not current or current.IsNote then return false end
		return Pad.IsTouch() or (if Pad.IsActive() then padKey() else key()) ~= nil
	end)
	local function word(): string
		local current = call()
		return if current then current.Word else ""
	end
	local size = vide.derive(function(): Vector2
		local wide, tall = TextFit.Width(Translate.T(word()), Tune.WORD), Tune.WORD + Lettered.DeepOf(Tune.WORD)
		if not isKeyUp() then return Vector2.new(wide, tall) end
		return Vector2.new(width() + Tune.KEY_GAP + wide, math.max(Tune.KEY, tall))
	end)

	local row = create("Frame")({
		Name = "Row",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("Frame")({
			Name = "Line",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Tune.KEY_GAP),
			}),
			create("Frame")({
				Name = "Key",
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = function()
					return UDim2.fromOffset(width(), Tune.KEY)
				end,
				Visible = isKeyUp,
				create("Frame")({
					Name = "Cap",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					create("UIScale")({
						Scale = function()
							return 1 - Tune.KEY_DIP * dip()
						end,
					}),
					-- Its light, on an ink face of the cap's own shape: the cap's, or a pad button's disc.
					create("Frame")({
						Name = "Under",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = function()
							return if isRound() then UDim2.fromScale(0.9, 0.9) else UDim2.fromScale(1, 1)
						end,
						BackgroundColor3 = Theme.Palette.Ink,
						BorderSizePixel = 0,
						create("UICorner")({
							CornerRadius = function()
								return if isRound() then UDim.new(0.5, 0) else UDim.new(0, 6)
							end,
						}),
						create("UIShadow")({
							BlurRadius = UDim.new(0, 26),
							Offset = UDim2.new(),
							Spread = UDim2.fromOffset(4, 4),
							Color = tint,
							Transparency = function()
								return 0.55 - 0.4 * glow()
							end,
							ZIndex = -1,
						}),
					}),
					Components.KeyBadge(key, Tune.KEY, { ZIndex = 2 }, padKey),
					-- The cap's edge lit with it: the badge's own is a hair at this size.
					create("Frame")({
						Name = "Lit",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ZIndex = 4,
						Visible = function()
							return not isRound()
						end,
						create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
						create("UIStroke")({
							Color = tint,
							Thickness = 3,
							BorderStrokePosition = Enum.BorderStrokePosition.Inner,
							Transparency = function()
								return 0.35 - 0.35 * glow()
							end,
						}),
					}),
					Components.Plaque({
						Name = "Tap",
						Size = UDim2.fromScale(1, 1),
						ZIndex = 2,
						Visible = Pad.IsTouch,
						create("TextLabel")({
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							FontFace = Theme.Font.Display,
							-- Measured translated (width), so drawn translated here, never by the engine.
							AutoLocalize = false,
							TextSize = tapSize,
							TextColor3 = WHITE,
							Text = function()
								return Translate.T(TAP)
							end,
							ZIndex = 2,
						}),
					}),
				}),
			}),
			Lettered.Words({
				LayoutOrder = 2,
				Text = word,
				Size = Tune.WORD,
				Color = tint,
				TextTransparency = alpha,
				ZIndex = 3,
			}),
		}),
		create("TextButton")({
			Name = "Press",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			-- Never the pad's: a selection on it would hold the body and take the button from the ability.
			Selectable = false,
			ZIndex = 5,
			Visible = function()
				local current = call()
				return current ~= nil and current.Press ~= nil
			end,
			Activated = function()
				local current = vide.untrack(call)
				if current and current.Press then current.Press() end
			end,
		}),
	})
	return row, size
end

local Spotlight = {}

-- A spotlight in a ScreenGui of its own at `order` (over the HUD and a scene's letterbox, under the lines spoken).
function Spotlight.New(order: number): TSpotlight
	local screen = Instance.new("ScreenGui")
	screen.Name = "Spotlight"
	screen.DisplayOrder = order
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false

	local origin = Instance.new("Frame")
	origin.Name = "Origin"
	origin.BackgroundTransparency = 1
	origin.Size = UDim2.fromOffset(0, 0)
	origin.Parent = screen

	local hole = Instance.new("Frame")
	hole.Name = "Hole"
	hole.BackgroundTransparency = 1
	hole.Parent = screen
	local dim = Instance.new("UIStroke")
	dim.Color = Tune.DIM
	dim.Thickness = Tune.STROKE
	dim.Transparency = 1
	dim.LineJoinMode = Enum.LineJoinMode.Miter
	dim.Parent = hole

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.ZIndex = 2
	ring.Parent = screen
	local ringStroke = Instance.new("UIStroke")
	ringStroke.LineJoinMode = Enum.LineJoinMode.Miter
	ringStroke.Parent = ring

	-- Point's ring wears an ink edge, as its arrow does.
	local ringInk = Instance.new("Frame")
	ringInk.Name = "RingInk"
	ringInk.BackgroundTransparency = 1
	ringInk.Visible = false
	ringInk.Parent = screen
	local ringInkStroke = Instance.new("UIStroke")
	ringInkStroke.Color = Theme.Palette.Ink
	ringInkStroke.LineJoinMode = Enum.LineJoinMode.Miter
	ringInkStroke.Parent = ringInk

	local echo = Instance.new("Frame")
	echo.Name = "Echo"
	echo.BackgroundTransparency = 1
	echo.ZIndex = 2
	echo.Visible = false
	echo.Parent = screen
	local echoStroke = Instance.new("UIStroke")
	echoStroke.LineJoinMode = Enum.LineJoinMode.Miter
	echoStroke.Parent = echo

	-- The call: the key and the word in a row, sized by the screen and the urgency through its scale.
	local callScale = Instance.new("UIScale")
	local callAt = Instance.new("Frame")
	callAt.Name = "Call"
	callAt.BackgroundTransparency = 1
	callAt.ZIndex = 3
	callAt.Visible = false
	callAt.Position = OFF_SCREEN
	callScale.Parent = callAt
	callAt.Parent = screen
	local capAt: GuiObject
	local drawnAlpha = 1
	local drawnGlow = 0
	local unmountCall, shown, callColor, callAlpha, keyDip, keyGlow, callSize = vide.root(function()
		local call = vide.source(nil :: TCall?)
		local tint = vide.source(WHITE)
		local alpha = vide.source(drawnAlpha)
		local dip = vide.source(0)
		local glow = vide.source(drawnGlow)
		local row, size = callRow(call, tint, alpha, dip, glow)
		row.Parent = callAt
		vide.effect(function()
			local natural = size()
			callAt.Size = UDim2.fromOffset(natural.X, natural.Y)
		end)
		capAt = (row:FindFirstChild("Line") :: Instance):FindFirstChild("Key") :: GuiObject
		return call, tint, alpha, dip, glow, size
	end)

	-- Point's arrow: the icons' own, its left the right one mirrored so its light stays above. Ink copies round it are its
	-- outline: with nothing dimmed it stands on a bright sky as often as on a dark cave, and bare it was lost on the sky.
	local arrow = Instance.new("Frame")
	arrow.Name = "Arrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.BackgroundTransparency = 1
	arrow.ZIndex = 3
	arrow.Visible = false
	local arrowPictures: { ImageLabel } = {}
	for index = 0, 8 do
		local turn = index * math.pi / 4
		local off = if index < 8 then Vector2.new(math.cos(turn), math.sin(turn)) * Tune.ARROW_OUTLINE else Vector2.zero
		local picture = Components.Picture(EIcons.Arrow, {
			Position = UDim2.fromScale(off.X, off.Y),
			Size = UDim2.fromScale(1, 1),
			ImageColor3 = Theme.Palette.Ink,
			ZIndex = if index < 8 then 1 else 2,
		})
		picture.Parent = arrow
		table.insert(arrowPictures, picture)
	end
	local arrowFace = arrowPictures[#arrowPictures]
	arrow.Parent = screen

	-- The squares, how many are out, and the size and colour they all wear.
	local color = WHITE
	local dots: { Frame } = {}
	local dotFades: { number } = {}
	local dotsOut, dotSide, dotColor = 0, 0, WHITE
	-- The ink round each square: Point's, over whatever the fight is. A stroke, since a Frame's border does not fade with it.
	local dotInks: { UIStroke } = {}
	local isDotInked = false
	local function dotAt(index: number): Frame
		local existing = dots[index]
		if existing then return existing end
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BorderSizePixel = 0
		dot.ZIndex = 2
		dot.Visible = false
		dot.Size = UDim2.fromOffset(dotSide, dotSide)
		dot.BackgroundColor3 = dotColor
		local ink = Instance.new("UIStroke")
		ink.Color = Theme.Palette.Ink
		ink.LineJoinMode = Enum.LineJoinMode.Miter
		ink.Enabled = isDotInked
		ink.Parent = dot
		dot.Parent = screen
		dots[index] = dot
		dotInks[index] = ink
		dotFades[index] = 0
		return dot
	end
	local function inkDots(isInked: boolean)
		isDotInked = isInked
		for _, ink in dotInks do
			ink.Enabled = isInked
		end
	end
	local function showDots(count: number)
		for index = math.min(count, dotsOut) + 1, math.max(count, dotsOut) do
			dots[index].Visible = index <= count
		end
		dotsOut = count
	end
	local function dressDots(side: number, newColor: Color3)
		if side == dotSide and newColor == dotColor then return end
		dotSide, dotColor = side, newColor
		for _, dot in dots do
			dot.Size = UDim2.fromOffset(side, side)
			dot.BackgroundColor3 = newColor
		end
	end

	-- From `face` (the speaker's) to a box of half size `half` round `to`, marching. Out of the face's top and up clear of
	-- its line first (`isUnder`: its chin and down): its name and words run on beside it, and squares straight off its side
	-- struck through them. Returns how many are out.
	local function marchDots(
		face: GuiObject,
		to: Vector2,
		half: Vector2,
		isUnder: boolean,
		unit: number,
		at: number,
		strength: number
	): number
		local start = face.AbsolutePosition - origin.AbsolutePosition
		start += Vector2.new(face.AbsoluteSize.X / 2, if isUnder then face.AbsoluteSize.Y else 0)
		local rise = Tune.DOT_RISE * unit * (if isUnder then 0.5 else 1)
		local out = if isUnder then 1 else -1
		local bend = start + Vector2.new(0, rise * out)
		local delta = to - bend
		if delta.Magnitude <= 1 then return 0 end
		dressDots(math.max(2, math.round(Tune.DOT * unit)), color)
		local gap = Tune.DOT_GAP * unit
		local direction = delta.Unit
		local reach = rise + delta.Magnitude - edgeDistance(half, direction) - Tune.DOT_CLEAR * unit
		local fadeIn = Tune.DOT_IN * unit
		local fadeOut = math.min(Tune.DOT_OUT * unit, reach * Tune.DOT_OUT_MOST)
		local distance = (at * Tune.DOT_SPEED * unit) % gap
		local count = 0
		while distance < reach do
			local point = if distance < rise
				then start + Vector2.new(0, distance * out)
				else bend + direction * (distance - rise)
			-- In twentieths, so the squares along the middle write nothing.
			local solid = math.min(distance / fadeIn, (reach - distance) / fadeOut, 1)
			local fade = math.round((1 - solid * strength) * 20) / 20
			distance += gap
			count += 1
			local dot = dotAt(count)
			dot.Position = UDim2.fromOffset(math.round(point.X), math.round(point.Y))
			if dotFades[count] ~= fade then
				dotFades[count] = fade
				dot.BackgroundTransparency = fade
				dotInks[count].Transparency = fade
			end
		end

		return count
	end

	local target: TTarget? = nil
	-- Pointing (Point), and where the arrow stands; nil under a story's light.
	local side: TSide? = nil
	local pointedAt, pointClear = 0, 0
	local lineFrom: GuiObject? = nil
	local iris = spring(Tune.IRIS_HZ, Tune.IRIS_DAMPING)
	-- How far out of the target the ring may reach, its breath and all, px at 1080 (Focus).
	local ringRoom = math.huge
	local dimmest = Tune.DIM_TRANSPARENCY
	local urgent = spring(Tune.URGENT_HZ, Tune.URGENT_DAMPING)
	local isLeaving = false
	local isStepping = false
	local lastPosition, lastSize = Vector2.zero, Vector2.zero
	local drawnPosition, drawnSize = Vector2.zero, Vector2.zero
	-- Moved on while lit: the iris closes from the old hole instead of the open screen, so it glides.
	local isGliding = false
	local glidePosition, glideSize = Vector2.zero, Vector2.zero
	local clock = 0
	-- The target the last rect was taken from, and since when (clock) it has not been found.
	local measured: TTarget? = nil
	local missedAt: number? = nil
	local lastAt: number? = nil
	local isDead = false
	-- Destroyed while irising out: it goes once the iris is out.
	local isDestroyWanted = false
	-- The last press on it and the one taken (clock).
	local pressedAt, takenAt = -math.huge, -math.huge

	local function step(at: number): boolean
		if isDead then return false end
		local dt = if lastAt then math.clamp(at - lastAt, 0, 0.1) else 0
		lastAt = at
		clock += dt
		stepSpring(iris, dt)
		stepSpring(urgent, dt)
		local viewport = screen.AbsoluteSize
		local unit = viewport.Y / 1080
		local scale = 1 + urgent.X * (Tune.URGENT_RING - 1)
		local originAt = origin.AbsolutePosition

		local current = target
		if current then
			local position, size = rectOf(current, unit, originAt)
			if position and size then
				lastPosition, lastSize = position, size
				measured, missedAt = current, nil
				if not isLeaving then iris.Goal = 1 end
			elseif not isLeaving then
				-- Off the screen for now (a hidden piece): opened until it is back, past a moment's blink.
				missedAt = missedAt or clock
				if measured ~= current or clock - (missedAt :: number) >= Tune.MISS_GRACE then iris.Goal = 0 end
			end
		end

		local thickness = math.max(2, math.round(Tune.RING * unit * scale))
		local most = math.max(ringRoom * unit - thickness, 0)
		local pad = math.min(Tune.PAD * unit * scale, math.max(most - Tune.BREATH * unit * scale, 0))
		local tightPosition = lastPosition - Vector2.new(pad, pad)
		local tightSize = lastSize + Vector2.new(pad, pad) * 2
		local share = math.clamp(iris.X, 0, 1.1)
		local openPosition = if isGliding then glidePosition else -viewport * 0.1
		local openSize = if isGliding then glideSize else viewport * 1.2
		if side and not isGliding then
			local from = Vector2.one * Tune.POINT_FROM * unit
			openPosition, openSize = tightPosition - from, tightSize + from * 2
		end
		local position = openPosition:Lerp(tightPosition, share)
		local size = openSize:Lerp(tightSize, share)
		drawnPosition, drawnSize = position, size

		-- The ring breathes and the hole with it: both draw out from one box, so the dim's edge stays under the ring.
		local pulse = 0.5 + 0.5 * math.sin(clock * Tune.RING_PULSE_HZ * math.pi * 2)
		local grow = math.min(Tune.BREATH * (1 + 2 * pulse) / 3 * unit * scale, most)
		local boxPosition = UDim2.fromOffset(math.round(position.X - grow), math.round(position.Y - grow))
		local boxSize = UDim2.fromOffset(math.round(size.X + grow * 2), math.round(size.Y + grow * 2))
		hole.Position, hole.Size = boxPosition, boxSize
		if side then
			-- Whole inside the screen, for a button along its edge.
			local inset = math.ceil(Tune.RING * unit)
			local least = Vector2.new(inset, inset)
			local from = Vector2.new(boxPosition.X.Offset, boxPosition.Y.Offset)
			local to = (from + Vector2.new(boxSize.X.Offset, boxSize.Y.Offset)):Min(viewport - least)
			from = from:Max(least)
			boxPosition, boxSize = UDim2.fromOffset(from.X, from.Y), UDim2.fromOffset(to.X - from.X, to.Y - from.Y)
		end
		ring.Position, ring.Size = boxPosition, boxSize
		local dimShare = if isGliding then 1 else math.clamp(share, 0, 1)
		dim.Transparency = if side then 1 else 1 - (1 - dimmest) * dimShare
		ringStroke.Color = color:Lerp(WHITE, pulse * 0.5)
		ringStroke.Thickness = thickness
		ringStroke.Transparency = 1 - math.clamp(share, 0, 1)
		if side then
			local ink = math.max(1, math.round(Tune.RING * unit * 0.6))
			ringInk.Position = boxPosition - UDim2.fromOffset(-ink, -ink)
			ringInk.Size = boxSize - UDim2.fromOffset(ink * 2, ink * 2)
			ringInkStroke.Thickness = ringStroke.Thickness + ink * 2
			ringInkStroke.Transparency = ringStroke.Transparency
		end

		-- The call lands with the iris; taken, it punches out and shrinks away while the iris opens.
		local taken = clock - takenAt
		local grown = 1 + Tune.CALL_FROM * (1 - share)
		if isLeaving then
			local punch = math.min(taken / Tune.TAKEN_PUNCH_SECONDS, 1)
			local gone =
				math.clamp((taken - Tune.TAKEN_PUNCH_SECONDS) / (Tune.TAKEN_SECONDS - Tune.TAKEN_PUNCH_SECONDS), 0, 1)
			grown = (1 + Tune.TAKEN_PUNCH * punch) * (1 - gone * gone)
		end
		local call = shown()
		local isCallUp = call ~= nil and share > 0.12 and grown > 0.02
		if callAt.Visible ~= isCallUp then
			callAt.Visible = isCallUp
			if not isCallUp then callAt.Position = OFF_SCREEN end
		end
		if call and isCallUp then
			-- Its size at a scale of 1, so what it is scaled by never feeds back into where it stands.
			local natural = callSize()
			local wanted = unit * (1 + urgent.X * (Tune.URGENT_SCALE - 1))
			local anchor, spot, fit = placeCall(call, tightPosition, tightSize, natural, wanted, viewport, unit)
			-- Clear of the speaker's line, which runs on from its face: over it where the two would meet.
			local speaker = lineFrom
			if speaker and speaker.Parent and speaker.AbsoluteSize.Y > 0 then
				local edge = Tune.EDGE * unit
				local half = natural.Y * fit * (1 - anchor.Y)
				local top = speaker.AbsolutePosition.Y - originAt.Y - edge
				local foot = top + speaker.AbsoluteSize.Y + edge * 2
				if spot.Y + half > top and spot.Y - half < foot then
					spot = Vector2.new(spot.X, top - half)
					-- Raised onto its own target.
					if call.IsBelow and spot.Y - half < tightPosition.Y + tightSize.Y then
						spot = Vector2.new(spot.X, tightPosition.Y - Tune.WORD_GAP * unit - half)
					end
				end
			end
			-- In steps, so a swell writes its labels a few times, not every step.
			local drawn = math.max(math.round(fit * grown * 100) / 100, 0.01)
			if callScale.Scale ~= drawn then callScale.Scale = drawn end
			if callAt.AnchorPoint ~= anchor then callAt.AnchorPoint = anchor end
			callAt.Position = UDim2.fromOffset(math.round(spot.X), math.round(spot.Y))
			keyDip(math.round(math.clamp(1 - (clock - pressedAt) / Tune.KEY_SECONDS, 0, 1) * 20) / 20)
			local lit = math.round((if isLeaving then 1 else pulse) * 10) / 10
			if lit ~= drawnGlow then
				drawnGlow = lit
				keyGlow(lit)
			end
		end
		-- In tenths: the fade writes its labels ten times, not every step.
		local alpha = math.round((1 - math.clamp(share, 0, 1)) * 10) / 10
		if alpha ~= drawnAlpha then
			drawnAlpha = alpha
			callAlpha(alpha)
		end

		-- The ring thrown off the target as its press is taken.
		local thrown = taken / Tune.ECHO_SECONDS
		local isThrown = thrown >= 0 and thrown < 1
		if echo.Visible ~= isThrown then echo.Visible = isThrown end
		if isThrown then
			local reach = Tune.ECHO_REACH * unit * (1 - (1 - thrown) ^ 3)
			echo.Position = UDim2.fromOffset(math.round(tightPosition.X - reach), math.round(tightPosition.Y - reach))
			echo.Size = UDim2.fromOffset(math.round(tightSize.X + reach * 2), math.round(tightSize.Y + reach * 2))
			echoStroke.Color = WHITE:Lerp(color, math.min(thrown * 2, 1))
			echoStroke.Thickness = math.max(1, math.round(Tune.ECHO_RING * unit * (1 - thrown)))
			echoStroke.Transparency = thrown ^ 1.5
		end

		-- The arrow, hopping at the target; it grows in with the ring and shrinks out with it.
		if side then
			local hop = Tune.ARROW_GAP + Tune.ARROW_HOP * math.abs(math.sin(clock * Tune.ARROW_HOP_HZ * math.pi))
			local out = (Tune.ARROW / 2 + hop + pointClear) * unit
			local middle = tightPosition + tightSize / 2
			local spot = if side == "Under"
				then Vector2.new(middle.X, tightPosition.Y + tightSize.Y + out)
				elseif side == "Left" then Vector2.new(tightPosition.X - out, middle.Y)
				else Vector2.new(tightPosition.X + tightSize.X + out, middle.Y)
			local long = Components.PictureBox(Tune.ARROW * unit * share).X.Offset
			arrow.Position = UDim2.fromOffset(math.round(spot.X), math.round(spot.Y))
			arrow.Size = UDim2.fromOffset(long, long)
			arrowFace.ImageColor3 = color:Lerp(WHITE, 0.2 * pulse)
			arrow.Visible = long > 2
		end

		-- To the key (the target with none), once the iris is nearly closed.
		local count = 0
		local face = lineFrom
		if face and face.Parent and face.AbsoluteSize.X > 0 and share > 0.6 then
			local to, half = position + size / 2, size / 2
			if side then
				half = arrow.AbsoluteSize / 2
				to = arrow.AbsolutePosition - originAt + half
			end
			-- To the target itself where it stands between the two: on to the key, the squares ran across it.
			local isBetween = call ~= nil
				and call.IsAbove == true
				and face.AbsolutePosition.Y - originAt.Y > tightPosition.Y + tightSize.Y
			if callAt.Visible and not isBetween then
				local cap = if capAt.Visible then capAt else callAt
				half = cap.AbsoluteSize / 2
				to = cap.AbsolutePosition - originAt + half
			end
			-- A call over a button at the screen's foot is under the face, unless the face stands down there too. By where the
			-- line ends, never by the ring: still settling, it crossed the face's top and threw the line behind the words.
			local faceFoot = face.AbsolutePosition.Y - originAt.Y + face.AbsoluteSize.Y
			local isUnder = call ~= nil and call.IsAbove == true and to.Y > faceFoot
			local strength = if side
				then math.clamp(1 - (clock - pointedAt - Tune.POINT_LINE) / Tune.POINT_LINE_FADE, 0, 1)
				else 1
			if strength > 0 then count = marchDots(face, to, half, isUnder, unit, clock, strength) end
		end
		showDots(count)

		if isLeaving and iris.X <= 0.02 and settled(iris) then
			isLeaving = false
			target = nil
			screen.Enabled = false
			isStepping = false
			lastAt = nil
			if isDestroyWanted then
				isDead = true
				unmountCall()
				screen:Destroy()
			end
			return false
		end

		return true
	end

	local function wake()
		screen.Enabled = true
		if isStepping then return end
		isStepping = true
		UiClock.Wake(step)
	end

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function focus(next: TTarget, nextColor: Color3, nextCall: TCall?)
		local wasShown = target ~= nil and not isLeaving
		if wasShown and next ~= target and iris.X > 0.5 then
			isGliding = true
			glidePosition, glideSize = drawnPosition, drawnSize
			iris.X, iris.V = 0, 0
		elseif not wasShown then
			isGliding = false
			iris.X, iris.V = 0, 0
			urgent.X, urgent.V, urgent.Goal = 0, 0, 0
			takenAt = -math.huge
			-- Pointing, whoever speaks is heard and no more.
			if not side then uiSounds.Play("Open") end
		end
		target = next
		color = nextColor
		shown(nextCall)
		callColor(nextColor)
		isLeaving = false
		iris.Hz, iris.Damping = Tune.IRIS_HZ, Tune.IRIS_DAMPING
		iris.Goal = 1
		wake()
	end

	return {
		Focus = function(next: TTarget, nextColor: Color3, nextCall: TCall?, room: number?, dark: number?)
			side = nil
			ringRoom = room or math.huge
			dimmest = dark or Tune.DIM_TRANSPARENCY
			hole.Visible, arrow.Visible, ringInk.Visible = true, false, false
			inkDots(false)
			focus(next, nextColor, nextCall)
		end,
		Point = function(next: TTarget, nextColor: Color3, nextSide: TSide, clear: number?)
			side = nextSide
			pointedAt, pointClear = clock, clear or 0
			ringRoom = math.huge
			hole.Visible, ringInk.Visible = false, true
			inkDots(true)
			-- One picture for every side, turned: the icons' ArrowUp is another shape, and read as another arrow.
			arrow.Rotation = if nextSide == "Under" then -90 else 0
			local picture = Icons.Pictures[EIcons.Arrow]
			local cell = Icons.PICTURE_CELL_SIZE
			local isMirrored = nextSide == "Right"
			for _, label in arrowPictures do
				label.Image = picture.Image
				label.ImageRectOffset = picture.Offset + (if isMirrored then Vector2.new(cell.X, 0) else Vector2.zero)
				label.ImageRectSize = if isMirrored then Vector2.new(-cell.X, cell.Y) else cell
			end
			focus(next, nextColor, nil)
		end,
		SetLineFrom = function(from: GuiObject?)
			lineFrom = from
		end,
		SetUrgent = function(isUrgent: boolean)
			urgent.Goal = if isUrgent then 1 else 0
		end,
		Press = function()
			pressedAt = clock
		end,
		Clear = function()
			if not target or isLeaving then return end
			-- The squares stay until the iris is too open for them (share 0.6), going with it.
			isGliding = false
			isLeaving = true
			pressedAt, takenAt = clock, clock
			iris.Hz, iris.Damping = Tune.LEAVE_HZ, Tune.LEAVE_DAMPING
			-- Its urgency stays through it (Focus takes it off): eased down here, a loud call shrank under its own punch.
			iris.Goal = 0
			wake()
		end,
		Leave = function()
			if not target or isLeaving then return end
			isGliding = false
			isLeaving = true
			iris.Hz, iris.Damping = Tune.IRIS_HZ, Tune.LEAVE_DAMPING
			iris.Goal = 0
			wake()
		end,
		Destroy = function()
			if isDead or isDestroyWanted then return end
			if isLeaving and isStepping then
				isDestroyWanted = true
				return
			end
			isDead = true
			target = nil
			unmountCall()
			screen:Destroy()
		end,
	}
end

return Spotlight
