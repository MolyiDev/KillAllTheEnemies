local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11: more health and a slower, readable strike. Not staggered by every hit. Off until the Heavy form is built
-- (PlanEnemies.md 4: each look of a type again at 1.5x): until then it names the Mummy's body and clips.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Heavy,
	Name = "Heavy Zombie",
	Enabled = false,
	Description = "A wall of muscle that shrugs off bullets and hits like a falling brick.",
	ModelName = "Mummy",
	IndexIcon = EIcons.EnemyHeavy,
	IndexSilhouette = EIcons.EnemyHeavySilhouette,
	AnimationSet = "Mummy",
	Sounds = { Group = "Enemies.Troll", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Linen",
		Bricks = {
			Color3.fromRGB(122, 94, 66),
			Color3.fromRGB(216, 192, 146),
			Color3.fromRGB(236, 218, 180),
			Color3.fromRGB(216, 192, 146),
		},
		Hero = Color3.fromRGB(236, 218, 180),
	},
	CollisionSize = Vector3.new(3.5, 6, 2.4),
	Mass = 4,
	BaseMaxHealth = 198,
	BaseDamage = 20,
	BaseMovementSpeed = 8,
	Attacks = {
		{ Kind = "Melee", Range = 3, Delay = 1, Cooldown = 1.6, DamageScale = 1 },
	},
	Maps = MapFamilies.TOMB,
	IntroRound = 5,
	SpawnWeight = 2,
	GoldDrop = 10,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.05 },
}

return table.freeze(data)
