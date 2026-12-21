--!nonstrict
-- A price struck out and given away, in front of the player: a line drawn across it, a breath, and FREE slammed onto
-- its place with a white flash and one ring (Stamp's strike). Every piece reads one number, the seconds since the strike
-- set off (Since), so whatever shows the price changes with it: IsFree says which word is up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(script.Parent.Motion)
local Stamp = require(script.Parent.Stamp)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local Tune = table.freeze({
	-- The line across, and how long the price stands under it.
	DRAW = 0.13,
	HOLD = 0.22,
	-- FREE falls onto its place from this many times its size, as a stamp does.
	FALL = Stamp.Timing.FALL,
	FROM = 1.8,
	-- The price jolts as the line crosses it.
	JOLT = 0.12,
	-- The line: its thickness, how far it runs past the price each side, and its slant.
	LINE = 7,
	PAST = 12,
	SLANT = -6,
	RING_REACH = 26,
})

-- A price that can be given away: whether one is now, and the seconds since its strike set off (Since).
export type TStrike = { IsOn: () -> boolean, Since: () -> number }

local PriceStrike = {}

-- From the strike to the word changing, to FREE landing, and to the end of it all.
PriceStrike.FLIP = Tune.DRAW + Tune.HOLD
PriceStrike.LANDS = PriceStrike.FLIP + Tune.FALL
PriceStrike.SECONDS = PriceStrike.LANDS + Stamp.Timing.RING

-- The seconds since `at` on `now`, kept to the gesture's own length, so its pieces rest before and after it.
function PriceStrike.Since(now: () -> number, at: () -> number): () -> number
	return derive(function(): number
		return math.clamp(now() - at(), 0, PriceStrike.SECONDS)
	end)
end

function PriceStrike.IsFree(since: number): boolean
	return since >= PriceStrike.FLIP
end

-- How big the word is drawn: the price jolted by its line, then FREE falling onto its place.
function PriceStrike.Scale(since: number): number
	if since <= 0 or since >= PriceStrike.LANDS then return 1 end
	if since < PriceStrike.FLIP then return 1 + Tune.JOLT * Motion.Bump(Progress(since, 0, Tune.DRAW * 2)) end
	return Tune.FROM + (1 - Tune.FROM) * Motion.Accelerate(Progress(since, PriceStrike.FLIP, Tune.FALL))
end

-- The line across a price `width` px wide, its middle at `at`.
local function strikeLine(since: () -> number, width: number, at: UDim2): Frame
	local drawn = derive(function(): number
		return Motion.Decelerate(Progress(since(), 0, Tune.DRAW))
	end)
	local function bar(color: Color3, grow: number, zIndex: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -grow, 0.5, 0),
			Size = function()
				return UDim2.fromOffset(math.round((width + 2 * Tune.PAST) * drawn()) + 2 * grow, Tune.LINE + 2 * grow)
			end,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = zIndex,
		})
	end

	return create("Frame")({
		Name = "Strike",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(width + 2 * Tune.PAST, Tune.LINE),
		Rotation = Tune.SLANT,
		BackgroundTransparency = 1,
		Visible = derive(function(): boolean
			return since() > 0 and not PriceStrike.IsFree(since())
		end),
		ZIndex = 8,
		bar(Palette.Ink, 2, 1),
		bar(Palette.Pink, 0, 2),
	})
end

-- The white and the ring FREE lands with, over the plate it lands on.
local function burst(since: () -> number, color: Color3): { Instance }
	local flash = derive(function(): number
		if since() < PriceStrike.LANDS then return 0 end
		return Stamp.Timing.FLASH_PEAK * (1 - Motion.Out(Progress(since(), PriceStrike.LANDS, Stamp.Timing.FLASH)))
	end)
	local ringed = derive(function(): number
		return Progress(since(), PriceStrike.LANDS, Stamp.Timing.RING)
	end)

	return {
		create("Frame")({
			Name = "StrikeFlash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - flash()
			end,
			Visible = function()
				return flash() > 0.01
			end,
			ZIndex = 7,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
		create("Frame")({
			Name = "StrikeRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = 2 * math.round(Tune.RING_REACH * Motion.Decelerate(ringed()))
				return UDim2.new(1, grow, 1, grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ringed() > 0 and ringed() < 1
			end,
			ZIndex = 7,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = color:Lerp(Palette.White, 0.4),
				Thickness = 4,
				Transparency = ringed,
				LineJoinMode = Enum.LineJoinMode.Miter,
			}),
		}),
	}
end

-- The strike's own pieces, for the plate the price is on: `width` px of price to cross, its middle at `at` (the plate's
-- unless given), `color` its ring. Built only while there is a price to give away (TStrike.IsOn): most players never see
-- one.
function PriceStrike.Build(strike: TStrike, width: number, color: Color3, at: UDim2?): () -> any
	return vide.show(strike.IsOn, function()
		return { strikeLine(strike.Since, width, at or UDim2.fromScale(0.5, 0.5)), burst(strike.Since, color) }
	end)
end

return PriceStrike
