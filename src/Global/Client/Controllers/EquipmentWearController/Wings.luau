-- The Gargoyle's stone wings (make_wings.py's groups, exported as WingRight / WingLeft, each turning on its shoulder,
-- and Finger1Right to Finger4Left, each turning on its wrist inside its wing; WingRoots stays on the back). Their pose
-- is a stroke on the body's wingbeat (BodyPoseController's Wingbeat), a curve a joint round the beat (Animations.md
-- 46), or mantled and breathing with no flight under them; each joint follows it on a spring, each angle eased into
-- the limits measured against the body, a gun's arms, the legs and the floor, and the fan never opens wider than its
-- skin. The amber stone in each wrist flares on every downstroke and a pale trail streams off each leading claw on a
-- hard stroke. What the class does is told to them too: a cast (Cue), a blow taken (Flinch), a kill (Lash), an
-- equipment trick (Jolt).
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local gargoyleFx = require(script.Parent.Parent.Parent.Utils.gargoyleFx)

-- A pose: the wing's open (its swing at the shoulder in the wing's own plane: 0 mantled, the arm up beside the head,
-- more letting it out and down) and sweep (+ back), the hand's fold on its crease (- forward, round the body's side),
-- then each finger's open, leading first (degrees; + opens every joint on either side). make_wings.py POSES, in these
-- terms, with the fold.
type TPose = { number }

-- The stroke: each joint has a curve of its own round the beat (a beat's share, then its value), after an upright
-- bat's hover and a dragon's flight filmed frame by frame (Animations.md 46). The Wingbeat's foot is at 0.45: big wings
-- take about as long down as up. Nothing reaches its end on the same frame as anything else, and the two wings are
-- never quite in step (a loop that repeats exactly, both sides mirrored, read as a machine: the user's, 2026-12-07):
--   the arm    from a high V over the head it hangs a moment, comes out and down, settles at the foot and goes up
--   the sweep  back at the top, latest forward after the foot, so a claw's path is a loop, not a line down and up
--   the fold   the hand pressed flat by the air on the way down, whipped forward round the body's side as the arm
--              stops (on the crease where the last finger's skin meets the arm's own, so the skin never parts),
--              trailing folded as the arm rises and flicked out flat across the top
--   the fan    a share of wide open: pressed a little past it on the way down, drawn part of the way in on the way up
--              and snapped out as the stroke starts (shut and popped open, it read as an umbrella)
-- Every pose a film of the flight draws is held clear of the body (the arms hung and held out for a gun), the legs,
-- the other wing and the floor at the hover's height (Assets/models/Equipment/blocky/wings_flight_check.py `film`):
-- folded further forward than 60 the last claw goes into the leg, swept further forward than 16 the forearm into the
-- arm.
local OPEN = { 0, -6, 0.04, -5, 0.24, 30, 0.45, 62, 0.51, 60, 0.73, 30, 0.94, -3 }
local SWEEP = { 0, 21, 0.09, 19, 0.29, 6, 0.48, -11, 0.58, -14, 0.73, -2, 0.88, 17, 0.96, 22 }
local FOLD = { 0.03, 0, 0.22, 3, 0.33, -4, 0.48, -40, 0.59, -56, 0.71, -50, 0.86, -26, 0.97, -6 }
local FAN = { 0.06, 1, 0.26, 1.03, 0.46, 1, 0.6, 0.84, 0.77, 0.58, 0.88, 0.66, 0.975, 0.92 }
-- Wide open, each finger (make_wings.py FINGERS' rest less spread), and how much of a beat later than the last
-- finger each takes the fan's curve: the wave runs out to the wing's tip.
local FULL = { 124, 101.5, 79, 56.5 }
local FAN_LAG = { 0.036, 0.024, 0.012, 0 }
-- Where the foot of the stroke is (the Wingbeat's DOWN) and where the arm leaves the top.
local DOWN = 0.45
local HANG = 0.04
-- What a stroke's size scales about: a stroke of 0 holds the wings here.
local MIDDLE: TPose = { 30, 6, -22, 90, 74, 58, 42 }
-- A flare (a stop, a landing): the wing thrown forward and spread, cupping the air.
local FLARE: TPose = { 20, -12, -30, 124, 101.5, 79, 56.5 }
-- A flare takes the stroke this much of the way to FLARE at its height: it beats on under it.
local FLARE_SHARE = 0.55
-- Thrown up wide over a roar (Awakening, Shatter's fire): the top's V.
local SPREAD: TPose = { -4, 10, 0, 124, 101.5, 79, 56.5 }
local MANTLED: TPose = { 0, 0, 0, 0, 0, 0, 0 }
local STIRRING: TPose = { 10, 4, 0, 24, 17.5, 11, 6.5 }
local TUCKED: TPose = { -5, 0, 0, -8, -5, -2, 0 }
local FLINCH: TPose = { -4, 6, 0, -6, -4.5, -2, 0 }
-- The limits: the wing's open from make_wings.py's close to 72 (a spread wing's claws half a stud over the floor at
-- the hover's height), its sweep from 16 forward to the model's 30 back (only BACK_MANTLED back while the fan is shut,
-- the whole of it from BACK_OPEN of the leading finger's open), the hand's fold forward to 60 (folded back, the
-- fingers go into the arm), each finger's make_wings.py JOINT_LIMITS but the last held to 58 (opened further, its skin
-- stops short of the arm's own and the floor shows through: the user's screenshot, 2026-12-07).
local LOW: TPose = { -8, -16, -60, -8, -5, -2, 0 }
local HIGH: TPose = { 72, 30, 4, 130, 107.5, 85, 58 }
local BACK_MANTLED = 6
local BACK_OPEN = 60
-- Forward, the upper arm passes over the shoulder of an arm half raised for a gun until the wing is open past
-- SWEEP_CLEAR: only SWEEP_SHALLOW forward before it, the whole of LOW's from SWEEP_CLEAR + SWEEP_EASE.
local SWEEP_SHALLOW = -10
local SWEEP_CLEAR = 44
local SWEEP_EASE = 8
-- Folded forward with the arm low (open past FOLD_LOW_FROM, all of it from FOLD_LOW_FROM + FOLD_EASE) and the last
-- finger open past FOLD_FAN_FROM (all of it from FOLD_FAN_FROM + FOLD_FAN_EASE), the last claw meets the leg: the fold
-- is then held FOLD_GIVE short of LOW's.
local FOLD_LOW_FROM = 55
local FOLD_EASE = 15
local FOLD_FAN_FROM = 48
local FOLD_FAN_EASE = 8.5
local FOLD_GIVE = 12
-- The crease the hand folds on: the line out of the wrist this many degrees round from the forearm's way (make_wings.py
-- WEB_AT, where the arm's own skin starts under the last finger's), and that finger's rest angle (its pivot's frame is
-- turned this far less to lie along it).
local CREASE = 147
local LAST_REST = 172.5
-- Each finger folds about that line in a layer of its own (studs out of the wrist's middle, along the wing's normal):
-- the last one's at the arm's skin, each before it a finger's layer further (make_wings.py WEB and BAND). All about the
-- line through the middle, the leading finger's root swung 0.43 of a stud out of the wrist's block on every downstroke.
local FOLD_LAYER = 0.084
local FOLD_LAYER_STEP = 0.10625
-- How much wider than the next finger behind it each finger may open (degrees) before its blade leaves that finger:
-- wide open they are this far apart (make_wings.py FINGERS' rest less spread, each to the next), and FAN_SLACK more
-- still lies on the next slat. The last one's skin is the arm's: its own limit holds it.
local FAN_APART = { 22.5, 22.5, 22.5 }
local FAN_SLACK = 1

local Tune = table.freeze({
	-- Each joint's spring (radians a second) and damping ratio: the arm stiff, the hand's fold softer, each finger
	-- softer than the one behind it (the leading one, the longest, first), so the fan trails the arm, its tip most, and
	-- overshoots a little at each end of a stroke. Stepped at most SUBSTEP seconds at a time.
	WING_SPRING = 30,
	WING_DAMPING = 0.8,
	FOLD_SPRING = 22,
	FINGER_SPRINGS = { 18, 20.5, 23, 26 },
	FINGER_DAMPING = 0.55,
	SUBSTEP = 1 / 120,
	-- The two wings are never quite together: each is SIDE_LAG of a beat off the beat (the right late, the left
	-- early), wandering SIDE_WANDER more either way, and SIDE_SIZE of the stroke bigger or smaller, each on a slow
	-- wave. So are the beats: how far the fan is drawn in on the way up wanders by FAN_WANDER of it, and the sweep by
	-- SWEEP_WANDER degrees. WANDER_RATES are the waves' turns a second.
	SIDE_LAG = 0.008,
	SIDE_WANDER = 0.008,
	SIDE_SIZE = 0.04,
	FAN_WANDER = 0.22,
	SWEEP_WANDER = 2.5,
	WANDER_RATES = { 0.29, 0.19, 0.37, 0.13 },
	-- A joint's spring may run this many times its limit past it: what is shown eases toward the limit instead.
	OVERRUN = 1.4,
	-- Going at full speed sweeps every pose back this much and lets it down this much (degrees).
	GOING_SWEEP = 10,
	GOING_OPEN = 4,
	-- Turning (radians a second of the root's heading, full at TURN_FULL), the inner wing is drawn in and the outer let
	-- out this much (degrees); the turn is eased at TURN_EASE.
	TURN_OPEN = 9,
	TURN_FULL = 3,
	TURN_EASE = 6,
	-- Mantled, it breathes toward "stirring" this share of the way, BREATH_HZ.
	BREATH = 0.3,
	BREATH_HZ = 0.22,
	-- A blow taken clamps it in (FLINCH) at once, by its share of the health (FLINCH_LEAST to all of it at
	-- FLINCH_FULL), let go over FLINCH_SECONDS.
	FLINCH_LEAST = 0.55,
	FLINCH_FULL = 0.25,
	FLINCH_SECONDS = 0.4,
	-- A kill flicks the fan open this much (degrees, the leading finger's; FLICK_FALL of it less each finger down the
	-- fan), over FLICK_SECONDS.
	FLICK = 14,
	FLICK_FALL = 0.2,
	FLICK_SECONDS = 0.3,
	-- The casts: Stone Ward's call is one hard stroke (the arm thrown open WARD_KICK radians a second, the fingers
	-- WARD_FAN); Shatter clamps them in (TUCKED) until its fire beat and throws them wide (SPREAD) for SHATTER_OPEN
	-- seconds; Awakening throws them wide over its roar (an equipment roar with no length, ROAR_SECONDS). Each eased in
	-- over CUE_IN and out over CUE_OUT, and forgotten CUE_FORGET after that.
	WARD_KICK = 9,
	WARD_FAN = 6,
	SHATTER_OPEN = 0.5,
	CUE_IN = 0.1,
	CUE_OUT = 0.3,
	CUE_FORGET = 0.2,
	ROAR_SECONDS = 0.8,
	-- The amber stones: their glow at rest is the model's (build_models.luau's Amber), raised to PULSE times it on each
	-- downstroke (PULSE_AT of a beat in, as the wings gather speed) and fading by PULSE_FADE of itself a second, BLAZE
	-- times it at a flare and through a cast, let go over BLAZE_FADE seconds after the cast's beat. Written when it moves
	-- GLOW_STEP or more.
	PULSE = 1.8,
	PULSE_AT = 0.1,
	PULSE_FADE = 5,
	BLAZE = 3,
	BLAZE_FADE = 0.4,
	GLOW_STEP = 0.05,
	-- A trail streams off each leading claw on a stroke of at least TRAIL_STROKE on its way down, a flare past
	-- TRAIL_FLARE and a cast; from the claw's tip back TRAIL_LENGTH of the way to the wrist.
	TRAIL_STROKE = 1.05,
	TRAIL_FLARE = 0.3,
	TRAIL_LENGTH = 0.2,
	-- Longer than this between two frames is taken as this (a hitch never flings them).
	MAX_DT = 1 / 20,
})

-- The wingbeat the wings are posed by (BodyPoseController's Wingbeat): only what is read here.
export type TBeat = {
	Phase: number,
	Size: number,
	Flare: number,
	Going: number,
}

export type TCue = "Ward" | "Shatter" | "Awaken"

type TJoint = {
	Piece: equipmentPieces.TPiece,
	-- Its joint's frame in its spot's space (the body attachment's), and that undone.
	Pivot: CFrame,
	Unpivot: CFrame,
	-- Shown (radians) and its speed; the wing's sweep and its hand's fold too.
	Open: number,
	OpenVelocity: number,
	Sweep: number,
	SweepVelocity: number,
	Fold: number,
	FoldVelocity: number,
}

type TSide = {
	-- +1 the right, -1 the left.
	Side: number,
	Wing: TJoint,
	Fingers: { TJoint },
	-- The crease the hand folds on and where each finger's own lies at the wrist (in its spot's space, at rest).
	Crease: Vector3,
	Folds: { Vector3 },
	-- The arm, which carries the amber: its glow is written to whatever appearance it wears when it is (a painting
	-- replaces it).
	Handle: BasePart,
	Trail: Trail?,
	-- What it is drawn at this frame (degrees: open, sweep, fold, then each finger's open), for Angles.
	Shown: { number },
}

export type TRig = {
	Sides: { TSide },
	-- The amber's glow at rest (the model's), and what was last written.
	GlowBase: number,
	GlowShown: number,
	Pulse: number,
	-- The downstroke last seen (the wingbeat's whole beats), for the pulse.
	LastBeat: number?,
	TrailsOn: boolean,
	Heading: number?,
	Turn: number,
	Breath: number,
	-- Seconds flown, from a start of its own: what the wings' slow waves run on.
	Wander: number,
	FlinchAt: number,
	FlinchSize: number,
	FlickAt: number,
	-- A cast: which, when, and its seconds (Shatter's fire beat, Awakening's roar).
	Cue: TCue?,
	CueAt: number,
	CueSeconds: number,
	-- Not stepped yet: its first step puts every joint on its pose, so nothing swings in from rest.
	IsFresh: boolean,
}

local Wings = {}

local SIDES = table.freeze({ { "Right", 1 }, { "Left", -1 } })
local FINGERS = 4

local function jointOf(piece: equipmentPieces.TPiece): TJoint
	-- In the body attachment's space, the frame Move works in: the handle's attachment undone, the pivot's turn kept.
	local at = piece.Attachment.CFrame:Inverse() * (piece.Pivot :: Attachment).CFrame
	return {
		Piece = piece,
		Pivot = at,
		Unpivot = at:Inverse(),
		Open = 0,
		OpenVelocity = 0,
		Sweep = 0,
		SweepVelocity = 0,
		Fold = 0,
		FoldVelocity = 0,
	}
end

-- A trail off `piece`'s claw (its tip: the far end of its handle from its pivot), from the kit's WingTrail.
local function trailOf(piece: equipmentPieces.TPiece): Trail?
	local template = gargoyleFx.Template("WingTrail")
	local pivot = piece.Pivot
	if not template or not template:IsA("Trail") or not pivot then return nil end
	local handle = piece.Handle
	local tip = -pivot.Position
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name, b.Name = "TrailTip", "TrailBack"
	a.Position = tip
	b.Position = tip + (pivot.Position - tip) * Tune.TRAIL_LENGTH
	a.Parent, b.Parent = handle, handle
	local trail = template:Clone()
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Enabled = false
	trail.Parent = handle
	return trail
end

-- The wings among `parts` (one model's), or nil when they are not them.
function Wings.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		if piece.Pivot then byName[piece.Accessory.Name] = piece end
	end
	local sides = {}
	for _, spec in SIDES do
		local name, side = spec[1], spec[2]
		local wing = byName[`Wing{name}`]
		if not wing then continue end
		local fingers = table.create(FINGERS)
		for index = 1, FINGERS do
			local finger = byName[`Finger{index}{name}`]
			-- A finger missing from the model: the wing moves without its fan.
			if not finger then break end
			fingers[index] = jointOf(finger)
		end
		-- Each finger's pivot is at the wrist, its X the wing's normal and its Y along the finger at rest: the last one's
		-- Y opened back to the crease (a positive turn about X opens it, on either side).
		local last = fingers[FINGERS]
		local crease = if last
			then (last.Pivot.Rotation * CFrame.fromAxisAngle(Vector3.xAxis, math.rad(LAST_REST - CREASE))).YVector
			else Vector3.yAxis
		local folds = table.create(FINGERS)
		for index, finger in fingers do
			local layer = (FOLD_LAYER + FOLD_LAYER_STEP * (FINGERS - index)) * finger.Piece.Scale
			-- The left's X looks into the body.
			folds[index] = finger.Pivot.Position + finger.Pivot.XVector * ((side :: any) * layer)
		end
		table.insert(sides, {
			Side = side,
			Wing = jointOf(wing),
			Fingers = fingers,
			Crease = crease,
			Folds = folds,
			Handle = wing.Handle,
			Trail = if fingers[1] then trailOf(fingers[1].Piece) else nil,
			Shown = table.create(3 + FINGERS, 0),
		})
	end
	if #sides == 0 then return nil end

	local surface = sides[1].Handle:FindFirstChildOfClass("SurfaceAppearance")
	local glow = if surface then surface.EmissiveStrength else 0
	return {
		Sides = sides,
		GlowBase = glow,
		GlowShown = glow,
		Pulse = 0,
		LastBeat = nil,
		TrailsOn = false,
		Heading = nil,
		Turn = 0,
		Breath = math.random() * math.pi * 2,
		Wander = math.random() * 100,
		FlinchAt = -math.huge,
		FlinchSize = 0,
		FlickAt = -math.huge,
		Cue = nil,
		CueAt = -math.huge,
		CueSeconds = 0,
		IsFresh = true,
	}
end

-- The rig is let go. Its pieces may stay on and be rigged again (a body grown): its trails go with it, or each rig would
-- add its own, and its glow goes back to what the next one takes for its rest.
function Wings.Drop(rig: TRig)
	for _, side in rig.Sides do
		local trail = side.Trail
		if trail then
			if trail.Attachment0 then trail.Attachment0:Destroy() end
			if trail.Attachment1 then trail.Attachment1:Destroy() end
			trail:Destroy()
		end
		local surface = side.Handle:FindFirstChildOfClass("SurfaceAppearance")
		if surface and rig.GlowShown ~= rig.GlowBase then surface.EmissiveStrength = rig.GlowBase end
	end
end

-- A cast of the class, `seconds` its beat (Shatter's fire, Awakening's roar).
function Wings.Cue(rig: TRig, cue: TCue, now: number, seconds: number?)
	rig.Cue = cue
	rig.CueAt = now
	rig.CueSeconds = seconds or 0
	rig.Pulse = math.max(rig.Pulse, 1)
	if cue ~= "Ward" then return end
	for _, side in rig.Sides do
		side.Wing.OpenVelocity += Tune.WARD_KICK
		for _, finger in side.Fingers do
			finger.OpenVelocity += Tune.WARD_FAN
		end
	end
end

-- Whether a cast holds them off their beat now (Shatter's clench and its throw wide, Awakening's roar): nothing is
-- seen to beat then, so a beat's sound and dust have nothing to go with.
function Wings.IsHeld(rig: TRig, now: number): boolean
	local cue = rig.Cue
	local age = now - rig.CueAt
	if cue == "Shatter" then return age < rig.CueSeconds + Tune.SHATTER_OPEN end
	if cue == "Awaken" then return age < rig.CueSeconds end
	return false
end

-- Its wearer took a blow worth `share` of their health (0 to 1): clamped in.
function Wings.Flinch(rig: TRig, now: number, share: number)
	rig.FlinchAt = now
	rig.FlinchSize = Tune.FLINCH_LEAST + (1 - Tune.FLINCH_LEAST) * math.clamp(share / Tune.FLINCH_FULL, 0, 1)
end

-- Its wearer killed something: the fan flicks open.
function Wings.Lash(rig: TRig, now: number)
	rig.FlickAt = now
end

-- An equipment trick's jolt (EquipmentWearController.Jolt): a roar (of `seconds`) throws them wide as Awakening does, a
-- stomp flares them, the shield bursting clamps them, the shield growing beats them once.
function Wings.Jolt(rig: TRig, jolt: string, now: number, seconds: number?)
	if jolt == "Roar" then
		Wings.Cue(rig, "Awaken", now, seconds or Tune.ROAR_SECONDS)
	elseif jolt == "Stomp" or jolt == "ShieldGrown" then
		Wings.Cue(rig, "Ward", now)
	elseif jolt == "ShieldBurst" then
		Wings.Flinch(rig, now, 1)
	end
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

-- How far a cue's pose is in `age` seconds into a beat of `seconds`: eased in, held, eased out.
local function held(age: number, seconds: number): number
	if age < 0 or age > seconds + Tune.CUE_OUT then return 0 end
	if age < Tune.CUE_IN then return smooth(age / Tune.CUE_IN) end
	if age <= seconds then return 1 end
	return 1 - smooth((age - seconds) / Tune.CUE_OUT)
end

local function lerp(into: TPose, from: TPose, to: TPose, share: number)
	for index, value in from do
		into[index] = value + (to[index] - value) * share
	end
end

local function toward(into: TPose, to: TPose, share: number)
	if share <= 0 then return end
	for index, value in into do
		into[index] = value + (to[index] - value) * share
	end
end

-- A curve round the beat from its keys (a beat's share, then its value, in order): each key's slope is 0 where the
-- curve turns and its neighbours' harmonic mean elsewhere, so it never runs past a key (a curve through its
-- neighbours' slopes swung out past the limits either side of a flat) and a flat stays flat.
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

local openCurve, sweepCurve, foldCurve, fanCurve = curveOf(OPEN), curveOf(SWEEP), curveOf(FOLD), curveOf(FAN)

-- `curve` at `phase` (beats: only its fraction counts).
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

-- `angle` as shown: itself well inside [low, high], eased toward them near them (tanh) and never past.
local function soft(angle: number, low: number, high: number): number
	local middle = (low + high) / 2
	local half = (high - low) / 2
	local off = angle - middle
	local knee = half * 0.7
	if math.abs(off) <= knee then return angle end
	local over = math.abs(off) - knee
	local room = half - knee
	return middle + math.sign(off) * (knee + room * math.tanh(over / room))
end

local function spring(angle: number, velocity: number, target: number, omega: number, damping: number, dt: number)
	velocity += (omega * omega * (target - angle) - 2 * damping * omega * velocity) * dt
	return angle + velocity * dt, velocity
end

-- Scratch poses, reused every frame.
local flight: TPose = table.create(7, 0)
local rest: TPose = table.create(7, 0)
local target: TPose = table.create(7, 0)
local shown: TPose = table.create(7, 0)

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The pose the wing on `side` (+1 the right) wants this frame, before its turn: into `target`, off `rest` (what it
-- lies at with no flight under it, this frame's).
local function wanted(rig: TRig, now: number, beat: TBeat?, flying: number, side: number)
	if beat and flying > 0 then
		local rates = Tune.WANDER_RATES
		local t = rig.Wander * 2 * math.pi
		local phase = beat.Phase - side * (Tune.SIDE_LAG + Tune.SIDE_WANDER * math.sin(t * rates[1]))
		local size = beat.Size * (1 + side * Tune.SIDE_SIZE * math.sin(t * rates[2] + 1.3))
		local shut = 1 + Tune.FAN_WANDER * math.sin(t * rates[3] + 2.9)
		flight[1] = along(openCurve, phase)
		flight[2] = along(sweepCurve, phase) + Tune.SWEEP_WANDER * math.sin(t * rates[4] + 0.6)
		flight[3] = along(foldCurve, phase)
		for index = 1, FINGERS do
			flight[index + 3] = FULL[index] * (1 - (1 - along(fanCurve, phase - FAN_LAG[index])) * shut)
		end
		for index, value in MIDDLE do
			flight[index] = value + (flight[index] - value) * size
		end
		toward(flight, FLARE, beat.Flare * FLARE_SHARE)
		flight[1] += Tune.GOING_OPEN * beat.Going
		flight[2] += Tune.GOING_SWEEP * beat.Going
		lerp(target, rest, flight, flying)
	else
		table.move(rest, 1, #rest, 1, target)
	end

	local cue = rig.Cue
	local age = now - rig.CueAt
	if cue == "Shatter" then
		toward(target, TUCKED, held(age, rig.CueSeconds - Tune.CUE_IN))
		toward(target, SPREAD, held(age - rig.CueSeconds, Tune.SHATTER_OPEN))
	elseif cue == "Awaken" then
		toward(target, SPREAD, held(age, rig.CueSeconds))
	end

	local flick = now - rig.FlickAt
	if flick < Tune.FLICK_SECONDS then
		local pop = math.sin(math.pi * flick / Tune.FLICK_SECONDS)
		for index = 1, FINGERS do
			target[index + 3] += Tune.FLICK * pop * (1 - (index - 1) * Tune.FLICK_FALL)
		end
	end
	local flinch = now - rig.FlinchAt
	if flinch < Tune.FLINCH_SECONDS then
		toward(target, FLINCH, rig.FlinchSize * (1 - smooth(flinch / Tune.FLINCH_SECONDS)))
	end
end

-- Each finger's open held so its blade still lies on the finger behind it (a fan wider than its skin shows the gap).
local function keepFan(pose: TPose)
	for index = FINGERS - 1, 1, -1 do
		local most = pose[index + 4] + FAN_APART[index] + FAN_SLACK
		if pose[index + 3] > most then pose[index + 3] = most end
	end
end

-- A joint's spring held to OVERRUN times its limits (`low`, `high` degrees), its speed into them taken.
local function hold(joint: TJoint, low: number, high: number)
	local lowest, highest = math.rad(low) * Tune.OVERRUN, math.rad(high) * Tune.OVERRUN
	if joint.Open > highest then
		joint.Open, joint.OpenVelocity = highest, math.min(joint.OpenVelocity, 0)
	elseif joint.Open < lowest then
		joint.Open, joint.OpenVelocity = lowest, math.max(joint.OpenVelocity, 0)
	end
end

local function stepSide(rig: TRig, side: TSide, dt: number)
	-- The turn: the inner wing drawn in, the outer let out (+ turn is to the left, + side the right).
	shown[1] = target[1] + Tune.TURN_OPEN * rig.Turn * side.Side
	for index = 2, #target do
		shown[index] = target[index]
	end
	local wing = side.Wing
	local fingers = side.Fingers
	if rig.IsFresh then
		wing.Open, wing.Sweep, wing.Fold = math.rad(shown[1]), math.rad(shown[2]), math.rad(shown[3])
		for index, finger in fingers do
			finger.Open = math.rad(shown[index + 3])
		end
	end

	local steps = math.max(1, math.ceil(dt / Tune.SUBSTEP))
	local step = dt / steps
	local openWant, sweepWant, foldWant = math.rad(shown[1]), math.rad(shown[2]), math.rad(shown[3])
	for _ = 1, steps do
		wing.Open, wing.OpenVelocity =
			spring(wing.Open, wing.OpenVelocity, openWant, Tune.WING_SPRING, Tune.WING_DAMPING, step)
		wing.Sweep, wing.SweepVelocity =
			spring(wing.Sweep, wing.SweepVelocity, sweepWant, Tune.WING_SPRING, Tune.WING_DAMPING, step)
		wing.Fold, wing.FoldVelocity =
			spring(wing.Fold, wing.FoldVelocity, foldWant, Tune.FOLD_SPRING, Tune.FINGER_DAMPING, step)
		for index, finger in fingers do
			finger.Open, finger.OpenVelocity = spring(
				finger.Open,
				finger.OpenVelocity,
				math.rad(shown[index + 3]),
				Tune.FINGER_SPRINGS[index],
				Tune.FINGER_DAMPING,
				step
			)
		end
	end
	-- What the springs ran past their limits is held there.
	hold(wing, LOW[1], HIGH[1])
	for index, finger in fingers do
		hold(finger, LOW[index + 3], HIGH[index + 3])
	end

	-- Shown: each angle eased into its limits (the sweep's and the fold's by where the rest are, measured against the
	-- body: wings_flight_check.py), the fan kept on its skin.
	local open = soft(math.deg(wing.Open), LOW[1], HIGH[1])
	shown[1] = open
	for index, finger in fingers do
		shown[index + 3] = soft(math.deg(finger.Open), LOW[index + 3], HIGH[index + 3])
	end
	keepFan(shown)
	local back = BACK_MANTLED + (HIGH[2] - BACK_MANTLED) * math.clamp(shown[4] / BACK_OPEN, 0, 1)
	local forward = SWEEP_SHALLOW + (LOW[2] - SWEEP_SHALLOW) * math.clamp((open - SWEEP_CLEAR) / SWEEP_EASE, 0, 1)
	shown[2] = soft(math.deg(wing.Sweep), forward, back)
	local give = FOLD_GIVE
		* math.clamp((open - FOLD_LOW_FROM) / FOLD_EASE, 0, 1)
		* math.clamp((shown[3 + FINGERS] - FOLD_FAN_FROM) / FOLD_FAN_EASE, 0, 1)
	shown[3] = soft(math.deg(wing.Fold), LOW[3] + give, HIGH[3])

	table.move(shown, 1, 3 + FINGERS, 1, side.Shown)

	local carried = wing.Pivot
		* CFrame.fromAxisAngle(Vector3.yAxis, math.rad(shown[2]))
		* CFrame.fromAxisAngle(Vector3.xAxis, math.rad(shown[1]))
		* wing.Unpivot
	equipmentPieces.Move(wing.Piece, carried)
	local fold = CFrame.fromAxisAngle(side.Crease, math.rad(shown[3]))
	for index, finger in fingers do
		local at = side.Folds[index]
		equipmentPieces.Move(
			finger.Piece,
			carried
				* CFrame.new(at)
				* fold
				* CFrame.new(-at)
				* finger.Pivot
				* CFrame.fromAxisAngle(Vector3.xAxis, math.rad(shown[index + 3]))
				* finger.Unpivot
		)
	end
end

-- The amber's glow and the claws' trails for this frame.
local function stepShine(rig: TRig, dt: number, now: number, beat: TBeat?, flying: number)
	local whole = if beat then math.floor(beat.Phase - Tune.PULSE_AT) else nil
	if whole and flying > 0.5 and rig.LastBeat and whole > rig.LastBeat and beat then
		rig.Pulse = math.max(rig.Pulse, math.clamp(beat.Size, 0.4, 1))
	end
	rig.LastBeat = whole
	rig.Pulse *= math.exp(-Tune.PULSE_FADE * dt)
	local cueAge = now - rig.CueAt
	local isCasting = rig.Cue ~= nil and cueAge < rig.CueSeconds + Tune.BLAZE_FADE
	local flare = if beat then beat.Flare * flying else 0
	local cast = if isCasting then 1 - smooth(math.clamp((cueAge - rig.CueSeconds) / Tune.BLAZE_FADE, 0, 1)) else 0
	local blaze = math.max(cast, flare)
	local glow = rig.GlowBase * (1 + (Tune.PULSE - 1) * rig.Pulse + (Tune.BLAZE - 1) * blaze)
	if math.abs(glow - rig.GlowShown) >= Tune.GLOW_STEP then
		rig.GlowShown = glow
		for _, side in rig.Sides do
			local surface = side.Handle:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface.EmissiveStrength = glow end
		end
	end

	local into = if beat then beat.Phase % 1 else 0
	local isStroking = beat ~= nil
		and flying > 0.5
		and beat.Size >= Tune.TRAIL_STROKE
		and into > HANG
		and into < DOWN + HANG
	local isOn = isStroking or flare > Tune.TRAIL_FLARE or (isCasting and rig.Cue ~= "Shatter")
	if isOn == rig.TrailsOn then return end
	rig.TrailsOn = isOn
	for _, side in rig.Sides do
		local trail = side.Trail
		if trail then trail.Enabled = isOn end
	end
end

-- One frame of `rig` on a body whose root is `root`, flying on `beat` (nil: none) as far as `flying` (0 to 1).
function Wings.Step(rig: TRig, dt: number, now: number, root: BasePart, beat: TBeat?, flying: number)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local look = root.CFrame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local turning = if rig.Heading then wrap(heading - rig.Heading) / dt else 0
	rig.Heading = heading
	local turn = math.clamp(turning / Tune.TURN_FULL, -1, 1) * flying
	rig.Turn += (turn - rig.Turn) * (1 - math.exp(-Tune.TURN_EASE * dt))
	rig.Breath += 2 * math.pi * Tune.BREATH_HZ * dt
	local forgetAt = rig.CueSeconds + Tune.SHATTER_OPEN + Tune.CUE_OUT + Tune.CUE_FORGET
	if rig.Cue and now - rig.CueAt > forgetAt then rig.Cue = nil end

	rig.Wander += dt
	lerp(rest, MANTLED, STIRRING, Tune.BREATH * (0.5 + 0.5 * math.sin(rig.Breath)))
	for _, side in rig.Sides do
		wanted(rig, now, beat, flying, side.Side)
		stepSide(rig, side, dt)
	end
	stepShine(rig, dt, now, beat, flying)
	rig.IsFresh = false
end

-- The angles each wing is shown at (degrees: open, sweep, the hand's fold, then each finger's open; the right's, then
-- the left's), into `into` (emptied first): for a probe or a film to read.
function Wings.Angles(rig: TRig, into: { number }): { number }
	table.clear(into)
	for _, side in rig.Sides do
		for _, angle in side.Shown do
			table.insert(into, angle)
		end
	end
	return into
end

return Wings
