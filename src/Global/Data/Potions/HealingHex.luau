local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.HealingHex,
	Name = "Heart Brew",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Magic },
	Icon = EIcons.PotionHealingHex,
	Description = "Warm, then tingling. You mend as you fight, and your abilities come back sooner.",
}

return table.freeze(data)
