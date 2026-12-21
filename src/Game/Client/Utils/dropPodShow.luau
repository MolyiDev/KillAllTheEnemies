-- A drop pod in a run as this client draws it (PodController): its fall out of orbit on fire, shock rings punched
-- through the air, its legs coming down and its bells braking, its landing in the meteor's blast and crater, settling
-- and cooling, its visor lifting and its ramp slamming down, its lights coming on, its doors shutting, and its lift-off
-- on its fire. It is the upgrade pod's make, so it wears that pod's blaze, steam and sounds (upgradePodFx, meteorFx),
-- and its own where the two differ (the DropPod cues: Sounds.md, "The drop pods").
-- Each move is asked for by a time on the caller's clock (a scene's, or the rest's): Step plays whatever is due, so a
-- scene skipped ahead lands where it should.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fallLean = require(script.Parent.fallLean)
local meteorFx = require(script.Parent.meteorFx)
local skyExit = require(script.Parent.skyExit)
local upgradePodFx = require(script.Parent.upgradePodFx)
local dropPodRig = require(script.Parent.Parent.Parent.GlobalClient.Utils.dropPodRig)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)

local dropPodShow = {}

local UP = Vector3.yAxis
local SOUNDS = "Events"

dropPodShow.Tune = table.freeze({
	-- The fall is drawn over its last FALL_SHOWN seconds, down a path FALL_LENGTH long (PodCore.FallWay), turning SPIN of a turn and punching a shock ring every SHOCK_EVERY.
	FALL_SHOWN = 2.2,
	FALL_LENGTH = 320,
	SPIN = 0.5,
	SHOCK_EVERY = 0.15,
	-- Over the last of it: it comes upright, its legs come down and its bells burn to brake.
	UPRIGHT_FROM = 0.3,
	-- Told to come down somewhere else on its way (Steer), it swings over there within this long, always over it by its
	-- landing.
	STEER_SECONDS = 0.8,
	LEGS_FROM = 0.5,
	BRAKE_FROM = 0.45,
	-- The landing: its crater, how far it sinks into it and springs back, and how long it stays hot.
	LAND_RADIUS = 8,
	CRATER_HOLD = 8,
	SINK = 0.9,
	SETTLE_SECONDS = 1.3,
	SETTLE_RATE = 6,
	SETTLE_FREQUENCY = 12,
	ROCK = 0.05,
	COOL_SECONDS = 4.5,
	-- The doors: the visor cracks, holds, then swings up on a spring; the ramp falls after it and bounces.
	CRACK = 0.07,
	CRACK_SECONDS = 0.12,
	VISOR_AFTER = 0.3,
	VISOR_SECONDS = 0.55,
	VISOR_OVER = 0.12,
	RAMP_AFTER = 0.42,
	RAMP_FALL = 0.3,
	RAMP_BOUNCE = 0.08,
	RAMP_BOUNCE_SECONDS = 0.45,
	SHUT_RAMP = 0.26,
	SHUT_VISOR_AFTER = 0.1,
	SHUT_VISOR = 0.24,
	-- Its lights come on up the fins this many a second, the beacon popping up on a spring as they start.
	LIGHT_RATE = 16,
	BEACON_HZ = 3.2,
	BEACON_DAMP = 0.38,
	-- The lift-off: its bells light, it shakes on its legs for LIFT_DELAY, then climbs at LIFT_ACCEL, its legs folding,
	-- and leaves after LIFT_SECONDS (skyExit: gone if out of sight, else shrunk into the sky).
	LIFT_DELAY = 0.4,
	LIFT_ACCEL = 46,
	LIFT_SECONDS = 2.8,
	LIFT_SHAKE = 0.06,
	-- Its standing loop (DropPodHum) fades in over HUM_FADE_IN as its power comes on and out over HUM_FADE_OUT as it
	-- lifts off. A lead-in (its brake, its legs) plays only when its moment is due within CUE_LATE: a fall entered
	-- later would land it after its beat.
	HUM_FADE_IN = 0.6,
	HUM_FADE_OUT = 1.2,
	CUE_LATE = 0.2,
})
local Tune = dropPodShow.Tune

-- Its standing loop: the looped Sound PlayWorldNamed put on an Attachment, its bank Volume, the caller's clock it started
-- at, when fading out began, and the Volume last written.
type THum = {
	Sound: Sound,
	Volume: number,
	StartedAt: number,
	FadeFrom: number?,
	Written: number,
}

-- A steered fall's swing onto its place: from where it was heading and how fast that was moving, from when, over how long.
type TSwing = {
	From: Vector3,
	Speed: Vector3,
	Yaw: number,
	Turn: number,
	To: CFrame,
	Since: number,
	For: number,
}

export type TPod = {
	Rig: dropPodRig.TRig,
	Runner: upgradePodFx.TRunner,
	Carrier: meteorFx.TCarrier?,
	-- Where it stands, and the way back up its fall.
	At: CFrame,
	Way: Vector3,
	Lean: CFrame,
	-- Where up its fall it is first seen, and how it is being steered (Steer), nil for one never steered.
	Sky: Vector3,
	Swing: TSwing?,
	-- The times of its moves on the caller's clock; nil for one not asked for.
	LandAt: number,
	OpenAt: number?,
	ShutAt: number?,
	LiftAt: number?,
	LiftAccel: number,
	LiftSeconds: number,
	-- How long it stays hot once down (its hiss of steam as it is cold): a scene's that looks in at its door cools sooner.
	CoolSeconds: number,
	-- How many of its lights it is asked to show, and how many it shows (they sweep up, and go out at once).
	LightsGoal: number,
	LightsShown: number,
	Slit: Color3?,
	-- What has happened, so each moment plays once.
	IsShown: boolean,
	IsFallHeard: boolean,
	IsBrakeHeard: boolean,
	IsLegsHeard: boolean,
	IsLanded: boolean,
	IsCooled: boolean,
	IsOpen: boolean,
	IsVisorHeard: boolean,
	IsSlammed: boolean,
	IsPowerHeard: boolean,
	IsHumTried: boolean,
	IsLifting: boolean,
	-- Its leaving once its climb is over.
	Exit: skyExit.TExit?,
	IsGone: boolean,
	ShockAt: number,
	Hum: THum?,
	-- Where it is drawn now (its Heart): riders sit in this.
	Frame: CFrame,
	-- The view's answer to its landing and lift-off: (where, how hard 0 to 1).
	Feel: ((at: Vector3, strength: number) -> ())?,
}

local folder: Folder? = nil

local function folderOf(): Folder
	local made = folder
	if made and made.Parent then return made end
	made = Instance.new("Folder")
	made.Name = "DropPods"
	made.Parent = Workspace
	folder = made
	return made
end

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(SOUNDS, name, at)
end

-- A looped Sound never fires Ended: dropping its loop destroys the Attachment PlayWorldNamed put it on.
local function dropHum(pod: TPod)
	local hum = pod.Hum
	if not hum then return end
	pod.Hum = nil
	local host: Instance = hum.Sound.Parent or hum.Sound
	host:Destroy()
end

-- Asked once: a loop SoundsCore turns down (too far, merged) is not asked again every frame.
local function startHum(pod: TPod, clock: number)
	if pod.IsHumTried then return end
	pod.IsHumTried = true
	local _, sound = SoundsCore.PlayWorldNamed(SOUNDS, "DropPodHum", pod.At * dropPodRig.Points.Middle)
	if not sound then return end
	pod.Hum = { Sound = sound, Volume = sound.Volume, StartedAt = clock, FadeFrom = nil, Written = -1 }
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = math.random() * sound.TimeLength end
end

local function stepHum(pod: TPod, clock: number)
	local hum = pod.Hum
	if not hum then return end
	local fadeFrom = hum.FadeFrom
	local share = if fadeFrom
		then 1 - (clock - fadeFrom) / Tune.HUM_FADE_OUT
		else math.min((clock - hum.StartedAt) / Tune.HUM_FADE_IN, 1)
	-- Only a fade out ends it: fading in, its first frame's share is 0 too.
	if fadeFrom and share <= 0 then
		dropHum(pod)
		return
	end
	-- Written in twentieths: a Volume write each frame of a fade is an engine call for nothing heard.
	local volume = hum.Volume * math.floor(math.max(share, 0) * 20 + 0.5) / 20
	if volume == hum.Written then return end
	hum.Written = volume
	hum.Sound.Volume = volume
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function span(clock: number, from: number, seconds: number): number
	return math.clamp((clock - from) / seconds, 0, 1)
end

-- A pod to stand at `at` (the floor under its middle, door toward -Z), landing at `landAt` on the caller's clock
-- (-math.huge: it stands there already, cold). `name` goes on its plate. Nil when the model is not in the place.
function dropPodShow.New(at: CFrame, landAt: number, name: string?): TPod?
	local rig = dropPodRig.New()
	if not rig then return nil end
	if name then dropPodRig.Name(rig, name) end

	local way = PodCore.FallWay(at)
	local isDown = landAt == -math.huge
	local pod: TPod = {
		Rig = rig,
		Runner = upgradePodFx.NewRunner(),
		Carrier = nil,
		At = at,
		Way = way,
		Lean = fallLean(way),
		Sky = at.Position + way * Tune.FALL_LENGTH,
		Swing = nil,
		LandAt = landAt,
		OpenAt = nil,
		ShutAt = nil,
		LiftAt = nil,
		LiftAccel = Tune.LIFT_ACCEL,
		LiftSeconds = Tune.LIFT_SECONDS,
		CoolSeconds = Tune.COOL_SECONDS,
		LightsGoal = 0,
		LightsShown = 0,
		Slit = nil,
		IsShown = false,
		IsFallHeard = false,
		IsBrakeHeard = false,
		IsLegsHeard = false,
		IsLanded = isDown,
		IsCooled = isDown,
		IsOpen = false,
		IsVisorHeard = false,
		IsSlammed = false,
		-- A pod that stands there already powers on unheard.
		IsPowerHeard = isDown,
		IsHumTried = false,
		IsLifting = false,
		Exit = nil,
		IsGone = false,
		ShockAt = -math.huge,
		Hum = nil,
		Frame = at,
		Feel = nil,
	}
	if isDown then
		dropPodRig.Place(rig, at)
		rig.Model.Parent = folderOf()
		pod.IsShown = true
	end
	return pod
end

function dropPodShow.Destroy(pod: TPod)
	pod.IsGone = true
	dropHum(pod)
	if pod.Carrier then
		meteorFx.FreeCarrier(pod.Carrier)
		pod.Carrier = nil
	end
	pod.Runner.Part:Destroy()
	dropPodRig.Destroy(pod.Rig)
end

local function yawOf(frame: CFrame): number
	local look = frame.LookVector
	return math.atan2(-look.X, -look.Z)
end

-- Where a swing has its place, how fast that is moving and its turn at `clock`: one curve from where it was to where it
-- goes, still by its end, so a pod told of another place mid swing never jumps nor stops short.
local function swungTo(swing: TSwing, clock: number): (Vector3, Vector3, number)
	local u = math.clamp((clock - swing.Since) / swing.For, 0, 1)
	local along = u * u * (3 - 2 * u)
	local carry = u * (1 - u) * (1 - u) * swing.For
	local goal = swing.To.Position
	local rate = 6 * u * (1 - u) / swing.For
	return swing.From:Lerp(goal, along) + swing.Speed * carry,
		(goal - swing.From) * rate + swing.Speed * ((1 - u) * (1 - 3 * u)),
		swing.Yaw + swing.Turn * along
end

-- A pod still falling told to come down at `at` instead (the floor under its middle, door toward -Z), at `clock` on the
-- caller's: before it is seen it simply falls there; in sight it swings over as it comes, its fire leaning with it.
function dropPodShow.Steer(pod: TPod, at: CFrame, clock: number)
	local left = pod.LandAt - clock
	if pod.IsLanded or left <= 0 then return end
	if not pod.IsShown then
		pod.At = at
		pod.Way = PodCore.FallWay(at)
		pod.Lean = fallLean(pod.Way)
		pod.Sky = at.Position + pod.Way * Tune.FALL_LENGTH
		return
	end
	local swing = pod.Swing
	local from, speed, yaw = pod.At.Position, Vector3.zero, yawOf(pod.At)
	if swing then
		from, speed, yaw = swungTo(swing, clock)
	end
	pod.Swing = {
		From = from,
		Speed = speed,
		Yaw = yaw,
		Turn = (yawOf(at) - yaw + math.pi) % (2 * math.pi) - math.pi,
		To = at,
		Since = clock,
		For = math.min(Tune.STEER_SECONDS, left),
	}
end

-- Its doors open from `at` on the caller's clock (after any shutting asked for before).
function dropPodShow.Open(pod: TPod, at: number)
	pod.OpenAt = at
	if pod.ShutAt and pod.ShutAt <= at then pod.ShutAt = nil end
	pod.IsSlammed = false
	pod.IsVisorHeard = false
end

-- Handed to another clock, `by` seconds on from this one's: everything it has been asked for falls due when it would have.
function dropPodShow.Rebase(pod: TPod, by: number)
	pod.LandAt += by
	pod.ShockAt += by
	if pod.OpenAt then
		pod.OpenAt += by
	end
	if pod.ShutAt then
		pod.ShutAt += by
	end
	if pod.LiftAt then
		pod.LiftAt += by
	end
	if pod.Swing then
		pod.Swing.Since += by
	end
	local hum = pod.Hum
	if not hum then return end
	hum.StartedAt += by
	if hum.FadeFrom then
		hum.FadeFrom += by
	end
end

-- Its doors shut from `at`.
function dropPodShow.Shut(pod: TPod, at: number)
	pod.ShutAt = at
end

-- It lifts off at `at`, climbing at `accel` (studs a second squared) and gone `seconds` after.
function dropPodShow.Lift(pod: TPod, at: number, accel: number?, seconds: number?)
	pod.LiftAt = at
	pod.LiftAccel = accel or Tune.LIFT_ACCEL
	pod.LiftSeconds = seconds or Tune.LIFT_SECONDS
end

-- Cut to at `clock`: it stands at its spot, settled, cooled and shut, its lights up, as if it had always been there,
-- with none of the landing's, cooling's or doors' sounds and jolts. Its lift-off stays as asked.
function dropPodShow.Stand(pod: TPod, clock: number)
	pod.LandAt = math.min(pod.LandAt, clock - math.max(Tune.SETTLE_SECONDS, Tune.COOL_SECONDS))
	pod.OpenAt = nil
	pod.ShutAt = nil
	pod.IsOpen = false
	pod.IsSlammed = false
	pod.IsLanded = true
	pod.IsCooled = true
	pod.IsPowerHeard = true
	pod.LightsShown = pod.LightsGoal
	if not pod.IsShown then
		pod.IsShown = true
		pod.Rig.Model.Parent = folderOf()
	end
	local carrier = pod.Carrier
	if carrier then
		meteorFx.FreeCarrier(carrier)
		pod.Carrier = nil
	end
end

-- Where a pod standing at `at` and landing at `landAt` is on its way down at `clock`.
function dropPodShow.FallAt(at: CFrame, landAt: number, clock: number): Vector3
	local share = math.max(landAt - clock, 0) / Tune.FALL_SHOWN
	return at.Position + PodCore.FallWay(at) * Tune.FALL_LENGTH * share
end

-- What burns round a pod coming down out of the sky: its shield's blaze, the meteor's fire and light on it, and the rings
-- it punches through the air. A pod's own (TPod has them), or a scene's that places a rig of its own (the tutorial's
-- fall: StationController/Fall), so every pod's fall burns alike.
export type TBurn = {
	Runner: upgradePodFx.TRunner,
	Carrier: meteorFx.TCarrier?,
	ShockAt: number,
}

function dropPodShow.NewBurn(): TBurn
	return { Runner = upgradePodFx.NewRunner(), Carrier = nil, ShockAt = -math.huge }
end

-- A frame of it on a pod at `at` falling down `way` (the way back up its path), leaned by `lean`, at `clock` (the
-- caller's).
function dropPodShow.Burn(burn: TBurn, at: Vector3, way: Vector3, lean: CFrame, clock: number)
	-- `at` is its underside (the model's floor, its bells a tenth over it): nothing burns under that.
	local blaze, fire, shock = upgradePodFx.FallPoints(at, lean)
	upgradePodFx.Run(burn.Runner, blaze, true, 1)
	local carrier = burn.Carrier
	if not carrier then
		carrier = meteorFx.NewCarrier(nil)
		burn.Carrier = carrier
		meteorFx.Light(carrier, true, fire)
	end
	carrier.Part.CFrame = CFrame.new(fire)
	if clock - burn.ShockAt >= Tune.SHOCK_EVERY then
		burn.ShockAt = clock
		upgradePodFx.Shock(shock, way)
	end
end

-- Done with: its runner gone and the meteor's fire handed back.
function dropPodShow.EndBurn(burn: TBurn)
	local carrier = burn.Carrier
	if carrier then
		meteorFx.FreeCarrier(carrier)
		burn.Carrier = nil
	end
	burn.Runner.Part:Destroy()
end

-- How many of its lights to show, and its walls' strip (nil: off).
function dropPodShow.Timer(pod: TPod, lit: number, slit: Color3?)
	pod.LightsGoal = lit
	pod.Slit = slit
end

-- Powered already as it comes down (a scene's pod whose lights were seen on before its fall): what Timer asked for shows
-- from its first frame, with no sweep or power-on heard when it lands.
function dropPodShow.Powered(pod: TPod)
	local rig = pod.Rig
	pod.LightsShown = pod.LightsGoal
	pod.IsPowerHeard = true
	dropPodRig.Lights(rig, math.floor(pod.LightsGoal))
	dropPodRig.Slit(rig, pod.Slit)
	dropPodRig.Lamp(rig, 1)
	dropPodRig.Cabin(rig, 1)
	dropPodRig.Beacon(rig, 1, 0)
end

-- Whether its doors stand open enough to walk through at `clock`.
function dropPodShow.IsOpenAt(pod: TPod, clock: number): boolean
	local openAt, shutAt = pod.OpenAt, pod.ShutAt
	if not openAt or clock < openAt + Tune.RAMP_AFTER + Tune.RAMP_FALL then return false end
	return not shutAt or shutAt < openAt or clock < shutAt
end

-- The visor's and the ramp's shares at `clock`.
local function doors(pod: TPod, clock: number): (number, number)
	local openAt, shutAt = pod.OpenAt, pod.ShutAt
	local isShutting = shutAt ~= nil and clock >= shutAt and (openAt == nil or shutAt > openAt)
	if isShutting and shutAt then
		local ramp = 1 - ease(span(clock, shutAt, Tune.SHUT_RAMP))
		local u = span(clock, shutAt + Tune.SHUT_VISOR_AFTER, Tune.SHUT_VISOR)
		return 1 - u * u, ramp
	end
	if not openAt or clock < openAt then return 0, 0 end

	local t = clock - openAt
	local visor
	if t < Tune.VISOR_AFTER then
		visor = Tune.CRACK * ease(t / Tune.CRACK_SECONDS)
	else
		local u = span(t, Tune.VISOR_AFTER, Tune.VISOR_SECONDS)
		local swing = 1 - (1 - u) ^ 3
		local over = Tune.VISOR_OVER * math.sin(u * math.pi) * (1 - u)
		visor = Tune.CRACK + (1 - Tune.CRACK) * swing + over
	end

	local fall = span(t, Tune.RAMP_AFTER, Tune.RAMP_FALL)
	local ramp = fall * fall
	local since = t - Tune.RAMP_AFTER - Tune.RAMP_FALL
	if since > 0 and since < Tune.RAMP_BOUNCE_SECONDS then
		local u = since / Tune.RAMP_BOUNCE_SECONDS
		ramp = 1 - Tune.RAMP_BOUNCE * math.abs(math.sin(u * math.pi * 2)) * (1 - u) ^ 2
	end
	return visor, ramp
end

local function land(pod: TPod)
	pod.IsLanded = true
	local at = pod.At.Position
	local carrier = pod.Carrier
	if carrier then
		meteorFx.Light(carrier, false, at + UP * 2)
		meteorFx.FreeCarrier(carrier)
		pod.Carrier = nil
	end
	meteorFx.Land(at, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD)
	upgradePodFx.Land(at)
	play("PodLand", at)
	play("DropPodSettle", at)
	if pod.Feel then pod.Feel(at, 1) end
end

-- Its fall at `left` seconds before it lands.
local function stepFall(pod: TPod, clock: number, left: number)
	local rig = pod.Rig
	if not pod.IsShown then
		pod.IsShown = true
		rig.Model.Parent = folderOf()
		dropPodRig.Legs(rig, 0)
		dropPodRig.Heat(rig, 1)
	end

	local share = left / Tune.FALL_SHOWN
	local swing = pod.Swing
	if swing then
		local spot, speed, yaw = swungTo(swing, clock)
		pod.At = if clock >= swing.Since + swing.For then swing.To else CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
		-- Back up the way it is really going, its place moving under it.
		pod.Way = ((pod.Sky - spot) / Tune.FALL_SHOWN - speed * (1 - share)).Unit
		pod.Lean = fallLean(pod.Way)
	end
	local way = pod.Way
	local at = pod.At.Position:Lerp(pod.Sky, share)
	-- Leaned down its path, coming upright over the last of it as it brakes.
	local upright = 1 - ease(share / Tune.UPRIGHT_FROM)
	local lean = pod.Lean:Lerp(CFrame.identity, upright)
	local spin = CFrame.Angles(0, Tune.SPIN * 2 * math.pi * share, 0)
	local frame = CFrame.new(at) * lean * pod.At.Rotation * spin
	pod.Frame = frame
	dropPodRig.Place(rig, frame)
	dropPodRig.Legs(rig, 1 - ease(share / Tune.LEGS_FROM))
	dropPodRig.Thrust(rig, 1 - span(share, 0, Tune.BRAKE_FROM))

	dropPodShow.Burn(pod, at, way, lean, clock)
	if not pod.IsFallHeard then
		pod.IsFallHeard = true
		play("PodFall", pod.At.Position + way * Tune.FALL_LENGTH * 0.3)
	end
	-- Its legs letting go and its bells braking ride it down: each built into its landing.
	local legsLeft = Tune.LEGS_FROM * Tune.FALL_SHOWN
	if not pod.IsLegsHeard and left <= legsLeft then
		pod.IsLegsHeard = true
		if left > legsLeft - Tune.CUE_LATE then SoundsCore.PlayNamedOnPart(SOUNDS, "DropPodLegs", rig.Heart) end
	end
	local brakeLeft = Tune.BRAKE_FROM * Tune.FALL_SHOWN
	if not pod.IsBrakeHeard and left <= brakeLeft then
		pod.IsBrakeHeard = true
		if left > brakeLeft - Tune.CUE_LATE then SoundsCore.PlayNamedOnPart(SOUNDS, "DropPodBrake", rig.Heart) end
	end
end

-- Down: sunk into its crater and sprung back, rocking, cooling, its doors and lights as asked.
local function stepDown(pod: TPod, clock: number, dt: number)
	local rig = pod.Rig
	local age = clock - pod.LandAt
	local sink, rock = 0, CFrame.identity
	if age < Tune.SETTLE_SECONDS then
		local decay = math.exp(-Tune.SETTLE_RATE * age)
		local wave = math.cos(age * Tune.SETTLE_FREQUENCY)
		sink = -Tune.SINK * decay * wave
		rock =
			CFrame.Angles(Tune.ROCK * decay * math.sin(age * Tune.SETTLE_FREQUENCY), 0, Tune.ROCK * 0.6 * decay * wave)
	end
	local frame = pod.At * CFrame.new(0, sink, 0) * rock
	pod.Frame = frame
	dropPodRig.Place(rig, frame)
	dropPodRig.Legs(rig, 1)

	local heat = 1 - span(age, 0, pod.CoolSeconds)
	dropPodRig.Heat(rig, heat)
	dropPodRig.Thrust(rig, 0.6 * (1 - span(age, 0, 0.5)))
	upgradePodFx.Run(pod.Runner, pod.At, false, heat)
	if not pod.IsCooled and heat <= 0 then
		pod.IsCooled = true
		upgradePodFx.Cool(pod.Runner, pod.At.Position)
		play("PodCool", pod.At.Position)
	end

	local visor, ramp = doors(pod, clock)
	dropPodRig.Visor(rig, visor)
	dropPodRig.Ramp(rig, ramp)
	local openAt, shutAt = pod.OpenAt, pod.ShutAt
	local isShutting = shutAt ~= nil and clock >= shutAt and (openAt == nil or shutAt > openAt)
	if openAt and clock >= openAt and not isShutting then
		if not pod.IsOpen then
			pod.IsOpen = true
			play("PodUnlatch", frame * dropPodRig.Points.Window)
		end
		if not pod.IsVisorHeard and clock >= openAt + Tune.VISOR_AFTER then
			pod.IsVisorHeard = true
			play("DropPodVisor", frame * dropPodRig.Points.Window)
		end
		if not pod.IsSlammed and clock >= openAt + Tune.RAMP_AFTER + Tune.RAMP_FALL then
			pod.IsSlammed = true
			local foot = frame * dropPodRig.Points.RampFoot
			upgradePodFx.DoorDown(foot)
			play("PodDoorSlam", foot)
			if pod.Feel then pod.Feel(foot, 0.3) end
		end
	elseif isShutting and pod.IsOpen then
		pod.IsOpen = false
		pod.IsSlammed = false
		play("PodDoorClose", frame * dropPodRig.Points.Window)
	end

	-- Its lights sweep up to what is asked and drop to it at once; the beacon comes up with the first of them.
	local goal = pod.LightsGoal
	local isLit = openAt == nil or clock >= openAt
	if pod.LightsShown < goal and isLit then
		local before = math.floor(pod.LightsShown)
		pod.LightsShown = math.min(pod.LightsShown + Tune.LIGHT_RATE * dt, goal)
		local now = math.floor(pod.LightsShown)
		if now > before and now % 2 == 0 then
			SoundsCore.PlayWorldClimb(SOUNDS, "PodCharge", frame * dropPodRig.Points.Middle, 1 + 0.06 * now)
		end
	elseif pod.LightsShown > goal then
		pod.LightsShown = goal
	end
	dropPodRig.Lights(rig, math.floor(pod.LightsShown))
	dropPodRig.Slit(rig, if isLit then pod.Slit else nil)
	local isPowered = isLit and (goal > 0 or pod.Slit ~= nil)
	-- Powered: its lights done sweeping up, it powers on and hums while it stands.
	if isPowered and pod.LightsShown >= goal then
		if not pod.IsPowerHeard then
			pod.IsPowerHeard = true
			play("DropPodPowerOn", frame * dropPodRig.Points.Top)
		end
		startHum(pod, clock)
	end
	stepHum(pod, clock)
	dropPodRig.Lamp(rig, if isPowered then 1 else 0)
	dropPodRig.Cabin(rig, if isPowered or pod.IsOpen then 1 else 0.3)
	if isPowered then
		local t = if openAt then math.max(clock - openAt, 0) else math.huge
		local spring = 1
			- math.exp(-Tune.BEACON_DAMP * Tune.BEACON_HZ * 2 * math.pi * t)
				* math.cos(Tune.BEACON_HZ * 2 * math.pi * t)
		dropPodRig.Beacon(rig, if t > 2 then 1 else spring, 0)
	end
end

-- Lifting off `t` seconds in.
local function stepLift(pod: TPod, clock: number, t: number)
	local rig = pod.Rig
	local hum = pod.Hum
	if hum and not hum.FadeFrom then hum.FadeFrom = clock end
	stepHum(pod, clock)
	if not pod.IsLifting then
		pod.IsLifting = true
		local at = pod.At.Position
		play("PodLiftOff", at)
		upgradePodFx.Lift(at)
		if pod.Feel then pod.Feel(at, 0.6) end
	end

	local climb = math.max(t - Tune.LIFT_DELAY, 0)
	local height = 0.5 * pod.LiftAccel * climb * climb
	local shake = Tune.LIFT_SHAKE * (1 - span(t, Tune.LIFT_DELAY, 0.8))
	local jitter =
		CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, (math.random() - 0.5) * shake)
	local frame = pod.At * CFrame.new(0, height, 0) * jitter
	local exit = pod.Exit
	if t >= pod.LiftSeconds then
		if not exit then
			exit = skyExit.New(rig.Model, clock)
			pod.Exit = exit
		end
		local placed = skyExit.Step(exit, frame, clock)
		if not placed then
			pod.IsGone = true
			dropHum(pod)
			rig.Model.Parent = nil
			upgradePodFx.Run(pod.Runner, pod.Frame, false, 0)
			return
		end
		frame = placed
	end
	pod.Frame = frame
	dropPodRig.Place(rig, frame)
	dropPodRig.Visor(rig, 0)
	dropPodRig.Ramp(rig, 0)
	dropPodRig.Thrust(rig, 1)
	dropPodRig.Legs(rig, 1 - ease(span(t, Tune.LIFT_DELAY + 0.15, 0.7)))
	dropPodRig.Heat(rig, 0.25 * span(t, 0, 1))
	-- Its fire under it while it climbs: the blaze turned over, so it pours down out of its bells. Out as it shrinks
	-- away, what it shed left behind it.
	upgradePodFx.Run(pod.Runner, frame * CFrame.new(0, -0.6, 0) * CFrame.Angles(math.pi, 0, 0), exit == nil, 1)
end

-- One frame of it at `clock` (the caller's), `dt` since the last.
function dropPodShow.Step(pod: TPod, clock: number, dt: number)
	if pod.IsGone then return end
	local liftAt = pod.LiftAt
	if liftAt and clock >= liftAt and pod.IsLanded then
		stepLift(pod, clock, clock - liftAt)
		return
	end

	local left = pod.LandAt - clock
	if left > Tune.FALL_SHOWN then return end
	if left > 0 then
		stepFall(pod, clock, left)
		return
	end
	if not pod.IsLanded then
		if pod.Swing then pod.At = pod.Swing.To end
		if not pod.IsShown then
			-- Skipped past its fall: it stands there.
			pod.IsShown = true
			pod.Rig.Model.Parent = folderOf()
		end
		land(pod)
	end
	stepDown(pod, clock, dt)
end

return dropPodShow
