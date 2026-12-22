-- Whether a point a client sent is one a crosshair can be on. A NaN, an infinity or a place far past any map goes on
-- as a direction or a grid cell: it threw the crowd's update for the rest of a run, and looped a grid query for good.
-- Every aim a server handler takes is asked here first.

-- Studs from the origin on each axis. The longest aim is WeaponController's AIM_RANGE (1,000) from the eye.
local MOST = 1e5

return function(point: Vector3): boolean
	-- A NaN fails every comparison.
	return math.abs(point.X) < MOST and math.abs(point.Y) < MOST and math.abs(point.Z) < MOST
end
