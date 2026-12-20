local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.IronHide,
	Name = "Iron Skin",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Armored },
	Icon = EIcons.PotionIronHide,
	Description = "Thick as mud. Blows glance off you, and what gets through heals over.",
}

return table.freeze(data)
