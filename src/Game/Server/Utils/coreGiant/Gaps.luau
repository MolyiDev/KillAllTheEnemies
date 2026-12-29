-- Where a ring of the Molten Giant's Meltdown leaves its two gaps: a gap says the floor in it is safe, so the middle of each is dry floor all the
-- way out, whatever the map's own lava has taken, and everybody round him has the time to one of the two.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local Escape = require(script.Parent.Escape)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Gaps = {}

local RINGS = GiantCore.Molten.Rings

local Tune = table.freeze({
	-- Turns round him looked at, in degrees, and how many of them a step.
	STEP = 5,
	A_STEP = 4,
	-- The middle of a gap: from so far out to the ring's reach, every so many studs, so far to either side. Floor all the way at least to FLOOR.
	FROM = 20,
	EVERY = 2.5,
	WIDE = 3,
	FLOOR = 45,
	-- The two are this far apart at least, in degrees.
	APART = 90,
	-- A player starts this long after the mark, runs so fast (studs a second), comes so far into the gap (degrees), and has so long to spare.
	STARTS = 0.3,
	SPEED = 22,
	INSIDE = 4,
	SPARE = 0.4,
	-- On platforms more: whoever is over a gap as it shows lands first.
	PLATFORM_SPARE = 0.8,
	-- From a ring gone by them to their first step to the next one's gap, which they have seen by then.
	TURNS = 0.1,
	-- A degree off where the last ring's gaps lead costs this many off facing each other.
	OFF_COST = 1.5,
})

export type TGaps = {
	-- The next turn to look at, and those whose middle is dry; whether two of them make a ring.
	Next: number,
	Dry: { number },
	HasPair: boolean,
}

function Gaps.New(): TGaps
	return { Next = 0, Dry = {}, HasPair = false }
end

local function isDry(giant: Types.TGiant, field: Types.TField?, degrees: number): boolean
	if not field then return true end
	local yaw, root = math.rad(degrees), giant.Root
	local out, aside = vector.create(math.sin(yaw), 0, math.cos(yaw)), vector.create(math.cos(yaw), 0, -math.sin(yaw))
	for far = Tune.FROM, RINGS.Far, Tune.EVERY do
		for side = -1, 1 do
			local at = root + out * far + aside * (side * Tune.WIDE)
			local dry, floor = field.DryFor(at.x, at.z, root.y)
			if dry < math.huge then return false end
			if far <= Tune.FLOOR and not (floor and Watch.IsLevel(root, vector.create(at.x, floor, at.z))) then
				return false
			end
		end
	end

	return true
end

-- A few turns looked at, till all are: his ground is done changing before he comes.
function Gaps.Step(gaps: TGaps, giant: Types.TGiant, field: Types.TField?)
	for _ = 1, Tune.A_STEP do
		if gaps.Next >= 360 then return end
		if isDry(giant, field, gaps.Next) then
			for _, other in gaps.Dry do
				if math.abs(Watch.Off(gaps.Next, other)) >= Tune.APART then gaps.HasPair = true end
			end
			table.insert(gaps.Dry, gaps.Next)
		end
		gaps.Next += Tune.STEP
	end
end

-- The two for a ring that leaves the pool's edge in `seconds`, the first of them as near `wants` (degrees) as can be; nil when there are none
-- that everybody it would strike has the time to.
function Gaps.Pick(
	gaps: TGaps,
	giant: Types.TGiant,
	field: Types.TField?,
	wants: number,
	seconds: number
): (number?, number?)
	while gaps.Next < 360 do
		Gaps.Step(gaps, giant, field)
	end
	local dry, root = gaps.Dry, giant.Root
	-- Who has to move for it: seconds each has over what he needs to each turn's gap.
	local spares: { { number } } = {}
	for _, watched in giant.Watch.List do
		local degrees, out = Watch.Round(root, watched.Feet)
		if out > RINGS.Far or not Watch.IsLevel(root, watched.Feet) then continue end
		local has = seconds + math.max(out - GiantCore.POOL_RADIUS, 0) / RINGS.Speed - Tune.STARTS
		local past = has - (RINGS.Far - out) / Tune.SPEED
		local spare = table.create(#dry, past)
		for index, turn in dry do
			local round = math.max(math.abs(Watch.Off(turn, degrees)) - (RINGS.Gap - Tune.INSIDE), 0)
			local far = 2 * out * math.sin(math.rad(round / 2))
			spare[index] = math.max(past, has - far / Tune.SPEED)
		end
		table.insert(spares, spare)
	end

	local best: number, first: number?, second: number? = math.huge, nil, nil
	for index, one in dry do
		local off = math.abs(Watch.Off(one, wants)) * Tune.OFF_COST
		if off >= best then continue end
		for at, other in dry do
			local apart = math.abs(Watch.Off(one, other))
			local cost = off + 180 - apart
			if apart < Tune.APART or cost >= best then continue end
			local isFair = true
			for _, spare in spares do
				if math.max(spare[index], spare[at]) >= Tune.SPARE then continue end
				isFair = false
				break
			end
			if isFair then
				best, first, second = cost, one, other
			end
		end
	end

	return first, second
end

-- The same on platforms: a gap is as good as the floor in it that each can jump to in time (Escape). `isAfter`: the ring before it
-- leaves now, and they stay in its gap until it has gone by.
function Gaps.PickOnPlatforms(
	giant: Types.TGiant,
	now: number,
	wants: number,
	seconds: number,
	isAfter: boolean
): (number?, number?)
	local function runs(out: number): number
		return math.max(out - GiantCore.POOL_RADIUS, 0) / RINGS.Speed
	end
	local spares = Escape.Gaps(
		giant,
		now,
		RINGS.Gap,
		function(out)
			return seconds + runs(out)
		end,
		nil,
		if isAfter
			then function(out)
				return runs(out + RINGS.Deep) + Tune.TURNS
			end
			else nil
	)
	if not spares then return nil, nil end
	local best: number, first: number?, second: number? = math.huge, nil, nil
	for one = 0, 360 - Tune.STEP, Tune.STEP do
		local off = math.abs(Watch.Off(one, wants)) * Tune.OFF_COST
		if off >= best then continue end
		for other = 0, 360 - Tune.STEP, Tune.STEP do
			local apart = math.abs(Watch.Off(one, other))
			local cost = off + 180 - apart
			if apart < Tune.APART or cost >= best then continue end
			local isFair = true
			for _, spare in spares do
				if math.max(spare[Escape.TurnOf(one)], spare[Escape.TurnOf(other)]) >= Tune.PLATFORM_SPARE then
					continue
				end
				isFair = false
				break
			end
			if isFair then
				best, first, second = cost, one, other
			end
		end
	end

	return first, second
end

return Gaps
