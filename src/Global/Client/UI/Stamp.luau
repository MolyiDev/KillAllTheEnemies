--!nonstrict
-- The stamp slammed onto what is done, one look and one gesture wherever something is stamped (the daily rewards'
-- CLAIMED, a mission's COMPLETE in the lobby and in the match's notice): a green word tag (Components.Tag) with the
-- tick, slanted, that falls from big onto its place, shrinking into it, then flashes white in its own shape and throws
-- one ring.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette

local Stamp = {}

-- His stamp's size at 1080 and its slant in degrees.
Stamp.Look = table.freeze({
	WIDTH = 190,
	HEIGHT = 46,
	TEXT = 24,
	SLANT = -9,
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

local STRIKE_RING = Palette.Green:Lerp(Palette.White, 0.4)

export type TSpec = {
	Text: string,
	-- The fall, 0 to 1: hidden at 0, on its place at 1.
	Fall: () -> number,
	-- 0 to 1 over `seconds` from the landing: 1 long after it (a stamp put on before the screen saw it).
	Struck: (seconds: number) -> number,
	-- Its size on its place (1: his).
	Scale: (number | () -> number)?,
	ZIndex: number?,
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

	return Components.Tag({
		Accent = Palette.Green,
		Text = spec.Text,
		Icon = EIcons.Check,
		Height = Stamp.Look.HEIGHT,
		Width = Stamp.Look.WIDTH,
		TextSize = Stamp.Look.TEXT,
		Pad = 0,
	}, {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = Stamp.Look.SLANT,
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
				Color = STRIKE_RING,
				Thickness = Timing.RING_LINE,
				Transparency = function()
					return 0.1 + 0.9 * struck(Timing.RING)
				end,
			}),
		}),
		props,
	})
end

return Stamp
