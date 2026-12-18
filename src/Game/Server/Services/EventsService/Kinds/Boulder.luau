-- The Boulder Run (PlanEvents.md section 6, item 20): a living boulder heaves out of the floor some way off the party
-- and hunts one player at a time along their flowfield (NavService), so it goes round walls, never through: slower
-- than a player at first, it builds speed until it outruns one and keeps it through its turns, but turns wider the
-- faster it goes (BoulderRunCore): a player escapes it by stepping aside late, and above all by making it strike a
-- wall (head on and fast it slams, flattening the monsters round where it struck, and is stunned a while, then enraged
-- a while more, when no wall stuns it). Every monster it or the smoke it gathers with speed touches is flattened,
-- paying the player it chases, and grows it a step (to a cap); a player it runs over is thrown and loses a big bite of
-- health, never the last of it. It changes target every few seconds, when its target gets well ahead, falls or was
-- just run over. When its time is up it cracks and bursts into Gold and Gems for everybody, more the bigger it grew.
-- One event at a time: EventsService (init) schedules it and steps it, and it never runs with a boss (a boss due waits
-- for it). It adds no body: nothing of it counts against the cap.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local FeatsService = require(script.Parent.Parent.Parent.FeatsService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BoulderRunCore = require(ReplicatedStorage.Shared.Core.BoulderRunCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)

local ServerNetworkEvents = Network.Server.Events
local ServerNetworkBosses = Network.Server.Bosses

-- Its burst pays, at its biggest, the Gold Zombie's jackpot and GEMS_SHARE of a Gem Zombie's for the same wave and
-- party (RoundCore.GetTreasurePot), as the other events do (Balance.md section 9); its kills pay as kills on top.
local GOLD_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()
local NO_NODE = ArenaCore.NO_NODE
local INF = NavService.INF
local COST_TO_STUDS = ArenaCore.CELL_SIZE / ArenaCore.COST_ORTHOGONAL
local Roll = BoulderRunCore.Tune

local Tune = table.freeze({
	-- The first wave it can come on.
	FIRST_ROUND = 5,
	-- It heaves up on a node its first target walks SPAWN_MIN to SPAWN_MAX studs to, never nearer any player than
	-- CLEAR_STUDS, on open floor (every way round it walkable): SPAWN_TRIES nodes drawn.
	SPAWN_TRIES = 300,
	SPAWN_MIN = 34,
	SPAWN_MAX = 70,
	CLEAR_STUDS = 20,
	-- Game seconds it heaves up out of the floor before it rolls, and it rolls RUN_SECONDS; then it cracks, slowing to a
	-- stop over CRACK_SECONDS, and bursts.
	RISE_SECONDS = 2.4,
	RUN_SECONDS = 30,
	CRACK_SECONDS = 1.8,
	CRACK_BRAKE = 2.5,
	-- Its steering: down its target's flowfield up to LOOK nodes ahead, aimed at the farthest of them it can roll to in a
	-- straight line (sampled every LINE_STEP studs); on the same floor within DIRECT_STUDS, straight at their feet
	-- LEAD seconds ahead of where they run (a charge a player can draw into a wall).
	LOOK = 12,
	LINE_STEP = 1.5,
	DIRECT_STUDS = 40,
	LEAD = 0.25,
	-- It keeps its middle CLEAR off walls where it can (four points round it on floor); where it cannot (a passage
	-- narrower than it) it squeezes through no faster than SQUEEZE.
	CLEAR = 1.6,
	SQUEEZE = 15,
	-- Rolling and never once STALL_STUDS from where it was STALL_SECONDS ago (wedged between two crates, in a pit's
	-- corner: a sim on the Baseplate), it feels walls only within CLEAR of its middle for SQUEEZE_SECONDS, so it
	-- squeezes on down its way: what stands round its middle is floor all along it.
	STALL_SECONDS = 0.75,
	STALL_STUDS = 3,
	SQUEEZE_SECONDS = 1,
	-- A wall it strikes short of a slam (BoulderRunCore.Strike) it grinds along; struck faster than BUMP_SPEED, the
	-- clients are told, at most every BUMP_EVERY seconds. A slam flattens every monster within SLAM_REACH of its radius
	-- round the point struck.
	BUMP_SPEED = 10,
	BUMP_EVERY = 0.2,
	SLAM_REACH = 1.6,
	-- It falls off a ledge at GRAVITY studs a second a second; a fall past DROP_BUMP studs lands as a bump.
	GRAVITY = 110,
	DROP_BUMP = 3,
	-- A player whose feet are within its radius and HIT_PAST more, at its height, is run over: HIT_SHARE of their max
	-- health (never their last point), thrown along its way at KNOCK_ALONG plus its speed's KNOCK_SPEED share, out
	-- from its line at KNOCK_SIDE and up at KNOCK_UP; it keeps HIT_KEEP of its speed. Each player at most once every
	-- HIT_GRACE seconds. Its own target run over, it rolls on with nobody for COAST_SECONDS: alone, with 1.6 and 1.6 it
	-- came straight back and pinned its only player at their last points (a playtest, a hit every 2 to 3 s).
	HIT_PAST = 0.8,
	HIT_SHARE = 0.45,
	HIT_GRACE = 4,
	KNOCK_ALONG = 30,
	KNOCK_SPEED = 0.8,
	KNOCK_SIDE = 22,
	KNOCK_UP = 48,
	HIT_KEEP = 0.8,
	COAST_SECONDS = 3,
	-- Coasting, it loses this much of its speed a second (exp).
	COAST_BRAKE = 0.5,
	-- It looks for another target every RETARGET_SECONDS, or once its own target walks more than AHEAD_STUDS ahead of
	-- it; never sooner than HOLD_SECONDS after it last picked.
	RETARGET_SECONDS = 8,
	AHEAD_STUDS = 70,
	HOLD_SECONDS = 2.5,
	-- Its burst pays BURST_BASE of the jackpot at size 0, all of it at its biggest; its Gems GEMS_SHARE of a Gem
	-- Zombie's the same way.
	BURST_BASE = 0.35,
	GEMS_SHARE = 0.6,
	-- Where it is sent this often while it rolls.
	SEND_SECONDS = 0.05,
})

local Boulder = {}

-- Its place among the run's events (Types.TEventKind): never right after another of the four picked on 2026-12-11.
Boulder.Name = "Boulder"
Boulder.Group = "Picked"
Boulder.FirstRound = Tune.FIRST_ROUND
Boulder.Events = table.freeze({ EEventsIds.BoulderRun })

-- How it ended (Events.BoulderEnded).
local EOutcome = table.freeze({
	Burst = 0,
	Crumbled = 1,
	Gone = 2,
})

-- Game seconds its end's show plays once it is over, for Settles (burst, its stones down and its riches flown into the
-- players). Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Burst] = 3,
	[EOutcome.Crumbled] = 2,
})

type TPhase = "Rising" | "Rolling" | "Cracking"

type TBoulder = {
	Phase: TPhase,
	-- Its feet (the floor under its middle) and the speed it falls at.
	At: vector,
	FallSpeed: number,
	FallFrom: number,
	-- Its heading (flat, unit) and speed, studs a second.
	HeadingX: number,
	HeadingZ: number,
	Speed: number,
	-- Game clock: stunned by a slam until (waking at START once it is over), and the last bump the clients were told
	-- of.
	DazedUntil: number,
	IsWaking: boolean,
	BumpedAt: number,
	-- Where it was when it last got anywhere (game clock), and until when it squeezes past what it is wedged against.
	StallFrom: vector,
	StallSince: number,
	SqueezeUntil: number,
	Kills: number,
	-- Game clock: it rolls, it cracks, it bursts.
	RollsAt: number,
	CracksAt: number,
	BurstsAt: number,
	-- Who it hunts (their character's id, nil coasting), the character its kills pay (the last it hunted while it
	-- coasts), the one it ran over last (hunted again only with nobody else), since when, and until when it coasts.
	TargetId: number?,
	TargetEntity: any?,
	TargetPlayer: Player?,
	LastId: number?,
	PickedAt: number,
	CoastUntil: number,
	-- The last time each character was run over.
	HitAt: { [any]: number },
	PartySize: number,
	Complete: (player: Player) -> (),
	SendAccumulator: number,
}

local active: TBoulder? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
local random = Random.new()
local reusableBodies: { any } = {}
local reusableSquash: { any } = {}
local reusablePath: { number } = {}
local reusableTakers: { Player } = {}
local reusableGold: { number } = {}
local reusableGems: { number } = {}
local reusableIds: { number } = {}
local reusableEntities: { any } = {}
-- The grid and the middle (its feet) isProbeFloor reads, set just before each BoulderRunCore.Contact (a closure made
-- per move would be a new one every frame).
local probeNav: ArenaCore.TNavGrid? = nil
local probeFrom = vector.zero

function Boulder.Running(): number?
	return if active then EEventsIds.BoulderRun else nil
end

function Boulder.Settles(): number
	return settlesAt
end

-- Its radius now: grown a step every KILLS_PER_STEP it flattened.
local function radiusOf(boulder: TBoulder): number
	return BoulderRunCore.Radius(BoulderRunCore.StepsOf(boulder.Kills))
end

-- ============================== The floor

-- The floor node at (x, z) a body standing at `fromY` rolls onto (a step up, or a drop), NO_NODE for a wall, a cliff,
-- off the map or a ward standing there.
local function floorAt(nav: ArenaCore.TNavGrid, x: number, z: number, fromY: number): number
	local cx = math.floor((x - nav.OriginX) / nav.CellSize + 0.5)
	local cz = math.floor((z - nav.OriginZ) / nav.CellSize + 0.5)
	local node = ArenaCore.StepTarget(nav, cx, cz, fromY)
	if node == NO_NODE then return NO_NODE end
	if buffer.len(NavService.Blocked) > node and buffer.readu8(NavService.Blocked, node) == 1 then return NO_NODE end
	return node
end

-- Whether its middle at (x, z) on a floor at `fromY` stands CLEAR off every wall (four points round it on floor).
local function isRoomy(nav: ArenaCore.TNavGrid, x: number, z: number, fromY: number): boolean
	local c = Tune.CLEAR
	return floorAt(nav, x + c, z, fromY) ~= NO_NODE
		and floorAt(nav, x - c, z, fromY) ~= NO_NODE
		and floorAt(nav, x, z + c, fromY) ~= NO_NODE
		and floorAt(nav, x, z - c, fromY) ~= NO_NODE
end

-- Whether it rolls in a straight line from `from` to (x, z) on floor all the way (at least (x, z) itself tested).
local function isLineClear(nav: ArenaCore.TNavGrid, from: vector, x: number, z: number): boolean
	local dx, dz = x - from.x, z - from.z
	local length = math.sqrt(dx * dx + dz * dz)
	local count = math.max(math.ceil(length / Tune.LINE_STEP), 1)
	local y = from.y
	for i = 1, count do
		local t = i / count
		local node = floorAt(nav, from.x + dx * t, from.z + dz * t, y)
		if node == NO_NODE then return false end
		y = ArenaCore.NodeHeight(nav, node)
	end

	return true
end

-- Whether it rolls from its middle (probeFrom) out to (x, z) on probeNav: what BoulderRunCore.Contact feels with.
-- Walked a step at a time: judged against the floor under its middle, its grown edge took a second stair up the
-- Baseplate's terraces for a wall and it stood on them.
local function isProbeFloor(x: number, z: number): boolean
	local nav = probeNav
	return nav ~= nil and isLineClear(nav, probeFrom, x, z)
end

-- ============================== Who it hunts

-- A standing character's root, humanoid, id and entity by id, nil when they are down or gone.
local function standing(characterId: number?): (BasePart?, Humanoid?, any?)
	if not characterId then return nil, nil, nil end
	for entity, root, humanoid, id in CharactersQuery do
		if id ~= characterId then continue end
		if (World:get(entity, Components.CurrentHealth) or 0) <= 0 then return nil, nil, nil end
		return root, humanoid, entity
	end

	return nil, nil, nil
end

-- The studs character `characterId` walks to it standing at `at`, math.huge when no field reaches it.
local function pathTo(characterId: number, at: vector): number
	local nav = ArenaCore.Nav
	local field = NavService.CharacterFields[characterId]
	if not nav or not field or not field.IsReady then return math.huge end
	local node = ArenaCore.NodeAt(nav, at.x, at.y + 1, at.z, 0)
	if node == NO_NODE then return math.huge end
	local dist = buffer.readu32(field.Dist, node * 4)
	return if dist == INF then math.huge else dist * COST_TO_STUDS
end

-- Hunts character `characterId` (nil: nobody, rolling on), telling everybody; its kills pay `entity`'s player.
local function setTarget(boulder: TBoulder, characterId: number?, entity: any?, now: number)
	boulder.TargetId = characterId
	boulder.TargetEntity = entity
	boulder.PickedAt = now
	local player = if characterId and entity then getPlayerFromCharacterEntity(entity) else nil
	boulder.TargetPlayer = player
	ServerNetworkEvents.BoulderTarget.FireAll(player)
end

-- Picks who it hunts next: the standing player nearest it by path but the one it hunts now or ran over last (them
-- again with nobody else), nobody with nobody standing.
local function retarget(boulder: TBoulder, now: number)
	local current = boulder.TargetId or boulder.LastId
	local bestId, bestEntity, bestPath = nil, nil, math.huge
	local sameId, sameEntity = nil, nil
	for entity, _, _, id in CharactersQuery do
		if (World:get(entity, Components.CurrentHealth) or 0) <= 0 then continue end
		if id == current then
			sameId, sameEntity = id, entity
			continue
		end
		local path = pathTo(id, boulder.At)
		-- A player no field reaches it from is still hunted, last.
		if path == math.huge then path = 1e6 end
		if path < bestPath then
			bestId, bestEntity, bestPath = id, entity, path
		end
	end
	if not bestId then
		bestId, bestEntity = sameId, sameEntity
	end
	setTarget(boulder, bestId, bestEntity, now)
end

-- ============================== Where it heaves up

-- Whether every way round node `node` is walkable: open floor to heave up on.
local function isOpen(nav: ArenaCore.TNavGrid, node: number): boolean
	for d = 1, 8 do
		if ArenaCore.Link(nav, node, d) == NO_NODE then return false end
	end
	return true
end

-- Whether every standing player is CLEAR_STUDS (flat) from (x, z).
local function isClear(x: number, z: number): boolean
	for entity, root in CharactersQuery do
		if (World:get(entity, Components.CurrentHealth) or 0) <= 0 then continue end
		local feet = root.Position
		local dx, dz = feet.X - x, feet.Z - z
		if dx * dx + dz * dz < Tune.CLEAR_STUDS * Tune.CLEAR_STUDS then return false end
	end
	return true
end

-- Whether it rises a stud clear of every post (ArenaCore.Posts: the grid has floor under them).
local function isOffPosts(x: number, z: number): boolean
	for _, post in ArenaCore.Posts do
		local dx, dz = x - post.X, z - post.Z
		local most = Roll.RADIUS + 1 + post.Radius
		if dx * dx + dz * dz < most * most then return false end
	end
	return true
end

-- Where it heaves up and who it hunts first (a random standing player): nil with nobody standing or no floor found.
local function pickSpot(): (vector?, number?, any?)
	local nav = ArenaCore.Nav
	table.clear(reusableIds)
	table.clear(reusableEntities)
	local count = 0
	for entity, _, _, id in CharactersQuery do
		if (World:get(entity, Components.CurrentHealth) or 0) <= 0 then continue end
		count += 1
		reusableIds[count] = id
		reusableEntities[count] = entity
	end
	if count == 0 then return nil, nil, nil end
	local pick = random:NextInteger(1, count)
	local firstId, firstEntity = reusableIds[pick], reusableEntities[pick]
	table.clear(reusableEntities)

	if not nav or nav.NodeCount == 0 then
		local spot = RoundService.PickSpawnPosition(Tune.SPAWN_MIN, Tune.SPAWN_MAX)
		return spot, firstId, firstEntity
	end
	local field = NavService.CharacterFields[firstId]
	if not field or not field.IsReady then return nil, nil, nil end
	local minCost = Tune.SPAWN_MIN / COST_TO_STUDS
	local maxCost = Tune.SPAWN_MAX / COST_TO_STUDS
	for _ = 1, Tune.SPAWN_TRIES do
		local node = random:NextInteger(0, nav.NodeCount - 1)
		local dist = buffer.readu32(field.Dist, node * 4)
		if dist == INF or dist < minCost or dist > maxCost then continue end
		if not isOpen(nav, node) then continue end
		local x, z = ArenaCore.NodeXZ(nav, node)
		local y = ArenaCore.NodeHeight(nav, node)
		if not isClear(x, z) or not isRoomy(nav, x, z, y) or not isOffPosts(x, z) then continue end
		local spot = vector.create(x, y, z)
		if not mapRoom.IsFree(spot, Tune.CLEAR_STUDS) then continue end
		return spot, firstId, firstEntity
	end

	return nil, nil, nil
end

-- Heaves it up now, to hunt the party. Returns whether it did: not with one running, or with nobody standing or no
-- open floor found. `complete` is told of each player its burst paid, unless the run ended with it.
function Boulder.Start(complete: (player: Player) -> ()): boolean
	if active then return false end
	local spot, targetId, targetEntity = pickSpot()
	if not spot or not targetId then return false end

	local now = TimeCore.GameClock
	local rollsAt = now + Tune.RISE_SECONDS
	local boulder: TBoulder = {
		Phase = "Rising",
		At = spot,
		FallSpeed = 0,
		FallFrom = spot.y,
		HeadingX = 0,
		HeadingZ = 1,
		Speed = Roll.START,
		DazedUntil = -math.huge,
		IsWaking = false,
		BumpedAt = -math.huge,
		StallFrom = spot,
		StallSince = rollsAt,
		SqueezeUntil = -math.huge,
		Kills = 0,
		RollsAt = rollsAt,
		CracksAt = rollsAt + Tune.RUN_SECONDS,
		BurstsAt = math.huge,
		TargetId = targetId,
		TargetEntity = targetEntity,
		TargetPlayer = if targetEntity then getPlayerFromCharacterEntity(targetEntity) else nil,
		LastId = nil,
		PickedAt = now,
		CoastUntil = -math.huge,
		HitAt = {},
		PartySize = math.max(#Players:GetPlayers(), 1),
		Complete = complete,
		SendAccumulator = 0,
	}
	-- Facing its first target as it wakes.
	local root = standing(targetId)
	if root then
		local dx, dz = root.Position.X - spot.x, root.Position.Z - spot.z
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 1e-3 then
			boulder.HeadingX, boulder.HeadingZ = dx / length, dz / length
		end
	end
	active = boulder
	ServerNetworkEvents.BoulderRise.FireAll(
		spot :: any,
		Tune.RISE_SECONDS,
		Tune.RISE_SECONDS + Tune.RUN_SECONDS,
		0,
		false
	)
	ServerNetworkEvents.BoulderTarget.FireAll(boulder.TargetPlayer)
	return true
end

-- Catches a player who came into the run up on it.
function Boulder.SendState(player: Player)
	local boulder = active
	if not boulder then return end
	local now = TimeCore.GameClock
	ServerNetworkEvents.BoulderRise.Fire(
		player,
		boulder.At :: any,
		math.max(boulder.RollsAt - now, 0),
		math.max(boulder.CracksAt - now, 0),
		math.min(boulder.Kills, 65535),
		true
	)
	ServerNetworkEvents.BoulderTarget.Fire(player, boulder.TargetPlayer)
	if boulder.Phase == "Cracking" then
		ServerNetworkEvents.BoulderCrack.Fire(player, boulder.At :: any, math.max(boulder.BurstsAt - now, 0))
	end
end

-- Ends it now, as `outcome` says: burst, it pays every player their part of its pot first.
local function finish(boulder: TBoulder, outcome: number)
	active = nil
	settlesAt = TimeCore.GameClock + (SETTLE_SECONDS[outcome] or 0)
	table.clear(reusableTakers)
	table.clear(reusableGold)
	table.clear(reusableGems)
	if outcome == EOutcome.Burst then
		local round = math.max(RoundService.Round, 1)
		local players = math.max(boulder.PartySize, 1)
		local grown = BoulderRunCore.StepsOf(boulder.Kills) / Roll.STEPS
		local share = Tune.BURST_BASE + (1 - Tune.BURST_BASE) * grown
		local goldPot = if GOLD_PRIZE and GOLD_PRIZE.Treasure
			then RoundCore.GetTreasurePot(GOLD_PRIZE.Treasure, round, players)
			else 0
		local gemPot = if GEM_PRIZE and GEM_PRIZE.Treasure
			then RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, players) * Tune.GEMS_SHARE
			else 0
		local gold = math.max(math.floor(goldPot * share / players), 1)
		local gems = math.max(math.floor(gemPot * share / players), 1)
		local count = 0
		for _, player in Players:GetPlayers() do
			EconomyService.AddGold(player, gold, EEconomySources.Event)
			local paidGems = EconomyService.AddGameplayGems(player, gems, EEconomySources.Event)
			count += 1
			reusableTakers[count] = player
			reusableGold[count] = math.min(gold, 65535)
			reusableGems[count] = math.min(paidGems, 65535)
		end
	end
	ServerNetworkEvents.BoulderEnded.FireAll(outcome, boulder.At :: any, reusableTakers, reusableGold, reusableGems)
	if outcome ~= EOutcome.Burst then return end
	for _, player in reusableTakers do
		boulder.Complete(player)
	end
end

-- The console's `event clear`: it crumbles where it is, paying nothing more.
function Boulder.Sink()
	local boulder = active
	if boulder then finish(boulder, EOutcome.Crumbled) end
end

-- The run ended: it is gone at once.
function Boulder.Stop()
	local boulder = active
	if boulder then finish(boulder, EOutcome.Gone) end
	settlesAt = 0
end

-- ============================== Rolling

local function collectBody(enemyEntity: any)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Every monster within `reach` of `centre` (under it, or round where it slammed) flattened, in the name of the player it
-- hunts (or last hunted): their kills, their pay. Each grows it toward its next step.
local function squash(boulder: TBoulder, centre: vector, reach: number)
	local radius = radiusOf(boulder)
	local at = boulder.At
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(centre.x, centre.z, reach, collectBody)
	if #reusableBodies == 0 then return end

	table.clear(reusableSquash)
	local toughest = 0
	for _, enemyEntity in reusableBodies do
		local data = EnemyWorld:get(enemyEntity, Components.Data)
		if not data or data.IsBoss or data.IsProp or data.Treasure then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or position.y < at.y - 3 or position.y > at.y + radius * 2 then continue end
		reusableSquash[#reusableSquash + 1] = enemyEntity
		toughest = math.max(toughest, EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0)
	end
	table.clear(reusableBodies)
	local count = #reusableSquash
	if count == 0 then return end

	-- Never slowed by them: it bowls through (a crowd kept it under a player's speed in a playtest).
	boulder.Kills += count
	-- Ahead of the kills, so each client throws the bodies away from where it rolled over them.
	ServerNetworkEvents.BoulderSquash.FireAll(centre :: any, math.min(count, 255), math.min(boulder.Kills, 65535))
	-- Never an overkill: the bodies fly whole.
	local inflictor = if boulder.TargetEntity and World:contains(boulder.TargetEntity)
		then boulder.TargetEntity
		else nil
	EnemiesService.KillMultiple(inflictor, reusableSquash, math.max(toughest, 1))
	table.clear(reusableSquash)
	local bait = if inflictor then getPlayerFromCharacterEntity(inflictor) else nil
	if bait then FeatsService.Count(bait, EFeats.Bowled, count) end
end

-- Every standing player under it run over: thrown, and a big bite of their health, never the last point. Its own
-- target run over, it rolls on with nobody a moment.
local function runOver(boulder: TBoulder, now: number)
	local radius = radiusOf(boulder)
	local at = boulder.At
	local reach = radius + Tune.HIT_PAST
	for entity, root, humanoid, id in CharactersQuery do
		if now - (boulder.HitAt[entity] or -math.huge) < Tune.HIT_GRACE then continue end
		local health = World:get(entity, Components.CurrentHealth) or 0
		if health <= 0 then continue end
		local feet = getCharacterFeet(root, humanoid, 0)
		local dx, dz = feet.x - at.x, feet.z - at.z
		if dx * dx + dz * dz > reach * reach then continue end
		if feet.y < at.y - 2 or feet.y > at.y + radius * 2 then continue end
		boulder.HitAt[entity] = now

		local maxHealth = World:get(entity, Components.MaxHealth) or health
		local bite = math.min(maxHealth * Tune.HIT_SHARE, health - 1)
		if bite > 0 then CharacterService.Damage(entity, bite, nil) end
		local player = getPlayerFromCharacterEntity(entity)
		if player then
			-- Out from its line to the side they stood on, and along its way.
			local side = dx * -boulder.HeadingZ + dz * boulder.HeadingX
			local sign = if side >= 0 then 1 else -1
			local along = Tune.KNOCK_ALONG + boulder.Speed * Tune.KNOCK_SPEED
			local knock = vector.create(
				boulder.HeadingX * along - boulder.HeadingZ * Tune.KNOCK_SIDE * sign,
				Tune.KNOCK_UP,
				boulder.HeadingZ * along + boulder.HeadingX * Tune.KNOCK_SIDE * sign
			)
			ServerNetworkBosses.Knocked.Fire(player, knock :: any)
			ServerNetworkEvents.BoulderHit.FireAll(player, vector.create(feet.x, feet.y, feet.z) :: any)
		end
		boulder.Speed = math.max(boulder.Speed * Tune.HIT_KEEP, Roll.LEAST)
		if id == boulder.TargetId then
			boulder.CoastUntil = now + Tune.COAST_SECONDS
			boulder.LastId = id
			setTarget(boulder, nil, boulder.TargetEntity, now)
		end
	end
end

-- Where it wants to roll: down its target's flowfield as far as it sees in a straight line, or straight at their feet
-- (a little ahead of where they run) when they are near on the same floor. Zero with nobody to hunt.
local function aim(boulder: TBoulder): (number, number)
	local root, humanoid = standing(boulder.TargetId)
	if not root or not humanoid then return 0, 0 end
	local at = boulder.At
	local feet = getCharacterFeet(root, humanoid, Tune.LEAD)
	local nav = ArenaCore.Nav
	local dx, dz = feet.x - at.x, feet.z - at.z
	if not nav then return dx, dz end
	if
		dx * dx + dz * dz < Tune.DIRECT_STUDS * Tune.DIRECT_STUDS
		and math.abs(feet.y - at.y) < ArenaCore.MAX_STEP
		and isLineClear(nav, at, feet.x, feet.z)
	then
		return dx, dz
	end

	local field = NavService.CharacterFields[boulder.TargetId :: number]
	local node = ArenaCore.NodeAt(nav, at.x, at.y + 1, at.z, 0)
	if not field or not field.IsReady or node == NO_NODE then return dx, dz end
	local dist = field.Dist
	local current = buffer.readu32(dist, node * 4)
	if current == INF then return dx, dz end

	-- Downhill, a node at a time.
	table.clear(reusablePath)
	local count = 0
	for _ = 1, Tune.LOOK do
		local best, bestDist = NO_NODE, current
		for d = 1, 8 do
			local next = ArenaCore.Link(nav, node, d)
			if next == NO_NODE then continue end
			local nextDist = buffer.readu32(dist, next * 4)
			if nextDist < bestDist then
				best, bestDist = next, nextDist
			end
		end
		if best == NO_NODE then break end
		node, current = best, bestDist
		count += 1
		reusablePath[count] = node
	end
	if count == 0 then return dx, dz end

	-- The farthest it rolls to straight, string-pulled.
	for i = count, 1, -1 do
		local x, z = ArenaCore.NodeXZ(nav, reusablePath[i])
		if i == 1 or isLineClear(nav, at, x, z) then return x - at.x, z - at.z end
	end

	return dx, dz
end

-- It slams into a wall whose face is (nx, nz) at (cx, cz), `struck` studs a second into it: stunned `seconds`, thrown
-- back off it, and every monster round where it struck flattened (the slam told first, so each client crashes it before
-- the bodies fly).
local function slam(boulder: TBoulder, nx: number, nz: number, cx: number, cz: number, struck: number, seconds: number)
	boulder.DazedUntil = TimeCore.GameClock + seconds
	boulder.IsWaking = true
	boulder.HeadingX, boulder.HeadingZ = nx, nz
	boulder.Speed = Roll.RECOIL
	local radius = radiusOf(boulder)
	local at = boulder.At
	ServerNetworkEvents.BoulderSlam.FireAll(vector.create(cx, at.y + radius, cz) :: any, struck, seconds)
	squash(boulder, vector.create(cx, at.y, cz), radius * Tune.SLAM_REACH)
end

-- Whether it got nowhere for a while hunting: then it squeezes on a moment. Stunned, coasting with nobody to hunt or
-- cracking, it slows to a stop of its own: no stall.
local function checkStall(boulder: TBoulder, now: number)
	local at = boulder.At
	local from = boulder.StallFrom
	local dx, dz = at.x - from.x, at.z - from.z
	local isHunting = boulder.Phase == "Rolling" and boulder.TargetId ~= nil and now >= boulder.DazedUntil
	if isHunting and dx * dx + dz * dz <= Tune.STALL_STUDS * Tune.STALL_STUDS then
		if now - boulder.StallSince < Tune.STALL_SECONDS then return end
		boulder.SqueezeUntil = now + Tune.SQUEEZE_SECONDS
	end
	boulder.StallFrom = at
	boulder.StallSince = now
end

-- Where it rolls to from `at` toward (x, z) when that is no floor, and the floor node there: along whichever way of the
-- two is floor (the greater first), so it slides along a wall's corner rather than standing; NO_NODE when neither is.
local function slide(nav: ArenaCore.TNavGrid, at: vector, x: number, z: number): (number, number, number)
	local isXFirst = math.abs(x - at.x) >= math.abs(z - at.z)
	local firstX, firstZ = if isXFirst then x else at.x, if isXFirst then at.z else z
	local node = floorAt(nav, firstX, firstZ, at.y)
	if node ~= NO_NODE then return firstX, firstZ, node end
	local thenX, thenZ = if isXFirst then at.x else x, if isXFirst then z else at.z
	return thenX, thenZ, floorAt(nav, thenX, thenZ, at.y)
end

-- One move of `dt` along its heading: on floor, falling off a ledge, kept off walls where it can be. What it strikes
-- (felt at its edge, or only round its middle while it squeezes out of where it was wedged) slams it when it struck
-- hard and square on, rolling and not enraged; short of that it grinds on along it.
local function move(boulder: TBoulder, dt: number, now: number)
	local nav = ArenaCore.Nav
	local at = boulder.At
	local isSqueezing = now < boulder.SqueezeUntil
	if isSqueezing and boulder.Speed > Tune.SQUEEZE then boulder.Speed = Tune.SQUEEZE end
	local step = boulder.Speed * dt
	local x, z = at.x + boulder.HeadingX * step, at.z + boulder.HeadingZ * step
	if not nav then
		boulder.At = vector.create(x, at.y, z)
		return
	end

	local radius = radiusOf(boulder)
	local feltRadius = if isSqueezing then Tune.CLEAR else radius
	local isBlocked, nx, nz, cx, cz =
		BoulderRunCore.PostContact(x, z, at.y, boulder.HeadingX, boulder.HeadingZ, feltRadius, ArenaCore.Posts)
	if not isBlocked then
		probeNav, probeFrom = nav, vector.create(x, at.y, z)
		isBlocked, nx, nz, cx, cz =
			BoulderRunCore.Contact(x, z, boulder.HeadingX, boulder.HeadingZ, feltRadius, isProbeFloor)
	end
	if isBlocked then
		local square, struck, seconds = BoulderRunCore.Strike(boulder.Speed, boulder.HeadingX, boulder.HeadingZ, nx, nz)
		local isCalm = now >= boulder.DazedUntil + Roll.RAGE_SECONDS
		if seconds > 0 and isCalm and boulder.Phase == "Rolling" and not isSqueezing then
			slam(boulder, nx, nz, cx, cz, struck, seconds)
			return
		end
		local hx, hz, speed = BoulderRunCore.Grind(boulder.HeadingX, boulder.HeadingZ, boulder.Speed, nx, nz, square)
		boulder.HeadingX, boulder.HeadingZ = hx, hz
		-- Grind's least speed is for rolling: stunned, it comes to rest.
		boulder.Speed = if now < boulder.DazedUntil then math.min(speed, boulder.Speed) else speed
		if struck >= Tune.BUMP_SPEED and now - boulder.BumpedAt >= Tune.BUMP_EVERY then
			boulder.BumpedAt = now
			ServerNetworkEvents.BoulderBump.FireAll(vector.create(cx, at.y + radius, cz) :: any, struck)
		end
		-- On along the wall, never into it.
		step = boulder.Speed * dt
		x, z = at.x + hx * step, at.z + hz * step
	end

	local node = floorAt(nav, x, z, at.y)
	if node == NO_NODE then
		x, z, node = slide(nav, at, x, z)
		if node == NO_NODE then return end
	end

	-- Squeezing through a passage narrower than it, slowly.
	if not isRoomy(nav, x, z, at.y) and boulder.Speed > Tune.SQUEEZE then boulder.Speed = Tune.SQUEEZE end

	-- A step up is taken at once; a drop is fallen.
	local floor = ArenaCore.NodeHeight(nav, node)
	local y = at.y
	if floor >= y then
		if boulder.FallSpeed > 0 and boulder.FallFrom - floor > Tune.DROP_BUMP then
			ServerNetworkEvents.BoulderBump.FireAll(vector.create(x, floor, z) :: any, boulder.FallSpeed)
		end
		y = floor
		boulder.FallSpeed = 0
		boulder.FallFrom = floor
	else
		boulder.FallSpeed += Tune.GRAVITY * dt
		y = math.max(y - boulder.FallSpeed * dt, floor)
	end
	boulder.At = vector.create(x, y, z)
end

-- Whether it should look for another target now.
local function isRetargetDue(boulder: TBoulder, now: number): boolean
	if now < boulder.CoastUntil or now < boulder.DazedUntil then return false end
	if not boulder.TargetId then return true end
	if not standing(boulder.TargetId) then return true end
	if now - boulder.PickedAt < Tune.HOLD_SECONDS then return false end
	if now - boulder.PickedAt >= Tune.RETARGET_SECONDS then return true end
	return pathTo(boulder.TargetId, boulder.At) > Tune.AHEAD_STUDS
end

local function send(boulder: TBoulder, dt: number)
	boulder.SendAccumulator += dt
	if boulder.SendAccumulator < Tune.SEND_SECONDS then return end
	boulder.SendAccumulator = 0
	local velocity =
		vector.create(boulder.HeadingX * boulder.Speed, -boulder.FallSpeed, boulder.HeadingZ * boulder.Speed)
	ServerNetworkEvents.BoulderMove.FireAll(boulder.At :: any, velocity :: any)
end

-- Once a frame from EventsService's step, with the match's game clock and the real `dt`.
function Boulder.Step(now: number, dt: number)
	local boulder = active
	if not boulder then return end
	local gameDt = dt * TimeCore.TimeScale
	if gameDt <= 0 then return end

	if boulder.Phase == "Rising" then
		if now < boulder.RollsAt then return end
		boulder.Phase = "Rolling"
		-- What stood where it broke out is flattened under it.
		squash(boulder, boulder.At, radiusOf(boulder) + BoulderRunCore.Reach(boulder.Speed))
	end

	if boulder.Phase == "Rolling" and now >= boulder.CracksAt then
		boulder.Phase = "Cracking"
		boulder.BurstsAt = now + Tune.CRACK_SECONDS
		ServerNetworkEvents.BoulderCrack.FireAll(boulder.At :: any, Tune.CRACK_SECONDS)
	end
	if boulder.Phase == "Cracking" and now >= boulder.BurstsAt then
		finish(boulder, EOutcome.Burst)
		return
	end

	if boulder.Phase == "Rolling" and isRetargetDue(boulder, now) then retarget(boulder, now) end

	local isDazed = now < boulder.DazedUntil
	if boulder.IsWaking and not isDazed then
		boulder.IsWaking = false
		boulder.Speed = Roll.START
	end
	local wantX, wantZ = 0, 0
	if boulder.Phase ~= "Cracking" and not isDazed then
		wantX, wantZ = aim(boulder)
	end
	if isDazed then
		-- Stunned: thrown back off the wall, coming to rest, steered by nothing.
		boulder.Speed *= math.exp(-Roll.RECOIL_BRAKE * gameDt)
	elseif wantX == 0 and wantZ == 0 then
		-- Cracking, or nobody to hunt (coasting on after a hit): it rolls on and slows, never building speed.
		local brake = if boulder.Phase == "Cracking" then Tune.CRACK_BRAKE else Tune.COAST_BRAKE
		boulder.Speed *= math.exp(-brake * gameDt)
	else
		local hx, hz, speed =
			BoulderRunCore.Steer(boulder.HeadingX, boulder.HeadingZ, boulder.Speed, wantX, wantZ, gameDt)
		boulder.HeadingX, boulder.HeadingZ, boulder.Speed = hx, hz, speed
	end
	move(boulder, gameDt, now)
	checkStall(boulder, now)
	squash(boulder, boulder.At, radiusOf(boulder) + BoulderRunCore.Reach(boulder.Speed))
	-- Stunned, it hurts nobody: walking up to it is the slam's reward.
	if boulder.Phase == "Rolling" and not isDazed then runOver(boulder, now) end
	send(boulder, gameDt)
end

return Boulder
