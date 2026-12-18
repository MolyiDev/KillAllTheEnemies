local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gargoyle's own horns, the statue's in pale stone: every Gargoyle owns them with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.StoneHorns,
	Name = "Stone Horns",
	Enabled = true,
	Place = "Head",
	Rarity = "Epic",
	Description = "Two horns of cut stone, straight off a cathedral roof.",
	ModelName = "GargoyleHorns",
	Material = "Bone",
	Icon = EIcons.LookGargoyleHorns,
	Colors = { "Horns" },
	Class = "Gargoyle",
	OverAccessories = true,
}

return table.freeze(data)
