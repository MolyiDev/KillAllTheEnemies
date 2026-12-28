--!nonstrict
-- A wide card's icon, at its left end before its words (the index's pages, ALL CLASSES, a class's passive, LEVEL
-- REWARDS, the lobby's notice): the picture stands straight on the card, big, with a soft light in the card's colour
-- behind it. Never a tile of its own: a flat dark square on a gloss card read as a hole, boxed the picture in twice
-- and kept it small (the user, 2026-12-27). Its size and place are shares of the card's height, one pair for every
-- screen.
--
-- The card places `CardIcon.Light` and draws its own picture over it (Lettered.Picture, Components.Picture), its longer
-- side `CardIcon.Longest(height)`, anchored at its middle on `CardIcon.Place(height)`. `height` is the card's at rest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local Palette = Theme.Palette

local Look = table.freeze({
	-- The picture's longer side and its middle from the card's left, as shares of the card's height: it stands as far
	-- off the card's end as off its top, with room for its ink and for the hand's swell.
	LONGEST = 0.77,
	X = 0.53,
	-- The light's width as a share of the height, how far to white it is and how much of it shows.
	LIGHT = 1.9,
	PALE = 0.15,
	ALPHA = 0.75,
	-- The card's rim and edge, which the light stays inside.
	INSET = 4,
})

local CardIcon = {}

export type TLight = {
	-- The card's colour, and its height at rest.
	Accent: Color3 | () -> Color3,
	Height: number,
	-- How much of the light shows, 0 to 1 (a reward out of reach): 1 unless given.
	Share: (() -> number)?,
}

function CardIcon.Longest(height: number): number
	return math.round(height * Look.LONGEST)
end

function CardIcon.Place(height: number): UDim2
	return UDim2.new(0, math.round(height * Look.X), 0.5, 0)
end

-- Where the picture ends, from the card's left: a card's words may start a gap after it.
function CardIcon.Right(height: number): number
	return math.round(height * Look.X) + math.ceil(CardIcon.Longest(height) / 2)
end

-- The light behind the picture, a child of the card: over its face, under its wash and sheen (3).
function CardIcon.Light(spec: TLight): Frame
	local accent = spec.Accent
	local share = spec.Share
	local cell = Icons.ShowcaseCells.Glow
	local size = math.round(spec.Height * Look.LIGHT)

	return create("Frame")({
		Name = "IconLight",
		Position = UDim2.fromOffset(Look.INSET, Look.INSET),
		Size = UDim2.new(1, -2 * Look.INSET, 1, -2 * Look.INSET),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 2,
		create("ImageLabel")({
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = CardIcon.Place(spec.Height) - UDim2.fromOffset(Look.INSET, 0),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = cell.Offset,
			ImageRectSize = cell.Size,
			ImageColor3 = if type(accent) == "function"
				then function(): Color3
					return accent():Lerp(Palette.White, Look.PALE)
				end
				else accent:Lerp(Palette.White, Look.PALE),
			ImageTransparency = if share
				then function(): number
					return 1 - Look.ALPHA * share()
				end
				else 1 - Look.ALPHA,
		}),
	})
end

return table.freeze(CardIcon)
