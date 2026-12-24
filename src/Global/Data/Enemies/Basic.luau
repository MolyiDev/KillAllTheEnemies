local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11: runs at the nearest player or barricade and hits at melee range. The main horde unit, in five looks
-- (Models.md 93), on the mummies' own clips (Animations.md 55).
local data: TData.TEnemy = {
	Id = EEnemiesIds.Basic,
	Name = "Mummy",
	Enabled = true,
	Description = "The tomb's dead, wound in linen and gold. Weak alone, but they never stop coming.",
	ModelName = "Mummy",
	Looks = { "Mummy", "Mummy2", "Mummy3", "Mummy4", "Mummy5" },
	IndexIcon = EIcons.EnemyBasic,
	IndexSilhouette = EIcons.EnemyBasicSilhouette,
	AnimationSet = "Mummy",
	Sounds = { Group = "Enemies.Mummy", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(220, 198, 156),
		Top = Color3.fromRGB(196, 170, 136),
		Legs = Color3.fromRGB(160, 134, 116),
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
	RiseSeconds = 2.2,
	Maps = MapFamilies.TOMB,
	IntroRound = 1,
	SpawnWeight = 10,
	GoldDrop = 3,
	Shard = { Type = EShardsIds.Basic, Chance = 0.03 },
}

return table.freeze(data)
