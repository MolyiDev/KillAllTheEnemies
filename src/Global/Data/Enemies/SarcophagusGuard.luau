local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A mummy behind its coffin's lid (Models.md 94), held out ahead on a bone of its own: a blow from in front takes
-- little of it (FrontGuard), so the answer is its side or its back. The waves' slow, tough body (the Heavy's place,
-- numbers and Gold), as tough from the front as the Heavy was and weaker from anywhere else.
local data: TData.TEnemy = {
	Id = EEnemiesIds.SarcophagusGuard,
	Name = "Sarcophagus Guard",
	Enabled = true,
	Description = "Charges behind its coffin's lid, held out as a shield. Bullets from the front barely scratch it.",
	ModelName = "MummyGuard",
	IndexIcon = EIcons.EnemySarcophagusGuard,
	IndexSilhouette = EIcons.EnemySarcophagusGuardSilhouette,
	AnimationSet = "MummyGuard",
	Sounds = { Group = "Enemies.SarcophagusGuard", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Linen",
		Bricks = {
			Color3.fromRGB(138, 84, 46),
			Color3.fromRGB(238, 178, 54),
			Color3.fromRGB(138, 84, 46),
			Color3.fromRGB(236, 218, 180),
		},
		Hero = Color3.fromRGB(238, 178, 54),
	},
	CollisionSize = Vector3.new(2.6, 5, 2),
	Mass = 3,
	BaseMaxHealth = 70,
	BaseDamage = 20,
	BaseMovementSpeed = 8,
	Attacks = {
		{ Kind = "Melee", Range = 3, Delay = 1, Cooldown = 1.6, DamageScale = 1 },
		{
			Kind = "Charge",
			Range = 24,
			MinRange = 7,
			Delay = 0.9,
			-- From the wind-up's end: past the run (Radius / Speed), its skid and its HoldSeconds.
			Cooldown = 4,
			DamageScale = 1.4,
			Radius = 26,
			Width = 5,
			Speed = 26,
			HoldSeconds = 1.3,
			AnimationName = "Charge",
			Sound = "Charge",
		},
	},
	HitStunTime = 0.2,
	FrontGuard = 0.35,
	RiseSeconds = 2.2,
	Maps = MapFamilies.TOMB,
	IntroRound = 7,
	SpawnWeight = 2.4,
	GoldDrop = 10,
	Shard = { Type = EShardsIds.Armored, Chance = 0.042 },
}

return table.freeze(data)
