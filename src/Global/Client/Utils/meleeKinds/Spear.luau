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
-- stab stays on its line while the body turns under it. First person's are written by where the point is on the screen: it
-- stays on the crosshair, and what is seen moving is the two ARMS, back beside the eye and then 2.2 studs out into the
-- picture, both forearms after them (round 1's fists were never in the view: a stick that slid by itself).
local motion = require(script.Parent.Parent.meleeMotion)
local V, at = Vector3.new, motion.At
local Ease = motion.Ease

-- Studs from the grip's middle: the point, the two fists' rest distance, and how far behind the grip the right fist is.
local TIP, HANDS, REAR = 5.4, 1.62, 0.2
local STAB_SECONDS = 0.2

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

-- First person: the two arms push it, the fists low on the shaft and a fixed distance apart, so the bare shaft and the whole
-- blade are ahead of them. `palm` the right (rear) fist in view space; each forearm lies its own way from its fist; `push` how far the eye itself has gone ahead (studs).
local UP = math.tan(math.rad(35))
-- How far behind the grip the rear fist holds it there, and how far ahead of the rear one the front fist is.
local CHOKE, GAP = 0.5, 1.1

-- ViewmodelController's THoldShape: the shoulders beside and behind the eye, where the user put the Spatula's right and the
-- Rocket Launcher's left; the size and the arms the rifles'.
local HOLD = table.freeze({
	Scale = 0.42,
	Grip = V(0.11, -0.68, -0.95),
	Right = V(0.75, -1.5, 0.5),
	Left = V(-0.42, -1.7, 0.1),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.92,
	Stand = 0,
})
-- By where the shaft points: degrees, + left and + up.
local function hold(
	when: number,
	palm: Vector3,
	yaw: number,
	pitch: number,
	roll: number,
	push: number,
	ease: (number) -> number
): any
	return motion.View(when, palm, yaw, pitch, 90 + roll, ease, {
		Choke = CHOKE,
		Left = -HANDS * HOLD.Scale - GAP,
		Push = push,
	})
end
-- By where its point is on the screen: shares of half the view, 0, 0 the crosshair (`wag` degrees off that).
local function aimed(
	when: number,
	palm: Vector3,
	x: number,
	y: number,
	roll: number,
	push: number,
	ease: (number) -> number,
	wag: Vector2?
): any
	local way = V(x * UP * 16 / 9, y * UP, -1)
	local near, far = 0.5, 30
	for _ = 1, 40 do
		local middle = (near + far) / 2
		if
			(way * middle - palm).Magnitude < TIP * HOLD.Scale + CHOKE
			and way.Unit:Dot(way * middle - palm) < TIP * HOLD.Scale + CHOKE
		then
			near = middle
		else
			far = middle
		end
	end
	local look = (way * near - palm).Unit
	local yaw, pitch = math.deg(math.atan2(-look.X, -look.Z)), math.deg(math.asin(look.Y))
	return hold(when, palm, yaw + (if wag then wag.X else 0), pitch + (if wag then wag.Y else 0), roll, push, ease)
end

local VIEW_REST = aimed(0, HOLD.Grip, 0, -0.13, 0, 0, Ease.Thrown)
local function with(pose: TBody, change: { [string]: any }): TBody
	local copy = table.clone(pose) :: any
	for name, value in change do
		copy[name] = value
	end
	return copy
end

-- Speeding up all the way to the blow. The point runs away from the eye, so a square on the screen is a steady speed.
local function thrust(u: number): number
	return u ^ 1.9
end

local READY: TBody = { Rear = V(1.0, 2.34, -0.2), Pitch = 40, Yaw = 3, Apart = 1.25, Roll = 25, Twist = -0.85 }
local REST = body(0, READY)
-- Carried ready: the point up over the bodies and a little across, both fists low on the right.

local BACK = { Lunge = -0.22, Drop = 0.12 }
local OUT = { Lunge = 0.95 }
local HIT = STAB_SECONDS
-- The draw is back by here, and the arms go.
local DRAWN = 0.095
-- The way home is one road to the carry (`Home` below: springs, the hands first and the point after them); a held trigger's
-- next draw takes it up on the way.
local STILL = 0.89
local BODY_HOME, BODY_STILL = 0.56, 0.88

-- Where the hands and the point head on that road: up over the bodies as it comes out, then in and across. Neither is arrived
-- at (the springs cut the corner), and both keep it moving into the next draw: found by a search, move one and look again
-- at check.sh's "THE WAY HOME FLOWS".
-- After the blow: a shiver that dies (degrees, across and up) while the arms still lean on it, a hair further (studs).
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

type TOut = { Palm: Vector3, X: number, Y: number, Roll: number }
-- How far the eye goes ahead with the arms (studs).
local PUSH = 0.65
-- Levelled at the crosshair and drawn back, both arms shot out, held run through while it shivers, then home.
local function viewStab(drawn: any, out: TOut, back: any): { any }
	local keys = { drawn, aimed(HIT, out.Palm, out.X, out.Y, out.Roll, PUSH, thrust) }
	for index = 1, #SHIVER - 1 do
		local step = SHIVER[index]
		keys[#keys + 1] = aimed(
			HIT + step[1],
			out.Palm + V(0, 0, -step[4]),
			out.X,
			out.Y,
			out.Roll,
			PUSH,
			Ease.Smooth,
			Vector2.new(step[2], step[3])
		)
	end
	-- Held out there a moment, still sinking, before the arms take it back.
	keys[#keys + 1] =
		aimed(HIT + 0.2, out.Palm + V(0, -0.03, 0.12), out.X, out.Y - 0.02, out.Roll, PUSH * 0.8, Ease.Smooth)
	keys[#keys + 1] = back
	keys[#keys + 1] = at(VIEW_REST, STILL, Ease.Smooth)
	return keys
end

local LOW_OUT = with({ Rear = V(1.36, 2.8, -1.35), Pitch = 5, Yaw = 6, Apart = 1, Twist = -0.9, Chest = -0.2 }, OUT)
local HIGH_OUT = with({ Rear = V(1.5, 3.65, -1.2), Pitch = -4, Yaw = 6, Apart = 1, Twist = -0.9, Chest = -0.2 }, OUT)
local COILED = { Twist = -1.15, Drop = 0.06 }

return table.freeze({
	Hands = 2,
	Beside = { Right = V(0.2, -0.06, 0), Left = V(-0.08, -0.18, 0) },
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
			Kick = V(1.5, 0.7, -0.6),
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
				with({ Rear = V(1.15, 2.3, 0.9), Pitch = 13, Yaw = 4, Apart = 1.8, Roll = 0 }, COILED)
			),
			-- From the right: drawn back beside the hip, the shaft leaning in from there, and out along the crosshair.
			View = viewStab(aimed(DRAWN, V(0.44, -0.66, -0.26), 0.06, -0.22, 15, 0, Ease.Smooth), {
				Palm = V(0.36, -0.86, -2.1),
				X = 0,
				Y = -0.02,
				Roll = 6,
			}, aimed(0.6, V(-0.1, -0.63, -0.68), -0.03, -0.17, -5, 0, Ease.Smooth)),
		},
		High = {
			Hit = HIT,
			Cut = Vector2.new(DRAWN + 0.02, HIT + 0.01),
			Kick = V(-1.5, 0.7, 0.6),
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
				with({ Rear = V(1.3, 2, 0.8), Pitch = 14, Yaw = 4, Apart = 1.8, Roll = 20 }, COILED)
			),
			-- From the left: across the body, the right forearm over the middle.
			View = viewStab(aimed(DRAWN, V(-0.32, -0.66, -0.26), -0.06, -0.22, -15, 0, Ease.Smooth), {
				Palm = V(-0.26, -0.86, -2.1),
				X = 0,
				Y = -0.02,
				Roll = -8,
			}, aimed(0.6, V(0.26, -0.63, -0.68), 0.03, -0.17, 5, 0, Ease.Smooth)),
		},
	},
	Feel = { Stop = 0.045, StopPace = 0.12, Shake = 0.55, Zoom = 3 },
	Sounds = { { Node = "Draw", At = 0 }, { Node = "Thrust", At = 0.085 } },
})
