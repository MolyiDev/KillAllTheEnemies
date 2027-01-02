-- The Spear's hold and its two stabs (meleeMotion plays them). A NEEDLE: the shaft is drawn back past the right
-- hip, the left fist sliding up it as a guide, the whole body steps in behind it, the point goes out dead straight, stops
-- hard with a shiver and is snapped back by its own shorter way. High (from over the shoulder, down a little) and Low
-- (from the hip, up a little) take turns, so a held trigger is a loop, not a piston.
--
-- THE HANDS: the right fist is the REAR one, on the shaft just behind its grip, and drives; the left is AHEAD of it and
-- lets the shaft run through (Left under -HandsApart puts it there). With the right one ahead two rigid arms hold a level
-- shaft only along the player's far left side, out of the third-person camera's sight and across from where first person
-- has it; this way both views have it on the right.
--
-- The body's keys are written in the world (feet at the origin, -Z ahead) and turned into the torso's space here, so a
-- stab stays on its line while the body turns under it. First person's are written by where the point is on the screen, and
-- show the same two stabs: carried on the right with the blade up beside the crosshair, then up into the middle from the hip,
-- then level into it from over the shoulder. What is seen moving is the two ARMS, 3 studs out into the picture.
local motion = require(script.Parent.Parent.meleeMotion)
local V, at = Vector3.new, motion.At
local Ease = motion.Ease

-- Studs from the grip's middle: the point, the two fists' rest distance, and how far behind the grip the right fist is.
local TIP, HANDS, REAR = 5.4, 1.62, 0.2

-- Seconds after the press. The draw is back by DRAWN, and the arms go; the point lands at HIT. The way home is one road to the
-- carry (`Home` below: springs, the hands first and the point after them): each track heads for its HOME key, then the rest at
-- its STILL, arrives at neither, and a held trigger's next draw takes it up on the way. Move one and look again at
-- "THE WAY HOME FLOWS" (Assets/effects/melee/Spear/variants/check.sh Game).
local DRAWN, HIT = 0.095, 0.2
local BODY_HOME, BODY_STILL = 0.56, 0.88
local VIEW_HOME, VIEW_STILL = 0.58, 0.89

type TBody = {
	-- The right fist over the feet before the lunge and the drop carry it; the shaft's pitch and yaw (degrees, + up, + left);
	-- the left fist's distance ahead of the right; how far the blade is rolled off flat (degrees).
	Rear: Vector3,
	Pitch: number,
	Yaw: number,
	Apart: number,
	Roll: number?,
	Twist: number,
	Chest: number?,
	Tilt: number?,
	-- How far the body has stepped in (studs; under 0, sunk back). The back foot stays where it stands, so the legs' split
	-- and how low they let the body down follow from it.
	Lunge: number?,
	Drop: number?,
}
-- Where the back (right) foot stands behind the hips at rest.
local FOOT = 0.4

local function body(when: number, pose: TBody): any
	local twist, chest, tilt = pose.Twist, pose.Chest or 0, pose.Tilt or 0
	local torso = CFrame.new(0, 2, 0)
		* CFrame.Angles(0, twist, 0)
		* CFrame.Angles(chest, 0, 0)
		* CFrame.Angles(0, 0, tilt)
		* CFrame.new(0, 1, 0)
	local shaft = CFrame.fromEulerAnglesYXZ(math.rad(pose.Pitch), math.rad(pose.Yaw), 0)
		* CFrame.Angles(0, 0, math.rad(90 + (pose.Roll or 0)))
	local lunge = pose.Lunge or 0
	local split = math.asin(math.clamp((FOOT + lunge) / 2, 0, 0.8))
	return motion.Key(
		when,
		torso:PointToObjectSpace(pose.Rear),
		torso:VectorToObjectSpace(shaft.LookVector),
		torso:VectorToObjectSpace(shaft.RightVector),
		{
			Slide = -REAR,
			Left = REAR - pose.Apart - HANDS,
			Twist = twist,
			Chest = chest,
			Tilt = tilt,
			Drop = 2 * (1 - math.cos(split)) + (pose.Drop or 0),
			Lunge = lunge,
			Stride = -split,
		}
	)
end

local function with(pose: TBody, change: { [string]: any }): TBody
	local copy = table.clone(pose) :: any
	for name, value in change do
		copy[name] = value
	end
	return copy
end

-- Carried ready: the point up over the bodies and a little across, both fists low on the right.
local REST = body(0, { Rear = V(1.0, 2.34, -0.2), Pitch = 40, Yaw = 3, Apart = 1.25, Roll = 25, Twist = -0.85 })
local BACK = { Lunge = -0.22, Drop = 0.12 }
local OUT = { Lunge = 0.95 }
-- After the blow: a shiver that dies (seconds, degrees across and up) while the arms still lean on it, a hair further (studs).
local SHIVER =
	{ { 0.022, 0.6, 1.5, 0.07 }, { 0.05, -0.45, -1.15, 0.12 }, { 0.078, 0.25, 0.6, 0.15 }, { 0.12, 0, -0.2, 0.16 } }

-- `pose` a share of the way to `other`, every field.
local function between(pose: TBody, other: TBody, share: number): TBody
	local mixed = {} :: any
	for name, value in with({ Roll = 0, Chest = 0, Tilt = 0, Drop = 0, Lunge = 0 } :: any, pose :: any) :: any do
		local to = (other :: any)[name] or 0
		mixed[name] = if typeof(value) == "Vector3" then value:Lerp(to, share) else value + (to - value) * share
	end
	return mixed
end

-- `via` keys the draw passes, `home` the way back's; `bow` how far the fist is off its line as it goes by the shoulder (a rigid
-- arm cannot fold to let it nearer).
local function bodyStab(via: { any }, drawn: TBody, out: TBody, bow: Vector3, home: TBody): { any }
	local keys = table.clone(via)
	keys[#keys + 1] = body(DRAWN, drawn)
	-- On its own line in the world while the body turns under it; the springs bring it a beat after its key.
	local early, late = between(drawn, out, 0.15), between(drawn, out, 0.58)
	early.Rear += bow * 0.6
	late.Rear += bow
	keys[#keys + 1] = body(DRAWN + 0.045, early)
	keys[#keys + 1] = body(HIT - 0.036, late)
	keys[#keys + 1] = body(HIT - 0.006, out)
	for _, step in SHIVER do
		keys[#keys + 1] = body(
			HIT + step[1],
			with(
				out,
				{ Pitch = out.Pitch + step[3] * 1.6, Yaw = out.Yaw + step[2] * 1.6, Lunge = (out.Lunge or 0) + 0.08 }
			)
		)
	end
	keys[#keys + 1] = body(BODY_HOME, home)
	keys[#keys + 1] = at(REST, BODY_STILL)
	return keys
end

-- First person: the two arms push it, the bare shaft and the whole blade ahead of them. Where the two forearms come from (view
-- space): carried and drawn back at the hip; at the hip's full stretch, the right one falling away under the shaft (in line
-- with it, the shaft's butt came out through the arm); over the shoulder; and on the way up there.
type TArms = { Right: Vector3, Left: Vector3 }
local HIP: TArms = { Right = V(0.95, -1.5, 0.3), Left = V(-0.3, -1.7, 0) }
local HIP_OUT: TArms = { Right = V(1.15, -2.3, -0.4), Left = HIP.Left }
local SHOULDER: TArms = { Right = V(1.5, -0.55, 0.3), Left = V(0.5, -1.5, -0.1) }
local LIFTING: TArms = { Right = V(1.25, -1, 0.3), Left = V(0.1, -1.6, -0.05) }

-- A pose by where its point is on the screen (X and Y shares of half the view, 0, 0 the crosshair): `Palm` the right (rear)
-- fist in view space, `Gap` how far ahead of it the front one is (studs), `Roll` the blade's off flat (degrees).
type TAim = { Palm: Vector3, X: number, Y: number, Roll: number, Gap: number, Arms: TArms }
local CARRIED: TAim = { Palm = V(0.68, -0.86, -0.85), X = 0.32, Y = 0.16, Roll = 20, Gap = 0.95, Arms = HIP }

-- ViewmodelController's THoldShape: the size and the arms the rifles'.
local HOLD = table.freeze({
	Scale = 0.42,
	Grip = CARRIED.Palm,
	Right = HIP.Right,
	Left = HIP.Left,
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.92,
	Stand = 0,
})
-- How far behind the grip the rear fist holds it, how far the point is from that fist, and how far the eye goes ahead with a
-- stab (studs); half the view's height a stud off.
local CHOKE, PUSH = 0.4, 0.65
local REACH = TIP * HOLD.Scale + CHOKE
local HALF_VIEW = math.tan(math.rad(35))

-- `push` how far the eye has gone ahead (studs), `wag` degrees off the aim.
local function aimed(when: number, aim: TAim, push: number, ease: (number) -> number, wag: Vector2?): any
	local palm = aim.Palm
	-- The point is where the line of sight through its place on the screen is REACH from the fist.
	local sight = V(aim.X * HALF_VIEW * 16 / 9, aim.Y * HALF_VIEW, -1).Unit
	local beside = sight:Dot(palm)
	local look = (sight * (beside + math.sqrt(beside * beside - palm:Dot(palm) + REACH * REACH)) - palm).Unit
	local off = wag or Vector2.zero
	return motion.View(
		when,
		palm,
		math.deg(math.atan2(-look.X, -look.Z)) + off.X,
		math.deg(math.asin(look.Y)) + off.Y,
		90 + aim.Roll,
		ease,
		{
			Choke = CHOKE,
			Left = -HANDS * HOLD.Scale - aim.Gap,
			Push = push,
			Elbow = aim.Arms.Right,
			ElbowLeft = aim.Arms.Left,
		}
	)
end
local VIEW_REST = aimed(0, CARRIED, 0, Ease.Smooth)

-- Speeding up all the way to the blow. The point runs away from the eye, so a square on the screen is a steady speed.
local function thrust(u: number): number
	return u ^ 1.9
end

-- Drawn back, both arms shot out, held run through while it shivers, then home by `back`.
local function viewStab(drawn: TAim, out: TAim, back: TAim): { any }
	local keys = { aimed(DRAWN, drawn, 0, Ease.Smooth), aimed(HIT, out, PUSH, thrust) }
	for index = 1, #SHIVER - 1 do
		local step = SHIVER[index]
		local further = table.clone(out)
		further.Palm += V(0, 0, -step[4])
		keys[#keys + 1] = aimed(HIT + step[1], further, PUSH, Ease.Smooth, Vector2.new(step[2], step[3]))
	end
	keys[#keys + 1] = aimed(VIEW_HOME, back, 0, Ease.Smooth)
	keys[#keys + 1] = at(VIEW_REST, VIEW_STILL)
	return keys
end

local LOW_OUT = with({ Rear = V(1.36, 2.8, -1.35), Pitch = 5, Yaw = 6, Apart = 1, Twist = -0.9, Chest = -0.2 }, OUT)
local HIGH_OUT = with({ Rear = V(1.5, 3.65, -1.2), Pitch = -4, Yaw = 6, Apart = 1, Twist = -0.9, Chest = -0.2 }, OUT)

return table.freeze({
	Hands = 2,
	Beside = { Right = V(0.16, -0.17, 0), Left = V(-0.06, -0.19, 0) },
	Seconds = 0.6,
	Breath = 0.045,
	BreathRate = 0.45,
	HandRate = 70,
	HandDamping = 0.78,
	TwistRate = 62,
	TwistDamping = 0.8,
	TurnRate = 42,
	Home = { After = 0.09, View = 13.8, Body = 13 },
	Rest = REST,
	ViewRest = VIEW_REST,
	Order = { "Low", "High" },
	Hold = HOLD,
	Swings = {
		Low = {
			Hit = HIT,
			Cut = Vector2.new(DRAWN + 0.02, HIT + 0.01),
			Kick = V(1.8, 0.5, -0.5),
			Keys = bodyStab(
				{},
				with({
					Rear = V(0.96, 2.35, 2.2),
					Pitch = 6,
					Yaw = 5,
					Apart = 2.1,
					Roll = 40,
					Twist = -1.25,
					Chest = 0.06,
				}, BACK),
				LOW_OUT,
				V(0.16, -0.24, 0),
				{ Rear = V(1.15, 2.3, 0.9), Pitch = 13, Yaw = 4, Apart = 1.8, Twist = -1.15, Drop = 0.06 }
			),
			-- Drawn back out of the corner at the hip, up into the crosshair, and home by way of the shoulder's side.
			View = viewStab(
				{ Palm = V(0.95, -1, 0.1), X = 0.22, Y = -0.3, Roll = 30, Gap = 1.1, Arms = HIP },
				{ Palm = V(0.6, -0.8, -2.35), X = 0, Y = 0, Roll = 10, Gap = 0.95, Arms = HIP_OUT },
				{ Palm = V(0.8, -0.3, -0.95), X = 0.32, Y = 0.22, Roll = -10, Gap = 1.05, Arms = LIFTING }
			),
		},
		High = {
			Hit = HIT,
			Cut = Vector2.new(DRAWN + 0.02, HIT + 0.01),
			Kick = V(-1.8, 0.5, 0.5),
			Keys = bodyStab(
				{
					body(
						0.05,
						with(
							{ Rear = V(1.45, 2.6, 2.3), Pitch = 5, Yaw = 5, Apart = 2.1, Roll = -25, Twist = -1.2 },
							BACK
						)
					),
				},
				with({
					Rear = V(1.45, 3.7, 2.2),
					Pitch = -7,
					Yaw = 6,
					Apart = 2.1,
					Roll = -35,
					Twist = -1.25,
					Chest = 0.08,
				}, BACK),
				HIGH_OUT,
				V(0.34, -0.05, 0),
				{ Rear = V(1.3, 2, 0.8), Pitch = 14, Yaw = 4, Apart = 1.8, Roll = 20, Twist = -1.15, Drop = 0.06 }
			),
			-- Up beside the head, level into the crosshair from the right edge, and home down by the hip.
			View = viewStab(
				{ Palm = V(1.05, 0.16, -0.1), X = 0.2, Y = 0.3, Roll = -45, Gap = 1.1, Arms = SHOULDER },
				{ Palm = V(0.66, 0.04, -2.35), X = 0, Y = 0, Roll = -30, Gap = 0.95, Arms = SHOULDER },
				{ Palm = V(0.72, -0.88, -0.75), X = 0.34, Y = 0.1, Roll = 25, Gap = 0.95, Arms = HIP }
			),
		},
	},
	Feel = { Stop = 0.045, StopPace = 0.12, Shake = 0.55, Zoom = 3 },
	Sounds = { { Node = "Draw", At = 0 }, { Node = "Thrust", At = 0.085 } },
})
