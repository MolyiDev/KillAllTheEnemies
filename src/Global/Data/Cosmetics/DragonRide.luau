local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Dragon bundle's young dragon (Utils/dragonRide; ShopCore's DragonBundle), which only it gives.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DragonRide,
	Name = "Dragon Ride",
	Enabled = true,
	Place = "Movement",
	Rarity = "Mythic",
	Description = "Ride a young dragon. It gallops, leaps on its wings and breathes a little fire when you stand still.",
	Movement = "DragonRide",
	Picture = EIcons.DragonRide,
}

return table.freeze(data)
