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
	Colors = {
		Skin = Color3.fromRGB(69, 50, 63),
		Top = Color3.fromRGB(220, 198, 156),
		Legs = Color3.fromRGB(196, 170, 136),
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
	IntroRound = 10,
	SpawnWeight = 1,
	GoldDrop = 4,
	Shard = { Type = EShardsIds.Magic, Chance = 0.05 },
}

return table.freeze(data)
