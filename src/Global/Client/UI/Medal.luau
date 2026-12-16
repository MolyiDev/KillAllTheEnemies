--!nonstrict
-- An achievement's medal, one look wherever it is drawn (the wall, its card, its moment, the match's notice), and the
-- shape of its Roblox badge (Assets/ui/achievements/badges): a round rim in the rarity's metal, a dark groove, and the
-- picture over rays on a face of the rarity's colour.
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

-- Shares of the medal's width, so it is drawn alike at any size.
local Look = table.freeze({
	-- The rim's width, the groove's inside it.
	RIM = 0.075,
	GROOVE = 0.022,
	PICTURE = 0.74,
	SECRET_TEXT = 0.5,
	-- The rim's metal, light to deep down it, off the rarity's colour.
	RIM_LIGHT = 0.62,
	RIM_DEEP = 0.52,
	FACE_HIGH = 0.1,
	FACE_LOW = 0.58,
	RAYS = 0.72,
	-- A blank's own metal and face, and how dark its picture is.
	BLANK_RIM = Color3.fromRGB(88, 76, 128),
	BLANK_FACE = Color3.fromRGB(26, 20, 48),
	BLANK_PICTURE = Color3.fromRGB(74, 66, 110),
	GROOVE_INK = Color3.fromRGB(12, 8, 26),
	-- The line the colour has risen to.
	LEVEL = 2,
	HALO = 34,
})

export type TSpec = {
	-- Its width in px at 1080.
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

local Medal = {}

local ROUND = UDim.new(1, 0)

local function disc(inset: number, props: { [any]: any }): Frame
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1 - 2 * inset, 1 - 2 * inset),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = ROUND }),
		props,
	})
end

local function ramp(keys: () -> ColorSequence): UIGradient
	return create("UIGradient")({ Rotation = 90, Color = keys })
end

local function dark(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

-- One side of it, whole: earned (its colours, rays and all) or a blank.
local function side(spec: TSpec, isEarned: boolean, zIndex: number): { Instance }
	local function metal(): Color3
		return if isEarned then spec.Accent() else Look.BLANK_RIM
	end
	local isSecret = derive(function(): boolean
		return not isEarned and spec.IsSecret ~= nil and spec.IsSecret()
	end)

	return {
		disc(0, {
			Name = "Rim",
			ZIndex = zIndex,
			ramp(function(): ColorSequence
				local color = metal()
				return ColorSequence.new({
					ColorSequenceKeypoint.new(0, color:Lerp(Palette.White, Look.RIM_LIGHT)),
					ColorSequenceKeypoint.new(0.42, color),
					ColorSequenceKeypoint.new(1, dark(color, Look.RIM_DEEP)),
				})
			end),
		}),
		disc(Look.RIM, { Name = "Groove", BackgroundColor3 = Look.GROOVE_INK, ZIndex = zIndex + 1 }),
		disc(Look.RIM + Look.GROOVE, {
			Name = "Face",
			ZIndex = zIndex + 2,
			ramp(function(): ColorSequence
				if not isEarned then
					return ColorSequence.new(Look.BLANK_FACE:Lerp(Look.BLANK_RIM, 0.3), Look.BLANK_FACE)
				end
				local color = spec.Accent()
				return ColorSequence.new(dark(color, Look.FACE_HIGH + 0.18), dark(color, Look.FACE_LOW + 0.12))
			end),
		}),
		if isEarned
			then create("ImageLabel")({
				Name = "Rays",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1 - 2 * (Look.RIM + Look.GROOVE), 1 - 2 * (Look.RIM + Look.GROOVE)),
				BackgroundTransparency = 1,
				Image = Icons.SHOWCASE,
				ImageRectOffset = Icons.ShowcaseCells.Rays.Offset,
				ImageRectSize = Icons.ShowcaseCells.Rays.Size,
				ImageColor3 = function()
					return spec.Accent():Lerp(Palette.White, 0.45)
				end,
				ImageTransparency = 1 - Look.RAYS,
				ZIndex = zIndex + 3,
			})
			else nil,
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
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = math.round(spec.Size * Look.SECRET_TEXT),
				TextColor3 = Look.BLANK_RIM:Lerp(Palette.Lavender, 0.45),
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

	-- The light along the top of what has its colour, as wide as the medal is there.
	local level = Components.Hairline(Look.LEVEL, Palette.White, 0.15, {
		Name = "Level",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.new(0.5, 0, 1, -math.round(size * fill()))
		end,
		Size = function()
			local from = fill() * 2 - 1
			local half = math.sqrt(math.max(1 - from * from, 0)) * size / 2 * (1 - 2 * Look.RIM)
			return UDim2.fromOffset(math.round(2 * half), Look.LEVEL)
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
		disc(0.02, {
			Name = "Halo",
			BackgroundColor3 = Look.GROOVE_INK,
			ZIndex = zIndex,
			Visible = function()
				return halo() > 0.01
			end,
			create("UIShadow")({
				BlurRadius = UDim.new(0, Look.HALO),
				Color = spec.Accent,
				Spread = UDim2.new(),
				Transparency = function()
					return 1 - halo()
				end,
				ZIndex = -1,
			}),
		}),
		create("Frame")({
			Name = "Blank",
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
		disc(0, {
			Name = "Flash",
			ZIndex = zIndex + 7,
			Visible = function()
				return flash() > 0.01
			end,
			BackgroundTransparency = function()
				return 1 - flash()
			end,
		}),
		props,
	})
end

return Medal
