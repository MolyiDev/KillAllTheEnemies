local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.BoneWard,
	Name = "Bone Ward",
	Enabled = true,
	Shards = { EShardsIds.Armored, EShardsIds.Heavy },
	Description = "Chalky and strong. Less damage taken, and kills patch you up.",
}

return table.freeze(data)
