local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Squad Bravo's kit (bravoSquad wears it in the tutorial), won for completing missions, any of them
-- (EquipmentCore.MISSION_PIECES).
local data: TData.TEquipment = {
	Id = EEquipmentIds.BravoBoots,
	Name = "Bravo Boots",
	Enabled = true,
	Slot = "Legs",
	Rarity = "Common",
	Description = "Squad Bravo's boots. Made for running at monsters, not away.",
	Stats = { { Stat = "WalkSpeed", Value = 0.05 } },
	ModelName = "BravoBoots",
	Material = "Metal",
	Icon = EIcons.LookBravoBoots,
	Colors = { "Armor", "Suit", "Trim", "Lights" },
	MissionChance = 0.1,
}

return table.freeze(data)
