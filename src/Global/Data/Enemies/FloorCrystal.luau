local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A crystal standing on a map's floor (MapCrystalsService): broken, it bursts on the monsters round it, and it grows back
-- at the next rest. Its kill pays nothing (Tags.Cursed). Drawn by MapCrystalsController, never as a rig.
local data: TData.TEnemy = {
	Id = EEnemiesIds.FloorCrystal,
	Name = "Crystal",
	Enabled = true,
	Description = "Grows out of the floor. Break it and it bursts on the monsters round it.",
	ModelName = "FloorCrystal",
	AnimationSet = "EggSac",
	Sounds = { Group = "Events", Hit = "CrystalHit", IsBloodless = true },
	-- The cave's blue (meteorFx.BLUE), for the chips a blow knocks off it.
	Pieces = {
		Of = "Crystal",
		Hue = Color3.fromRGB(58, 158, 255),
		Bricks = {
			Color3.fromRGB(58, 158, 255),
			Color3.fromRGB(150, 226, 255),
			Color3.fromRGB(58, 158, 255),
		},
		Hero = Color3.fromRGB(150, 226, 255),
	},
	-- Its aim (EnemiesCore.AimShape, from this with no rig): the cluster, 6 by 10 by 6, as big as it is drawn
	-- (tools/maps/crystals.luau's scales: change both).
	CollisionSize = Vector3.new(7.2, 11, 7.2),
	Mass = 1000,
	-- About a second of the gun held at its wave with the average hand (the meteor's crystal is 158).
	BaseMaxHealth = 70,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
	IsScenery = true,
}

return table.freeze(data)
