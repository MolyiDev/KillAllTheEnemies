local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.UndyingFury,
	Name = "Undying Fury",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Explosive },
	Description = "Tastes like smoke. Every bullet bites harder, and you keep getting back up.",
}

return table.freeze(data)
