local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- Scuttles round the crowd on all fours and shoots a silk line that drags a player toward the horde: one line on a player
-- at a time, and any hit on it snaps it.
local data: TData.TEnemy = {
	Id = EEnemiesIds.BentMiner,
	Name = "Bent Miner",
	Enabled = true,
	Description = "Broken in half and still running. It spits a silk line and drags you toward the horde.",
	ModelName = "BentMiner",
	IndexIcon = EIcons.EnemyBentMiner,
	IndexSilhouette = EIcons.EnemyBentMinerSilhouette,
	AnimationSet = "BentMiner",
	IsCreature = true,
	Sounds = { Group = "Enemies.BentMiner", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Cloth",
		Bricks = {
			Color3.fromRGB(240, 134, 38),
			Color3.fromRGB(204, 200, 192),
			Color3.fromRGB(240, 134, 38),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(240, 134, 38),
	},
	CollisionSize = Vector3.new(3, 4, 3),
	Mass = 1,
	BaseMaxHealth = 32,
	BaseDamage = 7,
	BaseMovementSpeed = 16,
	WalkClipSpeed = 16,
	-- Out of the bite's reach and inside the line's; nearer than Back it scuttles off again.
	StandOff = { Hold = 21, Back = 11 },
	-- About an eighth of the way round from the crowd: far enough to be seen past its front, near enough that its line still
	-- pulls toward the horde.
	Flank = { Degrees = 45, From = 60, Bend = 0.72, Pace = 0.65 },
	Attacks = {
		-- The line (CreaturesService's BentMiner): the warning is up 0.94 s, its flight after the spit with it. Its hit only
		-- stings: what it does is the drag. Radius is the longest it is, Width a little over a body.
		{
			Kind = "Own",
			Range = 28,
			MinRange = 13,
			Delay = 0.8,
			Cooldown = 0.5,
			DamageScale = 0.5,
			Radius = 34,
			Shape = "Line",
			Width = 3.5,
			AnimationName = "Silk",
			ClipImpact = 0.8,
			Sound = "Silk",
			BlowSound = "SilkHit",
		},
		{ Kind = "Melee", Range = 2, Delay = 0.6, Cooldown = 1, DamageScale = 1 },
	},
	HitStunTime = 0.3,
	RiseSeconds = 1.6,
	BurrowSeconds = 1,
	Maps = MapFamilies.CAVE,
	IntroRound = 21,
	SpawnWeight = 1.5,
	MostAlive = 8,
	GoldDrop = 4,
	Shard = { Type = EShardsIds.Fast, Chance = 0.05 },
}

return table.freeze(data)
