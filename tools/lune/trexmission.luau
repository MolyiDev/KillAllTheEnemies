-- Defeat the T-Rex (MissionsService and Kinds/TRex) and which boss comes next, on the real RoundService, EnemiesService and
-- clock, with BossService's ambush, the events and the pods stood in for: three ambushes at any pace of play, solo and
-- four, him shot, ignored, half shot; the boss's way filling while he is out; a run cleared under him; and the mission
-- done by his death alone. No run may hang, and nothing may be out together with him. Then how long a piece takes the
-- average player on the free guns. Run after changing the kind, MissionsService, RoundCore.GetBoss or a mission's Bosses:
--   lune run tools/lune/trexmission.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
H.Seed = 7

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
local heard: { [string]: any } = {}
local function network()
	local function side(isServer: boolean)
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
						return {
							FireAll = out,
							Fire = to,
							FireList = to,
							On = function(fn)
								if not isServer then heard[`{domain}.{name}`] = fn end
							end,
						}
					end,
				})
				rawset(domains, domain, events)
				return events
			end,
		})
	end
	return { Server = side(true), Client = side(false) }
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
for _, name in { "AOIService", "CharacterService", "EnemyMovementService", "EnemyAttacksService" } do
	H.Stub(SERVICES .. name, quiet())
end
H.Stub(SERVICES .. "NavService", { CharacterFields = {}, INF = 4294967295 })
local feats = 0
H.Stub(SERVICES .. "FeatsService", {
	Count = function()
		feats += 1
	end,
})
local gold: { [any]: number } = {}
H.Stub(SERVICES .. "EconomyService", {
	AddGold = function(player, amount, source)
		if source == "Event" then gold[player] = (gold[player] or 0) + amount end
	end,
	AddGameplayGems = function(_, gems)
		return gems
	end,
})
H.Stub(UTILS .. "unsavedRun", { IsOn = false })
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end })
-- Both of the T-Rex's missions are switched on here whatever the game says, so the rules are checked while one is held
-- back too.
for _, name in { "TRex", "Bravo" } do
	H.Rewrite[`ReplicatedStorage/Data/Missions/{name}`] = function(source: string): string
		return (string.gsub(source, "Enabled = false", "Enabled = true"))
	end
end
local function none(): number
	return 0
end
H.Stub(UTILS .. "passives", { Get = none })
H.Stub(UTILS .. "upgradeStats", { Get = none })
H.Stub(UTILS .. "roofSites", quiet())
H.Stub(UTILS .. "navFoot", {
	IsOpen = function()
		return true
	end,
})
-- The crystals' goal, done when a case says so.
local isGoalDone = false
for _, name in { "Crystals", "Drill" } do
	H.Stub(
		`{SERVICES}MissionsService/Kinds/{name}`,
		quiet({
			Name = name,
			Done = none,
			IsOn = function()
				return false
			end,
			IsWon = function()
				return isGoalDone
			end,
		})
	)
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
local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
-- As the live game is without the giants past wave 20, for the index's bosses too.
MapsCore.HasDeep = function()
	return false
end
local BossesCore = H.require("ReplicatedStorage/Shared/Core/BossesCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
-- The mission's own bosses, wave after wave: with the ground after wave 20 on, its giants take over from the second.
H.require("ReplicatedStorage/Shared/Core/DeepCore").Forced = false
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local EnemiesService = H.require(SERVICES .. "EnemiesService")

-- Whose model is not in the place.
local missing: { [number]: boolean } = {}
EnemiesCore.HasModel = function(data)
	return not missing[data.Id]
end
EnemiesCore.AimShape = function()
	return vector.create(3, 2, 6)
end
EnemiesCore.ViewSphere = EnemiesCore.AimShape

-- The boss's arrival, with no scene.
local arrivals: { { Id: number, State: number } } = {}
local BossIntro = { OnArriving = signal() }
function BossIntro.Arrive(dataId: number, healthScale: number?, damageScale: number?)
	local _, entity = EnemiesService.Spawn(dataId, vector.create(0, 0, 60), healthScale, damageScale, 1)
	if not entity then return nil end
	BossIntro.OnArriving:Fire(entity, DataCore.Enemies.ById[dataId])
	table.insert(arrivals, { Id = dataId, State = EnemiesService.GetState(entity) })
	return entity
end
H.Stub(SERVICES .. "BossIntroService", BossIntro)

-- The ambush as BossService gives it (Server/Utils/crystalRex): coming up and going under he takes nothing.
local RISE, UNDER = 1.2, 2.4
local rex: any = nil
local visits: { any } = {}
local BossService = {}
function BossService.BeginAmbush(options)
	local _, entity = EnemiesService.Spawn(EEnemiesIds.CrystalTRex, options.At, 1, options.DamageScale, 1)
	if not entity then return nil end
	EnemyWorld:add(entity, Tags.Ambush)
	EnemyWorld:set(entity, Components.MaxHealth, options.MaxHealth)
	EnemyWorld:set(entity, Components.CurrentHealth, options.Health)
	rex = { Entity = entity, Options = options, UpAt = TimeCore.GameClock + RISE, GoneAt = nil }
	return entity
end
local function goUnder(isCracked: boolean)
	local options = rex.Options
	rex.GoneAt = TimeCore.GameClock + UNDER
	local health = EnemyWorld:get(rex.Entity, Components.CurrentHealth)
	options.OnEnded(isCracked, if isCracked then 0 else health, EnemiesService.AmbushDamage(rex.Entity))
end
function BossService.EndAmbush(entity)
	if rex and rex.Entity == entity and not rex.GoneAt then goUnder(false) end
end
local function stepRex()
	if not rex then return end
	if not EnemyWorld:contains(rex.Entity) then
		rex = nil
		return
	end
	local now = TimeCore.GameClock
	if rex.GoneAt then
		if now >= rex.GoneAt then
			EnemiesService.Remove(rex.Entity, true)
			rex = nil
		end
		return
	end
	if EnemyWorld:get(rex.Entity, Components.CurrentHealth) <= 1 then
		goUnder(true)
	elseif now >= rex.UpAt + rex.Options.Seconds then
		goUnder(false)
	end
end
H.Stub(SERVICES .. "BossService", BossService)

-- The events: one runs, or the pod is out, between these game clocks, unless the mission holds them off.
local eventEvery, eventSeconds = 0, 0
local eventUntil, nextEventAt = 0, 0
local isHeldOff, isEventOn = false, false
H.Stub(SERVICES .. "EventsService", {
	KeepOut = function() end,
	IsBusy = function()
		return isEventOn
	end,
	HoldForMission = function(isHeld)
		isHeldOff = isHeld
	end,
})

-- Rescue Bravo is bravomission.luau's to check, on the dig's own floor.
H.Stub(SERVICES .. "MissionsService/Kinds/Bravo", { Name = "Bravo" })

local RoundService = H.require(SERVICES .. "RoundService")
local MissionsService = H.require(SERVICES .. "MissionsService")

local MISSION = nil
for _, data in DataCore.Missions.Every do
	if data.Name == "TRex" then MISSION = data end
end
assert(MISSION, "no mission named TRex")

-- ============================== Switched off live ==============================

where = "the mission switched off live"
local SwitchesCore = H.require("ReplicatedStorage/GlobalShared/Core/SwitchesCore")
local OFF = { Missions = { TRex = true } }
MissionsService.Choose("TRex")
check(MissionsService.ChosenName() == "TRex", "it is not chosen while on")
SwitchesCore.Set(OFF)
MissionsService.DropIfOff()
check(MissionsService.ChosenName() == nil, "off by the time the switches come, it is still played")
MissionsService.Choose("TRex")
check(MissionsService.ChosenName() == nil, "a later arrival of the party brings it back")
MissionsService.Choose("TRex", true)
check(MissionsService.ChosenName() == "TRex", "the console cannot test it while it is off")
SwitchesCore.Set({})
MissionsService.Choose(nil)

-- ============================== Which boss comes ==============================

local ALL = DataCore.Enemies.ById
local function order(mission: any, map: string?, isReady: any): string
	local names = {}
	for number = 1, 4 do
		local boss = RoundCore.GetBoss(number, map or "FossilDig", ALL, isReady, mission)
		table.insert(names, if boss then boss.ModelName else "none")
	end
	return table.concat(names, " ")
end
where = "the order of bosses"
check(order(nil) == "BrokenTRex BrokenTRex BrokenTRex BrokenTRex", "the dig alone: the wreck each time")
check(order(MISSION) == "CrystalTRex CrystalTRex CrystalTRex CrystalTRex", "mission 4: he comes each time")
local Q, B, C = EEnemiesIds.SpiderQueen, EEnemiesIds.BrokenTRex, EEnemiesIds.CrystalTRex
check(
	order({ Bosses = { C, Q, B } }) == "CrystalTRex SpiderQueen BrokenTRex CrystalTRex",
	"a mission's bosses take turns in their order"
)
check(order({}, "SpiderCave") == "SpiderQueen SpiderQueen SpiderQueen SpiderQueen", "a mission with none: its map's")
local function noCrystal(data: any): boolean
	return data.Id ~= C
end
check(
	order(MISSION, nil, noCrystal) == "BrokenTRex BrokenTRex BrokenTRex BrokenTRex",
	"none of the mission's can come: its map's"
)
check(order(MISSION, nil, function()
	return false
end) == "none none none none", "none at all: no boss, and no error")

-- ============================== What his versions count as ==============================

where = "his versions, both missions on"
local IndexCore = H.require("ReplicatedStorage/GlobalShared/Core/IndexCore")
local OrdersCore = H.require("ReplicatedStorage/GlobalShared/Core/OrdersCore")
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local pages = {}
for _, entry in IndexCore.ByName.Bosses.Entries do
	table.insert(pages, entry.Name)
end
table.sort(pages)
check(
	table.concat(pages, ", ") == "Broken T-Rex, Crystal T-Rex, Red Queen, Skeleton T-Rex, Spider Queen",
	`the index's bosses are {table.concat(pages, ", ")}`
)
local fresh: any = { Equipment = table.clone(EquipmentCore.EMPTY) }
for _, id in { EEnemiesIds.TRex, B, C } do
	check(IndexCore.IsBossPlayed(id), `{id} is played by no mission`)
	check(OrdersCore.Counts(OrdersCore.ByName.ChampionsFall, "Bosses", id), `{id} counts for no order of his`)
	local own = EquipmentCore.VersionDropsOf(id)
	check(#EquipmentCore.DropsOf(id) == 3 + #own, `{id} drops {#EquipmentCore.DropsOf(id)} of his pieces`)
	check((#own == 1) == (id == C), `{id} gives {#own} pieces of his own`)
	check(EquipmentCore.SureIn(fresh, id) == 1, `{id} promises nothing on a first kill`)
end
check(not OrdersCore.Counts(OrdersCore.ByName.ChampionsFall, "Bosses", Q), "the Queen counts as him")
check(
	table.find(IndexCore.ByName.Bosses.Achievements, "Extinct"),
	"EXTINCT is not asked for with the Crystal one played"
)
check(
	table.find(IndexCore.ByName.Bosses.Achievements, "BoneToPick"),
	"BONE TO PICK is not asked for with the Broken one played"
)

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

-- What a run saw: each ambush (its piece, wave, health as he came and left, whether it cracked) and what went wrong.
local restEndsAt: number? = nil
local doneAt: number? = nil
local slainAt: number? = nil
RoundService.OnRestStarted:Connect(function()
	restEndsAt = TimeCore.GameClock + 8
end)
MissionsService.OnMissionDone:Connect(function()
	doneAt = TimeCore.GameClock
end)
EnemiesService.OnEnemyRemoving:Connect(function(entity, isKilled)
	if not isKilled or EnemyWorld:has(entity, Tags.Ambush) then return end
	local data = EnemyWorld:get(entity, Components.Data)
	if data.Id == C then slainAt = TimeCore.GameClock end
end)

type TPlay = {
	-- Wave bodies killed a second, by the whole squad; what each player's fire takes off him a second in an ambush, as a
	-- share of the piece; and off the boss, as a share of his health.
	Kills: number,
	Shoots: number,
	Boss: number,
	AutoSkip: boolean?,
	Players: number,
	EventEvery: number?,
	EventSeconds: number?,
	Difficulty: string?,
}

local killAccumulator = 0
local lastVisit: any = nil
local function reset(play: TPlay)
	RoundService.Stop()
	EnemiesService.ClearAll()
	while players[1] do
		local player = table.remove(players)
		RoundService.OnPlayerDisconnected(player)
		World:delete(player.Body)
		World:delete(player.Entity)
	end
	H.step(STEP)
	for _ = 1, play.Players do
		join()
		profiles[players[#players]].Settings.IsAutoSkip = play.AutoSkip == true
	end
	table.clear(sent)
	table.clear(arrivals)
	table.clear(visits)
	table.clear(gold)
	rex, lastVisit = nil, nil
	restEndsAt, doneAt, slainAt = nil, nil, nil
	feats = 0
	killAccumulator = 0
	eventEvery, eventSeconds = play.EventEvery or 0, play.EventSeconds or 0
	eventUntil, isEventOn = 0, false
	nextEventAt = TimeCore.GameClock + 40
	RoundService.MapName = "FossilDig"
	RoundService.Difficulty = play.Difficulty or "Normal"
end

-- The server's first run is told as its mission is chosen, before it begins.
local isToldAhead = true
-- A run begun with the mission, as the lobby's token brings it.
local function begin()
	table.clear(sent)
	MissionsService.Choose("TRex")
	if isToldAhead then
		local state = last("Missions.State")
		check(state and state[1] == MISSION.Id and state[3] == 0 and not state[4], "nobody is told what was chosen")
	end
	RoundService.Begin()
	local told, counted = 0, 0
	for index, message in sent do
		if message.Name == "Missions.State" and message.Args[1] == MISSION.Id then told = index end
		if message.Name == "Rounds.Preparing" and counted == 0 then counted = index end
	end
	if isToldAhead then
		isToldAhead = false
		check(counted > 0 and last("Missions.State")[1] == MISSION.Id, "a run begins without its mission")
		return
	end
	check(told > 0 and told < counted, "the mission is not told before the first countdown")
end

local function stepEvents()
	local now = TimeCore.GameClock
	if eventEvery == 0 then return end
	if isEventOn then
		if now >= eventUntil then
			isEventOn = false
			nextEventAt = now + eventEvery
			RoundService.HoldBossArrival(false)
		end
		return
	end
	if now < nextEventAt or isHeldOff or RoundService.IsBossTime() or RoundService.IsRestTime() then return end
	isEventOn = true
	eventUntil = now + eventSeconds
	RoundService.HoldBossArrival(true)
end

local function bossUp(): any
	for entity in EnemyWorld:query(Components.Data):with(Tags.Boss) do
		if not EnemyWorld:has(entity, Tags.Ambush) then return entity end
	end
	return nil
end

local function frame(play: TPlay)
	clock += STEP
	H.step(STEP)
	stepRex()
	stepEvents()
	for _, run in table.clone(deferred) do
		run()
	end
	table.clear(deferred)

	if restEndsAt and TimeCore.GameClock >= restEndsAt then
		restEndsAt = nil
		RoundService.EndRest()
	end

	-- The squad's fire: on him while he is out (each their own share), on the boss, and on the wave.
	local boss = bossUp()
	if rex then
		if lastVisit == nil or lastVisit.Rex ~= rex then
			lastVisit = {
				Rex = rex,
				Piece = rex.Options.Piece,
				Wave = RoundService.Round,
				From = rex.Options.Health / rex.Options.MaxHealth,
				MaxHealth = rex.Options.MaxHealth,
				State = rex.Options.State,
				At = rex.Options.At,
			}
			table.insert(visits, lastVisit)
		end
		check(not boss, "he is out in an ambush with a boss up")
		check(not isEventOn, "he is out with an event on")
		check(isHeldOff, "nothing is held off while he is out")
		if not rex.GoneAt and TimeCore.GameClock >= rex.UpAt then
			for _, player in players do
				local share = play.Shoots * STEP * rex.Options.MaxHealth
				if share > 0 and EnemyWorld:contains(rex.Entity) then
					EnemiesService.Damage(player.Body, rex.Entity, share)
				end
			end
		end
	elseif boss and play.Boss > 0 then
		local most = EnemyWorld:get(boss, Components.MaxHealth)
		EnemiesService.Damage(players[1].Body, boss, play.Boss * STEP * most)
	end

	killAccumulator += play.Kills * STEP
	if killAccumulator < 1 then return end
	local wanted = math.floor(killAccumulator)
	killAccumulator -= wanted
	local list = {}
	for entity, data in EnemyWorld:query(Components.Data) do
		if #list >= wanted then break end
		if not data.IsBoss then table.insert(list, entity) end
	end
	for _, entity in list do
		EnemiesService.Kill(players[1].Body, entity, 1)
	end
end

-- Plays until `isOver` or `seconds` have gone. Returns whether it was over.
local function playUntil(play: TPlay, seconds: number, isOver: () -> boolean): boolean
	for _ = 1, math.ceil(seconds / STEP) do
		frame(play)
		if isOver() then return true end
	end
	return false
end

local function crackedOf(state: number): number
	local count = 0
	for piece = 1, #BossesCore.ARMOR do
		if BossesCore.ArmorOf(state, piece) == BossesCore.ARMOR_CRACKED then
			count += 1
		end
	end
	return count
end

-- What holds in every run whatever was done in it.
local function judge(play: TPlay)
	local cracked = 0
	local lastWave = -1
	for index, visit in visits do
		check(visit.Piece == cracked + 1, `ambush {index} is for piece {visit.Piece} with {cracked} cracked`)
		check(crackedOf(visit.State) == cracked, `ambush {index} comes wearing the wrong armor`)
		check(visit.Wave > lastWave, `ambush {index} comes on the wave of the one before ({visit.Wave})`)
		check(visit.Wave >= MISSION.StageRounds[visit.Piece], `ambush {index} comes early, on wave {visit.Wave}`)
		for _, player in players do
			local root = World:get(player.Body, Components.HumanoidRootPart)
			local away = root.Position - visit.At
			check(math.sqrt(away.x ^ 2 + away.z ^ 2) >= 24, `ambush {index} bursts out under a player`)
		end
		lastWave = visit.Wave
		local after = visits[index + 1]
		if after and after.Piece == visit.Piece then
			check(after.From <= visit.From, "a piece he came back with grew whole again")
		elseif after then
			cracked += 1
			check(after.From == 1, "the next piece comes hurt already")
		end
	end
	check(arrivals[1] ~= nil and arrivals[1].Id == C, "the first boss is not the Crystal T-Rex")
end

local PACES: { { Name: string, Play: TPlay } } = {
	{ Name = "solo, average", Play = { Kills = 2.2, Shoots = 0.1, Boss = 0.005, Players = 1 } },
	{
		Name = "solo, average, with events",
		Play = { Kills = 2.2, Shoots = 0.1, Boss = 0.005, Players = 1, EventEvery = 45, EventSeconds = 35 },
	},
	{ Name = "solo, fast, auto-skip", Play = { Kills = 14, Shoots = 0.3, Boss = 0.02, Players = 1, AutoSkip = true } },
	{
		Name = "solo, very fast, auto-skip",
		Play = { Kills = 60, Shoots = 1, Boss = 0.05, Players = 1, AutoSkip = true },
	},
	{ Name = "solo, slow", Play = { Kills = 0.7, Shoots = 0.03, Boss = 0.004, Players = 1 } },
	{ Name = "solo, ignores him", Play = { Kills = 2.2, Shoots = 0, Boss = 0.005, Players = 1 } },
	{
		Name = "solo, ignores him, events without end",
		Play = { Kills = 2.2, Shoots = 0, Boss = 0.005, Players = 1, EventEvery = 5, EventSeconds = 60 },
	},
	{ Name = "solo, hardly kills the wave", Play = { Kills = 0.5, Shoots = 0.1, Boss = 0.005, Players = 1 } },
	{ Name = "four, average", Play = { Kills = 9, Shoots = 0.03, Boss = 0.007, Players = 4 } },
	{
		Name = "four, fast, auto-skip, events",
		Play = {
			Kills = 60,
			Shoots = 0.1,
			Boss = 0.03,
			Players = 4,
			AutoSkip = true,
			EventEvery = 45,
			EventSeconds = 25,
		},
	},
	{ Name = "four, ignore him", Play = { Kills = 9, Shoots = 0, Boss = 0.007, Players = 4 } },
}

print("run                                      ambushes (piece@wave)                              boss wears  done")
for _, one in PACES do
	where = one.Name
	local play = one.Play
	reset(play)
	begin()
	local isDone = playUntil(play, 3600, function()
		return doneAt ~= nil
	end)
	check(isDone, "the mission hangs")
	judge(play)
	check(
		slainAt ~= nil and doneAt ~= nil and doneAt - slainAt <= 2 * STEP + 1e-6,
		"done before or long after his fall"
	)
	check(not MissionsService.IsUndone(), "still undone once he has fallen")
	local gems = MissionsService.Prize()
	check(gems == MISSION.Gems, `the prize is {gems}`)
	check(feats == play.Players, `the feat counted {feats} times`)
	check(RoundService.IsRestTime(), "no rest is owed after him")
	local state = last("Missions.State")
	check(state and state[1] == MISSION.Id and state[4] == true, "nobody was told it is done")
	local wears = if arrivals[1] then crackedOf(arrivals[1].State) else -1
	local shown = {}
	for _, visit in visits do
		table.insert(shown, `{visit.Piece}@{visit.Wave}`)
	end
	if play.Shoots == 0 then check(wears == 0, "he wears cracks nobody made") end
	if play.Shoots >= 0.1 and play.Kills > 0 and not play.AutoSkip then
		check(wears == 3, "he was not cracked whole")
	end
	print(
		string.format("%-40s %-50s %d of 3      wave %d", one.Name, table.concat(shown, " "), wears, RoundService.Round)
	)

	-- And on: him each time, his armor whole again.
	local before = #arrivals
	play.Kills = math.max(play.Kills, 60)
	play.Boss = 0.05
	check(
		playUntil(play, 3600, function()
			return #arrivals >= before + 2
		end),
		"no boss after him"
	)
	for index = before + 1, #arrivals do
		check(arrivals[index].Id == C, "a boss after him is not him again")
		check(arrivals[index].State == BossesCore.ARMOR_WHOLE, "he comes back in broken armor")
	end
	check(#visits == #shown, "he ambushes the squad after he has died")
end

-- ============================== Cut in the middle ==============================

local function toFirstVisit(play: TPlay)
	reset(play)
	begin()
	check(
		playUntil(play, 1200, function()
			return rex ~= nil and TimeCore.GameClock > rex.UpAt + 3
		end),
		"he never came"
	)
end

where = "the boss's way fills while he is out"
local SHOT: TPlay = { Kills = 2, Shoots = 0.05, Boss = 0.02, Players = 1 }
toFirstVisit(SHOT)
RoundService.HoldBossArrival(false)
local flood: TPlay = { Kills = 0, Shoots = 0.05, Boss = 0.02, Players = 1 }
-- Everything the way asks for falls at once.
local wasOut = false
for _ = 1, 2000 do
	if RoundService.IsBossTime() then break end
	wasOut = rex ~= nil and not rex.GoneAt
	local boss = nil
	for entity, data in EnemyWorld:query(Components.Data) do
		if not data.IsBoss then
			boss = entity
			break
		end
	end
	if boss then
		EnemiesService.Kill(players[1].Body, boss, 1)
	else
		RoundService.StartNext()
		H.step(STEP)
		clock += STEP
	end
end
check(RoundService.IsBossTime(), "the way never filled")
check(wasOut, "he was gone before the boss's time")
frame(flood)
frame(flood)
check(rex == nil or rex.GoneAt ~= nil, "he stays out in the boss's time")
check(
	playUntil(flood, 30, function()
		return bossUp() ~= nil
	end),
	"the boss never came after he went under"
)
check(rex == nil, "his ambush's body is still there as the boss comes")
check(arrivals[1] and arrivals[1].Id == C and crackedOf(arrivals[1].State) == 0, "he comes as the boss, whole")

where = "the boss is taken away, not killed"
local up = bossUp()
EnemiesService.Remove(up, true)
frame(flood)
check(MissionsService.IsUndone(), "the mission is done by a boss nobody killed")
check(RoundService.NextBoss().Id == C, "he does not come again")

where = "a wave jumped to while he is out"
toFirstVisit(SHOT)
local leftShare = EnemyWorld:get(rex.Entity, Components.CurrentHealth) / rex.Options.MaxHealth
EnemiesService.ClearAll()
RoundService.JumpTo(30)
frame(SHOT)
frame(SHOT)
check(not isHeldOff, "the events are still held off")
check(RoundService.NextBoss().Id == C, "past wave 20 he is no longer the next boss")
local seen = #visits
check(
	playUntil(SHOT, 600, function()
		return #visits > seen
	end),
	"he never comes back"
)
if visits[seen + 1] then
	check(math.abs(visits[seen + 1].From - leftShare) < 0.02, "he comes back healed")
	check(visits[seen + 1].Piece == 1, "he comes back for another piece")
end

where = "a new run while he is out"
toFirstVisit(SHOT)
RoundService.Stop()
EnemiesService.ClearAll()
frame(SHOT)
check(not isHeldOff, "the events are still held off")
check(last("Missions.State")[1] == 0, "the mission outlives its run")
begin()
check(last("Missions.State")[2] == 0, "a new run starts with armor cracked")

where = "the console"
toFirstVisit({ Kills = 2, Shoots = 0, Boss = 0.01, Players = 2 })
check(MissionsService.CrackArmor() ~= nil, "mission crack finds nothing")
frame(SHOT)
frame(SHOT)
check(last("Missions.State")[2] == 1, "mission crack cracks nothing")
check(next(gold) == nil, "mission crack pays")
playUntil({ Kills = 0, Shoots = 0, Boss = 0, Players = 2 }, 5, function()
	return rex == nil
end)
frame(SHOT)
MissionsService.Next()
check(
	playUntil({ Kills = 2, Shoots = 0, Boss = 0, Players = 2 }, 60, function()
		return rex ~= nil and rex.Options.Piece == 2
	end),
	"mission next does not bring him"
)

-- A goal is not his fall: the pods come after a boss and after nothing else.
local function beginCrystals()
	RoundService.Stop()
	EnemiesService.ClearAll()
	isGoalDone = false
	reset({ Kills = 3, Shoots = 0, Boss = 0.05, Players = 1 })
	MissionsService.Choose("Crystals")
	RoundService.Begin()
end
local CALM: TPlay = { Kills = 3, Shoots = 0, Boss = 0.05, Players = 1 }

where = "a goal done before its boss"
beginCrystals()
playUntil(CALM, 40, function()
	return RoundService.Round >= 2
end)
check(RoundService.BossesBeaten() == 0, "a boss has gone by wave 2")
isGoalDone = true
frame(CALM)
frame(CALM)
check(not MissionsService.IsUndone(), "the goal done is not told")
check(not RoundService.IsRestTime(), "the pods come before its boss")
check(
	playUntil(CALM, 1500, function()
		check(not RoundService.IsRestTime() or RoundService.BossesBeaten() > 0, "the pods come before its boss, later")
		return RoundService.BossesBeaten() > 0
	end),
	"its boss never fell"
)
check(RoundService.IsRestTime(), "no pods come with its boss's fall")

where = "a goal done after its boss"
beginCrystals()
check(
	playUntil(CALM, 1500, function()
		return RoundService.BossesBeaten() > 0
	end),
	"its boss never fell"
)
check(MissionsService.IsUndone() and RoundService.IsRestTime(), "his rest does not come with the goal undone")
playUntil(CALM, 120, function()
	return RoundService.State == RoundService.ERoundState.Resting
end)
RoundService.EndRest()
frame(CALM)
check(not RoundService.IsRestTime(), "his rest does not end")
isGoalDone = true
frame(CALM)
frame(CALM)
check(not MissionsService.IsUndone(), "the goal done after him is not told")
local beaten = RoundService.BossesBeaten()
check(
	playUntil(CALM, 3000, function()
		local hasFallen = RoundService.BossesBeaten() > beaten
		check(hasFallen or not RoundService.IsRestTime(), "a goal done after him brings pods of its own")
		return hasFallen
	end),
	"the next boss never fell"
)
check(RoundService.IsRestTime(), "no pods come with the next boss's fall")
isGoalDone = false

where = "his Gold"
reset({ Kills = 2, Shoots = 0.06, Boss = 0.01, Players = 2 })
begin()
playUntil({ Kills = 2, Shoots = 0.06, Boss = 0.01, Players = 2 }, 1200, function()
	return next(gold) ~= nil
end)
local first, second = gold[players[1]] or 0, gold[players[2]] or 0
check(first > 0 and math.abs(first - second) <= 2, `an even fight pays {first} and {second}`)
local broken = last("Missions.CrystalBroken")
check(broken and broken[1] == 1 and broken[6] == 0, "the crack is told as a giant crystal's")

where = "his model is not in the place"
missing[C] = true
local plain: TPlay = { Kills = 20, Shoots = 0, Boss = 0.03, Players = 1, AutoSkip = true }
reset(plain)
begin()
check(
	playUntil(plain, 3600, function()
		return doneAt ~= nil
	end),
	"the mission hangs without him"
)
check(#visits == 0 and arrivals[1] and arrivals[1].Id == B, "the map's own did not come in his place")
missing[C] = nil

-- ============================== How long a piece takes ==============================

-- The damage a second of the average hand of cards on the free guns, off run.luau's event bodies (its health over its
-- seconds, 1 player, 2026-12-24), and the share of an ambush his body is shot (run.luau's BOSS_UPTIME).
local FIRE = { { 4, 152 }, { 9, 173 }, { 14, 405 } }
local UPTIME = 0.7
print("\na piece's health and the seconds the average solo player on the free guns takes to crack it (he stays 15)")
print("wave   Normal          Hard            Nightmare       Hell")
for _, row in FIRE do
	local wave, dps = row[1], row[2]
	local line = string.format("%-6d", wave)
	for _, difficulty in MapsCore.DIFFICULTIES do
		reset({ Kills = 0, Shoots = 0, Boss = 0, Players = 1, Difficulty = difficulty })
		RoundService.JumpTo(wave)
		MissionsService.Begin("TRex")
		where = `a piece on wave {wave}, {difficulty}`
		check(
			playUntil({ Kills = 0, Shoots = 0, Boss = 0, Players = 1 }, 60, function()
				return rex ~= nil
			end),
			"he never came"
		)
		if not rex then continue end
		local seconds = rex.Options.MaxHealth / (dps * UPTIME)
		if difficulty == "Normal" then check(seconds <= 15, `takes {seconds} s`) end
		line ..= string.format("%-16s", string.format("%d, %.1f s", rex.Options.MaxHealth, seconds))
	end
	print(line)
end

where = "switched off in the middle of a run"
MissionsService.Choose("TRex")
SwitchesCore.Set(OFF)
MissionsService.DropIfOff()
check(MissionsService.ChosenName() == "TRex", "a run that has begun loses its mission")
SwitchesCore.Set({})

print(`\n{checks - failed} of {checks} checks passed`)
if failed > 0 then process.exit(1) end
