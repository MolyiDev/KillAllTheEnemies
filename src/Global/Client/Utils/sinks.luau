-- Where bodies are being pulled under the floor this moment (the Grasp of the Grave's palm, graspFx), so what dies
-- there goes down into the floor instead of falling over: the kill reaches this client about when its own blow
-- lands, so a spot is kept for HOLD_SECONDS. A leaf: the effects write it, the place's bodies read it as one dies.
local sinks = {}

local Tune = table.freeze({
	HOLD_SECONDS = 0.9,
})

-- How a pulled body goes: it stands DELAY seconds as it died, then goes under at SPEED studs a second.
sinks.DELAY = 0.06
sinks.SPEED = 17

type TSink = { At: Vector3, Radius: number, Until: number }

local recent: { TSink } = {}

-- Bodies that die within `radius` of `at` across the floor, from now for `seconds` and a moment over, are pulled under.
function sinks.Add(at: Vector3, radius: number, seconds: number)
	local now = os.clock()
	for index = #recent, 1, -1 do
		if recent[index].Until > now then continue end
		recent[index] = recent[#recent]
		recent[#recent] = nil
	end
	recent[#recent + 1] = { At = at, Radius = radius, Until = now + seconds + Tune.HOLD_SECONDS }
end

-- Whether a body dying at `point` is pulled under.
function sinks.Near(point: Vector3): boolean
	if #recent == 0 then return false end
	local now = os.clock()
	for _, sink in recent do
		if sink.Until <= now then continue end
		local dx, dz = point.X - sink.At.X, point.Z - sink.At.Z
		if dx * dx + dz * dz <= sink.Radius * sink.Radius then return true end
	end
	return false
end

return sinks
