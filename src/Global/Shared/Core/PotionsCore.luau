-- The Mutation Lab's rules, the same on both sides and in both places: the types of shards kills drop (Data/Shards,
-- TEnemy.Shard), what a brew of two types takes and makes (Data/Potions), the rarity it comes out at and what that
-- rarity adds, the daily brews, the potion slots and the bag. The lobby brews and equips (MutationService), a match
-- drops the shards and drinks what is equipped as it starts (the Game place's MutationService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local luckyOdds = require(ReplicatedStorage.GlobalShared.Utils.luckyOdds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- What one potion adds for a match: a run upgrade (an EUpgradesIds value) and how much.
export type TEffect = { Upgrade: number, Amount: number }

-- A potion slot as the screen lists it: the free one, the one the pass opens, the one bought with Gems.
export type TSlotKind = "Free" | "Pass" | "Gems"
export type TSlot = { Kind: TSlotKind, IsOpen: boolean }

local PotionsCore = {}

-- Free brews every UTC day; VIP and the Extra Daily Brew pass add one each.
PotionsCore.BREWS_PER_DAY = 2
-- The most one BREW makes at once.
PotionsCore.MAX_BATCH = 10
-- How many one BREW makes (its count menu), what that many brews cost once the day's are used, as set on their
-- products (a pack is cheaper a brew, as the Gem packs give more a Robux: about +9%, +15% and +26% more brews for the
-- Robux), and the products (0: not on sale yet).
PotionsCore.BREW_COUNTS = table.freeze({ 1, 3, 5, 10 })
PotionsCore.BREW_PRICES = table.freeze({
	[1] = 25,
	[3] = 69,
	[5] = 109,
	[10] = 199,
} :: { [number]: number })
PotionsCore.BREW_PRODUCTS = table.freeze({
	[1] = EProducts.ExtraBrew,
	[3] = EProducts.ExtraBrew3,
	[5] = EProducts.ExtraBrew5,
	[10] = EProducts.ExtraBrew10,
} :: { [number]: number })
-- The second (or third) slot, bought once for good.
PotionsCore.GEM_SLOT_PRICE = 100000
-- The bag of potions held, in rows of the POTIONS page's grid (the user's, 2026-12-18: potions never stack for ever):
-- its first row is everybody's, the other three are bought a slot at a time for Gems, each dearer than the last
-- (BagSlotPrice: 500, 750 ... 4,750; 47,250 in all, about eight days of a regular's Gems).
PotionsCore.BAG_ROW = 6
PotionsCore.BAG_FREE = PotionsCore.BAG_ROW
PotionsCore.BAG_MAX = 4 * PotionsCore.BAG_ROW
PotionsCore.BAG_FIRST_PRICE = 500
PotionsCore.BAG_PRICE_STEP = 250
-- What a potion of each rarity adds, times PotionsCore.Value of its upgrades, and how often each comes out of a brew
-- (weights): the run upgrade cards' (UpgradesCore), so a potion reads like a card of its rarity.
PotionsCore.MULTIPLIERS = table.freeze({
	[ERarities.Common] = 1,
	[ERarities.Uncommon] = 1.1,
	[ERarities.Rare] = 1.25,
	[ERarities.Epic] = 1.5,
	[ERarities.Legendary] = 2,
	[ERarities.Mythic] = 3,
})
-- `IsLucky`: the Luck pass makes it that many times as likely (ShopCore.Luck).
local RARITY_WEIGHTS = table.freeze({
	{ Rarity = ERarities.Common, Weight = 450 },
	{ Rarity = ERarities.Uncommon, Weight = 250 },
	{ Rarity = ERarities.Rare, Weight = 150 },
	{ Rarity = ERarities.Epic, Weight = 100, IsLucky = true },
	{ Rarity = ERarities.Legendary, Weight = 40, IsLucky = true },
	{ Rarity = ERarities.Mythic, Weight = 10, IsLucky = true },
})
-- The share of each of its shards a potion gives back when dissolved, by rarity (rounded down).
PotionsCore.REFUNDS = table.freeze({
	[ERarities.Common] = 0.25,
	[ERarities.Uncommon] = 0.3,
	[ERarities.Rare] = 0.4,
	[ERarities.Epic] = 0.5,
	[ERarities.Legendary] = 0.75,
	[ERarities.Mythic] = 1,
})
-- The first brew, taught by GOOBER (MutationController/Guide): the recipe whose shards he hands over, exactly one brew of
-- them, and the rarity it is sure to come out at, so nobody's first potion is a dull one.
PotionsCore.FIRST = table.freeze({
	Recipe = EPotionsIds.TriggerStorm,
	Rarity = ERarities.Epic,
})
-- Where a player is with it, as Mutation.Sync tells it: nothing to show, the shards still to be given, or given and no
-- potion brewed yet.
PotionsCore.EGuide = table.freeze({
	None = 0,
	Owed = 1,
	Given = 2,
})
-- The matches a potion lasts: the best rarity two, every other one.
PotionsCore.MYTHIC_MATCHES = 2

-- A rarity's ERarities key (how a potion saves it), and back.
PotionsCore.RARITY_NAMES = table.freeze((function()
	local names = {}
	for name, rarity in ERarities do
		names[rarity] = name
	end
	return names
end)()) :: { [number]: string }

-- Every type of shards, in data Id order (the lab's cards left to right, the bosses' last).
PotionsCore.SHARDS = DataCore.Shards.All

-- Each type's enemies, by its Id: a type nothing in the game drops would be a card nobody can ever fill.
local droppers: { [number]: { TData.TEnemy } } = {}
for _, enemy in DataCore.Enemies.All do
	local shard = enemy.Shard
	if not shard then continue end
	assert(DataCore.Shards.ById[shard.Type], `[PotionsCore] {enemy.Name} drops no known shards`)
	local list = droppers[shard.Type] or {}
	list[#list + 1] = enemy
	droppers[shard.Type] = list
end
for _, shard in PotionsCore.SHARDS do
	assert(droppers[shard.Id], `[PotionsCore] nothing drops {shard.Name} shards`)
end

local recipes: { [string]: TData.TPotion } = {}

local function pairKey(a: number, b: number): string
	return if a < b then `{a}:{b}` else `{b}:{a}`
end

for _, potion in DataCore.Potions.All do
	local key = pairKey(potion.Shards[1], potion.Shards[2])
	assert(recipes[key] == nil, `[PotionsCore] two recipes for {key}`)
	recipes[key] = potion
end

-- A recipe's own picture (rendered from its model in full colour: drawn white, never tinted), or the shared bottle
-- for none: an empty slot, a sealed brew, a recipe not found yet.
function PotionsCore.Picture(recipeId: number?): string
	local recipe = if recipeId then DataCore.Potions.ById[recipeId] else nil
	return if recipe then recipe.Icon else EIcons.PotionBottle
end

-- A type of shards' word, as its lab card, the match's chip and the black market's prices say it.
function PotionsCore.ShardWord(shard: TData.TShard): string
	return string.upper(shard.Name)
end

-- The shards `enemy` drops, or nil.
function PotionsCore.ShardOf(enemy: TData.TEnemy): TData.TShard?
	local shard = enemy.Shard
	return if shard then DataCore.Shards.ById[shard.Type] else nil
end

-- Whether a player who has met the enemies `index` holds (TProfile.Index, by data Name) has met one that drops
-- `shardId`'s shards: its lab card is open from then on.
function PotionsCore.IsShardMet(index: { [string]: any }?, shardId: number): boolean
	if not index then return false end
	for _, enemy in droppers[shardId] or {} do
		if index[enemy.Name] then return true end
	end

	return false
end

-- Effect lines two to a line, for a box with room for fewer lines than a boss's shards make.
function PotionsCore.TwoToALine(lines: { string }): { string }
	local paired = table.create(math.ceil(#lines / 2))
	for index = 1, #lines, 2 do
		paired[#paired + 1] = if lines[index + 1] then `{lines[index]}   {lines[index + 1]}` else lines[index]
	end

	return paired
end

-- The recipe two different types of shards brew (EShardsIds, either order), or nil.
function PotionsCore.RecipeOf(a: number, b: number): TData.TPotion?
	if a == b then return nil end
	return recipes[pairKey(a, b)]
end

-- What a Common potion adds to the upgrade `upgradeId`'s stat: set so two recipes of equally rare shards are worth the
-- same, the rarer types' more and the bosses' the most (Balance.md section 19, played with tools/lune/run.luau's STALL).
function PotionsCore.Value(upgradeId: number): number
	local upgrade = DataCore.Upgrades.ById[upgradeId]
	return upgrade.PotionValue or upgrade.Value
end

-- What a potion of `potion` at `rarity` adds: each type's upgrades in turn, its first type's first. Two to four.
function PotionsCore.Effects(potion: TData.TPotion, rarity: number): { TEffect }
	local scale = PotionsCore.MULTIPLIERS[rarity] or 1
	local effects = {}
	local count = 0
	for _, shardId in potion.Shards do
		for _, upgradeId in DataCore.Shards.ById[shardId].Upgrades do
			count += 1
			effects[count] = { Upgrade = upgradeId, Amount = PotionsCore.Value(upgradeId) * scale }
		end
	end

	return effects
end

-- An effect's line, as the run upgrade's card words it ("+15% gun damage"), in a client's translation when it passes
-- one (UpgradesCore.Describe's).
function PotionsCore.Describe(effect: TEffect, translate: ((string) -> string)?): string
	local upgrade = DataCore.Upgrades.ById[effect.Upgrade]
	local line = if translate then translate(upgrade.Description) else upgrade.Description
	-- A percentage is whole; an amount keeps a tenth, or three rarities of a small one read alike (1 health a kill).
	local steps = if upgrade.PercentScale == 1 then 10 else 1
	local shown = math.floor(effect.Amount * upgrade.PercentScale * steps + 0.5) / steps
	return (string.gsub(line, "{n}", tostring(shown)))
end

function PotionsCore.MatchesOf(rarity: number): number
	return if rarity == ERarities.Mythic then PotionsCore.MYTHIC_MATCHES else 1
end

-- Each rarity's chance out of a brew, 0 to 1, with `luck`.
function PotionsCore.Chances(luck: number): { [number]: number }
	local chances = {}
	for index, chance in luckyOdds.Chances(RARITY_WEIGHTS, luck) do
		chances[RARITY_WEIGHTS[index].Rarity] = chance
	end

	return chances
end

-- The rarity `roll`, in [0, 1), lands on.
function PotionsCore.RollRarity(roll: number, luck: number): number
	return RARITY_WEIGHTS[luckyOdds.Pick(RARITY_WEIGHTS, luck, roll)].Rarity
end

-- The free brews a day for `profile`. The passes add nothing where paid random items are restricted: there a brew a
-- pass gives would be a random prize bought with Robux.
function PotionsCore.BrewsPerDay(profile: TProfile.TProfile, isRandomRestricted: boolean): number
	local count = PotionsCore.BREWS_PER_DAY
	if isRandomRestricted then return count end
	if ShopCore.HasPass(profile, "Vip") then
		count += 1
	end
	if ShopCore.HasPass(profile, "ExtraBrew") then
		count += 1
	end
	return count
end

-- Free brews left on UTC day `today` out of `perDay`.
function PotionsCore.FreeBrewsLeft(mutation: TProfile.TMutation?, today: number, perDay: number): number
	if not mutation or mutation.BrewDay ~= today then return perDay end
	return math.max(perDay - mutation.BrewsUsed, 0)
end

-- Every brew that can go now: the day's free ones left and the bought ones.
function PotionsCore.BrewsLeft(mutation: TProfile.TMutation?, today: number, perDay: number): number
	return PotionsCore.FreeBrewsLeft(mutation, today, perDay) + (if mutation then mutation.BrewsBought or 0 else 0)
end

-- The shards a potion of `potion` at `rarity` gives back when dissolved, in its types' order (TPotion.Shards).
function PotionsCore.Refund(potion: TData.TPotion, rarity: number): { number }
	local share = PotionsCore.REFUNDS[rarity] or 0
	local amounts = table.create(#potion.Shards)
	for index, shardId in potion.Shards do
		amounts[index] = math.floor(DataCore.Shards.ById[shardId].Cost * share)
	end

	return amounts
end

-- The slots in the order the screen shows them: the open ones first (free, then the pass's, then the Gems'), then the
-- closed ones (the Gems' before the pass's). So holding the pass, its slot is the second and the Gems' the third.
function PotionsCore.Slots(profile: TProfile.TProfile): { TSlot }
	local hasPass = ShopCore.HasPass(profile, "PotionSlot")
	local mutation = profile.Mutation
	local hasGems = mutation ~= nil and mutation.HasGemSlot == true
	local slots: { TSlot } = { { Kind = "Free", IsOpen = true } }
	if hasPass then table.insert(slots, { Kind = "Pass", IsOpen = true }) end
	if hasGems then table.insert(slots, { Kind = "Gems", IsOpen = true }) end
	if not hasGems then table.insert(slots, { Kind = "Gems", IsOpen = false }) end
	if not hasPass then table.insert(slots, { Kind = "Pass", IsOpen = false }) end
	return slots
end

-- How many potions can be equipped at once.
function PotionsCore.SlotCount(profile: TProfile.TProfile): number
	local count = 1
	if ShopCore.HasPass(profile, "PotionSlot") then
		count += 1
	end
	if profile.Mutation and profile.Mutation.HasGemSlot then
		count += 1
	end
	return count
end

-- How many potions the bag holds with `bought` slots bought (TMutation.BagSlots): the free ones and those.
function PotionsCore.BagSize(bought: number): number
	return math.min(PotionsCore.BAG_FREE + bought, PotionsCore.BAG_MAX)
end

-- The Gems the next bag slot costs with `bought` bought, nil once the bag is whole.
function PotionsCore.BagSlotPrice(bought: number): number?
	if PotionsCore.BAG_FREE + bought >= PotionsCore.BAG_MAX then return nil end
	return PotionsCore.BAG_FIRST_PRICE + bought * PotionsCore.BAG_PRICE_STEP
end

-- How many more potions fit with `bought` slots bought and `held` potions in: none in a bag a save filled past its size
-- before it had one.
function PotionsCore.BagRoom(bought: number, held: number): number
	return math.max(PotionsCore.BagSize(bought) - held, 0)
end

-- Whether `mutation` has never made a potion.
function PotionsCore.HasNeverBrewed(mutation: TProfile.TMutation?): boolean
	return mutation == nil or (next(mutation.Found) == nil and #mutation.Potions == 0)
end

-- Where the player whose lab is `mutation` is with the taught first brew (EGuide), with `brewsLeft` brews: it starts only
-- when it can be brewed to its end, and shards given and spent elsewhere since are not given twice.
function PotionsCore.GuideOf(mutation: TProfile.TMutation?, brewsLeft: number): number
	local stage = if mutation then mutation.Guide else nil
	if stage == "Done" or brewsLeft <= 0 or not PotionsCore.HasNeverBrewed(mutation) then
		return PotionsCore.EGuide.None
	end
	if not mutation or stage ~= "Given" then return PotionsCore.EGuide.Owed end
	for _, shardId in DataCore.Potions.ById[PotionsCore.FIRST.Recipe].Shards do
		local shard = DataCore.Shards.ById[shardId]
		if (mutation.Energy[shard.Name] or 0) < shard.Cost then return PotionsCore.EGuide.None end
	end
	return PotionsCore.EGuide.Given
end

-- A profile's lab before its first shard.
function PotionsCore.Empty(): TProfile.TMutation
	return {
		Energy = {},
		Potions = {},
		Equipped = {},
		NextId = 1,
		BrewDay = 0,
		BrewsUsed = 0,
		Found = {},
		HasGemSlot = false,
	}
end

return table.freeze(PotionsCore)
