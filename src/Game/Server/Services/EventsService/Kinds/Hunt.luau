-- The treasure hunt (PlanEvents.md section 6): dirt mounds rise one by one scattered over the whole map (every floor a
-- player can walk to), more for a bigger party, and under one a player a Wooden Chest is buried: they have to go and
-- look. A mound is dug by shooting it, only from near (TEnemy.HitReach: a player farther is told so), a step a quarter
-- of its health, each step and its digging out throwing a few coins to the player whose blow made it; dug out, its
-- chest comes up and opens a moment later, its Gold and Gems split by the damage each player dealt that mound, and a
-- relic thrown out of it to one of its diggers (PlanRelics.md section 5: Common, rarely Rare). Every
-- chest found or its time up, the mounds still standing sink. A mound's kill pays no kill Gold
-- (Tags.Cursed). One event at a time: EventsService (init) schedules it and steps it, and it never runs with a boss.
-- Every mound comes out of the cap, taken from the crowd at it (RoundService.MakeRoom), and counts toward no wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local ChestsService = require(script.Parent.Parent.Parent.ChestsService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RelicsService = require(script.Parent.Parent.Parent.RelicsService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Foot = require(script.Parent.Parent.Parent.Parent.Utils.navFoot)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local Shares = require(script.Parent.Parent.Shares)
local Shockwave = require(script.Parent.Parent.Shockwave)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)

local ServerNetworkEvents = Network.Server.Events

local MOUND = DataCore.Enemies.ById[EEnemiesIds.DirtMound]
-- The hunt as a whole pays the Gold Zombie's jackpot for the same wave and party (RoundCore.GetTreasurePot), as every
-- event does (Balance.md section 9): COIN_SHARE of it in the coins its mounds throw as they are dug, the rest in its
-- chests, one player's part each; and GEMS_SHARE of a Gem Zombie's in Gems.
local GOLD_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- The first wave it can come on.
	FIRST_ROUND = 5,
	-- How many mounds: BASE and PER_PLAYER more for each player, at most MOST; a chest under one a player.
	MOUNDS_BASE = 3,
	MOUNDS_PER_PLAYER = 3,
	MOUNDS_MOST = 21,
	-- Where they rise: spread over the map, each the farthest from those already picked of up to CANDIDATES floors a
	-- player can walk to (best of a few at random: scattered, never a grid), at least SPACING from each other and CLEAR
	-- from every player, its floor level (within LEVEL) out to FOOTPRINT every way so no mound hangs off a ledge; each
	-- tried NODE_TRIES times. With fewer spots than one more than its chests, none comes. Off a nav grid (no arena), on a
	-- ring of NEAR_MIN to NEAR_MAX round a player.
	CANDIDATES = 12,
	NODE_TRIES = 60,
	SPACING = 16,
	CLEAR = 16,
	FOOTPRINT = 5.5,
	LEVEL = 0.6,
	NEAR_MIN = 16,
	NEAR_MAX = 60,
	-- One rises every RISE_EVERY game seconds, so a hunt builds up instead of landing all at once.
	RISE_EVERY = 0.4,
	-- Game seconds from the first mound to the end of the hunt (the user, 2026-12-11: 90 was too long).
	LIFE_SECONDS = 60,
	-- A mound is dug in this many steps of its health, the last one its kill.
	STEPS = 4,
	-- Its chest is told to clients from this step on (shown, its light on): half dug, never at the first blow-off (the
	-- user, 2026-12-10: the first step was "really fast").
	REVEAL_STAGE = 2,
	-- Game seconds from a chest's mound being dug out to its opening (its rise and shake: EventsController.Hunt).
	OPEN_SECONDS = 1.3,
	-- How far over its foot an open chest's mouth is (the Wooden Chest's heap, Models.md 77): its relic flies from there.
	CHEST_MOUTH = 3.5,
	GEMS_SHARE = 0.5,
	-- Each step of a mound and its digging out throw COINS_MIN to COINS_MAX coins (at random) to the player whose blow
	-- made it: a mound pays its digger all the way down, so nobody leaves one half dug (the user, 2026-12-10). The coins
	-- of the mounds a hunt is expected to dig pay COIN_SHARE of its jackpot, so the hunt pays what every event does.
	COINS_MIN = 1,
	COINS_MAX = 3,
	COIN_SHARE = 0.35,
	-- The room a mound needs clear of the map's parts (mapRoom), from just over its floor: no part of a wall or a crate
	-- inside it (a mound rose inside a thin wall in the second playtest).
	ROOM = Vector3.new(13, 5, 13),
	ROOM_LIFT = 0.4,
	-- Its foot on the nav grid, a wall every field routes round while it stands: DirtMound's base, 9 across.
	FOOT_RADIUS = 4.5,
	-- A chest bursting out of its mound throws the monsters round it out and lets them go dazed (Shockwave), so its
	-- finder has its opening to themselves (the user, 2026-12-12, as the Crystal Siege's burst does).
	CHEST_THROW = table.freeze({
		Reach = 16,
		Past = 4,
		Step = 3,
		Tries = 3,
		Up = 24,
		Seconds = 0.45,
		Daze = 0.35,
		DazeSeconds = 2.5,
	}),
	-- A player is told they stand too far from a mound at most this often a mound.
	TOO_FAR_SECONDS = 0.4,
})

local Hunt = {}

-- Its place among the run's events (Types.TEventKind): never twice in a row by its group (the hunt and the shower are one: both a walk out to dig at something).
Hunt.Name = "Hunt"
Hunt.Group = "Dig"
Hunt.FirstRound = Tune.FIRST_ROUND
Hunt.Events = table.freeze({ EEventsIds.TreasureHunt })

-- How it ended (Events.HuntEnded).
local EOutcome = table.freeze({
	AllFound = 0,
	TimeUp = 1,
	Gone = 2,
})

-- Game seconds its end's show plays once it is over, for Settles (the last chest opened stands its chestFx Hold and
-- sinks, its relic out; or the mounds sunk). Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.AllFound] = 4,
	[EOutcome.TimeUp] = 2,
})

type TMound = {
	Entity: jecs.Entity<any>,
	InstanceId: number,
	At: vector,
	HasChest: boolean,
	-- How far it is dug (0 to STEPS - 1), its health after the last blow counted and its max.
	Stage: number,
	Health: number,
	MaxHealth: number,
	-- The health each player took off it, and who dug it out (nil till then, or nobody's blow).
	Damage: { [Player]: number },
	Killer: Player?,
	-- The nav nodes its foot walls off.
	Nodes: { number },
}

-- A dug chest waiting to open: where, its mound's body, what it pays, the damage it is split by and its digger.
type TOpening = {
	InstanceId: number,
	At: vector,
	OpensAt: number,
	Damage: { [Player]: number },
	Killer: Player?,
}

type THunt = {
	-- The floors its mounds rise on, in order, and which of them have a chest; how many have risen so far.
	Spots: { vector },
	Chests: { [number]: true },
	Risen: number,
	ChestCount: number,
	Found: number,
	-- Mounds dug out, with a chest or not.
	Dug: number,
	-- A mound of it was cleared away with every other body (OnEnemyRemoving).
	IsCleared: boolean,
	-- Game clock: its next mound, and its end.
	RiseAt: number,
	EndsAt: number,
	-- What one chest pays, and one coin.
	Gold: number,
	Gems: number,
	CoinWorth: number,
	Mounds: { [jecs.Entity<any>]: TMound },
	Openings: { TOpening },
	-- What its chests paid each player, and who has had a relic out of one.
	PaidGold: { [Player]: number },
	PaidGems: { [Player]: number },
	HasRelic: { [Player]: true },
	-- When each player was last told they stand too far, by mound.
	ToldAt: { [Player]: { [number]: number } },
	-- Told of each player its chests paid as it ends in the run (EventsService's index count).
	Complete: (player: Player) -> (),
}

local active: THunt? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
local random = Random.new()
-- The monsters a chest's burst is throwing out, and since when (game clock).
local flung: { Shockwave.TFlung } = {}
local flungAt = 0
-- Round a mound's middle, where its floor must be level (FOOTPRINT out, eight ways).
local FOOTPRINT: { vector } = table.create(8)
for i = 0, 7 do
	local angle = i * math.pi / 4
	FOOTPRINT[i + 1] = vector.create(math.cos(angle) * Tune.FOOTPRINT, 0, math.sin(angle) * Tune.FOOTPRINT)
end
local SPACING_SQUARED = Tune.SPACING * Tune.SPACING
local CLEAR_SQUARED = Tune.CLEAR * Tune.CLEAR
local reusableTakers: { Player } = {}
local reusableGold: { number } = {}
local reusableGems: { number } = {}

function Hunt.Running(): number?
	return if active then EEventsIds.TreasureHunt else nil
end

function Hunt.Settles(): number
	return settlesAt
end

-- How close `at` comes to `spots` and to the players, flat and squared: math.huge with none.
local function nearestTo(at: vector, spots: { vector }): (number, number)
	local nearestSpot = math.huge
	for _, spot in spots do
		local dx, dz = spot.x - at.x, spot.z - at.z
		nearestSpot = math.min(nearestSpot, dx * dx + dz * dz)
	end
	local nearestPlayer = math.huge
	for _, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - at.x, feet.Z - at.z
		nearestPlayer = math.min(nearestPlayer, dx * dx + dz * dz)
	end

	return nearestSpot, nearestPlayer
end

-- The floor of `node` if a mound may stand on it: some player's field reaches it (never a roof or a ledge nothing
-- climbs to) and its floor runs level a mound's width round it. Its room is asked apart (mapRoom: a query of the map).
local function floorOf(nav: ArenaCore.TNavGrid, node: number): vector?
	local isReached = false
	for _, field in NavService.CharacterFields do
		if field.IsReady and buffer.readu32(field.Dist, node * 4) ~= NavService.INF then
			isReached = true
			break
		end
	end
	if not isReached then return nil end

	local x, z = ArenaCore.NodeXZ(nav, node)
	local y = ArenaCore.NodeHeight(nav, node)
	for _, offset in FOOTPRINT do
		local other = ArenaCore.NodeAt(nav, x + offset.x, y + Tune.LEVEL, z + offset.z, 0)
		if other == ArenaCore.NO_NODE or math.abs(ArenaCore.NodeHeight(nav, other) - y) > Tune.LEVEL then return nil end
	end

	return vector.create(x, y, z)
end

-- The next spot over the map: of up to CANDIDATES good floors drawn at random, the one farthest from the spots
-- already picked (best-candidate sampling: an even scatter with no pattern). Only a floor that would be the best is
-- asked for its room.
local function nextSpot(nav: ArenaCore.TNavGrid, spots: { vector }): vector?
	local best: vector? = nil
	local bestGap = -1
	local seen = 0
	for _ = 1, Tune.NODE_TRIES do
		local at = floorOf(nav, random:NextInteger(0, nav.NodeCount - 1))
		if not at then continue end
		local gap, toPlayer = nearestTo(at, spots)
		if gap < SPACING_SQUARED or toPlayer < CLEAR_SQUARED then continue end
		if gap > bestGap then
			if not mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT) then continue end
			best, bestGap = at, gap
		end
		seen += 1
		if seen >= Tune.CANDIDATES then break end
	end

	return best
end

-- Off a nav grid: on a ring round a random standing player.
local function nearSpot(spots: { vector }): vector?
	for _ = 1, Tune.CANDIDATES do
		local at = RoundService.PickSpawnPosition(Tune.NEAR_MIN, Tune.NEAR_MAX)
		if not at then return nil end
		local gap, toPlayer = nearestTo(at, spots)
		if gap >= SPACING_SQUARED and toPlayer >= CLEAR_SQUARED then return at end
	end

	return nil
end

-- Up to `count` floors for its mounds, scattered over the map apart from each other and the players.
local function pickSpots(count: number): { vector }
	local nav = ArenaCore.Nav
	local spots = table.create(count)
	local found = 0
	for _ = 1, count do
		local at = if nav and nav.NodeCount > 0 then nextSpot(nav, spots) else nearSpot(spots)
		if not at then break end
		found += 1
		spots[found] = at
	end

	return spots
end

-- Starts it now over the map. Returns whether it did: not with one running, with nobody standing or too little floor.
-- `complete` is told of each player its chests paid as it ends, unless the run ended with it: they completed it.
function Hunt.Start(complete: (player: Player) -> ()): boolean
	if active or not MOUND then return false end
	local players = math.max(#Players:GetPlayers(), 1)
	local wanted = math.min(Tune.MOUNDS_BASE + Tune.MOUNDS_PER_PLAYER * players, Tune.MOUNDS_MOST)
	local spots = pickSpots(wanted)
	local chestCount = math.min(players, #spots - 1)
	if chestCount < 1 then return false end

	-- Which spots hide a chest: a shuffled pick, so the first and last to rise are as likely as any.
	local order = table.create(#spots)
	for i = 1, #spots do
		order[i] = i
	end
	for i = #spots, 2, -1 do
		local j = random:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local chests: { [number]: true } = {}
	for i = 1, chestCount do
		chests[order[i]] = true
	end

	local round = math.max(RoundService.Round, 1)
	local goldPot = if GOLD_PRIZE and GOLD_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GOLD_PRIZE.Treasure, round, players)
		else 0
	local gemPot = if GEM_PRIZE and GEM_PRIZE.Treasure
		then RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, players)
		else 0
	-- The coins it is expected to throw: chestCount chests among #spots mounds at random are all found after
	-- chestCount * (#spots + 1) / (chestCount + 1) mounds dug on average, each throwing once a step (its last its
	-- digging out).
	local dug = chestCount * (#spots + 1) / (chestCount + 1)
	local coins = dug * Tune.STEPS * (Tune.COINS_MIN + Tune.COINS_MAX) / 2
	local now = TimeCore.GameClock
	active = {
		Spots = spots,
		Chests = chests,
		Risen = 0,
		ChestCount = chestCount,
		Found = 0,
		Dug = 0,
		IsCleared = false,
		RiseAt = now,
		EndsAt = now + Tune.LIFE_SECONDS,
		Gold = math.max(math.floor(goldPot * (1 - Tune.COIN_SHARE) / chestCount), 1),
		CoinWorth = math.max(math.floor(goldPot * Tune.COIN_SHARE / coins + 0.5), 1),
		Gems = math.max(math.floor(gemPot / chestCount * Tune.GEMS_SHARE), 1),
		Mounds = {},
		Openings = {},
		PaidGold = {},
		PaidGems = {},
		HasRelic = {},
		ToldAt = {},
		Complete = complete,
	}
	ServerNetworkEvents.HuntStarted.FireAll(Tune.LIFE_SECONDS, #spots, chestCount, 0, 0)
	return true
end

-- Catches a player who came into the run up on it: every mound standing, drawn risen.
function Hunt.SendState(player: Player)
	local hunt = active
	if not hunt then return end
	local left = math.max(hunt.EndsAt - TimeCore.GameClock, 0)
	ServerNetworkEvents.HuntStarted.Fire(player, left, #hunt.Spots, hunt.ChestCount, hunt.Found, hunt.Dug)
	for _, mound in hunt.Mounds do
		EnemiesService.ShowBodyToEveryone(mound.InstanceId)
		local isTold = mound.Stage >= Tune.REVEAL_STAGE and mound.HasChest
		ServerNetworkEvents.HuntMound.Fire(
			player,
			mound.InstanceId,
			mound.At :: any,
			mound.MaxHealth,
			mound.Stage,
			isTold,
			true
		)
	end
end

-- Moves the first spot still to rise that no monster stands on (walled in under it, one would be held there) up to be
-- the next, its chest with it. Returns whether there was one.
local function moveClearSpotUp(hunt: THunt): boolean
	local spots, chests = hunt.Spots, hunt.Chests
	local upcoming = hunt.Risen + 1
	for i = upcoming, #spots do
		if Foot.IsStoodOn(spots[i], Tune.FOOT_RADIUS) then continue end
		spots[upcoming], spots[i] = spots[i], spots[upcoming]
		chests[upcoming], chests[i] = chests[i], chests[upcoming]
		return true
	end

	return false
end

-- The next mound up out of the floor, if its time has come and there is room for it.
local function rise(hunt: THunt, now: number)
	if hunt.Risen >= #hunt.Spots or now < hunt.RiseAt or not MOUND then return end
	if not moveClearSpotUp(hunt) or not RoundService.MakeRoom(1) then return end
	hunt.RiseAt = now + Tune.RISE_EVERY
	hunt.Risen += 1
	local index = hunt.Risen
	local at = hunt.Spots[index]
	local healthScale = RoundCore.GetSummonHealthScale(math.max(RoundService.Round, 1), #Players:GetPlayers())
	local instanceId, entity = EnemiesService.Spawn(MOUND.Id, at, healthScale, 1, 1)
	if not instanceId or not entity then return end

	EnemyWorld:add(entity, Tags.Cursed)
	EnemyWorld:add(entity, Tags.Rooted)
	EnemiesService.ShowBodyToEveryone(instanceId)
	local health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
	local maxHealth = EnemyWorld:get(entity, Components.MaxHealth) or health
	hunt.Mounds[entity] = {
		Entity = entity,
		InstanceId = instanceId,
		At = at,
		HasChest = hunt.Chests[index] == true,
		Stage = 0,
		Health = health,
		MaxHealth = maxHealth,
		Damage = {},
		Killer = nil,
		-- A wall to every field, so the crowd walks round it instead of into it.
		Nodes = Foot.Wall(at, Tune.FOOT_RADIUS),
	}
	ServerNetworkEvents.HuntMound.FireAll(instanceId, at :: any, maxHealth, 0, false, false)
end

-- Who a chest's relic goes to: whoever dug its mound most of those with none from this hunt yet, else its top digger,
-- else its digger out. About one a player a hunt, and a strong player cannot take them all.
local function relicTaker(hunt: THunt, opening: TOpening): Player?
	local best: Player? = nil
	local bestDamage = 0
	for player, dealt in opening.Damage do
		if player.Parent == nil or hunt.HasRelic[player] or dealt <= bestDamage then continue end
		best, bestDamage = player, dealt
	end
	if best then return best end

	local top = Shares.Top(opening.Damage)
	return top or opening.Killer
end

local function pay(hunt: THunt, opening: TOpening)
	local gold = Shares.ByDamage(hunt.Gold, opening.Damage, opening.Killer)
	local gems = Shares.ByDamage(hunt.Gems, opening.Damage, opening.Killer)
	table.clear(reusableTakers)
	table.clear(reusableGold)
	table.clear(reusableGems)
	local count = 0
	for _, player in Players:GetPlayers() do
		local goldPaid = gold[player] or 0
		local gemsWanted = gems[player] or 0
		if goldPaid <= 0 and gemsWanted <= 0 then continue end
		EconomyService.AddGold(player, goldPaid, EEconomySources.Event)
		local gemsPaid = EconomyService.AddGameplayGems(player, gemsWanted, EEconomySources.Event)
		hunt.PaidGold[player] = (hunt.PaidGold[player] or 0) + goldPaid
		hunt.PaidGems[player] = (hunt.PaidGems[player] or 0) + gemsPaid
		count += 1
		reusableTakers[count] = player
		reusableGold[count] = math.min(goldPaid, 65535)
		reusableGems[count] = math.min(gemsPaid, 65535)
	end

	ServerNetworkEvents.HuntOpened.FireAll(
		opening.InstanceId,
		opening.At :: any,
		reusableTakers,
		reusableGold,
		reusableGems
	)

	local taker = relicTaker(hunt, opening)
	if not taker or not taker.Parent then return end
	hunt.HasRelic[taker] = true
	local at = opening.At
	local mouth = Vector3.new(at.x, at.y + Tune.CHEST_MOUTH, at.z)
	RelicsService.GrantRolled(taker, RelicsCore.HUNT_ODDS, RelicsCore.HOW.Found, mouth)
end

-- Ends it now, as `outcome` says, telling each player what its chests paid them: the mounds still standing sink (taken
-- out), and the chests already dug open and pay first.
local function finish(hunt: THunt, outcome: number)
	active = nil
	-- A chest opening as it ends stands and sinks as the last one found does.
	local shown = if #hunt.Openings > 0 and outcome ~= EOutcome.Gone then EOutcome.AllFound else outcome
	settlesAt = TimeCore.GameClock + (SETTLE_SECONDS[shown] or 0)
	for _, opening in hunt.Openings do
		pay(hunt, opening)
	end
	table.clear(hunt.Openings)

	local mounds = hunt.Mounds
	hunt.Mounds = {}
	for _, player in Players:GetPlayers() do
		local gold, gems = hunt.PaidGold[player] or 0, hunt.PaidGems[player] or 0
		ServerNetworkEvents.HuntEnded.Fire(player, outcome, math.min(gold, 65535), math.min(gems, 65535))
		if outcome ~= EOutcome.Gone and gold + gems > 0 then hunt.Complete(player) end
	end
	for entity, mound in mounds do
		Foot.Free(mound.Nodes)
		if EnemyWorld:contains(entity) then EnemiesService.Remove(entity, true) end
	end
end

-- Ends it now, its mounds sinking (the console's `event clear`).
function Hunt.Sink()
	local hunt = active
	if hunt then finish(hunt, EOutcome.TimeUp) end
end

-- The run ended: everything of it is gone at once (a chest already dug still pays).
function Hunt.Stop()
	local hunt = active
	if hunt then finish(hunt, EOutcome.Gone) end
	settlesAt = 0
	Shockwave.Step(flung, Tune.CHEST_THROW, 0, true)
end

-- Once a frame from EventsService's step, with the match's game clock.
function Hunt.Step(now: number)
	Shockwave.Step(flung, Tune.CHEST_THROW, now - flungAt, false)
	local hunt = active
	if not hunt then return end
	if hunt.IsCleared then
		finish(hunt, EOutcome.Gone)
		return
	end
	rise(hunt, now)

	-- Rooted, but a crowd's press could still nudge one: each stands where it rose.
	for entity, mound in hunt.Mounds do
		local position = EnemyWorld:get(entity, Components.Position)
		if position and (position.x ~= mound.At.x or position.z ~= mound.At.z) then
			EnemyWorld:set(entity, Components.Position, vector.create(mound.At.x, position.y, mound.At.z))
			EnemyWorld:set(entity, Components.Velocity, vector.zero)
		end
	end

	local openings = hunt.Openings
	for i = #openings, 1, -1 do
		local opening = openings[i]
		if now < opening.OpensAt then continue end
		table.remove(openings, i)
		pay(hunt, opening)
	end

	-- Every chest found and opened: the rest are empty, so it is over.
	if hunt.Found >= hunt.ChestCount and #openings == 0 then
		finish(hunt, EOutcome.AllFound)
	elseif now >= hunt.EndsAt then
		finish(hunt, EOutcome.TimeUp)
	end
end

-- `throws` handfuls of COINS_MIN to COINS_MAX coins out of `mound` for `player` (nobody's blow pays nothing), credited
-- now and thrown by every client.
local function payCoins(mound: TMound, player: Player?, throws: number)
	local hunt = active
	if not player or not hunt then return end
	local coins = 0
	for _ = 1, throws do
		coins += random:NextInteger(Tune.COINS_MIN, Tune.COINS_MAX)
	end
	local gold = coins * hunt.CoinWorth
	EconomyService.AddGold(player, gold, EEconomySources.Event)
	ServerNetworkEvents.HuntCoins.FireAll(mound.InstanceId, mound.At :: any, player, coins, math.min(gold, 65535))
end

-- A blow on a mound: counted to the player who dealt it, for its chest's split; past a step of its health, everybody
-- sees it dug a step (and from the first, whether a chest is under it). The digging blow takes what health it had left.
EnemiesService.OnEventHit:Connect(
	function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, isKilled: boolean)
		local hunt = active
		local mound = if hunt then hunt.Mounds[enemyEntity] else nil
		if not mound then return end
		local player = Shares.PlayerOf(inflictorEntity)
		if isKilled then
			mound.Killer = player
			if player and mound.Health > 0 then mound.Damage[player] = (mound.Damage[player] or 0) + mound.Health end
			return
		end

		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		if not health or mound.MaxHealth <= 0 then return end
		local dealt = mound.Health - health
		mound.Health = health
		if player and dealt > 0 then mound.Damage[player] = (mound.Damage[player] or 0) + dealt end
		local stage = math.clamp(math.floor((1 - health / mound.MaxHealth) * Tune.STEPS), 0, Tune.STEPS - 1)
		if stage <= mound.Stage then return end
		local steps = stage - mound.Stage
		mound.Stage = stage
		ServerNetworkEvents.HuntStep.FireAll(mound.InstanceId, stage, mound.HasChest and stage >= Tune.REVEAL_STAGE)
		payCoins(mound, player, steps)
	end
)

-- A mound going: dug out by a blow (its chest coming up, to open in a moment), or taken out (the hunt over, the run
-- cleared).
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	local hunt = active
	local mound = if hunt then hunt.Mounds[enemyEntity] else nil
	if not hunt or not mound then return end
	hunt.Mounds[enemyEntity] = nil
	Foot.Free(mound.Nodes)
	-- Taken out with no blow while it stood: every body was cleared (`enemy clear`), and the hunt goes with them (Step): no
	-- client hears of a mound that went so, and would leave it standing.
	if not isKilled then
		hunt.IsCleared = true
		return
	end

	hunt.Dug += 1
	local opensIn = if mound.HasChest then Tune.OPEN_SECONDS else 0
	ServerNetworkEvents.HuntDug.FireAll(mound.InstanceId, mound.At :: any, mound.HasChest, opensIn)
	payCoins(mound, mound.Killer, 1)
	if not mound.HasChest then return end
	flungAt = TimeCore.GameClock
	Shockwave.Throw(mound.At, Tune.CHEST_THROW, flung)
	-- Its ward up as it bursts out, until its relic has landed (ChestsService.Ward).
	local seconds = ChestsCore.WardSeconds(opensIn, RelicsCore.HUNT_ODDS)
	ChestsService.Ward(mound.At, ChestsCore.Tune.WARD_RADIUS, seconds, 1, true)
	hunt.Found += 1
	table.insert(hunt.Openings, {
		InstanceId = mound.InstanceId,
		At = mound.At,
		OpensAt = TimeCore.GameClock + opensIn,
		Damage = mound.Damage,
		Killer = mound.Killer,
	})
end)

-- A blow refused for standing too far: its player is told, at most every TOO_FAR_SECONDS a mound.
EnemiesService.OnOutOfReach:Connect(function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?)
	local hunt = active
	local mound = if hunt then hunt.Mounds[enemyEntity] else nil
	if not hunt or not mound then return end
	local player = Shares.PlayerOf(inflictorEntity)
	if not player then return end
	local told = hunt.ToldAt[player]
	if not told then
		told = {}
		hunt.ToldAt[player] = told
	end
	local now = TimeCore.GameClock
	if now - (told[mound.InstanceId] or -math.huge) < Tune.TOO_FAR_SECONDS then return end
	told[mound.InstanceId] = now
	ServerNetworkEvents.HuntTooFar.Fire(player, mound.InstanceId)
end)

return Hunt
