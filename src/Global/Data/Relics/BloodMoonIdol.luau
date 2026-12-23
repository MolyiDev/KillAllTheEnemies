local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.BloodMoonIdol,
	Name = "Blood Moon",
	Enabled = true,
	Rarity = ERarities.Legendary,
	Icon = EIcons.RelicBloodMoonIdol,
	ModelName = "BloodMoonIdol",
	Description = "After your Ultimate, every other relic counts one more copy for {n} seconds",
	PercentScale = 1,
	Kind = "Idol",
	Numbers = {
		Value = 20,
		PerCopy = 10,
	},
}

return table.freeze(data)
