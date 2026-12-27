local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

-- The Spider Queen's egg sacs (its Brood): four laid round the arena while it hangs out of reach. Each still whole when
-- it drops bursts into Spiderlings. They never move or strike; they are the party's targets for a while.
-- Never drawn into a wave.
local data: TData.TEnemy = {
	Id = EEnemiesIds.EggSac,
	Name = "Egg Sac",
	Enabled = true,
	Description = "A pulsing sac the Spider Queen leaves behind. Whatever is still inside when it comes down hatches.",
	ModelName = "SpiderEggSac",
	ComesWith = EEnemiesIds.SpiderQueen,
	IndexIcon = EIcons.EnemyEggSac,
	IndexSilhouette = EIcons.EnemyEggSacSilhouette,
	AnimationSet = "EggSac",
	Pieces = {
		Of = "Silk",
		Bricks = {
			Color3.fromRGB(240, 234, 222),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(240, 234, 222),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	Glow = Color3.fromRGB(255, 70, 50),
	CollisionSize = Vector3.new(4, 5.2, 4),
	Mass = 50,
	BaseMaxHealth = 70,
	BaseDamage = 0,
	BaseMovementSpeed = 0,
	Attacks = {},
	IntroRound = 15,
	SpawnWeight = 0,
	GoldDrop = 12,
}

return table.freeze(data)
