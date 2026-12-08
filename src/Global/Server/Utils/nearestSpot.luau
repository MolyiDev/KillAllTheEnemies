-- The free spot nearest an aimed point, for anything stood on the floor that must not stand inside another (a
-- defense, a Gargoyle's statue): each place says what fits where, this tries its spots nearest first.

-- Lattice offsets (in steps) with their distance from the aim, reused: a search is a cast, never a frame's work.
local offsetsX: { number } = {}
local offsetsZ: { number } = {}
local distances: { number } = {}
local order: { number } = {}

-- The spot nearest `at` across the floor, on a lattice `step` studs apart through `base` (the aim snapped to where
-- things stand), within `reach` studs of `at`, where `fits(x, z)` finds a floor something can stand on: that spot on
-- its floor, or nil when none within reach fits.
local function nearestSpot(
	at: Vector3,
	base: Vector3,
	step: number,
	reach: number,
	fits: (x: number, z: number) -> number?
): Vector3?
	local steps = math.ceil(reach / step) + 1
	local reachSq = reach * reach
	local count = 0

	table.clear(order)
	for i = -steps, steps do
		for j = -steps, steps do
			local dx = base.X + i * step - at.X
			local dz = base.Z + j * step - at.Z
			local distSq = dx * dx + dz * dz
			if distSq > reachSq then continue end
			count += 1
			offsetsX[count] = i
			offsetsZ[count] = j
			distances[count] = distSq
			order[count] = count
		end
	end

	table.sort(order, function(a, b)
		return distances[a] < distances[b]
	end)

	for _, index in order do
		local x = base.X + offsetsX[index] * step
		local z = base.Z + offsetsZ[index] * step
		local floorY = fits(x, z)
		if floorY then return Vector3.new(x, floorY, z) end
	end

	return nil
end

return nearestSpot
