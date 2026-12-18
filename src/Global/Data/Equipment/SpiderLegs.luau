local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Brood set (EquipmentCore.SETS): the Spider Queen's thorax down the back with six of her legs out of it, bone over
-- both arms, and one of her eggs held on the chest.
local data: TData.TEquipment = {
	Id = EEquipmentIds.SpiderLegs,
	Name = "Spider Legs",
	Enabled = true,
	Slot = "Torso",
	Rarity = "Mythic",
	Description = "Six legs that never stop hunting. Feed them enough and they tear the ground open.",
	Stats = {},
	Trick = "Impale",
	ModelName = "SpiderLegs",
	Material = "Bone",
	Icon = EIcons.LookSpiderLegs,
	Colors = { "Bone", "Blades", "Straps", "Neon" },
	Glow = "Neon",
	Drop = { Enemy = EEnemiesIds.SpiderQueen, Chance = 0.01 },
	Set = "Brood",
}

return table.freeze(data)
