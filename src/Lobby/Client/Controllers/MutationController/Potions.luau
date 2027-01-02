--!nonstrict
-- The POTIONS page on his panel: the slots (what is drunk as the next match starts) and every potion held, built from
-- his pieces (the section headers, his cards and flat tags). A potion card pressed goes into the first free slot, or
-- out of its slot; a slot pressed lets its potion go, or, closed, is bought (the Gems' slot) or prompts its pass. The
-- grid is the bag (PotionsCore.BagSize): the potions, then its empty slots, then its closed ones, the first of those
-- bought for Gems on a press, its padlock breaking open as the slot comes back bought (the index's, Utils/padlock).
-- DISSOLVE turns the grid to picking potions to give back a share of their shards: picked cards go red, and the second
-- press crunches them and throws their shards into the BREW tab.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local padlock = require(script.Parent.Parent.Parent.Utils.padlock)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label

local Layout = table.freeze({
	SLOTS_Y = Parts.TOP,
	SLOT_SIZE = Vector2.new(398, 124),
	-- Three across the column, 35 apart: past the bracket check's 27 for a 398 px Operate card.
	SLOT_GAP = 35,
	SLOT_BOTTLE = Vector2.new(62, 62),
	SLOT_BOTTLE_SIZE = 84,
	SLOT_TEXT_X = 120,
	-- The slot's lines under its title, by how many there are (a boss's shards make three or four): each line's top
	-- and the letters.
	SLOT_LINES = {
		[1] = { Y = { 60 }, Text = 16 },
		[2] = { Y = { 60, 82 }, Text = 16 },
		[3] = { Y = { 58, 77, 96 }, Text = 15 },
		[4] = { Y = { 56, 72, 88, 104 }, Text = 14 },
	},
	GRID_HEADER_Y = 436,
	-- The window clips, so it stands a bracket's reach outside the cards on every side.
	WINDOW = Rect.new(312, 484, 1608, 934),
	WINDOW_PAD = 16,
	-- The scroll's clip reaches this far past WINDOW at the sides, so the cards' glow (about 30 px) is not cut off
	-- flat along them; the cards stand as far in from its edge.
	GLOW_ROOM = 24,
	-- A row of the bag (PotionsCore.BAG_ROW) across the window: 2 x 16 + 6 x 190 + 5 x 24 = 1,292 of its 1,296.
	CARD_SIZE = Vector2.new(190, 190),
	CARD_GAP = 24,
	COLUMNS = PotionsCore.BAG_ROW,
	-- Inside a card (ItemCard's): the bottle in the room over the name plate, sunk under the rarity tag, and the
	-- badges' inset from the corners.
	CARD_BOTTLE = 84,
	CARD_BOTTLE_DROP = 7,
	CARD_CORNER = 8,
	SCROLLBAR_X = 1607,
	-- DISSOLVE and CANCEL at the right of YOUR POTIONS, 22 apart (an Operate button's reach at its press is 14), and
	-- the words left of them.
	DISSOLVE = Rect.new(1382, 432, 1592, 466),
	CANCEL = Rect.new(1230, 432, 1360, 466),
	ACTION_TEXT = 20,
	ACTION_GLYPH = 20,
	-- The refund's or a closed slot's price's bottom, over the name plate (ItemCard's band: 190 - 3 - 44).
	CARD_REFUND_BOTTOM = 140,
	-- A closed bag slot's lock: smaller and raised, so its price stands clear under it.
	CARD_LOCK = 64,
	CARD_LOCK_RISE = 14,
})

local Timing = table.freeze({
	-- The open is every screen's wave from the top left (ScreenMotion.Deal), in the page's rows: the slots, the
	-- potions' header, then the potions' rows, the far ones capped at this.
	GRID_CAP = 0.5,
	-- A potion put in or taken out of a slot: the slot's flash and punch.
	SLOTTED = 0.35,
	REFUSE = 0.4,
	REFUSE_SHAKE = 8,
	-- A dissolved card: flash, shrink and shake over this long before it is gone (init.luau keeps it this long).
	CRUNCH = 0.32,
	-- Picking starts or stops: the cards wobble once.
	TURN = 0.25,
	-- A bag slot opening pops the card on this spring.
	POP_PERIOD = 0.28,
	POP_DAMPING = 0.5,
	-- Under the hand the next closed slot's padlock grows; pressed, it rattles on its spring (degrees).
	LOCK_GROW = 0.1,
	RATTLE_PERIOD = 0.11,
	RATTLE_DAMPING = 0.22,
	RATTLE = 14,
})

-- A bag slot bought opening, in seconds from its BagOpenedAt (init.luau stamps it LEAD after the answer, STAGGER apart
-- for several at once): the padlock's shake, click and blowing away (padlock), the price fading at the click; the
-- card's pop, flash and ring as the padlock goes, UNLOCKED! held, the empty bottle growing in and the gold cooling.
local Open = table.freeze({
	LEAD = 0.15,
	STAGGER = 0.4,
	CLICK = padlock.CLICK_SECONDS,
	PRICE_FADE = 0.15,
	POP = padlock.OPEN_SECONDS,
	KICK = 0.2,
	FLASH = 0.5,
	RING = 0.55,
	BOTTLE = 0.4,
	WORD_UNTIL = 1.5,
	COOL_AT = 1.1,
	COOL = 0.5,
	SECONDS = 1.6,
})

local Potions = {}

Potions.CRUNCH = Timing.CRUNCH
Potions.Open = Open

local SLOT_WORDS = table.freeze({ Translate.Mark("1ST SLOT"), Translate.Mark("2ND SLOT"), Translate.Mark("3RD SLOT") })

local function potionById(state: Types.TLabState, potionId: number): Types.TPotion?
	for _, potion in state.Potions() do
		if potion.Id == potionId then return potion end
	end
	return nil
end

local function shakeOf(state: Types.TLabState, who: string): () -> number
	return derive(function(): number
		if state.Refused() ~= who then return 0 end
		local at = state.RefusedAt()
		return Timing.REFUSE_SHAKE * Motion.Shake(Progress(state.Now(), at, Timing.REFUSE), at)
	end)
end

-- ============================== Slots ==============================

-- The middle of slot `index`'s bottle, in the panel's raised layer.
function Potions.SlotAt(index: number): Vector2
	local x = Parts.LEFT + (index - 1) * (Layout.SLOT_SIZE.X + Layout.SLOT_GAP)
	return Vector2.new(x, Layout.SLOTS_Y) + Layout.SLOT_BOTTLE
end

local function slot(state: Types.TLabState, actions: Types.TLabActions, index: number): TextButton
	local x = Parts.LEFT + (index - 1) * (Layout.SLOT_SIZE.X + Layout.SLOT_GAP)
	local dealt = Parts.Dealt(state, 2, ScreenMotion.Deal(0, 1, index))
	local info = derive(function()
		return state.Slots()[index]
	end)
	-- The potion in it: open slots take the equipped potions in order.
	local potion = derive(function(): Types.TPotion?
		local slotInfo = info()
		if not slotInfo or not slotInfo.IsOpen then return nil end
		local potionId = state.Equipped()[index]
		return if potionId then potionById(state, potionId) else nil
	end)
	local isOpen = derive(function(): boolean
		local slotInfo = info()
		return slotInfo ~= nil and slotInfo.IsOpen
	end)
	local kind = derive(function(): number
		local slotInfo = info()
		return if slotInfo then slotInfo.Kind else 1
	end)
	local canAct = derive(function(): boolean
		return potion() ~= nil or not isOpen()
	end)
	local hand = Hand.React("Operate", canAct)
	local accent = derive(function(): Color3
		local held = potion()
		if held then return Parts.Rarity(held.Rarity).Accent end
		if isOpen() then return Parts.LOCKED end
		return if kind() == 3 then Palette.Gold else Palette.Pink
	end)
	-- The flash and punch of a potion going in or out, on its own slot only.
	local slotted = derive(function(): number
		if state.SlottedSlot() ~= index then return 1 end
		return Progress(state.Now(), state.SlottedAt(), Timing.SLOTTED)
	end)
	local shake = shakeOf(state, `Slot{index}`)

	-- In the player's language: drawn with AutoLocalize off.
	local title = derive(function(): string
		local held = potion()
		if held then return Translate.T(string.upper(DataCore.Potions.ById[held.Recipe].Name)) end
		if isOpen() then return Translate.T("EMPTY SLOT") end
		if kind() == 3 then return Translate.T("LEVEL REWARD") end
		return Translate.F("UNLOCK {slot}", { slot = Translate.T(SLOT_WORDS[index] or "SLOT") })
	end)
	local lines = derive(function(): { string }
		local held = potion()
		if held then return Parts.EffectLines(DataCore.Potions.ById[held.Recipe], held.Rarity) end
		if isOpen() then return { Translate.T("Pick a potion below"), Translate.T("to drink it next match") } end
		return {
			if kind() == 3
				then Translate.T("Only the level rewards give it")
				else Translate.T("With the Extra Potion Slot pass"),
		}
	end)
	local layout = derive(function()
		return Layout.SLOT_LINES[#lines()] or Layout.SLOT_LINES[2]
	end)
	local function line(at: number): TextLabel
		return Label({
			Name = `Line{at}`,
			Position = function()
				return UDim2.fromOffset(Layout.SLOT_TEXT_X, layout().Y[at] or 0)
			end,
			Size = function()
				return UDim2.fromOffset(Layout.SLOT_SIZE.X - Layout.SLOT_TEXT_X - 12, layout().Text)
			end,
			FontFace = Font.DisplayBold,
			-- Fitted in the player's language: a closed slot's price stands under its one line.
			TextSize = function()
				local size = layout().Text
				return TextFit.Size(lines()[at] or "", size, Layout.SLOT_SIZE.X - Layout.SLOT_TEXT_X - 12, size - 3)
			end,
			TextColor3 = function()
				return if potion() then Palette.White else Palette.Lavender
			end,
			AutoLocalize = false,
			Text = function()
				return lines()[at] or ""
			end,
		}) :: TextLabel
	end

	return Components.Button({
		Name = `Slot{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				x + Layout.SLOT_SIZE.X / 2 + math.round(shake()),
				Layout.SLOTS_Y + Layout.SLOT_SIZE.Y / 2
			)
		end,
		Size = UDim2.fromOffset(Layout.SLOT_SIZE.X, Layout.SLOT_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return info() ~= nil
		end,
		Activated = function()
			local held = potion()
			if held then
				hand.Commit()
				actions.TogglePotion(held.Id)
			elseif not isOpen() then
				hand.Commit()
				actions.BuySlot(kind())
			end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local punch = 0.06 * (1 - Motion.Decelerate(slotted()))
				return dealt() * hand.Scale() * (1 + punch)
			end,
		}),
		Components.Card({
			Accent = accent,
			Tint = function()
				return if potion() or not isOpen() then 0.3 else 0.1
			end,
			Wide = true,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return if potion() then 0.55 - 0.2 * hand.Light() else 0.8 - 0.2 * hand.Light()
			end,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 6, 2),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 7,
				BackgroundTransparency = function()
					local t = Progress(slotted(), 0, 0.6)
					return if t >= 1 then 1 else 0.5 + 0.5 * t * t
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			Components.Picture(function()
				local held = potion()
				if held then return PotionsCore.Picture(held.Recipe) end
				if isOpen() then return EIcons.PotionBottle end
				return if kind() == 3 then EIcons.Lock else EIcons.PotionRack
			end, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.SLOT_BOTTLE.X, Layout.SLOT_BOTTLE.Y),
				Size = Components.PictureBox(Layout.SLOT_BOTTLE_SIZE),
				ImageColor3 = function()
					if potion() then return Palette.White end
					return if isOpen() then Parts.LOCKED else Palette.White
				end,
				ImageTransparency = function()
					return if isOpen() and not potion() then 0.5 else 0
				end,
				ZIndex = 3,
			}),
			Label({
				Name = "Corner",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -12, 0, 12),
				Size = UDim2.fromOffset(120, 13),
				FontFace = Font.DisplayBold,
				TextSize = 20,
				TextColor3 = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Right,
				AutoLocalize = false,
				Text = function()
					local held = potion()
					if held then return Parts.MatchesWord(held.Matches) end
					return if SLOT_WORDS[index] then Translate.T(SLOT_WORDS[index]) else ""
				end,
			}),
			Label({
				Name = "Title",
				Position = UDim2.fromOffset(Layout.SLOT_TEXT_X, 30),
				Size = UDim2.fromOffset(Layout.SLOT_SIZE.X - Layout.SLOT_TEXT_X - 12, 22),
				TextSize = 22,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = function()
					return if isOpen() and not potion() then Palette.Lavender else Palette.White
				end,
				AutoLocalize = false,
				Text = title,
			}),
			line(1),
			line(2),
			line(3),
			line(4),
			-- What a closed slot asks for: its level, or the pass's Robux.
			create("Frame")({
				Name = "Price",
				Position = UDim2.fromOffset(Layout.SLOT_TEXT_X, 80),
				Size = UDim2.fromOffset(Layout.SLOT_SIZE.X - Layout.SLOT_TEXT_X - 12, 26),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Visible = function()
					return not isOpen()
				end,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 8),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Components.Picture(EIcons.Rank, {
					LayoutOrder = 1,
					Size = Components.PictureBox(26),
					Visible = function()
						return kind() == 3
					end,
				}),
				Components.Icon("Robux", {
					LayoutOrder = 1,
					Size = Components.GlyphBox(20),
					ImageColor3 = Palette.White,
					Visible = function()
						return kind() == 2
					end,
				}),
				Label({
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 24),
					TextSize = 24,
					TextColor3 = function()
						return if kind() == 2 then Palette.White else Palette.Gold
					end,
					AutoLocalize = false,
					Text = function()
						if kind() == 2 then return Components.Commas(ShopCore.ByName.PotionSlot.Robux) end
						return Translate.F("LV {level}", { level = PotionsCore.SLOT_LEVEL })
					end,
				}),
			}),
		}),
	}) :: TextButton
end

-- ============================== Grid ==============================

-- The middle of the grid's cell `index` (from 1) in the scrolling window.
local function cellMiddle(index: number): Vector2
	local at = index - 1
	local column = at % Layout.COLUMNS
	local row = at // Layout.COLUMNS
	return Vector2.new(
		Layout.GLOW_ROOM + Layout.WINDOW_PAD + column * (Layout.CARD_SIZE.X + Layout.CARD_GAP) + Layout.CARD_SIZE.X / 2,
		Layout.WINDOW_PAD + row * (Layout.CARD_SIZE.Y + Layout.CARD_GAP) + Layout.CARD_SIZE.Y / 2
	)
end

-- How a cell built at `index` (from 1) deals in: by its row and column, once it is in the window's sight.
local function cellDealt(
	state: Types.TLabState,
	index: number,
	isSeen: (top: number, bottom: number) -> boolean
): () -> number
	local built = index - 1
	local top = Layout.WINDOW_PAD + built // Layout.COLUMNS * (Layout.CARD_SIZE.Y + Layout.CARD_GAP)
	return Parts.Dealt(
		state,
		2,
		ScreenMotion.Deal(0, 3 + built // Layout.COLUMNS, 1 + built % Layout.COLUMNS, nil, Timing.GRID_CAP),
		function(): boolean
			return isSeen(top, top + Layout.CARD_SIZE.Y)
		end
	)
end

-- The shards a potion gives back, of every kind together.
local function refundOf(potion: Types.TPotion): number
	local total = 0
	for _, amount in PotionsCore.Refund(DataCore.Potions.ById[potion.Recipe], potion.Rarity) do
		total += amount
	end
	return total
end

-- The order the grid shows: the rarest first, the newest first among equals. Potions dissolving stay in their place
-- until they have crunched.
local function sorted(state: Types.TLabState): () -> { number }
	return derive(function(): { number }
		local list = table.clone(state.Potions())
		local held = {}
		for _, potion in list do
			held[potion.Id] = true
		end
		for potionId, leaving in state.Leaving() do
			if not held[potionId] then table.insert(list, leaving.Potion) end
		end
		table.sort(list, function(a, b)
			if a.Rarity ~= b.Rarity then return a.Rarity > b.Rarity end
			return a.Id > b.Id
		end)
		local ids = table.create(#list)
		for index, potion in list do
			ids[index] = potion.Id
		end
		return ids
	end)
end

local function potionCard(
	state: Types.TLabState,
	actions: Types.TLabActions,
	potionId: number,
	index: () -> number,
	window: () -> ScrollingFrame,
	isSeen: (top: number, bottom: number) -> boolean
)
	local potion = derive(function(): Types.TPotion?
		local leaving = state.Leaving()[potionId]
		if leaving then return leaving.Potion end
		return potionById(state, potionId)
	end)
	local isEquipped = derive(function(): boolean
		return table.find(state.Equipped(), potionId) ~= nil
	end)
	local hand = Hand.React("Take")
	local accent = derive(function(): Color3
		local held = potion()
		return if held then Parts.Rarity(held.Rarity).Accent else Parts.LOCKED
	end)
	-- Staggered by where it stood as it was built: a card that moves later does not deal again.
	local dealt = cellDealt(state, vide.untrack(index), isSeen)
	-- Out of sight until its potion, still flying from the result card, has landed on the tab.
	local arrived = derive(function(): number
		for _, flight in state.Flights() do
			if flight.PotionId == potionId then return Progress(state.Now(), flight.LandAt, 0.3) end
		end
		return 1
	end)
	local shake = shakeOf(state, `Potion{potionId}`)
	local isPicking = derive(function(): boolean
		return state.IsDissolving() and not isEquipped()
	end)
	local isMarked = derive(function(): boolean
		return state.IsDissolving() and state.DissolvePicks()[potionId] == true
	end)
	-- 0 to 1 over its crunch once dissolved, nil while it is not going.
	local crunch = derive(function(): number?
		local leaving = state.Leaving()[potionId]
		if not leaving then return nil end
		return Progress(state.Now(), leaving.At, Timing.CRUNCH)
	end)
	-- A wobble as picking starts or stops.
	local turned = derive(function(): number
		if isEquipped() then return 1 end
		return Progress(state.Now(), state.DissolveAt(), Timing.TURN)
	end)
	local accentNow = function(): Color3
		if isMarked() then return Parts.DANGER end
		return accent()
	end
	-- Its middle in the scrolling window.
	local place = derive(function(): Vector2
		return cellMiddle(index())
	end)
	-- Where it stands on the screen, for its shards to leave from.
	state.Locate[potionId] = function(): Vector2?
		local frame = window()
		if not frame then return nil end
		return Vector2.new(Layout.WINDOW.Min.X - Layout.GLOW_ROOM, Layout.WINDOW.Min.Y)
			+ vide.untrack(place)
			- frame.CanvasPosition
	end
	vide.cleanup(function()
		state.Locate[potionId] = nil
	end)

	-- Every screen's card (ItemCard), as the index's recipes and the weapons' guns are: the bottle over the name plate.
	return ItemCard.Build({
		Name = `Potion{potionId}`,
		Size = Layout.CARD_SIZE,
		Position = function()
			local at = place()
			local shaking = shake()
			local crunched = crunch()
			if crunched then
				shaking += 6 * Motion.Shake(crunched, potionId)
			end
			return UDim2.fromOffset(at.X + math.round(shaking), at.Y)
		end,
		Hand = hand,
		Accent = accentNow,
		Title = function()
			local held = potion()
			return if held then string.upper(DataCore.Potions.ById[held.Recipe].Name) else ""
		end,
		IsSelected = function()
			return isEquipped() or isMarked()
		end,
		Grown = function()
			local crunched = crunch()
			if arrived() <= 0 or crunched == 1 then return 0 end
			local wobble = 0.05 * Motion.Bump(turned())
			local squash = if crunched then 1 - 0.85 * Motion.Accelerate(crunched) else 1
			return dealt() * (0.6 + 0.4 * Motion.Decelerate(arrived())) * (1 - wobble) * squash
		end,
		Flash = function()
			local crunched = crunch()
			return if crunched then 1 - crunched else 0
		end,
		Picture = Components.Picture(function()
			local held = potion()
			return PotionsCore.Picture(if held then held.Recipe else nil)
		end, {
			Name = "Bottle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, Layout.CARD_BOTTLE_DROP),
			Size = Components.PictureBox(Layout.CARD_BOTTLE),
			ImageColor3 = function()
				return if potion() then Palette.White else accent()
			end,
		}),
		Activated = function()
			if crunch() then return end
			actions.TogglePotion(potionId)
		end,
		Children = {
			-- Out of reach while picking: a potion in a slot is not dissolved.
			create("Frame")({
				Name = "Shade",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				BackgroundTransparency = 0.45,
				ZIndex = 6,
				Visible = function()
					return state.IsDissolving() and isEquipped()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			Parts.Tag(
				function()
					local held = potion()
					return if held then Parts.Rarity(held.Rarity).Text else ""
				end,
				accent,
				function()
					local held = potion()
					return held ~= nil and Parts.Rarity(held.Rarity).IsInk
				end,
				12,
				{
					Position = UDim2.fromOffset(Layout.CARD_CORNER, Layout.CARD_CORNER),
					Size = UDim2.fromOffset(0, 20),
					ZIndex = 5,
				},
				8
			),
			-- What it gives back, while picking: over the bottle's foot, clear of the name plate.
			create("Frame")({
				Name = "Refund",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(Layout.CARD_SIZE.X / 2, Layout.CARD_REFUND_BOTTOM),
				Size = UDim2.fromOffset(Layout.CARD_SIZE.X - 14, 20),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Visible = isPicking,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 4),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Components.Picture(EIcons.Shard, {
					LayoutOrder = 1,
					Size = Components.PictureBox(16),
				}),
				Label({
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 14),
					FontFace = Font.DisplayBold,
					TextSize = 20,
					TextColor3 = Palette.Gold,
					AutoLocalize = false,
					Text = function()
						local held = potion()
						return if held then Translate.F("+{count} SHARDS", { count = refundOf(held) }) else ""
					end,
				}),
			}),
			Lettered.Words({
				Name = "Matches",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Layout.CARD_CORNER - 2, 0, Layout.CARD_CORNER - 1),
				Size = 22,
				Color = Palette.Gold,
				IsLeaning = true,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 5,
				IsVerbatim = true,
				Text = function()
					local held = potion()
					return if held and held.Matches > 1 then `x{held.Matches}` else ""
				end,
				Visible = function()
					return not isEquipped() and not isMarked()
				end,
			}),
			-- His check box on a potion in a slot, red on one picked to dissolve.
			create("Frame")({
				Name = "Check",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Layout.CARD_CORNER, 0, Layout.CARD_CORNER),
				Size = UDim2.fromOffset(24, 24),
				BackgroundColor3 = Palette.Ink,
				BorderSizePixel = 0,
				ZIndex = 6,
				Visible = function()
					return isEquipped() or isMarked()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				create("UIStroke")({
					Color = function()
						return if isMarked() then Parts.DANGER else Palette.Green
					end,
					Thickness = 2,
				}),
				Components.Picture(EIcons.Check, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Components.PictureBox(18),
					ImageColor3 = function()
						return if isMarked() then Parts.DANGER else Palette.Green
					end,
				}),
			}),
		},
	})
end

-- A cell of the bag past its potions, at grid cell `index()` (its place in the bag): an open slot standing empty
-- (`locked()` 0), or the `locked()`th closed one, at the price it will cost once those before it are bought. Only the
-- first closed one is pressed: the slots are bought in order. A slot just bought breaks its padlock open (Open).
local function bagCell(
	state: Types.TLabState,
	actions: Types.TLabActions,
	locked: () -> number,
	index: () -> number,
	isSeen: (top: number, bottom: number) -> boolean
)
	local isEmpty = derive(function(): boolean
		return locked() == 0
	end)
	local isNext = derive(function(): boolean
		return locked() == 1
	end)
	-- What the slot at this place in the bag costs (or cost): the bags' slots are bought in order.
	local price = derive(function(): number?
		local bought = index() - PotionsCore.BAG_FREE - 1
		return if bought >= 0 then PotionsCore.BagSlotPrice(bought) else nil
	end)
	-- When this slot's opening starts (UiClock), nil for none under way: init.luau forgets it once it is over, so a
	-- cell reads the clock only while it opens.
	local openedAt = derive(function(): number?
		if not isEmpty() then return nil end
		return state.BagOpenedAt()[index()]
	end)
	local isOpening = derive(function(): boolean
		return openedAt() ~= nil
	end)
	-- Seconds into its opening (negative before it starts), nil for none.
	local opening = function(): number?
		local at = openedAt()
		return if at then state.Now() - at else nil
	end
	-- Seconds since the opening's pop, nil before it and for a slot not opening.
	local popped = function(): number?
		local seconds = opening()
		return if seconds and seconds >= Open.POP then seconds - Open.POP else nil
	end
	-- Seconds into the padlock's opening (padlock.Build): 0 shut, past its end once gone.
	local unlocking = function(): number
		if not isEmpty() then return 0 end
		local seconds = opening()
		return if seconds then math.max(seconds, 0) else padlock.SECONDS
	end
	local priceFade = function(): number
		if not isEmpty() then return 0 end
		local seconds = opening()
		return if seconds then Progress(seconds, Open.CLICK, Open.PRICE_FADE) else 1
	end
	local hand = Hand.React("Take", isNext)
	local accent = derive(function(): Color3
		if isNext() then return Palette.Gold end
		local seconds = opening()
		return if seconds
			then Palette.Gold:Lerp(Parts.LOCKED, Progress(seconds, Open.COOL_AT, Open.COOL))
			else Parts.LOCKED
	end)
	local dealt = cellDealt(state, vide.untrack(index), isSeen)
	local shake = shakeOf(state, "BagSlot")
	local rattle, strikeRattle = Hand.Kick(Timing.RATTLE_PERIOD, Timing.RATTLE_DAMPING)
	local pop, strikePop = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	local hasPopped = derive(function(): boolean
		return popped() ~= nil
	end)
	vide.effect(function()
		if not hasPopped() then return end
		vide.untrack(function()
			strikePop(Open.KICK)
		end)
	end)

	return ItemCard.Build({
		Name = "BagCell",
		Size = Layout.CARD_SIZE,
		Position = function()
			local at = cellMiddle(index())
			local shaking = if isNext() then math.round(shake()) else 0
			return UDim2.fromOffset(at.X + shaking, at.Y)
		end,
		Hand = hand,
		Accent = accent,
		Title = function()
			if isNext() then return "UNLOCK" end
			if not isEmpty() then return "LOCKED" end
			local seconds = opening()
			if seconds and seconds < Open.POP then return "UNLOCK" end
			if seconds and seconds < Open.WORD_UNTIL then return "UNLOCKED!" end
			return "EMPTY"
		end,
		-- A slot just bought cools with its accent.
		Lit = function(): number
			if isNext() then return 1 end
			local seconds = opening()
			return if seconds then 1 - Progress(seconds, Open.COOL_AT, Open.COOL) else 0
		end,
		Grown = dealt,
		Pop = pop,
		Flash = function(): number
			local since = popped()
			return if since then 1 - Progress(since, 0, Open.FLASH) else 0
		end,
		Ring = function(): number
			local since = popped()
			return if since then Progress(since, 0, Open.RING) else 1
		end,
		-- The empty slot's bottle, grown in as its padlock goes, or a dim padlock on a slot past the next.
		Picture = Components.Picture(function()
			return if isEmpty() then EIcons.PotionBottle else EIcons.Lock
		end, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, if isEmpty() then Layout.CARD_BOTTLE_DROP else -Layout.CARD_LOCK_RISE)
			end,
			Size = function()
				return Components.PictureBox(if isEmpty() then Layout.CARD_BOTTLE else Layout.CARD_LOCK)
			end,
			ImageColor3 = function()
				return if isEmpty() then Parts.LOCKED else Palette.White
			end,
			ImageTransparency = function()
				return if isEmpty() then 0.5 else 0.4
			end,
			Visible = function()
				if isNext() then return false end
				local seconds = opening()
				return not seconds or seconds >= Open.POP
			end,
			create("UIScale")({
				Scale = function()
					local since = popped()
					return if since then Motion.OutBack(Progress(since, 0, Open.BOTTLE)) else 1
				end,
			}),
		}),
		Activated = function()
			if not isNext() then return end
			strikeRattle(Timing.RATTLE)
			actions.BuyBagSlot()
		end,
		Children = {
			-- The next slot's padlock, broken open as it comes back bought.
			create("Frame")({
				Name = "Padlock",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return isNext() or isOpening()
				end,
				ZIndex = 5,
				padlock.Build({
					Unlocking = unlocking,
					Turn = rattle,
					Grow = function(): number
						return Timing.LOCK_GROW * hand.Rise()
					end,
					At = ItemCard.PictureAt(Layout.CARD_SIZE) - Vector2.new(0, Layout.CARD_LOCK_RISE),
					Longest = Layout.CARD_LOCK,
					ZIndex = 5,
				}),
			}),
			create("Frame")({
				Name = "Price",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromOffset(Layout.CARD_SIZE.X / 2, Layout.CARD_REFUND_BOTTOM),
				Size = UDim2.fromOffset(Layout.CARD_SIZE.X - 14, 24),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Visible = function()
					return price() ~= nil and priceFade() < 1
				end,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 6),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Components.Picture(EIcons.Gem, {
					LayoutOrder = 1,
					Size = Components.PictureBox(22),
					ImageTransparency = priceFade,
				}),
				Label({
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 22),
					TextSize = 22,
					-- Gold only on the one a press buys now, and on the one just bought as it fades.
					TextColor3 = function()
						if isEmpty() then return Palette.Gold end
						local cost = price()
						return if isNext() and cost and state.Gems() >= cost then Palette.Gold else Palette.Lavender
					end,
					TextTransparency = priceFade,
					AutoLocalize = false,
					Text = function()
						local cost = price()
						return if cost then Components.Commas(cost) else ""
					end,
				}),
			}),
		},
	})
end

-- A cell of the grid built on its turn, a few a frame: a full bag's in one held a phone 0.4 s as the lab opened.
local function inTurn(build: () -> any): Frame
	return create("Frame")({
		Name = "Cell",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Kept.Part(build),
	})
end

local function grid(state: Types.TLabState, actions: Types.TLabActions, shown: () -> number): Frame
	local ids = sorted(state)
	-- The bag's cells after the potions: 0 for each open slot standing empty, then 1, 2 ... for the closed ones.
	local cells = derive(function(): { number }
		local size = PotionsCore.BagSize(state.BagSlots())
		local empty = math.max(size - #ids(), 0)
		local list = table.create(empty + PotionsCore.BAG_MAX - size)
		for at = 1, empty do
			list[at] = 0
		end
		for nth = 1, PotionsCore.BAG_MAX - size do
			list[empty + nth] = nth
		end
		return list
	end)
	local rect = Layout.WINDOW
	-- The first card's way in, for the bar: back from BREW the panel never fades, only the page in it.
	local firstDealt = Parts.Dealt(state, 2, ScreenMotion.Deal(0, 3, 1))
	-- The cards read it for where they stand; it is made with them.
	local window: ScrollingFrame
	local isSeen = Scrollbar.Seen(function()
		return window
	end, function(): number
		return rect.Height + Parts.Lift()
	end, function()
		return Parts.DealFrom(state)
	end)
	window = create("ScrollingFrame")({
		Name = "Window",
		Position = UDim2.fromOffset(-Layout.GLOW_ROOM, 0),
		Size = UDim2.new(1, 2 * Layout.GLOW_ROOM, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Scrollbar.EngineBarHidden,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		CanvasSize = function()
			local rows = math.max(math.ceil((#ids() + #cells()) / Layout.COLUMNS), 1)
			local height = rows * Layout.CARD_SIZE.Y + (rows - 1) * Layout.CARD_GAP + 2 * Layout.WINDOW_PAD
			return UDim2.fromOffset(0, height)
		end,
		ZIndex = 3,
		vide.values(ids, function(potionId: number, index: () -> number)
			return inTurn(function()
				return potionCard(state, actions, potionId, index, function()
					return window
				end, isSeen)
			end)
		end),
		vide.indexes(cells, function(locked: () -> number, at: number)
			return inTurn(function()
				return bagCell(state, actions, locked, function(): number
					return #ids() + at
				end, isSeen)
			end)
		end),
	})

	-- It grows down into the room the panel's rise makes, its top staying with the panel's.
	return create("Frame")({
		Name = "Grid",
		Position = UDim2.fromOffset(rect.Min.X, rect.Min.Y),
		Size = function()
			return UDim2.fromOffset(rect.Width, rect.Height + Parts.Lift())
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		window,
		Scrollbar.Build(window, {
			Length = function(): number
				return rect.Height + Parts.Lift() - 2 * Layout.WINDOW_PAD
			end,
			Shown = function(): number
				return shown() * firstDealt()
			end,
		}, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.SCROLLBAR_X - rect.Min.X, Layout.WINDOW_PAD),
			ZIndex = 4,
		}),
	})
end

-- One of the small slabs at the right of YOUR POTIONS: its word, its kind, whether it can be pressed, and its press.
local function action(
	rect: Rect,
	word: () -> string,
	kind: () -> string,
	isLive: () -> boolean,
	isShown: () -> boolean,
	dealt: () -> number,
	press: () -> ()
): TextButton
	local hand = Hand.React("Operate", isLive)
	-- Lettered in the slab's colour.
	local color = function(): Color3
		return Components.SlabColor(kind())
	end

	return Components.Button({
		Name = "Action",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(rect.Min.X + rect.Width / 2, rect.Min.Y + rect.Height / 2)
		end,
		Size = UDim2.fromOffset(rect.Width, rect.Height),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Visible = isShown,
		Activated = function()
			hand.Commit()
			press()
		end,
		hand.Events,
		-- It grows onto its place on its row, as every button does.
		create("UIScale")({
			Scale = function()
				return dealt() * hand.Scale()
			end,
		}),
		Components.Slab({
			Kind = kind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return if isLive() then 0.6 - 0.3 * hand.Light() else 0.85
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3, rect.Width / rect.Height),
			create("Frame")({
				Name = "Row",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 6),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Lettered.Picture({
					Picture = EIcons.Shard,
					Longest = Layout.ACTION_GLYPH,
					LetterSize = Layout.ACTION_TEXT,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = color,
					LayoutOrder = 1,
					Visible = function()
						return kind() ~= "Steel"
					end,
					ZIndex = 4,
				}),
				-- Translated where the words are made.
				Lettered.Words({
					LayoutOrder = 2,
					Size = Layout.ACTION_TEXT,
					Color = color,
					IsVerbatim = true,
					Text = word,
					ZIndex = 4,
				}),
			}),
		}),
	}) :: TextButton
end

-- What the picked potions give back, all together.
local function pickedRefund(state: Types.TLabState): number
	local total = 0
	local picks = state.DissolvePicks()
	for _, potion in state.Potions() do
		if picks[potion.Id] then
			total += refundOf(potion)
		end
	end
	return total
end

function Potions.Build(state: Types.TLabState, actions: Types.TLabActions, shown: () -> number): { any }
	-- The page's rows from its top: the slots, the potions' title with its count and buttons, the potions.
	local gridTitled = Parts.Titled(state, 2, ScreenMotion.Deal(0, 2, 1))
	local buttons = Parts.Dealt(state, 2, ScreenMotion.Deal(0, 2, 2))
	local picked = derive(function(): number
		local count = 0
		for _ in state.DissolvePicks() do
			count += 1
		end
		return count
	end)
	local info = derive(function(): string
		if state.IsDissolving() then
			if picked() == 0 then return "PICK POTIONS TO DISSOLVE" end
			return Translate.F("+{count} BACK", { count = pickedRefund(state) })
		end
		local count = #state.Potions()
		-- The bag's empty slots stand where this said it on the grid.
		if count == 0 then return "NO POTIONS YET: BREW ONE ON THE BREW PAGE" end
		return Translate.F("{count} / {size} POTIONS", { count = count, size = PotionsCore.BagSize(state.BagSlots()) })
	end)

	local slots = table.create(3)
	for index = 1, 3 do
		slots[index] = vide.show(Kept.InTurn(), function()
			return slot(state, actions, index)
		end)
	end

	return {
		slots,
		Parts.Header("YOUR POTIONS", "", Layout.GRID_HEADER_Y, EIcons.PotionBottle, Palette.Gold, {}, gridTitled),
		Heading.Info({
			Text = info,
			Glyph = derive(function(): string?
				return if state.IsDissolving() and picked() > 0 then EIcons.Shard else nil
			end),
			GlyphWeight = Lettered.GLYPH_WEIGHT,
			Slide = gridTitled.Slide,
			Shown = function()
				return 1 - gridTitled.Faded()
			end,
		}, {
			Position = function()
				local right = if state.IsDissolving() then Layout.CANCEL.Min.X else Layout.DISSOLVE.Min.X
				return UDim2.fromOffset(right - 20, Layout.GRID_HEADER_Y + 14)
			end,
		}),
		action(Layout.CANCEL, function()
			return Translate.T("CANCEL")
		end, function()
			return "Steel"
		end, function()
			return true
		end, state.IsDissolving, buttons, actions.CancelDissolve),
		action(Layout.DISSOLVE, function()
			if not state.IsDissolving() then return Translate.T("DISSOLVE") end
			return if picked() == 0
				then Translate.T("DISSOLVE")
				else Translate.F("DISSOLVE {count}", { count = picked() })
		end, function()
			if not state.IsDissolving() then return "Violet" end
			return if picked() > 0 then "Red" else "Off"
		end, function()
			return not state.IsDissolving() or picked() > 0
		end, function()
			return #state.Potions() > 0 or state.IsDissolving()
		end, buttons, actions.Dissolve),
		vide.show(Kept.InTurn(), function()
			return grid(state, actions, shown)
		end),
	}
end

return Potions
