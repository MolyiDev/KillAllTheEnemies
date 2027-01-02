-- How a drummer's two sticks move (the Drum Sticks): each hand is an arm that lifts and a wrist that cocks, and the wrist is always
-- behind the arm: on the way up the tip trails, over the top it is still going back as the arm already drops, and it whips past the
-- arm in the last frames before the skin (a Moeller stroke). While one hand strikes the other is on its way up, so with the trigger
-- held nothing stops: a stroke is planned from the pose and the speed the hand has, and let go of, it is a spring home.
-- Eight beats of time are a bar, as in music: six strokes by turns, both sticks from over the head on the seventh, and the eighth
-- rests. The same two numbers a hand (Lift, Cock) are laid in the view and on the R6 body. Pure: it owns no instance and makes no
-- table a frame.
--
-- A hand's own space is a right hand's: x out to its side, y up, z back; pitch + up, yaw + IN; degrees in the kind. The left is
-- its mirror. A stick is placed by its palm (-Z to the tip, +Y up), its pieces by their baked frame, as pairMotion's.
local recoilSpring = require(script.Parent.recoilSpring)
local stepSwing = require(script.Parent.stepSwing)

local V = Vector3.new
local settle, rad = recoilSpring.Settle, math.rad
local TAU = 2 * math.pi

local drumMotion = {}

local Tune = table.freeze({
	BEATS = 7,
	-- Seconds from the shot to the tip on the skin: 3 frames, on every beat, so a held roll is even.
	HIT = 0.05,
	-- What stands of a bar, and its count, wait this long for the next beat.
	BAR_KEEP = 2.5,
	-- A hit STOPS the stick, as what it meets stops the Frying Pan: for this long it goes on at STOP_PACE of its speed, pressed a little
	-- into the skin and shivering on it, and is then let go of over LETS seconds. Never frozen, never flung.
	STOP = 0.062,
	SLAM_STOP = 0.12,
	STOP_PACE = 0.1,
	LETS = 0.08,
	SINK_LIFT = 0.035,
	SINK_COCK = 0.03,
	-- The rebound gathers over about this share of the way up.
	GATHER = 0.13,
	-- How much of the way to a drum the hand is already over it at the top of the stroke, and the seconds it takes home from it.
	ABOVE = 0.4,
	HOMEWARD = 0.3,
	-- A planned stroke: the arm comes down in this many seconds at the most, or this share of the time there is; the wrist lets go
	-- for the last share of that.
	DROP = 0.34,
	DROP_SHARE = 0.58,
	WHIP_SHARE = 0.72,
	ARM_POWER = 2.3,
	WRIST_POWER = 3.7,
	-- How far behind the arm the wrist sets off up.
	TRAIL = 0.02,
	-- How much further back the wrist goes than the arm, as the arm already drops.
	COCK_BACK = 0.16,
	-- A press out of rest: the stick jumps up by this and is brought down, all inside HIT.
	FLICK_LIFT = 0.16,
	FLICK_COCK = 0.5,
	-- Let go: the skin's throw (a second), and the spring home.
	THROW_LIFT = 7.5,
	THROW_COCK = 15,
	HOME_RATE = 11.5,
	HOME_DAMPING = 0.74,
	WRIST_HOME_RATE = 14,
	WRIST_HOME_DAMPING = 0.55,
	-- The tip buzzes on the skin.
	BUZZ = 3.4,
	BUZZ_SLAM = 5.5,
	BUZZ_HZ = 14,
	BUZZ_FADE = 0.075,
	-- The twirl after a bar: when, how long, how many turns, how far down the stick it goes round, the left hand's delay.
	TWIRL_AFTER = 0.5,
	TWIRL_SECONDS = 0.74,
	TWIRL_TURNS = 2,
	TWIRL_LATE = 0.04,
	-- A twirl sets off and arrives at these shares of its middle speed, and the hand closes on it: it nods and is still.
	TWIRL_OFF = 0.7,
	TWIRL_IN = 0.8,
	CATCH_SECONDS = 0.16,
	CATCH_DIP = 0.06,
	-- In the breath after the slam: thrown up by the skin, once round and caught.
	BREATH_LATE = 0.03,
	BREATH_SECONDS = 0.5,
	-- Both hands leave for over the head this long before the slam; until then the one that waits does so low.
	OVER_BEFORE = 0.31,
	OVER_RATE = 24,
	-- How much of the aim's own turn the sticks take in the view: a stick is not pointed.
	AIM_SHARE = 0.25,
	TWIRL_LIFT = 0.52,
	TWIRL_COCK = 0.95,
	-- The raise: up with one turn, the sticks clicked together, home.
	RAISE_TURN = 0.4,
	CLICK_FROM = 0.4,
	CLICK_AT = 0.52,
	-- The body.
	TWIST_RATE = 15,
	TWIST_DAMPING = 0.7,
	KNEE_RATE = 19,
	KNEE_DAMPING = 0.5,
	JUMP_SECONDS = 0.24,
	RUN_SPEED = 16,
	RUN_RATE = 8,
	STRIDE = 0.4,
	SHOULDER = V(1.5, 0.5, 0),
	HALF = 0.5,
})
drumMotion.Tune = Tune

-- A stick has just met the drum of `beat`: `hand` is laid on it.
drumMotion.OnStrike = nil :: ((state: any, hand: any, beat: number) -> ())?

-- A number on its way: by a spring home, or along a planned way from At0 (at Speed0) to At1 between From and To.
type TWay = {
	At: number,
	Speed: number,
	Kind: "Spring" | "Up" | "Down" | "Flick" | "Still",
	From: number,
	To: number,
	At0: number,
	Speed0: number,
	At1: number,
	Power: number,
}

export type THand = {
	Side: number,
	Name: string,
	Lift: TWay,
	Cock: TWay,
	-- When the tip meets the skin: promised by a shot, or only expected while the trigger is held.
	HitAt: number,
	IsPromised: boolean,
	-- What it does next: when each part turns down.
	LiftDownAt: number,
	CockDownAt: number,
	StruckAt: number,
	WasSlam: boolean,
	-- Rings lit, and how hard they burn.
	Rings: number,
	Blaze: number,
	Spin: number,
	SpinFrom: number,
	SpinAt: number,
	SpinGoal: number,
	SpinSpeed: number,
	SpinOff: number,
	CaughtAt: number,
	-- When the stop let it go.
	LetAt: number,
	SpinSeconds: number,
	SpinLeft: number,
	SpinLeftSpeed: number,
	Open: number,
	-- How fast the arm goes, a little behind it: what its loop is made of.
	Flow: number,
	-- 0 a wrist's stroke, 1 the overhead blow: which of the view's tables it moves in.
	Over: number,
	OverSpeed: number,
	-- The beat whose drum it is over (0: none, the hold's own way), from when till when it goes there, and how far off its own way that
	-- takes the fist (or the arm) and the stick's turn: as it set out, and now.
	Beat: number,
	MixFrom: number,
	MixTo: number,
	FromFist: Vector3,
	FromTurn: Vector3,
	OffFist: Vector3,
	OffTurn: Vector3,
	-- 1 while it works at a drum, 0 at home.
	FromAt: number,
	OffAt: number,
	Want: Vector2,
	Aim: Vector2,
	AimSpeed: Vector2,
	Palm: CFrame,
	Fist: Vector3,
	Arm: CFrame,
	Pieces: { [string]: { Frame: CFrame, Glow: number?, IsShown: boolean? } },
}

local function newWay(at: number): TWay
	return { At = at, Speed = 0, Kind = "Spring", From = 0, To = 0, At0 = at, Speed0 = 0, At1 = at, Power = 2 }
end

local function newHand(side: number, spec: any): THand
	local pieces = {}
	for name, own in spec.Pieces do
		pieces[name] = { Frame = CFrame.identity, Glow = own.Glow, IsShown = own.Ring == nil }
	end
	return {
		Side = side,
		Name = if side > 0 then "Right" else "Left",
		Lift = newWay(spec.Rest.Lift),
		Cock = newWay(spec.Rest.Cock),
		HitAt = math.huge,
		IsPromised = false,
		LiftDownAt = math.huge,
		CockDownAt = math.huge,
		StruckAt = -math.huge,
		WasSlam = false,
		Rings = 0,
		Blaze = 0,
		Spin = 0,
		SpinFrom = 0,
		SpinAt = math.huge,
		SpinGoal = 0,
		SpinSpeed = 0,
		SpinOff = 0,
		CaughtAt = -math.huge,
		LetAt = -math.huge,
		SpinSeconds = 1,
		SpinLeft = 0,
		SpinLeftSpeed = 0,
		Open = 0,
		Flow = 0,
		Over = 0,
		OverSpeed = 0,
		Beat = 0,
		MixFrom = 0,
		MixTo = 0,
		FromFist = Vector3.zero,
		FromTurn = Vector3.zero,
		OffFist = Vector3.zero,
		OffTurn = Vector3.zero,
		FromAt = 0,
		OffAt = 0,
		Want = Vector2.zero,
		Aim = Vector2.zero,
		AimSpeed = Vector2.zero,
		Palm = CFrame.identity,
		Fist = Vector3.zero,
		Arm = CFrame.identity,
		Pieces = pieces,
	}
end

function drumMotion.New(spec: any): any
	local right, left = newHand(1, spec), newHand(-1, spec)
	local state = {
		Spec = spec,
		Clock = 0,
		Right = right,
		Left = left,
		Hands = { right, left },
		Focus = 0,
		IsHeld = false,
		Look = 0,
		Speed = 0,
		LastShot = -math.huge,
		-- The beat of the bar last struck (0: none), bars whole since the trigger was pressed.
		Beat = 0,
		Bars = 0,
		-- The bar's first beat for this holder, and the seconds between two shots as they fire now.
		First = 1,
		Interval = spec.Interval,
		HasTwirled = true,
		-- The body's own clock: held back with a stick on a skin.
		Pace = 1,
		HasClicked = true,
		SlamAt = -math.huge,
		-- The chest's turn (+ its right side back), its bow (+ ahead) and the knees' give, each with its speed; the jump's height.
		Twist = 0,
		TwistSpeed = 0,
		Bow = 0,
		BowSpeed = 0,
		Knee = 0,
		KneeSpeed = 0,
		Jump = 0,
		-- How far under the view the hands still are (1 at the raise's start), how close the tips are to each other's stick.
		Low = 0,
		LowSpeed = 0,
		Cross = 0,
		CrossSpeed = 0,
		Stride = 0,
		Run = 0,
		Now = {
			Twist = 0,
			Chest = 0,
			Drop = 0,
			Tilt = 0,
			Lunge = 0,
			Stride = 0,
			IsLevel = true,
			Legs = { CFrame.identity, CFrame.identity },
		},
		View = { Elbow = Vector3.zero, ElbowLeft = Vector3.zero },
	}
	drumMotion.Raise(state)
	drumMotion.Lay(state)
	return state
end

function drumMotion.SideOf(count: number): number
	return if count % 2 == 1 then 1 else -1
end

-- Where a stroke of beats 1 to 6 ends.
local ON_SKIN = table.freeze({ Lift = 0, Cock = 0 })

local function blend(a: number, b: number, share: number): number
	return a + (b - a) * share
end

-- `hand`'s stick goes `turns` times round the fingers from `at`. One that is going round already goes on from where it is and as
-- fast as it is, its whole way that many turns: two twirls never meet at a standstill.
local function spin(hand: THand, at: number, seconds: number, turns: number)
	local isGoing = hand.Spin ~= 0
	hand.SpinFrom, hand.SpinGoal = hand.Spin, turns * TAU
	hand.SpinSeconds = if isGoing then seconds * (1 - hand.Spin / hand.SpinGoal) else seconds
	hand.SpinOff = if isGoing then hand.SpinSpeed else Tune.TWIRL_OFF * hand.SpinGoal / seconds
	hand.SpinAt = at
end

function drumMotion.Raise(state: any)
	local now, spec = state.Clock, state.Spec
	state.Low, state.LowSpeed = 1, 0
	state.Cross, state.CrossSpeed = 0, 0
	state.RaisedAt = now
	state.HasClicked = false
	for index, hand in state.Hands do
		hand.Lift.Kind, hand.Cock.Kind = "Spring", "Spring"
		hand.Lift.At, hand.Lift.Speed = spec.Rest.Lift, 0
		hand.Cock.At, hand.Cock.Speed = 0.8, 0
		hand.HitAt, hand.IsPromised = math.huge, false
		spin(hand, now + 0.03 + (index - 1) * 0.05, Tune.RAISE_TURN - 0.05, 1)
	end
end

-- `way` sets off along a plan, from where it is and as fast as it goes.
local function plan(way: TWay, kind: any, from: number, to: number, goal: number, power: number)
	way.Kind, way.From, way.To = kind, from, math.max(to, from + 0.012)
	way.At0, way.Speed0, way.At1, way.Power = way.At, way.Speed, goal, power
end

local function stepWay(way: TWay, clock: number, dt: number, goal: number, rate: number, damping: number)
	local kind = way.Kind
	if kind == "Still" then
		-- Pressed on into what it met, less and less.
		way.At = way.At0 - way.Power * (1 - math.exp(-(clock - way.From) * 28))
		way.Speed = 0
		return
	end
	if kind == "Spring" then
		way.At, way.Speed = settle(way.At, way.Speed, goal, rate, damping, dt)
		return
	end
	local span = way.To - way.From
	local u = math.clamp((clock - way.From) / span, 0, 1)
	local last = way.At
	local way0 = way.At0 + way.Speed0 * span * (u - 2 * u * u + u * u * u)
	local gone = way.At1 - way.At0
	if kind == "Up" then
		-- Gathered off the skin over its first frames, easing over the top.
		local gathered = u * u * (1 + Tune.GATHER) / (u + Tune.GATHER)
		way.At = way0 + gone * (1 - (1 - gathered) ^ way.Power)
	elseif kind == "Down" then
		way.At = way0 + gone * u ^ way.Power
	else
		-- A flick: up first, then down on the skin.
		local up = math.sin(math.pi * math.min(u, 1))
		way.At = way0 + gone * u ^ 3 + way.Power * up * up
	end
	if dt > 0 then way.Speed = (way.At - last) / dt end
end

-- When `hand` strikes next if the trigger stays held: beats on from the last shot, and which beat that is. nil: not held.
local function nextOf(state: any, hand: THand): (number?, number)
	if not state.IsHeld then return nil, 0 end
	local rest = if state.Beat == state.Spec.RestAfter then state.Interval else 0
	local beat = state.Beat
	for ahead = 1, 2 do
		beat = if beat >= Tune.BEATS then state.First else beat + 1
		if beat == Tune.BEATS or drumMotion.SideOf(beat) == hand.Side then
			return state.LastShot + ahead * state.Interval + rest + Tune.HIT, beat
		end
	end
	return nil, 0
end

-- `hand` sets out for the drum of `beat` (0: home), there between `from` and `to`.
local function turnTo(hand: THand, beat: number, from: number, to: number)
	if hand.Beat == beat then return end
	hand.Beat, hand.MixFrom, hand.MixTo = beat, from, math.max(to, from + 0.012)
	hand.FromFist, hand.FromTurn, hand.FromAt = hand.OffFist, hand.OffTurn, hand.OffAt
end

-- The hand goes up, to come down at `hitAt`; `from`: when it leaves (after the stop on the skin).
local function rise(hand: THand, clock: number, from: number, hitAt: number, beat: number)
	local isSlam = beat == Tune.BEATS
	local start = math.max(clock, from)
	local room = hitAt - start
	local drop = math.min(Tune.DROP, room * Tune.DROP_SHARE)
	local top = if isSlam then 1.36 else 1
	hand.HitAt, hand.IsPromised, hand.WasSlam = hitAt, false, isSlam
	hand.LiftDownAt = hitAt - drop
	hand.CockDownAt = hitAt - drop * Tune.WHIP_SHARE
	turnTo(hand, beat, start, hand.LiftDownAt)
	plan(hand.Lift, "Up", start, hand.LiftDownAt, top, 1.55)
	plan(hand.Cock, "Up", start + math.min(Tune.TRAIL, room * 0.15), hand.CockDownAt, top + Tune.COCK_BACK, 1.45)
end

local function letGo(hand: THand, clock: number)
	turnTo(hand, 0, clock, clock + Tune.HOMEWARD)
	hand.HitAt, hand.IsPromised = math.huge, false
	hand.LiftDownAt, hand.CockDownAt = math.huge, math.huge
	hand.Lift.Kind, hand.Cock.Kind = "Spring", "Spring"
end

local function promise(state: any, hand: THand)
	local isSlam = state.Beat == Tune.BEATS
	local clock = state.Clock
	local hitAt = clock + Tune.HIT
	local spec = state.Spec
	local lift, cock = if isSlam then spec.Slam.Lift else 0, if isSlam then spec.Slam.Cock else 0
	-- Coming down already: its last frames are only made to end on time.
	local isComing = hand.Lift.Kind == "Down" and math.abs(hand.HitAt - hitAt) < 0.05
	hand.HitAt, hand.IsPromised, hand.WasSlam = hitAt, true, isSlam
	hand.LiftDownAt, hand.CockDownAt = math.huge, math.huge
	turnTo(hand, state.Beat, clock, hitAt)
	hand.MixTo = math.min(hand.MixTo, hitAt)
	-- A turn under way is closed on the way down.
	if hand.SpinAt < math.huge or hand.Spin ~= 0 then
		local spun = (hand.Spin + math.pi) % TAU - math.pi
		hand.SpinLeft, hand.SpinLeftSpeed = spun, 0
		hand.Spin, hand.SpinAt = 0, math.huge
	end
	if isComing then
		hand.Lift.To, hand.Cock.To = hitAt, hitAt
		hand.Lift.At1, hand.Cock.At1 = lift, cock
		if hand.Cock.Kind ~= "Down" then plan(hand.Cock, "Down", clock, hitAt, cock, 1.6) end
		return
	end
	local isHigh = hand.Cock.At > 0.55
	plan(hand.Lift, "Flick", clock, hitAt, lift, if isHigh then 0 else Tune.FLICK_LIFT)
	plan(hand.Cock, "Flick", clock, hitAt, cock, if isHigh then 0 else Tune.FLICK_COCK)
end

-- The next stroke, `beat` of the bar (nil: the one after the last). Whose it is goes by the beat, not by the shots' count: every bar
-- begins on the right, or the kit would change sides. `first`: the bar's first beat; `interval`: seconds to the next shot.
function drumMotion.Shot(state: any, beat: number?, first: number?, interval: number?)
	local clock = state.Clock
	state.First = first or state.First
	state.Interval = interval or state.Interval
	if not beat and clock - state.LastShot > Tune.BAR_KEEP then state.Beat = 0 end
	if clock - state.LastShot > state.Interval * 2.6 then state.Bars = 0 end
	state.Beat = beat or (if state.Beat >= Tune.BEATS then state.First else math.max(state.Beat + 1, state.First))
	local side = drumMotion.SideOf(state.Beat)
	state.LastShot = clock
	state.HasTwirled = false
	state.HasClicked = true
	if state.Beat == 1 then
		state.Right.Rings, state.Left.Rings = 0, 0
	end
	local isSlam = state.Beat == Tune.BEATS
	if isSlam then
		state.Bars += 1
	end
	for _, hand in state.Hands do
		if isSlam or hand.Side == side then
			promise(state, hand)
		else
			local hitAt, coming = nextOf(state, hand)
			if hitAt and not (hand.Lift.Kind == "Up" and math.abs(hand.HitAt - hitAt) < 0.05) then
				rise(hand, clock, math.max(clock, hand.StruckAt + Tune.STOP), hitAt, coming)
			end
		end
	end
end

-- `way` stops at `at` and is pressed on into it, `sink` at the most.
local function stand(way: TWay, clock: number, at: number, sink: number)
	way.Kind, way.From = "Still", clock
	way.At, way.At0, way.Speed, way.Power = at, at, 0, sink
end

local function strike(state: any, hand: THand)
	local spec = state.Spec
	local clock = state.Clock
	local isSlam = hand.WasSlam
	stand(hand.Lift, clock, if isSlam then spec.Slam.Lift else 0, Tune.SINK_LIFT)
	stand(hand.Cock, clock, if isSlam then spec.Slam.Cock else 0, Tune.SINK_COCK)
	hand.StruckAt = clock
	hand.HitAt, hand.IsPromised = math.huge, false
	hand.Rings = if isSlam then spec.RingCount else math.min(hand.Rings + 1, spec.RingCount)
	hand.Blaze = if isSlam then 1.6 else 1
	local feel = spec.Feel
	if isSlam then
		if hand.Side > 0 then
			state.SlamAt = clock
			-- The bar's twirl is in its breath, or begins there when the trigger is let go: never a second one after it.
			state.HasTwirled = true
			state.Jump = 0
			state.KneeSpeed += feel.SlamKnee
			state.BowSpeed += feel.SlamBow
		end
		return
	end
	state.KneeSpeed += feel.Knee
	state.BowSpeed += feel.Bow
	state.TwistSpeed -= feel.TwistHit * hand.Side
end

-- What a hand on the skin does once the stop is over: up again for its next beat, or thrown and let go.
local function leave(state: any, hand: THand)
	local stop = if hand.WasSlam then Tune.SLAM_STOP else Tune.STOP
	local clock = state.Clock
	if clock - hand.StruckAt < stop then return end
	local hitAt, beat = nextOf(state, hand)
	local late = if hand.Side > 0 then 0 else Tune.BREATH_LATE
	hand.LetAt = clock
	if hitAt and hitAt - clock > 0.1 then
		hand.Lift.Speed, hand.Cock.Speed = 0.6, 1.5
		if hand.WasSlam then spin(hand, clock + late, Tune.BREATH_SECONDS, 1) end
		rise(hand, clock, clock, hitAt, beat)
		return
	end
	if hand.WasSlam then spin(hand, clock + late, Tune.TWIRL_SECONDS, Tune.TWIRL_TURNS) end
	letGo(hand, clock)
	hand.Lift.Speed, hand.Cock.Speed = Tune.THROW_LIFT, Tune.THROW_COCK
end

local function stepSpin(hand: THand, clock: number, dt: number)
	local open = 0
	if clock >= hand.SpinAt then
		local span = hand.SpinSeconds
		local u = (clock - hand.SpinAt) / span
		local way = hand.SpinGoal - hand.SpinFrom
		local arrive = Tune.TWIRL_IN * way / span
		if u >= 1 then
			-- The fingers close on it still turning: it carries a little past and is held.
			hand.Spin, hand.SpinSpeed, hand.SpinAt = 0, 0, math.huge
			hand.SpinLeft, hand.SpinLeftSpeed = 0, arrive
			hand.CaughtAt = clock
		else
			local u2, u3 = u * u, u * u * u
			local last = hand.Spin
			hand.Spin = hand.SpinFrom
				+ way * (3 * u2 - 2 * u3)
				+ span * (hand.SpinOff * (u3 - 2 * u2 + u) + arrive * (u3 - u2))
			if dt > 0 then hand.SpinSpeed = (hand.Spin - last) / dt end
			open = if u < 0.86 then 1 else 0
		end
	end
	hand.Open += (open - hand.Open) * (1 - math.exp(-20 * dt))
	if hand.SpinLeft ~= 0 or hand.SpinLeftSpeed ~= 0 then
		hand.SpinLeft, hand.SpinLeftSpeed = settle(hand.SpinLeft, hand.SpinLeftSpeed, 0, 36, 0.72, dt)
		if math.abs(hand.SpinLeft) < 0.004 and math.abs(hand.SpinLeftSpeed) < 0.1 then
			hand.SpinLeft, hand.SpinLeftSpeed = 0, 0
		end
	end
end

local function stepHand(state: any, hand: THand, dt: number)
	local clock, spec = state.Clock, state.Spec
	local lift, cock = hand.Lift, hand.Cock
	if lift.Kind == "Still" then leave(state, hand) end
	if not hand.IsPromised and hand.HitAt < math.huge then
		-- Expected only: let go of, or no shot came for it, it is a hand on its way home.
		if not state.IsHeld or clock > hand.HitAt - 0.012 then
			-- Let go of in the breath: the turn it is in goes on into the second.
			if state.Beat == Tune.BEATS and hand.SpinAt < math.huge then
				spin(hand, if hand.Spin ~= 0 then clock - dt else hand.SpinAt, Tune.TWIRL_SECONDS, Tune.TWIRL_TURNS)
			end
			letGo(hand, clock)
		end
	end
	if clock >= hand.LiftDownAt then
		local goal = if hand.WasSlam then spec.Slam.Lift else 0
		plan(lift, "Down", clock - dt, hand.HitAt, goal, Tune.ARM_POWER)
		hand.LiftDownAt = math.huge
	end
	if clock >= hand.CockDownAt then
		local goal = if hand.WasSlam then spec.Slam.Cock else 0
		plan(cock, "Down", clock - dt, hand.HitAt, goal, Tune.WRIST_POWER)
		hand.CockDownAt = math.huge
	end
	local restLift, restCock = spec.Rest.Lift, spec.Rest.Cock
	local isTwirling = clock >= hand.SpinAt - 0.06 and clock < hand.SpinAt + hand.SpinSeconds * 0.72
	if isTwirling and state.Low < 0.3 then
		restLift, restCock = Tune.TWIRL_LIFT, Tune.TWIRL_COCK
	elseif isTwirling then
		restCock = 0.8
	end
	-- Let go of by the stop, a spring home takes up its speed over LETS.
	local let = math.clamp((clock - hand.LetAt) / Tune.LETS, 0, 1)
	local eased = dt * (Tune.STOP_PACE + (1 - Tune.STOP_PACE) * let * let)
	stepWay(lift, clock, if lift.Kind == "Spring" then eased else dt, restLift, Tune.HOME_RATE, Tune.HOME_DAMPING)
	stepWay(
		cock,
		clock,
		if cock.Kind == "Spring" then eased else dt,
		restCock,
		Tune.WRIST_HOME_RATE,
		Tune.WRIST_HOME_DAMPING
	)
	if hand.IsPromised and clock >= hand.HitAt - 1e-4 then strike(state, hand) end
	stepSpin(hand, clock, dt)
	local isOver = hand.WasSlam and hand.HitAt < math.huge and hand.HitAt - clock < Tune.OVER_BEFORE
	if lift.Kind ~= "Still" then
		hand.Over, hand.OverSpeed = settle(hand.Over, hand.OverSpeed, if isOver then 1 else 0, Tune.OVER_RATE, 0.92, dt)
	end
	hand.Flow += (lift.Speed - hand.Flow) * (1 - math.exp(
		-16 * (if lift.Kind == "Still" then dt * Tune.STOP_PACE else dt)
	))
	hand.Blaze *= math.exp(-(if hand.WasSlam then 3.2 else 7) * dt)
	hand.Aim, hand.AimSpeed = settle(hand.Aim, hand.AimSpeed, hand.Want, 20, 0.85, dt)
end

-- `keys` ({ At, Value }, by At) at `at`, rounded through each key (Catmull-Rom).
local function along(keys: any, at: number): any
	local count = #keys
	if at <= keys[1][1] then return keys[1][2] end
	if at >= keys[count][1] then return keys[count][2] end
	local index = 1
	while keys[index + 1][1] < at do
		index += 1
	end
	local a, b = keys[index], keys[index + 1]
	local before, after = keys[index - 1] or a, keys[index + 2] or b
	local span = b[1] - a[1]
	local u = (at - a[1]) / span
	local slopeA = (b[2] - before[2]) * (span / (b[1] - before[1]))
	local slopeB = (after[2] - a[2]) * (span / (after[1] - a[1]))
	local u2, u3 = u * u, u * u * u
	return a[2] * (2 * u3 - 3 * u2 + 1) + slopeA * (u3 - 2 * u2 + u) + b[2] * (3 * u2 - 2 * u3) + slopeB * (u3 - u2)
end
drumMotion.Along = along

local function buzzOf(state: any, hand: THand): number
	-- From the frame it lands: the shiver is what the stop is seen by.
	local age = state.Clock - hand.StruckAt
	if age <= 0 or age > 0.4 then return 0 end
	local size = if hand.WasSlam then Tune.BUZZ_SLAM else Tune.BUZZ
	return size * math.exp(-age / Tune.BUZZ_FADE) * math.sin(TAU * Tune.BUZZ_HZ * age)
end

-- The stick in `fist`'s frame (the fist's own place and the forearm's way): turned in its plane by `pitch` and `yawIn`, and whirled
-- round the fingers in front of the fist, about a point down the stick while it goes round.
local function stickOf(state: any, hand: THand, at: CFrame, pitch: number, yawIn: number, scale: number): CFrame
	local side = hand.Side
	local whirl = hand.Spin + hand.SpinLeft
	local palm = at
	if whirl ~= 0 then
		palm *= CFrame.Angles(0, 0, -whirl * side)
	end
	palm *= CFrame.fromEulerAnglesYXZ(rad(pitch), rad(yawIn) * side, 0)
	local down = hand.Open * state.Spec.TwirlSlide * scale
	if down > 0.001 then
		palm *= CFrame.new(0, 0, down)
	end
	return palm
end

-- Held on what it met: nothing of it is laid again till the stop is over.
local function isStopped(state: any, hand: THand): boolean
	return hand.Lift.Kind == "Still" and state.Clock > hand.StruckAt
end

-- How far off its own way the hand is for its drum: `fist` and `turn` are the drum's less what the hold has it do on the skin.
local function mixOff(state: any, hand: THand, fist: Vector3, turn: Vector3)
	local u = math.clamp((state.Clock - hand.MixFrom) / (hand.MixTo - hand.MixFrom), 0, 1)
	u = u * u * (3 - 2 * u)
	hand.OffFist, hand.OffTurn = hand.FromFist:Lerp(fist, u), hand.FromTurn:Lerp(turn, u)
	hand.OffAt = blend(hand.FromAt, if hand.Beat > 0 then 1 else 0, u)
end

-- That much of it is taken at `at` (a lift or a cock): all on the skin, none at the top (but ABOVE of what is across).
local function shareAt(at: number): number
	local u = math.clamp(at / 0.95, 0, 1)
	return 1 - u * u * (3 - 2 * u)
end

local function acrossAt(at: number): number
	return blend(Tune.ABOVE, 1, shareAt(at))
end

-- The hand gives under a twirl it has just caught (0 to 1 and back).
local function caughtOf(state: any, hand: THand): number
	local age = (state.Clock - hand.CaughtAt) / Tune.CATCH_SECONDS
	return if age < 1 then math.sin(math.pi * math.sqrt(math.max(age, 0))) else 0
end

local function layView(state: any)
	local spec = state.Spec
	local hold = spec.Hold
	local run, stride, focus = state.Run, state.Stride, state.Focus
	for _, hand in state.Hands do
		local side = hand.Side
		local lift, cock = hand.Lift.At, hand.Cock.At
		local over = hand.Over
		local fist = along(hold.Fists, lift)
		if over > 0.001 then fist = fist:Lerp(along(hold.OverFists, lift), over) end
		local offTurn = Vector3.zero
		if hand.Beat > 0 or hand.OffFist ~= Vector3.zero then
			local want, wantTurn = Vector3.zero, Vector3.zero
			local drum = spec.Kit[hand.Beat]
			if drum then
				local onSkin = if hand.Beat == Tune.BEATS then spec.Slam else ON_SKIN
				local own = along(hold.Fists, onSkin.Lift):Lerp(along(hold.OverFists, onSkin.Lift), over)
				local ownTurn = V(
					blend(along(hold.Pitch, onSkin.Cock), along(hold.OverPitch, onSkin.Cock), over),
					blend(along(hold.Yaw, onSkin.Cock), along(hold.OverYaw, onSkin.Cock), over),
					blend(along(hold.Forearm, onSkin.Lift), along(hold.OverForearm, onSkin.Lift), over)
				)
				local ahead = (CFrame.Angles(rad(drum.Forearm), 0, 0) * CFrame.fromEulerAnglesYXZ(
					rad(drum.Pitch - drum.Forearm),
					rad(drum.Yaw),
					0
				)).LookVector
				local tip = V(math.abs(drum.Tip.X), drum.Tip.Y, drum.Tip.Z)
				want = tip - ahead * (spec.Grip.X * hold.Scale) - own
				wantTurn = V(drum.Pitch, drum.Yaw, drum.Forearm) - ownTurn
			end
			mixOff(state, hand, want, wantTurn)
			local low, across = shareAt(lift), acrossAt(lift)
			fist += hand.OffFist * V(across, low, across)
			local turned = shareAt(cock)
			offTurn = hand.OffTurn * V(turned, turned, low)
		end
		-- Out as it goes up and in as it comes down: a loop, never one line there and back.
		local loop = math.clamp(hand.Flow * 0.04, -0.22, 0.16) * (0.6 + 0.4 * over)
		fist += V(loop, 0, if loop < 0 then loop * 0.9 else loop * 0.5)
		local breath = state.Clock * 1.7 + (if side > 0 then 0 else 1.1)
		fist += V(math.sin(breath * 0.63) * 0.005, math.sin(breath) * 0.009, 0)
		local beat = math.sin(stride + (if side > 0 then 0 else math.pi))
		fist += V(0, math.abs(beat) * 0.02 - 0.01, beat * 0.05) * run
		fist += hold.TwirlMove * hand.Open
		fist += V(0, -Tune.CATCH_DIP * caughtOf(state, hand), 0)
		fist += hold.LowMove * state.Low + hold.CrossMove * state.Cross
		fist += hold.FocusMove * focus
		-- The chest carries both: the side that strikes comes ahead with it.
		local twist = state.Twist
		fist += V(0, -state.Bow * 0.012 - state.Knee * 0.1, twist * side * 0.008)
		local x = fist.X * side + twist * 0.004
		local forearm = along(hold.Forearm, lift)
		if over > 0.001 then
			forearm += (along(hold.OverForearm, lift) - forearm) * over
		end
		forearm += offTurn.Z
		local frame = CFrame.new(x, fist.Y, fist.Z) * CFrame.Angles(rad(forearm), 0, 0)
		local pitch, yaw = along(hold.Pitch, cock), along(hold.Yaw, cock)
		if over > 0.001 then
			pitch += (along(hold.OverPitch, cock) - pitch) * over
			yaw += (along(hold.OverYaw, cock) - yaw) * over
		end
		pitch += offTurn.X
		yaw += offTurn.Y
		pitch += buzzOf(state, hand) + hold.CrossTurn.X * state.Cross + beat * 1.5 * run + math.deg(hand.Aim.Y) * Tune.AIM_SHARE
		yaw += hold.CrossTurn.Y * state.Cross - math.deg(hand.Aim.X) * Tune.AIM_SHARE + focus
		hand.Palm = stickOf(state, hand, frame, pitch - forearm, yaw, hold.Scale)
		-- Across the arm the stick goes through the fist; as it comes in line with it, it leaves the fist's front, its butt no further in than the hand.
		local inLine = math.clamp(math.cos(rad(pitch - forearm)), 0, 1) ^ 3
		hand.Fist = frame * (hold.FistAt * V(side, 1, 1) + V(0, -hold.Under * inLine, hold.Behind * inLine))
		-- The butt lies whole inside the arm there.
		if hand.OffAt > 0 then
			hand.Fist += frame.UpVector * (0.05 * hand.OffAt * inLine)
		end
		-- At a drum the whole arm points at it, not the stick alone.
		local reach = hold.Elbow
		if hand.OffAt > 0 then
			reach += V(math.tan(rad(yaw)) * reach.Z * hand.OffAt * shareAt(lift) * 0.9, 0, 0)
		end
		-- The right click draws the hand in, not the shoulder.
		local from = frame * (reach * V(side, 1, 1)) - hold.FocusMove * V(side, 1, 1) * focus
		if side > 0 then
			state.View.Elbow = from
		else
			state.View.ElbowLeft = from
		end
	end
end

local function layBody(state: any)
	local spec = state.Spec
	local body = spec.Body
	local run, stride = state.Run, state.Stride
	local now = state.Now
	local jump = state.Jump
	now.Twist = -rad(state.Twist * body.Twist)
	now.Chest = -rad(body.Lean + state.Bow * body.Bow)
	now.Drop = body.Drop + state.Knee * body.Knee - jump
	now.Lunge = 0
	-- The feet stay where they stand; in the air they come up after the body, a little apart.
	for index, hand in state.Hands do
		local side = hand.Side
		now.Legs[index] = CFrame.new(body.Feet.X * side, 1 + jump * 0.92, body.Feet.Z * side * (1 + jump * 0.5))
			* CFrame.Angles(rad(body.Split * side * (1 + jump)), 0, rad(body.Splay * side))
	end
	for _, hand in state.Hands do
		local side = hand.Side
		local lift, cock = hand.Lift.At, hand.Cock.At
		local offArm, offTurn = Vector3.zero, Vector3.zero
		if hand.Beat > 0 or hand.OffFist ~= Vector3.zero then
			local want, wantTurn = Vector3.zero, Vector3.zero
			local drum = spec.Kit[hand.Beat]
			if drum then
				local onSkin = if hand.Beat == Tune.BEATS then spec.Slam else ON_SKIN
				want = drum.Body[1]
					- V(along(body.Arm, onSkin.Lift), along(body.Out, onSkin.Lift) + state.Twist * body.Twist * side, 0)
				wantTurn = drum.Body[2] - V(along(body.Pitch, onSkin.Cock), along(body.Yaw, onSkin.Cock), 0)
			end
			mixOff(state, hand, want, wantTurn)
			offArm, offTurn = hand.OffFist * V(shareAt(lift), acrossAt(lift), 0), hand.OffTurn * shareAt(cock)
		end
		local beat = math.sin(stride + (if side > 0 then 0 else math.pi))
		local reach = offArm.X
			+ along(body.Arm, lift)
			+ math.deg(state.Look) * body.Look
			+ beat * 4 * run
			- 26 * state.Low
			- 7 * caughtOf(state, hand)
		local open = offArm.Y + along(body.Out, lift) + math.clamp(hand.Flow * 1.6, -7, 7) - body.CrossIn * state.Cross
		-- The chest's bow and turn are the body's; the arms ride it.
		local way = CFrame.Angles(0, -rad(open) * side, 0) * CFrame.Angles(rad(reach), 0, 0)
		local shoulder = Tune.SHOULDER * V(side, 1, 1)
		local ahead = way.LookVector
		hand.Arm = CFrame.fromMatrix(shoulder + ahead * Tune.HALF, way.RightVector, -ahead, -way.UpVector)
			* CFrame.Angles(0, rad(body.ArmRoll) * side, 0)
		local pitch = offTurn.X + along(body.Pitch, cock) + buzzOf(state, hand) * 0.8 + body.CrossTurn * state.Cross
		local inLine = math.clamp(math.cos(rad(pitch)), 0, 1) ^ 3
		local at = (way + shoulder + ahead * (body.At + body.Behind * inLine))
			* CFrame.new(body.Off * V(side, 1, 1) * (1 - inLine))
		hand.Palm = stickOf(state, hand, at, pitch, offTurn.Y + along(body.Yaw, cock) + 22 * state.Cross, 1)
	end
end

local function layPieces(state: any, hand: THand)
	local spec = state.Spec
	local isSlammed = state.Beat == Tune.BEATS
	local kept = state.Clock - state.LastShot < Tune.BAR_KEEP
	for name, own in spec.Pieces do
		local told = hand.Pieces[name]
		if not own.Ring then
			told.Glow = own.Glow + hand.Blaze * spec.BodyBlaze
			continue
		end
		local isLit = own.Ring <= hand.Rings and kept
		-- The bar's end: all of them blaze, and go out from the butt to the tip.
		if isSlammed and state.Clock - state.SlamAt > 0.34 + own.Ring * 0.07 then isLit = false end
		told.IsShown = isLit
		if isLit then
			local fresh = if own.Ring == hand.Rings or isSlammed then hand.Blaze else hand.Blaze * 0.35
			told.Glow = own.Glow + fresh * spec.RingBlaze
		end
	end
end

local function stepRaise(state: any, dt: number)
	local clock = state.Clock
	local raised = clock - state.RaisedAt
	state.Low, state.LowSpeed = settle(state.Low, state.LowSpeed, 0, 13, 0.8, dt)
	if not state.HasClicked and raised >= Tune.CLICK_FROM then
		local u = math.clamp((raised - Tune.CLICK_FROM) / (Tune.CLICK_AT - Tune.CLICK_FROM), 0, 1)
		local last = state.Cross
		-- Drawn a little apart, then together.
		state.Cross = -0.35 * math.sin(math.pi * math.min(u * 1.6, 1)) + u ^ 3
		state.CrossSpeed = (state.Cross - last) / math.max(dt, 1e-3)
		if u >= 1 then
			state.HasClicked = true
			state.ClickedAt = clock
			state.CrossSpeed = -11
			state.Right.Blaze, state.Left.Blaze = 0.8, 0.8
		end
		return
	end
	state.Cross, state.CrossSpeed = settle(state.Cross, state.CrossSpeed, 0, 15, 0.62, dt)
end

local function stepBody(state: any, dt: number)
	local right, left = state.Right, state.Left
	local spec = state.Spec
	local rest = spec.Rest.Lift
	-- The side whose arm is up is drawn back with it.
	local twist = (math.min(right.Lift.At, 1) - math.min(left.Lift.At, 1)) * spec.Feel.Twist
	state.Twist, state.TwistSpeed =
		settle(state.Twist, state.TwistSpeed, twist, Tune.TWIST_RATE, Tune.TWIST_DAMPING, dt)
	local up = (right.Lift.At + left.Lift.At) / 2 - rest
	state.Bow, state.BowSpeed = settle(state.Bow, state.BowSpeed, -up * spec.Feel.Back, 14, 0.6, dt)
	state.Knee, state.KneeSpeed = settle(state.Knee, state.KneeSpeed, 0, Tune.KNEE_RATE, Tune.KNEE_DAMPING, dt)
	-- The jump lands with the sticks.
	local landsIn = if right.WasSlam then right.HitAt - state.Clock else math.huge
	if landsIn > 0 and landsIn < Tune.JUMP_SECONDS then
		local u = landsIn / Tune.JUMP_SECONDS
		state.Jump = spec.Feel.Jump * 4 * u * (1 - u)
	else
		state.Jump *= math.exp(-40 * dt)
	end
end

-- Both hands where they are, before any frame: a body is drawn the moment it holds them.
function drumMotion.Lay(state: any)
	layBody(state)
	layView(state)
end

function drumMotion.Step(state: any, dt: number, isClose: boolean)
	state.Clock += dt
	local clock = state.Clock
	local run = math.clamp(state.Speed / Tune.RUN_SPEED, 0, 1) * stepSwing(state.Speed, state.IsCarried)
	state.Run += (run - state.Run) * (1 - math.exp(-Tune.RUN_RATE * dt))
	state.Stride += state.Speed * Tune.STRIDE * dt
	-- Let go after a whole bar: both sticks round the fingers.
	if not state.HasTwirled and not state.IsHeld and clock - state.LastShot > Tune.TWIRL_AFTER then
		state.HasTwirled = true
		if state.Bars > 0 then
			spin(state.Right, clock, Tune.TWIRL_SECONDS, Tune.TWIRL_TURNS)
			spin(state.Left, clock + Tune.TWIRL_LATE, Tune.TWIRL_SECONDS, Tune.TWIRL_TURNS)
		end
	end
	stepRaise(state, dt)
	for _, hand in state.Hands do
		stepHand(state, hand, dt)
	end
	-- A stick on a skin holds the whole body on it.
	local isHeld = isStopped(state, state.Right) or isStopped(state, state.Left)
	state.Pace = if isHeld then Tune.STOP_PACE else state.Pace + (1 - state.Pace) * (1 - math.exp(-22 * dt))
	stepBody(state, dt * state.Pace)
	if isClose then
		layView(state)
	else
		layBody(state)
	end
	local onStrike = drumMotion.OnStrike
	for _, hand in state.Hands do
		layPieces(state, hand)
		if onStrike and hand.StruckAt == clock and hand.Lift.Kind == "Still" then onStrike(state, hand, state.Beat) end
	end
end

return drumMotion
