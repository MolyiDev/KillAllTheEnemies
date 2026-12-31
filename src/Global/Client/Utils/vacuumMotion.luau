-- The Vacuum in the hands, in code: a machine that RUNS while its trigger is held (a Swing "Suck" every tick keeps it on) and
-- blasts when it is full (a Swing "Blast"). It answers the calls meleeMotion answers (meleeKinds' motions). Everything is a
-- spring something pushes, so one thing runs into the next: the pull tugs the tool ahead and its holder leans back against
-- it, its mouth swings to what it eats, each body swallowed kicks it back into the hands and bulges the bag a moment
-- later, the Blast throws tool and holder back and leaves the bag flapping. Pure: it owns no instance.
--
-- Spaces are meleeMotion's. The held frame is on the right palm: the fan's axis is a stud over it, the mouth four ahead.
local meleeMotion = require(script.Parent.meleeMotion)
local recoilSpring = require(script.Parent.recoilSpring)

local vacuumMotion = {}

local V = Vector3.new

local Tune = table.freeze({
	-- It runs this many ticks past the last one heard: a late one does not make it stutter.
	TICKS = 2.4,
	-- How quickly the pull comes on, goes, and is cut off by a Blast (a second).
	STARTS = 11,
	STOPS = 4.5,
	CUTS = 26,
	-- The fan: turns a second at rest and running, and how fast it gets there.
	FAN_IDLE = 0.12,
	FAN_RUN = 7.5,
	FAN_UP = 6,
	FAN_DOWN = 1.6,
	-- The Blast: when it lands after its press, and when the pull may come back after that.
	BLAST_AT = 0.2,
	BLAST_REST = 0.4,
	-- A second Blast asked for this soon is the same one (the news of the empty bag is on its way).
	BLAST_AGAIN = 0.7,
	-- Bodies that fill the bag, and how long one takes from its death to the mouth when nobody saw it go down.
	TANK = 20,
	SWALLOW_AFTER = 0.36,
	-- A gulp is at the mouth now and in the bag this much later.
	GULP_TRAVEL = 0.09,
	-- The tool's springs: its place (studs) and its turn (radians).
	PLACE_RATE = 17,
	PLACE_DAMPING = 0.5,
	TURN_RATE = 15,
	TURN_DAMPING = 0.5,
	-- The pull's tug: ahead and a little down.
	TUG = V(0, -0.04, -0.14),
	START_PUSH = V(0, 0.6, -4),
	START_TURN = V(-1.6, 0, 0.8),
	-- Turned to what it eats: most, radians; and how fast it looks round for it.
	TOWARD = 0.24,
	TOWARD_RATE = 5,
	-- A gulp's kick (studs a second, radians a second), halved by one GULP_AGAIN ago.
	GULP_PUSH = V(0, 0.7, 4.4),
	GULP_TURN = V(1.5, 0, 0.9),
	GULP_AGAIN = 0.2,
	-- A blow of more shares than this is a Blast's: the shot after it is there before it lands, so its kind does not say.
	BLAST_OVER = 8,
	-- As it lands everything holds for a blink (seconds, and the share of its pace it keeps).
	BLAST_STOP = 0.07,
	BLAST_PACE = 0.12,
	BLAST_PUSH = V(0.4, 3.6, 3.5),
	BLAST_TURN = V(6.5, -1.4, 1.6),
	-- Hauled into the belly for the Blast.
	GATHER = V(0.05, -0.06, 0.08),
	GATHER_TURN = V(-0.1, 0.06, 0),
	-- The engine's shaking, pulling (studs, radians).
	SHAKE = 0.022,
	SHAKE_TURN = 0.012,
	-- How much of its holder's look up or down the body's tool follows.
	LOOK = 0.7,
	-- A walk (studs a second) has the legs to itself: stride, step and sink fade out with it.
	WALK = 8,
	WALK_RATE = 9,
	BREATH = 0.04,
	BREATH_RATE = 0.4,
	-- The bag, against its full size (across, up, along): empty and full, and its springs.
	EMPTY = V(0.72, 0.72, 0.24),
	FLAT = 0.13,
	BAG_RATE = 24,
	BAG_DAMPING = 0.24,
	BULGE = V(3.4, 3.4, 4.6),
	BAG_TURN_RATE = 15,
	BAG_TURN_DAMPING = 0.2,
	-- The body's springs.
	BODY_RATE = 9,
	BODY_DAMPING = 0.62,
})
vacuumMotion.Tune = Tune

-- Between the two grips, from the right palm: what the tool turns about.
local MIDDLE = V(0, -0.15, -0.66)
local LEFT_GRIP = V(0, -0.3, -1.32)

export type TState = {
	Spec: any,
	Clock: number,
	Now: any,
	HeardAt: number,
	Interval: number,
	BlastFrom: number,
	HasBlasted: boolean,
	WasRunning: boolean,
	Power: number,
	Fan: number,
	FanSpeed: number,
	Fill: number,
	FillTold: number,
	Due: { number },
	Bulges: { number },
	GulpedAt: number,
	Place: Vector3,
	PlaceSpeed: Vector3,
	Turn: Vector3,
	TurnSpeed: Vector3,
	-- Which way it is eating (radians, + left) and how much of a mouthful is near (0 to 1), as last told, and eased.
	Side: number,
	SideTold: number,
	Load: number,
	LoadTold: number,
	Bag: Vector3,
	BagSpeed: Vector3,
	BagTurn: Vector3,
	BagTurnSpeed: Vector3,
	-- Lean (chest, + back), step (lunge, + ahead) and sink of the body.
	Body: Vector3,
	BodySpeed: Vector3,
	Shake: Vector3,
	Look: number,
	-- How much of a walk its holder is at (0 to 1).
	Walk: number,
	View: any,
}

local function bagAt(fill: number): Vector3
	local share = math.clamp(fill / Tune.TANK, 0, 1) ^ 0.8
	return Tune.EMPTY:Lerp(Vector3.one, share)
end

function vacuumMotion.New(spec: any): TState
	local now = table.clone(spec.Rest)
	return {
		Spec = spec,
		Clock = 0,
		Now = now,
		HeardAt = -math.huge,
		Interval = 0.12,
		BlastFrom = -math.huge,
		HasBlasted = true,
		WasRunning = false,
		Power = 0,
		Fan = 0,
		FanSpeed = Tune.FAN_IDLE,
		Fill = 0,
		FillTold = 0,
		Due = {},
		Bulges = {},
		GulpedAt = -math.huge,
		Place = Vector3.zero,
		PlaceSpeed = Vector3.zero,
		Turn = Vector3.zero,
		TurnSpeed = Vector3.zero,
		Side = 0,
		SideTold = 0,
		Load = 0,
		LoadTold = 0,
		Bag = Tune.EMPTY,
		BagSpeed = Vector3.zero,
		BagTurn = Vector3.zero,
		BagTurnSpeed = Vector3.zero,
		Body = Vector3.zero,
		BodySpeed = Vector3.zero,
		Shake = Vector3.zero,
		Look = 0,
		Walk = 0,
		View = { Elbow = spec.Hold.Right, ElbowLeft = spec.Hold.Left, Off = Vector3.zero, Push = 0 },
	}
end

function vacuumMotion.Swing(state: TState, kind: string, interval: number)
	state.Interval = interval
	if kind ~= "Blast" then
		state.HeardAt = state.Clock
		return
	end
	if state.Clock - state.BlastFrom < Tune.BLAST_AGAIN then return end
	state.BlastFrom, state.HasBlasted = state.Clock, false
end

-- Seconds since the last Blast was pressed (its landing is Tune.BLAST_AT of them); huge before the first.
function vacuumMotion.BlastAge(state: TState): number
	return state.Clock - state.BlastFrom
end

-- Whether it is drawing in now: shots keep coming and no Blast is on.
function vacuumMotion.IsRunning(state: TState): boolean
	return state.Clock - state.HeardAt <= state.Interval * Tune.TICKS
		and vacuumMotion.BlastAge(state) >= Tune.BLAST_AT + Tune.BLAST_REST
end

-- The rule's news: how full the bag is. What it grew by is on its way to the mouth.
function vacuumMotion.Told(state: TState, fill: number)
	for _ = 1, math.min(fill - state.FillTold, Tune.TANK) do
		table.insert(state.Due, state.Clock + Tune.SWALLOW_AFTER)
	end
	state.FillTold = fill
	if fill == 0 and state.HasBlasted and vacuumMotion.BlastAge(state) > Tune.BLAST_AGAIN then state.Fill = 0 end
end

-- What it eats is `side` radians to the left of ahead, `load` (0 to 1) of a mouthful near. The effects say it each frame.
function vacuumMotion.Toward(state: TState, side: number, load: number)
	state.SideTold = math.clamp(side, -1, 1)
	state.LoadTold = math.clamp(load, 0, 1)
end

-- A body goes down the mouth now (the effects saw it, or its time has come).
function vacuumMotion.Gulp(state: TState)
	table.remove(state.Due, 1)
	table.insert(state.Bulges, state.Clock + Tune.GULP_TRAVEL)
	local fresh = math.clamp((state.Clock - state.GulpedAt) / Tune.GULP_AGAIN, 0.4, 1)
	state.GulpedAt = state.Clock
	local side = if #state.Bulges % 2 == 0 then 1 else -1
	state.PlaceSpeed += Tune.GULP_PUSH * fresh
	state.TurnSpeed += Tune.GULP_TURN * V(1, 1, side) * fresh
	state.BodySpeed += V(0.5, 0, 0.6) * fresh
end

-- meleeMotion's: it has no one blow to be told of.
function vacuumMotion.Struck(_state: TState) end

function vacuumMotion.IsCutting(state: TState): boolean
	return state.Power > 0.3
end

local function blast(state: TState)
	state.HasBlasted = true
	state.PlaceSpeed = Tune.BLAST_PUSH
	state.TurnSpeed = Tune.BLAST_TURN
	state.BodySpeed = V(3.2, -13, 5)
	state.Fill = 0
	table.clear(state.Due)
	table.clear(state.Bulges)
	state.BagSpeed = V(-3, -3, -26)
	state.BagTurnSpeed = V(-7, 9, 0)
end

local function stepBag(state: TState, dt: number, isGathering: boolean)
	local clock = state.Clock
	local bulges = state.Bulges
	while bulges[1] and bulges[1] <= clock do
		table.remove(bulges, 1)
		state.Fill = math.min(state.Fill + 1, Tune.TANK)
		-- Fuller, there is less room to give: the bulge is wider and shorter.
		state.BagSpeed += Tune.BULGE * (1.1 - 0.45 * state.Fill / Tune.TANK)
		state.BagTurnSpeed += V(1.3, if #bulges % 2 == 0 then 1.1 else -1.1, 0)
	end
	local want = bagAt(state.Fill)
	local isFull = state.Fill >= Tune.TANK
	if isGathering then
		want = V(1.08, 1.08, 1.12)
	elseif isFull then
		want *= 1 + 0.05 * math.sin(clock * 21)
	elseif state.Power > 0.01 then
		-- Air going through it.
		want *= 1 + state.Power * 0.012 * math.sin(clock * 47)
	end
	state.Bag, state.BagSpeed =
		recoilSpring.Settle(state.Bag, state.BagSpeed, want, Tune.BAG_RATE, Tune.BAG_DAMPING, dt)
	if state.Bag.Z < Tune.FLAT then
		state.Bag = V(state.Bag.X, state.Bag.Y, Tune.FLAT)
		state.BagSpeed = V(state.BagSpeed.X, state.BagSpeed.Y, math.abs(state.BagSpeed.Z) * 0.45)
	end
	-- The tool's own jolts throw it about on its clamp.
	local sway = V(state.PlaceSpeed.Y * 0.9 + state.TurnSpeed.X * 0.5, -state.TurnSpeed.Y * 0.8, 0) * dt * 3
	state.BagTurn, state.BagTurnSpeed = recoilSpring.Settle(
		state.BagTurn,
		state.BagTurnSpeed + sway,
		Vector3.zero,
		Tune.BAG_TURN_RATE,
		Tune.BAG_TURN_DAMPING,
		dt
	)
end

local function ease(from: number, to: number, rate: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-rate * dt))
end

-- `look`: how far up its holder looks (radians): the body's tool follows most of the way (the view turns first person's).
function vacuumMotion.Step(state: TState, dt: number, _isClose: boolean, speed: number?, _turn: number?, look: number?)
	state.Look = math.clamp(look or 0, -0.9, 0.9) * Tune.LOOK
	state.Walk = ease(state.Walk, math.min(math.abs(speed or 0) / Tune.WALK, 1), Tune.WALK_RATE, dt)
	local pressed = vacuumMotion.BlastAge(state)
	if state.HasBlasted and pressed < Tune.BLAST_AT + Tune.BLAST_STOP * Tune.BLAST_PACE then
		dt *= Tune.BLAST_PACE
	end
	state.Clock += dt
	local clock = state.Clock
	local age = vacuumMotion.BlastAge(state)
	local isGathering = age < Tune.BLAST_AT
	if not isGathering and not state.HasBlasted then blast(state) end
	local isRunning = vacuumMotion.IsRunning(state)
	-- Catching, it lurches ahead out of the hands.
	if isRunning and not state.WasRunning then
		state.PlaceSpeed += Tune.START_PUSH
		state.TurnSpeed += Tune.START_TURN
	end
	state.WasRunning = isRunning
	state.Power = ease(
		state.Power,
		if isRunning then 1 else 0,
		if isGathering then Tune.CUTS elseif isRunning then Tune.STARTS else Tune.STOPS,
		dt
	)
	local power = state.Power
	state.FanSpeed = ease(
		state.FanSpeed,
		if isRunning then Tune.FAN_RUN * (1 - 0.25 * state.Load) else Tune.FAN_IDLE,
		if isRunning then Tune.FAN_UP else Tune.FAN_DOWN,
		dt
	)
	state.Fan = (state.Fan + state.FanSpeed * math.pi * 2 * dt) % (math.pi * 2)
	while state.Due[1] and state.Due[1] <= clock do
		vacuumMotion.Gulp(state)
	end
	stepBag(state, dt, isGathering)

	state.Side = ease(state.Side, if isRunning then state.SideTold else 0, Tune.TOWARD_RATE, dt)
	state.Load = ease(state.Load, if isRunning then state.LoadTold else 0, 8, dt)
	-- It wanders while it pulls, as a hose does: never the same twice (three rates that do not meet).
	local wander = V(math.sin(clock * 2.9) * 0.03, math.sin(clock * 1.9) * 0.05 + math.sin(clock * 4.7) * 0.02, 0)
		* power
	local toward = V(0, math.clamp(state.Side * 0.6, -Tune.TOWARD, Tune.TOWARD), -state.Side * 0.12) * power
	local place, turn = Tune.TUG * power * (0.75 + 0.5 * state.Load), wander + toward
	if isGathering then
		local u = age / Tune.BLAST_AT
		place, turn = Tune.GATHER * u * (2 - u), Tune.GATHER_TURN
	end
	state.Place, state.PlaceSpeed =
		recoilSpring.Settle(state.Place, state.PlaceSpeed, place, Tune.PLACE_RATE, Tune.PLACE_DAMPING, dt)
	state.Turn, state.TurnSpeed =
		recoilSpring.Settle(state.Turn, state.TurnSpeed, turn, Tune.TURN_RATE, Tune.TURN_DAMPING, dt)
	local shaking = power * (0.7 + 0.6 * state.Load) + (if isGathering then age / Tune.BLAST_AT * 1.8 else 0)
	if state.Fill >= Tune.TANK then
		shaking += 0.5
	end
	state.Shake = V(math.sin(clock * 83), math.sin(clock * 97 + 1), math.sin(clock * 71 + 2)) * shaking

	-- The body: leaning back against the pull, sunk on its legs, the step the Blast throws it back.
	local lean = if isGathering then V(-0.14, 0.14, 0.22) else V(0.07, 0.12, 0.16) * power
	state.Body, state.BodySpeed =
		recoilSpring.Settle(state.Body, state.BodySpeed, lean, Tune.BODY_RATE, Tune.BODY_DAMPING, dt)
	local rest, now, body = state.Spec.Rest, state.Now, state.Body
	local breath = math.sin(clock * Tune.BREATH_RATE * math.pi * 2)
	now.Twist = rest.Twist + state.Turn.Y * 0.55
	now.Chest = rest.Chest + body.X + breath * 0.006
	now.Tilt = rest.Tilt + state.Turn.Z * 0.35
	-- What is only how it is held, which the legs do not turn with.
	now.Stance = rest.Twist
	local still = 1 - state.Walk
	now.Lunge = (rest.Lunge + body.Y) * still
	now.Drop = math.max(rest.Drop + body.Z, 0) * still
	-- Thrown back, the rear leg goes out to catch it.
	now.Stride = (rest.Stride + math.clamp(-body.Y, -0.2, 0.9) * 0.45 - body.X * 0.3) * still
	local held = vacuumMotion.Held(state)
	now.Hand = held.Position

	local view, hold = state.View, state.Spec.Hold
	local follow = state.Place * hold.Scale * V(0.5, 0.35, 0.3)
	view.Elbow, view.ElbowLeft = hold.Right + follow, hold.Left + follow
	view.Push = body.Y * 0.35
end

-- The held frame about the grips, off `palm` (where the right one rests), the springs' place and turn times `share`.
local function carried(state: TState, palm: CFrame, scale: number, share: number, look: number): CFrame
	local breath = math.sin(state.Clock * Tune.BREATH_RATE * math.pi * 2) * Tune.BREATH
	local shake = state.Shake
	local place = (state.Place + shake * Tune.SHAKE) * share + V(0, breath, 0)
	-- Thrown at the eye it goes half as far.
	if scale < 1 and place.Z > 0 then
		place *= V(1, 1, 0.5)
	end
	local turn = state.Turn * share + V(shake.Y, shake.Z, shake.X) * Tune.SHAKE_TURN + V(breath * 0.25, 0, 0)
	return palm
		* CFrame.new((MIDDLE + place) * scale)
		* CFrame.fromEulerAnglesYXZ(turn.X + look, turn.Y, turn.Z)
		* CFrame.new(-MIDDLE * scale)
end

-- The held frame (torso space). The tool is laid down the aim over the feet and the torso turned under it, so it points
-- where its holder does however they stand.
function vacuumMotion.Held(state: TState): CFrame
	local now = state.Now
	local stand = CFrame.new(0, -now.Drop, -now.Lunge) * state.Spec.Carry
	return meleeMotion.Torso(state :: any, 2):Inverse() * carried(state, stand, 1, 1, state.Look)
end

function vacuumMotion.HeldFirstPerson(state: TState): CFrame
	local spec = state.Spec
	return carried(state, spec.CarryView, spec.Hold.Scale, spec.ViewShare, 0)
end

-- Both fists on their grips (view space), `apart` the left one's place along the tool.
function vacuumMotion.FirstPersonFists(state: TState, apart: number): (Vector3, Vector3)
	local held = vacuumMotion.HeldFirstPerson(state)
	return held.Position, held * V(0, LEFT_GRIP.Y * state.Spec.Hold.Scale, apart)
end

function vacuumMotion.LeftHand(state: TState): Vector3
	return vacuumMotion.Held(state) * LEFT_GRIP
end

function vacuumMotion.ViewNow(state: TState): any
	return state.View
end

return table.freeze(vacuumMotion)
