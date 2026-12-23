local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GolemPebble,
	Name = "Rock Head",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicGolemPebble,
	ModelName = "GolemPebble",
	Description = "+{n} max health, and your defenses get +{n}% health",
	PercentScale = 1,
	Stats = {
		-- The health is for the classes with no defenses (all but the Gargoyle and the Mandrake).
		{ Stat = "MaxHealth", Value = 15, PerCopy = 15 },
		{ Stat = "DefenseHealth", Value = 0.15, PerCopy = 0.15 },
	},
}

return table.freeze(data)
