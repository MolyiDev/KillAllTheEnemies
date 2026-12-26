local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.RabbitEars,
	Name = "Rabbit Ears",
	Enabled = false,
	Place = "Head",
	Rarity = "Rare",
	Description = "Two tall ears, one of them bent. They bounce as you run.",
	Animal = "RabbitEars",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.RabbitEars,
}

return table.freeze(data)
