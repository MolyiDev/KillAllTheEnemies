-- The run, start to finish: wait for the party, bring it down in its pods (PodService), run rounds until everybody is down or has
-- extracted, hold it under the results (a revive picks it back up, PLAY AGAIN starts it over), send them back to the
-- lobby.
-- The opening and the pods play as soon as the first of the squad is in, with everybody's body in them: one still loading
-- stands where their pod left them, held, until they take it over (settle). The first wave waits for every player the pad
-- sent (JoinData) to be loaded, past any pre-roll ad and known to every client: those who never came until
-- WAIT_FOR_PARTY_SECONDS, one here who never gets that far until STRAGGLER_SECONDS.
-- A join with no token (Studio, a follow) is a party of one on the easy map. The first arrival's token picks the map
-- (arenaMap), so every map is played in this one place. While the run takes friends it is listed for the lobby
-- (JoinData.OpenAsync), which sends on whoever its players invite.
local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local BenchService = require(ServerScriptService.GlobalServer.Services.BenchService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local EquipmentTricksService = require(ServerScriptService.GlobalServer.Services.EquipmentTricksService)
local LeaderboardService = require(ServerScriptService.GlobalServer.Services.LeaderboardService)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local VisitsService = require(ServerScriptService.GlobalServer.Services.VisitsService)
local JoinData = require(ServerScriptService.GlobalServer.Utils.JoinData)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local BotsService = require(script.Parent.BotsService)
local CharacterService = require(script.Parent.CharacterService)
local ChestsService = require(script.Parent.ChestsService)
local CutsceneService = require(script.Parent.CutsceneService)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyAttacksService = require(script.Parent.EnemyAttacksService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local EquipmentDropsService = require(script.Parent.EquipmentDropsService)
local EventsService = require(script.Parent.EventsService)
local FeatsService = require(script.Parent.FeatsService)
local PodService = require(script.Parent.PodService)
local StoryScenesService = require(script.Parent.StoryScenesService)
local LoanerService = require(script.Parent.LoanerService)
local MissionsService = require(script.Parent.MissionsService)
local MutationService = require(script.Parent.MutationService)
local RelicsService = require(script.Parent.RelicsService)
local RestService = require(script.Parent.RestService)
local RoundService = require(script.Parent.RoundService)
local RunAnalyticsService = require(script.Parent.RunAnalyticsService)
local StallService = require(script.Parent.StallService)
local TimeService = require(script.Parent.TimeService)
local TutorialService = require(script.Parent.TutorialService)
local UpgradesService = require(script.Parent.UpgradesService)
local WeaponPadService = require(script.Parent.WeaponPadService)
local WeaponService = require(script.Parent.WeaponService)
local arenaMap = require(ServerScriptService.Server.Utils.arenaMap)
local abilitiesArena = require(ServerScriptService.Server.Utils.abilitiesArena)
local tricksArena = require(ServerScriptService.Server.Utils.tricksArena)
local emotesArena = require(ServerScriptService.Server.Utils.emotesArena)
local newcomers = require(ServerScriptService.Server.Utils.newcomers)
local unsavedRun = require(ServerScriptService.Server.Utils.unsavedRun)
local arrivalTimes = require(ServerScriptService.Server.Utils.arrivalTimes)
local watching = require(ServerScriptService.Server.Utils.watching)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ConfigsCore = require(ReplicatedStorage.GlobalShared.Core.ConfigsCore)
local InvitesCore = require(ReplicatedStorage.GlobalShared.Core.InvitesCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local NewcomerCore = require(ReplicatedStorage.Shared.Core.NewcomerCore)
local WeaponPadCore = require(ReplicatedStorage.Shared.Core.WeaponPadCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local playerPresence = require(ReplicatedStorage.GlobalShared.Utils.playerPresence)
local doubleGems = require(ReplicatedStorage.Shared.Utils.doubleGems)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EConfigKeys = require(ReplicatedStorage.Types.Enums.EConfigKeys)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TData = require(ReplicatedStorage.Types.TData)
local TJoinData = require(ReplicatedStorage.Types.TJoinData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkGame = Network.Server.Game
local ServerNetworkSquad = NetworkMeta.Server.Squad
local ClientNetworkGame = Network.Client.Game

local Tune = table.freeze({
	WAIT_FOR_PARTY_SECONDS = 45,
	-- A token nobody could read by then (expired, or the store failed) plays the default map.
	TOKEN_WAIT_SECONDS = 15,
	-- The first of the squad in waits this long for the rest, who are often a moment behind; and this long for one with no
	-- body yet, whom the opening would be without.
	APART_AFTER_SECONDS = 1,
	BODIES_WAIT_SECONDS = 5,
	-- Somebody here whose client never says it has loaded, or whose body never comes, is waited for this long from their
	-- arrival (as long as a pre-roll ad is: playerPresence), then the squad starts and they come into the run once ready.
	STRAGGLER_SECONDS = 45,
	-- How long the arena waits for the live switches (ConfigsCore): a fresh server has them in about a second.
	SWITCHES_WAIT_SECONDS = 5,
	-- The arrival waits for every loading screen to lift, at most this long once the run has started.
	LIFT_WAIT_SECONDS = 10,
	-- Seconds from the run told to its arrival, the least: a few frames.
	ARRIVE_AFTER = 0.1,
	-- A run started over waits for its new bodies' avatars (undressedPlayers) at most this long from the restart.
	APPEARANCE_WAIT_SECONDS = 8,
	-- The results' countdown.
	RETURN_TO_LOBBY_SECONDS = 20,
	-- The countdown waits while a purchase prompt opened from the results is up, this long in all: a client only
	-- says its prompt is open, so one that never says it closed cannot keep the squad here.
	BUYING_HOLD_SECONDS = 60,
	-- Once the prompt closes there is at least this much countdown left, for the receipt to arrive.
	AFTER_BUYING_SECONDS = 3,
	-- A body on its way (revived, or a late joiner's) that never becomes ready stops holding off the wipe check after
	-- this long.
	REVIVE_SETTLE_SECONDS = 10,
	-- A squad revived on the results is rebuilt in the held match, everything still where it stood, and the first body's
	-- blast lets it go (EnemiesCore.REVIVE_BLAST_AFTER) into this beat of slow motion (TimeService.SlowMotion: scale,
	-- real seconds in, held and out). With no blast by REVIVE_RELEASE_SECONDS (real) the match goes on all the same.
	REVIVE_SLOW = table.freeze({ At = 0, Scale = 0.3, In = 0, Hold = 0.3, Out = 0.55 }),
	REVIVE_RELEASE_SECONDS = 4,
	RETURN_RETRIES = 3,
	RETURN_RETRY_SECONDS = 2,
	-- Each player's line on the squad screen goes out at most this often, and only when it has changed.
	SCORE_INTERVAL = 0.25,
	-- How often the listing for invited friends is checked against the run, and written again while it stands
	-- (inside JoinData.OPEN_SECONDS).
	LISTING_POLL_SECONDS = 1,
	LISTING_REFRESH_SECONDS = 60,
})

type TScore = {
	Kills: number,
	Deaths: number,
	-- The line as every client last heard it; -1 kills is "send it again".
	SentClassId: number,
	SentKills: number,
	SentDeaths: number,
	SentGold: number,
}

local SCORE_STUB: TScore = table.freeze({
	Kills = 0,
	Deaths = 0,
	SentClassId = 0,
	SentKills = -1,
	SentDeaths = 0,
	SentGold = 0,
})

-- A player's run, for the record the lobby shows (TProfile.LastMatch): where they stood as it began (level, Xp, best
-- time, kills and Gems on its map), the Xp it has earned them by source, and whether it has counted its trophy yet.
type TRun = {
	LevelBefore: number,
	XpBefore: number,
	BestSecondsBefore: number,
	BestKillsBefore: number,
	BestGemsBefore: number,
	XpWaves: number,
	XpBosses: number,
	HasTrophy: boolean,
	-- Came into the run after its first wave (RoundService.IsLateJoiner): no trophy, record or NEW BEST from it.
	IsLate: boolean,
}

local RUN_STUB: TRun = table.freeze({
	LevelBefore = 1,
	XpBefore = 0,
	BestSecondsBefore = 0,
	BestKillsBefore = 0,
	BestGemsBefore = 0,
	XpWaves = 0,
	XpBosses = 0,
	HasTrophy = false,
	IsLate = false,
})

local EMatchState = table.freeze({
	Waiting = 0,
	Running = 1,
	-- Everybody is down: the run is held as it stands and the results are up.
	Ended = 2,
	-- The results' countdown ran out and the party is being sent back.
	Returning = 3,
})

local MatchService = {}

MatchService.EMatchState = EMatchState
MatchService.State = EMatchState.Waiting
-- This server's first run has started: a run started over waits for the whole squad, all of it here already.
MatchService.HasStarted = false
MatchService.SupposedPlayers = 0
MatchService.MapName = MapsCore.DEFAULT
-- The difficulty the party's host picked (MapsCore.DIFFICULTIES).
MatchService.Difficulty = MapsCore.DIFFICULTIES[1]

local isArenaPlaced = false
local isArenaBaked = false
local isWaitOver = false
local waitThread: thread? = nil
local loadedPlayers: { [Player]: boolean } = {}
-- They can see the game: no pre-roll ad over it (playerPresence).
local herePlayers: { [Player]: boolean } = {}
-- Their loading screen is off the world: kept across PLAY AGAIN, which has none.
local liftedPlayers: { [Player]: boolean } = {}
-- The run has started and its arrival has not played yet, and the thread that plays it anyway past the wait.
local isArrivalOwed = false
local arrivalThread: thread? = nil
-- os.clock the first of the squad was in at, before the run.
local firstInAt: number? = nil
-- Players whose run began while they still loaded, and whether its first wave waits for the squad.
local behind: { [Player]: true } = {}
local isBeginOwed = false
local fetchedPlayers: { [Player]: boolean } = {}
local dataPlayers: { [Player]: boolean } = {}
local readyPlayers: { [Player]: boolean } = {}
-- Players whose body a restart replaced and whose avatar has not reached it yet (APPEARANCE_WAIT_SECONDS): its clothes,
-- packages and head (an R6 head's mesh carries the face) come a moment after the body, and the arrival's riders are
-- copies of the bodies as they stand. A first join has them long before, under its loading screen.
local undressedPlayers: { [Player]: boolean } = {}
local undressedThread: thread? = nil
-- When each player's wait to be ready began (os.clock): their arrival, or the run started over.
local waitingSince: { [Player]: number } = {}
local takenTokens: { [string]: TJoinData.TMessage } = {}
local teleportTries: { [Player]: number } = {}
-- Players whose return to the lobby is on its way. A second TeleportAsync for one of them errors ("already in
-- progress"), so LEAVE pressed again, or the countdown running out after it, asks for nothing.
local returning: { [Player]: boolean } = {}
-- The words of the benchmark a player came to this map for (TMessage.Bench), until it starts.
local benchOwed: { [Player]: string } = {}
-- Players who asked to leave a run that goes on without them (RETURN TO LOBBY on the squad screen). A return of
-- theirs that fails is not retried past RETURN_RETRIES and never kicks: they are still in the run, and may ask again.
local leaving: { [Player]: boolean } = {}
-- This server's reserved access code, from the party's token: set, the run lists itself for invited friends.
local accessCode: string? = nil
local scores: { [Player]: TScore } = {}
-- TimeCore.GameClock the squad screen's lines next go out at.
local nextScoresAt = 0
-- This run: each player's best wave on its map before it began, and the Gems a bought doubling has added on top of
-- what their play earned.
local bestAtStart: { [Player]: number } = {}
local bonusGems: { [Player]: number } = {}
local runs: { [Player]: TRun } = {}
-- The results: seconds left on the countdown and of its waiting for prompts, who has a prompt up, who voted to play
-- again, and whether the countdown was waiting last frame.
local returnLeft = 0
local holdLeft = 0
local buying: { [Player]: boolean } = {}
local playAgainVotes: { [Player]: boolean } = {}
-- The whole squad went home in its pods and waits under its EXTRACTED panel: the results' countdown and PLAY AGAIN
-- votes (State Ended), with nothing to buy and nobody to revive.
local isHomeward = false
-- Players who went home while the run goes on without them, each lot under its panel until all of it votes PLAY AGAIN
-- (a fresh run of their own, together) or its countdown runs out (who voted goes on to one, the rest to the lobby).
type THomeward = { Players: { Player }, Votes: { [Player]: boolean }, Left: number }
local homewardLots: { THomeward } = {}
local wasHeld = false
-- Players whose body is on its way, bought back up or come into the run: nobody stands, and it is not a wipe.
local reviving: { [Player]: boolean } = {}
-- Players the `killtest` command downed: down, but not a wipe even alone, until they are revived.
local testDowns: { [Player]: boolean } = {}
-- A squad revived on the results: each body's blast, where it goes off and the real seconds until it does, and the real
-- seconds the held match waits for a first blast (0: not held).
local blastsDue: { [Player]: { At: Vector3, Left: number } } = {}
local releaseLeft = 0
-- The results' revives this run has had: the next one is dearer (RunProductsCore.ReviveOf).
local revivesBought = 0
-- The mission's prize is each player's once a run, by UserId, as somebody a pod took home may be invited back into it:
-- who was in the run as it was done, and who has been paid it.
local missionBy: { [number]: true } = {}
local missionPaid: { [number]: true } = {}

-- Every type this match may bring: those of its map (TEnemy.Maps) and those of every map.
local function getAllEnemyIds(): { number }
	local ids = table.create(#DataCore.Enemies.Every)
	for _, enemyData in DataCore.Enemies.Every do
		if RoundCore.IsOnMap(enemyData, MatchService.MapName) then table.insert(ids, enemyData.Id) end
	end

	return ids
end

-- Every line goes out again on the next send: a client whose listeners just came up has heard none of them.
local function resendScores()
	for _, score in scores do
		score.SentKills = -1
	end
end

-- The squad screen's lines that changed since they were last sent, to everybody.
local function sendScores()
	for player, score in scores do
		local classId = AbilityService.GetClass(player).Id
		local gold = EconomyService.GetGold(player)
		if
			score.SentKills == score.Kills
			and score.SentDeaths == score.Deaths
			and score.SentGold == gold
			and score.SentClassId == classId
		then
			continue
		end

		score.SentClassId = classId
		score.SentKills = score.Kills
		score.SentDeaths = score.Deaths
		score.SentGold = gold
		ServerNetworkGame.Score.FireAll(player, classId, score.Kills, score.Deaths, gold)
	end
end

-- What `run` has to beat, by `player`'s record of this kind of run (RecordKey): their best wave on its map, which the
-- results' NEW BEST is measured against, and the rest of what the lobby's record compares the run with.
local function readRecord(player: Player, run: typeof(RUN_STUB))
	local profile = DatabaseService.Get(player)
	local record = if profile then profile.Records[RoundService.RecordKey] else nil
	bestAtStart[player] = if record then record.HighestReached else 0
	run.BestSecondsBefore = if record then record.BestSeconds or 0 else 0
	run.BestKillsBefore = if record then record.BestKills or 0 else 0
	run.BestGemsBefore = if record then record.BestGems or 0 else 0
end

local function beginRun(player: Player, isLate: boolean)
	-- Before the funnel is told of this one: an older save's first runs are counted by it.
	if not TutorialService.IsOn then newcomers.Begin(player, isLate) end
	local profile = DatabaseService.Get(player)
	local run = table.clone(RUN_STUB)
	readRecord(player, run)
	if profile then
		run.LevelBefore = profile.Level
		run.XpBefore = profile.Xp
	end
	run.IsLate = isLate
	runs[player] = run
	RunAnalyticsService.Begin(player, MatchService.MapName, MatchService.Difficulty, isLate)
	-- The tutorial brings its own buttons in.
	local isFirst = not TutorialService.IsOn and AnalyticsEventsService.IsFirstRun(player)
	ServerNetworkSquad.FirstRun.Fire(player, isFirst)
end

-- Loaded, past any ad, their token read and profile opened, with a character every client knows.
local function isReady(player: Player): boolean
	if not loadedPlayers[player] or not fetchedPlayers[player] or not dataPlayers[player] then return false end
	return readyPlayers[player] == true and herePlayers[player] == true and not undressedPlayers[player]
end

-- `player` still loads as the run goes on: their body is held where it stands until it is theirs.
local function leaveBehind(player: Player)
	behind[player] = true
	watching.Set(player, false)
	CharacterService.HoldStill(player)
	ServerNetworkSquad.Behind.Fire(player, true)
end

-- The run going on, told to `player`, for whom no arrival comes.
local function sendRun(player: Player)
	ServerNetworkGame.MatchStarted.Fire(player, MapsCore.INDEX[MatchService.MapName] or 0)
	ServerNetworkSquad.Behind.Fire(player, false)
	RoundService.SendState(player)
	MissionsService.SendState(player)
	EventsService.SendState(player)
	LoanerService.SendState(player)
end

-- `player` is in after the run began, or waited for no more: their body is theirs. One whose save has yet to open is told
-- of the run as it does (OnDataLoaded).
local function settle(player: Player)
	behind[player] = nil
	watching.Set(player, loadedPlayers[player] == true)
	CharacterService.LetGo(player)
	if dataPlayers[player] then sendRun(player) end
end

-- Whether the first wave waits for nobody any more.
local function isSquadIn(): boolean
	local now = os.clock()
	for player in behind do
		if now - (waitingSince[player] or now) < Tune.STRAGGLER_SECONDS then return false end
	end
	return isWaitOver or #Players:GetPlayers() >= MatchService.SupposedPlayers
end

-- The run's records are of the squad as its first wave comes: somebody waited for may have never come.
local function setRecords()
	local key = MapsCore.RecordKey(MatchService.MapName, #Players:GetPlayers() + BotsService.Count())
	if key == RoundService.RecordKey then return end
	RoundService.RecordKey = key
	for player, run in runs do
		readRecord(player, run)
	end
end

-- Nobody is waited for any more: one still loading takes their chances in the wave as anybody does. Held on, their body
-- could not fall, and the squad's wipe would never come; told nothing, a wipe would leave them under their loading screen.
local function endWait()
	isBeginOwed = false
	if waitThread then task.cancel(waitThread) end
	waitThread = nil
	setRecords()
	for player in behind do
		settle(player)
	end
end

-- The first countdown, once the squad is down and all of it is in.
local function tryBegin()
	if not isBeginOwed or isArrivalOwed or MatchService.State ~= EMatchState.Running then return end
	if StoryScenesService.IsOpening() or not isSquadIn() then return end
	endWait()
	RoundService.Begin()
end

-- The pods bring the squad down (`isAfterOpening`: only the end of it is seen), and the first countdown follows its scene,
-- which holds the match. `left`: what the mission's opening leaves on the map (StoryScenesService). Monsters standing are the
-- first wave, with no countdown, and the squad is at the pods it saw come down; with somebody still loading they come with
-- the wave instead.
local function land(left: StoryScenesService.TLeft?)
	if MatchService.State ~= EMatchState.Running then return end
	if left then
		PodService.Arrive(Players:GetPlayers(), true, left.Pods, left.LookAt)
	else
		PodService.Arrive(Players:GetPlayers())
	end
	local stands = if left then left.Stands else nil
	if not stands or not isSquadIn() then
		tryBegin()
		return
	end
	endWait()
	RoundService.BeginStanding(stands)
end

local function arrive()
	if not isArrivalOwed then return end
	isArrivalOwed = false
	arrivalTimes.Mark("pods")
	arrivalTimes.Report()
	if arrivalThread and coroutine.running() ~= arrivalThread then task.cancel(arrivalThread) end
	arrivalThread = nil

	-- The tutorial's intro brings them down instead, and begins the waves itself once they are out.
	if TutorialService.IsOn then
		if TutorialService.Begin(Players:GetPlayers()) then
			isBeginOwed = false
			return
		end
		-- No room for its landing on this map: an ordinary run, kept as one.
		warn("[MatchService] the tutorial has nowhere to land: an ordinary run instead")
		TutorialService.SetOn(false)
		EquipmentService.SetBare(false)
	end
	-- The mission's opening first, where it has one to show: it brings the pods down itself.
	if not StoryScenesService.Open(land) then land() end
end

-- Once every screen here has lifted, so nobody watches the start of it under theirs.
local function tryArrive()
	if not isArrivalOwed then return end
	for _, player in Players:GetPlayers() do
		if not behind[player] and not liftedPlayers[player] then return end
	end

	arrive()
end

local function startMatch()
	MatchService.State = EMatchState.Running
	MatchService.HasStarted = true
	isBeginOwed = true
	arrivalTimes.Mark("started")
	-- What is switched off now reaches what players carry, before anything below reads their weapons and class.
	SwitchesCore.Settle()
	MatchService.Difficulty = MapsCore.DifficultyOn(MatchService.Difficulty)
	local players = Players:GetPlayers()
	-- Company is company: a run with bots is no solo one on the boards.
	RoundService.RecordKey = MapsCore.RecordKey(MatchService.MapName, #players + BotsService.Count())
	RoundService.MapName = MatchService.MapName
	RoundService.Difficulty = MatchService.Difficulty
	EnemyMovementService.SetDifficulty(MatchService.Difficulty)
	EconomyService.SetDifficulty(MatchService.Difficulty)
	table.clear(bonusGems)
	table.clear(bestAtStart)
	table.clear(runs)
	for _, player in players do
		-- Theirs begins as their save opens (OnDataLoaded).
		if dataPlayers[player] then beginRun(player, false) end
		if isReady(player) then
			watching.Set(player, true)
		else
			leaveBehind(player)
		end
	end

	TimeService.Reset()
	EconomyService.ResetRun()
	WeaponService.ResetRun()
	AbilityService.ResetRun()
	-- Before the characters: their max health is set again from their passives, the relics' gone.
	RelicsService.ResetRun()
	CharacterService.ResetRun()
	EquipmentTricksService.ResetRun()
	UpgradesService.ResetRun()
	WeaponPadService.ResetRun()
	LoanerService.ResetRun()
	-- After the run upgrades are cleared: a potion adds to their sums.
	MutationService.DrinkAll(players)
	-- The game clock starts over with the run, and so does everybody's line.
	nextScoresAt = 0
	for _, score in scores do
		score.Kills = 0
		score.Deaths = 0
		score.SentKills = -1
	end

	Network.Server.Enemies.TypesForMatch.FireAll(getAllEnemyIds())
	-- One still loading is told as they come in: their screen would lift in the middle of a scene.
	ServerNetworkGame.MatchStarted.FireList(watching.All(), MapsCore.INDEX[MatchService.MapName] or 0)
	EnemyMovementService.IsRunning = true
	isArrivalOwed = true
	if arrivalThread then task.cancel(arrivalThread) end
	arrivalThread = task.delay(Tune.LIFT_WAIT_SECONDS, arrive)
	-- An opening's word goes out on the other network (NetworkMeta): sent in one frame with the run's own, it came first,
	-- and the run's start then ended the scene it had just begun (every run started over: nobody has a screen to lift).
	task.delay(Tune.ARRIVE_AFTER, tryArrive)
end

-- How far into the place `player` has come, once both their profile and the party's token are read: the funnel's steps
-- before the run is on (what came first is told again and counted once).
local function logArrival(player: Player)
	if not dataPlayers[player] or not fetchedPlayers[player] then return end
	local isTutorial = TutorialService.IsOn
	AnalyticsEventsService.LogOnboarding(player, if isTutorial then "ArrivedInTutorial" else "ArrivedInRun")
	if loadedPlayers[player] then
		AnalyticsEventsService.LogOnboarding(player, if isTutorial then "TutorialLoaded" else "RunLoaded")
	end
	if liftedPlayers[player] then
		AnalyticsEventsService.LogOnboarding(player, if isTutorial then "TutorialScreenLifted" else "RunScreenLifted")
	end
end

-- Their profile or their token has been read: with both, they are in.
local function checkArrived(player: Player)
	if not dataPlayers[player] or not fetchedPlayers[player] then return end
	if TutorialService.IsOn then TutorialService.CountArrival(player) end
	logArrival(player)
end

-- Whether the run may begin with the rest of the squad still loading: the first run alone, never the tutorial's, once
-- everybody has a body to be shown or their time is up.
local function canStartApart(): boolean
	if not firstInAt or MatchService.HasStarted or TutorialService.IsOn then return false end
	local waited = os.clock() - firstInAt
	if waited >= Tune.BODIES_WAIT_SECONDS then return true end
	local players = Players:GetPlayers()
	if waited < Tune.APART_AFTER_SECONDS or #players < MatchService.SupposedPlayers then return false end
	for _, player in players do
		if not readyPlayers[player] then return false end
	end

	return true
end

local function tryStart()
	if MatchService.State ~= EMatchState.Waiting or not isArenaBaked then return end
	local now = os.clock()
	local isWaiting = false
	local present = 0
	for _, player in Players:GetPlayers() do
		if isReady(player) then
			present += 1
		elseif not isWaitOver or now - (waitingSince[player] or now) < Tune.STRAGGLER_SECONDS then
			isWaiting = true
		end
	end
	if present == 0 then
		firstInAt = nil
		return
	end
	if not firstInAt then
		firstInAt = now
		-- A hair past each: a thread's clock and this one may differ by as much.
		task.delay(Tune.APART_AFTER_SECONDS + 0.05, tryStart)
		task.delay(Tune.BODIES_WAIT_SECONDS + 0.05, tryStart)
	end

	-- Before the timeout, the whole party; after it, whoever made it. The pods bring them down once every loading screen
	-- that is in has lifted (arrive).
	local isWhole = not isWaiting and (isWaitOver or present >= math.max(MatchService.SupposedPlayers, 1))
	if isWhole or canStartApart() then startMatch() end
end

-- `player` is waited for from now, STRAGGLER_SECONDS at most.
local function waitFor(player: Player)
	waitingSince[player] = os.clock()
	task.delay(Tune.STRAGGLER_SECONDS + 0.1, tryStart)
end

-- The last wave reached: one still in its countdown, or behind the rest before it, was not (RoundService records one as
-- it opens).
local function getWaveReached(): number
	local state = RoundService.State
	local isBefore = state == RoundService.ERoundState.Preparing or state == RoundService.ERoundState.Resting
	return if isBefore then RoundService.Round - 1 else RoundService.Round
end

local function resetRun()
	-- Before the bodies and the commands used are forgotten. Whoever went home in a pod is out of it already.
	RunAnalyticsService.EndAll("Wiped", getWaveReached(), math.floor(TimeCore.GameClock))
	TutorialService.Stop()
	isArrivalOwed = false
	isBeginOwed = false
	for player in behind do
		CharacterService.LetGo(player)
	end
	table.clear(behind)
	if arrivalThread then task.cancel(arrivalThread) end
	arrivalThread = nil
	table.clear(buying)
	table.clear(playAgainVotes)
	isHomeward = false
	table.clear(reviving)
	table.clear(testDowns)
	table.clear(blastsDue)
	releaseLeft = 0
	revivesBought = 0
	newcomers.Clear()
	table.clear(missionBy)
	table.clear(missionPaid)
	-- Before the bodies go: a boss whose ending plays is not to be killed by the scene's end.
	StoryScenesService.Reset()
	RoundService.Stop()
	RestService.Reset()
	EnemyMovementService.IsRunning = false
	EnemyAttacksService.Reset()
	-- What the abilities placed (statues, pods, guards, cauldrons) goes with the run, not at the next one's start after
	-- the long wait for fresh bodies. Before the bodies and wards go: a kind's Clear lets go of the ones it holds.
	AbilityService.ResetRun()
	EnemiesService.ClearAll()
	DefenseService.ClearAll()
	BotsService.ResetRun()
	-- Every caller ends the run: PLAY AGAIN's next one must not add its kills to this one's on the boards.
	LeaderboardService.NewRun()
	runCheats.ClearRun()
end

-- PLAY AGAIN, Studio's loop and the fallback when there is no lobby: clear the arena and start over from nothing,
-- every player on a fresh body where the map spawns them.
function MatchService.Restart()
	resetRun()
	-- Not in resetRun: the results' doubling is still granted while the squad is on its way to the lobby.
	PurchasesService.ForgetAsked()
	MatchService.State = EMatchState.Waiting
	-- Before the new bodies, which put on what they wear as they come in.
	EquipmentService.SetBare(TutorialService.IsOn)

	-- Every body is replaced: each registers again through OnCharacterReady, which calls tryStart, and is dressed
	-- through CharacterAppearanceLoaded.
	table.clear(readyPlayers)
	for _, player in Players:GetPlayers() do
		undressedPlayers[player] = true
		waitFor(player)
	end
	if undressedThread then task.cancel(undressedThread) end
	undressedThread = task.delay(Tune.APPEARANCE_WAIT_SECONDS, function()
		undressedThread = nil
		if next(undressedPlayers) == nil then return end
		table.clear(undressedPlayers)
		tryStart()
	end)

	-- The results held the clock: the new bodies are spawned under a running one.
	TimeService.SetTimeScale(1)
	CharacterService.RespawnAll()
	isWaitOver = true
	tryStart()
end

-- The `killtest` command: `player` stays down without ending the run, even alone, until something revives them.
function MatchService.HoldDown(player: Player)
	testDowns[player] = true
end

-- Every monster on the map blown up by `player`, who is paid for the kills: from where they stand, or from a squad mate
-- when they are down. False with nothing to kill.
function MatchService.Nuke(player: Player): boolean
	if MatchService.State ~= EMatchState.Running or EnemiesService.GetCount() == 0 then return false end
	local killerEntity = getCharacterEntityFromPlayer(player)
	local root = if killerEntity then World:get(killerEntity, Components.HumanoidRootPart) else nil
	if not root then
		for _, standing in World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive) do
			root = standing
			break
		end
	end

	local origin = if root then root.Position else Vector3.zero
	ServerNetworkGame.NukedAll.FireAll(player, origin, EnemiesService.GetCount())
	UpgradesService.HoldForNuke()
	EnemiesService.KillAll(killerEntity, origin)
	return true
end

-- A bought Gold pack: `amount` run Gold to `player` (`source`: the console's says so), and the show of it arriving to
-- everybody. Both go out in one flush, so the buyer's counter never sees the Gold without the coins that carry it in.
function MatchService.GrantGold(player: Player, amount: number, source: string?)
	EconomyService.AddGold(player, amount, source or EEconomySources.Robux)
	ServerNetworkGame.GoldBought.FireAll(player, amount)
end

local function isRunOver(): boolean
	return MatchService.State == EMatchState.Ended or MatchService.State == EMatchState.Returning
end

-- Counts a failed return. True when it may be tried again; past RETURN_RETRIES the player is kicked with a message,
-- since the run is over and cleared and there is nothing left to keep them in.
local function countFailedReturn(player: Player): boolean
	returning[player] = nil
	local tries = (teleportTries[player] or 0) + 1
	teleportTries[player] = tries
	if tries <= Tune.RETURN_RETRIES then return true end
	-- One a pod took home has no run to stay in.
	if leaving[player] and not isRunOver() and not CharacterService.IsGone(player) then
		leaving[player] = nil
		teleportTries[player] = nil
		return false
	end
	player:Kick("Could not get you back to the lobby. Please rejoin.")
	return false
end

-- One player at a time, so one who cannot be teleported does not hold back the rest. A call that errors is tried
-- again a moment later, as is one that fails after it returned (TeleportInitFailed).
local function teleportToLobby(player: Player)
	if not player.Parent or returning[player] then return end
	if not isRunOver() and not leaving[player] then return end
	returning[player] = true
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, EPlaceIds.Lobby, { player })
	if ok then
		AnalyticsEventsService.LogOnboarding(player, "SentToLobby")
		return
	end
	warn(`[MatchService] return of {player.Name} to the lobby failed: {err}`)
	if countFailedReturn(player) then task.delay(Tune.RETURN_RETRY_SECONDS, teleportToLobby, player) end
end

local function returnToLobby()
	local players = Players:GetPlayers()
	if #players == 0 then return end

	-- Studio cannot teleport, and a place with no lobby yet has nowhere to go: run it again instead.
	if RunService:IsStudio() or EPlaceIds.Lobby == 0 then
		MatchService.Restart()
		return
	end

	for _, player in players do
		task.spawn(teleportToLobby, player)
	end
end

-- PLAY AGAIN after going home: `players` sent together into a fresh run of this one's map, difficulty and mission, on a
-- reserved server of their own, as a lobby pad sends a party. One that cannot go is sent to the lobby.
local function launchRun(players: { Player })
	if #players == 0 then return end
	for _, player in players do
		returning[player] = true
	end

	local ok, err = pcall(function()
		local token = HttpService:GenerateGUID(false)
		local code = TeleportService:ReserveServer(EPlaceIds.Game)
		JoinData.StoreAsync(token, {
			SupposedPlayers = #players,
			PadName = "PlayAgain",
			MapName = MatchService.MapName,
			Difficulty = MatchService.Difficulty,
			Mission = MissionsService.ChosenName(),
			AccessCode = code,
			HostUserId = players[1].UserId,
			Bots = BotsService.Party(),
		})
		TeleportService:TeleportToPrivateServer(EPlaceIds.Game, code, players, nil, { SecureToken = token })
	end)
	if ok then
		for _, player in players do
			VisitsService.MarkSent(player, "next run")
		end
		return
	end

	warn(`[MatchService] PLAY AGAIN's new run failed: {err}`)
	for _, player in players do
		returning[player] = nil
		task.spawn(teleportToLobby, player)
	end
end

-- The benchmark's `@map` (BenchService.GoToMap): `player` alone into a fresh run on it, their bench going on there.
local function goToMap(player: Player, mapName: string, filter: string): string?
	local map = nil
	for _, one in MapsCore.LIST do
		if string.lower(one.Name) == string.lower(mapName) then map = one end
	end
	if not map then return `No map is called {mapName}.` end
	if RunService:IsStudio() then return "Studio does not teleport: `bench.py studio game --map=` picks its map." end

	local ok, err = pcall(function()
		local token = HttpService:GenerateGUID(false)
		local code = TeleportService:ReserveServer(EPlaceIds.Game)
		JoinData.StoreAsync(token, {
			SupposedPlayers = 1,
			PadName = "Bench",
			MapName = map.Name,
			AccessCode = code,
			HostUserId = player.UserId,
			Bench = filter,
		})
		TeleportService:TeleportToPrivateServer(EPlaceIds.Game, code, { player }, nil, { SecureToken = token })
	end)
	return if ok then nil else `Could not go there: {err}`
end
BenchService.GoToMap = goToMap

-- A wait to play again run out: `voters` go on to a fresh run together, the rest of `players` to the lobby.
local function sendOn(voters: { Player }, players: { Player })
	launchRun(voters)
	for _, player in players do
		if not table.find(voters, player) then task.spawn(teleportToLobby, player) end
	end
end

-- Who of `lot` voted PLAY AGAIN.
local function votersOf(lot: THomeward): { Player }
	local voters = {}
	for _, player in lot.Players do
		if lot.Votes[player] then table.insert(voters, player) end
	end

	return voters
end

-- A lot gone home sets off once all of it voted, else hears its count and countdown.
local function checkHomeward(lot: THomeward)
	local voters = votersOf(lot)
	if #lot.Players > 0 and #voters < #lot.Players then
		for _, player in lot.Players do
			ServerNetworkGame.ReturnTimer.Fire(player, math.max(lot.Left, 0), false)
			ServerNetworkGame.PlayAgainVotes.Fire(player, #voters, #lot.Players)
		end
		return
	end

	local index = table.find(homewardLots, lot)
	if index then table.remove(homewardLots, index) end
	launchRun(voters)
end

-- The lot gone home that `player` is in, if any.
local function homewardOf(player: Player): THomeward?
	for _, lot in homewardLots do
		if table.find(lot.Players, player) then return lot end
	end

	return nil
end

-- `player` is out of the lot they went home with (the lobby, or gone): the rest sets off without waiting for them.
local function leaveHomeward(player: Player)
	local lot = homewardOf(player)
	if not lot then return end
	table.remove(lot.Players, table.find(lot.Players, player) :: number)
	lot.Votes[player] = nil
	checkHomeward(lot)
end

-- A friend who came in after the run ended: back to the lobby. Studio cannot teleport, and its loop starts the run over
-- with everybody in it.
local function sendLateArrivalBack(player: Player)
	if RunService:IsStudio() or EPlaceIds.Lobby == 0 then return end
	task.spawn(teleportToLobby, player)
end

local function sendReturnTimer()
	ServerNetworkGame.ReturnTimer.FireAll(math.max(returnLeft, 0), wasHeld)
end

-- A prompt has closed: at least AFTER_BUYING_SECONDS of the countdown left for its receipt. What that adds comes out of
-- the prompts' own time, or one opened and closed over and over would keep the squad here for good.
local function leaveTimeForReceipt()
	local added = math.clamp(Tune.AFTER_BUYING_SECONDS - returnLeft, 0, math.max(holdLeft, 0))
	returnLeft += added
	holdLeft -= added
	wasHeld = holdLeft > 0 and next(buying) ~= nil
	sendReturnTimer()
end

-- What `player` wears as the record keeps it (TMatchMember.Dress), nil while their profile is not open.
local function packedDressOf(player: Player): { number }?
	local profile = DatabaseService.Get(player)
	if not profile then return nil end
	local packed = {}
	EquipmentCore.PackDress(EquipmentCore.DressOf(EquipmentCore.SaveOf(profile.Equipment)), packed)

	return packed
end

-- Everybody in the run, for the lobby's record of it, and their kills together.
local function squadOf(): ({ TProfile.TMatchMember }, number)
	local squad: { TProfile.TMatchMember } = {}
	local squadKills = 0
	for member, memberScore in scores do
		squadKills += memberScore.Kills
		squad[#squad + 1] = {
			UserId = member.UserId,
			Name = member.Name,
			ClassId = AbilityService.GetClass(member).Id,
			Kills = memberScore.Kills,
			Dress = packedDressOf(member),
		}
	end

	return squad, squadKills
end

-- Writes `player`'s run as it stands into their profile for the lobby to show (TProfile.LastMatch), with the longest
-- run on the map, and a trophy the first time this run beats their best wave. As the run ends, and as they leave it.
-- The tutorial's is saveTutorial's, and only once it is seen through (unsavedRun).
local function saveRun(player: Player, wave: number, seconds: number)
	if unsavedRun.IsOn then return end
	local run = runs[player]
	local score = scores[player]
	if not run or not score then return end

	local squad, squadKills = squadOf()

	-- A friend who came in part way through gets no trophy and no record for a run they did not play from the start,
	-- and nor does a run with console commands in it (runCheats).
	local isLate = run.IsLate or runCheats.IsMarked(player)
	local isTrophy = not isLate and not run.HasTrophy and wave > (bestAtStart[player] or 0)
	if isTrophy then run.HasTrophy = true end
	if not isLate then LeaderboardService.ReachWave(player, wave) end
	local gems = EconomyService.GetRunGems(player) + (bonusGems[player] or 0)
	local key = RoundService.RecordKey
	DatabaseService.Update(player, function(profile)
		profile.LastMatch = {
			MapName = MatchService.MapName,
			Wave = wave,
			BestWaveBefore = bestAtStart[player] or 0,
			Seconds = seconds,
			BestSecondsBefore = run.BestSecondsBefore,
			Gems = gems,
			BestGemsBefore = run.BestGemsBefore,
			Kills = score.Kills,
			BestKillsBefore = run.BestKillsBefore,
			SquadKills = squadKills,
			LevelBefore = run.LevelBefore,
			XpBefore = run.XpBefore,
			XpWaves = run.XpWaves,
			XpBosses = run.XpBosses,
			Squad = squad,
			WasBought = if PurchasesService.HasSoldForRun() then true else nil,
		}

		if not isLate then
			local record: TProfile.TRecord = profile.Records[key] or { HighestReached = 0, HighestCompleted = 0 }
			-- Something bought in the run raises the record and never the boards' figure (LeaderboardsCore.HoldBoard).
			LeaderboardsCore.HoldBoard(record)
			record.BestSeconds = math.max(record.BestSeconds or 0, seconds)
			record.BestKills = math.max(record.BestKills or 0, score.Kills)
			record.BestGems = math.max(record.BestGems or 0, gems)
			if not PurchasesService.HasSoldForRun() then
				record.BoardKills = math.max(record.BoardKills or 0, score.Kills)
			end
			profile.Records[key] = record
		end

		if isTrophy then
			local stats = profile.Stats or { Deaths = 0, Trophies = 0 }
			stats.Trophies += 1
			profile.Stats = stats
		end

		return true
	end)
end

-- Writes the tutorial's run, seen through, for the lobby to show: what `player` did in it. No record or trophy comes of it,
-- and what it does not have (Gems, Xp, a best, and a wave where it counts none: TutorialCore.COUNTS_WAVES) is 0: the
-- lobby shows none of those (TutorialGold).
local function saveTutorial(player: Player)
	local run = runs[player]
	local score = scores[player]
	if not run or not score then return end

	local squad, squadKills = squadOf()
	local seconds = math.floor(TimeCore.GameClock)
	DatabaseService.Update(player, function(profile)
		profile.LastMatch = {
			MapName = MatchService.MapName,
			Wave = if TutorialCore.COUNTS_WAVES then TutorialCore.WAVES else 0,
			BestWaveBefore = 0,
			Seconds = seconds,
			BestSecondsBefore = 0,
			Gems = 0,
			Kills = score.Kills,
			SquadKills = squadKills,
			LevelBefore = run.LevelBefore,
			XpBefore = run.XpBefore,
			XpWaves = 0,
			XpBosses = 0,
			Squad = squad,
			TutorialGold = EconomyService.GetRunGold(player),
		}
		return true
	end)
end

-- Everybody is down. The run is held, not cleared: the clock stops with every body where it stands, so a revive
-- bought on the results goes on from here.
local function endMatch()
	if MatchService.State ~= EMatchState.Running then return end
	MatchService.State = EMatchState.Ended
	-- The last kills and the last death are on the squad screen behind the results.
	sendScores()
	TimeService.SetTimeScale(0)
	-- A boss they beat before they fell: its chests are in this run's Gems below.
	ChestsService.PayOwed()
	returnLeft = Tune.RETURN_TO_LOBBY_SECONDS
	holdLeft = Tune.BUYING_HOLD_SECONDS
	wasHeld = false

	local squadKills = 0
	for _, score in scores do
		squadKills += score.Kills
	end

	local wave = getWaveReached()
	local seconds = math.floor(TimeCore.GameClock)
	local players = {}
	for _, player in Players:GetPlayers() do
		-- One a pod took home is under a panel of their own.
		if not CharacterService.IsGone(player) then table.insert(players, player) end
	end
	local reviveProduct = RunProductsCore.ReviveOf(revivesBought)
	for _, player in players do
		saveRun(player, wave, seconds)
		local bonus = bonusGems[player] or 0
		local earned = EconomyService.GetRunGems(player)
		local tier = doubleGems.GetTier(earned - bonus)
		local run = runs[player]
		ServerNetworkGame.MatchEnded.Fire(player, {
			Wave = wave,
			IsNewBest = not (run and run.IsLate)
				and not runCheats.IsMarked(player)
				and wave > (bestAtStart[player] or 0),
			SquadKills = squadKills,
			SecondsSurvived = seconds,
			Gems = earned + bonus,
			DoubleProductId = if tier and SwitchesCore.IsProductOn(tier.ProductId) then tier.ProductId else 0,
			ReviveProductId = if SwitchesCore.IsProductOn(reviveProduct) then reviveProduct else 0,
			ReturnSeconds = returnLeft,
		})
		AnalyticsEventsService.LogOnboarding(player, "FirstRunOver")
		if SwitchesCore.IsProductOn(reviveProduct) then AnalyticsEventsService.LogOffer(player, "Revive", "Shown") end
		if tier and SwitchesCore.IsProductOn(tier.ProductId) then
			AnalyticsEventsService.LogOffer(player, "DoubleGems", "Shown")
		end
	end

	ServerNetworkGame.PlayAgainVotes.FireAll(0, #players)
end

local giveFreeRevive: () -> ()

local function checkWiped()
	if MatchService.State ~= EMatchState.Running or next(reviving) ~= nil or next(testDowns) ~= nil then return end
	-- Nothing has come yet: a fall is stood up again (OnCharacterDied).
	if isBeginOwed then return end
	-- Down as its boss fell: they have won, and its kill, after the scene, stands them back up.
	if StoryScenesService.IsEnding() then return end
	if CharacterService.CountAlive() > 0 then return end
	-- With somebody in one of their first runs, the first time nobody stands is not the end (NewcomerCore).
	if newcomers.TakeChance() then
		giveFreeRevive()
		return
	end
	-- A body a boss is finishing is not down for good yet: a revive bought in time breaks them out.
	if CharacterService.HasClaims() then return end
	endMatch()
end

-- Starts the run over once everybody who played it has voted and nobody is in the middle of buying something from this
-- one; otherwise tells everyone the count. Somebody who arrived after it ended is on their way back to the lobby, with
-- no results to vote on.
local function checkPlayAgain()
	if MatchService.State ~= EMatchState.Ended then return end
	local count, needed = 0, 0
	for _, player in Players:GetPlayers() do
		if not runs[player] then continue end
		needed += 1
		if playAgainVotes[player] then
			count += 1
		end
	end

	if needed > 0 and count >= needed and next(buying) == nil then
		local map = MapsCore.MAPS[MatchService.MapName]
		local mission = MissionsService.ChosenName()
		local isMissionOn = mission == nil or SwitchesCore.IsOn("Missions", mission)
		if isMissionOn and (not map or MapsCore.IsOn(map)) then
			MatchService.Restart()
			return
		end
		-- The map or its mission was switched off while they played it, and a server only ever places one: back to the
		-- lobby for another.
		returnLeft = 0
	end

	ServerNetworkGame.PlayAgainVotes.FireAll(count, needed)
end

-- Holds off the wipe until `player`'s body is ready, or never comes (REVIVE_SETTLE_SECONDS).
local function awaitBody(player: Player)
	reviving[player] = true
	task.delay(Tune.REVIVE_SETTLE_SECONDS, function()
		if not reviving[player] then return end
		reviving[player] = nil
		checkWiped()
	end)
end

-- A body of the squad being revived on the results, or a free revive's, comes back where it fell; once it stands, its
-- blast is due.
local function reviveWithBlast(player: Player)
	local standing = CharacterService.Revive(player)
	if not standing or MatchService.State ~= EMatchState.Running or not player.Parent then return end
	blastsDue[player] = { At = standing, Left = EnemiesCore.REVIVE_BLAST_AFTER }
end

-- New players' own (NewcomerCore): the whole squad back up where each fell once the last fall is seen, each with their
-- blast, the match going on all the while. One a boss is finishing breaks out, as by any revive.
function giveFreeRevive()
	for _, player in Players:GetPlayers() do
		if not runs[player] or not CharacterService.CanRevive(player) then continue end
		VisitsService.Note(player, "Free revive")
		awaitBody(player)
		task.delay(NewcomerCore.CHANCE_AFTER, function()
			-- Stood up already by something else, or the run is another.
			if reviving[player] then reviveWithBlast(player) end
		end)
	end
end

-- The results' revive, bought by `buyer` (or the console's under the results): the whole squad comes back up where each
-- fell, built from their bricks while the match stays held as it stood, and a blast out of each body as it stands throws
-- the crowd away (EnemiesService's ReviveBlast) and lets the match go. Who came into the run after it ended is on their
-- way to the lobby. False when the squad is not wiped under the results.
function MatchService.ReviveSquad(buyer: Player): boolean
	if MatchService.State ~= EMatchState.Ended or isHomeward then return false end
	MatchService.State = EMatchState.Running
	table.clear(buying)
	table.clear(playAgainVotes)
	table.clear(blastsDue)
	releaseLeft = Tune.REVIVE_RELEASE_SECONDS
	-- Nothing the squad's kills call comes down on the show.
	UpgradesService.HoldForNuke()
	ServerNetworkGame.MatchResumed.FireAll(buyer)
	for _, player in Players:GetPlayers() do
		if not runs[player] or not CharacterService.CanRevive(player) then continue end
		awaitBody(player)
		task.spawn(reviveWithBlast, player)
	end

	return true
end

-- The held match goes on.
local function releaseRevive()
	releaseLeft = 0
	TimeService.SetTimeScale(1)
end

-- A revived body's blast goes off where it stands; the first lets the held match go, in a beat of slow motion as it
-- throws the crowd.
local function setOffBlast(player: Player, at: Vector3)
	if MatchService.State ~= EMatchState.Running then return end
	if releaseLeft > 0 then
		releaseRevive()
		TimeService.SlowMotion(Tune.REVIVE_SLOW)
	end
	ServerNetworkGame.ReviveBlast.FireAll(player, at)
	EnemiesService.ReviveBlast(getCharacterEntityFromPlayer(player), at :: any)
end

-- The results' countdown ran out. Gone home, who voted PLAY AGAIN goes on to a fresh run, the rest to the lobby.
local function leaveResults()
	local voters = {}
	if isHomeward then
		for _, player in Players:GetPlayers() do
			if playAgainVotes[player] then table.insert(voters, player) end
		end
	end

	MatchService.State = EMatchState.Returning
	resetRun()
	if #voters == 0 or RunService:IsStudio() or EPlaceIds.Lobby == 0 then
		returnToLobby()
		return
	end

	sendOn(voters, Players:GetPlayers())
end

-- Whether a friend invited now may come in: the run has not ended and there is room in the squad.
local function isListable(): boolean
	if not accessCode then return false end
	local state = MatchService.State
	if state ~= EMatchState.Waiting and state ~= EMatchState.Running then return false end
	return #Players:GetPlayers() < InvitesCore.MATCH_MAX_PLAYERS
end

-- Keeps the listing in step with the run for as long as the server is up. A write that fails is tried on the next
-- poll.
local function keepListed()
	local isListed = false
	local listedAt = -math.huge
	while true do
		local shouldList = isListable()
		local now = os.clock()
		if shouldList and (not isListed or now - listedAt >= Tune.LISTING_REFRESH_SECONDS) then
			local ok, err = pcall(JoinData.OpenAsync, game.JobId, {
				AccessCode = accessCode :: string,
				MapName = MatchService.MapName,
				Difficulty = MatchService.Difficulty,
			})
			if ok then
				isListed = true
				listedAt = now
			else
				warn("[MatchService] listing the match failed:", err)
			end
		elseif not shouldList and isListed then
			local ok, err = pcall(JoinData.CloseAsync, game.JobId)
			if ok then
				isListed = false
			else
				warn("[MatchService] unlisting the match failed:", err)
			end
		end
		task.wait(Tune.LISTING_POLL_SECONDS)
	end
end

-- Yields while it bakes.
local function placeArena()
	if isArenaPlaced then return end
	isArenaPlaced = true
	-- A run set up before the switches came would play what they turn off. Config down: played as the game ships.
	if not ConfigsCore.WaitFor(EConfigKeys.Disabled, Tune.SWITCHES_WAIT_SECONDS) then
		warn("[MatchService] the live switches have not come: the run starts with nothing switched off")
	end
	arrivalTimes.Mark("switches")
	-- In Studio nobody comes from a lobby: ServerStorage.StudioMap (a StringValue saved with the place) names the map.
	local picked = if RunService:IsStudio() then ServerStorage:FindFirstChild("StudioMap") else nil
	if picked and picked:IsA("StringValue") and MapsCore.MAPS[picked.Value] then MatchService.MapName = picked.Value end
	local map = MapsCore.MAPS[MatchService.MapName]
	-- Switched off while the party was on its way.
	if map and not MapsCore.IsOn(map) then MatchService.MapName = MapsCore.FirstOn().Name end
	MissionsService.DropIfOff()
	-- The party's bots were named before the switches were known here.
	BotsService.SetParty(BotsService.Party())
	arenaMap.Place(MatchService.MapName)
	arrivalTimes.Mark("map placed")
	-- Nobody plays yet, but the players' arrival is being answered: most of each frame.
	ArenaCore.Bake(
		ArenaCore.RestAfter(function()
			return 0.01
		end),
		true
	)
	isArenaBaked = true
	arrivalTimes.Mark("baked")
	tryStart()
end

-- The benchmark `player` came here for, once their save is open: their client waits for its loading screen and the run.
local function startBench(player: Player)
	local filter = benchOwed[player]
	if filter and BenchService.Start(player, filter) then benchOwed[player] = nil end
end

MatchService.OnStart = function()
	SwitchesCore.HoldChanges()
	abilitiesArena.Install()
	tricksArena.Install()
	emotesArena.Install()
	-- A server shutting down takes nobody else.
	game:BindToClose(function()
		if accessCode then pcall(JoinData.CloseAsync, game.JobId) end
	end)

	task.delay(Tune.TOKEN_WAIT_SECONDS, placeArena)
	waitThread = task.delay(Tune.WAIT_FOR_PARTY_SECONDS, function()
		waitThread = nil
		isWaitOver = true
		tryStart()
	end)
end

MatchService.OnPlayerConnected = function(player: Player)
	arrivalTimes.Mark(`{player.Name} in`)
	waitFor(player)
	scores[player] = table.clone(SCORE_STUB)
	player.CharacterAppearanceLoaded:Connect(function()
		arrivalTimes.Mark(`{player.Name} dressed`)
		if not undressedPlayers[player] then return end
		undressedPlayers[player] = nil
		tryStart()
	end)
	-- Their body waits for their ad (CharacterService), and the run stands on it meanwhile.
	if MatchService.State == EMatchState.Running then reviving[player] = true end
	if isBeginOwed then leaveBehind(player) end
	task.spawn(function()
		playerPresence.WaitAsync(player)
		if not player.Parent then return end
		herePlayers[player] = true
		arrivalTimes.Mark(`{player.Name} past ads`)
		if reviving[player] then awaitBody(player) end
		tryStart()
	end)

	local token = JoinData.GetToken(player)
	if token then
		-- A party shares one token; the first of them to arrive reads it for all. A second arrival reading it at the
		-- same time finds it deleted, so only a read message places the map, never a missing one.
		local message = takenTokens[token] or JoinData.TakeAsync(token)
		if message then
			takenTokens[token] = message
			if message.SentAtMs then arrivalTimes.Launched(message.SentAtMs) end
			MatchService.SupposedPlayers = math.max(MatchService.SupposedPlayers, message.SupposedPlayers)
			if MapsCore.MAPS[message.MapName] and not isArenaPlaced then MatchService.MapName = message.MapName end
			-- A friend invited in joins the run as it is set up.
			local difficulty = message.Difficulty
			if not message.IsInvited and difficulty and table.find(MapsCore.DIFFICULTIES, difficulty) then
				MatchService.Difficulty = difficulty
			end
			if not message.IsInvited then MissionsService.Choose(message.Mission) end
			if message.Bots and not MatchService.HasStarted then BotsService.SetParty(message.Bots) end
			if message.HostUserId == player.UserId then benchOwed[player] = message.Bench end
			-- Before anything of the run is set up: its class, and that nothing of it is kept.
			if message.IsTutorial then TutorialService.SetOn(true) end
			if not message.IsInvited and message.HostUserId then RestService.SetHost(message.HostUserId) end
			if type(message.AccessCode) == "string" and not accessCode then
				accessCode = message.AccessCode
				task.spawn(keepListed)
			end
			task.spawn(placeArena)
		end
	else
		if not MatchService.HasStarted and BenchService.IsTutorialAsked(player) then
			if not isArenaPlaced then MatchService.MapName = "FossilDig" end
			TutorialService.SetOn(true)
		end
		task.spawn(placeArena)
	end

	if not player.Parent then return end
	fetchedPlayers[player] = true
	startBench(player)
	arrivalTimes.Mark(`{player.Name} token`)
	checkArrived(player)
	tryStart()
end :: TPlayerEvents.OnPlayerConnected

-- Their profile is open. A late joiner into a running match is caught up on the round and drinks their potions; one
-- who arrives after it ended (a teleport already on its way as the last of the squad went down) has nothing to play
-- and goes back to the lobby.
MatchService.OnDataLoaded = function(player: Player)
	dataPlayers[player] = true
	arrivalTimes.Mark(`{player.Name} profile`)
	checkArrived(player)
	startBench(player)
	if MatchService.State == EMatchState.Running then
		beginRun(player, RoundService.IsLateJoiner(player))
		MutationService.Drink(player)
		Network.Server.Enemies.TypesForMatch.Fire(player, getAllEnemyIds())
		-- One behind is told as they come in (settle).
		if not behind[player] then sendRun(player) end
	elseif isRunOver() and not runs[player] then
		sendLateArrivalBack(player)
	end

	tryStart()
end :: TPlayerEvents.OnDataLoaded

MatchService.OnPlayerDisconnected = function(player: Player)
	benchOwed[player] = nil
	-- Walking out of a run ends it for them: the lobby shows it as it stood. A run already over was saved as it ended.
	local wave, seconds = getWaveReached(), math.floor(TimeCore.GameClock)
	if MatchService.State == EMatchState.Running then
		saveRun(player, wave, seconds)
		RunAnalyticsService.Leave(player, leaving[player] == true, wave, seconds)
	else
		RunAnalyticsService.End(player, "Wiped", wave, seconds)
	end

	loadedPlayers[player] = nil
	herePlayers[player] = nil
	liftedPlayers[player] = nil
	behind[player] = nil
	watching.Set(player, false)
	fetchedPlayers[player] = nil
	dataPlayers[player] = nil
	readyPlayers[player] = nil
	undressedPlayers[player] = nil
	waitingSince[player] = nil
	teleportTries[player] = nil
	returning[player] = nil
	leaving[player] = nil
	scores[player] = nil
	bestAtStart[player] = nil
	bonusGems[player] = nil
	runs[player] = nil
	buying[player] = nil
	blastsDue[player] = nil
	playAgainVotes[player] = nil
	reviving[player] = nil
	testDowns[player] = nil
	leaveHomeward(player)
	-- Leaving can be what makes the rest of the party "everyone", or what leaves nobody standing.
	task.defer(tryStart)
	task.defer(tryArrive)
	task.defer(tryBegin)
	task.defer(checkWiped)
	task.defer(checkPlayAgain)
end :: TPlayerEvents.OnPlayerDisconnected

CharacterService.OnCharacterReady:Connect(function(_, player: Player)
	readyPlayers[player] = true
	arrivalTimes.Mark(`{player.Name} body`)
	reviving[player] = nil
	testDowns[player] = nil
	-- One that came, or was stood up again, while its player loads.
	if behind[player] then CharacterService.HoldStill(player) end
	tryStart()
end)

CharacterService.OnCharacterDied:Connect(function(_, player: Player?)
	local score = if player then scores[player] else nil
	if player and score and MatchService.State == EMatchState.Running then
		score.Deaths += 1
		-- The tutorial keeps nothing, a fall out of its map either (a save with one would be no new player's).
		if not unsavedRun.IsOn then
			DatabaseService.Update(player, function(profile)
				local stats = profile.Stats or { Deaths = 0, Trophies = 0 }
				stats.Deaths += 1
				profile.Stats = stats
				return true
			end)
		end
	end
	-- A fall before the first wave has no wave's end to be revived at.
	if player and isBeginOwed then
		task.defer(CharacterService.Revive, player)
		return
	end
	-- After every other listener: a boss may claim the body to finish it (BossService), and a claimed body is not
	-- down for good yet.
	task.defer(checkWiped)
end)

CharacterService.OnUnclaimed:Connect(checkWiped)

-- The soft waves' blows, on whoever is in one of their first runs, whoever else is in it.
CharacterService.AddGuard(function(_, player: Player, amount: number): number
	return if newcomers.Is(player) then amount * NewcomerCore.BlowShare(RoundService.Round) else amount
end)

EnemiesService.OnEnemyKilled:Connect(function(killerPlayer: Player?, count: number)
	local score = if killerPlayer then scores[killerPlayer] else nil
	if score then
		score.Kills += count
	end
	if killerPlayer and not unsavedRun.IsOn then LeaderboardService.AddKills(killerPlayer, count) end
end)

-- A boss put down counts for everybody in the run, the downed too: the map after this one opens on these (MapsCore).
EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy)
	if not enemyData.IsBoss or MatchService.State ~= EMatchState.Running or unsavedRun.IsOn then return end
	local mapName = MatchService.MapName
	for player in runs do
		DatabaseService.Update(player, function(profile)
			local kills = profile.BossKills or {}
			kills[mapName] = (kills[mapName] or 0) + 1
			profile.BossKills = kills
			return true
		end)
	end
end)

-- A boss gone is its wave's end, and the wave's end stands everybody down back up for free, as a wave's kills do
-- (OnRoundKilled, which a boss is not one of). Deferred: the boss lets go of a body it was finishing as it goes
-- (BossService), and a body still claimed would take the revive as its escape.
EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: any)
	if not EnemyWorld:has(enemyEntity, Tags.Boss) or EnemyWorld:has(enemyEntity, Tags.Ambush) then return end
	task.defer(function()
		if MatchService.State ~= EMatchState.Running then return end
		-- All of them down (they fell with it): no wipe while their bodies come.
		for _, player in Players:GetPlayers() do
			if CharacterService.CanRevive(player) then awaitBody(player) end
		end
		CharacterService.ReviveDead()
	end)
end)

-- Everybody in the run as its mission is done, the downed too, has its prize coming, and has done its goal for good
-- whatever comes of the run after: with its boss killed (RoundService's DifficultyBest), in this run or another, it is
-- what the next mission of the story asks for (MissionsCore.LeftOf).
MissionsService.OnMissionDone:Connect(function(missionId: number)
	table.clear(missionBy)
	table.clear(missionPaid)
	local mission = MissionsCore.Of(missionId)
	for player in runs do
		missionBy[player.UserId] = true
		local profile = DatabaseService.Get(player)
		if not mission or not profile or unsavedRun.IsOn then continue end
		local isFirst = not MissionsCore.Has(profile, mission.Name, "IsDone")
		if isFirst then
			DatabaseService.Update(player, function(draft)
				MissionsCore.Mark(draft, mission.Name, "IsDone")
				return true
			end, MissionsCore.MARKS_ROOTS)
		end
		AnalyticsEventsService.LogMissionGoal(player, mission.Name, isFirst)
	end
end)

-- The pods lift off with `players` after the rest: the run pays each of them its extraction bonus now, on top of
-- the Gems their play earned, and the prize of the mission they did (its roll for a piece of armor too), so the scene's
-- EXTRACTED card shows it. A squad that falls never gets here: both are lost with it. The prize is paid once a run to
-- each player who was in it as the mission was done: somebody invited back in after it, or come in for the last rest,
-- has none.
RestService.OnExtract:Connect(function(players: { Player }, bossesBeaten: number)
	if MatchService.State ~= EMatchState.Running then return end
	local share = RestCore.ExtractBonus(bossesBeaten)
	local missionGems, missionXp = MissionsService.Prize()
	local missionName = MissionsService.DoneName()
	for _, player in players do
		if CharacterService.IsGone(player) then continue end
		FeatsService.Count(player, EFeats.Extractions, 1)
		local runGems = EconomyService.GetRunGems(player)
		local bonus = RestCore.BonusGems(runGems, bossesBeaten)
		local paid = 0
		if bonus > 0 then
			local isPaid = DatabaseService.Update(player, function(profile)
				profile.Gems += bonus
				AnalyticsEventsService.SetSource(profile, EEconomySources.Extract)
				return true
			end)
			if isPaid then
				paid = bonus
				bonusGems[player] = (bonusGems[player] or 0) + bonus
			end
		end
		local prize = 0
		local pieceId = 0
		local snacks = 0
		local userId = player.UserId
		local isOwed = missionBy[userId] and not missionPaid[userId]
		if isOwed and (missionGems > 0 or missionXp > 0) then
			missionPaid[userId] = true
			pieceId = EquipmentDropsService.RollMission(player)
			-- The passes sell every Gem and XP a run pays, and the mission is the run's (DOUBLE GEMS, DOUBLE XP, VIP).
			local paidGems, paidXp = missionGems, missionXp
			local isPaid = DatabaseService.Update(player, function(profile)
				paidGems = math.floor(missionGems * ShopCore.RunGemsScale(profile) + 1e-6)
				paidXp = missionXp * ShopCore.RunXpScale(profile)
				profile.Gems += paidGems
				prizes.AddXp(profile, paidXp)
				-- Once a mission, and only while there is a box to feed.
				if missionName and BoxesCore.HasOut() and not MissionsCore.Has(profile, missionName, "HasSnack") then
					MissionsCore.Mark(profile, missionName, "HasSnack")
					local given = prizes.Grant(profile, { PrizesCore.Snacks(MissionsCore.FIRST_SNACKS) })
					snacks = PrizesCore.AmountOf(given.Prizes, "Snacks")
				end
				AnalyticsEventsService.SetSource(profile, EEconomySources.RunMission)
				return true
			end)
			if isPaid then
				prize = paidGems
				bonusGems[player] = (bonusGems[player] or 0) + paidGems
				local run = runs[player]
				if run then
					run.XpWaves += paidXp
				end
			end
		end
		Network.Server.Cutscenes.Extracted.Fire(player, runGems, paid, share, prize, pieceId, snacks)
	end
end)

-- The tutorial's story is over (its escape played): its run ends, and the squad goes to the lobby, which shows it to them
-- (Studio: an ordinary run starts over).
TutorialService.OnFinished:Connect(function()
	if MatchService.State ~= EMatchState.Running then return end
	-- Before the run is cleared.
	for _, player in Players:GetPlayers() do
		saveTutorial(player)
	end
	MatchService.State = EMatchState.Returning
	resetRun()
	returnToLobby()
end)

-- The pods have taken `players` home: their run is saved as it stands, and they wait under their EXTRACTED panel to play
-- again or go back to the lobby. All of the squad: the run is over. Some: the run goes on without them, their bodies
-- gone from it at once. Studio cannot teleport: PLAY AGAIN or the countdown starts the run over, and somebody leaving
-- alone stays.
PodService.OnExtractionDone:Connect(function(players: { Player })
	if MatchService.State ~= EMatchState.Running or #players == 0 then return end
	local wave = getWaveReached()
	local seconds = math.floor(TimeCore.GameClock)
	for _, player in players do
		saveRun(player, wave, seconds)
		RunAnalyticsService.End(player, "Extracted", wave, seconds)
		AnalyticsEventsService.LogOnboarding(player, "FirstRunOver")
	end

	local isEveryone = true
	for _, player in Players:GetPlayers() do
		if not table.find(players, player) then
			isEveryone = false
			break
		end
	end

	-- The whole squad: the run is over and held under the panel's PLAY AGAIN and LOBBY, as under the results.
	if isEveryone then
		MatchService.State = EMatchState.Ended
		isHomeward = true
		TimeService.SetTimeScale(0)
		returnLeft = PodCore.EXTRACTED_SECONDS
		holdLeft = 0
		wasHeld = false
		table.clear(playAgainVotes)
		sendReturnTimer()
		checkPlayAgain()
		return
	end

	if RunService:IsStudio() or EPlaceIds.Lobby == 0 then return end
	for _, player in players do
		leaving[player] = true
		CharacterService.SetGone(player)
		-- Saved above, as they left it: what the run does from here is not theirs.
		runs[player] = nil
		local character = player.Character
		if character then character:Destroy() end
	end

	local lot: THomeward = { Players = table.clone(players), Votes = {}, Left = PodCore.EXTRACTED_SECONDS }
	table.insert(homewardLots, lot)
	checkHomeward(lot)
end)

-- After a clear, every player here has earned its Xp (RoundService pays all of them), a boss wave's as BOSSES on the
-- lobby's record.
RoundService.OnRoundCleared:Connect(function(round: number)
	local _, _, xpPercent = RoundCore.GetClearRewards(round)
	local isBoss = RoundService.IsBossRound(round)
	for _, player in Players:GetPlayers() do
		local run = runs[player]
		local profile = DatabaseService.Get(player)
		local paidXp = if profile then xpPercent * ShopCore.RunXpScale(profile) else xpPercent
		if run and isBoss then
			run.XpBosses += paidXp
		elseif run then
			run.XpWaves += paidXp
		end
	end
end)

-- The wave's kills done: everybody down stands back up for free, as the upgrade hands are dealt (UpgradesService deals
-- a revived player's once their body is built).
RoundService.OnRoundKilled:Connect(function()
	if MatchService.State ~= EMatchState.Running then return end
	CharacterService.ReviveDead()
end)

-- The results' revive, once the whole squad is down: charged only there, where it picks the held run back up, and only
-- as the one the run is at (each dearer than the last: a cheaper one asked for again, or a squadmate's that lost the race,
-- is paid in the lobby as Gems). Both revives wait for the purchase dialog's OK, so the player sees the body built
-- instead of the dialog over it.
local function registerRevive(productId: number)
	PurchasesService.RegisterForRun(productId, function(player: Player)
		if MatchService.State ~= EMatchState.Ended then return false, nil end
		if CharacterService.IsAlive(player) then return false, nil end
		if productId ~= RunProductsCore.ReviveOf(revivesBought) then return false, nil end
		return true,
			function()
				revivesBought += 1
				AnalyticsEventsService.LogOffer(player, "Revive", "Bought")
				MatchService.ReviveSquad(player)
			end
	end, true)
end

for _, productId in RunProductsCore.REVIVES do
	registerRevive(productId)
end

-- The buyer's own revive during the run: charged only while they are still down in a running match (a free revive at the
-- wave's end, or a squadmate's HEAL ALL, may have beaten the receipt).
PurchasesService.RegisterForRun(EProducts.QuickRevive, function(player: Player)
	if MatchService.State ~= EMatchState.Running or not CharacterService.CanRevive(player) then return false, nil end
	return true,
		function()
			AnalyticsEventsService.LogOffer(player, "QuickRevive", "Bought")
			CharacterService.Revive(player)
		end
end, function(player: Player)
	-- A boss is finishing them: the escape has to be settled before the scene's trigger, so that revive does not wait
	-- for the dialog's OK.
	return not CharacterService.IsClaimed(player)
end)

-- DOUBLE YOUR GEMS: as many Gems again as the buyer's play has earned this run and not doubled yet. Charged only
-- under the results, and only for the product that amount is priced at. Never made to wait for the dialog: the run may
-- be gone by its OK, and WATCH AD's receipt has none (the buyer's client holds the show instead, MatchController).
local function registerDoubleGems(productId: number)
	PurchasesService.RegisterForRun(productId, function(player: Player, profile)
		local state = MatchService.State
		if state ~= EMatchState.Ended and state ~= EMatchState.Returning then return false, nil end
		local bonus = bonusGems[player] or 0
		local gems = EconomyService.GetRunGems(player) - bonus
		local tier = doubleGems.GetTier(gems)
		if not tier or tier.ProductId ~= productId then return false, nil end
		profile.Gems += gems
		AnalyticsEventsService.SetSource(profile, EEconomySources.DoubleGems)
		-- The run's record was written as it ended, before this doubling.
		local lastMatch = profile.LastMatch
		if lastMatch then
			lastMatch.Gems += gems
			lastMatch.IsDoubled = true
			local run = runs[player]
			local record = profile.Records[RoundService.RecordKey]
			if record and run and not run.IsLate and not runCheats.IsMarked(player) then
				record.BestGems = math.max(record.BestGems or 0, lastMatch.Gems)
			end
		end
		bonusGems[player] = bonus + gems
		return true,
			function()
				AnalyticsEventsService.LogOffer(player, "DoubleGems", "Bought")
				ServerNetworkGame.GemsDoubled.Fire(player, gems)
			end
	end)
end

for _, productId in doubleGems.ProductIds() do
	registerDoubleGems(productId)
end

-- The HUD's items and Gold packs wait for the purchase dialog's OK, as the revives do, so what they do plays in front of
-- the buyer instead of under the dialog.
--
-- Charged only with something to kill.
PurchasesService.RegisterForRun(EProducts.NukeAll, function(player: Player)
	if MatchService.State ~= EMatchState.Running or EnemiesService.GetCount() == 0 then return false, nil end
	return true, function()
		MatchService.Nuke(player)
	end
end, true)

PurchasesService.RegisterForRun(EProducts.HealAll, function(player: Player)
	if MatchService.State ~= EMatchState.Running then return false, nil end
	return true, function()
		ServerNetworkGame.HealedAll.FireAll(player)
		CharacterService.HealAll()
	end
end, true)

-- CHARGE NOW: charged only while the buyer's meter has room and no beam is out, in a running match (ResetRun empties it).
PurchasesService.RegisterForRun(EProducts.ChargeUltimate, function(player: Player)
	if MatchService.State ~= EMatchState.Running or not AbilityService.CanFillUltimate(player) then
		return false, nil
	end
	return true, function()
		AbilityService.FillUltimate(player, true)
	end
end, true)

-- Run Gold, so only during a run: before it starts, ResetRun would wipe it.
local function registerGoldPack(productId: number, amount: number)
	PurchasesService.RegisterForRun(productId, function(player: Player)
		if MatchService.State ~= EMatchState.Running then return false, nil end
		return true,
			function()
				MatchService.GrantGold(player, amount)
				-- Gold bought with Robux makes the stall's dice a paid random item for them.
				StallService.GoldBought(player)
			end
	end, true)
end

-- A weapon for this run alone (the weapon pads): the one the pad showed as its purchase was opened. Not charged with
-- nothing better left to give.
PurchasesService.RegisterForRun(WeaponPadCore.PRODUCT, function(player: Player)
	local gun = WeaponPadService.PickOf(player)
	if MatchService.State ~= EMatchState.Running or not gun then return false, nil end
	return true,
		function()
			AnalyticsEventsService.LogOffer(player, "RunWeapon", "Bought")
			WeaponPadService.Give(player, gun)
		end
end, true)

-- The trader robot's Mythic Chest: three goods for this run, flying to the buyer and opening (StallService), and its
-- Gems, kept with the receipt (its Gold is the run's, poured as it pops). Charged in a running match, the rest over
-- meanwhile or not: its goods are the run's.
PurchasesService.RegisterForRun(EProducts.MythicChest, function(player: Player, profile)
	if MatchService.State ~= EMatchState.Running then return false, nil end
	-- A paid random item, never offered where those are restricted: bought all the same, it is paid as Gems.
	if ShopService.IsRandomRestricted(player) then
		profile.Gems += math.max(ShopCore.RobuxToGems(RunProductsCore.ROBUX.MythicChest), StallCore.Chest.GEMS)
		AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "MythicChest")
		return true, nil
	end
	profile.Gems += StallCore.Chest.GEMS
	AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "MythicChest")
	return true,
		function()
			AnalyticsEventsService.LogOffer(player, "MythicChest", "Bought")
			StallService.GiveChest(player)
		end
end, true)

registerGoldPack(EProducts.GoldPackSmall, 1000)
registerGoldPack(EProducts.GoldPackLarge, 99999)

-- The HUD is about to open Roblox's dialog for one of the run's products. Nothing to validate: it grants nothing, it only
-- lets a receipt of theirs for it be given in this run.
NetworkMeta.Client.Shop.Asked.On(PurchasesService.Ask)

-- A downed player asking to buy their own revive, in a running match.
Network.Client.Characters.Revive.On(function(player: Player)
	if EProducts.QuickRevive == 0 or not SwitchesCore.IsProductOn(EProducts.QuickRevive) then return end
	if MatchService.State ~= EMatchState.Running or not CharacterService.CanRevive(player) then return end
	AnalyticsEventsService.LogOffer(player, "QuickRevive", "Asked")
	PurchasesService.Prompt(player, EProducts.QuickRevive)
end)

-- The client's loading screen has its assets in and its listeners are up. Nothing to validate: it only gates the
-- start for this player.
ClientNetworkGame.GameLoaded.On(function(player: Player)
	loadedPlayers[player] = true
	if not behind[player] then watching.Set(player, true) end
	arrivalTimes.Mark(`{player.Name} loaded`)
	logArrival(player)
	resendScores()
	CharacterService.SendAll(player)
	tryStart()
end)

-- Nothing to validate either: it only lets the arrival play.
ClientNetworkGame.ScreenLifted.On(function(player: Player)
	liftedPlayers[player] = true
	arrivalTimes.Mark(`{player.Name} lifted`)
	logArrival(player)
	tryArrive()
end)

-- While the first wave waits for the squad: those behind come in, past whatever scene is on, which nobody can come into the
-- middle of. One who connected after the squad was down is stood beside it.
local function stepBehind()
	if isArrivalOwed or CutsceneService.IsPlaying() then return end
	for player in behind do
		if readyPlayers[player] and not PodService.ExitOf(player) then PodService.StandBeside(player) end
		if isReady(player) then settle(player) end
	end
	tryBegin()
end

RunService.Heartbeat:Connect(function()
	if MatchService.State ~= EMatchState.Running then return end
	if isBeginOwed then stepBehind() end
	if TimeCore.GameClock < nextScoresAt then return end
	nextScoresAt = TimeCore.GameClock + Tune.SCORE_INTERVAL
	sendScores()
end)

-- WATCH AD: a rewarded video whose reward is the doubling the buyer's Gems are priced at. The ad pays through the
-- same receipt a purchase does (registerDoubleGems), so nothing is granted here. The countdown waits for the ad as
-- it does for a prompt. Only under the results, with Gems to double, and one ad at a time.
ClientNetworkGame.WatchAd.On(function(player: Player)
	if MatchService.State ~= EMatchState.Ended or isHomeward or buying[player] then return end
	local tier = doubleGems.GetTier(EconomyService.GetRunGems(player) - (bonusGems[player] or 0))
	if not tier or not SwitchesCore.IsProductOn(tier.ProductId) then return end

	buying[player] = true
	PurchasesService.Ask(player, tier.ProductId)
	local ok, result = pcall(function()
		return AdService:ShowRewardedVideoAdAsync(player, AdService:CreateAdRewardFromDevProductId(tier.ProductId))
	end)
	if not ok then warn(`[MatchService] the ad for {player.Name} failed: {result}`) end
	-- The results may have gone while it played (a revive, the run started over).
	if MatchService.State ~= EMatchState.Ended or not buying[player] then return end
	buying[player] = nil
	leaveTimeForReceipt()
	checkPlayAgain()
end)

-- Needs no character: everybody is down. Counted once, and only under the results.
ClientNetworkGame.VotePlayAgain.On(function(player: Player)
	local lot = homewardOf(player)
	if lot then
		if lot.Votes[player] then return end
		lot.Votes[player] = true
		checkHomeward(lot)
		return
	end
	if MatchService.State ~= EMatchState.Ended or playAgainVotes[player] then return end
	playAgainVotes[player] = true
	checkPlayAgain()
end)

-- Only under the results, where there is no run left to walk out of. Studio cannot teleport, and a place with no
-- lobby yet has nowhere to go.
-- LOBBY on the results, or RETURN TO LOBBY on the squad screen while the run goes on: this player leaves now. Their
-- run is saved as it stood when they go (OnPlayerDisconnected).
ClientNetworkGame.LeaveToLobby.On(function(player: Player)
	if MatchService.State == EMatchState.Returning then return end
	if RunService:IsStudio() or EPlaceIds.Lobby == 0 then return end
	if not isRunOver() then
		leaving[player] = true
		-- Out of the tutorial by choice: never sent back into it.
		if TutorialService.IsOn then
			TutorialService.Decline(player)
		else
			AnalyticsEventsService.LogOnboarding(player, "FirstRunOver")
		end
	end
	leaveHomeward(player)
	task.spawn(teleportToLobby, player)
end)

-- A claim nothing can check, so it buys only a wait: the countdown holds for at most BUYING_HOLD_SECONDS in all.
ClientNetworkGame.SetBuying.On(function(player: Player, isBuying: boolean)
	if MatchService.State ~= EMatchState.Ended then return end
	if (buying[player] == true) == isBuying then return end
	buying[player] = if isBuying then true else nil
	if isBuying then return end
	leaveTimeForReceipt()
	checkPlayAgain()
end)

-- A revived squad's blasts, in real seconds: the match's clock is held until the first goes off.
RunService.Heartbeat:Connect(function(dt: number)
	if releaseLeft > 0 then
		releaseLeft -= dt
		if releaseLeft <= 0 and MatchService.State == EMatchState.Running then releaseRevive() end
	end
	if next(blastsDue) == nil then return end
	for player, due in blastsDue do
		due.Left -= dt
		if due.Left > 0 then continue end
		blastsDue[player] = nil
		setOffBlast(player, due.At)
	end
end)

-- The results' countdown, in real seconds: the match's own clock is stopped under them.
RunService.Heartbeat:Connect(function(dt: number)
	if MatchService.State ~= EMatchState.Ended then return end
	local isHeld = holdLeft > 0 and next(buying) ~= nil
	if isHeld then
		holdLeft -= dt
	else
		returnLeft -= dt
	end

	if isHeld ~= wasHeld then
		wasHeld = isHeld
		sendReturnTimer()
	end

	if returnLeft <= 0 then leaveResults() end
end)

-- Each lot gone home's countdown, in real seconds: run out, who voted goes on to a fresh run, the rest to the lobby.
RunService.Heartbeat:Connect(function(dt: number)
	for index = #homewardLots, 1, -1 do
		local lot = homewardLots[index]
		lot.Left -= dt
		if lot.Left > 0 then continue end
		table.remove(homewardLots, index)
		sendOn(votersOf(lot), lot.Players)
	end
end)

-- A teleport can fail after the call returns (the lobby busy, a flaky hop). A run that is over has nothing to keep
-- the player for, so it tries again, a few times, a moment later.
TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
	warn(`[MatchService] teleport of {player.Name} failed: {result.Name} {message}`)
	if not returning[player] then return end
	-- A revive picked the run back up meanwhile: they stay, and may leave again from the next results.
	if not isRunOver() and not leaving[player] then
		returning[player] = nil
		return
	end

	if countFailedReturn(player) then task.delay(Tune.RETURN_RETRY_SECONDS, teleportToLobby, player) end
end)

return Ignis.Register(MatchService)
