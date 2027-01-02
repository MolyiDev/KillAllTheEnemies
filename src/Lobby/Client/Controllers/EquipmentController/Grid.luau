--!nonstrict
-- EQUIPMENT's grid (his left panel, Item Grid Container): a tab a filter (every slot, then each) under his pink slab,
-- each a mark rather than a word (five words do not fit the row; the slots under the stage keep theirs), ITEMS with how
-- many are owned, and each piece's card with its own model on it: dim with a lock until it is got, closed brackets round
-- the one picked, the green tick on the ones worn. A filter's cards are dealt in when the page comes up, when its tab is
-- picked and when a filter is, and shrink away as another is. A filter longer than the panel scrolls
-- (Scrollbar.Window). Not drawn on COSMETICS: the locker has its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
-- How far past the panel its fade's CanvasGroup reaches: its glow and its brackets at a press.
local FADE_MARGIN = 40
local Palette = Theme.Palette
local Progress = Motion.Progress

-- His drawn rects in px at 1080, from the panel's top left (his panel is the classes list's).
local Layout = table.freeze({
	PANEL = Vector2.new(40, 190),
	SIZE = Vector2.new(520, 850),
	BRACKET_LENGTH = 24,
	-- The filter tabs: five 77 wide and 22 apart over the panel's span (his four 92 and 8): a Take tab's brackets reach
	-- 12 px out under a press. The slab under the picked one is a px bigger all round. TAB_MARK is a mark's longest side.
	TAB_LEFTS = { 23, 122, 221, 320, 419 },
	TAB_TOP = 24,
	TAB_SIZE = Vector2.new(77, 47),
	TAB_BRACKET_LENGTH = 12,
	TAB_MARK = 30,
	TAB_NOTICE = 26,
	-- ITEMS, a panel's title (Heading): the title row's left and middle, the count's right and middle, the rule.
	HEADER = Vector2.new(24, 110),
	COUNT = Vector2.new(498, 112),
	RULE = Vector2.new(24, 136),
	RULE_WIDTH = 472,
	-- The cards scroll in a window under the rule (Scrollbar.Window); the cards' tops are in its canvas's y.
	WINDOW_Y = 142,
	-- The cards: 24 apart across and 25 down, every grid's spacing, 24 in from the panel's left and
	-- Scrollbar.Room.CONTENT_FROM_RIGHT in from its right, room for the bar (his 120 wide, 16 apart, made 135 in the
	-- wider panel). The first row stands 24 under the rule.
	CARD_XS = { 24, 183, 342 },
	CARD_TOP = 18,
	CARD = Vector2.new(135, 176),
	ROW_STEP = 201,
	-- The picture's box inside a card.
	PICTURE_BOX = 116,
})
-- The top right badge's middle on a card: the lock, or the tick on a piece worn.
local CORNER = ItemCard.TopRight(Layout.CARD.X)
-- The first and last columns' middles, which Scrollbar.Spread moves the cards between.
local FIRST_MIDDLE = Layout.CARD_XS[1] + Layout.CARD.X / 2
local LAST_MIDDLE = Layout.CARD_XS[#Layout.CARD_XS] + Layout.CARD.X / 2
-- Every look's name (a piece's among them) at one size, the biggest that fits the longest (ItemCard.TitleFit): measured
-- once, as the grid is first built, over the locker's names too, so a piece's card reads as its look's does there.
local titleMax: (() -> number)? = nil

local function titleSize(): () -> number
	if titleMax then return titleMax end
	local names = {}
	for _, look in EquipmentCore.Looks do
		table.insert(names, string.upper(look.Name))
	end
	local fitted = ItemCard.TitleFit(names, Layout.CARD)
	titleMax = fitted
	return fitted
end

local Timing = table.freeze({
	-- The cards grow onto their places as every screen's do, one diagonal wave from the grid's top left corner
	-- (ScreenMotion.Deal), as the page comes up and as a filter is picked.
	COLUMNS = 3,
	DEAL = ScreenMotion.Timing.DEAL,
	-- The filter tabs grow in along their row, the wave's own pace, and ITEMS, a title, slides in from the left and fades
	-- a beat after the first (ScreenMotion.Title), its rule drawing out behind it.
	TAB_STAGGER = ScreenMotion.Timing.DEAL_STAGGER,
	HEADER = 0.06,
	-- A filter picked: the old cards shrink away first; the slab glides on a spring that carries a little past.
	SWEEP = 0.12,
	PICK_PERIOD = 0.3,
	PICK_DAMPING = 0.72,
	-- A piece put on: its card pops and flashes, and its tick is struck in from big.
	POP_PERIOD = 0.26,
	POP_DAMPING = 0.58,
	POP = 0.12,
	FLASH = 0.4,
	RING = 0.5,
	TICK_FROM = 1.8,
	TICK = 0.32,
	-- A card the hand is on that refuses (not owned): the lock shakes this many px for this long.
	SHAKE = 6,
	SHAKE_SECONDS = 0.3,
})

local FILTERS = Parts.FILTERS
local FILTER_MARKS = table.clone(Parts.SLOT_GLYPHS)
FILTER_MARKS.All = EIcons.Grid
table.freeze(FILTER_MARKS)

local Grid = {}

-- The cards under filter `filter`: every piece, or one slot's. One switched off live only for a player who owns it (its
-- slab then says it is unavailable), and so one whose bundle is not made yet. Reads vide sources.
local function itemsOf(state: Types.TEquipmentState, filter: Types.TFilter): { any }
	local items = {}
	for _, item in if filter == "All" then EquipmentCore.All else EquipmentCore.BySlot[filter] or {} do
		if Parts.IsOwned(state, item.Id, false) or not (Parts.IsOff(item) or Parts.IsHeldBack(item)) then
			table.insert(items, item)
		end
	end

	return items
end

-- One filter tab: his dark plate, its brackets closed while it is picked, and its mark over the slab, lavender and
-- white while picked (the mark is white plastic, so ImageColor3 is its colour). The pad's selection walking onto it
-- picks it, as it picks a piece. Returns its pieces and its hand's scale, for the slab lying on it.
local function tab(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	index: number
): ({ Instance }, () -> number)
	local filter = FILTERS[index]
	local isPicked = derive(function(): boolean
		return state.Filter() == filter
	end)
	local hand = Hand.React("Take", function(): boolean
		return not isPicked()
	end)
	local picked = Hand.Spring(function(): number
		return if isPicked() then 1 else 0
	end, Timing.PICK_PERIOD)
	local landed = Parts.Landing(state, Timing.TAB_STAGGER * index)
	-- Grown onto its place as the page comes up, one after another.
	local dealt = Parts.Dealt(state, Timing.TAB_STAGGER * (index - 1), Timing.DEAL)
	local grown = function(): number
		return Motion.Decelerate(dealt()) * hand.Scale()
	end
	local size = Layout.TAB_SIZE
	local position = UDim2.fromOffset(Layout.TAB_LEFTS[index] + size.X / 2, Layout.TAB_TOP + size.Y / 2)

	-- A white mark lettered as a letter, lavender warming to the picked slab's pink, as a tab's word does.
	local mark = Lettered.Picture({
		Name = `{filter}Mark`,
		Picture = FILTER_MARKS[filter],
		Longest = Layout.TAB_MARK,
		LetterSize = Layout.TAB_MARK,
		Weight = Lettered.GLYPH_WEIGHT,
		Color = function()
			return Palette.Lavender:Lerp(Palette.Pink, math.clamp(picked(), 0, 1))
		end,
		IsLetter = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		ZIndex = 6,
		create("UIScale")({ Scale = grown }),
	})

	local button = Components.Button({
		Name = `{filter}Tab`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if isPicked() then return end
			hand.Commit()
			actions.Filter(filter)
		end,
		-- Beside the hand's own SelectionGained (its light), not over it.
		vide.action(function(instance: Instance)
			(instance :: GuiButton).SelectionGained:Connect(function()
				if isPicked() then return end
				actions.Filter(filter)
			end)
		end),
		hand.Events,
		create("UIScale")({ Scale = grown }),
		Components.DarkPlate({
			Glow = function()
				return Color3.new():Lerp(Palette.Pink, hand.Light())
			end,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, landed), 3),
			create("Frame")({
				Name = "BracketsHolder",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Components.Brackets(hand.Rise, function()
					return 0.6 - 0.3 * hand.Light()
				end, Layout.TAB_BRACKET_LENGTH, isPicked),
			}),
		}),
	}) :: TextButton

	-- A piece won and not shown yet is under it. Never on ALL, which shows every one.
	local notice = if filter == "All"
		then nil
		else Notice.Build({
			Kind = "New",
			Size = Layout.TAB_NOTICE,
			IsShown = function(): boolean
				return not isPicked()
					and dealt() >= 1
					and Parts.HasUnseen(state, function(look): boolean
						return look.Piece ~= nil and look.Piece.Slot == filter
					end)
			end,
		}, {
			-- On its top right corner, as a page tab's.
			Position = UDim2.fromOffset(Layout.TAB_LEFTS[index] + size.X + 2, Layout.TAB_TOP + 5),
			ZIndex = 7,
		})

	return { button, mark, notice }, hand.Scale
end

-- The tab row, in a container of its own: the pad walks it with the cards (LobbyController's List).
local function tabs(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	local pieces, scales = {}, {}
	for index in FILTERS do
		local own, scale = tab(state, actions, index)
		table.move(own, 1, #own, #pieces + 1, pieces)
		scales[index] = scale
	end
	local pickedIndex = function(): number
		return table.find(FILTERS, state.Filter()) or 1
	end
	local x = Hand.Spring(function(): number
		return Layout.TAB_LEFTS[pickedIndex()]
	end, Timing.PICK_PERIOD, Timing.PICK_DAMPING)
	local size = Layout.TAB_SIZE

	-- No brackets of its own: the plate's, under it, answer the hand (UI.md).
	table.insert(
		pieces,
		Components.Slab({ Kind = "Pink" }, {
			Name = "Glider",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(math.round(x() + size.X / 2), Layout.TAB_TOP + size.Y / 2)
			end,
			Size = UDim2.fromOffset(size.X + 2, size.Y + 2),
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return scales[pickedIndex()]()
				end,
			}),
		})
	)

	return create("Frame")({
		Name = "Filters",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		pieces,
	})
end

-- One piece's card at grid place `order`, grown in by `dealt`.
local function card(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	item,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local rarity = Parts.RARITIES[item.Rarity]
	local accent = rarity.Accent
	local hand = Hand.React("Take")
	-- A double press does what the slab does: puts it on, or takes it off when it is on.
	local isDoubled = Hand.Doubled()
	local column = (order - 1) % Timing.COLUMNS + 1
	local row = (order - 1) // Timing.COLUMNS
	local isOwned = derive(function(): boolean
		return Parts.IsOwned(state, item.Id, false)
	end)
	local isWorn = derive(function(): boolean
		return Parts.IsWorn(state, item.Id, item.Slot)
	end)
	local isSelected = derive(function(): boolean
		return state.Selected() == item.Id
	end)
	-- Whether the last answer put this one on.
	local isPut = derive(function(): boolean
		return state.ChangedItem() == item.Id and state.Change() == "Equip"
	end)
	-- 0 to 1 from the moment it is put on, its badge struck in; 1 otherwise.
	local putOn = derive(function(): number
		if not isPut() then return 1 end
		return Progress(state.Now(), state.ChangedAt(), Timing.TICK)
	end)
	local flash = derive(function(): number
		if not isPut() then return 0 end
		return Motion.Fade(state.Now(), state.ChangedAt(), Timing.FLASH)
	end)
	-- One ring off the card as it is put on.
	local ring = derive(function(): number
		if not isPut() then return 1 end
		return Progress(state.Now(), state.ChangedAt(), Timing.RING)
	end)
	local pop, strikePop = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	-- Struck once it is put on, on the answer's stamp: never as the page is built.
	vide.effect(function()
		local at = state.ChangedAt()
		vide.untrack(function()
			if isPut() and UiClock.Now() - at < Timing.TICK then strikePop(Timing.POP) end
		end)
	end)
	-- The lock shakes its head when a press on this picked one is refused.
	local shake = derive(function(): number
		if not isSelected() or isOwned() then return 0 end
		local at = state.RefusedAt()
		return math.round(Timing.SHAKE * Motion.Shake(Progress(state.Now(), at, Timing.SHAKE_SECONDS), at))
	end)
	local tint = derive(function(): Color3
		return if isOwned() then Palette.White else Parts.LOCKED_TINT
	end)

	return ItemCard.Build({
		Name = item.Name,
		Size = Layout.CARD,
		-- Spread into the bar's room while the page fits its window (Scrollbar.Spread).
		Position = function()
			local x = Scrollbar.Spread(Layout.CARD_XS[column] + Layout.CARD.X / 2, FIRST_MIDDLE, LAST_MIDDLE, room())
			return UDim2.fromOffset(x, Layout.CARD_TOP + row * Layout.ROW_STEP + Layout.CARD.Y / 2)
		end,
		Hand = hand,
		Accent = accent,
		Title = string.upper(item.Name),
		-- One size for every name (ItemCard.TitleFit).
		TitleMax = titleSize(),
		Lit = function(): number
			return if isOwned() then 1 else 0
		end,
		IsSelected = isSelected,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		-- The light crosses it as it is dealt.
		Sheen = dealt,
		Pop = pop,
		Flash = flash,
		Ring = ring,
		Picture = Parts.Picture(function()
			return item.Id
		end, {
			-- A piece's card is its own look's (a piece's Id is its look's), painted as it is worn.
			Paint = Parts.PaintOf(function()
				return item.Id
			end, function(lookId: number)
				return state.Saved().Paints[lookId]
			end),
			Tint = tint,
			Transparency = function()
				return if isOwned() then 0 else Parts.LOCKED_TRANSPARENCY
			end,
		}, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.PICTURE_BOX, Layout.PICTURE_BOX),
		}),
		Children = {
			Parts.Badge("Lock", ItemCard.BADGE, {
				Name = "Lock",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(CORNER.X + shake(), CORNER.Y)
				end,
				Visible = function()
					return not isOwned()
				end,
				ZIndex = 6,
			}),
			Parts.NewRibbon(function(): boolean
				return isOwned() and Parts.IsNew(state, item.Id) and dealt() >= 1
			end),
			-- Struck in from big as it is put on.
			Parts.Badge("Check", ItemCard.BADGE, {
				Name = "Worn",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(CORNER.X, CORNER.Y),
				Visible = isWorn,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 + (Timing.TICK_FROM - 1) * (1 - Motion.Decelerate(putOn()))
					end,
				}),
			}),
		},
		Activated = function()
			actions.Select(item.Id)
			if isDoubled() then actions.Press() end
		end,
		OnSelected = function()
			actions.Select(item.Id)
		end,
	})
end

-- One filter's cards in their window, for vide.switch: grown in when the filter comes up and shrunk away when another
-- does. `shown` is the page's fade, which the scrollbar follows, and `windowHeight` the window's.
local function page(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	filter: Types.TFilter,
	present: () -> boolean,
	shown: () -> number,
	windowHeight: () -> number
)
	local builtAt = UiClock.Now()
	actions.Stir(ScreenMotion.Timing.DEAL_DELAY + Timing.DEAL * 3)
	local window: ScrollingFrame? = nil
	local isSeen = Scrollbar.Seen(
		function()
			return window
		end,
		windowHeight,
		function()
			return Parts.DealtAt(state)
		end
	)
	-- `isGated`: a card out of the window as it comes in stands at 1 and reads no clock (not the scrollbar's).
	local function dealt(order: number, isGated: boolean): () -> number
		local delay = ScreenMotion.Deal(0, (order - 1) // Timing.COLUMNS + 1, (order - 1) % Timing.COLUMNS + 1)
		local top = Layout.CARD_TOP + (order - 1) // Timing.COLUMNS * Layout.ROW_STEP
		return derive(function(): number
			if isGated and not isSeen(top, top + Layout.CARD.Y) then return 1 end
			if not present() then
				return 1 - Motion.Accelerate(Progress(state.Now(), state.FilterAt(), Timing.SWEEP))
			end
			if not state.IsShown() then return 1 end
			-- A filter picked deals once the old cards are swept: the wave's own lead is taken off that start.
			local from = math.max(Parts.DealtAt(state), builtAt + Timing.SWEEP - ScreenMotion.Timing.DEAL_DELAY)
			return Progress(state.Now(), from, Timing.DEAL, delay)
		end)
	end

	local items = vide.untrack(function()
		return itemsOf(state, filter)
	end)
	local room = source(1)
	local cards = table.create(#items)
	for order, item in items do
		cards[order] = vide.show(Kept.InTurn(present), function(): Instance
			return card(state, actions, item, order, dealt(order, true), room)
		end)
	end

	local rows = math.max(1, math.ceil(#items / Timing.COLUMNS))
	local firstDealt = dealt(1, false)
	local frame, scroller = Scrollbar.Window({
		Name = filter,
		Width = Layout.SIZE.X,
		Top = Layout.WINDOW_Y,
		Height = windowHeight,
		Canvas = Layout.CARD_TOP + (rows - 1) * Layout.ROW_STEP + Layout.CARD.Y + Scrollbar.Room.UNDER,
		-- Drawn out once the page's first card has landed, and gone with the cards as another page is picked.
		Shown = function(): number
			return shown() * firstDealt()
		end,
		Room = room,
	}, cards)
	window = scroller
	-- Destroyed after vide has unparented it: vide unparents a branch's instances after its cleanup, and a destroyed
	-- instance's Parent is locked.
	vide.cleanup(function()
		task.defer(frame.Destroy, frame)
	end)

	return frame, Timing.SWEEP + 0.02
end

-- How many of the filter's pieces are owned, out of how many.
local function countText(state: Types.TEquipmentState): () -> string
	return function(): string
		local items = itemsOf(state, state.Filter())
		local count = 0
		for _, item in items do
			if Parts.IsOwned(state, item.Id, false) then
				count += 1
			end
		end
		return Translate.F("{count} / {total} OWNED", { count = count, total = #items })
	end
end

function Grid.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	local headerIn = Parts.Dealt(state, Timing.HEADER, ScreenMotion.Timing.FADE)
	local headerSlid = Parts.Dealt(state, Timing.HEADER, ScreenMotion.Timing.TITLE)
	local ruleDrawn = Parts.Dealt(state, Timing.HEADER + ScreenMotion.Timing.RULE_LAG, ScreenMotion.Timing.RULE)
	local headerSlide = function(): number
		return -math.round(ScreenMotion.Timing.TITLE_SLIDE * (1 - Motion.Decelerate(headerSlid())))
	end
	local headerShown = function(): number
		return Motion.Out(headerIn())
	end
	local landed = Parts.Landing(state, 0)

	-- Raised to just under the top bar, its bottom staying put: everything on it rides up with the top, and the window
	-- of cards grows with it.
	local lift = panelTop.Lift(Layout.PANEL.Y)
	local windowHeight = function(): number
		return Layout.SIZE.Y + lift() - Layout.WINDOW_Y - Scrollbar.Room.BOTTOM
	end
	local shown = Parts.Shown(state)

	-- One page a filter.
	local pages = {}
	for _, filter in FILTERS do
		pages[filter] = function(present)
			return page(state, actions, filter, present, shown, windowHeight)
		end
	end
	local arePanelsUp = Parts.ArePanelsUp(state)

	-- Faded and dropped as its page tab comes and goes (Parts.ModeShown).
	local fade, drop = Parts.ModeShown(state, "Equipment")

	return create("Frame")({
		Name = "Grid",
		BackgroundTransparency = 1,
		Visible = function()
			return arePanelsUp() and fade() > 0
		end,
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X - pageSpread.Spread(), Layout.PANEL.Y - lift() + drop())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
		end,
		ZIndex = 2,
		Parts.FadeGroup(fade, FADE_MARGIN, {
			Components.Panel({
				Tall = true,
				Brackets = true,
				BracketLength = Layout.BRACKET_LENGTH,
			}, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				-- Stops a press here going through to the classes page under it or to the dim.
				create("ImageButton")({
					Name = "Sink",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ImageTransparency = 1,
					Selectable = false,
					ZIndex = 0,
				}),
				Components.Sheen(landed, 3),
				tabs(state, actions),
				Heading.Title("Panel", {
					Text = "ITEMS",
					Glyph = EIcons.UpgradeArmor,
					Slide = headerSlide,
					Shown = headerShown,
				}, {
					Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
				}),
				Heading.Info({
					Text = countText(state),
					Slide = headerSlide,
					Shown = headerShown,
				}, {
					Position = UDim2.fromOffset(Layout.COUNT.X, Layout.COUNT.Y),
				}),
				Heading.Rule({
					Width = Layout.RULE_WIDTH,
					Drawn = function()
						return Motion.Decelerate(ruleDrawn())
					end,
					Scale = panelTop.Scale,
				}, {
					Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
					ZIndex = 4,
				}),
				create("Frame")({
					Name = "Cards",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 3,
					vide.switch(state.Filter)(pages),
				}),
			}),
		}),
	})
end

return Grid
