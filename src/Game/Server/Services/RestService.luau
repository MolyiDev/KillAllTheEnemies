-- The rest after each boss (RestCore): a breather before the next countdown, with a timer the host can pause, in which
-- a drop pod falls by each player (PodService). Sitting in it is extracting (home with a bonus on the run's Gems);
-- leaving it alone is the run going on, and so is sending it back, which only says so sooner. It ends when its timer
-- runs out or as soon as everybody has chosen (sat in a pod, or sent theirs back): the full pods lift off, the run goes
-- on for the rest. A player can extract alone. Only the host pauses it: the party's host from the lobby's pad, or with
-- them gone (or no pad, Studio), whoever has been in the match longest.
--
-- The first rest with Rescue Bravo's four all out begins with their group hug (bravoHug, the clients' ReunionController):
-- the match is held for it, and the pods and the stall come once it lets go, run out or skipped. A boss's own ending is
-- long over by then: his rest is owed by his death, which waits for it (StoryScenesService).
--
-- After a giant (DeepCore) all of it waits until his death has been seen: his fall is the best of him, and the pods, the stall,
-- the chests and PAUSE lay over it. The rest keeps its whole length.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local ChestsService = require(script.Parent.ChestsService)
local CutsceneService = require(script.Parent.CutsceneService)
local DeepService = require(script.Parent.DeepService)
local EnemiesService = require(script.Parent.EnemiesService)
local MissionsService = require(script.Parent.MissionsService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local StallService = require(script.Parent.StallService)
local StoryScenesService = require(script.Parent.StoryScenesService)
local Troopers = require(script.Parent.MissionsService.Troopers)
local arenaMap = require(script.Parent.Parent.Utils.arenaMap)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local bravoHug = require(ReplicatedStorage.Shared.Utils.bravoHug)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkRest = Network.Server.Rest
local ClientNetworkRest = Network.Client.Rest

local EChoices = RestCore.EChoices
-- What each choice left standing as the rest ends is called in the analytics.
local CHOICE_NAMES = table.freeze({
	[EChoices.None] = "LeftEmpty",
	[EChoices.Continue] = "SentBack",
	[EChoices.Extract] = "Extracted",
})
-- Extracting with the run's mission still to do, its prize left behind.
local EARLY_NAME = "ExtractedEarly"

-- The most the host's pause holds a rest with anybody else in the run (real seconds, in all).
local PAUSE_MOST_SECONDS = 120

local RestService = {}

-- (players, bossesBeaten), as the pods lift off with the players extracting: the run pays them now, so the scene can
-- show it.
RestService.OnExtract = Signal.new()

local isResting = false
-- Game seconds left, whether the host has it paused, and whether the players were last told that it holds (isHeld).
local secondsLeft = 0
local isPaused = false
local isHeldSent = false
-- Real seconds this rest has been paused with somebody else waiting on it.
local pausedFor = 0
-- The seconds the rest had left when everybody having chosen cut it short; nil while it runs its own length.
local cutFrom: number? = nil
-- The pad's host, and everybody here oldest first (who hosts in their stead).
local hostUserId = 0
local arrivals: { Player } = {}
local bossesBeaten = 0
local choices: { [Player]: number } = {}
-- The players the pods are taking home; nil with no extraction on.
local extracting: { Player }? = nil
-- The hug before a rest: game seconds until it begins (nil: none owed), whether it holds the match now, the rest waiting on
-- it, and whether this run has had it.
local hugIn: number? = nil
local isHugging = false
local hasHugged = false
-- Game seconds a giant's death still takes, and whether a rest waits for it.
local fallLeft = 0
local isFallAwaited = false

function RestService.IsResting(): boolean
	return isResting or extracting ~= nil or hugIn ~= nil or isHugging or isFallAwaited
end

-- Who may pause, the rest's timer and the whole match from Roblox's menu (PauseService): the pad's host while here,
-- else whoever has been here longest.
function RestService.GetHost(): Player?
	for _, player in arrivals do
		if player.UserId == hostUserId then return player end
	end
	return arrivals[1]
end

-- Whether everybody a pod fell for has chosen. Never with no pod standing: the timer runs out then.
local function hasEverybodyChosen(): boolean
	local asked = 0
	for _, player in Players:GetPlayers() do
		if not PodService.HasPod(player) then continue end
		if (choices[player] or EChoices.None) == EChoices.None then return false end
		asked += 1
	end
	return asked > 0
end

-- Whether anybody sits in their pod, ready to go home.
local function isAnybodyIn(): boolean
	for _, choice in choices do
		if choice == EChoices.Extract then return true end
	end
	return false
end

-- Whether the host's pause holds the timer now: not while anybody sits in a pod, nor with nobody left to choose.
local function isHeld(): boolean
	return isPaused and not isAnybodyIn() and not hasEverybodyChosen()
end

local function sendTimer(player: Player?)
	local left = math.max(secondsLeft, 0)
	local isHolding = isHeld()
	local host = RestService.GetHost()
	local hostId = if host then host.UserId else 0
	if player then
		ServerNetworkRest.Timer.Fire(player, left, isHolding, hostId)
	else
		isHeldSent = isHolding
		ServerNetworkRest.Timer.FireAll(left, isHolding, hostId)
	end
end

-- The party's host, from the pad's token (MatchService).
function RestService.SetHost(userId: number)
	hostUserId = userId
	if isResting then sendTimer() end
end

-- The run goes on: at once, or past wave 20 once the ground has changed under whoever stays (DeepService).
local function goOn()
	if not DeepService.Stay(RoundService.EndRest) then RoundService.EndRest() end
end

-- The run goes on for everybody here who is not leaving in a pod.
local function resume(gone: { Player })
	for _, player in Players:GetPlayers() do
		if not table.find(gone, player) then
			goOn()
			return
		end
	end
end

-- The rest is over: whoever picked EXTRACT is taken out, and the run goes on for the others once they are.
local function finish()
	if not isResting then return end
	isResting = false
	isPaused = false
	ServerNetworkRest.Ended.FireAll()
	StallService.Close()
	ChestsService.PayOwed()

	local leaving: { Player } = {}
	local isEarly = MissionsService.IsUndone()
	for _, player in Players:GetPlayers() do
		local choice = choices[player]
		if choice == EChoices.Extract then leaving[#leaving + 1] = player end
		local name = if choice == EChoices.Extract and isEarly
			then EARLY_NAME
			else CHOICE_NAMES[choice or EChoices.None]
		AnalyticsEventsService.LogRestChoice(player, name, bossesBeaten)
	end
	table.clear(choices)
	if #leaving == 0 then
		PodService.CloseRest()
		goOn()
		return
	end

	extracting = leaving
	RestService.OnExtract:Fire(leaving, bossesBeaten)
	PodService.Extract(leaving, if Troopers.IsWhole() then Troopers else nil)
end

-- The console's `win`: everybody here is taken out now, as if all had picked EXTRACT, paid for the bosses beaten so
-- far. False with nobody here or an extraction already on.
function RestService.ExtractAll(): boolean
	local players = Players:GetPlayers()
	if #players == 0 or extracting then return false end
	if isResting then ServerNetworkRest.Ended.FireAll() end
	StallService.Close()
	ChestsService.PayOwed()
	isResting = false
	isPaused = false
	-- Before the scene that takes them out ends the hug's: no rest opens under it.
	hugIn, isHugging = nil, false
	fallLeft, isFallAwaited = 0, false
	table.clear(choices)

	bossesBeaten = RoundService.BossesBeaten()
	extracting = players
	RestService.OnExtract:Fire(players, bossesBeaten)
	PodService.Extract(players, if Troopers.IsWhole() then Troopers else nil)
	return true
end

-- Everybody has chosen: the rest runs down to its last RestCore.CHOSEN_SECONDS, and ends there if they still have.
local function checkChoices()
	if not isResting or not hasEverybodyChosen() then return end
	if secondsLeft <= RestCore.CHOSEN_SECONDS then return end
	cutFrom = secondsLeft
	secondsLeft = RestCore.CHOSEN_SECONDS
	sendTimer()
end

-- Somebody took their choice back in those last seconds: the rest runs on from where it was cut.
local function restoreTimer()
	local from = cutFrom
	if not from then return end
	cutFrom = nil
	secondsLeft = math.max(from - (RestCore.CHOSEN_SECONDS - secondsLeft), secondsLeft)
	sendTimer()
end

-- The trader robot's stall stands where the map places it, its floor held before the pods come down by the squad; on a
-- map that places none it finds open floor clear of them after. The rest is longer while it stands (StallCore), for
-- shopping.
local function open()
	isResting = true
	cutFrom = nil
	isPaused = false
	pausedFor = 0
	table.clear(choices)
	bossesBeaten = RoundService.BossesBeaten()
	local hasStall = StallService.Open(false)
	PodService.OpenRest()
	if not hasStall then hasStall = StallService.Open(true) end
	ChestsService.OpenRest(StallService.Front(), PodService.RestPods())
	-- With no boss left to come it is only the pods' quiet (DeepCore).
	local isQuiet = DeepCore.IsOn(RoundService.MapName) and RoundService.Round > DeepCore.BossWave(DeepCore.STAGES)
	secondsLeft = if hasStall and not isQuiet then StallCore.Tune.REST_SECONDS else RestCore.SECONDS
	ServerNetworkRest.Started.FireAll(secondsLeft, bossesBeaten)
	sendTimer()
end

-- Plays the hug for everybody now, the match held under it; false where it has no place or nobody has a body.
local function playHug(): boolean
	if not bravoHug.PLACES[arenaMap.Placed() or ""] then return false end
	local players: { Player } = {}
	for _, player in arrivals do
		if player.Character then table.insert(players, player) end
	end
	if #players == 0 then return false end
	NetworkMeta.Server.Missions.BravoHug.FireAll(players)
	CutsceneService.Play(bravoHug.SECONDS, PodCore.SKIP_FADE_SECONDS)
	return true
end

-- The console's `mission scene`: the hug by itself, whoever is out, the match going on as it was after it. Returns why not,
-- nil when it plays.
function RestService.ShowHug(): string?
	if RestService.IsResting() then return "Not during the rest." end
	if CutsceneService.IsPlaying() or TimeCore.IsPaused then return "The match is stopped: let it go first." end
	return if playHug() then nil else "It has no place on this map, or nobody has a body."
end

local function start()
	if fallLeft > 0 then
		isFallAwaited = true
		return
	end
	if Troopers.IsWhole() and not hasHugged and bravoHug.PLACES[arenaMap.Placed() or ""] then
		hasHugged = true
		hugIn = bravoHug.AFTER
		return
	end
	open()
end

-- A giant's death runs out, and the rest that waited for it opens.
local function stepFall(dt: number)
	if fallLeft <= 0 then return end
	fallLeft -= TimeCore.GetDeltaTime(dt)
	if fallLeft > 0 or not isFallAwaited then return end
	isFallAwaited = false
	start()
end

-- The hug's turn, and the rest's once it is over. Asked of the scene each frame, never hung on its end: a scene the clocks
-- let go of (TimeCore.Reset) ends with no word, and another taking its place holds the rest for that one too.
local function stepHug(dt: number)
	local left = hugIn
	if left then
		left -= TimeCore.GetDeltaTime(dt)
		hugIn = left
		if left > 0 or CutsceneService.IsPlaying() then return end
		hugIn = nil
		isHugging = playHug()
		if not isHugging then open() end
		return
	end
	if not isHugging or CutsceneService.IsPlaying() then return end
	isHugging = false
	open()
end

-- A run reset mid-rest (PLAY AGAIN, Studio's loop) starts with none.
function RestService.Reset()
	isResting = false
	if isHugging then CutsceneService.Drop() end
	hugIn, isHugging, hasHugged = nil, false, false
	fallLeft, isFallAwaited = 0, false
	extracting = nil
	table.clear(choices)
	StallService.Close()
	PodService.CloseRest()
	DeepService.Reset()
end

RestService.OnPlayerConnected = function(player: Player)
	table.insert(arrivals, player)
	if not isResting then return end
	ServerNetworkRest.Started.Fire(player, secondsLeft, bossesBeaten)
	sendTimer(player)
	for other, choice in choices do
		ServerNetworkRest.Choice.Fire(player, other, choice)
	end
end :: TPlayerEvents.OnPlayerConnected

RestService.OnPlayerDisconnected = function(player: Player)
	choices[player] = nil
	local wasHost = RestService.GetHost() == player
	local index = table.find(arrivals, player)
	if index then table.remove(arrivals, index) end
	-- The next host may pause or let go.
	if wasHost and isResting then sendTimer() end
	-- Leaving can be what makes the rest of them "everybody".
	task.defer(checkChoices)
end :: TPlayerEvents.OnPlayerDisconnected

-- Killed, never cleared away: only then is there a death to see.
EnemiesService.OnEnemyRemoving:Connect(function(entity: any, isKilled: boolean?)
	if not isKilled then return end
	local data = EnemyWorld:get(entity, Components.Data)
	if not data or not data.Boss or not DeepCore.IsGiant(data.Id) or not DeepCore.IsOn(RoundService.MapName) then
		return
	end
	-- One that fell in a scene has been seen to. And until the lava of his fight has run back: his pods would come down in it.
	local death = if StoryScenesService.HasPlayed(data.Id) then 0 else data.Boss.DeathLength
	fallLeft = math.max(death, DeepService.FallSeconds(data.Id))
end)

RoundService.OnRestStarted:Connect(start)

PodService.OnExtractionDone:Connect(function(gone: { Player })
	extracting = nil
	resume(gone)
end)

-- A choice is made at the player's own pod: Extract is sitting in it (they must stand at its door), None is getting
-- out again, Continue is sending it back empty, which cannot be taken back (the pod is gone).
ClientNetworkRest.Choose.On(function(player: Player, choice: number)
	if not isResting then return end
	local current = choices[player] or EChoices.None
	if current == choice or current == EChoices.Continue then return end
	if choice == EChoices.Extract then
		if not PodService.Board(player) then return end
	elseif choice == EChoices.None then
		-- Not once the time is up: the rest is only waiting for whoever was getting out before.
		if secondsLeft <= 0 or not PodService.IsSeated(player) then return end
		PodService.Unboard(player)
		restoreTimer()
	elseif choice == EChoices.Continue then
		if current ~= EChoices.None or not PodService.SendBack(player) then return end
	else
		return
	end
	choices[player] = choice
	ServerNetworkRest.Choice.FireAll(player, choice)
	checkChoices()
end)

-- Whether the host's pause has kept the others as long as it may. Alone in the run, it never has.
local function isPauseSpent(): boolean
	return pausedFor >= PAUSE_MOST_SECONDS and #Players:GetPlayers() > 1
end

-- Only the host pauses it and lets it go, PAUSE_MOST_SECONDS a rest while others wait; never with somebody in a pod.
ClientNetworkRest.Pause.On(function(player: Player, shouldPause: boolean)
	if not isResting or isPaused == shouldPause then return end
	if RestService.GetHost() ~= player then return end
	if shouldPause and (isPauseSpent() or isAnybodyIn()) then return end
	isPaused = shouldPause
	sendTimer()
end)

-- On the game clock: an upgrade hand being picked holds it with the rest of the match.
RunService.Heartbeat:Connect(function(dt: number)
	stepFall(dt)
	stepHug(dt)
	if not isResting then return end
	PodService.Step()
	-- Somebody sat down or the last of them climbed out (or left): the timer goes or holds again with it.
	if isHeld() ~= isHeldSent then sendTimer() end
	if isHeldSent then
		if #Players:GetPlayers() > 1 then
			pausedFor += dt
		end
		if not isPauseSpent() then return end
		isPaused = false
		sendTimer()
	end
	secondsLeft -= TimeCore.GetDeltaTime(dt)
	-- Never on a body still climbing out: its pod would leave with it inside.
	if secondsLeft <= 0 and not PodService.IsAnybodyGettingOut() then finish() end
end)

return Ignis.Register(RestService)
