local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Dragon bundle's flight on its own wings (Utils/dragonFlight; ShopCore's DragonBundle), which only it gives.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.DragonFlight,
	Name = "Dragon Flight",
	Enabled = true,
	Place = "Movement",
	Rarity = "Mythic",
	Description = "Lie into the wind and fly on your own dragon wings. Brings the wings if none are worn.",
	Movement = "DragonFlight",
	Icon = EIcons.DragonFlight,
	Brings = "Dragon Wings",
}

return table.freeze(data)
