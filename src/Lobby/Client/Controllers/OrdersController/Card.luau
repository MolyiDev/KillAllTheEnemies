--!nonstrict
-- One order on the board: its picture, its name, what to do and a tip, the bar (UI/SegmentBar) with its count, and
-- the prize band at its foot (UI/PrizeParts). A finished one wears the COMPLETE stamp (UI/Stamp) and the green.
--
-- What it shows is the board's replay (Parts.Replay): the bar fills from where it was last seen, a tick a whole count,
-- each part struck as the fill reaches it; a bar that fills flashes the card's glow and sends the light across it; a
-- order finished since is stamped, the card dipping under the blow, then its prizes light and flash one after
-- another over a green wash (the controller throws their Gems and XP out of them). On a board never seen the card is
-- dealt in, rising into place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local Layout = Parts.Card
local Beat = Parts.Beat

local NO_PRIZES: { PrizesCore.TPrize } = table.freeze({})
-- The hand over a card lights its glow and opens its brackets.
local GLOW = 0.75
local GLOW_LIT = 0.3
local GLOW_DONE = 0.15
local GLOW_FLASH = 0.55

-- How the card comes and goes with the screen: its grow with the screen's wave (0 to 1), and its shrink as another
-- board is picked (0 to 1).
export type TEntrance = {
	Grow: () -> number,
	Away: () -> number,
}

-- What a card says, whatever it is a card of: an order, or an achievement.
export type TWords = { Title: string, Description: string, Note: string, Picture: string }

-- Everything a card's pieces read, derived once a card.
export type TCardMotion = {
	Order: () -> TWords?,
	Goal: () -> number,
	Prizes: () -> { PrizesCore.TPrize },
	IsPaid: () -> boolean,
	-- The count shown (it runs between whole ones as the bar fills), and where it is going.
	Count: () -> number,
	Progress: () -> number,
	TimeOf: (count: number) -> number?,
	-- When the whole count shown was reached on this showing (-inf: before it).
	TickAt: () -> number,
	FullAt: () -> number?,
	-- The stamp's moment: nil while not finished, -inf for one stamped before this showing.
	StampAt: () -> number?,
	-- 0 to 1: the card turning green after its stamp lands.
	Marked: () -> number,
	Lit: (nth: number) -> number,
	Flash: (nth: number) -> number,
	Wash: () -> number,
	FullFlash: () -> number,
	Dip: () -> number,
	Accent: () -> Color3,
	-- On a board never seen: the deal's progress (nil on any other).
	Dealt: () -> number?,
	-- What stands under the bar in place of the count, while it answers (the day an achievement was earned).
	Caption: (() -> string?)?,
}

export type TFaceSpec = {
	Motion: TCardMotion,
	Now: () -> number,
	Hand: Hand.TReaction,
	-- What stands where an order's picture does (PICTURE_Y), by its middle; nil for the picture itself.
	Picture: Instance?,
	-- Told the picture each prize is drawn with, so its payout flies out of it.
	Mark: (nth: number, picture: GuiObject) -> (),
	-- False for a card with nothing stamped on it once done: the stamp lies over the tip.
	IsStamped: boolean?,
	-- Whether its bar stands: false while something of the card's own (Children) counts in its place.
	HasBar: (() -> boolean)?,
	Children: { any }?,
}

local Card = {}

-- 1 at `at`, gone `length` later with no overshoot; 0 before it.
local function punch(now: number, at: number, length: number): number
	local t = (now - at) / length
	if t < 0 or t > 1 then return 0 end
	return (1 - t) * (1 - t)
end

local function motionOf(state: Types.TOrdersState, board: number, slot: number): TCardMotion
	local view = derive(function(): Types.TBoardView?
		return state.Boards()[board]
	end)
	local order = derive(function(): OrdersCore.TOrder?
		local current = view()
		return if current then OrdersCore.ById[current.Ids[slot]] else nil
	end)
	local goal = derive(function(): number
		local current = order()
		return if current then current.Goal else 1
	end)
	local progress = derive(function(): number
		local current = view()
		return if current then math.min(current.Progress[slot] or 0, goal()) else 0
	end)
	local isPaid = derive(function(): boolean
		local current = view()
		return current ~= nil and current.Claimed[slot] == true
	end)
	-- This showing's replay, while it is of the orders on the board now.
	local replay = derive(function(): Types.TReplay?
		local current = state.Replays()[board]
		local shown = view()
		if not current or not shown or current.Ids[slot] ~= shown.Ids[slot] then return nil end
		return current
	end)
	local from = derive(function(): number
		local current = replay()
		return if current then math.min(current.From[slot] or 0, progress()) else progress()
	end)
	local fillAt = derive(function(): number
		local current = replay()
		return if current then current.FillAt else -math.huge
	end)
	local stampAt = derive(function(): number?
		if not isPaid() then return nil end
		local current = replay()
		return if current and current.StampAt[slot] then current.StampAt[slot] else -math.huge
	end)
	local isFilling = derive(function(): boolean
		return from() < progress()
	end)
	local count = derive(function(): number
		if not isFilling() then return progress() end
		local start = from()
		return start + (progress() - start) * Parts.FillCurve((state.Now() - fillAt()) / Beat.FILL)
	end)
	local function timeOf(value: number): number?
		local start, finish = from(), progress()
		if value <= start or value > finish then return nil end
		return fillAt() + Beat.FILL * Parts.FillTimeOf((value - start) / (finish - start))
	end
	local fullAt = derive(function(): number?
		if not isFilling() or progress() < goal() then return nil end
		return fillAt() + Beat.FILL
	end)
	-- `punch` from `at`, reading the clock only for a moment set on this showing: a card at rest follows no tick.
	local function pulse(at: number?, length: number): number
		if not at or at == -math.huge then return 0 end
		return punch(state.Now(), at, length)
	end
	local marked = derive(function(): number
		local at = stampAt()
		if not at then return 0 end
		if at == -math.huge then return 1 end
		return Progress(state.Now(), at + Stamp.LANDS_AFTER, Beat.MARK)
	end)

	return {
		Order = order,
		Goal = goal,
		Prizes = derive(function(): { PrizesCore.TPrize }
			local current = order()
			return if current then current.Prizes else NO_PRIZES
		end),
		IsPaid = isPaid,
		Count = count,
		Progress = progress,
		TimeOf = timeOf,
		TickAt = derive(function(): number
			if not isFilling() then return -math.huge end
			return timeOf(math.floor(count() + 1e-6)) or -math.huge
		end),
		FullAt = fullAt,
		StampAt = stampAt,
		Marked = marked,
		Lit = function(nth: number): number
			local at = stampAt()
			if not at then return 0 end
			if at == -math.huge then return 1 end
			return if state.Now() >= Parts.PrizeAt(at, nth) then 1 else 0
		end,
		Flash = function(nth: number): number
			local at = stampAt()
			return if at then pulse(Parts.PrizeAt(at, nth), Beat.PRIZE_FLASH) else 0
		end,
		Wash = function(): number
			local at = stampAt()
			return if at then pulse(at + Beat.PRIZES_AFTER, Beat.WASH) else 0
		end,
		FullFlash = function(): number
			return pulse(fullAt(), Beat.FULL_FLASH)
		end,
		Dip = function(): number
			local at = stampAt()
			return if at then Beat.DIP * pulse(at + Stamp.LANDS_AFTER, Beat.DIP_SECONDS) else 0
		end,
		Accent = derive(function(): Color3
			local current = order()
			local accent = if current then Parts.ACCENTS[current.Group] else Palette.Grey
			return accent:Lerp(Parts.DONE, marked())
		end),
		Dealt = derive(function(): number?
			local current = replay()
			if not current or not current.IsNew then return nil end
			local at = current.DealAt + Beat.DEAL_DELAY + Beat.DEAL_STAGGER * (slot - 1)
			return Progress(state.Now(), at, Beat.DEAL)
		end),
	}
end

-- The count under the bar: gold, popping and going pink on each tick, green once full.
local function countLabel(clock: () -> number, motion: TCardMotion, y: number): Frame
	local function hot(length: number): number
		local at = motion.TickAt()
		return if at == -math.huge then 0 else punch(clock(), at, length)
	end

	return Lettered.Words({
		Name = "Count",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.SIZE.X / 2, y + Layout.COUNT_TEXT / 2),
		Size = Layout.COUNT_TEXT,
		ZIndex = 5,
		-- A count, or the day it was earned (translated where it is built).
		IsVerbatim = true,
		Text = function()
			local caption = if motion.Caption then motion.Caption() else nil
			if caption then return caption end
			local shown = math.floor(motion.Count() + 1e-6)
			return `{Components.Commas(shown)} / {Components.Commas(motion.Goal())}`
		end,
		Color = function()
			local isFull = motion.Count() >= motion.Goal()
			local base = if isFull then Parts.DONE else Palette.Gold
			return base:Lerp(Parts.FILLING, hot(Beat.TICK_HOT))
		end,
		create("UIScale")({
			Scale = function()
				return 1 + Beat.TICK_POP * hot(Beat.TICK_SECONDS)
			end,
		}),
	})
end

-- The name, what to do (it may take two lines) and the tip, one under another.
local function words(motion: TCardMotion): Frame
	local width = Layout.SIZE.X - 2 * Layout.WORDS_INSET

	return create("Frame")({
		Name = "Words",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(Layout.SIZE.X / 2, Layout.NAME_Y),
		Size = UDim2.fromOffset(width, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		}),
		-- The longest names are shrunk to the card, measured in the player's language.
		Lettered.Words({
			Name = "Title",
			LayoutOrder = 1,
			Size = Layout.NAME_TEXT,
			MaxWidth = width,
			Color = motion.Accent,
			Text = function()
				local order = motion.Order()
				return if order then order.Title else ""
			end,
			ZIndex = 4,
		}),
		Label({
			Name = "Goal",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(width, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			FontFace = Font.Bold,
			TextSize = Layout.GOAL_TEXT,
			TextColor3 = Sentence.Color,
			Text = function()
				local order = motion.Order()
				return if order then order.Description else ""
			end,
		}),
		create("Frame")({
			Name = "Gap",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(width, 6),
			BackgroundTransparency = 1,
		}),
		Label({
			Name = "Note",
			LayoutOrder = 4,
			Size = UDim2.fromOffset(Layout.SIZE.X - 2 * Layout.NOTE_INSET, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			FontFace = Font.Bold,
			TextSize = Layout.NOTE_TEXT,
			TextColor3 = Palette.Grey,
			Text = function()
				local order = motion.Order()
				return if order then order.Note else ""
			end,
		}),
	})
end

-- A card whole and at rest on its place, filling the frame it is put in: the orders' and the achievements'.
function Card.Face(spec: TFaceSpec): Frame
	local motion = spec.Motion
	local hand = spec.Hand
	local now = spec.Now
	local size = Layout.SIZE
	local barY = Layout.BAR_Y
	local stampFall, stampStruck = Stamp.FromMoment(now, motion.StampAt)

	return Components.Card({
		Accent = motion.Accent,
		GlowTransparency = function()
			local glow = GLOW - GLOW_DONE * motion.Marked() - GLOW_LIT * hand.Light()
			return math.max(glow - GLOW_FLASH * motion.FullFlash(), 0)
		end,
		Tint = 0.3,
		Tall = true,
		Brackets = hand.Rise,
		BracketLength = Layout.BRACKET_LENGTH,
		BracketTransparency = function()
			return 0.6 - 0.3 * hand.Light()
		end,
	}, {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		Hand.WashLayer(hand, 3, 3),
		create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(size.X / 2, Layout.PICTURE_Y),
			Size = UDim2.fromOffset(Layout.PICTURE, Layout.PICTURE),
			BackgroundTransparency = 1,
			ZIndex = 3,
			spec.Picture or Components.Picture(function(): string
				local order = motion.Order()
				return if order then order.Picture else EIcons.Scroll
			end, { Size = UDim2.fromScale(1, 1) }),
			create("UIScale")({
				Scale = function()
					return 1 + 0.06 * hand.Rise()
				end,
			}),
		}),
		words(motion),
		SegmentBar.Build({
			Width = size.X - 2 * Layout.BAR_INSET,
			Now = now,
			Of = motion.Goal,
			Count = motion.Count,
			Goal = motion.Progress,
			TimeOf = motion.TimeOf,
			FullAt = motion.FullAt,
			ZIndex = 4,
		}, {
			Position = UDim2.fromOffset(Layout.BAR_INSET, barY),
			Visible = spec.HasBar,
		}),
		countLabel(now, motion, barY + SegmentBar.HEIGHT + Layout.COUNT_GAP),
		-- The light across the card's face as its bar fills, and the hand's glint, inside the face as every sheen is.
		create("Frame")({
			Name = "Face",
			Position = UDim2.fromOffset(Layout.FACE_INSET, Layout.FACE_INSET),
			Size = UDim2.new(1, -2 * Layout.FACE_INSET, 1, -2 * Layout.FACE_INSET),
			BackgroundTransparency = 1,
			ZIndex = 8,
			Components.Sheen(
				Hand.Sheen(hand, function(): number
					local at = motion.FullAt()
					return if at then Progress(now(), at, Beat.FULL_SHEEN) else 1
				end),
				8,
				(size.X - 2 * Layout.FACE_INSET) / (size.Y - 2 * Layout.FACE_INSET)
			),
		}),
		PrizeParts.Band({
			Prizes = motion.Prizes,
			Accent = motion.Accent,
			Lit = motion.Lit,
			Flash = motion.Flash,
			Wash = motion.Wash,
			Mark = spec.Mark,
			ZIndex = 5,
		}),
		if spec.IsStamped ~= false
			then Stamp.Build({
				Text = "COMPLETE",
				Fall = stampFall,
				Struck = stampStruck,
				Scale = Layout.STAMP_SCALE,
				ZIndex = 12,
			}, {
				Position = UDim2.fromOffset(size.X / 2, Layout.STAMP_Y),
			})
			else nil,
		spec.Children,
	})
end

-- One order's card, placed by its middle at `middle` (px in the board's frame). `entrance` is how it comes and goes
-- with the screen.
function Card.Build(
	state: Types.TOrdersState,
	actions: Types.TOrdersActions,
	board: number,
	slot: number,
	middle: Vector2,
	entrance: TEntrance
): { Instance }
	local motion = motionOf(state, board, slot)
	local hand = Hand.React("Operate")
	-- The deal on a board never seen, else the screen's wave.
	local dealt = derive(function(): number
		local deal = motion.Dealt()
		return if deal then Parts.FillCurve(deal) else Motion.Decelerate(entrance.Grow())
	end)
	local isDealing = derive(function(): boolean
		return motion.Dealt() ~= nil
	end)
	local shown = derive(function(): number
		local deal = motion.Dealt()
		return if deal then deal else 1
	end)
	local size = Layout.SIZE
	local pad = Layout.PAD
	local face = Card.Face({
		Motion = motion,
		Now = state.Now,
		Hand = hand,
		Mark = function(nth: number, picture: GuiObject)
			actions.MarkPrize(board, slot, nth, picture)
		end,
	})

	return Components.FadeGroup(`OrderFade{slot}`, shown, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local rise = if isDealing() then Beat.DEAL_RISE * (1 - dealt()) else 0
			return UDim2.fromOffset(middle.X, middle.Y + math.round(rise + motion.Dip()))
		end,
		Size = UDim2.fromOffset(size.X + 2 * pad, size.Y + 2 * pad),
		ZIndex = 2 + slot,
	}, {
		Components.Button({
			Name = `Order{slot}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			Activated = hand.Commit,
			hand.Events,
			create("UIScale")({
				Scale = function()
					local grow = if isDealing() then Beat.DEAL_FROM + (1 - Beat.DEAL_FROM) * dealt() else dealt()
					return grow * (1 - Motion.Accelerate(entrance.Away())) * hand.Scale()
				end,
			}),
			face,
		}),
	})
end

return Card
