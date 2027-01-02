-- The gift for coming back and the streak that slips a week, through the real modules (ComebackCore, DailyRewardsCore,
-- the lobby's ComebackService and DailyRewardsService, prizes, and ComebackController's own steps), with the profile
-- store, the network, the clock and the drawing faked.
-- Run from the repo root, after changing any of them:
--   lune run tools/lune/comeback.luau "$PWD"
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

local DAY = 86400
local profiles = {}
local changed = {}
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

local listeners, told = {}, {}
local function network(domain: string)
	return setmetatable({}, {
		__index = function(_, name: string)
			local key = `{domain}.{name}`
			return {
				On = function(fn)
					listeners[key] = fn
				end,
				Fire = function(_, ...)
					told[key] = { ... }
				end,
			}
		end,
	})
end
local net = { Comeback = network("Comeback"), DailyRewards = network("DailyRewards") }
local sources, logged = {}, {}
local isRestricted = false
local player = { Parent = true }
H.StubService("Players", {
	GetPlayers = function()
		return if profiles[player] then { player } else {}
	end,
})
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", { Server = net, Client = net })
H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", DatabaseService)
H.Stub("ServerScriptService/GlobalServer/Services/EquipmentService", {
	OpenOutfitSlot = function()
		return true
	end,
})
H.Stub("ServerScriptService/GlobalServer/Services/ShopService", {
	IsRandomRestricted = function()
		return isRestricted
	end,
	AwaitPolicy = function() end,
})
H.Stub("ServerScriptService/GlobalServer/Services/AnalyticsEventsService", {
	SetSource = function(_, source)
		table.insert(sources, source)
	end,
	LogComeback = function(_, ...)
		table.insert(logged, { ... })
	end,
})
H.Stub("ServerScriptService/Server/Services/LoadoutService", { Sync = function() end })
for _, name in { "ComebackService", "DailyRewardsService" } do
	H.Replace(`ServerScriptService/Server/Services/{name}`, `{ROOT}/src/Lobby/Server/Services/{name}.luau`)
end
for _, name in { "ComebackCore", "DailyRewardsCore", "LevelRewardsCore", "AfkCore" } do
	H.Replace(`ReplicatedStorage/Shared/Core/{name}`, `{ROOT}/src/Lobby/Shared/Core/{name}.luau`)
end

local DailyRewardsCore = H.require("ReplicatedStorage/Shared/Core/DailyRewardsCore")
local PrizesCore = H.require("ReplicatedStorage/GlobalShared/Core/PrizesCore")
local ComebackCore = H.require("ReplicatedStorage/Shared/Core/ComebackCore")
local SwitchesCore = H.require("ReplicatedStorage/GlobalShared/Core/SwitchesCore")
local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")
local BoxesCore = H.require("ReplicatedStorage/GlobalShared/Core/BoxesCore")
local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
local Comeback = H.require("ServerScriptService/Server/Services/ComebackService")
H.require("ServerScriptService/Server/Services/DailyRewardsService")

-- The services read os.time: `today` is moved by hand.
local BASE = 20000
local today = DailyRewardsCore.Today(os.time())

local function newProfile(): any
	return {
		Gems = 0,
		Xp = 0,
		Level = 1,
		OwnedClasses = {},
		Loadout = { Owned = {}, Equipped = {} },
		Entitlements = {},
	}
end

-- ============================== The streak: gaps of 0 to 40 days from every day

for day = 1, DailyRewardsCore.DAYS do
	for gap = 0, 40 do
		local daily = { Day = day, LastDay = BASE }
		local at, isClaimable = DailyRewardsCore.Current(daily, BASE + gap)
		local nextDay = day % DailyRewardsCore.DAYS + 1
		local from = DailyRewardsCore.SlippedFrom(daily, BASE + gap)
		if gap == 0 then
			check(at == day and not isClaimable and from == nil, `day {day} claimed today`)
		elseif gap <= 2 then
			check(at == nextDay and isClaimable and from == nil, `day {day}, gap {gap}: kept`)
		else
			check(at == math.max(nextDay - 7, 1) and isClaimable, `day {day}, gap {gap}: {at}`)
			check(from == (if nextDay > 8 then nextDay else nil), `day {day}, gap {gap}: slipped from {from}`)
		end
	end
end
check(DailyRewardsCore.Current(nil, BASE) == 1, "no claim yet is day 1")

-- Seen and not claimed, it does not slip again: a week a slip, whatever the visits between.
do
	local daily = { Day = 20, LastDay = BASE }
	check(DailyRewardsCore.Current(daily, BASE + 5) == DailyRewardsCore.Current(daily, BASE + 30), "one slip a gap")
end

-- ============================== The gift

for gap = 0, 40 do
	local profile = newProfile()
	profile.Comeback = { LastSeen = BASE }
	ComebackCore.See(profile, BASE + gap)
	check(ComebackCore.IsOwed(profile) == (gap >= 3), `away {gap}: owed`)
	check(profile.Comeback.LastSeen == BASE + gap, `away {gap}: seen`)
end

-- A new player is owed nothing, nor is one who plays every day and never claims.
do
	local profile = newProfile()
	check(ComebackCore.See(profile, BASE) and not ComebackCore.IsOwed(profile), "a new player is owed nothing")
	-- Here every day, never claiming: not away.
	profile.Daily = { Day = 4, LastDay = BASE - 30 }
	for day = 1, 10 do
		ComebackCore.See(profile, BASE + day)
	end
	check(not ComebackCore.IsOwed(profile), "playing without claiming is not being away")
	check(not ComebackCore.See(profile, BASE + 10), "seen twice in a day writes once")
	check(not ComebackCore.See(profile, BASE + 9), "a clock behind moves nothing back")
	check(profile.Comeback.LastSeen == BASE + 10, "a clock behind moves nothing back")
end

-- Owed until taken, once in 14 days from the taking.
do
	local profile = newProfile()
	profile.Comeback = { LastSeen = BASE }
	ComebackCore.See(profile, BASE + 5)
	ComebackCore.See(profile, BASE + 6)
	ComebackCore.See(profile, BASE + 60)
	check(ComebackCore.IsOwed(profile), "left untaken it stays owed")
	check(ComebackCore.Take(profile, BASE + 60), "taken")
	check(not ComebackCore.Take(profile, BASE + 60), "not twice")
	for gap = 3, 40 do
		local copy = deepClone(profile)
		ComebackCore.See(copy, BASE + 60 + gap)
		check(ComebackCore.IsOwed(copy) == (gap >= 14), `{gap} days after the last gift`)
	end
	-- Away short of the 14 days, then again: the second absence counts from the day seen, not from the gift.
	ComebackCore.See(profile, BASE + 70)
	ComebackCore.See(profile, BASE + 72)
	check(not ComebackCore.IsOwed(profile), "10 days after")
	ComebackCore.See(profile, BASE + 75)
	check(ComebackCore.IsOwed(profile), "15 days after, away 3")
end

-- Midnight: one second before and one after are two days.
check(DailyRewardsCore.Today(BASE * DAY - 1) == BASE - 1 and DailyRewardsCore.Today(BASE * DAY) == BASE, "midnight")
check(DailyRewardsCore.SecondsLeft(BASE * DAY - 1) == 1, "a second to midnight")

-- ============================== The weapon shown

do
	local profile = newProfile()
	local owned = 0
	-- From nothing to more than any price, buying each it names: always one that can be bought, nearly paid for.
	for gems = 0, 40000, 50 do
		profile.Gems = gems
		local gun = ComebackCore.NextGun(profile, 500)
		if not gun then continue end
		owned += 1
		check(gun.Price > gems and (gems + 500) / gun.Price >= 0.5, `{gun.Name} at {gems}`)
		check(
			not (gun.IsBlackMarket or gun.Bundle or gun.IsDailyPrize or gun.IsFreeReward or gun.Achievement),
			`{gun.Name} is sold`
		)
	end
	check(owned > 0, "some weapon is close")
	profile.Gems = 310
	check(ComebackCore.NextGun(profile, 500) ~= nil, "a newcomer has one")
	for name in LoadoutCore.ByName do
		profile.Loadout.Owned[name] = 1
	end
	check(ComebackCore.NextGun(profile, 500) == nil, "owning all of them there is none")
end

-- ============================== Through the services

local function join(profile: any)
	table.clear(told)
	profiles[player] = profile
	Comeback.OnDataLoaded(player)
end
local function away(days: number, daily: any?): any
	local profile = newProfile()
	profile.Comeback = { LastSeen = today - days }
	profile.Daily = daily
	return profile
end
local function take(): any
	told["Comeback.Taken"] = nil
	listeners["Comeback.Take"](player)
	return told["Comeback.Taken"]
end

join(away(2))
check(told["Comeback.State"] == nil, "2 days away hears nothing")
check(take()[1] == 0 and profiles[player].Gems == 0, "a gift not owed is refused, and answered")

join(away(3, { Day = 15, LastDay = today - 3 }))
local state = told["Comeback.State"]
check(state[1] == 500 and state[2] == 2 and state[3] == 1, "what it pays")
check(state[4] == 16 and state[5] == 9, "from day 16 to day 9")
local paid = take()
check(paid[1] == 500 and paid[2] == 2 and paid[3] == 1, "what it paid")
check(profiles[player].Gems == 500 and profiles[player].Spins.Bought == 2, "Gems and spins are in")
check(profiles[player].Mutation.BrewsBought == 1, "the brew is in")
check(sources[#sources] == "Comeback", "its Gems have a source")
check(told["Comeback.State"][1] == 0, "the screen is told it is gone")
check(take()[1] == 0 and profiles[player].Gems == 500, "taken twice pays once")

-- The streak claimed after it, on the day it slipped to; State says no more of slipping.
listeners["DailyRewards.Claim"](player)
check(profiles[player].Daily.Day == 9, "day 9 claimed")
check(told["DailyRewards.State"][5] == 0, "claimed, it slipped no more")

-- Day 5 of a week pays its Gems and a BOX SNACK on top; with the most snacks held, the snack's Gems too.
join(away(1, { Day = 4, LastDay = today - 1 }))
listeners["DailyRewards.Claim"](player)
check(profiles[player].Gems == 1000 and BoxesCore.SnacksOf(profiles[player].Snacks, false) == 1, "day 5 pays both")
check(told["DailyRewards.Claimed"][1] == 5 and told["DailyRewards.Claimed"][2] == 1000, "and its Gems are told")
join(away(1, { Day = 4, LastDay = today - 1 }))
profiles[player].Snacks = BoxesCore.NoSnacks()
BoxesCore.AddSnacks(profiles[player].Snacks, BoxesCore.MAX_SNACKS, false)
listeners["DailyRewards.Claim"](player)
check(profiles[player].Gems == 1000 + BoxesCore.SNACK_GEMS, "a snack too many is its Gems")
for day = 1, DailyRewardsCore.DAYS do
	check(DailyRewardsCore.GemsOf(day, true) > 0, `day {day} pays Gems, or a gun that pays them once owned`)
	check(
		PrizesCore.AmountOf(DailyRewardsCore.REWARDS[day], "Spins") == (if day % 7 == 2 then 1 else 0),
		`day {day}'s spins`
	)
end
-- Day 4: its Gems, a brew and 3 shards, another type each week, never the bosses'; those only on days 21 and 28.
for week, name in { "Basic", "Fast", "Heavy", "Magic" } do
	local day = (week - 1) * 7 + 4
	join(away(1, { Day = day - 1, LastDay = today - 1 }))
	listeners["DailyRewards.Claim"](player)
	local mutation = profiles[player].Mutation
	check(profiles[player].Gems == 500 and mutation.BrewsBought == 1, `day {day} pays Gems and a brew`)
	check(mutation.Energy[name] == 3 and mutation.Energy.Boss == nil, `and 3 {name} shards`)
end
for day = 1, DailyRewardsCore.DAYS do
	local bosses = 0
	for _, prize in DailyRewardsCore.ExtrasOf(day) do
		if prize.Kind ~= "Shards" then continue end
		check(prize.Amount >= 1 and prize.Amount <= 3, `day {day} gives 1 to 3 shards`)
		if prize.Name == "Boss" then
			bosses += prize.Amount
		end
	end
	check(bosses == (if day == 21 then 1 elseif day == 28 then 2 else 0), `day {day}'s boss shards`)
end
join(away(1, { Day = 27, LastDay = today - 1 }))
listeners["DailyRewards.Claim"](player)
check(profiles[player].Gems == 10000 and profiles[player].Mutation.Energy.Boss == 2, "day 28 pays 2 boss shards")

-- The level rewards: every level on both rows, restricted or not, and each paid through the real prizes.
local LevelRewardsCore = H.require("ReplicatedStorage/Shared/Core/LevelRewardsCore")
local grant = H.require("ServerScriptService/GlobalServer/Utils/prizes").Grant
local PotionsCore = H.require("ReplicatedStorage/GlobalShared/Core/PotionsCore")
local EmotesCore = H.require("ReplicatedStorage/GlobalShared/Core/EmotesCore")
local seenShards = { Free = {}, Premium = {} }
for level = LevelRewardsCore.FIRST_LEVEL, 600 do
	for _, row in LevelRewardsCore.ROWS do
		for _, isHeldBack in { false, true } do
			local reward = LevelRewardsCore.RewardAt(level, row, isHeldBack)
			local where = `level {level} {row}{if isHeldBack then " restricted" else ""}`
			check(#reward >= 1 and #reward <= 2, `{where}: one prize, and at most one on top`)
			local held = {}
			for _, prize in reward do
				held[prize.Kind] = prize
			end
			if held.Shards then
				check(held.Shards.Name ~= "Boss" and held.Shards.Amount <= 3, `{where}: few shards, no boss's`)
				if level <= 200 then seenShards[row][held.Shards.Name] = true end
			end
			if held.Brews then check(held.Shards ~= nil, `{where}: a brew comes with shards`) end
			if held.Spins then
				check(held.Gems ~= nil, `{where}: a spin comes with Gems`)
				check(held.Spins.Amount == (if row == "Premium" then 2 else 1), `{where}: one spin, two on premium`)
			end
			if row == "Premium" then
				check(not (held.EmoteSlots or held.PotionSlot), `{where}: slots are the free row's`)
				if isHeldBack then check(not (held.Spins or held.Brews or held.Snacks), `{where}: nothing random`) end
			end
			local profile = away(0)
			profile.Gems = 0
			local paid = grant(profile, reward)
			check(paid.Gems == (if held.Gems then held.Gems.Amount else 0), `{where}: its Gems and no more`)
			check(#paid.Prizes == #reward, `{where}: all of it is paid`)
		end
	end
end
for row, names in seenShards do
	local count = 0
	for _ in names do
		count += 1
	end
	check(count == 6, `the {row} row's brews give every horde type in time ({count})`)
end
-- The slots: opened; the potion slot held already, its Gems; shards never past the most held.
local slotted = away(0)
slotted.Gems = 0
-- Both sold ones held, and still the levels' open.
slotted.Emotes = {}
check(EmotesCore.Open(slotted.Emotes) and EmotesCore.Open(slotted.Emotes), "two are sold")
grant(slotted, LevelRewardsCore.PrizesOf("Free", 25, 25, false))
check(EmotesCore.IsOpen(slotted.Emotes, 6) and not EmotesCore.IsOpen(slotted.Emotes, 8), "level 25 opens its own")
grant(slotted, LevelRewardsCore.PrizesOf("Free", 75, 75, false))
check(EmotesCore.IsOpen(slotted.Emotes, 8), "level 75 opens its own")
for _, reward in EmotesCore.REWARD_SLOTS do
	local prize = LevelRewardsCore.RewardAt(reward.Level, "Free", false)[2]
	check(prize.Kind == "EmoteSlots" and prize.IsReward, `level {reward.Level} gives the slot that says so`)
end
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
for _, reward in EquipmentCore.REWARD_OUTFITS do
	local prize = LevelRewardsCore.RewardAt(reward.Level, "Free", false)[1]
	check(prize.Kind == "OutfitSlots" and prize.IsReward, `level {reward.Level} gives the outfit slot that says so`)
end
for sold = 0, 8 do
	for levels = 0, 3 do
		local gear = { OutfitSlots = sold, OutfitRewards = levels }
		local open = 0
		for index = 0, EquipmentCore.OUTFITS + 1 do
			if EquipmentCore.IsOutfitOpen(gear, index) then
				open += 1
			end
		end
		check(open == EquipmentCore.OutfitSlotsOf(gear), `{sold} bought and {levels} levels: {open} open`)
		check(EquipmentCore.IsOutfitOpen(gear, 2) == (levels >= 1), "slot 2 is level 10's alone")
		check(EquipmentCore.IsOutfitOpen(gear, 3) == (levels >= 2), "slot 3 is level 50's alone")
	end
end
slotted.Gems = 0
local before = PotionsCore.SlotCount(slotted)
grant(slotted, LevelRewardsCore.PrizesOf("Free", 150, 150, false))
check(PotionsCore.SlotCount(slotted) == before + 1, "level 150 opens the potion slot")
slotted.Gems = 0
grant(slotted, LevelRewardsCore.PrizesOf("Free", 150, 150, false))
check(slotted.Gems == 3000 + 25000 and PotionsCore.SlotCount(slotted) == before + 1, "held already, it is Gems")
slotted.Mutation.Energy.Basic = 1999
check(grant(slotted, { { Kind = "Shards", Name = "Basic", Amount = 3 } }).Prizes[1].Amount == 1, "one shard still fits")
check(#grant(slotted, { { Kind = "Shards", Name = "Basic", Amount = 3 } }).Prizes == 0, "and then none")
-- A claim of many levels adds each type up apart.
local kinds = {}
for _, prize in LevelRewardsCore.PrizesOf("Free", 2, 45, false) do
	local key = prize.Kind .. (prize.Name or "")
	check(not kinds[key], `{key} once in a claim of many`)
	kinds[key] = prize
end

-- Day 2 of the first week: its gun, Gems and a spin; the gun bought already, Gems in its place; the other weeks', Gems
-- and a spin.
join(away(1, { Day = 1, LastDay = today - 1 }))
listeners["DailyRewards.Claim"](player)
check(
	profiles[player].Loadout.Owned["Pump Shotgun"] == 1 and profiles[player].Gems == 250,
	"day 2 gives its gun and Gems"
)
check(profiles[player].Spins.Bought == 1 and told["DailyRewards.Claimed"][3] > 0, "and a spin, the gun told")
check(told["DailyRewards.Claimed"][2] == 250, "and its Gems")
check(next(profiles[player].Loadout.Equipped) == nil, "not put on by itself")
local bought = away(1, { Day = 1, LastDay = today - 1 })
bought.Loadout.Owned["Pump Shotgun"] = 2
join(bought)
listeners["DailyRewards.Claim"](player)
check(profiles[player].Gems == 1000 and profiles[player].Loadout.Owned["Pump Shotgun"] == 2, "bought, it is Gems")
check(profiles[player].Spins.Bought == 1 and told["DailyRewards.Claimed"][3] == 0, "and the spin")
check(told["DailyRewards.Claimed"][2] == DailyRewardsCore.GemsOf(2, true), "as many as day 2's card says")
join(away(1, { Day = 8, LastDay = today - 1 }))
listeners["DailyRewards.Claim"](player)
check(profiles[player].Gems == 100 and profiles[player].Spins.Bought == 1, "day 9 pays Gems and a spin")
-- Day 7: the gun, Gems and a snack; the gun owned, more Gems in its place, still under week 2's end.
join(away(1, { Day = 6, LastDay = today - 1 }))
listeners["DailyRewards.Claim"](player)
check(profiles[player].Loadout.Owned["Rocket Launcher"] == 1, "day 7 gives its gun")
check(
	profiles[player].Gems == 2500 and BoxesCore.SnacksOf(profiles[player].Snacks, false) == 1,
	"with Gems and a snack"
)
check(told["DailyRewards.Claimed"][2] == 2500 and told["DailyRewards.Claimed"][3] > 0, "and all of it is told")
local again = away(1, { Day = 6, LastDay = today - 1 })
again.Loadout.Owned["Rocket Launcher"] = 3
join(again)
listeners["DailyRewards.Claim"](player)
check(profiles[player].Gems == 5000 and profiles[player].Loadout.Owned["Rocket Launcher"] == 3, "owned, it is Gems")
check(told["DailyRewards.Claimed"][2] == DailyRewardsCore.GemsOf(7, true), "as many as its card says")
check(told["DailyRewards.Claimed"][3] == 0, "and no gun is shown")
for week = 2, DailyRewardsCore.WEEKS do
	local last = DailyRewardsCore.GemsOf(week * DailyRewardsCore.WEEK, true)
	check(last >= DailyRewardsCore.GemsOf((week - 1) * DailyRewardsCore.WEEK, true), `week {week}'s end pays no less`)
end

join(away(4, { Day = 5, LastDay = today - 4 }))
check(told["Comeback.State"][4] == 0, "a first week has no streak to show")

isRestricted = true
join(away(9))
state = told["Comeback.State"]
check(state[1] == 500 + 3 * ShopCore.RANDOM_ITEM_GEMS and state[2] == 0 and state[3] == 0, "restricted is told as Gems")
check(take()[1] == state[1], "and paid as it was told")
check(profiles[player].Gems == state[1] and profiles[player].Spins == nil, "restricted gets no spin")
isRestricted = false

-- Off: nothing shown or paid, and it is still owed once it is back on.
SwitchesCore.Set({ Systems = { Comeback = true } })
join(away(9))
check(told["Comeback.State"] == nil and take()[1] == 0, "switched off")
SwitchesCore.Set({})
check(told["Comeback.State"] ~= nil and told["Comeback.State"][1] == 500, "back on, it is told")
SwitchesCore.Set({ Systems = { Comeback = true } })
check(told["Comeback.State"][1] == 0, "off under the screen, it is taken back")
SwitchesCore.Set({})
check(take()[1] == 500, "and paid")

local back = 0
for _, event in logged do
	if event[1] == "Back" then
		back += 1
	end
end
check(back >= 4, "coming back is logged")

-- ============================== The screen's controller

do
	local function source(value: any)
		return function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
	end
	local C = "StarterPlayer/StarterPlayerScripts/"
	local now, isLifted, isCovered, hasReceipt = 100, true, false, false
	local taps, heldTo, swaps = 0, -math.huge, 0
	local steps = {}
	local client = {}
	local clientNet = {
		Server = {
			Comeback = setmetatable({}, {
				__index = function(_, name)
					return {
						On = function(fn)
							client[name] = fn
						end,
					}
				end,
			}),
		},
		Client = { Comeback = { Take = {
			Fire = function()
				taps += 1
			end,
		} } },
	}
	local quiet = setmetatable({}, {
		__index = function()
			return function() end
		end,
	})
	local function node(name: string, value: any)
		H.Stub(name, value)
		return { __path = name }
	end
	local pad: any
	H.StubService("Players", {
		LocalPlayer = {
			WaitForChild = function() end,
			PlayerGui = { FindFirstChild = function() end },
			PlayerScripts = {
				GlobalClient = {
					Controllers = {
						BlurController = node("blur", quiet),
						GamepadController = node("pad", {
							Screen = function(spec)
								pad = spec
							end,
							FirstIn = function() end,
							RootOf = function() end,
						}),
						ProfileController = node("profile", { Gems = 5240, Level = 14, Xp = 62 }),
					},
					Utils = { warmAssets = node("warmAssets", quiet) },
				},
			},
		},
	})
	H.StubService("RunService", { PreRender = {
		Connect = function(_, fn)
			table.insert(steps, fn)
		end,
	} })
	H.StubService("UserInputService", { InputBegan = { Connect = function() end } })
	H.StubService("Workspace", {
		CurrentCamera = {
			ViewportSize = require("@lune/roblox").Vector2.new(1920, 1080),
			GetPropertyChangedSignal = function()
				return { Connect = function() end }
			end,
		},
	})
	H.Stub("ReplicatedStorage/Packages/vide", {
		source = source,
		batch = function(fn)
			fn()
		end,
		create = function()
			return function()
				return {}
			end
		end,
		-- Drawn on nothing.
		show = function() end,
	})
	H.Stub("ReplicatedStorage/GlobalShared/Core/SoundsCore", quiet)
	H.Stub(`{C}GlobalClient/NetworkMeta`, clientNet)
	H.Stub(`{C}GlobalClient/UI/GemPayout`, {
		Build = function()
			return {
				Burst = function(_, _, _, land)
					land(0)
				end,
				Step = function() end,
			}
		end,
	})
	-- Drawn on nothing.
	H.Stub(`{C}GlobalClient/UI/Kept`, {
		Mount = function(build)
			build()
		end,
		Show = function() end,
	})
	H.Stub(
		`{C}GlobalClient/UI/LoadingGate`,
		setmetatable({}, {
			__index = function(_, key)
				return key == "IsLifted" and isLifted
			end,
		})
	)
	H.Stub(`{C}GlobalClient/UI/Stamp`, { LANDS_AFTER = 0.14 })
	H.Stub(`{C}GlobalClient/UI/Theme`, { Font = {} })
	H.Stub(`{C}GlobalClient/UI/TypedLine`, quiet)
	H.Stub(`{C}GlobalClient/UI/UiClock`, {
		Now = function()
			return now
		end,
	})
	H.Stub(`{C}GlobalClient/Utils/frameLabel`, function(_, fn)
		return fn
	end)
	H.Stub(`{C}GlobalClient/Utils/uiSounds`, {
		NewScore = function()
			return quiet
		end,
	})
	local place = `{C}Client/Controllers/`
	local listed: any
	H.Stub(`{place}LobbyController`, {
		HoldCalls = function(seconds)
			heldTo = math.max(heldTo, now + seconds)
		end,
		EnteredAt = function()
			return 0
		end,
		IsCovered = function()
			return isCovered
		end,
		SwapTo = function(open)
			swaps += 1
			open()
		end,
		AddScreen = function(screen)
			listed = screen
		end,
		GemsGlyph = function() end,
		DailyButton = function() end,
	})
	H.Stub(`{place}ShopController`, {
		HasReceipt = function()
			return hasReceipt
		end,
	})
	H.Stub(`{place}ComebackController/Prizes`, {
		Of = function(gems, spins, brews)
			return {
				{ Kind = "Gems", Amount = gems },
				{ Kind = "Spins", Amount = spins },
				{ Kind = "Brews", Amount = brews },
			}
		end,
	})
	H.Stub(`{place}ComebackController/Screen`, {
		Build = function()
			return { Pieces = {}, Gems = function() end, Step = function() end }
		end,
	})
	H.Stub(`{place}ComebackController/Types`, {})
	H.Replace(`{place}ComebackController`, `{ROOT}/src/Lobby/Client/Controllers/ComebackController/init.luau`)
	H.Replace(`{place}ComebackController/Timing`, `{ROOT}/src/Lobby/Client/Controllers/ComebackController/Timing.luau`)
	local Controller = H.require(`{place}ComebackController`)
	local Timing = H.require(`{place}ComebackController/Timing`)
	Controller.OnStart()

	local function run(seconds: number)
		local untilAt = now + seconds
		while now < untilAt do
			now += 1 / 60
			for _, fn in steps do
				fn()
			end
		end
	end
	local function owe()
		client.State(500, 2, 1, 16, 9, 0)
	end
	local press = pad.Close

	run(1)
	check(not Controller.IsOpen() and heldTo < now, "nothing owed: it stays shut and holds nobody")
	isLifted = false
	owe()
	run(3)
	check(not Controller.IsOpen() and heldTo > now, "not under the loading screen, and the daily screen waits")
	isLifted, isCovered = true, true
	run(3)
	check(not Controller.IsOpen() and heldTo > now, "not over another screen or the results")
	isCovered, hasReceipt = false, true
	run(1)
	check(not Controller.IsOpen(), "not over a receipt")
	hasReceipt = false
	run(0.4)
	check(Controller.IsOpen() and swaps == 1, "clear, it opens")

	run(0.5)
	press()
	check(taps == 0, "a press as it comes in asks for nothing")
	run(Timing.Open.BUTTON - Timing.PrizeLands(1) + 0.15)
	press()
	press()
	check(taps == 1, "hurried, the next press takes it, once")
	run(0.3)
	check(Controller.IsOpen(), "it waits for the answer")
	client.State(0, 0, 0, 0, 0, 0)
	client.Taken(500, 2, 1)
	check(listed.HeldGems() == 500, "the counter holds the Gems back")
	run(0.5)
	check(Controller.IsOpen() and listed.HeldGems() == 0, "landed, it is given them")
	run(1)
	check(not Controller.IsOpen() and heldTo > now, "it shuts, the daily screen after it")
	run(5)
	check(not Controller.IsOpen() and swaps == 1, "and never opens again for the same gift")

	-- Shut for another screen, it is owed and comes back; refused, or never answered, it lets go.
	owe()
	run(0.5)
	listed.Close()
	isCovered = true
	run(1)
	check(not Controller.IsOpen(), "shut for another screen")
	isCovered = false
	run(1)
	check(Controller.IsOpen(), "it comes back once clear")
	run(4)
	press()
	client.Taken(0, 0, 0)
	run(0.1)
	check(not Controller.IsOpen(), "refused, it shuts")
	owe()
	run(5)
	press()
	run(7)
	check(not Controller.IsOpen(), "never answered, it lets them go")
	run(3)
	check(not Controller.IsOpen(), "and does not come up again and again")
	owe()
	run(1)
	client.State(0, 0, 0, 0, 0, 0)
	run(0.1)
	check(not Controller.IsOpen(), "switched off under it, it shuts")
end

print(`{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
