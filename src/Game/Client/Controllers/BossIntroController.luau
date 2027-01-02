-- A boss's intro (Bosses.Intro), played for everyone every time a boss arrives while the server holds the match:
-- its Intro clip at full speed whatever the held clock, its camera shots in the boss's own frame
-- (BossesCore.INTRO_SHOTS) with their handheld drift and impact jolts, a grade, the letterbox and its name card, and
-- its beats thrown in the house look: the T-Rex's walk-in, stomp, roar and bite (the delivered scene's), the Giant
-- Spider's descent on its thread, landing, sharpening, its rear-up and screech, its blades' slam and its jaws' snap. Each boss's look is its STYLES entry.
-- Where the map holds the T-Rex's fossil heap (the Fossil Dig), he rises out of it instead (Bosses.Intro's last field):
-- his Rebuild clip, which starts on the heap's pose, so the heap is swapped for his body under the opening black, its
-- own shots (BossesCore.REBUILD_SHOTS) and beats (REBUILD), whoever stood in the heap thrown clear on the crystal's
-- first beat. Between bosses this steps the heap too (Utils/fossilHeap): its crystal waking as his way fills. He lies
-- there in the tutorial alone: after it he has crawled off, and no bones are where he fell.
-- A boss coming in its story scene has no intro here (StoryScenesController); the Spider Queens still have theirs, off
-- their cave and when they come back in a run.
-- Everything runs off BossesCore.IntroClock, the clock the server holds the match by. Once the whole squad has held to
-- skip it (CutsceneController), it cuts to black and hands back at once.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CutsceneController = require(script.Parent.CutsceneController)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
-- Through PlayerScripts, the copy that runs (see HudController).
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local clearView = require(script.Parent.Parent.Utils.clearView)
local giantLens = require(script.Parent.Parent.Utils.giantLens)
-- (Their scenes' own moves: each tells coreGiantShow of itself.)
require(script.Parent.Parent.Utils.giantMoltenScene)
require(script.Parent.Parent.Utils.giantShatteredScene)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local trexSounds = require(script.Parent.Parent.Utils.trexSounds)
local fossilHeap = require(script.Parent.Parent.Utils.fossilHeap)
local nextBoss = require(script.Parent.Parent.Utils.nextBoss)
local storyRun = require(script.Parent.Parent.Utils.storyRun)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local spiderSounds = require(script.Parent.Parent.Utils.spiderSounds)
local spiderLegs = require(script.Parent.Parent.Utils.spiderLegs)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local NameCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.NameCard)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkBosses = Network.Server.Bosses

local LocalPlayer = Players.LocalPlayer
local ENEMIES = DataCore.Enemies.ById
local create = vide.create
local source = vide.source
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local GREEN = Color3.fromRGB(90, 255, 140)
local RED = Color3.fromRGB(255, 58, 42)

local Tune = table.freeze({
	-- Seconds to wait for the boss's rig before playing without it.
	RIG_WAIT = 1.5,
	-- The handheld drift's size over the intro's clock (as delivered): (clock, degrees of wander).
	HANDHELD = table.freeze({ { 0, 0.06 }, { 3.6, 0.05 }, { 7.35, 0.3 }, { 9.4, 0.12 }, { 12.9, 0.05 } }),
	DRIFT_DEGREES = 6,
	-- The impact jolt: each beat sets it at least this high; it decays this much a second; the field of view kicks
	-- this many degrees at a jolt of 1.
	JOLT_STEP = 0.3,
	JOLT_STOMP = 1,
	JOLT_ROAR = 1.4,
	JOLT_CHOMP = 0.6,
	JOLT_ROARING = 0.35,
	JOLT_DECAY = 1.6,
	JOLT_FOV = 8,
	-- The roar's breath lasts this long on the clock (it rides the slow motion).
	ROAR_FROM = 7.3,
	ROAR_UNTIL = 9.25,
	-- The grade (clock, value[, ease]) as delivered.
	SATURATION = table.freeze({ { 0, -0.35 }, { 7.3, -0.3 }, { 7.45, 0.15, "Out" }, { 9.5, -0.15 }, { 12.9, -0.2 } }),
	CONTRAST = table.freeze({ { 0, 0.15 }, { 7.3, 0.2 }, { 7.45, 0.35, "Out" }, { 9.5, 0.2 } }),
	TINT_CALM = Color3.fromRGB(205, 232, 222),
	TINT_ROAR = Color3.fromRGB(185, 255, 200),
	-- Depth of field held round what the shot looks at.
	FOCUS_RADIUS = 7,
	NEAR_BLUR = 0.5,
	FAR_BLUR = 0.55,
	-- The screen's white flash on each beat, and how fast it fades (a second).
	FLASH_STOMP = 0.25,
	FLASH_ROAR = 0.45,
	FLASH_CHOMP = 0.6,
	FLASH_FADE = 2.5,
	-- The letterbox's bars (a share of the screen's height each) sliding in and out.
	BARS = 0.125,
	BARS_SECONDS = 0.6,
	-- The name card comes in at this clock.
	TITLE_AT = 10.05,
	-- The fade to black before the hand back, and out of it after.
	FADE_OUT = 0.6,
	FADE_IN = 0.8,
	-- A skip goes to black this fast.
	SKIP_FADE = 0.3,
	-- A walk-in step lands this hard (trexFx.Footfall), the feet planted for the roar this hard; the stomp's wave and
	-- the roar's run out this far.
	STEP_STRENGTH = 1.2,
	ROAR_FEET = 1.5,
	STOMP_REACH = 40,
	STOMP_WAVE_SPEED = 50,
	STOMP_WAVE = 1.2,
	-- The stomp as big as the Quake's last beat: the moment the intro is built round.
	STOMP_SIZE = 1.5,
	ROAR_REACH = 70,
	-- The roar pours out of a mouth this far ahead of the jaw bone, for as long as the roar lasts on the clock
	-- (ROAR_FROM to ROAR_UNTIL); its ride is given this long at most.
	MOUTH_AHEAD = 2,
	ROAR_RIDE = 6,
	-- The maw closes round the snout's tip, this far ahead of the body and this high: its U runs from 2.6 behind this
	-- point to 4.5 past it, so at the Intro clip's bite the snout's 20.7-stud reach sits inside its back teeth.
	MAW_AHEAD = 19,
	MAW_HEIGHT = 7,
	-- The hunt, the neck's moves between the walk-in and the stomp, on the Intro clip's seconds (the clock runs at them
	-- until the roar). Its right eye socket, right nostril and front teeth in the Head bone's frame (+Z out of the
	-- snout, studs at the game's scale), measured on the rig; the left ones mirror them.
	EYE = Vector3.new(1.7, -0.5, 1.8),
	NOSTRIL = Vector3.new(0.7, -2.1, 7.3),
	TEETH = Vector3.new(0, -4, 7.3),
	-- Breath puffed out of the nostrils as the head rises with the jaws parted.
	SNORTS = table.freeze({ 3.64, 3.8, 3.96 }),
	-- The sockets' glare (clock, strength[, ease]): kindling as the head whips round, flaring as it locks on at GLINT,
	-- easing off as it turns away, gone by the stomp's shot.
	GLARE = table.freeze({
		{ 4.1, 0 },
		{ 4.8, 0.7, "In" },
		{ 4.86, 1.3, "Out" },
		{ 4.95, 1 },
		{ 5.47, 0.3 },
		{ 5.75, 0, "Out" },
	}),
	GLINT = 4.85,
	-- Dust and bone shaken off the neck (clock, size): the whip, the snap back.
	SHAKES = table.freeze({ { 4.68, 1 }, { 5.3, 0.6 } }),
	-- The teeth shutting.
	CLICKS = table.freeze({ 4.36, 5.12 }),
	-- Dust pulled into the jaws on the crouch before the roar; they spring open at 7.15.
	INHALE_FROM = 6.62,
	INHALE_UNTIL = 7.12,
	-- The hand back looks at the boss this high.
	LOOK_HEIGHT = 7.5,
	-- A body's middle over its feet.
	ROOT_HEIGHT = 3,
	-- Seconds before its end the Intro clip gives way to the idle. Its last frame is the Idle's at IdleAt, so with the
	-- Idle started that far back the two are one motion and the switch (blended, EnemiesController) has nothing to hide.
	SETTLE_FADE = 0.3,
	-- The music clears room for the stomp, the roar and the chomp, since a sound is heard against the second before
	-- it: down to this share from this long before the stomp, back this long after the chomp (clock seconds).
	MUSIC_DUCK = 0.2,
	MUSIC_DOWN_BEFORE = 1,
	MUSIC_DOWN_SECONDS = 0.8,
	MUSIC_UP_AFTER = 0.4,
	-- A giant comes with his wave's crowd up, and his shots pass over its heads: whoever is this near the lens is out of them.
	GIANT_NEAR = 25,
	-- The view shakes with a giant that strains, this hard by the end of it.
	GIANT_STRAIN = 0.4,
	MUSIC_UP_SECONDS = 2.5,
})

-- Each boss's look over its intro: its handheld wander, its grade (clock, value[, ease]) with the tint swung to its peak
-- round PeakAt, and its name card's look (UI/NameCard), colour and moment.
type TStyle = {
	Handheld: { { any } },
	Saturation: { { any } },
	Contrast: { { any } },
	TintCalm: Color3,
	TintPeak: Color3,
	PeakAt: number,
	PeakWidth: number,
	TitleAt: number,
	Card: string,
	Glow: Color3,
}

-- What the view does at a giant's Rise (his clip's own beats), by his set: what knocks it (clock, jolt), his roar, from when to
-- when, and what he strains to hold together before it.
type TGiantBeats = { Jolts: { { number } }, Roar: { number }, Strain: { number }? }
local GIANT_BEATS: { [string]: TGiantBeats } = table.freeze({
	-- Each hand down on the edge, out of the crust, down again.
	CrystalGiant = table.freeze({
		Jolts = table.freeze({ { 2.36, 0.6 }, { 4.06, 0.7 }, { 6.05, 1 }, { 12.6, 0.8 } }),
		Roar = table.freeze({ 9.45, 12.15 }),
	}),
	-- Under the crust, out of it, the pool's edge gone, his claw, his hammer.
	MoltenGiant = table.freeze({
		Jolts = table.freeze({ { 5.05, 0.4 }, { 5.45, 1.1 }, { 5.9, 0.9 }, { 7.35, 0.6 }, { 8.73, 1 } }),
		Roar = table.freeze({ 9.95, 11.35 }),
	}),
	-- His hands out of the floor, his pieces one on another, whole, and apart again.
	ShatteredGiant = table.freeze({
		Jolts = table.freeze({
			{ 3, 0.8 },
			{ 3.36, 0.7 },
			{ 5.5, 0.35 },
			{ 5.92, 0.4 },
			{ 6.7, 0.5 },
			{ 7.2, 0.4 },
			{ 7.8, 0.55 },
			{ 10, 1.2 },
		}),
		Roar = table.freeze({ 10.1, 11.6 }),
		Strain = table.freeze({ 8.8, 10 }),
	}),
	-- The pool thrown up with him in it, his hands on its rim, tearing it wider, his face.
	TheCore = table.freeze({
		Jolts = table.freeze({ { 2.6, 1.25 }, { 3.5, 0.6 }, { 4.6, 0.8 }, { 5.75, 0.45 }, { 7, 0.55 } }),
		Roar = table.freeze({ 7.7, 9.2 }),
		Strain = table.freeze({ 1.2, 2.6 }),
	}),
}) :: any

local STYLES: { [string]: TStyle } = table.freeze({
	TRex = table.freeze({
		Handheld = Tune.HANDHELD,
		Saturation = Tune.SATURATION,
		Contrast = Tune.CONTRAST,
		TintCalm = Tune.TINT_CALM,
		TintPeak = Tune.TINT_ROAR,
		PeakAt = 7.9,
		PeakWidth = 1.2,
		TitleAt = Tune.TITLE_AT,
		Card = "Impact",
		Glow = GREEN,
	}),
	-- Out of the heap: drained and cold while he pulls himself together, a breath of colour on the crack, then the
	-- Intro's grade from its roar on (REBUILD_SHIFT earlier).
	TRexRebuild = table.freeze({
		Handheld = table.freeze({
			{ -0.9, 0.04 },
			{ 1.3, 0.06 },
			{ 2.7, 0.12 },
			{ 3.46, 0.06 },
			{ 3.9, 0.16 },
			{ 4.95, 0.05 },
			{ 7.35 + BossesCore.REBUILD_SHIFT, 0.3 },
			{ 9.4 + BossesCore.REBUILD_SHIFT, 0.12 },
			{ 12.9 + BossesCore.REBUILD_SHIFT, 0.05 },
		}),
		Saturation = table.freeze({
			{ -0.9, -0.45 },
			{ 3.85, -0.4 },
			{ 3.95, -0.12, "Out" },
			{ 4.9, -0.3 },
			{ 7.3 + BossesCore.REBUILD_SHIFT, -0.3 },
			{ 7.45 + BossesCore.REBUILD_SHIFT, 0.15, "Out" },
			{ 9.5 + BossesCore.REBUILD_SHIFT, -0.15 },
			{ 12.9 + BossesCore.REBUILD_SHIFT, -0.2 },
		}),
		Contrast = table.freeze({
			{ -0.9, 0.2 },
			{ 7.3 + BossesCore.REBUILD_SHIFT, 0.2 },
			{ 7.45 + BossesCore.REBUILD_SHIFT, 0.35, "Out" },
			{ 9.5 + BossesCore.REBUILD_SHIFT, 0.2 },
		}),
		TintCalm = Color3.fromRGB(198, 224, 214),
		TintPeak = Tune.TINT_ROAR,
		PeakAt = 7.9 + BossesCore.REBUILD_SHIFT,
		PeakWidth = 1.2,
		TitleAt = Tune.TITLE_AT + BossesCore.REBUILD_SHIFT,
		Card = "Impact",
		Glow = GREEN,
	}),
	-- Dark and drained while he hauls himself out, violet as his eyes and his Heart light, and his roar.
	CrystalGiant = table.freeze({
		Handheld = table.freeze({ { 0, 0.06 }, { 6, 0.14 }, { 7.5, 0.05 }, { 9.4, 0.28 }, { 11, 0.12 }, { 12, 0.05 } }),
		Saturation = table.freeze({
			{ 0, -0.2 },
			{ 5.9, -0.2 },
			{ 6.2, 0.02, "Out" },
			{ 9.4, 0 },
			{ 9.6, 0.12, "Out" },
			{ 12, 0 },
		}),
		Contrast = table.freeze({ { 0, 0.1 }, { 9.4, 0.16 }, { 9.6, 0.28, "Out" }, { 11.4, 0.12 } }),
		TintCalm = Color3.fromRGB(236, 226, 244),
		TintPeak = Color3.fromRGB(226, 190, 255),
		PeakAt = 10.1,
		PeakWidth = 1.3,
		TitleAt = 9.55,
		Card = "Impact",
		Glow = Color3.fromRGB(190, 96, 255),
	}),
	-- Dark over the crust while he swims under it, his fire as he breaks out of it.
	MoltenGiant = table.freeze({
		Handheld = table.freeze({
			{ 0, 0.04 },
			{ 4.4, 0.08 },
			{ 4.7, 0.03 },
			{ 5.45, 0.24 },
			{ 7, 0.1 },
			{ 9.7, 0.05 },
			{ 9.95, 0.3 },
			{ 11.35, 0.12 },
			{ 12.6, 0.05 },
		}),
		Saturation = table.freeze({
			{ 0, -0.22 },
			{ 5.3, -0.26 },
			{ 5.5, 0.06, "Out" },
			{ 9.8, 0 },
			{ 10, 0.16, "Out" },
			{ 12.6, 0 },
		}),
		Contrast = table.freeze({ { 0, 0.12 }, { 5.3, 0.2 }, { 5.5, 0.14 }, { 9.95, 0.3, "Out" }, { 12, 0.12 } }),
		TintCalm = Color3.fromRGB(242, 226, 226),
		TintPeak = Color3.fromRGB(255, 200, 172),
		PeakAt = 10.5,
		PeakWidth = 1.4,
		TitleAt = 10,
		Card = "Impact",
		Glow = Color3.fromRGB(255, 118, 48),
	}),
	-- Quiet and drained while he finds himself, his own violet as he comes apart.
	ShatteredGiant = table.freeze({
		Handheld = table.freeze({
			{ 0, 0.05 },
			{ 2.9, 0.06 },
			{ 3.1, 0.18 },
			{ 5, 0.08 },
			{ 8.8, 0.06 },
			{ 10, 0.3 },
			{ 11.6, 0.12 },
			{ 13, 0.05 },
		}),
		Saturation = table.freeze({
			{ 0, -0.3 },
			{ 8.2, -0.24 },
			{ 8.4, -0.08, "Out" },
			{ 9.9, -0.12 },
			{ 10.05, 0.16, "Out" },
			{ 13, 0 },
		}),
		Contrast = table.freeze({ { 0, 0.12 }, { 9.9, 0.18 }, { 10.05, 0.3, "Out" }, { 12, 0.12 } }),
		TintCalm = Color3.fromRGB(226, 222, 244),
		TintPeak = Color3.fromRGB(222, 184, 255),
		PeakAt = 10.6,
		PeakWidth = 1.4,
		TitleAt = 10.15,
		Card = "Impact",
		Glow = Color3.fromRGB(190, 96, 255),
	}),
	-- Dark as the pool goes out, then his own fire.
	TheCore = table.freeze({
		Handheld = table.freeze({
			{ 0, 0.04 },
			{ 1.2, 0.12 },
			{ 2.6, 0.32 },
			{ 4.6, 0.16 },
			{ 7, 0.06 },
			{ 7.7, 0.3 },
			{ 9.2, 0.12 },
			{ 10, 0.05 },
		}),
		Saturation = table.freeze({
			{ 0, -0.1 },
			{ 0.6, -0.4 },
			{ 2.55, -0.45 },
			{ 2.7, 0.12, "Out" },
			{ 6.8, 0 },
			{ 7.8, 0.18, "Out" },
			{ 10, 0.02 },
		}),
		Contrast = table.freeze({ { 0, 0.12 }, { 0.6, 0.26 }, { 2.7, 0.18 }, { 7.7, 0.3, "Out" }, { 9.6, 0.14 } }),
		TintCalm = Color3.fromRGB(238, 222, 240),
		TintPeak = Color3.fromRGB(255, 206, 178),
		PeakAt = 8.3,
		PeakWidth = 1.4,
		TitleAt = 7.75,
		Card = "Impact",
		Glow = Color3.fromRGB(255, 128, 66),
	}),
	-- Cold and violet as its scene was delivered, flushed red while it screeches.
	Spider = table.freeze({
		Handheld = table.freeze({
			{ 0, 0.08 },
			{ 2.9, 0.14 },
			{ 3.3, 0.05 },
			{ 4.8, 0.03 },
			{ 7.3, 0.08 },
			{ 7.95, 0.3 },
			{ 9.9, 0.25 },
			{ 10.55, 0.1 },
			{ 12.6, 0.05 },
		}),
		Saturation = table.freeze({
			{ 0, -0.3 },
			{ 7.95, -0.25 },
			{ 8.25, 0.12, "Out" },
			{ 9.9, 0.05 },
			{ 10.8, -0.15 },
			{ 12.6, -0.2 },
		}),
		Contrast = table.freeze({ { 0, 0.12 }, { 7.95, 0.2 }, { 8.25, 0.36, "Out" }, { 10.2, 0.34 }, { 11, 0.2 } }),
		TintCalm = Color3.fromRGB(235, 222, 255),
		TintPeak = Color3.fromRGB(255, 175, 165),
		PeakAt = 9,
		PeakWidth = 1.3,
		TitleAt = 10.8,
		-- Hers alone (the user's pick, 2026-12-19): the halves locking as her blades do.
		Card = "Split",
		Glow = RED,
	}),
})

-- The spider's beats on its Intro clip's seconds (Assets/models/Bosses/Spider/anim/spider_clips.py: BOB, TOUCH,
-- SHARP_CROSS, SHARPEN, COIL, REARED, SLAM, SNAP, FREE, BRACE_AT): its thread runs out and takes its weight (TAUT), then
-- lets go as its first feet reach the floor, each pair touches down, the body lands; it studies the players, raises
-- its blades and crosses them (CROSS), draws each down the other (DRAW long); then it coils with its blades planted
-- wide and its third pair braced (left, right), flings four blades at the sky as it rears (REAR to REARED) and
-- screeches (the clip slows there, its Intro.Roar), chops them down from SCREECH_END into the floor at SLAM, snaps its
-- jaws, wrenches each blade out (FREE) and steps it home STEP_HOME later, the braced pair last (BRACE_HOME).
local SPIDER = table.freeze({
	TAUT = 1.3,
	THREAD_SNAP = 2.75,
	TOUCH = table.freeze({ 2.68, 2.78, 2.88, 2.97 }),
	LANDED = 2.97,
	STUDY = 3.3,
	-- Its head turned to look the squad over: left, right, left (measured off the clip's head yaw).
	LOOK = table.freeze({ 3.73, 4.4, 5.08 }),
	RAISE = 4.7,
	CROSS = 5.75,
	SHARPEN = table.freeze({ 5.8, 6.35, 6.9 }),
	DRAW = 0.4,
	COIL = 7.3,
	PLANT = 7.66,
	BRACE = table.freeze({ L = 7.62, R = 7.76 }),
	REAR = 7.95,
	REARED = 8.32,
	SCREECH = 8.2,
	-- Its core flushes again through the screech.
	PULSE = table.freeze({ 8.65, 9.1, 9.55 }),
	SCREECH_END = 9.9,
	SLAM = 10.15,
	SNAP = 10.55,
	FREE = table.freeze({ ["1_L"] = 10.88, ["2_L"] = 10.94, ["1_R"] = 11.02, ["2_R"] = 11.08 }),
	STEP_HOME = 0.42,
	BRACE_HOME = table.freeze({ L = 11.43, R = 11.57 }),
	-- Real seconds a blade's fling and the screech may ride at most (the clip is slowed through them; each ends on
	-- its clip second).
	RIDE_SECONDS = 8,
	-- Its voice leaves its jaws this far down off level: reared, they are well over the players' heads.
	SCREECH_DOWN = 0.3,
	-- The four legs whose blades it raises and brings down.
	RAISED = table.freeze({ "1_L", "1_R", "2_L", "2_R" }),
	-- The music clears room for the landing and comes back after the snap.
	MUSIC_DOWN = 2,
	MUSIC_UP = 11.2,
	-- How hard its landing and its blades' slam come down (shares of its pounce's).
	LANDING_SIZE = 0.75,
	SLAM_SIZE = 1,
	-- Jolts (as Tune's) and white flashes.
	JOLT_TAUT = 0.5,
	JOLT_TOUCH = 0.35,
	JOLT_LANDED = 1,
	JOLT_DRAW = 0.18,
	JOLT_PLANT = 0.3,
	JOLT_SCREECH = 1.2,
	JOLT_SCREECHING = 0.35,
	JOLT_SLAM = 1.4,
	JOLT_SNAP = 0.55,
	JOLT_WRENCH = 0.25,
	FLASH_LANDED = 0.2,
	FLASH_SCREECH = 0.3,
	FLASH_SLAM = 0.45,
	FLASH_SNAP = 0.3,
	-- Points sampled along each blade to find where they touch.
	BLADE_SAMPLES = 6,
	-- The thread's sky end, this far over the body.
	SKY = 240,
})

-- The T-Rex's Rebuild on its clip's seconds (Assets/models/Bosses/TRex/anim/rebuild.py, its MARKERS): the crystal's
-- first beat (PULSE) throws whoever stands in the heap clear and starts the heap trembling, dust shaken off its pieces
-- quicker and quicker (STIR_EVERY, first to last) until STIR_UNTIL; the failed lift from STRAIN, dropped at FALTER;
-- the ribcage hauled up at HEAVE; each piece clacking on its socket (CLACKS); the drop onto his feet (LAND); the skull
-- dragged from DRAG, a tug each neck vertebra (TUGS), the jaw snapping on (JAW); hauled up from LIFT and cracked on
-- (CRACK); the dog shake (SHAKE). From 4.9 it is the Intro's from its 6.65 (BossesCore.REBUILD_SHIFT): its inhale and
-- roar. Every cue is the review's pick (Assets/sounds/Review/TRexRebuild), laid on its moment as the films laid it.
local SHIFT = BossesCore.REBUILD_SHIFT
local REBUILD = table.freeze({
	PULSE = 0.15,
	STIR = 0.2,
	STIR_UNTIL = 1.25,
	STIR_EVERY = table.freeze({ 0.2, 0.06 }),
	STIR_STRENGTH = table.freeze({ 0.2, 0.5 }),
	-- The pieces the dust is shaken off.
	PIECES = table.freeze({
		"Tail3",
		"Tail2",
		"Tail1",
		"Hips",
		"Chest",
		"ArmL",
		"ArmR",
		"ForearmL",
		"ForearmR",
		"ThighL",
		"ThighR",
		"ShinL",
		"ShinR",
		"ToeL",
		"ToeR",
		"Neck1",
		"Neck2",
		"Neck3",
		"Head",
	}),
	STRAIN = 0.6,
	FALTER = 1.042,
	HEAVE = 1.3,
	CLACKS = table.freeze({
		{ "ThighL", 1.95 },
		{ "ThighR", 2.03 },
		{ "ShinL", 2.05 },
		{ "ShinR", 2.13 },
		{ "ShankL", 2.15 },
		{ "ShankR", 2.23 },
		{ "ToeL", 2.25 },
		{ "ToeR", 2.33 },
		{ "Tail1", 2.92 },
		{ "Neck1", 2.98 },
		{ "Tail2", 3.04 },
		{ "Neck2", 3.1 },
		{ "ArmL", 3.1 },
		{ "Tail3", 3.16 },
		{ "ArmR", 3.16 },
		{ "ForearmL", 3.18 },
		{ "Neck3", 3.22 },
		{ "ForearmR", 3.24 },
	}),
	-- The clacks that are feet: they also kick up the floor.
	FEET = table.freeze({ ToeL = true, ToeR = true }),
	LAND = 2.7,
	DRAG = 2.66,
	TUGS = table.freeze({ 2.66, 2.96, 3.08, 3.2 }),
	JAW = 2.8,
	LIFT = 3.46,
	CRACK = 3.9,
	SHAKE = 4.1,
	-- The Intro's breath in before the roar, where it falls here.
	INHALE_FROM = Tune.INHALE_FROM + SHIFT,
	INHALE_UNTIL = Tune.INHALE_UNTIL + SHIFT,
	-- How hard each lands on the camera (Tune's jolts) and in white (Tune's flashes).
	JOLT_PULSE = 0.6,
	JOLT_STIR = 0.08,
	JOLT_FALTER = 0.45,
	JOLT_HEAVE = 0.3,
	JOLT_CLACK = 0.15,
	JOLT_LAND = 1,
	JOLT_TUG = 0.2,
	JOLT_JAW = 0.25,
	JOLT_CRACK = 1.2,
	JOLT_SHAKE = 0.35,
	FLASH_PULSE = 0.3,
	FLASH_LAND = 0.15,
	FLASH_CRACK = 0.4,
	-- The pulse's wave over the pit's floor; the landing's stamp and wave.
	PULSE_REACH = 34,
	PULSE_WAVE_SPEED = 45,
	PULSE_WAVE = 0.9,
	LAND_SIZE = 0.6,
	LAND_REACH = 30,
	LAND_WAVE_SPEED = 50,
	LAND_WAVE = 0.9,
	-- Bones knocked together (trexFx.Rattle sizes), and the dust where a piece hits the floor (Footfall strengths).
	RATTLE_PULSE = 1.2,
	RATTLE_FALTER = 0.7,
	RATTLE_HEAVE = 1,
	RATTLE_CLACK = 0.35,
	RATTLE_CRACK = 1.2,
	RATTLE_SHAKE = 0.8,
	DUST_FALTER = 1.1,
	DUST_HEAVE = 1.3,
	DUST_TOE = 0.5,
	-- The crystal's light riding his chest (VFX.md 86: a flash at 0.8, a light that stays at 0.35 at most): at REST,
	-- flashed on its beats, each fading this much a second; gone by LIGHT_OUT (the boss's own paint carries on).
	LIGHT_REST = 0.22,
	LIGHT_RANGE = 24,
	LIGHT_FADE = 1.6,
	LIGHT_PULSE = 0.8,
	LIGHT_HEAVE = 0.5,
	LIGHT_LAND = 0.4,
	LIGHT_CRACK = 0.8,
	LIGHT_OUT = table.freeze({ 4.9, 5.6 }),
	LIGHT_MOST = 0.8,
	LIGHT_COLOR = Color3.fromRGB(70, 245, 95),
	-- The scene opens out of black over this long (the swap is under it).
	OPEN = 0.45,
	-- Thrown clear: this long in the air, as high as this plus a share of how far.
	THROW_SECONDS = 0.85,
	THROW_HEIGHT = 5,
	THROW_HEIGHT_SHARE = 0.25,
	-- Leant back this far at the top of the throw.
	THROW_LEAN = 25,
	THROW_DUST = 0.6,
	LAND_DUST = 0.7,
})

type TThrow = {
	Player: Player,
	To: Vector3,
	-- os.clock it was launched (nil until the crystal's beat) and where its body left from (its own client's).
	LaunchedAt: number?,
	From: CFrame?,
	Feet: number,
	HasLanded: boolean,
}

type TPlaying = {
	InstanceId: number,
	Data: TData.TEnemy,
	Intro: TData.TEnemyBossIntro,
	-- The clip played (Intro, or Rebuild out of the heap), and how far its intro beats come earlier than the Intro's.
	ClipName: string,
	IsRebuild: boolean,
	Shift: number,
	-- The Rebuild's light on his chest (its PointLight, in an Attachment), how bright its flashes are now and what
	-- was last written, and the dust's next shake (clock).
	Light: PointLight?,
	Glow: number,
	LightWritten: number,
	NextStir: number,
	-- os.clock its clip started: a rebuild's black lifts from there, whenever its body came.
	BegunAt: number,
	Style: TStyle,
	Shots: { { BossesCore.TShotKey } },
	Stage: CFrame,
	Frame: CFrame,
	StartedAt: number,
	Track: AnimationTrack?,
	Clock: number,
	Speed: number,
	Jolt: number,
	-- Beats already thrown, by name.
	Done: { [string]: boolean },
	-- Its bones by name, found once; where its head was last frame (a shake flings along the swing).
	Bones: { [string]: Bone },
	HeadAt: Vector3?,
	Grade: ColorCorrectionEffect,
	Focus: DepthOfFieldEffect,
	IsEnding: boolean,
	-- os.clock the squad skipped it at; nil while it plays out.
	SkippedAt: number?,
	-- What stands in the camera's way, out of this client's view until the black (Utils/clearView): the view, the
	-- frame it is stepped on, and the shot that frame was of (a new one is a cut).
	View: clearView.TView,
	Sight: clearView.TShot,
	Shot: number,
	-- The boss's name presented over the scene, in its style's look.
	Card: NameCard.TCard,
	-- A giant's scene (Intro.Scene): its lens, its light and its grade are its own.
	Lens: giantLens.TLens?,
}

local BossIntroController = {}

-- An intro is on screen.
BossIntroController.IsPlaying = source(false)

local playing: TPlaying? = nil

-- How fast the entrance goes now: a giant's scene holds him back where there is something to look at, and what he throws with him.
function BossIntroController.Pace(): number
	local intro = playing
	return if intro and intro.Lens and intro.Speed > 0 then intro.Speed else 1
end

-- The next boss last fetched (warmNextBoss), 0 for none.
local warmedId = 0
-- Name cards built before their boss comes (ReadyCard), by its id: in the entrance's own first frame one held a phone
-- 60 ms. false while a card waits for its turn.
local ready: { [number]: NameCard.TCard | false } = {}
-- What the overlay draws: the bars in (0 to 1), the black (0 to 1), the white flash.
local bars = source(0)
local black = source(0)
local flash = source(0)
-- The overlay's ScreenGui, which each intro's name card is put in.
local overlayGui: ScreenGui? = nil
-- The overlay stays up after the intro while the black and the bars go (os.clock it ended at).
local isOverlayUp = source(false)
local endedAt = -math.huge
-- A rebuild's black is up while its body is waited for: the body stands over the heap until its clip starts.
local isWaiting = source(false)
-- Whoever the heap's rise throws clear (Bosses.ThrownClear), until they land.
local throws: { TThrow } = {}
-- This client's own body, for its own throw.
local selfRoot: BasePart? = nil
local selfHumanoid: Humanoid? = nil
-- Whether the boss to come rises out of the heap, and whether one that did is in the match now (looked for every
-- UP_EVERY seconds).
local isNextRebuilder = false
local isRebuilderUp = false
local upCheckedAt = -math.huge
local UP_EVERY = 0.25
local EnemiesQuery = EnemyWorld:query(Components.Data):cached()

-- ============================== Curves ==============================

local function ease(name: string?, u: number): number
	if name == "Linear" then return u end
	if name == "Out" then return 1 - (1 - u) ^ 3 end
	if name == "In" then return u ^ 3 end
	return if u < 0.5 then 4 * u ^ 3 else 1 - (-2 * u + 2) ^ 3 / 2
end

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: number): Vector3
	local u2, u3 = u * u, u * u * u
	return 0.5 * ((2 * p1) + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (3 * p1 - p0 - 3 * p2 + p3) * u3)
end

-- A keyed number (clock, value[, ease]) at `t`.
local function keyed(keys: { { any } }, t: number): number
	if t <= keys[1][1] then return keys[1][2] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t < b[1] then return a[2] + (b[2] - a[2]) * ease(b[3], (t - a[1]) / (b[1] - a[1])) end
	end

	return keys[#keys][2]
end

-- The shot at clock `t`: (eye, look, field of view, roll), in the keys' own frame and scale, and which shot it is.
local function evalShot(shots: { { BossesCore.TShotKey } }, t: number): (Vector3, Vector3, number, number, number)
	local shot, index = shots[1], 1
	for i, candidate in shots do
		if t >= candidate[1].Time then
			shot, index = candidate, i
		end
	end

	for i = 1, #shot - 1 do
		local a, b = shot[i], shot[i + 1]
		if t < b.Time or i == #shot - 1 then
			local u = ease(b.Ease, math.clamp((t - a.Time) / (b.Time - a.Time), 0, 1))
			local before, after = shot[i - 1] or a, shot[i + 2] or b
			return catmull(before.Eye, a.Eye, b.Eye, after.Eye, u),
				catmull(before.Look, a.Look, b.Look, after.Look, u),
				a.Fov + (b.Fov - a.Fov) * u,
				a.Roll + (b.Roll - a.Roll) * u,
				index
		end
	end

	local only = shot[1]
	return only.Eye, only.Look, only.Fov, only.Roll, index
end

-- ============================== Effects ==============================

local floorUnder = trexFx.FloorUnder

-- A bone's world frame, looked up once (the hunt reads the head every frame).
local function boneFrame(intro: TPlaying, name: string): CFrame?
	-- A spider blade's point (`Tip1_L`) is a spot on its blade's bone, not a bone (spiderLegs.BladePoint).
	local blade, at = spiderLegs.BladePoint(name)
	if blade and at then
		local tarsus = boneFrame(intro, blade)
		local body = EnemiesController.GetModel(intro.InstanceId)
		return if tarsus and body then tarsus * CFrame.new(at * body:GetScale()) else nil
	end
	local found = intro.Bones[name]
	if not found then
		local model = EnemiesController.GetModel(intro.InstanceId)
		local child = if model then model:FindFirstChild(name, true) else nil
		-- A mesh of his may bear its bone's name (The Core's Heart): his bones hang under his first part.
		local main = if model then model.PrimaryPart else nil
		if child and not child:IsA("Bone") and main then child = main:FindFirstChild(name, true) end
		if not child or not child:IsA("Bone") then return nil end
		found = child
		intro.Bones[name] = child
	end
	return found.TransformedWorldCFrame
end

local function bone(intro: TPlaying, name: string): Vector3?
	local frame = boneFrame(intro, name)
	return if frame then frame.Position else nil
end

local function floorAtFoot(intro: TPlaying, side: string): (Vector3?, Vector3, Color3)
	return floorUnder(bone(intro, if side == "l" then "ToeL" else "ToeR") or intro.Stage.Position)
end

local function step(intro: TPlaying, side: string, strength: number)
	local floor, normal, color = floorAtFoot(intro, side)
	if not floor then return end
	trexFx.Footfall(floor, normal, color, strength)
	trexSounds.Play("Step", floor)
end

-- The roar's breath and rings, out of the jaws for as long as the roar lasts on the clock (it rides the slow
-- motion); the ride ends the moment this answers nothing.
local function mouth(intro: TPlaying): () -> (Vector3?, Vector3?)
	return function()
		if playing ~= intro or intro.Clock > Tune.ROAR_UNTIL + intro.Shift then return nil, nil end
		local head, jaw = bone(intro, "Head"), bone(intro, "Jaw")
		if not head or not jaw then return nil, nil end
		local forward = intro.Stage.ZVector
		return jaw + forward * Tune.MOUTH_AHEAD, (forward * 2 + (jaw - head).Unit).Unit
	end
end

-- Dust pulled into the jaws on the crouch before the roar, for `seconds`, off the head's frame now.
local function breathIn(intro: TPlaying, head: CFrame, seconds: number)
	intro.Done.Inhale = true
	local teeth = head:PointToWorldSpace(Tune.TEETH)
	trexSounds.Play("Inhale", teeth)
	local floor, _, color = floorUnder(teeth)
	trexFx.Inhale(function()
		if playing ~= intro then return nil, nil end
		local now = boneFrame(intro, "Head")
		if not now then return nil, nil end
		return now:PointToWorldSpace(Tune.TEETH), now.ZVector
	end, seconds, floor, color)
end

-- The hunt's moments, each thrown once when the clock passes it, off the head's own frame (the neck turns it well off
-- the body's facing).
local function hunt(intro: TPlaying, clock: number)
	local done = intro.Done
	if done.Inhale then return end
	local head = boneFrame(intro, "Head")
	local headWas = intro.HeadAt
	intro.HeadAt = if head then head.Position else nil
	if not head then return end
	local mirror = Vector3.new(-1, 1, 1)

	for i, at in Tune.SNORTS do
		local name = `Snort{i}`
		if done[name] or clock < at then continue end
		done[name] = true
		trexFx.Snort(head:PointToWorldSpace(Tune.NOSTRIL), head.ZVector)
		trexFx.Snort(head:PointToWorldSpace(Tune.NOSTRIL * mirror), head.ZVector)
	end

	-- The sockets ride the head for as long as the glare's keys run.
	if not done.Glare and clock >= Tune.GLARE[1][1] then
		done.Glare = true
		-- One file for the whole glare, its fire following the same keys.
		trexSounds.Play("Glare", head.Position)
		local untilClock = Tune.GLARE[#Tune.GLARE][1]
		trexFx.Glare(function()
			if playing ~= intro or intro.Clock > untilClock then return nil, nil, 0 end
			local now = boneFrame(intro, "Head")
			if not now then return nil, nil, 0 end
			return now:PointToWorldSpace(Tune.EYE),
				now:PointToWorldSpace(Tune.EYE * mirror),
				keyed(Tune.GLARE, intro.Clock)
		end)
	end

	if not done.Glint and clock >= Tune.GLINT then
		done.Glint = true
		trexFx.Glint(head:PointToWorldSpace(Tune.EYE), head:PointToWorldSpace(Tune.EYE * mirror))
	end

	for i, at in Tune.CLICKS do
		local name = `Click{i}`
		if done[name] or clock < at then continue end
		done[name] = true
		trexFx.Click(head:PointToWorldSpace(Tune.TEETH), head.ZVector)
	end

	for i, shake in Tune.SHAKES do
		local name = `Shake{i}`
		if done[name] or clock < shake[1] or not headWas then continue end
		done[name] = true
		local neck = {}
		for _, boneName in { "Neck1", "Neck2", "Neck3" } do
			local at = bone(intro, boneName)
			if at then neck[#neck + 1] = at end
		end
		neck[#neck + 1] = head.Position
		trexFx.Shake(neck, head.Position - headWas, shake[2])
	end

	if not done.Inhale and clock >= Tune.INHALE_FROM then
		breathIn(intro, head, Tune.INHALE_UNTIL - Tune.INHALE_FROM)
	end
end

-- The T-Rex's roar and chomp (its Intro's, or its Rebuild's, which plays the Intro's from its coil on), each thrown
-- once when the clock passes it.
local function trexRoar(intro: TPlaying, clock: number)
	local data = intro.Intro
	local done = intro.Done
	local roar, chomp = data.Roar :: number, data.Chomp :: number
	-- In the tutorial his name slams in on the commander's own card's hit (StationController/Scene). A real run's has none:
	-- his bar's arrival is what announces him there (the user's, 2026-12-21).
	if not done.Card and clock >= intro.Style.TitleAt then
		done.Card = true
		if storyRun.IsOn() then SoundsCore.PlayFlatNamed("Station.Intro", "CardHit") end
	end
	if not done.MusicUp and clock >= chomp + Tune.MUSIC_UP_AFTER then
		done.MusicUp = true
		MusicController.Duck(1, Tune.MUSIC_UP_SECONDS)
	end

	-- The roar's and the chomp's voices build before their beats (trexSounds.Lead); the clock runs at real time there.
	if not done.RoarVoice and clock >= roar - trexSounds.Lead("Roar") then
		done.RoarVoice = true
		trexSounds.Play("Roar", bone(intro, "Head") or intro.Stage.Position + UP * Tune.LOOK_HEIGHT)
	end

	if not done.BiteVoice and clock >= chomp - trexSounds.Lead("Bite") then
		done.BiteVoice = true
		trexSounds.Play("Bite", bone(intro, "Jaw") or intro.Stage.Position + UP * Tune.LOOK_HEIGHT)
	end

	if not done.Roar and clock >= roar then
		done.Roar = true
		intro.Jolt = Tune.JOLT_ROAR
		flash(Tune.FLASH_ROAR)
		step(intro, "l", Tune.ROAR_FEET)
		step(intro, "r", Tune.ROAR_FEET)
		local floor, _, color = floorUnder(intro.Stage.Position)
		trexFx.Roar(mouth(intro), Tune.ROAR_RIDE, floor, color, Tune.ROAR_REACH)
	end

	if clock >= Tune.ROAR_FROM + intro.Shift and clock <= Tune.ROAR_UNTIL + intro.Shift then
		intro.Jolt = math.max(intro.Jolt, Tune.JOLT_ROARING)
	end

	-- The maw opens ahead of the bite and snaps shut on it.
	if not done.Maw and clock >= chomp - trexFx.MawOpenSeconds then
		done.Maw = true
		local here = EnemiesController.GetCFrame(intro.InstanceId)
		local base = if here then here.Position else intro.Stage.Position
		local forward = intro.Stage.ZVector
		trexFx.Maw(base + forward * Tune.MAW_AHEAD + UP * Tune.MAW_HEIGHT, forward)
	end

	if not done.Chomp and clock >= chomp then
		done.Chomp = true
		intro.Jolt = math.max(intro.Jolt, Tune.JOLT_CHOMP)
		flash(Tune.FLASH_CHOMP)
		local jaw = bone(intro, "Jaw")
		if jaw then trexFx.Bite(jaw, intro.Stage.ZVector) end
	end
end

-- The T-Rex's beats, each thrown once when the clock passes it.
local function trexBeats(intro: TPlaying, clock: number)
	local data = intro.Intro
	local done = intro.Done
	local stomp = data.Stomp :: number
	local steps: { { Time: number, Side: string } } = data.Steps or {}
	for i, beat in steps do
		local name = `Step{i}`
		if done[name] or clock < beat.Time then continue end
		done[name] = true
		intro.Jolt = math.max(intro.Jolt, Tune.JOLT_STEP)
		step(intro, beat.Side, Tune.STEP_STRENGTH)
	end

	if not done.Hunt and clock >= (data.Hunt :: number) then
		done.Hunt = true
		trexSounds.Play("Hunt", bone(intro, "Head") or intro.Stage.Position + UP * Tune.LOOK_HEIGHT)
	end

	hunt(intro, clock)

	if not done.MusicDown and clock >= stomp - Tune.MUSIC_DOWN_BEFORE then
		done.MusicDown = true
		MusicController.Duck(Tune.MUSIC_DUCK, Tune.MUSIC_DOWN_SECONDS)
	end

	if not done.Stomp and clock >= stomp then
		done.Stomp = true
		intro.Jolt = Tune.JOLT_STOMP
		flash(Tune.FLASH_STOMP)
		local floor, normal, color = floorAtFoot(intro, data.StompSide or "r")
		if floor then
			trexFx.Stomp(floor, normal, color, Tune.STOMP_SIZE)
			trexFx.Wave(floor, Tune.STOMP_REACH, Tune.STOMP_WAVE_SPEED, Tune.STOMP_WAVE)
			trexSounds.Play("Stomp", floor)
		end
	end

	trexRoar(intro, clock)
end

-- Once, the first frame the clock is at `at` or past it.
local function due(intro: TPlaying, name: string, clock: number, at: number): boolean
	if intro.Done[name] or clock < at then return false end
	intro.Done[name] = true
	return true
end

local function spinnerets(intro: TPlaying): Vector3?
	local tail = boneFrame(intro, "Tail")
	return if tail then tail:PointToWorldSpace(intro.Data.Boss and intro.Data.Boss.Spinnerets or Vector3.zero) else nil
end

-- Where its two front blades touch: the nearest pair of points along them, met halfway.
local function bladesMeet(intro: TPlaying): Vector3?
	local fromL, tipL = bone(intro, "Tarsus1_L"), bone(intro, "Tip1_L")
	local fromR, tipR = bone(intro, "Tarsus1_R"), bone(intro, "Tip1_R")
	if not fromL or not tipL or not fromR or not tipR then return nil end
	local best, bestAt = math.huge, nil
	local count = SPIDER.BLADE_SAMPLES
	for i = 0, count do
		local onL = fromL:Lerp(tipL, i / count)
		for j = 0, count do
			local onR = fromR:Lerp(tipR, j / count)
			local gap = (onL - onR).Magnitude
			if gap < best then
				best = gap
				bestAt = onL:Lerp(onR, 0.5)
			end
		end
	end

	return bestAt
end

-- Where its voice comes from: its head, or about there while the rig has no bones to ask.
local function headOf(intro: TPlaying): Vector3
	return bone(intro, "Head") or intro.Stage.Position + UP * Tune.LOOK_HEIGHT
end

-- A raised blade's edge (its root and its tip) until the clip reaches `untilClock`.
local function bladeEdge(intro: TPlaying, leg: string, untilClock: number): () -> (Vector3?, Vector3?)
	return function()
		if playing ~= intro or intro.Clock >= untilClock then return nil, nil end
		return bone(intro, `Tarsus{leg}`), bone(intro, `Tip{leg}`)
	end
end

-- Between its fangs.
local function jaws(intro: TPlaying): Vector3?
	local left, right = bone(intro, "Fang_L"), bone(intro, "Fang_R")
	return if left and right then left:Lerp(right, 0.5) else bone(intro, "Head")
end

-- One foot put down: its tick and its step.
local function footDown(intro: TPlaying, tip: string)
	local floor, normal, color = floorUnder(bone(intro, tip) or intro.Stage.Position)
	if not floor then return end
	spiderFx.Tick(floor, normal, color)
	spiderSounds.Play("Step", floor)
end

-- A pair of its feet touching down.
local function touchDown(intro: TPlaying, pair: number)
	local heard = false
	for _, side in { "L", "R" } do
		local tip = bone(intro, `Tip{pair}_{side}`)
		local floor, normal, color = floorUnder(tip or intro.Stage.Position)
		if not floor then continue end
		spiderFx.Tick(floor, normal, color)
		if not heard then
			heard = true
			spiderSounds.Play("Step", floor)
		end
	end
	intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_TOUCH)
end

-- The Spider Queen's beats, each thrown once when the clock passes it.
local function spiderBeats(intro: TPlaying, clock: number)
	local stage = intro.Stage.Position
	if due(intro, "Thread", clock, 0) then
		spiderSounds.Play("Descend", stage + UP * 20)
		spiderFx.Thread(function()
			if playing ~= intro or intro.Clock >= SPIDER.THREAD_SNAP then return nil, nil end
			local body = spinnerets(intro)
			if not body then return nil, nil end
			return body + UP * SPIDER.SKY, body
		end)
	end

	if due(intro, "Taut", clock, SPIDER.TAUT) then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_TAUT)
		spiderFx.Taut(headOf(intro))
		spiderSounds.Play("Taut", headOf(intro))
	end

	if due(intro, "Snap", clock, SPIDER.THREAD_SNAP) then
		local at = spinnerets(intro)
		if at then
			spiderFx.Snap(at)
			spiderSounds.Play("ThreadSnap", at)
		end
	end

	for pair, at in SPIDER.TOUCH do
		if due(intro, `Touch{pair}`, clock, at) then touchDown(intro, pair) end
	end

	if due(intro, "MusicDown", clock, SPIDER.MUSIC_DOWN) then
		MusicController.Duck(Tune.MUSIC_DUCK, Tune.MUSIC_DOWN_SECONDS)
	end
	if due(intro, "MusicUp", clock, SPIDER.MUSIC_UP) then MusicController.Duck(1, Tune.MUSIC_UP_SECONDS) end

	if due(intro, "Landed", clock, SPIDER.LANDED) then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_LANDED)
		flash(SPIDER.FLASH_LANDED)
		local floor, normal, color = floorUnder(stage)
		if floor then
			spiderFx.Slam(floor, normal, color, SPIDER.LANDING_SIZE)
			spiderSounds.Play("Land", floor)
		end
	end

	if due(intro, "Study", clock, SPIDER.STUDY) then spiderSounds.Play("Study", headOf(intro)) end
	for i, at in SPIDER.LOOK do
		if due(intro, `Look{i}`, clock, at) then spiderSounds.Play("Look", headOf(intro)) end
	end
	if due(intro, "Raise", clock, SPIDER.RAISE) then spiderSounds.Play("Raise", headOf(intro)) end
	-- Steel on steel as the blades cross.
	if due(intro, "Cross", clock, SPIDER.CROSS) then
		local meet = bladesMeet(intro)
		if meet then
			spiderFx.Glint(meet)
			spiderSounds.Play("Cross", meet)
		end
	end

	-- Each draw: its rasp, and sparks thrown down the blade every frame they slide.
	for i, at in SPIDER.SHARPEN do
		if due(intro, `Sharpen{i}`, clock, at) then
			spiderSounds.Play("Sharpen", bladesMeet(intro) or stage + UP * 5)
		end
		if clock >= at and clock <= at + SPIDER.DRAW then
			local meet = bladesMeet(intro)
			local root, tip = bone(intro, "Tarsus1_L"), bone(intro, "Tip1_L")
			if meet and root and tip then spiderFx.Grind(meet, tip - root) end
			intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_DRAW)
		end
	end

	-- The last draw throws both blades apart: each tip catches the light.
	if due(intro, "Parted", clock, SPIDER.SHARPEN[#SPIDER.SHARPEN] + SPIDER.DRAW) then
		spiderSounds.Play("Parted", bladesMeet(intro) or stage + UP * 5)
		for _, side in { "L", "R" } do
			local tip = bone(intro, `Tip1_{side}`)
			if tip then spiderFx.Glint(tip) end
		end
	end

	if due(intro, "Coil", clock, SPIDER.COIL) then spiderSounds.Play("Crouch", headOf(intro)) end
	if due(intro, "Plant", clock, SPIDER.PLANT) then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_PLANT)
		for _, side in { "L", "R" } do
			local floor, normal, color = floorUnder(bone(intro, `Tip1_{side}`) or stage)
			if floor then spiderFx.Stab(floor, normal, color) end
		end
		spiderSounds.Play("BladeHit", headOf(intro))
	end
	for side, at in SPIDER.BRACE do
		if due(intro, `Brace{side}`, clock, at) then footDown(intro, `Tip3_{side}`) end
	end

	if due(intro, "Rear", clock, SPIDER.REAR) then
		spiderSounds.Play("Rear", headOf(intro))
		local floor, normal, color = floorUnder(stage)
		if floor then spiderFx.Kick(floor, normal, color) end
		-- Four blades flung at the sky, each leaving its slash.
		for _, leg in SPIDER.RAISED do
			spiderFx.Swing(bladeEdge(intro, leg, SPIDER.REARED), SPIDER.RIDE_SECONDS, 1)
		end
	end
	-- Its voice builds before its beat (spiderSounds.Lead); the clock runs at real time there.
	if due(intro, "ScreechVoice", clock, SPIDER.SCREECH - spiderSounds.Lead("Screech")) then
		spiderSounds.Play("Screech", headOf(intro))
	end
	if due(intro, "Screech", clock, SPIDER.SCREECH) then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_SCREECH)
		flash(SPIDER.FLASH_SCREECH)
		-- Its core flushes, every raised blade catches the light, and its voice pours out of its jaws.
		local core = bone(intro, "Abdomen")
		if core then spiderFx.Flare(core) end
		for _, leg in SPIDER.RAISED do
			local tip = bone(intro, `Tip{leg}`)
			if tip then spiderFx.Glint(tip) end
		end
		spiderFx.Screech(function()
			if playing ~= intro or intro.Clock >= SPIDER.SCREECH_END then return nil, nil end
			local at, thorax, head = jaws(intro), bone(intro, "Thorax"), bone(intro, "Head")
			if not at or not thorax or not head then return nil, nil end
			-- The way its body is turned (it sweeps the screech across the players), down at the floor they stand on.
			local ahead = (head - thorax) * FLAT
			if ahead.Magnitude < 1e-3 then return nil, nil end
			return at, (ahead.Unit - UP * SPIDER.SCREECH_DOWN).Unit
		end, SPIDER.RIDE_SECONDS)
	end
	for i, at in SPIDER.PULSE do
		if due(intro, `Pulse{i}`, clock, at) then
			local core = bone(intro, "Abdomen")
			if core then spiderFx.Flare(core) end
		end
	end
	if clock >= SPIDER.SCREECH and clock <= SPIDER.SCREECH_END then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_SCREECHING)
	end

	-- All four come down: each leaves its slash in the air, and the floor takes them at once.
	-- The whoosh builds into the slam (spiderSounds.Lead); the clock runs at real time there.
	if due(intro, "ChopVoice", clock, SPIDER.SLAM - spiderSounds.Lead("Whoosh")) then
		spiderSounds.Play("Whoosh", headOf(intro))
	end
	if due(intro, "Chop", clock, SPIDER.SCREECH_END) then
		for _, leg in SPIDER.RAISED do
			spiderFx.Swing(bladeEdge(intro, leg, SPIDER.SLAM), SPIDER.SLAM - SPIDER.SCREECH_END, 1)
		end
	end
	if due(intro, "Slam", clock, SPIDER.SLAM) then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_SLAM)
		flash(SPIDER.FLASH_SLAM)
		local feet = {}
		for _, leg in SPIDER.RAISED do
			local tip = bone(intro, `Tip{leg}`)
			if tip then feet[#feet + 1] = tip end
		end
		local left, right = bone(intro, "Tip1_L"), bone(intro, "Tip1_R")
		local floor, normal, color = floorUnder(if left and right then left:Lerp(right, 0.5) else stage)
		if floor then
			spiderFx.Slam(floor, normal, color, SPIDER.SLAM_SIZE, feet)
			spiderSounds.Play("Land", floor)
			spiderSounds.Play("BladeHit", floor)
		end
	end
	if due(intro, "JawSnap", clock, SPIDER.SNAP) then
		intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_SNAP)
		flash(SPIDER.FLASH_SNAP)
		local at = jaws(intro)
		if at then
			spiderFx.Click(at, intro.Stage.ZVector)
			spiderSounds.Play("Click", at)
		end
	end

	-- Each stuck blade is wrenched out of the floor and stepped home, then the braced pair.
	for leg, at in SPIDER.FREE do
		if due(intro, `Free{leg}`, clock, at) then
			intro.Jolt = math.max(intro.Jolt, SPIDER.JOLT_WRENCH)
			local floor, normal, color = floorUnder(bone(intro, `Tip{leg}`) or stage)
			if floor then
				spiderFx.Wrench(floor, normal, color)
				spiderSounds.Play("Wrench", floor)
			end
		end
		if due(intro, `Home{leg}`, clock, at + SPIDER.STEP_HOME) then footDown(intro, `Tip{leg}`) end
	end
	for side, at in SPIDER.BRACE_HOME do
		if due(intro, `BraceHome{side}`, clock, at) then footDown(intro, `Tip3_{side}`) end
	end
end

-- ============================== Thrown clear of the heap ==============================

-- Where `player`'s body is as this client sees it.
local function rootOf(player: Player): BasePart?
	local entity = getCharacterEntityFromPlayer(player)
	return if entity then World:get(entity, Components.HumanoidRootPart) else nil
end

-- Everybody waiting to be thrown leaves now: this client's own body flies (stepThrows), everybody's dust is kicked up.
local function launchThrows()
	local now = os.clock()
	for _, throw in throws do
		if throw.LaunchedAt then continue end
		throw.LaunchedAt = now
		local root = rootOf(throw.Player)
		if root then
			local floor, normal, color = floorUnder(root.Position)
			if floor then trexFx.Footfall(floor, normal, color, REBUILD.THROW_DUST) end
		end
		local ownRoot, humanoid = selfRoot, selfHumanoid
		if throw.Player ~= LocalPlayer or not ownRoot or not humanoid then continue end
		throw.From = ownRoot.CFrame
		throw.Feet = ownRoot.Position.Y - getCharacterFeet(ownRoot, humanoid, 0).Y
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

-- The throws in the air: this client's own body carried along its arc (the match is held, so nothing else moves it:
-- its gravity and walk are 0, TimeController), and each one's landing kicked up where it lands.
local function stepThrows(now: number)
	for i = #throws, 1, -1 do
		local throw = throws[i]
		local launchedAt = throw.LaunchedAt
		if not launchedAt then continue end
		local u = math.clamp((now - launchedAt) / REBUILD.THROW_SECONDS, 0, 1)
		local from, root = throw.From, selfRoot
		if from and root and throw.Player == LocalPlayer and root.Parent then
			local to = throw.To + UP * throw.Feet
			local height = REBUILD.THROW_HEIGHT + (to - from.Position).Magnitude * REBUILD.THROW_HEIGHT_SHARE
			local at = from.Position:Lerp(to, u) + UP * (4 * height * u * (1 - u))
			local away = Vector3.new(to.X - from.Position.X, 0, to.Z - from.Position.Z)
			local lean = CFrame.identity
			if away.Magnitude > 1e-3 then
				-- Leant back from where it flies, about the axis across it.
				local across = away.Unit:Cross(UP)
				lean = CFrame.fromAxisAngle(across, math.rad(REBUILD.THROW_LEAN) * math.sin(math.pi * u))
			end
			root.CFrame = CFrame.new(at) * lean * from.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if u < 1 then continue end
		if not throw.HasLanded then
			throw.HasLanded = true
			local floor, normal, color = floorUnder(throw.To + UP)
			if floor then trexFx.Footfall(floor, normal, color, REBUILD.LAND_DUST) end
			local humanoid = selfHumanoid
			if throw.Player == LocalPlayer and humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Landed) end
		end
		table.remove(throws, i)
	end
end

-- ============================== The Rebuild ==============================

-- A piece of the body, or its stage while the rig has no bones to ask.
local function pieceAt(intro: TPlaying, name: string): Vector3
	return bone(intro, name) or intro.Stage.Position
end

-- A beat's jolt on the camera and flash of its chest's light, each at least this big.
local function joltAtLeast(intro: TPlaying, size: number)
	intro.Jolt = math.max(intro.Jolt, size)
end

local function glowAtLeast(intro: TPlaying, size: number)
	intro.Glow = math.max(intro.Glow, size)
end

-- The T-Rex's Rebuild's beats, each thrown once when the clock passes it (REBUILD), then the Intro's roar.
local function rebuildBeats(intro: TPlaying, clock: number)
	if due(intro, "Pulse", clock, REBUILD.PULSE) then
		local chest = pieceAt(intro, "Chest")
		joltAtLeast(intro, REBUILD.JOLT_PULSE)
		flash(REBUILD.FLASH_PULSE)
		glowAtLeast(intro, REBUILD.LIGHT_PULSE)
		trexSounds.Play("RebuildPulse", chest)
		trexFx.Rattle(chest, REBUILD.RATTLE_PULSE)
		local floor = floorUnder(chest)
		if floor then trexFx.Wave(floor, REBUILD.PULSE_REACH, REBUILD.PULSE_WAVE_SPEED, REBUILD.PULSE_WAVE) end
		launchThrows()
		intro.NextStir = REBUILD.STIR
	end
	if due(intro, "Stir", clock, REBUILD.STIR) then trexSounds.Play("RebuildStir", pieceAt(intro, "Chest")) end
	-- The heap trembling: dust shaken off one piece after another, quicker and harder.
	if intro.Done.Pulse and clock >= intro.NextStir and clock < REBUILD.STIR_UNTIL then
		local u = math.clamp((clock - REBUILD.STIR) / (REBUILD.STIR_UNTIL - REBUILD.STIR), 0, 1)
		intro.NextStir = clock + REBUILD.STIR_EVERY[1] + (REBUILD.STIR_EVERY[2] - REBUILD.STIR_EVERY[1]) * u
		local pieces = REBUILD.PIECES
		local floor, normal, color = floorUnder(pieceAt(intro, pieces[math.random(#pieces)]))
		local strength = REBUILD.STIR_STRENGTH[1] + (REBUILD.STIR_STRENGTH[2] - REBUILD.STIR_STRENGTH[1]) * u
		if floor then trexFx.Footfall(floor, normal, color, strength) end
		joltAtLeast(intro, REBUILD.JOLT_STIR * u)
	end

	if due(intro, "Strain", clock, REBUILD.STRAIN) then trexSounds.Play("RebuildFalter", pieceAt(intro, "Chest")) end
	if due(intro, "Falter", clock, REBUILD.FALTER) then
		local chest = pieceAt(intro, "Chest")
		joltAtLeast(intro, REBUILD.JOLT_FALTER)
		trexFx.Rattle(chest, REBUILD.RATTLE_FALTER)
		local floor, normal, color = floorUnder(chest)
		if floor then trexFx.Footfall(floor, normal, color, REBUILD.DUST_FALTER) end
	end
	if due(intro, "Heave", clock, REBUILD.HEAVE) then
		local chest = pieceAt(intro, "Chest")
		joltAtLeast(intro, REBUILD.JOLT_HEAVE)
		glowAtLeast(intro, REBUILD.LIGHT_HEAVE)
		trexSounds.Play("RebuildHeave", chest)
		trexFx.Rattle(chest, REBUILD.RATTLE_HEAVE)
		local floor, normal, color = floorUnder(chest)
		if floor then trexFx.Footfall(floor, normal, color, REBUILD.DUST_HEAVE) end
	end

	for i, clack in REBUILD.CLACKS do
		if not due(intro, `Clack{i}`, clock, clack[2]) then continue end
		local piece = pieceAt(intro, clack[1])
		joltAtLeast(intro, REBUILD.JOLT_CLACK)
		trexSounds.Play("RebuildClack", piece)
		trexFx.Rattle(piece, REBUILD.RATTLE_CLACK)
		if not REBUILD.FEET[clack[1]] then continue end
		local floor, normal, color = floorUnder(piece)
		if floor then trexFx.Footfall(floor, normal, color, REBUILD.DUST_TOE) end
	end

	if due(intro, "Land", clock, REBUILD.LAND) then
		joltAtLeast(intro, REBUILD.JOLT_LAND)
		flash(REBUILD.FLASH_LAND)
		glowAtLeast(intro, REBUILD.LIGHT_LAND)
		local floor, normal, color = floorUnder(pieceAt(intro, "ToeL"):Lerp(pieceAt(intro, "ToeR"), 0.5))
		if floor then
			trexFx.Stomp(floor, normal, color, REBUILD.LAND_SIZE)
			trexFx.Wave(floor, REBUILD.LAND_REACH, REBUILD.LAND_WAVE_SPEED, REBUILD.LAND_WAVE)
			trexSounds.Play("RebuildLand", floor)
		end
	end

	-- The skull dragged over the floor: a scrape under it at each tug, the way it is going.
	local headFrame = boneFrame(intro, "Head")
	local head = if headFrame then headFrame.Position else intro.Stage.Position
	local headWas = intro.HeadAt or head
	if due(intro, "Drag", clock, REBUILD.DRAG) then trexSounds.Play("RebuildDrag", head) end
	for i, tug in REBUILD.TUGS do
		if not due(intro, `Tug{i}`, clock, tug) then continue end
		joltAtLeast(intro, REBUILD.JOLT_TUG)
		local floor, normal, color = floorUnder(head)
		if floor then trexFx.Scrape(floor, normal, color, head - headWas) end
	end
	if due(intro, "Jaw", clock, REBUILD.JAW) then
		local jaw = pieceAt(intro, "Jaw")
		joltAtLeast(intro, REBUILD.JOLT_JAW)
		trexSounds.Play("RebuildJaw", jaw)
		trexFx.Click(jaw, if headFrame then headFrame.ZVector else intro.Stage.ZVector)
	end
	-- Its take swells from the haul up into the crack.
	if due(intro, "Lift", clock, REBUILD.LIFT) then trexSounds.Play("RebuildCrack", head) end
	if due(intro, "Crack", clock, REBUILD.CRACK) then
		joltAtLeast(intro, REBUILD.JOLT_CRACK)
		flash(REBUILD.FLASH_CRACK)
		glowAtLeast(intro, REBUILD.LIGHT_CRACK)
		trexFx.Rattle(head, REBUILD.RATTLE_CRACK)
		if headFrame then
			local mirror = Vector3.new(-1, 1, 1)
			trexFx.Glint(headFrame:PointToWorldSpace(Tune.EYE), headFrame:PointToWorldSpace(Tune.EYE * mirror))
		end
	end
	if due(intro, "Shake", clock, REBUILD.SHAKE) then
		joltAtLeast(intro, REBUILD.JOLT_SHAKE)
		trexSounds.Play("RebuildShake", head)
		trexFx.Rattle(pieceAt(intro, "Chest"), REBUILD.RATTLE_SHAKE)
		local neck = {}
		for _, name in { "Neck1", "Neck2", "Neck3" } do
			local point = bone(intro, name)
			if point then neck[#neck + 1] = point end
		end
		neck[#neck + 1] = head
		trexFx.Shake(neck, head - headWas, 1)
	end

	if headFrame and not intro.Done.Inhale and clock >= REBUILD.INHALE_FROM then
		breathIn(intro, headFrame, REBUILD.INHALE_UNTIL - REBUILD.INHALE_FROM)
	end
	intro.HeadAt = head
	trexRoar(intro, clock)
end

-- A giant's: what the view does at them. What is drawn of them is BossController's Giant.
local function giantBeats(intro: TPlaying, clock: number)
	local own = GIANT_BEATS[intro.Data.AnimationSet] or GIANT_BEATS.CrystalGiant
	for index, beat in own.Jolts do
		if due(intro, `Jolt{index}`, clock, beat[1]) then joltAtLeast(intro, beat[2]) end
	end
	local strain = own.Strain
	if strain and clock >= strain[1] and clock < strain[2] then
		joltAtLeast(intro, Tune.GIANT_STRAIN * (clock - strain[1]) / (strain[2] - strain[1]))
	end
	local from, to = own.Roar[1], own.Roar[2]
	if due(intro, "MusicDown", clock, from - Tune.MUSIC_DOWN_BEFORE) then
		MusicController.Duck(Tune.MUSIC_DUCK, Tune.MUSIC_DOWN_SECONDS)
	end
	if due(intro, "Roar", clock, from) then
		joltAtLeast(intro, Tune.JOLT_ROAR)
		-- In a scene the light of it is the scene's own.
		if not intro.Lens then flash(Tune.FLASH_STOMP) end
	end
	if clock >= from and clock < to then joltAtLeast(intro, Tune.JOLT_ROARING) end
	if due(intro, "MusicUp", clock, to) then MusicController.Duck(1, Tune.MUSIC_UP_SECONDS) end
end

local function beats(intro: TPlaying, clock: number)
	if intro.Data.Boss and intro.Data.Boss.Giant then
		giantBeats(intro, clock)
		return
	end
	if intro.IsRebuild then
		rebuildBeats(intro, clock)
		return
	end
	if intro.Data.AnimationSet == "Spider" then
		spiderBeats(intro, clock)
	else
		trexBeats(intro, clock)
	end
end

-- ============================== The cutscene ==============================

local function finish(intro: TPlaying)
	playing = nil
	EnemiesController.Drive(intro.InstanceId, nil)
	EnemiesController.StopClip(intro.InstanceId, intro.ClipName, 0.25)
	if intro.Lens then
		giantLens.Release(intro.Lens)
		EnemiesController.HideCrowd(false)
	end
	if intro.Light then (intro.Light.Parent :: Instance):Destroy() end
	-- Its idle back on the match's clock, under the black (a restart there is never seen). A skip cut the Intro clip
	-- wherever it was, so it settles too.
	if intro.Done.Settle or intro.SkippedAt then
		EnemiesController.PlayClip(intro.InstanceId, "Idle", { Fade = 0, IsLooped = true })
	end
	intro.Grade:Destroy()
	intro.Focus:Destroy()
	-- Under the black.
	clearView.Release(intro.View, true)
	if intro.Done.MusicDown and not intro.Done.MusicUp then MusicController.Duck(1, Tune.MUSIC_UP_SECONDS) end
	CameraController.Script(nil, intro.Stage.Position + UP * Tune.LOOK_HEIGHT)
	BossIntroController.IsPlaying(false)
	CutsceneController.End()
	-- Back in while the black lifts off the player's own view: with a fade of its own, or, cut, under the black alone.
	UiFade.Cut(false)
	intro.Card.Destroy()
	endedAt = os.clock()
	isOverlayUp(true)
end

local function cameraStep(dt: number): (CFrame, number)
	local intro = playing
	if not intro then return Workspace.CurrentCamera.CFrame, Workspace.CurrentCamera.FieldOfView end
	local elapsed = os.clock() - intro.StartedAt
	local clock, clip, speed = BossesCore.IntroClock(intro.Intro, elapsed)
	intro.Clock = clock

	-- The clip follows the clock: slowed for the roar, then, past the bite, stepping and easing itself into the idle, so
	-- the Idle takes over from the very frame the clip ends on. The match is held, so the idle plays unscaled.
	local track = intro.Track
	-- A scene's own table says how long its clip is; nothing else may cut it.
	local left = (if intro.Lens then intro.Lens.Scene.Seconds else intro.Intro.Length) - clip
	if track and left <= Tune.SETTLE_FADE then
		intro.Track = nil
		intro.Done.Settle = true
		EnemiesController.StopClip(intro.InstanceId, intro.ClipName, Tune.SETTLE_FADE)
		local idle = EnemiesController.PlayClip(
			intro.InstanceId,
			"Idle",
			{ Fade = Tune.SETTLE_FADE, IsLooped = true, IsUnscaled = true }
		)
		if idle then idle.TimePosition = intro.Intro.IdleAt - math.max(left, 0) end
	elseif track then
		if speed ~= intro.Speed then track:AdjustSpeed(speed) end
		if math.abs(track.TimePosition - clip) > 0.06 then track.TimePosition = clip end
	end

	intro.Speed = speed

	-- A skip throws nothing more on its way to black.
	if not intro.SkippedAt then beats(intro, clock) end
	intro.Jolt = math.max(intro.Jolt - dt * Tune.JOLT_DECAY, 0)
	flash(math.max(flash() - dt * Tune.FLASH_FADE, 0))
	bars(math.min(elapsed / Tune.BARS_SECONDS, 1))
	local style = intro.Style
	local data = intro.Intro
	local lens = intro.Lens
	local endsAt = if lens then lens.Scene.Seconds else data.End
	local fade = math.clamp(1 - (endsAt - clock) / Tune.FADE_OUT, 0, 1)
	local skippedAt = intro.SkippedAt
	-- The card goes as the black comes in, or as a skip cuts to it.
	local cardGoesAt = endsAt - Tune.FADE_OUT
	local cardGoing = if skippedAt
		then os.clock() - skippedAt
		elseif clock >= cardGoesAt then clock - cardGoesAt
		else nil
	intro.Card.Step(clock - (if lens then lens.Scene.TitleAt else style.TitleAt), cardGoing)
	if skippedAt then fade = math.max(fade, math.clamp((os.clock() - skippedAt) / Tune.SKIP_FADE, 0, 1)) end
	-- A rebuild opens out of the black its swap was made under.
	if intro.IsRebuild then fade = math.max(fade, 1 - math.clamp((os.clock() - intro.BegunAt) / REBUILD.OPEN, 0, 1)) end
	black(fade)
	if (clock >= endsAt or fade >= 1) and not intro.IsEnding then
		intro.IsEnding = true
		task.defer(finish, intro)
	end
	if lens then return giantLens.Step(lens, clock, dt) end

	-- The crystal's light on its chest, flashed on its beats, gone once the Intro's own moves take over.
	local light = intro.Light
	if light then
		local holder = light.Parent :: Attachment
		local chest = bone(intro, "Chest")
		if chest then holder.WorldPosition = chest end
		intro.Glow = math.max(intro.Glow - dt * REBUILD.LIGHT_FADE, 0)
		local out = REBUILD.LIGHT_OUT
		local lit = 1 - math.clamp((clock - out[1]) / (out[2] - out[1]), 0, 1)
		local brightness = math.round(math.min(REBUILD.LIGHT_REST + intro.Glow, REBUILD.LIGHT_MOST) * lit * 100) / 100
		if lit <= 0 then
			intro.Light = nil
			holder:Destroy()
		elseif brightness ~= intro.LightWritten then
			intro.LightWritten = brightness
			light.Brightness = brightness
		end
	end

	-- The grade.
	local grade = intro.Grade
	grade.Saturation = keyed(style.Saturation, clock)
	grade.Contrast = keyed(style.Contrast, clock)
	grade.TintColor =
		style.TintCalm:Lerp(style.TintPeak, math.clamp(1 - math.abs(clock - style.PeakAt) / style.PeakWidth, 0, 1))

	-- The shot, its handheld wander and the jolt of each beat.
	local scale = BossesCore.INTRO_KEY_SCALES[intro.Data.AnimationSet] or 1
	local eye, look, fov, roll, shot = evalShot(intro.Shots, clock)
	local worldLook = intro.Frame:PointToWorldSpace(look * scale)
	-- Before any wall between them, with what else stands in the way of where the shot looks, of its head and under
	-- it faded out of this client's view: across a cut at once, and nothing back before the black.
	local sight = intro.Sight
	local worldEye = clearView.Eye(worldLook, intro.Frame:PointToWorldSpace(eye * scale), sight.FloorY)
	sight.Eye = worldEye
	sight.Subjects[1], sight.Subjects[2] = worldLook, headOf(intro)
	if sight.Reaches[3] then sight.Subjects[3] = worldEye end
	clearView.Step(intro.View, sight, dt, shot ~= intro.Shot)
	intro.Shot = shot
	local wander = keyed(style.Handheld, clock) * Tune.DRIFT_DEGREES
	local n = os.clock()
	local drift = CFrame.Angles(
		math.rad(math.noise(n * 0.7, 1.3) * wander),
		math.rad(math.noise(n * 0.6, 7.1) * wander),
		math.rad(math.noise(n * 0.5, 3.7) * wander / 2)
	)
	local jolt = intro.Jolt * intro.Jolt
	local kick = CFrame.new((math.random() - 0.5) * jolt * 0.5, (math.random() - 0.5) * jolt * 0.5, 0)
		* CFrame.Angles((math.random() - 0.5) * jolt * 0.06, (math.random() - 0.5) * jolt * 0.06, 0)
	intro.Focus.FocusDistance = (worldLook - worldEye).Magnitude

	local cframe = CFrame.lookAt(worldEye, worldLook) * CFrame.Angles(0, 0, math.rad(roll)) * drift * kick
	return cframe, fov + intro.Jolt * Tune.JOLT_FOV
end

-- The letterbox's bars as drawn, each a share of the screen's height (the skip plate rides the bottom one).
local function barShare(): number
	return Tune.BARS * (1 - (1 - bars()) ^ 3)
end

local function styleOf(enemyData: TData.TEnemy, isRebuild: boolean): TStyle
	return if isRebuild then STYLES.TRexRebuild else STYLES[enemyData.AnimationSet] or STYLES.TRex
end

local function newCard(enemyData: TData.TEnemy, style: TStyle): NameCard.TCard
	local kit = enemyData.Boss :: TData.TEnemyBoss
	local card = NameCard.new(style.Card, 7)
	card.Set(kit.Title, kit.Subtitle, style.Glow)
	card.Root.Parent = overlayGui
	return card
end

-- Boss `id`'s card built on a turn of the shut screens' line, for its next entrance. Of the run's next boss it is asked for
-- here; whoever brings another (the tutorial its T-Rex) asks ahead of it.
function BossIntroController.ReadyCard(id: number)
	local boss = ENEMIES[id]
	local kit = if boss then boss.Boss else nil
	if not kit or ready[id] ~= nil then return end
	ready[id] = false
	vide.root(function(destroy)
		local isDue = Kept.Due(function()
			return false
		end)
		vide.effect(function()
			if not isDue() then return end
			task.defer(destroy)
			-- It came before its card's turn.
			if ready[id] ~= false then return end
			ready[id] = newCard(boss, styleOf(boss, kit.Rebuild ~= nil))
		end)
	end)
end

-- The card for an entrance starting now: the one made ready, or one made here.
local function takeCard(enemyData: TData.TEnemy, style: TStyle): NameCard.TCard
	local made = ready[enemyData.Id]
	ready[enemyData.Id] = nil
	return made or newCard(enemyData, style)
end

-- Everybody who has a body, this player first: where they stand, and how a scene puts one out of its lens's way.
local function squadOf(): { giantLens.TBody }
	local bodies = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not character or not root or not root:IsA("BasePart") then continue end
		local body: giantLens.TBody = {
			At = root.Position - UP * Tune.ROOT_HEIGHT,
			Hide = function(isHidden: boolean)
				if isHidden then
					hiddenBodies.Hide(character)
				else
					hiddenBodies.Show(character)
				end
			end,
		}
		table.insert(bodies, if player == LocalPlayer then 1 else #bodies + 1, body)
	end
	return bodies
end

BossIntroController.SquadOf = squadOf

-- `startedAt`: when the server's hold began, as near as this side knows (the event's arrival), so the view is handed
-- back as the match lets go even when the rig was late.
local function begin(instanceId: number, enemyData: TData.TEnemy, stage: CFrame, startedAt: number, isRebuild: boolean)
	local kit = enemyData.Boss :: TData.TEnemyBoss
	local rebuild = if isRebuild then kit.Rebuild else nil
	local shots = if rebuild then BossesCore.REBUILD_SHOTS else BossesCore.INTRO_SHOTS[enemyData.AnimationSet]
	isWaiting(false)
	if not shots then
		launchThrows()
		return
	end

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "BossIntroGrade"
	grade.Parent = Lighting
	local focus = Instance.new("DepthOfFieldEffect")
	focus.Name = "BossIntroFocus"
	focus.InFocusRadius = Tune.FOCUS_RADIUS
	focus.NearIntensity = Tune.NEAR_BLUR
	focus.FarIntensity = Tune.FAR_BLUR
	focus.Parent = Lighting

	local style = styleOf(enemyData, isRebuild)
	local data = rebuild or kit.Intro
	local card = takeCard(enemyData, style)
	local light: PointLight? = nil
	if rebuild then
		-- In the terrain, so it is placed by its WorldPosition alone.
		local attachment = Instance.new("Attachment")
		attachment.Name = "RebuildLight"
		local point = Instance.new("PointLight")
		point.Color = REBUILD.LIGHT_COLOR
		point.Range = REBUILD.LIGHT_RANGE
		point.Brightness = REBUILD.LIGHT_REST
		point.Shadows = false
		point.Parent = attachment
		attachment.Parent = Workspace.Terrain
		light = point
	end
	local intro: TPlaying = {
		InstanceId = instanceId,
		Data = enemyData,
		Intro = data,
		ClipName = if rebuild then "Rebuild" elseif kit.Giant then "Rise" else "Intro",
		IsRebuild = rebuild ~= nil,
		Shift = if rebuild then BossesCore.REBUILD_SHIFT else 0,
		Light = light,
		Glow = 0,
		LightWritten = REBUILD.LIGHT_REST,
		NextStir = math.huge,
		BegunAt = os.clock(),
		Style = style,
		Shots = shots,
		Stage = stage,
		Frame = BossesCore.IntroFrame(stage, data),
		StartedAt = startedAt,
		Track = nil,
		Clock = 0,
		Speed = 1,
		Jolt = 0,
		Done = {},
		Bones = {},
		HeadAt = nil,
		Grade = grade,
		Focus = focus,
		IsEnding = false,
		SkippedAt = nil,
		-- Its own steps break the floor: those slabs are the show.
		View = clearView.new(instanceId, true, false),
		Sight = {
			Eye = Vector3.zero,
			Subjects = {},
			Reaches = if kit.Giant then { 0, kit.UnderRadius, Tune.GIANT_NEAR } else { 0, kit.UnderRadius },
			FloorY = stage.Position.Y,
		},
		Shot = 0,
		Card = card,
		Lens = nil,
	}
	playing = intro
	local scene = BossesCore.SceneOf(data)
	if scene then
		focus.Enabled = false
		-- The wave that is up stands round his pool: out of the picture, as in a story's scene.
		-- With no cut to go on, they go under the floor while the lens leaves the player's own view.
		EnemiesController.HideCrowd(true, scene.Glide, stage.Position)
		intro.Lens = giantLens.New(scene, stage, function(name: string): CFrame?
			return boneFrame(intro, name)
		end, instanceId, squadOf())
	end
	-- The match is held: a body caught falling would hang where it is through every shot. (In a glide they go with the crowd: HideCrowd.)
	if not (scene and scene.Glide) then EnemiesController.ClearCorpses() end
	EnemiesController.Drive(instanceId, function()
		return stage
	end)
	intro.Track = EnemiesController.PlayClip(
		instanceId,
		intro.ClipName,
		{ Fade = 0, IsUnscaled = true, Priority = Enum.AnimationPriority.Action4 }
	)
	if rebuild then
		-- Its first frame is the heap's pose: the body stands in for it, under the black. The music clears room.
		fossilHeap.Hide()
		intro.Done.MusicDown = true
		MusicController.Duck(Tune.MUSIC_DUCK, Tune.MUSIC_DOWN_SECONDS)
	end
	BossIntroController.IsPlaying(true)
	CutsceneController.Begin(barShare)
	-- Every screen's UI fades out as the bars slide in. Below High it goes with the cut to him: the fade puts the whole
	-- HUD in groups in this one frame, 31 ms on a PC and about twelve times that on a phone.
	if GraphicsQualityController.Tier() < GraphicsQualityController.HIGH then
		UiFade.Cut(true)
	else
		UiFade.SetHidden(true)
	end
	CameraController.Script(cameraStep)
end

-- The letterbox, the flashes and the black; each intro's name card is put in it.
local function overlay()
	local function bar(isTop: boolean)
		return create("Frame")({
			Name = if isTop then "Top" else "Bottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = UDim2.fromScale(0, if isTop then 0 else 1),
			Size = function()
				return UDim2.fromScale(1, barShare())
			end,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 8,
		})
	end

	local gui = create("ScreenGui")({
		Name = "BossIntro",
		-- The name card's layers are ordered among their own.
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		-- The bars cross the whole screen, a phone's notch side included.
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 50,
		Enabled = function()
			return BossIntroController.IsPlaying() or isOverlayUp() or isWaiting()
		end,
		bar(true),
		bar(false),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = function()
				return 1 - flash()
			end,
			BorderSizePixel = 0,
			ZIndex = 9,
		}),
		create("Frame")({
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = function()
				return 1 - black()
			end,
			BorderSizePixel = 0,
			ZIndex = 10,
		}),
	})
	overlayGui = gui
	return gui
end

ServerNetworkBosses.Intro.On(
	function(instanceId: number, dataId: number, position: Vector3, yaw: number, isRebuild: boolean)
		local enemyData = ENEMIES[dataId]
		if not enemyData or not enemyData.Boss then return end
		if playing then finish(playing) end
		-- What the client let go of since its fetch, once more: the roar and the bite are seconds away yet.
		warmAssets.Refresh()
		local stage = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
		local rebuilds = isRebuild and enemyData.Boss.Rebuild ~= nil
		if rebuilds then
			-- Black at once: the body comes in standing over the heap until its clip starts.
			black(1)
			isWaiting(true)
		else
			-- It comes with its Intro on it: its rig here a frame before, it stood on its stage in its rest pose.
			EnemiesController.Hide(instanceId, true)
		end

		-- Its rig comes off the renderer's queue within a frame or two of its arrival.
		local waitedFrom = os.clock()
		local connection: RBXScriptConnection
		connection = RunService.PreRender:Connect(frameLabel("BossIntroController1", function()
			local hasRig = EnemiesController.GetModel(instanceId) ~= nil
			if not hasRig and os.clock() - waitedFrom < Tune.RIG_WAIT then return end
			connection:Disconnect()
			EnemiesController.Hide(instanceId, false)
			begin(instanceId, enemyData, stage, waitedFrom, rebuilds)
		end))
	end
)

-- Thrown clear of the heap as it rises: off on the crystal's first beat, or at once with no rebuild on screen here.
ServerNetworkBosses.ThrownClear.On(function(player: Player, to: Vector3)
	throws[#throws + 1] = { Player = player, To = to, LaunchedAt = nil, From = nil, Feet = 0, HasLanded = false }
	-- A rebuild still waiting for its body holds them for its beat too.
	local intro = playing
	if isWaiting() then return end
	if not intro or not intro.IsRebuild or intro.Done.Pulse then launchThrows() end
end)

CutsceneController.OnSkipped:Connect(function()
	local intro = playing
	if not intro or intro.SkippedAt then return end
	intro.SkippedAt = os.clock()
end)

-- The next boss's sounds are fetched a wave or more before it comes, so its intro's first cues land on their beats.
-- The boss is the one HudController's NEXT BOSS strip names.
local function warmNextBoss()
	local boss = nextBoss.Of()
	if boss then BossIntroController.ReadyCard(boss.Id) end
	local id = if boss then boss.Id else 0
	if id == warmedId then return end
	warmedId = id
	isNextRebuilder = boss ~= nil and boss.Boss ~= nil and boss.Boss.Rebuild ~= nil
	if boss then warmAssets.Boss(boss.Id) end
end

-- The fossil heap between bosses: woken as the way to a boss that rises out of it fills, gone while one is up. And
-- whoever it threw, in the air.
local function stepHeap(dt: number)
	local now = os.clock()
	if #throws > 0 then stepThrows(now) end
	if not fossilHeap.IsHere() then return end
	if now - upCheckedAt >= UP_EVERY then
		upCheckedAt = now
		isRebuilderUp = false
		for _, data in EnemiesQuery do
			local kit = (data :: TData.TEnemy).Boss
			if kit and kit.Rebuild then
				isRebuilderUp = true
				break
			end
		end
	end
	local needed = MatchController.BossWayNeeded
	local way = if isNextRebuilder and needed > 0 then MatchController.BossWayKills / needed else 0
	-- After the tutorial nobody lies there: he crawled off, and comes back as the wreck.
	local isAway = not (storyRun.IsOn() or fossilHeap.IsHeld())
	fossilHeap.Step(dt, now, way, isAway or isRebuilderUp or (playing ~= nil and playing.IsRebuild))
end

-- After the hand back: the black lifts off the player's own view and the bars slide away.
local function stepAfter()
	if not isOverlayUp() then return end
	local u = (os.clock() - endedAt) / Tune.FADE_IN
	if u >= 1 then
		black(0)
		bars(0)
		isOverlayUp(false)
		return
	end

	black(1 - u)
	bars(1 - u)
end

BossIntroController.OnStart = function()
	vide.mount(overlay, LocalPlayer:WaitForChild("PlayerGui"))
	RunService.PreRender:Connect(frameLabel("BossIntroController2", stepAfter))
	RunService.PreRender:Connect(frameLabel("FossilHeap", stepHeap))
	MatchController.OnChanged:Connect(warmNextBoss)
	warmNextBoss()
end

BossIntroController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
	selfHumanoid = character.Humanoid
end :: TCharacterEvents.OnCharacterAdded

BossIntroController.OnSelfCharacterRemoving = function()
	selfRoot = nil
	selfHumanoid = nil
end :: TCharacterEvents.OnCharacterRemoving

return Ignis.Register(BossIntroController)
