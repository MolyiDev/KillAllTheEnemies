local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Gold event (EventsService): a mummy wound in gold leaf (mummy.py's Gold look) that runs from the players, a little slower than
-- they run, spilling the run's Gold as it is hurt. Never drawn into a wave; its health is a boss summon's (the wave's
-- and the party's), its loot RoundCore.GetTreasurePot.
local data: TData.TEnemy = {
	Id = EEnemiesIds.GoldZombie,
	Name = "Gold Enemy",
	Enabled = true,
	Description = "Stuffed with gold. It runs from you, spills coins with every hit and digs away if you are too slow.",
	IndexTags = { "RUNS AWAY", "DROPS GOLD" },
	ModelName = "MummyGold",
	AnimationSet = "Mummy",
	Sounds = { Group = "Enemies.Zombie", Idle = "Idle", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(250, 210, 90),
		Top = Color3.fromRGB(238, 178, 54),
		Legs = Color3.fromRGB(212, 142, 36),
	},
	Glow = Color3.fromRGB(255, 190, 40),
	CollisionSize = Vector3.new(2, 5, 1.4),
	Mass = 1.4,
	BaseMaxHealth = 300,
	BaseDamage = 0,
	BaseMovementSpeed = 19,
	Attacks = {},
	-- Climbs out of the sand on the Mummy's Spawn clip, then runs.
	RiseSeconds = 2.2,
	IntroRound = 1,
	SpawnWeight = 0,
	GoldDrop = 0,
	Treasure = {
		Currency = "Gold",
		RunSeconds = 22,
		DigSeconds = 2.4,
		Color = Color3.fromRGB(255, 190, 40),
		Title = "GOLD ENEMY",
	},
}

return table.freeze(data)
