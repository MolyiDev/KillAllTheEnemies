local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Squad Bravo's kit (bravoSquad wears it in the tutorial), won for completing missions, any of them
-- (EquipmentCore.MISSION_PIECES).
local data: TData.TEquipment = {
	Id = EEquipmentIds.BravoPack,
	Name = "Bravo Pack",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Common",
	Description = "Squad Bravo's radio. It calls in extra Gold for every kill.",
	Stats = { { Stat = "KillGold", Value = 0.2 } },
	ModelName = "BravoPack",
	Material = "Metal",
	Icon = EIcons.LookBravoPack,
	Colors = { "Armor", "Suit", "Trim", "Lights" },
	MissionChance = 0.1,
}

return table.freeze(data)
