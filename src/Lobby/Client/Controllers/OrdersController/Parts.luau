--!nonstrict
-- What the orders screen's pieces share: the card's layout, the beats of a board's replay and working one out, the
-- label, and the clock every piece's entrance reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local Parts = {}

-- The third tab, after the two boards (OrdersCore.BOARDS): the achievements, AchievementsController's.
Parts.ACHIEVEMENTS = #OrdersCore.BOARDS + 1

-- The panel's top in px at 1080, and how far it is raised to just under the top bar, its bottom staying put: the
-- header rides up with its top and the cards stand in the middle of the room under it.
Parts.PANEL_TOP = 169
Parts.Lift = panelTop.Lift(Parts.PANEL_TOP)

-- The screen's open and shut is every screen's (ScreenMotion).
Parts.Timing = ScreenMotion.Timing

-- A card's accent by its order's group; a finished one's is the bar's green.
Parts.ACCENTS = OrderLook.ACCENTS
Parts.DONE = OrderLook.BAR_FULL
Parts.FILLING = OrderLook.BAR_FILLING

-- One card, in px at 1080 from its top left: the picture, the name, what to do and its tip, the bar and its count, the
-- stamp's middle over the goal and the tip, and the prize band at its foot (PrizeParts).
Parts.Card = table.freeze({
	SIZE = Vector2.new(300, 590),
	GAP = 28,
	-- Room round a card's group for its glow and its hover's brackets.
	PAD = 40,
	PICTURE_Y = 118,
	PICTURE = 170,
	-- The words stand one under another from NAME_Y, WORDS_INSET in from each side, the tip NOTE_INSET.
	NAME_Y = 214,
	WORDS_INSET = 16,
	NAME_TEXT = 30,
	GOAL_TEXT = 23,
	NOTE_TEXT = 20,
	NOTE_INSET = 26,
	BAR_Y = 384,
	BAR_INSET = 24,
	COUNT_GAP = 10,
	COUNT_TEXT = 24,
	STAMP_Y = 318,
	STAMP_SCALE = 1.25,
	FACE_INSET = 4,
	BRACKET_LENGTH = 22,
})

-- A board's replay, from its open (UiClock seconds): a card grows in with the screen's wave, or on a board never seen
-- is dealt (each rising DEAL_RISE px and fading in, DEAL_STAGGER apart); the bars fill from where they were last seen
-- over FILL (a tick a whole count); each order finished since is stamped STAMP_AFTER the fill, one STAMP_CASCADE after
-- another, and its prizes flash PRIZE_STEP apart from PRIZES_AFTER its stamp, its Gems and XP flying out of them.
Parts.Beat = table.freeze({
	ENTER = 0.62,
	DEAL_DELAY = 0.25,
	DEAL_STAGGER = 0.13,
	DEAL = 0.4,
	DEAL_RISE = 70,
	DEAL_FROM = 0.94,
	AFTER_DEAL = 0.1,
	FILL = 0.9,
	STAMP_AFTER = 0.23,
	STAMP_CASCADE = 0.45,
	-- The stamp's colour change to green, from its landing.
	MARK = 0.25,
	PRIZES_AFTER = 0.35,
	PRIZE_STEP = 0.12,
	PRIZE_FLASH = 0.35,
	WASH = 0.5,
	-- The card's glow flash and the light across it as its bar fills, the dip as the stamp lands.
	FULL_FLASH = 0.4,
	FULL_SHEEN = 0.45,
	DIP = 5,
	DIP_SECONDS = 0.18,
	-- A tick of the count: its pop and its pink.
	TICK_POP = 0.28,
	TICK_SECONDS = 0.22,
	TICK_HOT = 0.25,
})

-- How far an ease out (1 - (1 - t)^3) has got at `t`, and when it reaches `share`: the fill's curve and its inverse,
-- so each part of a bar is struck the moment the fill reaches it.
function Parts.FillCurve(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end

function Parts.FillTimeOf(share: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ (1 / 3)
end

-- What an order in `slot` was last seen at: nothing on a board never looked at.
function Parts.SeenOf(view: Types.TBoardView, slot: number): number
	local seen = view.Seen
	return if seen then seen[slot] or 0 else 0
end

-- Whether the order in `slot` is finished and its prizes wait for a look: its stamp and payout are still to play.
function Parts.IsWaiting(view: Types.TBoardView, slot: number): boolean
	local order = OrdersCore.ById[view.Ids[slot]]
	if not order or not view.Claimed[slot] then return false end
	return Parts.SeenOf(view, slot) < order.Goal
end

-- How many orders on a board wait to be got, those of earlier boards too: the ORDERS card wears the count.
function Parts.UnseenCount(view: Types.TBoardView?): number
	if not view then return 0 end
	local count = #view.Earlier
	for slot in view.Ids do
		if Parts.IsWaiting(view, slot) then
			count += 1
		end
	end

	return count
end

-- Whether a board has anything to replay: never looked at, or a bar moved since.
function Parts.HasNews(view: Types.TBoardView?): boolean
	if not view then return false end
	if view.Seen == nil or view.Earlier[1] then return true end
	for slot in view.Ids do
		if (view.Progress[slot] or 0) > Parts.SeenOf(view, slot) then return true end
	end

	return false
end

-- The replay of `view` coming up at `at`: a board never looked at is dealt, then its bars fill; one seen before fills
-- once the screen's wave has landed.
function Parts.Replay(view: Types.TBoardView, at: number): Types.TReplay
	local Beat = Parts.Beat
	local isNew = view.Seen == nil
	local dealt = at + Beat.DEAL_DELAY + Beat.DEAL_STAGGER * (OrdersCore.BOARD_SIZE - 1) + Beat.DEAL
	local fillAt = if isNew then dealt + Beat.AFTER_DEAL else at + Beat.ENTER
	local from = table.create(#view.Ids, 0)
	local stampAt = {}
	local endsAt = if isNew then fillAt else at
	local nth = 0
	for slot, id in view.Ids do
		local progress = view.Progress[slot] or 0
		from[slot] = math.min(Parts.SeenOf(view, slot), progress)
		if progress > from[slot] then endsAt = math.max(endsAt, fillAt + Beat.FILL) end
		local order = OrdersCore.ById[id]
		if not order or not Parts.IsWaiting(view, slot) then continue end
		local stampedAt = fillAt + Beat.FILL + Beat.STAMP_AFTER + Beat.STAMP_CASCADE * nth
		nth += 1
		stampAt[slot] = stampedAt
		endsAt = math.max(endsAt, stampedAt + Beat.PRIZES_AFTER + Beat.PRIZE_STEP * (#order.Prizes - 1))
	end

	return {
		Ids = view.Ids,
		IsNew = isNew,
		DealAt = at,
		FillAt = fillAt,
		From = from,
		StampAt = stampAt,
		EndsAt = endsAt,
	}
end

-- When prize `nth` of an order stamped at `stampAt` flashes and flies.
function Parts.PrizeAt(stampAt: number, nth: number): number
	return stampAt + Parts.Beat.PRIZES_AFTER + Parts.Beat.PRIZE_STEP * (nth - 1)
end

-- When what earlier boards left waiting flies, out of the words that say so: as the bars start filling, before any
-- stamp.
function Parts.EarlierAt(replay: Types.TReplay): number
	return replay.FillAt
end

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a later
-- gesture works none of the open out again.
function Parts.Elapsed(state: Types.TOrdersState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), ScreenMotion.Timing.SETTLED)
	end)
end

-- How transparent a piece is: its fade in after `delay` (away at once, gentle onto the mark), an even fade out.
function Parts.Faded(state: Types.TOrdersState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

return Parts
