local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The red Queen's own piece, sure on her first kill (EquipmentCore.VersionDropsOf): four of her eggs in a bag of her
-- silk torn open on the hip, gripped by her old ribs. It goes on over the Spider Legs' and the Silk Boots' belt.
local data: TData.TEquipment = {
	Id = EEquipmentIds.EggSac,
	Name = "Egg Sac",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Uncommon",
	Description = "Four of her young, and they think you're their mother.",
	Stats = {},
	Trick = "Hatch",
	ModelName = "EggSac",
	Material = "Bone",
	Icon = EIcons.LookEggSac,
	OverAccessories = true,
	Colors = { "Eggs", "Shell", "Bone", "Silk" },
	Glow = "Eggs",
	Drop = { Enemy = EEnemiesIds.RedQueen, Chance = 1 },
}

return table.freeze(data)
