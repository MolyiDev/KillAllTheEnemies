-- The emotes' own dances, beside the Decoy's (decoyPose, whose rows and signs these are written in: a slide and a turn a
-- part, limbs in the torso's axes, the seventh row the whole body's hop and facing). Each is a function of its own seconds.
-- FLOSS is measured off a reference at 30 frames a second: a swing is 8 frames, and six make a round: front, front, behind,
-- and the same from the other side; the hips always go against the arms, the head stays where it is.
-- HUSS boxes on one curve through all of it, and breathes out on every punch (Animations.md 82). AURA gathers, is thrown up
-- and hangs there. COPY ME goes through COPY, pose after pose.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)

local Dances = {}

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local plant, leanTo = decoyPose.Plant, decoyPose.LeanTo
local TORSO, HEAD, ARM_R, ARM_L, LEG_R, LEG_L, WHOLE = 1, 2, 3, 4, 5, 6, 7

Dances.SWING = 8 / 30
Dances.SWINGS = 24
-- HUSS: its punches (the second the fist is all the way out, which hand), a breath on every one,
-- in bursts as the original has them; what it gets out of the way of between; and the one the rest was for, thrown in a leap:
-- off the floor, down again, and the hop back from there (seconds); how high and how far (studs).
Dances.LAST = 5.86
Dances.LEAPS = table.freeze({ Off = 5.66, Down = 6.1, Back = 6.5, Home = 6.92, High = 1.8, Far = 3 })
Dances.PUNCHES = table.freeze({
	{ 0.62, 2 },
	{ 0.86, 1 },
	{ 1.06, 2 },
	{ 1.3, 1 },
	{ 2.52, 1 },
	{ 2.76, 2 },
	{ 2.98, 1 },
	{ 4, 1 },
	{ 4.12, 2 },
	{ 4.24, 1 },
	{ 4.36, 2 },
	{ 4.48, 1 },
	{ 4.6, 2 },
	{ 4.72, 1 },
	{ 4.84, 2 },
	{ 4.96, 1 },
	{ 5.08, 2 },
	{ Dances.LAST, 1 },
}) :: { { any } }
Dances.DODGES = table.freeze({ 2.14, 3.7 })
-- AURA: thrown up at LIFTS; then a pulse every PULSE, each third one the big one.
Dances.LIFTS = 0.46
Dances.PULSES_FROM = 1.7
Dances.PULSE = 1.5
Dances.HIGH = 2.7
-- COPY ME: the little Decoy out of the hand, and each pose it lands in.
Dances.RELEASE = 0.92
Dances.COPY = table.freeze({
	{ At = 1.72, Pose = "TPose" },
	{ At = 2.78, Pose = "Arabesque" },
	{ At = 3.78, Pose = "Handstand" },
	{ At = 4.72, Pose = "Split" },
	{ At = 5.6, Pose = "Zombie" },
	{ At = 6.44, Pose = "Dab" },
	{ At = 7.2, Pose = "Victory" },
})
Dances.COPY_ENDS = 8.7
-- How long after the doll each of them is in its pose: whoever threw it, and whoever copies.
Dances.BEHIND = table.freeze({ CopyMe = 0.07, CopyThem = 0.13 })

Dances.ROUNDS = table.freeze({
	Floss = Dances.SWING * Dances.SWINGS,
	Huss = 7.2,
	Aura = 600,
	CopyMe = 60,
	CopyThem = 60,
})

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 to 1 from `t` = 0 on a spring of `hertz`, past it and back by how little it is damped.
local function sprung(t: number, hertz: number, damping: number): number
	if t <= 0 then return 0 end
	local w = 2 * pi * hertz
	local wd = w * math.sqrt(1 - damping * damping)
	return 1 - math.exp(-damping * w * t) * (cos(wd * t) + damping * w / wd * sin(wd * t))
end
Dances.Sprung = sprung

-- Up in `rise` seconds from `t` = 0 and away over `fall`.
local function bump(t: number, rise: number, fall: number): number
	if t <= 0 or t >= rise + fall then return 0 end
	return if t < rise then smooth(t / rise) else 1 - smooth((t - rise) / fall)
end

local function clear(rows: decoyPose.TRows)
	for _, row in rows do
		for channel = 1, 6 do
			row[channel] = 0
		end
	end
end

-- `rows` a `share` of the way to `pose`, its parts from `first` to `last`.
local function toward(rows: decoyPose.TRows, pose: decoyPose.TRows, share: number, first: number?, last: number?)
	if share == 0 then return end
	for part = first or 1, last or 6 do
		local row, goal = rows[part], pose[part]
		for channel = 1, 6 do
			row[channel] += (goal[channel] - row[channel]) * share
		end
	end
end

-- ============================== Floss ==============================

-- A round is six swings, each a pose the arms get to and hang in a moment: to one side and the other, the far arm across the
-- front, but behind the back on the third, so it is mirrored round to round. The parts go from each to the next on one
-- curve, still only at the ends of it, and each a little after the last: hips, chest, the arm that leads, the other, the head.
local LATE = table.freeze({ Hips = -0.12, Chest = -0.03, Out = 0, Across = 0.08, Head = 0.1 })
local SWINGS: { { Side: number, Torso: { number }, Right: { number }, Left: { number } } } = {}
for index = 1, 6 do
	local side = if index % 2 == 1 then 1 else -1
	local isBehind = index % 3 == 0
	-- Straight out, level; lower when the other one is behind.
	local out = { side * 0.06, 0.12, 0, if isBehind then -10 else 14, 0, side * (if isBehind then 69 else 96) }
	local across = if isBehind
		then { side * 0.25, -0.12, 1.03, 0, 0, side * 44 }
		else { side * 0.62, -0.28, -1.03, 0, 0, side * 70 }
	SWINGS[index] = {
		Side = side,
		Torso = { 0, 0, 0, 0, side * (if isBehind then 13 else -15), 0 },
		Right = if side == 1 then out else across,
		Left = if side == 1 then across else out,
	}
end

-- The swing `at` is going from and to, and how far: hung at both ends, fast through the middle.
local function between(at: number): (number, number, number)
	local count = math.floor(at)
	local swing = cos(pi * (at - count))
	return count % 6 + 1, (count + 1) % 6 + 1, 0.5 - 0.5 * swing * (1.32 - 0.32 * swing * swing)
end

local function floss(rows: decoyPose.TRows, seconds: number)
	clear(rows)
	local at = seconds / Dances.SWING
	local torso, head = rows[TORSO], rows[HEAD]
	for _, side in { 1, -1 } do
		local name = if side == 1 then "Right" else "Left"
		local row = rows[if side == 1 then ARM_R else ARM_L]
		-- It leads out to its own side, and follows across.
		local leads = 0.5 + 0.5 * side * cos(pi * at)
		local from, to, share = between(at - LATE.Across + (LATE.Across - LATE.Out) * leads)
		local a, b = (SWINGS[from] :: any)[name], (SWINGS[to] :: any)[name]
		for channel = 1, 6 do
			local value = a[channel] + (b[channel] - a[channel]) * share
			row[channel] = if channel > 3 then rad(value) else value
		end
		-- Clear of the body before it is over it: it swings out round the hip.
		row[1] += side * 0.16 * sin(pi * share) ^ 2
	end
	-- Hips against the arms, the chest tipped back over them so the head stays put.
	local hips, chest = cos(pi * (at - LATE.Hips)), cos(pi * (at - LATE.Chest))
	local from, to, share = between(at - LATE.Chest)
	local yaw = SWINGS[from].Torso[5] + (SWINGS[to].Torso[5] - SWINGS[from].Torso[5]) * share
	torso[1] = -0.2 * hips
	torso[2] = -0.13 - 0.07 * hips * hips
	torso[4], torso[5], torso[6] = rad(-4), rad(yaw), -rad(9.5) * chest
	head[1] = 0.05 * hips
	head[4] = rad(3 + 2 * cos(2 * pi * (at - LATE.Head)))
	head[5], head[6] = -torso[5] * 0.85, rad(8.5) * cos(pi * (at - LATE.Head))

	local hip = torso[1] + sin(torso[6])
	for foot = 1, -1, -2 do
		local x = foot * 0.78
		-- The one the hips have swung off gives at the knee: its top comes out ahead of its hip, over the sole.
		local knee = rad(3 + 12 * (0.5 - 0.5 * foot * hips))
		plant(
			rows,
			if foot == 1 then LEG_R else LEG_L,
			foot,
			Vector3.new(x, 0.42 * sin(knee), 0),
			-knee,
			leanTo(foot, x, hip, 2 + torso[2])
		)
	end
end

-- ============================== Huss ==============================

-- Shadow boxing the way an R6 body moves (Animations.md 20 and 82): the torso does it, leaning 15 to 40 degrees, dropping
-- and turning its whole shoulder into each one, over legs split wide apart; the hand that is not out is drawn straight back
-- past the ribs, its elbow behind the back, and goes out along that same line (the user's: straights, never a swing). One
-- curve passes through every key, no two parts on the same moment.
type TStance = { Torso: { number }, Right: { number }, Left: { number }, Legs: { number } }
-- Still: it comes to rest there. The others are passed through.
type TKey = { At: number, Still: boolean, Torso: { number }, Right: { number }, Left: { number }, Legs: { number } }

-- An arm of five numbers is pointed straight ahead whatever the chest under it does: how far off its shoulder it is (across, up,
-- ahead: studs), how far over level it points and how far inward (degrees), all as whoever stands before it sees them. In the
-- chest's own terms the fist went where the chest had turned, across the body and at the floor. One of six is a row.
local function aimed(torso: { number }, arm: { number }): { number }
	if #arm == 6 then return arm end
	local chest = CFrame.Angles(rad(torso[4]), rad(torso[5]), rad(torso[6])):Inverse()
	local slide = chest * Vector3.new(arm[1], arm[2], -arm[3])
	local x, y, z = (chest * CFrame.Angles(0, rad(arm[5]), 0) * CFrame.Angles(rad(90 + arm[4]), 0, 0)):ToEulerAnglesXYZ()
	return { slide.X, slide.Y, slide.Z, math.deg(x), math.deg(y), math.deg(z) }
end

-- It stands with its left foot ahead, so its two hands are never the same punch: the left's is quick and long, the right's
-- has the whole back leg behind it.
-- Legs: what each is tipped, the right's then the left's (degrees: under 0 it trails from its top, over 0 it reaches ahead)
-- and swung out to its side. They are never aimed at their hips. In the references the two are never alike: the front one
-- stands whole and near upright with its top out ahead of the chest, which is its knee, and the back one lies far back,
-- drawn out of its hip; the body goes over them.
local STANCES: { [string]: TStance } = {
	Guard = {
		Torso = { 0, -0.45, 0.15, -23, -24, 0 },
		Right = { -0.1, 0.1, -0.1, 22, 14 },
		Left = { 0.1, 0.1, 0.1, 16, -12 },
		Legs = { -26, 6, 10, 5 },
	},
	-- At the face: the shoulder comes up to the chin behind the fist, or the lean takes both down to the belly.
	Jab = {
		Torso = { 0.18, -0.32, -0.5, -25, -54, -5 },
		Right = { -0.1, 0, -1, 8, 8 },
		Left = { 0.2, 0.84, 0.15, 14, -4 },
		Legs = { -24, 5, 17, 4 },
	},
	Cross = {
		Torso = { -0.25, -0.36, -0.72, -30, 58, 6 },
		Right = { -0.2, 1, 0.15, 14, 4 },
		Left = { 0.1, 0, -1, 8, -8 },
		Legs = { -70, 4, -4, 4 },
	},
	-- Wound up against each, all the way round the other way: the right's, and the left's.
	WindRight = {
		Torso = { 0.2, -0.45, 0.15, -16, -64, -6 },
		Right = { -0.05, 0.05, -1.3, 6, 6 },
		Left = { 0.2, 0.1, -0.35, 16, -8 },
		Legs = { -30, 5, 12, 4 },
	},
	WindLeft = {
		Torso = { -0.15, -0.5, 0.05, -18, 48, 5 },
		Right = { -0.15, 0.1, -0.35, 16, 8 },
		Left = { 0.05, 0.05, -1.3, 6, -6 },
		Legs = { -44, 4, 4, 4 },
	},
	-- To its right, under it, and up on the left.
	Slip = {
		Torso = { 0.85, -0.6, 0.1, -20, -34, -27 },
		Right = { -0.1, 0.05, -0.1, 18, 14 },
		Left = { 0.1, 0.05, -0.2, 14, -12 },
		Legs = { -14, -4, 8, 30 },
	},
	Under = {
		Torso = { 0.1, -1.3, -0.1, -42, -6, 0 },
		Right = { -0.1, 0.1, -0.35, 16, 14 },
		Left = { 0.1, 0.1, -0.25, 12, -14 },
		Legs = { -32, 8, 0, 8 },
	},
	Up = {
		Torso = { -0.8, -0.65, 0.2, -16, -44, 22 },
		Right = { -0.1, 0, -1.1, 4, 6 },
		Left = { 0.1, 0.1, -0.35, 18, -10 },
		Legs = { -22, 30, 4, -4 },
	},
	-- Tipped back out of it, the arms thrown out to stay up.
	Back = {
		Torso = { 0.05, -0.55, 0.85, 34, -22, -7 },
		Right = { 0.1, 0.1, 0.1, 22, 0, 66 },
		Left = { -0.1, 0.1, 0, 58, 0, -44 },
		Legs = { -14, 4, 38, 4 },
	},
	-- The last: down and turned right away, the other hand held out at the face that gets it; the whole body behind the fist,
	-- the other arm flung back; and all of that come down on the floor.
	Load = {
		Torso = { 0.3, -1, 0.5, -20, -66, -10 },
		Right = { 0, 0, -1.2, 4, 4 },
		Left = { 0.15, 0.1, 0.2, 20, 0 },
		Legs = { -16, 6, 34, 4 },
	},
	Last = {
		Torso = { -0.2, 0.1, -0.5, -34, 58, 6 },
		Right = { -0.25, 0.8, 0.2, 2, 4 },
		Left = { -0.1, 0.1, 0.1, 4, 0, -46 },
		Legs = { -80, 3, -8, 3 },
	},
	Spent = {
		Torso = { -0.2, -0.95, -0.55, -36, 58, 7 },
		Right = { -0.2, 1.05, 0.15, 18, 6 },
		Left = { -0.1, 0.1, 0.1, -72, 0, -46 },
		Legs = { -72, 4, 2, 5 },
	},
}

-- How long a fist takes to get there, all of it: three frames, as in the R6 fighters' (Animations.md 82). That is the blow;
-- everything round it is slower: wound up against it to a stop, and left out there, still going a little further.
local STRIKE = 0.058
-- What it goes on by, out there: the chest further in and round.
local CARRIES = { 0, -0.05, -0.16, -4, 9, 1 }

local KEYS: { TKey } = {}
local function key(at: number, stance: TStance, drop: number?, isStill: boolean?)
	local torso = stance.Torso
	if drop then torso = { torso[1], torso[2] - drop, torso[3], torso[4], torso[5], torso[6] } end
	table.insert(KEYS, {
		At = at,
		Still = isStill == true,
		Torso = torso,
		Right = aimed(torso, stance.Right),
		Left = aimed(torso, stance.Left),
		Legs = stance.Legs,
	})
end
-- `stance` gone on by CARRIES, turned the way `side` turns.
local function carried(stance: TStance, side: number): TStance
	local torso = table.clone(stance.Torso)
	for channel, by in CARRIES do
		torso[channel] += if channel >= 5 then by * side else by
	end
	return { Torso = torso, Right = stance.Right, Left = stance.Left, Legs = stance.Legs }
end
-- On its toes: down, up, down.
key(0, STANCES.Guard, -0.12)
key(0.18, STANCES.Guard, 0.16)
key(0.36, STANCES.Guard, -0.1)
key(1.74, STANCES.Guard, 0)
key(1.96, STANCES.Slip)
key(2.14, STANCES.Under)
key(2.3, STANCES.Up)
key(3.46, STANCES.Guard, 0.1)
key(3.7, STANCES.Back)
key(3.8, STANCES.Back, 0.06)
key(5.4, STANCES.Load)
key(5.62, STANCES.Load, 0.14)
key(Dances.LAST - 0.06, STANCES.Load, 0, true)
key(Dances.LAST, STANCES.Last)
key(6.14, STANCES.Spent)
key(6.4, carried(STANCES.Spent, 1))
key(6.8, STANCES.Guard, 0)
key(7.02, STANCES.Guard, 0.2)
for index, punch in Dances.PUNCHES do
	local at, isLeft = punch[1], punch[2] == 2
	if at == Dances.LAST then continue end
	local out = if isLeft then STANCES.Jab else STANCES.Cross
	key(at - STRIKE, if isLeft then STANCES.WindLeft else STANCES.WindRight, 0, true)
	key(at, out)
	local left = Dances.PUNCHES[index + 1][1] - at
	if left > 0.2 then key(at + math.min(left - 0.13, 0.26), carried(out, if isLeft then -1 else 1)) end
end
table.sort(KEYS, function(a, b)
	return a.At < b.At
end)
key(Dances.ROUNDS.Huss, STANCES.Guard, -0.12)

-- Which key `t` is after, and the four shares of the curve through the ones round it: each is passed at the speed between
-- its neighbours, so the motion goes through a pose, never to it.
local shareA, shareB, shareC, shareD = 0, 0, 0, 0
local function along(t: number): number
	local round, count = Dances.ROUNDS.Huss, #KEYS
	local index = 1
	while index < count - 1 and KEYS[index + 1].At <= t do
		index += 1
	end
	local from, to = KEYS[index].At, KEYS[index + 1].At
	local before = if index > 1 then KEYS[index - 1].At else KEYS[count - 1].At - round
	local after = if index + 2 <= count then KEYS[index + 2].At else KEYS[2].At + round
	local long = to - from
	local s = math.clamp((t - from) / long, 0, 1)
	local s2, s3 = s * s, s * s * s
	local leave = if KEYS[index].Still then 0 else (s3 - 2 * s2 + s) * long / (to - before)
	local reach = if KEYS[index + 1].Still then 0 else (s3 - s2) * long / (after - from)
	local rise = 3 * s2 - 2 * s3
	shareA, shareB, shareC, shareD = -leave, 1 - rise - reach, rise + leave, reach
	return index
end

-- Part `name` at `t` into `row`.
local function flow(row: { number }, name: string, t: number)
	local count = #KEYS
	local index = along(t % Dances.ROUNDS.Huss)
	local before = if index > 1 then index - 1 else count - 1
	local after = if index + 2 <= count then index + 2 else 2
	local a, b, c, d =
		(KEYS[before] :: any)[name],
		(KEYS[index] :: any)[name],
		(KEYS[index + 1] :: any)[name],
		(KEYS[after] :: any)[name]
	for channel = 1, #a do
		local value = a[channel] * shareA + b[channel] * shareB + c[channel] * shareC + d[channel] * shareD
		row[channel] = if channel > 3 or #a == 4 then rad(value) else value
	end
end

-- Where each sole goes, { when it is there, across, behind, off the floor, how long it takes }: planted there till the next.
local STEP = 0.17
local FEET = {
	Right = {
		{ 0, 0.62, 0.75, 0, STEP },
		{ 0.36, 0.62, 0.72, 0, STEP },
		{ 1.72, 0.62, 0.78, 0, STEP },
		{ 1.98, 0.95, 0.45, 0, STEP },
		{ 3.42, 0.62, 0.85, 0, STEP },
		{ 5.36, 0.75, 0.88, 0, STEP },
		{ 5.86, 0.55, 1.95, 0.85, 0.22 },
		{ 6.12, 0.62, 1.5, 0, 0.2 },
		{ 6.92, 0.62, 0.75, 0, 0.3 },
	},
	Left = {
		{ 0, -0.55, -0.8, 0, STEP },
		{ 0.2, -0.55, -0.78, 0, STEP },
		{ 1.6, -0.55, -0.8, 0, STEP },
		{ 1.88, -0.9, -0.7, 0, STEP },
		{ 3.3, -0.55, -0.85, 0, STEP },
		{ 3.7, -0.55, -1.1, 0.3, 0.2 },
		{ 5.84, -0.5, -0.95, 0.95, 0.22 },
		{ 6.1, -0.6, -1.2, 0, 0.2 },
		{ 6.88, -0.55, -0.8, 0, 0.3 },
	},
}

-- Every punch comes up out of the floor: on the left's the back foot is gathered in under the chest and the front one reaches,
-- on the right's the back one is shot out behind; in the flurry that is a run on the spot.
for _, punch in Dances.PUNCHES do
	local at, isLeft = punch[1], punch[2] == 2
	if at == Dances.LAST then continue end
	table.insert(FEET.Right, { at, 0.62, if isLeft then 0.55 else 1.35, 0, 0.09 })
	table.insert(FEET.Left, { at + 0.015, -0.55, if isLeft then -1.35 else -1, 0, 0.085 })
end
for _, steps in FEET do
	table.sort(steps, function(a, b)
		return a[1] < b[1]
	end)
end

-- Leg `side` stood on its sole at `t`, tipped and swung out as it is told (radians), wherever its hip is.
local function stand(rows: decoyPose.TRows, side: number, t: number, tipped: number, out: number)
	local steps = if side == 1 then FEET.Right else FEET.Left
	local index = #steps
	while index > 1 and steps[index][1] - steps[index][5] > t do
		index -= 1
	end
	local to = steps[index]
	local from = if index > 1 then steps[index - 1] else to
	local u = math.clamp((t - to[1]) / to[5] + 1, 0, 1)
	local share = smooth(u)
	local lift = from[4] + (to[4] - from[4]) * share
	-- A step's own rise, on the floor alone.
	if from[4] + to[4] == 0 then
		lift += 0.3 * sin(pi * u) ^ 2
	end
	plant(
		rows,
		if side == 1 then LEG_R else LEG_L,
		side,
		-- On the edge of a tipped sole, not through the floor.
		Vector3.new(
			from[2] + (to[2] - from[2]) * share,
			lift + 0.42 * (math.abs(sin(tipped)) + math.abs(sin(out))),
			from[3] + (to[3] - from[3]) * share
		),
		tipped,
		out
	)
end

local legs = { 0, 0, 0, 0 }
local function huss(rows: decoyPose.TRows, t: number)
	clear(rows)
	-- The chest goes first and the arms are thrown by it: a fist is there on its beat.
	flow(rows[ARM_R], "Right", t)
	flow(rows[ARM_L], "Left", t)
	-- The eyes stay ahead: what the chest turned under them a moment ago, taken back.
	local head, torso = rows[HEAD], rows[TORSO]
	flow(head, "Torso", t)
	flow(torso, "Torso", t + 0.016)
	head[1], head[2], head[3] = 0, 0, 0
	head[4], head[5], head[6] = -0.7 * head[4], -0.85 * head[5], -0.6 * head[6]

	flow(legs, "Legs", t + 0.016)
	stand(rows, 1, t, legs[1], legs[2])
	stand(rows, -1, t, legs[3], legs[4])
	local leap = Dances.LEAPS
	local up = math.clamp((t - leap.Off) / (leap.Down - leap.Off), 0, 1)
	local back = math.clamp((t - leap.Back) / (leap.Home - leap.Back), 0, 1)
	rows[WHOLE][2] = leap.High * sin(pi * up) + 0.7 * sin(pi * back) ^ 1.4
	rows[WHOLE][3] = -leap.Far * smooth((t - leap.Off) / (leap.Down - leap.Off)) * (1 - smooth(back))
end

-- ============================== Aura ==============================

local GATHER = decoyPose.RowsOf({
	Torso = { 0, -0.5, 0.05, -20, 0, 0 },
	Head = { -20, 0, 0 },
	RightArm = { 0.14, 0, 0.1, -24, 0, 30 },
	LeftArm = { -0.14, 0, 0.1, -24, 0, -30 },
	RightLeg = { 0, 0, 0, 0, 0, 0 },
	LeftLeg = { 0, 0, 0, 0, 0, 0 },
})
local FLUNG = decoyPose.RowsOf({
	Torso = { 0, 0, 0, 16, 0, 0 },
	Head = { 22, 0, 0 },
	RightArm = { 0.1, 0.05, 0.1, -30, 0, 62 },
	LeftArm = { -0.1, 0.05, 0.1, -30, 0, -62 },
	RightLeg = { 0, 0.62, -0.6, -8, 0, 7 },
	LeftLeg = { 0, -0.2, -0.1, -46, 0, -9 },
})
-- The near leg straight, the other drawn up behind it; the chin up, looking down at everybody.
local CROSSED = decoyPose.RowsOf({
	Torso = { 0, 0, 0, 7, 0, 0 },
	Head = { -5, 0, 3 },
	RightArm = { -0.52, -0.42, -1.02, 0, 0, -76 },
	LeftArm = { 0.52, -0.1, -1.36, 0, 0, 74 },
	RightLeg = { 0, 0, 0, -9, 0, 3 },
	LeftLeg = { 0.02, 0.62, -0.3, -24, 0, -5 },
})
local OPENED = decoyPose.RowsOf({
	Torso = { 0, 0, 0, 20, 0, 0 },
	Head = { 24, 0, 0 },
	RightArm = { 0.12, 0.05, 0, 12, 0, 84 },
	LeftArm = { -0.12, 0.05, 0, 12, 0, -84 },
	RightLeg = { 0, 0.4, -0.45, -10, 0, 7 },
	LeftLeg = { 0, -0.1, -0.1, -54, 0, -8 },
})

-- How high it is `t` seconds in: thrown past where it hangs, down to it, and never quite still there.
local function height(t: number): number
	local up = t - Dances.LIFTS
	if up <= 0 then return 0 end
	return Dances.HIGH * sprung(up, 0.62, 0.36) + 0.2 * sin(up * 2 * pi * 0.36) * smooth((up - 0.6) / 1.4)
end

-- How far into which pulse it is at `t` (0 before the first), and whether that is the big one.
function Dances.PulseAt(t: number): (number, number, boolean)
	local since = t - Dances.PULSES_FROM
	if since < 0 then return 0, 0, false end
	local index = math.floor(since / Dances.PULSE) + 1
	return index, since - (index - 1) * Dances.PULSE, index % 3 == 0
end

local function aura(rows: decoyPose.TRows, t: number)
	clear(rows)
	local gather = smooth(t / 0.26)
	local lifts = t - Dances.LIFTS
	toward(rows, GATHER, gather, TORSO, ARM_L)
	-- Clenched: it shakes more the nearer it is to going.
	if lifts < 0 then
		local shake = 0.05 * gather * smooth(t / Dances.LIFTS) ^ 2 * sin(t * 2 * pi * 14)
		rows[TORSO][1] += shake
		rows[ARM_R][6] += shake * 2
		rows[ARM_L][6] += shake * 2
	end
	for side = 1, -1, -2 do
		plant(
			rows,
			if side == 1 then LEG_R else LEG_L,
			side,
			-- Down over the front leg, the other one back.
			Vector3.new(side * 0.72, if side == 1 then 0 else 0.3 * sin(rad(34)) * gather, -0.55 * side * gather),
			if side == 1 then rad(3) * gather else -rad(34) * gather,
			leanTo(side, side * 0.72, 0, 2 + rows[TORSO][2])
		)
	end
	if lifts <= 0 then return end

	toward(rows, FLUNG, math.min(sprung(lifts, 3.4, 0.62), 1.2))
	local crosses = lifts - 0.44
	toward(rows, CROSSED, sprung(crosses, 1.9, 0.62), TORSO, HEAD)
	toward(rows, CROSSED, sprung(crosses, 2.3, 0.6), ARM_R, ARM_L)
	toward(rows, CROSSED, sprung(crosses - 0.08, 1.2, 0.5), LEG_R, LEG_L)

	local index, since, isBig = Dances.PulseAt(t)
	if index > 0 then
		-- Drawn in just before the next one, thrown open by the big one.
		local left = Dances.PULSE - since
		local nextIsBig = (index + 1) % 3 == 0
		local let = if index == 1 then 0 elseif isBig then 1 else 0.35
		local draw = smooth(1 - left / 0.42) * (if nextIsBig then 1 else 0.35) + (1 - smooth(since / 0.2)) * let
		rows[TORSO][4] -= rad(15) * draw
		rows[HEAD][4] -= rad(16) * draw
		rows[LEG_R][4] += rad(24) * draw
		rows[LEG_L][4] += rad(20) * draw
		if isBig then
			local open = math.min(sprung(since, 2.5, 0.5), 1.2) * (1 - smooth((since - 0.55) / 0.6))
			toward(rows, OPENED, open)
		else
			local beat = bump(since, 0.12, 0.5)
			rows[TORSO][4] += rad(7) * beat
			rows[HEAD][4] += rad(9) * beat
		end
	end

	-- It breathes up there: the chest, the arms on it a moment after, the eyes going over everybody.
	local alive = smooth((lifts - 0.7) / 0.8)
	local breath = lifts * 2 * pi * 0.42
	rows[TORSO][4] += rad(2.2) * sin(breath) * alive
	rows[ARM_R][2] += 0.06 * sin(breath - 0.5) * alive
	rows[ARM_R][6] += rad(3) * sin(breath - 0.6) * alive
	rows[ARM_L][2] += 0.07 * sin(breath - 0.8) * alive
	rows[ARM_L][6] -= rad(3.4) * sin(breath - 0.9) * alive
	rows[HEAD][4] -= rad(2.6) * sin(breath - 0.4) * alive
	rows[HEAD][5] += rad(9) * sin(lifts * 2 * pi * 0.17) * alive

	-- What hangs from it comes after it.
	local y = height(t)
	local speed = (y - height(t - 0.05)) / 0.05
	local lag = math.clamp(speed * 0.03, -0.35, 0.35)
	rows[LEG_R][4] -= lag
	rows[LEG_L][4] -= lag * 1.3
	rows[TORSO][6] += rad(2.4) * sin(lifts * 2 * pi * 0.21) * smooth(lifts / 2)
	rows[LEG_R][4] += rad(4) * sin(lifts * 2 * pi * 0.36 - 1)
	rows[LEG_L][4] += rad(5) * sin(lifts * 2 * pi * 0.36 - 1.5)
	local kick = if index > 0 then (if isBig then 0.55 else 0.2) * bump(since, 0.12, 0.7) else 0
	rows[WHOLE][2] = y + kick
	rows[WHOLE][5] = rad(7) * sin(lifts * 2 * pi * 0.15) * smooth(lifts / 2)
end

-- ============================== Copy me ==============================

local POSES: { [string]: decoyPose.TRows } = {
	Split = decoyPose.RowsOf({
		Torso = { 0, 0, 0, 4, 0, 0 },
		Head = { 14, 0, 0 },
		RightArm = { 0.06, 0.14, 0, 172, 0, 32 },
		LeftArm = { -0.06, 0.14, 0, 172, 0, -32 },
		RightLeg = { 0.1, 0.1, 0, 0, 0, 84 },
		LeftLeg = { -0.1, 0.1, 0, 0, 0, -84 },
	}),
}
local CROUCH = decoyPose.RowsOf({
	Torso = { 0, 0, 0, -16, 0, 0 },
	Head = { 14, 0, 0 },
	RightArm = { 0.05, 0, 0, -28, 0, 16 },
	LeftArm = { -0.05, 0, 0, -28, 0, -16 },
	RightLeg = { 0, 0.72, -0.75, 18, 0, 8 },
	LeftLeg = { 0, 0.5, -0.45, -12, 0, -8 },
})
local WATCH = decoyPose.RowsOf({
	Torso = { 0, 0, 0, 0, 0, 0 },
	Head = { 0, 0, 0 },
	RightArm = { 0, 0, 0, 4, 0, 5 },
	LeftArm = { 0, 0, 0, 4, 0, -5 },
	RightLeg = { 0, 0, 0, 0, 0, 3 },
	LeftLeg = { 0, 0, 0, 0, 0, -3 },
})
-- The thrower's: the doll shown off over the head, the arm drawn back, thrown.
local SHOWN = decoyPose.RowsOf({
	Torso = { 0, 0, 0, 5, -10, 5 },
	Head = { 16, 8, -6 },
	RightArm = { 0.08, 0, 0, -6, 0, 30 },
	LeftArm = { -0.1, 0.2, 0, 166, 0, -24 },
	RightLeg = { 0, 0, 0, -4, 0, 8 },
	LeftLeg = { 0, 0, 0, 0, 0, -5 },
})
local WOUND = decoyPose.RowsOf({
	Torso = { 0, 0, 0, 16, 34, 6 },
	Head = { 0, -30, 0 },
	RightArm = { 0, 0, -0.1, 70, 0, 12 },
	LeftArm = { -0.1, 0.1, 0.3, 214, 0, -26 },
	RightLeg = { 0, 0.1, -0.25, 14, 0, 8 },
	LeftLeg = { 0, 0.3, -0.35, -22, 0, -8 },
})
local THREW = decoyPose.RowsOf({
	Torso = { 0, 0, 0, -20, -34, -5 },
	Head = { 30, 26, 0 },
	RightArm = { 0, 0, 0, -46, 0, 22 },
	LeftArm = { 0, 0.05, -0.2, 72, 0, 12 },
	RightLeg = { 0, 0.55, -0.75, 24, 0, 6 },
	LeftLeg = { 0, -0.1, -0.4, -36, 0, -8 },
})

for _, step in Dances.COPY do
	if not POSES[step.Pose] then POSES[step.Pose] = (decoyPose.Named(step.Pose) :: decoyPose.TPose).Rows end
end

local function poseOf(name: string): decoyPose.TRows
	return POSES[name]
end
Dances.PoseOf = poseOf

-- Half the size of each part and where its middle is on the torso (decoyPose.Frames gives how each has moved).
local HALVES = {
	Vector3.new(1, 1, 0.5),
	Vector3.new(0.6, 0.6, 0.6),
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, 0.5),
}
local MIDDLES = {
	Vector3.zero,
	Vector3.new(0, 1.6, 0),
	Vector3.new(1.5, 0, 0),
	Vector3.new(-1.5, 0, 0),
	Vector3.new(0.5, -2, 0),
	Vector3.new(-0.5, -2, 0),
}
local ownFrames: { CFrame } = table.create(6)

-- How far `rows` has to be lifted to stand on its lowest corner; `into`: takes how each part has moved.
local function stood(rows: decoyPose.TRows, into: { CFrame }?): number
	local frames = into or ownFrames
	decoyPose.Frames(rows, 1, frames)
	local lowest = math.huge
	for part, frame in frames do
		local at, half = frame * CFrame.new(MIDDLES[part]), HALVES[part]
		local reach = math.abs(at.XVector.Y) * half.X
			+ math.abs(at.YVector.Y) * half.Y
			+ math.abs(at.ZVector.Y) * half.Z
		lowest = math.min(lowest, at.Y - reach)
	end
	return -3 - lowest
end
Dances.Stood = stood

-- Everybody goes from pose to pose, down as the doll is up, and up off the floor into the next as it lands; `late` behind.
-- The pose before this one is long there by then: only the last two are ever worked out.
local function copies(rows: decoyPose.TRows, t: number, late: number)
	local index = 0
	for step, one in Dances.COPY do
		if t > one.At + late - 0.2 then index = step end
	end
	if index == 0 then return 0 end
	local step = Dances.COPY[index]
	if index > 1 then
		local was = poseOf(Dances.COPY[index - 1].Pose)
		toward(rows, was, 1)
		rows[WHOLE][5] = was[WHOLE][5]
	end
	local since = t - (step.At + late)
	local down = smooth((since + 0.2) / 0.16) * 0.7
	toward(rows, CROUCH, down)
	rows[WHOLE][5] *= 1 - down
	if since <= 0 then return 0 end

	local pose = poseOf(step.Pose)
	local arrives = sprung(since, 2.7, 0.52)
	toward(rows, pose, arrives, TORSO, TORSO)
	toward(rows, pose, sprung(since - 0.05, 2.5, 0.45), HEAD, HEAD)
	toward(rows, pose, sprung(since - 0.025, 2.6, 0.44), ARM_R, ARM_R)
	toward(rows, pose, sprung(since - 0.05, 2.4, 0.42), ARM_L, ARM_L)
	toward(rows, pose, sprung(since - 0.01, 3, 0.6), LEG_R, LEG_R)
	toward(rows, pose, sprung(since - 0.035, 2.8, 0.55), LEG_L, LEG_L)
	rows[WHOLE][5] += (pose[WHOLE][5] - rows[WHOLE][5]) * arrives
	local isLast = index == #Dances.COPY
	-- Pushed off, not popped off: it leaves the floor slowly for a frame or two.
	local u = math.clamp(since / (if isLast then 0.7 else 0.34), 0, 1)
	return (if isLast then 3.4 else 0.75) * sin(pi * u) ^ 1.4
end

local function finish(rows: decoyPose.TRows, t: number, hop: number)
	-- Nobody holds one like a statue: they wobble in it, on several times that never meet.
	local first = Dances.COPY[1].At
	local sway = smooth((t - first - 0.2) / 0.3) * (1 - smooth((t - Dances.COPY_ENDS + 0.7) / 0.4))
	rows[TORSO][6] += rad(2.6) * sin(t * 2 * pi * 1.15) * sway
	rows[TORSO][4] += rad(1.8) * sin(t * 2 * pi * 0.83 + 1) * sway
	rows[HEAD][6] -= rad(4) * sin(t * 2 * pi * 1.15 - 0.7) * sway
	rows[ARM_R][6] += rad(5) * sin(t * 2 * pi * 1.6 + 0.5) * sway
	rows[ARM_L][6] -= rad(5) * sin(t * 2 * pi * 1.45 + 2) * sway
	rows[LEG_R][4] += rad(2.4) * sin(t * 2 * pi * 1.3 + 2.4) * sway
	rows[LEG_L][4] += rad(2.4) * sin(t * 2 * pi * 1.05 + 0.9) * sway
	-- The last pose is let down out of.
	toward(rows, WATCH, smooth((t - Dances.COPY_ENDS + 0.5) / 0.4))
	rows[WHOLE][2] = 0
	local facing = rows[WHOLE][5]
	rows[WHOLE][5] = 0
	rows[WHOLE][2] = stood(rows) + hop
	rows[WHOLE][5] = facing
end

-- Where the eyes go while it is in the air: up after it, and down to where it comes down.
local function watch(rows: decoyPose.TRows, t: number, share: number)
	local first = Dances.COPY[1].At
	local u = math.clamp((t - Dances.RELEASE) / (first - Dances.RELEASE), 0, 1)
	rows[HEAD][4] += share * rad(-14 * u + 42 * 4 * u * (1 - u)) * (1 - smooth((t - first) / 0.1))
end

local function copyMe(rows: decoyPose.TRows, t: number)
	clear(rows)
	toward(rows, WATCH, 1)
	toward(rows, SHOWN, math.min(sprung(t - 0.02, 2.6, 0.55), 1.2))
	-- Shaken at them: look.
	local shows = smooth(t / 0.2) * (1 - smooth((t - 0.56) / 0.12))
	rows[ARM_L][6] += rad(13) * shows * sin(t * 2 * pi * 5.5)
	toward(rows, WOUND, smooth((t - 0.5) / 0.3))
	toward(rows, THREW, math.min(sprung(t - 0.74, 2.7, 0.62), 1.15))
	toward(rows, WATCH, smooth((t - 1.2) / 0.26))
	watch(rows, t, smooth((t - 0.95) / 0.15))
	finish(rows, t, copies(rows, t, Dances.BEHIND.CopyMe))
end

local function copyThem(rows: decoyPose.TRows, t: number)
	clear(rows)
	toward(rows, WATCH, 1)
	watch(rows, t, 1)
	finish(rows, t, copies(rows, t, Dances.BEHIND.CopyThem))
end

-- ============================== By name ==============================

local ZERO: decoyPose.TRows = {}
for part = 1, 7 do
	ZERO[part] = table.freeze({ 0, 0, 0, 0, 0, 0 }) :: any
end
local LIST: { [string]: decoyPose.TPose } = {}
for name, move in { Floss = floss, Huss = huss, Aura = aura, CopyMe = copyMe, CopyThem = copyThem } :: { [string]: any } do
	LIST[name] = table.freeze({ Name = name, Rows = ZERO, Move = move })
end

-- Whose beat a dance comes in on beside somebody at it: its own, or the thrower's for whoever copies them. The two that are
-- told from their start are not here: come in on half way they would have no beginning.
local TOGETHER: { [string]: string } = table.freeze({ Floss = "Floss", Huss = "Huss", CopyThem = "CopyMe" })
function Dances.Together(name: string): string?
	return if LIST[name] then TOGETHER[name] else name
end

function Dances.Named(name: string): decoyPose.TPose?
	return LIST[name]
end

return Dances
