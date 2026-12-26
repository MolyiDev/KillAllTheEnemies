--!nonstrict
-- What a picture's big moment is drawn with: the burst something landing throws, and the still rays behind a card's
-- picture. Each piece derives how far it is once, so one at rest writes nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local CENTRE = Vector2.new(0.5, 0.5)
-- A soft round light (white, tinted).
local SOFT = "rbxassetid://131076345923453"

local burstPieces = {}

-- What something landing throws: a soft light, a ring in a card's shape (unless `HasRing` is false), `Chips` square chips
-- against drag then falling (Reveal's throw), all of it once at `At` on the clock `Since`.
function burstPieces.Burst(spec: {
	Since: () -> number,
	At: number,
	Center: Vector2,
	Size: number,
	Color: Color3,
	Chips: number,
	HasRing: boolean?,
	Glow: number,
	ZIndex: number,
	Seed: number?,
}): { Instance }
	local random = Random.new(spec.Seed or 11)
	local center = UDim2.fromOffset(spec.Center.X, spec.Center.Y)
	local glow = derive(function(): number
		return spec.Glow * BurstCard.Struck(spec.Since(), spec.At, 0.7)
	end)
	local pieces: { Instance } = {
		create("ImageLabel")({
			Name = "Glow",
			AnchorPoint = CENTRE,
			Position = center,
			Size = UDim2.fromOffset(spec.Size * 3, spec.Size * 3),
			BackgroundTransparency = 1,
			Image = SOFT,
			ImageColor3 = spec.Color,
			ImageTransparency = function()
				return 1 - glow()
			end,
			ZIndex = spec.ZIndex,
		}),
	}
	if spec.HasRing ~= false then
		local grown = derive(function(): number
			return Progress(spec.Since(), spec.At, 0.6)
		end)
		table.insert(
			pieces,
			create("Frame")({
				Name = "Ring",
				AnchorPoint = CENTRE,
				Position = center,
				Size = function()
					local side = math.round(spec.Size * (0.6 + 1.05 * Motion.Decelerate(grown())))
					return UDim2.fromOffset(side, side)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					local t = grown()
					return t > 0 and t < 1
				end,
				ZIndex = spec.ZIndex,
				create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				create("UIStroke")({
					Color = spec.Color:Lerp(Palette.White, 0.4),
					Thickness = 6,
					Transparency = grown,
				}),
			})
		)
	end
	for index = 1, spec.Chips do
		local angle = index * 2.39996 + random:NextNumber(-0.2, 0.2)
		local reach = random:NextNumber(0.5, 0.98)
		local side = random:NextInteger(3, 7) * 0.007 * spec.Size
		local late = random:NextNumber(0, 0.1)
		local pick = random:NextNumber()
		local flown = derive(function(): number
			return Progress(spec.Since(), spec.At + late, 0.95)
		end)
		table.insert(
			pieces,
			create("Frame")({
				Name = "Chip",
				AnchorPoint = CENTRE,
				Position = function()
					local t = flown()
					local out = spec.Size * (1 - math.exp(-5 * t))
					return UDim2.fromOffset(
						math.round(spec.Center.X + math.cos(angle) * reach * out),
						math.round(spec.Center.Y + math.sin(angle) * reach * 0.82 * out + 0.44 * spec.Size * t * t)
					)
				end,
				Size = function()
					local px = math.round(side * (1 - flown() ^ 3))
					return UDim2.fromOffset(px, px)
				end,
				BackgroundColor3 = if pick < 0.5 then spec.Color elseif pick < 0.8 then Palette.White else Palette.Gold,
				BorderSizePixel = 0,
				Visible = function()
					local t = flown()
					return t > 0 and t < 1
				end,
				ZIndex = spec.ZIndex + 1,
			})
		)
	end
	return pieces
end

-- The still sunburst and soft light behind a card's picture (the daily cards').
function burstPieces.Rays(center: Vector2, size: number, accent: Color3, zIndex: number): { Instance }
	local pieces = {}
	for name, look in { Rays = { size, 0.34 }, Glow = { size * 0.55, 0.5 } } do
		local at = Icons.ShowcaseCells[name]
		table.insert(
			pieces,
			create("ImageLabel")({
				Name = name,
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(center.X, center.Y),
				Size = UDim2.fromOffset(look[1], look[1]),
				BackgroundTransparency = 1,
				Image = Icons.SHOWCASE,
				ImageRectOffset = at.Offset,
				ImageRectSize = at.Size,
				ImageColor3 = accent,
				ImageTransparency = 1 - look[2],
				ZIndex = zIndex,
			})
		)
	end
	return pieces
end

return burstPieces
