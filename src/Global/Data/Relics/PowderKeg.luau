local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.PowderKeg,
	Name = "Powder Keg",
	Enabled = true,
	Rarity = ERarities.Legendary,
	Icon = EIcons.RelicPowderKeg,
	Description = "Every %dth explosion you cause is bigger and deals triple damage",
	PercentScale = 1,
	Kind = "Keg",
	Numbers = {
		Value = 10,
		PerCopy = -2,
		Most = 4,
		Scale = 3,
		Radius = 10,
	},
}

return table.freeze(data)
