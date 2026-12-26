local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.CatEarsGinger,
	Name = "Ginger Cat Ears",
	Enabled = false,
	Place = "Head",
	Rarity = "Rare",
	Description = "A cat's ears: striped, with a bite out of one ear. They go flat when you are hit.",
	Animal = "CatEars_Ginger",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.CatEarsGinger,
}

return table.freeze(data)
