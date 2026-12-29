-- The rounds of a run (GDD 5, 14, 21): prepare, fight, clear, pay, prepare the next. MatchService owns the run around
-- them (arrival, the wipe, the return to the lobby).
--
-- A CLEARED ROUND PAYS ONCE (GDD 23), in one profile write per player, when the clear happens and never on a skip. A
-- wave skipped by vote stays open beside the next one, its bodies counted as its own, and the open waves clear oldest
-- first, so a round is paid only once it and every round before it are actually cleared (GDD 21).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local AOIService = require(script.Parent.AOIService)
local CharacterService = require(script.Parent.CharacterService)
local BossIntroService = require(script.Parent.BossIntroService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local NavService = require(script.Parent.NavService)
local Foot = require(script.Parent.Parent.Utils.navFoot)
local crowdFlow = require(script.Parent.Parent.Utils.crowdFlow)
local director = require(script.Parent.Parent.Utils.director)
local passives = require(script.Parent.Parent.Utils.passives)
local newcomers = require(script.Parent.Parent.Utils.newcomers)
local squadShare = require(script.Parent.Parent.Utils.squadShare)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local upgradeStats = require(script.Parent.Parent.Utils.upgradeStats)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local BannerCore = require(ReplicatedStorage.Shared.Core.BannerCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local NewcomerCore = require(ReplicatedStorage.Shared.Core.NewcomerCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkRounds = Network.Server.Rounds
local ServerNetworkEconomy = Network.Server.Economy
local ServerNetworkAchievements = NetworkMeta.Server.Achievements
local ClientNetworkRounds = Network.Client.Rounds

local ALL_ENEMIES = DataCore.Enemies.All
local ENEMIES = DataCore.Enemies.ById
-- The players bodies enter round: standing. With nobody left, the spawns wait.
local CharactersQuery =
	World:query(Components.HumanoidRootPart, Components.InstanceId):with(Tags.Character, Tags.Alive):cached()
local EnemyPositionsQuery = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local BearersQuery = EnemyWorld:query(Components.Position):with(Tags.Enemy, Tags.Banner):cached()
-- The director's phases as the client hears them (Rounds.Pace).
local PHASE_CODES = table.freeze({ Build = 0, Peak = 1, Rest = 2 })

local Tune = table.freeze({
	-- Bodies enter on a ring around a random living player.
	RING_MIN_RADIUS = 60,
	RING_MAX_RADIUS = 85,
	SPAWN_TRIES = 6,
	-- A boss comes at least this long after the last body of a blast over the whole crowd (EnemiesService.IsBlastRolling).
	BLAST_SETTLE_SECONDS = 0.9,
	-- A body an opening leaves standing (BeginStanding) has nothing walling the floor STAND_OPEN round it, no other within
	-- STAND_GAP, no player within STAND_NEAR and STAND_CLEAR to walk to the nearest (12 studs a second): looked for from where
	-- the scene left it, STAND_STEP further each time on STAND_SIDES sides, STAND_FAR at most. They stand STAND_STILL seconds
	-- before they come.
	STAND_OPEN = 1.5,
	STAND_GAP = 4,
	STAND_NEAR = 45,
	STAND_CLEAR = 55,
	STAND_STEP = 3,
	STAND_SIDES = 16,
	STAND_FAR = 90,
	STAND_STILL = 2,
	-- And nobody is hurt for this long as they land.
	STAND_SHIELD_SECONDS = 3,
	-- The HUD's enemies-left count goes out at most this often; a volley that kills thirty is one message.
	REMAINING_INTERVAL = 0.1,
	-- A body taken out for an event's room (MakeRoom) is best this far from every standing player: one just behind a
	-- player is missed even unseen.
	RECYCLE_CLEAR_STUDS = 30,
	-- How often what is over a cap is thinned, and the share of its health under which a body is left to whoever hurt it.
	THIN_SECONDS = 0.25,
	THIN_HEALTH = 0.5,
	-- How often the crowd is looked over for bodies out of the fight (crowdFlow), and how many go under at most each
	-- time: a stream of them, never the whole back of the crowd at once.
	FLOW_SECONDS = 0.5,
	MOVES_A_PASS = 2,
	-- A body that keeps its distance, to no use this many of the crowd's ticks (10 a second), goes under too (isStranded).
	STRANDED_TICKS = 100,
	-- How long a run is averaged over before bodies come up ahead of it (steadyRuns).
	STEADY_SECONDS = 2,
	-- A body taken under comes up this far from its player: nearer than the spawn ring, so it is back in the fight
	-- before a runner has turned away (tools/lune/swarm.luau, FLOW=1: the spawn ring's 60-85 cost a kiter blows).
	UP_MIN_RADIUS = 35,
	UP_MAX_RADIUS = 55,
	-- A surge (director): the floor rumbles this long, then its bodies climb out together this far round the player,
	-- spread evenly round them: near enough to read as a ring closing, out of reach while they climb.
	SURGE_RISE = 1.5,
	SURGE_MIN_RADIUS = 26,
	SURGE_MAX_RADIUS = 36,
	-- None before this wave, nor under SURGE_CROWD bodies alive: a surge is for a swarm, where far bodies going under
	-- are lost in the crowd; a few sinking in the first waves read as a bug.
	SURGE_FROM_ROUND = 6,
	SURGE_CROWD = 40,
	-- How often who has a part in a teammate's kill is counted, and what they are owed of its Gold paid: one send for
	-- a volley's thirty kills, not thirty.
	SHARE_SECONDS = 0.25,
	-- How a squad's pace is read (sizeForPace): from this wave on, each wave's part kept at the next; and how full a way may
	-- look before its boss's wave.
	PACE_FROM = 4,
	PACE_KEPT = 0.65,
	WAY_SHORT = 0.99,
})

-- A flow pass's step of steadyRuns' average.
local STEADY_BLEND = 1 - math.exp(-Tune.FLOW_SECONDS / Tune.STEADY_SECONDS)

local ERoundState = table.freeze({
	Idle = 0,
	Preparing = 1,
	Fighting = 2,
	-- After a boss's wave is cleared, before the next countdown: RestService's, until it calls EndRest.
	Resting = 3,
})

-- A round being fought: what it still has to spawn, and how many of its bodies are alive.
type TOpenRound = {
	Round: number,
	ToSpawn: number,
	-- The way's boss comes in this round (attachBoss) and is not up yet.
	IsBossPending: boolean,
	-- Which boss of the run comes in it (0: none).
	BossNumber: number,
	-- TimeCore.GameClock its boss comes on, once nothing holds it (HoldBossArrival); math.huge until then.
	BossAt: number,
	Alive: number,
	HealthScale: number,
	DamageScale: number,
	-- Its boss's: a boss's blows are set against his own wave, never by what a stay does to the crowd (DeepCore).
	BossDamage: number,
	SpeedScale: number,
	Pool: { TData.TEnemy },
	PoolWeight: number,
}

-- A round opened whose worth of kills is not reached yet: its bodies and its boss.
type TUncountedRound = {
	Round: number,
	Size: number,
}

local RoundService = {}

RoundService.ERoundState = ERoundState
RoundService.State = ERoundState.Idle
-- The newest round opened.
RoundService.Round = 0
-- The highest round cleared together with every round before it, this run.
RoundService.LastCleared = 0
-- The record key the run's clears go under ("Baseplate:Solo") and the map its waves are drawn for, set by
-- MatchService at the start of the run.
RoundService.RecordKey = "Baseplate:Solo"
RoundService.MapName = MapsCore.DEFAULT
-- The run's difficulty (MapsCore.DIFFICULTIES), set with them: its clears open the next one on this map.
RoundService.Difficulty = MapsCore.DIFFICULTIES[1]
-- The run's mission (TMission.Name), nil for none: MissionsService sets it. Its difficulties open on this run's bosses.
RoundService.MissionName = nil :: string?
-- Set from the console. The wave being fought stays open, since what it has still to spawn is not cleared.
RoundService.IsSpawningPaused = false
-- The last boss's ending plays (SetEnding).
local isEnding = false
-- What every kill pays is times this (the admins' disco: MatchAbuseService).
RoundService.KillGold = 1
-- A run whose story is told by somebody else (the tutorial: TutorialService): it pays its kills as any run does, but
-- no wave starts, no boss's way fills and nothing else comes by time; whoever scripts it brings everything.
RoundService.IsScripted = false

-- (), as a new run begins, before its first countdown: what the squad must see as it lands is told here.
RoundService.OnRunBegan = Signal.new()
-- (round), after its rewards are paid.
RoundService.OnRoundCleared = Signal.new()
-- (round), once the run's kills reach that round's size added to every size before it, whichever bodies fell: a
-- count, not a clear. Never after OnRoundCleared for the same round.
RoundService.OnRoundKilled = Signal.new()
-- (round)
RoundService.OnRoundStarted = Signal.new()
-- (round), as the rest opens in place of the countdown before `round` (RestService). No body pours in until EndRest.
RoundService.OnRestStarted = Signal.new()
-- (round), as the console puts the run in front of `round`: whatever its waves before would have left is so now (DeepService).
RoundService.OnJumped = Signal.new()

local prepareEndsAt = 0
-- TimeCore.GameClock the squad's shares are next counted and paid at (stepShares).
local nextShareAt = 0
-- A boss has fallen (or a boss wave with no boss cleared): the next countdown with nothing left open is a rest first,
-- and nothing is skipped until then, or a skip every wave (auto-skip) would keep a wave open and the rest away for good.
local isRestOwed = false
-- TimeCore.GameClock the newest round's SKIP WAVE vote opens at.
local skipOpensAt = 0
-- An event holding the waves (HoldWaves) until this game clock, 0 for none: nothing is skipped and a countdown runs to
-- this and then its own length.
local wavesHeldUntil = 0
-- Whoever holds a boss whose way is done (HoldBossArrival), by their word.
local bossHolders: { [string]: true } = {}
local EVENTS_HOLD = "Events"
-- The holds that let go at once when nothing is left to fight (IsWaitingForEvent): an event's, and a loaner's (LoanerService).
local ENDS_EARLY: { [string]: true } = table.freeze({ [EVENTS_HOLD] = true, Loaner = true })
-- How many of the waves' bodies stand before another pours in (CapPour), nil for as many as fit.
local pourCap: number? = nil
-- The seconds between two that pour in under it (0: as fast as ever), and when the next may (TimeCore.GameClock).
local pourEvery, nextPourAt = 0, 0
-- Those over it are owed again until this (thinCrowd, TimeCore.GameClock), and who goes under for it by when they are under.
local thinUntil = 0
local nextThinAt = 0
local goingBack: { [jecs.Entity<any>]: number } = {}
-- The run's mission's data, for its bosses.
local mission: TData.TMission? = nil
-- Whether a rest owed waits (HoldRestArrival).
local isRestHeld = false
-- Whether the newest wave could be skipped when last looked at, so the moment it can is a count of its own.
local wasSkippable = false
local votes: { [Player]: boolean } = {}
-- Players who came into this run after its first wave: they are paid each wave they help clear, but the records, the
-- difficulty unlocks and NEW BEST are only for a run played from the start.
local lateJoiners: { [Player]: true } = {}
-- Oldest first. More than one only after a skip.
local openRounds: { TOpenRound } = {}
local roundOf: { [jecs.Entity<any>]: TOpenRound } = {}
local bosses: { [jecs.Entity<any>]: boolean } = {}
-- Bosses up outside any round (the console's `boss`): no round counts them, so no clear waits on them (HoldForBoss).
local loneBosses: { [jecs.Entity<any>]: boolean } = {}
-- The bodies an opening left standing that have not come on yet, and the game clock they do (BeginStanding).
local standing: { jecs.Entity<any> } = {}
local standingUntil = 0
local spawnAccumulator = 0
local random = Random.new()
local reusableRoots: { BasePart } = {}
local reusableRootIds: { number } = {}
-- MakeRoom's candidates, each one's tier and its squared distance to the nearest standing player, at one index.
local reusableRecycled: { jecs.Entity<any> } = {}
local reusableTiers: { number } = {}
local reusableDistancesSq: { number } = {}
local reusableRootPositions: { vector } = {}
-- The crowd's flow (crowdFlow): bodies watched for being stuck behind it, those under the floor and the game clock each
-- comes up at, and a pass's counts round each standing player and its bodies out of the fight, each one's distance,
-- player and sector at one index.
local flowWatch = crowdFlow.NewWatch()
local burrowing: { [jecs.Entity<any>]: number } = {}
-- Each standing character's run averaged over about STEADY_SECONDS, the way a body coming up leans toward: a run held
-- one way, never one turning back and forth (which averages out to nothing).
local steadyRuns: { [number]: vector } = {}
-- The director's read of each player, the share of the wave's rate it pours at (the fastest any standing player's pace
-- asks), and the surges on their way: the bodies gone under for them and how many of the wave's owed come with them.
local paces: { [Player]: director.TPlayer } = {}
local wavePour = 1
-- What a body's Gold is times in a wave made smaller for newcomers (fight), so the wave pays the same; and the part of a
-- coin its kills are still owed.
local bodyWorth, coinOwed = 1, 0
-- How many times a solo wave's rate the waves spawn at: the newest one's squad's (RoundCore.GetSquadScale).
local squadPour = 1
-- How many of each type that comes on set rounds (TEnemy.Visits), or for the first time (oweVisits), are owed and not come
-- yet, by data id.
local visitsOwed: { [number]: number } = {}
type TSurge = { Player: Player, RiseAt: number, Bodies: { jecs.Entity<any> }, Owed: number }
local surges: { TSurge } = {}
local reusableRootPlayers: { Player? } = {}
local reusableSpots: { vector } = {}
local nearCount = 0
local flowAccumulator = 0
local reusableCounts: { number } = table.create(crowdFlow.SECTORS, 0)
local reusableRefused: { [number]: boolean } = {}
local reusableFlowCounts: { { number } } = {}
local reusableStuck: { jecs.Entity<any> } = {}
local reusableStuckDistances: { number } = {}
local reusableStuckPlayers: { number } = {}
local reusableStuckSectors: { number } = {}
local sentRemaining = 0
local sentOwed = 0
local nextRemainingAt = 0
-- Oldest first, and the kills counted since the last round was reached (OnRoundKilled).
local uncountedRounds: { TUncountedRound } = {}
local uncountedKills = 0
-- The way to the next boss (RoundCore.GetWayShare): which boss of the run it leads to, the round it starts after, the
-- bodies it takes (0: to count again, wayNeeded), the kills and game seconds on it, whether it is full (its boss coming
-- or up, until it falls) and the round its boss came in (0 until it has).
type TWay = {
	Number: number,
	StartRound: number,
	Needed: number,
	Kills: number,
	Seconds: number,
	IsDone: boolean,
	BossRound: number,
	-- The console filled it (FillWay), whatever wave is on.
	IsForced: boolean,
}
local WAY_STUB: TWay = {
	Number = 1,
	StartRound = 0,
	Needed = 0,
	Kills = 0,
	Seconds = 0,
	IsDone = false,
	BossRound = 0,
	IsForced = false,
}
local way: TWay = table.clone(WAY_STUB)
-- The game clock the way's seconds were last counted to, moved every frame.
local wayClockAt = 0
-- How many of the next countdowns after a clear are done away with (Rush).
local rushesLeft = 0
-- The bosses of this run that have fallen, and the rounds one came in (their clears pay its Gems; no event comes in
-- them).
local bossesFallen = 0
local bossRounds: { [number]: boolean } = {}
-- The rounds whose boss was killed: its Gems were paid at the kill (payBossGems), so their clear pays a wave's.
local bossGemsPaid: { [number]: boolean } = {}
-- Each round's size once it has opened (the rest are worked out for the party here), and the way last sent the HUD.
local roundSizes: { [number]: number } = {}
local sentWayNumber, sentWayKills, sentWayNeeded = -1, -1, -1
local nextWayAt = 0
-- The run past wave 20 for who stays (DeepCore), told as the run begins: whether it has it, and what makes the waves of a
-- squad behind the pace smaller. The game seconds of waves fought; those the newest wave opened at, its number and the
-- share of its bodies that came; the seconds the waves have lately taken and what the model's player takes them in; and
-- how many times its own Gold a body of the newest wave is worth.
type TDeep = {
	IsOn: boolean,
	Seconds: number,
	OpenedAt: number,
	OpenedRound: number,
	Share: number,
	Took: number,
	Model: number,
	Worth: number,
	-- The difficulties the crowd hunts by and the fight is paced by, from wave to wave (director.Raised): nil as chosen.
	Cunning: string?,
	Pressure: string?,
}
local DEEP_STUB: TDeep = {
	IsOn = false,
	Seconds = 0,
	OpenedAt = 0,
	OpenedRound = 0,
	Share = 1,
	Took = 0,
	Model = 0,
	Worth = 1,
	Cunning = nil,
	Pressure = nil,
}
local deep: TDeep = table.clone(DEEP_STUB)

local function isAutoSkip(player: Player): boolean
	local profile = DatabaseService.Get(player)
	return profile ~= nil and profile.Settings.IsAutoSkip
end

-- A boss on its way (its way is full) or up: no wave is skipped and no upgrade hand dealt until it falls. Its wave is
-- skipped like any other before then.
function RoundService.IsBossTime(): boolean
	return way.IsDone or next(bosses) ~= nil or next(loneBosses) ~= nil
end

-- Whether a boss came in `round` this run, or is to: a boss comes in whatever wave is on as its way fills, but on a map with
-- the deep waves on its own wave alone.
function RoundService.IsBossRound(round: number): boolean
	return bossRounds[round] == true or (deep.IsOn and round == DeepCore.BossWave(way.Number))
end

-- How many of this run's bosses have fallen.
function RoundService.BossesBeaten(): number
	return bossesFallen
end

-- Whether a boss has come and gone this run (or its turn passed with none to send): the next one is a long way off.
function RoundService.IsPastBoss(): boolean
	return way.Number > 1
end

-- A boss has fallen and its rest is owed or open (RestService's, its extraction included, until EndRest): no upgrade
-- pod comes until the players have picked whether to go.
function RoundService.IsRestTime(): boolean
	return isRestOwed or RoundService.State == ERoundState.Resting
end

-- Wave bodies still to come across the open rounds: the skip waits for them all (the user's, 2026-12-20, as Survive a
-- Million Monkeys: at the cap a wave holds until it has room to finish pouring in).
local function countOwed(): number
	local owed = 0
	for _, open in openRounds do
		owed += open.ToSpawn
	end

	return owed
end

local function canSkip(): boolean
	return RoundService.State == ERoundState.Fighting
		and countOwed() == 0
		and TimeCore.GameClock >= skipOpensAt
		and wavesHeldUntil == 0
		and not isRestOwed
		and not RoundService.IsBossTime()
end

local function setRestOwed(isOwed: boolean)
	if isRestOwed == isOwed then return end
	isRestOwed = isOwed
	ServerNetworkRounds.RestOwed.FireAll(isOwed)
end

-- Whether a rest owed opens now: nothing left open, and nothing holding it.
local function canRest(): boolean
	return isRestOwed and not openRounds[1] and not isRestHeld
end

-- Players counted toward SKIP WAVE: a vote, or auto-skip, which votes as soon as it opens. There is no vote during a
-- countdown: it always plays out.
local function countVotes(): (number, number)
	local isAutoCounted = canSkip()
	local count, needed = 0, 0
	for _, player in Players:GetPlayers() do
		needed += 1
		if votes[player] or (isAutoCounted and isAutoSkip(player)) then
			count += 1
		end
	end

	return count, needed
end

-- The next `count` waves cleared are followed at once, with no countdown: whoever holds a loan (LoanerService) has it for
-- seconds, and the first waves are gone in less. A wave skipped keeps its countdown, or a squad on auto-skip would have a
-- pile of waves on it.
function RoundService.Rush(count: number)
	rushesLeft = count
end

-- Bodies still to kill across the open rounds, spawned or still to come, bosses included.
local function countRemaining(): number
	local remaining = 0
	for _, open in openRounds do
		remaining += open.ToSpawn + open.Alive + (if open.IsBossPending then 1 else 0)
	end

	return remaining
end

-- The waves' bodies still to kill, and how many the newest wave brought.
function RoundService.WaveLeft(): (number, number)
	return countRemaining(), roundSizes[RoundService.Round] or 0
end

local function getBoss(bossNumber: number): TData.TEnemy?
	return RoundCore.GetBoss(bossNumber, RoundService.MapName, ENEMIES, EnemiesCore.HasModel, mission)
end

-- The boss the way leads to, or the one coming or up; nil on a map with none.
function RoundService.NextBoss(): TData.TEnemy?
	return getBoss(way.Number)
end

-- The run's mission from now on (nil for none; MissionsService's).
function RoundService.SetMission(data: TData.TMission?)
	mission = data
	RoundService.MissionName = if data then data.Name else nil
end

-- Boss `way.Number` has fallen (or its way ended with none, on a map without one): its rest is owed, and the way to the
-- next starts after `round`, the one it came in.
local function endWay(round: number)
	local nextNumber = way.Number + 1
	way = table.clone(WAY_STUB)
	way.Number = nextNumber
	way.StartRound = round
	setRestOwed(true)
end

-- The way is full: its boss comes in `open` (the wave being fought or opening) once the HUD has let it in, or waits
-- while held (HoldBossArrival).
local function attachBoss(open: TOpenRound)
	way.BossRound = open.Round
	bossRounds[open.Round] = true
	if not getBoss(way.Number) then
		endWay(open.Round)
		return
	end

	open.IsBossPending = true
	open.BossNumber = way.Number
	open.BossAt = if next(bossHolders) ~= nil then math.huge else TimeCore.GameClock + RoundCore.BOSS_ARRIVE_SECONDS
end

-- Skips the wave being fought into the next one's countdown once everyone counts; otherwise tells everyone the count.
local function checkVotes()
	if RoundService.State == ERoundState.Idle then return end
	local count, needed = countVotes()
	if needed == 0 or count < needed or not canSkip() then
		ServerNetworkRounds.Votes.FireAll(count, needed)
		return
	end

	RoundService.Prepare(RoundService.Round + 1)
end

-- The types owed to `round` as it opens, on top of any still held back: one that comes on set rounds (TEnemy.Visits), and one
-- of each drawn type whose first wave it is, as a rare one's own draw may leave it unseen for waves (a Nest Walker's first
-- wave had none half the time).
local function oweVisits(round: number)
	for _, enemyData in ALL_ENEMIES do
		local visits = enemyData.Visits
		local isDue = if visits
			then round >= visits.From and (round - visits.From) % visits.Every == 0
			else round == enemyData.IntroRound and enemyData.SpawnWeight > 0 and not enemyData.IsBoss
		if not isDue or not RoundCore.IsOnMap(enemyData, RoundService.MapName) then continue end
		if not SwitchesCore.IsEnemyOn(enemyData) then continue end
		if not visits then
			visitsOwed[enemyData.Id] = 1
			continue
		end
		-- Never more than may stand at once: a player who skips waves is not sent a queue of them.
		visitsOwed[enemyData.Id] =
			math.min((visitsOwed[enemyData.Id] or 0) + (if round >= visits.TwoFrom then 2 else 1), visits.Most)
	end
end

-- How many of the `size` bodies of `round` come, on a map with the deep waves: fewer for a squad behind the pace, each worth
-- as much more, so that its boss is on its wave and the way there is not long.
local function sizeForPace(round: number, size: number): number
	-- The last wave's time, against the model's for as many of its bodies. The first waves are mostly walking.
	local last = deep.OpenedRound
	if last >= Tune.PACE_FROM and last == round - 1 and not bossRounds[last] then
		local took = deep.Seconds - deep.OpenedAt - RoundCore.PREPARE_SECONDS
		deep.Took = deep.Took * Tune.PACE_KEPT + math.max(took, 0)
		deep.Model = deep.Model * Tune.PACE_KEPT + DeepCore.ModelSeconds(last) * deep.Share
	end
	local share: number = DeepCore.Surge(round)
	if deep.Model > 0 then
		local pace = math.max(deep.Took / deep.Model, 0.1)
		share = DeepCore.WaveShare(round, way.Number, way.Seconds, pace, RoundCore.PREPARE_SECONDS)
	end
	local count = math.max(math.floor(size * share + 0.5), 1)
	deep.OpenedAt = deep.Seconds
	deep.OpenedRound = round
	deep.Share = count / size
	-- The surge's bodies after a stay pay as any other, and a squad brought fewer is paid for those too.
	deep.Worth = math.max(size * DeepCore.Surge(round) / count, 1)
	return count
end

-- Opens the fight for RoundService.Round, beside any round a skip left open.
local function fight()
	local round = RoundService.Round
	RoundService.State = ERoundState.Fighting
	local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
	local pool: { TData.TEnemy } = {}
	-- Sized for the players who are playing (an idle one brings no bigger wave), and poured in as much faster.
	local squad = squadShare.Squad(Players:GetPlayers())
	local whole = RoundCore.GetCount(round, squad)
	local toSpawn = if newcomers.AreAll() then NewcomerCore.Bodies(round, whole) else whole
	bodyWorth = whole / toSpawn
	local bossDamage = damageScale
	if deep.IsOn then
		toSpawn = sizeForPace(round, toSpawn)
		local moreHealth, moreDamage = DeepCore.WaveScales(round)
		healthScale *= moreHealth
		damageScale *= moreDamage
		local cunning, pressure = DeepCore.Sharper(round)
		local hunts = director.Raised(RoundService.Difficulty, cunning)
		if hunts ~= (deep.Cunning or RoundService.Difficulty) then EnemyMovementService.SetDifficulty(hunts) end
		deep.Cunning = hunts
		deep.Pressure = director.Raised(RoundService.Difficulty, pressure)
	end
	squadPour = RoundCore.GetSquadScale(squad)
	uncountedRounds[#uncountedRounds + 1] = { Round = round, Size = toSpawn }
	roundSizes[round] = toSpawn
	way.Needed = 0
	local open: TOpenRound = {
		Round = round,
		ToSpawn = toSpawn,
		IsBossPending = false,
		BossNumber = 0,
		BossAt = math.huge,
		Alive = 0,
		HealthScale = healthScale,
		DamageScale = damageScale,
		BossDamage = bossDamage,
		SpeedScale = speedScale,
		Pool = pool,
		PoolWeight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, pool),
	}
	openRounds[#openRounds + 1] = open
	oweVisits(round)
	-- A way filled in the countdown: its boss comes in the wave the countdown was for.
	if way.IsDone and way.BossRound == 0 then attachBoss(open) end
	skipOpensAt = TimeCore.GameClock + RoundCore.GetSkipAfterSeconds(round)
	wasSkippable = canSkip()
	table.clear(votes)

	-- Reaching a round is recorded too: the hard map's gate may be set on reaching rather than clearing (GDD 8).
	local key = RoundService.RecordKey
	-- Something bought in the run raises the record and never the boards' figure (LeaderboardsCore.HoldBoard).
	local isBought = PurchasesService.HasSoldForRun()
	local isUnsaved = unsavedRun.IsOn
	for _, player in Players:GetPlayers() do
		if isUnsaved or lateJoiners[player] or runCheats.IsMarked(player) then continue end
		DatabaseService.Update(player, function(profile)
			local record: TProfile.TRecord = profile.Records[key] or { HighestReached = 0, HighestCompleted = 0 }
			if record.HighestReached >= round then return false end
			LeaderboardsCore.HoldBoard(record)
			record.HighestReached = round
			if not isBought then record.BoardWave = math.max(record.BoardWave or 0, round) end
			profile.Records[key] = record
			return true
		end)
	end

	sentRemaining = countRemaining()
	-- The client takes the whole count as owed until the first Remaining: the skip shows shut as the wave opens.
	sentOwed = sentRemaining
	ServerNetworkRounds.Started.FireAll(round, sentRemaining, RoundCore.GetSkipAfterSeconds(round))
	RoundService.OnRoundStarted:Fire(round)
	-- A wave everyone skips as it opens (an early one, on auto-skip) goes into the next countdown on this frame: both
	-- events reach clients in one packet, so the HUD never drops the boss strip in for a wave gone a frame later.
	checkVotes()
end

-- Opens the preparation before `round`: its countdown, after a clear or a skip alike. None with a boss coming or up
-- (a console boss, as a wave clears): one frame of countdown would tuck the boss strip away and drop it back in.
function RoundService.Prepare(round: number)
	RoundService.Round = round
	if RoundService.IsBossTime() then
		fight()
		return
	end

	-- Only with nothing left open: what a wave skipped into the boss's left on the map is fought out first.
	if canRest() then
		setRestOwed(false)
		RoundService.State = ERoundState.Resting
		table.clear(votes)
		spawnAccumulator = 0
		RoundService.OnRestStarted:Fire(round)
		return
	end

	RoundService.State = ERoundState.Preparing
	table.clear(votes)
	spawnAccumulator = 0
	local seconds = RoundCore.PREPARE_SECONDS + math.max(wavesHeldUntil - TimeCore.GameClock, 0)
	prepareEndsAt = TimeCore.GameClock + seconds
	ServerNetworkRounds.Preparing.FireAll(round, seconds)
	checkVotes()
end

-- No wave is skipped and none opens until game clock `untilAt` (0: let go): a countdown already running, or one that
-- starts meanwhile, runs to it and then its own length; let go early, the countdown is cut back to its own length.
-- An event that stands as the fight of its own (the Crystal Siege) holds them.
function RoundService.HoldWaves(untilAt: number)
	wavesHeldUntil = untilAt
	if RoundService.State ~= ERoundState.Preparing then return end
	local now = TimeCore.GameClock
	local endsAt = if untilAt > 0
		then math.max(prepareEndsAt, untilAt + RoundCore.PREPARE_SECONDS)
		else math.min(prepareEndsAt, now + RoundCore.PREPARE_SECONDS)
	if endsAt == prepareEndsAt then return end
	prepareEndsAt = endsAt
	local round = RoundService.Round
	ServerNetworkRounds.Preparing.FireAll(round, endsAt - now)
end

-- Nothing open and every wave before `round` counted as cleared (unpaid), as a run killing fast stands in front of
-- `round`: a boss every BOSS_EVERY waves fallen before it, the waves since made on the way to the next. The caller
-- clears the bodies first (EnemiesService.ClearAll).
local function resetTo(round: number)
	RoundService.Stop()
	deep.IsOn = DeepCore.IsOn(RoundService.MapName)
	RoundService.LastCleared = round - 1
	bossesFallen = (round - 1) // RoundCore.BOSS_EVERY
	way.Number = bossesFallen + 1
	way.StartRound = bossesFallen * RoundCore.BOSS_EVERY
	local playerCount = squadShare.Squad(Players:GetPlayers())
	for skipped = way.StartRound + 1, round - 1 do
		local size = RoundCore.GetCount(skipped, playerCount)
		roundSizes[skipped] = size
		way.Kills += size
	end
end

-- The console's `deep`: the run stands in front of `round` with nothing open, as at the end of the rest before it, until
-- whoever asked lets it go on (EndRest). The caller clears the bodies first.
function RoundService.HoldAt(round: number)
	resetTo(round)
	RoundService.Round = round
	RoundService.State = ERoundState.Resting
	spawnAccumulator = 0
end

-- The console's `rest`: the rest after a boss opens now, as if one had just fallen and its wave was cleared, in front
-- of the wave a countdown was running for or the one after the wave being fought. Nothing stays open: a wave still
-- open would come back under its own number as the rest ends.
function RoundService.Rest()
	local state = RoundService.State
	if state == ERoundState.Resting then return end
	local round = if state == ERoundState.Preparing then RoundService.Round else RoundService.Round + 1
	resetTo(round)
	RoundService.Round = round
	RoundService.State = ERoundState.Resting
	spawnAccumulator = 0
	RoundService.OnRestStarted:Fire(round)
end

-- The run's mission is done with its boss gone already: a rest as after a boss, once nothing is left open. In a countdown with nothing open it
-- comes now, in front of the wave that was counted down to.
function RoundService.OweRest()
	if RoundService.State == ERoundState.Idle or RoundService.State == ERoundState.Resting then return end
	setRestOwed(true)
end

-- A rest owed waits while held: an event or the upgrade pod is still on the map (EventsService). A mission's end can
-- owe one with either about; the waves go on meanwhile.
function RoundService.HoldRestArrival(isHeld: boolean)
	isRestHeld = isHeld
end

-- The last boss's ending plays (DeepService's TheEnd): nothing pours in, what its waves still owed is let go of, and they are not
-- over, nor the rest open, until it is done.
function RoundService.SetEnding(isOn: boolean)
	isEnding = isOn
	if not isOn then return end
	for _, open in openRounds do
		open.ToSpawn = 0
	end
end

-- The rest is over: the countdown before the round it opened in front of.
function RoundService.EndRest()
	if RoundService.State ~= ERoundState.Resting then return end
	RoundService.Prepare(RoundService.Round)
end

-- The console's `nextwave`: the next wave opens now, with no countdown. One being fought stays open beside it, as a
-- skip leaves it.
function RoundService.StartNext()
	if RoundService.State == ERoundState.Fighting then RoundService.Prepare(RoundService.Round + 1) end
	if RoundService.State == ERoundState.Preparing then fight() end
end

-- A boss whose way is done waits while held, and comes BOSS_ARRIVE_SECONDS after it is let go: an event running or its
-- end's show playing holds it (EventsService), so the boss never cuts an event or its prize short and the two never
-- share the bar. Still its boss time
-- (IsBossTime): no wave is skipped and no pod comes while it waits. `holder`: whose hold it is (nil: the events'); he comes
-- once nobody holds him.
function RoundService.HoldBossArrival(isHeld: boolean, holder: string?)
	local key = holder or EVENTS_HOLD
	if (bossHolders[key] == true) == isHeld then return end
	bossHolders[key] = if isHeld then true else nil
	if isHeld then
		-- One already on his way waits too.
		for _, open in openRounds do
			if open.IsBossPending then open.BossAt = math.huge end
		end
		return
	end
	if next(bossHolders) ~= nil then return end
	for _, open in openRounds do
		if open.IsBossPending and open.BossAt == math.huge then
			open.BossAt = TimeCore.GameClock + RoundCore.BOSS_ARRIVE_SECONDS
		end
	end
end

-- The number in the run of the boss due in the wave being fought and not here yet, and whether anything but the tide (DeepService),
-- which holds a giant while it tells of him, keeps him away. nil: none is due.
function RoundService.BossDue(): (number?, boolean)
	for _, open in openRounds do
		if not open.IsBossPending then continue end
		for holder in bossHolders do
			if holder ~= "Tide" then return open.BossNumber, true end
		end
		return open.BossNumber, false
	end
	return nil, false
end

-- Whether the wave is fought out and stays open for an event or a loaner alone: nothing of it stands or is still to pour in,
-- and its boss waits for them (HoldBossArrival) and for nothing else. Both can be on: each asks this and ends, neither waiting on the other.
function RoundService.IsWaitingForEvent(): boolean
	if RoundService.State ~= ERoundState.Fighting or next(loneBosses) ~= nil or countOwed() > 0 then return false end
	local isHeld = false
	for _, open in openRounds do
		if open.Alive > 0 then return false end
		if open.IsBossPending and open.BossAt == math.huge then isHeld = true end
	end
	if not isHeld then return false end
	for each in bossHolders do
		if not ENDS_EARLY[each] then return false end
	end
	return true
end

-- A boss up outside any round holds the run: no bodies pour in and no wave is skipped until it falls.
function RoundService.HoldForBoss(enemyEntity: jecs.Entity<any>)
	loneBosses[enemyEntity] = true
end

-- Whether `player` came into this run after its first wave (lateJoiners).
function RoundService.IsLateJoiner(player: Player): boolean
	return lateJoiners[player] == true
end

-- Catches a late joiner up on the way to the next boss, which is otherwise sent only as it moves.
function RoundService.SendWay(player: Player)
	if sentWayNeeded < 0 then return end
	ServerNetworkRounds.BossWay.Fire(player, sentWayNumber, sentWayKills, sentWayNeeded)
end

-- Catches a player who came into a running match up on the round: the countdown with what is left of it, or the
-- fight with the bodies still to kill, and the way to the next boss. The skip vote's count, which now needs them too,
-- goes to everybody.
function RoundService.SendState(player: Player)
	local state = RoundService.State
	if state == ERoundState.Idle then return end
	local round = RoundService.Round
	if state == ERoundState.Preparing then
		local left = math.max(prepareEndsAt - TimeCore.GameClock, 0)
		ServerNetworkRounds.Preparing.Fire(player, round, left)
	elseif state == ERoundState.Fighting then
		local skipIn = math.max(skipOpensAt - TimeCore.GameClock, 0)
		ServerNetworkRounds.Started.Fire(player, round, countRemaining(), skipIn)
	end

	RoundService.SendWay(player)
	if isRestOwed then ServerNetworkRounds.RestOwed.Fire(player, true) end
	checkVotes()
end

local function openRun()
	RoundService.LastCleared = 0
	table.clear(lateJoiners)
	deep.IsOn = DeepCore.IsOn(RoundService.MapName)
	RoundService.OnRunBegan:Fire()
end

-- A new run, from round 1 (its first wave out already: BeginStanding).
function RoundService.Begin()
	openRun()
	RoundService.Prepare(1)
end

function RoundService.Stop()
	RoundService.State = ERoundState.Idle
	table.clear(openRounds)
	table.clear(visitsOwed)
	table.clear(roundOf)
	table.clear(bosses)
	table.clear(burrowing)
	table.clear(goingBack)
	pourCap, pourEvery, nextPourAt, thinUntil = nil, 0, 0, 0
	flowWatch = crowdFlow.NewWatch()
	table.clear(reusableFlowCounts)
	table.clear(steadyRuns)
	table.clear(paces)
	table.clear(surges)
	table.clear(standing)
	wavePour = 1
	squadPour = 1
	table.clear(loneBosses)
	table.clear(votes)
	table.clear(uncountedRounds)
	uncountedKills = 0
	way = table.clone(WAY_STUB)
	if deep.Cunning then EnemyMovementService.SetDifficulty(RoundService.Difficulty) end
	deep = table.clone(DEEP_STUB)
	bossesFallen = 0
	table.clear(bossRounds)
	table.clear(bossGemsPaid)
	table.clear(roundSizes)
	sentWayNumber, sentWayKills, sentWayNeeded = -1, -1, -1
	wavesHeldUntil = 0
	rushesLeft = 0
	setRestOwed(false)
	-- The next run's clock starts over: a time left from this one would keep the boss's way and the bodies left unsent
	-- until the new run had lasted as long.
	nextShareAt = 0
	nextWayAt = 0
	nextRemainingAt = 0
	squadShare.Clear()
end

-- The console's `wave`: the run goes on from `round`'s countdown (resetTo).
function RoundService.JumpTo(round: number)
	resetTo(round)
	RoundService.OnJumped:Fire(round)
	RoundService.Prepare(round)
end

-- The highest floor at (x, z) the player's field reaches: a roof, a canopy or a ledge nothing climbs to would hold the
-- body there for the whole wave. Before the field's first flood, the highest floor.
local function pickReachableFloor(nav: ArenaCore.TNavGrid, field: NavService.TNavField?, x: number, z: number): number?
	local node = ArenaCore.NodeAt(nav, x, math.huge, z, 0)
	while node ~= ArenaCore.NO_NODE do
		local y = ArenaCore.NodeHeight(nav, node)
		if
			buffer.readu8(NavService.Blocked, node) == 0
			and (not field or not field.IsReady or buffer.readu32(field.Dist, node * 4) ~= NavService.INF)
		then
			return y
		end
		node = ArenaCore.NodeAt(nav, x, y - 0.01, z, 0)
	end

	return nil
end

-- Every standing player's root and character id into reusableRoots and reusableRootIds, at one index; how many.
local function gatherRoots(): number
	table.clear(reusableRoots)
	table.clear(reusableRootIds)
	table.clear(reusableRootPlayers)
	local count = 0
	for characterEntity, rootPart, instanceId in CharactersQuery do
		count += 1
		reusableRoots[count] = rootPart
		reusableRootIds[count] = instanceId
		reusableRootPlayers[count] = getPlayerFromCharacterEntity(characterEntity)
	end

	return count
end

-- The difficulty's director tune.
local function paceTune(): director.TDirectorTune
	return director.ByDifficulty[deep.Pressure or RoundService.Difficulty] or director.ByDifficulty.Normal
end

local function paceOf(player: Player): director.TPlayer
	local known = paces[player]
	if known then return known end
	local pace = director.NewPlayer()
	paces[player] = pace

	return pace
end

-- A standing player for a wave's body to come on round (an index into the roots gathered, `count` of them): picked
-- by how fast their pace pours, so the wave goes round a player resting far less than round one it is not troubling.
local function pickPacedRoot(count: number): number
	local tune = paceTune()
	local total = 0
	for i = 1, count do
		local player = reusableRootPlayers[i]
		total += if player then director.Pour(paceOf(player), tune) else 1
	end
	local at = random:NextNumber(0, total)
	for i = 1, count do
		local player = reusableRootPlayers[i]
		at -= if player then director.Pour(paceOf(player), tune) else 1
		if at <= 0 then return i end
	end

	return count
end

-- On a ring around one living player, on a floor that leads to them: enemies come to the players, wherever they are,
-- and drop in where they land (EnemiesController's arrival).
local function pickSpawnPosition(minRadius: number?, maxRadius: number?, isPaced: boolean?): vector?
	local count = gatherRoots()
	if count == 0 then return nil end
	local pick = if isPaced then pickPacedRoot(count) else random:NextInteger(1, count)
	local center = reusableRoots[pick].Position
	local field = NavService.CharacterFields[reusableRootIds[pick]]
	local nav = ArenaCore.Nav

	for _ = 1, Tune.SPAWN_TRIES do
		local angle = random:NextNumber(0, 2 * math.pi)
		local radius = random:NextNumber(minRadius or Tune.RING_MIN_RADIUS, maxRadius or Tune.RING_MAX_RADIUS)
		local x = center.X + math.cos(angle) * radius
		local z = center.Z + math.sin(angle) * radius
		local floorY = if nav then pickReachableFloor(nav, field, x, z) else ArenaCore.FlatY
		if floorY then return vector.create(x, floorY, z) end
	end

	return nil
end

-- `minRadius` to `maxRadius` round a standing player's `center`, the way round them the crowd is thinnest and their
-- run heads (crowdFlow.PickWay), on a floor that leads to them: where a body stuck behind the crowd comes up.
local function pickFlowSpot(center: vector, characterId: number, minRadius: number, maxRadius: number): vector?
	crowdFlow.Count(reusableCounts, center, EnemyPositionsQuery)
	table.clear(reusableRefused)
	local run = steadyRuns[characterId]
	local field = NavService.CharacterFields[characterId]
	local nav = ArenaCore.Nav

	for _ = 1, Tune.SPAWN_TRIES do
		local angle, sector = crowdFlow.PickWay(reusableCounts, run, random, reusableRefused)
		if not angle or not sector then return nil end
		local radius = random:NextNumber(minRadius, maxRadius)
		local x = center.x + math.cos(angle) * radius
		local z = center.z + math.sin(angle) * radius
		local floorY = if nav then pickReachableFloor(nav, field, x, z) else ArenaCore.FlatY
		if floorY then return vector.create(x, floorY, z) end
		reusableRefused[sector] = true
	end

	return nil
end

-- A floor `minRadius` to `maxRadius` flat studs from a random standing player that leads to them, as a wave's bodies
-- come on (an event's): nil with nobody standing or no floor found.
function RoundService.PickSpawnPosition(minRadius: number, maxRadius: number): vector?
	return pickSpawnPosition(minRadius, maxRadius)
end

-- A wave's body is taken out (no death, no pay, no kill counted) and put back in its wave's queue. Off the round before the
-- removal, so OnEnemyRemoving counts no kill: the body is owed again, not gone.
local function putBack(enemyEntity: jecs.Entity<any>)
	local open = roundOf[enemyEntity]
	roundOf[enemyEntity] = nil
	open.Alive -= 1
	open.ToSpawn += 1
	EnemiesService.Remove(enemyEntity, true)
end

-- `missing` of the waves' bodies are put back. Which: MakeRoom.
local function takeBack(missing: number)
	table.clear(reusableRootPositions)
	for _, rootPart in CharactersQuery do
		reusableRootPositions[#reusableRootPositions + 1] = rootPart.Position
	end
	local clearSq = Tune.RECYCLE_CLEAR_STUDS * Tune.RECYCLE_CLEAR_STUDS

	local found = 0
	for enemyEntity in roundOf do
		if bosses[enemyEntity] then continue end
		local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not instanceId or not position or not enemyData then continue end
		local nearestSq = math.huge
		for _, rootPosition in reusableRootPositions do
			local offset = position - rootPosition
			nearestSq = math.min(nearestSq, vector.dot(offset, offset))
		end
		local isFar = nearestSq >= clearSq
		local tier = 1
		if (EnemyWorld:get(enemyEntity, Components.AttackWindup) or 0) > 0 then
			tier = 0
		elseif isFar and not AOIService.IsShown(instanceId) then
			tier = 3
		elseif isFar then
			local view = EnemiesCore.ViewSphere(enemyData)
			if not AOIService.IsSeen(instanceId, position.x, position.y + view.x, position.z, view.y) then tier = 2 end
		end
		found += 1
		reusableRecycled[found] = enemyEntity
		reusableTiers[found] = tier
		reusableDistancesSq[found] = nearestSq
	end

	-- A pick of the best each time, not a sort: an event asks for one to a few of up to 255.
	for _ = 1, math.min(missing, found) do
		local best, bestTier, bestSq = 0, -1, -1
		for i = 1, found do
			local tier, distanceSq = reusableTiers[i], reusableDistancesSq[i]
			if tier > bestTier or (tier == bestTier and distanceSq > bestSq) then
				best, bestTier, bestSq = i, tier, distanceSq
			end
		end
		-- Taken: under every tier, so the next pick passes it.
		reusableTiers[best] = -2
		putBack(reusableRecycled[best])
	end
end

-- Room for `count` more bodies now, for an event (PlanEvents.md section 10): past the cap, wave bodies are taken out
-- (no death, no pay, no kill counted) and put back in their wave's queue, to come on again later from its ring. At the
-- cap there are always wave bodies, so it always takes one; never a boss. Best first: one no client holds and far from
-- every player, then one out of every camera and far, then any other, and last one winding up a blow (its warning is
-- on the floor); the farthest first within each. Returns whether `count` bodies fit now (false only with no wave body
-- alive: a console horde).
function RoundService.MakeRoom(count: number): boolean
	local missing = EnemiesService.GetCount() + count - EnemiesService.MAX_ALIVE
	if missing > 0 then takeBack(missing) end

	return EnemiesService.GetCount() + count <= EnemiesService.MAX_ALIVE
end

-- How many more of the waves' bodies the cap lets come now.
local function capRoom(): number
	local most = pourCap
	if not most then return math.huge end
	local crowd = 0
	for _, open in openRounds do
		crowd += open.Alive
	end
	for enemyEntity in bosses do
		if roundOf[enemyEntity] then
			crowd -= 1
		end
	end
	return most - crowd
end

-- Whether the cap lets another in now.
local function canPour(): boolean
	return capRoom() > 0 and (pourEvery <= 0 or TimeCore.GameClock >= nextPourAt)
end

-- No more than `most` of the waves' bodies are let stand at once from now on, nil for as many as fit: what is owed is owed until
-- there is room (a giant's fight on platforms, where nobody can run from a crowd). `every`: the seconds between two that come meanwhile
-- (none: as fast as ever). `thinSeconds`: those over it already are owed again within so long (thinCrowd).
function RoundService.CapPour(most: number?, every: number?, thinSeconds: number?)
	pourCap, pourEvery = most, every or 0
	if thinSeconds then
		thinUntil = TimeCore.GameClock + thinSeconds
	elseif not most then
		thinUntil = 0
	end
end

local function track(open: TOpenRound, enemyEntity: jecs.Entity<any>?)
	if not enemyEntity then return end
	open.Alive += 1
	roundOf[enemyEntity] = open
end

-- Every round reached by the kills counted (OnRoundKilled), oldest first.
local function countRoundsKilled()
	local oldest = uncountedRounds[1]
	while oldest and uncountedKills >= oldest.Size do
		table.remove(uncountedRounds, 1)
		uncountedKills -= oldest.Size
		RoundService.OnRoundKilled:Fire(oldest.Round)
		oldest = uncountedRounds[1]
	end
end

-- A boss comes once its way is full and the HUD has let it in (attachBoss), then plays its intro (BossIntroService),
-- and the rest of the wave it came in goes on pouring in through its fight (the user's, 2026-12-20, as Survive a Million
-- Monkeys: the skip waits for a wave to finish spawning, so only that one wave is ever owed). The upgrade pod takes off
-- for it (UpgradesService).
local function spawnBosses()
	local isRolling = EnemiesService.IsBlastRolling()
	for _, open in openRounds do
		-- A blast over the whole crowd fills his way as it rolls: his entrance waits for the last of them to fall.
		if isRolling and open.IsBossPending then
			open.BossAt = math.max(open.BossAt, TimeCore.GameClock + Tune.BLAST_SETTLE_SECONDS)
		end
		if not open.IsBossPending or TimeCore.GameClock < open.BossAt then continue end
		if not EnemiesService.HasRoom() then return end
		local boss = getBoss(open.BossNumber)
		if not boss then
			-- Every boss of the map switched off since it was due: its way is done without one, as attachBoss does.
			open.IsBossPending = false
			endWay(open.Round)
			continue
		end

		local playerCount = #Players:GetPlayers()
		local bossHealth = RoundCore.GetBossHealthScale(open.Round, playerCount)
		local enemyEntity = BossIntroService.Arrive(boss.Id, bossHealth, open.BossDamage)
		if not enemyEntity then
			-- Nowhere to stage it (nobody standing): the old way in, on the spawn ring.
			local position = pickSpawnPosition()
			if not position then continue end
			local _, entity = EnemiesService.Spawn(boss.Id, position, bossHealth, open.BossDamage, 1)
			enemyEntity = entity
		end

		track(open, enemyEntity)
		if enemyEntity then
			bosses[enemyEntity] = true
			EnemyWorld:set(enemyEntity, Components.SummonScale, RoundCore.GetSummonHealthScale(open.Round, playerCount))
		end
		open.IsBossPending = false
	end
end

-- The form a wave body of `enemyData` comes with on `round` (BannerCore): the Banner Bearer's standard one in CHANCE_IN
-- for a type that can bear it, from FROM_ROUND, while fewer than MOST carry one; else none (0).
local function rollForm(enemyData: TData.TEnemy, round: number): number
	if round < BannerCore.FROM_ROUND or not BannerCore.CanBear(enemyData) then return 0 end
	if random:NextInteger(1, BannerCore.CHANCE_IN) ~= 1 then return 0 end
	local bearers = 0
	for _ in BearersQuery do
		bearers += 1
	end

	return if bearers < BannerCore.MOST then BannerCore.FORM else 0
end

-- The next body of `open`: one of a type owed a visit when nothing holds it (none with a boss coming or up, whose own
-- guards it may be), else a draw from the wave's pool.
local function nextBody(open: TOpenRound): TData.TEnemy?
	if next(visitsOwed) ~= nil and not RoundService.IsBossTime() then
		for dataId, owed in visitsOwed do
			local enemyData = ENEMIES[dataId]
			local most = if enemyData.Visits then enemyData.Visits.Most else enemyData.MostAlive
			if most and EnemiesService.CountOf(dataId) >= most then continue end
			visitsOwed[dataId] = if owed > 1 then owed - 1 else nil
			return enemyData
		end
	end

	return EnemiesService.Room(RoundCore.Draw(open.Pool, open.PoolWeight, random:NextNumber()), open.Pool)
end

-- What walking to each of the `count` players gathered costs from everywhere, flooded now: their own fields are of where they
-- stood before they landed.
local function walksTo(count: number): { buffer }
	local walks: { buffer } = {}
	local nav = ArenaCore.Nav
	if not nav then return walks end
	for player = 1, count do
		local at = reusableRoots[player].Position
		local node = ArenaCore.NodeAt(nav, at.X, at.Y, at.Z, 0)
		if node ~= ArenaCore.NO_NODE then table.insert(walks, NavService.DistTo(nav, node)) end
	end

	return walks
end

-- Whether a body at `spot` has STAND_CLEAR to walk to every player gathered (`walks`), and a way to them.
local function isFarOff(spot: vector, count: number, walks: { buffer }): boolean
	for player = 1, count do
		local at = reusableRoots[player].Position
		local dx, dz = at.X - spot.x, at.Z - spot.z
		if dx * dx + dz * dz < Tune.STAND_NEAR * Tune.STAND_NEAR then return false end
	end
	local nav = ArenaCore.Nav
	if not nav then return true end
	local node = ArenaCore.NodeAt(nav, spot.x, spot.y + 0.5, spot.z, 0)
	if node == ArenaCore.NO_NODE then return false end
	for _, walk in walks do
		local cost = buffer.readu32(walk, node * 4)
		if cost == NavService.INF then return false end
		if cost * ArenaCore.CELL_SIZE / ArenaCore.COST_ORTHOGONAL < Tune.STAND_CLEAR then return false end
	end

	return true
end

-- The open floor nearest `at` for a body to stand on, off those in `taken` and far from the players (isFarOff); nil with
-- none in STAND_FAR.
local function pickStand(at: Vector3, taken: { vector }, count: number, walks: { buffer }): vector?
	local nav = ArenaCore.Nav
	for reach = 0, Tune.STAND_FAR, Tune.STAND_STEP do
		local sides = if reach == 0 then 1 else Tune.STAND_SIDES
		for i = 1, sides do
			local angle = i / sides * 2 * math.pi
			local x, z = at.X + math.cos(angle) * reach, at.Z + math.sin(angle) * reach
			local floorY = if nav then pickReachableFloor(nav, nil, x, z) else ArenaCore.FlatY
			local spot = if floorY then vector.create(x, floorY, z) else nil
			if not spot or not Foot.IsOpen(spot, Tune.STAND_OPEN) then continue end
			local isClear = true
			for _, other in taken do
				if vector.magnitude(other - spot) < Tune.STAND_GAP then
					isClear = false
					break
				end
			end
			if isClear and isFarOff(spot, count, walks) then return spot end
		end
	end

	return nil
end

-- A new run whose opening scene showed its first wave come out of the floor: that wave is on at once, with no countdown,
-- its first bodies up already for everybody, as near where the scene left them (`stands`, in the world) as leaves the squad
-- room to breathe: STAND_CLEAR to walk, and they stand STAND_STILL seconds before they come. Called once the squad is stood
-- where it lands. One with no floor for it, and the rest of the wave, pour in as any wave's.
function RoundService.BeginStanding(stands: { StoryScenesCore.TStand })
	openRun()
	RoundService.Round = 1
	fight()
	local open = openRounds[1]
	if not open then return end

	CharacterService.ShieldAll(Tune.STAND_SHIELD_SECONDS)
	local count = gatherRoots()
	local walks = walksTo(count)
	local taken: { vector } = {}
	standingUntil = TimeCore.GameClock + Tune.STAND_STILL
	for _, stand in stands do
		if open.ToSpawn <= 0 or not EnemiesService.HasRoom() then break end
		local spot = pickStand(stand.At, taken, count, walks)
		if not spot then continue end
		local own = if stand.Id then ENEMIES[stand.Id] else nil
		local enemyData = if own and SwitchesCore.IsEnemyOn(own) then own else nextBody(open)
		if not enemyData then break end
		local instanceId, enemyEntity =
			EnemiesService.Spawn(enemyData.Id, spot, open.HealthScale, open.DamageScale, open.SpeedScale, 0, true)
		if not instanceId or not enemyEntity then break end
		table.insert(taken, spot)
		-- Wherever each camera is under the black: one told of later would come into the picture out of nothing.
		EnemiesService.ShowBodyToEveryone(instanceId)
		EnemyMovementService.Lock(enemyEntity, EnemyWorld:get(enemyEntity, Components.Yaw) or 0)
		table.insert(standing, enemyEntity)
		track(open, enemyEntity)
		open.ToSpawn -= 1
	end
end

-- Those an opening left standing come on once their time is up.
local function stepStanding()
	if #standing == 0 or TimeCore.GameClock < standingUntil then return end
	for _, enemyEntity in standing do
		EnemyMovementService.Lock(enemyEntity, nil)
	end
	table.clear(standing)
end

-- Oldest round first, so a skipped wave finishes pouring in before the next one starts.
local function spawnBodies(dt: number)
	-- Nothing to pour: no banked burst for the next wave either.
	if countOwed() == 0 then
		spawnAccumulator = 0
		return
	end

	spawnAccumulator += TimeCore.GetDeltaTime(dt) * RoundCore.SPAWNS_PER_SECOND * wavePour * squadPour
	for _, open in openRounds do
		while spawnAccumulator >= 1 and open.ToSpawn > 0 and EnemiesService.HasRoom() and canPour() do
			local position = pickSpawnPosition(nil, nil, true)
			local enemyData = if position then nextBody(open) else nil
			if not enemyData or not position then break end
			local form = rollForm(enemyData, open.Round)
			local _, enemyEntity =
				EnemiesService.Spawn(enemyData.Id, position, open.HealthScale, open.DamageScale, open.SpeedScale, form)
			track(open, enemyEntity)
			nextPourAt = TimeCore.GameClock + pourEvery
			spawnAccumulator -= 1
			open.ToSpawn -= 1
		end
	end

	-- Held at the cap: no banked burst for the moment room opens.
	if not EnemiesService.HasRoom() or not canPour() then spawnAccumulator = math.min(spawnAccumulator, 1) end
end

-- The standing player nearest `position` (an index into the roots gathered, `count` of them) and the flat distance.
local function nearestRoot(position: vector, count: number): (number, number)
	local nearest, nearestSq = 1, math.huge
	for i = 1, count do
		local at = reusableRoots[i].Position
		local dx, dz = position.x - at.X, position.z - at.Z
		local dd = dx * dx + dz * dz
		if dd < nearestSq then
			nearest, nearestSq = i, dd
		end
	end

	return nearest, math.sqrt(nearestSq)
end

-- A body under the floor comes up near its nearest standing player, the thin way (pickFlowSpot); where it went down
-- when nowhere is found (nobody standing, no floor).
local function bringUp(enemyEntity: jecs.Entity<any>)
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	if not position then return end
	local spot: vector? = nil
	local count = gatherRoots()
	if count > 0 then
		local nearest = nearestRoot(position, count)
		local at = reusableRoots[nearest].Position
		local player = reusableRootPlayers[nearest]
		-- A player resting gets it back on the spawn ring, out of their way.
		local isNear = not player or director.TakesBodiesUp(paceOf(player))
		local minRadius = if isNear then Tune.UP_MIN_RADIUS else Tune.RING_MIN_RADIUS
		local maxRadius = if isNear then Tune.UP_MAX_RADIUS else Tune.RING_MAX_RADIUS
		spot = pickFlowSpot(vector.create(at.X, at.Y, at.Z), reusableRootIds[nearest], minRadius, maxRadius)
	end

	EnemiesService.Resurface(enemyEntity, spot or position)
end

-- Whether a body is free to be taken under: a wave body of a type that climbs out of the floor, on foot, not climbing
-- out, winding up a blow or under already.
local function isTakeable(enemyEntity: jecs.Entity<any>): boolean
	if bosses[enemyEntity] or burrowing[enemyEntity] then return false end
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	if not enemyData or not enemyData.RiseSeconds or enemyData.Flight or enemyData.StandOff then return false end

	return (EnemyWorld:get(enemyEntity, Components.AttackWindup) or 0) <= 0
end

-- Whether a body that keeps its distance has stood to no use for so long that not even walking at its target freed it
-- (enemiesUpdate's `idle`): nothing is left but to go under and climb out elsewhere, as the bodies behind a crowd do.
local function isStranded(enemyEntity: jecs.Entity<any>): boolean
	if bosses[enemyEntity] or burrowing[enemyEntity] then return false end
	local record = EnemiesSpatialHash.Records[enemyEntity] :: any
	if not record or (record.idle or 0) < Tune.STRANDED_TICKS then return false end
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	return enemyData ~= nil and enemyData.RiseSeconds ~= nil and enemyData.StandOff ~= nil
end

-- Under the floor now, to come up again (flowCrowd); one no client holds goes straight up.
local function takeUnder(enemyEntity: jecs.Entity<any>, now: number)
	crowdFlow.Forget(flowWatch, enemyEntity)
	local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data) :: TData.TEnemy
	if instanceId and AOIService.IsShown(instanceId) then
		local seconds = enemyData.BurrowSeconds or EnemiesCore.BURROW_SECONDS
		EnemiesService.Burrow(enemyEntity, seconds)
		burrowing[enemyEntity] = now + seconds
	else
		bringUp(enemyEntity)
	end
end

-- What is up over the cap goes, a few at a time (CapPour): the farthest that nobody sees at once, and the rest under the floor as
-- the crowd does, evenly over the time there is. Nobody near dead goes: whose kill it is has earned it.
local function thinCrowd()
	local now = TimeCore.GameClock
	local under = 0
	for enemyEntity, at in goingBack do
		if now < at then
			under += 1
			continue
		end
		goingBack[enemyEntity] = nil
		if roundOf[enemyEntity] then putBack(enemyEntity) end
	end
	if now >= thinUntil or now < nextThinAt then return end
	nextThinAt = now + Tune.THIN_SECONDS
	local over = -capRoom() - under
	if over <= 0 then return end

	local count = gatherRoots()
	local clearSq = Tune.RECYCLE_CLEAR_STUDS * Tune.RECYCLE_CLEAR_STUDS
	local found = 0
	for enemyEntity in roundOf do
		if bosses[enemyEntity] or burrowing[enemyEntity] then continue end
		local instanceId = EnemyWorld:get(enemyEntity, Components.InstanceId)
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not instanceId or not position or not enemyData then continue end
		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0
		local full = EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
		if health < full * Tune.THIN_HEALTH then continue end
		local _, distance = nearestRoot(position, count)
		local view = EnemiesCore.ViewSphere(enemyData)
		local isUnseen = distance * distance >= clearSq
			and not (
				AOIService.IsShown(instanceId)
				and AOIService.IsSeen(instanceId, position.x, position.y + view.x, position.z, view.y)
			)
		if not isUnseen and not isTakeable(enemyEntity) then continue end
		found += 1
		reusableRecycled[found] = enemyEntity
		reusableTiers[found] = if isUnseen then 1 else 0
		reusableDistancesSq[found] = distance
	end

	-- Of those seen, as many as keep it even to the end.
	local passes = math.max(math.ceil((thinUntil - now) / Tune.THIN_SECONDS), 1)
	local seenLeft: number? = nil
	for _ = 1, math.min(over, found) do
		local best, bestTier, bestDistance = 0, -1, -1
		for i = 1, found do
			local tier, distance = reusableTiers[i], reusableDistancesSq[i]
			if tier > bestTier or (tier == bestTier and distance > bestDistance) then
				best, bestTier, bestDistance = i, tier, distance
			end
		end
		reusableTiers[best] = -2
		local enemyEntity = reusableRecycled[best]
		over -= 1
		if bestTier == 1 then
			putBack(enemyEntity)
			continue
		end
		local left = seenLeft or math.ceil((over + 1) / passes)
		if left <= 0 then return end
		seenLeft = left - 1
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data) :: TData.TEnemy
		local seconds = enemyData.BurrowSeconds or EnemiesCore.BURROW_SECONDS
		crowdFlow.Forget(flowWatch, enemyEntity)
		EnemiesService.Burrow(enemyEntity, seconds)
		-- Under for good: it is not brought up again.
		burrowing[enemyEntity] = math.huge
		goingBack[enemyEntity] = now + seconds
	end
end

local function countNear()
	nearCount += 1
end

-- A surge round `player`, standing at `center` (the roots gathered, `count` of them): up to the tune's SurgeCount of
-- the bodies farthest from every player go under now, and they and as many of the wave's owed bodies climb out
-- together SURGE_RISE seconds later (riseSurge), the floor rumbling for everyone meanwhile. Nothing to bring: no surge.
local function startSurge(player: Player, center: Vector3, count: number)
	if RoundService.Round < Tune.SURGE_FROM_ROUND or EnemiesService.GetCount() < Tune.SURGE_CROWD then return end

	local want = paceTune().SurgeCount
	local found = 0
	for enemyEntity in roundOf do
		if not isTakeable(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local _, distance = nearestRoot(position, count)
		if distance < crowdFlow.Tune.FAR_STUDS then continue end
		found += 1
		reusableStuck[found] = enemyEntity
		reusableStuckDistances[found] = distance
	end

	local surge: TSurge = { Player = player, RiseAt = TimeCore.GameClock + Tune.SURGE_RISE, Bodies = {}, Owed = 0 }
	for _ = 1, math.min(want, found) do
		local best, bestDistance = 0, -1
		for i = 1, found do
			if reusableStuckDistances[i] > bestDistance then
				best, bestDistance = i, reusableStuckDistances[i]
			end
		end
		reusableStuckDistances[best] = -2
		local enemyEntity = reusableStuck[best]
		crowdFlow.Forget(flowWatch, enemyEntity)
		EnemiesService.Burrow(enemyEntity, Tune.SURGE_RISE)
		burrowing[enemyEntity] = math.huge
		table.insert(surge.Bodies, enemyEntity)
	end
	local owed = 0
	for _, open in openRounds do
		owed += open.ToSpawn
	end
	surge.Owed = math.min(want - #surge.Bodies, owed)
	if #surge.Bodies + surge.Owed == 0 then return end

	table.insert(surges, surge)
	ServerNetworkRounds.Surge.FireAll(center, Tune.SURGE_RISE)
end

-- A surge's bodies climb out at once, spread evenly round its player where they stand now; a spot with no floor that
-- leads to them sends its body up as any stuck one, and a player no longer standing sends them all so.
local function riseSurge(surge: TSurge)
	gatherRoots()
	local index = table.find(reusableRootPlayers, surge.Player)
	local room = math.min(
		EnemiesService.MAX_ALIVE - EnemiesService.GetCount(),
		if pourEvery > 0 then 0 else math.max(capRoom(), 0)
	)
	local owed = if index then math.min(surge.Owed, room) else 0
	local total = #surge.Bodies + owed
	table.clear(reusableSpots)
	if index and total > 0 then
		local at = reusableRoots[index].Position
		local field = NavService.CharacterFields[reusableRootIds[index]]
		local nav = ArenaCore.Nav
		local offset = random:NextNumber(0, 2 * math.pi)
		local step = 2 * math.pi / total
		for k = 1, total do
			local spot: vector | false = false
			for _ = 1, Tune.SPAWN_TRIES do
				local angle = offset + (k - 1 + random:NextNumber(-0.3, 0.3)) * step
				local radius = random:NextNumber(Tune.SURGE_MIN_RADIUS, Tune.SURGE_MAX_RADIUS)
				local x = at.X + math.cos(angle) * radius
				local z = at.Z + math.sin(angle) * radius
				local floorY = if nav then pickReachableFloor(nav, field, x, z) else ArenaCore.FlatY
				if floorY then
					spot = vector.create(x, floorY, z)
					break
				end
			end
			reusableSpots[k] = spot :: any
		end
	end

	for k, enemyEntity in surge.Bodies do
		burrowing[enemyEntity] = nil
		if not EnemyWorld:contains(enemyEntity) then continue end
		local spot = reusableSpots[k]
		if spot then
			EnemiesService.Resurface(enemyEntity, spot)
		else
			bringUp(enemyEntity)
		end
	end

	local k = #surge.Bodies
	for _, open in openRounds do
		while owed > 0 and open.ToSpawn > 0 do
			k += 1
			owed -= 1
			local spot = reusableSpots[k]
			local enemyData =
				EnemiesService.Room(RoundCore.Draw(open.Pool, open.PoolWeight, random:NextNumber()), open.Pool)
			if not spot or not enemyData then continue end
			local form = rollForm(enemyData, open.Round)
			local _, enemyEntity =
				EnemiesService.Spawn(enemyData.Id, spot, open.HealthScale, open.DamageScale, open.SpeedScale, form)
			track(open, enemyEntity)
			open.ToSpawn -= 1
		end
	end
end

-- Each standing player's pace a step on (director): the bodies near them read off the hash, their phase sent to them
-- when it moves, a surge started when it asks for one, and the wave's rate set by the fastest pace.
local function stepPaces(count: number, now: number)
	local tune = paceTune()
	local pour = 0
	for i = 1, count do
		local player = reusableRootPlayers[i]
		if not player then continue end
		local pace = paceOf(player)
		local at = reusableRoots[i].Position
		nearCount = 0
		EnemiesSpatialHash:QueryRadius(at.X, at.Z, director.Tune.NEAR_STUDS, countNear)
		local phase = pace.Phase
		local isSurge = director.Step(pace, tune, Tune.FLOW_SECONDS, now, nearCount)
		if pace.Phase ~= phase then ServerNetworkRounds.Pace.Fire(player, PHASE_CODES[pace.Phase]) end
		local tactics = director.TacticsOf(pace, tune, deep.Cunning or RoundService.Difficulty)
		EnemyMovementService.SetTargetTactics(reusableRootIds[i], tactics)
		if isSurge and SwitchesCore.IsSystemOn(ESystems.Burrowing) then startSurge(player, at, count) end
		pour = math.max(pour, director.Pour(pace, tune))
	end
	wavePour = if pour > 0 then pour else 1
end

-- Bodies out of the fight (crowdFlow) go under the floor, at most MOVES_A_PASS each pass and the farthest first, and
-- come up the thin way round their nearest player once under: the same bodies, so a wave never stands still behind
-- its own crowd. One no client holds goes straight up.
local function flowCrowd(dt: number)
	local now = TimeCore.GameClock
	for enemyEntity, upAt in burrowing do
		if now < upAt then continue end
		burrowing[enemyEntity] = nil
		bringUp(enemyEntity)
	end
	for index = #surges, 1, -1 do
		local surge = surges[index]
		if now < surge.RiseAt then continue end
		table.remove(surges, index)
		riseSurge(surge)
	end

	flowAccumulator += TimeCore.GetDeltaTime(dt)
	if flowAccumulator < Tune.FLOW_SECONDS then return end
	flowAccumulator = 0
	local count = gatherRoots()
	if count == 0 then return end
	for i = 1, count do
		local characterId = reusableRootIds[i]
		local counts = reusableFlowCounts[characterId]
		if not counts then
			counts = table.create(crowdFlow.SECTORS, 0)
			reusableFlowCounts[characterId] = counts
		end
		local at = reusableRoots[i].Position
		crowdFlow.Count(counts, vector.create(at.X, at.Y, at.Z), EnemyPositionsQuery)
		local run = EnemyMovementService.RunOf(characterId) or vector.zero
		local steady = steadyRuns[characterId]
		steadyRuns[characterId] = if steady then steady + (run - steady) * STEADY_BLEND else run
	end
	stepPaces(count, now)
	-- Those under already come up all the same, above.
	if not SwitchesCore.IsSystemOn(ESystems.Burrowing) then return end

	local found = 0
	for enemyEntity in roundOf do
		if isStranded(enemyEntity) then
			(EnemiesSpatialHash.Records[enemyEntity] :: any).idle = 0
			takeUnder(enemyEntity, now)
			continue
		end
		if not isTakeable(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local health = EnemyWorld:get(enemyEntity, Components.CurrentHealth)
		if not position or not health then continue end
		local nearest, distance = nearestRoot(position, count)
		local stalled = crowdFlow.Watch(flowWatch, enemyEntity, distance, health, now)
		if stalled < crowdFlow.Tune.STALL_SECONDS then continue end
		local at = reusableRoots[nearest].Position
		local characterId = reusableRootIds[nearest]
		local sector = crowdFlow.SectorOf(position.x - at.X, position.z - at.Z)
		if not crowdFlow.IsOutOfFight(reusableFlowCounts[characterId], sector, distance, stalled) then continue end
		found += 1
		reusableStuck[found] = enemyEntity
		reusableStuckDistances[found] = distance
		reusableStuckPlayers[found] = characterId
		reusableStuckSectors[found] = sector
	end

	-- A pick of the farthest each time, each taken off its way's count, so the next is judged on the crowd it leaves.
	for _ = 1, math.min(Tune.MOVES_A_PASS, found) do
		local best, bestDistance = 0, -1
		for i = 1, found do
			if reusableStuckDistances[i] > bestDistance then
				best, bestDistance = i, reusableStuckDistances[i]
			end
		end
		if best == 0 then break end
		reusableStuckDistances[best] = -2
		local counts = reusableFlowCounts[reusableStuckPlayers[best]]
		local sector = reusableStuckSectors[best]
		if not crowdFlow.IsOutOfFight(counts, sector, bestDistance, math.huge) then continue end
		counts[sector] -= 1
		takeUnder(reusableStuck[best], now)
	end
end

-- What opens the run's mission's next difficulty (MapsCore.UNLOCK_BOSSES; a run with no mission opens none): boss `number` of a run on this run's killed. Returns the one
-- it opened, if any.
local function reachDifficulty(profile: TProfile.TProfile, bossNumber: number): number?
	local missionName = RoundService.MissionName
	if not missionName then return nil end
	local before = MapsCore.HardestOpen(profile, missionName)
	local key = MapsCore.DifficultyKey(missionName, RoundService.Difficulty)
	local best = profile.DifficultyBest or {}
	best[key] = math.max(best[key] or 0, MapsCore.BossBest(bossNumber))
	profile.DifficultyBest = best
	local after = MapsCore.HardestOpen(profile, missionName)

	return if after > before then after else nil
end

local function tellOpened(player: Player, difficultyIndex: number?)
	if difficultyIndex then ServerNetworkAchievements.DifficultyOpened.Fire(player, difficultyIndex) end
end

local function payClear(round: number)
	local gold, gems, xpPercent = RoundCore.GetClearRewards(round, bossesFallen)
	if deep.IsOn then
		gems *= DeepCore.GemsScale(round)
	end
	-- A boss that left without a kill still pays, and any other's: a giant's own are for beating him.
	if bossRounds[round] and not bossGemsPaid[round] then
		gems += RoundCore.GetBossKillGems()
	end
	local key = RoundService.RecordKey
	local isUnsaved = unsavedRun.IsOn

	for _, player in Players:GetPlayers() do
		local paidGold = math.floor(gold * (1 + upgradeStats.Get(player, EUpgradesIds.Greed)) + 0.5)
		EconomyService.AddGold(player, paidGold, EEconomySources.Wave)
		local paidGems = EconomyService.AddGameplayGems(player, gems, EEconomySources.Wave)
		-- The tutorial's run pays its Gold alone: no write at all, since a write clones the whole profile first.
		if isUnsaved then
			ServerNetworkRounds.Rewards.Fire(player, round, paidGold, paidGems, 0)
			continue
		end
		local paidXp = xpPercent
		local isLate = lateJoiners[player] == true
		-- A run with console commands in it writes no record (its boss kills open difficulties as any do).
		local isMarked = runCheats.IsMarked(player)
		local isBought = PurchasesService.HasSoldForRun()
		DatabaseService.Update(player, function(profile)
			paidXp = xpPercent * ShopCore.RunXpScale(profile)
			prizes.AddXp(profile, paidXp)
			if isLate then return true end

			if not isMarked then
				local record: TProfile.TRecord = profile.Records[key] or { HighestReached = 0, HighestCompleted = 0 }
				LeaderboardsCore.HoldBoard(record)
				record.HighestCompleted = math.max(record.HighestCompleted, round)
				record.HighestReached = math.max(record.HighestReached, round)
				if not isBought then record.BoardWave = math.max(record.BoardWave or 0, round) end
				profile.Records[key] = record
			end
			return true
		end)

		ServerNetworkRounds.Rewards.Fire(player, round, paidGold, paidGems, paidXp)
	end
end

-- A boss of `round` killed: its Gems paid to everybody there at once, each told to see them burst out of its body and
-- fly into them, and its round's clear left to pay a wave's (bossGemsPaid). Read before its row goes.
local function payBossGems(round: number, enemyEntity: jecs.Entity<any>)
	bossGemsPaid[round] = true
	local position = EnemyWorld:get(enemyEntity, Components.Position)
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data) :: TData.TEnemy?
	local chest = if position and enemyData
		then Vector3.new(position.x, position.y + EnemiesCore.AimShape(enemyData).x, position.z)
		else nil
	local gems = RoundCore.GetBossKillGems(if enemyData then enemyData.Id else nil)

	for _, player in Players:GetPlayers() do
		local paid = EconomyService.AddGameplayGems(player, gems, EEconomySources.Wave)
		if paid > 0 and chest then ServerNetworkEconomy.BossGems.Fire(player, chest, math.min(paid, 65535)) end
	end
end

-- Pays every finished round at the front of the queue; a round behind an unfinished one waits for it. With none
-- left open, the next preparation.
local function clearFinished()
	while openRounds[1] do
		local open = openRounds[1]
		if open.ToSpawn > 0 or open.IsBossPending or open.Alive > 0 then return end
		table.remove(openRounds, 1)
		RoundService.LastCleared = open.Round
		payClear(open.Round)
		ServerNetworkRounds.Cleared.FireAll(open.Round, openRounds[1] == nil)
		RoundService.OnRoundCleared:Fire(open.Round)
	end

	-- A clear's listeners may have ended the run.
	if RoundService.State ~= ERoundState.Fighting then return end
	if rushesLeft > 0 and not isRestOwed and wavesHeldUntil == 0 then
		rushesLeft -= 1
		RoundService.Round += 1
		fight()
		return
	end
	RoundService.Prepare(RoundService.Round + 1)
end

-- A boss's `gold` (whole coins), split evenly among everybody who fought it (ChestsCore.FairShare past BOSS_PART, a
-- healer's heals counted, down or standing) and its killer, who has the odd coins and their own `bonus`: it is minutes
-- of the whole squad's fire, never the last bullet's.
local function payBossGold(position: vector, killer: Player, gold: number, bonus: number)
	local players = Players:GetPlayers()
	local damage, healing = EnemiesService.BossDamage(), EnemiesService.BossHealing()
	local total = 0
	for _, player in players do
		total += damage[player] or 0
	end
	local owners = { killer }
	for _, player in players do
		if player == killer or total <= 0 then continue end
		local fair = ChestsCore.FairShare((damage[player] or 0) / total, #players, healing[player])
		if fair >= ChestsCore.Tune.BOSS_PART then table.insert(owners, player) end
	end

	local each = gold // #owners
	for _, player in owners do
		local paid = if player == killer then gold - each * (#owners - 1) + bonus else each
		EconomyService.AddGold(player, paid, EEconomySources.Kill)
		ServerNetworkEconomy.Coins.Fire(player, position :: any, math.min(paid, 65535), false)
	end
end

EnemiesService.OnEnemyDied:Connect(function(position: vector, enemyData: TData.TEnemy, killer: Player?)
	-- Not only while Fighting: a skipped wave keeps pouring in through the next countdown, and its kills pay too.
	if not killer or RoundService.State == ERoundState.Idle then return end
	-- A treasure body's loot is its event's (EventsService).
	if enemyData.Treasure then return end
	local greed = 1 + passives.Get(killer, "KillGold")
	local jackpotChance = RoundCore.JACKPOT_CHANCE * (1 + passives.Get(killer, "JackpotChance"))
	local isJackpot = not enemyData.IsBoss and random:NextNumber() < jackpotChance
	local jackpot = if isJackpot then RoundCore.JACKPOT_GOLD else 1
	local worth = RoundCore.GetKillGold(enemyData, RoundService.Round) * RoundService.KillGold
	-- What a smaller wave leaves out is on the bodies that come: never on a boss.
	if not enemyData.IsBoss then
		worth *= deep.Worth
	end
	if bodyWorth ~= 1 and not enemyData.IsBoss then
		local exact = worth * bodyWorth + coinOwed
		worth = math.floor(exact)
		coinOwed = exact - worth
	end
	local whole = math.floor(worth * greed * jackpot + 0.5)
	-- Only what the body is worth to anybody is shared: what the killer's own passives and luck add is all theirs, so
	-- nobody's Gold from kills is ever multiplied by a teammate's.
	local plain = math.min(math.floor(worth + 0.5), whole)
	if enemyData.IsBoss then
		payBossGold(position, killer, plain, whole - plain)
		return
	end
	local amount = whole - plain + squadShare.Split(killer, plain)
	EconomyService.AddGold(killer, amount, EEconomySources.Kill)
	-- The coins are a picture of Gold already credited (GDD 17): they fly to the killer whatever happens to them.
	ServerNetworkEconomy.Coins.Fire(killer, position :: any, amount, isJackpot)
end)

-- The bodies the way takes for the party as it stands, the waves opened at their own size: counted again only once a
-- wave opens or the party changes (way.Needed set to 0), not on every kill and frame.
local function wayNeeded(): number
	if way.Needed == 0 then
		way.Needed = RoundCore.GetWayNeeded(way.StartRound, squadShare.Squad(Players:GetPlayers()), roundSizes)
	end
	return way.Needed
end

-- The same on a map with the deep waves: every wave up to the boss's, and half of his own, so he comes in the middle of it.
-- The waves not opened yet at the share of the newest.
local function deepNeeded(): number
	if way.Needed > 0 then return way.Needed end
	local squad = squadShare.Squad(Players:GetPlayers())
	local bossRound = DeepCore.BossWave(way.Number)
	-- The newest's share, without what is its own alone (the surge after a stay).
	local surge = DeepCore.Surge(math.max(deep.OpenedRound, 1))
	local function sizeOf(round: number): number
		local own = DeepCore.Surge(round)
		return roundSizes[round] or RoundCore.GetCount(round, squad) * deep.Share / surge * own
	end
	local needed = sizeOf(bossRound) / 2
	for round = way.StartRound + 1, bossRound - 1 do
		needed += sizeOf(round)
	end
	way.Needed = math.max(math.ceil(needed), 1)
	return way.Needed
end

-- How full the way is (RoundCore.GetWayShare), and the bodies it takes. On a map with the deep waves by its waves alone, and
-- never full before the boss's own is on.
local function wayShare(): (number, number)
	if deep.IsOn then
		local needed = deepNeeded()
		local share = way.Kills / needed
		if RoundService.Round < DeepCore.BossWave(way.Number) and not way.IsForced then
			share = math.min(share, Tune.WAY_SHORT)
		end
		return share, needed
	end
	local needed = wayNeeded()
	return RoundCore.GetWayShare(way.Kills, needed, way.Seconds, way.Number), needed
end

-- The way fills (a kill or the clock): its boss comes in the wave being fought, or in the one a countdown opens.
-- Before OnRoundKilled is told of a kill, so its listeners already see the boss coming (IsBossTime).
local function checkWay()
	if way.IsDone or wayShare() < 1 then return end
	way.IsDone = true
	local open = openRounds[#openRounds]
	if RoundService.State == ERoundState.Fighting and open and open.Round == RoundService.Round then
		attachBoss(open)
	end
end

-- The console's `boss due`: the way is full now, as if its last kill had just come, and its boss comes by the run's own
-- rules, whoever holds him included. Whether it was filled: not with one due or up already, nor with no wave to come in.
function RoundService.FillWay(): boolean
	if way.IsDone or RoundService.IsScripted or RoundService.State == ERoundState.Idle then return false end
	way.IsForced = true
	way.Kills = if deep.IsOn then deepNeeded() else wayNeeded()
	checkWay()
	return way.IsDone
end

-- The way to the next boss for the HUD, at most REMAINING_INTERVAL apart: which boss, how full the way is as bodies
-- (its time's share counted as the kills it stands for) and how many it takes. Full from its filling until its boss
-- falls.
local function sendWay()
	if TimeCore.GameClock < nextWayAt then return end
	nextWayAt = TimeCore.GameClock + Tune.REMAINING_INTERVAL
	local share, needed = wayShare()
	local kills = if way.IsDone then needed else math.min(math.floor(share * needed), needed)
	local bossNumber = way.Number
	if bossNumber == sentWayNumber and kills == sentWayKills and needed == sentWayNeeded then return end
	sentWayNumber, sentWayKills, sentWayNeeded = bossNumber, kills, needed
	ServerNetworkRounds.BossWay.FireAll(bossNumber, kills, needed)
end

-- A kill and a removal alike: a body that fell out of the map is no longer one to kill.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	loneBosses[enemyEntity] = nil
	burrowing[enemyEntity] = nil
	goingBack[enemyEntity] = nil
	crowdFlow.Forget(flowWatch, enemyEntity)
	local open = roundOf[enemyEntity]
	if not open then return end
	roundOf[enemyEntity] = nil
	open.Alive -= 1
	-- A boss is what its way brings on, not one of its kills. Its fall ends the way.
	if bosses[enemyEntity] then
		bosses[enemyEntity] = nil
		local bossNumber = open.BossNumber
		bossesFallen += 1
		endWay(open.Round)
		if not isKilled then return end
		payBossGems(open.Round, enemyEntity)
		if unsavedRun.IsOn then return end
		-- The kill opens the next difficulty, not its wave's last body, and for everybody there, late or downed: the
		-- lobby asks for a boss killed, and a squad may still fall to what it leaves standing.
		for _, player in Players:GetPlayers() do
			local opened: number? = nil
			DatabaseService.Update(player, function(profile)
				opened = reachDifficulty(profile, bossNumber)
				return true
			end)
			tellOpened(player, opened)
		end
		return
	end

	-- Any round's body counts toward the way (none while its boss is coming or up) and toward the oldest round not yet
	-- reached.
	if not way.IsDone and not RoundService.IsScripted then
		way.Kills += 1
		checkWay()
	end
	uncountedKills += 1
	countRoundsKilled()
end)

RoundService.OnPlayerConnected = function(player: Player)
	way.Needed = 0
	if RoundService.State == ERoundState.Idle or RoundService.Round <= 1 then return end
	lateJoiners[player] = true
end :: TPlayerEvents.OnPlayerConnected

RoundService.OnPlayerDisconnected = function(player: Player)
	squadShare.Forget(player)
	way.Needed = 0
	votes[player] = nil
	paces[player] = nil
	lateJoiners[player] = nil
	-- Leaving can be what makes the rest of the party "everyone".
	task.defer(checkVotes)
end :: TPlayerEvents.OnPlayerDisconnected

-- Needs no character: a downed player votes too. A wave can be skipped once it has run GetSkipAfterSeconds; never
-- during a countdown.
ClientNetworkRounds.VoteStart.On(function(player: Player)
	if votes[player] or not canSkip() then return end
	votes[player] = true
	checkVotes()
end)

ClientNetworkRounds.SetAutoSkip.On(function(player: Player, isOn: boolean)
	DatabaseService.Update(player, function(profile)
		if profile.Settings.IsAutoSkip == isOn then return false end
		profile.Settings.IsAutoSkip = isOn
		return true
	end)

	checkVotes()
end)

-- The director's mercy (director.Mercy): what a blow takes below the line of a player's bar counts less, by the run's
-- difficulty. Every blow that lands adds to the player's intensity as it is felt.
CharacterService.AddGuard(function(characterEntity: jecs.Entity<any>, player: Player, amount: number): number
	if RoundService.State == ERoundState.Idle then return amount end
	local current = World:get(characterEntity, Components.CurrentHealth) or 0
	local max = World:get(characterEntity, Components.MaxHealth) or 0
	local left = director.Mercy(paceTune(), current, max, amount)
	if max > 0 then director.Hurt(paceOf(player), left / max) end

	return left
end)

-- A type switched off (or back on) leaves the waves already pouring at once: what is out stays, what is owed is drawn
-- from the rest.
SwitchesCore.Observe(function()
	for _, open in openRounds do
		open.PoolWeight = RoundCore.GetPool(open.Round, RoundService.MapName, ALL_ENEMIES, open.Pool)
	end
end)

CharacterService.OnCharacterDied:Connect(function(_, player: Player?)
	if player then director.Fell(paceOf(player)) end
end)

-- Counts who has a part in a teammate's kill from here on (squadShare), and pays everybody what they are owed so far.
local function stepShares()
	local now = TimeCore.GameClock
	if now < nextShareAt then return end
	nextShareAt = now + Tune.SHARE_SECONDS
	squadShare.Open()
	for characterEntity in CharactersQuery do
		local player = getPlayerFromCharacterEntity(characterEntity)
		if player and CharacterService.IsStanding(player) then squadShare.Add(player) end
	end

	for _, player in Players:GetPlayers() do
		local shared = squadShare.Take(player)
		if shared > 0 then EconomyService.AddGold(player, shared, EEconomySources.Kill, "Teammate") end
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local state = RoundService.State
	if state ~= ERoundState.Idle then stepShares() end
	stepStanding()
	-- The way fills with time while waves are counted down or fought, never in a rest or under a console's boss.
	local now = TimeCore.GameClock
	local elapsed = math.max(now - wayClockAt, 0)
	wayClockAt = now
	local isWaves = state == ERoundState.Preparing or state == ERoundState.Fighting
	if isWaves and not way.IsDone and next(loneBosses) == nil and not RoundService.IsScripted then
		-- Not while the waves are held back (a giant's lava running back): no squad is slow for that.
		if not pourCap then
			way.Seconds += elapsed
			deep.Seconds += elapsed
		end
		checkWay()
	end
	if state ~= ERoundState.Idle and not RoundService.IsScripted then sendWay() end
	-- Its countdown never ends by itself, nor under the scripted boss: whoever scripts the run brings what comes.
	if RoundService.IsScripted then return end

	if state == ERoundState.Preparing then
		if canRest() and not RoundService.IsBossTime() then
			RoundService.Prepare(RoundService.Round)
			return
		end
		-- A boss coming or up ends the countdown, which keeps the boss strip tucked away. The wave opened under it pours
		-- in beside it (beside a console boss, once it falls).
		if TimeCore.GameClock >= prepareEndsAt or RoundService.IsBossTime() then
			fight()
			return
		end
		-- A skipped wave is still open through the next one's countdown: it goes on pouring in and can be cleared.
		if not openRounds[1] then return end
	elseif state == ERoundState.Fighting then
		-- The skip opening, or reopening when a boss falls, is a count of its own: everyone on auto-skip skips with
		-- nobody pressing anything.
		local isSkippable = canSkip()
		if isSkippable ~= wasSkippable then
			wasSkippable = isSkippable
			checkVotes()
		end
		-- A skip moved the run into the next countdown.
		if RoundService.State ~= ERoundState.Fighting then return end
	else
		return
	end

	if thinUntil > 0 or next(goingBack) ~= nil then thinCrowd() end
	if not RoundService.IsSpawningPaused and not isEnding and next(loneBosses) == nil then
		spawnBosses()
		spawnBodies(dt)
		flowCrowd(dt)
	end

	local remaining = countRemaining()
	local owed = countOwed()
	if (remaining ~= sentRemaining or owed ~= sentOwed) and TimeCore.GameClock >= nextRemainingAt then
		sentRemaining, sentOwed = remaining, owed
		nextRemainingAt = TimeCore.GameClock + Tune.REMAINING_INTERVAL
		ServerNetworkRounds.Remaining.FireAll(remaining, owed)
	end

	-- The last few are shown to everyone wherever they are, so the HUD's outline can lead the party to them.
	if remaining > 0 and remaining <= RoundCore.LAST_SHOWN then EnemiesService.ShowToEveryone() end
	if not isEnding then clearFinished() end
end)

return Ignis.Register(RoundService)
