local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Ak47,
	Name = "AK-47",
	Enabled = true,
	ModelName = "Ak47",
	Icon = EIcons.WeaponAk47,
	Rarity = "Uncommon",
	Tier = 3,
	Price = 4000,
	Kinds = { "Bullet" },
	Damage = 54,
	FireInterval = 0.16,
	Pellets = 1,
	SpreadDeg = 1.0,
	Range = 300,
	Pierce = 2,
	HitRadius = 0.45,
	Length = 4.1,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.306, 0.385), Left = Vector2.new(0.649, 0.654) },
	Barrel = 0.712,
	Sound = "Ak",
	ReleaseSound = "AkRelease",
	ReleaseDelay = 0.19,
	RecoilDeg = 1.1,
}

return table.freeze(data)
