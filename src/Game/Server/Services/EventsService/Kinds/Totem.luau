-- The Cursed Totem (PlanEvents.md section 6): a totem warned on the floor falls out of the sky near the party, lands in
-- a crater (hurting whoever stood in the warning, throwing the monsters round it), and raises a few of the wave's
-- monsters round itself every few seconds, stronger than the wave's, until it is broken or its time is up (a boss
-- due waits for it). The totem and everything it raises pay nothing (Tags.Cursed: no Gold, no ultimate charge, no kill counted), so
-- it can never be farmed; breaking it ends the curse, pays its prize once (the Gold Zombie's jackpot split by the
-- damage each player dealt it, until chests come: PlanEvents.md section 12) and its monsters crumble with it, nearest
-- first. One event at a time: EventsService (init) schedules it and steps it, and it never runs with a boss (it takes
-- the boss's bar).
-- Every body it adds comes out of the cap, taken from the crowd at it (RoundService.MakeRoom), and counts toward no
-- wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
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
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEvents = Network.Server.Events

local ALL_ENEMIES = DataCore.Enemies.All
-- Its prize is the Gold Zombie's jackpot for the same wave and party (RoundCore.GetTreasurePot), so an event pays the
-- same whichever kind comes (Balance.md section 9).
local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local PRIZE = if GOLD_ZOMBIE then GOLD_ZOMBIE.Treasure else nil
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- The first wave it can come on: the Heavy and the Slammer are in the draw by then, and the Double Barrel is held.
	FIRST_ROUND = 6,
	-- It lands this far from a random standing player (on floor that leads to them), and never nearer any player than
	-- CLEAR_STUDS: tried this many times.
	SPAWN_MIN_STUDS = 22,
	SPAWN_MAX_STUDS = 34,
	CLEAR_STUDS = 15,
	SPAWN_TRIES = 30,
	-- The room it needs clear of the map's parts (mapRoom), ROOM_LIFT over its floor: its body (CursedTotem's, 5.25
	-- across and 18 tall) and a step round it.
	ROOM = Vector3.new(8, 18, 8),
	ROOM_LIFT = 1,
	-- Under a rock roof, the hole it asks to leave in it (boreHoles' Pod): rock of one height right across it, looked for first.
	ROOF = table.freeze({ Mouth = 5.4, Corner = 7.6 }),
	-- Game seconds from the floor's warning to the landing: the warning is the hitbox (TelegraphCore's rule), and a
	-- player walking out of it is out of the blow.
	FALL_SECONDS = 2.4,
	-- Its landing hurts a standing player within this flat radius and this far above or below it, for this much times
	-- the wave's damage scale (about a Heavy's fist), and throws the monsters within THROW_STUDS out and up.
	LAND_RADIUS = 11,
	LAND_HEIGHT = 6,
	LAND_DAMAGE = 24,
	THROW_STUDS = 18,
	THROW_PUSH = 11,
	THROW_UP = 26,
	-- Its raises: the first this long after it lands, then one every RAISE_SECONDS, each RAISE_COUNT bodies and one
	-- more per extra player, while it has fewer than MOST_ALIVE (and MOST_PER_PLAYER more per extra player) standing.
	FIRST_RAISE_SECONDS = 2.2,
	RAISE_SECONDS = 4.5,
	RAISE_COUNT = 2,
	RAISE_PER_PLAYER = 1,
	MOST_ALIVE = 6,
	MOST_PER_PLAYER = 2,
	-- Where they come up: on the floor this far round it (inside its magic circle, totemFx's CIRCLE_OUTER), at its own
	-- height give or take RAISE_STEP.
	RAISE_MIN_STUDS = 7,
	RAISE_MAX_STUDS = 13,
	RAISE_STEP = 3,
	RAISE_TRIES = 8,
	-- What the curse makes of the wave's monster: this many times the wave's health, damage and speed.
	CURSE_HEALTH = 1.6,
	CURSE_DAMAGE = 1.4,
	CURSE_SPEED = 1.15,
	-- Game seconds it stands before it sinks back into the floor, curse and all.
	LIFE_SECONDS = 60,
	-- Its monsters crumble over this many seconds once it is over, nearest first, whatever their count.
	CRUMBLE_SECONDS = 0.3,
	-- The damage share is sent at most this often while blows land (the boss bar's rate).
	SHARES_SECONDS = 0.1,
	-- Its foot on the nav grid, a wall every field routes round: its model's foot (4 x 4 grown 1.5 times, Models.md 76),
	-- as a circle since its model turns to each client.
	FOOT_RADIUS = 3,
})

-- What `TotemRaised` and `TotemLanded` say for "no raise coming" (full until one of its monsters goes), and the bodies
-- of a `TotemRaised` that only moves its next raise.
local HOLDING = -1
local NO_BODIES: { number } = table.freeze({})

local Totem = {}

-- Its place among the run's events (Types.TEventKind): never twice in a row by its group.
Totem.Name = "Totem"
Totem.Group = "Totem"
Totem.FirstRound = Tune.FIRST_ROUND
Totem.Events = table.freeze({ EEventsIds.CursedTotem })

-- How it ended (Events.TotemEnded).
local EOutcome = table.freeze({
	Broken = 0,
	Sank = 1,
	Gone = 2,
})

-- Game seconds its end's show plays once it is over, for Settles (its prize's coins flown in, or it sunk). Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Broken] = 2.5,
	[EOutcome.Sank] = 1.6,
})

type TTotem = {
	-- Where it lands (its feet), and the game clock it lands at.
	At: vector,
	LandsAt: number,
	-- Its body once down (nil while it falls), its instance id (0 while it falls), its health after the last blow
	-- counted and its max.
	Entity: jecs.Entity<any>?,
	InstanceId: number,
	Health: number,
	MaxHealth: number,
	-- The health each player took off it, and who broke it (nil till then, or nobody's blow).
	Damage: { [Player]: number },
	Killer: Player?,
	-- Its prize for the party (set as it lands), paid when it breaks.
	Pot: number,
	-- Game clock: its next raise (math.huge while it is held full), and when it sinks.
	RaiseAt: number,
	SinksAt: number,
	-- What it has raised and is still standing.
	Brood: { [jecs.Entity<any>]: number },
	-- The nav nodes its foot walls off while it stands (none while it falls).
	Nodes: { number },
	-- Told of each player it paid as it broke (EventsService's index count).
	Complete: (player: Player) -> (),
}

local active: TTotem? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
-- Its monsters still to crumble once it is over: each body and the game clock it goes at.
local crumbling: { [jecs.Entity<any>]: number } = {}
local random = Random.new()
local reusablePool: { TData.TEnemy } = {}
local reusableIds: { number } = {}
local reusableBodies: { jecs.Entity<any> } = {}
local isSharesDirty = false
local sharesAccumulator = 0

function Totem.Running(): number?
	return if active then EEventsIds.CursedTotem else nil
end

function Totem.Settles(): number
	return settlesAt
end

-- A floor for it to land on: SPAWN_MIN to SPAWN_MAX studs from a random standing player, CLEAR_STUDS from every one,
-- with room on the map.
local function pickLanding(): vector?
	local uneven: vector? = nil
	for _ = 1, Tune.SPAWN_TRIES do
		local at = RoundService.PickSpawnPosition(Tune.SPAWN_MIN_STUDS, Tune.SPAWN_MAX_STUDS)
		if not at then return nil end
		local isClear = true
		for _, root in CharactersQuery do
			local feet = root.Position
			local dx, dz = feet.X - at.x, feet.Z - at.z
			if dx * dx + dz * dz < Tune.CLEAR_STUDS * Tune.CLEAR_STUDS then
				isClear = false
				break
			end
		end
		if not isClear or not mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT) then continue end
		if roofSites.IsEvenOver(at, Tune.ROOF) then return at end
		uneven = uneven or at
	end

	return uneven
end

-- Lets it fall now, to land near the party. Returns whether it did: not with one running, with nobody standing or no
-- floor found.
-- `complete` is told of each player its break pays: they completed it.
function Totem.Start(complete: (player: Player) -> ()): boolean
	if active then return false end
	local at = pickLanding()
	if not at then return false end

	local now = TimeCore.GameClock
	active = {
		At = at,
		LandsAt = now + Tune.FALL_SECONDS,
		Entity = nil,
		InstanceId = 0,
		Health = 0,
		MaxHealth = 0,
		Damage = {},
		Killer = nil,
		Pot = 0,
		RaiseAt = math.huge,
		SinksAt = math.huge,
		Brood = {},
		Nodes = {},
		Complete = complete,
	}
	mapRoom.Hold(Totem.Name, at, Tune.LAND_RADIUS)
	ServerNetworkEvents.TotemFalling.FireAll(at :: any, Tune.LAND_RADIUS, Tune.FALL_SECONDS)
	return true
end

-- What `player` has of its prize so far: its pot by `share` (of its health they took; the break's split pays at least
-- that), or once it is broken, `paid`'s.
local function cutOf(totem: TTotem, player: Player, share: number, paid: { [Player]: number }?): number
	if paid then return paid[player] or 0 end
	return math.floor(totem.Pot * share)
end

-- The bar's damage share, to each player: its health left, the two who have taken the most off it (UserId, share,
-- cut) and their own cut; with `paid` (its break's split), the last one, as paid.
local function sendShares(totem: TTotem, paid: { [Player]: number }?)
	local first, second = Shares.Top(totem.Damage)
	local health = if totem.MaxHealth > 0 then math.clamp(totem.Health / totem.MaxHealth, 0, 1) else 0
	local firstShare = Shares.Of(totem.Damage, totem.MaxHealth, first)
	local secondShare = Shares.Of(totem.Damage, totem.MaxHealth, second)
	local firstCut = if first then cutOf(totem, first, firstShare, paid) else 0
	local secondCut = if second then cutOf(totem, second, secondShare, paid) else 0
	for _, player in Players:GetPlayers() do
		ServerNetworkEvents.TotemShares.Fire(
			player,
			totem.InstanceId,
			health,
			if first then first.UserId else 0,
			firstShare,
			firstCut,
			if second then second.UserId else 0,
			secondShare,
			secondCut,
			cutOf(totem, player, Shares.Of(totem.Damage, totem.MaxHealth, player), paid)
		)
	end
end

-- Its living monsters' ids, into reusableIds. Returns how many.
local function broodIds(totem: TTotem): number
	table.clear(reusableIds)
	local count = 0
	for _, instanceId in totem.Brood do
		count += 1
		reusableIds[count] = instanceId
	end
	return count
end

-- Game seconds before its next raise as clients are told it: HOLDING while it has no room to raise, so no client
-- draws a charge, a breath or a cue toward a raise that will not come.
local function raiseInOf(totem: TTotem, now: number): number
	if totem.RaiseAt == math.huge then return HOLDING end
	return math.max(totem.RaiseAt - now, 0)
end

-- Catches a player who came into the run up on it: falling, or standing with its monsters (each shown to them).
function Totem.SendState(player: Player)
	local totem = active
	if not totem then return end
	local now = TimeCore.GameClock
	local entity = totem.Entity
	if not entity then
		local left = math.max(totem.LandsAt - now, 0)
		ServerNetworkEvents.TotemFalling.Fire(player, totem.At :: any, Tune.LAND_RADIUS, left)
		return
	end

	EnemiesService.ShowBodyToEveryone(totem.InstanceId)
	for _, instanceId in totem.Brood do
		EnemiesService.ShowBodyToEveryone(instanceId)
	end
	local raiseIn = raiseInOf(totem, now)
	ServerNetworkEvents.TotemLanded.Fire(
		player,
		totem.InstanceId,
		totem.At :: any,
		raiseIn,
		math.max(totem.SinksAt - now, 0)
	)
	if broodIds(totem) > 0 then ServerNetworkEvents.TotemRaised.Fire(player, totem.InstanceId, reusableIds, raiseIn) end
	isSharesDirty = true
end

local function collectBody(enemyEntity: jecs.Entity<any>)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- Down: its body stands where it fell, the players in the warning are hurt and the monsters round it thrown.
local function land(totem: TTotem, now: number)
	local enemyData = DataCore.Enemies.ById[EEnemiesIds.CursedTotem]
	local round = math.max(RoundService.Round, 1)
	local healthScale = RoundCore.GetSummonHealthScale(round, #Players:GetPlayers())
	-- Not an if-expression: one keeps only the first of Spawn's two results.
	local instanceId, entity = nil, nil
	if enemyData and RoundService.MakeRoom(1) then
		instanceId, entity = EnemiesService.Spawn(enemyData.Id, totem.At, healthScale, 1, 1)
	end
	-- No room even from the crowd (no wave body alive at the cap: a console horde) or no data: it breaks up on the
	-- floor with nothing raised.
	if not instanceId or not entity then
		active = nil
		mapRoom.Free(Totem.Name)
		ServerNetworkEvents.TotemEnded.FireAll(0, EOutcome.Sank, totem.At :: any, 0)
		return
	end

	EnemyWorld:add(entity, Tags.Cursed)
	EnemyWorld:add(entity, Tags.Rooted)
	EnemiesService.ShowBodyToEveryone(instanceId)
	-- A wall to every field, so the crowd walks round it instead of into it (the landing throws out who stands there).
	totem.Nodes = Foot.Wall(totem.At, Tune.FOOT_RADIUS)
	totem.Entity = entity
	totem.InstanceId = instanceId
	totem.Health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
	totem.MaxHealth = EnemyWorld:get(entity, Components.MaxHealth) or totem.Health
	totem.RaiseAt = now + Tune.FIRST_RAISE_SECONDS
	totem.SinksAt = now + Tune.LIFE_SECONDS
	totem.Pot = if PRIZE then RoundCore.GetTreasurePot(PRIZE, round, #Players:GetPlayers()) else 0
	ServerNetworkEvents.TotemLanded.FireAll(instanceId, totem.At :: any, Tune.FIRST_RAISE_SECONDS, Tune.LIFE_SECONDS)
	isSharesDirty = true

	-- The blow: whoever stood in the warning is hurt, with no enemy to finish them (a boss's claim needs one).
	local _, damageScale = RoundCore.GetScales(round)
	local damage = Tune.LAND_DAMAGE * damageScale
	local radiusSq = Tune.LAND_RADIUS * Tune.LAND_RADIUS
	for characterEntity, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - totem.At.x, feet.Z - totem.At.z
		if dx * dx + dz * dz > radiusSq or math.abs(feet.Y - totem.At.y) > Tune.LAND_HEIGHT then continue end
		CharacterService.Damage(characterEntity, damage, nil)
	end

	-- The monsters round it thrown out and up, each away from it (itself is rooted: Toss and Push pass it by).
	table.clear(reusableBodies)
	EnemiesSpatialHash:QueryRadius(totem.At.x, totem.At.z, Tune.THROW_STUDS, collectBody)
	if #reusableBodies == 0 then return end
	EnemyMovementService.Throw(reusableBodies, Tune.THROW_UP)
	local one = table.create(1)
	for _, enemyEntity in reusableBodies do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local away = position - totem.At
		one[1] = enemyEntity
		EnemyMovementService.Push(one, Vector3.new(away.x, 0, away.z), Tune.THROW_PUSH, true)
	end
	table.clear(reusableBodies)
end

-- A floor round it to raise one on: its own level, on the nav grid. nil when none is found.
local function pickRaise(totem: TTotem): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	for _ = 1, Tune.RAISE_TRIES do
		local angle = random:NextNumber(0, 2 * math.pi)
		local radius = random:NextNumber(Tune.RAISE_MIN_STUDS, Tune.RAISE_MAX_STUDS)
		local x = totem.At.x + math.cos(angle) * radius
		local z = totem.At.z + math.sin(angle) * radius
		local node = ArenaCore.NodeAt(nav, x, totem.At.y + Tune.RAISE_STEP, z, 0)
		if node == ArenaCore.NO_NODE then continue end
		local y = ArenaCore.NodeHeight(nav, node)
		if math.abs(y - totem.At.y) <= Tune.RAISE_STEP then return vector.create(x, y, z) end
	end

	return nil
end

-- How many more of its monsters may stand now.
local function roomOf(totem: TTotem): number
	local players = #Players:GetPlayers()
	local alive = 0
	for _ in totem.Brood do
		alive += 1
	end
	return Tune.MOST_ALIVE + Tune.MOST_PER_PLAYER * math.max(players - 1, 0) - alive
end

-- Its next raise a whole RAISE_SECONDS off, or held (math.huge) with no room for one: every client told, `ids` the
-- bodies this raise brought (empty for none: then they only take the new time).
local function schedule(totem: TTotem, now: number, ids: { number })
	totem.RaiseAt = if roomOf(totem) > 0 then now + Tune.RAISE_SECONDS else math.huge
	ServerNetworkEvents.TotemRaised.FireAll(totem.InstanceId, ids, raiseInOf(totem, now))
end

-- One raise: a few of the wave's monsters come up round it, stronger than the wave's, glowing in its curse. Scheduled
-- only with room for them (`schedule`), so a client's breath before it is never for nothing.
local function raise(totem: TTotem, now: number)
	local players = #Players:GetPlayers()
	local wanted = math.min(Tune.RAISE_COUNT + Tune.RAISE_PER_PLAYER * math.max(players - 1, 0), roomOf(totem))

	local round = math.max(RoundService.Round, 1)
	local weight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
	table.clear(reusableIds)
	RoundService.MakeRoom(wanted)
	local count = 0
	for _ = 1, wanted do
		if not EnemiesService.HasRoom() then break end
		local enemyData = RoundCore.Draw(reusablePool, weight, random:NextNumber())
		local at = pickRaise(totem)
		if not enemyData or not at then continue end
		local instanceId, entity = EnemiesService.Spawn(
			enemyData.Id,
			at,
			healthScale * Tune.CURSE_HEALTH,
			damageScale * Tune.CURSE_DAMAGE,
			speedScale * Tune.CURSE_SPEED
		)
		if not instanceId or not entity then break end
		EnemyWorld:add(entity, Tags.Cursed)
		EnemiesService.ShowBodyToEveryone(instanceId)
		totem.Brood[entity] = instanceId
		count += 1
		reusableIds[count] = instanceId
	end

	-- Even with nothing come up (the run's cap, no floor round it), the clients take the new time.
	schedule(totem, now, reusableIds)
end

-- It is over: its monsters crumble from where it stood outward, nearest first, over CRUMBLE_SECONDS.
local function crumble(totem: TTotem, now: number)
	local farthest = 0
	for entity in totem.Brood do
		local position = EnemyWorld:get(entity, Components.Position)
		if position then farthest = math.max(farthest, vector.magnitude(position - totem.At)) end
	end

	for entity in totem.Brood do
		local position = EnemyWorld:get(entity, Components.Position)
		local share = if position and farthest > 0 then vector.magnitude(position - totem.At) / farthest else 0
		crumbling[entity] = now + Tune.CRUMBLE_SECONDS * share
	end
	table.clear(totem.Brood)
end

-- Ends it now, as `outcome` says, telling everybody (each what it paid them, `paid` its break's split): a body still
-- standing is taken out (sunk), its monsters crumble.
local function finish(totem: TTotem, outcome: number, now: number, paid: { [Player]: number }?)
	active = nil
	mapRoom.Free(Totem.Name)
	settlesAt = now + (SETTLE_SECONDS[outcome] or 0)
	crumble(totem, now)
	Foot.Free(totem.Nodes)
	for _, player in Players:GetPlayers() do
		local amount = if paid then paid[player] or 0 else 0
		ServerNetworkEvents.TotemEnded.Fire(player, totem.InstanceId, outcome, totem.At :: any, amount)
	end
	local entity = totem.Entity
	if entity and EnemyWorld:contains(entity) then EnemiesService.Remove(entity, true) end
end

-- Sinks it now, curse and all (the console's `event clear`).
function Totem.Sink()
	local totem = active
	if totem then finish(totem, EOutcome.Sank, TimeCore.GameClock) end
end

-- The run ended: everything of it is gone at once.
function Totem.Stop()
	local totem = active
	if totem then finish(totem, EOutcome.Gone, TimeCore.GameClock) end
	settlesAt = 0
	table.clear(crumbling)
end

-- Its monsters whose turn to crumble has come: blown apart by nobody, so they pay nothing either way.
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
function Totem.Step(now: number, dt: number)
	stepCrumbling(now)
	local totem = active
	if not totem then return end

	local entity = totem.Entity
	if not entity then
		if now >= totem.LandsAt then land(totem, now) end
		return
	end

	-- Rooted, but a crowd's press or a player's body could still nudge it: it stands where it fell (its height is the
	-- movement update's, which stands it on its floor).
	local position = EnemyWorld:get(entity, Components.Position)
	if position and (position.x ~= totem.At.x or position.z ~= totem.At.z) then
		EnemyWorld:set(entity, Components.Position, vector.create(totem.At.x, position.y, totem.At.z))
		EnemyWorld:set(entity, Components.Velocity, vector.zero)
	end

	if now >= totem.SinksAt then
		finish(totem, EOutcome.Sank, now)
		return
	end
	if now >= totem.RaiseAt then
		raise(totem, now)
	elseif totem.RaiseAt == math.huge and roomOf(totem) > 0 then
		-- Held full until one of its monsters went: a whole charge toward the next raise from now.
		schedule(totem, now, NO_BODIES)
	end

	sharesAccumulator += dt
	if isSharesDirty and sharesAccumulator >= Tune.SHARES_SECONDS then
		sharesAccumulator = 0
		isSharesDirty = false
		sendShares(totem)
	end
end

-- A blow on it: counted to the player who dealt it, for its bar and its prize. The breaking blow takes what health it
-- had left, and its player is who broke it.
EnemiesService.OnEventHit:Connect(
	function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, isKilled: boolean)
		local totem = active
		if not totem or totem.Entity ~= enemyEntity then return end
		local player = Shares.PlayerOf(inflictorEntity)
		if isKilled then
			totem.Killer = player
			if player and totem.Health > 0 then totem.Damage[player] = (totem.Damage[player] or 0) + totem.Health end
			return
		end

		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		if not health then return end
		local dealt = totem.Health - health
		totem.Health = health
		if player and dealt > 0 then totem.Damage[player] = (totem.Damage[player] or 0) + dealt end
		isSharesDirty = true
	end
)

-- Its body going: broken by a blow, or taken out (sunk, or the run cleared). One of its monsters going is one fewer.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	crumbling[enemyEntity] = nil
	local totem = active
	if not totem then return end
	if totem.Brood[enemyEntity] then
		totem.Brood[enemyEntity] = nil
		return
	end
	if totem.Entity ~= enemyEntity then return end

	totem.Entity = nil
	totem.Health = 0
	-- Taken out without a blow while it stood: the run cleared every body.
	if not isKilled then
		finish(totem, EOutcome.Gone, TimeCore.GameClock)
		return
	end

	-- Broken: its prize split by the damage dealt it and paid, once.
	local paid = Shares.ByDamage(totem.Pot, totem.Damage, totem.Killer)
	for player, amount in paid do
		if amount <= 0 then continue end
		EconomyService.AddGold(player, amount, EEconomySources.Event)
		totem.Complete(player)
	end
	sendShares(totem, paid)
	finish(totem, EOutcome.Broken, TimeCore.GameClock, paid)
end)

return Totem
