-- The turn that leans a body falling out of the sky along its path, its top up `way` (the unit way back up the path):
-- its blaze, trail and shock rings, placed in its frame, go with it. Worked out once a fall, the path being straight.
local UP = Vector3.yAxis

return function(way: Vector3): CFrame
	local axis = UP:Cross(way)
	if axis.Magnitude < 1e-3 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(UP:Dot(way), -1, 1)))
end
