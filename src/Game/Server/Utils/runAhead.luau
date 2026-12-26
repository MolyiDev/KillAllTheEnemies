-- Where a running target will be: what every enemy leads its target by, along the arc they run. A run is smoothed (over
-- SMOOTHING seconds, EnemyMovementService), so on a turn it points where they headed that long ago; led by it as it was,
-- everything aimed at a player running in circles landed 4 studs off them.
local runAhead = {}

runAhead.SMOOTHING = 0.35

-- The smoothed `run` (studs a second) of a target turning `turn` (radians a second), turned to where they head now.
function runAhead.CaughtUp(run: vector, turn: number): vector
	local angle = math.clamp(turn * runAhead.SMOOTHING, -math.pi / 2, math.pi / 2)
	local c, s = math.cos(angle), math.sin(angle)
	return vector.create(run.x * c + run.z * s, 0, run.z * c - run.x * s)
end

-- Where a target at `feet` is `seconds` on, by their smoothed `run` and `turn`: at most half a turn of their arc (a
-- tighter circle than that is no way to read anybody's next step). enemiesUpdate keeps a copy of the arc for its loop, to
-- be changed with this one.
function runAhead.Of(feet: vector, run: vector, turn: number, seconds: number): vector
	run = runAhead.CaughtUp(run, turn)
	local angle = math.clamp(turn * seconds, -math.pi, math.pi)
	if math.abs(angle) < 1e-3 then return feet + run * seconds end
	local radius = math.sqrt(run.x * run.x + run.z * run.z) * seconds / angle
	local yaw = math.atan2(run.x, run.z)
	local x = radius * (math.cos(yaw) - math.cos(yaw + angle))
	local z = radius * (math.sin(yaw + angle) - math.sin(yaw))
	return feet + vector.create(x, 0, z)
end

return table.freeze(runAhead)
