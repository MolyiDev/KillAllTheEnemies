local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.WispLantern,
	Name = "Ghost Lamp",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicWispLantern,
	ModelName = "WispLantern",
	Description = "Using an ability sets off a burst taking {n}% of the health of monsters around you",
	PercentScale = 100,
	Kind = "Lantern",
	Numbers = {
		Value = 0.15,
		PerCopy = 0.1,
		Most = 0.6,
		Radius = 14,
		BossShare = 0.1,
	},
}

return table.freeze(data)
