local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.FrostFeather,
	Name = "Ice Feather",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicFrostFeather,
	ModelName = "FrostFeather",
	Description = "{n}% of hits chill monsters",
	PercentScale = 100,
	Kind = "Proc",
	Numbers = {
		Value = 0.05,
		PerCopy = 0.03,
		Most = 1,
		Strength = 0.34,
	},
	Debuff = "Chill",
}

return table.freeze(data)
