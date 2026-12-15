local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.Boombox,
	Name = "Boombox",
	Enabled = true,
	ModelName = "Boombox",
	Icon = EIcons.WeaponBoombox,
	Rarity = "Legendary",
	Tier = 2,
	Price = 4200,
	IsBlackMarket = true,
	Kinds = { "Sound" },
	-- Every shot is one beat (BoomboxCore): a ring out to SplashRadius round the holder's feet, each body it passes taking
	-- Damage and slowed a moment; every 4th the bass drop, wider and harder, shoving what it leaves standing out by
	-- Knockback. A beat every half second: 120 to the minute.
	-- Balance.md section 3 (2026-12-03): 2.75 between the Auto Shotgun's 2.64 and the Assault Rifle's 2.85. A ring hits
	-- every body queued at the feet, so past 20 a beat its score hardly moves (3.2 to 3.5 at 20 to 50) and a small blow
	-- places it: 14 within 10 studs, the drop 2.5 times that within 16. A boss takes BoomboxCore's BOSS_SCALE of it.
	Damage = 13,
	Spell = "Beat",
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 40,
	Pierce = 0,
	HitRadius = 0.5,
	SplashRadius = 10,
	Knockback = 6,
	Length = 4.2,
	IsPixelArt = true,
	Hold = "Shoulder",
	-- Under the base (BlockyPack/bake.py), where the one hand carrying it on the shoulder is: posed by boomboxMotion.
	Hands = { Right = Vector2.new(0.597, 0), Left = Vector2.new(0.597, 0) },
	Barrel = 0.603,
	HasCasing = false,
	-- A beat thumps the view; the drop shakes it (BoomboxController).
	RecoilDeg = 0.3,
	Shake = 0,
}

return table.freeze(data)
