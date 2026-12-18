local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Brood set (EquipmentCore.SETS): silk wound round the shins, her knees and their towers on the wearer's, and her
-- abdomen out behind the waist; running lays her webs behind its wearer.
local data: TData.TEquipment = {
	Id = EEquipmentIds.SilkBoots,
	Name = "Silk Boots",
	Enabled = true,
	Slot = "Legs",
	Rarity = "Epic",
	Description = "Wherever you run, her webs follow. Anything that chases you gets stuck in them.",
	Stats = { { Stat = "Duration", Value = 0.2 } },
	Trick = "SilkTrail",
	ModelName = "SilkBoots",
	Material = "Cloth",
	Icon = EIcons.LookSilkBoots,
	Colors = { "Silk", "Bone", "Straps", "Neon" },
	Glow = "Neon",
	Drop = { Enemy = EEnemiesIds.SpiderQueen, Chance = 0.05 },
	Set = "Brood",
}

return table.freeze(data)
