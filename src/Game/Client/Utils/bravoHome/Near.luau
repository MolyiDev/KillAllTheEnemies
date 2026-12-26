-- What Bravo's scenes out of their crystals share (bravoHome): bearings, keys that come to rest, and the one thing in
-- them that may know a player, a head turned to the nearest. Everything else is told from the crystals and the breaker
-- (bravoOut): whoever plays may be anywhere, running, or nowhere.
local Near = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	-- A player this near is looked at, as long as a neck finds them (radians off the way the body faces), turned to at
	-- a neck's pace.
	SEES = 60,
	NECK = 1.9,
	RATE = 10,
})

function Near.Yaw(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

function Near.Wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function Near.At(v: Vector3, y: number?): Vector3
	return Vector3.new(v.X, y or 0, v.Z)
end

-- For a body's Looks: to the nearest player standing, wherever they are and moving or not, or, with nobody there, to
-- `other`. From one to the next at a neck's pace, never round the back.
function Near.Nearest(other: Vector3)
	local aside: number?, up, last = nil, 0, 0
	return function(stage: any, actor: any): Vector3
		local body = actor.Body.Frame
		local eyes = body.Position + UP * 1.5
		local facing = Near.Yaw(body.LookVector)
		local best: Vector3?, least = nil, Tune.SEES
		for _, head in stage.Heads() do
			local far = (head - eyes).Magnitude
			if far < least and math.abs(Near.Wrap(Near.Yaw(head - eyes) - facing)) < Tune.NECK then
				best, least = head, far
			end
		end
		local to = (best or other) - eyes
		local wantAside = math.clamp(Near.Wrap(Near.Yaw(to) - facing), -Tune.NECK, Tune.NECK)
		local wantUp = math.atan2(to.Y, (to * FLAT).Magnitude)
		local dt = math.clamp(stage.Clock - last, 0, 0.1)
		last = stage.Clock
		local pull = 1 - math.exp(-Tune.RATE * dt)
		local now = if aside then aside + (wantAside - aside) * pull else wantAside
		up = if aside then up + (wantUp - up) * pull else wantUp
		aside = now
		local way = CFrame.Angles(0, facing + now, 0) * CFrame.Angles(up, 0, 0)
		return eyes + way.LookVector * math.max(to.Magnitude, 6)
	end
end

-- A curve carries its speed through a key, so what comes to rest at one runs on past it. Two keys alike rest here: the
-- first is met again `soon` seconds after it, the last as long before it.
local function rest(keys: { any }, soon: number): { any }
	local out = {}
	for i, key in keys do
		table.insert(out, key)
		local after = keys[i + 1]
		if not after or after[1] - key[1] < soon * 3 then continue end
		local a, b = key[2], after[2]
		local apart = if type(a) == "number" then math.abs(a - b) else (a - b).Magnitude
		if apart > 1e-3 then continue end
		table.insert(out, { key[1] + soon, a })
		table.insert(out, { after[1] - soon, a })
	end
	return out
end

function Near.Settle(cast: { [string]: any }): { [string]: any }
	for _, spec in cast do
		if spec.Way then spec.Way = rest(spec.Way, 0.1) end
		if spec.Lift then spec.Lift = rest(spec.Lift, 0.02) end
		if spec.Turn then spec.Turn = rest(spec.Turn, 0.08) end
	end
	return cast
end

return Near
