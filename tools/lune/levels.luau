-- Headless check of what raising a weapon or an ability a level takes: the real LoadoutService and ClassesService on a
-- stand-in profile, every weapon and class pressed from level 1 to the last. Checks that each press takes exactly its
-- Gems and its shards, that one Gem or one shard short takes nothing at all, that only the last two levels ask for
-- shards and a starter or the free class for none, that a weapon only a bundle gives asks for at least as many as its
-- tier's Mythic, and that what a screen lets through (ShardsCore.Covers) is what the server grants.
-- Run from the repo root after changing a price, ShardsCore, or either service's Upgrade:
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

local player = { Name = "Player", UserId = 1 }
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
	Client = { Loadout = domain("Loadout"), Classes = domain("Classes") },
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
-- As the real one: the write is made on a copy, and kept unless it answers false.
H.Stub(SERVICES .. "DatabaseService", {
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
for _, name in { "LoadoutService", "ClassesService" } do
	H.Replace(`{LOBBY}{name}`, `{process.args[1]}/src/Lobby/Server/Services/{name}.luau`)
end

local DataCore = H.require(GLOBAL .. "DataCore")
local LoadoutCore = H.require(GLOBAL .. "LoadoutCore")
local AbilitiesCore = H.require(GLOBAL .. "AbilitiesCore")
local ShardsCore = H.require(GLOBAL .. "ShardsCore")
H.require(LOBBY .. "LoadoutService")
H.require(LOBBY .. "ClassesService")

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
				return { Gems = 0, OwnedClasses = { class.Id }, AbilityLevels = { [key] = level } }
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

print(`{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
