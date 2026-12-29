-- What a player's first real runs are given that no other run has (the user's, 2026-12-28): softer waves on the way to
-- the second gun, and once a run, nobody left standing is not the end. Of new players alone whose first run ended by a fall, two in
-- three fell by wave 9 (72 hours of live saves). Pure numbers, checked in tools/lune/newcomers.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TProfile = require(ReplicatedStorage.Types.TProfile)

local NewcomerCore = {}

-- How many of a player's runs count as their first (the tutorial is none).
NewcomerCore.RUNS = 3
-- Real seconds the last fall lies before the free revive: long enough to be seen.
NewcomerCore.CHANCE_AFTER = 1

-- The share of a wave's bodies, and of a blow's damage, over the soft waves: all of it from FROM to UNTIL, then evenly
-- back to the whole at OVER. The first two waves are soft as they are.
local Soft = table.freeze({ FROM = 3, UNTIL = 7, OVER = 10, BODIES = 0.8, BLOWS = 0.7 })

local function shareAt(round: number, least: number): number
	if round < Soft.FROM or round >= Soft.OVER then return 1 end
	return least + (1 - least) * math.max(round - Soft.UNTIL, 0) / (Soft.OVER - Soft.UNTIL)
end

-- How many bodies wave `round` brings where it would bring `count`.
function NewcomerCore.Bodies(round: number, count: number): number
	return math.ceil(count * shareAt(round, Soft.BODIES))
end

-- What is left of a blow taken in wave `round`, of 1.
function NewcomerCore.BlowShare(round: number): number
	return shareAt(round, Soft.BLOWS)
end

-- The first runs a player has begun, RUNS at most. A save from before they were counted: none with no wave ever reached,
-- one where the first-run funnel says so (AnalyticsEventsService), else all of them.
function NewcomerCore.Begun(profile: TProfile.TProfile): number
	if profile.EarlyRuns then return profile.EarlyRuns end
	if next(profile.Records) == nil then return 0 end
	local onboarding = profile.Onboarding
	local done = if onboarding then onboarding.Done else nil
	return if done and done.RunStarted and not done.SecondRun then 1 else NewcomerCore.RUNS
end

return NewcomerCore
