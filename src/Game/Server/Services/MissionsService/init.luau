-- The run's mission (PlanMissions.md): what the run is for, done on the map in stages that each come on a later wave
-- while the waves go on as ever. A rest comes after every boss whether it is done or not (the user's, 2026-12-20): a pod
-- taken home before it is done leaves its prize behind (Prize). Its goal done brings no pods while its boss is still to
-- come (the user's, 2026-12-24): its story ends as he falls, and his rest takes them home. Done after him it opens a
-- rest of its own (RoundService.OweRest). From then on the run is survival. A run with no mission is survival from its first wave, as it always was.
--
-- A mission is never failed: a stage stands until it is done, or goes and comes back (TMissionKind.ComesBack). It is apart
-- from the run's events (the user, 2026-12-16): they, the upgrade pod and the bosses come on top of it as in any run, and
-- it takes nothing of theirs. Only its start waits for a boss to be gone, so it never falls in his entrance. The one
-- exception is the T-Rex's ambush, seconds long (Kinds/TRex).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local EventsService = require(script.Parent.EventsService)
local FeatsService = require(script.Parent.FeatsService)
local RoundService = require(script.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Bravo = require(script.Kinds.Bravo)
local Crystals = require(script.Kinds.Crystals)
local Drill = require(script.Kinds.Drill)
local TRex = require(script.Kinds.TRex)
local Types = require(script.Types)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkMissions = NetworkMeta.Server.Missions

local Tune = table.freeze({
	-- A stage comes at least this many waves after the one before it was done, whatever its own wave: holding a wave
	-- open never brings the next.
	ROUNDS_BETWEEN = 2,
	-- A stage refused (it found no room) is tried again this often, in seconds.
	RETRY_SECONDS = 0.5,
})

local MissionsService = {}

-- (mission data Id), as the run's mission is done, before its rest.
MissionsService.OnMissionDone = Signal.new()

local KINDS: { [string]: Types.TMissionKind } =
	{ [Crystals.Name] = Crystals, [Drill.Name] = Drill, [TRex.Name] = TRex, [Bravo.Name] = Bravo }

-- The mission the next run begins with (the pad's token), nil for none.
local chosen: TData.TMission? = nil
-- The run's: its data and kind, the stages done, the wave the next may come on, whether one is on, and whether all of
-- it is done.
local mission: TData.TMission? = nil
local running: Types.TMissionKind? = nil
local stagesDone = 0
local nextRound = 0
local isStageOn = false
local isDone = false
local retryAt = 0
-- It was taken on as the run began, and its first wave has not opened.
local isFresh = false
-- This server's first run has begun: until then its clients are told the mission chosen for it, so its opening scene and
-- its pieces are fetched under the loading screen.
local hasBegun = false
-- What every client was last told, as one string.
local sent = ""

local function missionNamed(name: string): TData.TMission?
	for _, data in DataCore.Missions.Every do
		if data.Name == name then return data end
	end
	return nil
end

-- The run's difficulty, in MapsCore.DIFFICULTIES.
local function difficultyIndex(): number
	return table.find(MapsCore.DIFFICULTIES, RoundService.Difficulty) or 1
end

local function send(player: Player?)
	local kind = running
	local data = if hasBegun then mission else mission or chosen
	local id = if data then data.Id else 0
	local done = if kind then kind.Done() else 0
	local isWaiting = kind ~= nil and data ~= nil and not isStageOn and not isDone and stagesDone < #data.StageRounds
	local round = if isWaiting then nextRound else 0
	local gems = if data then MissionsCore.PrizeOf(data, difficultyIndex()) else 0
	if player then
		ServerNetworkMissions.State.Fire(player, id, done, round, isDone, gems)
		return
	end
	local key = `{id} {done} {round} {isDone}`
	if key == sent then return end
	sent = key
	ServerNetworkMissions.State.FireAll(id, done, round, isDone, gems)
end

-- The run has no mission from here on: what stood of it is gone.
local function clear()
	local kind = running
	if kind then kind.Reset() end
	mission, running = nil, nil
	RoundService.SetMission(nil)
	isStageOn, isDone, isFresh = false, false, false
	EventsService.KeepOut(nil)
	send()
end

local function begin(data: TData.TMission, round: number)
	-- Only one that ran is told as over: the first goes on from what the clients were told before the run.
	if mission then clear() end
	hasBegun = true
	local kind = KINDS[data.Name]
	if not kind then
		send()
		return
	end
	kind.Reset()
	mission, running = data, kind
	RoundService.SetMission(data)
	stagesDone = 0
	nextRound = math.max(data.StageRounds[1], round)
	retryAt = 0
	EventsService.KeepOut(kind.Without)
	send()
	-- After it is told: a mission told anew clears what the clients drew of it.
	if kind.Lay then kind.Lay() end
end

-- What the mission chosen stands on the map from its start, stood there now, before the run begins: its opening scene shows
-- it. The run beginning lays it again, in the same places.
function MissionsService.Lay()
	local data = chosen
	local kind = if data and not mission then KINDS[data.Name] else nil
	if kind and kind.Lay then kind.Lay() end
end

-- Whether `data` was switched off live while its party was on the way. Never of a run that has begun: it plays out.
local function isOffOnArrival(data: TData.TMission): boolean
	return not hasBegun and not SwitchesCore.IsOn("Missions", data.Name)
end

-- The mission the next run is for, by its data's Name (nil or one unknown or switched off: none). `isTest`: one not in the
-- game yet too (the console's `restart`).
function MissionsService.Choose(name: string?, isTest: boolean?)
	local data = if name then missionNamed(name) else nil
	local isPlayed = data ~= nil and (isTest or (data.Enabled and not isOffOnArrival(data)))
	chosen = if isPlayed then data else nil
	if not hasBegun then send() end
end

-- The live switches have come, after the party's choice was read: one that is off is let go, and the run has none.
function MissionsService.DropIfOff()
	if chosen and isOffOnArrival(chosen) then MissionsService.Choose(nil) end
end

-- The mission this server's runs are for, by its data's Name (nil: none): what PLAY AGAIN's new run takes on.
function MissionsService.ChosenName(): string?
	return if chosen then chosen.Name else nil
end

-- The console's `mission`: the run takes mission `name` on now, its first stage as soon as it may come. Returns whether
-- there is one of that name.
function MissionsService.Begin(name: string): boolean
	local data = missionNamed(name)
	if not data or not KINDS[data.Name] or RoundService.State == RoundService.ERoundState.Idle then return false end
	begin(data, RoundService.Round)
	-- Asked for, so it does not wait for its own wave.
	nextRound = RoundService.Round
	send()
	return true
end

-- The console's `mission next`: the stage on ends as done, or the next one comes now. Returns what it did, nil with no
-- mission left to do.
function MissionsService.Next(): string?
	local kind = running
	if not kind or isDone then return nil end
	if kind.IsOn() then
		kind.Sink()
		return "Stage ended as done."
	end
	nextRound = RoundService.Round
	return "The next stage comes now, or as soon as a boss is gone."
end

-- The console's `mission clear`: the run goes on with none. Returns whether there was one.
function MissionsService.Clear(): boolean
	if not mission then return false end
	clear()
	return true
end

-- The console's `mission down` and `mission fuel`: the mission's drill breaks down now, or takes one cell of fuel; for Bravo,
-- a carrier's piece flies in. Returns whether one was there to.
function MissionsService.BreakDrill(): boolean
	return Drill.BreakDown()
end

function MissionsService.FuelDrill(): boolean
	return if running == Bravo then Bravo.AddPiece() else Drill.AddCell()
end

-- The console's `mission crack`: the T-Rex's next piece of armor cracks now, or breaks off him while he is up as the boss.
-- Returns what it did, nil with nothing to.
function MissionsService.CrackArmor(): string?
	if running ~= TRex then return nil end
	return TRex.Crack()
end

-- The ground is about to change (DeepService): whatever of the mission stands on it leaves (TMissionKind.Leave).
function MissionsService.LeaveGround()
	local kind = running
	if kind and kind.Leave then kind.Leave() end
end

-- What the run's mission pays each player a pod takes home now, Gems and percents of a level: 0 and 0 until it is done.
function MissionsService.Prize(): (number, number)
	local data = mission
	if not data or not isDone then return 0, 0 end
	return MissionsCore.PrizeOf(data, difficultyIndex())
end

-- The run's mission once it is done, by Name.
function MissionsService.DoneName(): string?
	local data = mission
	return if data and isDone then data.Name else nil
end

-- Whether the run has a mission still to do: a pod taking a player home now leaves its prize behind.
function MissionsService.IsUndone(): boolean
	return mission ~= nil and not isDone
end

-- Catches a player who came into the run up on it.
function MissionsService.SendState(player: Player)
	local kind = running
	if not mission or not kind then return end
	send(player)
	kind.SendState(player)
end

MissionsService.OnDataLoaded = function(player: Player)
	if not hasBegun and chosen then send(player) end
end :: TPlayerEvents.OnDataLoaded

-- With the run's first countdown, so what the mission makes of the map is there as the squad lands.
RoundService.OnRunBegan:Connect(function()
	local data = chosen
	hasBegun = true
	if not data then return end
	begin(data, 1)
	isFresh = running ~= nil
end)

-- The run back at its first wave (the console's `wave 1`): the mission starts over with it.
RoundService.OnRoundStarted:Connect(function(round: number)
	if round > 1 then return end
	local wasFresh = isFresh
	isFresh = false
	local data = chosen
	if data and not wasFresh then begin(data, round) end
end)

-- A stage's end: the next waits for a later wave; the last one's, its end's show over, brings the pods. One taken off
-- the map with its work not done (the console's `wave` clears every body) comes again.
local function stepStage(data: TData.TMission, kind: Types.TMissionKind, now: number)
	if kind.IsOn() then
		send()
		return
	end
	isStageOn = false
	if kind.Done() < math.ceil(data.Count * (stagesDone + 1) / #data.StageRounds) then
		retryAt = now + Tune.RETRY_SECONDS
		if kind.ComesBack then nextRound = RoundService.Round + kind.ComesBack end
		send()
		return
	end
	stagesDone += 1
	if stagesDone < #data.StageRounds then
		nextRound = math.max(data.StageRounds[stagesDone + 1], RoundService.Round + Tune.ROUNDS_BETWEEN)
		send()
		return
	end

	-- What is left of it is only its last burst, which the rest waits out.
	retryAt = math.max(kind.Settles(), now)
	send()
end

-- All of it is done: the feat and the pods' prize. The pods come with its boss's rest, or now if he has fallen already: the
-- next boss is too far off to wait for.
local function finish(data: TData.TMission)
	isStageOn, isDone = false, true
	EventsService.KeepOut(nil)
	send()
	for _, player in Players:GetPlayers() do
		FeatsService.Count(player, EFeats.Missions, 1)
	end
	MissionsService.OnMissionDone:Fire(data.Id)
	if RoundService.IsPastBoss() then RoundService.OweRest() end
end

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local data, kind = mission, running
	if not data or not kind then return end
	local state = RoundService.State
	if state == RoundService.ERoundState.Idle then
		clear()
		return
	end
	-- Stepped on past its end: its last burst is still rolling over the crowd.
	local now = TimeCore.GameClock
	kind.Step(now, dt)
	if isDone then return end
	local isWon = kind.IsWon
	if isWon and isWon() then
		finish(data)
		return
	end

	if isStageOn then
		stepStage(data, kind, now)
		return
	end
	if stagesDone >= #data.StageRounds then
		if not isWon and now >= retryAt then finish(data) end
		return
	end

	-- Its wave has opened: an early one everybody on auto-skip skips as it opens, so the run is only ever seen in the
	-- countdown to the one after.
	local opened = if state == RoundService.ERoundState.Fighting then RoundService.Round else RoundService.Round - 1
	if state == RoundService.ERoundState.Resting or opened < nextRound or now < retryAt then return end
	if RoundService.IsBossTime() then return end
	retryAt = now + Tune.RETRY_SECONDS
	if not kind.Start(stagesDone + 1) then return end
	isStageOn = true
	send()
end)

return Ignis.Register(MissionsService)
