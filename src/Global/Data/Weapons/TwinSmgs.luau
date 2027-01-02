local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.TwinSmgs,
	Name = "Twin SMGs",
	Enabled = true,
	ModelName = "TwinSmgs",
	Icon = EIcons.WeaponTwinSmgs,
	Rarity = "Epic",
	Tier = 2,
	Price = 3600,
	IsBlackMarket = true,
	Kinds = { "Bullet" },
	-- Each hand its own monster (TGunPair.IsSplit): with one body there both are on it, so it is strong on a boss.
	Pair = { IsSplit = true },
	Damage = 16,
	FireInterval = 0.0667,
	Pellets = 1,
	SpreadDeg = 2,
	Range = 300,
	Pierce = 0,
	HitRadius = 0.4,
	Length = 3.9,
	RecoilDeg = 0.45,
	Sound = "TwinSmgs",
	ReleaseSound = "TwinSmgsRelease",
	ReleaseDelay = 0.12,
	IsPixelArt = true,
	Hold = "Pair",
	-- Each hand's own place is its kind's (Client/Utils/pairKinds): these are the unseen Frame's.
	Hands = { Right = Vector2.new(0.2, 0.5), Left = Vector2.new(0.2, 0.5) },
	Barrel = 0.5,
}

return table.freeze(data)
