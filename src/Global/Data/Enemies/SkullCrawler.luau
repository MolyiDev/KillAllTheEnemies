local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A miner's skull walking on her legs: comes on in a zigzag and leaps over the front line onto a face (its Pounce), so
-- the answer is to shoot it in the air or step aside.
local data: TData.TEnemy = {
	Id = EEnemiesIds.SkullCrawler,
	Name = "Skull Crawler",
	Enabled = true,
	Description = "A miner's skull on spider legs. It zigzags through the crowd and leaps at your face.",
	ModelName = "SkullCrawler",
	IndexIcon = EIcons.EnemySkullCrawler,
	IndexSilhouette = EIcons.EnemySkullCrawlerSilhouette,
	AnimationSet = "SkullCrawler",
	IsCreature = true,
	Sounds = { Group = "Enemies.SkullCrawler", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(233, 213, 170),
		Top = Color3.fromRGB(255, 186, 60),
		Legs = Color3.fromRGB(58, 36, 48),
	},
	CollisionSize = Vector3.new(2.2, 3.4, 2.2),
	Mass = 0.7,
	BaseMaxHealth = 20,
	BaseDamage = 6,
	BaseMovementSpeed = 16,
	WalkClipSpeed = 6.6,
	Weave = { Degrees = 38, Seconds = 1.1, Straight = 7 },
	Attacks = {
		{ Kind = "Melee", Range = 1.5, Delay = 0.45, Cooldown = 0.8, DamageScale = 1 },
		{
			Kind = "Pounce",
			Range = 20,
			MinRange = 8,
			Delay = 1,
			Cooldown = 3.5,
			DamageScale = 1.5,
			Radius = 4,
			AtTarget = true,
			AnimationName = "Pounce",
			ClipImpact = 1,
			LeaveShare = 0.45,
			-- Over the heads of the front line (a miner is 5 studs), and long enough up there to be shot.
			LeapHeight = 6.5,
			Sound = "Pounce",
			BlowSound = "CrawlerLand",
		},
	},
	HitStunTime = 0.2,
	RiseSeconds = 1.5,
	BurrowSeconds = 0.9,
	Maps = MapFamilies.CAVE,
	IntroRound = 3,
	SpawnWeight = 4,
	GoldDrop = 3,
	Shard = { Type = EShardsIds.Fast, Chance = 0.04 },
}

return table.freeze(data)
