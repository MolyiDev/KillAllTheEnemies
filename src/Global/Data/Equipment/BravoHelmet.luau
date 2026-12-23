local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Squad Bravo's kit (bravoSquad wears it in the tutorial), won for completing missions, any of them
-- (EquipmentCore.MISSION_PIECES).
local data: TData.TEquipment = {
	Id = EEquipmentIds.BravoHelmet,
	Name = "Bravo Helmet",
	Enabled = true,
	Slot = "Head",
	Rarity = "Common",
	Description = "Squad Bravo's helmet. The goggles make everything look like a target.",
	Stats = { { Stat = "MaxHealth", Value = 30 } },
	ModelName = "BravoHelmet",
	Material = "Metal",
	Icon = EIcons.LookBravoHelmet,
	Colors = { "Armor", "Suit", "Trim", "Lights" },
	MissionChance = 0.1,
}

return table.freeze(data)
