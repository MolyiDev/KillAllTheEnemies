local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Berserk set (EquipmentCore.SETS), from the Berserk armour pack fitted to R6 (Models.md section 22): its iron
-- colourway, the other three as skins.
local data: TData.TEquipment = {
	Id = EEquipmentIds.BerserkLeggings,
	Name = "Berserk Leggings",
	Slot = "Legs",
	Rarity = "Mythic",
	Description = "Heavy steel boots and greaves. Stand your ground, then stomp on it.",
	Stats = { { Stat = "MaxHealth", Value = 40 } },
	ModelName = "BerserkIronLegs",
	Drop = { Enemy = EEnemiesIds.TRex, Chance = 0.02 },
	Set = "Berserk",
	Skins = {
		{ Name = "Gold", ModelName = "BerserkGoldenLegs" },
		{ Name = "Diamond", ModelName = "BerserkDiamondLegs" },
		{ Name = "Shadow", ModelName = "BerserkNetheriteLegs" },
	},
}

return table.freeze(data)
