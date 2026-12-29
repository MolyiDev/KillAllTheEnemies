local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- A mummy in a blue robe with a staff of crystals (Models.md 94): from afar it lobs a curse onto where its target
-- stands, its circle on the floor the whole way down (a Slam at the target), so the answer is to step out.
local data: TData.TEnemy = {
	Id = EEnemiesIds.CursedPriest,
	Name = "Cursed Priest",
	Enabled = true,
	Description = "Keeps back behind the crowd and casts a cursed orb from its staff onto wherever you stand.",
	ModelName = "MummyPriest",
	IndexIcon = EIcons.EnemyCursedPriest,
	IndexSilhouette = EIcons.EnemyCursedPriestSilhouette,
	AnimationSet = "MummyPriest",
	Sounds = { Group = "Enemies.CursedPriest", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Linen",
		Hue = Color3.fromRGB(84, 104, 214),
		Bricks = {
			Color3.fromRGB(44, 54, 150),
			Color3.fromRGB(44, 54, 150),
			Color3.fromRGB(238, 178, 54),
			Color3.fromRGB(44, 54, 150),
		},
		Hero = Color3.fromRGB(44, 54, 150),
	},
	CollisionSize = Vector3.new(2, 6, 1.4),
	Mass = 1,
	BaseMaxHealth = 40,
	BaseDamage = 14,
	BaseMovementSpeed = 10,
	StandOff = { Hold = 26, Back = 13 },
	Attacks = {
		{
			Kind = "Slam",
			-- Past where a runner (22 studs a second) is as it lands: nearer, it could never be thrown ahead of one.
			Range = 42,
			Delay = 1.8,
			Cooldown = 6.5,
			DamageScale = 1,
			Radius = 6,
			AtTarget = true,
			AnimationName = "Cast",
			BlowSound = "CurseBurst",
			-- The clip's thrust sends the orb, which flies the rest of the wind-up onto the circle.
			ClipImpact = 0.9,
			Thrown = "Orb",
			ThrowShare = 0.5,
		},
	},
	HitStunTime = 0.3,
	RiseSeconds = 2.05,
	Maps = MapFamilies.TOMB,
	IntroRound = 10,
	SpawnWeight = 1.8,
	GoldDrop = 4,
	Shard = { Type = EShardsIds.Magic, Chance = 0.07 },
}

return table.freeze(data)
