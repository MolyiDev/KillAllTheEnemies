-- The Eye Book's motion in code, sampled each frame (Animations.md 15: every path blends, nothing snaps): the book
-- floating open in front of the body and to the right, its pages up and tipped a little toward the eyes, over the
-- right palm; its leaves turning without end (a stream of them always mid-air), riffling at each shot and racing as
-- the hole's cube fills over it; shut a moment after the last cast (a breath in, then a clap swallowing the cube, the
-- book falling onto its back over the palm) and thrown open by the next; the left hand out beside the book weaving
-- while it fires, each shot a push on its spring, raised toward the cube once it is full, and thrusting it away on the
-- big throw. Every hand rides a spring
-- toward where it is sent, fast out and slower back (the first-person rule: recoveries slower than strikes), with a
-- slow sway of its own, so nothing jumps: a sweep a shot at three shots a second pumped the arm and read as robotic
-- (2026-11-30).
-- Nothing may pass through the book: the leaves sweep a half cylinder LEAF_REACH round the hinge, so the cube hangs
-- over it and the left hand works beside it, never over the pages (it went into them, 2026-11-30).
-- First person sees the same pose pushed away from the eye (FirstPerson): the hinge FIRST_PERSON_REACH times as far,
-- and everything held to the book (the palm, the hands, the cube) moved with it at its own size (Drawn), so the book
-- reads at a held weapon's size (Viewmodel.md section 4: on screen while |y / depth| < 0.70 at FOV 70) and the hand
-- under it stays under it (pushed out too, the palm fell off the bottom of the screen). Pure: it owns no instance, so
-- the game's body, the viewmodel and a preview pose the same numbers.
--
-- Spaces: everything is relative to the torso's CFrame (the aim's yaw, -Z ahead). The book's own space has its spine's
-- hinge on the Y axis through the origin, a closed book's free edge to -X (so an open book's pages face -X) and the
-- eye's cover on -Z (Assets/models/GunSources/EyeBook/make_book.py). Arm turns are each shoulder's, from hanging.
local eyeBookMotion = {}

local Tune = table.freeze({
	-- Where the hinge floats from the torso's centre (ahead and right at the shoulders' height: low right in a
	-- first-person view with the palm under it still on screen, past the body in the shoulder camera's), how far its
	-- pages are tipped from facing straight up toward the eyes; shut, it lies on its back over the palm, the eye's
	-- cover up and its far end tipped up SHUT_TILT toward the eyes, lower and nearer (the bottom right of a
	-- first-person view), clear of the right arm.
	HOLD = Vector3.new(0.95, 0.85, -2.7),
	HOLD_CLOSED = Vector3.new(0.45, 0.5, -2.2),
	TILT = math.rad(28),
	SHUT_TILT = math.rad(16),
	-- The float: up and down this far at this rate, rocking this much.
	BOB = 0.06,
	BOB_RATE = 0.55,
	ROCK = math.rad(3),
	-- Each cover opens this far off closed; the open is a spring that overshoots once.
	COVER = math.rad(74),
	OPEN_RATE = 11,
	OPEN_DAMPING = 0.45,
	-- Shut: CLOSE_AFTER seconds after the last cast (or the hand-over) the covers breathe CLOSE_BREATH wider over the
	-- first BREATH_SHARE of CLOSE_SECONDS, then slam faster and faster into a clap: a close that eases to a stop reads
	-- as a door, not a book. The clap kicks the book down on a spring (about JOLT studs at its deepest, nodding it
	-- JOLT_TIP radians a stud), and from standing on its spine it falls onto its back over the palm on the slow
	-- spring (LOWER). A cast wakes it: the covers thrown open at WAKE_KICK (their spring overshoots), the book raised
	-- on the quick spring (RAISE), the leaves riffling at LEAF_WAKE.
	CLOSE_AFTER = 1.4,
	CLOSE_SECONDS = 0.3,
	CLOSE_BREATH = 0.16,
	BREATH_SHARE = 0.45,
	JOLT = 0.2,
	JOLT_RATE = 26,
	JOLT_DAMPING = 0.32,
	JOLT_TIP = 1.2,
	RAISE_RATE = 15,
	RAISE_DAMPING = 0.62,
	LOWER_RATE = 7,
	LOWER_DAMPING = 0.75,
	WAKE_KICK = 10,
	LEAF_WAKE = 4.5,
	-- Leaves: this many turning at once, each crossing in 1 / speed seconds: at rest, a moment after a shot, and with
	-- the cube full. The speed eases to its target at this rate.
	LEAVES = 6,
	LEAF_SPEED = 0.65,
	LEAF_SHOT = 1.8,
	LEAF_FULL = 3.4,
	LEAF_EASE = 6,
	-- A leaf curls as it crosses: its outer half trails by this much at mid-flight, and flutters.
	CURL = math.rad(38),
	FLUTTER = math.rad(5),
	-- A shot dips the book (a spring).
	DIP = 0.12,
	DIP_RATE = 26,
	DIP_DAMPING = 0.35,
	-- How far round the hinge a turning leaf reaches (its length), and how long the book is along it each way.
	LEAF_REACH = 1.44,
	BOOK_HALF_LENGTH = 1.05,
	-- From the hinge, in the torso's axes: where a shot rises from (over the pages) and where the hole's cube grows
	-- (over the book, clear of the leaves' reach by its own spin: right of the crosshair in first person, clear of the
	-- head); full, the book shivers this much.
	ABOVE = Vector3.new(0, 0.7, -0.2),
	CUBE_AT = Vector3.new(0.35, 2.2, -1.4),
	SHIVER = 0.02,
	-- The big throw: the book and the hands lunge forward and up this far on a spring.
	THRUST = 0.4,
	THRUST_RATE = 16,
	THRUST_DAMPING = 0.4,
	-- Arms: each shoulder's pivot on the torso, and where each hand is sent, in the torso's axes.
	SHOULDER_LEFT = Vector3.new(-1.5, 0.5, 0),
	SHOULDER_RIGHT = Vector3.new(1.5, 0.5, 0),
	-- The right palm under the book's near edge, the book floating over it (from the hinge): below the edge as the
	-- eye sees it, so first person shows the hand; shut, under its middle.
	BOOK_HAND = Vector3.new(0.15, -1.5, 0.6),
	BOOK_HAND_SHUT = Vector3.new(0.72, -0.9, 0.2),
	-- The left hand, from the hinge: relaxed low and nearer; out beside the book while firing (until CASTING_SECONDS
	-- after the last shot), weaving a circle WEAVE studs across WEAVE_RATE times a second and pushed by PUSH (studs a
	-- second) at each shot; raised toward the full cube from its left; thrust ahead for THROW_SECONDS on the throw.
	REST_HAND = Vector3.new(-2.1, -0.9, 0.9),
	CAST_HAND = Vector3.new(-2.5, 0.35, -0.1),
	CASTING_SECONDS = 0.7,
	WEAVE = 0.14,
	WEAVE_RATE = 1.1,
	PUSH = Vector3.new(0.2, 0.7, -3.2),
	FULL_HAND = Vector3.new(-2.1, 1.9, -0.4),
	THROW_HAND = Vector3.new(-2.1, 2.0, -2.1),
	THROW_SECONDS = 0.2,
	-- The springs a hand rides: thrown (fast, a little past and back), casting (soft, so the pushes ring out over a
	-- few frames), lowering (slow, settling), and the palm under the floating book (a lag behind its float). Rate in
	-- radians a second.
	OUT_RATE = 20,
	OUT_DAMPING = 0.55,
	CAST_RATE = 10,
	CAST_DAMPING = 0.6,
	BACK_RATE = 5,
	BACK_DAMPING = 0.9,
	PALM_RATE = 8,
	PALM_DAMPING = 0.8,
	-- First person: the eye over the torso's centre, and how many times as far from it the hinge is drawn.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = 1.8,
	-- First person moves the left hand this much further out (left and down, away from the book), so it works at the
	-- screen's lower left rather than beside the crosshair.
	FIRST_PERSON_LEFT = Vector3.new(-1.2, -0.5, 0),
	-- The pages' red marks: lit this much at rest (breathing this much at this rate), flaring by SHOT_GLOW at a shot
	-- and fading in GLOW_SECONDS, burning brighter as the cube fills and flickering full.
	GLOW = 1.2,
	GLOW_BREATH = 0.3,
	GLOW_RATE = 0.7,
	SHOT_GLOW = 3,
	GLOW_SECONDS = 0.14,
	FILL_GLOW = 1.4,
	FULL_FLICKER = 0.8,
	-- Shut, only the cover's eye shows: lit this much, SHUT_FILL_GLOW more as the cube fills (the charge must read on
	-- a shut book), and flaring by CLAP_GLOW at the clap, fading in CLAP_GLOW_SECONDS.
	SHUT_GLOW = 0.45,
	SHUT_FILL_GLOW = 2,
	CLAP_GLOW = 3.5,
	CLAP_GLOW_SECONDS = 0.3,
	-- A heartbeat in the glow, open or shut, as strong as the fill (BEAT_GLOW full) and quickening with it: beats a
	-- second empty and full, each a thump that dies away BEAT_FALL times a beat.
	BEAT_GLOW = 2.2,
	BEAT_RATE_EMPTY = 0.9,
	BEAT_RATE_FULL = 3.4,
	BEAT_FALL = 6,
	-- Each hand's own slow sway, studs, and its rate.
	SWAY = 0.06,
	SWAY_RATE = 0.4,
})
eyeBookMotion.Tune = Tune

-- The book's space into the torso's, lying open: its hinge (Y) running ahead (-Z), its pages (-X) facing up, its
-- covers spreading left and right.
local BOOK_FLAT = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0))
-- Shut, lying on its back: BOOK_FLAT shut stands on its spine (its covers left and right), toppled a quarter turn
-- about the spine so the eye's cover (-Z, left) faces up and the book lies to the right of the spine.
local BOOK_SHUT = CFrame.Angles(Tune.SHUT_TILT, 0, -math.pi / 2) * BOOK_FLAT
-- An arm pointing down -Y turned to point along -Z, so a lookAt aims it.
local ARM_ALONG = CFrame.Angles(math.pi / 2, 0, 0)

export type TState = {
	Clock: number,
	-- The covers' spread (0 shut, 1 open), and how far the book is raised (1 flat with its pages up, 0 lying shut on its
	-- back over the palm).
	Open: number,
	OpenSpeed: number,
	Raise: number,
	RaiseSpeed: number,
	Jolt: number,
	JoltSpeed: number,
	-- Shut (from the clap until a cast wakes it); when the close began (nil when not closing) and from how open.
	IsShut: boolean,
	ClosingAt: number?,
	CloseFrom: number,
	-- When it was handed over, last clapped shut, last woke, and when that wake's covers first reached wide open (the
	-- controller voices the wake and draws the flare on the fling, where the raised pages are).
	ShownAt: number,
	ClapAt: number,
	WokeAt: number,
	FlungAt: number,
	Dip: number,
	DipSpeed: number,
	Thrust: number,
	ThrustSpeed: number,
	Phase: number,
	LeafSpeed: number,
	-- The hole's cube's share (0 to 1), and the heartbeat's place in its beat (0 to 1).
	Fill: number,
	Beat: number,
	-- The last shot's and throw's times.
	ShotAt: number,
	ThrownAt: number,
	-- The hands where their springs have them (torso space), and their speeds.
	CastHand: Vector3,
	CastSpeed: Vector3,
	PalmHand: Vector3,
	PalmSpeed: Vector3,
}

function eyeBookMotion.New(): TState
	return {
		Clock = 0,
		Open = 0,
		OpenSpeed = 0,
		Raise = 0,
		RaiseSpeed = 0,
		Jolt = 0,
		JoltSpeed = 0,
		IsShut = true,
		ClosingAt = nil,
		CloseFrom = 1,
		ShownAt = 0,
		ClapAt = -math.huge,
		WokeAt = -math.huge,
		FlungAt = -math.huge,
		Dip = 0,
		DipSpeed = 0,
		Thrust = 0,
		ThrustSpeed = 0,
		Phase = 0,
		LeafSpeed = 0,
		Fill = 0,
		Beat = 0,
		ShotAt = -math.huge,
		ThrownAt = -math.huge,
		CastHand = Tune.HOLD_CLOSED + Tune.REST_HAND,
		CastSpeed = Vector3.zero,
		PalmHand = Tune.HOLD_CLOSED + Tune.BOOK_HAND_SHUT,
		PalmSpeed = Vector3.zero,
	}
end

-- A damped spring toward `goal`: its value and speed after `dt`, stepped finely so a long frame never flies off.
local function spring(
	value: number,
	speed: number,
	goal: number,
	rate: number,
	damping: number,
	dt: number
): (number, number)
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	for _ = 1, steps do
		speed += ((goal - value) * rate * rate - speed * 2 * damping * rate) * h
		value += speed * h
	end
	return value, speed
end

-- The same spring on a point.
local function springPoint(
	value: Vector3,
	speed: Vector3,
	goal: Vector3,
	rate: number,
	damping: number,
	dt: number
): (Vector3, Vector3)
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	for _ = 1, steps do
		speed += ((goal - value) * rate * rate - speed * 2 * damping * rate) * h
		value += speed * h
	end
	return value, speed
end

-- Thrown open: the covers flung, the leaves riffled.
local function wake(state: TState)
	state.IsShut = false
	state.ClosingAt = nil
	state.WokeAt = state.Clock
	state.OpenSpeed = math.max(state.OpenSpeed, 0) + Tune.WAKE_KICK
	state.LeafSpeed = math.max(state.LeafSpeed, Tune.LEAF_WAKE)
end

-- A small eye left the pages: dip the book, push the hand, riffle the leaves.
function eyeBookMotion.Shot(state: TState)
	if state.IsShut then wake(state) end
	state.ShotAt = state.Clock
	state.DipSpeed -= Tune.DIP * Tune.DIP_RATE
	state.CastSpeed += Tune.PUSH
end

-- The full cube was thrown: lunge.
function eyeBookMotion.Throw(state: TState)
	if state.IsShut then wake(state) end
	state.ShotAt = state.Clock
	state.ThrownAt = state.Clock
	state.ThrustSpeed += Tune.THRUST * Tune.THRUST_RATE * 1.6
end

-- The covers' spread `k` of the way through a close from `from`: breathing wider, then slammed shut faster and faster.
local function closing(from: number, k: number): number
	local breath = Tune.BREATH_SHARE
	if k < breath then return from * (1 + Tune.CLOSE_BREATH * math.sin(math.pi / 2 * k / breath)) end
	local slam = (k - breath) / (1 - breath)
	return from * (1 + Tune.CLOSE_BREATH) * (1 - slam * slam * slam)
end

-- A frame of the close: the covers on their curve from where the close began, clapping shut at its end.
local function stepClose(state: TState)
	local clock = state.Clock
	local closingAt = state.ClosingAt
	if not closingAt then
		closingAt = clock
		state.ClosingAt = clock
		state.CloseFrom = math.max(state.Open, 0)
	end
	state.OpenSpeed = 0
	local k = (clock - closingAt) / Tune.CLOSE_SECONDS
	if k < 1 then
		state.Open = closing(state.CloseFrom, k)
		return
	end

	state.Open = 0
	state.IsShut = true
	state.ClosingAt = nil
	state.ClapAt = clock
	state.JoltSpeed += Tune.JOLT * Tune.JOLT_RATE
end

-- The covers and how far the book is raised: open while casting (or just handed over), else closing, then shut; it
-- stays raised until the clap, so a book shut while raised stands on its spine before it falls onto its back.
local function stepOpen(state: TState, dt: number, isOut: boolean)
	local isWanted = isOut and state.Clock - math.max(state.ShotAt, state.ShownAt) < Tune.CLOSE_AFTER
	if isWanted then
		if state.IsShut then wake(state) end
		state.ClosingAt = nil
		state.Open, state.OpenSpeed = spring(state.Open, state.OpenSpeed, 1, Tune.OPEN_RATE, Tune.OPEN_DAMPING, dt)
		if state.FlungAt < state.WokeAt and state.Open >= 1 then state.FlungAt = state.Clock end
	elseif not state.IsShut then
		stepClose(state)
	end

	if state.IsShut then
		state.Raise, state.RaiseSpeed =
			spring(state.Raise, state.RaiseSpeed, 0, Tune.LOWER_RATE, Tune.LOWER_DAMPING, dt)
	else
		state.Raise, state.RaiseSpeed =
			spring(state.Raise, state.RaiseSpeed, 1, Tune.RAISE_RATE, Tune.RAISE_DAMPING, dt)
	end
end

-- One frame: `isOut` (the book in hand: it opens to cast and shuts a moment after), `fill` the hole's cube's share.
function eyeBookMotion.Step(state: TState, dt: number, isOut: boolean, fill: number)
	state.Clock += dt
	stepOpen(state, dt, isOut)
	state.Jolt, state.JoltSpeed = spring(state.Jolt, state.JoltSpeed, 0, Tune.JOLT_RATE, Tune.JOLT_DAMPING, dt)
	state.Dip, state.DipSpeed = spring(state.Dip, state.DipSpeed, 0, Tune.DIP_RATE, Tune.DIP_DAMPING, dt)
	state.Thrust, state.ThrustSpeed =
		spring(state.Thrust, state.ThrustSpeed, 0, Tune.THRUST_RATE, Tune.THRUST_DAMPING, dt)
	state.Fill = fill
	local beatRate = Tune.BEAT_RATE_EMPTY + (Tune.BEAT_RATE_FULL - Tune.BEAT_RATE_EMPTY) * fill
	state.Beat = (state.Beat + beatRate * dt) % 1

	local leafGoal = Tune.LEAF_SPEED + (Tune.LEAF_FULL - Tune.LEAF_SPEED) * fill * fill
	if state.Clock - state.ShotAt < 0.3 then leafGoal = math.max(leafGoal, Tune.LEAF_SHOT) end
	if state.Open < 0.5 or state.ClosingAt then leafGoal = 0 end
	state.LeafSpeed += (leafGoal - state.LeafSpeed) * (1 - math.exp(-Tune.LEAF_EASE * dt))
	state.Phase = (state.Phase + state.LeafSpeed * dt) % 1

	-- The hands, each sent somewhere and riding its spring there.
	local clock = state.Clock
	local raised = math.clamp(state.Raise, 0, 1)
	local isThrowing = clock - state.ThrownAt < Tune.THROW_SECONDS
	local isCasting = clock - state.ShotAt < Tune.CASTING_SECONDS
	local weave = clock * Tune.WEAVE_RATE * math.pi * 2
	local circle = Vector3.new(math.cos(weave), math.sin(weave) * 0.7, math.sin(weave) * 0.4) * Tune.WEAVE
	local goal = if isThrowing
		then Tune.THROW_HAND
		elseif fill >= 1 then Tune.FULL_HAND + circle * 0.5
		elseif isCasting then Tune.CAST_HAND + circle
		else Tune.REST_HAND
	local sway = Vector3.new(
		math.sin(clock * Tune.SWAY_RATE * 6.1),
		math.sin(clock * Tune.SWAY_RATE * 4.3 + 1),
		math.sin(clock * Tune.SWAY_RATE * 5.2 + 2)
	)
	local hinge = eyeBookMotion.Book(state).Position
	goal = hinge + Tune.REST_HAND:Lerp(goal, raised) + sway * Tune.SWAY
	local rate, damping = Tune.BACK_RATE, Tune.BACK_DAMPING
	if isThrowing then
		rate, damping = Tune.OUT_RATE, Tune.OUT_DAMPING
	elseif isCasting or fill >= 1 then
		rate, damping = Tune.CAST_RATE, Tune.CAST_DAMPING
	end
	state.CastHand, state.CastSpeed = springPoint(state.CastHand, state.CastSpeed, goal, rate, damping, dt)
	local palm = hinge
		+ Tune.BOOK_HAND_SHUT:Lerp(Tune.BOOK_HAND, raised)
		+ Vector3.new(sway.Z, sway.X, sway.Y) * Tune.SWAY
	state.PalmHand, state.PalmSpeed =
		springPoint(state.PalmHand, state.PalmSpeed, palm, Tune.PALM_RATE, Tune.PALM_DAMPING, dt)
end

-- The hinge's CFrame from the torso's (the book's space, placed).
function eyeBookMotion.Book(state: TState): CFrame
	local raised = math.clamp(state.Raise, 0, 1)
	local clock = state.Clock
	local at = Tune.HOLD_CLOSED:Lerp(Tune.HOLD, raised)
	at += Vector3.new(
		0,
		Tune.BOB * math.sin(clock * math.pi * 2 * Tune.BOB_RATE) + state.Dip + state.Thrust * 0.4 - state.Jolt,
		-state.Thrust
	)
	if state.Fill >= 1 then
		at += Vector3.new(math.sin(clock * 71) * Tune.SHIVER, math.sin(clock * 53) * Tune.SHIVER, 0)
	end
	local rock = Tune.ROCK * math.sin(clock * 1.7)
	-- Lowered it lies shut on its back; raised it lies with its pages up, tipped toward the eyes (a dip tips it
	-- further, the clap's jolt nods it), so a book shut while raised stands on its spine until it is lowered.
	local lie = CFrame.Angles(Tune.TILT - state.Dip * 1.5 - state.Jolt * Tune.JOLT_TIP, 0, rock) * BOOK_FLAT
	return CFrame.new(at) * BOOK_SHUT:Lerp(lie, raised)
end

-- How far each cover is turned off closed (the eye's by minus this, the other by plus).
function eyeBookMotion.Cover(state: TState): number
	return Tune.COVER * math.max(state.Open, 0)
end

local function smootherstep(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * k * (k * (k * 6 - 15) + 10)
end

-- Leaf `i`'s turn about the hinge (its half by the hinge, then its outer half's) and how much of it shows (0 to 1):
-- from lying on the back's pages to lying on the front's, the outer half trailing. It fades in as it lifts and out
-- as it lands, so its start over is unseen and two pictures never lie on one page.
function eyeBookMotion.Leaf(state: TState, i: number): (number, number, number)
	local cover = eyeBookMotion.Cover(state)
	local p = (state.Phase + (i - 1) / Tune.LEAVES) % 1
	local k = smootherstep((p - 0.06) / 0.88)
	local inner = cover - 2 * cover * k
	local flight = math.sin(math.pi * k)
	local outer = inner
		+ (Tune.CURL + Tune.FLUTTER * math.sin(state.Clock * 13 + i * 2.1)) * flight * math.min(state.LeafSpeed, 1)
	return inner, outer, math.clamp(math.min(k, 1 - k) * 25, 0, 1)
end

-- How bright the book's red marks burn (a Color3 multiplier) and how see-through the pages' are: open, the pages'
-- glow; shut, only the cover's eye shows, dimmer, flaring at the clap. Both beat with the fill.
function eyeBookMotion.Glow(state: TState): (number, number)
	local open = math.clamp(state.Open, 0, 1)
	local clock = state.Clock
	local breath = math.sin(clock * math.pi * 2 * Tune.GLOW_RATE)
	local fill = Tune.FILL_GLOW * state.Fill * state.Fill
	local beat = Tune.BEAT_GLOW * state.Fill * math.exp(-state.Beat * Tune.BEAT_FALL)
	local glow = Tune.GLOW + Tune.GLOW_BREATH * breath + fill + beat
	glow += Tune.SHOT_GLOW * math.exp(-math.max(clock - state.ShotAt, 0) / Tune.GLOW_SECONDS)
	if state.Fill >= 1 then
		glow += Tune.FULL_FLICKER * math.abs(math.sin(clock * 17))
	end
	local shut = Tune.SHUT_GLOW * (1 + 0.4 * breath) + Tune.SHUT_FILL_GLOW * state.Fill + beat
	shut += Tune.CLAP_GLOW * math.exp(-math.max(clock - state.ClapAt, 0) / Tune.CLAP_GLOW_SECONDS)
	return shut + (glow - shut) * open, 1 - 0.85 * open
end

-- Over the pages (from the torso): where a shot rises from, and where the hole's cube grows.
function eyeBookMotion.Above(state: TState): Vector3
	return eyeBookMotion.Book(state).Position + Tune.ABOVE
end

-- How much of the big one shows (0 sucked into the pages, past 1 as the covers fling past open), and where it hangs:
-- drawn down into the pages as the covers close on it, so the clap swallows it.
function eyeBookMotion.CubeShown(state: TState): number
	local open = math.max(state.Open, 0)
	local k = math.min(open, 1)
	return k * k * (3 - 2 * k) + math.max(open - 1, 0)
end

function eyeBookMotion.CubeAt(state: TState): Vector3
	local shown = math.min(eyeBookMotion.CubeShown(state), 1)
	return eyeBookMotion.Book(state).Position + (Tune.ABOVE * 0.4):Lerp(Tune.CUBE_AT, shown)
end

-- The shut book's free edge in the book's space (+Y out of the pages, +X along the spine): where the clap squeezes the
-- air out. A hinge's frame times this is the edge's.
eyeBookMotion.EDGE = CFrame.fromMatrix(Vector3.new(-Tune.LEAF_REACH, 0, 0), Vector3.yAxis, -Vector3.xAxis)

-- The open spread's middle, its up the pages' facing (from the torso): where runes lift off and a shot's seal lies.
function eyeBookMotion.Pages(state: TState): CFrame
	return eyeBookMotion.Book(state) * CFrame.fromMatrix(Vector3.new(-0.15, 0, 0), Vector3.zAxis, -Vector3.xAxis)
end

-- Where a torso-space point is drawn in first person: pushed out from the eye.
function eyeBookMotion.FirstPerson(point: Vector3): Vector3
	local eye = Tune.FIRST_PERSON_EYE
	return eye + (point - eye) * Tune.FIRST_PERSON_REACH
end

-- Where a torso-space point held to the book (the hinge, a hand, the cube, the pages) is drawn: in first person moved
-- with the hinge's push at its own size, so it stays where it is on the book.
function eyeBookMotion.Drawn(state: TState, point: Vector3, isFirstPerson: boolean): Vector3
	if not isFirstPerson then return point end
	local hinge = eyeBookMotion.Book(state).Position
	return eyeBookMotion.FirstPerson(hinge) + point - hinge
end

-- Where the left hand is drawn.
function eyeBookMotion.LeftHand(state: TState, isFirstPerson: boolean): Vector3
	local drawn = eyeBookMotion.Drawn(state, state.CastHand, isFirstPerson)
	return if isFirstPerson then drawn + Tune.FIRST_PERSON_LEFT else drawn
end

-- A shoulder turn that points the arm (hanging along -Y) from `shoulder` toward `toward`.
local function aimArm(shoulder: Vector3, toward: Vector3): CFrame
	return CFrame.lookAt(Vector3.zero, toward - shoulder) * ARM_ALONG
end

-- The shoulders' turns (right, left) from hanging: the right palm under the book, the left casting. A shoulder only
-- points its arm; where the hand is comes from its spring (Step).
function eyeBookMotion.Arms(state: TState): (CFrame, CFrame)
	local cast = state.CastHand
	if state.Fill >= 1 then
		cast += Vector3.new(math.sin(state.Clock * 67) * 0.03, math.sin(state.Clock * 59) * 0.03, 0)
	end
	return aimArm(Tune.SHOULDER_RIGHT, state.PalmHand), aimArm(Tune.SHOULDER_LEFT, cast)
end

return eyeBookMotion
