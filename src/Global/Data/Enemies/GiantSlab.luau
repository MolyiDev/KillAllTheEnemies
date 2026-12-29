local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A slab of The Core's that stands where it dropped (Server/Utils/coreGiant, Kinds/Shattered): solid, shade from his light. Never
-- drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GiantSlab,
	Name = "Slab",
	Enabled = false,
	Description = "A piece of the floor, thrown down on its end. It hides whoever stands behind it from the light.",
	ModelName = "GiantSlab",
	AnimationSet = "EggSac",
	Pieces = {
		Of = "Stone",
		Bricks = {
			Color3.fromRGB(52, 44, 58),
			Color3.fromRGB(178, 96, 255),
			Color3.fromRGB(78, 66, 88),
		},
		Hero = Color3.fromRGB(178, 96, 255),
	},
	CollisionSize = Vector3.new(8, 8, 8),
	AimPieces = { { Ahead = 0, Bottom = 0, Height = 8, Radius = 4 } },
	Mass = 100000,
	BaseMaxHealth = 1000,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
	IsFixed = true,
}

return table.freeze(data)
