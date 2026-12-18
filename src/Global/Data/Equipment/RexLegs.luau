local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Tyrant set (EquipmentCore.SETS): the T-Rex's legs over both of the wearer's, its claws on the feet and its pelvis
-- and tail on the waist.
local data: TData.TEquipment = {
	Id = EEquipmentIds.RexLegs,
	Name = "Rex Legs",
	Enabled = true,
	Slot = "Legs",
	Rarity = "Mythic",
	Description = "The strongest legs in the city. Every landing is an earthquake.",
	Stats = { { Stat = "WalkSpeed", Value = 0.1 }, { Stat = "MeleeDamage", Value = 0.15 } },
	Trick = "Stomp",
	ModelName = "RexLegs",
	Material = "Bone",
	Icon = EIcons.LookRexLegs,
	Colors = { "Bone", "Wraps", "Crystals" },
	Glow = "Crystals",
	Drop = { Enemy = EEnemiesIds.TRex, Chance = 0.01 },
	Set = "Tyrant",
}

return table.freeze(data)
