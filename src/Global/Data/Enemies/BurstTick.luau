local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- Digs in ahead of a player and waits as a glowing mine: stay clear of it, or set it off as monsters pass.
local data: TData.TEnemy = {
	Id = EEnemiesIds.BurstTick,
	Name = "Burst Tick",
	Enabled = true,
	Description = "A swollen tick full of fire. It buries itself in your way and waits for you to walk over it.",
	ModelName = "BurstTick",
	IndexIcon = EIcons.EnemyBurstTick,
	IndexSilhouette = EIcons.EnemyBurstTickSilhouette,
	AnimationSet = "BurstTick",
	IsCreature = true,
	Sounds = { Group = "Enemies.BurstTick", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	CollisionSize = Vector3.new(4, 5, 4),
	Mass = 1.5,
	BaseMaxHealth = 50,
	BaseDamage = 30,
	-- A little quicker than the miners (12): it has to be in a player's way before they are.
	BaseMovementSpeed = 13.5,
	WalkClipSpeed = 9.8,
	Attacks = {
		-- Digs in in the way of its target, never nearer than the mine's own trigger and the 1.1 s it takes: its kind
		-- (CreaturesService/Kinds/BurstTick) says when, and draws it.
		{
			Kind = "Own",
			Range = 32,
			MinRange = 11,
			Delay = 1.1,
			Cooldown = 0.5,
			DamageScale = 0,
			Sound = "DigIn",
		},
		-- Its target on it before it could: it stands and bursts. Killed first, it does not.
		{
			Kind = "Own",
			Range = 6,
			Delay = 1.2,
			Cooldown = 0,
			DamageScale = 1,
			Radius = 10,
			IsBlast = true,
			AnimationName = "Fuse",
			ClipImpact = 1.2,
		},
		-- The mine going off, started by its kind alone (no Range). One size for both blasts, so a player learns it once;
		-- a softer one, for it comes up from under the crowd.
		{
			Kind = "Own",
			Range = 0,
			Delay = 0.9,
			Cooldown = 0,
			DamageScale = 0.8,
			Radius = 10,
			IsBlast = true,
		},
	},
	RiseSeconds = 1.85,
	BurrowSeconds = 1,
	Maps = MapFamilies.CAVE,
	IntroRound = 5,
	SpawnWeight = 2.6,
	MostAlive = 16,
	GoldDrop = 5,
	Shard = { Type = EShardsIds.Explosive, Chance = 0.04 },
}

return table.freeze(data)
