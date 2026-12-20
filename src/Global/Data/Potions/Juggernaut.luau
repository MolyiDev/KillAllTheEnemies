local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.Juggernaut,
	Name = "Big Tank",
	Enabled = true,
	Shards = { EShardsIds.Explosive, EShardsIds.Armored },
	Icon = EIcons.PotionJuggernaut,
	Description = "Heavy as a brick. Hit harder, take less: walk straight through them.",
}

return table.freeze(data)
