local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GolemPebble,
	Name = "Golem Pebble",
	Enabled = true,
	Rarity = ERarities.Common,
	Icon = EIcons.RelicGolemPebble,
	Description = "Your defenses get +%d%% health",
	PercentScale = 100,
	Stats = {
		{ Stat = "DefenseHealth", Value = 0.2, PerCopy = 0.2 },
	},
}

return table.freeze(data)
