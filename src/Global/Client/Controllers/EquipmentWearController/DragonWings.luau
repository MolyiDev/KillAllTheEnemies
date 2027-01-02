-- The Dragon's wings (make_dragon_wings.py's groups: WingRoots stays on the back; a side is its Wing, turning on the
-- shoulder, the Hand folding on it at the wrist, four Fingers and the elbow's Web on the hand, a Tip on the first two).
-- They are no flyer's: folded on the back, breathing, they open for what the body does (a jump is one stroke, a fall is
-- ridden on them, a landing cupped) and for a cast (dragonWorn.Cue), then fold again, the fan before the arm. Under a
-- movement that flies (Gargoyle Flight) they beat the stroke the user passed (Dragon/anim/worn_wings.py: its curves, springs
-- and limits are these). The Web is written every time they are: it is what closes the elbow, by the last finger's opening.
-- Under Dragon Flight (dragonWorn.FlyOf) the body lies forward, so the stroke turns with it: up and down is then the sweep's,
-- the arm held out, and between a few of them they ride the air, open.
-- A thinking creature's: a blow draws them in a little, a kill moves nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local dragonWorn = require(script.Parent.Parent.Parent.Utils.dragonWorn)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local Living = require(script.Parent.Living)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

-- A pose, degrees (make_dragon_wings.py's): the wing's open (+ out and down) and sweep (+ back), the hand's fold
-- (- forward), each finger's open, leading first, and the two tips' (+ bent back up by the air).
type TPose = { number }

local JOINTS = 9
local FINGERS = 4
local TIPS = 2

-- The stroke: a curve a joint round the beat (a beat's share, then its value). make_dragon_wings.py KEYS.
local OPEN = { 0, 8, 0.1, 12, 0.22, 34, 0.36, 66, 0.46, 75, 0.56, 72, 0.74, 54, 0.9, 24 }
local SWEEP = { 0, 14, 0.1, 4, 0.22, -8, 0.4, -26, 0.52, -30, 0.64, -24, 0.8, 0, 0.93, 16 }
local FOLD = { 0, -14, 0.12, 6, 0.24, 20, 0.36, 8, 0.48, -32, 0.58, -53, 0.72, -50, 0.88, -30 }
local FAN = { 0.06, 1, 0.16, 1.04, 0.38, 1.02, 0.5, 0.92, 0.66, 0.62, 0.82, 0.56, 0.95, 0.84 }
local TIP = { 0, -14, 0.14, -4, 0.26, 12, 0.36, 26, 0.46, 20, 0.58, 2, 0.7, -20, 0.8, -26, 0.92, -20 }
local FULL = { 124, 101.5, 79, 56.5 }
-- What a stroke's size scales about.
local MIDDLE: TPose = { 44, -6, -18, 100, 80, 62, 44, 0, 0 }

local MANTLED: TPose = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
local STIRRING: TPose = { 8, 3, 0, 22, 16, 10, 6, 0, 0 }
-- Drawn in tight: a run, a blow taken.
local TUCKED: TPose = { -4, 3, 0, -6, -4, -2, 0, 0, 0 }
-- A fall ridden: the arms held up in a V, the sails full, their ends blown up.
local GLIDE: TPose = { 15, 8, -8, 124, 101.5, 79, 56.5, 10, 14 }
-- A landing: thrown forward and down against the fall, over the floor.
local CUPPED: TPose = { 32, -8, -20, 124, 101.5, 79, 56.5, 8, 12 }
-- Fire Breath: half open behind the shoulders, still, as a thing that plants its feet.
local BRACED: TPose = { 22, 6, -6, 88, 72, 56, 40, 0, 0 }
local SPREAD: TPose = { 30, 0, 0, 124, 101.5, 79, 56.5, 0, 0 }

-- The stroke of a body that lies forward: up over the back, down past the chest, the wrist folded on the way up.
local LIE_OPEN = { 0, 38, 0.2, 46, 0.42, 54, 0.6, 46, 0.8, 34 }
local LIE_SWEEP = { 0, 40, 0.1, 32, 0.24, -2, 0.42, -40, 0.5, -43, 0.7, -8, 0.88, 32 }
local LIE_FOLD = { 0, -18, 0.12, 2, 0.3, 12, 0.42, -4, 0.6, -46, 0.8, -36 }
-- Riding the air so: straight out from the back, a little up.
local LIE_GLIDE: TPose = { 50, -15, 4, 124, 101.5, 79, 56.5, 8, 12 }
-- A flare: thrown wide and forward against the way it came.
local FLARED: TPose = { 34, -14, -4, 124, 101.5, 79, 56.5, 12, 16 }
-- What the sweep may go to, back and forward, on a body that lies.
local LIE_BACK = 46
local LIE_FORWARD = -52

-- The limits an angle is eased into: the arm's and the hand's, and the fingers' (each held to its skin after).
local LOW = { -6, -30, -56 }
local HIGH = { 75, 24, 22 }
-- With the fan shut the wing goes back only this far; all of HIGH's from BACK_OPEN of the leading finger's open. Forward,
-- its arm meets a shoulder raised for a gun until it is open past SWEEP_CLEAR.
local BACK_MANTLED = 6
local BACK_OPEN = 60
local SWEEP_SHALLOW = -10
local SWEEP_CLEAR = 30
local SWEEP_EASE = 14
-- Each finger opens at most this much wider than the one behind it (its skin's width), the last to LAST_MOST.
local FAN_APART = 23
local LAST_MOST = 58
local TIP_LOW = -30
local TIP_HIGH = 35
-- make_dragon_wings.py web_open.
local WEB_RATIO = 1.8

local Tune = table.freeze({
	-- Each joint's spring (radians a second) and damping, in a pose's order; at most SUBSTEP seconds a step.
	SPRING = { 30, 30, 22, 14, 16.5, 19, 22, 17, 17 },
	DAMPING = { 0.8, 0.8, 0.55, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5 },
	SUBSTEP = 1 / 120,
	OVERRUN = 1.4,
	-- Folded, the breath: toward "stirring" and back, one in BREATH_SECONDS, the left a little after the right.
	BREATH_SECONDS = 4.6,
	BREATH_LAG = 0.35,
	-- Running they are drawn in (all of it at RUN_SPEED) and give a little with each step.
	RUN_SPEED = 16,
	RUN_EASE = 4,
	STEP = 1.4,
	STEP_HZ = 3.4,
	-- Leaving the floor: going up this fast is a jump, down this fast a fall (studs a second; a ramp at a run is under both).
	JUMP_SPEED = 24,
	FALL_SPEED = 22,
	-- A jump's one stroke: down over STROKE_SECONDS, from STROKE_FROM to STROKE_TO of the beat, no lower than STROKE_LOW.
	STROKE_SECONDS = 0.27,
	STROKE_FROM = 0.04,
	STROKE_TO = 0.46,
	STROKE_LOW = 58,
	-- Then onto the air: over this long.
	GLIDE_SECONDS = 0.2,
	-- Riding a fall they tremble (degrees, turns a second).
	FLUTTER = 2.2,
	FLUTTER_HZ = 5.5,
	-- Down: cupped this long, then folded: the fan let go of first, the arm after it (a second, eased).
	CUP_SECONDS = 0.24,
	OPEN_ARM = 20,
	OPEN_FAN = 15,
	FOLD_ARM = 4.2,
	FOLD_FAN = 6.5,
	-- Vertical speed under STILL for this long is the floor.
	STILL = 3,
	STILL_SECONDS = 0.07,
	-- They say nothing until their body has stood on the floor this long (one that comes in falling), nor twice this soon.
	SETTLED = 0.5,
	SAID_GAP = 0.3,
	-- A cast is eased in and out over these.
	CUE_IN = 0.16,
	CUE_OUT = 0.45,
	-- Fire Breath: they swell and sink on the breath (degrees of the arm, turns a second).
	BRACE_SWELL = 2.4,
	BRACE_HZ = 1.1,
	-- The tornado's two beats on the floor: the stroke with its arm kept between these.
	BEATS = 2,
	BEAT_HIGH = 4,
	BEAT_LOW = 33,
	FLINCH = 0.7,
	FLINCH_SECONDS = 0.45,
	FLINCH_FULL = 0.25,
	-- In flight (worn_wings.py): a finger later than the one behind it by FAN_LAG of a beat over the fan, the two wings a
	-- little out of step, no beat the last one's.
	FAN_LAG = 0.05,
	TIP_LAG = 0.02,
	TIP_SHARE = 0.5,
	SIDE_LAG = 0.008,
	SIDE_WANDER = 0.008,
	SIDE_SIZE = 0.04,
	FAN_WANDER = 0.22,
	SWEEP_WANDER = 2.5,
	GOING_OPEN = 4,
	GOING_SWEEP = 10,
	-- Flying forward: the wing on the high side of a turn is swept this much further down (degrees a radian of roll), and riding
	-- the air they tremble.
	LIE_BANK = 14,
	LIE_TREMBLE = 1.6,
	-- How much of the torso's turn under a gun's hold the wings take back about their roots, and at most (degrees).
	SQUARE = 0.8,
	SQUARE_MOST = 45,
	-- Longer than this between two moves is taken as this. A side is written once a joint of it is WRITE degrees off.
	MAX_DT = 0.1,
	WRITE = 0.04,
})

export type TBeat = { Phase: number, Size: number, Flare: number, Going: number }

type TJoint = { Piece: equipmentPieces.TPiece, Pivot: CFrame, Unpivot: CFrame }

type TSide = {
	-- +1 the right, -1 the left.
	Side: number,
	Wing: TJoint,
	Hand: TJoint,
	Web: TJoint,
	Fingers: { TJoint },
	Tips: { TJoint },
	-- Each joint's spring (degrees), what it is shown at, and what was last written.
	Angle: { number },
	Speed: { number },
	Shown: { number },
	Written: { number },
}

export type TRig = {
	Sides: { TSide },
	-- Where they grow from, in the spot's space.
	From: Vector3,
	Waited: number,
	Breath: number,
	Wander: number,
	Run: number,
	StepPhase: number,
	-- How far the air has them open, the arm and the fan apart.
	Arm: number,
	Fan: number,
	-- Off the floor: since when, whether by a jump; and since when the body has not gone up or down.
	AirAt: number?,
	IsJump: boolean,
	StillFor: number,
	LandedAt: number,
	-- What they are heard by: whether their body has stood yet, when they last said something, and the fold still to be heard.
	HasStood: boolean,
	SaidAt: number,
	IsToFold: boolean,
	-- The falling share of the air's pose.
	Glide: number,
	-- A cast that did not come through dragonWorn (another class's, a trick's).
	Ask: dragonWorn.TAsk?,
	FlinchAt: number,
	FlinchSize: number,
	-- How far it lies forward in flight as last moved (0 to 1): how wide its sweep may go.
	Lie: number,
	-- How far the wings are turned back against the torso's own turn (degrees, + its right wing back).
	Square: number,
	-- Held in a pose from outside as last moved (dragonWorn.Lay).
	IsLaid: boolean,
	-- Not moved yet: its first move puts every joint on its pose.
	IsFresh: boolean,
}

local DragonWings = {}

local SIDES = table.freeze({ { "Right", 1 }, { "Left", -1 } })

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function jointOf(piece: equipmentPieces.TPiece): TJoint
	local at = piece.Attachment.CFrame:Inverse() * (piece.Pivot :: Attachment).CFrame
	return { Piece = piece, Pivot = at, Unpivot = at:Inverse() }
end

-- The Dragon's wings among `parts` (one look's), or nil: no other wings have a hand of their own.
function DragonWings.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		byName[piece.Accessory.Name] = piece
	end
	local sides = {}
	local from = Vector3.zero
	for _, spec in SIDES do
		local name, side = spec[1] :: any, spec[2] :: any
		local names = { `Wing{name}`, `Hand{name}`, `Web{name}` }
		for index = 1, FINGERS do
			table.insert(names, `Finger{index}{name}`)
		end
		for index = 1, TIPS do
			table.insert(names, `Tip{index}{name}`)
		end
		local joints = table.create(#names)
		for index, each in names do
			local piece = byName[each]
			if not piece or not piece.Pivot then return nil end
			joints[index] = jointOf(piece)
		end
		from += joints[1].Pivot.Position / 2
		table.insert(sides, {
			Side = side,
			Wing = joints[1],
			Hand = joints[2],
			Web = joints[3],
			Fingers = table.move(joints, 4, 3 + FINGERS, 1, table.create(FINGERS)),
			Tips = table.move(joints, 4 + FINGERS, 3 + FINGERS + TIPS, 1, table.create(TIPS)),
			Angle = table.create(JOINTS, 0),
			Speed = table.create(JOINTS, 0),
			Shown = table.create(JOINTS, 0),
			Written = table.create(JOINTS, math.huge),
		})
	end

	return {
		Sides = sides,
		From = from,
		Waited = 0,
		Breath = math.random() * 2 * math.pi,
		Wander = math.random() * 100,
		Run = 0,
		StepPhase = 0,
		Arm = 0,
		Fan = 0,
		AirAt = nil,
		IsJump = false,
		StillFor = 0,
		LandedAt = -math.huge,
		HasStood = false,
		SaidAt = -math.huge,
		IsToFold = false,
		Glide = 0,
		Ask = nil,
		FlinchAt = -math.huge,
		FlinchSize = 0,
		Lie = 0,
		Square = 0,
		IsLaid = false,
		IsFresh = true,
	}
end

-- A cast told as another class's or a trick's: the wings answer it as one of their own (dragonWorn.TCue).
function DragonWings.Cue(rig: TRig, cue: dragonWorn.TCue, now: number, seconds: number)
	rig.Ask = { Cue = cue, At = now, Seconds = seconds }
end

function DragonWings.Flinch(rig: TRig, now: number, share: number)
	rig.FlinchAt = now
	rig.FlinchSize = Tune.FLINCH * math.clamp(0.4 + 0.6 * share / Tune.FLINCH_FULL, 0, 1)
end

-- A curve round the beat from its keys, never past one: Wings.luau's, a slope of 0 where it turns and its neighbours'
-- harmonic mean elsewhere.
type TCurve = { At: { number }, Value: { number }, Slope: { number } }

local function curveOf(keys: { number }): TCurve
	local count = #keys // 2
	local at, value, slope = table.create(count), table.create(count), table.create(count)
	for index = 1, count do
		at[index], value[index] = keys[index * 2 - 1], keys[index * 2]
	end
	for index = 1, count do
		local before = (index - 2) % count + 1
		local after = index % count + 1
		local beforeGap = (at[index] - at[before]) % 1
		local afterGap = (at[after] - at[index]) % 1
		local rise = (value[index] - value[before]) / beforeGap
		local run = (value[after] - value[index]) / afterGap
		if rise * run <= 0 then
			slope[index] = 0
		else
			local first, second = 2 * afterGap + beforeGap, afterGap + 2 * beforeGap
			slope[index] = (first + second) / (first / rise + second / run)
		end
	end
	return { At = at, Value = value, Slope = slope }
end

local openCurve, sweepCurve, foldCurve = curveOf(OPEN), curveOf(SWEEP), curveOf(FOLD)
local fanCurve, tipCurve = curveOf(FAN), curveOf(TIP)
local lieOpen, lieSweep, lieFold = curveOf(LIE_OPEN), curveOf(LIE_SWEEP), curveOf(LIE_FOLD)

local function along(curve: TCurve, phase: number): number
	local at = curve.At
	local count = #at
	local u = phase % 1
	local from = count
	for index = 1, count do
		if u < at[index] then break end
		from = index
	end
	local to = from % count + 1
	local gap = (at[to] - at[from]) % 1
	local s = ((u - at[from]) % 1) / gap
	local s2, s3 = s * s, s * s * s
	local value, slope = curve.Value, curve.Slope
	return (2 * s3 - 3 * s2 + 1) * value[from]
		+ (s3 - 2 * s2 + s) * slope[from] * gap
		+ (-2 * s3 + 3 * s2) * value[to]
		+ (s3 - s2) * slope[to] * gap
end

-- The stroke at `phase` into `pose`, the fan drawn in by `shut` of what its curve says.
local function strokeAt(pose: TPose, phase: number, shut: number)
	pose[1] = along(openCurve, phase)
	pose[2] = along(sweepCurve, phase)
	pose[3] = along(foldCurve, phase)
	for index = 1, FINGERS do
		local lag = Tune.FAN_LAG * (1 - (index - 1) / (FINGERS - 1))
		pose[3 + index] = FULL[index] * (1 - (1 - along(fanCurve, phase - lag)) * shut)
	end
	-- Hanging, the leading tip turns less than the next: the whole of it goes into that finger.
	local leading = along(tipCurve, phase - Tune.TIP_LAG)
	pose[8] = if leading < 0 then leading * Tune.TIP_SHARE else leading
	pose[9] = along(tipCurve, phase)
end

local function toward(into: TPose, to: TPose, share: number)
	if share <= 0 then return end
	for index, value in into do
		into[index] = value + (to[index] - value) * share
	end
end

-- Scratch poses, used again by every side of every rig.
local rest: TPose = table.create(JOINTS, 0)
local air: TPose = table.create(JOINTS, 0)
local cast: TPose = table.create(JOINTS, 0)
local target: TPose = table.create(JOINTS, 0)

-- The flight a movement brings, into `air`.
local function flightAt(rig: TRig, beat: TBeat, side: number)
	local t = rig.Wander * 2 * math.pi
	local phase = beat.Phase - side * (Tune.SIDE_LAG + Tune.SIDE_WANDER * math.sin(t * 0.29))
	local size = beat.Size * (1 + side * Tune.SIDE_SIZE * math.sin(t * 0.19 + 1.3))
	strokeAt(air, phase, 1 + Tune.FAN_WANDER * math.sin(t * 0.37 + 2.9))
	for index, middle in MIDDLE do
		air[index] = middle + (air[index] - middle) * size
	end
	air[1] += Tune.GOING_OPEN * beat.Going
	air[2] += Tune.GOING_SWEEP * beat.Going + Tune.SWEEP_WANDER * math.sin(t * 0.13 + 0.6)
end

-- Dragon Flight's, into `air`: the upright stroke turned into the lying one as the body lies, the glide, a flare.
local function dragonFlightAt(rig: TRig, fly: dragonWorn.TFly, side: number, now: number)
	local t = rig.Wander * 2 * math.pi
	local phase = fly.Phase - side * (Tune.SIDE_LAG + Tune.SIDE_WANDER * math.sin(t * 0.29))
	strokeAt(air, phase, 1 + Tune.FAN_WANDER * math.sin(t * 0.37 + 2.9))
	local lie = fly.Lie
	air[1] += (along(lieOpen, phase) - air[1]) * lie
	air[2] += (along(lieSweep, phase) - air[2]) * lie
	air[3] += (along(lieFold, phase) - air[3]) * lie
	for index, middle in MIDDLE do
		air[index] = middle + (air[index] - middle) * fly.Size
	end
	if fly.Glide > 0 then
		local tremble = Tune.LIE_TREMBLE * math.sin(now * 31 + side * 1.4) + 1.8 * math.sin(now * 5.3 + side)
		for index = 1, JOINTS do
			local open = GLIDE[index] + (LIE_GLIDE[index] - GLIDE[index]) * lie
			if index == 2 or index >= 8 then
				open += tremble
			end
			air[index] += (open - air[index]) * fly.Glide
		end
	end
	air[2] += side * fly.Bank * Tune.LIE_BANK * lie
	toward(air, FLARED, smooth(fly.Flare * 1.4) * 0.85)
	air[2] += side * rig.Square
end

-- What the air has them at, into `air`: a jump's stroke, then the fall it ends in, or a landing.
local function airAt(rig: TRig, now: number, side: number)
	-- Down: cupped, and folding from there.
	if not rig.AirAt then
		table.move(CUPPED, 1, JOINTS, 1, air)
		return
	end
	local age = now - rig.AirAt
	if rig.IsJump and rig.Glide < 1 then
		local share = math.clamp(age / Tune.STROKE_SECONDS, 0, 1)
		strokeAt(air, Tune.STROKE_FROM + (Tune.STROKE_TO - Tune.STROKE_FROM) * share, 1)
		air[1] = math.min(air[1], Tune.STROKE_LOW)
		toward(air, GLIDE, smooth(rig.Glide))
	else
		table.move(GLIDE, 1, JOINTS, 1, air)
	end
	local flutter = rig.Glide * Tune.FLUTTER * math.sin(now * Tune.FLUTTER_HZ * 2 * math.pi + side)
	air[1] += flutter
	air[8] += flutter * 2
	air[9] += flutter * 2
end

-- Lays the cast `ask` over `target`, by how far it is in.
local function castAt(ask: dragonWorn.TAsk, now: number)
	local age = now - ask.At
	local seconds = ask.Seconds
	if age < 0 or age >= seconds + Tune.CUE_OUT then return end
	local share = math.min(smooth(age / Tune.CUE_IN), 1 - smooth((age - seconds) / Tune.CUE_OUT))
	if ask.Cue == "Tornado" then
		-- It ends as the last beat does: at the foot, folding from there.
		strokeAt(cast, math.min(age / seconds * Tune.BEATS, Tune.BEATS - 0.4), 1)
		local down = (cast[1] - OPEN[2]) / (HIGH[1] - OPEN[2])
		cast[1] = Tune.BEAT_HIGH + (Tune.BEAT_LOW - Tune.BEAT_HIGH) * down
		toward(target, cast, share)
		return
	end
	if ask.Cue == "Breath" then
		toward(target, BRACED, share)
		target[1] += share * Tune.BRACE_SWELL * math.sin(age * Tune.BRACE_HZ * 2 * math.pi)
		return
	end
	toward(target, SPREAD, share)
end

local function soft(angle: number, low: number, high: number): number
	local middle, half = (low + high) / 2, (high - low) / 2
	local off = angle - middle
	local knee = half * 0.7
	if math.abs(off) <= knee then return angle end
	local room = half - knee
	return middle + math.sign(off) * (knee + room * math.tanh((math.abs(off) - knee) / room))
end

-- `side`'s springs toward `target`, `dt` on, and what they are shown at.
local function follow(rig: TRig, side: TSide, dt: number)
	local angles, speeds, shown = side.Angle, side.Speed, side.Shown
	if rig.IsFresh then table.move(target, 1, JOINTS, 1, angles) end
	local steps = math.max(1, math.ceil(dt / Tune.SUBSTEP))
	local h = dt / steps
	for index = 1, JOINTS do
		local angle, speed, want = angles[index], speeds[index], target[index]
		local omega = Tune.SPRING[index]
		local pull, drag = omega * omega, 2 * Tune.DAMPING[index] * omega
		for _ = 1, steps do
			speed += (pull * (want - angle) - drag * speed) * h
			angle += speed * h
		end
		angles[index], speeds[index] = angle, speed
	end
	if angles[1] > HIGH[1] * Tune.OVERRUN then
		angles[1], speeds[1] = HIGH[1] * Tune.OVERRUN, math.min(speeds[1], 0)
	end

	shown[1] = soft(angles[1], LOW[1], HIGH[1])
	for index = 4, 3 + FINGERS do
		shown[index] = angles[index]
	end
	-- Never wider than its skin, from the last finger out.
	shown[7] = math.clamp(shown[7], 0, LAST_MOST)
	for index = 6, 4, -1 do
		shown[index] = math.clamp(shown[index], -8, shown[index + 1] + FAN_APART)
	end
	local back = BACK_MANTLED + (HIGH[2] - BACK_MANTLED) * math.clamp(shown[4] / BACK_OPEN, 0, 1)
	local forward = SWEEP_SHALLOW + (LOW[2] - SWEEP_SHALLOW) * math.clamp((shown[1] - SWEEP_CLEAR) / SWEEP_EASE, 0, 1)
	forward += (LIE_FORWARD - forward) * rig.Lie - math.abs(rig.Square)
	back += (LIE_BACK - back) * rig.Lie + math.abs(rig.Square)
	shown[2] = soft(angles[2], forward, back)
	shown[3] = soft(angles[3], LOW[3], HIGH[3])
	for index = 8, JOINTS do
		shown[index] = math.clamp(angles[index], TIP_LOW, TIP_HIGH)
	end
end

local function turned(joint: TJoint, degrees: number): CFrame
	return joint.Pivot * CFrame.fromAxisAngle(Vector3.xAxis, math.rad(degrees)) * joint.Unpivot
end

-- Writes `side` where it is shown, when that is off what was last written.
local function write(side: TSide)
	local shown, written = side.Shown, side.Written
	local isMoved = false
	for index, angle in shown do
		if math.abs(angle - written[index]) >= Tune.WRITE then isMoved = true end
	end
	if not isMoved then return end
	table.move(shown, 1, JOINTS, 1, written)

	local wing = side.Wing
	local arm = wing.Pivot
		* CFrame.fromAxisAngle(Vector3.yAxis, math.rad(shown[2]))
		* CFrame.fromAxisAngle(Vector3.xAxis, math.rad(shown[1]))
		* wing.Unpivot
	equipmentPieces.Move(wing.Piece, arm)
	local hand = arm * turned(side.Hand, shown[3])
	equipmentPieces.Move(side.Hand.Piece, hand)
	local web = math.min(WEB_RATIO * math.max(shown[7], 0), FULL[FINGERS])
	equipmentPieces.Move(side.Web.Piece, hand * turned(side.Web, web))
	for index, joint in side.Fingers do
		local finger = hand * turned(joint, shown[3 + index])
		equipmentPieces.Move(joint.Piece, finger)
		local tip = side.Tips[index]
		if tip then equipmentPieces.Move(tip.Piece, finger * turned(tip, shown[7 + index])) end
	end
end

local function say(rig: TRig, root: BasePart, name: string, now: number)
	if not rig.HasStood or now - rig.SaidAt < Tune.SAID_GAP or dragonWorn.IsHidden(root.Parent :: Model) then return end
	rig.SaidAt = now
	SoundsCore.PlayNamedOnPart("Abilities", name, root)
end

-- Whether the body is off the floor, and how far the air has the wings open.
local function stepAir(rig: TRig, dt: number, now: number, up: number, root: BasePart, isFlying: boolean)
	rig.StillFor = if math.abs(up) < Tune.STILL then rig.StillFor + dt else 0
	if rig.StillFor > Tune.SETTLED then rig.HasStood = true end
	if not rig.AirAt and (up > Tune.JUMP_SPEED or up < -Tune.FALL_SPEED) then
		rig.AirAt = now
		rig.IsJump = up > 0
		rig.Glide = if up > 0 then 0 else 1
		-- (a movement that flies on them has its own beats)
		if not isFlying then say(rig, root, if up > 0 then "DragonWingsStroke" else "DragonWingsOpen", now) end
		rig.IsToFold = not isFlying
	elseif rig.AirAt and rig.StillFor > Tune.STILL_SECONDS then
		rig.AirAt = nil
		rig.LandedAt = now
	end
	if rig.IsToFold and not rig.AirAt and now - rig.LandedAt >= Tune.CUP_SECONDS then
		rig.IsToFold = false
		say(rig, root, "DragonWingsFold", now)
	end
	local airAtTime = rig.AirAt
	if airAtTime then
		local isFalling = not rig.IsJump or now - airAtTime > Tune.STROKE_SECONDS
		if isFalling then rig.Glide = math.min(rig.Glide + dt / Tune.GLIDE_SECONDS, 1) end
	end
	local isOpen = airAtTime ~= nil or now - rig.LandedAt < Tune.CUP_SECONDS
	local to = if isOpen then 1 else 0
	rig.Arm += (to - rig.Arm) * (1 - math.exp(-(if isOpen then Tune.OPEN_ARM else Tune.FOLD_ARM) * dt))
	rig.Fan += (to - rig.Fan) * (1 - math.exp(-(if isOpen then Tune.OPEN_FAN else Tune.FOLD_FAN) * dt))
end

-- One frame on a body whose root is `root`, flying on `beat` (nil: none) as far as `flying` (0 to 1).
function DragonWings.Step(rig: TRig, dt: number, now: number, root: BasePart, beat: TBeat?, flying: number)
	dt, rig.Waited = Living.Due(rig.Waited, dt, root.Position)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local character = root.Parent :: Model

	local velocity = root.AssemblyLinearVelocity
	stepAir(rig, dt, now, velocity.Y, root, beat ~= nil and flying > 0)
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local run = if rig.AirAt then 0 else math.min(speed / Tune.RUN_SPEED, 1)
	rig.Run += (run - rig.Run) * (1 - math.exp(-Tune.RUN_EASE * dt))
	rig.StepPhase += 2 * math.pi * Tune.STEP_HZ * math.min(speed / Tune.RUN_SPEED, 1.5) * dt
	rig.Breath += 2 * math.pi / Tune.BREATH_SECONDS * dt
	rig.Wander += dt

	local ask = dragonWorn.CueOf(character)
	local own = rig.Ask
	if own and (not ask or own.At > ask.At) then ask = own end
	local fly = dragonWorn.FlyOf(character)
	rig.Lie = if fly then fly.Lie * fly.Share else 0
	rig.Square = 0
	local spot = rig.Sides[1].Wing.Piece.BodyAttachment
	if fly and spot then
		local facing = (root.CFrame * fly.Frame):ToObjectSpace((spot.Parent :: BasePart).CFrame).LookVector
		local twist = math.deg(math.atan2(-facing.X, -facing.Z)) * Tune.SQUARE
		rig.Square = math.clamp(twist, -Tune.SQUARE_MOST, Tune.SQUARE_MOST) * fly.Share
	end
	local laid = dragonWorn.LaidOf(character)
	-- Held from here on: they are in that pose, not on their way to it.
	if laid and laid.Share >= 1 and not rig.IsLaid then rig.IsFresh = true end
	rig.IsLaid = laid ~= nil
	local flinch = 1 - smooth((now - rig.FlinchAt) / Tune.FLINCH_SECONDS)
	for _, side in rig.Sides do
		local breath = 0.5 + 0.5 * math.sin(rig.Breath + side.Side * Tune.BREATH_LAG)
		table.move(MANTLED, 1, JOINTS, 1, rest)
		toward(rest, STIRRING, breath * (1 - 0.6 * rig.Run))
		toward(rest, TUCKED, 0.7 * rig.Run)
		rest[1] += Tune.STEP * rig.Run * math.sin(rig.StepPhase)
		table.move(rest, 1, JOINTS, 1, target)

		if rig.Arm > 0.001 then
			airAt(rig, now, side.Side)
			for index = 1, JOINTS do
				local share = if index <= 3 then rig.Arm else rig.Fan
				target[index] += (air[index] - target[index]) * share
			end
		end
		if fly then
			dragonFlightAt(rig, fly, side.Side, now)
			toward(target, air, smooth(fly.Share))
		elseif beat and flying > 0 then
			flightAt(rig, beat, side.Side)
			toward(target, air, flying)
		end
		if ask then castAt(ask, now) end
		if flinch > 0 then toward(target, TUCKED, flinch * rig.FlinchSize) end
		if laid then toward(target, laid.Pose, laid.Share) end

		follow(rig, side, dt)
		write(side)
		if fly then fly.Tips[if side.Side > 0 then 1 else 2] = side.Tips[1].Piece.Handle.Position end
	end
	rig.IsFresh = false
end

-- The angles each wing is shown at (a pose, the right's then the left's), into `into` (emptied first): for a film to read.
function DragonWings.Angles(rig: TRig, into: { number }): { number }
	table.clear(into)
	for _, side in rig.Sides do
		for _, angle in side.Shown do
			table.insert(into, angle)
		end
	end
	return into
end

return DragonWings
