-- The meteor shower (PlanEvents.md section 6, Meteor Rain): meteors fall one after another round the party out of one
-- side of the sky, each warned on the floor (the warning is the hitbox), its landing hurting whoever stood in it and
-- blasting the monsters there. Most leave nothing; a few leave a crystal in their crater (one a player and a couple):
-- mined from near (TEnemy.HitReach, about its burst's reach), each step of its health spills Gold and Gems to whoever
-- dealt it, and mined out before its fuse ends it pays a last bonus split by the mining each player did. Left too
-- long it bursts in a circle warned on the floor, hurting players and monsters alike, and what was not mined is lost.
-- A crystal's kill pays nothing (Tags.Cursed): the event pays. One event at a time: EventsService (init) schedules it
-- and steps it, and it never runs with a boss (a boss due waits for it). Its whole pay is
-- about a Gold Zombie's jackpot and a few Gems (the treasure hunt's measure, Balance.md section 9).
-- Under a rock roof nothing falls out of the sky: it is a rain of crystals (Client/Utils/crystalRain), each grown out of the
-- roof over its spot, torn loose and come down on it. The blow, the pay and how long the floor warns are a meteor's; they
-- come a few at a time, in a line or a ring, with a breath between.
-- Every crystal comes out of the cap (RoundService.MakeRoom) and counts toward no wave; a meteor with none needs no slot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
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
local Shares = require(script.Parent.Parent.Shares)
local crystalRainTune = require(ReplicatedStorage.Shared.Utils.crystalRainTune)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)

local ServerNetworkEvents = Network.Server.Events

local CRYSTAL = DataCore.Enemies.ById[EEnemiesIds.MeteorCrystal]
-- Its crystals pay, all told, the Gold Zombie's jackpot and GEMS_SHARE of a Gem Zombie's for the same wave and party
-- (RoundCore.GetTreasurePot), as the treasure hunt does.
local GOLD_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- The first wave it can come on.
	FIRST_ROUND = 5,
	-- How many meteors: BASE and PER_PLAYER more for each player, at most MOST; of them, CRYSTALS_BASE and one more a
	-- player leave a crystal, at most CRYSTALS_MOST, spread through the shower.
	METEORS_BASE = 9,
	METEORS_PER_PLAYER = 3,
	METEORS_MOST = 22,
	CRYSTALS_BASE = 2,
	CRYSTALS_PER_PLAYER = 1,
	CRYSTALS_MOST = 6,
	-- Game seconds between one meteor's warning and the next's (how long one warns: crystalRainTune).
	FIRE_EVERY_MIN = 0.5,
	FIRE_EVERY_MAX = 1.05,
	-- Its landing hurts a standing player within this flat radius (a crystal's a little wider) and this far above or
	-- below it, for this much times the wave's damage scale, and blasts the monsters within THROW_EXTRA more: this much
	-- times the wave's health scale (a Basic's whole health, a Heavy's quarter), then out and up.
	PLAIN_RADIUS = 8,
	CRYSTAL_RADIUS = 9,
	LAND_HEIGHT = 7,
	LAND_DAMAGE = 18,
	LAND_MONSTER_DAMAGE = 50,
	THROW_EXTRA = 5,
	THROW_PUSH = 10,
	THROW_UP = 26,
	-- Where a plain meteor lands: AIM_SHARE of them within AIM_STUDS of a standing player (a dodge), the rest
	-- STRAY_MIN to STRAY_MAX round one (the sky falling round the fight).
	AIM_SHARE = 0.55,
	AIM_STUDS = 6,
	AIM_TRIES = 6,
	STRAY_MIN = 12,
	STRAY_MAX = 46,
	-- Under a rock roof they come GROUP at a time, IN_GROUP seconds apart, then a breath as long as keeps the shower's
	-- length: the first where any would land, but ROOF_AIM_SHARE of them aimed, as the rest of its group fall GROUP_STEP
	-- studs from the one before, on in a line (LINE_SHARE of the groups) or round it.
	GROUP = NumberRange.new(2, 4),
	IN_GROUP = 0.24,
	GROUP_STEP = 15,
	LINE_SHARE = 0.55,
	ROOF_AIM_SHARE = 0.8,
	-- Where a crystal lands: SPOT_MIN to SPOT_MAX studs from a random standing player, at least CLEAR from every one and
	-- SPACING from the other crystals, on a floor some player can walk to that runs level (within LEVEL) FOOTPRINT
	-- every way; tried SPOT_TRIES times.
	SPOT_MIN = 14,
	SPOT_MAX = 40,
	CLEAR = 11,
	SPACING = 18,
	FOOTPRINT = 4,
	LEVEL = 0.6,
	SPOT_TRIES = 24,
	-- The room a crystal needs clear of the map's parts (mapRoom), ROOM_LIFT over its floor: its body (MeteorCrystal's,
	-- 6 across and 8 tall) and a step round it to mine from.
	ROOM = Vector3.new(10, 8, 10),
	ROOM_LIFT = 0.8,
	-- A floor is looked for on the nav grid from FLOOR_LOOK over the height asked, and kept within FLOOR_DROP of it.
	FLOOR_LOOK = 3,
	FLOOR_DROP = 8,
	-- A crystal's fuse, from its landing to its burst: the burst hurts a standing player within BURST_RADIUS (flat,
	-- LAND_HEIGHT up or down) for BURST_DAMAGE times the wave's damage scale, and blasts the monsters there for
	-- BURST_MONSTER_DAMAGE times its health scale.
	FUSE_SECONDS = 13,
	BURST_RADIUS = 15,
	BURST_DAMAGE = 28,
	BURST_MONSTER_DAMAGE = 110,
	-- A crystal is mined in this many steps of its health, the last one its kill; SPILL_SHARE of its Gold is paid over
	-- its steps (to whoever mined each), the rest as the bonus for mining it out, split by the mining each did. Its Gems
	-- are spread over its steps and its bonus alike.
	STEPS = 5,
	SPILL_SHARE = 0.6,
	GEMS_SHARE = 0.5,
	-- A player is told they stand too far from a crystal at most this often a crystal.
	TOO_FAR_SECONDS = 0.4,
	-- A crystal's foot on the nav grid, a wall every field routes round while it stands: MeteorCrystal's body, 6
	-- across. Its landing throws out who stands there first, or they would be walled in.
	FOOT_RADIUS = 3,
})

local Meteor = {}

-- Its place among the run's events (Types.TEventKind): never twice in a row by its group (the hunt and the shower are one: both a walk out to dig at something).
Meteor.Name = "Meteor"
Meteor.Group = "Dig"
Meteor.FirstRound = Tune.FIRST_ROUND
Meteor.Events = table.freeze({ EEventsIds.MeteorShower })

-- How it ended (Events.MeteorEnded).
local EOutcome = table.freeze({
	Done = 0,
	Sank = 1,
	Gone = 2,
})

-- Game seconds its end's show plays once it is over, for Settles (the last crystal's burst or bonus seen, or the
-- crystals fizzled). Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Done] = 2.5,
	[EOutcome.Sank] = 1.5,
})

type TFalling = {
	Id: number,
	At: vector,
	Radius: number,
	LandsAt: number,
	HasCrystal: boolean,
}

type TCrystal = {
	Entity: jecs.Entity<any>,
	InstanceId: number,
	MeteorId: number,
	At: vector,
	BurstAt: number,
	-- How far it is mined (0 to STEPS - 1), its health after the last blow counted and its max.
	Stage: number,
	Health: number,
	MaxHealth: number,
	-- The health each player took off it, and who mined it out (nil till then, or nobody's blow).
	Damage: { [Player]: number },
	Killer: Player?,
	-- What its steps owed so far, of its Gold and Gems.
	OwedGold: number,
	OwedGems: number,
	-- The nav nodes its foot walls off.
	Nodes: { number },
}

-- A few of the rain's crystals coming together: how many are still to come, where the last one fell, the way the next one
-- is from it (radians) and how far round that turns each time (0: a line).
type TGroup = { Left: number, Last: vector, Way: number, Turn: number }

type TShower = {
	-- Whether it falls off a rock roof, and the group coming down.
	IsRain: boolean,
	Group: TGroup?,
	-- The seconds its group came quicker than a meteor each, owed to the breath after it.
	Debt: number,
	-- Where its meteors come from: the flat way (radians) the clients draw them falling out of.
	Yaw: number,
	Count: number,
	Fired: number,
	NextFireAt: number,
	-- Which meteors (by their place in the shower) carry a crystal, and how many of them there are (one fewer for each
	-- that found no room to come down), and how many were mined out and how many burst.
	CrystalSlots: { [number]: true },
	CrystalCount: number,
	Mined: number,
	Burst: number,
	-- A crystal of it was cleared away with every other body (OnEnemyRemoving).
	IsCleared: boolean,
	Falling: { TFalling },
	Crystals: { [jecs.Entity<any>]: TCrystal },
	-- Where its crystals came down, for their spacing.
	Spots: { vector },
	-- What one crystal is worth.
	Gold: number,
	Gems: number,
	-- What it paid each player.
	PaidGold: { [Player]: number },
	PaidGems: { [Player]: number },
	-- When each player was last told they stand too far, by crystal.
	ToldAt: { [Player]: { [number]: number } },
	-- Told of each player it paid as it ends in the run (EventsService's index count).
	Complete: (player: Player) -> (),
}

local active: TShower? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
-- Ids the clients match a crystal to its meteor's crater by, and draw a meteor's own fall from.
local nextMeteorId = 0
local random = Random.new()
local reusableBodies: { jecs.Entity<any> } = {}
local reusableOne: { jecs.Entity<any> } = table.create(1)
local reusableTakers: { Player } = {}
local reusableGold: { number } = {}
local reusableGems: { number } = {}

-- Round a crystal's spot, where its floor must be level (FOOTPRINT out, eight ways).
local FOOTPRINT: { vector } = table.create(8)
for i = 0, 7 do
	local angle = i * math.pi / 4
	FOOTPRINT[i + 1] = vector.create(math.cos(angle) * Tune.FOOTPRINT, 0, math.sin(angle) * Tune.FOOTPRINT)
end

function Meteor.Running(): number?
	return if active then EEventsIds.MeteorShower else nil
end

function Meteor.Settles(): number
	return settlesAt
end

-- A random standing player's feet, or nil with nobody standing.
local function anyFeet(): vector?
	local count = 0
	local picked: Vector3? = nil
	for _, root in CharactersQuery do
		count += 1
		if random:NextInteger(1, count) == 1 then picked = root.Position end
	end
	if not picked then return nil end
	return vector.create(picked.X, picked.Y, picked.Z)
end

-- The floor at `x`, `z` near height `y` on the nav grid, or nil off it (or with no grid).
local function floorNear(x: number, y: number, z: number): vector?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return nil end
	local node = ArenaCore.NodeAt(nav, x, y + Tune.FLOOR_LOOK, z, 0)
	if node == ArenaCore.NO_NODE then return nil end
	local height = ArenaCore.NodeHeight(nav, node)
	if math.abs(height - y) > Tune.FLOOR_DROP then return nil end
	return vector.create(x, height, z)
end

-- Where a plain meteor lands: on or near a standing player (a dodge, `aimShare` of them), or stray round one. nil with
-- nobody standing.
local function plainSpot(aimShare: number): vector?
	local feet = anyFeet()
	if not feet then return nil end
	local isAimed = random:NextNumber() < aimShare
	for _ = 1, Tune.AIM_TRIES do
		local angle = random:NextNumber(0, 2 * math.pi)
		local reach = if isAimed
			then random:NextNumber(0, Tune.AIM_STUDS)
			else random:NextNumber(Tune.STRAY_MIN, Tune.STRAY_MAX)
		local x, z = feet.x + math.cos(angle) * reach, feet.z + math.sin(angle) * reach
		local floor = floorNear(x, feet.y, z)
		if floor then return floor end
	end

	-- Off the grid (no arena) or nothing found: at the player.
	return feet
end

-- Where the rain's next plain crystal falls: on from the last of its group, or a new group's first.
local function rainSpot(shower: TShower): vector?
	local group = shower.Group
	if group and group.Left > 0 then
		group.Left -= 1
		local last = group.Last
		local x = last.x + math.cos(group.Way) * Tune.GROUP_STEP
		local z = last.z + math.sin(group.Way) * Tune.GROUP_STEP
		group.Way += group.Turn
		local floor = floorNear(x, last.y, z)
		if floor then
			group.Last = floor
			return floor
		end
	end

	local first = plainSpot(Tune.ROOF_AIM_SHARE)
	if not first then return nil end
	shower.Group = {
		Left = random:NextInteger(Tune.GROUP.Min, Tune.GROUP.Max) - 1,
		Last = first,
		Way = random:NextNumber(0, 2 * math.pi),
		Turn = if random:NextNumber() < Tune.LINE_SHARE
			then 0
			else 2 * math.pi / 3 * (if random:NextNumber() < 0.5 then -1 else 1),
	}
	return first
end

-- Whether a crystal may stand on `at`: some player's field reaches it (never a roof or a ledge nothing climbs to), and
-- its floor runs level a crystal's width round it.
local function isGoodFloor(at: vector): boolean
	local nav = ArenaCore.Nav
	if not nav then return true end
	local node = ArenaCore.NodeAt(nav, at.x, at.y + Tune.LEVEL, at.z, 0)
	if node == ArenaCore.NO_NODE then return false end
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
		if other == ArenaCore.NO_NODE or math.abs(ArenaCore.NodeHeight(nav, other) - at.y) > Tune.LEVEL then
			return false
		end
	end

	return true
end

-- Whether `at` stands CLEAR from every standing player and SPACING from the shower's other crystals (flat).
local function isClear(shower: TShower, at: vector): boolean
	for _, root in CharactersQuery do
		local position = root.Position
		local dx, dz = position.X - at.x, position.Z - at.z
		if dx * dx + dz * dz < Tune.CLEAR * Tune.CLEAR then return false end
	end
	for _, spot in shower.Spots do
		local dx, dz = spot.x - at.x, spot.z - at.z
		if dx * dx + dz * dz < Tune.SPACING * Tune.SPACING then return false end
	end

	return true
end

-- Where a crystal lands: round a random standing player, clear of every one and of the other crystals, with room on
-- the map. nil when none is found (it comes down as a plain one).
local function crystalSpot(shower: TShower): vector?
	for _ = 1, Tune.SPOT_TRIES do
		local feet = anyFeet()
		if not feet then return nil end
		local angle = random:NextNumber(0, 2 * math.pi)
		local reach = random:NextNumber(Tune.SPOT_MIN, Tune.SPOT_MAX)
		local at = floorNear(feet.x + math.cos(angle) * reach, feet.y, feet.z + math.sin(angle) * reach)
		if not at or not isGoodFloor(at) or not isClear(shower, at) then continue end
		if mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT) then return at end
	end

	return nil
end

-- Starts it now round the party. Returns whether it did: not with one running, or with nobody standing.
-- `complete` is told of each player it paid as it ends, unless the run ended with it: they completed it.
function Meteor.Start(complete: (player: Player) -> ()): boolean
	if active or not CRYSTAL or not anyFeet() then return false end
	local players = math.max(#Players:GetPlayers(), 1)
	local count = math.min(Tune.METEORS_BASE + Tune.METEORS_PER_PLAYER * players, Tune.METEORS_MOST)
	local crystalCount =
		math.min(Tune.CRYSTALS_BASE + Tune.CRYSTALS_PER_PLAYER * players, Tune.CRYSTALS_MOST, count - 1)

	-- Its crystals spread through the shower, never the first meteor (it is the warning shot), each slot jittered.
	local slots: { [number]: true } = {}
	for k = 1, crystalCount do
		local slot = math.clamp(math.round((k - 0.5 + random:NextNumber(-0.3, 0.3)) * count / crystalCount), 2, count)
		while slots[slot] do
			slot = slot % count + 1
			if slot == 1 then slot = 2 end
		end
		slots[slot] = true
	end

	local round = math.max(RoundService.Round, 1)
	local goldPot = if GOLD_PRIZE and GOLD_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GOLD_PRIZE.Treasure, round, players)
		else 0
	local gemPot = if GEM_PRIZE and GEM_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, players)
		else 0
	local yaw = random:NextNumber(-math.pi, math.pi)
	active = {
		IsRain = roofSites.HasRoof(),
		Group = nil,
		Debt = 0,
		Yaw = yaw,
		Count = count,
		Fired = 0,
		NextFireAt = TimeCore.GameClock,
		CrystalSlots = slots,
		CrystalCount = crystalCount,
		Mined = 0,
		Burst = 0,
		IsCleared = false,
		Falling = {},
		Crystals = {},
		Spots = {},
		Gold = math.max(math.floor(goldPot / crystalCount), Tune.STEPS),
		Gems = math.max(math.floor(gemPot / crystalCount * Tune.GEMS_SHARE), 1),
		PaidGold = {},
		PaidGems = {},
		ToldAt = {},
		Complete = complete,
	}
	ServerNetworkEvents.MeteorStarted.FireAll(yaw, count, crystalCount, 0, 0, 0)
	return true
end

-- Catches a player who came into the run up on it: its meteors still falling and its crystals standing.
function Meteor.SendState(player: Player)
	local shower = active
	if not shower then return end
	local now = TimeCore.GameClock
	ServerNetworkEvents.MeteorStarted.Fire(
		player,
		shower.Yaw,
		shower.Count,
		shower.CrystalCount,
		shower.Fired - #shower.Falling,
		shower.Mined,
		shower.Burst
	)
	for _, falling in shower.Falling do
		ServerNetworkEvents.MeteorFalling.Fire(
			player,
			falling.Id,
			falling.At :: any,
			falling.Radius,
			math.max(falling.LandsAt - now, 0),
			falling.HasCrystal
		)
	end
	for _, crystal in shower.Crystals do
		EnemiesService.ShowBodyToEveryone(crystal.InstanceId)
		ServerNetworkEvents.MeteorCrystal.Fire(
			player,
			crystal.InstanceId,
			crystal.At :: any,
			crystal.MeteorId,
			crystal.MaxHealth,
			math.max(crystal.BurstAt - now, 0),
			crystal.Stage,
			true
		)
	end
end

-- The next meteor let go, warned where it will land.
local function fire(shower: TShower, now: number)
	shower.Fired += 1
	local every = random:NextNumber(Tune.FIRE_EVERY_MIN, Tune.FIRE_EVERY_MAX)
	local hasCrystal = shower.CrystalSlots[shower.Fired] == true
	local at = if hasCrystal then crystalSpot(shower) else nil
	if hasCrystal and at then
		table.insert(shower.Spots, at)
	else
		if hasCrystal then
			shower.CrystalCount -= 1
		end
		hasCrystal = false
		at = if shower.IsRain then rainSpot(shower) else plainSpot(Tune.AIM_SHARE)
	end
	-- A group comes quick, and its breath gives back the time it took.
	local group = shower.Group
	if group then
		shower.Debt += every
		every = if group.Left > 0 then Tune.IN_GROUP else shower.Debt
		shower.Debt = math.max(shower.Debt - every, 0)
	end
	shower.NextFireAt = now + every
	if not at then return end

	nextMeteorId = nextMeteorId % 65535 + 1
	local radius = if hasCrystal then Tune.CRYSTAL_RADIUS else Tune.PLAIN_RADIUS
	-- One grown out of the roof is there to be seen before the floor warns of it, as long as a meteor's does.
	local seconds = if shower.IsRain then crystalRainTune.LEAD_SECONDS else crystalRainTune.WARN_SECONDS
	table.insert(shower.Falling, {
		Id = nextMeteorId,
		At = at,
		Radius = radius,
		LandsAt = now + seconds,
		HasCrystal = hasCrystal,
	})
	ServerNetworkEvents.MeteorFalling.FireAll(nextMeteorId, at :: any, radius, seconds, hasCrystal)
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- A blast at `at` reaching `radius`: every standing player in it (flat, LAND_HEIGHT up or down) hurt for `damage`
-- times the wave's damage scale, with no enemy to finish them (a boss's claim needs one); every monster in it but an
-- event's body or a boss dealt `monsterDamage` times its health scale by nobody, and the ones left thrown out and up.
local function blast(at: vector, radius: number, damage: number, monsterDamage: number)
	local healthScale, damageScale = RoundCore.GetScales(math.max(RoundService.Round, 1))
	local radiusSq = radius * radius
	for characterEntity, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - at.x, feet.Z - at.z
		if dx * dx + dz * dz > radiusSq or math.abs(feet.Y - at.y) > Tune.LAND_HEIGHT then continue end
		CharacterService.Damage(characterEntity, damage * damageScale, nil)
	end

	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(at.x, at.z, radius + Tune.THROW_EXTRA, collectBody)
	for i = #reusableBodies, 1, -1 do
		local enemyEntity = reusableBodies[i]
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local isEvent = not enemyData or enemyData.IsProp or enemyData.Treasure ~= nil
		local isOut = not position or math.abs(position.y - at.y) > Tune.LAND_HEIGHT * 2
		if isEvent or isOut or EnemyWorld:has(enemyEntity, Tags.Boss) then table.remove(reusableBodies, i) end
	end
	if #reusableBodies == 0 then return end
	EnemiesService.DamageMultiple(nil, reusableBodies, monsterDamage * healthScale)

	-- The ones still standing, thrown out and up, each away from the blast.
	for i = #reusableBodies, 1, -1 do
		if not EnemyWorld:contains(reusableBodies[i]) then table.remove(reusableBodies, i) end
	end
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, Tune.THROW_UP)
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - at
		reusableOne[1] = enemyEntity
		EnemyMovementService.Push(reusableOne, Vector3.new(away.x, 0, away.z), Tune.THROW_PUSH, true)
	end
	table.clear(reusableBodies)
end

-- A crystal-bearing meteor down: its crystal comes up in the crater, if there is room for its body.
local function growCrystal(shower: TShower, falling: TFalling, now: number)
	local instanceId: number?, entity: jecs.Entity<any>? = nil, nil
	if CRYSTAL and RoundService.MakeRoom(1) then
		local healthScale = RoundCore.GetSummonHealthScale(math.max(RoundService.Round, 1), #Players:GetPlayers())
		instanceId, entity = EnemiesService.Spawn(CRYSTAL.Id, falling.At, healthScale, 1, 1)
	end
	if not instanceId or not entity then
		shower.CrystalCount -= 1
		return
	end

	EnemyWorld:add(entity, Tags.Cursed)
	EnemyWorld:add(entity, Tags.Rooted)
	EnemiesService.ShowBodyToEveryone(instanceId)
	local health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
	local maxHealth = EnemyWorld:get(entity, Components.MaxHealth) or health
	shower.Crystals[entity] = {
		Entity = entity,
		InstanceId = instanceId,
		MeteorId = falling.Id,
		At = falling.At,
		BurstAt = now + Tune.FUSE_SECONDS,
		Stage = 0,
		Health = health,
		MaxHealth = maxHealth,
		Damage = {},
		Killer = nil,
		OwedGold = 0,
		OwedGems = 0,
		-- A wall to every field, so the crowd walks round it instead of into it.
		Nodes = Foot.Wall(falling.At, Tune.FOOT_RADIUS),
	}
	ServerNetworkEvents.MeteorCrystal.FireAll(
		instanceId,
		falling.At :: any,
		falling.Id,
		maxHealth,
		Tune.FUSE_SECONDS,
		0,
		false
	)
end

local function land(shower: TShower, falling: TFalling, now: number)
	blast(falling.At, falling.Radius, Tune.LAND_DAMAGE, Tune.LAND_MONSTER_DAMAGE)
	if falling.HasCrystal then growCrystal(shower, falling, now) end
end

local function credit(shower: TShower, player: Player, gold: number, gems: number): (number, number)
	if gold > 0 then EconomyService.AddGold(player, gold, EEconomySources.Event) end
	local gemsPaid = if gems > 0 then EconomyService.AddGameplayGems(player, gems, EEconomySources.Event) else 0
	shower.PaidGold[player] = (shower.PaidGold[player] or 0) + gold
	shower.PaidGems[player] = (shower.PaidGems[player] or 0) + gemsPaid
	return gold, gemsPaid
end

-- What the steps up to `stage` of a crystal are worth in all (Gold, Gems): its Gems are spread over its steps and its
-- bonus as evenly as whole Gems go.
local function stepsWorth(shower: TShower, stage: number): (number, number)
	local gold = math.floor(shower.Gold * Tune.SPILL_SHARE * stage / Tune.STEPS)
	local gems = math.floor(shower.Gems * stage / (Tune.STEPS + 1))
	return gold, gems
end

-- A player's blow took a crystal from its last step paid to `stage`: the steps between are theirs, and every client is
-- shown it chipped down. What a crystal's steps owed is kept apart from what was paid (a Gem boost can pay more), so its
-- bonus is the rest of what it is worth.
local function payStep(shower: TShower, crystal: TCrystal, player: Player, stage: number)
	local goldBefore, gemsBefore = stepsWorth(shower, crystal.Stage)
	local goldNow, gemsNow = stepsWorth(shower, stage)
	crystal.Stage = stage
	crystal.OwedGold += goldNow - goldBefore
	crystal.OwedGems += gemsNow - gemsBefore
	local gold, gems = credit(shower, player, goldNow - goldBefore, gemsNow - gemsBefore)
	ServerNetworkEvents.MeteorStep.FireAll(
		crystal.InstanceId,
		stage,
		player,
		math.min(gold, 65535),
		math.min(gems, 65535)
	)
end

-- Mined out: the rest of it (what its steps did not pay) split by the mining each player did, and every client shown
-- who got what.
local function payBonus(shower: TShower, crystal: TCrystal)
	local gold = Shares.ByDamage(math.max(shower.Gold - crystal.OwedGold, 0), crystal.Damage, crystal.Killer)
	local gems = Shares.ByDamage(math.max(shower.Gems - crystal.OwedGems, 0), crystal.Damage, crystal.Killer)
	table.clear(reusableTakers)
	table.clear(reusableGold)
	table.clear(reusableGems)
	local count = 0
	for _, player in Players:GetPlayers() do
		local goldWanted, gemsWanted = gold[player] or 0, gems[player] or 0
		if goldWanted <= 0 and gemsWanted <= 0 then continue end
		local goldPaid, gemsPaid = credit(shower, player, goldWanted, gemsWanted)
		count += 1
		reusableTakers[count] = player
		reusableGold[count] = math.min(goldPaid, 65535)
		reusableGems[count] = math.min(gemsPaid, 65535)
	end

	ServerNetworkEvents.MeteorMined.FireAll(
		crystal.InstanceId,
		crystal.At :: any,
		reusableTakers,
		reusableGold,
		reusableGems
	)
end

-- Its fuse is out: it bursts where it stands, and what was not mined is lost.
local function burst(shower: TShower, crystal: TCrystal)
	shower.Crystals[crystal.Entity] = nil
	shower.Burst += 1
	Foot.Free(crystal.Nodes)
	if EnemyWorld:contains(crystal.Entity) then EnemiesService.Remove(crystal.Entity, true) end
	ServerNetworkEvents.MeteorBurst.FireAll(crystal.InstanceId, crystal.At :: any, Tune.BURST_RADIUS)
	blast(crystal.At, Tune.BURST_RADIUS, Tune.BURST_DAMAGE, Tune.BURST_MONSTER_DAMAGE)
end

-- Ends it now, as `outcome` says, telling each player what it paid them: its crystals still standing fizzle out
-- (taken out) and its meteors still falling burn up.
local function finish(shower: TShower, outcome: number)
	active = nil
	settlesAt = TimeCore.GameClock + (SETTLE_SECONDS[outcome] or 0)
	local crystals = shower.Crystals
	shower.Crystals = {}
	table.clear(shower.Falling)
	for _, player in Players:GetPlayers() do
		local gold, gems = shower.PaidGold[player] or 0, shower.PaidGems[player] or 0
		ServerNetworkEvents.MeteorEnded.Fire(player, outcome, math.min(gold, 65535), math.min(gems, 65535))
		if outcome ~= EOutcome.Gone and gold + gems > 0 then shower.Complete(player) end
	end
	for entity, crystal in crystals do
		Foot.Free(crystal.Nodes)
		if EnemyWorld:contains(entity) then EnemiesService.Remove(entity, true) end
	end
end

-- Nothing left to fight: once every crystal has come and gone, no more is let go, and it is over as the last one falling
-- lands. A crystal standing, or still to come, is there to be mined.
function Meteor.Hurry()
	local shower = active
	if not shower or next(shower.Crystals) ~= nil then return end
	for _, falling in shower.Falling do
		if falling.HasCrystal then return end
	end
	for slot in shower.CrystalSlots do
		if slot > shower.Fired then return end
	end
	shower.Count = shower.Fired
end

-- Ends it now, its crystals fizzling out (the console's `event clear`).
function Meteor.Sink()
	local shower = active
	if shower then finish(shower, EOutcome.Sank) end
end

-- The run ended: everything of it is gone at once.
function Meteor.Stop()
	local shower = active
	if shower then finish(shower, EOutcome.Gone) end
	settlesAt = 0
end

-- Once a frame from EventsService's step, with the match's game clock.
function Meteor.Step(now: number)
	local shower = active
	if not shower then return end
	if shower.IsCleared then
		finish(shower, EOutcome.Gone)
		return
	end
	if shower.Fired < shower.Count and now >= shower.NextFireAt then fire(shower, now) end

	local falling = shower.Falling
	for i = #falling, 1, -1 do
		local meteor = falling[i]
		if now < meteor.LandsAt then continue end
		table.remove(falling, i)
		land(shower, meteor, now)
	end

	-- Rooted, but a crowd's press could still nudge one: each stands where it came down.
	for entity, crystal in shower.Crystals do
		if now >= crystal.BurstAt then
			burst(shower, crystal)
			continue
		end
		local position = EnemyWorld:get(entity, Components.Position)
		if position and (position.x ~= crystal.At.x or position.z ~= crystal.At.z) then
			EnemyWorld:set(entity, Components.Position, vector.create(crystal.At.x, position.y, crystal.At.z))
			EnemyWorld:set(entity, Components.Velocity, vector.zero)
		end
	end

	-- Every meteor down and every crystal mined or burst: over.
	if active == shower and shower.Fired >= shower.Count and #falling == 0 and next(shower.Crystals) == nil then
		finish(shower, EOutcome.Done)
	end
end

-- A blow on a crystal: counted to the player who dealt it, for its bonus; past one or more steps of its health, they
-- are paid those steps. A blow from nobody counts and pays nothing, so the next player's takes the steps. The
-- mining-out blow takes what health it had left.
EnemiesService.OnEventHit:Connect(
	function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, isKilled: boolean)
		local shower = active
		local crystal = if shower then shower.Crystals[enemyEntity] else nil
		if not shower or not crystal then return end
		local player = Shares.PlayerOf(inflictorEntity)
		if isKilled then
			crystal.Killer = player
			if player and crystal.Health > 0 then
				crystal.Damage[player] = (crystal.Damage[player] or 0) + crystal.Health
			end
			return
		end

		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		if not health or crystal.MaxHealth <= 0 then return end
		local dealt = crystal.Health - health
		crystal.Health = health
		if player and dealt > 0 then crystal.Damage[player] = (crystal.Damage[player] or 0) + dealt end
		local stage = math.clamp(math.floor((1 - health / crystal.MaxHealth) * Tune.STEPS), 0, Tune.STEPS - 1)
		if stage <= crystal.Stage or not player then return end
		payStep(shower, crystal, player, stage)
	end
)

-- A crystal going: mined out by a blow (its bonus paid), or taken out (burst, fizzled, the run cleared: already off
-- its list).
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	local shower = active
	local crystal = if shower then shower.Crystals[enemyEntity] else nil
	if not shower or not crystal then return end
	shower.Crystals[enemyEntity] = nil
	Foot.Free(crystal.Nodes)
	-- Taken out with no blow while it stood: every body was cleared (`enemy clear`), and the shower goes with them (Step). No
	-- client hears of it otherwise, and it stood on in their crater, about to burst, for good.
	if not isKilled then
		shower.IsCleared = true
		return
	end
	shower.Mined += 1
	payBonus(shower, crystal)
end)

-- A blow refused for standing too far: its player is told, at most every TOO_FAR_SECONDS a crystal.
EnemiesService.OnOutOfReach:Connect(function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?)
	local shower = active
	local crystal = if shower then shower.Crystals[enemyEntity] else nil
	local player = Shares.PlayerOf(inflictorEntity)
	if not shower or not crystal or not player then return end
	local told = shower.ToldAt[player]
	if not told then
		told = {}
		shower.ToldAt[player] = told
	end
	local now = TimeCore.GameClock
	if now - (told[crystal.InstanceId] or -math.huge) < Tune.TOO_FAR_SECONDS then return end
	told[crystal.InstanceId] = now
	ServerNetworkEvents.MeteorTooFar.Fire(player, crystal.InstanceId)
end)

return Meteor
