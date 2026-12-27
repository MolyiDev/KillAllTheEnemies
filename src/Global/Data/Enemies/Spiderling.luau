local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Spider Queen's young, out of every egg sac left whole when its Brood ends: six legs, a yolk belly still under
-- a piece of its shell, a quick bite. Fast and fragile. Never drawn into a wave.
-- Its Walk clip's stride is made for BaseMovementSpeed (Assets/models/Bosses/Spider/anim/spiderling_clips.py): at
-- another speed its feet slide.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Spiderling,
	Name = "Spiderling",
	Enabled = true,
	Description = "A Spider Queen's hatchling, quick on its blade legs and hungry from the start.",
	ModelName = "Spiderling",
	ComesWith = EEnemiesIds.SpiderQueen,
	IndexIcon = EIcons.EnemySpiderling,
	IndexSilhouette = EIcons.EnemySpiderlingSilhouette,
	AnimationSet = "Spiderling",
	Sounds = { Group = "Enemies.Spiderling", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	CollisionSize = Vector3.new(3.5, 2.5, 3.5),
	AimPieces = {
		{ Ahead = 0, Bottom = 0, Height = 3.2, Radius = 2.3 },
	},
	Mass = 2,
	BaseMaxHealth = 80,
	BaseDamage = 12,
	BaseMovementSpeed = 19,
	Attacks = {
		{
			Kind = "Melee",
			Range = 3,
			Delay = 0.55,
			Cooldown = 1,
			DamageScale = 1,
			AnimationName = "Bite",
		},
	},
	HitStunTime = 0.3,
	IntroRound = 15,
	SpawnWeight = 0,
	GoldDrop = 8,
}

return table.freeze(data)
