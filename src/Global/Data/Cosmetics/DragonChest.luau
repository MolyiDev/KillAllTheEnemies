local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Dragon's own chest (EquipmentWearController/DragonChest): every Dragon owns it with the class. Its fire is drawn up
-- by Fire Breath, and glows in the picked colour.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DragonChest,
	Name = "Dragon Chest",
	Enabled = true,
	Place = "Torso",
	Rarity = "Mythic",
	Description = "Dragon scales with a fire burning behind them. It flares up before you breathe.",
	ModelName = "DragonChest",
	Material = "Leather",
	Icon = EIcons.LookDragonChest,
	Colors = { "Scales", "Plates", "Horns", "Fire" },
	Glow = "Fire",
	Class = "Dragon",
	OverAccessories = true,
}

return table.freeze(data)
