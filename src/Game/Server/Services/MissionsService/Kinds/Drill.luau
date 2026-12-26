-- Guard the Drill (PlanMissions.md section 2): a giant drill comes down at three sites, one a stage, each on a later wave.
-- It fills while anybody standing is inside its ring (megaDrillTune.RING), FILL_SECONDS for all of it, and full it
-- bursts and goes on to the next site. Every monster killed in there is FUEL on top, whoever killed it: a squad that
-- fights is done sooner, and nobody has to know it (the user's, 2026-12-26: a child sees they must be inside, not that
-- they must kill). Its noise draws the crowd, which bites it as a wall (a ward, DefenseService). Bitten down it BREAKS
-- DOWN: nothing fills it and nobody bites it, until the players standing in its ring have repaired it, with no prompt
-- and nothing to hold. Standing there mends it while it runs too, slower. So the whole mission is one thing to know:
-- stay in the ring. On a map with a rock roof it drills in through it and, full, away down through the floor to the
-- next site (Client/Utils/drillBore): only where it fits (roofSites), its hole walled off until it fills.
--
-- It is never lost and has no timer. A wave's last monster kept alive makes it no safer: running with a player inside
-- and hardly a monster about, it digs some up round it (raise). A rest's quiet does not fill it. The
-- run's events, upgrade pod and bosses come on top of it (but the Gem Drill, which would be taken for it: Without); it
-- holds its floor (mapRoom), and nothing bites it while a boss is coming or up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DefenseService = require(script.Parent.Parent.Parent.DefenseService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local FeatsService = require(script.Parent.Parent.Parent.FeatsService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local Raises = require(script.Parent.Parent.Raises)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local Foot = require(script.Parent.Parent.Parent.Parent.Utils.navFoot)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local roofSites = require(script.Parent.Parent.Parent.Parent.Utils.roofSites)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMissions = NetworkMeta.Server.Missions

-- A site pays what one of the run's events does: the Gold Zombie's jackpot for the same wave and party
-- (RoundCore.GetTreasurePot, Balance.md section 9), everybody alike.
local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local PRIZE = if GOLD_ZOMBIE then GOLD_ZOMBIE.Treasure else nil
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
local SCALE = megaDrillTune.SCALE
local RING = megaDrillTune.RING
local EOutcome = megaDrillTune.EOutcome

local Tune = table.freeze({
	-- The mission's sites (Data/Missions/Drill's Count and StageRounds).
	TOTAL = 3,
	-- It lands on a random nav node over the map some player can walk to, CLEAR_STUDS from every one and APART from the
	-- site before it, SPAWN_TRIES drawn; refused this many times over (a crowded map), anywhere it has the room.
	SPAWN_TRIES = 120,
	CLEAR_STUDS = 26,
	APART_STUDS = 70,
	REFUSED_BEFORE_ANYWHERE = 6,
	-- Its plinth: HALF studs each way of flat open floor, walled for the crowd, which bites it from the ring of cells just
	-- off its skid (11.6 out); its outline (its braced feet) reaches OUTLINE each way, HEIGHT tall, ROOM_LIFT over the floor.
	HALF = 11,
	OUTLINE = 5.1 * SCALE,
	HEIGHT = 14 * SCALE,
	ROOM_LIFT = 1,
	-- Under a rock roof it lands where it can come through it (roofSites): so many of the map's nodes looked at a frame until
	-- every one has been, long before its first wave. Refused this many times over, it takes the farthest spot there is
	-- from its earlier ones instead of waiting for one APART.
	SCAN_NODES = 160,
	REFUSED_BEFORE_NEARER = 2,
	-- The hole it leaves in the floor is walled off for the crowd this far out, as its clients' walls are, until it has
	-- filled.
	HOLE_RADIUS = 13,
	-- It crushes the monsters under its skid (CRUSH_STUDS, nobody's kills) and throws the ones within THROW_STUDS out and
	-- up; its restart after a repair throws them too.
	CRUSH_STUDS = 3.4 * SCALE,
	THROW_STUDS = 34,
	THROW_PUSH = 16,
	THROW_UP = 32,
	-- Standing in its ring fills it in FILL_SECONDS, one player as fast as four. Kills alone take this many of its
	-- wave's bodies (the party's count), in whole cells: with both, a squad that fights is done in about the time 1.3
	-- waves of kills alone took.
	FILL_SECONDS = 60,
	FUEL_WAVES = 2.6,
	-- What it digs up (RAISES): every RAISE_SECONDS while fewer than QUIET monsters stand within QUIET_STUDS of it,
	-- RAISE_COUNT of them, up to MOST_ALIVE standing (each _PER_PLAYER more for each player past the first).
	RAISE_SECONDS = 5,
	QUIET = 4,
	QUIET_PER_PLAYER = 2,
	QUIET_STUDS = RING + 15,
	RAISE_COUNT = 2,
	RAISE_PER_PLAYER = 1,
	MOST_ALIVE = 5,
	MOST_PER_PLAYER = 2,
	-- Its health: HEALTH times the wave's damage scale (a Basic bites 8 times it: 200 bites) and this share more for each
	-- player past the first. A bite is lessened by how far the crowd is past its wave's own count, so a swarm brought on
	-- by skipping meets as much of it.
	HEALTH = 1600,
	HEALTH_PER_PLAYER = 0.5,
	-- Standing in its ring: broken down, one player brings it from nothing to whole in REPAIR_SECONDS, each more adding
	-- REPAIR_PER_PLAYER of that pace; while it runs it mends at MEND_RATE of its health a second, the same way.
	REPAIR_SECONDS = 8,
	REPAIR_PER_PLAYER = 0.6,
	MEND_RATE = 0.02,
	-- Its noise: a monster weighs its path to it by PULL against its path to a player (DefenseService.SetPull). Broken down
	-- or under a boss nothing goes for it while a player stands.
	PULL = 0.55,
	PULL_NONE = 1e5,
	-- Full, its burst runs out this far at this speed, taking every body it reaches; the last site's takes the map.
	BURST_SPEED = 70,
	BURST_REACH = 60,
	LAST_REACH = 400,
	-- Its fuel and health are sent at most this often while they change.
	SEND_SECONDS = 0.1,
})

-- What it digs up when it is quiet (Raises), inside its ring: the wave's own, no tougher.
local RAISES: Raises.TSpec = table.freeze({ Least = 24, Most = 38, Health = 1, Damage = 1 })

-- Its outline, its front +Z: a square OUTLINE each way, wound the way +X turns toward +Z.
local SHAPE: { Vector3 } = table.freeze({
	Vector3.new(-Tune.OUTLINE, 0, -Tune.OUTLINE),
	Vector3.new(Tune.OUTLINE, 0, -Tune.OUTLINE),
	Vector3.new(Tune.OUTLINE, 0, Tune.OUTLINE),
	Vector3.new(-Tune.OUTLINE, 0, Tune.OUTLINE),
})
local ROOM = Vector3.new(Tune.OUTLINE * 2, Tune.HEIGHT, Tune.OUTLINE * 2)
-- What it asks of a rock roof and the floor under it: its hull is wide, its four feet low and out at its corners, its mast
-- narrow enough to stand up into its own hole.
local SITE: roofSites.TSpec = table.freeze({
	Body = 3.4 * SCALE,
	BodyTall = 7.6 * SCALE,
	FootOut = 4.066 * SCALE,
	Foot = 1.05 * SCALE,
	FootTall = 3 * SCALE,
	Flat = Tune.HALF,
	Roof = megaDrillTune.ROOF_LEAST,
	Mouth = 12.6,
	Corner = 19.9,
	Shaft = megaDrillTune.SHAFT,
	KeepsOff = false,
})

type TDrill = {
	Site: number,
	At: vector,
	LandsAt: number,
	-- The spot held for it while it falls (DefenseService.HoldWard), then its ward's id (the same).
	WardId: number,
	IsStanding: boolean,
	DigsAt: number,
	Fuel: number,
	FuelNeeded: number,
	Health: number,
	MaxHealth: number,
	IsDown: boolean,
	Repairers: number,
	-- The game clock it may dig monsters up at next, and those it has that still stand.
	RaiseAt: number,
	Brood: { [jecs.Entity<any>]: boolean },
	-- What its ward draws the crowd by now.
	Pull: number,
	-- Full: the game clock it bursts at, and who brought the last of its fuel, else who stood in its ring first (its
	-- burst's kills are theirs).
	EruptsAt: number?,
	LastBy: jecs.Entity<any>?,
	IsDirty: boolean,
	SendAccumulator: number,
}

-- A body a burst will reach: the game clock it goes at, and whose kill it is.
type TDoomed = { At: number, By: jecs.Entity<any>? }

local Drill = {}

-- The mission's data Name, and the run's event kept out while the run has it (Types.TMissionKind).
Drill.Name = "Drill"
Drill.Without = "Drill"
Drill.IsWon = nil :: (() -> boolean)?
Drill.ComesBack = nil :: number?

local HOLD_KEY = "MegaDrill"
-- The upgrade pod's places under a roof (arenaMap) are not kept from it: the pod comes to another while it stands on one.
local UPGRADE_PLACES = "PlaceUpgrade"
local HOLE_KEY = "MegaDrillHole"

local active: TDrill? = nil
local sitesDone = 0
-- Whether it has broken down at any of the run's sites: a mission without is a feat.
local hasBrokenDown = false
local settlesAt = 0
local lastSite: vector? = nil
local refused = 0
local sites = roofSites.NewScan(SITE)
-- Where it has come through the roof this run: each hole stays, and it never comes down at one again.
local bored: { vector } = {}
-- The hole it went down last: the nodes walled over it, until when.
local hole: { Nodes: { number }, FillsAt: number }? = nil
local doomed: { [jecs.Entity<any>]: TDoomed } = {}
local random = Random.new()
-- This frame's kills in its ring: those a player made first, then nobody's (Missions.DrillFuel).
local fuelFroms: { vector } = {}
local fuelBy: { Player } = {}
local fuelNobody: { vector } = {}
local reusableBodies: { jecs.Entity<any> } = {}
local reusableOne: { jecs.Entity<any> } = table.create(1)
local reusableKilled: { [any]: { jecs.Entity<any> } } = {}
-- doomed's key for a kill that is nobody's.
local NOBODY = {}

function Drill.Done(): number
	return sitesDone
end

local function fuelShare(drill: TDrill): number
	return if drill.FuelNeeded > 0 then math.clamp(drill.Fuel / drill.FuelNeeded, 0, 1) else 0
end

local function healthShare(drill: TDrill): number
	return if drill.MaxHealth > 0 then math.clamp(drill.Health / drill.MaxHealth, 0, 1) else 1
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

-- How far `at` is from the nearest place it has come through the roof this run, and whether its hole there would reach
-- into that one's.
local function fromBored(at: vector): (number, boolean)
	local nearest, isOver = math.huge, false
	for _, one in bored do
		nearest = math.min(nearest, vector.magnitude(at - one))
		local across = math.max(math.abs(at.x - one.x), math.abs(at.z - one.z))
		if across < megaDrillTune.SHAFT * 2 then isOver = true end
	end
	return nearest, isOver
end

-- Where it comes in through a rock roof, as pickLanding: any of the map's sites APART from its earlier ones, or once it
-- has been refused (`isNearer`) the farthest from them, one whose hole leaves theirs whole before any other.
local function pickSite(isNearer: boolean, isAnywhere: boolean): (Vector3?, number?)
	local nav = ArenaCore.Nav
	if not nav or not sites.IsDone then return nil, nil end
	local spots: { { At: vector, Worth: number } } = {}
	for _, at in sites.Spots do
		local far, isOver = fromBored(at)
		local isApart = far >= Tune.APART_STUDS
		if far < 1 or not isApart and not isNearer or not isAnywhere and not isClear(at.x, at.z) then continue end
		local worth = if isApart then 1000 + random:NextNumber() elseif isOver then far - 1000 else far
		table.insert(spots, { At = at, Worth = worth })
	end
	table.sort(spots, function(a, b)
		return a.Worth > b.Worth
	end)

	for _, one in spots do
		local at = one.At
		local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, 1)
		if
			node == ArenaCore.NO_NODE
			or not isNodeReached(node)
			or not mapRoom.IsFree(at, Tune.OUTLINE, nil, UPGRADE_PLACES)
		then
			continue
		end
		local spot = Vector3.new(at.x, at.y, at.z)
		local holdId = DefenseService.HoldWard(spot, Tune.HALF, SHAPE, 0)
		if holdId then return spot, holdId end
	end
	return nil, nil
end

-- Where it lands, held for it, and the hold's id; nil, nil when no spot is found. `isAnywhere`: however near the players
-- or the last site.
local function pickLanding(isAnywhere: boolean): (Vector3?, number?)
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return nil, nil end
	-- Under a roof with no site for it at all it comes down on whatever floor has the room, through plain rock.
	if roofSites.HasRoof() and (not sites.IsDone or #sites.Spots > 0) then
		return pickSite(refused >= Tune.REFUSED_BEFORE_NEARER, isAnywhere)
	end
	for _ = 1, Tune.SPAWN_TRIES do
		local node = random:NextInteger(0, nav.NodeCount - 1)
		if not isNodeReached(node) then continue end
		local x, z = ArenaCore.NodeXZ(nav, node)
		local aim = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
		local last = lastSite
		if not isAnywhere then
			if not isClear(x, z) then continue end
			if last and vector.magnitude(aim - last) < Tune.APART_STUDS then continue end
		end
		-- The box first: cheaper than the ward's search, and most floors fail it.
		if not mapRoom.IsClear(aim, ROOM, Tune.ROOM_LIFT) then continue end
		local spot = DefenseService.WardSpot(Vector3.new(aim.x, aim.y, aim.z), Tune.HALF, SHAPE, 0)
		if not spot then continue end
		if not mapRoom.IsClear(vector.create(spot.X, spot.Y, spot.Z), ROOM, Tune.ROOM_LIFT) then continue end
		local holdId = DefenseService.HoldWard(spot, Tune.HALF, SHAPE, 0)
		if holdId then return spot, holdId end
	end

	return nil, nil
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- The monsters within THROW_STUDS thrown out and up, each away from it.
local function throwCrowd(at: vector)
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.x, at.z, Tune.THROW_STUDS, collectBody)
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, Tune.THROW_UP)
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - at
		reusableOne[1] = enemyEntity
		EnemyMovementService.Push(reusableOne, Vector3.new(away.x, 0, away.z), Tune.THROW_PUSH, true)
	end
	table.clear(reusableOne)
	table.clear(reusableBodies)
end

-- Whether a burst or a crush may take `data`'s body: never a boss, nor what an event stood.
local function isTaken(data: TData.TEnemy?): boolean
	return data ~= nil and not data.IsBoss and not data.IsProp and data.Treasure == nil
end

-- The bodies under its skid as it comes down: crushed, nobody's kills.
local function crush(at: vector)
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.x, at.z, Tune.CRUSH_STUDS, collectBody)
	local crushed: { jecs.Entity<any> } = {}
	local toughest = 1
	for _, enemyEntity in reusableBodies do
		if not isTaken(EnemyWorld:get(enemyEntity, Components.Data)) then continue end
		table.insert(crushed, enemyEntity)
		toughest = math.max(toughest, EnemyWorld:get(enemyEntity, Components.MaxHealth) or 1)
	end
	table.clear(reusableBodies)
	if #crushed > 0 then EnemiesService.KillMultiple(nil, crushed, toughest * EnemiesService.OVERKILL_DAMAGE_RATIO) end
end

local function send(drill: TDrill)
	drill.SendAccumulator = 0
	drill.IsDirty = false
	ServerNetworkMissions.DrillState.FireAll(fuelShare(drill), healthShare(drill), drill.IsDown, drill.Repairers)
end

-- How many of its wave's crowds are out: 1 with the wave's own count or fewer.
local function crowding(): number
	local count = RoundCore.GetCount(math.max(RoundService.Round, 1), math.max(#Players:GetPlayers(), 1))
	return math.max(EnemiesService.GetCount() / math.max(count, 1), 1)
end

-- A boss up or a rest owed or open: it draws no crowd and takes no bites (a rest comes whether the mission is done or
-- not).
local function isEasedOff(): boolean
	return RoundService.IsBossTime() or RoundService.IsRestTime()
end

-- A bite or a blast on it. Its ward never breaks: what is down is this, and the mission is never lost.
local function bitten(drill: TDrill, damage: number)
	if drill.IsDown or drill.EruptsAt or isEasedOff() then return end
	drill.Health = math.max(drill.Health - damage / crowding(), 0)
	drill.IsDirty = true
	if drill.Health > 0 then return end
	drill.IsDown = true
	hasBrokenDown = true
	send(drill)
end

local function takeDown(drill: TDrill)
	if drill.IsStanding then
		DefenseService.RemoveWard(drill.WardId)
	else
		DefenseService.FreeHold(drill.WardId)
	end
	mapRoom.Free(HOLD_KEY)
end

-- Down: its ward stands where it fell, its fuel and health set for the wave and party, the crowd under it crushed and the
-- rest thrown.
local function land(drill: TDrill, now: number)
	local round = math.max(RoundService.Round, 1)
	local players = math.max(#Players:GetPlayers(), 1)
	local _, damageScale = RoundCore.GetScales(round)
	drill.MaxHealth = Tune.HEALTH * damageScale * (1 + Tune.HEALTH_PER_PLAYER * (players - 1))
	drill.Health = drill.MaxHealth
	local cells = megaDrillTune.CELLS
	drill.FuelNeeded = math.ceil(RoundCore.GetCount(round, players) * Tune.FUEL_WAVES / cells) * cells

	-- Before its wall stands: the nodes it walls must be empty, or a body in them walks out through it.
	crush(drill.At)
	local placed = DefenseService.PlaceWard(drill.WardId, Tune.HEIGHT, 1, function(_, damage: number): number
		if active == drill then bitten(drill, damage) end
		return 0
	end, function() end)
	-- Its spot was taken from under it (the run cleared every ward): it comes again (MissionsService).
	if not placed then
		active = nil
		mapRoom.Free(HOLD_KEY)
		return
	end

	drill.IsStanding = true
	drill.Pull = Tune.PULL
	DefenseService.SetPull(drill.WardId, Tune.PULL)
	drill.DigsAt = now + megaDrillTune.BOOT_SECONDS
	drill.RaiseAt = drill.DigsAt + Tune.RAISE_SECONDS
	local at: any = drill.At
	ServerNetworkMissions.DrillLanded.FireAll(drill.Site, at, 0, 1, false, megaDrillTune.BOOT_SECONDS, false)
	throwCrowd(drill.At)
end

local function closeHole()
	local open = hole
	if not open then return end
	hole = nil
	Foot.Free(open.Nodes)
	mapRoom.Free(HOLE_KEY)
end

-- The hole it goes down through the floor is nobody's floor until it has filled.
local function openHole(at: vector, now: number)
	closeHole()
	hole = {
		Nodes = Foot.Wall(at, Tune.HOLE_RADIUS),
		FillsAt = now + megaDrillTune.BORE_SETTLE_SECONDS + megaDrillTune.BORE_OPEN_SECONDS,
	}
	mapRoom.Hold(HOLE_KEY, at, Tune.HOLE_RADIUS)
end

-- A site is done, full (`outcome`) or sent off by the console, which pays nobody: told, paid, and its burst takes the crowd.
local function finish(drill: TDrill, now: number, outcome: number)
	active = nil
	takeDown(drill)
	local isBored = drill.IsStanding and roofSites.HasRoof()
	if isBored then openHole(drill.At, now) end
	lastSite = drill.At
	sitesDone += 1
	local isLast = outcome == EOutcome.Last
	local reach = if outcome == EOutcome.Recalled then 0 elseif isLast then Tune.LAST_REACH else Tune.BURST_REACH
	if isLast and not hasBrokenDown then
		for _, player in Players:GetPlayers() do
			if not RoundService.IsLateJoiner(player) then FeatsService.Count(player, EFeats.CleanDrills, 1) end
		end
	end
	local longest = 0
	if reach > 0 then
		for entity, data in EnemyWorld:query(Components.Data) do
			if not isTaken(data) then continue end
			local position = EnemyWorld:get(entity, Components.Position)
			local distance = if position then vector.magnitude(position - drill.At) else math.huge
			if distance > reach then continue end
			longest = math.max(longest, distance / Tune.BURST_SPEED)
			doomed[entity] = { At = now + distance / Tune.BURST_SPEED, By = drill.LastBy }
		end
	end
	local settles = if isBored then megaDrillTune.BORE_SETTLE_SECONDS else megaDrillTune.SETTLE_SECONDS
	settlesAt = now + math.max(longest, settles)

	local takers: { Player }, golds: { number } = {}, {}
	if reach > 0 and PRIZE then
		local players = Players:GetPlayers()
		local pot = RoundCore.GetTreasurePot(PRIZE, math.max(RoundService.Round, 1), #players)
		local each = math.floor(pot / math.max(#players, 1))
		for _, player in players do
			if each <= 0 then break end
			EconomyService.AddGold(player, each, EEconomySources.Event)
			table.insert(takers, player)
			table.insert(golds, math.min(each, 65535))
		end
	end
	ServerNetworkMissions.DrillDone.FireAll(outcome, takers, golds, Tune.BURST_SPEED, reach)
end

-- The players standing in its ring; the first of them has its burst while no kill has fed it.
local function countRepairers(drill: TDrill): number
	local count = 0
	for characterEntity, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - drill.At.x, feet.Z - drill.At.z
		if dx * dx + dz * dz <= RING * RING then
			count += 1
			if not drill.LastBy then drill.LastBy = characterEntity end
		end
	end
	return count
end

-- What the players in its ring give it back: slowly while it runs, and up from nothing when it is down, whole again it
-- starts with a blast that throws the crowd off it.
local function repair(drill: TDrill, dt: number)
	local repairers = countRepairers(drill)
	if repairers ~= drill.Repairers then
		drill.Repairers = repairers
		drill.IsDirty = true
	end
	if repairers == 0 or drill.Health >= drill.MaxHealth then return end
	local pace = 1 + Tune.REPAIR_PER_PLAYER * (repairers - 1)
	local rate = if drill.IsDown then 1 / Tune.REPAIR_SECONDS else Tune.MEND_RATE
	drill.Health = math.min(drill.Health + drill.MaxHealth * rate * pace * dt, drill.MaxHealth)
	drill.IsDirty = true
	if not drill.IsDown or drill.Health < drill.MaxHealth then return end
	drill.IsDown = false
	send(drill)
	throwCrowd(drill.At)
end

-- Filled by whoever stands in its ring as it digs: one is enough, and more are no faster. A rest's quiet fills nothing.
local function fill(drill: TDrill, now: number, dt: number)
	if drill.IsDown or drill.Repairers == 0 or now < drill.DigsAt then return end
	if RoundService.State == RoundService.ERoundState.Resting then return end
	drill.Fuel = math.min(drill.Fuel + drill.FuelNeeded / Tune.FILL_SECONDS * dt, drill.FuelNeeded)
	drill.IsDirty = true
end

-- Too quiet round it with a player inside: it digs a few up.
local function raise(drill: TDrill, now: number)
	if now < drill.RaiseAt or drill.IsDown or drill.Repairers == 0 or isEasedOff() then return end
	drill.RaiseAt = now + Tune.RAISE_SECONDS
	local extra = math.max(#Players:GetPlayers() - 1, 0)
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(drill.At.x, drill.At.z, Tune.QUIET_STUDS, collectBody)
	local near = #reusableBodies
	table.clear(reusableBodies)
	if near >= Tune.QUIET + Tune.QUIET_PER_PLAYER * extra then return end

	local alive = 0
	for _ in drill.Brood do
		alive += 1
	end
	local wanted = math.min(
		Tune.RAISE_COUNT + Tune.RAISE_PER_PLAYER * extra,
		Tune.MOST_ALIVE + Tune.MOST_PER_PLAYER * extra - alive
	)
	Raises.Round(drill.At, wanted, RAISES, drill.Brood)
end

-- This frame's kills in its ring, sent at once.
local function flushFuel(drill: TDrill)
	local count = #fuelFroms + #fuelNobody
	if count == 0 then return end
	for _, from in fuelNobody do
		table.insert(fuelFroms, from)
	end
	ServerNetworkMissions.DrillFuel.FireAll(fuelFroms :: any, fuelBy, math.min(drill.FuelNeeded, 65535))
	table.clear(fuelFroms)
	table.clear(fuelNobody)
	table.clear(fuelBy)
	drill.Fuel = math.min(drill.Fuel + count, drill.FuelNeeded)
	drill.IsDirty = true
end

-- The bodies a burst has reached, blown apart together: one volley for each player whose burst it is.
local function stepDoomed(now: number)
	if next(doomed) == nil then return end
	table.clear(reusableKilled)
	for entity, fate in doomed do
		if now < fate.At then continue end
		doomed[entity] = nil
		if not EnemyWorld:contains(entity) then continue end
		local by: any = fate.By
		if not by or not World:contains(by) then by = NOBODY end
		local list = reusableKilled[by]
		if not list then
			list = {}
			reusableKilled[by] = list
		end
		table.insert(list, entity)
	end

	for by, list in reusableKilled do
		local toughest = 1
		for _, entity in list do
			toughest = math.max(toughest, EnemyWorld:get(entity, Components.MaxHealth) or 1)
		end
		local damage = toughest * EnemiesService.OVERKILL_DAMAGE_RATIO
		EnemiesService.KillMultiple(if by == NOBODY then nil else by, list, damage)
	end
	table.clear(reusableKilled)
end

-- ============================== A stage (MissionsService/Types)

-- Lets the drill fall at site `index`. Returns whether it did: not with one standing, or with no room found.
function Drill.Start(index: number): (boolean, string?)
	if active then return false, "a drill is standing." end
	local spot, holdId = pickLanding(refused >= Tune.REFUSED_BEFORE_ANYWHERE)
	if not spot or not holdId then
		refused += 1
		return false, "no room was found for the drill."
	end

	refused = 0
	-- One cleared under its players (the console's `wave`) comes again from nothing.
	sitesDone = index - 1
	local now = TimeCore.GameClock
	local at = vector.create(spot.X, spot.Y, spot.Z)
	local isBored = roofSites.HasRoof()
	local seconds = if isBored then megaDrillTune.BORE_FALL_SECONDS else megaDrillTune.FALL_SECONDS
	if isBored then table.insert(bored, at) end
	active = {
		Site = index,
		At = at,
		LandsAt = now + seconds,
		WardId = holdId,
		IsStanding = false,
		DigsAt = math.huge,
		Fuel = 0,
		FuelNeeded = 0,
		Health = 0,
		MaxHealth = 0,
		IsDown = false,
		Repairers = 0,
		RaiseAt = math.huge,
		Brood = {},
		Pull = Tune.PULL,
		EruptsAt = nil,
		LastBy = nil,
		IsDirty = false,
		SendAccumulator = 0,
	}
	mapRoom.Hold(HOLD_KEY, at, Tune.OUTLINE)
	ServerNetworkMissions.DrillFalling.FireAll(index, at :: any, seconds)
	return true
end

function Drill.IsOn(): boolean
	return active ~= nil
end

function Drill.Settles(): number
	return settlesAt
end

function Drill.SendState(player: Player)
	local drill = active
	if not drill then return end
	local now = TimeCore.GameClock
	local at: any = drill.At
	if not drill.IsStanding then
		ServerNetworkMissions.DrillFalling.Fire(player, drill.Site, at, math.max(drill.LandsAt - now, 0))
		return
	end
	ServerNetworkMissions.DrillLanded.Fire(
		player,
		drill.Site,
		at,
		fuelShare(drill),
		healthShare(drill),
		drill.IsDown,
		math.max(drill.DigsAt - now, 0),
		true
	)
end

function Drill.Step(now: number, dt: number)
	stepDoomed(now)
	if not sites.IsDone and roofSites.HasRoof() then roofSites.Scan(sites, Tune.SCAN_NODES) end
	if hole and now >= hole.FillsAt then closeHole() end
	local drill = active
	if not drill then return end
	if not drill.IsStanding then
		if now >= drill.LandsAt then land(drill, now) end
		return
	end
	-- Its ward went without it (the run cleared every one): it comes again.
	if not DefenseService.GetPosition(drill.WardId) then
		active = nil
		mapRoom.Free(HOLD_KEY)
		return
	end

	local eruptsAt = drill.EruptsAt
	if eruptsAt then
		if now >= eruptsAt then
			finish(drill, now, if sitesDone + 1 >= Tune.TOTAL then EOutcome.Last else EOutcome.Full)
		end
		return
	end

	repair(drill, dt)
	fill(drill, now, dt)
	flushFuel(drill)
	-- The last of it sets off its burst.
	if drill.Fuel >= drill.FuelNeeded then
		drill.EruptsAt = now + megaDrillTune.ERUPT_SECONDS
		send(drill)
	else
		raise(drill, now)
	end
	local pull = if drill.IsDown or drill.EruptsAt or isEasedOff() then Tune.PULL_NONE else Tune.PULL
	if pull ~= drill.Pull then
		drill.Pull = pull
		DefenseService.SetPull(drill.WardId, pull)
	end
	drill.SendAccumulator += dt
	if drill.IsDirty and drill.SendAccumulator >= Tune.SEND_SECONDS then send(drill) end
end

-- The console's end of it: the site counts as done, and pays nobody.
function Drill.Sink()
	local drill = active
	if drill then finish(drill, TimeCore.GameClock, EOutcome.Recalled) end
end

function Drill.Reset()
	local drill = active
	active = nil
	if drill then takeDown(drill) end
	closeHole()
	table.clear(bored)
	table.clear(doomed)
	table.clear(fuelFroms)
	table.clear(fuelNobody)
	table.clear(fuelBy)
	sitesDone = 0
	hasBrokenDown = false
	settlesAt = 0
	lastSite = nil
	refused = 0
end

-- The console's `mission down`: the drill breaks down now. Returns whether one was running.
function Drill.BreakDown(): boolean
	local drill = active
	if not drill or not drill.IsStanding or drill.IsDown or drill.EruptsAt then return false end
	drill.Health = 0
	drill.IsDown = true
	hasBrokenDown = true
	send(drill)
	return true
end

-- The console's `mission fuel`: one cell more. Returns whether it took it.
function Drill.AddCell(): boolean
	local drill = active
	if not drill or not drill.IsStanding or drill.IsDown or drill.EruptsAt then return false end
	for _ = 1, drill.FuelNeeded / megaDrillTune.CELLS do
		local angle = random:NextNumber(0, 2 * math.pi)
		local out = vector.create(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(0.5, 0.9) * RING
		table.insert(fuelNobody, drill.At + out)
	end
	return true
end

-- Every kill is heard, the cursed ones too (a raise's, a summons'), and none is taken: it pays as it would anywhere.
EnemiesService.AddKillTaker(function(enemyEntity, enemyData: TData.TEnemy?, position: vector?, killer: Player?): boolean
	local drill = active
	if not drill or not drill.IsStanding or drill.IsDown or drill.EruptsAt or not position then return false end
	if not isTaken(enemyData) or doomed[enemyEntity] then return false end
	local dx, dz = position.x - drill.At.x, position.z - drill.At.z
	if dx * dx + dz * dz > RING * RING then return false end
	if killer then
		table.insert(fuelFroms, position)
		table.insert(fuelBy, killer)
		drill.LastBy = getCharacterEntityFromPlayer(killer)
	else
		table.insert(fuelNobody, position)
	end
	return false
end)

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>)
	doomed[enemyEntity] = nil
	if active then active.Brood[enemyEntity] = nil end
end)

return Drill
