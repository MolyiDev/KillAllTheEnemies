local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.CatTailGinger,
	Name = "Ginger Cat Tail",
	Enabled = false,
	Place = "Extra",
	Rarity = "Rare",
	Description = "A cat's tail: orange and striped. Its tip curls on its own.",
	Animal = "CatTail_Ginger",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.CatTailGinger,
}

return table.freeze(data)
