local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.VaultGuard,
	Name = "Gold Lock",
	Enabled = true,
	Shards = { EShardsIds.Armored, EShardsIds.Boss },
	Icon = EIcons.PotionVaultGuard,
	Description = "Tastes of old coins. Armored up, a faster gun, a bigger cut of every kill, and a quicker ultimate.",
}

return table.freeze(data)
