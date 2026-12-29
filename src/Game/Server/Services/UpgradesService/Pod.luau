-- Where the upgrade pod lands and what its landing does. Where: a random floor a short walk from the nearest player
-- (NEAR_MIN to NEAR_MAX studs by path) that some player's field reaches, runs level across its foot, leaves room for
-- its body and a walk up to every face, keeps its prompts' reach off a chest's (one key would press both; by a weapon
-- pad, the pad's prompt shrinks and comes first instead: the client's padPrompt) and stands clear of every player (with
-- none, the nearest round the party, else anywhere on the map). How far each player walks to it (WalkSeconds) is added
-- to their heat (UpgradesService), so a far landing costs nobody the hot pick (the user, 2026-12-12: "that's not skill,
-- that's luck"). Its landing throws the monsters round it out and up (dealt a Basic's whole health by nobody, so it
-- pays nothing) and hurts no player: it is a gift. Its dome going up throws out whatever stands under it, and its going
-- down shoves back the crowd pressed on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.EnemyMovementService)
local NavService = require(script.Parent.Parent.NavService)
local arenaMap = require(script.Parent.Parent.Parent.Utils.arenaMap)
local mapRoom = require(script.Parent.Parent.Parent.Utils.mapRoom)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- An R6 root's middle over its feet.
	ROOT_HEIGHT = 3,
	-- The spot is a random nav node NEAR_MIN to NEAR_MAX studs by path from the nearest player, tried NODE_TRIES times;
	-- with none good, it is looked for in rings round the players' average, RING_STEP studs apart out to RING_MOST,
	-- RING_SAMPLES a ring; with none there either, a random node anywhere.
	NODE_TRIES = 200,
	NEAR_MIN = 25,
	NEAR_MAX = 80,
	-- Of a map's own places for it, how many of the nearest it may come to.
	KEPT_NEAREST = 3,
	-- A player's walk, studs a second (MovementController's BASE_WALK_SPEED): what a path to the pod takes.
	WALK_SPEED = 22,
	RING_STEP = 4,
	RING_MOST = 48,
	RING_SAMPLES = 12,
	-- Its middle stands CLEAR studs (flat) from every standing player: its foot and a step.
	CLEAR = UpgradesCore.POD_RADIUS + 3,
	-- A floor is looked for on the nav grid from FLOOR_LOOK over the height asked, kept within FLOOR_DROP of it, and
	-- runs level (within LEVEL) under its foot.
	FLOOR_LOOK = 3,
	FLOOR_DROP = 10,
	LEVEL = 1,
	-- Its room clear of the map's parts (mapRoom: the grid alone misses a wall thinner than a cell): its body, BODY_LIFT
	-- over its floor, and a lane PATH_WIDE across and a player tall through each pair of facing faces out to PATH_REACH
	-- from its middle (where a player picks, its open ramps 12.5 out), PATH_LIFT over the floor (a step a player takes).
	BODY_ROOM = Vector3.new(9, 13.5, 9),
	BODY_LIFT = 1.2,
	PATH_REACH = 13,
	PATH_WIDE = 6,
	PATH_TALL = 5,
	PATH_LIFT = 2,
	-- In front of each face, FACE_STAND studs from its middle: a floor some player's field reaches within a step of its
	-- own, so every card and the die can be walked to.
	FACE_STAND = 10,
	-- Its landing throws the monsters within BLAST_RADIUS (flat, BLAST_HEIGHT up or down): dealt BLAST_DAMAGE times the
	-- wave's health scale, the ones left tossed THROW_UP and pushed THROW_PUSH studs away.
	BLAST_RADIUS = 11,
	BLAST_HEIGHT = 10,
	BLAST_DAMAGE = 50,
	THROW_UP = 30,
	THROW_PUSH = 14,
	-- Its dome going up throws each body under it DOME_CLEAR studs past its wall (and DOME_UP up); its going down shoves
	-- the bodies within DOME_REACH studs of its wall BURST_PUSH studs out and BURST_UP up, hurting nothing.
	DOME_CLEAR = 3,
	DOME_UP = 18,
	DOME_REACH = 7,
	BURST_PUSH = 12,
	BURST_UP = 22,
})

-- Its foot's edge, where the floor must run level and be open.
local FOOTPRINT = table.create(8)
for k = 1, 8 do
	local angle = (k - 1) * math.pi / 4
	FOOTPRINT[k] = vector.create(math.cos(angle), 0, math.sin(angle)) * (UpgradesCore.POD_RADIUS - 0.5)
end

-- Its two lanes, each through a pair of facing faces (along its yaw's X and Z).
local PATH_ALONG = Vector3.new(Tune.PATH_REACH * 2, Tune.PATH_TALL, Tune.PATH_WIDE)
local PATH_ACROSS = Vector3.new(Tune.PATH_WIDE, Tune.PATH_TALL, Tune.PATH_REACH * 2)

local COST_TO_STUDS = ArenaCore.CELL_SIZE / ArenaCore.COST_ORTHOGONAL

local Pod = {}

local reusableBodies: { any } = {}
local reusableOne: { any } = {}

-- The floor at `x`, `z` near height `y` on the nav grid and its node, or nil off it.
local function floorNear(nav: any, x: number, y: number, z: number): (vector?, number)
	local node = ArenaCore.NodeAt(nav, x, y + Tune.FLOOR_LOOK, z, 0)
	if node == ArenaCore.NO_NODE then return nil, node end
	local height = ArenaCore.NodeHeight(nav, node)
	if math.abs(height - y) > Tune.FLOOR_DROP then return nil, node end
	return vector.create(x, height, z), node
end

-- Whether some player's field reaches `node`.
local function isReached(node: number): boolean
	for _, field in NavService.CharacterFields do
		if field.IsReady and buffer.readu32(field.Dist, node * 4) ~= NavService.INF then return true end
	end

	return false
end

-- The way its first face looks (rad) on `at`: the middle card's face (the second) at the player nearest it, the
-- reroll's (the fourth) away from them. Face k looks along yaw + (k - 1) quarter turns.
local function yawAt(at: vector, feet: { vector }): number
	local nearest, nearestDistance = feet[1], math.huge
	for _, foot in feet do
		local distance = vector.magnitude(foot - at)
		if distance < nearestDistance then
			nearest, nearestDistance = foot, distance
		end
	end
	local toward = nearest - at

	return math.atan2(toward.z, toward.x) - math.pi / 2
end

-- Whether a player can walk up to each of its faces on `at`, turned `yaw`: a floor some field reaches in front of each.
local function isEveryFaceReached(nav: any, at: vector, yaw: number): boolean
	for k = 0, 3 do
		local angle = yaw + k * math.pi / 2
		local x, z = at.x + math.cos(angle) * Tune.FACE_STAND, at.z + math.sin(angle) * Tune.FACE_STAND
		local node = ArenaCore.NodeAt(nav, x, at.y + ArenaCore.MAX_STEP, z, 0)
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then return false end
		if math.abs(ArenaCore.NodeHeight(nav, node) - at.y) > ArenaCore.MAX_STEP then return false end
		if not isReached(node) then return false end
	end

	return true
end

-- Whether nothing of the map stands in its body or its lanes on `at`, turned `yaw`, and no chest's prompt reach comes
-- near its own.
local function hasRoom(at: vector, yaw: number): boolean
	-- Its faces look along (cos, sin) of yaw in XZ; CFrame.Angles(0, -yaw, 0) turns +X that way.
	local turn = -yaw
	return mapRoom.IsClear(at, Tune.BODY_ROOM, Tune.BODY_LIFT, turn, UpgradesCore.POD_REACH)
		and mapRoom.IsClear(at, PATH_ALONG, Tune.PATH_LIFT, turn)
		and mapRoom.IsClear(at, PATH_ACROSS, Tune.PATH_LIFT, turn)
end

-- Whether the pod may stand on `at` (its node `node`): some player's field reaches it, nothing walls it, its floor runs
-- level and open under its whole foot, every standing player is clear of it, every face can be walked up to and the
-- map leaves room for it (the last two asked with the way it would face).
local function isGood(nav: any, at: vector, node: number, feet: { vector }): boolean
	if buffer.readu8(NavService.Blocked, node) ~= 0 then return false end
	if not isReached(node) then return false end

	for _, offset in FOOTPRINT do
		local other = ArenaCore.NodeAt(nav, at.x + offset.x, at.y + Tune.LEVEL, at.z + offset.z, 0)
		if other == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, other) ~= 0 then return false end
		if math.abs(ArenaCore.NodeHeight(nav, other) - at.y) > Tune.LEVEL then return false end
	end

	for _, foot in feet do
		local dx, dz = foot.x - at.x, foot.z - at.z
		if dx * dx + dz * dz < Tune.CLEAR * Tune.CLEAR then return false end
	end

	local yaw = yawAt(at, feet)
	return isEveryFaceReached(nav, at, yaw) and hasRoom(at, yaw)
end

-- Studs by path from `node` to the nearest player whose field reaches it (math.huge for none).
local function nearestPath(node: number): number
	local nearest = NavService.INF
	for _, field in NavService.CharacterFields do
		if field.IsReady then nearest = math.min(nearest, buffer.readu32(field.Dist, node * 4)) end
	end

	return if nearest == NavService.INF then math.huge else nearest * COST_TO_STUDS
end

-- A good floor drawn at random over the whole map, within NEAR_MIN to NEAR_MAX of the nearest player by path when
-- `isNear`, or nil after NODE_TRIES draws.
local function floorOverMap(nav: any, feet: { vector }, random: Random, isNear: boolean): vector?
	for _ = 1, Tune.NODE_TRIES do
		local node = random:NextInteger(0, nav.NodeCount - 1)
		if isNear then
			local path = nearestPath(node)
			if path < Tune.NEAR_MIN or path > Tune.NEAR_MAX then continue end
		end
		local x, z = ArenaCore.NodeXZ(nav, node)
		local floor = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
		if isGood(nav, floor, node, feet) then return floor end
	end

	return nil
end

-- The nearest good floor on rings round the players' average, or nil out to RING_MOST.
local function floorNearParty(nav: any, feet: { vector }, random: Random): vector?
	local sum = vector.zero
	for _, foot in feet do
		sum += foot
	end
	local middle = sum / #feet

	for ring = 1, Tune.RING_MOST / Tune.RING_STEP do
		local reach = ring * Tune.RING_STEP
		local turn = random:NextNumber(0, 2 * math.pi)
		for k = 1, Tune.RING_SAMPLES do
			local angle = turn + (k - 1) * 2 * math.pi / Tune.RING_SAMPLES
			local x, z = middle.x + math.cos(angle) * reach, middle.z + math.sin(angle) * reach
			-- Each ring is looked for at every player's height in turn: a party split between a floor and a deck
			-- averages to the air between them.
			for _, foot in feet do
				local floor, node = floorNear(nav, x, foot.y, z)
				if floor and isGood(nav, floor, node, feet) then return floor end
			end
		end
	end

	return nil
end

-- The floor it takes at one of them: its hole and the ways up to it.
local KEPT_ROOM = 12
-- Which of the map's places it came to last.
local lastKept = 0

-- One of the places the map keeps for it (a rock roof's, where it drills through): any of the KEPT_NEAREST to the players past
-- NEAR_MIN studs, never the last one again nor one the mission's drill stands on or by (or has just gone down through).
-- Nil on a map that keeps none.
local function keptFloor(random: Random): vector?
	local nav = ArenaCore.Nav
	local floors: { vector } = {}
	local open: { { Index: number, Path: number } } = {}
	local spare = 1
	while true do
		local index = #floors + 1
		local frame = arenaMap.PlaceOf(`Upgrade{index}`)
		if not frame then break end
		local at = frame.Position
		local floor = vector.create(at.X, at.Y, at.Z)
		floors[index] = floor
		local path = math.huge
		if nav and nav.NodeCount > 0 then
			local _, node = floorNear(nav, floor.x, floor.y, floor.z)
			if node ~= ArenaCore.NO_NODE then path = nearestPath(node) end
		end
		if arenaMap.IsGivenUp(`Upgrade{index}`) then continue end
		if index == lastKept or mapRoom.IsHeldBy("MegaDrill", floor, KEPT_ROOM) then continue end
		spare = index
		if path >= Tune.NEAR_MIN then table.insert(open, { Index = index, Path = path }) end
	end
	if #floors == 0 then return nil end
	table.sort(open, function(a, b)
		return a.Path < b.Path
	end)
	local most = math.min(#open, Tune.KEPT_NEAREST)
	lastKept = if most > 0 then open[random:NextInteger(1, most)].Index else spare
	return floors[lastKept]
end

-- Where it lands and the way its first face looks (rad, yawAt), or nil with nobody standing or no floor found.
function Pod.Spot(random: Random): (vector?, number)
	local feet: { vector } = {}
	for _, root in CharactersQuery do
		local position = root.Position
		feet[#feet + 1] = vector.create(position.X, position.Y - Tune.ROOT_HEIGHT, position.Z)
	end
	if #feet == 0 then return nil, 0 end

	-- Square to its hole's broken slabs.
	local kept = keptFloor(random)
	if kept then return kept, math.round(yawAt(kept, feet) / (math.pi / 2)) * math.pi / 2 end

	local nav = ArenaCore.Nav
	local at: vector?
	if nav and nav.NodeCount > 0 then
		at = floorOverMap(nav, feet, random, true)
			or floorNearParty(nav, feet, random)
			or floorOverMap(nav, feet, random, false)
	else
		-- No grid (a bare test place): beside the first player.
		at = feet[1] + vector.create(Tune.CLEAR + 2, 0, 0)
	end
	if not at then return nil, 0 end

	return at, yawAt(at, feet)
end

-- Seconds the character `characterId` walks to the pod on `at` by its field (0 when it does not reach it).
function Pod.WalkSeconds(at: vector, characterId: number): number
	local nav = ArenaCore.Nav
	local field = NavService.CharacterFields[characterId]
	if not nav or not field or not field.IsReady then return 0 end
	local node = ArenaCore.NodeAt(nav, at.x, at.y + Tune.FLOOR_LOOK, at.z, 0)
	if node == ArenaCore.NO_NODE then return 0 end
	local cost = buffer.readu32(field.Dist, node * 4)
	if cost == NavService.INF then return 0 end

	return cost * COST_TO_STUDS / Tune.WALK_SPEED
end

local function collectBody(enemyEntity: any)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- The bodies within `reach` (flat) of `at` and BLAST_HEIGHT of its floor, but an event's and a boss.
local function bodiesNear(at: vector, reach: number): { any }
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.x, at.z, reach, collectBody)
	for i = #reusableBodies, 1, -1 do
		local enemyEntity = reusableBodies[i]
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local isEvent = not enemyData or enemyData.IsProp or enemyData.Treasure ~= nil
		local isOut = not position or math.abs(position.y - at.y) > Tune.BLAST_HEIGHT
		if isEvent or isOut or EnemyWorld:has(enemyEntity, Tags.Boss) then table.remove(reusableBodies, i) end
	end
	return reusableBodies
end

-- Each of `bodies` shoved `studs` (or, past `radius`, `studs` past it) away from `at` and tossed `up`.
local function throwOut(bodies: { any }, at: vector, radius: number, studs: number, up: number)
	if #bodies == 0 then return end
	EnemyMovementService.Throw(bodies, up)
	for _, enemyEntity in bodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - at
		local flat = vector.create(away.x, 0, away.z)
		local distance = vector.magnitude(flat)
		reusableOne[1] = enemyEntity
		local direction = if distance > 1e-3 then flat else vector.create(1, 0, 0)
		EnemyMovementService.Push(reusableOne, direction, if radius > 0 then radius - distance + studs else studs, true)
	end
end

-- Its landing at `at` in wave `round`: every monster round it but an event's body or a boss dealt a Basic's health by
-- nobody, the ones left thrown out and up, each away from it.
function Pod.Blast(at: vector, round: number)
	local healthScale = RoundCore.GetScales(math.max(round, 1))
	local bodies = bodiesNear(at, Tune.BLAST_RADIUS)
	if #bodies == 0 then return end
	EnemiesService.DamageMultiple(nil, bodies, Tune.BLAST_DAMAGE * healthScale)

	for i = #bodies, 1, -1 do
		if not EnemyWorld:contains(bodies[i]) then table.remove(bodies, i) end
	end
	throwOut(bodies, at, 0, Tune.THROW_PUSH, Tune.THROW_UP)
	table.clear(bodies)
end

-- Its dome of `radius` going up at `at`: every body under it thrown out past its wall (its floor is walled after, and
-- a body left on it walks out: enemiesUpdate's wayOut).
function Pod.RaiseDome(at: vector, radius: number)
	local bodies = bodiesNear(at, radius)
	throwOut(bodies, at, radius, Tune.DOME_CLEAR, Tune.DOME_UP)
	table.clear(bodies)
end

-- Its dome of `radius` at `at` going down: the crowd pressed on it shoved back, so whoever was inside is not stood in
-- a wall of bodies. Nothing is hurt.
function Pod.BurstDome(at: vector, radius: number)
	local bodies = bodiesNear(at, radius + Tune.DOME_REACH)
	throwOut(bodies, at, 0, Tune.BURST_PUSH, Tune.BURST_UP)
	table.clear(bodies)
end

return Pod
