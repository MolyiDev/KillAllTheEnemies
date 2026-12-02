-- Candidate looks for the small word tags (a rarity, CLASS, GEMS, LIMITED BUNDLE, the index's move tags, the shop's
-- chips, the daily card's CLAIMED), benched by Tags.story.luau before one becomes a shared component. Each look has a
-- strong form (the category: a rarity, BOSS, BEST VALUE) and a quiet one (what is said of it: BITES, 3 ITEMS, +50% MORE
-- GEMS), and draws a pair ("+15,000" and GEMS) as one piece under one edge. Every edge is an inner stroke, so a
-- strong tag and a quiet one beside it are the same size. Built only from what the gloss look is built from (ramps,
-- Border bands, inner strokes), and kept light: no glow, no inset line, no brackets on a piece this small.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font

type TProps = { [any]: any }
-- Accent, Text; IsInk (letters in ink on a bright accent), IsQuiet (the quiet form), Height (30 by default), Icon (a
-- picture before the word, EIcons), Kind (a pair's second word).
type TSpec = {
	Accent: Color3,
	Text: string,
	IsInk: boolean?,
	IsQuiet: boolean?,
	Height: number?,
	Icon: string?,
	Kind: string?,
}
-- How one form is painted: its face's ramp, the lights on it, its edge bands (outermost first), its word's colour, and
-- the extras (a bar down its left, a diamond before the word, an edge drawn outside as today's). No Keys: no plate.
type TPaint = {
	Keys: { { any } }?,
	Lights: { { any } }?,
	Bands: { { [string]: any } }?,
	Word: Color3,
	Bar: Color3?,
	Diamond: Color3?,
	Outside: Color3?,
	Corner: number?,
}

local TagLooks = {}

local INK = Palette.Ink
local DARK_TOP = Color3.fromRGB(27, 20, 50)
local DARK_BOTTOM = Color3.fromRGB(10, 7, 21)
local CORNER = 4

local function shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

local function heightOf(spec: TSpec): number
	return spec.Height or 30
end

local function inkOrWhite(spec: TSpec): Color3
	return if spec.IsInk then INK else Palette.White
end

-- An edge's ramp in `accent`: lit at its top, the accent a little way down, deep at its bottom.
local function edgeRamp(accent: Color3): UIGradient
	return create("UIGradient")({
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, accent:Lerp(Palette.White, 0.6)),
			ColorSequenceKeypoint.new(0.3, accent),
			ColorSequenceKeypoint.new(1, shade(accent, 0.55)),
		}),
	})
end

local function litEdge(accent: Color3, px: number): { [string]: any }
	return { Name = "Edge", Px = px, Color = Palette.White, Gradient = edgeRamp(accent) }
end

-- A rim light along the top (`isTop`) or a shade along the bottom.
local function light(isTop: boolean, transparency: number): { any }
	return { isTop, transparency }
end

-- The quiet form most looks share: the unpicked plate's ink face, a lit edge in the accent, the word in the accent.
local function quietPlate(accent: Color3, px: number, tint: number): TPaint
	return {
		Keys = { { 0, DARK_TOP:Lerp(accent, tint) }, { 1, DARK_BOTTOM } },
		Lights = { light(true, 0.75) },
		Bands = { litEdge(accent, px) },
		Word = accent:Lerp(Palette.White, 0.12),
	}
end

-- Each look's two forms.
local PAINTS = {
	-- Today: a flat block, or ink with an edge drawn outside it.
	Current = function(spec: TSpec): TPaint
		local accent = spec.Accent
		if spec.IsQuiet then
			return { Keys = { { 0, INK }, { 1, INK } }, Word = accent, Outside = shade(accent, 0.7), Corner = 2 }
		end
		return { Keys = { { 0, accent }, { 1, accent } }, Word = inkOrWhite(spec), Corner = 2 }
	end,
	-- A: the card's name plate made a tag: the accent lit at its top, full a third down, deep at its bottom, a dark rim,
	-- the rim light and the shade.
	Plate = function(spec: TSpec): TPaint
		local accent = spec.Accent
		if spec.IsQuiet then return quietPlate(accent, 1, 0.1) end
		return {
			Keys = { { 0, accent:Lerp(Palette.White, 0.32) }, { 0.38, accent }, { 1, shade(accent, 0.62) } },
			Lights = { light(true, 0.3), light(false, 0.55) },
			Bands = { { Name = "Rim", Px = 1, Color = shade(accent, 0.3) } },
			Word = inkOrWhite(spec),
		}
	end,
	-- B: ink round a 2 px edge in the accent, lit at its top. Strong holds the accent in its face and letters white;
	-- quiet letters in the accent.
	Outline = function(spec: TSpec): TPaint
		local accent = spec.Accent
		if spec.IsQuiet then return quietPlate(accent, 2, 0.12) end
		return {
			Keys = { { 0, DARK_TOP:Lerp(accent, 0.42) }, { 1, DARK_BOTTOM:Lerp(accent, 0.22) } },
			Lights = { light(true, 0.6) },
			Bands = { litEdge(accent, 2) },
			Word = Palette.White,
		}
	end,
	-- C: tinted glass: the accent held in the dark face, a 1 px edge lit at its top, a light along the top.
	Glass = function(spec: TSpec): TPaint
		local accent = spec.Accent
		if spec.IsQuiet then return quietPlate(accent, 1, 0.14) end
		return {
			Keys = {
				{ 0, DARK_TOP:Lerp(accent, 0.5) },
				{ 0.5, DARK_TOP:Lerp(accent, 0.34) },
				{ 1, DARK_BOTTOM:Lerp(accent, 0.26) },
			},
			Lights = { light(true, 0.45) },
			Bands = { litEdge(accent, 1) },
			Word = Palette.White,
		}
	end,
	-- D: an ink plate with a bar of the accent down its left side, the word white; quiet has no bar.
	Stripe = function(spec: TSpec): TPaint
		local accent = spec.Accent
		local paint: TPaint = {
			Keys = { { 0, DARK_TOP:Lerp(accent, if spec.IsQuiet then 0.08 else 0.1) }, { 1, DARK_BOTTOM } },
			Lights = { light(true, 0.75) },
			Bands = { { Name = "Edge", Px = 1, Color = accent, Transparency = 0.45 } },
			Word = if spec.IsQuiet then accent:Lerp(Palette.White, 0.12) else Palette.White,
			Bar = if spec.IsQuiet then nil else accent,
		}
		return paint
	end,
	-- E: no plate: a small diamond in the accent and the word in the accent; quiet is the word alone, softer.
	Mark = function(spec: TSpec): TPaint
		local accent = spec.Accent
		if spec.IsQuiet then return { Word = accent:Lerp(Palette.Lavender, 0.4) } end
		return { Word = accent:Lerp(Palette.White, 0.12), Diamond = accent }
	end,
	-- F: today's block made a sibling of the gloss look: rounded, lit at its top, a little deeper at its bottom.
	Flat = function(spec: TSpec): TPaint
		local accent = spec.Accent
		if spec.IsQuiet then return quietPlate(accent, 1, 0.1) end
		return {
			Keys = { { 0, accent:Lerp(Palette.White, 0.14) }, { 0.5, accent }, { 1, shade(accent, 0.82) } },
			Lights = { light(true, 0.45) },
			Word = inkOrWhite(spec),
		}
	end,
}

TagLooks.ORDER = table.freeze({ "Current", "Plate", "Outline", "Glass", "Stripe", "Mark", "Flat" })
TagLooks.NOTES = table.freeze({
	Current = "TODAY: a flat block; the quiet ones edged outside",
	Plate = "A  PLATE: the card's name plate, lit top, deep foot",
	Outline = "B  OUTLINE: ink, a 2 px edge in the colour",
	Glass = "C  GLASS: the colour held in the dark, a 1 px lit edge",
	Stripe = "D  STRIPE: an ink plate, a bar of the colour on its left",
	Mark = "E  MARK: no plate, a diamond and the word",
	Flat = "F  FLAT: today's block, rounded and lit at its top",
})

local function lights(paint: TPaint): { Instance }
	local strokes = {}
	for index, entry in paint.Lights or {} do
		strokes[index] = Components.RimLight(if entry[1] then Palette.White else Color3.new(), entry[2], entry[1])
	end
	return strokes
end

local function bandsPx(paint: TPaint): number
	local px = 0
	for _, band in paint.Bands or {} do
		px += band.Px
	end
	return px
end

-- What reads on the tag, padded inside its own frame (the face and the edge beside it still cover the whole tag): the
-- diamond, the picture, the word.
local function content(spec: TSpec, paint: TPaint, padLeft: number, padRight: number, words: string): Frame
	local tall = heightOf(spec)
	local side = math.round(tall * 0.36)
	return create("Frame")({
		Name = "Content",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, tall),
		BackgroundTransparency = 1,
		ZIndex = 5,
		create("UIPadding")({ PaddingLeft = UDim.new(0, padLeft), PaddingRight = UDim.new(0, padRight) }),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.round(tall * 0.22)),
		}),
		if paint.Diamond
			then create("Frame")({
				Name = "Room",
				LayoutOrder = 1,
				Size = UDim2.fromOffset(math.round(side * 1.45), side),
				BackgroundTransparency = 1,
				create("Frame")({
					Name = "Diamond",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(side, side),
					Rotation = 45,
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 5,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					create("UIGradient")({
						Rotation = 45,
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, paint.Diamond:Lerp(Palette.White, 0.55)),
							ColorSequenceKeypoint.new(0.45, paint.Diamond),
							ColorSequenceKeypoint.new(1, shade(paint.Diamond, 0.55)),
						}),
					}),
				}),
			})
			else nil,
		if spec.Icon
			then Components.Picture(spec.Icon, {
				LayoutOrder = 2,
				Size = Components.PictureBox(math.round(tall * 0.62)),
				ZIndex = 6,
			})
			else nil,
		create("TextLabel")({
			Name = "Word",
			LayoutOrder = 3,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, tall),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextSize = math.round(tall * 0.6),
			TextColor3 = paint.Word,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = words,
			ZIndex = 6,
		}),
	})
end

-- The face inset by the bands in a frame painted the same, carrying the lights, so a pixel the face rounds short of
-- the band is face, not a seam.
local function face(paint: TPaint, corner: number, squareSide: string?): Frame?
	if not paint.Keys then return nil end
	local edge = bandsPx(paint)
	return create("Frame")({
		Name = "Face",
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.new(1, -2 * edge, 1, -2 * edge),
		BorderSizePixel = 0,
		ZIndex = 1,
		Components.Corner(math.max(corner - edge, 1), squareSide),
		Components.Gradient(paint.Keys),
		lights(paint),
	})
end

local function barWidth(tall: number): number
	return math.max(4, math.round(tall * 0.16))
end

local function bar(paint: TPaint, tall: number, corner: number): Frame?
	if not paint.Bar then return nil end
	return create("Frame")({
		Name = "Bar",
		Size = UDim2.new(0, barWidth(tall), 1, 0),
		BorderSizePixel = 0,
		ZIndex = 2,
		Components.Corner(corner, "Right"),
		Components.Gradient({
			{ 0, paint.Bar:Lerp(Palette.White, 0.35) },
			{ 0.4, paint.Bar },
			{ 1, shade(paint.Bar, 0.6) },
		}),
	})
end

-- One plate of `paint` round `words`, square on `squareSide` where it meets its other half, with its bands unless
-- `hasNoBands` (a pair draws one edge round both).
local function plate(
	spec: TSpec,
	paint: TPaint,
	words: string,
	squareSide: string?,
	hasNoBands: boolean?,
	props: TProps?
): Frame
	local tall = heightOf(spec)
	local corner = paint.Corner or CORNER
	local pad = if paint.Keys then math.round(tall * 0.5) else 0
	local padLeft = if paint.Bar then barWidth(tall) + math.round(tall * 0.4) else pad
	return create("Frame")({
		Name = words,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, tall),
		BackgroundTransparency = if paint.Keys then 0 else 1,
		BorderSizePixel = 0,
		ZIndex = 4,
		if paint.Keys then Components.Corner(corner, squareSide) else nil,
		if paint.Keys then Components.Gradient(paint.Keys) else nil,
		face(paint, corner, squareSide),
		bar(paint, tall, corner),
		if paint.Bands and not hasNoBands then Components.Border(corner, paint.Bands, 3) else nil,
		if paint.Outside
			then create("UIStroke")({
				Color = paint.Outside,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			})
			else nil,
		content(spec, paint, padLeft, pad, words),
		props,
	})
end

-- One tag in `look`.
function TagLooks.Tag(look: string, spec: TSpec, props: TProps?): Frame
	return plate(spec, PAINTS[look](spec), spec.Text, nil, false, props)
end

-- A pair in `look` as one piece: `spec.Text` in the strong form, `spec.Kind` in the quiet one, one edge round both
-- (the quiet form's). Today's is two blocks side by side, both edged outside as the shop now draws it.
function TagLooks.Pair(look: string, spec: TSpec, props: TProps?): Frame
	local tall = heightOf(spec)
	local strong = PAINTS[look]({ Accent = spec.Accent, Text = spec.Text, IsInk = spec.IsInk, Height = tall })
	local quiet = PAINTS[look]({ Accent = spec.Accent, Text = spec.Kind or "", IsQuiet = true, Height = tall })
	local isOnePiece = look ~= "Current" and strong.Keys ~= nil
	local edge = if isOnePiece then quiet.Bands or strong.Bands else nil
	if look == "Current" then strong.Outside = quiet.Outside end

	return create("Frame")({
		Name = "Pair",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, tall),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("Frame")({
			Name = "Row",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, tall),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, if strong.Keys then 0 else math.round(tall * 0.3)),
			}),
			plate(spec, strong, spec.Text, if isOnePiece then "Right" else nil, isOnePiece, { LayoutOrder = 1 }),
			plate(spec, quiet, spec.Kind or "", if isOnePiece then "Left" else nil, isOnePiece, { LayoutOrder = 2 }),
		}),
		if edge then Components.Border(CORNER, edge, 7) else nil,
		props,
	})
end

return TagLooks
