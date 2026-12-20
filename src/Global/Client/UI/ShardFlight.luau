--!nonstrict
-- The shards a weapon's or an ability's last levels ask for, beside the Gems (GemFlight): out of their cells in the cost
-- block and up into the star the level lights, each landing on a Gem's landing so the two are counted as one run. The
-- star is struck by the last and bursts: a ring of their shards thrown off it, slowing and going out. Each piece is
-- its type's own picture (TShard.Icon), never a tint.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local GemFlight = require(script.Parent.GemFlight)
local Motion = require(script.Parent.Motion)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local derive = vide.derive
local scatter = GemFlight.Scatter

local Tune = table.freeze({
	SIZE = 32,
	-- Thrown straight up out of their cell (GemFlight's degrees).
	THROW_ANGLE = 90,
	-- The burst: how many, how long they last, how far they reach (px, the least and the most) and how hard the air
	-- holds them (half their reach in ln(2) / DRAG of it).
	BURST = 12,
	BURST_SECONDS = 0.7,
	REACH_MIN = 46,
	REACH_MAX = 92,
	DRAG = 5,
	BURST_SIZE = 26,
	-- Born past the star's edge, and out of sight over the last of their life.
	BURST_FROM = 22,
	BURST_OUT = 0.45,
	TURN = 120,
})

export type TSpec = {
	-- The screen's clock and the moment the level's Gems and shards set off.
	Now: () -> number,
	PaidAt: () -> number,
	-- What the level asked for, nil for one Gems alone buy: nothing flies.
	Costs: () -> { ShardsCore.TCost }?,
	-- The middle of cost `index`'s shard in the cost block, and the star, in the px of the frame the pieces are put in.
	From: (index: number) -> Vector2,
	To: () -> Vector2,
}

local ShardFlight = {}

function ShardFlight.Build(spec: TSpec): { ImageLabel }
	-- The types in turn, so each lands as often as the other.
	local function typeOf(index: number): number
		local costs = spec.Costs()
		return if costs then (index - 1) % #costs + 1 else 1
	end
	local function pictureOf(index: number): string
		local costs = spec.Costs()
		return if costs then costs[typeOf(index)].Shard.Icon else EIcons.Shard
	end
	local isOn = derive(function(): boolean
		return spec.Costs() ~= nil
	end)

	local pieces = GemFlight.Build({
		Now = spec.Now,
		PaidAt = spec.PaidAt,
		From = function(index: number): Vector2
			return spec.From(typeOf(index))
		end,
		To = spec.To,
		PictureOf = pictureOf,
		Size = Tune.SIZE,
		ThrowAngle = Tune.THROW_ANGLE,
		IsOn = isOn,
	})
	local count = #pieces

	local burst = derive(function(): number
		if not isOn() then return 0 end
		return Motion.Progress(spec.Now(), spec.PaidAt() + GemFlight.SECONDS, Tune.BURST_SECONDS)
	end)
	local isBursting = derive(function(): boolean
		return burst() > 0 and burst() < 1
	end)
	-- How much of its reach and turn a piece has made: thrown fast, held by the air.
	local thrown = derive(function(): number
		return 1 - math.exp(-Tune.DRAG * burst())
	end)
	for index = 1, Tune.BURST do
		-- Evenly round the star, then jittered, so the ring has no gap and no pattern.
		local angle = (index + (scatter(index, 4) - 0.5) * 0.7) / Tune.BURST * 2 * math.pi
		local heading = Vector2.new(math.cos(angle), math.sin(angle))
		local reach = Motion.Lerp(Tune.REACH_MIN, Tune.REACH_MAX, scatter(index, 5))
		local turn = (scatter(index, 6) - 0.5) * 2 * Tune.TURN
		count += 1
		pieces[count] = Components.Picture(function(): string
			return pictureOf(index)
		end, {
			Name = `Burst{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local at = spec.To() + heading * (Tune.BURST_FROM + reach * thrown())
				return UDim2.fromOffset(at.X, at.Y)
			end,
			Size = Components.PictureBox(Tune.BURST_SIZE),
			Rotation = function()
				return turn * thrown()
			end,
			ImageTransparency = function()
				return 1 - math.clamp((1 - burst()) / Tune.BURST_OUT, 0, 1)
			end,
			Visible = isBursting,
			ZIndex = 19,
		})
	end

	return pieces
end

return ShardFlight
