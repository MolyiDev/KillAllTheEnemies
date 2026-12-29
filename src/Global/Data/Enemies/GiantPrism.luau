local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A blade off the Molten Giant's back standing in the floor (Server/Utils/coreGiant, Kinds/Molten): his light goes through it, and
-- behind it there is none. Only players break it. Its health is a share of his; the wall it is to a player and to the crowd is
-- coreGiant's (Wall). Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GiantPrism,
	Name = "Prism",
	Enabled = false,
	Description = "A blade of clear crystal in the floor. It bends the giant's light, and hides whoever stands behind it.",
	ModelName = "GiantPrism",
	AnimationSet = "EggSac",
	Pieces = {
		Of = "Crystal",
		Bricks = {
			Color3.fromRGB(214, 176, 255),
			Color3.fromRGB(178, 96, 255),
			Color3.fromRGB(245, 232, 255),
		},
		Hero = Color3.fromRGB(214, 176, 255),
	},
	CollisionSize = Vector3.new(6, 13, 6),
	AimPieces = { { Ahead = 0, Bottom = 0, Height = 13, Radius = 3.2 } },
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
