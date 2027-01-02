--!nonstrict
-- Prizes on screen, one look wherever a list of them (PrizesCore) is shown: a kind's picture, colour and word in one
-- table, a row of them centred (each a picture and its words, "60", "15 XP", "1 SPIN"), and the band an order card
-- wears across its foot (the settings rows' glass, PRIZES over the row). A prize can be dim (not won yet) and lit, and
-- flashes as it is paid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Lettered = require(script.Parent.Lettered)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette

type TPrize = PrizesCore.TPrize

-- What each kind is drawn as: its picture, its words' colour, and the word after a count (nil: the number alone, or
-- the thing's own name for a kind with no count). Never white: the lettering's lower half and block take the colour.
export type TKindLook = { Picture: string, Color: Color3, Word: string?, Plural: string? }

local KINDS: { [PrizesCore.TKind]: TKindLook } = table.freeze({
	Gems = { Picture = EIcons.Gem, Color = Palette.Gold },
	Xp = {
		Picture = EIcons.Rank,
		Color = Theme.Color.Xp,
		Word = Translate.Mark("{amount} XP"),
		Plural = Translate.Mark("{amount} XP"),
	},
	Spins = {
		Picture = EIcons.PrizeWheel,
		Color = Palette.Pink,
		Word = Translate.Mark("{amount} SPIN"),
		Plural = Translate.Mark("{amount} SPINS"),
	},
	Snacks = { Picture = EIcons.BoxSnack, Color = Palette.Gold },
	Brews = {
		Picture = EIcons.Flask,
		Color = Palette.Green,
		Word = Translate.Mark("{amount} BREW"),
		Plural = Translate.Mark("{amount} BREWS"),
	},
	-- Its own type's picture and name (PictureOf, WordsOf).
	Shards = {
		Picture = EIcons.ShardBasic,
		Color = Palette.Green,
		Word = Translate.Mark("{amount} {type} SHARD"),
		Plural = Translate.Mark("{amount} {type} SHARDS"),
	},
	OutfitSlots = {
		Picture = EIcons.Hanger,
		Color = Palette.Steel,
		Word = Translate.Mark("{amount} OUTFIT SLOT"),
		Plural = Translate.Mark("{amount} OUTFIT SLOTS"),
	},
	EmoteSlots = {
		Picture = EIcons.Emotes,
		Color = Palette.Pink,
		Word = Translate.Mark("{amount} EMOTE SLOT"),
		Plural = Translate.Mark("{amount} EMOTE SLOTS"),
	},
	PotionSlot = { Picture = EIcons.PotionRack, Color = Palette.Pink },
	Gun = { Picture = EIcons.Rifle, Color = Palette.Gold },
	Class = { Picture = EIcons.ClassHuman, Color = Palette.Gold },
	Equipment = { Picture = EIcons.Helmet, Color = Palette.Gold },
	Cosmetic = { Picture = EIcons.Crown, Color = Palette.Gold },
	Emote = { Picture = EIcons.Emotes, Color = Palette.Pink },
} :: any)

-- The band: the settings rows' face and accent (SettingsUI), a hint of the card's own accent at its top.
local BAND = table.freeze({
	HEIGHT = 104,
	INSET = 4,
	CORNER = 2,
	ROW_FACE = Color3.fromRGB(26, 17, 48),
	ROW_ACCENT = Color3.fromRGB(118, 93, 180),
	TITLE_Y = 9,
	TITLE_TEXT = 20,
	RULE_Y = 36,
	RULE_WIDTH = 0.62,
	ROW_Y = 46,
	ROW_HEIGHT = 44,
	-- A row of three is drawn smaller, so it fits a 300 px card: its words then still at least LEAST_TEXT.
	SIZE_TWO = 28,
	SIZE_THREE = 24,
	-- With a prize that has a name (an aura), the counted ones stand on one line and it on the next: one line of them
	-- all ran out of the card.
	LINE_Y = table.freeze({ 40, 68 }),
	LINE_HEIGHT = 28,
	WORDS = 24,
})

local EDGE_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.85),
	NumberSequenceKeypoint.new(0.5, 0.05),
	NumberSequenceKeypoint.new(1, 0.85),
})

local PrizeParts = {}

PrizeParts.KINDS = KINDS
PrizeParts.BAND_HEIGHT = BAND.HEIGHT
PrizeParts.BAND_INSET = BAND.INSET
-- A row's flash on a payout: how much it grows and whitens at its peak.
PrizeParts.FLASH_GROW = 0.22
PrizeParts.FLASH_WHITE = 0.6
-- The least a word is drawn at (no word under 20 px at 1080).
local LEAST_TEXT = 20

-- The words after a prize's picture in the player's language: "60", "15 XP", "2 SPINS", a gun's or a piece's name. A
-- counted kind's Word and Plural are templates with the amount's gap.
function PrizeParts.WordsOf(prize: TPrize): string
	local look = KINDS[prize.Kind]
	if PrizesCore.IsCounted(prize.Kind) then
		local amount = prize.Amount or 0
		local template = if amount == 1 then look.Word else look.Plural
		local shown = Components.Commas(amount)
		if not template then return shown end
		if prize.Kind ~= "Shards" then return Translate.F(template, { amount = shown }) end
		return Translate.F(template, { amount = shown, type = Translate.T(string.upper(prize.Name or "")) })
	end
	if prize.Kind == "Class" then
		local class = DataCore.Classes.ById[prize.ClassId or 0]
		return if class then Translate.T(string.upper(class.Name)) else ""
	end

	return Translate.T(string.upper(prize.Name or ""))
end

-- WordsOf where no picture says what a bare number is: "250 GEMS", "1 BOX SNACK" too. `isShort`: shards without their
-- type, which is in the picture beside ("+3 EXPLOSIVE SHARDS" ran under LEAST_TEXT on a reward's card).
function PrizeParts.TitleOf(prize: TPrize, isShort: boolean?): string
	local amount = prize.Amount or 0
	if prize.Kind == "Gems" then
		return Translate.F("{count} GEMS", { count = Components.Commas(amount) })
	elseif prize.Kind == "Snacks" then
		return if amount == 1 then Translate.T("1 BOX SNACK") else Translate.F("{count} BOX SNACKS", { count = amount })
	elseif prize.Kind == "Shards" and isShort then
		return if amount == 1 then Translate.T("1 SHARD") else Translate.F("{count} SHARDS", { count = amount })
	end

	return PrizeParts.WordsOf(prize)
end

-- The picture a prize is drawn with: its kind's, but an aura's own (it has no model to know it by), a weapon's, an
-- emote's, a class's and a type of shards'.
function PrizeParts.PictureOf(prize: TPrize): string
	if prize.Kind == "Emote" then
		for _, emote in DataCore.Emotes.Every do
			if emote.Name == prize.Name then return emote.Icon end
		end
	end
	if prize.Kind == "Class" then
		local class = DataCore.Classes.ById[prize.ClassId or 0]
		if class then return class.Icon end
	end
	if prize.Kind == "Gun" then
		local gun = LoadoutCore.ByName[prize.Name or ""]
		-- Taken to fill its box (rendered/guns/even.py): its own render is mostly margin at a row's size.
		if gun then return (EIcons :: { [string]: string })[`{gun.Icon}Even`] or gun.Icon end
	end
	if prize.Kind == "Shards" then return ShardsCore.ByName[prize.Name :: string].Icon end
	local look = if prize.Kind == "Cosmetic" then EquipmentCore.LookByName[prize.Name or ""] else nil
	local cosmetic = if look then look.Cosmetic else nil
	return if cosmetic and cosmetic.Aura and cosmetic.Picture then cosmetic.Picture else KINDS[prize.Kind].Picture
end

export type TRowSpec = {
	Prizes: () -> { TPrize },
	-- A prize's picture size in px; its words a little smaller unless TextSize says, the whole row scaled by Scale.
	Size: number,
	TextSize: number?,
	Scale: (() -> number)?,
	-- "+60" for "60": where no word near says it is a prize, a picture and a number read as a price.
	IsGain: boolean?,
	-- 0 (dim, not won) to 1 (lit), and its payout flash 0 to 1, by the prize's place in the list.
	Lit: ((order: number) -> number)?,
	Flash: ((order: number) -> number)?,
	-- Told the picture each prize is drawn with, so a payout can fly out of it.
	Mark: ((order: number, picture: GuiObject) -> ())?,
	ZIndex: number?,
}

-- Px a Row of `prizes` takes at its full size, `size` and `textSize` as its spec's: a card is made as wide as this.
function PrizeParts.RowWidth(prizes: { TPrize }, size: number, textSize: number?): number
	local text = textSize or math.max(LEAST_TEXT, math.round(size * 0.82))
	local each = Components.PictureBox(size).X.Offset + math.round(size * 0.15)
	local width = math.round(size * 0.6) * math.max(#prizes - 1, 0)
	for _, prize in prizes do
		width += each + TextFit.Width(PrizeParts.WordsOf(prize), text)
	end
	return width
end

-- The prizes in one row, centred in the frame `props` places, each picture and its words lettered.
function PrizeParts.Row(spec: TRowSpec, props: { [any]: any }): Frame
	local zIndex = spec.ZIndex or 6
	local size = spec.Size
	local textSize = spec.TextSize or math.max(LEAST_TEXT, math.round(size * 0.82))
	local scale = spec.Scale or function(): number
		return 1
	end
	local function lit(order: number): number
		return if spec.Lit then spec.Lit(order) else 1
	end
	local function flash(order: number): number
		return if spec.Flash then spec.Flash(order) else 0
	end

	local chips = vide.indexes(spec.Prizes, function(prize: () -> TPrize, order: number)
		local look = vide.derive(function(): TKindLook
			return KINDS[prize().Kind] or KINDS["Gems" :: PrizesCore.TKind]
		end)
		local color = function(): Color3
			local dim = look().Color:Lerp(Palette.Grey, 0.3 * (1 - lit(order)))
			return dim:Lerp(Palette.White, PrizeParts.FLASH_WHITE * flash(order))
		end

		return create("Frame")({
			Name = `Prize{order}`,
			LayoutOrder = order,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, size),
			ZIndex = zIndex,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, math.round(size * 0.15)),
			}),
			create("UIScale")({
				Scale = function()
					return scale() * (1 + PrizeParts.FLASH_GROW * flash(order))
				end,
			}),
			Lettered.Picture({
				Name = "Picture",
				Picture = function(): string
					return PrizeParts.PictureOf(prize())
				end,
				Longest = size,
				LetterSize = textSize,
				Color = color,
				LayoutOrder = 1,
				ZIndex = zIndex,
				ImageTransparency = function()
					return 0.35 * (1 - lit(order))
				end,
				vide.action(function(instance: Instance)
					if spec.Mark then spec.Mark(order, instance :: GuiObject) end
				end),
			}),
			Lettered.Words({
				Name = "Words",
				LayoutOrder = 2,
				Size = textSize,
				IsVerbatim = true,
				ZIndex = zIndex,
				Text = function()
					local words = PrizeParts.WordsOf(prize())
					return if spec.IsGain and PrizesCore.IsCounted(prize().Kind) then `+{words}` else words
				end,
				Color = color,
			}),
		})
	end)

	return create("Frame")({
		Name = "Row",
		BackgroundTransparency = 1,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.round(size * 0.6)),
		}),
		chips,
		props,
	})
end

export type TBandSpec = {
	Prizes: () -> { TPrize },
	-- The card's accent: the band's top takes a hint of it, its lit edge is it.
	Accent: () -> Color3,
	Lit: ((order: number) -> number)?,
	Flash: ((order: number) -> number)?,
	Mark: ((order: number, picture: GuiObject) -> ())?,
	-- 0 to 1: the green wash over the band as its prizes are paid.
	Wash: (() -> number)?,
	ZIndex: number?,
}

-- The band's lit top edge in the card's accent, bright in the middle and gone at the ends.
local function litEdge(accent: () -> Color3, zIndex: number): Frame
	return Components.Hairline(
		2,
		function(): Color3
			return accent():Lerp(Palette.White, 0.25)
		end,
		0,
		{
			Name = "Edge",
			Size = UDim2.new(1, 0, 0, 2),
			ZIndex = zIndex,
		},
		false,
		EDGE_FADE
	)
end

-- One line of the band's prizes: the counted ones, or (`isNamed`) those with a name of their own, which come after them
-- in every list and stand on a line under theirs.
local function bandRow(spec: TBandSpec, isNamed: boolean, zIndex: number): Frame
	local own = vide.derive(function(): { TPrize }
		local list = {}
		for _, prize in spec.Prizes() do
			if PrizesCore.IsCounted(prize.Kind) ~= isNamed then table.insert(list, prize) end
		end
		return list
	end)
	local hasBoth = vide.derive(function(): boolean
		return #own() > 0 and #own() < #spec.Prizes()
	end)
	-- A prize's place in the whole list, which the owner counts by.
	local function placeOf(order: number): number
		return if isNamed then order + #spec.Prizes() - #own() else order
	end
	local function placed(tell: ((order: number) -> number)?): ((order: number) -> number)?
		if not tell then return nil end
		return function(order: number): number
			return tell(placeOf(order))
		end
	end
	local mark = spec.Mark

	return PrizeParts.Row({
		Prizes = own,
		Size = BAND.SIZE_TWO,
		TextSize = BAND.WORDS,
		Scale = function(): number
			return if #spec.Prizes() >= 3 or hasBoth() then BAND.SIZE_THREE / BAND.SIZE_TWO else 1
		end,
		Lit = placed(spec.Lit),
		Flash = placed(spec.Flash),
		Mark = if mark
			then function(order: number, picture: GuiObject)
				mark(placeOf(order), picture)
			end
			else nil,
		ZIndex = zIndex,
	}, {
		-- Over the band's own faces: a frame of no ZIndex stood under its square top.
		ZIndex = zIndex,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.new(0.5, 0, 0, if hasBoth() then BAND.LINE_Y[if isNamed then 2 else 1] else BAND.ROW_Y)
		end,
		Size = function()
			return UDim2.new(1, -16, 0, if hasBoth() then BAND.LINE_HEIGHT else BAND.ROW_HEIGHT)
		end,
	})
end

-- The prize band across the foot of a card BAND.INSET in from its edge: square where it meets the card's face, round
-- only at the card's own bottom corners (a rounded frame with a square top half over it). Its foot is the card's.
function PrizeParts.Band(spec: TBandSpec): Frame
	local zIndex = spec.ZIndex or 4
	local function top(): Color3
		return BAND.ROW_FACE:Lerp(BAND.ROW_ACCENT, 0.32):Lerp(spec.Accent(), 0.18)
	end
	local function bottom(): Color3
		return BAND.ROW_FACE:Lerp(spec.Accent(), 0.12)
	end
	local function face(from: number, to: number): UIGradient
		return create("UIGradient")({
			Rotation = 90,
			Color = function()
				return ColorSequence.new(top():Lerp(bottom(), from), top():Lerp(bottom(), to))
			end,
		})
	end
	local wash = spec.Wash or function(): number
		return 0
	end

	return create("Frame")({
		Name = "Prizes",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, BAND.INSET, 1, -BAND.INSET),
		Size = UDim2.new(1, -2 * BAND.INSET, 0, BAND.HEIGHT),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = zIndex,
		create("UICorner")({ CornerRadius = UDim.new(0, BAND.CORNER) }),
		face(0, 1),
		create("Frame")({
			Name = "SquareTop",
			Size = UDim2.fromScale(1, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = zIndex,
			face(0, 0.5),
		}),
		litEdge(spec.Accent, zIndex + 1),
		create("Frame")({
			Name = "Pane",
			Position = UDim2.fromOffset(0, 2),
			Size = UDim2.fromScale(1, 0.42),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = 0.9,
			BorderSizePixel = 0,
			ZIndex = zIndex + 1,
			create("UIGradient")({ Rotation = 90, Transparency = NumberSequence.new(0.2, 1) }),
		}),
		create("Frame")({
			Name = "Wash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.Green,
			BorderSizePixel = 0,
			ZIndex = zIndex + 1,
			Visible = function()
				return wash() > 0
			end,
			BackgroundTransparency = function()
				return 1 - 0.45 * wash()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, BAND.CORNER) }),
		}),
		Lettered.Words({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, BAND.TITLE_Y),
			Size = BAND.TITLE_TEXT,
			Color = Palette.Lavender,
			Text = "PRIZES",
			ZIndex = zIndex + 2,
		}),
		Components.Hairline(1, Palette.Lavender, 0.7, {
			Name = "Rule",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, BAND.RULE_Y),
			Size = UDim2.new(BAND.RULE_WIDTH, 0, 0, 1),
			ZIndex = zIndex + 2,
		}),
		bandRow(spec, false, zIndex + 2),
		bandRow(spec, true, zIndex + 2),
	})
end

return PrizeParts
