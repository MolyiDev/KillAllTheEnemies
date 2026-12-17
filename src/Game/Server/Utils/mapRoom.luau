-- Whether the map leaves room for something set down on it (the upgrade pod, an event's body, a chest): no part players
-- collide with inside its box, and no floor another such thing holds (Hold), standing or still in the air; how near its
-- walls stand, and which way it opens out. The nav grid samples the floor every ArenaCore.CELL_SIZE studs, so a wall thinner than a cell
-- can fall between its rays and leave its cells as open floor: whatever is placed on a grid spot asks here too.
local Workspace = game:GetService("Workspace")

local mapRoom = {}

-- The arena the params were made for (one per match), and its params (made on first use).
local paramsArena: Instance? = nil
local params: OverlapParams? = nil

local function paramsFor(arena: Instance): OverlapParams
	if params and paramsArena == arena then return params end
	local made = OverlapParams.new()
	made.FilterType = Enum.RaycastFilterType.Include
	made.FilterDescendantsInstances = { arena }
	made.RespectCanCollide = true
	made.MaxParts = 1
	params, paramsArena = made, arena
	return made
end

-- The floor held by what is set down on the map, by its owner's key (the upgrade pod, each event's body, a mission's
-- crystals): an event and a mission's stage are on the map together, and neither may land on the other.
local held: { [string]: { At: vector, Radius: number } } = {}

-- Holds the floor `radius` round `at` until Free(key).
function mapRoom.Hold(key: string, at: vector, radius: number)
	held[key] = { At = at, Radius = radius }
end

function mapRoom.Free(key: string)
	held[key] = nil
end

-- Whether nobody holds any floor within `radius` (flat) of `at`.
function mapRoom.IsFree(at: vector, radius: number): boolean
	for _, one in held do
		local dx, dz = one.At.x - at.x, one.At.z - at.z
		local reach = one.Radius + radius
		if dx * dx + dz * dz < reach * reach then return false end
	end
	return true
end

-- Whether nothing of the map stands in a box of `size` on the floor at `feet`, its bottom `lift` over the floor (over
-- what the floor may rise across it, so the floor itself is not taken for a wall) and turned `yaw` (rad, as
-- CFrame.Angles(0, yaw, 0)) about up, nor any floor held near it. Clear with no arena.
function mapRoom.IsClear(feet: vector, size: Vector3, lift: number, yaw: number?): boolean
	if not mapRoom.IsFree(feet, math.max(size.X, size.Z) / 2) then return false end
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return true end
	local box = CFrame.new(feet.x, feet.y + lift + size.Y / 2, feet.z)
	if yaw then
		box *= CFrame.Angles(0, yaw, 0)
	end

	return #Workspace:GetPartBoundsInBox(box, size, paramsFor(arena)) == 0
end

-- The arena's params for a query that wants every part in its box (NearestWall), made on first use.
local manyArena: Instance? = nil
local manyParams: OverlapParams? = nil

local function manyFor(arena: Instance): OverlapParams
	if manyParams and manyArena == arena then return manyParams end
	local made = OverlapParams.new()
	made.FilterType = Enum.RaycastFilterType.Include
	made.FilterDescendantsInstances = { arena }
	made.RespectCanCollide = true
	made.MaxParts = 500
	manyParams, manyArena = made, arena
	return made
end

-- How far (flat, to its footprint) the nearest part of the map standing over the floor at `feet` is, within `reach`:
-- one rising past `lift` over the floor (what stands lower is the floor, a kerb, a hurdle), within `height` of it, and
-- as long as `minLength` across at least one way from above (0: any part; 6: a wall, not a thin pillar or a lone
-- crate). math.huge with none, or with no arena.
function mapRoom.NearestWall(feet: vector, reach: number, lift: number, height: number, minLength: number): number
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return math.huge end
	local box = CFrame.new(feet.x, feet.y + lift + height / 2, feet.z)
	local parts = Workspace:GetPartBoundsInBox(box, Vector3.new(reach * 2, height, reach * 2), manyFor(arena))
	local nearest = math.huge
	local point = Vector3.new(feet.x, feet.y, feet.z)
	for _, part in parts do
		local size = part.Size
		if math.max(size.X, size.Z) < minLength then continue end
		-- Its footprint seen from above: the point held to its box in its own space, its height let go.
		local cframe = part.CFrame
		local here = cframe:PointToObjectSpace(point)
		local half = size / 2
		local inside = Vector3.new(math.clamp(here.X, -half.X, half.X), here.Y, math.clamp(here.Z, -half.Z, half.Z))
		local closest = cframe:PointToWorldSpace(inside)
		local flat = Vector3.new(closest.X - point.X, 0, closest.Z - point.Z).Magnitude
		if flat < nearest then nearest = flat end
	end

	return if nearest <= reach then nearest else math.huge
end

-- The arena's params for a ray against what players collide with (OpenWay), made on first use.
local rayArena: Instance? = nil
local rayParams: RaycastParams? = nil

local function raysFor(arena: Instance): RaycastParams
	if rayParams and rayArena == arena then return rayParams end
	local made = RaycastParams.new()
	made.FilterType = Enum.RaycastFilterType.Include
	made.FilterDescendantsInstances = { arena }
	made.RespectCanCollide = true
	rayParams, rayArena = made, arena
	return made
end

-- The flat way (a unit vector) from the floor at `feet` that looks out over the most open floor: `rays` rays cast
-- `height` over it out to `reach`, each way scored with its neighbours' reach too, so it looks down the middle of the
-- open side, away from the nearer walls. nil with every ray free (nothing near to look away from) or no arena.
function mapRoom.OpenWay(feet: vector, reach: number, height: number, rays: number): vector?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return nil end
	local cast = raysFor(arena)
	local origin = Vector3.new(feet.x, feet.y + height, feet.z)
	local step = 2 * math.pi / rays
	local free: { number } = table.create(rays)
	local isBlocked = false
	for index = 1, rays do
		local angle = (index - 1) * step
		local hit = Workspace:Raycast(origin, Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach), cast)
		free[index] = if hit then hit.Distance else reach
		if hit then isBlocked = true end
	end
	if not isBlocked then return nil end

	-- Each way is scored with all the rays round it, each less the farther round it is. A window narrower than the whole
	-- turn would tie every way whose window is all free and take the first of them, not the middle.
	local half = rays // 2
	local bestIndex, bestScore = 1, -1
	for index = 1, rays do
		local score = 0
		for offset = -half, half do
			local weight = 1 - math.abs(offset) / (half + 1)
			score += free[(index - 1 + offset) % rays + 1] * weight
		end
		if score > bestScore then
			bestIndex, bestScore = index, score
		end
	end
	local angle = (bestIndex - 1) * step

	return vector.create(math.cos(angle), 0, math.sin(angle))
end

return mapRoom
