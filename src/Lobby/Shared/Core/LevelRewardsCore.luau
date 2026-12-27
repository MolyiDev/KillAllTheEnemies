-- The level rewards' rules, the same on both sides (LevelRewardsService decides, LevelRewardsController shows): every
-- level from the second pays a reward on the free row, and one more on the premium row for a player with the pass
-- (PASS). The level never ends, so the rewards are a rule of the level rather than a list: Gems on most levels, a daily
-- spin every 5th, a Mutation Lab brew every 10th, a BOX SNACK every 15th, a pile of Gems every 25th, and a few levels' own (Tune.SPECIAL). A
-- level that takes more XP pays as much more (PrizesCore.XpOf). Rewards are claimed in order, so the profile
-- keeps only the last level claimed on each row (TProfile.LevelRewards). PlanLevels.md has the design.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TRow = "Free" | "Premium"
-- A level's reward: Gems, Spins, Brews, Snacks or OutfitSlots, with its Amount.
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
	-- than the runs themselves (Balance.md section 12). Figures for a level of XP_PER_LEVEL: past level 20 a level takes
	-- more, and every reward on it is as many times bigger.
	GEMS_BASE = 50,
	GEMS_PER_LEVEL = 10,
	GEMS_MOST = 250,
	-- Every JACKPOT_EVERY levels, a pile of Gems in place of anything else.
	JACKPOT_EVERY = 25,
	JACKPOT_GEMS = 1000,
	-- The free row's own prizes, once each, in place of the level's: something to see from far down the road. Not
	-- grown by the level's XP.
	SPECIAL = table.freeze({
		[10] = PrizesCore.OutfitSlots(1),
		[50] = PrizesCore.OutfitSlots(1),
		[100] = PrizesCore.Gems(10000),
	} :: { [number]: PrizesCore.TPrize }),
	BREW_EVERY = 10,
	SPIN_EVERY = 5,
	-- In the spin's or the brew's place, the same however much the level took: how many there are in all is what keeps a
	-- Legendary rare (PlanCosmeticBoxes.md 5b).
	SNACK_EVERY = 15,
	-- The premium row pays this many times the free row's.
	PREMIUM_SCALE = 2,
	PREMIUM_JACKPOT_GEMS = 2500,
	-- Where PolicyService restricts paid random items, a spin or a brew the premium row (bought) would give is paid as
	-- these Gems each instead, as the shop's bundles pay theirs.
	SPIN_GEMS = ShopCore.RANDOM_ITEM_GEMS,
	BREW_GEMS = ShopCore.RANDOM_ITEM_GEMS,
})

-- How many times XP_PER_LEVEL the level before `level` took: what its reward is grown by.
local function growthOf(level: number): number
	return PrizesCore.XpOf(level - 1) / PrizesCore.XP_PER_LEVEL
end

-- `gems` in the tens a card shows.
local function tens(gems: number): number
	return math.floor(gems / 10 + 0.5) * 10
end

-- What the shop's card tells of the premium row: the most a plain level pays (once levels take the most XP), and the
-- pile every so many levels, at its least.
LevelRewardsCore.PREMIUM = table.freeze({
	Gems = tens(Tune.GEMS_MOST * Tune.PREMIUM_SCALE * growthOf(math.huge)),
	JackpotGems = Tune.PREMIUM_JACKPOT_GEMS,
	JackpotEvery = Tune.JACKPOT_EVERY,
})

-- What `level` pays on `row`. `isRandomRestricted`: the player may not be paid random items, so a premium spin, brew or
-- snack is Gems.
function LevelRewardsCore.RewardAt(level: number, row: TRow, isRandomRestricted: boolean): TReward
	local isPremium = row == "Premium"
	local special = Tune.SPECIAL[level]
	if special and not isPremium then return special end

	local growth = growthOf(level)
	local scale = if isPremium then Tune.PREMIUM_SCALE else 1
	if level % Tune.JACKPOT_EVERY == 0 then
		return PrizesCore.Gems(tens((if isPremium then Tune.PREMIUM_JACKPOT_GEMS else Tune.JACKPOT_GEMS) * growth))
	end

	if level % Tune.SNACK_EVERY == 0 then
		if isPremium and isRandomRestricted then return PrizesCore.Gems(scale * BoxesCore.SNACK_GEMS) end
		return PrizesCore.Snacks(scale)
	end

	local isBrew = level % Tune.BREW_EVERY == 0
	if isBrew or level % Tune.SPIN_EVERY == 0 then
		if isPremium and isRandomRestricted then
			local each = if isBrew then Tune.BREW_GEMS else Tune.SPIN_GEMS
			return PrizesCore.Gems(tens(each * scale * growth))
		end
		local count = math.max(math.floor(scale * growth + 0.5), 1)
		return if isBrew then PrizesCore.Brews(count) else PrizesCore.Spins(count)
	end

	local gems = math.min(Tune.GEMS_BASE + Tune.GEMS_PER_LEVEL * level, Tune.GEMS_MOST)
	return PrizesCore.Gems(tens(gems * scale * growth))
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
