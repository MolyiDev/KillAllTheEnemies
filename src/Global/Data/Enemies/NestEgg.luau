local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- An egg on a Nest Walker's back: a small body riding it (CreaturesService's NestWalker puts it where the walker's is),
-- so every gun, blast and ability hits it by itself. In no count, no cap and no index, and worth nothing (Tags.Cursed);
-- drawn by its walker's own rig.
local data: TData.TEnemy = {
	Id = EEnemiesIds.NestEgg,
	Name = "Nest Egg",
	Enabled = true,
	Description = "Rides on a Nest Walker's back and hatches monsters. Pop it.",
	ModelName = "NestEgg",
	AnimationSet = "NestWalker",
	IsCreature = true,
	Sounds = { Group = "Enemies.NestWalker", Hit = "EggHit", Death = "EggPop", IsBloodless = true },
	-- The yolk's red light, its shell.
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(198, 174, 132),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	-- Its aim (EnemiesCore.AimShape, from this with no rig): the egg, drawn 2.4 wide and 3 tall, and a little round it.
	CollisionSize = Vector3.new(3.2, 3.2, 3.2),
	Mass = 1000,
	-- Four of them are near half of what their mother takes.
	BaseMaxHealth = 75,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 14,
	SpawnWeight = 0,
	GoldDrop = 0,
	IsProp = true,
	IsScenery = true,
}

return table.freeze(data)
