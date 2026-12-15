local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.TriggerStorm,
	Name = "Trigger Storm",
	Enabled = true,
	Shards = { EShardsIds.Fast, EShardsIds.Explosive },
	Description = "Crackles on the tongue. Hit harder and never stop moving.",
}

return table.freeze(data)
