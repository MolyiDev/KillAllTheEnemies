-- Where a target at `feet` running `run` (studs a second) and turning `turn` (radians a second) is `seconds` on: along the
-- arc they run, at most half a turn of it (a tighter circle than that is no way to read anybody's next step). What every
-- enemy leads its target by: enemiesUpdate keeps a copy of its own for its loop, to be changed with this one.
local function runAhead(feet: vector, run: vector, turn: number, seconds: number): vector
	local angle = math.clamp(turn * seconds, -math.pi, math.pi)
	if math.abs(angle) < 1e-3 then return feet + run * seconds end
	local radius = math.sqrt(run.x * run.x + run.z * run.z) * seconds / angle
	local yaw = math.atan2(run.x, run.z)
	local x = radius * (math.cos(yaw) - math.cos(yaw + angle))
	local z = radius * (math.sin(yaw + angle) - math.sin(yaw))
	return feet + vector.create(x, 0, z)
end

return runAhead
