local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Ump45,
	Name = "SMG",
	Enabled = true,
	ModelName = "Ump45",
	Icon = EIcons.WeaponUmp45,
	Rarity = "Uncommon",
	Tier = 2,
	Price = 2000,
	Kinds = { "Bullet" },
	Damage = 12,
	FireInterval = 0.1,
	Pellets = 1,
	SpreadDeg = 1.4,
	Range = 300,
	Pierce = 1,
	HitRadius = 0.45,
	Length = 3.2,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.436, 0.449), Left = Vector2.new(0.866, 0.481) },
	Barrel = 0.738,
	Sound = "Smg",
	ReleaseSound = "SmgRelease",
	RecoilDeg = 0.62,
}

return table.freeze(data)
