local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gargoyle bundle's wings (EquipmentWearController/Wings, ShopCore's GargoyleBundle), which only it gives: folded
-- unless worn for Gargoyle Flight. A Gargoyle without them is lent them for a cast (WingsCue).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.StoneWings,
	Name = "Stone Wings",
	Enabled = true,
	Place = "Extra",
	Rarity = "Epic",
	Description = "A pair of stone bat wings. Folded on the back, or beating with Gargoyle Flight.",
	ModelName = "GargoyleWings",
	Material = "Bone",
	Icon = EIcons.LookGargoyleWings,
	Colors = { "Skin", "Bones", "Claws", "Gem" },
	Glow = "Gem",
	OverAccessories = true,
}

return table.freeze(data)
