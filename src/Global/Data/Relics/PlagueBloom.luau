local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.PlagueBloom,
	Name = "Plague Bloom",
	Enabled = true,
	Rarity = ERarities.Legendary,
	Icon = EIcons.RelicPlagueBloom,
	Description = "Your poison grows the longer it stays, up to {n}% stronger after 6 seconds",
	PercentScale = 100,
	Stats = {
		{ Stat = "PoisonRamp", Value = 1.5, PerCopy = 0.5 },
	},
}

return table.freeze(data)
