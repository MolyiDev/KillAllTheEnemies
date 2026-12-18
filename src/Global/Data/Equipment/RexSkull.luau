local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Tyrant set (EquipmentCore.SETS), the T-Rex's own body made small (Models.md section 36): its skull, worn as a
-- hood with the face between its jaws.
local data: TData.TEquipment = {
	Id = EEquipmentIds.RexSkull,
	Name = "Rex Skull",
	Enabled = true,
	Slot = "Head",
	Rarity = "Epic",
	Description = "The king's own skull. It still remembers how to roar.",
	Stats = { { Stat = "Shove", Value = 0.15 } },
	Trick = "Roar",
	ModelName = "RexSkull",
	Material = "Bone",
	Icon = EIcons.LookRexSkull,
	Colors = { "Bone", "Crystals" },
	Glow = "Crystals",
	Drop = { Enemy = EEnemiesIds.TRex, Chance = 0.05 },
	Set = "Tyrant",
}

return table.freeze(data)
