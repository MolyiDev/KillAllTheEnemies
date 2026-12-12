local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.M16,
	Name = "Assault Rifle",
	Enabled = true,
	ModelName = "M16",
	Icon = EIcons.WeaponM16,
	Rarity = "Common",
	Tier = 3,
	Price = 0,
	Kinds = { "Bullet" },
	Damage = 24,
	FireInterval = 0.15,
	Pellets = 1,
	SpreadDeg = 0.6,
	Range = 300,
	Pierce = 1,
	HitRadius = 0.45,
	Length = 4.1,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.314, 0.364), Left = Vector2.new(0.685, 0.615) },
	Barrel = 0.666,
	Sound = "StarterRifle",
	RecoilDeg = 0.89,
}

return table.freeze(data)
