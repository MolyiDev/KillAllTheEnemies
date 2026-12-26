--!nonstrict
-- The offer card over another screen (UI.md, "The offer card"): a bundle's slab on the weapons or classes screen opens
-- its bundle's shop card, a pass's unlock (the painting's COLORS) its pass's card, and a gun Roblox Plus members get
-- free opens the Plus card. Over a dim the card drops in as the shop's do, its price and gift (or GET PLUS) grow in
-- under it, and EXIT stands where every screen's is, over the dim, going back one step; a click on the dim shuts it too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Dialog = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Dialog)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local Cards = require(script.Parent.Cards)
local Gift = require(script.Parent.Gift)
local Motes = require(script.Parent.Motes)
local Parts = require(script.Parent.Parts)
local TrialWords = require(script.Parent.TrialWords)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label

-- In his 1920 x 1080.
local Layout = table.freeze({
	WIDTH = 1920,
	-- The card's top: the hero's 440 tall under the HUD's rows, a bundle's 520 a little higher, a pass's 240 lower, so
	-- its price stands about where the others' do.
	CARD_TOP = 190,
	TALL_CARD_TOP = 150,
	PASS_CARD_TOP = 300,
	-- The row under the card: its middle this far under the card's bottom, over EXIT.
	ROW_GAP = 112,
	PRICE = Vector2.new(440, 116),
	PRICE_TEXT = 52,
	-- TRY between the gift and the price (Parts.Try), as tall as the price.
	TRY_WIDTH = 340,
	-- GET PLUS: its big word and mark, and the line under them.
	PLUS = Vector2.new(660, 132),
	PLUS_TEXT = 54,
	PLUS_MARK = 54,
	PLUS_LINE = 24,
})

local Timing = table.freeze({
	-- The dim, over the screen behind and under the card.
	DIM = 0.55,
	DIM_IN = 0.25,
	-- The card deals in at once; the buttons under it grow in as it lands, one after another.
	CARD_DELAY = 0.04,
	CARD_IN = ScreenMotion.Timing.DEAL,
	ROW_DELAY = 0.24,
	ROW_STAGGER = 0.06,
	-- The light crosses the button that sells every CALL_EVERY seconds the card is up, CALL_AT into each.
	CALL_EVERY = 3.5,
	CALL_AT = 1.6,
	CALL = 0.6,
	-- A press on GET PLUS goes in while Roblox's prompt is up.
	WAIT_PRESS = 0.2,
})

-- The key a gun's Plus card is shown under (Types.TShopState.Popup); an offer's is its Name.
local PLUS_PREFIX = "Plus:"
-- The bundles with a card of their own (the class bundles are hero pages: Cards.Bundle), by offer Name.
-- The store's exclusive weapon, its card the shop's own (Cards.Shark).
local SHARK = "SharkLauncher"
local BUNDLE_CARDS = table.freeze({
	StarterPack = Cards.StarterPack,
	ArsenalBundle = Cards.Arsenal,
})

local Popup = {}

Popup.LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS
-- When the card lands (its reveal sounds, its burst is thrown) and the buttons grow in (a deal), after it opens.
Popup.LAND_AT = Timing.CARD_DELAY + 0.22
Popup.ROW_AT = Timing.ROW_DELAY

-- The key of gun `gunId`'s Plus card.
function Popup.PlusKey(gunId: number): string
	return `{PLUS_PREFIX}{gunId}`
end

-- The gun a key's Plus card is for, nil for an offer's.
function Popup.GunOf(key: string): number?
	if string.sub(key, 1, #PLUS_PREFIX) ~= PLUS_PREFIX then return nil end
	return tonumber(string.sub(key, #PLUS_PREFIX + 1))
end

-- Whether an offer's card can be shown here: a class bundle's page, a bundle card of its own or a pass's.
function Popup.CanShow(name: string): boolean
	local offer = ShopCore.ByName[name]
	return name == SHARK
		or Cards.HasPage(name)
		or BUNDLE_CARDS[name] ~= nil
		or (offer ~= nil and offer.Section == "Passes")
end

-- Seconds since it opened or shut, held once its gestures are over.
local function elapsedOf(state: Types.TShopState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.PopupAt(), 2)
	end)
end

-- 0 to 1: a button under the card growing in at `at` with a little overshoot, shrinking away as it shuts. Never under
-- a group: it moves under the hand.
local function grownOf(state: Types.TShopState, elapsed: () -> number, at: number): () -> number
	return derive(function(): number
		if state.IsPopupUp() then return Motion.OutBack(Progress(elapsed(), at, ScreenMotion.Timing.DEAL)) end
		return 1 - Motion.Accelerate(Progress(elapsed(), 0, ScreenMotion.Timing.OUT))
	end)
end

-- 0 to 1: the card's dim and its particles, in as it opens and out as it shuts.
local function shownOf(state: Types.TShopState, elapsed: () -> number): () -> number
	return derive(function(): number
		if state.IsPopupUp() then return Motion.Out(Progress(elapsed(), 0, Timing.DIM_IN)) end
		return 1 - Progress(elapsed(), 0, ScreenMotion.Timing.OUT)
	end)
end

-- The light's travel across the button that sells, off the card's idle clock (1 between crossings).
local function callOf(state: Types.TShopState): () -> number
	return derive(function(): number
		local t = ((state.PopupClock() - state.PopupOpenedAt()) % Timing.CALL_EVERY - Timing.CALL_AT) / Timing.CALL
		return if t > 0 and t < 1 then t else 1
	end)
end

-- GET PLUS, under the Plus card: Roblox Plus's mark and GET PLUS in violet, THEN CLAIM IT FOR FREE under them; for a
-- member CLAIM FREE in green. It goes in while Roblox's prompt is up, and turns with a cheer the moment the player
-- becomes a member.
local function plusButton(
	state: Types.TShopState,
	actions: Types.TShopActions,
	center: Vector2,
	grown: () -> number,
	called: () -> number
): TextButton
	local size = Layout.PLUS
	local hand = Hand.React("Take")
	local cheer = Parts.Cheer(state, Parts.PLUS)
	local pressed = Parts.Since(state, state.PressedAt, Parts.PLUS)
	local isWaiting = derive(function(): boolean
		return state.PressedAt()[Parts.PLUS] ~= nil
	end)
	local isMember = state.IsPlusMember
	local plusKind = function(): string
		return if isMember() then "Go" else "Violet"
	end
	local plusColor = function(): Color3
		return Components.SlabColor(plusKind())
	end

	-- The big word with its mark: each look's own, one shown.
	local function headline(word: string, mark: string, isShown: () -> boolean): Frame
		return create("Frame")({
			Name = word,
			LayoutOrder = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.PLUS_TEXT),
			BackgroundTransparency = 1,
			Visible = isShown,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 14),
			}),
			Components.Mark(mark, Layout.PLUS_MARK, nil, { LayoutOrder = 1, ZIndex = 5 }),
			Lettered.Tracked({
				Text = word,
				Size = Layout.PLUS_TEXT,
				Tracking = 2,
				Color = plusColor,
				LayoutOrder = 2,
				ZIndex = 5,
			}),
		})
	end

	return Components.Button({
		Name = "Plus",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(center.X, center.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Activated = function()
			hand.Commit()
			if isMember() then
				actions.ClaimPlus()
			else
				actions.GetPlus()
			end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local wait = if isWaiting()
					then 0.04 + 0.03 * Motion.Bump(math.min(pressed() / Timing.WAIT_PRESS, 1))
					else 0
				return grown() * hand.Scale() * (1 - wait) * (1 + 0.1 * cheer.Punch())
			end,
		}),
		Components.Slab({
			Kind = plusKind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return math.max(0.5 - 0.3 * hand.Light() - 0.4 * cheer.Flash(), 0)
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, called), 3, size.X / size.Y),
			Parts.CheerLayers(cheer, 3, 8),
			create("Frame")({
				Name = "Words",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				}),
				headline("GET PLUS", "Plus", function()
					return not isMember()
				end),
				headline("CLAIM FREE", EIcons.GiftBox, isMember),
				Label({
					Name = "Line",
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.PLUS_LINE),
					FontFace = Font.DisplayBold,
					TextSize = Layout.PLUS_LINE,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextColor3 = Palette.White,
					TextTransparency = 0.1,
					Text = function()
						return if isMember() then "YOU'RE A MEMBER: IT'S YOURS TO KEEP" else "THEN CLAIM IT FOR FREE"
					end,
					ZIndex = 5,
				}),
			}),
		}),
	}) :: TextButton
end

-- The card and what is under it, for the popup's key: built when it opens, gone when it has left.
local function content(state: Types.TShopState, actions: Types.TShopActions, key: string): { Instance }
	local elapsed = elapsedOf(state)
	local gunId = Popup.GunOf(key)
	local offer = if gunId then nil else ShopCore.ByName[key]
	local isFeatured = gunId ~= nil or key == SHARK or Cards.HasPage(key)
	local isPass = offer ~= nil and offer.Section == "Passes"
	-- VIP's card is drawn across the row, as in the shop.
	local isWidePass = isPass and key == "Vip"
	local size = if Cards.HasPage(key)
		then Cards.HeroSize()
		elseif isFeatured then Cards.Layout.FEATURED
		elseif isWidePass then Cards.Layout.PASS_WIDE
		elseif isPass then Cards.Layout.PASS
		else Cards.Layout.BUNDLE
	local top = if isFeatured then Layout.CARD_TOP elseif isPass then Layout.PASS_CARD_TOP else Layout.TALL_CARD_TOP
	local spec: Cards.TCardSpec = {
		Position = Vector2.new(math.round((Layout.WIDTH - size.X) / 2), top),
		Deal = derive(function(): number
			if state.IsPopupUp() then
				return Motion.Decelerate(Progress(elapsed(), Timing.CARD_DELAY, Timing.CARD_IN))
			end
			return 1 - Progress(elapsed(), 0, ScreenMotion.Timing.OUT)
		end),
		IsActive = state.IsPopupUp,
		-- From the opening, never the shutting: a card's entrance replayed as it left snapped its gun to 0.7.
		Seen = function(): number
			return state.PopupOpenedAt() + Timing.CARD_DELAY
		end,
		IsWide = isFeatured or isWidePass,
		IsBare = true,
	}

	local card
	if gunId then
		card = Cards.Plus(state, actions, gunId, state.PopupClock, spec)
	elseif key == SHARK then
		card = Cards.Shark(state, actions, spec)
	elseif Cards.HasPage(key) then
		card = Cards.Bundle(state, actions, key, spec)
	elseif isPass then
		card = Cards.Pass(state, actions, offer, spec)
	else
		card = BUNDLE_CARDS[key](state, actions, spec)
	end

	local row = Vector2.new(Layout.WIDTH / 2, top + size.Y + Layout.ROW_GAP)
	-- Its particles: a gun's by how it hurts (its first damage kind), a bundle's its own; thrown off the card as it
	-- lands, and off GET PLUS as the player becomes a member.
	local data = if gunId then DataCore.Weapons.ById[gunId] else nil
	local theme = Motes.ThemeOf(if data then data.Kinds[1] elseif key == SHARK then Parts.SharkLook().Motes else key)
	local bursts: { Motes.TBurst } = {
		{
			At = function(): number
				return state.PopupOpenedAt() + Popup.LAND_AT
			end,
			Position = spec.Position,
			Size = size,
		},
	}
	if gunId then
		table.insert(bursts, {
			At = function(): number
				return state.GrantedAt()[Parts.PLUS] or -math.huge
			end,
			Position = row - Layout.PLUS / 2,
			Size = Layout.PLUS,
		})
	end
	local motes = Motes.Build(theme, state.PopupClock, shownOf(state, elapsed), bursts)
	local called = callOf(state)
	local since = derive(function(): number
		return math.clamp(state.Now() - spec.Seen(), 0, 2)
	end)
	local buttons
	if gunId then
		buttons = { plusButton(state, actions, row, grownOf(state, elapsed, Timing.ROW_DELAY), called) }
	else
		-- The gift, TRY while the offer can be tried, and the price centred under the card, the gift on the left as on
		-- every card. Whether TRY stands is read as the card is built: a trial started or a purchase shuts the card.
		local hasTry = vide.untrack(function(): boolean
			return Parts.TrialMode(state, offer) ~= "None"
		end)
		local tryWidth = if hasTry then Layout.TRY_WIDTH else nil
		local gift = if offer.GiftProductId ~= 0 then Layout.PRICE.Y + 24 else 0
		local offset = if tryWidth then Cards.PriceOffset(offer, Layout.PRICE, tryWidth) else gift / 2
		local priceAt = Vector2.new(row.X + offset, row.Y)
		buttons = Cards.Buy(
			state,
			actions,
			offer,
			priceAt,
			Layout.PRICE,
			Layout.PRICE_TEXT,
			since,
			called,
			grownOf(state, elapsed, Timing.ROW_DELAY),
			tryWidth
		)
	end

	-- The card takes the clicks on it, so only one on the dim around it shuts the card: its face is no button, and a
	-- click on its show fell through to the dim.
	local catcher = create("TextButton")({
		Name = "Catcher",
		Position = UDim2.fromOffset(spec.Position.X, spec.Position.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 1,
	})

	return { catcher, card, buttons, motes }
end

-- TRY's question over the card: what the trial lends and for how long, CANCEL or TRY IT.
local function tryDialog(state: Types.TShopState, actions: Types.TShopActions): Frame
	local function name(): string
		return state.TryOffer() or ""
	end

	return Dialog.Build({
		Name = "TryDialog",
		IsOpen = state.IsTryUp,
		ToggledAt = state.TryToggledAt,
		-- The card's own clock, which runs every frame it is drawn: the answer's light crosses it while it waits.
		Now = state.PopupClock,
		Tile = { Picture = EIcons.Stopwatch, Accent = Palette.Gold, Edge = Palette.Gold },
		Title = "TRY IT FOR A DAY?",
		Body = function(): string
			return TrialWords.Confirm(name())
		end,
		BodyLines = 4,
		Back = "CANCEL",
		OnBack = actions.CancelTry,
		Answer = function(props)
			return Dialog.Slab(
				EIcons.Stopwatch,
				"TRY IT",
				"Go",
				actions.ConfirmTry,
				state.IsTryUp,
				state.PopupClock,
				props
			)
		end,
	})
end

function Popup.Build(
	state: Types.TShopState,
	actions: Types.TShopActions,
	promptDim: () -> number,
	keys: { string }
): { any }
	local elapsed = elapsedOf(state)
	local dimShown = shownOf(state, elapsed)
	-- Every card it can show, each built only while it is the one up or leaving.
	local branches = {}
	for _, key in keys do
		branches[key] = function()
			local pieces = content(state, actions, key)
			vide.cleanup(function()
				for _, piece in pieces do
					if typeof(piece) == "Instance" then task.defer(piece.Destroy, piece) end
				end
			end)
			return pieces
		end
	end

	return {
		-- Past the screen's edges whatever its shape; a click on it is a step back.
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Interactable = state.IsPopupUp,
			BackgroundTransparency = function()
				return 1 - Timing.DIM * dimShown()
			end,
			Activated = actions.ClosePopup,
		}),
		create("Frame")({
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
			vide.switch(state.Popup)(branches),
		}),
		-- Over the card while Roblox's dialog is up, taking the clicks meant for it.
		create("TextButton")({
			Name = "PromptDim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			ZIndex = 10,
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - 0.5 * promptDim()
			end,
			Visible = function()
				return promptDim() > 0
			end,
		}),
		-- Over the card, or over a screen that sells something on a card of its own (the black market).
		Gift.Build(state, actions, function(): boolean
			return not state.IsOpen()
		end),
		-- Where every screen's EXIT is and over the gift list's dim: the screen's own, standing over this dim already,
		-- so it is never dealt in again, and kept until the card has gone, by when the screen's own has come back under
		-- it.
		create("Frame")({
			Name = "ExitLayer",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 30,
			ExitButton.Build(function(): number
				return if state.Popup() ~= nil or Gift.IsDrawn(state) then 0 else 1
			end, actions.ClosePopup),
		}),
		-- Over everything on the card, its EXIT too: the question is the one thing to answer.
		create("Frame")({
			Name = "TryLayer",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 40,
			tryDialog(state, actions),
		}),
	}
end

return Popup
