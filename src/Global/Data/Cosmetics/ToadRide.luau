local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Mandrake bundle's toad (toadRide; ShopCore's BogMonsterBundle), which only it gives.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.ToadRide,
	Name = "Toad Ride",
	Enabled = true,
	Place = "Movement",
	Rarity = "Rare",
	Description = "Ride a giant toad. It hops everywhere and splashes as it lands.",
	Movement = "ToadRide",
	Picture = EIcons.ToadRide,
}

return table.freeze(data)
