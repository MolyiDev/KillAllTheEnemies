local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Mage set (EquipmentCore.SETS), from the Mage armour pack fitted to R6 (Models.md section 22): its navy and
-- gold colourway, the other three as skins.
local data: TData.TEquipment = {
	Id = EEquipmentIds.MageBoots,
	Name = "Mage Boots",
	Slot = "Legs",
	Rarity = "Mythic",
	Description = "Lucky boots. Coins seem to roll your way wherever you walk.",
	Stats = { { Stat = "KillGold", Value = 0.3 } },
	ModelName = "MageGoldenLegs",
	Drop = { Enemy = EEnemiesIds.SpiderQueen, Chance = 0.02 },
	Set = "Mage",
	Skins = {
		{ Name = "Emerald", ModelName = "MageIronLegs" },
		{ Name = "Amethyst", ModelName = "MageDiamondLegs" },
		{ Name = "Sunset", ModelName = "MageNetheriteLegs" },
	},
}

return table.freeze(data)
