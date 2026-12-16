local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A falcon-headed servant with a gold wing on each arm (Models.md 98). It flies (Flight), circling over the crowd, and
-- dives into its target: it rears up, then comes down head first on a circle round where they stood (its Pounce),
-- slams into the floor and lies stunned there before it flies back up. The answer is to move off the mark, then to
-- shoot it while it is down (PlanEnemies.md 4).
local data: TData.TEnemy = {
	Id = EEnemiesIds.FalconDiver,
	Name = "Falcon Diver",
	Enabled = true,
	Description = "Circles over the crowd on golden wings, then dives and slams into the ground where you stand.",
	ModelName = "MummyFalcon",
	IndexIcon = EIcons.EnemyFalconDiver,
	IndexSilhouette = EIcons.EnemyFalconDiverSilhouette,
	AnimationSet = "MummyFalcon",
	Sounds = { Group = "Enemies.FalconDiver", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Colors = {
		Skin = Color3.fromRGB(80, 90, 118),
		Top = Color3.fromRGB(186, 122, 30),
		Legs = Color3.fromRGB(104, 62, 30),
	},
	CollisionSize = Vector3.new(2, 5, 1.4),
	Mass = 0.8,
	BaseMaxHealth = 30,
	BaseDamage = 10,
	BaseMovementSpeed = 14,
	Flight = { Height = 9, Spread = 1.5, Climb = 12, Rear = 2.5, Orbit = 13 },
	Attacks = {
		{
			Kind = "Pounce",
			Range = 26,
			MinRange = 6,
			Delay = 1.25,
			-- Longer than the stun and the climb back up, so it never dives again from the floor.
			Cooldown = 4.2,
			DamageScale = 1.5,
			Radius = 5,
			AtTarget = true,
			AnimationName = "Dive",
			BlowSound = "FalconSlam",
			ClipImpact = 1.2,
			-- It rears up for this share of the wind-up, then dives for the rest.
			LeaveShare = 0.55,
			StunSeconds = 1.6,
			KnockUp = 28,
		},
	},
	HitStunTime = 0.25,
	RiseSeconds = 1.6,
	IntroRound = 9,
	SpawnWeight = 1.5,
	GoldDrop = 3,
	Shard = { Type = EShardsIds.Fast, Chance = 0.04 },
}

return table.freeze(data)
