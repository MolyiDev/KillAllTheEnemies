-- On platforms, beside a blow of his at one of a squad: his lava comes up under others of them in the same breath, so that more of
-- them is more of him. Each has its own warning and is laid only where everybody still gets out of it and of the blow it is beside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local Blows = require(script.Parent.Blows)
local Escape = require(script.Parent.Escape)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Geysers = {}

-- What one takes beside a blow of his own, where it comes up while he turns, drinks or is down: many small mistakes, never one.
Geysers.LESS = 0.25
-- One that follows a blow of his.
Geysers.AFTER = 0.5
-- Their way out is asked for with so many seconds fewer than they give: they come often, and under somebody on a small platform too.
Geysers.SPARES = 0.3
-- How long ahead one is told that no blow of his sets the time of.
Geysers.WARNS = 1.5

local FLAT = vector.create(1, 0, 1)

-- Where one is tried for somebody: where they will be, then so far to a side, where it leaves them a way out on a small platform.
Geysers.Places = table.freeze({
	vector.zero,
	vector.create(4, 0, 0),
	vector.create(-4, 0, 0),
	vector.create(0, 0, 4),
	vector.create(0, 0, -4),
	vector.create(6, 0, 0),
	vector.create(-6, 0, 0),
	vector.create(0, 0, 6),
	vector.create(0, 0, -6),
})

local Tune = table.freeze({
	RADIUS = 7,
	-- Clear floor between two of them.
	APART = 5,
	-- Those that follow a blow: so far apart in time that the way out of one is never the next (giant.luau's rule for two circles).
	EVERY = 1.6,
	-- One after a blow is over before his next is told.
	WARNS_AFTER = 1.25,
})

-- Of each giant, those still to come up, and when.
local coming: { [Types.TGiant]: { { At: vector, LandsAt: number } } } = setmetatable({}, { __mode = "k" }) :: any

-- Up to `many` of them, `seconds` from now, under whoever has gone longest without a blow of those not in `laidAt` (whom the blow is
-- laid at). `isStruck`: where that blow strikes.
function Geysers.Lay(
	tools: Types.TTools,
	body: Types.TBody,
	giant: Types.TGiant,
	now: number,
	many: number,
	seconds: number,
	laidAt: { [any]: boolean },
	isStruck: (at: vector) -> boolean,
	share: number?
)
	if many == 0 or not Escape.IsOn() then return end
	local circles: { Blows.TCircle } = {}
	-- None beside one that comes up at nearly the same time, nor a way out into it.
	local near: { { At: vector, LandsAt: number } } = {}
	local before = coming[giant]
	if before then
		for _, other in before do
			if other.LandsAt > now + seconds - Tune.EVERY then table.insert(near, other) end
		end
	end
	coming[giant] = near
	local function isShut(at: vector): boolean
		if isStruck(at) then return true end
		for _, one in near do
			if vector.magnitude((at - one.At) * FLAT) < Tune.RADIUS then return true end
		end
		return false
	end
	-- On a floor, and clear of every other.
	local function isFree(at: vector): boolean
		if math.abs(tools.FloorAt(at.x, at.z, at.y) - at.y) > 0.5 then return false end
		for _, other in near do
			if vector.magnitude((other.At - at) * FLAT) < 2 * Tune.RADIUS + Tune.APART then return false end
		end
		return true
	end
	local order = table.clone(giant.Watch.List)
	table.sort(order, function(a, b)
		return a.LaidAt < b.LaidAt
	end)
	local whom: { [any]: boolean } = {}
	for _, watched in order do
		if #circles >= many then break end
		if laidAt[watched.Entity] or whom[watched.Entity] then continue end
		local ahead = Watch.Ahead(tools, watched, now, seconds)
		for _, aside in Geysers.Places do
			local at = ahead + aside
			if not isFree(at) then continue end
			table.insert(near, { At = at, LandsAt = now + seconds })
			if Escape.IsFair(giant, now, isShut, seconds - Geysers.SPARES) then
				whom[watched.Entity] = true
				table.insert(circles, { At = at, Radius = Tune.RADIUS })
				break
			end
			table.remove(near)
		end
	end
	if #circles == 0 then return end
	local how: Blows.TBlow = {
		Share = if share then Blows.ShareOf(body) * share else nil,
		Shared = Escape.Stuck(giant, now, isShut, seconds),
	}
	for _, circle in circles do
		Blows.Circle(body, circle.At, circle.Radius, seconds, how)
		tools.FireMove(body, EBossMoves.GiantWell, 0, giant.Root, circle.At, seconds, circle.Radius)
	end
	tools.Schedule(body, now + seconds, function()
		Watch.Lands(giant.Watch, now + seconds, function(watched)
			return Blows.IsInCircles(watched.Feet, circles)
		end, whom)
	end)
end

local function isNowhere(): boolean
	return false
end

-- `times` in a row from `now` his lava comes up under `many` of them where they went, while he rests after a blow whose own lava lies.
function Geysers.After(
	tools: Types.TTools,
	body: Types.TBody,
	giant: Types.TGiant,
	now: number,
	many: number,
	times: number,
	share: number?,
	warns: number?
)
	if not Escape.IsOn() then return end
	local seconds = warns or Tune.WARNS_AFTER
	for index = 1, times do
		local at = now + (index - 1) * Tune.EVERY
		tools.Schedule(body, at, function()
			Geysers.Lay(tools, body, giant, at, many, seconds, {}, isNowhere, share or Geysers.AFTER)
		end)
	end
end

-- The same for the `seconds` in which he has no blow of his own on the floor (he turns, drinks, is down), the last one over by then.
function Geysers.Through(
	tools: Types.TTools,
	body: Types.TBody,
	giant: Types.TGiant,
	now: number,
	many: number,
	seconds: number
)
	local times = (seconds - Geysers.WARNS) // Tune.EVERY + 1
	Geysers.After(tools, body, giant, now, many, times, Geysers.LESS, Geysers.WARNS)
end

return Geysers
