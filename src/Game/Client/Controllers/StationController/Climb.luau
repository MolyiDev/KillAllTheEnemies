-- The escape's pod leaving the planet, scene 12's first shot (PlanTutorial.md): up out of the clouds on its fire with
-- the commander in it, the planet falling away under it, the lens riding ahead of its door and coming down to the
-- photo's window; and the pod's shaking and its drive for as long as the scene is in it.
-- What is asked by a time here (At, Planet, Rattle, Ride, Late, Sway) is a plain function of it, in the cabin's frame
-- (its door toward -Z, its floor at y = 0), so a scene run on to anywhere looks as one watched to there. The drive
-- (New, Step) is what burns, flies past and is heard.
-- A plain module: Escape makes the drive and steps it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local Curve = require(script.Parent.Curve)
-- Through PlayerScripts, the copies that run.
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local ease = Curve.Ease

local Climb = {}

-- The shot's seconds: Escape's T.WINDOW is this long after its T.CUT_SPACE.
Climb.SECONDS = 3.4

local Flame = houseFire.Flame

local Tune = table.freeze({
	-- The pod comes up into the frame from this far under it, as scene 11's went out of the top of its own.
	RISE = 30,
	RISE_FOR = 0.75,
	-- The planet's middle from the pod: its ground's radius (Planet.RADIUS) and the pod's height over it, by seconds of
	-- the shot and on at DRIFT studs a second from its LAST one. It lies one way from first to last (WAY), so the pod
	-- goes straight up off it and it stands still on the stars: turned about the pod as it climbed, the pod read as
	-- bent over to fly level with the ground (the user's, 2026-12-21).
	RADIUS = 984,
	DRIFT = 9,
	WAY = Vector3.new(0.12, -math.sin(math.rad(36)), math.cos(math.rad(36))).Unit,
	-- The pod stands on that line, its fire down it, for as long as the fire is seen; coasting then, it bows over this
	-- far, from TIP_FROM to TIP_TO (seconds of the shot), until its window looks down at the world it left. One slow
	-- turn, still settling as the shot through the commander's eyes opens on it.
	TIP = math.rad(54),
	TIP_FROM = 2.6,
	TIP_TO = 6.4,
	-- The climb's own side of the planet, turned about the line to the pod: its oceans and clouds behind the pod. The
	-- shots through the commander's eyes keep theirs; the cut between them looks the other way.
	SIDE = CFrame.Angles(0, math.pi, 0),
	-- How far the ground turns under them over the climb (radians), and on at this rate: from the very place the pod stood
	-- (Planet.Topped), and hardly, for they go straight up off it.
	TURN = math.rad(0.8),
	TURN_RATE = math.rad(0.25),
	-- The clouds it opens in and tears out of by CLOUDS_FOR: this many a second, and at once on its first frame.
	CLOUDS_FOR = 0.42,
	CLOUDS = 90,
	CLOUDS_AT_ONCE = 60,
	-- The air's streaks: this many, until AIR_FOR, down past it at this speed.
	STREAKS = 16,
	AIR_FOR = 1.7,
	AIR_SPEED = 260,
	-- The jet and what is shed under it (a second at full drive).
	JET = table.freeze({ Jet = 70, JetShade = 30, Heart = 18, Tail = 74, TailShade = 34, Soot = 16, Embers = 22 }),
	-- Its hull's heat out of the air, cooled over HEAT_FOR.
	HEAT = 0.4,
	HEAT_FOR = 2.4,
	LIGHT = 0.35,
	LIGHT_RANGE = 26,
	-- The shaking at full (studs, radians): a rattle and a slower heave under it, at these cycles a second.
	RATTLE = 0.15,
	RATTLE_HZ = 6.2,
	HEAVE = 0.26,
	HEAVE_HZ = 1.7,
	TILT = math.rad(1.6),
	-- A bump now and then: one a stretch of BUMP_EVERY seconds, anywhere in its first part, ringing down.
	BUMP = 0.3,
	BUMP_EVERY = 1.35,
	BUMP_FALL = 4.2,
	BUMP_HZ = 2.6,
	-- The lens's share of it; how late the body and what is held take it (seconds), and their share.
	RIDE = 0.45,
	BODY_LATE = 0.07,
	HEAD_LATE = 0.13,
	HELD_LATE = 0.1,
	HELD = 0.8,
})

-- The lens by seconds of the shot: its eye and what it looks at (the cabin's frame), its field of view. It ends on the
-- window's own first lens (At's `last`).
local EYE = table.freeze({
	{ 0, Vector3.new(-9, 13, -15) },
	{ 0.9, Vector3.new(-10, 12, -17.5) },
	{ 1.9, Vector3.new(-8, 14.5, -17.5) },
}) :: Curve.TKeys
local LOOK = table.freeze({
	{ 0, Vector3.new(0, -8, 3) },
	{ 0.9, Vector3.new(0.5, -1.5, 3) },
	{ 1.9, Vector3.new(0.5, 1.5, 1) },
}) :: Curve.TKeys
local FOV = table.freeze({ { 0, 80 }, { 0.9, 74 }, { 1.9, 64 } }) :: Curve.TKeys
-- Tipped with the climb, level by the window (radians).
local ROLL = table.freeze({ { 0, 0.16 }, { 0.9, 0.11 }, { 2.2, 0.03 }, { Climb.SECONDS, 0 } }) :: Curve.TKeys
-- The pod's door turned to the lens (radians), so its rider is seen from the first, and square again by the window.
local YAW = table.freeze({ { 0, 0.62 }, { 1.2, 0.46 }, { 2.7, 0.06 }, { Climb.SECONDS, 0 } }) :: Curve.TKeys
local HEIGHT = table.freeze({
	{ 0, 90 },
	{ 0.7, 150 },
	{ 1.8, 230 },
	-- Low enough for its rim to stay in the frame until the lens comes down to the window; the rest is climbed unseen.
	{ 2.6, 290 },
	{ Climb.SECONDS, 365 },
	{ 4, 470 },
	{ 5.2, 850 },
	{ 6.4, 887 },
	{ 8, 901.4 },
}) :: Curve.TKeys

-- ============================== By a time

-- The lens `age` seconds into the shot, on to `last` (the window's first eye, look and field of view), and how far the
-- pod is off its place (under it still, its door turned to the lens), and the lens's roll.
function Climb.At(
	age: number,
	last: { Eye: Vector3, Look: Vector3, Fov: number }
): (Vector3, Vector3, number, CFrame, number)
	local u = ease((age - 1.5) / (Climb.SECONDS - 1.5))
	local eye = (Curve.At(EYE, age) :: Vector3):Lerp(last.Eye, u)
	local look = (Curve.At(LOOK, age) :: Vector3):Lerp(last.Look, u)
	local fov = Curve.At(FOV, age)
	local under = 1 - math.clamp(age / Tune.RISE_FOR, 0, 1)
	local off = CFrame.new(0, -Tune.RISE * under * under * under, 0) * CFrame.Angles(0, Curve.At(YAW, age), 0)
	return eye, look, fov + (last.Fov - fov) * u, off, Curve.At(ROLL, age)
end

-- The planet's middle `age` seconds in, from the pod.
function Climb.Planet(age: number): Vector3
	local height = Curve.At(HEIGHT, age) + math.max(age - HEIGHT[#HEIGHT][1], 0) * Tune.DRIFT
	return Tune.WAY * (Tune.RADIUS + height)
end

-- How far the pod still stands back from its last attitude, its window down on the planet (radians about its own X):
-- all of TIP while it climbs, straight up off it.
function Climb.Upright(age: number): number
	return Tune.TIP * (1 - ease(Curve.Span(age, Tune.TIP_FROM, Tune.TIP_TO)))
end

-- How it is turned about its middle, `axis` its own; `isClimb`: as the climb sees it (SIDE).
function Climb.Turned(age: number, axis: Vector3, isClimb: boolean): CFrame
	local u = math.clamp(age / Climb.SECONDS, 0, 1)
	local angle = Tune.TURN * (1 - (1 - u) * (1 - u)) + age * Tune.TURN_RATE
	return (if isClimb then Tune.SIDE else CFrame.identity) * CFrame.fromAxisAngle(axis, angle)
end

-- A smooth wander about 0, about 1 at its most, `hz` turns a second.
local function wander(t: number, hz: number, seed: number): number
	return math.noise(t * hz + 0.37, seed * 7.31) * 1.9
end

-- The bump ringing at `t`: thrown at a moment of its own in each stretch, up or down.
local function bump(t: number): number
	local at = 0
	local now = math.floor(t / Tune.BUMP_EVERY)
	for index = now - 1, now do
		local roll = math.noise(index * 3.17 + 0.5, 11.7) + 0.5
		local age = t - (index + math.clamp(roll, 0, 1) * 0.6) * Tune.BUMP_EVERY
		if age <= 0 then continue end
		local way = if (index % 3) == 1 then -0.7 else 1
		at += way * math.exp(-Tune.BUMP_FALL * age) * math.sin(2 * math.pi * Tune.BUMP_HZ * age)
	end
	return at
end

-- The slow part of the shaking at `t`: what a body and a held thing feel.
local function heave(t: number): Vector3
	return Vector3.new(
		wander(t, Tune.HEAVE_HZ, 1) * Tune.HEAVE * 0.5,
		wander(t, Tune.HEAVE_HZ * 1.13, 2) * Tune.HEAVE + bump(t) * Tune.BUMP,
		wander(t, Tune.HEAVE_HZ * 0.87, 3) * Tune.HEAVE * 0.4
	)
end

-- The pod's shaking at `t`, `amount` of it.
function Climb.Rattle(t: number, amount: number): CFrame
	if amount <= 0 then return CFrame.identity end
	local quick = Vector3.new(
		wander(t, Tune.RATTLE_HZ, 4) * 0.7,
		wander(t, Tune.RATTLE_HZ * 1.17, 5),
		wander(t, Tune.RATTLE_HZ * 0.91, 6) * 0.5
	) * Tune.RATTLE
	local tilt = Tune.TILT * amount
	-- About its middle: turned about its floor, its window swung.
	return CFrame.new((heave(t) + quick) * amount)
		* CFrame.new(0, 4, 0)
		* CFrame.Angles(
			(wander(t, Tune.HEAVE_HZ, 7) * 0.8 + wander(t, Tune.RATTLE_HZ, 8) * 0.25) * tilt,
			wander(t, Tune.HEAVE_HZ * 0.8, 9) * 0.4 * tilt,
			(wander(t, Tune.HEAVE_HZ * 1.2, 10) + wander(t, Tune.RATTLE_HZ, 12) * 0.25) * tilt
		)
		* CFrame.new(0, -4, 0)
end

-- The lens's share of it.
function Climb.Ride(t: number, amount: number): CFrame
	return CFrame.new(heave(t) * amount * Tune.RIDE)
end

-- How far a thing left behind by the pod's shaking is from its place, `late` seconds behind it.
local function behind(t: number, late: number, amount: number): Vector3
	return (heave(t - late) - heave(t)) * amount
end

function Climb.Late(t: number, amount: number): Vector3
	return behind(t, Tune.HELD_LATE, amount) * Tune.HELD
end

-- The torso's and the head's place off theirs, the head later: the shoulders give, then the neck.
function Climb.Sway(t: number, amount: number): (Vector3, Vector3)
	return behind(t, Tune.BODY_LATE, amount), behind(t, Tune.HEAD_LATE, amount) - behind(t, Tune.BODY_LATE, amount)
end

-- ============================== What burns and flies past

-- Along: how far up its line it is; Clear: its Transparency as last written.
type TStreak = { Part: Part, Angle: number, Reach: number, Along: number, Clear: number }
export type TDrive = {
	Rig: dropPodRig.TRig,
	Folder: Folder,
	Bells: Attachment,
	Jet: { [string]: ParticleEmitter },
	Light: PointLight,
	Cloud: ParticleEmitter,
	Streaks: { TStreak },
	-- Its rattle played, the clouds it opens in thrown, and the air's streaks gone.
	IsHeard: boolean,
	IsIn: boolean,
	IsAirOut: boolean,
	Rates: { [ParticleEmitter]: number },
	Glow: number,
	Bed: Sound?,
	-- The bed's own Volume, and the share of it last written.
	BedVolume: number,
	BedWritten: number,
}

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

-- `isFlat`: the square as it is, not the studded voxel (a streak).
local function newEmitter(name: string, texture: string, parent: Instance, isFlat: boolean?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == houseFire.Sprites.BLOCK and not isFlat then voxels.Dress(emitter) end
	if texture == houseFire.Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.Parent = parent
	return emitter
end

local function newPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = parent
	return part
end

-- The jet locked to the bells as the launch's is (dropPodLaunch), and what the climb leaves behind it: the pod stands
-- and the world goes by, so its tail is thrown down at the climb's own speed.
local function jetOf(bells: Attachment): { [string]: ParticleEmitter }
	local BLOCK = houseFire.Sprites.BLOCK
	local jet: houseFire.TFire = {
		Size = 3.2,
		Life = NumberRange.new(0.12, 0.2),
		Speed = NumberRange.new(26, 42),
		Spread = 14,
		Direction = Enum.NormalId.Bottom,
		Rise = 0,
		Drag = 2,
	}
	local flame = houseFire.Tongue(newEmitter("Jet", BLOCK, bells), jet)
	local shade = houseFire.Shade(newEmitter("JetShade", BLOCK, bells), jet)
	flame.LockedToPart, shade.LockedToPart = true, true
	local heart = newEmitter("Heart", BLOCK, bells)
	heart.Lifetime = NumberRange.new(0.05, 0.08)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 2.6, 1, 1.6 })
	heart.Transparency = numbers({ 0, 0.2, 1, 0.7 })
	heart.Color = ColorSequence.new(Flame.Hot, Flame.Yellow)
	heart.LightEmission = 0.6
	heart.Brightness = 1.6
	heart.LockedToPart = true
	heart.ZOffset = 0.5

	local tail: houseFire.TFire = {
		Size = 3.4,
		Life = NumberRange.new(0.32, 0.55),
		Speed = NumberRange.new(48, 74),
		Spread = 6,
		Direction = Enum.NormalId.Bottom,
		Rise = 0,
		Drag = 0.6,
		Colors = houseFire.LATE_RAMP,
	}
	local fire = houseFire.Tongue(newEmitter("Tail", BLOCK, bells), tail)
	local tailShade = houseFire.Shade(newEmitter("TailShade", BLOCK, bells), tail)
	local soot = houseFire.Soot(newEmitter("Soot", houseFire.Sprites.PUFF, bells), 7)
	soot.EmissionDirection = Enum.NormalId.Bottom
	soot.SpreadAngle = Vector2.new(6, 6)
	soot.Lifetime = NumberRange.new(0.8, 1.2)
	soot.Speed = NumberRange.new(44, 62)
	soot.Drag = 0.4
	soot.Acceleration = Vector3.zero
	local embers = newEmitter("Embers", BLOCK, bells)
	embers.EmissionDirection = Enum.NormalId.Bottom
	embers.SpreadAngle = Vector2.new(20, 20)
	embers.Lifetime = NumberRange.new(0.5, 1)
	embers.Speed = NumberRange.new(30, 66)
	embers.Drag = 0.8
	embers.Size = numbers({ 0, 0.6, 0.7, 0.4, 1, 0 })
	embers.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Flame.Hot),
		ColorSequenceKeypoint.new(0.4, Flame.Amber),
		ColorSequenceKeypoint.new(1, Flame.Red),
	})
	embers.LightEmission = 1
	embers.Brightness = 1.8
	return {
		Jet = flame,
		JetShade = shade,
		Heart = heart,
		Tail = fire,
		TailShade = tailShade,
		Soot = soot,
		Embers = embers,
	}
end

-- Its sounds fetched before the cut.
function Climb.Warm()
	SoundsCore.FindNamed("Station.Intro", "Blaze")
	SoundsCore.FindNamed("Station.Space", "Climb")
	SoundsCore.FindNamed("Station.Space", "Quiet")
end

-- The air rushing past, the fall's own: heard from RUSH_LEAD seconds before the cut, as the lift-off's own cue
-- runs out, at its loudest on the cut.
Climb.RUSH_LEAD = 1.4
function Climb.Rush()
	SoundsCore.PlayFlatNamed("Station.Intro", "Blaze")
end

-- The drive of the pod `rig`, stood in the cabin's frame `at` (its rest).
function Climb.New(rig: dropPodRig.TRig, at: CFrame): TDrive
	local folder = Instance.new("Folder")
	folder.Name = "EscapeClimb"
	local bells = Instance.new("Attachment")
	bells.Name = "Bells"
	bells.Position = dropPodRig.Points.Bell
	bells.Parent = rig.Heart
	local light = Instance.new("PointLight")
	light.Color = Flame.Orange
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = bells

	-- Clouds down past it, over the whole of the frame from its first one.
	local sky = newPart("Clouds", Vector3.new(90, 70, 60), folder)
	sky.CFrame = at * CFrame.new(0, 40, 4)
	-- Shreds in the planet's own clouds' paint, square and white, drawn out down their way: the kits' round puffs were
	-- balloons over it, and studded cubes bricks.
	local cloud = newEmitter("Cloud", houseFire.Sprites.BLOCK, sky, true)
	cloud.Orientation = Enum.ParticleOrientation.VelocityParallel
	cloud.Squash = numbers({ 0, -1.6, 1, -1.6 })
	cloud.Shape = Enum.ParticleEmitterShape.Box
	cloud.EmissionDirection = Enum.NormalId.Bottom
	cloud.SpreadAngle = Vector2.new(3, 3)
	cloud.Lifetime = NumberRange.new(0.3, 0.5)
	cloud.Speed = NumberRange.new(170, 250)
	cloud.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 5, 3),
		NumberSequenceKeypoint.new(1, 6, 3),
	})
	cloud.Transparency = numbers({ 0, 0.15, 0.6, 0.35, 1, 1 })
	cloud.Color = ColorSequence.new(Color3.fromRGB(240, 246, 255))
	cloud.LightEmission = 0.3
	-- Never over the pod.
	cloud.ZOffset = -8

	local random = Random.new(12)
	local count = math.ceil(Tune.STREAKS * fxBudget.Share())
	local streaks = table.create(count)
	for i = 1, count do
		local part = newPart("Streak", Vector3.new(0.16, random:NextNumber(9, 20), 0.16), folder)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(226, 240, 255)
		part.Transparency = 0.4
		streaks[i] = {
			Part = part,
			-- Beside the pod and past it, never over the lens before it.
			Angle = random:NextNumber(-0.35, math.pi + 0.35),
			Reach = random:NextNumber(8, 26),
			Along = random:NextNumber(-70, 70),
			Clear = 0.4,
		}
	end
	folder.Parent = Workspace

	-- The quiet inside the pod, kept for as long as the scene is in it.
	local source = SoundsCore.FindNamed("Station.Space", "Quiet")
	local bed = if source then source:Clone() else nil
	if bed then
		bed.Volume = 0
		bed.Looped = true
		bed.Parent = SoundService
		bed:Play()
	end
	return {
		Rig = rig,
		Folder = folder,
		Bells = bells,
		Jet = jetOf(bells),
		Light = light,
		Cloud = cloud,
		Streaks = streaks,
		IsHeard = false,
		IsIn = false,
		IsAirOut = false,
		Rates = {},
		Glow = 0,
		Bed = bed,
		BedVolume = if source then source.Volume else 0,
		BedWritten = 0,
	}
end

local function setRate(drive: TDrive, emitter: ParticleEmitter, rate: number)
	local rounded = math.round(rate)
	if drive.Rates[emitter] == rounded then return end
	drive.Rates[emitter] = rounded
	emitter.Rate = rounded
	emitter.Enabled = rounded > 0
end

-- A frame of it, `age` seconds into the shot: its bells at `power` (0 to 1), what they throw only while they are in the
-- frame (`isSeen`), and the bed at `bed` (a share of its own Volume).
function Climb.Step(drive: TDrive, age: number, dt: number, at: CFrame, power: number, isSeen: boolean, bed: number)
	local scale = fxBudget.Scale()
	dropPodRig.Thrust(drive.Rig, power)
	dropPodRig.Heat(drive.Rig, Tune.HEAT * (1 - age / Tune.HEAT_FOR))
	for name, emitter in drive.Jet do
		setRate(drive, emitter, if isSeen then (Tune.JET :: any)[name] * power * scale else 0)
	end
	if not drive.IsHeard and dt > 0 then
		drive.IsHeard = true
		-- Out of the air and into the quiet.
		SoundsCore.PlayFlatNamed("Station.Space", "Climb")
	end
	-- On its second frame: the budget thins by the camera's focus, still down in the canyon on the first.
	if not drive.IsIn and drive.Glow > 0 and dt > 0 then
		drive.IsIn = true
		if age < 0.15 then fxBudget.Emit(drive.Cloud, Tune.CLOUDS_AT_ONCE, drive.Bells.WorldPosition) end
	end
	local flicker = 1 + 0.18 * wander(age, 7, 21)
	local glow = if isSeen then math.round(Tune.LIGHT * power * flicker * 50) / 50 else 0
	if glow ~= drive.Glow then
		drive.Glow = glow
		drive.Light.Brightness = glow
	end

	setRate(drive, drive.Cloud, if age < Tune.CLOUDS_FOR then Tune.CLOUDS * scale else 0)
	if not drive.IsAirOut then
		local air = 1 - math.clamp(age / Tune.AIR_FOR, 0, 1)
		for _, streak in drive.Streaks do
			streak.Along -= Tune.AIR_SPEED * (0.35 + 0.65 * air) * dt
			if streak.Along < -60 then
				streak.Along += 130
			end
			local part = streak.Part
			part.CFrame = at
				* CFrame.new(math.cos(streak.Angle) * streak.Reach, streak.Along, math.sin(streak.Angle) * streak.Reach)
			local clear = 1 - 0.6 * math.round(air * 10) / 10
			if clear ~= streak.Clear then
				streak.Clear = clear
				part.Transparency = clear
			end
		end
		if air <= 0 then
			drive.IsAirOut = true
			for _, streak in drive.Streaks do
				streak.Part:Destroy()
			end
			table.clear(drive.Streaks)
		end
	end

	local sound = drive.Bed
	local volume = math.round(bed * 200) / 200
	if sound and volume ~= drive.BedWritten then
		drive.BedWritten = volume
		sound.Volume = volume * drive.BedVolume
	end
end

function Climb.Destroy(drive: TDrive)
	drive.Folder:Destroy()
	drive.Bells:Destroy()
	if drive.Bed then drive.Bed:Destroy() end
end

return Climb
