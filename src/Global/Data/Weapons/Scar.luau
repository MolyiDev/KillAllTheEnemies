local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Scar,
	Name = "SCAR",
	Enabled = true,
	ModelName = "Scar",
	Icon = EIcons.WeaponScar,
	Rarity = "Rare",
	Tier = 3,
	Price = 7500,
	-- The free rewards' prize for every step done (FreeRewardsCore.GRAND); the price stays its worth. Rare since
	-- 2026-12-06 (Balance.md section 3: 4.42, between the Sniper and the Grenade Launcher).
	IsFreeReward = true,
	Kinds = { "Bullet" },
	Damage = 34,
	FireInterval = 0.125,
	Pellets = 1,
	SpreadDeg = 0.6,
	Range = 300,
	Pierce = 1,
	HitRadius = 0.45,
	Length = 3.9,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.235, 0.392), Left = Vector2.new(0.635, 0.653) },
	Barrel = 0.724,
	Sound = "Scar",
	ReleaseSound = "ScarRelease",
	ReleaseDelay = 0.15,
	RecoilDeg = 0.95,
}

return table.freeze(data)
