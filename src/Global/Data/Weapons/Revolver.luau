local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Revolver,
	Name = "Revolver",
	Enabled = true,
	ModelName = "Revolver",
	Icon = EIcons.WeaponRevolver,
	Rarity = "Uncommon",
	Tier = 1,
	Price = 900,
	Kinds = { "Bullet" },
	-- One ball a body in the first two waves; it goes through nothing, or it passes the dearer guns of its tier.
	Damage = 40,
	FireInterval = 0.55,
	Pellets = 1,
	SpreadDeg = 0.8,
	Range = 300,
	Pierce = 0,
	HitRadius = 0.35,
	Length = 2.1,
	IsPixelArt = true,
	Hold = "Pistol",
	Hands = { Right = Vector2.new(0.181, 0.422), Left = Vector2.new(0.167, 0.348) },
	Barrel = 0.815,
	Sound = "Revolver",
	HasCasing = false,
	RecoilDeg = 1.25,
}

return table.freeze(data)
