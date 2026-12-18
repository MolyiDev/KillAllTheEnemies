local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Tyrant set (EquipmentCore.SETS): the T-Rex's ribs and shoulders over the torso and both arms, its green heart on
-- the chest.
local data: TData.TEquipment = {
	Id = EEquipmentIds.FossilPlate,
	Name = "Fossil Plate",
	Enabled = true,
	Slot = "Torso",
	Rarity = "Legendary",
	Description = "Ribs older than the city, and they keep growing back.",
	Stats = { { Stat = "MaxHealth", Value = 25 } },
	Trick = "BoneShield",
	ModelName = "FossilPlate",
	Material = "Bone",
	Icon = EIcons.LookFossilPlate,
	Colors = { "Bone", "Wraps", "Crystals" },
	Glow = "Crystals",
	Drop = { Enemy = EEnemiesIds.TRex, Chance = 0.03 },
	Set = "Tyrant",
}

return table.freeze(data)
