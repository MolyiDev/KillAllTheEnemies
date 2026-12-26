local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.FoxEars,
	Name = "Fox Ears",
	Enabled = false,
	Place = "Head",
	Rarity = "Mythic",
	Description = "A fox's ears. They turn to every sound and lie back in the wind.",
	Animal = "FoxEars",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.FoxEars,
}

return table.freeze(data)
