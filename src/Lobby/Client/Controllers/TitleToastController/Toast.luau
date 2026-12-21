--!nonstrict
-- A title just won, on a toast in the surprise gift's place on the right (one of them is up at a time): a card in the
-- title's rarity under NEW TITLE, the title drawn as its look draws it, what it took, WEAR and an X, and how many more
-- came with it. It slides in from the right edge with one flash and one ring as NEW TITLE stamps onto its top edge; the
-- title stamps down onto it from big, lit white as it lands and cooling into its own colours, the rest dealt round it,
-- and the light crosses WEAR. It comes, waits and goes as every toast does (UI/ToastParts). Nothing is decided here:
-- the controller asks for the wear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local ToastParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ToastParts)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Dealt = ToastParts.Dealt

-- Px at 1080: the card from the screen's top right (its right edge as the gift's, the same place: only one is up), the
-- rest from the card's top left.
local Layout = table.freeze({
	CARD = Vector2.new(38, 520),
	SIZE = Vector2.new(392, 150),
	-- NEW TITLE, a header stamp (UI/Stamp) on the middle of the top edge: clear of the card's corner brackets and the X.
	TAG = Vector2.new(196, 0),
	-- The title's middle and size, shrunk to fit inside the X and the card's other edge.
	TITLE = Vector2.new(196, 54),
	TITLE_TEXT = 40,
	TITLE_WIDTH = 300,
	-- What it took, under it: TextScaled in its box, so a phone's Text Size never grows it past the box.
	LINE_Y = 88,
	LINE_TEXT = 20,
	-- WEAR on the bottom right, +N MORE on the bottom left, standing on the same line as WEAR's foot.
	WEAR = Vector2.new(322, 120),
	WEAR_SIZE = Vector2.new(112, 32),
	WEAR_TEXT = 20,
	MORE = Vector2.new(20, 136),
	MORE_TEXT = 20,
	-- The caps' foot stands this far over the label's: the line's room for descenders.
	MORE_DROP = 3,
	MARGIN = 70,
})

-- When each piece is dealt onto it, after it starts coming in, and the light crosses WEAR (as the title's own light
-- dies). The title stamps down from STAMP_FROM over STAMP, in by STAMP_FADE of it, then punches PUNCH and is lit white,
-- cooling over LIT.
local Gesture = table.freeze({
	LINE_DELAY = 0.5,
	WEAR_DELAY = 0.56,
	SHEEN_DELAY = 1.05,
	SHEEN = 0.7,
	TITLE_DELAY = 0.3,
	STAMP = 0.16,
	STAMP_FROM = 1.8,
	STAMP_FADE = 0.4,
	PUNCH = 0.12,
	PUNCH_SECONDS = 0.32,
	LIT = 0.7,
})

local Toast = {}

Toast.ARRIVE_SECONDS = Gesture.TITLE_DELAY + Gesture.STAMP + Gesture.LIT
Toast.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
-- The title lands this long after the toast starts coming in: the controller sounds it then.
Toast.STAMP_SECONDS = Gesture.TITLE_DELAY + Gesture.STAMP
Toast.LAPSE_SECONDS = ToastParts.Timing.LAPSE
-- The highest it reaches on the 1080 page (its ring, its tag), for what shares the right of the screen with it.
Toast.TOP = ToastParts.TopOf(Layout.CARD.Y, Layout.TAG.Y)
Toast.PAD_KEY = ToastParts.PAD_KEY

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 5,
		props,
	})
end

-- The title stamping down: drawn anew for each title shown, its clock the toast's.
local function stampedTitle(state: Types.TToastState, elapsed: () -> number): Frame
	local stamp = derive(function(): number
		local t = elapsed()
		if t < Gesture.TITLE_DELAY then return -1 end
		return Progress(t, Gesture.TITLE_DELAY, Gesture.STAMP)
	end)
	local punch = derive(function(): number
		return Motion.Bump((elapsed() - Gesture.TITLE_DELAY - Gesture.STAMP) / Gesture.PUNCH_SECONDS)
	end)
	local lit = derive(function(): number
		local t = elapsed() - Gesture.TITLE_DELAY - Gesture.STAMP
		if t < 0 then return 0 end
		local left = 1 - Progress(t, 0, Gesture.LIT)
		return left * left
	end)

	return create("Frame")({
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
		Size = UDim2.fromOffset(Layout.TITLE_WIDTH, Layout.TITLE_TEXT),
		BackgroundTransparency = 1,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				local t = stamp()
				if t < 0 then return Gesture.STAMP_FROM end
				return Gesture.STAMP_FROM - (Gesture.STAMP_FROM - 1) * t * t + Gesture.PUNCH * punch()
			end,
		}),
		derive(function()
			local entry = TitlesCore.ById[state.Title()]
			if not entry then return nil end
			return vide.untrack(function()
				local width = TitleText.Width(entry, Layout.TITLE_TEXT)
				return create("Frame")({
					Name = "Fit",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					create("UIScale")({
						Scale = function()
							return math.min(1, Layout.TITLE_WIDTH / math.max(width(), 1))
						end,
					}),
					TitleText.Build({
						Title = entry,
						TextSize = Layout.TITLE_TEXT,
						Clock = state.Now,
						Flash = lit,
						Transparency = function()
							local t = stamp()
							return if t < 0 then 1 else 1 - math.min(t / Gesture.STAMP_FADE, 1)
						end,
					}, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ZIndex = 6,
					}),
				})
			end)
		end),
	})
end

function Toast.Build(state: Types.TToastState, actions: Types.TToastActions): ScreenGui
	local motion = ToastParts.MotionOf(state, "Wear")
	local elapsed = motion.Elapsed
	local entry = derive(function(): TitlesCore.TTitle?
		return TitlesCore.ById[state.Title()]
	end)
	local rarity = derive(function()
		local current = entry()
		return Theme.Rarities[if current then current.Rarity else "Common"]
	end)
	local accent = derive(function(): Color3
		return rarity().Accent
	end)
	local size = Layout.SIZE
	local tagFall, tagStruck = Stamp.FromMoment(elapsed, function(): number?
		return ToastParts.TAG_DELAY
	end)
	local lineDealt = Dealt(elapsed, Gesture.LINE_DELAY)
	local wearDealt = Dealt(elapsed, Gesture.WEAR_DELAY)

	local card = Components.Card({
		Accent = accent,
		Tint = 0.3,
		Brackets = true,
		GlowTransparency = 0.6,
	}, {
		Name = "Card",
		Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 3,
		Stamp.Build({
			IsHeader = true,
			Accent = accent,
			IsInk = function(): boolean
				return rarity().IsInk == true
			end,
			Text = function(): string
				return `NEW {rarity().Text} TITLE`
			end,
			Fall = tagFall,
			Struck = tagStruck,
			ZIndex = 7,
		}, {
			Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
		}),
		stampedTitle(state, elapsed),
		label({
			Name = "Line",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local slide = math.round(ToastParts.Timing.SLIDE * (1 - lineDealt()))
				return UDim2.fromOffset(Layout.TITLE.X + slide, Layout.LINE_Y)
			end,
			Size = UDim2.fromOffset(size.X - 40, Layout.LINE_TEXT),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Font.DisplayBold,
			TextColor3 = Palette.Lavender,
			TextTransparency = function()
				return 1 - lineDealt()
			end,
			Text = function()
				local current = entry()
				return if current then TitlesCore.DescriptionOf(current) else ""
			end,
		}),
		label({
			Name = "More",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(Layout.MORE.X, Layout.MORE.Y + Layout.MORE_DROP),
			Size = UDim2.fromOffset(180, Layout.MORE_TEXT),
			TextSize = Layout.MORE_TEXT,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			TextColor3 = Palette.Gold,
			TextTransparency = function()
				return 1 - lineDealt()
			end,
			Visible = function()
				return state.More() > 0
			end,
			AutoLocalize = false,
			Text = function()
				return Translate.F("+{count} MORE", { count = state.More() })
			end,
		}),
		ToastParts.Button({
			Name = "Wear",
			Text = "WEAR",
			Center = Layout.WEAR,
			Size = Layout.WEAR_SIZE,
			TextSize = Layout.WEAR_TEXT,
			Dealt = wearDealt,
			-- Once, as the title's own light dies.
			Call = function(): number
				local t = Progress(elapsed(), Gesture.SHEEN_DELAY, Gesture.SHEEN)
				return if t > 0 and t < 1 then t else 1
			end,
			IsUp = motion.IsUp,
			Press = actions.Wear,
		}),
		ToastParts.TimeBar(size, elapsed),
		ToastParts.Close(size.X, wearDealt, motion.IsUp, actions.Close),
		ToastParts.Flash(motion),
	})

	return ToastParts.Screen({
		Name = "TitleToast",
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
