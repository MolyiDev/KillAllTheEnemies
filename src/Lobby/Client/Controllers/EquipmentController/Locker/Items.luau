--!nonstrict
-- ITEMS: what the picked slot can wear, four across in a scrolling window (NONE first, or WALK on MOVEMENT; owned before
-- locked, a locked card's lock), and the foot's one slab: WEAR, WORN (pressed, takes it off), or how a locked look is
-- got (GET THE WITCH in gold, opening its offer; where a champion's or a boss's comes from). A card pressed is worn at
-- once: it pops, flashes and rings, its hanger struck in from big, and the avatar is dressed in the same beat. One
-- grid a look place, dealt in its diagonal wave as its section, its tab or a slot of another place is picked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local Bits = require(script.Parent.Bits)
local Parts = require(script.Parent.Parent.Parts)
local Sections = require(script.Parent.Sections)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Layout = Bits.Layout
local Timing = Bits.Timing
local Progress = Motion.Progress
local LOOKS = EquipmentCore.LookById

-- The badges' middle on a card's top right, and the first and last columns' middles (Scrollbar.Spread).
local CORNER = ItemCard.TopRight(Layout.CARD.X)
local FIRST_MIDDLE = Layout.HEADER.X + Layout.CARD.X / 2
local LAST_MIDDLE = Layout.HEADER.X + (Layout.COLUMNS - 1) * Layout.CARD_STEP.X + Layout.CARD.X / 2
-- The badge struck in as a look goes on: from this much bigger, over this long.
local TICK_FROM = 1.8
local TICK = 0.32
-- Where a look no bundle gives comes from, on its foot: a champion's prize, a boss's piece.
local CROWN_FOR = table.freeze({
	Kills = Translate.Mark("#1 ON MOST KILLS"),
	Wave = Translate.Mark("#1 ON HIGHEST WAVE"),
	Both = Translate.Mark("#1 ON BOTH BOARDS"),
	Donations = Translate.Mark("#1 ON TOP DONATORS"),
})

local Items = {}

-- Every look's name at one size, the biggest that fits the longest (ItemCard.TitleFit), measured once.
local titleMax: (() -> number)? = nil
local function titleSize(): () -> number
	if titleMax then return titleMax end
	local names = { "NONE", "WALK" }
	for _, look in EquipmentCore.Looks do
		table.insert(names, string.upper(look.Name))
	end
	local fitted = ItemCard.TitleFit(names, Layout.CARD)
	titleMax = fitted
	return fitted
end

-- What the foot says of a locked `look` in the player's language, and whether a press takes the player somewhere to
-- get it (gold).
function Items.WayTo(look: EquipmentCore.TLook): (string, boolean)
	local cosmetic = look.Cosmetic
	if cosmetic and cosmetic.Class then
		return Translate.F("GET THE {class}", { class = Translate.T(string.upper(cosmetic.Class)) }), true
	end
	if cosmetic and cosmetic.Leaderboard then return Translate.T(CROWN_FOR[cosmetic.Leaderboard]), false end
	if cosmetic and cosmetic.ForDoing then return Translate.T(cosmetic.ForDoing), false end
	local day = DailyRewardsCore.DayOf(look.Name)
	if day then return Translate.F("DAY {day} OF THE DAILY REWARDS", { day = day }), true end
	local offer = Parts.BundleOf(look)
	if offer then return Translate.F("GET {offer}", { offer = Translate.T(ShopCore.FullTitle(offer)) }), true end
	local piece = look.Piece
	if piece and piece.MissionChance then return Translate.T("COMPLETE MISSIONS TO GET IT"), false end
	local boss = if piece then EquipmentCore.SourceOf(piece) else nil
	if boss then return Translate.F("DROPS FROM THE {boss}", { boss = Translate.T(boss) }), false end
	return Translate.T("LOCKED"), false
end

-- One card: look `lookId` (0 for NONE / WALK) at grid place `order`.
local function card(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	owns: (EquipmentCore.TLook) -> boolean,
	lookId: number,
	noneWord: string,
	order: number,
	dealt: () -> number,
	room: () -> number
): TextButton
	local look = LOOKS[lookId]
	local column = (order - 1) % Layout.COLUMNS
	local row = (order - 1) // Layout.COLUMNS
	local isOwned = derive(function(): boolean
		return look == nil or owns(look)
	end)
	-- Worn in any slot: its hanger. NONE is never marked.
	local isWorn = derive(function(): boolean
		return lookId ~= 0 and EquipmentCore.SlotWith(state.Dress().Slots, lookId) ~= nil
	end)
	local isSelected = derive(function(): boolean
		return state.Picked() == lookId
	end)
	local isPut = derive(function(): boolean
		local change = state.Changed()
		return change ~= nil and change.Kind == "On" and change.Look == lookId and lookId ~= 0
	end)
	local putOn = derive(function(): number
		local change = state.Changed()
		if not isPut() or not change then return 1 end
		return Progress(state.Now(), change.At, TICK)
	end)
	local flash = derive(function(): number
		local change = state.Changed()
		if not isPut() or not change then return 0 end
		return Motion.Fade(state.Now(), change.At, Timing.FLASH)
	end)
	local ring = derive(function(): number
		local change = state.Changed()
		if not isPut() or not change then return 1 end
		return Progress(state.Now(), change.At, Timing.RING)
	end)
	local shake = Bits.Jolt(state, function(): boolean
		return isSelected() and not isOwned()
	end)

	return ItemCard.Build({
		Name = `Look{lookId}`,
		Size = Layout.CARD,
		-- Spread into the bar's room while the grid fits its window (Scrollbar.Spread).
		Position = function()
			local x = Scrollbar.Spread(
				Layout.HEADER.X + column * Layout.CARD_STEP.X + Layout.CARD.X / 2,
				FIRST_MIDDLE,
				LAST_MIDDLE,
				room()
			)
			return UDim2.fromOffset(x, Layout.CARD_TOP + row * Layout.CARD_STEP.Y + Layout.CARD.Y / 2)
		end,
		Hand = Hand.React("Take"),
		Accent = Bits.AccentOf(lookId),
		Title = if look then string.upper(look.Name) else noneWord,
		TitleMax = titleSize(),
		Lit = function(): number
			return if isOwned() then 1 else 0
		end,
		IsSelected = isSelected,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		Sheen = dealt,
		Flash = flash,
		Ring = ring,
		Picture = Bits.Picture(
			function()
				return lookId
			end,
			Layout.PICTURE_BOX,
			-- Only a worn look keeps a paint (the dress holds none for another).
			function(id: number)
				return state.Dress().Paints[id]
			end,
			function()
				return not isOwned()
			end,
			nil,
			noneWord
		),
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
				return isOwned() and Parts.IsNew(state, lookId) and dealt() >= 1
			end),
			Parts.Badge("Cosmetic", ItemCard.BADGE, {
				Name = "Worn",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(CORNER.X, CORNER.Y),
				Visible = isWorn,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 + (TICK_FROM - 1) * (1 - Motion.Decelerate(putOn()))
					end,
				}),
			}),
		},
		Activated = function()
			actions.PressLook(lookId)
		end,
	})
end

-- Whether place `place`'s grid is the one drawn: the picked slot is of it, and ITEMS is the tab. Reads vide sources.
local function isGridOn(state: Types.TEquipmentState, place: string): boolean
	local current = state.Slot()
	if EquipmentCore.PlaceOf[current] ~= place or Sections.OfSlot(current).Key ~= state.Section() then return false end
	return #Sections.OfSlot(EquipmentCore.SlotsOf[place][1]).Tabs == 0 or state.Tab() == "Items"
end

-- The grid of look place `place`, drawn while isGridOn.
local function grid(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	owns: (EquipmentCore.TLook) -> boolean,
	place: string,
	height: () -> number
): Frame
	local slot = EquipmentCore.SlotsOf[place][1]
	local section = Sections.OfSlot(slot)
	local isPlain = #section.Tabs == 0
	local top = (if isPlain then Layout.PLAIN_CONTENT_TOP else Layout.CONTENT_TOP) - Layout.CARD_TOP
	local isOn = derive(function(): boolean
		return isGridOn(state, place)
	end)
	-- One place's grid is drawn at a time: the others' deals never run (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)
	-- The new ones, then the owned: dealt again as ownership changes (a bundle bought from the foot), never as a new one
	-- is seen.
	local looks = vide.untrack(function()
		return Sections.LooksFor(slot, owns, function(look): boolean
			return look.Piece == nil and Parts.IsDealtFirst(state, look.Id)
		end)
	end)
	local room = source(1)
	local cards = table.create(#looks + 1)
	local function windowHeight(): number
		return height() - Layout.FOOT_FROM_BOTTOM - 20 - top
	end
	local function again(): number
		return math.max(state.TabAt(), state.PlaceAt())
	end
	local window: ScrollingFrame? = nil
	local isSeen = Scrollbar.Seen(
		function()
			return window
		end,
		windowHeight,
		function()
			return math.max(Parts.DealtAt(state), Bits.DealtAgain(state, again))
		end
	)
	-- `isGated`: a card out of the window as it comes in stands at 1 and reads no clock (not the scrollbar's).
	local function dealt(order: number, isGated: boolean): () -> number
		local delay = ScreenMotion.Deal(0, (order - 1) // Layout.COLUMNS + 1, (order - 1) % Layout.COLUMNS + 1)
		local cardTop = Layout.CARD_TOP + (order - 1) // Layout.COLUMNS * Layout.CARD_STEP.Y
		return Bits.Dealt(state, delay, again, function(): boolean
			return not isGated or isSeen(cardTop, cardTop + Layout.CARD.Y)
		end)
	end
	-- NONE, then the looks.
	for order = 1, #looks + 1 do
		local look = looks[order - 1]
		cards[order] = vide.show(Kept.InTurn(), function(): Instance
			return card(
				state,
				actions,
				owns,
				if look then look.Id else 0,
				section.None,
				order,
				dealt(order, true),
				room
			)
		end)
	end
	local rows = math.ceil(#cards / Layout.COLUMNS)
	local firstDealt = dealt(1, false)

	local holder, scroller = Scrollbar.Window({
		Name = "LockerCards",
		Width = Layout.PANEL_SIZE.X,
		Top = top,
		Height = windowHeight,
		Canvas = Layout.CARD_TOP + (rows - 1) * Layout.CARD_STEP.Y + Layout.CARD.Y + Scrollbar.Room.UNDER,
		Shown = function(): number
			return if isOn() then firstDealt() else 0
		end,
		Room = room,
	}, cards)
	window = scroller
	local frame = create("Frame")({
		Name = place,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 3,
		holder,
	})
	-- Destroyed after vide has unparented it (built again as ownership changes): a destroyed instance's Parent is
	-- locked.
	vide.cleanup(function()
		task.defer(frame.Destroy, frame)
	end)

	return frame
end

-- The foot: WEAR / WORN for an owned look (NONE: TAKE OFF while the slot wears one), the way to a locked one.
local function foot(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	owns: (EquipmentCore.TLook) -> boolean
)
	local picked = derive(function()
		return LOOKS[state.Picked()]
	end)
	local isWorn = derive(function(): boolean
		return (state.Dress().Slots[state.Slot()] or 0) == state.Picked()
	end)
	local isLocked = derive(function(): boolean
		local look = picked()
		return look ~= nil and not owns(look)
	end)
	local words = derive(function(): string
		local look = picked()
		if look and isLocked() then return (Items.WayTo(look)) end
		if not look then return if isWorn() then Translate.T("EMPTY") else Translate.T("TAKE OFF") end
		if Parts.IsOff(look) then return Translate.T("UNAVAILABLE") end
		return if isWorn() then Translate.T("WORN") else Translate.T("WEAR")
	end)
	local kind = derive(function(): string
		local look = picked()
		if look and isLocked() then
			local _, isGot = Items.WayTo(look)
			return if isGot then "Gold" else "Off"
		end
		if not look then return if isWorn() then "Off" else "Red" end
		if Parts.IsOff(look) then return "Off" end
		return "Go"
	end)
	local hand = Hand.React("Operate", function(): boolean
		return kind() ~= "Off"
	end)
	local flash = derive(function(): number
		local change = state.Changed()
		if not change or (change.Kind ~= "On" and change.Kind ~= "Off") then return 0 end
		return Motion.Fade(state.Now(), change.At, Timing.FLASH)
	end)
	local jolt = Bits.Jolt(state, function(): boolean
		return true
	end)
	local isOn = function(): boolean
		local section = Sections.Of(state.Section())
		-- EMOTES, OUTFITS and TITLES have feet of their own.
		return #section.Slots > 0 and (#section.Tabs == 0 or state.Tab() == "Items")
	end

	return Bits.Pressable({
		Name = "Foot",
		Face = Components.Slab,
		FaceSpec = { Kind = kind, Marks = true, Brackets = true },
		Hand = hand,
		Dealt = Bits.Dealt(state, 0.1, state.TabAt),
		Flash = flash,
		Jolt = jolt,
		Visible = isOn,
		Activated = function()
			actions.PressFoot()
		end,
		Position = UDim2.new(0.5, 0, 1, -Layout.FOOT_FROM_BOTTOM + Layout.FOOT.Y / 2),
		Size = Layout.FOOT,
		Children = {
			Bits.GlyphWord(
				function()
					return if isWorn() and picked() then EIcons.Check else EIcons.Hanger
				end,
				words,
				30,
				32,
				{
					Glyph = {
						Visible = function()
							return not isLocked() and picked() ~= nil
						end,
					},
					-- Lettered in the slab's colour.
					Word = {
						Color = function(): Color3
							return Components.SlabColor(kind())
						end,
					},
				}
			),
		},
	})
end

function Items.Build(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	owns: (EquipmentCore.TLook) -> boolean,
	height: () -> number,
	isUp: () -> boolean
): Frame
	-- Built again as what is owned changes, so owned cards stand first: the one drawn at once, the others each on its
	-- turn (Kept.Later). All of them at once were most of the page's 16,000 objects.
	local grids = derive(function()
		state.OwnedLooks()
		state.Owned()
		return vide.untrack(function()
			debug.profilebegin("LockerGrids")
			local built = {}
			for _, place in EquipmentCore.PLACES do
				table.insert(
					built,
					Kept.Later(function(): Frame
						return grid(state, actions, owns, place, height)
					end, function(): boolean
						return isUp() and isGridOn(state, place)
					end)
				)
			end
			debug.profileend()
			return built
		end)
	end)

	return create("Frame")({
		Name = "Items",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
		grids,
		foot(state, actions, owns),
	})
end

return Items
