local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.ToadVenom,
	Name = "Toad Poison",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicToadVenom,
	ModelName = "ToadVenom",
	Description = "{n}% of hits poison monsters",
	PercentScale = 100,
	Kind = "Proc",
	Numbers = {
		Value = 0.08,
		PerCopy = 0.04,
		Most = 1,
		Strength = 0.01,
	},
	Debuff = "Poison",
}

return table.freeze(data)
