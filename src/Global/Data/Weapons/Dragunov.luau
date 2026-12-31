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
	Price = 4700,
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
	Hands = { Right = Vector2.new(0.209, 0.164), Left = Vector2.new(0.5, 0.451) },
	Barrel = 0.531,
	Sound = "Sniper",
	RecoilDeg = 2.0,
}

return table.freeze(data)
