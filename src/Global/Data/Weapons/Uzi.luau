local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Uzi,
	Name = "UZI",
	Enabled = true,
	ModelName = "Uzi",
	Icon = EIcons.WeaponUzi,
	Rarity = "Uncommon",
	Tier = 1,
	Price = 700,
	Kinds = { "Bullet" },
	Damage = 4.3,
	FireInterval = 0.09,
	Pellets = 1,
	SpreadDeg = 1.4,
	Range = 300,
	HitRadius = 0.45,
	Length = 2.7,
	IsPixelArt = true,
	Hold = "Pistol",
	Hands = { Right = Vector2.new(0.327, 0.477), Left = Vector2.new(0.331, 0.423) },
	Barrel = 0.783,
	Sound = "Uzi",
	ReleaseSound = "UziRelease",
}

return table.freeze(data)
