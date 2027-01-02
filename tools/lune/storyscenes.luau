-- When the missions' story scenes play and what waits for them, on the real StoryScenesService, CutsceneService,
-- BossIntroService, RoundService, EnemiesService, PodService, RestService, MatchService and clock: a squad lands after its
-- opening, a boss with an entrance comes in it with nobody in his way, and one with an ending falls in it: the scene
-- first, then every reward once, whatever happens under it (the killer gone, everybody down, a skip, a restart, a nuke,
-- somebody joining); and Bravo's hug comes after his ending and before the rest's pods. Run after changing any of them:
--   lune run tools/lune/storyscenes.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./harness")(process.args[1])
local placesOf = require("../maps/places")
local stallOf = require("../maps/stall")

local checks, failed = 0, 0
local where = ""
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {where}: {what}`)
end

-- ============================== The engine, as far as it is asked ==============================

-- Frames on native vectors, as the engine's Vector3 is one.
local Frame = {}
local function frameOf(at: vector, x: vector, y: vector, z: vector)
	return setmetatable({ Position = at, XVector = x, YVector = y, ZVector = z }, Frame)
end
Frame.__index = function(self, key)
	if key == "LookVector" then return -rawget(self, "ZVector") end
	if key == "RightVector" then return rawget(self, "XVector") end
	if key == "X" or key == "Y" or key == "Z" then return (rawget(self, "Position") :: any)[key] end
	return Frame[key]
end
local function turned(f, v: vector): vector
	return f.XVector * v.x + f.YVector * v.y + f.ZVector * v.z
end
function Frame.PointToWorldSpace(f, v: vector): vector
	return f.Position + turned(f, v)
end
function Frame.PointToObjectSpace(f, v: vector): vector
	local d = v - f.Position
	return vector.create(vector.dot(d, f.XVector), vector.dot(d, f.YVector), vector.dot(d, f.ZVector))
end
function Frame.Inverse(f)
	local x, y, z = f.XVector, f.YVector, f.ZVector
	local turn =
		frameOf(vector.zero, vector.create(x.x, y.x, z.x), vector.create(x.y, y.y, z.y), vector.create(x.z, y.z, z.z))
	turn.Position = -turned(turn, f.Position)
	return turn
end
Frame.__mul = function(a, b)
	if type(b) == "vector" then return Frame.PointToWorldSpace(a, b) end
	return frameOf(
		Frame.PointToWorldSpace(a, b.Position),
		turned(a, b.XVector),
		turned(a, b.YVector),
		turned(a, b.ZVector)
	)
end
Frame.__add = function(a, v: vector)
	return frameOf(a.Position + v, a.XVector, a.YVector, a.ZVector)
end
local CFrame = {}
function CFrame.new(x, y, z, qx, qy, qz, qw)
	local at = if type(x) == "vector" then x else vector.create(x or 0, y or 0, z or 0)
	if not qw then return frameOf(at, vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1)) end
	return frameOf(
		at,
		vector.create(1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy + qz * qw), 2 * (qx * qz - qy * qw)),
		vector.create(2 * (qx * qy - qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz + qx * qw)),
		vector.create(2 * (qx * qz + qy * qw), 2 * (qy * qz - qx * qw), 1 - 2 * (qx * qx + qy * qy))
	)
end
CFrame.identity = CFrame.new()
-- Turns about Y alone are all that is asked for past a module's own constants.
function CFrame.Angles(_, ry: number)
	local c, s = math.cos(ry), math.sin(ry)
	return frameOf(vector.zero, vector.create(c, 0, -s), vector.create(0, 1, 0), vector.create(s, 0, c))
end
CFrame.fromEulerAnglesYXZ = CFrame.Angles
CFrame.fromOrientation = CFrame.Angles
CFrame.fromAxisAngle = function(_, a: number)
	return CFrame.Angles(0, a)
end
function CFrame.lookAt(from: vector, to: vector)
	local z = vector.normalize(from - to)
	local x = vector.normalize(vector.cross(vector.create(0, 1, 0), z))
	return frameOf(from, x, vector.cross(z, x), z)
end
function CFrame.lookAlong(at: vector, way: vector)
	return CFrame.lookAt(at, at + way)
end
H.Env.CFrame = CFrame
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
local warned: { string } = {}
H.Env.warn = function(...)
	table.insert(warned, table.concat({ ... }, " "))
end

-- A clock of its own: what is deferred runs at the end of the step, what is delayed at its time.
local clock = 0
local due: { { At: number, Run: () -> (), Thread: thread? } } = {}
local function at(seconds: number, run: () -> (), thread: thread?): any
	local entry = { At = clock + seconds, Run = run, Thread = thread }
	table.insert(due, entry)
	return entry
end
local function resume(thread: thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then error(debug.traceback(thread, tostring(err)), 0) end
end
H.Task = {
	spawn = function(fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		resume(thread, ...)
		return thread
	end,
	defer = function(fn, ...)
		local args = table.pack(...)
		return at(0, function()
			resume(coroutine.create(fn), table.unpack(args, 1, args.n))
		end)
	end,
	delay = function(seconds, fn, ...)
		local args = table.pack(...)
		return at(seconds, function()
			resume(coroutine.create(fn), table.unpack(args, 1, args.n))
		end)
	end,
	wait = function(seconds)
		local thread = coroutine.running()
		at(seconds or 0.03, function()
			resume(thread, seconds)
		end)
		return coroutine.yield()
	end,
	cancel = function(entry)
		local index = table.find(due, entry)
		if index then table.remove(due, index) end
	end,
}
H.Os = {
	clock = function()
		return clock
	end,
	time = os.time,
	date = os.date,
}
local function flush()
	local index = 1
	while due[index] do
		if due[index].At > clock + 1e-9 then
			index += 1
			continue
		end
		local entry = table.remove(due, index) :: any
		entry.Run()
		index = 1
	end
end

local STEP = 1 / 20
local function run(seconds: number)
	for _ = 1, math.round(seconds / STEP) do
		clock += STEP
		H.step(STEP)
		flush()
	end
end

-- ============================== The network ==============================

-- What went out to everybody or to one, in order: "Domain.Event", and its values.
local sent: { { Name: string, Args: { any }, At: number } } = {}
local heard: { [string]: any } = {}
local players: { any } = {}
-- Every client has every scene ready, as they do when it was made in time (off: each says so itself).
local areFast = true
local function network()
	local function side(isServer: boolean)
		return setmetatable({}, {
			__index = function(domains, domain: string)
				local events = setmetatable({}, {
					__index = function(list, name: string)
						local full = `{domain}.{name}`
						-- `to`: the players told, nil for everybody.
						local function out(to: { any }?, ...)
							table.insert(sent, { Name = full, Args = { ... }, At = clock, To = to })
							if not areFast or full ~= "Missions.StoryScene" then return end
							for _, player in to or players do
								heard["Missions.StoryReady"](player, (...))
							end
						end
						local event = {
							FireAll = function(...)
								out(nil, ...)
							end,
							Fire = function(player, ...)
								out({ player }, ...)
							end,
							FireList = function(list, ...)
								out(list, ...)
							end,
							On = function(fn)
								if not isServer then heard[full] = fn end
							end,
						}
						rawset(list, name, event)
						return event
					end,
				})
				rawset(domains, domain, events)
				return events
			end,
		})
	end
	return { Server = side(true), Client = side(false) }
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
		if sent[index].Name == name then return sent[index] end
	end
	return nil
end

-- ============================== What is stood in for ==============================

local silent: any = setmetatable({}, {
	__index = function(self)
		return self
	end,
	__call = function()
		return nil
	end,
	__iter = function()
		return next, {}
	end,
	__len = function()
		return 0
	end,
})
local function quiet(fields: { [string]: any }?): any
	return setmetatable(fields or {}, {
		__index = function(self, key)
			-- A signal kept, so what listens to it can be told.
			if string.match(key, "^On%u") then
				local listeners = {}
				local made: any = {
					Connect = function(_, fn)
						table.insert(listeners, fn)
					end,
					Fire = function(_, ...)
						for _, fn in listeners do
							fn(...)
						end
					end,
				}
				-- One of these is a plain function (AOIService.OnEnemyRemoved).
				setmetatable(made, { __call = function() end })
				rawset(self, key, made)
				return made
			end
			return function() end
		end,
	})
end

H.StubService("Players", {
	GetPlayers = function()
		return table.clone(players)
	end,
})
for _, name in { "AdService", "ServerStorage", "HttpService", "TeleportService" } do
	H.StubService(name, quiet({ TeleportInitFailed = { Connect = function() end } }))
end
-- VisitsService notes each price shut or paid.
H.StubService("MarketplaceService", {
	PromptProductPurchaseFinished = { Connect = function() end },
	PromptGamePassPurchaseFinished = { Connect = function() end },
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
		return if profiles[player] then mutate(profiles[player]) else false
	end,
})
for _, name in
	{
		"AnalyticsEventsService",
		"EquipmentService",
		"EquipmentTricksService",
		"LeaderboardService",
		"PurchasesService",
		"ShopService",
		"BenchService",
	}
do
	H.Stub(`{GLOBAL}Services/{name}`, quiet())
end
H.Stub(
	GLOBAL .. "Services/AbilityService",
	quiet({
		GetClass = function()
			return { Id = 1 }
		end,
	})
)
H.Stub(GLOBAL .. "Utils/prizes", quiet())
H.Stub(GLOBAL .. "Utils/runCheats", quiet())
H.Stub(GLOBAL .. "Utils/JoinData", quiet())
for _, name in
	{
		"AOIService",
		"DefenseService",
		"EnemyAttacksService",
		"EnemyMovementService",
		"EquipmentDropsService",
		"EventsService",
		"FeatsService",
		"LoanerService",
		"MutationService",
		"RelicsService",
		"RunAnalyticsService",
		"TutorialService",
		"UpgradesService",
		"WeaponPadService",
		"WeaponService",
		"StallService",
	}
do
	H.Stub(SERVICES .. name, quiet({ IsOn = false }))
end
H.Stub(SERVICES .. "NavService", { CharacterFields = {}, INF = 4294967295 })
local letGo = 0
H.Stub(SERVICES .. "BossService", {
	LetGo = function()
		letGo += 1
	end,
})
local chosen: string? = nil
H.Stub(
	SERVICES .. "MissionsService",
	quiet({
		ChosenName = function()
			return chosen
		end,
		IsUndone = function()
			return false
		end,
		Prize = function()
			return 0, 0
		end,
	})
)
-- Rescue Bravo's four are all out.
local isWhole = false
H.Stub(
	SERVICES .. "MissionsService/Troopers",
	quiet({
		IsWhole = function()
			return isWhole
		end,
	})
)
local gold = 0
H.Stub(SERVICES .. "EconomyService", {
	AddGold = function(_, amount)
		gold += amount
	end,
	AddGameplayGems = function(_, gems)
		return gems
	end,
	SetDifficulty = function() end,
	ResetRun = function() end,
	GetGold = function()
		return 0
	end,
	GetRunGems = function()
		return 0
	end,
})
H.Stub(SERVICES .. "PodService/Spots", {
	FeetOf = function(root)
		return root.Position - vector.create(0, 3, 0)
	end,
	Landing = function(feet)
		return CFrame.new(feet[1])
	end,
	Arc = function(landing, n)
		return table.create(n, landing), true
	end,
	-- The map's own places: a row of them.
	Kept = function(n)
		local frames = {}
		for i = 1, n do
			frames[i] = CFrame.new(vector.create(200 + 16 * i, 22, 40))
		end
		return frames
	end,
	KeptBeside = function() end,
	Rest = function(body)
		return CFrame.new(body)
	end,
})
for _, name in { "abilitiesArena", "tricksArena", "emotesArena", "mapRoom" } do
	H.Stub(UTILS .. name, quiet())
end
H.Stub(UTILS .. "arrivalTimes", quiet())
H.Stub(UTILS .. "unsavedRun", { IsOn = false })
H.Stub(UTILS .. "passives", {
	Get = function()
		return 0
	end,
})
H.Stub(UTILS .. "upgradeStats", {
	Get = function()
		return 0
	end,
})
-- The map that stands (on): the T-Rex's dig, or the Spider Queen's cave.
local placed = "FossilDig"
H.Stub(UTILS .. "arenaMap", {
	Placed = function()
		return placed
	end,
	Place = function() end,
	IsRoofed = function()
		return placed == "SpiderCave"
	end,
})
H.Stub(UTILS .. "navFoot", {
	IsOpen = function()
		return true
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", {
	Observe = function() end,
	WaitFor = function()
		return true
	end,
})
-- Who is still under their loading screen.
local isAway: { [any]: boolean } = {}
H.Stub("ReplicatedStorage/GlobalShared/Utils/playerPresence", {
	WaitAsync = function() end,
	IsHere = function(player)
		return not isAway[player]
	end,
})

local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
ArenaCore.FlatY = 22
ArenaCore.Bake = function() end

local Components = H.require("ReplicatedStorage/GlobalShared/ECS/Components")
local Tags = H.require("ReplicatedStorage/GlobalShared/ECS/Tags")
local World = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/World")
local EnemyWorld = H.require("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld")
local jecs = H.require("ReplicatedStorage/Packages/jecs")

-- The bodies, as CharacterService keeps them: down and up again, and a revive that takes a moment.
local REVIVE_SECONDS = 1.5
local bodies: { [any]: any } = {}
local CharacterService = quiet()
local revivals = 0
local shields = 0
local function standBody(player: any, position: vector)
	local entity = World:entity()
	World:add(entity, jecs.pair(jecs.ChildOf, player.Entity))
	World:add(entity, Tags.Character)
	World:add(entity, Tags.Alive)
	local root = {
		Position = position,
		Size = vector.create(2, 2, 1),
		AssemblyLinearVelocity = vector.zero,
		IsA = function()
			return true
		end,
	}
	setmetatable(root, {
		__newindex = function(self, key, value)
			if key == "CFrame" then
				rawset(self, "Position", value.Position)
				return
			end
			rawset(self, key, value)
		end,
		__index = function(self, key)
			return if key == "CFrame" then CFrame.new(rawget(self, "Position")) else nil
		end,
	})
	World:set(entity, Components.HumanoidRootPart, root)
	World:set(entity, Components.Humanoid, { HipHeight = 2 })
	World:set(entity, Components.InstanceId, player.UserId)
	World:set(entity, Components.CurrentHealth, 100)
	World:set(entity, Components.MaxHealth, 100)
	bodies[player] = entity
	player.Character = {
		FindFirstChild = function()
			return root
		end,
		Destroy = function() end,
	}
end
function CharacterService.IsAlive(player): boolean
	local entity = bodies[player]
	return entity ~= nil and World:has(entity, Tags.Alive)
end
CharacterService.IsStanding = CharacterService.IsAlive
function CharacterService.CanRevive(player): boolean
	return not CharacterService.IsAlive(player)
end
function CharacterService.HasClaims(): boolean
	return false
end
function CharacterService.IsGone(): boolean
	return false
end
function CharacterService.CountAlive(): number
	local n = 0
	for _, player in players do
		if CharacterService.IsAlive(player) then
			n += 1
		end
	end
	return n
end
function CharacterService.ShieldAll()
	shields += 1
end
function CharacterService.ReviveDead()
	for _, player in players do
		if CharacterService.IsAlive(player) then continue end
		H.Task.delay(REVIVE_SECONDS, function()
			if CharacterService.IsAlive(player) then return end
			revivals += 1
			World:delete(bodies[player])
			standBody(player, vector.create(0, ArenaCore.FlatY + 3, 0))
			CharacterService.OnCharacterReady:Fire(nil, player)
		end)
	end
end
function CharacterService.RespawnAll()
	CharacterService.ReviveDead()
	for _, player in players do
		if CharacterService.IsAlive(player) then CharacterService.OnCharacterReady:Fire(nil, player) end
	end
end
local function down(player: any)
	World:remove(bodies[player], Tags.Alive)
	World:set(bodies[player], Components.CurrentHealth, 0)
	CharacterService.OnCharacterDied:Fire(bodies[player], player, nil)
end
H.Stub(SERVICES .. "CharacterService", CharacterService)
-- Nothing of what comes after wave 20: its ground and its giants have checks of their own (deepfloor.luau, giant.luau).
-- How long the lava of a giant's fight still runs back, from his kill.
local lavaFalls = 0
H.Stub(SERVICES .. "DeepService", {
	FallSeconds = function()
		return lavaFalls
	end,
	Stay = function()
		return false
	end,
	Reset = function() end,
})
H.Stub("ServerScriptService/Server/Utils/coreGiant", {})

-- ============================== The services themselves ==============================

H.Rewrite["ReplicatedStorage/Shared/Core/PodCore"] = function(source: string): string
	return (string.gsub(source, "PodCore%.FOOT%.Magnitude", "vector.magnitude(PodCore.FOOT)"))
end
H.Rewrite["ReplicatedStorage/Shared/Core/TutorialCore"] = function(source: string): string
	return (
		string.gsub(
			source,
			"Vector3%.new(%(BossesCore%.HEAP_ROOT%.X, 0, BossesCore%.HEAP_ROOT%.Z%))%.Magnitude",
			function(at)
				return `vector.magnitude(Vector3.new{at})`
			end
		)
	)
end
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
local PodCore = H.require("ReplicatedStorage/Shared/Core/PodCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local StoryScenesCore = H.require("ReplicatedStorage/Shared/Core/StoryScenesCore")
local EStoryScenes = H.require("ReplicatedStorage/Types/Enums/EStoryScenes")
EnemiesCore.HasModel = function()
	return true
end
-- (how high its middle is, how wide), and the ball it is seen in: there is no rig to measure here.
EnemiesCore.AimShape = function()
	return vector.create(3, 2, 6)
end
EnemiesCore.ViewSphere = EnemiesCore.AimShape
local RoundService = H.require(SERVICES .. "RoundService")
local EnemiesService = H.require(SERVICES .. "EnemiesService")
local CutsceneService = H.require(SERVICES .. "CutsceneService")
local StoryScenesService = H.require(SERVICES .. "StoryScenesService")
local RestService = H.require(SERVICES .. "RestService")
H.Rewrite[SERVICES .. "MatchService"] = function(source: string): string
	return (string.gsub(source, "game:BindToClose%(", ";(function(_) end)("))
end
-- No bots in this party.
H.Stub("ServerScriptService/Server/Services/BotsService", {
	Count = function()
		return 0
	end,
	Party = function()
		return {}
	end,
	SetParty = function() end,
	ResetRun = function() end,
})
local MatchService = H.require(SERVICES .. "MatchService")
local FLOORS = { FossilDig = 22, SpiderCave = 2.4 }
-- The runs from here on are on `mapName`.
local function on(mapName: string)
	placed = mapName
	MatchService.MapName = mapName
	ArenaCore.FlatY = FLOORS[mapName]
end
on("FossilDig")

local bossOf: { [string]: any } = {}
local mapOf: { [string]: string } =
	{ Broken = "FossilDig", Crystal = "FossilDig", Queen = "SpiderCave", Red = "SpiderCave" }
for _, data in DataCore.Enemies.Every do
	local kit = data.Boss
	if not kit then continue end
	if kit.EndingScene == EStoryScenes.BrokenEnding then bossOf.Broken = data end
	if kit.EndingScene == EStoryScenes.CrystalDeath then bossOf.Crystal = data end
	if kit.EndingScene == EStoryScenes.QueenEnding then bossOf.Queen = data end
	if kit.EndingScene == EStoryScenes.RedEnding then bossOf.Red = data end
end

-- The giants of the great pool, who fall in a scene on the maps it was made for.
local giantOf: { [string]: any } = {}
for _, data in DataCore.Enemies.Every do
	local name = if data.Boss and data.Boss.EndingScene then StoryScenesCore.GiantFall(data.Boss.EndingScene) else nil
	if name then giantOf[name] = data end
end
-- Everybody with an ending: { Name, Data, Map }.
local fallers: { any } = {}
for name, data in bossOf do
	table.insert(fallers, { Name = name, Data = data, Map = mapOf[name] })
end
for name, data in giantOf do
	for _, mapName in { "FossilDig", "SpiderCave" } do
		if not StoryScenesCore.PlaysOn(data.Boss.EndingScene, mapName) then continue end
		table.insert(fallers, { Name = `{name} giant on {mapName}`, Data = data, Map = mapName })
	end
end

-- Told of every boss down that pays, and of every rest.
local died, restsOpened = 0, 0
EnemiesService.OnEnemyDied:Connect(function(_, data)
	if data.IsBoss then
		died += 1
	end
end)
RoundService.OnRestStarted:Connect(function()
	restsOpened += 1
end)
-- The match slowed for a boss's fall.
local slowed = 0
local TimeService = H.require(SERVICES .. "TimeService")
local slowMotion = TimeService.SlowMotion
TimeService.SlowMotion = function(...)
	slowed += 1
	return slowMotion(...)
end

local nextUserId = 0
local function join(): any
	nextUserId += 1
	local player: any = {
		Name = `player{nextUserId}`,
		UserId = nextUserId,
		Parent = game,
		CharacterAppearanceLoaded = { Connect = function() end },
	}
	player.Parent = H.Env
	player.Entity = World:entity()
	World:set(player.Entity, Components.Player, player)
	profiles[player] = { Records = {}, Settings = {}, Entitlements = {}, Level = 1, Xp = 0, Gems = 0 }
	table.insert(players, player)
	standBody(player, vector.create(4 * nextUserId, ArenaCore.FlatY + 3, 0))
	RoundService.OnPlayerConnected(player)
	RestService.OnPlayerConnected(player)
	MatchService.OnPlayerConnected(player)
	MatchService.OnDataLoaded(player)
	return player
end
local function leave(player: any)
	table.remove(players, table.find(players, player))
	player.Parent = nil
	World:delete(bodies[player])
	bodies[player] = nil
	RoundService.OnPlayerDisconnected(player)
	RestService.OnPlayerDisconnected(player)
	CutsceneService.OnPlayerDisconnected(player)
	EnemiesService.OnPlayerDisconnected(player)
	MatchService.OnPlayerDisconnected(player)
	World:delete(player.Entity)
end

local function skip()
	for _, player in players do
		heard["Cutscenes.VoteSkip"](player)
	end
end

local function bossUp(): any
	for entity in EnemyWorld:query(Components.Data):with(Tags.Boss) do
		return entity
	end
	return nil
end

-- A run from its start, `size` players: the screens lifted, the opening (if any) not yet played.
local newcomers = H.require("ServerScriptService/Server/Utils/newcomers")
local function newRun(name: string, size: number, mission: string?)
	where = name
	while players[1] do
		leave(players[1])
	end
	StoryScenesService.Reset()
	RoundService.Stop()
	RestService.Reset()
	EnemiesService.ClearAll()
	newcomers.Clear()
	MatchService.State = MatchService.EMatchState.Waiting
	TimeCore.SetTimeScale(1)
	TimeCore.Reset()
	flush()
	table.clear(sent)
	table.clear(due)
	died, restsOpened, gold, revivals, shields, letGo = 0, 0, 0, 0, 0, 0
	chosen = mission
	for _ = 1, size do
		join()
	end
end

local function startRun()
	for _, player in players do
		CharacterService.OnCharacterReady:Fire(nil, player)
	end
	for _, player in players do
		heard["Game.GameLoaded"](player)
		heard["Game.ScreenLifted"](player)
	end
	flush()
end

-- PLAY AGAIN: fresh bodies, waited for (their avatars never come here).
local function restart()
	MatchService.Restart()
	run(8.5)
end

-- Past the landing, into the wave a boss of `data` comes in.
local function toBoss(data: any)
	run(PodCore.ARRIVAL_SECONDS + 1)
	local instanceId, entity = EnemiesService.Spawn(data.Id, vector.create(60, 22, 60), 1, 1, 1)
	check(instanceId and entity, "no boss")
	EnemyWorld:remove(entity, Components.Immunity)
	RoundService.HoldForBoss(entity)
	return entity
end

local function hit(player: any?, entity: any, damage: number)
	EnemiesService.Damage(if player then bodies[player] else nil, entity, damage)
end

-- ============================== The landing ==============================

local SKIP = PodCore.SKIP_FADE_SECONDS
local TAIL = PodCore.ARRIVAL_AFTER_SKIP_SECONDS

-- A squad that loads apart: the pods come for the first one in, with everybody's body in them, and the first wave waits
-- for the rest, each held where they landed until they are in.
local held: { [any]: boolean } = {}
function CharacterService.HoldStill(player: any)
	held[player] = true
end
function CharacterService.LetGo(player: any)
	held[player] = nil
end
function CharacterService.Revive(player: any)
	World:delete(bodies[player])
	standBody(player, vector.create(0, ArenaCore.FlatY + 3, 0))
	CharacterService.OnCharacterReady:Fire(nil, player)
	-- Where it stands, as the game's says.
	return vector.create(0, ArenaCore.FlatY + 3, 0)
end
local function load(player: any)
	heard["Game.GameLoaded"](player)
end
local function lift(player: any)
	heard["Game.ScreenLifted"](player)
end
-- A new squad of `size`, everybody's body up and nobody loaded, on a server whose first run has yet to start.
local function newSquad(name: string, size: number, mission: string?)
	newRun(name, size, mission)
	MatchService.HasStarted = false
	MatchService.SupposedPlayers = size
	table.clear(held)
	for _, player in players do
		CharacterService.OnCharacterReady:Fire(nil, player)
	end
end
-- How often `player` was told `name`, with `value` first where one is given.
local function told(player: any, name: string, value: any?): number
	local found = 0
	for _, message in sent do
		if message.Name ~= name or (message.To and not table.find(message.To, player)) then continue end
		if value == nil or message.Args[1] == value then
			found += 1
		end
	end
	return found
end
local ERoundState = RoundService.ERoundState

newSquad("two still load", 3)
local first, second, third = players[1], players[2], players[3]
load(first)
run(0.5)
check(count("Game.MatchStarted") == 0, "started at once: the others may be a moment behind")
run(0.7)
check(told(first, "Game.MatchStarted") == 1, "not started for the first one in")
check(told(second, "Game.MatchStarted") == 0, "one still loading was told of the start")
check(told(second, "Squad.Behind", true) == 1 and told(third, "Squad.Behind", true) == 1, "not told they are behind")
check(told(first, "Squad.Behind") == 0, "the first is told they are behind")
check(held[second] and held[third] and not held[first], "not the ones loading are held")
check(count("Cutscenes.Arrival") == 0, "the pods came under the first's loading screen")
lift(first)
run(0.1)
check(told(first, "Cutscenes.Arrival") == 1, "no arrival")
check(#last("Cutscenes.Arrival").Args[1] == 3, "not the whole squad in the pods")
check(told(second, "Cutscenes.Arrival") == 0, "an arrival sent to one still loading")
run(1)
load(second)
run(1)
check(TimeCore.IsCutscene, "the arrival is over already")
check(told(second, "Game.MatchStarted") == 0 and held[second], "let into the middle of the arrival")
run(PodCore.ARRIVAL_SECONDS)
check(told(second, "Game.MatchStarted") == 1 and told(second, "Squad.Behind", false) == 1, "not let in after it")
check(not held[second] and held[third], "the second's body is not theirs, or the third's was let go")
check(RoundService.State == ERoundState.Idle, "the countdown began without the third")
down(first)
run(0.2)
check(CharacterService.IsAlive(first), "one who fell while the squad waits is left down")
run(5)
check(RoundService.State == ERoundState.Idle and MatchService.State == MatchService.EMatchState.Running, "not waiting")
load(third)
run(0.2)
check(not held[third] and told(third, "Game.MatchStarted") == 1, "the third's body is not theirs")
check(RoundService.State == ERoundState.Preparing and RoundService.Round == 1, "no countdown with everybody in")
check(string.find(RoundService.RecordKey, "Squad") ~= nil, "a squad's records kept as a lone player's")

newSquad("both in at once", 2)
startRun()
run(2)
check(count("Squad.Behind") == 0, "somebody is behind")
check(count("Cutscenes.Arrival") == 1, "no arrival")
check(RoundService.State == ERoundState.Preparing, "no countdown")

newSquad("the one waited for leaves", 2)
load(players[1])
run(1.2)
lift(players[1])
run(PodCore.ARRIVAL_SECONDS + 1)
check(RoundService.State == ERoundState.Idle, "not waiting for them")
MatchService.SupposedPlayers = 1
leave(players[2])
run(0.2)
check(RoundService.State == ERoundState.Preparing, "still waiting for one who left")

-- One who connects as the squad stands there: no pod was theirs.
newSquad("one connects late", 1)
MatchService.SupposedPlayers = 2
load(players[1])
run(4)
check(count("Game.MatchStarted") == 0, "started before the other had a body")
run(1.2)
check(count("Game.MatchStarted") == 1, "not started without a body for the other")
lift(players[1])
run(PodCore.ARRIVAL_SECONDS + 1)
check(RoundService.State == ERoundState.Idle, "not waiting for them")
local late = join()
check(told(late, "Squad.Behind", true) == 1 and told(late, "Game.MatchStarted") == 0, "not behind")
held[late] = nil
CharacterService.OnCharacterReady:Fire(nil, late)
check(held[late], "a body that came after them is not held")
run(0.2)
check(H.require(SERVICES .. "PodService").ExitOf(late) ~= nil, "not stood by the squad")
check(held[late], "not held")
load(late)
run(0.2)
check(not held[late] and told(late, "Squad.Behind", false) == 1, "their body is not theirs")
check(RoundService.State == ERoundState.Preparing, "no countdown")
local joiner = join()
check(
	told(joiner, "Game.MatchStarted") == 1 and told(joiner, "Squad.Behind", false) == 1,
	"a late joiner is told nothing"
)
check(told(joiner, "Squad.Behind", true) == 0 and not held[joiner], "a late joiner is waited for")

-- A mission's opening, for the one who is in: theirs alone to skip.
newSquad("an opening with one loading", 2, "TRex")
load(players[1])
run(1.2)
lift(players[1])
run(0.1)
check(told(players[1], "Missions.StoryScene") == 1, "no opening")
check(told(players[2], "Missions.StoryScene") == 0, "an opening sent to one still loading")
check(#last("Missions.StoryScene").Args[6] == 2, "not the whole squad in it")
run(1)
heard["Cutscenes.VoteSkip"](players[1])
check(count("Cutscenes.Skipped") > 0, "the one watching cannot skip it")
run(SKIP + TAIL + 1)
check(not TimeCore.IsCutscene and RoundService.State == ERoundState.Idle, "not waiting after it")
load(players[2])
run(0.2)
check(RoundService.State == ERoundState.Preparing, "no countdown")

-- Before any run is started over, which ends the wait for whoever is not here for good.
newSquad("one never comes", 1)
MatchService.SupposedPlayers = 2
MatchService.OnStart()
load(players[1])
run(6)
lift(players[1])
run(34)
check(count("Cutscenes.Arrival") == 1, "no arrival for the one who is in")
check(RoundService.State == ERoundState.Idle, "begun without them too soon")
run(6)
check(RoundService.State == ERoundState.Preparing, "still waiting for one who never comes")
check(string.find(RoundService.RecordKey, "Solo") ~= nil, "a lone player's records kept as a squad's")

newSquad("one never loads", 2)
load(players[1])
run(1.2)
lift(players[1])
run(40)
check(RoundService.State == ERoundState.Idle, "begun without them too soon")
run(6)
check(RoundService.State == ERoundState.Preparing, "still waiting for one who never loads")
check(not held[players[2]], "held through the wave: the squad could never be wiped")
check(
	told(players[2], "Game.MatchStarted") == 1 and told(players[2], "Squad.Behind", false) == 1,
	"not told of the run they are in: wiped, they would stay under their loading screen"
)
down(players[1])
down(players[2])
run(4)
check(MatchService.State == MatchService.EMatchState.Running, "new players: no free revive with both down")
down(players[1])
down(players[2])
run(1)
check(MatchService.State == MatchService.EMatchState.Ended, "no wipe with both down again")
MatchService.SupposedPlayers = 0

-- A new player's free revive (NewcomerCore): the squad's, once nobody stands, once a run.
local function fought(name: string, runsBegun: { number })
	newRun(name, #runsBegun)
	for index, begun in runsBegun do
		profiles[players[index]].EarlyRuns = begun
	end
	startRun()
	run(PodCore.ARRIVAL_SECONDS + 10)
	check(RoundService.State == RoundService.ERoundState.Fighting, "no first wave")
end
local function areUp(): boolean
	return CharacterService.CountAlive() == #players and MatchService.State == MatchService.EMatchState.Running
end
for _, squad in { { 0 }, { 2 }, { 0, 0 }, { 3, 1 }, { 3, 3, 3, 2 } } do
	fought(`free revive of {table.concat(squad, ", ")}`, squad)
	for index = 1, #players - 1 do
		down(players[index])
	end
	run(3)
	check(#squad == 1 or CharacterService.CountAlive() == 1, "up again with one still standing")
	down(players[#players])
	run(0.5)
	check(
		CharacterService.CountAlive() == 0 and MatchService.State == MatchService.EMatchState.Running,
		"up too soon, or over"
	)
	run(3)
	check(areUp(), "not everybody up")
	check(count("Game.ReviveBlast") == #players, "not a blast each")
	check(count("Game.MatchEnded") == 0 and count("Game.MatchResumed") == 0, "the results were shown")
	for _, player in players do
		down(player)
	end
	run(3)
	check(MatchService.State == MatchService.EMatchState.Ended, "a second free revive")
end
for _, squad in { { 3 }, { 3, 3 } } do
	fought(`no free revive of {table.concat(squad, ", ")}`, squad)
	for _, player in players do
		down(player)
	end
	run(1)
	check(MatchService.State == MatchService.EMatchState.Ended, "a free revive for nobody new")
end

newRun("no mission", 2)
startRun()
check(count("Missions.StoryScene") == 0, "a scene played")
check(count("Cutscenes.Arrival") == 1 and count("Cutscenes.Skipped") == 0, "no whole arrival")
check(RoundService.State == RoundService.ERoundState.Preparing, "no countdown")

newRun("an opening", 2, "TRex")
startRun()
check(count("Missions.StoryScene") == 1, "no opening")
check(last("Missions.StoryScene").Args[1] == EStoryScenes.CrystalOpening, "another scene")
check(count("Cutscenes.Arrival") == 0, "the pods came under it")
check(TimeCore.IsCutscene, "the match is not held")
run(StoryScenesCore.HeldSeconds(EStoryScenes.CrystalOpening) - 0.2)
check(count("Cutscenes.Arrival") == 0, "the pods came before its end")
check(RoundService.State == RoundService.ERoundState.Idle, "the countdown began under it")
run(0.4)
check(count("Cutscenes.Arrival") == 1, "no landing after it")
check(not TimeCore.IsCutscene, "the match is still held")
check(RoundService.State == RoundService.ERoundState.Fighting and RoundService.Round == 1, "its wave is not on")

-- An opening that shows the first wave come out of the floor: it is up as the squad gets its view, and on.
local OPENINGS = {
	{ Mission = "TRex", Scene = EStoryScenes.CrystalOpening, Map = "FossilDig" },
	{ Mission = "Bravo", Scene = EStoryScenes.BrokenOpening, Map = "FossilDig" },
	{ Mission = "Crystals", Scene = EStoryScenes.QueenOpening, Map = "SpiderCave" },
	{ Mission = "Drill", Scene = EStoryScenes.RedOpening, Map = "SpiderCave" },
}
local function standing(): { any }
	local found = {}
	for entity in EnemyWorld:query(Components.Position):with(Tags.Enemy) do
		table.insert(found, entity)
	end
	return found
end
-- As the squad is stood there: the match goes on at once, and the rest of the wave pours in.
local stoodUp: { { At: vector, Windup: number, Data: any } } = {}
local beginStanding = RoundService.BeginStanding
RoundService.BeginStanding = function(stands)
	beginStanding(stands)
	table.clear(stoodUp)
	for _, body in standing() do
		table.insert(stoodUp, {
			At = EnemyWorld:get(body, Components.Position),
			Windup = EnemyWorld:get(body, Components.AttackWindup),
			Data = EnemyWorld:get(body, Components.Data),
		})
	end
end
local function openWith(opening: any, case: any)
	local STANDS = StoryScenesCore.Stands(opening.Scene)
	on(opening.Map)
	newRun(
		`the monsters of {opening.Mission}'s opening, {case.Size} players{if case.IsSkipped then ", skipped" else ""}`,
		case.Size,
		opening.Mission
	)
	startRun()
	check(last("Missions.StoryScene").Args[1] == opening.Scene, "another scene")
	local shown = last("Missions.StoryScene").Args[5]
	check(#shown == case.Size, `{#shown} pods in the scene`)
	if case.IsSkipped then
		run(1)
		skip()
		run(SKIP + 0.1)
	else
		run(StoryScenesCore.HeldSeconds(opening.Scene) + 0.1)
	end
	-- The pods were seen to come down: the squad is at them, and on. At the map's own places the last beat of the arrival
	-- shows them there first.
	local isSeen = #StoryScenesCore.Pods(opening.Scene) > 0
	check(TimeCore.IsCutscene ~= isSeen, "the landing holds the match, or does not")
	check(count("Cutscenes.Arrival") == 1, "no landing")
	local landed = last("Cutscenes.Arrival").Args
	check(#landed[2] == case.Size and (landed[3] ~= nil) == isSeen, "it is not the landing that was seen")
	for i, pod in if isSeen then landed[2] else {} do
		check(vector.magnitude(pod.At - shown[i].At) < 0.01, `pod {i} is not where the scene had it`)
		local root = World:get(bodies[landed[1][i]], Components.HumanoidRootPart)
		local away = root.Position - pod.At
		check(math.abs(math.sqrt(away.x ^ 2 + away.z ^ 2) - 6.6) < 0.1, `player {i} is not at their pod's foot`)
		for _, body in stoodUp do
			local at = body.At - root.Position
			check(
				at.x ^ 2 + at.z ^ 2 >= 45 ^ 2 - 0.01,
				`a monster {math.sqrt(at.x ^ 2 + at.z ^ 2)} studs from player {i}`
			)
		end
	end
	check(shields == 1, "the squad lands among them unshielded")
	local owed = RoundCore.GetCount(1, case.Size)
	local up = stoodUp
	check(#up == math.min(owed, #STANDS), `{#up} up as they land`)
	local stage = StoryScenesCore.StageOf(opening.Scene, opening.Map)
	for _, body in up do
		check(body.Windup == 0, "one is still climbing out")
		local at = body.At
		local isThere = false
		for _, stand in STANDS do
			-- As far as one too near a player is moved.
			if vector.magnitude(stage:PointToWorldSpace(stand.At) - at) > 90 then continue end
			isThere = true
			check(body.Data.IntroRound <= 1, `a {body.Data.Name} in the first wave`)
		end
		check(isThere, "one stands where the scene left nobody")
	end
	run(if isSeen then 0.1 else TAIL + 0.1)
	check(not TimeCore.IsCutscene, "the match is still held")
	check(RoundService.State == RoundService.ERoundState.Fighting and RoundService.Round == 1, "the wave is not on")
	check(count("Rounds.Preparing") == 0 and count("Rounds.Started") == 1, "a countdown, or no wave told")
	run(3)
	check(#standing() == owed, `{#standing()} of {owed} came`)
	for _, body in standing() do
		EnemiesService.Kill(bodies[players[1]], body, 1e6)
	end
	run(0.2)
	check(RoundService.LastCleared == 1, "the wave was not cleared")
	check(RoundService.State == RoundService.ERoundState.Preparing and RoundService.Round == 2, "no second countdown")
end
for _, opening in OPENINGS do
	for _, case in { { Size = 1, IsSkipped = false }, { Size = 1, IsSkipped = true }, { Size = 3, IsSkipped = false } } do
		openWith(opening, case)
	end
end
-- With one of the squad still loading, what it leaves standing comes with the wave instead.
for _, opening in OPENINGS do
	on(opening.Map)
	newSquad(`{opening.Mission}'s opening with one loading`, 2, opening.Mission)
	load(players[1])
	run(1.2)
	lift(players[1])
	run(0.1)
	check(told(players[1], "Missions.StoryScene") == 1, "no opening")
	run(StoryScenesCore.HeldSeconds(opening.Scene) + TAIL + 1)
	check(not TimeCore.IsCutscene and RoundService.State == ERoundState.Idle, "not waiting after it")
	check(#standing() == 0, "monsters stand there with nobody to fight them")
	load(players[2])
	run(0.2)
	check(RoundService.State == ERoundState.Preparing and RoundService.Round == 1, "no countdown")
end
MatchService.SupposedPlayers = 0
on("FossilDig")

-- Where its data's dead have walked to by its end (Client/Utils/storyScene/Arrivals: RISE_SECONDS, WALK_EARLY, PACE_IN).
for _, name in { "BrokenOpening", "CrystalOpening" } do
	where = `the spots of {name}'s dead`
	local STANDS = StoryScenesCore.Stands(EStoryScenes[name])
	local source = fs.readFile(`{process.args[1]}/src/Game/Client/Utils/storyScene/Scenes/{name}.luau`)
	local dead = string.match(source, "\n\tDead = (%b{})") :: string
	local index = 0
	for one in string.gmatch(string.sub(dead, 2, -2), "%b{}") do
		index += 1
		local function number(key: string): number
			return tonumber(string.match(one, `{key} = ([%d%.]+)`)) :: number
		end
		local function flat(key: string): vector
			local x, _, z = string.match(one, `{key} = Vector3%.new%(([^,]+), ([^,]+), ([^%)]+)%)`)
			return vector.create(tonumber(x) :: number, 0, tonumber(z) :: number)
		end
		local walked = StoryScenesCore.Seconds(EStoryScenes[name]) - (number("T") + 2.2 / number("Speed") - 0.2)
		local far = number("Walk") * (if walked > 0.5 then walked - 0.25 else walked * walked)
		local at = flat("At") + vector.normalize(flat("Facing")) * far
		check(STANDS[index] and vector.magnitude(STANDS[index].At - at) < 0.2, `{index} is at {at} in the scene`)
	end
	check(index == #STANDS, `{index} dead in the scene, {#STANDS} spots`)
	where = `the pods of {name}`
	local PODS = StoryScenesCore.Pods(EStoryScenes[name])
	local filmed = string.match(source, "\n\tPods = (%b{})") :: string
	index = 0
	for x, z in string.gmatch(filmed, "CFrame%.new%(([^,]+), 0, ([^,]+),") do
		index += 1
		local at = vector.create(tonumber(x) :: number, 0, tonumber(z) :: number)
		check(PODS[index] and vector.magnitude(PODS[index].Position - at) < 0.01, `pod {index} is at {at} in the scene`)
	end
	check(index == #PODS, `{index} pods in the scene, {#PODS} places`)
end

-- The Spider Queen's: as long as their data, their boss where it has her, and each monster of an opening stood where the
-- scene leaves it (the list's own order: the best seen first).
-- A pod and its open door, with room to step out (arenaMap's PODS_RADIUS, and a body).
local POD_ROOM = 12
local SCENE_FILES = "StarterPlayer/StarterPlayerScripts/Client/Utils/storyScene/"
local Track = H.require(SCENE_FILES .. "Track")
for name, id in EStoryScenes do
	-- (A giant's fall is on his own body, with no data of the player's.)
	if id < EStoryScenes.QueenOpening or StoryScenesCore.GiantFall(id) then continue end
	where = `the data of {name}`
	local data = H.require(`{SCENE_FILES}Scenes/{name}`)
	local seconds = StoryScenesCore.Seconds(id)
	-- The player gives everything back at its data's end: the match is never let go before.
	check(seconds >= data.Seconds - 0.001 and seconds < data.Seconds + 0.05, `{data.Seconds} s, held for {seconds}`)
	local endsAt = StoryScenesCore.EndsAt(id)
	check((endsAt ~= nil) == (data.EndsAt ~= nil), "where its boss ends is in one of the two")
	if endsAt and data.EndsAt then
		check(vector.magnitude(endsAt.Position - data.EndsAt.Position) < 0.01, "its boss ends elsewhere")
		check(vector.dot(endsAt.ZVector, data.EndsAt.ZVector) > 0.9999, "its boss faces elsewhere")
	end
	local stands = StoryScenesCore.Stands(id)
	if not stands then continue end
	check(#data.Crew == #stands, `{#data.Crew} monsters in it, {#stands} spots`)
	for _, one in data.Crew do
		local way = Track.Read(one.Way)
		local at = vector.create(Track.At(way, data.Seconds, 1), 0, Track.At(way, data.Seconds, 3))
		local found: any = nil
		for _, stand in stands do
			if vector.magnitude(stand.At - at) < 0.2 then found = stand end
		end
		check(found, `a {one.Kind} is left at {at}, and none stands there`)
		check(found and (found.Id ~= nil) == (one.Set == "InfestedMiner"), `a {one.Kind} stands as another`)
	end
	for i = 1, RoundCore.GetCount(1, 1) do
		check(stands[i].Id, `spot {i} of a squad of one is no miner's`)
	end
	-- The pods stand where the map keeps places for them, by the squad's size: nobody is stood in one, nor in its door.
	local stage = StoryScenesCore.StageOf(id, "SpiderCave")
	local pods = 0
	for _, place in placesOf.Read(stallOf.Read("SpiderCave")) do
		if not string.match(place.Name, "^Pod%d") then continue end
		pods += 1
		local pod = stage:PointToObjectSpace(vector.create(place.At.X, place.At.Y, place.At.Z))
		for i, stand in stands do
			local away = vector.magnitude(vector.create(pod.x - stand.At.x, 0, pod.z - stand.At.z))
			check(away > POD_ROOM, `spot {i} is {away} studs from {place.Name}`)
		end
	end
	check(pods == 10, `{pods} places for pods in all`)
end

newRun("an opening skipped", 2, "TRex")
startRun()
run(2)
heard["Cutscenes.VoteSkip"](players[1])
run(1)
check(count("Cutscenes.Arrival") == 0, "one of two skipped it")
heard["Cutscenes.VoteSkip"](players[2])
run(SKIP + 0.1)
check(count("Cutscenes.Arrival") == 1, "no landing after the skip")
run(TAIL + 0.1)
check(not TimeCore.IsCutscene and RoundService.Round == 1, "the run did not begin")

newRun("beaten before", 2, "TRex")
for _, player in players do
	profiles[player].DifficultyBest = { [MapsCore.DifficultyKey("TRex", "Normal")] = MapsCore.BossBest(1) }
end
startRun()
check(count("Missions.StoryScene") == 1, "all have beaten him, and it did not play")

newRun("left under the opening", 2, "TRex")
startRun()
run(2)
heard["Cutscenes.VoteSkip"](players[1])
leave(players[2])
run(SKIP + 0.2)
check(count("Cutscenes.Arrival") == 1, "the last to skip left, and it went on")

newRun("joined under the opening", 1, "TRex")
startRun()
run(2)
join()
run(StoryScenesCore.HeldSeconds(EStoryScenes.CrystalOpening))
check(count("Cutscenes.Arrival") == 1, "somebody joined, and nobody landed")
check(#last("Cutscenes.Arrival").Args[1] == 2, "who joined has no pod")

newRun("restarted under the opening", 1, "TRex")
startRun()
run(2)
restart()
run(StoryScenesCore.HeldSeconds(EStoryScenes.CrystalOpening) + 0.2)
check(count("Missions.StoryScene") == 2, "no opening of its own")
check(count("Cutscenes.Arrival") == 1, `the pods came {count("Cutscenes.Arrival")} times`)

-- ============================== The ending ==============================

local function paidOnce(what: string)
	check(died == 1, `{what}: paid {died} times`)
	check(gold > 0, `{what}: no Gold`)
	check(bossUp() == nil, `{what}: he still stands`)
	check(not TimeCore.IsCutscene, `{what}: the match is still held`)
	check(not StoryScenesService.IsEnding(), `{what}: it is still ending`)
	check(MatchService.State == MatchService.EMatchState.Running, `{what}: the run is over`)
end

for _, faller in fallers do
	local name, data = faller.Name, faller.Data
	on(faller.Map)
	local seconds = StoryScenesCore.HeldSeconds(data.Boss.EndingScene)
	newRun(`{name} falls`, 2)
	startRun()
	local boss = toBoss(data)
	hit(players[1], boss, 1e7)
	check(EnemyWorld:contains(boss), "he fell before his scene")
	hit(players[2], boss, 1e7)
	flush()
	check(count("Missions.StoryScene") == 1 and TimeCore.IsCutscene, "his ending does not play")
	check(last("Missions.StoryScene").Args[1] == data.Boss.EndingScene, "another scene plays")
	check(letGo == 1, "whoever he held was not let go")
	hit(players[2], boss, 1e7)
	run(seconds - 0.2)
	check(died == 0 and gold == 0, "paid under his scene")
	run(0.4)
	paidOnce("run out")
	check(shields == 1, "nobody was shielded")
	run(20)
	paidOnce("later")

	newRun(`{name} skipped`, 2)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(1)
	skip()
	check(died == 0, "paid before the black")
	run(SKIP + 0.1)
	paidOnce("skipped")

	newRun(`{name}, his killer leaves`, 2)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(1)
	leave(players[1])
	run(seconds)
	paidOnce("killer gone")

	newRun(`{name}, both down as he falls`, 2)
	startRun()
	boss = toBoss(data)
	down(players[1])
	down(players[2])
	hit(players[1], boss, 1e7)
	flush()
	check(MatchService.State == MatchService.EMatchState.Running, "wiped as they won")
	run(seconds + 0.2)
	paidOnce("wiped")
	run(REVIVE_SECONDS + 0.2)
	check(revivals == 2, `{revivals} stood back up`)
	run(12)
	paidOnce("wiped, later")

	newRun(`{name}, he falls and then they do`, 1)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	down(players[1])
	run(seconds + REVIVE_SECONDS + 0.5)
	paidOnce("down after")
	check(revivals == 1, "not stood back up")

	newRun(`{name}, restarted under it`, 1)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(1)
	restart()
	run(seconds + 1)
	check(died == 0, "the last run's boss paid in this one")
	check(count("Cutscenes.Arrival") == 2 and not StoryScenesService.IsEnding(), "the new run did not begin")
	check(not TimeCore.IsCutscene or CutsceneService.IsPlaying(), "held by nothing")

	newRun(`{name}, nuked`, 1)
	startRun()
	boss = toBoss(data)
	EnemiesService.Spawn(DataCore.Enemies.All[1].Id, vector.create(20, 22, 20), 1, 1, 1)
	local whole = EnemyWorld:get(boss, Components.CurrentHealth)
	MatchService.Nuke(players[1])
	run(4)
	if data.Boss.Giant then
		-- It only wounds a giant (GIANT_NUKE_SHARE).
		local left = EnemyWorld:get(boss, Components.CurrentHealth)
		check(not StoryScenesService.IsEnding() and left and left < whole, "a nuke does not wound him alone")
		hit(players[1], boss, 1e7)
	else
		check(StoryScenesService.IsEnding() and died == 0, "the nuke went past his scene")
	end
	run(seconds + 1)
	paidOnce("nuked")

	newRun(`{name}, somebody joins`, 1)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(1)
	join()
	run(seconds)
	paidOnce("joined")

	newRun(`{name}, everybody leaves but one who came late`, 1)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(1)
	join()
	leave(players[1])
	run(seconds)
	paidOnce("only the late one")

	newRun(`{name}, the console stops the match`, 1)
	startRun()
	boss = toBoss(data)
	TimeCore.SetManualPause(true)
	hit(players[1], boss, 1e7)
	flush()
	check(count("Missions.StoryScene") == 0 and died == 1, "killed in a stopped match, and it waits")
	TimeCore.SetManualPause(false)
end

-- ============================== A giant's fall ==============================

-- All four on both maps.
check(#fallers == 4 + 8, `{#fallers} bosses and maps with an ending, not the missions' four and the giants' eight`)
local BossIntroService = H.require(SERVICES .. "BossIntroService")
local movedAt: number?, movedFor = nil, nil
BossIntroService.OnScene:Connect(function(scene, instanceId)
	movedAt, movedFor = #sent, instanceId
	check(StoryScenesCore.NameOf(scene) ~= nil, "told of no scene")
end)
local hasPlayed: boolean? = nil
EnemiesService.OnEnemyRemoving:Connect(function(entity, isKilled)
	local data = EnemyWorld:get(entity, Components.Data)
	if isKilled and data.IsBoss then hasPlayed = StoryScenesService.HasPlayed(data.Id) end
end)
for _, faller in fallers do
	local data = faller.Data
	if not data.Boss.Giant then continue end
	on(faller.Map)
	local id = data.Boss.EndingScene
	local held = StoryScenesCore.HeldSeconds(id)
	local _, fall = StoryScenesCore.GiantFall(id)
	local comesDown = H.require("ReplicatedStorage/Shared/Utils/giantScenes").RealAt(fall, (fall :: any).Falls)

	-- Nothing of his is waited for: a client that never says it is ready holds nobody up.
	areFast = false
	newRun(`{faller.Name}, nobody ready`, 2)
	startRun()
	local boss = toBoss(data)
	local instanceId = EnemyWorld:get(boss, Components.InstanceId)
	movedAt, hasPlayed, lavaFalls = nil, nil, 3
	hit(players[1], boss, 1e7)
	flush()
	check(count("Missions.StoryGo") == 1, "his fall waits for a client")
	check(movedFor == instanceId, "the lava is not told of him")
	check(movedAt and sent[movedAt + 1].Name == "Missions.StoryScene", "a client is told before the platforms are")
	run(held - 0.3)
	check(died == 0 and TimeCore.TimeScale == 0, "the match goes on under his fall")
	run(0.6)
	paidOnce("nobody ready")
	check(hasPlayed == true, "his rest is not told that he fell in a scene")
	check(not StoryScenesService.HasPlayed(data.Id), "he is said to fall in one after it")
	areFast = true

	-- Skipped just begun, as he comes down, and close to its end; one of the two down all the while.
	for _, when in { 0.2, comesDown, held - 1 } do
		newRun(`{faller.Name}, skipped at {when}`, 2)
		startRun()
		boss = toBoss(data)
		down(players[2])
		hit(players[1], boss, 1e7)
		run(when)
		check(died == 0, "paid under his fall")
		skip()
		run(SKIP + 0.1)
		paidOnce("skipped")
		check(RoundService.State ~= ERoundState.Idle, "the run is over")
		run(8)
		paidOnce("skipped, later")
	end

	-- His rest: called once, and it opens as the lava is gone, not his death's length after it.
	newRun(`{faller.Name}, his rest`, 1)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(held + 0.2)
	paidOnce("before his rest")
	RoundService.OnRestStarted:Fire(RoundService.Round)
	run(lavaFalls - 1)
	check(count("Rest.Started") == 0, "his rest opens in the lava")
	run(1.5)
	check(count("Rest.Started") == 1, `{count("Rest.Started")} rests opened with the lava gone`)
	RestService.Reset()

	-- The scenes switched off, and a second of him in one run: he falls as he is killed.
	local SwitchesCore = H.require("ReplicatedStorage/GlobalShared/Core/SwitchesCore")
	local isSystemOn = SwitchesCore.IsSystemOn
	SwitchesCore.IsSystemOn = function()
		return false
	end
	newRun(`{faller.Name}, scenes off`, 1)
	startRun()
	boss = toBoss(data)
	hasPlayed = nil
	hit(players[1], boss, 1e7)
	flush()
	check(died == 1 and count("Missions.StoryScene") == 0, "switched off, he waits for a scene")
	check(hasPlayed == false, "switched off, his rest is told of a scene")
	SwitchesCore.IsSystemOn = isSystemOn

	newRun(`{faller.Name}, a second of him`, 1)
	startRun()
	boss = toBoss(data)
	hit(players[1], boss, 1e7)
	run(held + 0.2)
	local again = EnemiesService.Spawn(data.Id, vector.create(60, 22, 60), 1, 1, 1)
	local second = bossUp()
	check(again and second, "no second one")
	EnemyWorld:remove(second, Components.Immunity)
	hasPlayed = nil
	hit(players[1], second, 1e7)
	flush()
	check(died == 2 and count("Missions.StoryScene") == 1, "a second of him has his scene again")
	check(hasPlayed == false, "the second's rest is told of a scene")
	lavaFalls = 0
end

on("FossilDig")
newRun("a boss with no ending", 1)
startRun()
for _, data in DataCore.Enemies.All do
	if data.IsBoss and data.Boss and not StoryScenesCore.EndingOf(data.Boss, placed, false) then
		local boss = toBoss(data)
		hit(players[1], boss, 1e7)
		flush()
		check(died == 1 and count("Missions.StoryScene") == 0, `{data.Name} waited`)
		break
	end
end

-- ============================== The entrance ==============================

local BossIntroService = H.require(SERVICES .. "BossIntroService")
for name, data in bossOf do
	on(mapOf[name])
	newRun(`{name} comes`, 2)
	startRun()
	run(PodCore.ARRIVAL_SECONDS + 1)
	local stage = StoryScenesCore.StageOf(data.Boss.EntranceScene, placed)
	check(stage, "no stage on its map")
	local stand = stage * StoryScenesCore.EndsAt(data.Boss.EntranceScene)
	local root = World:get(bodies[players[1]], Components.HumanoidRootPart)
	root.CFrame = CFrame.new(stand.Position + vector.create(2, 3, 1))
	local far = World:get(bodies[players[2]], Components.HumanoidRootPart).Position
	local crowd = {}
	for i = 1, 12 do
		local at = stand:PointToWorldSpace(vector.create(i - 6, 0, 3 * i - 20))
		local _, body = EnemiesService.Spawn(DataCore.Enemies.All[1].Id, at, 1, 1, 1)
		table.insert(crowd, body)
	end
	local armed = 0
	BossIntroService.OnArriving:Connect(function()
		armed = count("Missions.StoryScene")
	end)
	local boss = BossIntroService.Arrive(data.Id, 1, 1)
	check(boss, "he did not come")
	check(armed == 0 and count("Missions.StoryScene") == 1, "told of his armor after his scene")
	check(count("Bosses.Intro") == 0, "his Intro plays too")
	local at = EnemyWorld:get(boss, Components.Position)
	check(vector.magnitude(at - stand.Position) < 0.01, "he stands elsewhere than his scene ends")
	local yaw = EnemyWorld:get(boss, Components.Yaw)
	check(vector.dot(vector.create(math.sin(yaw), 0, math.cos(yaw)), stand.ZVector) > 0.999, "he faces elsewhere")
	local function isClear(p: vector): boolean
		local own = stand:PointToObjectSpace(p)
		return math.abs(own.x) > 14 or own.z < -36.5 or own.z > 29
	end
	check(isClear(root.Position), "a player stands in him")
	check(
		vector.magnitude(World:get(bodies[players[2]], Components.HumanoidRootPart).Position - far) < 0.01,
		"one out of his way was moved"
	)
	for _, body in crowd do
		check(isClear(EnemyWorld:get(body, Components.Position)), "a monster stands in him")
		check(
			EnemyWorld:get(body, Components.AttackWindup) == 0,
			"a monster moved out of his way is still climbing out"
		)
	end
	check(TimeCore.IsCutscene, "the match is not held")
	run(StoryScenesCore.HeldSeconds(data.Boss.EntranceScene) + 0.1)
	check(not TimeCore.IsCutscene and shields == 1, "the fight did not start")
end

-- Come back in the same run: each in its Intro, and down in its Death clip and the match's slow motion, with no scene. The
-- next run is a first time.
for name, data in bossOf do
	on(mapOf[name])
	newRun(`{name} comes twice`, 1)
	startRun()
	run(PodCore.ARRIVAL_SECONDS + 1)
	for time = 1, 2 do
		local scenes, intros = count("Missions.StoryScene"), count("Bosses.Intro")
		local boss = BossIntroService.Arrive(data.Id, 1, 1)
		local isScene = time == 1
		check(count("Missions.StoryScene") - scenes == (if isScene then 1 else 0), `time {time}: its entrance`)
		check(count("Bosses.Intro") - intros == (if isScene then 0 else 1), `time {time}: its Intro`)
		check(TimeCore.IsCutscene, `time {time}: the match is not held`)
		run(30)
		check(not TimeCore.IsCutscene, `time {time}: the fight did not start`)
		EnemyWorld:remove(boss, Components.Immunity)
		scenes = count("Missions.StoryScene")
		slowed = 0
		hit(players[1], boss, 1e7)
		flush()
		check(count("Missions.StoryScene") - scenes == (if isScene then 1 else 0), `time {time}: its ending`)
		check(TimeCore.IsCutscene == isScene, `time {time}: the match held as it falls`)
		check(slowed == (if isScene then 0 else 1), `time {time}: its slow motion`)
		run(30)
		check(not EnemyWorld:contains(boss) and died == time, `time {time}: not dead`)
		check(slowed == (if isScene then 0 else 1), `time {time}: slowed again after its scene`)
	end
	newRun(`{name}, the next run`, 1)
	startRun()
	run(PodCore.ARRIVAL_SECONDS + 1)
	BossIntroService.Arrive(data.Id, 1, 1)
	check(last("Missions.StoryScene") and count("Bosses.Intro") == 0, "no entrance in a new run")
	run(30)
	local next = bossUp()
	EnemyWorld:remove(next, Components.Immunity)
	hit(players[1], next, 1e7)
	flush()
	check(count("Missions.StoryScene") == 2, "no ending in a new run")
	run(30)
end

-- The Queens anywhere but in their cave: as bosses with no scene.
on("FossilDig")
for _, name in { "Queen", "Red" } do
	local data = bossOf[name]
	newRun(`{name} on the dig`, 1)
	startRun()
	run(PodCore.ARRIVAL_SECONDS + 1)
	local boss = BossIntroService.Arrive(data.Id, 1, 1)
	check(boss and count("Bosses.Intro") == 1, "no Intro")
	run(20)
	EnemyWorld:remove(boss, Components.Immunity)
	hit(players[1], boss, 1e7)
	flush()
	check(died == 1 and count("Missions.StoryScene") == 0, "her fall waited for a scene")
end
for _, mission in { "Crystals", "Drill" } do
	newRun(`{mission} on the dig`, 1, mission)
	startRun()
	check(count("Missions.StoryScene") == 0 and count("Cutscenes.Arrival") == 1, "its opening plays off its cave")
end

-- What her endings leave the boss's chests: clear of the ground the stall and the pods take (arenaMap's holds).
on("SpiderCave")
for _, name in { "Queen", "Red" } do
	newRun(`where {name} falls for the match`, 1)
	startRun()
	local boss = toBoss(bossOf[name])
	hit(players[1], boss, 1e7)
	flush()
	local at = EnemyWorld:get(boss, Components.Position)
	check(vector.magnitude(at - vector.create(-37, at.y, 30)) > 26 + 6, `her chests would rise in the stall, {at}`)
	run(30)
end

-- ============================== A client that has not got it all ==============================

on("FossilDig")
local OPENING = EStoryScenes.CrystalOpening
local LENGTH = StoryScenesCore.HeldSeconds(OPENING)
-- What a slow client does, and the seconds after which the scene starts (nil: never).
local SLOW: { { Name: string, Starts: number?, Do: () -> () } } = {
	{
		Name = "says so late",
		Starts = 2,
		Do = function()
			run(2)
			heard["Missions.StoryReady"](players[2], OPENING)
		end,
	},
	{ Name = "never says so", Starts = StoryScenesCore.READY_SECONDS, Do = function() end },
	{
		Name = "has another one",
		Starts = StoryScenesCore.READY_SECONDS,
		Do = function()
			heard["Missions.StoryReady"](players[2], EStoryScenes.CrystalDeath)
		end,
	},
	{
		Name = "leaves",
		Starts = 1,
		Do = function()
			run(1)
			leave(players[2])
		end,
	},
}
for _, slow in SLOW do
	newRun(`a client {slow.Name}`, 2, "TRex")
	areFast = false
	startRun()
	heard["Missions.StoryReady"](players[1], OPENING)
	local from = clock
	check(count("Missions.StoryScene") == 1 and count("Missions.StoryGo") == 0, "it did not wait")
	check(TimeCore.IsCutscene, "the match is not held while it waits")
	slow.Do()
	run((slow.Starts :: number) - (clock - from) + 0.1)
	check(count("Missions.StoryGo") == 1, "it does not start")
	local began = last("Missions.StoryGo")
	check(began and math.abs(began.At - from - slow.Starts :: number) < 0.11, "it starts at another time")
	run(LENGTH - 0.4)
	check(count("Cutscenes.Arrival") == 0, "the scene is cut short by its wait")
	run(0.6)
	check(count("Cutscenes.Arrival") == 1 and count("Missions.StoryGo") == 1, "it outlasts its end")
	areFast = true
end

newRun("a client under its loading screen", 2, "TRex")
areFast = false
isAway[players[2]] = true
startRun()
heard["Missions.StoryReady"](players[1], OPENING)
run(0.1)
check(count("Missions.StoryGo") == 1, "the squad waits for one who cannot see it")
areFast = true

for _, wasTimedOut in { false, true } do
	newRun(`an ending skipped as it waits, {wasTimedOut}`, 1)
	startRun()
	areFast = false
	local data = bossOf.Crystal
	local boss = toBoss(data)
	hit(players[1], boss, 1e9)
	flush()
	check(count("Missions.StoryScene") == 1 and count("Missions.StoryGo") == 0 and died == 0, "it did not wait")
	run(1)
	skip()
	if wasTimedOut then heard["Missions.StoryReady"](players[1], data.Boss.EndingScene) end
	run(SKIP + 0.1)
	check(died == 1 and not TimeCore.IsCutscene, "skipped as it waited, and its boss stands")
	run(StoryScenesCore.READY_SECONDS)
	check(count("Missions.StoryGo") == 0 and not TimeCore.IsCutscene, "a skipped scene starts")
	areFast = true
end

-- ============================== Bravo's hug, before a rest ==============================

on("FossilDig")
local bravoHug = H.require("ReplicatedStorage/Shared/Utils/bravoHug")
local HUG = "Missions.BravoHug"
-- The squad of `size` and the Broken T-Rex put down, past his ending: the rest is owed as the wave he fell in clears.
local function toHug(name: string, size: number, isOut: boolean)
	newRun(name, size)
	isWhole = isOut
	startRun()
	local data = bossOf.Broken
	local boss = toBoss(data)
	hit(players[1], boss, 1e7)
	flush()
	check(TimeCore.IsCutscene and count(HUG) == 0, "the hug came over his ending")
	run(StoryScenesCore.HeldSeconds(data.Boss.EndingScene) - 0.1)
	check(count(HUG) == 0 and restsOpened == 0, "a rest under his ending")
	run(0.2)
	RoundService.Stop()
	RoundService.State = RoundService.ERoundState.Fighting
	RoundService.Rest()
	check(restsOpened == 1, "no rest after him")
end

toHug("the four are not all out", 2, false)
run(0.1)
check(count("Rest.Started") == 1 and count("Rest.Pods") == 1 and count(HUG) == 0, "no plain rest")
run(bravoHug.AFTER + 1)
check(count(HUG) == 0, "a hug with somebody still shut in")

toHug("the four are all out", 3, true)
run(bravoHug.AFTER - 0.2)
check(count(HUG) == 0 and count("Rest.Started") == 0 and count("Rest.Pods") == 0, "it did not wait its moment")
check(RestService.IsResting(), "the wait for it is no rest")
run(0.4)
check(count(HUG) == 1 and TimeCore.IsCutscene, "no hug")
check(#last(HUG).Args[1] == 3 and last(HUG).Args[1][1] == players[1], "not the whole squad in it, in their order")
run(bravoHug.SECONDS - 0.4)
check(count("Rest.Started") == 0 and count("Rest.Pods") == 0, "the pods came down under it")
run(0.6)
check(count("Rest.Started") == 1 and count("Rest.Pods") == 1 and not TimeCore.IsCutscene, "no rest after it")
-- Another rest of the same run has none.
RoundService.EndRest()
run(0.1)
RoundService.State = RoundService.ERoundState.Fighting
RoundService.Rest()
run(0.1)
check(count(HUG) == 1, "played twice in a run")

toHug("the hug skipped", 2, true)
run(bravoHug.AFTER + 2)
heard["Cutscenes.VoteSkip"](players[1])
run(0.5)
check(count("Rest.Started") == 0, "one of two skipped it")
heard["Cutscenes.VoteSkip"](players[2])
run(SKIP + 0.1)
check(count("Rest.Started") == 1 and not TimeCore.IsCutscene, "skipped, and no rest")

toHug("somebody leaves under the hug", 2, true)
run(bravoHug.AFTER + 1)
heard["Cutscenes.VoteSkip"](players[1])
leave(players[2])
run(SKIP + 0.2)
check(count("Rest.Started") == 1, "the last to skip left, and the rest waits for ever")

toHug("somebody joins under the hug", 1, true)
run(bravoHug.AFTER + 1)
join()
check(count("Rest.Started") == 0, "a joiner was told of a rest that is not on")
run(bravoHug.SECONDS)
check(count("Rest.Started") == 1 and #last("Rest.Pods").Args[1] == 2, "no pod for who joined")

toHug("down in it", 2, true)
down(players[2])
run(bravoHug.AFTER + 1)
check(#last(HUG).Args[1] == 2, "who is down is left out of it")
run(bravoHug.SECONDS)
check(count("Rest.Started") == 1, "no rest")

for _, wait in { 0.5, bravoHug.AFTER + 2 } do
	toHug(`restarted {wait} s in`, 1, true)
	run(wait)
	isWhole = false
	local hugs = count(HUG)
	restart()
	run(bravoHug.SECONDS + 1)
	check(count(HUG) == hugs and count("Rest.Started") == 0, "the last run's hug or rest came in this one")
	check(not RestService.IsResting(), "it is still waiting")
end

toHug("the clocks let go of it", 1, true)
run(bravoHug.AFTER + 1)
TimeCore.Reset()
run(0.2)
check(count("Rest.Started") == 1, "the rest waits for a scene that is gone")

toHug("everybody taken out by the console", 1, true)
run(bravoHug.AFTER + 1)
check(RestService.ExtractAll(), "not taken out")
run(0.2)
check(count("Rest.Started") == 0 and count("Cutscenes.Extraction") == 1, "a rest opened under the lift-off")

on("SpiderCave")
newRun("a map with no place for it", 1)
isWhole = true
startRun()
run(PodCore.ARRIVAL_SECONDS + 1)
RoundService.Rest()
run(0.1)
check(count(HUG) == 0 and count("Rest.Started") == 1, "no plain rest")
check(RestService.ShowHug() ~= nil, "shown where it has no place")

on("FossilDig")
newRun("the hug by itself", 1)
isWhole = false
startRun()
run(PodCore.ARRIVAL_SECONDS + 1)
check(RestService.ShowHug() == nil and count(HUG) == 1 and TimeCore.IsCutscene, "the console's does not play")
check(RestService.ShowHug() ~= nil, "played twice at once")
run(bravoHug.SECONDS + 0.2)
check(not TimeCore.IsCutscene and count("Rest.Started") == 0, "it left a rest behind it")

-- ============================== The console ==============================

local function bossesUp(): number
	local up = 0
	for _ in EnemyWorld:query(Tags.Boss) do
		up += 1
	end
	return up
end

on("FossilDig")
newRun("the console", 1)
startRun()
check(StoryScenesService.Play("brokenending") ~= nil, "played under the arrival")
run(PodCore.ARRIVAL_SECONDS + 1)
for _, scene in StoryScenesService.Names() do
	local before = count("Missions.StoryScene")
	if not StoryScenesCore.PlaysOn(EStoryScenes[scene], placed) then
		check(StoryScenesService.Play(scene) ~= nil, `{scene} played off its map`)
		on("SpiderCave")
	end
	local why = StoryScenesService.Play(string.lower(scene))
	check(why == nil and count("Missions.StoryScene") == before + 1, `{scene}: {why}`)
	check(StoryScenesService.Play(scene) ~= nil, `{scene} played twice at once`)
	local isEntrance = string.find(scene, "Entrance") ~= nil
	check(bossesUp() == (if isEntrance then 1 else 0), `{scene}: {bossesUp()} bosses under it`)
	run(StoryScenesCore.HeldSeconds(EStoryScenes[scene]) + 0.1)
	check(not TimeCore.IsCutscene, `{scene} holds the match`)
	check(bossesUp() == 0, `{scene} left its boss behind`)
end
check(StoryScenesService.Play("nothing") ~= nil, "a scene of no name")
check(count("Cutscenes.Arrival") == 1 and died == 0, "a scene of the console's changed the run")

for _, line in warned do
	print("warned:", line)
end
print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
