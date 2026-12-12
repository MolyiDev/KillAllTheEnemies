local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.RocketLauncher,
	Name = "Rocket Launcher",
	Enabled = true,
	ModelName = "RocketLauncher",
	Icon = EIcons.WeaponRocketLauncher,
	Rarity = "Rare",
	Tier = 4,
	Price = 16000,
	-- Day 7 of the daily rewards' first week; the price stays its worth (its tier's band, its upgrades' cost).
	IsDailyPrize = true,
	Kinds = { "Blast" },
	-- Balance.md section 3 (2026-12-02): 6.42 between the Machine Gun's 6.06 and the Eye Book's 6.60, 550 a second into
	-- a boss. Its worth is the blast's width: at one rocket a second it takes 25 studs (17.5 every 0.6 s was the same
	-- score).
	Damage = 500,
	FireInterval = 1,
	Pellets = 1,
	SpreadDeg = 0.4,
	Range = 260,
	Pierce = 0,
	HitRadius = 0.8,
	SplashRadius = 25,
	Knockback = 4,
	-- Slow enough to watch go, fast enough that a body walking in is still in the blast when it lands.
	ProjectileSpeed = 140,
	Length = 6,
	IsPixelArt = true,
	Hold = "Launcher",
	Hands = { Right = Vector2.new(0.329, 0.431), Left = Vector2.new(0.541, 0.447) },
	Barrel = 0.773,
	-- The rocket is what leaves: nothing is ejected.
	HasCasing = false,
	Sound = "RocketLauncher",
	-- Each take starts 0.28 s before its lock, as the next rocket is pushed in (gunAction's Rocket: seated 0.5 s after
	-- the shot).
	CycleSound = "RocketLauncherReload",
	CycleDelay = 0.22,
	FlightSound = "RocketLauncherFlight",
	BlastSound = "RocketLauncherBlast",
	RecoilDeg = 3.2,
	PoseKick = 2.2,
	Shake = 1.6,
}

return table.freeze(data)
