local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A flying pickaxe (Assets/models/Enemies/Dino). It circles over the crowd (Flight), rears up and falls on a circle round
-- where its target stood (its Pounce), and STICKS there by its beak until it wrenches itself loose. The answer is to move
-- off the mark, then to shoot it while it is stuck. Its times are its clips' own (Dive, Stun, TakeOff).
local data: TData.TEnemy = {
	Id = EEnemiesIds.Pterodactyl,
	Name = "Pterodactyl",
	Enabled = true,
	Description = "A flying skeleton with a beak like a pickaxe. It dives at you, and gets its beak stuck in the ground if you dodge.",
	ModelName = "Pterodactyl",
	IndexIcon = EIcons.EnemyPterodactyl,
	IndexSilhouette = EIcons.EnemyPterodactylSilhouette,
	AnimationSet = "Pterodactyl",
	IsCreature = true,
	Sounds = { Group = "Enemies.Pterodactyl", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(64, 214, 86),
		},
		Hero = Color3.fromRGB(64, 214, 86),
	},
	CollisionSize = Vector3.new(2.6, 5, 2.6),
	-- Its body and its head ahead of it, as it flies and as it hangs from its beak (pteroTune.STUCK).
	AimPieces = {
		{ Ahead = -0.6, Bottom = 1.6, Height = 4, Radius = 2 },
		{ Ahead = 3.4, Bottom = 2.4, Height = 3, Radius = 1.5 },
	},
	Mass = 0.8,
	BaseMaxHealth = 30,
	BaseDamage = 10,
	BaseMovementSpeed = 14,
	Flight = { Height = 8, Spread = 1.5, Climb = 12, Rear = 2.5, Orbit = 13 },
	Attacks = {
		{
			Kind = "Pounce",
			-- Past where a runner (22 studs a second) is as it lands: nearer, it could never be thrown ahead of one.
			Range = 38,
			MinRange = 6,
			Delay = 1.25,
			-- Longer than the stun and the climb back up, so it never dives again from the floor.
			Cooldown = 7,
			DamageScale = 1.5,
			Radius = 5,
			AtTarget = true,
			AnimationName = "Dive",
			BlowSound = "PteroPick",
			ClipImpact = 1.2,
			-- It rears up for this share of the wind-up, then falls for the rest.
			LeaveShare = 0.55,
			StunSeconds = 1.6,
			KnockUp = 28,
		},
	},
	HitStunTime = 0.25,
	RiseSeconds = 1.6,
	Maps = MapFamilies.TOMB,
	IntroRound = 21,
	SpawnWeight = 1.5,
	GoldDrop = 3,
	Shard = { Type = EShardsIds.Fast, Chance = 0.04 },
}

return table.freeze(data)
