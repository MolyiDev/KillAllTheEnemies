local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.BoarTusk,
	Name = "Boar Tusk",
	Enabled = true,
	Rarity = ERarities.Epic,
	Icon = EIcons.RelicBoarTusk,
	Description = "Up to +%d%% damage as your health falls",
	PercentScale = 100,
	Kind = "Tusk",
	Numbers = {
		Value = 0.5,
		PerCopy = 0.25,
	},
}

return table.freeze(data)
