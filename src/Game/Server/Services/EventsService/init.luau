-- The run's events (PlanEvents.md section 6), every few waves, never the same kind twice in a row: the treasure bodies
-- (TEnemy.Treasure, here: a Gold Zombie, now and then a Gem Zombie, comes on near the party and runs from it, spilling
-- its loot to whoever hurts it, splitting the rest by the damage each player dealt it when it falls and digging out
-- with it when its time is up), the Cursed Totem (Totem.luau), the treasure hunt (Hunt.luau) and the meteor shower
-- (Meteor.luau; it and the hunt count as one kind for "never twice in a row"). One event at a time, and never with a
-- boss (the HUD draws some on the boss's bar): none starts with a boss coming or in a boss's wave, one running ends as
-- a boss's wave starts (a treasure digs, the totem and the hunt's mounds sink, the shower's crystals fizzle) and is
-- gone at once if a boss comes anyway. Its bodies are out of the wave's budget (the 255 cap) and count toward no wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local NavService = require(script.Parent.NavService)
local RoundService = require(script.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Hunt = require(script.Hunt)
local Meteor = require(script.Meteor)
local Split = require(script.Split)
local Totem = require(script.Totem)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEvents = Network.Server.Events

local ENEMIES = DataCore.Enemies.ById
local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.InstanceId):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- The first wave an event can come on (after the first gun step, Balance.md section 9), and the waves from one
	-- event's wave to the next's: one of GAP_MIN to GAP_MAX.
	FIRST_ROUND = 4,
	GAP_MIN = 2,
	GAP_MAX = 3,
	-- Game seconds into its wave it comes on, once the wave's first rush has poured in.
	DELAY_MIN = 6,
	DELAY_MAX = 11,
	-- From the Gem Zombie's IntroRound, this share of the events are one.
	GEM_CHANCE = 0.25,
	-- It comes on this far from a random standing player: near enough to be seen at once, past the crowd round them.
	SPAWN_MIN_STUDS = 30,
	SPAWN_MAX_STUDS = 46,
	-- Its run is a string of spots to make for, each the best of SPOT_SAMPLES floors this far from it, by how far the
	-- nearest player would have to walk to it. A new one when it is this near the last, every SPOT_SECONDS, or as a
	-- player stands nearer its spot than it does (it would run at them).
	SPOT_SAMPLES = 48,
	SPOT_MIN_STUDS = 28,
	SPOT_MAX_STUDS = 90,
	SPOT_ARRIVED_STUDS = 8,
	SPOT_SECONDS = 5,
	SPOT_CHECK_SECONDS = 0.25,
	-- The spot is a lure nobody else goes for (radius 0) that it is sent after. Decoys use 2000 up.
	LURE_ID = 3000,
	-- The damage share is sent to the HUD at most this often while blows land (the boss bar's rate).
	SHARES_SECONDS = 0.1,
})

-- How a treasure's event ended (Events.TreasureEnded).
local EOutcome = table.freeze({
	Killed = 0,
	DugOut = 1,
	Gone = 2,
})

type TTreasure = {
	Entity: jecs.Entity<any>,
	InstanceId: number,
	Data: TData.TEnemy,
	Treasure: TData.TEnemyTreasure,
	-- What it carries for the party (RoundCore.GetTreasurePot), what one spill pays, how many it has (out of one
	-- player's part: the rest of a party's comes with the kill), and the spills paid so far.
	Pot: number,
	Spill: number,
	Spills: number,
	Spilled: number,
	-- The health each player took off it, the spills each was paid, and its health after the last blow counted.
	Damage: { [Player]: number },
	SpilledTo: { [Player]: number },
	Health: number,
	MaxHealth: number,
	-- Game clock: when it digs, when the dig is done (math.huge until it digs), when its spot is looked at again and
	-- when it is picked again at the latest.
	DigAt: number,
	GoneAt: number,
	CheckAt: number,
	SpotUntil: number,
	Spot: vector?,
}

local EventsService = {}

local active: TTreasure? = nil
-- The kind of the last event that came, so the next is another ("Treasure", "Totem", "Hunt" or "Meteor"; the first
-- picks any).
local lastKind = ""
-- A kill whose payout waits for its killer: OnEnemyDied comes right after the body's removal, with the player.
local dying: TTreasure? = nil
local dyingAt = vector.zero
local nextRound = Tune.FIRST_ROUND
local pendingAt: number? = nil
local random = Random.new()
local reusableFeet: { vector } = {}
local reusableFields: { NavService.TNavField } = {}
local reusableKinds: { string } = {}
-- The damage share has changed since it was last sent, and the seconds since then.
local isSharesDirty = false
local sharesAccumulator = 0

local function pay(player: Player, treasure: TData.TEnemyTreasure, amount: number): number
	if amount <= 0 then return 0 end
	if treasure.Currency == "Gems" then return EconomyService.AddGameplayGems(player, amount) end
	EconomyService.AddGold(player, amount)
	return amount
end

local function playerOf(inflictorEntity: jecs.Entity<any>?): Player?
	if not inflictorEntity or not World:contains(inflictorEntity) then return nil end
	return getPlayerFromCharacterEntity(inflictorEntity)
end

local function pickTreasure(round: number): TData.TEnemy?
	local gem = ENEMIES[EEnemiesIds.GemZombie]
	if gem and gem.Enabled and round >= gem.IntroRound and random:NextNumber() < Tune.GEM_CHANCE then return gem end
	local gold = ENEMIES[EEnemiesIds.GoldZombie]
	return if gold and gold.Enabled then gold else nil
end

-- Brings `enemyData` on near the party now, with the loot of the wave being fought. Returns whether it came: not with
-- an event already running, at the cap with no wave body to take out, or with nobody standing.
function EventsService.StartTreasure(enemyData: TData.TEnemy): boolean
	local treasure = enemyData.Treasure
	if active or Totem.IsRunning() or Hunt.IsRunning() or Meteor.IsRunning() or not treasure then return false end
	local position = RoundService.PickSpawnPosition(Tune.SPAWN_MIN_STUDS, Tune.SPAWN_MAX_STUDS)
	if not position or not RoundService.MakeRoom(1) then return false end

	local round = math.max(RoundService.Round, 1)
	local healthScale = RoundCore.GetSummonHealthScale(round, #Players:GetPlayers())
	local instanceId, entity = EnemiesService.Spawn(enemyData.Id, position, healthScale, 1, 1)
	if not instanceId or not entity then return false end

	local playerCount = #Players:GetPlayers()
	local pot = RoundCore.GetTreasurePot(treasure, round, playerCount)
	local spill, spills = RoundCore.GetTreasureSpill(pot, playerCount)
	local health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
	local now = TimeCore.GameClock
	active = {
		Entity = entity,
		InstanceId = instanceId,
		Data = enemyData,
		Treasure = treasure,
		Pot = pot,
		Spill = spill,
		Spills = spills,
		Spilled = 0,
		Damage = {},
		SpilledTo = {},
		Health = health,
		MaxHealth = EnemyWorld:get(entity, Components.MaxHealth) or health,
		DigAt = now + treasure.RunSeconds,
		GoneAt = math.huge,
		CheckAt = now,
		SpotUntil = now,
		Spot = nil,
	}
	EnemiesService.ShowBodyToEveryone(instanceId)
	EnemyMovementService.SetFlee(entity, true)
	ServerNetworkEvents.TreasureStarted.FireAll(instanceId, enemyData.Id, treasure.RunSeconds, pot)
	isSharesDirty = true
	lastKind = "Treasure"
	return true
end

-- Lets the Cursed Totem fall near the party now. Returns whether it did: not with an event already running, or with
-- nobody standing or no floor for it.
function EventsService.StartTotem(): boolean
	if active or Hunt.IsRunning() or Meteor.IsRunning() or not Totem.Start() then return false end
	lastKind = "Totem"
	return true
end

-- Starts the treasure hunt near the party now. Returns whether it did: not with an event already running, or with
-- nobody standing or too little floor for its mounds.
function EventsService.StartHunt(): boolean
	if active or Totem.IsRunning() or Meteor.IsRunning() or not Hunt.Start() then return false end
	lastKind = "Hunt"
	return true
end

-- Starts the meteor shower round the party now. Returns whether it did: not with an event already running, or with
-- nobody standing.
function EventsService.StartMeteor(): boolean
	if active or Totem.IsRunning() or Hunt.IsRunning() or not Meteor.Start() then return false end
	lastKind = "Meteor"
	return true
end

-- Catches a player who came into the run up on an event running.
function EventsService.SendState(player: Player)
	Totem.SendState(player)
	Hunt.SendState(player)
	Meteor.SendState(player)
	local treasure = active
	if not treasure then return end
	EnemiesService.ShowBodyToEveryone(treasure.InstanceId)
	local left = math.max(treasure.DigAt - TimeCore.GameClock, 0)
	ServerNetworkEvents.TreasureStarted.Fire(player, treasure.InstanceId, treasure.Data.Id, left, treasure.Pot)
	if treasure.GoneAt ~= math.huge then
		ServerNetworkEvents.TreasureDigging.Fire(player, treasure.InstanceId, treasure.GoneAt - TimeCore.GameClock)
	end
	isSharesDirty = true
end

-- What `player` has of it so far, for the HUD: the spills paid them and their part of the jackpot by the share of its
-- health they took. It only climbs (the jackpot read before any spill), and the kill pays at least it, as the spills
-- not yet made go to the jackpot then. Once it is killed, `paid` is each player's part of the jackpot as paid.
local function cutOf(treasure: TTreasure, player: Player, share: number, paid: { [Player]: number }?): number
	if paid then return (treasure.SpilledTo[player] or 0) + (paid[player] or 0) end
	local jackpot = treasure.Pot - treasure.Spill * treasure.Spills
	return (treasure.SpilledTo[player] or 0) + math.floor(jackpot * share)
end

local function shareOf(treasure: TTreasure, player: Player?): number
	if not player or treasure.MaxHealth <= 0 then return 0 end
	return math.min((treasure.Damage[player] or 0) / treasure.MaxHealth, 1)
end

-- The bar's damage share, to each player: its health left, the two who have taken the most off it (UserId, share, cut)
-- and their own share and cut; with `paid` (its kill's split), the last one, as paid.
local function sendShares(treasure: TTreasure, paid: { [Player]: number }?)
	local first: Player?, second: Player? = nil, nil
	local firstDamage, secondDamage = 0, 0
	for player, damage in treasure.Damage do
		if player.Parent == nil then continue end
		if damage > firstDamage then
			second, secondDamage = first, firstDamage
			first, firstDamage = player, damage
		elseif damage > secondDamage then
			second, secondDamage = player, damage
		end
	end

	local health = if treasure.MaxHealth > 0 then math.clamp(treasure.Health / treasure.MaxHealth, 0, 1) else 0
	local firstShare, secondShare = shareOf(treasure, first), shareOf(treasure, second)
	local firstCut = if first then cutOf(treasure, first, firstShare, paid) else 0
	local secondCut = if second then cutOf(treasure, second, secondShare, paid) else 0
	for _, player in Players:GetPlayers() do
		local share = shareOf(treasure, player)
		ServerNetworkEvents.TreasureShares.Fire(
			player,
			treasure.InstanceId,
			health,
			if first then first.UserId else 0,
			firstShare,
			firstCut,
			if second then second.UserId else 0,
			secondShare,
			secondCut,
			share,
			cutOf(treasure, player, share, paid)
		)
	end
end

-- The standing players' feet and fields, into the reusable lists. Returns how many.
local function gatherParty(): number
	table.clear(reusableFeet)
	table.clear(reusableFields)
	local count = 0
	for _, root, characterId in CharactersQuery do
		local field = NavService.CharacterFields[characterId]
		if not field or not field.IsReady then continue end
		count += 1
		local at = root.Position
		reusableFeet[count] = vector.create(at.X, at.Y, at.Z)
		reusableFields[count] = field
	end

	return count
end

-- The best floor to run for from `from`: far by path from the nearest player, and with nobody standing nearer it
-- than the runner. nil with no nav or nothing found.
local function pickSpot(from: vector): vector?
	local nav = ArenaCore.Nav
	local partyCount = gatherParty()
	if not nav or partyCount == 0 then return nil end
	local costToStuds = ArenaCore.CELL_SIZE / ArenaCore.COST_ORTHOGONAL
	local minSq, maxSq = Tune.SPOT_MIN_STUDS * Tune.SPOT_MIN_STUDS, Tune.SPOT_MAX_STUDS * Tune.SPOT_MAX_STUDS
	local best: vector? = nil
	local bestScore = -math.huge

	for _ = 1, Tune.SPOT_SAMPLES do
		local cell = random:NextInteger(0, nav.Width * nav.Depth - 1)
		local layers = buffer.readu8(nav.CellLayerCount, cell)
		if layers == 0 then continue end
		local node = buffer.readu32(nav.CellFirstNode, cell * 4) + random:NextInteger(0, layers - 1)
		local x, z = ArenaCore.NodeXZ(nav, node)
		local spot = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
		local offset = spot - from
		local flatSq = offset.x * offset.x + offset.z * offset.z
		if flatSq < minSq or flatSq > maxSq then continue end

		-- The walk the nearest player has to it, and whether anyone stands nearer it than the runner.
		local nearest = math.huge
		local isCut = false
		for i = 1, partyCount do
			local dist = buffer.readu32(reusableFields[i].Dist, node * 4)
			if dist ~= NavService.INF then nearest = math.min(nearest, dist * costToStuds) end
			local feet = reusableFeet[i]
			local fx, fz = spot.x - feet.x, spot.z - feet.z
			if fx * fx + fz * fz < flatSq then isCut = true end
		end
		-- Unreachable by every player is no floor of the fight's.
		if nearest == math.huge then continue end
		local score = if isCut then nearest - 1e6 else nearest
		if score > bestScore then
			bestScore = score
			best = spot
		end
	end

	return best
end

local function steer(treasure: TTreasure, now: number)
	if now < treasure.CheckAt then return end
	treasure.CheckAt = now + Tune.SPOT_CHECK_SECONDS
	local position = EnemyWorld:get(treasure.Entity, Components.Position)
	if not position then return end

	local spot = treasure.Spot
	local needsSpot = spot == nil or now >= treasure.SpotUntil
	if spot and not needsSpot then
		local offset = spot - position
		local leftSq = offset.x * offset.x + offset.z * offset.z
		if leftSq < Tune.SPOT_ARRIVED_STUDS * Tune.SPOT_ARRIVED_STUDS then needsSpot = true end
		for _, root in CharactersQuery do
			if needsSpot then break end
			local at = root.Position
			local fx, fz = spot.x - at.X, spot.z - at.Z
			if fx * fx + fz * fz < leftSq then needsSpot = true end
		end
	end
	if not needsSpot then return end

	treasure.SpotUntil = now + Tune.SPOT_SECONDS
	local picked = pickSpot(position)
	treasure.Spot = picked
	if not picked then
		EnemyMovementService.SetFocus(treasure.Entity, nil)
		EnemyMovementService.ClearLure(Tune.LURE_ID)
		return
	end

	EnemyMovementService.SetLure(Tune.LURE_ID, picked, 0, function() end)
	EnemyMovementService.SetFocus(treasure.Entity, Tune.LURE_ID)
end

-- Its time is up: it stops where it stands and digs, still killable, then is gone with what it carries.
local function dig(treasure: TTreasure, now: number)
	local seconds = treasure.Treasure.DigSeconds
	treasure.GoneAt = now + seconds
	EnemyMovementService.SetFlee(treasure.Entity, false)
	EnemyMovementService.SetFocus(treasure.Entity, nil)
	EnemyMovementService.ClearLure(Tune.LURE_ID)
	EnemyMovementService.Slow({ treasure.Entity }, 0, seconds + 1)
	ServerNetworkEvents.TreasureDigging.FireAll(treasure.InstanceId, seconds)
end

-- What is left of the pot once its spills are paid, split by the damage each player dealt it.
local function payKill(treasure: TTreasure, at: vector, killer: Player?)
	local shares = Split.ByDamage(treasure.Pot - treasure.Spill * treasure.Spilled, treasure.Damage, killer)
	treasure.Health = 0
	sendShares(treasure, shares)
	for _, player in Players:GetPlayers() do
		local paid = pay(player, treasure.Treasure, shares[player] or 0)
		ServerNetworkEvents.TreasureEnded.Fire(
			player,
			treasure.InstanceId,
			treasure.Data.Id,
			EOutcome.Killed,
			at :: any,
			paid
		)
	end
end

-- A blow it lived through: its damage is counted to the player who dealt it, and if it took it past one or more of its
-- spills, they are paid them. A blow from nobody (a hazard) counts and spills nothing, so the next player's takes them.
-- Its killing blow is OnEnemyDied's (it names the killer).
EnemiesService.OnEventHit:Connect(
	function(enemyEntity: jecs.Entity<any>, inflictorEntity: jecs.Entity<any>?, isKilled: boolean)
		local treasure = active
		if isKilled or not treasure or treasure.Entity ~= enemyEntity then return end
		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		if not health or treasure.MaxHealth <= 0 then return end
		local player = playerOf(inflictorEntity)
		local dealt = treasure.Health - health
		treasure.Health = health
		if player and dealt > 0 then treasure.Damage[player] = (treasure.Damage[player] or 0) + dealt end
		isSharesDirty = true
		local due = math.min(math.floor((1 - health / treasure.MaxHealth) * treasure.Spills), treasure.Spills)
		if due <= treasure.Spilled or not player then return end

		local count = due - treasure.Spilled
		treasure.Spilled = due
		local paid = pay(player, treasure.Treasure, treasure.Spill * count)
		treasure.SpilledTo[player] = (treasure.SpilledTo[player] or 0) + paid
		local position = EnemyWorld:get(enemyEntity, Components.Position) or vector.zero
		ServerNetworkEvents.TreasureSpill.FireAll(treasure.InstanceId, position :: any, player, paid)
	end
)

-- Its body is going: killed (paid once OnEnemyDied names the killer), dug out, or cleared with the run.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	local treasure = active
	if not treasure or treasure.Entity ~= enemyEntity then return end
	active = nil
	EnemyMovementService.ClearLure(Tune.LURE_ID)
	local at = EnemyWorld:get(enemyEntity, Components.Position) or vector.zero
	if isKilled then
		dying = treasure
		dyingAt = at
		return
	end

	local outcome = if TimeCore.GameClock >= treasure.GoneAt then EOutcome.DugOut else EOutcome.Gone
	ServerNetworkEvents.TreasureEnded.FireAll(treasure.InstanceId, treasure.Data.Id, outcome, at :: any, 0)
end)

-- The killing blow's damage (what health it had left) is the killer's.
EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy, killer: Player?)
	local treasure = dying
	if not treasure or not enemyData.Treasure then return end
	dying = nil
	if killer and treasure.Health > 0 then
		treasure.Damage[killer] = (treasure.Damage[killer] or 0) + treasure.Health
	end
	payKill(treasure, dyingAt, killer)
end)

-- The next event's kind: any but the one before it (the hunt and the shower are one: both a walk out to dig at
-- something), and none before its first wave (a treasure again when nothing else may come yet: the console brought
-- one early).
local function startNext(round: number): boolean
	table.clear(reusableKinds)
	if lastKind ~= "Treasure" then table.insert(reusableKinds, "Treasure") end
	if lastKind ~= "Totem" and round >= Totem.FIRST_ROUND then table.insert(reusableKinds, "Totem") end
	local isDigLast = lastKind == "Hunt" or lastKind == "Meteor"
	if not isDigLast and round >= Hunt.FIRST_ROUND then table.insert(reusableKinds, "Hunt") end
	if not isDigLast and round >= Meteor.FIRST_ROUND then table.insert(reusableKinds, "Meteor") end
	if #reusableKinds == 0 then table.insert(reusableKinds, "Treasure") end
	local kind = reusableKinds[random:NextInteger(1, #reusableKinds)]
	if kind == "Totem" then return EventsService.StartTotem() end
	if kind == "Hunt" then return EventsService.StartHunt() end
	if kind == "Meteor" then return EventsService.StartMeteor() end
	local enemyData = pickTreasure(round)
	return enemyData == nil or EventsService.StartTreasure(enemyData)
end

-- A wave this far on from the last event's, and no boss's: its event comes a few seconds in. The run's first wave
-- starts the count over. A boss's wave ends one still running at once (a treasure digs, the totem sinks): its boss
-- comes only once that wave's bodies are down, long after the dig.
RoundService.OnRoundStarted:Connect(function(round: number)
	if round <= 1 then
		nextRound = Tune.FIRST_ROUND
		pendingAt = nil
		lastKind = ""
	end
	local running = active
	if running and running.GoneAt == math.huge and RoundCore.IsBossRound(round) then
		dig(running, TimeCore.GameClock)
	end
	if RoundCore.IsBossRound(round) then
		Totem.Sink()
		Hunt.Sink()
		Meteor.Sink()
	end
	if
		active
		or Totem.IsRunning()
		or Hunt.IsRunning()
		or Meteor.IsRunning()
		or pendingAt
		or round < nextRound
		or RoundCore.IsBossRound(round)
	then
		return
	end
	pendingAt = TimeCore.GameClock + random:NextNumber(Tune.DELAY_MIN, Tune.DELAY_MAX)
	nextRound = round + random:NextInteger(Tune.GAP_MIN, Tune.GAP_MAX)
end)

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local now = TimeCore.GameClock

	-- A kill with no player behind it (OnEnemyDied never came): the damage dealt so far splits the rest.
	local killed = dying
	if killed then
		dying = nil
		payKill(killed, dyingAt, nil)
	end

	if RoundService.State == RoundService.ERoundState.Idle then
		pendingAt = nil
		Totem.Stop()
		Hunt.Stop()
		Meteor.Stop()
		return
	end

	-- A boss coming anyway (its way's kills made while it stood): it sinks now, so the two never share the bar.
	if RoundService.IsBossTime() then
		if Totem.IsRunning() then Totem.Sink() end
		if Hunt.IsRunning() then Hunt.Sink() end
		if Meteor.IsRunning() then Meteor.Sink() end
	end
	Totem.Step(dt, now)
	Hunt.Step(now)
	Meteor.Step(now)

	local at = pendingAt
	if at and now >= at then
		-- A boss coming or up, or its wave on (a skip opened it), takes the event's place: the next wave after it tries
		-- again.
		if RoundService.IsBossTime() or RoundCore.IsBossRound(RoundService.Round) then
			pendingAt = nil
			nextRound = RoundService.Round + 1
		elseif startNext(RoundService.Round) then
			pendingAt = nil
		end
	end

	local treasure = active
	if not treasure then return end
	sharesAccumulator += dt
	if isSharesDirty and sharesAccumulator >= Tune.SHARES_SECONDS then
		sharesAccumulator = 0
		isSharesDirty = false
		sendShares(treasure)
	end

	-- A boss coming anyway (its way's kills made while this one ran): gone now, so the two never share the bar.
	if RoundService.IsBossTime() then treasure.GoneAt = now end
	if now >= treasure.GoneAt then
		EnemiesService.Remove(treasure.Entity, true)
	elseif treasure.GoneAt == math.huge and now >= treasure.DigAt then
		dig(treasure, now)
	elseif treasure.GoneAt == math.huge then
		steer(treasure, now)
	end
end)

return Ignis.Register(EventsService)
