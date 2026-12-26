--!nonstrict
-- EMOTES (PlanEmotes.md): the wheel the player holds in a match (UI/EmoteWheel), its slots to fill, over every emote as a
-- card: the owned ones first, a locked one dark under its padlock with what to do for it. A card pressed goes on the wheel:
-- into the slot picked, else the first empty one, else it is held and every slot asks for it; pressed again it comes off.
-- One already in another slot changes places. Its picture flies between the card and its slot and strikes it: the slot
-- lights and throws sparks. The avatar on the stage plays the emote pressed (EmotesController/Bodies), and again on PLAY.
--
-- The wheel stands here with all its slots: the four diagonals are sold in their own places (ForSale), each gold under
-- a padlock with its price till it is bought, when it breaks open into an empty slot. A match's wheel has the open ones
-- alone.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
-- By the PlayerScripts path: a second copy of a controller would register twice.
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local Bodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController.Bodies)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local EmoteWheel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteWheel)
local EmoteWheelArt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteWheelArt)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local panelTop = require(script.Parent.Parent.Parent.Parent.Utils.panelTop)
local Bits = require(script.Parent.Bits)
local ForSale = require(script.Parent.ForSale)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Layout = Bits.Layout
local Progress = Motion.Progress
local EMOTES = DataCore.Emotes.ById

-- Px in the panel. The wheel stands as far under the header's rule as OUTFITS' cards, in the middle; under it what the
-- emote under the hand is, a rule, and the cards.
local Look = table.freeze({
	WHEEL = Vector2.new(350, 270),
	-- Its faces reach 334 of its 760 px square from its middle: 361 px across.
	WHEEL_SCALE = 0.54,
	-- The box of a slot for sale's padlock and price, in its slice, and what its sparks fly off as it opens.
	SALE_BOX = 104,
	SALE_SPARKS = Vector2.new(70, 70),
	LINE_Y = 482,
	LINE_HEIGHT = 60,
	-- On two lines, between the wheel and the rule.
	LINE_TWO = 22,
	LINE_LEAST = 20,
	RULE_Y = 514,
	-- The first card as far under that rule as the slots of the other sections stand under theirs.
	CARDS_TOP = 538,
	PICTURE = 96,
	-- A locked card's goal, over the foot of its picture, on up to two lines.
	GOAL_Y = 106,
	GOAL_TEXT = 20,
	GOAL_LEAST = 16,
	GOAL_ROOM = 124,
	-- The brackets round a slot asking for the emote held: a share of its picture's box, so they stay in their slice.
	MARK_SHARE = 0.9,
	MARK_LEG = 16,
	PLAY_WIDTH = 148,
	FOOT_GAP = 22,
	FOOT_SIDE = 20,
})

local Timing = table.freeze({
	-- An emote's picture on its way between its card and its slot: how long, how high its arc (a share of the way, held
	-- to the px after it), and how much bigger it is at the middle of it.
	FLIGHT = 0.3,
	ARC = 0.22,
	ARC_MOST = 70,
	ARC_GROW = 0.22,
	-- It strikes: the slot stays lit this long, over a few sparks (a square ring over a slice's own shape read as a frame).
	LIT = 0.5,
	SPARKS = 11,
	SPARK_BOX = 40,
	-- The wheel's way in after the section comes up.
	WHEEL_DELAY = 0.04,
	-- The slots asking for the emote held: one breath of their brackets.
	ASK = 1.1,
	ASK_GROW = 0.08,
	-- A slot bought stays lit this long from its padlock's going.
	BOUGHT_LIT = 0.9,
	-- The slots for sale call one after another round the wheel, this far apart.
	CALL_STEP = 0.09,
	-- An empty slot's + and a closed one's padlock come in this long after the wheel starts opening.
	MARKS = 0.3,
})

local LINE_LOOK = table.clone(Sentence.Props)
-- Roblox's own words, as every description.
LINE_LOOK.AutoLocalize = nil
LINE_LOOK.RichText = false
LINE_LOOK.TextXAlignment = Enum.TextXAlignment.Center

-- One emote's picture on its way: from where to where in the panel, at what sizes, and the slot it strikes (0: its card).
-- (`IsSwap`: between two slots, its arc to the side, so two changing places go round each other).
type TFlight = {
	From: Vector2,
	FromSize: number,
	To: Vector2,
	ToSize: number,
	Slot: number,
	At: number,
	IsSwap: boolean,
}

-- The emotes by rarity, the rarest first, then in the order they were made.
local LISTED: { TData.TEmote } = table.clone(DataCore.Emotes.All)
table.sort(LISTED, function(first: TData.TEmote, second: TData.TEmote): boolean
	local one, two = ERarities[first.Rarity], ERarities[second.Rarity]
	if one ~= two then return one > two end
	return first.Id < second.Id
end)

local Emotes = {}

-- The emote the foot is about: the one under the hand, else a new one, else the first on the wheel. Reads vide sources.
function Emotes.Focus(state: Types.TEquipmentState): number
	local id = state.Emote()
	if id ~= 0 then return id end
	local new = next(EmotesController.New())
	if new then return new end
	for _, held in state.EmoteLayout() do
		if held ~= 0 then return held end
	end

	return LISTED[1].Id
end

-- The middle of slot `slot`'s picture in the panel, and how big the picture is there.
local function slotAt(slot: number): (Vector2, number)
	local place = EmoteWheelArt[EmotesCore.SLOTS].Slices[slot]
	return Look.WHEEL + place.BareAt * Look.WHEEL_SCALE, place.Bare * Look.WHEEL_SCALE
end

-- One emote's card.
local function card(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	emote: TData.TEmote,
	order: () -> number,
	room: () -> number,
	isNew: () -> boolean,
	isAway: () -> boolean,
	backAt: () -> number,
	dealt: () -> number
): TextButton
	local id = emote.Id
	local isOwned = derive(function(): boolean
		return EmotesController.Owned()[id] == true
	end)
	local isOnWheel = derive(function(): boolean
		return isOwned() and table.find(state.EmoteLayout(), id) ~= nil
	end)
	local isUnderHand = derive(function(): boolean
		return state.Emote() == id
	end)
	local isHeld = derive(function(): boolean
		return state.IsEmoteHeld() and isUnderHand()
	end)
	local held = Hand.Spring(function(): number
		return if isHeld() then 1 else 0
	end, 0.2)
	local shake = Bits.Jolt(state, function(): boolean
		return isUnderHand() and not isOwned()
	end)
	local first = Layout.HEADER.X + Layout.CARD.X / 2
	local last = first + (Layout.COLUMNS - 1) * Layout.CARD_STEP.X
	local corner = ItemCard.TopRight(Layout.CARD.X)
	local accent = Theme.Rarities[emote.Rarity].Accent

	return ItemCard.Build({
		Name = `Emote{id}`,
		Size = Layout.CARD,
		Position = function()
			local index = order() - 1
			local x = first + index % Layout.COLUMNS * Layout.CARD_STEP.X
			local y = Layout.CARD_TOP + index // Layout.COLUMNS * Layout.CARD_STEP.Y + Layout.CARD.Y / 2
			return UDim2.fromOffset(Scrollbar.Spread(x, first, last, room()), y)
		end,
		Hand = Hand.React("Take", isOwned),
		Accent = accent,
		Title = function(): string
			return if isHeld() then "PICK A SLOT" else emote.Title
		end,
		Lit = function(): number
			return if isOwned() then 1 else 0
		end,
		IsSelected = isUnderHand,
		Grown = function()
			return Motion.Decelerate(dealt())
		end,
		Sheen = dealt,
		GlowLift = function(): number
			return 0.3 * held()
		end,
		-- Its picture back from the wheel lands on it.
		Flash = function(): number
			local at = backAt()
			return if state.Now() < at then 0 else Motion.Fade(state.Now(), at, Bits.Timing.FLASH)
		end,
		Ring = function(): number
			return Progress(state.Now(), backAt(), Bits.Timing.RING)
		end,
		Picture = create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.PICTURE_BOX, Layout.PICTURE_BOX),
			BackgroundTransparency = 1,
			ZIndex = 4,
			Components.Picture(emote.Icon, {
				Name = "Icon",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, 0, 0.5, if isOwned() then 0 else -14)
				end,
				Size = function()
					return Components.PictureBox(if isOwned() then Look.PICTURE else Look.PICTURE - 24)
				end,
				ImageColor3 = function(): Color3
					return if isOwned() then Palette.White else Parts.LOCKED_TINT
				end,
				-- While it is on its way to the wheel its shadow stays.
				ImageTransparency = function(): number
					if not isOwned() then return Parts.LOCKED_TRANSPARENCY end
					return if isAway() then 0.75 else 0
				end,
				ZIndex = 5,
			}),
		}),
		Children = {
			Parts.Badge("Lock", ItemCard.BADGE, {
				Name = "Lock",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(corner.X + shake(), corner.Y)
				end,
				Visible = function()
					return not isOwned()
				end,
				ZIndex = 6,
			}),
			Parts.Badge("Check", ItemCard.BADGE, {
				Name = "OnWheel",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(corner.X, corner.Y),
				Visible = function()
					return isOnWheel() and not isAway()
				end,
				ZIndex = 6,
			}),
			-- What to do for a locked one.
			Bits.Label({
				Name = "Goal",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.CARD.X / 2, Look.GOAL_Y),
				-- Two lines at its full size, or three at its least: a line that does not fit is not drawn.
				Size = UDim2.fromOffset(Look.GOAL_ROOM, 3 * Look.GOAL_LEAST + 6),
				TextSize = TextFit.Fit(emote.Goal, Look.GOAL_TEXT, 2 * Look.GOAL_ROOM - 40, Look.GOAL_LEAST),
				TextWrapped = true,
				LineHeight = 0.95,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Palette.Gold,
				Text = emote.Goal,
				Visible = function()
					return not isOwned()
				end,
				ZIndex = 6,
				create("UIStroke")({ Color = Palette.Ink, Transparency = 0.15, Thickness = 2 }),
			}),
			Parts.NewRibbon(function(): boolean
				return isNew() and dealt() >= 1
			end),
		},
		Activated = function()
			actions.PressEmote(id)
		end,
	})
end

-- A slot of the wheel that is sold: whether it stands gold as one for sale (till its padlock goes), how long ago its
-- padlock went (nil: not on this visit), the rattle a press gives it, and what is drawn over its slice, built once it
-- is closed.
type TClosed = {
	IsForSale: () -> boolean,
	Popped: () -> number?,
	Strike: () -> (),
	Face: any,
}

local function closedSlot(
	state: Types.TEquipmentState,
	slot: number,
	isUnderHand: () -> boolean,
	areMarksIn: () -> boolean
): TClosed
	local sold = ForSale.Slot({
		Now = state.Now,
		KindOf = function(): ForSale.TKind
			if state.EmoteLayout()[slot] ~= EmotesCore.CLOSED then return "Open" end
			return if state.IsEmoteSlotSold() then "Buy" else "Locked"
		end,
		OpenedAt = state.EmoteOpenedAt,
		IsBuying = function(): boolean
			return state.IsBuyingEmoteSlot() and state.EmoteSlotAsked() == slot
		end,
		CallAt = function(): number
			return state.EmoteCallAt() + (slot // 2 - 1) * Timing.CALL_STEP
		end,
	}, slot)
	local isOpening = derive(function(): boolean
		return sold.Kind() == "Open" and sold.Opening() ~= nil
	end)
	local rise = Hand.Spring(function(): number
		return if isUnderHand() then 1 else 0
	end, 0.2)
	local at = slotAt(slot)

	return {
		IsForSale = derive(function(): boolean
			return sold.Kind() == "Buy" or (isOpening() and sold.Popped() == nil)
		end),
		Popped = sold.Popped,
		Strike = sold.Strike,
		Face = vide.show(
			Kept.InTurn(function(): boolean
				return sold.Kind() ~= "Open"
			end),
			function(): Instance
				return create("Frame")({
					Name = `Closed{slot}`,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y)),
					Size = UDim2.fromOffset(Look.SALE_BOX, Look.SALE_BOX),
					BackgroundTransparency = 1,
					Visible = function(): boolean
						return (sold.Kind() ~= "Open" or isOpening()) and areMarksIn()
					end,
					ZIndex = 7,
					ForSale.Lock(sold, EmotesCore.SLOT_ROBUX, Look.SALE_BOX, rise),
					create("Frame")({
						Name = "Sparks",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ZIndex = 8,
						vide.show(Kept.Opened(isOpening), function()
							return ForSale.OpenSparks(sold, slot, Look.SALE_SPARKS)
						end),
					}),
				})
			end
		),
	}
end

-- The foot: PUT ON THE WHEEL, TAKE OFF, PICK A SLOT while it is held, or what a locked one asks for; and PLAY, which the
-- avatar does again.
local function foot(state: Types.TEquipmentState, actions: Types.TEquipmentActions, isOn: () -> boolean): { Instance }
	local focus = derive(function(): number
		return Emotes.Focus(state)
	end)
	local what = derive(function(): "Locked" | "Held" | "On" | "Off"
		local id = focus()
		if not EmotesController.Owned()[id] then return "Locked" end
		if state.IsEmoteHeld() then return "Held" end
		local at = table.find(state.EmoteLayout(), id)
		local slot = state.EmoteSlot()
		return if at and (slot == 0 or slot == at) then "On" else "Off"
	end)
	local kind = function(): string
		local current = what()
		if current == "Locked" then return "Off" end
		if current == "Held" then return "Gold" end
		return if current == "On" then "Red" else "Go"
	end
	local width = Layout.FOOT.X - Look.PLAY_WIDTH - Look.FOOT_GAP
	local y = -Layout.FOOT_FROM_BOTTOM + Layout.FOOT.Y / 2

	return {
		Bits.Pressable({
			Name = "EmoteFoot",
			Face = Components.Slab,
			FaceSpec = { Kind = kind, Marks = true, Brackets = true },
			Hand = Hand.React("Operate", function(): boolean
				return what() ~= "Locked"
			end),
			Dealt = Bits.Dealt(state, 0.1),
			Jolt = Bits.Jolt(state, isOn),
			Activated = function()
				actions.PressEmote(focus())
			end,
			Visible = isOn,
			Position = UDim2.new(0, Layout.HEADER.X + width / 2, 1, y),
			Size = Vector2.new(width, Layout.FOOT.Y),
			Children = {
				Bits.GlyphWord(
					function(): string
						return if what() == "Locked" then EIcons.Lock else EIcons.Emotes
					end,
					function(): string
						local current = what()
						if current == "Locked" then
							local emote = EMOTES[focus()]
							return if emote then emote.Goal else ""
						end
						if current == "Held" then return "PICK A SLOT" end
						return if current == "On" then "TAKE OFF" else "PUT ON WHEEL"
					end,
					30,
					30,
					{
						-- A goal's words are longer than any other button's.
						Room = width - 2 * Look.FOOT_SIDE,
						Glyph = {
							Visible = function(): boolean
								return what() == "Locked"
							end,
						},
						Word = {
							Color = function(): Color3
								return Components.SlabColor(kind())
							end,
						},
					}
				),
			},
		}),
		Bits.Pressable({
			Name = "PlayEmote",
			Face = Components.DarkPlate,
			FaceSpec = { Brackets = true },
			Hand = Hand.React("Operate"),
			Dealt = Bits.Dealt(state, 0.14),
			Activated = actions.PlayEmote,
			Visible = isOn,
			Position = UDim2.new(0, Layout.HEADER.X + width + Look.FOOT_GAP + Look.PLAY_WIDTH / 2, 1, y),
			Size = Vector2.new(Look.PLAY_WIDTH, Layout.FOOT.Y),
			Children = { Bits.GlyphWord(nil, "PLAY", 25, 0) },
		}),
	}
end

-- Has the stage's avatar play the emote last asked for, once, while the section is on show; let go as it is left.
local function preview(state: Types.TEquipmentState, isOnShow: () -> boolean)
	local ending: (() -> ())? = nil
	local playedAt = -math.huge
	local function stop()
		local stopping = ending
		ending = nil
		if stopping then stopping() end
	end
	vide.effect(function()
		local copy = if isOnShow() then state.StageCopy() else nil
		local asked = state.EmotePlay()
		vide.untrack(function()
			if not copy then
				stop()
				return
			end
			if asked.Emote == 0 or asked.At == playedAt then return end
			playedAt = asked.At
			stop()
			ending = Bodies.Preview(copy, asked.Emote)
		end)
	end)
	vide.cleanup(stop)
end

function Emotes.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions, height: () -> number): Frame
	local isOn = function(): boolean
		return state.Section() == "Emotes"
	end
	local isOnShow = derive(function(): boolean
		return isOn() and state.IsShown() and state.Mode() == "Cosmetics"
	end)
	preview(state, isOnShow)
	-- Its gestures run only while it is drawn (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)

	-- The emotes NEW on this visit: their ribbons stay up while the screen does, though the server hears at once.
	local newOnVisit = source({} :: { [number]: boolean })
	vide.effect(function()
		if not isOnShow() then return end
		local fresh = EmotesController.New()
		vide.untrack(function()
			if not next(fresh) then return end
			local visit = table.clone(newOnVisit())
			for id in fresh do
				visit[id] = true
				EmotesController.MarkSeen(id)
			end
			newOnVisit(visit)
		end)
	end)
	vide.effect(function()
		if state.IsScreenUp() then return end
		vide.untrack(function()
			newOnVisit({})
		end)
	end)

	-- The owned first, each part the rarest first.
	local orderOf = derive(function(): { [number]: number }
		local owned = EmotesController.Owned()
		local order, count = {}, 0
		for _, isFirst in { true, false } do
			for _, emote in LISTED do
				if (owned[emote.Id] == true) ~= isFirst then continue end
				count += 1
				order[emote.Id] = count
			end
		end
		return order
	end)

	-- ============================== The pictures' flights ==============================

	local window: ScrollingFrame? = nil
	local room = source(1)
	local cardsTop = Look.CARDS_TOP - Layout.CARD_TOP
	local function cardAt(id: number): (Vector2, number)
		local index = (orderOf()[id] or 1) - 1
		local first = Layout.HEADER.X + Layout.CARD.X / 2
		local last = first + (Layout.COLUMNS - 1) * Layout.CARD_STEP.X
		local scrolled = if window then window.CanvasPosition.Y / math.max(Scrollbar.Units(window), 0.01) else 0
		local y = cardsTop + Layout.CARD_TOP + index // Layout.COLUMNS * Layout.CARD_STEP.Y - scrolled
		local x = Scrollbar.Spread(first + index % Layout.COLUMNS * Layout.CARD_STEP.X, first, last, room())
		return Vector2.new(x, y) + Vector2.new(0, ItemCard.PictureAt(Layout.CARD).Y), Look.PICTURE
	end

	-- Where emote `id`'s picture stands: in slot `slot`, or on its card (0).
	local function spotOf(slot: number, id: number): (Vector2, number)
		if slot ~= 0 then return slotAt(slot) end
		return cardAt(id)
	end

	-- Each emote's last flight, by Id. The wheel changing (by the hand, or by the server putting a refusal right) sends
	-- every emote that moved on its way; the first wheel drawn, and one the page did not show change, stands as it is.
	local flights = source({} :: { [number]: TFlight })
	local was = vide.untrack(state.EmoteLayout)
	vide.effect(function()
		local layout = state.EmoteLayout()
		vide.untrack(function()
			local before = was
			was = layout
			if not isOnShow() or #before ~= #layout then return end
			local now = UiClock.Now()
			local updated = table.clone(flights())
			local hasLanding = false
			for _, emote in LISTED do
				local id = emote.Id
				local from, to = table.find(before, id) or 0, table.find(layout, id) or 0
				if from == to then continue end
				local fromAt, fromSize = spotOf(from, id)
				local toAt, toSize = spotOf(to, id)
				updated[id] = {
					From = fromAt,
					FromSize = fromSize,
					To = toAt,
					ToSize = toSize,
					Slot = to,
					At = now,
					IsSwap = from ~= 0 and to ~= 0,
				}
				hasLanding = hasLanding or to ~= 0
			end
			flights(updated)
			actions.Stir(Timing.FLIGHT + Timing.LIT + ForSale.SPARK_SECONDS)
			if not hasLanding then return end
			task.delay(Timing.FLIGHT, function()
				if isOnShow() then uiSounds.Play("Stamp") end
			end)
		end)
	end)
	local function flightOf(id: number): () -> TFlight?
		return derive(function(): TFlight?
			return flights()[id]
		end)
	end
	-- Whether the emote in each slot is still on its way there: the slot waits empty for it.
	local landing = derive(function(): { [number]: boolean }
		local waiting = {}
		for id, flight in flights() do
			if flight.Slot ~= 0 and state.Now() < flight.At + Timing.FLIGHT then waiting[id] = true end
		end
		return waiting
	end)
	-- As a string, so the wheel hears of it only when it changed (a table is always a new one).
	local landingKey = derive(function(): string
		local ids = {}
		for id in landing() do
			table.insert(ids, id)
		end
		table.sort(ids)
		return table.concat(ids, ",")
	end)
	-- The slot just struck, lit for a moment, 0 for none.
	local struck = derive(function(): number
		local slot, latest = 0, -math.huge
		for _, flight in flights() do
			local lands = flight.At + Timing.FLIGHT
			local since = state.Now() - lands
			if flight.Slot ~= 0 and since >= 0 and since < Timing.LIT and lands > latest then
				slot, latest = flight.Slot, lands
			end
		end
		return slot
	end)

	-- ============================== The wheel ==============================

	local hovered = source(0)
	local holder: Frame? = nil
	local function point()
		local frame = holder
		-- A finger points at nothing: it presses.
		if not frame or frame.AbsoluteSize.X <= 0 or Pad.IsTouch() then return end
		local at = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		local from = at - (frame.AbsolutePosition + frame.AbsoluteSize / 2)
		local slot = EmoteWheel.SliceAt(from * (EmoteWheel.SIDE / frame.AbsoluteSize.X), EmotesCore.SLOTS) or 0
		if hovered() == slot then return end
		hovered(slot)
		if slot ~= 0 then SoundsCore.PlayHover() end
		actions.Stir(EmoteWheel.PICK_SECONDS)
	end
	local doubles = {}
	for slot = 1, EmotesCore.SLOTS do
		doubles[slot] = Hand.Doubled()
	end
	local openedAt = derive(function(): number
		return math.max(Parts.DealtAt(state), state.SectionAt()) + Timing.WHEEL_DELAY
	end)
	local areMarksIn = derive(function(): boolean
		return state.Now() >= openedAt() + Timing.MARKS
	end)

	-- The slots sold, by slot; and the one just bought, lit for a moment as its padlock goes, 0 for none.
	local closed: { [number]: TClosed } = {}
	local closedFaces = {}
	for slot = 1, EmotesCore.SLOTS do
		if EmotesCore.IsOpen(nil, slot) then continue end
		local made = closedSlot(state, slot, function(): boolean
			return hovered() == slot
		end, areMarksIn)
		closed[slot] = made
		table.insert(closedFaces, made.Face)
	end
	local bought = derive(function(): number
		for slot, made in closed do
			local since = made.Popped()
			if since and since < Timing.BOUGHT_LIT then return slot end
		end
		return 0
	end)

	-- On a turn of its own, as its marks are: with the page it held a phone 0.2 s.
	local wheel = Kept.Part(function()
		-- The match's wheel has other sheets, with fewer slots.
		task.spawn(EmoteWheel.Preload, table.create(EmotesCore.SLOTS, 0))
		return EmoteWheel.Build({
			Slots = derive(function(): { EmoteWheel.TSlot }
				landingKey()
				local waiting = vide.untrack(landing)
				local layout, owned = state.EmoteLayout(), EmotesController.Owned()
				local slots = table.create(EmotesCore.SLOTS)
				for slot = 1, EmotesCore.SLOTS do
					local id = layout[slot] or 0
					local emote = if waiting[id] then nil else EMOTES[id]
					local isForSale = closed[slot] ~= nil and closed[slot].IsForSale()
					slots[slot] = { Emote = emote, IsOwned = emote ~= nil and owned[id] == true, IsForSale = isForSale }
				end
				return slots
			end),
			Picked = derive(function(): number
				if bought() ~= 0 then return bought() end
				if struck() ~= 0 then return struck() end
				return if hovered() ~= 0 then hovered() else state.EmoteSlot()
			end),
			Now = state.Now,
			OpenedAt = openedAt,
			LetGoAt = function(): number
				return math.huge
			end,
			Played = function(): number
				return 0
			end,
			Hub = function(): "None"
				return "None"
			end,
			Pressed = function(slot: number?)
				if not slot then return end
				if slot == 0 then
					if state.EmoteSlot() ~= 0 then actions.PressEmoteSlot(state.EmoteSlot(), false) end
					return
				end
				SoundsCore.PlayClick()
				if closed[slot] then closed[slot].Strike() end
				actions.PressEmoteSlot(slot, doubles[slot]())
			end,
			LightsAll = true,
			HasWords = false,
		})
	end)

	-- The slots asking for the emote held breathe on a clock of their own, which runs only then.
	local asking = source(0)
	local isAsking = derive(function(): boolean
		return isOnShow() and state.IsEmoteHeld()
	end)
	vide.effect(function()
		if not isAsking() then return end
		UiClock.Wake(function(now: number): boolean
			asking(now)
			return vide.untrack(isAsking)
		end)
	end)
	local breath = derive(function(): number
		if not isAsking() then return 0 end
		return 0.5 - 0.5 * math.cos(asking() / Timing.ASK * 2 * math.pi)
	end)
	local marks = table.create(EmotesCore.SLOTS)
	for slot = 1, EmotesCore.SLOTS do
		local at, size = slotAt(slot)
		local side = math.round(size * Look.MARK_SHARE)
		local isEmpty = derive(function(): boolean
			return state.EmoteLayout()[slot] == 0 and (closed[slot] == nil or not closed[slot].IsForSale())
		end)
		marks[slot] = Kept.Part(function()
			return create("Frame")({
				Name = `Mark{slot}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y)),
				Size = UDim2.fromOffset(side, side),
				BackgroundTransparency = 1,
				Visible = function()
					local isOpen = state.EmoteLayout()[slot] ~= EmotesCore.CLOSED
					return isOpen and (isAsking() or isEmpty()) and areMarksIn()
				end,
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.ASK_GROW * breath()
					end,
				}),
				Components.Brackets(nil, function(): number
					return if isAsking() then 0.35 - 0.35 * breath() else 1
				end, Look.MARK_LEG),
				-- An empty slot's +, as every empty slot's of the locker; one just bought grows in as its padlock goes.
				Bits.Label({
					Name = "Plus",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(80, 80),
					Text = "+",
					TextSize = 56,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextColor3 = Palette.Lavender,
					TextTransparency = 0.2,
					Visible = isEmpty,
					create("UIScale")({
						Scale = function()
							local since = if closed[slot] then closed[slot].Popped() else nil
							return if since then Motion.OutBack(Progress(since, 0, ForSale.Open.PLUS)) else 1
						end,
					}),
				}),
			})
		end)
	end

	-- ============================== The flying pictures ==============================

	local flying = table.create(#LISTED)
	for index, emote in LISTED do
		local flight = flightOf(emote.Id)
		local accent = Theme.Rarities[emote.Rarity].Accent
		-- Seconds since it set out, nil for one that never flew.
		local since = function(): number?
			local current = flight()
			return if current then state.Now() - current.At else nil
		end
		local travel = derive(function(): number
			local seconds = since()
			return if seconds then math.clamp(seconds / Timing.FLIGHT, 0, 1) else 1
		end)
		local hit = function(): number?
			local current, seconds = flight(), since()
			if not current or not seconds or current.Slot == 0 or seconds < Timing.FLIGHT then return nil end
			return seconds - Timing.FLIGHT
		end

		-- Made as it first flies: every emote's, its sparks with it, was most of what the page took to build.
		flying[index] = vide.show(
			Kept.Opened(function(): boolean
				return flight() ~= nil
			end),
			function()
				return {
					Components.Picture(emote.Icon, {
						Name = `Flying{emote.Id}`,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = function()
							local current = flight()
							if not current then return UDim2.new() end
							local t = travel()
							-- Off with a throw, faster as it strikes.
							local eased = t * t * (1.4 - 0.4 * t)
							local way = current.To - current.From
							local arc = math.min(Timing.ARC * way.Magnitude, Timing.ARC_MOST)
							local up = if current.IsSwap then Vector2.new(way.Y, -way.X).Unit else -Vector2.yAxis
							local at = current.From + way * eased + up * arc * math.sin(math.pi * eased)
							return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
						end,
						Size = function()
							local current = flight()
							if not current then return UDim2.new() end
							local t = travel()
							local size = Motion.Lerp(current.FromSize, current.ToSize, t)
							return Components.PictureBox(size * (1 + Timing.ARC_GROW * math.sin(math.pi * t)))
						end,
						Visible = derive(function(): boolean
							return travel() < 1
						end),
						ZIndex = 9,
					}),
					-- What it throws as it strikes its slot: a few sparks in its rarity's colour.
					create("Frame")({
						Name = `Strike{emote.Id}`,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = function()
							local current = flight()
							return if current then UDim2.fromOffset(current.To.X, current.To.Y) else UDim2.new()
						end,
						Size = UDim2.fromOffset(Timing.SPARK_BOX, Timing.SPARK_BOX),
						BackgroundTransparency = 1,
						Visible = derive(function(): boolean
							local seconds = hit()
							return seconds ~= nil and seconds < ForSale.SPARK_SECONDS
						end),
						ZIndex = 8,
						ForSale.Sparks(
							hit,
							{ accent, Palette.White, accent:Lerp(Palette.White, 0.45) },
							Timing.SPARKS,
							200 + index,
							Vector2.new(Timing.SPARK_BOX, Timing.SPARK_BOX)
						),
					}),
				}
			end
		)
	end

	-- ============================== The cards ==============================

	local cards = table.create(#LISTED)
	for index, emote in LISTED do
		local id = emote.Id
		local flight = flightOf(id)
		local delay = ScreenMotion.Deal(0.06, (index - 1) // Layout.COLUMNS + 1, (index - 1) % Layout.COLUMNS + 1)
		cards[index] = vide.show(Kept.InTurn(), function(): Instance
			return card(
				state,
				actions,
				emote,
				function(): number
					return orderOf()[id] or 1
				end,
				room,
				function(): boolean
					return newOnVisit()[id] == true
				end,
				derive(function(): boolean
					local current = flight()
					return current ~= nil and state.Now() < current.At + Timing.FLIGHT
				end),
				function(): number
					local current = flight()
					return if current and current.Slot == 0 then current.At + Timing.FLIGHT else -math.huge
				end,
				Bits.Dealt(state, delay)
			)
		end)
	end
	local rows = math.ceil(#LISTED / Layout.COLUMNS)
	local cardsHolder, scroller = Scrollbar.Window({
		Name = "EmoteCards",
		Width = Layout.PANEL_SIZE.X,
		Top = cardsTop,
		Height = function()
			return height() - Layout.FOOT_FROM_BOTTOM - 20 - cardsTop
		end,
		Canvas = Layout.CARD_TOP + (rows - 1) * Layout.CARD_STEP.Y + Layout.CARD.Y + Scrollbar.Room.UNDER,
		Shown = function(): number
			return if isOn() then 1 else 0
		end,
		Room = room,
	}, cards)
	window = scroller

	local line = derive(function(): string
		local emote = EMOTES[Emotes.Focus(state)]
		return if emote then emote.Description else ""
	end)
	local lineIn = Bits.Dealt(state, 0.08)

	return create("Frame")({
		Name = "Emotes",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 3,
		-- The pad walks the wheel's slots by this name (LobbyController's List).
		create("Frame")({
			Name = "EmoteSlots",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Look.WHEEL.X, Look.WHEEL.Y),
			Size = UDim2.fromOffset(EmoteWheel.SIDE * Look.WHEEL_SCALE, EmoteWheel.SIDE * Look.WHEEL_SCALE),
			BackgroundTransparency = 1,
			ZIndex = 4,
			-- The pad's selection points at a slot as the mouse does.
			vide.action(function(instance: Instance)
				local following = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
					local selected = GuiService.SelectedObject
					if not selected or not selected:IsDescendantOf(instance) then
						if Pad.IsActive() then hovered(0) end
						return
					end
					hovered(tonumber(string.match(selected.Name, "%d+$")) or 0)
					actions.Stir(EmoteWheel.PICK_SECONDS)
				end)
				vide.cleanup(function()
					following:Disconnect()
				end)
			end),
			MouseMoved = point,
			MouseLeave = function()
				hovered(0)
				actions.Stir(EmoteWheel.PICK_SECONDS)
			end,
			vide.action(function(instance: Instance)
				holder = instance :: Frame
			end),
			create("Frame")({
				Name = "Scaled",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(EmoteWheel.SIDE, EmoteWheel.SIDE),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = Look.WHEEL_SCALE }),
				wheel,
			}),
		}),
		marks,
		closedFaces,
		create("TextLabel")({
			Name = "Line",
			LINE_LOOK,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.PANEL_SIZE.X / 2, Look.LINE_Y),
			-- Two even lines, never a word alone on the second.
			Size = function()
				return UDim2.fromOffset(Sentence.Wrap(Translate.T(line()), Layout.RULE_WIDTH, 1), Look.LINE_HEIGHT)
			end,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextSize = derive(function(): number
				local words = Translate.T(line())
				local size = Sentence.Size(words, Layout.RULE_WIDTH, 2, Look.LINE_LEAST, 1)
				if Sentence.Lines(words, Layout.RULE_WIDTH, 2, 1) == 1 then return size end
				return math.min(size, Look.LINE_TWO)
			end),
			TextTransparency = function(): number
				return 1 - Motion.Out(lineIn())
			end,
			Text = line,
			ZIndex = 4,
		}),
		Heading.Rule({
			Width = Layout.RULE_WIDTH,
			Drawn = function()
				return Motion.Decelerate(lineIn())
			end,
			Scale = panelTop.Scale,
		}, {
			Position = UDim2.fromOffset(Layout.HEADER.X, Look.RULE_Y),
			ZIndex = 4,
		}),
		cardsHolder,
		flying,
		Kept.Part(function()
			return foot(state, actions, isOn)
		end),
	})
end

return Emotes
