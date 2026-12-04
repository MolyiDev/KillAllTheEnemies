-- The Whip's motion in code, sampled each frame (Animations.md 15: every path blends, nothing snaps): the hand and
-- the lash. Pure: it owns no instance, so the game's body, the viewmodel and a preview pose the same numbers.
--
-- The hand: carried in front on the right, the handle level and the coil hanging off its front; each crack an
-- overhand throw (Animations.md 27): the hand rises smoothly back over the shoulder while the lash lays out behind it,
-- hangs there a moment, then drives down the line at the target faster and faster, the wrist snapping back as the
-- cracker breaks, and home. The hand rides a stiff spring after its keys, so a crack caught by the next one turns into
-- it.
--
-- The lash: a chain of bones (Models.md section 34) that only bends in the handle's own plane (the model's XY, the
-- handle's YZ), so its shape is a heading at each joint and a length for each stretch. Each crack: the coil unrolls
-- into a loop that is thrown out down the line, running faster as it goes, until its end flips over and the lash is
-- one straight line as the cracker breaks at the target (stretched to reach it, most at its thin end); it shivers,
-- falls onto the floor in front in one slack curve off the hand, and is pulled back along it into the hand, rolling up
-- into the coil from its end as it comes, without a stop. No joint ever goes under the floor. A crack thrown before
-- that starts from wherever the lash is.
--
-- Spaces: torso space is the torso's CFrame on the aim's yaw (-Z ahead, +X right, +Y up), its middle the origin. The
-- held frame sits on the palm: -Z along the handle to the knot the lash leaves from, +Y the model's up. The lash's
-- plane: from the knot, `u` along the handle's front (the model's -X) and `v` the model's +Y; a heading is the angle
-- from +u toward +v, kept unwrapped down the lash (the coil winds past a full turn twice).
local whipMotion = {}

local Tune = table.freeze({
	-- At rest: where the palm is sent and where the handle's front points (torso space), swaying this much at this
	-- rate. In front of the hip with the handle level, so the coil hangs in front of the body (pointed down at the
	-- floor it read as drooping, 2026-12-03).
	REST_HAND = Vector3.new(1.0, -0.3, -1.05),
	REST_LOOK = Vector3.new(0.1, 0.12, -1),
	SWAY = 0.05,
	SWAY_RATE = 0.45,
	-- The hand's spring (rate, radians a second; damping ratio) and how fast the handle turns after its keys (a share
	-- a second, exponential): stiff, so the throw keeps its speed.
	HAND_RATE = 46,
	HAND_DAMPING = 0.7,
	TURN_RATE = 30,
	-- The crack's beats, as shares of the time from the press to the crack (WhipCore's CRACK_AFTER, passed in): the
	-- wind-up's top (WINDUP), held there while the lash lays out behind (HOLD); the throw runs from there to the
	-- crack. A wind-up of 0.06 s read as a snap; a throw of 0.38 of the beat showed its loop for one frame or two
	-- (2026-12-03).
	WINDUP = 0.42,
	HOLD = 0.08,
	-- After the crack, seconds: the shiver (SHIVER), the lash falling to the floor (FALL), then pulled back in over
	-- PULL: dragged along the floor to its own length over the first PULL_LENGTH of it, and rolling up into the coil
	-- from its end from ROLL_FROM of it to its end, so the drag runs on into the roll without a stop (2026-12-03: a
	-- drag of 0.4 s, a hang and a 1.3 s wait before the roll read as stop-go).
	SHIVER = 0.07,
	FALL = 0.3,
	PULL = 1.05,
	PULL_LENGTH = 0.7,
	ROLL_FROM = 0.42,
	-- As it rolls, the line drapes off the hand down onto the coil's top, the coil sitting on the floor (taken over the
	-- first ROLL_DRAPE of the roll): the coil curls down, so one wound at the end of a line lying on the floor went into
	-- it and the floor flipped it over, and a line lifted level to clear it read as stiff (2026-12-03). The drape's
	-- span is DRAPE_SPAN times its drop (never under DRAPE_LEAST studs), dipping at most DRAPE_DIP radians off its
	-- way; a line too short to reach the floor lifts the coil into the hand.
	ROLL_DRAPE = 0.35,
	DRAPE_SPAN = 1.6,
	DRAPE_LEAST = 0.5,
	DRAPE_DIP = 1.4,
	-- Rolled up, the coil tucks in with a wobble (radians at the cracker, beats a second, fading over seconds) for
	-- COIL_SETTLE, instead of stopping dead.
	COIL_SETTLE = 0.35,
	COIL_WOBBLE = 0.14,
	COIL_WOBBLE_RATE = 7,
	COIL_WOBBLE_FADE = 0.09,
	-- The hand's keys through a crack (torso space): up over the shoulder for the wind-up, a little further back while
	-- it hangs there, out down the line toward the target for the throw (ARM_REACH from SHOULDER), the wrist snapped
	-- back (SNAP_BACK along the line, SNAP_DROP down) and dipped as it breaks, home by RECOVER after the crack: an
	-- overhand throw, up and snapped down (2026-12-03).
	WINDUP_HAND = Vector3.new(1.3, 1.5, 0.35),
	WINDUP_LOOK = Vector3.new(0.05, 1, 0.6),
	HOLD_DRIFT = Vector3.new(0, 0.12, 0.15),
	SHOULDER = Vector3.new(1.2, 0.6, 0),
	ARM_REACH = 1.6,
	SNAP_BACK = 0.3,
	SNAP_DROP = 0.55,
	SNAP_DIP = math.rad(16),
	RECOVER = 0.45,
	-- Each crack is thrown about the line from the shoulder to the target, rolled off overhand (the wind-up and the
	-- lash's plane on that arc, so the target stays in it; rolled about the handle instead, the target left the plane
	-- mid-throw and the lash pointed up). Third person THROW_ROLL to the right: the arm up and a little to the side,
	-- then snapped down (65 swung arm and whip out to the right side, 2026-12-03). First person FIRST_PERSON_THROW_ROLL
	-- to the left, so its loop runs out across the view instead of edge on along it (rolled right, the handle's butt
	-- swung out of the arm's block; its wind-up is above the screen). Cracks take turns ROLL / 2 either side of it, so a
	-- stream does not repeat.
	THROW_ROLL = math.rad(20),
	FIRST_PERSON_THROW_ROLL = math.rad(74),
	ROLL = math.rad(18),
	-- The side of the line third person's thrown lash curls to (1 over it, -1 under it).
	CURL = 1,
	-- The lash's loop as it is thrown: its radius at the throw's start and as it reaches the end (shares of the lash's
	-- length then, never under LOOP_LEAST studs), and how long the lash is through the wind-up (times its own length)
	-- before it stretches to the target. At 0.9 to 0.32 studs on a 25-stud lash the throw read as a straight line.
	LOOP_START = 0.11,
	LOOP_END = 0.05,
	LOOP_LEAST = 0.3,
	-- Early in the throw the lash behind curls past straight back (radians), easing to none as the loop runs out:
	-- BACK_LIFT curled under the line (up over the shoulder instead of level through it), OVER_LIFT curled over it
	-- (laid out behind instead of standing up into the sky). Then the part past the loop opens SPLAY short of straight
	-- back, so the loop runs out as a V, not a fold.
	BACK_LIFT = 0.6,
	OVER_LIFT = 0.4,
	SPLAY = 0.5,
	WINDUP_STRETCH = 1.25,
	-- The stretch rides most on the lash's thin end: a stretch's share of it grows from STRETCH_ROOT at the knot to 1
	-- at the cracker.
	STRETCH_ROOT = 0.3,
	-- The cracker's flip: over the throw's last FLIP share its end curl opens, the cracker turning over to point down
	-- the line as it breaks.
	FLIP = 0.14,
	-- The shiver: a wave running back up the lash, SHIVER_AMPLITUDE radians at the cracker, fading over
	-- SHIVER_FADE seconds, SHIVER_WAVES along the lash, SHIVER_RATE beats a second.
	SHIVER_AMPLITUDE = 0.5,
	SHIVER_FADE = 0.1,
	SHIVER_WAVES = 2,
	SHIVER_RATE = 14,
	-- The fall: the line drops as a thing let go does (FALL_GRAVITY, studs a second squared), the part off the hand
	-- taking the slack curve as far as it has dropped (blended over KNEE_BEND studs); what reaches the floor lies on
	-- it, FLOOR_LIFT over it.
	FALL_GRAVITY = 90,
	KNEE_BEND = 2.5,
	FLOOR_LIFT = 0.12,
	-- The slack curve off the knot: out of the handle's front, bending over SLACK_KNOT studs to SLACK_LEAN radians off
	-- straight down toward the line, then one round arc that lands it flat on the floor (SLACK_RADIUS with no floor
	-- under it, never under SLACK_MIN_RADIUS), the rest lying on along the floor. Hung straight down and then flat, it
	-- read as two right angles (2026-12-03).
	SLACK_KNOT = 1,
	SLACK_LEAN = 0.3,
	SLACK_RADIUS = 2.2,
	SLACK_MIN_RADIUS = 0.6,
	-- While it is pulled in, the slack sways this much (radians at the cracker) at this rate.
	SLACK_SWAY = 0.1,
	SLACK_SWAY_RATE = 1.6,
	-- How much of a blend runs down the lash (the root first for the wind-up): the lash's end trails the hand.
	STAGGER = 0.6,
	-- First person: the eye over the torso's middle, and how the held frame is drawn there: the palm's place off the
	-- eye scaled by FIRST_PERSON_REACH and moved by FIRST_PERSON_SHIFT, so the whip sits low on the right and its
	-- throw comes up past the right of the view.
	FIRST_PERSON_EYE = Vector3.new(0, 1.5, 0),
	FIRST_PERSON_REACH = Vector3.new(1.05, 1, 1.3),
	FIRST_PERSON_SHIFT = Vector3.new(0.4, -0.55, -0.9),
	-- At rest first person also lifts the whip into the bottom right of the view (view space) and stands its handle up
	-- out of the fist, the coil on top, as a whip is held (its butt down along the arm, inside the arm's block), turned
	-- a little in and rolled a little left so the coil shows its face (pointed ahead, then held level, it read wrong,
	-- 2026-12-03); a crack takes it off over CALM_OFF of the way to the crack and it comes back over CALM_BACK seconds
	-- once the hand is home.
	FIRST_PERSON_CALM = Vector3.new(-0.2, 1.25, -0.1),
	FIRST_PERSON_CALM_PITCH = math.rad(70),
	FIRST_PERSON_CALM_YAW = math.rad(20),
	FIRST_PERSON_CALM_ROLL = math.rad(-10),
	CALM_OFF = 0.5,
	CALM_BACK = 0.35,
	-- Off rest, first person tips the handle this far in its own plane (the lash's aim is read off the drawn handle, so
	-- it still lands on the target), its butt into the arm's block through the throw.
	FIRST_PERSON_TUCK = math.rad(12),
	-- First person draws the whip this far back along its handle from the palm (studs), so the hand closes round the
	-- handle instead of holding it on the arm's end (2026-12-03: at the fingertips).
	FIRST_PERSON_SINK = 0.15,
	-- The cracker's glow (the mask's EmissiveStrength): a slow breath at rest, a flare as it breaks, fading over
	-- CRACK_GLOW_SECONDS, and lit through the throw.
	GLOW = 0.5,
	GLOW_BREATH = 0.25,
	GLOW_RATE = 0.9,
	THROW_GLOW = 1.5,
	CRACK_GLOW = 4,
	CRACK_GLOW_SECONDS = 0.16,
})
whipMotion.Tune = Tune

-- The lash at rest, read off its bones (WhipController): each stretch's length and heading (unwrapped), in order from
-- the knot. Its total length.
export type TRest = { Lengths: { number }, Headings: { number }, Length: number }

export type TState = {
	Clock: number,
	-- The last crack: when it was thrown (Clock) and how long until it breaks.
	CrackAt: number,
	BreakAfter: number,
	-- This crack's turn either side of its view's roll.
	Roll: number,
	IsRolledNext: boolean,
	-- Where the hand is sent from at the press (torso space) and the handle's front then.
	FromHand: Vector3,
	FromLook: Vector3,
	-- The palm where its spring has it, its speed, and the handle's front (unit, torso space); the line from the
	-- shoulder toward the target (unit), which the throw is rolled about.
	Hand: Vector3,
	HandSpeed: Vector3,
	Look: Vector3,
	Line: Vector3,
	-- Whether it is drawn in first person (the throw is rolled the other way there).
	IsFirstPerson: boolean,
	-- The lash as it was drawn last frame and at the press (a crack blends from there), and as it is now.
	Headings: { number },
	Lengths: { number },
	FromHeadings: { number },
	FromLengths: { number },
}

function whipMotion.New(rest: TRest): TState
	return {
		Clock = 0,
		CrackAt = -math.huge,
		BreakAfter = 0.28,
		Roll = 0,
		IsRolledNext = false,
		FromHand = Tune.REST_HAND,
		FromLook = Tune.REST_LOOK.Unit,
		Hand = Tune.REST_HAND,
		HandSpeed = Vector3.zero,
		Look = Tune.REST_LOOK.Unit,
		Line = -Vector3.zAxis,
		IsFirstPerson = false,
		Headings = table.clone(rest.Headings),
		Lengths = table.clone(rest.Lengths),
		FromHeadings = table.clone(rest.Headings),
		FromLengths = table.clone(rest.Lengths),
	}
end

-- A crack is thrown: it breaks `breakAfter` seconds from now (WhipCore's CRACK_AFTER over the gun's pace).
function whipMotion.Crack(state: TState, breakAfter: number)
	state.CrackAt = state.Clock
	state.BreakAfter = breakAfter
	state.Roll = if state.IsRolledNext then Tune.ROLL / 2 else -Tune.ROLL / 2
	state.IsRolledNext = not state.IsRolledNext
	state.FromHand = state.Hand
	state.FromLook = state.Look
	table.move(state.Headings, 1, #state.Headings, 1, state.FromHeadings)
	table.move(state.Lengths, 1, #state.Lengths, 1, state.FromLengths)
end

-- Seconds since the last crack broke (negative before it breaks; huge before the first).
function whipMotion.SinceBreak(state: TState): number
	return state.Clock - state.CrackAt - state.BreakAfter
end

-- Whether the lash is back in its coil since the last crack (nothing about it moves).
function whipMotion.IsCoiled(state: TState): boolean
	return whipMotion.SinceBreak(state) >= Tune.SHIVER + Tune.FALL + Tune.PULL + Tune.COIL_SETTLE
end

-- Whether the lash's end is flying: from part way up the wind-up (or `fromShare` of the way to the crack) until just
-- after the crack (its trail is lit then).
function whipMotion.IsLashing(state: TState, fromShare: number?): boolean
	local since = state.Clock - state.CrackAt
	local from = state.BreakAfter * (fromShare or Tune.WINDUP * 0.6)
	return since >= from and since <= state.BreakAfter + 0.05
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Eases for the hand's keys: in and out, speeding up (a throw), slowing down (a stop).
local function easeIn(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x
end

local function easeOut(x: number): number
	x = 1 - math.clamp(x, 0, 1)
	return 1 - x * x
end

-- The crack's roll about the line to the target, over to the right (to the left in first person).
local function rollOf(state: TState): number
	if state.IsFirstPerson then return -(Tune.FIRST_PERSON_THROW_ROLL + state.Roll) end
	return Tune.THROW_ROLL + state.Roll
end

-- The side of the line the thrown lash curls to: third person's CURL (over it: its loop rolls out over the top, and
-- under it the lash laid out behind passed by the back, 2026-12-03); under it in first person.
local function curlOf(state: TState): number
	return if state.IsFirstPerson then -1 else Tune.CURL
end

-- How much of first person's rest lift is on now: all of it at rest, none through a crack.
local function calm(state: TState): number
	local since = state.Clock - state.CrackAt
	local home = state.BreakAfter + Tune.RECOVER
	if since < home then return 1 - smooth(since / (state.BreakAfter * Tune.CALM_OFF)) end
	return smooth((since - home) / Tune.CALM_BACK)
end

-- ================================================================ The hand

type TKey = { At: number, Hand: Vector3, Look: Vector3, Ease: (number) -> number }

-- The crack's keys, rewritten in place each frame (no table a frame): the wind-up's top, the hold there, the throw,
-- the snap and home.
local keys: { TKey } = {
	{ At = 0, Hand = Vector3.zero, Look = -Vector3.zAxis, Ease = smooth },
	{ At = 0, Hand = Vector3.zero, Look = -Vector3.zAxis, Ease = smooth },
	{ At = 0, Hand = Vector3.zero, Look = -Vector3.zAxis, Ease = easeIn },
	{ At = 0, Hand = Vector3.zero, Look = -Vector3.zAxis, Ease = easeOut },
	{ At = 0, Hand = Vector3.zero, Look = -Vector3.zAxis, Ease = smooth },
}

-- The hand `share` of the way from `from` to `to` (torso space) on an arc round the shoulder, in third person: its way
-- out of the shoulder turned, its distance eased. A straight line from in front of the hip to over the head passed a
-- third of a stud from the shoulder, where the arm reaching for it flipped about its own length (2026-12-03).
local function arcLerp(from: Vector3, to: Vector3, share: number): Vector3
	local a, b = from - Tune.SHOULDER, to - Tune.SHOULDER
	local fromDistance, toDistance = a.Magnitude, b.Magnitude
	if fromDistance < 1e-3 or toDistance < 1e-3 then return from:Lerp(to, share) end
	local fromWay, toWay = a / fromDistance, b / toDistance
	local angle = math.acos(math.clamp(fromWay:Dot(toWay), -1, 1))
	local way = if angle < 1e-3 or angle > math.pi - 1e-3
		then fromWay:Lerp(toWay, share)
		else (fromWay * math.sin((1 - share) * angle) + toWay * math.sin(share * angle)) / math.sin(angle)
	return Tune.SHOULDER + way * (fromDistance + (toDistance - fromDistance) * share)
end

local function setKey(key: TKey, at: number, hand: Vector3, look: Vector3)
	key.At, key.Hand, key.Look = at, hand, look
end

-- Where the keys send the hand and the handle's front now (torso space). `target` is the crack's target in torso
-- space.
local function handTarget(state: TState, target: Vector3): (Vector3, Vector3)
	local sway = Vector3.new(
		math.sin(state.Clock * Tune.SWAY_RATE * 2 * math.pi) * Tune.SWAY,
		math.sin(state.Clock * Tune.SWAY_RATE * 1.3 * 2 * math.pi) * Tune.SWAY,
		0
	)
	local since = state.Clock - state.CrackAt
	local crack = state.BreakAfter
	local restHand, restLook = Tune.REST_HAND + sway, Tune.REST_LOOK.Unit
	if since >= crack + Tune.RECOVER then return restHand, restLook end

	-- The throw drives the hand out from the shoulder toward the target, up or down with it.
	local fromShoulder = target - Tune.SHOULDER
	local line = if fromShoulder.Magnitude > 1e-3 then fromShoulder.Unit else -Vector3.zAxis
	state.Line = line
	-- The wind-up rolled about the line, so the throw's arc and the lash's plane hold the target.
	local turn = CFrame.fromAxisAngle(line, rollOf(state))
	local throwHand = Tune.SHOULDER + line * Tune.ARM_REACH
	local toTarget = target - throwHand
	local throwLook = if toTarget.Magnitude > 1e-3 then toTarget.Unit else line
	local side = throwLook:Cross(Vector3.yAxis)
	local snapLook = if side.Magnitude > 1e-3
		then CFrame.fromAxisAngle(side.Unit, -Tune.SNAP_DIP):VectorToWorldSpace(throwLook)
		else throwLook
	local snapHand = throwHand - line * Tune.SNAP_BACK - Vector3.yAxis * Tune.SNAP_DROP
	local top = crack * Tune.WINDUP
	local windupLook = turn:VectorToWorldSpace(Tune.WINDUP_LOOK.Unit)
	local windupHand = Tune.SHOULDER + turn:VectorToWorldSpace(Tune.WINDUP_HAND - Tune.SHOULDER)
	local heldHand = Tune.SHOULDER + turn:VectorToWorldSpace(Tune.WINDUP_HAND + Tune.HOLD_DRIFT - Tune.SHOULDER)
	setKey(keys[1], top, windupHand, windupLook)
	setKey(keys[2], top + crack * Tune.HOLD, heldHand, windupLook)
	setKey(keys[3], crack - 0.01, throwHand, throwLook)
	setKey(keys[4], crack + 0.06, snapHand, snapLook)
	setKey(keys[5], crack + Tune.RECOVER, restHand, restLook)
	local fromAt, hand, look = 0, state.FromHand, state.FromLook
	for _, key in keys do
		if since < key.At then
			local share = key.Ease((since - fromAt) / math.max(key.At - fromAt, 1e-3))
			local mixed = look:Lerp(key.Look, share)
			-- First person's arm does not flip and its straight path keeps the throw off the eye.
			local at = if state.IsFirstPerson then hand:Lerp(key.Hand, share) else arcLerp(hand, key.Hand, share)
			return at, if mixed.Magnitude > 1e-3 then mixed.Unit else key.Look
		end
		fromAt, hand, look = key.At, key.Hand, key.Look
	end
	return restHand, restLook
end

-- ================================================================ The lash

-- `angle` moved by whole turns to within half a turn of `near`.
local function unwrap(angle: number, near: number): number
	return near + ((angle - near + math.pi) % (2 * math.pi) - math.pi)
end

local function totalOf(lengths: { number }): number
	local total = 0
	for _, length in lengths do
		total += length
	end
	return total
end

-- How much of a stretch the stretch `index` of `count` takes: STRETCH_ROOT at the knot to 1 at the cracker.
local function stretchShare(index: number, count: number): number
	return Tune.STRETCH_ROOT + (1 - Tune.STRETCH_ROOT) * (index - 1) / math.max(count - 1, 1)
end

-- The stretched lengths of `rest`'s stretches for a lash `total` studs long (never under its own), written into
-- `lengths`.
local function stretched(rest: TRest, total: number, lengths: { number })
	local count = #rest.Lengths
	local weighted = 0
	for index, length in rest.Lengths do
		weighted += length * stretchShare(index, count)
	end
	local extra = (total - rest.Length) / math.max(weighted, 1e-3)
	for index, length in rest.Lengths do
		lengths[index] = length * math.max(1 + extra * stretchShare(index, count), 1)
	end
end

-- The thrown lash `p` (0 to 1) of the way out down a line at `angle`: straight from the knot to its loop, the loop
-- curling to the `curl` side of the line (-1 under it, 1 over it), the rest running back on that side, opening into a
-- V as it goes; over the last FLIP share the end curl opens. Headings at each stretch's middle, for stretches of
-- `lengths`.
local function thrown(p: number, curl: number, angle: number, lengths: { number }, headings: { number })
	local total = totalOf(lengths)
	local radius = math.max((Tune.LOOP_START + (Tune.LOOP_END - Tune.LOOP_START) * p) * total, Tune.LOOP_LEAST)
	local arc = math.pi * radius
	local upper = p * math.max(total - arc, 0)
	local open = smooth((p - (1 - Tune.FLIP)) / Tune.FLIP)
	local lift = if curl < 0 then Tune.BACK_LIFT else Tune.OVER_LIFT
	local back = math.pi + lift * (1 - p) * (1 - p) - Tune.SPLAY * smooth(p)
	local along = 0
	for index, length in lengths do
		local middle = along + length / 2
		along += length
		local turned = math.min(math.max(middle - upper, 0) / radius, back)
		headings[index] = angle + curl * turned * (1 - open)
	end
end

-- The slack curve off the knot (Tune's SLACK_*), for the line at `angle` let go: from the handle's front, bent over
-- SLACK_KNOT studs to SLACK_LEAN off `down` toward the line, then one arc landing it flat on the floor (`floor` along
-- `down` from the knot), the rest lying on along it.
local function slack(angle: number, down: number, floor: number, lengths: { number }, headings: { number })
	local d = unwrap(down, angle)
	local forward = if angle >= d then 1 else -1
	-- The handle's front, as an angle off down toward the line.
	local handle = math.clamp((unwrap(0, d) - d) * forward, -0.5, math.pi * 0.75)
	local lean, knot = Tune.SLACK_LEAN, Tune.SLACK_KNOT
	-- How far the knot's bend drops (its angle off down turning evenly from the handle's to the lean), and the arc's
	-- radius that lands the lash flat on the floor from there: an arc from `lean` to level drops radius * (1 - sin).
	local knotDrop = if math.abs(handle - lean) > 1e-3
		then knot * (math.sin(handle) - math.sin(lean)) / (handle - lean)
		else knot * math.cos(lean)
	local level = 1 - math.sin(lean)
	local room = if floor == math.huge then Tune.SLACK_RADIUS * level else floor - Tune.FLOOR_LIFT - knotDrop
	local radius = math.max(room / level, Tune.SLACK_MIN_RADIUS)
	local along = 0
	for index, length in lengths do
		local middle = along + length / 2
		along += length
		local off = if middle < knot
			then handle + (lean - handle) * middle / knot
			else lean + math.min((middle - knot) / radius, math.pi / 2 - lean)
		headings[index] = d + forward * off
	end
end

-- Scratch: the slack shape under a fall.
local slackHeadings: { number } = {}

-- The line at `angle` let go, `flat` (0 to 1) of the way to lying flat: the part off the knot as long as it has
-- dropped (`knee` studs) taking the slack curve, the rest along the line tipping over toward level (the floor then
-- lays it down). Once flat, the line is the slack curve's own floor run, so the fall ends on the slack curve.
local function fallen(
	angle: number,
	down: number,
	floor: number,
	knee: number,
	flat: number,
	lengths: { number },
	headings: { number }
)
	slack(angle, down, floor, lengths, slackHeadings)
	local d = unwrap(down, angle)
	local forward = if angle >= d then 1 else -1
	local line = angle + (d + forward * math.pi / 2 - angle) * flat
	local along = 0
	for index, length in lengths do
		local middle = along + length / 2
		along += length
		local share = smooth((knee - middle) / Tune.KNEE_BEND + 0.5)
		headings[index] = line + (slackHeadings[index] - line) * share
	end
end

-- No joint under the floor: walking out from the knot, a stretch that would reach past `floor` (how far along the
-- plane's `down` the floor is) is turned away from down just enough to touch it, and one already on it lies along it,
-- on the side it was heading.
local function onFloor(down: number, floor: number, lengths: { number }, headings: { number })
	local limit = floor - Tune.FLOOR_LIFT
	if limit == math.huge or limit <= 0.05 then return end
	local depth = 0
	for index, length in lengths do
		local heading = headings[index]
		local off = unwrap(heading - down, 0)
		local reach = depth + length * math.cos(off)
		if reach <= limit then
			depth = reach
			continue
		end
		local touch = math.acos(math.clamp((limit - depth) / length, 0, 1))
		local turned = if off >= 0 then touch else -touch
		headings[index] = heading + turned - off
		depth += length * math.cos(touch)
	end
end

-- `headings`/`lengths` blended from `fromHeadings`/`fromLengths` by `share`, run down the lash (root first) by
-- STAGGER.
local function blend(
	share: number,
	fromHeadings: { number },
	fromLengths: { number },
	headings: { number },
	lengths: { number }
)
	local count = #headings
	for index = 1, count do
		local place = (index - 1) / math.max(count - 1, 1)
		local mine = smooth(share * (1 + Tune.STAGGER) - place * Tune.STAGGER)
		headings[index] = fromHeadings[index] + (headings[index] - fromHeadings[index]) * mine
		lengths[index] = fromLengths[index] + (lengths[index] - fromLengths[index]) * mine
	end
end

-- Scratch: each stretch's share wound into the coil, and the drape's headings.
local woundShares: { number } = {}
local drapeHeadings: { number } = {}

-- The drape's headings into drapeHeadings, along the unwound part of `lengths`: from `start` at the knot to `finish`
-- over `span` studs, dipping `dip` radians toward the `toDown` side between, then on at `finish`. Returns how far along
-- down (`d`) its end is from the knot.
local function drape(
	start: number,
	finish: number,
	toDown: number,
	span: number,
	dip: number,
	d: number,
	lengths: { number }
): number
	local along, depth = 0, 0
	for index, length in lengths do
		local unwound = length * (1 - woundShares[index])
		local share = math.min((along + unwound / 2) / span, 1)
		along += unwound
		local heading = start + (finish - start) * smooth(share) + toDown * dip * math.sin(math.pi * share)
		drapeHeadings[index] = heading
		depth += unwound * math.cos(heading - d)
	end
	return depth
end

-- The lash on the floor (`headings`, `lengths`) rolled `roll` (0 to 1) of the way into its coil, in place: that much
-- of its length from the end wound into the coil (its inside first), the coil sitting on the floor (`floor` along
-- `down` from the knot) heading `level` at its top and turning as each stretch winds on, so it rolls in, and the rest
-- draping off the hand onto it (`draped` of the way from the floor's shape), coming round to the handle's front as it
-- ends. Only the one stretch winding on is blended between the two shapes: headings blended staggered up the lash threw
-- the shapes' whole difference (two turns at the cracker) into the stretches where the stagger ran, as loops; and a
-- coil hung off the drape's last heading took its dip, swinging back under the hand and snapping out at the end
-- (2026-12-03).
local function rolledUp(
	rest: TRest,
	roll: number,
	draped: number,
	level: number,
	d: number,
	floor: number,
	headings: { number },
	lengths: { number }
)
	local count = #headings
	local start = rest.Headings[1]
	local finish = level + (start - level) * smooth((roll - 0.6) / 0.4)
	local toDown = if d < level then -1 else 1
	local rolled = rest.Length * roll
	local fromEnd = rest.Length
	local unrolled = 0
	-- The coil's rest heading where it meets the line, moving on through the stretch winding on.
	local anchor = start
	local isFrontFound = false
	for index = 1, count do
		local restLength = rest.Lengths[index]
		fromEnd -= restLength
		local wound = math.clamp((rolled - fromEnd) / restLength, 0, 1)
		woundShares[index] = wound
		lengths[index] += (restLength - lengths[index]) * wound
		unrolled += lengths[index] * (1 - wound)
		if wound > 0 and not isFrontFound then
			isFrontFound = true
			local before = if index > 1 then rest.Headings[index - 1] else rest.Headings[index]
			anchor = rest.Headings[index] + (before - rest.Headings[index]) * wound
		end
	end
	local turn = finish - anchor

	-- How deep the coil hangs under its top, so the drape lands it on the floor.
	local coilDepth, deepest = 0, 0
	for index, wound in woundShares do
		if wound <= 0 then continue end
		coilDepth += lengths[index] * wound * math.cos(rest.Headings[index] + turn - d)
		deepest = math.max(deepest, coilDepth)
	end
	local drop = floor - Tune.FLOOR_LIFT - deepest
	local span = if floor == math.huge
		then unrolled
		else math.clamp(drop * Tune.DRAPE_SPAN, math.min(Tune.DRAPE_LEAST, unrolled), unrolled)
	span = math.max(span, 1e-3)

	-- The dip that drops the drape onto the coil's top (its depth grows with the dip), found by halving to within
	-- 0.006 radians: all of it when the line is too short to reach.
	if drape(start, finish, toDown, span, Tune.DRAPE_DIP, d, lengths) > drop then
		local low, high = 0, Tune.DRAPE_DIP
		for _ = 1, 8 do
			local dip = (low + high) / 2
			if drape(start, finish, toDown, span, dip, d, lengths) > drop then
				high = dip
			else
				low = dip
			end
		end
		drape(start, finish, toDown, span, low, d, lengths)
	end

	local shift = unwrap(headings[1], start) - headings[1]
	for index = 1, count do
		local wound = woundShares[index]
		local floorHeading = headings[index] + shift
		local line = floorHeading + (drapeHeadings[index] - floorHeading) * draped
		headings[index] = line + (rest.Headings[index] + turn - line) * wound
	end
end

-- The lash after the crack, `after` seconds on, at full `reach`: shivering and falling into the slack curve, pulled
-- back in along the floor to its own length, rolling up into the coil from its end as it comes, then tucking in with
-- a wobble. Returns whether it is back in the coil.
local function landed(
	state: TState,
	rest: TRest,
	after: number,
	reach: number,
	angle: number,
	down: number,
	floor: number
): boolean
	local headings, lengths = state.Headings, state.Lengths
	local pull = math.max(after - Tune.SHIVER - Tune.FALL, 0) / Tune.PULL
	if pull >= 1 then
		local tucked = after - Tune.SHIVER - Tune.FALL - Tune.PULL
		if tucked >= Tune.COIL_SETTLE then return true end
		table.move(rest.Headings, 1, #rest.Headings, 1, headings)
		table.move(rest.Lengths, 1, #rest.Lengths, 1, lengths)
		local wobble = Tune.COIL_WOBBLE
			* math.exp(-tucked / Tune.COIL_WOBBLE_FADE)
			* math.sin(2 * math.pi * Tune.COIL_WOBBLE_RATE * tucked)
		local count = #headings
		for index = 1, count do
			headings[index] += wobble * index / count
		end
		return false
	end
	stretched(rest, reach + (rest.Length - reach) * smooth(pull / Tune.PULL_LENGTH), lengths)
	local falling = math.max(after - Tune.SHIVER, 0)
	local knee = 0.5 * Tune.FALL_GRAVITY * falling * falling
	fallen(angle, down, floor, knee, smooth(falling / Tune.FALL), lengths, headings)

	-- Swaying a little as it is pulled (coming in from none, going as it rolls up), and the shiver: a wave running back
	-- up from the cracker, fading. Both grow toward the cracker.
	local rolling = (pull - Tune.ROLL_FROM) / (1 - Tune.ROLL_FROM)
	local roll = smooth(rolling)
	local sway = Tune.SLACK_SWAY
		* smooth(pull * 4)
		* (1 - roll)
		* math.sin(state.Clock * Tune.SLACK_SWAY_RATE * 2 * math.pi)
	local fade = Tune.SHIVER_AMPLITUDE * math.exp(-after / Tune.SHIVER_FADE)
	local isShivering = fade >= 1e-3
	if sway ~= 0 or isShivering then
		local total = totalOf(lengths)
		local along = 0
		for index, length in lengths do
			local share = (along + length / 2) / total
			along += length
			local wave = if isShivering
				then fade * math.sin(2 * math.pi * (Tune.SHIVER_WAVES * share - Tune.SHIVER_RATE * after))
				else 0
			headings[index] += (sway + wave) * share
		end
	end

	-- Rolling up into the coil from its end while it is still coming in, along the floor into the hand.
	if roll <= 0 then return false end
	local d = unwrap(down, angle)
	local level = d + (if angle >= d then 1 else -1) * math.pi / 2
	local draped = smooth(rolling / Tune.ROLL_DRAPE)
	rolledUp(rest, roll, draped, level, d, floor, headings, lengths)
	return false
end

-- The lash now, before the floor: its headings and lengths in `state`. `distance` and `angle`: the target from the knot
-- in the lash's plane (studs, heading); `down`: the world's down as a heading in it.
local function stepLash(state: TState, rest: TRest, distance: number, angle: number, down: number, floor: number)
	local headings, lengths = state.Headings, state.Lengths
	local since = state.Clock - state.CrackAt
	local crack = state.BreakAfter
	local reach = math.max(distance, rest.Length)
	local top = crack * (Tune.WINDUP + Tune.HOLD)

	if since < top then
		-- Unrolling out of whatever it was and laying out behind, from the knot down, its end trailing.
		stretched(rest, rest.Length * Tune.WINDUP_STRETCH, lengths)
		thrown(0, curlOf(state), angle, lengths, headings)
		blend(since / top, state.FromHeadings, state.FromLengths, headings, lengths)
		return
	end
	if since < crack then
		local p = (since - top) / math.max(crack - top, 1e-3)
		local total = rest.Length * Tune.WINDUP_STRETCH + (reach - rest.Length * Tune.WINDUP_STRETCH) * p ^ 0.8
		stretched(rest, total, lengths)
		thrown(p ^ 1.4, curlOf(state), angle, lengths, headings)
		return
	end

	if not landed(state, rest, since - crack, reach, angle, down, floor) then return end
	table.move(rest.Headings, 1, #rest.Headings, 1, headings)
	table.move(rest.Lengths, 1, #rest.Lengths, 1, lengths)
end

-- One frame for the hand: `dt` seconds on, `target` the crack's target in torso space (the hand aims there). Then
-- StepLash, in the frame the whip is drawn in this frame.
function whipMotion.StepHand(state: TState, dt: number, target: Vector3)
	state.Clock += dt
	local hand, look = handTarget(state, target)

	-- The hand's spring, stepped finely so a long frame never flies off.
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	local rate = Tune.HAND_RATE
	for _ = 1, steps do
		state.HandSpeed += ((hand - state.Hand) * rate * rate - state.HandSpeed * 2 * Tune.HAND_DAMPING * rate) * h
		state.Hand += state.HandSpeed * h
	end
	local share = 1 - math.exp(-Tune.TURN_RATE * dt)
	local mixed = state.Look:Lerp(look, share)
	state.Look = if mixed.Magnitude > 1e-3 then mixed.Unit else look
end

-- One frame for the lash, after StepHand: `distance` and `angle` the crack's target from the knot in the lash's plane
-- as it is drawn this frame, `down` the world's down as a heading in that plane and `floor` how far along that down
-- the floor is from the knot (math.huge: none).
function whipMotion.StepLash(state: TState, rest: TRest, distance: number, angle: number, down: number, floor: number)
	stepLash(state, rest, distance, angle, down, floor)
	onFloor(down, floor, state.Lengths, state.Headings)
end

-- The held frame (torso space): on the palm, -Z along the handle's front, the lash's plane upright, or while a crack
-- is thrown on the throw's arc (rolled by its Roll about the line to the target).
function whipMotion.Held(state: TState): CFrame
	local z = -state.Look
	local since = state.Clock - state.CrackAt
	local wound = smooth(since / (state.BreakAfter * Tune.WINDUP))
	local roll = rollOf(state) * wound * (1 - smooth((since - state.BreakAfter) / Tune.RECOVER))
	local reference = if roll ~= 0
		then CFrame.fromAxisAngle(state.Line, roll):VectorToWorldSpace(Vector3.xAxis)
		else Vector3.xAxis
	local side = reference - z * z:Dot(reference)
	local x = if side.Magnitude > 1e-3 then side.Unit else z:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(state.Hand, x, z:Cross(x), z)
end

-- A point of torso space as first person draws it, in the view's space (+X right, +Y up, -Z ahead).
function whipMotion.FirstPerson(point: Vector3): Vector3
	return (point - Tune.FIRST_PERSON_EYE) * Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_SHIFT
end

-- First person's view-space point as torso space (the inverse of FirstPerson): where a target is aimed from there.
function whipMotion.FromFirstPerson(point: Vector3): Vector3
	return (point - Tune.FIRST_PERSON_SHIFT) / Tune.FIRST_PERSON_REACH + Tune.FIRST_PERSON_EYE
end

-- The held frame as first person draws it (view space): its palm moved, its turn kept, and at rest lifted into view.
function whipMotion.HeldFirstPerson(state: TState): CFrame
	local held = whipMotion.Held(state)
	local lift = calm(state)
	local at = whipMotion.FirstPerson(held.Position) + Tune.FIRST_PERSON_CALM * lift
	local turn = CFrame.Angles(
		Tune.FIRST_PERSON_CALM_PITCH * lift,
		Tune.FIRST_PERSON_CALM_YAW * lift,
		Tune.FIRST_PERSON_CALM_ROLL * lift
	)
	local tuck = Tune.FIRST_PERSON_TUCK * (1 - lift)
	return CFrame.new(at) * turn * held.Rotation * CFrame.Angles(tuck, 0, 0)
end

-- How lit the cracker is now (EmissiveStrength).
function whipMotion.Glow(state: TState): number
	local clock = state.Clock
	local glow = Tune.GLOW + Tune.GLOW_BREATH * math.sin(clock * Tune.GLOW_RATE * 2 * math.pi)
	if whipMotion.IsLashing(state) then
		glow += Tune.THROW_GLOW
	end
	local since = whipMotion.SinceBreak(state)
	if since >= 0 then
		glow += Tune.CRACK_GLOW * math.exp(-since / Tune.CRACK_GLOW_SECONDS)
	end
	return glow
end

return whipMotion
