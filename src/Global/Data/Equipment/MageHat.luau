local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Mage set (EquipmentCore.SETS), from the Mage armour pack fitted to R6 (Models.md section 22): its navy and
-- gold colourway, the other three as skins.
local data: TData.TEquipment = {
	Id = EEquipmentIds.MageHat,
	Name = "Mage Hat",
	Slot = "Head",
	Rarity = "Mythic",
	Description = "A pointy hat full of bright ideas. A few of them even keep you alive.",
	Stats = { { Stat = "MaxHealth", Value = 35 } },
	ModelName = "MageGoldenHead",
	Drop = { Enemy = EEnemiesIds.SpiderQueen, Chance = 0.02 },
	Set = "Mage",
	Skins = {
		{ Name = "Emerald", ModelName = "MageIronHead" },
		{ Name = "Amethyst", ModelName = "MageDiamondHead" },
		{ Name = "Sunset", ModelName = "MageNetheriteHead" },
	},
}

return table.freeze(data)
