local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.UndyingFury,
	Name = "Bull Rage",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Explosive },
	Icon = EIcons.PotionUndyingFury,
	Description = "Tastes like smoke. Every bullet bites harder, and you keep getting back up.",
}

return table.freeze(data)
