-- The walls abilities stand on the field (wards: the Gargoyle's statues, the Mandrake's pods; PlaceWard): enemies
-- route round them and bite them as barricades. A ward blocks its plinth's nodes for every flowfield and its ring of
-- neighbours is the barricade field's sources (NavService). No model of its own (its kind draws it), each bite told to
-- it. Every ward and held spot claims its nav nodes in one grid (`claimed`), so none stands inside another: a ward the
-- nodes under its whole outline (a statue's wings), though it blocks only its plinth's. Two wards' outlines are also
-- kept out of each other exactly, where no node is (wings over a wall).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NavService = require(script.Parent.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local nearestSpot = require(ServerScriptService.GlobalServer.Utils.nearestSpot)
local outline = require(ServerScriptService.GlobalServer.Utils.outline)

-- A footprint's floor may vary this much before it is not "flat".
local FLAT_TOLERANCE = 0.6
local NO_NODE = ArenaCore.NO_NODE

-- A ward's footprint is gathered this much inside its half width, so a plinth on the cells' corners covers whole cells.
local WARD_INSET = 0.1
-- A ward aimed where another stands goes to the free spot nearest the aim within this many of its outline's radius,
-- on a floor no more than a step from the aim's and in sight of it from this high (never past a wall).
local WARD_SEARCH_RADII = 2
local WARD_SIGHT_UP = 1.5
-- A cell or another ward a ward's outline reaches into by no more than this is not under it; wards on floors this far
-- apart up or down do not meet.
local WARD_SLACK = 0.05
local WARD_FLOOR_APART = 4

-- A spot held for a ward still to stand (HoldWard): its foot on the floor, its plinth's half width and nodes, every
-- node its outline covers (the plinth's too), and its outline turned its way with the farthest its corners reach.
type THold = {
	At: Vector3,
	Half: number,
	Nodes: { number },
	Claims: { number },
	Shape: { Vector3 },
	Radius: number,
}

-- A barricade an ability stands (PlaceWard): bitten as one, routed round as one, drawn by its kind.
type TWard = {
	Position: vector,
	Half: vector,
	Health: number,
	MaxHealth: number,
	Nodes: { number },
	Claims: { number },
	-- Its foot as its hold had it, its outline turned its way and the farthest its corners reach.
	At: Vector3,
	Shape: { Vector3 },
	Radius: number,
	Ring: { number },
	OnBitten: (biter: any, damage: number) -> number,
	OnBroken: () -> (),
	-- How hard it draws the crowd (SetPull): its path cost is weighed by this against a player's, 1 a plain wall.
	Pull: number,
}

local DefenseService = {}

local wards: { [number]: TWard } = {}
-- Spots held for a ward still to stand (a statue falling onto it), by id: a ward stands on its hold, keeping its id.
local holds: { [number]: THold } = {}
-- WardSpot's outline turned its way, and a spot's sides (outline.Sides), reused through a search.
local turned: { Vector3 } = {}
local sides: { number } = {}
-- Every node something stands on or is held for, and whose (a ward's or a hold's id).
local claimed: { [number]: number } = {}
local nextId = 0

local function claim(nodes: { number }, id: number?)
	for _, node in nodes do
		claimed[node] = id
	end
end

-- The nodes under a footprint centred at (x, z) on the floor at `floorY`, or nil when it is not flat open floor.
local function footprintNodes(nav: ArenaCore.TNavGrid, x: number, z: number, floorY: number, half: vector): { number }?
	local cellSize = nav.CellSize
	local minCX = math.floor((x - half.x - nav.OriginX) / cellSize + 0.5)
	local maxCX = math.floor((x + half.x - nav.OriginX) / cellSize + 0.5)
	local minCZ = math.floor((z - half.z - nav.OriginZ) / cellSize + 0.5)
	local maxCZ = math.floor((z + half.z - nav.OriginZ) / cellSize + 0.5)
	local nodes = {}

	for cz = minCZ, maxCZ do
		for cx = minCX, maxCX do
			local node = ArenaCore.StepTarget(nav, cx, cz, floorY)
			if node == NO_NODE or math.abs(ArenaCore.NodeHeight(nav, node) - floorY) > FLAT_TOLERANCE then
				return nil
			end
			if buffer.readu8(NavService.Blocked, node) ~= 0 or claimed[node] then return nil end
			table.insert(nodes, node)
		end
	end

	return nodes
end

-- The open nodes around a footprint, which is where a body stands to hit it.
local function ringNodes(nav: ArenaCore.TNavGrid, nodes: { number }): { number }
	local ring = {}
	local seen = {}

	for _, node in nodes do
		seen[node] = true
	end

	for _, node in nodes do
		for d = 1, 8 do
			local link = ArenaCore.Link(nav, node, d)
			if link == NO_NODE or seen[link] then continue end
			seen[link] = true
			table.insert(ring, link)
		end
	end

	return ring
end

local function refreshBarricadeField()
	local sources = {}
	for _, ward in wards do
		for _, node in ward.Ring do
			if buffer.readu8(NavService.Blocked, node) == 0 then table.insert(sources, node) end
		end
	end

	NavService.SetBarricadeSources(sources)
end

-- A fresh id, shared by wards and holds (a barricade target is -id on the movement tick).
local function takeId(): number
	nextId = nextId % 65535 + 1
	while wards[nextId] or holds[nextId] do
		nextId = nextId % 65535 + 1
	end
	return nextId
end

-- Whether any of `spots` (wards or holds) reaches into the outline `shape` standing at `at`, which reaches `radius`.
local function isUnderWard(spots: { [number]: THold | TWard }, at: Vector3, shape: { Vector3 }, radius: number): boolean
	for _, spot in spots do
		local spotAt = spot.At
		if math.abs(spotAt.Y - at.Y) >= WARD_FLOOR_APART then continue end
		local reach = spot.Radius + radius
		local dx, dz = spotAt.X - at.X, spotAt.Z - at.Z
		if dx * dx + dz * dz >= reach * reach then continue end
		if outline.Overlaps(spot.Shape, spotAt, shape, at, WARD_SLACK) then return true end
	end

	return false
end

-- The nodes a ward stands on at (x, z) on the floor at `floorY`: its plinth's, `half` studs each way (flat open floor),
-- and every node on that floor its outline (`shape`, turned, reaching `radius`) reaches over; nil, nil where any is
-- taken.
local function wardNodes(
	nav: ArenaCore.TNavGrid,
	x: number,
	z: number,
	floorY: number,
	half: number,
	shape: { Vector3 },
	radius: number
): ({ number }?, { number }?)
	local inset = half - WARD_INSET
	local nodes = footprintNodes(nav, x, z, floorY, vector.create(inset, inset, inset))
	if not nodes then return nil, nil end
	local at = Vector3.new(x, floorY, z)
	if isUnderWard(wards, at, shape, radius) or isUnderWard(holds, at, shape, radius) then return nil, nil end
	-- Sides' first two axes are X and Z, so its first shadows are the outline's bounds.
	outline.Sides(shape, at, sides)
	local cellSize = nav.CellSize
	local halfCell = cellSize / 2
	local claims = table.clone(nodes)

	for cz = math.floor((sides[7] - nav.OriginZ) / cellSize + 0.5), math.floor((sides[8] - nav.OriginZ) / cellSize + 0.5) do
		local centreZ = nav.OriginZ + cz * cellSize
		for cx = math.floor((sides[3] - nav.OriginX) / cellSize + 0.5), math.floor((sides[4] - nav.OriginX) / cellSize + 0.5) do
			local centreX = nav.OriginX + cx * cellSize
			local minCellX, maxCellX = centreX - halfCell, centreX + halfCell
			local minCellZ, maxCellZ = centreZ - halfCell, centreZ + halfCell
			if not outline.TouchesBox(sides, minCellX, minCellZ, maxCellX, maxCellZ, WARD_SLACK) then continue end
			-- A cell with no floor of its own at this height (a wall, a drop) has nothing to claim.
			local node = ArenaCore.StepTarget(nav, cx, cz, floorY)
			if node == NO_NODE or math.abs(ArenaCore.NodeHeight(nav, node) - floorY) > ArenaCore.MAX_STEP then
				continue
			end
			if claimed[node] then return nil, nil end
			if not table.find(nodes, node) then table.insert(claims, node) end
		end
	end

	return nodes, claims
end

-- Where a ward aimed at `at` (on the floor) stands, its plinth `half` studs each way and `shape` its outline (TField's,
-- in its own space) turned by `yaw`: on the corner between four nav cells, so its plinth is whole cells, at the spot
-- nearest the aim where nothing else stands or is held under its outline; nil when there is none near.
function DefenseService.WardSpot(at: Vector3, half: number, shape: { Vector3 }, yaw: number): Vector3?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local cellSize = nav.CellSize
	local x = nav.OriginX + (math.floor((at.X - nav.OriginX) / cellSize) + 0.5) * cellSize
	local z = nav.OriginZ + (math.floor((at.Z - nav.OriginZ) / cellSize) + 0.5) * cellSize
	local fromY = at.Y + ArenaCore.MAX_STEP
	local aimFloor = ArenaCore.GetFloorY(at.X, at.Z, fromY) or at.Y
	local eye = Vector3.new(at.X, aimFloor + WARD_SIGHT_UP, at.Z)
	outline.Turn(shape, yaw, turned)
	local radius = outline.Radius(shape)

	return nearestSpot(at, Vector3.new(x, at.Y, z), cellSize, radius * WARD_SEARCH_RADII, function(spotX, spotZ)
		local floorY = ArenaCore.GetFloorY(spotX, spotZ, fromY)
		if not floorY or math.abs(floorY - aimFloor) > ArenaCore.MAX_STEP then return nil end
		if not wardNodes(nav, spotX, spotZ, floorY, half, turned, radius) then return nil end
		local offset = Vector3.new(spotX, floorY + WARD_SIGHT_UP, spotZ) - eye
		if offset.Magnitude > 0.01 and sightCast(eye, offset) then return nil end
		return floorY
	end)
end

-- The spot a ward will stand on at `at` (WardSpot's, with the same plinth, outline and turn) held for it: nothing
-- else stands under its outline until it stands there (PlaceWard) or the hold is let go (FreeHold). Its id, or nil
-- where it could not stand.
function DefenseService.HoldWard(at: Vector3, half: number, shape: { Vector3 }, yaw: number): number?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local floorY = ArenaCore.GetFloorY(at.X, at.Z, at.Y + ArenaCore.MAX_STEP)
	if not floorY then return nil end
	local shapeTurned = outline.Turn(shape, yaw, {})
	local radius = outline.Radius(shape)
	local nodes, claims = wardNodes(nav, at.X, at.Z, floorY, half, shapeTurned, radius)
	if not nodes or not claims then return nil end

	local id = takeId()
	holds[id] = {
		At = Vector3.new(at.X, floorY, at.Z),
		Half = half,
		Nodes = nodes,
		Claims = claims,
		Shape = shapeTurned,
		Radius = radius,
	}
	claim(claims, id)
	return id
end

-- A held spot let go (its ward will not stand on it).
function DefenseService.FreeHold(id: number)
	local hold = holds[id]
	if not hold then return end
	holds[id] = nil
	claim(hold.Claims, nil)
end

-- A wall standing on the spot held as `holdId` (HoldWard), `height` tall, with `health`: enemies route
-- round its plinth and bite it as a barricade, each bite told to `onBitten` (which answers what of it lands), and
-- `onBroken` once it is gone. It keeps the hold's id and what the hold claimed. Free and unlimited here: its ability
-- counts them. nil when the hold is gone.
function DefenseService.PlaceWard(
	holdId: number,
	height: number,
	health: number,
	onBitten: (biter: any, damage: number) -> number,
	onBroken: () -> ()
): number?
	local nav = ArenaCore.Nav
	local hold = holds[holdId]
	if not nav or not hold then return nil end

	holds[holdId] = nil
	local at = hold.At
	wards[holdId] = {
		Position = vector.create(at.X, at.Y, at.Z),
		Half = vector.create(hold.Half, height / 2, hold.Half),
		Health = health,
		MaxHealth = health,
		Nodes = hold.Nodes,
		Claims = hold.Claims,
		At = at,
		Shape = hold.Shape,
		Radius = hold.Radius,
		Ring = ringNodes(nav, hold.Nodes),
		OnBitten = onBitten,
		OnBroken = onBroken,
		Pull = 1,
	}
	NavService.SetBlocked(hold.Nodes, true)
	refreshBarricadeField()
	return holdId
end

-- How hard a ward draws the crowd: a monster weighs its path to it by `pull` against its path to a player (0.5: one
-- twice as far as a player is as near). 1 is a plain wall's; under 1 a bait (the Gem Drill's noise).
function DefenseService.SetPull(id: number, pull: number)
	local ward = wards[id]
	if ward then ward.Pull = pull end
end

-- A ward's health back to what it stood with.
function DefenseService.RestoreWard(id: number)
	local ward = wards[id]
	if ward then ward.Health = ward.MaxHealth end
end

-- `amount` of a ward's health given back, never past what it stood with (its ability keeps its own copy).
function DefenseService.HealWard(id: number, amount: number)
	local ward = wards[id]
	if ward then ward.Health = math.min(ward.Health + amount, ward.MaxHealth) end
end

-- A ward taken down by its ability (nothing is told).
function DefenseService.RemoveWard(id: number)
	local ward = wards[id]
	if not ward then return end
	wards[id] = nil
	claim(ward.Claims, nil)
	NavService.SetBlocked(ward.Nodes, false)
	refreshBarricadeField()
end

-- An enemy's blow (`attacker`, its entity: nil for a boss's) hit a ward. The ward is told and says what lands.
function DefenseService.Damage(id: number, amount: number, attacker: any?)
	local ward = wards[id]
	if not ward then return end
	ward.Health -= ward.OnBitten(attacker, amount)
	if ward.Health > 0 or wards[id] ~= ward then return end
	DefenseService.RemoveWard(id)
	ward.OnBroken()
end

-- Wards into the movement tick's barricade arrays (`pulls`: each one's SetPull). Returns how many.
function DefenseService.GetBarricades(
	ids: { number },
	centers: { vector },
	halves: { vector },
	pulls: { number }
): number
	local count = 0
	for id, ward in wards do
		count += 1
		ids[count] = id
		centers[count] = ward.Position
		halves[count] = ward.Half
		pulls[count] = ward.Pull
	end

	return count
end

-- Every ward within `radius` of `center` (flat), into `out`. For blasts.
function DefenseService.GetInRadius(center: vector, radius: number, out: { number }): { number }
	local count = #out
	for id, ward in wards do
		local dx, dz = ward.Position.x - center.x, ward.Position.z - center.z
		local reach = radius + ward.Half.x
		if dx * dx + dz * dz > reach * reach then continue end
		count += 1
		out[count] = id
	end

	return out
end

function DefenseService.GetPosition(id: number): vector?
	local ward = wards[id]
	return if ward then ward.Position else nil
end

-- Every ward broken now, each told as by a last bite, and every spot held let go: the ground they stand on breaks
-- (DeepService), and the grid their nodes are of with it.
function DefenseService.BreakAll()
	for id, ward in table.clone(wards) do
		if wards[id] ~= ward then continue end
		DefenseService.RemoveWard(id)
		ward.OnBroken()
	end
	for id in table.clone(holds) do
		DefenseService.FreeHold(id)
	end
end

function DefenseService.ClearAll()
	for id in wards do
		DefenseService.RemoveWard(id)
	end
	for id in holds do
		DefenseService.FreeHold(id)
	end
end

return Ignis.Register(DefenseService)
