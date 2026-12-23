local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.PlagueBloom,
	Name = "Poison Flower",
	Enabled = true,
	Rarity = ERarities.Legendary,
	Icon = EIcons.RelicPlagueBloom,
	ModelName = "PlagueBloom",
	Description = "15% of hits poison monsters, and your poison grows up to {n}% stronger after 6 seconds",
	PercentScale = 100,
	Stats = {
		{ Stat = "PoisonRamp", Value = 1.5, PerCopy = 0.5 },
	},
	-- A poison of its own, so it does something for a holder with no other (it is one in four of the Legendaries, and a
	-- boss's chest gives one).
	Kind = "Proc",
	Numbers = {
		Value = 0.15,
		PerCopy = 0,
		Strength = 0.01,
	},
	Debuff = "Poison",
}

return table.freeze(data)
