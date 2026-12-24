-- Headless check of what the DOUBLE LUCK and DOUBLE SHARDS passes do, through the real SpinsCore, PotionsCore, the Game
-- place's EquipmentDropsService and MutationService: the lucky spin prizes, potions, boss pieces and a mission's armor
-- come up twice as often (and not where paid random items are restricted), a kill drops two shards at the same chance,
-- never past the cap, which is twice as high too. Run after changing any of them, a prize's or a rarity's weight, or a
-- piece's chance.
--   lune run tools/lune/luck.luau "$PWD"
local process = require("@lune/process")

local root = process.args[1]
local H = require("./harness")(root)
local Signal = H.require("ReplicatedStorage/Packages/Signal")
local GLOBAL_SERVER = "ServerScriptService/GlobalServer/"
local SERVER = "ServerScriptService/Server/"
local CORE = "ReplicatedStorage/GlobalShared/Core/"

local FIGHTS = 60000
local KILLS = 60000

local failures = 0
local function check(isRight: any, what: string)
	print(`  {if isRight then "ok  " else "FAIL"} {what}`)
	if not isRight then
		failures += 1
	end
end

local function isNear(value: number, wanted: number, share: number): boolean
	return math.abs(value - wanted) <= wanted * share
end

local PLAYER = { UserId = 1, Parent = true }
local current: any = nil
local isRestricted = false
local dropLuck = 0
local granted: { [string]: number } = {}
local shardsTold = 0
local onDied = Signal.new()

H.StubService("Players", {
	GetPlayers = function()
		return { PLAYER }
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/DatabaseService`, {
	Get = function()
		return current
	end,
	Update = function(_, mutate)
		return mutate(current) ~= false
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/EquipmentService`, {
	Grant = function(_, item)
		-- As the real one: a piece held already is no win.
		if current.Equipment and current.Equipment.Owned[item.Name] then return false end
		granted[item.Name] = (granted[item.Name] or 0) + 1
		return true
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/ShopService`, {
	IsRandomRestricted = function()
		return isRestricted
	end,
})
H.Stub(`{GLOBAL_SERVER}Services/AnalyticsEventsService`, { SetSource = function() end })
H.Stub(`{GLOBAL_SERVER}NetworkMeta`, {
	Server = {
		Equipment = { Dropped = { Fire = function() end } },
		Mutation = {
			EnergyDropped = {
				Fire = function()
					shardsTold += 1
				end,
			},
			Drunk = { Fire = function() end },
		},
	},
})
H.Stub(`{SERVER}Services/EnemiesService`, { OnEnemyDied = onDied })
H.Stub(`{SERVER}Services/RoundService`, { OnRoundStarted = Signal.new() })
H.Stub(`{SERVER}Services/UpgradesService`, {})
H.Stub(`{SERVER}Utils/upgradeStats`, {})
H.Stub(`{SERVER}Utils/passives`, {
	Get = function()
		return dropLuck
	end,
})
H.Replace("ReplicatedStorage/Shared/Core/SpinsCore", `{root}/src/Lobby/Shared/Core/SpinsCore.luau`)

local DataCore = H.require(CORE .. "DataCore")
local EquipmentCore = H.require(CORE .. "EquipmentCore")
local PotionsCore = H.require(CORE .. "PotionsCore")
local ShardsCore = H.require(CORE .. "ShardsCore")
local ShopCore = H.require(CORE .. "ShopCore")
local SpinsCore = H.require("ReplicatedStorage/Shared/Core/SpinsCore")
local luckyOdds = H.require("ReplicatedStorage/GlobalShared/Utils/luckyOdds")
local EEnemiesIds = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")
local EquipmentDropsService = H.require(`{SERVER}Services/EquipmentDropsService`)
local MutationService = H.require(`{SERVER}Services/MutationService`)

local LUCK = ShopCore.LUCK

print("Spins")
local plain, lucky = luckyOdds.Chances(SpinsCore.PRIZES, 1), luckyOdds.Chances(SpinsCore.PRIZES, LUCK)
local plainSum, luckySum, gems = 0, 0, { 0, 0 }
for index, prize in SpinsCore.PRIZES do
	plainSum += plain[index]
	luckySum += lucky[index]
	check(
		isNear(plain[index], prize.Weight / 100, 1e-9),
		`{prize.Amount} {prize.Kind}: its weight is its chance without the pass`
	)
	check(lucky[index] > 0, `{prize.Amount} {prize.Kind}: can still come up with the pass`)
	if prize.IsLucky then
		check(
			isNear(lucky[index], plain[index] * LUCK, 1e-9),
			`{prize.Amount} {prize.Kind}: {plain[index]} -> {lucky[index]}`
		)
	end
	if prize.Kind == "Gems" then
		gems[1] += prize.Amount * plain[index]
		gems[2] += prize.Amount * lucky[index]
	end
end
check(isNear(plainSum, 1, 1e-9) and isNear(luckySum, 1, 1e-9), "each adds up to 1")
print(string.format("  a spin averages %.0f Gems, %.0f with the pass", gems[1], gems[2]))
local random = H.Random.new(3)
local jackpots = 0
for _ = 1, 200000 do
	if SpinsCore.PRIZES[SpinsCore.Draw(random, LUCK)].IsJackpot then
		jackpots += 1
	end
end
check(isNear(jackpots / 200000, 0.04, 0.05), string.format("drawn, the jackpot is %.2f%%", jackpots / 2000))

print("Potions")
plain, lucky = PotionsCore.Chances(1), PotionsCore.Chances(LUCK)
local sum = 0
for name, rarity in ERarities do
	sum += lucky[rarity] or 0
	if rarity >= ERarities.Epic then
		check(isNear(lucky[rarity], plain[rarity] * LUCK, 1e-9), `{name}: {plain[rarity]} -> {lucky[rarity]}`)
	end
end
check(isNear(sum, 1, 1e-9), "they add up to 1")
local mythics = 0
for _ = 1, 200000 do
	if PotionsCore.RollRarity(random:NextNumber(), LUCK) == ERarities.Mythic then
		mythics += 1
	end
end
check(isNear(mythics / 200000, 0.02, 0.07), string.format("rolled, a Mythic is %.2f%%", mythics / 2000))

local function profile(passes: { string }, energy: number?): any
	local entitlements = {}
	for _, name in passes do
		entitlements[name] = true
	end
	local mutation = PotionsCore.Empty()
	local basic = DataCore.Shards.ById[DataCore.Enemies.ById[EEnemiesIds.Basic].Shard.Type]
	mutation.Energy[basic.Name] = energy
	return { Entitlements = entitlements, Mutation = mutation, BossFights = {} }
end

-- How often each piece the T-Rex drops was given over FIGHTS fights, none of them a sure one.
local function pieces(passes: { string }): { [string]: number }
	current = profile(passes)
	table.clear(granted)
	local boss = DataCore.Enemies.ById[EEnemiesIds.TRex]
	for _ = 1, FIGHTS do
		current.BossFights[boss.Name] = 5
		current.BossDry = nil
		onDied:Fire(vector.zero, boss, PLAYER)
	end
	local rates = {}
	for name, count in granted do
		rates[name] = count / FIGHTS
	end
	return rates
end

print("Boss pieces")
local function checkPieces(what: string, passes: { string }, times: number)
	local rates = pieces(passes)
	for _, item in EquipmentCore.DropsOf(EEnemiesIds.TRex) do
		local rate, wanted = rates[item.Name] or 0, item.Drop.Chance * times
		check(
			isNear(rate, wanted, 0.15),
			string.format("%s: %s %.2f%% (%.2f%%)", what, item.Name, rate * 100, wanted * 100)
		)
	end
end
checkPieces("no pass", {}, 1)
checkPieces("DOUBLE LUCK", { "Luck" }, 2)
isRestricted = true
checkPieces("DOUBLE LUCK, restricted", { "Luck" }, 1)
isRestricted = false
dropLuck = 0.5
checkPieces("DOUBLE LUCK and +50% of the passive", { "Luck" }, 2.5)
dropLuck = 0

print("The boss's promise")
-- Whole sets from nothing: a piece on the first kill, never more than SURE kills in a row without a new one.
for _, bossId in EquipmentCore.DROPPERS do
	local boss = DataCore.Enemies.ById[bossId]
	local most = EquipmentCore.SURE[bossId]
	local drops = EquipmentCore.DropsOf(bossId)
	local all, longest, worst = {}, 0, 0
	local isFirstSure, isToldRight = true, true
	for _ = 1, 2000 do
		current = profile({})
		current.Equipment = { Owned = {}, Equipped = {} }
		local kills, dry, held = 0, 0, 0
		while held < #drops do
			local told = EquipmentCore.SureIn(current, bossId)
			table.clear(granted)
			onDied:Fire(vector.zero, boss, PLAYER)
			kills += 1
			for name in granted do
				current.Equipment.Owned[name] = true
			end
			local now = 0
			for _, item in drops do
				if current.Equipment.Owned[item.Name] then
					now += 1
				end
			end
			if told == 1 and now == held then isToldRight = false end
			if kills == 1 and now == 0 then isFirstSure = false end
			dry = if now > held then 0 else dry + 1
			longest = math.max(longest, dry)
			held = now
		end
		all[#all + 1] = kills
		worst = math.max(worst, kills)
	end
	table.sort(all)
	check(isFirstSure, `{boss.Name}: the first kill always gives a piece`)
	check(isToldRight, `{boss.Name}: NEXT KILL always gives one`)
	check(longest < most, `{boss.Name}: at most {longest} kills in a row with nothing new, sure by {most}`)
	check(EquipmentCore.SureIn(current, bossId) == 0, `{boss.Name}: nothing promised with the set whole`)
	print(`  {boss.Name}'s set: {all[1000]} kills half the time, {all[1800]} at 9 in 10, {worst} at most of 2,000`)
end

print("Mission armor")
local FINISHED = 60000
local all = 0
for _, item in EquipmentCore.MISSION_PIECES do
	all += item.MissionChance
end
-- How often a finished mission gives a piece, none ever owned (the stub's Grant keeps nothing).
local function missionRate(passes: { string }): number
	current = profile(passes)
	local won = 0
	for _ = 1, FINISHED do
		if EquipmentDropsService.RollMission(PLAYER) ~= 0 then
			won += 1
		end
	end

	return won / FINISHED
end
local plainRate = missionRate({})
check(
	isNear(plainRate, all, 0.06),
	string.format("no pass: a piece %.1f%% of missions (%.1f%%)", plainRate * 100, all * 100)
)
local luckyRate = missionRate({ "Luck" })
check(
	isNear(luckyRate, all * LUCK, 0.06),
	string.format("DOUBLE LUCK: %.1f%% (%.1f%%)", luckyRate * 100, all * LUCK * 100)
)
isRestricted = true
local restrictedRate = missionRate({ "Luck" })
check(isNear(restrictedRate, all, 0.06), string.format("DOUBLE LUCK, restricted: %.1f%%", restrictedRate * 100))
isRestricted = false

print("Shards")
local basic = DataCore.Enemies.ById[EEnemiesIds.Basic]
local shard = DataCore.Shards.ById[basic.Shard.Type]
local cap = ShardsCore.MaxHeld(shard)
local function shards(passes: { string }, held: number?, kills: number): (number, number)
	current = profile(passes, held)
	shardsTold = 0
	for _ = 1, kills do
		onDied:Fire(vector.zero, basic, PLAYER)
		-- Written as it goes, and kept from filling up when the cap is not what is asked.
		if held == nil and shardsTold % 500 >= 498 then
			MutationService.OnPlayerDisconnected(PLAYER)
			current.Mutation.Energy[shard.Name] = nil
		end
	end
	MutationService.OnPlayerDisconnected(PLAYER)
	return shardsTold, current.Mutation.Energy[shard.Name] or 0
end
for _, case in { { {}, 1 }, { { "DoubleShards" }, 2 }, { { "Luck" }, 1 } } do
	local passes: any, times: any = case[1], case[2]
	local told = shards(passes, nil, KILLS)
	local wanted = KILLS * basic.Shard.Chance * times
	check(isNear(told, wanted, 0.08), `{passes[1] or "no pass"}: {told} shards of {KILLS} kills ({math.round(wanted)})`)
end
local before = 100
local told, held = shards({ "DoubleShards" }, before, 2000)
check(held - before == told, `what was told is what was saved: {told}`)
for _, case in { { {}, 1 }, { { "DoubleShards" }, 2 } } do
	local passes: any, most: any = case[1], cap * case[2]
	told, held = shards(passes, most - 1, 2000)
	check(
		told == 1 and held == most,
		`{passes[1] or "no pass"}, one short of the cap, one shard fits: {told} told, {held} held of {most}`
	)
end
-- A pass gone (a refund) with more held than its owner may now have: nothing dropped, nothing taken.
told, held = shards({}, cap + 100, 2000)
check(told == 0 and held == cap + 100, `over the cap without the pass: {told} told, {held} kept`)

if failures > 0 then
	print(`\n{failures} FAILED`)
	process.exit(1)
end
print("\nevery check passed")
