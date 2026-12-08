-- A thing's shape seen from above, as a convex outline: its corners in order round it across the floor (X, Z of
-- Vector3s; Y unused), wound the way +X turns toward +Z, offsets from where it stands. What keeps two things that stand
-- on the floor (a defense, a Gargoyle's statue with its wings) from standing in one another.

local outline = {}

-- `shape` (in its own space, its front +Z) turned by `yaw` about Y as CFrame.Angles(0, yaw, 0) turns it, into `out`
-- (cleared), which is returned.
function outline.Turn(shape: { Vector3 }, yaw: number, out: { Vector3 }): { Vector3 }
	local c, s = math.cos(yaw), math.sin(yaw)
	table.clear(out)
	for index, point in shape do
		out[index] = Vector3.new(point.X * c + point.Z * s, 0, -point.X * s + point.Z * c)
	end

	return out
end

-- The farthest any corner of `shape` is from where it stands.
function outline.Radius(shape: { Vector3 }): number
	local farthest = 0
	for _, point in shape do
		farthest = math.max(farthest, math.sqrt(point.X * point.X + point.Z * point.Z))
	end

	return farthest
end

-- `shape` at (x, z) projected on the axis (ax, az): its least and greatest.
local function project(shape: { Vector3 }, x: number, z: number, ax: number, az: number): (number, number)
	local low, high = math.huge, -math.huge
	for _, point in shape do
		local along = (point.X + x) * ax + (point.Z + z) * az
		if along < low then low = along end
		if along > high then high = along end
	end

	return low, high
end

-- Whether some edge of `shape` at (x, z) parts it from `other` at (ox, oz): their shadows on the edge's normal
-- overlap by no more than `slack`.
local function partsAlongEdges(
	shape: { Vector3 },
	x: number,
	z: number,
	other: { Vector3 },
	ox: number,
	oz: number,
	slack: number
): boolean
	local count = #shape
	for index, point in shape do
		local nextPoint = shape[index % count + 1]
		local ax, az = nextPoint.Z - point.Z, point.X - nextPoint.X
		local length = math.sqrt(ax * ax + az * az)
		if length < 1e-6 then continue end
		ax, az = ax / length, az / length
		local low, high = project(shape, x, z, ax, az)
		local otherLow, otherHigh = project(other, ox, oz, ax, az)
		if math.min(high, otherHigh) - math.max(low, otherLow) <= slack then return true end
	end

	return false
end

-- Whether `a` standing at `aAt` and `b` standing at `bAt` overlap by more than `slack` studs anywhere (touching is
-- not overlapping).
function outline.Overlaps(a: { Vector3 }, aAt: Vector3, b: { Vector3 }, bAt: Vector3, slack: number): boolean
	if partsAlongEdges(a, aAt.X, aAt.Z, b, bAt.X, bAt.Z, slack) then return false end
	return not partsAlongEdges(b, bAt.X, bAt.Z, a, aAt.X, aAt.Z, slack)
end

-- `shape` standing at `at` made ready to test many boxes against (TouchesBox): for each axis that can part it from a
-- box (X, Z and each side's normal), the axis and the shape's shadow on it, four numbers an axis, into `out`
-- (cleared), which is returned. The shadows are worked out once, so a box costs one comparison an axis.
function outline.Sides(shape: { Vector3 }, at: Vector3, out: { number }): { number }
	local x, z = at.X, at.Z
	table.clear(out)
	local low, high = project(shape, x, z, 1, 0)
	out[1], out[2], out[3], out[4] = 1, 0, low, high
	low, high = project(shape, x, z, 0, 1)
	out[5], out[6], out[7], out[8] = 0, 1, low, high
	local count = #shape
	local filled = 8

	for index, point in shape do
		local nextPoint = shape[index % count + 1]
		local ax, az = nextPoint.Z - point.Z, point.X - nextPoint.X
		local length = math.sqrt(ax * ax + az * az)
		if length < 1e-6 then continue end
		ax, az = ax / length, az / length
		low, high = project(shape, x, z, ax, az)
		out[filled + 1], out[filled + 2], out[filled + 3], out[filled + 4] = ax, az, low, high
		filled += 4
	end

	return out
end

-- Whether the shape `sides` were made from (Sides) overlaps the box from (minX, minZ) to (maxX, maxZ) by more than
-- `slack`: no axis parts them.
function outline.TouchesBox(
	sides: { number },
	minX: number,
	minZ: number,
	maxX: number,
	maxZ: number,
	slack: number
): boolean
	local centreX, centreZ = (minX + maxX) / 2, (minZ + maxZ) / 2
	local halfX, halfZ = (maxX - minX) / 2, (maxZ - minZ) / 2
	for index = 1, #sides, 4 do
		local ax, az = sides[index], sides[index + 1]
		-- The box's shadow on the axis: its centre's, give or take its half widths along it.
		local middle = centreX * ax + centreZ * az
		local spread = halfX * math.abs(ax) + halfZ * math.abs(az)
		if math.min(sides[index + 3], middle + spread) - math.max(sides[index + 2], middle - spread) <= slack then
			return false
		end
	end

	return true
end

-- Whether `point` is inside `shape` standing at `at`, or no farther outside it than `margin`.
function outline.Contains(shape: { Vector3 }, at: Vector3, point: Vector3, margin: number): boolean
	local x, z = point.X - at.X, point.Z - at.Z
	local count = #shape
	for index, corner in shape do
		local nextCorner = shape[index % count + 1]
		local ex, ez = nextCorner.X - corner.X, nextCorner.Z - corner.Z
		local length = math.sqrt(ex * ex + ez * ez)
		if length < 1e-6 then continue end
		-- Wound from +X toward +Z: inside is where this cross is not negative.
		local cross = (ex * (z - corner.Z) - ez * (x - corner.X)) / length
		if cross < -margin then return false end
	end

	return true
end

return outline
