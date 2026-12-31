local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.DoubleBarrel,
	Name = "Double Barrel",
	Enabled = true,
	ModelName = "DoubleBarrel",
	Icon = EIcons.WeaponDoubleBarrel,
	Rarity = "Common",
	Tier = 2,
	Price = 0,
	Kinds = { "Bullet" },
	Damage = 104,
	FireInterval = 0.75,
	Pellets = 8,
	SpreadDeg = 8,
	Range = 100,
	Pierce = 2,
	Knockback = 7,
	HitRadius = 0.3,
	Length = 4,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.25, 0.537), Left = Vector2.new(0.535, 0.654) },
	LeftHandOn = "Break",
	Barrel = 0.818,
	Sound = "TerminatorGun",
	CycleSound = "TerminatorGunPump",
	RecoilDeg = 1.8,
	PoseKick = 3.2,
}

return table.freeze(data)
