local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.M107,
	Name = "Heavy Sniper",
	Enabled = true,
	ModelName = "M107",
	Icon = EIcons.WeaponM107,
	Rarity = "Uncommon",
	Tier = 4,
	Price = 12000,
	Kinds = { "Bullet" },
	Damage = 620,
	FireInterval = 0.6,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 500,
	Pierce = 5,
	HitRadius = 2.0,
	Length = 5.6,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.234, 0.227), Left = Vector2.new(0.518, 0.493) },
	Barrel = 0.575,
	Sound = "HeavySniper",
	RecoilDeg = 3.2,
}

return table.freeze(data)
