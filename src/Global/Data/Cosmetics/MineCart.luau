local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- A ride made as the Animal Box's are, in no box and never sold: it is day 21's prize of the daily rewards (DailyRewardsCore).
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.MineCart,
	Name = "Mine Cart",
	Enabled = true,
	Place = "Movement",
	Rarity = "Legendary",
	Description = "Drive a mine cart full of Gems. It tips onto two wheels when you turn and throws sparks.",
	Movement = "MineCart",
	Animal = "MineCart",
	OverAccessories = true,
	IsDailyPrize = true,
	Picture = EIcons.MineCart,
}

return table.freeze(data)
