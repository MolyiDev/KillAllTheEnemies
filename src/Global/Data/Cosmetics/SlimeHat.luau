local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Slime's own mark, a small live slime on the head (EquipmentWearController/SlimeHat): every Slime owns it with the
-- class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.SlimeHat,
	Name = "Slime Hat",
	Enabled = true,
	Place = "Head",
	Rarity = "Common",
	Description = "A little slime that lives on your head. It wobbles, blinks and looks around with you.",
	ModelName = "SlimeHat",
	Material = "Leather",
	Icon = EIcons.LookSlimeHat,
	Colors = { "Jelly", "Light", "Cheeks" },
	Glow = "Light",
	Class = "Slime",
}

return table.freeze(data)
