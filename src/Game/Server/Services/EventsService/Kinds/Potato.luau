-- The Hot Potato (PlanEvents.md section 6, item 19): only with two or more players standing, a ticking bomb falls onto
-- one of them and floats over their head; walking into a teammate passes it (never straight back for a moment, never
-- to a downed player), and a holder who goes down or leaves throws it to the nearest one standing. It goes off at a
-- moment nobody is told, somewhere in FUSE_MIN to FUSE_MAX: it kills its holder and every monster round them, its kills
-- paying the whole party their Gold and its holder a SACRIFICE prize in Gems, more for every monster taken along. With
-- its holder the last one up it blasts the monsters and spares them (a wipe on a joke would end the match). One event at
-- a time: EventsService (init) schedules it and steps it, and it never runs with a boss (a boss due waits for it).
-- It adds no body: the bomb is drawn by every client over its holder's head.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.Parent.Parent.CharacterService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local FeatsService = require(script.Parent.Parent.Parent.FeatsService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)

local ServerNetworkEvents = Network.Server.Events

-- Its holder's prize is measured on a Gem Zombie's pot for one player of the wave (RoundCore.GetTreasurePot), as the
-- other events' pay is (Balance.md section 9).
local GEM_PRIZE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The first wave it can come on, and how many must be standing for it to start.
	FIRST_ROUND = 5,
	MIN_STANDING = 2,
	-- Game seconds from its being let go to its landing on its first holder's head.
	FALL_SECONDS = 1.6,
	-- Game seconds from that landing to its going off: drawn between these, told to nobody but the clients drawing its
	-- beeps (they quicken toward the end, so the end is felt, never read).
	FUSE_MIN = 15,
	FUSE_MAX = 25,
	-- Walking into a teammate passes it: their roots within PASS_STUDS flat and PASS_HEIGHT up or down (an R6 body is 2
	-- studs wide: two touching stand about 2 to 3 apart, and the server sees each a little late). A new holder can pass
	-- it on after PASS_GRACE (its hop is drawn over about that), back to whoever gave it only after PASS_BACK_SECONDS.
	PASS_STUDS = 4.5,
	PASS_HEIGHT = 5,
	PASS_GRACE = 0.3,
	PASS_BACK_SECONDS = 1,
	-- Its blast: every monster within BLAST_RADIUS (flat) and BLAST_HEIGHT up or down of its holder's feet is killed
	-- (an event's body and a boss never are), the ones within THROW_EXTRA more thrown out and up. The clients warn
	-- the same circle under its holder over its last moment. 26 since the crowd stands spaced (2026-12-14): 18 took at
	-- most 28 bodies where it took 147 (tools/lune/swarm.luau CIRCLE=18); 26 takes about twice that.
	BLAST_RADIUS = 26,
	BLAST_HEIGHT = 8,
	THROW_EXTRA = 8,
	THROW_PUSH = 12,
	THROW_UP = 28,
	-- The blow a kill is given: past every body's health, so each is blown apart (an overkill).
	BLAST_DAMAGE = 1e7,
	-- Its holder's SACRIFICE prize: SACRIFICE_BASE of the Gem pot, and SACRIFICE_KILLS_SHARE more spread over its first
	-- SACRIFICE_KILLS kills (carried into the crowd, it is worth dying for).
	SACRIFICE_BASE = 0.5,
	SACRIFICE_KILLS = 30,
	SACRIFICE_KILLS_SHARE = 1,
	-- An R6 root's middle stands this many times its height over the floor.
	ROOT_LIFT = 1.5,
})

local Potato = {}

-- Its place among the run's events (Types.TEventKind). "Picked" is shared by the four events picked on 2026-12-11
-- (PlanEvents.md items 19 to 22): none comes right after another of them.
Potato.Name = "Potato"
Potato.Group = "Picked"
Potato.FirstRound = Tune.FIRST_ROUND
Potato.Events = table.freeze({ EEventsIds.HotPotato })

-- How it ended (Events.PotatoEnded).
local EOutcome = table.freeze({
	Blew = 0,
	Spared = 1,
	Defused = 2,
	Gone = 3,
})

-- Game seconds its end's show plays once it is over, for Settles (its blast and its holder's fall, or its fizzle).
-- Gone: none.
local SETTLE_SECONDS: { [number]: number } = table.freeze({
	[EOutcome.Blew] = 3,
	[EOutcome.Spared] = 3,
	[EOutcome.Defused] = 2,
})

type TPotato = {
	-- Who holds it (falling onto them while it falls), and who gave it to them (nil: nobody, or a hop).
	Holder: Player,
	Giver: Player?,
	IsHeld: boolean,
	-- Game clock: its landing, its going off, and when its holder got it.
	LandsAt: number,
	BlowsAt: number,
	ReceivedAt: number,
	Passes: number,
	-- Where its holder's feet last stood: a hop from a holder gone down or out starts here.
	LastFeet: Vector3,
	-- Told of each player it paid as it ends, unless the run ended with it.
	Complete: (player: Player) -> (),
}

local active: TPotato? = nil
-- The game clock its last end's show plays to (Settles), 0 for none.
local settlesAt = 0
local random = Random.new()
local reusableStanding: { Player } = {}
local reusableBodies: { any } = {}
local reusableThrown: { any } = {}
local reusableOne: { any } = table.create(1)
local reusableTakers: { Player } = {}
local reusableGold: { number } = {}
local reusableGems: { number } = {}

function Potato.Running(): number?
	return if active then EEventsIds.HotPotato else nil
end

function Potato.Settles(): number
	return settlesAt
end

-- `player`'s root while they stand (not down, not a revived body still being built), nil otherwise.
local function standingRoot(player: Player): BasePart?
	if not CharacterService.IsStanding(player) then return nil end
	local characterEntity = getCharacterEntityFromPlayer(player)
	return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
end

-- The floor under a root.
local function feetOf(root: BasePart): Vector3
	return root.Position - UP * (root.Size.Y * Tune.ROOT_LIFT)
end

-- Every player standing now, in reusableStanding; returns how many.
local function collectStanding(): number
	table.clear(reusableStanding)
	local count = 0
	for _, player in Players:GetPlayers() do
		if not standingRoot(player) then continue end
		count += 1
		reusableStanding[count] = player
	end
	return count
end

-- The standing player nearest `at` (flat), but `except`; nil when none stands.
local function nearestStanding(at: Vector3, except: Player?): Player?
	local best: Player? = nil
	local bestSq = math.huge
	for _, player in Players:GetPlayers() do
		if player == except then continue end
		local root = standingRoot(player)
		if not root then continue end
		local dx, dz = root.Position.X - at.X, root.Position.Z - at.Z
		local sq = dx * dx + dz * dz
		if sq < bestSq then
			best, bestSq = player, sq
		end
	end
	return best
end

-- Drops it now onto a random standing player. Returns whether it did (and if not, why): never with fewer than
-- MIN_STANDING standing, but the console's (`choice` given: `event potato`) comes for one alone, to be tested solo
-- (its blast then spares its holder, the last one up). `complete` is told of each player it paid as it ends, unless
-- the run ended with it: they completed it.
function Potato.Start(complete: (player: Player) -> (), _round: number, choice: number?): (boolean, string?)
	if active then return false, "it is already out." end
	local count = collectStanding()
	local target = if count > 0 then reusableStanding[random:NextInteger(1, count)] else nil
	table.clear(reusableStanding)
	local least = if choice then 1 else Tune.MIN_STANDING
	if count < least or not target then return false, `{count} standing, it needs {least}.` end
	local root = standingRoot(target)
	if not root then return false, "its holder has no body." end

	local now = TimeCore.GameClock
	local landsAt = now + Tune.FALL_SECONDS
	local blowsAt = landsAt + random:NextNumber(Tune.FUSE_MIN, Tune.FUSE_MAX)
	active = {
		Holder = target,
		Giver = nil,
		IsHeld = false,
		LandsAt = landsAt,
		BlowsAt = blowsAt,
		ReceivedAt = landsAt,
		Passes = 0,
		LastFeet = feetOf(root),
		Complete = complete,
	}
	ServerNetworkEvents.PotatoStarted.FireAll(target, Tune.FALL_SECONDS, blowsAt - now, 0, Tune.BLAST_RADIUS)
	return true
end

-- Catches a player who came into the run up on it: falling, or held.
function Potato.SendState(player: Player)
	local potato = active
	if not potato then return end
	local now = TimeCore.GameClock
	local landsIn = if potato.IsHeld then 0 else math.max(potato.LandsAt - now, 0)
	ServerNetworkEvents.PotatoStarted.Fire(
		player,
		potato.Holder,
		landsIn,
		math.max(potato.BlowsAt - now, 0),
		math.min(potato.Passes, 255),
		Tune.BLAST_RADIUS
	)
end

-- Ends it now, as `outcome` says; `paid` the players it paid (told it was completed, unless the run ended with it).
local function finish(outcome: number, paid: { Player }?)
	local potato = active
	if not potato then return end
	active = nil
	settlesAt = TimeCore.GameClock + (SETTLE_SECONDS[outcome] or 0)
	ServerNetworkEvents.PotatoEnded.FireAll(outcome)
	if outcome == EOutcome.Gone or not paid then return end
	for _, player in paid do
		potato.Complete(player)
	end
end

-- Defused now (the console's `event clear`): nothing goes off.
function Potato.Sink()
	if active then finish(EOutcome.Defused) end
end

-- The run ended: it is gone at once.
function Potato.Stop()
	if active then finish(EOutcome.Gone) end
	settlesAt = 0
end

-- It goes to `holder`'s head from `giver`'s (nil: nobody's); `isHop`: its holder went down or left, not a pass.
local function moveTo(potato: TPotato, holder: Player, giver: Player?, isHop: boolean, now: number)
	potato.Holder = holder
	potato.Giver = giver
	potato.ReceivedAt = now
	if not isHop then
		potato.Passes += 1
	end
	ServerNetworkEvents.PotatoPassed.FireAll(holder, giver, isHop, math.min(potato.Passes, 255))
end

local function collectBody(enemyEntity: any)
	reusableBodies[#reusableBodies + 1] = enemyEntity
end

-- The monsters round `feet`: the ones it kills kept in reusableBodies, the ones only thrown in reusableThrown (an
-- event's body or a boss is neither). Returns how many of its kills count (a cursed body's never does) and the Gold
-- they are worth.
local function collectBlast(feet: Vector3, round: number): (number, number)
	table.clear(reusableBodies)
	table.clear(reusableThrown)
	EnemiesSpatialHash:QueryRadius(feet.X, feet.Z, Tune.BLAST_RADIUS + Tune.THROW_EXTRA, collectBody)
	local radiusSq = Tune.BLAST_RADIUS * Tune.BLAST_RADIUS
	local kept, kills, gold = 0, 0, 0
	-- Kept ones are written back over slots already read.
	for _, enemyEntity in reusableBodies do
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not enemyData or not position or enemyData.IsProp or enemyData.Treasure then continue end
		if math.abs(position.y - feet.Y) > Tune.BLAST_HEIGHT or EnemyWorld:has(enemyEntity, Tags.Boss) then continue end
		local dx, dz = position.x - feet.X, position.z - feet.Z
		if dx * dx + dz * dz > radiusSq then
			reusableThrown[#reusableThrown + 1] = enemyEntity
			continue
		end
		kept += 1
		reusableBodies[kept] = enemyEntity
		if EnemyWorld:has(enemyEntity, Tags.Cursed) then continue end
		kills += 1
		gold += RoundCore.GetKillGold(enemyData, round)
	end
	for index = #reusableBodies, kept + 1, -1 do
		reusableBodies[index] = nil
	end

	return kills, gold
end

-- The monsters just past its reach thrown out and up, each away from `feet`.
local function throwOut(feet: Vector3)
	if #reusableThrown == 0 then return end
	EnemyMovementService.Throw(reusableThrown, Tune.THROW_UP)
	for _, enemyEntity in reusableThrown do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		reusableOne[1] = enemyEntity
		EnemyMovementService.Push(
			reusableOne,
			Vector3.new(position.x - feet.X, 0, position.z - feet.Z),
			Tune.THROW_PUSH,
			true
		)
	end
	table.clear(reusableOne)
	table.clear(reusableThrown)
end

-- Its holder's SACRIFICE prize for taking `kills` along, on wave `round`.
local function sacrificeOf(kills: number, round: number): number
	if not GEM_PRIZE or not GEM_PRIZE.Treasure then return 1 end
	local pot = RoundCore.GetTreasurePot(GEM_PRIZE.Treasure, round, 1)
	local taken = math.min(kills, Tune.SACRIFICE_KILLS) / Tune.SACRIFICE_KILLS
	return math.max(math.floor(pot * (Tune.SACRIFICE_BASE + Tune.SACRIFICE_KILLS_SHARE * taken) + 0.5), 1)
end

-- It goes off over its holder's feet: told first (so every client's blast is drawn before the kills it throws reach
-- it), then the monsters in it killed by nobody (the Gold of each kill split over the whole party instead of paid to
-- a killer) and the ones past it thrown, then its holder downed unless they are the last one up, then paid.
local function blow(potato: TPotato)
	local holder = potato.Holder
	local root = standingRoot(holder)
	local feet = if root then feetOf(root) else potato.LastFeet
	-- Standing, its holder alone: the last one up.
	local isSpared = root ~= nil and collectStanding() == 1
	table.clear(reusableStanding)
	local round = math.max(RoundService.Round, 1)
	local kills, gold = collectBlast(feet, round)

	-- The party's Gold: evenly, what rounding leaves to its holder.
	local players = Players:GetPlayers()
	local each = math.floor(gold / math.max(#players, 1))
	local left = gold - each * #players
	local prize = if root and not isSpared then sacrificeOf(kills, round) else 0
	table.clear(reusableTakers)
	table.clear(reusableGold)
	table.clear(reusableGems)
	local count = 0
	for _, player in players do
		local share = each + (if player == holder then left else 0)
		local gems = if player == holder then prize else 0
		if share <= 0 and gems <= 0 then continue end
		count += 1
		reusableTakers[count] = player
		reusableGold[count] = math.min(share, 65535)
		reusableGems[count] = math.min(gems, 65535)
	end
	ServerNetworkEvents.PotatoBlast.FireAll(
		if holder.Parent then holder else nil,
		feet :: any,
		Tune.BLAST_RADIUS,
		math.min(kills, 65535),
		isSpared,
		reusableTakers,
		reusableGold,
		reusableGems
	)

	if #reusableBodies > 0 then EnemiesService.KillMultiple(nil, reusableBodies, Tune.BLAST_DAMAGE) end
	table.clear(reusableBodies)
	throwOut(feet)
	if root and not isSpared then
		local characterEntity = getCharacterEntityFromPlayer(holder)
		if characterEntity then CharacterService.Kill(characterEntity, nil) end
		FeatsService.Count(holder, EFeats.HotPotatoes, 1)
	end

	local paid = table.create(count)
	for index = 1, count do
		local player = reusableTakers[index]
		if reusableGold[index] > 0 then EconomyService.AddGold(player, reusableGold[index], EEconomySources.Event) end
		if reusableGems[index] > 0 then
			EconomyService.AddGameplayGems(player, reusableGems[index], EEconomySources.Event)
		end
		paid[index] = player
	end
	table.clear(reusableTakers)
	finish(if isSpared then EOutcome.Spared else EOutcome.Blew, paid)
end

-- Its holder's turn: passed on to the nearest teammate walked into, once it may be.
local function tryPass(potato: TPotato, root: BasePart, now: number)
	local held = now - potato.ReceivedAt
	if held < Tune.PASS_GRACE then return end
	local at = root.Position
	local best: Player? = nil
	local bestSq = Tune.PASS_STUDS * Tune.PASS_STUDS
	for _, player in Players:GetPlayers() do
		if player == potato.Holder then continue end
		if player == potato.Giver and held < Tune.PASS_BACK_SECONDS then continue end
		local other = standingRoot(player)
		if not other then continue end
		local offset = other.Position - at
		if math.abs(offset.Y) > Tune.PASS_HEIGHT then continue end
		local sq = offset.X * offset.X + offset.Z * offset.Z
		if sq <= bestSq then
			best, bestSq = player, sq
		end
	end
	if best then moveTo(potato, best, potato.Holder, false, now) end
end

-- Once a frame from EventsService's step, with the match's game clock.
function Potato.Step(now: number, _dt: number)
	local potato = active
	if not potato then return end
	if not potato.IsHeld and now < potato.LandsAt then return end

	local root = standingRoot(potato.Holder)
	if not root then
		-- Its holder went down or left (or its first one did before it landed): it hops to the nearest one standing.
		-- With nobody standing the run is ending: it waits for Stop.
		local heir = nearestStanding(potato.LastFeet, potato.Holder)
		if not heir then return end
		potato.IsHeld = true
		moveTo(potato, heir, nil, true, now)
		return
	end
	potato.LastFeet = feetOf(root)
	potato.IsHeld = true

	if now >= potato.BlowsAt then
		blow(potato)
		return
	end
	tryPass(potato, root, now)
end

return Potato
