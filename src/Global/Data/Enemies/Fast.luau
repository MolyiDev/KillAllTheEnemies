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
	Colors = {
		Skin = Color3.fromRGB(100, 82, 52),
		Top = Color3.fromRGB(76, 62, 46),
		Legs = Color3.fromRGB(76, 62, 46),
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
	Shard = { Type = EShardsIds.Fast, Chance = 0.04 },
}

return table.freeze(data)
