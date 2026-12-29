-- The run's events (PlanEvents.md section 6), every few waves or a while of waves (EVERY_SECONDS): one kind a module
-- (Kinds/*, answering Types.luau), drawn from KINDS, never one of the last event's group twice in a row. One event at a
-- time, and never with a boss (the HUD draws some on the boss's bar): none starts with a boss coming or in a boss's
-- wave, and a boss whose way fills while one runs waits for it to end (RoundService.HoldBossArrival; the user,
-- 2026-12-12: a boss never cuts an event short). Nor with the upgrade pod (the user, 2026-12-11: one thing at a time, so a pick is never cut into): none
-- starts while a pod is out or due, and a pod due while one runs waits for it; after either ends the fight is left
-- alone a while (QUIET_SECONDS). An event's end is its end's show played out (each kind's Settles: its prize paid and
-- its chest sunk, its wreck down): the boss, the pod and the next event all wait for it (the user, 2026-12-14: a boss
-- coming on the prize took the moment away). Their bodies are out of the wave's budget (the 255 cap)
-- and count toward no wave. The next kind is drawn as the last one ends, so every client fetches its assets the while
-- before it comes (Events.InPlay). One left with nothing but time to run, every monster dead and the boss waiting for
-- it, is hurried to its end in full (hurry). The run's mission is apart (MissionsService): its stages stand under whatever event,
-- pod or boss comes, and only the rest its end brings waits for an event on (RoundService.HoldRestArrival). A stage that
-- takes the whole eye for a moment (the T-Rex's ambush) waits for all of them (IsBusy), and they for it (HoldForMission).
-- GOOBER's loaners come beside an event or the pod, neither waiting for the other (HoldForLoaner).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local RoundService = require(script.Parent.RoundService)
local UpgradesService = require(script.Parent.UpgradesService)
local roofSites = require(script.Parent.Parent.Utils.roofSites)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local Boulder = require(script.Kinds.Boulder)
local Crusher = require(script.Kinds.Crusher)
local Drill = require(script.Kinds.Drill)
local Hunt = require(script.Kinds.Hunt)
local Meteor = require(script.Kinds.Meteor)
local Potato = require(script.Kinds.Potato)
local Siege = require(script.Kinds.Siege)
local Totem = require(script.Kinds.Totem)
local Treasure = require(script.Kinds.Treasure)
local Types = require(script.Types)

local ServerNetworkEvents = Network.Server.Events
local MonstersQuery = EnemyWorld:query(Components.Data):with(Tags.Enemy):cached()

local Tune = table.freeze({
	-- The first wave an event can come on (after the first gun step, Balance.md section 9), and the waves from one
	-- event's wave to the next's: one of GAP_MIN to GAP_MAX.
	FIRST_ROUND = 4,
	GAP_MIN = 2,
	GAP_MAX = 3,
	-- Game seconds into its wave it comes on, once the wave's first rush has poured in.
	DELAY_MIN = 6,
	DELAY_MAX = 11,
	-- Game seconds of plain fighting after an event or the upgrade pod ends before the next of either comes, and from
	-- one event's end to the next's start (the user, 2026-12-12: always having one thing to do was overwhelming, and
	-- skipped waves must not bring events faster). A boss is never held.
	QUIET_SECONDS = 12,
	EVENT_GAP_SECONDS = 45,
	-- A squad taking its time gets the next event after this many game seconds of waves since the last one ended (or
	-- the run began), if its waves have not brought one sooner (Balance.md section 9, "The boss at any wave").
	EVERY_SECONDS = 60,
	-- With the wave fought out and only the event holding it open, it is hurried to its end after this many game seconds
	-- of nothing standing: long enough for what a last kill leaves behind it (a nest's young) to be up.
	HURRY_AFTER = 1,
})

local EventsService = {}

-- (player, event data Id): an event came in a run `player` is in, as it starts or as they come in on it running. The
-- index's discovery (IndexService).
EventsService.OnEventMet = Signal.new()
-- (player, event data Id): an event ended in the run, not with it, and paid `player`: they completed it (the index's
-- count: a treasure killed, the totem broken, the hunt's chests or the shower's crystals paid them).
EventsService.OnEventCompleted = Signal.new()

-- Every kind, in the order the next one is drawn from. The first is what comes when no other may yet.
local KINDS: { Types.TEventKind } = { Treasure, Totem, Hunt, Meteor, Drill, Potato, Crusher, Boulder, Siege }
local KINDS_BY_NAME: { [string]: Types.TEventKind } = {}
for _, kind in KINDS do
	KINDS_BY_NAME[kind.Name] = kind
end

-- The kind kept out of the run by its mission (KeepOut), by its Name.
local keptOut: string? = nil
-- Whether the mission holds the events and the pod off (HoldForMission).
local isMissionHolding = false
-- Whether a loaner is out (HoldForLoaner).
local isLoanerHolding = false

-- The group of the last event that came, so the next is of another (the first picks any).
local lastGroup = ""
-- The kind drawn to come next, nil until one is (and once one has come), and the kinds every client was last told are
-- in play, as one string.
local upcoming: Types.TEventKind? = nil
local sentInPlay = ""
local nextRound = Tune.FIRST_ROUND
local pendingAt: number? = nil
local random = Random.new()
local reusableKinds: { Types.TEventKind } = {}
-- Whether the pod was last told to wait for an event (UpgradesService.HoldForEvent).
local isPodHeld = false
-- Last frame: whether an event ran, whether one ran or its end's show still played, and whether the pod was out or due;
-- and the game clock nothing new may come before and no event may start before (QUIET_SECONDS, EVENT_GAP_SECONDS).
local wasRunning = false
local wasBusy = false
local wasPodDue = false
local quietUntil = 0
local eventAfter = 0
-- Game seconds of waves since the last event ended (EVERY_SECONDS), and the game clock they were last counted to.
local waveSeconds = 0
local waveClockAt = 0
-- The game clock since when nothing is left to fight but the event running (hurry), math.huge while there is.
local quietSince = math.huge

-- The kind running an event: one at a time.
local function runningKind(): Types.TEventKind?
	for _, kind in KINDS do
		if kind.Running() then return kind end
	end

	return nil
end

-- The game clock the last event's end's show plays to (each kind's Settles), 0 for none: the console's `event` waits
-- for it as a wave's does.
local function settlesAt(): number
	local at = 0
	for _, kind in KINDS do
		at = math.max(at, kind.Settles())
	end

	return at
end

-- Tells every client (or `player` alone) the kinds whose assets to hold: the one running and the one coming next.
local function sendInPlay(player: Player?)
	local names: { string } = {}
	local running = runningKind()
	if running then table.insert(names, running.Name) end
	local coming = upcoming
	if coming and coming ~= running then table.insert(names, coming.Name) end
	if player then
		ServerNetworkEvents.InPlay.Fire(player, names)
		return
	end
	local key = table.concat(names, " ")
	if key == sentInPlay then return end
	sentInPlay = key
	ServerNetworkEvents.InPlay.FireAll(names)
end

-- Whether the map played has the sky `kind` needs (TEvent.NeedsSky): always on one with no rock roof.
local function hasItsSky(kind: Types.TEventKind): boolean
	for _, eventId in kind.Events do
		local event = DataCore.Events.ById[eventId]
		if event and event.NeedsSky then return not roofSites.HasRoof() end
	end

	return true
end

-- Whether any of the events `kind` runs may come (Enabled, and not switched off live), on this map, and the run's mission
-- does not keep it out.
local function isOn(kind: Types.TEventKind): boolean
	if kind.Name == keptOut or not hasItsSky(kind) then return false end
	for _, eventId in kind.Events do
		local event = DataCore.Events.ById[eventId]
		if event and event.Enabled and SwitchesCore.IsOn("Events", event.Name) then return true end
	end

	return false
end

-- The kinds that may come on wave `round`: any whose first wave has come but one of the last event's group
-- (`isAnyGroup`: that one too), into reusableKinds. Returns how many.
local function eligibleKinds(round: number, isAnyGroup: boolean?): number
	table.clear(reusableKinds)
	local count = 0
	for _, kind in KINDS do
		if (kind.Group == lastGroup and not isAnyGroup) or round < kind.FirstRound or not isOn(kind) then continue end
		count += 1
		reusableKinds[count] = kind
	end

	return count
end

-- Draws the kind to come next, for wave `round` at the earliest, and tells every client.
local function drawUpcoming(round: number)
	local count = eligibleKinds(round)
	upcoming = if count > 0 then reusableKinds[random:NextInteger(1, count)] else nil
	sendInPlay()
end

-- Tells the index `player` met event `eventId`, or everybody in the run when `player` is nil (nil `eventId`: none).
local function meet(eventId: number?, player: Player?)
	if not eventId then return end
	if player then
		EventsService.OnEventMet:Fire(player, eventId)
		return
	end
	for _, each in Players:GetPlayers() do
		EventsService.OnEventMet:Fire(each, eventId)
	end
end

-- The pod waits while an event runs, told only when that changes.
local function holdPod(isHeld: boolean)
	if isHeld == isPodHeld then return end
	isPodHeld = isHeld
	UpgradesService.HoldForEvent(isHeld)
end

-- Starts `kind` now (`choice`: the console's pick among its variants). Returns whether it is done with: false in a
-- scripted run, with an event already running, a pod out or due, or the kind refusing (try again later), and then why,
-- for the console.
local function start(kind: Types.TEventKind, choice: number?): (boolean, string?)
	if RoundService.IsScripted then return false, "the run is scripted (the tutorial has no event)." end
	local running = runningKind()
	if running then return false, `the {running.Name} event is running (event clear ends it).` end
	if TimeCore.GameClock < settlesAt() then return false, "the last event's end is still playing." end
	if UpgradesService.IsPodDue() then return false, "the upgrade pod is out or due (pod clear ends it)." end
	if isMissionHolding then return false, "the mission's T-Rex is out." end
	if RoundService.IsBossTime() then return false, "a boss is coming or up." end
	if RoundService.IsRestTime() then return false, "the pods are coming or down." end
	if kind.Name == keptOut then return false, "the run's mission keeps it out (mission clear)." end
	if not hasItsSky(kind) then return false, "it needs the sky, and this map has a rock roof." end
	-- The event it runs is only known once it started (a treasure picks its body then).
	local eventId: number? = nil
	local function complete(player: Player)
		if eventId then EventsService.OnEventCompleted:Fire(player, eventId) end
	end
	local isStarted, why = kind.Start(complete, RoundService.Round, choice)
	if not isStarted then return false, why end
	eventId = kind.Running()
	if not eventId then return true end

	-- Held at once, not on the next frame: a wave's kills could call the pod or bring the boss in between.
	holdPod(true)
	RoundService.HoldBossArrival(true)
	lastGroup = kind.Group
	upcoming = nil
	sendInPlay()
	meet(eventId)
	return true
end

-- Starts the event kind named `name` (a Kinds module's Name) now, as a wave brings it: the console's `event`. `choice`
-- picks among its variants (Treasure: an enemy's data id). Returns whether it came, and if not, why (nil: no word).
function EventsService.Start(name: string, choice: number?): (boolean, string?)
	local kind = KINDS_BY_NAME[name]
	if not kind then return false, `no event kind {name}.` end
	local isStarted, why = start(kind, choice)
	if not isStarted then return false, why end
	return kind.Running() ~= nil, nil
end

-- Ends the event running now (what it paid is kept): the console's `event clear`. Returns the kind's Name, nil when
-- none ran.
function EventsService.Clear(): string?
	local kind = runningKind()
	if not kind then return nil end
	kind.Sink()
	return kind.Name
end

-- The run's mission keeps the kind named `name` out (MissionsService: the Gem Drill while the mission is to guard one of
-- its own), or with nil lets every kind come. One running runs on; one drawn to come next is drawn again.
function EventsService.KeepOut(name: string?)
	if name == keptOut then return end
	keptOut = name
	local coming = upcoming
	if coming and not isOn(coming) then drawUpcoming(math.max(nextRound, RoundService.Round)) end
end

-- Whether an event or its end's show is on, the upgrade pod is out or due, or a loaner is out.
function EventsService.IsBusy(): boolean
	return isLoanerHolding or runningKind() ~= nil or TimeCore.GameClock < settlesAt() or UpgradesService.IsPodDue()
end

-- Whether what the mission has out is the one thing on (HoldForMission).
function EventsService.IsMissionHolding(): boolean
	return isMissionHolding
end

-- While held no event starts and no pod is called: what the mission has out is the one thing on.
function EventsService.HoldForMission(isHeld: boolean)
	isMissionHolding = isHeld
	if isHeld then holdPod(true) end
end

-- A loaner is on its way or in somebody's hands (LoanerService): no rest opens on it and the mission's T-Rex waits. Events and
-- the pod come as ever (the user, 2026-12-29: "there is no reason to make one or another wait").
function EventsService.HoldForLoaner(isHeld: boolean)
	isLoanerHolding = isHeld
end

-- Whether `player` mans one of the Crystal Siege's turrets: what is in their hands does not fire.
function EventsService.IsGunner(player: Player): boolean
	return Siege.IsGunner(player)
end

-- Ends the Crystal Siege standing now as held, `player` given `souls` souls first: the console's `siege`, to see each
-- prize step and its chest. Returns whether one stood.
function EventsService.WinSiege(player: Player, souls: number): boolean
	return Siege.Win(player, souls)
end

-- Catches a player who came into the run up on an event running, and tells them which is coming.
function EventsService.SendState(player: Player)
	for _, kind in KINDS do
		kind.SendState(player)
		meet(kind.Running(), player)
	end
	sendInPlay(player)
end

-- The next event: the kind drawn ahead when it may come now, or else any whose first wave has come but one of the
-- last one's group (the first kind again when nothing else may come yet: the console brought one early; with that one
-- switched off, whatever is left on). None while the pod is out or due, or in the quiet after the last event or pod
-- (`now`): it is tried again. True, done with, when every event is switched off.
local function startNext(round: number, now: number): boolean
	if UpgradesService.IsPodDue() or now < quietUntil or now < eventAfter then return false end
	local coming = upcoming
	if coming and coming.Group ~= lastGroup and round >= coming.FirstRound and isOn(coming) then
		if start(coming) then return true end
		-- Refused (nobody standing, no room): drawn afresh from the next frame on, as one not drawn ahead is.
		upcoming = nil
		return false
	end

	local count = eligibleKinds(round)
	if count == 0 and isOn(KINDS[1]) then
		count = 1
		reusableKinds[1] = KINDS[1]
	elseif count == 0 then
		count = eligibleKinds(round, true)
		if count == 0 then return true end
	end

	local isStarted = start(reusableKinds[random:NextInteger(1, count)])
	return isStarted
end

-- A wave this far on from the last event's, and no boss's: its event comes a few seconds in. The run's first wave
-- starts the count over. One still running as a boss's wave starts runs on, its boss waiting for it
-- (RoundService.HoldBossArrival).
RoundService.OnRoundStarted:Connect(function(round: number)
	if round <= 1 then
		nextRound = Tune.FIRST_ROUND
		pendingAt = nil
		lastGroup = ""
		quietUntil = 0
		eventAfter = 0
		waveSeconds = 0
		drawUpcoming(Tune.FIRST_ROUND)
	end
	if runningKind() or pendingAt or round < nextRound or RoundService.IsBossRound(round) then return end
	pendingAt = TimeCore.GameClock + random:NextNumber(Tune.DELAY_MIN, Tune.DELAY_MAX)
	nextRound = round + random:NextInteger(Tune.GAP_MIN, Tune.GAP_MAX)
end)

-- An event switched off never comes, and one running ends now (what it paid is kept, as the console's `event clear`):
-- the boss, the pod and the waves wait for an event, so a broken one left to run would hold the run for good.
SwitchesCore.Observe(function()
	if RoundService.State == RoundService.ERoundState.Idle then return end
	local running = runningKind()
	local eventId = if running then running.Running() else nil
	local event = if eventId then DataCore.Events.ById[eventId] else nil
	if running and event and not SwitchesCore.IsOn("Events", event.Name) then running.Sink() end
	if upcoming and not isOn(upcoming) then drawUpcoming(math.max(nextRound, RoundService.Round)) end
end)

-- Whether any monster stands, a mission's or the console's too: never what an event or the map stood (a prop, a crystal).
function EventsService.HasMonsters(): boolean
	for _, enemyData in MonstersQuery do
		if not enemyData.IsProp and not enemyData.IsScenery then return true end
	end
	return false
end

-- Every monster dead and the boss waiting for an event that only needs time: nobody is made to stand and wait (the user,
-- 2026-12-26). It ends in full now, each kind its own way (Hurry). What it pays is what it always pays, once, and the
-- boss comes on its end as ever, so there is nothing in it to farm.
local function hurry(now: number)
	local running = runningKind()
	if not running or not running.Hurry or not RoundService.IsWaitingForEvent() or EventsService.HasMonsters() then
		quietSince = math.huge
		return
	end
	quietSince = math.min(quietSince, now)
	if now - quietSince >= Tune.HURRY_AFTER then running.Hurry() end
end

RunService.Heartbeat:Connect(function(dt: number)
	if TimeCore.IsPaused then return end
	local now = TimeCore.GameClock
	local elapsed = math.max(now - waveClockAt, 0)
	waveClockAt = now

	if RoundService.State == RoundService.ERoundState.Idle then
		pendingAt = nil
		wasRunning, wasBusy, wasPodDue = false, false, false
		for _, kind in KINDS do
			kind.Stop()
		end
		isMissionHolding = false
		isLoanerHolding = false
		quietSince = math.huge
		holdPod(false)
		RoundService.HoldBossArrival(false)
		RoundService.HoldRestArrival(false)
		upcoming = nil
		if sentInPlay ~= "" then sendInPlay() end
		return
	end

	hurry(now)
	local isRunning = false
	local settles = 0
	for _, kind in KINDS do
		kind.Step(now, dt)
		if kind.Running() then isRunning = true end
		settles = math.max(settles, kind.Settles())
	end
	local isBusy = isRunning or now < settles
	local isPodDue = UpgradesService.IsPodDue()
	if wasRunning and not isRunning then drawUpcoming(math.max(nextRound, RoundService.Round)) end
	if wasBusy and not isBusy then
		quietUntil = math.max(quietUntil, now + Tune.QUIET_SECONDS)
		eventAfter = now + Tune.EVENT_GAP_SECONDS
	end
	if wasPodDue and not isPodDue then quietUntil = math.max(quietUntil, now + Tune.QUIET_SECONDS) end
	wasRunning, wasBusy, wasPodDue = isRunning, isBusy, isPodDue
	holdPod(isBusy or now < quietUntil or isMissionHolding)
	-- A boss waits only for the event and its end's show, never the quiet after it.
	RoundService.HoldBossArrival(isBusy)
	-- A mission's rest, which can be owed with one on (a boss's never is), nor with the upgrade pod still standing or a loaner out.
	RoundService.HoldRestArrival(isBusy or isLoanerHolding or UpgradesService.IsPodOut())

	-- Time brings the next event too, for a squad whose waves are long: its seconds run while waves are fought and
	-- nothing is on, and start again as one ends.
	local state = RoundService.State
	local isWaves = state == RoundService.ERoundState.Preparing or state == RoundService.ERoundState.Fighting
	if isBusy then
		waveSeconds = 0
	elseif isWaves and not RoundService.IsBossTime() then
		waveSeconds += elapsed
	end
	local round = RoundService.Round
	local isTimeDue = waveSeconds >= Tune.EVERY_SECONDS and round >= Tune.FIRST_ROUND
	if
		not pendingAt
		and isTimeDue
		and state == RoundService.ERoundState.Fighting
		and not RoundService.IsBossRound(round)
	then
		pendingAt = now
		nextRound = round + random:NextInteger(Tune.GAP_MIN, Tune.GAP_MAX)
	end

	local at = pendingAt
	if not at or now < at then return end
	-- A boss coming or up, or its wave on (a skip opened it), takes the event's place: the next wave after it tries
	-- again.
	if RoundService.IsBossTime() or RoundService.IsBossRound(RoundService.Round) then
		pendingAt = nil
		nextRound = RoundService.Round + 1
	elseif not isBusy and startNext(RoundService.Round, now) then
		pendingAt = nil
	end
end)

return Ignis.Register(EventsService)
