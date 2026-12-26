local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.NineTails,
	Name = "Nine Tails",
	Enabled = false,
	Place = "Extra",
	Rarity = "Mythic",
	Description = "Nine great tails with ghost fire at their tips. They stand tall before a boss.",
	Animal = "NineTails",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.NineTails,
}

return table.freeze(data)
