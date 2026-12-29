-- The index's prizes through the real modules (IndexCore, the lobby's IndexService, TitlesCore, AchievementsCore,
-- prizes), with the profile store and the network faked. Run from the repo root, after changing what is on a page of the
-- index, what a discovery pays, or a map's bosses:
--   lune run tools/lune/index.luau "$PWD"         the checks
--   lune run tools/lune/index.luau "$PWD" deep    the same with the giants past wave 20 in the game (MapsCore.DEEP)
--   lune run tools/lune/index.luau "$PWD" pace    and what it pays by day for each of economy.luau's players
local process = require("@lune/process")
local ROOT = process.args[1]
-- Here every place reads as Studio, which has the giants: the checks are of the live game unless asked.
local IS_DEEP = process.args[2] == "deep"
local H = require("./harness")(ROOT)

local GLOBAL = "ReplicatedStorage/GlobalShared/Core/"
local failures = 0
local function check(isTrue: boolean, what: string)
	if isTrue then return end
	failures += 1
	print(`FAILED: {what}`)
end

local function deepClone(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepClone(inner)
	end
	return copy
end

-- ============================== The fakes

local profiles = {}
local writes = 0
local DatabaseService = {}
function DatabaseService.Get(player)
	return profiles[player]
end
function DatabaseService.Update(player, mutate)
	if not profiles[player] then return false end
	local draft = deepClone(profiles[player])
	if mutate(draft) == false then return false end
	profiles[player] = draft
	writes += 1
	return true
end

local listeners, told = {}, {}
local events = setmetatable({}, {
	__index = function(_, name: string)
		return {
			On = function(fn)
				listeners[name] = fn
			end,
			Fire = function(_, ...)
				told[name] = { ... }
			end,
		}
	end,
})
local sources = {}
local function stub()
	H.Stub("ServerScriptService/GlobalServer/NetworkMeta", { Server = { Index = events }, Client = { Index = events } })
	H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", DatabaseService)
	H.Stub("ServerScriptService/GlobalServer/Services/EquipmentService", {})
	H.Stub("ServerScriptService/GlobalServer/Services/AnalyticsEventsService", {
		SetSource = function(_, source)
			table.insert(sources, source)
		end,
	})
	H.Stub("ServerScriptService/GlobalServer/Utils/commandContext", {})
	H.Stub("ReplicatedStorage/Packages/conch", { args = {}, register = function() end })
	H.Stub("ReplicatedStorage/Types/CommandTypes", {})
	H.Replace(
		"ServerScriptService/Server/Services/IndexService",
		ROOT .. "/src/Lobby/Server/Services/IndexService.luau"
	)
end

local IndexCore, PotionsCore, PrizesCore, TitlesCore, AchievementsCore, DataCore, SwitchesCore, Service
local function load()
	stub()
	H.require(GLOBAL .. "MapsCore").HasDeep = function()
		return IS_DEEP
	end
	DataCore = H.require(GLOBAL .. "DataCore")
	IndexCore = H.require(GLOBAL .. "IndexCore")
	PotionsCore = H.require(GLOBAL .. "PotionsCore")
	PrizesCore = H.require(GLOBAL .. "PrizesCore")
	TitlesCore = H.require(GLOBAL .. "TitlesCore")
	AchievementsCore = H.require(GLOBAL .. "AchievementsCore")
	SwitchesCore = H.require(GLOBAL .. "SwitchesCore")
	Service = H.require("ServerScriptService/Server/Services/IndexService")
end
load()

local function newProfile(): any
	return {
		Gems = 0,
		Xp = 0,
		Level = 1,
		OwnedClasses = {},
		Loadout = { Owned = {}, Equipped = {} },
		Achievements = {},
		Records = {},
		Entitlements = {},
	}
end

-- Discovers the first `count` of page `name` (all of them for nil).
local function discover(profile: any, name: string, count: number?)
	local fields = { Monsters = "Index", Bosses = "Index", Events = "Events", Relics = "Relics", Passives = "Passives" }
	local entries = IndexCore.ByName[name].Entries
	local into
	if name == "Potions" then
		profile.Mutation = profile.Mutation or { Found = {} }
		into = profile.Mutation.Found
	else
		into = profile[fields[name]] or {}
		profile[fields[name]] = into
	end
	for index = 1, count or #entries do
		into[entries[index].Name] = { Kills = 3, Met = 1, Found = 1, Brewed = 1 }
	end
end

-- What a Claim paid: how many, the Gems and the XP they come to.
local function claim(player: any, page: number): (number, number, number)
	told.Claimed = nil
	local had = if profiles[player] then profiles[player].Gems else 0
	listeners.Claim(player, page)
	local answer = told.Claimed
	check(answer ~= nil, `no answer to Claim {page}`)
	local gems, xp = 0, 0
	for index, key in answer[1] do
		local entry = IndexCore.PAGES[key].ById[answer[2][index]]
		gems += PrizesCore.AmountOf(entry.Prizes, "Gems")
		xp += PrizesCore.AmountOf(entry.Prizes, "Xp")
	end
	-- What is flown is what was paid.
	check(not profiles[player] or profiles[player].Gems == had + gems, `Claim {page} paid other than it said`)
	return #answer[1], gems, xp
end

local function gemsOf(name: string): number
	local gems = 0
	for _, entry in IndexCore.ByName[name].Entries do
		gems += PrizesCore.AmountOf(entry.Prizes, "Gems")
	end
	return gems
end

local function has(entries: { any }, name: string): boolean
	for _, entry in entries do
		if entry.Name == name then return true end
	end
	return false
end

-- ============================== The pages

local allGems, allXp = 0, 0
for order, page in IndexCore.PAGES do
	local keys = {}
	for _, entry in page.Entries do
		check(entry.Page == order and page.ById[entry.Id] == entry, `{entry.Key} is misplaced`)
		check(not keys[entry.Key], `{entry.Key} twice`)
		keys[entry.Key] = true
		allGems += PrizesCore.AmountOf(entry.Prizes, "Gems")
		allXp += PrizesCore.AmountOf(entry.Prizes, "Xp")
	end
	check(#page.Achievements > 0, `{page.Name} has no achievement`)
	local target = 0
	local words = {}
	for _, name in page.Achievements do
		local entry = AchievementsCore.ByName[name]
		check(entry ~= nil, `{page.Name}: no achievement {name}`)
		target += AchievementsCore.TargetOf(entry)
		table.insert(words, `{entry.Title} {PrizesCore.AmountOf(entry.Prizes, "Gems")} Gems`)
	end
	-- A boss may have one a version (the T-Rex's Broken and Crystal): the page's own are checked by name below.
	check(page.Name == "Bosses" or target == #page.Entries, `{page.Name}'s ask for {target} of {#page.Entries}`)
	print(
		string.format(
			"%-9s %2d  %5d Gems  page: %s",
			page.Name,
			#page.Entries,
			gemsOf(page.Name),
			table.concat(words, ", ")
		)
	)
end
print(`{IndexCore.TOTAL} discoveries, {allGems} Gems and {allXp} XP in all`)
check(
	AchievementsCore.TargetOf(AchievementsCore.ByName[IndexCore.WHOLE]) == IndexCore.TOTAL,
	"the whole index's target"
)

-- Each boss as a mission brings it, a version its own entry, and before them the plain T-Rex, the tutorial's alone.
local BOSS_PRIZES = { "BoneToPick", "Extinct", "BugSpray" }
-- In the order the game brings them.
local BOSSES = { "Skeleton T-Rex", "Spider Queen", "Red Queen", "Broken T-Rex", "Crystal T-Rex" }
local GIANTS = { "Crystal Giant", "Molten Giant", "Shattered Giant", "The Core" }
local isGiant = {}
for _, name in GIANTS do
	isGiant[name] = true
	if IS_DEEP then table.insert(BOSSES, name) end
end
-- Off, nothing the lobby can say of them: not a card, a count, a monster nor a word on the wire.
for _, enemy in IndexCore.ENEMIES do
	check(IS_DEEP or not isGiant[enemy.Name], `the {enemy.Name} is in the index's enemies`)
end
do
	local met = {}
	local asked = if IS_DEEP and IndexCore.DOES_WHOLE_ASK_GIANTS then #GIANTS else 0
	profiles[met] = newProfile()
	profiles[met].Index = {}
	for _, name in GIANTS do
		profiles[met].Index[name] = { Kills = 1, IsNew = true }
	end
	check(IndexCore.TotalFound(profiles[met]) == asked, "the giants met are counted wrong")
	Service.OnDataLoaded(met, profiles[met])
	check(#told.Sync[1] == (if IS_DEEP then #GIANTS else 0), `{#told.Sync[1]} giants are told to the lobby`)
	local paid = claim(met, 0)
	check(paid == (if IS_DEEP then #GIANTS else 0), `{paid} giants pay`)
	table.clear(sources)
	writes = 0
end
local looks = {}
check(#IndexCore.ByName.Bosses.Entries == #BOSSES, `{#IndexCore.ByName.Bosses.Entries} bosses are listed`)
for index, name in BOSSES do
	local entry = IndexCore.ByName.Bosses.Entries[index]
	check(entry ~= nil and entry.Name == name, `the {name} is not boss {index}`)
	check(not has(IndexCore.ByName.Monsters.Entries, name), `the {name} is a monster`)
end
for _, entry in IndexCore.ByName.Bosses.Entries do
	for _, field in { "IndexIcon", "IndexSilhouette", "Description" } do
		local value = entry.Data[field]
		check(value ~= nil and not looks[value], `the {entry.Name} has no {field} of its own`)
		if value then looks[value] = true end
	end
end
for _, entry in IndexCore.ByName.Bosses.Entries do
	check(
		IndexCore.IsTutorialOnly(entry.Data) == (entry.Name == "Skeleton T-Rex"),
		`the {entry.Name}: the tutorial's alone or not`
	)
end
-- A kill of any of them opens the lab's card of the bosses' shards.
for _, entry in IndexCore.ByName.Bosses.Entries do
	-- Nobody meets a giant before their first boss.
	if isGiant[entry.Name] then continue end
	check(
		PotionsCore.IsShardMet({ [entry.Name] = { Kills = 1 } }, entry.Data.Shard.Type),
		`the {entry.Name} opens no shards`
	)
end
check(#IndexCore.ByName.Bosses.Achievements == #BOSS_PRIZES, "the bosses' page has another count of prizes")
for _, name in BOSS_PRIZES do
	check(table.find(IndexCore.ByName.Bosses.Achievements, name) ~= nil, `the bosses' page gives no {name}`)
end
check(has(IndexCore.ByName.Monsters.Entries, "Egg Sac"), "the Spider Queen's egg sacs are gone")
-- The cave's monsters before the dig's, each map's by the wave they first come on, and each found where a mission is.
for _, name in { "Monsters", "Bosses" } do
	local lastMap, lastWave = "SpiderCave", 0
	for _, entry in IndexCore.ByName[name].Entries do
		local maps = IndexCore.MapsOf(entry.Data)
		if IndexCore.IsTutorialOnly(entry.Data) then
			check(#maps == 0, `the {entry.Name} is found on a map besides the tutorial`)
			continue
		end
		if isGiant[entry.Name] then
			check(#maps == 2, `the {entry.Name} is found on {#maps} maps`)
			continue
		end
		check(#maps == 1, `the {entry.Name} is found on {#maps} maps`)
		if maps[1] ~= lastMap then
			check(lastMap == "SpiderCave" and maps[1] == "FossilDig", `the {entry.Name} is out of its map's place`)
			lastMap, lastWave = maps[1], 0
		end
		check(entry.Data.IntroRound >= lastWave, `the {entry.Name} is out of its wave's place`)
		lastWave = entry.Data.IntroRound
		print(string.format("%-9s %-18s %-11s wave %d", name, entry.Name, maps[1] or "", lastWave))
	end
end

-- The details panel gives a description three lines and cuts what is past them without a word: the longest that fits.
local MOST_LETTERS = 114
for _, page in IndexCore.PAGES do
	for _, entry in page.Entries do
		local line: string = entry.Data.Description
		check(#line <= MOST_LETTERS, `{entry.Name}'s description is {#line} letters, over {MOST_LETTERS}`)
	end
end

-- ============================== Claiming

local one = {}
profiles[one] = newProfile()
check(claim(one, 0) == 0 and claim(one, 1) == 0, "a new profile was paid something")
check(writes == 0, "a refused claim wrote")
discover(profiles[one], "Monsters", 3)
discover(profiles[one], "Passives", 1)
local count, gems, xp = claim(one, 1)
check(count == 3 and gems == 75 and xp == 15, `half a page paid {count}, {gems}, {xp}`)
check(profiles[one].Gems == 75 and profiles[one].Xp == 15, "it is not in the profile")
check(sources[1] == "Index", "it named no source")
-- The same page again, then the whole index at the same moment: each paid once.
local before = writes
check(claim(one, 1) == 0 and profiles[one].Gems == 75 and writes == before, "a page was paid twice")
check(#told.ClaimedSync[1] == 3, "a refused claim is not put right")
check(claim(one, 0) == 1 and profiles[one].Gems == 100, "CLAIM ALL after its page")
check(claim(one, 0) == 0 and claim(one, 6) == 0, "a page after CLAIM ALL")
-- What is found later on a page already paid.
discover(profiles[one], "Monsters", 5)
check(claim(one, 1) == 2 and profiles[one].Gems == 150, "two more on a paid page")
-- Forged: no such page, a page with nothing on it.
for _, forged in { 2, 7, 9, 255, -1, 0.5, 0 / 0, math.huge } do
	check(claim(one, forged) == 0 and profiles[one].Gems == 150, `forged page {forged} paid`)
end

-- Nobody's save open.
check(claim({}, 0) == 0, "paid with no profile")

-- An old save: everything found before there were prizes, a page at a time or whole.
local veteran = newProfile()
for name in IndexCore.ByName do
	discover(veteran, name)
end
veteran.Index["A Monster Long Gone"] = { Kills = 9 }
local two = {}
profiles[two] = veteran
local _, relicGems = claim(two, 5)
check(relicGems == gemsOf("Relics"), `the relics' page paid {relicGems}`)
before = writes
count, gems = claim(two, 0)
local listed = 0
for _, page in IndexCore.PAGES do
	listed += #page.Entries
end
check(count == listed - #IndexCore.ByName.Relics.Entries, `CLAIM ALL took {count}`)
check(gems == allGems - relicGems and writes == before + 1, "CLAIM ALL's Gems, in one write")
check(profiles[two].Gems == allGems, "the whole index's Gems")
local level = profiles[two].Level * 100 + profiles[two].Xp - 100
check(profiles[two].Level > 20 or level == allXp, `the whole index's XP: {level}`)

-- Off live.
discover(profiles[one], "Passives", 3)
SwitchesCore.Set({ Systems = { IndexPrizes = true } } :: any)
check(claim(one, 0) == 0, "claimed while off")
SwitchesCore.Set({} :: any)
check(claim(one, 0) == 2, "what waited while off is gone")

-- ============================== The tutorial's kills

-- The Game place's IndexService on the real unsavedRun and hasPlayed: what the tutorial kills is in the index once it is
-- behind the player, and never makes whoever drops out of it somebody who has played.
do
	local GAME = "ServerScriptService/Server/"
	local present = {}
	local connected = {}
	local function fakeSignal(name: string)
		return {
			Connect = function(_, fn)
				connected[name] = fn
			end,
		}
	end
	H.StubService("Players", {
		GetPlayers = function()
			return present
		end,
	})
	H.Stub(GAME .. "Services/EnemiesService", { OnEnemyDied = fakeSignal("Died") })
	H.Stub(
		GAME .. "Services/EventsService",
		{ OnEventMet = fakeSignal("Met"), OnEventCompleted = fakeSignal("Completed") }
	)
	H.Stub(GAME .. "Services/RelicsService", { OnFound = fakeSignal("Relic") })
	H.Stub(GAME .. "Services/UpgradesService", { OnFound = fakeSignal("Passive") })
	local realClock = H.Os
	local now = 0
	H.Os = setmetatable({
		clock = function()
			return now
		end,
	}, { __index = os }) :: any
	H.Replace(GAME .. "Services/GameIndex", ROOT .. "/src/Game/Server/Services/IndexService.luau")
	local GameIndex = H.require(GAME .. "Services/GameIndex")
	local unsavedRun = H.require(GAME .. "Utils/unsavedRun")
	local hasPlayed = H.require("ServerScriptService/GlobalServer/Utils/hasPlayed")
	local ids = H.require("ReplicatedStorage/Types/Enums/Data/EEnemiesIds")
	local function data(id: number): any
		return DataCore.Enemies.ById[id]
	end
	local function join(step: number): any
		local player = {}
		profiles[player] = newProfile()
		profiles[player].Tutorial = { Step = step }
		table.clear(present)
		present[1] = player
		return player
	end
	local function wait()
		now += 4
		H.step(1)
	end
	local function fight(player: any)
		for _ = 1, 9 do
			connected.Died(nil, data(ids.Basic), player)
		end
		connected.Died(nil, data(ids.Fast), player)
		connected.Died(nil, data(ids.Heavy), player)
		connected.Died(nil, data(ids.TRex), player)
	end

	unsavedRun.IsOn = true
	local finisher = join(0)
	fight(finisher)
	local written = writes
	wait()
	check(
		profiles[finisher].Index == nil and writes == written,
		"the tutorial's kills were written half way through it"
	)
	profiles[finisher].Tutorial.Step = 1
	unsavedRun.IsOn = false
	wait()
	local index = profiles[finisher].Index
	check(index ~= nil and index.Mummy.Kills == 9, "the tutorial's mummies do not count")
	check(index ~= nil and index["Skeleton T-Rex"] ~= nil, "the tutorial's T-Rex does not count")
	check(index ~= nil and index["Skeleton T-Rex"].IsNew == true, "the T-Rex is not to be revealed")
	check(writes == written + 1, "the tutorial's kills took more than one write")
	GameIndex.OnPlayerDisconnected(finisher)
	local paidCount, paidGems = claim(finisher, 0)
	check(paidCount == 3 and paidGems == 2 * 25 + 250, `the tutorial's finds paid {paidCount}, {paidGems}`)
	print(`the tutorial's finds pay {paidGems} Gems on two monsters and the T-Rex`)

	-- Through it, the server shutting down before the next flush: written as they leave.
	unsavedRun.IsOn = true
	local quick = join(0)
	fight(quick)
	profiles[quick].Tutorial.Step = 1
	GameIndex.OnPlayerDisconnected(quick)
	check(profiles[quick].Index ~= nil and profiles[quick].Index.Mummy.Kills == 9, "lost by whoever left at once")

	-- Out of it half way: sent back to it, and what they did before does not count twice.
	local dropped = join(0)
	fight(dropped)
	GameIndex.OnPlayerDisconnected(dropped)
	unsavedRun.IsOn = false
	wait()
	check(profiles[dropped].Index == nil, "a tutorial left half way was written")
	check(not hasPlayed(profiles[dropped]), "whoever drops out of the tutorial is never sent back to it")

	-- Never in the tutorial: another version of him finds him, with no kill of his.
	local late = join(0)
	connected.Died(nil, data(ids.SpiderQueen), late)
	connected.Died(nil, data(ids.RedQueen), late)
	wait()
	check(profiles[late].Index["Skeleton T-Rex"] == nil, "a Queen found the T-Rex")
	connected.Died(nil, data(ids.BrokenTRex), late)
	wait()
	local his = profiles[late].Index["Skeleton T-Rex"]
	check(his ~= nil and his.Kills == 0, "the Broken T-Rex does not find the whole one")
	check(profiles[late].Index["Broken T-Rex"].Kills == 1, "the Broken T-Rex's own kill")
	-- And whoever has him keeps the kills they had.
	connected.Died(nil, data(ids.CrystalTRex), finisher)
	wait()
	check(profiles[finisher].Index["Skeleton T-Rex"].Kills == 1, "a version's kill was counted as his")
	H.Os = realClock
end

-- ============================== The pages' achievements

local function ready(profile: any): { [string]: boolean }
	local names = {}
	for _, entry in AchievementsCore.ReadyOf(profile) do
		names[entry.Name] = true
	end
	return names
end
local half = newProfile()
discover(half, "Passives", 9)
check(not ready(half).PoweredUp, "nine passives finished POWERED UP")
discover(half, "Passives")
check(ready(half).PoweredUp, "ten did not")
check(not ready(half).Curator, "one page is the whole index")
local whole = ready(veteran)
for _, name in { "MonsterExpert", "SeenItAll", "PotionMaster", "RelicHunter", "PoweredUp", "Curator" } do
	check(whole[name], `a whole index has no {name}`)
end
-- What a console command discovered finishes none.
local cheat = newProfile()
local clean = AchievementsCore.CountsOf(cheat)
for name in IndexCore.ByName do
	discover(cheat, name)
end
cheat.Cheated = {}
AchievementsCore.SetAside(cheat.Cheated, clean, AchievementsCore.CountsOf(cheat))
check(next(ready(cheat)) == nil, `a command finished {next(ready(cheat))}`)

-- ============================== A renamed discovery

-- A claim is kept by its thing's Name: a save from before a rename goes through DatabaseService's own migrations, and is
-- neither paid again nor told that it has found less. The renames are read off the migrations' text.
do
	local source = require("@lune/fs").readFile(ROOT .. "/src/Global/Server/Services/DatabaseService.luau")
	local current: { [string]: string } = {}
	for _, entry in IndexCore.ByName.Relics.Entries do
		current[entry.Name] = entry.Key
	end
	local old = newProfile()
	old.Relics, old.IndexClaimed = {}, { ["Monsters:Mummy"] = true }
	old.Index = { Mummy = { Kills = 3 } }
	local names, renames = {}, 0
	for before, after in string.gmatch(source, '%["([^"\n]+)"%] = "([^"\n]+)"') do
		if not current[after] then continue end
		renames += 1
		names[after] = true
		old.Relics[before] = { Found = 2 }
		-- One in two was paid for.
		if renames % 2 == 1 then old.IndexClaimed[`Relics:{before}`] = true end
	end
	check(renames > 0, "no relic's rename in the migrations")

	local migrations: { any } = {}
	H.Stub("ReplicatedStorage/Packages/DocumentService", {
		DocumentStore = {
			new = function(options)
				migrations = options.migrations
				return {}
			end,
		},
	})
	H.Stub("ReplicatedStorage/Packages/Ignis", {
		Register = function(module)
			return module
		end,
		RegisterLifecycle = function()
			return {}
		end,
	})
	H.StubService("DataStoreService", {
		GetDataStore = function()
			return {}
		end,
	})
	H.Replace(
		"ServerScriptService/GlobalServer/Services/RealDatabase",
		ROOT .. "/src/Global/Server/Services/DatabaseService.luau"
	)
	-- It asks the engine for more once loaded: the store is made before that.
	pcall(H.require, "ServerScriptService/GlobalServer/Services/RealDatabase")
	check(#migrations > 0, "DatabaseService's migrations were not read")
	local moved: any = old
	for _, migration in migrations do
		moved = migration.migrate(moved)
	end

	local player = {}
	profiles[player] = moved
	local count = 0
	for name in moved.Relics do
		check(names[name], `{name} was left under a name no relic has`)
		count += 1
	end
	check(count == renames, `{count} of {renames} renamed relics came through`)
	check(claim(player, 1) == 0, "a monster paid for was paid again by a rename")
	check(claim(player, 5) == renames // 2, "a renamed relic already paid for was paid again, or one waiting was lost")
	check(claim(player, 0) == 0, "a renamed relic was paid twice")
	print(`{renames} renamed relics came through the migrations`)
end

-- ============================== A save from before the T-Rex's missions

-- Both of them off, as they were until 2026-12-24: a player who finished every page then, and one who found it all but
-- was not paid for it yet.
local HIS_MISSIONS = { "TRex", "Bravo" }
for _, name in HIS_MISSIONS do
	H.Rewrite[`ReplicatedStorage/Data/Missions/{name}`] = function(source: string): string
		local off, changed = string.gsub(source, "Enabled = true", "Enabled = false")
		check(changed == 1, `{name} is not on in the game`)
		return off
	end
end
H.Forget()
load()
for _, name in { "Broken T-Rex", "Crystal T-Rex" } do
	check(not has(IndexCore.ByName.Bosses.Entries, name), `the {name} is asked for with no mission of his`)
end
local now = 1790000000
local three = {}
profiles[three] = newProfile()
for name in IndexCore.ByName do
	discover(profiles[three], name)
end
claim(three, 0)
local finished = profiles[three]
for _, name in { "MonsterExpert", "Curator", "BugSpray" } do
	finished.Achievements[name] = now
end
local late = newProfile()
discover(late, "Monsters")
discover(late, "Bosses")

-- The game as it is again.
for _, name in HIS_MISSIONS do
	H.Rewrite[`ReplicatedStorage/Data/Missions/{name}`] = nil
end
H.Forget()
load()
check(#IndexCore.ByName.Bosses.Entries == #BOSSES, "his missions are on and the page has not grown")
check(has(IndexCore.ByName.Monsters.Entries, "Long Neck"), "the Long Neck is missing")
check(#IndexCore.ByName.Bosses.Achievements == #BOSS_PRIZES, "the grown page has another count of prizes")
-- Whoever finished the page keeps what it gave, and has him to find and claim.
for _, name in { "Monster Expert", "Curator" } do
	check(TitlesCore.Owns(finished, TitlesCore.ByName[name]), `{name} was taken back as the page grew`)
end
local again = ready(finished)
check(not again.MonsterExpert and not again.Curator and not again.BugSpray, "a grown page paid twice")
check(claim(three, 0) == 0, "a grown page paid for what is not found")
finished.Index["Broken T-Rex"] = { Kills = 1 }
finished.BossFights = { ["Skeleton T-Rex"] = 1, ["Broken T-Rex"] = 1 }
count, gems = claim(three, 0)
check(count == 1 and gems == 250, `he paid {count}, {gems}`)
check(not ready(finished).Extinct, "EXTINCT for the one who got away")
check(ready(finished).BoneToPick, "no BONE TO PICK for the one who got away")
finished.BossFights = { ["Skeleton T-Rex"] = 2, ["Broken T-Rex"] = 1, ["Crystal T-Rex"] = 1 }
check(ready(finished).Extinct, "his page's prize")
-- Whoever had not is asked for all of it.
check(ready(late).MonsterExpert, "his coming took a finished page of monsters back")

-- ============================== The screen

-- The real Claims and Parts on a clock of their own, against the real service: a player who opens, picks pages, shuts and
-- presses CLAIM ALL at any moment. Nothing may be paid twice, held for good, flown twice or lost.
H.Forget()
H.Stub("ReplicatedStorage/Data/Missions/Drill", missions)
load()
local UI = "StarterPlayer/StarterPlayerScripts/GlobalClient/UI/"
local INDEX = "StarterPlayer/StarterPlayerScripts/Client/Controllers/IndexController/"
local clock = 0
-- Whatever a look asks for: a table of itself, worth 0.
local anything: any = setmetatable({}, {
	__index = function(self)
		return self
	end,
	__call = function(self)
		return self
	end,
	__add = function(_, other)
		return if type(other) == "number" then other else 0
	end,
})
local function newSource(value: any)
	return function(...)
		if select("#", ...) > 0 then value = ... end
		return value
	end
end
H.Stub("ReplicatedStorage/Packages/vide", {
	source = newSource,
	create = anything,
	derive = function(fn)
		return fn
	end,
	batch = function(fn)
		fn()
	end,
})
for _, name in { "Hand", "Motion", "ScreenMotion", "Theme" } do
	H.Stub(UI .. name, anything)
end
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/padlock", { OPEN_SECONDS = 0.5, CLICK_SECONDS = 0.2 })
H.Stub(UI .. "UiClock", {
	Now = function()
		return clock
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/uiSounds", {
	Reward = function() end,
	Unlock = function() end,
	Play = function() end,
})
-- A payout lands whole FLY seconds on; a new burst hands over the old one's first (GemPayout).
local FLY = 1.45
local flown = { Gems = 0, Xp = 0 }
H.Stub(UI .. "GemPayout", {
	Build = function(_, _, picture)
		local land, landsAt = nil, 0
		local function settle()
			local onLand = land
			land = nil
			if onLand then onLand(0) end
		end
		return {
			Layer = {},
			Burst = function(_, amount, now, onLand)
				settle()
				local kind = if picture then "Xp" else "Gems"
				flown[kind] += amount
				land, landsAt = onLand, now + FLY
			end,
			Step = function(now)
				if land and now >= landsAt then settle() end
				return land ~= nil
			end,
		}
	end,
})
for _, name in { "Claims", "Parts", "Types" } do
	H.Replace(INDEX .. name, `{ROOT}/src/Lobby/Client/Controllers/IndexController/{name}.luau`)
end
local Claims = H.require(INDEX .. "Claims")
local Parts = H.require(INDEX .. "Parts")
local random = H.Random.new(11)

local function piece(y: number)
	local Vector2 = require("@lune/roblox").Vector2
	return {
		Parent = {},
		AbsolutePosition = Vector2.new(0, y),
		AbsoluteSize = Vector2.new(10, 10),
		AbsoluteWindowSize = Vector2.new(900, 600),
	}
end

local mostFlown, visits, reads = 0, 0, 0
for try = 1, 400 do
	local player = {}
	local profile = newProfile()
	profile.Gems = 100
	for name in IndexCore.ByName do
		discover(profile, name, random:NextInteger(0, #IndexCore.ByName[name].Entries))
	end
	profiles[player] = profile
	local state = {
		ToggledAt = newSource(-math.huge),
		CategoryAt = newSource(-math.huge),
		IsOpen = newSource(false),
		Category = newSource(1),
		Claimed = newSource({}),
		Strikes = newSource({}),
		IsAskingAll = newSource(false),
		Unstruck = newSource(0),
		Scale = newSource(1),
		IsPaying = function()
			return true
		end,
	}
	for _, name in { "Kills", "EventsMet", "Potions", "RelicsFound" } do
		state[name] = newSource({})
	end
	for _, name in { "RevealAt", "EventsRevealAt", "PotionsRevealAt", "RelicsRevealAt" } do
		state[name] = newSource({})
	end
	-- What the Syncs tell of the save.
	local kept =
		{ profile.Index, profile.Index, profile.Events, profile.Mutation.Found, profile.Relics, profile.Passives }
	local into = { state.Kills, state.Kills, state.EventsMet, state.Potions, state.RelicsFound, state.RelicsFound }
	for key, category in Parts.CATEGORIES do
		for _, record in Parts.RecordsOf(category) do
			if kept[key][record.Name] then into[key]()[record.Id] = 1 end
		end
	end
	local owedAtFirst = 0
	for _, entry in IndexCore.ReadyOf(profile, 0) do
		owedAtFirst += PrizesCore.AmountOf(entry.Prizes, "Gems")
	end

	-- Every discovery wears NEW as the visit starts.
	local unread = {}
	for key, category in Parts.CATEGORIES do
		unread[key] = {}
		for _, record in Parts.RecordsOf(category) do
			if kept[key][record.Name] then unread[key][record.Id] = true end
		end
	end

	local line: { { At: number, Run: () -> () } } = {}
	local claims
	claims = Claims.New(state, {
		Ask = function(page)
			local delay = random:NextNumber(0.03, 0.3)
			local at = math.max(clock + delay, if #line > 0 then line[#line].At else 0)
			table.insert(line, {
				At = at,
				Run = function()
					told.Claimed = nil
					listeners.Claim(player, page)
					claims.Answer(told.Claimed[1], told.Claimed[2])
				end,
			})
		end,
		LevelAndXp = function()
			return profiles[player].Level, profiles[player].Xp
		end,
		Stir = function() end,
		UnreadOf = function(key)
			return unread[key]
		end,
		Read = function(key, id)
			check(unread[key][id], `try {try}: {key}/{id} read twice`)
			check(not Parts.IsReady(state, key, id), `try {try}: {key}/{id} read before it was paid`)
			unread[key][id] = nil
			reads += 1
		end,
	})
	claims.Layers()
	claims.SetGemsTarget(piece(0))
	claims.SetXpTarget(piece(0))
	claims.MarkWindow(piece(0))
	for key in Parts.CATEGORIES do
		claims.MarkGlyph(key, piece(0))
	end
	local cards = {}
	local function build(key: number)
		for card, glyph in cards do
			claims.MarkGlyph(card, glyph, true)
		end
		table.clear(cards)
		for order, record in Parts.RecordsOf(Parts.CATEGORIES[key]) do
			local card = Parts.PrizeKey(key, record.Id)
			cards[card] = piece(((order - 1) // 4) * 219)
			claims.MarkGlyph(card, cards[card])
		end
	end
	build(1)

	flown.Gems, flown.Xp = 0, 0
	local shown = 100
	local actAt = clock
	local endsAt = clock + 9
	local wasShut = false
	while clock < endsAt + 6 do
		clock += 1 / 30
		while line[1] and clock >= line[1].At do
			table.remove(line, 1).Run()
		end
		if clock >= actAt then
			actAt = clock + random:NextNumber(0.05, 1.6)
			local act = random:NextInteger(1, 10)
			if clock > endsAt then
				-- The last look is a long one, and CLAIM ALL pays what is left.
				actAt = math.huge
				if not state.IsOpen() then
					state.IsOpen(true)
					state.ToggledAt(clock)
				end
				claims.ClaimAll()
			elseif not state.IsOpen() then
				state.IsOpen(true)
				state.ToggledAt(clock)
			elseif act <= 6 then
				local key = random:NextInteger(1, 6)
				if key ~= state.Category() then
					state.Category(key)
					state.CategoryAt(clock)
					build(key)
					visits += 1
				end
			elseif act <= 8 then
				claims.ClaimAll()
			else
				state.IsOpen(false)
				state.ToggledAt(clock)
				wasShut = true
			end
		end
		claims.Step(clock)

		local now = profiles[player].Gems - claims.HeldGems()
		check(claims.HeldGems() >= 0 and claims.HeldXp() >= 0, `try {try}: less than nothing held`)
		check(now >= shown, `try {try}: the counter fell from {shown} to {now}`)
		check(state.Unstruck() >= 0 and state.Unstruck() <= claims.HeldGems(), `try {try}: CLAIM ALL's number`)
		shown = now
	end
	check(claims.HeldGems() == 0 and claims.HeldXp() == 0, `try {try}: {claims.HeldGems()} Gems held for good`)
	check(profiles[player].Gems == 100 + owedAtFirst, `try {try}: paid {profiles[player].Gems - 100} of {owedAtFirst}`)
	check(flown.Gems <= owedAtFirst, `try {try}: {flown.Gems} Gems flew of {owedAtFirst}`)
	check(wasShut or flown.Gems == owedAtFirst, `try {try}: {flown.Gems} Gems flew of {owedAtFirst}, never shut`)
	check(
		not claims.IsPayingOut() and not state.IsAskingAll() and state.Unstruck() == 0,
		`try {try}: something still runs`
	)
	-- The page the last look ends on: read as far as the window shows, and no further.
	for order, record in Parts.RecordsOf(Parts.CATEGORIES[state.Category()]) do
		local isSeen = ((order - 1) // 4) * 219 + 5 <= 600
		if isSeen then
			check(not unread[state.Category()][record.Id], `try {try}: {record.Name} still wears NEW after 6 s in view`)
		end
	end
	mostFlown += flown.Gems / math.max(owedAtFirst, 1) / 400
end
print(
	string.format(
		"400 visits, %d pages picked: %d%% of the Gems flew, the rest went in as the screen shut",
		visits,
		mostFlown * 100
	)
)

-- ============================== The pace

if process.args[2] == "pace" then
	H.Forget()
	H.Stub("ReplicatedStorage/Data/Missions/Drill", missions)
	load()
	-- A run of economy.luau's players (Balance.md section 18): how many an hour's play a day is, the last wave, the events
	-- met, the passives picked, the relics by rarity (chests bought, hunts and bosses'), the bosses killed, and the
	-- potions brewed a day with the Boss shards an hour drops. GUESSES, the relics' above all.
	local PLAYERS = {
		{
			Name = "new",
			Runs = 8.7,
			Wave = 12,
			Events = 1,
			Cards = 2,
			Relics = { 0.5, 0.06, 0, 0 },
			Boss = 0,
			Shards = 0,
		},
		{
			Name = "regular",
			Runs = 4.3,
			Wave = 25,
			Events = 3,
			Cards = 5,
			Relics = { 2, 0.9, 0.15, 0.03 },
			Boss = 1,
			Shards = 2.2,
		},
		{
			Name = "good",
			Runs = 2.7,
			Wave = 45,
			Events = 6,
			Cards = 9,
			Relics = { 4, 3, 1, 0.25 },
			Boss = 2,
			Shards = 2.7,
		},
	}
	local DAYS = { 1, 2, 3, 7, 14, 28, 60 }
	local TRIES = 60
	local ERarities = H.require("ReplicatedStorage/Types/Enums/ERarities")
	local EShardsIds = H.require("ReplicatedStorage/Types/Enums/Data/EShardsIds")
	local ORDER = { ERarities.Common, ERarities.Rare, ERarities.Epic, ERarities.Legendary }
	local random = H.Random.new(7)

	local function times(mean: number): number
		return math.floor(mean) + (if random:NextNumber() < mean % 1 then 1 else 0)
	end

	local relicsBy = {}
	for _, relic in DataCore.Relics.All do
		relicsBy[relic.Rarity] = relicsBy[relic.Rarity] or {}
		table.insert(relicsBy[relic.Rarity], relic.Name)
	end
	local function anyOf(names: { any }): any
		return names[random:NextInteger(1, #names)]
	end

	print("\nGems the index has paid by the end of a day, an hour a day: its discoveries + its pages' new achievements")
	print(`{string.format("%-10s", "")}first run  {table.concat(DAYS, "      ")}`)
	for _, player in PLAYERS do
		local byDay = table.create(60, 0)
		local pagesBy = table.create(60, 0)
		local firstRun = 0
		for _ = 1, TRIES do
			local profile = newProfile()
			profile.Index, profile.Events, profile.Relics, profile.Passives = {}, {}, {}, {}
			profile.Mutation = { Found = {} }
			-- What the tutorial's kills found.
			for _, name in { "Mummy", "Tomb Cat", "Skeleton T-Rex" } do
				profile.Index[name] = { Kills = 1 }
			end
			local owed, bossShards = 0, 0
			local function run()
				for _, entry in IndexCore.ByName.Monsters.Entries do
					local enemy = entry.Data
					local isMet = if enemy.ComesWith then player.Boss > 0 else enemy.IntroRound <= player.Wave
					if isMet then profile.Index[entry.Name] = { Kills = 1 } end
				end
				if player.Boss > 0 then profile.Index["Spider Queen"] = { Kills = 1 } end
				for _ = 1, times(player.Events) do
					profile.Events[anyOf(DataCore.Events.All).Name] = { Met = 1 }
				end
				for _ = 1, times(player.Cards) do
					profile.Passives[anyOf(DataCore.Upgrades.All).Name] = { Found = 1 }
				end
				for step, mean in player.Relics do
					for _ = 1, times(mean) do
						profile.Relics[anyOf(relicsBy[ORDER[step]])] = { Found = 1 }
					end
				end
			end
			local function paid(): number
				local total = 0
				for _, entry in IndexCore.ReadyOf(profile, 0) do
					total += PrizesCore.AmountOf(entry.Prizes, "Gems")
				end
				return total
			end
			run()
			firstRun += paid() / TRIES
			local left = -1
			for day = 1, 60 do
				owed += player.Runs + left
				left = 0
				while owed >= 1 do
					owed -= 1
					run()
				end
				bossShards += player.Shards
				local brewed = 0
				for _, potion in DataCore.Potions.All do
					if brewed >= 2 then break end
					if profile.Mutation.Found[potion.Name] then continue end
					local needsBoss = table.find(potion.Shards, EShardsIds.Boss) ~= nil
					if needsBoss and bossShards < 2 then continue end
					if needsBoss then
						bossShards -= 2
					end
					profile.Mutation.Found[potion.Name] = { Brewed = 1 }
					brewed += 1
				end
				byDay[day] += paid() / TRIES
				local done = ready(profile)
				for _, name in { "MonsterExpert", "PotionMaster", "PoweredUp" } do
					if not done[name] then continue end
					pagesBy[day] += PrizesCore.AmountOf(AchievementsCore.ByName[name].Prizes, "Gems") / TRIES
				end
			end
		end
		local cells = {}
		for _, day in DAYS do
			table.insert(cells, string.format("%d+%d", byDay[day], pagesBy[day]))
		end
		print(string.format("%-10s%-10d %s", player.Name, firstRun, table.concat(cells, "  ")))
	end
end

print(if failures == 0 then "every check passed" else `{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
