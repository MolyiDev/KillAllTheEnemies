local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Starter Pack's (ShopCore): the stall's robot butler made small, floating by his wearer's shoulder
-- (EquipmentWearController/MiniGoober) and serving them what they need.
local data: TData.TEquipment = {
	Id = EEquipmentIds.MiniGoober,
	Name = "Mini GOOBER",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Epic",
	Description = "A pocket-sized butler who worries about you. He keeps everything under his hat.",
	Stats = { { Stat = "KillGold", Value = 0.1 } },
	Trick = "Service",
	ModelName = "MiniGoober",
	Material = "Metal",
	Icon = EIcons.LookMiniGoober,
	-- He floats beside the body: nothing of the avatar's is under him.
	OverAccessories = true,
	Colors = { "Suit", "Shell", "Gold", "Light" },
	Glow = "Light",
}

return table.freeze(data)
