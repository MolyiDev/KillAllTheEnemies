--!nonstrict
-- The shards GOOBER throws out of his mouth: which there are, when each lands, and one of them drawn on its way to its
-- card. Every time is in seconds since the guide began.
local StarterPlayer = game:GetService("StarterPlayer")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Parts = require(script.Parent.Parent.Parts)
local Trail = require(script.Parent.Parent.Trail)

local Progress = Motion.Progress

local Tune = table.freeze({
	-- From the throw to the first landing, and from that to the last.
	FIRST_LANDS = 0.74,
	LANDINGS = 1.25,
	-- How fast the air stops the throw.
	DRAG = 7,
})

export type TGift = {
	Id: number,
	ThrownAt: number,
	-- Thrown out until it hangs, then pulled into its card.
	HangAt: number,
	LandAt: number,
	Out: Vector2,
	Reach: number,
	Bend: number,
	Spin: number,
	Carry: number,
	Side: number,
}

local Gift = {}

-- `shardIds`' shards to the last one a brew takes, thrown all at once at `thrownAt`, hung, then in one by one in a shuffled
-- order, faster and faster. The same every time: a picture, not a roll.
function Gift.Plan(shardIds: { number }, thrownAt: number): { TGift }
	local random = Random.new(12)
	local ids = {}
	for _, shardId in shardIds do
		for _ = 1, Parts.Shard(shardId).Cost do
			table.insert(ids, shardId)
		end
	end
	local count = #ids
	for index = count, 2, -1 do
		local other = random:NextInteger(1, index)
		ids[index], ids[other] = ids[other], ids[index]
	end

	local last = math.max(count - 1, 1)
	local gifts: { TGift } = table.create(count)
	for index, shardId in ids do
		local angle = -math.pi * 0.98 + math.pi * 1.28 * ((index * 5) % count) / last + random:NextNumber(-0.1, 0.1)
		local out = Vector2.new(math.cos(angle), math.sin(angle))
		local reach = random:NextNumber(230, 420)
		local landAt = thrownAt + Tune.FIRST_LANDS + Tune.LANDINGS * ((index - 1) / last) ^ 0.8
		gifts[index] = {
			Id = shardId,
			ThrownAt = thrownAt,
			HangAt = math.min(thrownAt + random:NextNumber(0.3, 0.46), landAt - 0.36),
			LandAt = landAt,
			Out = out,
			Reach = reach,
			Bend = random:NextNumber(0.16, 0.34) * (if out.X >= 0 then 1 else -1),
			Spin = random:NextNumber(-260, 260),
			Carry = random:NextNumber(100, 190),
			Side = random:NextNumber(62, 80),
		}
	end

	return gifts
end

local function thrown(gift: TGift, t: number, mouth: Vector2): Vector2
	return mouth + gift.Out * gift.Reach * (1 - math.exp(-Tune.DRAG * (t - gift.ThrownAt)))
end

-- Where `gift` is at `t` between the mouth and its card's middle, nil while it is not in the air.
local function placeAt(gift: TGift, t: number, mouth: Vector2, card: Vector2): Vector2?
	if t < gift.ThrownAt or t >= gift.LandAt then return nil end
	if t < gift.HangAt then return thrown(gift, t, mouth) end
	local hang = thrown(gift, gift.HangAt, mouth)
	local trip = card - hang
	local share = (t - gift.HangAt) / (gift.LandAt - gift.HangAt)
	local bend = card - trip * 0.35 + Vector2.new(-trip.Y, trip.X) * gift.Bend
	return Motion.Curve(hang, hang + gift.Out * gift.Carry, bend, card, share * share)
end

function Gift.Build(gift: TGift, since: () -> number, mouth: Vector2, card: () -> Vector2): { Instance }
	local kind = Parts.Shard(gift.Id)
	return Trail.Build({
		Since = since,
		Picture = kind.Icon,
		Color = kind.Color,
		At = function(t: number): Vector2?
			return placeAt(gift, t, mouth, card())
		end,
		Size = function(t: number): number
			local born = Motion.OutBack(Progress(t, gift.ThrownAt, 0.1))
			local home = Progress(t, gift.HangAt, gift.LandAt - gift.HangAt)
			return math.max(gift.Side * born * (1 - 0.3 * home * home), 1)
		end,
		Turn = function(t: number): number
			return gift.Spin * math.exp(-2.4 * math.max(t - gift.ThrownAt, 0))
		end,
		ZIndex = 10,
	})
end

return Gift
