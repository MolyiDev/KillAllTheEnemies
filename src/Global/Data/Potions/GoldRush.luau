local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.GoldRush,
	Name = "Gold Rush",
	Enabled = true,
	Shards = { EShardsIds.Fast, EShardsIds.Boss },
	Icon = EIcons.PotionGoldRush,
	Description = "Bubbles like a jackpot. Quicker feet, a faster gun, more gold, and your ultimate sooner.",
}

return table.freeze(data)
