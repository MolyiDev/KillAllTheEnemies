local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Witch's bundle's broom ride (rideFx; ShopCore's WitchBundle), which only it gives. A Witch riding no broom is
-- lent one for Midnight Ride.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.BroomRide,
	Name = "Broom Ride",
	Enabled = true,
	Place = "Movement",
	Rarity = "Uncommon",
	Description = "Sit on a broom that hovers over the ground.",
	Movement = "BroomRide",
	Icon = EIcons.LookBroom,
}

return table.freeze(data)
