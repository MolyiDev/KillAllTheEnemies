local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Mandrake's own spitter pods, one on each shoulder with its roots wound down the arm
-- (EquipmentWearController/Spitters): owned with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.SpitterShoulders,
	Name = "Spitter Shoulders",
	Enabled = true,
	Place = "Extra",
	Rarity = "Rare",
	Description = "A hungry spitter pod on each shoulder, its roots twisted down your arms. They snap at every kill.",
	ModelName = "SpitterShoulders",
	Material = "Leather",
	Icon = EIcons.LookSpitterShoulders,
	Colors = { "Head", "Vines", "Leaves", "Sap" },
	Glow = "Sap",
	Class = "Mandrake",
	OverAccessories = true,
}

return table.freeze(data)
