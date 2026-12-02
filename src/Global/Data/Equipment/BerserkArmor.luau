local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Berserk set (EquipmentCore.SETS), from the Berserk armour pack fitted to R6 (Models.md section 22): its iron
-- colourway, the other three as skins.
local data: TData.TEquipment = {
	Id = EEquipmentIds.BerserkArmor,
	Name = "Berserk Armor",
	Slot = "Torso",
	Rarity = "Mythic",
	Description = "Plates on plates on plates. Teeth break on it and claws give up.",
	Stats = { { Stat = "Armor", Value = 0.2 } },
	ModelName = "BerserkIronTorso",
	Drop = { Enemy = EEnemiesIds.TRex, Chance = 0.02 },
	Set = "Berserk",
	Skins = {
		{ Name = "Gold", ModelName = "BerserkGoldenTorso" },
		{ Name = "Diamond", ModelName = "BerserkDiamondTorso" },
		{ Name = "Shadow", ModelName = "BerserkNetheriteTorso" },
	},
}

return table.freeze(data)
