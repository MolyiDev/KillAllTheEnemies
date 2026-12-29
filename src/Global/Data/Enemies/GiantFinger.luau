local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- One of the five fingers of a Cage (Server/Utils/coreGiant, Kinds/Shattered), broken from inside or out: the hand lets go. Drawn by
-- the hand's own rig. Its health is a share of his. Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GiantFinger,
	Name = "Giant's Finger",
	Enabled = false,
	Description = "A finger of a hand that closes round you. Break it and the hand lets go.",
	ModelName = "GiantFinger",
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
	CollisionSize = Vector3.new(2, 9, 2),
	AimPieces = { { Ahead = 0, Bottom = 0, Height = 9, Radius = 1.5 } },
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
