local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Crystal T-Rex's own piece, sure on his first kill (EquipmentCore.VersionDropsOf): his heart in a cage of his
-- broken ribs, his crystals grown out over the shoulder blades. It sits in the Fossil Plate as the plate's own heart.
local data: TData.TEquipment = {
	Id = EEquipmentIds.CrystalHeart,
	Name = "Crystal Heart",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Rare",
	Description = "The heart that brought a dead king back. It still calls every crystal home.",
	Stats = {},
	Trick = "CrystalPull",
	ModelName = "CrystalHeart",
	Material = "Bone",
	Icon = EIcons.LookCrystalHeart,
	-- On the chest and the back: a hat, a cape or a sword of the avatar's stays.
	OverAccessories = true,
	Colors = { "Crystals", "Bone" },
	Glow = "Crystals",
	Drop = { Enemy = EEnemiesIds.CrystalTRex, Chance = 1 },
}

return table.freeze(data)
