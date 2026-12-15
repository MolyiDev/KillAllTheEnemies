local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.HandCrossbow,
	Name = "Hand Crossbow",
	Enabled = true,
	ModelName = "HandCrossbow",
	Icon = EIcons.WeaponHandCrossbow,
	Rarity = "Legendary",
	Tier = 1,
	Price = 1750,
	IsBlackMarket = true,
	Kinds = { "Bullet", "Blast" },
	-- Balance.md section 3 (2026-12-03): 1.40 between the Fireball's 1.15 and the Spatula's 1.43, as each tier's
	-- Legendary sits just under its Mythic, 59 a second into a boss. Its worth is the stack: four bolts in one body (the
	-- fuse outlasts four shots) blow 8 studs wide, past the Fireball's 6, where one alone blows 3.5. A bigger bolt hit
	-- scored less: it kills the body before its stack grows. The first round's 1 s fuse, 3.25 studs and 1 a bolt
	-- reached 5 studs at best, under the Fireball's every shot.
	Damage = 12,
	FireInterval = 0.5,
	Pellets = 1,
	SpreadDeg = 0.4,
	Range = 200,
	Pierce = 0,
	HitRadius = 0.5,
	-- Fast enough to land where it is aimed, slow enough to see the bolt go: a crowd 40 studs off in a quarter second.
	ProjectileSpeed = 170,
	Stick = {
		Fuse = 1.55,
		Damage = 15,
		Radius = 3.5,
		RadiusPerBolt = 1.5,
		MaxBolts = 4,
		Knockback = 4,
	},
	Length = 3.0,
	IsPixelArt = true,
	Hold = "Pistol",
	-- On the pistol grip (BlockyPack/bake.py), the left a little lower: the Pistol hold.
	Hands = { Right = Vector2.new(0.193, 0.397), Left = Vector2.new(0.186, 0.336) },
	Barrel = 0.811,
	-- The string lets go at the latch: nothing is thrown out.
	HasCasing = false,
	RecoilDeg = 1.4,
	-- The shot carries the bolt's zip; the cycle starts as crossbowAction lifts the lever (LIFT_AT), its latch and the
	-- next bolt seated on that motion's beats. The bolts' own sounds are crossbowSounds'.
	Sound = "HandCrossbow",
	CycleSound = "HandCrossbowCycle",
	CycleDelay = 0.13,
}

return table.freeze(data)
