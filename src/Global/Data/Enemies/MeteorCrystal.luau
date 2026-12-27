local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The meteor shower's crystal (EventsService/Kinds/Meteor): a cluster of crystal a meteor leaves in its crater, mined
-- by shooting it from near (HitReach, about its burst's reach: mining it is standing where it will burst), each step of
-- its health spilling Gold and Gems to whoever mined it, until it bursts on its fuse. It never moves or strikes; its
-- health is a boss summon's (the wave's and the party's). Drawn by EventsController.Meteor as stud parts, never as a
-- rig. Its kill pays nothing (Tags.Cursed): the event pays its steps and its last bonus. Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.MeteorCrystal,
	Name = "Meteor Crystal",
	Enabled = true,
	Description = "Left by a falling meteor. Mine it from up close before it bursts.",
	ModelName = "MeteorCrystal",
	AnimationSet = "EggSac",
	-- Its own glassy hit in place of the zombies' flesh one; not flesh, so its mining out plays no gore under
	-- EventsController.Meteor's CrystalMined.
	Sounds = { Group = "Events", Hit = "CrystalHit", IsBloodless = true },
	-- Its crystal's three colours (meteorLayouts' colourways), for the chips a blow knocks off it.
	Pieces = {
		Of = "Crystal",
		Hue = Color3.fromRGB(168, 96, 255),
		Bricks = {
			Color3.fromRGB(168, 96, 255),
			Color3.fromRGB(220, 190, 255),
			Color3.fromRGB(168, 96, 255),
		},
		Hero = Color3.fromRGB(220, 190, 255),
	},
	-- Its aim (EnemiesCore.AimShape, from this with no rig): the cluster's body, 6 across and 8 tall (its middle prism's
	-- point stands over 10), which the shots go into as it shrinks. Monsters route round its foot
	-- (EventsService/Kinds/Meteor's FOOT_RADIUS walls the nav grid).
	CollisionSize = Vector3.new(6, 8, 6),
	Mass = 1000,
	-- About 2.5 s of the gun held at its wave with the average hand: a shower's few crystals are each a short dig
	-- against a fuse of about 13 s.
	BaseMaxHealth = 158,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
	-- Mined only from within its burst (EventsService/Kinds/Meteor's BURST_RADIUS, 15): a player farther is told to
	-- come nearer. Its edge on the floor is a picture drawn for this number (Assets/effects/reach/reach_arc.py,
	-- meteorFx's): change both.
	HitReach = 15,
}

return table.freeze(data)
