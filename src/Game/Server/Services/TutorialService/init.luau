-- The tutorial run (PlanTutorial.md), on while `IsOn` (the console's `tutorial on`): a run told as one story, with no
-- waves of a round's (its own are counted 1 to 20 over its beats with TutorialCore.COUNTS_WAVES), no upgrade pod and no event. The intro plays on the client (StationController) while the bodies
-- wait hidden, and what is real in it is done here on its beats (TutorialCore.EBeats); then the story's phases (section
-- 3) run on the server's clock, each ended by a timer if the player does not end it, each told to the client that draws
-- it (TutorialCore.ESteps, TutorialController).
-- Its kills pay run Gold alone: nothing of it is kept but the tutorial being done and those kills in the index
-- (unsavedRun). The commander cannot die: a blow leaves them 1 health at the least.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local AOIService = require(script.Parent.AOIService)
local BossIntroService = require(script.Parent.BossIntroService)
local BossService = require(script.Parent.BossService)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local TimeService = require(script.Parent.TimeService)
local WeaponService = require(script.Parent.WeaponService)
local Shockwave = require(script.Parent.EventsService.Shockwave)
local UpgradePod = require(script.Parent.UpgradesService.Pod)
local Field = require(script.Field)
local PodSpot = require(script.PodSpot)
local RexSpot = require(script.RexSpot)
local Foot = require(ServerScriptService.Server.Utils.navFoot)
local mapRoom = require(ServerScriptService.Server.Utils.mapRoom)
local crowdFlow = require(ServerScriptService.Server.Utils.crowdFlow)
local unsavedRun = require(ServerScriptService.Server.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes
local ServerNetworkTutorial = NetworkMeta.Server.Tutorial
local EBeats = TutorialCore.EBeats
local ESteps = TutorialCore.ESteps
local SCENES = TutorialCore.SCENES
-- Bravo's four are the field's first crystals: nothing comes out of one.
local BRAVO = #TutorialCore.BRAVO
local flat = Field.Flat
local EnemyBodies = EnemyWorld:query(Components.Position):with(Tags.Enemy):cached()

local TutorialService = {}

-- Whether the next run's start plays the tutorial (SetOn).
TutorialService.IsOn = false
-- The tutorial's story is over (the escape played): the run ends and the squad goes home (MatchService).
TutorialService.OnFinished = Signal.new()

local Tune = table.freeze({
	-- Far off any map and under nothing: the body waits here while the station plays on its client.
	PARK = CFrame.new(0, 2600, 14000),
	-- The dead raised round the landing as the pod comes down: they climb out and close on where it will hit.
	RING = 30,
	RING_NEAR = 15,
	RING_FAR = 32,
	-- Every body this near the pod as it hits dies in its blast, paid to its rider.
	BLAST = 16,
	BLAST_DAMAGE = 1e6,
	-- A pod standing on the map crushes every body this far past its shell (a cell's diagonal: its walled floor's
	-- reach) as it comes to rest.
	CRUSH_PAST = 3,
	-- Game seconds from the door opening (the Open beat) to the landing's pod off the floor: the commander walks out and
	-- watches the doll, and it lifts off behind them.
	LANDING_LIFTS = 4,
	-- More climb out further off as it lands, and walk in on it with the ring's last: near enough to be at its hull as
	-- the landing cuts inside (StationController/Landing's CUT_INSIDE, 5.6 s after the hit).
	MORE = 34,
	MORE_NEAR = 20,
	MORE_FAR = 36,
	-- What is raised, in turn: of every 10, 7 Basic, 2 Fast and a Heavy.
	MIX = table.freeze({
		EEnemiesIds.Basic,
		EEnemiesIds.Basic,
		EEnemiesIds.Basic,
		EEnemiesIds.Basic,
		EEnemiesIds.Basic,
		EEnemiesIds.Basic,
		EEnemiesIds.Basic,
		EEnemiesIds.Fast,
		EEnemiesIds.Fast,
		EEnemiesIds.Heavy,
	}),
	-- The intro is over once its client has said nothing for this long (EBeats.Playing: broken, or a phone put away), or
	-- after this long whatever it says: nobody is left parked. Never on a clock alone: a client that had stopped for a
	-- minute was still at the station while its waves were fought without it.
	INTRO_QUIET = 40,
	INTRO_MOST = 420,
	-- The intro's dig: the dead climbing out round Bravo (this many, this near and far) and kept coming to the cut, this
	-- many up, a few more a step; Bravo's guns dropping the nearest within reach of their middle one at a time, this
	-- often (game seconds: all of them at once emptied the dig before the T-Rex came up); as the T-Rex bursts out of
	-- his heap, every one this near it is thrown down.
	DIG_RISE = 30,
	DIG_NEAR = 18,
	DIG_FAR = 48,
	DIG_KEEP = 24,
	DIG_KEEP_BATCH = 2,
	DIG_KEEP_EVERY = 0.4,
	DIG_REACH = 14,
	DIG_EVERY = 0.3,
	-- None reaches the four: one this near drops at once.
	DIG_CLOSE = 6.5,
	-- The first hand comes up at TutorialCore.DigHand, or this many studs on toward Bravo where that is walled.
	DIG_HAND_STEPS = table.freeze({ 0, 2, 4, 6, 8 }),
	-- The dead climb out this far off a crystal's foot, on a side of it within this of facing Bravo (radians).
	DIG_OFF_FOOT = NumberRange.new(3, 6),
	DIG_BESIDE = math.rad(75),
	-- Each one comes up on the next bearing round Bravo (the golden angle on from the last, so every side fills, the
	-- user's, 2026-12-20: "it should feel full in all directions"), by the field's crystal nearest it within DIG_SECTOR
	-- either side, or on the open floor there with none.
	DIG_STEP = math.pi * (3 - math.sqrt(5)),
	DIG_SECTOR = math.rad(40),
	-- Each one is woken by a shard out of its crystal (TutorialShard), climbing out only as it lands: it flies this
	-- long and this much more a stud it crosses, at most this long; a crowd's shards leave their crystals over this many
	-- seconds (a rain of them, thickest at its start), and the few that keep the dig full within this of each other.
	DIG_SHARD_SECONDS = 0.42,
	DIG_SHARD_PER_STUD = 0.018,
	DIG_SHARD_MOST = 0.85,
	DIG_SHARD_SPREAD = 1.1,
	DIG_SHARD_KEEP_SPREAD = 0.3,
	DIG_REX = 26,
	-- His crack at Bravo throws down every body over a lane this wide either side of it as it passes, and as he
	-- bursts up at its end every one this near him.
	DIG_REX_WIDE = 7,
	DIG_REX_UP = 10,
	-- The Decoy is thrown out of the pod's door (TutorialCore.DECOY_AT) and set off as its life ends (its flight, then
	-- TutorialCore.DECOY_LIFE: the commander has had their body back a moment by then), taking every monster on the
	-- dig with it.
	DECOY_FLIGHT = 0.5,
	DECOY_EARLY = 0.1,
	-- Up to the T-Rex nothing comes but out of a crystal (WAVE_POUR, POUR; the user's, 2026-12-20: bodies after the
	-- scan that came from none), and after the beam's blast has cleared the field (rexDown) the dead only stir out of
	-- the crystals far off as the pod comes (STIR), never a fight.
	-- The stand's dead pour out of the crystals nearest the commander, wherever they stand (the user's, 2026-12-20: never
	-- by Bravo's in the middle), one crystal after another so they come from every side and surround them as a run's
	-- crowd does: Total bodies over the stand, a crystal's charge (TutorialCore.POUR_CHARGE) starting First into it and
	-- every Every after, each pouring its share over Seconds (the first to the last pour), the last ones the biggest
	-- (Ramp: the last pour's share is 1 + Ramp times the first's), all of it out by the stand's end. A crystal is one
	-- of the Choices nearest the commander at least Near off them (any nearest with none within Far), never one of the
	-- Rest poured last, on the bearing nearest the golden angle on from the last pour's (DIG_STEP). Its dead climb out
	-- Out off its foot on its side toward the commander, give or take Beside (radians); a pour that has not placed its
	-- last GiveUp after its end drops the rest. Health: every one's times its own, the minigun's at its top level (66 a
	-- bullet) taking a short burst a body: a Basic three bullets, a Fast two, a Heavy thirteen (0.65 s), and the
	-- pierce through the press; at 30 to 40 hits a second a third to a half of them are still up round the commander as
	-- the stand ends (the user's, 2026-12-20: at 0.3 one bullet pulverized a whole line and nothing pressed them).
	POUR = table.freeze({
		Total = 240,
		First = 0.1,
		Every = 1.1,
		Seconds = table.freeze({ 1.3, 2.6 }),
		Ramp = 1.8,
		Choices = 7,
		Near = 16,
		Far = 62,
		Rest = 4,
		Out = NumberRange.new(2.5, 6.5),
		Beside = math.rad(80),
		Tries = 6,
		GiveUp = 1.5,
		Health = 5,
	}),
	-- The beats (game seconds): the first wave this long after the Decoy's pop (GOOBER's line on it is just said).
	OUT = 1.3,
	-- With no Decoy thrown at all, the first wave comes this long after the walk out.
	OUT_MOST = 3,
	-- The Double Barrel, the one buy taught (the commander lands armed: the user's, 2026-12-20): its Gold made up if the
	-- kills left them short, bought for them if not bought by then (real seconds the match ran: its clock crawls under
	-- the prompt; past the client's own buy for them, tutorialPrompt.Ladder).
	BUY_MOST = 20,
	-- The waves (TutorialCore.WAVE, then MORE) come out of the crystals nearest the commander as the stand's do (the
	-- user's, 2026-12-20: "the waves enemies should also come out of the crystals"), smaller: this many crystals a wave
	-- (by its phase), a crystal's charge (TutorialCore.POUR_CHARGE) starting First into it and every Every after, each
	-- pouring its share over Seconds; picked and climbing out as the stand's are (pickPour, POUR's Out and Beside), at
	-- their full health.
	WAVE_POUR = table.freeze({
		Wave = 1,
		More = if TutorialCore.COUNTS_WAVES then 1 else 2,
		Third = 2,
		First = 0.1,
		Every = if TutorialCore.COUNTS_WAVES then 0.5 else 1.2,
		Seconds = if TutorialCore.COUNTS_WAVES then 0.8 else 1.5,
	}),
	-- The count over the stand (TutorialCore.COUNTS_WAVES): a crystal lets go at each wave, its burst the wave's start.
	-- Killed fast, the next comes sooner: once this share of the bodies let out before it are dead, by EARLY at most, so
	-- the count is theirs and the stand no shorter.
	COUNT = table.freeze({ Killed = 0.55, Early = 0.4 }),
	-- The show never waits: a commander who has neither fired a shot nor hurt the wave for HELP_AFTER, or who fires and
	-- has hurt none of it for HELP_LOST once it has run WAVE_MOST (they cannot find its last), has GOOBER end it
	-- (ESteps.Help): a ray out of the sky onto the ones nearest them, all of it falling as it lands
	-- (TutorialCore.SCAN_LANDS after). Never somebody fighting it, however slowly, and it pays them nothing: slower
	-- and poorer than a few shots, so waiting is never the way to win.
	HELP_AFTER = 12,
	-- Counted, there is a wave more to wait out: the wave after one he ended is ended this soon, still not a shot fired.
	HELP_AGAIN = 3,
	HELP_LOST = 10,
	HELP_NEAR = 14,
	WAVE_MOST = 34,
	-- A wave's body no nearer the commander for this long, far off from them (crowdFlow's FAR_STUDS: they ran off from
	-- it), goes under and comes up again by a crystal near them, the same body, out of a shard as it did first (a run's
	-- own flow, RoundService's, is off here): the last of a wave is never somewhere behind them.
	-- Past RECALL_LOST it goes at once, and with no burrow to see when it is out of their view.
	RECALL_AFTER = 2,
	RECALL_LOST = 75,
	-- This long into the wave one left behind is left for good: a commander who never stops running passed the same few
	-- again and again (45 s for six), each up as they were gone.
	OUTRUN = 18,
	-- It is held under this long at the most past its burrow: its shard's flight, and room.
	RECALL_HOLD = 1.5,
	-- What comes to a commander on the run comes where they will be this long on (about when it is out of the sand: its
	-- crystal's charge, its shard, half its climb), from this run up (studs a second), their run averaged over about
	-- DRIFT seconds: somebody circling a fight goes nowhere.
	LEAD = 2.8,
	LEAD_FROM = 13,
	DRIFT = 1.2,
	-- The first crystal to pour is one they see: one behind their look counts as this many times as far, and one up or
	-- down a deck as this many studs more a stud of it (its dead have the stairs to walk).
	POUR_BEHIND = 1.7,
	POUR_RISE = 3,
	-- The last kill of a wave: the match at a boss's fall's speed (TimeService's SLOW_SCALE), held half as long.
	LAST_KILL = table.freeze({ At = 0, Scale = 0.25, In = 0.05, Hold = 0.28, Out = 0.35 }),
	-- The scan comes under the second wave (the user's, 2026-12-21: after it, the commander stood 18 s with nothing to
	-- do), once this many of it are dead or this long in, its ray landing TutorialCore.SCAN_LANDS later and its
	-- shockwave throwing the dead round it. The wave down, the crystal is asked for as soon as GOOBER has said who is
	-- in there: SCAN_SAID after the scan was told, and never less than STRETCH after the last kill.
	-- Counted, its wave is shorter by the one before it: called sooner, so the crystal shot waits on it no longer.
	SCAN_DEAD = if TutorialCore.COUNTS_WAVES then 1 else 4,
	SCAN_MOST = if TutorialCore.COUNTS_WAVES then 2 else 7,
	SCAN_SAID = 6,
	STRETCH = 0.5,
	-- Where the scan's ray lands: this far out ahead of the commander's body (where they look, so it is seen coming),
	-- tried this many steps of this angle either way round, on floor within SCAN_RISE of theirs and clear of every
	-- crystal's foot by SCAN_CLEAR; at their feet with none. From where they are running to, SCAN_LEAD of the way to
	-- its landing: a runner passed it long before it came.
	SCAN_LEAD = 0.7,
	SCAN_OUT = 16,
	SCAN_TRIES = 6,
	SCAN_TURN = math.rad(30),
	SCAN_RISE = 3,
	SCAN_CLEAR = 4,
	-- The crystal the field answers from with none shot: the nearest the commander at least SHOOT_NEAR off, one behind
	-- their back counting as SHOOT_BEHIND times as far and a stud up or down as SHOOT_RISE. It answers by itself
	-- SHOOT_MOST after it was asked for (they have been called again twice by then: TutorialController/Shoot), never
	-- within SHOOT_GRACE of a shot at one.
	SHOOT_NEAR = 12,
	SHOOT_BEHIND = 3,
	SHOOT_RISE = 3,
	SHOOT_MOST = 10,
	SHOOT_GRACE = 4,
	-- As each of the commander's moments starts, the dead round them take a step back (PlanTutorial.md section 3:
	-- "the monsters round them taking one step back"), so the moment has room; and when, into each phase.
	SHOVE = table.freeze({
		Reach = 15,
		Past = 5,
		Step = 4,
		Tries = 3,
		Up = 9,
		Seconds = 0.45,
		Daze = 0.15,
		DazeSeconds = 4.5,
	}),
	-- The T-Rex's (RexUp): before the slow motion, under which a shove would crawl.
	SHOVE_AT = table.freeze({ RexUp = 0, OnePod = 1.9 }),
	-- The scan's shockwave: the dead round where its ray lands knocked off it, never so far they are left behind
	-- (stepRecall: past RECALL_LOST one goes under at once, and the wave waited on it): SCAN_OUT and this at its longest
	-- come to 46 studs off the commander.
	SCAN_THROW = table.freeze({
		Reach = 22,
		Past = 2,
		Step = 3,
		Tries = 3,
		Up = 26,
		Seconds = 0.45,
		Daze = 0.3,
		DazeSeconds = 1.5,
	}),
	-- The T-Rex: stood at this share of a boss's health (it never comes down to it: unhurtable until the beam). Once
	-- his intro is over he goes under the floor and bursts out of it right before the commander, facing them (RexSpot;
	-- BossService.DiveTo). The slow motion takes him SLOW_AFTER into that burst; with no dive to be had by SLOW_MOST, it
	-- starts wherever he is.
	REX_HEALTH = 1,
	-- His place follows their run until he breaks the floor (the user's, 2026-12-21: chosen as he dove, a runner was 40
	-- studs on and more by then, and the scene had him small and far): looked over this often.
	REX_AIM_EVERY = 0.1,
	SLOW_AFTER = 0.5,
	SLOW_MOST = 8,
	-- As the camera cuts to the Cannon's scene, every body this near the commander, or this near the line from the T-Rex
	-- to them, is gone.
	CLEAR_ROUND = 30,
	CLEAR_LANE = 10,
	-- The monsters' clock under the slow motion's while the prompt waits (he hangs in his burst, never stopped), and
	-- from the call (he is up and over them as the beam lands).
	CRAWL = 0.1,
	CRAWL_CALLED = 1,
	SLOW_IN = 0.35,
	SLOW_HOLD = 90,
	-- The Cannon is called for them this long (real seconds) into the charge, if their client never said: past the
	-- client's own call for them (its prompt's ladder, then the thumb on the button in its scene, which is when it says).
	CANNON_MOST = 20,
	-- After the beam lands (its TargetSeconds of game time from the call), the T-Rex falls.
	BEAM_LANDS = 0.04,
	-- One pod: asked for this long after the shard is taken (as GOOBER's "It broke!" ends), aimed after them this often
	-- as it falls, at where their run has them once the body is taken over (as its place is settled: it stops about
	-- POD_LEAD's run on), guessed no further ahead than POD_LEAD_MOST; the escape plays for whoever's run never reaches
	-- its door this long after it lands.
	ONE_POD_AFTER = 2.4,
	-- The Cannon's beam goes out this long after the shard is taken (about 2 s after it landed, 5 before the pod does).
	BEAM_OUT = 0.4,
	POD_AIM_EVERY = 0.2,
	POD_LEAD = 0.3,
	POD_LEAD_MOST = 0.8,
	RUN_MOST = 7,
	-- A beat still on after this many real seconds (the menu's left out) is stuck, whatever stuck it: it is moved on
	-- by force, and said in the log. Each well past the longest its own timers let it be (a wave: the slowest hand's).
	STUCK = table.freeze({
		Out = 25,
		Wave = 150,
		Upgrade = 40,
		More = 300,
		Third = 300,
		Stretch = 25,
		Shoot = 40,
		Stand = 40,
		RexUp = 25,
		Charge = 40,
		Cannon = 30,
		Down = 15,
		Shard = 15,
		OnePod = 30,
		Escape = 55,
	}),
	-- A commander with no body (it fell out of the map) is given another this long after.
	BODY_AFTER = 0.7,
	-- As the shard is taken the dead stir again far off (the user's, 2026-12-20: after the Cannon no fight, the way
	-- out): Crystals of the field's, each Near to Far from the commander and spread round them, shine one after another
	-- First into the Shard phase and Every after (TutorialCore.POUR_CHARGE each), each letting Count go over Seconds,
	-- climbing out on its side toward them; they reach the pod's dome as the door shuts.
	STIR = table.freeze({ Crystals = 3, First = 1, Every = 1.5, Count = 3, Seconds = 0.8, Near = 45, Far = 90 }),
	-- A commander who has gone this far from where the pod let them out has found how to move.
	MOVED = 6,
})

-- The onboarding funnel's step (AnalyticsEventsService) for each of the client's numbered scenes (StationController's
-- Scenes); 9 and 10, the Cannon's, are the story's own phases.
local SCENE_STEPS: { [number]: string } = table.freeze({
	[1] = "SceneQuietEvening",
	[3] = "SceneCommandDeck",
	[4] = "SceneToThePod",
	[5] = "SceneTheDrop",
	[6] = "SceneTheLanding",
	[7] = "SceneInsideThePod",
	[11] = "SceneLiftOff",
	[12] = "ScenePhoto",
	[13] = "SceneDigAfter",
})
-- And for each phase of the story as it starts.
local PHASE_STEPS: { [string]: string } = table.freeze({
	Wave = "Wave1Started",
	Upgrade = "GunOffered",
	More = "Wave2Started",
	Shoot = "CrystalAsked",
	Stand = "StandStarted",
	Rex = "TRexArrived",
	RexUp = "TRexIntroOver",
	Charge = "CannonAsked",
	Cannon = "CannonCalled",
	Down = "TRexDown",
	Shard = "ShardTaken",
	OnePod = "PodCalled",
	Escape = "PodBoarded",
})
-- The phases a hold skips from the Cannon's press on (skipToResults).
local SKIPPED_PHASES: { [string]: boolean } =
	table.freeze({ Charge = true, Cannon = true, Down = true, Shard = true, OnePod = true })
-- The phases that are a wave counted on the goal, and how many it is of.
local WAVE_SIZES: { [string]: number } =
	table.freeze({ Wave = TutorialCore.WAVE, More = TutorialCore.MORE, Third = TutorialCore.THIRD })
-- The one the scan comes under, the last before the crystal shot. The funnel's second wave is all there is between the
-- Double Barrel and the crystal, counted as two or not: it ends with this one.
local LAST_WAVE = if TutorialCore.COUNTS_WAVES then "Third" else "More"
-- How a beat ended (TutorialBeat's): they played it, pressed its prompt, had it pressed for them, never did it and it went
-- on, had GOOBER end it, it was stuck, or they went back to the lobby in it.
type THow = "Played" | "Pressed" | "PressedForThem" | "Ignored" | "Helped" | "Stuck" | "Left" | "Skipped"

-- One crystal's pour: when it starts shining (game clock), how long it pours after its charge and how many climb out of
-- it, the crystal (its index in the field) picked as it starts, and how many shards have left it.
type TPour = {
	StartAt: number,
	Seconds: number,
	Count: number,
	Crystal: number?,
	Raised: number,
	-- How far on in the mix its first one is, and its bodies' share of their health (nil: all of it).
	MixFrom: number,
	Health: number?,
	-- The wave its bodies are counted into: every one of it comes, however long it takes (nil: what finds no room is
	-- given up on, POUR's GiveUp).
	Into: { any }?,
	-- The stand's wave its burst starts (TutorialCore.COUNTS_WAVES), and the kills of the stand that bring it sooner.
	Wave: number?,
	Kills: number?,
}

type TStory = {
	Player: Player,
	Phase: string,
	-- The game clock as the phase began.
	Since: number,
	-- Real seconds of the phase with the match running (a pause leaves them out): what waits on the player under a
	-- prompt's slow motion counts these.
	RealFor: number,
	Field: Field.TField,
	Flung: { Shockwave.TFlung },
	-- The last throw: how it throws and when (game clock), carried by the frame step.
	Throw: Shockwave.TThrow,
	ThrowAt: number,
	HasThrown: boolean,
	-- Where the scan's ray lands (scanSpot) and the game clock it was told at: nil until the second wave calls it.
	ScanAt: vector?,
	ScanTold: number?,
	-- The crystal the commander shot last (its index in the field) and when (game clock): the first to pour in the
	-- stand.
	Struck: number?,
	StruckAt: number,
	-- What is done once and has been: a phase's shove, the beam put out, the escape's beats.
	Done: { [string]: boolean },
	Rex: any?,
	-- The T-Rex's way to the commander (Wait: to be sent under; Sink; Under; Up: out of the floor before them), and
	-- the game clock the slow motion takes him at once he is up.
	RexStage: string,
	-- Where he is to come up and the way he will face, and the game clock it is looked over again at (aimRex).
	RexSpot: vector?,
	RexFace: number,
	RexAimAt: number,
	SlowAt: number,
	CastAt: number,
	-- His feet where the beam killed him (rexDown): his remains lie there for the rest of the story (the client lays
	-- the fossil heap there, TutorialController's layRemains).
	RexFell: vector?,
	RexYaw: number,
	-- The game clock the landing's door opened on (the pod's floor is freed LANDING_LIFTS after).
	OpenedAt: number,
	-- The one pod: where it is coming down (steered after them while it falls), the game clock it lands on and it is
	-- aimed again on, whether its place is settled, and the map it is looked for on (podGround).
	PodFrame: CFrame?,
	PodLandsAt: number,
	PodAimAt: number,
	IsPodLocked: boolean,
	PodGround: PodSpot.TGround?,
	-- The ladder's step before the Double Barrel's buy; the wave's bodies that have climbed out (the dead with them),
	-- how many it is of, and how many are dead (-1: none told yet).
	BuyFrom: number,
	Wave: { any },
	WaveTotal: number,
	WaveDead: number,
	-- The hurt done to the wave so far, and the game clock it last grew at; the one GOOBER ends it at (HELP_AFTER), nil
	-- until it is called.
	WaveHurt: number,
	WaveHitAt: number,
	HelpAt: number?,
	-- Whether he ended the wave before it (HELP_AGAIN).
	WasHelped: boolean,
	-- The wave's bodies watched for being left behind (crowdFlow.Watch), and those under the floor: the game clock each
	-- comes up again at, math.huge once its shard is in the air (stepRecall).
	Watch: crowdFlow.TWatch,
	Under: { [any]: number },
	-- The ladder's step they landed with, and the real seconds they have had no body.
	FirstStep: number,
	GoneFor: number,
	-- Their run averaged over about DRIFT seconds, across the floor (leadOf).
	Drift: vector,
	-- What pours now (a wave's, the stand's, the stir's), each crystal's in turn; the bearing from the commander of the
	-- last one picked, and the crystals picked last (newest first).
	Pours: { TPour },
	PourBearing: number?,
	Poured: { number },
	-- For the analytics: real seconds of the beat so far and how it is ending (nil: Played), os.clock() as they were let
	-- out and their feet there, and which of their first moves have been told.
	BeatFor: number,
	How: THow?,
	OutAt: number,
	OutFeet: vector?,
	HasMoved: boolean,
	HasShot: boolean,
}

-- What a shard wakes where it lands: one of the dead raised, at Health of its own (nil: all of it), or a Body gone under
-- brought up there (stepRecall); OnRaised told what came up (nil: nothing could climb out there).
type TWaking = { Id: number, Health: number?, Body: any?, OnRaised: ((entity: any?) -> ())? }

-- A shard out of its crystal's foot `From` into the sand at `At`: told to its player as it leaves (Fly), what it wakes
-- up as it lands (Land), both game clock.
type TShard = {
	Player: Player,
	From: vector,
	At: vector,
	Fly: number,
	Land: number,
	IsFlown: boolean,
	Waking: TWaking,
}

-- Who is playing the intro, and the last beat each has reached.
local beats: { [Player]: number } = {}
local landing: CFrame? = nil
local ring: { any } = {}
local hasRing = false
local hasHit = false
-- Who the intro is waited for, for how long now and since their client last said it plays (real seconds this server ran).
local waited: { Players: { Player }, For: number, Quiet: number }? = nil
-- Whom the intro made unhurtable, for its end to give back.
local madeGod: { [Player]: boolean } = {}
-- Whose intro is on its dig (shots 1 and 2), when Bravo's guns next drop one and when more next climb out (game clock).
local digFor: Player? = nil
local digKillAt = 0
local digKeepAt = 0
-- The bearing round Bravo the last of the dig's dead came up on (Tune.DIG_STEP).
local digBearing = 0
-- The T-Rex's crack under the sand at Bravo while it runs (DigCharge): the game clock it set out, its way
-- (TutorialCore.DigCrack) and how long it is across the floor.
local digCrack: { At: number, Points: { vector }, Length: number }? = nil
-- The dead on their way, each a shard in the air (shardDig).
local digShards: { TShard } = {}
-- Who has thrown the Decoy out of their pod, the game clock it was thrown and where it landed; once set off, gone.
local thrown: { [Player]: { At: number, Feet: Vector3, IsOff: boolean } } = {}
local random = Random.new()
-- The story after the landing, nil while none is told.
local story: TStory? = nil
local field: Field.TField? = nil
-- The floor walled under each pod standing on the map (the landing's, the one pod's): the crowd walks round a pod,
-- never in through its shell.
local podFloors: { [string]: { number } } = {}
-- The one pod's dome (podDome): its key in `domes` and in podFloors.
local POD_DOME = "TutorialPodDome"
-- os.clock() as the Decoy's prompt came up for each player, and whose prompt was pressed for them (EBeats.PressedFor).
local askedAt: { [Player]: number } = {}
local pressedFor: { [Player]: boolean } = {}
-- Who held to skip the intro (EBeats.Skipped): its scenes run on through are not told as seen.
local skippedIntro: { [Player]: boolean } = {}
-- Whose prompt the world is slowed under (slowUnder), nil with none.
local slowFor: Player? = nil
-- `tutorial scene <n>`: the scene the next tutorial starts at (Begin takes it), nil from the start.
local jumpTo: number? = nil

-- Starts the next run as the tutorial or as an ordinary one: the tutorial is always played as the Human, whose
-- Decoy and Orbital Cannon it teaches. `scene` (`tutorial scene <n>`, StationController/Scenes' number): the tutorial
-- starts there. Everybody wears nothing of theirs for it, and stays so past its end: their own is back on with the
-- next run (MatchService), never in front of the results.
function TutorialService.SetOn(isOn: boolean, scene: number?)
	TutorialService.IsOn = isOn
	unsavedRun.IsOn = isOn
	jumpTo = if isOn then scene else nil
	AbilityService.RunClass = if isOn then EClassesIds.Human else nil
	if not isOn then return end
	EquipmentService.SetBare(true)
	ServerNetworkTutorial.Coming.FireAll()
end

-- `player` has come into the tutorial's run: the lobby sends nobody to it for ever (LobbyTutorialService).
function TutorialService.CountArrival(player: Player)
	DatabaseService.Update(player, function(profile)
		profile.Tutorial.Arrivals = (profile.Tutorial.Arrivals or 0) + 1
		return true
	end)
end

-- Whether `player`'s intro is playing.
function TutorialService.IsPlaying(player: Player): boolean
	return beats[player] ~= nil
end

local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

local function toVector3(at: vector): Vector3
	return Vector3.new(at.x, at.y, at.z)
end

local function toVector(at: Vector3): vector
	return vector.create(at.X, at.Y, at.Z)
end

local function feetOf(player: Player): vector?
	local root = rootOf(player)
	return if root then toVector(root.Position - Vector3.yAxis * PodCore.ROOT_HEIGHT) else nil
end

-- How far round `a` is from `b` (radians, either way).
local function turnBetween(a: number, b: number): number
	return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
end

-- Holds `player`'s root at `at`, still, or lets it go there.
local function hold(player: Player, at: CFrame, isHeld: boolean)
	local root = rootOf(player)
	if not root then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = at
	root.Anchored = isHeld
end

local function pickMix(i: number): number
	return Tune.MIX[(i - 1) % #Tune.MIX + 1]
end

-- Every body `isTaken` says.
local function bodiesWhere(isTaken: (position: vector, entity: any) -> boolean): { any }
	local taken = {}
	for entity, position in EnemyBodies do
		if isTaken(position, entity) then table.insert(taken, entity) end
	end
	return taken
end

-- Every body `isTaken` says goes down, paid to `killer` (nil: to nobody).
local function killWhere(killer: any?, isTaken: (position: vector, entity: any) -> boolean)
	EnemiesService.KillMultiple(killer, bodiesWhere(isTaken), Tune.BLAST_DAMAGE)
end

-- Open floor at (x, z) near `y` for one of the dead to climb out on, or nil: never inside a pod or a crystal, where a
-- body walks out through its shell.
local function openAt(x: number, z: number, y: number): vector?
	local floorY = ArenaCore.GetFloorY(x, z, y + 6)
	if not floorY then return nil end
	local at = vector.create(x, floorY, z)
	return if Foot.IsOpen(at, 1) then at else nil
end

-- One of the dead climbing out at (x, z) near `y` on open floor (openAt), at `healthScale` of its health (nil: all of
-- it), or nil.
local function raiseAt(id: number, x: number, z: number, y: number, healthScale: number?): any?
	local at = openAt(x, z, y)
	if not at then return nil end
	local instanceId, entity = EnemiesService.Spawn(id, at, healthScale)
	if not instanceId or not entity then return nil end
	-- Climbing out for everybody, wherever their camera was as it came up (a scene cuts to them after).
	EnemiesService.ShowArrivalToEveryone(instanceId)
	return entity
end

-- Where one of the dig's dead climbs out: just past the foot of the field's crystal between `near` and `far` studs from
-- Bravo's middle whose bearing from them is nearest `bearing`, within DIG_SECTOR of it, on a side of it facing them give
-- or take DIG_BESIDE (the dead are woken by the crystals: the user's, 2026-12-20). Nil when no crystal stands there; the
-- crystal too.
local function besideCrystal(
	laid: Field.TField,
	near: number,
	far: number,
	bearing: number
): (number?, number?, Field.TCrystal?)
	local bravo = laid.Bravo
	local crystal, off = nil, Tune.DIG_SECTOR
	for i, each in laid.Crystals do
		if i <= BRAVO then continue end
		local away = flat(each.At, bravo)
		if away < near or away > far then continue end
		local apart = turnBetween(math.atan2(each.At.z - bravo.z, each.At.x - bravo.x), bearing)
		if apart <= off then
			crystal, off = each, apart
		end
	end
	if not crystal then return nil, nil end
	local toward = math.atan2(bravo.z - crystal.At.z, bravo.x - crystal.At.x)
	local angle = toward + random:NextNumber(-Tune.DIG_BESIDE, Tune.DIG_BESIDE)
	local out = Field.FootOf(crystal) + random:NextNumber(Tune.DIG_OFF_FOOT.Min, Tune.DIG_OFF_FOOT.Max)
	return crystal.At.x + math.cos(angle) * out, crystal.At.z + math.sin(angle) * out, crystal
end

-- The field's crystal nearest `at`, or nil with none.
local function nearestCrystal(laid: Field.TField, at: vector): Field.TCrystal?
	local nearest, nearestAt = nil, math.huge
	for i, each in laid.Crystals do
		if i <= BRAVO then continue end
		local away = flat(each.At, at)
		if away < nearestAt then
			nearest, nearestAt = each, away
		end
	end
	return nearest
end

-- `waking` woken at `at` (open floor) by a shard out of `crystal` (nil: the nearest), leaving it `after` seconds from now
-- (stepShards). Raised at once with no crystal.
local function shardDig(
	player: Player,
	laid: Field.TField,
	at: vector,
	crystal: Field.TCrystal?,
	after: number,
	waking: TWaking
)
	local from = crystal or nearestCrystal(laid, at)
	if not from then
		local entity = raiseAt(waking.Id, at.x, at.z, at.y, waking.Health)
		if waking.OnRaised then waking.OnRaised(entity) end
		return
	end
	local seconds = math.min(Tune.DIG_SHARD_SECONDS + flat(from.At, at) * Tune.DIG_SHARD_PER_STUD, Tune.DIG_SHARD_MOST)
	local fly = TimeCore.GameClock + after
	table.insert(digShards, {
		Player = player,
		From = from.At,
		At = at,
		Fly = fly,
		Land = fly + seconds,
		IsFlown = false,
		Waking = waking,
	})
end

-- The shards in the air: each told to its player as it leaves its crystal, its body raised as it lands.
local function stepShards(now: number)
	for i = #digShards, 1, -1 do
		local shard = digShards[i]
		if not shard.IsFlown and now >= shard.Fly and shard.Player.Parent then
			shard.IsFlown = true
			-- A vector is a Vector3 on the wire.
			ServerNetworkCutscenes.TutorialShard.Fire(
				shard.Player,
				shard.From :: any,
				shard.At :: any,
				shard.Land - shard.Fly
			)
		end
		if now < shard.Land then continue end
		local waking = shard.Waking
		local entity = waking.Body
		if not entity then
			entity = raiseAt(waking.Id, shard.At.x, shard.At.z, shard.At.y, waking.Health)
		elseif EnemyWorld:contains(entity) then
			EnemiesService.Resurface(entity, shard.At)
		end
		digShards[i] = digShards[#digShards]
		digShards[#digShards] = nil
		if waking.OnRaised then waking.OnRaised(entity) end
	end
end

-- One of the dig's dead woken on the next bearing round Bravo for `player`, its shard leaving `after` seconds from now
-- (shardDig): beside its crystal (besideCrystal), or out on the open floor that way with none there (or none of its
-- spots open).
local function raiseDig(laid: Field.TField, player: Player, id: number, near: number, far: number, after: number)
	local bravo = laid.Bravo
	digBearing = (digBearing + Tune.DIG_STEP) % (2 * math.pi)
	for _ = 1, 3 do
		local x, z, crystal = besideCrystal(laid, near, far, digBearing)
		if not x or not z then break end
		local at = openAt(x, z, bravo.y)
		if at then
			shardDig(player, laid, at, crystal, after, { Id = id })
			return
		end
	end
	for _ = 1, 4 do
		local angle = digBearing + random:NextNumber(-Tune.DIG_SECTOR, Tune.DIG_SECTOR) / 2
		local out = random:NextNumber(near, far)
		local at = openAt(bravo.x + math.cos(angle) * out, bravo.z + math.sin(angle) * out, bravo.y)
		if at then
			shardDig(player, laid, at, nil, after, { Id = id })
			return
		end
	end
end

-- `count` of the run's first dead climbing out between `near` and `far` studs from the landing, each shown to every
-- client at once (their camera is in the sky over it as they come up).
local function raise(count: number, near: number, far: number)
	local at = (landing :: CFrame).Position
	for i = 1, count do
		local angle = (i / count + random:NextNumber(-0.3, 0.3) / count) * math.pi * 2
		local reach = random:NextNumber(near, far)
		local entity = raiseAt(pickMix(i), at.X + math.cos(angle) * reach, at.Z + math.sin(angle) * reach, at.Y)
		if entity then table.insert(ring, entity) end
	end
end

-- The pod at `frame` stands on the map as `key`: whoever it came down on is crushed (paid to `player`), and its floor
-- is walled and held, so nothing else lands on it either.
local function standPod(key: string, frame: CFrame, player: Player)
	if podFloors[key] then return end
	local at = vector.create(frame.X, frame.Y, frame.Z)
	killWhere(getCharacterEntityFromPlayer(player), function(position: vector): boolean
		return vector.magnitude(position - at) <= PodCore.RADIUS + Tune.CRUSH_PAST
	end)
	podFloors[key] = Foot.Wall(at, PodCore.RADIUS)
	mapRoom.Hold(key, at, PodCore.RADIUS)
end

local function freePod(key: string)
	local nodes = podFloors[key]
	if not nodes then return end
	podFloors[key] = nil
	Foot.Free(nodes)
	mapRoom.Free(key)
end

local function freePods()
	for key in table.clone(podFloors) do
		freePod(key)
	end
	domes.Clear(POD_DOME)
end

-- The one pod's dome up round it at `frame` (the upgrade pod's own: sealed, its floor walled, the crowd under it thrown
-- out past its wall), or with `isUp` false burst (the crowd pressed on it shoved off by the lift-off) and its floor and
-- the pod's let go.
local function podDome(frame: CFrame, isUp: boolean)
	local at = vector.create(frame.X, frame.Y, frame.Z)
	local radius = TutorialCore.POD_DOME_RADIUS
	if isUp then
		if podFloors[POD_DOME] then return end
		podFloors[POD_DOME] = Foot.Wall(at, radius)
		domes.Set(POD_DOME, at, radius)
		UpgradePod.RaiseDome(at, radius)
		return
	end
	if not podFloors[POD_DOME] then return end
	freePod(POD_DOME)
	freePod("TutorialOnePod")
	domes.Clear(POD_DOME)
	UpgradePod.BurstDome(at, radius)
end

-- Nothing more of the dig's: no dead kept coming, no crack, no shard in the air.
local function endDig()
	digFor, digCrack = nil, nil
	table.clear(digShards)
end

-- The pod is coming down: its rider is sat in it where it will land, and the dead climb out round it.
local function coming(player: Player)
	if digFor == player then
		endDig()
		EnemiesService.ClearAll()
	end
	if field then Field.WallBravo(field) end
	hold(player, PodCore.SeatRoot(landing :: CFrame), true)
	if hasRing then return end
	hasRing = true
	raise(Tune.RING, Tune.RING_NEAR, Tune.RING_FAR)
end

-- It hits: every body near enough dies, paid to `player`, and more climb out further off.
local function hit(player: Player)
	if hasHit then return end
	hasHit = true
	local at = toVector((landing :: CFrame).Position)
	local killed = {}
	for _, entity in ring do
		if not EnemyWorld:contains(entity) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if position and vector.magnitude(position - at) <= Tune.BLAST then table.insert(killed, entity) end
	end
	-- The run is on before the kills: they pay, and their coins fly, only in one. It is scripted: no wave starts.
	RoundService.IsScripted = true
	RoundService.Begin()
	RoundService.HoldWaves(math.huge)
	EnemiesService.KillMultiple(getCharacterEntityFromPlayer(player), killed, Tune.BLAST_DAMAGE)
	-- After its blast, which leaves nobody standing on it.
	standPod("TutorialLanding", landing :: CFrame, player)
	table.clear(ring)
	raise(Tune.MORE, Tune.MORE_NEAR, Tune.MORE_FAR)
end

local function tell(player: Player, step: number, at: vector?, to: vector?)
	-- A vector is a Vector3 on the wire.
	ServerNetworkCutscenes.TutorialStep.Fire(player, step, (at or vector.zero) :: any, (to or vector.zero) :: any)
end

-- The slow motion under a prompt of `player`'s, as long as their client keeps saying it is up (a lease:
-- TutorialCore.PROMPT_LEASE, so it lets go by itself whatever becomes of them).
local function slowUnder(player: Player)
	slowFor = player
	TimeService.SlowMotion({
		At = 0,
		Scale = TutorialCore.PROMPT_SLOW,
		In = TutorialCore.PROMPT_IN,
		Hold = TutorialCore.PROMPT_LEASE - TutorialCore.PROMPT_IN,
		Out = TutorialCore.PROMPT_OUT,
	})
end

-- Its press went in (or it is no longer theirs to press): time comes back at once. Never another slow motion's.
local function endSlow(player: Player)
	if slowFor ~= player then return end
	slowFor = nil
	TimeService.EndSlowMotion(0, TutorialCore.PROMPT_OUT)
end

-- Whether the prompt `player` just answered was pressed for them, once.
local function howPressed(player: Player): THow
	local wasForThem = pressedFor[player]
	pressedFor[player] = nil
	return if wasForThem then "PressedForThem" else "Pressed"
end

local function phaseTo(run: TStory, phase: string)
	if phase ~= run.Phase then
		AnalyticsEventsService.LogTutorialBeat(run.Player, run.Phase, run.BeatFor, run.How or "Played")
		if run.Phase == "Wave" then AnalyticsEventsService.LogOnboarding(run.Player, "Wave1Cleared") end
		if run.Phase == LAST_WAVE then AnalyticsEventsService.LogOnboarding(run.Player, "Wave2Cleared") end
		local step = PHASE_STEPS[phase]
		if step then AnalyticsEventsService.LogOnboarding(run.Player, step) end
		run.BeatFor, run.How = 0, nil
	end
	run.Phase = phase
	run.Since = TimeCore.GameClock
	run.RealFor = 0
end

-- The dead round `at` thrown by `throw` (a scan's wave, a moment's shove), carried out by the frame step.
local function throwFrom(run: TStory, at: vector, throw: Shockwave.TThrow)
	Shockwave.Step(run.Flung, run.Throw, 0, true)
	run.Throw, run.ThrowAt = throw, TimeCore.GameClock
	Shockwave.Throw(at, throw, run.Flung)
end

-- What their Gold is short of `price` is made up.
local function topUp(player: Player, price: number)
	local short = price - EconomyService.GetGold(player)
	if short > 0 then EconomyService.AddGold(player, short, EEconomySources.Tutorial) end
end

-- The pod is down: the Decoy's press in it is cast as every press is (its client's Abilities.Cast, paid for), so its
-- next doll is kept for the scene (its life, and a reach taking every one of the dead round the pod) and what Gold the
-- landing's kills left short of its price is made up.
local function armDecoy(player: Player)
	if thrown[player] or not landing then return end
	AbilityService.Keep(player, 1, TutorialCore.DECOY_LIFE, TutorialCore.DECOY_REACH)
	local ability = AbilitiesCore.AbilityAt(AbilityService.GetClass(player), 1)
	topUp(player, if ability then AbilitiesCore.CastCost(ability, 0) else 0)
end

-- The Decoy is out of the pod, and `how` it came to be.
local function logDecoy(player: Player, how: THow)
	AnalyticsEventsService.LogOnboarding(player, "DecoyThrown")
	AnalyticsEventsService.LogTutorialBeat(player, "Decoy", os.clock() - (askedAt[player] or os.clock()), how)
	askedAt[player] = nil
end

-- The Decoy out of the pod's door for them, into the crowd round it: their own press never came through (refused, or
-- lost with the intro cut short) by the time the door was open.
local function throwDecoy(player: Player)
	local frame = landing
	if not frame then return end
	local aim = (frame * CFrame.new(TutorialCore.DECOY_AT)).Position
	thrown[player] = { At = TimeCore.GameClock, Feet = aim, IsOff = false }
	logDecoy(player, "Ignored")
	AbilityService.Keep(player, 1, TutorialCore.DECOY_LIFE, TutorialCore.DECOY_REACH)
	AbilityService.CastFor(player, 1, aim)
end

-- The Decoy pops in their faces and takes every monster on the dig with it (the user's, 2026-12-18), paid to its
-- thrower: the dig is theirs as they step out.
local function setOff(player: Player)
	local throw = thrown[player]
	if not throw or throw.IsOff then return end
	throw.IsOff = true
	AnalyticsEventsService.LogOnboarding(player, "DecoyPopped")
	AbilityService.Detonate(player, 1)
	killWhere(getCharacterEntityFromPlayer(player), function(): boolean
		return true
	end)
	tell(player, ESteps.Cleared, toVector(throw.Feet))
	-- Nothing touched them while it stood (the user's, 2026-12-20: they watch it draw the crowd): hurtable from here.
	if madeGod[player] and not beats[player] then
		madeGod[player] = nil
		CharacterService.SetGod(player, false)
	end
	-- The first wave follows the pop.
	local run = story
	if run and run.Player == player and run.Phase == "Out" then phaseTo(run, "Out") end
end

-- Out of the pod with no Decoy thrown (the intro cut short: a client that froze, a scene that would not play): it is
-- thrown for them now, unhurtable until it pops as they would have been, or they stood with a pistol among thirty of
-- the landing's dead that nothing counted.
local function throwMissed(player: Player)
	if thrown[player] or not landing then return end
	throwDecoy(player)
	if CharacterService.IsGod(player) then return end
	madeGod[player] = true
	CharacterService.SetGod(player, true)
end

-- Its door is open: `player` stands at its ramp's foot and is let go, hurtable again (to 1 health: the guard), and the
-- story starts, the ladder's first gun in their hands since the run began (a commander lands armed: the user's,
-- 2026-12-20).
local function open(player: Player)
	hold(player, PodCore.FootRoot(landing :: CFrame), false)
	beats[player] = nil
	-- Unhurtable still while their Decoy stands (setOff gives it back).
	local throw = thrown[player]
	if madeGod[player] and (not throw or throw.IsOff) then
		madeGod[player] = nil
		CharacterService.SetGod(player, false)
	end
	waited = nil
	local laid = field
	if story or not laid then return end
	story = {
		Player = player,
		Phase = "Out",
		Since = TimeCore.GameClock,
		RealFor = 0,
		Field = laid,
		Flung = {},
		Throw = Tune.SCAN_THROW,
		ThrowAt = 0,
		HasThrown = false,
		ScanAt = nil,
		ScanTold = nil,
		Struck = nil,
		StruckAt = -math.huge,
		Done = {},
		Rex = nil,
		RexStage = "Wait",
		RexSpot = nil,
		RexFace = 0,
		RexAimAt = 0,
		SlowAt = 0,
		CastAt = 0,
		RexFell = nil,
		RexYaw = 0,
		OpenedAt = TimeCore.GameClock,
		PodFrame = nil,
		PodLandsAt = 0,
		PodAimAt = 0,
		IsPodLocked = false,
		PodGround = nil,
		BuyFrom = 1,
		Wave = {},
		WaveTotal = 0,
		WaveDead = -1,
		WaveHurt = 0,
		WaveHitAt = 0,
		HelpAt = nil,
		WasHelped = false,
		Watch = crowdFlow.NewWatch(),
		Under = {},
		FirstStep = WeaponService.StepOf(player),
		GoneFor = 0,
		Drift = vector.zero,
		Pours = {},
		PourBearing = nil,
		Poured = {},
		BeatFor = 0,
		How = nil,
		OutAt = os.clock(),
		OutFeet = feetOf(player),
		HasMoved = false,
		HasShot = false,
	}
end

local function reach(player: Player, beat: number)
	local was = beats[player]
	if not was or beat <= was or not landing then return end
	beats[player] = beat
	if was < EBeats.Coming and beat >= EBeats.Coming then coming(player) end
	if was < EBeats.Hit and beat >= EBeats.Hit then
		AnalyticsEventsService.LogOnboarding(player, "PodHit")
		DatabaseService.Update(player, function(profile)
			if profile.Tutorial.HasLanded then return false end
			profile.Tutorial.HasLanded = true
			return true
		end)
		hit(player)
	end
	if beat >= EBeats.Open then open(player) end
end

-- The next gun on the card is theirs to buy: what their Gold is short of its price is made up (a Decoy bought, a kill
-- missed), and the step they buy from kept.
local function offerNext(run: TStory, step: number, phase: string)
	local player = run.Player
	topUp(player, WeaponService.NextPrice(player) or 0)
	run.BuyFrom = WeaponService.StepOf(player)
	tell(player, step)
	phaseTo(run, phase)
end

-- What poured before is done with: the next pours are picked afresh, each as it starts, from where the commander stands
-- then.
local function clearPours(run: TStory)
	table.clear(run.Pours)
	table.clear(run.Poured)
	run.PourBearing = nil
end

-- The stand's pours, planned as it starts (POUR): each one's start, length and share of Total, the last ones the
-- biggest, every shard landed by the stand's end (TutorialCore.STAND).
local function planStand(run: TStory)
	local pour = Tune.POUR
	local seconds = pour.Seconds
	local now = TimeCore.GameClock
	clearPours(run)
	local last = TutorialCore.STAND - TutorialCore.POUR_CHARGE - seconds[2] - Tune.DIG_SHARD_MOST
	local count = math.floor((last - pour.First) / pour.Every) + 1
	-- The pours' weights are evenly spaced, so they sum to their count times the middle one's.
	local sum = count * (1 + pour.Ramp / 2)
	for i = 1, count do
		local u = (i - 1) / (count - 1)
		run.Pours[i] = {
			StartAt = now + pour.First + (i - 1) * pour.Every,
			Seconds = seconds[1] + (seconds[2] - seconds[1]) * u,
			Count = math.round(pour.Total * (1 + pour.Ramp * u) / sum),
			Raised = 0,
			MixFrom = i - 1,
			Health = pour.Health,
		}
	end
end

-- The stand's pours with its waves counted (TutorialCore.StandWaves): one crystal a wave, charging ahead of it so that
-- its burst is the wave's start. As planStand's otherwise: as many bodies, the last pours the biggest, all landed by the
-- stand's end.
local function planCount(run: TStory)
	local pour = Tune.POUR
	local now = TimeCore.GameClock
	clearPours(run)
	-- Everybody let out in the stand, for its kills.
	run.Wave = {}
	local first = TutorialCore.STAND_WAVE
	local count = TutorialCore.WAVES - first
	local sum = count * (1 + pour.Ramp / 2)
	local before = 0
	for i = 1, count do
		local u = (i - 1) / (count - 1)
		-- The stand's own is struck as it starts: its crystal is the first to charge.
		local startAt = math.max(TutorialCore.StandWaves[first + i - 1] - TutorialCore.POUR_CHARGE, pour.First)
		local left = TutorialCore.STAND - startAt - TutorialCore.POUR_CHARGE - Tune.DIG_SHARD_MOST
		local bodies = math.round(pour.Total * (1 + pour.Ramp * u) / sum)
		run.Pours[i] = {
			StartAt = now + startAt,
			Seconds = math.min(pour.Seconds[1] + (pour.Seconds[2] - pour.Seconds[1]) * u, left),
			Count = bodies,
			Raised = 0,
			MixFrom = i - 1,
			Health = pour.Health,
			Wave = first + i - 1,
			Kills = before * Tune.COUNT.Killed,
		}
		before += bodies
	end
end

-- The next wave of the stand's count brought sooner by the kills (COUNT), looked at only while it could be.
local function hurryCount(run: TStory, now: number)
	for i, each in run.Pours do
		if now >= each.StartAt then continue end
		if i == 1 or now < each.StartAt - Tune.COUNT.Early then return end
		local dead = 0
		for _, entity in run.Wave do
			if not EnemyWorld:contains(entity) then
				dead += 1
			end
		end
		if dead >= (each.Kills or math.huge) then each.StartAt = now end
		return
	end
end

-- A wave's pours, planned as it starts (WAVE_POUR): each crystal's start and share of the wave, the shares as even as
-- whole bodies go.
local function planWave(run: TStory, crystals: number)
	local pour = Tune.WAVE_POUR
	local now = TimeCore.GameClock
	clearPours(run)
	for i = 1, crystals do
		local before = math.floor(run.WaveTotal * (i - 1) / crystals)
		run.Pours[i] = {
			StartAt = now + pour.First + (i - 1) * pour.Every,
			Seconds = pour.Seconds,
			Count = math.floor(run.WaveTotal * i / crystals) - before,
			Raised = 0,
			MixFrom = before,
			Into = run.Wave,
		}
	end
end

-- The dead stirring far off as the one pod comes (STIR), planned as the shard is taken.
local function planStir(run: TStory)
	local stir = Tune.STIR
	local now = TimeCore.GameClock
	clearPours(run)
	for i = 1, stir.Crystals do
		run.Pours[i] = {
			StartAt = now + stir.First + (i - 1) * stir.Every,
			Seconds = stir.Seconds,
			Count = stir.Count,
			Raised = 0,
			MixFrom = i - 1,
		}
	end
end

-- Where the commander at `feet` will be `seconds` on if they keep running (LEAD_FROM); `feet` standing or circling.
local function leadOf(run: TStory, feet: vector, seconds: number): vector
	return if vector.magnitude(run.Drift) < Tune.LEAD_FROM then feet else feet + run.Drift * seconds
end

-- Their run averaged (DRIFT), a frame of `dt`.
local function stepDrift(run: TStory, dt: number)
	local root = rootOf(run.Player)
	local speed = if root then root.AssemblyLinearVelocity else Vector3.zero
	run.Drift += (vector.create(speed.X, 0, speed.Z) - run.Drift) * (1 - math.exp(-dt / Tune.DRIFT))
end

-- The height of the floor under the commander at `feet`: up on a crystal or in a jump, never their feet's own.
local function floorUnder(feet: vector): number
	return ArenaCore.GetFloorY(feet.x, feet.z, feet.y + 2) or feet.y
end

-- The way the commander looks across the floor: their camera's, their body's before it has said.
local function lookOf(run: TStory): vector
	local root = rootOf(run.Player)
	local look = AOIService.GetCameraLook(run.Player) or if root then root.CFrame.LookVector else Vector3.zAxis
	local across = vector.create(look.X, 0, look.Z)
	if vector.magnitude(across) < 1e-3 and root then
		across = vector.create(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	return if vector.magnitude(across) < 1e-3 then vector.create(0, 0, 1) else vector.normalize(across)
end

-- How far a crystal at `at` is for its dead to come to `feet`: a deck's height counted as the stairs' way (POUR_RISE).
local function pourWay(at: vector, feet: vector): number
	return flat(at, feet) + math.abs(at.y - feet.y) * Tune.POUR_RISE
end

-- Whether `at` is before a commander at `feet` looking along `look` (across the floor): `share` the cosine of how far to
-- the side it may be.
local function isAhead(look: vector, feet: vector, at: vector, share: number): boolean
	local x, z = at.x - feet.x, at.z - feet.z
	return x * look.x + z * look.z > math.sqrt(x * x + z * z) * share
end

-- The crystal the next pour comes out of, from the commander at `feet` (POUR): of the Choices nearest them past Near
-- (within Far, or the nearest anyway), not one of the Rest poured last, the one whose bearing from them is nearest the
-- golden angle on from the last pour's (for the first, the crystal they shot if it is past Near, or the nearest they
-- see: POUR_BEHIND), so the pours go round them. Nil with none but Bravo's.
local function pickPour(run: TStory, feet: vector): number?
	local pour = Tune.POUR
	local crystals = run.Field.Crystals
	local struck = run.Struck
	run.Struck = nil
	local nearest: { number } = {}
	local away: { [number]: number } = {}
	for i, crystal in crystals do
		if i <= BRAVO or flat(crystal.At, feet) < pour.Near then continue end
		away[i] = pourWay(crystal.At, feet)
		table.insert(nearest, i)
	end
	table.sort(nearest, function(a: number, b: number): boolean
		return away[a] < away[b]
	end)

	local choices: { number } = {}
	for _, i in nearest do
		if #choices >= pour.Choices or (#choices > 0 and away[i] > pour.Far) then break end
		table.insert(choices, i)
	end
	if struck and away[struck] and not table.find(choices, struck) then table.insert(choices, struck) end

	local bearing = run.PourBearing
	local wanted = if bearing then bearing + Tune.DIG_STEP else nil
	local look = lookOf(run)
	local best, bestOff, bestBearing = nil, math.huge, 0
	for _, i in choices do
		if #choices > pour.Rest and table.find(run.Poured, i) then continue end
		local at = crystals[i].At
		local each = math.atan2(at.z - feet.z, at.x - feet.x)
		local off = if wanted
			then turnBetween(each, wanted)
			else away[i] * (if isAhead(look, feet, at, 0.5) then 1 else Tune.POUR_BEHIND)
		if i == struck then off = -1 end
		if off < bestOff then
			best, bestOff, bestBearing = i, off, each
		end
	end
	if not best then return nil end
	run.PourBearing = bestBearing
	table.insert(run.Poured, 1, best)
	if #run.Poured > pour.Rest then table.remove(run.Poured) end

	return best
end

-- Open floor beside `crystal` on its side toward the commander at `feet` where one of its dead climbs out (POUR's Out
-- and Beside), each try that finds a wall or no floor looking wider round it, or nil with none.
local function pourSpot(crystal: Field.TCrystal, feet: vector): vector?
	local pour = Tune.POUR
	local at = crystal.At
	local toward = math.atan2(feet.z - at.z, feet.x - at.x)
	for try = 0, pour.Tries - 1 do
		local beside = pour.Beside + (math.pi - pour.Beside) * try / (pour.Tries - 1)
		local angle = toward + random:NextNumber(-beside, beside)
		local out = Field.FootOf(crystal) + random:NextNumber(pour.Out.Min, pour.Out.Max)
		local spot = openAt(at.x + math.cos(angle) * out, at.z + math.sin(angle) * out, at.y)
		if spot then return spot end
	end
	return nil
end

-- The crystal the next stir comes out of: Near to Far from the commander at `feet` (never one stirred already), the
-- farthest round from the ones before it (the first: the nearest past Near), so they come from apart.
local function pickStir(run: TStory, feet: vector): number?
	local stir = Tune.STIR
	local crystals = run.Field.Crystals
	local stirred: { number } = {}
	for _, each in run.Pours do
		if each.Crystal then table.insert(stirred, each.Crystal) end
	end
	local best, bestScore = nil, -math.huge
	for i, crystal in crystals do
		if i <= BRAVO or table.find(stirred, i) then continue end
		local away = flat(crystal.At, feet)
		if away < stir.Near or away > stir.Far then continue end
		local bearing = math.atan2(crystal.At.z - feet.z, crystal.At.x - feet.x)
		local score = -away
		for _, index in stirred do
			local at = crystals[index].At
			score += turnBetween(bearing, math.atan2(at.z - feet.z, at.x - feet.x)) * 100
		end
		if score > bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

-- The pours, a step: each crystal (`pick`'s, as its pour starts) shines, told to the client (ESteps.Pour), then lets go
-- of its shards over its seconds, each into the sand on its side toward `toward` (shardDig), a body climbing out where
-- each lands as a run's spawns do; from there they hunt the commander as a run's crowd does (the flowfields), never
-- walked. A spot walled or off the floor is tried again on the next step, somewhere else beside it.
local function stepPours(run: TStory, toward: vector, now: number, pick: (run: TStory, feet: vector) -> number?)
	for _, each in run.Pours do
		if each.Raised >= each.Count or now < each.StartAt then continue end
		local index = each.Crystal or pick(run, toward)
		if not index then
			each.Count = each.Raised
			continue
		end
		local crystal = run.Field.Crystals[index]
		if not each.Crystal then
			each.Crystal = index
			tell(run.Player, ESteps.Pour, crystal.At, vector.create(each.Wave or 0, 0, 0))
		end
		local pourAt = each.StartAt + TutorialCore.POUR_CHARGE
		if now < pourAt then continue end
		local into = each.Into
		local due = math.ceil(each.Count * math.min((now - pourAt) / each.Seconds, 1))
		while each.Raised < due do
			local spot = pourSpot(crystal, toward)
			if not spot then break end
			each.Raised += 1
			local waking: TWaking = { Id = pickMix(each.MixFrom + each.Raised), Health = each.Health }
			if into then
				waking.OnRaised = function(entity: any?)
					-- One that could not climb out is poured again.
					if entity then
						table.insert(into, entity)
					else
						each.Raised -= 1
					end
				end
			elseif each.Wave then
				waking.OnRaised = function(entity: any?)
					if entity then table.insert(run.Wave, entity) end
				end
			end
			shardDig(run.Player, run.Field, spot, crystal, 0, waking)
		end
		if not into and now > pourAt + each.Seconds + Tune.POUR.GiveUp then each.Count = each.Raised end
	end
end

-- A wave comes at them (`step` told, the phase `phase`), counted from nothing, out of its crystals (planWave).
local function startWave(run: TStory, step: number, phase: string)
	run.Wave = {}
	run.WaveTotal = WAVE_SIZES[phase]
	run.WaveDead = -1
	run.WasHelped = run.HelpAt ~= nil
	run.WaveHurt, run.WaveHitAt, run.HelpAt = 0, TimeCore.GameClock, nil
	run.Watch, run.Under = crowdFlow.NewWatch(), {}
	planWave(run, Tune.WAVE_POUR[phase])
	tell(run.Player, step)
	phaseTo(run, phase)
end

-- The crystal a body left behind comes up again by, for a commander at `feet` who will be at `at`: the nearest there
-- past POUR's Near that they see (POUR_BEHIND).
local function recallFrom(run: TStory, feet: vector, at: vector): Field.TCrystal?
	local nearest, nearestWay = nil, math.huge
	local look = lookOf(run)
	for i, crystal in run.Field.Crystals do
		if i <= BRAVO or flat(crystal.At, at) < Tune.POUR.Near then continue end
		local way = pourWay(crystal.At, at) * (if isAhead(look, feet, crystal.At, 0.5) then 1 else Tune.POUR_BEHIND)
		if way < nearestWay then
			nearest, nearestWay = crystal, way
		end
	end
	return nearest
end

-- The wave's bodies left behind (RECALL_AFTER) taken under, and those under brought up by a crystal near the commander
-- at `feet`, out of a shard. Never one climbing out or winding up a blow, one still dazed by a throw, nor one a doll has.
local function stepRecall(run: TStory, feet: vector, now: number)
	for entity, upAt in run.Under do
		if now < upAt then continue end
		run.Under[entity] = nil
		if not EnemyWorld:contains(entity) then continue end
		-- Outrun for good: it stays under, and the wave is one shorter.
		if now - run.Since >= Tune.OUTRUN then
			EnemiesService.KillMultiple(nil, { entity }, Tune.BLAST_DAMAGE)
			continue
		end
		local ahead = leadOf(run, feet, Tune.LEAD)
		local crystal = recallFrom(run, feet, ahead)
		local spot = if crystal then pourSpot(crystal, ahead) else nil
		if not crystal or not spot then
			-- Up where it went down: it is looked at again from there.
			EnemiesService.Resurface(entity, EnemyWorld:get(entity, Components.Position))
			continue
		end
		run.Under[entity] = math.huge
		shardDig(run.Player, run.Field, spot, crystal, 0, {
			Id = 0,
			Body = entity,
			OnRaised = function()
				run.Under[entity] = nil
			end,
		})
	end

	if now < run.ThrowAt + run.Throw.Seconds + run.Throw.DazeSeconds then return end
	for _, entity in run.Wave do
		if run.Under[entity] or not EnemyWorld:contains(entity) then continue end
		local position, health, windup =
			EnemyWorld:get(entity, Components.Position, Components.CurrentHealth, Components.AttackWindup)
		if not position or not health or (windup or 0) > 0 then continue end
		local away = flat(position, feet)
		local stalled = crowdFlow.Watch(run.Watch, entity, away, health, now)
		if away < Tune.RECALL_LOST and stalled < Tune.RECALL_AFTER then continue end
		if EnemyMovementService.LureReaching(position) then continue end
		crowdFlow.Forget(run.Watch, entity)
		local instanceId, data = EnemyWorld:get(entity, Components.InstanceId, Components.Data)
		local view = EnemiesCore.ViewSphere(data)
		local isSeen = AOIService.IsSeen(instanceId, position.x, position.y + view.x, position.z, view.y)
		local under = if isSeen then EnemiesCore.BURROW_SECONDS else 0
		EnemiesService.Burrow(entity, under + Tune.RECALL_HOLD)
		run.Under[entity] = now + under
	end
end

-- The wave, a step: its pours, its dead counted and sent as they change, those left behind brought back near
-- (stepRecall), its last few shown to the commander wherever they are as a round's are (RoundService), so the outline
-- their client draws (TutorialCore.LAST_MARKED) leads to them. True once every pour is out and every body of it is dead.
local function stepWave(run: TStory, feet: vector, now: number): boolean
	stepPours(run, leadOf(run, feet, Tune.LEAD), now, pickPour)
	stepRecall(run, feet, now)
	local alive, hurt = 0, 0
	for _, entity in run.Wave do
		if not EnemyWorld:contains(entity) then
			hurt += 1
			continue
		end
		alive += 1
		local health, most = EnemyWorld:get(entity, Components.CurrentHealth, Components.MaxHealth)
		if health and most and most > 0 then
			hurt += 1 - health / most
		end
	end
	if hurt > run.WaveHurt + 1e-3 then
		run.WaveHurt, run.WaveHitAt = hurt, now
	end
	local dead = #run.Wave - alive
	if dead ~= run.WaveDead then
		run.WaveDead = dead
		if run.Phase == "Wave" and dead > 0 then
			AnalyticsEventsService.LogOnboarding(run.Player, "Wave1FirstKill")
		elseif run.Phase == LAST_WAVE and dead >= run.WaveTotal / 2 then
			AnalyticsEventsService.LogOnboarding(run.Player, "Wave2HalfDead")
		end
		ServerNetworkCutscenes.TutorialCount.Fire(run.Player, dead, run.WaveTotal)
	end
	local left = run.WaveTotal - dead
	if left > 0 and left <= TutorialCore.LAST_MARKED then EnemiesService.ShowToEveryone() end

	-- Those whose shard is still in the air are to come.
	local owed = 0
	for _, each in run.Pours do
		owed += each.Count
	end
	return dead >= owed
end

-- Where the scan's ray lands: open floor SCAN_OUT ahead of the commander where they look, from where a run will have
-- them (SCAN_LEAD), turned either way round until it is clear of every crystal; at their feet with none.
local function scanSpot(run: TStory): vector?
	local feet = feetOf(run.Player)
	if not feet then return nil end
	local ground = floorUnder(feet)
	local look = lookOf(run)
	local start = math.atan2(look.z, look.x)
	for _, from in { leadOf(run, feet, TutorialCore.SCAN_LANDS * Tune.SCAN_LEAD), feet } do
		for i = 0, Tune.SCAN_TRIES * 2 do
			local angle = start + (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * Tune.SCAN_TURN
			local x, z = from.x + math.cos(angle) * Tune.SCAN_OUT, from.z + math.sin(angle) * Tune.SCAN_OUT
			local floorY = ArenaCore.GetFloorY(x, z, ground + 6)
			if not floorY or math.abs(floorY - ground) > Tune.SCAN_RISE then continue end
			local at = vector.create(x, floorY, z)
			if Field.IsClear(run.Field.Crystals, at, Tune.SCAN_CLEAR) then return at end
		end
	end
	return vector.create(feet.x, ground, feet.z)
end

-- Where GOOBER's ray lands to end a wave: on the body of it nearest the commander at `feet` that they see, never too near
-- to see it come down; before them with none (behind them, a player looking on saw nothing end it).
local function helpSpot(run: TStory, feet: vector): vector?
	local look = lookOf(run)
	local nearest, nearestAt = nil, 60
	for _, entity in run.Wave do
		if run.Under[entity] or not EnemyWorld:contains(entity) then continue end
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		local away = flat(position, feet)
		-- Well inside the view: at its edge the ray came down off the screen.
		if away >= Tune.HELP_NEAR and away < nearestAt and isAhead(look, feet, position, 0.85) then
			nearest, nearestAt = position, away
		end
	end
	return if nearest then openAt(nearest.x, nearest.z, nearest.y) or nearest else scanSpot(run)
end

-- The show never waits: a wave the commander is not fighting (HELP_AFTER), or cannot find the last of (HELP_LOST), is
-- ended by GOOBER (never over the scan's own ray): nothing more pours, and all that is up falls as its ray lands,
-- paying nobody.
local function stepHelp(run: TStory, feet: vector?, since: number, now: number)
	local at = run.HelpAt
	if not at then
		local after = if run.WasHelped and TutorialCore.COUNTS_WAVES then Tune.HELP_AGAIN else Tune.HELP_AFTER
		local isIdle = now - math.max(run.WaveHitAt, WeaponService.ShotAt(run.Player)) >= after
		local isLost = since >= Tune.WAVE_MOST and now - run.WaveHitAt >= Tune.HELP_LOST
		if not isIdle and not isLost then return end
		local told = run.ScanTold
		if told and now - told < TutorialCore.SCAN_LANDS + 1 then return end
		run.HelpAt = now
		run.How = "Helped"
		if feet then tell(run.Player, ESteps.Help, helpSpot(run, feet)) end
		return
	end
	if now - at < TutorialCore.SCAN_LANDS then return end
	for _, each in run.Pours do
		each.Count = each.Raised
	end
	EnemiesService.KillMultiple(nil, run.Wave, Tune.BLAST_DAMAGE)
end

local function rexAt(run: TStory): vector?
	local rex = run.Rex
	if not rex or not EnemyWorld:contains(rex) then return nil end
	return EnemyWorld:get(rex, Components.Position)
end

-- The commander's own ground, and the T-Rex's way to them: every body on it is taken away with no death (one falling
-- would hang in the slow motion before the lens), so the Cannon's scene, whose cameras stand there, is the two of them.
-- Only behind the cut to it (charge): taken as he burst out, half a second before, they were seen to vanish.
local function clearGround(run: TStory)
	local feet = feetOf(run.Player)
	if not feet then return end
	local rex = run.Rex
	local from = rexAt(run) or feet
	local along = vector.create(feet.x - from.x, 0, feet.z - from.z)
	local length = vector.magnitude(along)
	along = if length > 1e-3 then along / length else vector.create(0, 0, 1)
	local taken = bodiesWhere(function(position: vector, entity: any): boolean
		if entity == rex then return false end
		local away = vector.create(position.x - from.x, 0, position.z - from.z)
		local ahead = vector.dot(away, along)
		local isInLane = ahead >= 0 and ahead <= length and vector.magnitude(away - along * ahead) <= Tune.CLEAR_LANE
		return isInLane or flat(position, feet) <= Tune.CLEAR_ROUND
	end)
	for _, entity in taken do
		EnemiesService.Remove(entity, true)
	end
end

-- The T-Rex's charge in slow motion: the world at a crawl and the Cannon's prompt up.
local function charge(run: TStory)
	-- The slow motion from here is the Cannon's own.
	slowFor = nil
	TimeService.SlowMotion({
		At = 0,
		Scale = TutorialCore.SLOW_SCALE,
		In = Tune.SLOW_IN,
		Hold = Tune.SLOW_HOLD,
		Out = TutorialCore.CANNON_OUT,
	})
	TimeService.SetEnemyCrawl(Tune.CRAWL)
	-- The scene told first and the ground cleared after it, in one step of the server: they reach the client together, in
	-- that order, so the bodies go on the frame the camera cuts.
	tell(run.Player, ESteps.Charge, rexAt(run))
	clearGround(run)
	phaseTo(run, "Charge")
end

-- Where the T-Rex is to come up (RexSpot), asked by his dive until he breaks the floor `untilUp` seconds on
-- (BossService.DiveTo): by where their run will have them as the slow motion takes him, the last place kept while it
-- still is a good one.
local function aimRex(run: TStory, untilUp: number): (vector?, number?)
	local feet, root, downAt = feetOf(run.Player), rootOf(run.Player), rexAt(run)
	if not feet or not root or not downAt then return nil, nil end
	local now = TimeCore.GameClock
	local was = run.RexSpot
	if was and untilUp > 0 and now < run.RexAimAt then return was, run.RexFace end
	run.RexAimAt = now + Tune.REX_AIM_EVERY
	feet = vector.create(feet.x, floorUnder(feet), feet.z)
	-- Not all of their run after it: near enough for one who runs on, and not too far for one who turns back.
	local ahead = RexSpot.RunTo(feet, root.AssemblyLinearVelocity, untilUp + Tune.SLOW_AFTER * 0.75)
	local ask: RexSpot.TAsk =
		{ Crystals = run.Field.Crystals, Feet = feet, Ahead = ahead, Look = lookOf(run), DownAt = downAt }
	local spot = if was and RexSpot.IsGood(ask, was) then was else RexSpot.Find(ask) or was
	if not spot then return nil, nil end
	run.RexSpot, run.RexFace = spot, math.atan2(ahead.x - spot.x, ahead.z - spot.z)
	return spot, run.RexFace
end

-- The Cannon called at `aim` (by the thumb on the button in its scene, or for them): its scene plays on, and time comes
-- back as it ends.
local function cannonCalled(run: TStory, aim: vector)
	if run.Phase ~= "Charge" then return end
	run.CastAt = TimeCore.GameClock
	run.How = run.How or howPressed(run.Player)
	local feet = feetOf(run.Player)
	if feet then throwFrom(run, feet, Tune.SHOVE) end
	-- He is up out of the floor and over them as the beam lands (the slow motion lets go then).
	TimeService.SetEnemyCrawl(Tune.CRAWL_CALLED)
	TimeService.EndSlowMotion(TutorialCore.CANNON_SECONDS - TutorialCore.CANNON_OUT, TutorialCore.CANNON_OUT)
	tell(run.Player, ESteps.Cannon, aim)
	phaseTo(run, "Cannon")
end

-- The Cannon cast for them on the T-Rex. Refused (no meter, no body), its scene plays all the same.
local function castCannon(run: TStory)
	local player = run.Player
	local at = rexAt(run) or feetOf(player) or vector.zero
	AbilityService.CastFor(player, AbilitiesCore.UltimateSlot(AbilityService.GetClass(player)), toVector3(at))
	-- Nothing, had the cast already called it (OnCast).
	cannonCalled(run, at)
end

-- He is killed where he stands, theirs in the index, the world at its own speed again and none of the dead still on its
-- way up. Gives back where, nil with him gone already.
local function killRex(run: TStory): vector?
	TimeService.SetEnemyCrawl(1)
	table.clear(digShards)
	local rex, at = run.Rex, rexAt(run)
	if not rex or not at then return nil end
	run.RexFell, run.RexYaw = at, EnemyWorld:get(rex, Components.Yaw) or 0
	EnemyWorld:remove(rex, Components.Immunity)
	EnemiesService.Kill(getCharacterEntityFromPlayer(run.Player), rex, math.huge)
	return at
end

-- The beam is on him: his armor shatters and he falls (his death scene), and the shard is thrown out of it straight to
-- the commander's hand. Its blast clears the field: every one of the dead left from the stand drops with him (the
-- user's, 2026-12-20: no fight after the Cannon, only the way out).
local function rexDown(run: TStory)
	local rex = run.Rex
	local at = killRex(run)
	local playerFeet = feetOf(run.Player) or at or vector.zero
	killWhere(getCharacterEntityFromPlayer(run.Player), function(_, entity: any): boolean
		return entity ~= rex
	end)
	tell(run.Player, ESteps.Down, (at or playerFeet) + vector.create(0, 9, 0), playerFeet)
	phaseTo(run, "Down")
end

-- The map as the one pod's place is looked for on it (PodSpot), made as it is called.
local function podGround(run: TStory): PodSpot.TGround?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return nil end
	local rocks = {}
	for i, crystal in run.Field.Crystals do
		rocks[i] = { At = crystal.At, Reach = Field.FootOf(crystal) }
	end
	local fell = run.RexFell
	local rex = if fell then CFrame.new(toVector3(fell)) * CFrame.Angles(0, run.RexYaw, 0) else nil
	return PodSpot.Ground(Workspace, arena, rocks, rex)
end

-- Where the one pod comes down for the commander as they are now (PodSpot): by where their run will have them once it
-- is taken over (`lead` seconds on, never through a wall), before them (toward where the T-Rex fell: they stand turned
-- to it in the Cannon's scene until the pod's fall is cut to, whose lens is not their look), the place it is falling on
-- kept while it is still a good one. With no floor under them or no room anywhere it keeps its place, else the
-- landing's: there is always one, or the story would wait on it for ever.
local function podFrame(run: TStory, lead: number): CFrame?
	local ground = run.PodGround or podGround(run)
	run.PodGround = ground
	local root = rootOf(run.Player)
	if not ground or not root then return run.PodFrame or landing end
	local at = root.Position
	local speed = root.AssemblyLinearVelocity
	local way = Vector3.new(speed.X, 0, speed.Z) * lead
	if way.Magnitude > 0.5 then
		local wall = Workspace:Raycast(at, way, ground.Solid)
		at += if wall then way.Unit * math.max(wall.Distance - 2, 0) else way
	end
	-- In the air or up on something: the floor under them.
	local floor = PodSpot.FloorAt(ground, at.X, at.Y, at.Z)
	if not floor then return run.PodFrame or landing end
	local fell = run.RexFell
	local look = if fell then toVector3(fell) - at else AOIService.GetCameraLook(run.Player) or root.CFrame.LookVector
	return PodSpot.Find(ground, Vector3.new(at.X, floor, at.Z), look, run.PodFrame) or run.PodFrame or landing
end

-- Tells their client of the one pod at `frame` (the step `number`), with the way its door faces.
local function tellPod(run: TStory, number: number, frame: CFrame)
	tell(run.Player, number, toVector(frame.Position), toVector((frame * CFrame.new(0, 0, -10)).Position))
end

-- The one pod falling, `left` seconds from its landing: aimed after them every POD_AIM_EVERY until its place is settled,
-- ONE_POD_LOCK before it lands.
local function aimPod(run: TStory, now: number, left: number)
	if run.IsPodLocked then return end
	local isLocking = left <= TutorialCore.ONE_POD_LOCK
	if now < run.PodAimAt and not isLocking then return end
	run.PodAimAt, run.IsPodLocked = now + Tune.POD_AIM_EVERY, isLocking
	local was = run.PodFrame
	local frame = podFrame(run, math.clamp(left - TutorialCore.ONE_POD_LOCK, 0, Tune.POD_LEAD_MOST) + Tune.POD_LEAD)
	if not frame then return end
	run.PodFrame = frame
	if isLocking or not was or not frame:FuzzyEq(was, 0.02) then
		tellPod(run, if isLocking then ESteps.PodLock else ESteps.PodAim, frame)
	end
end

-- The scan under the second wave: called once SCAN_DEAD of it are down (or SCAN_MOST in), its ray's landing throwing
-- the dead round it.
local function stepScan(run: TStory, since: number, now: number)
	local told = run.ScanTold
	if not told then
		if since < Tune.SCAN_MOST and run.WaveDead < Tune.SCAN_DEAD then return end
		run.ScanTold = now
		AnalyticsEventsService.LogOnboarding(run.Player, "ScanCalled")
		run.ScanAt = scanSpot(run) or run.Field.Bravo
		tell(run.Player, ESteps.Scan, run.ScanAt, run.Field.Reyes)
		return
	end
	local scanAt = run.ScanAt
	if run.HasThrown or not scanAt or now - told < TutorialCore.SCAN_LANDS then return end
	run.HasThrown = true
	throwFrom(run, scanAt, Tune.SCAN_THROW)
end

-- The crystal the field answers from when none was shot (SHOOT_NEAR, SHOOT_BEHIND), or nil with none. The one to shoot
-- is the client's to ask for, from what its player sees (TutorialController/Shoot).
local function pickTarget(run: TStory): number?
	local feet = feetOf(run.Player)
	if not feet then return nil end
	local look = lookOf(run)
	local best, bestScore = nil, math.huge
	for i, crystal in run.Field.Crystals do
		local away = flat(crystal.At, feet)
		if i <= BRAVO or away < Tune.SHOOT_NEAR then continue end
		local score = away * (if isAhead(look, feet, crystal.At, 0.5) then 1 else Tune.SHOOT_BEHIND)
			+ math.abs(crystal.At.y - feet.y) * Tune.SHOOT_RISE
		if score < bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

-- Not a scratch on it, and every crystal of the field angry: the stand, on the crystal they shot first.
local function startStand(run: TStory)
	local struck = run.Struck
	run.How = run.How or (if run.StruckAt >= run.Since then "Played" else "Ignored")
	tell(run.Player, ESteps.Stand, if struck then run.Field.Crystals[struck].At else run.Field.Bravo)
	WeaponService.GiveForRun(run.Player, DataCore.Weapons.ById[EWeaponsIds.StarterSmg])
	phaseTo(run, "Stand")
	if TutorialCore.COUNTS_WAVES then
		planCount(run)
	else
		planStand(run)
	end
end

-- In the pod: the escape plays as a held scene, and the story is over once it has. `isSkipped`: its client opens it on
-- its results (skipToResults), so no pod is stood for it.
local function board(run: TStory, isSkipped: boolean?)
	local frame = run.PodFrame
	if not frame then return end
	if not isSkipped then
		-- Stood with its dome up since it landed; at once with no landing seen (`tutorial scene` at the escape).
		standPod("TutorialOnePod", frame, run.Player)
		podDome(frame, true)
	end
	hold(run.Player, PodCore.SeatRoot(frame), true)
	CharacterService.SetGod(run.Player, true)
	madeGod[run.Player] = true
	-- Played before the phase is the escape's: a scene still playing ends as this one starts, and its end must not be
	-- taken for the escape's. Live: the crowd claws at the pod's dome and its fire burns under it (a held match froze
	-- both). A hold skips it to its results.
	CutsceneService.Play(
		if isSkipped then TutorialCore.ESCAPE_RESULTS_SECONDS else TutorialCore.ESCAPE_SECONDS,
		PodCore.SKIP_FADE_SECONDS + TutorialCore.ESCAPE_RESULTS_SECONDS,
		true
	)
	-- With the door's way: a client that never saw the pod fall (`tutorial scene`) faces it by that.
	tellPod(run, ESteps.Escape, frame)
	phaseTo(run, "Escape")
end

-- Held to skip from the Cannon's press on (EBeats.Skipped, once their picture is black): what is left of the story up to
-- the escape is settled in one go, he counted as killed, and the escape opened on its results. The steps it runs past
-- are not told as seen. Pays nothing the scene would not have.
local function skipToResults(run: TStory)
	-- In at the pod's door as the black came in: the escape is on, and is cut as its own skip cuts it.
	if run.Phase == "Escape" then
		CutsceneService.Skip()
		return
	end
	if not SKIPPED_PHASES[run.Phase] then return end
	local player = run.Player
	TimeService.EndSlowMotion(0, TutorialCore.PROMPT_OUT)
	AbilityService.Detonate(player, AbilitiesCore.UltimateSlot(AbilityService.GetClass(player)))
	WeaponService.Disarm(player)
	killRex(run)
	EnemiesService.ClearAll()
	-- No pod is seen: wherever the first one came down will do, with no place looked for.
	run.PodFrame = run.PodFrame or landing
	run.How = "Skipped"
	board(run, true)
	-- The escape's own beat too.
	run.How = "Skipped"
end

-- The story's step on the game clock: what the phase does, and when it moves on.
local function stepStory(run: TStory)
	local player = run.Player
	local now = TimeCore.GameClock
	local since = now - run.Since
	local feet = feetOf(player)
	local phase = run.Phase

	if #run.Flung > 0 then Shockwave.Step(run.Flung, run.Throw, now - run.ThrowAt, false) end
	local shoveAt = Tune.SHOVE_AT[phase]
	if shoveAt and since >= shoveAt and not run.Done[phase] and feet then
		run.Done[phase] = true
		throwFrom(run, feet, Tune.SHOVE)
	end

	-- The landing's pod lifts off behind them once the door scene hands back (StationController/Landing's LIFT).
	if podFloors.TutorialLanding and now - run.OpenedAt >= Tune.LANDING_LIFTS then freePod("TutorialLanding") end

	if phase == "Out" then
		-- The first wave, at the gun in their hands: after the Decoy's pop (setOff starts the wait again), or with none
		-- thrown.
		local throw = thrown[player]
		local isPopped = throw ~= nil and throw.IsOff
		if (isPopped and since >= Tune.OUT) or (not throw and since >= Tune.OUT_MOST) then
			startWave(run, ESteps.Wave, "Wave")
		end
	elseif phase == "Upgrade" then
		-- Bought: asked first, or the Gold made up below would be the next gun's price.
		if WeaponService.StepOf(player) > run.BuyFrom then
			endSlow(player)
			AnalyticsEventsService.LogOnboarding(player, "GunBought")
			run.How = run.How or howPressed(player)
			startWave(run, ESteps.More, "More")
			return
		end
		-- Gold spent on something else meanwhile (the Decoy, the Foam Cannon, HEALTH) is made up, or neither they nor the
		-- clock could ever buy it.
		topUp(player, WeaponService.NextPrice(player) or 0)
		if run.RealFor >= Tune.BUY_MOST then
			run.How = "Ignored"
			WeaponService.Upgrade(player)
		end
	elseif WAVE_SIZES[phase] then
		stepHelp(run, feet, since, now)
		if phase == LAST_WAVE then stepScan(run, since, now) end
		if feet and stepWave(run, feet, now) then
			-- Its last kill is theirs: a boss's beat of slow motion, shorter (none for a wave GOOBER ended).
			if not run.HelpAt then TimeService.SlowMotion(Tune.LAST_KILL) end
			if phase == "Wave" and WeaponService.StepOf(player) > run.FirstStep then
				-- Bought already, on its key: the next one up was sold under the Double Barrel's name.
				for _, step in { "Wave1Cleared", "GunOffered", "GunBought" } do
					AnalyticsEventsService.LogOnboarding(player, step)
				end
				startWave(run, ESteps.More, "More")
			elseif phase == "Wave" then
				offerNext(run, ESteps.Upgrade, "Upgrade")
			elseif phase ~= LAST_WAVE then
				startWave(run, ESteps.Third, "Third")
			else
				phaseTo(run, "Stretch")
			end
		end
	elseif phase == "Stretch" then
		-- The wave cleared before the scan was done: its end first.
		stepScan(run, math.huge, now)
		local told = run.ScanTold
		if since >= Tune.STRETCH and told and now - told >= Tune.SCAN_SAID then
			tell(player, ESteps.Shoot)
			phaseTo(run, "Shoot")
		end
	elseif phase == "Shoot" then
		-- Ended by their shots (EBeats.Answered), or by itself, never between their shots.
		if since >= Tune.SHOOT_MOST and now - run.StruckAt >= Tune.SHOOT_GRACE then
			run.Struck = run.Struck or pickTarget(run)
			startStand(run)
		end
	elseif phase == "Stand" then
		if TutorialCore.COUNTS_WAVES then hurryCount(run, now) end
		if feet then stepPours(run, leadOf(run, feet, Tune.LEAD), now, pickPour) end
		if since >= TutorialCore.STAND / 2 and not run.Done.Halfway then
			run.Done.Halfway = true
			AnalyticsEventsService.LogOnboarding(player, "StandHalfway")
		end
		if since >= TutorialCore.STAND then
			AbilityService.FillUltimate(player, true)
			-- Up since the dig and drawn by the fight: he walks in (his Intro), never out of his heap again.
			local rex = BossIntroService.Arrive(EEnemiesIds.TRex, Tune.REX_HEALTH, nil, true)
			run.Rex = rex
			if rex then
				EnemyWorld:set(rex, Components.Immunity, math.huge)
				RoundService.HoldForBoss(rex)
			end
			phaseTo(run, "Rex")
		end
	elseif phase == "Rex" then
		-- His intro holds the match; once it lets go, his charge.
		if CutsceneService.IsPlaying() then return end
		local rex = run.Rex
		if rex and EnemyWorld:contains(rex) then EnemyWorld:set(rex, Components.Immunity, math.huge) end
		phaseTo(run, "RexUp")
	elseif phase == "RexUp" then
		-- Under the floor and up before the commander (asked until he is free to go); the slow motion SLOW_AFTER into
		-- his burst out of it.
		local rex = run.Rex
		if not rex or not EnemyWorld:contains(rex) then
			charge(run)
			return
		end
		local isUnder = EnemyWorld:has(rex, Tags.Submerged)
		if run.RexStage == "Wait" then
			run.RexSpot = nil
			local isUnderWay = BossService.DiveTo(rex, function(untilUp: number): (vector?, number?)
				return aimRex(run, untilUp)
			end)
			if isUnderWay then run.RexStage = "Sink" end
		elseif run.RexStage == "Sink" then
			if isUnder then run.RexStage = "Under" end
		elseif run.RexStage == "Under" then
			if not isUnder then
				run.RexStage = "Up"
				run.SlowAt = now + Tune.SLOW_AFTER
			end
		elseif now >= run.SlowAt then
			charge(run)
			return
		end
		-- No dive to be had: he comes on foot. One under way is seen out.
		if since >= Tune.SLOW_MOST and run.RexStage == "Wait" then charge(run) end
	elseif phase == "Charge" then
		-- `tutorial scene` at the Cannon: its client calls it as the prompt comes up (the cast is heard on the thumb).
		if run.RealFor >= Tune.CANNON_MOST then
			run.How = "Ignored"
			castCannon(run)
		end
	elseif phase == "Cannon" then
		local ability = AbilitiesCore.AbilityAt(AbilityService.GetClass(player), 3)
		local lands = if ability and ability.TargetSeconds then ability.TargetSeconds else 1
		if now >= run.CastAt + lands + Tune.BEAM_LANDS then rexDown(run) end
	elseif phase == "Down" then
		if since >= TutorialCore.SHARD_FLIGHT then
			tell(player, ESteps.Shard, feet)
			phaseTo(run, "Shard")
			planStir(run)
		end
	elseif phase == "Shard" then
		-- The beam put out once the shard is theirs: at its full length it burnt on, hunting, until the pod was down, and
		-- the run to it was taken with a column of white across the lens.
		if since >= Tune.BEAM_OUT and not run.Done.Beam then
			run.Done.Beam = true
			AbilityService.Detonate(player, AbilitiesCore.UltimateSlot(AbilityService.GetClass(player)))
			-- No fight after it: their gun goes under the Cannon's scene, never seen in their hands again, and the body
			-- held still behind that scene until the pod's is not to be hurt.
			WeaponService.Disarm(player)
			CharacterService.SetGod(player, true)
			madeGod[player] = true
		end
		if feet then stepPours(run, feet, now, pickStir) end
		if since >= Tune.ONE_POD_AFTER then
			local frame = podFrame(run, 0)
			if not frame then return end
			run.PodFrame = frame
			run.PodLandsAt = now + TutorialCore.ONE_POD_WAIT
			run.PodAimAt, run.IsPodLocked = now + Tune.POD_AIM_EVERY, false
			tellPod(run, ESteps.OnePod, frame)
			phaseTo(run, "OnePod")
		end
	elseif phase == "OnePod" then
		local left = run.PodLandsAt - now
		aimPod(run, now, left)
		-- Down: it stands, and its dome goes up round it at once (the user's, 2026-12-20), so they walk into it.
		local frame = run.PodFrame
		if frame and left <= 0 and not podFloors.TutorialOnePod then
			AnalyticsEventsService.LogOnboarding(player, "PodLanded")
			standPod("TutorialOnePod", frame, player)
			podDome(frame, true)
		end
		if feet then stepPours(run, feet, now, pickStir) end
		if since >= TutorialCore.ONE_POD_WAIT + Tune.RUN_MOST then
			run.How = "Ignored"
			board(run)
		end
	end
end

-- Their run of it is behind them, seen through or not: the lobby gives them its two gifts next (LobbyTutorialCore) and
-- never sends them here again.
local function markDone(player: Player)
	DatabaseService.Update(player, function(profile)
		if profile.Tutorial.Step >= 1 then return false end
		profile.Tutorial.Step = 1
		return true
	end)
end

-- `player` walks out of it for the lobby by choice (RETURN TO LOBBY).
function TutorialService.Decline(player: Player)
	local run = story
	local beat = if run and run.Player == player then run.Phase else "Intro"
	AnalyticsEventsService.LogTutorialBeat(player, beat, if run then run.BeatFor else 0, "Left")
	markDone(player)
end

-- The story is over: the tutorial marked done, which lets its kills into the index (IndexService), and the run ended.
local function finish(run: TStory)
	story = nil
	local player = run.Player
	if player.Parent then
		phaseTo(run, "Over")
		AnalyticsEventsService.LogOnboarding(player, "TutorialOver")
		markDone(player)
	end
	TutorialService.SetOn(false)
	TutorialService.OnFinished:Fire()
end

-- The beat on is stuck (STUCK): whatever it waits for will not come. On to the next, and said in the log.
local function pushOn(run: TStory)
	local phase = run.Phase
	warn(`[TutorialService] the beat {phase} was still on after {math.floor(run.RealFor)} s: moved on`)
	-- Counted afresh: were the way on to fail too, it is tried again as long after.
	run.RealFor = 0
	run.How = "Stuck"
	endSlow(run.Player)
	if phase == "Out" then
		startWave(run, ESteps.Wave, "Wave")
	elseif WAVE_SIZES[phase] then
		EnemiesService.ClearAll()
		table.clear(digShards)
		if phase == "Wave" then
			offerNext(run, ESteps.Upgrade, "Upgrade")
		elseif phase ~= LAST_WAVE then
			startWave(run, ESteps.Third, "Third")
		else
			phaseTo(run, "Stretch")
		end
	elseif phase == "Upgrade" then
		startWave(run, ESteps.More, "More")
	elseif phase == "Stretch" then
		tell(run.Player, ESteps.Shoot)
		phaseTo(run, "Shoot")
	elseif phase == "Shoot" then
		startStand(run)
	elseif phase == "Stand" then
		phaseTo(run, "Rex")
	elseif phase == "RexUp" then
		charge(run)
	elseif phase == "Charge" then
		cannonCalled(run, rexAt(run) or feetOf(run.Player) or vector.zero)
	elseif phase == "Cannon" then
		rexDown(run)
	elseif phase == "Escape" then
		finish(run)
	else
		run.PodFrame = run.PodFrame or landing
		board(run)
	end
end

-- A commander with no body to play with (it fell out of the map and the engine destroyed it: nobody dies here, so no
-- downing brings a revive) is given another, where the map spawns them.
local function keepBody(run: TStory, dt: number)
	local player = run.Player
	local root = rootOf(player)
	-- Alive on the books may still be a body the engine has taken out of the world with nobody told.
	local isThere = root ~= nil and root:IsDescendantOf(Workspace)
	local isAlive = CharacterService.IsAlive(player)
	if (isAlive and isThere) or run.Phase == "Escape" then
		run.GoneFor = 0
		return
	end
	run.GoneFor += dt
	if run.GoneFor < Tune.BODY_AFTER or (not isAlive and not CharacterService.CanRevive(player)) then return end
	-- The body takes a moment to load: asked for once, and again only if it never comes.
	run.GoneFor = -5
	warn(`[TutorialService] {player.Name} has no body in the beat {run.Phase}: another is given`)
	task.spawn(if isAlive then CharacterService.Spawn else CharacterService.Revive, player)
end

-- `tutorial scene <n>` past the intro: the landing taken as played (the run on, everybody stood out where its pod would
-- be, hurtable), the story set up as it stands by that scene (the Double Barrel bought over the pistol, the minigun) and
-- moved on to its step: the second wave with its scan; the stand's end, so the T-Rex comes; or the one pod's door, so
-- the escape plays.
local function jumpStory(players: { Player }, scene: number)
	RoundService.IsScripted = true
	RoundService.Begin()
	RoundService.HoldWaves(math.huge)
	for _, player in players do
		open(player)
	end
	local run = story
	if not run then return end
	local player = run.Player
	topUp(player, WeaponService.NextPrice(player) or 0)
	WeaponService.Upgrade(player)
	if scene >= SCENES.ESCAPE then
		run.PodFrame = podFrame(run, 0)
		board(run)
		return
	end
	if scene >= SCENES.CHARGE then
		WeaponService.GiveForRun(player, DataCore.Weapons.ById[EWeaponsIds.StarterSmg])
		phaseTo(run, "Stand")
		run.Since -= TutorialCore.STAND
		return
	end
	-- The scan is the last wave's before the crystal: it is called as that starts.
	startWave(run, if LAST_WAVE == "Third" then ESteps.Third else ESteps.More, LAST_WAVE)
	run.Since -= Tune.SCAN_MOST
end

-- Whether every one of `players` has seen the intro down to the landing, in a tutorial they then left.
local function haveLanded(players: { Player }): boolean
	for _, player in players do
		local profile = DatabaseService.Get(player)
		if not profile or not profile.Tutorial.HasLanded then return false end
	end

	return #players > 0
end

-- The intro starts for `players` in place of the arrival (MatchService): their bodies parked off the map in god mode,
-- one landing for them all, the crystal field laid round it. False with no landing on this map: the arrival plays
-- instead.
function TutorialService.Begin(players: { Player }): boolean
	local roots: { BasePart } = {}
	for _, player in players do
		local root = rootOf(player)
		if root then table.insert(roots, root) end
	end
	local frame = PodService.LandingFor(roots)
	if not frame then return false end
	-- `tutorial scene <n>`'s scene, once (`tutorial on` is its 1); 0 from the start. Nobody back in a tutorial they left
	-- sits through the whole intro again.
	local scene = jumpTo or (if haveLanded(players) then SCENES.LANDING else 0)
	jumpTo = nil
	-- A fresh story: nothing of the run before it left standing (the console's `tutorial on` mid-run).
	EnemiesService.ClearAll()
	freePods()
	landing = frame
	table.clear(ring)
	hasRing, hasHit = false, false
	if field then Field.Clear(field) end
	field = Field.Build(frame)
	if not field then
		warn("[TutorialService] no room for the crystal field on this map: the story after the landing will not play")
	end
	-- Past the intro the story starts at once (scenes 1 to 7 are the intro's, run on to on its client); with no field
	-- there is no story to start in, and the intro plays.
	local isPastIntro = scene >= SCENES.SCAN and field ~= nil
	local crystals: any = if field then field.Crystals else {}
	-- In Bravo's ring for the dig (the dead it raises close on them), off the map with no field to stand in.
	local waitAt = if field then CFrame.new(toVector3(field.Bravo) + Vector3.yAxis * PodCore.ROOT_HEIGHT) else Tune.PARK
	for _, player in players do
		if not CharacterService.IsGod(player) then madeGod[player] = true end
		CharacterService.SetGod(player, true)
		hold(player, waitAt, true)
		beats[player] = 0
		skippedIntro[player] = nil
		ServerNetworkCutscenes.TutorialField.Fire(player, crystals, scene)
		if not isPastIntro then
			ServerNetworkCutscenes.TutorialIntro.Fire(player, { At = frame.Position, Yaw = PodCore.YawOf(frame) })
		end
	end
	if isPastIntro then
		jumpStory(players, scene)
		return true
	end
	waited = { Players = table.clone(players), For = 0, Quiet = 0 }
	return true
end

-- The tutorial stops where it is (the console's `tutorial off`, a run restarted): nobody is held any more, the field
-- comes off the map and the run is an ordinary one's again.
function TutorialService.Stop()
	waited = nil
	endDig()
	for player in beats do
		local root = rootOf(player)
		if root then root.Anchored = false end
	end
	if story then
		local root = rootOf(story.Player)
		if root then root.Anchored = false end
		Shockwave.Step(story.Flung, story.Throw, 0, true)
	end
	for player in madeGod do
		CharacterService.SetGod(player, false)
	end
	table.clear(madeGod)
	table.clear(thrown)
	table.clear(askedAt)
	table.clear(pressedFor)
	table.clear(skippedIntro)
	table.clear(beats)
	table.clear(ring)
	landing = nil
	story = nil
	freePods()
	if field then Field.Clear(field) end
	field = nil
	RoundService.IsScripted = false
	-- Stopped under a prompt or in the Cannon's scene: its slow motion was held for the scene, a minute and more.
	slowFor = nil
	TimeService.EndSlowMotion(0, TutorialCore.PROMPT_OUT)
	TimeService.SetEnemyCrawl(1)
end

-- `player` has come to a moment of the dig (a step of the onboarding funnel), if they are watching it.
local function logDig(player: Player, step: string)
	if skippedIntro[player] then return end
	AnalyticsEventsService.LogOnboarding(player, step)
end

-- The intro's dig, on its client's beats (only while its intro has not reached the pod): the first hand, the dead all
-- round Bravo, the T-Rex out of his heap, the cut to the station.
local function digBeat(player: Player, beat: number)
	local laid = field
	if beats[player] ~= 0 or not laid then return end
	local bravo = laid.Bravo
	if beat == EBeats.DigHand then
		-- Toward them until the floor is open: a cell its crystal walls can reach it (2 studs at most, tutorial.luau's
		-- `hand`).
		local hand = TutorialCore.DigHand(laid.Crystals :: any)
		local toward = Vector3.new(bravo.x - hand.X, 0, bravo.z - hand.Z)
		toward = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.zero
		for _, step in Tune.DIG_HAND_STEPS do
			local at = hand + toward * step
			local floor = openAt(at.X, at.Z, bravo.y)
			if floor then
				shardDig(player, laid, floor, laid.Crystals[TutorialCore.DIG_STONE], 0, { Id = EEnemiesIds.Basic })
				break
			end
		end
	elseif beat == EBeats.DigRise then
		logDig(player, "SceneDeadRising")
		digFor, digKillAt, digKeepAt = player, TimeCore.GameClock + 1.4, TimeCore.GameClock + 2.5
		-- Their shards rain down thickest at first.
		for i = 1, Tune.DIG_RISE do
			local after = Tune.DIG_SHARD_SPREAD * ((i - 1) / math.max(Tune.DIG_RISE - 1, 1)) ^ 1.3
			raiseDig(laid, player, pickMix(i), Tune.DIG_NEAR, Tune.DIG_FAR, after)
		end
	elseif beat == EBeats.DigRex then
		logDig(player, "SceneRexBurst")
		killWhere(nil, function(position: vector): boolean
			return flat(position, laid.Pit) <= Tune.DIG_REX
		end)
	elseif beat == EBeats.DigCharge then
		-- His crack under the sand at them (TutorialCore.DigCrack and DIG_TUNNEL_SECONDS: the client draws it on the same
		-- clock): every body over it goes down as it passes (stepDig).
		local points = table.create(#laid.Crack)
		local length = 0
		for i, point in laid.Crack do
			points[i] = toVector(point)
			if i > 1 then
				length += flat(points[i], points[i - 1])
			end
		end
		digCrack = { At = TimeCore.GameClock, Points = points, Length = length }
	elseif beat == EBeats.DigOver then
		endDig()
		EnemiesService.ClearAll()
		Field.WallBravo(laid)
		hold(player, Tune.PARK, true)
	end
end

-- The T-Rex's crack at Bravo, a step: every body it has passed under goes down, and as it reaches its end (he bursts
-- up there) every one near him.
local function stepCrack(now: number)
	local crack = digCrack
	if not crack then return end
	local points = crack.Points
	local share = math.min((now - crack.At) / TutorialCore.DIG_TUNNEL_SECONDS, 1)
	local passed = crack.Length * share
	local last = points[#points]
	killWhere(nil, function(position: vector): boolean
		-- How far off the crack this body stands, and how far along it the point of it nearest the body is.
		local along, nearest, nearestAt = 0, math.huge, 0
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local ab = vector.create(b.x - a.x, 0, b.z - a.z)
			local length = vector.magnitude(ab)
			if length < 1e-3 then continue end
			local ap = vector.create(position.x - a.x, 0, position.z - a.z)
			local run = math.clamp(vector.dot(ap, ab) / length, 0, length)
			local off = vector.magnitude(ap - ab * (run / length))
			if off < nearest then
				nearest, nearestAt = off, along + run
			end
			along += length
		end
		local isOver = nearest <= Tune.DIG_REX_WIDE and nearestAt <= passed
		return isOver or (share >= 1 and flat(position, last) <= Tune.DIG_REX_UP)
	end)
	if share >= 1 then digCrack = nil end
end

-- Bravo's guns on the dig: the nearest of the dead within reach of their middle drops, one at a time; and more climb
-- out further off as they fall, until the cut.
local function stepDig()
	local laid = field
	local now = TimeCore.GameClock
	-- The first hand's shard flies before the dig is on (DigRise).
	if #digShards > 0 then stepShards(now) end
	if not digFor or not laid then return end
	stepCrack(now)
	local bravo = laid.Bravo
	if now >= digKeepAt then
		digKeepAt = now + Tune.DIG_KEEP_EVERY
		-- The shards still in the air count: their bodies are on their way.
		local alive = #digShards
		for _ in EnemyBodies do
			alive += 1
		end
		for i = 1, math.min(Tune.DIG_KEEP - alive, Tune.DIG_KEEP_BATCH) do
			local after = random:NextNumber(0, Tune.DIG_SHARD_KEEP_SPREAD)
			raiseDig(laid, digFor, pickMix(alive + i), Tune.DIG_NEAR + 10, Tune.DIG_FAR + 8, after)
		end
	end
	local isDue = now >= digKillAt
	local nearest, nearestAt = nil, Tune.DIG_REACH
	local close = {}
	for entity, position in EnemyBodies do
		local away = flat(position, bravo)
		if away < Tune.DIG_CLOSE then
			table.insert(close, entity)
		elseif away < nearestAt then
			nearest, nearestAt = entity, away
		end
	end
	if isDue and nearest then
		digKillAt = now + Tune.DIG_EVERY
		table.insert(close, nearest)
	end
	EnemiesService.KillMultiple(nil, close, Tune.BLAST_DAMAGE)
end

-- The intro waited for, a frame of `dt`: whoever's client has gone quiet, or never ends it, is stood out of the pod and
-- the story goes on (their client, back, drops what is left of its intro: TutorialController).
local function stepWaited(dt: number)
	local wait = waited
	if not wait then return end
	-- A server that itself stopped a while has heard nobody meanwhile.
	local passed = math.min(dt, 0.5)
	wait.For += passed
	wait.Quiet += passed
	if wait.Quiet < Tune.INTRO_QUIET and wait.For < Tune.INTRO_MOST then return end
	waited = nil
	for _, player in wait.Players do
		if not beats[player] then continue end
		warn(`[TutorialService] {player.Name}'s intro never ended: the story goes on without it`)
		reach(player, EBeats.Open)
		throwMissed(player)
		AnalyticsEventsService.LogOnboarding(player, "PodOpened")
	end
end

ClientNetworkCutscenes.TutorialBeat.On(function(player: Player, beat: number, crystal: number?)
	if waited and beats[player] then waited.Quiet = 0 end
	if beat == EBeats.Playing then return end
	-- What only tells how a new player gets on: a scene of the part they are in, and a prompt pressed for them.
	if beat == EBeats.Scene then
		local step = if crystal then SCENE_STEPS[crystal] else nil
		local isIntro = beats[player] ~= nil
		local isEscape = story ~= nil and story.Player == player and story.Phase == "Escape"
		if not step or not (if (crystal :: number) <= 7 then isIntro else isEscape) then return end
		-- A skip runs on to the Decoy's scene, which is seen.
		if skippedIntro[player] and (crystal :: number) < SCENES.DECOY then return end
		AnalyticsEventsService.LogOnboarding(player, step)
		return
	elseif beat == EBeats.Skipped then
		local told = story
		if told and told.Player == player then
			skipToResults(told)
			return
		end
		-- With the seconds of it they sat through.
		local wait = waited
		if not beats[player] or not wait or skippedIntro[player] then return end
		skippedIntro[player] = true
		AnalyticsEventsService.LogTutorialBeat(player, "Intro", wait.For, "Skipped")
		return
	elseif beat == EBeats.PressedFor then
		if beats[player] or (story and story.Player == player) then pressedFor[player] = true end
		return
	end
	-- The intro's beats: only the intro playing for this player moves, and only forward.
	if beat <= EBeats.Open then
		local was = beats[player]
		reach(player, beat)
		if not was then return end
		if was < EBeats.Hit and beat >= EBeats.Hit and beat < EBeats.Open then armDecoy(player) end
		if beat >= EBeats.Open then
			throwMissed(player)
			-- After the Decoy thrown for one who never pressed: the door opens on it.
			AnalyticsEventsService.LogOnboarding(player, "PodOpened")
		end
		return
	end
	if beat >= EBeats.DigHand and beat <= EBeats.DigCharge then
		digBeat(player, beat)
		return
	end
	-- A prompt up on their client: the Decoy's, shut in the pod until it is thrown, or the Double Barrel's until it is
	-- bought (one already sold as its word came slows nothing). Its press, or anything past it, lets time go.
	if beat == EBeats.PromptUp then
		local was = beats[player]
		local isDecoy = was ~= nil and was >= EBeats.Hit and not thrown[player]
		local current = story
		local isBuy = current ~= nil and current.Player == player and current.Phase == "Upgrade"
		if isDecoy and not askedAt[player] then
			askedAt[player] = os.clock()
			AnalyticsEventsService.LogOnboarding(player, "DecoyAsked")
		end
		if isDecoy or isBuy then slowUnder(player) end
		return
	elseif beat == EBeats.PromptDown then
		endSlow(player)
		return
	end
	-- The Decoy from the pod, as its door opens: thrown for them if their press was not (OnCast below), once.
	if beat == EBeats.Decoy then
		local was = beats[player]
		if not was or was < EBeats.Hit or thrown[player] then return end
		throwDecoy(player)
		return
	end
	local run = story
	if not run or run.Player ~= player then return end
	-- A crystal shot while one is asked for: the field's anger starts from the last. Whether it was shot is not checked:
	-- it only starts the stand sooner, and pays nothing.
	if beat == EBeats.Struck or beat == EBeats.Answered then
		if run.Phase ~= "Shoot" or not crystal or not run.Field.Crystals[crystal] then return end
		run.Struck, run.StruckAt = crystal, TimeCore.GameClock
		if beat == EBeats.Answered then startStand(run) end
		return
	end
	-- The Cannon called on their client (the thumb on the button in its scene, after their press or its prompt's
	-- ladder): cast now, so its call is heard on the button.
	if beat == EBeats.Cannon then
		if run.Phase == "Charge" then castCannon(run) end
		return
	end
	-- The escape: the pod's lift-off bursts its dome, throwing off the crowd clawing at it; its cut inside empties the
	-- dig. Once each.
	if beat == EBeats.Lift or beat == EBeats.Clear then
		if run.Phase ~= "Escape" or run.Done[`Escape{beat}`] then return end
		run.Done[`Escape{beat}`] = true
		if run.PodFrame then podDome(run.PodFrame, false) end
		if beat == EBeats.Clear then EnemiesService.ClearAll() end
		return
	end
	-- In at the one pod's door (its client's run reached it, or gave up on it and plays the escape all the same): it is
	-- down, and they are boarded. Not checked for reach: the claim only ends the story's last steps sooner, it pays
	-- nothing, and its client is already playing the escape, whose beats this phase must hear.
	if beat == EBeats.Extract then
		if run.Phase ~= "OnePod" or not run.PodFrame or TimeCore.GameClock < run.PodLandsAt then return end
		board(run)
	end
end)

-- The Decoy pressed in the dark pod, cast as every press is: the scene's doll, set off as its life ends (Heartbeat).
AbilityService.OnCast:Connect(function(player: Player, ability, isUltimate: boolean)
	local frame = landing
	local was = beats[player]
	if isUltimate or ability.Kind ~= "Decoy" or thrown[player] or not frame or not was or was < EBeats.Hit then
		return
	end
	thrown[player] =
		{ At = TimeCore.GameClock, Feet = (frame * CFrame.new(TutorialCore.DECOY_AT)).Position, IsOff = false }
	logDecoy(player, howPressed(player))
	endSlow(player)
end)

-- The Cannon called by the player's own press in the T-Rex's charge.
AbilityService.OnCast:Connect(function(player: Player, _, isUltimate: boolean, root: BasePart)
	local run = story
	if not run or run.Player ~= player or not isUltimate then return end
	cannonCalled(run, rexAt(run) or toVector(root.Position))
end)

-- A scene that held the match is over, played out or skipped: the T-Rex's arrival, or the escape.
CutsceneService.OnEnded:Connect(function(wasSkipped: boolean)
	local run = story
	if not run or (run.Phase ~= "Rex" and run.Phase ~= "Escape") then return end
	if wasSkipped then run.How = "Skipped" end
	if run.Phase == "Escape" then finish(run) end
end)

-- The commander's first steps and their first shot, told once each with the seconds they took to find them.
local function tellFirsts(run: TStory)
	local player = run.Player
	if not run.HasMoved then
		local feet = feetOf(player)
		local from = run.OutFeet
		if feet and from and flat(feet, from) >= Tune.MOVED and run.Phase ~= "Escape" then
			run.HasMoved = true
			AnalyticsEventsService.LogTutorialBeat(player, "FirstMove", os.clock() - run.OutAt, "Played")
		end
	end
	if not run.HasShot and WeaponService.ShotAt(player) >= run.OpenedAt then
		run.HasShot = true
		AnalyticsEventsService.LogTutorialBeat(player, "FirstShot", os.clock() - run.OutAt, "Played")
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	stepDig()
	stepWaited(dt)
	-- Each Decoy thrown from a landing pod is set off once the crowd is piled on it.
	for player, throw in thrown do
		local popAt = throw.At + Tune.DECOY_FLIGHT + TutorialCore.DECOY_LIFE - Tune.DECOY_EARLY
		if not throw.IsOff and TimeCore.GameClock >= popAt then setOff(player) end
	end
	local run = story
	if not run or TimeCore.IsPaused then return end
	if not run.Player.Parent then
		-- Whoever else is here is not left in a run with no waves.
		if #Players:GetPlayers() > 0 then
			finish(run)
		else
			story = nil
		end
		return
	end
	run.RealFor += dt
	run.BeatFor += dt
	tellFirsts(run)
	-- Before the step: one that errors each frame is moved on too.
	keepBody(run, dt)
	stepDrift(run, dt)
	if run.RealFor >= (Tune.STUCK[run.Phase] or math.huge) then
		pushOn(run)
		return
	end
	stepStory(run)
end)

TutorialService.OnStart = function()
	-- The commander cannot die in the tutorial: a blow that would leaves them 1 health.
	CharacterService.AddGuard(function(characterEntity, player: Player, amount: number): number
		local run = story
		if not run or run.Player ~= player then return amount end
		local health = World:get(characterEntity, Components.CurrentHealth) or 0
		return math.max(math.min(amount, health - 1), 0)
	end)
end

TutorialService.OnPlayerDisconnected = function(player: Player)
	madeGod[player] = nil
	thrown[player] = nil
	beats[player] = nil
	askedAt[player] = nil
	pressedFor[player] = nil
	skippedIntro[player] = nil
	-- Their dig would raise its dead for ever.
	if digFor == player then endDig() end
	-- Whoever is left is not left in their slow motion (the Cannon's holds a minute and more).
	endSlow(player)
	local run = story
	if not run or run.Player ~= player or (run.Phase ~= "Charge" and run.Phase ~= "Cannon") then return end
	TimeService.EndSlowMotion(0, TutorialCore.PROMPT_OUT)
	TimeService.SetEnemyCrawl(1)
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(TutorialService)
