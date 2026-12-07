--!nonstrict
-- The equipment grid (his left panel, Item Grid Container): a tab a filter (every slot, then each) under his pink slab,
-- each a mark rather than a word (five or six words do not fit the row; the slots under the stage keep theirs), a title
-- with how many are owned, and each card with its own model on it: dim with a lock until it is got, closed brackets
-- round the one picked. On EQUIPMENT the cards are the pieces (ITEMS), the green tick on the ones worn; on COSMETICS
-- they are the looks (every piece's own and every cosmetic), the violet hanger on each slot's look. A filter's cards
-- are dealt in when the page comes up, when its tab is picked and when a filter is, and shrink away as another is. A
-- filter longer than the panel scrolls (Scrollbar.Window). Painting a look (COLORS), the tabs give way to RANDOM and
-- RESET, the title says COLORS and the colour slot painted, and the cards are the swatches (ORIGINAL, the slot's own
-- colour, then ColorsCore's), four across, each a gloss chip of its colour on a nameless card in that colour, closed
-- brackets on the slot's pick and the lock on every one but ORIGINAL until the pass is held. A pick pops, flashes and
-- rings its card (the look is painted at once); the pass arriving takes the locks off in the grid's diagonal wave.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- His drawn rects in px at 1080, from the panel's top left (his panel is the classes list's).
local Layout = table.freeze({
	PANEL = Vector2.new(40, 190),
	SIZE = Vector2.new(520, 850),
	BRACKET_LENGTH = 24,
	-- The filter tabs: on EQUIPMENT five 77 wide and 22 apart over the panel's span (his four 92 and 8), on COSMETICS
	-- six (the Aura's too) 62 wide and 20 apart over the same span: a Take tab's brackets reach 12 px out under a press.
	-- The slab under the picked one is a px bigger all round. TAB_MARK is a mark's longest side.
	TAB_LEFTS = table.freeze({
		Equipment = { 23, 122, 221, 320, 419 },
		Cosmetics = { 23, 105, 187, 269, 351, 433 },
	}),
	TAB_TOP = 24,
	TAB_SIZE = table.freeze({
		Equipment = Vector2.new(77, 47),
		Cosmetics = Vector2.new(62, 47),
	}),
	TAB_BRACKET_LENGTH = 12,
	TAB_MARK = 30,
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
	-- Painting: RANDOM and RESET in the tabs' place (TRY | SHOW's look, 22 apart: under a press an Operate button 225
	-- wide reaches 14 px out), and the swatch cards, compact with a bare band (the name written out on the info panel's
	-- rows), four across 22 apart and 25 down (a Take card 97 wide reaches 13 px out at a press), the chip of colour in
	-- the room over the band.
	TOOL_LEFTS = { 24, 271 },
	TOOL_TOP = 20,
	TOOL_SIZE = Vector2.new(225, 56),
	TOOL_GLYPH = 30,
	TOOL_TEXT = 25,
	TOOL_GAP = 10,
	SWATCH_XS = { 24, 143, 262, 381 },
	SWATCH = Vector2.new(97, 118),
	SWATCH_ROW_STEP = 143,
	CHIP = 54,
	CHIP_MARK = 26,
})
-- The top right badge's middle on a card: the lock, or the tick on a piece worn.
local CORNER = ItemCard.TopRight(Layout.CARD.X)
-- The first and last columns' middles, which Scrollbar.Spread moves the cards between.
local FIRST_MIDDLE = Layout.CARD_XS[1] + Layout.CARD.X / 2
local LAST_MIDDLE = Layout.CARD_XS[#Layout.CARD_XS] + Layout.CARD.X / 2
-- Every piece's and look's name at one size, the biggest that fits the longest (ItemCard.TitleFit): measured once, as
-- the grid is first built.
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
	-- The swatches four across; the pass arriving: each lock swells this much and fades over LOCK_OFF, a card a step of
	-- the deal's wave after the one before, its card flashing as its lock goes.
	SWATCH_COLUMNS = 4,
	LOCK_OFF = 0.32,
	LOCK_SWELL = 0.7,
	UNLOCK_STEP = 0.045,
	UNLOCK_FLASH = 0.45,
})

local FILTERS = Parts.FILTERS
local FILTER_MARKS = table.clone(Parts.SLOT_GLYPHS)
FILTER_MARKS.All = EIcons.Grid
table.freeze(FILTER_MARKS)

local Grid = {}

-- The top right badge's middle on a swatch card: its lock.
local CORNER_SWATCH = ItemCard.TopRight(Layout.SWATCH.X)
-- The swatch cards' first and last columns' middles, for Scrollbar.Spread.
local SWATCH_FIRST = Layout.SWATCH_XS[1] + Layout.SWATCH.X / 2
local SWATCH_LAST = Layout.SWATCH_XS[#Layout.SWATCH_XS] + Layout.SWATCH.X / 2

-- The cards of tab `mode` under filter `filter`: pieces, or looks.
local function itemsOf(mode: Types.TMode, filter: Types.TFilter): { any }
	if mode == "Cosmetics" then
		return if filter == "All" then EquipmentCore.Looks else EquipmentCore.LooksBySlot[filter]
	end
	return if filter == "All" then EquipmentCore.All else EquipmentCore.BySlot[filter] or {}
end

-- Where the tab of `filter` stands on the page's tab now (its left), and its size; nil where it has none (the Aura on
-- EQUIPMENT). Reads a vide source.
local function tabPlace(state: Types.TEquipmentState, filter: Types.TFilter): (number?, Vector2)
	local mode = state.Mode()
	local index = table.find(Parts.FILTERS_OF[mode], filter)
	return if index then Layout.TAB_LEFTS[mode][index] else nil, Layout.TAB_SIZE[mode]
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
	-- Grown onto its place as the page comes up, one after another, and again as painting is left.
	local dealt = Parts.Dealt(state, Timing.TAB_STAGGER * (index - 1), Timing.DEAL, state.PaintingAt)
	local grown = function(): number
		return Motion.Decelerate(dealt()) * hand.Scale()
	end
	-- Stood again as the page's tab changes, which deals the row in again: never seen to move.
	local position = function(): UDim2
		local left, size = tabPlace(state, filter)
		return UDim2.fromOffset((left or 0) + size.X / 2, Layout.TAB_TOP + size.Y / 2)
	end
	local isOnTab = function(): boolean
		return (tabPlace(state, filter)) ~= nil
	end

	local mark = Components.Picture(FILTER_MARKS[filter], {
		Name = `{filter}Mark`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = Components.PictureBox(Layout.TAB_MARK),
		ImageColor3 = function()
			return Palette.Lavender:Lerp(Palette.White, math.clamp(picked(), 0, 1))
		end,
		Visible = isOnTab,
		ZIndex = 6,
		create("UIScale")({ Scale = grown }),
	})

	local button = Components.Button({
		Name = `{filter}Tab`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = function()
			local _, size = tabPlace(state, filter)
			return UDim2.fromOffset(size.X, size.Y)
		end,
		BackgroundTransparency = 1,
		Visible = isOnTab,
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

	return { button, mark }, hand.Scale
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
		return (tabPlace(state, state.Filter())) or Layout.TAB_LEFTS[state.Mode()][1]
	end, Timing.PICK_PERIOD, Timing.PICK_DAMPING)

	-- No brackets of its own: the plate's, under it, answer the hand (UI.md).
	table.insert(
		pieces,
		Components.Slab({ Kind = "Pink", Marks = true }, {
			Name = "Glider",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local size = Layout.TAB_SIZE[state.Mode()]
				return UDim2.fromOffset(math.round(x() + size.X / 2), Layout.TAB_TOP + size.Y / 2)
			end,
			Size = function()
				local size = Layout.TAB_SIZE[state.Mode()]
				return UDim2.fromOffset(size.X + 2, size.Y + 2)
			end,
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
		Visible = function()
			return not state.IsPainting()
		end,
		ZIndex = 4,
		pieces,
	})
end

-- RANDOM or RESET (`index` 1 or 2) over the swatches, TRY | SHOW's dark plate with its picture and word.
local function tool(state: Types.TEquipmentState, actions: Types.TEquipmentActions, index: number): TextButton
	local isRandom = index == 1
	local hand = Hand.React("Operate")
	local dealt = Parts.Dealt(state, Timing.TAB_STAGGER * (index - 1), Timing.DEAL, state.PaintingAt)
	local landed = Parts.Landing(state, Timing.TAB_STAGGER * index)
	-- RANDOM's die rolls while its roll turns; RESET's arrow turns back once as it is pressed.
	local spun = derive(function(): number
		if isRandom then
			local roll = state.Roll()
			if not roll then return 0 end
			local last = roll.Steps[#roll.Steps].At
			return 360 * 2 * Motion.Decelerate(Progress(state.Now(), roll.At, last - roll.At))
		end
		local stroke = state.Stroke()
		if not stroke or stroke.Kind ~= "Reset" then return 0 end
		return -360 * Motion.Decelerate(Progress(state.Now(), stroke.At, 0.45))
	end)
	local size = Layout.TOOL_SIZE

	local button = Components.Button({
		Name = if isRandom then "Random" else "Reset",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.TOOL_LEFTS[index] + size.X / 2, Layout.TOOL_TOP + size.Y / 2),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			if isRandom then
				actions.Randomize()
			else
				actions.ResetPaint()
			end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt()) * hand.Scale()
			end,
		}),
		Components.DarkPlate({
			Glow = function()
				return Color3.new():Lerp(Palette.Pink, hand.Light())
			end,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
			Brackets = hand.Rise,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, landed), 3),
			create("Frame")({
				Name = "Words",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, Layout.TOOL_GAP),
				}),
				create("Frame")({
					LayoutOrder = 1,
					Size = Components.PictureBox(Layout.TOOL_GLYPH),
					BackgroundTransparency = 1,
					ZIndex = 4,
					Components.Picture(if isRandom then EIcons.Dice else EIcons.Replay, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						Rotation = spun,
						ZIndex = 4,
						create("UIScale")({
							Scale = function()
								return 1 + 0.08 * hand.Rise()
							end,
						}),
					}),
				}),
				Components.Tracked(if isRandom then "RANDOM" else "RESET", Layout.TOOL_TEXT, 2, Font.Display, {
					LayoutOrder = 2,
					ZIndex = 4,
				}),
			}),
		}),
	}) :: TextButton

	return button
end

-- RANDOM and RESET, in a container of their own: the pad walks them with the swatches (LobbyController's List).
local function tools(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	return create("Frame")({
		Name = "PaintTools",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = state.IsPainting,
		ZIndex = 4,
		tool(state, actions, 1),
		tool(state, actions, 2),
	})
end

-- One piece's (EQUIPMENT) or look's (COSMETICS) card at grid place `order`, grown in by `dealt`.
local function card(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	mode: Types.TMode,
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
	local isLooks = mode == "Cosmetics"
	-- What putting it on is called in an answer, and the badge it is struck in with.
	local putChange = if isLooks then "Cosmetic" else "Equip"
	local isOwned = derive(function(): boolean
		return Parts.IsOwned(state, item.Id, isLooks)
	end)
	local isWorn = derive(function(): boolean
		return Parts.IsWorn(state, item.Id, item.Slot, isLooks)
	end)
	local isSelected = derive(function(): boolean
		return (if isLooks then state.SelectedLook() else state.Selected()) == item.Id
	end)
	-- Whether the last answer put this one on.
	local isPut = derive(function(): boolean
		return state.ChangedItem() == item.Id and state.Change() == putChange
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
			-- A piece's card is its own look's (a piece's Id is its look's), painted as it is saved.
			Paint = Parts.PaintOf(function()
				return item.Id
			end, function(lookId: number): { number }
				return Parts.SavedPaint(state, lookId)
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
			-- Struck in from big as it is put on: the tick on a piece worn, the hanger on a slot's look.
			Parts.Badge(if isLooks then "Cosmetic" else "Check", ItemCard.BADGE, {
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
	mode: Types.TMode,
	filter: Types.TFilter,
	present: () -> boolean,
	shown: () -> number,
	windowHeight: () -> number
)
	local builtAt = UiClock.Now()
	actions.Stir(ScreenMotion.Timing.DEAL_DELAY + Timing.DEAL * 3)
	local function dealt(order: number): () -> number
		local delay = ScreenMotion.Deal(0, (order - 1) // Timing.COLUMNS + 1, (order - 1) % Timing.COLUMNS + 1)
		return derive(function(): number
			if not present() then
				local sweptAt = math.max(state.FilterAt(), state.PaintingAt())
				return 1 - Motion.Accelerate(Progress(state.Now(), sweptAt, Timing.SWEEP))
			end
			if not state.IsShown() then return 1 end
			-- A filter picked deals once the old cards are swept: the wave's own lead is taken off that start.
			local from = math.max(Parts.DealtAt(state), builtAt + Timing.SWEEP - ScreenMotion.Timing.DEAL_DELAY)
			return Progress(state.Now(), from, Timing.DEAL, delay)
		end)
	end

	local items = itemsOf(mode, filter)
	local room = source(1)
	local cards = table.create(#items)
	for order, item in items do
		cards[order] = card(state, actions, mode, item, order, dealt(order), room)
	end

	local rows = math.max(1, math.ceil(#items / Timing.COLUMNS))
	local firstDealt = dealt(1)
	local frame = Scrollbar.Window({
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
	-- Destroyed after vide has unparented it: vide unparents a branch's instances after its cleanup, and a destroyed
	-- instance's Parent is locked.
	vide.cleanup(function()
		task.defer(frame.Destroy, frame)
	end)

	return frame, Timing.SWEEP + 0.02
end

-- One swatch's card (ColorsCore's wire id, ORIGINAL the slot's own colour) at grid place `order`, grown in by `dealt`.
local function swatchCard(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	swatch: number,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local hand = Hand.React("Take")
	local column = (order - 1) % Timing.SWATCH_COLUMNS + 1
	local row = (order - 1) // Timing.SWATCH_COLUMNS
	local isOwn = swatch == ColorsCore.ORIGINAL
	local color = derive(function(): Color3
		local look = Parts.PaintedLook(state)
		if look and Parts.CanPaint(look) then return Parts.SwatchColor(look, state.PaintSlot(), swatch) end
		local found = ColorsCore.SWATCHES[swatch]
		return if found then found.Color else Palette.Grey
	end)
	local isSelected = derive(function(): boolean
		return Parts.ShownPicks(state)[state.PaintSlot()] == swatch
	end)
	local isLocked = derive(function(): boolean
		return not isOwn and not state.HasPass()
	end)
	-- The last throw was this card's pick.
	local isThrown = derive(function(): boolean
		local stroke = state.Stroke()
		return stroke ~= nil and stroke.Kind == "Pick" and stroke.Swatch == swatch
	end)
	local thrownAt = function(): number
		local stroke = state.Stroke()
		return if stroke then stroke.At else -math.huge
	end
	-- The pass arriving reaches this card a step of the diagonal wave after the first.
	local unlockAt = derive(function(): number
		return state.UnlockedAt() + Timing.UNLOCK_STEP * (row + column - 1)
	end)
	local lockOff = derive(function(): number
		if isOwn then return 1 end
		local now, at = state.Now(), unlockAt()
		if now < at then return 0 end
		return Progress(now, at, Timing.LOCK_OFF)
	end)
	local flash = derive(function(): number
		local now = state.Now()
		local picked = if isThrown() then Motion.Fade(now, thrownAt(), Timing.FLASH) else 0
		local unlocked = if not isOwn and now >= unlockAt()
			then Timing.UNLOCK_FLASH * Motion.Fade(now, unlockAt(), Timing.FLASH)
			else 0
		return math.max(picked, unlocked)
	end)
	local ring = derive(function(): number
		local now = state.Now()
		-- The locks coming off throw none: a ring off every card at once crossed into a net.
		if isThrown() and now - thrownAt() < Timing.RING then return Progress(now, thrownAt(), Timing.RING) end
		return 1
	end)
	local pop, strikePop = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	-- Struck on the pick's stamp, and as its lock comes off: never as the page is built.
	vide.effect(function()
		local at = thrownAt()
		vide.untrack(function()
			if isThrown() and UiClock.Now() - at < Timing.TICK then strikePop(Timing.POP) end
		end)
	end)
	-- The chip: a gloss sample of the colour, made again only when the colour changes (ORIGINAL's, a slot picked).
	local chip = derive(function()
		local face = color()
		return vide.untrack(function()
			return Components.FlatSlab({ Face = face, Marks = false }, {
				Name = "Chip",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(Layout.CHIP, Layout.CHIP),
			})
		end)
	end)

	local built = ItemCard.Build({
		Name = `Swatch{swatch}`,
		Size = Layout.SWATCH,
		Position = function()
			local x =
				Scrollbar.Spread(Layout.SWATCH_XS[column] + Layout.SWATCH.X / 2, SWATCH_FIRST, SWATCH_LAST, room())
			return UDim2.fromOffset(x, Layout.CARD_TOP + row * Layout.SWATCH_ROW_STEP + Layout.SWATCH.Y / 2)
		end,
		Hand = hand,
		Accent = color,
		-- No name: four across, a name fits only far under the phone's smallest words. The colour is what the card
		-- says; its name is written out on the info panel's row as it is picked.
		Title = "",
		IsCompact = true,
		IsSelected = isSelected,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		Sheen = dealt,
		Pop = pop,
		Flash = flash,
		Ring = ring,
		Picture = create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.CHIP, Layout.CHIP),
			BackgroundTransparency = 1,
			chip,
			-- ORIGINAL says it gives the slot its own colour back.
			if isOwn
				then Components.Picture(EIcons.Replay, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Components.PictureBox(Layout.CHIP_MARK),
					ZIndex = 6,
				})
				else nil,
		}),
		Children = {
			-- One piece fading as a whole as it comes off.
			create("CanvasGroup")({
				Name = "Lock",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(CORNER_SWATCH.X, CORNER_SWATCH.Y),
				Size = UDim2.fromOffset(ItemCard.BADGE + 4, ItemCard.BADGE + 4),
				BackgroundTransparency = 1,
				Visible = function()
					return isLocked() or lockOff() < 1
				end,
				GroupTransparency = function()
					return if isLocked() then 0 else Motion.Accelerate(lockOff())
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return if isLocked() then 1 else 1 + Timing.LOCK_SWELL * Motion.Out(lockOff())
					end,
				}),
				Parts.Badge("Lock", ItemCard.BADGE, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				}),
			}),
		},
		Activated = function()
			actions.PickSwatch(swatch)
		end,
	})
	return built
end

-- The swatches in their window, for vide.switch as the grid's page while painting: dealt in as painting starts and
-- shrunk away as it ends. In a frame of their own: a pad's A on one is its own press, never the slab's.
local function swatchPage(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	present: () -> boolean,
	shown: () -> number,
	windowHeight: () -> number
)
	local builtAt = UiClock.Now()
	actions.Stir(ScreenMotion.Timing.DEAL_DELAY + Timing.DEAL * 3)
	local function dealt(order: number): () -> number
		local delay =
			ScreenMotion.Deal(0, (order - 1) // Timing.SWATCH_COLUMNS + 1, (order - 1) % Timing.SWATCH_COLUMNS + 1)
		return derive(function(): number
			if not present() then
				return 1 - Motion.Accelerate(Progress(state.Now(), state.PaintingAt(), Timing.SWEEP))
			end
			if not state.IsShown() then return 1 end
			local from = math.max(Parts.DealtAt(state), builtAt + Timing.SWEEP - ScreenMotion.Timing.DEAL_DELAY)
			return Progress(state.Now(), from, Timing.DEAL, delay)
		end)
	end

	local count = #ColorsCore.SWATCHES + 1
	local room = source(1)
	local cards = table.create(count)
	for order = 1, count do
		local swatch = if order == 1 then ColorsCore.ORIGINAL else ColorsCore.SHOWN[order - 1]
		cards[order] = swatchCard(state, actions, swatch, order, dealt(order), room)
	end

	local rows = math.ceil(count / Timing.SWATCH_COLUMNS)
	local firstDealt = dealt(1)
	local frame = Scrollbar.Window({
		Name = "Paint",
		Width = Layout.SIZE.X,
		Top = Layout.WINDOW_Y,
		Height = windowHeight,
		Canvas = Layout.CARD_TOP + (rows - 1) * Layout.SWATCH_ROW_STEP + Layout.SWATCH.Y + Scrollbar.Room.UNDER,
		Shown = function(): number
			return shown() * firstDealt()
		end,
		Room = room,
	}, {
		create("Frame")({
			Name = "Swatches",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			cards,
		}),
	})
	vide.cleanup(function()
		task.defer(frame.Destroy, frame)
	end)

	return frame, Timing.SWEEP + 0.02
end

-- How many of the filter's pieces or looks are owned, out of how many.
local function countText(state: Types.TEquipmentState): () -> string
	return function(): string
		local look = if state.IsPainting() then Parts.PaintedLook(state) else nil
		if look then
			local slot = EquipmentCore.ColorSlotsOf(look)[state.PaintSlot()]
			return if slot then string.upper(slot) else ""
		end
		local isLooks = Parts.IsLooks(state)
		local items = itemsOf(state.Mode(), state.Filter())
		local count = 0
		for _, item in items do
			if Parts.IsOwned(state, item.Id, isLooks) then
				count += 1
			end
		end
		return `{count} / {#items} OWNED`
	end
end

function Grid.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	-- The title slides in again as painting starts or ends, and its info as a colour slot is picked.
	local headerIn = Parts.Dealt(state, Timing.HEADER, ScreenMotion.Timing.FADE, state.PaintingAt)
	local headerSlid = Parts.Dealt(state, Timing.HEADER, ScreenMotion.Timing.TITLE, state.PaintingAt)
	local infoIn = Parts.Dealt(state, Timing.HEADER, ScreenMotion.Timing.FADE, function()
		return math.max(state.PaintingAt(), state.PaintSlotAt())
	end)
	local infoSlid = Parts.Dealt(state, Timing.HEADER, ScreenMotion.Timing.TITLE, function()
		return math.max(state.PaintingAt(), state.PaintSlotAt())
	end)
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

	-- One page a tab and filter, keyed "<mode>/<filter>".
	local pages = {}
	for _, mode in { "Equipment", "Cosmetics" } :: { Types.TMode } do
		for _, filter in Parts.FILTERS_OF[mode] do
			pages[`{mode}/{filter}`] = function(present)
				return page(state, actions, mode, filter, present, shown, windowHeight)
			end
		end
	end
	pages.Paint = function(present)
		return swatchPage(state, actions, present, shown, windowHeight)
	end
	local pageKey = derive(function(): string
		if state.IsPainting() then return "Paint" end
		return `{state.Mode()}/{state.Filter()}`
	end)

	return create("Frame")({
		Name = "Grid",
		BackgroundTransparency = 1,
		Visible = Parts.ArePanelsUp(state),
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X - pageSpread.Spread(), Layout.PANEL.Y - lift())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
		end,
		ZIndex = 2,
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
			tools(state, actions),
			Heading.Title("Panel", {
				Text = function()
					if state.IsPainting() then return "COLORS" end
					return if Parts.IsLooks(state) then "LOOKS" else "ITEMS"
				end,
				Glyph = function()
					if state.IsPainting() then return EIcons.Pencil end
					return if Parts.IsLooks(state) then EIcons.Hanger else EIcons.UpgradeArmor
				end,
				Slide = headerSlide,
				Shown = headerShown,
			}, {
				Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
			}),
			Heading.Info({
				Text = countText(state),
				Slide = function(): number
					if not state.IsPainting() then return headerSlide() end
					return -math.round(ScreenMotion.Timing.TITLE_SLIDE * (1 - Motion.Decelerate(infoSlid())))
				end,
				Shown = function(): number
					if not state.IsPainting() then return headerShown() end
					return Motion.Out(infoIn())
				end,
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
				vide.switch(pageKey)(pages),
			}),
		}),
	})
end

return Grid
