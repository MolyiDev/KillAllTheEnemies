local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A hand of the Shattered Giant's or The Core's (Server/Utils/coreGiant, Kinds/Shattered): it goes anywhere, and what hits it counts
-- on him too. His own rig draws it (EBossMoves.HandClip); this is only what a shot hits. Its health is a share of his. Never drawn
-- into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GiantHand,
	Name = "Giant's Hand",
	Enabled = false,
	Description = "A hand that goes about by itself. What hits it hurts the giant too, and it can be broken.",
	ModelName = "GiantHand",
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
	CollisionSize = Vector3.new(10, 20, 10),
	AimPieces = { { Ahead = 0, Bottom = 0, Height = 21, Radius = 5.5 } },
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
