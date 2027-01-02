-- Headless check of what raising a weapon or an ability a level takes: the real LoadoutService and ClassesService on a
-- stand-in profile, every weapon and class pressed from level 1 to the last. Checks that each press takes exactly its
-- Gems and its shards, that one Gem or one shard short takes nothing at all, that only the last two levels ask for
-- shards and a starter or the free class for none, that a weapon only a bundle gives asks for at least as many as its
-- tier's Mythic, and that what a screen lets through (ShardsCore.Covers) is what the server grants.
-- And the level a class just got starts at (AbilitiesCore.GiveClass), bought and given; and the tutorial's two gifts (LobbyTutorialCore): each free once, on its own step alone, to a player with no Gems.
-- Run from the repo root after changing a price, ShardsCore, either service's Upgrade, or LobbyTutorialCore:
--   lune run tools/lune/levels.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local GLOBAL = "ReplicatedStorage/GlobalShared/Core/"
local SERVICES = "ServerScriptService/GlobalServer/Services/"
local LOBBY = "ServerScriptService/Server/Services/"

local failures, checks = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failures += 1
	print("  WRONG ", what)
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepCopy(inner)
	end
	return copy
end

-- ============================== Stand-ins ==============================

local silent = setmetatable({}, {
	__index = function(self)
		return self
	end,
	__call = function() end,
})
-- What each event's handler is, by its name.
local handlers: { [string]: (...any) -> () } = {}
local function domain(name: string)
	return setmetatable({}, {
		__index = function(_, event)
			return {
				On = function(fn)
					handlers[`{name}.{event}`] = fn
				end,
			}
		end,
	})
end

local player = {
	Name = "Player",
	UserId = 1,
	Parent = true,
	GetJoinData = function()
		return {}
	end,
}
local profile: any = nil
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
H.Stub("ReplicatedStorage/Packages/Ignis", {
	Register = function(module)
		return module
	end,
})
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", {
	Client = { Loadout = domain("Loadout"), Classes = domain("Classes"), Lobby = domain("Lobby") },
	Server = silent,
})
for _, path in
	{
		SERVICES .. "AbilityService",
		SERVICES .. "AnalyticsEventsService",
		SERVICES .. "EquipmentService",
		SERVICES .. "ShopService",
		LOBBY .. "RangeService",
	}
do
	H.Stub(path, silent)
end
H.Stub(LOBBY .. "BackGunService", {
	ShownOf = function()
		return nil
	end,
})
H.Stub("ServerScriptService/GlobalServer/Utils/JoinData", silent)
H.Stub("ReplicatedStorage/Shared/Core/AfkCore", {
	IsAfkWorld = function()
		return false
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end, WaitFor = function() end })
H.Stub("ReplicatedStorage/GlobalShared/Utils/playerPresence", silent)
H.StubService("TeleportService", { TeleportInitFailed = { Connect = function() end } })
-- As the real one: the write is made on a copy, and kept unless it answers false.
H.Stub(SERVICES .. "DatabaseService", {
	OnProfileChanged = { Connect = function() end },
	Get = function()
		return profile
	end,
	Update = function(_, mutate)
		local copy = deepCopy(profile)
		if mutate(copy) == false then return false end
		profile = copy
		return true
	end,
})
for _, name in { "LoadoutService", "ClassesService", "LobbyTutorialService" } do
	H.Replace(`{LOBBY}{name}`, `{process.args[1]}/src/Lobby/Server/Services/{name}.luau`)
end

H.Replace(
	"ReplicatedStorage/Shared/Core/LobbyTutorialCore",
	`{process.args[1]}/src/Lobby/Shared/Core/LobbyTutorialCore.luau`
)

local DataCore = H.require(GLOBAL .. "DataCore")
local LoadoutCore = H.require(GLOBAL .. "LoadoutCore")
local AbilitiesCore = H.require(GLOBAL .. "AbilitiesCore")
local ShardsCore = H.require(GLOBAL .. "ShardsCore")
local LobbyTutorialCore = H.require("ReplicatedStorage/Shared/Core/LobbyTutorialCore")
H.require(LOBBY .. "LoadoutService")
H.require(LOBBY .. "ClassesService")
local LobbyTutorialService = H.require(LOBBY .. "LobbyTutorialService")

-- ============================== The checks ==============================

type TThing = {
	Name: string,
	Max: number,
	Gems: (level: number) -> number?,
	Shards: (level: number) -> { any }?,
	-- Puts it at `level` in a new profile, and reads it back.
	Own: (level: number) -> any,
	Level: () -> number,
	Press: () -> (),
}

-- `costs` as TMutation.Energy holds them, `extra` more of each.
local function energyFor(costs: { any }?, extra: number): { [string]: number }
	local energy = {}
	for _, cost in costs or {} do
		energy[cost.Shard.Name] = cost.Amount + extra
	end
	return energy
end

-- The same by shard type Id, as a screen holds them.
local function heldOf(costs: { any }?, energy: { [string]: number }): { [number]: number }
	local held = {}
	for _, cost in costs or {} do
		held[cost.Shard.Id] = energy[cost.Shard.Name]
	end
	return held
end

local function try(thing: TThing, level: number, gems: number, energy: { [string]: number }?): boolean
	profile = thing.Own(level)
	profile.Gems = gems
	profile.Mutation = if energy then { Energy = energy } else nil
	thing.Press()
	return thing.Level() == level + 1
end

local function checkThing(thing: TThing)
	for level = 1, thing.Max - 1 do
		local what = `{thing.Name} to level {level + 1}`
		local gems = thing.Gems(level) :: number
		local costs = thing.Shards(level)
		check(try(thing, level, gems + 7, energyFor(costs, 3)), `{what}: refused with enough`)
		check(profile.Gems == 7, `{what}: left {profile.Gems} Gems of 7`)
		for _, cost in costs or {} do
			local left = profile.Mutation.Energy[cost.Shard.Name]
			check(left == 3, `{what}: left {left} {cost.Shard.Name} shards of 3`)
		end

		check(try(thing, level, gems, energyFor(costs, 0)), `{what}: refused with exactly enough`)
		check(profile.Gems == 0 and next(profile.Mutation.Energy) == nil, `{what}: something left of exactly enough`)

		check(not try(thing, level, gems - 1, energyFor(costs, 0)), `{what}: granted a Gem short`)
		for _, cost in costs or {} do
			check(
				profile.Gems == gems - 1 and profile.Mutation.Energy[cost.Shard.Name] == cost.Amount,
				`{what}: a Gem short, and it took something`
			)
		end
		for _, cost in costs or {} do
			local energy = energyFor(costs, 0)
			energy[cost.Shard.Name] -= 1
			check(not ShardsCore.Covers(heldOf(costs, energy), costs), `{what}: a screen would let it through`)
			check(not try(thing, level, gems, energy), `{what}: granted a {cost.Shard.Name} shard short`)
			check(profile.Gems == gems, `{what}: a shard short, and it took Gems`)
			for _, other in costs do
				local wanted = other.Amount - (if other == cost then 1 else 0)
				local left = profile.Mutation.Energy[other.Shard.Name] or 0
				check(left == wanted, `{what}: a {cost.Shard.Name} shard short, and it took {other.Shard.Name}`)
			end
		end
		check(
			ShardsCore.Covers(heldOf(costs, energyFor(costs, 0)), costs),
			`{what}: a screen refuses what the server grants`
		)
		-- Twice as many held, one press still waiting: the second is still covered, a third is not.
		if costs then
			local twice = {}
			for _, cost in costs do
				twice[cost.Shard.Id] = cost.Amount * 2
			end
			local ask = { Shards = costs }
			check(ShardsCore.Covers(twice, costs, { ask }), `{what}: the second press of two is refused`)
			check(not ShardsCore.Covers(twice, costs, { ask, ask }), `{what}: the third press of two is let through`)
			check(not try(thing, level, gems, nil), `{what}: granted with no lab in the save`)
		end
	end

	profile = thing.Own(thing.Max)
	profile.Gems = 1e9
	thing.Press()
	check(thing.Level() == thing.Max, `{thing.Name}: raised past the top`)
end

-- How many shards every level asks for together. `types`: how many types each asks for, which its screen draws a cell for
-- (SHARD_TYPES, in WeaponsController/Info and LobbyController/Classes).
local function shardsAsked(thing: TThing, types: number): number
	local sum = 0
	for level = 1, thing.Max - 1 do
		local costs = thing.Shards(level)
		check(costs == nil or #costs == types, `{thing.Name}: its screen draws {types} types, not {costs and #costs}`)
		check(costs == nil or level >= thing.Max - 2, `{thing.Name}: level {level + 1} asks for shards`)
		for _, cost in costs or {} do
			check(cost.Shard.Name ~= "Boss", `{thing.Name}: asks for boss shards`)
			sum += cost.Amount
		end
	end
	return sum
end

local function weapon(gun): TThing
	return {
		Name = gun.Name,
		Max = LoadoutCore.MAX_LEVEL,
		Gems = function(level)
			return LoadoutCore.UpgradeCost(gun, level)
		end,
		Shards = function(level)
			return LoadoutCore.UpgradeShards(gun, level)
		end,
		Own = function(level)
			return { Gems = 0, Loadout = { Owned = { [gun.Name] = level }, Equipped = {} } }
		end,
		Level = function()
			return profile.Loadout.Owned[gun.Name]
		end,
		Press = function()
			handlers["Loadout.Upgrade"](player, gun.Id)
		end,
	}
end

for tier = 1, LoadoutCore.TIERS do
	local asked = {}
	local mythic = 0
	for _, gun in LoadoutCore.ByTier[tier] do
		local thing = weapon(gun)
		checkThing(thing)
		asked[gun] = shardsAsked(thing, 2)
		check((asked[gun] == 0) == (gun.Price == 0), `{gun.Name}: asks for {asked[gun]} shards in all`)
		if gun.IsBlackMarket and gun.Rarity == "Mythic" then mythic = math.max(mythic, asked[gun]) end
	end
	check(mythic > 0, `tier {tier} has no Mythic at the market`)
	for gun, count in asked do
		if not gun.Bundle then continue end
		check(count >= mythic, `{gun.Name} asks for {count} shards, its tier's Mythic for {mythic}`)
	end
end

for _, class in DataCore.Classes.All do
	for slot = 1, AbilitiesCore.UltimateSlot(class) do
		local ability = AbilitiesCore.AbilityAt(class, slot)
		local key = AbilitiesCore.LevelKey(class, ability)
		local thing: TThing = {
			Name = `{class.Name}'s {ability.Name}`,
			Max = AbilitiesCore.MAX_LEVEL,
			Gems = function(level)
				return AbilitiesCore.UpgradeCost(class, level)
			end,
			Shards = function(level)
				return AbilitiesCore.UpgradeShards(class, level)
			end,
			Own = function(level)
				return {
					Gems = 0,
					OwnedClasses = { class.Id },
					AbilityLevels = { [key] = level },
					Tutorial = { Step = LobbyTutorialCore.ALL_DONE },
				}
			end,
			Level = function()
				return profile.AbilityLevels[key]
			end,
			Press = function()
				handlers["Classes.Upgrade"](player, class.Id, slot)
			end,
		}
		checkThing(thing)
		check((shardsAsked(thing, 1) == 0) == (class.Price == nil), `{thing.Name}: shards and price disagree`)
	end
end

-- ============================== The tutorial's gifts ==============================

local ESteps = LobbyTutorialCore.ESteps
local giftGun, giftClass, giftSlot = LobbyTutorialCore.GUN, LobbyTutorialCore.CLASS, LobbyTutorialCore.SLOT
local giftKey = AbilitiesCore.LevelKey(giftClass, AbilitiesCore.AbilityAt(giftClass, giftSlot))

local function newPlayer(tutorialStep: number): any
	return {
		Gems = 0,
		Loadout = { Owned = {}, Equipped = {} },
		OwnedClasses = { giftClass.Id },
		Tutorial = { Step = tutorialStep },
	}
end
local function buy(gun)
	handlers["Loadout.Buy"](player, gun.Id)
end
local function raise(slot: number)
	handlers["Classes.Upgrade"](player, giftClass.Id, slot)
end
local function levels(): { [string]: number }
	return profile.AbilityLevels or {}
end

for _, tutorialStep in { 0, LobbyTutorialCore.ALL_DONE } do
	profile = newPlayer(tutorialStep)
	buy(giftGun)
	raise(giftSlot)
	check(next(profile.Loadout.Owned) == nil, `the gun was given on tutorial step {tutorialStep}`)
	check(next(levels()) == nil, `the level was given on tutorial step {tutorialStep}`)
end

profile = newPlayer(LobbyTutorialCore.RUN_DONE)
check(LobbyTutorialCore.StepOf(profile) == ESteps.Weapon, "the tutorial does not start on the gun")
raise(giftSlot)
check(next(levels()) == nil, "the level was given before the gun")
for _, gun in DataCore.Weapons.All do
	if gun ~= giftGun then buy(gun) end
end
check(next(profile.Loadout.Owned) == nil, "another gun was given")
buy(giftGun)
check(profile.Loadout.Owned[giftGun.Name] == 1 and profile.Gems == 0, "the gun was not given")
check(profile.Loadout.Equipped[tostring(giftGun.Tier)] == giftGun.Name, "the gun given is not in hand")
check(LobbyTutorialCore.StepOf(profile) == ESteps.Ability, "the gun given does not lead to the ability")
handlers["Loadout.Upgrade"](player, giftGun.Id)
check(profile.Loadout.Owned[giftGun.Name] == 1, "a level of the gun was given")
for slot = 1, AbilitiesCore.UltimateSlot(giftClass) do
	if slot ~= giftSlot then raise(slot) end
end
check(next(levels()) == nil, "another ability's level was given")
raise(giftSlot)
raise(giftSlot)
check(levels()[giftKey] == 2 and profile.Gems == 0, `the ability is on level {levels()[giftKey]}, not 2`)
check(LobbyTutorialCore.StepOf(profile) == ESteps.None, "the level given does not end the tutorial")

-- Gems of their own are left alone, and the gift is still taken once.
profile = newPlayer(LobbyTutorialCore.RUN_DONE)
profile.Gems = 5000
buy(giftGun)
raise(giftSlot)
check(profile.Gems == 5000, `the gifts took {5000 - profile.Gems} Gems`)
raise(giftSlot)
check(profile.Gems == 5000 - AbilitiesCore.UpgradeCost(giftClass, 2), "the level after the gift is not at its price")

-- A run played without the tutorial (a friend's match first): the gifts are owed on the way back, once; nobody else's step
-- moves.
local PLAYED = { Wave = 5 }
for _, case in
	{
		{ Step = 0, Last = nil, Wanted = 0, What = "a new player" },
		{ Step = 0, Last = PLAYED, Wanted = LobbyTutorialCore.RUN_DONE, What = "a run with no tutorial" },
		{ Step = LobbyTutorialCore.RUN_DONE, Last = PLAYED, Wanted = LobbyTutorialCore.RUN_DONE, What = "half way" },
		{ Step = LobbyTutorialCore.ALL_DONE, Last = PLAYED, Wanted = LobbyTutorialCore.ALL_DONE, What = "done" },
	}
do
	profile = newPlayer(case.Step)
	-- Been in it as often as anybody is sent: nobody is teleported here.
	profile.Tutorial.Arrivals = 3
	profile.Records = {}
	profile.LastMatch = case.Last
	LobbyTutorialService.OnDataLoaded(player)
	check(profile.Tutorial.Step == case.Wanted, `{case.What}: step {profile.Tutorial.Step}, not {case.Wanted}`)
	local isOwed = case.Wanted == LobbyTutorialCore.RUN_DONE
	check((LobbyTutorialCore.StepOf(profile) == ESteps.Weapon) == isOwed, `{case.What}: the gifts`)
end

-- ============================== A class's head start ==============================

local classByName = {}
for _, class in DataCore.Classes.All do
	classByName[class.Name] = class
end
local prizes = H.require("ServerScriptService/GlobalServer/Utils/prizes")

-- `owned`: class name -> its three abilities' levels.
local function owning(owned: { [string]: { number } }): any
	local made = newPlayer(LobbyTutorialCore.ALL_DONE)
	made.OwnedClasses, made.AbilityLevels, made.Gems = {}, {}, 100000
	for name, slotLevels in owned do
		local class = classByName[name]
		table.insert(made.OwnedClasses, class.Id)
		for slot, level in slotLevels do
			if level == 1 then continue end
			made.AbilityLevels[AbilitiesCore.LevelKey(class, AbilitiesCore.AbilityAt(class, slot))] = level
		end
	end
	return made
end
local function levelsOf(name: string): string
	return table.concat(AbilitiesCore.SlotLevels(profile.AbilityLevels, classByName[name]), " ")
end

for _, case in
	{
		{ Owned = { Human = { 1, 1, 1 } }, Wanted = "1 1 1", What = "nothing raised" },
		{ Owned = { Human = { 2, 1, 1 } }, Wanted = "1 1 1", What = "the tutorial's gift alone" },
		{ Owned = { Human = { 6, 1, 1 } }, Wanted = "2 2 2", What = "one ability raised to the top" },
		{ Owned = { Human = { 3, 3, 2 } }, Wanted = "2 2 2", What = "an average under 3" },
		{ Owned = { Human = { 4, 4, 4 } }, Wanted = "4 4 4", What = "all at 4" },
		{ Owned = { Human = { 6, 6, 6 } }, Wanted = "4 4 4", What = "a maxed class" },
		{ Owned = { Human = { 1, 1, 1 }, Witch = { 3, 3, 3 } }, Wanted = "3 3 3", What = "the best of two" },
	}
do
	for _, way in { "bought", "a prize" } do
		local lich = classByName.Lich
		profile = owning(case.Owned)
		local before = {}
		for name in case.Owned do
			before[name] = levelsOf(name)
		end
		if way == "bought" then
			handlers["Classes.Buy"](player, lich.Id)
			check(profile.Gems == 100000 - lich.Price, `{case.What}, {way}: {profile.Gems} Gems left`)
		else
			prizes.Grant(profile, { { Kind = "Class", ClassId = lich.Id } }, {})
			check(profile.Gems == 100000, `{case.What}, {way}: its Gems moved`)
		end
		check(table.find(profile.OwnedClasses, lich.Id) ~= nil, `{case.What}, {way}: not given`)
		check(levelsOf("Lich") == case.Wanted, `{case.What}, {way}: starts at {levelsOf("Lich")}, not {case.Wanted}`)
		for name, was in before do
			check(levelsOf(name) == was, `{case.What}, {way}: {name} moved from {was} to {levelsOf(name)}`)
		end
		for key, level in profile.AbilityLevels do
			check(level > 1, `{case.What}, {way}: {key} is saved at level 1`)
		end

		-- Got again: paid back by a prize, refused by the screen, its levels left as they are.
		local gems, had = profile.Gems, levelsOf("Lich")
		profile.AbilityLevels[AbilitiesCore.LevelKey(classByName.Human, classByName.Human.Ultimate)] = 6
		handlers["Classes.Buy"](player, lich.Id)
		check(profile.Gems == gems and levelsOf("Lich") == had, `{case.What}, {way}: bought twice`)
		prizes.Grant(profile, { { Kind = "Class", ClassId = lich.Id } }, {})
		check(profile.Gems == gems + lich.Price, `{case.What}, {way}: held already, {profile.Gems - gems} Gems back`)
		check(levelsOf("Lich") == had, `{case.What}, {way}: held already, its levels moved`)
	end
end

-- Several at once start together, and a level saved higher than the start stays.
profile = owning({ Human = { 3, 3, 3 } })
profile.AbilityLevels[AbilitiesCore.LevelKey(classByName.Lich, classByName.Lich.Ultimate)] = 5
prizes.Grant(profile, {
	{ Kind = "Class", ClassId = classByName.Lich.Id },
	{ Kind = "Class", ClassId = classByName.Witch.Id },
}, {})
check(levelsOf("Lich") == "3 3 5", `a level saved higher: {levelsOf("Lich")}`)
check(levelsOf("Witch") == "3 3 3", `the second of two: {levelsOf("Witch")}`)
-- Too few Gems: nothing moves.
profile = owning({ Human = { 6, 6, 6 } })
profile.Gems = classByName.Witch.Price - 1
handlers["Classes.Buy"](player, classByName.Witch.Id)
check(#profile.OwnedClasses == 1 and levelsOf("Witch") == "1 1 1", "a class a Gem short was given")

-- A level's prize is nobody's to buy, whatever they hold (tools/lune/levelprize.luau is how it is got).
for level, class in AbilitiesCore.PrizeAtLevel do
	profile = owning({ Human = { 6, 6, 6 } })
	profile.Gems = 10 * class.Price
	handlers["Classes.Buy"](player, class.Id)
	check(#profile.OwnedClasses == 1 and profile.Gems == 10 * class.Price, `the {class.Name} (level {level}) was sold`)
end

print(`{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
