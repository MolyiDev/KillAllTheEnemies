-- The Crystal Siege (PlanEvents.md section 6, item 21; Architecture.md, "The Crystal Siege"; banner DEFEND THE
-- CRYSTAL): a crystal with a turret for each player standing (LEAST_TURRETS at least, each fixed round it and turning
-- all the way round) lands in an open space under a dome, its landing drawing the whole map's crowd onto it and nobody
-- else (a ward the crowd bites, DefenseService). Once the dome bursts a rush that is not the wave's rises round it and
-- the turrets kill it. Each player holds one side (the turret they man, else the one dealt to them, silent until they
-- do), its rush the heavy one; every other turret fires on its own, as well as any gunner, at its own rush and quarter,
-- so a side no player holds is never the one lost (the user, 2026-12-12: with every turret firing on its own the siege
-- was won from anywhere). No kill pays while it stands: each is a soul counted to its gunner (or the player whose gun
-- made it) and the Gold it would have paid goes into a pot; its end pays each player the pot's share of their souls and
-- a step by them, a step past Gold a chest with a relic (EnemiesService.AddKillTaker, SiegeCore.CHESTS). A gunner
-- takes no blow (the user, 2026-12-12: manning the big gun never costs a player their life; the worst is losing the
-- event). The rush pays nothing (Tags.Cursed) and takes a share of any blow but a turret's (Components.HitShare,
-- EnemiesService.FullShare). EventsService (init) schedules and steps it, never with a boss or the upgrade pod. Every
-- body it adds comes out of the cap (RoundService.MakeRoom) and counts toward no wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local ChestsService = require(script.Parent.Parent.Parent.ChestsService)
local DefenseService = require(script.Parent.Parent.Parent.DefenseService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RelicsService = require(script.Parent.Parent.Parent.RelicsService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local WeaponService = require(script.Parent.Parent.Parent.WeaponService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local SiegeCore = require(ReplicatedStorage.Shared.Core.SiegeCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local isRealPoint = require(ReplicatedStorage.GlobalShared.Utils.isRealPoint)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local chestShapes = require(ReplicatedStorage.Shared.Utils.chestShapes)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local navFoot = require(script.Parent.Parent.Parent.Parent.Utils.navFoot)
local roofSites = require(script.Parent.Parent.Parent.Parent.Utils.roofSites)
local Shares = require(script.Parent.Parent.Shares)
local Shockwave = require(script.Parent.Parent.Shockwave)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEvents = Network.Server.Events
local ClientNetworkSiege = Network.Client.Siege

local ALL_ENEMIES = DataCore.Enemies.All
-- Its prizes are steps of the Gold Zombie's jackpot and GEMS_SHARE of a Gem Zombie's for the same wave and party
-- (RoundCore.GetTreasurePot), as the other events pay (Balance.md section 9).
local GOLD_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local EnemiesQuery = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
local Layout = SiegeCore.Tune

local Tune = table.freeze({
	-- The first wave it can come on.
	FIRST_ROUND = 6,
	-- It lands in an open space, never by a wall (the user's, 2026-12-11). The map is scanned once a match, in the
	-- background (SCAN_CHUNK nodes a frame), on a lattice of every SCAN_EVERY-th nav cell each way: a spot is open when
	-- OPEN_RADII round it at OPEN_ANGLES each are floor on its own layer (within OPEN_STEP of its height), a few small
	-- props on them let go (OPEN_MISSES), no wall stands within WALL_CLEAR (flat, to its footprint: a part rising
	-- WALL_LIFT over the floor within WALL_HEIGHT and WALL_LONG long one way, never a thin pillar, a lone crate or a
	-- hurdle; the turrets' barrels reach 33.2 studs), and nothing at all stands in its plinth (PLINTH_CLEAR). As it is
	-- let go, one of the PICK_FROM open spots nearest a standing player (flat) that some player's field reaches,
	-- CLEAR_STUDS from every player and under no dome is drawn, turned (YAW_TRIES ways) so no turret or seat stands on
	-- a prop (TURRET_CLEAR, PROP_LIFT). With none found, it waits RETRY_SECONDS before the next look; a map with none
	-- never gets it.
	SCAN_EVERY = 3,
	SCAN_CHUNK = 300,
	CLEAR_STUDS = 10,
	OPEN_RADII = table.freeze({ 8, 14, 20, 27, 34 }),
	OPEN_ANGLES = 16,
	OPEN_STEP = 1.6,
	OPEN_MISSES = 6,
	WALL_CLEAR = 35,
	WALL_LIFT = 3,
	WALL_HEIGHT = 12,
	WALL_LONG = 6,
	PLINTH_CLEAR = 9,
	PROP_LIFT = 0.6,
	TURRET_CLEAR = 4,
	PICK_FROM = 6,
	YAW_TRIES = 12,
	RETRY_SECONDS = 2,
	-- A turret for each player standing as it falls, at least LEAST_TURRETS and at most MOST_TURRETS: solo, the player
	-- picks the side they hold and the others fire on their own (the user, 2026-12-12: one turret riding round the
	-- crystal after the aim felt horrible).
	LEAST_TURRETS = 4,
	MOST_TURRETS = 8,
	-- The crystal's plinth: HALF studs each way of whole nav cells, its outline OUTLINE each way, HEIGHT tall.
	HALF = 6,
	OUTLINE = 7.5,
	HEIGHT = 18,
	-- Game seconds from its zone's warning to its landing.
	FALL_SECONDS = 2.8,
	-- Its landing throws the monsters under its dome (SiegeCore's DOME_RADIUS) out past its wall and up (Shockwave); its
	-- shockwave drags every other within PULL_REACH a lurch of PULL_LURCH toward it, and from then on its pull
	-- (DefenseService.SetPull) draws the crowd: at 0 every monster goes for it, wherever the players are.
	LAND_THROW = table.freeze({
		Reach = Layout.DOME_RADIUS + 1,
		Past = 4,
		Step = 4,
		Tries = 4,
		Up = 26,
		Seconds = 0.6,
		Daze = 1,
		DazeSeconds = 0,
	}),
	-- Its burst at the end (as clients draw it: SiegeCore's SHUDDER after it is over, at once broken) throws the crowd
	-- as far, higher, and lets them go dazed for a while: the prizes come up round its turrets with nobody on them (the
	-- user, 2026-12-12: "so the player has some time to appreciate their rewards").
	END_THROW = table.freeze({
		Reach = Layout.DOME_RADIUS + 1,
		Past = 6,
		Step = 4,
		Tries = 4,
		Up = 34,
		Seconds = 0.55,
		Daze = 0.3,
		DazeSeconds = 3,
	}),
	PULL_REACH = 160,
	PULL_LURCH = 12,
	PULL = 0,
	-- Its health: HEALTH times the wave's damage scale, as much again for each player past the first (each holds a side
	-- of their own). A bite of the wave's crowd lands CROWD_BITE of itself: the rush is what breaks it, the crowd (4 more
	-- a wave) what makes a later wave harder; no other wave opens while it stands (RoundService.HoldWaves). Set by
	-- tools/lune/siege.luau for a 30 s siege (the user, 2026-12-17: "too easy"; Balance.md section 9): nobody on the
	-- turret breaks it in 10 to 16 s; a slow gunner keeps about a third to wave 12, loses a quarter at 20 and all at 30;
	-- a fair one keeps 57% at wave 6, 44% at 20 and loses a quarter at 30; a quick one 77% to 66%.
	HEALTH = 750,
	HEALTH_PER_PLAYER = 1,
	CROWD_BITE = 1,
	-- The rush is a swarm (the user, 2026-12-12: "it should feel like a swarm, hitting the 200 count or more"): in each
	-- turret's slice a pack of PACK rises every EVERY seconds (from the first to the last of the siege), PACK_SPREAD
	-- studs round its spot, RUSH_RADIUS out from the crystal inside the slice's RUSH_ARC share (far from the turrets, the
	-- user's 2026-12-12: "they should have a lot of space in between"; no floor that far, nearer down to RUSH_NEAREST,
	-- just outside its dome), until the slice has its MOST standing, swelling from FIRST to LAST: solo up to 110 on the
	-- side held (as many as its gunner lets stand: about 85 round a slow one, 69 a fair one, 56 a quick one) and 60 on
	-- each other, the cap (255) holding the rest. A side a player holds rises HELD_, each of its bites RUSH_BITE of
	-- itself; one firing on its own RUSH_, its bites nothing (a side no player holds is never the one lost: its turret
	-- fires slower, AUTO_INTERVAL, so its swarm stands round it).
	HELD_EVERY_FIRST = 0.9,
	HELD_EVERY_LAST = 0.35,
	HELD_PACK = 3,
	HELD_MOST_FIRST = 40,
	HELD_MOST_LAST = 110,
	RUSH_BITE = 0.2,
	RUSH_EVERY_FIRST = 0.45,
	RUSH_EVERY_LAST = 0.3,
	RUSH_PACK = 3,
	RUSH_MOST_FIRST = 35,
	RUSH_MOST_LAST = 60,
	PACK_SPREAD = 4,
	-- A slice at its most looks again every RUSH_HOLD; the turrets' first rises are RUSH_STAGGER apart.
	RUSH_HOLD = 0.3,
	RUSH_STAGGER = 0.15,
	RUSH_RADIUS = NumberRange.new(70, 95),
	RUSH_NEAREST = 60,
	RUSH_ARC = 0.8,
	RUSH_TRIES = 8,
	RUSH_STEP = 4,
	-- What it makes of the wave's monster from the first to the last of the siege: the turret's shots it takes (its
	-- health, whatever the monster: it walks in from far off, so it holds up under fire longer, the user's 2026-12-12
	-- "make them have more life to get more closer"), damage and speed times the wave's.
	RUSH_SHOTS = NumberRange.new(2, 3),
	RUSH_DAMAGE = NumberRange.new(1, 1.3),
	RUSH_SPEED = NumberRange.new(1.05, 1.35),
	-- The share of a blow the rush takes from anything but a turret (the players' own guns barely scratch it). Set by
	-- play.
	HIT_SHARE = 0.15,
	-- The turret's gun (SiegeCore.GUN) kills any body of the wave's draw in one shot (the user, 2026-12-12, "the turrets
	-- should obliterate enemies"); the rush takes RUSH_SHOTS. A turret no player holds
	-- fires every AUTO_INTERVAL at the nearest body it can reach within AUTO_REACH, the crowd in its own quarter first
	-- (it bites), else its own rush (never a held side's), picked anew every AUTO_PICK seconds or as soon as it falls.
	AUTO_INTERVAL = 0.35,
	AUTO_REACH = 110,
	AUTO_PICK = 0.25,
	-- A manned turret fires only while its gunner's aim keeps coming (Siege.SiegeAim, ~15 a second): AIM_STALE seconds
	-- without one and it holds. At most MOST_SHOTS a frame (a hitch never fires a burst).
	AIM_STALE = 0.4,
	-- A gunner is held to the seat only from MOUNT_GRACE game seconds after the mount: their client moves the body onto
	-- it only once told (Events.SiegeGunners), a round trip later.
	MOUNT_GRACE = 1.2,
	MOST_SHOTS = 3,
	-- Over: its rush crumbles from it outward over CRUMBLE_SECONDS.
	CRUMBLE_SECONDS = 0.7,
	-- Its end's show, which the boss, the upgrade pod and the next event wait out (Settles): it and its turrets sink
	-- SETTLE_SECONDS after its last prize stands (siegeShow's SINK_FROM and most of its SINK_SECONDS), and a chest
	-- stands open CHEST_SETTLE after it pops (chestFx's longest Hold and most of huntPieces' sink).
	SETTLE_SECONDS = 2.4,
	CHEST_SETTLE = 4.8,
	-- Each turret's foot on the nav grid once its dome is down (it walls the floor until then): a wall every field
	-- routes round, so the crowd walks round a turret and its gunner instead of through them (the user, 2026-12-12: a
	-- body inside the gun could not be aimed at). Its pedestal and its gunner swung round the pivot.
	TURRET_WALL = 4.5,
	-- Each prize step pays these shares of a player's part of the Gold Zombie's jackpot, and GEMS_SHARE of a Gem
	-- Zombie's in the same shares.
	STEP_PAY = table.freeze({ 0.35, 0.7, 1, 1.4, 2 }),
	GEMS_SHARE = 0.6,
	-- Its dome's key among the arena's domes (GlobalShared/Utils/domes).
	DOME = "CrystalSiege",
	-- Its health and souls are sent at most this often while they change; the aims this often while a turret is manned.
	SEND_SECONDS = 0.1,
	AIM_SECONDS = 0.1,
})

local Siege = {}

-- Its place among the run's events (Types.TEventKind): one group with the other three picked on 2026-12-11 (the Hot
-- Potato, the Boulder Run, the Crusher), so none of them follows another.
Siege.Name = "Siege"
Siege.Group = "Picked"
Siege.FirstRound = Tune.FIRST_ROUND
Siege.Events = table.freeze({ EEventsIds.CrystalSiege })

-- How it ended (Events.SiegeEnded).
local EOutcome = table.freeze({
	Done = 0,
	Broken = 1,
	Recalled = 2,
	Gone = 3,
})

-- The open-floor test's ring points round a spot (OPEN_RADII at OPEN_ANGLES each), worked out once.
local OPEN_RING: { Vector3 } = {}
for _, radius in Tune.OPEN_RADII do
	for step = 0, Tune.OPEN_ANGLES - 1 do
		table.insert(OPEN_RING, SiegeCore.Out(step / Tune.OPEN_ANGLES * 2 * math.pi) * radius)
	end
end
table.freeze(OPEN_RING)

-- The crystal's outline: a square OUTLINE each way.
local SHAPE: { Vector3 } = table.freeze({
	Vector3.new(-Tune.OUTLINE, 0, -Tune.OUTLINE),
	Vector3.new(Tune.OUTLINE, 0, -Tune.OUTLINE),
	Vector3.new(Tune.OUTLINE, 0, Tune.OUTLINE),
	Vector3.new(-Tune.OUTLINE, 0, Tune.OUTLINE),
})

type TTurret = {
	Index: number,
	-- The way it faces out from the crystal.
	Angle: number,
	-- The player it was dealt to as it fell (every turret, to the players in turn), its gunner now and the last one it
	-- had (whose name its shots are dealt in: creditOf).
	Owner: Player?,
	Gunner: Player?,
	LastGunner: Player?,
	-- The player whose side it is while they man no turret (the first turrets, one a player), and whether a player
	-- holds it this frame (markHeld): it never fires on its own then, and its rush is the heavy one.
	SideOf: Player?,
	IsHeld: boolean,
	-- Game clock it was last mounted.
	MountedAt: number,
	-- Its gunner's aim as last sent (SiegeCore.Clamp as it is fired), whether the trigger is held, and the game clock it
	-- came.
	Aim: Vector3,
	IsFiring: boolean,
	AimAt: number,
	-- Game clock of its next shot, its shots' count (their seed), and auto-fire's body and when it is picked next.
	NextShotAt: number,
	Shots: number,
	Target: jecs.Entity<any>?,
	PickAt: number,
	-- Its next rise of the rush and the bodies of it it raised still standing.
	RushAt: number,
	Rush: number,
}

-- An open spot (the scan's): where, and its node.
type TSpot = { At: Vector3, Node: number }

type TSiege = {
	At: Vector3,
	Yaw: number,
	Count: number,
	LandsAt: number,
	-- The spot held for it while it falls (DefenseService.HoldWard), then its ward's id (the same).
	WardId: number,
	IsStanding: boolean,
	-- Game clock: its dome's fall and the rush's first rise, and its end.
	StartsAt: number,
	-- Its dome stands, and the nav nodes it walls off; its turrets' feet walled once it is down (TURRET_WALL).
	IsDomed: boolean,
	DomeNodes: { number },
	TurretNodes: { number },
	EndsAt: number,
	Health: number,
	MaxHealth: number,
	Turrets: { TTurret },
	-- Its gun with its damage for the wave.
	Gun: TData.TGun,
	-- Its rush standing, by the turret whose slice raised it.
	Rush: { [jecs.Entity<any>]: number },
	Souls: { [Player]: number },
	TotalSouls: number,
	-- The Gold its kills would have paid as they fell (none pays then: EnemiesService.AddKillTaker), split by souls at
	-- its end.
	Pot: number,
	-- A player's part of the jackpot (Gold, Gems), its steps' base.
	GoldEach: number,
	GemsEach: number,
	Complete: (player: Player) -> (),
	IsDirty: boolean,
	SendAccumulator: number,
	AimAccumulator: number,
}

local active: TSiege? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
-- Its rush still to crumble once it is over: each body and the game clock it goes at.
local crumbling: { [jecs.Entity<any>]: number } = {}
-- The turret firing now, while its shot is dealt: a body that dies meanwhile is its kill (OnEnemyRemoving).
local firing: TTurret? = nil
local failedAt = -math.huge
-- The scan of the map in play: its nav grid, its open spots, and whether it is done.
local scan: { Nav: ArenaCore.TNavGrid, Spots: { TSpot }, IsDone: boolean }? = nil
-- The monsters being thrown out by its landing or its burst (Shockwave), since when and how; and its burst's throw to
-- come, where and at what game clock.
local flung: { Shockwave.TFlung } = {}
local flungAt = 0
local flungBy: Shockwave.TThrow = Tune.LAND_THROW
local burstDue: { At: vector, Due: number }? = nil
local random = Random.new()
local reusableBodies: { jecs.Entity<any> } = {}
local reusableOne: { jecs.Entity<any> } = table.create(1)
local reusablePool: { TData.TEnemy } = {}
local reusablePlayers: { Player } = {}
local reusableIndices: { number } = {}
local reusableSteps: { number } = {}
local reusableAims: { Vector3 } = {}
-- This frame's shots and souls, sent once at the end of the step.
local shotTurrets: { number } = {}
local shotTos: { Vector3 } = {}
local soulTurrets: { number } = {}
local soulFroms: { Vector3 } = {}
-- Prize chests still to open, each its player's relic granted out of its mouth at its game clock.
local chestsDue: { { Player: Player, Chest: number, At: Vector3, Due: number } } = {}

function Siege.Running(): number?
	return if active then EEventsIds.CrystalSiege else nil
end

function Siege.Settles(): number
	return settlesAt
end

-- Whether every standing player is CLEAR_STUDS (flat) from (x, z).
local function isClear(x: number, z: number): boolean
	for _, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - x, feet.Z - z
		if dx * dx + dz * dz < Tune.CLEAR_STUDS * Tune.CLEAR_STUDS then return false end
	end
	return true
end

-- Whether some player's field reaches `node`.
local function isNodeReached(node: number): boolean
	for _, field in NavService.CharacterFields do
		if field.IsReady and buffer.readu32(field.Dist, node * 4) ~= NavService.INF then return true end
	end

	return false
end

-- The node of the floor at (x, z) within `step` of `y`, or NO_NODE.
local function nodeNear(nav: ArenaCore.TNavGrid, x: number, y: number, z: number, step: number): number
	local node = ArenaCore.NodeAt(nav, x, y + step, z, 0)
	if node == ArenaCore.NO_NODE then return node end
	if math.abs(ArenaCore.NodeHeight(nav, node) - y) > step then return ArenaCore.NO_NODE end
	return node
end

-- Whether the floor round `feet` is open on its own layer: OPEN_MISSES of its ring points may miss (a pillar, a crate).
local function isOpenFloor(nav: ArenaCore.TNavGrid, feet: Vector3): boolean
	local misses = 0
	for _, out in OPEN_RING do
		if nodeNear(nav, feet.X + out.X, feet.Y, feet.Z + out.Z, Tune.OPEN_STEP) ~= ArenaCore.NO_NODE then continue end
		misses += 1
		if misses > Tune.OPEN_MISSES then return false end
	end
	return true
end

-- How far the nearest part of the map standing over `feet` is (mapRoom.NearestWall): walls with `isWall`, else any.
local function wallNear(feet: Vector3, reach: number, isWall: boolean): number
	local at = vector.create(feet.X, feet.Y, feet.Z)
	if isWall then return mapRoom.NearestWall(at, reach, Tune.WALL_LIFT, Tune.WALL_HEIGHT, Tune.WALL_LONG) end
	return mapRoom.NearestWall(at, reach, Tune.PROP_LIFT, Tune.WALL_HEIGHT, 0)
end

-- The map's open spots, found once a match a few hundred nodes a frame (the nav grid and the map stand still). None are
-- looked for under a rock roof, where it never comes (NeedsSky).
local function scanMap(nav: ArenaCore.TNavGrid)
	local made = { Nav = nav, Spots = {} :: { TSpot }, IsDone = roofSites.HasRoof() }
	scan = made
	if made.IsDone then return end
	task.spawn(function()
		local cellSize, originX, originZ = nav.CellSize, nav.OriginX, nav.OriginZ
		for node = 0, nav.NodeCount - 1 do
			if node % Tune.SCAN_CHUNK == 0 then task.wait() end
			if scan ~= made then return end
			local x, z = ArenaCore.NodeXZ(nav, node)
			local cellX = math.round((x - originX) / cellSize)
			local cellZ = math.round((z - originZ) / cellSize)
			if cellX % Tune.SCAN_EVERY ~= 0 or cellZ % Tune.SCAN_EVERY ~= 0 then continue end
			local feet = Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
			if not isOpenFloor(nav, feet) then continue end
			if wallNear(feet, Tune.WALL_CLEAR, true) < Tune.WALL_CLEAR then continue end
			if wallNear(feet, Tune.PLINTH_CLEAR, false) < Tune.PLINTH_CLEAR then continue end
			table.insert(made.Spots, { At = feet, Node = node })
		end
		made.IsDone = true
	end)
end

-- Whether every turret of `count` turned to `yaw` round `at`, and its gunner's seat, stands clear of any prop.
local function isTurretRoom(at: Vector3, yaw: number, count: number): boolean
	for index = 1, count do
		local out = SiegeCore.Out(SiegeCore.TurretAngle(yaw, index, count))
		local base = at + out * Layout.GUN_RADIUS
		local seat = at + out * (Layout.GUN_RADIUS - Layout.SEAT_BACK)
		if wallNear(base, Tune.TURRET_CLEAR, false) < Tune.TURRET_CLEAR then return false end
		if wallNear(seat, Tune.TURRET_CLEAR * 0.5, false) < Tune.TURRET_CLEAR * 0.5 then return false end
	end
	return true
end

-- The way toward the nearest standing player from `at` (a random one with nobody near).
local function yawToward(at: Vector3): number
	local yaw = random:NextNumber(-math.pi, math.pi)
	local nearestSq = math.huge
	for _, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - at.X, feet.Z - at.Z
		local sq = dx * dx + dz * dz
		if sq < nearestSq and sq > 1e-4 then
			nearestSq = sq
			yaw = math.atan2(dx, dz)
		end
	end
	return yaw
end

-- Where it lands with `count` turrets, its first turret's way (toward the nearest standing player, turned on as far as
-- its turrets need to stand clear) and the spot held for it: nil while the map is still being scanned or with no open
-- spot free now.
local function pickLanding(count: number): (Vector3?, number, number?)
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return nil, 0, nil end
	local made = scan
	if not made or made.Nav ~= nav then
		scanMap(nav)
		return nil, 0, nil
	end
	if not made.IsDone then return nil, 0, nil end

	-- The free ones, nearest a standing player first: the fight is where the squad is.
	local picks: { TSpot } = {}
	local distances: { [TSpot]: number } = {}
	for _, spot in made.Spots do
		local feet = spot.At
		if not isNodeReached(spot.Node) or not isClear(feet.X, feet.Z) then continue end
		local at = vector.create(feet.X, feet.Y, feet.Z)
		if domes.Around(at) or domes.NearOutside(at, Layout.DOME_RADIUS, Tune.HEIGHT) then continue end
		if not mapRoom.IsFree(at, Layout.DOME_RADIUS) then continue end
		local nearest = math.huge
		for _, root in CharactersQuery do
			local dx, dz = root.Position.X - feet.X, root.Position.Z - feet.Z
			nearest = math.min(nearest, dx * dx + dz * dz)
		end
		distances[spot] = nearest
		table.insert(picks, spot)
	end
	table.sort(picks, function(a, b)
		return distances[a] < distances[b]
	end)
	for index = #picks, Tune.PICK_FROM + 1, -1 do
		picks[index] = nil
	end
	while #picks > 0 do
		local spot = table.remove(picks, random:NextInteger(1, #picks)) :: TSpot
		local where = DefenseService.WardSpot(spot.At, Tune.HALF, SHAPE, 0)
		if not where then continue end
		local toward = yawToward(where)
		for try = 0, Tune.YAW_TRIES - 1 do
			local yaw = toward + try * 2 * math.pi / (Tune.YAW_TRIES * count)
			if not isTurretRoom(where, yaw, count) then continue end
			local holdId = DefenseService.HoldWard(where, Tune.HALF, SHAPE, 0)
			if holdId then return where, yaw, holdId end
			break
		end
	end

	return nil, 0, nil
end

-- Drops it now with a turret for each player standing. Returns whether it did: not with one running, with nobody
-- standing, or with no open floor found (looked for again only RETRY_SECONDS on). `complete` is told of each player
-- it paid as it ends, unless the run ended with it: they completed it.
function Siege.Start(complete: (player: Player) -> ()): boolean
	if active then return false end
	local now = TimeCore.GameClock
	if now - failedAt < Tune.RETRY_SECONDS then return false end

	table.clear(reusablePlayers)
	local players = 0
	for characterEntity in CharactersQuery do
		local player = Shares.PlayerOf(characterEntity)
		if not player or players >= Tune.MOST_TURRETS then continue end
		players += 1
		reusablePlayers[players] = player
	end
	if players == 0 then return false end
	local count = math.max(players, Tune.LEAST_TURRETS)
	local spot, yaw, holdId = pickLanding(count)
	if not spot or not holdId then
		failedAt = now
		return false
	end

	local turrets = table.create(count)
	for index = 1, count do
		turrets[index] = {
			Index = index,
			Angle = SiegeCore.TurretAngle(yaw, index, count),
			-- A turret past the players' is dealt to them in turn: its kills pay its owner.
			Owner = reusablePlayers[(index - 1) % players + 1],
			Gunner = nil,
			LastGunner = nil,
			SideOf = reusablePlayers[index],
			IsHeld = false,
			MountedAt = -math.huge,
			Aim = spot,
			IsFiring = false,
			AimAt = -math.huge,
			NextShotAt = 0,
			Shots = 0,
			Target = nil,
			PickAt = 0,
			RushAt = math.huge,
			Rush = 0,
		}
	end
	table.clear(reusablePlayers)
	active = {
		At = spot,
		Yaw = yaw,
		Count = count,
		LandsAt = now + Tune.FALL_SECONDS,
		WardId = holdId,
		IsStanding = false,
		StartsAt = math.huge,
		IsDomed = false,
		DomeNodes = {},
		TurretNodes = {},
		EndsAt = math.huge,
		Health = 0,
		MaxHealth = 0,
		Turrets = turrets,
		Gun = SiegeCore.GUN,
		Rush = {},
		Souls = {},
		TotalSouls = 0,
		Pot = 0,
		GoldEach = 0,
		GemsEach = 0,
		Complete = complete,
		IsDirty = false,
		SendAccumulator = 0,
		AimAccumulator = 0,
	}
	mapRoom.Hold(Siege.Name, vector.create(spot.X, spot.Y, spot.Z), Layout.DOME_RADIUS)
	ServerNetworkEvents.SiegeFalling.FireAll(spot :: any, yaw, count, Tune.FALL_SECONDS)
	return true
end

local function healthShare(siege: TSiege): number
	return if siege.MaxHealth > 0 then math.clamp(siege.Health / siege.MaxHealth, 0, 1) else 0
end

-- The turret `player` mans, nil for none.
local function turretOf(siege: TSiege, player: Player): TTurret?
	for _, turret in siege.Turrets do
		if turret.Gunner == player then return turret end
	end
	return nil
end

function Siege.IsGunner(player: Player): boolean
	return active ~= nil and turretOf(active, player) ~= nil
end

-- Whose name a turret's shots are dealt in (a wave body it kills pays them): its gunner, the last it had, or the player
-- it was dealt to. Its souls count to its gunner only.
local function creditOf(turret: TTurret): Player?
	local player = turret.Gunner or turret.LastGunner or turret.Owner
	return if player and player.Parent then player else nil
end

-- Every turret manned now, to `player` or everybody.
local function sendGunners(siege: TSiege, player: Player?)
	table.clear(reusablePlayers)
	table.clear(reusableIndices)
	local count = 0
	for _, turret in siege.Turrets do
		local gunner = turret.Gunner
		if not gunner then continue end
		count += 1
		reusablePlayers[count] = gunner
		reusableIndices[count] = turret.Index
	end
	if player then
		ServerNetworkEvents.SiegeGunners.Fire(player, reusablePlayers, reusableIndices)
	else
		ServerNetworkEvents.SiegeGunners.FireAll(reusablePlayers, reusableIndices)
	end
	table.clear(reusablePlayers)
	table.clear(reusableIndices)
end

local function sendProgress(siege: TSiege, player: Player)
	local own = math.min(siege.Souls[player] or 0, 65535)
	ServerNetworkEvents.SiegeProgress.Fire(player, healthShare(siege), own, math.min(siege.TotalSouls, 65535))
end

-- Catches a player who came into the run up on it: falling, or standing with its gunners and count.
function Siege.SendState(player: Player)
	local siege = active
	if not siege then return end
	local now = TimeCore.GameClock
	if not siege.IsStanding then
		local left = math.max(siege.LandsAt - now, 0)
		ServerNetworkEvents.SiegeFalling.Fire(player, siege.At :: any, siege.Yaw, siege.Count, left)
		return
	end

	local left = math.max(siege.EndsAt - now, 0)
	ServerNetworkEvents.SiegeLanded.Fire(
		player,
		siege.At :: any,
		siege.Yaw,
		siege.Count,
		left,
		healthShare(siege),
		true
	)
	sendGunners(siege, player)
	sendProgress(siege, player)
end

-- `turret`'s gunner off it (left, downed, gone): it fires on its own from now.
local function dismount(siege: TSiege, turret: TTurret)
	local gunner = turret.Gunner
	if not gunner then return end
	turret.Gunner = nil
	turret.LastGunner = gunner
	turret.IsFiring = false
	sendGunners(siege)
end

-- Its rush crumbles from it outward, nearest first, over CRUMBLE_SECONDS: blown apart by nobody, paying nothing.
local function crumble(siege: TSiege, now: number)
	local farthest = 0
	for entity in siege.Rush do
		local position = EnemyWorld:get(entity, Components.Position)
		if position then
			farthest = math.max(farthest, (Vector3.new(position.x, position.y, position.z) - siege.At).Magnitude)
		end
	end
	for entity in siege.Rush do
		local position = EnemyWorld:get(entity, Components.Position)
		local distance = if position then (Vector3.new(position.x, position.y, position.z) - siege.At).Magnitude else 0
		crumbling[entity] = now + Tune.CRUMBLE_SECONDS * (if farthest > 0 then distance / farthest else 0)
	end
	table.clear(siege.Rush)
end

-- The turret `player`'s prize lands at: the one they last manned, else the one dealt to them (0: none).
local function prizeTurret(siege: TSiege, player: Player): number
	for _, turret in siege.Turrets do
		if turret.Gunner == player then return turret.Index end
	end
	for _, turret in siege.Turrets do
		if turret.LastGunner == player then return turret.Index end
	end
	for _, turret in siege.Turrets do
		if turret.Owner == player then return turret.Index end
	end
	return 0
end

-- Its dome down (its time up, or the event over): the arena's domes and the nav grid let go.
local function dropDome(siege: TSiege)
	if not siege.IsDomed then return end
	siege.IsDomed = false
	domes.Clear(Tune.DOME)
	navFoot.Free(siege.DomeNodes)
	table.clear(siege.DomeNodes)
end

-- Its turrets' feet walled on the nav grid (once its dome's wall is let go: a node walls once, navFoot), or opened.
local function wallTurrets(siege: TSiege, isWalled: boolean)
	navFoot.Free(siege.TurretNodes)
	if not isWalled then return end
	for _, turret in siege.Turrets do
		local foot = siege.At + SiegeCore.Out(turret.Angle) * Layout.GUN_RADIUS
		navFoot.Wall(vector.create(foot.X, foot.Y, foot.Z), Tune.TURRET_WALL, siege.TurretNodes)
	end
end

-- The chests of the first `count` paid (reusablePlayers, reusableSteps: a step 0 up, reusableIndices: their turret),
-- each to open where and when its prize does on every client (SiegeCore's timing and PrizeOrder).
local function dueChests(siege: TSiege, now: number, count: number)
	local ladder = table.create(count)
	for index = 1, count do
		ladder[index] = reusableSteps[index] + 1
	end
	local places = SiegeCore.PrizeOrder(ladder)
	for index = 1, count do
		local step = ladder[index]
		local name = Layout.CHESTS[step] or ""
		local turret = siege.Turrets[reusableIndices[index]]
		if name == "" or not turret then continue end
		local feet = SiegeCore.PrizeAt(siege.At, turret.Angle)
		table.insert(chestsDue, {
			Player = reusablePlayers[index],
			Chest = step - 1,
			At = feet + Vector3.yAxis * chestShapes(name).Mouth,
			Due = now
				+ Layout.SHUDDER
				+ Layout.PRIZE_FROM
				+ (places[index] - 1) * Layout.PRIZE_EVERY
				+ (Layout.CHEST_OPENS[step] or 0),
		})
	end
end

-- Each chest whose time has come: its relic out of its mouth to its player.
local function stepChests(now: number)
	for index = #chestsDue, 1, -1 do
		local due = chestsDue[index]
		if now < due.Due then continue end
		table.remove(chestsDue, index)
		local odds = RelicsCore.CHEST_ODDS[due.Chest]
		if odds and due.Player.Parent then RelicsService.GrantRolled(due.Player, odds, RelicsCore.HOW.Found, due.At) end
	end
end

-- Ends it now as `outcome` says: every player paid their step (by their souls; broken, the first; gone, nothing) and
-- told everybody's, its ward taken down, its gunners let go and its rush crumbling.
local function finish(siege: TSiege, outcome: number)
	active = nil
	mapRoom.Free(Siege.Name)
	local now = TimeCore.GameClock
	dropDome(siege)
	wallTurrets(siege, false)
	RoundService.HoldWaves(0)
	-- Its burst throws the crowd off its prizes.
	if siege.IsStanding and outcome ~= EOutcome.Gone then
		local due = if outcome == EOutcome.Broken then now else now + Layout.SHUDDER
		burstDue = { At = vector.create(siege.At.X, siege.At.Y, siege.At.Z), Due = due }
	end
	if siege.IsStanding then
		DefenseService.RemoveWard(siege.WardId)
	else
		DefenseService.FreeHold(siege.WardId)
	end
	for _, turret in siege.Turrets do
		turret.Gunner = nil
	end
	ServerNetworkEvents.SiegeGunners.FireAll({}, {})
	crumble(siege, now)

	local players = Players:GetPlayers()
	table.clear(reusablePlayers)
	table.clear(reusableSteps)
	table.clear(reusableIndices)
	local golds: { [Player]: number } = {}
	local gems: { [Player]: number } = {}
	local count = 0
	local isPaid = outcome ~= EOutcome.Gone and siege.IsStanding
	-- The pot goes by souls among the players here; with none of them having any, it is lost.
	local souls = 0
	for _, player in players do
		souls += siege.Souls[player] or 0
	end
	for _, player in players do
		if not isPaid then break end
		local step = if outcome == EOutcome.Broken then 1 else SiegeCore.StepOf(siege.Souls[player] or 0)
		local share = Tune.STEP_PAY[step] or 0
		local potShare = if souls > 0 then siege.Pot * (siege.Souls[player] or 0) / souls else 0
		local gold = math.max(math.floor(siege.GoldEach * share + potShare), 1)
		local gem = math.floor(siege.GemsEach * share)
		EconomyService.AddGold(player, gold, EEconomySources.Event)
		golds[player] = gold
		gems[player] = if gem > 0 then EconomyService.AddGameplayGems(player, gem, EEconomySources.Event) else 0
		count += 1
		reusablePlayers[count] = player
		reusableSteps[count] = step - 1
		reusableIndices[count] = prizeTurret(siege, player)
	end

	if outcome ~= EOutcome.Broken then dueChests(siege, now, count) end
	settlesAt = now
	if isPaid then
		local lastPrize = Layout.SHUDDER + Layout.PRIZE_FROM + math.max(count - 1, 0) * Layout.PRIZE_EVERY
		settlesAt = now + lastPrize + Tune.SETTLE_SECONDS
		for _, due in chestsDue do
			settlesAt = math.max(settlesAt, due.Due + Tune.CHEST_SETTLE)
		end
	end

	for _, player in players do
		local index = table.find(reusablePlayers, player)
		local step = if index then reusableSteps[index] else 0
		local gold = math.min(golds[player] or 0, 65535)
		local gem = math.min(gems[player] or 0, 65535)
		ServerNetworkEvents.SiegeEnded.Fire(
			player,
			outcome,
			step,
			gold,
			gem,
			reusablePlayers,
			reusableSteps,
			reusableIndices
		)
		if gold + gem > 0 then siege.Complete(player) end
	end
	table.clear(reusablePlayers)
	table.clear(reusableSteps)
	table.clear(reusableIndices)
end

-- Its prizes' ward over where its dome stood (ChestsService.Ward), from its burst until the last chest's relic has
-- landed: none with no chest to open.
local function wardPrizes(at: vector, now: number)
	local seconds = 0
	for _, due in chestsDue do
		local odds = RelicsCore.CHEST_ODDS[due.Chest]
		if odds then seconds = math.max(seconds, ChestsCore.WardSeconds(due.Due - now, odds)) end
	end
	ChestsService.Ward(at, Layout.DOME_RADIUS, seconds, 0, false)
end

-- The monsters thrown out carried along their way, and let go at its end (or at once with `isDone`: the run over); its
-- burst's throw once it is due, its prizes' ward with it.
local function stepFlung(now: number, isDone: boolean)
	local due = burstDue
	if due and (isDone or now >= due.Due) then
		burstDue = nil
		if not isDone then
			flungBy = Tune.END_THROW
			flungAt = now
			Shockwave.Throw(due.At, flungBy, flung)
			wardPrizes(due.At, now)
		end
	end
	Shockwave.Step(flung, flungBy, now - flungAt, isDone)
end

-- Recalled now, paid by the souls so far (the console's `event clear`).
function Siege.Sink()
	local siege = active
	if siege then finish(siege, EOutcome.Recalled) end
end

-- The console's `siege`: `player` given `souls` souls and it ended now as held, to see a prize step. Returns whether
-- one stood.
function Siege.Win(player: Player, souls: number): boolean
	local siege = active
	if not siege or not siege.IsStanding then return false end
	siege.Souls[player] = souls
	finish(siege, EOutcome.Done)
	return true
end

-- The run ended: it is gone at once.
function Siege.Stop()
	local siege = active
	if siege then finish(siege, EOutcome.Gone) end
	settlesAt = 0
	table.clear(crumbling)
	table.clear(chestsDue)
	stepFlung(0, true)
	burstDue = nil
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Down: its ward stands where it fell with its health for the wave and party, its dome over it, the monsters under it
-- flung out past its wall, every other on the map lurched toward it by its shockwave and drawn by its pull from now on.
local function land(siege: TSiege, now: number)
	local round = math.max(RoundService.Round, 1)
	local players = math.max(#Players:GetPlayers(), 1)
	local healthScale, damageScale = RoundCore.GetScales(round)
	local holders = math.min(players, Tune.MOST_TURRETS)
	local health = Tune.HEALTH * damageScale * (1 + Tune.HEALTH_PER_PLAYER * (holders - 1))
	siege.Health = health
	siege.MaxHealth = health
	-- Its gun's blow: the toughest body of the wave's draw, so every one of the crowd falls to one shot.
	local toughest = 0
	RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	for _, enemyData in reusablePool do
		toughest = math.max(toughest, enemyData.BaseMaxHealth)
	end
	table.clear(reusablePool)
	local gun = table.clone(SiegeCore.GUN)
	gun.Damage = math.max(toughest, gun.Damage) * healthScale
	siege.Gun = gun
	local gold = if GOLD_PRIZE and GOLD_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GOLD_PRIZE.Treasure, round, players)
		else 0
	local gem = if GEM_PRIZE and GEM_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, players) * Tune.GEMS_SHARE
		else 0
	siege.GoldEach = gold / players
	siege.GemsEach = gem / players

	local placed = DefenseService.PlaceWard(siege.WardId, Tune.HEIGHT, health, function(biter, damage: number): number
		if active ~= siege then return 0 end
		if biter then
			local index = siege.Rush[biter]
			local turret = if index then siege.Turrets[index] else nil
			if not index then
				damage *= Tune.CROWD_BITE
			elseif turret and turret.IsHeld then
				damage *= Tune.RUSH_BITE
			else
				return 0
			end
		end
		siege.Health = math.max(siege.Health - damage, 0)
		siege.IsDirty = true
		return damage
	end, function()
		if active == siege then finish(siege, EOutcome.Broken) end
	end)
	-- Its spot was taken from under it (the run cleared every ward): nothing stands.
	if not placed then
		finish(siege, EOutcome.Gone)
		return
	end

	DefenseService.SetPull(siege.WardId, Tune.PULL)
	siege.IsStanding = true
	siege.StartsAt = now + Layout.DOME_SECONDS
	siege.EndsAt = siege.StartsAt + Layout.SIEGE_SECONDS
	-- No wave opens or is skipped while it stands (the user, 2026-12-12: "a lot of waves went through because of that
	-- event"): the rush is its fight.
	RoundService.HoldWaves(siege.EndsAt)
	for _, turret in siege.Turrets do
		turret.RushAt = siege.StartsAt + (turret.Index - 1) * Tune.RUSH_STAGGER
	end
	ServerNetworkEvents.SiegeLanded.FireAll(siege.At :: any, siege.Yaw, siege.Count, siege.EndsAt - now, 1, false)

	-- Its dome: no monster walks in (its floor walled on every field) and nobody inside is hurt or hurts.
	local at = vector.create(siege.At.X, siege.At.Y, siege.At.Z)
	local radius = Layout.DOME_RADIUS
	siege.IsDomed = true
	domes.Set(Tune.DOME, at, radius)
	siege.DomeNodes = navFoot.Wall(at, radius)

	-- The monsters under it thrown out past it and up; every other within PULL_REACH lurched toward it.
	flungBy = Tune.LAND_THROW
	flungAt = now
	Shockwave.Throw(at, flungBy, flung)
	local reach = Tune.LAND_THROW.Reach
	for enemyEntity, position in EnemiesQuery do
		local offset = position - at
		local flat = Vector3.new(offset.x, 0, offset.z)
		local distance = flat.Magnitude
		if distance > Tune.PULL_REACH or distance <= reach then continue end
		local lurch = math.min(Tune.PULL_LURCH, distance - reach - Tune.LAND_THROW.Past)
		if lurch <= 0 then continue end
		reusableOne[1] = enemyEntity
		EnemyMovementService.Push(reusableOne, -flat.Unit, lurch)
	end
	table.clear(reusableOne)
end

-- A floor in `turret`'s slice to raise one of the rush on, at the crystal's own level and reached by some player: nil
-- when none is found.
local function pickRush(siege: TSiege, turret: TTurret): Vector3?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local spread = SiegeCore.HalfArc(siege.Count) * Tune.RUSH_ARC
	for try = 1, Tune.RUSH_TRIES do
		local angle = turret.Angle + random:NextNumber(-spread, spread)
		-- Far out first, nearer each try that finds no floor.
		local inward = (try - 1) / math.max(Tune.RUSH_TRIES - 1, 1)
		local far = Tune.RUSH_RADIUS.Max + (Tune.RUSH_NEAREST - Tune.RUSH_RADIUS.Max) * inward
		local near = Tune.RUSH_RADIUS.Min + (Tune.RUSH_NEAREST - Tune.RUSH_RADIUS.Min) * inward
		local radius = random:NextNumber(near, far)
		local out = SiegeCore.Out(angle) * radius
		local x, z = siege.At.X + out.X, siege.At.Z + out.Z
		local node = nodeNear(nav, x, siege.At.Y, z, Tune.RUSH_STEP)
		if node == ArenaCore.NO_NODE or not isNodeReached(node) then continue end
		return Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
	end

	return nil
end

-- `range` at `share` (0 to 1) of the way from its Min to its Max.
local function along(range: NumberRange, share: number): number
	return range.Min + (range.Max - range.Min) * share
end

-- A pack of `count` of the rush rises in `turret`'s slice round one spot: monsters of the wave's draw, stronger and
-- faster the further on the siege is (`progress`, 0 to 1), paying nothing and scratched by anything but a turret.
local function risePack(siege: TSiege, turret: TTurret, progress: number, count: number)
	local at = pickRush(siege, turret)
	local nav = ArenaCore.Nav
	if not at or not nav then return end
	RoundService.MakeRoom(count)
	local round = math.max(RoundService.Round, 1)
	local weight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	local _, damageScale, speedScale = RoundCore.GetScales(round)
	-- Just under `shots` of the turret's blows, whatever the monster.
	local health = (math.floor(along(Tune.RUSH_SHOTS, progress) + 0.5) - 0.05) * siege.Gun.Damage
	local damage = damageScale * along(Tune.RUSH_DAMAGE, progress)
	local speed = speedScale * along(Tune.RUSH_SPEED, progress)
	for _ = 1, count do
		if not EnemiesService.HasRoom() then break end
		local enemyData = RoundCore.Draw(reusablePool, weight, random:NextNumber())
		if not enemyData then break end
		-- Scattered round its spot on the same floor, else on the spot itself.
		local around = SiegeCore.Out(random:NextNumber(0, 2 * math.pi)) * random:NextNumber(0, Tune.PACK_SPREAD)
		local x, z = at.X + around.X, at.Z + around.Z
		local node = nodeNear(nav, x, at.Y, z, Tune.RUSH_STEP)
		local spot = if node ~= ArenaCore.NO_NODE
			then vector.create(x, ArenaCore.NodeHeight(nav, node), z)
			else vector.create(at.X, at.Y, at.Z)
		local instanceId, entity =
			EnemiesService.Spawn(enemyData.Id, spot, health / math.max(enemyData.BaseMaxHealth, 1), damage, speed)
		if not instanceId or not entity then continue end
		EnemyWorld:add(entity, Tags.Cursed)
		EnemyWorld:set(entity, Components.HitShare, Tune.HIT_SHARE)
		siege.Rush[entity] = turret.Index
		turret.Rush += 1
	end
	table.clear(reusablePool)
end

-- Its next pack for `turret`: sooner the further on the siege is, never past its slice's most standing (swelling as it
-- goes); heavier on a side a player holds.
local function stepRush(siege: TSiege, turret: TTurret, now: number)
	if now < turret.RushAt or now >= siege.EndsAt then return end
	local isHeld = turret.IsHeld
	local progress = math.clamp((now - siege.StartsAt) / Layout.SIEGE_SECONDS, 0, 1)
	local mostFirst = if isHeld then Tune.HELD_MOST_FIRST else Tune.RUSH_MOST_FIRST
	local mostLast = if isHeld then Tune.HELD_MOST_LAST else Tune.RUSH_MOST_LAST
	local most = math.floor(mostFirst + (mostLast - mostFirst) * progress)
	if turret.Rush >= most then
		turret.RushAt = now + Tune.RUSH_HOLD
		return
	end
	risePack(siege, turret, progress, math.min(if isHeld then Tune.HELD_PACK else Tune.RUSH_PACK, most - turret.Rush))
	local first = if isHeld then Tune.HELD_EVERY_FIRST else Tune.RUSH_EVERY_FIRST
	local last = if isHeld then Tune.HELD_EVERY_LAST else Tune.RUSH_EVERY_LAST
	local every = first + (last - first) * progress
	turret.RushAt = now + every * random:NextNumber(0.8, 1.2)
end

-- Whether `point` is in `turret`'s own quarter round the crystal (flat): its slice without the part it shares.
local function isInQuarter(siege: TSiege, turret: TTurret, point: Vector3): boolean
	local angle = SiegeCore.AngleOf(siege.At, point)
	local delta = (angle - turret.Angle + math.pi) % (2 * math.pi) - math.pi
	return math.abs(delta) <= math.pi / siege.Count
end

-- The body a turret no player holds fires at: the nearest of the crowd in its quarter within AUTO_REACH (it bites),
-- else the nearest of its own rush, behind it too; only one its shot can reach (past its muzzle: SiegeCore's AIM_NEAR). Its chest,
-- or nil for none.
local function autoAim(siege: TSiege, turret: TTurret, now: number): Vector3?
	local target = turret.Target
	if now >= turret.PickAt or not target or not EnemyWorld:contains(target) then
		turret.PickAt = now + Tune.AUTO_PICK
		table.clear(reusableBodies)
		EnemiesSpatialHash:QueryRadius(siege.At.X, siege.At.Z, Tune.AUTO_REACH, collectBody)
		-- Its pivot down on the crystal's floor: a body nearer it than the muzzle is behind the shot's start.
		local base = SiegeCore.Pivot(siege.At, turret.Angle) - Vector3.yAxis * Layout.GUN_HEIGHT
		local best: jecs.Entity<any>? = nil
		local bestScore = math.huge
		for _, enemyEntity in reusableBodies do
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			if not position or EnemyWorld:has(enemyEntity, Tags.Boss) then continue end
			if EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
			local point = Vector3.new(position.x, siege.At.Y, position.z)
			local distance = (point - siege.At).Magnitude
			if (point - base).Magnitude < Layout.AIM_NEAR then continue end
			local owner = siege.Rush[enemyEntity]
			local isMine = if owner then owner == turret.Index else isInQuarter(siege, turret, point)
			if not isMine then continue end
			local score = distance + (if owner then Tune.AUTO_REACH else 0)
			if score < bestScore then
				best, bestScore = enemyEntity, score
			end
		end
		table.clear(reusableBodies)
		turret.Target = best
		target = best
	end
	if not target then return nil end
	local position = EnemyWorld:get(target, Components.Position)
	local enemyData = EnemyWorld:get(target, Components.Data)
	if not position or not enemyData then return nil end
	return Vector3.new(position.x, position.y + EnemiesCore.AimShape(enemyData).x, position.z)
end

-- One shot of `turret` at `aim` (held past its muzzle), dealt whole on the rush in its credited player's name; its kills
-- are its souls (OnEnemyRemoving).
local function fire(siege: TSiege, turret: TTurret, aim: Vector3)
	local player = creditOf(turret)
	local characterEntity = if player then getCharacterEntityFromPlayer(player) else nil
	if not characterEntity then return end
	local target = SiegeCore.Clamp(siege.At, turret.Angle, aim)
	local pivot = SiegeCore.Pivot(siege.At, turret.Angle)
	local way = target - pivot
	if way.Magnitude < 1 then return end
	local origin = pivot + way.Unit * Layout.MUZZLE
	-- Under its dome a shot stops on its inner wall (every client draws it there, rippling the wall).
	local shelter = if siege.IsDomed then domes.Around(origin :: any) else nil
	if shelter then target = domes.ClipTo(shelter, origin :: any, target :: any, 0.05) :: any end
	turret.Shots = (turret.Shots + 1) % 65536
	firing = turret
	EnemiesService.FullShare(true)
	WeaponService.ShootFrom(characterEntity, siege.Gun, origin, target, turret.Shots)
	EnemiesService.FullShare(false)
	firing = nil
	shotTurrets[#shotTurrets + 1] = turret.Index
	shotTos[#shotTos + 1] = target
end

-- Whether `turret`'s gunner may stay on it: standing, and still at its seat.
local function isSeated(siege: TSiege, turret: TTurret, gunner: Player): boolean
	if not gunner.Parent then return false end
	local characterEntity = getCharacterEntityFromPlayer(gunner)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return false end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return false end
	if TimeCore.GameClock - turret.MountedAt < Tune.MOUNT_GRACE then return true end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if not root then return false end
	-- Its gunner swings round the pivot with the gun: held to its distance from it, not to one spot.
	local pivot = SiegeCore.Pivot(siege.At, turret.Angle)
	local flat = Vector3.new(root.Position.X - pivot.X, 0, root.Position.Z - pivot.Z)
	return math.abs(flat.Magnitude - Layout.SEAT_BACK) <= Layout.LEAVE_STUDS
end

-- One frame of a turret: its gunner kept on it, and its shots (a manned one's while the trigger is held, one no player
-- holds at its own rush and quarter; a player's side left empty is silent).
local function stepTurret(siege: TSiege, turret: TTurret, now: number)
	local gunner = turret.Gunner
	if gunner and not isSeated(siege, turret, gunner) then
		dismount(siege, turret)
		gunner = nil
	end

	local interval = if gunner then siege.Gun.FireInterval else Tune.AUTO_INTERVAL
	local aim: Vector3? = nil
	-- A gunner fires under its dome too, each shot stopping on its wall (the user, 2026-12-12: "let the player shoot
	-- even before the dome has fallen"); an empty turret waits for it to fall.
	if gunner then
		if turret.IsFiring and now - turret.AimAt <= Tune.AIM_STALE then aim = turret.Aim end
	elseif now >= siege.StartsAt and not turret.IsHeld then
		aim = autoAim(siege, turret, now)
	end
	if not aim then
		turret.NextShotAt = math.max(turret.NextShotAt, now)
		return
	end

	local shots = 0
	while now >= turret.NextShotAt and shots < Tune.MOST_SHOTS do
		shots += 1
		fire(siege, turret, aim)
		turret.NextShotAt += interval
		if active ~= siege then return end
	end
	turret.NextShotAt = math.max(turret.NextShotAt, now - interval)
end

-- Which sides players hold this frame: each manned turret, and the one dealt to each player still here who mans none.
local function markHeld(siege: TSiege)
	for _, turret in siege.Turrets do
		turret.IsHeld = turret.Gunner ~= nil
	end
	for _, turret in siege.Turrets do
		local player = turret.SideOf
		if turret.IsHeld or not player or not player.Parent or turretOf(siege, player) then continue end
		turret.IsHeld = true
	end
end

-- This frame's shots and souls, sent at once.
local function flush()
	if #shotTurrets > 0 then ServerNetworkEvents.SiegeShots.FireAll(shotTurrets, shotTos) end
	if #soulTurrets > 0 then ServerNetworkEvents.SiegeSouls.FireAll(soulTurrets, soulFroms) end
	table.clear(shotTurrets)
	table.clear(shotTos)
	table.clear(soulTurrets)
	table.clear(soulFroms)
end

-- Its rush whose turn to crumble has come: blown apart by nobody, so they pay nothing either way.
local function stepCrumbling(now: number)
	table.clear(reusableBodies)
	local count = 0
	for entity, at in crumbling do
		if now < at then continue end
		crumbling[entity] = nil
		if not EnemyWorld:contains(entity) then continue end
		count += 1
		reusableBodies[count] = entity
	end

	for _, entity in reusableBodies do
		local maxHealth = EnemyWorld:get(entity, Components.MaxHealth) or 1
		EnemiesService.Kill(nil, entity, maxHealth * EnemiesService.OVERKILL_DAMAGE_RATIO)
	end
	table.clear(reusableBodies)
end

-- Once a frame from EventsService's step, with the match's game clock and the real `dt`.
function Siege.Step(now: number, dt: number)
	-- The map scanned for open spots early in the match, long before it is first let go.
	local nav = ArenaCore.Nav
	if nav and (not scan or scan.Nav ~= nav) then scanMap(nav) end
	stepCrumbling(now)
	stepFlung(now, false)
	stepChests(now)
	local siege = active
	if not siege then return end
	if not siege.IsStanding then
		if now >= siege.LandsAt then land(siege, now) end
		flush()
		return
	end

	if siege.IsDomed and now >= siege.StartsAt then
		dropDome(siege)
		wallTurrets(siege, true)
	end
	markHeld(siege)
	for _, turret in siege.Turrets do
		stepTurret(siege, turret, now)
		if active ~= siege then
			flush()
			return
		end
		stepRush(siege, turret, now)
	end
	flush()
	if now >= siege.EndsAt then
		finish(siege, EOutcome.Done)
		return
	end

	siege.AimAccumulator += dt
	if siege.AimAccumulator >= Tune.AIM_SECONDS then
		siege.AimAccumulator = 0
		table.clear(reusableIndices)
		table.clear(reusableAims)
		local count = 0
		for _, turret in siege.Turrets do
			if not turret.Gunner then continue end
			count += 1
			reusableIndices[count] = turret.Index
			reusableAims[count] = SiegeCore.Clamp(siege.At, turret.Angle, turret.Aim)
		end
		if count > 0 then ServerNetworkEvents.SiegeAims.FireAll(reusableIndices, reusableAims) end
		table.clear(reusableIndices)
		table.clear(reusableAims)
	end

	siege.SendAccumulator += dt
	if siege.IsDirty and siege.SendAccumulator >= Tune.SEND_SECONDS then
		siege.SendAccumulator = 0
		siege.IsDirty = false
		for _, player in Players:GetPlayers() do
			sendProgress(siege, player)
		end
	end
end

-- A body going: one of the rush is one fewer in its slice.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>)
	crumbling[enemyEntity] = nil
	local siege = active
	if not siege then return end
	local index = siege.Rush[enemyEntity]
	if not index then return end
	siege.Rush[enemyEntity] = nil
	local owner = siege.Turrets[index]
	if owner then owner.Rush = math.max(owner.Rush - 1, 0) end
end)

-- Every kill while it stands pays nothing as it falls (the user, 2026-12-12: no coins flying in, no ultimate's charge
-- from it): its soul flies into the crystal, counted to whoever made it (a turret's gunner; an empty turret's fills the
-- crystal but earns nobody a step), and the Gold a wave's body would have paid goes into the pot split by souls at its
-- end. Its rush crumbling at the end is nobody's kill (stepCrumbling) and pays nothing either way.
EnemiesService.AddKillTaker(
	function(enemyEntity: jecs.Entity<any>, enemyData: TData.TEnemy?, position: vector?, killerPlayer: Player?): boolean
		local siege = active
		if not siege or not siege.IsStanding then return false end
		if enemyData and (enemyData.IsBoss or enemyData.Treasure) then return false end
		local turret = firing
		local player = if turret then turret.Gunner else killerPlayer
		if enemyData and not EnemyWorld:has(enemyEntity, Tags.Cursed) then
			siege.Pot += RoundCore.GetKillGold(enemyData, RoundService.Round)
		end
		siege.TotalSouls += 1
		siege.IsDirty = true
		if player then siege.Souls[player] = (siege.Souls[player] or 0) + 1 end
		if position then
			-- Drawn from its turret (one past the last when a player's own gun made it: nobody's turret).
			local index = if turret then turret.Index elseif player then prizeTurret(siege, player) else 0
			soulTurrets[#soulTurrets + 1] = if index > 0 then index else 255
			soulFroms[#soulFroms + 1] = Vector3.new(position.x, position.y, position.z)
		end
		return true
	end
)

-- A gunner takes no blow while on a turret (a blast at the crystal's foot included).
CharacterService.AddGuard(function(_, player: Player, amount: number): number
	local siege = active
	if siege and turretOf(siege, player) then return 0 end
	return amount
end)

-- A turret mounted (1 up) or left (0). Guards: it stands, the turret is free, the player stands at its seat.
ClientNetworkSiege.SiegeMount.On(function(player: Player, index: number)
	local siege = active
	if not siege or not siege.IsStanding then return end
	local current = turretOf(siege, player)
	if index == 0 then
		if current then dismount(siege, current) end
		return
	end
	local turret = siege.Turrets[index]
	if not turret or turret.Gunner or current == turret then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	if not root then return end
	local seat = SiegeCore.Seat(siege.At, turret.Angle).Position
	local flat = Vector3.new(root.Position.X - seat.X, 0, root.Position.Z - seat.Z)
	if flat.Magnitude > Layout.MOUNT_REACH or math.abs(root.Position.Y - seat.Y) > 6 then return end

	if current then
		current.Gunner = nil
		current.LastGunner = player
	end
	turret.Gunner = player
	turret.LastGunner = player
	turret.MountedAt = TimeCore.GameClock
	turret.IsFiring = false
	turret.Aim = SiegeCore.Pivot(siege.At, turret.Angle) + SiegeCore.Out(turret.Angle) * 20
	turret.AimAt = TimeCore.GameClock
	sendGunners(siege)
end)

-- The gunner's crosshair and trigger: taken as said (the shot is the server's, at the turret's rate; it turns all the
-- way round), only from the turret's own gunner.
ClientNetworkSiege.SiegeAim.On(function(player: Player, aim: Vector3, isFiring: boolean)
	local siege = active
	if not siege or TimeCore.IsPaused then return end
	if not isRealPoint(aim) then return end
	local turret = turretOf(siege, player)
	if not turret then return end
	turret.Aim = aim
	turret.IsFiring = isFiring
	turret.AimAt = TimeCore.GameClock
end)

return Siege
