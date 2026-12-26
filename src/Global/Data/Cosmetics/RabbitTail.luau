local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.RabbitTail,
	Name = "Rabbit Tail",
	Enabled = false,
	Place = "Extra",
	Rarity = "Common",
	Description = "A little round puff that wiggles when you land.",
	Animal = "RabbitTail",
	Material = "Cloth",
	OverAccessories = true,
}

return table.freeze(data)
