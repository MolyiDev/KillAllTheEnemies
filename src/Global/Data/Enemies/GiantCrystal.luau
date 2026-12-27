local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The giant crystal of the Break the Crystals mission (MissionsService/Kinds/Crystals): two come at a time and raise the
-- dead round them until they are broken. It never moves or strikes; its health is a boss summon's (the wave's and the
-- party's), never the crowd's: a swarm already leaves a player less time to shoot it. Drawn by
-- MissionsController/Kinds/Crystals, never as a rig. Shot from any range. Its kill pays nothing (Tags.Cursed): the
-- mission pays its breaking. Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GiantCrystal,
	Name = "Giant Crystal",
	Enabled = true,
	Description = "Wakes the dead round it until it is broken.",
	ModelName = "GiantCrystal",
	AnimationSet = "EggSac",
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
	-- Its aim (EnemiesCore.AimShape, from this with no rig): the cluster's body, the meteor crystal's 6 x 8 grown as
	-- MissionsController/Kinds/Crystals draws it (SCALE).
	CollisionSize = Vector3.new(13, 18, 13),
	Mass = 1000,
	-- About 7 s of the gun held at its wave with the average hand (the Cursed Totem's 675 is about 10 s).
	BaseMaxHealth = 465,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
}

return table.freeze(data)
