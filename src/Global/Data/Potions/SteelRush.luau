local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.SteelRush,
	Name = "Rocket Run",
	Enabled = true,
	Shards = { EShardsIds.Fast, EShardsIds.Armored },
	Icon = EIcons.PotionSteelRush,
	Description = "Cold and quick. Run faster while your skin turns to plate.",
}

return table.freeze(data)
