--!nonstrict
-- What a press gives, flying out of the details' picture into each player's row (UI.md 5j), or what it takes flying back
-- out of the row: thrown out, then pulled in on a bend of its own, shrinking as it arrives. A fixed pool the controller fires from (AdminController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Parent.Components)
local Motion = require(script.Parent.Parent.Motion)
local Details = require(script.Parent.Details)
local Players = require(script.Parent.Players)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Progress = Motion.Progress

local Tune = table.freeze({
	SECONDS = 0.55,
	SIZE = 62,
	-- Thrown this far out of the picture first, in px, over a fan (degrees either side of straight left).
	THROW = 170,
	FAN = 150,
	-- The bend of the pull home, as a share of the trip.
	BEND_MIN = 0.12,
	BEND_MAX = 0.34,
	LINEAR = 0.35,
	FADE_IN = 0.1,
	FADE_OUT = 0.1,
	-- It is this share of its size as it lands.
	LANDED = 0.5,
})

local Flights = {}

Flights.SECONDS = Tune.SECONDS

-- The same for the same piece each time.
local function scatter(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

local function bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: number): Vector2
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

local function piece(state: Types.TAdminState, flight: Types.TFlight): ImageLabel
	-- One never thrown reads no clock, so the pool costs nothing until it is used.
	local t = derive(function(): number
		local at = flight.At()
		return if at == -math.huge then 1 else Progress(state.Now(), at, Tune.SECONDS)
	end)
	local isFlying = derive(function(): boolean
		return t() > 0 and t() < 1
	end)
	-- The trip, worked out as it sets off: the list may scroll under it, and a piece never turns in the air.
	local trip = derive(function()
		if flight.At() == -math.huge then return nil end
		return vide.untrack(function()
			local index = flight.Index()
			local from, to = Details.PictureAt(state), Players.RowAt(state, flight.To())
			local isBack = flight.IsBack()
			if isBack then
				from, to = to, from
			end
			local angle = math.rad((if isBack then 0 else 180) + (scatter(index, 1) - 0.5) * Tune.FAN)
			local throw = Vector2.new(math.cos(angle), math.sin(angle)) * Tune.THROW
			local along = to - from
			local bend = (Tune.BEND_MIN + (Tune.BEND_MAX - Tune.BEND_MIN) * scatter(index, 2))
				* (if index % 2 == 0 then 1 else -1)
			return {
				From = from,
				Out = from + throw,
				In = to - along * 0.2 + Vector2.new(-along.Y, along.X) * bend,
				To = to,
			}
		end)
	end)

	return Components.Picture(flight.Icon, {
		Name = "Flight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local path = trip()
			if not path then return UDim2.new() end
			local progress = t()
			local along = Tune.LINEAR * progress + (1 - Tune.LINEAR) * progress * progress
			local at = bezier(path.From, path.Out, path.In, path.To, along)
			return UDim2.fromOffset(at.X, at.Y)
		end,
		Size = Components.PictureBox(Tune.SIZE),
		ImageColor3 = flight.Tint,
		Visible = isFlying,
		ImageTransparency = function()
			local progress = t()
			return 1 - math.min(progress / Tune.FADE_IN, (1 - progress) / Tune.FADE_OUT, 1)
		end,
		ZIndex = 12,
		create("UIScale")({
			Scale = function()
				local progress = t()
				return Motion.OutBack(math.min(progress / 0.16, 1))
					* Motion.Lerp(1, Tune.LANDED, math.clamp((progress - 0.55) / 0.45, 0, 1))
			end,
		}),
	})
end

function Flights.Build(state: Types.TAdminState): { ImageLabel }
	local pieces = table.create(#state.Flights)
	for index, flight in state.Flights do
		pieces[index] = piece(state, flight)
	end

	return pieces
end

return Flights
