-- The Jackhammer's motion: a tool that RUNS while its shots keep coming (a Swing each) and winds down when they stop. Answers
-- what meleeMotion answers (MeleeController draws either).
-- The tool is what moves and the body takes it: its point stands on one place on the floor, each pound punches the chisel
-- out and throws the housing up off it, the fists ride the bar, the arms give and the chest follows late and little. With
-- every pound it sinks deeper and its holder bears down harder, until the break through: the floor lets go, tool and body
-- drop into it and are thrown up. Not running it stands on its point and is leant on; walking, it is hoisted off the floor.
-- Spaces: root space is the holder's feet's (-Z ahead, +Y up); the held frame sits on the right fist, -Z down the tool to
-- the chisel, +Y along the bar to the right (so the left fist is at -APART). View space is the camera's.
local meleeMotion = require(script.Parent.meleeMotion)
local recoilSpring = require(script.Parent.recoilSpring)
local stepSwing = require(script.Parent.stepSwing)

local jackhammerMotion = {}

local settle = recoilSpring.Settle

local Tune = table.freeze({
	-- The model (studs): the bar's middle to the chisel's point drawn in, how far the chisel punches, the bar's middle to a
	-- fist, the bar to the pieces' own origin.
	LONG = 5.1,
	TRAVEL = 0.5,
	HALF_BAR = 0.85,
	ORIGIN = 3.70134,
	-- It runs for this many beats after a shot (and RUNS_LEAST seconds), and winds up and down at these rates (radians a second).
	RUNS_ON = 1.5,
	RUNS_LEAST = 0.3,
	WINDS_UP = 26,
	WINDS_DOWN = 8,
	-- One pound over its beat (shares of it): the chisel is out by OUT, held to HELD, home by HOME; the housing is thrown up by
	-- UP and back down on the chisel by DOWN, falling faster and faster.
	OUT = 0.1,
	HELD = 0.4,
	HOME = 0.8,
	UP = 0.38,
	DOWN = 0.96,
	-- How high it is thrown (studs up its own length), each a little other.
	KICK = 0.17,
	KICK_VIEW = 0.1,
	-- The break through (seconds): the floor lets go and it drops until DROPPED, is thrown to its highest by THROWN and is
	-- back on its point by LANDED.
	DROPPED = 0.045,
	THROWN = 0.13,
	LANDED = 0.3,
	DROP = 0.45,
	THROW = 0.55,
	DROP_VIEW = 0.2,
	THROW_VIEW = 0.4,
	-- Eight pounds between two breaks.
	PER_BREAK = 8,
	-- How deep its point stands (studs under the floor): leant on, running, and by the last pound before a break.
	REST_DEEP = 0.08,
	DEEP = 0.45,
	DEEPEST = 0.95,
	-- The bar's middle over the feet at rest and running, how much it goes down as the point bores in, and how far to
	-- the right of straight ahead the tool points (radians).
	REST_BAR = Vector3.new(0.66, 3.45, -1.6),
	BAR = Vector3.new(0.7, 3.3, -1.78),
	BORES_DOWN = 0.2,
	ASIDE = 0.4,
	-- Walked with: its point this far off the floor, its bar this much higher, and how fast it is there.
	HOIST = 0.85,
	HOIST_BAR = 0.22,
	HOISTS = 11,
	WALKS_AT = 2,
	-- Walked with as it pounds, any way: the legs are the walk's own (no stance under them, the hips square), and the point
	-- drags a little behind where they go, never in under them: this many radians a stud a second to a side, between these.
	WALKS_WHOLE = 9,
	WALK_RATE = 10,
	WALK_TWIST = 0.45,
	DRAGS = 0.014,
	ASIDE_RANGE = NumberRange.new(0.2, 0.62),
	-- Faster than this from one frame to the next is a teleport (studs a second).
	WALK_MOST = 60,
	-- A step's length as the stage and the game walk (radians a stud).
	STEP = 0.55,
	-- How far it bobs with them (studs): it is a weight, carried.
	BOBS = 0.07,
	BREATH = 0.05,
	BREATH_RATE = 0.4,
})

export type TState = {
	Spec: any,
	Clock: number,
	Kind: string?,
	SwingAt: number,
	Beat: number,
	-- Pounds since the last break through, and all of them (each is thrown another way: recoilSpring.Side).
	Pounds: number,
	Count: number,
	BreakAt: number,
	-- 0 leant on, 1 running; 0 on the floor, 1 hoisted; how far it has bored in since the last break (0 to 1).
	Run: number,
	RunSpeed: number,
	Hoist: number,
	Bored: number,
	BoredSpeed: number,
	Walked: number,
	-- How wide it swings with the steps (stepSwing).
	Steps: number,
	-- How they walk now (studs a second, their own right and ahead) and where they were (`Root`: whoever owns the state sets
	-- the holder's feet's frame before each Step).
	Walk: Vector3,
	Root: CFrame?,
	LastAt: Vector3?,
	-- The chisel (0 in, 1 out), and how high the housing is off it now, third person's and first person's.
	Out: number,
	Lift: number,
	LiftView: number,
	-- What the body does of it, on springs of its own.
	Rock: number,
	RockSpeed: number,
	Sink: number,
	SinkSpeed: number,
	Sway: number,
	SwaySpeed: number,
	-- Root space: the bar's middle and the tool's way; view space: the same two, and both shoulders.
	Bar: Vector3,
	Way: Vector3,
	BarView: Vector3,
	WayView: Vector3,
	RightView: Vector3,
	View: { Elbow: Vector3, ElbowLeft: Vector3, Off: Vector3, Push: number },
	Now: any,
	Pieces: { [string]: any },
}

function jackhammerMotion.New(spec: any): TState
	local hold = spec.Hold
	return {
		Spec = spec,
		Clock = 0,
		Kind = nil,
		SwingAt = -math.huge,
		Beat = 0.15,
		Pounds = 0,
		Count = 0,
		BreakAt = -math.huge,
		Run = 0,
		RunSpeed = 0,
		Hoist = 0,
		Bored = 0,
		BoredSpeed = 0,
		Walked = 0,
		Steps = 1,
		Walk = Vector3.zero,
		Root = nil,
		LastAt = nil,
		Out = 0,
		Lift = 0,
		LiftView = 0,
		Rock = 0,
		RockSpeed = 0,
		Sink = 0,
		SinkSpeed = 0,
		Sway = 0,
		SwaySpeed = 0,
		Bar = Vector3.zero,
		Way = -Vector3.yAxis,
		BarView = hold.Grip,
		WayView = -Vector3.zAxis,
		RightView = Vector3.xAxis,
		View = { Elbow = hold.Right, ElbowLeft = hold.Left, Off = hold.Left, Push = 0 },
		Now = {
			Hand = Vector3.zero,
			Off = Vector3.zero,
			Left = 0,
			Twist = 0,
			Chest = 0,
			Tilt = 0,
			Drop = 0,
			Lunge = 0,
			Stride = 0,
		},
		Pieces = { Body = { Frame = CFrame.identity }, Chisel = { Frame = CFrame.identity } },
	}
end

-- A shot: one more pound, the next `interval` seconds off.
function jackhammerMotion.Swing(state: TState, kind: string, interval: number)
	state.Kind = kind
	state.SwingAt = state.Clock
	state.Beat = math.max(interval, 0.05)
	state.Count += 1
	local side = recoilSpring.Side(state.Count)
	if kind == "Break" then
		state.Pounds = 0
		state.BreakAt = state.Clock
		-- Down with the floor first: the throw comes back at them from the tool (Step).
		state.SinkSpeed += 4.5
		state.RockSpeed -= 1.5
		state.SwaySpeed += side * 1.6
		return
	end
	state.Pounds += 1
	state.RockSpeed += 0.55
	state.SinkSpeed -= 0.7
	state.SwaySpeed += side * 0.3
end

function jackhammerMotion.Struck(_state: TState) end

function jackhammerMotion.IsCutting(state: TState): boolean
	return state.Clock - state.SwingAt < state.Beat * Tune.RUNS_ON
end

-- The share of its throw the housing is up, `u` of the way through a beat.
local function bounce(u: number): number
	if u < Tune.UP then
		local left = 1 - u / Tune.UP
		return 1 - left * left
	end
	local fallen = math.min((u - Tune.UP) / (Tune.DOWN - Tune.UP), 1)
	return 1 - fallen * fallen
end

-- The break through's own way, `age` seconds in: -1 dropped into the floor, 1 thrown to its highest.
local function breakThrough(age: number): number
	if age < Tune.DROPPED then return -math.sin(age / Tune.DROPPED * math.pi / 2) end
	if age < Tune.THROWN then
		local left = 1 - (age - Tune.DROPPED) / (Tune.THROWN - Tune.DROPPED)
		return 1 - 2 * left * left
	end
	local fallen = math.min((age - Tune.THROWN) / (Tune.LANDED - Tune.THROWN), 1)
	return 1 - fallen * fallen
end

function jackhammerMotion.Step(state: TState, dt: number, isClose: boolean, speed: number)
	if dt <= 0 then return end
	state.Clock += dt
	local clock = state.Clock
	local age = clock - state.SwingAt
	local isRunning = age < math.max(state.Beat * Tune.RUNS_ON, Tune.RUNS_LEAST)
	state.Run, state.RunSpeed = settle(
		state.Run,
		state.RunSpeed,
		if isRunning then 1 else 0,
		if isRunning then Tune.WINDS_UP else Tune.WINDS_DOWN,
		0.9,
		dt
	)
	local run = math.clamp(state.Run, 0, 1)
	if not isRunning then state.Pounds = 0 end
	local root = state.Root
	local going = Vector3.new(0, 0, -speed)
	-- Some players' frames report no time at all: over none it is not a number, for good.
	-- The frame's own seconds: the root goes on through a blow's stop, which holds `dt` back.
	local frameDt = state.FrameDt or dt
	if root and frameDt > 0 then
		local last = state.LastAt or root.Position
		state.LastAt = root.Position
		going = root:VectorToObjectSpace((root.Position - last) / frameDt) * Vector3.new(1, 0, 1)
		if going.Magnitude > Tune.WALK_MOST then going = Vector3.zero end
	end
	state.Walk = state.Walk:Lerp(going, 1 - math.exp(-Tune.WALK_RATE * dt))
	local pace = state.Walk.Magnitude
	local walk = math.min(pace / Tune.WALKS_WHOLE, 1)
	state.Walked += pace * dt
	local isWalking = pace > Tune.WALKS_AT and not isRunning
	state.Hoist += ((if isWalking then 1 else 0) - state.Hoist) * (1 - math.exp(-Tune.HOISTS * dt))
	local hoist = state.Hoist
	state.Bored, state.BoredSpeed = settle(
		state.Bored,
		state.BoredSpeed,
		if isRunning then math.min(state.Pounds / (Tune.PER_BREAK - 1), 1) else 0,
		16,
		0.8,
		dt
	)
	local bored = state.Bored

	-- The pound: once the shots have stopped it dies where it is, the chisel in.
	local u = age / state.Beat
	state.Out = if u < Tune.OUT
		then u / Tune.OUT
		elseif u < Tune.HELD then 1
		else math.max(1 - (u - Tune.HELD) / (Tune.HOME - Tune.HELD), 0)
	local hop = if u < 1 then bounce(u) * (1 + 0.35 * recoilSpring.Stray(state.Count)) else 0
	local broke = clock - state.BreakAt
	local thrown = if broke < Tune.LANDED then breakThrough(broke) else 0
	-- In the throw it is off the floor: the pound under it is swallowed.
	hop *= 1 - math.abs(thrown)
	state.Lift = hop * Tune.KICK + thrown * (if thrown < 0 then Tune.DROP else Tune.THROW)
	state.LiftView = hop * Tune.KICK_VIEW + thrown * (if thrown < 0 then Tune.DROP_VIEW else Tune.THROW_VIEW)

	-- The body, late and little.
	if broke >= Tune.DROPPED and broke - dt < Tune.DROPPED then
		state.RockSpeed += 7
		state.SinkSpeed -= 7
	end
	state.Rock, state.RockSpeed = settle(state.Rock, state.RockSpeed, 0, 17, 0.6, dt)
	state.Sink, state.SinkSpeed = settle(state.Sink, state.SinkSpeed, 0, 19, 0.6, dt)
	state.Sway, state.SwaySpeed = settle(state.Sway, state.SwaySpeed, 0, 13, 0.5, dt)
	local breath = math.sin(clock * Tune.BREATH_RATE * 2 * math.pi) * Tune.BREATH * (1 - run)
	-- It wanders on its point as they lean into it, slowly and never the same.
	local wander = (math.sin(clock * 3.1) + math.sin(clock * 5.3 + 1) * 0.6) * run
	local step = state.Walked * Tune.STEP
	state.Steps += (stepSwing(pace, state.IsCarried) - state.Steps) * (1 - math.exp(-Tune.WALK_RATE * dt))
	local swung = hoist * state.Steps
	local swing = math.sin(step) * swung
	-- Up and down twice a stride with no corner at the bottom: a bare |cos| kicks there, and that is a shake.
	local bob = math.cos(step) ^ 2 * swung

	local now = state.Now
	now.Chest = -0.13 - (0.14 + 0.1 * bored) * run + 0.05 * hoist + state.Rock * 0.5 + breath * 0.25
	now.Drop = math.max(0.04 + (0.13 + 0.09 * bored) * run * (1 - 0.6 * walk) + state.Sink * 0.5, -0.2)
	-- The left foot ahead: they stand side on to it, the tool past their right hip.
	now.Stride = (-0.16 * (1 - hoist) - 0.22 * run) * (1 - walk)
	now.Twist = -0.48 * (1 - Tune.WALK_TWIST * walk) + 0.025 * wander + 0.05 * swing
	now.Tilt = state.Sway * 0.35 + 0.02 * wander
	now.Lunge = 0.1 * run

	-- Third person: the point on the floor, the bar over it as far off as the tool is long.
	local deep = Tune.REST_DEEP * (1 - run) + (Tune.DEEP + (Tune.DEEPEST - Tune.DEEP) * bored) * run
	local under = -deep * (1 - hoist) + hoist * (Tune.HOIST + Tune.BOBS * bob)
	-- The bar where the body has it, the point as far off as the tool is long: boring in, it bites a little nearer.
	local rest, busy = Tune.REST_BAR, Tune.BAR
	local bar = rest:Lerp(busy, run)
		+ Vector3.new(
			state.Sway * 0.25 + 0.06 * swing,
			breath + hoist * (Tune.HOIST_BAR + Tune.BOBS * bob) - Tune.BORES_DOWN * bored * run,
			state.Rock * -0.3
		)
	local fall = bar.Y - under
	local flat = math.sqrt(math.max(Tune.LONG * Tune.LONG - fall * fall, 0.01))
	local aside = math.clamp(Tune.ASIDE - state.Walk.X * Tune.DRAGS, Tune.ASIDE_RANGE.Min, Tune.ASIDE_RANGE.Max)
		+ 0.02 * wander
	local away = Vector3.new(math.sin(aside) * flat, -fall, -math.cos(aside) * flat).Unit
	state.Way = away
	-- Thrown up more than back: along the tool alone the bar comes home into the chest.
	state.Bar = bar + (Vector3.new(0, 0.62, 0) - away * 0.55) * state.Lift

	if isClose then
		local view = state.Spec.View
		local idle, busyView = view.Rest, view.Run
		local pitch = math.rad(
			idle.Pitch
				+ (busyView.Pitch - idle.Pitch) * run
				- view.Hoist.Pitch * hoist
				+ state.Rock * 14
				- state.LiftView * 24
		)
		local yaw = math.rad(1.1 * wander + 2.4 * swing + state.Sway * 14)
		local roll = math.rad(state.Sway * -22 + 1.2 * swing)
		local frame = CFrame.fromEulerAnglesYXZ(-pitch, yaw, roll)
		local way = frame.LookVector
		state.WayView, state.RightView = way, frame.RightVector
		local fists = idle.Bar:Lerp(busyView.Bar, run)
			+ view.Hoist.Bar * hoist
			+ Vector3.new(
				0.05 * swing + state.Sway * 0.1,
				breath * 0.5 - 0.035 * bob - bored * run * 0.035 - state.Sink * 0.12,
				0
			)
		-- Thrown up as much as back, or the fists go down out of the view with it.
		state.BarView = fists + (frame.UpVector * 0.45 - way * 0.65) * state.LiftView
		-- The arms give: the shoulders take a third of what the fists do.
		local given = (state.BarView - idle.Bar) * 0.35
		local hold = state.Spec.Hold
		local pose = state.View
		pose.Elbow, pose.ElbowLeft = hold.Right + given, hold.Left + given
	end

	now.Hand = jackhammerMotion.Held(state).Position
end

local function heldFrame(bar: Vector3, way: Vector3, right: Vector3, half: number): CFrame
	-- The bar square to the tool, as level as `right` is.
	local along = (right - way * right:Dot(way)).Unit
	return CFrame.fromMatrix(bar + along * half, way:Cross(along), along, -way)
end

-- The held frame (torso space).
function jackhammerMotion.Held(state: TState): CFrame
	return meleeMotion
		.Torso(state :: any, 2)
		:ToObjectSpace(heldFrame(state.Bar, state.Way, Vector3.xAxis, Tune.HALF_BAR))
end

function jackhammerMotion.LeftHand(state: TState): Vector3
	return jackhammerMotion.Held(state) * Vector3.new(0, -2 * Tune.HALF_BAR, 0)
end

-- The held frame (view space).
function jackhammerMotion.HeldFirstPerson(state: TState): CFrame
	return heldFrame(state.BarView, state.WayView, state.RightView, Tune.HALF_BAR * state.Spec.Hold.Scale)
end

function jackhammerMotion.FirstPersonFists(state: TState, _apart: number): (Vector3, Vector3)
	local held = jackhammerMotion.HeldFirstPerson(state)
	return held.Position, held * Vector3.new(0, -2 * Tune.HALF_BAR * state.Spec.Hold.Scale, 0)
end

function jackhammerMotion.ViewNow(state: TState): any
	return state.View
end

-- Where each piece is in the held frame: the body on the fists, the chisel sliding in it.
function jackhammerMotion.Pieces(state: TState): { [string]: any }
	local pieces = state.Pieces
	pieces.Body.Frame = CFrame.new(0, -Tune.HALF_BAR, -Tune.ORIGIN)
	pieces.Chisel.Frame = CFrame.new(0, -Tune.HALF_BAR, Tune.TRAVEL * (1 - state.Out) - Tune.ORIGIN)
	return pieces
end

return table.freeze(jackhammerMotion)
