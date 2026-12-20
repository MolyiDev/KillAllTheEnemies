local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.SecondWind,
	Name = "Quick Feet",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Fast },
	Icon = EIcons.PotionSecondWind,
	Description = "Fizzy and bright. Your wounds close while your feet pick up the pace.",
}

return table.freeze(data)
