-- The Yo-Yo's motion: the arm that throws it, waits on its string, yanks it home and catches it, and the disc itself, which
-- is a thing in the world between the throw and the catch. Answers what meleeMotion answers (a spec's `Motion`), and lays
-- every piece for the spec's `Pieces`. When it leaves, stops, turns home and is caught are the rule's own numbers
-- (MeleeRules/YoYo): the rule only tells where it stopped (Told).
--
-- The arm: two tracks on one clock, as meleeMotion's (the body's in the torso's space, first person's on the screen), each a
-- row of poses by times that hang on the disc's own beats ("Press", "Yank", "Catch"), run through in one smooth line and
-- followed by a spring: a tight one while the arm works, a loose one after the catch. `Aim` is how far the arm points at
-- the disc instead of where its pose says.
-- The hand's frame (Held, HeldFirstPerson) is on the END of the arm: -Z on out of it, +Y out of the back of the hand.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local meleeMotion = require(script.Parent.meleeMotion)
local recoilSpring = require(script.Parent.recoilSpring)
local rule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.YoYo)
local Times = rule.Tune
local V = Vector3.new

local yoyoMotion = {}

-- ================================================================ The model (GunRemakes/YoYo/out/YoYo/pieces.json, studs)

local RADIUS, WINDING, LOOP, STRING, REST_STRING = 0.894, 0.44, 0.63, 8, 1.5
-- The baked axes in the held frame's: ahead -x, up +y, right -z.
local AXES = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)
local UNBAKED = AXES:Inverse()
-- At rest, in the hand's frame: the disc stands on the hand's end, a skull out of the back of the hand; its string leaves the
-- winding on the inner side and runs down the arm to the knot of the loop round the wrist.
local SIDE = -Vector3.xAxis
local ALONG = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, SIDE, Vector3.zAxis:Cross(SIDE))
type THung = { Palm: Vector3, Knot: Vector3, Loop: CFrame, Tight: Vector3 }
-- `tight` how much of its size the loop is drawn at: it goes round the arm it is on.
local function hung(tight: number): THung
	local loop = LOOP * tight
	local palm = V(WINDING - loop, 0, -(RADIUS - 0.02))
	local knot = palm + SIDE * WINDING + Vector3.zAxis * REST_STRING
	return { Palm = palm, Knot = knot, Loop = ALONG * UNBAKED + (knot - SIDE * loop), Tight = Vector3.one * tight }
end
-- First person's arm is slimmer beside the disc than the body's.
local HUNG, HUNG_CLOSE = hung(1), hung(0.72)

-- ================================================================ The poses

export type TPose = { [string]: any }
local NUMBERS =
	table.freeze({ "Yaw", "Pitch", "Reach", "Aim", "Twist", "Chest", "Tilt", "Drop", "Lunge", "Stride", "Push" })
local VECTORS = table.freeze({ "Off", "Elbow" })

-- `on` the beat its time counts from.
local function pose(on: string, at: number, fields: TPose): TPose
	local own: TPose = { Off = V(-1.45, -1.1, -0.5), Elbow = Vector3.zero }
	for _, name in NUMBERS do
		own[name] = 0
	end
	for name, value in fields do
		own[name] = value
	end
	-- `fields` may be another pose.
	own.On, own.At = on, at
	return table.freeze(own)
end
yoyoMotion.Pose = pose

export type TSpec = {
	Hold: { [string]: any },
	-- The body's poses (Yaw + left, Pitch + up of the arm in the torso's space, Reach how far it has left its shoulder) and first
	-- person's (Elbow in the view, Reach the fist's distance from it).
	Rest: TPose,
	ViewRest: TPose,
	Throws: {
		[string]: { Body: { TPose }, View: { TPose }, Spin: number, Roll: number, SpinRoll: number, Bow: Vector3 },
	},
	-- How quick the loose spring is, a second.
	Loose: { Body: number, View: number },
}

local ARM_REACH = 1.46
local JOINT = V(1, 0.5, 0)
-- ViewmodelController's ARM_SCALE.
local ARM_SCALE = 0.83
local TIGHT, DAMPING = 120, 0.9
local LOOSENS, TIGHTENS = 0.06, 0.03
-- It flies and spins on the line of the crosshair: from the eye the way its holder looks (a body's from its neck, or both views would
-- not agree), from ON_LINE of the way out on; before that, and from OFF_LINE of the way home on, it goes between that line and the hand.
local NECK = 4.1
local ON_LINE, OFF_LINE = 0.3, 0.35
-- Never lower over the floor: its own radius, and for a body's (its camera looks down on it) the waist.
local LEAST, LEAST_BODY = 0.95, 2
local STEEPEST = math.rad(40)
-- How quick it follows where they look.
local LOOKS = 80
-- It is drawn this much short of where it bites: its rim in that body's front, or the body hides it from its holder.
local SHORT = 1.9
-- A body this wide is taken for a boss until the rule has said where it stops.
local BOSS_WIDE = 2.2
local SPIN_RATE = 46
-- The skull rolls on in the palm and rights itself.
local RIGHTS, RIGHTS_DAMPING = 24, 0.42

export type TState = {
	Spec: any,
	Clock: number,
	Kind: string?,
	SwingAt: number,
	-- Seconds after the press it turns home, and is caught.
	YankAt: number,
	CatchAt: number,
	-- The disc: "Palm", "Out", "Spin", "Home"; seconds on the clock its last beats came at.
	Phase: string,
	LeftAt: number,
	SpunAt: number,
	YankedAt: number,
	CaughtAt: number,
	Stop: number,
	-- Its holder's reach (PassivesCore.Area of their record), set by whoever draws it; 1 as it is made.
	Area: number,
	From: Vector3,
	Way: Vector3,
	-- The way its holder looks, up and down too (unit).
	Line: Vector3,
	-- Where it is drawn, and by the rule while it spins; what is left of a jump when it was told where it stops late.
	At: Vector3,
	Spot: Vector3,
	Left: number,
	Begins: Vector3,
	Turn: number,
	TurnSpeed: number,
	Roll: number,
	-- The string's ends in the world, for the effects.
	Exit: Vector3,
	Knot: Vector3,
	Axle: Vector3,
	-- Its holder at the feet, set by whoever draws it before each Step.
	Root: CFrame,
	-- Its hand off its feet as the pieces were last laid.
	Posed: CFrame?,
	Aim: Vector3?,
	AimRadius: number?,
	Eye: CFrame?,
	Body: { Drawn: TPose, Speed: TPose, From: TPose, FromSpeed: TPose },
	View: { Drawn: TPose, Speed: TPose, From: TPose, FromSpeed: TPose },
	Loose: number,
	Now: any,
	Laid: { [string]: any },
}

local function track(rest: TPose): any
	local speed = {}
	for _, name in NUMBERS do
		speed[name] = 0
	end
	for _, name in VECTORS do
		speed[name] = Vector3.zero
	end
	return { Drawn = table.clone(rest), Speed = speed, From = rest, FromSpeed = speed }
end

function yoyoMotion.New(spec: any): TState
	local rest = spec.Rest
	return {
		Spec = spec,
		Clock = 0,
		Kind = nil,
		SwingAt = -math.huge,
		YankAt = 0,
		CatchAt = 0,
		Phase = "Palm",
		LeftAt = -math.huge,
		SpunAt = -math.huge,
		YankedAt = -math.huge,
		CaughtAt = -math.huge,
		Stop = Times.EMPTY,
		Area = 1,
		From = Vector3.zero,
		Way = -Vector3.zAxis,
		Line = -Vector3.zAxis,
		At = Vector3.zero,
		Spot = Vector3.zero,
		Left = 0,
		Begins = Vector3.zero,
		Turn = 0,
		TurnSpeed = 0,
		Roll = math.pi / 2,
		Exit = Vector3.zero,
		Knot = Vector3.zero,
		Axle = Vector3.yAxis,
		Root = CFrame.identity,
		Posed = nil,
		Eye = nil,
		Body = track(rest),
		View = track(spec.ViewRest),
		Loose = 0,
		Now = {
			Hand = JOINT + V(0, 0, -ARM_REACH),
			Off = rest.Off,
			Left = 0,
			Twist = rest.Twist,
			Chest = rest.Chest,
			Tilt = rest.Tilt,
			Drop = rest.Drop,
			Lunge = rest.Lunge,
			Stride = rest.Stride,
		},
		Laid = {
			Body = { Frame = CFrame.identity, Stretch = Vector3.one },
			String = { Frame = CFrame.identity, Stretch = Vector3.one, IsShown = false },
			RestString = { Frame = CFrame.identity, Stretch = Vector3.one },
			Loop = { Frame = HUNG.Loop, Stretch = HUNG.Tight },
		},
	}
end

local function setTimes(state: TState)
	state.YankAt = Times.LEAVES + rule.OutSeconds(state.Stop, state.Area) + Times.SPINS
	state.CatchAt = state.YankAt + rule.HomeSeconds(state.Stop, state.Area)
end

-- A throw from wherever the arm is, at the speed it has.
function yoyoMotion.Swing(state: TState, kind: string, _interval: number)
	state.Kind, state.SwingAt = kind, state.Clock
	state.Phase, state.Stop = "Palm", Times.EMPTY * state.Area
	setTimes(state)
	for _, own in { state.Body, state.View } do
		own.From, own.FromSpeed = table.clone(own.Drawn), table.clone(own.Speed)
	end
end

function yoyoMotion.Struck(_state: TState) end

function yoyoMotion.IsCutting(state: TState): boolean
	return state.Phase ~= "Palm"
end

-- The rule says where it stopped. Told after it was drawn further out, it is drawn back in a blink.
function yoyoMotion.Told(state: TState, code: number, value: number, _spot: Vector3?)
	if code ~= rule.STOPPED or (state.Phase ~= "Out" and state.Phase ~= "Spin") then return end
	local stop = value / 100
	if state.Phase == "Spin" then
		state.Left += state.Stop - stop
		state.Spot = state.From + state.Way * stop
	else
		-- How much further out it is drawn than it should be by now.
		local gone = state.Clock - state.SwingAt - Times.LEAVES
		local was = math.clamp(gone / rule.OutSeconds(state.Stop, state.Area), 0, 1) * (state.Stop - SHORT)
		local due = math.clamp(gone / rule.OutSeconds(stop, state.Area), 0, 1) * (stop - SHORT)
		state.Left += was - due
	end
	state.Stop = stop
	setTimes(state)
end

-- ================================================================ The disc's own beats

local FLAT = V(1, 0, 1)

local function stepDisc(state: TState, dt: number)
	local age = state.Clock - state.SwingAt
	local root = state.Root
	local throw = state.Kind and state.Spec.Throws[state.Kind]
	if state.Kind and throw and state.Phase == "Palm" and state.CaughtAt < state.SwingAt and age >= Times.LEAVES then
		state.Phase, state.LeftAt = "Out", state.SwingAt + Times.LEAVES
		state.From, state.Way = root.Position, (root.LookVector * FLAT).Unit
		state.Begins, state.Left = state.At, 0
		-- Who it would meet now, by the holder's own picture (the rule's Aim): where it is told to stop is seldom far from it.
		if state.Aim then
			state.Stop =
				rule.StopFor(-state.Aim.Z - (state.AimRadius or 1), state.Area, (state.AimRadius or 1) >= BOSS_WIDE)
			setTimes(state)
		end
	end
	if state.Phase == "Out" and age >= Times.LEAVES + rule.OutSeconds(state.Stop, state.Area) then
		state.Phase = "Spin"
		state.SpunAt = state.SwingAt + Times.LEAVES + rule.OutSeconds(state.Stop, state.Area)
		state.Spot = state.From + state.Way * state.Stop
	end
	if state.Phase == "Spin" then
		state.Spot = rule.Follow(state.Spot, root.Position, (root.LookVector * FLAT).Unit, state.Stop, dt)
		if age >= state.YankAt then
			state.Phase, state.YankedAt = "Home", state.SwingAt + state.YankAt
			state.Begins = state.At
		end
	end
	if state.Phase == "Spin" or state.Phase == "Home" then
		local far = (state.Spot - root.Position) * FLAT
		state.CatchAt = state.YankAt + rule.HomeSeconds(far.Magnitude, state.Area)
	end
	if state.Phase == "Home" and age >= state.CatchAt then
		state.Phase, state.CaughtAt = "Palm", state.SwingAt + state.CatchAt
		-- What is left of its turn to the next time the skull stands up, a whole one at least.
		local whole = math.pi * 2
		state.Turn = (state.Turn % whole) - (if state.TurnSpeed > 0 then whole else 0)
		state.TurnSpeed *= 0.35
	end
	state.Left *= math.exp(-28 * dt)

	if state.Phase == "Palm" then
		-- Rolling a little in the palm, never quite still.
		local rest = math.sin(state.Clock * 1.7) * 0.07
		state.Turn, state.TurnSpeed = recoilSpring.Settle(state.Turn, state.TurnSpeed, rest, RIGHTS, RIGHTS_DAMPING, dt)
	elseif throw then
		local rate = SPIN_RATE * throw.Spin
		state.TurnSpeed += (rate - state.TurnSpeed) * (1 - math.exp(-60 * dt))
		state.Turn += state.TurnSpeed * dt
		local roll = if state.Phase == "Spin" then throw.SpinRoll elseif state.Phase == "Out" then throw.Roll else 90
		state.Roll += (math.rad(roll) - state.Roll) * (1 - math.exp(-22 * dt))
	end
end

-- ================================================================ The arm

local function timeOf(state: TState, key: TPose): number
	local on = key.On
	return key.At + (if on == "Yank" then state.YankAt elseif on == "Catch" then state.CatchAt else 0)
end

-- The speed through a pose between two stretches' slopes: none where the way turns back, never enough to swing past it.
local function through(before: number, after: number): number
	if before * after <= 0 then return 0 end
	local most = 3 * math.min(math.abs(before), math.abs(after))
	return math.clamp((before + after) / 2, -most, most)
end
local function along(
	u: number,
	span: number,
	a: number,
	b: number,
	before: number?,
	after: number?,
	speed: number?
): number
	local slope = (b - a) / span
	local most = 3 * math.abs(slope)
	local m1 = if speed then math.clamp(speed, -most, most) elseif before then through(before, slope) else 0
	local m2 = if after then through(slope, after) else 0
	local u2, u3 = u * u, u * u * u
	return a * (2 * u3 - 3 * u2 + 1) + m1 * span * (u3 - 2 * u2 + u) + b * (-2 * u3 + 3 * u2) + m2 * span * (u3 - u2)
end

local function alongVector(
	u: number,
	span: number,
	a: Vector3,
	b: Vector3,
	before: Vector3?,
	after: Vector3?,
	speed: Vector3?
): Vector3
	return V(
		along(u, span, a.X, b.X, before and before.X, after and after.X, speed and speed.X),
		along(u, span, a.Y, b.Y, before and before.Y, after and after.Y, speed and speed.Y),
		along(u, span, a.Z, b.Z, before and before.Z, after and after.Z, speed and speed.Z)
	)
end

local wanted: TPose = {}
-- What the poses `keys` say at `at` seconds after the press.
local function sample(state: TState, keys: { TPose }, own: any, rest: TPose, at: number): TPose
	local last = keys[#keys]
	if not state.Kind or at >= timeOf(state, last) then return rest end
	local index = 1
	while timeOf(state, keys[index]) <= at do
		index += 1
	end
	local isFirst = index == 1
	local a: TPose = if isFirst then own.From else keys[index - 1]
	local b = keys[index]
	local from = if isFirst then 0 else timeOf(state, a)
	local to = timeOf(state, b)
	local span = math.max(to - from, 1e-3)
	local u = math.clamp((at - from) / span, 0, 1)
	local before: TPose? = if isFirst then nil elseif index == 2 then own.From else keys[index - 2]
	local beforeSpan = if before then math.max(from - (if index == 2 then 0 else timeOf(state, before)), 1e-3) else 1
	local after: TPose? = keys[index + 1]
	local afterSpan = if after then math.max(timeOf(state, after) - to, 1e-3) else 1
	for _, name in NUMBERS do
		wanted[name] = along(
			u,
			span,
			a[name],
			b[name],
			if before then (a[name] - before[name]) / beforeSpan else nil,
			if after then (after[name] - b[name]) / afterSpan else nil,
			if isFirst then own.FromSpeed[name] else nil
		)
	end
	for _, name in VECTORS do
		wanted[name] = alongVector(
			u,
			span,
			a[name],
			b[name],
			if before then (a[name] - before[name]) / beforeSpan else nil,
			if after then (after[name] - b[name]) / afterSpan else nil,
			if isFirst then own.FromSpeed[name] else nil
		)
	end
	return wanted
end

-- After the catch each part follows at a speed of its own: the arm first, the body's turn last.
local FOLLOWS = table.freeze({
	Yaw = 1.1,
	Pitch = 1.15,
	Reach = 1.2,
	Aim = 1,
	Twist = 0.8,
	Chest = 0.9,
	Tilt = 0.8,
	Drop = 0.8,
	Lunge = 0.75,
	Stride = 0.7,
	Push = 1.2,
	Off = 0.85,
	Elbow = 1,
})

local function follow(state: TState, own: any, to: TPose, loose: number, dt: number)
	local drawn, speed = own.Drawn, own.Speed
	for name, share in FOLLOWS do
		local rate = TIGHT * (loose * share / TIGHT) ^ state.Loose
		drawn[name], speed[name] = recoilSpring.Settle(drawn[name], speed[name], to[name], rate, DAMPING, dt)
	end
end

local function wayOf(yaw: number, pitch: number): Vector3
	local y, p = math.rad(yaw), math.rad(pitch)
	return V(-math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p))
end

-- The arm's way: its pose's, drawn round to the disc by `Aim`; and shaken by the string while it spins.
local function armWay(state: TState, drawn: TPose, from: Vector3, disc: Vector3?, shake: number): Vector3
	local yaw, pitch = drawn.Yaw, drawn.Pitch
	if state.Phase == "Spin" then
		local since = state.Clock - state.SpunAt
		local tug = math.max(1 - ((since - Times.FIRST_BITE) % Times.BITE_EVERY) / 0.05, 0)
		yaw += (math.sin(state.Clock * 173) * 0.6 + math.sin(state.Clock * 131) * 0.4 + tug * 0.8) * shake
		pitch += (math.cos(state.Clock * 157) * 0.7 - tug * 1.2) * shake
	end
	local way = wayOf(yaw, pitch)
	if not disc or drawn.Aim <= 0.01 or state.Phase == "Palm" then return way end
	local toward = disc - from
	if toward.Magnitude < 1 then return way end
	-- Never bent back past the shoulder: it looks round no further than 75 degrees.
	local unit = toward.Unit
	if unit.Z > -0.26 then unit = V(unit.X, unit.Y, -0.26).Unit end
	return way:Lerp(unit, math.clamp(drawn.Aim, 0, 1)).Unit
end

function yoyoMotion.Step(state: TState, dt: number, isClose: boolean, _speed: number, _turn: number?, look: number?)
	state.Clock += dt
	local tip = math.clamp(look or 0, -STEEPEST, STEEPEST)
	local flat = (state.Root.LookVector * FLAT).Unit
	local toward = flat * math.cos(tip) + V(0, math.sin(tip), 0)
	state.Line = if state.Phase == "Palm" then toward else state.Line:Lerp(toward, 1 - math.exp(-LOOKS * dt)).Unit
	stepDisc(state, dt)
	local spec = state.Spec
	local age = state.Clock - state.SwingAt
	local throw = state.Kind and spec.Throws[state.Kind]
	local isHome = not throw or age > state.CatchAt + 0.07
	state.Loose = math.clamp(state.Loose + (if isHome then dt / LOOSENS else -dt / TIGHTENS), 0, 1)
	-- Read ahead by the tight spring's lag, so the throw is drawn on its beat.
	local ahead = age + 2 * DAMPING / TIGHT * (1 - state.Loose)
	local breath = math.sin(state.Clock * 2.4) * 0.045

	local body = state.Body
	follow(
		state,
		body,
		if throw then sample(state, throw.Body, body, spec.Rest, ahead) else spec.Rest,
		spec.Loose.Body,
		dt
	)
	local view = state.View
	if isClose then
		local to = if throw then sample(state, throw.View, view, spec.ViewRest, ahead) else spec.ViewRest
		follow(state, view, to, spec.Loose.View, dt)
	end
	if throw and age > timeOf(state, throw.Body[#throw.Body]) then state.Kind = nil end

	local now, drawn = state.Now, body.Drawn
	for _, name in { "Twist", "Chest", "Tilt", "Drop", "Lunge", "Stride" } do
		now[name] = drawn[name]
	end
	now.Drop = math.max(now.Drop, 0)
	now.Off = drawn.Off + V(0, breath * 0.6, 0)
	local torso = state.Root * meleeMotion.Torso(state :: any, 2)
	local way = armWay(state, drawn, JOINT, torso:PointToObjectSpace(state.At), 1.3)
	now.Hand = JOINT + way * (ARM_REACH + drawn.Reach) + V(0, breath, breath * 0.4)
	if not isClose then return end
	local seen = view.Drawn
	local eye = state.Eye
	seen.Way = armWay(state, seen, seen.Elbow, if eye then eye:PointToObjectSpace(state.At) else nil, 0.45)
	seen.Fist = seen.Elbow + seen.Way * seen.Reach + V(0, breath * 0.5, 0)
end

-- The hand's frame on the end of an arm drawn at `arm`, `half` its half length.
local function handOf(arm: CFrame, half: number): CFrame
	local up, back = arm.UpVector, arm.LookVector
	return CFrame.fromMatrix(arm.Position - up * half, back:Cross(up), back, up)
end

function yoyoMotion.Held(state: TState): CFrame
	local arm = meleeMotion.ArmFrame(1, state.Now.Hand)
	return handOf(arm, 1)
end

function yoyoMotion.HeldFirstPerson(state: TState): CFrame
	local seen = state.View.Drawn
	local hold = state.Spec.Hold
	local thick = ARM_SCALE * hold.Scale * hold.Arm
	local fist, elbow = seen.Fist or hold.Grip, seen.Elbow
	-- ViewmodelController's armFrame.
	local up = (elbow - fist).Unit
	local flat = Vector3.xAxis - up * up.X
	local side = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.yAxis
	return handOf(CFrame.fromMatrix(fist - up * thick * hold.Fist, side, up), 0)
end

function yoyoMotion.FirstPersonFists(state: TState, _apart: number): (Vector3, Vector3)
	local seen = state.View.Drawn
	return seen.Fist or state.Spec.Hold.Grip, seen.Off
end

function yoyoMotion.ViewNow(state: TState): any
	return state.View.Drawn
end

-- ================================================================ The pieces

-- A piece whose baked axes lie along `x` and `y`, its origin at `at`, all in the world, as the held frame `drawn` (of a copy
-- `scale` its size) has it.
local function placed(drawn: CFrame, scale: number, at: Vector3, x: Vector3, y: Vector3, z: Vector3): CFrame
	local own = drawn:ToObjectSpace(CFrame.fromMatrix(at, x, y, z)) * UNBAKED
	return CFrame.new(own.Position / scale) * own.Rotation
end

local function smooth(u: number): number
	local v = math.clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end

-- The crosshair's line `far` studs ahead (over the floor) of `eye`.
local function onLine(state: TState, eye: Vector3, far: number, least: number): Vector3
	local line = state.Line
	local flat = line * FLAT
	local at = eye + line * (far / math.max(flat.Magnitude, 0.1))
	return V(at.X, math.max(at.Y, state.Root.Y + least), at.Z)
end

-- What carries `from` onto that line, or off it: how far off it that place is, and how far ahead.
local function offLine(state: TState, eye: Vector3, from: Vector3, least: number): (Vector3, number)
	local ahead = math.max((from - eye):Dot((state.Line * FLAT).Unit), 0.2)
	return from - onLine(state, eye, ahead, least), ahead
end

-- The hand's frame as it will stand when the pieces are seen. In the game a body's arms are posed after `handle` was read, and the
-- pieces hang off the hand: a turn of 30 degrees in that frame threw a disc 10 studs out 4 studs aside, away from its own streak.
-- So it is carried on by what the motion's own hand has turned since. The stage hands over the hand of now: nothing to add.
local function handSeen(state: TState, handle: CFrame): CFrame
	local root = state.Root
	local reach = meleeMotion.Torso(state :: any, 2) * yoyoMotion.Held(state)
	local was = state.Posed
	state.Posed = reach
	local own = root * reach
	local off = (own.Position - handle.Position).Magnitude + (own.LookVector - handle.LookVector).Magnitude
	if not was or off < 0.01 then return handle end
	return own * (root * was):Inverse() * handle
end

function yoyoMotion.Pieces(state: TState, isClose: boolean, handle: CFrame): { [string]: any }
	local spec, laid = state.Spec, state.Laid
	local drawn = if isClose then handle else handSeen(state, handle)
	local scale = if isClose then spec.Hold.Scale else 1
	if isClose then state.Eye = drawn * yoyoMotion.HeldFirstPerson(state):Inverse() end
	local rest = if isClose then HUNG_CLOSE else HUNG
	local palm = drawn * (rest.Palm * scale)
	local knot = drawn * (rest.Knot * scale)
	laid.Loop.Frame, laid.Loop.Stretch = rest.Loop, rest.Tight
	local phase = state.Phase
	local age = state.Clock - state.SwingAt
	local throw = state.Kind and spec.Throws[state.Kind]

	-- Where it is.
	local at = palm
	local eye = if isClose and state.Eye then state.Eye.Position else state.Root.Position + V(0, NECK, 0)
	local least = if isClose then LEAST else LEAST_BODY
	if phase == "Out" and throw then
		local u = math.clamp((age - Times.LEAVES) / rule.OutSeconds(state.Stop, state.Area), 0, 1)
		local off, ahead = offLine(state, eye, state.Begins, least)
		local early = math.min(u / ON_LINE, 1)
		at = onLine(state, eye, ahead + (state.Stop - SHORT - ahead) * u + state.Left, least)
			+ off * (1 - smooth(early))
			+ state.Root:VectorToWorldSpace(throw.Bow) * math.sin(early * math.pi)
	elseif phase == "Spin" then
		-- It chews: thrust on into them at each bite and drawn back, never off the line.
		local since = state.Clock - state.SpunAt
		local bite = math.exp(-((since - Times.FIRST_BITE) % Times.BITE_EVERY) * 45)
		at = onLine(state, eye, state.Stop - SHORT + state.Left + 0.35 * bite, least)
	elseif phase == "Home" then
		local u = rule.HomeShare((age - state.YankAt) / math.max(state.CatchAt - state.YankAt, 0.01))
		local _, from = offLine(state, eye, state.Begins, least)
		local off, ahead = offLine(state, eye, palm, least)
		at = onLine(state, eye, from + (ahead - from) * u, least) + off * smooth((u - OFF_LINE) / (1 - OFF_LINE))
	end
	state.At, state.Knot = at, knot

	-- Its size: first person's own in the hand, its true one out in the world.
	local far = (at - palm).Magnitude
	local grown = if isClose then 1 + (1 / scale - 1) * smooth(far / 5) else 1
	local winding = WINDING * scale * grown

	-- Its axle, square to the string: out of the back of the hand in the palm, level or laid over outside; the string leaves the
	-- winding on the side it is wound from.
	local own = drawn.UpVector
	local s = knot - at
	s = if s.Magnitude > 1e-3 then s.Unit else -drawn.LookVector
	local axle = own
	if phase ~= "Palm" then
		local level = s:Cross(Vector3.yAxis)
		level = if level.Magnitude > 0.05 then level.Unit else drawn.RightVector
		local over = level:Cross(s).Unit
		if over.Y < 0 then over = -over end
		axle = own:Lerp(level * math.cos(state.Roll) + over * math.sin(state.Roll), smooth(far / 2.5))
	end
	local exit = at
	for _ = 1, 5 do
		axle = (axle - s * axle:Dot(s)).Unit
		exit = at + s:Cross(axle) * winding
		local toward = knot - exit
		if toward.Magnitude > 1e-3 then s = toward.Unit end
	end
	local out = axle:Cross(s)
	local cos, sin = math.cos(state.Turn), math.sin(state.Turn)
	local x = out * cos - s * sin
	state.Exit, state.Axle = exit, axle
	laid.Body.Frame = placed(drawn, scale, at, x, axle:Cross(x), axle)
	laid.Body.Stretch = Vector3.one * grown

	-- The string: the piece at the finger, then the long one to the winding, met at a node that trembles.
	local long = (knot - exit).Magnitude
	local near = math.min(math.max(REST_STRING * scale, long * 0.42), long)
	local node = exit + s * (long - near)
	local isLong = long - near > 0.02
	if isLong and phase ~= "Palm" then
		local shake = if phase == "Spin" then 0.075 else 0.03
		if isClose then
			shake *= 0.55
		end
		local yanked = state.Clock - state.YankedAt
		if yanked < 0.08 then
			shake *= 3 * (1 - yanked / 0.08) + 1
		end
		node += (out * math.sin(state.Clock * 190) + axle * math.cos(state.Clock * 233)) * shake
	end
	local function string(piece: any, from: Vector3, to: Vector3, length: number, thick: number)
		local way = to - from
		local span = way.Magnitude
		local dir = if span > 1e-3 then way / span else s
		local y = axle - dir * axle:Dot(dir)
		y = y.Unit
		piece.Frame = placed(drawn, scale, from, dir, y, dir:Cross(y))
		piece.Stretch = V(span / (length * scale), thick, thick)
	end
	string(laid.RestString, node, knot, REST_STRING, if phase == "Palm" then 1 else 1.3)
	laid.String.IsShown = isLong
	if isLong then string(laid.String, exit, node, STRING, if isClose then 2.1 else 1.5) end
	return laid
end

return table.freeze(yoyoMotion)
