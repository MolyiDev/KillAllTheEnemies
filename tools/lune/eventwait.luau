-- Nobody is made to stand and wait out an event (EventsService's hurry): the real RoundService, EnemiesService,
-- EventsService and its Gem Drill, Crusher and Meteor, the rest stood in for. The boss's way full with an event running and
-- every monster dead, the Drill races to its bottom and pays all it would have paid waited out, the Crusher and the
-- shower's plain meteors stop, and the boss comes; with a monster left, a wave still pouring, a crystal to mine or the boss
-- not due, nothing is hurried; nothing is paid twice and no event follows at once. Run after changing EventsService, the
-- kinds' Hurry or RoundService.IsWaitingForEvent:
--   lune run tools/lune/eventwait.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
H.Seed = 11

local checks, failed = 0, 0
local where = ""
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {where}: {what}`)
end

H.Env.Vector3 = {
	new = function(x, y, z)
		return vector.create(x or 0, y or 0, z or 0)
	end,
	zero = vector.zero,
	one = vector.one,
	xAxis = vector.create(1, 0, 0),
	yAxis = vector.create(0, 1, 0),
	zAxis = vector.create(0, 0, 1),
}
H.Env.warn = function() end
local clock = 0
H.Os = {
	clock = function()
		return clock
	end,
	time = os.time,
	date = os.date,
}
local deferred: { () -> () } = {}
local function defer(fn, ...)
	local args = table.pack(...)
	table.insert(deferred, function()
		fn(table.unpack(args, 1, args.n))
	end)
end
H.Task = { defer = defer, spawn = defer, delay = function() end, wait = function() end, cancel = function() end }

-- ============================== What is stood in for ==============================

local sent: { { Name: string, Args: { any } } } = {}
local function network()
	local function side()
		return setmetatable({}, {
			__index = function(domains, domain: string)
				local events = setmetatable({}, {
					__index = function(_, name: string)
						local function out(...)
							table.insert(sent, { Name = `{domain}.{name}`, Args = { ... } })
						end
						local function to(_, ...)
							out(...)
						end
						return { FireAll = out, Fire = to, FireList = to, On = function() end }
					end,
				})
				rawset(domains, domain, events)
				return events
			end,
		})
	end
	return { Server = side(), Client = side() }
end
local function count(name: string): number
	local found = 0
	for _, message in sent do
		if message.Name == name then
			found += 1
		end
	end
	return found
end
local function last(name: string): any
	for index = #sent, 1, -1 do
		if sent[index].Name == name then return sent[index].Args end
	end
	return nil
end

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
local function quiet(fields: { [string]: any }?): any
	return setmetatable(fields or {}, {
		__index = function(self, key)
			if not string.match(key, "^On%u") then
				return function() end
			end
			local made = setmetatable(signal(), { __call = function() end })
			rawset(self, key, made)
			return made
		end,
	})
end

local players: { any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return table.clone(players)
	end,
})
local GLOBAL, SERVICES, UTILS =
	"ServerScriptService/GlobalServer/", "ServerScriptService/Server/Services/", "ServerScriptService/Server/Utils/"
H.Stub(GLOBAL .. "Network", network())
H.Stub(GLOBAL .. "NetworkMeta", network())
local profiles: { [any]: any } = {}
H.Stub(GLOBAL .. "Services/DatabaseService", {
	Get = function(player)
		return profiles[player]
	end,
	Update = function(player, mutate)
		return mutate(profiles[player])
	end,
})
H.Stub(GLOBAL .. "Services/PurchasesService", quiet())
H.Stub(GLOBAL .. "Utils/prizes", quiet())
H.Stub(GLOBAL .. "Utils/runCheats", quiet())
for _, name in { "AOIService", "CharacterService", "EnemyMovementService", "EnemyAttacksService", "FeatsService" } do
	H.Stub(SERVICES .. name, quiet())
end
H.Stub(SERVICES .. "NavService", { CharacterFields = {}, INF = 4294967295 })
-- What each player was paid by events alone.
local gold: { [any]: number }, gems: { [any]: number } = {}, {}
H.Stub(SERVICES .. "EconomyService", {
	AddGold = function(player, amount, source)
		if source == "Event" then gold[player] = (gold[player] or 0) + amount end
	end,
	AddGameplayGems = function(player, amount, source)
		if source == "Event" then gems[player] = (gems[player] or 0) + amount end
		return amount
	end,
})
H.Stub(
	SERVICES .. "UpgradesService",
	quiet({
		IsPodDue = function()
			return false
		end,
		IsPodOut = function()
			return false
		end,
	})
)
local ward: { Bite: any, Break: any }? = nil
H.Stub(
	SERVICES .. "DefenseService",
	quiet({
		WardSpot = function(at)
			return at
		end,
		HoldWard = function()
			return 1
		end,
		PlaceWard = function(_, _, _, bite, broken)
			ward = { Bite = bite, Break = broken }
			return true
		end,
	})
)
H.Stub(UTILS .. "unsavedRun", { IsOn = true })
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end })
local function none(): number
	return 0
end
H.Stub(UTILS .. "passives", { Get = none })
H.Stub(UTILS .. "upgradeStats", { Get = none })
H.Stub(
	UTILS .. "roofSites",
	quiet({
		HasRoof = function()
			return false
		end,
	})
)
H.Stub(
	UTILS .. "mapRoom",
	quiet({
		IsClear = function()
			return true
		end,
	})
)
H.Stub(
	UTILS .. "navFoot",
	quiet({
		IsOpen = function()
			return true
		end,
		Wall = function()
			return {}
		end,
	})
)
H.Stub("ReplicatedStorage/GlobalShared/Utils/domes", quiet())
-- The kinds that still ask something of the player: here, one that runs until the check ends it.
local isOther = false
for _, name in { "Boulder", "Hunt", "Potato", "Siege", "Totem", "Treasure" } do
	H.Stub(`{SERVICES}EventsService/Kinds/{name}`, {
		Name = name,
		Group = name,
		FirstRound = 99,
		Events = {},
		Start = function()
			isOther = true
			return true
		end,
		Running = function()
			return if isOther and name == "Totem" then 1 else nil
		end,
		Settles = none,
		SendState = function() end,
		Step = function() end,
		Sink = function() end,
		Stop = function()
			isOther = false
		end,
	})
end
-- A flat floor everywhere, with no grid.
for _, name in { "Meteor", "Crusher" } do
	H.Rewrite[`{SERVICES}EventsService/Kinds/{name}`] = function(source: string): string
		local floors, goods
		source, floors =
			string.gsub(source, "(local function floorNear%b()[^\n]*\n)", "%1	do return vector.create(x, 0, z) end\n")
		source, goods = string.gsub(source, "(local function isGoodFloor%b()[^\n]*\n)", "%1	do return true end\n")
		assert(floors == 1 and goods == 1, `{name}'s floor is looked for another way`)
		return source
	end
end

local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
ArenaCore.FlatY = 0
local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local jecs = H.require("ReplicatedStorage/Packages/jecs")
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local EnemiesService = H.require(SERVICES .. "EnemiesService")
EnemiesCore.HasModel = function()
	return true
end
EnemiesCore.AimShape = function()
	return vector.create(3, 2, 6)
end
EnemiesCore.ViewSphere = EnemiesCore.AimShape

local bossAt: number? = nil
local BossIntro = { OnArriving = signal() }
function BossIntro.Arrive(dataId: number, healthScale: number?, damageScale: number?)
	local _, entity = EnemiesService.Spawn(dataId, vector.create(0, 0, 60), healthScale, damageScale, 1)
	bossAt = TimeCore.GameClock
	return entity
end
H.Stub(SERVICES .. "BossIntroService", BossIntro)

local RoundService = H.require(SERVICES .. "RoundService")
local EventsService = H.require(SERVICES .. "EventsService")
local drillTune = H.require("ReplicatedStorage/Shared/Utils/drillTune")

local completed = 0
EventsService.OnEventCompleted:Connect(function()
	completed += 1
end)

-- ============================== A run ==============================

local STEP = 1 / 20
local nextUserId = 0
local function join()
	nextUserId += 1
	local player: any = { Name = `player{nextUserId}`, UserId = nextUserId, Parent = H.Env }
	player.Entity = World:entity()
	World:set(player.Entity, Components.Player, player)
	profiles[player] =
		{ Records = {}, Settings = { IsAutoSkip = false }, Entitlements = {}, Level = 1, Xp = 0, Gems = 0 }
	local body = World:entity()
	World:add(body, jecs.pair(jecs.ChildOf, player.Entity))
	World:add(body, Tags.Character)
	World:add(body, Tags.Alive)
	World:set(body, Components.HumanoidRootPart, { Position = vector.create(6 * #players, 3, 0) })
	World:set(body, Components.InstanceId, nextUserId)
	World:set(body, Components.CurrentHealth, 100)
	World:set(body, Components.MaxHealth, 100)
	player.Body = body
	table.insert(players, player)
end

local function frame()
	clock += STEP
	H.step(STEP)
	for _, run in table.clone(deferred) do
		run()
	end
	table.clear(deferred)
end

local function isMonster(data: any): boolean
	return not data.IsProp and not data.IsBoss
end

-- A monster of nobody's wave (a mission's), left alone; and every other one killed.
local spared: any = nil
local function spare()
	local _, entity = EnemiesService.Spawn(EEnemiesIds.Basic, vector.create(30, 0, 0), 1, 1, 1)
	spared = entity
end

local function killAll()
	local list = {}
	for entity, data in EnemyWorld:query(Components.Data) do
		if isMonster(data) and entity ~= spared then table.insert(list, entity) end
	end
	for _, entity in list do
		EnemiesService.Kill(players[1].Body, entity, 1)
	end
end

local function begin(playerCount: number)
	RoundService.Stop()
	EnemiesService.ClearAll()
	while players[1] do
		local player = table.remove(players)
		RoundService.OnPlayerDisconnected(player)
		World:delete(player.Body)
		World:delete(player.Entity)
	end
	frame()
	for _ = 1, playerCount do
		join()
	end
	table.clear(sent)
	table.clear(gold)
	table.clear(gems)
	ward, bossAt, spared, completed, isOther = nil, nil, nil, 0, false
	RoundService.MapName = "Baseplate"
	RoundService.Difficulty = "Normal"
	-- On the wave before a boss's own, which opens with the event still on.
	RoundService.JumpTo(RoundCore.BOSS_EVERY - 1)
	for _ = 1, 400 do
		frame()
		if RoundService.State == RoundService.ERoundState.Fighting then break end
	end
	check(not RoundService.IsBossTime(), "the boss is due as the wave opens")
end

-- Plays, every monster but `spared` killed as it comes, until `isOver` or `seconds` are gone: how long it took.
local function play(seconds: number, isOver: () -> boolean): number
	local from = TimeCore.GameClock
	while TimeCore.GameClock - from < seconds do
		killAll()
		frame()
		if isOver() then break end
	end
	return TimeCore.GameClock - from
end

local function isEventOver(): boolean
	return not EventsService.IsBusy()
end
local function paid(): (number, number)
	return gold[players[1]] or 0, gems[players[1]] or 0
end

for _, squad in { 1, 4 } do
	-- What the drill pays waited out: a monster always left alive, never at it.
	where = `the drill, {squad} in the run, a monster left alive`
	begin(squad)
	check(EventsService.Start("Drill"), "it does not come")
	spare()
	local waited = play(120, isEventOver)
	local fullGold, fullGems = paid()
	check(RoundService.IsBossTime(), "the boss's way is not full")
	check(waited > 30, `it is over in {waited} s with a monster standing`)
	check(count("Events.DrillVein") == 4 and last("Events.DrillEnded")[1] == 0, "it does not finish")

	where = `the drill, {squad} in the run, every monster dead`
	begin(squad)
	check(EventsService.Start("Drill"), "it does not come")
	local dugAt: number? = nil
	local took = play(120, function()
		if not dugAt and count("Events.DrillEnded") > 0 then dugAt = TimeCore.GameClock end
		return bossAt ~= nil
	end)
	check(bossAt ~= nil, "the boss never comes")
	check(took < 25, `the boss is waited for {took} s`)
	check(count("Events.DrillVein") == 4, `{count("Events.DrillVein")} veins are struck`)
	check(last("Events.DrillEnded")[1] == 0, "it does not end as done")
	local hurriedGold, hurriedGems = paid()
	check(
		hurriedGold == fullGold and hurriedGems == fullGems,
		`it pays {hurriedGold} and {hurriedGems}, not {fullGold} and {fullGems}`
	)
	check(completed == squad, `{completed} of {squad} completed it`)
	check(count("Events.DrillFalling") == 1, "another comes at once")
	print(
		`  drill, {squad}: waited out {string.format("%.1f", waited)} s; hurried, the boss is in after {string.format(
			"%.1f",
			took
		)} s; {hurriedGold} Gold and {hurriedGems} Gems each either way`
	)

	-- Once it races no bite stops it.
	where = `the drill, {squad} in the run, bitten as it races`
	begin(squad)
	EventsService.Start("Drill")
	play(120, function()
		local told = last("Events.DrillProgress")
		return told ~= nil and told[2] >= 0.99 / drillTune.RUSH_SECONDS
	end)
	check(ward and ward.Bite(nil, 1e9) == 0, "a bite counts")
	play(20, isEventOver)
	check(last("Events.DrillEnded")[1] == 0, "it is lost after all")
end

where = "the drill, the boss not due"
begin(1)
EventsService.Start("Drill")
local before = 0
for _ = 1, 100 do
	frame()
end
play(30, function()
	local told = last("Events.DrillProgress")
	if told then before = math.max(before, told[2]) end
	return RoundService.IsBossTime()
end)
check(before < 0.99 / drillTune.RUSH_SECONDS, "it races before its boss is due")

where = "an event that asks something of the player"
begin(1)
EventsService.Start("Totem")
RoundService.HoldBossArrival(true)
play(60, function()
	return bossAt ~= nil
end)
check(bossAt == nil and EventsService.IsBusy(), "it is handed over")

where = "the crusher"
begin(1)
check(EventsService.Start("Crusher"), "it does not come")
local crushed = play(120, function()
	return bossAt ~= nil
end)
check(bossAt ~= nil and crushed < 20, `the boss is waited for {crushed} s`)
check(last("Events.CrusherEnded")[1] == 0, "it does not end as done")
print(`  crusher: the boss is in after {string.format("%.1f", crushed)} s`)

where = "the shower"
begin(1)
check(EventsService.Start("Meteor"), "it does not come")
local crystals, mined = 0, 0
play(120, function()
	-- Each crystal mined 3 s after it is up.
	for entity, data in EnemyWorld:query(Components.Data) do
		if data.Id ~= EEnemiesIds.MeteorCrystal then continue end
		crystals = math.max(crystals, 1)
		if EnemyWorld:get(entity, Components.CurrentHealth) > 0 and count("Events.MeteorCrystal") > mined then
			mined += 1
			EnemiesService.Kill(players[1].Body, entity, 1)
			break
		end
	end
	return isEventOver()
end)
check(count("Events.MeteorCrystal") == last("Events.MeteorStarted")[3], "a crystal of it never came")
check(last("Events.MeteorEnded")[1] == 0, "it does not end as done")
local fired = count("Events.MeteorFalling")
print(
	`  shower: {fired} of {last("Events.MeteorStarted")[2]} meteors fell, all {count("Events.MeteorCrystal")} crystals came`
)

print(if failed == 0 then `all {checks} checks passed` else `{failed} of {checks} checks FAILED`)
if failed > 0 then process.exit(1) end
