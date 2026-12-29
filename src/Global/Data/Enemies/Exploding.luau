local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11, required: a red clay statue that runs in and blows up. The fuse shows its blast circle on the ground for its whole length, and
-- killing it during the fuse cancels the blast (the GDD leaves the trigger open; proximity, cancellable, is the pick
-- here). The blast hurts barricades too.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Exploding,
	Name = "Exploding Statue",
	Enabled = true,
	Description = "Red clay with fire in its cracks. Once it gets close, it bursts and takes everything nearby with it.",
	ModelName = "MummyUshabti",
	IndexIcon = EIcons.EnemyExploding,
	IndexSilhouette = EIcons.EnemyExplodingSilhouette,
	AnimationSet = "MummyUshabti",
	Sounds = {
		Group = "Enemies.ExplodingStatue",
		Idle = "Idle",
		Attack = "Attack",
		Death = "Death",
		IsBloodless = true,
	},
	Pieces = {
		Of = "Clay",
		Hue = Color3.fromRGB(218, 132, 72),
		Bricks = {
			Color3.fromRGB(184, 108, 58),
			Color3.fromRGB(208, 124, 66),
			Color3.fromRGB(218, 136, 78),
			Color3.fromRGB(208, 124, 66),
		},
		Hero = Color3.fromRGB(208, 124, 66),
	},
	CollisionSize = Vector3.new(2.6, 5, 2),
	Mass = 1.5,
	BaseMaxHealth = 50,
	BaseDamage = 30,
	BaseMovementSpeed = 13,
	Attacks = {
		{
			Kind = "Explode",
			Range = 6,
			Delay = 1.2,
			Cooldown = 0,
			DamageScale = 1,
			Radius = 10,
			AnimationName = "Fuse",
			ClipImpact = 1.2,
		},
	},
	HitStunTime = nil,
	RiseSeconds = 1.7,
	Maps = MapFamilies.TOMB,
	IntroRound = 5,
	SpawnWeight = 2.6,
	GoldDrop = 5,
	Shard = { Type = EShardsIds.Explosive, Chance = 0.04 },
}

return table.freeze(data)
