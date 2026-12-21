local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Replaced by the Bravo Pack (2026-12-21). A save's own became that piece
-- (DatabaseService's migration 2 -> 3).
local data: TData.TEquipment = {
	Id = EEquipmentIds.HipPack,
	Name = "Hip Pack",
	Enabled = false,
	Slot = "Accessory",
	Rarity = "Epic",
	Description = "A pouch on the belt with room for every coin a monster drops.",
	Stats = { { Stat = "KillGold", Value = 0.2 } },
	ModelName = "HipPack",
	Material = "Leather",
	Icon = EIcons.LookHipPack,
	Colors = { "Leather", "Metal", "Gold", "Pennant" },
}

return table.freeze(data)
