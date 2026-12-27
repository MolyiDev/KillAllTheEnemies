-- The Gem Drill (PlanEvents.md section 6): a drill warned on the floor in gold drops out of orbit anywhere on the map,
-- throws the monsters round it, braces and digs. Its noise draws the crowd (a ward, DefenseService: a wall monsters
-- bite, its pull weighing it over a player), and while it is bitten it jams and digs slower. Each vein it strikes on
-- the way down pays every player Gold and Gems, the last its jackpot; broken, it pays nothing more. With every monster
-- dead and only it holding the wave open it races to the bottom, every vein paid (Hurry). On a map with a rock roof it
-- drills in through it and away through the floor (Client/Utils/drillBore). One event at a time: EventsService (init)
-- schedules it and steps it, and it never runs with a boss (a boss due waits for it).
-- It adds no body: it is a ward, not an enemy, so nothing of it counts against the cap.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local DefenseService = require(script.Parent.Parent.Parent.DefenseService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Foot = require(script.Parent.Parent.Parent.Parent.Utils.navFoot)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local roofSites = require(script.Parent.Parent.Parent.Parent.Utils.roofSites)
local drillTune = require(ReplicatedStorage.Shared.Utils.drillTune)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)

local ServerNetworkEvents = Network.Server.Events

-- It pays, all told, the Gold Zombie's jackpot and GEMS_SHARE of a Gem Zombie's for the same wave and party
-- (RoundCore.GetTreasurePot), as the other events do (Balance.md section 9).
local GOLD_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()
-- Its sizes below are its file's, drawn this many times bigger (drillTune).
local SCALE = drillTune.SCALE

local Tune = table.freeze({
	-- The first wave it can come on.
	FIRST_ROUND = 5,
	-- It lands on a random nav node over the map (on floor some player can walk to), never nearer any player than
	-- CLEAR_STUDS: NODE_TRIES nodes drawn, SPAWN_TRIES of them asked for a ward's room. Off a nav grid (no arena),
	-- SPAWN_MIN to SPAWN_MAX studs from a random standing player.
	NODE_TRIES = 200,
	SPAWN_TRIES = 12,
	-- Under a rock roof about one floor in three has it even over its hole (roofSites): more asked.
	ROOF_TRIES = 60,
	SPAWN_MIN_STUDS = 18 * SCALE,
	SPAWN_MAX_STUDS = 30 * SCALE,
	CLEAR_STUDS = 9 * SCALE,
	-- Its plinth: HALF studs each way of flat open floor (whole nav cells), the wall monsters route round and bite, this
	-- tall; its outline (its braced legs' feet, Models.md 84) reaches OUTLINE each way, kept clear of every other ward.
	-- HALF is set to the nav's nodes, not scaled: its spot is a cell's corner (DefenseService.WardSpot), so 5 blocks
	-- the nodes 1, 3 and 5 studs out each way and its biters stand on the ring 7 out, just off its skid (4.5 drawn).
	-- Its scaled 4.1 sat 0.025 from blocking only to 3: the ring on the skid's edge.
	HALF = 5,
	OUTLINE = 5.1 * SCALE,
	HEIGHT = 9 * SCALE,
	-- Its outline, HEIGHT tall from ROOM_LIFT over its floor, must be clear of the map's parts (mapRoom): the grid
	-- alone misses a wall thinner than a cell.
	ROOM_LIFT = 1,
	-- The hole it leaves in the floor under a rock roof is walled off for the crowd this far out until it has filled.
	HOLE_RADIUS = 6,
	-- Its landing throws the monsters within THROW_STUDS out and up, away from it.
	THROW_STUDS = 14 * SCALE,
	THROW_PUSH = 12,
	THROW_UP = 24,
	-- Game seconds it braces and spins up before it bites into the floor.
	BOOT_SECONDS = 2.4,
	-- Game seconds the whole dig takes unbitten. Bitten within JAM_SECONDS, it digs at JAM_RATE of its pace.
	DIG_SECONDS = 42,
	JAM_RATE = 0.4,
	JAM_SECONDS = 0.9,
	-- The veins it strikes, evenly down its dig; the last (the bottom) is its jackpot, JACKPOT_SHARE of its pay, the rest
	-- shared evenly by the others. Its Gems are GEMS_SHARE of a Gem Zombie's.
	VEINS = 4,
	JACKPOT_SHARE = 0.4,
	GEMS_SHARE = 0.6,
	-- Its health: HEALTH times the wave's damage scale (a Basic bites 8 times it: about a hundred bites), and this
	-- share more for each player past the first.
	HEALTH = 800,
	HEALTH_PER_PLAYER = 0.5,
	-- Its noise: a monster weighs its path to it by PULL against its path to a player (DefenseService.SetPull), so one
	-- about five times as far from it as from a player still goes for it: it lands anywhere on the map, often far from
	-- the fight.
	PULL = 0.2,
	-- Its pace and health are sent at most this often while they change.
	SEND_SECONDS = 0.1,
})

local Drill = {}

-- Its place among the run's events (Types.TEventKind): never twice in a row by its group.
Drill.Name = "Drill"
Drill.Group = "Drill"
Drill.FirstRound = Tune.FIRST_ROUND
Drill.Events = table.freeze({ EEventsIds.GemDrill })

-- How it ended (Events.DrillEnded).
local EOutcome = table.freeze({
	Done = 0,
	Broken = 1,
	Recalled = 2,
	Gone = 3,
})

-- Game seconds its end's show plays once it is over, for Settles (lifted off, or its wreck's husk smoking and sunk).
-- Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Done] = 3.5,
	[EOutcome.Broken] = 3.5,
	[EOutcome.Recalled] = 2.5,
})

-- Its outline, its front +Z: a square OUTLINE each way, wound the way +X turns toward +Z.
local SHAPE: { Vector3 } = table.freeze({
	Vector3.new(-Tune.OUTLINE, 0, -Tune.OUTLINE),
	Vector3.new(Tune.OUTLINE, 0, -Tune.OUTLINE),
	Vector3.new(Tune.OUTLINE, 0, Tune.OUTLINE),
	Vector3.new(-Tune.OUTLINE, 0, Tune.OUTLINE),
})

-- Its room on the map: its outline across, as tall as it stands.
local ROOM = Vector3.new(Tune.OUTLINE * 2, Tune.HEIGHT, Tune.OUTLINE * 2)

-- What it asks of a rock roof and the floor under it.
local SITE: roofSites.TSpec = table.freeze({
	Body = 3.4 * SCALE,
	BodyTall = 7.6 * SCALE,
	FootOut = 4.066 * SCALE,
	Foot = 1.05 * SCALE,
	FootTall = 3 * SCALE,
	Flat = Tune.HALF,
	-- Its hull free of the rock, its string over the floor and a fall left.
	Roof = 16 * SCALE,
	Mouth = 5.6,
	Corner = 7.8,
	Shaft = drillTune.SHAFT,
	KeepsOff = true,
})

type TDrill = {
	At: vector,
	Yaw: number,
	LandsAt: number,
	-- The spot held for it while it falls (DefenseService.HoldWard), then its ward's id (the same).
	WardId: number,
	IsStanding: boolean,
	-- Game clock: when it starts digging, when it was last bitten, and its depth's last step.
	DigsAt: number,
	BittenAt: number,
	SteppedAt: number,
	-- How deep it is (0 to 1), the veins struck, its health and max.
	Depth: number,
	Veins: number,
	Health: number,
	MaxHealth: number,
	-- Nothing is left to fight: it digs to the bottom at its rush's pace (Hurry), and no bite counts any more.
	IsRushed: boolean,
	-- What its whole dig pays the party.
	GoldPot: number,
	GemPot: number,
	PartySize: number,
	-- Told of each player it paid as it ends, unless the run ended with it.
	Complete: (player: Player) -> (),
	-- What it paid each player.
	PaidGold: { [Player]: number },
	PaidGems: { [Player]: number },
	-- The pace last sent, and whether its health changed since it was last sent and the seconds since.
	SentRate: number,
	IsDirty: boolean,
	SendAccumulator: number,
}

local active: TDrill? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
-- The hole it went down last: the nodes walled over it, until when.
local hole: { Nodes: { number }, FillsAt: number }? = nil
local HOLE_KEY = "GemDrillHole"
local random = Random.new()
local reusableBodies: { any } = {}
local reusableOne: { any } = table.create(1)
local reusableTakers: { Player } = {}
local reusableGold: { number } = {}
local reusableGems: { number } = {}

function Drill.Running(): number?
	return if active then EEventsIds.GemDrill else nil
end

function Drill.Settles(): number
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

-- Whether some player's field reaches the floor at `at` (never a roof or a ledge nothing climbs to).
local function isReached(at: vector): boolean
	local nav = ArenaCore.Nav
	if not nav then return true end
	local node = ArenaCore.NodeAt(nav, at.x, at.y + 1, at.z, 0)
	if node == ArenaCore.NO_NODE then return false end
	return isNodeReached(node)
end

-- A floor to aim it at: a random node some player reaches over the whole map, or off a grid a ring round a random
-- standing player. nil when none is found.
local function randomAim(): vector?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then
		return RoundService.PickSpawnPosition(Tune.SPAWN_MIN_STUDS, Tune.SPAWN_MAX_STUDS)
	end
	for _ = 1, Tune.NODE_TRIES do
		local node = random:NextInteger(0, nav.NodeCount - 1)
		if not isNodeReached(node) then continue end
		local x, z = ArenaCore.NodeXZ(nav, node)
		if isClear(x, z) then return vector.create(x, ArenaCore.NodeHeight(nav, node), z) end
	end

	return nil
end

-- Whether a dome stands over `feet` or near enough to take in its outline: no monster would come into bite it.
-- EventsService starts none while the pod is out, so this only guards a dome of another kind.
local function isDomed(feet: vector): boolean
	return domes.Around(feet) ~= nil or domes.NearOutside(feet, Tune.OUTLINE, Tune.HEIGHT) ~= nil
end

-- Where it lands and the way it faces (toward the nearest standing player), held for it: nil, 0 when no spot is
-- found.
local function pickLanding(): (Vector3?, number, number?)
	local isRoofed = roofSites.HasRoof()
	for _ = 1, if isRoofed then Tune.ROOF_TRIES else Tune.SPAWN_TRIES do
		local aim = randomAim()
		if not aim then return nil, 0, nil end
		local yaw = random:NextNumber(-math.pi, math.pi)
		local nearestSq = math.huge
		for _, root in CharactersQuery do
			local feet = root.Position
			local dx, dz = feet.X - aim.x, feet.Z - aim.z
			local sq = dx * dx + dz * dz
			if sq < nearestSq and sq > 1e-4 then
				nearestSq = sq
				-- CFrame.Angles(0, yaw, 0) turns +Z toward (sin yaw, cos yaw).
				yaw = math.atan2(dx, dz)
			end
		end
		-- A quarter turn's step: its plinth stands on whole cells, so its outline is kept square to the grid.
		yaw = math.round(yaw / (math.pi / 2)) * (math.pi / 2)

		local spot = DefenseService.WardSpot(Vector3.new(aim.x, aim.y, aim.z), Tune.HALF, SHAPE, yaw)
		if not spot then continue end
		local feet = vector.create(spot.X, spot.Y, spot.Z)
		if not isClear(spot.X, spot.Z) or not isReached(feet) or isDomed(feet) then continue end
		if not mapRoom.IsClear(feet, ROOM, Tune.ROOM_LIFT, yaw) then continue end
		if isRoofed and not roofSites.IsFit(SITE, feet) then continue end
		local holdId = DefenseService.HoldWard(spot, Tune.HALF, SHAPE, yaw)
		if holdId then return spot, yaw, holdId end
	end

	return nil, 0, nil
end

-- Drops it now, to land somewhere on the map. Returns whether it did: not with one running, or with nobody standing
-- or no flat floor found. `complete` is told of each player it paid as it ends, unless the run ended with it: they
-- completed it.
function Drill.Start(complete: (player: Player) -> ()): boolean
	if active then return false end
	local spot, yaw, holdId = pickLanding()
	if not spot or not holdId then return false end

	local now = TimeCore.GameClock
	local at = vector.create(spot.X, spot.Y, spot.Z)
	local seconds = if roofSites.HasRoof() then drillTune.BORE_FALL_SECONDS else drillTune.FALL_SECONDS
	active = {
		At = at,
		Yaw = yaw,
		LandsAt = now + seconds,
		WardId = holdId,
		IsStanding = false,
		DigsAt = math.huge,
		BittenAt = -math.huge,
		SteppedAt = now,
		Depth = 0,
		Veins = 0,
		Health = 0,
		MaxHealth = 0,
		IsRushed = false,
		GoldPot = 0,
		GemPot = 0,
		PartySize = 1,
		Complete = complete,
		PaidGold = {},
		PaidGems = {},
		SentRate = 0,
		IsDirty = false,
		SendAccumulator = 0,
	}
	mapRoom.Hold(Drill.Name, at, Tune.OUTLINE)
	ServerNetworkEvents.DrillFalling.FireAll(at :: any, yaw, seconds)
	return true
end

-- Its pace now: nothing while it braces, slowed while bitten, its rush's once hurried.
local function rateOf(drill: TDrill, now: number): number
	if now < drill.DigsAt then return 0 end
	if drill.IsRushed then return 1 / drillTune.RUSH_SECONDS end
	local rate = 1 / Tune.DIG_SECONDS
	if now - drill.BittenAt < Tune.JAM_SECONDS then
		rate *= Tune.JAM_RATE
	end
	return rate
end

local function healthShare(drill: TDrill): number
	return if drill.MaxHealth > 0 then math.clamp(drill.Health / drill.MaxHealth, 0, 1) else 0
end

-- Catches a player who came into the run up on it: falling, or standing.
function Drill.SendState(player: Player)
	local drill = active
	if not drill then return end
	local now = TimeCore.GameClock
	if not drill.IsStanding then
		local left = math.max(drill.LandsAt - now, 0)
		ServerNetworkEvents.DrillFalling.Fire(player, drill.At :: any, drill.Yaw, left)
		return
	end

	ServerNetworkEvents.DrillLanded.Fire(
		player,
		drill.At :: any,
		drill.Yaw,
		drill.Depth,
		rateOf(drill, now),
		healthShare(drill),
		Tune.VEINS,
		drill.Veins,
		math.max(drill.DigsAt - now, 0),
		true
	)
end

local function closeHole()
	local open = hole
	if not open then return end
	hole = nil
	Foot.Free(open.Nodes)
	mapRoom.Free(HOLE_KEY)
end

-- Ends it now, as `outcome` says, telling each player what it paid them: its ward taken down.
local function finish(drill: TDrill, outcome: number)
	active = nil
	mapRoom.Free(Drill.Name)
	settlesAt = TimeCore.GameClock + (SETTLE_SECONDS[outcome] or 0)
	if drill.IsStanding then
		DefenseService.RemoveWard(drill.WardId)
		-- Down through the floor, or its wreck sunk in it: a hole nobody walks over until it has filled.
		if outcome ~= EOutcome.Gone and roofSites.HasRoof() then
			settlesAt = TimeCore.GameClock + drillTune.BORE_SETTLE_SECONDS
			closeHole()
			hole = {
				Nodes = Foot.Wall(drill.At, Tune.HOLE_RADIUS),
				FillsAt = settlesAt + drillTune.BORE_OPEN_SECONDS,
			}
			mapRoom.Hold(HOLE_KEY, drill.At, Tune.HOLE_RADIUS)
		end
	else
		DefenseService.FreeHold(drill.WardId)
	end
	for _, player in Players:GetPlayers() do
		local gold, gems = drill.PaidGold[player] or 0, drill.PaidGems[player] or 0
		ServerNetworkEvents.DrillEnded.Fire(player, outcome, math.min(gold, 65535), math.min(gems, 65535))
		if outcome ~= EOutcome.Gone and gold + gems > 0 then drill.Complete(player) end
	end
end

-- Nothing left to fight, and nobody to bite it: it only needs time, so it races to the bottom, every vein it had left
-- struck and paid on the way.
function Drill.Hurry()
	local drill = active
	if drill and drill.IsStanding then drill.IsRushed = true end
end

-- Recalls it now, paid so far kept (the console's `event clear`).
function Drill.Sink()
	local drill = active
	if drill then finish(drill, EOutcome.Recalled) end
end

-- The run ended: it is gone at once.
function Drill.Stop()
	local drill = active
	if drill then finish(drill, EOutcome.Gone) end
	closeHole()
	settlesAt = 0
end

local function collectBody(enemyEntity: any)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- A bite or a blast on it: it jams, and its health goes down by all of it.
local function bitten(drill: TDrill, damage: number): number
	if drill.IsRushed then return 0 end
	drill.BittenAt = TimeCore.GameClock
	drill.Health = math.max(drill.Health - damage, 0)
	drill.IsDirty = true
	return damage
end

-- Down: its ward stands where it fell, its health set for the wave and party, and the monsters round it thrown.
local function land(drill: TDrill, now: number)
	local round = math.max(RoundService.Round, 1)
	local players = math.max(#Players:GetPlayers(), 1)
	local _, damageScale = RoundCore.GetScales(round)
	local health = Tune.HEALTH * damageScale * (1 + Tune.HEALTH_PER_PLAYER * (players - 1))
	drill.Health = health
	drill.MaxHealth = health
	drill.PartySize = players
	drill.GoldPot = if GOLD_PRIZE and GOLD_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GOLD_PRIZE.Treasure, round, players)
		else 0
	drill.GemPot = if GEM_PRIZE and GEM_PRIZE.Treasure
		then math.floor(RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, players) * Tune.GEMS_SHARE)
		else 0

	-- The bites are counted by DefenseService (OnBitten answers what lands); the bite that breaks it ends it.
	local placed = DefenseService.PlaceWard(drill.WardId, Tune.HEIGHT, health, function(_, damage: number): number
		if active ~= drill then return 0 end
		return bitten(drill, damage)
	end, function()
		if active == drill then finish(drill, EOutcome.Broken) end
	end)
	-- Its spot was taken from under it (the run cleared every ward): nothing stands.
	if not placed then
		drill.IsStanding = false
		finish(drill, EOutcome.Gone)
		return
	end

	DefenseService.SetPull(drill.WardId, Tune.PULL)
	drill.IsStanding = true
	drill.DigsAt = now + Tune.BOOT_SECONDS
	drill.SteppedAt = now
	ServerNetworkEvents.DrillLanded.FireAll(
		drill.At :: any,
		drill.Yaw,
		0,
		0,
		1,
		Tune.VEINS,
		0,
		Tune.BOOT_SECONDS,
		false
	)

	-- The monsters round it thrown out and up, each away from it.
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(drill.At.x, drill.At.z, Tune.THROW_STUDS, collectBody)
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, Tune.THROW_UP)
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - drill.At
		reusableOne[1] = enemyEntity
		EnemyMovementService.Push(reusableOne, Vector3.new(away.x, 0, away.z), Tune.THROW_PUSH, true)
	end
	table.clear(reusableOne)
	table.clear(reusableBodies)
end

-- Vein `vein` struck: every player paid their part of its share, and told with every other's.
local function strike(drill: TDrill, vein: number)
	drill.Veins = vein
	local share = if vein >= Tune.VEINS then Tune.JACKPOT_SHARE else (1 - Tune.JACKPOT_SHARE) / (Tune.VEINS - 1)
	local party = math.max(drill.PartySize, 1)
	local gold = math.floor(drill.GoldPot * share / party)
	local gems = math.floor(drill.GemPot * share / party)
	-- Its jackpot always throws something of each.
	if vein >= Tune.VEINS then
		gold = math.max(gold, 1)
		gems = math.max(gems, 1)
	end

	table.clear(reusableTakers)
	table.clear(reusableGold)
	table.clear(reusableGems)
	local count = 0
	for _, player in Players:GetPlayers() do
		if gold > 0 then EconomyService.AddGold(player, gold, EEconomySources.Event) end
		local paidGems = if gems > 0 then EconomyService.AddGameplayGems(player, gems, EEconomySources.Event) else 0
		drill.PaidGold[player] = (drill.PaidGold[player] or 0) + gold
		drill.PaidGems[player] = (drill.PaidGems[player] or 0) + paidGems
		count += 1
		reusableTakers[count] = player
		reusableGold[count] = math.min(gold, 65535)
		reusableGems[count] = math.min(paidGems, 65535)
	end
	ServerNetworkEvents.DrillVein.FireAll(vein, reusableTakers, reusableGold, reusableGems)
end

-- Once a frame from EventsService's step, with the match's game clock and the real `dt`.
function Drill.Step(now: number, dt: number)
	if hole and now >= hole.FillsAt then closeHole() end
	local drill = active
	if not drill then return end
	if not drill.IsStanding then
		if now >= drill.LandsAt then land(drill, now) end
		return
	end

	local rate = rateOf(drill, now)
	drill.Depth = math.min(drill.Depth + rate * math.max(now - drill.SteppedAt, 0), 1)
	drill.SteppedAt = now
	local due = math.min(math.floor(drill.Depth * Tune.VEINS + 1e-6), Tune.VEINS)
	while drill.Veins < due do
		strike(drill, drill.Veins + 1)
		if active ~= drill then return end
	end
	if drill.Veins >= Tune.VEINS then
		finish(drill, EOutcome.Done)
		return
	end

	drill.SendAccumulator += dt
	local isPaceChanged = rate ~= drill.SentRate
	if (drill.IsDirty or isPaceChanged) and drill.SendAccumulator >= Tune.SEND_SECONDS then
		drill.SendAccumulator = 0
		drill.IsDirty = false
		drill.SentRate = rate
		ServerNetworkEvents.DrillProgress.FireAll(drill.Depth, rate, healthShare(drill))
	end
end

return Drill
