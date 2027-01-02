local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- Wave 80's boss for a squad that stays (PlanDeep.md section 2): a white-hot core with the pieces of a giant round it, whose two
-- hands are free and go anywhere on the map. What he does and when is Server/Utils/coreGiant's (Kinds/Shattered); his beats and
-- reaches are GiantCore's. Attacks only name his body's clips, for the clients and the console (bossmove). Enabled is false until
-- the game past wave 20 is live: DeepCore brings him.

-- A clip of his, `length` seconds.
local function clip(name: string, length: number): TData.TEnemyAttack
	return {
		Kind = "Own",
		Range = 1000,
		Delay = 0,
		Length = length,
		Cooldown = 0,
		DamageScale = 1,
		AnimationName = name,
	}
end

local data: TData.TEnemy = {
	Id = EEnemiesIds.ShatteredGiant,
	Name = "Shattered Giant",
	Enabled = false,
	Description = "A giant that burst apart and holds together by its light. Its two hands go about by themselves.",
	IndexTags = { "HANDS", "PULLS", "SLABS" },
	ModelName = "ShatteredGiant",
	IndexIcon = EIcons.EnemyShatteredGiant,
	IndexSilhouette = EIcons.EnemyShatteredGiantSilhouette,
	AnimationSet = "ShatteredGiant",
	Pieces = {
		Of = "Stone",
		Bricks = {
			Color3.fromRGB(52, 44, 58),
			Color3.fromRGB(178, 96, 255),
			Color3.fromRGB(78, 66, 88),
			Color3.fromRGB(255, 120, 40),
			Color3.fromRGB(52, 44, 58),
		},
		Hero = Color3.fromRGB(178, 96, 255),
	},
	-- Twice GiantCore.BODY_RADIUS: what the crowd is kept off and what an area blow has to touch.
	CollisionSize = Vector3.new(26, 26, 26),
	-- The core and the pieces round it, his chest and the skull's halves; his hands are bodies of their own (GiantHand).
	AimPieces = {
		{ Ahead = 0, Bottom = 8, Height = 26, Radius = 9 },
		{ Ahead = 8, Bottom = 20, Height = 24, Radius = 8 },
		{ Left = 17.5, Ahead = 0, Bottom = 20, Height = 14, Radius = 6 },
		{ Left = -17.5, Ahead = 0, Bottom = 20, Height = 14, Radius = 6 },
	},
	Mass = 1000000,
	-- Five minutes solo at wave 80 for the median player there (Balance.md, "The great pool's giants").
	BaseMaxHealth = 5700,
	-- What a barricade of a player's takes; a player loses a share of their own health (TEnemyAttack.HealthShare).
	BaseDamage = 40,
	BaseMovementSpeed = 0,
	-- The first is where a body with nothing begun points.
	Attacks = {
		clip("SendL", 1.6),
		clip("SendR", 1.6),
		clip("Collapse", 6.2),
		clip("Lock", 10.8),
		clip("HurtL", 1.5),
		clip("HurtR", 1.5),
		clip("Bare", 6.6),
		-- His hands' moves, for the console alone (bossmove): no clip of his body's.
		clip("Hunt", 4.4),
		clip("Cage", 5.4),
		clip("Clap", 4.9),
		clip("Rip", 3.4),
		-- Up out of his Bare into Lock (GiantClips).
		clip("LockUp", 10.8),
	},
	IntroRound = 80,
	SpawnWeight = 0,
	IsBoss = true,
	IsFixed = true,
	GoldDrop = 350,
	Shard = { Type = EShardsIds.Boss, Chance = 0.5 },
	Boss = {
		Title = "SHATTERED GIANT",
		Subtitle = "WHERE ARE ITS HANDS?",
		Icon = EIcons.ShatteredGiant,
		Giant = "Shattered",
		TempoStart = 1,
		TempoEnd = 1,
		WindupTempoMin = 1,
		OpeningSeconds = 1.2,
		-- Nothing below is his: he neither walks, charges nor dives through the floor. TEnemyBoss asks for each.
		TurnRate = 0,
		BodyFront = 13,
		BodyHalfWidth = 13,
		ChaseSeconds = math.huge,
		StrandedSeconds = math.huge,
		FrontArc = 180,
		RearArc = 0,
		UnderRadius = 0,
		SkidStop = 1,
		SkidLength = 1,
		TurnLength = 1,
		DiveUnder = 1.9,
		DiveSinkLength = 2.3,
		DiveSpeed = 0,
		DiveRiseImpact = 0.417,
		DiveRiseLength = 2.6,
		ReassembleLength = 0,
		WalkSpeed = 1,
		ChargeSpeed = 1,
		WalkSteps = {},
		ChargeSteps = {},
		DeathDown = 7.8,
		DeathLength = 15,
		EndingScene = EStoryScenes.ShatteredGiantFall,
		-- His Rise: out of the pool he stands in.
		Intro = { Length = 18.5, ShotsAhead = 0, IdleAt = 8, End = 18.5, Scene = "Shattered" },
	},
}

return table.freeze(data)
