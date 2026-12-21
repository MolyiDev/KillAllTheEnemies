-- A boss's arrival (PlanBosses.md): it is placed on a stage facing the party, shown to everyone, and the whole match
-- is held at once while its intro plays (BossIntroController, CutsceneService), every time a boss comes on. Nobody can
-- be hurt while it plays (CharacterService), nor for SHIELD_SECONDS once it lets go, anyone joining meanwhile is simply
-- held with the rest, and the squad can hold to skip it.
--
-- The stage is picked here, not kept per map: a spot round the party with floor for the walk-in and the body, nobody
-- standing in it, whose intro shots (BossesCore.INTRO_SHOTS) see the boss past the arena, so every map's intro
-- frames it. What still stands in a shot, each client takes out of its own view (Client/Utils/clearView). The one
-- exception is a boss with a Rebuild on a map holding its fossil heap (the T-Rex on the Fossil Dig): it rises out of
-- the heap where it lies, and whoever stands in the heap is thrown clear on the crystal's first beat (unless its
-- caller asks for the walk-in: Arrive's `isWalkIn`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EnemiesService = require(script.Parent.EnemiesService)
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkBosses = Network.Server.Bosses

local ENEMIES = DataCore.Enemies.ById
local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.Humanoid):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- Stages tried round the party's middle: these distances, this many directions each. The first is the one wanted.
	RADII = table.freeze({ 50, 40, 62 }),
	DIRECTIONS = 12,
	-- A stage's floor is within this of the party's.
	LEVEL = 6,
	-- The body and its walk-in need floor here, in its own frame (x right, z ahead), each within FLOOR_MATCH of the
	-- stage's: its width, from the tail at the walk-in's start to the snout.
	ROOM_X = table.freeze({ -10, 0, 10 }),
	ROOM_Z = table.freeze({ -32.5, -20, -7.5, 5, 17.5, 25 }),
	FLOOR_MATCH = 2.5,
	-- Nothing walls the floor this far round each of those (navFoot): about half the samples' spacing, so a crystal
	-- between two is seen.
	ROOM_OPEN = 6,
	-- The arena in every key of every shot (BossesCore.ShotsBlocked) costs this many floor samples a shot.
	SHOT_COST = 3,
	-- A player standing in the body's room (ROOM_X, ROOM_Z), or within ROOM_CLEAR of it, is walked through: each
	-- costs this many.
	ROOM_CLEAR = 4,
	PLAYER_COST = 6,
	-- A stage's floor is looked for from this far over the party's.
	PROBE_UP = 20,
	-- Whoever stands within HEAP_IN of the heap's footprint as it rises is thrown out past its edge by HEAP_OUT, onto
	-- floor within HEAP_LEVEL over the pit's (its steps), never under it.
	HEAP_IN = 2,
	HEAP_OUT = 6,
	HEAP_LEVEL = 9,
	-- A floor this far under the pit's still counts as the pit's (its cells are not all one height).
	HEAP_UNDER = 0.5,
	-- Everybody standing is unhurt this long once the intro lets the match go (or the boss comes on, with none): time
	-- to see where it stands and get clear of what came on with it.
	SHIELD_SECONDS = 3,
})

local BossIntroService = {}

-- Where everyone standing has their feet, as PickStage last found them.
local party: { vector } = {}
-- The boss whose intro holds the match now: its end shields the squad. A run reset lets the hold go with no end, and
-- takes the boss with it.
local introBoss: any? = nil

-- Where the party stands: the middle of everyone standing (kept in `party`), nil for nobody.
local function partyMiddle(): vector?
	local sum = vector.zero
	local count = 0
	table.clear(party)
	for _, rootPart, humanoid in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		sum += feet
		count += 1
		party[count] = feet
	end

	return if count > 0 then sum / count else nil
end

-- How good a stage `enemyData` has at `stage` (its floor at `floorY`): the floor its room has, less the players in
-- it and the arena in its shots.
local function scoreStage(stage: CFrame, floorY: number, enemyData: TData.TEnemy): number
	local score = 0
	for _, x in Tune.ROOM_X do
		for _, z in Tune.ROOM_Z do
			local point = stage:PointToWorldSpace(Vector3.new(x, 0, z))
			local y = ArenaCore.GetFloorY(point.X, point.Z, floorY + Tune.LEVEL)
			if not y or math.abs(y - floorY) > Tune.FLOOR_MATCH then continue end
			-- Floor something stands on (navFoot: a crystal, a pod, a chest) is no room: it would walk through it.
			if Foot.IsOpen(vector.create(point.X, y, point.Z), Tune.ROOM_OPEN) then
				score += 1
			end
		end
	end

	local roomX, roomZ = Tune.ROOM_X, Tune.ROOM_Z
	local side = roomX[#roomX] + Tune.ROOM_CLEAR
	local back, front = roomZ[1] - Tune.ROOM_CLEAR, roomZ[#roomZ] + Tune.ROOM_CLEAR
	for _, feet in party do
		local at = stage:PointToObjectSpace(feet :: any)
		if math.abs(at.X) <= side and at.Z >= back and at.Z <= front then
			score -= Tune.PLAYER_COST
		end
	end

	local kit = enemyData.Boss
	local shots = BossesCore.INTRO_SHOTS[enemyData.AnimationSet]
	if not shots or not kit then return score end
	local keyScale = BossesCore.INTRO_KEY_SCALES[enemyData.AnimationSet] or 1
	local frame = BossesCore.IntroFrame(stage, kit.Intro)

	return score - Tune.SHOT_COST * #shots * BossesCore.ShotsBlocked(shots, frame, keyScale)
end

-- (feet, yaw) for `enemyData`'s stage: facing the party from round it, where the most room and the clearest shots are.
function BossIntroService.PickStage(enemyData: TData.TEnemy): (vector?, number)
	local middle = partyMiddle()
	if not middle then return nil, 0 end
	local best: vector? = nil
	local bestYaw, bestScore = 0, -math.huge

	for _, radius in Tune.RADII do
		for i = 0, Tune.DIRECTIONS - 1 do
			local angle = i / Tune.DIRECTIONS * 2 * math.pi
			local x, z = middle.x + math.sin(angle) * radius, middle.z + math.cos(angle) * radius
			local y = ArenaCore.GetFloorY(x, z, middle.y + Tune.PROBE_UP)
			if not y or math.abs(y - middle.y) > Tune.LEVEL then continue end
			-- Facing the party: the yaw whose forward points from the stage at the middle.
			local yaw = math.atan2(middle.x - x, middle.z - z)
			local stage = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
			-- Ties go to the first distance tried.
			local score = scoreStage(stage, y, enemyData)
			if score <= bestScore then continue end
			bestScore = score
			best = vector.create(x, y, z)
			bestYaw = yaw
		end
	end

	return best, bestYaw
end

-- Where a body at `at` (in the heap's frame `frame`) is thrown to: past the nearest of the heap's sides that has floor
-- there, along the edge from where it stood. nil with no floor on any side.
local function clearOf(frame: CFrame, at: Vector3, floorY: number): Vector3?
	local half = BossesCore.HEAP_SIZE / 2
	local outX, outZ = half.X + Tune.HEAP_OUT, half.Z + Tune.HEAP_OUT
	local alongX, alongZ = math.clamp(at.X, -half.X, half.X), math.clamp(at.Z, -half.Z, half.Z)
	local from = Vector3.new(at.X, 0, at.Z)
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, side in
		{
			Vector3.new(outX, 0, alongZ),
			Vector3.new(-outX, 0, alongZ),
			Vector3.new(alongX, 0, outZ),
			Vector3.new(alongX, 0, -outZ),
		}
	do
		local distance = (side - from).Magnitude
		if distance >= bestDistance then continue end
		local world = frame:PointToWorldSpace(side)
		local y = ArenaCore.GetFloorY(world.X, world.Z, floorY + Tune.HEAP_LEVEL)
		if not y or y < floorY - Tune.HEAP_UNDER then continue end
		bestDistance = distance
		best = Vector3.new(world.X, y, world.Z)
	end

	return best
end

-- Everybody standing in `heap` (or nearly) is thrown clear past its nearest edge onto the floor there, and told so.
local function throwClear(heap: Model)
	local frame = (heap.PrimaryPart :: BasePart).CFrame
	local floorY = (frame * BossesCore.HEAP_ROOT).Y
	local half = BossesCore.HEAP_SIZE / 2
	for characterEntity, rootPart, humanoid in CharactersQuery do
		local at = frame:PointToObjectSpace(getCharacterFeet(rootPart, humanoid, 0) :: any)
		if math.abs(at.X) > half.X + Tune.HEAP_IN or math.abs(at.Z) > half.Z + Tune.HEAP_IN then continue end
		local player = getPlayerFromCharacterEntity(characterEntity)
		local landing = if player then clearOf(frame, at, floorY) else nil
		if player and landing then ServerNetworkBosses.ThrownClear.FireAll(player, landing) end
	end
end

-- Spawns boss `dataId` on its stage and plays its intro for everyone. Returns its entity, or nil when it could not
-- (no room, nobody standing). Waits on nothing: the caller holds the spawn while an upgrade hand is open. `isWalkIn`:
-- its walk-in Intro on a stage round the party even where the map holds its heap (the tutorial's T-Rex, up since the
-- dig).
function BossIntroService.Arrive(dataId: number, healthScale: number?, damageScale: number?, isWalkIn: boolean?): any?
	local enemyData = ENEMIES[dataId]
	if not enemyData then return nil end
	local kit = enemyData.Boss
	local heap = if kit and kit.Rebuild and not isWalkIn then BossesCore.FindHeap() else nil
	local position: vector?, yaw = nil, 0
	if heap then
		local stage
		stage, yaw = BossesCore.HeapStage(heap)
		position = stage.Position :: any
	else
		position, yaw = BossIntroService.PickStage(enemyData)
	end
	if not position then return nil end
	local instanceId, entity = EnemiesService.Spawn(dataId, position, healthScale, damageScale, 1)
	if not instanceId or not entity then return nil end
	EnemyWorld:set(entity, Components.Yaw, yaw)
	EnemiesService.ShowBodyToEveryone(instanceId)

	if not kit then
		CharacterService.ShieldAll(Tune.SHIELD_SECONDS)
		return entity
	end
	ServerNetworkBosses.Intro.FireAll(instanceId, dataId, position :: any, yaw, heap ~= nil)
	CutsceneService.Play(BossesCore.IntroSeconds(if heap and kit.Rebuild then kit.Rebuild else kit.Intro))
	if heap then throwClear(heap) end
	introBoss = entity
	return entity
end

-- Run out, skipped or cut short by another scene: the fight starts now.
CutsceneService.OnEnded:Connect(function()
	local boss = introBoss
	introBoss = nil
	if not boss or not EnemyWorld:contains(boss) then return end
	CharacterService.ShieldAll(Tune.SHIELD_SECONDS)
end)

return Ignis.Register(BossIntroService)
