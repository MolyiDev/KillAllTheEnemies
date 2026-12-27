local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A crystal hung from a map's wall or ceiling (MapCrystalsService): broken, it comes loose and falls on what is under
-- it. Its kill pays nothing (Tags.Cursed). Drawn by MapCrystalsController, never as a rig.
local data: TData.TEnemy = {
	Id = EEnemiesIds.HungCrystal,
	Name = "Hanging Crystal",
	Enabled = true,
	Description = "Hangs from the rock. Shoot it down onto the monsters.",
	ModelName = "HungCrystal",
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
	CollisionSize = Vector3.new(11, 17, 11),
	Mass = 1000,
	-- Under a second of the gun held at its wave: it is far off and overhead, and what it is for is its fall.
	BaseMaxHealth = 50,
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
