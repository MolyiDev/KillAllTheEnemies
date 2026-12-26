--!nonstrict
-- HEAL ALL and NUKE ALL (UIMatt.md, Usable Items), one over the other in a strip beside the abilities column, its
-- first two cards' height: over the column, where he drew them, they pushed its ULT card onto Roblox's jump button on a
-- phone once the cards grew to read there. The one the moment calls for asks to be bought: it leaves its slot for a
-- spot beside the pair, grows, breathes and catches the light until the moment passes (init decides which: the heal
-- with a squadmate down, then the nuke over a big crowd, then the heal at low health). HEAL ALL also brings back who is
-- down, so while a squadmate is it says REVIVE ALL: the same product, a name for what it does now. NUKE ALL is grey with
-- nothing to kill, and still takes a press: it goes off as the next ones come.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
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
-- px out under a press and these 13), its width and top (the column's first card's), a card, the gap down, the glyph
-- and the label; and where a prompted card goes (its centre, from the strip's top-left), out to the strip's left
-- between the two, clear of the fire button under them on a phone.
local STRIP_RIGHT = 40 + Upgrades.Card.SIZE + 28
local CARD = Vector2.new(112, 108)
local TOP = 214
local GAP = 22
local GLYPH = Vector2.new(56, 44)
-- The picture's longer side.
local PICTURE_SIZE = 62
local LABEL_Y = 90
local LABEL_TEXT = 20
-- 136 px out: grown, breathing and under the hand, its brackets still stand 14 px off the strip's.
local SPOT = Vector2.new(-136, CARD.Y + GAP / 2)
-- A prompted card's size, its breath (share and beats a second) and how often the light runs across it.
local GROWN = 1.65
local BREATH = 0.035
local BREATH_HZ = 1.2
local SHEEN_EVERY = 2.2
local SHEEN_SECONDS = 0.7
-- On a narrow screen the boss's bar, or an event's panel, comes out as far as the spot: the card then stands CLEAR
-- under it instead, its centre no lower than LOWEST (over a phone's fire button, whose top is 572 down the screen).
-- EXTENT is how far it comes out from its centre: grown, at the top of its breath, with its brackets open.
local CLEAR = 14
local BRACKETS = Components.BRACKET.OUTSET + Components.BRACKET.OPEN
local EXTENT = (CARD / 2 + Vector2.one * BRACKETS) * (GROWN + BREATH)
local LOWEST = 572 - CLEAR - EXTENT.Y - TOP
-- The move out to the spot: a little past and back, the one flourish here.
local PROMPT_SPRING = 0.42
local PROMPT_DAMPING = 0.68
-- A card that is off (IsOff): its accent, how dark its picture, how far the hand over it brings it back, and the fade.
local OFF_ACCENT = Palette.Grey:Lerp(Palette.Ink, 0.35)
local OFF_PICTURE = Color3.fromRGB(92, 92, 112)
local OFF_LIT = 0.6
local OFF_PERIOD = 0.3
-- Under the hand: how much the glyph grows with the card's rise.
local GLYPH_RISE = 0.12
-- On a pad, the button that takes the selection to a prompted card (Select, HudController) on its top right corner,
-- growing in and out with the prompt.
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
	Home: Vector2,
	IsPrompted: () -> boolean,
	-- Drawn grey, for a card with nothing to do now. It is pressed as ever.
	IsOff: (() -> boolean)?,
	ProductId: number,
}

-- `drop`: how far under its spot a prompted card stands now.
-- An item's label, its source words.
local function wordsOf(item: TItem): string
	local label = item.Label
	return if type(label) == "function" then label() else label
end

local function card(state: Types.THudState, actions: Types.TActions, item: TItem, drop: () -> number): TextButton
	local hand = Hand.React("Take")
	local emphasis = Hand.Spring(function()
		return if item.IsPrompted() then 1 else 0
	end, PROMPT_SPRING, PROMPT_DAMPING)

	local isOff = item.IsOff
	local off: (() -> number)? = if isOff
		then Hand.Spring(function(): number
			return if isOff() then 1 - OFF_LIT * hand.Light() else 0
		end, OFF_PERIOD)
		else nil
	-- `color` while on, toward `grey` as the card goes off: a source only for a card that can, so the others stay baked.
	local function shaded(color: Color3, grey: Color3): any
		if not off then return color end
		return function(): Color3
			return color:Lerp(grey, math.clamp(off(), 0, 1))
		end
	end

	local wave = function(): number
		local e = emphasis()
		if e < 0.01 then return 0 end
		return math.sin(state.Breath() * math.pi * 2 * BREATH_HZ) * math.clamp(e, 0, 1)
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
			local at = item.Home:Lerp(SPOT + Vector2.new(0, drop()), emphasis())
			return UDim2.fromOffset(math.round(at.X), math.round(at.Y))
		end,
		ZIndex = function()
			return if emphasis() > 0.05 then 3 else 1
		end,
		Activated = function()
			hand.Commit()
			actions.BuyProduct(item.ProductId)
		end,
		Visible = function()
			return Switched.IsProductOn(item.ProductId)
		end,
		hand.Events,
		create("Frame")({
			Name = "PadKeyHolder",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(PAD_KEY, PAD_KEY),
			BackgroundTransparency = 1,
			Visible = function()
				return emphasis() > 0.01
			end,
			ZIndex = 6,
			-- The card grows as it asks; the picture keeps its own size on it.
			create("UIScale")({
				Scale = function()
					local e = math.clamp(emphasis(), 0, 1)
					return e / (1 + (GROWN - 1) * e)
				end,
			}),
			Components.PadGlyph(Items.PAD_KEY, PAD_KEY, { ZIndex = 6 }),
		}),
		create("UIScale")({
			Scale = function()
				return (1 + (GROWN - 1) * emphasis() + BREATH * wave()) * hand.Scale()
			end,
		}),
		Components.Card({
			Accent = item.Accent,
			LitAccent = if off then OFF_ACCENT else nil,
			Lit = off,
			Glow = shaded(item.Accent, OFF_ACCENT),
			Tint = 0.45,
			GlowTransparency = function()
				local e = math.clamp(emphasis(), 0, 1)
				return 0.7
					+ (if off then 0.2 * math.clamp(off(), 0, 1) else 0)
					- math.max(0.4 * e + 0.12 * wave(), 0.4 * hand.Light())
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
		-- The light running across a card that is asking, cut at the card's edges (the face's brackets stand outside
		-- it, so the face itself cannot clip).
		create("Frame")({
			Name = "SheenWindow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 3,
			Components.Sheen(
				Hand.Sheen(hand, function()
					return if emphasis() > 0.5 then sheenAt() else 0
				end),
				3
			),
		}),
		Components.Picture(item.Picture, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(GLYPH.X, GLYPH.Y),
			Size = Components.PictureBox(PICTURE_SIZE),
			ImageColor3 = shaded(Palette.White, OFF_PICTURE),
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return 1 + 0.06 * wave() + GLYPH_RISE * hand.Rise()
				end,
			}),
		}),
		-- Lettered in the card's accent (grey while it can do nothing), its translation fitted inside the card.
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, LABEL_Y),
			Text = function(): string
				return wordsOf(item)
			end,
			Size = LABEL_TEXT,
			Color = shaded(item.Accent, OFF_ACCENT),
			-- 2 px off each edge: a long translation keeps 18 px (UI.md, words in every language).
			MaxWidth = CARD.X - 4,
			ZIndex = 2,
		}),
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
	local isReviving = derive(function(): boolean
		return #state.Downed() > 0
	end)

	return create("Frame")({
		Name = "Items",
		Position = UDim2.new(1, -STRIP_RIGHT - CARD.X, 0, TOP),
		Size = UDim2.fromOffset(CARD.X, CARD.Y * 2 + GAP),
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
			Home = CARD / 2,
			IsPrompted = state.IsHealPrompted,
			ProductId = EProducts.HealAll,
		}, drop),
		card(state, actions, {
			Name = "NukeAll",
			Picture = EIcons.Bomb,
			Label = Translate.Mark("NUKE ALL"),
			Accent = Palette.Gold,
			Home = Vector2.new(CARD.X / 2, CARD.Y * 1.5 + GAP),
			IsPrompted = state.IsNukePrompted,
			IsOff = state.IsNukeIdle,
			ProductId = EProducts.NukeAll,
		}, drop),
	})
end

return Items
