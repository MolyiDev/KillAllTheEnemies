local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Squad Bravo's kit (bravoSquad wears it in the tutorial), won for completing missions, any of them
-- (EquipmentCore.MISSION_PIECES).
local data: TData.TEquipment = {
	Id = EEquipmentIds.BravoVest,
	Name = "Bravo Vest",
	Enabled = true,
	Slot = "Torso",
	Rarity = "Common",
	Description = "Squad Bravo's armor. Claws skid right off the plates.",
	Stats = { { Stat = "Armor", Value = 0.1 } },
	ModelName = "BravoVest",
	Material = "Metal",
	Icon = EIcons.LookBravoVest,
	Colors = { "Armor", "Suit", "Trim", "Lights" },
	MissionChance = 0.1,
}

return table.freeze(data)
