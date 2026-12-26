-- A drop pod in a run as this client draws it (PodController): its fall out of orbit on fire, shock rings punched
-- through the air, its legs coming down and its bells braking, its landing in the meteor's blast and crater, settling
-- and cooling, its visor lifting and its ramp slamming down, its lights coming on, its doors shutting, and its lift-off
-- on its fire. It is the upgrade pod's make, so it wears that pod's blaze, steam and sounds (upgradePodFx, meteorFx),
-- and its own where the two differ (the DropPod cues: Sounds.md, "The drop pods").
-- On a map with a rock roof (bore.RoofOver) it is the one with a drill: it grinds in through the roof, straight down, bites
-- the floor and slams onto its foot, and its lift-off is a dive: away down into the floor, which closes over it.
-- Each move is asked for by a time on the caller's clock (a scene's, or the rest's): Step plays whatever is due, so a
-- scene skipped ahead lands where it should.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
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
	-- The fall is drawn over its last FALL_SHOWN seconds, down a path FALL_LENGTH long (PodCore.FallWay), turning SPIN of
	-- a turn and punching a shock ring every SHOCK_EVERY.
	FALL_SHOWN = 2.2,
	FALL_LENGTH = 320,
	SPIN = 0.5,
	SHOCK_EVERY = 0.15,
	-- Over the last of it: it comes upright, its legs come down and its bells burn to brake.
	UPRIGHT_FROM = 0.3,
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
	-- Through a rock roof: shown from BORE_SHOWN before it is down (the roof crumbling), its body shuddering as the rock
	-- holds it (BORE_SHAKE studs, BORE_TWIST radians), its legs down between the roof and the floor, its drill running down
	-- over BORE_STOP once it stands. BORE_BODY is how it is built, BORE_RADIUS its cutter's. The hull it scraped is this hot.
	BORE_SHOWN = 2.6,
	BORE_BODY = table.freeze({ Under = 7.1, Top = 11.7 }),
	BORE_RADIUS = 4.7,
	BORE_SHAKE = 0.12,
	BORE_TWIST = 0.05,
	BORE_STOP = 0.9,
	BORE_HULL = 0.5,
	-- BoreIn breaks the roof this far in, and BoreLand bites as it starts.
	BORE_IN_LEAD = 0.65,
	-- Leaving: its shake as its drill comes up to speed.
	DIVE_SHAKE = 0.1,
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

-- A pod that drills: its way in, the rock over it and the floor under it, and what has happened of it.
type TBore = {
	Plan: bore.TPlan,
	Runner: boreFx.TRunner,
	RoofColor: Color3?,
	FloorColor: Color3,
	IsInHeard: boolean,
	HasBroken: boolean,
	IsThrough: boolean,
	HasBitten: boolean,
	HasDived: boolean,
	IsUnder: boolean,
}

export type TPod = {
	Rig: dropPodRig.TRig,
	-- Nil under an open sky.
	Bore: TBore?,
	Runner: upgradePodFx.TRunner,
	Carrier: meteorFx.TCarrier?,
	-- Where it stands, and the way back up its fall.
	At: CFrame,
	Way: Vector3,
	Lean: CFrame,
	-- Where up its fall it is first seen.
	Sky: Vector3,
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
	-- A scene's: its landing at this share of its loudness, with no settling heard after it, and the floor it breaks up
	-- standing this long.
	LandVolume: number?,
	CraterHold: number?,
	IsSettleHushed: boolean?,
	-- A scene's too, nil for every other: how far up its visor is while its doors stand open (a share, nil for its
	-- own), its bells lit so long before it lifts, how loud its lift-off is (0: not heard), and where it is once it has
	-- lifted at `clock` and `height` studs up its own climb (nil for straight up).
	VisorAt: ((clock: number) -> number?)?,
	BellsBefore: number?,
	LiftVolume: number?,
	Flight: ((clock: number, height: number) -> CFrame?)?,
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

local function play(name: string, at: Vector3, volumeScale: number?)
	SoundsCore.PlayWorldNamed(SOUNDS, name, at, volumeScale)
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

-- How long before it lands its fall is drawn (and heard).
dropPodShow.FALL_SHOWN = Tune.FALL_SHOWN

-- A pod to stand at `at` (the floor under its middle, door toward -Z), landing at `landAt` on the caller's clock
-- (-math.huge: it stands there already, cold). `name` goes on its plate. Nil when the model is not in the place.
function dropPodShow.New(at: CFrame, landAt: number, name: string?): TPod?
	local roof, roofColor = bore.RoofOver(at.Position)
	local rig = dropPodRig.New(roof ~= nil)
	if not rig then return nil end
	if name then dropPodRig.Name(rig, name) end

	local way = if roof then UP else PodCore.FallWay(at)
	local isDown = landAt == -math.huge
	local pod: TPod = {
		Rig = rig,
		Bore = if roof
			then {
				Plan = bore.Plan(Tune.BORE_BODY, roof),
				Runner = boreFx.NewRunner(Tune.BORE_RADIUS),
				RoofColor = roofColor,
				FloorColor = boreFx.FloorColor(at.Position),
				IsInHeard = false,
				HasBroken = false,
				IsThrough = false,
				HasBitten = false,
				HasDived = false,
				IsUnder = false,
			}
			else nil,
		Runner = upgradePodFx.NewRunner(),
		Carrier = nil,
		At = at,
		Way = way,
		Lean = fallLean(way),
		Sky = at.Position + way * Tune.FALL_LENGTH,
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
	if pod.Bore then boreFx.FreeRunner(pod.Bore.Runner) end
	dropPodRig.Destroy(pod.Rig)
end

-- A pod still falling told to come down at `at` instead (the floor under its middle, door toward -Z): before it is seen
-- it simply falls there. In sight (a word that came late) it stays on the line from where it was first seen, so it bends
-- by next to nothing up there and never swings.
function dropPodShow.Steer(pod: TPod, at: CFrame)
	if pod.IsLanded then return end
	local drill = pod.Bore
	if drill then
		-- Seen in the rock already, it comes down where it was going.
		if pod.IsShown then return end
		pod.At = at
		local roof, roofColor = bore.RoofOver(at.Position)
		drill.Plan = bore.Plan(Tune.BORE_BODY, roof or bore.Tune.ROOF)
		drill.RoofColor, drill.FloorColor = roofColor, boreFx.FloorColor(at.Position)
		return
	end
	pod.At = at
	if pod.IsShown then
		pod.Way = (pod.Sky - at.Position).Unit
	else
		pod.Way = PodCore.FallWay(at)
		pod.Sky = at.Position + pod.Way * Tune.FALL_LENGTH
	end
	pod.Lean = fallLean(pod.Way)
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
	local roof = bore.RoofOver(at.Position)
	if roof then
		-- Seen from the rock down: it is where its roof is until it is through it.
		local height = bore.HeightAt(bore.Plan(Tune.BORE_BODY, roof), math.max(landAt - clock, 0))
		return at.Position + UP * math.min(height, roof)
	end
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
	local drill = pod.Bore
	if drill then
		boreFx.Land(at, Tune.BORE_RADIUS, Tune.CRATER_HOLD, drill.FloorColor, pod.At.LookVector)
	else
		meteorFx.Land(at, Tune.LAND_RADIUS, false, pod.CraterHold or Tune.CRATER_HOLD)
		play("PodLand", at, pod.LandVolume)
	end
	upgradePodFx.Land(at)
	if not pod.IsSettleHushed then play("DropPodSettle", at) end
	if pod.Feel then pod.Feel(at, 1) end
end

-- A shudder of up to `size` studs and `twist` radians, at `clock`.
local function shudder(clock: number, size: number, twist: number): CFrame
	return CFrame.new(math.noise(clock * 23, 1.7) * size, 0, math.noise(clock * 21, 6.1) * size)
		* CFrame.Angles(0, math.noise(clock * 13, 3.3) * twist, 0)
end

-- Its way in through the rock at `left` seconds before it is down.
local function stepBore(pod: TPod, drill: TBore, clock: number, left: number, dt: number)
	local rig = pod.Rig
	local plan = drill.Plan
	if not pod.IsShown then
		pod.IsShown = true
		rig.Model.Parent = folderOf()
		dropPodRig.Legs(rig, 0)
		dropPodRig.Heat(rig, Tune.BORE_HULL)
	end

	local foot = pod.At.Position
	local height = bore.HeightAt(plan, left)
	local isHeld = left > plan.ClearAt or left < plan.BiteAt
	local shake = if isHeld then shudder(clock, Tune.BORE_SHAKE, Tune.BORE_TWIST) else CFrame.identity
	local frame = pod.At * CFrame.new(0, height, 0) * shake
	pod.Frame = frame
	dropPodRig.Place(rig, frame)
	dropPodRig.Legs(rig, ease(1 - span(left, plan.BiteAt, plan.ClearAt - plan.BiteAt)))
	dropPodRig.Drill(rig, 1, dt)
	dropPodRig.DrillHeat(rig, 1)

	local roof = foot + UP * plan.Roof
	if not drill.IsInHeard and left <= plan.BreakAt + Tune.BORE_IN_LEAD then
		drill.IsInHeard = true
		if left > plan.BreakAt then play("BoreIn", roof) end
	end
	if not drill.HasBroken then
		boreFx.Crumble(drill.Runner, roof, 1 - span(left, plan.BreakAt, Tune.BORE_SHOWN - plan.BreakAt))
		if left > plan.BreakAt then return end
		drill.HasBroken = true
		boreFx.Crumble(drill.Runner, roof, 0)
		boreFx.Break(drill.Runner, roof, foot.Y, drill.RoofColor)
		if pod.Feel then pod.Feel(roof, 0.45) end
	end
	if not drill.IsThrough and left <= plan.ClearAt then
		drill.IsThrough = true
		boreFx.Through(drill.Runner, foot.Y)
	end
	if not drill.HasBitten and left <= plan.BiteAt then
		drill.HasBitten = true
		boreFx.Bite(drill.Runner, foot, drill.FloorColor, pod.At.LookVector)
		play("BoreLand", foot, pod.LandVolume)
		if pod.Feel then pod.Feel(foot, 0.4) end
	end
	local body = plan.Body
	local at = foot.Y + height
	boreFx.Grind(drill.Runner, foot, at - body.Under, at + body.Top, roof.Y, 1, drill.RoofColor, drill.FloorColor)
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
	if not pod.Bore then dropPodRig.Heat(rig, heat) end
	local bells, liftAt = pod.BellsBefore, pod.LiftAt
	local lit = if bells and liftAt then 0.8 * ease((clock - liftAt + bells) / bells) else 0
	dropPodRig.Thrust(rig, math.max(0.6 * (1 - span(age, 0, 0.5)), lit))
	local drill = pod.Bore
	if drill then
		-- Under the floor its drill runs down, the last of its sparks round its foot.
		dropPodRig.Heat(rig, heat * Tune.BORE_HULL)
		local power = 1 - span(age, 0, Tune.BORE_STOP)
		dropPodRig.Drill(rig, power * power, dt)
		dropPodRig.DrillHeat(rig, heat)
		local foot = pod.At.Position
		boreFx.Grind(drill.Runner, foot, foot.Y - 1, foot.Y + 1, nil, 1 - span(age, 0, 0.35), nil, drill.FloorColor)
	end
	-- What fell out of the sky burns on out of its roof; what drilled in only steams.
	upgradePodFx.Run(pod.Runner, pod.At, false, if drill then 0 else heat)
	if not pod.IsCooled and heat <= 0 then
		pod.IsCooled = true
		upgradePodFx.Cool(pod.Runner, pod.At.Position)
		play("PodCool", pod.At.Position)
	end

	local visor, ramp = doors(pod, clock)
	local openAt, shutAt = pod.OpenAt, pod.ShutAt
	local isShutting = shutAt ~= nil and clock >= shutAt and (openAt == nil or shutAt > openAt)
	local visorAt = pod.VisorAt
	if visorAt and not isShutting then visor = visorAt(clock) or visor end
	dropPodRig.Visor(rig, visor)
	dropPodRig.Ramp(rig, ramp)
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

-- Away down through the floor, `t` seconds in: its drill up to speed on its foot, then under, and the floor closed on it.
local function stepDive(pod: TPod, drill: TBore, clock: number, t: number, dt: number)
	local rig = pod.Rig
	local hum = pod.Hum
	if hum and not hum.FadeFrom then hum.FadeFrom = clock end
	stepHum(pod, clock)
	local foot = pod.At.Position
	if not pod.IsLifting then
		pod.IsLifting = true
		upgradePodFx.Run(pod.Runner, pod.At, false, 0)
		boreFx.Start(foot)
		play("BoreOut", foot)
	end
	local power = bore.SpinUp(t)
	if not drill.HasDived and t >= bore.Tune.SPIN_UP then
		drill.HasDived = true
		boreFx.Bite(drill.Runner, foot, drill.FloorColor, pod.At.LookVector, true)
		boreFx.Crater(foot, Tune.BORE_RADIUS, bore.Tune.SINK * 2, drill.FloorColor)
		if pod.Feel then pod.Feel(foot, 0.6) end
	end

	local body = drill.Plan.Body
	local sunk, isUnder, isOut = bore.SunkAt(body, t, boreFx.DeepAt(foot))
	local frame = pod.At * CFrame.new(0, -sunk, 0) * shudder(clock, Tune.DIVE_SHAKE * power, Tune.BORE_TWIST * power)
	pod.Frame = frame
	dropPodRig.Place(rig, frame)
	dropPodRig.Visor(rig, 0)
	dropPodRig.Ramp(rig, 0)
	-- Its feet let go of the floor as its drill takes it.
	dropPodRig.Legs(rig, 1 - ease(span(t, bore.Tune.SPIN_UP, 0.45)))
	dropPodRig.Drill(rig, power, dt)
	dropPodRig.DrillHeat(rig, power)
	dropPodRig.Heat(rig, Tune.BORE_HULL * span(t, 0.3, 1))
	boreFx.Grind(drill.Runner, foot, foot.Y - 1, foot.Y - sunk + body.Top, nil, power, nil, drill.FloorColor)
	if isUnder and not drill.IsUnder then
		drill.IsUnder = true
		boreFx.Quiet(drill.Runner)
		boreFx.Close(foot, Tune.BORE_RADIUS, drill.FloorColor)
		if pod.Feel then pod.Feel(foot, 0.35) end
	end
	if not isOut then return end
	pod.IsGone = true
	dropHum(pod)
	rig.Model.Parent = nil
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
		if pod.LiftVolume ~= 0 then play("PodLiftOff", at, pod.LiftVolume) end
		upgradePodFx.Lift(at)
		if pod.Feel then pod.Feel(at, 0.6) end
	end

	local climb = math.max(t - Tune.LIFT_DELAY, 0)
	local height = 0.5 * pod.LiftAccel * climb * climb
	local shake = Tune.LIFT_SHAKE * (1 - span(t, Tune.LIFT_DELAY, 0.8))
	local jitter =
		CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, (math.random() - 0.5) * shake)
	local flight = pod.Flight
	local flown = if flight then flight(clock, height) else nil
	local frame = (flown or pod.At * CFrame.new(0, height, 0)) * jitter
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
	local drill = pod.Bore
	if liftAt and clock >= liftAt and pod.IsLanded then
		if drill then
			stepDive(pod, drill, clock, clock - liftAt, dt)
			return
		end
		stepLift(pod, clock, clock - liftAt)
		return
	end

	local left = pod.LandAt - clock
	if left > (if drill then Tune.BORE_SHOWN else Tune.FALL_SHOWN) then return end
	if left > 0 and drill then
		stepBore(pod, drill, clock, left, dt)
		return
	elseif left > 0 then
		stepFall(pod, clock, left)
		return
	end
	if not pod.IsLanded then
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
