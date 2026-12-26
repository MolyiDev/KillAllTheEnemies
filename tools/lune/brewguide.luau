-- GOOBER's first brew (PotionsCore.FIRST) on the real lobby MutationService, with the profile store and the network faked:
-- who is offered it, its shards given once whatever a client sends, its potion sure to be Epic and only the first, and
-- where it stands after leaving half way, skipping, or spending the shards elsewhere.
-- Run from the repo root, after changing it, the recipe it uses or what a brew writes:
--   lune run tools/lune/brewguide.luau "$PWD"
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)

local failures, checks = 0, 0
local function check(isTrue: boolean, what: string)
	checks += 1
	if isTrue then return end
	failures += 1
	if failures <= 30 then print(`FAILED: {what}`) end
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

local profiles, changed = {}, {}
local DatabaseService = { OnProfileChanged = {
	Connect = function(_, fn)
		table.insert(changed, fn)
	end,
} }
function DatabaseService.Get(player)
	return profiles[player]
end
function DatabaseService.Update(player, mutate)
	local old = profiles[player]
	if not old then return false end
	local draft = deepClone(old)
	if mutate(draft) == false then return false end
	profiles[player] = draft
	for _, fn in changed do
		fn(player, draft, old)
	end
	return true
end

local listeners, told, notes, sources = {}, {}, {}, {}
local network = setmetatable({}, {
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
local anything: any = setmetatable({}, {
	__index = function()
		return function()
			return {}
		end
	end,
})
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
H.Stub("ReplicatedStorage/Packages/conch", { args = anything, register = function() end })
H.Stub("ReplicatedStorage/Types/CommandTypes", anything)
H.Stub(
	"ServerScriptService/GlobalServer/NetworkMeta",
	{ Server = { Mutation = network }, Client = { Mutation = network } }
)
H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", DatabaseService)
H.Stub("ServerScriptService/GlobalServer/Services/PurchasesService", { Register = function() end })
H.Stub("ServerScriptService/GlobalServer/Services/ShopService", {
	IsRandomRestricted = function()
		return false
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/AnalyticsEventsService", {
	SetSource = function(_, source)
		table.insert(sources, source)
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/VisitsService", {
	Note = function(_, text)
		table.insert(notes, text)
	end,
	NoteOnce = function(_, text)
		table.insert(notes, text)
	end,
})
for _, name in { "commandContext", "commandSaves", "commandTargets", "prizes" } do
	H.Stub(`ServerScriptService/GlobalServer/Utils/{name}`, anything)
end
H.Replace(
	"ServerScriptService/Server/Services/MutationService",
	`{ROOT}/src/Lobby/Server/Services/MutationService.luau`
)
for _, name in { "DailyRewardsCore", "AfkCore" } do
	H.Replace(`ReplicatedStorage/Shared/Core/{name}`, `{ROOT}/src/Lobby/Shared/Core/{name}.luau`)
end

local PotionsCore = H.require("ReplicatedStorage/GlobalShared/Core/PotionsCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local Mutation = H.require("ServerScriptService/Server/Services/MutationService")
local EGuide = PotionsCore.EGuide
local RECIPE = DataCore.Potions.ById[PotionsCore.FIRST.Recipe]
local EPIC = PotionsCore.RARITY_NAMES[PotionsCore.FIRST.Rarity]
local one = DataCore.Shards.ById[RECIPE.Shards[1]]
local two = DataCore.Shards.ById[RECIPE.Shards[2]]

local player = { Parent = true }
local function join(mutation: any?)
	table.clear(told)
	table.clear(notes)
	profiles[player] = { Gems = 0, Level = 1, Entitlements = {}, Index = {}, Mutation = mutation }
	Mutation.OnDataLoaded(player)
end
local function lab(): any
	return told.Sync[1]
end
local function held(shard: any): number
	local mutation = profiles[player].Mutation
	return if mutation then mutation.Energy[shard.Name] or 0 else 0
end
local function brew(): any
	told.Brewed = nil
	listeners.Brew(player, one.Id, two.Id, 1)
	return told.Brewed[1]
end
local function lastPotion(): any
	local potions = profiles[player].Mutation.Potions
	return potions[#potions]
end

-- ============================== All the way through

join()
check(lab().Guide == EGuide.Owed, "a new player is owed it")
check(#brew() == 0, "with no shards nothing brews")
listeners.Guide(player, false)
check(held(one) == one.Cost and held(two) == two.Cost, "the shards of one brew are given")
check(lab().Guide == EGuide.Given, "and it says so")
check(#lab().Discovered == 2, "their types are known from then on")
check(sources[#sources] == "BrewGuide", "their source is named")
for _ = 1, 20 do
	listeners.Guide(player, false)
end
check(held(one) == one.Cost and held(two) == two.Cost, "asked for again nothing more is given")
check(#brew() == 1, "the brew goes")
check(lastPotion().Rarity == EPIC and lastPotion().Name == RECIPE.Name, "the first potion is the Epic one")
check(held(one) == 0 and held(two) == 0, "the shards are spent")
check(lab().Guide == EGuide.None and #lab().Discovered == 2, "it is over, and the spent types stay known")
check(lab().BrewsLeft == PotionsCore.BREWS_PER_DAY - 1, "it took one of the day's brews")
listeners.Equip(player, lastPotion().Id)
check(profiles[player].Mutation.Equipped[1] == lastPotion().Id, "the potion is equipped")
listeners.Guide(player, true)
check(profiles[player].Mutation.Guide == "Done", "it is ended")
check(table.find(notes, "First brew: done") ~= nil, "a line of the visit says it was done")
listeners.Guide(player, false)
check(held(one) == 0, "ended, it gives nothing")

-- The second potion is rolled like any other's: a sure Epic for ever would show as every one of many.
do
	local epics = 0
	for _ = 1, 300 do
		local mutation = profiles[player].Mutation
		mutation.Energy = { [one.Name] = one.Cost, [two.Name] = two.Cost }
		mutation.BrewsUsed = 0
		mutation.Potions = {}
		mutation.Equipped = {}
		brew()
		if lastPotion().Rarity == EPIC then
			epics += 1
		end
	end
	check(epics > 5 and epics < 90, `later ones are rolled: {epics} of 300 Epic`)
end

-- ============================== The other ways

-- Skipped: over, the shards are theirs, and the first potion out of them is still the Epic one.
join()
listeners.Guide(player, false)
listeners.Guide(player, true)
check(lab().Guide == EGuide.None and held(one) == one.Cost, "skipped it is over, and the shards stay")
check(table.find(notes, "First brew: skipped") ~= nil, "a line of the visit says it was skipped")
brew()
check(lastPotion().Rarity == EPIC, "the first potion is Epic all the same")

-- Skipped before a gift was asked for: nothing is given after.
join()
listeners.Guide(player, true)
listeners.Guide(player, false)
check(held(one) == 0, "ended first, it gives nothing")

-- Left half way: it goes on from the brew, with no second gift; the shards spent elsewhere, it is not offered again.
join()
listeners.Guide(player, false)
join(deepClone(profiles[player].Mutation))
check(lab().Guide == EGuide.Given, "come back, it goes on")
profiles[player].Mutation.Energy[one.Name] = nil
join(deepClone(profiles[player].Mutation))
check(lab().Guide == EGuide.None, "the shards spent elsewhere, it is not offered")

-- Whoever has brewed, or has no brew left today, is not taught.
do
	local mutation = PotionsCore.Empty()
	mutation.Found[RECIPE.Name] = { Brewed = 1 }
	join(mutation)
	check(lab().Guide == EGuide.None, "whoever has brewed is not taught")
	listeners.Guide(player, false)
	check(held(one) == 0, "nor given anything")
end

-- Shards of their own are added to, up to what they can hold.
do
	local mutation = PotionsCore.Empty()
	mutation.Energy[one.Name] = 3
	join(mutation)
	check(lab().Guide == EGuide.Owed, "shards and no potion yet: taught")
	listeners.Guide(player, false)
	check(held(one) == 3 + one.Cost, "the gift is added to what they had")
end

print(`{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
