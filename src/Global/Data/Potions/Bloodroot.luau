local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.Bloodroot,
	Name = "Bloodroot",
	Enabled = true,
	Shards = { EShardsIds.Basic, EShardsIds.Heavy },
	Description = "Earthy and warm. Kills feed you, and you mend on your own between them.",
}

return table.freeze(data)
