local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.TwinPistols,
	Name = "Twin Pistols",
	Enabled = true,
	ModelName = "TwinPistols",
	Icon = EIcons.WeaponTwinPistols,
	Rarity = "Rare",
	Tier = 1,
	Price = 1200,
	Kinds = { "Bullet" },
	-- Right, left, right: one pistol a shot (PairController).
	Damage = 16,
	FireInterval = 0.225,
	Pellets = 1,
	SpreadDeg = 1,
	Range = 300,
	Pierce = 0,
	HitRadius = 0.4,
	Length = 3.2,
	RecoilDeg = 1.1,
	Sound = "TwinPistols",
	IsPixelArt = true,
	Hold = "Pair",
	-- Each hand's own place is its kind's (Client/Utils/pairKinds): these are the unseen Frame's.
	Hands = { Right = Vector2.new(0.2, 0.5), Left = Vector2.new(0.2, 0.5) },
	Barrel = 0.5,
}

return table.freeze(data)
