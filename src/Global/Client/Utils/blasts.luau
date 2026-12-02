-- The blasts this client drew a moment ago (a rocket's, gunFx), so what they kill is thrown away from them: the kill
-- reaches this client a round trip after its own blast, so a blast is kept for HOLD_SECONDS. A leaf: gunFx writes it,
-- EnemiesController reads it as a body falls.
local blasts = {}

local Tune = table.freeze({
	HOLD_SECONDS = 0.8,
	-- A body this many radii out of a blast's middle or more is not its.
	REACH = 1.15,
})

type TBlast = { At: Vector3, Radius: number, Until: number }

local recent: { TBlast } = {}

-- A blast of `radius` studs at `at`, now.
function blasts.Add(at: Vector3, radius: number)
	local now = os.clock()
	for index = #recent, 1, -1 do
		if recent[index].Until > now then continue end
		recent[index] = recent[#recent]
		recent[#recent] = nil
	end
	recent[#recent + 1] = { At = at, Radius = radius, Until = now + Tune.HOLD_SECONDS }
end

-- The nearest recent blast round `point`: its middle and how near `point` is to it (1 at its middle, 0 at its edge),
-- or nil.
function blasts.Near(point: Vector3): (Vector3?, number)
	if #recent == 0 then return nil, 0 end

	local now = os.clock()
	local best, closeness = nil, 0
	for _, blast in recent do
		if blast.Until <= now then continue end
		local share = 1 - (point - blast.At).Magnitude / (blast.Radius * Tune.REACH)
		if share > closeness then
			best, closeness = blast.At, share
		end
	end

	return best, closeness
end

return blasts
