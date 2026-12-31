-- The Mine Cart: a runaway cart and the player driving it, each thrown about by the other. The cart is weights, not poses: it is kicked up on two
-- wheels, off its nose or its tail, and only its own weight brings it down, with a crash. The rider is springs toward what the moment asks (crouched
-- over the bar, hung out of a turn, hauling on the brake), and their fists are put on real things of the cart each frame: the brake, the bar, the rim.
local Players = game:GetService("Players")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local Rig = require(script.Parent.Parent.Rig)

local Motion = {}

-- Its rider's arms are laid whole (BodyPoseController), not aimed at a hold: how each lies on the rim is worked out here.
Motion.LaysArms = true

-- What a spring is of. Degrees; places and drops in studs. The rider's are on the tub: where their hips are off the middle of the well (x their right,
-- y up, z back), how far they bow, lean (+ to their left) and are turned (+ to their left), and where their face looks in the level world.
local HIP_X, HIP_Y, HIP_Z, BOW, LEAN, TWIST = 1, 2, 3, 4, 5, 6
local LOOK_X, LOOK_Y, LOOK_Z, LEG = 7, 8, 9, 10
-- The cart's: its brake (+ on), its nose's turn, how far it is behind its root, the tub on its rockers, the load in the tub, what hangs on it.
local LEVER, SKEW, BEHIND = 11, 12, 13
local TUB_X, TUB_Y, TUB_Z, LOAD_X, LOAD_Y = 14, 15, 16, 17, 18
local LAMP_X, LAMP_Z, LINK_X, LINK_Z = 19, 20, 21, 22
local CHANNELS = 22

-- Radians a second, damping, and the furthest it goes: the hips before the chest, the chest before the head.
local SPRINGS: { { number } } = {
	[HIP_X] = { 12, 0.6, 0.75 },
	[HIP_Y] = { 13, 0.42, 1.6 },
	[HIP_Z] = { 13, 0.6, 0.7 },
	[BOW] = { 12, 0.5, 66 },
	[LEAN] = { 11, 0.52, 66 },
	[TWIST] = { 10, 0.6, 70 },
	[LOOK_X] = { 12, 0.6, 60 },
	[LOOK_Y] = { 11, 0.65, 80 },
	[LOOK_Z] = { 9, 0.5, 40 },
	[LEG] = { 11, 0.75, 1.1 },
	[LEVER] = { 24, 0.8, 48 },
	[SKEW] = { 9, 0.4, 16 },
	[BEHIND] = { 9, 0.6, 0.8 },
	[TUB_X] = { 17, 0.24, 3.6 },
	[TUB_Y] = { 19, 0.25, 0.11 },
	[TUB_Z] = { 15, 0.24, 4.4 },
	[LOAD_X] = { 13, 0.35, 4 },
	[LOAD_Y] = { 15, 0.3, 0.3 },
	[LAMP_X] = { 6.4, 0.1, 62 },
	[LAMP_Z] = { 6.1, 0.1, 62 },
	[LINK_X] = { 11, 0.14, 80 },
	[LINK_Z] = { 10, 0.14, 50 },
}
local STEP = 1 / 120
local GEM_FALL = 62
local PULL_RATE = 32
-- How far over the top a hand swings between two things.
local OVER = 1.4

local ROLL_RATE, LEG_RATE, RAISE_RATE = 17, 19, 60
local BRAKE_ON = 11.5
local LEVER_FREE = -44
local SPARE = 0.05

local Tune = {
	-- A wheel's flange stands on the floor: its radius, and half the distance between two over the cart's width and its length.
	WHEEL = 0.985,
	ACROSS = 2.2,
	ALONG = 1.5,
	-- Two wheels: from how hard a turn (radians a second), how far up, how fast it is thrown there, and what its weight takes back (degrees a second, twice).
	TIP_FROM = 1.15,
	TIP_FULL = 2.2,
	TIP = 21,
	TIP_RATE = 13,
	-- Slower than this (studs a second) nothing throws it up: pushed at a wall it turned about and tipped twice a second, going nowhere.
	TIP_SPEED = 8,
	WEIGHT_ROLL = 640,
	WEIGHT_PITCH = 520,
	-- How much of a crash it gives back, and from how fast it is one.
	THROWN_BACK = 0.3,
	CRASH = 70,
	-- Standing this long it is at ease; off again sooner it has no time for a start.
	AT_EASE = 1.25,
	PATIENCE = 5,
	-- A fist holds a thing this far inside its end, and an arm goes this far into its shoulder and out of it (BodyPoseController's).
	FIST = 0.2,
	ARM_IN = 0.15,
	ARM_OUT = 0.5,
	-- How its wheels are heard: whole at this speed (a match's run), and how fast that follows them (seconds).
	HEARD_FULL = 22,
	HEARD_LAG = 0.07,
	-- A landing's own sound holds what knocks in this long after it; what comes down this long after a knock was thrown by it.
	LANDING = 0.3,
	THROWN = 0.35,
	-- Nothing is said until it has stood on the floor this long: put on (or dropped in with its rider), it is no start and no landing.
	SETTLED = 0.5,
	-- Held back (run against a wall) it stops and starts ten times a second. Each of those counts one, up to FLUTTER_MOST, and this many a
	-- second are forgotten: past FLUTTER it neither rocks nor says so. One change of way is two. And no two starts, two brakes, nor two
	-- short drops are told closer than SAID_EVERY.
	FLUTTER = 2.2,
	FLUTTER_MOST = 4,
	FLUTTER_GOES = 1.6,
	SAID_EVERY = 0.4,
	-- Off the floor for less than this (a stair, a kerb: under 4 studs) it comes down with a bump. Longer is a landing.
	SHORT_FALL = 0.2,
	-- No row of knocks throws it higher than this (its own reach 0.62).
	HOP_MOST = 0.7,
}

local CHASSIS, TUB = Vector3.new(0, 0.9625, 0), Vector3.new(0, 1.125, 0)
local LEVER_AT = Vector3.new(1.95, 1.075, 0)
-- Where its bar ends under the gold knob, and the way that knob stands on it.
local LEVER_TOP, LEVER_WAY = Vector3.new(4.9, 21.6, 5.4) / 8, Vector3.new(-1.1, 4, 1.2).Unit
-- (Its middle, half its length, and how round it is.)
local LEVER_GRIP, KNOB_HALF, KNOB_ROUND = LEVER_TOP + LEVER_WAY * 1.75 / 8, 0.34, 0.2
-- The rim an arm goes over: its top, how wide it stands, and how much a sleeve gives.
local RIM_TOP, RIM_IN, RIM_OUT, RIM_GIVES = 3.2, 1.96, 2.34, -0.17
local HIPS, WELL_FLOOR, WELL_END = 3.5, 1.5, 2.15
local BAR_Y, BAR_Z = 4.325, -2.275
local GEM_EDGE = Vector3.new(-0.05, 4.16, 0.74)
local RIM_X, RIM_Y = 2.14, 3.34

-- What a hand is on.
local BRAKE, BAR, RIM, CROOK, GEM, FLUNG, CATCH, TOSS, PAT, HUG = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10

-- The stances: hips x y z, bow, lean, twist, look x y z, leg up, brake.
local EASE = { 0, -0.36, -0.44, -23, 2, -5, 1, 0, 0, 1, 9 }
-- Slouched against the big Gem, an arm round it.
local SLOUCH = { -0.12, -0.3, -0.46, -15, 14, 13, 3, 0, 7, 0.55, 9 }
local BRACED = { 0, -0.28, -0.05, 9, 0, 0, 2, 0, 0, 0, 9 }
local DRIVE = { 0.1, -0.36, 0.12, 44, -5, -11, 3, 0, 0, 0, -22 }
local HAUL = { 0.2, -0.5, -0.25, -26, 2, -6, -6, 0, 0, 0, 10 }
local HUNG = { 0, 0.34, -0.06, 44, 0, 0, 6, 0, 0, 0, -22 }

-- R6's own joints (Squad.luau): Torso, Head, Right Arm, Left Arm, Right Leg, Left Leg.
local frame = CFrame.new
local JOINTS = {
	{ frame(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), frame(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ frame(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), frame(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ frame(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), frame(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ frame(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), frame(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ frame(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), frame(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ frame(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), frame(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}
local IN, OUT = {}, {}
for index, joint in JOINTS do
	IN[index], OUT[index] = joint[1]:Inverse(), joint[2]
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Up over `rise`, held `stay`, down over `fall`: 0 to 1.
local function swell(t: number, rise: number, stay: number, fall: number): number
	if t <= 0 then return 0 end
	return smooth(t / rise) * (1 - smooth((t - rise - stay) / fall))
end

local function degrees(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function Motion.New(rig: any, stage: any): any
	local state: any = {
		Rig = rig,
		Stage = stage,
		At = table.create(CHANNELS, 0),
		Speed = table.create(CHANNELS, 0),
		Want = table.create(CHANNELS, 0),
		-- The cart's own weights: its roll (+ its right side up) and its pitch (+ its nose up), in degrees, and how high it is thrown.
		Roll = 0,
		RollSpeed = 0,
		Raise = 0,
		RaiseSpeed = 0,
		Moving = Vector3.zero,
		Going = Vector3.zero,
		Pitch = 0,
		PitchSpeed = 0,
		Hop = 0,
		HopSpeed = 0,
		Tip = 0,
		TipSide = 0,
		TipAt = -9,
		Spin = { 0, 0 },
		SpinSpeed = 0,
		Heard = 0,
		IsGrinding = false,
		KnockedAt = -9,
		-- How much it has stopped and started just now (Tune.FLUTTER), and when it last said what is said apart (sayApart).
		Flutter = 0,
		SaidAt = {},
		-- How long it has been off the floor, whether it came down from a jump or a fall this frame, and when it last did from a short one.
		Aloft = 0,
		HasLanded = false,
		DroppedAt = -9,
		-- How long it has been on the floor since it was put on, until that is Tune.SETTLED.
		Settled = 0,
		IsMoving = false,
		LastSpeed = 0,
		LastPlace = Vector3.zero,
		-- 1 ahead, -1 backward.
		Way = 1,
		Top = 0,
		Low = 0,
		MovedAt = -9,
		StoodAt = -9,
		IsQuick = false,
		JumpAt = -9,
		LandAt = -9,
		SlamAt = -9,
		SlamHard = 0,
		SlamRoll = 0,
		IsClash = false,
		Owed = 0,
		Which = 0,
		HasGlinted = true,
		HitAt = -9,
		CoinAt = -9,
		BossAt = -9,
		HadBoss = false,
		NextKnock = 0,
		SecondKnock = math.huge,
		KnockHard = 0,
		Act = "",
		ActAt = -9,
		ActLong = 0,
		ActCount = 0,
		ActStep = 0,
		-- At ease: which of its two ways (0 to 1) and until when, where its face wanders to, when the cart next settles.
		IsSlouched = true,
		ShiftAt = 0,
		GazeX = 0,
		GazeY = 0,
		GazeAt = 0,
		CreakAt = 2,
		NextAct = 1.1,
		GlanceAt = 3,
		GlanceSide = 1,
		-- The loose Gem: how high out of the load, and its tumble.
		Gem = 0,
		GemSpeed = 0,
		GemLong = 1,
		GemAt = -9,
		Bank = 0,
		Now = 0,
		Pull = Vector3.zero,
		PullSpeed = Vector3.zero,
		-- Each hand: what it is on, where it left from and when (the tub's space).
		Hands = {
			{
				On = BRAKE,
				From = Vector3.zero,
				At = -9,
				Long = 0.2,
				Place = Vector3.new(2.5, 3.9, 0.7),
				Miss = 0,
				Slid = 0.56,
				Depth = 0.35,
				DepthFrom = 0.35,
				Share = 1,
				RollSpeed = 0,
				Raise = 0,
				RaiseSpeed = 0,
				Moving = Vector3.zero,
				Going = Vector3.zero,
				Front = Vector3.new(0, 0, -1),
			},
			{
				On = RIM,
				From = Vector3.zero,
				At = -9,
				Long = 0.2,
				Place = Vector3.new(-2.1, 3.2, 0.4),
				Miss = 0,
				Slid = -0.56,
				Depth = 0.2,
				DepthFrom = 0.2,
				Share = 1,
				RollSpeed = 0,
				Raise = 0,
				RaiseSpeed = 0,
				Moving = Vector3.zero,
				Going = Vector3.zero,
				Front = Vector3.new(0, 0, -1),
			},
		},
		Arms = { CFrame.identity, CFrame.identity },
		Legs = {
			{ Ahead = -0.6, AheadSpeed = 0, Across = 0, AcrossSpeed = 0 },
			{ Ahead = 1.7, AheadSpeed = 0, Across = 0, AcrossSpeed = 0 },
		},
		Lift = 0,
		LiftSpeed = 0,
		IsFresh = true,
		SawHit = false,
		SawCoin = false,
		OwedHit = false,
		OwedCoin = false,
		Held = Vector3.zero,
		Left = Vector3.zero,
		FlungLean = 0,
		FlungBow = 0,
		Out = table.create(6, CFrame.identity),
		Random = Random.new(stage.Seed + 7),
	}
	for index, value in EASE do
		if index < LEVER then state.At[index] = value end
	end
	state.At[LEVER] = EASE[LEVER]
	local fx = stage.Fx
	if fx then
		local function made(name: string): any
			local part = fx:FindFirstChild(name, true):Clone()
			part.Parent = stage.Folder
			for _, emitter in part:GetChildren() do
				emitter.Rate, emitter.Enabled = 0, true
			end
			return part
		end
		state.Wheels = { made("Wheel"), made("Wheel") }
		state.Floor, state.Heap = made("Floor"), made("Heap")
	end
	return state
end

local function put(state: any, side: number, on: number, long: number, clock: number)
	local hand = state.Hands[side]
	if hand.On == on then return end
	hand.On, hand.From, hand.At, hand.Long, hand.DepthFrom = on, hand.Place, clock, long, hand.Depth
	hand.Going, hand.Raise, hand.RaiseSpeed = hand.Moving, 0, 0

	-- (Where that hold had the trunk is let go of by degrees.)
	state.Left = state.Held
end

local function begin(state: any, act: string, long: number, clock: number)
	state.Act, state.ActAt, state.ActLong, state.ActStep = act, clock, long, 0
end

-- Something heard (AnimalRides), once it has settled.
local function say(state: any, what: string, clock: number)
	if state.Settled >= Tune.SETTLED then state.Stage.Beat(what, clock) end
end

-- The same, no closer than SAID_EVERY to the last of its kind.
local function sayApart(state: any, what: string, clock: number)
	if clock - (state.SaidAt[what] or -math.huge) <= Tune.SAID_EVERY then return end
	state.SaidAt[what] = clock
	say(state, what, clock)
end

-- Its nose thrown up (+) or down: what little it was tipped the other way is let go of.
local function pitchUp(state: any, speed: number)
	if state.Pitch * speed < 0 and math.abs(state.Pitch) < 3 then
		state.Pitch, state.PitchSpeed = 0, 0
	end
	-- (The harder of the two, never both.)
	state.PitchSpeed = if state.PitchSpeed * speed > 0
		then math.sign(speed) * math.max(math.abs(speed), math.abs(state.PitchSpeed))
		else state.PitchSpeed + speed
end

-- One axle over a rail's joint: `front` or not.
local function knock(state: any, isFront: boolean, hard: number)
	local speed = state.Speed
	pitchUp(state, (if isFront then 78 else -58) * math.min(hard, 1.15))
	state.HopSpeed = math.max(state.HopSpeed, 4.4 * hard)
	speed[TUB_X] += (if isFront then 46 else -60) * hard
	speed[TUB_Z] += state.Random:NextNumber(-50, 50) * hard
	speed[HIP_Y] -= 4 * hard
	speed[BOW] += (if isFront then -62 else 84) * hard
	speed[LEAN] += state.Random:NextNumber(-80, 80) * hard
	speed[LINK_X] += 160 * hard
	speed[LAMP_X] += state.Random:NextNumber(-60, 60) * hard
	speed[LOAD_Y] += 1.3 * hard
end

-- The loose Gem out of the load.
local function hop(state: any, speed: number, clock: number)
	if state.Gem > 0 or clock - state.GemAt < 2.5 then return end
	state.GemAt, state.GemSpeed = clock, speed
	state.GemLong = 2 * speed / GEM_FALL
end

-- It comes down on its wheels at `speed` degrees a second.
local function crash(state: any, speed: number, clock: number, isRoll: boolean)
	local hard = math.clamp(speed / 170, 0, 1.2)
	local springs = state.Speed
	springs[HIP_Y] -= 6.5 * hard
	springs[TUB_Y] -= 2 * hard
	springs[LOAD_Y] += 3.4 * hard
	springs[LINK_X] += 300 * hard
	springs[BOW] += 130 * hard
	if isRoll then
		springs[TUB_Z] -= 90 * hard * math.sign(state.RollSpeed)
		springs[SKEW] += 60 * hard * state.TipSide
		springs[LAMP_Z] += 170 * hard * state.TipSide
	else
		springs[TUB_X] += 80 * hard
	end
	if hard < 0.56 or clock - state.SlamAt < 0.12 then return end
	state.SlamAt, state.SlamHard, state.SlamRoll = clock, hard, if isRoll then state.TipSide else 0
	state.IsClash = true
	-- (Thrown by a big knock it is a smaller one: those come every second.)
	if clock - state.LandAt > Tune.LANDING then
		say(state, if not isRoll and clock - state.KnockedAt < Tune.THROWN then "Bump" else "Slam", clock)
	end
	if hard > 0.75 then hop(state, 12.4 + hard, clock) end
end

-- What happens, and when: the only place that starts anything.
local function direct(state: any, now: any)
	local clock, speed = now.Clock, state.Speed
	if state.Settled < Tune.SETTLED then
		state.Settled = if now.InAir or now.Landed then 0 else state.Settled + now.Dt
	end
	state.HasLanded = now.Landed and state.Aloft >= Tune.SHORT_FALL
	state.Aloft = if now.InAir then state.Aloft + now.Dt else 0
	local isLanding = state.HasLanded or clock - state.LandAt < Tune.LANDING
	-- (Under an aim they may go backward, and the cart with them.)
	local place, look = now.Root.Position, now.Root.LookVector
	if now.Dt > 0 then
		local along = (place - state.LastPlace):Dot(look)
		if math.abs(along) > 0.3 * now.Speed * now.Dt then state.Way = math.sign(along) end
		state.LastPlace = place
	end
	local way = state.Way
	local gained = now.Speed - state.LastSpeed
	state.LastSpeed = now.Speed
	-- Stopping is told by the speed going, not by its being gone.
	state.Top = math.max(now.Run, state.Top - 1.6 * now.Dt)
	state.Low = math.min(now.Run, state.Low)
	local isRunning
	if state.IsMoving then
		isRunning = now.Run > 0.3 and not (gained < 0 and now.Run < 0.72 * state.Top)
	else
		isRunning = now.Run > 0.3 and (now.Run > state.Low + 0.12 or clock - state.StoodAt > 0.5)
	end
	speed[BEHIND] += 0.1 * gained * way
	speed[LAMP_X] -= 7 * gained * way
	state.Flutter = math.max(state.Flutter - Tune.FLUTTER_GOES * now.Dt, 0)
	local isFluttering = state.Flutter > Tune.FLUTTER
	if isRunning ~= state.IsMoving then state.Flutter = math.min(state.Flutter + 1, Tune.FLUTTER_MOST) end
	if isRunning and not state.IsMoving then
		state.IsMoving, state.MovedAt = true, clock
		state.IsQuick = clock - state.StoodAt < Tune.AT_EASE or now.InAir
		state.Act = ""
		state.NextKnock = clock + 0.75
		state.GlanceAt = clock + state.Random:NextNumber(4.5, 8)
		say(state, "RollOn", clock)
		if not now.InAir and not isFluttering then
			pitchUp(state, (if state.IsQuick then 60 else 125) * way)
			sayApart(state, "Lurch", clock)
		end
	elseif not isRunning and state.IsMoving then
		state.IsMoving, state.StoodAt, state.Low = false, clock, now.Run
		state.IsSlouched, state.ShiftAt = false, clock + 1.6
		state.NextAct = clock + state.Random:NextNumber(2.8, 3.6)
		say(state, "RollOff", clock)
		state.CreakAt = clock + 1.8
		if not now.InAir and not isFluttering then
			-- Over its nose: its back wheels leave the floor.
			local hard = math.clamp((clock - state.MovedAt) / 0.8, 0.35, 1)
			pitchUp(state, -124 * hard * way)
			speed[LOAD_X] -= 40 * hard * way
			sayApart(state, "Brake", clock)
		end
	end

	if state.IsMoving and not now.InAir and clock > state.NextKnock then
		-- Two knocks, an axle each, as far apart as the axles are at this speed.
		-- (Most are a rattle; one in four throws the lot of them up.)
		state.KnockHard = if state.Random:NextNumber() < 0.25
			then state.Random:NextNumber(1.35, 1.75)
			else state.Random:NextNumber(0.5, 1)
		knock(state, true, state.KnockHard)
		state.KnockedAt = clock
		if not isLanding then say(state, "Knock", clock) end
		state.SecondKnock = clock + 2 * Tune.ALONG / math.max(now.Speed, 8)
		state.NextKnock = clock + state.Random:NextNumber(0.3, 0.8) * (if state.KnockHard > 1.2 then 1.35 else 1)
	end
	if clock > state.SecondKnock then
		state.SecondKnock = math.huge
		if not now.InAir then
			knock(state, false, state.KnockHard * 0.85)
			if not isLanding then say(state, "Knock", clock) end
		end
	end

	if now.Jumped then
		state.JumpAt, state.Act = clock, ""
		pitchUp(state, 70)
		speed[HIP_Y] -= 3
		speed[TUB_Y] += 1.4
		speed[LAMP_X] -= 160
		say(state, "Leap", clock)
	end
	if now.Landed and not state.HasLanded and clock - state.DroppedAt > Tune.SAID_EVERY then
		state.DroppedAt = clock
		knock(state, true, 1)
		if not isLanding then say(state, "Bump", clock) end
	end
	if state.HasLanded then
		state.LandAt = clock
		speed[TUB_Y] -= 4
		speed[TUB_X] += 40
		speed[HIP_Y] -= 9
		speed[BOW] += 150
		speed[LOAD_Y] += 2
		speed[LINK_X] += 380
		state.HopSpeed = 3.4
		say(state, "Thud", clock)
		hop(state, 12.6, clock)
	end
	-- (One told after the last pose was laid is minded in this one.)
	local wasHit, gotCoin = now.WasHit or state.OwedHit, now.GotCoin or state.OwedCoin
	state.OwedHit, state.OwedCoin = false, false
	state.SawHit, state.SawCoin = now.WasHit, now.GotCoin
	if wasHit and clock - state.HitAt > Tune.PATIENCE then
		state.HitAt = clock
		speed[TUB_Z] += 90
		speed[LAMP_Z] += 170
		say(state, "Duck", clock)
	end
	if
		gotCoin
		and clock - state.CoinAt > Tune.PATIENCE
		and clock - state.HitAt > 1
		and math.abs(state.Tip) < 0.2
		and not now.IsArmed
	then
		state.CoinAt, state.HasGlinted = clock, false
		say(state, "Catch", clock + 0.15)
	end
	if now.Boss > 0.2 and not state.HadBoss then
		state.BossAt, state.Act = clock, ""
		say(state, "Lookout", clock)
	end
	state.HadBoss = now.Boss > 0.2
	state.Now = clock

	-- A will of its own, once it has stood a while.
	if state.IsMoving or now.InAir or now.Boss > 0.05 or now.IsArmed then
		state.NextAct = math.max(state.NextAct, clock + 1.4)
	elseif clock > state.NextAct then
		state.ActCount += 1
		local turn = state.ActCount % 3
		if turn == 1 then
			begin(state, "Polish", 2.1, clock)
		elseif turn == 2 then
			begin(state, "Creep", 1.9, clock)
		else
			begin(state, "Wheel", 2.3, clock)
		end
		say(state, state.Act, clock)
		state.NextAct = clock + state.ActLong + state.Random:NextNumber(3, 5.6)
	end
	if not state.IsMoving then
		if clock > state.GazeAt then
			-- A look somewhere, held as long as it is worth; now and then up at the sky.
			state.GazeAt = clock + state.Random:NextNumber(0.9, 2.9)
			state.GazeY = state.Random:NextNumber(-46, 46)
			state.GazeX = if state.Random:NextNumber() < 0.25 then 19 else state.Random:NextNumber(-9, 5)
		end
		if clock > state.ShiftAt then
			state.IsSlouched = not state.IsSlouched
			state.ShiftAt = clock + state.Random:NextNumber(3.6, 7)
			state.CreakAt = math.max(state.CreakAt, clock + 1.2)
			say(state, "Creak", clock)
			speed[TUB_Z] += 26 * (if state.IsSlouched then 1 else -1)
			speed[LAMP_Z] += 45
		end
		if clock > state.CreakAt then
			-- Iron cooling, a Gem finding its place.
			state.CreakAt = clock + state.Random:NextNumber(1.8, 4.2)
			speed[TUB_X] += state.Random:NextNumber(-22, 22)
			speed[TUB_Z] += state.Random:NextNumber(-20, 20)
			speed[LOAD_Y] += 0.5
			speed[LAMP_X] += state.Random:NextNumber(-55, 55)
			speed[LINK_Z] += 60
			say(state, "Creak", clock)
		end
		if state.Act == "Creep" then
			local act = clock - state.ActAt
			if state.ActStep == 0 and act > 0.44 then
				state.ActStep = 1
				speed[BOW] -= 90
				speed[LAMP_X] -= 90
				say(state, "LetGo", clock)
			elseif state.ActStep == 1 and act > 0.86 then
				state.ActStep = 2
				pitchUp(state, -58)
				speed[BOW] += 150
				speed[LAMP_X] += 210
				speed[LINK_X] += 260
				speed[LOAD_Y] += 1.6
				say(state, "Clunk", clock)
			end
		end
	end
	if state.IsMoving and clock > state.GlanceAt + 1 then
		state.GlanceAt, state.GlanceSide = clock + state.Random:NextNumber(4, 8), -state.GlanceSide
	end

	-- A turn throws it up on its outer wheels.
	local turn = now.Turn
	state.Bank = math.clamp(turn / Tune.TIP_FULL, -1, 1)
	local hard = if now.InAir or now.Speed < Tune.TIP_SPEED
		then 0
		else math.clamp((math.abs(turn) - Tune.TIP_FROM) / (Tune.TIP_FULL - Tune.TIP_FROM), 0, 1)
	local tip = if hard > 0 then (0.35 + 0.65 * hard) * math.sign(turn) else 0
	if tip ~= 0 and math.sign(tip) ~= state.TipSide then
		state.TipSide = math.sign(tip)
		if clock - state.TipAt > 0.3 and not isLanding then say(state, "Tip", clock) end
	end
	if tip ~= 0 then
		state.TipAt = clock
	elseif state.Roll == 0 then
		state.TipSide = 0
	end
	-- (A tool is aimed from it: half as wild.)
	state.Tip = if now.IsArmed then tip * 0.72 else tip
end

local function stand(to: { number }, stance: { number }, share: number)
	for channel = 1, LEVER do
		to[channel] += (stance[channel] - to[channel]) * share
	end
end

-- Where every spring wants to be this frame, and what each hand goes for.
local function want(state: any, now: any)
	local clock, to = now.Clock, state.Want
	local isArmed = now.IsArmed == true
	local moved, stood = clock - state.MovedAt, clock - state.StoodAt
	local breath = math.sin(clock * 1.9)
	local bank = state.Bank
	local leg = 0
	for channel = 1, CHANNELS do
		to[channel] = 0
	end
	local right, left, swap = BRAKE, BAR, 0.28

	if state.IsMoving then
		stand(to, DRIVE, 1)
		-- Let go of, thrown forward; the cart goes from under them; caught.
		if not state.IsQuick and moved < 0.75 then
			local thrown = swell(moved - 0.09, 0.09, 0.09, 0.26)
			to[BOW] += -60 * thrown + 8 * swell(moved, 0.05, 0.02, 0.08)
			to[HIP_Z] -= 0.4 * thrown
			to[HIP_Y] += 0.1 * thrown
			to[LOOK_X] += 12 * thrown
			if moved < 0.3 then left = FLUNG end
			swap = 0.21
		end
		-- The road: never the same twice.
		to[BOW] += 11 * math.noise(clock * 1.1, 3.3)
		to[LEAN] += 15 * math.noise(clock * 0.9, 8.1)
		to[HIP_X] += 0.3 * math.noise(clock * 0.8, 5.7)
		to[TUB_Z] += 5 * math.noise(clock * 3.1, 2.9)
		to[LOOK_Y] += 10 * math.noise(clock * 0.6, 1.9)
		local glance = swell(clock - state.GlanceAt, 0.18, 0.42, 0.25) * (1 - math.abs(state.Tip))
		to[LOOK_Y] += 100 * glance * state.GlanceSide
		to[TWIST] += 16 * glance * state.GlanceSide
		to[BOW] -= 9 * glance
	else
		-- The brake hauled on, the nose going down; thrown forward as it drops back; then at ease, slowly.
		local ease = smooth((stood - 1) / 0.9)
		stand(to, BRACED, 1)
		stand(to, if state.IsSlouched then SLOUCH else EASE, ease)
		local haul = swell(stood, 0.09, 0.34, 0.22)
		stand(to, HAUL, haul)
		to[BOW] += 24 * swell(stood - 0.46, 0.12, 0.05, 0.4)
		to[LOOK_X] -= 6 * swell(stood - 0.5, 0.12, 0.05, 0.4)
		left = if state.IsSlouched and ease > 0.5 then HUG else RIM
		swap = if stood < 0.3 then 0.19 else 0.36
		to[HIP_Y] += 0.045 * breath
		to[BOW] += 2.4 * breath + 5 * math.noise(clock * 0.27, 4.4) * ease
		to[LEAN] += 6 * math.noise(clock * 0.23, 7.7) * ease
		to[LOOK_X] += 1.8 * math.sin(clock * 1.9 - 0.6) + state.GazeX * ease
		to[LOOK_Y] += (now.Gaze or 0) * 0.9 + state.GazeY * ease
		to[LOOK_Z] -= state.GazeY * 0.14 * ease
		-- The foot that is up beats time, when it feels like it.
		to[LEG] -= 0.16 * math.max(0, math.sin(clock * 7)) * smooth(4 * math.noise(clock * 0.31, 3.1)) * ease
		to[LAMP_X] += 9 * math.noise(clock * 0.5, 1.3)
		to[LAMP_Z] += 11 * math.noise(clock * 0.42, 5.9)
		to[TUB_Z] += 0.6 * math.noise(clock * 0.7, 9.1)
	end

	-- Small turns are leant into; a big one is hung out of, over the side that flies.
	to[LEAN] += 15 * bank
	to[HIP_X] -= 0.12 * bank
	to[LOOK_Y] += 16 * bank
	to[TUB_Z] -= 4 * bank
	to[SKEW] += 5 * bank
	to[LAMP_Z] += 26 * bank
	local side = state.TipSide
	local hang = if side == 0 then 0 else math.max(math.abs(state.Tip), smooth(math.abs(state.Roll) / 11) * 0.9)
	if hang > 0 then
		to[HIP_X] += (-0.62 * side - to[HIP_X]) * hang
		to[HIP_Y] += (0.2 - to[HIP_Y]) * hang
		to[HIP_Z] += (0 - to[HIP_Z]) * hang
		to[BOW] += ((if isArmed then 14 else 27) - to[BOW]) * hang
		to[LEAN] += ((if isArmed then 47 else 51) * side - to[LEAN]) * hang
		to[TWIST] += ((if isArmed then 0 else -8) * side - to[TWIST]) * hang
		to[LOOK_Y] += 14 * side * hang
		to[LOOK_Z] += 12 * side * hang
		-- (The brake, let go of, falls forward from under that arm.)
		if side < 0 then
			to[LEVER] += (LEVER_FREE - to[LEVER]) * smooth(hang * 2)
		end

		if hang > 0.3 then
			if side > 0 then
				right, left = BAR, FLUNG
			else
				right, left = FLUNG, BAR
			end
			swap = 0.26
		end
	end

	local air = if now.InAir then smooth((clock - state.JumpAt) / 0.13) else 0
	if now.InAir then
		local fall = smooth((4 - now.Rise) / 24)
		stand(to, HUNG, air)
		to[HIP_Y] -= 0.3 * fall
		to[BOW] -= 14 * fall
		to[LOOK_X] -= 14 * fall
		right, left, swap = BAR, BAR, 0.18
	end
	local land = clock - state.LandAt
	if land < 0.6 then
		local down = swell(land, 0.05, 0.08, 0.35)
		to[HIP_Y] -= 0.34 * down
		to[BOW] += 12 * down
		if land < 0.22 then
			right, left = BAR, BAR
		end
	end

	local hit = clock - state.HitAt
	if hit < 1.1 and not isArmed then
		-- Down behind the rim, then an eye over it.
		local down = swell(hit, 0.08, 0.36, 0.4)
		to[HIP_Y] += (-1.02 - to[HIP_Y]) * down
		to[HIP_Z] += (-0.1 - to[HIP_Z]) * down
		to[BOW] += (17 - to[BOW]) * down
		to[LEAN] *= 1 - down
		to[LOOK_X] -= 14 * down
		if hit < 0.5 then
			right, left, swap = BAR, BAR, 0.18
		end
	end

	local coin = clock - state.CoinAt
	if coin < 1 and hang < 0.3 and not now.InAir and hit > 0.6 and not isArmed then
		-- Snatched out of the air, and over the shoulder onto the heap.
		local up = swell(coin, 0.12, 0.14, 0.3)
		to[BOW] -= 20 * up
		to[TWIST] += 20 * up
		to[LOOK_Y] += 22 * up
		to[LOOK_X] += 14 * up
		if coin < 0.24 then
			left, swap = CATCH, 0.2
		elseif coin < 0.46 then
			left, swap = TOSS, 0.2
		end
	end

	if now.Boss > 0 and not state.IsMoving and hit > 0.7 then
		-- Up on their toes by the crook to see it; then low behind the bar, watching.
		local stare = clock - state.BossAt
		local tall = now.Boss * (1 - smooth((stare - 0.8) / 0.22))
		local low = now.Boss * smooth((stare - 0.8) / 0.22)
		to[LEG] = 0
		to[HIP_Y] += (0.08 - to[HIP_Y]) * tall
		to[HIP_Z] += (-0.35 - to[HIP_Z]) * tall
		to[BOW] += (13 - to[BOW]) * tall
		to[LEAN] += (7 - to[LEAN]) * tall
		to[TWIST] += (-30 - to[TWIST]) * tall
		to[LOOK_X] += 20 * tall
		to[HIP_Y] += (-0.95 - to[HIP_Y]) * low
		to[HIP_Z] += (-0.12 - to[HIP_Z]) * low
		to[BOW] += (22 - to[BOW]) * low
		to[LEAN] += (0 - to[LEAN]) * low
		to[TWIST] += (0 - to[TWIST]) * low
		to[HIP_X] += (0 - to[HIP_X]) * low
		to[LOOK_X] += 11 * low
		to[LOOK_Y] += 7 * math.sin(clock * 2.3) * low
		left = if stare < 0.93 then CROOK else BAR
		if stare >= 0.93 and now.Boss > 0.3 then right = BAR end
		swap = if stare < 1.3 then 0.24 else 0.36
	end

	local act = clock - state.ActAt
	if state.Act ~= "" and act < state.ActLong and not state.IsMoving and not now.InAir then
		local whole = swell(act, 0.35, state.ActLong - 0.85, 0.5)
		if state.Act == "Polish" then
			-- Round to the big Gem with a sleeve, and back to look at it.
			to[TWIST] += 9 * whole
			to[LEAN] += 7 * whole
			to[HIP_Z] -= 0.14 * whole
			to[LOOK_Y] += 88 * whole
			to[LOOK_X] -= 16 * whole
			to[LOOK_Z] += 12 * math.sin(act * 4) * whole
			state.IsSlouched = true
			left = if act < state.ActLong - 0.4 then GEM else HUG
			if act < state.ActLong - 0.55 then right = RIM end
			swap = 0.32
		elseif state.Act == "Creep" then
			-- A pat on the brake lets it go: a hand's width, and stopped.
			local free = swell(act - 0.42, 0.1, 0.32, 0.09)
			to[LEVER] += -17 * free
			to[BEHIND] = -0.75 * swell(act - 0.44, 0.4, 0.3, 0.75)
			to[LOOK_Y] -= 38 * whole
			to[LOOK_X] -= 14 * whole
			to[BOW] += 6 * whole
			if act < 0.36 then right = PAT end
			swap = 0.2
		else
			-- Over the side at a wheel; a slap on the rim.
			to[HIP_X] += 0.42 * whole
			to[HIP_Y] += 0.1 * whole
			to[HIP_Z] += 0.1 * whole
			to[LEAN] -= 38 * whole
			to[BOW] += 41 * whole
			to[TWIST] -= 22 * whole
			to[LOOK_Y] -= 48 * whole
			to[LOOK_X] -= 42 * whole
			to[LOOK_Z] -= 14 * whole
			to[LEG] *= 1 - whole
			left = if act < state.ActLong - 0.5 then BAR else RIM
			swap = 0.55
		end
	end
	if isArmed then
		-- The hands are the tool's: a wider seat, the hip against the rim, the trunk the aim's.
		to[BOW] = if state.Way < 0 and state.IsMoving then -7 else to[BOW] * 0.36 + 2
		if state.IsMoving then
			to[HIP_Y] -= 0.12
		end
		to[LEG] = 0
		to[TWIST] = 0
		if not state.IsMoving then to[HIP_Z] = 0 end
	end
	leg = to[LEG]
	to[LEG] = math.clamp(leg, 0, 1)

	put(state, 1, right, swap, clock)
	put(state, 2, left, swap, clock)

	-- What hangs, hangs from where it is now: down, whatever the cart does.
	to[LAMP_X] -= state.Pitch + state.At[TUB_X] + 15 * now.Run * state.Way
	to[LAMP_Z] -= state.Roll + state.At[TUB_Z]
	to[LINK_X] -= state.Pitch + 24 * now.Run * state.Way
	to[LINK_Z] -= state.Roll
	if now.InAir then
		to[LAMP_X] -= 2.2 * now.Rise * 0.6
		to[LINK_X] -= 3 * now.Rise * 0.6
	end
end

-- The cart's own weight, a step of it.
local function fall(state: any, now: any, h: number)
	local clock = now.Clock
	if now.InAir then
		-- Nose up off the floor, and down again before it lands.
		local goal = math.clamp(now.Rise * 0.85, -9, 15)
		state.PitchSpeed += (81 * (goal - state.Pitch) - 11 * state.PitchSpeed) * h
		state.RollSpeed += (-60 * state.Roll - 6 * state.RollSpeed) * h
		state.Pitch += state.PitchSpeed * h
		state.Roll += state.RollSpeed * h
		state.Hop = math.max(0, state.Hop - 3 * h)
		return
	end
	local goal = -Tune.TIP * state.Tip
	if goal ~= 0 and (goal - state.Roll) * math.sign(goal) > 0 then
		local rate = Tune.TIP_RATE
		state.RollSpeed += (rate * rate * (goal - state.Roll) - 2 * 0.62 * rate * state.RollSpeed) * h
		state.Roll += state.RollSpeed * h
	elseif state.Roll ~= 0 or state.RollSpeed ~= 0 then
		local way = if state.Roll ~= 0 then math.sign(state.Roll) else math.sign(state.RollSpeed)
		-- (Balanced on two wheels it hardly falls at first; then all at once.)
		local weight = Tune.WEIGHT_ROLL * (1 - 0.55 * smooth((math.abs(state.Roll) - 9) / 12))
		state.RollSpeed -= way * weight * h
		local roll = state.Roll + state.RollSpeed * h
		if roll * way <= 0 then
			local speed = math.abs(state.RollSpeed)
			if speed > 14 then crash(state, speed, clock, true) end
			state.RollSpeed = if speed > 40 then state.RollSpeed * Tune.THROWN_BACK else 0
			roll = if speed > 40 then math.sign(state.RollSpeed) * 1e-3 else 0
		end
		state.Roll = roll
	end
	if state.Pitch ~= 0 or state.PitchSpeed ~= 0 then
		local way = if state.Pitch ~= 0 then math.sign(state.Pitch) else math.sign(state.PitchSpeed)
		state.PitchSpeed -= way * Tune.WEIGHT_PITCH * h
		local pitch = state.Pitch + state.PitchSpeed * h
		if pitch * way <= 0 then
			local speed = math.abs(state.PitchSpeed)
			if speed > Tune.CRASH then crash(state, speed * 0.95, clock, false) end
			state.PitchSpeed = if speed > 40 then state.PitchSpeed * 0.2 else 0
			pitch = 0
		end
		state.Pitch = math.clamp(pitch, -21, 21)
	end
	if state.Hop > 0 or state.HopSpeed > 0 then
		state.HopSpeed -= 74 * h
		state.Hop += state.HopSpeed * h
		if state.Hop > Tune.HOP_MOST then
			state.Hop, state.HopSpeed = Tune.HOP_MOST, 0
		elseif state.Hop <= 0 then
			state.Hop = 0
			state.HopSpeed = if state.HopSpeed < -3 then -0.28 * state.HopSpeed else 0
		end
	end
end

-- Where a hand's thing is, in the tub's space. `torso` is on the tub.
local function placeOf(state: any, side: number, on: number, torso: CFrame, brake: Vector3, clock: number): Vector3
	local sign = if side == 1 then 1 else -1
	if on == BRAKE then return brake end
	if on == PAT then return brake + Vector3.new(0, 0.42 * math.sin((clock - state.ActAt) * 13) ^ 2, 0) end
	if on == BAR then
		-- Hung out of a turn, near the middle of it.
		return Vector3.new(state.Hands[side].Slid, BAR_Y, BAR_Z)
	end
	if on == RIM then
		return Vector3.new(RIM_X * sign, RIM_Y, if state.IsMoving then -0.5 elseif side == 1 then -0.1 else 0.35)
	end
	if on == CROOK then return Vector3.new(-1.87, 3.95, -1.825) end
	if on == HUG then return Vector3.new(-0.62, 4.66, 0.96) end
	if on == GEM then
		local turn = (clock - state.ActAt) * 9
		return Vector3.new(-0.5 + 0.22 * math.cos(turn), 4.64 + 0.05 * math.sin(turn), 0.92 + 0.14 * math.sin(turn))
	end
	if on == CATCH then return torso * Vector3.new(-1.75, 1.75, -0.95) end
	if on == TOSS then return torso * Vector3.new(-1.15, 1.75, 0.95) end
	-- Flung out from the shoulder, with what the body's own swing does to it.
	local lag = math.clamp(state.FlungLean * 0.0035, -0.5, 0.5)
	local shoulder = torso * Vector3.new(sign, 0.5, 0)
	return shoulder + Vector3.new(1.45 * sign, 0.42 + lag * sign, 0.4 - math.clamp(state.FlungBow * 0.003, -0.6, 0.6))
end

-- How deep in the fist a thing is held: the whole gold knob of the brake closed in it, whichever way the arm comes at it.
local function depthOf(on: number, line: Vector3, knob: Vector3): number
	if on == BRAKE or on == PAT then
		local along = math.abs(line:Dot(knob))
		return KNOB_HALF * along + KNOB_ROUND * math.sqrt(math.max(0, 1 - along * along)) + 0.13
	end
	return if on == BAR then 0.27 else Tune.FIST
end

-- From a shoulder to what is held `depth` deep in its fist: down the arm and half its width out.
local function reachOf(depth: number): number
	return math.sqrt((1.5 - depth) ^ 2 + 0.25)
end

-- The front of an arm that points along `line`, as an arm swings; one that goes out over the rim lies flat on it, not on its edge.
local function frontOf(torso: CFrame, line: Vector3, on: number?): Vector3
	if on == BRAKE or on == PAT or on == RIM or on == FLUNG then
		local flat = Vector3.yAxis:Cross(line)
		if flat.Magnitude > 0.2 then return flat.Unit * (if flat:Dot(torso.LookVector) < 0 then -1 else 1) end
	end
	local up, look = torso.UpVector, torso.LookVector
	local front = look * (0.25 - line:Dot(up)) + up * line:Dot(look)
	return (front - line * line:Dot(front)).Unit
end

-- `front` (the torso's space, last frame's) laid square to `line` again.
local function carried(torso: CFrame, line: Vector3, front: Vector3): Vector3
	local last = torso:VectorToWorldSpace(front)
	last -= line * line:Dot(last)
	return if last.Magnitude > 0.05 then last.Unit else frontOf(torso, line)
end

-- An arm of the torso's (both in the tub's space) with its fist on `at`: turned about its shoulder, and out of it or into it as far as a gun's hold
-- lets one. The second value is how far the fist is from there.
local function armTo(torso: CFrame, side: number, at: Vector3, depth: number, front: Vector3): (CFrame, number)
	local sign = if side == 1 then 1 else -1
	local shoulder = torso * Vector3.new(sign, 0.5, 0)
	local way = at - shoulder
	local far = math.max(way.Magnitude, 1e-3)
	local line = way / far
	front = carried(torso, line, front)
	local down, reach = 1.5 - depth, reachOf(depth)
	local out = line:Cross(front)
	-- (line, front, out) are where the arm's own (hand, front, hand x front) go.
	local x, y = 0.5 * sign / reach, -down / reach
	local right = line * x - out * y
	local top = line * y + out * x
	local slide = math.clamp(far - reach, -Tune.ARM_IN, Tune.ARM_OUT)
	local arm = CFrame.fromMatrix(shoulder + line * slide, right, top, -front) * CFrame.new(0.5 * sign, -0.5, 0)
	return arm, math.abs(far - reach - slide)
end

-- The lowest an edge gets where it crosses the tub's rim on the side `sign`.
local function lowest(from: Vector3, to: Vector3, sign: number): number
	local a, b = from.X * sign, to.X * sign
	local d = b - a
	if math.abs(d) < 1e-6 then return if a > RIM_IN and a < RIM_OUT then math.min(from.Y, to.Y) else 9 end
	local u, v = (RIM_IN - a) / d, (RIM_OUT - a) / d
	local first, last = math.max(0, math.min(u, v)), math.min(1, math.max(u, v))
	if first > last then return 9 end
	return math.min(from.Y + (to.Y - from.Y) * first, from.Y + (to.Y - from.Y) * last)
end

-- How far an arm is under the rim's top where it goes over it, past what a sleeve gives (+), or how far clear of it (-).
local function sunk(arm: CFrame, sign: number): number
	local at, right, up, back = arm.Position, arm.RightVector * 0.5, arm.UpVector, arm.LookVector * 0.5
	if math.abs(at.X * sign - 2.15) > 2 then return -1 end
	local low = 9
	for a = -1, 1, 2 do
		for b = -1, 1, 2 do
			low = math.min(
				low,
				lowest(at + right * a + back * b - up, at + right * a + back * b + up, sign),
				lowest(at + up * a + back * b - right, at + up * a + back * b + right, sign),
				lowest(at + up * a + right * b - back, at + up * a + right * b + back, sign)
			)
		end
	end
	-- (A sleeve that only brushes the rim's side is let be, and more the less it does.)
	local wide = math.abs(right.X) + math.abs(up.X) + math.abs(back.X)
	local over = math.min(at.X * sign + wide - RIM_IN, RIM_OUT - at.X * sign + wide)
	local deep = RIM_TOP - low - RIM_GIVES
	return if deep > 0 then deep * smooth(over / 0.16) else math.max(deep, -1)
end

-- Where a hand is this frame: on its thing, or on its way there about its shoulder, over the top. `raise`: how much higher, to clear the rim.
local function handAt(state: any, side: number, torso: CFrame, brake: Vector3, clock: number, raise: number): Vector3
	local hand, sign = state.Hands[side], if side == 1 then 1 else -1
	local shoulder = torso * Vector3.new(sign, 0.5, 0)
	local goal, share = placeOf(state, side, hand.On, torso, brake, clock), hand.Share
	local reach = reachOf(hand.Depth)
	if share < 1 then
		local from, way = hand.From - shoulder, goal - shoulder
		local a, b = from.Unit, way.Unit
		-- One even arc from the one to the other, by way of a place over the top: the further round it goes, the higher.
		local along = math.clamp(a:Dot(b), -1, 1)
		local over = (a + b + torso:VectorToWorldSpace(Vector3.new(0.5 * sign, 0.6, 0)) * (OVER * (1.1 - along))).Unit
		local axis = (over - a):Cross(b - over)
		local line = a:Lerp(b, share).Unit
		if axis.Magnitude > 1e-3 then
			axis = axis.Unit
			local flatA, flatB = a - axis * axis:Dot(a), b - axis * axis:Dot(b)
			local round = math.atan2(axis:Dot(flatA:Cross(flatB)), flatA:Dot(flatB)) % (2 * math.pi)
			line = CFrame.fromAxisAngle(axis, round * share) * a
		end
		goal = shoulder
			+ line * math.max(from.Magnitude + (way.Magnitude - from.Magnitude) * share, reach - Tune.ARM_IN)
	end
	if share < 1 then
		-- One turned round on its way keeps the speed it had, and loses it.
		local k = math.clamp((clock - hand.At) / hand.Long, 0, 1)
		goal += hand.Going * (hand.Long * k * (1 - k) ^ 3)
	end
	if raise > 0.001 then
		local way = goal + Vector3.new(0, raise, 0) - shoulder
		goal = shoulder + way * math.min(1, (reach + Tune.ARM_OUT) / way.Magnitude)
	end
	return goal
end

function Motion.Body(state: any, transforms: { CFrame }, now: any): ({ CFrame }, CFrame)
	local dt = math.min(now.Dt, 1 / 20)
	local clock = now.Clock
	local _, yaw = now.Root:ToOrientation()
	local root = CFrame.new(now.Root.Position) * CFrame.Angles(0, yaw, 0)
	local base = root * CFrame.new(0, -3, 0)
	direct(state, now)
	want(state, now)
	local at, speed, to = state.At, state.Speed, state.Want
	local left = dt
	while left > 1e-6 do
		local h = math.min(left, STEP)
		fall(state, now, h)
		for channel = 1, CHANNELS do
			local told = SPRINGS[channel]
			local rate, most = told[1], told[3]
			local moved = speed[channel]
				+ (rate * rate * (to[channel] - at[channel]) - 2 * told[2] * rate * speed[channel]) * h
			local place = at[channel] + moved * h
			if place > most or place < -most then
				place, moved = math.clamp(place, -most, most), -0.2 * moved
			end
			speed[channel], at[channel] = moved, place
		end
		-- The brake's block stops dead on the wheel.
		if at[LEVER] > BRAKE_ON then
			at[LEVER], speed[LEVER] = BRAKE_ON, -0.25 * math.max(speed[LEVER], 0)
		end
		if state.Gem > 0 or state.GemSpeed > 0 then
			state.GemSpeed -= GEM_FALL * h
			state.Gem += state.GemSpeed * h

			if state.Gem <= 0 then
				state.Gem = 0
				local down = -state.GemSpeed
				state.GemSpeed = if down > 6 then 0.24 * down else 0
				if down > 6 then say(state, "Gem", clock) end
			end
		end
		left -= h
	end
	-- Rolled as far as it has gone; locked by the brake, or free in the air.
	local isLocked = not state.IsMoving and clock - state.StoodAt < 0.5
	local roll = if isLocked then 0 else (now.Speed * state.Way - speed[BEHIND]) / Tune.WHEEL
	state.SpinSpeed += (roll - state.SpinSpeed) * (1 - math.exp(-dt * (if now.InAir then 1.5 else 40)))
	state.Spin[1] = (state.Spin[1] + state.SpinSpeed * dt) % (2 * math.pi)
	state.Spin[2] = (state.Spin[2] + state.SpinSpeed * (if state.Pitch < -3 and isLocked then 0.4 else 1) * dt)
		% (2 * math.pi)

	-- (Off the floor they are not heard.)
	local heard = if state.IsMoving and not now.InAir then math.min(1, now.Speed / Tune.HEARD_FULL) ^ 0.6 else 0
	state.Heard += (heard - state.Heard) * (1 - math.exp(-dt / Tune.HEARD_LAG))
	state.Stage.Roll(state.Heard, math.clamp(0.86 + 0.14 * now.Speed / Tune.HEARD_FULL, 0.86, 1.1))

	-- The cart on whichever of its wheels are down.
	local rolled, pitched = math.rad(state.Roll), math.rad(state.Pitch)
	local up = Tune.WHEEL * math.cos(rolled) + Tune.ACROSS * math.sin(math.abs(rolled)) - CHASSIS.Y
	if not now.InAir then
		up += Tune.ALONG * math.sin(math.abs(pitched)) * math.cos(rolled)
	end
	local chassis = CFrame.new(0, up + state.Hop, at[BEHIND])
		* degrees(0, at[SKEW], 0)
		* CFrame.Angles(0, 0, rolled)
		* CFrame.Angles(pitched, 0, 0)
	local tub = CFrame.new(0, at[TUB_Y] + 0.045 * math.abs(at[TUB_Z]) / 4 + 0.03 * math.abs(at[TUB_X]) / 3, 0)
		* degrees(at[TUB_X], 0, at[TUB_Z])
	state.Chassis, state.Tub, state.Base = chassis, tub, base
	-- What the chassis, then the tub, does to a thing of the standing cart.
	local onChassis = CFrame.new(CHASSIS) * chassis * CFrame.new(-CHASSIS)
	local onTub = onChassis * CFrame.new(TUB) * tub * CFrame.new(-TUB)
	state.OnTub = onTub
	local brake = onTub:PointToObjectSpace(onChassis * (LEVER_AT + degrees(at[LEVER], 0, 0) * LEVER_GRIP))

	-- The rider, in the tub's space.
	local torso = CFrame.new(at[HIP_X], HIPS + at[HIP_Y], at[HIP_Z])
		* degrees(0, at[TWIST], 0)
		* degrees(-at[BOW], 0, at[LEAN])
		* CFrame.new(0, 1, 0)
	-- A fist that is on something stays there: it is the trunk that is pulled, or pushed off.
	state.FlungLean += (speed[LEAN] - state.FlungLean) * (1 - math.exp(-dt * 13))
	state.FlungBow += (speed[BOW] - state.FlungBow) * (1 - math.exp(-dt * 13))
	local knob = onTub:VectorToObjectSpace(onChassis:VectorToWorldSpace(degrees(at[LEVER], 0, 0) * LEVER_WAY))
	local isEmpty = not now.IsArmed
	-- (The first frame is stood as it will be.)
	local isFresh = state.IsFresh
	state.IsFresh = false

	for side = 1, 2 do
		local hand = state.Hands[side]
		local x = if state.TipSide == 0 then (if side == 1 then 0.56 else -0.56) else -0.46 * state.TipSide
		hand.Slid += (x - hand.Slid) * (1 - math.exp(-dt * 15))
		local k = math.clamp((clock - hand.At) / hand.Long, 0, 1)
		hand.Share = k * k * k * (k * (6 * k - 15) + 10)
		local line = (placeOf(state, side, hand.On, torso, brake, clock) - torso * Vector3.new(
			if side == 1 then 1 else -1,
			0.5,
			0
		)).Unit
		hand.Depth = hand.DepthFrom + (depthOf(hand.On, line, knob) - hand.DepthFrom) * hand.Share
	end
	local pulled = Vector3.zero
	if isEmpty then
		for _ = 1, 5 do
			for side = 1, 2 do
				local hand = state.Hands[side]
				if hand.On == FLUNG or hand.On == CATCH or hand.On == TOSS then continue end
				local shoulder = torso * Vector3.new(if side == 1 then 1 else -1, 0.5, 0) + pulled
				local way = placeOf(state, side, hand.On, torso, brake, clock) - shoulder
				local far, reach = way.Magnitude, reachOf(hand.Depth)
				local off = far - math.clamp(far, reach - Tune.ARM_IN + 0.04, reach + Tune.ARM_OUT - 0.04)
				pulled += way * (off / far * 0.7 * hand.Share)
			end
		end
	end
	local steps = math.max(1, math.ceil(dt / STEP))

	for _ = 1, steps do
		state.PullSpeed += (PULL_RATE * PULL_RATE * (pulled - state.Pull) - 2 * PULL_RATE * state.PullSpeed) * dt / steps
		state.Pull += state.PullSpeed * dt / steps
	end
	torso = CFrame.new(state.Pull + Vector3.new(0, if isEmpty then state.Lift else 0, 0)) * torso
	if isEmpty then
		local free = torso.Position
		state.Left *= math.exp(-dt * 14)
		torso = CFrame.new(state.Left) * torso
		for pass = 1, 6 do
			-- A back rests on the big Gem's edge, it does not go into it.
			local edge = torso:PointToObjectSpace(GEM_EDGE)
			if edge.Z > -0.5 and edge.Z < 0.5 then
				local part = smooth((1.6 - math.abs(edge.X)) / 0.3)
					* smooth((1.25 - math.abs(edge.Y)) / 0.4)
					* smooth((edge.Z + 0.5) / 0.3)
				torso *= CFrame.new(0, 0, (edge.Z - 0.5) * part)
			end
			for side = 1, 2 do
				local hand = state.Hands[side]
				if hand.On == FLUNG or hand.On == CATCH or hand.On == TOSS then continue end
				local way = placeOf(state, side, hand.On, torso, brake, clock)
					- torso * Vector3.new(if side == 1 then 1 else -1, 0.5, 0)
				local far, reach = way.Magnitude, reachOf(hand.Depth)
				local off = far - math.clamp(far, reach - Tune.ARM_IN - SPARE, reach + Tune.ARM_OUT + SPARE)
				if off ~= 0 then
					-- (Lifted over the rim, they are drawn along to it, not down again.)
					local flat = Vector3.new(way.X, 0, way.Z)
					local level = if off > 0 and pass < 3
						then 0.6 * smooth(state.Lift / 0.12) * smooth((flat.Magnitude - 0.5) / 0.5)
						else 0
					local move = way * (off / far) * (1 - level)
						+ flat * (off * far / math.max(flat.Magnitude, 0.5) ^ 2 * level)
					torso = CFrame.new(move * hand.Share ^ 3) * torso
				end
			end
		end
		-- Nor into the tub's side.
		for sign = -1, 1, 2 do
			local foot = torso * Vector3.new(sign, -1, 0)
			local out = foot.X * sign + 0.5 * math.abs(torso.LookVector.X) - 1.98
			local low = RIM_TOP - foot.Y + 0.1
			if out > 0 and low > 0 then torso = CFrame.new(-sign * out * smooth(low / 0.35), 0, 0) * torso end
		end
		state.Held = torso.Position - free

		local lift = -1

		for side = 1, 2 do
			local hand = state.Hands[side]
			local shoulder = torso * Vector3.new(if side == 1 then 1 else -1, 0.5, 0)
			local sign = if side == 1 then 1 else -1
			local goal = handAt(state, side, torso, brake, clock, hand.Raise)
			-- Over the rim, never through it: the hand goes higher where the arm crosses it far out, and the trunk where it does by the shoulder.
			local deep = sunk(armTo(torso, side, goal, hand.Depth, hand.Front), sign)
			-- (A hand at rest lies on it.)
			deep -= 0.2 * hand.Share ^ 4
			local near, far = shoulder.X * sign, goal.X * sign
			local part = if far - near > 0.1 then math.clamp((2.15 - near) / (far - near), 0, 1) else 0
			local isLoose = hand.On == FLUNG or hand.On == RIM or hand.On == CATCH or hand.On == TOSS
			local own = smooth((part - 0.2) / 0.35) * (if isLoose then 1 else 1 - hand.Share ^ 4)
			local raised = math.clamp(hand.Raise + deep / math.max(part, 0.4), 0, 0.9) * own
			if isFresh then hand.Raise = math.max(raised, 0) end
			for _ = 1, steps do
				hand.RaiseSpeed += (RAISE_RATE * RAISE_RATE * (raised - hand.Raise) - 2 * RAISE_RATE * hand.RaiseSpeed) * dt / steps
				hand.Raise += hand.RaiseSpeed * dt / steps
			end
			lift = math.max(lift, deep * (1 - 0.7 * own))
			goal = handAt(state, side, torso, brake, clock, hand.Raise)

			if dt > 1e-4 and not isFresh then
				local moving = (goal - hand.Place) / dt
				hand.Moving = moving * math.min(1, 50 / math.max(moving.Magnitude, 1))
			end
			hand.Place = goal

			-- It rolls about itself as a thing with weight.
			local line = (goal - shoulder).Unit
			local front, wanted = carried(torso, line, hand.Front), frontOf(torso, line, hand.On)
			local off = math.atan2(line:Dot(front:Cross(wanted)), front:Dot(wanted))
			local rolls = 0
			for _ = 1, steps do
				hand.RollSpeed += (ROLL_RATE * ROLL_RATE * (off - rolls) - 2 * ROLL_RATE * hand.RollSpeed) * dt / steps
				rolls += hand.RollSpeed * dt / steps
			end
			front = CFrame.fromAxisAngle(line, rolls):VectorToWorldSpace(front)
			hand.Front = torso:VectorToObjectSpace(front)
			state.Arms[side], hand.Miss = armTo(torso, side, goal, hand.Depth, hand.Front)
		end
		local lifted = math.clamp(state.Lift + (if lift > 0 then 2.2 else 1) * lift, 0, 0.6)
		for _ = 1, steps do
			state.LiftSpeed += (RAISE_RATE * RAISE_RATE * (lifted - state.Lift) - 2 * RAISE_RATE * state.LiftSpeed) * dt / steps
			state.Lift += state.LiftSpeed * dt / steps
		end
	end

	local out = state.Out
	local body = base * onTub * torso
	state.Torso = body
	out[1] = IN[1] * root:ToObjectSpace(body) * OUT[1]
	-- The face looks where they go, whatever the trunk does; it takes a little of the lean.
	local level = CFrame.Angles(0, yaw, 0)
		* degrees(0, at[LOOK_Y], 0)
		* degrees(at[LOOK_X], 0, at[LOOK_Z] + 0.3 * state.Roll)
	out[2] = IN[2] * CFrame.new(0, 1, 0) * (body.Rotation:Inverse() * level) * CFrame.new(0, 0.5, 0) * OUT[2]
	local isArmed = now.IsArmed == true
	for side = 1, 2 do
		out[2 + side] = if isArmed
			then transforms[2 + side]
			else IN[2 + side] * torso:ToObjectSpace(state.Arms[side]) * OUT[2 + side]
	end
	-- The feet are on the tub's floor under the load, one ahead of the other: the lower the hips, the further apart.
	local legs = state.Legs
	for side = 1, 2 do
		local sign = if side == 1 then 1 else -1
		local hip = torso * Vector3.new(0.5 * sign, -1, 0)
		local tall = hip.Y - WELL_FLOOR
		local apart = math.sqrt(2 * math.max(0, 1 - tall / 2) + 0.012)
		-- (Laid flatter, a leg's own thickness is under it.)
		apart = math.min(math.sqrt(2 * math.max(0, 1 - tall / 2 + 0.27 * math.sin(apart)) + 0.012), 1.2)
		-- (And inside its walls.)
		apart = math.min(apart, math.asin(math.clamp((1.7 - hip.Z * sign) / 2, 0.2, 0.9)))
		local ahead = -apart * sign
		-- At ease: that foot up on the heap.
		if side == 2 then
			ahead += (1.76 - ahead) * smooth(at[LEG])
		end
		local leg = legs[side]
		local across = math.asin(math.clamp((0.55 * sign - hip.X) / 2, -0.45, 0.45))
		for _ = 1, steps do
			leg.AheadSpeed += (LEG_RATE * LEG_RATE * (ahead - leg.Ahead) - 2 * LEG_RATE * leg.AheadSpeed) * dt / steps
			leg.Ahead += leg.AheadSpeed * dt / steps
			leg.AcrossSpeed += (LEG_RATE * LEG_RATE * (across - leg.Across) - 2 * LEG_RATE * leg.AcrossSpeed) * dt / steps
			leg.Across += leg.AcrossSpeed * dt / steps
		end
		local stood = CFrame.new(hip)
			* CFrame.Angles(0, math.rad(at[TWIST] * 0.5), 0)
			* CFrame.Angles(0, 0, leg.Across)
			* CFrame.Angles(leg.Ahead, 0, 0)
			* CFrame.new(0, -1, 0)
		local low = (stood * Vector3.new(0, -1, 0)).Y
			- 0.5 * math.abs(stood.LookVector.Y)
			- 0.5 * math.abs(stood.RightVector.Y)
		if low < WELL_FLOOR then stood = CFrame.new(0, WELL_FLOOR - low, 0) * stood end
		-- (A knee gives where a foot would be through the tub's front or back.)
		local toe = (stood * Vector3.new(0, -1, 0)).Z
		local thick = 0.5 * (math.abs(stood.LookVector.Z) + math.abs(stood.RightVector.Z))
		local past, slope = math.abs(toe) + thick - WELL_END, math.abs(stood.UpVector.Z)
		if past > 0 and slope > 0.1 then
			stood *= CFrame.new(0, math.min(past / slope, 0.95), 0)
		end
		out[4 + side] = IN[4 + side] * torso:ToObjectSpace(stood) * OUT[4 + side]
	end
	return out, root
end

function Motion.Step(state: any, now: any)
	if now.WasHit and not state.SawHit then state.OwedHit = true end
	if now.GotCoin and not state.SawCoin then state.OwedCoin = true end
	local rig, at = state.Rig, state.At
	local set = Rig.Set
	set(rig, "Chassis", state.Chassis)
	set(rig, "Tub", state.Tub)
	set(rig, "Wheels_F", CFrame.Angles(-state.Spin[1], 0, 0))
	set(rig, "Wheels_B", CFrame.Angles(-state.Spin[2], 0, 0))
	set(rig, "Lever", degrees(at[LEVER], 0, 0))
	set(rig, "Load", CFrame.new(0, math.max(at[LOAD_Y], -0.03), 0) * degrees(at[LOAD_X], 0, 0))
	-- (Once over in the air.)
	local turn = 360 * math.clamp((state.Now - state.GemAt) / state.GemLong, 0, 1)
	local out = math.min(state.Gem, 1)
	set(rig, "Nugget", CFrame.new(0.25 * out, state.Gem, 0.2 * out) * degrees(turn, 0, turn))
	set(rig, "Lantern", degrees(at[LAMP_X], 0, at[LAMP_Z]))
	set(rig, "Link", degrees(at[LINK_X], 0, at[LINK_Z]))
end

-- The sparks and the dust: where iron grinds on the floor, thrown back low.
function Motion.After(state: any, now: any)
	local wheels = state.Wheels
	if not wheels then return end
	local clock = now.Clock
	local base = state.Base * CFrame.new(CHASSIS) * state.Chassis * CFrame.new(-CHASSIS)
	local isTipped = not now.InAir and math.abs(state.Roll) > 4 and now.Run > 0.2
	local isBraked = not state.IsMoving and clock - state.StoodAt < 0.34 and math.abs(state.Pitch) > 1 and not now.InAir
	local isClash = state.IsClash or state.HasLanded
	if isTipped ~= state.IsGrinding then
		state.IsGrinding = isTipped
		say(state, if isTipped then "GrindOn" else "GrindOff", clock)
	end
	if isTipped or isBraked or isClash then
		for index = 1, 2 do
			local x, z, out, back = 0, 0, 0, -0.35
			if isClash and state.SlamRoll == 0 and not isBraked then
				-- Down on all of them: the back two are seen.
				x, z = if index == 1 then 2.2 else -2.2, 1.5
				out = math.sign(x) * 0.5
			elseif isBraked then
				x, z = if index == 1 then 2.2 else -2.2, 1.5 * math.sign(state.Pitch)
				out, back = math.sign(x), 0.25
			else
				-- The two it stands on; as it crashes, the two that come down.
				local side = if isClash then -state.SlamRoll else -math.sign(state.Roll)
				x, z = 2.2 * side, if index == 1 then 1.5 else -1.5
				out = side * (if isClash then 0.7 else 0.32)
			end
			local at = base * Vector3.new(x, 0.05, z)
			local way = state.Base:VectorToWorldSpace(Vector3.new(out, 0.36, back * state.Way))
			wheels[index].CFrame = Rig.Real(
				state.Rig,
				CFrame.lookAt(
					Vector3.new(at.X, state.Base.Y + 0.12, at.Z),
					Vector3.new(at.X, state.Base.Y + 0.12, at.Z) + way
				)
			)
		end
	end
	if isTipped or isBraked then
		state.Owed += now.Dt * (if isBraked then 50 else 42) * fxBudget.Share()
		while state.Owed >= 1 do
			state.Owed -= 1
			state.Which = (state.Which + 1) % 3
			fxBudget.Emit(wheels[if state.Which == 0 then 2 else 1].Grind, 1)
		end
	end
	if isClash then
		state.IsClash = false
		local hard = if state.HasLanded then 0.9 else state.SlamHard
		local many = math.floor(1 + 3.4 * hard)
		fxBudget.Emit(wheels[1].Clash, many)
		fxBudget.Emit(wheels[2].Clash, many)
		state.Floor.CFrame = Rig.Real(state.Rig, state.Base * CFrame.new(1.4 * -state.SlamRoll, 0.3, 0.4))
		fxBudget.Emit(state.Floor.Dust, math.floor(1 + 2 * hard))
		if hard > 0.75 and clock - state.GemAt < 0.05 then fxBudget.Emit(state.Heap.Beat, 1) end
	end
	state.Heap.CFrame = Rig.Real(state.Rig, base * CFrame.new(-0.05, 4.2, 1.3))
	if not state.HasGlinted and clock - state.CoinAt > 0.47 then
		state.HasGlinted = true
		if clock - state.CoinAt < 0.7 then fxBudget.Emit(state.Heap.Glint, 4) end
	end
end

return Motion
