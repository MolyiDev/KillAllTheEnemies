local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- Of the Animal Box (PlanCosmeticBoxes.md).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.PocketSpider,
	Name = "Pocket Spider",
	Enabled = true,
	Place = "Extra",
	Rarity = "Rare",
	Description = "A small spider that lives on your shoulders. It waves at coins and hides from bosses.",
	Animal = "PocketSpider",
	Material = "Cloth",
	OverAccessories = true,
	Picture = EIcons.PocketSpider,
}

return table.freeze(data)
