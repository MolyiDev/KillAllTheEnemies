-- A plain melee weapon's swing in code, sampled each frame: the Double Axe's method (axeMotion, Animations.md 31 and 89)
-- for any weapon whose moves are written in a spec (meleeKinds). Two tracks run on one clock and land on the same beat: the body's
-- (keys in torso space, on springs) and first person's (keys on the screen, in the view's space). The wind-up and the blow
-- are always their fixed seconds; only the way home is quicker on a faster weapon. Pure: it owns no instance.
--
-- Spaces: torso space is the torso's own CFrame (-Z ahead, +X right, +Y up), its middle the origin; a swing's twist turns
-- the torso and everything here with it. The held frame sits on the right palm at rest on its grip: -Z to the weapon's
-- tip, +X out of a face, +Y across the blade. View space is the camera's (-Z ahead).
local recoilSpring = require(script.Parent.recoilSpring)

local meleeMotion = {}

-- One key of the body's track: `At` seconds after the press (up to the blow, then on into the way home).
export type TKey = {
	At: number,
	-- The right fist, where the tip points and where a face looks (not unit).
	Hand: Vector3,
	Tip: Vector3,
	Face: Vector3,
	-- How far the right hand has slid up its grip toward the tip (studs; under 0, down).
	Slide: number,
	-- The torso: its twist (+ to the left), the chest's lean (+ back) and tilt (+ onto the left side), radians; how far it
	-- has sunk over the legs, and how far the whole body has stepped ahead over its feet (studs).
	Twist: number,
	Chest: number,
	Tilt: number,
	Drop: number,
	Lunge: number,
	-- The legs split (radians: the right leg this much ahead, the left as much behind).
	Stride: number,
	-- Two hands: how far the left fist has slid down its grip toward the butt (studs).
	Left: number,
	-- One hand: where the empty left fist is (torso space).
	Off: Vector3,
}
-- One key of first person's: the right fist, the weapon's yaw (0 ahead, + to the left), pitch (0 level, 90 up, past it
-- leaning back over the shoulder) and roll about itself (degrees), how far it has slid out through the fists toward its
-- tip (studs), the empty left fist (one hand; low out of the view when it is not to be seen), and the ease of the stretch
-- up to it.
export type TViewKey = {
	At: number,
	Palm: Vector3,
	Yaw: number,
	Pitch: number,
	Roll: number,
	Choke: number,
	Off: Vector3,
	Ease: (number) -> number,
	-- Where each forearm comes from (view space), when it moves with the key; else the spec's Shoulders.
	Elbow: Vector3?,
	ElbowLeft: Vector3?,
	-- Two hands: how far the left fist has slid down its grip here (studs; the body's own `Left` when a spec's keys have none);
	-- and how far the eye itself has gone ahead with the blow (studs).
	Left: number?,
	Push: number?,
}
-- First person's key when THE ARM SWINGS AND THE WEAPON GOES WITH IT (meleeMotion.Arm; a spec has these or TViewKeys, never
-- both): the forearm comes from `Elbow` and points `Yaw` (+ left) and `Pitch` (+ up) degrees, the fist `Reach` studs along it;
-- `Twist` turns the whole forearm about itself (+ rolls its top to the left); the weapon stands `Bend` degrees up off the
-- forearm (the wrist: it moves little) and is turned `Roll` about itself in the fist. Channels run through the keys in one
-- smooth line with no stop on a key and no swing past one.
export type TArmKey = {
	At: number,
	Elbow: Vector3,
	Yaw: number,
	Pitch: number,
	Reach: number,
	Twist: number,
	Bend: number,
	Roll: number,
	Choke: number,
	-- As a TViewKey's.
	Left: number,
	Push: number,
	Off: Vector3,
	ElbowLeft: Vector3?,
	Palm: Vector3,
	IsArm: true,
}
export type TSwing = {
	-- When the blow lands, seconds after the press; when the edge cuts (its trail's only time).
	Hit: number,
	Cut: Vector2,
	Keys: { TKey },
	View: { TViewKey },
	-- Which side of the view the view's jolt goes to as it lands (degrees: pitch + up, yaw + left, roll + left).
	Kick: Vector3?,
}
export type TSpec = {
	Hands: number,
	-- Seconds between presses the way home is laid out for.
	Seconds: number,
	Breath: number,
	BreathRate: number,
	HandRate: number,
	HandDamping: number,
	TwistRate: number,
	TwistDamping: number,
	TurnRate: number,
	Rest: TKey,
	ViewRest: TViewKey,
	Swings: { [string]: TSwing },
	-- The swings a held trigger goes through, in turn.
	Order: { string },
	-- The way home flows: `After` seconds past the blow the keys stop being stations and become only where it is heading, each
	-- part following on a spring of its own speed (`View`, `Body`: how quick, a second; about 9 heavy, 14 light): the arm goes
	-- first, the weapon's turn trails it and settles. The next swing takes it up at the speed it has.
	Home: { After: number, View: number, Body: number }?,
	-- First person: how far each fist sits off the middle of what it holds (view space, studs).
	Beside: { Right: Vector3, Left: Vector3 }?,
	-- First person's hold, the part of ViewmodelController's THoldShape this weapon says for itself.
	Hold: { [string]: any },
	-- What a swing that lands does to its holder's view: how long the swing holds and how much of its speed it keeps
	-- meanwhile, the shake's strength and the degrees the view narrows. IsFloor: it lands on the floor, body or none.
	Feel: { Stop: number, StopPace: number, Shake: number, Zoom: number },
	IsFloor: boolean?,
	-- Its sounds (nodes of the weapon's folder under Sounds.Guns), each At seconds after the press.
	Sounds: { { Node: string, At: number } },
}

meleeMotion.Ease = table.freeze({
	-- A wind-up thrown out that settles; a cut or a fall that speeds up all the way (a square: a cube lands half its way in
	-- its last frame); an even way home; both ends soft.
	Thrown = function(u: number): number
		local left = 1 - u
		return 1 - left * left * left
	end,
	Falling = function(u: number): number
		return u * u
	end,
	Even = function(u: number): number
		return u
	end,
	Smooth = function(u: number): number
		return u * u * (3 - 2 * u)
	end,
})

local NUMBERS = table.freeze({ "Slide", "Twist", "Chest", "Tilt", "Drop", "Lunge", "Stride", "Left" })
local VECTORS = table.freeze({ "Hand", "Tip", "Face", "Off" })
-- What a view key may leave out.
local ELBOWS = table.freeze({ "Elbow", "ElbowLeft" })
local SLIDES = table.freeze({ "Left", "Push" })
local FIST_AT_SIDE = Vector3.new(-1.55, -1.45, -0.15)
local FIST_UNSEEN = Vector3.new(-1.6, -4.2, -2.4)
local ELBOW_UNSEEN = Vector3.new(-2.4, -5, 0)

-- A body key from the fields that are not nothing.
function meleeMotion.Key(at: number, hand: Vector3, tip: Vector3, face: Vector3, more: { [string]: any }?): TKey
	local key: any = { At = at, Hand = hand, Tip = tip, Face = face, Off = FIST_AT_SIDE }
	for _, name in NUMBERS do
		key[name] = 0
	end
	for name, value in more or {} do
		key[name] = value
	end
	return table.freeze(key)
end

function meleeMotion.View(
	at: number,
	palm: Vector3,
	yaw: number,
	pitch: number,
	roll: number,
	ease: (number) -> number,
	more: { [string]: any }?
): TViewKey
	local key: any =
		{ At = at, Palm = palm, Yaw = yaw, Pitch = pitch, Roll = roll, Ease = ease, Choke = 0, Off = FIST_UNSEEN }
	for name, value in more or {} do
		key[name] = value
	end
	return table.freeze(key)
end

function meleeMotion.Arm(
	at: number,
	elbow: Vector3,
	yaw: number,
	pitch: number,
	reach: number,
	twist: number,
	bend: number,
	more: { [string]: any }?
): TArmKey
	local key: any = {
		At = at,
		Elbow = elbow,
		Yaw = yaw,
		Pitch = pitch,
		Reach = reach,
		Twist = twist,
		Bend = bend,
		Roll = 0,
		Choke = 0,
		Left = 0,
		Push = 0,
		Off = FIST_UNSEEN,
		ElbowLeft = ELBOW_UNSEEN,
		IsArm = true,
	}
	for name, value in more or {} do
		key[name] = value
	end
	key.Palm = (CFrame.new(elbow) * CFrame.fromEulerAnglesYXZ(math.rad(pitch), math.rad(yaw), 0) * CFrame.new(
		0,
		0,
		-reach
	)).Position
	return table.freeze(key)
end

-- First person's keys for a swing THE BODY does: the chest turns about `pivot` and takes both shoulders of `hold` round with it,
-- the arm goes with them, and the weapon stands off the forearm by the wrist alone. So a hand crosses the whole view and the
-- weapon goes because it does. `chest` and `yaw` + to the left (`yaw` the forearm's in the view, the chest's turn in it),
-- `shift` how far the shoulders have come besides (the body stepping in, sinking, reaching up).
function meleeMotion.Carried(hold: any, pivot: Vector3)
	return function(
		at: number,
		chest: number,
		yaw: number,
		pitch: number,
		reach: number,
		twist: number,
		bend: number,
		more: { [string]: any }?
	): TArmKey
		local turn = CFrame.new(pivot) * CFrame.Angles(0, math.rad(chest), 0) * CFrame.new(-pivot)
		local own = if more then table.clone(more) else {}
		local shift = own.Shift or Vector3.zero
		own.Shift = nil
		own.ElbowLeft = turn * hold.Left + shift
		return meleeMotion.Arm(at, turn * hold.Right + shift, yaw, pitch, reach, twist, bend, own)
	end
end

-- `key` again at another time (the way home ends on the rest's).
function meleeMotion.At(key: any, at: number, ease: ((number) -> number)?): any
	local copy = table.clone(key)
	copy.At = at
	if ease then copy.Ease = ease end
	return table.freeze(copy)
end

export type TState = {
	Spec: TSpec,
	Clock: number,
	Kind: string?,
	SwingAt: number,
	Pace: number,
	From: any,
	-- What is drawn now: every channel of a body key, `Hand` and `Twist` where their springs have them.
	Now: any,
	HandSpeed: Vector3,
	TwistSpeed: number,
	View: any,
	ViewFrom: any,
	-- How fast each channel of an arm-swung view goes (a second), so the next swing leaves at the last one's speed.
	ViewSpeed: { [string]: any },
	ViewSpeedFrom: { [string]: any },
	StruckAt: number,
	-- How much the way home's springs carry it now (0 a swing's own keys, 1 home), and first person's as drawn on them.
	Loose: number,
	Drawn: any,
	DrawnSpeed: { [string]: any },
}

function meleeMotion.New(spec: TSpec): TState
	local now = table.clone(spec.Rest) :: any
	now.Tip, now.Face = now.Tip.Unit, now.Face.Unit
	return {
		Spec = spec,
		Clock = 0,
		Kind = nil,
		SwingAt = -math.huge,
		Pace = 1,
		From = spec.Rest,
		Now = now,
		HandSpeed = Vector3.zero,
		TwistSpeed = 0,
		View = table.clone(spec.ViewRest),
		ViewFrom = spec.ViewRest,
		ViewSpeed = {},
		ViewSpeedFrom = {},
		StruckAt = -math.huge,
		Loose = 0,
		Drawn = nil,
		DrawnSpeed = {},
	}
end

-- A swing of `kind` begins from wherever the weapon is; the next may come in `interval` seconds.
function meleeMotion.Swing(state: TState, kind: string, interval: number)
	state.Kind = kind
	state.SwingAt = state.Clock
	state.Pace = math.max(state.Spec.Seconds / math.max(interval, 0.05), 1)
	local from = table.clone(state.Now)
	from.At = 0
	state.From = from
	state.ViewFrom = table.clone(state.Drawn or state.View)
	state.ViewSpeedFrom = table.clone(if state.Drawn then state.DrawnSpeed else state.ViewSpeed)
end

-- Seconds into the swing on its keys' clock (the way home at the pace); nil at rest.
function meleeMotion.KeyTime(state: TState): number?
	local kind = state.Kind
	if not kind then return nil end
	local hit = state.Spec.Swings[kind].Hit
	local age = state.Clock - state.SwingAt
	return if age <= hit then age else hit + (age - hit) * state.Pace
end

function meleeMotion.IsCutting(state: TState): boolean
	local at = meleeMotion.KeyTime(state)
	if not at then return false end
	local cut = state.Spec.Swings[state.Kind :: string].Cut
	return at >= cut.X and at <= cut.Y
end

function meleeMotion.Struck(state: TState)
	state.StruckAt = state.Clock
end

-- A cubic through the keys, each key's speed the mean of its two sides' (none at an end).
local function hermite(
	u: number,
	t0: number?,
	t1: number,
	t2: number,
	t3: number?,
	p0: any,
	p1: any,
	p2: any,
	p3: any
): any
	local span = t2 - t1
	local slope = (p2 - p1) / span
	local m1 = if t0 then (slope + (p1 - p0) / (t1 - t0)) * 0.5 else slope * 0
	local m2 = if t3 then ((p3 - p2) / (t3 - t2) + slope) * 0.5 else slope * 0
	local u2, u3 = u * u, u * u * u
	return p1 * (2 * u3 - 3 * u2 + 1) + m1 * span * (u3 - 2 * u2 + u) + p2 * (-2 * u3 + 3 * u2) + m2 * span * (u3 - u2)
end

local wanted: any = {}

local function target(state: TState, at: number?): any
	if not at then return state.Spec.Rest end
	local keys: { any } = state.Spec.Swings[state.Kind :: string].Keys
	if at >= keys[#keys].At then
		state.Kind = nil
		return state.Spec.Rest
	end
	local index = 1
	while keys[index].At <= at do
		index += 1
	end
	local a: any = if index == 1 then state.From else keys[index - 1]
	local b = keys[index]
	local before = if index == 1 then nil elseif index == 2 then state.From else keys[index - 2]
	local after = keys[index + 1]
	local u = math.clamp((at - a.At) / (b.At - a.At), 0, 1)
	local t0 = if before then before.At else nil
	local t3 = if after then after.At else nil
	local p0, p3 = before or a, after or b
	for _, name in NUMBERS do
		wanted[name] = hermite(u, t0, a.At, b.At, t3, p0[name], a[name], b[name], p3[name])
	end
	for _, name in VECTORS do
		wanted[name] = hermite(u, t0, a.At, b.At, t3, p0[name], a[name], b[name], p3[name])
	end
	return wanted
end

local function turnToward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-4 then mixed.Unit else to
end

local ARM_NUMBERS = table.freeze({ "Yaw", "Pitch", "Reach", "Twist", "Bend", "Roll", "Choke", "Left", "Push" })
local ARM_VECTORS = table.freeze({ "Elbow", "ElbowLeft", "Off" })

-- The speed through a key between two stretches' slopes: none where the way turns back, never enough to swing past a key.
local function through(before: number, after: number): number
	if before * after <= 0 then return 0 end
	local mean = (before + after) / 2
	local most = 3 * math.min(math.abs(before), math.abs(after))
	return math.clamp(mean, -most, most)
end

local function along(
	u: number,
	span: number,
	p1: number,
	p2: number,
	before: number?,
	after: number?,
	speed: number?
): number
	local slope = (p2 - p1) / span
	local m1 = if speed
		then math.clamp(speed, -3 * math.abs(slope) - 40, 3 * math.abs(slope) + 40)
		elseif before then through(before, slope)
		else 0
	local m2 = if after then through(slope, after) else 0
	local u2, u3 = u * u, u * u * u
	return p1 * (2 * u3 - 3 * u2 + 1) + m1 * span * (u3 - 2 * u2 + u) + p2 * (-2 * u3 + 3 * u2) + m2 * span * (u3 - u2)
end

local function alongVector(
	u: number,
	span: number,
	p1: Vector3,
	p2: Vector3,
	before: Vector3?,
	after: Vector3?,
	speed: Vector3?
): Vector3
	return Vector3.new(
		along(u, span, p1.X, p2.X, before and before.X, after and after.X, speed and speed.X),
		along(u, span, p1.Y, p2.Y, before and before.Y, after and after.Y, speed and speed.Y),
		along(u, span, p1.Z, p2.Z, before and before.Z, after and after.Z, speed and speed.Z)
	)
end

local function stepArm(state: TState, at: number?, breath: number, dt: number)
	local pose, speeds = state.View, state.ViewSpeed
	local rest: any = state.Spec.ViewRest
	local keys: { any }? = if at then state.Spec.Swings[state.Kind :: string].View :: any else nil
	if not at or not keys or at >= keys[#keys].At then
		for _, name in ARM_NUMBERS do
			pose[name], speeds[name] = rest[name], 0
		end
		for _, name in ARM_VECTORS do
			pose[name], speeds[name] = rest[name] + Vector3.new(0, breath, 0), Vector3.zero
		end
	else
		local index = 1
		while keys[index].At <= at do
			index += 1
		end
		local first = index == 1
		local a: any = if first then state.ViewFrom else keys[index - 1]
		local b = keys[index]
		local startAt = if first then 0 else a.At
		local span = b.At - startAt
		local u = (at - startAt) / span
		local before: any = if first then nil elseif index == 2 then state.ViewFrom else keys[index - 2]
		local beforeSpan = if before then startAt - (if index == 2 then 0 else before.At) else 1
		local after = keys[index + 1]
		local afterSpan = if after then after.At - b.At else 1
		for _, name in ARM_NUMBERS do
			local was = pose[name]
			pose[name] = along(
				u,
				span,
				a[name],
				b[name],
				if before then (a[name] - before[name]) / beforeSpan else nil,
				if after then (after[name] - b[name]) / afterSpan else nil,
				if first then state.ViewSpeedFrom[name] or 0 else nil
			)
			if dt > 0 then speeds[name] = (pose[name] - was) / dt end
		end
		for _, name in ARM_VECTORS do
			local was = pose[name]
			pose[name] = alongVector(
				u,
				span,
				a[name],
				b[name],
				if before then (a[name] - before[name]) / beforeSpan else nil,
				if after then (after[name] - b[name]) / afterSpan else nil,
				if first then state.ViewSpeedFrom[name] or Vector3.zero else nil
			)
			if dt > 0 then speeds[name] = (pose[name] - was) / dt end
		end
	end
	pose.Palm = (
		CFrame.new(pose.Elbow)
		* CFrame.fromEulerAnglesYXZ(math.rad(pose.Pitch), math.rad(pose.Yaw), 0)
		* CFrame.new(0, 0, -pose.Reach)
	).Position
end

-- The forearm (view space): at the elbow, -Z along it to the fist.
function meleeMotion.Forearm(state: TState): CFrame
	local pose = meleeMotion.ViewNow(state)
	return CFrame.new(pose.Elbow)
		* CFrame.fromEulerAnglesYXZ(math.rad(pose.Pitch), math.rad(pose.Yaw), 0)
		* CFrame.Angles(0, 0, math.rad(pose.Twist))
end

local function stepView(state: TState, at: number?, breath: number)
	local pose = state.View
	local rest = state.Spec.ViewRest
	local keys = if at then state.Spec.Swings[state.Kind :: string].View else nil
	if not at or not keys or at >= keys[#keys].At then
		pose.Palm, pose.Off = rest.Palm + Vector3.new(0, breath, 0), rest.Off + Vector3.new(0, breath, 0)
		pose.Yaw, pose.Pitch, pose.Roll, pose.Choke = rest.Yaw, rest.Pitch, rest.Roll, rest.Choke
		pose.Elbow, pose.ElbowLeft = rest.Elbow, rest.ElbowLeft
		pose.Left, pose.Push = rest.Left, rest.Push
		return
	end
	local index = 1
	while keys[index].At <= at do
		index += 1
	end
	local to = keys[index]
	local from: any = if index == 1 then state.ViewFrom else keys[index - 1]
	local startedAt = if index == 1 then 0 else keys[index - 1].At
	local u = to.Ease(math.clamp((at - startedAt) / (to.At - startedAt), 0, 1))
	pose.Palm = from.Palm:Lerp(to.Palm, u)
	pose.Off = from.Off:Lerp(to.Off, u)
	pose.Yaw = from.Yaw + (to.Yaw - from.Yaw) * u
	pose.Pitch = from.Pitch + (to.Pitch - from.Pitch) * u
	pose.Roll = from.Roll + (to.Roll - from.Roll) * u
	pose.Choke = from.Choke + (to.Choke - from.Choke) * u
	for _, name in ELBOWS do
		if from[name] and to[name] then pose[name] = from[name]:Lerp(to[name], u) end
	end
	for _, name in SLIDES do
		if from[name] or to[name] then pose[name] = (from[name] or 0) + ((to[name] or 0) - (from[name] or 0)) * u end
	end
end

-- How quick each part follows on the way home, as a share of `Home.View`: the arm first, the weapon's own turn last.
local FOLLOWS = table.freeze({
	Elbow = 1.25,
	ElbowLeft = 1.15,
	Palm = 1.15,
	Off = 1,
	Reach = 1.15,
	Push = 1.3,
	Yaw = 1.05,
	Pitch = 0.95,
	Left = 0.9,
	Choke = 0.85,
	Twist = 0.82,
	Roll = 0.78,
	Bend = 0.72,
})
-- On a swing's own keys the springs are this quick and look as far ahead as they lag: only the corners are rounded.
local TIGHT, DAMPING = 95, 0.92
local AHEAD = 0.05
local LOOSENS, TIGHTENS = 0.1, 0.14

local function drawView(state: TState, dt: number)
	local home = state.Spec.Home :: any
	local pose = state.View
	local drawn = state.Drawn
	if not drawn then
		state.Drawn = table.clone(pose)
		return
	end
	for name, share in FOLLOWS do
		local wants = pose[name]
		if wants == nil then
			drawn[name] = nil
			continue
		end
		local at = drawn[name]
		if at == nil then
			drawn[name] = wants
			continue
		end
		local rate = TIGHT * (home.View * share / TIGHT) ^ state.Loose
		drawn[name], state.DrawnSpeed[name] =
			recoilSpring.Settle(at, state.DrawnSpeed[name] or wants * 0, wants, rate, DAMPING, dt)
	end
end

-- First person's pose as it is drawn.
function meleeMotion.ViewNow(state: TState): any
	return state.Drawn or state.View
end

-- `isClose`: first person draws it. Its track waits while nobody does, and starts where the swing is when somebody does.
function meleeMotion.Step(state: TState, dt: number, isClose: boolean)
	state.Clock += dt
	local spec, now = state.Spec, state.Now
	local at = meleeMotion.KeyTime(state)
	local breath = math.sin(state.Clock * spec.BreathRate * 2 * math.pi) * spec.Breath
	local home = spec.Home
	if home then
		local isHome = not at or at > spec.Swings[state.Kind :: string].Hit + home.After
		local toward = if isHome then dt / LOOSENS else -dt / TIGHTENS
		state.Loose = math.clamp(state.Loose + toward, 0, 1)
	end
	-- Read ahead by the tight springs' lag, so the blow is drawn on its beat.
	local seen = at
	if at and home then seen = at + math.min(2 * DAMPING / (TIGHT * (home.View / TIGHT) ^ state.Loose), AHEAD) end
	if not isClose then
		state.Drawn = nil
	else
		if (spec.ViewRest :: any).IsArm then
			stepArm(state, seen, breath, dt)
		else
			stepView(state, seen, breath)
		end
		if home then drawView(state, dt) end
	end
	local sent = target(state, at)

	local hand, twist = sent.Hand + Vector3.new(0, breath, breath * 0.4), sent.Twist
	local loose = state.Loose
	local handRate, twistRate, turnRate = spec.HandRate, spec.TwistRate, spec.TurnRate
	if home then
		handRate *= (home.Body * 1.2 / handRate) ^ loose
		twistRate *= (home.Body / twistRate) ^ loose
		turnRate *= (home.Body * 0.8 / turnRate) ^ loose
	end
	now.Hand, state.HandSpeed = recoilSpring.Settle(now.Hand, state.HandSpeed, hand, handRate, spec.HandDamping, dt)
	now.Twist, state.TwistSpeed =
		recoilSpring.Settle(now.Twist, state.TwistSpeed, twist, twistRate, spec.TwistDamping, dt)
	local share = 1 - math.exp(-turnRate * dt)
	now.Tip = turnToward(now.Tip, sent.Tip.Unit, share)
	now.Face = turnToward(now.Face, sent.Face.Unit, share)
	now.Off = sent.Off + Vector3.new(0, breath * 0.6, 0)
	for _, name in NUMBERS do
		if name ~= "Twist" then now[name] = sent[name] end
	end
	now.Drop = math.max(now.Drop, 0)
end

-- The held frame (torso space): on the right palm at rest on its grip.
function meleeMotion.Held(state: TState): CFrame
	local now = state.Now
	local z = -now.Tip
	local face = now.Face - z * now.Face:Dot(z)
	local x = if face.Magnitude > 1e-3 then face.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(now.Hand - now.Tip * now.Slide, x, z:Cross(x), z)
end

-- The held frame as first person draws it (view space).
function meleeMotion.HeldFirstPerson(state: TState): CFrame
	local pose = meleeMotion.ViewNow(state)
	if pose.IsArm then
		return meleeMotion.Forearm(state)
			* CFrame.new(0, 0, -pose.Reach)
			* CFrame.Angles(math.rad(pose.Bend), 0, 0)
			* CFrame.Angles(0, 0, math.rad(pose.Roll))
			* CFrame.new(0, 0, -pose.Choke)
	end
	return CFrame.new(pose.Palm)
		* CFrame.fromEulerAnglesYXZ(math.rad(pose.Pitch), math.rad(pose.Yaw), 0)
		* CFrame.Angles(0, 0, math.rad(pose.Roll))
		* CFrame.new(0, 0, -pose.Choke)
end

-- Both fists as first person draws them (view space): on the grip, `apart` the left one's rest distance behind the right one,
-- each moved off the shaft by the spec's `Beside` (a long shaft lies ON the hands: a fist closed round it hides it).
function meleeMotion.FirstPersonFists(state: TState, apart: number): (Vector3, Vector3)
	local pose = meleeMotion.ViewNow(state)
	local held = meleeMotion.HeldFirstPerson(state)
	local beside = state.Spec.Beside
	local right = held * Vector3.new(0, 0, pose.Choke)
	local left = held * Vector3.new(0, 0, apart + pose.Choke + (pose.Left or state.Now.Left))
	if not beside then return right, left end
	return right + beside.Right, left + beside.Left
end

-- The torso's frame over the feet's middle at the floor (`hips` studs up), with the swing's twist, lean, tilt and drop.
function meleeMotion.Torso(state: TState, hips: number): CFrame
	local now = state.Now
	return CFrame.new(0, hips - now.Drop, -now.Lunge)
		* CFrame.Angles(0, now.Twist, 0)
		* CFrame.Angles(now.Chest, 0, 0)
		* CFrame.Angles(0, 0, now.Tilt)
		* CFrame.new(0, 1, 0)
end

-- axeMotion.ArmFrame's numbers: a rigid R6 arm turned about its real joint, slid along itself to put its hand end at a point.
local ARM_REACH = math.sqrt(0.5 * 0.5 + 1.5 * 1.5)
local HAND_INSET, SLIDE_OUT, SLIDE_IN = 0.12, 0.9, 0.15

-- The arm part's frame (torso space) closing its hand on `hand`, and how far it had to leave its shoulder (studs) and how
-- far its hand still is from the point (0 when it reaches).
function meleeMotion.ArmFrame(side: number, hand: Vector3): (CFrame, number, number)
	local joint = Vector3.new(side, 0.5, 0)
	local reach = hand - joint
	local distance = reach.Magnitude
	local way = if distance > 1e-3 then reach / distance else -Vector3.yAxis
	local from = Vector3.new(side * 0.5, -1.5, 0).Unit
	local axis = from:Cross(way)
	local turn = CFrame.identity
	if axis.Magnitude > 1e-5 then
		turn = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from:Dot(way), -1, 1)))
	elseif from:Dot(way) < 0 then
		turn = CFrame.fromAxisAngle(Vector3.zAxis, math.pi)
	end
	local asked = distance + HAND_INSET - ARM_REACH
	local slide = math.clamp(asked, -SLIDE_IN, SLIDE_OUT)
	return CFrame.new(joint + way * slide) * turn * CFrame.new(side * 0.5, -0.5, 0), slide, math.abs(asked - slide)
end

return meleeMotion
