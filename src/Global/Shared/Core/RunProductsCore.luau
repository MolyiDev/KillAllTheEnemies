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
	Revive = 67,
	QuickRevive = 9,
	ChargeUltimate = 19,
	DoubleGemsSmall = 11,
	DoubleGemsMedium = 22,
	DoubleGemsLarge = 33,
	RunWeapon = 79,
	GoldPackSmall = 67,
	GoldPackLarge = 367,
	HealAll = 14,
	NukeAll = 24,
})

local byId: { [number]: TRunProduct } = {}
for name, robux in RunProductsCore.ROBUX :: { [string]: number } do
	local productId = (EProducts :: { [string]: number })[name]
	if productId ~= 0 then byId[productId] = table.freeze({ Name = name, Robux = robux }) end
end
RunProductsCore.ById = table.freeze(byId)

return table.freeze(RunProductsCore)
