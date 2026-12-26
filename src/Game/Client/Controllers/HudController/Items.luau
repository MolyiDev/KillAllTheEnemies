--!nonstrict
-- HEAL ALL and NUKE ALL (UIMatt.md, Usable Items), beside the abilities column: over it, where he drew them, they
-- pushed its ULT card onto Roblox's jump button on a phone once the cards grew to read there. Neither is on the screen
-- until the moment calls for it (the user's, 2026-12-26: a new player met thirteen buttons at once): it pops in big,
-- breathes and catches the light, and is gone as the moment passes. One at a time, and init decides which
-- (state.AskedItem): the heal with a squadmate down or at low health, then the nuke over a big crowd. HEAL ALL also
-- brings back who is down, so while a squadmate is it says REVIVE ALL: the same product, a name for what it does now.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local Upgrades = require(script.Parent.Upgrades)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local Items = {}

-- The strip, at 1080: its right edge from the screen's right (28 px off the abilities column, whose brackets reach 16
-- px out under a press), its top and height (the column's first two cards'), a card before it grows, the glyph and the
-- label.
local STRIP_RIGHT = 40 + Upgrades.Card.SIZE + 28
local CARD = Vector2.new(112, 108)
local TOP = 214
local HEIGHT = 238
local GLYPH = Vector2.new(56, 49)
-- The picture's longer side: between the price tag on the card's top edge and the label.
local PICTURE_SIZE = 58
local LABEL_Y = 90
local LABEL_TEXT = 20
-- A card's size on the screen, its breath (share and beats a second) and how often the light runs across it.
local GROWN = 1.65
local BREATH = 0.035
local BREATH_HZ = 1.2
local SHEEN_EVERY = 2.2
local SHEEN_SECONDS = 0.7
-- On a narrow screen the boss's bar, or an event's panel, comes out as far as the spot: the card then stands CLEAR
-- under it instead, its centre no lower than LOWEST (over a phone's fire button, whose top is 572 down the screen).
-- EXTENT is how far it comes out from its centre: grown, at the top of its breath, with its brackets open. SPOT is its
-- centre from the strip's top left: its brackets' edge on the strip's right one, half way down it.
local CLEAR = 14
local BRACKETS = Components.BRACKET.OUTSET + Components.BRACKET.OPEN
local EXTENT = (CARD / 2 + Vector2.one * BRACKETS) * (GROWN + BREATH)
local SPOT = Vector2.new(math.round(CARD.X - EXTENT.X), HEIGHT / 2)
local LOWEST = 572 - CLEAR - EXTENT.Y - TOP
-- Coming in: a little past its size and back, the one flourish here. Going, it slows into nothing: on the way in's loose
-- spring it was cut off at full speed. Under GONE of its size it is not drawn.
local PROMPT_SPRING = 0.42
local PROMPT_DAMPING = 0.68
local GONE = 0.02
-- Under the hand: how much the glyph grows with the card's rise.
local GLYPH_RISE = 0.12
-- On a pad, the button that takes the selection to the card (Select, HudController) on its top right corner.
local PAD_KEY = 30

Items.PAD_KEY = Enum.KeyCode.ButtonSelect
-- The strip, for the corner the HUD keeps clear (Shop.CORNER): its right edge from the screen's right and its width.
Items.STRIP_RIGHT = STRIP_RIGHT
Items.STRIP_WIDTH = CARD.X

type TItem = {
	Name: string,
	-- Either may be a source, for a card whose name follows the moment.
	Picture: string | () -> string,
	Label: string | () -> string,
	Accent: Color3,
	IsAsked: () -> boolean,
	ProductId: number,
}

-- An item's label, its source words.
local function wordsOf(item: TItem): string
	local label = item.Label
	return if type(label) == "function" then label() else label
end

-- `drop`: how far under its spot the card stands now.
local function card(state: Types.THudState, actions: Types.TActions, item: TItem, drop: () -> number): TextButton
	local hand = Hand.React("Take")
	local function there(): number
		return if item.IsAsked() then 1 else 0
	end
	local loose = Hand.Spring(there, PROMPT_SPRING, PROMPT_DAMPING)
	local calm = Hand.Spring(there, PROMPT_SPRING, 1)
	-- The loose one is ahead both ways, so the larger is it coming in and the calm one going, with no jump between them
	-- when the moment turns half way.
	local presence = derive(function(): number
		return math.max(loose(), calm())
	end)
	local isDrawn = derive(function(): boolean
		return presence() > GONE
	end)

	local wave = function(): number
		if not isDrawn() then return 0 end
		return math.sin(state.Breath() * math.pi * 2 * BREATH_HZ) * math.clamp(presence(), 0, 1)
	end

	local sheenAt = function(): number
		local now = state.Breath()
		return Motion.Progress(now % SHEEN_EVERY, 0, SHEEN_SECONDS)
	end

	return Components.Button({
		Name = item.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
		BackgroundTransparency = 1,
		Position = function()
			return UDim2.fromOffset(SPOT.X, math.round(SPOT.Y + drop()))
		end,
		-- The one asking over one still on its way out.
		ZIndex = function()
			return if item.IsAsked() then 2 else 1
		end,
		Activated = function()
			if not item.IsAsked() then return end
			hand.Commit()
			actions.BuyProduct(item.ProductId)
		end,
		Visible = function()
			return isDrawn() and Switched.IsProductOn(item.ProductId)
		end,
		hand.Events,
		create("Frame")({
			Name = "PadKeyHolder",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(PAD_KEY, PAD_KEY),
			BackgroundTransparency = 1,
			ZIndex = 6,
			-- The card is drawn grown; the key keeps its own size on it.
			create("UIScale")({ Scale = 1 / GROWN }),
			Components.PadGlyph(Items.PAD_KEY, PAD_KEY, { ZIndex = 6 }),
		}),
		create("UIScale")({
			Scale = function()
				return math.max(GROWN * presence() + BREATH * wave(), 0) * hand.Scale()
			end,
		}),
		Components.Card({
			Accent = item.Accent,
			Tint = 0.45,
			GlowTransparency = function()
				return 0.7 - math.max(0.4 + 0.12 * wave(), 0.4 * hand.Light())
			end,
			Brackets = hand.Rise,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 4, 3),
		}),
		-- The light running across the card while it asks, cut at the card's edges (the face's brackets stand outside
		-- it, so the face itself cannot clip).
		create("Frame")({
			Name = "SheenWindow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 3,
			Components.Sheen(
				Hand.Sheen(hand, function()
					return if item.IsAsked() then sheenAt() else 0
				end),
				3
			),
		}),
		Components.Picture(item.Picture, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(GLYPH.X, GLYPH.Y),
			Size = Components.PictureBox(PICTURE_SIZE),
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return 1 + 0.06 * wave() + GLYPH_RISE * hand.Rise()
				end,
			}),
		}),
		-- Lettered in the card's accent, its translation fitted inside the card.
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, LABEL_Y),
			Text = function(): string
				return wordsOf(item)
			end,
			Size = LABEL_TEXT,
			Color = item.Accent,
			-- 2 px off each edge: a long translation keeps 18 px (UI.md, words in every language).
			MaxWidth = CARD.X - 4,
			ZIndex = 2,
		}),
		-- What it costs, as the Gold packs wear theirs.
		Upgrades.PriceTag(RunProductsCore.ById[item.ProductId].Robux, true),
	}) :: TextButton
end

-- `reach` and `bottom`: how far the piece under the wave plate comes out from the screen's middle, and how far down.
function Items.Build(state: Types.THudState, actions: Types.TActions, reach: () -> number, bottom: () -> number): Frame
	local isCrowded = derive(function(): boolean
		local width = state.ScreenWidth()
		if width <= 0 then return false end
		local left = width - STRIP_RIGHT - CARD.X + SPOT.X - EXTENT.X
		return left < width / 2 + reach() + CLEAR
	end)
	local drop = Hand.Spring(function(): number
		if not isCrowded() then return 0 end
		return math.clamp(bottom() + CLEAR + EXTENT.Y - TOP, SPOT.Y, LOWEST) - SPOT.Y
	end, PROMPT_SPRING)
	-- Held once the moment passes, so the card leaves under the name it asked by.
	local wasReviving = false
	local isReviving = derive(function(): boolean
		local asked = state.AskedItem()
		if asked == "Heal" or asked == "Revive" then wasReviving = asked == "Revive" end
		return wasReviving
	end)

	return create("Frame")({
		Name = "Items",
		Position = UDim2.new(1, -STRIP_RIGHT - CARD.X, 0, TOP),
		Size = UDim2.fromOffset(CARD.X, HEIGHT),
		BackgroundTransparency = 1,
		Visible = function()
			local phase = state.Phase()
			return (phase == "Preparing" or phase == "Fighting") and hudLocks.Shown("Items")
		end,
		card(state, actions, {
			Name = "HealAll",
			Picture = function(): string
				return if isReviving() then EIcons.Revive else EIcons.Potion
			end,
			Label = function(): string
				return if isReviving() then Translate.Mark("REVIVE ALL") else Translate.Mark("HEAL ALL")
			end,
			Accent = Palette.Green,
			IsAsked = function(): boolean
				local asked = state.AskedItem()
				return asked == "Heal" or asked == "Revive"
			end,
			ProductId = EProducts.HealAll,
		}, drop),
		card(state, actions, {
			Name = "NukeAll",
			Picture = EIcons.Bomb,
			Label = Translate.Mark("NUKE ALL"),
			Accent = Palette.Gold,
			IsAsked = function(): boolean
				return state.AskedItem() == "Nuke"
			end,
			ProductId = EProducts.NukeAll,
		}, drop),
	})
end

return Items
