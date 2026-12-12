local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11: the same rule, faster. Punishes standing still and gaps in the defenses.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Fast,
	Name = "Fast Zombie",
	Enabled = true,
	Description = "Lean, fragile and always hungry. It sprints straight at you and strikes before you can blink.",
	ModelName = "Runner",
	IndexIcon = EIcons.EnemyFast,
	IndexSilhouette = EIcons.EnemyFastSilhouette,
	AnimationSet = "MonsterR6",
	Sounds = { Group = "Enemies.Zombie", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(255, 255, 0),
		Top = Color3.fromRGB(28, 28, 27),
		Legs = Color3.fromRGB(70, 70, 44),
	},
	CollisionSize = Vector3.new(1.6, 5.5, 1.2),
	Mass = 0.7,
	BaseMaxHealth = 20,
	BaseDamage = 6,
	BaseMovementSpeed = 20,
	Attacks = {
		{ Kind = "Melee", Range = 1.5, Delay = 0.35, Cooldown = 0.7, DamageScale = 1 },
	},
	HitStunTime = 0.2,
	IntroRound = 3,
	SpawnWeight = 4,
	GoldDrop = 3,
	Energy = { Upgrades = { EUpgradesIds.Speed }, Cost = 6, Chance = 0.04, Color = Color3.fromRGB(89, 191, 255) },
}

return table.freeze(data)
