-- The daily rewards' rules, the same on both sides (DailyRewardsService decides, DailyRewardsController shows): one
-- reward a UTC day, 28 of them in four weeks of seven, the first week with a gun on its day 2 and each week with a prize
-- of its own at its end, which no other way gives (TGun.IsDailyPrize): a gun, the War Horn (a worn piece), the Mine Cart (a
-- ride) and the Scythe, each with Gems. Missing
-- one day is forgiven; missing two or more puts the streak a week back, never under day 1, and after day 28 it starts
-- again. The profile keeps the last day claimed and the UTC day it was claimed on (TProfile.Daily).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- A day's reward, all of its prizes (PrizesCore): its top prize first if it has one (a gun, a piece or a cosmetic; its
-- GemsIfOwned instead once it is owned), then Gems, then what comes on top (ExtrasOf).
export type TReward = { PrizesCore.TPrize }
-- A day's top prize as its card draws it. Id is the gun's, the piece's or the cosmetic's, never 0.
export type TTop = { Kind: string, Id: number, Name: string, Rarity: TData.TRarity, Icon: string }

local DailyRewardsCore = {}

DailyRewardsCore.DAYS = 28
DailyRewardsCore.WEEK = 7
DailyRewardsCore.WEEKS = 4
DailyRewardsCore.DAY_SECONDS = 86400
-- Whole UTC days that may go by between two claims before the streak slips: two days apart is one missed and kept.
DailyRewardsCore.MAX_GAP = 2
-- How many days back it slips then, however long the gap: back to day 1, whoever had missed a few days had nothing left
-- to come back for.
DailyRewardsCore.SLIP = DailyRewardsCore.WEEK

-- The first week's day 2: a gun, so a new player has something to come back for the very next day, when most never do
-- (the user, 2026-12-29). Tier 2's is the one no other gift gives (tier 1's the tutorial's, tier 3's the free rewards',
-- tier 4's day 7's). Its Gems are day 3's, so the climb never steps down after it. Kept for it (TGun.IsDailyPrize): the
-- 28 days over again, the day pays day 5's 1,000 in all.
local DAY_TWO: TReward = { PrizesCore.Gun("Pump Shotgun", 750), PrizesCore.Gems(250), PrizesCore.Spins(1) }
-- Every week the same climb, Survive a Million Monkeys' (500 to 15,000, then its prize) at our prices, about a tenth
-- of its: a week's six days pay 3,400, about twelve runs to wave 30 (RoundCore's wave Gems). The fifth gives a BOX
-- SNACK on top of its Gems, never in their place: it opens only cosmetics, and alone it read as a day that pays nothing
-- (the user, 2026-12-29; PlanCosmeticBoxes.md 5b).
local WEEK_DAYS: { TReward } = {
	{ PrizesCore.Gems(50) },
	{ PrizesCore.Gems(100), PrizesCore.Spins(1) },
	{ PrizesCore.Gems(250) },
	-- And FOURTH_SHARDS.
	{ PrizesCore.Gems(500), PrizesCore.Brews(1) },
	{ PrizesCore.Gems(1000), PrizesCore.Snacks(1) },
	{ PrizesCore.Gems(1500) },
}
-- The weeks' last days. Whoever plays every day may hold a better gun than week 1's by then, so it comes with Gems of
-- its own, the first step of the weeks' climb; owned already (the 28 days over again), it pays 5,000 in all. Its snack
-- is the only one of the four: one each and a month's free ones all but promise a Legendary (PlanCosmeticBoxes.md 5b).
local PRIZES: { TReward } = {
	{ PrizesCore.Gun("Rocket Launcher", 2500), PrizesCore.Gems(2500), PrizesCore.Snacks(1) },
	-- What Gems cannot buy, for whoever has a good gun by then (PlanWeapons.md): a trick for whatever they hold, then a
	-- ride for the whole lobby to see. The 28 days over again, each pays day 7's 2,500 more Gems.
	{ PrizesCore.Equipment("War Horn", 2500), PrizesCore.Gems(5000) },
	{ PrizesCore.Cosmetic("Mine Cart", 2500), PrizesCore.Gems(7500), PrizesCore.Shards("Boss", 1) },
	-- The last day's own weapon, the reason to have come back for all of them; the 28 days over again, 5,000 more Gems.
	{ PrizesCore.Gun("Scythe", 5000), PrizesCore.Gems(10000), PrizesCore.Shards("Boss", 2) },
}
-- The type each week's fourth day gives with its brew: never the bosses', which only the last two weeks' ends do (one,
-- then the two a brew of them takes).
local FOURTH_SHARDS = { "Basic", "Fast", "Heavy", "Magic" }
local rewards: { TReward } = table.create(DailyRewardsCore.DAYS)
for week, prize in PRIZES do
	for slot, reward in WEEK_DAYS do
		rewards[(week - 1) * DailyRewardsCore.WEEK + slot] = reward
	end
	rewards[week * DailyRewardsCore.WEEK] = prize
end
rewards[2] = DAY_TWO
for week, name in FOURTH_SHARDS do
	local reward = table.clone(WEEK_DAYS[4])
	table.insert(reward, PrizesCore.Shards(name, 3))
	rewards[(week - 1) * DailyRewardsCore.WEEK + 4] = reward
end
DailyRewardsCore.REWARDS = table.freeze(rewards)

-- The UTC day number of a moment (os.time()).
function DailyRewardsCore.Today(time: number): number
	return time // DailyRewardsCore.DAY_SECONDS
end

-- Seconds from `time` until the next UTC day starts.
function DailyRewardsCore.SecondsLeft(time: number): number
	return (DailyRewardsCore.Today(time) + 1) * DailyRewardsCore.DAY_SECONDS - time
end

-- The day of the cycle a player with `daily` is on, on UTC day `today`, and whether it is still to be claimed: today's
-- if it was claimed, else the one after the last claim, SLIP days before that one when the streak slipped, or day 1
-- when there was none.
function DailyRewardsCore.Current(daily: TProfile.TDaily?, today: number): (number, boolean)
	if not daily then return 1, true end
	if daily.LastDay == today then return daily.Day, false end
	local nextDay = daily.Day % DailyRewardsCore.DAYS + 1
	if today - daily.LastDay > DailyRewardsCore.MAX_GAP then nextDay = math.max(nextDay - DailyRewardsCore.SLIP, 1) end
	return nextDay, true
end

-- The day a streak that slipped would be on had it not, until its first claim since; nil when it did not slip, or
-- slipped to day 1 (nothing of it was kept).
function DailyRewardsCore.SlippedFrom(daily: TProfile.TDaily?, today: number): number?
	if not daily or today - daily.LastDay <= DailyRewardsCore.MAX_GAP then return nil end
	local nextDay = daily.Day % DailyRewardsCore.DAYS + 1
	return if nextDay - DailyRewardsCore.SLIP > 1 then nextDay else nil
end

local tops: { [number]: TTop } = {}
for day, reward in rewards do
	local prize = reward[1]
	local name = prize.Name :: string
	if prize.Kind == "Gun" then
		local gun = LoadoutCore.ByName[name]
		tops[day] = { Kind = "Gun", Id = gun.Id, Name = name, Rarity = gun.Rarity, Icon = gun.Icon }
	elseif prize.Kind == "Equipment" then
		local piece = EquipmentCore.ByName[name]
		tops[day] = { Kind = "Equipment", Id = piece.Id, Name = name, Rarity = piece.Rarity, Icon = piece.Icon }
	elseif prize.Kind == "Cosmetic" then
		local cosmetic = EquipmentCore.LookByName[name].Cosmetic :: TData.TCosmetic
		tops[day] = {
			Kind = "Cosmetic",
			Id = cosmetic.Id,
			Name = name,
			Rarity = cosmetic.Rarity,
			Icon = cosmetic.Picture or cosmetic.Icon :: string,
		}
	end
end

-- The prize day `day` is for (a gun, a piece or a cosmetic), nil for a day of Gems.
function DailyRewardsCore.TopOf(day: number): TTop?
	return tops[day]
end

-- The Gems day `day` pays, with what its top prize pays instead when `isTopOwned`.
function DailyRewardsCore.GemsOf(day: number, isTopOwned: boolean): number
	local reward = DailyRewardsCore.REWARDS[day]
	if not reward then return 0 end
	local instead = if isTopOwned and tops[day] then reward[1].GemsIfOwned or 0 else 0
	return PrizesCore.AmountOf(reward, "Gems") + instead
end

-- What day `day` gives on top of its top prize and its Gems: spins, a brew, shards, a snack.
function DailyRewardsCore.ExtrasOf(day: number): TReward
	local extras: TReward = {}
	for index, prize in DailyRewardsCore.REWARDS[day] or {} :: TReward do
		if prize.Kind ~= "Gems" and not (index == 1 and tops[day]) then table.insert(extras, prize) end
	end
	return extras
end

-- Whether `profile` has day `day`'s top prize already.
function DailyRewardsCore.HasTop(profile: TProfile.TProfile, day: number): boolean
	local top = tops[day]
	if not top then return false end
	if top.Kind == "Gun" then return LoadoutCore.LevelOf(profile.Loadout.Owned, LoadoutCore.ByName[top.Name]) ~= nil end
	local save = profile.Equipment
	if not save then return false end
	if top.Kind == "Equipment" then return EquipmentCore.IsOwned(save, EquipmentCore.ByName[top.Name]) end
	return save.CosmeticsOwned ~= nil and save.CosmeticsOwned[top.Name] == true
end

-- The top prizes of the days `profile` has claimed that it is without: a day that paid Gems alone before it was given
-- its own, as day 2 did until 2026-12-29, and no other way gives one.
function DailyRewardsCore.Owed(profile: TProfile.TProfile): TReward
	local owed: TReward = {}
	for day = 1, if profile.Daily then profile.Daily.Day else 0 do
		if tops[day] and not DailyRewardsCore.HasTop(profile, day) then
			table.insert(owed, DailyRewardsCore.REWARDS[day][1])
		end
	end
	return owed
end

-- The first day of the cycle whose top prize is named `name`, nil for none.
function DailyRewardsCore.DayOf(name: string): number?
	for day = 1, DailyRewardsCore.DAYS do
		local top = tops[day]
		if top and top.Name == name then return day end
	end
	return nil
end

-- The week a day of the cycle falls in, 1 to WEEKS.
function DailyRewardsCore.WeekOf(day: number): number
	return (day - 1) // DailyRewardsCore.WEEK + 1
end

-- A gun given here must not be kept for another way of getting it, and whatever is kept for the daily rewards must be
-- given here, or nobody could ever get it. (PrizesCore checks the names.)
for day, top in tops do
	local gun = if top.Kind == "Gun" then LoadoutCore.ByName[top.Name] else nil
	if gun and gun.Bundle then
		warn(`[DailyRewardsCore] day {day} gives {gun.Name}, kept for the {gun.Bundle} bundle`)
	elseif gun and gun.IsFreeReward then
		warn(`[DailyRewardsCore] day {day} gives {gun.Name}, kept for the free rewards`)
	end
end
local function checkKept(name: string, item: { IsDailyPrize: boolean? })
	if item.IsDailyPrize and not DailyRewardsCore.DayOf(name) then
		warn(`[DailyRewardsCore] {name} is kept for a day no reward gives`)
	end
end
for name, gun in LoadoutCore.ByName do
	checkKept(name, gun :: any)
end
for name, look in EquipmentCore.LookByName do
	checkKept(name, (look.Piece or look.Cosmetic) :: any)
end

return table.freeze(DailyRewardsCore)
