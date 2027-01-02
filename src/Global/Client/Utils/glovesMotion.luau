-- The Boxing Gloves' motion: a pair, so each arm is its own (meleeMotion moves one weapon). In third person the body is
-- glovesBody (the HUSS emote's boxer), in first person each arm has keys of its own on the same beats: it is loaded, throws,
-- and comes straight back to the guard at the edge of the view as the other one goes. On both the coil lets go, the glove
-- lands flat on whoever stands there, the coil unloads behind them to its full length and snaps the glove home against its
-- cuff, where it bounces. Pure: it owns no instance and makes no table a frame.
--
-- Spaces: third person is worked out from the holder's feet (-Z the way they face, +Y up), first person in the camera's.
-- Coil, glove and cuff are measured in studs at the model's own size; first person's are drawn `Hold.Scale` as big.
-- Read from the state, when the stage or the game writes them: Aim (the feet of who the punch would land on, in the
-- holder's space), AimRadius, AimTall.
local glovesBody = require(script.Parent.glovesBody)
local recoilSpring = require(script.Parent.recoilSpring)
local stepSwing = require(script.Parent.stepSwing)

local glovesMotion = {}

local V = Vector3.new
local settle = recoilSpring.Settle

local Tune = {
	-- Seconds after the press: the arm is loaded and lets go; the glove lands.
	LOADED = 0.042,
	HIT = 0.1,
	-- After it: the coil runs out behind the body, holds there, and lets go of the glove for home.
	DRIVE = 0.045,
	HANG = 0.03,
	-- How long an arm still counts as punching, for the other one to keep pulled back.
	BACK = 0.36,
	-- The coil (studs): at rest, pressed together before it goes, all the way out, and as short as it gets. First person's is
	-- counted at the held size, so it is as many times longer: it reaches whoever is hit, never the air before them.
	COIL_REST = 0.3,
	COIL_LOADED = 0.15,
	COIL_FULL = 3.15,
	COIL_FULL_CLOSE = 10.8,
	-- First person: how much bigger the glove is drawn for each stud of coil, by its held size, so that it has nearly its
	-- true size where it truly is; and the coil, which begins at the small cuff.
	GROWS = 0.1,
	COIL_GROWS = 0.012,
	-- The hardest a glove knocks on its cuff, however far it came from.
	KNOCK = 90,
	COIL_LEAST = 0.13,
	-- Home on a loose spring that knocks against the cuff.
	COIL_RATE = 33,
	COIL_DAMPING = 0.2,
	COIL_BOUNCE = 0.42,
	-- The glove swinging on the end of its coil, sideways and up.
	SWAY_RATE = 31,
	SWAY_DAMPING = 0.2,
	SWAY_TURN = 0.42,
	-- The glove's own length: drawn out in flight, flat on the body, back with a wobble.
	FLYING = 1.13,
	FLAT = 0.62,
	SOFT_RATE = 36,
	SOFT_DAMPING = 0.3,
	-- How far an arm is drawn back in its shoulder for a body that stands right here, before the whole body leans back.
	ARM_GIVES = 1.05,
	PULL_LETS_GO = 20,
	LEAN_RATE = 40,
	-- Standing to walking and back: from what speed, and in how long.
	WALKS_AT = 1.5,
	WALK_SECONDS = 0.22,
	-- The gloves' dip with the steps: the camera's own step (0.4 radians a stud), or it beats against the view.
	STEP = 0.4,
	STEPS_RATE = 10,
	-- The chest and arms turn to who is hit by at most this (radians).
	AIM_TURN = 0.55,
	-- The glove's length and the arm's end to the plate its coil stands on (the model's).
	GLOVE = 2.28,
	PLATE = 0.175,
	-- A body this wide does not give: the coil is crushed on it and throws the arm back.
	HEAVY = 1.8,
	-- How near a body's front is to its middle, as a share of its half width.
	FRONT = 0.55,
	-- Where a punch with nobody there goes (studs ahead).
	NOBODY = 9,
	EYE = 4.5,
	-- First person: how far the hands slip under a punch as the head goes off its line and in behind it (across to the
	-- punching side, up, back; studs), and how quick.
	SLIP = Vector3.new(0.07, 0.05, 0.1),
	SLIP_RATE = 24,
}
glovesMotion.Tune = table.freeze(Tune)

-- First person's arm: its hand (x to its own side, y up, -z ahead), the forearm's way there, the glove turned about it
-- (degrees, + its top to its own side). Third person uses the turn alone.
type TPose = { Fist: Vector3, Way: Vector3, Roll: number }
local function pose(fist: Vector3, way: Vector3, roll: number): TPose
	return table.freeze({ Fist = fist, Way = way.Unit, Roll = roll })
end
local GUARD = pose(V(1.02, -0.93, -1.12), V(-0.2, 0.2, -1), 14)
-- Drawn straight back while the other one is out.
local PULLED = pose(V(1.26, -1.22, -0.8), V(-0.14, 0.24, -1), 24)

-- A punch: where it is loaded, how the arm is as it lands (its way there is to the body, turned by `Bend`: x in from its own
-- side, y up, degrees) and where it carries on to.
type TPunch = {
	Load: TPose,
	Fist: Vector3,
	Roll: number,
	Bend: Vector2,
	Past: Vector2,
	PastFist: Vector3,
	Sway: Vector2,
	Ease: number,
}
local PUNCHES: { [string]: TPunch } = {
	Straight = {
		Load = pose(V(0.98, -0.8, -0.5), V(-0.2, 0.16, -1), 26),
		Fist = V(0.6, -0.84, -1.42),
		Roll = -12,
		Bend = Vector2.new(0, 0),
		Past = Vector2.new(4, -3),
		PastFist = V(-0.04, 0, -0.14),
		Sway = Vector2.new(0.1, 0.28),
		Ease = 1.5,
	},
	-- Round from the side, thumb up, across the front.
	Hook = {
		Load = pose(V(1.62, -0.42, -0.62), V(-0.55, 0.05, -1), 60),
		Fist = V(0.9, -0.62, -1.32),
		Roll = 62,
		Bend = Vector2.new(3, 0),
		Past = Vector2.new(8, 2),
		PastFist = V(-0.36, 0.02, -0.06),
		Sway = Vector2.new(0.16, 0.06),
		Ease = 1.35,
	},
	-- Up from under the ribs, the knees behind it.
	Under = {
		Load = pose(V(0.86, -1.36, -0.72), V(-0.16, 0.5, -1), -50),
		Fist = V(0.5, -1.12, -1.4),
		Roll = -78,
		Bend = Vector2.new(0, 3),
		Past = Vector2.new(5, 26),
		PastFist = V(-0.04, 0.34, -0.06),
		Sway = Vector2.new(0.06, 0.44),
		Ease = 1.35,
	},
}

export type TArm = {
	Side: number,
	Name: string,
	Punch: TPunch?,
	At: number,
	Has: string,
	-- As it was at the press.
	FromWay: Vector3,
	FromFist: Vector3,
	FromRoll: number,
	Way: Vector3,
	WaySpeed: Vector3,
	-- How far it is drawn back for who stands in its way (third person, studs), and its part's frame in the torso.
	Pull: number,
	Frame: CFrame,
	Fist: Vector3,
	FistSpeed: Vector3,
	Roll: number,
	RollSpeed: number,
	Coil: number,
	CoilSpeed: number,
	CoilFrom: number,
	Sway: Vector3,
	SwaySpeed: Vector3,
	Soft: number,
	-- How big its glove is drawn (1 its true size).
	Grow: number,
	SoftSpeed: number,
	-- What it met: nobody, a body that gives, or one that does not.
	Met: string,
	-- The plate the coil stands on and the glove's back, -Z ahead: from the feet in third person, in the view in first.
	Plate: CFrame,
	Glove: CFrame,
	Spring: CFrame,
}

local function newArm(side: number, name: string): TArm
	return {
		Side = side,
		Name = name,
		Punch = nil,
		At = -math.huge,
		Has = "Rested",
		FromWay = GUARD.Way,
		FromFist = GUARD.Fist,
		FromRoll = GUARD.Roll,
		Way = GUARD.Way,
		WaySpeed = Vector3.zero,
		Pull = 0,
		Frame = CFrame.identity,
		Fist = GUARD.Fist,
		FistSpeed = Vector3.zero,
		Roll = GUARD.Roll,
		RollSpeed = 0,
		Coil = Tune.COIL_REST,
		CoilSpeed = 0,
		CoilFrom = Tune.COIL_REST,
		Sway = Vector3.zero,
		SwaySpeed = Vector3.zero,
		Soft = 1,
		Grow = 1,
		SoftSpeed = 0,
		Met = "Nobody",
		Plate = CFrame.identity,
		Glove = CFrame.identity,
		Spring = CFrame.identity,
	}
end

function glovesMotion.New(spec: any): any
	local pieces = {}
	for _, side in { "", "Left_" } do
		for _, name in { "Cuff", "Spring", "Glove" } do
			pieces[side .. name] = { Frame = CFrame.identity, Stretch = Vector3.one }
		end
	end
	return {
		Spec = spec,
		Clock = 0,
		Kind = nil,
		SwingAt = -math.huge,
		Right = newArm(1, "Right"),
		Left = newArm(-1, "Left"),
		Aim = nil,
		AimRadius = nil,
		AimTall = nil,
		Look = 0,
		Walked = 0,
		-- How wide they swing with the steps (stepSwing).
		Steps = 1,
		-- The turn to who is hit, and first person's slip.
		Turn = 0,
		Lean = 0,
		-- How much it is walking (0 to 1).
		WalkLinear = 0,
		Walk = 0,
		TurnSpeed = 0,
		Slip = Vector3.zero,
		SlipSpeed = Vector3.zero,
		Body = glovesBody.New(),
		Now = {
			Hand = V(1.5, 0.5, -1.5),
			Off = V(-1.5, 0.5, -1.5),
			Left = 0,
			Twist = 0,
			Chest = 0,
			Tilt = 0,
			Drop = 0,
			Lunge = 0,
			Stride = 0,
			Sway = 0,
			Legs = { CFrame.identity, CFrame.identity },
			Head = CFrame.identity,
		},
		View = { Elbow = Vector3.zero, ElbowLeft = Vector3.zero, Off = Vector3.zero },
		Pieces = pieces,
	}
end

-- Which arm and which punch a kind of the rule's is ("RightHook").
local function parse(kind: string): (string, string)
	if string.sub(kind, 1, 5) == "Right" then return "Right", string.sub(kind, 6) end
	return "Left", string.sub(kind, 5)
end

function glovesMotion.Swing(state: any, kind: string, _interval: number)
	local side, name = parse(kind)
	local arm: TArm = state[side]
	state.Kind = kind
	state.SwingAt = state.Clock
	arm.Punch = PUNCHES[name] or PUNCHES.Straight
	arm.At = state.Clock
	arm.Has = "Loading"
	arm.FromWay, arm.FromFist, arm.FromRoll = arm.Way, arm.Fist, arm.Roll
	arm.CoilFrom = arm.Coil
	arm.Met = "Nobody"
	glovesBody.Swing(state.Body, kind)
end

function glovesMotion.Struck(_state: any) end

-- The glove in the air on its way out (the effects' lines behind it).
function glovesMotion.IsCutting(state: any): boolean
	local age = state.Clock - state.SwingAt
	return age >= Tune.LOADED and age <= Tune.HIT + Tune.DRIVE
end

-- The arm that punched last.
function glovesMotion.Punching(state: any): TArm
	return if state.Kind and parse(state.Kind) == "Left" then state.Left else state.Right
end

local function mirrored(way: Vector3, side: number): Vector3
	return Vector3.new(way.X * side, way.Y, way.Z)
end

-- `way` turned in from its own side by `turn.X` degrees and up by `turn.Y` (still as if it were the right arm's).
local function turned(way: Vector3, turn: Vector2): Vector3
	local yaw = math.atan2(-way.X, -way.Z) + math.rad(turn.X)
	local pitch = math.asin(math.clamp(way.Y, -1, 1)) + math.rad(turn.Y)
	return Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
end

-- Where the punch is thrown (from the feet), and how far ahead what it lands on begins.
local function aimOf(state: any): (Vector3, number)
	local aim: Vector3? = state.Aim
	if not aim then return Vector3.new(0, 3.3, -Tune.NOBODY), Tune.NOBODY end
	local front = -aim.Z - (state.AimRadius or 1) * Tune.FRONT
	return Vector3.new(aim.X, math.clamp((state.AimTall or 3.1) + 0.2, 2.6, 4.2), aim.Z), front
end

local function thrown(u: number): number
	local left = 1 - u
	return 1 - left * left * left
end

-- One arm's channels for this frame. `wayTo` is where the punch goes, seen from its fist.
local function stepArm(state: any, arm: TArm, other: TArm, wayTo: Vector3, dt: number)
	local clock = state.Clock
	local age = clock - arm.At
	local punch = arm.Punch
	if punch and age < Tune.LOADED then
		local load = punch.Load
		local u = thrown(age / Tune.LOADED)
		arm.Way = arm.FromWay:Lerp(load.Way, u)
		arm.Fist = arm.FromFist:Lerp(load.Fist, u)
		arm.Roll = arm.FromRoll + (load.Roll - arm.FromRoll) * u
		arm.WaySpeed, arm.FistSpeed, arm.RollSpeed = Vector3.zero, Vector3.zero, 0
		return
	end
	if punch and age < Tune.HIT then
		-- Straight from loaded to landed, faster and faster: the chest and the shoulder are already going.
		local load = punch.Load
		local u = ((age - Tune.LOADED) / (Tune.HIT - Tune.LOADED)) ^ punch.Ease
		local was, wasFist = arm.Way, arm.Fist
		arm.Way = load.Way:Lerp(turned(wayTo, punch.Bend), u)
		arm.Fist = load.Fist:Lerp(punch.Fist, u)
		arm.Roll = load.Roll + (punch.Roll - load.Roll) * u
		if dt > 1e-4 then
			-- Half of its speed is left in the body it lands on.
			arm.WaySpeed, arm.FistSpeed = (arm.Way - was) / dt * 0.35, (arm.Fist - wasFist) / dt * 0.35
		end
		return
	end
	-- Carried on past the blow, then straight home, faster than it went: up in the guard, drawn back while the other one is
	-- out.
	local way, fist, roll, rate, damping = GUARD.Way, GUARD.Fist, GUARD.Roll, 26, 0.86
	if punch and age < Tune.HIT + Tune.DRIVE + Tune.HANG then
		way = turned(wayTo, punch.Bend + punch.Past * (if arm.Met == "Heavy" then 0.3 else 1))
		fist, roll, rate = punch.Fist + punch.PastFist, punch.Roll, 34
	elseif clock - other.At < Tune.BACK and other.At > arm.At then
		way, fist, roll, rate = PULLED.Way, PULLED.Fist, PULLED.Roll, 32
	elseif age > 0.6 then
		rate = 14
	end
	arm.Way, arm.WaySpeed = settle(arm.Way, arm.WaySpeed, way, rate, damping, dt)
	arm.Fist, arm.FistSpeed = settle(arm.Fist, arm.FistSpeed, fist, rate, damping, dt)
	arm.Roll, arm.RollSpeed = settle(arm.Roll, arm.RollSpeed, roll, rate * 0.85, damping, dt)
end

-- The coil, the glove's sway on it and its softness. `room` is how much coil there is between the plate and the body's front
-- with a glove of its whole length in it.
-- `reach`: from its plate to the front of who stands there, in the size it is held at.
local function stepCoil(state: any, arm: TArm, isClose: boolean, reach: number, dt: number)
	local age = state.Clock - arm.At
	local punch = arm.Punch
	local full = if isClose then Tune.COIL_FULL_CLOSE else Tune.COIL_FULL
	local grows = if isClose then Tune.GROWS else 0
	-- The coil with a whole glove on its end just touching them.
	local room = (reach - Tune.GLOVE) / (1 + Tune.GLOVE * grows)
	if punch and age < Tune.LOADED then
		arm.Coil = arm.CoilFrom + (Tune.COIL_LOADED - arm.CoilFrom) * thrown(age / Tune.LOADED)
		arm.CoilSpeed = 0
		arm.Soft = 1 + (0.9 - 1) * thrown(age / Tune.LOADED)
		arm.SwaySpeed, arm.Sway = Vector3.zero, arm.Sway * math.exp(-dt * 60)
	elseif punch and age < Tune.HIT then
		local u = (age - Tune.LOADED) / (Tune.HIT - Tune.LOADED)
		local out = math.clamp(room, Tune.COIL_LEAST, full)
		arm.Coil = Tune.COIL_LOADED + (out - Tune.COIL_LOADED) * u ^ 1.6
		-- Drawn out in the air, but never through whoever it is about to meet.
		local fits = (reach - arm.Coil) / (Tune.GLOVE * (1 + grows * arm.Coil))
		arm.Soft = math.min(0.9 + (Tune.FLYING - 0.9) * math.min(u * 2, 1), math.max(fits, Tune.FLAT))
		arm.Has = "Flying"
	else
		if punch and (arm.Has == "Flying" or arm.Has == "Loading") then
			-- It lands, flat at once (a long frame may have skipped its flight).
			arm.Has = "Landed"
			arm.Met = if not state.Aim then "Nobody" elseif (state.AimRadius or 1) >= Tune.HEAVY then "Heavy" else "Body"
			arm.CoilFrom = arm.Coil
			arm.SoftSpeed = 0
			arm.Soft = if arm.Met == "Nobody" then Tune.FLYING else Tune.FLAT
			arm.SwaySpeed = Vector3.new(-punch.Sway.X * arm.Side, punch.Sway.Y, 0) * Tune.SWAY_RATE * 1.5
		end
		if punch and arm.Has == "Landed" then
			local since = age - Tune.HIT
			if arm.Met == "Heavy" then
				-- Crushed against what does not give: it throws the arm back off it.
				local out = math.clamp(room + Tune.GLOVE * (1 - arm.Soft), Tune.COIL_LEAST, full)
				arm.Coil += (out - arm.Coil) * math.min(dt * 60, 1)
			else
				-- Out behind the body as far as the next one leaves room.
				local u = math.min(since / Tune.DRIVE, 1)
				local out = if state.Aim then math.clamp(room, arm.CoilFrom, full) else full
				arm.Coil = math.max(arm.CoilFrom + (out - arm.CoilFrom) * thrown(u), math.min(arm.Coil, out))
			end
			if since >= Tune.DRIVE + (if arm.Met == "Heavy" then 0 else Tune.HANG) then
				arm.Has = "Homing"
				arm.CoilSpeed = 0
			end
		else
			arm.Coil, arm.CoilSpeed =
				settle(arm.Coil, arm.CoilSpeed, Tune.COIL_REST, Tune.COIL_RATE, Tune.COIL_DAMPING, dt)
			if arm.Coil < Tune.COIL_LEAST then
				-- The glove knocks on its cuff: it gives a little, and is thrown off it.
				if arm.CoilSpeed < -12 then
					arm.SoftSpeed -= 7
				end
				arm.Coil, arm.CoilSpeed =
					Tune.COIL_LEAST, math.min(math.abs(arm.CoilSpeed), Tune.KNOCK) * Tune.COIL_BOUNCE
				arm.Has = "Rested"
			end
		end
		arm.Soft, arm.SoftSpeed = settle(arm.Soft, arm.SoftSpeed, 1, Tune.SOFT_RATE, Tune.SOFT_DAMPING, dt)
	end
	arm.Sway, arm.SwaySpeed = settle(arm.Sway, arm.SwaySpeed, Vector3.zero, Tune.SWAY_RATE, Tune.SWAY_DAMPING, dt)
end

-- The plate's frame made into the coil's and the glove's, each `scale` as big. `toward`: where the punch goes; an arm points
-- a little over level, so the further out the coil is the more it bends down onto it.
local function layArm(arm: TArm, scale: number, toward: Vector3?)
	local plate = arm.Plate
	local out = arm.Coil * scale
	arm.Grow = if scale < 1 then scale * (1 + Tune.GROWS * math.max(arm.Coil - Tune.COIL_REST, 0)) else 1
	-- A long coil swings a glove far, a closed one hardly at all.
	local share = math.min(arm.Coil / Tune.COIL_FULL, 1)
	local sway = arm.Sway * (0.12 + 1.35 * share) * scale
	local ahead = plate.LookVector
	if toward then
		ahead = ahead:Lerp((toward - plate.Position).Unit, math.clamp((arm.Coil - Tune.COIL_REST) / 0.8, 0, 1)).Unit
	end
	local at = plate.Position + ahead * out + plate.RightVector * sway.X + plate.UpVector * sway.Y
	local right = Vector3.xAxis - ahead * ahead.X
	local flat = CFrame.fromMatrix(at, right.Unit, (-ahead):Cross(right.Unit), -ahead)
	local turn = Tune.SWAY_TURN * (0.4 + share)
	arm.Glove = flat
		* CFrame.Angles(arm.Sway.Y * turn, -arm.Sway.X * turn, 0)
		* CFrame.Angles(0, 0, -math.rad(arm.Roll) * arm.Side)
	arm.Spring = CFrame.lookAt(plate.Position, at, plate.UpVector)
end

-- The plate on the end of the arm part's `frame`.
local function plateOf(arms: CFrame): CFrame
	local ahead = -arms.UpVector
	return CFrame.fromMatrix(arms.Position + ahead * (1 + Tune.PLATE), arms.RightVector, arms.LookVector, -ahead)
end

local AHEAD = Vector3.new(0, 0, -1)
-- The least a glove and its closed coil take up, flat on a body.
local LEAST = Tune.COIL_LEAST + Tune.GLOVE * Tune.FLAT

-- Third person: the boxer, turned to who is hit, no fist of his going through anybody.
local function stepOnBody(state: any, dt: number, target: Vector3, front: number)
	local body, now = state.Body, state.Now
	local right: TArm, left: TArm = state.Right, state.Left
	glovesBody.Step(body, dt, state.Walk)
	local age = state.Clock - state.SwingAt
	-- Turned so that the fist is on the line to who it is thrown at by the time it lands; carried on from there, then home.
	if age >= Tune.LOADED and age < Tune.HIT then
		local arm = glovesMotion.Punching(state)
		local plate = plateOf(body.Torso * (if arm == right then body.Right else body.Left))
		local tip = plate * Vector3.new(0, 0, -arm.Coil - Tune.GLOVE)
		local aim = math.atan2(-target.X, -target.Z) - math.atan2(-tip.X, -tip.Z)
		local u = (age - Tune.LOADED) / (Tune.HIT - Tune.LOADED)
		state.Turn += (math.clamp(aim, -Tune.AIM_TURN, Tune.AIM_TURN) - state.Turn) * u ^ 1.5
		state.TurnSpeed = 0
	elseif age > Tune.HIT + 0.12 then
		state.Turn, state.TurnSpeed = settle(state.Turn, state.TurnSpeed, 0, 13, 0.9, dt)
	end
	local torso = CFrame.Angles(0, state.Turn, 0) * body.Torso
	local lean = 0
	for index = 1, 2 do
		local arm = if index == 1 then right else left
		arm.Frame = if index == 1 then body.Right else body.Left
		local over = 0
		if state.Aim then
			local plate = plateOf(torso * arm.Frame)
			over = LEAST - (front + plate.Z) / math.max(-plate.LookVector.Z, 0.4)
		end
		-- As far as it must at once, and let go of softly.
		arm.Pull = math.clamp(math.max(over, arm.Pull * math.exp(-Tune.PULL_LETS_GO * dt)), 0, 2.4)
		arm.Frame *= CFrame.new(0, math.min(arm.Pull, Tune.ARM_GIVES), 0)
		lean = math.max(lean, arm.Pull - Tune.ARM_GIVES)
	end
	-- The body itself is never thrown back in one frame by somebody who was not there the frame before.
	state.Lean += (lean - state.Lean) * (1 - math.exp(-Tune.LEAN_RATE * dt))
	torso = CFrame.new(0, 0, state.Lean) * torso
	for index = 1, 2 do
		local arm = if index == 1 then right else left
		stepArm(state, arm, if index == 1 then left else right, AHEAD, dt)
		local plate = plateOf(torso * arm.Frame)
		arm.Plate = plate
		stepCoil(state, arm, false, (front + plate.Z) / math.max(-plate.LookVector.Z, 0.4), dt)
		-- One from below goes on up past who it met.
		local isRising = arm.Punch == PUNCHES.Under and arm.Has ~= "Flying"
		layArm(arm, 1, if isRising then nil else target)
	end
	-- The torso as the pose is told it: the hips it stands on, and its turns in that order.
	local hips = torso * Vector3.new(0, -1, 0)
	local chest, twist, tilt = torso:ToEulerAnglesYXZ()
	now.Twist, now.Chest, now.Tilt = twist, chest, tilt
	now.Sway, now.Drop, now.Lunge = hips.X, 2 - hips.Y, -hips.Z
	now.Hand, now.Off = right.Frame * Vector3.new(0, -0.9, 0), left.Frame * Vector3.new(0, -0.9, 0)
	now.Legs[1], now.Legs[2] = body.Legs[1], body.Legs[2]
	now.Head = body.Head
	state.Torso = torso
end

function glovesMotion.Step(state: any, dt: number, isClose: boolean, speed: number?, _turn: number?, look: number?)
	state.Clock += dt
	state.Look = look or 0
	state.Walked += math.abs(speed or 0) * dt
	-- Eased, both ways: a step begun or ended never changes the stance in a frame.
	local walk = if math.abs(speed or 0) > Tune.WALKS_AT then 1 else 0
	state.Steps += (stepSwing(speed or 0, state.IsCarried) - state.Steps) * (1 - math.exp(-Tune.STEPS_RATE * dt))
	state.WalkLinear += math.clamp(walk - state.WalkLinear, -dt / Tune.WALK_SECONDS, dt / Tune.WALK_SECONDS)
	state.Walk = state.WalkLinear * state.WalkLinear * (3 - 2 * state.WalkLinear)
	local right: TArm, left: TArm = state.Right, state.Left
	local target, front = aimOf(state)
	if not isClose then
		stepOnBody(state, dt, target, front)
		return
	end
	-- First person: the same beats in the view.
	local scale = state.Spec.Hold.Scale
	local view = state.View
	local seen = CFrame.Angles(-state.Look, 0, 0) * (target - Vector3.new(0, Tune.EYE, 0))
	local clock = state.Clock
	-- The head goes off its line and in behind each punch: the hands are seen to slip the other way, down first for one that
	-- comes from below.
	local punching = glovesMotion.Punching(state)
	local age = clock - punching.At
	local slip = Vector3.zero
	if punching.Punch and age < Tune.HIT + 0.1 then
		slip = mirrored(Tune.SLIP, punching.Side)
		if age < Tune.LOADED then
			slip *= -0.6
		end
	end
	state.Slip, state.SlipSpeed = settle(state.Slip, state.SlipSpeed, slip, Tune.SLIP_RATE, 0.75, dt)
	local pace = state.Walk
	for index = 1, 2 do
		local arm = if index == 1 then right else left
		local side = arm.Side
		stepArm(
			state,
			arm,
			if index == 1 then left else right,
			mirrored((seen - mirrored(arm.Fist, side)).Unit, side),
			dt
		)
		-- On its toes: the same beat as the body's, one glove a little behind the other.
		local quiet = math.clamp((clock - arm.At - 0.3) / 0.4, 0, 1)
		local beat = clock * 2 * math.pi / glovesBody.BOUNCE_SECONDS
		local bob = Vector3.new(
			math.sin(beat * 0.5) * 0.02 * (1 - pace),
			math.cos(beat - index * 0.5) * 0.035 * (1 - pace)
				+ math.sin(state.Walked * Tune.STEP + side * 1.4) * 0.05 * pace * state.Steps,
			math.sin(beat * 0.5 + side * 1.2) * 0.03 * (1 - pace)
		) * quiet
		local fist = mirrored(arm.Fist, side) + bob + state.Slip
		local ahead = mirrored(arm.Way, side).Unit
		local across = (Vector3.xAxis - ahead * ahead.X).Unit
		arm.Plate = CFrame.fromMatrix(fist + ahead * Tune.PLATE * scale, across, (-ahead):Cross(across), -ahead)
		if index == 1 then
			view.Elbow, state.FistRight = fist - ahead, fist
		else
			view.ElbowLeft, view.Off = fist - ahead, fist
		end
		local plate = arm.Plate
		local reach = (front + plate.Z) / math.max(-plate.LookVector.Z, 0.4) / scale
		stepCoil(state, arm, true, reach, dt)
		layArm(arm, scale)
	end
end

-- The held frame: the right cuff's plate (torso space; view space in first person). Every piece is placed from it.
function glovesMotion.Held(state: any): CFrame
	return (state.Torso or CFrame.identity):ToObjectSpace(state.Right.Plate)
end

function glovesMotion.HeldFirstPerson(state: any): CFrame
	return state.Right.Plate
end

function glovesMotion.FirstPersonFists(state: any, _apart: number): (Vector3, Vector3)
	return state.FistRight, state.View.Off
end

-- Each arm part's frame in the torso.
function glovesMotion.ArmFrames(state: any): (CFrame, CFrame)
	return state.Right.Frame, state.Left.Frame
end

function glovesMotion.LeftHand(state: any): Vector3
	return state.Now.Off
end

function glovesMotion.ViewNow(state: any): any
	return state.View
end

-- How much longer the coil is than its model, by the glove's size.
local COIL_MODEL = 3

function glovesMotion.Pieces(state: any, isClose: boolean): any
	local scale = if isClose then state.Spec.Hold.Scale else 1
	local held = state.Right.Plate
	local pieces = state.Pieces
	for index = 1, 2 do
		local arm: TArm = if index == 1 then state.Right else state.Left
		local cuff = if index == 1 then pieces.Cuff else pieces.Left_Cuff
		local spring = if index == 1 then pieces.Spring else pieces.Left_Spring
		local glove = if index == 1 then pieces.Glove else pieces.Left_Glove
		local function own(frame: CFrame): CFrame
			local inside = held:ToObjectSpace(frame)
			return CFrame.new(inside.Position / scale) * inside.Rotation
		end
		cuff.Frame = own(arm.Plate)
		spring.Frame = own(arm.Spring)
		local long = (arm.Glove.Position - arm.Plate.Position).Magnitude / scale
		local round = if isClose then 1 + Tune.COIL_GROWS * arm.Coil else 1
		spring.Stretch = Vector3.new(math.max(long, 0.05) / COIL_MODEL, round, round)
		glove.Frame = own(arm.Glove)
		-- What it loses in length it gains round.
		local wide = arm.Soft ^ -0.55
		glove.Stretch = Vector3.new(arm.Soft, wide, wide) * (arm.Grow / scale)
	end
	return pieces
end

return glovesMotion
