local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.SlimeBlaster,
	Name = "Slime Blaster",
	Enabled = true,
	ModelName = "SlimeBlaster",
	Icon = EIcons.WeaponSlimeBlaster,
	Rarity = "Mythic",
	Tier = 1,
	-- Its worth in the tier's order, level with the Potion Flask, the tier's other bundle Mythic: the Slime bundle is the
	-- only way to get it (PlanWeapons.md).
	Price = 2100,
	Bundle = "Slime",
	Kinds = { "Blast" },
	-- Placed by Balance.md section 3 level with the Potion Flask, in crowds and into a boss: what a blob does as it lands; the
	-- pop at the third, and all it sets off, is SlimeBlasterCore's (POP times this, within SplashRadius).
	Damage = 13,
	Spell = "Blob",
	FireInterval = 0.4,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 110,
	Pierce = 0,
	HitRadius = 0.6,
	SplashRadius = 5.2,
	Knockback = 2,
	-- A blob is watched all the way: 40 studs in a third of a second.
	ProjectileSpeed = 120,
	-- The unseen Frame's: the gun itself is 2 long and 2.9 tall, and is held by the longest side (its HANDOFF.md).
	Length = 2.95,
	IsPixelArt = true,
	-- Its face, looking out past the camera to the right, as every gun points: side on there is one eye and half a mouth.
	PictureView = { YawDeg = -116, PitchDeg = 12 },
	Hold = "Pistol",
	Hands = { Right = Vector2.new(0.346, 0.187), Left = Vector2.new(0.346, 0.147) },
	Barrel = 0.606,
	HasCasing = false,
}

return table.freeze(data)
