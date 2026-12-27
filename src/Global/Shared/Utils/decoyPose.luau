-- The Decoy doll's poses, one a throw, and how a pose's numbers place the R6 body's six parts. A throw's pose comes
-- from its decoy id, so every client stands the same one and two throws in a row never share it. Most are held; a
-- dance (MOVES) moves on top of its pose every frame, timed from the landing.
-- Shared, for the server to know which one a doll does (the emotes its dances give) and the emotes to dance them.
-- Assets/models/Abilities/Decoy/decoy.py reads POSES out of this file to draw the doll's own model in each: keep each
-- part's numbers one table of plain numbers on one line.
--
-- A pose is written for the R6 body facing -Z at an avatar's size (Animations.md 45, the champions): the torso slid
-- (studs) and turned (degrees, CFrame.Angles order) about its middle, the head turned on its neck, each limb slid off
-- its joint and turned on it, in the torso's axes. X lifts a limb forward (an arm out front at 90) and tips the torso
-- and head back; Z swings a right limb out to the right, a left one out to the left at negative; Y turns the torso and
-- head to their left. `Facing` turns the whole body to its left (degrees), for a pose that reads from its side; the
-- doll lands facing its thrower. An arm turns about the middle of its top half a stud down, a leg about the middle of
-- its top, so an arm raised out sideways stands clear of the torso and the head. An arm overhead goes up its own
-- column (X, a little Z out), never by way of its side over the head. No pose mirrors its two sides.
local decoyPose = {}

-- Rows of six numbers a part, in PARTS' order: the slide (studs) and the turn (radians), the head's slide 0; then a
-- seventh for the whole body: its hop off the floor (studs, its second number) and its facing (radians, its fifth).
export type TRows = { { number } }
-- A dance: adds its motion to a copy of its pose's rows, `seconds` after the landing of a doll that stands
-- `lifeSeconds`.
export type TMove = (rows: TRows, seconds: number, lifeSeconds: number) -> ()
export type TPose = { Name: string, Rows: TRows, Move: TMove? }

-- The parts in the order every row is kept in, by their R6 names.
decoyPose.PARTS = table.freeze({ "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" })

-- Each part's joint in the torso's frame at an avatar's size.
local JOINTS = {
	Vector3.zero,
	Vector3.new(0, 1, 0),
	Vector3.new(1.5, 0.5, 0),
	Vector3.new(-1.5, 0.5, 0),
	Vector3.new(0.5, -1, 0),
	Vector3.new(-0.5, -1, 0),
}

decoyPose.JOINTS = table.freeze(JOINTS)

local KEYS = { "Torso", "Head", "RightArm", "LeftArm", "RightLeg", "LeftLeg" }

-- The dances' numbers are read off the user's videos at 60 frames a second (Animations.md 60).
local Tune = table.freeze({
	-- 67: how fast the hands trade places (a second), climbing from SLOW to FAST over the doll's life as the square of
	-- the time, so the last second is a blur.
	SCALES_SLOW = 1.3,
	SCALES_FAST = 7.5,
	-- How far the palms and the shoulder ends go each way (studs), the shoulders this much later (radians of the
	-- swing): the palm travels further and gets there first. ARM is from the shoulder joint to the palm. All of it
	-- closes to TIGHT as it speeds up.
	SCALES_PALM = 0.6,
	SCALES_SHOULDER = 0.38,
	SCALES_SHOULDER_LAG = 0.75,
	SCALES_TIGHT = 0.75,
	ARM = 1.5,
	-- The raised hand rolls outward, and the body sways off it (studs) and rolls, the head a beat behind.
	SCALES_HAND_ROLL = math.rad(8),
	SCALES_SWAY = 0.13,
	SCALES_ROLL = math.rad(6),
	SCALES_HEAD = math.rad(9),
	SCALES_HEAD_LAG = 0.9,
	-- Gangnam Style, on the song's beat (132 a minute): a bar (beats) each of the ride, the lasso and the side kick,
	-- eased into each other over EASE beats.
	BEAT_SECONDS = 60 / 132,
	BAR = 4,
	EASE = 0.5,
	-- Every beat the body sinks (studs) on planted feet, deepest on the beat, bowing as it does.
	DIP = 0.4,
	LEAN = math.rad(-9),
	BOW = math.rad(6),
	-- A step: the hips swing off the standing foot (studs), the chest tips back over it and turns to it, and the other
	-- leg is lifted whole, its top ahead of the hip and its foot tucked behind, over this share of the beat.
	STEP_SHARE = 0.8,
	STANCE = 0.8,
	HIPS = 0.42,
	HIPS_LASSO = 0.6,
	TIP = math.rad(8),
	TURN = math.rad(9),
	LIFT = 0.85,
	LIFT_AHEAD = -0.1,
	LIFT_TUCK = math.rad(-24),
	-- How far (studs) each hand is pressed past the body's middle into the other, and into the waist.
	CLASP = 0.2,
	PRESS = 0.05,
	-- The lasso's shoulder stays in its socket the whole turn (the arm never more than 0.04 studs off the torso) but as the
	-- arm goes over in front of the head: there it is slid out of the head's way, most of it at this much of the turn.
	LASSO_CLEAR = Vector3.new(0.4, 0.22, -0.3),
	LASSO_CLEAR_AT = math.rad(250),
	LASSO_BOB = 0.03,
	-- The side kick: how far out the straight leg sweeps from its hip, and the head over toward it.
	KICK_TURN = math.rad(52),
	KICK_HEAD = math.rad(12),
})

-- Which leg each beat of two bars lifts, 1 the right: the dance's own right left right right, left right left left.
local STEPS = { 1, -1, 1, 1, -1, 1, -1, -1 }

-- Each is a silhouette of its own from the thrower's side, read over a crowd.
local POSES = {
	-- An arm straight up its column and out a little, the body leaning off it, the head tipped toward it, the weight
	-- on the other leg.
	{
		Name = "Hello",
		Torso = { 0, 0, 0, 2, -7, 6 },
		Head = { 9, -6, -13 },
		RightArm = { 0.12, 0.14, 0, 168, 0, 19 },
		LeftArm = { 0, 0, 0, 8, 0, -15 },
		RightLeg = { 0, 0, 0, 0, 0, 3 },
		LeftLeg = { 0, 0, 0, 0, 0, -8 },
	},
	-- The left arm straight out up to its left, the right laid level across its mouth with its elbow out past the
	-- body (slid ahead of the face, as an R6 dab's is), the head bowed and tipped over onto it.
	{
		Name = "Dab",
		Torso = { 0, 0, 0, -6, 10, -9 },
		Head = { -20, -16, -30 },
		RightArm = { -0.2, 0.65, -1.25, 4, 0, -102 },
		LeftArm = { 0, 0.08, 0, 158, 0, -52 },
		RightLeg = { 0, 0, 0, 6, 0, 15 },
		LeftLeg = { 0, 0, 0, 6, 0, 1 },
	},
	-- Stiff as a board, chin up.
	{
		Name = "TPose",
		Torso = { 0, 0, 0, 3, 0, 0 },
		Head = { 11, 0, 0 },
		RightArm = { 0, 0, 0, 4, 0, 90 },
		LeftArm = { 0, 0, 0, 2, 0, -90 },
		RightLeg = { 0, 0, 0, -3, 0, 1 },
		LeftLeg = { 0, 0, 0, -3, 0, -1 },
	},
	-- One line from the right hand up high to the left foot: the arms on one slope, the hip thrown out.
	{
		Name = "Disco",
		Torso = { 0, 0, 0, 2, -10, -13 },
		Head = { 8, 14, -4 },
		RightArm = { 0.1, 0.14, 0, 174, 0, 12 },
		LeftArm = { 0, 0, 0, 12, 0, -17 },
		RightLeg = { 0, 0, 0, -2, 0, 13 },
		LeftLeg = { 0, 0, 0, -2, 0, -6 },
	},
	-- Mocking the crowd: arms straight out ahead, hunched, the head lolled over.
	{
		Name = "Zombie",
		Torso = { 0, 0, 0, -9, 4, 5 },
		Head = { -10, -4, 20 },
		RightArm = { 0.04, 0.08, -0.22, 86, 0, -3 },
		LeftArm = { -0.04, 0.02, -0.18, 80, 0, 5 },
		RightLeg = { 0, 0, 0, 17, 0, 0 },
		LeftLeg = { 0, 0, 0, 2, 0, -9 },
	},
	-- On one leg, tipped forward: the other leg raised behind, one arm reaching ahead, the other out to the side. Side
	-- on, the head turned back to its thrower.
	{
		Name = "Arabesque",
		Facing = 60,
		Torso = { 0, 0, 0, -30, 0, 0 },
		Head = { 26, -46, 0 },
		RightArm = { 0, 0, 0, 122, 0, 12 },
		LeftArm = { 0, 0, 0, 28, 0, -100 },
		RightLeg = { 0, 0, 0, 30, 0, 2 },
		LeftLeg = { 0, 0, 0, -56, 0, -10 },
	},
	-- Both fists up, chest out, looking at the sky.
	{
		Name = "Victory",
		Torso = { 0, 0.05, 0, 10, 5, 0 },
		Head = { 24, 4, 3 },
		RightArm = { 0.06, 0.14, 0, 174, 0, 26 },
		LeftArm = { -0.04, 0.12, 0, 168, 0, -20 },
		RightLeg = { 0, 0, 0, -10, 0, 10 },
		LeftLeg = { 0, 0, 0, -10, 0, -7 },
	},
	-- Caught mid-stride, sprinting off: leaning into it, the arms against the legs. Side on, looking back at its
	-- thrower.
	{
		Name = "Running",
		Facing = 70,
		Torso = { 0, 0, 0, -15, -9, 0 },
		Head = { 16, -42, 0 },
		RightArm = { 0, 0, 0.12, -48, 0, 6 },
		LeftArm = { 0, 0.04, -0.12, 72, 0, -8 },
		RightLeg = { 0, 0, 0, 54, 0, 3 },
		LeftLeg = { 0, 0, 0, -16, 0, -3 },
	},
	-- 67: both hands held out ahead like a pair of scales, the arms hung from the middle of the torso and a little
	-- behind it, rolled palm out; the dance weighs them, faster and faster until it bursts.
	{
		Name = "SixSeven",
		Torso = { 0, 0, 0, 2, 0, 0 },
		Head = { 4, 0, 4 },
		RightArm = { 0.16, -0.8, 0.3, 88, 10, 8 },
		LeftArm = { -0.16, -0.8, 0.3, 88, -10, -8 },
		RightLeg = { 0, 0, 0, -2, 0, 6 },
		LeftLeg = { 0, 0, 0, -2, 0, -6 },
	},
	-- Gangnam Style as it rides on the beat: sunk and bowed, the elbows out and the hands tilted down to meet at its
	-- belly. The dance lays every part itself.
	{
		Name = "Gangnam",
		Torso = { 0, 0, 0, -15, 0, 0 },
		Head = { -4, 0, 0 },
		RightArm = { -0.27, 0.24, -1.07, 45, 0, -47 },
		LeftArm = { 0.27, 0.04, -0.87, 45, 0, 47 },
		RightLeg = { 0, 0, 0, 15, 0, 9 },
		LeftLeg = { 0, 0, 0, 15, 0, -9 },
	},
	-- Upside down on its hands, the legs kicked apart: taller than the doll standing. The arms are slid down past the
	-- head so its valve stays off the floor.
	{
		Name = "Handstand",
		Torso = { 0, 0, 0, -6, 0, 180 },
		Head = { -14, 0, 6 },
		RightArm = { 0.04, 0.3, 0, 180, 0, 10 },
		LeftArm = { -0.04, 0.3, 0, 180, 0, -14 },
		RightLeg = { 0, 0, 0, 14, 0, 26 },
		LeftLeg = { 0, 0, 0, -6, 0, -20 },
	},
}

-- In the air: folded over, arms round its legs, so the throw reads as a ball and the landing opens it.
local TUCK = {
	Name = "Tuck",
	Torso = { 0, 0, 0, -24, 0, 0 },
	Head = { -24, 0, 0 },
	RightArm = { 0, 0, -0.2, 72, 0, -8 },
	LeftArm = { 0, 0, -0.2, 72, 0, 8 },
	RightLeg = { 0, 0, 0, 96, 0, 6 },
	LeftLeg = { 0, 0, 0, 96, 0, -6 },
}

-- A part's written numbers as a row: slides kept, turns in radians.
local function rowOf(values: { number }): { number }
	if #values == 3 then return { 0, 0, 0, math.rad(values[1]), math.rad(values[2]), math.rad(values[3]) } end
	return { values[1], values[2], values[3], math.rad(values[4]), math.rad(values[5]), math.rad(values[6]) }
end

-- A written pose as rows.
local function rowsOf(pose: { [string]: any }): TRows
	local rows = table.create(#KEYS + 1)
	for index, key in KEYS do
		rows[index] = rowOf(pose[key])
	end
	rows[#KEYS + 1] = { 0, 0, 0, 0, math.rad(pose.Facing or 0), 0 }
	return table.freeze(rows)
end

-- 0 to 1 and eased at both ends.
local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far into the stretch from `from` to `to` beats `at` is: 1 inside it, eased in and out over Tune.EASE.
local function within(at: number, from: number, to: number): number
	return smooth((at - from + Tune.EASE) / Tune.EASE) * smooth((to - at) / Tune.EASE)
end

-- One swing each way over `phase` (radians), resting a little at each end.
local function swing(phase: number): number
	local s = math.sin(phase)
	return s * (1.5 - 0.5 * s * s)
end

-- Adds `weight` of an arm to `row`: its joint slid (studs) and the arm pointed `inward` of straight ahead and
-- `raised` over level (radians). `side` is 1 for the right arm.
local function point(row: { number }, weight: number, side: number, slide: Vector3, inward: number, raised: number)
	if weight <= 0 then return end
	local flat = math.cos(raised)
	row[1] += weight * slide.X * side
	row[2] += weight * slide.Y
	row[3] += weight * slide.Z
	row[4] += weight * math.atan2(math.cos(inward) * flat, -math.sin(raised))
	row[6] += weight * math.asin(-side * math.sin(inward) * flat)
end

-- How far out an arm's joint is slid (studs) for the inner corner of its hand to be `at` studs out from the body's
-- middle, its length leaning in by `lean` (the sine). An arm is a stud wide, its hand ARM under its joint.
local function reach(at: number, lean: number): number
	return at - JOINTS[3].X + 0.5 * math.sqrt(1 - lean * lean) + Tune.ARM * lean
end

-- Lays leg `index` so its sole is at `foot` (studs, from the floor under the body), whatever the torso does, turned
-- `pitch` (its foot ahead) and `roll` (its foot out), on the torso as `rows` has it.
local function plant(rows: TRows, index: number, side: number, foot: Vector3, pitch: number, roll: number)
	local torso, joint = rows[1], JOINTS[index]
	local leg = CFrame.new(foot.X, foot.Y - 3, foot.Z) * CFrame.Angles(pitch, 0, side * roll) * CFrame.new(0, 2, 0)
	local hung = (CFrame.new(torso[1], torso[2], torso[3]) * CFrame.Angles(torso[4], torso[5], torso[6])):Inverse()
		* leg
	local x, y, z = hung:ToEulerAnglesXYZ()
	local row = rows[index]
	row[1], row[2], row[3] = hung.X - joint.X, hung.Y - joint.Y, hung.Z - joint.Z
	row[4], row[5], row[6] = x, y, z
end

-- The roll that leans a standing leg from its sole at `footX` up to its hip, on a torso slid `hips` aside. The hip is
-- taken a little wider than its joint (0.5), so the leg's top corner stays out of the torso.
local function leanTo(side: number, footX: number, hips: number, height: number): number
	return math.atan2((footX - hips) * side - 0.58, height)
end

-- How many times the 67's hands have traded places and back `seconds` into a stand of `lifeSeconds`. Its rate climbs as the
-- square of the share of its life gone: this is that rate's integral. The right hand tops a quarter into each.
function decoyPose.Trades(seconds: number, lifeSeconds: number): number
	local life = math.max(lifeSeconds, 1)
	local t = math.min(seconds, life)
	local climb = Tune.SCALES_FAST - Tune.SCALES_SLOW
	return Tune.SCALES_SLOW * t + climb * t * t * t / (3 * life * life) + Tune.SCALES_FAST * (seconds - t)
end
-- For the emotes' own dances (EmotesController/Bodies/Dances).
decoyPose.Plant = plant
decoyPose.LeanTo = leanTo
decoyPose.RowsOf = rowsOf

-- Gangnam Style's beat.
decoyPose.BEAT_SECONDS = Tune.BEAT_SECONDS

local MOVES: { [string]: TMove } = {
	SixSeven = function(rows: TRows, seconds: number, lifeSeconds: number)
		local life = math.max(lifeSeconds, 1)
		local t = math.min(seconds, life)
		local phase = decoyPose.Trades(seconds, lifeSeconds) * 2 * math.pi
		local size = 1 + (Tune.SCALES_TIGHT - 1) * t / life

		-- The palm is led and the shoulder end follows it: the arm's tilt is what is left between the two.
		local palm = swing(phase) * size
		local follow = swing(phase - Tune.SCALES_SHOULDER_LAG) * size
		local shoulder = Tune.SCALES_SHOULDER * follow
		local tilt = math.asin((Tune.SCALES_PALM * palm - shoulder) / Tune.ARM)
		rows[3][2] += shoulder
		rows[4][2] -= shoulder
		rows[3][4] += tilt
		rows[4][4] -= tilt
		rows[3][5] += Tune.SCALES_HAND_ROLL * palm
		rows[4][5] += Tune.SCALES_HAND_ROLL * palm

		rows[1][1] -= Tune.SCALES_SWAY * follow
		rows[1][6] += Tune.SCALES_ROLL * follow
		rows[2][6] -= Tune.SCALES_HEAD * math.sin(phase - Tune.SCALES_HEAD_LAG) * size
		local hips = rows[1][1]
		plant(rows, 5, 1, Vector3.new(0.75, 0, 0), 0, leanTo(1, 0.75, hips, 2))
		plant(rows, 6, -1, Vector3.new(-0.75, 0, 0), 0, leanTo(-1, -0.75, hips, 2))
	end,
	Gangnam = function(rows: TRows, seconds: number)
		local beats = seconds / Tune.BEAT_SECONDS
		local cycle = beats % (Tune.BAR * 3)
		local lasso = within(cycle, Tune.BAR, Tune.BAR * 2)
		local kicks = within(cycle, Tune.BAR * 2, Tune.BAR * 3)
		local ride = 1 - lasso - kicks
		local steps = ride + lasso

		-- The beat: deepest at 0. A step is up and down within it, at rest at both ends, so the legs can trade there.
		local count = math.floor(beats)
		local at = beats - count
		local turn = at * 2 * math.pi
		local lift = math.sin(math.pi * math.min(at / Tune.STEP_SHARE, 1)) ^ 2
		local lifted = STEPS[count % #STEPS + 1]
		-- The kick keeps to one leg for half its bar, then the other.
		local kicker = if cycle % Tune.BAR < Tune.BAR / 2 then 1 else -1
		local kick = math.sin(math.pi * at) ^ 2

		local hips = lifted * lift * (Tune.HIPS * ride + Tune.HIPS_LASSO * lasso) - kicker * kick * 0.25 * kicks
		local dip = Tune.DIP * (0.5 + 0.5 * math.cos(turn))
		local torso, head = rows[1], rows[2]
		torso[1], torso[2], torso[3] = hips, -dip, 0
		torso[4] = Tune.LEAN * (1 - 0.6 * kicks) - Tune.BOW * math.cos(turn - 0.5)
		torso[5] = lifted * lift * Tune.TURN * steps
		torso[6] = lifted * lift * Tune.TIP * steps + kicker * kick * math.rad(4) * kicks
		head[4] = math.rad(2) - Tune.BOW * math.cos(turn - 1.1)
		head[5] = -torso[5] * 0.6
		head[6] = -torso[6] * 0.5 - kicker * kick * Tune.KICK_HEAD * kicks

		for side = 1, -1, -2 do
			local leg = if side == 1 then 5 else 6
			local up = if side == lifted then lift * steps else 0
			local out = if side == kicker then kick * kicks else 0
			-- Where the sole is, standing or stepping, carried out to where a leg two studs long swept from its hip
			-- (about its joint, 0.5 out and dip under the torso's rest) would have it.
			local stanceX = side * Tune.STANCE + hips * up * 0.6
			local x = stanceX + (hips + side * (0.45 + 2 * math.sin(Tune.KICK_TURN)) - stanceX) * out
			local y = Tune.LIFT * up + (2.1 - dip - 2 * math.cos(Tune.KICK_TURN)) * out
			local stood = leanTo(side, stanceX, hips, 2 - dip)
			local roll = (stood + (math.rad(5) - stood) * up) * (1 - out) + Tune.KICK_TURN * out
			plant(rows, leg, side, Vector3.new(x, y, Tune.LIFT_AHEAD * up), Tune.LIFT_TUCK * up, roll)
		end

		-- The arms are laid from nothing: what the pose wrote is its still picture's (decoy.py's).
		local right, left = rows[3], rows[4]
		for channel = 1, 6 do
			right[channel], left[channel] = 0, 0
		end
		-- The ride: the elbows kept out, the hands tilted down to the belly just after the beat and whipped up to the
		-- chin before the next, the right a little ahead of the left, both thrown over toward the standing foot.
		local over = -lifted * lift * 0.3
		for side = 1, -1, -2 do
			local wave = math.cos(turn - (if side == 1 then 0.8 else 1.15))
			local pull = math.cos(turn - 1.5)
			local hold = if side == 1 then ride else ride + lasso
			local inward = math.rad(50 + 11 * wave)
			local raised = math.rad(-9 - (30 - 13 * lasso) * wave)
			-- Each hand comes to the body's middle and past it, so the two are pressed together however the
			-- arms turn.
			local out = reach(-Tune.CLASP, math.sin(inward) * math.cos(raised)) + over * side * ride
			local slide = Vector3.new(out, 0.14 - 0.14 * pull + side * 0.1, -0.97 - side * 0.1 - 0.2 * lasso)
			point(if side == 1 then right else left, hold, side, slide, inward, raised)
		end
		-- The lasso: a wide cone from the shoulder, in by the head, up, out and forward, a turn a beat.
		local round = turn - 0.36 * 2 * math.pi
		local clear = (0.5 + 0.5 * math.cos(round - Tune.LASSO_CLEAR_AT)) ^ 4
		point(
			right,
			lasso,
			1,
			Vector3.new(0, Tune.LASSO_BOB * (1 + math.cos(round)), -0.03) + Tune.LASSO_CLEAR * clear,
			math.rad(10 - 50 * math.sin(round)),
			math.rad(48 + 34 * math.cos(round))
		)
		-- The side kick: the arms beside the body, the hands on the middle of its waist, the shoulders bouncing.
		for side = 1, -1, -2 do
			local arm = if side == 1 then right else left
			local lean = math.rad(14 + 3 * math.cos(turn - 0.6))
			arm[1] += kicks * side * reach(1 - Tune.PRESS, math.sin(lean))
			arm[2] += kicks * (0.14 - 0.08 * math.cos(turn - 0.6))
			arm[6] -= kicks * side * lean
		end
	end,
}

local poses: { TPose } = table.create(#POSES)
for index, pose in POSES do
	poses[index] = table.freeze({ Name = pose.Name, Rows = rowsOf(pose), Move = MOVES[pose.Name] })
end
decoyPose.TUCK = rowsOf(TUCK)

-- Throw `id`'s pose. Ids count up a throw; the golden ratio's steps land consecutive ids at least a third of the list
-- apart, so it reads as random and every pose comes round as often.
function decoyPose.Of(id: number): TPose
	local share = (id * 0.6180339887) % 1
	return poses[math.floor(share * #poses) + 1]
end

-- The pose named `name` (the previews' way to throw one), or nil.
function decoyPose.Named(name: string): TPose?
	for _, pose in poses do
		if pose.Name == name then return pose end
	end
	return nil
end

-- Each part's move in the torso's rest frame (it carries a part's rest place to its posed one), for `rows` at a body
-- `unit` times an avatar's size, into `out`. The limbs and the head hang on the torso.
function decoyPose.Frames(rows: TRows, unit: number, out: { CFrame })
	local torsoRow = rows[1]
	local torso = CFrame.Angles(0, rows[#JOINTS + 1][5], 0)
		* CFrame.new(torsoRow[1] * unit, torsoRow[2] * unit, torsoRow[3] * unit)
		* CFrame.Angles(torsoRow[4], torsoRow[5], torsoRow[6])
	out[1] = torso
	for index = 2, #JOINTS do
		local row = rows[index]
		local joint = JOINTS[index] * unit
		out[index] = torso
			* CFrame.new(joint.X + row[1] * unit, joint.Y + row[2] * unit, joint.Z + row[3] * unit)
			* CFrame.Angles(row[4], row[5], row[6])
			* CFrame.new(-joint)
	end
end

return table.freeze(decoyPose)
