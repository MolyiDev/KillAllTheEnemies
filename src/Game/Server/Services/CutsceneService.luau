-- A scene that holds the match: a boss's intro, the drop pods bringing the squad down or taking whoever extracts home. The
-- whole match is stopped at once while it plays (TimeService.SetCutscene: nobody can be hurt), for the real seconds
-- the client's scene runs, and everybody watching can hold to skip it: once every player here has, it ends at once.
-- One plays at a time; a new one ends the one before.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local TimeService = require(script.Parent.TimeService)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes

local CutsceneService = {}

-- (wasSkipped), as a scene lets the match go: its own end or the skip.
CutsceneService.OnEnded = Signal.new()
-- Whether a hold skips the scenes (TutorialService writes it: of the tutorial's only the escape is, its client draws no
-- plate over the others either).
CutsceneService.IsSkippable = true

-- Real seconds the scene playing has left; 0 for none.
local holdLeft = 0
-- Real seconds the scene playing still runs on clients once skipped (0: it ends at the skip), and whether it was.
local afterSkipSeconds = 0
local isSkipped = false
-- Whether the scene playing leaves the match running under it (Play's `isLive`).
local isLive = false
local skipVotes: { [Player]: boolean } = {}

function CutsceneService.IsPlaying(): boolean
	return holdLeft > 0
end

-- The scene playing lets the match go.
local function finish(wasSkipped: boolean)
	holdLeft = 0
	isSkipped = false
	isLive = false
	table.clear(skipVotes)
	TimeService.SetCutscene(false)
	CutsceneService.OnEnded:Fire(wasSkipped)
end

local function sendVotes()
	local count = 0
	for player in skipVotes do
		if player.Parent then
			count += 1
		end
	end

	ServerNetworkCutscenes.SkipVotes.FireAll(count, #Players:GetPlayers())
end

-- The scene playing runs `seconds` more from now: one that waited for the clients to have it starts here. False when it
-- is over, or skipped meanwhile.
function CutsceneService.SetLeft(seconds: number): boolean
	if holdLeft <= 0 or isSkipped then return false end
	holdLeft = math.max(seconds, 0.01)
	return true
end

-- Skips the scene playing now, as if everybody had held (an arrival after a mission's opening plays its last beat alone).
function CutsceneService.Skip()
	if holdLeft <= 0 or isSkipped then return end
	ServerNetworkCutscenes.Skipped.FireAll()
	if afterSkipSeconds <= 0 then
		finish(true)
		return
	end
	isSkipped = true
	holdLeft = math.min(holdLeft, afterSkipSeconds)
end

-- Lets the match go with nothing settled: the run the scene was for is gone (a restart).
function CutsceneService.Drop()
	if holdLeft <= 0 then return end
	holdLeft = 0
	isSkipped = false
	isLive = false
	table.clear(skipVotes)
	TimeService.SetCutscene(false)
end

-- Ends the scene once everybody here has held to skip it, or (one that plays on after a skip) holds the match only as
-- long as it still runs.
local function checkSkip()
	if holdLeft <= 0 or isSkipped or not CutsceneService.IsSkippable then return end
	sendVotes()
	for _, player in Players:GetPlayers() do
		if not skipVotes[player] then return end
	end

	CutsceneService.Skip()
end

-- Holds the match for a scene `seconds` of real time long. The caller has told the clients what to play.
-- `secondsAfterSkip`: how long it still plays once everybody has skipped it (the arrival cuts to its last beat), held
-- as well; by default a skip ends it at once. With `isLiveScene` the match is not stopped under it (the tutorial's
-- escape: its crowd claws at the pod and its fire burns), and only the skip and the end are this service's.
function CutsceneService.Play(seconds: number, secondsAfterSkip: number?, isLiveScene: boolean?)
	-- The one before ends as if it ran out: its listeners settle what it was for.
	if holdLeft > 0 then finish(false) end
	holdLeft = math.max(seconds, 0.01)
	afterSkipSeconds = secondsAfterSkip or 0
	isLive = isLiveScene == true
	table.clear(skipVotes)
	TimeService.SetCutscene(not isLive)
	sendVotes()
end

CutsceneService.OnPlayerDisconnected = function(player: Player)
	skipVotes[player] = nil
	-- Leaving can be what makes the rest of them "everybody".
	task.defer(checkSkip)
end :: TPlayerEvents.OnPlayerDisconnected

-- Needs no character: a downed player watches too.
ClientNetworkCutscenes.VoteSkip.On(function(player: Player)
	if holdLeft <= 0 or isSkipped or skipVotes[player] or not CutsceneService.IsSkippable then return end
	skipVotes[player] = true
	checkSkip()
end)

-- Real time, since the match's clocks are what it holds.
RunService.Heartbeat:Connect(function(dt: number)
	if holdLeft <= 0 then return end
	-- A run reset let go of the hold already (TimeCore.Reset).
	if not TimeCore.IsCutscene and not isLive then
		holdLeft = 0
		table.clear(skipVotes)
		return
	end

	holdLeft -= dt
	if holdLeft <= 0 then finish(isSkipped) end
end)

return Ignis.Register(CutsceneService)
