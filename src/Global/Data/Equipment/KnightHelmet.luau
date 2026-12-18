local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Every new player's first piece, worn from their first visit.
local data: TData.TEquipment = {
	Id = EEquipmentIds.KnightHelmet,
	Name = "Knight Helmet",
	Enabled = true,
	Slot = "Head",
	Rarity = "Common",
	Description = "A dented steel helm. Ugly, heavy, and it keeps your head where it belongs.",
	Stats = { { Stat = "MaxHealth", Value = 20 } },
	ModelName = "KnightHelmet",
	Material = "Metal",
	Icon = EIcons.LookKnightHelmet,
	Colors = { "Metal", "Plume", "Trim" },
	EarlyUnlock = true,
}

return table.freeze(data)
