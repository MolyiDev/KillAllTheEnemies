-- The rest after each boss (RestCore): a breather before the next countdown, with a timer any player can pause, in which
-- each player picks what they do next. KEEP GOING is the run going on; the rest's other options take the player out of
-- it (today only EXTRACT: the aircraft lands and takes them home with a bonus on the run's Gems). It ends when its timer
-- runs out (whoever has not picked keeps going) or as soon as everybody has picked. A player can extract alone: the
-- aircraft takes whoever picked it, and the run goes on for the rest. Only the host pauses it: the party's host from the
-- lobby's pad, or with them gone (or no pad, Studio), whoever has been in the match longest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local HeliService = require(script.Parent.HeliService)
local RoundService = require(script.Parent.RoundService)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkRest = Network.Server.Rest
local ClientNetworkRest = Network.Client.Rest

local EChoices = RestCore.EChoices

local RestService = {}

-- (players, bossesBeaten), as the aircraft comes for the players extracting: the run pays them now, so the scene can
-- show it.
RestService.OnExtract = Signal.new()

local isResting = false
-- Game seconds left and whether it is paused.
local secondsLeft = 0
local isPaused = false
-- The pad's host, and everybody here oldest first (who hosts in their stead).
local hostUserId = 0
local arrivals: { Player } = {}
local bossesBeaten = 0
local choices: { [Player]: number } = {}
-- The players the aircraft is taking out; nil with no extraction on.
local extracting: { Player }? = nil

function RestService.IsResting(): boolean
	return isResting or extracting ~= nil
end

-- Who may pause: the pad's host while here, else whoever has been here longest.
local function getHost(): Player?
	for _, player in arrivals do
		if player.UserId == hostUserId then return player end
	end
	return arrivals[1]
end

local function sendTimer(player: Player?)
	local left = math.max(secondsLeft, 0)
	local host = getHost()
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

-- The run goes on for everybody here who is not leaving with the aircraft.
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

	local leaving: { Player } = {}
	for _, player in Players:GetPlayers() do
		if choices[player] == EChoices.Extract then leaving[#leaving + 1] = player end
	end
	table.clear(choices)
	if #leaving == 0 then
		RoundService.EndRest()
		return
	end

	extracting = leaving
	RestService.OnExtract:Fire(leaving, bossesBeaten)
	HeliService.Extract(leaving)
end

-- The console's `win`: everybody here is taken out now, as if all had picked EXTRACT, paid for the bosses beaten so
-- far. False with nobody here or an extraction already on.
function RestService.ExtractAll(): boolean
	local players = Players:GetPlayers()
	if #players == 0 or extracting then return false end
	if isResting then ServerNetworkRest.Ended.FireAll() end
	isResting = false
	isPaused = false
	table.clear(choices)

	bossesBeaten = RestCore.BossesBeaten(RoundService.LastCleared, RoundCore.BOSS_EVERY)
	extracting = players
	RestService.OnExtract:Fire(players, bossesBeaten)
	HeliService.Extract(players)
	return true
end

-- Ends the rest once everybody here has picked.
local function checkChoices()
	if not isResting then return end
	local players = Players:GetPlayers()
	if #players == 0 then return end
	for _, player in players do
		if (choices[player] or EChoices.None) == EChoices.None then return end
	end

	finish()
end

local function start()
	isResting = true
	secondsLeft = RestCore.SECONDS
	isPaused = false
	table.clear(choices)
	bossesBeaten = RestCore.BossesBeaten(RoundService.LastCleared, RoundCore.BOSS_EVERY)
	ServerNetworkRest.Started.FireAll(secondsLeft, bossesBeaten)
	sendTimer()
end

-- A run reset mid-rest (PLAY AGAIN, Studio's loop) starts with none.
function RestService.Reset()
	isResting = false
	extracting = nil
	table.clear(choices)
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
	local wasHost = getHost() == player
	local index = table.find(arrivals, player)
	if index then table.remove(arrivals, index) end
	-- The next host may pause or let go.
	if wasHost and isResting then sendTimer() end
	-- Leaving can be what makes the rest of them "everybody".
	task.defer(checkChoices)
end :: TPlayerEvents.OnPlayerDisconnected

RoundService.OnRestStarted:Connect(start)

HeliService.OnExtractionDone:Connect(function(gone: { Player })
	extracting = nil
	resume(gone)
end)

-- Needs no character: a downed player picks too. Every pick can change until the rest ends.
ClientNetworkRest.Choose.On(function(player: Player, choice: number)
	if not isResting then return end
	if choice ~= EChoices.None and choice ~= EChoices.Continue and choice ~= EChoices.Extract then return end
	if (choices[player] or EChoices.None) == choice then return end
	choices[player] = choice
	ServerNetworkRest.Choice.FireAll(player, choice)
	checkChoices()
end)

-- Only the host pauses it and lets it go.
ClientNetworkRest.Pause.On(function(player: Player, shouldPause: boolean)
	if not isResting or isPaused == shouldPause then return end
	if getHost() ~= player then return end
	isPaused = shouldPause
	sendTimer()
end)

-- On the game clock: an upgrade hand being picked holds it with the rest of the match.
RunService.Heartbeat:Connect(function(dt: number)
	if not isResting or isPaused then return end
	secondsLeft -= TimeCore.GetDeltaTime(dt)
	if secondsLeft <= 0 then finish() end
end)

return Ignis.Register(RestService)
