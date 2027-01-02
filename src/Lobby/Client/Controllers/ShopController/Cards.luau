--!nonstrict
-- The shop's cards, each his accent card at a size that sells what it shows: the hero across the row turning through
-- the class bundles, the two bundles side by side, the Gem packs two by two with the biggest across the row, and the
-- passes (VIP across the row). Every offer stands in a Showcase look of its own (never his plain rings), clipped to
-- the card's face, with ONE kind of thing on show: its own picture, or guns' models, never the two together. A card
-- lights and opens its brackets under the hand without growing (only its price and gift are pressed), deals in through
-- a group of its own while it fades, slaps its saving on its price and lights its chips as it is first seen, and
-- cheers when what it sells becomes the player's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Backdrop = require(script.Parent.Backdrop)
local Film = require(script.Parent.Film)
local Parts = require(script.Parent.Parts)
local Stage = require(script.Parent.Stage)
local SharkStage = require(script.Parent.Stage.Shark)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local effect = vide.effect
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Label = Parts.Label
local Progress = Motion.Progress

-- Sizes in design px.
local Layout = table.freeze({
	FEATURED = Vector2.new(1776, 440),
	-- Taller than his 440 for the arsenal's four guns across the card over the price's row.
	BUNDLE = Vector2.new(876, 520),
	PACK = Vector2.new(876, 230),
	MEGA = Vector2.new(1776, 260),
	PASS = Vector2.new(876, 240),
	PASS_WIDE = Vector2.new(1776, 280),
	-- Inside a card: the left margin, and the price's from the right and bottom edges.
	LEFT = 40,
	RIGHT = 40,
	BOTTOM = 34,
	BIG_TITLE = 72,
	-- The text column of the cards across the row, top to bottom: the tag, the title's two lines, the tags, then up to
	-- three chips, the last ending level with the price's bottom. A class bundle's card goes on from its one-line title
	-- by its own numbers (HERO_CHIP).
	WIDE_TAG = 28,
	WIDE_TITLE = 72,
	WIDE_TAGS = 226,
	WIDE_CHIPS = 276,
	TITLE = 60,
	-- The prices: on the cards across the row, and on the rest.
	BIG_PRICE = Vector2.new(300, 80),
	BIG_PRICE_TEXT = 40,
	PRICE = Vector2.new(240, 66),
	PRICE_TEXT = 32,
	TAG = 36,
	CHIP = 38,
	CHIP_STEP = 46,
	-- A wide pass's perks: the second column's left from the first's (the longest chip is 413 px in English), further only
	-- where a longer language needs it, PERK_GAP past the longest.
	PERK_COLUMN = 440,
	PERK_GAP = 14,
	-- Room round a card in its fading group for its glow (Look.GLOW_BLUR and GLOW_DROP) and its brackets: a group
	-- clips what it draws, and the glow cut off while it fades would pop out whole as it lands.
	FADE_MARGIN = 44,
	-- The card's edge: the art is clipped inside it.
	EDGE = 3,
	-- A title is shrunk to fit this width (a long gun's name), never run under the thing on show; on one line, a little
	-- wider.
	TITLE_WIDTH = 640,
	TITLE_LINE_WIDTH = 720,
	-- The hero: the thing on show and its controls under it (the arrows either side of the pips), across; down the
	-- card from its height (Cards.HeroSize).
	HERO_X = 1000,
	PIP = 20,
	PIP_LIT = 64,
	PIP_HEIGHT = 6,
	PIP_HIT = Vector2.new(14, 28),
	ARROW = 44,
	ARROW_GLYPH = 20,
	ARROW_GAP = 16,
	-- The arsenal's guns, two by two across the card.
	CELL = Vector2.new(391, 116),
	CELL_GAP = Vector2.new(14, 12),
	CELLS_TOP = 150,
	-- The gun is fitted inside this box, left of the rarity tag and free to go behind the name. The box stays inside
	-- the cell: a viewport clips to its own box, not the cell's. A lean of CELL_LEAN keeps a long gun's barrel under
	-- the tag.
	CELL_GUN = Vector2.new(290, 100),
	CELL_GUN_AT = Vector2.new(155, 58),
	CELL_LEAN = 4,
	-- How far a Gem pack's face warms toward its accent (the other cards' 0.4): the packs are the colour of what they
	-- give.
	PACK_TINT = 0.55,
})

local Timing = table.freeze({
	-- Dealt on every screen's deal (ScreenMotion); a card this big drops onto its place from above, as every piece that
	-- travels does, and is never grown: a word is drawn at floor(TextSize x UIScale), so under any scale below 1 every
	-- word on the card is a size small and all of them jump the frame it lands (the user, 2026-12-05: "little snaps").
	DEAL = ScreenMotion.Timing.DEAL,
	DEAL_DROP = ScreenMotion.Timing.PIECE_DROP,
	HOVER_PERIOD = 0.25,
	GLINT = 0.55,
	-- How far a picture lifts under the hand.
	HOVER_LIFT = 8,
	-- Once a card is first seen (its deal's start): as it lands its chips are lit one after another (the arsenal's cells
	-- punched), a step of every screen's wave apart, from when the light starts across a landing piece (ScreenMotion).
	-- A chip's light swells and dies over CHIP_LIGHT; it is never scaled (Parts.Pair says why).
	CHIPS_DELAY = ScreenMotion.Timing.DEAL - ScreenMotion.Timing.SHEEN_LEAD,
	CHIPS_STAGGER = ScreenMotion.Timing.DEAL_STAGGER,
	CHIP_POP = 0.3,
	CHIP_LIGHT = 0.45,
	-- A hero page's turn: both pages on one decelerating slide, the title a beat behind and a shorter way, the
	-- accent following the slide.
	PAGE_SLIDE = 0.5,
	TITLE_DELAY = 0.06,
	TITLE_PX = 40,
	PIP_PERIOD = 0.3,
	-- The saving on the price (the bench's Slap and Plaque): slapped on or grown in STICKER_DELAY after the card is first
	-- seen, over STICKER_IN.
	STICKER_DELAY = 0.55,
	STICKER_IN = 0.26,
	-- The light crosses a waiting price every CALL_EVERY seconds of the shop's idle clock, CALL_AT into each.
	CALL_EVERY = 3.5,
	CALL_AT = 1.1,
	CALL = 0.6,
})

local LOOKS = Parts.LOOKS
local Looks = Parts.Looks
-- What only a bundle gives is marked in this red (the bench's Exclusive "Tag").
local EXCLUSIVE = Color3.fromRGB(240, 52, 72)
-- How far a word's drop shadow falls (the painted looks).
local SHADOW = UDim2.fromOffset(0, 4)
-- The Gem packs' lettered amounts, px (their pictures' ink and block are these letters').
local PACK_AMOUNT = 56
local MEGA_AMOUNT = 84

export type TCardSpec = {
	-- The card's top left in the scroll.
	Position: Vector2,
	-- 0 to 1 as it deals in; 1 for a card that was out of view as the screen opened.
	Deal: () -> number,
	-- Whether its art is drawn moving: the screen is up and the card is in the window.
	IsActive: () -> boolean,
	-- UiClock time when it was first seen this visit (its deal starting, or scrolled into the window); math.huge before.
	Seen: () -> number,
	IsWide: boolean?,
	-- Drawn without its price and gift: the offer's card over another screen (Popup) has its own under it.
	IsBare: boolean?,
}

local Cards = {}

Cards.Layout = Layout

-- Seconds since a card was first seen, held once its gestures are over.
local function sinceSeen(state: Types.TShopState, spec: TCardSpec): () -> number
	return derive(function(): number
		return math.clamp(state.Now() - spec.Seen(), 0, 2)
	end)
end

-- The light's travel across a waiting price, off the shop's idle clock (1 between crossings).
local function call(state: Types.TShopState): () -> number
	return derive(function(): number
		local t = (state.PageShown() % Timing.CALL_EVERY - Timing.CALL_AT) / Timing.CALL
		return if t > 0 and t < 1 then t else 1
	end)
end

-- 0 to 1 as a card deals in, `delay` after the screen opens; whole while it shuts (the screen's content fades it).
function Cards.Dealt(state: Types.TShopState, elapsed: () -> number, delay: number): number
	if not state.IsOpen() then return 1 end
	return Motion.Decelerate(Progress(elapsed(), delay, Timing.DEAL))
end

-- Between a price and its gift: the price's brackets' reach at the peak of a press (Take, 1.085) with the gift's at
-- rest and 2 px of air (UI.md, "Brackets, picked and side by side"). The gift's own reach is smaller.
local function giftGap(priceWidth: number): number
	return math.ceil(priceWidth / 2 * 0.085 + 8 * 1.085 + 6 + 2)
end

-- What a card's hand does: its light (0 to 1, the brackets open by it), a glint across it each time the hand
-- arrives, and the events for its frame. A card is not a button, so it has no press. `onHover` hears the hand come
-- and go.
local function hover(state: Types.TShopState, actions: Types.TShopActions, onHover: ((boolean) -> ())?)
	local isHovered = source(false)
	local glintAt = source(-math.huge)
	local light = Hand.Spring(function(): number
		return if isHovered() then 1 else 0
	end, Timing.HOVER_PERIOD)
	local glint = derive(function(): number
		return Progress(state.Now(), glintAt(), Timing.GLINT)
	end)
	local events = {
		MouseEnter = function()
			isHovered(true)
			glintAt(UiClock.Now())
			actions.Stir(Timing.GLINT + 0.1)
			if onHover then onHover(true) end
		end,
		MouseLeave = function()
			isHovered(false)
			if onHover then onHover(false) end
		end,
	}

	return { Events = events, Light = light, Glint = glint }
end

-- The card's frame: his accent card, lit by `hand` (its hover), with `cheer` over it, in a group that fades it in as
-- it deals (and only then: at rest it is drawn straight). `children` go on the face; `tint` warms it (0.4 if nil).
local function card(
	state: Types.TShopState,
	hand,
	name: string,
	cheer,
	accent: Color3 | () -> Color3,
	size: Vector2,
	spec: TCardSpec,
	children: { any },
	tint: number?
): Frame
	local light, glint = hand.Light, hand.Glint
	local deal = spec.Deal
	local margin = Layout.FADE_MARGIN

	local face = Components.Card({
		Accent = accent,
		Tint = tint or 0.4,
		Wide = size.X > 600,
		Tall = size.Y > 300,
		Brackets = light,
		BracketLength = 30,
		BracketTransparency = function()
			return 0.65 - 0.35 * light()
		end,
		GlowTransparency = function()
			return math.min(0.72 - 0.22 * light() - 0.3 * cheer.Flash(), 1)
		end,
	}, {
		Name = name,
		Position = UDim2.fromOffset(margin, margin),
		Size = UDim2.fromOffset(size.X, size.Y),
		hand.Events,
		Components.Sheen(glint, 7),
		Parts.CheerLayers(cheer, 3, 8),
		children,
	})

	return create("Frame")({
		Name = `{name}Card`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				spec.Position.X + size.X / 2,
				spec.Position.Y + size.Y / 2 - math.round(Timing.DEAL_DROP * (1 - deal()))
			)
		end,
		Size = UDim2.fromOffset(size.X + 2 * margin, size.Y + 2 * margin),
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return 1 + 0.012 * cheer.Punch()
			end,
		}),
		Components.FadeGroup(name, deal, { Size = UDim2.fromScale(1, 1) }, { face }),
	})
end

-- The Showcase look an offer stands in, its middle at `center` on the card, in two layers clipped to the face: behind
-- the picture, and its particles over it. It comes in as the card deals and cheers as the offer is granted.
local function art(
	state: Types.TShopState,
	spec: { Deal: () -> number, IsActive: () -> boolean },
	offer: ShopCore.TOffer,
	size: Vector2,
	look: {
		Art: string,
		Accent: () -> Color3,
		Center: Vector2,
		Diameter: number,
		Floor: number,
		FloorSize: Vector2?,
	}
): { Instance }
	local edge = Layout.EDGE
	if Looks.Art ~= "Showcase" then
		return Backdrop.Build({
			Look = Looks.Art,
			Offer = offer.Name,
			Section = offer.Section,
			Accent = look.Accent,
			Size = size,
			Edge = edge,
			Shown = spec.Deal,
			IsActive = spec.IsActive,
			Center = look.Center,
			IsShadeRight = look.Center.X < size.X * 0.3,
		})
	end
	local at = UDim2.fromOffset(look.Center.X - edge, look.Center.Y - edge)
	local back, front = Showcase.Build({
		Look = look.Art,
		Diameter = look.Diameter,
		Floor = look.Floor,
		FloorSize = look.FloorSize,
		Accent = look.Accent,
		Shown = spec.Deal,
		CheeredAt = function(): number
			return state.GrantedAt()[offer.Name] or -math.huge
		end,
		IsActive = spec.IsActive,
	}, { Position = at }, { Position = at })

	local function clipped(name: string, child: Frame?, zIndex: number): Frame?
		if not child then return nil end
		return create("Frame")({
			Name = name,
			Position = UDim2.fromOffset(edge, edge),
			Size = UDim2.fromOffset(size.X - 2 * edge, size.Y - 2 * edge),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = zIndex,
			child,
		})
	end

	return { clipped("Art", back, 2), clipped("ArtFront", front, 4) }
end

-- An offer's own picture, its middle at `center`, `longest` px, lifting and swelling under the hand and punching as it
-- cheers.
local function picture(name: string, center: Vector2, longest: number, light: () -> number, cheer): ImageLabel
	return Components.Picture(name, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(center.X, center.Y - math.round(Timing.HOVER_LIFT * light()))
		end,
		Size = Components.PictureBox(longest),
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return 1 + 0.06 * light() + 0.12 * cheer.Punch()
			end,
		}),
	})
end

-- An offer's picture beside its lettered words, lettered with them (its ink and block those of letters `letterSize` px
-- in `color`), lifting and swelling under the hand as `picture` does. Each picture's weight here is baked
-- (Assets/ui/rendered/build.py's LETTERED): a new card or size needs its own, or Studio prints [LETTER-MISS].
local function letteredPicture(
	name: string,
	center: Vector2,
	longest: number,
	light: () -> number,
	cheer,
	letterSize: number,
	color: Color3
): Frame
	return Lettered.Picture({
		Name = "Picture",
		Picture = name,
		Longest = longest,
		LetterSize = letterSize,
		Color = color,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(center.X, center.Y - math.round(Timing.HOVER_LIFT * light()))
		end,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return 1 + 0.06 * light() + 0.12 * cheer.Punch()
			end,
		}),
	})
end

-- A gun's own model in a box, the barrel to the right, turning a little toward the viewer under the hand. The model
-- is fitted to the box's HEIGHT whatever its width (GunPicture's camera), so a long gun drawn big needs a tall box,
-- turned GunPicture.CARD_TILT in its plane. Given `leanDeg`, it climbs that far instead and is fitted inside the box
-- both ways, for a gun that must stay in a panel.
local function gun(
	gunName: () -> string,
	light: () -> number,
	center: Vector2,
	size: Vector2,
	zIndex: number,
	leanDeg: number?
): Frame
	return GunPicture.Gun(function()
		return LoadoutCore.ByName[gunName()]
	end, {
		Rotation = if leanDeg then nil else GunPicture.CARD_TILT,
		Lean = leanDeg,
		Fit = if leanDeg then size else nil,
	}, {
		Name = "Gun",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(center.X, center.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = zIndex,
		create("UIScale")({
			Scale = function()
				return 1 + 0.06 * light()
			end,
		}),
	})
end

-- The saving, a red label over the price's top right, tilted down to the right: slapped down from big as the card (or
-- its page) is first seen, nudged by the shop's call while it waits.
local function priceSticker(
	state: Types.TShopState,
	offer: ShopCore.TOffer,
	center: Vector2,
	priceSize: Vector2,
	since: () -> number,
	called: () -> number
): Frame?
	local saving = ShopCore.Saving(offer)
	-- A Gem pack says its bonus in its own tag instead.
	if saving < 0.05 or offer.Section == "Gems" then return nil end

	local tall = if priceSize.Y > 70 then 40 else 34
	local landed = derive(function(): number
		return Progress(since(), Timing.STICKER_DELAY, Timing.STICKER_IN)
	end)
	local flash = derive(function(): number
		local after = since() - Timing.STICKER_DELAY - Timing.STICKER_IN
		return if after > 0 and after < 0.3 then 1 - after / 0.3 else 0
	end)
	return create("Frame")({
		Name = "Saving",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- Over the price's right half: on its left it lay over the gift beside it.
		Position = UDim2.fromOffset(center.X + priceSize.X * 0.2, center.Y - priceSize.Y / 2 - 8),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, tall),
		-- Its left end up and its right end down (the user's, 2026-12-05).
		Rotation = 7,
		BackgroundTransparency = 1,
		ZIndex = 8,
		Visible = function()
			return not Parts.IsOwned(state, offer) and landed() > 0
		end,
		create("UIScale")({
			Scale = function()
				return 1.7 - 0.7 * Motion.Decelerate(landed()) + 0.08 * Motion.Bump(called())
			end,
		}),
		Components.Tag({
			Accent = EXCLUSIVE,
			Text = `SAVE {math.floor(saving * 100)}%`,
			Height = tall,
			TextSize = math.round(tall * 0.6),
			Pad = math.round(tall * 0.38),
			Flash = flash,
		}, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 8,
		}),
	})
end

-- The price in the card's bottom right corner, the gift left of it and the saving over it; `isBig` for the cards
-- across the row. `since` is seconds since the card or its page came on show; `called` crosses the price with the
-- shop's call while it waits.
local function buy(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	size: Vector2,
	isBig: boolean,
	since: () -> number,
	called: (() -> number)?
): { Instance }
	local priceSize = if isBig then Layout.BIG_PRICE else Layout.PRICE
	local center = Vector2.new(size.X - Layout.RIGHT - priceSize.X / 2, size.Y - Layout.BOTTOM - priceSize.Y / 2)
	local gift = priceSize.Y
	local openGift = function()
		actions.OpenGift(offer.Name)
	end
	local giftX = center.X - priceSize.X / 2 - giftGap(priceSize.X) - gift / 2

	return {
		priceSticker(state, offer, center, priceSize, since, called or function()
			return 1
		end),
		Parts.Price(
			state,
			actions,
			offer,
			priceSize,
			if isBig then Layout.BIG_PRICE_TEXT else Layout.PRICE_TEXT,
			{ Position = UDim2.fromOffset(center.X, center.Y) },
			called
		),
		-- An offer with no gift product made yet cannot be given: no button for it.
		if offer.GiftProductId ~= 0
			then Parts.Gift(openGift, gift, {
				Position = UDim2.fromOffset(giftX, center.Y),
			})
			else nil,
	}
end

-- How far right of its row's middle the price's middle stands, the gift (and TRY, `tryWidth` wide, when the offer can
-- be tried) left of it as Cards.Buy lays them, so the row is centred under its card.
function Cards.PriceOffset(offer: ShopCore.TOffer, priceSize: Vector2, tryWidth: number?): number
	local width = priceSize.X
	if tryWidth then
		width += giftGap(priceSize.X) + tryWidth
	end
	if offer.GiftProductId ~= 0 then
		width += giftGap(tryWidth or priceSize.X) + priceSize.Y
	end
	return width / 2 - priceSize.X / 2
end

-- The price and the gift as a row of their own, the price's middle at `center` and the gift left of it as on every
-- card, the saving slapped on the price: the offer's card over another screen (Popup) has them under the card, big.
-- With `tryWidth`, TRY (Parts.Try) stands between them, as wide.
function Cards.Buy(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	center: Vector2,
	priceSize: Vector2,
	textSize: number,
	since: () -> number,
	called: () -> number,
	grown: () -> number,
	tryWidth: number?
): { Instance }
	local gift = priceSize.Y
	local openGift = function()
		actions.OpenGift(offer.Name)
	end
	local tryX = center.X - priceSize.X / 2 - giftGap(priceSize.X) - (tryWidth or 0) / 2
	local giftX = if tryWidth
		then tryX - tryWidth / 2 - giftGap(tryWidth) - gift / 2
		else center.X - priceSize.X / 2 - giftGap(priceSize.X) - gift / 2
	-- Each grows in a frame of its own: the price and the gift carry their own UIScale (the hand's), and a second
	-- one on the same frame is ignored, so they stood whole and went in one frame.
	local function holder(name: string, at: Vector2, size: Vector2, content: { any }): Frame
		return create("Frame")({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = function(): boolean
				return grown() > 0.01
			end,
			create("UIScale")({ Scale = grown }),
			content,
		})
	end
	local middle = UDim2.fromScale(0.5, 0.5)

	return {
		holder("PriceHolder", center, priceSize, {
			Parts.Price(state, actions, offer, priceSize, textSize, { Position = middle }, called),
			priceSticker(state, offer, priceSize / 2, priceSize, since, called),
		}),
		if tryWidth
			then holder("TryHolder", Vector2.new(tryX, center.Y), Vector2.new(tryWidth, priceSize.Y), {
				Parts.Try(state, actions, offer, Vector2.new(tryWidth, priceSize.Y), { Position = middle }, called),
			})
			else nil,
		if offer.GiftProductId ~= 0
			then holder("GiftHolder", Vector2.new(giftX, center.Y), Vector2.new(gift, gift), {
				Parts.Gift(openGift, gift, { Position = middle }),
			})
			else nil,
	}
end

-- What an offer gives, one line each, in the order it lists them: a gun or a piece with its rarity, a class, its title
-- (TitlesCore.OfBundle, before the Gems), its Gems, spins, brews and outfit slots. `isRestricted`: spins and brews are counted into the Gems, as ShopService pays them.
local function contents(
	offer: ShopCore.TOffer,
	isRestricted: boolean?
): {
	{
		Text: string,
		Kind: string,
		Color: Color3,
		IsInk: boolean,
		IsExclusive: boolean?,
		Title: TitlesCore.TTitle?,
	}
}
	local randomGems = 0
	if isRestricted then
		for _, content in offer.Contents do
			if content.Kind == "Spins" or content.Kind == "Brews" then
				randomGems += (content.Amount :: number) * ShopCore.RANDOM_ITEM_GEMS
			end
		end
	end

	-- A bundle's title is no prize of its own (owned with the offer): listed before the Gems, or last.
	local title = TitlesCore.OfBundle(offer.Name)
	local function titleItem(entry: TitlesCore.TTitle)
		local rarity = Parts.RARITIES[entry.Rarity]
		return {
			Text = `+ {string.upper(entry.Name)}`,
			Kind = `{rarity.Text} TITLE`,
			Color = rarity.Accent,
			IsInk = rarity.IsInk,
			-- Not one that maxing the class gives as well.
			IsExclusive = entry.Goal.OrBundle == nil,
			Title = entry,
		}
	end

	local items = {}
	for _, content in offer.Contents do
		local look = if content.Kind == "Cosmetic" then EquipmentCore.LookByName[content.Name :: string] else nil
		if content.Kind == "Class" then
			local class = DataCore.Classes.ById[content.ClassId :: number]
			local rarity = Parts.RARITIES[class.Rarity]
			table.insert(items, {
				Text = `+ {string.upper(class.Name)}`,
				Kind = Parts.ClassKind(class),
				Color = rarity.Accent,
				IsInk = rarity.IsInk,
			})
		elseif content.Kind == "Gun" then
			local name = content.Name :: string
			local data = LoadoutCore.ByName[name]
			local rarity = Parts.RARITIES[data.Rarity]
			table.insert(items, {
				Text = `+ {string.upper(name)}`,
				Kind = Parts.GunKind(data),
				Color = rarity.Accent,
				IsInk = rarity.IsInk,
				IsExclusive = data.Bundle ~= nil,
			})
		elseif content.Kind == "Equipment" then
			local piece = EquipmentCore.ByName[content.Name :: string]
			local rarity = Parts.RARITIES[piece.Rarity]
			table.insert(items, {
				Text = `+ {string.upper(content.Name :: string)}`,
				Kind = Parts.PieceKind(piece),
				Color = rarity.Accent,
				IsInk = rarity.IsInk,
				-- No boss drops it and nobody starts with it: a bundle is the only way to it.
				IsExclusive = piece.Drop == nil and not piece.EarlyUnlock,
			})
		elseif look then
			local rarity = Parts.RARITIES[look.Rarity]
			table.insert(items, {
				Text = `+ {string.upper(look.Name)}`,
				Kind = Parts.LookKind(look),
				Color = rarity.Accent,
				IsInk = rarity.IsInk,
				IsExclusive = true,
			})
		elseif content.Kind == "Gems" then
			if title then
				table.insert(items, titleItem(title))
				title = nil
			end
			table.insert(items, {
				Text = `+{Components.Commas(content.Amount :: number + randomGems)}`,
				Kind = "GEMS",
				Color = Theme.Color.Gem,
				IsInk = true,
			})
		elseif (content.Kind == "Spins" or content.Kind == "Brews") and not isRestricted then
			local isSpin = content.Kind == "Spins"
			table.insert(items, {
				Text = `+{content.Amount}`,
				Kind = if isSpin then "DAILY SPINS" else "LAB BREWS",
				Color = if isSpin then Palette.Green else Palette.Violet,
				IsInk = isSpin,
			})
		elseif content.Kind == "OutfitSlots" then
			table.insert(items, {
				Text = `+{content.Amount}`,
				Kind = if content.Amount == 1 then "OUTFIT SLOT" else "OUTFIT SLOTS",
				Color = Palette.Pink,
				IsInk = false,
			})
		end
	end
	if title then table.insert(items, titleItem(title)) end

	return items
end

-- A column of what an offer gives from `top`, lit one after another as the card (or its page) comes on show (`since`)
-- and again as it cheers. What only a bundle gives has a red EXCLUSIVE tag after its chip; a title is drawn as the head
-- tags draw it (Parts.TitlePair, on the state's title clock). `chip` and `step`: each chip's height and the step down
-- to the next (px).
local function chips(
	state: Types.TShopState,
	cheer,
	since: () -> number,
	items: { any },
	top: number,
	chip: number?,
	step: number?
): { Instance }
	local tall = chip or Layout.CHIP
	local built = {}
	for index, item in items do
		-- Squared, so the light swells in and dies away with no speed at either end: a bare sine's first and last
		-- frames jump.
		local light = derive(function(): number
			local stagger = Timing.CHIPS_STAGGER * (index - 1)
			local arrive = Motion.Bump((since() - Timing.CHIPS_DELAY - stagger) / Timing.CHIP_LIGHT)
			local cheered = Motion.Bump((cheer.Since() - 0.1 - stagger) / Timing.CHIP_LIGHT)
			local peak = math.max(arrive, cheered)
			return peak * peak
		end)
		local place = UDim2.fromOffset(Layout.LEFT, top + (step or Layout.CHIP_STEP) * (index - 1) + tall / 2)
		local props = if item.IsExclusive
			then { LayoutOrder = 1 }
			else { AnchorPoint = Vector2.new(0, 0.5), Position = place }
		local pair = if item.Title
			then Parts.TitlePair(item.Title, light, state.TitleClock, state.IsTitleMoving, props, tall)
			else Parts.Pair(item.Text, item.Kind, item.Color, item.IsInk, light, props, tall)
		if not item.IsExclusive then
			built[index] = pair
			continue
		end
		built[index] = create("Frame")({
			Name = "Exclusive",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = place,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, tall),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 10),
			}),
			pair,
			Components.Tag({
				Accent = EXCLUSIVE,
				Text = "EXCLUSIVE",
				Icon = EIcons.Star,
				Height = tall - 6,
				TextSize = math.round((tall - 6) * 0.55),
				Pad = 12,
				Flash = light,
			}, { LayoutOrder = 2 }),
		})
	end

	return built
end

-- A class bundle's card: its title on one line, then what it gives with its class first (the reference's
-- "+ PYROMANIAC | EPIC CLASS"), every line in one column, HERO_STEP apart. Lines past three in a second column stood
-- in the middle of the show (the user, 2026-12-09), so the card is as tall as the bundle listing the most needs, never
-- under FEATURED.
local HERO_CHIP = 44
local HERO_STEP = 52
local HERO_CHIPS_Y = Layout.WIDE_TITLE + Layout.BIG_TITLE + 14

-- The class bundles' card's size (the hero across the row, and a bundle's own card over another screen).
function Cards.HeroSize(): Vector2
	local most = 1
	for _, key in Parts.HERO do
		most = math.max(most, #contents(ShopCore.ByName[key]))
	end

	local height = HERO_CHIPS_Y + (most - 1) * HERO_STEP + HERO_CHIP + Layout.BOTTOM
	return Vector2.new(Layout.FEATURED.X, math.max(Layout.FEATURED.Y, height))
end

-- A gun's card says what the gun is under its name as one tag, its rarity and then what it is ("MYTHIC | T4 WEAPON").
local function kindTag(rarity, what: string, flash: () -> number): Frame
	return Parts.Pair(rarity.Text, what, rarity.Accent, rarity.IsInk, flash, nil, Layout.TAG)
end

local function tagRow(left: number, top: number, tags: { Frame }): Frame
	for index, tag in tags do
		tag.LayoutOrder = index
	end

	return create("Frame")({
		Name = "Tags",
		Position = UDim2.fromOffset(left, top),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.TAG),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		}),
		tags,
	})
end

-- Words on a card's face, with a drop shadow under them on the painted looks, where the face behind them is busy (the
-- user, 2026-12-05: VIP's gold name was lost on its gold rays). The shadow is a copy, its children cloned.
local function faceWords(props: { [any]: any }): { Instance }
	local label = Label(props)
	if Looks.Art == "Showcase" then return { label } end

	local copy = {}
	for key, value in props do
		copy[key] = if typeof(value) == "Instance" then value:Clone() else value
	end
	local at = props.Position or UDim2.new()
	copy.Name = `{props.Name or "Words"}Shadow`
	copy.TextColor3 = Color3.new()
	-- A word coloured by a tag would keep its colour in the shadow.
	if props.RichText and type(props.Text) == "string" then copy.Text = string.gsub(props.Text, "<[^>]+>", "") end
	copy.TextTransparency = 0.15
	copy.Position = if type(at) == "function"
		then function()
			return at() + SHADOW
		end
		else at + SHADOW
	copy.ZIndex = 3

	return { Label(copy), label }
end

-- Words lettered in `color` from the left middle of a `width` x `textSize` box, shrunk to fit it as a TextScaled label
-- was. `frame` goes on the box (Name, AnchorPoint, Position).
local function fittedWords(
	text: string | () -> string,
	color: Color3,
	width: number,
	textSize: number,
	frame: { [string]: any }
): Frame
	return create("Frame")({
		Size = UDim2.fromOffset(width, textSize),
		BackgroundTransparency = 1,
		ZIndex = 4,
		frame,
		Lettered.Words({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = textSize,
			Color = color,
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxWidth = width,
			ZIndex = 4,
		}),
	})
end

-- His two-line title lettered in the accent, each line shrunk to fit TITLE_WIDTH. `shift` (px) slides both across, for
-- a hero page's title following its page.
local function title(
	first: string | () -> string,
	second: string | () -> string,
	accent: Color3,
	top: number,
	textSize: number,
	shift: (() -> number)?
): { Instance }
	local function line(name: string, y: number, text: string | () -> string): Frame
		return fittedWords(text, accent, Layout.TITLE_WIDTH, textSize, {
			Name = name,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = if shift
				then function()
					return UDim2.fromOffset(Layout.LEFT - 2 + shift(), y + textSize / 2)
				end
				else UDim2.fromOffset(Layout.LEFT - 2, y + textSize / 2),
		})
	end

	return {
		line("Title1", top, first),
		line("Title2", top + textSize, second),
	}
end

-- The title on one line lettered in the accent, shrunk to fit TITLE_LINE_WIDTH.
local function titleLine(
	first: string,
	second: string,
	accent: Color3,
	top: number,
	textSize: number,
	shift: () -> number
): Frame
	local words = Translate.F("{title} {subtitle}", { title = Translate.T(first), subtitle = Translate.T(second) })
	return fittedWords(words, accent, Layout.TITLE_LINE_WIDTH, textSize, {
		Name = "Title",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.LEFT - 2 + shift(), top + textSize / 2)
		end,
	})
end

-- What a wide card's offer would cost in `gems`, over its price and centred on it: a small lavender WORTH and the Gems
-- big and gold, as far over the price on a taller card.
local function overPrice(size: Vector2, gems: number): Frame
	local priceX = size.X - Layout.RIGHT - Layout.BIG_PRICE.X / 2
	return create("Frame")({
		Name = "OverPrice",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(priceX, size.Y - 260),
		Size = UDim2.fromOffset(420, 96),
		BackgroundTransparency = 1,
		ZIndex = 4,
		faceWords({
			Size = UDim2.fromOffset(420, 22),
			FontFace = Font.DisplayBold,
			TextSize = 22,
			TextColor3 = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = "WORTH",
		}),
		Lettered.Amount({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(210, 30 + 26),
			Lead = EIcons.Gem,
			Size = 52,
			Color = Palette.Gold,
			Text = Components.Commas(gems),
			ZIndex = 4,
		}),
	})
end

local function gemsOf(offer: ShopCore.TOffer): number
	for _, content in offer.Contents do
		if content.Kind == "Gems" then return content.Amount end
	end

	return 0
end

local function fixed(color: Color3): () -> Color3
	return function(): Color3
		return color
	end
end

-- ============================== FEATURED ==============================

-- What a hero page is handed: the card's deal (its art comes in with it), seconds since it came on show (the open, or
-- its turn), how far its title trails its page, whether its art moves, the hand's light on the card, and the call
-- across its price.
type TPage = {
	-- The card's size (Cards.HeroSize), worked out once for all its pages.
	Size: Vector2,
	Deal: () -> number,
	Since: () -> number,
	Shift: () -> number,
	IsActive: () -> boolean,
	Light: () -> number,
	Called: () -> number,
	IsBare: boolean?,
}

-- What a hero page shows: its accent, its offer, and its pieces in the card's coordinates.
type TPageBuilt = { Accent: Color3, Offer: ShopCore.TOffer, Pieces: { any } }

-- His GUNSLINGER BUNDLE card: a class bundle (`name`), its picture in the classes stage's spotlight (its gun is a line
-- of what it gives, never a model beside the picture), and what it is all worth. `kind` is its tag's word.
local function bundlePage(
	state: Types.TShopState,
	actions: Types.TShopActions,
	page: TPage,
	name: string,
	kind: string
): TPageBuilt
	local offer = ShopCore.ByName[name]
	local look = LOOKS[offer.Name]
	local size = page.Size
	local accent = look.Accent
	local cheer = Parts.Cheer(state, offer.Name)
	local center = Vector2.new(Layout.HERO_X, size.Y / 2 - 20)
	local items = contents(offer)
	local film = Parts.FilmOf(name)
	local face = art(state, page, offer, size, {
		Art = look.Art,
		Accent = fixed(accent),
		Center = center + Vector2.new(0, 14),
		Diameter = 560,
		Floor = 150,
		FloorSize = Vector2.new(460, 84),
	})
	-- A bundle with no show yet keeps its Picture on the Show look.
	local hasShow = Looks.Hero == "Show" and Stage.HasShow(name)
	local shown = if Looks.Hero == "Picture"
			or Looks.Hero == "Film"
			or (Looks.Hero == "Show" and not hasShow)
		then picture(look.Picture, center, 300, page.Light, cheer)
		else nil
	-- A film over the face carries the face itself (a video has no alpha): what it covers is not drawn under it, so
	-- nothing of the face's layers can come between it and the words.
	local isFilmShown = source(false)
	if film then
		effect(function()
			local isCovered = isFilmShown()
			for _, layer in face do
				layer.Visible = not isCovered
			end
			if shown then shown.Visible = not isCovered end
		end)
	end

	return {
		Accent = accent,
		Offer = offer,
		Pieces = {
			face,
			Parts.Tag(
				kind,
				accent,
				true,
				false,
				{ Position = UDim2.fromOffset(Layout.LEFT, Layout.WIDE_TAG) },
				Layout.TAG
			),
			titleLine(offer.Title, offer.Subtitle or "", accent, Layout.WIDE_TITLE, Layout.BIG_TITLE, page.Shift),
			chips(state, cheer, page.Since, items, HERO_CHIPS_Y, HERO_CHIP, HERO_STEP),
			if shown
				then shown
				elseif hasShow then Stage.Bundle({
					Bundle = name,
					Look = Looks.Hero,
					IsActive = page.IsActive,
					Shown = page.Deal,
				}, {
					-- The card's whole face is its stage (the scene puts its middle where the picture stands).
					Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
					Size = UDim2.fromOffset(size.X - 2 * Layout.EDGE, size.Y - 2 * Layout.EDGE),
					ZIndex = 3,
				})
				else Stage.Bundle({
					Bundle = name,
					Look = Looks.Hero,
					IsActive = page.IsActive,
					Shown = page.Deal,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					-- A little over the middle, so the slam lands clear of the pips under it.
					Position = UDim2.fromOffset(center.X, size.Y / 2 - Layout.EDGE - 18),
					Size = UDim2.fromOffset(620, size.Y - 2 * Layout.EDGE),
					ZIndex = 3,
				}),
			-- Its film over the whole face, under the words; the face and the Picture show until it has loaded.
			if film
				then Film.Build({ Film = film, IsActive = page.IsActive, IsShown = isFilmShown }, {
					Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
					Size = UDim2.fromOffset(size.X - 2 * Layout.EDGE, size.Y - 2 * Layout.EDGE),
					ZIndex = 2,
				})
				else nil,
			overPrice(size, ShopCore.GemsWorth(offer)),
			if page.IsBare then nil else buy(state, actions, offer, size, true, page.Since, page.Called),
		},
	}
end

local PAGES = table.freeze({
	MinotaurBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "MinotaurBundle", "CLASS BUNDLE")
	end,
	DragonBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "DragonBundle", "CLASS BUNDLE")
	end,
	LichBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "LichBundle", "CLASS BUNDLE")
	end,
	GargoyleBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "GargoyleBundle", "CLASS BUNDLE")
	end,
	BogMonsterBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "BogMonsterBundle", "CLASS BUNDLE")
	end,
	WitchBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "WitchBundle", "CLASS BUNDLE")
	end,
	SlimeBundle = function(state: Types.TShopState, actions: Types.TShopActions, page: TPage): TPageBuilt
		return bundlePage(state, actions, page, "SlimeBundle", "CLASS BUNDLE")
	end,
})

-- His arrow plaque under the thing on show: `step` -1 turns back, 1 on. The glyph leans the way it goes under the hand.
local function arrow(actions: Types.TShopActions, step: number, x: number, y: number): TextButton
	local hand = Hand.React("Operate")
	return Components.Button({
		Name = if step < 0 then "Back" else "On",
		-- No stop for the pad: L2 / R2 turn the pages while its selection is on the hero (ShopController).
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(Layout.ARROW, Layout.ARROW),
		BackgroundTransparency = 1,
		ZIndex = 9,
		Activated = function()
			hand.Commit()
			actions.TurnPage(step)
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Plaque({
			Name = "Plaque",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 9,
			Components.Brackets(hand.Rise, function()
				return 0.6 - 0.3 * hand.Light()
			end, 12),
			Hand.WashLayer(hand, 10, 2),
			Components.Picture(EIcons.Arrow, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, math.round(step * 4 * hand.Rise()), 0.5, 0)
				end,
				Size = Components.PictureBox(Layout.ARROW_GLYPH),
				Rotation = if step < 0 then 180 else 0,
				ImageColor3 = Palette.White,
				ZIndex = 11,
			}),
		}),
	}) :: TextButton
end

-- The hero's pips: one per page, the one on show long and filling in the page's accent as its time runs out, the rest
-- short; a press turns straight to its page. Between the two arrows.
local function pips(state: Types.TShopState, actions: Types.TShopActions, accent: () -> Color3, y: number): { Instance }
	local row = {}
	for index in Parts.HERO do
		local isLit = derive(function(): boolean
			return state.Page() == index
		end)
		local hand = Hand.React("Operate", function(): boolean
			return not isLit()
		end)
		local width = Hand.Spring(function(): number
			return if isLit() then Layout.PIP_LIT else Layout.PIP
		end, Timing.PIP_PERIOD)
		-- In whole px, so the clock ticking every frame writes the bar only when it grows a pixel.
		local filled = derive(function(): number
			if not isLit() then return 0 end
			local seconds = Parts.PageSeconds(Parts.HERO[state.Page()])
			return math.round(Layout.PIP_LIT * math.clamp(state.PageShown() / seconds, 0, 1))
		end)
		row[index] = Components.Button({
			Name = `Pip{index}`,
			-- No stop for the pad, as the arrows are not.
			Selectable = false,
			LayoutOrder = index,
			Size = function()
				return UDim2.fromOffset(math.round(width()) + Layout.PIP_HIT.X, Layout.PIP_HIT.Y)
			end,
			BackgroundTransparency = 1,
			ZIndex = 9,
			Activated = function()
				hand.Commit()
				actions.PickPage(index)
			end,
			hand.Events,
			create("Frame")({
				Name = "Track",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = function()
					return UDim2.fromOffset(math.round(width()), Layout.PIP_HEIGHT)
				end,
				BackgroundColor3 = Palette.White,
				BackgroundTransparency = function()
					return if isLit() then 0.75 else 0.55 - 0.4 * hand.Light()
				end,
				BorderSizePixel = 0,
				ZIndex = 9,
				create("UICorner")({ CornerRadius = UDim.new(0, Layout.PIP_HEIGHT / 2) }),
				create("Frame")({
					Name = "Fill",
					Size = function()
						return UDim2.fromOffset(filled(), Layout.PIP_HEIGHT)
					end,
					BackgroundColor3 = accent,
					BorderSizePixel = 0,
					ZIndex = 10,
					create("UICorner")({ CornerRadius = UDim.new(0, Layout.PIP_HEIGHT / 2) }),
				}),
			}),
		})
	end

	local half = (Layout.PIP_LIT + Layout.PIP * (#Parts.HERO - 1) + Layout.PIP_HIT.X * #Parts.HERO) / 2
	local reach = half + Layout.ARROW_GAP + Layout.ARROW / 2
	return {
		create("Frame")({
			Name = "Pips",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.HERO_X, y),
			Size = UDim2.fromOffset(2 * half, Layout.PIP_HIT.Y),
			BackgroundTransparency = 1,
			ZIndex = 9,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			row,
		}),
		arrow(actions, -1, Layout.HERO_X - reach, y),
		arrow(actions, 1, Layout.HERO_X + reach, y),
	}
end

-- The hero across the row (the reference's bundle carousel in his FEATURED card): one card turning through the class
-- bundles, each a page of his GUNSLINGER card. A turn slides both pages on one curve, the title a
-- beat behind, the edge warming to the coming page's accent, its chips punched, its worth struck again,
-- its ribbon slapping on as the last one is pulled off. It turns on by itself after its page's seconds
-- (Parts.PageSeconds: a page with a film waits for it), never while the hand is on it.
function Cards.Hero(state: Types.TShopState, actions: Types.TShopActions, spec: TCardSpec): Frame
	local size = Cards.HeroSize()
	local hand = hover(state, actions, function(isOn: boolean)
		state.IsHeroHeld(isOn)
	end)
	local travel = derive(function(): number
		return Motion.Decelerate(Progress(state.Now(), state.PageAt(), Timing.PAGE_SLIDE))
	end)
	local turned = derive(function(): number
		return Motion.Decelerate(Progress(state.Now(), state.PageAt() + Timing.TITLE_DELAY, Timing.PAGE_SLIDE))
	end)
	local called = call(state)

	local names, accents, pages = {}, {}, {}
	for index, key in Parts.HERO do
		local isOn = derive(function(): boolean
			return state.Page() == index
		end)
		-- Where it is across the card: 0 on show, sliding in or out, else parked off the card (never hidden with
		-- Visible: UI.md, the reel).
		local x = derive(function(): number
			if isOn() then return math.round(state.PageStep() * size.X * (1 - travel())) end
			if state.PagePrev() == index then return math.round(-state.PageStep() * size.X * travel()) end
			return 2 * size.X
		end)
		local page: TPage = {
			Size = size,
			Deal = spec.Deal,
			Since = derive(function(): number
				local at = spec.Seen()
				if isOn() then at = math.max(at, state.PageAt()) end
				return math.clamp(state.Now() - at, 0, 2)
			end),
			Shift = derive(function(): number
				if not isOn() then return 0 end
				return math.round(state.PageStep() * Timing.TITLE_PX * (1 - turned()))
			end),
			-- A page still runs while it slides out: stopped on the turn, its scene left an empty face crossing the card.
			-- The slide is read last, so only the page leaving follows the clock.
			IsActive = derive(function(): boolean
				if not spec.IsActive() then return false end
				return isOn() or (state.PagePrev() == index and travel() < 1)
			end),
			Light = hand.Light,
			Called = derive(function(): number
				return if isOn() then called() else 1
			end),
		}
		names[index] = ShopCore.ByName[key].Name
		accents[index] = LOOKS[names[index]].Accent
		pages[index] = create("Frame")({
			Name = `Page{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(x() - Layout.EDGE + size.X / 2, size.Y / 2 - Layout.EDGE)
			end,
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Kept.LaterInTurn(function(): { any }
				return PAGES[key](state, actions, page).Pieces
			end, function(): boolean
				return state.IsOpen() and isOn()
			end),
		})
	end

	-- The edge and glow follow the slide from the page going to the page coming.
	local accent = derive(function(): Color3
		return accents[state.PagePrev()]:Lerp(accents[state.Page()], travel())
	end)
	local cheer = Parts.Cheer(state, names)

	return card(state, hand, "Hero", cheer, accent, size, spec, {
		create("Frame")({
			Name = "Pages",
			Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
			Size = UDim2.fromOffset(size.X - 2 * Layout.EDGE, size.Y - 2 * Layout.EDGE),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 3,
			pages,
		}),
		pips(state, actions, accent, size.Y - 42),
	})
end

-- One class bundle's page as a card of its own (the offer's card over another screen, Popup): the hero's look without
-- its pips or its price, its title sliding in as it comes on show.
function Cards.Bundle(state: Types.TShopState, actions: Types.TShopActions, name: string, spec: TCardSpec): Frame
	local size = Cards.HeroSize()
	local hand = hover(state, actions)
	local since = sinceSeen(state, spec)
	local made = PAGES[name](state, actions, {
		Size = size,
		Deal = spec.Deal,
		Since = since,
		-- Every title slides in from the left (ScreenMotion.Title).
		Shift = function(): number
			return math.round(ScreenMotion.Title(true, since(), Timing.TITLE_DELAY))
		end,
		IsActive = spec.IsActive,
		Light = hand.Light,
		Called = function(): number
			return 1
		end,
		IsBare = spec.IsBare,
	})
	local cheer = Parts.Cheer(state, name)

	return card(state, hand, name, cheer, made.Accent, size, spec, {
		create("Frame")({
			Name = "Pages",
			Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
			Size = UDim2.fromOffset(size.X - 2 * Layout.EDGE, size.Y - 2 * Layout.EDGE),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 3,
			create("Frame")({
				Name = "Page",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(size.X / 2 - Layout.EDGE, size.Y / 2 - Layout.EDGE),
				Size = UDim2.fromOffset(size.X, size.Y),
				BackgroundTransparency = 1,
				ZIndex = 3,
				made.Pieces,
			}),
		}),
	})
end

-- Whether `name` is a class bundle with a page of its own (Cards.Bundle draws it).
function Cards.HasPage(name: string): boolean
	return PAGES[name] ~= nil
end

-- What a gun's own burn (TGun.Marks) does, as lines of what the Plus card gives: it sets them burning, and the fire
-- travels through a crowd.
local function marksOf(data): { { Text: string, Kind: string, Color: Color3, IsInk: boolean } }
	local items = {}
	for _, mark in data.Marks or {} do
		if mark.Debuff ~= "Burn" then continue end
		table.insert(items, { Text = "+ SETS THEM BURNING", Kind = "FIRE", Color = Palette.Gold, IsInk = true })
		if (mark.Catch or 0) > 0 or (mark.Spread or 0) > 0 then
			table.insert(items, { Text = "+ THE FIRE SPREADS", Kind = "CROWDS", Color = Palette.Pink, IsInk = false })
		end
	end

	return items
end

-- A gun Roblox Plus members get free, as a card of the shop's (the Plus card over the weapons screen, Popup): ROBLOX
-- PLUS and MEMBERS GET IT FREE over its name, its tier, PLUS EXCLUSIVE and its rarity, what it does, and its own model
-- big on the right in a sunburst, swaying and turning toward the hand. It cheers when the player becomes a member.
-- `clock` is the popup's idle clock (UiClock time, every frame while it is up).
function Cards.Plus(
	state: Types.TShopState,
	actions: Types.TShopActions,
	gunId: number,
	clock: () -> number,
	spec: TCardSpec
): Frame
	local data = DataCore.Weapons.ById[gunId]
	local size = Layout.FEATURED
	local accent = Palette.Violet
	local rarity = Parts.RARITIES[data.Rarity]
	local hand = hover(state, actions)
	local light = hand.Light
	local since = sinceSeen(state, spec)
	local cheer = Parts.Cheer(state, Parts.PLUS)
	local center = Vector2.new(1240, 214)
	local shift = function(): number
		return math.round(ScreenMotion.Title(true, since(), Timing.TITLE_DELAY))
	end
	-- Its name in his two lines: every word but the last white, the last in the accent. Split once translated whole.
	local words = string.split(Translate.T(string.upper(data.Name)), " ")
	local last = table.remove(words)
	local first = if #words > 0 then table.concat(words, " ") else last
	local second = if #words > 0 then last else ""
	-- The model lands as the card does, then sways on the popup's idle clock; under the hand it turns to the viewer.
	local landed = derive(function(): number
		return Motion.Decelerate(math.clamp((since() - 0.15) / 0.5, 0, 1))
	end)

	return card(state, hand, "Plus", cheer, accent, size, spec, {
		art(state, spec, { Name = Parts.PLUS, Section = "Featured" } :: any, size, {
			Art = "Rays",
			Accent = fixed(accent),
			Center = center,
			Diameter = 620,
			Floor = 150,
			FloorSize = Vector2.new(460, 84),
		}),
		tagRow(Layout.LEFT, Layout.WIDE_TAG, {
			Components.Tag({
				Accent = Palette.White,
				Text = "ROBLOX PLUS",
				IsInk = true,
				Icon = "Plus",
				Height = Layout.TAG,
				TextSize = math.round(Layout.TAG * 0.6),
				Pad = math.round(Layout.TAG * 0.4),
			}),
			Components.Tag({
				Accent = EXCLUSIVE,
				Text = "MEMBERS GET IT FREE",
				Height = Layout.TAG,
				TextSize = math.round(Layout.TAG * 0.6),
				Pad = math.round(Layout.TAG * 0.47),
				Flash = cheer.Flash,
			}),
		}),
		title(first, second, accent, Layout.WIDE_TITLE, Layout.BIG_TITLE, shift),
		tagRow(Layout.LEFT, Layout.WIDE_TAGS, {
			kindTag(rarity, `T{data.Tier} WEAPON`, cheer.Flash),
			Components.Tag({
				Accent = accent,
				Text = "PLUS EXCLUSIVE",
				Icon = "Plus",
				Height = Layout.TAG,
				TextSize = math.round(Layout.TAG * 0.6),
				Pad = math.round(Layout.TAG * 0.4),
			}),
		}),
		chips(state, cheer, since, marksOf(data), Layout.WIDE_CHIPS),
		GunPicture.Gun(function()
			return data
		end, {
			Rotation = GunPicture.CARD_TILT,
		}, {
			Name = "Gun",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local bob = math.round(6 * math.sin(clock() * 1.3))
				local drop = math.round(60 * (1 - landed()))
				return UDim2.fromOffset(center.X, center.Y + bob - drop - math.round(Timing.HOVER_LIFT * light()))
			end,
			Size = UDim2.fromOffset(700, 320),
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return (0.7 + 0.3 * landed()) * (1 + 0.06 * light() + 0.1 * cheer.Punch())
				end,
			}),
		}),
	})
end

-- ============================== THE SHARK ==============================

-- The Shark Launcher's beats over its stage (Stage/Shark tells each): how long they last (s), and the bursts' pieces.
local SharkJuice = table.freeze({
	-- The muzzle's flash: a glow swelling and gone, and squares thrown out of the jaws.
	FLASH = 0.28,
	FLASH_SIZE = 220,
	MUZZLE_BITS = 12,
	MUZZLE_SPEED = Vector2.new(260, 620),
	MUZZLE_LIFE = 0.32,
	-- The hit's splash: squares flung back in a fan off where it rams through the card's side, falling under GRAVITY
	-- px/s²; the giant's more, faster and wider.
	SPLASH_BITS = 26,
	SPLASH_GIANT_BITS = 40,
	SPLASH_SPEED = Vector2.new(320, 760),
	SPLASH_LIFE = 0.75,
	GRAVITY = 1500,
	-- The hit's glow, as long as it lasts.
	HIT = 0.5,
	-- The next shark coming up in the launcher's water: a few drops.
	RISE_BITS = 7,
	RISE_LIFE = 0.4,
	-- The jaws (the Jaws look): its teeth gape GAPE px wider on a shot over GAPE_IN, hold, and snap SNAP px past shut
	-- as the shark hits the card's side, settling back over SETTLE.
	TEETH_TALL = 78,
	TEETH_FROM = 760,
	GAPE = 22,
	GAPE_IN = 0.1,
	SNAP = 16,
	SNAP_IN = 0.06,
	SETTLE = 0.35,
	-- The card thumps as the shark hits its side (its cheer's punch, a share).
	THUMP = 0.5,
	THUMP_SECONDS = 0.3,
})

-- A beat as the card keeps it: when (UiClock), where on the stage (px) and whether the giant's.
type TSharkBeat = { At: number, Point: Vector2, IsGiant: boolean }
local NO_BEAT: TSharkBeat = table.freeze({ At = -math.huge, Point = Vector2.zero, IsGiant = false })

-- Squares thrown out of `beat`'s point when it happens: `count` of them (the giant's `giantCount`), each on its own
-- heading inside `fan` (degrees, 0 to the right, -90 up), its speed in `speed`, falling under `gravity`, shrinking and
-- fading over `life`. Each piece's own numbers are fixed by its index, so a burst never looks the same as its neighbour
-- yet costs no random state.
local function sharkBits(
	now: () -> number,
	beat: () -> TSharkBeat,
	count: number,
	giantCount: number,
	fan: Vector2,
	speed: Vector2,
	life: number,
	gravity: number,
	colors: { Color3 },
	sizes: Vector2,
	zIndex: number
): { Instance }
	local built = {}
	for index = 1, giantCount do
		-- Each piece's own numbers from its index on unrelated sequences, so the pieces never line up into one arc,
		-- and a little start of its own (all thrown at once they drew a ring).
		local spread = (index * 0.6180339) % 1
		local pace = 0.3 + 0.7 * ((math.sin(index * 12.9898) * 43758.5453) % 1)
		local late = 0.06 * ((index * 0.7548777) % 1)
		local heavy = 0.75 + 0.5 * ((index * 0.5698403) % 1)
		local angle = math.rad(fan.X + (fan.Y - fan.X) * spread)
		local side = sizes.X + (sizes.Y - sizes.X) * ((index * 0.381966) % 1)
		local color = colors[index % #colors + 1]
		local function age(): number
			local current = beat()
			if index > count and not current.IsGiant then return -1 end
			local t = now() - current.At - late
			return if t >= 0 and t < life then t else -1
		end
		built[index] = create("Frame")({
			Name = `Bit{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Visible = function()
				return age() >= 0
			end,
			Position = function()
				local t = age()
				if t < 0 then return UDim2.new() end
				local current = beat()
				local boost = if current.IsGiant then 1.4 else 1
				local v = (speed.X + (speed.Y - speed.X) * pace) * boost
				local x = current.Point.X + math.cos(angle) * v * t
				local y = current.Point.Y + math.sin(angle) * v * t + gravity * heavy * t * t / 2
				return UDim2.fromOffset(math.round(x), math.round(y))
			end,
			Size = function()
				local t = age()
				if t < 0 then return UDim2.new() end
				local grown = if beat().IsGiant then 1.35 else 1
				local d = math.max(math.round(side * grown * (1 - (t / life) ^ 2)), 1)
				return UDim2.fromOffset(d, d)
			end,
			Rotation = function()
				return 220 * math.max(age(), 0) * (if index % 2 == 0 then 1 else -1)
			end,
			BackgroundTransparency = function()
				local t = age()
				if t < 0 then return 1 end
				return math.clamp((t / life - 0.6) / 0.4, 0, 1)
			end,
		})
	end

	return built
end

-- A soft glow swelling out of `beat`'s point and gone over `seconds`, `size` px across (the giant's 1.6 times).
local function sharkGlow(
	now: () -> number,
	beat: () -> TSharkBeat,
	seconds: number,
	size: number,
	color: Color3,
	zIndex: number
): ImageLabel
	local function age(): number
		local t = now() - beat().At
		return if t >= 0 and t < seconds then t / seconds else -1
	end
	return create("ImageLabel")({
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = Backdrop.IMAGES.Glow,
		ImageColor3 = color,
		ZIndex = zIndex,
		Visible = function()
			return age() >= 0
		end,
		Position = function()
			local point = beat().Point
			return UDim2.fromOffset(math.round(point.X), math.round(point.Y))
		end,
		Size = function()
			local t = age()
			if t < 0 then return UDim2.new() end
			local d = math.round(size * (if beat().IsGiant then 1.6 else 1) * (0.4 + 0.8 * Motion.Out(t)))
			return UDim2.fromOffset(d, d)
		end,
		ImageTransparency = function()
			local t = age()
			if t < 0 then return 1 end
			return 0.1 + 0.9 * t * t
		end,
	})
end

-- The water a flying shark sheds along its flank: a ring of WAKE_BITS squares, each taken in turn by the next "Wake"
-- beat, drifting back from where it was shed, falling and shrinking away. `beats` holds each square's last beat (a
-- plain table, written in place), `version` ticks as one is taken.
local WAKE_BITS = 20
local WAKE_LIFE = 0.7
local function sharkWake(
	now: () -> number,
	beats: { TSharkBeat },
	version: () -> number,
	colors: { Color3 },
	zIndex: number
): { Instance }
	local built = table.create(WAKE_BITS)
	for index = 1, WAKE_BITS do
		local side = 10 + 14 * ((index * 0.381966) % 1)
		local drift = Vector2.new(-90 * ((index * 0.618034) % 1) - 30, (index * 0.7548777) % 1 * 220 - 140)
		local color = colors[index % #colors + 1]
		local function age(): (number, TSharkBeat?)
			version()
			local beat = beats[index]
			if not beat then return -1, nil end
			local t = now() - beat.At
			return if t >= 0 and t < WAKE_LIFE then t else -1, beat
		end
		built[index] = create("Frame")({
			Name = `Wake{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			Visible = function()
				return (age()) >= 0
			end,
			Position = function()
				local t, beat = age()
				if t < 0 or not beat then return UDim2.new() end
				local at = beat.Point + drift * t + Vector2.new(0, 260 * t * t)
				return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
			end,
			Size = function()
				local t, beat = age()
				if t < 0 or not beat then return UDim2.new() end
				local grown = if beat.IsGiant then 1.5 else 1
				local d = math.max(math.round(side * grown * (1 - t / WAKE_LIFE)), 1)
				return UDim2.fromOffset(d, d)
			end,
			BackgroundTransparency = function()
				local t = age()
				if t < 0 then return 1 end
				return 0.1 + 0.9 * (t / WAKE_LIFE) ^ 2
			end,
		})
	end

	return built
end

-- The Jaws look's two rows of teeth over the stage's side of the card (the words keep their side): they gape on a shot
-- and snap shut past their rest as the shark hits the card's side, settling back.
local function sharkTeeth(
	now: () -> number,
	shot: () -> TSharkBeat,
	hit: () -> TSharkBeat,
	size: Vector2,
	shown: () -> number
): { Instance }
	local function open(): number
		local t = now()
		local lastShot, lastHit = shot(), hit()
		-- This shot's shark has hit: snapped shut past rest, settling back with a little rebound.
		if lastHit.At >= lastShot.At then
			local age = t - lastHit.At
			local giant = if lastHit.IsGiant then 1.5 else 1
			if age < SharkJuice.SNAP_IN then
				local share = age / SharkJuice.SNAP_IN
				return SharkJuice.GAPE * (1 - share) - SharkJuice.SNAP * giant * share * share
			end
			local share = (age - SharkJuice.SNAP_IN) / SharkJuice.SETTLE
			return if share < 3 then -SharkJuice.SNAP * giant * math.exp(-share * 4) * math.cos(share * 7) else 0
		end
		-- Fired and still in flight: gaping.
		local age = t - lastShot.At
		return if age >= 0 then SharkJuice.GAPE * Motion.Out(math.clamp(age / SharkJuice.GAPE_IN, 0, 1)) else 0
	end
	local wide = size.X - SharkJuice.TEETH_FROM
	local function row(isTop: boolean): ImageLabel
		return create("ImageLabel")({
			Name = if isTop then "TeethTop" else "TeethBottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = function()
				local away = math.round(open() + 60 * (1 - shown()))
				return if isTop
					then UDim2.fromOffset(SharkJuice.TEETH_FROM, -away)
					else UDim2.fromOffset(SharkJuice.TEETH_FROM, size.Y + away)
			end,
			Size = UDim2.fromOffset(wide, SharkJuice.TEETH_TALL),
			Rotation = if isTop then 0 else 180,
			BackgroundTransparency = 1,
			Image = Backdrop.IMAGES.SeaTeeth,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(SharkJuice.TEETH_TALL * 128 / 112, SharkJuice.TEETH_TALL),
			ZIndex = 4,
			-- Faded in toward the words' side, so the row comes out of the shade rather than starting at an edge.
			create("UIGradient")({
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.12, 0),
					NumberSequenceKeypoint.new(1, 0),
				}),
				Rotation = if isTop then 0 else 180,
			}),
		})
	end

	return { row(true), row(false) }
end

-- The Shark Launcher, the store's exclusive, on a card of its own at the top of FEATURED (and over another screen,
-- Popup): its name in his two lines, STORE EXCLUSIVE, its tier and rarity, what it does and its Gems as chips, and the
-- launcher itself over the whole face, firing a shark every few seconds the way it points, which bends a little down
-- and rams through the card's right side (Stage/Shark), its every beat drawn over it: the muzzle's flash, its wake,
-- the splash off the side, the jaws' teeth on the Jaws look. Its face is the look picked on the bench (Parts.Looks.Shark).
function Cards.Shark(state: Types.TShopState, actions: Types.TShopActions, spec: TCardSpec): Frame
	local offer = ShopCore.ByName.SharkLauncher
	local look = Parts.SharkLook()
	local accent = look.Accent
	local size = Layout.FEATURED
	local face = size - Vector2.one * 2 * Layout.EDGE
	local data = LoadoutCore.ByName[offer.Contents[1].Name :: string]
	local rarity = Parts.RARITIES[data.Rarity]
	local hand = hover(state, actions)
	local since = sinceSeen(state, spec)
	local cheer = Parts.Cheer(state, offer.Name)
	local called = call(state)
	local shift = function(): number
		return math.round(ScreenMotion.Title(true, since(), Timing.TITLE_DELAY))
	end
	local isInk = accent.R * 0.3 + accent.G * 0.59 + accent.B * 0.11 > 0.55

	-- The stage's beats and the clock what is drawn over it runs on (written only while the stage moves).
	local now = source(UiClock.Now())
	local shot = source(NO_BEAT)
	local hit = source(NO_BEAT)
	local rise = source(NO_BEAT)
	-- The wake's squares, each slot the last beat that took it.
	local wakeBeats = table.create(WAKE_BITS) :: { TSharkBeat }
	local wakeVersion = source(0)
	local wakeNext = 0
	local stage = SharkStage.Build({
		IsActive = spec.IsActive,
		Shown = spec.Deal,
		Light = hand.Light,
		Size = face,
		Ambient = look.Ambient,
		LightColor = look.Light,
		OnBeat = function(beat: SharkStage.TBeat, isGiant: boolean, at: Vector2)
			local stamped = { At = UiClock.Now(), Point = at, IsGiant = isGiant }
			if beat == "Shot" then
				shot(stamped)
			elseif beat == "Hit" then
				hit(stamped)
			elseif beat == "Wake" then
				wakeNext = wakeNext % WAKE_BITS + 1
				wakeBeats[wakeNext] = stamped
				wakeVersion(wakeVersion() + 1)
			else
				rise(stamped)
			end
		end,
		OnStep = function()
			now(UiClock.Now())
		end,
	}, {
		Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
		Size = UDim2.fromOffset(face.X, face.Y),
		ZIndex = 3,
	})

	-- The card thumps as a shark hits its side, as it does on a grant.
	local thump = derive(function(): number
		local current = hit()
		local t = (now() - current.At) / SharkJuice.THUMP_SECONDS
		return SharkJuice.THUMP * (if current.IsGiant then 1.6 else 1) * Motion.Bump(t)
	end)
	local cardCheer = {
		Since = cheer.Since,
		Flash = cheer.Flash,
		Ring = cheer.Ring,
		Shake = cheer.Shake,
		Punch = derive(function(): number
			return math.max(cheer.Punch(), thump())
		end),
	}

	local white = Palette.White
	local light = accent:Lerp(white, 0.55)
	local juice = create("Frame")({
		Name = "SharkJuice",
		Position = UDim2.fromOffset(Layout.EDGE, Layout.EDGE),
		Size = UDim2.fromOffset(face.X, face.Y),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		-- Over the water's front wave (the backdrop's over layer), under the words that follow it.
		ZIndex = 4,
		sharkGlow(now, shot, SharkJuice.FLASH, SharkJuice.FLASH_SIZE, light, 3),
		sharkBits(
			now,
			shot,
			SharkJuice.MUZZLE_BITS,
			SharkJuice.MUZZLE_BITS + 6,
			Vector2.new(-60, 40),
			SharkJuice.MUZZLE_SPEED,
			SharkJuice.MUZZLE_LIFE,
			300,
			{ white, light, Palette.Gold },
			Vector2.new(6, 13),
			3
		),
		sharkWake(now, wakeBeats, wakeVersion, { white, light, accent:Lerp(white, 0.25) }, 3),
		sharkGlow(now, hit, SharkJuice.HIT, 300, light, 3),
		sharkBits(
			now,
			hit,
			SharkJuice.SPLASH_BITS,
			SharkJuice.SPLASH_GIANT_BITS,
			-- Thrown back off the card's right side, where it rams through: up and left, some falling away.
			Vector2.new(-230, -120),
			SharkJuice.SPLASH_SPEED,
			SharkJuice.SPLASH_LIFE,
			SharkJuice.GRAVITY,
			{ white, light, accent, white },
			Vector2.new(8, 20),
			3
		),
		sharkBits(
			now,
			rise,
			SharkJuice.RISE_BITS,
			SharkJuice.RISE_BITS,
			Vector2.new(-150, -30),
			Vector2.new(120, 260),
			SharkJuice.RISE_LIFE,
			900,
			{ white, light },
			Vector2.new(5, 9),
			3
		),
		if look.HasTeeth then sharkTeeth(now, shot, hit, face, spec.Deal) else nil,
	})

	local items = {
		{ Text = "+ SHOOTS WHOLE SHARKS", Kind = "BITES", Color = accent, IsInk = isInk },
		{
			Text = `+ GIANT SHARK EVERY {SharkStage.GIANT_EVERY}TH SHOT`,
			Kind = `{rarity.Text} ATTACK`,
			Color = rarity.Accent,
			IsInk = rarity.IsInk,
		},
	}
	-- Its title, on the tag row beside the gun's kind: the card's chips end level with the price, three at most.
	local kindTags = { kindTag(rarity, `T{data.Tier} WEAPON`, cheer.Flash) }
	local sharkTitle = TitlesCore.OfBundle(offer.Name)
	if sharkTitle then
		table.insert(
			kindTags,
			Parts.TitlePair(sharkTitle, cheer.Flash, state.TitleClock, state.IsTitleMoving, nil, Layout.TAG)
		)
	end
	for _, content in offer.Contents do
		if content.Kind == "Gems" then
			table.insert(items, {
				Text = `+{Components.Commas(content.Amount :: number)}`,
				Kind = "GEMS",
				Color = Theme.Color.Gem,
				IsInk = true,
			})
		end
	end

	return card(state, hand, offer.Name, cardCheer, accent, size, spec, {
		art(state, spec, { Name = look.Theme, Section = "Featured" } :: any, size, {
			Art = "Rays",
			Accent = fixed(accent),
			Center = Vector2.new(880, 170),
			Diameter = 620,
			Floor = 150,
		}),
		stage,
		juice,
		tagRow(Layout.LEFT, Layout.WIDE_TAG, {
			Components.Tag({
				Accent = EXCLUSIVE,
				Text = "STORE EXCLUSIVE",
				Icon = EIcons.Star,
				Height = Layout.TAG,
				TextSize = math.round(Layout.TAG * 0.6),
				Pad = math.round(Layout.TAG * 0.4),
				Flash = cheer.Flash,
			}),
			Parts.Tag("GAMEPASS", accent, isInk, false, nil, Layout.TAG),
		}),
		title("SHARK", "LAUNCHER", accent, Layout.WIDE_TITLE, Layout.BIG_TITLE, shift),
		tagRow(Layout.LEFT, Layout.WIDE_TAGS, kindTags),
		chips(state, cardCheer, since, items, Layout.WIDE_CHIPS),
		overPrice(size, ShopCore.GemsWorth(offer)),
		if spec.IsBare then nil else buy(state, actions, offer, size, true, since, called),
	})
end

-- ============================== BUNDLES ==============================

-- STARTER PACK: once only, a gun, an accessory of its own, Gems, spins, brews and an outfit slot, in the prize's rays.
function Cards.StarterPack(state: Types.TShopState, actions: Types.TShopActions, spec: TCardSpec): Frame
	local offer = ShopCore.ByName.StarterPack
	local look = LOOKS[offer.Name]
	local size = Layout.BUNDLE
	local accent = look.Accent
	local hand = hover(state, actions)
	local light = hand.Light
	local cheer = Parts.Cheer(state, offer.Name)
	local since = sinceSeen(state, spec)
	-- Clear of the accessory's EXCLUSIVE tag, the longest of its rows.
	local center = Vector2.new(700, 196)

	return card(state, hand, offer.Name, cheer, accent, size, spec, {
		art(state, spec, offer, size, {
			Art = look.Art,
			Accent = fixed(accent),
			Center = center,
			Diameter = 480,
			Floor = 130,
		}),
		Parts.Tag("ONE TIME OFFER", accent, true, false, { Position = UDim2.fromOffset(Layout.LEFT, 36) }, Layout.TAG),
		title("STARTER", "PACK", accent, 86, Layout.TITLE),
		chips(state, cheer, since, contents(offer, state.IsRestricted()), 226),
		letteredPicture(look.Picture, center, 300, light, cheer, Layout.TITLE, accent),
		if spec.IsBare then nil else buy(state, actions, offer, size, false, since),
	})
end

-- ARSENAL BUNDLE: a gun of every tier, each in a cell of its own across the card with its name and rarity (the
-- reference's four). The guns are the picture: no case is drawn beside their models.
function Cards.Arsenal(state: Types.TShopState, actions: Types.TShopActions, spec: TCardSpec): Frame
	local offer = ShopCore.ByName.ArsenalBundle
	local look = LOOKS[offer.Name]
	local size = Layout.BUNDLE
	local accent = look.Accent
	local hand = hover(state, actions)
	local light = hand.Light
	local cheer = Parts.Cheer(state, offer.Name)
	local since = sinceSeen(state, spec)
	local cellSize = Layout.CELL
	local cells = {}
	for index, content in offer.Contents do
		if content.Kind ~= "Gun" then continue end
		local data = LoadoutCore.ByName[content.Name]
		local rarity = Parts.RARITIES[data.Rarity]
		local column, row = (index - 1) % 2, (index - 1) // 2
		-- Dealt in one after another as the card is first seen, and punched again as it cheers.
		local pop = derive(function(): number
			local stagger = Timing.CHIPS_STAGGER * (index - 1)
			local arrive = Motion.Bump((since() - Timing.CHIPS_DELAY - stagger) / Timing.CHIP_POP)
			return math.max(arrive, Motion.Bump((cheer.Since() - 0.08 * (index - 1)) / 0.32))
		end)
		cells[index] = Components.Card({
			Accent = rarity.Accent,
			Tint = 0.3,
			Edge = 2,
			GlowTransparency = 1,
		}, {
			Name = content.Name,
			-- From its middle, so its punch grows it evenly.
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				Layout.LEFT + column * (cellSize.X + Layout.CELL_GAP.X) + cellSize.X / 2,
				Layout.CELLS_TOP + row * (cellSize.Y + Layout.CELL_GAP.Y) + cellSize.Y / 2
			),
			Size = UDim2.fromOffset(cellSize.X, cellSize.Y),
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return 1 + 0.05 * pop()
				end,
			}),
			gun(function()
				return content.Name
			end, light, Layout.CELL_GUN_AT, Layout.CELL_GUN, 4, Layout.CELL_LEAN),
			Label({
				Position = UDim2.fromOffset(12, cellSize.Y - 31),
				Size = UDim2.fromOffset(cellSize.X - 24, 21),
				TextSize = 21,
				Text = string.upper(content.Name),
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 5,
			}),
			Parts.Tag(rarity.Text, rarity.Accent, rarity.IsInk, false, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 6),
				ZIndex = 5,
			}, 28),
		})
	end

	return card(state, hand, offer.Name, cheer, accent, size, spec, {
		art(state, spec, offer, size, {
			Art = look.Art,
			Accent = fixed(accent),
			Center = Vector2.new(size.X / 2, 260),
			Diameter = 700,
			Floor = 150,
		}),
		fittedWords("ARSENAL BUNDLE", accent, 600, Layout.TITLE, {
			Name = "Title",
			Position = UDim2.fromOffset(Layout.LEFT - 2, 34),
		}),
		Parts.Tag(`{#offer.Contents} GUNS, ONE EVERY TIER`, accent, false, true, {
			Position = UDim2.fromOffset(Layout.LEFT, 98),
		}, Layout.TAG),
		cells,
		if spec.IsBare then nil else buy(state, actions, offer, size, false, since),
	})
end

-- ============================== GEMS ==============================

-- A Gem pack or a pack of BOX SNACKS, two to a row: its own picture big in its look on the left, the amount and GEMS over its bonus, the price
-- and gift under them.
function Cards.GemPack(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	spec: TCardSpec
): Frame
	local look = LOOKS[offer.Name]
	local size = Layout.PACK
	local hand = hover(state, actions)
	local light = hand.Light
	local cheer = Parts.Cheer(state, offer.Name)
	local since = sinceSeen(state, spec)
	local isSnacks = offer.Section == "Snacks"
	local bonus = if isSnacks then ShopCore.SnacksBonus(offer) else ShopCore.GemsBonus(offer)
	local center = Vector2.new(170, size.Y / 2)

	local shown = letteredPicture(look.Picture, center, 180, light, cheer, PACK_AMOUNT, look.Accent)
	return card(state, hand, offer.Name, cheer, look.Accent, size, spec, {
		art(state, spec, offer, size, {
			Art = look.Art,
			Accent = fixed(look.Accent),
			Center = center,
			Diameter = 340,
			Floor = 90,
		}),
		shown,
		-- Up from where the plain words stood, so its block clears GEMS and the bonus under it.
		Lettered.Words({
			Name = "Amount",
			Position = UDim2.fromOffset(330, 22),
			Size = PACK_AMOUNT,
			Color = look.Accent,
			Text = `+{if isSnacks then offer.Contents[1].Amount else Components.Commas(gemsOf(offer))}`,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Gems",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(332, 88 + 13),
			Size = 26,
			Color = look.Accent,
			Text = if isSnacks then "BOX SNACKS" else "GEMS",
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}),
		if bonus > 0.05
			then Parts.Tag(`+{math.floor(bonus * 100)}% MORE`, Palette.Gold, true, false, {
				Position = UDim2.fromOffset(if isSnacks then 528 else 426, 86),
			}, 30)
			else nil,
		buy(state, actions, offer, size, false, since),
	}, Layout.PACK_TINT)
end

-- The biggest pack, across the whole row: its picture huge, the amount big, BEST VALUE and its bonus.
function Cards.MegaPack(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	spec: TCardSpec
): Frame
	local look = LOOKS[offer.Name]
	local size = Layout.MEGA
	local hand = hover(state, actions)
	local light = hand.Light
	local cheer = Parts.Cheer(state, offer.Name)
	local since = sinceSeen(state, spec)
	local bonus = ShopCore.GemsBonus(offer)
	local center = Vector2.new(260, size.Y / 2)

	local shown = letteredPicture(look.Picture, center, 250, light, cheer, MEGA_AMOUNT, look.Accent)
	return card(state, hand, offer.Name, cheer, look.Accent, size, spec, {
		art(state, spec, offer, size, {
			Art = look.Art,
			Accent = fixed(look.Accent),
			Center = center,
			Diameter = 520,
			Floor = 100,
		}),
		shown,
		Lettered.Words({
			Name = "Amount",
			Position = UDim2.fromOffset(500, 42),
			Size = MEGA_AMOUNT,
			Color = look.Accent,
			Text = `+{Components.Commas(gemsOf(offer))} GEMS`,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}),
		tagRow(504, 150, {
			Parts.Tag("BEST VALUE", Palette.Gold, true, false, nil, Layout.TAG),
			Parts.Tag(`+{math.floor(bonus * 100)}% MORE GEMS`, look.Accent, false, true, nil, Layout.TAG),
		}),
		buy(state, actions, offer, size, true, since, call(state)),
	}, Layout.PACK_TINT)
end

-- ============================== PASSES ==============================

-- What a pass laid across the row gives, a chip each: VIP's or PREMIUM REWARDS'.
local function perksOf(state: Types.TShopState, offer: ShopCore.TOffer): { string }
	if offer.Name == LevelRewardsCore.PASS then
		local premium = LevelRewardsCore.PREMIUM
		return {
			"+ A SECOND REWARD ON EVERY LEVEL",
			"+ EVERY LEVEL YOU ALREADY PASSED",
			`+ UP TO {Components.Commas(premium.Gems)} GEMS A LEVEL`,
			`+ {Components.Commas(premium.JackpotGems)} GEMS EVERY {premium.JackpotEvery} LEVELS`,
		}
	end

	local perks = {
		`+ {Components.Commas(offer.Contents[1].Amount :: number)} GEMS RIGHT NOW AND A VIP TAG`,
		`+ {math.floor(ShopCore.VIP_GEMS * 100 + 0.5)}% MORE GEMS AND XP FROM EVERY RUN`,
	}
	if not state.IsRestricted() then
		table.insert(perks, "+ 1 MORE FREE DAILY SPIN")
		table.insert(perks, "+ 1 MORE DAILY BREW IN THE LAB")
	end

	return perks
end

-- A pass: its own picture in its look on the left, its name, what it does, the price and the gift. `IsWide` lays it
-- across the row with its perks as chips (Parts.WidePass, and VIP always).
function Cards.Pass(
	state: Types.TShopState,
	actions: Types.TShopActions,
	offer: ShopCore.TOffer,
	spec: TCardSpec
): Frame
	local look = LOOKS[offer.Name]
	local isWide = spec.IsWide == true
	local size = if isWide then Layout.PASS_WIDE else Layout.PASS
	local hand = hover(state, actions)
	local light = hand.Light
	local cheer = Parts.Cheer(state, offer.Name)
	local since = sinceSeen(state, spec)
	local center = Vector2.new(if isWide then 190 else 150, size.Y / 2)
	local left = if isWide then 380 else 300
	local nameSize = if isWide then 72 else 46

	local shown =
		letteredPicture(look.Picture, center, if isWide then 200 else 170, light, cheer, nameSize, look.Accent)

	local body
	if isWide then
		local perks = perksOf(state, offer)
		local secondColumn = derive(function(): number
			local longest = math.max(Parts.ChipWidth(perks[1], Layout.CHIP), Parts.ChipWidth(perks[2], Layout.CHIP))
			return math.max(Layout.PERK_COLUMN, longest + Layout.PERK_GAP)
		end)
		local row = {}
		for index, perk in perks do
			local pop = derive(function(): number
				return Motion.Bump((cheer.Since() - 0.1 - 0.07 * (index - 1)) / 0.3)
			end)
			-- Two to a column, the columns side by side: four stacked ran out past the card's bottom.
			local column = (index - 1) // 2
			local y = ((index - 1) % 2) * Layout.CHIP_STEP + Layout.CHIP / 2
			row[index] = Parts.Chip(perk, look.Accent, pop, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.fromOffset(column * secondColumn(), y)
				end,
			}, Layout.CHIP)
		end
		body = create("Frame")({
			Name = "Perks",
			Position = UDim2.fromOffset(left, 124),
			Size = UDim2.fromOffset(900, 2 * Layout.CHIP_STEP),
			BackgroundTransparency = 1,
			ZIndex = 4,
			row,
		})
	else
		body = faceWords({
			Name = "Description",
			Position = UDim2.fromOffset(left, 88),
			Size = UDim2.fromOffset(size.X - left - Layout.RIGHT, 50),
			FontFace = Font.DisplayBold,
			TextSize = 20,
			TextWrapped = true,
			TextColor3 = Palette.Lavender,
			Text = offer.Description,
		})
	end

	return card(state, hand, offer.Name, cheer, look.Accent, size, spec, {
		art(state, spec, offer, size, {
			Art = look.Art,
			Accent = fixed(look.Accent),
			Center = center,
			Diameter = if isWide then 420 else 260,
			Floor = 80,
		}),
		shown,
		fittedWords(offer.Title, look.Accent, size.X - left - Layout.RIGHT, nameSize, {
			Name = "Name",
			Position = UDim2.fromOffset(left - 2, if isWide then 36 else 34),
		}),
		body,
		if spec.IsBare then nil else buy(state, actions, offer, size, isWide, since),
	})
end

return Cards
