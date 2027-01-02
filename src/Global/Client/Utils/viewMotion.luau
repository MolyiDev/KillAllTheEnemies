-- How the first-person gun moves in the hands (ViewmodelController draws it): the raise, the look's sway, the walk (both
-- hands stay on the gun and it stays ready: a run has no pose of its own), jumps, and each shot's kick. Each is a spring or a
-- curve that starts from where the gun is, so one can cut into another and nothing starts over. The rig (gun and shoulders)
-- takes RigMove and RigTurn, the gun in the hands GunMove and GunTurn on top, and a gun aimed down its sights SightTurn, about
-- the sight itself: it may swing and jolt as hard as it likes and its point stays on the middle, where the shot goes. Turns are
-- pitch, yaw and roll in radians, moves are studs at a gun's own reach.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local recoilSpring = require(script.Parent.recoilSpring)
local TData = require(ReplicatedStorage.Types.TData)

local rad = math.rad

-- How one hold moves. Kick is how much of the hold's Back and Climb a shot takes, KickTurn the yaw and roll one shot may
-- throw it by. Weight slows it, its springs running at 1 / Weight of a rifle's, and each step rocks it that much more.
type TFeel = {
	KickBack: number,
	KickClimb: number,
	KickTurn: Vector2,
	-- How it is turned as its raise starts.
	RaiseTurn: Vector3,
	Weight: number,
}

local function turned(pitch: number, yaw: number, roll: number): Vector3
	return Vector3.new(rad(pitch), rad(yaw), rad(roll))
end

-- A tool that poses itself: its own controller has its moves.
local POSED: TFeel = {
	KickBack = 0,
	KickClimb = 0,
	KickTurn = Vector2.zero,
	RaiseTurn = turned(-20, -10, 20),
	Weight = 1.15,
}

local SHOULDERED: TFeel = {
	KickBack = 1.9,
	KickClimb = 1.8,
	KickTurn = Vector2.new(rad(2), rad(4.5)),
	-- Tip up: its tail is behind the eye, and tip down it swings over the view.
	RaiseTurn = turned(24, -14, 26),
	Weight = 1.3,
}

local FEELS: { [TData.TGunHold]: TFeel } = table.freeze({
	Rifle = {
		KickBack = 1.9,
		KickClimb = 1.7,
		KickTurn = Vector2.new(rad(2.4), rad(7.8)),
		RaiseTurn = turned(-30, -16, 38),
		Weight = 1,
	},
	Pistol = {
		KickBack = 3.2,
		KickClimb = 2.2,
		KickTurn = Vector2.new(rad(5), rad(12)),
		RaiseTurn = turned(-60, -20, 40),
		Weight = 0.85,
	},
	Heavy = {
		KickBack = 1.3,
		KickClimb = 1.3,
		KickTurn = Vector2.new(rad(0.7), rad(1)),
		RaiseTurn = turned(-22, -14, 22),
		Weight = 1.45,
	},
	Launcher = SHOULDERED,
	Cannon = SHOULDERED,
	Shark = SHOULDERED,
	Frog = SHOULDERED,
}) :: any

local Tune = table.freeze({
	-- The step: BOB_STRIDE is the camera's own step rate (CameraController's ViewMotion.BobFrequency); at any other
	-- rate the gun beats against the view. The gun trails the body by BOB_LAG and its muzzle the hands by BOB_DRAG.
	BOB_STRIDE = 0.4,
	BOB_FULL_SPEED = 16,
	BOB_RATE = 8,
	BOB_LAG = 0.35,
	BOB_DRAG = 0.6,
	BOB_AIMED = Vector3.new(0.016, 0.014, 0.006),
	BOB_AIMED_TURN = Vector3.new(0.006, 0.008, 0.014),
	-- Two rates that never line up, so the idle hold drifts and never comes round to a start.
	BREATH = Vector3.new(0.004, 0.006, 0),
	BREATH_TURN = Vector3.new(0.004, 0.004, 0.009),
	BREATH_RATE = 1.6,
	BREATH_SIDE_RATIO = 0.63,
	-- The look: each frame's turn kicks the spring, the muzzle trails the view and swings a little past rest. Held by
	-- a curve toward its most, never by a wall it stops at.
	SWAY_IMPULSE = 3.3,
	SWAY_RATE = 11,
	SWAY_DAMPING = 0.52,
	SWAY_TURN_MAX = 0.14,
	SWAY_MOST = Vector2.new(0.26, 0.15),
	SWAY_MOVE = 0.4,
	SWAY_ROLL = 0.8,
	-- Leans off the way it strafes, lower and nearer while it runs. A spring: a start leaves the gun behind and a stop
	-- sends it a little past its place.
	LEAN_RATE = 11,
	LEAN_DAMPING = 0.5,
	LEAN_SIDE = 0.025,
	LEAN_ROLL = 0.07,
	LEAN_BACK = 0.06,
	LEAN_DROP = 0.035,
	-- The landing and the take-off kick one spring; between them the gun floats against the fall.
	LAND_DROP = 0.06,
	LAND_RATE = 12.5,
	LAND_DAMPING = 0.5,
	LAND_FALL_MAX = 60,
	LAND_PITCH = 0.95,
	LAND_ROLL = 0.5,
	JUMP_DROP = 1.2,
	-- Slower than this upward it is a step or a bump under the feet, not a jump.
	JUMP_MIN_SPEED = 20,
	AIR_FLOAT = 0.0018,
	AIR_FLOAT_MAX = 0.06,
	AIR_RATE = 6,
	-- A shot: KICK_AT_ONCE of the push and ROLL_AT_ONCE of the roll are there on the shot's own frame, the rest a spring's.
	-- The climb comes after them, so the gun is thrown rather than slid, and it carries a little past home.
	KICK_AT_ONCE = 0.55,
	KICK_RATE = 27,
	KICK_DAMPING = 0.56,
	CLIMB_RATE = 21,
	CLIMB_DAMPING = 0.5,
	ROLL_RATE = 24,
	ROLL_DAMPING = 0.38,
	ROLL_AT_ONCE = 0.5,
	KICK_LIFT = 0.35,
	KICK_MOST = 1.5,
	-- A held trigger works the gun back and up in the hands, and it wanders there.
	STRAIN_SHOT = 0.13,
	STRAIN_REST = 2.6,
	STRAIN_BACK = 0.03,
	STRAIN_TURN = Vector3.new(0.018, 0.012, 0.022),
	FOCUS_STEADY = 0.5,
	-- What is left of the sway, step and lean about the wrists with the sights up: the shot goes to the middle of the view, and
	-- off it the sights would lie. The rest is about the sight (SightTurn), where it may be big.
	SIGHTS_STEADY = 0.06,
	-- Strafing, the gun leans into the way it goes, past it and back (Rivals: 9.7 degrees held, 13 at the most, there in 0.23
	-- s), its butt a little behind; walking ahead lowers the butt.
	SIGHTS_LEAN = Vector3.new(0.014, 0.02, 0.15),
	SIGHTS_LEAN_RATE = 15.5,
	SIGHTS_LEAN_DAMPING = 0.44,
	-- The look's sway: how much of it swings the butt about the tip, and rolls the gun into the turn.
	SIGHTS_SWAY = 0.13,
	SIGHTS_SWAY_ROLL = 0.42,
	-- The step's own turn (BOB_AIMED_TURN), this many times over.
	SIGHTS_STEP = 1.5,
	-- Radians it is rolled per unit of the aim's own speed, so it comes up to the eye with a turn of the wrist and lands level.
	SIGHTS_DRAW = 0.012,
	-- A shot through the sights: the shares of the push toward the eye, of its lift (the point jumps a hair and is back) and of
	-- the climb.
	SIGHTS_PUSH = 1,
	SIGHTS_LIFT = 0.07,
	SIGHTS_CLIMB = 0.6,
	-- What is left of a shot's kick through a scope: the eye is a quarter of a stud behind it, and a whole one throws it off
	-- the point.
	SCOPE_KICK = 0.3,
	-- The raise: up from low on the right, muzzle down and rolled; the hands get there first and the muzzle swings up
	-- after them, past the target and back.
	RAISE = Vector3.new(0.12, -0.45, 0.08),
	RAISE_RATE = 19,
	RAISE_DAMPING = 0.8,
	RAISE_TURN_RATE = 13,
	RAISE_TURN_DAMPING = 0.55,
	RAISE_SHOT_LEFT = 0.35,
})

type TSpring = { At: Vector3, Speed: Vector3 }

-- What the body and the view did this frame. Turn is the view's yaw and pitch since the last frame, Moved the body's
-- strafe and forward speed as shares of a full walk.
export type TViewFrame = {
	Turn: Vector2,
	Moved: Vector2,
	Speed: number,
	Rise: number,
	IsGrounded: boolean,
	Focus: number,
	-- How far the gun's sights are up to the eye, 0 to 1.
	Sighted: number,
	-- The same for a gun looked through (a scope), 0 for any other.
	Scoped: number,
}

local viewMotion = {}

viewMotion.RigMove = Vector3.zero
viewMotion.RigTurn = Vector3.zero
viewMotion.GunMove = Vector3.zero
viewMotion.GunTurn = Vector3.zero
viewMotion.SightTurn = Vector3.zero

local function spring(): TSpring
	return { At = Vector3.zero, Speed = Vector3.zero }
end

local feel: TFeel = FEELS.Rifle
local back, climb = 0, 0
local sway, land, push, rise, twist = spring(), spring(), spring(), spring(), spring()
local lean, tilt = spring(), spring()
-- Sighted as of the last frame, for the aim's speed; nil for a gun just come to hand, which may do so with the aim held.
local lastSighted: number? = nil
local raiseMove, raiseTurn = spring(), spring()
local stride, bobAmount = 0, 0
local float, fallSpeed = 0, 0
local isAirborne = false
local shots = 0
local strain = 0
local breath = 0

local function settle(moved: TSpring, goal: Vector3, rate: number, damping: number, dt: number)
	moved.At, moved.Speed = recoilSpring.Settle(moved.At, moved.Speed, goal, rate, damping, dt)
end

local PUSH_SPEED = recoilSpring.SpeedFor(Tune.KICK_RATE, Tune.KICK_DAMPING)
local CLIMB_SPEED = recoilSpring.SpeedFor(Tune.CLIMB_RATE, Tune.CLIMB_DAMPING)
local ROLL_SPEED = recoilSpring.SpeedFor(Tune.ROLL_RATE, Tune.ROLL_DAMPING)

local function curbed(value: number, most: number): number
	return most * math.tanh(value / most)
end

-- A gun comes into view: it is raised from below. `kickBack` and `kickClimb` are its hold's Back and Climb.
function viewMotion.Raise(hold: TData.TGunHold, kickBack: number, kickClimb: number, isPlain: boolean)
	feel = FEELS[hold] or POSED
	back, climb = kickBack * feel.KickBack, kickClimb * feel.KickClimb
	for _, moved in { push, rise, twist, raiseMove, raiseTurn } do
		moved.At, moved.Speed = Vector3.zero, Vector3.zero
	end

	strain = 0
	lastSighted = nil
	if not isPlain then return end
	if hold == "Pair" then return end
	raiseMove.At = Tune.RAISE
	raiseTurn.At = feel.RaiseTurn
end

function viewMotion.Shot(scale: number)
	shots += 1
	if feel.KickBack > 0 then strain = math.min(1, strain + Tune.STRAIN_SHOT * scale) end
	local kick = math.min(scale, Tune.KICK_MOST)

	local shove = Vector3.zAxis * (back * kick)
	push.At += shove * Tune.KICK_AT_ONCE
	push.Speed += shove * (PUSH_SPEED * (1 - Tune.KICK_AT_ONCE))
	rise.Speed += Vector3.xAxis * (climb * kick * CLIMB_SPEED)
	local turn = feel.KickTurn
	local thrown = Vector3.new(0, turn.X * recoilSpring.Stray(shots), turn.Y * recoilSpring.Side(shots)) * kick
	twist.At += thrown * Tune.ROLL_AT_ONCE
	twist.Speed += thrown * (ROLL_SPEED * (1 - Tune.ROLL_AT_ONCE))

	raiseMove.At *= Tune.RAISE_SHOT_LEFT
	raiseTurn.At *= Tune.RAISE_SHOT_LEFT
end

local function stepLand(frame: TViewFrame, dt: number)
	if frame.IsGrounded and isAirborne then
		land.Speed -= Vector3.new(0, fallSpeed * Tune.LAND_DROP, 0)
		fallSpeed = 0
	elseif not frame.IsGrounded and not isAirborne and frame.Rise > Tune.JUMP_MIN_SPEED then
		land.Speed -= Vector3.new(0, Tune.JUMP_DROP, 0)
	end

	-- The fall's speed is kept from the air: by the frame the floor is under the feet again it is already zero.
	isAirborne = not frame.IsGrounded
	if isAirborne then fallSpeed = math.clamp(-frame.Rise, fallSpeed, Tune.LAND_FALL_MAX) end
	settle(land, Vector3.zero, Tune.LAND_RATE / feel.Weight, Tune.LAND_DAMPING, dt)
	local wanted = if isAirborne
		then math.clamp(-frame.Rise * Tune.AIR_FLOAT, -Tune.AIR_FLOAT_MAX, Tune.AIR_FLOAT_MAX)
		else 0
	float += (wanted - float) * (1 - math.exp(-Tune.AIR_RATE * dt))
end

function viewMotion.Step(frame: TViewFrame, dt: number)
	local steady = 1 - frame.Focus * (1 - Tune.FOCUS_STEADY)
	local still = 1 - frame.Sighted * (1 - Tune.SIGHTS_STEADY)
	strain *= math.exp(-Tune.STRAIN_REST * dt)
	breath += dt * Tune.BREATH_RATE

	local most = Tune.SWAY_TURN_MAX
	local turn = frame.Turn
	sway.Speed += Vector3.new(math.clamp(-turn.Y, -most, most), math.clamp(-turn.X, -most, most), 0) * Tune.SWAY_IMPULSE
	settle(sway, Vector3.zero, Tune.SWAY_RATE / math.sqrt(feel.Weight), Tune.SWAY_DAMPING, dt)

	local wantedBob = if frame.IsGrounded then math.clamp(frame.Speed / Tune.BOB_FULL_SPEED, 0, 1) else 0
	bobAmount += (wantedBob - bobAmount) * (1 - math.exp(-Tune.BOB_RATE * dt))
	stride += dt * frame.Speed * Tune.BOB_STRIDE
	local moved = Vector3.new(frame.Moved.X, frame.Moved.Y, 0)
	settle(lean, moved, Tune.LEAN_RATE / math.sqrt(feel.Weight), Tune.LEAN_DAMPING, dt)
	settle(tilt, moved, Tune.SIGHTS_LEAN_RATE / math.sqrt(feel.Weight), Tune.SIGHTS_LEAN_DAMPING, dt)
	stepLand(frame, dt)
	settle(push, Vector3.zero, Tune.KICK_RATE, Tune.KICK_DAMPING, dt)
	settle(rise, Vector3.zero, Tune.CLIMB_RATE, Tune.CLIMB_DAMPING, dt)
	settle(twist, Vector3.zero, Tune.ROLL_RATE, Tune.ROLL_DAMPING, dt)
	settle(raiseMove, Vector3.zero, Tune.RAISE_RATE / feel.Weight, Tune.RAISE_DAMPING, dt)
	settle(raiseTurn, Vector3.zero, Tune.RAISE_TURN_RATE / feel.Weight, Tune.RAISE_TURN_DAMPING, dt)

	-- The step: side to side once a stride, down on each foot, the muzzle dragged behind the hands.
	local swayPitch = curbed(sway.At.X, Tune.SWAY_MOST.Y) * steady * still
	local swayYaw = curbed(sway.At.Y, Tune.SWAY_MOST.X) * steady * still
	local phase = stride - Tune.BOB_LAG
	local swing = bobAmount * steady * still * feel.Weight
	local step = Vector3.new(math.sin(phase), math.sin(phase * 2) - 0.25 * math.cos(phase * 4), math.cos(phase * 2))
	local drag = phase - Tune.BOB_DRAG
	local stepTurn = Vector3.new(math.sin(drag * 2), math.sin(drag), math.sin(phase - Tune.BOB_DRAG / 2))
	local idle = (1 - bobAmount) * steady * still
	local drift = math.sin(breath * Tune.BREATH_SIDE_RATIO)
	local heave = (land.At.Y + float) * (0.3 + 0.7 * still)
	local side, ahead = lean.At.X * still, lean.At.Y * still

	viewMotion.RigMove = step * Tune.BOB_AIMED * swing
		+ Vector3.new(drift, math.sin(breath), 0) * Tune.BREATH * idle
		+ Vector3.new(
			swayYaw * Tune.SWAY_MOVE - side * Tune.LEAN_SIDE,
			swayPitch * Tune.SWAY_MOVE - ahead * ahead * Tune.LEAN_DROP + heave,
			ahead * Tune.LEAN_BACK
		)
	viewMotion.RigTurn = stepTurn * Tune.BOB_AIMED_TURN * swing
		+ Vector3.new(math.sin(breath - 0.7), 0, drift) * Tune.BREATH_TURN * idle
		+ Vector3.new(
			swayPitch + heave * Tune.LAND_PITCH,
			swayYaw,
			side * Tune.LEAN_ROLL - swayYaw * Tune.SWAY_ROLL + land.At.Y * Tune.LAND_ROLL * still
		)

	local up = frame.Sighted
	local jolt = 1 - frame.Scoped * (1 - Tune.SCOPE_KICK)
	local kept = steady * jolt
	local shove = push.At.Z * (kept + (Tune.SIGHTS_PUSH - kept) * up * (1 - frame.Scoped))
	local lift = Tune.KICK_LIFT + (Tune.SIGHTS_LIFT - Tune.KICK_LIFT) * up
	local wander = Vector3.new(1, math.sin(breath * 2.1), math.sin(breath * 1.37)) * Tune.STRAIN_TURN
	viewMotion.GunMove = raiseMove.At + Vector3.new(0, shove * lift, shove + strain * Tune.STRAIN_BACK)
	viewMotion.GunTurn = raiseTurn.At + (rise.At + twist.At + wander * strain) * (kept * (1 - up))

	local draw = if lastSighted and dt > 0 then (up - lastSighted) / dt else 0
	lastSighted = up
	if up == 0 then
		viewMotion.SightTurn = Vector3.zero
		return
	end
	local sweep = curbed(sway.At.Y, Tune.SWAY_MOST.X)
	viewMotion.SightTurn = (
		Vector3.new(tilt.At.Y, -tilt.At.X, -tilt.At.X) * Tune.SIGHTS_LEAN
		+ Vector3.new(curbed(sway.At.X, Tune.SWAY_MOST.Y), sweep, 0) * Tune.SIGHTS_SWAY
		+ stepTurn * Tune.BOB_AIMED_TURN * (bobAmount * Tune.SIGHTS_STEP)
		+ Vector3.new(rise.At.X * Tune.SIGHTS_CLIMB, twist.At.Y, twist.At.Z) * jolt
		- Vector3.new(0, 0, sweep * Tune.SIGHTS_SWAY_ROLL + draw * Tune.SIGHTS_DRAW)
	) * up
end

return viewMotion
