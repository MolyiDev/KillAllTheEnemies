local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gargoyle's own tail (EquipmentWearController/GargoyleTail), curled up behind into its blade: every Gargoyle owns
-- it with the class. Its amber glows in the picked colour.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.StoneTail,
	Name = "Stone Tail",
	Enabled = true,
	Place = "Extra",
	Rarity = "Epic",
	Description = "A long stone tail that coils, curls and cracks like a whip.",
	ModelName = "GargoyleTail",
	Material = "Bone",
	Icon = EIcons.LookGargoyleTail,
	Colors = { "Tail", "Spikes", "Gems" },
	Glow = "Gems",
	Class = "Gargoyle",
	OverAccessories = true,
}

return table.freeze(data)
