local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TRelic = {
	Id = ERelicsIds.BoneHourglass,
	Name = "Bone Timer",
	Enabled = true,
	Rarity = ERarities.Rare,
	Icon = EIcons.RelicBoneHourglass,
	ModelName = "BoneHourglass",
	Description = "Abilities recharge {n}% faster",
	PercentScale = 100,
	Stats = {
		{ Stat = "Haste", Value = 0.08, PerCopy = 0.06 },
	},
}

return table.freeze(data)
