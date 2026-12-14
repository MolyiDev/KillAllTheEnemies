-- A boss's intro (Bosses.Intro), played for everyone every time a boss arrives while the server holds the match:
-- its Intro clip at full speed whatever the held clock, its camera shots in the boss's own frame
-- (BossesCore.INTRO_SHOTS) with their handheld drift and impact jolts, a grade, the letterbox and the title card, and
-- its beats thrown in the house look: the T-Rex's walk-in, stomp, roar and bite (the delivered scene's), the Giant
-- Spider's descent on its thread, landing, sharpening, its rear-up and screech, its blades' slam and its jaws' snap. Each boss's look is its STYLES entry.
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
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local clearView = require(script.Parent.Parent.Utils.clearView)
local trexFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.trexFx)
local trexSounds = require(script.Parent.Parent.Utils.trexSounds)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local spiderSounds = require(script.Parent.Parent.Utils.spiderSounds)
local spiderLegs = require(script.Parent.Parent.Utils.spiderLegs)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkBosses = Network.Server.Bosses

local LocalPlayer = Players.LocalPlayer
local ENEMIES = DataCore.Enemies.ById
local create = vide.create
local source = vide.source
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local GREEN = Color3.fromRGB(90, 255, 140)
local TITLE_INK = Color3.fromRGB(10, 40, 20)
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
	-- The title card: in at this clock, the name punching down from this scale, the line and subtitle after it.
	TITLE_AT = 10.05,
	TITLE_SCALE = 1.3,
	TITLE_IN = 0.6,
	SUBTITLE_AFTER = 0.25,
	SWEEP_SECONDS = 2.2,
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
	-- Seconds before its end the Intro clip gives way to the idle. Its last frame is the Idle's at IdleAt, so with the
	-- Idle started that far back the two are one motion and the switch (blended, EnemiesController) has nothing to hide.
	SETTLE_FADE = 0.3,
	-- The music clears room for the stomp, the roar and the chomp, since a sound is heard against the second before
	-- it: down to this share from this long before the stomp, back this long after the chomp (clock seconds).
	MUSIC_DUCK = 0.2,
	MUSIC_DOWN_BEFORE = 1,
	MUSIC_DOWN_SECONDS = 0.8,
	MUSIC_UP_AFTER = 0.4,
	MUSIC_UP_SECONDS = 2.5,
})

-- Each boss's look over its intro: its handheld wander, its grade (clock, value[, ease]) with the tint swung to its peak
-- round PeakAt, and its title card's colours and moment.
type TStyle = {
	Handheld: { { any } },
	Saturation: { { any } },
	Contrast: { { any } },
	TintCalm: Color3,
	TintPeak: Color3,
	PeakAt: number,
	PeakWidth: number,
	TitleAt: number,
	Glow: Color3,
	Ink: Color3,
	Line: Color3,
	Subtitle: Color3,
}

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
		Glow = GREEN,
		Ink = TITLE_INK,
		Line = Color3.fromRGB(120, 255, 160),
		Subtitle = Color3.fromRGB(200, 230, 210),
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
		Glow = RED,
		Ink = Color3.fromRGB(45, 6, 4),
		Line = Color3.fromRGB(255, 110, 90),
		Subtitle = Color3.fromRGB(240, 210, 205),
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

type TPlaying = {
	InstanceId: number,
	Data: TData.TEnemy,
	Intro: TData.TEnemyBossIntro,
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
}

local BossIntroController = {}

-- An intro is on screen.
BossIntroController.IsPlaying = source(false)

local playing: TPlaying? = nil
-- The boss round and map the next boss was last looked up for (warmNextBoss).
local warmedRound = 0
local warmedMap = ""
-- What the overlay draws: the bars in (0 to 1), the black (0 to 1), the white flash, the title's time since it came
-- in (negative before), the boss's name and subtitle.
local bars = source(0)
local black = source(0)
local flash = source(0)
local titleAge = source(-1)
local titleText = source("")
local subtitleText = source("")
-- The title card's colours, the boss's (TStyle).
local titleGlow = source(GREEN)
local titleInk = source(TITLE_INK)
local lineColor = source(Color3.fromRGB(120, 255, 160))
local subtitleColor = source(Color3.fromRGB(200, 230, 210))
-- The overlay stays up after the intro while the black and the bars go (os.clock it ended at).
local isOverlayUp = source(false)
local endedAt = -math.huge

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
		if playing ~= intro or intro.Clock > Tune.ROAR_UNTIL then return nil, nil end
		local head, jaw = bone(intro, "Head"), bone(intro, "Jaw")
		if not head or not jaw then return nil, nil end
		local forward = intro.Stage.ZVector
		return jaw + forward * Tune.MOUTH_AHEAD, (forward * 2 + (jaw - head).Unit).Unit
	end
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
		done.Inhale = true
		local teeth = head:PointToWorldSpace(Tune.TEETH)
		trexSounds.Play("Inhale", teeth)
		local floor, _, color = floorUnder(teeth)
		trexFx.Inhale(function()
			if playing ~= intro then return nil, nil end
			local now = boneFrame(intro, "Head")
			if not now then return nil, nil end
			return now:PointToWorldSpace(Tune.TEETH), now.ZVector
		end, Tune.INHALE_UNTIL - Tune.INHALE_FROM, floor, color)
	end
end

-- The T-Rex's beats, each thrown once when the clock passes it.
local function trexBeats(intro: TPlaying, clock: number)
	local data = intro.Intro
	local done = intro.Done
	local stomp, roar, chomp = data.Stomp :: number, data.Roar :: number, data.Chomp :: number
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

	if not done.MusicUp and clock >= chomp + Tune.MUSIC_UP_AFTER then
		done.MusicUp = true
		MusicController.Duck(1, Tune.MUSIC_UP_SECONDS)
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

	if clock >= Tune.ROAR_FROM and clock <= Tune.ROAR_UNTIL then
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

local function beats(intro: TPlaying, clock: number)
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
	EnemiesController.StopClip(intro.InstanceId, "Intro", 0.25)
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
	-- Back in while the black lifts off the player's own view.
	UiFade.SetHidden(false)
	titleAge(-1)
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
	local left = intro.Intro.Length - clip
	if track and left <= Tune.SETTLE_FADE then
		intro.Track = nil
		intro.Done.Settle = true
		EnemiesController.StopClip(intro.InstanceId, "Intro", Tune.SETTLE_FADE)
		local idle = EnemiesController.PlayClip(
			intro.InstanceId,
			"Idle",
			{ Fade = Tune.SETTLE_FADE, IsLooped = true, IsUnscaled = true }
		)
		if idle then idle.TimePosition = intro.Intro.IdleAt - math.max(left, 0) end
	elseif track then
		if speed ~= intro.Speed then
			intro.Speed = speed
			track:AdjustSpeed(speed)
		end
		if math.abs(track.TimePosition - clip) > 0.06 then track.TimePosition = clip end
	end

	-- A skip throws nothing more on its way to black.
	if not intro.SkippedAt then beats(intro, clock) end
	intro.Jolt = math.max(intro.Jolt - dt * Tune.JOLT_DECAY, 0)
	flash(math.max(flash() - dt * Tune.FLASH_FADE, 0))
	bars(math.min(elapsed / Tune.BARS_SECONDS, 1))
	local style = intro.Style
	titleAge(clock - style.TitleAt)
	local data = intro.Intro
	local fade = math.clamp(1 - (data.End - clock) / Tune.FADE_OUT, 0, 1)
	local skippedAt = intro.SkippedAt
	if skippedAt then fade = math.max(fade, math.clamp((os.clock() - skippedAt) / Tune.SKIP_FADE, 0, 1)) end
	black(fade)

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
	if (clock >= data.End or fade >= 1) and not intro.IsEnding then
		intro.IsEnding = true
		task.defer(finish, intro)
	end
	return cframe, fov + intro.Jolt * Tune.JOLT_FOV
end

-- The letterbox's bars as drawn, each a share of the screen's height (the skip plate rides the bottom one).
local function barShare(): number
	return Tune.BARS * (1 - (1 - bars()) ^ 3)
end

-- `startedAt`: when the server's hold began, as near as this side knows (the event's arrival), so the view is handed
-- back as the match lets go even when the rig was late.
local function begin(instanceId: number, enemyData: TData.TEnemy, stage: CFrame, startedAt: number)
	local kit = enemyData.Boss :: TData.TEnemyBoss
	local shots = BossesCore.INTRO_SHOTS[enemyData.AnimationSet]
	if not shots then return end

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "BossIntroGrade"
	grade.Parent = Lighting
	local focus = Instance.new("DepthOfFieldEffect")
	focus.Name = "BossIntroFocus"
	focus.InFocusRadius = Tune.FOCUS_RADIUS
	focus.NearIntensity = Tune.NEAR_BLUR
	focus.FarIntensity = Tune.FAR_BLUR
	focus.Parent = Lighting

	local style = STYLES[enemyData.AnimationSet] or STYLES.TRex
	local intro: TPlaying = {
		InstanceId = instanceId,
		Data = enemyData,
		Intro = kit.Intro,
		Style = style,
		Shots = shots,
		Stage = stage,
		Frame = BossesCore.IntroFrame(stage, kit.Intro),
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
			Reaches = { 0, kit.UnderRadius },
			FloorY = stage.Position.Y,
		},
		Shot = 0,
	}
	playing = intro
	-- The match is held: a body caught falling would hang where it is through every shot.
	EnemiesController.ClearCorpses()
	titleText(kit.Title)
	titleGlow(style.Glow)
	titleInk(style.Ink)
	lineColor(style.Line)
	subtitleColor(style.Subtitle)
	-- Spaced out, as delivered.
	subtitleText(table.concat(string.split(kit.Subtitle, ""), " "))
	EnemiesController.Drive(instanceId, function()
		return stage
	end)
	intro.Track = EnemiesController.PlayClip(
		instanceId,
		"Intro",
		{ Fade = 0, IsUnscaled = true, Priority = Enum.AnimationPriority.Action4 }
	)
	BossIntroController.IsPlaying(true)
	CutsceneController.Begin(barShare)
	-- Every screen's UI fades out as the bars slide in.
	UiFade.SetHidden(true)
	CameraController.Script(cameraStep)
end

-- The letterbox, the flashes, the black and the title card.
local function overlay()
	local font = Theme.Font
	local function shown(): number
		return math.clamp(titleAge() / Tune.TITLE_IN, 0, 1)
	end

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

	return create("ScreenGui")({
		Name = "BossIntro",
		ResetOnSpawn = false,
		-- The bars cross the whole screen, a phone's notch side included.
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = 50,
		Enabled = function()
			return BossIntroController.IsPlaying() or isOverlayUp()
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
		create("Frame")({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.74),
			Size = UDim2.fromScale(0.7, 0.2),
			BackgroundTransparency = 1,
			ZIndex = 7,
			create("UIScale")({
				Scale = function()
					local u = shown()
					return Tune.TITLE_SCALE + (1 - Tune.TITLE_SCALE) * (1 - (1 - u) ^ 3)
				end,
			}),
			create("TextLabel")({
				Name = "Name",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromScale(1, 0.62),
				BackgroundTransparency = 1,
				FontFace = font.Display,
				TextScaled = true,
				Text = titleText,
				TextColor3 = Color3.new(1, 1, 1),
				TextTransparency = function()
					return 1 - shown()
				end,
				ZIndex = 7,
				create("UIStroke")({
					Color = titleInk,
					Thickness = 3,
					Transparency = function()
						return 1 - shown()
					end,
				}),
				create("UIGradient")({
					Color = function()
						local glow = titleGlow()
						return ColorSequence.new({
							ColorSequenceKeypoint.new(0, glow),
							ColorSequenceKeypoint.new(0.5, glow:Lerp(Color3.new(1, 1, 1), 0.85)),
							ColorSequenceKeypoint.new(1, glow),
						})
					end,
					Offset = function()
						local u = math.clamp(titleAge() / Tune.SWEEP_SECONDS, 0, 1)
						return Vector2.new(-1 + 2 * ease("InOut", u), 0)
					end,
				}),
			}),
			create("Frame")({
				Name = "Line",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.7),
				Size = function()
					local u = math.clamp((titleAge() - Tune.SUBTITLE_AFTER) / Tune.TITLE_IN, 0, 1)
					return UDim2.new(0.55 * (1 - (1 - u) ^ 4), 0, 0, 2)
				end,
				BackgroundColor3 = lineColor,
				BorderSizePixel = 0,
				ZIndex = 7,
			}),
			create("TextLabel")({
				Name = "Subtitle",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0.78),
				Size = UDim2.fromScale(1, 0.2),
				BackgroundTransparency = 1,
				FontFace = font.Bold,
				TextScaled = true,
				Text = subtitleText,
				TextColor3 = subtitleColor,
				TextTransparency = function()
					return 1 - math.clamp((titleAge() - Tune.SUBTITLE_AFTER) / Tune.TITLE_IN, 0, 1)
				end,
				ZIndex = 7,
			}),
		}),
	})
end

ServerNetworkBosses.Intro.On(function(instanceId: number, dataId: number, position: Vector3, yaw: number)
	local enemyData = ENEMIES[dataId]
	if not enemyData or not enemyData.Boss then return end
	if playing then finish(playing) end
	local stage = CFrame.new(position) * CFrame.Angles(0, yaw, 0)

	-- Its rig comes off the renderer's queue within a frame or two of its arrival.
	local waitedFrom = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(frameLabel("BossIntroController1", function()
		local hasRig = EnemiesController.GetModel(instanceId) ~= nil
		if not hasRig and os.clock() - waitedFrom < Tune.RIG_WAIT then return end
		connection:Disconnect()
		begin(instanceId, enemyData, stage, waitedFrom)
	end))
end)

CutsceneController.OnSkipped:Connect(function()
	local intro = playing
	if not intro or intro.SkippedAt then return end
	intro.SkippedAt = os.clock()
end)

-- The next boss's sounds are fetched a wave or more before it comes, so its intro's first cues land on their beats.
-- The boss round is the one HudController's NEXT BOSS strip names.
local function warmNextBoss()
	local round = if MatchController.BossWayRound > 0 then MatchController.BossWayRound else RoundCore.BOSS_EVERY
	local mapName = MatchController.MapName
	if round == warmedRound and mapName == warmedMap then return end
	warmedRound = round
	warmedMap = mapName
	local boss = RoundCore.GetBoss(round, mapName, ENEMIES, EnemiesCore.HasModel)
	if boss then warmAssets.Boss(boss.Id) end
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
	MatchController.OnChanged:Connect(warmNextBoss)
	warmNextBoss()
end

return Ignis.Register(BossIntroController)
