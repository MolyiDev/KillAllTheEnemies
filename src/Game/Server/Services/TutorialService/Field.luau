-- The tutorial's crystal field (PlanTutorial.md section 1): the meteor's violet crystals stood over the dig, every one
-- the meteor shower's own model at a size of its own, and Bravo's four back to back by the pit, between it and the
-- landing, and the one that raises the dig's first hand (digStone). The rest come from one seed, but not to the same
-- places every run: a weapon pad or the landing refuses one, and every draw after it moves. What a scene films is placed,
-- never picked from them. Each crystal walls the floor under it (navFoot) and holds it (mapRoom), so the crowd walks
-- round them and nothing lands on one; the client draws them (TutorialController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local mapRoom = require(ServerScriptService.Server.Utils.mapRoom)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Field = {}

-- Bravo's four are the field's first crystals.
local BRAVO = #TutorialCore.BRAVO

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
	-- The first hand's crystal, turned this many degrees about Mira where the floor straight out from her is taken; and
	-- how far from the hand any other's edge stands, so hers alone is in that shot and lit by it (Dig's HAND_CRYSTAL).
	STONE_TURNS = { 0, -8, 8, -16, 16, -24, 24, -32, 32, -40, 40 },
	HAND_CLEAR = 18,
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
	-- the user's, 2026-12-20); with no room there, this far from the pit's toward the landing (more tried).
	BRAVO_FRONT = vector.create(-1, 0, 0),
	BRAVO_FROM_HEAP = 70,
	BRAVO_OUT = { 50, 44, 56, 62, 38 },
	BRAVO_TURNS = { 0, 18, -18, 34, -34 },
	-- Then the floor the REACH_MAX leaves bare, so a player who runs off to any corner still has crystals near to pour
	-- their dead (a fifth of the dig was over 50 studs from any, its far corner 140): one more by the spot farthest
	-- from any crystal, until none is over FAR_GAP from one or FAR_MOST are in. Each on level floor clear FAR_ROOM past
	-- its foot, all of one height: never on a stair, at an edge or across a way through. Looked for round that spot
	-- out to FAR_LOOK, FAR_SIZE big.
	FAR_GAP = 44,
	FAR_MOST = 18,
	FAR_ROOM = 5,
	FAR_LOOK = { 0, 8, 14, 20, 26 },
	FAR_SIZE = NumberRange.new(1, 1.6),
	-- The looks: the meteor crystal's layout is its look mod 4 and its colourway its look // 4, so 0 to 3 are its four
	-- layouts in the violet one.
	LOOKS = 3,
})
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

-- How far apart two places are across the floor.
local function flat(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end
Field.Flat = flat

-- How far a crystal reaches on the floor.
function Field.FootOf(crystal: TCrystal): number
	return Tune.FOOT * crystal.Size
end

-- Whether every one of `crystals` has its foot's edge at least `room` from `at`.
function Field.IsClear(crystals: { TCrystal }, at: vector, room: number): boolean
	for _, crystal in crystals do
		if flat(at, crystal.At) < Tune.FOOT * crystal.Size + room then return false end
	end
	return true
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

-- Whether the floor `radius` round `feet` is all there, of one height: no wall, edge or stair in it.
local function isRoomy(nav: ArenaCore.TNavGrid, feet: vector, radius: number): boolean
	local cells = math.ceil(radius / nav.CellSize)
	local midX = math.round((feet.x - nav.OriginX) / nav.CellSize)
	local midZ = math.round((feet.z - nav.OriginZ) / nav.CellSize)
	for z = -cells, cells do
		for x = -cells, cells do
			if x * x + z * z > cells * cells then continue end
			local node = ArenaCore.StepTarget(nav, midX + x, midZ + z, feet.y)
			if node == ArenaCore.NO_NODE then return false end
			if math.abs(ArenaCore.NodeHeight(nav, node) - feet.y) > Tune.LEVEL then return false end
		end
	end
	return true
end

-- Every floor walked to from `from` (a crowd's own steps).
local function walkedFrom(nav: ArenaCore.TNavGrid, from: vector): { number }
	local start = ArenaCore.NodeAt(nav, from.x, from.y, from.z, 3)
	if start == ArenaCore.NO_NODE then return {} end
	local seen, queue, index = { [start] = true }, { start }, 1
	while queue[index] do
		local node = queue[index]
		index += 1
		for way = 0, 7 do
			local to = buffer.readi32(nav.NodeLinks, node * 32 + way * 4)
			if to < 0 or seen[to] then continue end
			seen[to] = true
			queue[#queue + 1] = to
		end
	end
	return queue
end

-- The crystals of the far floor (FAR_GAP), added to `crystals` where `keepsClear` lets one of that foot stand.
local function fillFar(
	nav: ArenaCore.TNavGrid,
	landingAt: vector,
	crystals: { TCrystal },
	random: Random,
	keepsClear: (feet: vector, foot: number) -> boolean
)
	local spots = {}
	local away = {}
	for i, node in walkedFrom(nav, landingAt) do
		local x, z = ArenaCore.NodeXZ(nav, node)
		local spot = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
		local nearest = math.huge
		for k, crystal in crystals do
			if k > BRAVO then nearest = math.min(nearest, flat(spot, crystal.At)) end
		end
		spots[i], away[i] = spot, nearest
	end

	for _ = 1, Tune.FAR_MOST * 3 do
		if #crystals >= Tune.COUNT + BRAVO + Tune.FAR_MOST then return end
		local far, farAway = nil, Tune.FAR_GAP
		for i, each in away do
			if each > farAway then
				far, farAway = i, each
			end
		end
		if not far then return end
		local wanted = spots[far]
		local size = random:NextNumber(Tune.FAR_SIZE.Min, Tune.FAR_SIZE.Max)
		local foot = Tune.FOOT * size
		local made: vector? = nil
		for _, out in Tune.FAR_LOOK do
			for turn = 0, if out == 0 then 0 else 11 do
				local angle = turn * math.pi / 6
				local x, z = wanted.x + math.cos(angle) * out, wanted.z + math.sin(angle) * out
				local feet = levelFloor(x, z, wanted.y, size)
				if not feet or not keepsClear(feet, foot) then continue end
				if not isRoomy(nav, feet, foot + Tune.FAR_ROOM) then continue end
				if not Field.IsClear(crystals, feet, foot + Tune.GAP) or not fits(feet, size) then continue end
				made = feet
				break
			end
			if made then break end
		end
		if made then
			local look = random:NextInteger(0, Tune.LOOKS)
			table.insert(crystals, { At = made, Yaw = random:NextNumber(0, math.pi * 2), Size = size, Look = look })
		end
		-- With no room there, its neighbourhood is left as it is.
		local from, reach = made or wanted, Tune.FAR_LOOK[#Tune.FAR_LOOK]
		for i, spot in spots do
			local distance = flat(spot, from)
			if made then
				away[i] = math.min(away[i], distance)
			elseif distance <= reach then
				away[i] = 0
			end
		end
	end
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

-- The crystal that raises the dig's first hand, and the hand's place (TutorialCore.DigPlaces): always as far from Mira,
-- `stand`, off to a side where `keepsClear` or something standing on the map refuses the way she looks. With no side free,
-- that way all the same: the scene needs it more than what is there. Floor only held (mapRoom) is no bar: straight out
-- from her the map keeps its room for a rest's pods, which the tutorial has none of, and turned from it the shot is
-- another one, the rest of the four in it.
local function digStone(stand: CFrame, keepsClear: (feet: vector, foot: number) -> boolean): (TCrystal, vector)
	local size = TutorialCore.DIG_STONE_SIZE
	local floorY = stand.Y
	local facing = math.atan2(-stand.LookVector.X, -stand.LookVector.Z)
	local function madeAt(feet: vector, turn: number): TCrystal
		local yaw = facing + turn + TutorialCore.DIG_STONE_TURN
		return { At = feet, Yaw = yaw, Size = size, Look = TutorialCore.DIG_STONE_LOOK }
	end
	for _, degrees in Tune.STONE_TURNS do
		local turn = math.rad(degrees)
		local handAt, stoneAt = TutorialCore.DigPlaces(stand, turn)
		local hand = levelFloor(handAt.X, handAt.Z, floorY, 0.5)
		local stone = levelFloor(stoneAt.X, stoneAt.Z, floorY, size)
		if not hand or not stone or not keepsClear(stone, Tune.FOOT * size) then continue end
		local reach = Tune.FOOT * size
		if not Foot.IsOpen(stone, reach) or not Foot.IsOpen(hand, 1) then continue end
		if not mapRoom.IsBare(stone, Vector3.new(reach * 2, Tune.HEIGHT * size, reach * 2), 0.6) then continue end
		if mapRoom.IsBare(hand, Vector3.new(4, 6, 4), 0.6) then return madeAt(stone, turn), hand end
	end
	local handAt, stoneAt = TutorialCore.DigPlaces(stand, 0)
	warn("[TutorialService] nowhere clear for the first hand's crystal: stood straight out from Mira")
	return madeAt(vector.create(stoneAt.X, floorY, stoneAt.Z), 0), vector.create(handAt.X, floorY, handAt.Z)
end

-- The floor under the crystal `i` walled and held.
local function wall(field: TField, i: number)
	local crystal = field.Crystals[i]
	local foot = Field.FootOf(crystal)
	field.Nodes[i] = Foot.Wall(crystal.At, foot * 0.9)
	mapRoom.Hold(`TutorialCrystal{i}`, crystal.At, foot)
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
	-- Bravo's four, back to back, Reyes's the nearest the pit, the ground open from them to it (the user's, 2026-12-20:
	-- the map thought round the end's scene).
	for _, spot in TutorialCore.BravoSpots(bravoAt3, pitAt3) do
		local floorY = ArenaCore.GetFloorY(spot.At.X, spot.At.Z, bravo.y + 4) or bravo.y
		table.insert(crystals, {
			At = vector.create(spot.At.X, floorY, spot.At.Z),
			Yaw = math.atan2(spot.Out.X, spot.Out.Z),
			Size = TutorialCore.BRAVO_SIZE,
			Look = 0,
		})
	end

	local hand: vector? = nil
	-- Whether one of the field's crystals of this `foot` at `feet` stands clear of the landing, of the ground before its
	-- door, of the pit, of Bravo, of the T-Rex's crack at them and of the first hand (once it has its place).
	local function keepsClear(feet: vector, foot: number): boolean
		if flat(feet, landingAt) < Tune.LANDING_CLEAR + foot then return false end
		local away = vector.create(feet.x - landingAt.x, 0, feet.z - landingAt.z)
		local distance = vector.magnitude(away)
		local cosine = if distance > 1e-3 then vector.dot(away / distance, door) else 1
		if distance < Tune.FRONT + foot and cosine > math.cos(Tune.FRONT_HALF) then return false end
		if flat(feet, pit) < Tune.REACH_MIN - 1e-3 then return false end
		if flat(feet, bravo) < Tune.BRAVO_CLEAR + foot then return false end
		if hand and flat(feet, hand) < Tune.HAND_CLEAR + foot then return false end
		return fromCrack(feet, crack) >= Tune.CHARGE_CLEAR + foot
	end

	local mira = TutorialCore.BravoSpots(bravoAt3, pitAt3)[TutorialCore.MIRA]
	local stone, handAt = digStone(CFrame.lookAt(mira.At, mira.At + mira.Out), keepsClear)
	table.insert(crystals, stone)
	hand = handAt

	local random = Random.new(Tune.SEED)
	for _ = 1, Tune.TRIES do
		if #crystals >= Tune.COUNT + BRAVO then break end
		local angle = random:NextNumber(0, math.pi * 2)
		local reach = random:NextNumber(Tune.REACH_MIN, Tune.REACH_MAX)
		local x, z = pit.x + math.cos(angle) * reach, pit.z + math.sin(angle) * reach
		local size = if random:NextNumber() < Tune.BIG_SHARE
			then Tune.BIG_SIZE
			else random:NextNumber(Tune.SIZE_MIN, Tune.SIZE_MAX)
		local feet = levelFloor(x, z, landingAt.y, size)
		if not feet then continue end
		local foot = Tune.FOOT * size
		if not keepsClear(feet, foot) then continue end
		if not Field.IsClear(crystals, feet, foot + Tune.GAP) or not fits(feet, size) then continue end
		local look = random:NextInteger(0, Tune.LOOKS)
		table.insert(crystals, { At = feet, Yaw = random:NextNumber(0, math.pi * 2), Size = size, Look = look })
	end

	fillFar(ArenaCore.Nav, landingAt, crystals, random, keepsClear)
	-- The field is laid round where the four stood; their crystals then come up apart from each other
	-- (TutorialCore.BravoCrystals), so moving those never lays another field.
	for i, crystal in TutorialCore.BravoCrystals(bravoAt3, pitAt3) do
		local floorY = ArenaCore.GetFloorY(crystal.At.X, crystal.At.Z, bravo.y + 4) or bravo.y
		crystals[i] = {
			At = vector.create(crystal.At.X, floorY, crystal.At.Z),
			Yaw = crystal.Yaw,
			Size = TutorialCore.BRAVO_SIZE,
			Look = (TutorialCore.BravoCluster(i)),
		}
	end

	local field: TField = {
		Crystals = crystals,
		Bravo = bravo,
		Reyes = crystals[1].At,
		Pit = pit,
		Crack = crack,
		Nodes = {},
	}
	-- Bravo's own are walled only once they stand (WallBravo): in the intro's dig the dead close on Bravo there.
	for i = BRAVO + 1, #crystals do
		wall(field, i)
	end
	return field
end

-- Bravo's four crystals stand (the intro's cut to the station): their floor walled and held, once.
function Field.WallBravo(field: TField)
	for i = 1, BRAVO do
		if not field.Nodes[i] then wall(field, i) end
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
