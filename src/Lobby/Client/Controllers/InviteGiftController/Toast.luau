--!nonstrict
-- The surprise gift's toast on the right of the lobby (the HUD's rail has the left; UI/ToastParts: one up at a time), a
-- sibling of a party's invite card: a green card under SURPRISE GIFT, the friend's head and name, INVITE and what their
-- first join pays, and an X on its corner. Its pieces are dealt onto it as it lands, the Gems stamping down last; while
-- it waits the light crosses INVITE. Nothing is decided here: the controller sends the invite.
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

-- Px at 1080: the card from the screen's top right (its right edge 38 px in, its top), the rest from the card's top
-- left. Its size and place are the reference's prompt measured on a 1080 screenshot (392 x 97, its top just under the
-- middle), on the right: the lobby's rail has the left.
local Layout = table.freeze({
	CARD = Vector2.new(38, 530),
	SIZE = Vector2.new(392, 112),
	-- SURPRISE GIFT, a header stamp (UI/Stamp) on the middle of the top edge: clear of the card's corner brackets, the
	-- X and the line under it.
	TAG = Vector2.new(196, 0),
	HEAD = Vector2.new(14, 20),
	HEAD_SIZE = 72,
	-- The gift's own picture stands in for a head when no friend is named. A friend online now wears a green dot on the
	-- head's bottom right corner, as the reference's does.
	GIFT_PICTURE = 64,
	ONLINE = 14,
	-- "Invite @name to play!", shrinking to fit before the X (TextFit, in design px: a UITextSizeConstraint's are screen
	-- px, and a phone's 0.3 drew a 16 px floor three times the box and over INVITE), a long name cut short past 18 px.
	LINE = Vector2.new(98, 22),
	LINE_TEXT = 20,
	-- INVITE, its pad button on its top right corner: sized to the slab (34 tall), so its picture (a third bigger)
	-- stays under the line above it (its bottom at 33) and clear of the gem.
	INVITE = Vector2.new(98, 56),
	INVITE_SIZE = Vector2.new(116, 34),
	BUTTON_TEXT = 20,
	-- What it pays, after INVITE: the gem's middle and longest side, then the count.
	GEM = Vector2.new(248, 73),
	GEM_SIZE = 30,
	COUNT = Vector2.new(268, 73),
	COUNT_TEXT = 24,
	MARGIN = 60,
})

-- When each piece is dealt onto it, after it starts coming in; the Gems last: the gem grows in from nothing and the
-- count stamps down from STAMP_FROM, both punched as they land, the count landing gold and cooling to white; the light
-- crosses INVITE in CALL.
local Gesture = table.freeze({
	HEAD_DELAY = 0.12,
	WORDS_DELAY = 0.18,
	INVITE_DELAY = 0.28,
	GEMS_DELAY = 0.42,
	STAMP = 0.14,
	STAMP_FROM = 1.7,
	-- The count is all in this share of the way through its stamp; the gem punches PUNCH as it lands, the count less.
	STAMP_FADE = 0.4,
	PUNCH = 0.18,
	COUNT_PUNCH = 0.09,
	PUNCH_SECONDS = 0.3,
	STAMP_GLOW = 0.45,
	CALL = 0.7,
})

local Toast = {}

-- Every gesture of its arrival is over by then, and its leaving; a call's light crosses in CALL_SECONDS.
Toast.ARRIVE_SECONDS = Gesture.GEMS_DELAY + Gesture.STAMP + Gesture.PUNCH_SECONDS + 0.2
Toast.LEAVE_SECONDS = ToastParts.LEAVE_SECONDS
Toast.CALL_SECONDS = Gesture.CALL
-- The Gems' count lands this long after it starts coming in: the controller sounds the stamp then.
Toast.STAMP_SECONDS = Gesture.GEMS_DELAY + Gesture.STAMP
Toast.LAPSE_SECONDS = ToastParts.Timing.LAPSE
-- The highest the toast reaches on the 1080 page, for what shares the right of the screen with it (the player list).
Toast.TOP = ToastParts.TopOf(Layout.CARD.Y, Layout.TAG.Y)
Toast.PAD_KEY = ToastParts.PAD_KEY

-- His dark key badge: an ink face in a thin edge of `edge`.
local function plaque(edge: Color3, props: { [any]: any }): Frame
	return create("Frame")({
		BackgroundColor3 = Palette.Ink,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		Components.Border(3, { { Name = "Edge", Px = 2, Color = edge } }),
		props,
	})
end

-- The friend's head (or the gift's picture with none named), dealt onto the card.
local function head(friend: () -> Types.TFriend?, dealt: () -> number): Frame
	return plaque(Palette.Green, {
		Name = "Head",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.HEAD.X + Layout.HEAD_SIZE / 2, Layout.HEAD.Y + Layout.HEAD_SIZE / 2),
		Size = UDim2.fromOffset(Layout.HEAD_SIZE, Layout.HEAD_SIZE),
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return ToastParts.Timing.FROM + (1 - ToastParts.Timing.FROM) * dealt()
			end,
		}),
		create("ImageLabel")({
			Name = "Headshot",
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = function()
				return friend() ~= nil
			end,
			Image = function()
				local current = friend()
				local id = if current then current.UserId else 0
				return `rbxthumb://type=AvatarHeadShot&id={id}&w=150&h=150`
			end,
		}),
		Components.Picture(EIcons.InviteGift, {
			Name = "Gift",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.GIFT_PICTURE),
			ZIndex = 6,
			Visible = function()
				return friend() == nil
			end,
		}),
		create("Frame")({
			Name = "Online",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -Layout.ONLINE / 2, 1, -Layout.ONLINE / 2),
			Size = UDim2.fromOffset(Layout.ONLINE, Layout.ONLINE),
			BackgroundColor3 = Palette.Green,
			BorderSizePixel = 0,
			ZIndex = 7,
			Visible = function()
				local current = friend()
				return current ~= nil and current.IsOnline
			end,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Color = Palette.Ink, Thickness = 2 }),
		}),
	})
end

-- What the friend's first join pays: the gem grows in from nothing, the count stamps down, both punched.
local function gems(state: Types.TToastState, elapsed: () -> number): { Instance }
	-- -1 before it starts, then 0 to 1 as it comes down; the punch as it lands.
	local stamp = derive(function(): number
		local t = elapsed()
		if t < Gesture.GEMS_DELAY then return -1 end
		return Progress(t, Gesture.GEMS_DELAY, Gesture.STAMP)
	end)
	local punch = derive(function(): number
		return Motion.Bump((elapsed() - Gesture.GEMS_DELAY - Gesture.STAMP) / Gesture.PUNCH_SECONDS)
	end)
	local glow = derive(function(): number
		return Progress(elapsed(), Gesture.GEMS_DELAY + Gesture.STAMP, Gesture.STAMP_GLOW)
	end)

	return {
		Lettered.Picture({
			Name = "Gem",
			Picture = EIcons.Gem,
			Longest = Layout.GEM_SIZE,
			LetterSize = Layout.COUNT_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Gold,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.GEM.X, Layout.GEM.Y),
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
			Name = "Count",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(Layout.COUNT.X, Layout.COUNT.Y),
			Size = UDim2.fromOffset(0, Layout.COUNT_TEXT),
			BackgroundTransparency = 1,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					local t = stamp()
					if t < 0 then return Gesture.STAMP_FROM end
					return Gesture.STAMP_FROM - (Gesture.STAMP_FROM - 1) * t * t + Gesture.COUNT_PUNCH * punch()
				end,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = Layout.COUNT_TEXT,
				MaxWidth = Layout.SIZE.X - Layout.COUNT.X - 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				IsVerbatim = true,
				ZIndex = 6,
				Text = function()
					return `+{Components.Commas(state.Gems())}`
				end,
				Color = function()
					return Palette.Gold:Lerp(Palette.White, glow())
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
	local motion = ToastParts.MotionOf(state, "Invite")
	local elapsed = motion.Elapsed
	local call = derive(function(): number
		return Progress(state.Now(), state.CallAt(), Gesture.CALL)
	end)
	local friend = state.Friend
	local line = derive(function(): string
		local current = friend()
		if not current then return Translate.T("Invite a friend to play!") end
		return Translate.F("Invite @{name} to play!", { name = current.Username })
	end)
	local size = Layout.SIZE
	local lineWidth = ToastParts.CloseLeft(size.X) - 8 - Layout.LINE.X
	local tagFall, tagStruck = Stamp.FromMoment(elapsed, function(): number?
		return ToastParts.TAG_DELAY
	end)
	local wordsDealt = Dealt(elapsed, Gesture.WORDS_DELAY)
	local inviteDealt = Dealt(elapsed, Gesture.INVITE_DELAY)

	local card = Components.Card({
		Accent = Palette.Green,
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
			Accent = Palette.Green,
			IsInk = true,
			Text = "SURPRISE GIFT",
			Fall = tagFall,
			Struck = tagStruck,
			ZIndex = 7,
		}, {
			Position = UDim2.fromOffset(Layout.TAG.X, Layout.TAG.Y),
		}),
		head(friend, Dealt(elapsed, Gesture.HEAD_DELAY)),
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
			-- Through F: a name in a sentence.
			AutoLocalize = false,
			Text = line,
		}),
		ToastParts.Button({
			Name = "Invite",
			Text = "INVITE",
			Center = Layout.INVITE + Layout.INVITE_SIZE / 2,
			Size = Layout.INVITE_SIZE,
			TextSize = Layout.BUTTON_TEXT,
			Dealt = inviteDealt,
			Call = function(): number
				local t = call()
				return if t > 0 and t < 1 then t else 1
			end,
			IsUp = motion.IsUp,
			Press = actions.Invite,
			HasArrow = true,
		}),
		ToastParts.TimeBar(size, elapsed),
		gems(state, elapsed),
		ToastParts.Close(size.X, inviteDealt, motion.IsUp, actions.Close),
		ToastParts.Flash(motion),
	})

	return ToastParts.Screen({
		Name = "InviteGift",
		State = state,
		Motion = motion,
		At = Layout.CARD,
		CardSize = size,
		Margin = Layout.MARGIN,
		Accent = Palette.Green,
		Card = card,
	})
end

return Toast
