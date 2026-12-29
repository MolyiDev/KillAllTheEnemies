local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A black scorpion grown in the Queen's crystals: comes on in a zigzag and leaps over the front line onto a face (its
-- Pounce), so the answer is to shoot it in the air or step aside. It was a miner's skull on legs until 2026-12-25, whose
-- name its id, files, sounds and assets keep.
local data: TData.TEnemy = {
	Id = EEnemiesIds.SkullCrawler,
	Name = "Cave Scorpion",
	Enabled = true,
	Description = "A scorpion as big as a dog. It zigzags through the crowd and leaps at your face.",
	ModelName = "SkullCrawler",
	IndexIcon = EIcons.EnemySkullCrawler,
	IndexSilhouette = EIcons.EnemySkullCrawlerSilhouette,
	AnimationSet = "SkullCrawler",
	IsCreature = true,
	Sounds = { Group = "Enemies.SkullCrawler", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Stone",
		Hue = Color3.fromRGB(110, 86, 208),
		Bricks = {
			Color3.fromRGB(70, 52, 150),
			Color3.fromRGB(126, 108, 196),
			Color3.fromRGB(70, 52, 150),
			Color3.fromRGB(52, 40, 116),
		},
		Hero = Color3.fromRGB(92, 72, 182),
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
			-- Past where a runner (22 studs a second) is as it lands: nearer, it could never be thrown ahead of one.
			Range = 30,
			MinRange = 8,
			Delay = 1,
			Cooldown = 7,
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
	Shard = { Type = EShardsIds.Fast, Chance = 0.045 },
}

return table.freeze(data)
