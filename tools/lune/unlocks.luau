-- What opens a mission's difficulty (MapsCore.UNLOCK_BOSSES), on the real RoundService: reaching a boss's wave opens nothing,
-- killing the boss does at once, before its wave is paid, for everybody there; a boss taken away with a lost run opens
-- nothing, and neither does one of another mission or of a run with none. Run after changing the unlocks or how a wave is cleared:
--   lune run tools/lune/unlocks.luau "$PWD"
local process = require("@lune/process")
local Vector3 = require("@lune/roblox").Vector3
local H = require("./harness")(process.args[1])

local checks, failed = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {what}`)
end

-- Whatever else RoundService asks of: any field of it is itself, calling it gives nothing, and it holds nothing.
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
})
-- A world whose queries give `rows` (an entity and its values).
local function worldOf(rows: { { any } })
	local query: any = {}
	query.with = function()
		return query
	end
	query.cached = query.with
	setmetatable(query, {
		__iter = function()
			local index = 0
			return function()
				index += 1
				if rows[index] then return table.unpack(rows[index]) end
				return nil
			end
		end,
	})
	return {
		query = function()
			return query
		end,
		get = function() end,
		set = function() end,
	}
end

local function signal()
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

local players: { any } = {}
local profiles: { [any]: any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return players
	end,
})
H.Stub("ReplicatedStorage/Packages/Ignis", {
	Register = function(module)
		return module
	end,
})
H.Stub("ReplicatedStorage/Packages/Signal", { new = signal })
H.Stub("ReplicatedStorage/Packages/jecs", silent)
H.Stub("ServerScriptService/GlobalServer/Network", silent)
-- Who was told of a difficulty opened, and which, since last asked.
local told: { string } = {}
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", {
	Server = {
		Achievements = {
			DifficultyOpened = {
				Fire = function(player, index: number)
					table.insert(told, `{player.Name} {index}`)
				end,
			},
		},
	},
})
local function news(): string
	local text = table.concat(told, ", ")
	table.clear(told)
	return text
end

local GLOBAL = "ServerScriptService/GlobalServer/"
H.Stub(GLOBAL .. "Services/DatabaseService", {
	Get = function(player)
		return profiles[player]
	end,
	Update = function(player, mutate)
		return mutate(profiles[player])
	end,
})
H.Stub(GLOBAL .. "Utils/prizes", { AddXp = function() end })
-- Nothing bought in these runs: the records' board figures rise with them.
H.Stub(GLOBAL .. "Services/PurchasesService", {
	HasSoldForRun = function()
		return false
	end,
})
H.Stub(GLOBAL .. "Utils/runCheats", {
	IsMarked = function()
		return false
	end,
})

local SERVER = "ServerScriptService/Server/"
for _, name in { "AOIService", "CharacterService", "EnemyMovementService", "NavService" } do
	H.Stub(`{SERVER}Services/{name}`, silent)
end
H.Stub(SERVER .. "Utils/passives", silent)
H.Stub(SERVER .. "Utils/upgradeStats", {
	Get = function()
		return 0
	end,
})
H.Stub(SERVER .. "Services/EconomyService", {
	AddGold = function() end,
	AddGameplayGems = function(_, gems)
		return gems
	end,
})
-- Every wave body standing, and the boss once it is up.
local bodies: { any } = {}
local arrived: any = nil
H.Stub(SERVER .. "Services/BossIntroService", {
	Arrive = function()
		arrived = { Name = "boss" }
		return arrived
	end,
})
local EnemiesService = {
	OnEnemyDied = signal(),
	OnEnemyRemoving = signal(),
	HasRoom = function()
		return true
	end,
	CountOf = function()
		return 0
	end,
	Room = function(enemyData)
		return enemyData
	end,
	ShowToEveryone = function() end,
	IsBlastRolling = function(): boolean
		return false
	end,
	Spawn = function()
		local body = {}
		table.insert(bodies, body)
		return #bodies, body
	end,
}
H.Stub(SERVER .. "Services/EnemiesService", EnemiesService)
local ECS = "ReplicatedStorage/GlobalShared/ECS/"
H.Stub(ECS .. "Components", silent)
H.Stub(ECS .. "Tags", silent)
H.Stub(ECS .. "Worlds/EnemyWorld", worldOf({}))
-- One body standing, so the waves have somebody to come at; nobody's, so the pacing director has nobody to pace.
H.Stub(ECS .. "Worlds/World", worldOf({ { 1, { Position = Vector3.zero }, 1 } }))
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function() end)
local TimeCore = {
	GameClock = 0,
	IsPaused = false,
	GetDeltaTime = function(dt: number)
		return dt
	end,
}
H.Stub("ReplicatedStorage/GlobalShared/Core/TimeCore", TimeCore)
H.Stub("ReplicatedStorage/Shared/Core/ArenaCore", { FlatY = 0, OnBaked = { Connect = function() end } })
H.Stub("ReplicatedStorage/Shared/Core/EnemiesCore", {
	EnemiesSpatialHash = { Records = {}, QueryRadius = function() end },
	HasModel = function()
		return true
	end,
})

local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local RoundService = H.require(SERVER .. "Services/RoundService")
local MAP = MapsCore.LIST[1].Name

local MISSION, OTHER = "Crystals", "Drill"

local function opens(player: any, mission: string?): string
	local names = {}
	for _, difficulty in MapsCore.DIFFICULTIES do
		if MapsCore.IsDifficultyOpen(profiles[player], mission or MISSION, difficulty) then
			table.insert(names, difficulty)
		end
	end
	return table.concat(names, " ")
end

local function newPlayer(): any
	local player = { Name = `player{#players + 1}` }
	profiles[player] = { Records = {}, Settings = {}, Entitlements = {}, Level = 1 }
	table.insert(players, player)
	return player
end

local function run(seconds: number)
	for _ = 1, seconds * 10 do
		TimeCore.GameClock += 0.1
		H.step(0.1)
	end
end

-- A body killed, or only taken out.
local function remove(body: any, isKilled: boolean)
	EnemiesService.OnEnemyRemoving:Fire(body, isKilled)
end

-- A run on `difficulty` brought to boss wave `round`, its bodies killed and its boss up.
local function bossUp(difficulty: string, round: number)
	arrived = nil
	table.clear(bodies)
	RoundService.MapName, RoundService.Difficulty = MAP, difficulty
	RoundService.MissionName = MISSION
	RoundService.RecordKey = MapsCore.RecordKey(MAP, #players)
	RoundService.JumpTo(round)
	run(RoundCore.PREPARE_SECONDS + 15)
	check(#bodies == RoundCore.GetCount(round, #players), `{difficulty} {round}: {#bodies} bodies came`)
	for _, body in bodies do
		remove(body, true)
	end
	run(RoundCore.BOSS_ARRIVE_SECONDS + 1)
	check(arrived ~= nil, `{difficulty} {round}: no boss came`)
end

local ace = newPlayer()
local every = MapsCore.BOSS_EVERY
check(opens(ace) == "Normal", `a new player opens {opens(ace)}`)

bossUp("Normal", every)
check(opens(ace) == "Normal", "reaching the first boss opened Hard")
-- What a mission's goal asks before it brings the pods (MissionsService): they wait for a first boss still to fall.
check(not RoundService.IsPastBoss(), "the first boss, up, counts as gone")
-- The run is lost: its bodies are taken out, then it stops (MatchService).
remove(arrived, false)
check(opens(ace) == "Normal", "a lost run opened Hard")
check(news() == "", "and told somebody")

bossUp("Normal", every)
local friend = newPlayer()
RoundService.OnPlayerConnected(friend)
remove(arrived, true)
check(opens(ace) == "Normal Hard", `the first boss on Normal opens {opens(ace)}`)
check(RoundService.IsPastBoss(), "the first boss, killed, is not gone")
check(opens(friend) == "Normal Hard", `and for who came in late, {opens(friend)}`)
run(1)
local first = news()
check(first == "player1 2, player2 2", `Hard was told as "{first}"`)

bossUp("Normal", 2 * every)
remove(arrived, true)
check(opens(ace) == "Normal Hard", `the second boss on Normal opens {opens(ace)}`)
check(news() == "", "a difficulty already open was told again")
bossUp("Hard", every)
remove(arrived, true)
run(1)
check(opens(ace) == "Normal Hard", `the first boss on Hard opens {opens(ace)}`)
bossUp("Hard", 2 * every)
check(opens(ace) == "Normal Hard", "reaching the second boss on Hard opened Nightmare")
remove(arrived, true)
check(opens(ace) == "Normal Hard Nightmare", `the second boss on Hard opens {opens(ace)}`)
local second = news()
check(second == "player1 3, player2 3", `Nightmare was told as "{second}"`)
bossUp("Nightmare", 2 * every)
remove(arrived, true)
check(opens(ace) == "Normal Hard Nightmare Hell", `the second boss on Nightmare opens {opens(ace)}`)
run(1)
check(profiles[ace].DifficultyBest[MapsCore.DifficultyKey(MISSION, "Nightmare")] == 2 * every, "and the clear kept it")

-- Each mission has a ladder of its own.
check(opens(ace, OTHER) == "Normal", `Crystals opened {opens(ace, OTHER)} on the drill`)
news()
bossUp("Normal", every)
RoundService.MissionName = OTHER
remove(arrived, true)
check(opens(ace, OTHER) == "Normal Hard", `the drill's first boss opens {opens(ace, OTHER)} on it`)
check(news() == "player1 2, player2 2", "and was not told")
bossUp("Hard", 2 * every)
RoundService.MissionName = nil
local before = opens(ace, OTHER)
remove(arrived, true)
check(opens(ace, OTHER) == before, "a run with no mission opened a difficulty")

-- Only the next one says what it asks.
local fresh = { 0, 0, 0, 0 }
for index = 3, #MapsCore.DIFFICULTIES do
	local words = MapsCore.DifficultyRequirementText(index, fresh)
	check(words == "Unlock Hard on this mission first", `{index} gives itself away: {words}`)
end
check(string.find(MapsCore.DifficultyRequirementText(3, { every, 0, 0, 0 }), "second boss") ~= nil, "Nightmare is told")

local all = { 2 * every, 2 * every, 2 * every, 0 }
for index = 2, #MapsCore.DIFFICULTIES do
	local words =
		`{MapsCore.DifficultyRequirementText(index, all)} | {table.concat({ MapsCore.DifficultyCardText(index) }, " ")}`
	check(not string.find(words, "nil"), `no word for a boss: {words}`)
	print(words)
end
print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
