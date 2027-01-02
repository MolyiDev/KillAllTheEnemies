-- The rest's clock (RestService, the real file) as the host pauses it and players get in and out of their pods: a pause
-- holds it until somebody sits down, runs while anybody is in, holds again once they are all out or gone, and nothing has
-- to be let go of first; the last seconds are cut and given back as a squad gets in and out, and a rest whose time is up
-- waits for a body still climbing out. And that nothing of it opens over a giant's death, on the server or on a screen. Run after changing RestService's timer, pause or choices:
--   lune run tools/lune/restclock.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local checks, failed = 0, 0
local where = ""
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {where}: {what}`)
end

local deferred: { () -> () } = {}
H.Task = {
	defer = function(fn, ...)
		local args = table.pack(...)
		table.insert(deferred, function()
			fn(table.unpack(args, 1, args.n))
		end)
	end,
}

local sent: { { Name: string, Args: { any } } } = {}
local heard: { [string]: any } = {}
local function rest()
	return setmetatable({}, {
		__index = function(_, name: string)
			local function out(...)
				table.insert(sent, { Name = name, Args = { ... } })
			end
			return {
				FireAll = out,
				Fire = function() end,
				On = function(fn)
					heard[name] = fn
				end,
			}
		end,
	})
end
local function last(name: string): any
	for index = #sent, 1, -1 do
		if sent[index].Name == name then return sent[index].Args end
	end
	return nil
end
local GLOBAL, SERVICES = "ServerScriptService/GlobalServer/", "ServerScriptService/Server/Services/"
H.Stub(GLOBAL .. "Network", { Server = { Rest = rest() }, Client = { Rest = rest() } })
H.Stub(GLOBAL .. "NetworkMeta", { Server = { Missions = {} } })
H.Stub(GLOBAL .. "Services/AnalyticsEventsService", { LogRestChoice = function() end })
local players: { any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return table.clone(players)
	end,
})
local function signal(): any
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end
H.Stub(SERVICES .. "CutsceneService", {
	IsPlaying = function()
		return false
	end,
})
H.Stub(SERVICES .. "MissionsService", {
	IsUndone = function()
		return false
	end,
})
H.Stub(SERVICES .. "MissionsService/Troopers", {
	IsWhole = function()
		return false
	end,
})
H.Stub(SERVICES .. "StallService", {
	Open = function()
		return true
	end,
	Close = function() end,
	Front = function() end,
})
H.Stub(SERVICES .. "ChestsService", { OpenRest = function() end, PayOwed = function() end })
H.Stub("ServerScriptService/Server/Utils/arenaMap", {})
-- The map as it was: no stage of the ground after wave 20 comes.
-- How long the lava of a giant's fight takes to run back, from his last hit (0: no tide).
local tideFalls = 0
H.Stub(SERVICES .. "DeepService", {
	FallSeconds = function()
		return tideFalls
	end,
	Stay = function()
		return false
	end,
	Reset = function() end,
})
-- Whether the boss that falls has just done so in a scene of its own.
local hasPlayed = false
H.Stub(SERVICES .. "StoryScenesService", {
	HasPlayed = function()
		return hasPlayed
	end,
})
H.Stub("ReplicatedStorage/Shared/Utils/bravoHug", { PLACES = {} })
H.Stub("ReplicatedStorage/Shared/Core/PodCore", {})
-- A body to be killed: its data, by itself as the entity.
local removing = signal()
H.Stub(SERVICES .. "EnemiesService", { OnEnemyRemoving = removing })
H.Stub("ReplicatedStorage/GlobalShared/ECS/Components", {})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld", {
	get = function(_, entity)
		return entity
	end,
})
local ended = 0
local Round = { OnRestStarted = signal(), MapName = "FossilDig", Round = 41 }
function Round.BossesBeaten()
	return 1
end
function Round.EndRest()
	ended += 1
end
H.Stub(SERVICES .. "RoundService", Round)
-- Every pod is down and its owner at its door; one who is down has none.
local seated: { [any]: boolean } = {}
local extracted: { any }? = nil
local Pod =
	{ OnExtractionDone = signal(), OpenRest = function() end, CloseRest = function() end, Step = function() end }
function Pod.RestPods()
	return {}
end
function Pod.HasPod(player)
	return not player.IsDown
end
function Pod.Board(player)
	seated[player] = true
	return true
end
function Pod.Unboard(player)
	seated[player] = nil
end
function Pod.IsSeated(player)
	return seated[player] == true
end
-- Seconds a body climbing out still takes; the rest waits for it.
local climbing = 0
function Pod.IsAnybodyGettingOut()
	return climbing > 0
end
function Pod.Step()
	climbing = math.max(climbing - 1 / 20, 0)
end
function Pod.SendBack()
	return true
end
function Pod.Extract(list)
	extracted = list
end
H.Stub(SERVICES .. "PodService", Pod)

local RestCore = H.require("ReplicatedStorage/Shared/Core/RestCore")
local RestService = H.require(SERVICES .. "RestService")
local EChoices = RestCore.EChoices
local StallSeconds = H.require("ReplicatedStorage/Shared/Core/StallCore").Tune.REST_SECONDS

local STEP = 1 / 20
local function run(seconds: number)
	for _ = 1, math.round(seconds / STEP) do
		H.step(STEP)
		for _, call in table.clone(deferred) do
			call()
		end
		table.clear(deferred)
	end
end
local function leave(player: any)
	table.remove(players, table.find(players, player))
	RestService.OnPlayerDisconnected(player)
end
local function begin(count: number, downed: number?): { any }
	RestService.Reset()
	while players[1] do
		leave(players[1])
	end
	run(STEP)
	table.clear(sent)
	table.clear(seated)
	extracted, ended = nil, 0
	for index = 1, count do
		local player = { UserId = index, IsDown = index == downed }
		table.insert(players, player)
		RestService.OnPlayerConnected(player)
	end
	Round.OnRestStarted:Fire(1)
	run(STEP)
	return table.clone(players)
end
local function choose(player: any, choice: number)
	heard.Choose(player, choice)
end
-- What the players were last told: the seconds left and whether they hold.
local function told(): (number, boolean)
	local timer = last("Timer")
	return timer[1], timer[2]
end

where = "alone, paused, sits down"
local one = begin(1)[1]
heard.Pause(one, true)
run(20)
local left, isHeld = told()
check(isHeld and left > 89, "a pause does not hold it")
choose(one, EChoices.Extract)
run(1)
left, isHeld = told()
check(not isHeld and left <= RestCore.CHOSEN_SECONDS, `it is not running: {left} s, held {isHeld}`)
run(RestCore.CHOSEN_SECONDS)
check(extracted and extracted[1] == one, "they are not taken home without a resume")

where = "alone, paused, sits down and climbs out"
one = begin(1)[1]
heard.Pause(one, true)
run(5)
choose(one, EChoices.Extract)
run(2)
choose(one, EChoices.None)
run(1)
left, isHeld = told()
check(isHeld and left > 80, `the pause is not back: {left} s, held {isHeld}`)
run(60)
check(extracted == nil and ended == 0 and RestService.IsResting(), "the rest ends while it is held")
heard.Pause(one, false)
run(1)
check(not select(2, told()), "it cannot be let go of")

where = "alone, never paused"
one = begin(1)[1]
run(10)
choose(one, EChoices.Extract)
run(2)
choose(one, EChoices.None)
run(1)
left, isHeld = told()
check(not isHeld and left > 70, "climbing out does not give the time back")

where = "alone, paused, sends the pod back"
one = begin(1)[1]
heard.Pause(one, true)
run(5)
choose(one, EChoices.Continue)
run(RestCore.CHOSEN_SECONDS + 1)
check(ended == 1, "the run does not go on: nobody is left to choose")

where = "four, paused by the host, one sits down"
local squad = begin(4)
heard.Pause(squad[1], true)
run(5)
choose(squad[3], EChoices.Extract)
run(10)
check(not select(2, told()), "it is held with a teammate in")
heard.Pause(squad[1], true)
run(1)
check(not select(2, told()), "the host holds it with somebody in")
choose(squad[2], EChoices.Extract)
run(1)
choose(squad[3], EChoices.None)
run(1)
check(not select(2, told()), "it holds with one still in")
leave(squad[2])
run(1)
check(select(2, told()), "it does not hold again once the last one in has left")
choose(squad[4], EChoices.Extract)
run(90)
check(extracted and #extracted == 1 and extracted[1] == squad[4], "the one in is not taken home as the time runs out")

where = "three, one of them down, paused"
squad = begin(3, 2)
heard.Pause(squad[1], true)
choose(squad[1], EChoices.Extract)
run(5)
check(extracted == nil, "it is cut short with one still to choose")
choose(squad[3], EChoices.Continue)
run(RestCore.CHOSEN_SECONDS + 1)
check(extracted and #extracted == 1, "the one who is down holds the others")

where = "four, all in, then one after another out"
squad = begin(4)
run(20)
for _, player in squad do
	choose(player, EChoices.Extract)
end
run(1)
check(told() <= RestCore.CHOSEN_SECONDS, "all in, it is not cut to its last seconds")
choose(squad[1], EChoices.None)
run(1)
left, isHeld = told()
check(left > 60 and not isHeld, `one out, the time is not back for all: {left} s, held {isHeld}`)
choose(squad[1], EChoices.Extract)
run(1)
check(told() <= RestCore.CHOSEN_SECONDS, "in again, it is not cut again")
for _, player in squad do
	choose(player, EChoices.None)
end
run(1)
left, isHeld = told()
check(left > 60 and not isHeld, `all out, the time is not back: {left} s, held {isHeld}`)
check(extracted == nil and ended == 0, "all out, the rest ends")

where = "four, paused, two in, the last one gets out"
squad = begin(4)
heard.Pause(squad[1], true)
run(5)
choose(squad[2], EChoices.Extract)
choose(squad[3], EChoices.Extract)
run(1)
choose(squad[3], EChoices.None)
run(1)
check(not select(2, told()), "it holds with one still in")
choose(squad[2], EChoices.None)
run(1)
check(select(2, told()), "the last one out does not bring the pause back")

where = "two, the time runs out on one climbing out"
squad = begin(2)
run(StallSeconds - 3)
choose(squad[1], EChoices.Extract)
choose(squad[2], EChoices.Extract)
run(1)
climbing = 6
choose(squad[2], EChoices.None)
run(4)
check(extracted == nil, "it ends on a body still climbing out")
choose(squad[1], EChoices.None)
check(seated[squad[1]], "the one in is let out after the time is up")
run(3)
check(extracted and #extracted == 1 and extracted[1] == squad[1], "the one in is not taken home once the other is out")

-- ============================== After a giant

local ENEMIES = H.require("ReplicatedStorage/GlobalShared/Core/DataCore").Enemies.ById
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
-- `name` falls, his rest called `after` seconds later; returns the seconds from his fall until it opens and its length.
local function fell(name: string, after: number, isKilled: boolean): (number, number)
	begin(2)
	RestService.Reset()
	run(STEP)
	table.clear(sent)
	removing:Fire(ENEMIES[EEnemiesIds[name]], isKilled)
	run(after)
	Round.OnRestStarted:Fire(41)
	local waited = after
	while not last("Started") and waited < 60 do
		check(RestService.IsResting(), "the run is not in its rest while it waits")
		run(STEP)
		waited += STEP
	end
	return waited, last("Started")[1]
end
for _, name in { "CrystalGiant", "MoltenGiant", "ShatteredGiant" } do
	where = name
	local length = ENEMIES[EEnemiesIds[name]].Boss.DeathLength
	for _, after in { 0, 3, 20 } do
		local waited, seconds = fell(name, after, true)
		check(
			math.abs(waited - math.max(length, after)) <= 3 * STEP,
			`rest called {after} s after, it opens at {waited} s`
		)
		check(seconds == StallSeconds, `it opens with {seconds} s`)
	end
	check(fell(name, 0, false) == 0, "cleared away, his rest waits")
	-- Whoever comes in meanwhile is told as everybody is, not before.
	begin(1)
	RestService.Reset()
	table.clear(sent)
	removing:Fire(ENEMIES[EEnemiesIds[name]], true)
	Round.OnRestStarted:Fire(41)
	run(4)
	local late = { UserId = 9 }
	table.insert(players, late)
	RestService.OnPlayerConnected(late)
	check(last("Started") == nil, "a late joiner sees it over his death")
	run(length - 3)
	check(last("Started") ~= nil and told() > StallSeconds - 2, "a late joiner's rest is not whole")
	-- The run started over under it.
	begin(1)
	RestService.Reset()
	removing:Fire(ENEMIES[EEnemiesIds[name]], true)
	Round.OnRestStarted:Fire(41)
	RestService.Reset()
	table.clear(sent)
	run(length + 1)
	check(last("Started") == nil and not RestService.IsResting(), "a rest opens in the next run")
end
where = "a giant whose lava falls longer than he does"
tideFalls = 17.2
local waitedFor = fell("ShatteredGiant", 3, true)
check(math.abs(waitedFor - 17.2) <= 3 * STEP, `his rest opens at {waitedFor} s, the lava gone at 17.2`)
where = "a giant who fell in his scene"
hasPlayed = true
waitedFor = fell("ShatteredGiant", 0, true)
check(math.abs(waitedFor - 17.2) <= 3 * STEP, `his rest opens at {waitedFor} s, the lava gone at 17.2`)
tideFalls = 3
waitedFor = fell("ShatteredGiant", 0, true)
check(math.abs(waitedFor - 3) <= 3 * STEP, `his rest opens at {waitedFor} s, the lava gone at 3`)
hasPlayed = false
tideFalls = 0
where = "The Core"
check(fell("TheCore", 23.6, true) <= 23.6 + STEP, "his ending over, the rest waits again")
where = "the bosses of a mission"
for _, name in { "SpiderQueen", "RedQueen", "BrokenTRex", "CrystalTRex" } do
	check(fell(name, 0, true) == 0, `the {name}'s rest waits`)
end
where = "a giant, the ground after wave 20 off"
DeepCore.Forced = false
check(fell("CrystalGiant", 0, true) == 0, "his rest waits")
DeepCore.Forced = nil

-- ============================== What the players' plate shows (RestController, the real file) ==============================

local CONTROLLERS, UI =
	"StarterPlayer/StarterPlayerScripts/Client/Controllers/", "StarterPlayer/StarterPlayerScripts/GlobalClient/UI/"
local word: { [string]: any } = {}
local you = { UserId = 1, Parent = H.Env, WaitForChild = function() end }
local preRender: ((dt: number) -> ())? = nil
H.StubService("Players", {
	LocalPlayer = you,
	GetPlayers = function()
		return { you }
	end,
})
H.StubService("RunService", {
	PreRender = {
		Connect = function(_, fn)
			preRender = fn
		end,
	},
})
H.Stub("ReplicatedStorage/Packages/vide", {
	source = function(first)
		local value = first
		return function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
	end,
	mount = function() end,
	create = function() end,
	effect = function() end,
})
H.Stub("ReplicatedStorage/Packages/Signal", { new = signal })
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Network", {
	Server = {
		Rest = setmetatable({}, {
			__index = function(_, name: string)
				return {
					On = function(fn)
						word[name] = fn
					end,
				}
			end,
		}),
	},
	Client = { Rest = {} },
})
local Match = {
	MapName = "FossilDig",
	IsRunning = true,
	IsEnded = false,
	IsPreparing = false,
	RestStarted = function() end,
	OnMatchStarted = signal(),
	BossDataId = 0,
	BossFellAt = -100,
}
H.Stub(CONTROLLERS .. "MatchController", Match)
H.Stub(CONTROLLERS .. "MissionsController", {})
H.Stub(CONTROLLERS .. "RestController/Panel", {})
local uiNow = 0
for name, stub in
	{
		HudScreen = {},
		Translate = {},
		UiFade = {},
		UiClock = {
			Now = function()
				return uiNow
			end,
			FromOs = function(at)
				return at
			end,
		},
	} :: { [string]: any }
do
	H.Stub(UI .. name, stub)
end
H.Stub("ReplicatedStorage/GlobalShared/Core/SoundsCore", { PlayClick = function() end, PlayUIClimb = function() end })
local goalContext: { [string]: any } = {}
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/goalGuide", { Context = goalContext })
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/nearTip", {})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/uiSounds", { Play = function() end })
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/frameLabel", function(_, fn)
	return fn
end)
local RestController = H.require(CONTROLLERS .. "RestController")
RestController.OnStart()
local function draw(seconds: number)
	for _ = 1, math.round(seconds / STEP) do
		uiNow += STEP
		assert(preRender, "RestController has no frame step")(STEP)
	end
end

where = "the plate, paused, in the pod and out again"
word.Started(90, 1)
word.Timer(90, false, 1)
draw(9)
word.Timer(81, true, 1)
draw(2)
check(RestController.SecondsShown() == 81 and RestController.IsPaused(), "a pause does not hold the number")
word.Choice(you, EChoices.Extract)
word.Timer(5, false, 1)
draw(3)
check(RestController.SecondsShown() <= 3 and not RestController.IsPaused(), "it does not run in the pod")
word.Choice(you, EChoices.None)
word.Timer(78, true, 1)
draw(1)
check(RestController.SecondsShown() == 78, `it reads {RestController.SecondsShown()} s out of the pod, not 78`)

where = "a screen, a giant falling"
word.Ended()
draw(1)
Match.BossDataId = EEnemiesIds.MoltenGiant
draw(1)
check(not RestController.IsFalling, "he falls while he stands")
Match.BossDataId, Match.BossFellAt = 0, uiNow
draw(6)
check(RestController.IsFalling and not RestController.IsUp(), "his fall is not kept clear")
check(goalContext.IsResting(), "a mission's arrows are on over it")
word.Started(90, 2)
draw(STEP)
check(not RestController.IsFalling and RestController.IsUp(), "his rest is not shown as it opens")
word.Ended()
Match.BossDataId = EEnemiesIds.SpiderQueen
draw(1)
Match.BossDataId, Match.BossFellAt = 0, uiNow
draw(1)
check(not RestController.IsFalling, "the Spider Queen's fall holds the rest")
Match.BossDataId = EEnemiesIds.CrystalGiant
draw(1)
Match.BossDataId = 0
draw(1)
Match.IsPreparing = true
draw(1)
check(not RestController.IsFalling, "the next countdown does not end his fall")

print(if failed == 0 then `all {checks} checks passed` else `{failed} of {checks} checks FAILED`)
if failed > 0 then process.exit(1) end
