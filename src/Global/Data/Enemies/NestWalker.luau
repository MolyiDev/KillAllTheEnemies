local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- The cave's miniboss: four eggs on its back hatch Cave Scorpions, and a player can run under it. Shoot the eggs first.
local data: TData.TEnemy = {
	Id = EEnemiesIds.NestWalker,
	Name = "Nest Walker",
	Enabled = true,
	Description = "A walking nest, tall enough to run under. The eggs on its back hatch more monsters until you pop them.",
	ModelName = "NestWalker",
	IndexIcon = EIcons.EnemyNestWalker,
	IndexSilhouette = EIcons.EnemyNestWalkerSilhouette,
	AnimationSet = "NestWalker",
	IsCreature = true,
	Sounds = { Group = "Enemies.NestWalker", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(190, 198, 216),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	-- Its body is 6 studs up on legs 17 apart: the crowd and the players walk under it, and it fills no way in.
	IsOverhead = true,
	-- No wider than 4: a body is held off walls by half of it, and the cave's narrowest ways are 4 studs (at 5 it wedged in
	-- them for good, tools/maps/crowd.luau).
	CollisionSize = Vector3.new(4, 13, 4),
	-- Its body and its head; a shot goes by between its legs, and its eggs are bodies of their own (NestEgg). With its
	-- belly on the floor its kind swaps these for walkerTune.DOWN.
	AimPieces = {
		{ Ahead = 0, Bottom = 6, Height = 5, Radius = 4.2 },
		{ Ahead = 6, Bottom = 6.2, Height = 4.2, Radius = 2 },
	},
	Mass = 10,
	BaseMaxHealth = 650,
	BaseDamage = 30,
	BaseMovementSpeed = 7,
	WalkClipSpeed = 7,
	IsUnstoppable = true,
	Attacks = {
		-- Up on its hind legs, both fore hoofs down: the cone takes in where they land, 11 studs out at 53 degrees to each
		-- side. Who runs in under it is behind it.
		{
			Kind = "Slam",
			Range = 13,
			MinRange = 6,
			Delay = 1.1,
			Cooldown = 2.6,
			DamageScale = 1,
			Shape = "Cone",
			Angle = 120,
			Radius = 14,
			KnockUp = 38,
			AnimationName = "Stomp",
			ClipImpact = 1.1,
			Sound = "Stomp",
			BlowSound = "WalkerStomp",
		},
		-- Its belly on whoever is under it: out by any side before it falls.
		{
			Kind = "Slam",
			Range = 6,
			Delay = 1.3,
			Cooldown = 2.8,
			DamageScale = 1.4,
			Radius = 7.5,
			KnockUp = 30,
			AnimationName = "Crush",
			ClipImpact = 1.3,
			Sound = "Crush",
			BlowSound = "WalkerCrush",
		},
	},
	IndexTags = { "HATCHES MORE", "STOMPS", "CRUSHES" },
	RiseSeconds = 3.2,
	BurrowSeconds = 1,
	Maps = MapFamilies.CAVE,
	IntroRound = 28,
	SpawnWeight = 0.15,
	MostAlive = 2,
	GoldDrop = 32,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.25 },
}

return table.freeze(data)
