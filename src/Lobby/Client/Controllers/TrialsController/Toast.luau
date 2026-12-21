--!nonstrict
-- A free trial the player may start, told on a toast in the surprise gift's place on the right (UI/ToastParts: one up
-- at a time), the gift's sibling: a card in the offer's colour under FREE TRIAL, its picture and "Try <offer> for
-- free!", TRY and how long it lasts, and an X on its corner. Its pieces are dealt onto it as it lands, the length
-- stamping down last; while it waits the light crosses TRY. Nothing is decided here: the controller opens the offer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Dealt = ToastParts.Dealt

-- Px at 1080: the gift toast's card, in its place, the rest from the card's top left.
local Layout = table.freeze({
	CARD = Vector2.new(38, 530),
	SIZE = Vector2.new(392, 112),
	-- FREE TRIAL, a header stamp (UI/Stamp) on the middle of the top edge.
	TAG = Vector2.new(196, 0),
	-- The offer's picture on a plaque where the gift's head stands.
	PLAQUE = Vector2.new(14, 20),
	PLAQUE_SIZE = 72,
	PICTURE = 64,
	-- "Try <offer> for free!", shrinking to fit before the X.
	LINE = Vector2.new(98, 22),
	LINE_TEXT = 20,
	TRY = Vector2.new(98, 56),
	TRY_SIZE = Vector2.new(116, 34),
	BUTTON_TEXT = 20,
	-- How long it lasts, after TRY: the stopwatch's middle and longest side, then the words.
	WATCH = Vector2.new(248, 73),
	WATCH_SIZE = 30,
	LENGTH = Vector2.new(268, 73),
	LENGTH_TEXT = 24,
	MARGIN = 60,
})

-- When each piece is dealt onto it, after it starts coming in; the length's stopwatch grows in from nothing and its
-- words stamp down from STAMP_FROM, both punched as they land, the words lit white and cooling to gold (the shop's
-- TRY's colour); the light crosses TRY in CALL.
local Gesture = table.freeze({
	PICTURE_DELAY = 0.12,
	WORDS_DELAY = 0.18,
	TRY_DELAY = 0.28,
	LENGTH_DELAY = 0.42,
	STAMP = 0.14,
	STAMP_FROM = 1.7,
	STAMP_FADE = 0.4,
	PUNCH = 0.18,
	LENGTH_PUNCH = 0.09,
	PUNCH_SECONDS = 0.3,
	STAMP_GLOW = 0.45,
	CALL = 0.7,
})

local Toast = {}

Toast.ARRIVE_SECONDS = Gesture.LENGTH_DELAY + Gesture.STAMP + Gesture.PUNCH_SECONDS + 0.2
Toast.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
Toast.CALL_SECONDS = Gesture.CALL
-- The length lands this long after it starts coming in: the controller sounds the stamp then.
Toast.STAMP_SECONDS = Gesture.LENGTH_DELAY + Gesture.STAMP
Toast.LAPSE_SECONDS = ToastParts.Timing.LAPSE
Toast.TOP = ToastParts.TopOf(Layout.CARD.Y, Layout.TAG.Y)
Toast.PAD_KEY = ToastParts.PAD_KEY

-- His dark key badge: an ink face in a thin edge of `edge`.
local function plaque(edge: () -> Color3, props: { [any]: any }): Frame
	return create("Frame")({
		BackgroundColor3 = Palette.Ink,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		Components.Border(3, { { Name = "Edge", Px = 2, Color = edge } }),
		props,
	})
end

-- How long it lasts: the stopwatch grows in from nothing, the words stamp down, both punched.
local function length(state: Types.TToastState, elapsed: () -> number): { Instance }
	local stamp = derive(function(): number
		local t = elapsed()
		if t < Gesture.LENGTH_DELAY then return -1 end
		return Progress(t, Gesture.LENGTH_DELAY, Gesture.STAMP)
	end)
	local punch = derive(function(): number
		return Motion.Bump((elapsed() - Gesture.LENGTH_DELAY - Gesture.STAMP) / Gesture.PUNCH_SECONDS)
	end)
	local glow = derive(function(): number
		return Progress(elapsed(), Gesture.LENGTH_DELAY + Gesture.STAMP, Gesture.STAMP_GLOW)
	end)

	return {
		Lettered.Picture({
			Name = "Watch",
			Picture = EIcons.Stopwatch,
			Longest = Layout.WATCH_SIZE,
			LetterSize = Layout.LENGTH_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Gold,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.WATCH.X, Layout.WATCH.Y),
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					local t = stamp()
					if t < 0 then return 0.01 end
					return math.max(Motion.Decelerate(t) + Gesture.PUNCH * punch(), 0.01)
				end,
			}),
		}),
		-- In a holder carrying the stamp's scale: the words' own fit is a UIScale of theirs.
		create("Frame")({
			Name = "Length",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.LENGTH.X, Layout.LENGTH.Y),
			Size = UDim2.fromOffset(0, Layout.LENGTH_TEXT),
			BackgroundTransparency = 1,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					local t = stamp()
					if t < 0 then return Gesture.STAMP_FROM end
					return Gesture.STAMP_FROM - (Gesture.STAMP_FROM - 1) * t * t + Gesture.LENGTH_PUNCH * punch()
				end,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = Layout.LENGTH_TEXT,
				MaxWidth = Layout.SIZE.X - Layout.LENGTH.X - 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				-- Through F already.
				IsVerbatim = true,
				ZIndex = 6,
				Text = function()
					local look = state.Look()
					return Translate.F("{hours} HOURS", { hours = if look then look.Hours else 0 })
				end,
				Color = function()
					return Palette.White:Lerp(Palette.Gold, glow())
				end,
				TextTransparency = function()
					local t = stamp()
					return if t < 0 then 1 else 1 - math.min(t / Gesture.STAMP_FADE, 1)
				end,
			}),
		}),
	}
end

function Toast.Build(state: Types.TToastState, actions: Types.TToastActions): ScreenGui
	local motion = ToastParts.MotionOf(state, "Try")
	local elapsed = motion.Elapsed
	local call = derive(function(): number
		return Progress(state.Now(), state.CallAt(), Gesture.CALL)
	end)
	local accent = derive(function(): Color3
		local look = state.Look()
		return if look then look.Accent else Palette.Gold
	end)
	local line = derive(function(): string
		local look = state.Look()
		return Translate.F("Try {offer} for free!", { offer = if look then look.Title else "" })
	end)
	local size = Layout.SIZE
	local lineWidth = ToastParts.CloseLeft(size.X) - 8 - Layout.LINE.X
	local tagFall, tagStruck = Stamp.FromMoment(elapsed, function(): number?
		return ToastParts.TAG_DELAY
	end)
	local pictureDealt = Dealt(elapsed, Gesture.PICTURE_DELAY)
	local wordsDealt = Dealt(elapsed, Gesture.WORDS_DELAY)
	local tryDealt = Dealt(elapsed, Gesture.TRY_DELAY)

	local card = Components.Card({
		Accent = accent,
		Tint = 0.3,
		Brackets = true,
		GlowTransparency = function()
			return 0.65 - 0.25 * Motion.Bump(call())
		end,
	}, {
		Name = "Card",
		Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 3,
		Stamp.Build({
			IsHeader = true,
			Accent = Palette.Gold,
			IsInk = true,
			Text = "FREE TRIAL",
			Fall = tagFall,
			Struck = tagStruck,
			ZIndex = 7,
		}, {
			Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
		}),
		plaque(accent, {
			Name = "Plaque",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				Layout.PLAQUE.X + Layout.PLAQUE_SIZE / 2,
				Layout.PLAQUE.Y + Layout.PLAQUE_SIZE / 2
			),
			Size = UDim2.fromOffset(Layout.PLAQUE_SIZE, Layout.PLAQUE_SIZE),
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return ToastParts.Timing.FROM + (1 - ToastParts.Timing.FROM) * pictureDealt()
				end,
			}),
			Components.Picture(function(): string
				local look = state.Look()
				return if look then look.Picture else EIcons.Stopwatch
			end, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.PICTURE),
				ZIndex = 6,
			}),
		}),
		create("TextLabel")({
			Name = "Line",
			Position = function()
				local slide = math.round(ToastParts.Timing.SLIDE * (1 - wordsDealt()))
				return UDim2.fromOffset(Layout.LINE.X + slide, Layout.LINE.Y)
			end,
			Size = UDim2.fromOffset(lineWidth, Layout.LINE_TEXT),
			BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			FontFace = Font.Display,
			TextColor3 = Palette.White,
			TextSize = TextFit.Fit(line, Layout.LINE_TEXT, lineWidth),
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 6,
			-- Through F: the offer's name in a sentence.
			AutoLocalize = false,
			Text = line,
		}),
		ToastParts.Button({
			Name = "Try",
			Text = "TRY",
			Center = Layout.TRY + Layout.TRY_SIZE / 2,
			Size = Layout.TRY_SIZE,
			TextSize = Layout.BUTTON_TEXT,
			Dealt = tryDealt,
			Call = function(): number
				local t = call()
				return if t > 0 and t < 1 then t else 1
			end,
			IsUp = motion.IsUp,
			Press = actions.Try,
			HasArrow = true,
		}),
		ToastParts.TimeBar(size, elapsed),
		length(state, elapsed),
		ToastParts.Close(size.X, tryDealt, motion.IsUp, actions.Close),
		ToastParts.Flash(motion),
	})

	return ToastParts.Screen({
		Name = "TrialToast",
		State = state,
		Motion = motion,
		At = Layout.CARD,
		CardSize = size,
		Margin = Layout.MARGIN,
		Accent = accent,
		Card = card,
	})
end

return Toast
