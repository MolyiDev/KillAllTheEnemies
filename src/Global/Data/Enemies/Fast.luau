local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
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
	Sounds = { Group = "Enemies.Zombie", Attack = "Attack", IsBloodless = true },
	Colors = {
		Skin = Color3.fromRGB(100, 82, 52),
		Top = Color3.fromRGB(60, 130, 112),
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
	RiseSeconds = 1,
	IntroRound = 3,
	SpawnWeight = 4,
	GoldDrop = 3,
	Energy = { Upgrades = { EUpgradesIds.Speed }, Cost = 6, Chance = 0.04, Color = Color3.fromRGB(89, 191, 255) },
}

return table.freeze(data)
