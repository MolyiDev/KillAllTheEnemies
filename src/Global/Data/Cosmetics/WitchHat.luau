local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Witch bundle's hat (ShopCore's StarterPack).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.WitchHat,
	Name = "Witch Hat",
	Slot = "Head",
	Rarity = "Rare",
	Description = "A crooked black hat with a gold buckle and a moon hung from its tip. Every potion tastes better in it.",
	ModelName = "WitchHat",
	Colors = { "Hat", "Ribbon", "Trim" },
}

return table.freeze(data)
