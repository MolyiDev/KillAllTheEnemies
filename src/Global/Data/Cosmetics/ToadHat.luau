local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.ToadHat,
	Name = "Toad Hat",
	Enabled = false,
	Place = "Head",
	Rarity = "Common",
	Description = "A fat toad asleep on your head. It snores.",
	Animal = "ToadHat",
	Material = "Cloth",
	Picture = EIcons.ToadHat,
}

return table.freeze(data)
