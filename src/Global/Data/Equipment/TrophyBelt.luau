local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Minotaur bundle's accessory (PlanEquipment.md section 6, no bundle in the shop yet): a leather girdle with a
-- bronze bull's head for a buckle and hooks at the hips, where the skulls of what its wearer cut down are hung. No
-- Drop: no boss has it.
local data: TData.TEquipment = {
	Id = EEquipmentIds.TrophyBelt,
	Name = "Trophy Belt",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Mythic",
	Description = "Cut them down up close and wear their skulls. A skull takes half of a blow for you and bursts, throwing back everything round you.",
	Stats = { { Stat = "MeleeDamage", Value = 0.1 } },
	Trick = "Trophies",
	ModelName = "TrophyBelt",
	Material = "Leather",
	Icon = EIcons.LookTrophyBelt,
	Colors = { "Belt", "Skulls", "Metal" },
}

return table.freeze(data)
