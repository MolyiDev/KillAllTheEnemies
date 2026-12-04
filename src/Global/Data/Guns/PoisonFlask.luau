local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EGunsIds = require(ReplicatedStorage.Types.Enums.Data.EGunsIds)
local TData = require(ReplicatedStorage.Types.TData)

local data: TData.TGun = {
	Id = EGunsIds.PoisonFlask,
	Name = "Poison Flask",
	ModelName = "PoisonFlask",
	Rarity = "Epic",
	Tier = 3,
	Price = 10000,
	Kinds = { "Poison" },
	-- Balance.md section 3 (2026-12-02): 4.60 between the Grenade Launcher's 4.52 and the Lightning Staff's 4.67, 233 a
	-- second into a boss (its break, and a puddle under it all the while). What its break does to everything within
	-- SplashRadius of where it lands; the puddle's ticks are Puddle's (FlaskCore TICK apart: 72 a second).
	Damage = 110,
	Spell = "Flask",
	FireInterval = 0.75,
	Pellets = 1,
	SpreadDeg = 0,
	Range = 120,
	Pierce = 0,
	HitRadius = 0.6,
	SplashRadius = 9,
	Puddle = { Radius = 9, Seconds = 4, Damage = 18 },
	-- Tossed flatter and quicker than the Grenade Launcher's lob (150 over the ground after a 0.08 s hang, falling at
	-- 60), so the tier's two lobs read apart: a crowd 40 studs off in 0.31 s, rising under a stud over the line. No
	-- Bounce: it breaks on the first thing it meets.
	ProjectileSpeed = 160,
	Lob = { Gravity = 70, Hang = 0.06, Bounce = 0, Slide = 0, Fuse = 0 },
	Length = 2,
	IsPixelArt = true,
	-- Its pictures stand it up, stopper on top (its model lies along X with the stopper at -X), and look at the side
	-- with the skull tag (+Z), turned enough to show the flask has depth and from a little above, so the wax's skull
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
