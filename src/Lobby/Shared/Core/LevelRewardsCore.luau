-- The level rewards' rules, the same on both sides (LevelRewardsService decides, LevelRewardsController shows): every
-- level from the second pays a reward on the free row, and one more on the premium row for a player with the pass
-- (PASS). The level never ends, so the rewards are a rule of the level rather than a list: Gems on most levels, a daily
-- spin every 5th, a Mutation Lab brew every 10th, a pile of Gems every 25th. Rewards are claimed in order, so the profile
-- keeps only the last level claimed on each row (TProfile.LevelRewards). PlanLevels.md has the design.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TRow = "Free" | "Premium"
-- A level's reward: Gems, Spins or Brews, with its Amount.
export type TReward = PrizesCore.TPrize

local LevelRewardsCore = {}

-- The pass that opens the premium row, by its Name in TProfile.Entitlements (ShopCore.OFFERS).
LevelRewardsCore.PASS = "LevelPass"
-- The first level with a reward: every player starts at 1.
LevelRewardsCore.FIRST_LEVEL = 2
LevelRewardsCore.ROWS = table.freeze({ "Free", "Premium" } :: { TRow })

local Tune = table.freeze({
	-- A plain level's Gems: GEMS_BASE + GEMS_PER_LEVEL a level, up to GEMS_MOST (from level 20). A level is 25 cleared
	-- waves, about 250 Gems of waves (RoundCore), so the free row pays a quarter of them to as much again, never more
	-- than the runs themselves (Balance.md section 12).
	GEMS_BASE = 50,
	GEMS_PER_LEVEL = 10,
	GEMS_MOST = 250,
	-- Every JACKPOT_EVERY levels, a pile of Gems in place of anything else.
	JACKPOT_EVERY = 25,
	JACKPOT_GEMS = 1000,
	BREW_EVERY = 10,
	SPIN_EVERY = 5,
	-- The premium row pays this many times the free row's.
	PREMIUM_SCALE = 2,
	PREMIUM_JACKPOT_GEMS = 2500,
	-- Where PolicyService restricts paid random items, a spin or a brew the premium row (bought) would give is paid as
	-- these Gems each instead, as the shop's bundles pay theirs.
	SPIN_GEMS = ShopCore.RANDOM_ITEM_GEMS,
	BREW_GEMS = ShopCore.RANDOM_ITEM_GEMS,
})

-- What the shop's card tells of the premium row: the most a plain level pays, and the pile every so many levels.
LevelRewardsCore.PREMIUM = table.freeze({
	Gems = Tune.GEMS_MOST * Tune.PREMIUM_SCALE,
	JackpotGems = Tune.PREMIUM_JACKPOT_GEMS,
	JackpotEvery = Tune.JACKPOT_EVERY,
})

-- What `level` pays on `row`. `isRandomRestricted`: the player may not be paid random items, so a premium spin or brew
-- is Gems.
function LevelRewardsCore.RewardAt(level: number, row: TRow, isRandomRestricted: boolean): TReward
	local isPremium = row == "Premium"
	local scale = if isPremium then Tune.PREMIUM_SCALE else 1
	if level % Tune.JACKPOT_EVERY == 0 then
		return PrizesCore.Gems(if isPremium then Tune.PREMIUM_JACKPOT_GEMS else Tune.JACKPOT_GEMS)
	end

	local isBrew = level % Tune.BREW_EVERY == 0
	if isBrew or level % Tune.SPIN_EVERY == 0 then
		if isPremium and isRandomRestricted then
			local each = if isBrew then Tune.BREW_GEMS else Tune.SPIN_GEMS
			return PrizesCore.Gems(each * scale)
		end
		return if isBrew then PrizesCore.Brews(scale) else PrizesCore.Spins(scale)
	end

	local gems = math.min(Tune.GEMS_BASE + Tune.GEMS_PER_LEVEL * level, Tune.GEMS_MOST)
	return PrizesCore.Gems(gems * scale)
end

-- Whether `level` is a milestone (a spin, a brew or a jackpot level): the road draws it bigger.
function LevelRewardsCore.IsMilestone(level: number): boolean
	return level % Tune.SPIN_EVERY == 0
end

-- The last level claimed on each row, FIRST_LEVEL - 1 for none.
function LevelRewardsCore.ClaimedOf(profile: TProfile.TProfile): (number, number)
	local claimed = profile.LevelRewards
	local none = LevelRewardsCore.FIRST_LEVEL - 1
	if not claimed then return none, none end
	return math.max(claimed.Free, none), math.max(claimed.Premium, none)
end

function LevelRewardsCore.HasPremium(profile: TProfile.TProfile): boolean
	return ShopCore.HasPass(profile, LevelRewardsCore.PASS)
end

-- How many rewards wait at `level`, with the rows claimed to `free` and `premium`; the premium row counts only with
-- the pass.
function LevelRewardsCore.ReadyCount(level: number, free: number, premium: number, hasPremium: boolean): number
	local count = math.max(level - free, 0)
	if hasPremium then
		count += math.max(level - premium, 0)
	end
	return count
end

-- What a claim of `row` from level `from` to `to` pays, merged (PrizesCore.Merge).
function LevelRewardsCore.PrizesOf(row: TRow, from: number, to: number, isRandomRestricted: boolean): { TReward }
	local each = {}
	for level = from, to do
		table.insert(each, { LevelRewardsCore.RewardAt(level, row, isRandomRestricted) })
	end

	return PrizesCore.Merge(each)
end

return table.freeze(LevelRewardsCore)
