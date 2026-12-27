local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gems event (EventsService), rarer than the Gold one: a mummy wound in crystal (mummy.py's Gem look), tougher
-- and quicker than the Gold Enemy, spilling Gems (kept for good) as it is hurt. Never drawn into a wave; its health is a
-- boss summon's (the wave's and the party's), its loot RoundCore.GetTreasurePot.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GemZombie,
	Name = "Gem Enemy",
	Enabled = true,
	Description = "Grown out of gems. It runs from you, sheds Gems with every hit and digs away if you are too slow.",
	IndexTags = { "RUNS AWAY", "DROPS GEMS" },
	ModelName = "MummyGem",
	AnimationSet = "Mummy",
	Sounds = { Group = "Enemies.Mummy", Idle = "Idle", Death = "Death" },
	Pieces = {
		Of = "Linen",
		Hue = Color3.fromRGB(64, 182, 250),
		Bricks = {
			Color3.fromRGB(62, 154, 226),
			Color3.fromRGB(118, 204, 246),
			Color3.fromRGB(166, 230, 255),
			Color3.fromRGB(62, 154, 226),
		},
		Hero = Color3.fromRGB(118, 204, 246),
	},
	Glow = Color3.fromRGB(80, 205, 255),
	CollisionSize = Vector3.new(2, 5, 1.4),
	Mass = 1.4,
	BaseMaxHealth = 340,
	BaseDamage = 0,
	BaseMovementSpeed = 20,
	Attacks = {},
	-- Climbs out of the sand on the Mummy's Spawn clip, then runs.
	RiseSeconds = 2.2,
	IntroRound = 6,
	SpawnWeight = 0,
	GoldDrop = 0,
	Treasure = {
		Currency = "Gems",
		RunSeconds = 18,
		DigSeconds = 2.4,
		Color = Color3.fromRGB(80, 205, 255),
		Title = "GEM ENEMY",
	},
}

return table.freeze(data)
