--!native
-- The young dragon under a rider (Dragon Ride), on a movement of its own (YoungFeet, YoungRow, YoungTune) and the big one's
-- bones (Pose, Tail, Skin). It does not steer itself: its rider's root says where it is, how fast it goes and which way; it
-- picks a gait for that and turns after them with its head first, gathers under a jump with one beat of its wings, comes down
-- on them and lands with its weight; left standing it looks about. Everything inside is in the big one's studs
-- (YoungRest.Unit of the world's); the caller speaks the world's.
local Feet = require(script.Parent.YoungFeet)
local Fire = require(script.Parent.Fire)
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local Skin = require(script.Parent.Skin)
local Tail = require(script.Parent.Tail)
local YoungRest = require(script.Parent.YoungRest)
local YoungRow = require(script.Parent.YoungRow)
local YoungTune = require(script.Parent.YoungTune)

local between, wrap = Maths.Between, Maths.Wrap
local BONE = Pose.BONE
local COUNT = #Rest.BONES
local STEP = 1 / 30
local TAU_AND_HALF = 3 * math.pi
-- What turns with its skull.
local HEADED = { BONE.Head, BONE.Jaw, BONE.Tongue }

local Ride = table.freeze({
	-- How hard it speeds up or stops, of its own studs a second a second, for the most its body does about it.
	PUSH = 170,
	-- A stop shorter than this is none (its studs a second lost while it still goes this fast).
	BRAKE_FROM = 10,
	-- What a start and a stop throw its body with (Surge a second).
	STARTS = 19,
	STOPS = 36,
	STOPS_OVER = 0.08,
	-- In the air: open wings, how quickly, and laid again; the cup of a landing let go of.
	OPEN_RATE = 22,
	FOLD_RATE = 5.5,
	SETTLE_RATE = 9,
	NOSE_RATE = 11,
	-- It comes down on its wings: how much slower than its rider's root (studs a second, the world's), how high over it at the
	-- most, and how quickly it sinks the rest once the root is down.
	GLIDE = 9,
	GLIDE_MOST = 1.2,
	GLIDE_DROP = 90,
	-- A landing drops it by its fall (the big one's studs a second).
	LAND = 0.2,
	LAND_LEAST = 7,
	LAND_MOST = 17,
	-- The floor's height and slope under it are taken this quickly; the most it lies on one (radians); hands ahead of hinds.
	GROUND_RATE = 16,
	SLOPE_RATE = 9,
	SLOPE_MOST = 0.5,
	SLOPE_SPAN = 5.6,
	SLOPE_FROM = 5,
	CLIMB_RATE = 14,
	STEP_MOST = 4,
	-- Standing this long it breathes a lick of fire, and again each time after (seconds, least and most).
	LICK_LEAD = 0.1,
	-- Between its lips, from its head's joint: ahead, up, and how far the flame rises a stud ahead.
	MOUTH = table.freeze({ 5.3, -1.4, 0.1 }),
	LICK_FIRST = 6,
	LICK_LEAST = 11,
	LICK_MOST = 19,
	-- Low before its rider's own eyes, how quickly.
	DUCK_RATE = 10,
	-- A jump somewhere else (the world's studs in a frame) is no run.
	TELEPORT = 12,
	-- Left standing, its next small thing comes after this long (seconds, least and most): it looks at something (degrees
	-- aside and up, and its head tilted), shifts its weight, shuffles its wings.
	IDLE_FIRST = 1.1,
	IDLE_LEAST = 1.6,
	IDLE_MOST = 3.4,
	IDLE_LOOK = 46,
	IDLE_UP = 13,
	IDLE_TILT = 15,
	IDLE_LEAN = 0.55,
	-- How much of that look it takes on a stage (dragonRide.Stage), toward the lens and away from it, which stands ahead and to
	-- its right there: all of it brought its head over its rider's face for seconds at a time.
	STAGE_NEAR = 0.1,
	STAGE_AWAY = 0.6,
})

export type TCue = "Step" | "Jump" | "Land" | "Lick" | "Stroke"

-- What it remembers between two frames; distances, turns and places are the kit's (dragonBody/State).
export type TYoung = {
	Time: number,
	X: number,
	Y: number,
	Face: number,
	Ground: number,
	Slope: number,
	Turning: number,
	-- The rider's way in the world and in its own space, eased, and how hard that changes (of PUSH).
	GoX: number,
	GoY: number,
	AlongPace: number,
	AcrossPace: number,
	Pace: number,
	Along: number,
	Across: number,
	-- "stand", "walk", "trot" or "gallop", and how far its body is in each.
	Gait: string,
	IsGoing: boolean,
	Going: number,
	Walk: number,
	Trot: number,
	Gallop: number,
	Run: number,
	Back: number,
	Bound: number,
	Phase: number,
	Cycle: number,
	Stand: number,
	Lead: number,
	Brake: number,
	Skid: number,
	StillFor: number,
	Off: number,
	-- What it is about while it stands: a look aside and up, a tilt of the head, a lean, a shuffle of the wings.
	IdleAt: number,
	LookX: number,
	LookY: number,
	TiltTo: number,
	LeanX: number,
	ShrugFor: number,
	Shrug: number,
	IsAir: boolean,
	AirFor: number,
	Open: number,
	Cup: number,
	Nose: number,
	Duck: number,
	Fire: Fire.TFire,
	Feet: { Feet.TFoot },
	Row: { number },
	[string]: any,
}

export type TMount = {
	Mind: TYoung,
	Skin: Skin.TSkin,
	Tail: Tail.TTail,
	Bones: Pose.TPose,
	Shown: { number },
	Unit: number,
	HasPlace: boolean,
	Random: Random,
	-- Off the floor: its own height over its rider's root (the world's studs), and how fast it fell.
	Over: number,
	OverSpeed: number,
	Fall: number,
	LastFloor: number,
	-- Its feet look for the floor themselves (near the camera); else they take it as it lies under its rider.
	IsNear: boolean,
	-- It stands on a screen's stage (dragonRide.Stage).
	IsStaged: boolean,
	IsOwedLanding: boolean,
	LickAt: number,
	LickUntil: number,
	-- What it did this frame: each cue, how hard (0 to 1), and where on the floor.
	Cues: { TCue },
	Strengths: { number },
	Places: { Vector3 },
	Root: CFrame,
}

local Mount = {}

local offsets = table.create(COUNT * 3, 0)
for index = 1, COUNT do
	local parent = Rest.PARENTS[index]
	for axis = 1, 3 do
		local own = YoungRest.Heads[(index - 1) * 3 + axis]
		offsets[(index - 1) * 3 + axis] = if parent == 0 then own else own - YoungRest.Heads[(parent - 1) * 3 + axis]
	end
end
local SHAPE: Skin.TShape = { Name = "YoungDragon", Heads = YoungRest.Heads, Offsets = offsets, Unit = YoungRest.Unit }
-- Every spring at rest and every share at none.
local ZEROS = {
	"Time",
	"X",
	"Y",
	"Face",
	"Ground",
	"Slope",
	"Climb",
	"Gains",
	"LastSpeed",
	"Turning",
	"GoX",
	"GoY",
	"AlongPace",
	"AcrossPace",
	"Pace",
	"Along",
	"Across",
	"Going",
	"Walk",
	"Trot",
	"Gallop",
	"Run",
	"Back",
	"Brake",
	"Skid",
	"StillFor",
	"Off",
	"LookX",
	"LookY",
	"TiltTo",
	"LeanX",
	"ShrugFor",
	"Flying",
	"Rise",
	"Shrug",
	"AirFor",
	"Open",
	"Cup",
	"Nose",
	"Duck",
	"Dip",
	"DipSpeed",
	"Bank",
	"BankSpeed",
	"Surge",
	"SurgeSpeed",
	"Side",
	"SideSpeed",
	"Fore",
	"ForeSpeed",
	"Aft",
	"AftSpeed",
	"ShiftX",
	"ShiftXSpeed",
	"ShiftY",
	"ShiftYSpeed",
	"LookUp",
	"LookUpSpeed",
	"Tilt",
	"TiltSpeed",
	"HeadHeave",
	"HeadSpeed",
	"HeadTo",
	"Sink",
	"SinkSpeed",
	"Thrust",
	"Stops",
	"Turn",
}

local function cue(mount: TMount, name: TCue, strength: number, place: Vector3)
	table.insert(mount.Cues, name)
	table.insert(mount.Strengths, strength)
	table.insert(mount.Places, place)
end

local function newMind(): TYoung
	local mind = {
		Gait = "stand",
		IsGoing = false,
		IsAir = false,
		Bound = 1,
		Phase = 0,
		Cycle = 0.5,
		Stand = 0.3,
		Lead = 1,
		IdleAt = Ride.IDLE_FIRST,
		Neck = table.create(5, 0),
		NeckSpeed = table.create(5, 0),
		Tail = table.create(6, 0),
		TailSpeed = table.create(6, 0),
		TailWay = table.create(6, 0),
		Wing = { 0, 0 },
		WingSpeed = { 0, 0 },
		Fire = Fire.New(),
		Feet = Feet.All(),
		Row = table.clone(Rest.BASE),
		Before = table.clone(Rest.BASE),
		WingRow = table.clone(Rest.BASE),
		Pose = Pose.New(),
		Poles = { -0.3, -1, 0, -0.3, -1, 0, -0.38, 1, 0, -0.38, 1, 0 },
	} :: any
	for _, name in ZEROS do
		mind[name] = 0
	end
	return mind
end

-- One in `parent`. `floorAt`: the floor's height at a place of the world, looked for from `fromY` (nil: flat under its rider).
function Mount.New(parent: Instance, seed: number, floorAt: ((x: number, z: number, fromY: number) -> number?)?): TMount
	local mind = newMind()
	local mount: TMount = {
		Mind = mind,
		Skin = Skin.New(parent, SHAPE),
		Tail = Tail.New(),
		Bones = Pose.New(),
		Shown = mind.Row,
		Unit = YoungRest.Unit,
		HasPlace = false,
		Random = Random.new(seed),
		Over = 0,
		OverSpeed = 0,
		Fall = 0,
		LastFloor = 0,
		IsNear = true,
		IsStaged = false,
		IsOwedLanding = false,
		LickAt = Ride.LICK_FIRST,
		LickUntil = 0,
		Cues = {},
		Strengths = {},
		Places = {},
		Root = CFrame.identity,
	}
	-- The floor as it lies under the rider; a foot near the camera and on its way down looks for its own, again once its place
	-- has moved.
	local askedX, askedY, found = { 1e9, 1e9, 1e9, 1e9 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	mind.FloorAt = function(foot: Feet.TFoot, x: number, y: number): number
		local lies = mind.Ground
			+ math.tan(mind.Slope) * (-math.sin(mind.Face) * (x - mind.X) + math.cos(mind.Face) * (y - mind.Y))
		if not floorAt or not mount.IsNear or foot.IsUp and foot.Way < 0.35 then return lies end
		local index, unit = foot.Index, mount.Unit
		if math.abs(askedX[index] - x) + math.abs(askedY[index] - y) > 0.8 then
			askedX[index], askedY[index] = x, y
			local height = floorAt(x * unit, -y * unit, lies * unit + 2.5)
			found[index] = if height then height / unit else 1e9
		end
		return if math.abs(found[index] - lies) < Ride.STEP_MOST then found[index] else lies
	end
	mind.Landed = function(foot: Feet.TFoot, strength: number)
		-- The weight comes onto it a moment after it is down.
		mind.DipSpeed -= strength * (if foot.IsHand then 0.9 else 0.6)
		local unit = mount.Unit
		cue(mount, "Step", strength, Vector3.new(foot.X, foot.Floor, -foot.Y) * unit)
	end
	return mount
end

local function towards(from: number, to: number, rate: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-rate * dt))
end

-- The gait for a pace, kept until it is well out of it.
local function gaitFor(mind: TYoung, pace: number, along: number): string
	local gait = mind.Gait
	local walkTo = YoungTune.WALK_TO
		+ (if gait == "walk" then YoungTune.KEEP elseif gait == "stand" then 0 else -YoungTune.KEEP)
	local trotTo = YoungTune.TROT_TO
		+ (if gait == "gallop" then -YoungTune.KEEP elseif gait == "stand" then 0 else YoungTune.KEEP)
	if pace < walkTo then return "walk" end
	-- Backward and sidelong it never gallops.
	if pace < trotTo or along < 0.35 then return "trot" end
	return "gallop"
end

-- Its rider's way made its own: pace, turning, gait and beat.
local function steer(mount: TMount, dt: number, velocity: Vector3, facing: number, look: number)
	local mind, unit = mount.Mind, mount.Unit
	local vx, vy = velocity.X / unit, -velocity.Z / unit
	local speed = math.sqrt(vx * vx + vy * vy)
	local isStill = speed < YoungTune.STILL / unit
	if isStill then
		vx, vy, speed = 0, 0, 0
	end

	-- It turns after them.
	local err = wrap(facing - mind.Face)
	local want = math.clamp(err * YoungTune.TURN_RATE, -YoungTune.TURN_MOST, YoungTune.TURN_MOST)
	mind.Turning = towards(mind.Turning, want, YoungTune.TURN_EASE, dt)
	mind.Face += mind.Turning * dt
	mind.Off = wrap(look - mind.Face)
	if math.abs(mind.Turning) > 0.5 then mind.Lead = towards(mind.Lead, if mind.Turning > 0 then -1 else 1, 6, dt) end

	local share = 1 - math.exp(-YoungTune.PACE_RATE * dt)
	local ax, ay = (vx - mind.GoX) * YoungTune.PACE_RATE, (vy - mind.GoY) * YoungTune.PACE_RATE
	mind.GoX += (vx - mind.GoX) * share
	mind.GoY += (vy - mind.GoY) * share
	local c, n = math.cos(mind.Face), math.sin(mind.Face)
	mind.AcrossPace, mind.AlongPace = c * mind.GoX + n * mind.GoY, -n * mind.GoX + c * mind.GoY
	mind.Pace = math.sqrt(mind.GoX * mind.GoX + mind.GoY * mind.GoY)
	mind.Across, mind.Along = (c * ax + n * ay) / Ride.PUSH, (-n * ax + c * ay) / Ride.PUSH

	-- Where that is heading.
	mind.Gains = towards(mind.Gains, (speed - mind.LastSpeed) / dt, 45, dt)
	mind.LastSpeed = speed
	local nextPace = math.clamp(speed + mind.Gains * YoungTune.AHEAD, 0, 36)
	local isStopping = isStill or nextPace < speed * 0.2
	local wasGoing = mind.IsGoing
	if isStopping then
		mind.StillFor += dt
		if wasGoing and mind.Pace > Ride.BRAKE_FROM then
			mind.Skid = YoungTune.SKID_SECONDS
			mind.Stops = Ride.STOPS * math.min(mind.Pace / 32, 1.2)
		end
		mind.IsGoing, mind.Gait = false, "stand"
	else
		mind.StillFor = 0
		local gait = gaitFor(mind, math.max(nextPace, speed), (-n * vx + c * vy) / math.max(speed, 1e-3))
		if not wasGoing then
			mind.IsGoing, mind.Gait, mind.Skid = true, gait, 0
			if gait == "gallop" then
				mind.SurgeSpeed += Ride.STARTS
			end
			-- Off its hind legs: they stand and push, the hands go first. A walk and a trot begin with what is nearest.
			mind.Phase = if gait == "gallop" then 0.12 elseif gait == "walk" then 0.5 else 0.46
			for index, foot in mind.Feet do
				foot.On = Feet.Onset(mind, index)
			end
		end
		mind.Gait = gait
	end
	-- (A stop's throw comes over a few frames: a bound may be at its highest as it is told.)
	local thrown = math.min(mind.Stops, Ride.STOPS * dt / Ride.STOPS_OVER)
	mind.SurgeSpeed -= thrown
	mind.Stops = if mind.IsGoing then 0 else mind.Stops - thrown
	mind.Skid = math.max(0, mind.Skid - dt)
	mind.Brake = towards(mind.Brake, if mind.Skid > 0 then 1 else 0, if mind.Skid > 0 then 26 else 9, dt)

	local gait, rate = mind.Gait, YoungTune.SHAPE_RATE
	mind.Going = towards(mind.Going, if mind.IsGoing then 1 else 0, if mind.IsGoing then 14 else 10, dt)
	mind.Walk = towards(mind.Walk, if gait == "walk" then 1 else 0, rate, dt)
	mind.Trot = towards(mind.Trot, if gait == "trot" then 1 else 0, rate, dt)
	mind.Gallop = towards(mind.Gallop, if gait == "gallop" then 1 else 0, rate, dt)
	mind.Run = mind.Gallop + 0.5 * mind.Trot
	mind.Back = towards(mind.Back, if mind.AlongPace < -4 then 1 else 0, 8, dt)
	-- No bound is the last one: its size wanders.
	mind.Bound = between(mind.Pace, YoungTune.BOUND_PACE, YoungTune.BOUND)
		* (1 + 0.06 * math.sin(mind.Time * 0.71) + 0.05 * math.sin(mind.Time * 1.93 + 1))
	if not mind.IsGoing then return end
	local pace = math.max(mind.Pace, 0.7 * speed)
	local beat = if gait == "walk" then YoungTune.WALK elseif gait == "trot" then YoungTune.TROT else YoungTune.GALLOP
	mind.Cycle = towards(mind.Cycle, between(pace, beat.PACE, beat.CYCLE), 12, dt)
	local stand = math.min(
		between(pace, beat.PACE, beat.STAND),
		YoungTune.ACROSS / math.max(math.abs(mind.AcrossPace) * mind.Cycle, 1e-3),
		YoungTune.BACKWARD / math.max(-mind.AlongPace * mind.Cycle, 1e-3)
	)
	mind.Stand = towards(mind.Stand, stand, 12, dt)
end

-- Left standing it is about something: a look, a lean, its wings settled again.
local function idle(mount: TMount, dt: number)
	local mind, random = mount.Mind, mount.Random
	mind.ShrugFor = math.max(0, mind.ShrugFor - dt)
	local left = mind.ShrugFor / 0.55
	mind.Shrug = if left > 0
		then 0.2 * math.sin(math.pi * (1 - left)) * math.abs(math.sin(TAU_AND_HALF * (1 - left)))
		else 0
	if mind.StillFor == 0 or mind.IsAir then
		mind.IdleAt = Ride.IDLE_FIRST
		mind.LookX, mind.LookY, mind.TiltTo, mind.LeanX = 0, 0, 0, 0
		return
	end
	if mind.StillFor < mind.IdleAt then return end
	mind.IdleAt = mind.StillFor + random:NextNumber(Ride.IDLE_LEAST, Ride.IDLE_MOST)
	local roll = random:NextNumber(0, 1)
	if roll < 0.24 then
		-- Back on what its rider looks at.
		mind.LookX, mind.LookY, mind.TiltTo = 0, 0, 0
	elseif roll < 0.8 then
		local side = if mind.LookX > 0
			then -1
			elseif mind.LookX < 0 then 1
			elseif random:NextNumber(0, 1) < 0.5 then -1
			else 1
		mind.LookX = side * random:NextNumber(0.4, 1) * Ride.IDLE_LOOK
		if mount.IsStaged then
			mind.LookX *= if side < 0 then Ride.STAGE_NEAR else Ride.STAGE_AWAY
		end
		mind.LookY = random:NextNumber(-1, 0.8) * Ride.IDLE_UP
		mind.TiltTo = if random:NextNumber(0, 1) < 0.45 then -side * Ride.IDLE_TILT else 0
	end
	if random:NextNumber(0, 1) < 0.5 then
		mind.LeanX = (if mind.LeanX > 0 then -1 else 1) * random:NextNumber(0.5, 1) * Ride.IDLE_LEAN
	end
	if random:NextNumber(0, 1) < 0.3 then mind.ShrugFor = 0.55 end
end

-- A lick of fire, standing about.
local function lick(mount: TMount, dt: number)
	local mind = mount.Mind
	local still = mind.StillFor
	if still == 0 then
		mount.LickAt, mount.LickUntil = Ride.LICK_FIRST, 0
		if mind.Fire.Age < Fire.ON then
			mind.Fire.Age, mind.Fire.Off = 99, nil
		end
	elseif still > mount.LickAt then
		mount.LickAt = still + mount.Random:NextNumber(Ride.LICK_LEAST, Ride.LICK_MOST)
		mount.LickUntil = still + 0.8
		mind.LookX, mind.LookY, mind.TiltTo = 0, 0, 0
	end
	local drawn = mind.Fire.Age
	Fire.Step(mind.Fire, dt, still > 0 and still < mount.LickUntil)
	-- Told LICK_LEAD before the flame: what is heard draws its breath first.
	local told = Fire.ON - Ride.LICK_LEAD
	local age = mind.Fire.Age
	if age < 90 and age >= told and (drawn < told or drawn > 90) then cue(mount, "Lick", 1, mount.Root.Position) end
end

-- The slope under it: going, how its rider's own floor rises on the way; standing, how its feet stand.
local function slope(mind: TYoung, dt: number)
	local to = 0
	if mind.IsAir then
		to = 0
	elseif mind.Pace > Ride.SLOPE_FROM then
		to = math.atan(mind.Climb * mind.AlongPace / (mind.Pace * mind.Pace))
	else
		local feet = mind.Feet
		to = math.atan((feet[1].Floor + feet[2].Floor - feet[3].Floor - feet[4].Floor) / 2 / Ride.SLOPE_SPAN)
	end
	to = math.clamp(to, -Ride.SLOPE_MOST, Ride.SLOPE_MOST)
	if math.abs(to) < 0.01 then to = 0 end
	mind.Slope = towards(mind.Slope, to, Ride.SLOPE_RATE, dt)
	if to == 0 and math.abs(mind.Slope) < 1e-4 then mind.Slope = 0 end
end

local function step(mount: TMount, dt: number, velocity: Vector3, facing: number, look: number, rise: number)
	local mind = mount.Mind
	mind.Time += dt
	steer(mount, dt, velocity, facing, look)
	idle(mount, dt)
	lick(mount, dt)
	local isAir = mind.IsAir
	if isAir then
		Feet.Hang(mind, dt, math.clamp(rise / 45, -1, 1))
	else
		Feet.Walk(mind, dt)
	end
	slope(mind, dt)
	local nose = if isAir then math.clamp(rise * YoungRow.NOSE, -YoungRow.NOSE_MOST, YoungRow.NOSE_MOST) else 0
	mind.Nose = towards(mind.Nose, nose, Ride.NOSE_RATE, dt)
	mind.Flying = towards(mind.Flying, if isAir then 1 else 0, if isAir then 18 else 14, dt)
	mind.Rise = towards(mind.Rise, if isAir then math.clamp(rise / 45, -1, 1) else 0, 14, dt)
	mind.Open = towards(mind.Open, if isAir then 1 else 0, if isAir then Ride.OPEN_RATE else Ride.FOLD_RATE, dt)
	mind.Cup = towards(mind.Cup, 0, Ride.SETTLE_RATE, dt)
	YoungRow.Body(mind, dt)
	YoungRow.Make(mind, dt)
end

-- The head turned about the way it looks: a tilt no joint of the row has.
local function tilt(pose: Pose.TPose, degrees: number)
	if math.abs(degrees) < 0.05 then return end
	local g = pose.Turn
	local h = (BONE.Head - 1) * 9
	local x, y, z = g[h + 2], g[h + 5], g[h + 8]
	local a = math.rad(degrees)
	local c, s = math.cos(a), math.sin(a)
	local k = 1 - c
	local r1, r2, r3 = c + k * x * x, k * x * y - s * z, k * x * z + s * y
	local r4, r5, r6 = k * x * y + s * z, c + k * y * y, k * y * z - s * x
	local r7, r8, r9 = k * x * z - s * y, k * y * z + s * x, c + k * z * z
	for _, bone in HEADED do
		local i = (bone - 1) * 9
		for column = 1, 3 do
			local p, q, r = g[i + column], g[i + column + 3], g[i + column + 6]
			g[i + column] = r1 * p + r2 * q + r3 * r
			g[i + column + 3] = r4 * p + r5 * q + r6 * r
			g[i + column + 6] = r7 * p + r8 * q + r9 * r
		end
	end
end

-- One frame. `place`: the floor under its rider's root, `velocity` theirs (the world's), `facing` the way their legs go and
-- `look` the way they look (the kit's yaw: 0 to -Z, left +), `scale` how many times an avatar's size they are. `isOwn`: seen
-- by its own rider's eyes. `isNear`: its feet each look for the floor.
function Mount.Step(
	mount: TMount,
	dt: number,
	place: Vector3,
	velocity: Vector3,
	facing: number,
	look: number,
	isOffFloor: boolean,
	scale: number,
	isOwn: boolean,
	isNear: boolean
)
	table.clear(mount.Cues)
	table.clear(mount.Strengths)
	table.clear(mount.Places)
	if dt <= 0 then return end
	local mind = mount.Mind
	mount.IsNear = isNear
	local unit = YoungRest.Unit * scale
	local x, y = place.X / unit, -place.Z / unit
	local isMoved = math.abs(x - mind.X) + math.abs(y - mind.Y) > Ride.TELEPORT / unit
	mind.X, mind.Y = x, y
	if not mount.HasPlace or unit ~= mount.Unit or isMoved then
		mount.HasPlace, mount.Unit = true, unit
		mind.Face, mind.Ground, mind.Climb = facing, place.Y / unit, 0
		mount.LastFloor = mind.Ground
		mind.Turning, mind.GoX, mind.GoY, mind.IsGoing = 0, 0, 0, false
		table.clear(mind.TailWay)
		for index = 1, 6 do
			mind.TailWay[index], mind.TailSpeed[index] = facing, 0
		end
		Feet.Settle(mind)
		mount.Tail.HasBegun = false
	end

	local rise = velocity.Y
	local wasUp = mind.IsAir
	if isOffFloor and not mount.IsOwedLanding and not wasUp then
		mind.AirFor, mount.Fall, mount.OverSpeed = 0, 0, 0
		if rise > 8 then
			cue(mount, "Jump", 1, place)
			cue(mount, "Stroke", 1, place)
			mind.DipSpeed += 9
		else
			mind.AirFor = YoungRow.STROKE_SECONDS
		end
	end
	-- On the floor it follows it (a stair is taken up over a few frames); off it, its floor goes with its rider's root.
	local floor = place.Y / unit
	mind.Climb = if isOffFloor then 0 else towards(mind.Climb, (floor - mount.LastFloor) / dt, Ride.CLIMB_RATE, dt)
	mount.LastFloor = floor
	mind.Ground = if isOffFloor then floor else towards(mind.Ground + mind.Climb * dt, floor, Ride.GROUND_RATE, dt)
	if isOffFloor then
		mount.IsOwedLanding = true
		mind.IsAir = true
		mind.AirFor += dt
		mount.Fall = math.max(mount.Fall, -rise)
		if rise < 0 then mount.Over = math.min(mount.Over + Ride.GLIDE * dt, Ride.GLIDE_MOST) end
		mount.OverSpeed = 0
	elseif mount.Over > 0 or mount.IsOwedLanding then
		mount.OverSpeed += Ride.GLIDE_DROP * dt
		mount.Over = math.max(0, mount.Over - mount.OverSpeed * dt)
		if mount.Over == 0 then
			mount.IsOwedLanding = false
			mind.IsAir = false
			mind.DipSpeed -= math.clamp(mount.Fall / unit * Ride.LAND, Ride.LAND_LEAST, Ride.LAND_MOST)
			mind.Cup = 1
			cue(mount, "Land", math.clamp(mount.Fall / 60, 0.25, 1), place)
			Feet.Land(mind)
			mind.Phase = Feet.LANDED
		end
	end
	mind.Duck = towards(mind.Duck, if isOwn then 1 else 0, Ride.DUCK_RATE, dt)

	local steps = math.max(1, math.ceil(dt / STEP - 0.01))
	for _ = 1, steps do
		step(mount, dt / steps, velocity, facing, look, if isOffFloor then rise else -45)
	end
	local isAir = mind.IsAir
	Tail.Run(mount.Tail, mount.Shown, dt, 12, 0.8, isAir, mind.Slope, mind.Slope, 0)
	Pose.Solve(mount.Bones, mount.Shown, mind.Poles)
	tilt(mount.Bones, mind.Tilt)
	mount.Root = CFrame.new(place.X, mind.Ground * unit + mount.Over, place.Z) * CFrame.Angles(0, mind.Face, 0)
end

-- Draws it where it was worked out, moved by `shift` (its rider's own first person) in the world.
function Mount.Draw(mount: TMount, shift: CFrame?)
	Skin.Draw(mount.Skin, mount.Bones, if shift then shift * mount.Root else mount.Root, nil)
end

local seatAt, grips, chestHead = YoungRest.Seat, YoungRest.Grips, (BONE.Chest - 1) * 3
local SX, SY, SZ = YoungRest.Heads[chestHead + 1], YoungRest.Heads[chestHead + 2], YoungRest.Heads[chestHead + 3]

-- Where its rider sits, facing its way, as drawn.
function Mount.Seat(mount: TMount): CFrame
	local at = Skin.At(mount.Skin, BONE.Chest, seatAt[1] - SX, seatAt[2] - SY, seatAt[3] - SZ)
	return CFrame.new(at) * Skin.BoneAt(mount.Skin, BONE.Chest).Rotation
end

-- The two horns on its shoulders, its left and its right.
function Mount.Grips(mount: TMount): (Vector3, Vector3)
	local skin = mount.Skin
	return Skin.At(skin, BONE.Chest, grips[1] - SX, grips[2] - SY, grips[3] - SZ),
		Skin.At(skin, BONE.Chest, grips[4] - SX, grips[5] - SY, grips[6] - SZ)
end

-- The flame's mouth, looking the way it blows; how far it is lit.
function Mount.Mouth(mount: TMount): (CFrame, number)
	local skin, head, at = mount.Skin, BONE.Head, Ride.MOUTH
	local from = Skin.At(skin, head, 0, at[1], at[2])
	local to = Skin.At(skin, head, 0, at[1] + 4, at[2] + at[3] * 4)
	return CFrame.lookAt(from, to), Fire.Burning(mount.Mind.Fire)
end

-- Hung on `host` (its rider's root, whose middle is `down` over the floor), for a body `scale` times an avatar's.
function Mount.Hang(mount: TMount, host: BasePart, down: number, scale: number)
	Skin.Resize(mount.Skin, YoungRest.Unit * scale, 0.02)
	Skin.Hang(mount.Skin, host, down)
end

-- Where its rider sits on one that stands at rest, over its floor, for a body `scale` times an avatar's.
function Mount.RestSeat(scale: number): CFrame
	local unit = YoungRest.Unit * scale
	return CFrame.new(seatAt[1] * unit, seatAt[3] * unit, -seatAt[2] * unit)
end

-- A bone of it as drawn (by its name in Rest.BONES).
function Mount.BoneAt(mount: TMount, name: string): CFrame
	return Skin.BoneAt(mount.Skin, BONE[name])
end

function Mount.Destroy(mount: TMount)
	Skin.Destroy(mount.Skin)
end

return Mount
