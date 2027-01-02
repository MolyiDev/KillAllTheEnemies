local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Dragon's own tail (EquipmentWearController/DragonTail), calm whatever happens: every Dragon owns it with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DragonTail,
	Name = "Dragon Tail",
	Enabled = true,
	Place = "Extra",
	Rarity = "Mythic",
	Description = "A heavy scaled tail with blades of horn at its end. It follows you slow and calm.",
	ModelName = "DragonTail",
	Material = "Leather",
	Icon = EIcons.LookDragonTail,
	Colors = { "Scales", "Plates", "Horns" },
	Class = "Dragon",
	OverAccessories = true,
}

return table.freeze(data)
