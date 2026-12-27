local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.RabbitTail,
	Name = "Rabbit Tail",
	Enabled = true,
	Place = "Extra",
	Rarity = "Common",
	Description = "A little round puff that wiggles when you land.",
	Animal = "RabbitTail",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.RabbitTail,
}

return table.freeze(data)
