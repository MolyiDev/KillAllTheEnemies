-- The treasure bodies (TEnemy.Treasure: a Gold Zombie, now and then a Gem Zombie; PlanEvents.md section 6): one comes
-- on near the party and runs from it, spilling its loot to whoever hurts it, splitting the rest by the damage each
-- player dealt it when it falls and digging out with it when its time is up. Its body is out of the wave's budget (it
-- asks RoundService.MakeRoom for its slot) and counts toward no wave.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local Shares = require(script.Parent.Parent.Shares)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkEvents = Network.Server.Events

local ENEMIES = DataCore.Enemies.ById
local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.InstanceId):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- From the Gem Zombie's IntroRound, this share of the treasure bodies are one.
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

-- Game seconds its end's show plays once it is over, for Settles (its loot flown in, or it dug under). Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Killed] = 2.5,
	[EOutcome.DugOut] = 1.5,
})

-- The event (Data/Events) each treasure body is.
local TREASURE_EVENTS: { [number]: number } = table.freeze({
	[EEnemiesIds.GoldZombie] = EEventsIds.GoldZombie,
	[EEnemiesIds.GemZombie] = EEventsIds.GemZombie,
})

type TTreasure = {
	-- Its event (Data/Events): the index's.
	EventId: number,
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
	-- Told of each player its kill paid (EventsService's index count).
	Complete: (player: Player) -> (),
}

local Treasure = {}

-- Its place among the run's events (Types.TEventKind): it may come on any wave the events do, and is what comes when
-- no other kind may yet.
Treasure.Name = "Treasure"
Treasure.Group = "Treasure"
Treasure.FirstRound = 1
Treasure.Events = table.freeze({ EEventsIds.GoldZombie, EEventsIds.GemZombie })

local active: TTreasure? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
-- A kill whose payout waits for its killer: OnEnemyDied comes right after the body's removal, with the player.
local dying: TTreasure? = nil
local dyingAt = vector.zero
local random = Random.new()
local reusableFeet: { vector } = {}
local reusableFields: { NavService.TNavField } = {}
-- The damage share has changed since it was last sent, and the seconds since then.
local isSharesDirty = false
local sharesAccumulator = 0

function Treasure.Running(): number?
	local treasure = active
	return if treasure then treasure.EventId else nil
end

function Treasure.Settles(): number
	return settlesAt
end

local function pay(player: Player, treasure: TData.TEnemyTreasure, amount: number): number
	if amount <= 0 then return 0 end
	if treasure.Currency == "Gems" then return EconomyService.AddGameplayGems(player, amount, EEconomySources.Event) end
	EconomyService.AddGold(player, amount, EEconomySources.Event)
	return amount
end

-- Whether the event `enemyData` is the treasure of may come (SwitchesCore).
local function isEventOn(enemyData: TData.TEnemy): boolean
	return SwitchesCore.IsOn("Events", DataCore.Events.ById[TREASURE_EVENTS[enemyData.Id]].Name)
end

local function pickTreasure(round: number): TData.TEnemy?
	local gem = ENEMIES[EEnemiesIds.GemZombie]
	local gold = ENEMIES[EEnemiesIds.GoldZombie]
	local isGoldIn = gold ~= nil and gold.Enabled and isEventOn(gold)
	local isGemIn = gem ~= nil and gem.Enabled and round >= gem.IntroRound and isEventOn(gem)
	-- With the Gold Zombie switched off, every treasure is a Gem one.
	if isGemIn and (random:NextNumber() < Tune.GEM_CHANCE or not isGoldIn) then return gem end
	return if isGoldIn then gold else nil
end

-- Brings a treasure body on near the party now, with the loot of wave `round`: the console's `choice` (an enemy's data
-- id), else a Gold Zombie or now and then a Gem Zombie. Returns whether it is done with: false with one running, at the
-- cap with no wave body to take out or with nobody standing; true with no treasure body enabled (nothing to bring).
-- `complete` is told of each player its kill pays: they completed it.
function Treasure.Start(complete: (player: Player) -> (), round: number, choice: number?): boolean
	if active then return false end
	local wave = math.max(round, 1)
	local enemyData = if choice then ENEMIES[choice] else pickTreasure(wave)
	if not enemyData then return choice == nil end
	local treasure = enemyData.Treasure
	local eventId = TREASURE_EVENTS[enemyData.Id]
	if not treasure or not eventId then return false end
	local position = RoundService.PickSpawnPosition(Tune.SPAWN_MIN_STUDS, Tune.SPAWN_MAX_STUDS)
	if not position or not RoundService.MakeRoom(1) then return false end

	local playerCount = #Players:GetPlayers()
	local healthScale = RoundCore.GetSummonHealthScale(wave, playerCount)
	local instanceId, entity = EnemiesService.Spawn(enemyData.Id, position, healthScale, 1, 1)
	if not instanceId or not entity then return false end

	local pot = RoundCore.GetTreasurePot(treasure, wave, playerCount)
	local spill, spills = RoundCore.GetTreasureSpill(pot, playerCount)
	local health = EnemyWorld:get(entity, Components.CurrentHealth) or 0
	local now = TimeCore.GameClock
	active = {
		EventId = eventId,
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
		Complete = complete,
	}
	EnemiesService.ShowBodyToEveryone(instanceId)
	EnemyMovementService.SetFlee(entity, true)
	ServerNetworkEvents.TreasureStarted.FireAll(instanceId, enemyData.Id, treasure.RunSeconds, pot)
	isSharesDirty = true
	return true
end

-- Catches a player who came into the run up on it.
function Treasure.SendState(player: Player)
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

-- The bar's damage share, to each player: its health left, the two who have taken the most off it (UserId, share, cut)
-- and their own share and cut; with `paid` (its kill's split), the last one, as paid.
local function sendShares(treasure: TTreasure, paid: { [Player]: number }?)
	local first, second = Shares.Top(treasure.Damage)
	local health = if treasure.MaxHealth > 0 then math.clamp(treasure.Health / treasure.MaxHealth, 0, 1) else 0
	local firstShare = Shares.Of(treasure.Damage, treasure.MaxHealth, first)
	local secondShare = Shares.Of(treasure.Damage, treasure.MaxHealth, second)
	local firstCut = if first then cutOf(treasure, first, firstShare, paid) else 0
	local secondCut = if second then cutOf(treasure, second, secondShare, paid) else 0
	for _, player in Players:GetPlayers() do
		local share = Shares.Of(treasure.Damage, treasure.MaxHealth, player)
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

-- The console's `event clear`: it digs now. A boss already due (its wave's kills made while this one ran, waiting for
-- it): gone this frame, so the boss comes once its digging out is seen (Settles).
function Treasure.Sink()
	local treasure = active
	if not treasure then return end
	local now = TimeCore.GameClock
	if RoundService.IsBossTime() then
		treasure.GoneAt = now
	elseif treasure.GoneAt == math.huge then
		dig(treasure, now)
	end
end

-- What is left of the pot once its spills are paid, split by the damage each player dealt it.
local function payKill(treasure: TTreasure, at: vector, killer: Player?)
	local shares = Shares.ByDamage(treasure.Pot - treasure.Spill * treasure.Spilled, treasure.Damage, killer)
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
		if paid + (treasure.SpilledTo[player] or 0) > 0 then treasure.Complete(player) end
	end
end

-- A kill with no player behind it (OnEnemyDied never came): the damage dealt so far splits the rest.
local function payUnclaimed()
	local killed = dying
	if not killed then return end
	dying = nil
	payKill(killed, dyingAt, nil)
end

-- The run ended: a kill still waiting for its killer is paid. Its body goes with the run's (OnEnemyRemoving).
function Treasure.Stop()
	settlesAt = 0
	payUnclaimed()
end

-- Once a frame from EventsService's step, with the match's game clock and the real `dt`.
function Treasure.Step(now: number, dt: number)
	payUnclaimed()
	local treasure = active
	if not treasure then return end
	sharesAccumulator += dt
	if isSharesDirty and sharesAccumulator >= Tune.SHARES_SECONDS then
		sharesAccumulator = 0
		isSharesDirty = false
		sendShares(treasure)
	end

	if now >= treasure.GoneAt then
		EnemiesService.Remove(treasure.Entity, true)
	elseif treasure.GoneAt == math.huge and now >= treasure.DigAt then
		dig(treasure, now)
	elseif treasure.GoneAt == math.huge then
		steer(treasure, now)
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
		local player = Shares.PlayerOf(inflictorEntity)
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
	local now = TimeCore.GameClock
	if isKilled then
		settlesAt = now + SETTLE_SECONDS[EOutcome.Killed]
		dying = treasure
		dyingAt = at
		return
	end

	local outcome = if now >= treasure.GoneAt then EOutcome.DugOut else EOutcome.Gone
	settlesAt = now + (SETTLE_SECONDS[outcome] or 0)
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

return Treasure
