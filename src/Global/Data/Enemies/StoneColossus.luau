local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local TData = require(ReplicatedStorage.Types.TData)

-- A granite pharaoh at twice R6 (Models.md 99), a miniboss among the crowd: slow, and nothing staggers or moves it
-- (IsUnstoppable), so the answer is to clear what walks with it, then focus it.
local data: TData.TEnemy = {
	Id = EEnemiesIds.StoneColossus,
	Name = "Stone Colossus",
	Enabled = true,
	Description = "A granite pharaoh twice your height. Nothing pushes it back, and the ground shakes where it stamps.",
	ModelName = "MummyColossus",
	IndexIcon = EIcons.EnemyStoneColossus,
	IndexSilhouette = EIcons.EnemyStoneColossusSilhouette,
	AnimationSet = "MummyColossus",
	Sounds = { Group = "Enemies.Troll", Attack = "Attack", IsBloodless = true },
	Colors = {
		Skin = Color3.fromRGB(155, 134, 141),
		Top = Color3.fromRGB(125, 105, 117),
		Legs = Color3.fromRGB(186, 122, 30),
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
		},
	},
	IsUnstoppable = true,
	RiseSeconds = 3.4,
	IntroRound = 15,
	-- A miniboss: about one every other wave at 20, one a wave by 40.
	SpawnWeight = 0.15,
	GoldDrop = 30,
	Shard = { Type = EShardsIds.Heavy, Chance = 0.25 },
}

return table.freeze(data)
