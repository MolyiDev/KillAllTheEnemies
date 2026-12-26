-- How an emote's body is acted: a pose is every part's turn in the body's own terms (channels), each sprung toward it on
-- its own pace; keys are passed on a curve, each part a little late on its own; a stride (the reference walk's legs) and
-- feet of its own under it; a hand can be put on a point. The engine Kane and Doc's dap was acted on
-- (StationController/Commander, with its films' smoothing), whose place alone has it: an emote is played in both.
-- Everything is in the studs of an avatar's own size: whoever draws a bigger body grows it (Joints). Plain module.
local StarterPlayer = game:GetService("StarterPlayer")
local springStep = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.springStep)

local Acting = {}

-- Channels: torso place (3) and turn (3), head turn (3), then right arm, left arm, right leg, left leg turns (3 each),
-- then how far both arms are drawn up and out of their shoulders. Turns are CFrame.Angles(x, y, z): x forward and up,
-- y about the limb, z out to the side (the left's out is negative).
local COUNT = 23
local TORSO, HEAD, ARM_R, ARM_L, LEG_R, LEG_L, RAISE = 1, 7, 10, 13, 16, 19, 22
Acting.CHANNELS = table.freeze({ TORSO = TORSO, HEAD = HEAD, ARM_R = ARM_R, ARM_L = ARM_L })
-- Which channels go together, and how many seconds late each group is on its keys.
local GROUPS = table.freeze({
	{ From = 1, To = 6, Late = 0 },
	{ From = 7, To = 9, Late = 0.05 },
	{ From = 10, To = 12, Late = 0.03 },
	{ From = 13, To = 15, Late = 0.07 },
	{ From = 16, To = 21, Late = 0 },
	{ From = 22, To = 23, Late = 0.03 },
})

-- A channel's share of a pose's pace, and how fast a standing body's parts come to a pose, one after another (times the
-- pace): the torso leads, the left arm is last.
local PACE, FOLLOW = table.create(COUNT, 1), table.create(COUNT, 2.2)
for i = 1, COUNT do
	if i < HEAD then
		FOLLOW[i] = 3.4
	elseif i < ARM_R then
		PACE[i], FOLLOW[i] = 0.82, 2.7
	elseif i < ARM_L or i >= RAISE then
		PACE[i], FOLLOW[i] = 0.9, 2.2
	elseif i < LEG_R then
		PACE[i], FOLLOW[i] = 0.76, 1.8
	else
		FOLLOW[i] = 1.8
	end
end

local Tune = table.freeze({
	-- How fast the stride comes and goes.
	GAIT_RATE = 7,
	-- A hand put on a point comes this far out of or into its shoulder (R6's elbow) to reach it.
	SLIDE_OUT = 0.3,
	SLIDE_IN = 0.55,
	-- A foot steps once it is this far off where the stance wants it (studs, radians), the other down; both may be off
	-- the floor only past FOOT_RUSH. A step's seconds (and more for each stud of it) and how high it goes (the same).
	FOOT_OFF = 0.32,
	FOOT_TURN = 0.45,
	FOOT_RUSH = 1.25,
	FOOT_TIME = table.freeze({ 0.17, 0.07 }),
	FOOT_RISE = table.freeze({ 0.14, 0.2 }),
	-- The leg tips this much of the way after a hip that has moved off its foot; the knee ahead as it is carried over.
	FOOT_FOLLOW = 0.42,
	FOOT_KNEE = 0.3,
	-- A stood leg's top is never further off its hip than this: it is tipped back to it from its sole, up to LEG_TIP,
	-- and past that the whole leg is brought along. (A front leg tipped the other way stood a stud and a half off its
	-- body.)
	LEG_GAP = 0.2,
	LEG_TIP = 0.8,
	-- And in a stride or between two moves: free this far, and never past this much more.
	HIP_FREE = 0.25,
	HIP_MORE = 0.2,
	-- The weight over the foot that is down while the other is carried: across, the roll with it, the sink, and its pace.
	SWAY = table.freeze({ 0.13, 0.035, 0.05 }),
	SWAY_RATE = 11,
	-- Moved over its feet it leans that way (radians for each stud a second), its speed read this smoothly; and a foot
	-- comes down this many seconds ahead of the body.
	LEAN_SPEED = table.freeze({ 0.03, 0.02 }),
	SPEED_RATE = 14,
	FOOT_LEAD = 0.1,
	-- The eyes: how stiff the head turns onto what it looks at, the share the chest takes, and how far a neck goes.
	LOOK_RATE = 9,
	LOOK_CHEST = 0.16,
	LOOK_YAW = 1,
	LOOK_PITCH = 0.6,
	-- The hips of a stride drop from one leg to the other in a frame or two: eased this fast, the feet left where they are.
	RIDE_RATE = 26,
	-- A stride's planted foot: the share of its cycle it is down for, and the furthest its leg is moved over to keep it.
	PLANT_FROM = 0.03,
	PLANT_TO = 0.5,
	PLANT_MOST = 0.7,
})

-- One leg of the reference walk (Animations.md 56) at sixteenths of its cycle from the moment it lands ahead: its swing
-- (degrees, under 0 ahead of the hip), its top ahead of the hip, and how far it is slid up its own length.
local REF_SWING = { -25, -18, -7, 4, 14, 26, 36, 40, 43, 47, 49, 46, 34, 14, -8, -22 }
local REF_AHEAD =
	{ 0.49, 0.46, 0.42, 0.35, 0.19, -0.11, -0.36, -0.40, -0.32, -0.20, 0.01, 0.36, 0.64, 0.67, 0.58, 0.52 }
local REF_ALONG =
	{ -0.11, -0.08, 0.0, 0.04, 0.03, -0.06, -0.22, -0.28, -0.28, -0.25, -0.08, 0.26, 0.51, 0.44, 0.22, 0.01 }
-- A few quick steps to somebody, upright (Commander's Jog, whose numbers say what each is).
local JOG = table.freeze({
	Reach = 1.15,
	Lean = 0.16,
	Nod = 0.05,
	Drop = 0.08,
	Twist = 0.1,
	Roll = 0.02,
	Sway = 0.02,
	Swing = 0.6,
	Ahead = 0.16,
	Out = 0.14,
	Late = 0.06,
	Head = 0.02,
	Bob = 0.035,
})
-- A stood leg's top sits a little ahead of the hip.
local STAND_AHEAD = 0.12

-- Where each part turns: about this point of its Part0 and this one of its own (the torso's own middle first).
Acting.PIVOTS = table.freeze({
	Vector3.zero,
	Vector3.new(0, 1, 0),
	Vector3.new(1, 0.5, 0),
	Vector3.new(-1, 0.5, 0),
	Vector3.new(0.5, -1, 0),
	Vector3.new(-0.5, -1, 0),
})
Acting.OWN = table.freeze({
	Vector3.zero,
	Vector3.new(0, -0.5, 0),
	Vector3.new(-0.5, 0.5, 0),
	Vector3.new(0.5, 0.5, 0),
	Vector3.new(0, 1, 0),
	Vector3.new(0, 1, 0),
})
local PIVOTS, OWN = Acting.PIVOTS, Acting.OWN
Acting.SLIDE_OUT = Tune.SLIDE_OUT

export type TPose = { number }
-- { { second, pose } }, in order of time.
export type TKeys = { { any } }

type TFoot = {
	Spot: Vector3,
	Yaw: number,
	Lean: number,
	LeanSpeed: number,
	From: Vector3,
	FromYaw: number,
	-- Seconds into its step, nil while it is down.
	Age: number?,
	For: number,
	Rise: number,
}

export type TActing = {
	Value: { number },
	Velocity: { number },
	Target: { number },
	-- The target as a standing body's parts are let come to it (IsSoft: any body's, one let go of).
	Aim: { number },
	IsSoft: boolean,
	Frequency: number,
	Damping: number,
	-- "Air": the pose's own legs. "Stand": on feet of its own, stepped. "Jog": a stride as fast as Frame goes.
	Mode: string,
	-- Where the body is (its root as it would stand); its feet are 3 under it.
	Frame: CFrame,
	-- What it looks at, and the point its left hand is on by PalmShare (0 to 1); both in Frame's space of places.
	LookPoint: Vector3?,
	Palm: Vector3?,
	PalmShare: number,
	-- How far out of its shoulder that arm comes for it.
	Stretch: number,
	-- How much of the pose's arms stays over a stride.
	Keep: number,
	-- Each part about its pivot, as last worked out: the torso off Frame, the rest off the torso. The head's is before its
	-- look, and Head with it.
	Turns: { CFrame },
	Head: CFrame,
	-- The rest is the engine's own.
	Shown: { number },
	Gait: number,
	Phase: number,
	WasAt: Vector3?,
	Speed: Vector3,
	Feet: { TFoot }?,
	Want: { { number } },
	Sway: number,
	SwaySpeed: number,
	Dip: number,
	LookYaw: number,
	LookPitch: number,
	LookYawSpeed: number,
	LookPitchSpeed: number,
	Planted: { { At: Vector3?, Off: Vector3 } },
	Ride: number?,
	-- What it is let out of when its legs change source: the offsets, how old and how long.
	Blend: { From: { CFrame }, Offsets: { CFrame }?, Age: number, For: number }?,
	Was: { CFrame }?,
}

-- ============================== Poses and curves ==============================

-- Where a pose puts the two feet of a standing body when its legs' turns cannot say it: right then left, each across and
-- ahead of the root, and the leg's lean.
local FEET: { [TPose]: { { number } } } = {}

-- A pose from its parts, the rest at 0. Raise: both arms up and out of their shoulders (studs).
function Acting.Pose(spec: { [string]: { number } }): TPose
	local out = table.create(COUNT, 0)
	local starts: { [string]: number } =
		{ Torso = TORSO, Head = HEAD, ArmR = ARM_R, ArmL = ARM_L, LegR = LEG_R, LegL = LEG_L, Raise = RAISE }
	for name, start in starts do
		local values = spec[name]
		if values then table.move(values, 1, #values, start, out) end
	end
	table.freeze(out)
	if spec.FootR and spec.FootL then FEET[out] = { spec.FootR, spec.FootL } end

	return out
end

local HOLD_LEAST = 0.4
-- The curve through `keys` at `t` as the four keys it is made of (their places) and the share each has: every key is
-- passed at the slope between its neighbours, so nothing stops at one; level before the first and after the last.
local function shares(keys: TKeys, t: number): (number, number, number, number, number, number, number, number)
	local count = #keys
	if t <= keys[1][1] then return 1, 1, 1, 1, 0, 1, 0, 0 end
	if t >= keys[count][1] then return count, count, count, count, 0, 1, 0, 0 end

	local i = 1
	while keys[i + 1][1] < t do
		i += 1
	end
	local before, after = math.max(i - 1, 1), math.min(i + 2, count)
	local from, to = keys[i][1], keys[i + 1][1]
	local long = to - from
	local s = (t - from) / long
	local s2, s3 = s * s, s * s * s
	local leave = if before < i then (s3 - 2 * s2 + s) * long / (to - keys[before][1]) else 0
	local reach = if after > i + 1 then (s3 - s2) * long / (keys[after][1] - from) else 0
	local share = 3 * s2 - 2 * s3
	-- A long hold (two keys alike) is held: carried through at the slope it came with, it bowed out and back for seconds.
	if long > HOLD_LEAST and keys[i][2] == keys[i + 1][2] then return i, i, i, i, 0, 1, 0, 0 end
	return before, i, i + 1, after, -leave, 1 - share - reach, share + leave, reach
end

-- The curve through numbers or Vector3s at `t`.
function Acting.At(keys: TKeys, t: number): any
	local a, b, c, d, wa, wb, wc, wd = shares(keys, t)
	return keys[a][2] * wa + keys[b][2] * wb + keys[c][2] * wc + keys[d][2] * wd
end

-- The last of `list` begun by `t`, and its place.
function Acting.Due(list: { { any } }, t: number): ({ any }?, number)
	local now, place = nil, 0
	for index, entry in list do
		if entry[1] > t then break end
		now, place = entry, index
	end

	return now, place
end

function Acting.Ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end
Acting.Wrap = wrap

function Acting.YawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

-- ============================== The parts ==============================

local function limb(v: { number }, start: number, index: number, up: number, out: number): CFrame
	return CFrame.new(PIVOTS[index] + Vector3.new(out, up, 0))
		* CFrame.Angles(v[start], v[start + 1], v[start + 2])
		* CFrame.new(-OWN[index])
end

-- Each part's frame on its Part0 for channel values. A standing body's legs stay where they stand while the torso tips,
-- turns and sinks over them; a body sunk below its hips takes them with it.
local function frames(v: { number }): { CFrame }
	local torso = CFrame.new(v[TORSO], v[TORSO + 1], v[TORSO + 2])
		* CFrame.Angles(v[TORSO + 3], v[TORSO + 4], v[TORSO + 5])
	local ride = math.clamp((-v[TORSO + 1] - 0.5) / 0.4, 0, 1)
	local stood = torso:ToObjectSpace(
		CFrame.new(v[TORSO] * 0.55, 0, v[TORSO + 2] * 0.35) * CFrame.Angles(0, v[TORSO + 4] * 0.35, 0)
	)
	local under = stood:Lerp(CFrame.identity, ride)
	return {
		torso,
		limb(v, HEAD, 2, 0, 0),
		limb(v, ARM_R, 3, v[RAISE], v[RAISE + 1]),
		limb(v, ARM_L, 4, v[RAISE], -v[RAISE + 1]),
		under * limb(v, LEG_R, 5, 0, 0),
		under * limb(v, LEG_L, 6, 0, 0),
	}
end

-- What pose `v` wants of the two feet: its own, or where its legs' turns put their soles, never wider or longer than a
-- stance is.
local function footing(v: TPose): { { number } }
	local known = FEET[v]
	if known then return known end
	local parts = frames(v)
	local made = {}
	for i, side in { 1, -1 } do
		local leg = parts[1] * parts[4 + i]
		local sole = leg * Vector3.new(0, -1, 0)
		local up = leg.UpVector
		made[i] = {
			side * math.clamp(sole.X * side, 0.4, 0.82),
			math.clamp(-sole.Z, -0.65, 0.6),
			math.clamp(math.atan2(-up.Z, up.Y), -0.3, 0.35),
		}
	end
	FEET[v] = made

	return made
end

-- A left arm's frame on the torso for its hand to be on `point` (the torso's space): turned as the poses turn an arm, so
-- going to or from a pose never swings it the other way round its length, slid out of or into its shoulder to reach.
local ARM_HAND = Vector3.new(0.5, -1.5, 0)
local ARM_LONG = ARM_HAND.Magnitude
local ARM_PHASE = math.atan2(ARM_HAND.Y, ARM_HAND.X)
local function armTo(point: Vector3, stretch: number): CFrame
	-- Worked out for the right arm, and mirrored.
	local shoulder = PIVOTS[3]
	local to = Vector3.new(-point.X, point.Y, point.Z) - shoulder
	local d, a = to.Unit, ARM_HAND.Unit
	local spread = math.acos(math.clamp(d.X, -1, 1))
	local z = spread - ARM_PHASE
	local low = a.X * math.sin(z) + a.Y * math.cos(z)
	if low > 0 then
		z = -spread - ARM_PHASE
		low = a.X * math.sin(z) + a.Y * math.cos(z)
	end
	local x = if math.abs(low) > 1e-4 then math.atan2(d.Z / low, d.Y / low) else 0
	local at = shoulder + d * math.clamp(to.Magnitude - ARM_LONG, -Tune.SLIDE_IN, stretch)
	return CFrame.new(-at.X, at.Y, at.Z) * CFrame.Angles(x, 0, -z) * CFrame.new(-OWN[4])
end

-- ============================== The stride ==============================

-- A periodic curve through sixteen evenly spaced keys at `u` (0 to 1).
local function loop16(keys: { number }, u: number): number
	local at = (u % 1) * 16
	local i = math.floor(at)
	local s = at - i
	local v0, v1, v2, v3 = keys[(i - 1) % 16 + 1], keys[i % 16 + 1], keys[(i + 1) % 16 + 1], keys[(i + 2) % 16 + 1]
	local m1, m2 = (v2 - v0) / 2, (v3 - v1) / 2
	local s2, s3 = s * s, s * s * s
	return (2 * s3 - 3 * s2 + 1) * v1 + (s3 - 2 * s2 + s) * m1 + (-2 * s3 + 3 * s2) * v2 + (s3 - s2) * m2
end

-- How much of the weight a leg at `p` of its cycle carries.
local function stance(p: number): number
	p %= 1
	return if p < 0.3 then Acting.Ease(p / 0.08) else 1 - Acting.Ease((p - 0.5) / 0.08)
end

-- One leg at `p`: its swing (radians, forward and up), its top ahead of the hip, its slide.
local function leg(p: number, g: number): (number, number, number)
	local swing = math.rad(loop16(REF_SWING, p)) * JOG.Reach * g
	local ahead = STAND_AHEAD + (loop16(REF_AHEAD, p) * JOG.Reach - STAND_AHEAD) * g
	return -swing, ahead, loop16(REF_ALONG, p) * g
end

-- The studs a body goes in one cycle: how far a planted sole travels back under it over its stance.
local function soleAt(p: number): number
	local x, ahead, along = leg(p, 1)
	return ahead + (2 - along) * math.sin(x)
end
local CYCLE_STUDS = (soleAt(0) - soleAt(0.5)) / 0.5

-- The stride's parts at phase `p` (the left leg's; the right is half a cycle on), at gait `g`, over pose values `v`.
local function stride(v: { number }, p: number, g: number): { CFrame }
	local u = table.clone(v)
	local wave = 2 * math.pi
	local function mix(i: number, value: number)
		u[i] = v[i] * (1 - g) + g * value
	end
	-- How much a foot's landing is in the body now: twice a cycle, a little after each foot comes down.
	local landed = (0.5 + 0.5 * math.cos(2 * wave * (p - 0.08))) ^ 2
	local headLanded = (0.5 + 0.5 * math.cos(2 * wave * (p - 0.13))) ^ 2
	local twist = JOG.Twist * math.cos(wave * (p - 0.02))
	mix(TORSO, JOG.Sway * math.sin(wave * (p - 0.04)))
	mix(TORSO + 2, 0.08)
	mix(TORSO + 3, -(JOG.Lean + JOG.Nod * landed))
	mix(TORSO + 4, twist)
	mix(TORSO + 5, -JOG.Roll * math.sin(wave * (p - 0.04)))
	mix(HEAD, JOG.Head - JOG.Bob * headLanded + JOG.Nod * 0.6 * landed)
	mix(HEAD + 1, -0.7 * twist)
	mix(HEAD + 2, 0.4 * JOG.Roll * math.sin(wave * (p - 0.12)))
	local right = wave * (p - 0.05 - JOG.Late)
	local left = wave * (p - 0.09 - JOG.Late)
	mix(ARM_R, JOG.Ahead + JOG.Swing * (math.cos(right) + 0.12 * math.cos(2 * right + 0.6)))
	mix(ARM_R + 2, JOG.Out + 0.03 * math.cos(right))
	mix(ARM_L, JOG.Ahead * 0.9 - JOG.Swing * 0.92 * (math.cos(left) - 0.1 * math.cos(2 * left + 1.1)))
	mix(ARM_L + 2, -(JOG.Out * 0.94 + 0.03 * math.cos(left)))

	-- The hips at the height the legs that carry the weight stand them at, their soles on the floor (3 under the root).
	local legs = {}
	local high, weights = 0, 0
	for i, at in { p + 0.5, p } do
		local x, ahead, along = leg(at, g)
		local need = -2 - (along - 2) * math.cos(x)
		local w = stance(at) + 1e-3
		high += need * w
		weights += w
		legs[i] = { x, ahead, along }
	end
	u[TORSO + 1] = v[TORSO + 1] * (1 - g) + g * (high / weights - JOG.Drop * landed)
	local parts = frames(u)
	local torso = parts[1]
	local pelvis = CFrame.new(u[TORSO], u[TORSO + 1], u[TORSO + 2]) * CFrame.Angles(0, u[TORSO + 4] * 0.5, 0)
	for i, side in { 0.5, -0.5 } do
		local x, ahead, along = legs[i][1], legs[i][2], legs[i][3]
		-- No sole goes under the floor: a leg whose sole would takes it in its knee.
		local sole = pelvis.Y - 1 + (along - 2) * math.cos(x) - 0.2 * math.abs(math.sin(x))
		along += math.max(-3 - sole, 0) / math.max(math.cos(x), 0.4)
		local mine = pelvis * CFrame.new(side, -1, -ahead) * CFrame.Angles(x, 0, 0) * CFrame.new(0, along - 1, 0)
		parts[4 + i] = parts[4 + i]:Lerp(torso:ToObjectSpace(mine), g)
	end
	return parts
end

-- A stride's feet held where they came down until they lift, the leg moved over whole, then let back on the way through.
local function hold(body: TActing, parts: { CFrame }, dt: number)
	local torso = body.Frame * parts[1]
	for i, at in { body.Phase + 0.5, body.Phase } do
		local plant = body.Planted[i]
		local p = at % 1
		local sole = torso * parts[4 + i] * Vector3.new(0, -1, 0)
		if p >= Tune.PLANT_FROM and p < Tune.PLANT_TO then
			local spot = plant.At or sole + plant.Off
			plant.At = spot
			local off = (spot - sole) * Vector3.new(1, 0, 1)
			plant.Off = if off.Magnitude > Tune.PLANT_MOST then off.Unit * Tune.PLANT_MOST else off
		else
			plant.At = nil
			plant.Off *= math.exp(-9 * dt)
		end
		if plant.Off.Magnitude > 1e-3 then parts[4 + i] = torso:ToObjectSpace(torso * parts[4 + i] + plant.Off) end
	end
end

-- ============================== Feet of its own ==============================

-- The tip nearest `own` that puts a leg's top within LEG_GAP of a hip `ahead` of its sole.
local function tipTo(ahead: number, own: number): number
	local least = math.asin(math.clamp((ahead - Tune.LEG_GAP) / 2, -1, 1))
	local most = math.asin(math.clamp((ahead + Tune.LEG_GAP) / 2, -1, 1))
	return math.clamp(math.clamp(own, least, most), -Tune.LEG_TIP, Tune.LEG_TIP)
end

-- A standing body's feet, a frame: each kept on its spot or stepped to where the stance wants it, ahead of a body that is
-- going somewhere; and the legs over them.
local function tread(body: TActing, v: { number }, parts: { CFrame }, dt: number)
	local frame = body.Frame
	local yaw = Acting.YawOf(frame.LookVector)
	local floor = frame.Position.Y - 3
	local torso = frame * parts[1]
	local want = body.Want
	local feet = body.Feet
	if not feet then
		local stood: { TFoot } = table.create(2)
		for i, foot in want do
			local spot = frame * Vector3.new(foot[1], 0, -foot[2])
			stood[i] = {
				Spot = spot,
				Yaw = yaw,
				Lean = foot[3],
				LeanSpeed = 0,
				From = spot,
				FromYaw = yaw,
				Age = nil,
				For = 0.2,
				Rise = 0.2,
			}
		end
		feet = stood
		body.Feet = stood
	end
	local made = feet :: { TFoot }
	-- Whichever is furthest off is stepped, the other down (or both, thrown far).
	local worst, most = 0, 0
	for i, foot in made do
		if foot.Age then continue end
		local goal = frame * Vector3.new(want[i][1], 0, -want[i][2]) + body.Speed * Tune.FOOT_LEAD
		local off = ((goal - foot.Spot) * Vector3.new(1, 0, 1)).Magnitude
		local need = math.max(off / Tune.FOOT_OFF, math.abs(wrap(yaw - foot.Yaw)) / Tune.FOOT_TURN)
		local other = made[3 - i]
		local isFree = not other.Age or (other.Age :: number) > other.For * 0.7 or off > Tune.FOOT_RUSH
		if need > 1 and need > most and isFree then
			worst, most = i, need
		end
	end
	if worst > 0 then
		local foot = made[worst]
		local goal = frame * Vector3.new(want[worst][1], 0, -want[worst][2])
		local off = math.min(((goal - foot.Spot) * Vector3.new(1, 0, 1)).Magnitude, 2)
		foot.From, foot.FromYaw, foot.Age = foot.Spot, foot.Yaw, 0
		foot.For = Tune.FOOT_TIME[1] + Tune.FOOT_TIME[2] * off
		foot.Rise = Tune.FOOT_RISE[1] + Tune.FOOT_RISE[2] * off
	end

	local carried = 0
	local rate = math.clamp(body.Frequency, 6, 13)
	for i, foot in made do
		local wanted = want[i]
		local lift, knee = 0, 0
		local age = foot.Age
		if age then
			age += dt
			local u = math.min(age / foot.For, 1)
			local share = u * u * (3 - 2 * u)
			local goal = frame * Vector3.new(wanted[1], 0, -wanted[2])
				+ body.Speed * (math.max(foot.For - age, 0) + Tune.FOOT_LEAD)
			foot.Spot = foot.From:Lerp(goal, share)
			foot.Yaw = foot.FromYaw + wrap(yaw - foot.FromYaw) * share
			local up = math.sin(math.pi * u)
			lift, knee = foot.Rise * up * up, Tune.FOOT_KNEE * up * up
			carried += if i == 1 then -up else up
			foot.Age = if u >= 1 then nil else age
		end
		-- Its lean: the stance's, and after the hip when the body has moved off the foot.
		local at = frame:PointToObjectSpace(foot.Spot)
		local lean = wanted[3] + Tune.FOOT_FOLLOW * math.clamp(wanted[2] + at.Z, -1.2, 1.2)
		foot.Lean, foot.LeanSpeed = springStep(foot.Lean, foot.LeanSpeed, lean, rate, 1, dt)
		local side = if i == 1 then 0.5 else -0.5
		-- Where its hip is from its sole, the way the foot points: how far ahead, and across.
		local hip = torso * Vector3.new(side, -1, 0)
		local reach = CFrame.Angles(0, -foot.Yaw, 0) * (hip - foot.Spot)
		local tip = tipTo(-reach.Z, foot.Lean + knee)
		local across = -tipTo(reach.X, -math.asin(math.clamp((at.X - side - v[TORSO] * 0.55) / 2, -0.5, 0.5)))
			* math.cos(tip)
		-- The box's lowest edge on the floor.
		local high = 0.5 * math.abs(math.sin(tip)) + 0.5 * math.abs(math.sin(across)) * math.cos(tip)
		local stands = CFrame.new(foot.Spot.X, floor + high + lift, foot.Spot.Z)
			* CFrame.Angles(0, foot.Yaw, 0)
			* CFrame.Angles(-tip, 0, 0)
			* CFrame.Angles(0, 0, across)
			* CFrame.new(0, 1, 0)
		local gap = hip - stands * Vector3.yAxis
		if gap.Magnitude > Tune.LEG_GAP then
			local short = gap * (1 - Tune.LEG_GAP / gap.Magnitude)
			-- Never down through the floor.
			stands += Vector3.new(short.X, math.max(short.Y, 0), short.Z)
		end
		parts[4 + i] = torso:ToObjectSpace(stands)
	end
	-- The weight over the foot that stays (read by the next frame's pose).
	body.Sway, body.SwaySpeed = springStep(body.Sway, body.SwaySpeed, carried, Tune.SWAY_RATE, 1, dt)
	body.Dip += (math.abs(carried) - body.Dip) * (1 - math.exp(-Tune.SWAY_RATE * dt))
end

-- ============================== One body ==============================

-- A body acted from the channels `value` (going at `velocity`), standing at `frame`.
function Acting.New(value: { number }, velocity: { number }, frame: CFrame): TActing
	return {
		Value = table.clone(value),
		Velocity = table.clone(velocity),
		Target = table.clone(value),
		Aim = table.clone(value),
		IsSoft = false,
		Frequency = 14,
		Damping = 0.8,
		Mode = "Air",
		Frame = frame,
		LookPoint = nil,
		Palm = nil,
		PalmShare = 0,
		Stretch = Acting.SLIDE_OUT,
		Keep = 0,
		Turns = table.create(6, CFrame.identity),
		Head = CFrame.identity,
		Shown = table.create(COUNT, 0),
		Gait = 0,
		Phase = 0,
		WasAt = nil,
		Speed = Vector3.zero,
		Feet = nil,
		Want = { { 0.5, 0, 0 }, { -0.5, 0, 0 } },
		Sway = 0,
		SwaySpeed = 0,
		Dip = 0,
		LookYaw = 0,
		LookPitch = 0,
		LookYawSpeed = 0,
		LookPitchSpeed = 0,
		Planted = { { At = nil, Off = Vector3.zero }, { At = nil, Off = Vector3.zero } },
		Ride = nil,
		Blend = nil,
		Was = nil,
	}
end

function Acting.Empty(): { number }
	return table.create(COUNT, 0)
end

-- The channels that turn the head and both arms as `turns` has them (each about its pivot), into `into`.
function Acting.Read(turns: { CFrame }, into: { number })
	for index, start in { [2] = HEAD, [3] = ARM_R, [4] = ARM_L } do
		local x, y, z = turns[index]:ToEulerAnglesXYZ()
		into[start], into[start + 1], into[start + 2] = x, y, z
	end
end

-- `body` on its keys at `t`, each part as late as it is.
function Acting.Follow(body: TActing, keys: TKeys, t: number)
	local target = body.Target
	body.IsSoft = false
	for _, group in GROUPS do
		local a, b, c, d, wa, wb, wc, wd = shares(keys, t - group.Late)
		local pa, pb, pc, pd = keys[a][2], keys[b][2], keys[c][2], keys[d][2]
		for i = group.From, group.To do
			target[i] = pa[i] * wa + pb[i] * wb + pc[i] * wc + pd[i] * wd
		end
	end
	if body.Mode ~= "Stand" then return end
	-- The stance of the pose it is on. A foot already on its way lands where it was going: a new one is for the next step.
	local _, _, c = shares(keys, t)
	local wanted, feet = footing(keys[c][2]), body.Feet
	local now = table.create(2)
	for i = 1, 2 do
		now[i] = if feet and feet[i].Age then body.Want[i] else wanted[i]
	end
	body.Want = now
end

-- Its legs' source from here, eased from how it moves now over `seconds`.
function Acting.SetMode(body: TActing, mode: string, seconds: number)
	if body.Mode == mode then return end
	body.Mode = mode
	if mode == "Stand" then
		body.Feet = nil
		table.move(body.Value, 1, COUNT, 1, body.Aim)
		body.Sway, body.SwaySpeed, body.Dip = 0, 0, 0
	end
	local before = body.Was
	if not before then return end
	-- It goes on at the speed it has: the pose a frame on from the last two.
	local from = table.create(6)
	for i, turn in body.Turns do
		from[i] = turn * (before[i]:Inverse() * turn)
	end
	body.Blend = { From = from, Offsets = nil, Age = 0, For = seconds }
end

-- Its parts eased, one after another, back to `pose` from how they move now, on the pose's own legs; one let go of in its
-- run strides on (its legs stopped dead under a body that goes on running).
function Acting.LetGo(body: TActing, pose: TPose, rate: number)
	if body.Mode ~= "Jog" then Acting.SetMode(body, "Air", 0.2) end
	table.move(pose, 1, COUNT, 1, body.Target)
	table.move(body.Value, 1, COUNT, 1, body.Aim)
	body.IsSoft, body.Frequency, body.Damping = true, rate, 0.85
	body.LookPoint = nil
end

-- A push on one channel (radians or studs a second): a jolt its spring takes back.
function Acting.Kick(body: TActing, channel: number, speed: number)
	body.Velocity[channel] += speed
end

local function look(body: TActing, torso: CFrame, dt: number)
	local yaw, pitch = 0, 0
	local point = body.LookPoint
	if point then
		local to = (body.Frame * torso):PointToObjectSpace(point) - Vector3.new(0, 1.5, 0)
		yaw = Tune.LOOK_YAW * math.tanh(math.atan2(-to.X, -to.Z) / Tune.LOOK_YAW)
		pitch = math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z))
		pitch = Tune.LOOK_PITCH * math.tanh(pitch / Tune.LOOK_PITCH)
	end
	body.LookYaw, body.LookYawSpeed = springStep(body.LookYaw, body.LookYawSpeed, yaw, Tune.LOOK_RATE, 0.9, dt)
	body.LookPitch, body.LookPitchSpeed =
		springStep(body.LookPitch, body.LookPitchSpeed, pitch, Tune.LOOK_RATE, 0.9, dt)
end

-- A frame of the body at Frame: its Turns.
function Acting.Step(body: TActing, dt: number)
	if dt <= 0 then return end
	local frame = body.Frame
	local isStood, isStriding = body.Mode == "Stand", body.Mode == "Jog"
	local at = frame.Position
	local went = if body.WasAt then (at - body.WasAt) * Vector3.new(1, 0, 1) / dt else Vector3.zero
	body.WasAt = at
	body.Speed += (went - body.Speed) * (1 - math.exp(-Tune.SPEED_RATE * dt))

	-- The pose's springs.
	local value, speeds, target = body.Value, body.Velocity, body.Target
	if isStood or body.IsSoft then
		local aim = body.Aim
		for i = 1, COUNT do
			aim[i] += (target[i] - aim[i]) * (1 - math.exp(-FOLLOW[i] * body.Frequency * dt))
		end
		target = aim
	end
	for i = 1, COUNT do
		value[i], speeds[i] = springStep(value[i], speeds[i], target[i], body.Frequency * PACE[i], body.Damping, dt)
	end

	local shown = body.Shown
	table.move(value, 1, COUNT, 1, shown)
	if isStood then
		shown[TORSO] += Tune.SWAY[1] * body.Sway
		shown[TORSO + 5] -= Tune.SWAY[2] * body.Sway
		shown[TORSO + 1] -= Tune.SWAY[3] * body.Dip
		local along = frame:VectorToObjectSpace(body.Speed)
		shown[TORSO + 3] += Tune.LEAN_SPEED[1] * along.Z
		shown[TORSO + 5] -= Tune.LEAN_SPEED[2] * along.X
	end
	shown[TORSO + 4] += Tune.LOOK_CHEST * body.LookYaw
	local parts = frames(shown)

	-- The stride over it, as fast as the body goes.
	local pace = if isStriding then went.Magnitude else 0
	body.Gait += ((if pace > 0.5 then 1 else 0) - body.Gait) * (1 - math.exp(-Tune.GAIT_RATE * dt))
	if body.Gait > 0.004 then
		body.Phase = (body.Phase + math.max(pace, 1.5 * body.Gait) / CYCLE_STUDS * dt) % 1
		local posed = parts
		parts = stride(shown, body.Phase, Acting.Ease(body.Gait))
		if isStriding then hold(body, parts, dt) end
		parts[3] = parts[3]:Lerp(posed[3], body.Keep)
		parts[4] = parts[4]:Lerp(posed[4], body.Keep)
	end
	if not isStriding then
		-- What a stride's planted foot was held off by is let go of slowly.
		for _, plant in body.Planted do
			plant.At = nil
			plant.Off *= math.exp(-14 * dt)
		end
	end
	if isStood then tread(body, shown, parts, dt) end
	local high = parts[1].Y
	local ride = if isStriding and body.Ride
		then body.Ride + (high - body.Ride) * (1 - math.exp(-Tune.RIDE_RATE * dt))
		else high
	body.Ride = ride
	if isStriding and math.abs(ride - high) > 1e-4 then
		local off = Vector3.new(0, ride - high, 0)
		parts[1] += off
		local back = parts[1].Rotation:Inverse() * -off
		parts[5] += back
		parts[6] += back
	end

	local made = table.create(6)
	for i, part in parts do
		made[i] = CFrame.new(-PIVOTS[i]) * part * CFrame.new(OWN[i])
	end
	-- Turned about its shoulder to where its hand goes: from middle to middle, it went through the chest on the way.
	local palm = body.Palm
	if palm and body.PalmShare > 0 then
		local arm = armTo((frame * parts[1]):PointToObjectSpace(palm), body.Stretch)
		made[4] = made[4]:Lerp(CFrame.new(-PIVOTS[4]) * arm * CFrame.new(OWN[4]), math.min(body.PalmShare, 1))
	end

	-- Eased out of how it moved when its legs changed source.
	local blend = body.Blend
	if blend then
		local offsets = blend.Offsets
		if not offsets then
			local from: { CFrame } = table.create(6)
			for i = 1, 6 do
				from[i] = made[i]:Inverse() * blend.From[i]
			end
			offsets, blend.Offsets = from, from
		end
		blend.Age += dt
		local left = 1 - Acting.Ease(blend.Age / blend.For)
		for i = 1, 6 do
			made[i] *= CFrame.identity:Lerp((offsets :: { CFrame })[i], left)
		end
		if left <= 0 then body.Blend = nil end
	end
	-- However it moved: a leg's top stays on its hip.
	for i = 5, 6 do
		local off = made[i].Position
		local over = off.Magnitude - Tune.HIP_FREE
		if over <= 0 then continue end
		local kept = Tune.HIP_FREE + Tune.HIP_MORE * (1 - math.exp(-over / Tune.HIP_MORE))
		made[i] = made[i].Rotation + off.Unit * kept
	end
	body.Was, body.Turns = body.Turns, made

	-- The head to what it looks at, over the pose.
	look(body, parts[1], dt)
	body.Head = CFrame.Angles(0, body.LookYaw, 0) * CFrame.Angles(body.LookPitch, 0, 0) * made[2]
end

return Acting
