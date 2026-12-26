--!nonstrict
-- A daily or weekly order finished in the match (Orders.Completed), and already paid, under the Gold packs: the
-- announcements' own gesture (UI/BurstCard) at its smallest. The order's picture slams down over a little light, its card
-- shoots out from behind it in the green of a thing done, DAILY ORDER, COMPLETE unrolls along its edge, and each prize
-- flashes once it can be read. One card at a time (init queues them), all of it off state.Order.At and its own Clock,
-- written only while a card is up.
--
-- An achievement (board ACHIEVEMENT) and a difficulty opened (DIFFICULTY) take their turn in the same queue and the
-- same corner, on a bigger card (StruckCard: AchievementToast, DifficultyToast), built here beside the orders'. An order
-- is finished far more often, so it stays the smaller and the quieter of them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local AchievementToast = require(script.Parent.AchievementToast)
local DifficultyToast = require(script.Parent.DifficultyToast)
local StruckCard = require(script.Parent.StruckCard)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive

-- In px at 1080: the card's place (the Gold packs' left edge, its foot on the bigger card's line) and size, and its
-- pieces from its top left.
local Layout = table.freeze({
	LEFT = 40,
	-- On a touch screen that corner is under the thumb on the stick: the card's right end stands this far left of the
	-- screen's middle, where the bigger card's is (StruckCard), clear of the bought abilities' row (200).
	TOUCH_FROM_MIDDLE = 224,
	TOP = 888,
	-- As wide as the widest of its header, its title and its prizes, between these.
	LEAST = 340,
	WIDEST = 560,
	HEIGHT = 112,
	PICTURE = 148,
	PICTURE_AT = Vector2.new(70, 50),
	-- The header's left end, clear of the picture, on the card's top edge.
	HEADER_AT = Vector2.new(150, 1),
	HEADER_HEIGHT = 30,
	HEADER_TEXT = 20,
	WORDS_X = 154,
	WORDS_RIGHT = 16,
	TITLE_Y = 42,
	TITLE_TEXT = 32,
	STRIP_Y = 66,
	STRIP_HEIGHT = 34,
	STRIP_PAD = 10,
	PRIZE = 27,
})
-- The words' room in the widest card.
local WORDS_WIDTH = Layout.WIDEST - Layout.WORDS_X - Layout.WORDS_RIGHT

-- Seconds. The picture lands BurstCard's FALL after the card's start (the strike); the prizes flash PRIZE_STEP apart
-- from PRIZES_AFTER the strike: the strip has slid in, the header is out, and the light crossing the card reaches them.
local Timing = table.freeze({
	PRIZES_AFTER = 0.6,
	PRIZE_STEP = 0.1,
	PRIZE_FLASH = 0.35,
	LEAVE = 0.3,
	-- Past the strike, how long a card stays: shorter while another waits behind it.
	HOLD = 4.4,
	SHORT_HOLD = 2.6,
})
local STRIKE = BurstCard.Timing.FALL
-- By board (OrdersCore.BoardIndex): the strike's sound (Assets/sounds/Review/QuestToast), the header's word, and how much
-- light the picture throws, never as much as the bigger card's.
local STRIKE_SOUNDS = table.freeze({ "StampDaily", "StampWeekly" })
local COMPLETE = "COMPLETE"
local KICKERS = table.freeze({ "DAILY ORDER", "WEEKLY ORDER" })
local POWERS = table.freeze({ ERarities.Common, ERarities.Uncommon })
local NO_PRIZES: { PrizesCore.TPrize } = table.freeze({})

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

local function orderCard(state: Types.THudState, isMine: () -> boolean): Frame
	local notice = state.Order
	local order = derive(function(): OrdersCore.TOrder?
		return if isMine() then OrdersCore.ById[notice.Id()] else nil
	end)
	local board = derive(function(): number
		return math.clamp(notice.Board(), 1, #KICKERS)
	end)

	-- Seconds into the card, held at its end so a card gone reads as gone; not read while the notice is another's.
	local elapsed = derive(function(): number
		if not isMine() then return 0 end
		return math.clamp(notice.Clock() - notice.At(), 0, OrderToast.Seconds(notice.Hold()))
	end)
	local isShown = derive(function(): boolean
		return notice.Id() ~= 0 and elapsed() > 0
	end)
	local isStruck = derive(function(): boolean
		return elapsed() >= STRIKE
	end)

	local header: BurstCard.THeader = {
		Text = function(): string
			return KICKERS[board()]
		end,
		Kind = function(): string
			return COMPLETE
		end,
		Accent = function(): Color3
			return OrderLook.REWARD_COLORS[board()]
		end,
		IsInk = function(): boolean
			return true
		end,
		Height = Layout.HEADER_HEIGHT,
		TextSize = Layout.HEADER_TEXT,
	}
	local size = derive(function(): Vector2
		local current = order()
		local title = if current then TextFit.Width(Translate.T(current.Title), Layout.TITLE_TEXT) else 0
		local prizes = if current then current.Prizes else NO_PRIZES
		local strip = 2 * Layout.STRIP_PAD + PrizeParts.RowWidth(prizes, Layout.PRIZE)
		local widest =
			math.max(Layout.HEADER_AT.X + BurstCard.HeaderWidth(header), Layout.WORDS_X + title, Layout.WORDS_X + strip)
		return Vector2.new(
			math.clamp(math.ceil(widest) + Layout.WORDS_RIGHT, Layout.LEAST, Layout.WIDEST),
			Layout.HEIGHT
		)
	end)

	-- One sound for the whole card, as the picture lands: it is down 0.15 s after it shows, so a card dealt first would be
	-- a second sound for the same thing.
	vide.effect(function()
		local isOn = isStruck()
		vide.untrack(function()
			if not isOn or notice.Id() == 0 then return end
			SoundsCore.PlayUINamed("UI.Order", STRIKE_SOUNDS[board()])
		end)
	end)

	local burst: BurstCard.TBurst = {
		Clock = elapsed,
		At = function(): number
			return 0
		end,
		Fall = function(): number
			return STRIKE
		end,
		StrikeAt = function(): number
			return STRIKE
		end,
		Accent = function(): Color3
			return OrderLook.BAR_FULL
		end,
		Power = function(): number
			return POWERS[board()]
		end,
		Picture = Layout.PICTURE,
		PictureAt = Layout.PICTURE_AT,
	}

	-- The prizes on a dark strip, already paid: lit from the start, each flashing in its turn.
	local function strip(): Frame
		return create("Frame")({
			Name = "Strip",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
			BackgroundColor3 = OrderLook.PLAQUE_FACE,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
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
					local at = STRIKE + Timing.PRIZES_AFTER + Timing.PRIZE_STEP * (nth - 1)
					return BurstCard.Struck(elapsed(), at, Timing.PRIZE_FLASH)
				end,
				ZIndex = 4,
			}, {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STRIP_HEIGHT),
			}),
		})
	end

	return create("Frame")({
		Name = "OrderToast",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local y = Layout.TOP + Layout.HEIGHT / 2 + math.round(BurstCard.Dip(burst))
			local half = size().X / 2
			if Pad.IsTouch() then return UDim2.new(0.5, -Layout.TOUCH_FROM_MIDDLE - half, 0, y) end
			return UDim2.fromOffset(Layout.LEFT + half, y)
		end,
		Size = function()
			return UDim2.fromOffset(size().X, size().Y)
		end,
		BackgroundTransparency = 1,
		Visible = isShown,
		BurstCard.Build({
			Name = "Order",
			Burst = burst,
			Size = size,
			LeaveAt = function(): number
				return STRIKE + notice.Hold()
			end,
			LeaveSeconds = function(): number
				return Timing.LEAVE
			end,
			HeaderAt = Layout.HEADER_AT,
			Header = header,
			Content = function(fade: () -> number)
				return BurstCard.Icon(function(): string
					local current = order()
					return if current then current.Picture else EIcons.Scroll
				end, fade)
			end,
			Words = function(slid)
				local titleSlide, titleFade = slid(0)
				local stripSlide, stripFade = slid(1)
				return {
					Lettered.Words({
						Name = "Title",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.fromOffset(Layout.WORDS_X + titleSlide(), Layout.TITLE_Y)
						end,
						Size = Layout.TITLE_TEXT,
						MaxWidth = WORDS_WIDTH,
						TextXAlignment = Enum.TextXAlignment.Left,
						Color = OrderLook.BAR_FULL,
						TextTransparency = titleFade,
						Text = function(): string
							local current = order()
							return if current then current.Title else ""
						end,
						ZIndex = 4,
					}),
					-- A prize has no fade of its own, so the strip comes in as one picture.
					Components.FadeGroup("Prizes", function(): number
						return 1 - stripFade()
					end, {
						Position = function()
							return UDim2.fromOffset(Layout.WORDS_X + stripSlide(), Layout.STRIP_Y)
						end,
						Size = UDim2.fromOffset(WORDS_WIDTH, Layout.STRIP_HEIGHT),
						ZIndex = 4,
					}, { strip() }),
				}
			end,
		}),
	})
end

-- The notice's cards, an order's, an achievement's and a difficulty's: only the one the notice is of is ever up.
function OrderToast.Build(state: Types.THudState): Frame
	local board = state.Order.Board
	-- Each built once the loading screen has lifted, or as the first notice of its own comes.
	local function later(build: (Types.THudState, () -> boolean) -> Frame, isOwn: (board: number) -> boolean): () -> any
		local isMine = vide.derive(function(): boolean
			return state.Order.Id() ~= 0 and isOwn(board())
		end)

		return Kept.Later(function()
			return build(state, isMine)
		end, isMine)
	end

	return create("Frame")({
		Name = "Notices",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		later(orderCard, function(at: number): boolean
			return at <= #KICKERS
		end),
		later(AchievementToast.Build, function(at: number): boolean
			return at == OrderToast.ACHIEVEMENT
		end),
		later(DifficultyToast.Build, function(at: number): boolean
			return at == OrderToast.DIFFICULTY
		end),
	})
end

return OrderToast
