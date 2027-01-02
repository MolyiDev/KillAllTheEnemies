-- The Giant Hands' holder (GiantHandsController plays it): the heart of The Core floats in the middle and an arm stands free on
-- either side of it. Each of the holder's hands is the giant's on that side: the right one works as the right one comes up
-- (TPlan.Hands[1].Side), the left one as the left, both for a Clap; the other goes the other way for it. The heart leans to the
-- hand that works and throws its stones out on that side.
--
-- In third person the whole body is giantHandsBody's. Here are first person's two fists, what each lower block does of its own,
-- and the heart (giantHandsKeys.Mirror), told for the hand that strikes and the one that does not and handed to the arms by the
-- plan's side. A move is keyed on its own clock, so a blow is on its second whatever came before; where a channel was at the
-- press, and how fast, is let go of on a spring (`Over`), so a held trigger is one figure.
-- Pure: it owns no instance, so the game's body, the viewmodel and a film pose the same numbers.
--
-- Spaces: torso space (-Z ahead, +X right, +Y up, its middle 0) at an avatar's size, and the view's. The left arm is told as a
-- right one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local Keys: any = require(script.Parent.giantHandsKeys.Mirror)
local giantHandsBody = require(script.Parent.giantHandsBody)
local giantHandsPose = require(script.Parent.giantHandsPose)
local springStep = require(script.Parent.springStep)
local stepSwing = require(script.Parent.stepSwing)

local giantHandsMotion = {}

local V = Vector3.new
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local curve = giantHandsPose.Curve

local Tune = table.freeze({
	-- How fast what is left over from before a press is let go of (radians a second).
	LETS_GO = 30,
	-- Where the heart floats, and its spring: softer than the hands, so it lags, bobs and leans.
	HEART = V(0, 3.35, 0.8),
	HEART_RATE = 17,
	-- How much of the body's bowing, turning and sinking it goes along with: it hangs over the feet, not on the back.
	HEART_GOES = 0.15,
	HEART_DAMPING = 0.55,
	HEART_BOB = 0.09,
	HEART_BOB_RATE = 0.45,
	HEART_LEAN = 0.045,
	HEART_LEAN_MOST = 0.3,
	-- Its stones: once round in so many seconds, quicker with the charge; how far they stand from shut (0) to rest (1) with no
	-- charge and with a whole one, and past rest as it bursts.
	TURN_SECONDS = 9,
	TURN_CHARGED = 3.4,
	STONES_LOOSE = 1.2,
	STONES_CLOSE = 0.55,
	STONES_BURST = 3.4,
	-- The next one is the Clap: as Charge comes past this they snap shut, this fast (giantHandsFx's pulse and the sound go by the
	-- same crossing), and stay so until the two palms throw them open.
	FULL = 0.9,
	STONES_SNAP = 34,
	STONES_CLENCH = 1,
	STONES_RATE = 20,
	STONES_DAMPING = 0.5,
	STONE_DRIFT = 0.12,
	-- A beat throws them out by so much.
	STONE_BEAT = 0.55,
	-- How far out the stones on the working hand's side go, for a whole `Side`.
	STONES_SIDE = 3,
	-- The whole charge is in this long after the press that fills it: in the quiet after its palm has landed.
	FILLS_AT = 0.6,
	-- First person at rest: a breath (seconds).
	BREATH = 3.4,
	-- On the move: dragged after the body (degrees a stud a second), no more than MOST; one roll to two strides.
	DRAG = 0.34,
	DRAG_MOST = 11,
	DRAG_RATE = 9,
	ROLL = 0.2,
	ROLL_LIFT = 2.4,
	-- First person: where the heart is, how far it goes for each stud it goes on the body, and how much of the drag is shown.
	VIEW_HEART = V(0, -1.12, -2.5),
	VIEW_SHARE = 0.12,
	-- Where the two arms meet for the Clap: before the heart, over the shoulder from behind (studs off where its holder stands upright), and in the view.
	MEET = V(0, 2.7, -2.9),
	VIEW_MEET = V(0, -0.5, -2.35),
	VIEW_LIFE = 0.011,
})
giantHandsMotion.Tune = Tune

-- How first person draws it (ViewmodelController's THoldShape over its Swing).
giantHandsMotion.Hold = table.freeze({
	Scale = 0.36,
	Grip = V(0.95, -1.12, -1.95),
	Right = V(1.05, -1.95, 0.5),
	Left = V(-1.05, -1.95, 0.5),
	LeftRoll = 0,
	Fist = 0.3,
	-- What the stone arm is sized by (giantHandsStone).
	Arm = 1.77,
	Stand = 0,
})

-- The model's frame (ahead -X, up +Y) in the heart's (ahead -Z).
local AXES = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)
giantHandsMotion.AXES = AXES

-- An arm's channels: the fist in the view, `X` out to its own side, and what its lower block, which nothing holds to it, does of
-- its own in both views (giantHandsStone.TThrow): thrown ahead of it and under it, turned about itself, and to the other one.
local ARM = table.freeze({ "X", "Y", "Z", "Reach", "Push", "Turn", "Meet" })
-- The heart's: how far it goes to the working hand, up and back (studs; `Seen`: on top of it in the view), how far its stones are
-- thrown out (`Burst`, under 0 clenched) and on that hand's side alone (`Side`).
local HEART = table.freeze({ "HeartX", "HeartY", "HeartZ", "SeenX", "SeenY", "Burst", "Side" })
-- Told for a right hand that strikes, and the other way about for a left one.
local SIDED = table.freeze({ HeartX = true, SeenX = true, Side = true })

-- The heart's stones as the model has them (Assets/models/GunSources/GiantHands/heart.json, its frame: ahead -X, up +Y): each
-- one's way out, how far its pivot stands at rest and shut, and how it is turned shut (degrees).
type TStone = { Way: Vector3, Rest: number, Shut: number, Axis: Vector3, Turned: number }
local STONES: { TStone } = table.freeze({
	{ Way = V(-0.633, -0.5, -0.591), Rest = 1.040, Shut = 0.840, Axis = V(-0.471, -0.561, 0.681), Turned = 15.4 },
	{ Way = V(-0.439, -0.56, 0.703), Rest = 1.016, Shut = 0.840, Axis = V(0.674, 0.586, -0.449), Turned = 15.8 },
	{ Way = V(0.861, -0.5, 0.09), Rest = 1.048, Shut = 0.840, Axis = V(0.632, -0.66, 0.405), Turned = 17.0 },
	{ Way = V(-0.914, 0.4, -0.064), Rest = 1.088, Shut = 0.840, Axis = V(0.2, -0.693, -0.693), Turned = 21.1 },
	{ Way = V(0.322, 0.44, 0.838), Rest = 1.072, Shut = 0.840, Axis = V(-0.682, 0.456, 0.572), Turned = 19.0 },
	{ Way = V(0.574, 0.36, -0.735), Rest = 1.096, Shut = 0.840, Axis = V(-0.547, -0.729, -0.412), Turned = 20.6 },
})

-- ================================================================ State

type TChannels = { [string]: number }
-- giantHandsStone.TThrow's.
type TThrow = { Reach: number, Push: number, Turn: number, Meet: number }
type TPart = { Now: TChannels, Speed: TChannels, Over: TChannels, OverSpeed: TChannels }

-- What BodyPoseController.AddSwing is told (its TSwingMore at the end).
type TPosed = {
	Twist: number,
	Chest: number,
	Drop: number,
	Tilt: number,
	Lunge: number,
	Stride: number,
	Sway: number,
	Legs: { CFrame }?,
	Head: CFrame?,
}

export type TState = {
	Clock: number,
	-- Third person's.
	Holder: giantHandsBody.TBody,
	Move: any,
	Kind: GiantHandsCore.TKind?,
	-- Which hand works: 1 the right, -1 the left, 0 both.
	Strike: number,
	ThrownAt: number,
	-- Each channel now, its speed, and what is left over from before the press (and how fast that goes).
	Right: TPart,
	Left: TPart,
	Torso: TPart,
	-- 0 to 1: how much of the next Clap is in, as it is drawn and as the last shot left it.
	Charge: number,
	WantCharge: number,
	-- Its stones are held shut for the Clap.
	IsShut: boolean,
	-- What of its rest life is drawn, how much it walks, its roll with its steps and how wide that is (stepSwing).
	Life: number,
	Walk: number,
	Roll: number,
	Steps: number,
	-- What is dragged after the body.
	Drag: Vector3,
	DragSpeed: Vector3,
	-- The heart's middle on its spring (over the feet: the torso's space were it upright; then the view's), the turn of its stones and how far out they are.
	Heart: Vector3,
	HeartSpeed: Vector3,
	View: Vector3,
	ViewSpeed: Vector3,
	Turn: number,
	Stones: number,
	StonesSpeed: number,
	Beat: number,
	-- What BodyPoseController is given.
	Body: TPosed,
}

local random = Random.new()

-- ================================================================ What is drawn

-- -1 to 1, two waves that never come round together.
local function drift(t: number, rate: number, from: number): number
	return (sin(t * rate + from) + 0.6 * sin(t * rate * 1.618 + from * 2.3)) / 1.6
end

local function breathAt(t: number): number
	local phase = t * 2 * pi / Tune.BREATH + 0.5 * sin(t * 0.37)
	return sin(phase + 0.35 * sin(phase))
end

-- Right and left arm frames (torso space, an avatar's size).
function giantHandsMotion.Arms(state: TState): (CFrame, CFrame)
	return state.Holder.Right, state.Holder.Left
end

-- The left hand's rest life runs this far off the right's (radians).
local LATE = 4.3

-- First person: each fist in the view.
local function fistOf(state: TState, part: TPart, side: number): Vector3
	local now, drag, t = part.Now, state.Drag, state.Clock
	local still = state.Life * (1 - state.Walk)
	local late = if side > 0 then 0 else LATE
	local breath = breathAt(t - 0.3 - 0.02 * late)
	return V(now.X * side, now.Y, now.Z)
		+ V(0.6 * drag.X, 0.8 * drag.Y, 0.35 * drag.Z) * Tune.VIEW_LIFE
		+ V(0.03 * drift(t, 0.71, 5 + late), 0.03 * breath + 0.025 * drift(t, 0.93, 2 + late), 0) * still
end

function giantHandsMotion.ViewRight(state: TState): Vector3
	return fistOf(state, state.Right, 1)
end

function giantHandsMotion.ViewLeft(state: TState): Vector3
	return fistOf(state, state.Left, -1)
end

-- First person: where each arm comes from.
function giantHandsMotion.ViewShoulders(): (Vector3, Vector3)
	local right = giantHandsMotion.Hold.Right
	return right, V(-right.X, right.Y, right.Z)
end

local function writeThrow(into: TThrow, now: TChannels)
	into.Reach, into.Push, into.Turn, into.Meet = now.Reach, now.Push, now.Turn, math.clamp(now.Meet, 0, 1)
end

-- How each lower block is thrown off its arm, into `right` and `left`.
function giantHandsMotion.Throws(state: TState, right: TThrow, left: TThrow)
	writeThrow(right, state.Right.Now)
	writeThrow(left, state.Left.Now)
end

-- Where a `share` of what the body does has the torso, from where it stands upright (BodyPoseController's order, about the hips).
local function bodyAt(body: TPosed, share: number): CFrame
	return CFrame.new(body.Sway * share, -body.Drop * share - 1, -body.Lunge * share)
		* CFrame.Angles(0, body.Twist * share, 0)
		* CFrame.Angles(body.Chest * share, 0, 0)
		* CFrame.Angles(0, 0, body.Tilt * share)
		* CFrame.new(0, 1, 0)
end

-- The heart at `middle` going at `speed`, leaning into its motion.
local function floating(state: TState, middle: Vector3, speed: Vector3, share: number): CFrame
	local t = state.Clock
	local most = Tune.HEART_LEAN_MOST
	local bob = Tune.HEART_BOB * sin(t * Tune.HEART_BOB_RATE * 2 * pi) * share
	local pitch = math.clamp(speed.Z * Tune.HEART_LEAN, -most, most) + 0.06 * sin(t * 1.3)
	local roll = math.clamp(-speed.X * Tune.HEART_LEAN, -most, most) + 0.06 * sin(t * 0.9 + 1)
	return CFrame.new(middle + V(0, bob, 0)) * CFrame.Angles(pitch, 0, roll)
end

-- The heart's middle and lean: in torso space, and in the view.
function giantHandsMotion.Heart(state: TState): CFrame
	return bodyAt(state.Body, 1):ToObjectSpace(floating(state, state.Heart, state.HeartSpeed, 1))
end

function giantHandsMotion.ViewHeart(state: TState): CFrame
	return floating(state, state.View, state.ViewSpeed, giantHandsMotion.Hold.Scale)
end

-- The turn of the whole heart, crystals and stones: they stay in their own bearings (the stones fit between the crystals).
function giantHandsMotion.Round(state: TState): CFrame
	local t = state.Clock
	return CFrame.Angles(0.2 * sin(t * 0.31), state.Turn, 0.2 * cos(t * 0.27))
end

-- Stone number `index`'s pivot off the heart's middle (the model's frame, turned with Round).
function giantHandsMotion.Stone(state: TState, index: number): CFrame
	local stone = STONES[index]
	local t = state.Clock
	local thump = (1 - state.Beat) * (1 - state.Beat)
	local out = state.Stones + Tune.STONE_DRIFT * drift(t, 1.1 + 0.13 * index, index * 1.7) + Tune.STONE_BEAT * thump
	local side = state.Torso.Now.Side
	if side ~= 0 and not state.IsShut then
		-- Those that stand on the working hand's side.
		local faces = (giantHandsMotion.Round(state) * AXES * stone.Way).X * math.sign(side)
		out += math.abs(side) * Tune.STONES_SIDE * math.max(faces, 0)
	end
	out = math.max(out, 0)
	local far = stone.Shut + (stone.Rest - stone.Shut) * out
	-- Past rest it is loose, and tumbles.
	local tumble = 0.16 * math.max(out - 1.6, 0)
	return CFrame.new(stone.Way * far)
		* CFrame.fromAxisAngle(stone.Axis, rad(stone.Turned) * math.max(1 - out, 0))
		* CFrame.Angles(tumble * sin(index * 2.1), tumble * cos(index * 1.3), tumble * sin(index * 3.7))
end

-- ================================================================ Time

local NOTHING: TChannels = table.freeze({})

local function newPart(names: { string }, rest: TChannels): TPart
	local part = { Now = {}, Speed = {}, Over = {}, OverSpeed = {} }
	for _, name in names do
		part.Now[name], part.Speed[name], part.Over[name], part.OverSpeed[name] = rest[name] or 0, 0, 0, 0
	end
	return part
end

function giantHandsMotion.New(): TState
	-- Two holders side by side are never in step.
	local clock = random:NextNumber(0, 300)
	return {
		Clock = clock,
		Holder = giantHandsBody.New(clock),
		Move = nil,
		Kind = nil,
		Strike = 0,
		ThrownAt = -math.huge,
		Right = newPart(ARM, Keys.Rest),
		Left = newPart(ARM, Keys.Rest),
		Torso = newPart(HEART, NOTHING),
		Charge = 0,
		WantCharge = 0,
		IsShut = false,
		Life = 1,
		Walk = 0,
		Roll = 0,
		Steps = 1,
		Drag = Vector3.zero,
		DragSpeed = Vector3.zero,
		Heart = Tune.HEART,
		HeartSpeed = Vector3.zero,
		View = Tune.VIEW_HEART,
		ViewSpeed = Vector3.zero,
		Turn = random:NextNumber(0, 2 * pi),
		Stones = Tune.STONES_LOOSE,
		StonesSpeed = 0,
		Beat = 1,
		Body = { Twist = 0, Chest = 0, Drop = 0, Tilt = 0, Lunge = 0, Stride = 0, Sway = 0 },
	}
end

-- What `part` is at and how fast it goes, kept as it changes to `channels`.
local function keep(part: TPart, names: { string }, channels: any, rest: TChannels, side: number)
	for _, name in names do
		local channel = channels[name]
		local from = (if channel then channel[1][2] else rest[name] or 0) * (if SIDED[name] then side else 1)
		part.Over[name] = part.Now[name] - from
		part.OverSpeed[name] = part.Speed[name]
	end
end

-- A shot of `kind` by the giant's hand of side `side` (1 right, -1 left) leaves the holder's hands now; `charge`: how much of
-- the next Clap is in with it.
function giantHandsMotion.Cast(state: TState, kind: GiantHandsCore.TKind, side: number, charge: number)
	local move = Keys[kind]
	local sided = if side < 0 then -1 else 1
	state.Move, state.Kind = move, kind
	state.Strike = if kind == "Clap" then 0 else sided
	state.ThrownAt = state.Clock
	state.WantCharge = charge
	if kind ~= "Clap" then state.IsShut = false end
	local works, rests = move.Strike, move.Other or move.Strike
	-- After a Clap the same side goes next (GiantHandsCore.Of), after any other the other one: the body gathers under it.
	giantHandsBody.Cast(state.Holder, kind, if kind == "Clap" then -sided else sided)
	keep(state.Right, ARM, if sided > 0 then works else rests, Keys.Rest, 1)
	keep(state.Left, ARM, if sided > 0 then rests else works, Keys.Rest, 1)
	keep(state.Torso, HEART, move.Body, NOTHING, sided)
end

local function stepPart(
	part: TPart,
	names: { string },
	channels: any,
	rest: TChannels,
	side: number,
	since: number,
	dt: number
)
	local omega = Tune.LETS_GO
	local decay = math.exp(-omega * dt)
	local now, speed, over, overSpeed = part.Now, part.Speed, part.Over, part.OverSpeed
	for _, name in names do
		-- A spring that never goes past, exactly.
		local left, leftSpeed = over[name], overSpeed[name]
		local carried = (leftSpeed + omega * left) * dt
		over[name] = (left + carried) * decay
		overSpeed[name] = (leftSpeed - omega * carried) * decay
		local channel = if channels then channels[name] else nil
		local value = (if channel then curve(channel, since) else rest[name] or 0) * (if SIDED[name] then side else 1)
			+ over[name]
		speed[name] = (value - now[name]) / dt
		now[name] = value
	end
end

-- What a blow leaves in the hand that struck: it stands on it and shivers (Keys.Shiver: by move, { at, degrees, hz, fade }).
-- On what is drawn alone: the speed the next press takes over is the hand's.
local function shiver(state: TState, part: TPart, since: number)
	local ring = Keys.Shiver[state.Kind :: string]
	local age = if ring then since - ring[1] else 0
	if age <= 0 or age > 0.4 then return end
	part.Now.Y += ring[2] * 0.006 * math.exp(-age / ring[4]) * sin(2 * pi * ring[3] * age)
end

-- `velocity`: its holder's, as the body faces; `turn`: radians a second, + left; `isCarried`: it rides or flies; `beat`: the
-- heart's, 0 as it thumps to 1.
function giantHandsMotion.Step(
	state: TState,
	dt: number,
	velocity: Vector3,
	turn: number,
	isCarried: boolean,
	beat: number
)
	if dt <= 0 then return end
	state.Clock += dt
	local t = state.Clock
	local since = t - state.ThrownAt
	local move = state.Move
	local strike = if state.Strike < 0 then -1 else 1
	local works = if move then move.Strike else nil
	local rests = if move then move.Other or works else nil
	stepPart(state.Right, ARM, if strike > 0 then works else rests, Keys.Rest, 1, since, dt)
	stepPart(state.Left, ARM, if strike > 0 then rests else works, Keys.Rest, 1, since, dt)
	stepPart(state.Torso, HEART, if move then move.Body else nil, NOTHING, strike, since, dt)
	if move then
		if state.Strike >= 0 then shiver(state, state.Right, since) end
		if state.Strike <= 0 then shiver(state, state.Left, since) end
	end
	local now = state.Torso.Now

	-- What it does of itself comes back in as a move ends, and is never wholly gone.
	local wantLife = if since > 0.95 then 1 else 0.25
	state.Life += (wantLife - state.Life) * (1 - math.exp(-5 * dt))
	local flat = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local eased = 1 - math.exp(-9 * dt)
	state.Walk += (math.clamp((flat - 2) / 12, 0, 1) - state.Walk) * eased
	state.Roll += flat * Tune.ROLL * dt
	state.Steps += (stepSwing(flat, isCarried) - state.Steps) * eased
	local isFilling = state.WantCharge >= 1 and since < Tune.FILLS_AT
	if not isFilling then
		local before = state.Charge
		state.Charge += (state.WantCharge - before) * (1 - math.exp(-9 * dt))
		if before < Tune.FULL and state.Charge >= Tune.FULL then
			state.IsShut = true
			state.StonesSpeed = -Tune.STONES_SNAP
		end
	end

	local pull = V(-velocity.X + turn * 4, -velocity.Y, -velocity.Z) * Tune.DRAG
	if pull.Magnitude > Tune.DRAG_MOST then pull = pull.Unit * Tune.DRAG_MOST end
	state.Drag, state.DragSpeed = springStep(state.Drag, state.DragSpeed, pull, Tune.DRAG_RATE, 0.7, dt)

	local holder, body = state.Holder, state.Body
	local roll = sin(state.Roll) * Tune.ROLL_LIFT * state.Walk * state.Steps
	giantHandsBody.Step(holder, dt, state.Walk, state.Drag, roll)
	-- The torso as the pose is told it (BodyPoseController.AddSwing): the hips it stands on, and its turns in that order.
	local torso = holder.Torso
	local hips = torso * Vector3.new(0, -1, 0)
	body.Chest, body.Twist, body.Tilt = torso:ToEulerAnglesYXZ()
	body.Sway, body.Drop, body.Lunge = hips.X, 2 - hips.Y, -hips.Z
	body.Legs, body.Head = holder.Legs, holder.Head

	-- The heart on its spring, sent to the hand that works.
	local damping, rate = Tune.HEART_DAMPING, Tune.HEART_RATE
	local drag = state.Drag * 0.02
	local sent = V(now.HeartX, now.HeartY, now.HeartZ)
	local goal = bodyAt(body, Tune.HEART_GOES) * (Tune.HEART + sent) + drag
	state.Heart, state.HeartSpeed = springStep(state.Heart, state.HeartSpeed, goal, rate, damping, dt)
	local viewGoal = Tune.VIEW_HEART + sent * Tune.VIEW_SHARE + V(now.SeenX, now.SeenY, 0) + drag * 0.5
	state.View, state.ViewSpeed = springStep(state.View, state.ViewSpeed, viewGoal, rate, damping, dt)

	local charge, burst = state.Charge, now.Burst
	local round = Tune.TURN_SECONDS + (Tune.TURN_CHARGED - Tune.TURN_SECONDS) * charge
	state.Turn = (state.Turn + 2 * pi / round * (1 + 2.5 * math.max(burst, 0)) * dt) % (2 * pi)
	local stones = Tune.STONES_LOOSE
		+ (Tune.STONES_CLOSE - Tune.STONES_LOOSE) * charge
		+ burst * (if burst > 0 then Tune.STONES_BURST else Tune.STONES_CLENCH)
	if burst > 0.5 then state.IsShut = false end
	if state.IsShut then stones = 0 end
	state.Stones, state.StonesSpeed =
		springStep(state.Stones, state.StonesSpeed, stones, Tune.STONES_RATE, Tune.STONES_DAMPING, dt)
	state.Beat = beat
end

return giantHandsMotion
