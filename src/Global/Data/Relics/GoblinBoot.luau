local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GoblinBoot,
	Name = "Goblin Boot",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicGoblinBoot,
	ModelName = "GoblinBoot",
	Description = "+{n}% walk speed",
	PercentScale = 100,
	Stats = {
		{ Stat = "WalkSpeed", Value = 0.06, PerCopy = 0.04 },
	},
}

return table.freeze(data)
