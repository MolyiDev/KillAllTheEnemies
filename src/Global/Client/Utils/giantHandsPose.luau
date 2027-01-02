-- The Giant Hands' giant hands by time (GiantHandsCore's plan): where each of a hand's twelve parts is, `t` seconds after its
-- shot. A Slam breaks out as a fist, opens, is drawn back and falls flat; a Grab's claws come up as a cage and shut one after
-- another; a Clap's two hands stand up wide, draw back and are whipped together through the floor. Then the wrist goes under
-- first and the claws last. Every blow is on its beat's own second, its palm on the very floor (or on the other's palm).
-- Pure maths, no instance and no memory: a frame of a hand is the same whatever came before it.
--
-- A hand is worked out as a right one (the left is its mirror). Its own frame: the palm's middle at 0, fingers +Z, the palm
-- faces -Y, the thumb on +X. Keys are in studs of the plain hand (Size 1) and degrees, off the stand: the wrist where it comes
-- out of the floor, fingers straight up, the palm to `Facing`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)

local giantHandsPose = {}

local V = Vector3.new
local UP = Vector3.yAxis
local rad, sin, cos, exp, pi = math.rad, math.sin, math.cos, math.exp, math.pi
local Core = GiantHandsCore.Tune
local RISE, FALL, SHUT, GONE = Core.RISE, Core.FALL, Core.SHUT, Core.GONE
local CLAP_RISE, MEET, CLAP_GONE = Core.CLAP_RISE, Core.MEET, Core.CLAP_GONE

-- The model's joints (Assets/models/GunSources/GiantHands/rig_right.json), studs at Size 1. `Claw`: from a tip's joint to its
-- point.
type TFinger = { Name: string, Tip: string, At: Vector3, Joint: Vector3, Claw: Vector3 }
local RIG = table.freeze({
	-- The wrist's joint, and how far behind it the forearm's broken end is.
	Cuff = V(0, 0, -2.55),
	CuffEnd = -5.00,
	Fingers = {
		{
			Name = "FingerA",
			Tip = "TipA",
			At = V(1.84, 0.05, 1.95),
			Joint = V(0.32, 0.31, 2.9),
			Claw = V(0.22, -0.86, 2.87),
		},
		{
			Name = "FingerB",
			Tip = "TipB",
			At = V(0.61, 0.13, 2.28),
			Joint = V(0.09, 0.33, 3.16),
			Claw = V(0.08, -0.91, 3.01),
		},
		{
			Name = "FingerC",
			Tip = "TipC",
			At = V(-0.64, 0.13, 2.2),
			Joint = V(-0.1, 0.27, 3.04),
			Claw = V(-0.08, -0.9, 2.86),
		},
		{
			Name = "FingerD",
			Tip = "TipD",
			At = V(-1.84, 0.05, 1.85),
			Joint = V(-0.38, 0.23, 2.65),
			Claw = V(-0.3, -0.78, 2.45),
		},
	} :: { TFinger },
	Thumb = {
		Name = "Thumb",
		Tip = "TipThumb",
		At = V(2.02, -0.25, -0.85),
		Joint = V(1.93, -0.05, 1.8),
		Claw = V(1.3, -0.56, 2.07),
	} :: TFinger,
	-- What a right thumb turns about to shut.
	ThumbAxis = V(0.495, -0.315, -0.81),
	-- How far under the palm's middle its underside is.
	Flat = 1.12,
})
giantHandsPose.Rig = RIG

-- ================================================================ Curves

-- A channel: its keys in order, each { second, value, speed as it comes, speed as it leaves } (one speed: the same for both;
-- none: 0), a cubic between two.
type TChannel = { { number } }

local function at(channel: TChannel, t: number): number
	local before = channel[1]
	if t <= before[1] then return before[2] end
	for index = 2, #channel do
		local after = channel[index]
		if t < after[1] then
			local span = after[1] - before[1]
			local u = (t - before[1]) / span
			local u2 = u * u
			local u3 = u2 * u
			local leaves = before[4] or before[3] or 0
			return before[2] * (2 * u3 - 3 * u2 + 1)
				+ leaves * span * (u3 - 2 * u2 + u)
				+ after[2] * (3 * u2 - 2 * u3)
				+ (after[3] or 0) * span * (u3 - u2)
		end
		before = after
	end
	return before[2]
end

giantHandsPose.Curve = at

-- What a blow leaves in a joint: a shiver from second `from`, `hz` times a second, dying at `decay`.
local function ring(t: number, from: number, hz: number, decay: number): number
	local since = t - from
	if since <= 0 then return 0 end
	return exp(-decay * since) * sin(2 * pi * hz * since)
end

-- -1 to 1, its own for each shot and each `salt`.
local function own(count: number, salt: number): number
	local raw = sin(count * 12.9898 + salt * 78.233) * 43758.5453
	return (raw - math.floor(raw)) * 2 - 1
end

-- ================================================================ The three moves

-- Up, Ahead: the wrist off the stand. Pitch: the fingers' lean from straight up to `Facing` (90: flat on the floor, palm down;
-- under 0 leaning back). Forearm: the cuff's own. Knuckle and Tip: each finger's two turns shut. Late: how much later the last
-- finger is than the first (by the shot's ORDERS). Splay: 1 as wide as its fingers go. Thumb, TipThumb: its turn shut and
-- its tip's. Hold, Dig: how much the floor has the claws (0 to 1) and how deep.
type TMove = { [string]: TChannel }

local SLAM: TMove = {
	Up = {
		{ 0.03, -12 },
		{ 0.09, -9.6, 66 },
		{ RISE, -3.9, 125 },
		{ 0.182, 2.2, 70 },
		{ 0.214, 3.1, 0 },
		{ 0.26, 2.4, -14 },
		{ 0.295, 2, 0 },
		{ 0.32, 2.2, 14 },
		{ 0.36, 3, 8 },
		{ FALL, 1.12, -50, 5 },
		{ 0.458, 1.3, 0 },
		{ 0.5, 1.12, 0 },
		{ 0.64, 1.12, 0 },
		{ 0.71, 1.6, 0 },
		{ 0.86, -1.5, -16 },
		{ 0.98, -3, -10 },
		{ 1.14, -7.2, -38 },
		{ GONE, -13, -42 },
	},
	Ahead = {
		{ 0, 0 },
		{ 0.215, 0.1, -4 },
		{ 0.3, -1.1, 0 },
		{ FALL, 2, 22, 6 },
		{ 0.47, 2.15, 0 },
		{ 0.66, 2.1, 0 },
		{ 0.86, 1.1, -6 },
		{ 1, 0.3, -3 },
		{ GONE, -0.3, 0 },
	},
	Pitch = {
		{ 0, -5 },
		{ 0.19, -6, 0 },
		{ 0.215, -9, -280 },
		{ 0.27, -38, -200 },
		{ 0.29, -41, 0 },
		{ 0.325, -26, 800 },
		{ 0.365, 20, 1350 },
		{ FALL, 90, 1350, -170 },
		{ 0.455, 86, 0 },
		{ 0.497, 90, 60, 0 },
		{ 0.64, 90, 0 },
		{ 0.71, 92, 0 },
		{ 0.86, 62, -230 },
		{ 0.98, 42, -110 },
		{ 1.14, 24, -90 },
		{ GONE, 12, 0 },
	},
	Forearm = { { 0, 0 }, { 0.215, -2 }, { 0.3, -12, 0 }, { FALL, 14, 120, 0 }, { 0.66, 12 }, { 0.9, 8 }, { GONE, 0 } },
	Knuckle = {
		{ 0, 84 },
		{ 0.204, 86, 0 },
		{ 0.276, -8, -700 },
		{ 0.3, -16, 0 },
		{ 0.33, -12, 0 },
		{ 0.4, -34, -60 },
		{ FALL, -33, 300 },
		{ 0.455, 12, 300 },
		{ 0.49, 12, 0 },
		{ 0.64, 20, 0 },
		{ 0.74, 26, 0 },
		{ 0.83, -12, 0 },
		{ 0.96, -8, 60 },
		{ 1.12, 26, 240 },
		{ GONE, 56, 0 },
	},
	Tip = {
		{ 0, 124 },
		{ 0.208, 125, 0 },
		{ 0.284, 2, -800 },
		{ 0.308, -12, 0 },
		{ 0.4, -16, 0 },
		{ FALL + 0.01, -15, 300 },
		{ 0.465, -4, 0 },
		{ 0.55, 0, 40 },
		{ 0.68, 34, 200 },
		{ 0.75, 38, 0 },
		{ 0.85, 4, 0 },
		{ 0.98, 12, 100 },
		{ 1.14, 46, 160 },
		{ GONE, 60, 0 },
	},
	Late = { { 0, 0 }, { 0.17, 1 }, { 0.32, 1 }, { 0.42, 0.45 }, { 0.55, 1 }, { 0.8, 1.1 }, { 1, 1.9 } },
	Splay = {
		{ 0.2, 0 },
		{ 0.3, 1.25, 0 },
		{ 0.4, 0.8 },
		{ 0.46, 1.15 },
		{ 0.66, 1.15 },
		{ 0.84, 1, 0 },
		{ 1.05, 0.7 },
		{ GONE, 0.2 },
	},
	Thumb = {
		{ 0.19, 76 },
		{ 0.27, -6, 0 },
		{ 0.4, -14 },
		{ 0.47, 6 },
		{ 0.6, 4 },
		{ 0.72, 24, 0 },
		{ 0.84, -6, 0 },
		{ 1, 4, 60 },
		{ 1.2, 50 },
	},
	TipThumb = {
		{ 0.19, 24 },
		{ 0.29, -4, 0 },
		{ 0.4, -10 },
		{ 0.48, 6 },
		{ 0.6, 4 },
		{ 0.72, 26, 0 },
		{ 0.86, 0, 0 },
		{ 1.02, 8, 40 },
		{ 1.2, 40 },
	},
	Hold = { { FALL, 0 }, { 0.46, 1, 0 }, { 0.72, 1, 0 }, { 0.81, 0, 0 } },
	Dig = { { FALL, 0 }, { 0.47, 0.25, 0 }, { 0.6, 0.38 }, { 0.74, 0.4 }, { 0.81, 0.1 } },
	Sway = {
		{ 0, 0 },
		{ 0.2, 0, 0 },
		{ 0.29, 24, 0 },
		{ 0.34, -4, -900 },
		{ 0.385, -34, 0 },
		{ FALL, -20 },
		{ 0.5, 0, 0 },
	},
}

-- `Facing` turned round: its palm looks back at the holder, so the fingers come over from the far side.
local GRAB: TMove = {
	Up = {
		{ 0.03, -9 },
		{ 0.09, -7, 60 },
		{ RISE, -2.1, 104 },
		{ 0.175, 0.3, 24 },
		{ 0.2, 0.7, 0 },
		{ 0.26, 0.1, 0 },
		{ 0.34, 1.5, 32 },
		{ SHUT, 2.7, 18, 14 },
		{ 0.425, 3.2, 0 },
		{ 0.475, 2.7, 0 },
		{ 0.53, 3.8, 0 },
		{ 0.585, 1.9, -30, 18 },
		{ 0.625, 2.7, 0 },
		{ 0.67, 2.5, 0 },
		{ 0.745, 3, 0 },
		{ 0.88, 1, -15 },
		{ 0.98, 0, -12 },
		{ 1.14, -4.8, -42 },
		{ GONE, -10.8, -40 },
	},
	Ahead = {
		{ 0, 2.9 },
		{ 0.26, 2.9 },
		{ SHUT, 1.3, -10 },
		{ 0.44, 0.7, 0 },
		{ 0.74, 0.7 },
		{ 1.1, 0.2 },
		{ GONE, 0 },
	},
	Pitch = {
		{ 0, -72 },
		{ 0.16, -74, 0 },
		{ 0.25, -84, 0 },
		{ 0.33, -62, 480 },
		{ SHUT, -34, 480 },
		{ 0.43, -10, 0 },
		{ 0.475, -16, 0 },
		{ 0.53, -36, 0 },
		{ 0.585, 10, 700, -200 },
		{ 0.63, -10, 0 },
		{ 0.67, -6, 0 },
		{ 0.745, -20, 0 },
		{ 0.9, -4, 60 },
		{ 1.02, 2, 0 },
		{ 1.15, -8, 0 },
		{ GONE, 0, 0 },
	},
	Forearm = { { 0, -6 }, { 0.26, -10 }, { 0.44, -4 }, { 0.7, -4 }, { GONE, 0 } },
	Knuckle = {
		{ 0, 58 },
		{ 0.13, 60, 0 },
		{ 0.23, 30, 0 },
		{ 0.27, 33, 120 },
		{ SHUT, 82, 560, 200 },
		{ 0.405, 87, 0 },
		{ 0.45, 80, 0 },
		{ 0.5, 82 },
		{ 0.59, 87, 0 },
		{ 0.66, 83, 0 },
		{ GONE, 84 },
	},
	Tip = {
		{ 0, 22 },
		{ 0.13, 20, 0 },
		{ 0.23, 40, 0 },
		{ 0.29, 38, 0 },
		{ SHUT + 0.012, 118, 1250, 300 },
		{ 0.42, 126, 0 },
		{ 0.46, 120, 0 },
		{ 0.59, 126, 0 },
		{ 0.66, 122, 0 },
		{ GONE, 124 },
	},
	-- As they shut the last is on the beat and the others before it.
	Late = { { 0, 1 }, { 0.2, 1 }, { 0.3, -0.9 }, { 0.42, -0.9 }, { 0.6, 0 } },
	Splay = { { 0.1, 1.6 }, { 0.23, 2.3, 0 }, { 0.3, 1.9 }, { SHUT, 0.1, -6 }, { 0.43, -0.1 } },
	Thumb = {
		{ 0.13, 16 },
		{ 0.23, -4, 0 },
		{ 0.33, 4, 60 },
		{ 0.415, 78, 700 },
		{ 0.445, 83, 0 },
		{ 0.5, 75, 0 },
		{ 0.59, 80, 0 },
		{ 0.66, 76 },
	},
	TipThumb = { { 0.13, 20 }, { 0.3, 26, 0 }, { 0.38, 34 }, { 0.43, 26, 0 }, { 0.5, 24 } },
}

-- `Ahead` of a Clap is a share of the way from its wrist to where the two palms meet.
local CLAP: TMove = {
	Up = {
		{ 0.04, -13 },
		{ 0.1, -10, 64 },
		{ CLAP_RISE, -4.2, 112 },
		{ 0.215, 1.8, 56 },
		{ 0.25, 2.9, 0 },
		{ 0.32, 1.9, 0 },
		{ 0.44, 2.2, 0 },
		{ 0.5, 1.4, 0 },
		{ MEET, 1.9, 8, 24 },
		{ 0.6, 2.5, 0 },
		{ 0.68, 1.9, 0 },
		{ 0.98, 1.6, -4 },
		{ 1.15, -1, -16 },
		{ 1.36, -6.6, -34 },
		{ CLAP_GONE, -13, -50 },
	},
	Ahead = {
		{ 0, 0 },
		{ 0.24, 0 },
		{ 0.42, -0.2, 0 },
		{ 0.455, -0.17, 2.4 },
		{ MEET, 1, 15.5, -2 },
		{ 0.6, 0.975, 0 },
		{ 0.635, 1, 1, -1.2 },
		{ 0.75, 0.86, 0 },
		{ 0.95, 0.84, -0.1 },
		{ CLAP_GONE, 0.74, 0 },
	},
	Pitch = {
		{ 0, 0 },
		{ 0.2, 3, 0 },
		{ 0.4, -30, 0 },
		{ 0.47, -33, 0 },
		{ 0.53, -14, 420 },
		{ MEET, 0, 380, 0 },
		{ 0.635, 0, 0 },
		{ 0.75, -13, 0 },
		{ 0.88, -9, 0 },
		{ 1.2, -24, -30 },
		{ 1.42, -12, 0 },
		{ CLAP_GONE, -8, 0 },
	},
	Forearm = { { 0, 0 }, { 0.4, -8 }, { 0.5, 14 }, { MEET, 4, 0 }, { 0.75, -4 }, { CLAP_GONE, 0 } },
	Knuckle = {
		{ 0, 46 },
		{ 0.17, 48, 0 },
		{ 0.27, -4, -260 },
		{ 0.33, -14, 0 },
		{ 0.44, -8, 0 },
		{ 0.53, -16, -40 },
		{ MEET, -14, 300 },
		{ 0.585, 1, 700, 0 },
		{ 0.61, -2, 0 },
		{ 0.66, 0 },
		{ 0.8, 14, 0 },
		{ 1.05, 22, 0 },
		{ 1.35, 44, 0 },
		{ CLAP_GONE, 40 },
	},
	Tip = {
		{ 0, 44 },
		{ 0.18, 46, 0 },
		{ 0.28, 4, -240 },
		{ 0.35, -6, 0 },
		{ 0.45, 0, 0 },
		{ 0.54, -14, 0 },
		{ 0.595, -2, 300, 0 },
		{ 0.7, 0 },
		{ 0.85, 20, 0 },
		{ 1.1, 30 },
		{ 1.35, 52, 0 },
		{ CLAP_GONE, 46 },
	},
	Late = { { 0, 1.3 }, { 0.4, 1.3 }, { 0.5, 0.35 }, { 0.62, 0.35 }, { 0.8, 1.6 } },
	Splay = { { 0.17, 0.1 }, { 0.32, 1.7, 0 }, { 0.5, 1.2 }, { MEET, 0.5 }, { 0.8, 0.8 }, { 1.2, 0.2 } },
	Thumb = { { 0.18, 40 }, { 0.32, -10, 0 }, { 0.5, -13 }, { 0.585, -4 }, { 0.8, 8 }, { 1.3, 40 } },
	TipThumb = { { 0.18, 30 }, { 0.32, 0, 0 }, { 0.54, -8 }, { 0.6, -4 }, { 0.85, 14 }, { 1.3, 40 } },
}

local MOVES: { [GiantHandsCore.TKind]: TMove } = table.freeze({ Slam = SLAM, Grab = GRAB, Clap = CLAP })

local Tune = table.freeze({ GRAB_ASIDE = 64 })
-- Seconds between the first finger and the last, and how wide the outer fingers are turned out (degrees at a Splay of 1).
local LATE = 0.042
local SPLAY = table.freeze({ 7, 2.4, -2.4, -7 })
-- The order the fingers go in, by the shot: each finger's place, 0 the first and 1 the last.
local ORDERS = table.freeze({
	{ 0, 0.3, 0.62, 1 },
	{ 0.2, 0, 0.5, 1 },
	{ 0.85, 0.35, 0, 0.6 },
	{ 1, 0.62, 0.3, 0 },
})

local BEATS: { [GiantHandsCore.TKind]: { [string]: number } } = table.freeze({
	Slam = table.freeze({ Crack = 0, Rise = RISE, Open = FALL - 0.14, Fall = FALL, Sink = 0.72 }),
	Grab = table.freeze({ Crack = 0, Rise = RISE, Open = SHUT - 0.12, Shut = SHUT, Sink = 0.76 }),
	Clap = table.freeze({ Crack = 0, Rise = CLAP_RISE, Open = MEET - 0.24, Meet = MEET, Sink = 0.95 }),
}) :: any
-- Something of it is over the floor from this second.
local OUT_AT = table.freeze({ Slam = 0.11, Grab = 0.1, Clap = 0.12 })

-- ================================================================ A hand

-- The turn of a finger's knuckle that puts its claw `height` studs over the floor (`over`: its root's height over it, `up` the
-- world's up as the splayed finger has it, `reach` the claw from the root at a straight knuckle), the one nearer `near`; nil
-- where it cannot.
local function knuckleFor(over: number, up: Vector3, reach: Vector3, height: number, near: number): number?
	local a = up.Y * reach.Y + up.Z * reach.Z
	local b = up.Z * reach.Y - up.Y * reach.Z
	local most = math.sqrt(a * a + b * b)
	local want = (height - over - up.X * reach.X) / math.max(most, 1e-4)
	if want <= -1 or want >= 1 then return nil end
	local middle, off = math.atan2(b, a), math.acos(want)
	local one, two = middle + off, middle - off
	one -= 2 * pi * math.round((one - near) / (2 * pi))
	two -= 2 * pi * math.round((two - near) / (2 * pi))
	return if math.abs(one - near) < math.abs(two - near) then one else two
end

-- Writes the world's frame of each part's pivot (the model's twelve) of hand `handIndex` of `plan`, `t` seconds after the shot, into `out`.
function giantHandsPose.Write(plan: GiantHandsCore.TPlan, handIndex: number, t: number, out: { [string]: CFrame })
	local hand = plan.Hands[handIndex]
	local kind, count = plan.Kind, plan.Count
	local move = MOVES[kind]
	local size, side = hand.Size, hand.Side
	local isSlam, isGrab, isClap = kind == "Slam", kind == "Grab", kind == "Clap"
	local facing = hand.Facing
	-- A Grab's palm looks back at the holder, and a little aside: a fist seen from straight before it is an open hand.
	if isGrab then facing = CFrame.Angles(0, rad(Tune.GRAB_ASIDE * side + 9 * own(count, 1)), 0) * -facing end

	-- The stand: +Z up, the palm (-Y) to `facing`.
	local back = -facing
	local stand = CFrame.fromMatrix(hand.At, back:Cross(UP), back, UP)

	-- No two alike: turned, leaned and rolled a little; the two of a Clap match, or their palms would not.
	local turned = rad(if isSlam then 7 * own(count, 1) else 0)
	local leaned = rad(if isClap then 0 else 5 * own(count, 2))
	local pitchDeg = at(move.Pitch, t)
	local upright = 1 - math.clamp(math.abs(pitchDeg) / 90, 0, 1)
	local pitch = rad(pitchDeg)
	local up, ahead = at(move.Up, t), at(move.Ahead, t)
	local rolled, heave = 0, 0
	local floor = hand.At.Y
	local blow = plan.Blows[#plan.Blows]

	-- The shock of it, the wrist first.
	local wrist: Vector3
	if isSlam then
		pitch += rad(5) * ring(t, 0.182, 11, 20) * math.clamp((0.33 - t) / 0.1, 0, 1)
		rolled = rad(2) * ring(t, FALL, 12, 17) + rad(3) * ring(t, 0.63, 9, 9)
		leaned += rad(at(move.Sway, t))
		-- It falls on the floor that is there, a step higher or lower than where it came out.
		local rises = blow.Center.Y - floor
		local lands = math.clamp((t - 0.3) / (FALL - 0.3), 0, 1) * math.clamp((0.95 - t) / 0.25, 0, 1)
		local away = V(blow.Center.X - hand.At.X, 0, blow.Center.Z - hand.At.Z).Magnitude
		pitch -= math.atan2(rises, math.max(away, 1)) * lands
		wrist = UP * (rises * 0.35 * lands)
		floor += rises * lands
	elseif isGrab then
		pitch += rad(4) * ring(t, 0.17, 12, 22)
		-- Shaken once, as a thing in a fist is, and trembling with how hard it holds.
		local strains = math.clamp((t - SHUT) / 0.05, 0, 1) * math.clamp((0.8 - t) / 0.08, 0, 1)
		rolled = rad(9) * ring(t, 0.475, 6.2, 9) + rad(1.1) * strains * sin(t * 148)
		pitch += rad(0.9) * strains * sin(t * 121 + 1)
		heave = 0.4 * ring(t, 0.475, 6.2, 9)
		wrist = UP * (heave * 0.4 * size) + stand.XVector * (heave * size * side)
	else
		pitch += rad(4) * ring(t, 0.215, 9, 15) * math.clamp((0.42 - t) / 0.1, 0, 1)
		rolled = rad(2.5) * ring(t, MEET, 13, 11)
		-- The palm's own face is on the middle as they meet; on the way in it swings round on the holder's side.
		local to = blow.Center - hand.At
		local way = to:Dot(facing) - RIG.Flat * size
		local bend = sin(pi * math.clamp((t - 0.3) / (MEET - 0.3), 0, 1))
		wrist = facing * (way * ahead)
			- plan.Way * (2.1 * size * bend)
			+ UP * (to.Y * math.clamp(ahead, 0, 1) + 0.16 * size * math.abs(ring(t, MEET, 17, 16)))
		ahead = 0
	end
	wrist += hand.At + facing * (ahead * size) + UP * (up * size)

	local turn = stand.Rotation * CFrame.Angles(0, 0, turned * side) * CFrame.Angles(0, leaned * side * upright, 0)
	local palm = CFrame.new(wrist)
		* turn
		* CFrame.Angles(pitch, 0, 0)
		* CFrame.Angles(0, 0, rolled * side)
		* CFrame.new(-RIG.Cuff * size)
	out.Palm = palm
	out.Cuff = CFrame.new(wrist) * turn * CFrame.Angles(rad(at(move.Forearm, t)), 0, 0)

	local splay = at(move.Splay, t)
	local late = at(move.Late, t) * LATE
	local order = ORDERS[count % #ORDERS + 1]
	local hold = if isSlam then at(move.Hold, t) else 0
	local mirror = V(side, 1, 1)
	for index, finger in RIG.Fingers do
		local place = order[index]
		-- A Grab's last finger is on the beat.
		local fingerAt = if isGrab then t - late * (if late < 0 then 1 - place else place) else t - late * place
		local knuckle, tip = rad(at(move.Knuckle, fingerAt)), rad(at(move.Tip, fingerAt))
		-- The shock reaches the claws last.
		if isSlam then
			knuckle += rad(5) * ring(t, 0.2 + 0.02 * index, 12, 18) * math.clamp((0.33 - t) / 0.1, 0, 1)
			tip += rad(6) * ring(t, FALL + 0.05 + 0.012 * place, 13, 15)
		elseif isClap then
			knuckle += rad(3.5) * ring(t, MEET + 0.03, 14, 12)
			tip += rad(5) * ring(t, MEET + 0.045, 14, 11)
		end

		local base = palm
			* CFrame.new(finger.At * mirror * size)
			* CFrame.Angles(0, rad(SPLAY[index]) * splay * side, 0)
		local joint = finger.Joint * mirror
		if hold > 0 then
			-- On the floor its claws are where the floor has them: one bites after another.
			local grips = math.clamp(hold * 1.5 - place * 0.5, 0, 1)
			local claw = finger.Claw
			local reach = joint
				+ V(claw.X * side, claw.Y * cos(tip) - claw.Z * sin(tip), claw.Y * sin(tip) + claw.Z * cos(tip))
			local found = knuckleFor(
				base.Position.Y - floor,
				base:VectorToObjectSpace(UP),
				reach * size,
				-at(move.Dig, t) * size,
				knuckle
			)
			if found then
				knuckle += (found - knuckle) * grips
			end
		end
		local frame = base * CFrame.Angles(knuckle, 0, 0)
		out[finger.Name] = frame
		out[finger.Tip] = frame * CFrame.new(joint * size) * CFrame.Angles(tip, 0, 0)
	end

	-- The thumb, last: shut toward the palm about its own side, and over it.
	local thumb = RIG.Thumb
	local thumbAt = t - math.max(late, 0) * 1.1
	local joint = thumb.Joint * mirror
	-- In the mirror an axis is turned round as well.
	local axis = RIG.ThumbAxis * V(1, side, side)
	local frame = palm * CFrame.new(thumb.At * mirror * size) * CFrame.fromAxisAngle(axis, rad(at(move.Thumb, thumbAt)))
	out.Thumb = frame
	out.TipThumb = frame * CFrame.new(joint * size) * CFrame.fromAxisAngle(axis, rad(at(move.TipThumb, thumbAt)))
end

-- Whether anything of a hand of `plan` is over the floor `t` seconds after the shot.
function giantHandsPose.IsOut(plan: GiantHandsCore.TPlan, t: number): boolean
	return t >= OUT_AT[plan.Kind] and t < plan.Gone
end

-- The seconds of `plan`'s beats: its blows', when its second move begins (Open) and when it starts down (Sink).
function giantHandsPose.Beats(plan: GiantHandsCore.TPlan): { [string]: number }
	return BEATS[plan.Kind]
end

return table.freeze(giantHandsPose)
