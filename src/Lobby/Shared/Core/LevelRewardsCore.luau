-- The level rewards' rules, the same on both sides (LevelRewardsService decides, LevelRewardsController shows): every
-- level from the second pays a reward on the free row, and one more on the premium row for a player with the pass
-- (PASS). The level never ends, so the rewards are a rule of the level rather than a list: Gems on most levels, with a
-- daily spin on top every 5th (and on a few early ones) and a BOX SNACK every 15th, a Mutation Lab brew with a few
-- shards every 10th, a pile of Gems every 25th (some with a slot on top, Tune.ON_TOP), and a few levels' own
-- (Tune.SPECIAL: a class at the end of the road, TClass.LevelPrize). A level that takes more XP pays as much more (PrizesCore.XpOf). Rewards are claimed in order, so the
-- profile keeps only the last level claimed on each row (TProfile.LevelRewards). PlanLevels.md has the design.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TRow = "Free" | "Premium"
-- A level's reward, all of its prizes: Gems, Brews or OutfitSlots first (what it is pictured as), then the one that
-- comes on top: Snacks, Spins, Shards or a slot.
export type TReward = { PrizesCore.TPrize }

local LevelRewardsCore = {}

-- The pass that opens the premium row, by its Name in TProfile.Entitlements (ShopCore.OFFERS).
LevelRewardsCore.PASS = "LevelPass"
-- The first level with a reward: every player starts at 1.
LevelRewardsCore.FIRST_LEVEL = 2
LevelRewardsCore.ROWS = table.freeze({ "Free", "Premium" } :: { TRow })

-- Tune.SPECIAL and Tune.ON_TOP. The slots in them are opened in no other way, each at the level its own screen says (LV
-- 25 on the wheel).
local specials: { [number]: PrizesCore.TPrize } = { [100] = PrizesCore.Gems(10000) }
for _, reward in EquipmentCore.REWARD_OUTFITS do
	specials[reward.Level] = PrizesCore.OutfitSlots(1, true)
end
for level, class in AbilitiesCore.PrizeAtLevel do
	specials[level] = PrizesCore.Class(class.Id)
end
local slotsOnTop: { [number]: PrizesCore.TPrize } = { [PotionsCore.SLOT_LEVEL] = PrizesCore.PotionSlot(25000) }
for _, reward in EmotesCore.REWARD_SLOTS do
	slotsOnTop[reward.Level] = PrizesCore.EmoteSlots(1, true)
end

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
	SPECIAL = table.freeze(specials),
	-- On top of what the free row pays, once each; every such level is one of JACKPOT_EVERY's.
	ON_TOP = table.freeze(slotsOnTop),
	-- With its brews, SHARDS of one type, each brew level the next type. Never the bosses': those are won from bosses,
	-- and from the last days of the daily rewards.
	BREW_EVERY = 10,
	SHARDS = 3,
	SHARD_NAMES = table.freeze({ "Basic", "Fast", "Magic", "Heavy", "Armored", "Explosive" }),
	-- One spin on top of a plain level's Gems, however much the level took. EARLY_SPINS: level 5's was the only one
	-- until 35, as the snacks, brews and piles take the levels between.
	SPIN_EVERY = 5,
	EARLY_SPINS = table.freeze({ [12] = true, [18] = true, [24] = true, [28] = true } :: { [number]: boolean }),
	-- In the spin's or the brew's place, on top of a plain level's Gems (it opens only cosmetics: alone it read as a
	-- level that pays nothing). The same however much the level took: how many there are in all is what keeps a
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

-- The type of shards a brew level gives: the next one each time (every third ten is a snack's, so it is not counted),
-- and the premium row three on, never the free row's.
local function shardName(level: number, isPremium: boolean): string
	local ten = level // Tune.BREW_EVERY
	local order = ten - ten // 3 + (if isPremium then 3 else 0)
	return Tune.SHARD_NAMES[order % #Tune.SHARD_NAMES + 1]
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
	if special and not isPremium then return { special } end

	local growth = growthOf(level)
	local scale = if isPremium then Tune.PREMIUM_SCALE else 1
	if level % Tune.JACKPOT_EVERY == 0 then
		local pile =
			PrizesCore.Gems(tens((if isPremium then Tune.PREMIUM_JACKPOT_GEMS else Tune.JACKPOT_GEMS) * growth))
		local onTop = Tune.ON_TOP[level]
		return if onTop and not isPremium then { pile, onTop } else { pile }
	end

	local gems = tens(math.min(Tune.GEMS_BASE + Tune.GEMS_PER_LEVEL * level, Tune.GEMS_MOST) * scale * growth)
	if level % Tune.SNACK_EVERY == 0 then
		if isPremium and isRandomRestricted then return { PrizesCore.Gems(gems + scale * BoxesCore.SNACK_GEMS) } end
		return { PrizesCore.Gems(gems), PrizesCore.Snacks(scale) }
	end

	if level % Tune.BREW_EVERY == 0 then
		local shards = PrizesCore.Shards(shardName(level, isPremium), Tune.SHARDS)
		if isPremium and isRandomRestricted then
			return { PrizesCore.Gems(tens(Tune.BREW_GEMS * scale * growth)), shards }
		end
		return { PrizesCore.Brews(math.max(math.floor(scale * growth + 0.5), 1)), shards }
	end

	if level % Tune.SPIN_EVERY == 0 or Tune.EARLY_SPINS[level] then
		if isPremium and isRandomRestricted then return { PrizesCore.Gems(gems + scale * Tune.SPIN_GEMS) } end
		return { PrizesCore.Gems(gems), PrizesCore.Spins(scale) }
	end

	return { PrizesCore.Gems(gems) }
end

-- Whether `level` is a milestone (a spin, a brew, a snack or a jackpot level): the road draws it bigger.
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

-- Gives a profile the slots (2026-12-29) and the class (2026-12-31) of the levels it claimed before their rewards gave
-- them, which can never be claimed again, in place. False with nothing to put right.
function LevelRewardsCore.Settle(profile: TProfile.TProfile): boolean
	local claimed = LevelRewardsCore.ClaimedOf(profile)
	local outfits = 0
	for _, reward in EquipmentCore.REWARD_OUTFITS do
		if reward.Level <= claimed then
			outfits += 1
		end
	end
	local hasChanged = profile.Equipment ~= nil and EquipmentCore.SettleOutfits(profile.Equipment, outfits)

	local emotes = profile.Emotes or {}
	if EmotesCore.SettleRewards(emotes, claimed) then
		profile.Emotes = emotes
		hasChanged = true
	end

	local mutation = profile.Mutation or PotionsCore.Empty()
	if claimed >= PotionsCore.SLOT_LEVEL and not mutation.HasGemSlot then
		mutation.HasGemSlot = true
		profile.Mutation = mutation
		hasChanged = true
	end

	for level, class in AbilitiesCore.PrizeAtLevel do
		if level <= claimed and AbilitiesCore.GiveClass(profile, class) then hasChanged = true end
	end

	return hasChanged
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
function LevelRewardsCore.PrizesOf(row: TRow, from: number, to: number, isRandomRestricted: boolean): TReward
	local each = {}
	for level = from, to do
		table.insert(each, LevelRewardsCore.RewardAt(level, row, isRandomRestricted))
	end

	return PrizesCore.Merge(each)
end

for level in Tune.ON_TOP do
	assert(level % Tune.JACKPOT_EVERY == 0, `[LevelRewardsCore] level {level}'s slot has no pile to come with`)
end

return table.freeze(LevelRewardsCore)
