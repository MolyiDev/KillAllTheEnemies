-- When everything an opening plays falls (Types.TOpening), off the box's own beats (boxTimes) and the reveal's
-- (UI/Reveal): worked out as the answer comes, and again when SKIP cuts it short. What is out already keeps its time,
-- so working it out again moves nothing that is on the screen.
local StarterPlayer = game:GetService("StarterPlayer")
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local Types = require(script.Parent.Types)
local boxTimes = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxTimes)

local Plan = {}

-- GemFlight's own: how many a prize pays back in, how long each flies, how long after the one before it.
Plan.GEM_COUNT = 8
local GEM_FLIGHT, GEM_STAGGER = 0.45, 0.03

local Tune = table.freeze({
	-- An owned one's reveal is shorter than a new one's by this, once it has been read for READ.
	OWNED_SKIP = 0.85,
	READ = 0.9,
	-- How much longer than Reveal's own hold the Mythic's three pieces stay.
	SET_HOLD = 1.6,
	-- With AUTO SKIP on everything is over this long after it is out.
	SKIPPED = 0.32,
	-- The panels come back this long after it is all over: a broken one's Gems land first.
	BACK = 0.05,
	BACK_BROKEN = 0.5,
	-- A card dealt lands this long after it is out.
	DEALT = 0.36,
})
Plan.SET_HOLD = Tune.SET_HOLD
Plan.DEALT = Tune.DEALT

-- The place of each rarity on the way up: the order the prizes come out in.
local RANK: { [string]: number } = {}
for index, rarity in boxTimes.CLIMB do
	RANK[rarity] = index
end

-- `draws` as they come out: the commonest first, the best last, a new one after an owned one of its rarity.
function Plan.Order(draws: { Types.TDraw }): { Types.TDraw }
	local places: { [Types.TDraw]: number } = {}
	for index, draw in draws do
		places[draw] = index
	end
	table.sort(draws, function(a: Types.TDraw, b: Types.TDraw): boolean
		local rankA, rankB = RANK[a.Item.Rarity], RANK[b.Item.Rarity]
		if rankA ~= rankB then return rankA < rankB end
		if a.IsNew ~= b.IsNew then return b.IsNew end
		return places[a] < places[b]
	end)
	return draws
end

-- When the Gems of its `index`th prize set off, one owned already.
function Plan.PaysAt(opening: Types.TOpening, index: number): number
	if not opening.IsDealt then return opening.HomeAt + 0.08 end
	return opening.DoneAt + (if opening.IsSkipped then 0.12 else 0.3) + 0.03 * index
end

-- Fills in `opening`'s times: `fed`, how many snacks the box is fed (0: Gems).
function Plan.Fill(opening: Types.TOpening, fed: number)
	local draws = opening.Draws
	local best = draws[#draws]
	local rarity = best.Item.Rarity
	local rarities = table.create(#draws)
	for index, draw in draws do
		rarities[index] = draw.Item.Rarity
	end

	local isDealt = #draws > 1 or opening.IsSkipped
	local beats = if isDealt then boxTimes.OfMany(rarities, opening.IsSkipped) else boxTimes.Of(rarity)
	beats = boxTimes.Fed(beats, fed, opening.IsSkipped)
	if opening.CutAt then beats = boxTimes.Cut(beats, opening.CutAt) end

	local isSet = rarity == "Mythic" and best.IsNew and not opening.IsSkipped
	local isBroken = not isDealt and not best.IsNew
	local times = Reveal.Times(beats.OutAt, rarity)
	local homeAt, endAt = times.HomeAt, times.EndAt
	if isSet then
		homeAt += Tune.SET_HOLD
		endAt += Tune.SET_HOLD
	end
	-- Read already, or pressed away: the reveal's clock jumps to where it would set off home.
	local skip = if isBroken then Tune.OWNED_SKIP else 0
	local skipFrom = times.ArriveAt + Tune.READ
	local readAt = opening.ReadAt
	if readAt and readAt < homeAt - skip then
		skip = homeAt - readAt
		skipFrom = readAt
	end
	homeAt -= skip
	endAt -= skip

	opening.Best = best
	opening.Beats = beats
	opening.IsDealt = isDealt
	opening.IsSet = isSet
	opening.IsBroken = isBroken
	opening.HomeAt = homeAt
	opening.DoneAt = if opening.IsSkipped then beats.OutAt + Tune.SKIPPED elseif isBroken then homeAt + 0.05 else endAt
	opening.BackAt = opening.DoneAt + (if isBroken then Tune.BACK_BROKEN else Tune.BACK)
	opening.Skip = skip
	opening.SkipFrom = skipFrom
	opening.PaidAt = opening.DoneAt
	for index, draw in draws do
		if draw.Back == 0 then continue end
		local landedAt = Plan.PaysAt(opening, index) + GEM_FLIGHT + GEM_STAGGER * Plan.GEM_COUNT
		opening.PaidAt = math.max(opening.PaidAt, landedAt)
	end
end

-- How many of the Gems of its `index`th prize have landed by `t`.
function Plan.Landed(opening: Types.TOpening, index: number, t: number): number
	local since = t - Plan.PaysAt(opening, index) - GEM_FLIGHT
	return math.clamp(math.floor(since / GEM_STAGGER + 1e-3) + 1, 0, Plan.GEM_COUNT)
end

-- What has been paid back by `t`: each Gem its share as it lands, never before.
function Plan.PaidBack(opening: Types.TOpening, t: number): number
	local sum = 0
	for index, draw in opening.Draws do
		if draw.Back > 0 then
			sum += draw.Back * Plan.Landed(opening, index, t) / Plan.GEM_COUNT
		end
	end
	return math.round(sum)
end

return table.freeze(Plan)
