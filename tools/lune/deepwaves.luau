-- The run's waves and bosses on the real RoundService (WayCore, and DeepCore past wave 20), its bodies killed one after another at a pace: that its bosses come on
-- waves 20, 40, 60, 80 and 100 and nowhere else, each as his wave opens, skipping or not, that a slow player's waves are smaller and pay
-- the same, that every stay's are tougher and no boss's blow is, that past 100 a rest comes every 20 waves with no boss, that
-- with the gate off the bosses are on every 20th wave too, the first one soon whoever plays, and that each monster is in the wave it starts on. Run after changing RoundService's waves, WayCore's or DeepCore's numbers:
--   lune run tools/lune/deepwaves.luau "$PWD"
-- PLAYERS=2 to 4 plays a squad of the model's players, for how many are up through each giant's fight alone.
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
for _, name in { "CharacterService", "EnemyMovementService", "NavService" } do
	H.Stub(`{SERVER}Services/{name}`, silent)
end
H.Stub(SERVER .. "Utils/passives", {
	Get = function()
		return 0
	end,
})
H.Stub(SERVER .. "Utils/upgradeStats", {
	Get = function()
		return 0
	end,
})
local gold = 0
H.Stub(SERVER .. "Services/EconomyService", {
	AddGold = function(_, amount)
		gold += amount
	end,
	AddGameplayGems = function(_, gems)
		return gems
	end,
})
-- Every wave body standing, and the boss once it is up.
local bodies: { any } = {}
local arrived: any = nil
-- How many were taken off the map again, owed (RoundService's thinCrowd), how many of them went under the floor for it, and how
-- many most in one step.
local gone, sunk, sunkAt, sunkNow, sunkMost = 0, 0, 0, 0, 0
H.Stub(SERVER .. "Services/BossIntroService", {
	Arrive = function(dataId, health, damage)
		arrived = { Name = "boss", DataId = dataId, Health = health, Damage = damage }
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
	MAX_ALIVE = 600,
	IsBlastRolling = function(): boolean
		return false
	end,
	Spawn = function(dataId, _, health, damage)
		local body = { DataId = dataId, Health = health, Damage = damage }
		table.insert(bodies, body)
		body.Id = #bodies
		return #bodies, body
	end,
}
function EnemiesService.GetCount(): number
	return #bodies
end
-- Every other body is in somebody's view, and one in ten is nearly dead.
H.Stub(SERVER .. "Services/AOIService", {
	IsShown = function()
		return true
	end,
	IsSeen = function(instanceId: number)
		return instanceId % 2 == 0
	end,
})
H.Stub(SERVER .. "Services/EnemiesService", EnemiesService)
local ECS = "ReplicatedStorage/GlobalShared/ECS/"
-- Each by its own name, so a body can be asked for one.
H.Stub(
	ECS .. "Components",
	setmetatable({}, {
		__index = function(_, name)
			return name
		end,
	})
)
H.Stub(ECS .. "Tags", silent)
local enemyWorld = worldOf({})
H.Stub(ECS .. "Worlds/EnemyWorld", enemyWorld)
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
	BURROW_SECONDS = 1.2,
	ViewSphere = function()
		return vector.create(2, 3, 0)
	end,
	HasModel = function()
		return true
	end,
})

local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local RoundService = H.require(SERVER .. "Services/RoundService")

local DeepCore = H.require("ReplicatedStorage/Shared/Core/DeepCore")
local WayCore = H.require("ReplicatedStorage/Shared/Core/WayCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local MAP = "SpiderCave"
enemyWorld.get = function(_, body, name)
	-- A boss is only his going here.
	if body.Name == "boss" then return nil end
	if name == "Data" then return DataCore.Enemies.ById[body.DataId] end
	if name == "InstanceId" then return body.Id end
	if name == "Position" then return vector.create(100, 0, 0) end
	if name == "MaxHealth" then return 100 end
	return if name == "CurrentHealth" then (if (body.Id or 1) % 10 == 0 then 20 else 100) else nil
end
function EnemiesService.Burrow(body)
	body.IsUnder = true
	sunk += 1
	sunkNow = if sunkAt == TimeCore.GameClock then sunkNow + 1 else 1
	sunkAt = TimeCore.GameClock
	sunkMost = math.max(sunkMost, sunkNow)
end
function EnemiesService.Remove(body)
	check(body.IsUnder or body.Id % 2 == 1, "a body in view is gone from where it stands")
	check(body.Id % 10 ~= 0, "a body nearly dead is taken back")
	body.IsGone = true
	gone += 1
	EnemiesService.OnEnemyRemoving:Fire(body, false)
end

local SQUAD = tonumber(process.env.PLAYERS) or 1
for index = 1, SQUAD do
	local one = { Name = `player{index}` }
	profiles[one] = { Records = {}, Settings = {}, Entitlements = {}, Level = 1 }
	table.insert(players, one)
end
local player = players[1]

local rests: { number } = {}
RoundService.OnRestStarted:Connect(function(round: number)
	table.insert(rests, round)
end)

local DT = 0.1
local function kill(body: any)
	EnemiesService.OnEnemyDied:Fire(vector.zero, DataCore.Enemies.ById[body.DataId], player)
	EnemiesService.OnEnemyRemoving:Fire(body, true)
end

-- A run to `last`, `slowness` times the model's seconds a wave. Its bosses: the round each came in, the share of his wave's
-- bodies dead by then; every wave's bodies, Gold and seconds.
-- `isSmall`: the crowd is kept small under a giant, as his tide does (DeepService/Tide).
local function play(last: number, slowness: number, isDeep: boolean, isSmall: boolean?)
	DeepCore.Forced = isDeep
	RoundService.MapName, RoundService.Difficulty, RoundService.MissionName = MAP, "Normal", "Crystals"
	RoundService.RecordKey = MapsCore.RecordKey(MAP, 1)
	table.clear(rests)
	table.clear(bodies)
	arrived, gold, gone = nil, 0, 0
	RoundService.JumpTo(1)
	local out = { Bosses = {}, Waves = {}, Rests = rests, Seconds = 0 }
	out.Up, out.Came = {}, 0
	local thinnedAt: number?, pouringAt: number? = nil, nil
	local killed, bossUntil, owed = 0, math.huge, 0
	local round = 0
	while RoundService.Round <= last do
		if RoundService.Round ~= round then
			local wave = out.Waves[round]
			if wave then wave.Gold = gold - wave.Gold end
			round = RoundService.Round
			out.Waves[round] = { From = TimeCore.GameClock, Gold = gold, Bodies = 0, First = #bodies, Gone = gone }
		end
		TimeCore.GameClock += DT
		local came = #bodies
		local due = if isSmall and thinnedAt == nil then RoundService.BossDue() else nil
		if due and due > 1 then
			-- The tide's word (DeepService/Tide): the crowd over the cap is gone within 3.6 s, and he comes after 5.
			thinnedAt = TimeCore.GameClock
			RoundService.HoldBossArrival(true, "Tide")
			local most, every = DeepCore.TideAlive(due, SQUAD)
			RoundService.CapPour(most, every, 3.6)
		end
		if thinnedAt and not arrived and TimeCore.GameClock >= thinnedAt + 3.4 then
			RoundService.HoldBossArrival(false, "Tide")
		end
		H.step(DT)
		if arrived and bossUntil ~= math.huge then
			local up = 0
			for index = killed + 1, #bodies do
				if not bodies[index].IsGone then
					up += 1
				end
			end
			table.insert(out.Up, {
				Round = round,
				Count = up,
				Owed = RoundCore.GetCount(round, SQUAD)
					- (#bodies - out.Waves[round].First - (gone - out.Waves[round].Gone)),
			})
			if #bodies > came then
				out.Came += 1
			end
		end
		if pouringAt then
			if TimeCore.GameClock >= pouringAt then
				pouringAt = nil
				RoundService.CapPour(nil)
			else
				check(#bodies == came, "a body comes in while the lava falls")
			end
		end
		local wave = out.Waves[RoundService.Round]
		if wave then wave.Bodies = #bodies - wave.First - (gone - wave.Gone) end
		if RoundService.State == RoundService.ERoundState.Resting then
			RoundService.EndRest()
			continue
		end
		-- As many a second as the model's player kills of a whole wave, `slowness` times slower.
		if killed < #bodies then
			owed += DT * RoundCore.GetCount(round, SQUAD) / (WayCore.ModelSeconds(round, DeepCore.Forced == true) * slowness)
			while owed >= 1 and killed < #bodies do
				killed += 1
				if bodies[killed].IsGone then continue end
				owed -= 1
				kill(bodies[killed])
			end
		else
			owed = 0
		end
		if arrived and bossUntil == math.huge then
			bossUntil = TimeCore.GameClock + 40
			table.insert(out.Bosses, {
				Round = round,
				DataId = arrived.DataId,
				Dead = (killed - wave.First) / math.max(RoundCore.GetCount(round, SQUAD), 1),
				Damage = arrived.Damage,
				At = TimeCore.GameClock,
			})
		end
		if TimeCore.GameClock >= bossUntil then
			local boss = arrived
			arrived, bossUntil = nil, math.huge
			if thinnedAt then
				thinnedAt, pouringAt = nil, TimeCore.GameClock + 12
				RoundService.CapPour(0)
			end
			EnemiesService.OnEnemyRemoving:Fire(boss, true)
		end
		if TimeCore.GameClock - out.Waves[round].From > 2000 then
			check(false, `wave {round} never ends`)
			break
		end
	end
	return out
end

local function roundsOf(run): string
	local list = {}
	for _, boss in run.Bosses do
		table.insert(list, boss.Round)
	end
	return table.concat(list, " ")
end

-- With the crowd kept small under a giant, as his tide does (DeepCore.TideAlive), and without.
local capped = play(85, 1, true, true)
local free = play(85, 1, true)
check(capped.Came > 0, "nobody comes for who is killed while he is up")
local paidSmall, paidFree = 0, 0
for at = 1, 80 do
	local few, all = capped.Waves[at].Bodies, free.Waves[at].Bodies
	-- Whole, but for the time a giant's own wave took to pour in after him, which the next ones are sized by (WayCore.WaveShare).
	check(math.abs(few / all - 1) <= 0.06, `wave {at} has {few} bodies with the crowd kept small and {all} without`)
	paidSmall += capped.Waves[at].Gold
	paidFree += free.Waves[at].Gold
end
check(math.abs(paidSmall / paidFree - 1) < 0.05, `80 waves pay {paidSmall / paidFree} of what they do without`)
print(
	`the crowd kept small: 80 waves pay {math.round(paidSmall / paidFree * 1000) / 10}%; {sunk} went under, {sunkMost} in one step at most`
)
for _, at in { 40, 60, 80 } do
	local most, first = 0, nil
	for _, one in capped.Up do
		if one.Round ~= at then continue end
		first = first or one.Count
		most = math.max(most, one.Count)
	end
	local plain = nil
	for _, one in free.Up do
		if one.Round == at then plain = plain or one end
	end
	print(
		`  wave {at}: {first} up as he comes, at most {most} through his fight; as it was, {plain.Count} up and {plain.Owed} owed`
	)
	-- The nearly dead stay, one in ten here.
	local small = DeepCore.TideAlive(at // 20, SQUAD)
	check(most <= small + RoundCore.GetCount(at, SQUAD) / 10, `wave {at}: {most} up through his fight`)
end

if SQUAD > 1 then
	print(`{checks} checks, {failed} failed`)
	process.exit(if failed > 0 then 1 else 0)
end

-- A squad that skips every wave it may meets him on his own all the same, however few of the bodies before are dead (the user
-- met him on wave 22, 2027-01-01).
for _, isDeep in { false, true } do
	for _, slowness in { 0.5, 3.5, 8 } do
		profiles[player].Settings.IsAutoSkip = true
		local run = play(45, slowness, isDeep)
		profiles[player].Settings.IsAutoSkip = nil
		local late = {}
		for _, boss in run.Bosses do
			table.insert(late, string.format("%.1f", boss.At - run.Waves[boss.Round].From))
		end
		check(roundsOf(run) == "20 40", `auto-skip, deep {isDeep}, pace {slowness}: bosses on {roundsOf(run)}`)
		print(
			`auto-skip, deep {isDeep}, pace {slowness}: bosses on {roundsOf(run)}, {table.concat(late, " and ")} s into their waves`
		)
	end
end

-- With the gate off: a boss on every 20th wave and no other, the first one's way short at any pace and no wave a handful.
local FIRST_BOSS = { [0.5] = 4.5, [1] = 5, [2] = 7.5, [3.5] = 8.5 }
for slowness, most in FIRST_BOSS do
	local run = play(61, slowness, false)
	local bossRounds = roundsOf(run)
	check(bossRounds == "20 40 60", `off, pace {slowness}: bosses on {bossRounds}`)
	local minutes = (run.Bosses[1].At - run.Waves[1].From) / 60
	check(minutes <= most, `off, pace {slowness}: the first boss after {minutes} minutes`)
	local sizes = {}
	for at = 1, 60 do
		local bodiesIn, full = run.Waves[at].Bodies, RoundCore.GetCount(at, 1)
		check(bodiesIn >= math.min(full, 10), `off, pace {slowness}: wave {at} has {bodiesIn} bodies`)
		if at % 5 == 0 then table.insert(sizes, `{at}: {bodiesIn}/{full}`) end
	end
	local ways = {}
	for number, boss in run.Bosses do
		local from = if number == 1 then run.Waves[1].From else run.Bosses[number - 1].At
		table.insert(ways, string.format("%.1f", (boss.At - from) / 60))
	end
	print(`off, pace {slowness}: minutes to each boss {table.concat(ways, " ")}; bodies {table.concat(sizes, "  ")}`)
end
-- The Gold of each stage's waves by pace. The bodies' types are drawn at random, few of them to a slow squad and each worth more, so
-- one run is up to a tenth off by chance: the middle one of PAID_RUNS, with no jackpots.
local PAID_RUNS = 7
local pays: { [number]: { [number]: number } } = {}
local jackpots = RoundCore.JACKPOT_CHANCE
RoundCore.JACKPOT_CHANCE = 0
for _, slowness in { 0.5, 1, 3 } do
	local of: { [number]: { number } } = {}
	for _ = 1, PAID_RUNS do
		local run = play(101, slowness, true)
		for stage = 0, 4 do
			local paid = 0
			for at = stage * 20 + 1, stage * 20 + 19 do
				paid += run.Waves[at].Gold
			end
			of[stage] = of[stage] or {}
			table.insert(of[stage], paid)
		end
	end
	pays[slowness] = {}
	for stage, list in of do
		table.sort(list)
		pays[slowness][stage] = list[(PAID_RUNS + 1) // 2]
	end
end
RoundCore.JACKPOT_CHANCE = jackpots
for _, slowness in { 0.5, 1, 3 } do
	local run = play(145, slowness, true)
	local bossRounds = roundsOf(run)
	check(bossRounds == "20 40 60 80 100", `pace {slowness}: bosses on {bossRounds}`)
	check(
		table.concat(run.Rests, " ") == "21 41 61 81 101 121 141",
		`pace {slowness}: rests before {table.concat(run.Rests, " ")}`
	)
	-- Past the last giant nothing hurries a quick squad on: the waves come whole until one is over WAVE_SECONDS.
	if slowness == 0.5 then
		check(run.Waves[105].Bodies >= RoundCore.GetCount(105, 1), `wave 105 has {run.Waves[105].Bodies} bodies`)
	end
	local line = {}
	for number, boss in run.Bosses do
		local id = DeepCore.BossOf(number)
		check(number == 1 or not DataCore.Enemies.ById[id] or boss.DataId == id, `boss {number} is {boss.DataId}`)
		local _, damage = RoundCore.GetScales(boss.Round)
		check(
			math.abs((boss.Damage or 0) - damage) < 1e-6,
			`boss {number} hits at {boss.Damage}, his wave's plain blow is {damage}`
		)
	end
	for _, at in { 10, 20, 21, 40, 41, 60, 61, 80, 81, 100, 101, 120, 140 } do
		local wave, full = run.Waves[at], RoundCore.GetCount(at, 1)
		table.insert(line, `{at}: {wave.Bodies}/{full}`)
	end
	for stage = 0, 4 do
		local paid, quick = pays[slowness][stage], pays[0.5][stage]
		check(
			math.abs(paid / quick - 1) < 0.07,
			`pace {slowness}: the waves of stage {stage} pay {paid / quick} of a quick player's`
		)
	end
	print(`pace {slowness}: bodies {table.concat(line, "  ")}`)
	local shares = {}
	for stage = 0, 4 do
		table.insert(shares, string.format("%.3f", pays[slowness][stage] / pays[0.5][stage]))
	end
	print(`  Gold by stage, against a quick player's: {table.concat(shares, " ")}`)
	local minutes = {}
	local from = 0
	for _, boss in run.Bosses do
		table.insert(minutes, string.format("%.1f", (boss.At - math.max(from, run.Waves[1].From)) / 60))
		from = boss.At
	end
	print(`  minutes to each boss: {table.concat(minutes, " ")}`)
end

-- Every type a map's waves draw is in the wave it starts on (TEnemy.IntroRound), however rare, off and on; one whose wave has a
-- boss by then waits for the next.
for _, map in { "SpiderCave", "FossilDig" } do
	for _, isDeep in { false, true } do
		MAP = map
		local run = play(61, 1, isDeep)
		local list = {}
		for _, enemy in DataCore.Enemies.All do
			local isWaves = enemy.SpawnWeight > 0 or enemy.Visits ~= nil
			if enemy.IsBoss or not isWaves or not RoundCore.IsOnMap(enemy, map) then continue end
			local cameIn = nil
			for round = 1, 61 do
				local wave = run.Waves[round]
				for index = wave.First + 1, wave.First + wave.Bodies do
					if bodies[index].DataId == enemy.Id then cameIn = cameIn or round end
				end
			end
			local starts = enemy.IntroRound
			local isHeld = string.find(` {roundsOf(run)} `, ` {starts} `, 1, true) ~= nil
			check(
				cameIn == starts or (isHeld and cameIn == starts + 1),
				`{map}, {if isDeep then "deep" else "off"}: the {enemy.Name} starts on wave {starts} and came in {cameIn}`
			)
			table.insert(list, `{enemy.Name} {cameIn}`)
		end
		print(`{map}, {if isDeep then "deep" else "off"}: {table.concat(list, ", ")}`)
	end
end
MAP = "SpiderCave"

-- Blows are soft to the second boss, his own included, a step up after each; on Normal alone (RoundCore's EASED).
local softest, soft = RoundCore.GetBlowShare(20, "Normal"), RoundCore.GetBlowShare(40, "Normal")
check(softest < soft and soft < 1, `a blow is {softest} of itself to wave 20 and {soft} to 40`)
check(
	RoundCore.GetBlowShare(1, "Normal") == softest and RoundCore.GetBlowShare(21, "Normal") == soft,
	"a step off its wave"
)
check(RoundCore.GetBlowShare(41, "Normal") == 1, "blows are soft past the second boss")
for _, difficulty in { "Hard", "Nightmare", "Hell" } do
	check(RoundCore.GetBlowShare(1, difficulty) == 1, `{difficulty}'s blows are soft`)
end

-- What a stay does to the bodies.
DeepCore.Forced = true
for _, round in { 19, 21, 41, 61, 81, 101, 111 } do
	table.clear(bodies)
	RoundService.JumpTo(round)
	for _ = 1, 100 do
		TimeCore.GameClock += DT
		H.step(DT)
	end
	local health, damage = RoundCore.GetScales(round)
	local moreHealth, moreDamage = DeepCore.WaveScales(round)
	local body = bodies[1]
	check(
		body ~= nil and math.abs(body.Health - health * moreHealth) < 1e-6,
		`wave {round}: health x{body and body.Health / health}`
	)
	check(
		body ~= nil and math.abs(body.Damage - damage * moreDamage) < 1e-6,
		`wave {round}: damage x{body and body.Damage / damage}`
	)
end

print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
