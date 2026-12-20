-- The products bought for the run being played (MatchService grants them there) and their prices in Robux, as set on
-- the products themselves: the one list the HUD's price tags read, and the lobby, which pays one that never reached its
-- run as Gems (UndeliveredService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)

-- Name is its key in EProducts.
export type TRunProduct = { Name: string, Robux: number }

local RunProductsCore = {}

-- By their key in EProducts.
RunProductsCore.ROBUX = table.freeze({
	Revive = 29,
	ReviveRun2 = 49,
	ReviveRun3 = 69,
	ReviveRun4 = 99,
	ReviveRun5 = 129,
	QuickRevive = 9,
	ChargeUltimate = 9,
	DoubleGemsSmall = 11,
	DoubleGemsMedium = 22,
	DoubleGemsLarge = 33,
	DoubleGemsHuge = 99,
	DoubleGemsGiant = 249,
	DoubleGemsMega = 499,
	DoubleGemsUltra = 999,
	RunWeapon = 79,
	MythicChest = 99,
	GoldPackSmall = 67,
	GoldPackLarge = 367,
	HealAll = 29,
	NukeAll = 49,
})

-- The results' revive climbs with each one the run has had (Balance.md section 18): the first, the second, ... and the
-- last for every one after.
RunProductsCore.REVIVES = table.freeze({
	EProducts.Revive,
	EProducts.ReviveRun2,
	EProducts.ReviveRun3,
	EProducts.ReviveRun4,
	EProducts.ReviveRun5,
})

-- DOUBLE YOUR GEMS by how many Gems the run earned, biggest first. Each tier from the medium up starts where its Robux
-- buy that many Gems in a pack (the medium and the large in the small pack's 25 a Robux, the rest in the pack of their
-- price), so none is ever dearer than buying the Gems, and a long run's doubling is never a pack's worth for pennies.
RunProductsCore.DOUBLE_GEMS = table.freeze({
	table.freeze({ Name = "DoubleGemsUltra", MinGems = 33000 }),
	table.freeze({ Name = "DoubleGemsMega", MinGems = 15000 }),
	table.freeze({ Name = "DoubleGemsGiant", MinGems = 7000 }),
	table.freeze({ Name = "DoubleGemsHuge", MinGems = 2500 }),
	table.freeze({ Name = "DoubleGemsLarge", MinGems = 825 }),
	table.freeze({ Name = "DoubleGemsMedium", MinGems = 550 }),
	table.freeze({ Name = "DoubleGemsSmall", MinGems = 1 }),
} :: { { Name: string, MinGems: number } })

local byId: { [number]: TRunProduct } = {}
for name, robux in RunProductsCore.ROBUX :: { [string]: number } do
	local productId = (EProducts :: { [string]: number })[name]
	if productId ~= 0 then byId[productId] = table.freeze({ Name = name, Robux = robux }) end
end
RunProductsCore.ById = table.freeze(byId)

-- The results' revive after `bought` of them this run; 0 while that one is not created yet.
function RunProductsCore.ReviveOf(bought: number): number
	return RunProductsCore.REVIVES[math.min(bought + 1, #RunProductsCore.REVIVES)]
end

-- The Gems a doubling bought as `name` can double at most: up to where the next tier starts (math.huge for the
-- dearest), nil when `name` is no doubling.
function RunProductsCore.DoubleCapOf(name: string): number?
	local cap = math.huge
	for _, tier in RunProductsCore.DOUBLE_GEMS do
		if tier.Name == name then return cap end
		cap = tier.MinGems - 1
	end

	return nil
end

return table.freeze(RunProductsCore)
