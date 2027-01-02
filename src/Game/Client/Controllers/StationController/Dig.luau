-- The tutorial's intro, shots 1 and 2 (PlanTutorial.md section 2; the films'
-- Assets/cinematics/intro/src/Shots/Fall.luau and Bravo.luau, ported shot for shot onto the map the run is played on):
-- a quiet evening at the dig, squad Bravo at their posts before the pit, each busy with a thing of their own (AtEase,
-- Commander's poses on bravoSquad's bodies; who each of them is, and so what they do in every beat here, is
-- Bravo.md's), knowing nothing. The meteor shower's own meteor, many times its size, a green shard standing out of its
-- breaks (in the T-Rex's green), comes down out of the sky with the lens on it into the pit by the T-Rex's heap: a wave
-- tears the floor and the field's violet crystals burst up out of the sand as it passes (Grow). The green shard flies
-- out of the crater into his skull and lodges there, beats twice, sinks into the bone, and his stones wake green round
-- a heartbeat (fossilHeap.Wake) as his eyes take his glare. The crystal out past Mira pulses and lets go of a shard
-- into the sand beside it, and a hand comes up where it went in; then every crystal round them pulses and shards rain
-- into the sand, the dead climbing out where each lands, on every side (the server's own crowd, which closes on them,
-- and which their guns drop: TutorialService's dig), the four firing back to back. The ground shakes, the T-Rex bursts
-- out from under his heap, roars over the pit, dives under the sand, and his crack races at them across the open floor
-- until he bursts up before them and roars over them: hard cut, to the station. Bravo's own four crystals grow under
-- the cut (they are taken off screen).
-- A plain module: StationController plays it on the intro's clock before the station's scene, and steps it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local isPosed = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.isPosed)
local AtEase = require(script.Parent.AtEase)
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)
local LastStand = require(script.Parent.LastStand)
local Look = require(script.Parent.Look)
local Shaken = require(script.Parent.Shaken)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local bravoSquad = require(script.Parent.Parent.Parent.Utils.bravoSquad)
local fossilHeap = require(script.Parent.Parent.Parent.Utils.fossilHeap)
local greenShard = require(script.Parent.Parent.Parent.Utils.greenShard)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.Utils.meteorPieces)
local siegeFx = require(script.Parent.Parent.Parent.Utils.siegeFx)
local trexSounds = require(script.Parent.Parent.Parent.Utils.trexSounds)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Dig = {}

local Bodies = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

-- The beats (seconds from the dig's first frame). Shot 1: the evening, the meteor seen (the lens up onto it and down
-- with it), it hits, Mira's rifle knocked out of her hands; in the pit, the green shard out of the crater and into the
-- skull (LAND), its two beats, the second sinking it into the bone, and him awake (WAKE); out past Mira the crystal
-- beats quicker and lets go (HAND_RAISE) and a hand comes up; all of them, the field's crystals beating round them and
-- letting go (RAISE) as the dead climb out, "...Command?". Shot 2 (from SHOT2): round the four firing, the quake, the
-- T-Rex pulling himself together out of his heap (his Rebuild, RISE: the boss's own spawn, cut before its roar), his
-- dive straight from it, his crack at them under the sand, up before them (the four thrown back), and his one roar
-- (ROAR: his Summon's own, from ROAR_CLIP). The lens stays on the four for two seconds after the hit (to CUT_PIT), each
-- thrown and getting up their own way (Shaken): every beat after it is that much later.
local SHOT2 = 14.8
local RISE = SHOT2 + 3.6
-- Into his dive this far into his Rebuild: past its shake, before its breath in for the roar (from 4.9).
local DIVE = RISE + 4.5
local TUNNEL = DIVE + 1.3
local SURFACE = TUNNEL + TutorialCore.DIG_TUNNEL_SECONDS
local T = table.freeze({
	SAY = 0.7,
	SEEN = 2.2,
	LOOK_UP = 2.5,
	HIT = 4,
	-- Mira's rifle out of her hands (just after the blast reaches her).
	DROP = 4.06,
	CUT_PIT = 5.95,
	EJECT = 6.15,
	LAND = 6.9,
	PULSE = 7.45,
	SINK = 8,
	WAKE = 8.8,
	CUT_HAND = 10,
	HAND_RAISE = 10.6,
	CUT_ALL = 12.4,
	RAISE = 12.95,
	FIRE = 13.35,
	SHOT2 = SHOT2,
	CONTACT = SHOT2 + 0.5,
	QUAKE = SHOT2 + 2.6,
	RISE = RISE,
	DIVE = DIVE,
	TUNNEL = TUNNEL,
	SURFACE = SURFACE,
	-- His Summon from just after his DiveRise lands (its Landed marker, 0.85), its jaws open on the roar 0.85 s in
	-- (Assets/models/Bosses/TRex/anim/trex_clips.py's SUMMON_ROAR, the clip's Roar marker: change them together).
	ROAR_CLIP = SURFACE + 0.9,
	ROAR = SURFACE + 0.9 + 0.85,
})
Dig.T = T
Dig.LENGTH = T.ROAR + 1.65

local Tune = table.freeze({
	-- The meteor: the shower's own rock drawn this many times its size, with its fire, coming down this far along its
	-- way, at this many degrees over the floor and this many to the left of the pit seen from behind Bravo (steep
	-- enough to come over the canyon's wall: the cliffs behind the pit stand 120 studs high 75 out), its fire this many
	-- times as thick.
	METEOR = 3.2,
	METEOR_FROM = 380,
	METEOR_ELEVATION = 56,
	METEOR_YAW = 30,
	METEOR_RATE = 2,
	-- Its crater (the warning's radius it is drawn at), and the wave it throws out over the floor (studs, studs a
	-- second: the crystals burst up as it passes, TutorialController/Field's GROW_SPEED); it lands this far from the
	-- heap's middle toward his tail, clear of his skull.
	CRATER = 24,
	WAVE = 90,
	WAVE_SPEED = 80,
	CRATER_OFF = 8,
	-- The green shard: its size (greenShard's scale, 3.5 studs a step), where it rides the meteor's heart (studs up out
	-- of it, at the rock's size: most of it standing out of a break); its flight, a curve that ends running into the
	-- bone along its own length (its last stretch this share of the way back from it), end over end GREEN_TURNS
	-- times slowing to point first by GREEN_ALIGNED of the way, quickening as it falls (its clock to this power); its
	-- streak (a ribbon its own length wide, gone in STREAK_LIFE); on the hit it drives in this share of its length
	-- deeper and springs back, and rocks on its point (radians, at these rates); how far into the top of the skull it
	-- lodges (a share of its length), where that top is (studs over the skull's middle), how steeply it comes down
	-- into it, and the light it leaves in his eyes (a flash, then held).
	GREEN_SIZE = 1.6,
	GREEN_RIDE = 1.5,
	GREEN_BACK = 0.6,
	GREEN_TURNS = 2,
	GREEN_ALIGNED = 0.75,
	GREEN_FALL = 1.25,
	STREAK_LIFE = 0.18,
	PLUNGE = 0.22,
	PLUNGE_DECAY = 9,
	PLUNGE_RATE = 26,
	ROCK_ANGLE = 0.3,
	ROCK_DECAY = 6,
	ROCK_RATE = 34,
	-- Bone chips knocked off the skull where it goes in.
	BONE = Color3.fromRGB(232, 216, 168),
	GREEN_IN = 0.3,
	SKULL_TOP = 1.8,
	GREEN_STEEP = 0.83,
	EYE_FLASH = 0.8,
	EYE_HELD = 0.35,
	-- His stones waking as it goes in (fossilHeap.Wake's level): a beat's swell and how fast it settles, what each
	-- beat leaves lit, what the sinking brings it to, and awake.
	WAKE_SWELL = 0.3,
	WAKE_SETTLE = 4,
	WAKE_BEAT = 0.12,
	WAKE_SUNK = 0.65,
	-- Light running from the shard into the bone on each beat: a glint this often over this long.
	FLOW_EVERY = 0.03,
	FLOW_SECONDS = 0.35,
	-- The T-Rex: his dive under (the boss's own: out of sight DIVE_UNDER after it starts, drawn UNDER_DEPTH down, the
	-- floor heaving at SINK_HEAVES with these sizes); his crack a glowing step every CRACK_STEP studs (jittered
	-- CRACK_JITTER to the sides), the floor shouldered up every BURROW_EVERY step, heard at most every CRACK_HEARD
	-- seconds.
	DIVE_UNDER = 1.35,
	UNDER_DEPTH = 60,
	SINK_HEAVES = table.freeze({ 0.3, 0.7, 1.1 }),
	-- Before he rises, the heap's floor heaves this often.
	HEAP_HEAVE_EVERY = 0.25,
	SINK_SIZES = table.freeze({ 0.6, 0.8, 1 }),
	-- His rig is made, and each clip he comes into sight on put on it, this long before, under the floor (isPosed).
	POSE_LEAD = 0.4,
	-- The heap stays for his rig this long at most.
	POSE_WAIT = 0.3,
	CRACK_STEP = 1.6,
	CRACK_JITTER = 0.8,
	BURROW_EVERY = 2,
	CRACK_HEARD = 0.39,
	-- Each trooper: how far it looks for one of the dead to drop, how wide either side of facing out, and how close its
	-- aim must be to fire (its turn, its stance and what it does between shots are LastStand's).
	SIGHT = 60,
	SIGHT_HALF = math.rad(80),
	ON_TARGET = math.rad(14),
	-- What throws them (Jolt: studs a second off their place and radians a second of lean, away from it, on a spring
	-- of TROOPER_SPRING): the quake under the heap, him landing on his feet, him bursting up beside them, his roar; and
	-- through the roar each takes it their own way (LastStand, for ROAR_HOLD) and holds fire for ROAR_FLINCH.
	TROOPER_SPRING = 6,
	JOLT_QUAKE = table.freeze({ 3, 0.5 }),
	JOLT_LAND = table.freeze({ 2, 0.35 }),
	JOLT_SURFACE = table.freeze({ 16, 2.6 }),
	JOLT_ROAR = table.freeze({ 6, 1.6 }),
	ROAR_HOLD = 1.65,
	ROAR_FLINCH = 0.5,
	-- His Summon slowed from the roar on, so its jaws are still wide and shaking at the hard cut while his voice is at
	-- full (the clip roars 1.1 s after its marker; the voice and the scene's end run 1.65 s past it).
	ROAR_SPEED = 0.6,
	-- A camera's eye is lifted in steps of this, up to this many, until nothing of the map stands close before it
	-- (looked for this far, and never past what the shot is of, less this), eased up and down at this rate within a
	-- shot (never a jump: the lens jumped on the skull's shot once the ray behind the eyes found the floor).
	EYE_LIFT = 3,
	EYE_TRIES = 4,
	EYE_CLEAR = 16,
	EYE_MARGIN = 3,
	EYE_EASE = 5,
	-- A lens that follows something (the meteor, the shard, the crack) turns onto it on a spring this stiff.
	FOLLOW_METEOR = 5.5,
	FOLLOW_SHARD = 7,
	FOLLOW_CRACK = 9,
	-- The lens tips over this far (degrees) as the meteor comes and is level by its hit, and as he bursts up, let go
	-- by his roar (the climb's own roll, StationController/Climb).
	ROLL_METEOR = 5,
	ROLL_BURST = -6,
	-- The crystals raising the dead (Field.Raise): the one by the first hand within this of it, then every one within
	-- this of Bravo's middle (past where the dead come up: TutorialService's DIG_FAR); each beat sent this long after
	-- the crystals let go (Field's RAISE_JITTER), so no shard leaves a crystal before its pulse (each body climbs out
	-- as its shard lands: TutorialService's shardDig).
	HAND_CRYSTAL = 18,
	RAISE_LATE = 0.12,
	RING_CRYSTALS = 70,
	-- How the four breathe (Commander.Breathe: breaths a second, how deep): at ease, holding it as the sky lights, and
	-- hard from the blast on.
	CALM_BREATH = table.freeze({ 0.28, 1 }),
	HELD_BREATH = table.freeze({ 0.18, 0.5 }),
	ALARM_BREATH = table.freeze({ 0.6, 1.7 }),
	-- Each brings their gun up in their own time once the crystals let go (seconds after T.RAISE, by trooper: Kane on
	-- them first, Doc, Mira, and Reyes off the radio after his line), firing once it is up; out of what they were at into
	-- the hold's own stance over READY seconds before (the hold poses from there: nothing jumps).
	READY = 0.42,
	HAND_OVER = table.freeze({ 0.95, 0.3, 0.6, 0.45 }),
	DRAW_SECONDS = 0.45,
	-- The blast throws each of the four away from the crater (studs a second, this much harder the nearer), skidding
	-- to a stop where it leaves them (slowing at this rate: never sprung back onto their post).
	BLAST_SHOVE = 9,
	SHOVE_DRAG = 7,
	-- Her rifle out of her hands: up and away from the crater (studs a second), turning (radians a second), under this
	-- gravity; it lands this far over the floor (its handle's middle), keeps this share of its fall's speed on the first
	-- bounce (and of its run and turn), then slides to a stop at SKID and lies down over SETTLE seconds.
	DROP_UP = 15,
	DROP_OUT = 7,
	DROP_SPIN = 13,
	DROP_GRAVITY = 90,
	DROP_REST = 0.3,
	DROP_BOUNCE = 0.35,
	DROP_SKID = 22,
	DROP_SETTLE = 0.25,
	-- Picked up off the sand its grip stays in the hand that closed on it, and its length swings from how it lay to how
	-- it is held over this long, going a little past (this much of a turn, radians) with its own weight.
	TAKE_SECONDS = 0.62,
	TAKE_PAST = 0.16,
	-- What her hand was off its grip as it closed (within Shaken's CLOSE) is taken up over this long.
	TAKE_CLOSE = 0.12,
	-- Mira through the first hand's shot (seconds after HAND_RAISE, but for HEAR, before it): her eyes on her rifle until
	-- the crystal beats quicker (HEAR) and she lifts them to it; its pulse takes her by surprise, her weight back
	-- (PULSE); the shard gone into the sand, she bends to see (PEER); the hand breaks out and she is back off it on her
	-- heels, a long step (START, this far over this long), the rifle coming up as she goes and at her shoulder (AIM),
	-- and one short step more, her sight on it (SETTLE).
	MIRA = table.freeze({ HEAR = 0.32, PULSE = 0.05, PEER = 0.42, START = 0.95, AIM = 1.17, SETTLE = 1.5 }),
	MIRA_BACK = table.freeze({ 1.9, 0.5 }),
	MIRA_MORE = table.freeze({ 0.55, 0.35 }),
	-- The four in the ring before each is handed to the game's hold, each on their own tell (Bravo.md): the pose they are
	-- found in, what it settles from (two pushes, a channel past Commander's TORSO and its speed), and who they look at
	-- over their shoulder, from and to (seconds after CUT_ALL): Reyes counts the three of them, Kane looks for Doc, Doc
	-- for Kane, Mira down at her rifle. The head is home this long before the hand-over.
	RING = table.freeze({
		{
			Pose = "RadioHold",
			Settle = { 3, 1.8, 5, -1.4 },
			Looks = { { 2, 0.1, 0.4 }, { 4, 0.4, 0.75 }, { 3, 0.75, 1.1 } },
		},
		{ Pose = "KaneWall", Settle = { 4, -1.6, 1, -1.8 }, Looks = { { 4, 0, 0.35 } } },
		{ Pose = "InspectHigh", Settle = { 3, -2, 4, 1.5 }, Looks = { { 3, 0, 0.5 } } },
		{ Pose = "DocPeek", Settle = { 5, 1.6, 3, 1.4 }, Looks = { { 2, 0, 0.5 } } },
	}),
	HEAD_HOME = 0.35,
	-- Each comes out of the pose they were in into the hold's over this long as they are handed to it.
	HAND_OVER_SECONDS = 0.28,
	-- Kane's and Doc's playing hands (fingerHands: for their game alone) in the kit's navy, the fingers their own; taken
	-- off this long after the meteor is seen, the lens up on it and neither hand in its frame.
	GLOVE = Color3.fromRGB(38, 44, 82),
	HANDS_OFF = 0.8,
})
-- Where each of the four stands before anything happens and what they are at is AtEase's; each one's own way of taking
-- the blast is Shaken's.
local POSTS = AtEase.POSTS
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- Where the green shard rides the meteor's heart, standing out of a break.
local GREEN_SEAT = CFrame.new(0, Tune.GREEN_RIDE * Tune.METEOR, 0) * CFrame.Angles(0.5, 0, 0.35)
-- His skull as it lies in the heap: the rig's Head bone in the heap's Bone part's frame on his Rebuild clip's first
-- frame, which is the heap's pose (BossesCore.HEAP_ROOT; measured in Studio 2026-12-20: the chest within 0.03 of the
-- heap's). Its eyes are the boss intro's (BossIntroController's EYE), its middle this far along it.
local HEAD_IN_HEAP =
	CFrame.new(-13.4682, -1.631, 23.9911, 0.616, -0.3121, 0.7233, 0.0004, -0.918, -0.3965, 0.7878, 0.2446, -0.5653)
local EYE = Vector3.new(1.7, -0.5, 1.8)
local SKULL_MIDDLE = Vector3.new(0, -1, 4)
-- The same, for the escape's last look at his heap where he fell (Escape).
Dig.SKULL = table.freeze({ Head = HEAD_IN_HEAP, Eye = EYE, Middle = SKULL_MIDDLE })
-- His Rebuild's beats on its clip's seconds, as the boss intro lays them (BossIntroController's REBUILD, from
-- Assets/models/Bosses/TRex/anim/rebuild.py's markers: change them together); the dig stops before its roar (DIVE).
local REBUILD = table.freeze({
	PULSE = 0.15,
	STIR = 0.2,
	STIR_UNTIL = 1.25,
	STIR_EVERY = table.freeze({ 0.2, 0.06 }),
	PIECES = table.freeze({ "Tail3", "Tail2", "Tail1", "Hips", "Chest", "ThighL", "ThighR", "Neck2", "Head" }),
	STRAIN = 0.6,
	FALTER = 1.042,
	HEAVE = 1.3,
	CLACKS = table.freeze({
		{ Bone = "ThighL", At = 1.95 },
		{ Bone = "ThighR", At = 2.03 },
		{ Bone = "ShinL", At = 2.05 },
		{ Bone = "ShinR", At = 2.13 },
		{ Bone = "ToeL", At = 2.25 },
		{ Bone = "ToeR", At = 2.33 },
		{ Bone = "Tail1", At = 2.92 },
		{ Bone = "Neck1", At = 2.98 },
		{ Bone = "Tail2", At = 3.04 },
		{ Bone = "Neck2", At = 3.1 },
		{ Bone = "ArmL", At = 3.1 },
		{ Bone = "Tail3", At = 3.16 },
		{ Bone = "ArmR", At = 3.16 },
		{ Bone = "Neck3", At = 3.22 },
	}),
	FEET = table.freeze({ ToeL = true, ToeR = true }),
	LAND = 2.7,
	DRAG = 2.66,
	TUGS = table.freeze({ 2.66, 2.96, 3.08, 3.2 }),
	JAW = 2.8,
	LIFT = 3.46,
	CRACK = 3.9,
	SHAKE = 4.1,
})
-- Each beat's key in the dig's Done, made once (a key built every frame is a string every frame).
local function keysOf(prefix: string, count: number): { string }
	local keys = table.create(count)
	for i = 1, count do
		keys[i] = `{prefix}{i}`
	end
	return table.freeze(keys)
end
local CLACK_KEYS = keysOf("rebuildClack", #REBUILD.CLACKS)
local TUG_KEYS = keysOf("rebuildTug", #REBUILD.TUGS)
local HEAVE_KEYS = keysOf("heave", #Tune.SINK_HEAVES)
local HAND_OVER_KEYS = keysOf("handOver", #Tune.HAND_OVER)
-- Each guard's beats (stepGuards), named once.
local GUARD_KEYS = table.create(#POSTS)
for i in POSTS do
	GUARD_KEYS[i] = table.freeze({
		Up = `guard{i}up`,
		Hand = `guard{i}hand`,
		Settle = `guard{i}settle`,
		Ready = `guard{i}ready`,
	})
end
-- The boss intro's own Rebuild shots, in his stage's frame (x to his left, y up, z ahead; BossesCore's REBUILD_SHOTS
-- as authored there, before they are turned into the Intro's keys): each from and to on the clip's seconds, its eye,
-- look and field of view at each end, and its ease.
type TStageShot = {
	From: number,
	To: number,
	Eyes: { Vector3 },
	Looks: { Vector3 },
	Fovs: { number },
	Ease: string,
}
local REBUILD_SHOTS: { TStageShot } = table.freeze({
	-- High over his left shoulder, the whole heap: the crystal beats, the heap trembles, the failed lift.
	{
		From = -0.9,
		To = 1.3,
		Eyes = { Vector3.new(22, 18, 30), Vector3.new(19, 15.5, 26) },
		Looks = { Vector3.new(-3, 1.5, 4), Vector3.new(-3, 2.5, 4) },
		Fovs = { 50, 47 },
		Ease = "Linear",
	},
	-- Low at his left as the ribcage is hauled up over the camera, the legs clack on, it drops onto them.
	{
		From = 1.3,
		To = 2.66,
		Eyes = { Vector3.new(17, 3, 2), Vector3.new(15, 3.5, 6) },
		Looks = { Vector3.new(0, 5.5, 1), Vector3.new(0, 6.5, 2) },
		Fovs = { 60, 57 },
		Ease = "Out",
	},
	-- Ahead of him on the floor: the skull dragged across by the forming neck, the jaw snapping on.
	{
		From = 2.66,
		To = 3.46,
		Eyes = { Vector3.new(-5, 4, 31), Vector3.new(-2.5, 4.5, 29) },
		Looks = { Vector3.new(-11, 3, 20), Vector3.new(-2, 6, 14) },
		Fovs = { 55, 52 },
		Ease = "InOut",
	},
	-- Up at the head as it is hauled onto the neck and cracks on, and the shake.
	{
		From = 3.46,
		To = 4.95,
		Eyes = { Vector3.new(3, 6, 34), Vector3.new(2, 6.5, 31) },
		Looks = { Vector3.new(0, 10, 14), Vector3.new(0, 11.5, 14) },
		Fovs = { 50, 44 },
		Ease = "Out",
	},
})

-- What StationController hands it: where Bravo's four make their ring (their crystals' places, on the floor, facing
-- out from their middle), the middle, the first hand's spot (TutorialCore.DigHand), and the hooks for its sounds,
-- lines, picture and beats.
export type TStage = {
	Stands: { CFrame },
	Bravo: Vector3,
	Hand: Vector3,
	Folder: Folder,
	-- Trooper `who` says it on the radio, their face in `mood` (bravoFace's moods).
	Radio: (text: string, hold: number, who: number, mood: string) -> (),
	Hush: () -> (),
	Flash: (strength: number, rate: number?, color: Color3?) -> (),
	Black: (target: number, rate: number?) -> (),
	Beat: (number: number) -> (),
	Grow: (from: Vector3?, isBravo: boolean) -> (),
	Raise: (from: Vector3, reach: number, seconds: number) -> (),
}

-- The T-Rex: his rig, its Animator, his clips as loaded and the one playing, where his walk last was, and his bones
-- by name as found (false: none of that name), so a frame's lookups never search the rig.
type TRex = {
	Model: Model,
	Animator: Animator,
	Tracks: { [string]: AnimationTrack },
	Playing: string?,
	StepAt: number,
	Bones: { [string]: Bone | false },
}

-- A rifle out of its holder's hands: its handle (every other part welded to it), where it is, how it moves and turns,
-- how often it has hit the floor, the floor's height under it, and once it slides, the clock it lies down from, from
-- where and to what.
type TDropped = {
	Handle: BasePart,
	Frame: CFrame,
	Velocity: Vector3,
	Spin: Vector3,
	Bounces: number,
	Floor: number,
	SettleAt: number?,
	SettleFrom: CFrame?,
	Rest: CFrame?,
	IsStill: boolean,
}

-- One of the four at ease (then on guard in the ring until each brings their gun up): the body Commander poses, its
-- post, the blast's shove off the post (and how fast it moves); a rifle held from the hand (Inspect: its weld let go,
-- its handle placed each frame after the pose, Hold off the hand, turned about its length, Axis through Middle, both
-- in the handle's frame) until it drops.
type TGuard = {
	Body: Commander.TBody,
	Model: Model,
	Post: CFrame,
	Shove: Vector3,
	ShoveSpeed: Vector3,
	-- Steps it takes by itself (stepOff): from where, by how much, since when and over how long.
	Walk: { From: Vector3, By: Vector3, At: number, For: number }?,
	Grip: Weld?,
	Handle: BasePart?,
	Hold: CFrame,
	Axis: Vector3,
	Middle: Vector3,
	Dropped: TDropped?,
	-- Its moves from the hit to the hand's cut (Shaken), and once picked up off the sand, how the rifle lay in the
	-- hand's frame and when (placeRifle turns it into the hand).
	Shaken: Shaken.TShaken?,
	-- Its moves until the hit (AtEase).
	AtEase: AtEase.TAtEase,
	TakenFrom: CFrame?,
	TakenAt: number,
	-- Its playing hand while its game is on (Kane's and Doc's left; nil else), and the beat it was last asked for.
	Hand: fingerHands.THand?,
	Fingers: fingerHands.TBeat?,
	-- The joints' frames as it was handed to the game's hold (handOver), let go of over HAND_OVER_SECONDS.
	Left: { CFrame }?,
	-- The trooper its body is (bravoSquad's, its gun and muzzle), and whether it has been handed to the game's hold
	-- (handOver: a trooper of the ring from then on, posed here no more).
	Trooper: bravoSquad.TTrooper,
	IsHanded: boolean,
}

-- The meteor: the shower's rock grown (meteorPieces.GrowRock), its fire, and the green shard riding its heart.
type TMeteor = { Rock: meteorPieces.TRock, Carrier: meteorFx.TCarrier, Green: Model, IsLit: boolean }

export type TDig = {
	Stage: TStage,
	Done: { [string]: boolean },
	Clock: number,
	Shake: number,
	-- The impact frame's grade (grey and hard) and how long it has left.
	Grade: ColorCorrectionEffect,
	Impact: number,
	-- The heap's middle (the pit's, ahead of Bravo with none) and the pit's floor under it, the heap's frame, his
	-- skull, where the meteor lands (on the floor), toward the pit and to its right from Bravo.
	Pit: Vector3,
	PitFloor: Vector3,
	Skull: Vector3,
	Crater: Vector3,
	Ahead: Vector3,
	Side: Vector3,
	-- How far the pit is from Bravo's middle on the floor.
	Reach: number,
	-- The four at ease (until the dead are up), then the four in the ring with their guns up.
	Guards: { TGuard },
	-- The post of the next of them to stand (standGuards).
	NextGuard: number,
	-- What the four react to after the hit (Shaken), refilled each frame.
	Around: Shaken.TAround,
	Troopers: { bravoSquad.TTrooper },
	Facing: { Vector3 },
	Random: Random,
	Meteor: TMeteor?,
	-- Its fire, kept past the landing for the smoke it left in the sky (destroyed with the dig).
	Carrier: meteorFx.TCarrier?,
	Way: Vector3,
	-- The green shard out of the crater: the model, its light, its trail's clock; where it lodges in the skull's flank
	-- (its frame there) and the way into the bone, its length; the beat its light last ran into the bone on.
	Green: Model?,
	GreenLight: PointLight?,
	GreenTrailAt: number,
	-- Its flight's start and bend (the curve ends at Lodged), and its streak.
	GreenFrom: Vector3,
	GreenBend: Vector3,
	GreenTrail: Trail?,
	Lodged: CFrame,
	Into: Vector3,
	GreenLength: number,
	FlowFrom: number,
	FlowAt: number,
	-- His stones' level from the beats (decaying on its own), the dig's clock he woke on, and his eye sockets.
	WakeSwell: number,
	WakeAt: number,
	Eyes: { Vector3 },
	EyeLight: PointLight?,
	Rex: TRex?,
	-- Where his feet are, and whether he is under the sand.
	RexAt: Vector3,
	IsUnder: boolean,
	-- His Rebuild's stage (his feet, facing as the heap lies), and when his Rebuild next shakes dust off a piece and
	-- where his head last was (its drags and shake go the way it moved).
	RexStage: CFrame,
	StirAt: number,
	-- When the heap's floor next heaves before he rises (the dig's clock).
	BurrowAt: number,
	HeadWas: Vector3?,
	-- His crack under the sand: its points on the floor and their length, from, to, how far along it is drawn, its
	-- steps, when last heard, and its head.
	Crack: { Vector3 },
	CrackLength: number,
	CrackFrom: Vector3,
	CrackTo: Vector3,
	CrackDrawn: number,
	CrackSteps: number,
	CrackHeardAt: number,
	CrackHead: Vector3?,
	Enemies: { Vector3 },
	-- The clock the crystals round the ring let go on.
	RaisedAt: number,
	-- What the effects are thinned by distance from (the shot's subject, not a point before the lens).
	Focus: Vector3,
	-- The map alone, for the floor and the cameras: the field's crystals, the scene's own pieces, the heap and every
	-- body seen through.
	Params: RaycastParams,
	-- What the four look at until the hit (AtEase), refilled each frame.
	EaseAround: AtEase.TAround,
	-- Each trooper's yaw and how fast it turns (its spring), by index; its root's place in the ring, how far a jolt has
	-- thrown it off it and its lean away (a turn's axis times its angle), each with its speed.
	Yaw: { [number]: number },
	YawSpeed: { [number]: number },
	Base: { [number]: Vector3 },
	-- The clock each was handed to the game's hold on.
	HandedAt: { [number]: number },
	Shove: { [number]: Vector3 },
	ShoveSpeed: { [number]: Vector3 },
	Tilt: { [number]: Vector3 },
	TiltSpeed: { [number]: Vector3 },
	-- The shot the camera is in (a branch of `camera`), and the eye's lift and the shot it was taken in.
	Shot: number,
	Lift: number,
	LiftShot: number,
	-- Where Mira stood as the first hand's shot cut in: its lens is laid out from there.
	HandFrom: Vector3?,
	-- A following lens: the shot it follows in, where it looks and how fast that turns (a spring).
	LookShot: number,
	LookDir: Vector3?,
	LookSpeed: Vector3,
	-- The shard's shot: where its eye starts (over the pit, the crater and the skull both in it) and ends (on his face).
	ShardEyeFrom: Vector3,
	ShardEyeTo: Vector3,
}

local ease, span = Curve.Ease, Curve.Span

local function outEase(share: number, power: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ power
end

-- A critically damped spring from `x` (moving at `v`) toward `target` over `dt` at stiffness `omega`.
local function spring(x: Vector3, v: Vector3, target: Vector3, omega: number, dt: number): (Vector3, Vector3)
	local decay = math.exp(-omega * dt)
	local off = x - target
	local push = (v + off * omega) * dt
	return target + (off + push) * decay, (v - push * omega) * decay
end

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3 + math.sin(clock * 17.1 + 4) * 0.2
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3 + math.sin(clock * 21.3 + 5) * 0.2
	return CFrame.new(x * 0.4 * magnitude, y * 0.4 * magnitude, 0)
		* CFrame.Angles(y * 0.015 * magnitude, x * 0.015 * magnitude, 0)
end

local function once(dig: TDig, name: string, at: number, t: number): boolean
	if t < at or dig.Done[name] then return false end
	dig.Done[name] = true
	return true
end

local function sound(group: string, name: string)
	SoundsCore.PlayFlatNamed(group, name)
end

-- A point off Bravo's middle: `x` toward the pit, `y` up, `z` to their right as they face it.
local function place(dig: TDig, x: number, y: number, z: number): Vector3
	return dig.Stage.Bravo + dig.Ahead * x + UP * y + dig.Side * z
end

-- ============================== The meteor (the shower's own rock and fire, many times its size)

local function grown(sequence: NumberSequence, scale: number): NumberSequence
	local keys = {}
	for i, key in sequence.Keypoints do
		keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end
	return NumberSequence.new(keys)
end

-- The shower's meteor that carries a crystal, its rock and fire grown to the scene's size (its plates opening on
-- their quickening beat and its heart glowing as in any shower: PlaceRock), the green shard riding its heart.
local function newMeteor(parent: Instance): TMeteor
	local rock = meteorPieces.TakeRock(0, true, parent, "Venom")
	meteorPieces.GrowRock(rock, Tune.METEOR)
	-- Its own fire grown with it, kept by the scene (never freed: its emitters are the scene's size now).
	local carrier = meteorFx.NewCarrier(rock.Color)
	for _, item in carrier.Part:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Size = grown(item.Size, Tune.METEOR)
			item.Speed = NumberRange.new(item.Speed.Min * Tune.METEOR, item.Speed.Max * Tune.METEOR)
			item.Rate *= Tune.METEOR_RATE
			item.ZOffset *= Tune.METEOR
		elseif item:IsA("Attachment") then
			item.Position *= Tune.METEOR
		elseif item:IsA("PointLight") then
			item.Range = 60
			item.Brightness = 0.5
		end
	end
	local green = greenShard.New(Tune.GREEN_SIZE)
	local part = green.PrimaryPart :: BasePart
	part.Anchored = true
	green.Parent = parent
	return { Rock = rock, Carrier = carrier, Green = green, IsLit = false }
end

-- The meteor at `where`, `fallen` seconds into its fall and `share` of it done, tumbling on the dig's clock.
local function placeMeteor(meteor: TMeteor, where: Vector3, clock: number, fallen: number, share: number)
	if not meteor.IsLit then
		meteor.IsLit = true
		meteorFx.Light(meteor.Carrier, true, where)
	end
	meteor.Carrier.Part.CFrame = CFrame.new(where)
	meteorPieces.PlaceRock(meteor.Rock, where, clock, fallen, share)
	local part = meteor.Green.PrimaryPart :: BasePart
	part.CFrame = meteor.Rock.Root.CFrame * GREEN_SEAT
end

local function dropMeteor(meteor: TMeteor)
	meteorFx.Light(meteor.Carrier, false, meteor.Carrier.Part.Position)
	meteorPieces.FreeRock(meteor.Rock)
	meteor.Green:Destroy()
end

-- Where the meteor is `t` seconds in: steadily down its way into the crater (a meteor does not ease).
local function meteorAt(dig: TDig, t: number): Vector3
	local left = math.max((T.HIT - t) / (T.HIT - T.SEEN), 0)
	return dig.Crater + dig.Way * Tune.METEOR_FROM * left
end

-- ============================== The T-Rex (the boss's own rig and clips, a copy of this client's)

local function newRex(parent: Instance): TRex?
	local data = DataCore.Enemies.ById[EEnemiesIds.TRex]
	local source = EnemiesCore.GetModel(data)
	if not source then return nil end
	local model = source:Clone()
	local body = model:FindFirstChildWhichIsA("MeshPart", true)
	if not body then
		model:Destroy()
		return nil
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
		elseif part:IsA("SurfaceAppearance") then
			part.EmissiveStrength = 2.2
		end
	end
	-- His feet are the pivot (the server's position is the feet: his Root bone), turned so the pivot looks where he does:
	-- the mesh's front is its +Z (measured: the Head bone is 12 studs toward +Z of the body).
	local made = model :: Model
	local rootBone = made:FindFirstChild("Root", true)
	local feetAt = if rootBone and rootBone:IsA("Bone")
		then rootBone.WorldPosition
		else (body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)).Position
	made.PrimaryPart = nil
	made.WorldPivot = CFrame.new(feetAt) * body.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	local found = made:FindFirstChildWhichIsA("AnimationController", true)
		or made:FindFirstChildWhichIsA("Humanoid", true)
	local controller: Instance = if found then found else Instance.new("AnimationController")
	controller.Parent = controller.Parent or made
	local animator = controller:FindFirstChildWhichIsA("Animator") or Instance.new("Animator")
	animator.Parent = controller
	made.Parent = parent
	return { Model = made, Animator = animator, Tracks = {}, Playing = nil, StepAt = 0, Bones = {} }
end

local function playRex(rex: TRex, name: string, fade: number, speed: number, isLooped: boolean)
	local track = rex.Tracks[name]
	if not track then
		local clip = EnemiesCore.GetClips(DataCore.Enemies.ById[EEnemiesIds.TRex]).Named[name]
		if not clip then return end
		track = rex.Animator:LoadAnimation(clip)
		rex.Tracks[name] = track
	end
	local playing = rex.Playing
	if playing and playing ~= name and rex.Tracks[playing] then rex.Tracks[playing]:Stop(fade) end
	local shown = track :: AnimationTrack
	shown.Looped = isLooped
	shown:Play(fade, 1, speed)
	rex.Playing = name
	rex.StepAt = 0
end

local function bone(rex: TRex, name: string): CFrame?
	local found = rex.Bones[name]
	if found == nil then
		local child = rex.Model:FindFirstChild(name, true)
		found = if child and child:IsA("Bone") then child else false :: false
		rex.Bones[name] = found :: Bone | false
	end
	if not found then return nil end
	return (found :: Bone).TransformedWorldCFrame
end

-- His roar from `rex`'s jaws, along `toward`, over a floor of `color` at `ground`.
local function roar(rex: TRex, toward: Vector3, ground: Vector3?, color: Color3?)
	trexFx.Roar(function()
		if not rex.Model.Parent then return nil, nil end
		local head, jaw = bone(rex, "Head"), bone(rex, "Jaw")
		if not head or not jaw then return nil, nil end
		return jaw.Position + toward * 5, (toward * 2 + (jaw.Position - head.Position).Unit).Unit
	end, 2, ground, color, 60)
end

-- ============================== The squad

-- Every one of the dead this client draws, where it is (refilled each frame).
local function gatherEnemies(dig: TDig)
	local list = dig.Enemies
	table.clear(list)
	for _, frame in Bodies do
		if frame.Position.X < 1e5 then table.insert(list, frame.Position) end
	end
end

-- Trooper `i`'s mark: the nearest of the dead in sight either side of facing out (nil: none).
local function markOf(dig: TDig, i: number): Vector3?
	local trooper = dig.Troopers[i]
	local from = trooper.Root.Position
	local outWay = dig.Facing[i]
	local best, bestAt = nil, Tune.SIGHT
	for _, enemy in dig.Enemies do
		local away = (enemy - from) * FLAT
		local distance = away.Magnitude
		if distance < 1 or distance > bestAt then continue end
		if math.acos(math.clamp(away.Unit:Dot(outWay), -1, 1)) > Tune.SIGHT_HALF then continue end
		best, bestAt = enemy, distance
	end
	return best
end

-- A frame of trooper `i`: turned toward `mark` (or out), thrown off its place and leant by what jolted it, acting its
-- own way over the hold (LastStand: in the fight, and through his roar, `roared` seconds into it), and firing on its
-- mark once its aim is near.
local function stepTrooper(dig: TDig, i: number, mark: Vector3?, roared: number?, isFiring: boolean, dt: number)
	local trooper = dig.Troopers[i]
	local root = trooper.Root
	local from = dig.Base[i]
	local wanted = dig.Facing[i]
	if mark then
		local away = (mark - from) * FLAT
		if away.Magnitude > 1e-3 then wanted = away.Unit end
	end
	-- Its turn on a critically damped spring (yaw and its speed kept), so a new mark is swung onto, never snapped to.
	local wantedYaw = math.atan2(-wanted.X, -wanted.Z)
	local yaw = dig.Yaw[i]
	if not yaw then
		local facing = root.CFrame.LookVector
		yaw = math.atan2(-facing.X, -facing.Z)
	end
	local off = (wantedYaw - yaw + math.pi) % (2 * math.pi) - math.pi
	local speed = dig.YawSpeed[i] or 0
	local omega = LastStand.Tune.AIM[i]
	local decay = math.exp(-omega * dt)
	local push = (speed - off * omega) * dt
	local left = (-off + push) * decay
	dig.YawSpeed[i] = (speed - push * omega) * decay
	yaw = wantedYaw + left
	dig.Yaw[i] = yaw
	-- Thrown off its place and leant, about its feet, each sprung back.
	local shove, shoveSpeed = spring(dig.Shove[i], dig.ShoveSpeed[i], Vector3.zero, Tune.TROOPER_SPRING, dt)
	local tilt, tiltSpeed = spring(dig.Tilt[i], dig.TiltSpeed[i], Vector3.zero, Tune.TROOPER_SPRING, dt)
	dig.Shove[i], dig.ShoveSpeed[i], dig.Tilt[i], dig.TiltSpeed[i] = shove, shoveSpeed, tilt, tiltSpeed
	local axis = UP:Cross(tilt)
	local leant = if axis.Magnitude > 1e-4 then CFrame.fromAxisAngle(axis.Unit, tilt.Magnitude) else CFrame.identity
	local feet = from - UP * 3 + shove
	root.CFrame = CFrame.new(feet) * leant * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 3, 0)
	-- What they do over the hold (the game's own, BodyPoseController's Stance and Act), each on their own tell.
	local acting = LastStand.Act(
		i,
		dig.Clock - dig.HandedAt[i],
		roared,
		dig.Around.Heads,
		Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	)
	BodyPoseController.Stance(trooper.Model, acting.Chest, acting.Drop, acting.Nod)
	BodyPoseController.Act(trooper.Model, acting.Arm, acting.Look)
	if not acting.CanFire then return end
	if not isFiring or not mark or math.abs(left) > Tune.ON_TARGET or dig.Clock < trooper.NextShot then return end
	trooper.NextShot = dig.Clock + (LastStand.Tune.EVERY[i] or bravoSquad.Every(trooper))
	bravoSquad.Fire(trooper, mark + UP * 2.4, true, dig.Random)
end

-- Each of the four thrown away from `from`: `push` studs a second off its place and `lean` radians a second back.
local function jolt(dig: TDig, from: Vector3, push: number, lean: number)
	for i in dig.Troopers do
		local away = (dig.Base[i] - from) * FLAT
		away = (if away.Magnitude > 1e-3 then away.Unit else -dig.Ahead) * LastStand.Tune.THROWN[i]
		dig.ShoveSpeed[i] += away * push
		dig.TiltSpeed[i] += away * lean
	end
end

-- ============================== The four at ease

-- The floor under `at` through `params` (the map's: it sees through the field, the bodies and the heap), or `at`'s own
-- height over nothing.
local function floorUnder(params: RaycastParams, at: Vector3): Vector3
	local hit = Workspace:Raycast(at + UP * 12, -UP * 40, params)
	return if hit then hit.Position else at
end

local function floorAt(dig: TDig, at: Vector3): Vector3
	return floorUnder(dig.Params, at)
end

-- Trooper `i`'s place in the ring: its root stood on the floor there, facing out.
local function ringFrame(dig: TDig, i: number): CFrame
	local stand = dig.Stage.Stands[i]
	local off = LastStand.Tune.RING[i]
	local floor = floorAt(dig, stand.Position + dig.Ahead * off.Ahead + dig.Side * off.Right)
	local root = floor + UP * 3
	return CFrame.lookAt(root, root + stand.LookVector * FLAT)
end

-- `guard`'s rifle (of `trooper`, as made) let go of its weld and held from the hand instead, so it can be turned in it
-- and knocked out of it: where the weld held it (the hand's grip, R6's RightGrip), and its length (handle to muzzle).
local function holdFromHand(guard: TGuard, trooper: bravoSquad.TTrooper)
	local gun = trooper.Gun
	local handle = if gun then gun:FindFirstChild("Handle") else nil
	local arm = guard.Model:FindFirstChild("Right Arm")
	local grip = if arm then arm:FindFirstChild("RightGrip") else nil
	if not gun or not handle or not handle:IsA("BasePart") or not grip or not grip:IsA("Weld") then return end
	grip.Enabled = false
	handle.Anchored = true
	guard.Grip, guard.Handle = grip, handle
	guard.Hold = CFrame.Angles(-math.pi / 2, 0, 0) * grip.C1:Inverse()
	local muzzle = trooper.Muzzle
	local reach = if muzzle then muzzle.Position else Vector3.new(0, 0, -2)
	guard.Axis = if reach.Magnitude > 1e-3 then reach.Unit else Vector3.zAxis
	guard.Middle = reach / 2
end

-- A frame of `guard`'s playing hand: sprung to the beat its game is on, and off for good at HANDS_OFF.
local function stepHand(guard: TGuard, t: number, dt: number)
	local hand = guard.Hand
	if not hand then return end
	if t >= T.SEEN + Tune.HANDS_OFF then
		fingerHands.Remove(hand)
		Commander.Over(guard.Body, nil)
		guard.Hand = nil
		return
	end
	local beat = guard.AtEase.Fingers
	if beat and beat ~= guard.Fingers then
		-- Found in its first shape, never closing into it.
		fingerHands.Act(hand, beat, guard.Fingers == nil)
		guard.Fingers = beat
	end
	fingerHands.Step(hand, dt)
end

-- The four at their posts, once their bodies are made (bravoSquad.Warm fetches them as the tutorial starts): each a
-- body of Commander's, standing easy, its gun low in its hand or slung.
local function standGuards(dig: TDig)
	local i = dig.NextGuard
	if i > #POSTS or dig.Done.ring or not bravoSquad.IsReady() then return end
	dig.NextGuard += 1
	local stage = dig.Stage
	local posts: { Vector3 } = {}
	for index, each in POSTS do
		posts[index] = floorAt(dig, place(dig, each.X, 0, each.Z)) + UP * 3
	end
	local post = POSTS[i]
	local at = posts[i]
	local frame = CFrame.lookAt(at, at + AtEase.Facing(post, at, posts, stage.Bravo, dig.Ahead))
	local trooper = bravoSquad.New(i, stage.Folder, frame, true)
	if not trooper then return end
	local model = trooper.Model
	for _, item in model:GetDescendants() do
		if item:IsA("Animator") then item:Destroy() end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.PlatformStand = true end
	if not post.HasGun and trooper.Gun then
		for _, part in trooper.Gun:GetDescendants() do
			if part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
		end
	end
	local body = Commander.New(model, nil)
	local pose = (Commander.POSES :: any)[post.Pose]
	Commander.Snap(body, pose)
	Commander.Place(body, frame)
	Commander.Stand(body)
	body.OnStep = function(foot: string, scale: number)
		FootstepsController.StepOn(model, foot, nil, scale)
	end
	local guard: TGuard = {
		Body = body,
		Model = model,
		Post = frame,
		Shove = Vector3.zero,
		ShoveSpeed = Vector3.zero,
		Walk = nil,
		Grip = nil,
		Handle = nil,
		Hold = CFrame.identity,
		Axis = Vector3.zAxis,
		Middle = Vector3.zero,
		Dropped = nil,
		Shaken = nil,
		AtEase = AtEase.New(body, i),
		TakenFrom = nil,
		TakenAt = 0,
		Hand = nil,
		Fingers = nil,
		Left = nil,
		Trooper = trooper,
		IsHanded = false,
	}
	if post.IsTurned then holdFromHand(guard, trooper) end
	if AtEase.IsPlaying(i) then
		local head = model:FindFirstChild("Head")
		local skin = if head and head:IsA("BasePart") then head.Color else Color3.new(1, 1, 1)
		local hand = fingerHands.Wear(model, "Left", { Skin = skin, Glove = Tune.GLOVE })
		guard.Hand = hand
		-- The hand has no wrist: its twist is the arm rolled about its own length.
		Commander.Over(body, function(parts: { CFrame })
			parts[4] *= CFrame.Angles(0, fingerHands.RollOf(hand), 0)
		end)
	end
	Commander.Breathe(body, Tune.CALM_BREATH[1], Tune.CALM_BREATH[2], i * 2.1)
	dig.Guards[i] = guard
end

-- `guard`'s gun in the hand, turned `roll` about its length and `tip` up about the fist (its weld is let go:
-- holdFromHand). After the pose's frame, from the hand it has this frame (HandNow: a part is a frame late).
local function placeRifle(dig: TDig, guard: TGuard, roll: number, tip: number)
	local handle = guard.Handle
	if not handle or guard.Dropped then return end
	local middle = CFrame.new(guard.Middle)
	local hand = Commander.HandNow(guard.Body)
	local held = hand
		* CFrame.Angles(tip, 0, 0)
		* guard.Hold
		* middle
		* CFrame.fromAxisAngle(guard.Axis, roll)
		* middle:Inverse()
	-- Just picked up: turned into the hand about where the hand closed on it (its grip), from how it lay.
	local from = guard.TakenFrom
	if from then
		local since = dig.Clock - guard.TakenAt
		local u = since / Tune.TAKE_SECONDS
		if u >= 1 then
			guard.TakenFrom = nil
		else
			local inHand = hand:ToObjectSpace(held)
			local grip = inHand:Inverse().Position
			local swing = from.Rotation:Inverse() * inHand.Rotation
			local axis, angle = swing:ToAxisAngle()
			-- Slow off the sand (its weight), past the hold by TAKE_PAST and back into it.
			local turned = angle * ease(u) + Tune.TAKE_PAST * math.sin(math.pi * math.clamp(u * 2 - 1, 0, 1)) ^ 2
			held = hand
				* CFrame.new(from:PointToWorldSpace(grip) * (1 - ease(since / Tune.TAKE_CLOSE)))
				* from.Rotation
				* CFrame.fromAxisAngle(axis, turned)
				* CFrame.new(-grip)
		end
	end
	handle.CFrame = held
end

-- `guard`'s rifle picked up off the sand by the hand that closed on it (Shaken): turned into it from how it lies (kept
-- in the hand's frame, so it rises with the hand).
local function takeRifle(dig: TDig, guard: TGuard)
	local handle = guard.Handle
	if not handle or not guard.Dropped then return end
	guard.Dropped = nil
	guard.TakenFrom = Commander.HandNow(guard.Body):ToObjectSpace(handle.CFrame)
	guard.TakenAt = dig.Clock
end

-- `guard`'s rifle knocked out of the hand by the blast: up and away from the crater, turning end over end. Its flight,
-- both bounces and the hand closing on it again are one baked sound (Sounds.md 8, the tutorial): a change to its fall
-- or to T.DROP asks for a new bake.
local function dropRifle(dig: TDig, guard: TGuard)
	local handle = guard.Handle
	if not handle or guard.Dropped then return end
	local at = handle.Position
	local away = (at - dig.Crater) * FLAT
	away = if away.Magnitude > 1e-3 then away.Unit else -dig.Ahead
	local r = dig.Random
	local across = away:Cross(UP) * r:NextNumber(-2.5, 2.5)
	local spin = (handle.CFrame:VectorToWorldSpace(guard.Axis):Cross(UP) + across * 0.1)
	guard.Dropped = {
		Handle = handle,
		Frame = handle.CFrame,
		Velocity = away * Tune.DROP_OUT + across + UP * Tune.DROP_UP,
		Spin = (if spin.Magnitude > 1e-3 then spin.Unit else Vector3.xAxis) * Tune.DROP_SPIN,
		Bounces = 0,
		Floor = floorAt(dig, at).Y + Tune.DROP_REST,
		SettleAt = nil,
		SettleFrom = nil,
		Rest = nil,
		IsStill = false,
	}
	sound("Station.Dig", "RifleFalls")
end

-- How `axis` (the rifle's length in its handle's frame) lies on the floor from `frame`: its length flat the way it
-- points, on its side.
local function lyingOf(frame: CFrame, axis: Vector3, fallback: Vector3): CFrame
	local flat = frame:VectorToWorldSpace(axis) * FLAT
	flat = if flat.Magnitude > 1e-3 then flat.Unit else fallback
	local lying = CFrame.lookAt(Vector3.zero, flat) * CFrame.Angles(0, 0, math.pi / 2)
	return lying * CFrame.lookAt(Vector3.zero, axis):Inverse()
end

-- A frame of the rifle's fall: thrown, turning; a bounce off the sand (heard, a puff of it); then sliding to a stop as
-- it lies down on its side, written no more once still.
local function stepDropped(dig: TDig, guard: TGuard, dropped: TDropped, dt: number)
	if dropped.IsStill then return end
	local frame = dropped.Frame
	local at = frame.Position
	local settleAt = dropped.SettleAt
	if settleAt then
		local run = dropped.Velocity
		local speed = math.max(run.Magnitude - Tune.DROP_SKID * dt, 0)
		run = if run.Magnitude > 1e-3 then run.Unit * speed else Vector3.zero
		dropped.Velocity = run
		local u = ease((dig.Clock - settleAt) / Tune.DROP_SETTLE)
		local turned = (dropped.SettleFrom :: CFrame):Lerp(dropped.Rest :: CFrame, u)
		at = Vector3.new(at.X, dropped.Floor, at.Z) + run * dt
		dropped.Frame = turned.Rotation + at
		dropped.IsStill = u >= 1 and speed == 0
	else
		local velocity = dropped.Velocity - UP * (Tune.DROP_GRAVITY * dt)
		at += velocity * dt
		local spin = dropped.Spin
		local turn = if spin.Magnitude > 1e-3
			then CFrame.fromAxisAngle(spin.Unit, spin.Magnitude * dt)
			else CFrame.identity
		if at.Y <= dropped.Floor and velocity.Y < 0 then
			at = Vector3.new(at.X, dropped.Floor, at.Z)
			dropped.Bounces += 1
			local floor, normal, color = trexFx.FloorUnder(at + UP * 4)
			if floor then trexFx.Footfall(floor, normal, color, 0.12) end
			local bounce = Tune.DROP_BOUNCE
			velocity = Vector3.new(velocity.X * bounce, -velocity.Y * bounce, velocity.Z * bounce)
			dropped.Spin = spin * bounce
			if dropped.Bounces >= 2 then
				-- Down for good: it slides on and lies down.
				dropped.SettleAt = dig.Clock
				dropped.SettleFrom = turn * frame.Rotation
				dropped.Rest = lyingOf(frame, guard.Axis, dig.Ahead)
				velocity *= FLAT
			end
		end
		dropped.Velocity = velocity
		dropped.Frame = (turn * frame.Rotation) + at
	end
	dropped.Handle.CFrame = dropped.Frame
end

-- The blast reaches the four: each thrown away from the crater (harder the nearer).
local function blast(dig: TDig)
	for _, guard in dig.Guards do
		local away = (guard.Post.Position - dig.Crater) * FLAT
		local distance = away.Magnitude
		away = if distance > 1e-3 then away.Unit else -dig.Ahead
		guard.ShoveSpeed += away * (Tune.BLAST_SHOVE * math.clamp(60 / math.max(distance, 1), 0.6, 1.4))
	end
end

-- Where `guard` stands from here: its post moved to where the shove has it (never sprung back: a return is a move of
-- its own).
local function settleShove(guard: TGuard)
	guard.Post = guard.Body.Frame
	guard.Shove, guard.ShoveSpeed = Vector3.zero, Vector3.zero
end

-- `guard` stepping `by` from where it stands over `seconds`, its feet under it (Commander.Stand).
local function stepOff(dig: TDig, guard: TGuard, by: Vector3, seconds: number)
	guard.Walk = { From = guard.Body.Frame.Position, By = by, At = dig.Clock, For = seconds }
end

-- `guard` skidding off its post after a shove until it stops where it is left, placed only while it moves (the feet
-- skid: Place takes no stride from it). A body walking (Shaken's Mira) takes its post from where the shove left it.
local function stepShove(dig: TDig, guard: TGuard, dt: number)
	local walk = guard.Walk
	if walk then
		local u = (dig.Clock - walk.At) / walk.For
		Commander.Place(guard.Body, guard.Body.Frame.Rotation + walk.From + walk.By * ease(u))
		if u >= 1 then
			guard.Walk = nil
			settleShove(guard)
		end
		return
	end
	local speed = guard.ShoveSpeed
	if speed.Magnitude < 1e-3 then return end
	if guard.Body.Path then
		settleShove(guard)
		return
	end
	local slowed = speed * math.exp(-Tune.SHOVE_DRAG * dt)
	guard.Shove += (speed - slowed) / Tune.SHOVE_DRAG
	guard.ShoveSpeed = if slowed.Magnitude < 0.05 then Vector3.zero else slowed
	-- Its turn kept (a guard turns on the spot: Face).
	Commander.Place(guard.Body, guard.Body.Frame.Rotation + guard.Post.Position + guard.Shove)
	if guard.ShoveSpeed == Vector3.zero then settleShove(guard) end
end

-- The four in the ring (formRing) until each brings their gun up: whoever each looks for (Tune.RING), then out over the
-- crystals, a look round as the crystals let go, and the head home just before the hand-over (the hold takes it from
-- R6's rest: nil).
local function ringLook(dig: TDig, i: number, guard: TGuard, t: number): Vector3?
	if t >= T.RAISE + Tune.HAND_OVER[i] - Tune.HEAD_HOME then return nil end
	local since = t - T.CUT_ALL
	for _, look in Tune.RING[i].Looks do
		if since < look[2] or since >= look[3] then continue end
		local handle = guard.Handle
		-- Mira's own name is her rifle.
		if look[1] == i then return if handle then handle.CFrame:PointToWorldSpace(guard.Middle) else nil end
		return dig.Around.Heads[look[1]]
	end
	local post = guard.Post
	local out = post.LookVector
	local sweep = math.sin(dig.Clock * (0.7 + i * 0.13) + i * 2) * (if dig.Clock >= dig.RaisedAt then 0.9 else 0.4)
	return post.Position + (out + post.RightVector * sweep).Unit * 25 + UP * 1.5
end

-- Guard `i` in the ring, a frame: settling as it comes in, and out of its pose into the hold's stance just before it is
-- handed over (the hand-over puts every joint but the shoulders back to R6's rest).
local function stepRing(dig: TDig, i: number, guard: TGuard, t: number)
	local body = guard.Body
	local keys = GUARD_KEYS[i]
	local torso = Commander.CHANNELS.TORSO
	if once(dig, keys.Settle, T.CUT_ALL + 0.04 * i, t) then
		local settle = Tune.RING[i].Settle
		Commander.Kick(body, torso + settle[1], settle[2])
		Commander.Kick(body, torso + settle[3], settle[4])
	end
	if once(dig, keys.Ready, T.RAISE + Tune.HAND_OVER[i] - Tune.READY, t) then
		Commander.Pose(body, Commander.POSES.Ready, 11, 1)
	end
	body.LookPoint = ringLook(dig, i, guard, t)
end

-- What the four react to after the hit this frame: where each of them has their head, and Mira's rifle while it is out
-- of her hands.
local function gatherAround(dig: TDig)
	local around = dig.Around
	around.Rifle, around.Hand = nil, nil
	local evening = dig.EaseAround
	local meteor = dig.Meteor
	evening.Meteor = if meteor then meteor.Carrier.Part.Position else nil
	local mira = dig.Guards[3]
	local handle = if mira then mira.Handle else nil
	evening.Rifle = if handle then handle.CFrame:PointToWorldSpace(mira.Middle) else nil
	if mira then around.Hand = Commander.HandNow(mira.Body).Position end
	for i, guard in dig.Guards do
		around.Heads[i] = guard.Body.Frame.Position + UP * 1.5
		-- Where the hand closes on it: its grip, the hand's place in the handle's frame.
		local dropped = guard.Dropped
		if dropped then around.Rifle = dropped.Frame:PointToWorldSpace(guard.Hold:Inverse().Position) end
	end
end

-- Mira through the first hand's shot (Tune.MIRA): her eyes on the rifle she has just picked up, then on the crystal out
-- past her as it beats quicker; its pulse, and she is back on her heels; down at the sand by it as it stirs, bent to see;
-- and off it as the hand breaks out, a long step, the rifle up at it on the way.
local function stepMiraHand(dig: TDig, guard: TGuard, t: number)
	local body = guard.Body
	local poses = Commander.POSES
	local hand = dig.Stage.Hand
	local beats = Tune.MIRA
	local since = t - T.HAND_RAISE
	local away = (guard.Post.Position - hand) * FLAT
	away = if away.Magnitude > 1e-3 then away.Unit else -guard.Post.LookVector
	if since >= -beats.HEAR and once(dig, "miraHear", 0, t) then Commander.Pose(body, poses.MiraHear, 5.5, 0.9) end
	if since >= beats.PULSE and once(dig, "miraPulse", 0, t) then
		Commander.Kick(body, Commander.CHANNELS.TORSO + 3, 1.3)
		Commander.Kick(body, Commander.CHANNELS.TORSO + 2, 1)
	end
	if since >= beats.PEER and once(dig, "miraPeer", 0, t) then Commander.Pose(body, poses.MiraPeer, 5, 0.95) end
	if since >= beats.START and once(dig, "miraStart", 0, t) then
		Commander.Pose(body, poses.MiraStartle, 10, 0.8)
		stepOff(dig, guard, away * Tune.MIRA_BACK[1], Tune.MIRA_BACK[2])
	end
	if since >= beats.AIM and once(dig, "miraAim", 0, t) then Commander.Pose(body, poses.MiraAim, 8, 0.8) end
	if since >= beats.SETTLE and once(dig, "miraSettle", 0, t) then
		stepOff(dig, guard, away * Tune.MIRA_MORE[1], Tune.MIRA_MORE[2])
	end
	local handle = guard.Handle
	if since < -beats.HEAR and handle then
		body.LookPoint = handle.CFrame:PointToWorldSpace(guard.Middle)
	elseif since < beats.PEER then
		body.LookPoint = hand + UP * 4
	else
		body.LookPoint = hand + UP * (if since >= beats.START then 2 else 0.5)
	end
end

-- The four, a frame: each at a thing of their own until the hit (AtEase), thrown by it each their own way and getting up
-- again (Shaken: Mira's rifle knocked out of her hands and picked up off the sand); under the cut to the hand each on
-- guard their own way, breathing hard (Mira: stepMiraHand); in the ring until each is handed to the game's hold
-- (handOver).
local function stepGuards(dig: TDig, t: number, dt: number)
	local poses = Commander.POSES
	gatherAround(dig)
	for i, guard in dig.Guards do
		if guard.IsHanded then continue end
		local body = guard.Body
		local keys = GUARD_KEYS[i]
		local isMira = i == 3 and guard.Handle ~= nil
		local roll, tip = 0, 0
		if dig.Done.ring then
			stepRing(dig, i, guard, t)
		elseif t < T.HIT then
			-- The air held in as the sky lights, but for the one who has not seen it.
			if i ~= 3 and once(dig, keys.Up, T.LOOK_UP, t) then
				Commander.Breathe(body, Tune.HELD_BREATH[1], Tune.HELD_BREATH[2])
			end
			local each = guard.AtEase
			AtEase.Step(each, t, dig.EaseAround)
			roll, tip = each.Roll, each.Tip
		elseif t < T.CUT_HAND then
			-- Thrown by the hit, each their own way, and up again (Shaken), Mira's rifle knocked out of her hands.
			local shaken = guard.Shaken
			if not shaken then
				local distance = ((guard.Post.Position - dig.Crater) * FLAT).Magnitude
				shaken = Shaken.New(body, i, distance / Tune.WAVE_SPEED)
				guard.Shaken = shaken
				Commander.Breathe(body, Tune.ALARM_BREATH[1], Tune.ALARM_BREATH[2])
			end
			-- Once: picked up, it stays in her hands.
			if isMira and once(dig, "dropRifle", T.DROP, t) then dropRifle(dig, guard) end
			if Shaken.Step(shaken :: Shaken.TShaken, t - T.HIT, dig.Around) then takeRifle(dig, guard) end
		else
			if once(dig, keys.Hand, 0, t) then
				-- Under the cut: each on guard their own way (Reyes back on the radio) where the blast left them, Mira's
				-- rifle in her hands (picked up off the sand), turned to the crystal out past her.
				settleShove(guard)
				Commander.Snap(body, (poses :: any)[POSTS[i].Guard])
				body.LookPoint = dig.Pit + UP * 4
				guard.Dropped, guard.TakenFrom = nil, nil
				local aside = POSTS[i].Aside
				if aside then
					local at = floorAt(dig, place(dig, aside.X, 0, aside.Z)) + UP * 3
					Commander.Place(body, CFrame.lookAt(at, at + dig.Ahead))
					guard.Post = body.Frame
				end
				if isMira then
					local at = guard.Post.Position
					Commander.Place(body, CFrame.lookAt(at, at + ((dig.Stage.Hand - at) * FLAT).Unit))
					guard.Post = body.Frame
					-- Found with her hand going over it for sand.
					Commander.Snap(body, poses.InspectHigh)
					Commander.Pose(body, poses.Inspect, 4, 0.9)
					Commander.Kick(body, Commander.CHANNELS.ARM_L, 1.6)
				end
			end
			if isMira then stepMiraHand(dig, guard, t) end
		end
		stepShove(dig, guard, dt)
		Commander.Step(body, dt)
		stepHand(guard, t, dt)
		placeRifle(dig, guard, roll, tip)
		local dropped = guard.Dropped
		if dropped then stepDropped(dig, guard, dropped, dt) end
	end
end

-- Guard `i` handed to the game's hold, a trooper of the ring from here on: its gun drawn from where its arms are
-- (BodyPoseController.DrawFromHands carries them from the Transforms Commander last wrote), Mira's rifle back on its
-- weld, Reyes's slung one shown. Only the arms are posed on guard (Ready), so the rest has nothing to jump from.
local function handOver(dig: TDig, i: number)
	local guard = dig.Guards[i]
	if not guard or guard.IsHanded then return end
	guard.IsHanded = true
	local handle, grip = guard.Handle, guard.Grip
	if handle and grip then
		guard.Handle = nil
		handle.Anchored = false
		grip.Enabled = true
	end
	local trooper = guard.Trooper
	local gun = trooper.Gun
	if gun then
		for _, part in gun:GetDescendants() do
			if part:IsA("BasePart") then part.LocalTransparencyModifier = 0 end
		end
	end
	-- Every joint but the shoulders (Commander's 3 and 4: the hold poses those itself) let go of from where it is
	-- (stepHandOver).
	local body = guard.Body
	local left = table.create(6)
	for j, joint in body.Joints do
		left[j] = joint.C0 * joint.Transform
	end
	guard.Left = left

	local model = guard.Model
	BodyPoseController.Adopt(model)
	BodyPoseController.Ahead(model, true)
	BodyPoseController.DrawFromHands(model)
	local frame = body.Frame
	trooper.NextShot = dig.Clock + Tune.DRAW_SECONDS
	dig.Troopers[i], dig.HandedAt[i] = trooper, dig.Clock
	dig.Facing[i] = frame.LookVector * FLAT
	dig.Base[i] = frame.Position
	dig.Shove[i], dig.ShoveSpeed[i] = Vector3.zero, Vector3.zero
	dig.Tilt[i], dig.TiltSpeed[i] = Vector3.zero, Vector3.zero
end

-- A trooper just handed to the game's hold, a frame: what was left of their pose eased into the hold's (which writes C0
-- alone), then back to nothing over it.
local function stepHandOver(dig: TDig, i: number)
	local guard = dig.Guards[i]
	local left = if guard then guard.Left else nil
	if not left then return end
	local u = (dig.Clock - dig.HandedAt[i]) / Tune.HAND_OVER_SECONDS
	for j, joint in guard.Body.Joints do
		if j == 3 or j == 4 then continue end
		local held = joint.C0
		joint.Transform = if u >= 1 then CFrame.identity else held:Inverse() * left[j]:Lerp(held, ease(u))
	end
	if u >= 1 then guard.Left = nil end
end

-- The dead are coming: under the cut, the four on guard in their ring, back to back (their crystals' places, facing
-- out), each to be handed to the game's hold in their own time (HAND_OVER); `isAtOnce`, all now (a scene started past
-- it).
local function formRing(dig: TDig, isAtOnce: boolean)
	if not next(dig.Guards) then return end
	if not dig.Done.ring then
		dig.Done.ring = true
		local poses = Commander.POSES
		for i, guard in dig.Guards do
			local frame = ringFrame(dig, i)
			guard.Post, guard.Shove, guard.ShoveSpeed = frame, Vector3.zero, Vector3.zero
			-- Each found on their own tell (Reyes, his gun slung, on the radio until his line is out). Sprung quick enough
			-- that the settling (stepRing) is gone before the first hand-over.
			local pose = (poses :: any)[Tune.RING[i].Pose]
			Commander.Snap(guard.Body, pose)
			Commander.Pose(guard.Body, pose, 6.5, 1)
			Commander.Place(guard.Body, frame)
			Commander.Breathe(guard.Body, Tune.ALARM_BREATH[1], Tune.ALARM_BREATH[2])
		end
	end
	if not isAtOnce then return end
	for i in dig.Guards do
		handOver(dig, i)
	end
end

-- ============================== The dig

local function mapParams(stage: TStage, heap: Model?): RaycastParams
	local params = RaycastParams.new()
	local arena = Workspace:FindFirstChild("Arena")
	local field = if arena then arena:FindFirstChild("TutorialField") else nil
	local skipped: { Instance } = { stage.Folder }
	if field then table.insert(skipped, field) end
	if heap then table.insert(skipped, heap) end
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skipped, player.Character) end
	end
	params.FilterDescendantsInstances = skipped
	params.FilterType = Enum.RaycastFilterType.Exclude
	return params
end

-- The dig played on `stage`: the four at ease, the field under the sand (Field.Bury), the heap's skull found, and
-- where the meteor lands, the shard lodges and the crack runs worked out once.
function Dig.New(stage: TStage): TDig
	local bravo = stage.Bravo
	local heap = BossesCore.FindHeap()
	local heapFrame = if heap then (heap.PrimaryPart :: BasePart).CFrame else nil
	local pit = if heapFrame then heapFrame.Position else bravo + Vector3.new(0, 0, -50)
	local ahead = (pit - bravo) * FLAT
	local reach = ahead.Magnitude
	ahead = if reach > 1e-3 then ahead.Unit else -Vector3.zAxis
	local side = ahead:Cross(UP).Unit
	local params = mapParams(stage, heap)
	local skullFrame = if heapFrame then heapFrame * HEAD_IN_HEAP else CFrame.lookAt(pit + UP * 3, pit + UP * 3 - ahead)
	local skull = skullFrame:PointToWorldSpace(SKULL_MIDDLE)
	-- His skull's way (where his snout points) and across it, flat.
	local face = (skullFrame.ZVector * FLAT).Unit
	local across = (skullFrame.XVector * FLAT).Unit
	local tail = if heapFrame then -(heapFrame.ZVector * FLAT).Unit else ahead
	local crater = floorUnder(params, pit + tail * Tune.CRATER_OFF)
	local pitFloor = floorUnder(params, pit)
	-- The shard comes down into the top of his skull from the crater's side, point first, and lodges there.
	local fromCrater = (skull - crater) * FLAT
	fromCrater = if fromCrater.Magnitude > 1e-3 then fromCrater.Unit else -ahead
	local into = (fromCrater * math.sqrt(1 - Tune.GREEN_STEEP ^ 2) - UP * Tune.GREEN_STEEP).Unit
	local length = Tune.GREEN_SIZE * 3.5
	local surface = skull + UP * Tune.SKULL_TOP
	local lodgedAt = surface - into * (length * (0.5 - Tune.GREEN_IN))
	local lodged = CFrame.fromMatrix(lodgedAt, into:Cross(UP).Unit, -into)
	local flank = if across:Dot(bravo - skull) >= 0 then across else -across
	-- Its shot: over the pit with the crater and the skull both in it, then onto his face.
	local line = (skull - crater) * FLAT
	local lineWay = if line.Magnitude > 1e-3 then line.Unit else side
	local beside = lineWay:Cross(UP)
	local middle = (crater + skull) / 2
	if beside:Dot(bravo - middle) < 0 then beside = -beside end
	-- His Rebuild's stage (where he pulls himself together out of the heap, its first frame the heap's pose:
	-- BossesCore.HeapStage) and his crack from it at them (TutorialCore.DigCrack, as the server tramples it), each point
	-- on the floor.
	local rexStage = if heap then BossesCore.HeapStage(heap) else CFrame.lookAt(pitFloor, pitFloor * 2 - bravo)
	local crack = TutorialCore.DigCrack(rexStage, bravo)
	local crackLength = 0
	for i, point in crack do
		crack[i] = floorUnder(params, point)
		if i > 1 then
			crackLength += ((crack[i] - crack[i - 1]) * FLAT).Magnitude
		end
	end
	-- The shard's flight: out of the crater, on a curve whose last stretch runs into the bone along `into`.
	local greenFrom = crater + UP * 3
	local greenBend = lodgedAt - into * ((lodgedAt - greenFrom).Magnitude * Tune.GREEN_BACK)
	local elevation, yaw = math.rad(Tune.METEOR_ELEVATION), math.rad(Tune.METEOR_YAW)
	-- The four's heads, one list for both of what they react to.
	local heads: { Vector3 } = {}
	local dig: TDig = {
		Stage = stage,
		Done = {},
		Clock = 0,
		Shake = 0,
		Grade = Instance.new("ColorCorrectionEffect"),
		Impact = 0,
		Pit = pit,
		PitFloor = pitFloor,
		Skull = skull,
		Crater = crater,
		Ahead = ahead,
		Side = side,
		Reach = reach,
		Guards = {},
		NextGuard = 1,
		Around = { Crater = crater, Skull = skull, Heads = heads, Rifle = nil },
		Troopers = {},
		Facing = {},
		Random = Random.new(19),
		Meteor = nil,
		Carrier = nil,
		-- Back up the meteor's path: high over the far side of the pit, into the lens's left.
		Way = (
			ahead * (math.cos(elevation) * math.cos(yaw))
			- side * (math.cos(elevation) * math.sin(yaw))
			+ UP * math.sin(elevation)
		).Unit,
		Green = nil,
		GreenLight = nil,
		GreenTrailAt = 0,
		Lodged = lodged,
		Into = into,
		GreenLength = length,
		FlowFrom = -math.huge,
		FlowAt = 0,
		WakeSwell = 0,
		WakeAt = 0,
		Eyes = { skullFrame:PointToWorldSpace(EYE), skullFrame:PointToWorldSpace(EYE * Vector3.new(-1, 1, 1)) },
		EyeLight = nil,
		Rex = nil,
		RexAt = pitFloor,
		IsUnder = false,
		RexStage = rexStage,
		Crack = crack,
		CrackLength = crackLength,
		CrackFrom = crack[1],
		CrackTo = crack[#crack],
		StirAt = 0,
		BurrowAt = 0,
		HeadWas = nil,
		Yaw = {},
		YawSpeed = {},
		Base = {},
		HandedAt = {},
		Shove = {},
		ShoveSpeed = {},
		Tilt = {},
		TiltSpeed = {},
		Shot = 0,
		Lift = 0,
		LiftShot = -1,
		HandFrom = nil,
		GreenFrom = greenFrom,
		GreenBend = greenBend,
		GreenTrail = nil,
		CrackDrawn = 0,
		CrackSteps = 0,
		CrackHeardAt = -math.huge,
		CrackHead = nil,
		Enemies = {},
		RaisedAt = math.huge,
		Focus = bravo,
		Params = params,
		EaseAround = { Heads = heads, Rifle = nil, Meteor = nil, Pit = pit },
		LookShot = 0,
		LookDir = nil,
		LookSpeed = Vector3.zero,
		ShardEyeFrom = middle + beside * 30 - lineWay * 4 + UP * 9,
		ShardEyeTo = skull + (face * 0.75 + flank * 0.7).Unit * 9 + UP * 4.5,
	}
	dig.Grade.Name = "DigImpact"
	dig.Grade.Saturation, dig.Grade.Contrast, dig.Grade.Brightness = -1, 0.9, 0.2
	dig.Grade.Enabled = false
	dig.Grade.Parent = Lighting
	Look.Shot("DigEvening")
	stage.Black(1)
	stage.Black(0, 1.3)
	standGuards(dig)
	return dig
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 1: THE QUIET EVENING (dig 0 to T.SHOT2)
----------------------------------------------------------------------------------------------------------------------
-- The meteor's hit: its own blast, the pit's rock thrown up, the floor torn in a wave out from it with the field's
-- crystals bursting up as it passes (each heard from where it stands: TutorialController/Field), its green crystal's
-- shards and glints flung out (it carried the T-Rex's green: meteorPieces' Venom).
local function hit(dig: TDig)
	local stage = dig.Stage
	local crater = dig.Crater
	-- Its crystal's flare is the shower's violet (LAND_CRYSTAL): this one's is green, below.
	meteorFx.Land(crater, Tune.CRATER, false, 30)
	-- The pit's own dirt thrown up, never sand.
	local ground, normal, color = trexFx.FloorUnder(crater + UP * 6)
	trexFx.Rise(ground or crater, normal, color)
	trexFx.Wave(crater, Tune.WAVE, Tune.WAVE_SPEED, 1.4)
	siegeFx.Wave(crater, Tune.WAVE * 1.3, Tune.WAVE * 1.3 / Tune.WAVE_SPEED, TutorialCore.GREEN, 7, true)
	siegeFx.Wave(crater, Tune.WAVE * 0.7, Tune.WAVE * 0.5 / Tune.WAVE_SPEED, Color3.new(1, 1, 1), 3, true)
	siegeFx.Chips(crater + UP * 3, 26, TutorialCore.GREEN)
	siegeFx.Glints(crater + UP * 5, 18, TutorialCore.GREEN)
	stage.Flash(1, 2.6, Color3.fromRGB(236, 255, 240))
	-- The light goes with it, under the white.
	Look.Shot("DigAsh")
	dig.Grade.Enabled = true
	dig.Impact = 0.08
	dig.Shake = 4.4
	sound("Station.Dig", "MeteorHit")
	stage.Grow(crater, false)
	blast(dig)
end

-- One of the shard's two beats in the bone: its light flares and runs into the skull, his stones swell with it and
-- answer with a beat of their own, his bones knock.
local function beat(dig: TDig, strength: number)
	dig.FlowFrom, dig.FlowAt = dig.Clock, 0
	dig.WakeSwell = math.max(dig.WakeSwell, Tune.WAKE_SWELL * strength)
	trexSounds.Play("RebuildPulse", dig.Skull)
	trexFx.Rattle(dig.Skull, 0.35 * strength)
	local light = dig.GreenLight
	if light then light.Brightness = 0.8 end
	dig.Shake = math.max(dig.Shake, 0.25 * strength)
end

-- The light of a beat running from the shard's outer end `outer` down it into the bone, a glint at a time.
local function flow(dig: TDig, outer: Vector3)
	local since = dig.Clock - dig.FlowFrom
	if since > Tune.FLOW_SECONDS or dig.Clock < dig.FlowAt then return end
	dig.FlowAt = dig.Clock + Tune.FLOW_EVERY
	local inner = dig.Lodged.Position + dig.Into * dig.GreenLength
	siegeFx.Glints(outer:Lerp(inner, since / Tune.FLOW_SECONDS), 1, TutorialCore.GREEN)
end

-- Where the shard is `u` of the way along its flight, and the way it is going (the curve's tangent).
local function greenAt(dig: TDig, u: number): (Vector3, Vector3)
	local from, bend, to = dig.GreenFrom, dig.GreenBend, dig.Lodged.Position
	local point = from * ((1 - u) * (1 - u)) + bend * (2 * (1 - u) * u) + to * (u * u)
	return point, (bend - from) * (2 * (1 - u)) + (to - bend) * (2 * u)
end

-- Its streak: a ribbon across it (facing the lens, so it shows from any side), thick and glowing, white at its head
-- to the shard's green, gone before the shard settles (VFX.md 69).
local function newStreak(part: BasePart): Trail
	local half = Tune.GREEN_SIZE * 1
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(half, 0, 0), Vector3.new(-half, 0, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = Tune.STREAK_LIFE
	trail.MinLength = 0.1
	trail.LightEmission = 1
	trail.Brightness = 2
	local green = TutorialCore.GREEN
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.25, green:Lerp(Color3.new(1, 1, 1), 0.5)),
		ColorSequenceKeypoint.new(0.6, green),
		ColorSequenceKeypoint.new(1, green:Lerp(Color3.new(), 0.5)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.15) })
	trail.Parent = part
	return trail
end

-- The green shard out of the crater (EJECT), its streak behind it: end over end on a curve that ends running into the
-- top of the skull along its own length, slowing its turn to come in point first, quickening as it falls; on the hit
-- (LAND) it drives in deeper and springs back and rocks on its point as the bone takes it. It beats twice, and from
-- the second it is drawn into the bone, slowly and then all at once, gone in it by WAKE. Never scaled once in the
-- world (a MeshPart.Size write rebuilds it): its beats are its light.
local function stepGreen(dig: TDig, t: number, dt: number)
	local stage = dig.Stage
	local lodged = dig.Lodged
	local length = dig.GreenLength
	if once(dig, "eject", T.EJECT, t) then
		-- Its flight and its landing (T.LAND) in one.
		sound("Station.Dig", "GreenShard")
		local green = greenShard.New(Tune.GREEN_SIZE)
		local part = green.PrimaryPart :: BasePart
		part.Anchored = true
		local light = Instance.new("PointLight")
		light.Color = TutorialCore.GREEN
		light.Range = 18
		light.Brightness = 0.8
		light.Shadows = false
		light.Parent = part
		part.CFrame = CFrame.new(dig.GreenFrom)
		dig.GreenTrail = newStreak(part)
		green.Parent = stage.Folder
		dig.Green, dig.GreenLight = green, light
		siegeFx.Glints(dig.Crater + UP * 3, 14, TutorialCore.GREEN)
	end
	local green = dig.Green
	local light = dig.GreenLight
	if not green or not light then return end
	local part = green.PrimaryPart :: BasePart
	if t < T.LAND then
		local u = span(t, T.EJECT, T.LAND) ^ Tune.GREEN_FALL
		local where, going = greenAt(dig, u)
		local way = if going.Magnitude > 1e-3 then going.Unit else dig.Into
		local across = way:Cross(UP)
		across = if across.Magnitude > 1e-3 then across.Unit else lodged.XVector
		-- Its point along the way it goes (the point is its -Y), turned end over end until it comes round to it.
		local turned = 1 - (1 - math.min(u / Tune.GREEN_ALIGNED, 1)) ^ 2
		part.CFrame = CFrame.fromMatrix(where, across, -way)
			* CFrame.Angles(turned * Tune.GREEN_TURNS * 2 * math.pi, 0, 0)
		if dig.Clock >= dig.GreenTrailAt then
			dig.GreenTrailAt = dig.Clock + 0.04
			siegeFx.Glints(where, 2, TutorialCore.GREEN)
		end
		return
	end
	local surface = lodged.Position + dig.Into * (length * (0.5 - Tune.GREEN_IN))
	if once(dig, "land", T.LAND, t) then
		local streak = dig.GreenTrail
		if streak then streak.Enabled = false end
		siegeFx.Glints(surface, 16, TutorialCore.GREEN)
		siegeFx.Chips(surface, 8, Tune.BONE)
		trexFx.Rattle(dig.Skull, 0.7)
		local ground, normal, color = trexFx.FloorUnder(dig.Skull + UP * 6)
		if ground then trexFx.Footfall(ground, normal, color, 0.5) end
		dig.Shake = math.max(dig.Shake, 0.7)
		light.Brightness = 0.8
	end
	if once(dig, "pulse", T.PULSE, t) then beat(dig, 1) end
	if once(dig, "sink", T.SINK, t) then beat(dig, 1.6) end
	flow(dig, lodged.Position - dig.Into * (length * 0.5))
	if t >= T.WAKE then
		green:Destroy()
		dig.Green, dig.GreenLight, dig.GreenTrail = nil, nil, nil
		return
	end
	-- Driven in by the hit and springing back, rocking on where it went in; then drawn in along its length, turning.
	local since = t - T.LAND
	local plunge = Tune.PLUNGE * length * math.exp(-since * Tune.PLUNGE_DECAY) * math.sin(since * Tune.PLUNGE_RATE)
	local rock = Tune.ROCK_ANGLE * math.exp(-since * Tune.ROCK_DECAY) * math.sin(since * Tune.ROCK_RATE)
	local sunk = span(t, T.SINK, T.WAKE) ^ 2.2
	local at = lodged.Position + dig.Into * (length * 0.85 * sunk + plunge)
	-- The point where it enters the bone, in its own frame (its point is its -Y).
	local pivot = CFrame.new(0, -length * (0.5 - Tune.GREEN_IN), 0)
	part.CFrame = CFrame.new(at)
		* CFrame.fromAxisAngle(dig.Into, sunk * 6)
		* lodged.Rotation
		* pivot
		* CFrame.Angles(rock, 0, 0)
		* pivot:Inverse()
	light.Brightness = 0.35 + sunk * 0.5 + (light.Brightness - 0.35 - sunk * 0.5) * math.exp(-dt * 5)
end

-- His stones (fossilHeap.Wake): asleep until the first beat, a swell on each beat that settles back to what it left
-- lit, brighter as the shard sinks, and awake once it is in.
local function stepWake(dig: TDig, t: number, dt: number)
	if t < T.PULSE then return end
	dig.WakeSwell *= math.exp(-dt * Tune.WAKE_SETTLE)
	local lit = Tune.WAKE_BEAT * (if t >= T.SINK then 2 else 1)
		+ (Tune.WAKE_SUNK - 2 * Tune.WAKE_BEAT) * span(t, T.SINK, T.WAKE) ^ 2
	fossilHeap.Wake(if t >= T.WAKE then 1 else math.min(lit + dig.WakeSwell, 1))
end

-- In: his stones flood green and beat, his bones jolt, his eyes take his glare and hold it until he rises.
local function wake(dig: TDig)
	local stage = dig.Stage
	local eyes = dig.Eyes
	dig.WakeAt = dig.Clock
	trexFx.Glint(eyes[1], eyes[2])
	trexFx.Rattle(dig.Skull, 1)
	trexFx.Glare(function()
		if dig.Done.rise or dig.Done.over then return nil, nil, 0 end
		return eyes[1], eyes[2], ease((dig.Clock - dig.WakeAt) / 0.35)
	end)
	stage.Flash(0.35, 5, TutorialCore.GREEN)
	local holder = Instance.new("Part")
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.CFrame = CFrame.new(dig.Skull + UP * 0.6)
	local light = Instance.new("PointLight")
	light.Color = TutorialCore.GREEN
	light.Range = 14
	light.Brightness = Tune.EYE_FLASH
	light.Shadows = false
	light.Parent = holder
	holder.Parent = stage.Folder
	dig.EyeLight = light
	dig.Shake = math.max(dig.Shake, 0.8)
end

-- Their faces through the dig (bravoFace: each one's head and radio portrait), Reyes's lines' own moods aside: at what
-- each is at, the sky as each sees it (Mira never), the blast, the dead, the stand, the roar.
local FACES = table.freeze({
	{ At = 0, Moods = { "Neutral", "Glad", "Neutral", "Worried" } },
	{ At = T.SAY + 0.6, Moods = { "Bored", "Laugh", "Neutral", "Effort" } },
	{ At = T.LOOK_UP, Moods = { "Neutral", "Surprised", "Neutral", "Alarmed" } },
	{ At = T.LOOK_UP + 0.5, Moods = { "Alarmed", "Determined", "Neutral", "Alarmed" } },
	{ At = T.HIT + 0.08, Moods = { "Effort", "Effort", "Scared", "Scared" } },
	{ At = T.HIT + 0.9, Moods = { "Shout", "Determined", "Scared", "Worried" } },
	{ At = T.RAISE, Moods = { "Determined", "Determined", "Surprised", "Alarmed" } },
	{ At = T.CONTACT + 0.15, Moods = { "Shout", "Shout", "Determined", "Determined" } },
	{ At = T.ROAR, Moods = { "Shout", "Shout", "Alarmed", "Effort" } },
})
local FACE_KEYS = keysOf("face", #FACES)

local function stepFaces(dig: TDig, t: number)
	for i, faces in FACES do
		if not once(dig, FACE_KEYS[i], faces.At, t) then continue end
		for who, mood in faces.Moods do
			bravoFace.SetMood(who, mood)
		end
	end
	bravoFace.Step()
end

-- Shot 1's events, on its clock.
local function stepFall(dig: TDig, t: number, dt: number)
	local stage = dig.Stage
	-- The air over the dig, gone by the hit.
	if once(dig, "evening", 0, t) then sound("Station.Dig", "Evening") end
	if once(dig, "say", T.SAY, t) then
		stage.Radio(Translate.Mark("Command, Bravo. All quiet down here."), 2.2, 1, "Bored")
	end
	if once(dig, "seen", T.SEEN, t) then
		local meteor = newMeteor(stage.Folder)
		dig.Meteor, dig.Carrier = meteor, meteor.Carrier
		-- Out of nothing, far off, to its hit (T.HIT).
		sound("Station.Dig", "MeteorComing")
	end
	local meteor = dig.Meteor
	if meteor and t < T.HIT then
		local fallen = t - T.SEEN
		local share = fallen / (T.HIT - T.SEEN)
		placeMeteor(meteor, meteorAt(dig, t), dig.Clock, fallen, share)
		dig.Shake = math.max(dig.Shake, 0.5 * share * share)
	end
	if once(dig, "lookUp", T.LOOK_UP, t) then stage.Hush() end
	if once(dig, "hit", T.HIT, t) then
		if meteor then
			dropMeteor(meteor)
			dig.Meteor = nil
		end
		hit(dig)
	end
	if t >= T.EJECT then stepGreen(dig, t, dt) end
	stepWake(dig, t, dt)
	-- Heard from half a second before: air drawn in, then it catches on T.WAKE.
	if once(dig, "waking", T.WAKE - 0.5, t) then sound("Station.Dig", "EyesWake") end
	if once(dig, "wake", T.WAKE, t) then wake(dig) end
	-- The dead come when the crystals raise them (the user's, 2026-12-20: a pulse, then they climb out): the one out
	-- past Mira beats quicker from the cut to it and lets go, and the first hand comes up beside it, its whole climb in
	-- the shot.
	if once(dig, "handCharge", T.CUT_HAND, t) then
		stage.Raise(stage.Hand, Tune.HAND_CRYSTAL, T.HAND_RAISE - T.CUT_HAND)
	end
	if once(dig, "handBeat", T.HAND_RAISE + Tune.RAISE_LATE, t) then stage.Beat(TutorialCore.EBeats.DigHand) end
	-- Then every crystal round them, on the cut over the four (never in the hand's shot, where one came up before the
	-- lens): the rest climb out as they let go.
	if once(dig, "all", T.CUT_ALL, t) then
		stage.Raise(stage.Bravo, Tune.RING_CRYSTALS, T.RAISE - T.CUT_ALL)
		formRing(dig, false)
	end
	if once(dig, "raised", T.RAISE, t) then dig.RaisedAt = dig.Clock end
	if once(dig, "riseBeat", T.RAISE + Tune.RAISE_LATE, t) then stage.Beat(TutorialCore.EBeats.DigRise) end
	-- Each brings their gun up in their own time.
	for i, after in Tune.HAND_OVER do
		if once(dig, HAND_OVER_KEYS[i], T.RAISE + after, t) then handOver(dig, i) end
	end
	if once(dig, "command", T.RAISE + 0.3, t) then stage.Radio(Translate.Mark("...Command?"), 1.6, 1, "Alarmed") end
end

----------------------------------------------------------------------------------------------------------------------
-- Scene 2: BRAVO'S STAND (T.SHOT2 to Dig.LENGTH)
----------------------------------------------------------------------------------------------------------------------
-- Where his bone `name` is, or his stage's middle while the rig has no such bone.
local function piece(dig: TDig, rex: TRex, name: string): Vector3
	local found = bone(rex, name)
	return if found then found.Position else dig.RexStage.Position
end

-- The floor under `at` as his effects take it: its point, its normal and its colour (the pit's dirt, never sand).
local function ground(at: Vector3): (Vector3?, Vector3, Color3)
	return trexFx.FloorUnder(at + UP * 6)
end

-- His Rebuild out of the heap (RISE): the boss's own spawn, his clip from the heap's pose with its beats as the boss
-- intro lays them (REBUILD): the crystal's beat, the heap trembling, the failed lift, the ribcage hauled up, each
-- piece clacking home, the drop onto his feet, the skull dragged on and the jaw snapping shut, the head cracked on
-- and his eyes lit, the shake. No roar: he dives from it.
local function stepRebuild(dig: TDig, rex: TRex, t: number)
	local stage = dig.Stage
	local c = t - T.RISE
	local chest = piece(dig, rex, "Chest")
	local headFrame = bone(rex, "Head")
	local head = if headFrame then headFrame.Position else chest
	local headWas = dig.HeadWas or head
	if once(dig, "rebuildPulse", T.RISE + REBUILD.PULSE, t) then
		trexSounds.Play("RebuildPulse", chest)
		trexFx.Rattle(chest, 1.2)
		local floor = ground(chest)
		if floor then trexFx.Wave(floor, 34, 45, 0.9) end
		stage.Flash(0.3, 5, TutorialCore.GREEN)
		dig.Shake = math.max(dig.Shake, 0.6)
	end
	if once(dig, "rebuildStir", T.RISE + REBUILD.STIR, t) then trexSounds.Play("RebuildStir", chest) end
	-- The heap trembling: dust shaken off one piece after another, quicker and harder.
	if c >= REBUILD.STIR and c < REBUILD.STIR_UNTIL and dig.Clock >= dig.StirAt then
		local u = (c - REBUILD.STIR) / (REBUILD.STIR_UNTIL - REBUILD.STIR)
		dig.StirAt = dig.Clock + REBUILD.STIR_EVERY[1] + (REBUILD.STIR_EVERY[2] - REBUILD.STIR_EVERY[1]) * u
		local floor, normal, color = ground(piece(dig, rex, REBUILD.PIECES[dig.Random:NextInteger(1, #REBUILD.PIECES)]))
		if floor then trexFx.Footfall(floor, normal, color, 0.2 + 0.3 * u) end
		dig.Shake = math.max(dig.Shake, 0.08 * u)
	end
	if once(dig, "rebuildStrain", T.RISE + REBUILD.STRAIN, t) then trexSounds.Play("RebuildFalter", chest) end
	if once(dig, "rebuildFalter", T.RISE + REBUILD.FALTER, t) then
		trexFx.Rattle(chest, 0.7)
		local floor, normal, color = ground(chest)
		if floor then trexFx.Footfall(floor, normal, color, 1.1) end
		dig.Shake = math.max(dig.Shake, 0.45)
	end
	if once(dig, "rebuildHeave", T.RISE + REBUILD.HEAVE, t) then
		trexSounds.Play("RebuildHeave", chest)
		trexFx.Rattle(chest, 1)
		local floor, normal, color = ground(chest)
		if floor then trexFx.Footfall(floor, normal, color, 1.3) end
		dig.Shake = math.max(dig.Shake, 0.3)
	end
	for i, clack in REBUILD.CLACKS do
		if not once(dig, CLACK_KEYS[i], T.RISE + clack.At, t) then continue end
		local point = piece(dig, rex, clack.Bone)
		trexSounds.Play("RebuildClack", point)
		trexFx.Rattle(point, 0.35)
		dig.Shake = math.max(dig.Shake, 0.15)
		if not REBUILD.FEET[clack.Bone] then continue end
		local floor, normal, color = ground(point)
		if floor then trexFx.Footfall(floor, normal, color, 0.5) end
	end
	if once(dig, "rebuildLand", T.RISE + REBUILD.LAND, t) then
		local floor, normal, color = ground(piece(dig, rex, "ToeL"):Lerp(piece(dig, rex, "ToeR"), 0.5))
		if floor then
			trexFx.Stomp(floor, normal, color, 0.6)
			trexFx.Wave(floor, 30, 50, 0.9)
			trexSounds.Play("RebuildLand", floor)
		end
		jolt(dig, dig.RexStage.Position, Tune.JOLT_LAND[1], Tune.JOLT_LAND[2])
		stage.Flash(0.15, 5, TutorialCore.GREEN)
		dig.Shake = math.max(dig.Shake, 1)
	end
	if once(dig, "rebuildDrag", T.RISE + REBUILD.DRAG, t) then trexSounds.Play("RebuildDrag", head) end
	for i, tug in REBUILD.TUGS do
		if not once(dig, TUG_KEYS[i], T.RISE + tug, t) then continue end
		local floor, normal, color = ground(head)
		if floor then trexFx.Scrape(floor, normal, color, head - headWas) end
		dig.Shake = math.max(dig.Shake, 0.2)
	end
	if once(dig, "rebuildJaw", T.RISE + REBUILD.JAW, t) then
		local jaw = piece(dig, rex, "Jaw")
		trexSounds.Play("RebuildJaw", jaw)
		trexFx.Click(jaw, if headFrame then headFrame.ZVector else dig.RexStage.ZVector)
		dig.Shake = math.max(dig.Shake, 0.25)
	end
	if once(dig, "rebuildLift", T.RISE + REBUILD.LIFT, t) then trexSounds.Play("RebuildCrack", head) end
	if once(dig, "rebuildCrack", T.RISE + REBUILD.CRACK, t) then
		trexFx.Rattle(head, 1.2)
		if headFrame then
			trexFx.Glint(headFrame:PointToWorldSpace(EYE), headFrame:PointToWorldSpace(EYE * Vector3.new(-1, 1, 1)))
		end
		stage.Flash(0.4, 5, TutorialCore.GREEN)
		dig.Shake = math.max(dig.Shake, 1.2)
	end
	if once(dig, "rebuildShake", T.RISE + REBUILD.SHAKE, t) then
		trexSounds.Play("RebuildShake", head)
		trexFx.Rattle(chest, 0.8)
		local neck = {}
		for _, name in { "Neck1", "Neck2", "Neck3" } do
			local point = bone(rex, name)
			if point then table.insert(neck, point.Position) end
		end
		table.insert(neck, head)
		trexFx.Shake(neck, head - headWas, 1)
		dig.Shake = math.max(dig.Shake, 0.35)
	end
	dig.HeadWas = head
end

-- `clip` on his rig held at its first pose, for him to come into sight in it.
local function holdRex(rex: TRex, clip: string)
	playRex(rex, clip, 0, 1, false)
	local track = rex.Tracks[clip]
	if track then track:AdjustSpeed(0) end
end

-- And let go from `since` seconds into it.
local function releaseRex(rex: TRex, clip: string, since: number)
	local track = rex.Tracks[clip]
	if not track then return end
	track:AdjustSpeed(1)
	if since > 0.02 and track.Length > since then track.TimePosition = since end
end

-- His dive straight out of the Rebuild (DIVE, the boss's own: the floor heaving ahead of him harder each time), gone
-- from sight once under.
local function stepDive(dig: TDig, rex: TRex, t: number)
	if once(dig, "dive", T.DIVE, t) then
		playRex(rex, "DiveSink", 0.25, 1, false)
		trexSounds.Play("Sink", dig.CrackFrom)
	end
	for i, delay in Tune.SINK_HEAVES do
		if not once(dig, HEAVE_KEYS[i], T.DIVE + delay, t) then continue end
		local size = Tune.SINK_SIZES[i]
		local floor, normal, color = ground(dig.CrackFrom)
		if floor then trexFx.Sink(floor, normal, color, size) end
		dig.Shake = math.max(dig.Shake, 0.7 * size)
	end
	-- Out of sight once under (he stays where his Rebuild stood him until then).
	if once(dig, "under", T.DIVE + Tune.DIVE_UNDER, t) then
		dig.IsUnder = true
		rex.Model:PivotTo(dig.RexStage * CFrame.Angles(0, math.pi, 0) - UP * Tune.UNDER_DEPTH)
	end
	if dig.IsUnder and once(dig, "surfacePosed", T.SURFACE - Tune.POSE_LEAD, t) then holdRex(rex, "DiveRise") end
end

-- The point `distance` studs along his crack (its points, on the floor) and the way it runs there.
local function crackAt(dig: TDig, distance: number): (Vector3, Vector3)
	local points = dig.Crack
	local left = distance
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local length = ((b - a) * FLAT).Magnitude
		if left <= length or i == #points then
			local share = if length > 1e-3 then math.clamp(left / length, 0, 1) else 1
			local way = (b - a) * FLAT
			return a:Lerp(b, share), if way.Magnitude > 1e-3 then way.Unit else dig.Ahead
		end
		left -= length
	end
	return points[1], dig.Ahead
end

-- His crack under the sand from where he went down, bending round onto them, to short of them (TUNNEL to SURFACE): a
-- glowing step every CRACK_STEP studs, the floor shouldered up over his back, the ground under them shaking harder as
-- it comes. The server throws down the dead over it as it passes (DigCharge, on the same path and clock:
-- TutorialCore.DigCrack, DIG_TUNNEL_SECONDS).
local function stepTunnel(dig: TDig, t: number)
	if t < T.TUNNEL then return end
	if once(dig, "tunnel", T.TUNNEL, t) then dig.Stage.Beat(TutorialCore.EBeats.DigCharge) end
	local u = span(t, T.TUNNEL, T.SURFACE)
	local headAt = dig.CrackLength * u
	dig.CrackHead = crackAt(dig, headAt)
	while dig.CrackDrawn + Tune.CRACK_STEP <= headAt do
		dig.CrackDrawn += Tune.CRACK_STEP
		dig.CrackSteps += 1
		local point, way = crackAt(dig, dig.CrackDrawn)
		point += way:Cross(UP) * ((dig.Random:NextNumber() * 2 - 1) * Tune.CRACK_JITTER)
		local floor, normal, color = ground(point)
		if not floor then continue end
		trexFx.Crack(floor, normal, color, way)
		if dig.CrackSteps % Tune.BURROW_EVERY == 0 then trexFx.Burrow(floor, normal, color, way) end
		if dig.Clock - dig.CrackHeardAt >= Tune.CRACK_HEARD then
			dig.CrackHeardAt = dig.Clock
			trexSounds.Play("Crack", floor)
		end
	end
	if t < T.SURFACE then dig.Shake = math.max(dig.Shake, 0.45 + 0.9 * u) end
end

-- Up through the floor before them (the boss's own rise), facing them, and his one roar over the four.
local function stepSurface(dig: TDig, rex: TRex, t: number)
	local to = dig.CrackTo
	local toward = (dig.Stage.Bravo - to) * FLAT
	toward = if toward.Magnitude > 1e-3 then toward.Unit else -dig.Ahead
	if once(dig, "surface", T.SURFACE, t) then
		dig.IsUnder = false
		dig.RexAt = to
		rex.Model:PivotTo(CFrame.lookAt(to, to + toward))
		if rex.Playing ~= "DiveRise" then playRex(rex, "DiveRise", 0, 1, false) end
		releaseRex(rex, "DiveRise", t - T.SURFACE)
		trexSounds.Play("Rise", to)
		local floor, normal, color = ground(to)
		if floor then trexFx.Rise(floor, normal, color) end
		trexFx.Wave(to, 40, 70, 1.2)
		sound("Enemies.Attacks", "ExplodeBig")
		dig.Shake = 2.8
		dig.Stage.Flash(0.3, 5, TutorialCore.GREEN)
		-- Right beside them: the four thrown back off their feet's place, guns jolted.
		jolt(dig, to, Tune.JOLT_SURFACE[1], Tune.JOLT_SURFACE[2])
		for _, trooper in dig.Troopers do
			BodyPoseController.Kick(trooper.Model, 4)
		end
	end
	-- His Summon once he has landed, its jaws open on the roar at T.ROAR (the clip's Roar marker): the voice builds
	-- before it (trexSounds.Lead), the blast of it and the four's flinch on it.
	if once(dig, "roarClip", T.ROAR_CLIP, t) then playRex(rex, "Summon", 0.3, 1, false) end
	if once(dig, "roarVoice", T.ROAR - trexSounds.Lead("Roar"), t) then trexSounds.Play("Roar", to + UP * 14) end
	if once(dig, "roar", T.ROAR, t) then
		local floor, _, color = ground(to)
		roar(rex, toward, floor, color)
		dig.Shake = 2.2
		jolt(dig, to, Tune.JOLT_ROAR[1], Tune.JOLT_ROAR[2])
		local summon = rex.Tracks.Summon
		if summon then summon:AdjustSpeed(Tune.ROAR_SPEED) end
	end
end

-- Shot 2's events, on its clock: the quake, the T-Rex pulling himself together out of his heap, his dive, his crack
-- at them and his rise before them.
local function stepStand(dig: TDig, t: number)
	local stage = dig.Stage
	formRing(dig, true)
	if once(dig, "contact", T.CONTACT, t) then
		stage.Radio(Translate.Mark("Command, Bravo! Contact, all sides!"), 2.2, 1, "Shout")
	end
	if once(dig, "quake", T.QUAKE, t) then
		sound("Station.Dig", "Quake")
		dig.Shake = 0.5
		jolt(dig, dig.PitFloor, Tune.JOLT_QUAKE[1], Tune.JOLT_QUAKE[2])
		local floor, normal, color = ground(dig.PitFloor)
		if floor then trexFx.Crack(floor, normal, color, dig.Ahead) end
	end
	-- The heap's floor heaving under it, every HEAP_HEAVE_EVERY seconds until he rises.
	if t >= T.QUAKE + 0.3 and t < T.RISE and dig.Clock >= dig.BurrowAt then
		dig.BurrowAt = dig.Clock + Tune.HEAP_HEAVE_EVERY
		local floor, normal, color = ground(dig.PitFloor)
		local r = dig.Random
		if floor then
			trexFx.Burrow(floor + Vector3.new(r:NextNumber(-12, 12), 0, r:NextNumber(-9, 9)), normal, color, dig.Ahead)
		end
		dig.Shake = math.max(dig.Shake, 0.6)
	end
	if once(dig, "riseMade", T.RISE - Tune.POSE_LEAD, t) then
		dig.Rex = newRex(stage.Folder)
		local rex = dig.Rex
		if rex then
			rex.Model:PivotTo(dig.RexStage * CFrame.Angles(0, math.pi, 0) - UP * Tune.UNDER_DEPTH)
			holdRex(rex, "Rebuild")
		end
	end
	if t < T.RISE then return end
	-- His body for the heap at once: the Rebuild's first frame is the heap's pose, so the heap stays until it is on him.
	local made = dig.Rex
	local isLate = t >= T.RISE + Tune.POSE_WAIT
	if not dig.Done.riseShown and (not made or isLate or isPosed(made.Model)) then
		dig.Done.riseShown = true
		fossilHeap.Gone()
		if made then
			made.Model:PivotTo(dig.RexStage * CFrame.Angles(0, math.pi, 0))
			releaseRex(made, "Rebuild", t - T.RISE)
		end
	end
	if once(dig, "rise", T.RISE, t) then
		dig.RexAt = dig.RexStage.Position
		stage.Beat(TutorialCore.EBeats.DigRex)
	end
	local rex = dig.Rex
	if once(dig, "rexLight", T.TUNNEL - 0.1, t) then Look.Shot("DigRex") end
	if t < T.SURFACE then
		if rex and t < T.DIVE then stepRebuild(dig, rex, t) end
		if rex and t >= T.DIVE then stepDive(dig, rex, t) end
		stepTunnel(dig, t)
	elseif rex then
		stepSurface(dig, rex, t)
	end
end

----------------------------------------------------------------------------------------------------------------------
-- Both scenes: the ring, the camera (a branch a cut, scene 2's from T.SHOT2) and the frame
----------------------------------------------------------------------------------------------------------------------
-- The ring's frame: firing out back to back, two of them on him once he is up (on his crack while he is under it), all
-- four once he bursts up beside them; leaning back from him through his roar, holding fire as it hits them.
local function stepSquad(dig: TDig, t: number, dt: number)
	if not next(dig.Troopers) then return end
	gatherEnemies(dig)
	local roared = if t >= T.ROAR and t < T.ROAR + Tune.ROAR_HOLD then t - T.ROAR else nil
	local isFiring = t >= T.FIRE and not (t >= T.ROAR and t < T.ROAR + Tune.ROAR_FLINCH)
	local floorY = dig.Stage.Bravo.Y
	for i in dig.Troopers do
		local mark: Vector3? = nil
		if t >= T.FIRE then
			local rise, surface = LastStand.Tune.TURN_RISE[i], LastStand.Tune.TURN_SURFACE[i]
			local rex = dig.Rex
			if rex and (t >= T.SURFACE + surface or (rise and t >= T.RISE + rise)) then
				local head = bone(rex, "Head")
				mark = if dig.IsUnder
					then dig.CrackHead
					elseif head then Vector3.new(
						head.Position.X,
						math.max(head.Position.Y - 6, floorY + 2),
						head.Position.Z
					)
					else nil
			else
				mark = markOf(dig, i)
			end
		end
		stepTrooper(dig, i, mark, roared, isFiring, dt)
		stepHandOver(dig, i)
	end
end

-- `eye` lifted until nothing of the map stands close before it on its way to `look` (the dig is the real map, dressed:
-- a shot laid out from Bravo's place may start in a rock or behind a crate), through what Params sees through, and
-- never looking past what the shot is of (Focus: the floor behind it is no reason to lift). The lift eases within a
-- shot and is taken at once on a new one (dig.Shot).
local function clearEye(dig: TDig, eye: Vector3, look: Vector3, dt: number): Vector3
	local needed = 0
	for lift = 0, Tune.EYE_TRIES do
		local from = eye + UP * (lift * Tune.EYE_LIFT)
		local way = look - from
		local reach = math.min(way.Magnitude, Tune.EYE_CLEAR, (dig.Focus - from).Magnitude - Tune.EYE_MARGIN)
		needed = lift * Tune.EYE_LIFT
		if reach <= 1 then break end
		-- Both ways: a ray that starts inside a part does not hit it.
		local isBlocked = Workspace:Raycast(from, way.Unit * reach, dig.Params) ~= nil
			or Workspace:Raycast(from + way.Unit * reach, -way.Unit * reach, dig.Params) ~= nil
		if not isBlocked then break end
		if lift == Tune.EYE_TRIES then needed = 0 end
	end
	if dig.LiftShot ~= dig.Shot then
		dig.LiftShot, dig.Lift = dig.Shot, needed
	else
		dig.Lift += (needed - dig.Lift) * (1 - math.exp(-dt * Tune.EYE_EASE))
	end
	return eye + UP * dig.Lift
end

-- A lens in shot `shot` from `eye` that follows `target` like a hand on the camera, turning onto it on a spring
-- (`omega`) and never ahead of it; a new shot starts on it. Gives back the point it looks at.
local function aim(dig: TDig, shot: number, eye: Vector3, target: Vector3, omega: number, dt: number): Vector3
	local wanted = target - eye
	wanted = if wanted.Magnitude > 1e-3 then wanted.Unit else dig.Ahead
	local now = dig.LookDir
	if dig.LookShot ~= shot or not now then
		dig.LookShot, dig.LookDir, dig.LookSpeed = shot, wanted, Vector3.zero
		return eye + wanted * 50
	end
	local turned, speed = spring(now, dig.LookSpeed, wanted, omega, dt)
	local shown = if turned.Magnitude > 1e-3 then turned.Unit else wanted
	dig.LookDir, dig.LookSpeed = shown, speed
	return eye + shown * 50
end

-- The camera: (eye, look, field of view, shake), and what the shot is of (the effects' focus).
-- Where an eased share `u` of a stage shot's way is, by its ease.
local function shotShare(u: number, kind: string): number
	if kind == "Linear" then return u end
	if kind == "Out" then return outEase(u, 2) end
	return ease(u)
end

local function camera(dig: TDig, t: number, dt: number): (Vector3, Vector3, number, number)
	local shook = dig.Shake
	local reach = dig.Reach
	if t < T.CUT_PIT then
		-- Behind the four of them, the pit and the evening beyond; as it is seen the lens goes up onto the meteor, in
		-- close on it while it is far, follows it down into the pit, and drops from the blast onto the four as it throws
		-- them, holding on them as they get up (Mira's rifle out of her hands and picked up off the sand).
		dig.Shot = 1
		local u = ease(span(t, 0, T.LOOK_UP + 0.6))
		local eye = place(dig, -23 + u * 3.5, 5.2 - u * 0.8, -6 + u * 1.5)
		local target = if t < T.SEEN
			then place(dig, reach * 0.85, 5, 0)
			elseif t < T.HIT then meteorAt(dig, t)
			else (dig.Crater + UP * 7):Lerp(place(dig, 2, 1.4, 0), ease(span(t, T.HIT + 0.1, T.HIT + 1.1)))
		local far = ease(span(t, T.SEEN, T.SEEN + 0.6)) * (1 - ease(span(t, T.HIT - 0.9, T.HIT - 0.1)))
		dig.Focus = if t < T.SEEN
			then dig.Stage.Bravo
			elseif t < T.HIT then target
			elseif t < T.HIT + 0.6 then dig.Crater
			else dig.Stage.Bravo
		-- A little wider once on the four, Mira's rifle on the sand between her and the lens.
		local wide = 5 * ease(span(t, T.HIT + 0.2, T.HIT + 1.2))
		return eye, aim(dig, 1, eye, target, Tune.FOLLOW_METEOR, dt), 58 - far * 18 + wide + shook * 2, 0.05 + shook
	elseif t < T.CUT_HAND then
		-- Over the pit, the smoking crater and his skull both in it: the shard out of the one and into the other, the
		-- lens with it; then in on his face as it sinks, onto his eyes as they light.
		dig.Shot = 2
		local u = ease(span(t, T.CUT_PIT, T.WAKE + 0.5))
		local eye = dig.ShardEyeFrom:Lerp(dig.ShardEyeTo, u)
		local green = dig.Green
		local eyes = (dig.Eyes[1] + dig.Eyes[2]) / 2
		local target = if t < T.EJECT
			then dig.Crater + UP * 4
			elseif t < T.LAND and green then (green.PrimaryPart :: BasePart).Position
			elseif t < T.WAKE then dig.Lodged.Position:Lerp(dig.Skull, 0.5) + UP * 0.5
			else eyes
		local throb = math.max(
			if t >= T.PULSE then math.exp(-(t - T.PULSE) * 5) else 0,
			if t >= T.SINK then math.exp(-(t - T.SINK) * 5) else 0
		)
		dig.Focus = target
		return eye, aim(dig, 2, eye, target, Tune.FOLLOW_SHARD, dt), 56 - u * 16, 0.05 + shook * 0.5 + throb * 0.2
	elseif t < T.CUT_ALL then
		-- Low behind Mira, out on her side of the four: her in the frame's near third, and the first hand coming up out
		-- of the sand out past her by its crystal, in the open, well clear of her.
		dig.Shot = 4
		local u = ease(span(t, T.CUT_HAND, T.CUT_ALL))
		local hand = dig.Stage.Hand
		-- Off where she stood as it cut in: her post moves as a step of hers ends, and the lens jumped back with it.
		local mira = dig.Guards[3]
		local from = dig.HandFrom or (if mira then mira.Post.Position else dig.Stage.Bravo + UP * 3)
		if mira then dig.HandFrom = from end
		local toHand = (hand - from) * FLAT
		toHand = if toHand.Magnitude > 1e-3 then toHand.Unit else -dig.Ahead
		local across = toHand:Cross(UP)
		if (from - dig.Stage.Bravo):Dot(across) < 0 then across = -across end
		local eye = from - toHand * (9 - u) + across * 6 - UP * (1.2 - u * 0.2)
		dig.Focus = hand
		return eye, hand:Lerp(from, 0.3) + UP * (0.9 + u * 0.9), 46 - u * 4, 0.04 + shook * 0.3
	elseif t < T.SHOT2 then
		-- (Scene 1's last cut.) Up over the four of them: they are coming out of the ground on every side.
		dig.Shot = 5
		local u = ease(span(t, T.CUT_ALL - 0.5, T.SHOT2 + 0.4))
		local eye = place(dig, -(14 + u * 7), 6 + u * 10.5, -(10 + u * 8))
		dig.Focus = dig.Stage.Bravo
		return eye, place(dig, 5, 1.6, 2), 58, 0.08 + shook
	elseif t < T.RISE then
		-- Scene 2 from here.
		-- One slow turn round the four of them, from over the ring closing on them down to their shoulders.
		dig.Shot = 6
		local u = ease(span(t, T.SHOT2, T.RISE))
		local angle = 2.35 - u * 1.25
		local out = 24 - u * 8.5
		local eye = place(dig, -math.cos(angle) * out, 14 - u * 4.4, -math.sin(angle) * out)
		dig.Focus = dig.Stage.Bravo
		return eye, place(dig, 0, 3.2 + u * 0.3, 0), 62 - u * 4, 0.08 + shook * 0.7
	elseif t < T.DIVE then
		-- His Rebuild, on the boss intro's own shots of it, in his stage's frame.
		local c = t - T.RISE
		local index = #REBUILD_SHOTS
		for i, shot in REBUILD_SHOTS do
			if c < shot.To then
				index = i
				break
			end
		end
		local shot = REBUILD_SHOTS[index]
		dig.Shot = 10 + index
		local u = shotShare(span(c, shot.From, shot.To), shot.Ease)
		local stage = dig.RexStage
		local eye = stage:PointToWorldSpace(shot.Eyes[1]:Lerp(shot.Eyes[2], u))
		dig.Focus = stage.Position
		return eye,
			stage:PointToWorldSpace(shot.Looks[1]:Lerp(shot.Looks[2], u)),
			shot.Fovs[1] + (shot.Fovs[2] - shot.Fovs[1]) * u,
			0.06 + shook * 0.8
	elseif t < T.TUNNEL - 0.1 then
		-- Ahead of him and to his left, low: the lunge down into the floor, the sand heaving, gone.
		dig.Shot = 20
		local u = ease(span(t, T.DIVE, T.TUNNEL))
		local stage = dig.RexStage
		local eye = stage:PointToWorldSpace(Vector3.new(14 + u * 2, 5 + u * 1.5, 38 + u * 4))
		dig.Focus = dig.CrackFrom
		return eye, stage:PointToWorldSpace(Vector3.new(0, 5 - u * 2, 14 + u * 4)), 54 + u * 4, 0.08 + shook
	elseif t < T.SURFACE then
		-- Low beside them, down the open floor at the pit: his crack racing at the lens.
		dig.Shot = 21
		local u = ease(span(t, T.TUNNEL - 0.1, T.SURFACE))
		local eye = place(dig, -5 + u * 1.5, 1.6, -14)
		local head = dig.CrackHead or dig.CrackFrom
		dig.Focus = head
		return eye, aim(dig, 3, eye, head + UP * 1.5, Tune.FOLLOW_CRACK, dt), 62 - u * 8, 0.1 + shook
	end
	-- He bursts up before them: the lens, low where his crack came at it, is thrown on round their side by it, quick then
	-- slower and slower to the cut: him rearing on the left against the bright edge of the sky, the four on the right,
	-- and his roar going across from the one to the others, never over him. No nearer the field than Bravo's own clear
	-- ground (TutorialService/Field's BRAVO_CLEAR: a crystal may stand past it).
	dig.Shot = 22
	local u = outEase(span(t, T.SURFACE, Dig.LENGTH), 2)
	local up = ease(span(t, T.SURFACE, T.SURFACE + 0.7))
	local roared = if t >= T.ROAR then ease(span(t, T.ROAR, T.ROAR + 0.3)) else 0
	local eye = place(dig, -3.5 + u * 7.5, 1.6 + u * 0.8, -14 - u * 1.5)
	local held = (dig.RexAt + UP * 10):Lerp(dig.Stage.Bravo + UP * 3, 0.58)
	dig.Focus = dig.RexAt
	return eye, (dig.CrackTo + UP * 3):Lerp(held, up), 54 + up * 4 + roared * 3, 0.08 + shook + roared * 1.1
end

-- How far the lens is tipped over (radians) `t` seconds in.
local function rollAt(t: number): number
	if t < T.SURFACE then
		local tipped = ease(span(t, T.SEEN, T.SEEN + 0.7)) * (1 - ease(span(t, T.HIT - 0.8, T.HIT)))
		return math.rad(Tune.ROLL_METEOR) * tipped
	end
	return math.rad(Tune.ROLL_BURST)
		* ease(span(t, T.SURFACE, T.SURFACE + 0.18))
		* (1 - ease(span(t, T.SURFACE + 0.18, T.ROAR)))
end

-- A frame of the dig `t` seconds in; gives back the camera.
function Dig.Step(dig: TDig, t: number, dt: number): (CFrame, number)
	dig.Clock += dt
	standGuards(dig)
	stepFaces(dig, t)
	if t < T.SHOT2 then
		stepFall(dig, t, dt)
	else
		stepStand(dig, t)
	end
	if dig.Impact > 0 then
		dig.Impact -= dt
		if dig.Impact <= 0 then dig.Grade.Enabled = false end
	end
	stepGuards(dig, t, dt)
	stepSquad(dig, t, dt)
	local eyeLight = dig.EyeLight
	if eyeLight then eyeLight.Brightness = Tune.EYE_HELD + (eyeLight.Brightness - Tune.EYE_HELD) * math.exp(-dt * 3) end
	meteorFx.Step(1)
	local eye, look, fov, shaken = camera(dig, t, dt)
	eye = clearEye(dig, eye, look, dt)
	dig.Shake = math.max(0, dig.Shake - dt * (if t < T.HIT then 0.5 else 2.6))
	return CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, rollAt(t)) * shake(dig.Clock, shaken), fov
end

-- The cut to the station: the dead and the T-Rex gone (the server clears its crowd), Bravo's own crystals grown round
-- where they stood, everything of the dig taken away, the heap handed back to the boss's way.
function Dig.Destroy(dig: TDig)
	local stage = dig.Stage
	if not dig.Done.over then
		dig.Done.over = true
		stage.Beat(TutorialCore.EBeats.DigOver)
		stage.Grow(nil, true)
	end
	if dig.Meteor then dropMeteor(dig.Meteor) end
	if dig.Carrier then dig.Carrier.Part:Destroy() end
	for _, guard in dig.Guards do
		FootstepsController.Forget(guard.Model)
		guard.Model:Destroy()
	end
	for _, trooper in dig.Troopers do
		trooper.Model:Destroy()
	end
	if dig.Green then dig.Green:Destroy() end
	if dig.Rex then dig.Rex.Model:Destroy() end
	fossilHeap.Wake(nil)
	trexFx.LetGo()
	dig.Grade:Destroy()
	Look.Off()
end

return Dig
