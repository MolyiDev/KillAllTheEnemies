local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.VampiresKiss,
	Name = "Vampire's Kiss",
	Enabled = true,
	Shards = { EShardsIds.Explosive, EShardsIds.Heavy },
	Description = "Dark and sweet. Harder hits, and every kill puts health back.",
}

return table.freeze(data)
