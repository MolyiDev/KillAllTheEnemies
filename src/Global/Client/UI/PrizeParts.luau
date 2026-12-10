--!nonstrict
-- Prizes on screen, one look wherever a list of them (PrizesCore) is shown: a kind's picture, colour and word in one
-- table, a row of them centred (each a picture and its words, "60", "15 XP", "1 SPIN"), and the band a mission card
-- wears across its foot (the settings rows' glass, PRIZES over the row). A prize can be dim (not won yet) and lit, and
-- flashes as it is paid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font

type TPrize = PrizesCore.TPrize

-- What each kind is drawn as: its picture, its words' colour, and the word after a count (nil: the number alone, or
-- the thing's own name for a kind with no count).
export type TKindLook = { Picture: string, Color: Color3, Word: string?, Plural: string? }

local KINDS: { [PrizesCore.TKind]: TKindLook } = table.freeze({
	Gems = { Picture = EIcons.Gem, Color = Palette.Gold },
	Xp = { Picture = EIcons.Rank, Color = Palette.White, Word = "XP", Plural = "XP" },
	Spins = { Picture = EIcons.PrizeWheel, Color = Palette.Pink, Word = "SPIN", Plural = "SPINS" },
	Brews = { Picture = EIcons.Flask, Color = Palette.Green, Word = "BREW", Plural = "BREWS" },
	OutfitSlots = { Picture = EIcons.Hanger, Color = Palette.Steel, Word = "OUTFIT SLOT", Plural = "OUTFIT SLOTS" },
	Gun = { Picture = EIcons.Rifle, Color = Palette.White },
	Class = { Picture = EIcons.ClassHuman, Color = Palette.White },
	Equipment = { Picture = EIcons.Helmet, Color = Palette.White },
	Cosmetic = { Picture = EIcons.Crown, Color = Palette.White },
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
	-- A row of three is drawn smaller, so it fits a 300 px card.
	SIZE_TWO = 28,
	SIZE_THREE = 24,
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

-- The words after a prize's picture: "60", "15 XP", "2 SPINS", a gun's or a piece's name.
function PrizeParts.WordsOf(prize: TPrize): string
	local look = KINDS[prize.Kind]
	if PrizesCore.IsCounted(prize.Kind) then
		local amount = prize.Amount or 0
		local word = if amount == 1 then look.Word else look.Plural
		return if word then `{Components.Commas(amount)} {word}` else Components.Commas(amount)
	end
	if prize.Kind == "Class" then
		local class = DataCore.Classes.ById[prize.ClassId or 0]
		return if class then string.upper(class.Name) else ""
	end

	return string.upper(prize.Name or "")
end

export type TRowSpec = {
	Prizes: () -> { TPrize },
	-- A prize's picture size in px; its words a little smaller.
	Size: number | () -> number,
	-- 0 (dim, not won) to 1 (lit), and its payout flash 0 to 1, by the prize's place in the list.
	Lit: ((order: number) -> number)?,
	Flash: ((order: number) -> number)?,
	-- Told the picture each prize is drawn with, so a payout can fly out of it.
	Mark: ((order: number, picture: GuiObject) -> ())?,
	ZIndex: number?,
}

-- The prizes in one row, centred in the frame `props` places.
function PrizeParts.Row(spec: TRowSpec, props: { [any]: any }): Frame
	local zIndex = spec.ZIndex or 6
	local function size(): number
		local value = spec.Size
		return if type(value) == "function" then value() else value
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

		return create("Frame")({
			Name = `Prize{order}`,
			LayoutOrder = order,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = function()
				return UDim2.fromOffset(0, size())
			end,
			ZIndex = zIndex,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = function()
					return UDim.new(0, math.round(size() * 0.15))
				end,
			}),
			create("UIScale")({
				Scale = function()
					return 1 + PrizeParts.FLASH_GROW * flash(order)
				end,
			}),
			Components.Picture(function(): string
				return look().Picture
			end, {
				Name = "Picture",
				LayoutOrder = 1,
				Size = function()
					return UDim2.fromOffset(size(), size())
				end,
				ZIndex = zIndex,
				ImageTransparency = function()
					return 0.35 * (1 - lit(order))
				end,
				vide.action(function(instance: Instance)
					if spec.Mark then spec.Mark(order, instance :: GuiObject) end
				end),
			}),
			create("TextLabel")({
				Name = "Words",
				LayoutOrder = 2,
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = function()
					return UDim2.fromOffset(0, size())
				end,
				FontFace = Font.Display,
				TextSize = function()
					return math.max(LEAST_TEXT, math.round(size() * 0.82))
				end,
				ZIndex = zIndex,
				Text = function()
					return PrizeParts.WordsOf(prize())
				end,
				TextColor3 = function()
					local color = look().Color:Lerp(Palette.Grey, 0.3 * (1 - lit(order)))
					return color:Lerp(Palette.White, PrizeParts.FLASH_WHITE * flash(order))
				end,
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
			Padding = function()
				return UDim.new(0, math.round(size() * 0.6))
			end,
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

-- The band's lit top edge in the card's accent, bright in the middle and gone at the ends: a hairline (whole px under
-- any scale) with the fade on the line itself.
local function litEdge(accent: () -> Color3, zIndex: number): Frame
	local edge = Components.Hairline(
		2,
		function(): Color3
			return accent():Lerp(Palette.White, 0.25)
		end,
		0,
		{
			Name = "Edge",
			Size = UDim2.new(1, 0, 0, 2),
			ZIndex = zIndex,
		}
	)
	create("UIGradient")({
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.5, 0.05),
			NumberSequenceKeypoint.new(1, 0.85),
		}),
		Parent = edge:FindFirstChildWhichIsA("Frame"),
	})

	return edge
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
		create("TextLabel")({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, BAND.TITLE_Y),
			Size = UDim2.fromOffset(200, BAND.TITLE_TEXT),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextSize = BAND.TITLE_TEXT,
			TextColor3 = Palette.Lavender,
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
		PrizeParts.Row({
			Prizes = spec.Prizes,
			Size = function(): number
				return if #spec.Prizes() >= 3 then BAND.SIZE_THREE else BAND.SIZE_TWO
			end,
			Lit = spec.Lit,
			Flash = spec.Flash,
			Mark = spec.Mark,
			ZIndex = zIndex + 2,
		}, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, BAND.ROW_Y),
			Size = UDim2.new(1, -16, 0, BAND.ROW_HEIGHT),
		}),
	})
end

return PrizeParts
