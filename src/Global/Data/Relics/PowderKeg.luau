local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.PowderKeg,
	Name = "Boom Barrel",
	Enabled = true,
	Rarity = ERarities.Legendary,
	Icon = EIcons.RelicPowderKeg,
	ModelName = "PowderKeg",
	Description = "Every 10th kill explodes. Every {n}th explosion you cause is bigger and deals 5x damage",
	PercentScale = 1,
	Kind = "Keg",
	Numbers = {
		Value = 10,
		PerCopy = -2,
		Most = 4,
		Scale = 5,
		Radius = 10,
		-- An explosion of its own every so many kills, for the whole of the body's health, so it does something for a
		-- holder with no Blast weapon and no other relic that bursts.
		Kills = 10,
		KillRadius = 8,
	},
}

return table.freeze(data)
