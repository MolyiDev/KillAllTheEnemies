local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.FireBeetle,
	Name = "Fire Bug",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicFireBeetle,
	ModelName = "FireBeetle",
	Description = "{n}% of hits set monsters on fire",
	PercentScale = 100,
	Kind = "Proc",
	Numbers = {
		Value = 0.08,
		PerCopy = 0.04,
		Most = 1,
		Strength = 0.1,
	},
	Debuff = "Burn",
}

return table.freeze(data)
