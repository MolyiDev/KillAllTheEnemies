local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Witch's own hat: every Witch owns it with the class.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.WitchHat,
	Name = "Witch Hat",
	Enabled = true,
	Place = "Head",
	Rarity = "Rare",
	Description = "A crooked black hat with a gold buckle and a moon hung from its tip. Every potion tastes better in it.",
	ModelName = "WitchHat",
	Material = "Cloth",
	Icon = EIcons.LookWitchHat,
	Colors = { "Hat", "Ribbon", "Trim" },
	Class = "Witch",
}

return table.freeze(data)
