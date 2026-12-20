local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.BountyHunter,
	Name = "Gold Hunter",
	Enabled = true,
	Shards = { EShardsIds.Explosive, EShardsIds.Boss },
	Icon = EIcons.PotionBountyHunter,
	Description = "Bitter, then golden. Bullets hurt more and come faster, kills pay more, your ultimate fills sooner.",
}

return table.freeze(data)
