local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- GDD 11, required: a crocodile brute with a charged area attack. It plants, shows its circle, and slams.
local data: TData.TEnemy = {
	Id = EEnemiesIds.Slammer,
	Name = "Croc Brute",
	Enabled = true,
	Description = "A crocodile with fists bound in gold. It raises both high and pounds the ground around it.",
	ModelName = "MummyCroc",
	IndexIcon = EIcons.EnemySlammer,
	IndexSilhouette = EIcons.EnemySlammerSilhouette,
	AnimationSet = "MummyCroc",
	Sounds = { Group = "Enemies.CrocBrute", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Linen",
		Hue = Color3.fromRGB(74, 170, 128),
		Bricks = {
			Color3.fromRGB(52, 130, 98),
			Color3.fromRGB(216, 192, 146),
			Color3.fromRGB(38, 102, 84),
			Color3.fromRGB(52, 130, 98),
		},
		Hero = Color3.fromRGB(52, 130, 98),
	},
	CollisionSize = Vector3.new(2.6, 6.3, 2),
	Mass = 2,
	BaseMaxHealth = 99,
	BaseDamage = 18,
	BaseMovementSpeed = 10,
	Attacks = {
		{
			Kind = "Slam",
			Range = 9,
			Delay = 1.4,
			Cooldown = 3,
			DamageScale = 1,
			Radius = 8,
			AnimationName = "Slam",
			ClipImpact = 1,
		},
	},
	RiseSeconds = 2.5,
	Maps = MapFamilies.TOMB,
	IntroRound = 14,
	SpawnWeight = 2.2,
	GoldDrop = 8,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.075 },
}

return table.freeze(data)
