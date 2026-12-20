-- The tutorial's crystal field (PlanTutorial.md section 1): the meteor's violet crystals stood over the dig, every one
-- the meteor shower's own model at a size of its own, and Bravo's four back to back by the pit, between it and the
-- landing. Laid from one seed, so the field is the same every run. Each crystal walls the floor under it (navFoot) and
-- holds it (mapRoom), so the crowd walks round them and nothing lands on one; the client draws them (TutorialController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local mapRoom = require(ServerScriptService.Server.Utils.mapRoom)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Field = {}

local Tune = table.freeze({
	SEED = 11,
	-- Crystals besides Bravo's four, and how many places are tried for them.
	COUNT = 34,
	TRIES = 900,
	-- Where they stand: this far from the pit's middle, and clear of the landing, of Bravo and of the pit itself (the
	-- T-Rex rises there and charges at Bravo).
	REACH_MIN = 30,
	REACH_MAX = 125,
	LANDING_CLEAR = 20,
	-- Clear in front of the landing's door, this far and this wide either side (radians): the walk out is filmed from
	-- there (StationController/Landing's EXIT_OUT), and nothing may stand in the lens.
	FRONT = 46,
	FRONT_HALF = math.rad(55),
	BRAVO_CLEAR = 17,
	-- Clear of the T-Rex's crack from the pit to Bravo (TutorialCore.DigCrack; studs either side of it).
	CHARGE_CLEAR = 11,
	-- Studs between two crystals' edges, at the least.
	GAP = 5,
	-- Sizes (the meteor shower's is 1); a few stand bigger.
	SIZE_MIN = 0.9,
	SIZE_MAX = 1.9,
	BIG_SHARE = 0.18,
	BIG_SIZE = 2.6,
	-- A crystal's reach on the floor at size 1, and its height.
	FOOT = TutorialCore.CRYSTAL_FOOT,
	HEIGHT = 10,
	-- The floor under a crystal: no corner of it this much off its middle's height.
	LEVEL = 1.2,
	-- Bravo's middle: before the dig's front, this far from the heap's middle along BRAVO_FRONT (the Fossil Dig's
	-- west, the open floor the pods come down on: the pit straight ahead of them, the heap in the middle of it and
	-- room for his crack at them, as in the mockup, and far enough out that he comes up before them, never over them:
	-- the user's, 2026-12-20); with no room there, this far from the
	-- pit's toward the landing (more tried), and each of the four this far out from it.
	BRAVO_FRONT = vector.create(-1, 0, 0),
	BRAVO_FROM_HEAP = 70,
	BRAVO_OUT = { 50, 44, 56, 62, 38 },
	BRAVO_TURNS = { 0, 18, -18, 34, -34 },
	BRAVO_SPREAD = 3.4,
	-- The looks: the meteor crystal's layout is its look mod 4 and its colourway its look // 4, so 0 to 3 are its four
	-- layouts in the violet one; 0 has the Spire stood upright in its middle (a trooper inside it).
	BRAVO_LOOK = 0,
	LOOKS = 3,
})
Field.Tune = Tune

export type TCrystal = { At: vector, Yaw: number, Size: number, Look: number }
export type TField = {
	Crystals: { TCrystal },
	-- Bravo's middle, and Reyes's crystal (the first of the four, the nearest the pit).
	Bravo: vector,
	Reyes: vector,
	-- Where the pit's heap is (the T-Rex's rise), and his crack from it at Bravo (TutorialCore.DigCrack).
	Pit: vector,
	Crack: { Vector3 },
	-- Each crystal's walled floor, by its index (Bravo's four once WallBravo has run).
	Nodes: { [number]: { number } },
}

local function flat(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- How far `point` is from the segment `a` to `b`, across the floor.
local function fromSegment(point: vector, a: vector, b: vector): number
	local ab = vector.create(b.x - a.x, 0, b.z - a.z)
	local ap = vector.create(point.x - a.x, 0, point.z - a.z)
	local length2 = vector.dot(ab, ab)
	local t = if length2 > 1e-6 then math.clamp(vector.dot(ap, ab) / length2, 0, 1) else 0
	return vector.magnitude(ap - ab * t)
end

-- How far `point` is from the crack `points` (TutorialCore.DigCrack), across the floor.
local function fromCrack(point: vector, points: { Vector3 }): number
	local nearest = math.huge
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		nearest = math.min(nearest, fromSegment(point, vector.create(a.X, 0, a.Z), vector.create(b.X, 0, b.Z)))
	end
	return nearest
end

-- The floor at (x, z) near `y`, if it is level enough round it for a crystal `size` big.
local function levelFloor(x: number, z: number, y: number, size: number): vector?
	local floorY = ArenaCore.GetFloorY(x, z, y + 6)
	if not floorY then return nil end
	local reach = Tune.FOOT * size * 0.7
	for _, corner in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local cornerY = ArenaCore.GetFloorY(x + corner[1] * reach, z + corner[2] * reach, floorY + 4)
		if not cornerY or math.abs(cornerY - floorY) > Tune.LEVEL then return nil end
	end
	return vector.create(x, floorY, z)
end

-- Whether a crystal `size` big fits at `feet`: open floor, nothing collidable in its box, nothing else holding it.
local function fits(feet: vector, size: number): boolean
	local reach = Tune.FOOT * size
	if not Foot.IsOpen(feet, reach) then return false end
	return mapRoom.IsClear(feet, Vector3.new(reach * 2, Tune.HEIGHT * size, reach * 2), 0.6)
end

local function isApart(feet: vector, size: number, crystals: { TCrystal }): boolean
	for _, other in crystals do
		if flat(feet, other.At) < Tune.FOOT * (size + other.Size) + Tune.GAP then return false end
	end
	return true
end

-- Bravo's middle: before the dig's front, or from the pit toward the landing, the first place with room for the four.
local function bravoAt(pit: vector, landing: vector): vector?
	local size = TutorialCore.BRAVO_SIZE
	local front = pit + Tune.BRAVO_FRONT * Tune.BRAVO_FROM_HEAP
	local frontFeet = levelFloor(front.x, front.z, landing.y, size)
	if frontFeet and fits(frontFeet, size) then return frontFeet end
	local way = vector.create(landing.x - pit.x, 0, landing.z - pit.z)
	if vector.magnitude(way) < 1e-3 then way = vector.create(0, 0, 1) end
	way = vector.normalize(way)
	for _, out in Tune.BRAVO_OUT do
		for _, turn in Tune.BRAVO_TURNS do
			local angle = math.rad(turn)
			local turned = vector.create(
				way.x * math.cos(angle) - way.z * math.sin(angle),
				0,
				way.x * math.sin(angle) + way.z * math.cos(angle)
			)
			local spot = pit + turned * out
			local feet = levelFloor(spot.x, spot.z, landing.y, size)
			if feet and fits(feet, size) then return feet end
		end
	end
	return nil
end

-- Lays the field for a landing at `landing` (its pod's frame): nil off a nav grid or with no room for Bravo.
function Field.Build(landing: CFrame): TField?
	if not ArenaCore.Nav then return nil end
	local landingAt = vector.create(landing.X, landing.Y, landing.Z)
	local facing = landing.LookVector
	local door = vector.normalize(vector.create(facing.X, 0, facing.Z) + vector.create(1e-6, 0, 0))
	local heap = BossesCore.FindHeap()
	local heapAt = if heap then (heap.PrimaryPart :: BasePart).Position else nil
	local pit = if heapAt then vector.create(heapAt.X, heapAt.Y, heapAt.Z) else landingAt + vector.create(0, 0, -60)
	local bravo = bravoAt(pit, landingAt)
	if not bravo then return nil end
	-- His crack at them out of his Rebuild's stage (TutorialCore.DigCrack, as the client draws it).
	local bravoAt3 = Vector3.new(bravo.x, bravo.y, bravo.z)
	-- With no heap, a stage at the pit facing them (a stage's ahead is its +Z).
	local pitAt3 = Vector3.new(pit.x, pit.y, pit.z)
	local stage = if heap then BossesCore.HeapStage(heap) else CFrame.lookAt(pitAt3, pitAt3 * 2 - bravoAt3)
	local crack = TutorialCore.DigCrack(stage, bravoAt3)

	local crystals: { TCrystal } = {}
	-- Bravo's four, back to back: each turned out from the middle, Reyes's the nearest the pit. The commander comes to
	-- it (the knock) and holds there in Bravo's place, their crystals at their back and open ground ahead to the pit,
	-- so the T-Rex's charge comes straight at them with nothing in its way or the lens's (the user's, 2026-12-20: the map
	-- thought round the end's scene).
	local toPit = math.atan2(pit.x - bravo.x, pit.z - bravo.z)
	for i = 1, 4 do
		local angle = toPit + (i - 1) * math.pi / 2
		local out = vector.create(math.sin(angle), 0, math.cos(angle))
		local spot = bravo + out * Tune.BRAVO_SPREAD
		local floorY = ArenaCore.GetFloorY(spot.x, spot.z, bravo.y + 4) or bravo.y
		table.insert(crystals, {
			At = vector.create(spot.x, floorY, spot.z),
			Yaw = angle,
			Size = TutorialCore.BRAVO_SIZE,
			Look = Tune.BRAVO_LOOK,
		})
	end

	local random = Random.new(Tune.SEED)
	for _ = 1, Tune.TRIES do
		if #crystals >= Tune.COUNT + 4 then break end
		local angle = random:NextNumber(0, math.pi * 2)
		local reach = random:NextNumber(Tune.REACH_MIN, Tune.REACH_MAX)
		local x, z = pit.x + math.cos(angle) * reach, pit.z + math.sin(angle) * reach
		local size = if random:NextNumber() < Tune.BIG_SHARE
			then Tune.BIG_SIZE
			else random:NextNumber(Tune.SIZE_MIN, Tune.SIZE_MAX)
		local feet = levelFloor(x, z, landingAt.y, size)
		if not feet then continue end
		local foot = Tune.FOOT * size
		if flat(feet, landingAt) < Tune.LANDING_CLEAR + foot then continue end
		local away = vector.create(feet.x - landingAt.x, 0, feet.z - landingAt.z)
		local distance = vector.magnitude(away)
		local cosine = if distance > 1e-3 then vector.dot(away / distance, door) else 1
		if distance < Tune.FRONT + foot and cosine > math.cos(Tune.FRONT_HALF) then continue end
		if flat(feet, bravo) < Tune.BRAVO_CLEAR + foot then continue end
		if fromCrack(feet, crack) < Tune.CHARGE_CLEAR + foot then continue end
		if not isApart(feet, size, crystals) or not fits(feet, size) then continue end
		local look = random:NextInteger(0, Tune.LOOKS)
		table.insert(crystals, { At = feet, Yaw = random:NextNumber(0, math.pi * 2), Size = size, Look = look })
	end

	-- Bravo's own four are walled only once they stand (WallBravo): in the intro's dig the dead close on Bravo there.
	local nodes = {}
	for i, crystal in crystals do
		if i <= 4 then continue end
		local foot = Tune.FOOT * crystal.Size
		nodes[i] = Foot.Wall(crystal.At, foot * 0.9)
		mapRoom.Hold(`TutorialCrystal{i}`, crystal.At, foot)
	end

	return {
		Crystals = crystals,
		Bravo = bravo,
		Reyes = crystals[1].At,
		Pit = pit,
		Crack = crack,
		Nodes = nodes,
	}
end

-- Bravo's four crystals stand (the intro's cut to the station): their floor walled and held, once.
function Field.WallBravo(field: TField)
	for i = 1, 4 do
		local crystal = field.Crystals[i]
		if field.Nodes[i] or not crystal then continue end
		local foot = Tune.FOOT * crystal.Size
		field.Nodes[i] = Foot.Wall(crystal.At, foot * 0.9)
		mapRoom.Hold(`TutorialCrystal{i}`, crystal.At, foot)
	end
end

-- The field taken off the map: its floor open again.
function Field.Clear(field: TField)
	for i, nodes in field.Nodes do
		Foot.Free(nodes)
		mapRoom.Free(`TutorialCrystal{i}`)
	end
	table.clear(field.Nodes)
end

return Field
