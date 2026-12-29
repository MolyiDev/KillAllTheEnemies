local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11: the same rule, faster. Punishes standing still and gaps in the defenses.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Fast,
	Name = "Tomb Cat",
	Enabled = true,
	Description = "A bronze cat from the tomb, small and quick. It bounds straight at you and strikes before you can blink.",
	ModelName = "MummyCat",
	IndexIcon = EIcons.EnemyFast,
	IndexSilhouette = EIcons.EnemyFastSilhouette,
	AnimationSet = "MummyCat",
	Sounds = { Group = "Enemies.TombCat", Idle = "Idle", Attack = "Attack", Death = "Death", IsBloodless = true },
	Pieces = {
		Of = "Linen",
		Hue = Color3.fromRGB(168, 124, 76),
		Bricks = {
			Color3.fromRGB(96, 72, 46),
			Color3.fromRGB(78, 58, 40),
			Color3.fromRGB(238, 178, 54),
			Color3.fromRGB(96, 72, 46),
		},
		Hero = Color3.fromRGB(238, 178, 54),
	},
	CollisionSize = Vector3.new(1.6, 4.3, 1.2),
	Mass = 0.7,
	BaseMaxHealth = 20,
	BaseDamage = 6,
	BaseMovementSpeed = 20,
	Attacks = {
		{ Kind = "Melee", Range = 1.5, Delay = 0.35, Cooldown = 0.7, DamageScale = 1 },
	},
	HitStunTime = 0.2,
	RiseSeconds = 1.3,
	Maps = MapFamilies.TOMB,
	IntroRound = 3,
	SpawnWeight = 4,
	GoldDrop = 3,
	Shard = { Type = EShardsIds.Fast, Chance = 0.045 },
}

return table.freeze(data)
