local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.FleaJar,
	Name = "Bug Jar",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicFleaJar,
	ModelName = "FleaJar",
	Description = "Monsters that die burning or poisoned pass it on to {n} nearby",
	PercentScale = 1,
	Kind = "Fleas",
	Numbers = {
		Value = 1,
		PerCopy = 1,
		Most = 8,
		Radius = 10,
	},
}

return table.freeze(data)
