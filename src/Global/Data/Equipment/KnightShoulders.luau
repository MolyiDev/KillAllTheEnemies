local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Replaced by the Bravo Vest (2026-12-21). A save's own became that piece
-- (DatabaseService's migration 2 -> 3).
local data: TData.TEquipment = {
	Id = EEquipmentIds.KnightShoulders,
	Name = "Knight Shoulders",
	Enabled = false,
	Slot = "Torso",
	Rarity = "Rare",
	Description = "Steel plates bolted over both shoulders. Claws skid right off them.",
	Stats = { { Stat = "Armor", Value = 0.1 } },
	ModelName = "KnightShoulders",
	Material = "Metal",
	Icon = EIcons.LookKnightShoulders,
	Colors = { "Metal", "Cloth", "Trim" },
}

return table.freeze(data)
