-- How the Mandrake's toad moves under its rider (the Toad Ride movement), drawn only: the body it carries walks at its
-- own even speed, and the toad under it slaps down, sits, shoves off and leaps. It falls behind its body through the
-- sit and wins it back in the leap, its feet planted while they are down (Assets/models/Abilities/RideToad has the
-- model and its 19 bones). Read off the root's motion alone, which every client has for every body.
-- Space: the toad's own, as its model is built: x to the viewer's right of its face, y up, z its front, the floor 0.
-- Requires nothing, so a film or a check can run it on a stand-in.
local toadHop = {}

local TAU = math.pi * 2

-- A pose is these numbers: the body's shift and tilt (degrees; pitch nose up, roll toward +x), the jaw's gape, the
-- throat's and eyes' slide, then each side's (+x, -x) ankle and foot, wrist and hand (degrees down), and the way the
-- knees and feet go.
local BODY_X, BODY_Y, BODY_Z, PITCH, ROLL, JAW, SAC_Y, SAC_Z, EYES = 1, 2, 3, 4, 5, 6, 7, 8, 9
local ANKLE = { 10, 14 }
local WRIST = { 18, 22 }
local KNEE_Y, TURN = 26, 27
local CHANNELS = 27

-- The model's joints at rest.
local BODY_AT, EYES_AT = Vector3.new(0, 1.2, -0.4), Vector3.new(0, 2.3, 1.8)
local HINGE, THROAT_AT = Vector3.new(0, 1.3, 1.3), Vector3.new(0, 0.85, 1.95)
local LURE_AT, BUD_AT = Vector3.new(0, 2.3, 1.75), Vector3.new(0, 3.83, 2.16)
local GARDEN_AT, TOADLET_AT = Vector3.new(0, 2, -1.75), Vector3.new(0.58, 1.9, -1.68)
local HIP, SHOULDER = Vector3.new(1, 1.25, -1.5), Vector3.new(1.45, 1.1, 0.8)
local THIGH, SHIN, ARM = 1.45, 1.75, 1.15
local ANKLE_UP, WRIST_UP = 0.3, 0.26
-- From an ankle, and a wrist, to the tip of the longest toe.
local TOE, PALM = 1.67, 0.78
-- The seat on its back and a brow horn's grip (the +x one).
local SEAT, GRIP = Vector3.new(0, 2.43, -0.15), Vector3.new(1.08, 3.1, 1.5)

-- Each side's limbs, the +x one first.
type TLimbs = { Thigh: string, Shin: string, Foot: string, Arm: string, Hand: string }
local LIMBS: { TLimbs } = {
	{ Thigh = "ThighR", Shin = "ShinR", Foot = "FootR", Arm = "ArmR", Hand = "HandR" },
	{ Thigh = "ThighL", Shin = "ShinL", Foot = "FootL", Arm = "ArmL", Hand = "HandL" },
}

local PARENTS = table.freeze({
	Body = "Root",
	Jaw = "Body",
	Throat = "Jaw",
	Eyes = "Body",
	Lure = "Body",
	Bud = "Lure",
	Garden = "Body",
	Toadlet = "Body",
	ThighR = "Body",
	ShinR = "ThighR",
	FootR = "ShinR",
	ArmR = "Body",
	HandR = "ArmR",
	ThighL = "Body",
	ShinL = "ThighL",
	FootL = "ShinL",
	ArmL = "Body",
	HandL = "ArmL",
})
toadHop.PARENTS = PARENTS
-- A parent before its children.
toadHop.BONES = table.freeze({
	"Body",
	"Jaw",
	"Throat",
	"Eyes",
	"Lure",
	"Bud",
	"Garden",
	"Toadlet",
	"ThighR",
	"ShinR",
	"FootR",
	"ArmR",
	"HandR",
	"ThighL",
	"ShinL",
	"FootL",
	"ArmL",
	"HandL",
})

local Tune = table.freeze({
	-- The speed a hop is written for (studs a second): at it a cycle's clock runs at 1, and RATE_SPEED more or less
	-- of it a whole share of speed over or under.
	RUN = 22,
	RATE_SPEED = 0.2,
	RATE_LEAST = 0.82,
	RATE_MOST = 1.28,
	-- Faster than GO it hops, slower than HALT it stops.
	GO = 3,
	HALT = 2,
	-- A hop's beats (seconds at RUN): slapped down, sat (the stop, `New`'s), shoved off, in the air.
	SLAP = 0.09,
	SIT = 0.12,
	SHOVE = 0.11,
	AIR = 0.32,
	-- A slow hop's height beside a whole one's, and how far one differs from the next.
	LOW = 0.45,
	VARIES = 0.1,
	-- How far behind or ahead of its body it is let be (studs).
	OFF_MOST = 3,
	-- A change of what it does is blended out of at this rate; a lag left over at LAG_RATE.
	BLEND = 15,
	LAG_RATE = 7,
	AMP_RATE = 9,
	WAY_RATE = 10,
	-- Turned late by a sit, caught up in the leap: how fast its way follows the body's, and the most it is behind.
	TURN_SIT = 7,
	TURN_AIR = 20,
	TURN_MOST = math.rad(24),
	-- Banked in the air into a turn: degrees for each radian a second.
	BANK = 3.2,
	BANK_MOST = 14,
	-- A croak every so often while it stands, a blink likewise.
	CROAK_EVERY = { 3.6, 7 },
	CROAK_SECONDS = 1.15,
	BLINK_EVERY = { 1.4, 3.8 },
	BLINK_SECONDS = 0.16,
	-- Settling out of its last landing.
	SETTLE_SECONDS = 0.62,
	-- In the air: off the floor by its Humanoid and rising faster than AIRBORNE_SPEED (a jump), or off it AIR_GRACE
	-- seconds. A run down stairs leaves the floor for a moment each step: that is no jump, and lands in no slam.
	AIRBORNE_SPEED = 8,
	AIR_GRACE = 0.2,
	-- A jump at these speeds is the whole of its rise and fall.
	JUMP_SPEED = 46,
	-- A landing off a jump is this much harder than a hop's, by how fast it fell.
	HARD_FALL = 70,
	-- The lantern, its stalk, the toadstools and the rider each hang behind the body on a spring of their own
	-- (radians a second, damping).
	LURE = { 13, 0.28 },
	BUD = { 9, 0.2 },
	GARDEN = { 19, 0.24 },
	-- What falls on the toadlet (studs a second a second), its bounce, and how high it is let go.
	TOADLET_FALL = 62,
	TOADLET_BOUNCE = 0.3,
	TOADLET_MOST = 0.75,
	-- The rider: off the seat at most POP, its chest and head thrown on springs.
	RIDER_FALL = 80,
	RIDER_POP = 0.34,
	CHEST = { 12, 0.42 },
	NOD = { 9.5, 0.36 },
	LEGS = { 11, 0.35 },
})
toadHop.Tune = Tune

-- A curve through its keys (a Hermite's, 0 where it turns), leaving and arriving at `first` and `last`.
type TCurve = { Times: { number }, Values: { number }, Slopes: { number } }

local function curve(times: { number }, values: { number }, first: number?, last: number?): TCurve
	local count = #times
	local slopes = table.create(count, 0)
	slopes[1], slopes[count] = first or 0, last or 0
	for index = 2, count - 1 do
		local into = (values[index] - values[index - 1]) / (times[index] - times[index - 1])
		local out = (values[index + 1] - values[index]) / (times[index + 1] - times[index])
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

local function smooth(t: number): number
	local u = math.clamp(t, 0, 1)
	return u * u * (3 - 2 * u)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- ---------------------------------------------------------------- the hop, written once for a length of sit

-- How far the body has come since it slapped down (studs at RUN), and every part of it, on the cycle's clock.
export type TGait = {
	Sit: number,
	-- The shove's start and end, and the cycle's.
	ShoveAt: number,
	OffAt: number,
	Cycle: number,
	Go: TCurve,
	Middle: number,
	Rise: TCurve,
	Back: TCurve,
	Pitch: TCurve,
	Jaw: TCurve,
	SacY: TCurve,
	SacZ: TCurve,
	Eyes: TCurve,
	-- The foot's angle (down) and its ankle's place off the body's own while it is in the air; the hand's the same.
	Foot: TCurve,
	FootY: TCurve,
	FootZ: TCurve,
	FootX: TCurve,
	Hand: TCurve,
	HandY: TCurve,
	HandZ: TCurve,
	HandX: TCurve,
	Knee: TCurve,
	Turn: TCurve,
}

-- When a foot and a hand are down, where its floor is from the body (the toes' tip, the wrist) halfway through, and how
-- far ahead of that, along the way it goes, it comes down.
local FOOT_DOWN, FOOT_AT, FOOT_HALF = 0.055, -1, 1.1
local HAND_DOWN, HAND_AT, HAND_HALF, HAND_OUT = 0.03, 1.14, 0.42, 2.34
local LIFT = 0.07

local function newGait(sit: number): TGait
	local slap, shove, air = Tune.SLAP, Tune.SHOVE, Tune.AIR
	local shoveAt = slap + sit
	local offAt = shoveAt + shove
	local cycle = offAt + air
	local a = function(share: number): number
		return offAt + air * share
	end
	-- Nearly stopped in three frames, a creep while it sits, thrown forward by the shove.
	local crept = 1.32 + sit * 2
	local thrown = crept + 1.95
	local stride = Tune.RUN * cycle
	local speed = (stride - thrown) / air
	local go = curve({ 0, 0.05, slap, shoveAt, offAt, cycle }, { 0, 1.02, 1.32, crept, thrown, stride }, speed, speed)
	local sum = 0
	for index = 1, 100 do
		local t = cycle * (index - 0.5) / 100
		sum += (at(go, t) - Tune.RUN * t) / 100
	end
	-- The rebound off the slap, then the coil the shove comes out of.
	local bob, coil = slap + sit * 0.42, shoveAt - sit * 0.05
	-- A throw's own arc: up at 14.5 studs a second, down at 17.
	local up, down = 14.5, -17
	local arc = function(share: number): number
		return 1.1 + (up * share + (down - up) / 2 * share * share) * air
	end

	return {
		Sit = sit,
		ShoveAt = shoveAt,
		OffAt = offAt,
		Cycle = cycle,
		Go = go,
		Middle = sum,
		Rise = curve(
			{ 0, 0.045, 0.085, bob, coil, shoveAt + shove * 0.45, offAt, a(0.2), a(0.4), a(0.6), a(0.8), cycle },
			{ arc(1), 0.12, -0.12, 0.14, -0.1, 0.22, 1.1, arc(0.2), arc(0.4), arc(0.6), arc(0.8), arc(1) },
			down,
			down
		),
		Back = curve({ 0, slap, coil, offAt, cycle }, { 0, 0.1, -0.2, 0.12, 0 }),
		Pitch = curve(
			{ 0, 0.06, bob, coil, shoveAt + shove * 0.5, offAt, a(0.25), a(0.55), a(0.8), cycle },
			{ -11, 1, 6, 1, 11, 20, 18, 5, -6, -11 },
			-20,
			-20
		),
		Jaw = curve({ 0, 0.05, 0.1, 0.17, offAt, a(0.35), a(0.75), cycle }, { 8, 0, 5, 0, 4, 13, 9, 8 }),
		SacY = curve(
			{ 0, 0.045, 0.085, 0.16, 0.24, offAt, a(0.5), cycle },
			{ 0, 0, -0.12, 0.02, -0.06, 0.03, 0.03, 0 }
		),
		SacZ = curve({ 0, 0.045, 0.085, 0.16, 0.24, offAt, a(0.5), cycle }, { 0, 0.04, 0.3, 0, 0.1, -0.02, -0.03, 0 }),
		Eyes = curve({ 0, 0.06, 0.12, bob + 0.06, coil, offAt, cycle }, { 0, -0.34, -0.3, 0, -0.12, 0, 0 }),
		Foot = curve(
			{ 0, 0.03, FOOT_DOWN, shoveAt, offAt, a(0.14), a(0.4), a(0.72), cycle },
			{ 16, 6, 0, 0, 66, 138, 118, 44, 16 }
		),
		FootY = curve(
			{ 0, FOOT_DOWN, offAt, a(0.14), a(0.42), a(0.72), cycle },
			{ -0.32, -0.1, -0.4, -0.95, -0.6, -0.22, -0.32 }
		),
		FootZ = curve(
			{ 0, FOOT_DOWN, offAt, a(0.16), a(0.42), a(0.72), cycle },
			{ -1.5, -1.3, -2.9, -4.2, -3.5, -1.9, -1.5 }
		),
		FootX = curve({ 0, FOOT_DOWN, offAt, a(0.2), a(0.7), cycle }, { 1.9, 1.76, 2.1, 1.7, 1.82, 1.9 }),
		Hand = curve(
			{ 0, HAND_DOWN, shoveAt, shoveAt + 0.06, a(0.25), a(0.6), a(0.85), cycle },
			{ -16, 0, 0, 34, 74, 30, -14, -16 }
		),
		HandY = curve(
			{ 0, HAND_DOWN, shoveAt, offAt, a(0.35), a(0.65), cycle },
			{ -0.18, -0.1, 0.3, 0.1, 0.36, 0.2, -0.18 }
		),
		HandZ = curve(
			{ 0, HAND_DOWN, shoveAt, offAt, a(0.35), a(0.68), cycle },
			{ 1.72, 1.6, 0.8, 0.5, 0.62, 1.5, 1.72 }
		),
		HandX = curve({ 0, HAND_DOWN, shoveAt, a(0.35), a(0.7), cycle }, { 2.44, 2.34, 2.34, 2.66, 2.7, 2.44 }),
		Knee = curve({ 0, shoveAt, offAt, a(0.2), a(0.7), cycle }, { 0.28, 0.5, -0.05, -0.4, 0.1, 0.28 }),
		Turn = curve({ 0, shoveAt, a(0.2), cycle }, { 16, 14, 6, 16 }),
	}
end

-- Coming to rest out of a landing (seconds): it goes down as a hop does, then up past its rest and back.
local LAND = table.freeze({
	Rise = curve({ 0, 0.045, 0.09, 0.22, 0.38, 0.62 }, { 0.69, 0.1, -0.12, 0.24, -0.02, 0.04 }, -17),
	Pitch = curve({ 0, 0.07, 0.24, 0.42, 0.62 }, { -11, -1, 12, 5, 7 }),
	Jaw = curve({ 0, 0.05, 0.11, 0.2, 0.62 }, { 9, 0, 7, 0, 0 }),
	SacY = curve({ 0, 0.05, 0.1, 0.2, 0.3, 0.42, 0.62 }, { 0, 0, -0.13, 0.02, -0.1, 0, 0 }),
	SacZ = curve({ 0, 0.05, 0.1, 0.2, 0.3, 0.42, 0.62 }, { 0, 0.04, 0.32, 0, 0.12, 0, 0 }),
	Eyes = curve({ 0, 0.06, 0.2, 0.32, 0.62 }, { 0, -0.34, -0.34, 0, 0 }),
})

-- The croak (seconds): a breath in, the throat blown out, two pumps of it, let go.
local CROAK = table.freeze({
	Rise = curve({ 0, 0.16, 0.3, 0.95, 1.15 }, { 0, 0.14, 0.2, 0.12, 0 }),
	Pitch = curve({ 0, 0.14, 0.32, 0.52, 0.68, 0.95, 1.15 }, { 0, -4, 10, 7, 11, 4, 0 }),
	SacY = curve(
		{ 0, 0.18, 0.32, 0.44, 0.56, 0.68, 0.82, 1.06, 1.15 },
		{ 0, 0.02, -0.33, -0.2, -0.34, -0.24, -0.34, 0, 0 }
	),
	SacZ = curve({ 0, 0.18, 0.32, 0.44, 0.56, 0.68, 0.82, 1.06, 1.15 }, { 0, 0, 0.37, 0.22, 0.38, 0.26, 0.38, 0, 0 }),
	Jaw = curve({ 0, 0.2, 0.32, 0.5, 0.62, 0.9, 1.15 }, { 0, 0, 4, 1, 4, 0, 0 }),
	Eyes = curve({ 0, 0.2, 0.34, 0.8, 1, 1.15 }, { 0, 0, -0.14, -0.14, 0, 0 }),
})

-- A jump by how fast it climbs (1 up, -1 down): stretched out long, then gathered, then reaching for the floor.
local CLIMB = { -1, -0.45, 0.05, 0.5, 1 }
local JUMP = table.freeze({
	Rise = curve(CLIMB, { 0.75, 0.95, 1.05, 1.1, 1.1 }),
	Pitch = curve(CLIMB, { -13, -8, 4, 15, 22 }),
	Jaw = curve(CLIMB, { 10, 13, 11, 12, 14 }),
	Foot = curve(CLIMB, { 18, 40, 100, 135, 148 }),
	FootY = curve(CLIMB, { -0.35, -0.1, -0.2, -0.8, -1.05 }),
	FootZ = curve(CLIMB, { -1.5, -1.7, -2.9, -3.9, -4.2 }),
	FootX = curve(CLIMB, { 2, 2.05, 1.9, 1.64, 1.6 }),
	Hand = curve(CLIMB, { -18, -6, 34, 66, 74 }),
	HandY = curve(CLIMB, { 0.02, 0.4, 0.52, 0.36, 0.2 }),
	HandZ = curve(CLIMB, { 1.62, 1.45, 1.05, 0.66, 0.55 }),
	HandX = curve(CLIMB, { 2.46, 2.7, 2.66, 2.56, 2.46 }),
	Knee = curve(CLIMB, { 0.45, 0.4, 0, -0.35, -0.4 }),
	Turn = curve(CLIMB, { 18, 18, 10, 6, 6 }),
})

local REST = table.create(CHANNELS, 0)
REST[BODY_Y], REST[PITCH], REST[KNEE_Y], REST[TURN] = 0.04, 7, 0.5, 14
for index, side in { 1, -1 } do
	REST[ANKLE[index]], REST[ANKLE[index] + 1], REST[ANKLE[index] + 2] = side * 1.72, ANKLE_UP, -1.75
	REST[WRIST[index]], REST[WRIST[index] + 1], REST[WRIST[index] + 2] = side * 2, WRIST_UP, 1.3
end
table.freeze(REST)
toadHop.REST = REST

-- ---------------------------------------------------------------- the bones

local function about(pivot: Vector3, parent: CFrame, pitch: number, roll: number?): CFrame
	return parent * CFrame.new(pivot) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll or 0)) * CFrame.new(-pivot)
end

-- A frame at `origin` whose z runs along `way`, its x kept out to the side, so a leg swung from ahead to behind turns
-- about its hinge and never rolls over.
local function toward(origin: Vector3, way: Vector3, up: Vector3?): CFrame
	local z = way.Unit
	local x = if up then up:Cross(z).Unit else (Vector3.xAxis - z * z.X).Unit
	return CFrame.fromMatrix(origin, x, z:Cross(x), z)
end

local function pointed(origin: Vector3, downDegrees: number, outDegrees: number): CFrame
	local down, out = math.rad(downDegrees), math.rad(outDegrees)
	local cos, sin = math.cos(down), math.sin(down)
	return toward(origin, Vector3.new(math.sin(out) * cos, -sin, math.cos(out) * cos), Vector3.new(0, cos, sin))
end

-- Every bone of a pose and what hangs on it, in the toad's space, into `frames`: the model's own points carried by a
-- frame (Body and what is on it), a limb's from its joint.
function toadHop.Frames(pose: { number }, hung: { number }?, frames: { [string]: CFrame })
	local body = CFrame.new(pose[BODY_X], pose[BODY_Y], pose[BODY_Z])
		* CFrame.new(BODY_AT)
		* CFrame.Angles(0, 0, math.rad(-pose[ROLL]))
		* CFrame.Angles(math.rad(-pose[PITCH]), 0, 0)
		* CFrame.new(-BODY_AT)
	frames.Body = body
	local jaw = about(HINGE, body, pose[JAW])
	frames.Jaw = jaw
	frames.Throat = jaw * CFrame.new(0, pose[SAC_Y], pose[SAC_Z])
	frames.Eyes = body * CFrame.new(0, pose[EYES], 0)
	local lure = about(LURE_AT, body, if hung then hung[1] else 0, if hung then hung[2] else 0)
	frames.Lure = lure
	frames.Bud = about(BUD_AT, lure, if hung then hung[3] else 0, if hung then hung[4] else 0)
	frames.Garden = about(GARDEN_AT, body, if hung then hung[5] else 0, if hung then hung[6] else 0)
	frames.Toadlet = body
		* CFrame.new(0, if hung then hung[7] else 0, 0)
		* CFrame.new(TOADLET_AT)
		* CFrame.Angles(math.rad(if hung then hung[8] else 0), 0, 0)
		* CFrame.new(-TOADLET_AT)

	for index, names in LIMBS do
		local side = if index == 1 then 1 else -1
		local mirror = Vector3.new(side, 1, 1)
		local slot = ANKLE[index]
		local hip = body * (HIP * mirror)
		local ankle = Vector3.new(pose[slot], pose[slot + 1], pose[slot + 2])
		local gap = ankle - hip
		local far = math.min(gap.Magnitude, THIGH + SHIN - 0.01)
		local line = gap.Unit
		ankle = hip + line * far
		local along = (THIGH * THIGH - SHIN * SHIN + far * far) / (2 * far)
		-- A knee that drops goes wider, clear of the belly.
		local pole = Vector3.new((0.75 + (0.5 - pose[KNEE_Y]) * 1.1) * side, pose[KNEE_Y], 1)
		pole = (pole - line * pole:Dot(line)).Unit
		local knee = hip + line * along + pole * math.sqrt(math.max(THIGH * THIGH - along * along, 0))
		frames[names.Thigh] = toward(hip, knee - hip)
		frames[names.Shin] = toward(knee, ankle - knee)
		frames[names.Foot] = pointed(ankle, pose[slot + 3], pose[TURN] * side)

		slot = WRIST[index]
		local wrist = Vector3.new(pose[slot], pose[slot + 1], pose[slot + 2])
		local way = (wrist - body * (SHOULDER * mirror)).Unit
		frames[names.Arm] = toward(wrist - way * ARM, way)
		frames[names.Hand] = pointed(wrist, pose[slot + 3], 20 * side)
	end
end

-- Each bone's place at rest against its parent's, its pivot, and what its frame's own origin is there.
local restFrames: { [string]: CFrame } = {}
toadHop.Frames(REST, nil, restFrames)
local PIVOTS: { [string]: Vector3 } = {
	Root = Vector3.zero,
	Body = BODY_AT,
	Jaw = HINGE,
	Throat = THROAT_AT,
	Eyes = EYES_AT,
	Lure = LURE_AT,
	Bud = BUD_AT,
	Garden = GARDEN_AT,
	Toadlet = TOADLET_AT,
}
-- A frame taken to its bone: the bone's place is its pivot carried from rest by the frame.
local TO_BONE: { [string]: CFrame } = {}
-- Its rest place against its parent's, undone.
local FROM_REST: { [string]: CFrame } = {}
do
	-- The model is built in REST (RideToad.bbmodel), where the lantern hangs straight and the body is already tilted:
	-- a bone's pivot there is its frame's own origin for a limb, and its joint carried by its parent for the rest.
	for _, name in toadHop.BONES do
		if not PIVOTS[name] then PIVOTS[name] = restFrames[name].Position end
	end
	for _, name in toadHop.BONES do
		TO_BONE[name] = restFrames[name]:Inverse() * CFrame.new(PIVOTS[name])
		FROM_REST[name] = CFrame.new(PIVOTS[PARENTS[name]] - PIVOTS[name])
	end
end

-- Each bone's place in the toad's space, for Transforms alone: rewritten by every call.
local placed: { [string]: CFrame } = { Root = CFrame.identity }

-- `frames` as the skinned mesh's bones take them: each one's Transform, into `transforms`.
function toadHop.Transforms(frames: { [string]: CFrame }, transforms: { [string]: CFrame })
	for _, name in toadHop.BONES do
		local here = frames[name] * TO_BONE[name]
		placed[name] = here
		transforms[name] = FROM_REST[name] * placed[PARENTS[name]]:ToObjectSpace(here)
	end
end

-- ---------------------------------------------------------------- the toad

export type TCue = "Land" | "Shove" | "Croak" | "Jump" | "Slam" | "Pop"
type TMode = "Stand" | "Hop" | "Settle" | "Jump"
type TSpring = { Value: number, Speed: number }

export type TToad = {
	Gait: TGait,
	Mode: TMode,
	-- Seconds into its mode (a hop's on the cycle's clock), its life's, and where in it its breath begins.
	Time: number,
	Clock: number,
	Phase: number,
	-- The pose drawn, the pose wanted, and what is left of the one it changed out of.
	Pose: { number },
	Want: { number },
	Left: { number },
	-- How far it is off its body along its way (studs, + ahead), what is left of an old one, how far a whole hop
	-- throws it now, and the way it goes (in the body's space, flat).
	Off: number,
	OffLeft: number,
	Amp: number,
	Way: Vector3,
	-- Its height beside a whole hop's, this hop's own luck, which hand leads (1 or -1), and how hard it landed last.
	Size: number,
	Luck: number,
	Lead: number,
	Hard: number,
	-- How far it has turned behind its body (the body's last yaw, the world's), its body's turn a second and its bank.
	Behind: number,
	LastYaw: number?,
	TurnRate: number,
	Bank: number,
	-- Its croak and blink: when the next is due and when one started (nil: none).
	CroakDue: number,
	CroakAt: number?,
	BlinkDue: number,
	BlinkAt: number?,
	-- What hangs on it: the lure (pitch, roll), the bud, the toadstools, the toadlet (height, nod).
	Lure: { TSpring },
	Bud: { TSpring },
	Garden: { TSpring },
	Toadlet: TSpring,
	ToadletNod: TSpring,
	Hung: { number },
	LastRise: number,
	RiseSpeed: number,
	LastOff: number,
	GoSpeed: number,
	GoPush: number,
	-- The rider: off its seat, its chest, head and legs, and a look round.
	Pop: TSpring,
	Chest: TSpring,
	Nod: TSpring,
	Legs: TSpring,
	Look: number,
	LookWant: number,
	LookDue: number,
	-- How fast it fell since it was last on the floor, and when that was (its Clock).
	FallSpeed: number,
	GroundedAt: number,
	-- What a frame leaves: the toad's place in its body's space (its floor's middle, facing the body's way), its bones'
	-- frames in its own, and its cues with how hard each is.
	Frame: CFrame,
	Frames: { [string]: CFrame },
	Cues: { TCue },
	Strengths: { number },
	Random: Random,
}

local function newSpring(): TSpring
	return { Value = 0, Speed = 0 }
end

-- Explicit Euler in steps of at most 1/120 s: a phone's long frame would throw the quick ones off.
local function springTo(spring: TSpring, goal: number, shape: { number }, dt: number)
	local steps = math.max(math.ceil(dt * 120), 1)
	local h = dt / steps
	local omega, damping = shape[1], shape[2]
	for _ = 1, steps do
		spring.Speed += (omega * omega * (goal - spring.Value) - 2 * damping * omega * spring.Speed) * h
		spring.Value += spring.Speed * h
	end
end

-- One gait a length of stop, shared by every toad that has it.
local gaits: { [number]: TGait } = {}

local function gaitOf(sit: number): TGait
	local found = gaits[sit]
	if found then return found end
	local made = newGait(sit)
	gaits[sit] = made
	return made
end

-- A toad standing. `sit`: how long each hop stops (seconds; nil: Tune's).
function toadHop.New(seed: number, sit: number?): TToad
	local random = Random.new(seed)
	return {
		Gait = gaitOf(sit or Tune.SIT),
		Mode = "Stand",
		Time = 1,
		Clock = 0,
		Phase = random:NextNumber(0, 10),
		Pose = table.clone(REST),
		Want = table.clone(REST),
		Left = table.create(CHANNELS, 0),
		Off = 0,
		OffLeft = 0,
		Amp = 0,
		Way = Vector3.zAxis,
		Size = 1,
		Luck = 1,
		Lead = 1,
		Hard = 1,
		Behind = 0,
		LastYaw = nil,
		TurnRate = 0,
		Bank = 0,
		CroakDue = random:NextNumber(1, Tune.CROAK_EVERY[1]),
		CroakAt = nil,
		BlinkDue = random:NextNumber(0.5, Tune.BLINK_EVERY[2]),
		BlinkAt = nil,
		Lure = { newSpring(), newSpring() },
		Bud = { newSpring(), newSpring() },
		Garden = { newSpring(), newSpring() },
		Toadlet = newSpring(),
		ToadletNod = newSpring(),
		Hung = table.create(8, 0),
		LastRise = REST[BODY_Y],
		RiseSpeed = 0,
		LastOff = 0,
		GoSpeed = 0,
		GoPush = 0,
		Pop = newSpring(),
		Chest = newSpring(),
		Nod = newSpring(),
		Legs = newSpring(),
		Look = 0,
		LookWant = 0,
		LookDue = random:NextNumber(1, 3),
		FallSpeed = 0,
		GroundedAt = 0,
		Frame = CFrame.identity,
		Frames = {},
		Cues = {},
		Strengths = {},
		Random = random,
	}
end

local function cue(toad: TToad, name: TCue, strength: number)
	table.insert(toad.Cues, name)
	table.insert(toad.Strengths, strength)
end

-- ---------------------------------------------------------------- each mode's pose, into toad.Want

-- How high a joint stands over the floor for its foot, turned `down` degrees, to clear it: `long` to its toes.
local function clearOf(down: number, long: number, up: number): number
	local turn = math.rad(down)
	local sin = math.sin(turn)
	return (if sin > 0 then long else -0.3) * sin + up * math.cos(turn)
end

-- A hop `t` seconds into its cycle: what is down goes back as fast as the toad goes over it, what is up is carried
-- with the body. `reach`: how much of a whole stride this one is.
local function hopPose(toad: TToad, t: number, reach: number)
	local gait, pose = toad.Gait, toad.Want
	local lift = toad.Size * toad.Luck
	local high = at(gait.Rise, t)
	local rise = if high > 0 then high * lift else high
	local way = toad.Way
	-- Going backward or aside the legs trail less: they are built to throw it forward.
	local ahead = mix(0.4, 1, math.max(way.Z, 0))
	local trail = ahead * mix(0.55, 1, lift)
	local footTurn = mix(0.55, 1, math.min(trail, 1))
	pose[BODY_X], pose[BODY_Y], pose[BODY_Z] = 0, rise, at(gait.Back, t)
	pose[PITCH] = at(gait.Pitch, t) * mix(0.5, 1, lift) * ahead
	pose[ROLL] = -way.X * 5 * smooth((t - gait.ShoveAt) / Tune.SHOVE)
	pose[JAW] = at(gait.Jaw, t) * lift
	pose[SAC_Y], pose[SAC_Z], pose[EYES] = at(gait.SacY, t), at(gait.SacZ, t), at(gait.Eyes, t)
	pose[KNEE_Y], pose[TURN] = at(gait.Knee, t), at(gait.Turn, t)

	-- Aside and backward the floor takes its feet only part of the way: a whole one would go through the belly.
	local floorWay = Vector3.new(way.X * 0.4, 0, if way.Z < 0 then way.Z * 0.45 else way.Z)
	local go, offAt = gait.Go, gait.OffAt
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		-- One hand down a moment before the other, and the feet after them the other way about.
		local stagger = side * toad.Lead * 0.009
		local footDown = FOOT_DOWN + stagger
		-- What is down has gone back by what the toad has come since: as of when it lands, or leaves, outside that.
		local footT = math.clamp(t, footDown, offAt)
		local angle = at(gait.Foot, t) * footTurn
		local down = math.rad(math.clamp(at(gait.Foot, footT) * footTurn, 0, 90))
		local tip = Vector3.new(side * 2.14, 0, FOOT_AT)
			+ floorWay * ((FOOT_HALF - at(go, footT) + at(go, footDown)) * reach)
		local spread = math.rad(pose[TURN])
		local heel = TOE * math.cos(down) - ANKLE_UP * math.sin(down)
		local planted = Vector3.new(
			tip.X - side * heel * math.sin(spread),
			TOE * math.sin(down) + ANKLE_UP * math.cos(down),
			tip.Z - heel * math.cos(spread)
		)
		local held = if t < footDown then smooth((t - footDown) / LIFT + 1) else 1 - smooth((t - offAt) / LIFT)
		local back = at(gait.FootZ, t)
		local loose = Vector3.new(
			side * at(gait.FootX, t),
			0.65 + rise + at(gait.FootY, t) - math.max(1 - trail, 0) * 0.7 * smooth((-1.5 - back) / 1.5),
			-1.5 + (back + 1.5) * (if back < -1.5 then mix(0.35, 1, trail) else 1)
		)
		local ankle = loose:Lerp(planted, held)
		local slot = ANKLE[index]
		pose[slot], pose[slot + 1], pose[slot + 2], pose[slot + 3] =
			ankle.X, math.max(ankle.Y, clearOf(angle, TOE, ANKLE_UP)), ankle.Z, angle

		local handDown, handOff = HAND_DOWN - stagger, gait.ShoveAt + 0.02 - stagger
		local handT = math.clamp(t, handDown, handOff)
		local pressed = Vector3.new(side * HAND_OUT, WRIST_UP, HAND_AT)
			+ floorWay * ((HAND_HALF - at(go, handT) + at(go, handDown)) * reach)
		local pressing = if t < handDown then smooth((t - handDown) / LIFT + 1) else 1 - smooth((t - handOff) / LIFT)
		local freed = Vector3.new(side * at(gait.HandX, t), 0.3 + rise + at(gait.HandY, t), at(gait.HandZ, t))
		local palm = at(gait.Hand, t)
		local wrist = freed:Lerp(pressed, pressing)
		slot = WRIST[index]
		pose[slot], pose[slot + 1], pose[slot + 2], pose[slot + 3] =
			wrist.X, math.max(wrist.Y, clearOf(palm, PALM, WRIST_UP)), wrist.Z, palm
	end
end

local function standPose(toad: TToad)
	local pose, clock = toad.Want, toad.Clock + toad.Phase
	table.move(REST, 1, CHANNELS, 1, pose)
	-- Its breath, its weight going from side to side, and the skin of its throat going as a toad's does, in runs.
	local breath = math.sin(clock * TAU * 0.42)
	local run = smooth(math.sin(clock * TAU * 0.17) * 2 + 0.6)
	local flutter = (0.5 - 0.5 * math.cos(clock * TAU * 2.7)) * run
	pose[BODY_Y] += 0.045 * breath
	pose[PITCH] += 1.3 * math.sin(clock * TAU * 0.42 - 0.7)
	pose[BODY_X] = 0.06 * math.sin(clock * TAU * 0.13)
	pose[ROLL] = 1.5 * math.sin(clock * TAU * 0.13 - 0.5)
	pose[SAC_Y] = -0.07 * flutter
	pose[SAC_Z] = 0.06 * flutter
end

local function landPose(toad: TToad, t: number)
	standPose(toad)
	local pose = toad.Want
	local hard = math.clamp(toad.Hard, 0.6, 1.5)
	local fade = smooth((t - 0.3) / 0.32)
	local rise = at(LAND.Rise, t)
	pose[BODY_Y] = mix(if rise > 0 then rise * math.min(hard, 1.25) else rise, pose[BODY_Y], fade)
	pose[PITCH] = mix(at(LAND.Pitch, t), pose[PITCH], fade)
	pose[JAW] = at(LAND.Jaw, t) * hard
	pose[SAC_Y] = mix(at(LAND.SacY, t), pose[SAC_Y], fade)
	pose[SAC_Z] = mix(math.min(at(LAND.SacZ, t) * hard, 0.38), pose[SAC_Z], fade)
	pose[EYES] = at(LAND.Eyes, t)
	-- Its limbs thrown wide by the slap, drawn in under it after.
	local wide = (1 - smooth((t - 0.1) / 0.4)) * 0.24 * hard
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		pose[ANKLE[index]] += side * wide * 0.7
		pose[WRIST[index]] += side * wide
		pose[WRIST[index] + 2] += wide * 0.3
	end
end

local function jumpPose(toad: TToad, climb: number)
	local pose = toad.Want
	local rise = at(JUMP.Rise, climb)
	pose[BODY_X], pose[BODY_Y], pose[BODY_Z] = 0, rise, 0
	pose[PITCH], pose[ROLL], pose[JAW] = at(JUMP.Pitch, climb), 0, at(JUMP.Jaw, climb)
	pose[SAC_Y], pose[SAC_Z], pose[EYES] = 0, 0, 0
	pose[KNEE_Y], pose[TURN] = at(JUMP.Knee, climb), at(JUMP.Turn, climb)
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		local slot = ANKLE[index]
		pose[slot] = side * at(JUMP.FootX, climb)
		pose[slot + 1] = 0.65 + rise + at(JUMP.FootY, climb)
		pose[slot + 2], pose[slot + 3] = at(JUMP.FootZ, climb), at(JUMP.Foot, climb)
		slot = WRIST[index]
		pose[slot] = side * at(JUMP.HandX, climb)
		pose[slot + 1] = 0.3 + rise + at(JUMP.HandY, climb)
		pose[slot + 2], pose[slot + 3] = at(JUMP.HandZ, climb), at(JUMP.Hand, climb)
	end
end

-- ---------------------------------------------------------------- what it does

-- Into `mode`, `t` seconds in. What it was is blended out of: the difference is kept and dies away (Step).
local function enter(toad: TToad, mode: TMode, t: number)
	toad.Mode, toad.Time = mode, t
end

local function newHop(toad: TToad)
	local random = toad.Random
	toad.Luck = 1 + random:NextNumber(-1, 1) * Tune.VARIES
	toad.Lead = -toad.Lead
end

-- How far the hop's own clock throws it off its body now.
local function offOf(toad: TToad): number
	if toad.Mode ~= "Hop" then return 0 end
	local gait = toad.Gait
	return (at(gait.Go, toad.Time) - Tune.RUN * toad.Time - gait.Middle) * toad.Amp
end

local function between(random: Random, range: { number }): number
	return random:NextNumber(range[1], range[2])
end

-- Its croak and its blinks, over whatever it stands like.
local function gestures(toad: TToad, dt: number)
	local pose = toad.Want
	local isCalm = toad.Mode == "Stand"
	if isCalm then
		toad.CroakDue -= dt
		if toad.CroakDue <= 0 and not toad.CroakAt then
			toad.CroakAt = toad.Clock
			toad.CroakDue = between(toad.Random, Tune.CROAK_EVERY) + Tune.CROAK_SECONDS
		end
	end
	local croakAt = toad.CroakAt
	if croakAt then
		local t = toad.Clock - croakAt
		if t >= Tune.CROAK_SECONDS or not isCalm then
			toad.CroakAt = nil
		else
			if t >= 0.24 and t - dt < 0.24 then cue(toad, "Croak", 1) end
			-- The young one answers, in its own way.
			if t >= 0.92 and t - dt < 0.92 then
				toad.Toadlet.Speed = 8.5
				cue(toad, "Pop", 0.5)
			end
			pose[BODY_Y] += at(CROAK.Rise, t)
			pose[PITCH] += at(CROAK.Pitch, t)
			local over = smooth(t / 0.1) * (1 - smooth((t - 1) / 0.15))
			pose[SAC_Y] = mix(pose[SAC_Y], at(CROAK.SacY, t), over)
			pose[SAC_Z] = mix(pose[SAC_Z], at(CROAK.SacZ, t), over)
			pose[JAW] += at(CROAK.Jaw, t)
			pose[EYES] += at(CROAK.Eyes, t)
		end
	end

	toad.BlinkDue -= dt
	if toad.BlinkDue <= 0 and isCalm then
		toad.BlinkAt = toad.Clock
		-- Now and then twice.
		toad.BlinkDue = if toad.Random:NextNumber() < 0.3 then 0.26 else between(toad.Random, Tune.BLINK_EVERY)
	end
	local blinkAt = toad.BlinkAt
	if not blinkAt then return end
	local u = (toad.Clock - blinkAt) / Tune.BLINK_SECONDS
	if u >= 1 then
		toad.BlinkAt = nil
		return
	end
	pose[EYES] = math.max(pose[EYES] - 0.34 * math.sin(math.pi * u), -0.34)
end

-- What hangs on it and who rides it: each behind the body's own fall and push, on a spring of its own.
local function hang(toad: TToad, climb: number, dt: number)
	local pose = toad.Pose
	local rise = pose[BODY_Y]
	local riseSpeed = (rise - toad.LastRise) / dt
	local fall = math.clamp((riseSpeed - toad.RiseSpeed) / dt, -420, 420)
	toad.LastRise, toad.RiseSpeed = rise, riseSpeed
	local goSpeed = (toad.Off - toad.LastOff) / dt
	toad.LastOff = toad.Off
	toad.GoPush += (math.clamp((goSpeed - toad.GoSpeed) / dt, -500, 500) - toad.GoPush) * (1 - math.exp(-dt * 40))
	toad.GoSpeed = goSpeed
	local push, side = toad.GoPush, toad.Bank

	-- The lantern hangs down its stalk: thrown ahead as the toad stops, back as it goes, nodded by the slap.
	local hung = toad.Hung
	springTo(toad.Lure[1], math.clamp(-push * 0.018 + fall * 0.022 + climb * 5, -13, 13), Tune.LURE, dt)
	springTo(toad.Lure[2], math.clamp(side * 0.7, -10, 10), Tune.LURE, dt)
	springTo(toad.Bud[1], math.clamp(-push * 0.05 + pose[PITCH] * 0.9 - 6 + climb * 8, -24, 24), Tune.BUD, dt)
	springTo(toad.Bud[2], math.clamp(side * 1.6 + pose[ROLL], -24, 24), Tune.BUD, dt)
	springTo(toad.Garden[1], math.clamp(-push * 0.03 - fall * 0.012 - climb * 5, -11, 11), Tune.GARDEN, dt)
	springTo(toad.Garden[2], math.clamp(side * 0.8, -9, 9), Tune.GARDEN, dt)
	hung[1], hung[2] = math.clamp(toad.Lure[1].Value, -12, 12), math.clamp(toad.Lure[2].Value, -10, 10)
	hung[3], hung[4] = math.clamp(toad.Bud[1].Value, -26, 26), math.clamp(toad.Bud[2].Value, -22, 22)
	hung[5], hung[6] = math.clamp(toad.Garden[1].Value, -8, 8), math.clamp(toad.Garden[2].Value, -5, 5)

	-- The young one sits on nothing but its own weight: the body drops from under it and comes up to meet it.
	local young = toad.Toadlet
	young.Speed -= (Tune.TOADLET_FALL + math.clamp(fall, -190, 260)) * dt
	young.Value += young.Speed * dt
	if young.Value <= 0 then
		young.Value = 0
		young.Speed = if young.Speed < -3 then math.min(-young.Speed * Tune.TOADLET_BOUNCE, 5) else 0
	elseif young.Value > Tune.TOADLET_MOST then
		young.Value = Tune.TOADLET_MOST
		young.Speed = math.min(young.Speed, 0)
	end
	springTo(toad.ToadletNod, math.clamp(-young.Speed * 2, -16, 16), Tune.GARDEN, dt)
	hung[7], hung[8] = young.Value, math.clamp(toad.ToadletNod.Value, -12, 12)

	-- So does its rider, who holds on: a little off the seat over the top, dropped back onto it a moment after the slap.
	local pop = toad.Pop
	pop.Speed -= (Tune.RIDER_FALL + math.clamp(fall, -170, 260)) * dt
	pop.Value += pop.Speed * dt
	if pop.Value <= 0 then
		pop.Value = 0
		pop.Speed = if pop.Speed < -4 then math.min(-pop.Speed * 0.16, 2) else 0
	elseif pop.Value > Tune.RIDER_POP then
		pop.Value = Tune.RIDER_POP
		pop.Speed = math.min(pop.Speed, 0)
	end
	-- Standing, it breathes and lets its legs swing, the two together.
	local idle = if toad.Mode == "Stand" then smooth(toad.Time) else 0
	local breath = math.sin((toad.Clock + toad.Phase) * TAU * 0.36)
	local swing = math.sin((toad.Clock + toad.Phase) * TAU * 0.55)
	springTo(
		toad.Chest,
		idle * 2.4 * breath + math.clamp(-push * 0.055 - riseSpeed * 0.35 + climb * -9, -17, 19),
		Tune.CHEST,
		dt
	)
	springTo(toad.Nod, math.clamp(-push * 0.04 - riseSpeed * 0.55 + climb * -8, -18, 18), Tune.NOD, dt)
	springTo(
		toad.Legs,
		idle * (4 + 5 * swing) + math.clamp(-riseSpeed * 0.7 + pop.Value * 30 - climb * 6, -10, 17),
		Tune.LEGS,
		dt
	)
end

-- One frame. `velocity`: the root's, in the world; `yaw`: the way its body faces (the root's, about the world's up);
-- `isOffFloor`: its Humanoid jumping or falling.
function toadHop.Step(toad: TToad, velocity: Vector3, yaw: number, isOffFloor: boolean, dt: number)
	dt = math.clamp(dt, 1 / 1000, 1 / 20)
	table.clear(toad.Cues)
	table.clear(toad.Strengths)
	toad.Clock += dt
	local gait = toad.Gait
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude

	-- The way it goes, in its body's space as the toad's is laid (its front the body's look).
	if speed > Tune.HALT then
		local look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local aside = Vector3.new(-look.Z, 0, look.X)
		local way = Vector3.new(-flat:Dot(aside), 0, flat:Dot(look)).Unit
		local eased = toad.Way:Lerp(way, 1 - math.exp(-Tune.WAY_RATE * dt))
		toad.Way = if eased.Magnitude > 0.05 then eased.Unit else way
	end
	local lastYaw = toad.LastYaw or yaw
	toad.LastYaw = yaw
	local turned = (yaw - lastYaw + math.pi) % TAU - math.pi
	toad.TurnRate += (turned / dt - toad.TurnRate) * (1 - math.exp(-12 * dt))

	-- The hop's size follows the speed, and what a whole hop throws it off its body with it.
	local share = speed / Tune.RUN
	local rate = math.clamp(1 + (share - 1) * Tune.RATE_SPEED, Tune.RATE_LEAST, Tune.RATE_MOST)
	local ease = 1 - math.exp(-Tune.AMP_RATE * dt)
	toad.Amp += (math.min(share / rate, 1.45) - toad.Amp) * ease
	toad.Size += (mix(Tune.LOW, 1, math.clamp(share, 0, 1)) - toad.Size) * ease

	local before = toad.Mode
	local offBefore = toad.Off
	if not isOffFloor then toad.GroundedAt = toad.Clock end
	local isAir = isOffFloor
		and (before == "Jump" or velocity.Y > Tune.AIRBORNE_SPEED or toad.Clock - toad.GroundedAt >= Tune.AIR_GRACE)
	if isAir then
		if before ~= "Jump" then
			enter(toad, "Jump", 0)
			if velocity.Y > Tune.AIRBORNE_SPEED then cue(toad, "Jump", 1) end
		end
		toad.Time += dt
		toad.FallSpeed = math.max(toad.FallSpeed, -velocity.Y)
	elseif before == "Jump" then
		toad.Hard = 1 + math.clamp(toad.FallSpeed / Tune.HARD_FALL, 0.1, 0.6)
		toad.FallSpeed = 0
		if speed > Tune.GO then
			newHop(toad)
			enter(toad, "Hop", 0)
		else
			enter(toad, "Settle", 0)
		end
		cue(toad, "Slam", toad.Hard)
	elseif before == "Hop" then
		local last = toad.Time
		local now = last + dt * rate
		if speed < Tune.HALT and now < gait.ShoveAt and math.abs(toad.Off) < 0.6 then
			enter(toad, "Stand", 0)
		else
			if last < gait.OffAt and now >= gait.OffAt then cue(toad, "Shove", toad.Size * toad.Luck) end
			if last < HAND_DOWN and now >= HAND_DOWN and toad.Hard <= 1 then
				cue(toad, "Land", toad.Size * toad.Luck)
			end
			if now >= gait.Cycle then
				now -= gait.Cycle
				toad.Hard = 1
				if speed < Tune.HALT then
					toad.Hard = toad.Size
					enter(toad, "Settle", now)
					cue(toad, "Land", toad.Size)
				else
					newHop(toad)
					toad.Time = now
				end
			else
				toad.Time = now
			end
		end
	elseif speed > Tune.GO then
		-- It shoves off out of the end of its coil: the body it carries is already going.
		toad.CroakAt = nil
		toad.Hard = 1
		newHop(toad)
		enter(toad, "Hop", gait.ShoveAt - math.min(gait.Sit * 0.45, 0.06))
	else
		toad.Time += dt
		if before == "Settle" and toad.Time >= Tune.SETTLE_SECONDS then enter(toad, "Stand", 0) end
	end

	local climb = 0
	local mode = toad.Mode
	if mode == "Jump" then
		climb = math.clamp(velocity.Y / Tune.JUMP_SPEED, -1, 1)
		jumpPose(toad, climb)
	elseif mode == "Hop" then
		hopPose(toad, toad.Time, toad.Amp)
	elseif mode == "Settle" then
		landPose(toad, toad.Time)
	else
		standPose(toad)
	end
	gestures(toad, dt)

	local want, pose, left = toad.Want, toad.Pose, toad.Left
	if mode ~= before then
		for index = 1, CHANNELS do
			left[index] = pose[index] - want[index]
		end
		toad.OffLeft = offBefore - offOf(toad)
	end
	local fade = math.exp(-Tune.BLEND * dt)
	for index = 1, CHANNELS do
		left[index] *= fade
		pose[index] = want[index] + left[index]
	end
	toad.OffLeft *= math.exp(-Tune.LAG_RATE * dt)
	toad.Off = math.clamp(offOf(toad) + toad.OffLeft, -Tune.OFF_MOST, Tune.OFF_MOST)

	-- It turns in the air and drags its turn while it sits.
	local isUp = mode == "Jump" or (mode == "Hop" and toad.Time > gait.ShoveAt)
	local follow = if isUp then Tune.TURN_AIR else Tune.TURN_SIT
	toad.Behind = math.clamp((toad.Behind + turned) * math.exp(-follow * dt), -Tune.TURN_MOST, Tune.TURN_MOST)
	local bank = if isUp then math.clamp(toad.TurnRate * Tune.BANK, -Tune.BANK_MOST, Tune.BANK_MOST) else 0
	toad.Bank += (bank - toad.Bank) * (1 - math.exp(-14 * dt))

	hang(toad, climb, dt)
	toadHop.Frames(pose, toad.Hung, toad.Frames)
	local off = toad.Way * toad.Off
	toad.Frame = CFrame.Angles(0, -toad.Behind, 0)
		* CFrame.new(-off.X, 0, -off.Z)
		* CFrame.Angles(0, 0, math.rad(toad.Bank))
		* CFrame.Angles(0, math.pi, 0)

	toad.LookDue -= dt
	if toad.LookDue <= 0 then
		local isLooking = toad.LookWant == 0 and mode == "Stand"
		toad.LookWant = if isLooking then toad.Random:NextNumber(-1, 1) * 46 else 0
		toad.LookDue = if isLooking then toad.Random:NextNumber(0.7, 1.4) else toad.Random:NextNumber(1.6, 3.4)
	end
	if mode ~= "Stand" then toad.LookWant = 0 end
	toad.Look += (toad.LookWant - toad.Look) * (1 - math.exp(-7 * dt))
end

-- Its rider this frame, in the toad's space (degrees): the seat's frame with the rider's pop in it, the chest's lean
-- forward and the head's nod on top of its ride's own, its look, and how much wider its thighs go.
function toadHop.Rider(toad: TToad): (CFrame, number, number, number, number)
	local body = toad.Frames.Body
	return body * CFrame.new(SEAT + Vector3.new(0, toad.Pop.Value, 0)),
		math.clamp(toad.Chest.Value, -18, 20),
		math.clamp(toad.Nod.Value, -20, 22),
		toad.Look,
		math.clamp(toad.Legs.Value, -10, 18)
end

-- Where its hands hold (the +x horn, the -x), in the toad's space.
function toadHop.Grips(toad: TToad): (Vector3, Vector3)
	local eyes = toad.Frames.Eyes
	return eyes * GRIP, eyes * (GRIP * Vector3.new(-1, 1, 1))
end

return toadHop
