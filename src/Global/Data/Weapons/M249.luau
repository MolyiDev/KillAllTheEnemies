local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.M249,
	Name = "Machine Gun",
	Enabled = true,
	ModelName = "M249",
	Icon = EIcons.WeaponM249,
	Rarity = "Uncommon",
	Tier = 4,
	Price = 13000,
	Kinds = { "Bullet" },
	Damage = 136,
	FireInterval = 0.1,
	Pellets = 1,
	SpreadDeg = 1.4,
	Range = 300,
	Pierce = 3,
	HitRadius = 0.45,
	Length = 4.6,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.324, 0.392), Left = Vector2.new(0.701, 0.361) },
	Barrel = 0.745,
	Sound = "MachineGun",
	ReleaseSound = "MachineGunRelease",
	RecoilDeg = 0.85,
}

return table.freeze(data)
