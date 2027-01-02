-- How the Giant Slime moves: a jelly on springs, posed on its 30 bones each frame from what its body does (where it is,
-- how high it hops, what it swallows) and never from a clip, so a hop cut short, a wall or a gulp mid-air all come out of
-- the same motion. Its parts are chained: the hem goes, the middle follows, the crown trails that and the curl trails the
-- crown, each on a spring of its own. The poses it leans between are the ones it was designed in (slimePoses).
-- Space: the model's own (x its left, y up, z its front), studs at the model's own size. No engine object.
local giantSlimeFace = require(script.Parent.giantSlimeFace)
local slimePoses = require(script.Parent.slimePoses)
local springStep = require(script.Parent.springStep)

local giantSlimeMotion = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi

local Tune = table.freeze({
	-- Tall (above 0) and flat (below): sprung toward what it is doing, struck by its landings. About 2.3 swings a second at
	-- a reach of 9, four of them before it is still; a bigger slime is slower by the square root of its size.
	STRETCH_OMEGA = 14.5,
	STRETCH_DAMP = 0.17,
	-- It stretches with its speed up or down (studs a second), sits this flat on the floor between hops, and a landing
	-- flattens it by this much a stud a second.
	STRETCH_SPEED = 0.017,
	SIT = -0.3,
	SQUASH_KICK = 0.36,
	FLATTEST = -1.12,
	TALLEST = 0.78,
	-- The crown after the hem, the curl after the crown: how stiff, how damped, and the most each trails (studs).
	CROWN_OMEGA = 12,
	CROWN_DAMP = 0.26,
	CROWN_MOST = 3.4,
	CURL_OMEGA = 9,
	CURL_DAMP = 0.2,
	CURL_MOST = 3.6,
	-- How much of the crown's trail each level leans by (radians for a stud).
	LEAN_LOW = 0.022,
	LEAN_MID = 0.034,
	LEAN_TOP = 0.045,
	LEAN_PEAK = 0.15,
	LEAN_CURL = 0.2,
	-- It turns onto its way: the face first, the body on a softer spring after it.
	YAW_OMEGA = 8,
	YAW_DAMP = 0.62,
	FACE_LEAD = 0.34,
	FACE_MOST = math.rad(22),
	-- Each side's bulge.
	SIDE_OMEGA = 17,
	SIDE_DAMP = 0.2,
	FOOT_SHARE = 0.8,
	-- What a swallowed body knocks a side out by (studs a second), all of them at once at most.
	GULP_KICK = 15,
	GULP_MOST = 34,
	-- Full, it is rounder by this share of its Swollen pose; swelling to burst it goes past it.
	FULL_ROUND = 0.4,
	SWELL_ROUND = 1.55,
	-- It breathes when it is still.
	BREATH = 0.09,
	BREATH_HZ = 0.55,
	-- The tremble before the burst: faster and wider to the end (studs, a second).
	TREMBLE = 0.85,
	TREMBLE_HZ = 13,
	-- As it swells it throbs, each beat bigger and sooner than the last: this many, this far past round.
	THROBS = 3.5,
	THROB = 0.75,
	-- The face's own springs.
	FACE_OMEGA = 24,
	FACE_DAMP = 0.62,
	BLINK_SECONDS = 0.13,
	BLINK_MIN = 1.6,
	BLINK_MOST = 4,
	-- A gulp: the mouth shut and the eyes squeezed for this long after the last body went in.
	GULP_SECONDS = 0.3,
	-- Each gulp is seen to go up it: a bulge from its hem to its curl over WAVE_SECONDS, at most WAVES at once, no closer than
	-- WAVE_GAP. How far it stands out at the foot's ring, the belly's, and up at the crown (studs, for a clump of one).
	WAVE_SECONDS = 0.55,
	WAVE_GAP = 0.13,
	WAVES = 3,
	WAVE_WIDE = 0.27,
	WAVE_FOOT = 1.0,
	WAVE_SIDE = 1.5,
	WAVE_UP = 1.1,
	WAVE_MOST = 1.8,
	-- Something thrown out of its mouth: open this long, and the kick back.
	SPIT_SECONDS = 0.22,
	SPIT_KICK = 13,
	SURPRISE_SECONDS = 0.75,
	-- How far a cheek stands out of the body its sides make, at most (studs of the model).
	CHEEK_PROUD = 0.3,
	-- Its lower lip at rest (how high, how far out), how much of the jaw's drop it takes, how near the floor it may come,
	-- and how much of that drop gives way first (studs of the model).
	LIP = 1.95,
	LIP_OUT = 6.8,
	LIP_JAW = 0.95,
	LIP_LEAST = 0.45,
	JAW_GIVES = 0.6,
	-- A body put somewhere (not moved there) starts still.
	JUMP = 14,
})

local SIDES = table.freeze({
	{ Side = "Side_F", Foot = "Foot_F", Way = Vector3.zAxis },
	{ Side = "Side_B", Foot = "Foot_B", Way = -Vector3.zAxis },
	{ Side = "Side_L", Foot = "Foot_L", Way = Vector3.xAxis },
	{ Side = "Side_R", Foot = "Foot_R", Way = -Vector3.xAxis },
})
-- What the face moves by itself, never as part of a body's pose.
local FACE_BONES: { [string]: true } = table.freeze({
	LipU = true,
	Jaw = true,
	MouthL = true,
	MouthR = true,
	Throat = true,
	EyeL_Up = true,
	EyeL_Low = true,
	EyeR_Up = true,
	EyeR_Low = true,
})

-- Where its cheeks rest.
local CHEEKS: { [string]: Vector3 } = table.freeze({
	CheekL = Vector3.new(5.1, 3, 4.7),
	CheekR = Vector3.new(-5.1, 3, 4.7),
})

type TParts = { [string]: { Move: Vector3, Turn: Vector3 } }

-- A pose's bones as a move and a turn (its axis times its angle), which add up where CFrames do not.
local function partsOf(pose: { [string]: CFrame }, wantsFace: boolean): TParts
	local parts: TParts = {}
	for bone, frame in pose do
		if (FACE_BONES[bone] == true) ~= wantsFace then continue end
		local axis, angle = frame:ToAxisAngle()
		parts[bone] = { Move = frame.Position, Turn = if angle > 1e-4 then axis * angle else Vector3.zero }
	end
	return parts
end

local Giant = slimePoses.Giant
local FALL, LAND, WIDE = partsOf(Giant.Fall, false), partsOf(Giant.Land, false), partsOf(Giant.Wide, false)
local GULP, SWOLLEN = partsOf(Giant.Gulp, false), partsOf(Giant.Swollen, false)
local OPEN = partsOf(Giant.Wide, true)

export type TMood = "Riding" | "Falling" | "Swelling"

export type TMotion = {
	Moves: { [string]: Vector3 },
	Turns: { [string]: Vector3 },
	-- Where it faces (radians about up, 0 its front along +Z), and how fast it turns.
	Yaw: number,
	YawSpeed: number,
	Stretch: number,
	StretchSpeed: number,
	-- Where its crown and its curl are over the floor (world, flat), trailing.
	At: Vector3,
	Crown: Vector3,
	CrownSpeed: Vector3,
	Curl: Vector3,
	CurlSpeed: Vector3,
	Sides: { number },
	SideSpeeds: { number },
	Hop: number,
	HopSpeed: number,
	Round: number,
	RoundSpeed: number,
	-- The face: how open its mouth is, how squeezed its eyes, how high they are.
	Open: number,
	OpenSpeed: number,
	Squeeze: number,
	SqueezeSpeed: number,
	Lift: number,
	LiftSpeed: number,
	Mood: TMood,
	-- Its own clock (seconds), and what it last did on it.
	Clock: number,
	GulpedAt: number,
	Waves: { { At: number, Size: number } },
	SurprisedAt: number,
	SpatAt: number,
	BlinkAt: number,
	SwelledAt: number,
	SwellSeconds: number,
	IsDown: boolean,
	HasFilled: boolean,
	Random: Random,
}

-- What the body does this frame: its middle on the floor, how high it is over it, the way it wants to face (nil: as it
-- is), how big it is drawn (times the model), how full (0 to 1), whether food is right in front, how far a wall presses
-- each side in (F, B, L, R, studs of the world; nil none), and the tallest it may stand (a share of its height).
export type TInput = {
	At: Vector3,
	Hop: number,
	Way: Vector3?,
	Scale: number,
	Full: number,
	IsHungry: boolean,
	-- It looks back at whoever watches: its eyes wide.
	IsGlancing: boolean,
	Pressed: { number }?,
	Room: number,
	-- How far its tip is held down for a roof, in the model's studs.
	Duck: number,
}

function giantSlimeMotion.New(at: Vector3, way: Vector3, mood: TMood, seed: number): TMotion
	local random = Random.new(seed)
	return {
		Moves = {},
		Turns = {},
		Yaw = math.atan2(way.X, way.Z),
		YawSpeed = 0,
		Stretch = if mood == "Falling" then 0.7 else 0,
		StretchSpeed = 0,
		At = at * FLAT,
		Crown = at * FLAT,
		CrownSpeed = Vector3.zero,
		Curl = at * FLAT,
		CurlSpeed = Vector3.zero,
		Sides = { 0, 0, 0, 0 },
		SideSpeeds = { 0, 0, 0, 0 },
		Hop = 0,
		HopSpeed = 0,
		Round = 0,
		RoundSpeed = 0,
		Open = 0,
		OpenSpeed = 0,
		Squeeze = 0,
		SqueezeSpeed = 0,
		Lift = 0,
		LiftSpeed = 0,
		Mood = mood,
		Clock = 0,
		GulpedAt = -math.huge,
		Waves = {},
		SurprisedAt = -math.huge,
		SpatAt = -math.huge,
		BlinkAt = random:NextNumber(0.8, Tune.BLINK_MOST),
		SwelledAt = -math.huge,
		SwellSeconds = 1,
		IsDown = mood ~= "Falling",
		HasFilled = false,
		Random = random,
	}
end

-- Struck down on the floor at `speed` studs a second.
function giantSlimeMotion.Land(motion: TMotion, speed: number)
	motion.StretchSpeed -= speed * Tune.SQUASH_KICK
	for index in SIDES do
		motion.SideSpeeds[index] += speed * 0.08
	end
end

-- `count` bodies went in from `way` (flat, world; its front when nil): that side is knocked out, the rest wobble after.
function giantSlimeMotion.Gulp(motion: TMotion, way: Vector3?, count: number)
	motion.GulpedAt = motion.Clock
	local waves = motion.Waves
	local last = waves[#waves]
	if not last or motion.Clock - last.At >= Tune.WAVE_GAP then
		if #waves >= Tune.WAVES then table.remove(waves, 1) end
		table.insert(waves, { At = motion.Clock, Size = math.min(count ^ 0.4, Tune.WAVE_MOST) })
	end
	local kick = math.min(Tune.GULP_KICK * math.sqrt(count), Tune.GULP_MOST)
	local cos, sin = math.cos(motion.Yaw), math.sin(motion.Yaw)
	local side = if way and way.Magnitude > 1e-3 then way.Unit else Vector3.new(sin, 0, cos)
	local out = Vector3.new(side.X * cos - side.Z * sin, 0, side.X * sin + side.Z * cos)
	for index, each in SIDES do
		motion.SideSpeeds[index] += kick * (0.3 + 0.7 * math.max(out:Dot(each.Way), 0))
	end
	motion.StretchSpeed += kick * 0.12
end

-- It ran into something: thrown back along `away`, its crown going on into it.
function giantSlimeMotion.Bump(motion: TMotion, away: Vector3, speed: number)
	local flat = away * FLAT
	if flat.Magnitude < 1e-3 then return end
	motion.CrownSpeed -= flat.Unit * speed
	motion.StretchSpeed -= speed * 0.16
	motion.SurprisedAt = motion.Clock
end

-- It throws something out of its mouth.
function giantSlimeMotion.Spit(motion: TMotion)
	motion.SpatAt = motion.Clock
	motion.SideSpeeds[1] -= Tune.SPIT_KICK
	motion.CrownSpeed -= Vector3.new(math.sin(motion.Yaw), 0, math.cos(motion.Yaw)) * Tune.SPIT_KICK
end

-- It is full: it swells for `seconds`.
function giantSlimeMotion.Swell(motion: TMotion, seconds: number)
	motion.Mood = "Swelling"
	motion.SwelledAt = motion.Clock
	motion.SwellSeconds = seconds
end

-- How far through its swelling it is, 0 to 1.
function giantSlimeMotion.Swelled(motion: TMotion): number
	if motion.Mood ~= "Swelling" then return 0 end
	return math.clamp((motion.Clock - motion.SwelledAt) / motion.SwellSeconds, 0, 1)
end

local function held(value: Vector3, most: number): Vector3
	local long = value.Magnitude
	return if long > most then value * (most / long) else value
end

-- How much of the gulps on their way up it is at `high` (0 its hem, 1 its tip).
local function waveAt(motion: TMotion, high: number): number
	local most = 0
	for _, wave in motion.Waves do
		-- From under it to clear past its tip, so each comes in and goes out from nothing.
		local at = (motion.Clock - wave.At) / Tune.WAVE_SECONDS * (1 + 2 * Tune.WAVE_WIDE) - Tune.WAVE_WIDE
		local off = math.abs(high - at) / Tune.WAVE_WIDE
		if off >= 1 then continue end
		most = math.max(most, wave.Size * (0.5 + 0.5 * math.cos(off * math.pi)))
	end
	return most
end

local function add(motion: TMotion, parts: TParts, share: number)
	if math.abs(share) < 1e-3 then return end
	local moves, turns = motion.Moves, motion.Turns
	for bone, part in parts do
		moves[bone] = (moves[bone] or Vector3.zero) + part.Move * share
		turns[bone] = (turns[bone] or Vector3.zero) + part.Turn * share
	end
end

-- What its face wants now: its mouth's opening, its eyes' squeeze and lift.
local function expression(motion: TMotion, input: TInput, vertical: number): (number, number, number)
	local clock = motion.Clock
	local swelled = giantSlimeMotion.Swelled(motion)
	if motion.Mood == "Swelling" then
		-- Holding it in with all it has, then it cannot: the eyes fly open.
		if swelled < 0.6 then return -0.05, 0.92, 0.1 end
		return 0.2, 0, 0.55
	end
	if motion.Mood == "Falling" then return 0.55, 0, 0.35 end

	if clock - motion.SpatAt < Tune.SPIT_SECONDS then return 0.62, 0.3, 0.1 end
	local sinceGulp = clock - motion.GulpedAt
	if sinceGulp < Tune.GULP_SECONDS then return -0.06, 1, 0.2 end
	if clock - motion.SurprisedAt < Tune.SURPRISE_SECONDS then return 0.22, 0, 0.6 end
	if input.IsGlancing then return 0.3, 0, 0.3 end
	if input.IsHungry then return 0.95, 0, 0.1 end
	-- Hopping: a cheer in the air, a squint on the floor.
	local flat = math.max(-motion.Stretch - 0.35, 0)
	local cheer = if input.Hop > 0.3 then math.clamp(0.28 + vertical * 0.006, 0.12, 0.5) else 0.08
	local squeeze = math.min(flat * 0.9, 0.75)
	if clock >= motion.BlinkAt then
		squeeze = 1
		if clock >= motion.BlinkAt + Tune.BLINK_SECONDS then
			motion.BlinkAt = clock + motion.Random:NextNumber(Tune.BLINK_MIN, Tune.BLINK_MOST)
		end
	end
	return cheer, squeeze, if input.Hop > 0.3 then 0.15 else 0
end

-- One frame: the springs, then every bone they move (Moves, Turns).
function giantSlimeMotion.Step(motion: TMotion, input: TInput, dt: number)
	if dt <= 0 then return end
	motion.Clock += dt
	local scale = math.max(input.Scale, 0.05)
	-- Bigger is slower.
	local slow = 1 / math.sqrt(math.max(scale / 1.25, 0.3))
	local at = input.At * FLAT
	if (at - motion.At).Magnitude > Tune.JUMP then
		motion.Crown, motion.CrownSpeed = at, Vector3.zero
		motion.Curl, motion.CurlSpeed = at, Vector3.zero
	end
	motion.At = at

	-- Up and down: how fast it rises or falls, and the floor meeting it.
	local rise = (input.Hop - motion.Hop) / dt
	local wasUp = motion.Hop > 0.05
	local fell = -math.min(motion.HopSpeed, 0)
	motion.Hop = input.Hop
	motion.HopSpeed = rise
	if wasUp and input.Hop <= 0.05 and motion.IsDown then giantSlimeMotion.Land(motion, math.min(fell, 60)) end
	if not motion.IsDown and motion.Mood ~= "Falling" then motion.IsDown = true end

	local isUp = input.Hop > 0.05
	local want = if motion.Mood == "Falling"
		then 0.95
		elseif isUp then math.min(math.abs(rise) * Tune.STRETCH_SPEED, 0.6) - 0.08
		else Tune.SIT
	if motion.Mood == "Swelling" then want = 0.12 end
	if not isUp and motion.Mood == "Riding" then
		want += math.sin(motion.Clock * TAU * Tune.BREATH_HZ) * Tune.BREATH
	end
	motion.Stretch, motion.StretchSpeed =
		springStep(motion.Stretch, motion.StretchSpeed, want, Tune.STRETCH_OMEGA * slow, Tune.STRETCH_DAMP, dt)
	-- A roof lays it down: flat enough to pass under it.
	local tallest = math.min(Tune.TALLEST, 1.2 - (1 - math.clamp(input.Room, 0, 1)) * 5.8)
	if motion.Stretch > tallest then
		motion.Stretch = math.max(tallest, Tune.FLATTEST)
		motion.StretchSpeed = math.min(motion.StretchSpeed, 0)
	elseif motion.Stretch < Tune.FLATTEST then
		motion.Stretch = Tune.FLATTEST
		motion.StretchSpeed = math.max(motion.StretchSpeed, 0)
	end

	-- The crown after the hem, the curl after the crown.
	motion.Crown, motion.CrownSpeed =
		springStep(motion.Crown, motion.CrownSpeed, at, Tune.CROWN_OMEGA * slow, Tune.CROWN_DAMP, dt)
	motion.Crown = at + held(motion.Crown - at, Tune.CROWN_MOST * scale)
	motion.Curl, motion.CurlSpeed =
		springStep(motion.Curl, motion.CurlSpeed, motion.Crown, Tune.CURL_OMEGA * slow, Tune.CURL_DAMP, dt)
	motion.Curl = motion.Crown + held(motion.Curl - motion.Crown, Tune.CURL_MOST * scale)

	-- Its turn, the face ahead of the body.
	local way = input.Way
	local lead = 0
	if way and way.Magnitude > 1e-3 then
		local off = (math.atan2(way.X, way.Z) - motion.Yaw + math.pi) % TAU - math.pi
		local yaw, speed =
			springStep(motion.Yaw, motion.YawSpeed, motion.Yaw + off, Tune.YAW_OMEGA * slow, Tune.YAW_DAMP, dt)
		motion.Yaw, motion.YawSpeed = yaw, speed
		lead = math.clamp(off * Tune.FACE_LEAD, -Tune.FACE_MOST, Tune.FACE_MOST)
	else
		motion.YawSpeed *= math.exp(-6 * dt)
		motion.Yaw += motion.YawSpeed * dt
	end

	-- How round it is.
	local swelled = giantSlimeMotion.Swelled(motion)
	local round = input.Full * Tune.FULL_ROUND
	if motion.Mood == "Swelling" then
		local throb = math.sin(TAU * Tune.THROBS * swelled * swelled) * swelled * Tune.THROB
		round = 0.5 + (Tune.SWELL_ROUND - 0.5) * swelled * swelled + throb
	end
	motion.Round, motion.RoundSpeed = springStep(motion.Round, motion.RoundSpeed, round, 13 * slow, 0.3, dt)

	-- It notices how full it is, once.
	if not motion.HasFilled and input.Full > 0.5 then
		motion.HasFilled = true
		motion.SurprisedAt = motion.Clock + Tune.GULP_SECONDS
	end
	local open, squeeze, lift = expression(motion, input, rise)
	motion.Open, motion.OpenSpeed = springStep(motion.Open, motion.OpenSpeed, open, Tune.FACE_OMEGA, Tune.FACE_DAMP, dt)
	motion.Squeeze, motion.SqueezeSpeed =
		springStep(motion.Squeeze, motion.SqueezeSpeed, squeeze, Tune.FACE_OMEGA * 1.4, 0.9, dt)
	motion.Lift, motion.LiftSpeed =
		springStep(motion.Lift, motion.LiftSpeed, lift, Tune.FACE_OMEGA * 0.7, Tune.FACE_DAMP, dt)

	-- The bones.
	local moves, turns = motion.Moves, motion.Turns
	table.clear(moves)
	table.clear(turns)
	local stretch = motion.Stretch
	if stretch > 0 then
		add(motion, FALL, stretch)
	else
		add(motion, LAND, -stretch)
	end
	add(motion, SWOLLEN, motion.Round)
	local wide = math.clamp(motion.Open, 0, 1.05)
	add(motion, WIDE, wide * wide)
	add(motion, GULP, math.clamp(motion.Squeeze - 0.6, 0, 0.4) * 0.8)

	-- Leaning after itself, in its own space.
	local cos, sin = math.cos(motion.Yaw), math.sin(motion.Yaw)
	local function toSelf(offset: Vector3): Vector3
		return Vector3.new(offset.X * cos - offset.Z * sin, 0, offset.X * sin + offset.Z * cos) / scale
	end
	local crown = toSelf(motion.Crown - at)
	local curl = toSelf(motion.Curl - motion.Crown)
	local tip = Vector3.new(crown.Z, 0, -crown.X)
	local whip = Vector3.new(curl.Z, 0, -curl.X)
	local function turn(bone: string, by: Vector3)
		turns[bone] = (turns[bone] or Vector3.zero) + by
	end
	local function move(bone: string, by: Vector3)
		moves[bone] = (moves[bone] or Vector3.zero) + by
	end
	turn("Low", tip * Tune.LEAN_LOW)
	-- The face looks ahead by the whole of it twisting over its foot: turned alone it would slide over the jelly.
	turn("Mid", tip * Tune.LEAN_MID + UP * lead)
	turn("Top", tip * Tune.LEAN_TOP)
	turn("Peak1", whip * Tune.LEAN_PEAK)
	turn("Peak2", whip * Tune.LEAN_CURL)
	turn("Drip", whip * Tune.LEAN_CURL)
	-- The gulps going up it.
	local waves = motion.Waves
	if waves[1] and motion.Clock - waves[1].At > Tune.WAVE_SECONDS then table.remove(waves, 1) end
	local footWave, sideWave = 0, 0
	if waves[1] then
		footWave, sideWave = waveAt(motion, 0.05) * Tune.WAVE_FOOT, waveAt(motion, 0.42) * Tune.WAVE_SIDE
		move("Top", UP * waveAt(motion, 0.72) * Tune.WAVE_UP)
		move("Peak1", UP * waveAt(motion, 0.88) * Tune.WAVE_UP * 0.6)
		move("Peak2", UP * waveAt(motion, 1) * Tune.WAVE_UP * 0.6)
	end

	-- The sides, pressed in by a wall or knocked out by a gulp, and all of it trembling at the end.
	local pressed = input.Pressed
	local shake = Tune.TREMBLE * swelled * swelled
	local beat = motion.Clock * TAU * Tune.TREMBLE_HZ
	local twist, straight = math.sin(lead), math.cos(lead)
	for index, each in SIDES do
		local target = if pressed then -pressed[index] / scale else 0
		local out, speed = springStep(
			motion.Sides[index],
			motion.SideSpeeds[index],
			target,
			Tune.SIDE_OMEGA * slow,
			Tune.SIDE_DAMP,
			dt
		)
		out = math.clamp(out, -5, 1.5)
		motion.Sides[index], motion.SideSpeeds[index] = out, speed
		local quiver = math.sin(beat + index * 1.9) * shake
		move(each.Foot, each.Way * (out * Tune.FOOT_SHARE + footWave + quiver * 0.5))
		out += sideWave
		-- The middle is twisted, a wall is not.
		move(
			each.Side,
			Vector3.new(each.Way.X * straight - each.Way.Z * twist, 0, each.Way.X * twist + each.Way.Z * straight)
				* (out + quiver)
		)
		-- The face stays on the skin its side carries.
		if index ~= 1 then continue end
		move("Mouth", each.Way * out * 0.92)
		move("EyeL", each.Way * out * 0.72)
		move("EyeR", each.Way * out * 0.72)
		move("CheekL", each.Way * out * 0.6)
		move("CheekR", each.Way * out * 0.6)
	end
	if shake > 0 then
		move("Top", Vector3.new(math.sin(beat * 1.13) * shake, math.cos(beat * 0.91) * shake * 0.6, 0))
	end

	-- Its tip ducks under a roof.
	local duck = input.Duck
	if duck > 0 then
		move("Top", UP * -duck * 0.35)
		move("Peak1", UP * -duck * 0.35)
		move("Peak2", UP * -duck * 0.3)
	end

	-- The face.
	local lifted = Vector3.new(0, motion.Lift, -motion.Lift * 0.4)
	move("EyeL", lifted)
	move("EyeR", lifted)
	for bone, part in OPEN do
		moves[bone] = part.Move * math.clamp(motion.Open, -0.08, 1.06)
	end
	-- Its cheeks stay on the body its sides make: pushed out by the mouth and by a landing at once they were two spikes.
	for bone, joint in CHEEKS do
		local stands = (joint + (moves[bone] or Vector3.zero)) * FLAT
		local far = stands.Magnitude
		local out = stands / far
		local front, side = moves.Side_F, if out.X > 0 then moves.Side_L else moves.Side_R
		local most = (joint * FLAT).Magnitude
			+ Tune.CHEEK_PROUD
			+ math.max(front:Dot(out) * out.Z, 0)
			+ math.max(side:Dot(out) * math.abs(out.X), 0)
		if far > most then
			moves[bone] -= out * (far - most)
		end
	end
	-- Flat with its mouth open, its lower lip stays over the floor: the jaw drops less, and what is left lifts the mouth.
	local jaw, mouth = moves.Jaw, moves.Mouth
	local lifts = mouth + (moves.Low or Vector3.zero) + (moves.Mid or Vector3.zero)
	local nod = (turns.Low or Vector3.zero) + (turns.Mid or Vector3.zero)
	local lip = Tune.LIP + lifts.Y - nod.X * Tune.LIP_OUT
	local under = Tune.LIP_LEAST - lip - jaw.Y * Tune.LIP_JAW
	if under > 0 then
		local less = math.min(under, math.max(-jaw.Y, 0) * Tune.JAW_GIVES)
		moves.Jaw = jaw + UP * less
		moves.Mouth = mouth + UP * (under - less)
	end
	-- Its eyes last, on the skin all of that makes.
	giantSlimeFace.Seat(moves, turns, math.clamp(motion.Squeeze, 0, 1.03), motion.Open)
end

return giantSlimeMotion
