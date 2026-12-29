local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- Hangs from the cave's roof and ties threads to two monsters near it, which take less damage. Kill it first: all it holds
-- fall stunned.
local data: TData.TEnemy = {
	Id = EEnemiesIds.WebSpinner,
	Name = "Web Spinner",
	Enabled = true,
	Description = "Hangs from the roof and pulls its threads. The monsters it holds are hard to kill until you cut it down.",
	ModelName = "WebSpinner",
	IndexIcon = EIcons.EnemyWebSpinner,
	IndexSilhouette = EIcons.EnemyWebSpinnerSilhouette,
	AnimationSet = "WebSpinner",
	IsCreature = true,
	Sounds = { Group = "Enemies.WebSpinner", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	CollisionSize = Vector3.new(3, 12.5, 3),
	Mass = 2,
	BaseMaxHealth = 60,
	BaseDamage = 8,
	-- A little under the miners' 12, so its puppets lead it to the fight by less than a thread before it is there too.
	BaseMovementSpeed = 10,
	WalkClipSpeed = 7,
	IsOverhead = true,
	-- Its body as it hangs, over everybody's heads: the cage of ribs, from the jaws to the thread.
	AimPieces = { { Ahead = 0.2, Bottom = 7.6, Height = 8, Radius = 2 } },
	-- Over the fight and out of a jump's reach: with its puppets at a player's feet the threads are well under what snaps
	-- them (CreaturesService's WebSpinner).
	StandOff = { Hold = 16, Back = 8 },
	Attacks = {
		-- Its threads thrown at the two monsters best placed under its hands, whoever its target is: Range only keeps it from
		-- casting on a crowd still far from the fight.
		{
			Kind = "Own",
			Range = 55,
			Delay = 0.8,
			Cooldown = 0.5,
			DamageScale = 0,
			AnimationName = "Cast",
			ClipImpact = 0.8,
			Sound = "Cast",
		},
	},
	Maps = MapFamilies.CAVE,
	IntroRound = 41,
	SpawnWeight = 0.7,
	MostAlive = 5,
	GoldDrop = 6,
	Shard = { Type = EShardsIds.Magic, Chance = 0.06 },
}

return table.freeze(data)
