-- The Frying Pan: how it is held and swung (meleeMotion plays it). One hand, a forehand and a backhand as with a racket, and
-- both ways the pan's BOTTOM leads: the skull pressed in it is what the monsters meet. Wound back past the edge of the view,
-- the pan lagging behind the fist, slapped flat through the middle, wrapped round past the other edge; there it is rolled
-- over, its bottom to its holder, and that roll is the next one's wind-up. A held trigger is one figure of eight.
-- What it meets STOPS it: the clang. The pan is pressed flat, hangs there in the middle of the view shivering like the plate of a
-- gong, and only then goes on through; a swing at nobody goes clean through (panMotion.Step).
local meleeMotion = require(script.Parent.Parent.meleeMotion)
local V, at = Vector3.new, meleeMotion.At

local HIT = 0.2
local INTERVAL = 0.66
-- The top of the wind-up, and the end of the smack.
local WOUND, SPENT = 0.115, 0.255

-- ================================================================ First person
-- ViewmodelController's THoldShape: the pan stands on the right, its skull to the eye, clear of the crosshair.
local HOLD = table.freeze({
	Scale = 0.44,
	Grip = V(1.12, -1.02, -2),
	Right = V(0.75, -1.6, 0.78),
	Left = V(-1.31, -1.76, 0.4),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.87,
	Stand = 0,
})
local carried = meleeMotion.Carried(HOLD, V(0, -1.6, 0.9))

-- An angle's own turn nearest to `near` (degrees).
local function nearest(angle: number, near: number): number
	return angle - math.round((angle - near) / 360) * 360
end

-- First person's keys from what is SEEN: the forearm's yaw (+ left) and pitch (+ up), how far out the fist is, and which way
-- the pan's end points and its bottom looks in the view (-Z ahead). The forearm's roll, the wrist and the turn in the fist
-- are worked out of them, each its nearest to the key before: between two keys the bottom must turn less than half round.
local lastTwist, lastRoll = 0, 0
local function show(
	t: number,
	chest: number,
	yaw: number,
	pitch: number,
	reach: number,
	tip: Vector3,
	bottom: Vector3,
	shift: Vector3?
): any
	local z = -tip.Unit
	local x = (bottom - z * bottom:Dot(z)).Unit
	local arm = CFrame.fromEulerAnglesYXZ(math.rad(pitch), math.rad(yaw), 0)
	local ownX, ownY, ownZ = arm:VectorToObjectSpace(x), arm:VectorToObjectSpace(z:Cross(x)), arm:VectorToObjectSpace(z)
	local bend = math.deg(math.acos(math.clamp(ownZ.Z, -1, 1)))
	local twist = nearest(math.deg(math.atan2(ownZ.X, -ownZ.Y)), lastTwist)
	local roll = nearest(math.deg(math.atan2(ownX.Z, ownY.Z)), lastRoll)
	lastTwist, lastRoll = twist, roll
	return carried(t, chest, yaw, pitch, reach, twist, bend, { Shift = shift, Roll = roll })
end
local WAY = HOLD.Grip - HOLD.Right
local function ready(t: number): any
	return show(
		t,
		0,
		math.deg(math.atan2(-WAY.X, -WAY.Z)),
		math.deg(math.asin(WAY.Y / WAY.Magnitude)),
		WAY.Magnitude,
		V(0.12, 1, -0.2),
		V(-0.5, 0.1, 0.85)
	)
end
local VIEW_REST = ready(0)

-- The forehand falls a little across the view, the backhand rises.
local FORE_VIEW = {
	show(0.045, -18, -29, 12, 2.65, V(0.35, 1, 0), V(-0.95, 0.1, 0.3)),
	show(WOUND, -28, -39, 20, 2.55, V(0.75, 0.75, 0.3), V(-0.6, 0, -0.8), V(0, 0.2, 0)),
	show(0.165, -13, -20, 13, 2.45, V(0.6, 0.8, 0), V(-0.55, 0, -0.85), V(0, 0.3, -0.1)),
	show(HIT, 1, -2, 8, 2.25, V(0.25, 0.9, -0.35), V(-0.6, -0.05, -0.8), V(0, 0.4, -0.15)),
	show(SPENT, 28, 42, -3, 2.4, V(-0.7, 0.6, -0.4), V(-0.8, -0.2, 0.3), V(0, 0.35, -0.15)),
	show(0.33, 32, 54, -5, 2.4, V(-0.8, 0.6, -0.1), V(-0.5, 0.1, 0.85), V(0, 0.25, -0.1)),
	show(0.41, 30, 52, 0, 2.4, V(-0.5, 0.85, -0.1), V(-0.05, 0.1, 1), V(0, 0.1, 0)),
	show(0.6, 27, 48, 4, 2.45, V(-0.2, 1, -0.1), V(0.3, 0.1, 0.95)),
	ready(1.1),
}
lastTwist, lastRoll = VIEW_REST.Twist, VIEW_REST.Roll
local BACK_VIEW = {
	show(0.045, 28, 49, 4, 2.45, V(-0.35, 1, 0), V(0.8, 0.1, 0.6)),
	show(WOUND, 30, 51, 4, 2.5, V(-0.8, 0.65, 0.3), V(0.7, 0, -0.7), V(0, 0.1, 0)),
	show(0.165, 21, 43, 3, 2.45, V(-0.6, 0.8, 0), V(0.55, 0, -0.85), V(0, 0.3, -0.1)),
	show(HIT, 12, 35, 7, 2.25, V(-0.2, 0.9, -0.35), V(0.6, -0.05, -0.8), V(0, 0.4, -0.15)),
	show(SPENT, -24, -32, 11, 2.45, V(0.7, 0.65, -0.4), V(0.8, -0.2, 0.3), V(0, 0.4, -0.15)),
	show(0.33, -28, -42, 14, 2.5, V(0.75, 0.7, -0.1), V(0.5, 0.1, 0.85), V(0, 0.3, -0.1)),
	show(0.41, -26, -41, 14, 2.55, V(0.45, 0.9, -0.1), V(-0.05, 0.1, 1), V(0, 0.15, 0)),
	show(0.6, -19, -34, 11, 2.65, V(0.2, 1, -0.1), V(-0.4, 0.1, 0.9)),
	ready(1.1),
}

-- ================================================================ The body
-- Keys in the space of the AIM (-Z ahead), carried into the chest's own: `way` where the arm points out of its shoulder,
-- `reach` how far the fist is from it, the pan's end and its bottom.
local SHOULDER, SHOULDER_LEFT = V(1, 0.5, 0), V(-1, 0.5, 0)
local OUT = 1.52
local function body(t: number, twist: number, way: Vector3, tip: Vector3, bottom: Vector3, more: { [string]: any }): any
	local chest = CFrame.Angles(0, twist, 0)
	more.Twist = twist
	if more.Off then more.Off = SHOULDER_LEFT + more.Off.Unit * OUT end
	return meleeMotion.Key(
		t,
		SHOULDER + chest:VectorToObjectSpace(way).Unit * (OUT + (more.Out or 0)),
		chest:VectorToObjectSpace(tip),
		chest:VectorToObjectSpace(bottom),
		more
	)
end
local REST = body(
	0,
	-0.25,
	V(0.2, -0.3, -1),
	V(0.12, 1, -0.25),
	V(-0.5, 0.1, 0.85),
	{ Stride = 0.12, Drop = 0.04, Off = V(-0.25, -1, -0.5) }
)
local FORE = table.freeze({
	Hit = HIT,
	Cut = Vector2.new(0.135, 0.275),
	Kick = V(-2.4, 4.4, 3.6),
	Keys = {
		body(0.03, -0.78, V(0.7, -0.1, -0.8), V(0.4, 1, 0), V(-0.95, 0.1, 0.3), {
			Chest = 0.05,
			Stride = 0.02,
			Drop = 0.08,
			Off = V(-0.1, -0.5, -1),
		}),
		body(0.1, -1, V(1, 0.3, -0.1), V(0.75, 0.75, 0.3), V(-0.6, 0, -0.8), {
			Chest = 0.08,
			Stride = -0.12,
			Drop = 0.12,
			Off = V(0.3, -0.2, -1),
		}),
		body(0.15, -0.6, V(0.8, 0.12, -0.7), V(0.6, 0.75, 0), V(-0.6, 0, -0.8), {
			Chest = 0,
			Stride = 0,
			Lunge = 0.15,
			Drop = 0.14,
			Off = V(0, -0.5, -1),
		}),
		body(HIT, 0.35, V(0.12, -0.08, -1), V(0.4, 0.62, -0.75), V(-0.75, -0.5, -0.6), {
			Chest = -0.12,
			Stride = 0.2,
			Lunge = 0.4,
			Drop = 0.16,
			Off = V(-0.8, -0.7, 0),
		}),
		body(SPENT, 1, V(-0.85, -0.25, -0.6), V(-0.7, 0.35, -0.6), V(-0.9, 0, 0.35), {
			Chest = -0.12,
			Stride = 0.34,
			Lunge = 0.45,
			Drop = 0.16,
			Off = V(-0.7, -0.6, 0.6),
		}),
		body(0.39, 0.95, V(-0.85, 0.15, -0.5), V(-0.4, 0.95, 0), V(-0.1, 0.1, 1), {
			Stride = 0.24,
			Lunge = 0.15,
			Drop = 0.1,
			Off = V(-0.6, -0.8, 0.4),
		}),
		at(REST, 1.05),
	},
	View = table.freeze(FORE_VIEW) :: any,
})
local BACK = table.freeze({
	Hit = HIT,
	Cut = Vector2.new(0.135, 0.275),
	Kick = V(-2.4, -4.4, -3.6),
	Keys = {
		body(0.03, 0.9, V(-0.7, 0.05, -0.8), V(-0.4, 1, 0), V(0.85, 0.1, 0.5), {
			Chest = 0.05,
			Stride = 0.2,
			Drop = 0.08,
			Off = V(-0.6, -0.7, 0.3),
		}),
		body(0.1, 1.05, V(-0.9, -0.15, -0.4), V(-0.75, 0.75, 0.3), V(0.65, 0, -0.75), {
			Chest = 0.08,
			Stride = 0.24,
			Drop = 0.12,
			Off = V(-0.7, -0.6, 0.2),
		}),
		body(0.15, 0.6, V(-0.6, -0.15, -0.8), V(-0.6, 0.75, 0), V(0.6, 0, -0.8), {
			Stride = 0.26,
			Lunge = 0.15,
			Drop = 0.14,
			Off = V(-0.9, -0.5, 0.2),
		}),
		body(HIT, -0.3, V(0.42, -0.08, -1), V(0.1, 0.62, -0.8), V(0.75, -0.5, -0.6), {
			Chest = -0.12,
			Stride = 0.2,
			Lunge = 0.4,
			Drop = 0.16,
			Off = V(-1, -0.4, 0.5),
		}),
		body(SPENT, -0.95, V(0.9, 0.2, -0.4), V(0.7, 0.45, -0.55), V(0.9, 0, 0.35), {
			Chest = -0.1,
			Stride = 0.1,
			Lunge = 0.42,
			Drop = 0.16,
			Off = V(-0.9, -0.5, 0.6),
		}),
		body(0.39, -0.95, V(0.95, 0.2, -0.3), V(0.4, 0.95, 0), V(0.1, 0.1, 1), {
			Stride = 0.06,
			Lunge = 0.14,
			Drop = 0.1,
			Off = V(-0.4, -0.9, -0.2),
		}),
		at(REST, 1.05),
	},
	View = table.freeze(BACK_VIEW) :: any,
})

-- ================================================================ The ring
-- Where the model's own origin is from the palm (place.json's Right on the held axes).
local ORIGIN = CFrame.new(0, -0.449, -1.146)
local RING = table.freeze({
	-- It is pressed flat on what it met and springs back, then shivers about its handle, nods and jumps in the fist, dying away.
	FLAT = 0.42,
	FLAT_RATE = 40,
	FLAT_DIES = 10,
	TURN = math.rad(24),
	NOD = math.rad(7),
	JUMP = 0.16,
	RATE = 82,
	DIES = 5.5,
	SECONDS = 0.7,
	-- Against how many bodies it met: one is this share of the whole.
	ONE = 0.85,
	-- After the view's own hit-stop the arm still hangs on the blow: this share of its speed until HANGS seconds after it, all of it
	-- LETS later. On the frames' clock: about 0.3 s with the pan in the view.
	HANG_PACE = 0.09,
	STOP = 0.1,
	HANGS = 0.24,
	LETS = 0.09,
})
local pan = { Frame = ORIGIN, Stretch = Vector3.one, IsShown = true }
local pieces = { Body = pan }

-- meleeMotion, its clock held back while the pan rings.
local panMotion = setmetatable({}, { __index = meleeMotion }) :: any
function panMotion.Step(state: any, dt: number, isClose: boolean)
	local age = state.RingAge
	local pace = 1
	if age and age >= RING.STOP and age < RING.HANGS + RING.LETS then
		local u = math.clamp((age - RING.HANGS) / RING.LETS, 0, 1)
		pace = RING.HANG_PACE + (1 - RING.HANG_PACE) * u * u
	end
	meleeMotion.Step(state, dt * pace, isClose)
end

return table.freeze({
	HitAfter = function(_kind: string): number
		return HIT
	end,
	KickOf = function(kind: string): Vector3
		return if kind == "Fore" then FORE.Kick else BACK.Kick
	end,
	-- What the rule told: this many bodies met the pan. Its ring is aged by meleeFx on the frames' clock, not the swing's: the
	-- hit-stop holds the arm and the pan goes on shivering against what it met.
	Told = function(state: any, _code: number, value: number)
		state.RingAge = 0
		state.RangBy = math.min(RING.ONE + (1 - RING.ONE) * (value - 1) / 3, 1)
	end,
	Pieces = function(state: any, _isClose: boolean): any
		local age = state.RingAge
		if not age or age > RING.SECONDS then
			pan.Frame, pan.Stretch = ORIGIN, Vector3.one
			return pieces
		end
		local by = state.RangBy
		local ring = math.exp(-RING.DIES * age) * by
		local shiver = math.sin(age * RING.RATE + math.pi / 2)
		pan.Frame = CFrame.new(shiver * RING.JUMP * ring, 0, 0)
			* CFrame.Angles(math.sin(age * RING.RATE * 0.61) * RING.NOD * ring, 0, shiver * RING.TURN * ring)
			* ORIGIN
		pan.Stretch = V(1, 1, 1 - RING.FLAT * math.cos(age * RING.FLAT_RATE) * math.exp(-RING.FLAT_DIES * age) * by)
		return pieces
	end,
	-- The smack breaks what it kills on the spot: its bricks are the shot. What the spray kills falls the way it flew.
	Breaks = function(_kind: string, share: number): boolean
		return share >= 0.99
	end,
	Corpse = function(_kind: string, feet: Vector3, from: Vector3, way: Vector3, random: Random): Vector3
		local out = (feet - from) * V(1, 0, 1)
		out = if out.Magnitude > 0.05 then out.Unit else way
		return out * random:NextNumber(17, 25) + V(0, random:NextNumber(12, 18), 0)
	end,
	Motion = panMotion,
	Hands = 1,
	Seconds = INTERVAL,
	Breath = 0.05,
	BreathRate = 0.45,
	HandRate = 70,
	HandDamping = 0.8,
	TwistRate = 50,
	TwistDamping = 0.8,
	TurnRate = 60,
	Home = { After = 0.12, View = 15, Body = 13 },
	Rest = REST,
	ViewRest = VIEW_REST,
	Order = { "Fore", "Back" },
	Hold = HOLD,
	Swings = { Fore = FORE, Back = BACK },
	Feel = { Stop = 0.1, StopPace = 0.07, Shake = 1.5, Zoom = 4 },
	Sounds = { { Node = "Swing", At = 0.05 } },
})
