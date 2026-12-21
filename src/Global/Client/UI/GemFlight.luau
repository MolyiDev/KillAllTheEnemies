--!nonstrict
-- The Gems a purchase is paid with, flying out of the HUD's Gems counter into what they buy (the weapons screen's gun
-- or star, the classes screen's star). Each is thrown out of the counter, hangs, and is pulled in on its own bend
-- (UI.md 5j); they land one after another, and what they buy is shown on the last. The shards a level asks for fly the
-- same way beside them (ShardFlight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Progress = Motion.Progress

local Tune = table.freeze({
	COUNT = 8,
	-- Each sets off this long after the one before it and flies this long.
	STAGGER = 0.03,
	FLIGHT = 0.45,
	-- The throw: how far out of the counter, in px, and the fan it is thrown across (degrees from straight down-left).
	THROW_MIN = 60,
	THROW_MAX = 120,
	FAN = 70,
	-- Which way they are thrown, in degrees from straight right, counter-clockwise: down-left, out of the counter.
	THROW_ANGLE = 225,
	-- The bend of the pull home, as a share of the trip, to one side or the other.
	BEND_MIN = 0.2,
	BEND_MAX = 0.45,
	-- How much of the pace is kept from the throw (the rest is the pull, accelerating into the target).
	LINEAR = 0.35,
	GEM = 26,
	-- In and out of sight over these shares of a flight, never a blink.
	FADE_IN = 0.12,
	FADE_OUT = 0.15,
})

export type TSpec = {
	-- The screen's clock, and the moment the Gems set off.
	Now: () -> number,
	PaidAt: () -> number,
	-- Where each sets off from (1 the first) and lands, in the px of the frame the pieces are put in. Never a vide source
	-- handed as it is: called with the index, it would be set to it.
	From: (index: number) -> Vector2,
	To: () -> Vector2,
	-- Each landing: whether it was the last, and how many are in.
	OnLanded: ((isLast: boolean, count: number) -> ())?,
	-- Something other than Gems: its picture, each piece's tint, its longer side in px and the way it is thrown
	-- (THROW_ANGLE's degrees; a function of one that changes from one flight to the next).
	Picture: string?,
	-- A picture a piece (each shard's type), in place of Picture.
	PictureOf: ((index: number) -> string)?,
	Color: ((index: number) -> Color3)?,
	Size: number?,
	-- How many times that size they fly at, for one worth more than the rest (1 unless given).
	Grow: (() -> number)?,
	ThrowAngle: (number | () -> number)?,
	-- Whether they fly at all, for a flight only some purchases have.
	IsOn: (() -> boolean)?,
}

local GemFlight = {}

-- How long from the Gems setting off to the last landing: the moment what they buy is shown.
GemFlight.THROW_ANGLE = Tune.THROW_ANGLE
GemFlight.SECONDS = (Tune.COUNT - 1) * Tune.STAGGER + Tune.FLIGHT

-- 0 to 1 for piece `index`, `salt` telling one use from another: the same throw for the same piece every time, so a
-- purchase reads the same twice.
function GemFlight.Scatter(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

local function bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: number): Vector2
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

-- The pieces, to put in a frame whose px From and To are in.
function GemFlight.Build(spec: TSpec): { ImageLabel }
	local onLanded = spec.OnLanded
	if onLanded then
		local landed = derive(function(): number
			local since = spec.Now() - spec.PaidAt() - Tune.FLIGHT
			if since < 0 then return 0 end
			return math.min(Tune.COUNT, math.floor(since / Tune.STAGGER) + 1)
		end)
		-- All landed before any flight, so mounting the screen sounds nothing.
		local lastLanded = Tune.COUNT
		vide.effect(function()
			local count = landed()
			vide.untrack(function()
				if count > lastLanded then onLanded(count == Tune.COUNT, count) end
				lastLanded = count
			end)
		end)
	end

	local isOn = spec.IsOn
	local picture = spec.Picture or EIcons.Gem
	local pictureOf = spec.PictureOf
	local color = spec.Color
	local grow = spec.Grow
	local givenAngle = spec.ThrowAngle or Tune.THROW_ANGLE
	local throwAngle = if type(givenAngle) == "function"
		then givenAngle
		else function(): number
			return givenAngle
		end
	local pieces = table.create(Tune.COUNT)
	for index = 1, Tune.COUNT do
		local fan = (GemFlight.Scatter(index, 1) - 0.5) * Tune.FAN
		local reach = Tune.THROW_MIN + (Tune.THROW_MAX - Tune.THROW_MIN) * GemFlight.Scatter(index, 2)
		local bend = (Tune.BEND_MIN + (Tune.BEND_MAX - Tune.BEND_MIN) * GemFlight.Scatter(index, 3))
			* (if index % 2 == 0 then 1 else -1)
		local t = derive(function(): number
			if isOn and not isOn() then return 0 end
			return Progress(spec.Now(), spec.PaidAt(), Tune.FLIGHT, Tune.STAGGER * (index - 1))
		end)

		pieces[index] = Components.Picture(
			if pictureOf
				then function(): string
					return pictureOf(index)
				end
				else picture,
			{
				Name = `{picture}{index}`,
				ImageColor3 = if color
					then function(): Color3
						return color(index)
					end
					else nil,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local progress = t()
					local from, to = spec.From(index), spec.To()
					local trip = to - from
					local side = Vector2.new(-trip.Y, trip.X) * bend
					local angle = math.rad(throwAngle() + fan)
					local throw = Vector2.new(math.cos(angle), -math.sin(angle)) * reach
					local along = Tune.LINEAR * progress + (1 - Tune.LINEAR) * progress * progress
					local at = bezier(from, from + throw, to + side - trip * 0.15, to, along)
					return UDim2.fromOffset(at.X, at.Y)
				end,
				Size = Components.PictureBox(spec.Size or Tune.GEM),
				ImageTransparency = function()
					local progress = t()
					local appear = math.clamp(progress / Tune.FADE_IN, 0, 1)
					local vanish = math.clamp((1 - progress) / Tune.FADE_OUT, 0, 1)
					return 1 - math.min(appear, vanish)
				end,
				Visible = function()
					local progress = t()
					return progress > 0 and progress < 1
				end,
				ZIndex = 20,
				create("UIScale")({
					Scale = function()
						return (1 - 0.45 * t()) * (if grow then grow() else 1)
					end,
				}),
			}
		)
	end

	return pieces
end

return GemFlight
