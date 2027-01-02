-- The Brood set's moving parts (make_brood.py's joints): the Spider Legs' six legs, each a femur turning at its hip
-- block and a shin turning at the knee (in the leg's plane and out of it); the Silk Boots' abdomen on its stem; the Queen's
-- Fangs' two chelicerae, each with its fang. Each follows a target on a spring a little under critically damped.
-- A leg's everyday target is built in layers (breathing standing, a gait walking, spread in the air and braced on a
-- landing, the impale's rear and slam) and shown eased into make_brood.py's JOINT_LIMITS (soft). A strike or a carry
-- takes the leg over: its blade is put on a point in the world by solving the leg's own joints (the solver the build
-- checked, its numbers in BroodReach), and which leg strikes where is the build's reach map, so a strike's pose is one
-- the build found clear of the body and every other piece. Each joint's Pivot attachment carries its frame: a turn of
-- pitch about its X, then of yaw about its Y, as the generator turned them.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)
local BroodReach = require(script.Parent.BroodReach)

local RAD = math.pi / 180

-- make_brood.py JOINT_LIMITS, degrees: each leg's row for its everyday motion (a femur's lift, drop, forward and back;
-- a shin's fold in, open and out of its plane) and its REAR lift (the impale's), the abdomen's and the fangs'. The
-- rear opens the shins REAR_OPEN; its slam drops and folds each row at most SLAM.
local LIMITS = table.freeze({
	Upper = table.freeze({ Lift = 8, Drop = 6, Forward = 8, Back = 3, Fold = 8, Open = 40, Out = 10, Rear = 25 }),
	Middle = table.freeze({ Lift = 4, Drop = 6, Forward = 4, Back = 4, Fold = 6, Open = 40, Out = 10, Rear = 10 }),
	Lower = table.freeze({ Lift = 3, Drop = 8, Forward = 3, Back = 5, Fold = 8, Open = 40, Out = 10, Rear = 5 }),
	Abdomen = table.freeze({ Lift = 10, Drop = 6, Sway = 9 }),
	Fang = table.freeze({ Spread = 28, Close = 6 }),
	REAR_OPEN = 35,
	SLAM = 10,
})

local Tune = table.freeze({
	-- The walk's step (make_brood.py GAIT, degrees): the legs in two alternating threes, each lifted as it swings forward.
	GAIT_LIFT = 3,
	GAIT_SWING = 2,
	-- Steps a second at WALK_SPEED; standing, a leg breathes BREATHE degrees at BREATHE_HZ, each on a phase of its own.
	GAIT_HZ = 2.6,
	WALK_SPEED = 16,
	WALK_EASE = 5,
	BREATHE = 1.5,
	BREATHE_HZ = 0.35,
	-- Now and then a resting leg twitches (a share of its row's open, over TWITCH_SECONDS): every TWITCH_EVERY seconds on
	-- average, and HUNGRY times as often, twice as far, as the legs' hunger fills (the impale coming).
	TWITCH = 0.22,
	TWITCH_SECONDS = 0.28,
	TWITCH_EVERY = 3.5,
	HUNGRY = 4,
	-- Hungrier than this the legs tremble all the time, this far (degrees) this fast.
	TREMBLE_FROM = 0.6,
	TREMBLE = 1.4,
	TREMBLE_HZ = 11,
	-- In the air the legs spread (a share of their lift and open) as the body rises; a landing faster than LAND_SPEED
	-- (studs a second, falling) braces them down, a kick of this many degrees a second for every stud a second.
	AIR_SPREAD = 0.5,
	AIR_SPEED = 30,
	LAND_SPEED = 10,
	LAND_KICK = 6,
	-- A leg's spring (radians a second) and damping ratio, at rest and while it strikes or carries (stiffer: the blade
	-- lands on the beat the server deals it).
	SPRING = 42,
	DAMPING = 0.62,
	STRIKE_SPRING = 75,
	STRIKE_DAMPING = 0.7,
	-- A stab, seconds: the blade cocked up and back by COCK (COCK_UP studs over the line to the body, COCK_BACK of the way
	-- from the body back to where the blade rested), driven in by STRIKE (THROUGH studs past the point it aims at), held
	-- to HOLD, home by DONE. TricksCore.TRICKS.Impale.STRIKE is when the server lands it.
	STAB_COCK = 0.05,
	STAB_STRIKE = 0.1,
	STAB_HOLD = 0.17,
	STAB_DONE = 0.4,
	COCK_UP = 1.1,
	COCK_BACK = 0.55,
	THROUGH = 0.35,
	-- A carry's legs ease onto what they hold, and off it, over this long. A body this near where a stab aims is the
	-- one in its blade.
	HOLD_EASE = 0.12,
	-- ... and off it over this long: let go in the grab's time, a leg snapped home (the user, 2026-12-04).
	HOLD_RELEASE = 0.45,
	SKEWER_NEAR = 1.5,
	-- A held blade this far off its point (studs) is solved afresh.
	HOLD_RESOLVE = 0.3,
	-- A point that moved less than this in a frame (studs) is at rest.
	HOLD_RESTS = 0.05,
	-- The waist attachment stands this far under an R6 root's middle (the reach map is measured from the root's).
	WAIST_OVER_ROOT = -1,
	-- A stab takes a leg the reach map holds clear over the nearest only when its hip is this much further (studs).
	NEAR_SLACK = 0.3,
	-- Re-solved this many steps a frame from the last pose while it follows a moving point.
	FOLLOW_STEPS = 3,
	-- The impale: every leg reared by REAR (lifted, its shin wide open), trembling in the air to SLAM, slammed down by
	-- HIT (TricksCore.TRICKS.Impale.WINDUP: the blow lands then), held to SETTLE, back by DONE.
	IMPALE_REAR = 0.28,
	IMPALE_SLAM = 0.36,
	IMPALE_HIT = 0.42,
	IMPALE_SETTLE = 0.56,
	IMPALE_DONE = 1.05,
	-- The abdomen: its sway either way (degrees) and lag behind the gait, the bob a step, its breath standing; a turn of
	-- the body taken back off it (it keeps its heading and swings after); a web laid flicks it up this much.
	ABDOMEN_SWAY = 2.5,
	ABDOMEN_SWAY_WALK = 4.5,
	ABDOMEN_SWAY_HZ = 0.22,
	ABDOMEN_BOB = 2,
	ABDOMEN_BREATHE = 1.6,
	ABDOMEN_INERTIA = 0.35,
	ABDOMEN_SPRING = 10,
	ABDOMEN_DAMPING = 0.45,
	SPIN_KICK = 40,
	-- The impale's rear lifts it, its slam drops it.
	ABDOMEN_REAR = 0.8,
	-- The fangs: a slow flutter standing (degrees), a stab's flick, a spread for the bite, its snap and its chews.
	FANG_IDLE = 3,
	FANG_IDLE_HZ = 0.7,
	FANG_SPRING = 55,
	FANG_DAMPING = 0.55,
	FANG_FLICK = 9,
	FANG_FLICK_SECONDS = 0.16,
	CHEW_SECONDS = 0.14,
	CHEWS = 3,
	CHEW = 12,
	-- Longer than this between two frames is taken as this (a hitch never flings a leg).
	MAX_DT = 1 / 20,
})

-- How far past its limits a spring may run: what is shown eases toward the limit.
local OVERRUN = 2

export type TJoint = {
	Piece: equipmentPieces.TPiece,
	Pivot: CFrame,
	Unpivot: CFrame,
	Pitch: number,
	PitchVelocity: number,
	Yaw: number,
	YawVelocity: number,
}

-- A leg's four angles, degrees: its femur's yaw and lift, its shin's fold and out (raw: a right leg's forward yaw is
-- positive, a left one's negative).
type TAngles = { number }

-- A strike: when it began, the poses it cocks to and drives into, and the world point it aims at.
type TStrike = { At: number, Cock: TAngles, Hit: TAngles, Target: Vector3 }

export type TLeg = {
	Row: "Upper" | "Middle" | "Lower",
	-- 1 right, -1 left.
	Side: number,
	Thigh: TJoint,
	Shin: TJoint,
	-- Its blade's point in the shin's moved space (the waist attachment's at rest), and the leg's motion this frame.
	Tip: Vector3,
	Moved: CFrame,
	-- The same point from the knee's pivot, and the knee's pivot from the hip's.
	ShinTip: Vector3,
	Between: CFrame,
	-- Its poses table for the solver: angles, and where each puts the blade.
	Seeds: { TAngles },
	SeedTips: { Vector3 },
	SeedBiases: { number },
	-- The gait's group (0 or 0.5 of a step) and its own breath.
	Step: number,
	Breath: number,
	TwitchAt: number,
	TwitchSize: number,
	Strike: TStrike?,
	-- A carry: what it holds (a world point each frame, nil to let go), how much of the leg it has, its last pose.
	Hold: (() -> Vector3?)?,
	HoldShare: number,
	HoldPose: TAngles,
	-- Where the point it holds was (waist space): last frame, and when the leg was last solved afresh for it.
	HoldWas: Vector3?,
	HoldSolved: Vector3?,
	-- Its blade point's attachment, once something has hung from it (Brood.TipPoint).
	TipPoint: Attachment?,
}

export type TRig = {
	Legs: { TLeg },
	Abdomen: TJoint?,
	Fangs: { TJoint },
	Walk: number,
	GaitPhase: number,
	-- The abdomen's sway: slow standing, with the gait walking.
	SwayPhase: number,
	Heading: number?,
	FallSpeed: number,
	-- 0 to 1: the legs' hunger (TricksCore.FIRED.Hunger).
	Hunger: number,
	ImpaleAt: number,
	-- The bite: when the fangs began to spread and when they snap shut.
	BiteAt: number,
	SnapAt: number,
	FlickAt: number,
	IsFresh: boolean,
}

local Brood = {}

local ROWS = table.freeze({ "Upper", "Middle", "Lower" })

local function jointOf(piece: equipmentPieces.TPiece, pivot: Attachment): TJoint
	-- In the body attachment's space, the frame Move works in: the handle's attachment undone, the pivot's turn kept.
	local at = piece.Attachment.CFrame:Inverse() * pivot.CFrame
	return { Piece = piece, Pivot = at, Unpivot = at:Inverse(), Pitch = 0, PitchVelocity = 0, Yaw = 0, YawVelocity = 0 }
end

-- A turn of `pitch` about the joint's X, then `yaw` about its Y, about its pivot (radians).
local function turn(joint: TJoint, pitch: number, yaw: number): CFrame
	return joint.Pivot
		* CFrame.fromAxisAngle(Vector3.yAxis, yaw)
		* CFrame.fromAxisAngle(Vector3.xAxis, pitch)
		* joint.Unpivot
end

-- `at` turned `pitch` about X, then `yaw` about Y, each by its sine and cosine.
local function swung(at: Vector3, sinPitch: number, cosPitch: number, sinYaw: number, cosYaw: number): Vector3
	local x, y, z = at.X, at.Y, at.Z
	local out = sinPitch * y + cosPitch * z
	return Vector3.new(cosYaw * x + sinYaw * out, cosPitch * y - sinPitch * z, cosYaw * out - sinYaw * x)
end

-- The blade's point for a shin at `fold` and `out` (degrees), as the thigh's own turn takes it: in the hip pivot's space.
local function shinTip(leg: TLeg, fold: number, out: number): Vector3
	local pitch, yaw = fold * RAD, out * RAD
	return leg.Between * swung(leg.ShinTip, math.sin(pitch), math.cos(pitch), math.sin(yaw), math.cos(yaw))
end

-- The blade's point for `angles` (degrees), in the waist attachment's space: turn's two joints without their frames, for a
-- stab looks at thousands.
local function tipAt(leg: TLeg, angles: TAngles): Vector3
	local yaw, pitch = angles[1] * RAD, angles[2] * RAD
	local at = shinTip(leg, angles[3], angles[4])
	return leg.Thigh.Pivot * swung(at, math.sin(pitch), math.cos(pitch), math.sin(yaw), math.cos(yaw))
end

-- The poses table the solver is seeded from (BroodReach.SEED_RANGE), built once a leg is put on.
local function seedsOf(leg: TLeg)
	local ranges = BroodReach.SEED_RANGE
	for yaw = ranges[1][1], ranges[1][2], ranges[1][3] do
		for lift = ranges[2][1], ranges[2][2], ranges[2][3] do
			for fold = ranges[3][1], ranges[3][2], ranges[3][3] do
				for out = ranges[4][1], ranges[4][2], ranges[4][3] do
					local angles = { yaw, lift, fold, out }
					table.insert(leg.Seeds, angles)
					table.insert(leg.SeedTips, tipAt(leg, angles))
					-- Of two as near, the one less far from rest.
					table.insert(leg.SeedBiases, 0.01 * (math.abs(yaw) + math.abs(lift) + math.abs(out)))
				end
			end
		end
	end
end

-- `steps` steps of the solver from `angles` toward putting the blade on `target` (waist space, studs): damped least
-- squares, each joint pulled toward rest (make_brood.py's leg_solve, its numbers BroodReach's).
-- make_brood.py works in units of an eighth of a stud: its Jacobian is 8 times this one, so its damping and pull are 64
-- times these. In plain numbers and in the hip pivot's space (a turn of all of it changes no length): a stab's two
-- solves were 30 to 50 ms of a phone's, twice a second.
local function refine(leg: TLeg, angles: TAngles, target: Vector3, steps: number): TAngles
	local yaw, lift, fold, out = angles[1], angles[2], angles[3], angles[4]
	local pull, scale, most = BroodReach.PULL, 1 / 64, BroodReach.STEP
	local damping = BroodReach.DAMPING / 64
	local pullYaw, pullLift, pullFold, pullOut = pull[1] * scale, pull[2] * scale, pull[3] * scale, pull[4] * scale
	local goal = leg.Thigh.Unpivot * target
	local half = 0.5 * RAD
	local sinHalf, cosHalf = math.sin(half), math.cos(half)
	for _ = 1, steps do
		local sinYaw, cosYaw = math.sin(yaw * RAD), math.cos(yaw * RAD)
		local sinLift, cosLift = math.sin(lift * RAD), math.cos(lift * RAD)
		local shin = shinTip(leg, fold, out)
		local miss = swung(shin, sinLift, cosLift, sinYaw, cosYaw) - goal
		-- How the blade moves for a degree of each joint, half a degree either side of where it is.
		local sinMore, cosMore = sinYaw * cosHalf + cosYaw * sinHalf, cosYaw * cosHalf - sinYaw * sinHalf
		local sinLess, cosLess = sinYaw * cosHalf - cosYaw * sinHalf, cosYaw * cosHalf + sinYaw * sinHalf
		local byYaw = swung(shin, sinLift, cosLift, sinMore, cosMore) - swung(shin, sinLift, cosLift, sinLess, cosLess)
		sinMore, cosMore = sinLift * cosHalf + cosLift * sinHalf, cosLift * cosHalf - sinLift * sinHalf
		sinLess, cosLess = sinLift * cosHalf - cosLift * sinHalf, cosLift * cosHalf + sinLift * sinHalf
		local byLift = swung(shin, sinMore, cosMore, sinYaw, cosYaw) - swung(shin, sinLess, cosLess, sinYaw, cosYaw)
		local byFold =
			swung(shinTip(leg, fold + 0.5, out) - shinTip(leg, fold - 0.5, out), sinLift, cosLift, sinYaw, cosYaw)
		local byOut =
			swung(shinTip(leg, fold, out + 0.5) - shinTip(leg, fold, out - 0.5), sinLift, cosLift, sinYaw, cosYaw)

		-- (JtJ + damping) step = -Jt miss - pull, by its square root (it is symmetric and, damped, never singular).
		local a11 = byYaw:Dot(byYaw) + damping + pullYaw
		local l21, l31, l41 = byLift:Dot(byYaw) / a11, byFold:Dot(byYaw) / a11, byOut:Dot(byYaw) / a11
		local a22 = byLift:Dot(byLift) + damping + pullLift - l21 * l21 * a11
		local l32 = (byFold:Dot(byLift) - l31 * l21 * a11) / a22
		local l42 = (byOut:Dot(byLift) - l41 * l21 * a11) / a22
		local a33 = byFold:Dot(byFold) + damping + pullFold - l31 * l31 * a11 - l32 * l32 * a22
		local l43 = (byOut:Dot(byFold) - l41 * l31 * a11 - l42 * l32 * a22) / a33
		local a44 = byOut:Dot(byOut) + damping + pullOut - l41 * l41 * a11 - l42 * l42 * a22 - l43 * l43 * a33
		local b1 = -byYaw:Dot(miss) - pullYaw * yaw
		local b2 = -byLift:Dot(miss) - pullLift * lift - l21 * b1
		local b3 = -byFold:Dot(miss) - pullFold * fold - l31 * b1 - l32 * b2
		local b4 = -byOut:Dot(miss) - pullOut * out - l41 * b1 - l42 * b2 - l43 * b3
		local d4 = b4 / a44
		local d3 = b3 / a33 - l43 * d4
		local d2 = b2 / a22 - l32 * d3 - l42 * d4
		local d1 = b1 / a11 - l21 * d2 - l31 * d3 - l41 * d4

		local size = math.sqrt(d1 * d1 + d2 * d2 + d3 * d3 + d4 * d4)
		local cap = if size > most then most / size else 1
		yaw, lift, fold, out = yaw + d1 * cap, lift + d2 * cap, fold + d3 * cap, out + d4 * cap
	end
	return { yaw, lift, fold, out }
end

-- The angles that put `leg`'s blade on `target` (waist space): refined from the nearest few of its seed poses.
local function solveFor(leg: TLeg, target: Vector3): TAngles
	local count = BroodReach.SEEDS
	local picks, scores = table.create(count, 0), table.create(count, math.huge)
	local biases = leg.SeedBiases
	for index, tip in leg.SeedTips do
		local score = (tip - target).Magnitude * 8 + biases[index]
		if score >= scores[count] then continue end
		-- Among the nearest: in its order, the last of them out.
		local place = count
		while place > 1 and score < scores[place - 1] do
			picks[place], scores[place] = picks[place - 1], scores[place - 1]
			place -= 1
		end
		picks[place], scores[place] = index, score
	end
	local found, foundOff = nil, math.huge
	for _, pick in picks do
		if pick == 0 then continue end
		local angles = refine(leg, leg.Seeds[pick], target, BroodReach.REFINE)
		local off = (tipAt(leg, angles) - target).Magnitude
		if not found or off < foundOff - 0.5 / 8 then
			found, foundOff = angles, off
		end
	end
	return found or { 0, 0, 0, 0 }
end

-- The Brood's moving parts among `parts` (one piece's), or nil when it has none.
function Brood.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		if piece.Pivot then byName[piece.Accessory.Name] = piece end
	end

	local legs: { TLeg } = {}
	for index, row in ROWS do
		for _, side in { "Right", "Left" } do
			local thigh = byName[`Leg{row}{side}`]
			local shin = byName[`Leg{row}{side}Shin`]
			if not thigh or not thigh.Pivot or not shin or not shin.Pivot then continue end
			local sign = if side == "Right" then 1 else -1
			local rest = BroodReach.TIPS[row]
			local tip = Vector3.new(rest.X * sign, rest.Y, rest.Z)
			local hip, knee = jointOf(thigh, thigh.Pivot), jointOf(shin, shin.Pivot)
			local leg: TLeg = {
				Row = row :: any,
				Side = sign,
				Thigh = hip,
				Shin = knee,
				Tip = tip,
				Moved = CFrame.identity,
				ShinTip = knee.Unpivot * tip,
				Between = hip.Unpivot * knee.Pivot,
				Seeds = {},
				SeedTips = {},
				SeedBiases = {},
				-- The alternating threes: Upper Right, Middle Left, Lower Right against the other three.
				Step = if (index + (if sign > 0 then 0 else 1)) % 2 == 0 then 0.5 else 0,
				Breath = math.random() * math.pi * 2,
				TwitchAt = -math.huge,
				TwitchSize = 0,
				Strike = nil,
				Hold = nil,
				HoldShare = 0,
				HoldPose = { 0, 0, 0, 0 },
				HoldWas = nil,
				HoldSolved = nil,
				TipPoint = nil,
			}
			seedsOf(leg)
			table.insert(legs, leg)
		end
	end

	local abdomenPiece = byName.Abdomen
	local abdomen = if abdomenPiece and abdomenPiece.Pivot then jointOf(abdomenPiece, abdomenPiece.Pivot) else nil
	local fangs: { TJoint } = {}
	for _, name in { "FangRight", "FangLeft" } do
		local fang = byName[name]
		if fang and fang.Pivot then table.insert(fangs, jointOf(fang, fang.Pivot)) end
	end
	if #legs == 0 and not abdomen and #fangs == 0 then return nil end

	return {
		Legs = legs,
		Abdomen = abdomen,
		Fangs = fangs,
		Walk = 0,
		GaitPhase = math.random() * math.pi * 2,
		SwayPhase = math.random() * math.pi * 2,
		Heading = nil,
		FallSpeed = 0,
		Hunger = 0,
		ImpaleAt = -math.huge,
		BiteAt = -math.huge,
		SnapAt = -math.huge,
		FlickAt = -math.huge,
		IsFresh = true,
	}
end

-- ============================== What the tricks ask ==============================

-- The waist attachment's frame in the world for `leg` (what its motion is in).
local function waistOf(leg: TLeg): CFrame?
	local body = leg.Thigh.Piece.BodyAttachment
	return if body then body.WorldCFrame else nil
end

-- Whether the reach map holds `target` (world) clear for `leg`. Read in the waist's frame, the torso's, which the legs
-- hang from: an armed body's torso turns to its aim, up to a right angle off its root, and read off the root the map
-- held a far leg clear and a near one not.
local function isClear(leg: TLeg, target: Vector3): boolean
	local waist = waistOf(leg)
	if not waist then return false end
	local at = waist:PointToObjectSpace(target) + Vector3.yAxis * Tune.WAIST_OVER_ROOT
	local bearing = math.deg(math.atan2(at.X * leg.Side, -at.Z))
	if bearing < BroodReach.AZ_FROM then
		bearing += 360
	end
	local cells = BroodReach.Clear[leg.Row][math.floor((bearing - BroodReach.AZ_FROM) / BroodReach.AZ_STEP + 0.5) + 1]
	if not cells then return false end
	local heights = BroodReach.HEIGHTS
	local count = #cells // #heights
	local di = math.floor((Vector3.new(at.X, 0, at.Z).Magnitude - BroodReach.DIST_FROM) / BroodReach.DIST_STEP + 0.5)
	if di >= count then return false end
	di = math.max(di, 0)
	-- An R6 root stands 3 over its feet; the nearest of the map's heights.
	local height = at.Y + 3
	local hi, best = 0, math.huge
	for index, mapped in heights do
		local off = math.abs(mapped - height)
		if off < best then
			hi, best = index - 1, off
		end
	end
	local cell = hi * count + di + 1
	return string.sub(cells, cell, cell) == "#"
end

-- The leg that stabs a body at `target` (world): the free one whose hip is nearest it (the user, 2026-12-04: the legs
-- nearer the body strike, never the ones further), one the reach map holds clear there only when its hip is as near
-- within NEAR_SLACK (a body straight ahead). The map's holes are mostly a blade brushing another leg standing at rest,
-- and taking only clear legs sent the far one reaching across the body. A leg mid-stab is not free, so the nearest two
-- take turns.
local function stabber(rig: TRig, target: Vector3): TLeg?
	local nearest, nearestDistance = nil, math.huge
	local clear, clearDistance = nil, math.huge
	for _, leg in rig.Legs do
		if leg.Strike or leg.Hold then continue end
		local waist = waistOf(leg)
		if not waist then continue end
		local distance = ((waist * leg.Thigh.Pivot).Position - target).Magnitude
		if distance < nearestDistance then
			nearest, nearestDistance = leg, distance
		end
		if distance < clearDistance and isClear(leg, target) then
			clear, clearDistance = leg, distance
		end
	end

	if clear and clearDistance <= nearestDistance + Tune.NEAR_SLACK then return clear end
	return nearest
end

-- A leg stabs at `target` (world) now: cocked up and back, driven onto it. Returns the leg, or nil with none free.
function Brood.Stab(rig: TRig, target: Vector3, now: number): TLeg?
	local leg = stabber(rig, target)
	if not leg then return nil end
	local waist = waistOf(leg)
	if not waist then return nil end
	local aimed = waist:PointToObjectSpace(target)
	local from = leg.Moved * leg.Tip - aimed
	local into = if from.Magnitude > 1e-3 then -from.Unit else Vector3.zero
	leg.Strike = {
		At = now,
		Cock = solveFor(leg, aimed + from * Tune.COCK_BACK + Vector3.yAxis * Tune.COCK_UP),
		Hit = solveFor(leg, aimed + into * Tune.THROUGH),
		Target = target,
	}
	rig.FlickAt = now
	return leg
end

-- The leg that spears what is at `target` (world) and holds it on its blade where `point` answers: the one whose stab
-- is in it now (its blade is already there), else the free one whose hip is nearest it (the user: "it's using the leg
-- that is far from the zombie instead of the one that is closer"; it was the upper leg on the side the body was, which
-- a body straight ahead made either). Returns the leg, or nil with none.
function Brood.Skewer(rig: TRig, target: Vector3, now: number, point: () -> Vector3?): TLeg?
	local struck, nearest, nearestDistance = nil, nil, math.huge
	for _, leg in rig.Legs do
		local strike = leg.Strike
		if strike and now - strike.At <= Tune.STAB_DONE and (strike.Target - target).Magnitude <= Tune.SKEWER_NEAR then
			struck = leg
		end
		if leg.Hold then continue end
		local waist = waistOf(leg)
		if not waist then continue end
		local distance = ((waist * leg.Thigh.Pivot).Position - target).Magnitude
		if distance < nearestDistance then
			nearest, nearestDistance = leg, distance
		end
	end
	local leg = struck or nearest
	if not leg then return nil end
	-- A blade already in the body holds on from where its stab drove it, never pulled toward rest first.
	local strike = leg.Strike
	if strike and leg == struck then
		leg.HoldPose = strike.Hit
		leg.HoldShare = 1
	end
	leg.Strike = nil
	Brood.Hold(leg, point)
	return leg
end

-- Every leg rears and slams; the abdomen with them, the fangs spread and snap on the slam.
function Brood.Impale(rig: TRig, now: number)
	rig.ImpaleAt = now
end

-- `leg` takes hold of what `point` answers each frame (a world point; nil lets go).
function Brood.Hold(leg: TLeg, point: (() -> Vector3?)?)
	leg.Hold = point
	leg.HoldWas = nil
	leg.HoldSolved = nil
	leg.Strike = nil
end

-- The fangs spread now and snap shut `seconds` later, then chew.
function Brood.Bite(rig: TRig, now: number, seconds: number)
	rig.BiteAt = now
	rig.SnapAt = now + seconds
end

function Brood.SetHunger(rig: TRig, share: number)
	rig.Hunger = share
end

-- A web laid: the abdomen flicks up.
function Brood.Spin(rig: TRig)
	local abdomen = rig.Abdomen
	if abdomen then
		abdomen.PitchVelocity += Tune.SPIN_KICK * RAD * (0.6 + math.random() * 0.4)
	end
end

-- Where `leg`'s blade point is now, from its piece's body attachment.
function Brood.TipOf(leg: TLeg): Vector3?
	local waist = waistOf(leg)
	if not waist then return nil end
	return waist * leg.Moved * leg.Tip
end

-- An attachment at `leg`'s blade point, for what hangs from it: the engine moves it with the blade.
function Brood.TipPoint(leg: TLeg): Attachment
	local known = leg.TipPoint
	if known then return known end

	local piece = leg.Shin.Piece
	local made = Instance.new("Attachment")
	made.Name = "Tip"
	made.Position = piece.Attachment.CFrame * leg.Tip
	made.Parent = piece.Handle
	leg.TipPoint = made
	return made
end

-- The leg of `rig` on `side` (1 right, -1 left) in `row`, or nil.
function Brood.Leg(rig: TRig, row: string, side: number): TLeg?
	for _, leg in rig.Legs do
		if leg.Row == row and leg.Side == side then return leg end
	end
	return nil
end

-- ============================== Motion ==============================

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- `angle` as shown: itself near rest, easing toward `high` above 0 or `-low` below it, never reaching them.
local function soft(angle: number, low: number, high: number): number
	if angle >= 0 then return high * math.tanh(angle / high) end
	return low * math.tanh(angle / low)
end

-- A key's value at `t` along `keys` ({ time, value } in order), eased between keys, 0 outside them.
local function curve(keys: { { number } }, t: number): number
	if t <= keys[1][1] or t >= keys[#keys][1] then return 0 end
	for index = 2, #keys do
		local key = keys[index]
		if t > key[1] then continue end
		local before = keys[index - 1]
		local u = smooth((t - before[1]) / (key[1] - before[1]))
		return before[2] + (key[2] - before[2]) * u
	end
	return 0
end

local IMPALE_LIFT = {
	{ 0, 0 },
	{ Tune.IMPALE_REAR, 1 },
	{ Tune.IMPALE_SLAM, 1 },
	{ Tune.IMPALE_HIT, -1 },
	{ Tune.IMPALE_SETTLE, -0.8 },
	{ Tune.IMPALE_DONE, 0 },
}
local IMPALE_FOLD = {
	{ 0, 0 },
	{ Tune.IMPALE_REAR, -1 },
	{ Tune.IMPALE_SLAM, -0.95 },
	{ Tune.IMPALE_HIT, 1 },
	{ Tune.IMPALE_SETTLE, 0.7 },
	{ Tune.IMPALE_DONE, 0 },
}
local TWITCH = { { 0, 0 }, { 0.35, 1 }, { 1, 0 } }

local function lerpAngles(a: TAngles, b: TAngles, u: number): TAngles
	return { a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u }
end

-- What a strike asks of the leg at `elapsed` into it, from `rest`: cocked, driven in, held, home. nil once it is over.
local function striking(strike: TStrike, rest: TAngles, elapsed: number): TAngles?
	if elapsed >= Tune.STAB_DONE then return nil end
	if elapsed < Tune.STAB_COCK then return lerpAngles(rest, strike.Cock, smooth(elapsed / Tune.STAB_COCK)) end
	if elapsed < Tune.STAB_STRIKE then
		local u = (elapsed - Tune.STAB_COCK) / (Tune.STAB_STRIKE - Tune.STAB_COCK)
		-- Driven: slow out of the cock, fastest as it lands.
		return lerpAngles(strike.Cock, strike.Hit, u * u)
	end
	if elapsed < Tune.STAB_HOLD then return strike.Hit end
	return lerpAngles(strike.Hit, rest, smooth((elapsed - Tune.STAB_HOLD) / (Tune.STAB_DONE - Tune.STAB_HOLD)))
end

local function stepLeg(rig: TRig, leg: TLeg, dt: number, now: number, rising: number, landed: number)
	local limit = LIMITS[leg.Row]
	local walk = rig.Walk

	-- Standing: a breath, and now and then a twitch, more often and farther as the legs hunger.
	leg.Breath += 2 * math.pi * Tune.BREATHE_HZ * dt
	local hunger = rig.Hunger
	if now - leg.TwitchAt > Tune.TWITCH_SECONDS then
		local every = Tune.TWITCH_EVERY / (1 + (Tune.HUNGRY - 1) * hunger)
		if math.random() < dt / every then
			leg.TwitchAt = now
			leg.TwitchSize = Tune.TWITCH * (1 + hunger) * (0.6 + 0.4 * math.random())
		end
	end
	local twitch = curve(TWITCH, (now - leg.TwitchAt) / Tune.TWITCH_SECONDS) * leg.TwitchSize
	local breath = Tune.BREATHE * math.sin(leg.Breath) * (1 - walk)
	local tremble = 0
	if hunger > Tune.TREMBLE_FROM then
		local share = (hunger - Tune.TREMBLE_FROM) / (1 - Tune.TREMBLE_FROM)
		tremble = Tune.TREMBLE * share * math.sin(now * Tune.TREMBLE_HZ * 2 * math.pi + leg.Breath * 3)
	end

	-- Walking: its three lifted as they swing forward, the other three back on the floor.
	local phase = rig.GaitPhase + leg.Step * 2 * math.pi
	local gaitSwing = Tune.GAIT_SWING * math.sin(phase) * walk
	local gaitLift = Tune.GAIT_LIFT * math.max(math.cos(phase), 0) * walk

	-- The impale, as shares of the row's rear and slam.
	local impaling = now - rig.ImpaleAt
	local liftShare = curve(IMPALE_LIFT, impaling) + rising * Tune.AIR_SPREAD
	local foldShare = curve(IMPALE_FOLD, impaling) - rising * Tune.AIR_SPREAD
	local lift = breath * 0.5
		+ gaitLift
		+ tremble * 0.5
		+ (if liftShare >= 0 then liftShare * limit.Rear else liftShare * math.min(limit.Drop, LIMITS.SLAM))
	local fold = -breath
		+ tremble
		- twitch * limit.Open
		+ (if foldShare >= 0 then foldShare * math.min(limit.Fold, LIMITS.SLAM) else foldShare * LIMITS.REAR_OPEN)
	-- Everyday, eased into its limits; a right leg's forward is a positive yaw, a left one's a negative.
	local rest: TAngles = {
		soft(gaitSwing, limit.Back, limit.Forward) * leg.Side,
		soft(lift, limit.Drop, limit.Rear),
		soft(fold, limit.Open, limit.Fold),
		0,
	}

	-- A strike or a carry takes it over.
	local target = rest
	local isDriven = false
	local strike = leg.Strike
	if strike then
		local struck = striking(strike, rest, now - strike.At)
		if struck then
			target = struck
			isDriven = true
		else
			leg.Strike = nil
		end
	end
	local hold = leg.Hold
	local point = if hold then hold() else nil
	if hold and not point then leg.Hold = nil end
	local wasHeld = leg.HoldShare > 0
	leg.HoldShare = math.clamp(leg.HoldShare + (if point then dt / Tune.HOLD_EASE else -dt / Tune.HOLD_RELEASE), 0, 1)
	if point then
		local waist = waistOf(leg)
		if waist then
			local aimed = waist:PointToObjectSpace(point)
			local pose = if wasHeld then refine(leg, leg.HoldPose, aimed, Tune.FOLLOW_STEPS) else solveFor(leg, aimed)
			-- Followed a long way, the pose can stick short of the point. Solved afresh then, as a stab is, and the
			-- nearer kept: a fresh solve is 1.4 ms, so only once the point rests, and once for a point out of its
			-- reach.
			local was, solved = leg.HoldWas, leg.HoldSolved
			local isResting = was ~= nil and (was - aimed).Magnitude <= Tune.HOLD_RESTS
			local isSolved = solved ~= nil and (solved - aimed).Magnitude <= Tune.HOLD_RESOLVE
			leg.HoldWas = aimed
			if wasHeld and isResting and not isSolved then
				local off = (tipAt(leg, pose) - aimed).Magnitude
				if off > Tune.HOLD_RESOLVE then
					leg.HoldSolved = aimed
					local fresh = solveFor(leg, aimed)
					if (tipAt(leg, fresh) - aimed).Magnitude < off then pose = fresh end
				end
			end
			leg.HoldPose = pose
		end
	end
	if leg.HoldShare > 0 then
		target = lerpAngles(target, leg.HoldPose, smooth(leg.HoldShare))
		isDriven = true
	end

	local omega = if isDriven then Tune.STRIKE_SPRING else Tune.SPRING
	local damping = if isDriven then Tune.STRIKE_DAMPING else Tune.DAMPING
	local thigh, shin = leg.Thigh, leg.Shin
	if rig.IsFresh then
		thigh.Yaw, thigh.Pitch, shin.Pitch, shin.Yaw =
			target[1] * RAD, target[2] * RAD, target[3] * RAD, target[4] * RAD
	end
	thigh.PitchVelocity -= landed
	shin.PitchVelocity += landed * 0.6
	thigh.Yaw, thigh.YawVelocity = springStep(thigh.Yaw, thigh.YawVelocity, target[1] * RAD, omega, damping, dt)
	thigh.Pitch, thigh.PitchVelocity = springStep(thigh.Pitch, thigh.PitchVelocity, target[2] * RAD, omega, damping, dt)
	shin.Pitch, shin.PitchVelocity = springStep(shin.Pitch, shin.PitchVelocity, target[3] * RAD, omega, damping, dt)
	shin.Yaw, shin.YawVelocity = springStep(shin.Yaw, shin.YawVelocity, target[4] * RAD, omega, damping, dt)

	local carried = turn(thigh, thigh.Pitch, thigh.Yaw)
	equipmentPieces.Move(thigh.Piece, carried)
	local bent = carried * turn(shin, shin.Pitch, shin.Yaw)
	equipmentPieces.Move(shin.Piece, bent)
	leg.Moved = bent
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function stepAbdomen(rig: TRig, abdomen: TJoint, dt: number, now: number, turned: number, rising: number)
	local limit = LIMITS.Abdomen
	local walk = rig.Walk
	rig.SwayPhase += 2 * math.pi * (Tune.ABDOMEN_SWAY_HZ + (Tune.GAIT_HZ * 0.5 - Tune.ABDOMEN_SWAY_HZ) * walk) * dt
	local sway = (Tune.ABDOMEN_SWAY + (Tune.ABDOMEN_SWAY_WALK - Tune.ABDOMEN_SWAY) * walk) * math.sin(rig.SwayPhase)
	local bob = Tune.ABDOMEN_BOB * walk * math.sin(rig.GaitPhase * 2)
		+ Tune.ABDOMEN_BREATHE * (1 - walk) * math.sin(now * 0.9)
	local impale = curve(IMPALE_LIFT, now - rig.ImpaleAt)
	local lift = bob + impale * Tune.ABDOMEN_REAR * (if impale >= 0 then limit.Lift else limit.Drop) - rising * 3
	if rig.IsFresh then
		abdomen.Pitch, abdomen.Yaw = lift * RAD, sway * RAD
	end
	abdomen.Yaw -= turned * Tune.ABDOMEN_INERTIA
	abdomen.Pitch, abdomen.PitchVelocity =
		springStep(abdomen.Pitch, abdomen.PitchVelocity, lift * RAD, Tune.ABDOMEN_SPRING, Tune.ABDOMEN_DAMPING, dt)
	abdomen.Yaw, abdomen.YawVelocity =
		springStep(abdomen.Yaw, abdomen.YawVelocity, sway * RAD, Tune.ABDOMEN_SPRING, Tune.ABDOMEN_DAMPING, dt)
	-- The Yaw may run past its limit by a turn: what is shown eases into it.
	abdomen.Yaw = math.clamp(abdomen.Yaw, -limit.Sway * OVERRUN * RAD, limit.Sway * OVERRUN * RAD)
	local pitch = soft(abdomen.Pitch, limit.Drop * RAD, limit.Lift * RAD)
	local yaw = soft(abdomen.Yaw, limit.Sway * RAD, limit.Sway * RAD)
	equipmentPieces.Move(abdomen.Piece, turn(abdomen, pitch, yaw))
end

-- How far open the fangs are asked to be (+ spread) at `now`.
local function fangTarget(rig: TRig, now: number): number
	local limit = LIMITS.Fang
	local idle = Tune.FANG_IDLE
		* (0.5 + 0.5 * math.sin(now * Tune.FANG_IDLE_HZ * 2 * math.pi))
		* (0.6 + 0.4 * math.sin(now * 2.3))
	local flicking = now - rig.FlickAt
	local flick = if flicking < Tune.FANG_FLICK_SECONDS
		then Tune.FANG_FLICK * math.sin(flicking / Tune.FANG_FLICK_SECONDS * math.pi)
		else 0
	-- The impale: they spread as the legs rear and snap on the slam.
	local impale = curve(IMPALE_LIFT, now - rig.ImpaleAt)
	local reared = if impale > 0 then impale * limit.Spread * 0.8 else impale * limit.Close
	-- The bite: spread wide until the snap, shut hard on it, then chewed.
	local bite = 0
	if now >= rig.BiteAt and now < rig.SnapAt then
		bite = smooth((now - rig.BiteAt) / math.max(math.min(rig.SnapAt - rig.BiteAt, 0.25), 0.01)) * limit.Spread
	elseif now >= rig.SnapAt then
		local chewing = (now - rig.SnapAt) / Tune.CHEW_SECONDS
		if chewing < 0.5 then
			bite = -limit.Close
		elseif chewing < Tune.CHEWS + 0.5 then
			bite = Tune.CHEW
				* math.max(math.sin((chewing - 0.5) * math.pi), 0)
				* (1 - (chewing - 0.5) / (Tune.CHEWS + 1))
		end
	end
	return idle + flick + reared + bite
end

local function stepFangs(rig: TRig, dt: number, now: number)
	local limit = LIMITS.Fang
	local target = fangTarget(rig, now)
	for _, fang in rig.Fangs do
		if rig.IsFresh then fang.Pitch = target * RAD end
		fang.Pitch, fang.PitchVelocity =
			springStep(fang.Pitch, fang.PitchVelocity, target * RAD, Tune.FANG_SPRING, Tune.FANG_DAMPING, dt)
		equipmentPieces.Move(fang.Piece, turn(fang, soft(fang.Pitch, limit.Close * RAD, limit.Spread * RAD), 0))
	end
end

-- One frame of `rig` on a body whose root is `root`.
function Brood.Step(rig: TRig, dt: number, now: number, root: BasePart)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local look = root.CFrame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local turned = if rig.Heading then wrap(heading - rig.Heading) else 0
	rig.Heading = heading
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local isAirborne = math.abs(velocity.Y) > Tune.AIR_SPEED * 0.2
	local walkTarget = if isAirborne then 0 else math.min(speed / Tune.WALK_SPEED, 1)
	rig.Walk += (walkTarget - rig.Walk) * (1 - math.exp(-Tune.WALK_EASE * dt))
	rig.GaitPhase += 2 * math.pi * Tune.GAIT_HZ * math.min(speed / Tune.WALK_SPEED, 1.4) * dt
	local rising = math.clamp(velocity.Y / Tune.AIR_SPEED, 0, 1)

	local landed = 0
	if rig.FallSpeed > Tune.LAND_SPEED and velocity.Y > -1 then landed = rig.FallSpeed * Tune.LAND_KICK * RAD end
	rig.FallSpeed = math.max(-velocity.Y, 0)

	for _, leg in rig.Legs do
		stepLeg(rig, leg, dt, now, rising, landed)
	end
	local abdomen = rig.Abdomen
	if abdomen then stepAbdomen(rig, abdomen, dt, now, turned, rising) end
	if #rig.Fangs > 0 then stepFangs(rig, dt, now) end
	rig.IsFresh = false
end

return Brood
