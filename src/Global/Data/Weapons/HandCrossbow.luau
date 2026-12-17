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
	-- Placed by Balance.md section 3. Its worth is the stack: four bolts in one body (the fuse outlasts four shots)
	-- blow far wider than one alone. A bigger bolt hit scores less: it kills the body before its stack grows.
	Damage = 16,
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
		Damage = 20,
		Radius = 4.5,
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
