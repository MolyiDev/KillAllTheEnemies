-- The tutorial's fall (PlanTutorial.md section 2, shot 5 after the hatch), on from the station's scene's clock: out in
-- space the pod falls at the planet while meteors come down all over it from every side and the crystals' light runs out
-- from each; a look inside, the pod and its rider shaken as one while the Pilot says the one thing there is to say; then
-- on fire over the map, the clouds torn through, the lens beside it. The landing goes on from its end (Landing).
-- A plain module: StationController gives it the stage (TDrop: what it draws with, and the hooks for what is drawn or
-- heard outside it) and steps it.
local Players = game:GetService("Players")
local Commander = require(script.Parent.Commander)
local Planet = require(script.Parent.Planet)
local Rain = require(script.Parent.Rain)
local Room = require(script.Parent.Room)
local Space = require(script.Parent.Space)
local fallLean = require(script.Parent.Parent.Parent.Utils.fallLean)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local spaceSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spaceSounds)
local PodCore = require(game:GetService("ReplicatedStorage").Shared.Core.PodCore)

local Fall = {}

export type TDrop = {
	-- The station's frame, its room (Room), the space round it (Space) and its last pod (dropPodRig's), which the
	-- commander rides down; the planet under it (nil where the place has none).
	At: CFrame,
	Room: any,
	Space: Space.TSpace,
	Pod: any,
	Body: Commander.TBody,
	Planet: Planet.TPlanet?,
	-- Where the fall's and the landing's own pieces go.
	Folder: Folder,
	-- Where the pod lands: the floor under its middle, its door toward -Z.
	Landing: CFrame,
	Name: string,
	Cue: (name: string, volume: number?) -> (),
	-- ECHO says it, its face in `mood` (EchoFace.TMood's words).
	Say: (text: string, hold: number?, mood: string?) -> (),
	Hush: () -> (),
	Flash: (strength: number, rate: number?, color: Color3?) -> (),
	Black: (target: number, rate: number?) -> (),
	Impact: (isOn: boolean) -> (),
	Title: (isShown: boolean) -> (),
	-- A beat of the intro reached (TutorialService's: 1 the pod is coming down, 2 it hits, 3 its door is open).
	Beat: (beat: number) -> (),
	-- The light: "Space", "Inside", "Dark", or nil for the place's own.
	Look: (name: string?) -> (),
	-- The station and what is round it hidden (true) once the pod is out of it.
	Leave: () -> (),
}

-- The beats, in seconds from the fall's first frame (the station's scene's end: the pod through its hatch).
local T = table.freeze({
	INSIDE = 4.4,
	BLAZE = 7.1,
	LENGTH = 9.0,
})
Fall.T = T
Fall.LENGTH = T.LENGTH :: number

local Tune = table.freeze({
	-- Where the pod is through the hatch as this opens (the scene's PULL over its fall so far), and how it goes on.
	FROM = 70,
	SPEED = 62,
	-- How far the light has run over the planet as the cut opens on it, and as it leaves; the meteors' seconds in the air.
	SPREAD_FROM = 0.05,
	SPREAD_TO = 0.86,
	RAIN_SECONDS = 1.5,
	-- A landing is heard at most this often: a hundred come in 4 s, heard as one rain.
	HIT_EVERY = 0.11,
	-- On fire over the map: its distance down its way as the cut opens and as it ends, and the lens's.
	BLAZE_FROM = 760,
	BLAZE_TO = 530,
	-- The lens rides above it, back up its way, looking down past it at the map.
	BLAZE_BACK = 19,
	BLAZE_SIDE = 16,
	BLAZE_AIM = 25,
	LINES = 18,
	CLOUDS_EVERY = 1 / 16,
	SHOCK_EVERY = 0.15,
})
-- The meteors heard from space (Assets/sounds/Review/SpaceMeteors, round 3's picks of 2026-12-18). A landing is
-- Sounds.Space's, the mission map's own, DROP_DB over it (the rain levelled as one sound), louder nearer and bigger
-- and lower the bigger: AT_STUDS plays at its level, -9 dB a doubling past it, between QUIETEST and LOUDEST. A pass is
-- heard for a big rock near the lens as it comes into sight, its take ending on its landing, none from the cut's first
-- frame.
local Heard = table.freeze({
	DROP_DB = -1.9,
	AT_STUDS = 700,
	DB_DOUBLING = 9,
	QUIETEST = -9,
	LOUDEST = 3,
	SIZE_DB = 0.9,
	SIZE_MID = 7,
	-- Its pitch: PITCH_TOP at the smallest rock (Rain's SIZE_MIN), PITCH_STEP lower a stud of size.
	PITCH_TOP = 1.08,
	PITCH_FROM = 5,
	PITCH_STEP = 0.045,
	PASS_SIZE = 7.5,
	PASS_STUDS = 760,
	PASS_EVERY = 0.55,
	PASS_AFTER = 0.1,
	PASS_SECONDS = 2.0,
	PASS_DB = 1.2,
	PASS_SIZE_MID = 8,
})
-- The look inside: a pod stood apart, far from the station and any map, its rider shaken with it (the landing's too).
Fall.CABIN = CFrame.new(2600, 6000, 0) * CFrame.Angles(0, -math.pi / 2, 0)
local UP = Vector3.yAxis
local AWAY = CFrame.new(0, -1e5, 0)
local FIRE = Color3.fromRGB(255, 140, 60)
local PUFF = "rbxassetid://137289777881204"

type TLine = { Part: Part, Angle: number, Reach: number, Along: number, Speed: number }
export type TFall = {
	Stage: TDrop,
	Done: { [string]: boolean },
	Clock: number,
	Shake: number,
	Rain: Rain.TRain?,
	HitAt: number,
	PassAt: number,
	-- The space shot's lens and seconds in, this frame: what its meteors are heard against (OnHit, OnSight).
	Eye: Vector3,
	Age: number,
	OnHit: (size: number, lands: Vector3) -> (),
	OnSight: (size: number, lands: Vector3, left: number) -> (),
	Cabin: any,
	CabinLight: PointLight,
	Runner: any,
	-- The meteor's fire trail and light on it while it burns in (meteorFx's carrier).
	Carrier: any,
	Lines: { TLine },
	Cloud: Part,
	Puff: ParticleEmitter,
	CloudAt: number,
	ShockAt: number,
	Random: Random,
}

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

-- A smooth wander for a camera shake: three sines an axis, off each other's beat.
local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3 + math.sin(clock * 17.1 + 4) * 0.2
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3 + math.sin(clock * 21.3 + 5) * 0.2
	local z = math.sin(clock * 29.3 + 3) * 0.5 + math.sin(clock * 59.9 + 2.2) * 0.3
	return CFrame.new(x * 0.5 * magnitude, y * 0.5 * magnitude, 0)
		* CFrame.Angles(y * 0.02 * magnitude, x * 0.02 * magnitude, z * 0.015 * magnitude)
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
end

local function once(fall: TFall, name: string): boolean
	if fall.Done[name] then return false end
	fall.Done[name] = true
	return true
end

-- The pod's lights at `level` of 4, `slit` the strips' colour (nil: off).
local function power(rig: any, level: number, slit: Color3?)
	dropPodRig.Lights(rig, math.ceil(level / 4 * dropPodRig.LIGHTS))
	dropPodRig.Slit(rig, slit)
	dropPodRig.Cabin(rig, level / 4)
	dropPodRig.Lamp(rig, level / 4)
	dropPodRig.Beacon(rig, level / 4, 0)
end

-- The pod stood apart to look inside, and the fire's light through its slits.
local function cabin(stage: TDrop): (any, PointLight)
	local rig = dropPodRig.New()
	assert(rig, "no drop pod model")
	dropPodRig.Place(rig, Fall.CABIN)
	dropPodRig.Name(rig, stage.Name)
	dropPodRig.Legs(rig, 0)
	dropPodRig.Visor(rig, 1)
	dropPodRig.Ramp(rig, 0)
	power(rig, 4, dropPodRig.Colors.Leaving)
	rig.Model.Parent = nil
	local glow = Instance.new("Part")
	glow.Size = Vector3.one * 0.3
	glow.Transparency = 1
	still(glow)
	glow.CFrame = Fall.CABIN * CFrame.new(0, 4.6, -4.4)
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Range = 14
	light.Brightness = 0
	light.Shadows = false
	light.Parent = glow
	glow.Parent = rig.Model
	return rig, light
end

-- A meteor of the rain landing, heard: at most every HIT_EVERY, louder nearer and bigger, lower the bigger.
local function heardLanding(fall: TFall, size: number, lands: Vector3)
	if fall.Clock - fall.HitAt < Tune.HIT_EVERY then return end
	fall.HitAt = fall.Clock
	local far = math.log((lands - fall.Eye).Magnitude / Heard.AT_STUDS, 2) * -Heard.DB_DOUBLING
	local db = math.clamp(far, Heard.QUIETEST, Heard.LOUDEST) + (size - Heard.SIZE_MID) * Heard.SIZE_DB
	spaceSounds.Play("MeteorLand", Heard.DROP_DB + db, Heard.PITCH_TOP - (size - Heard.PITCH_FROM) * Heard.PITCH_STEP)
end

-- A big meteor near the lens coming into sight, heard passing: its take started as far in as it already is.
local function heardPass(fall: TFall, size: number, lands: Vector3, left: number)
	if fall.Age < Heard.PASS_AFTER or size < Heard.PASS_SIZE or fall.Clock - fall.PassAt < Heard.PASS_EVERY then
		return
	end
	if (lands - fall.Eye).Magnitude > Heard.PASS_STUDS then return end
	fall.PassAt = fall.Clock
	local db = (size - Heard.PASS_SIZE_MID) * Heard.PASS_DB
	spaceSounds.Play("MeteorPass", db, 1, math.max(0, Heard.PASS_SECONDS - left))
end

function Fall.New(stage: TDrop): TFall
	local cabinRig, cabinLight = cabin(stage)
	local lines: { TLine } = table.create(Tune.LINES)
	local random = Random.new(21)
	for i = 1, Tune.LINES do
		local line = Instance.new("Part")
		line.Material = Enum.Material.Neon
		line.Color = Color3.fromRGB(255, 236, 210)
		line.Transparency = 0.35
		line.Size = Vector3.new(0.14, 0.14, random:NextNumber(10, 22))
		still(line)
		line.CFrame = AWAY
		line.Parent = stage.Folder
		lines[i] = {
			Part = line,
			Angle = random:NextNumber(0, math.pi * 2),
			Reach = random:NextNumber(9, 24),
			Along = random:NextNumber(-70, 70),
			Speed = random:NextNumber(300, 520),
		}
	end
	local cloud = Instance.new("Part")
	cloud.Size = Vector3.one
	cloud.Transparency = 1
	still(cloud)
	cloud.CFrame = AWAY
	cloud.Parent = stage.Folder
	local puff = Instance.new("ParticleEmitter")
	puff.Texture = PUFF
	houseFire.Sheet(puff)
	puff.Rate = 0
	puff.Enabled = false
	puff.LightInfluence = 0
	puff.Lifetime = NumberRange.new(0.35, 0.55)
	puff.Speed = NumberRange.new(0, 4)
	puff.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 34),
		NumberSequenceKeypoint.new(0.3, 52),
		NumberSequenceKeypoint.new(1, 60),
	})
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	puff.Color = ColorSequence.new(Color3.fromRGB(255, 214, 190))
	puff.Rotation = NumberRange.new(0, 360)
	puff.LightEmission = 0.2
	puff.Parent = cloud

	local made: TFall
	made = {
		Stage = stage,
		Done = {},
		Clock = 0,
		Shake = 0,
		Rain = if stage.Planet then Rain.New(stage.Folder, stage.Planet, Tune.RAIN_SECONDS) else nil,
		HitAt = -math.huge,
		PassAt = -math.huge,
		Cabin = cabinRig,
		CabinLight = cabinLight,
		Runner = upgradePodFx.NewRunner(),
		Carrier = nil,
		Lines = lines,
		Cloud = cloud,
		Puff = puff,
		CloudAt = -math.huge,
		ShockAt = -math.huge,
		Random = random,
		Eye = Vector3.zero,
		Age = 0,
		-- Made once: the rain hears each meteor through them every frame of the shot.
		OnHit = function(size: number, lands: Vector3)
			heardLanding(made, size, lands)
		end,
		OnSight = function(size: number, lands: Vector3, left: number)
			heardPass(made, size, lands, left)
		end,
	}
	return made
end

-- Where a body playing one of the pod's clips has its root in `rig`.
local function seat(rig: any): CFrame
	return PodCore.SeatRoot(rig.Frame)
end

-- The way back up the pod's path over the map: the arrival's own (PodCore.FallWay).
function Fall.Way(stage: TDrop): Vector3
	return PodCore.FallWay(stage.Landing)
end

-- Out in space, `age` seconds in: falling with it, the planet coming up, and everything else falling on it.
local function space(fall: TFall, age: number, dt: number): (CFrame, number)
	local stage = fall.Stage
	local pod, body = stage.Pod, stage.Body
	if once(fall, "space") then
		stage.Look("Space")
		spaceSounds.Play("Void", 0, 1)
		dropPodRig.Thrust(pod, 1)
		power(pod, 4, dropPodRig.Colors.Leaving)
		Commander.Clip(body, "Ride", 1, 0, 0.3)
	end
	local home = stage.At * Room.LAST
	local at = home + Vector3.new(0, -Tune.FROM - age * Tune.SPEED, 0)
	-- Its window turned to the lens as it spins down.
	dropPodRig.Place(pod, CFrame.new(at) * CFrame.Angles(0, math.pi * 0.8 + age * 0.28, 0))
	Commander.Place(body, seat(pod))
	Commander.Step(body, dt)

	local u = ease(age / T.INSIDE)
	-- From wide, the whole round of the world under it, in over its shoulder.
	local eye = at + Vector3.new(-34 + u * 18, 25 + u, 26 - u * 15)
	local look = at + Vector3.new(16 - u * 8, -26 - u * 10, -12 + u * 4)
	Space.Step(stage.Space, dt, eye)
	local planet = stage.Planet
	local rain = fall.Rain
	if planet then
		local rate = (Tune.SPREAD_TO - Tune.SPREAD_FROM) / T.INSIDE
		local share = Tune.SPREAD_FROM + rate * age
		Planet.Spread(planet, share)
		if rain then
			fall.Eye, fall.Age = eye, age
			Rain.Step(rain, dt, share, rate, eye + (look - eye).Unit * 12, fall.OnHit, fall.OnSight)
		end
	end
	local frame = CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, 0.16 - u * 0.12) * shake(fall.Clock, 0.08)
	return frame, 78 - u * 8
end

-- The look inside, `age` seconds in: the cabin and its rider rattle as one, the fire's light flickering through.
local function inside(fall: TFall, age: number, dt: number): (CFrame, number)
	local stage = fall.Stage
	local body = stage.Body
	local rig = fall.Cabin
	if once(fall, "inside") then
		stage.Leave()
		stage.Look("Inside")
		rig.Model.Parent = stage.Folder
		stage.Pod.Model.Parent = nil
		Commander.Clip(body, "Ride", 1, 0, 0.05)
		stage.Say("Find them, Commander. <font color='#FFC13B'>Bring them home.</font>", 1.4, "Determined")
		stage.Cue("Intro/Reentry")
		-- The server raises the dead round the landing now: they are out of the ground as the pod comes down.
		stage.Beat(1)
	end
	local u = age / (T.BLAZE - T.INSIDE)
	local rattle = 0.22 + u * 0.4
	local offset = shake(fall.Clock * 2 + 3, rattle * 1.3)
	local frame = Fall.CABIN * CFrame.new(offset.Position * 0.6) * CFrame.Angles(0, 0, offset.Position.X * 0.02)
	dropPodRig.Place(rig, frame)
	Commander.Place(body, seat(rig))
	Commander.Step(body, dt)
	local flicker = 0.7 + 0.3 * math.sin(fall.Clock * 37) * math.sin(fall.Clock * 11)
	fall.CabinLight.Brightness = (0.9 + u * 1.2) * flicker

	-- The lens bolted to the cabin, a little loose.
	local head = (Fall.CABIN * PodCore.SEAT).Position + Vector3.new(0, 0.9, 0)
	local eye = head + Fall.CABIN:VectorToWorldSpace(Vector3.new(0.5, 0.35, -4.9 + u * 0.5))
	return CFrame.lookAt(eye, head + Vector3.new(0, -0.3, 0)) * shake(fall.Clock, 0.12 + u * 0.16), 58
end

-- On fire over the map, `age` seconds in: the lens beside it and shaking, the clouds whipping by.
local function blaze(fall: TFall, age: number, dt: number): (CFrame, number)
	local stage = fall.Stage
	local pod, body = stage.Pod, stage.Body
	local way = Fall.Way(stage)
	local landing = stage.Landing.Position
	if once(fall, "blaze") then
		stage.Look(nil)
		stage.Hush()
		fall.Cabin.Model.Parent = nil
		pod.Model.Parent = stage.Folder
		dropPodRig.Thrust(pod, 0)
		dropPodRig.Heat(pod, 1)
		power(pod, 4, dropPodRig.Colors.Leaving)
		stage.Cue("Intro/Blaze")
	end
	local u = age / (T.LENGTH - T.BLAZE)
	local at = landing + way * (Tune.BLAZE_FROM + (Tune.BLAZE_TO - Tune.BLAZE_FROM) * u)
	local side = way:Cross(UP).Unit
	local up = side:Cross(way).Unit
	-- Turning slowly round its path: the map below swings under it.
	local swing = 0.4 + u * 0.9
	local around = side * math.cos(swing) + up * math.sin(swing)
	local eye = at + way * (Tune.BLAZE_BACK - u * 5) + around * Tune.BLAZE_SIDE
	-- Its top back up its way (its shield under it), spinning as it comes.
	local lean = fallLean(way)
	local frame = CFrame.new(at) * lean * CFrame.Angles(0, age * 2.2, 0)
	dropPodRig.Place(pod, frame)
	Commander.Place(body, seat(pod))
	Commander.Step(body, dt)

	-- Its shield's blaze and the rings it punches through the air, as every pod's fall (dropPodShow).
	local tip = at - way * 1.5
	upgradePodFx.Run(fall.Runner, CFrame.new(tip) * lean, true, 1)
	local carrier = fall.Carrier
	if not carrier then
		carrier = meteorFx.NewCarrier(nil)
		fall.Carrier = carrier
		meteorFx.Light(carrier, true, tip)
	end
	carrier.Part.CFrame = CFrame.new(tip)
	if fall.Clock - fall.ShockAt >= Tune.SHOCK_EVERY then
		fall.ShockAt = fall.Clock
		upgradePodFx.Shock(tip - way * 1.5, way)
	end
	for _, line in fall.Lines do
		line.Along += line.Speed * dt
		if line.Along > 80 then line.Along = -80 end
		local out = (side * math.cos(line.Angle) + up * math.sin(line.Angle)) * line.Reach
		line.Part.CFrame = CFrame.lookAt(at + out + way * line.Along, at + out + way * (line.Along + 1))
	end
	if fall.Clock - fall.CloudAt >= Tune.CLOUDS_EVERY then
		fall.CloudAt = fall.Clock
		local rng = fall.Random
		local cloudAt = at
			- way * rng:NextNumber(140, 260)
			+ side * rng:NextNumber(-60, 60)
			+ up * rng:NextNumber(-40, 40)
		fall.Cloud.CFrame = CFrame.new(cloudAt)
		fxBudget.Emit(fall.Puff, 1, at)
	end
	-- Down past it at where it lands, the sky at the top of the frame, swaying as it bucks: aimed between the two, so
	-- the pod is as far over the middle of the frame as the map under it (BLAZE_SIDE over BLAZE_BACK + BLAZE_AIM is
	-- half the pod's angle off its way).
	local look = at - way * Tune.BLAZE_AIM
	local sway = CFrame.Angles(0, 0, 0.14 * math.sin(age * 1.4))
	return CFrame.lookAt(eye, look, way) * sway * shake(fall.Clock, 0.7 + u * 0.8), 70 + u * 16
end

-- A frame of the fall `t` seconds in; gives back the camera.
function Fall.Step(fall: TFall, t: number, dt: number): (CFrame, number)
	fall.Clock += dt
	local frame, fov
	if t < T.INSIDE then
		frame, fov = space(fall, t, dt)
	elseif t < T.BLAZE then
		frame, fov = inside(fall, t - T.INSIDE, dt)
	else
		frame, fov = blaze(fall, t - T.BLAZE, dt)
	end
	upgradePodFx.Step(1)
	meteorFx.Step(1)
	return frame, fov
end

-- What the fall made, gone: the landing has its own pod, and takes the cabin on (Landing.New).
function Fall.Clear(fall: TFall)
	for _, line in fall.Lines do
		line.Part:Destroy()
	end
	table.clear(fall.Lines)
	fall.Cloud:Destroy()
	upgradePodFx.Run(fall.Runner, AWAY, false, 0)
	if fall.Carrier then meteorFx.FreeCarrier(fall.Carrier) end
	fall.Carrier = nil
	if fall.Rain then Rain.Destroy(fall.Rain) end
	fall.Rain = nil
end

return Fall
