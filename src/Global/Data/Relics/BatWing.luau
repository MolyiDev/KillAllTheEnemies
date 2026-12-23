local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.BatWing,
	Name = "Bat Wing",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicBatWing,
	ModelName = "BatWing",
	Description = "+{n}% fire rate",
	PercentScale = 100,
	Stats = {
		{ Stat = "FireRate", Value = 0.08, PerCopy = 0.06 },
	},
}

return table.freeze(data)
