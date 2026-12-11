-- Where the upgrade pod lands and what its landing does. Where: the plain average of the standing players' feet (which
-- leans toward the bigger group by itself), moved to the nearest floor some player's field reaches that runs level
-- across its foot and stands clear of every player. Its landing throws the monsters round it out and up (dealt a
-- Basic's whole health by nobody, so it pays nothing) and hurts no player: it is a gift. Its dome going up throws out
-- whatever stands under it, and its going down shoves back the crowd pressed on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.EnemyMovementService)
local NavService = require(script.Parent.Parent.NavService)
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
	-- The spot is looked for in rings round the average, RING_STEP studs apart out to RING_MOST, RING_SAMPLES a ring.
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

-- Whether the pod may stand on `at` (its node `node`): some player's field reaches it, nothing walls it, its floor runs
-- level and open under its whole foot, and every standing player is clear of it.
local function isGood(nav: any, at: vector, node: number, feet: { vector }): boolean
	if buffer.readu8(NavService.Blocked, node) ~= 0 then return false end
	local isReached = false
	for _, field in NavService.CharacterFields do
		if field.IsReady and buffer.readu32(field.Dist, node * 4) ~= NavService.INF then
			isReached = true
			break
		end
	end
	if not isReached then return false end

	for _, offset in FOOTPRINT do
		local other = ArenaCore.NodeAt(nav, at.x + offset.x, at.y + Tune.LEVEL, at.z + offset.z, 0)
		if other == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, other) ~= 0 then return false end
		if math.abs(ArenaCore.NodeHeight(nav, other) - at.y) > Tune.LEVEL then return false end
	end

	for _, foot in feet do
		local dx, dz = foot.x - at.x, foot.z - at.z
		if dx * dx + dz * dz < Tune.CLEAR * Tune.CLEAR then return false end
	end

	return true
end

-- Where it lands and the way its first face looks (rad), or nil with nobody standing or no floor found. The middle
-- card's face (the second) looks at the player nearest the spot, the reroll's (the fourth) away from them.
function Pod.Spot(random: Random): (vector?, number)
	local feet: { vector } = {}
	local sum = vector.zero
	for _, root in CharactersQuery do
		local position = root.Position
		local foot = vector.create(position.X, position.Y - Tune.ROOT_HEIGHT, position.Z)
		feet[#feet + 1] = foot
		sum += foot
	end
	if #feet == 0 then return nil, 0 end
	local middle = sum / #feet

	local nav = ArenaCore.Nav
	local at: vector? = nil
	if nav and nav.NodeCount > 0 then
		for ring = 1, Tune.RING_MOST / Tune.RING_STEP do
			local reach = ring * Tune.RING_STEP
			local turn = random:NextNumber(0, 2 * math.pi)
			for k = 1, Tune.RING_SAMPLES do
				local angle = turn + (k - 1) * 2 * math.pi / Tune.RING_SAMPLES
				-- Each ring is looked for at every player's height in turn: a party split between a floor and a deck
				-- averages to the air between them.
				for _, foot in feet do
					local floor, node =
						floorNear(nav, middle.x + math.cos(angle) * reach, foot.y, middle.z + math.sin(angle) * reach)
					if floor and isGood(nav, floor, node, feet) then
						at = floor
						break
					end
				end
				if at then break end
			end
			if at then break end
		end
	else
		-- No grid (a bare test place): beside the first player.
		at = feet[1] + vector.create(Tune.CLEAR + 2, 0, 0)
	end
	if not at then return nil, 0 end

	local nearest, nearestDistance = feet[1], math.huge
	for _, foot in feet do
		local distance = vector.magnitude(foot - at)
		if distance < nearestDistance then
			nearest, nearestDistance = foot, distance
		end
	end
	local toward = nearest - at
	-- Face k looks along yaw + (k - 1) quarter turns; the second at the nearest player.
	local yaw = math.atan2(toward.z, toward.x) - math.pi / 2

	return at, yaw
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
	EnemyMovementService.Toss(bodies, up)
	for _, enemyEntity in bodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - at
		local flat = vector.create(away.x, 0, away.z)
		local distance = vector.magnitude(flat)
		reusableOne[1] = enemyEntity
		local direction = if distance > 1e-3 then flat else vector.create(1, 0, 0)
		EnemyMovementService.Push(reusableOne, direction, if radius > 0 then radius - distance + studs else studs)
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
