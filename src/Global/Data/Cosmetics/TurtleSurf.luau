local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.TurtleSurf,
	Name = "Turtle Surf",
	Enabled = false,
	Place = "Movement",
	Rarity = "Legendary",
	Description = "Surf on a giant turtle. It leans into every turn and spins when you stop.",
	Movement = "TurtleSurf",
	Animal = "TurtleSurf",
	OverAccessories = true,
	Picture = EIcons.TurtleSurf,
}

return table.freeze(data)
