local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Dragunov,
	Name = "Sniper",
	Enabled = true,
	ModelName = "Dragunov",
	Icon = EIcons.WeaponDragunov,
	Rarity = "Uncommon",
	Tier = 3,
	Price = 7000,
	Kinds = { "Bullet" },
	Damage = 168,
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0.2,
	Range = 500,
	Pierce = 3,
	HitRadius = 0.8,
	Length = 5.3,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.208, 0.308), Left = Vector2.new(0.508, 0.566) },
	Barrel = 0.62,
	Sound = "Sniper",
	RecoilDeg = 2.0,
}

return table.freeze(data)
