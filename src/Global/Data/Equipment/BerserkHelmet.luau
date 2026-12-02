local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Berserk set (EquipmentCore.SETS), from the Berserk armour pack fitted to R6 (Models.md section 22): its iron
-- colourway, the other three as skins.
local data: TData.TEquipment = {
	Id = EEquipmentIds.BerserkHelmet,
	Name = "Berserk Helmet",
	Slot = "Head",
	Rarity = "Mythic",
	Description = "A horned helm that has headbutted bigger things than you. It won.",
	Stats = { { Stat = "MaxHealth", Value = 50 } },
	ModelName = "BerserkIronHead",
	Drop = { Enemy = EEnemiesIds.TRex, Chance = 0.02 },
	Set = "Berserk",
	Skins = {
		{ Name = "Gold", ModelName = "BerserkGoldenHead" },
		{ Name = "Diamond", ModelName = "BerserkDiamondHead" },
		{ Name = "Shadow", ModelName = "BerserkNetheriteHead" },
	},
}

return table.freeze(data)
