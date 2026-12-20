-- The results' DOUBLE YOUR GEMS: which product doubles a run's Gems, by how many there are to double. The server
-- sells it (MatchService); the client reads the same table for the price on the button. The tiers are
-- RunProductsCore.DOUBLE_GEMS, which the lobby reads too (UndeliveredService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)

export type TTier = {
	-- The fewest Gems this tier doubles.
	MinGems: number,
	ProductId: number,
	Robux: number,
}

local doubleGems = {}

-- Biggest first.
local TIERS: { TTier } = table.create(#RunProductsCore.DOUBLE_GEMS)
for index, tier in RunProductsCore.DOUBLE_GEMS do
	TIERS[index] = table.freeze({
		MinGems = tier.MinGems,
		ProductId = (EProducts :: { [string]: number })[tier.Name],
		Robux = (RunProductsCore.ROBUX :: { [string]: number })[tier.Name],
	})
end
table.freeze(TIERS)

-- The tier that doubles `gems`, or nil with nothing to double or its product not created yet.
function doubleGems.GetTier(gems: number): TTier?
	for _, tier in TIERS do
		if gems < tier.MinGems then continue end
		return if tier.ProductId ~= 0 then tier else nil
	end

	return nil
end

-- What `productId` costs, or nil when it is not one of the tiers.
function doubleGems.GetRobux(productId: number): number?
	for _, tier in TIERS do
		if tier.ProductId == productId then return tier.Robux end
	end

	return nil
end

-- Every tier's product, created or not (0), for registering their handlers.
function doubleGems.ProductIds(): { number }
	local ids = table.create(#TIERS)
	for index, tier in TIERS do
		ids[index] = tier.ProductId
	end

	return ids
end

return table.freeze(doubleGems)
