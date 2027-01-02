local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Dragon bundle's accessory (PlanEquipment.md section 6): a small chest that flies beside its wearer on a dragon's wings, filled by the
-- monsters that pay them (TricksCore.TRICKS.Hoard). No Drop: no boss has it.
local data: TData.TEquipment = {
	Id = EEquipmentIds.DragonHoard,
	Name = "Dragon's Hoard",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Mythic",
	Description = "A treasure chest with a dragon's wings and a dragon's greed. When it can't hold one more coin, it throws them all back.",
	Stats = { { Stat = "FireDamage", Value = 0.1 } },
	Trick = "Hoard",
	ModelName = "DragonHoard",
	Material = "Metal",
	Icon = EIcons.LookDragonHoard,
	Colors = { "Scales", "Frame", "Gold", "Horn", "Fire" },
}

return table.freeze(data)
