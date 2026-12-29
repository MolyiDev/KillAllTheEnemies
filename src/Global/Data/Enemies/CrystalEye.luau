local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- Stands over the crowd on four tall legs, stares, then fires a straight beam: step out of its line or get behind cover.
local data: TData.TEnemy = {
	Id = EEnemiesIds.CrystalEye,
	Name = "Crystal Eye",
	Enabled = true,
	IndexTags = { "FIRES A BEAM", "STABS UP CLOSE" },
	Description = "An eye on tall crystal legs. It stares over the crowd, then burns a straight line through it.",
	ModelName = "CrystalEye",
	IndexIcon = EIcons.EnemyCrystalEye,
	IndexSilhouette = EIcons.EnemyCrystalEyeSilhouette,
	AnimationSet = "CrystalEye",
	IsCreature = true,
	Sounds = { Group = "Enemies.CrystalEye", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	CollisionSize = Vector3.new(4, 8, 4),
	-- The eye and its shell alone, measured off the model (3.2 to 7.3 studs up, 2.6 to 3.4 to each side) and let down a
	-- little for the beam's crouch: a shot between its legs goes through, and so does one at a leg.
	AimPieces = {
		{ Ahead = 0, Bottom = 2.4, Height = 5.4, Radius = 2.9 },
	},
	Mass = 2,
	BaseMaxHealth = 60,
	BaseDamage = 18,
	BaseMovementSpeed = 8,
	WalkClipSpeed = 8,
	-- Never nearer than the camera stands off its player: closer, its legs and shell fill the view.
	StandOff = { Hold = 34, Back = 20 },
	Attacks = {
		-- Both blades driven down 6.6 studs ahead, on whoever came in under it.
		{
			Kind = "Melee",
			Range = 2.5,
			Delay = 0.6,
			Cooldown = 1.1,
			DamageScale = 1,
			AnimationName = "Stab",
			Sound = "Stab",
		},
		-- Its beam (CreaturesService's CrystalEye): 1.2 s of warning down the line, 0.8 s of fire, and the clip's own time
		-- to stand back up, all of it held (Delay is the clip, not the wait for the blow). Radius is past Range, so a
		-- player walking straight back does not walk out of it.
		{
			Kind = "Own",
			Shape = "Line",
			Radius = 48,
			Width = 4,
			Range = 38,
			MinRange = 8,
			Delay = 2.9,
			Cooldown = 2.6,
			DamageScale = 1.4,
			AnimationName = "Beam",
			ClipImpact = 2.9,
			Sound = "Beam",
			BlowSound = "EyeBeamHit",
		},
	},
	HitStunTime = 0.3,
	RiseSeconds = 2.5,
	BurrowSeconds = 1.05,
	Maps = MapFamilies.CAVE,
	IntroRound = 14,
	SpawnWeight = 1.4,
	MostAlive = 5,
	GoldDrop = 6,
	Shard = { Type = EShardsIds.Magic, Chance = 0.08 },
}

return table.freeze(data)
