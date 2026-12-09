local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

-- The Lich bundle's aura (ShopCore's LichBundle): the soul fire every Lich once wore, now worn by whoever picks it.
local data: TData.TCosmetic = {
	Id = ECosmeticsIds.LichAura,
	Name = "Lich Aura",
	Enabled = true,
	Place = "Aura",
	Rarity = "Mythic",
	Description = "Cold violet soul fire off the body and both hands over a dark mist at the feet. The dead walk with whoever wears it.",
	Aura = "Lich",
	Picture = EIcons.PassiveDoom,
	PaintPicture = EIcons.PassiveDoomWhite,
	-- auraPaint's Lich families: the violet fire, then the blue souls.
	Colors = { "Fire", "Souls" },
}

return table.freeze(data)
