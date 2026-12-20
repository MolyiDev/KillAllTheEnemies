local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.GoldenPulse,
	Name = "Gold Beat",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Boss },
	Icon = EIcons.PotionGoldenPulse,
	Description = "Glitters going down. You heal as you fight, shoot faster, earn more, and your ultimate fills sooner.",
}

return table.freeze(data)
