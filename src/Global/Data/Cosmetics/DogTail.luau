local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DogTail,
	Name = "Dog Tail",
	Enabled = false,
	Place = "Extra",
	Rarity = "Common",
	Description = "A curled tail that wags, and faster for coins.",
	Animal = "DogTail",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.DogTail,
}

return table.freeze(data)
