local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Dragon's own wings (EquipmentWearController/DragonWings): every Dragon owns them with the class. Folded, they open
-- for a jump, a fall and a cast; a movement that flies beats them.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DragonWings,
	Name = "Dragon Wings",
	Enabled = true,
	Place = "Extra",
	Rarity = "Mythic",
	Description = "Great leather wings. They fold on your back and burst open when you jump, fall or use fire.",
	ModelName = "DragonWings",
	Material = "Leather",
	Icon = EIcons.LookDragonWings,
	Colors = { "Skin", "Scales", "Bones", "Claws" },
	HasWings = true,
	Class = "Dragon",
	OverAccessories = true,
}

return table.freeze(data)
