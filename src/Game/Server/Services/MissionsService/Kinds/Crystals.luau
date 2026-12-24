-- Break the Crystals (PlanMissions.md section 2), the first mission and the easy one: giant crystals come two at a time,
-- far apart, each on a later wave than the last pair: out of the sky, or under a rock roof up out of the floor they are
-- rooted in, the same blow either way. They are shot from any range and in any order, and nothing has a timer. Each raises its own dead round it for as long as it stands, so a player who keeps one monster of the wave
-- alive is never left alone with them. What they raise pays nothing (Tags.Cursed) and crumbles as its crystal breaks;
-- a crystal pays its breakers by the damage each dealt. The last one bursts and takes the whole crowd with it, its
-- kills its breaker's. A pair is one stage (MissionsService), and the run's events, its upgrade pod and its bosses come
-- on top of it: each crystal holds its floor (mapRoom) so none lands on it, and none raises while a boss is coming or up
-- (he is the danger then). Every body it adds comes out of the cap (RoundService.MakeRoom) and counts toward no wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local Shares = require(script.Parent.Parent.Parent.EventsService.Shares)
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
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local ALL_ENEMIES = DataCore.Enemies.All
-- A pair pays what one of the run's events does: the Gold Zombie's jackpot for the same wave and party, half a crystal
-- (RoundCore.GetTreasurePot, Balance.md section 9).
local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local PRIZE = if GOLD_ZOMBIE then GOLD_ZOMBIE.Treasure else nil
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- A stage is this many, this many stages in all (Data/Missions/Crystals' Count and StageRounds).
	PAIR = 2,
	TOTAL = 6,
	PAY_SHARE = 0.5,
	-- Where they come: SPAWN_MIN to SPAWN_MAX studs from a standing player, CLEAR_STUDS from every one and APART from
	-- each other, SPAWN_TRIES floors tried; with none, the farthest apart of those tried (a small or crowded map).
	SPAWN_MIN_STUDS = 28,
	SPAWN_MAX_STUDS = 95,
	CLEAR_STUDS = 20,
	APART_STUDS = 75,
	SPAWN_TRIES = 40,
	-- Under a roof more are drawn: about one floor in four is level enough.
	ROOT_TRIES = 160,
	-- The room one needs clear of the map's parts (mapRoom), ROOM_LIFT over its floor, and its foot on the nav grid.
	ROOM = Vector3.new(15, 18, 15),
	ROOM_LIFT = 1,
	FOOT_RADIUS = 6,
	-- The floor it holds off whatever else lands: its body and a lane round it to fight in.
	HOLD_STUDS = 14,
	-- Under a rock roof, the floor one bursts out of: level this far each way, as its hole is cut there (Client/Utils/boreHoles'
	-- Root), and this far from any place the map keeps a hole of its own. Its cells are ROOT_CELL studs.
	ROOT_LEVEL = 8,
	ROOT_FLAT = 0.1,
	ROOT_PLACES = 17,
	ROOT_CELL = 2,
	-- Its foot stays walled this long after it breaks: its hole stands open, then the floor falls back in (boreFx.Swallow).
	PIT_SECONDS = 3.4,
	-- Game seconds from the floor's warning to its coming (the warning is the hitbox), the second's this much later.
	FALL_SECONDS = 2.6,
	SECOND_AFTER = 1.1,
	-- It hurts a standing player as it comes within this flat radius and this far above or below it, for this much times
	-- the wave's damage scale (about a Heavy's fist), and throws the monsters within THROW_STUDS out and up.
	LAND_RADIUS = 14,
	LAND_HEIGHT = 7,
	LAND_DAMAGE = 24,
	THROW_STUDS = 24,
	THROW_PUSH = 12,
	THROW_UP = 28,
	-- Its raises: the first this long after it lands, then one every RAISE_SECONDS, each RAISE_COUNT bodies and one
	-- more per extra player, while it has fewer than MOST_ALIVE (and MOST_PER_PLAYER more per extra player) standing.
	FIRST_RAISE_SECONDS = 3,
	RAISE_SECONDS = 6,
	RAISE_COUNT = 2,
	RAISE_PER_PLAYER = 1,
	MOST_ALIVE = 5,
	MOST_PER_PLAYER = 2,
	RAISE_MIN_STUDS = 10,
	RAISE_MAX_STUDS = 17,
	RAISE_STEP = 3,
	RAISE_TRIES = 8,
	-- What it makes of the wave's monster: this many times the wave's health and damage (never its speed: this is the
	-- easy mission).
	RAISED_HEALTH = 1.2,
	RAISED_DAMAGE = 1.1,
	-- A broken one's dead go as its burst reaches them, this many studs a second; the last one's takes the crowd, slower,
	-- so it is seen to roll out over the map.
	CRUMBLE_SPEED = 90,
	BURST_SPEED = 70,
	-- Game seconds its end's show plays once a pair is down, past its burst's own run (Settles).
	SETTLE_SECONDS = 1.6,
	LAST_SETTLE_SECONDS = 3.6,
	-- Its health is sent at most this often while blows land.
	HEALTH_SECONDS = 0.1,
})

type TCrystal = {
	-- Its place in the mission, 1 to TOTAL.
	Slot: number,
	-- Where it comes (its feet), and the game clocks it is warned from and comes at.
	At: vector,
	FallsAt: number,
	LandsAt: number,
	IsFalling: boolean,
	-- Its body once it stands (nil until then), its health after the last blow counted and its max.
	Entity: jecs.Entity<any>?,
	InstanceId: number,
	Health: number,
	MaxHealth: number,
	IsDirty: boolean,
	-- The health each player took off it, who broke it and their body (nil for nobody's blow).
	Damage: { [Player]: number },
	Killer: Player?,
	KillerEntity: jecs.Entity<any>?,
	RaiseAt: number,
	-- What it has raised and is still standing.
	Brood: { [jecs.Entity<any>]: boolean },
	-- The nav nodes its foot walls off while it stands.
	Nodes: { number },
}

-- A body a burst will reach: the game clock it goes at, and whose kill it is.
type TDoomed = { At: number, By: jecs.Entity<any>? }

local Crystals = {}

Crystals.Name = "Crystals"
Crystals.Without = nil :: string?
Crystals.IsWon = nil :: (() -> boolean)?
Crystals.ComesBack = nil :: number?

local standing: { [number]: TCrystal } = {}
local broken = 0
local settlesAt = 0
local doomed: { [jecs.Entity<any>]: TDoomed } = {}
-- Holes broken ones left, their nodes walled until each clock.
local pits: { { At: number, Nodes: { number } } } = {}
local healthAccumulator = 0
local random = Random.new()
local reusablePool: { TData.TEnemy } = {}
local reusableBodies: { jecs.Entity<any> } = {}
local reusableKilled: { [any]: { jecs.Entity<any> } } = {}
-- doomed's key for a kill that is nobody's.
local NOBODY = {}

function Crystals.Done(): number
	return broken
end

local function holdKey(slot: number): string
	return `GiantCrystal{slot}`
end

-- Whether every standing player is CLEAR_STUDS (flat) from `at`, and no mound or meteor's crystal stands on it.
local function isClear(at: vector): boolean
	if not Foot.IsOpen(at, Tune.FOOT_RADIUS) then return false end
	for _, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - at.x, feet.Z - at.z
		if dx * dx + dz * dz < Tune.CLEAR_STUDS * Tune.CLEAR_STUDS then return false end
	end
	return true
end

-- `at` moved onto the ground's own cells, where one may burst up out of the floor: level ground all round it that no place
-- kept by the map reaches into. nil where it may not.
local function rootSpot(at: vector): vector?
	local nav = ArenaCore.Nav
	local arena = Workspace:FindFirstChild("Arena")
	if not nav or not arena then return nil end
	local cell = Tune.ROOT_CELL
	local x, z = math.round(at.x / cell) * cell, math.round(at.z / cell) * cell
	for offX = -Tune.ROOT_LEVEL, Tune.ROOT_LEVEL, cell do
		for offZ = -Tune.ROOT_LEVEL, Tune.ROOT_LEVEL, cell do
			local node = ArenaCore.NodeAt(nav, x + offX, at.y + Tune.ROOM_LIFT, z + offZ, 0)
			if node == ArenaCore.NO_NODE then return nil end
			if math.abs(ArenaCore.NodeHeight(nav, node) - at.y) > Tune.ROOT_FLAT then return nil end
		end
	end

	local places = arena:FindFirstChild("Places")
	if places then
		for _, place in places:GetChildren() do
			if not place:IsA("Model") then continue end
			local away = place:GetPivot().Position
			local far = math.max(math.abs(away.X - x), math.abs(away.Z - z))
			if far < Tune.ROOT_PLACES then return nil end
		end
	end
	return vector.create(x, at.y, z)
end

-- Two floors far apart, each with room for one on the map. nil with nobody standing or too little room.
local function pickPair(): (vector?, vector?)
	local spots: { vector } = {}
	local bestA: vector?, bestB: vector?, bestApart = nil, nil, 0
	-- Nothing falls under a rock roof: they come up out of the floor.
	local isRooted = roofSites.HasRoof()
	for _ = 1, if isRooted then Tune.ROOT_TRIES else Tune.SPAWN_TRIES do
		local at = RoundService.PickSpawnPosition(Tune.SPAWN_MIN_STUDS, Tune.SPAWN_MAX_STUDS)
		if not at then return nil, nil end
		if isRooted then
			local root = rootSpot(at)
			if not root then continue end
			at = root
		end
		if not isClear(at) or not mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT) then continue end
		for _, other in spots do
			local apart = vector.magnitude(at - other)
			if apart <= bestApart then continue end
			bestA, bestB, bestApart = other, at, apart
		end
		if bestApart >= Tune.APART_STUDS then break end
		table.insert(spots, at)
	end
	-- Never one in the other's raises.
	if bestApart < Tune.RAISE_MAX_STUDS * 2 then return nil, nil end

	return bestA, bestB
end

local function newCrystal(slot: number, at: vector, fallsAt: number): TCrystal
	return {
		Slot = slot,
		At = at,
		FallsAt = fallsAt,
		LandsAt = fallsAt + Tune.FALL_SECONDS,
		IsFalling = false,
		Entity = nil,
		InstanceId = 0,
		Health = 0,
		MaxHealth = 0,
		IsDirty = false,
		Damage = {},
		Killer = nil,
		KillerEntity = nil,
		RaiseAt = math.huge,
		Brood = {},
		Nodes = {},
	}
end

-- One is done with, broken or not: nothing of it is in the way any more.
local function drop(crystal: TCrystal)
	standing[crystal.Slot] = nil
	mapRoom.Free(holdKey(crystal.Slot))
	Foot.Free(crystal.Nodes)
end

-- One broken over the hole it came out of: the crowd walks round that until its floor is back.
local function leavePit(crystal: TCrystal, now: number)
	if #crystal.Nodes == 0 or not roofSites.HasRoof() then return end
	table.insert(pits, { At = now + Tune.PIT_SECONDS, Nodes = crystal.Nodes })
	crystal.Nodes = {}
end

local function stepPits(now: number)
	for index = #pits, 1, -1 do
		local pit = pits[index]
		if now < pit.At then continue end
		table.remove(pits, index)
		Foot.Free(pit.Nodes)
	end
end

-- Every body in `bodies` goes as a burst from `at` running out at `speed` reaches it, a kill of `by`'s. Returns the
-- game seconds the last one takes.
local function doom(bodies: { jecs.Entity<any> }, at: vector, speed: number, now: number, by: jecs.Entity<any>?): number
	local longest = 0
	for _, entity in bodies do
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		local after = vector.magnitude(position - at) / speed
		longest = math.max(longest, after)
		doomed[entity] = { At = now + after, By = by }
	end

	return longest
end

-- It is over, broken (or the console's end of the stage, `isPaid` false): told, paid, its dead gone with it, and the
-- mission's last takes every body on the map but a boss and what an event stood.
local function breakOne(crystal: TCrystal, now: number, isPaid: boolean)
	leavePit(crystal, now)
	drop(crystal)
	broken += 1
	local isLast = broken >= Tune.TOTAL

	table.clear(reusableBodies)
	if isLast then
		for entity, data in EnemyWorld:query(Components.Data) do
			if data.IsBoss or data.IsProp or data.Treasure then continue end
			table.insert(reusableBodies, entity)
		end
	else
		for entity in crystal.Brood do
			table.insert(reusableBodies, entity)
		end
	end
	local speed = if isLast then Tune.BURST_SPEED else Tune.CRUMBLE_SPEED
	local runs = doom(reusableBodies, crystal.At, speed, now, if isLast then crystal.KillerEntity else nil)
	table.clear(reusableBodies)
	settlesAt = now + runs + (if isLast then Tune.LAST_SETTLE_SECONDS else Tune.SETTLE_SECONDS)

	local takers: { Player }, golds: { number } = {}, {}
	if isPaid and PRIZE then
		local pot = RoundCore.GetTreasurePot(PRIZE, math.max(RoundService.Round, 1), #Players:GetPlayers())
		for player, amount in Shares.ByDamage(math.floor(pot * Tune.PAY_SHARE), crystal.Damage, crystal.Killer) do
			if amount <= 0 then continue end
			EconomyService.AddGold(player, amount, EEconomySources.Event)
			table.insert(takers, player)
			table.insert(golds, amount)
		end
	end
	ServerNetworkMissions.CrystalBroken.FireAll(crystal.Slot, crystal.At :: any, takers, golds, isLast, speed)
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- It comes: its body stands there, the players in the warning are hurt and the monsters round it thrown.
local function land(crystal: TCrystal, now: number)
	local round = math.max(RoundService.Round, 1)
	local healthScale = RoundCore.GetSummonHealthScale(round, #Players:GetPlayers())
	-- Not an if-expression: one keeps only the first of Spawn's two results.
	local instanceId, entity = nil, nil
	if RoundService.MakeRoom(1) then
		instanceId, entity = EnemiesService.Spawn(EEnemiesIds.GiantCrystal, crystal.At, healthScale, 1, 1)
	end
	-- No room even from the crowd (a console horde at the cap): it comes again in a moment.
	if not instanceId or not entity then
		crystal.IsFalling = false
		crystal.FallsAt = now + 1
		crystal.LandsAt = crystal.FallsAt + Tune.FALL_SECONDS
		return
	end

	EnemyWorld:add(entity, Tags.Cursed)
	EnemyWorld:add(entity, Tags.Rooted)
	EnemiesService.ShowBodyToEveryone(instanceId)
	crystal.Nodes = Foot.Wall(crystal.At, Tune.FOOT_RADIUS)
	crystal.Entity = entity
	crystal.InstanceId = instanceId
	crystal.Health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
	crystal.MaxHealth = EnemyWorld:get(entity, Components.MaxHealth) or crystal.Health
	crystal.RaiseAt = now + Tune.FIRST_RAISE_SECONDS
	ServerNetworkMissions.CrystalLanded.FireAll(
		crystal.Slot,
		instanceId,
		crystal.At :: any,
		crystal.MaxHealth,
		1,
		false
	)

	local _, damageScale = RoundCore.GetScales(round)
	local radiusSq = Tune.LAND_RADIUS * Tune.LAND_RADIUS
	for characterEntity, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - crystal.At.x, feet.Z - crystal.At.z
		if dx * dx + dz * dz > radiusSq or math.abs(feet.Y - crystal.At.y) > Tune.LAND_HEIGHT then continue end
		CharacterService.Damage(characterEntity, Tune.LAND_DAMAGE * damageScale, nil)
	end

	-- Itself is rooted: Throw and Push pass it by.
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(crystal.At.x, crystal.At.z, Tune.THROW_STUDS, collectBody)
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, Tune.THROW_UP)
	local one = table.create(1)
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - crystal.At
		one[1] = enemyEntity
		EnemyMovementService.Push(one, Vector3.new(away.x, 0, away.z), Tune.THROW_PUSH, true)
	end
	table.clear(reusableBodies)
end

-- A floor round it to raise one on, at its own level. nil when none is found.
local function pickRaise(crystal: TCrystal): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	for _ = 1, Tune.RAISE_TRIES do
		local angle = random:NextNumber(0, 2 * math.pi)
		local radius = random:NextNumber(Tune.RAISE_MIN_STUDS, Tune.RAISE_MAX_STUDS)
		local x = crystal.At.x + math.cos(angle) * radius
		local z = crystal.At.z + math.sin(angle) * radius
		local node = ArenaCore.NodeAt(nav, x, crystal.At.y + Tune.RAISE_STEP, z, 0)
		-- Walled: an event's body, or the upgrade pod's dome.
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
		local y = ArenaCore.NodeHeight(nav, node)
		if math.abs(y - crystal.At.y) <= Tune.RAISE_STEP then return vector.create(x, y, z) end
	end

	return nil
end

-- A boss up or a rest owed or open: it raises nothing (a rest comes whether the mission is done or not).
local function isEasedOff(): boolean
	return RoundService.IsBossTime() or RoundService.IsRestTime()
end

-- One raise: a few of the wave's monsters come up round it, a little tougher than the wave's, while it has room.
local function raise(crystal: TCrystal, now: number)
	crystal.RaiseAt = now + Tune.RAISE_SECONDS
	if isEasedOff() then return end
	local extra = math.max(#Players:GetPlayers() - 1, 0)
	local alive = 0
	for _ in crystal.Brood do
		alive += 1
	end
	local wanted = math.min(
		Tune.RAISE_COUNT + Tune.RAISE_PER_PLAYER * extra,
		Tune.MOST_ALIVE + Tune.MOST_PER_PLAYER * extra - alive
	)
	if wanted <= 0 then return end

	local round = math.max(RoundService.Round, 1)
	local weight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
	RoundService.MakeRoom(wanted)
	local spots: { vector } = {}
	for _ = 1, wanted do
		if not EnemiesService.HasRoom() then break end
		local enemyData = EnemiesService.Room(RoundCore.Draw(reusablePool, weight, random:NextNumber()), reusablePool)
		local at = pickRaise(crystal)
		if not enemyData or not at then continue end
		local instanceId, entity = EnemiesService.Spawn(
			enemyData.Id,
			at,
			healthScale * Tune.RAISED_HEALTH,
			damageScale * Tune.RAISED_DAMAGE,
			speedScale
		)
		if not instanceId or not entity then break end
		EnemyWorld:add(entity, Tags.Cursed)
		crystal.Brood[entity] = true
		table.insert(spots, at)
	end
	if #spots > 0 then ServerNetworkMissions.CrystalRaised.FireAll(crystal.Slot, spots :: any) end
end

local function stepCrystal(crystal: TCrystal, now: number, isHealthDue: boolean)
	local entity = crystal.Entity
	if not entity then
		if not crystal.IsFalling then
			if now < crystal.FallsAt then return end
			crystal.IsFalling = true
			local left = crystal.LandsAt - now
			ServerNetworkMissions.CrystalFalling.FireAll(crystal.Slot, crystal.At :: any, Tune.LAND_RADIUS, left)
		elseif now >= crystal.LandsAt then
			land(crystal, now)
		end
		return
	end

	-- Rooted, but a crowd's press could still nudge it: it stands where it came (its height is the movement update's).
	local position = EnemyWorld:get(entity, Components.Position)
	if position and (position.x ~= crystal.At.x or position.z ~= crystal.At.z) then
		EnemyWorld:set(entity, Components.Position, vector.create(crystal.At.x, position.y, crystal.At.z))
		EnemyWorld:set(entity, Components.Velocity, vector.zero)
	end
	if now >= crystal.RaiseAt then raise(crystal, now) end
	if not isHealthDue or not crystal.IsDirty then return end
	crystal.IsDirty = false
	local share = math.clamp(crystal.Health / math.max(crystal.MaxHealth, 1), 0, 1)
	ServerNetworkMissions.CrystalHealth.FireAll(crystal.Slot, share)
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

-- Lets pair `index` come. Returns whether it did: not with one standing, nobody standing, or no two floors far enough
-- apart.
function Crystals.Start(index: number): (boolean, string?)
	if next(standing) ~= nil then return false, "a pair of crystals is standing." end
	local first, second = pickPair()
	if not first or not second then return false, "no room was found for two crystals." end

	local now = TimeCore.GameClock
	local slot = (index - 1) * Tune.PAIR + 1
	-- A pair cleared under its players (the console's `wave`) comes again whole.
	broken = slot - 1
	standing[slot] = newCrystal(slot, first, now)
	standing[slot + 1] = newCrystal(slot + 1, second, now + Tune.SECOND_AFTER)
	mapRoom.Hold(holdKey(slot), first, Tune.HOLD_STUDS)
	mapRoom.Hold(holdKey(slot + 1), second, Tune.HOLD_STUDS)
	return true
end

function Crystals.IsOn(): boolean
	return next(standing) ~= nil
end

function Crystals.Settles(): number
	return settlesAt
end

function Crystals.SendState(player: Player)
	local now = TimeCore.GameClock
	for _, crystal in standing do
		if crystal.Entity then
			EnemiesService.ShowBodyToEveryone(crystal.InstanceId)
			ServerNetworkMissions.CrystalLanded.Fire(
				player,
				crystal.Slot,
				crystal.InstanceId,
				crystal.At :: any,
				crystal.MaxHealth,
				math.clamp(crystal.Health / math.max(crystal.MaxHealth, 1), 0, 1),
				true
			)
		elseif crystal.IsFalling then
			local left = math.max(crystal.LandsAt - now, 0)
			ServerNetworkMissions.CrystalFalling.Fire(player, crystal.Slot, crystal.At :: any, Tune.LAND_RADIUS, left)
		end
	end
end

function Crystals.Step(now: number, dt: number)
	stepDoomed(now)
	stepPits(now)
	if next(standing) == nil then return end
	healthAccumulator += dt
	local isHealthDue = healthAccumulator >= Tune.HEALTH_SECONDS
	if isHealthDue then healthAccumulator = 0 end
	for _, crystal in standing do
		stepCrystal(crystal, now, isHealthDue)
	end
end

-- The console's end of it: the pair counts as broken, and pays nobody.
function Crystals.Sink()
	local now = TimeCore.GameClock
	for _, crystal in table.clone(standing) do
		local entity = crystal.Entity
		crystal.Entity = nil
		breakOne(crystal, now, false)
		if entity and EnemyWorld:contains(entity) then EnemiesService.Remove(entity, true) end
	end
end

function Crystals.Reset()
	for _, crystal in table.clone(standing) do
		local entity = crystal.Entity
		crystal.Entity = nil
		drop(crystal)
		if entity and EnemyWorld:contains(entity) then EnemiesService.Remove(entity, true) end
	end
	for _, pit in pits do
		Foot.Free(pit.Nodes)
	end
	table.clear(pits)
	table.clear(doomed)
	broken = 0
	settlesAt = 0
end

local function crystalOf(enemyEntity: jecs.Entity<any>): TCrystal?
	for _, crystal in standing do
		if crystal.Entity == enemyEntity then return crystal end
	end
	return nil
end

-- A blow on one: counted to the player who dealt it. The breaking blow takes what health it had left, and its player
-- is who broke it.
EnemiesService.OnEventHit:Connect(
	function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, isKilled: boolean)
		local crystal = crystalOf(enemyEntity)
		if not crystal then return end
		local player = Shares.PlayerOf(inflictorEntity)
		local left = if isKilled then 0 else EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0
		local dealt = crystal.Health - left
		crystal.Health = left
		crystal.IsDirty = true
		if player and dealt > 0 then crystal.Damage[player] = (crystal.Damage[player] or 0) + dealt end
		if isKilled then
			crystal.Killer = player
			crystal.KillerEntity = inflictorEntity
		end
	end
)

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	doomed[enemyEntity] = nil
	for _, crystal in standing do
		if crystal.Brood[enemyEntity] then
			crystal.Brood[enemyEntity] = nil
			return
		end
	end
	local crystal = crystalOf(enemyEntity)
	if not crystal then return end
	crystal.Entity = nil
	-- Taken out without a blow while it stood: the run cleared every body, and its mission goes with it.
	if not isKilled then
		drop(crystal)
		return
	end
	breakOne(crystal, TimeCore.GameClock, true)
end)

return Crystals
