-- How a machine with a drill for an engine comes and goes on a map with a rock roof (a cave: Workspace.Arena's Ceiling;
-- the pods' and GOOBER's Cave models, Models.md 132): straight down out of the rock over its place, and away down into
-- the floor, one drill always moving the way it points. Its height over the floor by the time left, worked out once a
-- coming (Plan): its point breaks through, its body grinds out after it in two shoves, it falls, its point bites the
-- floor and chews in until its foot slams down. Both ways' clocks are their owner's; what it throws is boreFx's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local bore = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- A roof is looked for from this far over the floor to this far up; where a roofed map has none over a place (a gap in
	-- it), it is taken to be at ROOF.
	LOOK_FROM = 4,
	LOOK_UP = 200,
	ROOF = 60,
	-- Under a roof too low for its body it still falls this far between the rock and the floor.
	LEAST_FALL = 5,
	-- Its body takes GRIND seconds to come out of the rock, leaving it at OUT_SPEED studs a second, then falls at PULL; its
	-- point in the floor, its foot is down BITE seconds later.
	GRIND = 1.05,
	OUT_SPEED = 26,
	PULL = 170,
	BITE = 0.34,
	-- Leaving, it shakes on its foot SPIN_UP seconds with its drill coming up to speed, then sinks its own height over
	-- SINK, its top this far under the floor at the end.
	SPIN_UP = 0.55,
	SINK = 1.7,
	PAST = 0.2,
	-- Down an open hole it goes on, out of sight, gaining this much a second each second.
	PLUNGE = 46,
})
bore.Tune = Tune

-- (time share, way share, slope): a cubic between each two, so its speed never jumps. Out of the rock: the point bursts
-- through, is held, gives, is held again and comes free (its last slope is OUT_SPEED's own, set by the plan).
local OUT = table.freeze({
	table.freeze({ 0, 0, 1.6 }),
	table.freeze({ 0.1, 0.1, 0.45 }),
	table.freeze({ 0.4, 0.27, 0.8 }),
	table.freeze({ 0.6, 0.5, 1.5 }),
	table.freeze({ 0.72, 0.6, 0.5 }),
})
-- Into the floor on arriving: caught at once, then chewed through to the slam.
local BITE = table.freeze({
	table.freeze({ 0.16, 0.4, 0.75 }),
	table.freeze({ 0.62, 0.68, 0.75 }),
	table.freeze({ 1, 1, 1.5 }),
})
-- Away: a first bite, held, then down faster and faster.
local AWAY = table.freeze({
	table.freeze({ 0, 0, 0 }),
	table.freeze({ 0.1, 0.07, 0.9 }),
	table.freeze({ 0.2, 0.12, 0.3 }),
	table.freeze({ 0.46, 0.33, 1.1 }),
	table.freeze({ 0.56, 0.41, 0.6 }),
	table.freeze({ 1, 1, 1.7 }),
})

type TKey = { number }

-- How a machine is built, over its foot: its drill's point under it and its top over it.
export type TBody = { Under: number, Top: number }

export type TPlan = {
	Body: TBody,
	-- The rock's underside over the floor, and that the body is drawn to come through (the same, but under a low roof).
	Roof: number,
	From: number,
	-- Seconds before it is down that its point breaks through, its top is clear and its point bites the floor.
	BreakAt: number,
	ClearAt: number,
	BiteAt: number,
	OutSlope: number,
	BiteSlope: number,
}

local function cubic(from: TKey, to: TKey, t: number): number
	local h = to[1] - from[1]
	local u = (t - from[1]) / h
	local v = 1 - u
	return (1 + 2 * u) * v * v * from[2] + u * v * v * h * from[3] + u * u * (3 - 2 * u) * to[2] - u * u * v * h * to[3]
end

-- `keys` at `t`, after `first` and before `last` where they have none of their own there.
local function along(keys: { TKey }, t: number, first: TKey?, last: TKey?): number
	local from = first
	for _, to in keys do
		if from and t < to[1] then return cubic(from, to, t) end
		from = to
	end
	if from and last then return cubic(from, last, math.min(t, 1)) end
	return if from then from[2] else 0
end

local function ceilingOf(): Instance?
	local arena = Workspace:FindFirstChild("Arena")
	return if arena then arena:FindFirstChild("Ceiling") else nil
end

-- Whether the map played has a rock roof: what falls out of the sky elsewhere drills in through it.
function bore.HasRoof(): boolean
	return ceilingOf() ~= nil
end

-- How far over the floor point `at` the rock's underside is and its colour, nil on a map with a sky.
function bore.RoofOver(at: Vector3): (number?, Color3?)
	local ceiling = ceilingOf()
	if not ceiling then return nil, nil end
	local result, distance = sightCast(at + UP * Tune.LOOK_FROM, UP * Tune.LOOK_UP)
	if not result or not result.Instance:IsDescendantOf(ceiling) then return Tune.ROOF, nil end
	return distance + Tune.LOOK_FROM, result.Instance.Color
end

-- The coming of `body` through a rock `roof` over the floor.
function bore.Plan(body: TBody, roof: number): TPlan
	local out = body.Under + body.Top
	local from = math.max(roof, out + Tune.LEAST_FALL)
	local fall = from - out
	local pull, speed = Tune.PULL, Tune.OUT_SPEED
	local bitten = math.sqrt(speed * speed + 2 * pull * fall)
	local seconds = (bitten - speed) / pull
	return {
		Body = body,
		Roof = roof,
		From = from,
		BreakAt = Tune.BITE + seconds + Tune.GRIND,
		ClearAt = Tune.BITE + seconds,
		BiteAt = Tune.BITE,
		OutSlope = speed * Tune.GRIND / out,
		-- Under three times the first stretch's own slope: more and the cubic would run past it and back.
		BiteSlope = math.min(bitten * Tune.BITE / body.Under, 3 * BITE[1][2] / BITE[1][1]),
	}
end

-- How far over the floor its foot is `left` seconds before it is down.
function bore.HeightAt(plan: TPlan, left: number): number
	if left <= 0 then return 0 end
	local body = plan.Body
	if left <= plan.BiteAt then
		local u = 1 - left / plan.BiteAt
		return body.Under * (1 - along(BITE, u, { 0, 0, plan.BiteSlope }))
	end
	local clear = plan.From - body.Top
	if left <= plan.ClearAt then
		local t = plan.ClearAt - left
		return clear - Tune.OUT_SPEED * t - 0.5 * Tune.PULL * t * t
	end
	local u = 1 - (left - plan.ClearAt) / Tune.GRIND
	local whole = plan.From + body.Under
	if u <= 0 then
		-- Still in the rock, on its way to it.
		return whole - u * 4
	end
	return whole - (whole - clear) * along(OUT, u, nil, { 1, 1, plan.OutSlope })
end

-- How far down into the floor its foot is `t` seconds after it was told to go, whether it is all under, and whether it is
-- gone from sight: at once, or `deep` studs down the open hole it leaves.
function bore.SunkAt(body: TBody, t: number, deep: number): (number, boolean, boolean)
	local u = math.clamp((t - Tune.SPIN_UP) / Tune.SINK, 0, 1)
	local whole = body.Top + Tune.PAST
	if u < 1 then return whole * along(AWAY, u), false, false end
	local since = t - Tune.SPIN_UP - Tune.SINK
	local speed = whole * AWAY[#AWAY][3] / Tune.SINK
	local on = math.min(speed * since + 0.5 * Tune.PLUNGE * since * since, deep)
	return whole + on, true, on >= deep
end

-- How hard its drill turns, 0 to 1: up to speed as it goes, or running down once it is in.
function bore.SpinUp(t: number): number
	local u = math.clamp(t / Tune.SPIN_UP, 0, 1)
	return u * u
end

return bore
