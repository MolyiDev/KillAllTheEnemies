local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A long-necked skeleton held together by the T-Rex's green light (Assets/models/Enemies/Dino): a crane made of bone. The
-- T-Rex raises four to hold his shield up (his Summon), and now and then one walks with the horde (Visits). At most four
-- are ever alive, so it is drawn at a boss's detail. Its three blows are its kind's (CreaturesService/Kinds/LongNeck),
-- timed by its clips (longNeckTune).
local data: TData.TEnemy = {
	Id = EEnemiesIds.LongNeck,
	Name = "Long Neck",
	Enabled = true,
	Description = "It rears up and drops its whole neck on you, and its head gets stuck in the ground.",
	ModelName = "LongNeck",
	IndexIcon = EIcons.EnemyLongNeck,
	IndexSilhouette = EIcons.EnemyLongNeckSilhouette,
	AnimationSet = "LongNeck",
	IsCreature = true,
	Sounds = { Group = "Enemies.LongNeck", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(64, 214, 86),
		},
		Hero = Color3.fromRGB(64, 214, 86),
	},
	-- 4.4 as the Stone Colossus: at 5 it wedged for good in the Fossil Dig's narrowest way (tools/maps/crowd.luau).
	CollisionSize = Vector3.new(4.4, 10, 4.4),
	-- Its barrel, its rump and tail, its neck, its head. With its head stuck in the floor its kind swaps these for
	-- longNeckTune.STUCK.
	AimPieces = {
		{ Ahead = 0.6, Bottom = 0, Height = 8.2, Radius = 3 },
		{ Ahead = -6, Bottom = 2.2, Height = 4.6, Radius = 2 },
		{ Ahead = 6, Bottom = 5, Height = 6, Radius = 1.6 },
		{ Ahead = 9.6, Bottom = 7.6, Height = 4.8, Radius = 2.1 },
	},
	Mass = 10,
	BaseMaxHealth = 600,
	BaseDamage = 30,
	BaseMovementSpeed = 7,
	WalkClipSpeed = 6.2,
	IsUnstoppable = true,
	-- It stands a neck's length off: under its chin there is nothing for its neck to come down on.
	StandOff = { Hold = 9.5, Back = 3 },
	Attacks = {
		-- Its whole neck down on a line ahead of it, and its head stuck there after: sidestep, then shoot it.
		{
			Kind = "Own",
			Range = 14,
			MinRange = 5,
			Delay = 1.3,
			-- From the blow: past the rest of the clip (longNeckTune.SLAM.LENGTH) and a moment on its feet.
			Cooldown = 3.2,
			DamageScale = 1.2,
			Shape = "Line",
			Radius = 15.5,
			Width = 5,
			KnockUp = 30,
			AnimationName = "NeckSlam",
			ClipImpact = 1.3,
			Sound = "NeckSlam",
			BlowSound = "LongNeckSlam",
		},
		-- Its club all the way round it: out of the circle.
		{
			Kind = "Own",
			Range = 9,
			Delay = 1.1,
			Cooldown = 2.6,
			DamageScale = 0.9,
			Radius = 11,
			KnockUp = 34,
			AnimationName = "TailSpin",
			ClipImpact = 1.1,
			Sound = "TailSpin",
			BlowSound = "LongNeckSpin",
		},
		-- A boulder bitten out of the floor and slung at who keeps away; one of them throws at a time (its kind). Delay is
		-- where the clip lets go (1.75) and the longest flight.
		{
			Kind = "Own",
			Range = 42,
			MinRange = 19,
			Delay = 2.35,
			Cooldown = 5,
			DamageScale = 0.8,
			Radius = 7,
			AtTarget = true,
			KnockUp = 30,
			AnimationName = "Boulder",
			ClipImpact = 2.35,
			Sound = "Boulder",
			BlowSound = "LongNeckRock",
		},
	},
	IndexTags = { "GETS STUCK", "SPINS ITS TAIL", "THROWS ROCKS" },
	-- Its climb is 3.8: held past it by what a body is let go early (EnemiesCore.RISE_WALKS_EARLY), or it walks off in the
	-- middle of shaking the dirt from its whole length.
	RiseSeconds = 4.4,
	BurrowSeconds = 1.85,
	Maps = MapFamilies.TOMB,
	IntroRound = 10,
	SpawnWeight = 0,
	Visits = { From = 10, Every = 5, TwoFrom = 30, Most = 2 },
	GoldDrop = 30,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.25 },
}

return table.freeze(data)
