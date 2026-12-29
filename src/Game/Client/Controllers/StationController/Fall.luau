-- The tutorial's fall, all of it Scene 5: THE DROP (PlanTutorial.md section 2, shot 5 after the hatch), on from the
-- station's scene's clock: out in space the pod falls at the planet while meteors come down all over it from every side
-- and the crystals' light runs out from each; then on fire over the map, the clouds torn through, the lens beside it,
-- while GOOBER says the one thing there is to say. The landing goes on from its end (Landing).
-- A plain module: StationController gives it the stage (TDrop: what it draws with, and the hooks for what is drawn or
-- heard outside it) and steps it.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Climb = require(script.Parent.Climb)
local Commander = require(script.Parent.Commander)
local Curve = require(script.Parent.Curve)
local Planet = require(script.Parent.Planet)
local Rain = require(script.Parent.Rain)
local Room = require(script.Parent.Room)
local Scene = require(script.Parent.Scene)
local Space = require(script.Parent.Space)
local dropPodShow = require(script.Parent.Parent.Parent.Utils.dropPodShow)
local fallLean = require(script.Parent.Parent.Parent.Utils.fallLean)
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local dropPodLaunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodLaunch)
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
	-- The lobby's launch the pod left its hatch on (the station's scene's): it burns on down the fall in space.
	Launch: () -> dropPodLaunch.TLaunch?,
	Body: Commander.TBody,
	Planet: Planet.TPlanet?,
	-- Where the fall's and the landing's own pieces go.
	Folder: Folder,
	-- Where the pod lands: the floor under its middle, its door toward -Z.
	Landing: CFrame,
	Name: string,
	Cue: (name: string, volume: number?) -> (),
	Stop: (name: string, fade: number?) -> (),
	-- GOOBER says it, its face in `mood` (GooberFace.TMood's words).
	Say: (text: string, hold: number?, mood: string?) -> (),
	Hush: () -> (),
	Flash: (strength: number, rate: number?, color: Color3?) -> (),
	Black: (target: number, rate: number?) -> (),
	Impact: (isOn: boolean) -> (),
	Title: (isShown: boolean) -> (),
	-- The run's first wave on the HUD's own plate, over the scene (the tutorial's, where it counts them).
	Wave: () -> (),
	-- A beat of the intro reached (TutorialService's: 1 the pod is coming down, 2 it hits, 3 its door is open).
	Beat: (beat: number) -> (),
	-- The light: "Space", "Fire", "Inside", "Dark", or nil for the place's own.
	Look: (name: string?) -> (),
	-- The station and what is round it hidden (true) once the pod is out of it.
	Leave: () -> (),
}

-- The beats, in seconds from the fall's first frame (the station's scene's end: the pod through its hatch).
local T = table.freeze({
	BLAZE = 4.4,
	LENGTH = 6.3,
})
Fall.T = T
Fall.LENGTH = T.LENGTH :: number

local Tune = table.freeze({
	-- Where the pod is through the hatch as this opens (the scene's PULL over its fall so far), and how it goes on.
	FROM = 70,
	SPEED = 62,
	-- Its drive's tremble in the quiet; then the air takes it: over the last BUILD seconds before the cut to the fire it
	-- shakes harder (Climb.Rattle, up to all of it), the lens with it up to SPACE_SHAKE, the air's streaks come past,
	-- and the cut is flashed in the fire's colour.
	DRIVE = 0.16,
	BUILD = 1.6,
	SPACE_SHAKE = 0.4,
	-- Its fire starts this far over its bells, at its roof: from under it, it filled the clear cabin and hid its rider.
	-- And its cabin's glow in the shots of them: at full it is brighter than their face.
	ROOF = 10,
	CABIN = 0.5,
	-- Which way the lens is from the pod out in space (about Y): the dig's side of the world behind it.
	SPACE_SIDE = CFrame.Angles(0, 2.23, 0),
	FLASH = 0.4,
	-- How far the light has run over the planet as the cut opens on it, and as it leaves; the meteors' seconds in the air.
	SPREAD_FROM = 0.05,
	SPREAD_TO = 0.86,
	RAIN_SECONDS = 1.5,
	-- A landing is heard at most this often: a hundred come in 4 s, heard as one rain.
	HIT_EVERY = 0.11,
	-- On fire over the map: its distance down its way as the cut opens and as it ends.
	BLAZE_FROM = 760,
	BLAZE_TO = 530,
	-- The lens rides close beside it, sinking ahead of it, aimed BLAZE_AIM studs up its way, so the pod is low in the
	-- frame and the fire it sheds streams up the whole of it. From above and behind it (as the arrival is never seen)
	-- the pod hid its own fire and what it shed flew past the lens unseen.
	BLAZE_BACK = 3,
	BLAZE_SIDE = 14.5,
	BLAZE_AIM = 6.5,
	-- Its window comes round past the lens as it spins (radians off it): its rider is seen through the whole of the fire.
	BLAZE_TURN_FROM = -0.75,
	BLAZE_TURN_TO = 0.45,
	LINES = 18,
	CLOUDS_EVERY = 1 / 16,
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
-- The look inside, the landing's (scene 7): a pod stood apart, far from the station and any map, made here and handed on.
Fall.CABIN = CFrame.new(2600, 6000, 0) * CFrame.Angles(0, -math.pi / 2, 0)
-- The space shot's lens by seconds of it: its eye and what it looks at (off the pod's floor, its window toward -Z), its
-- field of view and roll, and the pod's window off -Z. The climb's other way about (Climb): from close on its rider, the
-- stars behind them, up over the pod until the world it falls at is all there is under it, opening as the air takes it.
-- The keys run on past both cuts, so it is moving on the first frame and on the last.
local EYE = table.freeze({
	{ -0.3, Vector3.new(7, 0, -17) },
	{ 1.2, Vector3.new(8, 6.5, -13) },
	{ 2.4, Vector3.new(8, 15, -14) },
	{ 3.5, Vector3.new(5.5, 20, -13.5) },
	{ 4.9, Vector3.new(3, 22, -10) },
}) :: Curve.TKeys
local LOOK = table.freeze({
	{ -0.3, Vector3.new(0, 7.5, 0) },
	{ 1.2, Vector3.new(0, 5, 0) },
	{ 2.4, Vector3.new(0, -1, 3) },
	{ 3.5, Vector3.new(-1, -9, 6) },
	{ 4.9, Vector3.new(-1, -14, 6) },
}) :: Curve.TKeys
local FOV = table.freeze({ { -0.3, 60 }, { 1.2, 58 }, { 2.4, 66 }, { 3.5, 74 }, { 4.9, 84 } }) :: Curve.TKeys
local ROLL = table.freeze({ { -0.3, -0.14 }, { 1.2, -0.05 }, { 2.4, 0.04 }, { 4.9, 0.14 } }) :: Curve.TKeys
local YAW = table.freeze({ { -0.3, -0.55 }, { 2.4, -0.3 }, { 4.9, 0.1 } }) :: Curve.TKeys
local UP = Vector3.yAxis
local AWAY = CFrame.new(0, -1e5, 0)
local FIRE = Color3.fromRGB(255, 140, 60)
local PUFF = "rbxassetid://137289777881204"

-- Clear: its Transparency as last written.
type TLine = { Part: Part, Angle: number, Reach: number, Along: number, Speed: number, Clear: number }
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
	-- Its fire as it burns in, every pod's (dropPodShow).
	Burn: dropPodShow.TBurn,
	Lines: { TLine },
	Cloud: Part,
	Puff: ParticleEmitter,
	CloudAt: number,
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
	power(rig, 4, dropPodRig.Colors.Ready)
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

-- `pause` is called between its pieces: made ahead of the drop, a few a frame.
function Fall.New(stage: TDrop, pause: () -> ()): TFall
	local cabinRig, cabinLight = cabin(stage)
	pause()
	local lines: { TLine } = table.create(Tune.LINES)
	local random = Random.new(21)
	for i = 1, Tune.LINES do
		local line = Instance.new("Part")
		line.Material = Enum.Material.Neon
		line.Color = Color3.fromRGB(255, 236, 210)
		line.Transparency = 1
		line.Size = Vector3.new(0.14, 0.14, random:NextNumber(10, 22))
		still(line)
		line.CFrame = AWAY
		line.Parent = stage.Folder
		lines[i] = {
			Part = line,
			-- Beside the pod and past it, never over the lens.
			Angle = random:NextNumber(-1.9, 1.9),
			Reach = random:NextNumber(9, 24),
			Along = random:NextNumber(-70, 70),
			Speed = random:NextNumber(300, 520),
			Clear = 1,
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
		Rain = if stage.Planet then Rain.New(stage.Folder, stage.Planet, Tune.RAIN_SECONDS, pause) else nil,
		HitAt = -math.huge,
		PassAt = -math.huge,
		Cabin = cabinRig,
		CabinLight = cabinLight,
		Burn = dropPodShow.NewBurn(),
		Lines = lines,
		Cloud = cloud,
		Puff = puff,
		CloudAt = -math.huge,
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

-- The air's streaks up past the pod at `at`, along `way`, on the side away from the lens (`away`, a unit vector), `share`
-- of them seen.
local function stepLines(fall: TFall, at: Vector3, way: Vector3, away: Vector3, share: number, dt: number)
	local across = way:Cross(away)
	local clear = 1 - 0.65 * math.round(share * 10) / 10
	for _, line in fall.Lines do
		if clear ~= line.Clear then
			line.Clear = clear
			line.Part.Transparency = clear
		end
		line.Along += line.Speed * dt
		if line.Along > 80 then line.Along = -80 end
		local out = at + (away * math.cos(line.Angle) + across * math.sin(line.Angle)) * line.Reach
		line.Part.CFrame = CFrame.lookAt(out + way * line.Along, out + way * (line.Along + 1))
	end
end

-- The pod at `frame` shaken by `amount` of the climb's shaking, its rider in it a little late.
local function ride(fall: TFall, frame: CFrame, amount: number, dt: number)
	local pod, body = fall.Stage.Pod, fall.Stage.Body
	dropPodRig.Place(pod, frame * Climb.Rattle(fall.Clock, amount))
	Commander.Place(body, seat(pod) * CFrame.new((Climb.Sway(fall.Clock, amount))))
	Commander.Step(body, dt)
end

-- Out in space, `age` seconds in: falling with it, the planet coming up, and everything else falling on it.
local function space(fall: TFall, age: number, dt: number): (CFrame, number)
	local stage = fall.Stage
	local pod = stage.Pod
	if once(fall, "space") then
		stage.Look("Space")
		spaceSounds.Play("Void", 0, 1)
		dropPodRig.Thrust(pod, 1)
		power(pod, 4, dropPodRig.Colors.Ready)
		dropPodRig.Cabin(pod, Tune.CABIN)
		-- Its plate is read from here on, as the landing's is.
		dropPodRig.Name(pod, stage.Name)
	end
	local home = stage.At * Room.LAST
	local at = home + Vector3.new(0, -Tune.FROM - age * Tune.SPEED, 0)
	local build = ease((age - T.BLAZE + Tune.BUILD) / Tune.BUILD)
	local rest = CFrame.new(at) * Tune.SPACE_SIDE
	local amount = Tune.DRIVE + (1 - Tune.DRIVE) * build * build
	local frame = rest * CFrame.Angles(0, Curve.At(YAW, age), 0)
	if once(fall, "rides") then
		-- Pressed down in their seat by the launch: their face comes up as the lens comes in on it. From the pose alone: the
		-- pod was moved by the cut, and blended from where the body was it flew into its seat from out of the roof.
		local body = stage.Body
		dropPodRig.Place(pod, frame)
		body.LastFrame = seat(pod)
		Commander.Clip(body, "Ride", 1, 0, 0.7)
	end
	ride(fall, frame, amount, dt)
	-- The lobby's launch it left the hatch on burns on down the fall, its hull glowing as the lobby's do.
	local fallen = Scene.DROPPED + age
	local launch = stage.Launch()
	if launch then
		dropPodLaunch.Step(launch, 1, fallen, Tune.SPEED)
		launch.Tail.CFrame += UP * Tune.ROOF
		if launch.Ribbon.Enabled then
			launch.Ribbon.Enabled = false
			launch.Ribbon:Clear()
		end
	end
	dropPodRig.Heat(pod, Scene.Heat(fallen))

	local lens = rest * Climb.Ride(fall.Clock, amount)
	local eye, look = lens * (Curve.At(EYE, age) :: Vector3), lens * (Curve.At(LOOK, age) :: Vector3)
	if build > 0 then stepLines(fall, at, UP, rest.ZVector, build, dt) end
	Space.Step(stage.Space, dt, eye)
	local planet = stage.Planet
	local rain = fall.Rain
	if planet then
		local rate = (Tune.SPREAD_TO - Tune.SPREAD_FROM) / T.BLAZE
		local share = Tune.SPREAD_FROM + rate * age
		Planet.Spread(planet, share)
		if rain then
			fall.Eye, fall.Age = eye, age
			Rain.Step(rain, dt, share, rate, eye + (look - eye).Unit * 12, fall.OnHit, fall.OnSight)
		end
	end
	local wobble = 0.05 + Tune.SPACE_SHAKE * build * build
	local view = CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, Curve.At(ROLL, age)) * shake(fall.Clock, wobble)
	return view, Curve.At(FOV, age)
end

-- On fire over the map, `age` seconds in: the lens beside it and shaking, the clouds whipping by.
local function blaze(fall: TFall, age: number, dt: number): (CFrame, number)
	local stage = fall.Stage
	local pod = stage.Pod
	local way = Fall.Way(stage)
	local landing = stage.Landing.Position
	if once(fall, "blaze") then
		stage.Leave()
		stage.Look(nil)
		stage.Look("Fire")
		stage.Hush()
		fall.Cabin.Model.Parent = nil
		pod.Model.Parent = stage.Folder
		dropPodRig.Thrust(pod, 0)
		dropPodRig.Heat(pod, 1)
		power(pod, 4, dropPodRig.Colors.Ready)
		dropPodRig.Cabin(pod, Tune.CABIN)
		stage.Flash(Tune.FLASH, 5, FIRE)
		stage.Cue("Intro/Blaze")
		stage.Say(
			Translate.Mark("Find them, Commander. <font color='#FFC13B'>Bring them home.</font>"),
			1.4,
			"Determined"
		)
		-- The server raises the dead round the landing now: they are out of the ground as the pod comes down.
		stage.Beat(1)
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
	local toward = lean:VectorToObjectSpace(around)
	local turn = math.atan2(-toward.X, -toward.Z)
		+ Tune.BLAZE_TURN_FROM
		+ (Tune.BLAZE_TURN_TO - Tune.BLAZE_TURN_FROM) * u
	ride(fall, CFrame.new(at) * lean * CFrame.Angles(0, turn, 0), 1, dt)

	-- Its shield's blaze, the meteor's fire on it and the rings it punches through the air: every pod's fall.
	dropPodShow.Burn(fall.Burn, at + way * Tune.ROOF, way, lean, fall.Clock)
	stepLines(fall, at, way, -around, 1, dt)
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
	-- The way it came up the frame, swaying as it bucks.
	local look = at + way * Tune.BLAZE_AIM
	local sway = CFrame.Angles(0, 0, 0.14 * math.sin(age * 1.4))
	return CFrame.lookAt(eye, look, way) * sway * shake(fall.Clock, 0.7 + u * 0.8), 70 + u * 16
end

-- A frame of the fall `t` seconds in; gives back the camera.
function Fall.Step(fall: TFall, t: number, dt: number): (CFrame, number)
	fall.Clock += dt
	local frame, fov
	if t < T.BLAZE then
		frame, fov = space(fall, t, dt)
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
	dropPodShow.EndBurn(fall.Burn)
	if fall.Rain then Rain.Destroy(fall.Rain) end
	fall.Rain = nil
end

return Fall
