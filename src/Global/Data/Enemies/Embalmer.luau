local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A jackal-masked servant of the tomb with a roll of linen on its back (Models.md 94): near where mummies fell it stops
-- and winds them back up (its Wrap), so the answer is to kill it first.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Embalmer,
	Name = "Embalmer",
	Enabled = true,
	Description = "A jackal-masked keeper of the dead. It keeps away from you, runs to fallen mummies and winds them back up.",
	ModelName = "MummyEmbalmer",
	IndexIcon = EIcons.EnemyEmbalmer,
	IndexSilhouette = EIcons.EnemyEmbalmerSilhouette,
	AnimationSet = "MummyEmbalmer",
	Sounds = { Group = "Enemies.Embalmer", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Linen",
		Bricks = {
			Color3.fromRGB(122, 94, 66),
			Color3.fromRGB(216, 192, 146),
			Color3.fromRGB(236, 218, 180),
			Color3.fromRGB(216, 192, 146),
			Color3.fromRGB(238, 178, 54),
		},
		Hero = Color3.fromRGB(236, 218, 180),
	},
	CollisionSize = Vector3.new(2, 5.7, 1.4),
	Mass = 1,
	BaseMaxHealth = 45,
	BaseDamage = 6,
	BaseMovementSpeed = 11,
	StandOff = { Hold = 22, Back = 14 },
	Attacks = {
		{ Kind = "Melee", Range = 2, Delay = 0.6, Cooldown = 1, DamageScale = 1 },
		{
			Kind = "Wrap",
			-- It walks to its graves (EnemyMovementService) and winds what lies this near.
			Range = 7,
			Delay = 2.4,
			Cooldown = 6,
			DamageScale = 0,
			Count = 3,
			Raises = { EEnemiesIds.Basic },
			AnimationName = "Wrap",
			Sound = "Wrap",
		},
	},
	HitStunTime = 0.3,
	RiseSeconds = 1.65,
	Maps = MapFamilies.TOMB,
	IntroRound = 41,
	SpawnWeight = 1,
	GoldDrop = 4,
	Shard = { Type = EShardsIds.Magic, Chance = 0.05 },
}

return table.freeze(data)
