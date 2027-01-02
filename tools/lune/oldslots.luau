-- Headless check of what a save from before 2026-12-29 becomes: the outfit, emote and potion slots now kept for the levels'
-- rewards were counted among those sold then, or not given at all, and a level is claimed once. Every number of slots
-- bought, on both sides of each level: nothing paid for or saved is lost, a level claimed has its slot, and a save put
-- right is left alone; and a class that has become a level's prize since (the Dragon at 250, 2026-12-31) is theirs, once. And day 2 of the daily rewards, Gems alone until then: whoever had it gets its gun, once.
-- Run from the repo root after changing LevelRewardsCore.Settle, EquipmentCore's or EmotesCore's slots, or a day's gun:
--   lune run tools/lune/oldslots.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local AbilitiesCore = H.require("ReplicatedStorage/GlobalShared/Core/AbilitiesCore")
local EquipmentCore = H.require("ReplicatedStorage/GlobalShared/Core/EquipmentCore")
local EmotesCore = H.require("ReplicatedStorage/GlobalShared/Core/EmotesCore")
H.Replace(
	"ReplicatedStorage/Shared/Core/LevelRewardsCore",
	`{process.args[1]}/src/Lobby/Shared/Core/LevelRewardsCore.luau`
)
local LevelRewardsCore = H.require("ReplicatedStorage/Shared/Core/LevelRewardsCore")

local failures, checks = 0, 0
local function check(isRight: boolean, what: string)
	checks += 1
	if isRight then return end
	failures += 1
	if failures <= 20 then print("  WRONG ", what) end
end

local OUTFITS = EquipmentCore.OUTFITS
-- What each level's reward gave then: a slot like those sold, until all were open.
local function oldSave(bought: number, level: number, isFull: boolean): any
	local slots = bought
	for _, at in { 10, 50 } do
		if level >= at then slots = math.min(slots + 1, OUTFITS - 1) end
	end
	local outfits = {}
	for index = 1, slots + 1 do
		if isFull or index % 2 == 0 then outfits[tostring(index)] = { Id = index } end
	end
	return {
		OwnedClasses = { 1 },
		LevelRewards = if level > 1 then { Free = level, Premium = 1 } else nil,
		Equipment = { OutfitSlots = if slots > 0 then slots else nil, Outfits = if next(outfits) then outfits else nil },
	}
end

local function openOf(save: any): number
	local count = 0
	for index = 1, OUTFITS do
		if EquipmentCore.IsOutfitOpen(save, index) then
			count += 1
		end
	end
	return count
end

for bought = 0, OUTFITS - 1 do
	for _, level in { 1, 9, 10, 24, 25, 49, 50, 74, 75, 149, 150, 249, 250, 300 } do
		for _, isFull in { true, false } do
			local what = `{bought} bought, level {level}, {if isFull then "full" else "half empty"}`
			local profile = oldSave(bought, level, isFull)
			local save = profile.Equipment
			local before = (save.OutfitSlots or 0) + 1
			local kept = {}
			for _, outfit in save.Outfits or {} do
				kept[outfit.Id] = true
			end

			LevelRewardsCore.Settle(profile)
			check(openOf(save) == before, `{what}: {before} outfit slots became {openOf(save)}`)
			check(EquipmentCore.OutfitSlotsOf(save) == before, `{what}: counted as {EquipmentCore.OutfitSlotsOf(save)}`)
			for index, outfit in save.Outfits or {} do
				check(EquipmentCore.IsOutfitOpen(save, tonumber(index)), `{what}: an outfit in closed slot {index}`)
				kept[outfit.Id] = nil
			end
			check(next(kept) == nil, `{what}: an outfit was lost`)
			for _, reward in EquipmentCore.REWARD_OUTFITS do
				if level < reward.Level then continue end
				check(EquipmentCore.IsOutfitOpen(save, reward.Slot), `{what}: level {reward.Level}'s slot is closed`)
			end
			for _, reward in EmotesCore.REWARD_SLOTS do
				local isOpen = EmotesCore.IsOpen(profile.Emotes, reward.Slot)
				check(isOpen == (level >= reward.Level), `{what}: emote slot {reward.Slot} open {isOpen}`)
			end
			local hasPotion = profile.Mutation ~= nil and profile.Mutation.HasGemSlot == true
			check(hasPotion == (level >= 150), `{what}: potion slot {hasPotion}`)
			for at, class in AbilitiesCore.PrizeAtLevel do
				local isOwned = table.find(profile.OwnedClasses, class.Id) ~= nil
				check(isOwned == (level >= at), `{what}: the {class.Name} owned {isOwned}`)
			end
			check(not LevelRewardsCore.Settle(profile), `{what}: changed again at the next join`)
		end
	end
end

-- Emote slots bought before stay, the levels' among them.
for level = 1, 80, 79 do
	local profile =
		{ LevelRewards = { Free = level, Premium = 1 }, Emotes = { Bought = { ["6"] = true, ["2"] = true } } }
	LevelRewardsCore.Settle(profile :: any)
	check(
		EmotesCore.IsOpen(profile.Emotes, 6) and EmotesCore.IsOpen(profile.Emotes, 2),
		`an emote slot bought closed at {level}`
	)
end

-- A save of today's, its level's slot claimed as it is now, is not touched.
local today = { LevelRewards = { Free = 10, Premium = 1 }, Equipment = { OutfitRewards = 1, OutfitSlots = 2 } }
check(not LevelRewardsCore.Settle(today :: any), "a save of today's was changed")

-- ============================== The daily rewards' guns

H.Replace(
	"ReplicatedStorage/Shared/Core/DailyRewardsCore",
	`{process.args[1]}/src/Lobby/Shared/Core/DailyRewardsCore.luau`
)
local DailyRewardsCore = H.require("ReplicatedStorage/Shared/Core/DailyRewardsCore")
local function saveAt(day: number?, owned: { [string]: number }): any
	return {
		Daily = if day then { Day = day, LastDay = 1 } else nil,
		Loadout = { Owned = owned },
		-- The later weeks' pieces, held: what is owed here is day 2's.
		Equipment = { Owned = { ["War Horn"] = true }, Equipped = {}, CosmeticsOwned = { ["Mine Cart"] = true } },
	}
end
check(#DailyRewardsCore.Owed(saveAt(nil, {})) == 0, "a gun owed to who never claimed a day")
for day = 1, DailyRewardsCore.DAYS do
	for _, level in { 0, 1, 7 } do
		-- Day 7 gave its gun from the start.
		local owned: { [string]: number } =
			{ ["Rocket Launcher"] = if day >= 7 then 1 else nil, Scythe = if day >= 28 then 1 else nil }
		if level > 0 then owned["Pump Shotgun"] = level end
		local owedGuns = DailyRewardsCore.Owed(saveAt(day, owned))
		local isOwed = day >= 2 and level == 0
		check(#owedGuns == (if isOwed then 1 else 0), `day {day}, level {level}: {#owedGuns} guns owed`)
		if not isOwed then continue end
		check(owedGuns[1].Name == "Pump Shotgun", `day {day}: {owedGuns[1].Name} owed`)
		owned["Pump Shotgun"] = 1
		check(#DailyRewardsCore.Owed(saveAt(day, owned)) == 0, `day {day}: owed twice`)
	end
end
-- Whoever claimed days 14 and 21 while they paid Gems alone is given their prizes, once.
local late = saveAt(21, { ["Pump Shotgun"] = 1, ["Rocket Launcher"] = 1 })
late.Equipment = nil
local owedPieces = DailyRewardsCore.Owed(late)
check(
	#owedPieces == 2 and owedPieces[1].Name == "War Horn" and owedPieces[2].Name == "Mine Cart",
	"days 14 and 21 not owed"
)
check(DailyRewardsCore.GemsOf(2, true) == 1000, "day 2 does not pay 1,000 Gems to who has its gun")

print(`{checks} checks, {failures} failed`)
if failures > 0 then process.exit(1) end
