-- When the missions' story scenes play and what waits for them, on the real StoryScenesService, CutsceneService,
-- BossIntroService, RoundService, EnemiesService, PodService, RestService, MatchService and clock: a squad lands after its
-- opening, a boss with an entrance comes in it with nobody in his way, and one with an ending falls in it: the scene
-- first, then every reward once, whatever happens under it (the killer gone, everybody down, a skip, a restart, a nuke,
-- somebody joining). Run after changing any of them:
--   lune run tools/lune/storyscenes.luau "$PWD"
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
	local turn = frameOf(
		vector.zero,
		vector.create(x.x, y.x, z.x),
		vector.create(x.y, y.y, z.y),
		vector.create(x.z, y.z, z.z)
	)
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
	if not qw then
		return frameOf(at, vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1))
	end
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
local function network()
	local function side(isServer: boolean)
		return setmetatable({}, {
			__index = function(domains, domain: string)
				local events = setmetatable({}, {
					__index = function(list, name: string)
						local full = `{domain}.{name}`
						local function out(...)
							table.insert(sent, { Name = full, Args = { ... }, At = clock })
						end
						local event = {
							FireAll = out,
							Fire = function(_, ...)
								out(...)
							end,
							FireList = function(_, ...)
								out(...)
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
		if message.Name == name then found += 1 end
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

local players: { any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return table.clone(players)
	end,
})
for _, name in { "AdService", "ServerStorage", "HttpService", "TeleportService" } do
	H.StubService(name, quiet({ TeleportInitFailed = { Connect = function() end } }))
end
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
for _, name in {
	"AnalyticsEventsService",
	"EquipmentService",
	"EquipmentTricksService",
	"LeaderboardService",
	"PurchasesService",
	"ShopService",
} do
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
for _, name in {
	"AOIService",
	"DefenseService",
	"EnemyAttacksService",
	"EnemyMovementService",
	"EquipmentDropsService",
	"EventsService",
	"FeatsService",
	"MutationService",
	"RelicsService",
	"RunAnalyticsService",
	"TutorialService",
	"UpgradesService",
	"WeaponPadService",
	"WeaponService",
	"StallService",
} do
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
	Kept = function() end,
	KeptBeside = function() end,
	Rest = function(body)
		return CFrame.new(body)
	end,
})
for _, name in { "abilitiesArena", "tricksArena", "mapRoom" } do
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
H.Stub(UTILS .. "arenaMap", {
	Placed = function()
		return "FossilDig"
	end,
	Place = function() end,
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
H.Stub("ReplicatedStorage/GlobalShared/Utils/playerPresence", { WaitAsync = function() end })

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
		if CharacterService.IsAlive(player) then n += 1 end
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
			standBody(player, vector.create(0, 25, 0))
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

-- ============================== The services themselves ==============================

H.Rewrite["ReplicatedStorage/Shared/Core/PodCore"] = function(source: string): string
	return (string.gsub(source, "PodCore%.FOOT%.Magnitude", "vector.magnitude(PodCore.FOOT)"))
end
local TimeCore = H.require("ReplicatedStorage/GlobalShared/Core/TimeCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
local PodCore = H.require("ReplicatedStorage/Shared/Core/PodCore")
local EnemiesCore = H.require("ReplicatedStorage/Shared/Core/EnemiesCore")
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
local MatchService = H.require(SERVICES .. "MatchService")
MatchService.MapName = "FossilDig"

local bossOf: { [string]: any } = {}
for _, data in DataCore.Enemies.Every do
	local kit = data.Boss
	if not kit then continue end
	if kit.EndingScene == EStoryScenes.BrokenEnding then bossOf.Broken = data end
	if kit.EndingScene == EStoryScenes.CrystalDeath then bossOf.Crystal = data end
end

-- Told of every boss down that pays, and of every rest.
local died, restsOpened = 0, 0
EnemiesService.OnEnemyDied:Connect(function(_, data)
	if data.IsBoss then died += 1 end
end)
RoundService.OnRestStarted:Connect(function()
	restsOpened += 1
end)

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
	standBody(player, vector.create(4 * nextUserId, 25, 0))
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
local function newRun(name: string, size: number, mission: string?)
	where = name
	while players[1] do
		leave(players[1])
	end
	StoryScenesService.Reset()
	RoundService.Stop()
	RestService.Reset()
	EnemiesService.ClearAll()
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
	local instanceId, entity =
		EnemiesService.Spawn(data.Id, vector.create(60, 22, 60), 1, 1, 1)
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
run(StoryScenesCore.Seconds(EStoryScenes.CrystalOpening) - 0.2)
check(count("Cutscenes.Arrival") == 0, "the pods came before its end")
check(RoundService.State == RoundService.ERoundState.Idle, "the countdown began under it")
run(0.4)
check(count("Cutscenes.Arrival") == 1 and count("Cutscenes.Skipped") == 1, "no arrival cut to its last beat")
check(TimeCore.IsCutscene, "the last beat does not hold the match")
run(TAIL + 0.1)
check(not TimeCore.IsCutscene, "the match is still held")
check(RoundService.State == RoundService.ERoundState.Preparing and RoundService.Round == 1, "no first countdown")

newRun("an opening skipped", 2, "TRex")
startRun()
run(2)
heard["Cutscenes.VoteSkip"](players[1])
run(1)
check(count("Cutscenes.Arrival") == 0, "one of two skipped it")
heard["Cutscenes.VoteSkip"](players[2])
run(SKIP + 0.1)
check(count("Cutscenes.Arrival") == 1 and count("Cutscenes.Skipped") == 2, "no arrival after the skip")
run(TAIL + 0.1)
check(not TimeCore.IsCutscene and RoundService.Round == 1, "the run did not begin")

newRun("beaten before", 2, "TRex")
for _, player in players do
	profiles[player].DifficultyBest = { [MapsCore.DifficultyKey("TRex", "Normal")] = MapsCore.BossBest(1) }
end
startRun()
check(count("Missions.StoryScene") == 0 and count("Cutscenes.Arrival") == 1, "all have beaten him, and it played")
newRun("one has not", 2, "TRex")
profiles[players[1]].DifficultyBest = { [MapsCore.DifficultyKey("TRex", "Hard")] = MapsCore.BossBest(2) }
startRun()
check(count("Missions.StoryScene") == 1, "one has not beaten him, and it did not play")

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
run(StoryScenesCore.Seconds(EStoryScenes.CrystalOpening))
check(count("Cutscenes.Arrival") == 1, "somebody joined, and nobody landed")
check(#last("Cutscenes.Arrival").Args[1] == 2, "who joined has no pod")

newRun("restarted under the opening", 1, "TRex")
startRun()
run(2)
restart()
run(StoryScenesCore.Seconds(EStoryScenes.CrystalOpening) + 0.2)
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

for name, data in bossOf do
	local seconds = StoryScenesCore.Seconds(data.Boss.EndingScene)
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
	MatchService.Nuke(players[1])
	run(4)
	check(StoryScenesService.IsEnding() and died == 0, "the nuke went past his scene")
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

newRun("a boss with no ending", 1)
startRun()
for _, data in DataCore.Enemies.All do
	if data.IsBoss and data.Boss and not data.Boss.EndingScene then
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
	newRun(`{name} comes`, 2)
	startRun()
	run(PodCore.ARRIVAL_SECONDS + 1)
	local stage = StoryScenesCore.StageOf(data.Boss.EntranceScene, "FossilDig")
	check(stage, "no stage on the dig")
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
	check(vector.magnitude(World:get(bodies[players[2]], Components.HumanoidRootPart).Position - far) < 0.01, "one out of his way was moved")
	for _, body in crowd do
		check(isClear(EnemyWorld:get(body, Components.Position)), "a monster stands in him")
	end
	check(TimeCore.IsCutscene, "the match is not held")
	run(StoryScenesCore.Seconds(data.Boss.EntranceScene) + 0.1)
	check(not TimeCore.IsCutscene and shields == 1, "the fight did not start")
end

-- ============================== The console ==============================

newRun("the console", 1)
startRun()
check(StoryScenesService.Play("brokenending") ~= nil, "played under the arrival")
run(PodCore.ARRIVAL_SECONDS + 1)
for _, scene in StoryScenesService.Names() do
	local before = count("Missions.StoryScene")
	local why = StoryScenesService.Play(string.lower(scene))
	check(why == nil and count("Missions.StoryScene") == before + 1, `{scene}: {why}`)
	check(StoryScenesService.Play(scene) ~= nil, `{scene} played twice at once`)
	run(StoryScenesCore.Seconds(EStoryScenes[scene]) + 0.1)
	check(not TimeCore.IsCutscene, `{scene} holds the match`)
end
check(StoryScenesService.Play("nothing") ~= nil, "a scene of no name")
check(count("Cutscenes.Arrival") == 1 and died == 0, "a scene of the console's changed the run")

for _, line in warned do
	print("warned:", line)
end
print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
