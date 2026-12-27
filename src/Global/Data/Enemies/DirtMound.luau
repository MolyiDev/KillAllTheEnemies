local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The treasure hunt's dirt mound (EventsService/Kinds/Hunt): a pile of stud dirt a player digs out by shooting it from
-- near (HitReach), one in a few with a Wooden Chest buried under it. It never moves or strikes; its health is a boss
-- summon's (the wave's and the party's). Drawn by EventsController.Hunt as stud parts, never as a rig. Its kill pays
-- nothing (Tags.Cursed): its chest does. Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.DirtMound,
	Name = "Dirt Mound",
	Enabled = true,
	Description = "A pile of dirt. Some hide a chest: dig them out from up close.",
	ModelName = "DirtMound",
	AnimationSet = "EggSac",
	-- Its own dirt thud in place of the zombies' flesh hit, and no gore on the blow that digs it out (its dig is
	-- EventsController.Hunt's HuntDig / HuntEmpty).
	Sounds = { Group = "Events", Hit = "MoundHit", IsBloodless = true },
	-- Its dirt (EventsController.Hunt's PIECES), for the chips a blow knocks off it.
	Pieces = {
		Of = "Earth",
		Bricks = {
			Color3.fromRGB(76, 61, 50),
			Color3.fromRGB(127, 104, 81),
			Color3.fromRGB(104, 84, 67),
		},
		Hero = Color3.fromRGB(127, 104, 81),
	},
	-- Its aim (EnemiesCore.AimShape, from this with no rig): the mound's base, 9 across, and 6.5 tall, which the
	-- shots go into as it shrinks. Monsters route round its foot (EventsService/Kinds/Hunt's FOOT_RADIUS walls the nav
	-- grid).
	CollisionSize = Vector3.new(9, 6.5, 9),
	Mass = 1000,
	-- About 2 s of the gun held at its wave with the average hand: a hunt of six to twenty is a short dig each.
	BaseMaxHealth = 128,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
	-- Dug only from up close: a player farther than this is told to come nearer. Its edge on the floor is a picture
	-- drawn for this number (Assets/effects/reach/reach_arc.py, huntFx's): change both.
	HitReach = 24,
}

return table.freeze(data)
