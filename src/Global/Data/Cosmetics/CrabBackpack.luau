local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md): kept from players until the box is in.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.CrabBackpack,
	Name = "Crab Backpack",
	Enabled = false,
	Place = "Extra",
	Rarity = "Epic",
	Description = "A crab on your back. It pinches at whoever walks behind you.",
	Animal = "CrabBackpack",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.CrabBackpack,
}

return table.freeze(data)
