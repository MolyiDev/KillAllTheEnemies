-- The daily rewards' rules, the same on both sides (DailyRewardsService decides, DailyRewardsController shows): one
-- reward a UTC day, 28 of them in four weeks of seven, the first week ending on a gun no other way gives
-- (TGun.IsDailyPrize) and the others on a big pile of Gems. Missing one day is forgiven; missing two sends the streak
-- back to day 1, and after day 28 it starts again. The profile keeps the last day claimed and the UTC day it was
-- claimed on (TProfile.Daily).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- A day's reward: Gems, or a gun by its data Name, which pays its Gems instead once the gun is owned.
export type TReward = {
	Gems: number,
	Gun: string?,
}

local DailyRewardsCore = {}

DailyRewardsCore.DAYS = 28
DailyRewardsCore.WEEK = 7
DailyRewardsCore.WEEKS = 4
DailyRewardsCore.DAY_SECONDS = 86400
-- Whole UTC days that may go by between two claims before the streak breaks: two days apart is one missed and kept.
DailyRewardsCore.MAX_GAP = 2

-- Every week the same climb, Survive a Million Monkeys' (500 to 15,000, then its prize) at our prices, about a tenth
-- of its: a week's six days of Gems pay 3,400, about twelve runs to wave 30 (RoundCore's wave Gems).
local WEEK_GEMS = { 50, 100, 250, 500, 1000, 1500 }
local PRIZES: { TReward } = {
	{ Gun = "Rocket Launcher", Gems = 5000 },
	{ Gems = 5000 },
	{ Gems = 7500 },
	{ Gems = 10000 },
}
local rewards: { TReward } = table.create(DailyRewardsCore.DAYS)
for week, prize in PRIZES do
	for slot, gems in WEEK_GEMS do
		rewards[(week - 1) * DailyRewardsCore.WEEK + slot] = { Gems = gems }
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
-- if it was claimed, else the one after the last claim, or day 1 when there was none or the streak broke.
function DailyRewardsCore.Current(daily: TProfile.TDaily?, today: number): (number, boolean)
	if not daily then return 1, true end
	if daily.LastDay == today then return daily.Day, false end
	if today - daily.LastDay > DailyRewardsCore.MAX_GAP then return 1, true end
	return daily.Day % DailyRewardsCore.DAYS + 1, true
end

-- The gun day `day` gives, nil for a day of Gems.
function DailyRewardsCore.GunOf(day: number): TData.TGun?
	local reward = DailyRewardsCore.REWARDS[day]
	local name = if reward then reward.Gun else nil
	return if name then LoadoutCore.ByName[name] else nil
end

-- The first day of the cycle that gives the gun named `name`, nil for none.
function DailyRewardsCore.DayOf(name: string): number?
	for day, reward in DailyRewardsCore.REWARDS do
		if reward.Gun == name then return day end
	end
	return nil
end

-- The week a day of the cycle falls in, 1 to WEEKS.
function DailyRewardsCore.WeekOf(day: number): number
	return (day - 1) // DailyRewardsCore.WEEK + 1
end

-- Every gun reward must name a gun, or its day would pay only the Gems and nobody would notice; and every gun kept for
-- the daily rewards must be one, or nobody could ever get it.
local isGiven: { [string]: boolean } = {}
for day, reward in DailyRewardsCore.REWARDS do
	local gun = if reward.Gun then LoadoutCore.ByName[reward.Gun] else nil
	if reward.Gun and not gun then
		warn(`[DailyRewardsCore] day {day} names no gun: {reward.Gun}`)
	elseif gun and gun.Bundle then
		warn(`[DailyRewardsCore] day {day} gives {reward.Gun}, kept for the {gun.Bundle} bundle`)
	elseif gun and gun.IsFreeReward then
		warn(`[DailyRewardsCore] day {day} gives {reward.Gun}, kept for the free rewards`)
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
