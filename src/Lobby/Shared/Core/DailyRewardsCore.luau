-- The daily rewards' rules, the same on both sides (DailyRewardsService decides, DailyRewardsController shows): one
-- reward a UTC day, 28 of them in four weeks of seven, the first week ending on a gun no other way gives
-- (TGun.IsDailyPrize) and the others on a big pile of Gems. Missing one day is forgiven; missing two or more puts the
-- streak a week back, never under day 1, and after day 28 it starts again. The profile keeps the last day claimed and
-- the UTC day it was claimed on (TProfile.Daily).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- A day's reward: a prize (PrizesCore), Gems, a snack or a gun, which pays its GemsIfOwned instead once the gun is owned.
export type TReward = PrizesCore.TPrize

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

-- Every week the same climb, Survive a Million Monkeys' (500 to 15,000, then its prize) at our prices, about a tenth
-- of its: a week's days of Gems pay 2,400, about eight runs to wave 30 (RoundCore's wave Gems), and its fifth is a BOX
-- SNACK, worth 1,000 more (PlanCosmeticBoxes.md 5b).
local WEEK_DAYS: { TReward } = {
	PrizesCore.Gems(50),
	PrizesCore.Gems(100),
	PrizesCore.Gems(250),
	PrizesCore.Gems(500),
	PrizesCore.Snacks(1),
	PrizesCore.Gems(1500),
}
local PRIZES: { TReward } = {
	PrizesCore.Gun("Rocket Launcher", 5000),
	PrizesCore.Gems(5000),
	PrizesCore.Gems(7500),
	PrizesCore.Gems(10000),
}
local rewards: { TReward } = table.create(DailyRewardsCore.DAYS)
for week, prize in PRIZES do
	for slot, reward in WEEK_DAYS do
		rewards[(week - 1) * DailyRewardsCore.WEEK + slot] = reward
	end
	rewards[week * DailyRewardsCore.WEEK] = prize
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

-- The gun day `day` gives, nil for a day of Gems.
function DailyRewardsCore.GunOf(day: number): TData.TGun?
	local reward = DailyRewardsCore.REWARDS[day]
	if not reward or reward.Kind ~= "Gun" then return nil end
	return LoadoutCore.ByName[reward.Name :: string]
end

-- The Gems day `day` pays: a day of Gems its Amount, a gun day what it pays once the gun is owned, a snack's none.
function DailyRewardsCore.GemsOf(day: number): number
	local reward = DailyRewardsCore.REWARDS[day]
	if not reward then return 0 end
	if reward.Kind == "Gun" then return reward.GemsIfOwned or 0 end
	return if reward.Kind == "Gems" then reward.Amount or 0 else 0
end

-- The BOX SNACKS day `day` gives.
function DailyRewardsCore.SnacksOf(day: number): number
	local reward = DailyRewardsCore.REWARDS[day]
	return if reward and reward.Kind == "Snacks" then reward.Amount or 0 else 0
end

-- The first day of the cycle that gives the gun named `name`, nil for none.
function DailyRewardsCore.DayOf(name: string): number?
	for day, reward in DailyRewardsCore.REWARDS do
		if reward.Kind == "Gun" and reward.Name == name then return day end
	end
	return nil
end

-- The week a day of the cycle falls in, 1 to WEEKS.
function DailyRewardsCore.WeekOf(day: number): number
	return (day - 1) // DailyRewardsCore.WEEK + 1
end

-- A gun given here must not be kept for another way of getting it, and every gun kept for the daily rewards must be
-- given here, or nobody could ever get it. (PrizesCore.Gun checks the name.)
local isGiven: { [string]: boolean } = {}
for day in DailyRewardsCore.REWARDS do
	local gun = DailyRewardsCore.GunOf(day)
	if gun and gun.Bundle then
		warn(`[DailyRewardsCore] day {day} gives {gun.Name}, kept for the {gun.Bundle} bundle`)
	elseif gun and gun.IsFreeReward then
		warn(`[DailyRewardsCore] day {day} gives {gun.Name}, kept for the free rewards`)
	elseif gun then
		isGiven[gun.Name] = true
	end
end
for name, gun in LoadoutCore.ByName do
	if gun.IsDailyPrize and not isGiven[name] then
		warn(`[DailyRewardsCore] {name} is kept for a day no reward gives`)
	end
end

return table.freeze(DailyRewardsCore)
