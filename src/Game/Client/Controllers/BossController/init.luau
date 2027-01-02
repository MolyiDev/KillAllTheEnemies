-- A boss's body in the fight: each of its moves (Bosses.Move) played as its clip at the clip's own timing, its runs,
-- turns and dive drawn exactly where the server moves it (EnemiesController.Drive), and the weight of a body this big:
-- every footfall felt, its bite, tail, charge, spines, dive, roar, the shield its guards hold up and the beams that tie
-- them to it, its fall, and the execution of a player it killed (its child Execution). This says when and where off the body's own bones; Utils/trexFx draws it, and the shake is
-- this module's. The Spider Queen's own moves are its child Spider's, the Red Queen's RedQueen's, the Crystal T-Rex's Crystal's, handed this
-- module's timeline, bones and shake; the Broken T-Rex is today's T-Rex in every move. Its ground warnings are TelegraphController's, like every enemy's. Its timing runs on
-- TimeCore.EnemyClock, so a freeze or a pause holds it with the fight.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BossIntroController = require(script.Parent.BossIntroController)
local CutsceneController = require(script.Parent.CutsceneController)
local DeepController = require(script.Parent.DeepController)
local EnemiesController = require(script.Parent.EnemiesController)
local MatchController = require(script.Parent.MatchController)
-- Through PlayerScripts, the copy that runs (see HudController).
local Steer = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController.Steer)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local DebugInfoController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DebugInfoController)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local EnemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local trexSounds = require(script.Parent.Parent.Utils.trexSounds)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local spiderSounds = require(script.Parent.Parent.Utils.spiderSounds)
local spiderLegs = require(script.Parent.Parent.Utils.spiderLegs)
local bossLaunch = require(script.Parent.Parent.Utils.bossLaunch)
local bossShield = require(script.Parent.Parent.Utils.bossShield)
local clawFx = require(script.Parent.Parent.Utils.clawFx)
local creatureFx = require(script.Parent.Parent.Utils.creatureFx)
local giantEnding = require(script.Parent.Parent.Utils.giantEnding)
local nextBoss = require(script.Parent.Parent.Utils.nextBoss)
local storyRun = require(script.Parent.Parent.Utils.storyRun)
local Live = require(script.Parent.Parent.Utils.storyScene.Live)
local Crystal = require(script.Crystal)
local Execution = require(script.Execution)
local Giant = require(script.Giant)
local GiantEnd = require(script.GiantEnd)
local RedQueen = require(script.RedQueen)
local Spider = require(script.Spider)
local Types = require(script.Types)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EBossMoves = require(ReplicatedStorage.Types.Enums.EBossMoves)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TData = require(ReplicatedStorage.Types.TData)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkBosses = Network.Server.Bosses

local ENEMIES = DataCore.Enemies.ById
local UP = Vector3.yAxis

-- Its glow: the T-Rex's neon, the shield and the beams, its spines and its crack.
local GREEN = Color3.fromRGB(90, 255, 140)
local PALE_GREEN = Color3.fromRGB(205, 255, 195)
-- The spider's silk, and its red (its shield's).
local SILK = Color3.fromRGB(240, 240, 246)
local RED = Color3.fromRGB(255, 58, 42)

local Tune = table.freeze({
	-- An impact is felt in full this close to the player's body (the camera's, with none), falling off steeply (the
	-- square of what is left of the way) to nothing at FAR: a blow at its feet lands hard, one across the map barely.
	NEAR = 14,
	FAR = 120,
	-- Each impact's shake: (magnitude, seconds[, kick]), about three swings each (CameraController.Shake's 2.6-5.5
	-- band). A kick is the view knocked down and aside in peak studs, springing back, against the guns' 0.12-0.35.
	STEP = { 0.55, 0.3 },
	RUN_STEP = { 0.9, 0.3, 0.06 },
	BITE = { 1.6, 0.35, 0.3 },
	SWEEP = { 1.3, 0.4, 0.25 },
	STOMP = { 2.6, 0.45, 0.35 },
	-- The Quake's beats grow to its last (QUAKE_SIZES, trexFx.Stomp's size).
	QUAKE = { { 1.9, 0.4, 0.22 }, { 2.8, 0.45, 0.36 }, { 4.4, 0.6, 0.62 } },
	QUAKE_SIZES = { 0.75, 1.05, 1.5 },
	SKID = { 0.8, 0.6, 0.12 },
	CATCH = { 1.6, 0.35, 0.22 },
	SHAKE_LOOSE = { 0.5, 0.25 },
	ROAR = { 3.4, 1.4, 0.4 },
	RISE = { 4.6, 0.6, 0.7 },
	FALL = { 5.5, 0.7, 0.8 },
	RUN_OVER = { 4, 0.5 },
	-- A spine sticking in the floor, and a wave rolling along it going under the player (times its strength).
	SPINE_LAND = { 1, 0.25, 0.12 },
	WAVE_PASS = { 1.8, 0.35, 0.28 },
	-- Three swings over a shake's length.
	SWINGS = 3,
	-- The kick's spring: heavier and slower than a gun's, the ground jolting rather than the hands.
	KICK_FREQUENCY = 14,
	KICK_DAMPING = 0.5,
	KICK_ROLL = 0.35,
	KICK_SIDE_SHARE = 0.6,
	-- The floor heaving under it as it sinks, each heave this big (trexFx.Sink's size).
	SINK_SIZES = { 0.6, 0.8, 1 },
	-- Where it goes into the floor: DiveSink throws it forward, and its body crosses the floor 10-15 rig units ahead
	-- of Root (snout at 0.65 s, chest at 1.1 s), times the model's 1.25.
	SINK_AHEAD = 15,
	-- The maw closes round the snout's tip, this far ahead of Root and this high: its U, wider than the head, runs from
	-- 2.6 behind this point to 4.5 past it, so at the bite the snout's 26.9-stud reach sits inside its back teeth.
	MAW_AHEAD = 25,
	MAW_HEIGHT = 5,
	-- How hard a footfall lands (trexFx.Footfall's strength): walking, running, pawing the floor, catching itself.
	STEP_STRENGTH = 1,
	RUN_STRENGTH = 1.5,
	PAW_STRENGTH = 0.8,
	CATCH_STRENGTH = 1.3,
	-- A quick turn onto an attack's aim, drawn before the clip leans the body.
	AIM_TURN = 0.22,
	-- A turn on the spot (EBossMoves.Turn): blended in over this, and the grit off the foot it pivots on this far
	-- through the other's swing.
	TURN_FADE = 0.15,
	TURN_GRIT_AT = 0.45,
	-- Under the floor it is drawn this far down, out of sight.
	UNDER_DEPTH = 60,
	-- Off its back: this high over Root and this far behind the chest.
	SPINE_FROM = Vector3.new(0, 13.75, -2.5),
	-- The volley's launch: this far over the chest bone.
	LAUNCH_LIFT = 3,
	-- The crack: a glowing step every CRACK_STEP studs, jittered this far to the sides. Every BURROW_EVERY step its head
	-- shoulders the floor up (trexFx.Burrow), every CRACK_SHAKE_EVERY the ground under it is felt.
	CRACK_STEP = 1.6,
	CRACK_JITTER = 0.8,
	BURROW_EVERY = 3,
	CRACK_SHAKE_EVERY = 5,
	-- A crack is heard at most this often, not on every step drawn: at the dive's speed the steps come 28 a second.
	CRACK_SOUND_SECONDS = 0.39,
	-- Its dart ahead of its target (EBossMoves.Dart): the floor shouldered up every DART_BURROW_EVERY step, so it
	-- tears open as it goes rather than glows, and a jolt where it lands.
	DART_BURROW_EVERY = 2,
	DART = { 2.2, 0.35, 0.3 },
	-- Stopped under its target: the floor heaves at these shares of the warning, each this big (trexFx.Sink's size),
	-- and splits from the middle in SPLIT_SPOKES cracks crawling out from SPLIT_FROM of it to the circle's edge at
	-- SPLIT_TO, ahead of the burst so they are seen, each bending up to SPLIT_BEND radians along its way.
	HEAVES = { 0.05, 0.4, 0.7, 0.9 },
	HEAVE_SIZES = { 0.45, 0.6, 0.8, 1 },
	SPLIT_SPOKES = 5,
	-- Each spoke is turned off an even spread by up to this share of the gap between two.
	SPLIT_SPREAD = 0.25,
	SPLIT_FROM = 0.1,
	SPLIT_TO = 0.85,
	SPLIT_BEND = 0.5,
	-- The tail's arc is drawn from this long before the sweep's blow for this long (times the tempo).
	SWEEP_LEAD = 0.45,
	SWEEP_SECONDS = 0.85,
	-- Its snort comes out this far ahead of the head bone and this far under it.
	NOSE_AHEAD = 3,
	NOSE_DOWN = 0.5,
	-- What it does between its blows, so it never moves in silence, by clip: each cue at its clip seconds (times the
	-- tempo), heard from a bone (Sounds.md, "A boss or giant creature", 9).
	MOVE_SOUNDS = {
		Summon = { { Cue = "SummonRear", At = 0, Bone = "Head" } },
		Chomp = { { Cue = "ChompDraw", At = 0, Bone = "Head" }, { Cue = "ChompHome", At = 1.2, Bone = "Head" } },
		TailSweep = { { Cue = "TailWind", At = 0, Bone = "Tail2" }, { Cue = "TailSettle", At = 1.3, Bone = "Tail3" } },
		Stomp = { { Cue = "StompLift", At = 0, Bone = "ToeR" } },
		Quake = { { Cue = "StompLift", At = 0, Bone = "ToeL" } },
		Barrage = { { Cue = "BarrageRear", At = 0, Bone = "Chest" } },
		Barrage4 = { { Cue = "BarrageRear", At = 0, Bone = "Chest" } },
	},
	-- An unchained skid's lurch and panting start this far in: the server decides at SkidStop (0.6) whether a turn
	-- follows, so the turn's word has come by then and a turn never pants.
	PANT_AT = 0.7,
	-- Its pieces settling once the fall has rung out, this long after the killing blow (the Spider Queen's later: it
	-- comes apart at 3.5).
	SETTLE_AT = 2.4,
	SPIDER_SETTLE_AT = 4.6,
	-- Killed in the middle of a move: what it still had coming is dropped, and its cues still ringing ease out over
	-- this long (real seconds: a sound plays at its own speed through the slow motion).
	LET_GO_SOUND_SECONDS = 0.6,
	-- The roar's breath and rings pour out for this long, out of a mouth this far ahead of the jaw bone.
	ROAR_SECONDS = 1.2,
	MOUTH_AHEAD = 2,
	-- Its bones knock back together at these moments of the Reassemble clip.
	RATTLES = { 0.1, 0.5, 0.9 },
	-- Its soul leaves the pile for this long after the fall.
	SOUL_SECONDS = 3.5,
	-- The shield: a bubble round the body (its middle this high, this far forward of Root), breathing, swelling a little
	-- on each blow it takes. Measured on the rig's poses: the head and neck carry it forward of its legs, and this
	-- holds the snout in through every move (the Chomp's lunge too), with only the tail's tip grazing the back.
	SHIELD_SIZE = 47,
	SHIELD_CENTER = Vector3.new(0, 8, 4.5),
	-- A spider's floats round it through its Brood, on its Abdomen bone: every point of BroodHang's poses at most 12.4
	-- studs from it, inside the bubble's smallest breath. Off Root (held where it rose) where the bone is not read.
	HANG_SHIELD_SIZE = 30,
	HANG_SHIELD_CENTER = Vector3.new(0, 23.5, 3.2),
	SHIELD_BREATHE = 0.016,
	SHIELD_HIT_SWELL = 0.06,
	SHIELD_HIT_SECONDS = 0.18,
	SHIELD_FADE = 0.4,
	-- A dive takes it down into the floor with the body and brings it up where that comes out: in this long, this many
	-- studs under and this share smaller.
	SHIELD_DIVE = 0.5,
	SHIELD_DIVE_DEPTH = 12,
	SHIELD_DIVE_SHRINK = 0.3,
	-- Its picture streams in for this long as the boss comes, and whenever less than this share of a quarter is left
	-- before the next.
	SHIELD_READY_ARRIVED = 6,
	SHIELD_READY_QUARTER = 0.35,
	-- The shield's hit sound plays at most this often: a fast gun turns several blows a second, and each take rings for
	-- most of one.
	SHIELD_HIT_SOUND_GAP = 0.15,
	-- The beams from each guard's chest to the boss's: thin at the guard, wider at the boss, their width shivering
	-- this much at this rate.
	BEAM_WIDTH = 0.9,
	BEAM_SHIVER = 0.3,
	BEAM_SHIVER_RATE = 9,
	-- Where a beam leaves its guard: the light in the Long Neck's ribs, its Body bone's own place, which its clips carry;
	-- off its feet in its own frame while it is not posed.
	GUARD_LIGHT = Vector3.new(0, 5, -0.3),
	-- A spider's silk to its sacs: this wide, from this high on a sac; a fallen sac bursts this high.
	SILK_WIDTH = 0.3,
	SAC_TOP = 4.6,
	SAC_CHEST = 3.5,
	BOSS_CHEST = 8.75,
	-- Its head this high over its root, for a voice while the rig is missing.
	HEAD_HEIGHT = 8,
	-- The roar's ground wave runs out this far; the Quake's is this much thicker than a plain wave.
	ROAR_REACH = 30,
	QUAKE_WAVE = 1.4,
	-- A quarter of its health gone (the boss bar's segments): the one time a blow moves it. It flashes white, bone
	-- bursts off where the shots go in, and its body rears away from them with its head thrown back, jaws open and
	-- its tail lashing, over the clip it is playing, legs untouched so its feet hold. Its blows in between leave it
	-- standing (EnemiesController). QUARTERS is the bar's segment count (HudController/BossBar's Layout.SEGMENTS), so
	-- the body takes its blow as the bar breaks: change both together.
	QUARTERS = 4,
	HURT = { 2.2, 0.45, 0.35 },
	-- The recoil: exp(-DAMPING t) sin(FREQUENCY t) on enemy time, times PEAK so it tops out at 1 about 0.15 s in, and
	-- over by HURT_SECONDS.
	HURT_FREQUENCY = 7,
	HURT_DAMPING = 4.2,
	HURT_PEAK = 2.164,
	HURT_SECONDS = 1.1,
	-- Each bone's turn at the recoil's peak (radians, in its own frame: Pitch + tips its front down, Yaw + turns it
	-- away from the shots), and how far behind the hips it follows, so the head and the tail's tip whip.
	HURT_POSE = {
		{ Bone = "Belly", Pitch = -0.16, Yaw = 0.1, Lag = 0 },
		{ Bone = "Neck1", Pitch = -0.1, Yaw = 0.06, Lag = 0.03 },
		{ Bone = "Neck2", Pitch = -0.1, Yaw = 0.06, Lag = 0.05 },
		{ Bone = "Neck3", Pitch = -0.08, Yaw = 0.08, Lag = 0.07 },
		{ Bone = "Head", Pitch = -0.2, Yaw = 0.1, Lag = 0.09 },
		{ Bone = "Jaw", Pitch = 0.35, Yaw = 0, Lag = 0.05 },
		{ Bone = "Tail1", Pitch = 0.12, Yaw = -0.12, Lag = 0.05 },
		{ Bone = "Tail2", Pitch = 0.12, Yaw = -0.16, Lag = 0.09 },
		{ Bone = "Tail3", Pitch = 0.14, Yaw = -0.2, Lag = 0.13 },
	},
})

type TBoss = Types.TBoss

local BossController = {}

-- (bossInstanceId, guardsStanding, guardsRaised), for the boss bar's marks.
BossController.OnShield = Signal.new()

-- `player`'s body is a boss's to finish (Execution): it is not burst into its pile, and a new body of theirs is the
-- scene's to show.
function BossController.IsExecuted(player: Player): boolean
	return Execution.Has(player)
end

-- This client's own execution has the camera, or The Core's ending.
function BossController.IsExecutionOn(): boolean
	return Execution.IsWatching() or GiantEnd.IsOn()
end

local bosses: { [number]: TBoss } = {}
-- Effects due on the game clock, for a boss already gone (its fall).
local later: { { At: number, Run: () -> () } } = {}

-- What is still to come of a boss's fall (its thud, its bones settling) never does: a scene was cut to black over it.
function BossController.Hush()
	table.clear(later)
end

-- Giant `instanceId` falls in scene `name` (giantScenes.Fall) on his own body, turned as `stage` is, before his kill
-- (StoryScenesController); `onEnded` under its black. False, and nothing begun, where he is not drawn here.
function BossController.PlayEnding(instanceId: number, name: string, stage: CFrame, onEnded: () -> ()): boolean
	local boss = bosses[instanceId]
	if not boss or boss.IsDead or not Giant.Is(boss) then return false end
	return Giant.End(boss, name, stage, onEnded)
end

local bones: { [Model]: { [string]: Bone } } = {}
-- The clock trexFx runs on: the fight's, or real time while the intro holds the match (its effects play through it).
local fxClock = 0
local lastEnemyClock = 0
local selfRoot: BasePart? = nil
local selfHumanoid: Humanoid? = nil

local KICK_PEAK_PER_IMPULSE = CameraController.RecoilPeakPerImpulse(Tune.KICK_FREQUENCY, Tune.KICK_DAMPING)

-- ============================== Helpers ==============================

-- How much of an impact at `at` reaches the player: 1 at their feet, nothing past FAR.
local function felt(at: Vector3): number
	local root = selfRoot
	local from = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local distance = (from - at).Magnitude
	if distance <= Tune.NEAR then return 1 end
	local left = 1 - (distance - Tune.NEAR) / (Tune.FAR - Tune.NEAR)
	return if left > 0 then left * left else 0
end

-- The view shaken by an impact at `at`, and kicked down and to a side when its preset has a kick, as hard as it is
-- felt there (`scale` times that).
local function shake(at: Vector3, preset: { number }, scale: number?)
	local share = felt(at) * (scale or 1)
	if share <= 0 then return end
	local seconds = preset[2]
	CameraController.Shake(preset[1] * share, 4 * seconds / Tune.SWINGS, seconds)
	local kick = preset[3]
	if not kick then return end
	local impulse = kick * share * CameraController.ShakeMultiplier / KICK_PEAK_PER_IMPULSE
	local side = if math.random() < 0.5 then -1 else 1
	CameraController.SetRecoilSpring(Tune.KICK_FREQUENCY, Tune.KICK_DAMPING, Tune.KICK_ROLL)
	CameraController.AddRecoil(-impulse, impulse * Tune.KICK_SIDE_SHARE * side)
end

local floorUnder = trexFx.FloorUnder

local function boneOf(model: Model, name: string): Bone?
	local byName = bones[model]
	if not byName then
		byName = {}
		bones[model] = byName
	end

	local found = byName[name]
	if found and found.Parent then return found end
	local bone = model:FindFirstChild(name, true)
	if not bone or not bone:IsA("Bone") then return nil end
	byName[name] = bone
	return bone
end

local function boneFrame(boss: TBoss, name: string): CFrame?
	local model = EnemiesController.GetModel(boss.InstanceId)
	if not model then return nil end
	-- A spider blade's point (`Tip1_L`) is a spot on its blade's bone, not a bone (spiderLegs.BladePoint).
	local blade, at = spiderLegs.BladePoint(name)
	if blade and at then
		local tarsus = boneOf(model, blade)
		return if tarsus then tarsus.TransformedWorldCFrame * CFrame.new(at * model:GetScale()) else nil
	end
	local bone = boneOf(model, name)
	return if bone then bone.TransformedWorldCFrame else nil
end

local function bonePosition(boss: TBoss, name: string): Vector3?
	local frame = boneFrame(boss, name)
	return if frame then frame.Position else nil
end

-- Where its voice comes from: the head, or head height over `from` while the rig is not there.
local function headOf(boss: TBoss, from: Vector3): Vector3
	return bonePosition(boss, "Head") or (from + UP * Tune.HEAD_HEIGHT)
end

local function toeOf(side: string): string
	return if side == "l" or side == "L" then "ToeL" else "ToeR"
end

-- A footfall: the floor's ring, dust, pixels and bricks round the foot, and the shake of it.
local function footfall(boss: TBoss, side: string, strength: number, preset: { number })
	local foot = bonePosition(boss, toeOf(side))
	if not foot then return end
	local floor, normal, color = floorUnder(foot)
	if not floor then return end
	trexFx.Footfall(floor, normal, color, strength)
	if boss.Data.AnimationSet == "CrystalTRex" then
		Crystal.StepSound(boss, floor)
	else
		trexSounds.Play("Step", floor, boss.InstanceId)
	end
	shake(floor, preset)
end

-- A stamp under the foot on `side`, `size` big (trexFx.Stomp's: 1 the Stomp).
local function stamp(boss: TBoss, side: string, size: number, preset: { number })
	local foot = bonePosition(boss, toeOf(side))
	if not foot then return end
	local floor, normal, color = floorUnder(foot)
	if not floor then return end
	trexFx.Stomp(floor, normal, color, size)
	trexSounds.Play("Stomp", floor, boss.InstanceId)
	shake(floor, preset)
end

-- A foot dragged along the floor `along`: the dust, pixels and sparks it throws ahead of it.
local function scrape(boss: TBoss, toe: string, along: Vector3)
	local foot = bonePosition(boss, toe)
	if not foot then return end
	local floor, normal, color = floorUnder(foot)
	if floor then trexFx.Scrape(floor, normal, color, along) end
end

local function schedule(boss: TBoss, at: number, run: () -> ())
	local timeline = boss.Timeline
	table.insert(timeline, { At = at, Run = run })
	table.sort(timeline, function(a, b)
		return a.At < b.At
	end)
end

-- The pattern painted on a boss's shield, its own (bossShield).
local function shieldKind(data: TData.TEnemy): string
	if data.Boss and data.Boss.Swings then return "Blades" end
	return if data.AnimationSet == "Spider" then "Web" else "Ribs"
end

local function track(instanceId: number): TBoss?
	local found = bosses[instanceId]
	if found then return found end
	local enemyData = EnemiesController.Bosses[instanceId]
	local kit = if enemyData then enemyData.Boss else nil
	if not enemyData or not kit then return nil end
	local boss: TBoss = {
		InstanceId = instanceId,
		Data = enemyData,
		Kit = kit,
		Timeline = {},
		StepClock = {},
		Shield = nil,
		ShieldAlpha = 0,
		ShieldHitAt = -math.huge,
		ShieldSoundAt = -math.huge,
		ShieldTarget = false,
		ShieldFloor = nil,
		ShieldAt = nil,
		IsShieldUnder = false,
		ShieldUnder = 0,
		Beams = {},
		Anchor = nil,
		Guards = {},
		LastCFrame = nil,
		CrackOwed = Tune.CRACK_STEP,
		CrackSteps = 0,
		CrackHeardAt = -math.huge,
		DartLandsAt = -math.huge,
		IsBuried = false,
		TurnedAt = -math.huge,
		Quarters = 0,
		HurtAt = -math.huge,
		HurtSide = 1,
		HurtBase = {},
		HurtWritten = {},
		IsThreaded = false,
		Young = {},
		LegLandings = 0,
		IsDead = false,
		IsTaken = false,
	}
	bosses[instanceId] = boss
	bossShield.Ready(shieldKind(enemyData), Tune.SHIELD_READY_ARRIVED)
	return boss
end

local function yawOf(cframe: CFrame): number
	-- The body faces its model's +Z (EnemiesController's buildTarget): the CFrame's back.
	local back = cframe.ZVector
	return math.atan2(back.X, back.Z)
end

local function bodyFrame(position: Vector3, yaw: number): CFrame
	return CFrame.new(position) * CFrame.Angles(0, yaw, 0)
end

-- The way the body faces now, flat.
local function facing(boss: TBoss): Vector3
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	local yaw = if here then yawOf(here) else 0
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

-- Turns the body onto `yaw` where it stands over AIM_TURN, then lets the packets have it again.
local function aimAt(boss: TBoss, yaw: number)
	local from = EnemiesController.GetCFrame(boss.InstanceId)
	if not from then return end
	local startYaw = yawOf(from)
	local diff = math.atan2(math.sin(yaw - startYaw), math.cos(yaw - startYaw))
	if math.abs(diff) < 0.02 then return end
	local position = from.Position
	local startedAt = TimeCore.EnemyClock
	EnemiesController.Drive(boss.InstanceId, function(now: number): CFrame?
		local u = (now - startedAt) / Tune.AIM_TURN
		if u >= 1 then return nil end
		local eased = 1 - (1 - u) ^ 3
		return bodyFrame(position, startYaw + diff * eased)
	end)
end

-- The share of its health left as the boss bar has it; nil for one with no bar (an ambush).
local function healthShare(boss: TBoss): number?
	local maxHealth = MatchController.BossMaxHealth
	if boss.Data.Id ~= MatchController.BossDataId or maxHealth <= 0 then return nil end
	return MatchController.BossHealth / maxHealth
end

-- What a child is handed.
local api: Types.TApi = {
	Schedule = schedule,
	BoneFrame = boneFrame,
	BonePosition = bonePosition,
	Shake = shake,
	Facing = facing,
	Later = function(seconds: number, run: () -> ())
		table.insert(later, { At = TimeCore.GameClock + seconds, Run = run })
	end,
	Footfall = footfall,
	Scrape = scrape,
	HealthShare = healthShare,
}

-- ============================== Moves ==============================

-- `tempo`: how many times as long as authored the server times it (BossesCore.Tempo), so the clip plays at 1 / tempo
-- and its beats land on the warnings.
local function onAttack(boss: TBoss, index: number, from: Vector3, yaw: number, tempo: number)
	local attack = boss.Data.Attacks[index]
	if not attack then return end
	local id = boss.InstanceId
	local now = TimeCore.EnemyClock
	local kit = boss.Kit
	local kind = attack.Kind
	local clip = attack.AnimationName or "Attack"
	EnemiesController.PlayClip(id, clip, { Fade = 0.12, Speed = 1 / tempo })
	aimAt(boss, yaw)
	if RedQueen.Is(boss) and RedQueen.OnAttack(api, boss, attack, from, yaw, tempo) then return end
	if boss.Data.AnimationSet == "Spider" then
		Spider.OnAttack(api, boss, attack, from, yaw, tempo)
		return
	end
	if boss.Data.AnimationSet == "CrystalTRex" and Crystal.OnAttack(api, boss, attack, from, yaw, tempo) then return end

	local moveSounds = Tune.MOVE_SOUNDS[clip]
	if moveSounds then
		for _, sound in moveSounds do
			schedule(boss, now + sound.At * tempo, function()
				trexSounds.Play(sound.Cue, bonePosition(boss, sound.Bone) or from, boss.InstanceId)
			end)
		end
	end

	if kind == "Dive" then
		boss.CrackOwed = Tune.CRACK_STEP
		boss.CrackSteps = 0
		schedule(boss, now + kit.DiveUnder - Tune.SHIELD_DIVE, function()
			boss.IsShieldUnder = true
		end)
		-- Out of sight once it is under: the clip ends there, and its last frame is not held.
		schedule(boss, now + kit.DiveUnder, function()
			local here = EnemiesController.GetCFrame(id)
			local under = (here or bodyFrame(from, yaw)) - UP * Tune.UNDER_DEPTH
			EnemiesController.Drive(id, function()
				return under
			end)
			EnemiesController.SetBuried(id, true)
			boss.IsBuried = true
		end)
		-- The floor heaving where it goes down into it, harder each time; under its feet if nothing is there.
		local floor, normal, color = floorUnder(from + Vector3.new(math.sin(yaw), 0, math.cos(yaw)) * Tune.SINK_AHEAD)
		if not floor then
			floor, normal, color = floorUnder(from)
		end
		if not floor then return end

		-- One cue carries all three heaves at these moments.
		trexSounds.Play("Sink", floor, boss.InstanceId)
		for i, delay in { 0.3, 0.7, 1.1 } do
			schedule(boss, now + delay, function()
				local size = Tune.SINK_SIZES[i]
				trexFx.Sink(floor, normal, color, size)
				shake(floor, Tune.CATCH, size)
			end)
		end
		return
	end

	if kind == "Summon" then
		-- The voice builds before the jaws open on the roar.
		schedule(boss, now + attack.Delay - trexSounds.Lead("RoarShort"), function()
			trexSounds.Play("RoarShort", headOf(boss, from), boss.InstanceId)
		end)
		schedule(boss, now + attack.Delay, function()
			local head = headOf(boss, from)
			shake(head, Tune.ROAR)
			local floor, _, color = floorUnder(from)
			trexFx.Roar(function()
				local headNow, jaw = bonePosition(boss, "Head"), bonePosition(boss, "Jaw")
				if not headNow or not jaw then return nil, nil end
				local ahead = facing(boss)
				return jaw + ahead * Tune.MOUTH_AHEAD, (ahead * 2 + (jaw - headNow).Unit).Unit
			end, Tune.ROAR_SECONDS, floor, color, Tune.ROAR_REACH)
		end)
		return
	end

	if kind == "Charge" then
		-- A line off its front is turned onto first, and the wind-up takes over as the turn ends.
		EnemiesController.StopClip(id, "ChargeTurn", 0.1)
		EnemiesController.StopClip(id, "ChargeTurnR", 0.1)
		-- The wind-up: a foot pawing the floor back twice, a snort out of the nose each time.
		for _, delay in { 0.35, 0.75 } do
			schedule(boss, now + delay * tempo - trexSounds.Lead("Snort"), function()
				trexSounds.Play("Snort", headOf(boss, from), boss.InstanceId)
			end)
			schedule(boss, now + delay * tempo, function()
				local ahead = facing(boss)
				footfall(boss, "r", Tune.PAW_STRENGTH, Tune.STEP)
				scrape(boss, "ToeR", -ahead)
				local head = bonePosition(boss, "Head")
				if head then trexFx.Snort(head + ahead * Tune.NOSE_AHEAD - UP * Tune.NOSE_DOWN, ahead) end
			end)
		end
		return
	end

	-- The tail's arc is drawn through the whole swing, the blow in the middle of it.
	if attack.AnimationName == "TailSweep" then
		schedule(boss, now + (attack.Delay - Tune.SWEEP_LEAD) * tempo, function()
			trexFx.Sweep(function()
				return bonePosition(boss, "Tail3")
			end, Tune.SWEEP_SECONDS * tempo)
		end)
		-- One swing whose whoosh peaks on the blow.
		schedule(boss, now + attack.Delay * tempo - trexSounds.Lead("TailSweep"), function()
			trexSounds.Play("TailSweep", bonePosition(boss, "Tail3") or from, boss.InstanceId)
		end)
	end

	-- The maw opens ahead of the bite and shuts on it.
	if attack.AnimationName == "Chomp" then
		schedule(boss, now + attack.Delay * tempo - trexFx.MawOpenSeconds, function()
			local here = EnemiesController.GetCFrame(id)
			local base = if here then here.Position else from
			local ahead = facing(boss)
			trexFx.Maw(base + ahead * Tune.MAW_AHEAD + UP * Tune.MAW_HEIGHT, ahead)
		end)
		-- Its snarl builds into the jaws shutting on the blow.
		schedule(boss, now + attack.Delay * tempo - trexSounds.Lead("Bite"), function()
			trexSounds.Play("Bite", bonePosition(boss, "Jaw") or from, boss.InstanceId)
		end)
	end

	-- A Slam round its body, once or on each beat; a Quake's beats grow to its last.
	local beats = attack.Beats or { attack.Delay }
	for i, beat in beats do
		local isLast = i == #beats
		schedule(boss, now + beat * tempo, function()
			local name = attack.AnimationName
			if name == "Chomp" then
				local jaw = bonePosition(boss, "Jaw") or from
				trexFx.Bite(jaw, facing(boss))
				shake(jaw, Tune.BITE)
			elseif name == "TailSweep" then
				local tail = bonePosition(boss, "Tail3")
				if tail then shake(tail, Tune.SWEEP) end
			elseif attack.IsVolley then
				local back = bonePosition(boss, "Chest") or from
				trexFx.Launch(back + UP * Tune.LAUNCH_LIFT)
				trexSounds.Play("SpineLaunch", back, boss.InstanceId)
				shake(back, Tune.SHAKE_LOOSE)
			else
				-- Stomp and Quake land on alternate feet (left, right, left), read off the clips; the Quake's last
				-- beat sends its ring out along the floor as far and as fast as the server's.
				local side = if name == "Stomp" or i % 2 == 0 then "r" else "l"
				local isQuake = #beats > 1
				local size = if isQuake then Tune.QUAKE_SIZES[i] or 1 else 1
				stamp(boss, side, size, if isQuake then Tune.QUAKE[i] or Tune.STOMP else Tune.STOMP)
				local here = EnemiesController.GetCFrame(id)
				if isQuake and isLast and attack.FinisherRadius and attack.FinisherSpeed and here then
					trexFx.Wave(here.Position, attack.FinisherRadius, attack.FinisherSpeed, Tune.QUAKE_WAVE)
					trexSounds.Play("QuakeWave", here.Position, boss.InstanceId)
				end
			end
		end)
	end
end

-- It breaks off the move it is in: what that still had coming, what it had in the air and its cues go as they do when
-- it falls (release), and its clip blends into what it does next. What it left on the floor stays.
local function onBreakOff(boss: TBoss)
	table.clear(boss.Timeline)
	trexSounds.FadeOut(boss.InstanceId, Tune.LET_GO_SOUND_SECONDS)
	trexFx.LetGo()
	if boss.Data.AnimationSet == "Spider" then
		spiderFx.LetGo()
		Spider.BreakOff(boss)
	end
	if RedQueen.Is(boss) then RedQueen.BreakOff(boss) end
	EnemiesController.StopMoves(boss.InstanceId)
	EnemiesController.Drive(boss.InstanceId, nil)
end

-- The run: drawn along its line at `speed`, held at its end until the skid takes it.
local function onChargeRun(boss: TBoss, from: Vector3, to: Vector3, speed: number)
	local id = boss.InstanceId
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	local direction = if length > 1e-3 then flat / length else Vector3.zAxis
	local yaw = math.atan2(direction.X, direction.Z)
	local startedAt = TimeCore.EnemyClock
	EnemiesController.StopClip(id, "ChargeWindup", 0.08)
	EnemiesController.StopClip(id, "ChargeTurn", 0.08)
	EnemiesController.StopClip(id, "ChargeTurnR", 0.08)
	EnemiesController.PlayClip(id, "Charge", { Fade = 0.08, IsLooped = true, Speed = speed / boss.Kit.ChargeSpeed })
	boss.StepClock.Charge = 0
	EnemiesController.Drive(id, function(now: number): CFrame?
		local traveled = math.min((now - startedAt) * speed, length)
		return bodyFrame(from:Lerp(to, if length > 0 then traveled / length else 1), yaw)
	end)
end

-- The skid: the run (`speed`) bled off over SkidStop, feet scraping, then the catch.
local function onSkid(boss: TBoss, from: Vector3, to: Vector3, speed: number)
	local id = boss.InstanceId
	local kit = boss.Kit
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local room = flat.Magnitude
	local here = EnemiesController.GetCFrame(id)
	local yaw = if here then yawOf(here) else 0
	local direction = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local startedAt = TimeCore.EnemyClock
	EnemiesController.StopClip(id, "Charge", 0.12)
	EnemiesController.PlayClip(id, "Skid", { Fade = 0.08 })
	EnemiesController.Drive(id, function(now: number): CFrame?
		local elapsed = now - startedAt
		if elapsed >= kit.SkidLength then return nil end
		local slid = math.min(BossesCore.SkidDistance(speed, kit.SkidStop, elapsed), room)
		return bodyFrame(from + direction * slid, yaw)
	end)

	-- Both feet tear the floor up while it slides, and land hard as they catch. The scrape is one cue as long as the
	-- slide.
	trexSounds.Play("Skid", from, boss.InstanceId)
	for i = 0, 5 do
		schedule(boss, startedAt + i * kit.SkidStop / 6, function()
			for _, name in { "ToeL", "ToeR" } do
				scrape(boss, name, direction)
			end
			if i == 0 then shake(from, Tune.SKID) end
		end)
	end
	schedule(boss, startedAt + 0.9, function()
		footfall(boss, "l", Tune.CATCH_STRENGTH, Tune.CATCH)
	end)
	schedule(boss, startedAt + Tune.PANT_AT, function()
		if boss.TurnedAt >= startedAt then return end
		trexSounds.Play("SkidPant", headOf(boss, to), boss.InstanceId)
	end)
end

-- Where a turn on the spot (EBossMoves) starts from where the body is drawn, and how far round it goes: the server's
-- turn `delta` (its side) put right by how far the drawn yaw is off, so it ends on the server's yaw, the same way
-- round.
local function turnFrom(here: CFrame, from: Vector3, to: Vector3, delta: number): (number, number)
	local startYaw = yawOf(here)
	local off = math.atan2(to.X - from.X, to.Z - from.Z) - startYaw - delta
	return startYaw, delta + math.atan2(math.sin(off), math.cos(off))
end

-- The turn: braced on the spot, yawed at an even rate onto the next line, on the clip for its side.
local function onTurn(boss: TBoss, from: Vector3, to: Vector3, delta: number)
	boss.TurnedAt = TimeCore.EnemyClock
	local id = boss.InstanceId
	local here = EnemiesController.GetCFrame(id)
	if not here then return end
	local startYaw, turn = turnFrom(here, from, to, delta)
	local position = here.Position
	local turnLength = boss.Kit.TurnLength
	local startedAt = TimeCore.EnemyClock
	EnemiesController.StopClip(id, "Skid", 0.1)
	EnemiesController.PlayClip(id, if turn >= 0 then "ChargeTurn" else "ChargeTurnR", { Fade = 0.1 })
	-- Its feet scraping round, the tail swung out and whipped back: one cue as long as the turn.
	trexSounds.Play("ChargeTurn", position, boss.InstanceId)
	EnemiesController.Drive(id, function(now: number): CFrame?
		local u = math.min((now - startedAt) / turnLength, 1)
		return bodyFrame(position, startYaw + turn * u)
	end)
	local along = if turn >= 0 then here.RightVector else -here.RightVector
	for _, delay in { 0.15, 0.5 } do
		schedule(boss, startedAt + delay, function()
			for _, name in { "ToeL", "ToeR" } do
				scrape(boss, name, along)
			end
		end)
	end
end

-- A step round on the spot (BossesCore.TURNS): its clip for the side and size, the body yawed along the clip's own
-- curve. The head comes round with a snort, each foot lands with its footfall and the last one heaviest, and the
-- foot it pivots on throws grit as the other swings.
local function onSpotTurn(boss: TBoss, from: Vector3, to: Vector3, delta: number)
	local id = boss.InstanceId
	local here = EnemiesController.GetCFrame(id)
	local animationSet = BossesCore.TurnSet(boss.Data, EnemiesController.BossStates[id] or 0)
	local angle, clip = BossesCore.TurnClip(animationSet, delta)
	if not here or not angle or not clip then return end
	local spec = BossesCore.TURNS[animationSet][angle]
	local startYaw, turn = turnFrom(here, from, to, delta)
	local position = here.Position
	local startedAt = TimeCore.EnemyClock
	EnemiesController.PlayClip(id, clip, { Fade = Tune.TURN_FADE })
	EnemiesController.Drive(id, function(now: number): CFrame?
		local elapsed = now - startedAt
		if elapsed >= spec.Length then return nil end
		return bodyFrame(position, startYaw + turn * BossesCore.TurnShare(animationSet, angle, elapsed))
	end)

	if boss.Data.AnimationSet == "CrystalTRex" then Crystal.OnSpotTurn(api, boss, angle, turn, animationSet) end
	-- The puff on the snort's own beat.
	trexSounds.Play("Snort", headOf(boss, position), id)
	schedule(boss, startedAt + trexSounds.Lead("Snort"), function()
		local head, neck = bonePosition(boss, "Head"), bonePosition(boss, "Neck3")
		if not head or not neck then return end
		local flat = Vector3.new(head.X - neck.X, 0, head.Z - neck.Z)
		if flat.Magnitude < 1e-3 then return end
		local ahead = flat.Unit
		trexFx.Snort(head + ahead * Tune.NOSE_AHEAD - UP * Tune.NOSE_DOWN, ahead)
	end)
	local isLeft = turn >= 0
	local along = if isLeft then here.RightVector else -here.RightVector
	for i, step in spec.Steps do
		-- The right-hand clip is the left-hand one mirrored: its feet are swapped.
		local side = if isLeft == (step.Side == "L") then "l" else "r"
		local pivot = if side == "l" then "ToeR" else "ToeL"
		local isLast = i == #spec.Steps
		schedule(boss, startedAt + step.Lift + (step.At - step.Lift) * Tune.TURN_GRIT_AT, function()
			scrape(boss, pivot, along)
		end)
		schedule(boss, startedAt + step.At, function()
			if isLast then
				footfall(boss, side, Tune.CATCH_STRENGTH, Tune.CATCH)
			else
				footfall(boss, side, Tune.STEP_STRENGTH, Tune.STEP)
			end
		end)
	end
end

-- Up through the floor at `to`: the floor erupting, the hardest shake, then pulling itself together, its bones
-- knocking into place.
local function onRise(boss: TBoss, to: Vector3, yaw: number)
	local id = boss.InstanceId
	local kit = boss.Kit
	local startedAt = TimeCore.EnemyClock
	local frame = bodyFrame(to, yaw)
	EnemiesController.StopClip(id, "DiveSink", 0)
	EnemiesController.SetBuried(id, false)
	boss.IsBuried = false
	EnemiesController.PlayClip(id, "DiveRise", { Fade = 0 })
	EnemiesController.Drive(id, function(now: number): CFrame?
		if now - startedAt >= kit.DiveRiseLength + kit.ReassembleLength then return nil end
		return frame
	end)
	local isCrystal = boss.Data.AnimationSet == "CrystalTRex"
	local lead = if isCrystal then Crystal.DiveBurstLead() else trexSounds.Lead("Rise")
	schedule(boss, startedAt + kit.DiveRiseImpact - lead, function()
		if isCrystal then
			Crystal.DiveBurst(boss, floorUnder(to) or to)
		else
			trexSounds.Play("Rise", floorUnder(to) or to, boss.InstanceId)
		end
	end)
	schedule(boss, startedAt + kit.DiveRiseImpact, function()
		boss.IsShieldUnder = false
		local floor, normal, color = floorUnder(to)
		boss.ShieldFloor = floor
		shake(floor or to, Tune.RISE)
		if floor then trexFx.Rise(floor, normal, color) end
	end)
	schedule(boss, startedAt + 0.82, function()
		footfall(boss, "l", Tune.CATCH_STRENGTH, Tune.CATCH)
	end)
	-- The reassemble's cue is as long as its clip: the pieces knocking in build to the head snapping home at 1 s.
	schedule(boss, startedAt + kit.DiveRiseLength, function()
		EnemiesController.PlayClip(id, "Reassemble", { Fade = 0.1 })
		trexSounds.Play("Reassemble", bonePosition(boss, "Chest") or (to + UP * Tune.BOSS_CHEST), boss.InstanceId)
	end)
	for _, delay in Tune.RATTLES do
		schedule(boss, startedAt + kit.DiveRiseLength + delay, function()
			local chest = bonePosition(boss, "Chest")
			if not chest then return end
			trexFx.Rattle(chest)
			shake(chest, Tune.SHAKE_LOOSE)
		end)
	end
end

-- One glowing step of the crack at `point`, running `along`; at its head (every BURROW_EVERY step of a run) the floor
-- heaved up as well.
local function crackStep(boss: TBoss, point: Vector3, along: Vector3, number: number, isHead: boolean)
	local floor, normal, color = floorUnder(point)
	if not floor then return end
	trexFx.Crack(floor, normal, color, along)
	if isHead then trexFx.Burrow(floor, normal, color, along) end
	if number % Tune.CRACK_SHAKE_EVERY == 0 then shake(floor, Tune.STEP) end
	local now = TimeCore.EnemyClock
	if now - boss.CrackHeardAt < Tune.CRACK_SOUND_SECONDS then return end
	boss.CrackHeardAt = now
	trexSounds.Play("Crack", floor, boss.InstanceId)
end

-- One leg of the crack it runs under the floor, glowing step by step from `from` to `to` over `seconds`, its head
-- heaving the floor every `burrowEvery` step (BURROW_EVERY when nil): its steps carried on from the last leg, so they
-- stay CRACK_STEP apart round its bends.
local function onCrack(boss: TBoss, from: Vector3, to: Vector3, seconds: number, burrowEvery: number?)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	if length < 1e-3 then return end
	local direction = flat / length
	local side = direction:Cross(UP)
	local startedAt = TimeCore.EnemyClock

	local at = boss.CrackOwed
	while at <= length do
		local share = at / length
		local number = boss.CrackSteps + 1
		boss.CrackSteps = number
		local point = from:Lerp(to, share) + side * ((math.random() * 2 - 1) * Tune.CRACK_JITTER)
		local isHead = number % (burrowEvery or Tune.BURROW_EVERY) == 0
		schedule(boss, startedAt + seconds * share, function()
			crackStep(boss, point, direction, number, isHead)
		end)
		at += Tune.CRACK_STEP
	end
	boss.CrackOwed = at - length
end

-- Caught up with its target: the crack shoots on ahead of them to where it comes up, tearing the floor open as it goes,
-- and lands with a jolt as their circle shows.
local function onDart(boss: TBoss, from: Vector3, to: Vector3, seconds: number)
	local landsAt = TimeCore.EnemyClock + seconds
	boss.DartLandsAt = landsAt
	onCrack(boss, from, to, seconds, Tune.DART_BURROW_EVERY)
	schedule(boss, landsAt, function()
		local floor = floorUnder(to)
		if floor then shake(floor, Tune.DART) end
	end)
end

-- The crack stopped under `to`, the warning's circle round it: the floor there heaving harder each time and splitting
-- from the middle out to the circle's edge over `seconds`, until it bursts up. After a dart, from when it lands.
local function onSurface(boss: TBoss, index: number, to: Vector3, seconds: number)
	local attack = boss.Data.Attacks[index]
	local radius = if attack then attack.Radius else nil
	local floor, normal, color = floorUnder(to)
	if not radius or not floor then return end
	local now = TimeCore.EnemyClock
	local startedAt = math.max(now, boss.DartLandsAt)
	local left = seconds - (startedAt - now)

	for i, share in Tune.HEAVES do
		schedule(boss, startedAt + left * share, function()
			local size = Tune.HEAVE_SIZES[i]
			trexFx.Sink(floor, normal, color, size)
			boss.CrackHeardAt = TimeCore.EnemyClock
			trexSounds.Play("Crack", floor, boss.InstanceId)
			shake(floor, Tune.CATCH, size)
		end)
	end

	local count = math.max(math.floor(radius / Tune.CRACK_STEP), 1)
	local turn = math.random() * 2 * math.pi
	for spoke = 1, Tune.SPLIT_SPOKES do
		local spread = spoke + (math.random() * 2 - 1) * Tune.SPLIT_SPREAD
		local angle = turn + spread / Tune.SPLIT_SPOKES * 2 * math.pi
		local bend = (math.random() * 2 - 1) * Tune.SPLIT_BEND / count
		local point = floor
		for i = 1, count do
			local along = Vector3.new(math.sin(angle), 0, math.cos(angle))
			point += along * Tune.CRACK_STEP
			angle += bend
			local share = Tune.SPLIT_FROM + (Tune.SPLIT_TO - Tune.SPLIT_FROM) * i / count
			local stepAt = point + along:Cross(UP) * ((math.random() * 2 - 1) * Tune.CRACK_JITTER * 0.5)
			-- Numbered across the spokes, so their shakes take turns rather than land together.
			local number = (i - 1) * Tune.SPLIT_SPOKES + spoke
			schedule(boss, startedAt + left * share, function()
				crackStep(boss, stepAt, along, number, false)
			end)
		end
	end
end

-- One spine thrown off its back at its beat, landing on `to` as the warning there resolves.
local function onSpine(boss: TBoss, index: number, to: Vector3, seconds: number)
	local attack = boss.Data.Attacks[index]
	local flight = if attack and attack.Flight then attack.Flight else 0.8
	local startedAt = TimeCore.EnemyClock + math.max(seconds - flight, 0)
	schedule(boss, startedAt, function()
		local here = EnemiesController.GetCFrame(boss.InstanceId)
		local from = if here then here:PointToWorldSpace(Tune.SPINE_FROM) else to + UP * 12
		trexFx.Spine(from, to, flight)
	end)
	schedule(boss, startedAt + flight, function()
		trexSounds.Play("SpineLand", to, boss.InstanceId)
		shake(to, Tune.SPINE_LAND)
	end)
end

-- ============================== Shield ==============================

-- Its shield's middle, size and its bursts' colour: a spider's round its body in its red, nil for the kit's own green.
local function shieldCenter(boss: TBoss, here: CFrame): Vector3
	if boss.Data.AnimationSet ~= "Spider" then return here:PointToWorldSpace(Tune.SHIELD_CENTER) end
	if RedQueen.Is(boss) then return RedQueen.ShieldCenter(api, boss) or here.Position end
	return bonePosition(boss, "Abdomen") or here:PointToWorldSpace(Tune.HANG_SHIELD_CENTER)
end

local function shieldSize(boss: TBoss): number
	if RedQueen.Is(boss) then return RedQueen.SHIELD_SIZE end
	return if boss.Data.AnimationSet == "Spider" then Tune.HANG_SHIELD_SIZE else Tune.SHIELD_SIZE
end

local function shieldColor(boss: TBoss): Color3?
	return if boss.Data.AnimationSet == "Spider" then RED else nil
end

-- The Red Queen's guards are her young, on the run all round her: nothing ties them to her (four cords would sweep the
-- arena behind her swings), and one gone takes its light with it.
local function followYoung(boss: TBoss, guardIds: { number })
	for id in boss.Young do
		if table.find(guardIds, id) then continue end
		local at = boss.Young[id]
		boss.Young[id] = nil
		if at ~= Vector3.zero then RedQueen.OnYoungGone(at) end
	end
	for _, id in guardIds do
		boss.Young[id] = boss.Young[id] or Vector3.zero
	end
end

local function setBeams(boss: TBoss, guardIds: { number })
	local isSilk = boss.Data.AnimationSet == "Spider"
	local anchor = boss.Anchor
	if not anchor then
		anchor = Instance.new("Attachment")
		anchor.Name = "BossBeamAnchor"
		anchor.Parent = Workspace.Terrain
		boss.Anchor = anchor
	end

	local keep: { [number]: boolean } = {}
	for _, guardId in guardIds do
		keep[guardId] = true
		if boss.Beams[guardId] then continue end
		local from = Instance.new("Attachment")
		from.Name = "GuardBeam"
		from.Parent = Workspace.Terrain
		-- A sac's line is the silk kit's own (its strand), plain white while that kit is not in the place.
		local silk = if isSilk then spiderFx.SilkBeam() else nil
		local beam = silk or Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = anchor
		if not silk then
			-- Straight, so the motes trexFx flows along it lie on it.
			beam.Color = if isSilk then ColorSequence.new(SILK) else ColorSequence.new(PALE_GREEN, GREEN)
			beam.LightEmission = if isSilk then 0.3 else 1
			beam.LightInfluence = if isSilk then 0.6 else 0
			beam.FaceCamera = true
			beam.Transparency = NumberSequence.new(0.1)
		end
		beam.Width0 = if isSilk then Tune.SILK_WIDTH else Tune.BEAM_WIDTH
		beam.Width1 = if isSilk then Tune.SILK_WIDTH else Tune.BEAM_WIDTH * 1.6
		beam.Parent = from
		-- The kit's fine thread draws a sac's line when it is in the place (a cord with a pulse running down it),
		-- between this Beam's ends: the Beam then only carries them.
		local isDrawn = isSilk
			and spiderFx.Tether(guardId, function()
				if not from.Parent then return nil, nil end
				return anchor.WorldPosition, from.WorldPosition
			end)
		if isDrawn then beam.Transparency = NumberSequence.new(1) end
		local here = EnemiesController.GetCFrame(guardId)
		boss.Beams[guardId] = {
			Beam = beam,
			From = from,
			Phase = math.random(),
			Owed = 0,
			LaidAt = TimeCore.EnemyClock,
			At = if here then here.Position else nil,
		}
		if isSilk then Spider.OnSacLaid(api, boss, guardId) end
	end

	for guardId, entry in boss.Beams do
		if keep[guardId] then continue end
		entry.From:Destroy()
		boss.Beams[guardId] = nil
		-- A guard falling snaps its beam: a burst where it stood, bone thrown off it. Its kill has usually taken its
		-- body already, so it is where it last stood; a sac's web is let go even with no spot (never left standing).
		local here = EnemiesController.GetCFrame(guardId)
		local at = if here then here.Position else entry.At
		if isSilk and not at then spiderFx.SacGone(guardId) end
		if not at then continue end
		local chest = at + UP * (if isSilk then Tune.SAC_CHEST else Tune.GUARD_LIGHT.Y)
		if not isSilk then trexSounds.Play("BeamSnap", chest) end
		if isSilk then
			Spider.OnSacGone(guardId, chest)
		else
			trexFx.Snap(chest)
		end
	end
end

-- `total` 0 with the boss itself for its only guard: its shield is up with nothing to kill for it (BossService's
-- sendBareShield).
local function onShield(boss: TBoss, guardIds: { number }, total: number)
	local holders = if total > 0 then guardIds else {}
	boss.Guards = holders
	boss.ShieldTarget = #guardIds > 0
	if RedQueen.Is(boss) then
		followYoung(boss, holders)
	else
		setBeams(boss, holders)
	end
	BossController.OnShield:Fire(boss.InstanceId, #guardIds, total)
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	if boss.ShieldTarget and not boss.Shield then
		local color = shieldColor(boss)
		boss.Shield = bossShield.New(shieldKind(boss.Data))
		if not here then return end
		local center = shieldCenter(boss, here)
		-- Round the bubble's middle, at the feet's height; a spider's floats, with no foot.
		if boss.Data.AnimationSet ~= "Spider" then
			boss.ShieldFloor = floorUnder(Vector3.new(center.X, here.Position.Y, center.Z))
		end
		-- The T-Rex's shield sounds are every shielded boss's, the Spider Queen's brood included.
		trexFx.SetBare(RedQueen.Is(boss))
		trexFx.ShieldUp(center, color, if RedQueen.Is(boss) then RedQueen.SHIELD_BURST else nil)
		trexFx.SetBare(false)
		trexSounds.Play("ShieldUp", center)
		shake(center, Tune.SHAKE_LOOSE)
	elseif not boss.ShieldTarget and boss.Shield and here then
		-- It shatters: neon shards and a burst as big as the bubble.
		local center = shieldCenter(boss, here)
		trexFx.SetBare(RedQueen.Is(boss))
		trexFx.ShieldBreak(
			center,
			shieldSize(boss) / 2,
			shieldColor(boss),
			if RedQueen.Is(boss) then RedQueen.SHIELD_BURST else nil
		)
		trexFx.SetBare(false)
		trexSounds.Play("ShieldBreak", center)
		shake(here.Position, Tune.STOMP)
	end
end

-- The silk from each of a spider's sacs up to its body on its line: shot down from the body to the sac as it is laid.
local function stepSilk(boss: TBoss, now: number)
	if next(boss.Beams) == nil then return end
	local body = bonePosition(boss, "Thorax")
	local anchor = boss.Anchor
	if anchor and body then anchor.WorldPosition = body end
	local enemyNow = TimeCore.EnemyClock
	for guardId, entry in boss.Beams do
		local guard = EnemiesController.GetCFrame(guardId)
		local beam = entry.Beam
		beam.Enabled = guard ~= nil and body ~= nil
		if guard then entry.At = guard.Position end
		if not guard or not body then continue end
		local left = 1 - math.clamp((enemyNow - entry.LaidAt) / Spider.LAY_SECONDS, 0, 1)
		entry.From.WorldPosition = body:Lerp(guard.Position + UP * Tune.SAC_TOP, 1 - left * left)
		beam.Width0 = Tune.SILK_WIDTH * (1 + 0.25 * math.sin(now * 5 + entry.Phase * 7))
	end
end

local function stepShield(boss: TBoss, dt: number, now: number)
	local isSpider = boss.Data.AnimationSet == "Spider"
	if isSpider then stepSilk(boss, now) end
	local dived = if boss.IsShieldUnder then 1 else 0
	boss.ShieldUnder += math.clamp(dived - boss.ShieldUnder, -dt / Tune.SHIELD_DIVE, dt / Tune.SHIELD_DIVE)
	local shield = boss.Shield
	if not shield then return end
	local target = if boss.ShieldTarget then 1 else 0
	boss.ShieldAlpha += math.clamp(target - boss.ShieldAlpha, -dt / Tune.SHIELD_FADE, dt / Tune.SHIELD_FADE)
	local here = EnemiesController.GetCFrame(boss.InstanceId)
	if boss.ShieldAlpha <= 0 or not here then
		if not boss.ShieldTarget then
			bossShield.Drop(shield)
			boss.Shield = nil
		end
		return
	end

	local hit = math.max(1 - (now - boss.ShieldHitAt) / Tune.SHIELD_HIT_SECONDS, 0)
	local breathe = math.sin(now * 2.4) * Tune.SHIELD_BREATHE
	-- The body jumps far under the floor in one frame as its dive ends: the shield stays where it went in.
	local at = if boss.IsBuried and boss.ShieldAt then boss.ShieldAt else here.Rotation + shieldCenter(boss, here)
	boss.ShieldAt = at
	local under = boss.ShieldUnder * boss.ShieldUnder * (3 - 2 * boss.ShieldUnder)
	local shown = 1 - under
	local sunk = UP * (under * Tune.SHIELD_DIVE_DEPTH)
	local size = shieldSize(boss) * (1 + breathe + hit * Tune.SHIELD_HIT_SWELL) * (1 - under * Tune.SHIELD_DIVE_SHRINK)
	-- It comes up and goes in a flash; a dive only takes it out of sight.
	local flash = math.max(hit, (1 - boss.ShieldAlpha) * 0.8)
	bossShield.Step(shield, now, size, at - sunk, boss.ShieldAlpha * shown, flash)

	local floor = boss.ShieldFloor
	if floor and boss.ShieldTarget and boss.ShieldUnder == 0 then
		trexFx.ShieldRim(Vector3.new(at.X, floor.Y, at.Z), Tune.SHIELD_SIZE / 2, dt)
	end
	-- (Where each of a Red Queen's young last stood: its body is gone before the shield's word is.)
	for id in boss.Young do
		local young = EnemiesController.GetCFrame(id)
		if young then boss.Young[id] = young.Position end
	end
	-- A spider's sacs are tied by its silk (stepSilk), not beams.
	if isSpider then return end

	local anchor = boss.Anchor
	-- A dive thins them out as it takes the shield down, their ends going with it.
	local chest = (if boss.IsBuried then at.Position else here.Position + UP * Tune.BOSS_CHEST) - sunk
	if anchor then anchor.WorldPosition = chest end
	for guardId, entry in boss.Beams do
		local guard = EnemiesController.GetCFrame(guardId)
		local beam = entry.Beam
		beam.Enabled = guard ~= nil and shown > 0
		if not guard then continue end
		entry.At = guard.Position
		local light = EnemiesController.BoneOf(guardId, "Body")
		local from = if light then light.Position else guard:PointToWorldSpace(Tune.GUARD_LIGHT)
		entry.From.WorldPosition = from
		entry.Phase += dt
		local shiver = 1 + Tune.BEAM_SHIVER * math.sin(now * Tune.BEAM_SHIVER_RATE + entry.Phase * 7)
		beam.Width0 = Tune.BEAM_WIDTH * shiver * shown
		beam.Width1 = Tune.BEAM_WIDTH * 1.6 * shown
		if boss.ShieldUnder > 0 then continue end
		entry.Owed = trexFx.BeamFlow(from, chest, entry.Phase, dt, entry.Owed)
	end
end

-- ============================== Steps ==============================

-- A footfall on every step its walk or run passes this frame, read off where the clip is.
local function stepGait(boss: TBoss, clip: string, steps: { number }, strength: number, preset: { number })
	local trackNow = EnemiesController.GetTrack(boss.InstanceId, clip)
	if not trackNow or not trackNow.IsPlaying or trackNow.WeightCurrent < 0.5 then
		boss.StepClock[clip] = nil
		return
	end

	local position = trackNow.TimePosition
	local last = boss.StepClock[clip]
	boss.StepClock[clip] = position
	if not last then return end
	for i, stepAt in steps do
		local crossed = if position >= last
			then stepAt > last and stepAt <= position
			else stepAt > last or stepAt <= position
		if crossed then footfall(boss, if i == 1 then "l" else "r", strength, preset) end
	end
end

-- ============================== Its health ==============================

-- A quarter of its health gone: the full flash, bone bursting off where the player's shots go in (its chest for
-- anybody else's), the crunch and its cry, the view shaken, and the recoil (poseHurts) started.
local function hurt(boss: TBoss)
	local id = boss.InstanceId
	local here = EnemiesController.GetCFrame(id)
	if not here or boss.IsBuried or BossIntroController.IsPlaying() or Live.IsOn then return end
	-- His armor breaking is the blow of its own that moves him: never both at once.
	if boss.Data.AnimationSet == "CrystalTRex" and Crystal.IsDown(boss) then return end

	EnemiesController.Flash(id)
	local at = WeaponController.BossContact(id) or bonePosition(boss, "Chest") or (here.Position + UP * Tune.BOSS_CHEST)
	if Giant.Is(boss) then
		Giant.Hurt(api, boss, at)
		return
	end
	if boss.Data.AnimationSet == "Spider" then
		spiderFx.Shatter(at, if RedQueen.Is(boss) then RedQueen.SHELL else nil)
		spiderSounds.Play("Shatter", at)
		-- A take a quarter, in order: the first quarter gone plays the first.
		spiderSounds.PlayTake("Hurt", Tune.QUARTERS - boss.Quarters, headOf(boss, here.Position), boss.InstanceId)
	else
		trexFx.Shatter(at)
		trexSounds.Play("Shatter", at)
		trexSounds.Play("Hurt", headOf(boss, here.Position), boss.InstanceId)
	end
	shake(at, Tune.HURT)

	-- The body's left is its frame's +X (it faces its model's +Z).
	local root = selfRoot
	local shooter = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	boss.HurtSide = if (shooter - here.Position):Dot(here.XVector) > 0 then -1 else 1
	boss.HurtAt = TimeCore.EnemyClock
end

-- Each quarter of its health the server says is gone, once; a blow taking several at once is one.
local function stepQuarters(boss: TBoss)
	local share = healthShare(boss)
	if not share then return end

	local quarters = math.ceil(share * Tune.QUARTERS - 1e-6)
	-- Its shield goes up as a quarter goes, but the last.
	if not boss.Shield and quarters > 1 and share * Tune.QUARTERS - (quarters - 1) < Tune.SHIELD_READY_QUARTER then
		bossShield.Ready(shieldKind(boss.Data), 0)
	end
	local was = boss.Quarters
	boss.Quarters = quarters
	-- The last quarter going is its fall, which has its own.
	if was > 0 and quarters < was and quarters > 0 then hurt(boss) end
end

-- Dead (or cleared): the move it was in the middle of goes with it. What it still had coming is dropped, its cues ease
-- out, and what rides its body or is still in the air fades where it is (trexFx / spiderFx LetGo, as the server takes
-- its warnings back). Its fall's own effects come after this.
local function release(boss: TBoss)
	if boss.IsDead then return end
	boss.IsDead = true
	table.clear(boss.Timeline)
	trexSounds.FadeOut(boss.InstanceId, Tune.LET_GO_SOUND_SECONDS)
	trexFx.LetGo()
	if boss.Data.AnimationSet == "Spider" then
		spiderFx.LetGo()
		Spider.BreakOff(boss)
	end
	if RedQueen.Is(boss) then RedQueen.Release(boss) end
	if boss.Data.AnimationSet == "CrystalTRex" then Crystal.Release(boss, boss.IsTaken) end
	if Giant.Is(boss) then Giant.Release(boss) end
end

local function forget(boss: TBoss)
	if boss.Shield then bossShield.Drop(boss.Shield) end
	for _, entry in boss.Beams do
		entry.From:Destroy()
	end
	if boss.Anchor then boss.Anchor:Destroy() end
	bosses[boss.InstanceId] = nil
end

-- The boss the run's way leads to, once all it breaks and throws is built (its AnimationSet).
local warmedFor = ""

-- Built a little a frame long before he comes: made by the blow that needs it, it holds the frame he bursts out in.
local function warmNext()
	local coming = nextBoss.Of()
	-- The tutorial brings its T-Rex itself, whatever the run's next boss would be.
	local set = if storyRun.IsOn() then "TRex" elseif coming then coming.AnimationSet else nil
	local isHere = next(bosses) ~= nil
	local isRed = coming ~= nil and coming.Boss ~= nil and coming.Boss.Swings and set ~= "TRex"
	-- A Queen's silk waits out the run's opening and landing, its dearest seconds: 3 ms of a phone's every frame there.
	if (isRed or set == "Spider") and not isHere and CutsceneController.IsPlaying() then return end
	if isRed then
		if warmedFor ~= "RedQueen" and RedQueen.Warm(isHere) then warmedFor = "RedQueen" end
		return
	end
	if set == "Spider" then
		if warmedFor ~= set and spiderFx.WarmAhead(isHere) and spiderFx.WarmFloor() then warmedFor = set end
		return
	end
	if coming and coming.Boss and coming.Boss.Giant and set ~= warmedFor then
		if Giant.Warm(coming) then warmedFor = set end
		return
	end
	if set == warmedFor or (set ~= "TRex" and set ~= "CrystalTRex") then return end
	if not trexFx.WarmFloor() then return end
	if set == "CrystalTRex" and not (creatureFx.WarmFloor() and Crystal.Warm()) then return end
	warmedFor = set
end

local function update(dt: number)
	local now = TimeCore.EnemyClock
	local clock = os.clock()
	local enemyDt = math.max(now - lastEnemyClock, 0)
	local hasRedQueen = false
	-- The server holds the match through a boss's intro and tells clients only the scale (TimeCore.IsCutscene is the
	-- server's), so the intro playing here is what says real time.
	-- So does the scene of a giant's death.
	local isEnding = giantEnding.IsPlaying()
	local isIntro = BossIntroController.IsPlaying() or Live.IsOn or isEnding
	local introPace = if isEnding then giantEnding.Pace() else BossIntroController.Pace()
	for instanceId, boss in bosses do
		trexFx.SetBare(boss.Data.AnimationSet == "CrystalTRex")
		local timeline = boss.Timeline
		while timeline[1] and timeline[1].At <= now do
			local entry = table.remove(timeline, 1) :: { At: number, Run: () -> () }
			entry.Run()
		end

		stepShield(boss, dt, clock)
		if not EnemiesController.Bosses[instanceId] then
			release(boss)
			if not boss.Shield then forget(boss) end
			continue
		end
		-- Killed, its rig still falling: nothing of its fight goes on.
		if boss.IsDead then continue end

		stepQuarters(boss)
		if Giant.Is(boss) then
			Giant.Step(api, boss, if isIntro then dt * introPace else enemyDt, isIntro)
			boss.LastCFrame = EnemiesController.GetCFrame(instanceId) or boss.LastCFrame
			continue
		end
		if boss.Data.AnimationSet == "Spider" then Spider.Step(api, boss) end
		if RedQueen.Is(boss) and not Live.IsOn then
			hasRedQueen = true
			RedQueen.Step(api, boss, enemyDt)
		end
		if boss.Data.AnimationSet == "CrystalTRex" then
			if not Live.IsOn then Crystal.Step(api, boss) end
			stepGait(boss, "HeartWalk", Crystal.HEART_STEPS, Tune.RUN_STRENGTH, Tune.RUN_STEP)
		end
		local kit = boss.Kit
		stepGait(boss, "Walk", kit.WalkSteps, Tune.STEP_STRENGTH, Tune.STEP)
		stepGait(boss, "Charge", kit.ChargeSteps, Tune.RUN_STRENGTH, Tune.RUN_STEP)
		local here = EnemiesController.GetCFrame(instanceId)
		if here then boss.LastCFrame = here end
	end
	trexFx.SetBare(false)
	if not hasRedQueen then RedQueen.StepAfter(enemyDt) end

	local fxDt = if isIntro then dt * introPace else math.max(now - lastEnemyClock, 0)
	lastEnemyClock = now
	fxClock += fxDt
	local fxScale = if isIntro then introPace else TimeCore.TimeScale * TimeCore.EnemyTimeScale
	local root = selfRoot
	local passedAt, passedStrength = trexFx.Update(fxDt, fxClock, fxScale, if root then root.Position else nil)
	-- The intro's camera has its own jolts.
	if passedAt and not isIntro then shake(passedAt, Tune.WAVE_PASS, passedStrength) end
	spiderFx.Update(fxDt, fxClock, fxScale)
	warmNext()
	bossLaunch.Update(dt, TimeCore.TimeScale)
	Crystal.StepShared()
	Giant.StepShared(fxDt, isIntro, introPace)
	trexSounds.Update()
	Execution.Step(api)
	-- After the scenes have told it where each body's limbs are this frame.
	clawFx.Update(fxClock, fxScale)

	local gameNow = TimeCore.GameClock
	for i = #later, 1, -1 do
		local entry = later[i]
		if entry.At > gameNow then continue end
		table.remove(later, i)
		entry.Run()
	end

	-- Every boss known to the renderer is followed, moves or none: its steps land from the first.
	for instanceId in EnemiesController.Bosses do
		track(instanceId)
	end
end

-- The recoil written over each bone the clip has just posed, from PreSimulation: the Animator poses the rig before
-- it, every frame, so the pose never adds up.
local function poseHurts()
	local now = TimeCore.EnemyClock
	for _, boss in bosses do
		local elapsed = now - boss.HurtAt
		if elapsed > Tune.HURT_SECONDS then continue end
		local model = EnemiesController.GetModel(boss.InstanceId)
		if not model then continue end

		local bases, written = boss.HurtBase, boss.HurtWritten
		local hurtPose: { { Bone: string, Pitch: number, Yaw: number, Lag: number } } = if boss.Data.AnimationSet
				== "Spider"
			then Spider.HURT_POSE
			else Tune.HURT_POSE
		for _, turn in hurtPose do
			local bone = boneOf(model, turn.Bone)
			if not bone then continue end
			local t = elapsed - turn.Lag
			local amount = if t > 0
				then math.exp(-Tune.HURT_DAMPING * t) * math.sin(Tune.HURT_FREQUENCY * t) * Tune.HURT_PEAK
				else 0
			-- A bone no clip keys keeps what was written last frame: start from what was under it then.
			local current = bone.Transform
			local base = if current == written[bone] then bases[bone] or current else current
			local pose = base * CFrame.Angles(turn.Pitch * amount, turn.Yaw * amount * boss.HurtSide, 0)
			bases[bone] = base
			written[bone] = pose
			bone.Transform = pose
		end
	end
end

-- ============================== Wiring ==============================

ServerNetworkBosses.Move.On(
	function(instanceId: number, move: number, index: number, from: Vector3, to: Vector3, value: number, tempo: number)
		local boss = track(instanceId)
		-- A move sent before its death that lands after it is not played.
		if not boss or boss.IsDead then return end
		if Giant.Is(boss) then
			Giant.OnMove(api, boss, move, index, from, to, value, tempo)
			return
		end
		trexFx.SetBare(boss.Data.AnimationSet == "CrystalTRex")
		if move == EBossMoves.Attack then
			onAttack(boss, index, from, value, tempo)
		elseif move == EBossMoves.BreakOff then
			onBreakOff(boss)
		elseif move == EBossMoves.SprayOver then
			Spider.OnSprayOver(api, boss, from, tempo)
		elseif move == EBossMoves.ChargeRun then
			onChargeRun(boss, from, to, value)
		elseif move == EBossMoves.Skid then
			onSkid(boss, from, to, value)
		elseif move == EBossMoves.ChargeTurn then
			onTurn(boss, from, to, value)
		elseif move == EBossMoves.Turn then
			onSpotTurn(boss, from, to, value)
		elseif move == EBossMoves.DiveRise then
			onRise(boss, to, value)
		elseif move == EBossMoves.Crack then
			onCrack(boss, from, to, value)
		elseif move == EBossMoves.Dart then
			onDart(boss, from, to, value)
		elseif move == EBossMoves.Surface and boss.Data.Attacks[index] then
			onSurface(boss, index, to, value)
		elseif move == EBossMoves.Spine then
			local attack = boss.Data.Attacks[index]
			if boss.Data.AnimationSet == "Spider" and attack and attack.Reach then
				Spider.OnSpray(api, boss, to, value)
			elseif boss.Data.AnimationSet == "Spider" and attack then
				Spider.OnGlob(api, boss, attack, to, value, tempo)
			elseif boss.Data.AnimationSet == "CrystalTRex" and attack then
				Crystal.OnRain(api, boss, attack, to, value)
			else
				onSpine(boss, index, to, value)
			end
		elseif move == EBossMoves.Leap and boss.Data.Attacks[index] then
			Spider.OnLeap(api, boss, boss.Data.Attacks[index], from, to, value)
		elseif move == EBossMoves.Drop and boss.Data.Attacks[index] then
			Spider.OnDrop(api, boss, to, value)
		elseif move == EBossMoves.Hatch then
			Spider.OnHatch(api, to, value == 1)
		elseif move == EBossMoves.Webbed then
			Spider.OnCaught(tempo, value)
		elseif move == EBossMoves.WebWind then
			Spider.OnWebWind(api, boss, value)
		elseif move == EBossMoves.Pace then
			EnemiesController.SetWalkPace(instanceId, value)
		elseif move == EBossMoves.YoungPace then
			EnemiesController.SetWalkPace(math.round(tempo), value)
		elseif RedQueen.Is(boss) then
			RedQueen.OnMove(api, boss, move, index, from, to, value, tempo)
		else
			Crystal.OnMove(api, boss, move, index, from, to, value, tempo)
		end
		trexFx.SetBare(false)
	end
)

-- A boss that is already gone (killed mid scene) still has its scene told off: Execution keeps what it needs.
ServerNetworkBosses.Execution.On(
	function(instanceId: number, player: Player?, stage: number, spot: Vector3, value: number)
		Execution.OnStage(track(instanceId), player, stage, spot, value)
	end
)

ServerNetworkBosses.Shield.On(function(instanceId: number, guardIds: { number }, total: number)
	local boss = track(instanceId)
	if boss then onShield(boss, guardIds, total) end
end)

-- Every blow its shield turns: the bubble swells, and a ring lands on its skin on the side this view sees.
ServerNetworkBosses.ShieldHit.On(function(instanceId: number)
	local boss = bosses[instanceId]
	if not boss then return end
	boss.ShieldHitAt = os.clock()
	local here = EnemiesController.GetCFrame(instanceId)
	if not here or not boss.ShieldTarget then return end
	local center = shieldCenter(boss, here)
	local radius = shieldSize(boss) / 2
	local eye = Workspace.CurrentCamera.CFrame.Position
	trexFx.ShieldHit(center, radius, eye, shieldColor(boss))

	-- Heard on the side of the bubble this view sees, where its ring lands.
	if boss.ShieldHitAt - boss.ShieldSoundAt < Tune.SHIELD_HIT_SOUND_GAP then return end
	boss.ShieldSoundAt = boss.ShieldHitAt
	local toEye = eye - center
	local skin = if toEye.Magnitude > 1e-3 then center + toEye.Unit * radius else center
	trexSounds.Play("ShieldHit", skin)
end)

-- Run over: the body flies as the server threw it, and the screen takes the blow.
ServerNetworkBosses.Knocked.On(function(velocity: Vector3)
	local root, humanoid = selfRoot, selfHumanoid
	if not root or not humanoid or Steer.IsUnmoved then return end
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	-- With a giant's tide up it is lava all round: thrown up, never off the platform.
	local walking = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = if DeepController.Platforms()
		then Vector3.new(walking.X, velocity.Y, walking.Z)
		else velocity
	CameraController.Shake(Tune.RUN_OVER[1], 4 * Tune.RUN_OVER[2] / Tune.SWINGS, Tune.RUN_OVER[2])
end)

-- A spider's sac shot: what is in it squirts back at this view, and its strings twang.
EnemiesController.OnEnemyDamaged:Connect(function(instanceId: number, _, _, at: Vector3)
	for _, boss in bosses do
		if boss.Data.AnimationSet ~= "Spider" or not boss.Beams[instanceId] then continue end
		spiderFx.SacHit(instanceId, at, Workspace.CurrentCamera.CFrame.Position)
	end
end)

-- A story scene has cut to its end: everything of its fight goes with the picture, and nothing of its kill is drawn.
EnemiesController.OnBodyTaken:Connect(function(instanceId: number)
	local boss = track(instanceId)
	if not boss then return end
	boss.IsTaken = true
	release(boss)
end)

-- Its fall: the overkill's burst and its bones flying whatever killed it, then the floor taking its weight as it lands
-- (its Death clip) and its soul leaving the pile.
EnemiesController.OnEnemyKilled:Connect(function(instanceId: number, _, _, _, chest: Vector3)
	local boss = bosses[instanceId]
	if not boss then return end
	release(boss)
	if boss.IsTaken then return end
	if Giant.Is(boss) then
		Giant.OnKilled(api, boss, chest)
		return
	end
	local enemyData = ENEMIES[boss.Data.Id]
	if enemyData then EnemyImpacts.EmitOverkill(enemyData, chest, EnemiesCore.AimShape(enemyData), nil) end
	local isSpider = boss.Data.AnimationSet == "Spider"
	-- Thrown out of the world (Utils/bossLaunch): it is not here to fall.
	if EmotesController.IsLaunching() then
		(if isSpider then spiderSounds else trexSounds).Play("DeathCry", chest)
		shake(chest, Tune.FALL)
		return
	end
	if not isSpider then trexFx.Shatter(chest) end
	-- The burst, its cry and its body coming apart, all on the killing blow (the cry's short build comes after it).
	local sounds = if isSpider then spiderSounds else trexSounds
	if isSpider then spiderSounds.Play("Burst", chest) end
	sounds.Play("Shatter", chest)
	sounds.Play("DeathCry", chest)
	sounds.Play("Collapse", chest)
	shake(chest, Tune.STOMP)
	local last = boss.LastCFrame
	if not last then return end
	local kit = boss.Kit
	if isSpider then Spider.OnDeath(api, last, chest, kit.DeathDown) end
	-- Game time, not enemy time: the body is no longer an enemy and falls through a freeze.
	table.insert(later, {
		At = TimeCore.GameClock + kit.DeathDown,
		Run = function()
			local floor, normal, color = floorUnder(last.Position)
			sounds.Play("Fall", floor or last.Position)
			shake(floor or last.Position, Tune.FALL)
			if floor and not isSpider then trexFx.Fall(floor, normal, color, last, Tune.SOUL_SECONDS) end
		end,
	})
	table.insert(later, {
		At = TimeCore.GameClock + (if isSpider then Tune.SPIDER_SETTLE_AT else Tune.SETTLE_AT),
		Run = function()
			sounds.Play("DeathSettle", last.Position)
		end,
	})
end)

-- A mega dap's hands are on their way to each other: every boss standing has its way out made ready (bossLaunch).
EmotesController.OnPaired:Connect(function(pair)
	if pair.Luck ~= EDapLuck.Mega then return end
	for instanceId in EnemiesController.Bosses do
		local here = EnemiesController.GetCFrame(instanceId)
		if here then bossLaunch.Ready(pair.Middle, here.Position) end
	end
end)

BossController.OnStart = function()
	DebugInfoController.Track("PROJECTILES", trexFx.SpinesInAir)
	DebugInfoController.Track("PROJECTILES", Crystal.Count)
	RunService.PreRender:Connect(frameLabel("BossController1", update))
	RunService.PreSimulation:Connect(frameLabel("BossController2", poseHurts))
end

BossController.OnCharacterAdded = function(character)
	Execution.OnBody(character)
end :: TCharacterEvents.OnCharacterAdded

BossController.OnPlayerDisconnected = function(player: Player)
	Execution.OnPlayerGone(player)
end :: TPlayerEvents.OnPlayerDisconnected

BossController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	selfRoot = character.HumanoidRootPart
	selfHumanoid = character.Humanoid
end :: TCharacterEvents.OnCharacterAdded

BossController.OnSelfCharacterRemoving = function()
	selfRoot = nil
	selfHumanoid = nil
end

return Ignis.Register(BossController)
