local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.LeechVolley,
	Name = "Life Steal",
	Enabled = true,
	Shards = { EShardsIds.Fast, EShardsIds.Heavy },
	Icon = EIcons.PotionLeechVolley,
	Description = "Sour and sharp. Quicker feet, and every kill heals you.",
}

return table.freeze(data)
