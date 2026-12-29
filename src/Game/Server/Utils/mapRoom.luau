-- Whether the map leaves room for something set down on it (the upgrade pod, an event's body, a chest): no part players
-- collide with inside its box, and no floor another such thing holds (Hold), standing or still in the air, nor, for a
-- thing with a prompt, any spot inside both its prompt's reach and another's; how near its walls stand, and which way
-- it opens out. The nav grid samples the floor every ArenaCore.CELL_SIZE studs, so a wall thinner than a cell can fall
-- between its rays and leave its cells as open floor: whatever is placed on a grid spot asks here too.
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
-- crystals, the weapon pads' points, the chests, a rest's pods): an event and a mission's stage are on the map together,
-- and neither may land on the other. `Reach` is its prompt's (flat, from `At`), nil with none.
export type THeld = { At: vector, Radius: number, Reach: number? }
local held: { [string]: THeld } = {}
-- Whether lava comes within a radius of a spot (DeepService): nothing is set down there. nil: the map has none.
local isLava: ((x: number, z: number, radius: number) -> boolean)? = nil

-- Whether something of the map will come up within a radius of a spot while a wave's things stand there (DeepService: a giant's
-- platforms). nil: nothing will.
local isPromised: ((x: number, z: number, radius: number) -> boolean)? = nil

-- Studs of floor kept between two prompts' reaches: no spot is pressed from both (every prompt is on one key, and the
-- engine answers whichever it picked).
mapRoom.PROMPT_GAP = 2

-- Holds the floor `radius` round `at` until Free(key), and with `reach` (its prompt's, flat from `at`) keeps every other
-- prompt's reach off its own.
function mapRoom.Hold(key: string, at: vector, radius: number, reach: number?)
	held[key] = { At = at, Radius = radius, Reach = reach }
end

function mapRoom.Free(key: string)
	held[key] = nil
end

function mapRoom.SetLava(isNear: ((x: number, z: number, radius: number) -> boolean)?)
	isLava = isNear
end

function mapRoom.SetPromised(isNear: ((x: number, z: number, radius: number) -> boolean)?)
	isPromised = isNear
end

-- Whether what is set down at `at` for many waves (a pad, a chest for sale) may stay: nothing comes up there meanwhile.
function mapRoom.CanStay(at: vector, radius: number): boolean
	return not (isPromised and isPromised(at.x, at.z, radius))
end

-- Whether `at` is off the floor of `one` by `radius` and, with `reach` (a prompt's on `at`), off its prompt's reach by
-- PROMPT_GAP.
local function isOff(one: THeld, at: vector, radius: number, reach: number?): boolean
	local dx, dz = one.At.x - at.x, one.At.z - at.z
	local away = one.Radius + radius
	local otherReach = one.Reach
	if reach and otherReach then away = math.max(away, reach + otherReach + mapRoom.PROMPT_GAP) end
	return dx * dx + dz * dz >= away * away
end

-- Whether nobody holds any floor within `radius` (flat) of `at` and no lava comes there, and with `reach` (a prompt's on `at`), no held prompt's
-- reach comes within PROMPT_GAP of it. `but`: the start of the keys that do not count.
function mapRoom.IsFree(at: vector, radius: number, reach: number?, but: string?): boolean
	if isLava and isLava(at.x, at.z, radius) then return false end
	for key, one in held do
		if but and string.sub(key, 1, #but) == but then continue end
		if not isOff(one, at, radius, reach) then return false end
	end
	return true
end

-- What is held under no key starting with one of `starts`, for a look over thousands of spots (IsFreeOf).
function mapRoom.HeldBut(starts: { string }): { THeld }
	local list = {}
	for key, one in held do
		local isCounted = true
		for _, start in starts do
			if string.sub(key, 1, #start) == start then isCounted = false end
		end
		if isCounted then table.insert(list, one) end
	end
	return list
end

-- IsFree, of `list` alone (HeldBut).
function mapRoom.IsFreeOf(list: { THeld }, at: vector, radius: number, reach: number?): boolean
	if isLava and isLava(at.x, at.z, radius) then return false end
	for _, one in list do
		if not isOff(one, at, radius, reach) then return false end
	end
	return true
end

-- Whether what is held under a key starting with `start` reaches within `radius` (flat) of `at`.
function mapRoom.IsHeldBy(start: string, at: vector, radius: number): boolean
	for key, one in held do
		if string.sub(key, 1, #start) ~= start then continue end
		local dx, dz = one.At.x - at.x, one.At.z - at.z
		local away = one.Radius + radius
		if dx * dx + dz * dz < away * away then return true end
	end
	return false
end

-- Whether nothing of the map stands in a box of `size` on the floor at `feet`, its bottom `lift` over it, whoever holds
-- that floor (IsClear asks that too).
function mapRoom.IsBare(feet: vector, size: Vector3, lift: number): boolean
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return true end
	local box = CFrame.new(feet.x, feet.y + lift + size.Y / 2, feet.z)
	return #Workspace:GetPartBoundsInBox(box, size, paramsFor(arena)) == 0
end

-- Whether nothing of the map stands in a box of `size` on the floor at `feet`, its bottom `lift` over the floor (over
-- what the floor may rise across it, so the floor itself is not taken for a wall) and turned `yaw` (rad, as
-- CFrame.Angles(0, yaw, 0)) about up, nor any floor held near it (IsFree, with `reach` its prompt's). Clear with no arena.
function mapRoom.IsClear(feet: vector, size: Vector3, lift: number, yaw: number?, reach: number?): boolean
	if not mapRoom.IsFree(feet, math.max(size.X, size.Z) / 2, reach) then return false end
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
