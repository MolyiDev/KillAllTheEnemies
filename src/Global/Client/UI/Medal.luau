--!nonstrict
-- An achievement's medal, one look wherever it is drawn (the wall, its card, its moment, the match's notice), and the
-- shape of its Roblox badge: a hexagon of flat facets in the rarity's colour, as the icons and the mission crests are
-- cut (Assets/ui/achievements/badges/plate.py draws both), with the picture in its dish.
--
-- It fills with its colour from the foot up as its goal is got: under the line it is as it will be once earned, over it
-- a dark blank with the picture dimmed on it. A secret one shows no picture until it is earned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

-- Shares of the medal's height, so it is drawn alike at any size.
local Look = table.freeze({
	PICTURE = 0.66,
	SECRET_TEXT = 0.5,
	-- What of its width the rim leaves for the line the colour has risen to.
	INSIDE = 0.8,
	-- A blank's own metal, and how dark its picture is.
	BLANK = Color3.fromRGB(88, 76, 128),
	BLANK_PICTURE = Color3.fromRGB(74, 66, 110),
	LEVEL = 2,
	-- The seal's mark, and the dark line that parts it from what it lies on.
	SEAL_MARK = 0.56,
	SEAL_EDGE = 1.16,
	-- A crest's dark line, and its picture: bigger in its dish than a medal's, to read beside a word.
	CREST_EDGE = 1.1,
	CREST_PICTURE = 0.74,
})
-- Half the hexagon's width against its height, one corner up.
local HALF_WIDTH = math.sqrt(3) / 4

export type TSpec = {
	-- Its height in px at 1080.
	Size: number,
	-- The rarity's colour.
	Accent: () -> Color3,
	-- An EIcons name.
	Picture: () -> string,
	-- 0 (a blank) to 1 (earned): how far its colour has risen.
	Fill: () -> number,
	IsSecret: (() -> boolean)?,
	-- 0 to 1: lit white, and the light round it.
	Flash: (() -> number)?,
	Halo: (() -> number)?,
	ZIndex: number?,
}

export type TRing = {
	-- Its height in px at 1080, corner to corner.
	Side: () -> number,
	Line: number,
	Color: () -> Color3,
	Transparency: () -> number,
}

export type TCrest = {
	Size: number,
	Accent: Color3,
	Picture: string,
	-- 0 to 1: how far it has faded, and the light round it.
	Transparency: () -> number,
	Halo: () -> number,
}

local Medal = {}

-- One of the atlas's pictures, as big as the medal.
local function cell(offset: Vector2, props: { [any]: any }): ImageLabel
	return create("ImageLabel")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Icons.MEDAL,
		ImageRectOffset = offset,
		ImageRectSize = Icons.MEDAL_CELL_SIZE,
		props,
	})
end

-- One side of it, whole: earned (its colour) or a blank.
local function side(spec: TSpec, isEarned: boolean, zIndex: number): { Instance }
	local isSecret = derive(function(): boolean
		return not isEarned and spec.IsSecret ~= nil and spec.IsSecret()
	end)

	return {
		cell(Icons.MedalCells.Shade, {
			Name = "Plate",
			ImageColor3 = if isEarned then spec.Accent else Look.BLANK,
			ZIndex = zIndex,
		}),
		cell(Icons.MedalCells.Light, { Name = "Light", ZIndex = zIndex + 1 }),
		Components.Picture(spec.Picture, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Look.PICTURE, Look.PICTURE),
			ImageColor3 = if isEarned then Palette.White else Look.BLANK_PICTURE,
			Visible = function()
				return not isSecret()
			end,
			ZIndex = zIndex + 4,
		}),
		if not isEarned and spec.IsSecret
			then create("TextLabel")({
				Name = "Secret",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = math.round(spec.Size * Look.SECRET_TEXT),
				TextColor3 = Look.BLANK:Lerp(Palette.Lavender, 0.45),
				Text = "?",
				Visible = isSecret,
				ZIndex = zIndex + 4,
			})
			else nil,
	}
end

-- The medal, placed by `props` (by its middle).
function Medal.Build(spec: TSpec, props: { [any]: any }): Frame
	local size = spec.Size
	local zIndex = spec.ZIndex or 4
	local fill = derive(function(): number
		return math.clamp(spec.Fill(), 0, 1)
	end)
	local hasBlank = derive(function(): boolean
		return fill() < 1
	end)
	local hasColor = derive(function(): boolean
		return fill() > 0
	end)
	local halo = spec.Halo or function(): number
		return 0
	end
	local flash = spec.Flash or function(): number
		return 0
	end

	-- The light along the top of what has its colour, as wide as the hexagon is there: its slopes take a quarter of its
	-- height at each end.
	local level = Components.Hairline(Look.LEVEL, Palette.White, 0.15, {
		Name = "Level",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.new(0.5, 0, 1, -math.round(size * fill()))
		end,
		Size = function()
			local slope = math.min(math.min(fill(), 1 - fill()) * 4, 1)
			return UDim2.fromOffset(math.round(2 * HALF_WIDTH * size * Look.INSIDE * slope), Look.LEVEL)
		end,
		Visible = function()
			return hasBlank() and hasColor()
		end,
		ZIndex = zIndex + 6,
	})
	create("UIGradient")({
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.1),
			NumberSequenceKeypoint.new(0.7, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = level:FindFirstChildWhichIsA("Frame"),
	})

	return create("Frame")({
		Name = "Medal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		cell(Icons.MedalCells.Glow, {
			Name = "Halo",
			Size = UDim2.fromScale(1 / Icons.MEDAL_GLOW_SHARE, 1 / Icons.MEDAL_GLOW_SHARE),
			ImageColor3 = spec.Accent,
			ImageTransparency = function()
				return 1 - halo()
			end,
			Visible = function()
				return halo() > 0.01
			end,
			ZIndex = zIndex,
		}),
		create("Frame")({
			Name = "Blank",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = hasBlank,
			ZIndex = zIndex,
			side(spec, false, zIndex),
		}),
		-- What has its colour, from the foot up: the earned medal whole, seen through a window as tall as it has risen.
		create("Frame")({
			Name = "Earned",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = function()
				return UDim2.new(1, 0, 0, math.round(size * fill()))
			end,
			BackgroundTransparency = 1,
			ClipsDescendants = hasBlank,
			Visible = hasColor,
			ZIndex = zIndex + 5,
			create("Frame")({
				Name = "Whole",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromOffset(size, size),
				BackgroundTransparency = 1,
				side(spec, true, 1),
			}),
		}),
		level,
		cell(Icons.MedalCells.Shape, {
			Name = "Flash",
			ImageTransparency = function()
				return 1 - flash()
			end,
			Visible = function()
				return flash() > 0.01
			end,
			ZIndex = zIndex + 7,
		}),
		props,
	})
end

-- The mark of one earned, `size` px high: the medal's own hexagon, small and green, with the tick on it. Placed by `props`
-- (by its middle).
function Medal.Seal(size: number, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Seal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		cell(Icons.MedalCells.Shape, {
			Name = "Edge",
			Size = UDim2.fromScale(Look.SEAL_EDGE, Look.SEAL_EDGE),
			ImageColor3 = Palette.Ink,
			ZIndex = 1,
		}),
		cell(Icons.MedalCells.Shade, { Name = "Plate", ImageColor3 = Palette.Green, ZIndex = 2 }),
		cell(Icons.MedalCells.Light, { Name = "Light", ZIndex = 3 }),
		Components.Picture(EIcons.Check, {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(math.round(size * Look.SEAL_MARK)),
			ZIndex = 4,
		}),
		props,
	})
end

-- The medal whole and small, worn before the title it gave (TitleText). Placed by `props` (by its middle).
function Medal.Crest(spec: TCrest, props: { [any]: any }): Frame
	local transparency = spec.Transparency

	return create("Frame")({
		Name = "Crest",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(spec.Size, spec.Size),
		BackgroundTransparency = 1,
		cell(Icons.MedalCells.Glow, {
			Name = "Halo",
			Size = UDim2.fromScale(1 / Icons.MEDAL_GLOW_SHARE, 1 / Icons.MEDAL_GLOW_SHARE),
			ImageColor3 = spec.Accent,
			ImageTransparency = function()
				return 1 - spec.Halo() * (1 - transparency())
			end,
			ZIndex = 1,
		}),
		cell(Icons.MedalCells.Shape, {
			Name = "Edge",
			Size = UDim2.fromScale(Look.CREST_EDGE, Look.CREST_EDGE),
			ImageColor3 = Palette.Ink,
			ImageTransparency = transparency,
			ZIndex = 2,
		}),
		cell(Icons.MedalCells.Shade, {
			Name = "Plate",
			ImageColor3 = spec.Accent,
			ImageTransparency = transparency,
			ZIndex = 3,
		}),
		cell(Icons.MedalCells.Light, { Name = "Light", ImageTransparency = transparency, ZIndex = 4 }),
		Components.Picture(spec.Picture, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(Look.CREST_PICTURE, Look.CREST_PICTURE),
			ImageTransparency = transparency,
			ZIndex = 5,
		}),
		props,
	})
end

-- A ring in the medal's own shape, its line one weight however big it is thrown, placed by `props` (by its middle).
function Medal.Ring(spec: TRing, props: { [any]: any }): Frame
	local edges = table.create(6)
	for index = 1, 6 do
		local turn = 60 * index - 30
		local out = Vector2.new(math.sin(math.rad(turn)), -math.cos(math.rad(turn))) * HALF_WIDTH
		edges[index] = create("Frame")({
			Name = `Edge{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local at = out * spec.Side()
				return UDim2.new(0.5, at.X, 0.5, at.Y)
			end,
			-- Long enough for its corners to close.
			Size = function()
				return UDim2.fromOffset(spec.Side() / 2 + spec.Line * 0.577, spec.Line)
			end,
			Rotation = turn,
			BackgroundColor3 = spec.Color,
			BorderSizePixel = 0,
		})
	end

	-- Faded as one picture: its edges lie over each other at the corners.
	return create("CanvasGroup")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = function()
			local room = math.ceil(spec.Side()) + 2 * spec.Line
			return UDim2.fromOffset(room, room)
		end,
		BackgroundTransparency = 1,
		GroupTransparency = spec.Transparency,
		Visible = function()
			return spec.Transparency() < 1
		end,
		edges,
		props,
	})
end

return Medal
