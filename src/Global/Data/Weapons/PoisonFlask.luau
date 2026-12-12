local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EWeaponsIds.PoisonFlask,
	Name = "Potion Flask",
	Enabled = true,
	ModelName = "PoisonFlask",
	Icon = EIcons.WeaponPoisonFlask,
	Rarity = "Mythic",
	Tier = 1,
	-- Its worth in the tier's order, over the Spatula's as a bundle's Mythic is over its tier's Gems Mythic: the Witch's
	-- bundle is the only way to get it (PlanWeapons.md's opening).
	Price = 2100,
	Bundle = "Witch",
	Kinds = { "Poison" },
	-- Balance.md section 3 (2026-12-09, Mythic): 1.44, level with the Spatula's 1.43, five potions in a shuffled bag
	-- and the big one every 8th (FlaskCore). The potions' debuffs carry much of it, so the break and the puddle are far
	-- under the plain flask's (21 and 3: 1.33). What its break does to everything within SplashRadius of where it
	-- lands; the puddle's ticks are Puddle's (FlaskCore TICK apart: 6.4 a second). FlaskCore.Throw grows both for the
	-- big potion.
	Damage = 12,
	Spell = "Flask",
	FireInterval = 0.8,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 120,
	Pierce = 0,
	HitRadius = 0.6,
	SplashRadius = 5,
	Puddle = { Radius = 5, Seconds = 3, Damage = 1.6 },
	-- Tossed flatter and quicker than the Grenade Launcher's lob (150 over the ground after a 0.08 s hang, falling at
	-- 60), so the two lobs read apart: a crowd 40 studs off in 0.31 s, rising under a stud over the line. No Bounce: it
	-- breaks on the first thing it meets.
	ProjectileSpeed = 160,
	Lob = { Gravity = 70, Hang = 0.06, Bounce = 0, Slide = 0, Fuse = 0 },
	Length = 2,
	IsPixelArt = true,
	-- Its pictures stand it up, stopper on top (its model lies along X with the stopper at -X), and look at the side
	-- with the tag (+Z), turned enough to show the flask has depth and from a little above, so the wax's skull
	-- on the stopper shows too. A negative yaw faces it right, as every gun does.
	PictureView = { YawDeg = -20, PitchDeg = 10, RollDeg = 90 },
	Hold = "Throw",
	-- Both on the belly's middle (BlockyPack/bake.py): held in one hand, posed by flaskMotion.
	Hands = { Right = Vector2.new(0.275, 0.527), Left = Vector2.new(0.275, 0.527) },
	Barrel = 0.527,
	-- A throw nudges the view; its break shakes it by how near it is (FlaskController).
	RecoilDeg = 0.4,
	Shake = 0,
}

return table.freeze(data)
