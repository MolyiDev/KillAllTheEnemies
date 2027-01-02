-- Headless check of the class a level's reward gives (TClass.LevelPrize: the Dragon at 250): the real LevelRewardsService,
-- ClassesService and Utils/prizes on a stub profile. Claimed at its level it is theirs once, at the abilities' head start
-- and for no Gems; never before its level; its worth in Gems for whoever owns it; never sold; and LevelRewardsCore pays
-- nothing else on that level's free row. Run after changing LevelRewardsCore, LevelRewardsService or a class's LevelPrize:
--   lune run tools/lune/levelprize.luau "$PWD"
local process = require("@lune/process")
local ROOT = process.args[1]
local H = require("./harness")(ROOT)

local SERVICES = "ServerScriptService/GlobalServer/Services/"
local LOBBY = "ServerScriptService/Server/Services/"
local GLOBAL = "ReplicatedStorage/GlobalShared/Core/"

local failures, checks = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failures += 1
	if failures <= 20 then print("  WRONG ", what) end
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepCopy(inner)
	end
	return copy
end

local silent = setmetatable({}, {
	__index = function(self, key)
		local made = setmetatable({}, {
			__index = getmetatable(self).__index,
			__call = function() end,
		})
		rawset(self, key, made)
		return made
	end,
})
local handlers: { [string]: (...any) -> () } = {}
local function domain(name: string): any
	return setmetatable({}, {
		__index = function(_, event)
			return {
				On = function(handler)
					handlers[`{name}.{event}`] = handler
				end,
			}
		end,
	})
end

local profile: any = nil
local claimed: any = nil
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
	Client = { LevelRewards = domain("LevelRewards"), Classes = domain("Classes") },
	Server = {
		Classes = silent,
		LevelRewards = {
			State = { Fire = function() end },
			Claimed = {
				Fire = function(_, freeFrom, freeTo, premiumFrom, premiumTo, gems)
					claimed =
						{ From = freeFrom, To = freeTo, PremiumFrom = premiumFrom, PremiumTo = premiumTo, Gems = gems }
				end,
			},
		},
	},
})
for _, name in { "AbilityService", "AnalyticsEventsService", "EquipmentService" } do
	H.Stub(SERVICES .. name, silent)
end
H.Stub(SERVICES .. "ShopService", {
	AwaitPolicy = function() end,
	IsRandomRestricted = function()
		return false
	end,
})
H.Stub(GLOBAL .. "ConfigsCore", { Observe = function() end, WaitFor = function() end })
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
for _, name in { "LevelRewardsCore", "LobbyTutorialCore" } do
	H.Replace(`ReplicatedStorage/Shared/Core/{name}`, `{ROOT}/src/Lobby/Shared/Core/{name}.luau`)
end
for _, name in { "LevelRewardsService", "ClassesService" } do
	H.Replace(`{LOBBY}{name}`, `{ROOT}/src/Lobby/Server/Services/{name}.luau`)
end

local AbilitiesCore = H.require(GLOBAL .. "AbilitiesCore")
local PrizesCore = H.require(GLOBAL .. "PrizesCore")
local LevelRewardsCore = H.require("ReplicatedStorage/Shared/Core/LevelRewardsCore")
H.require(LOBBY .. "LevelRewardsService")
H.require(LOBBY .. "ClassesService")

local player = { Name = "Tester", UserId = 1 }
local ROW_BOTH, ROW_FREE, ROW_PREMIUM = 0, 1, 2
local function save(level: number, free: number, more: any?): any
	local made = {
		Level = level,
		Xp = 0,
		Gems = 0,
		OwnedClasses = { AbilitiesCore.DEFAULT_CLASS },
		Entitlements = {},
		LevelRewards = { Free = free, Premium = 1 },
		Loadout = { Owned = {}, Equipped = {} },
	}
	for key, value in more or {} do
		made[key] = value
	end
	return made
end

local count = 0
for level, class in AbilitiesCore.PrizeAtLevel do
	count += 1
	local function owns(): number
		local times = 0
		for _, classId in profile.OwnedClasses do
			if classId == class.Id then
				times += 1
			end
		end
		return times
	end

	local free = LevelRewardsCore.RewardAt(level, "Free", false)
	check(
		#free == 1 and free[1].Kind == "Class" and free[1].ClassId == class.Id,
		`level {level} does not pay the {class.Name}`
	)
	local premium = LevelRewardsCore.RewardAt(level, "Premium", false)
	check(premium[1].Kind == "Gems", `level {level}'s premium row pays {premium[1].Kind}`)

	-- A level short.
	profile = save(level - 1, level - 2)
	handlers["LevelRewards.Claim"](player, ROW_FREE, level)
	check(owns() == 0, `the {class.Name} was given at level {level - 1}`)

	-- At its level, by its own CLAIM, and once.
	profile = save(level, level - 1)
	handlers["LevelRewards.Claim"](player, ROW_FREE, level)
	check(owns() == 1 and profile.Gems == 0, `claimed: owned {owns()} times, {profile.Gems} Gems`)
	check(claimed.From == level and claimed.To == level and claimed.Gems == 0, "its answer")
	handlers["LevelRewards.Claim"](player, ROW_FREE, level)
	check(owns() == 1 and claimed.From == 0, "claimed twice")

	-- With the levels round it, by CLAIM ALL: the others' Gems and no more.
	profile = save(level + 2, level - 3)
	local gems = 0
	for at = level - 2, level + 2 do
		gems += PrizesCore.AmountOf(LevelRewardsCore.RewardAt(at, "Free", false), "Gems")
	end
	handlers["LevelRewards.Claim"](player, ROW_BOTH, 0)
	check(owns() == 1 and profile.Gems == gems and claimed.Gems == gems, `CLAIM ALL: {profile.Gems} Gems, not {gems}`)

	-- Theirs already: its worth, once.
	profile = save(level, level - 1, { OwnedClasses = { AbilitiesCore.DEFAULT_CLASS, class.Id } })
	handlers["LevelRewards.Claim"](player, ROW_FREE, level)
	check(
		owns() == 1 and profile.Gems == class.Price and claimed.Gems == class.Price,
		`held already: {profile.Gems} Gems`
	)

	-- Its abilities start where a class bought would (AbilitiesCore.StartLevel).
	local human = AbilitiesCore.ClassOf(AbilitiesCore.DEFAULT_CLASS)
	local levels = {}
	for slot = 1, AbilitiesCore.UltimateSlot(human) do
		levels[AbilitiesCore.LevelKey(human, AbilitiesCore.AbilityAt(human, slot))] = AbilitiesCore.MAX_LEVEL
	end
	profile = save(level, level - 1, { AbilityLevels = levels })
	handlers["LevelRewards.Claim"](player, ROW_FREE, level)
	for _, at in AbilitiesCore.SlotLevels(profile.AbilityLevels, class) do
		check(at == AbilitiesCore.HEAD_START, `starts at level {at}`)
	end

	-- The premium row's claim leaves it waiting.
	profile = save(level, level - 1, { Entitlements = { [LevelRewardsCore.PASS] = true } })
	handlers["LevelRewards.Claim"](player, ROW_PREMIUM, level)
	check(owns() == 0 and profile.LevelRewards.Free == level - 1, "the premium row gave it")

	-- Never sold.
	profile = save(level, level, { Gems = 10 * class.Price })
	handlers["Classes.Buy"](player, class.Id)
	check(owns() == 0 and profile.Gems == 10 * class.Price, "it was sold for Gems")
end
check(count > 0, "no class is a level's prize")

print(`{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
