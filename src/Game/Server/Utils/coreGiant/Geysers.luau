-- On platforms, beside a blow of his at one of a squad: his lava comes up under others of them in the same breath, so that more of
-- them is more of him. Each has its own warning and is laid only where everybody still gets out of it and of the blow it is beside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local Blows = require(script.Parent.Blows)
local Escape = require(script.Parent.Escape)
local Types = require(script.Parent.Types)
local Watch = require(script.Parent.Watch)

local Geysers = {}

local FLAT = vector.create(1, 0, 1)

local Tune = table.freeze({
	RADIUS = 7,
	-- Clear floor between two of them.
	APART = 5,
	-- Those that follow a blow: so far apart in time that the way out of one is never the next (giant.luau's rule for two circles), told
	-- as long ahead as a fist of the last two is.
	EVERY = 1.6,
	WARNS = 1.25,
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
	isStruck: (at: vector) -> boolean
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
	local order = table.clone(giant.Watch.List)
	table.sort(order, function(a, b)
		return a.LaidAt < b.LaidAt
	end)
	local whom: { [any]: boolean } = {}
	for _, watched in order do
		if #circles >= many then break end
		if laidAt[watched.Entity] or whom[watched.Entity] then continue end
		local at = Watch.Ahead(tools, watched, now, seconds)
		if math.abs(tools.FloorAt(at.x, at.z, at.y) - at.y) > 0.5 then continue end
		local isNear = false
		for _, other in near do
			isNear = isNear or vector.magnitude((other.At - at) * FLAT) < 2 * Tune.RADIUS + Tune.APART
		end
		if isNear then continue end
		table.insert(near, { At = at, LandsAt = now + seconds })
		if Escape.IsFair(giant, now, isShut, seconds) then
			whom[watched.Entity] = true
			table.insert(circles, { At = at, Radius = Tune.RADIUS })
		else
			table.remove(near)
		end
	end
	if #circles == 0 then return end
	local how: Blows.TBlow = { Shared = Escape.Stuck(giant, now, isShut, seconds) }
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

-- A blow of his has struck at `now` and its lava lies: `times` in a row his lava comes up under `many` of them where they went, while
-- he rests.
function Geysers.After(
	tools: Types.TTools,
	body: Types.TBody,
	giant: Types.TGiant,
	now: number,
	many: number,
	times: number
)
	if not Escape.IsOn() then return end
	for index = 1, times do
		local at = now + (index - 1) * Tune.EVERY
		tools.Schedule(body, at, function()
			Geysers.Lay(tools, body, giant, at, many, Tune.WARNS, {}, isNowhere)
		end)
	end
end

return Geysers
