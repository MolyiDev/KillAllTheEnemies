local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Mage set (EquipmentCore.SETS), from the Mage armour pack fitted to R6 (Models.md section 22): its navy and
-- gold colourway, the other three as skins.
local data: TData.TEquipment = {
	Id = EEquipmentIds.MageRobe,
	Name = "Mage Robe",
	Slot = "Torso",
	Rarity = "Mythic",
	Description = "Enchanted cloth, stitched with spells. Blows land softer than they should.",
	Stats = { { Stat = "Armor", Value = 0.15 } },
	ModelName = "MageGoldenTorso",
	Drop = { Enemy = EEnemiesIds.SpiderQueen, Chance = 0.02 },
	Set = "Mage",
	Skins = {
		{ Name = "Emerald", ModelName = "MageIronTorso" },
		{ Name = "Amethyst", ModelName = "MageDiamondTorso" },
		{ Name = "Sunset", ModelName = "MageNetheriteTorso" },
	},
}

return table.freeze(data)
