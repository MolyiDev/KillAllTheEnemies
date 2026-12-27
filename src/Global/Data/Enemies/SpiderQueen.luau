local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local TData = require(ReplicatedStorage.Types.TData)

-- The Spider Queen (PlanBosses.md, "The Spider Queen's set"): a run's first boss, the easier of the two (Balance.md
-- section 8). Its blades chop a chevron in front, its feet stab a ring round it, it pounces on runners and onto decks,
-- it spits web at the back line (each glob leaves a sticky patch), and at each quarter of its health gone it hangs out
-- of reach while egg sacs pulse round the arena, throwing webs that hold whoever they land on for its young. It walks
-- in darts, round its target. Under 50% the volley spits 5, the stabs go round twice, a pounce chains and the blade
-- flurry joins. Every time is read off its clips (Assets/models/Bosses/Spider/anim/clips.json) and every spot off its
-- poses, turned into this frame: +X its left, +Z ahead, Root on the floor under its middle (the .blend's -X, +Y; played
-- at the .blend's size). Its walk is the game's IK, so it has no walk clip.
local data: TData.TEnemy = {
	Id = EEnemiesIds.SpiderQueen,
	Name = "Spider Queen",
	Enabled = true,
	Description = "A spider of bone and steel the size of a house. It chops with its blades, pounces and spits web.",
	IndexTags = { "SLASHES", "POUNCES", "SPITS WEB" },
	ModelName = "SpiderQueen",
	IndexIcon = EIcons.EnemySpiderQueen,
	IndexSilhouette = EIcons.EnemySpiderQueenSilhouette,
	AnimationSet = "Spider",
	HasLegIK = true,
	-- Only its voice at rest here: every other sound of its fight is BossController's (Client/Utils/spiderSounds).
	Sounds = { Group = "Bosses.SpiderQueen", Idle = "Idle" },
	Pieces = {
		Of = "Bone",
		Bricks = {
			Color3.fromRGB(190, 198, 216),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(233, 213, 170),
			Color3.fromRGB(233, 213, 170),
		},
		Hero = Color3.fromRGB(233, 213, 170),
	},
	CollisionSize = Vector3.new(14, 9, 14),
	-- The thorax and head, then the raised abdomen behind.
	AimPieces = {
		{ Ahead = 3.5, Bottom = 2, Height = 9, Radius = 5.5 },
		{ Ahead = -6.5, Bottom = 3.5, Height = 10, Radius = 5.5 },
	},
	Mass = 40,
	BaseMaxHealth = 3300,
	BaseDamage = 28,
	BaseMovementSpeed = 14,
	Attacks = {
		-- Both front blades cocked over its face, chopped down side by side and raked apart: a chevron of two lines. Its
		-- warning shows once the blades are up, 0.2 s into the clip: shown over the whole clip, a blade was stepped off
		-- with half a second to spare near death (Balance.md section 8).
		{
			Kind = "Slam",
			Shape = "Line",
			Width = 7,
			Facing = "Front",
			Range = 20,
			Delay = 0.65,
			Length = 1.9,
			Cooldown = 2.5,
			DamageScale = 1,
			AnimationName = "ScytheCross",
			Strikes = {
				{ At = 0.85, From = Vector3.new(0.49, 0, 16.23), To = Vector3.new(10.31, 0, 10.77) },
				{ At = 0.85, From = Vector3.new(-0.49, 0, 16.23), To = Vector3.new(-10.31, 0, 10.77) },
			},
		},
		-- Up on its toes, each foot stabbed down in turn round its body: in close under it, or out of the ring. A stab's
		-- circle reaches from 3.7 studs under its belly to past its Range: at 4 it was stepped out of in 0.2 s.
		{
			Kind = "Slam",
			Radius = 7,
			Facing = "Beside",
			Range = 17,
			Delay = 0.9,
			Length = 3.05,
			Cooldown = 4,
			DamageScale = 0.7,
			HealthAbove = 0.5,
			AnimationName = "Impale",
			Strikes = {
				{ At = 0.9, From = Vector3.new(8.4, 0, 9.46) },
				{ At = 1.1, From = Vector3.new(10.94, 0, 2.18) },
				{ At = 1.3, From = Vector3.new(9.78, 0, -4.59) },
				{ At = 1.5, From = Vector3.new(6.25, 0, -8.65) },
				{ At = 1.7, From = Vector3.new(-6.25, 0, -8.65) },
				{ At = 1.9, From = Vector3.new(-9.78, 0, -4.59) },
				{ At = 2.1, From = Vector3.new(-10.94, 0, 2.18) },
				{ At = 2.3, From = Vector3.new(-8.4, 0, 9.46) },
			},
		},
		{
			Kind = "Slam",
			Radius = 7,
			Facing = "Beside",
			Range = 17,
			Delay = 0.9,
			Length = 4.3,
			Cooldown = 4,
			DamageScale = 0.6,
			HealthBelow = 0.5,
			AnimationName = "Impale2",
			Strikes = {
				{ At = 0.9, From = Vector3.new(8.4, 0, 9.46) },
				{ At = 1.1, From = Vector3.new(10.94, 0, 2.18) },
				{ At = 1.3, From = Vector3.new(9.78, 0, -4.59) },
				{ At = 1.5, From = Vector3.new(6.25, 0, -8.65) },
				{ At = 1.7, From = Vector3.new(-6.25, 0, -8.65) },
				{ At = 1.9, From = Vector3.new(-9.78, 0, -4.59) },
				{ At = 2.1, From = Vector3.new(-10.94, 0, 2.18) },
				{ At = 2.3, From = Vector3.new(-8.4, 0, 9.46) },
				{ At = 2.5, From = Vector3.new(8.4, 0, 9.46) },
				{ At = 2.65, From = Vector3.new(10.94, 0, 2.18) },
				{ At = 2.8, From = Vector3.new(9.78, 0, -4.59) },
				{ At = 2.95, From = Vector3.new(6.25, 0, -8.65) },
				{ At = 3.1, From = Vector3.new(-6.25, 0, -8.65) },
				{ At = 3.25, From = Vector3.new(-9.78, 0, -4.59) },
				{ At = 3.4, From = Vector3.new(-10.94, 0, 2.18) },
				{ At = 3.55, From = Vector3.new(-8.4, 0, 9.46) },
			},
		},
		-- Left, right, left, each blade chopping down on its own side, then the chevron: read the side, step across.
		{
			Kind = "Slam",
			Shape = "Line",
			Width = 7,
			Facing = "Front",
			Range = 20,
			Delay = 0.7,
			Length = 3.6,
			Cooldown = 4,
			DamageScale = 0.6,
			HealthBelow = 0.5,
			AnimationName = "ScytheFlurry",
			Strikes = {
				{ At = 0.7, From = Vector3.new(9.19, 0, 18.4), To = Vector3.new(6.95, 0, 10.58) },
				{ At = 1.15, From = Vector3.new(-9.19, 0, 18.4), To = Vector3.new(-6.95, 0, 10.58) },
				{ At = 1.6, From = Vector3.new(9.19, 0, 18.4), To = Vector3.new(6.95, 0, 10.58) },
				{ At = 2.5, From = Vector3.new(0.49, 0, 16.23), To = Vector3.new(10.31, 0, 10.77) },
				{ At = 2.5, From = Vector3.new(-0.49, 0, 16.23), To = Vector3.new(-10.31, 0, 10.77) },
			},
		},
		-- Reared on its hind legs with its abdomen swung under it, a spray of web swept left and right across the floor
		-- in front, twice: a circle every 0.08 s on the bearing its tip points, thrown as far as its nearest target
		-- stands (Reach), every other one on their distance and the rest short and long of it (generated off the clip
		-- round Reach.At: Assets/effects/spider/storm_strikes.py). Weave between them, or get round behind it.
		{
			Kind = "Slam",
			Radius = 4.5,
			Facing = "Front",
			Range = 60,
			Reach = { At = 26, Min = 22, Max = 55 },
			-- With every other circle on its target's own distance they stand near a circle's middle: at 0.75 a 0.4 s
			-- player got out of 23% of spots near death (tools/lune/boss.luau).
			Delay = 0.8,
			Length = 7.3,
			Cooldown = 16,
			DamageScale = 0.45,
			AnimationName = "WebStorm",
			Strikes = {
				{ At = 1.60, From = Vector3.new(-0.12, 0, 26.00) },
				{ At = 1.68, From = Vector3.new(0.20, 0, 17.00) },
				{ At = 1.76, From = Vector3.new(2.15, 0, 25.91) },
				{ At = 1.84, From = Vector3.new(6.35, 0, 34.42) },
				{ At = 1.92, From = Vector3.new(10.00, 0, 24.00) },
				{ At = 2.00, From = Vector3.new(9.23, 0, 14.28) },
				{ At = 2.08, From = Vector3.new(17.91, 0, 18.85) },
				{ At = 2.16, From = Vector3.new(26.83, 0, 22.47) },
				{ At = 2.24, From = Vector3.new(20.04, 0, 16.56) },
				{ At = 2.32, From = Vector3.new(13.11, 0, 10.82) },
				{ At = 2.40, From = Vector3.new(18.63, 0, 18.14) },
				{ At = 2.48, From = Vector3.new(21.47, 0, 27.64) },
				{ At = 2.56, From = Vector3.new(12.22, 0, 22.95) },
				{ At = 2.64, From = Vector3.new(5.66, 0, 16.03) },
				{ At = 2.72, From = Vector3.new(2.67, 0, 25.86) },
				{ At = 2.80, From = Vector3.new(-4.77, 0, 34.67) },
				{ At = 2.88, From = Vector3.new(-8.78, 0, 24.47) },
				{ At = 2.96, From = Vector3.new(-9.07, 0, 14.38) },
				{ At = 3.04, From = Vector3.new(-16.85, 0, 19.80) },
				{ At = 3.12, From = Vector3.new(-25.44, 0, 24.04) },
				{ At = 3.20, From = Vector3.new(-20.38, 0, 16.15) },
				{ At = 3.28, From = Vector3.new(-13.31, 0, 10.58) },
				{ At = 3.36, From = Vector3.new(-19.23, 0, 17.50) },
				{ At = 3.44, From = Vector3.new(-24.02, 0, 25.46) },
				{ At = 3.52, From = Vector3.new(-14.61, 0, 21.50) },
				{ At = 3.60, From = Vector3.new(-6.93, 0, 15.52) },
				{ At = 3.68, From = Vector3.new(-4.86, 0, 25.54) },
				{ At = 3.76, From = Vector3.new(1.32, 0, 34.98) },
				{ At = 3.84, From = Vector3.new(5.81, 0, 25.34) },
				{ At = 3.92, From = Vector3.new(7.52, 0, 15.25) },
				{ At = 4.00, From = Vector3.new(15.26, 0, 21.05) },
				{ At = 4.08, From = Vector3.new(24.88, 0, 24.61) },
				{ At = 4.16, From = Vector3.new(20.19, 0, 16.38) },
				{ At = 4.24, From = Vector3.new(13.24, 0, 10.66) },
				{ At = 4.32, From = Vector3.new(20.25, 0, 16.31) },
				{ At = 4.40, From = Vector3.new(25.18, 0, 24.31) },
				{ At = 4.48, From = Vector3.new(15.97, 0, 20.51) },
				{ At = 4.56, From = Vector3.new(8.00, 0, 15.00) },
				{ At = 4.64, From = Vector3.new(8.50, 0, 24.57) },
				{ At = 4.72, From = Vector3.new(3.43, 0, 34.83) },
				{ At = 4.80, From = Vector3.new(-3.71, 0, 25.73) },
				{ At = 4.88, From = Vector3.new(-5.88, 0, 15.95) },
				{ At = 4.96, From = Vector3.new(-14.03, 0, 21.89) },
				{ At = 5.04, From = Vector3.new(-22.94, 0, 26.43) },
				{ At = 5.12, From = Vector3.new(-19.03, 0, 17.72) },
				{ At = 5.20, From = Vector3.new(-13.41, 0, 10.45) },
				{ At = 5.28, From = Vector3.new(-20.31, 0, 16.23) },
				{ At = 5.36, From = Vector3.new(-24.73, 0, 24.77) },
				{ At = 5.44, From = Vector3.new(-15.77, 0, 20.67) },
			},
		},
		-- The pounce, the volley and the storm are the moves a player who looks gets out of from every spot, so it is theirs
		-- that hit harder on who does not (1, 0.4 and 0.3 until 2026-12-25; Balance.md section 8). The Red Queen's are her own.
		-- Crouched, then off the floor in an arc onto where its target is running, landing in a circle reaching well past
		-- its legs (13, its legs alone, left 0.58 s of reaction near death and hit a player running on 43% of the
		-- time: tools/lune/boss.luau).
		{
			Kind = "Pounce",
			Radius = 18,
			Speed = 48,
			Range = 90,
			MinRange = 24,
			Delay = 0.8,
			Lead = 0.85,
			Cooldown = 7,
			DamageScale = 1.25,
			HealthAbove = 0.5,
			AnimationName = "PounceCrouch",
		},
		{
			Kind = "Pounce",
			Radius = 18,
			Speed = 48,
			Range = 90,
			MinRange = 24,
			Delay = 0.8,
			Lead = 0.85,
			Chains = 1,
			Cooldown = 7,
			DamageScale = 1.25,
			HealthBelow = 0.5,
			AnimationName = "PounceCrouch",
		},
		-- Its abdomen raised, a glob of web spat over its head at every player in range each beat, its nearest before it; each
		-- leaves a sticky patch.
		{
			Kind = "Slam",
			Radius = 5,
			IsVolley = true,
			Facing = "Front",
			Flight = 0.8,
			Lead = 0.85,
			Range = 90,
			MinRange = 18,
			Delay = 1,
			Beats = { 0.8, 1.3, 1.8 },
			Length = 2.75,
			Cooldown = 7,
			DamageScale = 0.5,
			PatchRadius = 6,
			PatchSeconds = 6,
			HealthAbove = 0.5,
			AnimationName = "WebVolley",
		},
		{
			Kind = "Slam",
			Radius = 5,
			IsVolley = true,
			Facing = "Front",
			Flight = 0.8,
			Lead = 0.85,
			Range = 90,
			MinRange = 18,
			Delay = 1,
			Beats = { 0.8, 1.25, 1.7, 2.15, 2.6 },
			Length = 3.55,
			Cooldown = 7,
			DamageScale = 0.5,
			PatchRadius = 6,
			PatchSeconds = 6,
			HealthBelow = 0.5,
			AnimationName = "WebVolley5",
		},
		-- At each quarter of its health gone: up its line out of reach, four sacs round the arena to pop, then down.
		{
			Kind = "Brood",
			Radius = 12,
			Range = 400,
			-- The drop's circle: shown this long before it lands, at any tempo.
			Delay = 1.2,
			Cooldown = 0,
			DamageScale = 0.6,
			HealthLines = { 0.75, 0.5, 0.25 },
			Summons = EEnemiesIds.EggSac,
			Count = 4,
			-- With EggSac's health, a solo tier 4 starter pops all four in this, running between them (Balance.md 8).
			ShieldSeconds = 20,
			Hatch = 3,
			HatchType = EEnemiesIds.Spiderling,
			-- From its line it throws a web at one player in turn: bigger and harder than a volley's glob, its middle
			-- holding whoever it lands on while its young run at them (tools/lune/boss.luau has its dodge).
			Web = {
				Radius = 9,
				StunRadius = 4.5,
				StunSeconds = 2,
				-- Thrown hard: whoever stands near it has next to no time to step out (0.5 s within 18 studs), and
				-- only from 40 studs out is the warning its whole 1.1 s.
				Delay = 1.1,
				Speed = 36,
				MinDelay = 0.5,
				First = 2,
				Every = 2.5,
				DamageScale = 0.6,
				Lead = 0.85,
			},
			-- The sticky middle it leaves.
			PatchRadius = 4.5,
			PatchSeconds = 6,
			AnimationName = "BroodRise",
		},
	},
	IntroRound = 15,
	SpawnWeight = 0,
	IsBoss = true,
	GoldDrop = 250,
	Shard = { Type = EShardsIds.Boss, Chance = 0.5 },
	Boss = {
		Title = "SPIDER QUEEN",
		Subtitle = "MOTHER OF THE HOLLOW NEST",
		Icon = EIcons.SpiderQueen,
		-- In her own cave alone (StoryScenesCore's IsBound).
		EntranceScene = EStoryScenes.QueenEntrance,
		EndingScene = EStoryScenes.QueenEnding,
		-- Slower than the T-Rex all fight long. A slower floor than this and a player running on without looking leaves
		-- the pounce's circle (at 1, 43% of them: tools/lune/boss.luau).
		TempoStart = 1.2,
		TempoEnd = 0.85,
		WindupTempoMin = 0.95,
		OpeningSeconds = 2,
		-- Round, not long: it turns faster than the T-Rex, but still not on the spot.
		TurnRate = 150,
		BodyFront = 12,
		BodyHalfWidth = 11,
		ChaseSeconds = 6,
		StrandedSeconds = 3,
		FrontArc = 55,
		RearArc = 70,
		UnderRadius = 7,
		-- No charge and no dive: these are the T-Rex's.
		SkidStop = 0.6,
		SkidLength = 2.4,
		TurnLength = 1,
		DiveUnder = 1.35,
		DiveSinkLength = 1.5,
		DiveSpeed = 45,
		DiveRiseImpact = 0.15,
		DiveRiseLength = 1.5,
		ReassembleLength = 1.5,
		ChargeSpeed = 50,
		ChargeSteps = {},
		-- No walk clip either: its legs are the IK's.
		WalkSpeed = 14,
		WalkSteps = {},
		DeathDown = 3.5,
		DeathLength = 5.3,
		PounceLeave = 0.8,
		PounceFlightLength = 1,
		PounceLandLength = 1.7,
		BroodShoot = 0.55,
		BroodUp = 1.1,
		BroodRiseLength = 2.4,
		BroodLand = 0.66,
		BroodDropLength = 2.8,
		BroodWebThrow = 1.6,
		BroodThread = Vector3.new(0, 32.95, 7.82),
		-- Its body hanging nose down under the line (BroodHang's poses: 12.5 to 34.7 up, -0.9 to 14 ahead).
		BroodAimPieces = { { Ahead = 6.2, Bottom = 12.5, Height = 22, Radius = 7.5 } },
		-- The abdomen's tip in the Tail bone's frame (WebVolley's spitFrom, clips.json, read back off the rig).
		Spinnerets = Vector3.new(0, 0, -3.9),
		-- It never plods: a dart at about a player's run (22), a short hold, round its target once it is near.
		Skitter = {
			Dart = 1.55,
			DartSeconds = { 0.45, 0.9 },
			Hold = 0.2,
			HoldSeconds = { 0.2, 0.45 },
			Range = 34,
			Near = 11,
			Circle = 65,
			Lunge = 20,
			BackOff = 125,
		},
		-- Its own escalation: quicker on its legs and its web slower to go as its health does.
		LateWalkScale = 1.25,
		LatePatchScale = 2,
		-- Picked up in its front blades, wound into a cocoon and slammed into bricks; or three shots into its open
		-- mouth and the player dropped clear. Times and frames from anim/clips.json (ExecuteKill, ExecuteEscape),
		-- which is already in this frame.
		Execution = {
			Trigger = 2.75,
			Lock = 0.3,
			KillLength = 9,
			EscapeLength = 8.3,
			-- Face down, its feet toward her: as her line brings it in. Her prod turns it over.
			Lie = CFrame.new(0, 0.5, 13.4, -1, 0, 0, 0, 0, 1, 0, 1, 0),
			Heal = 0.1,
			HealAt = 4.03,
			LandAt = 6.52,
			Land = CFrame.new(0, 0.6, 17.6),
			Draw = 3.46,
			Shots = { 3.9, 4.2, 4.5 },
			Free = 4.54,
			Landing = 4.86,
			StandAt = 5.7,
			Stand = CFrame.new(0, 2.78, 15, 1, 0, 0, 0, 0.9903, 0.1392, 0, -0.1392, 0.9903),
			Mouth = Vector3.new(0, -2.575, 5.584),
			-- Its ExecuteWeb clip's Spit; then her watch of it landing (0.15), her ExecuteLine clip (1.3) and four
			-- pulls of her ExecuteReel loop (0.8 each).
			Snare = { Spit = 1.74, Haul = 4.65, Near = 24, Reach = 30, Far = 42 },
		},
		Intro = {
			Length = 12,
			-- Its shots are authored on this rig (BossesCore.INTRO_SHOTS.Spider), round Root.
			ShotsAhead = 0,
			-- Reared up, its blades at the top of their fling: its screech, slowed as the T-Rex's roar is.
			Roar = 8.2,
			IdleAt = 0.42,
			End = 12.6,
		},
	},
}

return table.freeze(data)
