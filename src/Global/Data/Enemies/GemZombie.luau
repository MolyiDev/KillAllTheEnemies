local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gems event (EventsService), rarer than the Gold one: a Stalker's body grown into blue crystal, tougher and
-- quicker than the Gold Zombie, spilling Gems (kept for good) as it is hurt. Never drawn into a wave; its health is a
-- boss summon's (the wave's and the party's), its loot RoundCore.GetTreasurePot.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GemZombie,
	Name = "Gem Zombie",
	Enabled = true,
	Description = "Grown out of gems. It runs from you, sheds Gems with every hit and digs away if you are too slow.",
	IndexTags = { "RUNS AWAY", "DROPS GEMS" },
	ModelName = "GemZombie",
	AnimationSet = "MonsterR6",
	Sounds = { Group = "Enemies.Zombie", Idle = "Idle", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(110, 225, 255),
		Top = Color3.fromRGB(40, 150, 255),
		Legs = Color3.fromRGB(30, 95, 210),
	},
	Glow = Color3.fromRGB(80, 205, 255),
	CollisionSize = Vector3.new(2, 5, 1.4),
	Mass = 1.4,
	BaseMaxHealth = 450,
	BaseDamage = 0,
	BaseMovementSpeed = 20,
	Attacks = {},
	IntroRound = 6,
	SpawnWeight = 0,
	GoldDrop = 0,
	Treasure = {
		Currency = "Gems",
		RunSeconds = 18,
		DigSeconds = 2.4,
		Color = Color3.fromRGB(80, 205, 255),
		Title = "GEM ZOMBIE",
	},
}

return table.freeze(data)
