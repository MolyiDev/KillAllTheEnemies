--!nonstrict
-- Every screen's words that name things, one look each wherever they stand (the user, 2026-11-30: the same element was
-- drawn several ways from screen to screen): his lavender rule, a window's title, a panel's title, a section's title
-- inside a panel, and the gold words that say a count, a timer or a state. A screen places them and drives their
-- motion (ScreenMotion.Title / Shown / Rule); their sizes, colours and spacing live here and nowhere else. Titles and
-- the gold words are lettered as the billboards' words are, their glyphs with them, standing level.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local PixelSnap = require(script.Parent.PixelSnap)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local Heading = {}

-- Sizes in px at 1080. A window's title is the screen's own (CODES, SETTINGS, CREATE PARTY); a panel's names a panel
-- (ALL CLASSES, TIER 1, MONSTERS); a section's names a part of a panel (FEATURED, SELECT SOULS, AUDIO, OWNED).
Heading.Look = table.freeze({
	WINDOW_TITLE = 44,
	WINDOW_GLYPH = 32,
	PANEL_TITLE = 29,
	PANEL_GLYPH = 23,
	SECTION_TITLE = 24,
	SECTION_GLYPH = 23,
	-- Between a glyph's right edge and its words.
	GLYPH_GAP = 10,
	INFO = 21,
	INFO_GLYPH = 25,
	INFO_GAP = 8,
	-- A title's rule stands this far under the title's top.
	WINDOW_RULE_GAP = 70,
	PANEL_RULE_GAP = 40,
	SECTION_RULE_GAP = 37,
	-- The light that runs down a rule as something is picked.
	SWEEP = 240,
})
local Look = Heading.Look

-- A title's words and glyph by its kind.
local TITLE_SIZES = table.freeze({
	Window = { Look.WINDOW_TITLE, Look.WINDOW_GLYPH },
	Panel = { Look.PANEL_TITLE, Look.PANEL_GLYPH },
	Section = { Look.SECTION_TITLE, Look.SECTION_GLYPH },
})

-- A title's lettered colour where it names none: the rule's lavender under its white face.
local TITLE_COLOR = Palette.Lavender

-- His rule's lavender, sampled off the art, and how far it lets the panel through.
Heading.RULE = Color3.fromRGB(140, 111, 210)
Heading.RULE_TRANSPARENCY = 0.55

-- His lavender rule, `width` px: `drawn` (0 to 1, nil for whole) of it out from its left end, and a light running down
-- it as `swept` goes 0 to 1 (nil for none). One whole screen px thick under any UIScale (PixelSnap).
function Heading.Rule(
	spec: {
		Width: number,
		Drawn: (() -> number)?,
		Swept: (() -> number)?,
	},
	props: { [any]: any }?
): Frame
	local width = spec.Width
	local drawn = spec.Drawn or function(): number
		return 1
	end
	local swept = spec.Swept or function(): number
		return 0
	end
	local sweepWidth = Look.SWEEP
	local isSweeping = derive(function(): boolean
		local t = swept()
		return t > 0 and t < 1
	end)
	local sweep = create("Frame")({
		Name = "Sweep",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			local travel = Motion.Decelerate(swept())
			return UDim2.new(0, math.round((width + sweepWidth) * travel - sweepWidth), 0.5, 0)
		end,
		Size = UDim2.new(0, sweepWidth, 1, 0),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		Visible = isSweeping,
		create("UIGradient")({
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.7, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	-- A caller's colour, transparency and ZIndex paint the line, not the frame that places it.
	local placed = if props then table.clone(props) else {}
	local color = placed.BackgroundColor3 or Heading.RULE
	local transparency = placed.BackgroundTransparency or Heading.RULE_TRANSPARENCY
	local zIndex = placed.ZIndex or 3
	placed.BackgroundColor3 = nil
	placed.BackgroundTransparency = nil

	-- An Offset is a whole number, so a thickness of 1.3 design px written there is cut to 1, under a screen px below
	-- 1080, and the engine draws a line that thin as one row or none by where it lands (the party screen lost four of
	-- its six). The frame is one design px tall and the line a Scale of it, which keeps the fraction.
	local rule = create("Frame")({
		Name = "Rule",
		Size = function()
			return UDim2.fromOffset(math.round(width * drawn()), 1)
		end,
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		placed,
	})
	local scale = PixelSnap.Scale(rule)
	create("Frame")({
		Name = "RuleLine",
		Size = function()
			return UDim2.fromScale(1, PixelSnap.Whole(1, scale()))
		end,
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = zIndex,
		Parent = rule,
		-- A white run tapering at both ends, travelling the rule's length plus its own so it comes in and goes out past
		-- the ends.
		sweep,
	})

	return rule
end

-- A title's row: its glyph (nil for none) and words, laid left to right from the frame's left, on its middle line.
-- `kind` is "Window", "Panel" or "Section". `spec.Color` is the words' lettered colour (the rule's lavender by default); `spec.Slide` (px added to
-- X, ScreenMotion.Title) and `spec.Shown` (0 to 1, ScreenMotion.Shown) are its motion, nil for still. Returns the row,
-- placed by `props` (its AnchorPoint is (0, 0.5): Position is the row's left and middle; with `spec.Align` "Right" it
-- is the row's right end, for a title that mirrors one across the screen).
function Heading.Title(
	kind: string,
	spec: {
		Text: any,
		Glyph: any?,
		Color: any?,
		Slide: (() -> number)?,
		Shown: (() -> number)?,
		Align: ("Left" | "Right")?,
	},
	props: { [any]: any }
): Frame
	local size, glyphSize = table.unpack(TITLE_SIZES[kind])
	local color = spec.Color or TITLE_COLOR
	local isRight = spec.Align == "Right"
	local faded = function(): number
		return if spec.Shown then 1 - spec.Shown() else 0
	end
	local isDrawn = function(): boolean
		return faded() < 1
	end

	local height = math.max(size, glyphSize)

	return create("Frame")({
		Name = "Title",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(0, height),
		BackgroundTransparency = 1,
		Visible = isDrawn,
		ZIndex = 4,
		props,
		create("Frame")({
			Name = "Row",
			AnchorPoint = Vector2.new(if isRight then 1 else 0, 0),
			Position = function()
				return UDim2.fromOffset(if spec.Slide then math.round(spec.Slide()) else 0, 0)
			end,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, height),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Look.GLYPH_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			if spec.Glyph
				then Lettered.Picture({
					Picture = spec.Glyph,
					Longest = glyphSize,
					LetterSize = size,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = color,
					LayoutOrder = 1,
					ImageTransparency = faded,
					ZIndex = 4,
				})
				else nil,
			Lettered.Words({
				LayoutOrder = 2,
				Text = spec.Text,
				Size = size,
				Color = color,
				TextTransparency = faded,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
	})
end

-- His gold words for a count, a timer or a state (2 BREWS LEFT, RESETS IN 6D 2H, DISCOVERED 3 / 8), right-aligned on
-- the frame's right and middle, with their glyph (nil for none) before them. `spec.Slide` and `spec.Shown` as a title's;
-- `spec.RichText` for words with a part in another colour (the level an upgrade reaches, in green), which stay plain:
-- lettered words take one colour.
function Heading.Info(
	spec: {
		Text: any,
		Glyph: any?,
		-- The glyph's outline (Lettered.Picture's Weight; nil: its words' ink).
		GlyphWeight: number?,
		Color: any?,
		RichText: boolean?,
		Slide: (() -> number)?,
		Shown: (() -> number)?,
	},
	props: { [any]: any }
): Frame
	local faded = function(): number
		return if spec.Shown then 1 - spec.Shown() else 0
	end

	local color = spec.Color or Palette.Gold
	local isLettered = spec.RichText ~= true

	local height = math.max(Look.INFO, Look.INFO_GLYPH)

	return create("Frame")({
		Name = "Info",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(0, height),
		BackgroundTransparency = 1,
		Visible = function()
			return faded() < 1
		end,
		ZIndex = 4,
		props,
		create("Frame")({
			Name = "Row",
			AnchorPoint = Vector2.new(1, 0),
			Position = function()
				return UDim2.new(1, if spec.Slide then math.round(spec.Slide()) else 0, 0, 0)
			end,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, height),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Look.INFO_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			if spec.Glyph and isLettered
				then Lettered.Picture({
					Picture = spec.Glyph,
					Longest = Look.INFO_GLYPH,
					LetterSize = Look.INFO,
					Weight = spec.GlyphWeight,
					Color = color,
					LayoutOrder = 1,
					ImageTransparency = faded,
					ZIndex = 4,
				})
				elseif spec.Glyph then Components.Picture(spec.Glyph, {
					LayoutOrder = 1,
					Size = Components.PictureBox(Look.INFO_GLYPH),
					ImageTransparency = faded,
					ZIndex = 4,
				})
				else nil,
			if isLettered
				then Lettered.Words({
					LayoutOrder = 2,
					Text = spec.Text,
					Size = Look.INFO,
					Color = color,
					TextTransparency = faded,
					TextXAlignment = Enum.TextXAlignment.Right,
					ZIndex = 4,
				})
				else create("TextLabel")({
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Look.INFO),
					BackgroundTransparency = 1,
					FontFace = Font.DisplayBold,
					TextSize = Look.INFO,
					TextColor3 = color,
					TextTransparency = faded,
					TextXAlignment = Enum.TextXAlignment.Right,
					RichText = true,
					Text = spec.Text,
					ZIndex = 4,
				}),
		}),
	})
end

return Heading
