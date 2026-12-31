local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- Two at a time hunt from under the floor behind a trail of cracking rock, then burst up: keep moving, and lead them under the
-- crowd, which they hurt too. The rest stand further off and throw rocks (the user, 2026-12-31).
local data: TData.TEnemy = {
	Id = EEnemiesIds.RockWorm,
	Name = "Rock Worm",
	Enabled = true,
	Description = "It hunts from under the floor. When the rock starts cracking behind you, don't stop running.",
	ModelName = "RockWorm",
	IndexIcon = EIcons.EnemyRockWorm,
	IndexSilhouette = EIcons.EnemyRockWormSilhouette,
	AnimationSet = "RockWorm",
	IsCreature = true,
	Sounds = { Group = "Enemies.RockWorm", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	-- Slim to the crowd, which goes round it or past it: up in the only way in, it held everybody out (its hole and its
	-- skirts are drawn 6 wide).
	CollisionSize = Vector3.new(2, 9, 2),
	-- Its trunk, and its head out ahead of it. While its jaws are in the floor its kind swaps these for wormTune.STUCK.
	AimPieces = {
		{ Ahead = 0.4, Bottom = 0, Height = 8.5, Radius = 2.6 },
		{ Ahead = 5, Bottom = 5.2, Height = 5.6, Radius = 2.6 },
	},
	Mass = 8,
	BaseMaxHealth = 170,
	BaseDamage = 24,
	-- How fast it hunts under the floor (CreaturesService's kind): up out of it, it never walks. Slower than a player
	-- (22), who gets away by running.
	BaseMovementSpeed = 16,
	-- All four are its kind's to start (wormTune has their order).
	Attacks = {
		-- Up through the floor: warned from the moment the rock boils.
		{
			Kind = "Own",
			Range = 10,
			Delay = 1,
			Cooldown = 1,
			DamageScale = 1,
			Radius = 5,
			KnockUp = 52,
			AnimationName = "Spawn",
			BlowSound = "WormBurst",
		},
		-- Thrown down its whole length: its jaws reach 12 studs, and stay in the floor.
		{
			Kind = "Own",
			Range = 13.5,
			Delay = 0.9,
			Cooldown = 1.4,
			DamageScale = 1.4,
			Shape = "Line",
			Radius = 13.5,
			Width = 5.5,
			AnimationName = "Strike",
			ClipImpact = 0.9,
			Sound = "Strike",
			BlowSound = "WormStrike",
		},
		-- At whoever is close: a little slower than its clip's own 0.7, so one beside it who sees it gets out.
		{
			Kind = "Own",
			Range = 7.5,
			Delay = 0.8,
			Cooldown = 0.8,
			DamageScale = 1,
			Shape = "Cone",
			Angle = 90,
			Radius = 10,
			AnimationName = "Lunge",
			ClipImpact = 0.7,
			Sound = "Lunge",
			BlowSound = "WormLunge",
		},
		-- A rock out of its jaws onto wherever its target is going, from out of their reach, as often and as hard as the Cursed
		-- Priest's curse: its Lunge clip lets it go.
		{
			Kind = "Own",
			Range = 42,
			MinRange = 13.5,
			Delay = 1.6,
			Cooldown = 6.5,
			DamageScale = 0.6,
			Radius = 6,
			AtTarget = true,
			AnimationName = "Lunge",
			ClipImpact = 0.7,
			Sound = "Lunge",
			BlowSound = "ColossusRockLand",
			Thrown = "Own",
			ThrowShare = 0.5,
		},
	},
	IndexTags = { "DIGS", "BURSTS UP", "THROWS" },
	-- Its Spawn and Burrow clips. Its kind takes it under and up; it is never on foot for the crowd's flow to take.
	RiseSeconds = 1.4,
	BurrowSeconds = 1,
	Maps = MapFamilies.CAVE,
	IntroRound = 10,
	SpawnWeight = 1.2,
	MostAlive = 6,
	GoldDrop = 12,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.07 },
}

return table.freeze(data)
