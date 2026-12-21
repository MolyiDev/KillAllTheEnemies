--!nonstrict
-- A piece of equipment that may be won, as a small card (the mission map's prizes, the EXTRACTED panel's roll): its
-- picture over a band in its rarity's colour with the chance of it, and once it is owned a green band with the tick.
-- Drawing only: what moves is the owner's sources.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Lettered = require(script.Parent.Lettered)
local Theme = require(script.Parent.Theme)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette

-- In px, whatever the card's size: the band, its chance's letters and its tick, and the room a picture keeps inside the
-- card's face (its edge, and air).
local Look = table.freeze({
	BAND = 26,
	TEXT = 20,
	TICK = 20,
	ROOM = Vector2.new(7, 6),
	-- A piece still to win, darkened (`Dim`), and how white the light (`Lit`) washes it at most.
	DIM = Color3.fromRGB(74, 66, 104),
	WASH = 0.85,
})

-- Where each piece's drawing stands in its picture (left, top, right, bottom, as shares of it, measured off
-- Assets/ui/rendered/look_<piece>.png): it is fitted in the face by what is drawn, never by its box, or a tall one stood
-- on the band. One with no line is fitted by its whole box.
local DRAWN: { [string]: { number } } = table.freeze({
	BravoHelmet = { 0.146, 0.231, 0.808, 0.772 },
	BravoVest = { 0.1, 0.185, 0.892, 0.853 },
	BravoBoots = { 0.17, 0.203, 0.878, 0.846 },
	BravoPack = { 0.2, 0.092, 0.796, 0.89 },
})
local WHOLE = table.freeze({ 0, 0, 1, 1 })

export type TSpec = {
	Piece: TData.TEquipment,
	Size: Vector2,
	IsOwned: () -> boolean,
	-- 0 to 1: how far the picture is darkened (nil never), and a white wash over the face and the picture (nil none).
	Dim: (() -> number)?,
	Lit: (() -> number)?,
	-- The picture's own growth on the card (1 at rest): a little, it stays inside the face.
	PictureScale: (() -> number)?,
	-- The picture is somewhere else for now (the roll's flight): the card is drawn without it.
	IsEmpty: (() -> boolean)?,
	Brackets: boolean?,
	BracketsClosed: (() -> boolean)?,
	-- A Components.Sheen's travel.
	Sheen: (() -> number)?,
}

local PieceCard = {}

-- The white twin of a piece's picture (rendered/build.py's WHITE_ARMOR and WHITE_PIECES), nil for a piece with none.
function PieceCard.WhiteOf(piece: TData.TEquipment): string?
	return (EIcons :: { [string]: string })[`{piece.Icon}White`]
end

-- Where `piece`'s picture stands on a card of `size`: its box's middle from the card's corner, and the box's side.
function PieceCard.PlaceOf(piece: TData.TEquipment, size: Vector2): (Vector2, number)
	local drawn = DRAWN[piece.ModelName] or WHOLE
	local left, top, right, bottom = drawn[1], drawn[2], drawn[3], drawn[4]
	local face = Vector2.new(size.X, size.Y - Look.BAND)
	local room = face - 2 * Look.ROOM
	local side = math.floor(math.min(room.X / (right - left), room.Y / (bottom - top)))
	-- The drawing's middle on the face's.
	local off = Vector2.new((left + right) / 2 - 0.5, (top + bottom) / 2 - 0.5) * side
	return face / 2 - off, side
end

function PieceCard.Build(spec: TSpec, props: { [any]: any }): Frame
	local piece = spec.Piece
	local rarity = Theme.Rarities[piece.Rarity]
	local size = spec.Size
	local white = PieceCard.WhiteOf(piece)
	local accent = function(): Color3
		return if spec.IsOwned() then Palette.Green else rarity.Accent
	end
	local lit = spec.Lit or function(): number
		return 0
	end
	local dim = spec.Dim or function(): number
		return 0
	end
	local isDrawn = function(): boolean
		return not (spec.IsEmpty and spec.IsEmpty())
	end
	local middle, box = PieceCard.PlaceOf(piece, size)
	local place = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}

	return Components.Card({
		Accent = accent,
		Tint = 0.35,
		Band = Look.BAND,
		Brackets = spec.Brackets == true,
		BracketsClosed = spec.BracketsClosed,
		BracketLength = 12,
		GlowTransparency = function()
			return 0.75 - 0.5 * math.clamp(lit(), 0, 1)
		end,
	}, {
		Name = piece.ModelName,
		Size = UDim2.fromOffset(size.X, size.Y),
		create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(math.round(middle.X), math.round(middle.Y)),
			Size = UDim2.fromOffset(box, box),
			BackgroundTransparency = 1,
			Visible = isDrawn,
			ZIndex = 4,
			create("UIScale")({
				Scale = spec.PictureScale or 1,
			}),
			Components.Picture(piece.Icon, {
				place,
				ImageColor3 = function()
					return Palette.White:Lerp(Look.DIM, dim())
				end,
			}),
			if white and spec.Lit
				then Components.Picture(white, {
					Name = "Lit",
					place,
					ZIndex = 2,
					ImageTransparency = function()
						return 1 - Look.WASH * math.clamp(lit(), 0, 1)
					end,
				})
				else nil,
		}),
		Lettered.Words({
			Name = "Chance",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -Look.BAND / 2 - 1),
			Text = `{math.round((piece.MissionChance or 0) * 100)}%`,
			IsVerbatim = true,
			Size = Look.TEXT,
			Color = rarity.Accent,
			Visible = function()
				return not spec.IsOwned()
			end,
			ZIndex = 5,
		}),
		Lettered.Picture({
			Name = "Tick",
			Picture = EIcons.Check,
			Longest = Look.TICK,
			LetterSize = Look.TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Green,
			IsLetter = true,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -Look.BAND / 2 - 1),
			Visible = spec.IsOwned,
			ZIndex = 5,
		}),
		if spec.Sheen then Components.Sheen(spec.Sheen, 6, size.X / size.Y) else nil,
		props,
	})
end

return PieceCard
