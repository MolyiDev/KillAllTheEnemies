local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.Archmage,
	Name = "Archmage",
	Enabled = true,
	Shards = { EShardsIds.Boss, EShardsIds.Magic },
	Icon = EIcons.PotionArchmage,
	Description = "Power in one cup. More gold, a faster gun, and your abilities and ultimate always ready.",
}

return table.freeze(data)
