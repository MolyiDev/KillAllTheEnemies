--!nonstrict
-- A picture hung in the air: it rises and sinks, and tilts on a clock of its own, both from a standstill (UI/BurstCard's
-- icons, UI/Reveal's prize, the achievement's emblem).
--
-- It hangs from a point FAR px to its left that turns a hair. The engine draws a frame's Position in whole px (a tilted
-- picture's too), so a slow rise written to Position ticks px by px; a rotation is drawn in fractions of one, and this
-- glides (measured in Studio, 2026-12-23). It has to be tilted a little for that: a level picture snaps again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

local create = vide.create
local derive = vide.derive

local FAR = 400

export type THang = {
	-- The picture's middle (it may fly) and its side, px.
	At: Vector2 | () -> Vector2,
	Side: number,
	-- Seconds since it began to hang: under 0, or never (an infinity), it is at rest.
	Since: () -> number,
	-- How high it goes (px) and the seconds of one round; how far it tilts each way (degrees), the seconds of its own
	-- round, and over how many it grows to that.
	Rise: number,
	RiseSeconds: number,
	Tilt: number,
	TiltSeconds: number,
	TiltIn: number,
	-- Turned this much all along (degrees; nil: level).
	Lean: number?,
	-- How much of the hanging there is, 0 to 1 (nil: all of it): it eases off as the thing leaves.
	Share: (() -> number)?,
	ZIndex: number,
	-- The picture's own frame's name.
	Name: string,
}

local Hang = {}

function Hang.Build(spec: THang, pieces: any): Frame
	local at, side = spec.At, spec.Side
	local function since(): number
		local t = spec.Since()
		return if t > 0 and t < 1e5 then t else 0
	end
	local function share(): number
		return if spec.Share then spec.Share() else 1
	end
	local turned = derive(function(): number
		local round = 2 * math.pi * since() / spec.RiseSeconds
		return -math.deg(share() * spec.Rise * (1 - math.cos(round)) / 2 / FAR)
	end)
	local tilt = derive(function(): number
		local t = since()
		local grown = math.min(t / spec.TiltIn, 1)
		return share() * spec.Tilt * grown * grown * (3 - 2 * grown) * math.sin(2 * math.pi * t / spec.TiltSeconds)
	end)
	local lean = spec.Lean or 0

	return create("Frame")({
		Name = "Hang",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local middle = if type(at) == "function" then at() else at
			return UDim2.fromOffset(middle.X - FAR, middle.Y)
		end,
		Size = UDim2.fromOffset(2 * FAR, 2),
		BackgroundTransparency = 1,
		Rotation = turned,
		ZIndex = spec.ZIndex,
		create("Frame")({
			Name = spec.Name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(side, side),
			BackgroundTransparency = 1,
			Rotation = function()
				return lean + tilt() - turned()
			end,
			pieces,
		}),
	})
end

return Hang
