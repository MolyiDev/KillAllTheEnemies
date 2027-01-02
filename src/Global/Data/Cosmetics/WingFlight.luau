local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gargoyle bundle's flight on its wings (BodyPoseController.Glide, winged; ShopCore's GargoyleBundle), which only
-- it gives.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.WingFlight,
	Name = "Gargoyle Flight",
	Enabled = true,
	Place = "Movement",
	Rarity = "Epic",
	Description = "Fly a stud off the ground on beating stone wings. Brings the wings if none are worn.",
	Movement = "WingFlight",
	Icon = EIcons.WingFlight,
	Brings = "Stone Wings",
}

return table.freeze(data)
