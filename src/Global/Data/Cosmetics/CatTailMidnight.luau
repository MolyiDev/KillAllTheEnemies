local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.CatTailMidnight,
	Name = "Midnight Cat Tail",
	Enabled = false,
	Place = "Extra",
	Rarity = "Rare",
	Description = "A cat's tail: sleek and black, with a gold band. Its tip curls on its own.",
	Animal = "CatTail_Midnight",
	Material = "Cloth",
	OverAccessories = true,
}

return table.freeze(data)
