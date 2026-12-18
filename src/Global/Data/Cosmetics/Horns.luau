local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Minotaur's own horns, up and forward: every Minotaur owns them with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.Horns,
	Name = "Horns",
	Enabled = true,
	Place = "Head",
	Rarity = "Legendary",
	Description = "Two bone horns sweeping up and forward. Charge first, ask later.",
	ModelName = "Horns",
	Material = "Bone",
	Icon = EIcons.LookHorns,
	Colors = { "Horn", "Band" },
	Class = "Minotaur",
	OverAccessories = true,
}

return table.freeze(data)
