local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- One of a giant's hands while it holds the edge of his pool in a Drink (Server/Utils/coreGiant): broken off, he lets go. His own
-- rig draws it; this is only what a shot hits. Its health is a share of his (GiantCore.Crystal.Drink). Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GiantGrip,
	Name = "Giant's Grip",
	Enabled = false,
	Description = "A giant's hand on the edge of its pool. Break it off.",
	ModelName = "GiantGrip",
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
	CollisionSize = Vector3.new(9, 8, 9),
	-- Over his own hands' pieces, so a shot at one lands on this.
	AimPieces = { { Ahead = 0, Bottom = 0, Height = 9, Radius = 6.2 } },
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
