local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.CatTailSnow,
	Name = "Snow Cat Tail",
	Enabled = false,
	Place = "Extra",
	Rarity = "Rare",
	Description = "A cat's tail: white and huge. Its tip curls on its own.",
	Animal = "CatTail_Snow",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.CatTailSnow,
}

return table.freeze(data)
