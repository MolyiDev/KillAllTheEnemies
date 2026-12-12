local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.GrenadeLauncher,
	Name = "Grenade Launcher",
	Enabled = true,
	ModelName = "GrenadeLauncher",
	Icon = EIcons.WeaponGrenadeLauncher,
	Rarity = "Rare",
	Tier = 3,
	Price = 8000,
	Kinds = { "Blast" },
	-- Balance.md section 3 (2026-12-01): 4.49 between the Sniper's 4.31 and the Minigun's 4.70, as every special sits
	-- between its tier's best plain gun and the next starter (PlanWeapons.md section 2), 214 a second into a boss. Its
	-- worth is the crowd: 8.1 kills a second into 45 bodies, the Sniper's 5.8, and 1.6 into 6, the Sniper's 2.0.
	Damage = 150,
	FireInterval = 0.7,
	Pellets = 1,
	SpreadDeg = 0.6,
	Range = 160,
	Pierce = 0,
	HitRadius = 0.8,
	SplashRadius = 12,
	Knockback = 3,
	-- Over the ground: lobbed onto the aim, leaving 5 degrees over it to a crowd 40 studs off (0.35 s), 8 to one 80 off
	-- (0.6 s, a hump of 3 studs), 11 to one 120 off: near the barrel's line, as the gun is held level at the aim. At
	-- 30 degrees over it (a 0.22 s hang under 120 studs/s² of fall) the grenade went up where the gun did not point.
	ProjectileSpeed = 150,
	-- A clink and a low hop off whatever it lands on that is not a body, then it blows: about 5 studs on past a lob onto
	-- the floor 30 studs off, 7 back off a wall. It meets things fast on this flat a lob (26 studs/s down onto the floor
	-- from head height, 110 into a wall): at Bounce 0.5 it hopped past its fuse and blew in the air 11 studs on, and
	-- came 23 back off a wall toward the shooter.
	Lob = { Gravity = 60, Hang = 0.08, Bounce = 0.2, Slide = 0.25, Fuse = 0.3 },
	Length = 4.4,
	IsPixelArt = true,
	Hold = "Rifle",
	Hands = { Right = Vector2.new(0.334, 0.325), Left = Vector2.new(0.716, 0.278) },
	Barrel = 0.584,
	-- The cases stay in the drum.
	HasCasing = false,
	Sound = "GrenadeLauncher",
	-- Each take starts 0.06 s before its click, on the drum's sixth turned home (gunAction's Cylinder: 0.17 s after
	-- the shot).
	CycleSound = "GrenadeLauncherDrum",
	CycleDelay = 0.11,
	FlightSound = "GrenadeLauncherFlight",
	BounceSound = "GrenadeLauncherBounce",
	BlastSound = "GrenadeLauncherBlast",
	RecoilDeg = 2.4,
	PoseKick = 1.8,
	Shake = 1.0,
}

return table.freeze(data)
