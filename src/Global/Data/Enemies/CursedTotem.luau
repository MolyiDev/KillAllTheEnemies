local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Cursed Totem event (EventsService): a totem that falls out of the sky into a crater and raises stronger monsters
-- round it until it is broken. It never moves or strikes; its health is a boss summon's (the wave's and the party's).
-- Drawn by EventsController.Totem from ReplicatedStorage.Models.Events.CursedTotem (a plain block until that is in),
-- never as a rig. Its kill and its monsters' pay nothing (Tags.Cursed). Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.CursedTotem,
	Name = "Cursed Totem",
	Enabled = true,
	Description = "Crashes down and raises stronger monsters until it is broken.",
	ModelName = "CursedTotem",
	AnimationSet = "EggSac",
	-- Its own stone hit in place of the zombies' flesh one (EventsController.Totem plays the rest of its cues), silent
	-- (the palette's) until Sounds.Events.TotemHit ships.
	Sounds = { Group = "Events", Hit = "TotemHit" },
	-- Its model's stone, bone and basalt (Assets/models/Events/CursedTotem/totem.py's MATERIALS), for the chips a blow
	-- knocks off it.
	Pieces = {
		Of = "Stone",
		Bricks = {
			Color3.fromRGB(98, 82, 95),
			Color3.fromRGB(232, 212, 172),
			Color3.fromRGB(64, 53, 74),
		},
		Hero = Color3.fromRGB(232, 212, 172),
	},
	-- Its aim (EnemiesCore.AimShape, from this with no rig): its pole, 5.25 wide, and 18 tall to the crystal's point
	-- floating over its skull (the thing players aim at). EventsController.Totem grows its model to this height.
	CollisionSize = Vector3.new(5.25, 18, 5.25),
	Mass = 1000,
	-- About 10 s of the gun held at its wave with the average hand (Balance.md section 9, "The Cursed Totem").
	BaseMaxHealth = 675,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
}

return table.freeze(data)
