local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The daily rewards' day 14: a giant's horn slung across the back, its bell over the left shoulder. Five marks cut in it light as its wearer
-- kills, and it blows by itself (TricksCore.TRICKS.WarCall).
local data: TData.TEquipment = {
	Id = EEquipmentIds.WarHorn,
	Name = "War Horn",
	Enabled = true,
	Slot = "Accessory",
	Rarity = "Epic",
	Description = "Nobody blows it. It blows when it's had enough.",
	Stats = {},
	Trick = "WarCall",
	ModelName = "WarHorn",
	Material = "Bone",
	Icon = EIcons.LookWarHorn,
	-- On the back and across the chest: a hat or a cape of the avatar's stays.
	OverAccessories = true,
	IsDailyPrize = true,
}

return table.freeze(data)
