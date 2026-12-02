-- Candidate looks for Components.Panel (every window and surface), benched by Panels.story.luau before one replaces
-- it. Each is `(spec, props) -> Frame` with Components.Panel's own spec (Stroke, Glow, GlowTransparency, Brackets,
-- BracketLength, BracketsClosed, TexturePhase, Wide, Tall), so the story can swap it in and every real screen draws
-- with it. Built only from what the gloss look is built from (Border bands, inner strokes, ramps, one UIShadow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local Palette = Theme.Palette

type TProps = { [any]: any }

local PanelLooks = {}

-- The sweep across every face, 0 to 1 (the story drives it for its Sheen moment).
PanelLooks.Travel = vide.source(0)
-- The designer's streak texture on every face (Icons.PANEL_TEXTURE), or a smooth face without it.
PanelLooks.HasStreaks = true

local rgb = Color3.fromRGB
local texturesMade = 0

local function read(value: any): any
	return if type(value) == "function" then value() else value
end

local function riseOf(brackets: any): (() -> number)?
	return if type(brackets) == "function" then brackets else nil
end

local function brackets(spec: TProps): Frame?
	if not spec.Brackets then return nil end
	return Components.Brackets(riseOf(spec.Brackets), nil, spec.BracketLength, spec.BracketsClosed)
end

local function streaks(spec: TProps, transparency: number): Frame?
	if not PanelLooks.HasStreaks then return nil end
	texturesMade += 1
	local half = Icons.PANEL_TEXTURE_SIZE // 2
	local at = spec.TexturePhase or Vector2.new((texturesMade * 389) % half, (texturesMade * 211) % half)
	local side = Icons.PANEL_TEXTURE_SIZE
	return create("Frame")({
		Name = "Streaks",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		create("ImageLabel")({
			Position = UDim2.fromOffset(-at.X, -at.Y),
			Size = if spec.Wide then UDim2.new(1, at.X, 1, at.Y) else UDim2.fromOffset(side, side),
			BackgroundTransparency = 1,
			Image = Icons.PANEL_TEXTURE,
			ScaleType = if spec.Wide then Enum.ScaleType.Tile else Enum.ScaleType.Stretch,
			TileSize = UDim2.fromOffset(side, side),
			ImageColor3 = Palette.Lavender,
			ImageTransparency = transparency,
		}),
	})
end

local function face(inset: number, corner: number, keys: any, children: { any }): Frame
	return create("Frame")({
		Name = "Face",
		Position = UDim2.fromOffset(inset, inset),
		Size = UDim2.new(1, -2 * inset, 1, -2 * inset),
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, math.max(corner - inset, 2)) }),
		Components.Gradient(keys),
		children,
	})
end

-- Light (or shade) hugging the face's top (or bottom) edge and its two corners, gone `reach` of the height down the
-- sides: Components.RimLight with its strength, thickness and reach free, as a window is far taller than a button.
local function rim(color: Color3, transparency: number, isTop: boolean, thickness: number, reach: number): UIStroke
	return create("UIStroke")({
		Name = if isTop then "Lip" else "Under",
		Color = color,
		Thickness = thickness,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		create("UIGradient")({
			Rotation = if isTop then 90 else -90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, transparency),
				NumberSequenceKeypoint.new(reach * 0.3, transparency),
				NumberSequenceKeypoint.new(reach, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

-- A thin line `inset` px inside the face, round its corners.
local function inset(
	at: number,
	color: Color3,
	transparency: number,
	thickness: number?,
	gradient: UIGradient?
): UIStroke
	return create("UIStroke")({
		Name = "Inset",
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		BorderOffset = UDim.new(0, -at),
		gradient,
	})
end

-- A pane of light across the top `reach` of the face, `top` its transparency at the very top.
local function glass(reach: number, top: number, corner: number, color: Color3?): Frame
	return create("Frame")({
		Name = "Glass",
		Size = UDim2.fromScale(1, reach),
		BackgroundColor3 = color or Palette.White,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		create("UIGradient")({
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, top),
				NumberSequenceKeypoint.new(0.35, top + (1 - top) * 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

-- A still reflection on the face's upper left, as on a pane of glass: a wide streak and a thin one leaning 25 degrees,
-- each faded out at both ends, kept to the face's upper half. Never the whole height: a flat fade laid over the face
-- low down (the settings list's veil) would cut through it.
local function reflection(strength: number): Frame
	local function streak(x: number, width: number, alpha: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.27),
			Size = UDim2.fromScale(width, 0.42),
			Rotation = 25,
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = 1 - strength * alpha,
			BorderSizePixel = 0,
			create("UIGradient")({
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.3, 0),
					NumberSequenceKeypoint.new(0.55, 0.15),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end

	return create("Frame")({
		Name = "Reflection",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		streak(0.19, 0.08, 1),
		streak(0.26, 0.018, 0.6),
	})
end

-- A soft light falling from the middle of the top edge (an image: no UIGradient fades two ways), `px` tall.
local TOP_LIGHT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/panels/TopLight.png"
local function topLight(color: Color3, transparency: number, reach: number, widthShare: number): ImageLabel
	return create("ImageLabel")({
		Name = "TopLight",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(widthShare, reach),
		BackgroundTransparency = 1,
		Image = TOP_LIGHT,
		ImageColor3 = color,
		ImageTransparency = transparency,
	})
end

local function sheen(corner: number): Frame
	local travel = PanelLooks.Travel
	return create("Frame")({
		Name = "Sheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		Visible = function()
			local t = travel()
			return t > 0 and t < 1
		end,
		BackgroundTransparency = function()
			return 1 - 0.22 * math.sin(math.pi * travel())
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		create("UIGradient")({
			Rotation = 25,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.36, 1),
				NumberSequenceKeypoint.new(0.47, 0.35),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.53, 0.35),
				NumberSequenceKeypoint.new(0.64, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = function()
				local t = travel()
				return Vector2.new(-1.2 + 2.4 * (1 - (1 - t) * (1 - t)), 0)
			end,
		}),
	})
end

local function vertical(keys: { { any } }): UIGradient
	local points = table.create(#keys)
	for index, key in keys do
		points[index] = ColorSequenceKeypoint.new(key[1], key[2])
	end
	return create("UIGradient")({ Rotation = 90, Color = ColorSequence.new(points) })
end

local function shadow(color: Color3, blur: number, drop: number, transparency: number): UIShadow
	return create("UIShadow")({
		Name = "Glow",
		BlurRadius = UDim.new(0, blur),
		Color = color,
		Offset = UDim2.fromOffset(0, drop),
		Spread = UDim2.new(),
		Transparency = transparency,
		ZIndex = -1,
	})
end

-- The lift a light gets down a window's sides: a share of its height, so less on the tall ones.
local function reachOf(spec: TProps): number
	return if spec.Tall then 0.035 else 0.12
end

-- The face every new look shares: ink lifted toward violet at its top, deeper at its bottom.
local INK_FACE = {
	{ 0, rgb(36, 27, 70) },
	{ 0.18, rgb(22, 16, 46) },
	{ 0.6, rgb(16, 11, 34) },
	{ 1, rgb(12, 8, 27) },
}

-- A: the cards' gloss made a window. A violet edge lit at its top round a dark rim, a pane of light across the top, a
-- strong white lip, a faint line inset round the face, a violet halo.
function PanelLooks.Glass(spec: TProps, props: TProps): Frame
	local corner = 8
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(INK_FACE),
		shadow(spec.Glow or Palette.Violet, 40, 6, spec.GlowTransparency or 0.6),
		face(3, corner, INK_FACE, {
			streaks(spec, 0.93),
			glass(if spec.Tall then 0.21 else 0.55, 0.78, corner - 3, rgb(190, 170, 255)),
			reflection(0.06),
			sheen(corner - 3),
			rim(Palette.White, 0.25, true, 2, reachOf(spec)),
			rim(Color3.new(), 0.35, false, 2, reachOf(spec)),
			inset(7, Palette.White, 0.86),
		}),
		Components.Border(corner, {
			{ Name = "Rim", Px = 1, Color = rgb(7, 4, 18) },
			{
				Name = "Edge",
				Px = 2,
				Color = Palette.White,
				Gradient = vertical({
					{ 0, rgb(206, 186, 255) },
					{ 0.12, rgb(150, 104, 255) },
					{ 0.6, rgb(92, 56, 196) },
					{ 1, rgb(52, 30, 120) },
				}),
			},
		}),
		brackets(spec),
		props,
	})
end

-- B: neon. A hot pink edge lit at its top, a pink haze inside the edge, the face warming toward pink at its bottom, a
-- strong pink glow round it all.
function PanelLooks.Neon(spec: TProps, props: TProps): Frame
	local corner = 8
	local accent: Color3 = read(spec.Stroke) or Palette.Pink
	local keys = {
		{ 0, rgb(38, 22, 62) },
		{ 0.2, rgb(22, 14, 44) },
		{ 0.75, rgb(20, 12, 38) },
		{ 1, rgb(40, 12, 46) },
	}
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(keys),
		shadow(spec.Glow or accent, 40, 4, spec.GlowTransparency or 0.4),
		face(3, corner, keys, {
			streaks(spec, 0.92),
			topLight(accent, 0.72, if spec.Tall then 0.24 else 0.7, 1),
			glass(if spec.Tall then 0.15 else 0.55, 0.9, corner - 3),
			sheen(corner - 3),
			inset(0, accent, 0.96, 22),
			inset(0, accent, 0.94, 14),
			inset(0, accent, 0.9, 8),
			inset(0, accent, 0.8, 4),
			inset(0, accent, 0.5, 2),
			rim(Palette.White, 0.45, true, 2, reachOf(spec)),
		}),
		Components.Border(corner, {
			{ Name = "Rim", Px = 1, Color = rgb(44, 4, 24) },
			{
				Name = "Edge",
				Px = 2,
				Color = Palette.White,
				Gradient = vertical({
					{ 0, accent:Lerp(Palette.White, 0.65) },
					{ 0.1, accent },
					{ 1, Color3.new(accent.R * 0.55, accent.G * 0.55, accent.B * 0.55) },
				}),
			},
		}),
		brackets(spec),
		props,
	})
end

-- C: a bezel. A thick violet frame lit from above, a pink seam where it meets the face, the face sunk into it (dark at
-- its top under the frame, a light line where its bottom catches the light).
function PanelLooks.Bezel(spec: TProps, props: TProps): Frame
	local corner = 12
	local seam: Color3 = read(spec.Stroke) or Palette.Pink
	local keys = {
		{ 0, rgb(6, 4, 15) },
		{ 0.03, rgb(18, 13, 38) },
		{ 0.25, rgb(21, 15, 44) },
		{ 1, rgb(13, 9, 29) },
	}
	local bezelKeys = {
		{ 0, rgb(150, 124, 230) },
		{ 0.05, rgb(96, 72, 178) },
		{ 0.5, rgb(64, 46, 128) },
		{ 1, rgb(34, 24, 74) },
	}
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(bezelKeys),
		shadow(spec.Glow or Color3.new(), 30, 8, spec.GlowTransparency or (if spec.Glow then 0.6 else 0.35)),
		rim(Palette.White, 0.15, true, 2, reachOf(spec)),
		face(10, corner, keys, {
			streaks(spec, 0.93),
			topLight(rgb(170, 140, 255), 0.82, if spec.Tall then 0.26 else 0.7, 1),
			sheen(3),
			inset(0, seam, 0.95, 12),
			inset(0, seam, 0.9, 6),
			inset(0, seam, 0.78, 2),
			rim(Palette.Lavender, 0.45, false, 1, reachOf(spec)),
		}),
		Components.Border(corner, {
			{ Name = "Rim", Px = 1, Color = rgb(6, 4, 14) },
			{ Name = "Bezel", Px = 8, Color = Palette.White, Gradient = vertical(bezelKeys) },
			{ Name = "Seam", Px = 1, Color = seam, Transparency = 0.15 },
		}),
		brackets(spec),
		props,
	})
end

-- D: a crown of light. The window's top edge is a pink tube lit hot in its middle, its light spilling down the face;
-- the rest of the edge a quiet violet.
function PanelLooks.Crown(spec: TProps, props: TProps): Frame
	local corner = 8
	local accent: Color3 = read(spec.Stroke) or Palette.Pink
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(INK_FACE),
		shadow(spec.Glow or accent, 36, -6, spec.GlowTransparency or 0.68),
		face(2, corner, INK_FACE, {
			streaks(spec, 0.93),
			glass(if spec.Tall then 0.26 else 0.55, 0.72, corner - 2, accent),
			topLight(accent, 0.5, if spec.Tall then 0.19 else 0.7, 0.8),
			sheen(corner - 2),
			rim(Color3.new(), 0.5, false, 2, reachOf(spec)),
			inset(7, Palette.White, 0.92),
		}),
		Components.Border(corner, {
			{
				Name = "Edge",
				Px = 2,
				Color = Palette.White,
				Gradient = vertical({ { 0, rgb(120, 100, 180) }, { 1, rgb(44, 34, 86) } }),
			},
		}),
		-- The tube along the top: a thick inner stroke kept to the top edge and its corners.
		create("Frame")({
			Name = "Crown",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
			rim(accent, 0, true, 5, if spec.Tall then 0.02 else 0.08),
			-- The hot core: white in the middle of the top, fading to the corners.
			create("Frame")({
				Name = "Core",
				Position = UDim2.fromOffset(0, 1),
				Size = UDim2.new(1, 0, 0, 2),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				create("UIGradient")({
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.2, 0.7),
						NumberSequenceKeypoint.new(0.5, 0.1),
						NumberSequenceKeypoint.new(0.8, 0.7),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			}),
		}),
		brackets(spec),
		props,
	})
end

-- E: holo. The edge and a line inset round the face run pink to violet to Gem blue across the window, a violet halo.
function PanelLooks.Holo(spec: TProps, props: TProps): Frame
	local corner = 8
	local function holo(rotation: number): UIGradient
		return create("UIGradient")({
			Rotation = rotation,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, rgb(255, 70, 150)),
				ColorSequenceKeypoint.new(0.5, rgb(150, 100, 255)),
				ColorSequenceKeypoint.new(1, rgb(89, 191, 255)),
			}),
		})
	end
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(INK_FACE),
		shadow(spec.Glow or Palette.Violet, 40, 4, spec.GlowTransparency or 0.45),
		face(3, corner, INK_FACE, {
			streaks(spec, 0.93),
			glass(if spec.Tall then 0.18 else 0.55, 0.86, corner - 3),
			reflection(0.05),
			sheen(corner - 3),
			rim(Palette.White, 0.35, true, 2, reachOf(spec)),
			rim(Color3.new(), 0.5, false, 2, reachOf(spec)),
			inset(6, Palette.White, 0.45, 1, holo(30)),
		}),
		Components.Border(corner, {
			{ Name = "Rim", Px = 1, Color = rgb(7, 4, 18) },
			{ Name = "Edge", Px = 2, Color = Palette.White, Gradient = holo(30) },
		}),
		brackets(spec),
		props,
	})
end

-- F: gold trim. A gold edge lit at its top, a thin gold line inset round the face, a warm halo: the shop's premium.
function PanelLooks.Gold(spec: TProps, props: TProps): Frame
	local corner = 8
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(INK_FACE),
		shadow(spec.Glow or Palette.Gold, 36, 4, spec.GlowTransparency or 0.66),
		face(3, corner, INK_FACE, {
			streaks(spec, 0.93),
			glass(if spec.Tall then 0.18 else 0.55, 0.88, corner - 3),
			sheen(corner - 3),
			rim(Palette.White, 0.45, true, 2, reachOf(spec)),
			rim(Color3.new(), 0.5, false, 2, reachOf(spec)),
			topLight(Palette.Gold, 0.85, if spec.Tall then 0.24 else 0.7, 1),
			inset(7, Palette.Gold, 0.65),
		}),
		Components.Border(corner, {
			{ Name = "Rim", Px = 1, Color = rgb(44, 24, 4) },
			{
				Name = "Edge",
				Px = 2,
				Color = Palette.White,
				Gradient = vertical({
					{ 0, rgb(255, 244, 196) },
					{ 0.12, rgb(255, 193, 59) },
					{ 1, rgb(150, 88, 12) },
				}),
			},
		}),
		brackets(spec),
		props,
	})
end

-- G: a spotlight. A deep ink window lit from above: a violet light falling from the middle of the top edge, the edge
-- brightest at the top and gone dark round the bottom, a lilac lip, a soft violet halo. Calm, with depth.
function PanelLooks.Spotlight(spec: TProps, props: TProps): Frame
	local corner = 8
	local keys = {
		{ 0, rgb(28, 20, 58) },
		{ 0.3, rgb(15, 10, 32) },
		{ 1, rgb(9, 6, 21) },
	}
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(keys),
		shadow(spec.Glow or Palette.Violet, 44, 0, spec.GlowTransparency or 0.62),
		face(2, corner, keys, {
			streaks(spec, 0.94),
			topLight(rgb(160, 120, 255), 0.45, if spec.Tall then 0.35 else 0.8, 1.1),
			topLight(Palette.White, 0.82, if spec.Tall then 0.11 else 0.7, 0.55),
			sheen(corner - 2),
			rim(Palette.White, 0.3, true, 2, reachOf(spec)),
		}),
		Components.Border(corner, {
			{
				Name = "Edge",
				Px = 2,
				Color = Palette.White,
				Gradient = vertical({
					{ 0, rgb(226, 212, 255) },
					{ 0.15, rgb(140, 100, 255) },
					{ 0.55, rgb(70, 46, 150) },
					{ 1, rgb(36, 24, 80) },
				}),
			},
		}),
		brackets(spec),
		props,
	})
end

local function shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

-- A plate's ramp in `accent` over the top `share` of it, as Components' plateKeys.
local function plateKeys(accent: Color3, share: number): { { any } }
	local light = accent:Lerp(Palette.White, 0.3)
	local deep = shade(accent, 0.55)
	local middle = 0.35
	local function at(t: number): Color3
		return if t <= middle then light:Lerp(accent, t / middle) else accent:Lerp(deep, (t - middle) / (1 - middle))
	end
	if share >= 1 then return { { 0, light }, { middle, accent }, { 1, deep } } end
	if share <= middle then return { { 0, light }, { 1, at(share) } } end
	return { { 0, light }, { middle / share, accent }, { 1, at(share) } }
end

-- Glass for Components.Card (every quest row, the shop's hero and bundles, every picture card): the panel's face, lit
-- glass and stronger lip, round the card's own accent edge, its name plate and its glow. No line inset round it (the
-- user sent one back on cards: it ran behind the pictures), and the reflection only on the big ones, never behind a
-- small card's picture. Same spec as Components.Card.
function PanelLooks.GlassCard(spec: TProps, props: TProps): Frame
	local edge = spec.Edge or 3
	local band = spec.Band
	local corner = 6
	local inset = edge + 1
	local faceCorner = math.max(corner - inset, 2)
	local isBig = spec.Wide or spec.Tall
	local function faceKeys(): { { any } }
		local accent = read(spec.Accent)
		local dark = spec.Face or rgb(16, 11, 34)
		local warm = dark:Lerp(accent, read(spec.Tint) or 0.25)
		local lip = if spec.Tall then 0.3 else 1
		return {
			{ 0, rgb(36, 27, 70):Lerp(accent, 0.1) },
			{ 0.18 * lip, rgb(22, 16, 46):Lerp(accent, 0.04) },
			{ 0.45, dark:Lerp(accent, 0.08) },
			{ if band then 0.74 else 0.99, warm },
			{ 1, warm },
		}
	end
	return create("Frame")({
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(faceKeys),
		create("UIShadow")({
			Name = "Glow",
			BlurRadius = UDim.new(0, 30),
			Color = function()
				return read(spec.Glow) or read(spec.Accent)
			end,
			Offset = UDim2.fromOffset(0, 4),
			Spread = UDim2.new(),
			Transparency = spec.GlowTransparency or 0.6,
			ZIndex = -1,
		}),
		face(inset, corner, faceKeys, {
			streaks(spec, 0.93),
			create("Frame")({
				Name = "Glass",
				Size = UDim2.fromScale(1, if spec.Tall then 0.25 else 0.55),
				BackgroundColor3 = function()
					return read(spec.Accent):Lerp(Palette.White, 0.6)
				end,
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0, faceCorner) }),
				create("UIGradient")({
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.8),
						NumberSequenceKeypoint.new(0.35, 0.91),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			}),
			if isBig then reflection(0.05) else nil,
			if band
				then create("Frame")({
					Name = "Band",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, band),
					BorderSizePixel = 0,
					create("UICorner")({ CornerRadius = UDim.new(0, faceCorner) }),
					Components.Gradient(function()
						return plateKeys(read(spec.Accent), 1)
					end),
					create("Frame")({
						Name = "Top",
						Size = UDim2.fromScale(1, 0.5),
						BorderSizePixel = 0,
						Components.Gradient(function()
							return plateKeys(read(spec.Accent), 0.5)
						end),
						Components.RimLight(Palette.White, 0.35, true),
					}),
				})
				else nil,
			rim(Palette.White, 0.3, true, 2, if spec.Tall then 0.04 else 0.12),
			rim(Color3.new(), 0.45, false, 2, if spec.Tall then 0.04 else 0.12),
		}),
		Components.Border(corner, {
			{
				Name = "Rim",
				Px = 1,
				Color = function()
					return shade(read(spec.Accent), 0.22)
				end,
			},
			{
				Name = "Edge",
				Px = edge,
				Color = Palette.White,
				Gradient = create("UIGradient")({
					Rotation = 90,
					Color = function()
						local accent = read(spec.Accent)
						return ColorSequence.new({
							ColorSequenceKeypoint.new(0, accent:Lerp(Palette.White, 0.6)),
							ColorSequenceKeypoint.new(0.15, accent),
							ColorSequenceKeypoint.new(1, shade(accent, 0.5)),
						})
					end,
				}),
			},
		}),
		if spec.Brackets
			then Components.Brackets(
				riseOf(spec.Brackets),
				spec.BracketTransparency or 0.65,
				spec.BracketLength or 23,
				spec.BracketsClosed
			)
			else nil,
		props,
	})
end

-- Each look's face low in a window, for what is laid over a panel to fade into it (Components.PANEL_FACE).
PanelLooks.FACE = table.freeze({
	Glass = rgb(13, 9, 29),
	Neon = rgb(28, 12, 41),
	Bezel = rgb(14, 10, 31),
	Crown = rgb(13, 9, 29),
	Holo = rgb(13, 9, 29),
	Gold = rgb(13, 9, 29),
	Spotlight = rgb(11, 7, 24),
})

PanelLooks.ORDER = table.freeze({ "Glass", "Neon", "Bezel", "Crown", "Holo", "Gold", "Spotlight" })

return PanelLooks
