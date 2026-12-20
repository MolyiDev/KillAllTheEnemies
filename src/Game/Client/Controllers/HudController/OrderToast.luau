--!nonstrict
-- A daily or weekly order finished in the match (Orders.Completed), and already paid: its card slides in under the
-- Gold packs (the order's picture in a framed tile, DAILY ORDER or WEEKLY ORDER, its name, its prizes on a dark
-- strip), COMPLETE is slammed on over its right end (UI/Stamp, the lobby's own), the card dips under the blow and turns
-- green, and each prize flashes after it. One card at a time (init queues them); every gesture runs off
-- state.Order.At and its own Clock, written only while a card is up.
--
-- An achievement (board ACHIEVEMENT) and a difficulty opened (DIFFICULTY) take their turn in the same queue and the
-- same corner, on a bigger card (StruckCard: AchievementToast, DifficultyToast), built here beside the orders'.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local AchievementToast = require(script.Parent.AchievementToast)
local DifficultyToast = require(script.Parent.DifficultyToast)
local StruckCard = require(script.Parent.StruckCard)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In px at 1080: the card's place (the Gold packs' left edge, under the second pack) and size, and its pieces from its
-- top left.
local Layout = table.freeze({
	LEFT = 40,
	TOP = 887,
	SIZE = Vector2.new(440, 112),
	TILE = Vector2.new(14, 14),
	TILE_SIZE = 84,
	TILE_PICTURE = 0.86,
	KICKER = Vector2.new(112, 12),
	KICKER_TEXT = 20,
	TITLE = Vector2.new(112, 34),
	TITLE_TEXT = 29,
	TITLE_SIZE = Vector2.new(310, 30),
	STRIP = Vector2.new(112, 70),
	STRIP_HEIGHT = 30,
	STRIP_PAD = 10,
	PRIZE = 24,
	-- The stamp's middle, over the strip's right end and hanging off the card, and its size against his.
	STAMP = Vector2.new(400, 86),
	STAMP_SCALE = 0.95,
})

-- Seconds from the card's start. It slides in from off the screen's left, decelerating; COMPLETE is slammed on at
-- STAMP_AT (its landing is the strike); the prizes flash PRIZE_STEP apart from PRIZES_AFTER the strike; it slides back
-- out, accelerating.
local Timing = table.freeze({
	SLIDE = 0.3,
	STAMP_AT = 0.7,
	MARK = 0.25,
	FLASH = 0.4,
	DIP = 4,
	DIP_SECONDS = 0.18,
	PRIZES_AFTER = 0.06,
	PRIZE_STEP = 0.08,
	PRIZE_FLASH = 0.3,
	LEAVE = 0.3,
	-- Past the strike, how long a card stays: shorter while another waits behind it.
	HOLD = 4.4,
	SHORT_HOLD = 2.6,
})
local STRIKE = Timing.STAMP_AT + Stamp.LANDS_AFTER
-- Off the screen's left, glow included.
local AWAY = Layout.LEFT + Layout.SIZE.X + 48
-- COMPLETE's sound, by board: Daily, Weekly (Assets/sounds/Review/QuestToast).
local STRIKE_SOUNDS = table.freeze({ "StampDaily", "StampWeekly" })
local KICKERS = table.freeze({ "DAILY ORDER", "WEEKLY ORDER" })
local NO_PRIZES: { PrizesCore.TPrize } = table.freeze({})
-- The glow's transparency on the way in, brighter once stamped, and its flash as the stamp lands.
local GLOW = 0.7
local GLOW_DONE = 0.5
local GLOW_FLASH = 0.5

local OrderToast = {}

OrderToast.HOLD = Timing.HOLD
-- The boards a notice of an achievement and of a difficulty are queued under, after the orders' own
-- (OrdersCore.BoardIndex).
OrderToast.ACHIEVEMENT = #KICKERS + 1
OrderToast.DIFFICULTY = #KICKERS + 2
-- Seconds a difficulty waits, so an achievement of the same kill goes first: the server judges one up to 1.5 s after
-- it (FeatsService's flush, then AchievementsService's round), and then it travels.
OrderToast.DIFFICULTY_WAIT = 2

-- How long a card of `board` stays past its strike: shorter while another waits behind it.
function OrderToast.HoldOf(board: number, isHurried: boolean): number
	local card = if board > #KICKERS then StruckCard else Timing
	return if isHurried then card.SHORT_HOLD else card.HOLD
end

-- A card's whole life, for one of `board` held `hold` seconds past its strike: init runs its clock this long.
function OrderToast.Seconds(hold: number, board: number?): number
	if board and board > #KICKERS then return StruckCard.Seconds(hold) end
	return STRIKE + hold + Timing.LEAVE
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 4,
		props,
	})
end

-- 1 at `at`, gone `length` later with no overshoot.
local function punch(now: number, at: number, length: number): number
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

local function orderCard(state: Types.THudState, isMine: () -> boolean): Frame
	local notice = state.Order
	local order = derive(function(): OrdersCore.TOrder?
		return if isMine() then OrdersCore.ById[notice.Id()] else nil
	end)
	local board = derive(function(): number
		return math.clamp(notice.Board(), 1, #KICKERS)
	end)

	-- Seconds into the card, held at its end so a card gone reads as gone.
	local elapsed = derive(function(): number
		if not isMine() then return 0 end
		return math.clamp(notice.Clock() - notice.At(), 0, OrderToast.Seconds(notice.Hold()))
	end)
	local leaveAt = derive(function(): number
		return STRIKE + notice.Hold()
	end)
	-- How far off its place it is, 1 to 0 and back to 1.
	local away = derive(function(): number
		local t = elapsed()
		if t >= leaveAt() then return Motion.Accelerate(Progress(t, leaveAt(), Timing.LEAVE)) end
		return 1 - Motion.Decelerate(Progress(t, 0, Timing.SLIDE))
	end)
	local isStruck = derive(function(): boolean
		return elapsed() >= STRIKE
	end)
	local marked = derive(function(): number
		return Progress(elapsed(), STRIKE, Timing.MARK)
	end)
	local accent = derive(function(): Color3
		local current = order()
		local color = if current then OrderLook.ACCENTS[current.Group] else Palette.Grey
		return color:Lerp(OrderLook.BAR_FULL, marked())
	end)
	local stampFall, stampStruck = Stamp.FromMoment(elapsed, function(): number?
		return Timing.STAMP_AT
	end)
	local function prizeAt(nth: number): number
		return STRIKE + Timing.PRIZES_AFTER + Timing.PRIZE_STEP * (nth - 1)
	end

	-- The card coming in deals, as the upgrade pick's cards do; the stamp lands with its board's sound, and each prize
	-- ticks as it flashes.
	local isShown = derive(function(): boolean
		return notice.Id() ~= 0 and elapsed() > 0
	end)
	vide.effect(function()
		local shown = isShown()
		vide.untrack(function()
			if shown then uiSounds.Play("Deal") end
		end)
	end)
	vide.effect(function()
		local isOn = isStruck()
		vide.untrack(function()
			if not isOn or notice.Id() == 0 then return end
			SoundsCore.PlayUINamed("UI.Order", STRIKE_SOUNDS[board()])
		end)
	end)

	local tile = create("Frame")({
		Name = "Tile",
		Position = UDim2.fromOffset(Layout.TILE.X, Layout.TILE.Y),
		Size = UDim2.fromOffset(Layout.TILE_SIZE, Layout.TILE_SIZE),
		BackgroundColor3 = OrderLook.PLAQUE_FACE,
		BorderSizePixel = 0,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		create("UIStroke")({
			Color = accent,
			Thickness = 2,
		}),
		Components.Picture(function(): string
			local current = order()
			return if current then current.Picture else EIcons.Scroll
		end, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Layout.TILE_PICTURE, Layout.TILE_PICTURE),
			ZIndex = 4,
		}),
	})

	-- The prizes on a dark strip, already paid: lit from the start, each flashing after the stamp.
	local strip = create("Frame")({
		Name = "Strip",
		Position = UDim2.fromOffset(Layout.STRIP.X, Layout.STRIP.Y),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
		BackgroundColor3 = OrderLook.PLAQUE_FACE,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		create("UIPadding")({
			PaddingLeft = UDim.new(0, Layout.STRIP_PAD),
			PaddingRight = UDim.new(0, Layout.STRIP_PAD),
		}),
		create("UIListLayout")({ FillDirection = Enum.FillDirection.Horizontal }),
		PrizeParts.Row({
			Prizes = derive(function(): { PrizesCore.TPrize }
				local current = order()
				return if current then current.Prizes else NO_PRIZES
			end),
			Size = Layout.PRIZE,
			Flash = function(nth: number): number
				return punch(elapsed(), prizeAt(nth), Timing.PRIZE_FLASH)
			end,
			ZIndex = 4,
		}, {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
		}),
	})

	return create("Frame")({
		Name = "OrderToast",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local x = Layout.LEFT + Layout.SIZE.X / 2 - math.round(AWAY * away())
			local dip = Timing.DIP * punch(elapsed(), STRIKE, Timing.DIP_SECONDS)
			return UDim2.fromOffset(x, Layout.TOP + Layout.SIZE.Y / 2 + math.round(dip))
		end,
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		Visible = isShown,
		Components.Card({
			Accent = accent,
			GlowTransparency = function()
				local glow = if isStruck() then GLOW_DONE else GLOW
				return glow - GLOW_FLASH * punch(elapsed(), STRIKE, Timing.FLASH)
			end,
			Tint = 0.3,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			tile,
			label({
				Name = "Kicker",
				Position = UDim2.fromOffset(Layout.KICKER.X, Layout.KICKER.Y),
				Size = UDim2.fromOffset(Layout.TITLE_SIZE.X, Layout.KICKER_TEXT),
				TextSize = Layout.KICKER_TEXT,
				TextColor3 = function()
					return OrderLook.REWARD_COLORS[board()]
				end,
				Text = function()
					return KICKERS[board()]
				end,
			}),
			Lettered.Words({
				Name = "Title",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y + Layout.TITLE_SIZE.Y / 2),
				Size = Layout.TITLE_TEXT,
				MaxWidth = Layout.TITLE_SIZE.X,
				TextXAlignment = Enum.TextXAlignment.Left,
				Color = accent,
				Text = function()
					local current = order()
					return if current then current.Title else ""
				end,
				ZIndex = 4,
			}),
			strip,
			Stamp.Build({
				Text = "COMPLETE",
				Fall = stampFall,
				Struck = stampStruck,
				Scale = Layout.STAMP_SCALE,
				ZIndex = 12,
			}, {
				Position = UDim2.fromOffset(Layout.STAMP.X, Layout.STAMP.Y),
			}),
		}),
	})
end

-- The notice's cards, an order's, an achievement's and a difficulty's: only the one the notice is of is ever up.
function OrderToast.Build(state: Types.THudState): Frame
	local board = state.Order.Board

	return create("Frame")({
		Name = "Notices",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		orderCard(state, function(): boolean
			return board() <= #KICKERS
		end),
		AchievementToast.Build(state, function(): boolean
			return board() == OrderToast.ACHIEVEMENT
		end),
		DifficultyToast.Build(state, function(): boolean
			return board() == OrderToast.DIFFICULTY
		end),
	})
end

return OrderToast
