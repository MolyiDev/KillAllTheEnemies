-- Headless check of how a squad shares a run (Balance.md section 9, "How a squad shares a run"), in two parts.
-- The rules, on the real RoundService, squadShare, EconomyService, MutationService, OrderProgressService and ChestsCore:
-- a kill's Gold is split to the coin and never grows, alone it is what it was, nobody idle, down or gone has a part, a
-- boss's is everybody's who fought it, a teammate's kill counts for an order and a shard at its chance, a heal raises
-- its healer's chest alone, and a friend's Gems are told.
-- The run, by run.luau's own gun and wave numbers: 1 to 4 players of unlike skill, what each makes and the wave each
-- buys its gun steps after, with the killer keeping everything (as before 2026-12-22) and shared.
-- Run from the repo root after changing squadShare, what a kill or a boss pays, or the friends' boost:
--   lune run tools/lune/squad.luau "$PWD" [last wave]
-- SHARE_BEHIND=0.6 SHARE_GOLD=0.15,0.2,0.25 play the run with those of squadShare.Tune's BEHIND and GOLD instead (the
-- rules' half keeps the module's own).
local process = require("@lune/process")
local Vector3 = require("@lune/roblox").Vector3

local ROOT = process.args[1]
local LAST_WAVE = tonumber(process.args[2]) or 45
local H = require("./harness")(ROOT)
H.Seed = 7

local checks, failed = 0, 0
local function check(isRight: any, what: string)
	checks += 1
	if not isRight then
		failed += 1
	end
	print(`  {if isRight then "ok  " else "FAIL"} {what}`)
end

-- Anything asked of it is itself, called it gives nothing, and it holds nothing.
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

local GLOBAL = "ServerScriptService/GlobalServer/"
local SERVER = "ServerScriptService/Server/"
local CORE = "ReplicatedStorage/GlobalShared/Core/"
local ECS = "ReplicatedStorage/GlobalShared/ECS/"

local players: { any } = {}
local profiles: { [any]: any } = {}
local passivesOf: { [any]: { [string]: number } } = {}
local bossDamage, bossHealing = {}, {}
local toldFriendGems: { [any]: number } = {}
local shardsTold: { [any]: number } = {}
-- The bodies of the last wave opened, as every client is told them.
local opened = 0
-- What Coins drew for each player.
local coins: { [any]: number } = {}
local TimeCore = {
	GameClock = 0,
	IsPaused = false,
	GetDeltaTime = function(dt: number)
		return dt
	end,
}
-- A world whose one query is every player's body, up or down: the Alive tag goes with the body.
local function worldOf(rowsOf: () -> { any })
	local query: any = {}
	query.with = function()
		return query
	end
	query.cached = query.with
	setmetatable(query, {
		__iter = function()
			local rows, index = rowsOf(), 0
			return function()
				index += 1
				local player = rows[index]
				if not player then return nil end
				return player, { Position = player.Place }, index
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

H.StubService("Players", {
	GetPlayers = function()
		return players
	end,
})
H.Stub("ReplicatedStorage/Packages/jecs", silent)
H.Stub(GLOBAL .. "Network", {
	Client = silent,
	Server = {
		Rounds = setmetatable({
			Started = {
				FireAll = function(_, remaining: number)
					opened = remaining
				end,
			},
		}, { __index = silent }),
		Economy = {
			Gold = { Fire = function() end },
			Coins = {
				Fire = function(player, _, amount: number)
					coins[player] = (coins[player] or 0) + amount
				end,
			},
			BossGems = { Fire = function() end },
		},
	},
})
H.Stub(GLOBAL .. "NetworkMeta", {
	Client = silent,
	Server = {
		Achievements = silent,
		Orders = silent,
		Results = {
			FriendGems = {
				Fire = function(player, gems: number)
					toldFriendGems[player] = gems
				end,
			},
		},
		Mutation = {
			EnergyDropped = {
				Fire = function(player)
					shardsTold[player] = (shardsTold[player] or 0) + 1
				end,
			},
			Drunk = { Fire = function() end },
		},
	},
})
H.Stub(GLOBAL .. "Services/DatabaseService", {
	Get = function(player)
		return profiles[player]
	end,
	Update = function(player, mutate)
		return profiles[player] ~= nil and mutate(profiles[player]) ~= false
	end,
})
H.Stub(GLOBAL .. "Services/AnalyticsEventsService", silent)
H.Stub(GLOBAL .. "Services/PurchasesService", silent)
H.Stub(GLOBAL .. "Utils/prizes", silent)
H.Stub(GLOBAL .. "Utils/savedThings", silent)
H.Stub(GLOBAL .. "Utils/runCheats", silent)
for _, name in { "AOIService", "BossIntroService", "EnemyMovementService", "NavService", "UpgradesService" } do
	H.Stub(`{SERVER}Services/{name}`, silent)
end
H.Stub(SERVER .. "Services/CharacterService", {
	OnCharacterDied = silent,
	AddGuard = function() end,
	IsStanding = function(player)
		return not player.IsDown
	end,
	IsGone = function()
		return false
	end,
})
H.Stub(SERVER .. "Utils/passives", {
	Get = function(player, name: string)
		local own = passivesOf[player]
		return if own then own[name] or 0 else 0
	end,
})
H.Stub(SERVER .. "Utils/upgradeStats", {
	Get = function()
		return 0
	end,
})
local Signal = H.require("ReplicatedStorage/Packages/Signal")
local EnemiesService = {
	OnEnemyDied = Signal.new(),
	OnEnemyRemoving = Signal.new(),
	HasRoom = function()
		return false
	end,
	ShowToEveryone = function() end,
	BossDamage = function()
		return bossDamage
	end,
	BossHealing = function()
		return bossHealing
	end,
}
H.Stub(SERVER .. "Services/EnemiesService", EnemiesService)
H.Stub(ECS .. "Components", silent)
H.Stub(ECS .. "Tags", silent)
H.Stub(
	ECS .. "Worlds/EnemyWorld",
	worldOf(function()
		return {}
	end)
)
H.Stub(
	ECS .. "Worlds/World",
	worldOf(function()
		return players
	end)
)
H.Stub("ReplicatedStorage/GlobalShared/Utils/Functions/getPlayerFromCharacterEntity", function(entity)
	return entity
end)
H.Stub(CORE .. "TimeCore", TimeCore)
H.Stub("ReplicatedStorage/Shared/Core/ArenaCore", { FlatY = 0, OnBaked = { Connect = function() end } })

local DataCore = H.require(CORE .. "DataCore")
local GunsCore = H.require(CORE .. "GunsCore")
local ShopCore = H.require(CORE .. "ShopCore")
local RoundCore = H.require("ReplicatedStorage/Shared/Core/RoundCore")
local ChestsCore = H.require("ReplicatedStorage/Shared/Core/ChestsCore")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local squadShare = H.require(SERVER .. "Utils/squadShare")
local EconomyService = H.require(SERVER .. "Services/EconomyService")
local RoundService = H.require(SERVER .. "Services/RoundService")
local OrderProgressService = H.require(SERVER .. "Services/OrderProgressService")
H.require(SERVER .. "Services/MutationService")

local ENEMIES = DataCore.Enemies.ById
local BASIC, BOSS = ENEMIES[EEnemiesIds.Basic], ENEMIES[EEnemiesIds.TRex]
local AT = vector.create(0, 0, 0)

-- A run at wave 20 with `count` players standing by the crowd, all of them fighting.
local function begin(count: number)
	for index = #players, 1, -1 do
		local gone = table.remove(players, index)
		gone.Parent = nil
		RoundService.OnPlayerDisconnected(gone)
		EconomyService.OnPlayerDisconnected(gone)
	end
	RoundService.Stop()
	-- As PLAY AGAIN does (TimeService.Reset).
	TimeCore.GameClock = 0
	table.clear(coins)
	table.clear(shardsTold)
	table.clear(passivesOf)
	table.clear(bossDamage)
	table.clear(bossHealing)
	RoundService.IsScripted = true
	for index = 1, count do
		local player = { Name = `p{index}`, UserId = index, Parent = true, Place = Vector3.zero, IsDown = false }
		profiles[player] = { Gems = 0, Entitlements = {}, Settings = {}, Orders = {}, Records = {} }
		table.insert(players, player)
		EconomyService.OnPlayerConnected(player)
	end
	RoundService.State = RoundService.ERoundState.Fighting
	RoundService.Round = 20
end

local function wait(seconds: number)
	TimeCore.GameClock += seconds
	H.step(seconds)
end

local function fight(...: any)
	for _, player in { ... } do
		squadShare.Fought(player)
	end
	wait(1)
end

local function held(): (number, { number })
	local sum, each = 0, {}
	for index, player in players do
		each[index] = EconomyService.GetGold(player)
		sum += each[index]
	end
	return sum, each
end

-- `kills` of `enemy` by the players in turn by `shares` (whole parts), everybody in `fighting` kept in the fight.
local function kill(enemy: any, kills: number, shares: { number }, fighting: { any })
	local order = {}
	for index, share in shares do
		for _ = 1, share do
			table.insert(order, players[index])
		end
	end
	for index = 1, kills do
		if index % 50 == 1 then fight(table.unpack(fighting)) end
		EnemiesService.OnEnemyDied:Fire(AT, enemy, order[(index - 1) % #order + 1])
	end
	wait(1)
end

-- What `kills` of `enemy` pay whoever makes them alone, jackpots off.
local JACKPOT = RoundCore.JACKPOT_CHANCE
local function worth(enemy: any, kills: number): number
	return RoundCore.GetKillGold(enemy, 20) * kills
end

-- Jackpots are luck: off (a chance of 0) wherever the sum is held to the coin.
local function noJackpots()
	for _, player in players do
		passivesOf[player] = passivesOf[player] or {}
		passivesOf[player].JackpotChance = -1
	end
end

print("A new player's waves (NewcomerCore), on the real RoundService")
local newcomers = H.require(SERVER .. "Utils/newcomers")
local function openWave(round: number, isNew: boolean): (number, number)
	begin(1)
	noJackpots()
	newcomers.Clear()
	newcomers.Set(players[1], isNew)
	RoundService.IsScripted = false
	RoundService.Prepare(round)
	wait(RoundCore.PREPARE_SECONDS + 1)
	RoundService.IsScripted = true
	kill(BASIC, opened, { 1 }, players)
	return opened, (held())
end
for round = 2, 11 do
	local whole, wholeGold = openWave(round, false)
	local soft, softGold = openWave(round, true)
	local isSoft = round >= 3 and round <= 9
	check(
		whole == RoundCore.GetCount(round, 1)
			and (if isSoft then soft < whole else soft == whole)
			and math.abs(softGold - wholeGold) <= 1,
		`wave {round}: {whole} bodies and {wholeGold} Gold, a new player's {soft} and {softGold}`
	)
end
newcomers.Clear()

print("Gold")
local KILLS = 10000
begin(1)
noJackpots()
kill(BASIC, KILLS, { 1 }, players)
check(held() == worth(BASIC, KILLS), `alone, {KILLS} kills pay {held()} of {worth(BASIC, KILLS)}`)
begin(1)
passivesOf[players[1]] = { KillGold = 0.2, JackpotChance = -1 }
kill(BASIC, KILLS, { 1 }, players)
local one = math.floor(RoundCore.GetKillGold(BASIC, 20) * 1.2 + 0.5)
check(held() == one * KILLS, `alone with +20% Gold from kills, {held()} of {one * KILLS}, rounded a kill as before`)

for count = 2, 5 do
	for name, enemy in { Basic = BASIC, Heavy = ENEMIES[EEnemiesIds.Heavy] } do
		begin(count)
		noJackpots()
		local shares = { 7 }
		for index = 2, count do
			shares[index] = 1
		end
		kill(enemy, KILLS, shares, players)
		local sum, each = held()
		check(sum == worth(enemy, KILLS), `{count} players, {KILLS} {name}: {sum} of {worth(enemy, KILLS)}`)
		local part = squadShare.Tune.GOLD[math.min(count - 1, #squadShare.Tune.GOLD)]
		local total = 7 + count - 1
		-- The others are behind all along: they keep their own kills whole and have a part of each of the best one's.
		local wanted = sum * 7 / total * (1 - part)
		check(
			math.abs(each[1] - wanted) < sum * 0.01,
			`  who made 7 kills in {total} has {each[1]} (wanted {wanted // 1})`
		)
		local low, high = math.huge, 0
		for index = 2, count do
			low, high = math.min(low, each[index]), math.max(high, each[index])
		end
		check(high - low < sum * 0.01, `  the others alike: {low} to {high}`)
	end
end

for count = 2, 4 do
	begin(count)
	noJackpots()
	kill(BASIC, KILLS, table.create(count, 1), players)
	local sum, each = held()
	local fair = sum / count
	check(math.abs(each[1] / fair - 1) < 0.06, `{count} as good as each other: {table.concat(each, " ")}`)
end

begin(2)
noJackpots()
kill(BASIC, 5000, { 2, 1 }, players)
local joiner = { Name = "late", UserId = 9, Parent = true, Place = Vector3.zero, IsDown = false }
profiles[joiner] = { Gems = 0, Entitlements = {}, Settings = {}, Orders = {} }
table.insert(players, joiner)
EconomyService.OnPlayerConnected(joiner)
noJackpots()
local _, beforeLate = held()
kill(BASIC, 6000, { 1, 1, 1 }, players)
local lateSum, afterLate = held()
check(
	lateSum == worth(BASIC, 11000) and afterLate[3] < worth(BASIC, 6000) * 0.45,
	`somebody come in late, as good as the rest, has {afterLate[3]} of the {worth(BASIC, 6000)} made since, the best {afterLate[1] - beforeLate[1]}`
)

begin(2)
noJackpots()
fight(table.unpack(players))
local least = math.huge
for _ = 1, 500 do
	coins[players[1]] = 0
	EnemiesService.OnEnemyDied:Fire(AT, BASIC, players[1])
	least = math.min(least, coins[players[1]])
end
check(least >= 1, `a killer is never shown an empty kill (least {least})`)

begin(4)
fight(table.unpack(players))
for _ = 1, 3000 do
	EnemiesService.OnEnemyDied:Fire(AT, BASIC, players[1])
end
local jackpotSum = 0
wait(1)
jackpotSum = held()
local jackpotWanted = worth(BASIC, 3000) * (1 + JACKPOT * (RoundCore.JACKPOT_GOLD - 1))
check(math.abs(jackpotSum / jackpotWanted - 1) < 0.05, `four with jackpots: {jackpotSum} of about {jackpotWanted // 1}`)

begin(2)
noJackpots()
passivesOf[players[2]].KillGold = 5
kill(BASIC, 1000, { 1, 0 }, players)
check(held() == worth(BASIC, 1000), "a teammate's own Gold from kills adds nothing to what they are given")

begin(2)
noJackpots()
kill(BASIC, 1000, { 1, 0 }, { players[1] })
local _, idle = held()
check(idle[2] == 0 and idle[1] == worth(BASIC, 1000), "a teammate who never fired is given nothing")
begin(2)
noJackpots()
fight(table.unpack(players))
for _ = 1, squadShare.Tune.FIGHT_SECONDS + 1 do
	wait(1)
end
EnemiesService.OnEnemyDied:Fire(AT, BASIC, players[1])
wait(1)
_, idle = held()
check(idle[2] == 0, `nor one who last fired over {squadShare.Tune.FIGHT_SECONDS} s ago`)
begin(2)
noJackpots()
players[2].IsDown = true
kill(BASIC, 1000, { 1, 0 }, players)
_, idle = held()
check(idle[2] == 0 and idle[1] == worth(BASIC, 1000), "nor one who is down")

begin(3)
noJackpots()
fight(table.unpack(players))
local leaver = players[3]
for index = 1, 900 do
	if index == 451 then
		wait(1)
		table.remove(players, 3)
		leaver.Parent = nil
		RoundService.OnPlayerDisconnected(leaver)
	end
	EnemiesService.OnEnemyDied:Fire(AT, BASIC, players[1])
end
wait(1)
local staying = held()
check(
	staying + EconomyService.GetGold(leaver) == worth(BASIC, 900),
	`a player leaving: {staying} and the {EconomyService.GetGold(leaver)} they left with make {worth(BASIC, 900)}`
)

print("A boss's Gold")
local bossGold = RoundCore.GetKillGold(BOSS, 20)
local function boss(damage: { number }, healing: { number }?): { number }
	begin(#damage)
	fight(table.unpack(players))
	for index, player in players do
		bossDamage[player] = damage[index]
		if healing then bossHealing[player] = healing[index] end
	end
	EnemiesService.OnEnemyDied:Fire(AT, BOSS, players[1])
	local sum, each = held()
	check(sum == bossGold, `{table.concat(damage, "/")} of the damage: {table.concat(each, " ")} of {bossGold}`)
	return each
end
boss({ 1 })
boss({ 60, 40 })
check(boss({ 99, 1 })[2] == 0, "  1% of it has no part")
check(boss({ 100, 0 }, { 0, 3 })[2] > 0, "  a healer has one")
boss({ 50, 30, 20 })
boss({ 40, 30, 20, 10 })

print("A boss's chest")
local grade = ChestsCore.BossGrade
check(grade(1, 1) == 4 and grade(0.5, 2) == 4 and grade(0.1, 2) == 1, "by the damage alone as before")
check(grade(0, 2, 3) == 2 and grade(0, 2, 1000) == 2, "healing alone, however much: the Rare")
check(
	grade(0.05, 2, 5) == 3 and grade(0.2, 2, 6) == 3 and grade(0.25, 2, 5) == 4,
	"with damage: Epic, Legendary at half"
)
check(grade(0.5, 2) == 4, "who healed nobody keeps theirs whatever others heal")

print("Shards and orders")
local HEAVY = ENEMIES[EEnemiesIds.Heavy]
for count = 1, 4 do
	begin(count)
	local ordered: { [any]: number } = {}
	local add = OrderProgressService.Add
	OrderProgressService.Add = function(player, metric: string, amount: number)
		if metric == "Kills" then ordered[player] = (ordered[player] or 0) + amount end
	end
	-- Few enough that no player is held to a type's cap (ShardsCore.MaxHeld).
	kill(HEAVY, 15000, { 1 }, players)
	OrderProgressService.Add = add
	local shards = shardsTold[players[1]] or 0
	print(string.format("       %d: the killer %d kills and %d shards", count, ordered[players[1]], shards))
	check(ordered[players[1]] == 15000, "every kill the killer's own")
	check(math.abs(shards / 15000 - HEAVY.Shard.Chance) < 0.007, "  at its own chance")
	for index = 2, count do
		check(
			not ordered[players[index]] and not shardsTold[players[index]],
			"  a teammate's kills and shards are their own"
		)
	end
	table.clear(profiles)
end

print("Friends")
begin(3)
for index, player in players do
	player.IsFriendsWithAsync = function(_, userId: number)
		-- The first two are friends, the third a stranger.
		return index <= 2 and userId <= 2
	end
end
for index = #players, 1, -1 do
	EconomyService.OnPlayerDisconnected(players[index])
end
for _, player in players do
	EconomyService.OnPlayerConnected(player)
end
for _ = 1, 100 do
	for _, player in players do
		EconomyService.AddGameplayGems(player, 13, "Wave")
	end
end
local gems = {}
for index, player in players do
	gems[index] = EconomyService.GetRunGems(player)
end
check(
	math.abs(gems[1] - 1300 * (1 + ShopCore.FRIEND_GEMS)) <= 1 and math.abs(gems[3] - 1300) <= 1,
	`with a friend {gems[1]}, without {gems[3]}`
)
check(toldFriendGems[players[1]] == 130 and not toldFriendGems[players[3]], `told of {toldFriendGems[players[1]]}`)
EconomyService.ResetRun()
check(toldFriendGems[players[1]] == 0, "and of none as the run starts over")

-- ============================== The run ==============================

local Cards = require("./cards")(H)
local Crowd = require("./crowd")(H)
local ladder = GunsCore.STARTER_LADDER
local MAP = "Baseplate"
local SLICES = 40

-- The kills a second each gun of the ladder makes on wave `round` of a player's own share for a squad of `count`.
local rates: { [string]: number } = {}
local function rateOf(tier: number, round: number, count: number): number
	-- Every third wave's stands for its neighbours: the fights are most of this check's time.
	round = math.max(math.floor(round / 3 + 0.5) * 3, 1)
	local key = `{tier} {round} {count}`
	if rates[key] then return rates[key] end
	local damage, fireRate = Cards.AVERAGE.Of(Cards.By(round))
	local gun = table.clone(DataCore.Weapons.ById[ladder[tier].Gun])
	gun.Damage *= 1 + damage
	gun.FireInterval /= 1 + fireRate
	local own = math.max(math.floor(RoundCore.GetCount(round, count) / count + 0.5), 1)
	rates[key] = own / math.max(Crowd.Wave(gun, round, own, 1), 0.1)
	return rates[key]
end

-- The waves run.luau's bosses come in for a squad of `count`.
local function bossWaves(count: number): { [number]: boolean }
	local out = process.exec(
		"lune",
		{ "run", `{ROOT}/tools/lune/run.luau`, ROOT, tostring(count), tostring(LAST_WAVE), "none" }
	)
	assert(out.ok, out.stderr)
	local waves = {}
	for line in string.gmatch(out.stdout, "[^\n]+") do
		local wave = string.match(line, "^(%d+)%s.*BOSS %d")
		if wave then waves[tonumber(wave) :: number] = true end
	end
	return waves
end

-- The run's share, squadShare.Tune's unless tried otherwise.
local BEHIND = tonumber(process.env.SHARE_BEHIND) or squadShare.Tune.BEHIND
local GOLD: { number } = {}
for _, value in squadShare.Tune.GOLD do
	table.insert(GOLD, value)
end
if process.env.SHARE_GOLD then
	table.clear(GOLD)
	for value in string.gmatch(process.env.SHARE_GOLD, "[^,]+") do
		table.insert(GOLD, tonumber(value) :: number)
	end
end

local function killGoldOf(round: number): number
	local pool = {}
	local weight = RoundCore.GetPool(round, MAP, DataCore.Enemies.All, pool)
	local gold = 0
	for _, enemy in pool do
		gold += RoundCore.GetKillGold(enemy, round) * enemy.SpawnWeight / weight
	end
	return gold
end

-- A run of players as good as `skills` (their kills a second against the first's with the same gun; Idle ones never
-- fire): each one's Gold and the wave after which they bought each step, `isShared` or the killer keeping it all.
local function play(skills: { number }, isShared: boolean, bosses: { [number]: boolean }): { any }
	local count = #skills
	local own = {}
	for index in skills do
		own[index] = { Gold = 0, Made = 0, Kills = 0, Tier = 1, Bought = {} }
	end
	for round = 1, LAST_WAVE do
		local total, power, fighting = 0, {}, 0
		local fromKills = table.create(count, 0)
		for index, skill in skills do
			power[index] = if skill > 0 then skill * rateOf(own[index].Tier, round, count) else 0
			total += power[index]
			if skill > 0 then
				fighting += 1
			end
		end
		local clear = RoundCore.GetClearRewards(round)
		local plain = killGoldOf(round) * RoundCore.GetCount(round, count)
		local luck = plain * RoundCore.JACKPOT_CHANCE * (RoundCore.JACKPOT_GOLD - 1)
		-- Who has a part of a boss's Gold (RoundService's payBossGold).
		local bossPart, bossParts = ChestsCore.Tune.BOSS_PART, 0
		for index in own do
			if power[index] / total * count >= bossPart then
				bossParts += 1
			end
		end
		local bossPot = if bosses[round] then RoundCore.GetKillGold(BOSS, round) else 0
		-- The wave in slices, each player's kills of one shared by who is behind as it starts (squadShare.Split).
		for _ = 1, SLICES do
			local gives = table.create(count, 0)
			for index, player in own do
				local gold = plain / SLICES * power[index] / total
				local behind = {}
				for other, mate in own do
					if other == index or power[other] <= 0 or not isShared then continue end
					if mate.Kills < player.Kills * BEHIND then table.insert(behind, other) end
				end
				local part = if #behind > 0 then GOLD[math.min(#behind, #GOLD)] else 0
				gives[index] += gold * (1 - part)
				for _, other in behind do
					gives[other] += gold * part / #behind
				end
			end
			for index, player in own do
				player.Kills += gives[index]
				fromKills[index] += gives[index]
			end
		end
		for index, player in own do
			local share = power[index] / total
			local made = clear + luck * share + fromKills[index]
			made += if isShared then (if share * count >= bossPart then bossPot / bossParts else 0) else bossPot * share
			player.Made += made
			player.Gold += made
			while ladder[player.Tier + 1] and player.Gold >= ladder[player.Tier + 1].Price do
				player.Tier += 1
				player.Gold -= ladder[player.Tier].Price
				table.insert(player.Bought, round)
			end
		end
	end
	return own
end

local SQUADS = {
	{ 1 },
	{ 1, 1 },
	{ 1, 0.5 },
	{ 1, 0.33 },
	{ 1, 0 },
	-- Somebody who fires now and then to be in the fight.
	{ 1, 0.02 },
	{ 1, 1, 1 },
	{ 1, 0.5, 0.5 },
	{ 1, 1, 0.33 },
	{ 1, 1, 1, 1 },
	{ 1, 0.5, 0.5, 0.5 },
	{ 1, 1, 1, 0.33 },
}
print(
	`\nA run to wave {LAST_WAVE}: each player's Gold and the waves the three gun steps are bought after, before | shared (behind {BEHIND}, shares {table.concat(
		GOLD,
		" "
	)})`
)
local bossesOf = {}
for _, skills in SQUADS do
	local count = #skills
	bossesOf[count] = bossesOf[count] or bossWaves(count)
	local before, after = play(skills, false, bossesOf[count]), play(skills, true, bossesOf[count])
	local sums = { 0, 0 }
	for index in skills do
		sums[1] += before[index].Made
		sums[2] += after[index].Made
	end
	for index, skill in skills do
		print(
			string.format(
				"%-18s %.2f  %6.0f  %-10s | %6.0f  %-10s%s",
				if index == 1 then table.concat(skills, " ") else "",
				skill,
				before[index].Made,
				table.concat(before[index].Bought, " "),
				after[index].Made,
				table.concat(after[index].Bought, " "),
				if index == count then string.format("  squad %.0f | %.0f", sums[1], sums[2]) else ""
			)
		)
	end
end

print(`\n{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
