local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Replaced by the Commander Headset as everybody's first piece (2026-12-21). A save's own became that piece
-- (DatabaseService's migration 2 -> 3).
local data: TData.TEquipment = {
	Id = EEquipmentIds.KnightHelmet,
	Name = "Knight Helmet",
	Enabled = false,
	Slot = "Head",
	Rarity = "Common",
	Description = "A dented steel helm. Ugly, heavy, and it keeps your head where it belongs.",
	Stats = { { Stat = "MaxHealth", Value = 20 } },
	ModelName = "KnightHelmet",
	Material = "Metal",
	Icon = EIcons.LookKnightHelmet,
	Colors = { "Metal", "Plume", "Trim" },
}

return table.freeze(data)
