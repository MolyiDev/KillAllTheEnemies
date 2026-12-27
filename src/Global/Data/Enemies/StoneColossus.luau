local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A granite pharaoh at twice R6 (Models.md 99), a miniboss among the crowd: slow, and nothing staggers or moves it
-- (IsUnstoppable), so the answer is to clear what walks with it, then focus it. Too slow to catch anyone who keeps
-- away, it tears a boulder out of the floor and throws it at them (its Throw), aimed as the crowd's warnings are
-- (crowdTactics: ahead of a runner, onto an escape a partner's warning leaves open).
local data: TData.TEnemy = {
	Id = EEnemiesIds.StoneColossus,
	Name = "Stone Colossus",
	Enabled = true,
	Description = "A granite pharaoh twice your height. Nothing pushes it back, and the ground shakes where it stamps.",
	ModelName = "MummyColossus",
	IndexIcon = EIcons.EnemyStoneColossus,
	IndexSilhouette = EIcons.EnemyStoneColossusSilhouette,
	AnimationSet = "MummyColossus",
	Sounds = { Group = "Enemies.StoneColossus", Idle = "Idle", Attack = "Attack", Death = "Death", IsBloodless = true },
	Pieces = {
		Of = "Stone",
		Hue = Color3.fromRGB(176, 150, 156),
		Bricks = {
			Color3.fromRGB(160, 134, 140),
			Color3.fromRGB(114, 92, 98),
			Color3.fromRGB(160, 134, 140),
			Color3.fromRGB(160, 134, 140),
			Color3.fromRGB(238, 178, 54),
		},
		Hero = Color3.fromRGB(160, 134, 140),
	},
	CollisionSize = Vector3.new(4.4, 10.6, 3.7),
	Mass = 10,
	BaseMaxHealth = 600,
	BaseDamage = 30,
	BaseMovementSpeed = 6,
	Attacks = {
		{
			Kind = "Slam",
			Range = 9,
			Delay = 1.8,
			Cooldown = 3.5,
			DamageScale = 1,
			Radius = 11,
			AnimationName = "Slam",
			BlowSound = "ColossusSlam",
			ClipImpact = 1.2,
		},
		-- Its stamp: a short ring rolling out of the floor round it, every few steps it takes.
		{
			Kind = "Shockwave",
			Range = 26,
			Delay = 0.6,
			Cooldown = 2.4,
			DamageScale = 0.4,
			Radius = 10,
			Speed = 26,
			AnimationName = "Stomp",
			Sound = "Stomp",
			BlowSound = "ColossusStomp",
		},
		-- Its throw, only at someone out of its reach (MinRange): the fist through the floor, the boulder hauled out on
		-- it, swung back and wheeled over the top, let go at 1.6 of its clip (two thirds of the wind-up), landing as the
		-- wind-up ends. Whoever it lands on is thrown up off the floor.
		{
			Kind = "Slam",
			Range = 36,
			MinRange = 14,
			Delay = 2.4,
			Cooldown = 6,
			DamageScale = 0.8,
			Radius = 7,
			AtTarget = true,
			KnockUp = 30,
			AnimationName = "Throw",
			-- Its body all through the wind-up and its roar as it heaves (its fist through the floor and the rock in the
			-- air are mummyFx's, the landing its BlowSound).
			Sound = "Throw",
			BlowSound = "ColossusRockLand",
			ClipImpact = 1.6,
			Thrown = "Rock",
			ThrowShare = 1.6 / 2.4,
		},
	},
	IsUnstoppable = true,
	RiseSeconds = 3.4,
	Maps = MapFamilies.TOMB,
	IntroRound = 15,
	-- A miniboss: about one every other wave at 20, one a wave by 40.
	SpawnWeight = 0.15,
	GoldDrop = 30,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.25 },
}

return table.freeze(data)
