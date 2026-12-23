local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GiantsClub,
	Name = "Giant's Club",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicGiantsClub,
	ModelName = "GiantsClub",
	Description = "{n}% of hits deal 10x damage",
	PercentScale = 100,
	Kind = "Club",
	Numbers = {
		Value = 0.03,
		PerCopy = 0.015,
		Most = 0.2,
		Scale = 10,
	},
}

return table.freeze(data)
