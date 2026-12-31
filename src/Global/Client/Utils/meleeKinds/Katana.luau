-- The Katana's hold and cuts (meleeMotion's TSpec): held as the Knight Sword is, and swung as it is, by the chest and the arms.
-- Five cuts, each at its own angle and each from where the last one left the blade, so a held trigger never brings it
-- home; the sixth is a draw: to the hip in one move, a beat out of the view, and across all of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local katanaMotion = require(script.Parent.Parent.katanaMotion)
local motion = require(script.Parent.Parent.meleeMotion)
local Rule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.Katana)
local V, key, at = Vector3.new, motion.Key, motion.At

local HIT, FLASH = Rule.Tune.HIT, Rule.Tune.FLASH_HIT
local INTERVAL = 0.4

-- ================================================================ First person

-- The Knight Sword's own hold, number for number (meleeKinds/KnightSword): the same place at the right of the view, the same two arms
-- and fists. `Scale` makes the blade as long on the screen as the sword's, `Arm` keeps the arms as thick.
local CHOKE, LEFT_FIST = 0, 0.13
local HOLD = table.freeze({
	Scale = 0.4604,
	Grip = V(0.763, -0.736, -1.246),
	Right = V(0.36, -0.62, -0.1),
	Left = V(-0.4, -0.62, -0.25),
	LeftRoll = 0,
	Fist = 0.3,
	Arm = 0.669,
	Stand = 0,
})
-- From the right palm to the left one on the model (studs, drawn), which LEFT_FIST is counted from.
local APART = 0.819 * HOLD.Scale
local carried = motion.Carried(HOLD, V(0, -0.62, 0.35))
local WAY = HOLD.Grip - HOLD.Right
local REST_YAW, REST_PITCH, REST_REACH =
	math.deg(math.atan2(-WAY.X, -WAY.Z)), math.deg(math.asin(WAY.Y / WAY.Magnitude)), WAY.Magnitude
-- `twist` rolls the forearm (+ its top to the left), so the wrist's `bend` lays the blade to that side: over 0 it trails the cut,
-- under 0 its point is ahead of it. `roll` turns the grip in the fist.
local function show(
	t: number,
	chest: number,
	yaw: number,
	pitch: number,
	reach: number,
	twist: number,
	bend: number,
	roll: number?,
	shift: Vector3?
): any
	return carried(
		t,
		chest,
		yaw,
		pitch,
		reach,
		twist,
		bend,
		{ Choke = CHOKE, Left = LEFT_FIST - APART, Roll = roll or 0, Shift = shift }
	)
end
-- Not the sword's: the blade leans in, its point toward the middle of the view; and the arms rest lower, as the guard stands
-- further over the fists (Grip) and the left arm's cut end came into the view.
local LEAN, LOWER = 9, V(0, -0.06, 0)
local function ready(t: number): any
	return show(t, 0, REST_YAW, REST_PITCH, REST_REACH, LEAN, 88 - REST_PITCH, REST_YAW, LOWER)
end
local VIEW_REST = ready(0)

-- One cut on the sword's own way (its LEFT_VIEW and RIGHT_VIEW): out of the view on one side, across all of it at arm's length, past the
-- other edge, where it hangs till the next comes from there. Quicker, and each at an angle of its own: `From`, `To` the
-- forearm's pitch at its two ends, `Twist` which way the blade is laid over.
type TCross = { Side: number, From: number, To: number, Twist: number, Lead: number, Trail: number? }
local function cross(cut: TCross): { any }
	local s, from, to, twist = cut.Side, cut.From, cut.To, cut.Twist
	-- How far the point has got ahead of the fists by the blow (a rising cut's would be hidden behind the arms).
	local lead = cut.Lead
	-- How far it trails once past, so that the grip's end lies on the arm's far side.
	local trail = cut.Trail or 0
	local out, past = if s > 0 then -50 else 58, if s > 0 then 56 else -42
	return katanaMotion.Wind({
		show(0.03, -s * 14, out * 0.72, 4 + from * 0.5, 1.26, twist * 0.4, 74, REST_YAW * 0.5),
		show(0.07, -s * 27, out, from, 1.4, twist * 0.85, 42 - lead * 0.3),
		show(HIT + 0.01, s * 3, 6, 10, 1.68, twist, 28 - lead),
		show(HIT + 0.048, s * 24, past, to, 1.64, twist, 4 - lead * 0.8 + trail),
		show(HIT + 0.12, s * 30, past * 1.24, to * 0.75, 1.58, twist, -8 - lead * 0.4 + trail),
		show(0.36, s * 29, past * 1.24, to * 0.4 + 3, 1.54, twist * 0.8, 4 + trail),
		show(0.52, s * 24, past, 14, 1.46, -s * -34, 54),
		ready(0.92),
	})
end

-- The finish is a draw: home to the left hip in one move, the blade back along it, a beat of nothing, and right across.
local FLASH_VIEW = katanaMotion.Wind({
	show(0.045, 20, 42, -14, 1.12, 74, 58),
	show(0.09, 36, 68, -30, 1.05, 92, 78),
	show(0.165, 40, 71, -31, 1.05, 92, 30),
	show(FLASH + 0.012, -3, 6, 9, 1.7, 80, 13),
	show(FLASH + 0.052, -26, -36, 7, 1.62, 90, -8),
	show(FLASH + 0.13, -33, -44, 7, 1.54, 90, -22),
	show(FLASH + 0.34, -31, -42, 8, 1.48, 74, -6),
	show(FLASH + 0.54, -24, -36, 14, 1.4, -26, 56),
	ready(1.2),
})

-- ================================================================ The body

-- Both fists on the grip in front of the chest: the blade's way in the chest's own yaw (+ left) and pitch (+ up), `edge` as
-- first person's twist (the edge leads the cut).
local GRIP, GRIP_LEFT = -0.12, -0.18
local function both(t: number, hand: Vector3, yaw: number, pitch: number, edge: number, more: { [string]: any })
	local held = CFrame.fromEulerAnglesYXZ(math.rad(pitch), math.rad(yaw), 0) * CFrame.Angles(0, 0, math.rad(edge))
	more.Slide, more.Left = GRIP, GRIP_LEFT
	return key(t, hand, held.LookVector, held.RightVector, more)
end
-- As the Knight Sword's: the fists before the chest a little to the right, the blade up beside the head, its edge ahead.
local REST = both(0, V(0.24, -0.15, -1.3), -8, 62, 0, { Twist = -0.2, Stride = 0.12 })

type TBody = { Hand: Vector3, Yaw: number, Pitch: number, Twist: number }
-- `stride`: the right foot stays the one ahead through all of them, further or nearer; the feet never change over in a chain.
local function blow(edge: number, from: TBody, mid: TBody, to: TBody, stride: number): { any }
	return {
		both(
			0.02,
			from.Hand:Lerp(mid.Hand, 0.1),
			from.Yaw,
			from.Pitch,
			edge,
			{ Twist = from.Twist * 0.9, Stride = stride * 0.7, Drop = 0.14, Lunge = 0.08 }
		),
		both(
			0.06,
			from.Hand,
			from.Yaw * 1.05,
			from.Pitch * 1.05,
			edge,
			{ Twist = from.Twist, Stride = stride * 0.7, Drop = 0.12, Lunge = 0.08 }
		),
		both(
			HIT - 0.012,
			mid.Hand,
			mid.Yaw,
			mid.Pitch,
			edge,
			{ Twist = mid.Twist, Chest = -0.08, Stride = stride, Drop = 0.2, Lunge = 0.24 }
		),
		both(
			HIT + 0.035,
			to.Hand,
			to.Yaw,
			to.Pitch,
			edge,
			{ Twist = to.Twist, Chest = -0.1, Stride = stride * 1.15, Drop = 0.26, Lunge = 0.3 }
		),
		both(
			HIT + 0.27,
			to.Hand + V(0, 0.08, 0),
			to.Yaw * 1.05,
			to.Pitch,
			edge,
			{ Twist = to.Twist * 1.02, Stride = stride * 0.9, Drop = 0.18, Lunge = 0.16 }
		),
		at(REST, 0.95),
	}
end
local function pose(hand: Vector3, yaw: number, pitch: number, twist: number): TBody
	return { Hand = hand, Yaw = yaw, Pitch = pitch, Twist = twist }
end

local FLASH_KEYS = {
	both(0.03, V(-0.2, -0.5, -1.3), 80, 5, 100, { Twist = 0.7, Stride = 0.2, Drop = 0.25 }),
	both(0.085, V(-0.3, -0.7, -1.05), 132, -18, 100, { Twist = 0.95, Stride = 0.4, Drop = 0.5, Chest = -0.16 }),
	both(0.165, V(-0.3, -0.71, -1.03), 134, -18, 100, { Twist = 1.02, Stride = 0.45, Drop = 0.55, Chest = -0.18 }),
	both(
		FLASH - 0.012,
		V(0.15, 0.05, -1.62),
		4,
		6,
		100,
		{ Twist = -0.1, Stride = 0.6, Drop = 0.42, Lunge = 0.4, Chest = -0.1 }
	),
	both(
		FLASH + 0.035,
		V(0.85, 0.35, -1.5),
		-44,
		8,
		100,
		{ Twist = -1.05, Stride = 0.7, Drop = 0.45, Lunge = 0.5, Chest = -0.06 }
	),
	both(FLASH + 0.4, V(0.85, 0.4, -1.5), -46, 12, 100, { Twist = -1.15, Stride = 0.6, Drop = 0.36, Lunge = 0.34 }),
	at(REST, 1.25),
}

-- ================================================================ The six

local WIDE = 0.045
local function swing(hit: number, kick: Vector3, keys: { any }, view: { any }): any
	return table.freeze({
		Hit = hit,
		Cut = Vector2.new(hit - WIDE, hit + WIDE),
		Kick = kick,
		Keys = keys,
		View = table.freeze(view),
	})
end
local MIDDLE = V(0.15, 0.02, -1.62)
local SWINGS = {
	-- Down to the left.
	Fall = swing(
		HIT,
		V(-1.4, 1.5, 1.6),
		blow(
			-55,
			pose(V(0.86, 0.95, -1.35), -40, 58, -0.85),
			pose(MIDDLE, 4, 12, 0.25),
			pose(V(-0.25, -0.5, -1.3), 46, -14, 0.95),
			0.35
		),
		cross({ Side = 1, From = 38, To = -13, Twist = -58, Lead = 0, Trail = 6 })
	),
	-- Back up to the right, steep.
	Rise = swing(
		HIT,
		V(1.6, -1.2, -1.4),
		blow(
			-205,
			pose(V(-0.25, -0.65, -1.2), 44, -22, 0.9),
			pose(MIDDLE, -2, 4, 0),
			pose(V(0.8, 0.95, -1.35), -34, 58, -0.8),
			0.2
		),
		cross({ Side = -1, From = -12, To = 25, Twist = 112, Lead = 36 })
	),
	-- Flat to the left.
	Left = swing(
		HIT,
		V(-0.6, 2, 1.8),
		blow(
			-90,
			pose(V(0.92, 0.3, -1.35), -58, 6, -1),
			pose(MIDDLE, 0, 4, 0.2),
			pose(V(-0.3, 0.12, -1.35), 56, 2, 1.1),
			0.4
		),
		cross({ Side = 1, From = 18, To = 4, Twist = -86, Lead = 0, Trail = 16 })
	),
	-- Down to the right.
	Right = swing(
		HIT,
		V(-1.5, -1.6, -1.6),
		blow(
			55,
			pose(V(-0.25, 0.9, -1.35), 40, 58, 0.9),
			pose(MIDDLE, -4, 12, -0.2),
			pose(V(0.85, -0.5, -1.35), -46, -12, -0.9),
			0.22
		),
		cross({ Side = -1, From = 38, To = -12, Twist = 58, Lead = 0 })
	),
	-- Up to the left, steep.
	Lift = swing(
		HIT,
		V(1.6, 1.2, 1.4),
		blow(
			205,
			pose(V(0.85, -0.6, -1.25), -44, -20, -0.85),
			pose(MIDDLE, 2, 4, 0.1),
			pose(V(-0.25, 0.9, -1.35), 36, 58, 0.85),
			0.35
		),
		cross({ Side = 1, From = -12, To = 22, Twist = -112, Lead = 36, Trail = 32 })
	),
	Flash = swing(FLASH, V(-0.5, -3.4, -3.2), FLASH_KEYS, FLASH_VIEW),
}

local FEEL = table.freeze({ Stop = 0.045, StopPace = 0.12, Shake = 0.35, Zoom = 0.7 })
local FLASH_FEEL = table.freeze({ Stop = 0.1, StopPace = 0.06, Shake = 1.1, Zoom = 4 })

-- How a body a cut kills goes: off along the cut, up with a rising one; what the finish kills drops where it stands.
local THROWN = table.freeze({
	Fall = V(-9, 9, 12),
	Rise = V(7, 22, 10),
	Left = V(-13, 10, 11),
	Right = V(9, 9, 12),
	Lift = V(-7, 22, 10),
	Flash = V(4, 13, 11),
})

return table.freeze({
	Motion = katanaMotion,
	HitAfter = Rule.HitAfter,
	KickOf = function(kind: string): Vector3
		return SWINGS[kind].Kick
	end,
	FeelOf = function(kind: string): any
		return if kind == "Flash" then FLASH_FEEL else FEEL
	end,
	Corpse = function(kind: string, _feet: Vector3, _from: Vector3, way: Vector3, random: Random): Vector3
		local thrown = THROWN[kind] or THROWN.Fall
		local right = V(-way.Z, 0, way.X)
		return (right * thrown.X + way * thrown.Z) * random:NextNumber(0.8, 1.3)
			+ V(0, thrown.Y * random:NextNumber(0.85, 1.2), 0)
	end,
	Hands = 2,
	Seconds = INTERVAL,
	Breath = 0.03,
	BreathRate = 0.4,
	HandRate = 85,
	HandDamping = 0.85,
	TwistRate = 80,
	TwistDamping = 0.85,
	TurnRate = 85,
	Home = { After = 0.1, View = 16, Body = 15 },
	Rest = REST,
	ViewRest = VIEW_REST,
	-- First person's grip (katanaMotion): the middle of the grip where the right palm closes on it, always (held frame, full size).
	Grip = V(0, 0.043, 0.24),
	Order = Rule.Tune.KINDS,
	Hold = HOLD,
	Swings = table.freeze(SWINGS),
	Feel = FEEL,
	-- The finish has its own blow: no Bite under it (SpecialMeleeController).
	Unbitten = { Flash = true },
	Sounds = {
		{ Node = "Swing", At = 0.03, Kind = "Fall" },
		{ Node = "Swing", At = 0.03, Kind = "Rise" },
		{ Node = "Swing", At = 0.03, Kind = "Left" },
		{ Node = "Swing", At = 0.03, Kind = "Right" },
		{ Node = "Swing", At = 0.03, Kind = "Lift" },
		{ Node = "Flash", At = 0.2, Kind = "Flash" },
	},
})
