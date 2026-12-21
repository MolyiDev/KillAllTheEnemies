local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Every new player's first piece, worn from their first visit: the headset the commander wears in the tutorial.
local data: TData.TEquipment = {
	Id = EEquipmentIds.CommanderHeadset,
	Name = "Commander Headset",
	Enabled = true,
	Slot = "Head",
	Rarity = "Common",
	Description = "Your link to the station. It still works, mostly.",
	Stats = { { Stat = "MaxHealth", Value = 20 } },
	ModelName = "CommanderHeadset",
	Material = "Metal",
	Icon = EIcons.LookCommanderHeadset,
	Colors = { "Armor", "Suit", "Trim", "Lights" },
	EarlyUnlock = true,
	-- A band over the head: the avatar's hair and hats stay on under it.
	OverAccessories = true,
}

return table.freeze(data)
