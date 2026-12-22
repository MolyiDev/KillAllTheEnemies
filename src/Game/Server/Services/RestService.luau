-- The rest after each boss (RestCore): a breather before the next countdown, with a timer the host can pause, in which
-- a drop pod falls by each player (PodService). Sitting in it is extracting (home with a bonus on the run's Gems);
-- leaving it alone is the run going on, and so is sending it back, which only says so sooner. It ends when its timer
-- runs out or as soon as everybody has chosen (sat in a pod, or sent theirs back): the full pods lift off, the run goes
-- on for the rest. A player can extract alone. Only the host pauses it: the party's host from the lobby's pad, or with
-- them gone (or no pad, Studio), whoever has been in the match longest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local MissionsService = require(script.Parent.MissionsService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local StallService = require(script.Parent.StallService)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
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
-- Game seconds left and whether it is paused.
local secondsLeft = 0
local isPaused = false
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

function RestService.IsResting(): boolean
	return isResting or extracting ~= nil
end

-- Who may pause, the rest's timer and the whole match from Roblox's menu (PauseService): the pad's host while here,
-- else whoever has been here longest.
function RestService.GetHost(): Player?
	for _, player in arrivals do
		if player.UserId == hostUserId then return player end
	end
	return arrivals[1]
end

local function sendTimer(player: Player?)
	local left = math.max(secondsLeft, 0)
	local host = RestService.GetHost()
	local hostId = if host then host.UserId else 0
	if player then
		ServerNetworkRest.Timer.Fire(player, left, isPaused, hostId)
	else
		ServerNetworkRest.Timer.FireAll(left, isPaused, hostId)
	end
end

-- The party's host, from the pad's token (MatchService).
function RestService.SetHost(userId: number)
	hostUserId = userId
	if isResting then sendTimer() end
end

-- The run goes on for everybody here who is not leaving in a pod.
local function resume(gone: { Player })
	for _, player in Players:GetPlayers() do
		if not table.find(gone, player) then
			RoundService.EndRest()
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
		RoundService.EndRest()
		return
	end

	extracting = leaving
	RestService.OnExtract:Fire(leaving, bossesBeaten)
	PodService.Extract(leaving)
end

-- The console's `win`: everybody here is taken out now, as if all had picked EXTRACT, paid for the bosses beaten so
-- far. False with nobody here or an extraction already on.
function RestService.ExtractAll(): boolean
	local players = Players:GetPlayers()
	if #players == 0 or extracting then return false end
	if isResting then ServerNetworkRest.Ended.FireAll() end
	StallService.Close()
	isResting = false
	isPaused = false
	table.clear(choices)

	bossesBeaten = RoundService.BossesBeaten()
	extracting = players
	RestService.OnExtract:Fire(players, bossesBeaten)
	PodService.Extract(players)
	return true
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
local function start()
	isResting = true
	cutFrom = nil
	isPaused = false
	pausedFor = 0
	table.clear(choices)
	bossesBeaten = RoundService.BossesBeaten()
	local hasStall = StallService.Open(false)
	PodService.OpenRest()
	if not hasStall then hasStall = StallService.Open(true) end
	secondsLeft = if hasStall then StallCore.Tune.REST_SECONDS else RestCore.SECONDS
	ServerNetworkRest.Started.FireAll(secondsLeft, bossesBeaten)
	sendTimer()
end

-- A run reset mid-rest (PLAY AGAIN, Studio's loop) starts with none.
function RestService.Reset()
	isResting = false
	extracting = nil
	table.clear(choices)
	StallService.Close()
	PodService.CloseRest()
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
		if not PodService.IsSeated(player) then return end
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

-- Only the host pauses it and lets it go, PAUSE_MOST_SECONDS a rest while others wait.
ClientNetworkRest.Pause.On(function(player: Player, shouldPause: boolean)
	if not isResting or isPaused == shouldPause then return end
	if RestService.GetHost() ~= player then return end
	if shouldPause and isPauseSpent() then return end
	isPaused = shouldPause
	sendTimer()
end)

-- On the game clock: an upgrade hand being picked holds it with the rest of the match.
RunService.Heartbeat:Connect(function(dt: number)
	if not isResting then return end
	PodService.Step()
	if isPaused then
		if #Players:GetPlayers() > 1 then
			pausedFor += dt
		end
		if not isPauseSpent() then return end
		isPaused = false
		sendTimer()
	end
	secondsLeft -= TimeCore.GetDeltaTime(dt)
	if secondsLeft <= 0 then finish() end
end)

return Ignis.Register(RestService)
