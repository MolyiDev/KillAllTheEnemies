local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local MapFamilies = require(ReplicatedStorage.Types.Enums.MapFamilies)
local TData = require(ReplicatedStorage.Types.TData)

-- Shut in its mine cart it takes little damage; it opens to snap its claw. The answer is WHEN, where the Guard's is WHERE.
local data: TData.TEnemy = {
	Id = EEnemiesIds.CartCrab,
	Name = "Cart Crab",
	Enabled = true,
	Description = "A crab living in a mine cart. Shut inside, bullets barely scratch it. It has to open up to snap.",
	ModelName = "CartCrab",
	IndexIcon = EIcons.EnemyCartCrab,
	IndexSilhouette = EIcons.EnemyCartCrabSilhouette,
	AnimationSet = "CartCrab",
	IsCreature = true,
	Sounds = { Group = "Enemies.CartCrab", Idle = "Idle", Attack = "Attack", Death = "Death" },
	Pieces = {
		Of = "Metal",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(112, 118, 136),
			Color3.fromRGB(214, 122, 46),
		},
		Hero = Color3.fromRGB(214, 122, 46),
	},
	-- No wider than 4, the cave's narrowest ways (NestWalker has the why).
	CollisionSize = Vector3.new(4, 5.6, 4),
	Mass = 3,
	BaseMaxHealth = 80,
	BaseDamage = 20,
	BaseMovementSpeed = 9,
	WalkClipSpeed = 9.1,
	Attacks = {
		{ Kind = "Melee", Range = 2, Delay = 0.6, Cooldown = 1, DamageScale = 1 },
		-- Out of its shut cart at who stands at its claw, started by its kind alone (no Range: CreaturesService/Kinds/
		-- CartCrab): a rattle, then the snap. The hard blow, so it is shown for a whole second.
		{
			Kind = "Own",
			Range = 0,
			Delay = 1,
			Cooldown = 0.5,
			DamageScale = 1.8,
			Shape = "Cone",
			Radius = 9,
			Angle = 90,
			KnockUp = 30,
			BlowSound = "CrabSnap",
		},
	},
	HitStunTime = 0.2,
	RiseSeconds = 1.9,
	BurrowSeconds = 1,
	Maps = MapFamilies.CAVE,
	IntroRound = 7,
	SpawnWeight = 2.2,
	MostAlive = 24,
	GoldDrop = 10,
	Shard = { Type = EShardsIds.Armored, Chance = 0.045 },
}

return table.freeze(data)
