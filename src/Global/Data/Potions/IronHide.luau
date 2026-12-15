local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.IronHide,
	Name = "Iron Hide",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Armored },
	Description = "Thick as mud. Blows glance off you, and what gets through heals over.",
}

return table.freeze(data)
