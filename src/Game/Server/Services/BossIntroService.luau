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
--
-- A boss with a story scene for its entrance (TEnemyBoss.EntranceScene) comes in that instead of its Intro, on the place
-- the scene was made for where the map has it (StoryScenesCore.StageOf), else on a stage picked as for any boss. Whoever
-- and whatever stands where it ends is moved clear, onto open floor. It plays once a run, and the Spider Queen's in her own
-- cave alone (StoryScenesCore.EntranceOf): any other time the boss comes in its Intro.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EnemiesService = require(script.Parent.EnemiesService)
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local arenaMap = require(ServerScriptService.Server.Utils.arenaMap)
local coreGiant = require(ServerScriptService.Server.Utils.coreGiant)
local watching = require(ServerScriptService.Server.Utils.watching)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local playerPresence = require(ReplicatedStorage.GlobalShared.Utils.playerPresence)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkBosses = Network.Server.Bosses
local ServerNetworkMissions = NetworkMeta.Server.Missions
local ClientNetworkMissions = NetworkMeta.Client.Missions

local ENEMIES = DataCore.Enemies.ById
local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.Humanoid):with(Tags.Character, Tags.Alive):cached()
local EnemiesQuery = EnemyWorld:query(Components.Position, Components.Data):with(Tags.Enemy):cached()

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
	-- Out of a story entrance's room: a player is stood CLEAR_OUT past its edge and a monster up to CLEAR_SPREAD further,
	-- on open floor (CLEAR_OPEN round it), tried CLEAR_STEP further out each time, CLEAR_TRIES times.
	CLEAR_OUT = 5,
	CLEAR_SPREAD = 12,
	CLEAR_OPEN = 2.5,
	CLEAR_STEP = 7,
	CLEAR_TRIES = 5,
})

local BossIntroService = {}

-- (enemyEntity, enemyData), a boss of a round spawned and no client told of its arrival yet: what it comes on wearing
-- (the armor its ambushes cracked) is set here.
BossIntroService.OnArriving = Signal.new()
-- (sceneId, instanceId), a story scene about to be sent: whoever it moves is moved before any client begins it.
BossIntroService.OnScene = Signal.new()

-- Where everyone standing has their feet, as PickStage last found them.
local party: { vector } = {}
-- The boss whose intro holds the match now: its end shields the squad. A run reset lets the hold go with no end, and
-- takes the boss with it.
local introBoss: any? = nil
-- The bosses (data Ids) that have come in this run.
local hasCome: { [number]: true } = {}
-- The story scene each player's client last said it has ready (Missions.StoryReady), and the one sent that waits for them
-- all, with the real seconds it still may.
local readyFor: { [Player]: number } = {}
local waiting: { Scene: number, Left: number }? = nil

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

-- The frame story scene `sceneId` plays in: where it was made for on this map, else laid so that its boss ends on a stage
-- picked for `enemyData` round the party (nil with nobody standing).
function BossIntroService.SceneStage(sceneId: number, enemyData: TData.TEnemy): CFrame?
	local mapName = arenaMap.Placed()
	local kept = if mapName then StoryScenesCore.StageOf(sceneId, mapName) else nil
	if kept then return kept end
	local position, yaw = BossIntroService.PickStage(enemyData)
	if not position then return nil end
	local frame = CFrame.new(position :: any) * CFrame.Angles(0, yaw, 0)
	return if StoryScenesCore.EndsAt(sceneId) then StoryScenesCore.StageFor(sceneId, frame) else frame
end

-- Whether the scene waiting can start: everybody who can see the game has it. One still under their loading screen holds
-- nobody.
local function isEverybodyReady(sceneId: number): boolean
	for _, player in watching.All() do
		if readyFor[player] ~= sceneId and playerPresence.IsHere(player) then return false end
	end

	return true
end

-- Starts the scene waiting once everybody has it, or its time to wait is up.
local function tryStart()
	local held = waiting
	if not held or (held.Left > 0 and not isEverybodyReady(held.Scene)) then return end
	waiting = nil
	-- Played, it is let go of there: what plays it again makes it again, and says so again.
	table.clear(readyFor)
	-- Skipped while it waited: nothing starts.
	if CutsceneService.SetLeft(StoryScenesCore.HeldSeconds(held.Scene)) then
		ServerNetworkMissions.StoryGo.FireList(watching.All())
	end
end

-- Plays `sceneId` for everybody in `stage`, about body `instanceId` (0: none), the match held under it and
-- `secondsAfterSkip` past a skip (CutsceneService.Play). `pods`: the squad's coming down in it (PodService.Told; nil: the
-- film's own), with `riders` in them, in their order. It starts at once with everybody's client ready for it, else as the
-- last one is, the match held meanwhile (READY_SECONDS at most). A giant's fall has nothing to wait for.
function BossIntroService.PlayScene(
	sceneId: number,
	instanceId: number,
	stage: CFrame,
	secondsAfterSkip: number?,
	pods: { { At: Vector3, Yaw: number } }?,
	riders: { Player }?
)
	BossIntroService.OnScene:Fire(sceneId, instanceId)
	local look = stage.LookVector
	ServerNetworkMissions.StoryScene.FireList(
		watching.All(),
		sceneId,
		instanceId,
		stage.Position,
		math.atan2(-look.X, -look.Z),
		pods or {},
		riders or {}
	)
	CutsceneService.Play(StoryScenesCore.READY_SECONDS + StoryScenesCore.HeldSeconds(sceneId), secondsAfterSkip)
	-- After Play: a scene it ended clears this.
	waiting =
		{ Scene = sceneId, Left = if StoryScenesCore.GiantFall(sceneId) then 0 else StoryScenesCore.READY_SECONDS }
	tryStart()
end

-- Open floor past the edge of a boss's room round `stand` (its feet, +Z ahead), for a body at `at` in that frame: past the
-- nearest side that has some, `further` out at first. nil with none near.
local function outOfRoom(stand: CFrame, at: Vector3, further: number): Vector3?
	local roomX, roomZ = Tune.ROOM_X, Tune.ROOM_Z
	local side = roomX[#roomX] + Tune.ROOM_CLEAR
	local back, front = roomZ[1] - Tune.ROOM_CLEAR, roomZ[#roomZ] + Tune.ROOM_CLEAR
	local x, z = math.clamp(at.X, -side, side), math.clamp(at.Z, back, front)
	local ways = {
		{ Gap = side - x, At = Vector3.new(side, 0, z), Way = Vector3.xAxis },
		{ Gap = side + x, At = Vector3.new(-side, 0, z), Way = -Vector3.xAxis },
		{ Gap = front - z, At = Vector3.new(x, 0, front), Way = Vector3.zAxis },
		{ Gap = z - back, At = Vector3.new(x, 0, back), Way = -Vector3.zAxis },
	}
	table.sort(ways, function(a, b)
		return a.Gap < b.Gap
	end)

	local floorY = stand.Position.Y
	for try = 0, Tune.CLEAR_TRIES - 1 do
		for _, way in ways do
			local out = Tune.CLEAR_OUT + further + try * Tune.CLEAR_STEP
			local point = stand:PointToWorldSpace(way.At + way.Way * out)
			local y = ArenaCore.GetFloorY(point.X, point.Z, floorY + Tune.LEVEL)
			if not y or math.abs(y - floorY) > Tune.LEVEL then continue end
			if Foot.IsOpen(vector.create(point.X, y, point.Z), Tune.CLEAR_OPEN) then
				return Vector3.new(point.X, y, point.Z)
			end
		end
	end

	return nil
end

local function isInRoom(at: Vector3): boolean
	local roomX, roomZ = Tune.ROOM_X, Tune.ROOM_Z
	return math.abs(at.X) <= roomX[#roomX] + Tune.ROOM_CLEAR
		and at.Z >= roomZ[1] - Tune.ROOM_CLEAR
		and at.Z <= roomZ[#roomZ] + Tune.ROOM_CLEAR
end

-- Everybody standing where boss `bossEntity` ends its entrance (`stand`) is stood clear of it, facing it, and the
-- monsters there stand round it instead, up already as its scene, which hides them, lets the match go. What an event or a
-- mission stands stays.
local function clearRoom(stand: CFrame, bossEntity: any)
	for _, rootPart, humanoid in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0) :: any
		local at = stand:PointToObjectSpace(feet)
		if not isInRoom(at) then continue end
		local spot = outOfRoom(stand, at, 0)
		if not spot then continue end
		local root = spot + (rootPart.Position - feet)
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.CFrame = CFrame.lookAt(root, Vector3.new(stand.X, root.Y, stand.Z))
	end

	local moved = {}
	for enemyEntity, position, data in EnemiesQuery do
		if enemyEntity == bossEntity or data.IsBoss or data.IsProp or data.Treasure then continue end
		if EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		local at = stand:PointToObjectSpace(position :: any)
		if isInRoom(at) then moved[enemyEntity] = at end
	end
	-- Past the query: moving one writes what it reads.
	for enemyEntity, at in moved do
		local spot = outOfRoom(stand, at, math.random() * Tune.CLEAR_SPREAD)
		if spot then EnemiesService.Resurface(enemyEntity, spot :: any, true) end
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
	local scene = if not isWalkIn and SwitchesCore.IsSystemOn(ESystems.StoryScenes)
		then StoryScenesCore.EntranceOf(kit, arenaMap.Placed(), hasCome[dataId] == true)
		else nil
	local sceneStage = if scene then BossIntroService.SceneStage(scene, enemyData) else nil
	local endsAt = if scene then StoryScenesCore.EndsAt(scene) else nil
	local stand = if sceneStage and endsAt then sceneStage * endsAt else nil
	local position: vector?, yaw = nil, 0
	if stand then
		position = stand.Position :: any
		-- A body faces +Z at yaw 0.
		yaw = math.atan2(stand.ZVector.X, stand.ZVector.Z)
	elseif kit and kit.Giant then
		-- Out of the great pool, wherever the party stands.
		position, yaw = coreGiant.StageOf()
	elseif heap then
		local stage
		stage, yaw = BossesCore.HeapStage(heap)
		position = stage.Position :: any
	else
		position, yaw = BossIntroService.PickStage(enemyData)
	end
	if not position then return nil end
	local instanceId, entity = EnemiesService.Spawn(dataId, position, healthScale, damageScale, 1)
	if not instanceId or not entity then return nil end
	hasCome[dataId] = true
	EnemyWorld:set(entity, Components.Yaw, yaw)
	if kit and kit.Giant then coreGiant.Arrive(entity, position) end
	BossIntroService.OnArriving:Fire(entity, enemyData)
	EnemiesService.ShowBodyToEveryone(instanceId)

	if not kit then
		CharacterService.ShieldAll(Tune.SHIELD_SECONDS)
		return entity
	end
	if scene and sceneStage and stand then
		BossIntroService.PlayScene(scene, instanceId, sceneStage)
		clearRoom(stand, entity)
		introBoss = entity
		return entity
	end
	ServerNetworkBosses.Intro.FireAll(instanceId, dataId, position :: any, yaw, heap ~= nil)
	CutsceneService.Play(BossesCore.IntroSeconds(if heap and kit.Rebuild then kit.Rebuild else kit.Intro))
	if heap then throwClear(heap) end
	introBoss = entity
	return entity
end

-- The console's: boss `dataId` comes in its story entrance as if it never had in this run, which goes on as it was. Its
-- entity, for the caller to take away.
function BossIntroService.Rehearse(dataId: number): any?
	local had = hasCome[dataId]
	hasCome[dataId] = nil
	local entity = BossIntroService.Arrive(dataId)
	hasCome[dataId] = had
	return entity
end

-- The run is over (StoryScenesService.Reset): no boss has come yet in the next.
function BossIntroService.Reset()
	table.clear(hasCome)
	waiting = nil
end

BossIntroService.OnPlayerDisconnected = function(player: Player)
	readyFor[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- Nothing to check: a word that is not so spares its sender the wait for their own pictures, and one never sent holds the
-- squad READY_SECONDS.
ClientNetworkMissions.StoryReady.On(function(player: Player, sceneId: number)
	readyFor[player] = sceneId
end)

-- Real time, since the match's clocks are held.
RunService.Heartbeat:Connect(function(dt: number)
	local held = waiting
	if not held then return end
	-- Let go of with nobody told (TimeCore.Reset).
	if not CutsceneService.IsPlaying() then
		waiting = nil
		return
	end

	held.Left -= dt
	tryStart()
end)

-- Run out, skipped or cut short by another scene: the fight starts now.
CutsceneService.OnEnded:Connect(function()
	-- One cut off while it still waited: what the clients had of it goes with it.
	if waiting then table.clear(readyFor) end
	waiting = nil
	local boss = introBoss
	introBoss = nil
	if not boss or not EnemyWorld:contains(boss) then return end
	CharacterService.ShieldAll(Tune.SHIELD_SECONDS)
end)

return Ignis.Register(BossIntroService)
