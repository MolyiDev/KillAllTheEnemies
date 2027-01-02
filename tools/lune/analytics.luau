-- Headless check of the analytics (Analytics.md): the real AnalyticsEventsService, RunAnalyticsService, EconomyService,
-- DatabaseService and runCheats against a stand-in for Roblox's AnalyticsService, through a 4-player run to wave 40, a
-- late joiner, a player who quits mid run, one whole first session across the places, and a console command. Checks that
-- every step is logged once and in order, that what is logged of each currency adds up to each wallet, that nothing
-- leaves a silenced run, what a save keeps of the visits (VisitsService) and why each player is said to have left, and
-- every event against Roblox's limits; then reads the server code for a write that moves
-- Gems or shards and names no source.
-- Run from the repo root:
--   lune run tools/lune/analytics.luau "$PWD" [events]
-- `events` prints one player's, as they would go out.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local Enum = (roblox :: any).Enum

local ROOT = process.args[1]
local H = require("./harness")(ROOT)
local SHOW = process.args[2] == "events"

-- Roblox's limits (create.roblox.com/docs/production/analytics/event-types), read 2026-12-16.
local LIMIT = table.freeze({ Base = 120, PerPlayer = 20, Names = 100, Skus = 100, Types = 20, Fields = 8000 })
-- Seconds the fight of a wave takes a squad of four (tools/lune/run.luau 4 40, a little under it: faster waves are more
-- events a minute), and the countdown before the next.
local function fightSeconds(wave: number): number
	return 4 + 0.9 * wave
end
local COUNTDOWN_SECONDS = 5
local PLACES = table.freeze({ Lobby = 105859632802526, Game = 113327793187086, Afk = 74888852793140 })

local failures = 0
local function check(isRight: boolean, what: string)
	print(if isRight then "  ok    " else "  WRONG ", what)
	if not isRight then
		failures += 1
	end
end

-- ============================== Stand-ins ==============================

type TLogged = { Player: string, Method: string, Args: { any }, At: number }
local logged: { TLogged } = {}
local clock = 0
local isBroken = false
local AnalyticsService = setmetatable({}, {
	__index = function(_, method: string)
		return function(_, player, ...)
			if isBroken then error("Roblox says no") end
			table.insert(logged, { Player = player.Name, Method = method, Args = { ... }, At = clock })
		end
	end,
})

local function newSignal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

local function deepFreeze(value: any)
	if type(value) ~= "table" or table.isfrozen(value) then return value end
	table.freeze(value)
	for _, inner in value do
		deepFreeze(inner)
	end
	return value
end

-- The DataStore: a profile by user id, kept across the places.
local saved: { [string]: any } = {}

local function newStore(options: any)
	local documents = {}
	return {
		GetDocument = function(_, key: string)
			if documents[key] then return documents[key] end
			local cache: any = nil
			local document = {}
			function document.IsOpen()
				return cache ~= nil
			end
			function document.IsClosing()
				return false
			end
			function document.HookBefore() end
			function document.HookAfter() end
			function document.HookFail() end
			function document.Open()
				cache = saved[key] or deepFreeze(table.clone(options.default))
				return { success = true }
			end
			-- As DocumentService's own: the transform (DatabaseService's repair) runs on what the open read.
			function document.OpenAndUpdate(_, transform)
				cache = deepFreeze(transform(saved[key] or options.default))
				return { success = true }
			end
			function document.Close()
				saved[key] = cache
				cache = nil
				return { success = true }
			end
			function document.GetCache()
				return cache
			end
			-- As DocumentService's own: the table it is given, frozen.
			function document.SetCache(_, new)
				cache = deepFreeze(new)
				return cache
			end
			documents[key] = document
			return document
		end,
	}
end

local here: { any } = {}
local lastGuid = 0
-- Seconds the services' clocks are put on by, on top of the real ones.
local skipped = 0
H.Os = setmetatable({
	clock = function()
		return os.clock() + skipped
	end,
	time = function()
		return os.time() + math.floor(skipped)
	end,
}, { __index = os })
H.StubService("MarketplaceService", {
	PromptProductPurchaseFinished = newSignal(),
	PromptGamePassPurchaseFinished = newSignal(),
})
H.StubService("TeleportService", { TeleportInitFailed = newSignal() })
H.StubService("AnalyticsService", AnalyticsService)
H.StubService("HttpService", {
	GenerateGUID = function()
		lastGuid += 1
		return `guid-{lastGuid}`
	end,
	JSONEncode = function(_, value)
		return serde.encode("json", value)
	end,
})
H.StubService("Players", {
	GetPlayers = function()
		return table.clone(here)
	end,
})
H.StubService("DataStoreService", {
	GetDataStore = function()
		return {}
	end,
})
H.StubService("RunService", {
	Heartbeat = { Connect = function() end },
	IsStudio = function()
		return false
	end,
})

-- Each lifecycle's hooks in the order their modules register, as Ignis fires them.
local registered: { any } = {}
local function fireLifecycle(name: string, ...)
	for _, module in registered do
		if module[name] then module[name](...) end
	end
end
H.Stub("ReplicatedStorage/Packages/Ignis", {
	Register = function(module)
		table.insert(registered, module)
		return module
	end,
	RegisterLifecycle = function(name: string)
		return {
			Fire = function(_, ...)
				fireLifecycle(name, ...)
			end,
		}
	end,
})
H.Stub("ReplicatedStorage/Packages/Signal", { new = newSignal })
H.Stub("ReplicatedStorage/Packages/DocumentService", { DocumentStore = { new = newStore } })
local silentNetwork = setmetatable({}, {
	__index = function(self)
		return self
	end,
	__call = function() end,
})
H.Stub("ServerScriptService/GlobalServer/Network", silentNetwork)
local onUnpaid: any = nil
local onDevice: any, onPulse: any = nil, nil
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", {
	Client = {
		Analytics = {
			CannotAfford = {
				On = function(fn)
					onUnpaid = fn
				end,
			},
			Device = {
				On = function(fn)
					onDevice = fn
				end,
			},
			Pulse = {
				On = function(fn)
					onPulse = fn
				end,
			},
		},
	},
	Server = silentNetwork,
})
H.Stub("ServerScriptService/Server/Utils/passives", {
	Get = function()
		return 0
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/AbilityService", {
	GetClass = function()
		return { Name = "Witch" }
	end,
})

-- The run's own services are their signals.
local Round = { OnRoundCleared = newSignal(), OnRoundStarted = newSignal(), OnRestStarted = newSignal(), Round = 0 }
local Enemies = { OnEnemyDied = newSignal(), OnEnemyRemoving = newSignal() }
local Characters = { OnCharacterReady = newSignal(), OnCharacterDied = newSignal() }
local Events = { OnEventMet = newSignal(), OnEventCompleted = newSignal() }
local bodies: { [any]: any } = {}

local function load(place: number): { [string]: any }
	H.Forget()
	H.PlaceId = place
	table.clear(registered)
	for _, owner in { Round, Enemies, Characters, Events } do
		for name in owner do
			if string.sub(name, 1, 2) == "On" then (owner :: any)[name] = newSignal() end
		end
	end
	H.Stub("ServerScriptService/Server/Services/RoundService", Round)
	H.Stub("ServerScriptService/Server/Services/EnemiesService", Enemies)
	H.Stub("ServerScriptService/Server/Services/CharacterService", Characters)
	H.Stub("ServerScriptService/Server/Services/EventsService", Events)
	H.Stub("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld", {
		query = function()
			return {
				with = function(self)
					return self
				end,
				without = function(self)
					return self
				end,
				cached = function()
					return bodies
				end,
			}
		end,
		contains = function(_, entity)
			return bodies[entity] ~= nil
		end,
		get = function(_, entity)
			return bodies[entity]
		end,
	})
	H.Stub("ReplicatedStorage/GlobalShared/ECS/Components", {})
	H.Stub("ReplicatedStorage/GlobalShared/ECS/Tags", {})

	return {
		Database = H.require("ServerScriptService/GlobalServer/Services/DatabaseService"),
		Analytics = H.require("ServerScriptService/GlobalServer/Services/AnalyticsEventsService"),
		Cheats = H.require("ServerScriptService/GlobalServer/Utils/runCheats"),
		Economy = if place == PLACES.Game then H.require("ServerScriptService/Server/Services/EconomyService") else nil,
		Run = if place == PLACES.Game
			then H.require("ServerScriptService/Server/Services/RunAnalyticsService")
			else nil,
		Data = H.require("ReplicatedStorage/GlobalShared/Core/DataCore"),
		RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore"),
		Sources = H.require("ReplicatedStorage/Types/Enums/EEconomySources"),
		Time = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore"),
	}
end

local lastUserId = 0
local function newPlayer(name: string): any
	lastUserId += 1
	return {
		Name = name,
		UserId = lastUserId,
		Parent = true,
		IsFriendsWithAsync = function()
			return false
		end,
		Kick = function(_, why)
			error(why)
		end,
		GetNetworkPing = function()
			return 0.08
		end,
	}
end

local function join(player: any)
	player.Parent = true
	table.insert(here, player)
	fireLifecycle("OnPlayerConnected", player)
end

-- The player gone, as the engine and MatchService have it (`onLeave`: MatchService's own hook, after the analytics').
local function leave(G: any, player: any, onLeave: (() -> ())?, reason: any?)
	table.remove(here, table.find(here, player) :: number)
	player.Parent = nil
	fireLifecycle("OnPlayerDisconnected", player, nil, reason)
	if onLeave then onLeave() end
	G.Cheats.Forget(player)
	task.wait()
end

-- Events go out a moment after what they tell of.
local function mark(): number
	task.wait()
	return #logged
end

-- What was logged after `from`, of `player` and `method` when given.
local function since(from: number, player: any?, method: string?): { TLogged }
	task.wait()
	local out = {}
	for index = from + 1, #logged do
		local entry = logged[index]
		if player and entry.Player ~= player.Name then continue end
		if method and entry.Method ~= method then continue end
		table.insert(out, entry)
	end
	return out
end

-- The steps of the funnel called `name`.
local function funnel(from: number, player: any?, name: string): { TLogged }
	local out = {}
	for _, entry in since(from, player, "LogFunnelStepEvent") do
		if entry.Args[1] == name then table.insert(out, entry) end
	end
	return out
end

local function customs(from: number, player: any?, name: string): { TLogged }
	local out = {}
	for _, entry in since(from, player, "LogCustomEvent") do
		if entry.Args[1] == name then table.insert(out, entry) end
	end
	return out
end

local function field(entry: TLogged, number: number): string?
	local fields = entry.Args[#entry.Args]
	return if type(fields) == "table" then fields[`CustomField0{number}`] else nil
end

-- What is logged of `currency` since `from`: earned less spent, and the last balance told.
local function netOf(from: number, player: any, currency: string): (number, number?)
	local net, last = 0, nil
	for _, entry in since(from, player, "LogEconomyEvent") do
		if entry.Args[2] ~= currency then continue end
		net += if entry.Args[1] == Enum.AnalyticsEconomyFlowType.Source then entry.Args[3] else -entry.Args[3]
		last = entry.Args[4]
	end
	return net, last
end

local function shardsOf(profile: any): number
	local total = 0
	for _, amount in if profile.Mutation then profile.Mutation.Energy else {} do
		total += amount
	end
	return total
end

-- ============================== A run ==============================

local random = H.Random.new(7)

-- Plays waves `first` to `last` for everybody here, a busier run than most: an event every other wave, a gun step, a
-- level of health, an ability and a chest bought along the way, both cards at each pod, a death now and then, missions,
-- shards of every type, and the boss at 20 and 40.
local function playWaves(G: any, first: number, last: number)
	local events = G.Data.Events.All
	local shards = G.Data.Shards.All
	local guns = G.Data.Weapons.All
	for wave = first, last do
		Round.Round = wave
		Round.OnRoundStarted:Fire(wave)
		local count = G.RoundCore.GetCount(wave, #here)
		local eventAt = if wave >= 4 and wave % 2 == 0 and wave % 20 ~= 0 then count // 3 else 0
		for kill = 1, count do
			clock += fightSeconds(wave) / count
			G.Time.GameClock = clock
			local killer = here[kill % #here + 1]
			Enemies.OnEnemyDied:Fire(nil, { Name = "Mummy" }, killer)
			G.Economy.AddGold(killer, 3, G.Sources.Kill)
			if kill == eventAt then
				local event = events[(wave // 2) % #events + 1]
				for _, player in here do
					Events.OnEventMet:Fire(player, event.Id)
				end
				for _, player in here do
					G.Economy.AddGold(player, 100, G.Sources.Event)
					G.Economy.AddGameplayGems(player, 12, G.Sources.Event)
					if random:NextNumber() < 0.7 then Events.OnEventCompleted:Fire(player, event.Id) end
				end
			end
			if random:NextNumber() < 0.05 then
				G.Database.Update(killer, function(profile)
					local mutation = profile.Mutation
						or {
							Energy = {},
							Potions = {},
							Equipped = {},
							NextId = 1,
							BrewDay = 0,
							BrewsUsed = 0,
							Found = {},
						}
					local shard = shards[random:NextInteger(1, #shards)].Name
					mutation.Energy[shard] = (mutation.Energy[shard] or 0) + 1
					profile.Mutation = mutation
					G.Analytics.SetSource(profile, G.Sources.Kill)
					return true
				end)
			end
		end

		if wave % 20 == 0 then
			local boss = { Name = "Skeleton T-Rex", IsBoss = true }
			bodies[boss] = boss
			-- The service's own poll.
			for _, player in here do
				Characters.OnCharacterDied:Fire(nil, player, if random:NextNumber() < 0.5 then boss else nil)
				Characters.OnCharacterReady:Fire(nil, player)
			end
			H.PollBosses()
			clock += 60
			G.Time.GameClock = clock
			Enemies.OnEnemyRemoving:Fire(boss, true)
			bodies[boss] = nil
		end
		for _, player in here do
			G.Economy.AddGold(player, 25 + 5 * (wave - 1), G.Sources.Wave)
			G.Economy.AddGameplayGems(player, if wave % 20 == 0 then 80 else 6, G.Sources.Wave)
			if wave % 3 == 2 then
				G.Economy.TrySpendGold(player, 60, G.Sources.Weapon, guns[wave % #guns + 1].Name)
				G.Economy.TrySpendGold(player, 20, G.Sources.Health)
			end
			for _ = 1, 3 do
				G.Economy.TrySpendGold(player, 10, G.Sources.Ability, "Potion Toss")
			end
			if wave % 7 == 0 then
				G.Economy.TrySpendGold(player, 50, G.Sources.Chest, "RareChest")
				G.Economy.TrySpendGold(player, 5, G.Sources.Stall, "Vampire Fangs")
			end
			if random:NextNumber() < 0.15 then
				local cause = { Name = "Croc Brute" }
				bodies[cause] = cause
				Characters.OnCharacterDied:Fire(nil, player, cause)
				bodies[cause] = nil
				Characters.OnCharacterReady:Fire(nil, player)
			end
			if wave % 10 == 0 then G.Analytics.LogOrder(player, "Daily", "ZombieSlayer") end
		end
		Round.OnRoundCleared:Fire(wave)
		-- The pod falls once the wave's kills are made.
		for _, player in if wave % 5 == 0 then here else {} do
			for _ = 1, 2 do
				G.Analytics.LogUpgradePicked(player, "Fire Rate", "Rare", random:NextNumber() < 0.3)
			end
		end
		task.wait()
		clock += COUNTDOWN_SECONDS
		if wave % 20 == 0 then
			for _, player in here do
				G.Analytics.LogRestChoice(player, "LeftEmpty", wave // 20)
			end
			Round.OnRestStarted:Fire(wave + 1)
			clock += 45
		end
	end
end

-- RunAnalyticsService looks for bosses on its Heartbeat: kept here to be stepped by hand.
local polls: { any } = {}
H.StubService("RunService", {
	Heartbeat = {
		Connect = function(_, fn)
			table.insert(polls, fn)
		end,
	},
	IsStudio = function()
		return false
	end,
})
function H.PollBosses()
	for _, fn in polls do
		fn(1)
	end
end

local function startRun(G: any, players: { any })
	for _, player in players do
		G.Run.Begin(player, "Baseplate", "Normal", false)
	end
	G.Economy.ResetRun()
end

local RUN_ORDER =
	{ "Started", "FirstKill", "Cleared1", "Cleared2", "Cleared3", "Cleared5", "FirstPodPick", "Cleared10" }
for _, step in { "Cleared15", "BossArrived", "BossBeaten", "WentOn", "Cleared30", "Cleared40" } do
	table.insert(RUN_ORDER, step)
end

print("\nA run of four to wave 40, one coming in at wave 9, one quitting down at wave 13")
table.clear(polls)
local G = load(PLACES.Game)
local squad = { newPlayer("Ana"), newPlayer("Ben"), newPlayer("Cho"), newPlayer("Dee") }
for _, player in squad do
	join(player)
end
local from = mark()
startRun(G, squad)
playWaves(G, 1, 8)
local late = newPlayer("Eve")
join(late)
G.Run.Begin(late, "Baseplate", "Normal", true)
playWaves(G, 9, 12)
Round.Round = 13
Round.OnRoundStarted:Fire(13)
Characters.OnCharacterDied:Fire(nil, squad[4], nil)
local goldLeft, gemsLeft = G.Economy.GetGold(squad[4]), G.Database.Get(squad[4]).Gems
leave(G, squad[4], function()
	G.Run.Leave(squad[4], false, 13, 400)
end)
playWaves(G, 13, 40)
for _, player in { squad[1], squad[2], squad[3] } do
	G.Run.End(player, "Extracted", 40, clock)
	-- Sent back as the run's end goes round again: told once.
	G.Run.End(player, "Wiped", 40, clock)
end
G.Run.EndAll("Wiped", 40, clock)

for _, player in squad do
	local steps = {}
	local sessions = {}
	for _, entry in funnel(from, player, "Run") do
		table.insert(steps, entry.Args[4])
		sessions[entry.Args[2]] = true
	end
	local count = 0
	for _ in sessions do
		count += 1
	end
	local wanted = if player == squad[4]
		then table.concat(RUN_ORDER, " ", 1, table.find(RUN_ORDER, "Cleared10"))
		else table.concat(RUN_ORDER, " ")
	check(table.concat(steps, " ") == wanted, `{player.Name}'s funnel, each step once and in order: {#steps} steps`)
	check(count == 1, `{player.Name} has one session`)
end
check(#funnel(from, late, "Run") == 0, "who came in late is in no funnel")
check(
	#customs(from, late, "LateRunEnded") == 1 and #customs(from, late, "RunEnded") == 0,
	"and their end is LateRunEnded"
)
local quit = customs(from, squad[4], "RunEnded")
check(#quit == 1 and field(quit[1], 1) == "LeftDowned" and quit[1].Args[2] == 13, "who quit down is LeftDowned at 13")
check(#customs(from, squad[1], "RunEnded") == 1, "a run ends once")
check(field(customs(from, squad[1], "RunEnded")[1], 1) == "Extracted", "as it first ended")
check(#customs(from, squad[1], "BossFight") == 2, "two bosses, two fights")
check(#customs(from, squad[1], "FirstBuy") == 1, "one first buy")

for _, player in { squad[1], squad[2], squad[3], late } do
	local profile = G.Database.Get(player)
	local gold, goldTold = netOf(from, player, "Gold")
	local gems, gemsTold = netOf(from, player, "Gems")
	local shards, shardsTold = netOf(from, player, "Shards")
	check(
		gold == G.Economy.GetGold(player) and goldTold == gold,
		`{player.Name}'s Gold adds up: {gold} logged, {G.Economy.GetGold(player)} held`
	)
	check(gems == profile.Gems and gemsTold == gems, `{player.Name}'s Gems add up: {gems}`)
	check(shards == shardsOf(profile) and shardsTold == shards, `{player.Name}'s shards add up: {shards}`)
end
check(netOf(from, squad[4], "Gold") == goldLeft, "the quitter's Gold adds up too")
check(netOf(from, squad[4], "Gems") == gemsLeft, "and their Gems")

-- The service's clock does not run here, so the minutes played are added by hand: one a minute for each of the four.
local PLAYTIME_A_MINUTE = 4
local runLogged = {}
for _, entry in since(from) do
	if entry.Args[1] ~= "Playtime" then table.insert(runLogged, entry) end
end
local minutes: { [number]: number } = {}
for _, entry in runLogged do
	local minute = entry.At // 60
	minutes[minute] = (minutes[minute] or 0) + 1
end
local busiest = 0
for _, count in minutes do
	busiest = math.max(busiest, count + PLAYTIME_A_MINUTE)
end
local runMinutes = clock / 60
local average = #runLogged / runMinutes + PLAYTIME_A_MINUTE
local allowed = LIMIT.Base + LIMIT.PerPlayer * 4
print(string.format("\nEvents: %d in %.1f minutes with four in the run", #runLogged, runMinutes))
print(
	string.format("  %.1f a minute on average (%.1f a player), %d in the busiest minute", average, average / 4, busiest)
)
print(string.format("  Roblox allows %d a minute with 4 players, %d a player on top of the first %d", allowed, 20, 120))
local byMethod: { [string]: number } = {}
for _, entry in runLogged do
	local name = if entry.Method == "LogCustomEvent" then entry.Args[1] else entry.Method
	byMethod[name] = (byMethod[name] or 0) + 1
end
local names = {}
for name in byMethod do
	table.insert(names, name)
end
table.sort(names, function(a, b)
	return byMethod[a] > byMethod[b]
end)
for _, name in names do
	print(string.format("    %4d  %s", byMethod[name], name))
end
check(busiest < allowed, "the busiest minute is inside the limit")
check(average / 4 < LIMIT.PerPlayer / 2, "and the average is under half of what each player adds to it")

-- ============================== Silence, gaps and failures ==============================

print("\nA console command")
for _, player in table.clone(here) do
	leave(G, player)
end
G.Cheats.ClearRun()
local dev, guest = newPlayer("Dev"), newPlayer("Guest")
join(dev)
join(guest)
from = mark()
startRun(G, { dev, guest })
playWaves(G, 1, 3)
check(#funnel(from, guest, "Run") == 5, "counted until it is used")
local touched = mark()
-- What the command itself does comes before its runner is marked.
Characters.OnCharacterDied:Fire(nil, guest, nil)
G.Cheats.Mark(dev)
playWaves(G, 4, 12)
G.Run.EndAll("Wiped", 12, 300)
check(#since(touched) == 0, "nothing of anybody's after it")
G.Cheats.ClearRun()
startRun(G, { dev, guest })
playWaves(G, 1, 2)
check(#since(touched, guest) > 0, "the next run counts for the rest of the squad")
check(#since(touched, dev) == 0, "and not for who used it")
leave(G, dev)
check(#since(touched, dev) == 0, "nor as they leave")

print("\nA write that names no source, and Roblox refusing")
touched = mark()
G.Database.Update(guest, function(profile)
	profile.Gems += 10
	return true
end)
G.Database.Update(guest, function(profile)
	profile.Gems += 500
	G.Analytics.SetSource(profile, G.Sources.Console)
	return true
end)
G.Analytics.FlushRun(3)
local unknown = 0
for _, entry in since(touched, guest, "LogEconomyEvent") do
	if entry.Args[2] ~= "Gems" then continue end
	if field(entry, 1) == "Unknown" and entry.Args[3] == 10 then
		unknown += 1
	end
	check(entry.Args[3] ~= 500, "the console's Gems are not logged")
end
check(unknown == 1, "Gems with no source are logged as Unknown")
onUnpaid(guest, 7, G.Data.Weapons.All[1].Id)
onUnpaid(guest, 7, G.Data.Weapons.All[1].Id)
onUnpaid(guest, 7, 250)
onUnpaid(guest, 99, 1)
check(#customs(touched, guest, "CannotAfford") == 1, "a press they could not pay for, once, and only for a real thing")
isBroken = true
local isSafe = pcall(function()
	playWaves(G, 3, 6)
	task.wait()
end)
isBroken = false
check(isSafe, "a run goes on with every call refused")
leave(G, guest)

-- ============================== A first session ==============================

-- The funnel's list, off the service itself.
local STEPS: { string } = {}
do
	local source = fs.readFile(`{ROOT}/src/Global/Server/Services/AnalyticsEventsService.luau`)
	local list = string.match(source, "local ONBOARDING_STEPS = table%.freeze%({(.-)\n}%)") :: string
	for line in string.gmatch(list, "[^\n]+") do
		local name = string.match(line, '^%s*"(%w+)",')
		if name then table.insert(STEPS, name) end
	end
end

-- Tells `player` of every step from `first` to `last`, twice each.
local function tellSteps(Now: any, player: any, first: string, last: string)
	for index = table.find(STEPS, first) :: number, table.find(STEPS, last) :: number do
		Now.Analytics.LogOnboarding(player, STEPS[index])
		Now.Analytics.LogOnboarding(player, STEPS[index])
	end
end

print("\nThe funnel's steps in the code")
check(#STEPS <= 100, `{#STEPS} steps of Roblox's 100`)
do
	local told: { [string]: boolean } = {}
	local function read(dir: string)
		for _, name in fs.readDir(dir) do
			local path = `{dir}/{name}`
			if fs.isDir(path) then
				read(path)
			elseif string.sub(name, -5) == ".luau" then
				local source = fs.readFile(path)
				-- The service's own list tells nobody of anything.
				if string.find(path, "AnalyticsEventsService", 1, true) then
					source = string.gsub(source, "local ONBOARDING_STEPS = .-\n}%)", "", 1)
					source = string.gsub(source, "local GATES = [^\n]+", "", 1)
				end
				for word in string.gmatch(source, '"(%w+)"') do
					told[word] = true
				end
			end
		end
	end
	for _, dir in { "Game", "Lobby", "Global" } do
		read(`{ROOT}/src/{dir}/Server`)
	end
	local silent = {}
	for _, step in STEPS do
		if not told[step] then table.insert(silent, step) end
	end
	check(
		#silent == 0,
		`every step is told somewhere on the server{if #silent > 0 then `: not {table.concat(silent, ", ")}` else ""}`
	)
end

print("\nA first session: the lobby, the tutorial, the lobby's gifts, a run, the lobby, a second run")
from = mark()
local new = newPlayer("New")
G = load(PLACES.Lobby)
join(new)
tellSteps(G, new, "LobbyLoaded", "SentToTutorial")
leave(G, new)
table.clear(polls)
G = load(PLACES.Game)
local unsaved = H.require("ServerScriptService/Server/Utils/unsavedRun")
unsaved.IsOn = true
join(new)
startRun(G, { new })
playWaves(G, 1, 1)
tellSteps(G, new, "ArrivedInTutorial", "Wave1Cleared")
check(#funnel(from, new, "Run") == 0, "the tutorial is no run of theirs")
check(#since(from, new, "LogEconomyEvent") == 0, "and its Gold is not told")
-- Closed in the middle of it, and back.
local dropAt = mark()
leave(G, new)
local drops = customs(dropAt, new, "OnboardingLeft")
check(#drops == 1 and field(drops[1], 1) == "Wave1Cleared", "closing the game says the step they stood on")
G = load(PLACES.Lobby)
join(new)
tellSteps(G, new, "LobbyLoaded", "SentToTutorial")
leave(G, new)
G = load(PLACES.Game)
unsaved = H.require("ServerScriptService/Server/Utils/unsavedRun")
unsaved.IsOn = true
join(new)
startRun(G, { new })
tellSteps(G, new, "ArrivedInTutorial", "SentToLobby")
leave(G, new)
G = load(PLACES.Lobby)
join(new)
tellSteps(G, new, "LobbyScreenLifted", "SentToRun")
leave(G, new)
check(#customs(dropAt, new, "OnboardingLeft") == 1, "and being sent on is no drop, the second time through either")
table.clear(polls)
G = load(PLACES.Game)
join(new)
tellSteps(G, new, "ArrivedInRun", "RunLoaded")
startRun(G, { new })
G.Analytics.LogOnboarding(new, "RunScreenLifted")
playWaves(G, 1, 3)
G.Analytics.LogOnboarding(new, "FirstRunOver")
leave(G, new, function()
	G.Run.End(new, "Wiped", 4, 100)
end)
G = load(PLACES.Lobby)
join(new)
G.Database.Update(new, function(profile)
	profile.Gems -= 10
	G.Analytics.SetSource(profile, G.Sources.Weapon, 'Giant\'s "Club"')
	return true
end)
G.Analytics.LogOnboarding(new, "PadEntered")
leave(G, new)
G = load(PLACES.Game)
join(new)
startRun(G, { new })
playWaves(G, 1, 6)
leave(G, new, function()
	G.Run.Leave(new, false, 7, 100)
end)
G = load(PLACES.Lobby)
join(new)
leave(G, new)

local steps, indices = {}, {}
for _, entry in since(from, new, "LogOnboardingFunnelStepEvent") do
	table.insert(indices, entry.Args[1])
	table.insert(steps, entry.Args[2])
end
print("    " .. table.concat(steps, " "))
check(#steps == #STEPS, `every step, once across eight servers: {#steps} of {#STEPS}`)
local isAscending = true
for at, index in indices do
	if index ~= at then isAscending = false end
end
check(isAscending, "in order")
local numbers = {}
for _, entry in funnel(from, new, "Run") do
	if entry.Args[4] == "Started" then table.insert(numbers, field(entry, 3)) end
end
check(table.concat(numbers, " ") == "First Second", "their runs are told First and Second")
local bought = false
for _, entry in since(from, new, "LogEconomyEvent") do
	if entry.Args[6] == "Giants Club" and field(entry, 2) == "Lobby" then bought = true end
end
check(bought, "a name with quotes goes out without them, in the lobby")

print("\nA new player who never had the tutorial: a friend's match first")
from = mark()
local guestNew = newPlayer("Followed")
G = load(PLACES.Lobby)
join(guestNew)
leave(G, guestNew)
table.clear(polls)
G = load(PLACES.Game)
join(guestNew)
G.Analytics.LogOnboarding(guestNew, "ArrivedInRun")
startRun(G, { guestNew })
playWaves(G, 1, 3)
leave(G, guestNew, function()
	G.Run.End(guestNew, "Wiped", 4, 100)
end)
G = load(PLACES.Game)
join(guestNew)
startRun(G, { guestNew })
leave(G, guestNew)
local followed = {}
for _, entry in since(from, guestNew, "LogOnboardingFunnelStepEvent") do
	table.insert(followed, entry.Args[2])
end
check(table.concat(followed, " ") == "Joined", "counted as joined and no further: nothing says they did the tutorial")
numbers = {}
for _, entry in funnel(from, guestNew, "Run") do
	if entry.Args[4] == "Started" then table.insert(numbers, field(entry, 3)) end
end
check(table.concat(numbers, " ") == "First Second", "and their runs are still First and Second")

print("\nPlayers from before the funnel, and from before its steps changed")
local veteran, renumbered = newPlayer("Old"), newPlayer("Renumbered")
saved[`User_{veteran.UserId}`] = deepFreeze({
	Version = 1,
	Gems = 5,
	Xp = 0,
	Level = 3,
	OwnedClasses = {},
	SelectedClass = 1,
	Loadout = { Owned = {}, Equipped = {} },
	Orders = {},
	Achievements = {},
	Records = { ["Baseplate:Solo"] = { HighestReached = 9, HighestCompleted = 8 } },
	Entitlements = {},
	Receipts = {},
	Tutorial = { Step = 0 },
	Settings = { IsAutoSkip = false, CameraMode = 0 },
})
local other = table.clone(saved[`User_{veteran.UserId}`])
other.Records = {}
other.Onboarding = { Version = 1, Done = { LobbyLoaded = true } }
saved[`User_{renumbered.UserId}`] = deepFreeze(other)
from = mark()
G = load(PLACES.Lobby)
for _, player in { veteran, renumbered } do
	join(player)
	G.Analytics.LogOnboarding(player, "PadEntered")
	leave(G, player)
end
check(#since(from, nil, "LogOnboardingFunnelStepEvent") == 0, "neither is logged in it")

-- ============================== Visits ==============================

print("\nWhat a save keeps of the visits, and why each is said to have left")
local Visits = H.require("ReplicatedStorage/GlobalShared/Core/VisitsCore")
local function screenAt(name: string): number
	return table.find(Visits.SCREENS, name) :: number
end
-- As VisitController tells it, with nothing wrong.
local function pulseOf(player: any, screen: string?, fps: number?, idle: number?, isLoaded: boolean?, drawn: number?)
	local index = if screen then screenAt(screen) else 0
	onPulse(player, index, fps or 60, 900, idle or 1, isLoaded ~= false, false, 0, drawn or 100)
end
local function lastStay(player: any): any
	local stays = saved[`User_{player.UserId}`].Visits
	return stays[#stays]
end
local function has(stay: any, words: string): boolean
	for _, line in stay.Log do
		if string.find(line, words, 1, true) then return true end
	end
	return false
end
-- `player` has left: the cause in the event and in the save are the one wanted (none in the event for one sent on).
local function checkLeft(at: number, player: any, cause: string, place: string, screen: string?)
	local events = customs(at, player, "Left")
	local stay = lastStay(player)
	local isTold = if cause == "SentOn"
		then #events == 0
		else #events == 1
			and field(events[1], 1) == cause
			and field(events[1], 2) == place
			and field(events[1], 3) == (screen or "None")
	check(isTold and stay.End == cause, `{cause} ({place}): {stay.Last}`)
end

local stuck = newPlayer("Stuck")
G = load(PLACES.Lobby)
join(stuck)
onDevice(stuck, 1, 844, 390)
pulseOf(stuck, nil, 60, 0, false)
tellSteps(G, stuck, "LobbyLoaded", "SentToTutorial")
skipped += 25
pulseOf(stuck, nil, 60, 25, false)
from = mark()
leave(G, stuck)
checkLeft(from, stuck, "StuckTeleport", "Lobby")
check(#customs(from, stuck, "OnboardingLeft") == 1, "a teleport that never took them is a drop of the onboarding's too")
check(lastStay(stuck).Device == "Phone 844x390", "on a phone")

skipped += 600
G = load(PLACES.Lobby)
join(stuck)
tellSteps(G, stuck, "LobbyLoaded", "SentToTutorial")
skipped += 5
from = mark()
leave(G, stuck)
checkLeft(from, stuck, "SentOn", "Lobby")
check(#customs(from, stuck, "OnboardingLeft") == 0, "and one that did is none")
skipped += 12
table.clear(polls)
G = load(PLACES.Game)
join(stuck)
tellSteps(G, stuck, "ArrivedInTutorial", "Wave1Cleared")
pulseOf(stuck)
skipped += 40
from = mark()
leave(G, stuck)
checkLeft(from, stuck, "WentSilent", "Tutorial")
check(
	lastStay(stuck).Place == "Tutorial" and has(lastStay(stuck), "Wave1Cleared"),
	"in the tutorial, its steps with it"
)
check(#saved[`User_{stuck.UserId}`].Visits == 3, "three stays kept")

local downedOne = newPlayer("Floored")
table.clear(polls)
G = load(PLACES.Game)
G.Cheats.ClearRun()
join(downedOne)
startRun(G, { downedOne })
pulseOf(downedOne)
playWaves(G, 1, 3)
Characters.OnCharacterDied:Fire(nil, downedOne, nil)
from = mark()
leave(G, downedOne, function()
	G.Run.Leave(downedOne, false, 4, 200)
end)
checkLeft(from, downedOne, "Downed", "1-5")
check(has(lastStay(downedOne), "Run over: LeftDowned, wave 4"), "what is told after the save's own hook is in it too")
check(has(lastStay(downedOne), "Cleared wave 3"), "with the waves")

join(downedOne)
startRun(G, { downedOne })
pulseOf(downedOne)
Characters.OnCharacterDied:Fire(nil, downedOne, nil)
Characters.OnCharacterReady:Fire(nil, downedOne)
from = mark()
leave(G, downedOne, function()
	G.Run.Leave(downedOne, false, 1, 20)
end)
checkLeft(from, downedOne, "Playing", "1-5")
join(downedOne)
startRun(G, { downedOne })
pulseOf(downedOne)
G.Run.EndAll("Wiped", 2, 90)
from = mark()
leave(G, downedOne)
checkLeft(from, downedOne, "AfterLosing", "1-5")

local slow = newPlayer("Slow")
table.clear(polls)
G = load(PLACES.Game)
G.Cheats.ClearRun()
join(slow)
pulseOf(slow, nil, 60)
startRun(G, { slow })
pulseOf(slow, nil, 59)
Round.OnRoundStarted:Fire(1)
pulseOf(slow, nil, 0)
pulseOf(slow, nil, 58)
pulseOf(slow, nil, 54)
Round.OnRoundStarted:Fire(2)
pulseOf(slow, nil, 20, 1, true, 70)
G.Run.EndAll("Wiped", 2, 90)
pulseOf(slow, nil, 60, 1, true, 70)
startRun(G, { slow })
pulseOf(slow, nil, 60, 1, true, 70)
Round.OnRoundStarted:Fire(1)
pulseOf(slow, nil, 40, 1, true, 70)
Round.OnRoundStarted:Fire(2)
pulseOf(slow, nil, 11, 1, true, 40)
leave(G, slow, function()
	G.Run.Leave(slow, false, 2, 60)
end)
check(
	lastStay(slow).Fps == "1:56 2:20 / 1:40 2:11",
	`the frame rate by wave, a run apart from the next: {lastStay(slow).Fps}`
)
check(
	has(lastStay(slow), "Graphics: Automatic, drawing 100%")
		and has(lastStay(slow), "Graphics: Automatic, drawing 70%")
		and has(lastStay(slow), "Graphics: Automatic, drawing 40%"),
	"and each step its graphics came down"
)

local shopper = newPlayer("Shopper")
G = load(PLACES.Lobby)
join(shopper)
pulseOf(shopper, "Shop")
skipped += 9
pulseOf(shopper, "Offer")
G.Analytics.LogOffer(shopper, "Colors", "Tried")
G.Database.Update(shopper, function(profile)
	profile.Gems -= 500
	G.Analytics.SetSource(profile, G.Sources.Weapon, "UZI")
	return true
end)
from = mark()
leave(G, shopper)
checkLeft(from, shopper, "InScreen", "Lobby", "Offer")
check(has(lastStay(shopper), "Opened Shop for 9 s"), "how long a screen was open")
check(has(lastStay(shopper), "Offer Colors: tried"), "the free trial begun")
check(has(lastStay(shopper), "Paid 500 Gems: Weapon UZI"), "what was bought")
for _, case in { { "Lag", 8, 1 }, { "Idle", 60, 90 } } :: { any } do
	join(shopper)
	pulseOf(shopper, nil, case[2], case[3])
	from = mark()
	leave(G, shopper)
	checkLeft(from, shopper, case[1], "Lobby")
end
join(shopper)
pulseOf(shopper)
from = mark()
leave(G, shopper, nil, "CreatorKick")
checkLeft(from, shopper, "Kicked", "Lobby")

join(shopper)
pulseOf(shopper)
onPulse(shopper, 250, 60000, 60000, 1, true, true, 255, 255)
G.Cheats.Mark(shopper)
from = mark()
leave(G, shopper)
check(#customs(from, shopper, "Left") == 0, "a console command silences the event")
check(lastStay(shopper).End == "Playing" and has(lastStay(shopper), "Used a console command"), "and not the save's own")

local sleeper = newPlayer("Sleeper")
for hop = 1, 40 do
	G = load(PLACES.Afk)
	join(sleeper)
	pulseOf(sleeper, nil, 60, 600)
	skipped += 1140
	pulseOf(sleeper, nil, 60, 1140)
	if hop < 40 then
		H.require("ServerScriptService/GlobalServer/Services/VisitsService").MarkSent(sleeper, "AFK world")
	end
	skipped += 3
	leave(G, sleeper)
	skipped += 15
end
check(#saved[`User_{sleeper.UserId}`].Visits == 1, "a night in the AFK world is one stay")
check(lastStay(sleeper).Seconds > 39 * 1140, `of {Visits.Clock(lastStay(sleeper).Seconds)}`)

-- ============================== Playtime ==============================

print("\nThe minutes of a visit: the lobby, the tutorial, the lobby, the AFK world, the lobby")
-- The services' long waits are kept here and let go by hand.
local waits: { { Seconds: number, Thread: thread } } = {}
H.Task = setmetatable({
	wait = function(seconds: number?)
		if not seconds or seconds < 1 then return task.wait(seconds) end
		table.insert(waits, { Seconds = seconds, Thread = coroutine.running() })
		return coroutine.yield()
	end,
}, { __index = task })
local function playtimeOf(at: number, player: any): (string, string)
	local told, ids = {}, {}
	for _, entry in funnel(at, player, "Playtime") do
		table.insert(told, `{entry.Args[3]}:{entry.Args[4]}`)
		if not table.find(ids, entry.Args[2]) then table.insert(ids, entry.Args[2]) end
	end
	return table.concat(told, " "), table.concat(ids, " ")
end
-- `player` plays `seconds` at `place`, looked at every 5 s as the service does, and leaves: sent on to `where`, if
-- given.
local function stayAt(place: number, player: any, seconds: number, where: string?)
	table.clear(waits)
	G = load(place)
	G.Analytics.OnStart()
	join(player)
	for _ = 5, seconds, 5 do
		skipped += 5
		for _, one in table.clone(waits) do
			if one.Seconds ~= 5 then continue end
			table.remove(waits, table.find(waits, one))
			task.spawn(one.Thread)
		end
	end
	pulseOf(player)
	if where then
		H.require("ServerScriptService/GlobalServer/Services/VisitsService").MarkSent(player, where)
		skipped += 1
	end
	leave(G, player)
	skipped += 8
end

local walker = newPlayer("Walker")
from = mark()
stayAt(PLACES.Lobby, walker, 30, "tutorial")
check(playtimeOf(from, walker) == "1:Joined", "half a minute in the lobby: joined, and no minute yet")
stayAt(PLACES.Game, walker, 100, "lobby")
check(playtimeOf(from, walker) == "1:Joined 2:1 min 3:2 min", "100 s of the tutorial on top: two minutes")
stayAt(PLACES.Lobby, walker, 60, "AFK world")
local beforeAfk = playtimeOf(from, walker)
check(beforeAfk == "1:Joined 2:1 min 3:2 min 4:3 min", "a minute more of the lobby: three")
stayAt(PLACES.Afk, walker, 900, "AFK world")
stayAt(PLACES.Afk, walker, 900, "lobby")
check(playtimeOf(from, walker) == beforeAfk, "half an hour in the AFK world counts for nothing")
stayAt(PLACES.Lobby, walker, 3600)
local wantedMinutes = { "1:Joined" }
for minute = 1, 45 do
	table.insert(wantedMinutes, `{minute + 1}:{minute} min`)
end
local toldMinutes, visitIds = playtimeOf(from, walker)
check(toldMinutes == table.concat(wantedMinutes, " "), "an hour more: every minute to 45, once and in order, no more")
check(not string.find(visitIds, " "), `all of it one session: {visitIds}`)
check(#wantedMinutes <= 100, `{#wantedMinutes} steps of Roblox's 100`)
local firstSteps = funnel(from, walker, "Playtime")
check(field(firstSteps[1], 1) == "First visit", "told as their first visit")
skipped += 3600
from = mark()
stayAt(PLACES.Lobby, walker, 65)
local nextMinutes, nextId = playtimeOf(from, walker)
check(nextMinutes == "1:Joined 2:1 min" and nextId ~= visitIds, "back an hour later: a session of its own")
check(field(funnel(from, walker, "Playtime")[1], 1) == "Later visit", "told as a later one")
local oldHand = newPlayer("OldHand")
saved[`User_{oldHand.UserId}`] = saved[`User_{veteran.UserId}`]
from = mark()
stayAt(PLACES.Lobby, oldHand, 10)
check(
	field(funnel(from, oldHand, "Playtime")[1], 1) == "Later visit",
	"as is one with runs from before visits were kept"
)
local cheater = newPlayer("Commander")
from = mark()
G = load(PLACES.Lobby)
join(cheater)
mark()
G.Cheats.Mark(cheater)
skipped += 130
leave(G, cheater)
check(playtimeOf(from, cheater) == "1:Joined", "and a console command silences the minutes after it")
H.Task = task

-- ============================== Roblox's limits ==============================

print("\nEverything above against Roblox's other limits")
local custom, skus, types, combinations, currencies = {}, {}, {}, {}, {}
local function size(of: { [any]: any }): number
	local count = 0
	for _ in of do
		count += 1
	end
	return count
end
local isClean = true
for _, entry in logged do
	local fields = entry.Args[#entry.Args]
	if type(fields) == "table" then
		local parts = {}
		for key, value in fields do
			if string.find(value, "[,\"']") or type(value) ~= "string" then isClean = false end
			table.insert(parts, `{key}={value}`)
		end
		table.sort(parts)
		combinations[table.concat(parts, "|")] = true
	end
	if entry.Method == "LogCustomEvent" then custom[entry.Args[1]] = true end
	if entry.Method ~= "LogEconomyEvent" then continue end
	currencies[entry.Args[2]] = true
	types[entry.Args[5]] = true
	skus[entry.Args[6]] = true
	if entry.Args[3] <= 0 then isClean = false end
end
check(isClean, "every field is a string with no comma or quote, every amount above 0")
check(size(custom) <= LIMIT.Names, `custom event names seen: {size(custom)} of {LIMIT.Names}`)
check(size(currencies) == 3, "currencies: 3 of 10")
check(size(types) <= LIMIT.Types, `transaction types seen: {size(types)} of {LIMIT.Types}`)
local Data = G.Data
-- All an item can be. What else is bought (an ability, a potion, a good of the stall) rides field 3
-- (AnalyticsEventsService's BOUGHT_IN_FIELD).
local items = {}
for _, source in G.Sources do
	items[source] = true
end
-- A weapon is told as it is bought with Gems or Robux (its levels and what a run's Gold buys ride field 3), which one that an
-- achievement gives never is.
for _, gun in Data.Weapons.All do
	if not gun.Achievement then items[gun.Name] = true end
end
-- A class is told only as it is bought: the Human and a level's prize (TClass.LevelPrize) never are (ClassesService.Buy).
for _, class in Data.Classes.All do
	if class.Price and not class.LevelPrize then items[class.Name] = true end
end
check(size(items) <= LIMIT.Skus, `items (itemSku) at the very most: {size(items)} of {LIMIT.Skus}`)
local strays = {}
for sku in skus do
	-- The made-up weapon whose name has quotes, above.
	if not items[sku] and sku ~= "Giants Club" then table.insert(strays, sku) end
end
check(#strays == 0, `no other item told{if #strays > 0 then `: {table.concat(strays, ", ")}` else ""}`)
local toldInField = {}
for _, entry in logged do
	local detail = field(entry, 3)
	if entry.Method == "LogEconomyEvent" and detail then toldInField[detail] = true end
end
check(
	toldInField["Potion Toss"] and toldInField["Vampire Fangs"] and toldInField["RareChest"],
	"an ability, a good of the stall and a chest told in field 3"
)
print(`    field combinations seen: {size(combinations)} of {LIMIT.Fields}`)

-- ============================== Writes with no source ==============================

print("\nServer code that moves Gems or shards")
-- Looked for this many lines either side of the write.
local NEAR = 14
local MOVES = { "%.Gems %+=", "%.Gems %-=", "rizes%.Grant%(", "Energy%[.-%] = " }
-- Where the source is named further off, by whoever calls this.
local KNOWN: { [string]: string } = {
	["src/Global/Server/Utils/prizes.luau"] = "every caller of Grant names its own",
	["src/Global/Server/Utils/savedThings.luau"] = "commandSaves and OrderProgressService do, as the console's",
	["src/Global/Server/Services/ShopService.luau"] = "grant names it on its first line",
	["src/Lobby/Server/Services/LevelRewardsService.luau"] = "pay's caller does, once for both rows",
	["src/Lobby/Server/Services/MutationService.luau"] = "dissolve's caller does",
	["src/Lobby/Server/Services/CommandsService.luau"] = "commit does, for every command",
}
local unnamed = 0
local function scan(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			scan(path)
			continue
		end
		if string.sub(name, -5) ~= ".luau" then continue end
		local lines = string.split(fs.readFile(path), "\n")
		for number, line in lines do
			local isMove = false
			for _, pattern in MOVES do
				if string.find(line, pattern) and not string.find(line, "^%s*%-%-") then isMove = true end
			end
			if not isMove then continue end
			local isNamed = false
			for at = math.max(number - NEAR, 1), math.min(number + NEAR, #lines) do
				if string.find(lines[at], "SetSource(", 1, true) then isNamed = true end
			end
			local shown = string.sub(path, #ROOT + 2)
			if not isNamed and not KNOWN[shown] then
				unnamed += 1
				print(`    no SetSource near  {shown}:{number}  {string.gsub(line, "^%s+", "")}`)
			end
		end
	end
end
for _, dir in { "Game", "Lobby", "Global" } do
	scan(`{ROOT}/src/{dir}/Server`)
end
check(unnamed == 0, "each names its source (SetSource), here or in its caller")

task.wait()
if SHOW then
	print("\nWhat one player sent")
	for _, entry in logged do
		if entry.Player ~= "New" then continue end
		local parts = {}
		for _, value in entry.Args do
			if type(value) == "table" then
				table.insert(parts, `[{value.CustomField01}; {value.CustomField02}; {value.CustomField03}]`)
			else
				table.insert(parts, tostring(value))
			end
		end
		print(`    {entry.Method}  {table.concat(parts, "  ")}`)
	end
end

print(if failures == 0 then "\nAll right." else `\n{failures} WRONG.`)
process.exit(if failures == 0 then 0 else 1)
