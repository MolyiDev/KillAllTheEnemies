local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.GhostCandle,
	Name = "Ghost Candle",
	Enabled = true,
	Rarity = ERarities.Legendary,
	Icon = EIcons.RelicGhostCandle,
	ModelName = "GhostCandle",
	Description = "A blow that would down you leaves you at half health instead ({n} a run)",
	PercentScale = 1,
	Kind = "Candle",
	Numbers = {
		Value = 1,
		PerCopy = 1,
		Share = 0.5,
		Radius = 14,
		Push = 18,
	},
}

return table.freeze(data)
