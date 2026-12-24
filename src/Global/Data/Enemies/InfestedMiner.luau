local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- The cave's horde: the mine's crew, hatched from (Models.md 133's kit), in five looks on one set of clips. The Mummy's
-- numbers: only the family differs.
local data: TData.TEnemy = {
	Id = EEnemiesIds.InfestedMiner,
	Name = "Infested Miner",
	Enabled = true,
	Description = "The mine's old crew. Something hatched in them, and now they walk for the Spider Queen.",
	ModelName = "MinerBone",
	Looks = { "MinerBone", "MinerSilk", "MinerChitin", "MinerRider", "MinerNest" },
	IndexIcon = EIcons.EnemyInfestedMiner,
	IndexSilhouette = EIcons.EnemyInfestedMinerSilhouette,
	AnimationSet = "InfestedMiner",
	Sounds = { Group = "Enemies.InfestedMiner", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(233, 213, 170),
		Top = Color3.fromRGB(176, 34, 38),
		Legs = Color3.fromRGB(84, 62, 60),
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
	RiseSeconds = 2.1,
	BurrowSeconds = 1.2,
	Maps = MapFamilies.CAVE,
	IntroRound = 1,
	SpawnWeight = 10,
	GoldDrop = 3,
	Shard = { Type = EShardsIds.Basic, Chance = 0.03 },
}

return table.freeze(data)
