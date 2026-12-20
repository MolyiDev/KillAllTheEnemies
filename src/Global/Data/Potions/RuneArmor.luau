local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TPotion = {
	Id = EPotionsIds.RuneArmor,
	Name = "Rune Armor",
	Enabled = true,
	Shards = { EShardsIds.Armored, EShardsIds.Magic },
	Icon = EIcons.PotionRuneArmor,
	Description = "Crunchy going down. A harder shell, and abilities back sooner.",
}

return table.freeze(data)
