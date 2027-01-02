local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- Wave 60's boss for a squad that stays (PlanDeep.md section 2): he throws prisms off his back, bends his Heart's light through
-- them, and is hurt by it when one is broken in time. What he does and when is Server/Utils/coreGiant's (Kinds/Molten); his beats
-- and reaches are GiantCore's. Attacks only name his clips, for the clients and the console (bossmove): their times here are their
-- lengths, nothing chooses by them. Enabled is false until the game past wave 20 is live: DeepCore brings him.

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
	Id = EEnemiesIds.MoltenGiant,
	Name = "Molten Giant",
	Enabled = false,
	Description = "A giant with a burning heart behind a lens. It throws prisms and bends its light through them.",
	IndexTags = { "THROWS", "BEAMS", "LAVA" },
	ModelName = "MoltenGiant",
	IndexIcon = EIcons.EnemyMoltenGiant,
	IndexSilhouette = EIcons.EnemyMoltenGiantSilhouette,
	AnimationSet = "MoltenGiant",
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
	-- Off his rest pose (MoltenGiant/model/rig.json): trunk first (its AimShape), head, the fan of his back, then each shoulder,
	-- his hand on the edge and his hammer, so he is hit from any side.
	AimPieces = {
		{ Ahead = 0.5, Bottom = 0, Height = 24, Radius = 8.5 },
		{ Ahead = 7, Bottom = 17, Height = 10, Radius = 4.5 },
		{ Ahead = -9, Bottom = 24, Height = 20, Radius = 9 },
		{ Left = 14, Ahead = 0, Bottom = 8, Height = 14, Radius = 4.5 },
		{ Left = -14.5, Ahead = 0, Bottom = 8, Height = 14, Radius = 4.5 },
		{ Left = 15.5, Ahead = 11, Bottom = 0, Height = 8, Radius = 5 },
		{ Left = -17, Ahead = 15, Bottom = 0, Height = 12, Radius = 7.5 },
	},
	Mass = 1000000,
	-- Four and a quarter minutes solo at wave 60 for the median player there (Balance.md, "The great pool's giants").
	BaseMaxHealth = 7000,
	-- What a barricade of a player's takes; a player loses a share of their own health (TEnemyAttack.HealthShare).
	BaseDamage = 40,
	BaseMovementSpeed = 0,
	-- The first is where a body with nothing begun points.
	Attacks = {
		clip("Prisms", 3.4),
		clip("Prisms4", 3.4),
		clip("Prisms5", 3.4),
		clip("Ray", 5.2),
		clip("RayL", 5.2),
		clip("RayR", 5.2),
		clip("LighthouseL", 12),
		clip("LighthouseR", 12),
		clip("Meltdown", 7.2),
		clip("Hammer", 3.6),
		clip("HammerL", 3.6),
		clip("HammerR", 3.6),
		clip("OverloadIn", 1.4),
		clip("Overload", 7.5),
		clip("Release", 2.8),
		clip("Stagger", 5.6),
		-- As he throws one or two.
		clip("Prisms1", 3.4),
		clip("Prisms2", 3.4),
		-- Killed with it up, or down in the floor: Death from its second second on (GiantClips).
		clip("DeathHigh", 16),
		clip("DeathLow", 16),
		-- Broken off as his light is out, or on its way: it goes off in his own chest (GiantMolten).
		clip("Backfire", 5.6),
		clip("BackfireL", 5.6),
		clip("BackfireR", 5.6),
	},
	IntroRound = 60,
	SpawnWeight = 0,
	IsBoss = true,
	IsFixed = true,
	GoldDrop = 300,
	Shard = { Type = EShardsIds.Boss, Chance = 0.5 },
	Boss = {
		Title = "MOLTEN GIANT",
		Subtitle = "THE LIGHT THAT BURNS",
		Icon = EIcons.MoltenGiant,
		Giant = "Molten",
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
		DeathDown = 5.92,
		DeathLength = 16,
		EndingScene = EStoryScenes.MoltenGiantFall,
		-- His Rise: out of the pool he stands in.
		Intro = { Length = 20.8, ShotsAhead = 0, IdleAt = 6, End = 20.8, Scene = "Molten" },
	},
}

return table.freeze(data)
