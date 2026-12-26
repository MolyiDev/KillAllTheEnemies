local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.SnakeBody,
	Name = "Snake Body",
	Enabled = false,
	Place = "Movement",
	Rarity = "Legendary",
	Description = "Your legs become a long snake. It slithers behind you and coils up when you stop.",
	Movement = "SnakeBody",
	Animal = "SnakeBody",
	OverAccessories = true,
}

return table.freeze(data)
