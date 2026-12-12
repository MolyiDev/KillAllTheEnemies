local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11: runs at the nearest player or barricade and hits at melee range. The main horde unit.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Basic,
	Name = "Basic Zombie",
	Enabled = true,
	Description = "The bulk of every horde. Weak alone, but they never stop coming.",
	ModelName = "Walker",
	IndexIcon = EIcons.EnemyBasic,
	IndexSilhouette = EIcons.EnemyBasicSilhouette,
	AnimationSet = "MonsterR6",
	Sounds = { Group = "Enemies.Zombie", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(127, 127, 127),
		Top = Color3.fromRGB(116, 107, 100),
		Legs = Color3.fromRGB(77, 67, 61),
	},
	CollisionSize = Vector3.new(2, 5, 1.4),
	Mass = 1,
	BaseMaxHealth = 33,
	BaseDamage = 8,
	BaseMovementSpeed = 12,
	Attacks = {
		{ Kind = "Melee", Range = 2, Delay = 0.6, Cooldown = 1, DamageScale = 1 },
	},
	HitStunTime = 0.3,
	IntroRound = 1,
	SpawnWeight = 10,
	GoldDrop = 3,
	Energy = {
		Upgrades = { EUpgradesIds.Regeneration },
		Cost = 10,
		Chance = 0.03,
		Color = Color3.fromRGB(51, 217, 128),
	},
}

return table.freeze(data)
