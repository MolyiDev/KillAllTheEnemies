-- A body that runs like a bull instead of walking (BodyPoseController.Stampede: the Stampede movement): it hammers the
-- floor. A knee is carried up and hung a beat, then the foot is slammed down flat; the torso sinks hard over it and
-- comes up slowly, the head nodding after; standing, it stands wide and heaves, and paws the floor. The run's keys are
-- on the cycle (0 to 1: the right foot lands at 0, the left at a half), which turns with the root's own speed, each
-- foot on the floor going back as fast as the floor does. Read off the root's motion alone, which every client has for
-- every body; init writes the joints from what it leaves. Requires nothing, so a film or a check can run it on a
-- stand-in.
local Stampede = {}

local TAU = math.pi * 2

-- A curve through its keys: their times, their values and the slope at each (a Hermite's).
type TCurve = { Times: { number }, Values: { number }, Slopes: { number } }

-- A curve through `values` at `times`, carried through each key at its neighbours' slope (0 where it turns, so it never
-- swings past a key). A loop joins to itself (its last key is its first, a period later); else its ends leave and
-- arrive at `first` and `last`.
local function curve(times: { number }, values: { number }, isLoop: boolean?, first: number?, last: number?): TCurve
	local count = #times
	local slopes = table.create(count, 0)
	for index = 1, count do
		local before, after = index - 1, index + 1
		local wrapBefore, wrapAfter = 0, 0
		if index == 1 or index == count then
			if not isLoop then
				slopes[index] = (if index == 1 then first else last) or 0
				continue
			end
			before, after = count - 1, 2
			local period = times[count] - times[1]
			wrapBefore = if index == 1 then -period else 0
			wrapAfter = if index == count then period else 0
		end
		local into = (values[index] - values[before]) / (times[index] - times[before] - wrapBefore)
		local out = (values[after] - values[index]) / (times[after] + wrapAfter - times[index])
		slopes[index] = if into * out <= 0 then 0 else 2 * into * out / (into + out)
	end

	return { Times = times, Values = values, Slopes = slopes }
end

local function at(keyed: TCurve, t: number): number
	local times, values = keyed.Times, keyed.Values
	local count = #times
	if t <= times[1] then return values[1] end
	if t >= times[count] then return values[count] end
	local index = 1
	while times[index + 1] < t do
		index += 1
	end

	local span = times[index + 1] - times[index]
	local u = (t - times[index]) / span
	local u2 = u * u
	local u3 = u2 * u
	local slopes = keyed.Slopes
	return (2 * u3 - 3 * u2 + 1) * values[index]
		+ (u3 - 2 * u2 + u) * span * slopes[index]
		+ (3 * u2 - 2 * u3) * values[index + 1]
		+ (u3 - u2) * span * slopes[index + 1]
end

-- Distances are at an avatar's own size (grown with the body), angles radians, rates a second. A foot is where its
-- sole's middle is ahead of the root, how high its sole's lowest corner is over the floor, and its leg's swing (+ back).
local Tune = table.freeze({
	-- How far the stampede is in, the run and the air, and the held tool's calm, each eased toward its goal at its rate.
	SHARE_RATE = 8,
	RUN_RATE = 11,
	STOP_RATE = 8,
	AIR_RATE = 14,
	GROUND_RATE = 24,
	ARMED_RATE = 8,
	BACK_RATE = 8,
	-- Full speed (studs a second, the root's own eased at SPEED_RATE); slower than STAND_SPEED is standing. The cycle (two steps) turns CADENCE a second
	-- and CADENCE_SPEED more a stud a second: slow for its speed, and a longer stride rather than a quicker one past it.
	SPEED_REFERENCE = 22,
	STAND_SPEED = 1.5,
	CADENCE = 0.64,
	CADENCE_SPEED = 0.031,
	SPEED_RATE = 20,
	-- A foot lands REACH ahead of the root and leaves TRAIL behind it (REACH_SLOW of both from a crawl), on the floor
	-- the share of the cycle that takes it at the floor's own speed, held to PLANT_LEAST and PLANT_MOST.
	REACH = 1.6,
	TRAIL = 2.1,
	REACH_SLOW = 0.45,
	PLANT_LEAST = 0.27,
	PLANT_MOST = 0.5,
	-- The leg's swing as it lands and as it leaves: the reference run's (Animations.md 56), which leaves the floor with
	-- its top under the hip. Leaving at less, the top trails behind and the legs read as doing the splits.
	LAND_SWING = math.rad(-32),
	LEAVE_SWING = math.rad(55),
	-- Each foot this far out, the leg turned out from its hip (never slid off it: that opens a gap at the crotch),
	-- running and standing. Kicked up behind, up to KICK_OUT further out (from 0.4 of LEAVE_SWING to 1.4 of it), clear
	-- of a tail that hangs between the legs (Assets/effects/stampede/check_tail.py).
	RUN_OUT = 0,
	KICK_OUT = 0.15,
	STAND_OUT = 0.16,
	-- The torso's lean at full speed, LEAN_FAST more by FAST_SPEED; BACK_LEAN of it on a backpedal. A held tool keeps
	-- ARMED_LEAN of the lean, ARMED_TWIST of the twist and ARMED_ROLL of the roll: a gun rides a steadier chest.
	LEAN = math.rad(23),
	LEAN_FAST = math.rad(6),
	FAST_SPEED = 36,
	BACK_LEAN = 0.2,
	ARMED_LEAN = 0.6,
	ARMED_TWIST = 0.35,
	ARMED_ROLL = 0.6,
	-- The run's twist (the shoulder over the leading foot thrown back), roll and shift over the foot on the floor, at
	-- these places in the cycle.
	TWIST = math.rad(15),
	TWIST_AT = 0.02,
	ROLL = math.rad(6),
	ROLL_AT = 0.15,
	SWAY = 0.17,
	SWAY_AT = 0.12,
	-- The head is held level against the torso, hung HEAD_HANG low; it rolls back against the torso HEAD_ROLL, later.
	HEAD_HANG = math.rad(9),
	HEAD_ROLL = math.rad(3),
	HEAD_ROLL_AT = 0.24,
	-- The arms, each on its own beat and of its own size (right, left): swung ARM_SWING about ARM_MIDDLE, the shoulder
	-- carried ARM_CARRY with it, held ARM_OUT from the body and thrown ARM_JOLT further out by each landing.
	ARM_SWING = { math.rad(50), math.rad(44) },
	ARM_MIDDLE = math.rad(-8),
	ARM_AT = { 0.07, 0.6 },
	ARM_CARRY = 0.3,
	ARM_OUT = math.rad(15),
	ARM_JOLT = math.rad(7),
	-- Standing: hunched STAND_LEAN, sunk STAND_DROP between feet set apart (STAND_FEET ahead, right and left), breathing
	-- BREATH_RATE times a second (in quicker than out, by BREATH_CATCH): the chest heaved BREATH_LEAN and BREATH_LIFT, the arms pushed BREATH_ARMS out; its
	-- weight going from foot to foot (SHIFT, SHIFT_ROLL) at SHIFT_RATE.
	STAND_LEAN = math.rad(10),
	STAND_DROP = 0.16,
	STAND_FEET = { 0.24, -0.2 },
	-- A standing leg's swing for each stud its foot is ahead: from the foot most of the way to the hip.
	STAND_SWING = -0.45,
	STAND_HEAD = math.rad(7),
	STAND_ARMS = math.rad(-9),
	STAND_ARMS_OUT = math.rad(13),
	BREATH_RATE = 0.36,
	BREATH_CATCH = 0.22,
	BREATH_LEAN = math.rad(3.2),
	BREATH_LIFT = 0.07,
	BREATH_ARMS = math.rad(3.5),
	SHIFT = 0.07,
	SHIFT_ROLL = math.rad(1.3),
	SHIFT_RATE = 0.13,
	-- Pawing the floor: every PAW_EVERY seconds (least, most) of standing with empty hands.
	PAW_EVERY = { 5, 10 },
	PAW_SECONDS = 2.1,
	-- A paw sets its foot down softly, untold, until its stamp; its weight over the standing foot and its roll onto it.
	PAW_STAMP = 1.4,
	PAW_SWAY = 0.2,
	PAW_ROLL = math.rad(4),
	-- The jolt: what a landing and a stamp throw on the torso's drop, its lean and the head, three springs each slower
	-- than the last, so they peak one after the other. A fall's is DROP_PER_FALL a stud a second (spring speed) and the
	-- others' shares of it.
	DROP_FREQUENCY = 13,
	DROP_DAMPING = 0.5,
	DROP_MOST = 1.15,
	LEAN_FREQUENCY = 10.5,
	LEAN_DAMPING = 0.45,
	LEAN_MOST = 0.6,
	NOD_FREQUENCY = 9,
	NOD_DAMPING = 0.42,
	NOD_MOST = 0.5,
	DROP_PER_FALL = 0.42,
	FALL_LEAST = 14,
	FALL_MOST = 62,
	LEAN_PER_DROP = 0.32,
	NOD_PER_DROP = 0.24,
	-- The stamp a stop ends on, as a fall of this speed.
	STAMP_FALL = 13,
	-- In the air: off the floor by its Humanoid and rising faster than AIRBORNE_SPEED (a jump), or off it AIR_GRACE
	-- seconds. A run down stairs or over a slope's crest leaves the floor for a moment each step, and a slope or a stair
	-- climbs as fast as a jump: neither is the air. Up or down at AIR_SPEED is the whole rise's or fall's pose.
	AIRBORNE_SPEED = 8,
	AIR_GRACE = 0.2,
	AIR_SPEED = 42,
	-- The climb the pose reads is eased at CLIMB_RATE, and the torso and arms follow the legs into and out of the air at
	-- SWEEP_RATE: a landing stops the root in a frame, and they carry on down past it.
	CLIMB_RATE = 18,
	SWEEP_RATE = 13,
	-- A foot has left the floor over FOOT_UP and is down again under FOOT_DOWN. No step is told LAND_QUIET seconds after
	-- a landing, which is its own cue, nor STEP_QUIET after another: two feet down together are one stamp.
	FOOT_UP = 0.16,
	FOOT_DOWN = 0.03,
	LAND_QUIET = 0.16,
	STEP_QUIET = 0.1,
	-- How hard a step lands: STEP_LEAST from a crawl to 1 at full speed, and the stamp a stop or a paw ends on.
	STEP_LEAST = 0.4,
	STAMP = 0.9,
	-- A snort on setting off from a stand, at most one each SNORT_GAP.
	SNORT_SPEED = 12,
	SNORT_GAP = 3.5,
})

-- A foot through the air, from leaving the floor to landing (studs at the full stride): the heel flicked up behind
-- with the leg's top coming forward under the hip (the reference run's kick, Animations.md 56), the knee driven up
-- and hung high ahead, then slammed down flat. It leaves and meets the floor near the floor's own speed.
local SWING_TIMES = { 0, 0.13, 0.27, 0.4, 0.53, 0.66, 0.8, 0.92, 1 }
local SWING = table.freeze({
	Ahead = curve(SWING_TIMES, { -2.1, -2.4, -2.15, -1.85, -1.4, -0.35, 0.95, 1.68, 1.6 }, false, -6, -5),
	Height = curve(SWING_TIMES, { 0, 0.85, 1.25, 1.05, 0.5, 0.45, 0.62, 0.4, 0 }, false, 5, -6.5),
	Swing = curve(SWING_TIMES, {
		math.rad(55),
		math.rad(82),
		math.rad(98),
		math.rad(96),
		math.rad(72),
		math.rad(30),
		math.rad(-8),
		math.rad(-24),
		math.rad(-32),
	}, false, math.rad(235), math.rad(30)),
})

-- The torso over a step (0: a foot lands): how far it is sunk, carried ahead, leaned past its lean, and the head's nod,
-- which comes after. Down fast, up slowly, down again before the foot: the weight arrives with it.
local STEP_TIMES = { 0, 0.12, 0.27, 0.5, 0.74, 0.88, 1 }
local STEP = table.freeze({
	Drop = curve(STEP_TIMES, { 0.32, 0.52, 0.58, 0.38, 0.14, 0.15, 0.32 }, true),
	Ahead = curve(STEP_TIMES, { -0.38, -0.5, -0.54, -0.42, -0.3, -0.31, -0.38 }, true),
	Lean = curve(
		STEP_TIMES,
		{ math.rad(-2), math.rad(2), math.rad(6), math.rad(3), math.rad(-3), math.rad(-4), math.rad(-2) },
		true
	),
	Nod = curve(
		STEP_TIMES,
		{ math.rad(-3), math.rad(-2), math.rad(4), math.rad(9), math.rad(2), math.rad(-3), math.rad(-3) },
		true
	),
	Jolt = curve(STEP_TIMES, { 0.1, 0.6, 1, 0.45, 0.05, 0, 0.1 }, true),
})

-- Pawing the floor (seconds): the right foot set ahead and dragged back twice, lifted and stamped; the weight on the
-- left, the head down over it and tossed up at the end with a snort.
local PAW_TIMES = { 0, 0.26, 0.4, 0.58, 0.82, 0.95, 1.13, 1.38, 1.54, 2.1 }
local PAW = table.freeze({
	Ahead = curve(PAW_TIMES, { 0.24, 0.62, 0.85, -0.85, 0.55, 0.9, -0.95, 0.15, 0.24, 0.24 }),
	Height = curve(PAW_TIMES, { 0, 0.5, 0, 0, 0.45, 0, 0, 0.95, 0, 0 }),
	Swing = curve(PAW_TIMES, {
		-0.108,
		math.rad(-14),
		math.rad(-22),
		math.rad(20),
		math.rad(-8),
		math.rad(-23),
		math.rad(23),
		math.rad(-4),
		-0.108,
		-0.108,
	}),
	Share = curve({ 0, 0.3, 1.5, 2.1 }, { 0, 1, 0.8, 0 }),
	Nod = curve(
		{ 0, 0.35, 0.62, 0.8, 1.16, 1.42, 1.66, 2.1 },
		{ 0, math.rad(9), math.rad(17), math.rad(11), math.rad(19), math.rad(6), math.rad(-15), 0 }
	),
	Lean = curve({ 0, 0.35, 1.16, 1.5, 1.72, 2.1 }, { 0, math.rad(7), math.rad(10), math.rad(5), math.rad(-5), 0 }),
	-- Its cues: each drag, then the snort (the stamp is the foot's own landing).
	Cues = { { At = 0.42, Cue = "Paw" }, { At = 0.97, Cue = "Paw" }, { At = 1.6, Cue = "Snort" } },
})
-- A foot as it is posed: ahead of the root, over the floor, its leg's swing (+ back) and how far out.
type TFoot = { Ahead: number, Height: number, Swing: number, Out: number }

-- The air: each foot (right, left) tucked going up, one ahead and one behind, and reached down apart for the floor
-- coming down; then the torso's lean, its drop and the head's nod, and the arms swept up and out, held wide in a fall.
local AIR = table.freeze({
	Rise = {
		{ Ahead = 0.95, Height = 0.5, Swing = math.rad(-10), Out = 0.16 },
		{ Ahead = -1.15, Height = 0.5, Swing = math.rad(38), Out = 0.16 },
	} :: { TFoot },
	Fall = {
		{ Ahead = 0.6, Height = 0.175, Swing = math.rad(-14), Out = 0.28 },
		{ Ahead = -0.4, Height = 0.175, Swing = math.rad(12), Out = 0.28 },
	} :: { TFoot },
	-- How high a foot is tucked at the top, between the two, as a share of Rise's.
	TOP_TUCK = 0.35,
	LEAN = math.rad(5),
	LEAN_RISE = math.rad(14),
	LEAN_FALL = math.rad(-3),
	DROP_RISE = -0.12,
	DROP_FALL = 0.1,
	NOD_RISE = math.rad(-12),
	NOD_FALL = math.rad(13),
	ARM = math.rad(-8),
	ARM_RISE = math.rad(-48),
	ARM_FALL = math.rad(-22),
	OUT = math.rad(24),
	OUT_RISE = math.rad(22),
	OUT_FALL = math.rad(46),
	-- The left arm goes this much of the right's way: the two are never level.
	LEFT = 0.84,
})

export type TCue = "Step" | "Paw" | "Snort"

-- A body's spring: where it is and how fast it goes.
type TSpring = { Value: number, Speed: number }

export type TStampede = {
	-- How far it is in (0 to 1), eased toward Want.
	Want: number,
	Share: number,
	-- How much of the run, the air, a held tool's calm and a backpedal is in it.
	Run: number,
	Air: number,
	-- The torso's and arms' share of the air (after the legs'), and the climb as the pose reads it (-1 to 1).
	Sweep: number,
	Climb: number,
	Armed: number,
	Back: number,
	-- The cycle's place (0 to 1), and the clock its breath and weight go by (begun anywhere, so no two keep time).
	Phase: number,
	Clock: number,
	-- How fast it goes over the floor (studs a second). Times from here on are the Clock's.
	Speed: number,
	FallSpeed: number,
	-- When it was last on the floor.
	GroundedAt: number,
	IsAirborne: boolean,
	-- No step is told before this.
	QuietUntil: number,
	-- The jolt's springs.
	Drop: TSpring,
	Lean: TSpring,
	Nod: TSpring,
	-- Each foot (1 the right, 2 the left), whether it has been off the floor since it last landed.
	Feet: { TFoot },
	IsUp: { boolean },
	-- The paw: when the next is due and how far into one it is (seconds; nil: none).
	PawDue: number,
	Paw: number?,
	SnortAt: number,
	HasSetOff: boolean,
	Random: Random,
	-- What happened this frame: each cue, its foot (1 the right, 2 the left) and how hard (0 to 1).
	Cues: { TCue },
	CueFeet: { number },
	Strengths: { number },
	-- What is drawn, in the frame the legs walk in (-Z the way it goes): the torso about its middle (hips to chest), the
	-- head's nod (+ down) and roll on top of being held level, each leg's top and swing about its hip, each arm's slide
	-- and its turn in the root's level frame.
	Torso: CFrame,
	HeadNod: number,
	HeadRoll: number,
	Legs: { CFrame },
	ArmSlides: { Vector3 },
	Arms: { CFrame },
}

local function newFoot(): TFoot
	return { Ahead = 0, Height = 0, Swing = 0, Out = 0 }
end

local function newSpring(): TSpring
	return { Value = 0, Speed = 0 }
end

-- A stampede, its breath and its first paw begun at a place of its own by `seed`.
function Stampede.New(seed: number): TStampede
	local random = Random.new(seed)
	return {
		Want = 0,
		Share = 0,
		Run = 0,
		Air = 0,
		Sweep = 0,
		Climb = 0,
		Armed = 0,
		Back = 0,
		Phase = 0,
		Clock = random:NextNumber(0, 60),
		Speed = 0,
		FallSpeed = 0,
		GroundedAt = 0,
		IsAirborne = false,
		QuietUntil = -math.huge,
		Drop = newSpring(),
		Lean = newSpring(),
		Nod = newSpring(),
		Feet = { newFoot(), newFoot() },
		IsUp = { false, false },
		PawDue = random:NextNumber(Tune.PAW_EVERY[1], Tune.PAW_EVERY[2]) * 0.6,
		Paw = nil,
		SnortAt = -math.huge,
		HasSetOff = true,
		Random = random,
		Cues = {},
		CueFeet = {},
		Strengths = {},
		Torso = CFrame.identity,
		HeadNod = 0,
		HeadRoll = 0,
		Legs = { CFrame.identity, CFrame.identity },
		ArmSlides = { Vector3.zero, Vector3.zero },
		Arms = { CFrame.identity, CFrame.identity },
	}
end

local function ease(from: number, to: number, rate: number, dt: number): number
	local eased = from + (to - from) * (1 - math.exp(-rate * dt))
	return if math.abs(eased - to) < 1e-3 then to else eased
end

-- One step of `spring` back to rest (explicit Euler; the caller holds dt under 1/30), held to `most` either way.
local function settle(spring: TSpring, frequency: number, damping: number, most: number, dt: number)
	spring.Speed += (-frequency * frequency * spring.Value - 2 * damping * frequency * spring.Speed) * dt
	spring.Value = math.clamp(spring.Value + spring.Speed * dt, -most, most)
end

local function tell(stampede: TStampede, cue: TCue, foot: number, strength: number)
	table.insert(stampede.Cues, cue)
	table.insert(stampede.CueFeet, foot)
	table.insert(stampede.Strengths, strength)
end

-- A blow up through the feet, as of a fall of `fall` studs a second: the torso thrown down, its lean and the head after.
local function jolt(stampede: TStampede, fall: number)
	local speed = math.clamp(fall, 0, Tune.FALL_MOST) * Tune.DROP_PER_FALL
	stampede.Drop.Speed += speed
	stampede.Lean.Speed += speed * Tune.LEAN_PER_DROP
	stampede.Nod.Speed += speed * Tune.NOD_PER_DROP
end

-- `foot` at `phase` of its own cycle (0: it lands), on the floor the first `plant` of it, `reach` of the full stride.
local function stride(foot: TFoot, phase: number, plant: number, reach: number)
	if phase < plant then
		local u = phase / plant
		foot.Ahead = (Tune.REACH - (Tune.REACH + Tune.TRAIL) * u) * reach
		foot.Height = 0
		foot.Swing = (Tune.LAND_SWING + (Tune.LEAVE_SWING - Tune.LAND_SWING) * u) * reach
		return
	end

	local v = (phase - plant) / (1 - plant)
	foot.Ahead = at(SWING.Ahead, v) * reach
	foot.Height = at(SWING.Height, v) * (0.35 + 0.65 * reach)
	foot.Swing = at(SWING.Swing, v) * reach
end

-- `foot` moved `share` of the way to a foot at these.
local function toward(foot: TFoot, ahead: number, height: number, swing: number, out: number, share: number)
	foot.Ahead += (ahead - foot.Ahead) * share
	foot.Height += (height - foot.Height) * share
	foot.Swing += (swing - foot.Swing) * share
	foot.Out += (out - foot.Out) * share
end

-- The leg that stands `foot` there: its top slid up or down off its hip (that slide is R6's knee), hung from it at its
-- swing and turned out from it, so the foot goes out and the top stays under the hip.
local function legOf(foot: TFoot, side: number, scale: number): CFrame
	local sin, cos = math.sin(foot.Swing), math.cos(foot.Swing)
	-- Out is never under 0.
	local outSin = math.min(foot.Out / 2, 1)
	local outCos = math.sqrt(1 - outSin * outSin)
	-- A leg is 2 long, 1 deep and 1 wide, its hip 2 over the floor: its lowest corner is half its depth past its sole's
	-- middle, and turned out, its inner edge is lower than the middle by half its width.
	local up = foot.Height + 2 * outCos * cos + 0.5 * math.abs(sin) + 0.5 * outSin - 2
	local ahead = foot.Ahead + 2 * outCos * sin
	-- Angles turns about Z first: out in the leg's own frame, then swung.
	return CFrame.new(Vector3.new(0, up, -ahead) * scale) * CFrame.Angles(-foot.Swing, 0, math.asin(outSin) * side)
end

-- No paw now, and when the next is due.
local function restPaw(stampede: TStampede)
	stampede.Paw = nil
	stampede.PawDue = stampede.Random:NextNumber(Tune.PAW_EVERY[1], Tune.PAW_EVERY[2])
end

-- The paw's clock, and its cues, for a body standing with empty hands (`isStill`) or not: one it set off in the middle of
-- is let go, and the run's own blend takes the foot.
local function stepPaw(stampede: TStampede, isStill: boolean, dt: number)
	local since = stampede.Paw
	if not isStill then
		if since then restPaw(stampede) end
		stampede.PawDue = math.max(stampede.PawDue, Tune.PAW_EVERY[1])
		return
	end
	if not since then
		stampede.PawDue -= dt
		if stampede.PawDue <= 0 then stampede.Paw = 0 end
		return
	end

	local now = since + dt
	for _, cue in PAW.Cues do
		if since < cue.At and now >= cue.At then tell(stampede, cue.Cue :: TCue, 1, 1) end
	end
	if now < Tune.PAW_SECONDS then
		stampede.Paw = now
	else
		restPaw(stampede)
	end
end

-- Whether it is in the air, by its Humanoid (`isOffFloor`) and its climb (`rise`), and the jolt of coming down, by how
-- fast it fell.
local function stepAir(stampede: TStampede, rise: number, isOffFloor: boolean)
	local now = stampede.Clock
	if isOffFloor then
		stampede.FallSpeed = math.max(stampede.FallSpeed, -rise)
		if rise > Tune.AIRBORNE_SPEED or now - stampede.GroundedAt >= Tune.AIR_GRACE then stampede.IsAirborne = true end
		return
	end
	stampede.GroundedAt = now
	local fall = stampede.FallSpeed
	stampede.FallSpeed = 0
	if not stampede.IsAirborne then return end

	stampede.IsAirborne = false
	stampede.QuietUntil = now + Tune.LAND_QUIET
	if fall >= Tune.FALL_LEAST then jolt(stampede, fall) end
end

-- A snort on setting off from a stand.
local function stepSnort(stampede: TStampede)
	if stampede.Speed < Tune.STAND_SPEED then
		stampede.HasSetOff = false
		return
	end
	if stampede.HasSetOff or stampede.Speed < Tune.SNORT_SPEED then return end
	stampede.HasSetOff = true
	if stampede.Clock - stampede.SnortAt < Tune.SNORT_GAP then return end

	stampede.SnortAt = stampede.Clock
	tell(stampede, "Snort", 1, 0.7)
end

-- How near full speed it goes (0 to 1).
local function speedShareOf(stampede: TStampede): number
	return math.clamp(stampede.Speed / Tune.SPEED_REFERENCE, 0, 1)
end

-- Foot `index` (1 the right, 2 the left) come down is a step, however it got there: a stride, a stop's last one, a paw's
-- stamp.
local function stepFoot(stampede: TStampede, index: number, isMoving: boolean)
	local height = stampede.Feet[index].Height
	if height > Tune.FOOT_UP then
		stampede.IsUp[index] = true
		return
	end
	if height >= Tune.FOOT_DOWN or not stampede.IsUp[index] then return end
	stampede.IsUp[index] = false
	local pawing = stampede.Paw
	local isSoft = pawing ~= nil and pawing < Tune.PAW_STAMP
	if isSoft or stampede.Air > 0.5 or stampede.Clock < stampede.QuietUntil then return end

	stampede.QuietUntil = stampede.Clock + Tune.STEP_QUIET
	if isMoving then
		tell(stampede, "Step", index, Tune.STEP_LEAST + (1 - Tune.STEP_LEAST) * speedShareOf(stampede))
	else
		tell(stampede, "Step", index, Tune.STAMP)
		jolt(stampede, Tune.STAMP_FALL)
	end
end

-- The legs, on a body `scale` times an avatar's: standing (or pawing), then the run laid over it, then the air. A foot is
-- on the floor the first `plant` of its cycle, its stride `reach` of the full one.
local function poseLegs(stampede: TStampede, scale: number, isMoving: boolean, reach: number, plant: number)
	local run, air, pawing = stampede.Run, stampede.Air, stampede.Paw
	local rising, falling = math.max(stampede.Climb, 0), math.max(-stampede.Climb, 0)

	for index, foot in stampede.Feet do
		local ahead = Tune.STAND_FEET[index]
		local height, swing = 0, Tune.STAND_SWING * ahead
		if pawing and index == 1 then
			ahead, height, swing = at(PAW.Ahead, pawing), at(PAW.Height, pawing), at(PAW.Swing, pawing)
		end
		if run > 0 then
			stride(foot, (stampede.Phase + (index - 1) * 0.5) % 1, plant, reach)
			foot.Out = Tune.RUN_OUT + Tune.KICK_OUT * math.clamp(foot.Swing / Tune.LEAVE_SWING - 0.4, 0, 1)
		end
		toward(foot, ahead, height, swing, Tune.STAND_OUT, 1 - run)
		-- A stop stamps the foot it caught in the air down, ahead of the rest of the body coming to a stand.
		if run > 0 and not isMoving then
			foot.Height *= run * run
		end
		if air > 0 then
			local up, down = AIR.Rise[index], AIR.Fall[index]
			toward(
				foot,
				up.Ahead + (down.Ahead - up.Ahead) * falling,
				up.Height * (AIR.TOP_TUCK + (1 - AIR.TOP_TUCK) * rising),
				up.Swing + (down.Swing - up.Swing) * falling,
				up.Out + (down.Out - up.Out) * falling,
				air
			)
		end

		stepFoot(stampede, index, isMoving)
		stampede.Legs[index] = legOf(foot, if index == 1 then 1 else -1, scale)
	end
end

-- The torso, the head and the arms, the same way: standing, the run, the air, then the jolt over all of it.
local function poseBody(stampede: TStampede, scale: number)
	local run, sweep, armed, pawing = stampede.Run, stampede.Sweep, stampede.Armed, stampede.Paw
	local rising, falling = math.max(stampede.Climb, 0), math.max(-stampede.Climb, 0)
	local breathAt = stampede.Clock * TAU * Tune.BREATH_RATE
	local breath = math.sin(breathAt) + Tune.BREATH_CATCH * math.sin(breathAt * 2 + 0.6)
	local shift = math.sin(stampede.Clock * TAU * Tune.SHIFT_RATE)
	local calm = 1 - 0.5 * armed
	local pawShare = if pawing then at(PAW.Share, pawing) else 0
	-- The run's size, its place in the cycle and in the step, and how far a landing has thrown the arms (a beat late).
	local speedShare = speedShareOf(stampede)
	local amount = 0.4 + 0.6 * speedShare
	local cycle = stampede.Phase * TAU
	local step = (stampede.Phase * 2) % 1
	local late = at(STEP.Jolt, (step - 0.1) % 1) * amount
	local backed = 1 - (1 - Tune.BACK_LEAN) * stampede.Back

	local drop = Tune.STAND_DROP - breath * Tune.BREATH_LIFT * calm + 0.08 * pawShare
	local carried, twist = 0, 0
	local sway = shift * Tune.SHIFT - Tune.PAW_SWAY * pawShare
	local lean = (Tune.STAND_LEAN - breath * Tune.BREATH_LEAN) * calm + (if pawing then at(PAW.Lean, pawing) else 0)
	local roll = shift * Tune.SHIFT_ROLL - Tune.PAW_ROLL * pawShare
	local nod = Tune.STAND_HEAD * calm - breath * 0.02 + (if pawing then at(PAW.Nod, pawing) else 0)
	local headRoll = -shift * 0.02
	if run > 0 then
		local fast =
			math.clamp((stampede.Speed - Tune.SPEED_REFERENCE) / (Tune.FAST_SPEED - Tune.SPEED_REFERENCE), 0, 1)
		local runLean = (Tune.LEAN * (0.5 + 0.5 * speedShare) + Tune.LEAN_FAST * fast) * backed
		runLean *= 1 - (1 - Tune.ARMED_LEAN) * armed
		local runRoll = Tune.ROLL * math.cos(cycle - Tune.ROLL_AT * TAU) * (1 - (1 - Tune.ARMED_ROLL) * armed)
		local runTwist = -Tune.TWIST * math.cos(cycle - Tune.TWIST_AT * TAU) * (1 - (1 - Tune.ARMED_TWIST) * armed)
		drop += (at(STEP.Drop, step) * amount - drop) * run
		carried = at(STEP.Ahead, step) * amount * run
		sway += (Tune.SWAY * math.cos(cycle - Tune.SWAY_AT * TAU) * amount - sway) * run
		lean += (runLean + at(STEP.Lean, step) * amount - lean) * run
		roll += (runRoll * amount - roll) * run
		twist = runTwist * amount * run
		nod += (Tune.HEAD_HANG + at(STEP.Nod, step) * amount - nod) * run
		headRoll += (-Tune.HEAD_ROLL * math.cos(cycle - Tune.HEAD_ROLL_AT * TAU) * amount - headRoll) * run
	end
	if sweep > 0 then
		local airLean = (AIR.LEAN + AIR.LEAN_RISE * rising + AIR.LEAN_FALL * falling) * backed
		drop += (AIR.DROP_RISE * rising + AIR.DROP_FALL * falling - drop) * sweep
		carried *= 1 - sweep
		sway *= 1 - sweep
		lean += (airLean - lean) * sweep
		roll *= 1 - sweep
		twist *= 1 - 0.6 * sweep
		nod += (AIR.NOD_RISE * rising + AIR.NOD_FALL * falling - nod) * sweep
	end
	drop += stampede.Drop.Value
	lean += stampede.Lean.Value
	stampede.HeadNod = nod + stampede.Nod.Value
	stampede.HeadRoll = headRoll

	local hips = Vector3.new(0, -scale, 0)
	stampede.Torso = CFrame.new(Vector3.new(sway, -drop, -carried) * scale + hips)
		* CFrame.Angles(0, twist, 0)
		* CFrame.Angles(0, 0, -roll)
		* CFrame.Angles(-lean, 0, 0)
		* CFrame.new(-hips)

	for index, size in Tune.ARM_SWING do
		local swing = Tune.STAND_ARMS - breath * 0.02 + 0.1 * pawShare
		local out = Tune.STAND_ARMS_OUT + breath * Tune.BREATH_ARMS + 0.08 * pawShare
		local lift = breath * 0.03
		local back = 0
		if run > 0 then
			-- An arm hangs back a moment as the body drops away under it, then is dropped after it.
			local beat = math.cos(cycle - Tune.ARM_AT[index] * TAU) * amount
			swing += (Tune.ARM_MIDDLE + size * beat - swing) * run
			out += (Tune.ARM_OUT + Tune.ARM_JOLT * late - out) * run
			lift += (0.1 - 0.2 * late - lift) * run
			back = Tune.ARM_CARRY * beat * run
		end
		if sweep > 0 then
			local share = if index == 1 then 1 else AIR.LEFT
			swing += ((AIR.ARM + AIR.ARM_RISE * rising + AIR.ARM_FALL * falling) * share - swing) * sweep
			out += ((AIR.OUT + AIR.OUT_RISE * rising + AIR.OUT_FALL * falling) * share - out) * sweep
			back *= 1 - sweep
		end
		-- The jolt throws them down and out after the chest.
		out += math.abs(stampede.Nod.Value) * 0.7
		lift -= stampede.Drop.Value * 0.12
		stampede.ArmSlides[index] = Vector3.new(0, lift, back) * scale
		stampede.Arms[index] = CFrame.Angles(0, 0, if index == 1 then out else -out) * CFrame.Angles(-swing, 0, 0)
	end
end

-- The stampede `dt` seconds on (never 0), of a body `scale` times an avatar's size whose root goes at `velocity`, off
-- the floor or not (`isOffFloor`: its Humanoid Jumping or in Freefall), walking backwards or not (`isBack`) and
-- holding something or not (`isArmed`).
function Stampede.Step(
	stampede: TStampede,
	velocity: Vector3,
	isOffFloor: boolean,
	scale: number,
	isBack: boolean,
	isArmed: boolean,
	dt: number
)
	table.clear(stampede.Cues)
	table.clear(stampede.CueFeet)
	table.clear(stampede.Strengths)
	stampede.Share = ease(stampede.Share, stampede.Want, Tune.SHARE_RATE, dt)
	if stampede.Share <= 0 then return end

	stampede.Clock += dt
	local speed = ease(stampede.Speed, Vector3.new(velocity.X, 0, velocity.Z).Magnitude, Tune.SPEED_RATE, dt)
	stampede.Speed = speed
	stepAir(stampede, velocity.Y, isOffFloor)
	local isAirborne = stampede.IsAirborne
	local isMoving = speed > Tune.STAND_SPEED
	-- From a stand the cycle begins with a foot in the air, so the first thing a run does is stamp.
	if isMoving and stampede.Run <= 0 then stampede.Phase = if isBack then 0.1 else 0.82 end
	stampede.Run = ease(stampede.Run, if isMoving then 1 else 0, if isMoving then Tune.RUN_RATE else Tune.STOP_RATE, dt)
	stampede.Air =
		ease(stampede.Air, if isAirborne then 1 else 0, if isAirborne then Tune.AIR_RATE else Tune.GROUND_RATE, dt)
	stampede.Sweep = ease(stampede.Sweep, stampede.Air, Tune.SWEEP_RATE, dt)
	stampede.Climb = ease(stampede.Climb, math.clamp(velocity.Y / Tune.AIR_SPEED, -1, 1), Tune.CLIMB_RATE, dt)
	stampede.Armed = ease(stampede.Armed, if isArmed then 1 else 0, Tune.ARMED_RATE, dt)
	stampede.Back = ease(stampede.Back, if isBack then 1 else 0, Tune.BACK_RATE, dt)

	-- The cycle goes by the body's speed at its own size, so a giant's is slower, and backwards on a backpedal.
	local sizeRoot = math.sqrt(scale)
	local cadence = (Tune.CADENCE + Tune.CADENCE_SPEED * speed / sizeRoot) / sizeRoot
	if isMoving and not isAirborne then
		stampede.Phase = (stampede.Phase + cadence * dt * (if isBack then -1 else 1)) % 1
	end
	local reach = Tune.REACH_SLOW + (1 - Tune.REACH_SLOW) * speedShareOf(stampede)
	local long = (Tune.REACH + Tune.TRAIL) * reach * scale
	local plant = math.clamp(long * cadence / math.max(speed, 1), Tune.PLANT_LEAST, Tune.PLANT_MOST)

	stepSnort(stampede)
	settle(stampede.Drop, Tune.DROP_FREQUENCY, Tune.DROP_DAMPING, Tune.DROP_MOST, dt)
	settle(stampede.Lean, Tune.LEAN_FREQUENCY, Tune.LEAN_DAMPING, Tune.LEAN_MOST, dt)
	settle(stampede.Nod, Tune.NOD_FREQUENCY, Tune.NOD_DAMPING, Tune.NOD_MOST, dt)
	stepPaw(stampede, stampede.Run <= 0 and stampede.Air <= 0 and stampede.Armed <= 0, dt)
	poseLegs(stampede, scale, isMoving, reach, plant)
	poseBody(stampede, scale)
end

return Stampede
