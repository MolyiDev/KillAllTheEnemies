--!nonstrict
-- The stamp slammed onto what is done, one look and one gesture wherever something is stamped (the daily rewards'
-- CLAIMED, an order's COMPLETE in the lobby and in the match's notice): a green word tag (Components.Tag) with the
-- tick, slanted, that falls from big onto its place, shrinking into it, then flashes white in its own shape and throws
-- one ring. A card's header word over its top edge (a toast's NEW TITLE, SURPRISE GIFT) is the same stamp made a
-- header: its own colour, level, as wide as its word, no picture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette

local Stamp = {}

-- His stamp's size at 1080, its word's, the room each side of it and its slant in degrees.
Stamp.Look = table.freeze({
	WIDTH = 190,
	HEIGHT = 46,
	TEXT = 24,
	PAD = 0,
	SLANT = -9,
	-- The lettered check's longer side and the gap after it, and the word's room beside them (6 px each side): a longer
	-- language's word is drawn smaller to stay on it.
	CHECK = 29,
	GAP = 10,
	WORD_ROOM = 139,
})
-- A header's: as wide as its word (the tag's own room each side), level.
Stamp.HeaderLook = table.freeze({
	HEIGHT = 30,
	TEXT = 20,
	SLANT = 0,
})

-- The fall from FROM times its size, then the strike from the landing: a white flash peaking at FLASH_PEAK, one ring
-- grown RING_REACH px a side.
Stamp.Timing = table.freeze({
	FALL = 0.14,
	FROM = 1.9,
	FLASH = 0.22,
	FLASH_PEAK = 0.85,
	RING = 0.42,
	RING_REACH = 16,
	RING_LINE = 3,
})

-- The ring's colour off the stamp's.
local STRIKE_RING_WHITE = 0.4

export type TSpec = {
	Text: string | () -> string,
	-- The fall, 0 to 1: hidden at 0, on its place at 1.
	Fall: () -> number,
	-- 0 to 1 over `seconds` from the landing: 1 long after it (a stamp put on before the screen saw it).
	Struck: (seconds: number) -> number,
	-- Its size on its place (1: his).
	Scale: (number | () -> number)?,
	ZIndex: number?,
	-- A header (see the file's top): its colour (a source or a colour) and whether its word is ink on it.
	IsHeader: boolean?,
	Accent: (Color3 | () -> Color3)?,
	IsInk: (boolean | () -> boolean)?,
	-- False for a word holding a player's name.
	AutoLocalize: boolean?,
}

-- Seconds from the fall's start to the landing, where the strike and its sound go.
Stamp.LANDS_AFTER = Stamp.Timing.FALL

-- The fall and the strike of a stamp slammed at `at()` on the clock `now`: hidden while `at()` is nil, on its place
-- from the start for -inf (one put on before it was shown). The clock is read only for a stamp still moving.
function Stamp.FromMoment(now: () -> number, at: () -> number?): (() -> number, (number) -> number)
	local function fall(): number
		local moment = at()
		if not moment then return 0 end
		if moment == -math.huge then return 1 end
		return Motion.Progress(now(), moment, Stamp.Timing.FALL)
	end
	local function struck(seconds: number): number
		local moment = at()
		if not moment or moment == -math.huge then return 1 end
		return Motion.Progress(now(), moment + Stamp.Timing.FALL, seconds)
	end

	return fall, struck
end

-- The stamp, placed by `props` (by its middle).
function Stamp.Build(spec: TSpec, props: { [any]: any }?): Frame
	local Timing = Stamp.Timing
	local zIndex = spec.ZIndex or 8
	local fall, struck = spec.Fall, spec.Struck
	local scale = spec.Scale or 1
	local isHeader = spec.IsHeader == true
	local look = if isHeader then Stamp.HeaderLook else Stamp.Look
	local accent = spec.Accent or Palette.Green
	local ring = if type(accent) == "function"
		then function(): Color3
			return accent():Lerp(Palette.White, STRIKE_RING_WHITE)
		end
		else accent:Lerp(Palette.White, STRIKE_RING_WHITE)

	-- A stamp's tick and word are lettered over a bare tag; a header keeps the tag's own word, which sizes it.
	local lettered = if isHeader
		then nil
		else create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, look.GAP),
			}),
			Lettered.Picture({
				Picture = EIcons.Check,
				Longest = look.CHECK,
				LetterSize = look.TEXT,
				Color = accent,
				IsLetter = true,
				LayoutOrder = 1,
				ZIndex = 4,
			}),
			Lettered.Words({
				Text = spec.Text,
				IsVerbatim = spec.AutoLocalize == false,
				Size = look.TEXT,
				Color = accent,
				MaxWidth = look.WORD_ROOM,
				LayoutOrder = 2,
				ZIndex = 4,
			}),
		})

	return Components.Tag({
		Accent = accent,
		IsInk = spec.IsInk,
		Text = if isHeader then spec.Text else "",
		Height = look.HEIGHT,
		Width = look.WIDTH,
		TextSize = look.TEXT,
		Pad = look.PAD,
		AutoLocalize = spec.AutoLocalize,
	}, {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = look.SLANT,
		ZIndex = zIndex,
		Visible = function()
			return fall() > 0
		end,
		create("UIScale")({
			Scale = function()
				local size = if type(scale) == "function" then scale() else scale
				return size * (Timing.FROM - (Timing.FROM - 1) * Motion.Accelerate(fall()))
			end,
		}),
		create("Frame")({
			Name = "Strike",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = zIndex + 1,
			Visible = function()
				local t = struck(Timing.FLASH)
				return t > 0 and t < 1
			end,
			BackgroundTransparency = function()
				local left = 1 - struck(Timing.FLASH)
				return 1 - Timing.FLASH_PEAK * left * left
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
		create("Frame")({
			Name = "StrikeRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local px = 2 * math.round(Timing.RING_REACH * Motion.Out(struck(Timing.RING)))
				return UDim2.new(1, px, 1, px)
			end,
			BackgroundTransparency = 1,
			ZIndex = zIndex + 1,
			Visible = function()
				local t = struck(Timing.RING)
				return t > 0 and t < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = ring,
				Thickness = Timing.RING_LINE,
				Transparency = function()
					return 0.1 + 0.9 * struck(Timing.RING)
				end,
			}),
		}),
		lettered,
		props,
	})
end

return Stamp
