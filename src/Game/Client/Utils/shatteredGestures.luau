-- The shattered giant's gestures with his body, by the clip a hand of his is in (shatteredBody lays them on him). Written for the left hand: outward is
-- to that hand's side. A key: seconds into the hand's clip, the value there, and how it is come to (a power: over 1 it starts slow and is quickest as
-- it gets there, a blow; under 1 it leaves at its quickest, a recoil; without, evenly). His stones round it off, each on its own spring.
local V = Vector3.new
local ZERO = Vector3.zero

export type TKeys = { { any } }
-- A shock through his stones `At` so many seconds, from the hand's shoulder (or his middle, or his core wherever it lies; under 0 in toward it): so many studs a second away from there, and `Along`
-- (outward, up, ahead).
export type TBlow = { At: number, Out: number, Along: Vector3?, IsMiddle: boolean?, IsCore: boolean? }
export type TGesture = {
	-- All of him: moved (outward, up, ahead, studs); pitch + forward, yaw + to the hand's side, lean + over to it (degrees).
	Shift: TKeys?,
	Pitch: TKeys?,
	Yaw: TKeys?,
	Lean: TKeys?,
	-- His stones out from his middle, or drawn in to it: a share of how far they are.
	Spread: TKeys?,
	-- The stones of the hand's side, and of the other, each outward on its own.
	Chest: TKeys?,
	Shoulder: TKeys?,
	Arm: TKeys?,
	OtherChest: TKeys?,
	OtherShoulder: TKeys?,
	OtherArm: TKeys?,
	Tip: TKeys?,
	-- The skull: nods (degrees down), its halves apart (studs), its jaw (degrees).
	Nod: TKeys?,
	Split: TKeys?,
	Jaw: TKeys?,
	-- Shares: he looks at the hand, and turns to it. And its side's stones go toward it by so many studs.
	Look: TKeys?,
	Turn: TKeys?,
	Reach: TKeys?,
	-- How hard he has his stones (1 as ever), and how far they tremble (studs).
	Hold: TKeys?,
	Strain: TKeys?,
	Blows: { TBlow }?,
	-- Both hands' one move: what is for the hand's side is for both, and he turns as the two of them stand.
	IsBoth: boolean?,
	Looped: number?,
	-- Seconds it lasts, for one nobody ends (the lava he calls up).
	Length: number?,
	-- The clip's blow lands so long after it begins: till then he goes on with what he was at. Its keys are from the blow on.
	Waits: number?,
	-- His hands have hold of his core; and nothing his hands had him at goes on through this one.
	IsHeld: boolean?,
	IsAlone: boolean?,
	-- 1 while his clip keeps his stones clear of his hands itself: none but his waist, over what lies on the floor, steps aside for them.
	Clear: TKeys?,
}

local shatteredGestures = {}

local function at(keys: TKeys, t: number): any
	if t <= keys[1][1] then return keys[1][2] end
	for index = 2, #keys do
		local b = keys[index]
		if t >= b[1] then continue end
		local a = keys[index - 1]
		local u = (t - a[1]) / (b[1] - a[1])
		local power = b[3]
		if power then u = if power >= 1 then u ^ power else 1 - (1 - u) ^ (1 / power) end
		return a[2] + (b[2] - a[2]) * u
	end
	return keys[#keys][2]
end

function shatteredGestures.Number(keys: TKeys?, t: number): number
	return if keys then at(keys, t) else 0
end

function shatteredGestures.Place(keys: TKeys?, t: number): Vector3
	return if keys then at(keys, t) else ZERO
end

local Of: { [string]: TGesture } = {}
shatteredGestures.Of = Of

-- One idea a move: he winds up, the blow, and home; what is held is held still, with a shake that grows. All of him leans little and hardly sinks: what tells
-- the move is where he looks and the shoulder and arm of the hand that acts. (Round 3 leaned three times as far and swung: "too much, goes too much down".)

-- It hangs beside him: he is his Idle's.
Of.HandIdle = {}

-- ============================== The hunt

-- The shoulder draws back and up with it, then drives it through the floor.
Of.HuntIn = {
	Look = { { 0, 0 }, { 0.12, 1 } },
	Turn = { { 0, 0 }, { 0.4, 0.1 }, { 0.62, 0.35 } },
	Pitch = { { 0, 0 }, { 0.38, -4 }, { 0.6, 7, 1.6 }, { 0.9, 5 } },
	Yaw = { { 0, 0 }, { 0.38, 9 }, { 0.6, -6, 1.6 }, { 0.9, -4 } },
	Shift = { { 0, ZERO }, { 0.38, V(0, 0.6, -0.8) }, { 0.62, V(0.6, 0.3, 1.2), 1.6 } },
	Shoulder = { { 0, ZERO }, { 0.38, V(1, 4, -4.5) }, { 0.6, V(0.5, -3, 3), 1.7 } },
	Arm = { { 0, ZERO }, { 0.4, V(1.5, 6, -5.5) }, { 0.62, V(1, -4, 5), 1.7 } },
	Tip = { { 0, 0 }, { 0.38, -24 }, { 0.6, 24, 1.7 }, { 0.9, 18 } },
	Jaw = { { 0, 0 }, { 0.36, 4 }, { 0.5, 16 }, { 0.9, 5 } },
	Hold = { { 0, 1 }, { 0.38, 1.1 }, { 0.5, 2 }, { 0.64, 2 }, { 0.9, 1.1 } },
	Blows = { { At = 0.62, Out = 11, Along = V(3, 14, -5) } },
}
-- Under the floor after somebody: he looks along the ground that rises, that arm held out over it and hauling.
Of.Wake = {
	Looped = 1,
	Look = { { 0, 1 } },
	Turn = { { 0, 0.4 } },
	Reach = { { 0, 4 }, { 0.35, 5.4 }, { 1, 4 } },
	Pitch = { { 0, 5 } },
	Lean = { { 0, 3 } },
	Shift = { { 0, V(0.6, 0.3, 1.2) } },
	Shoulder = { { 0, V(0.5, -1.5, 1) } },
	Arm = { { 0, V(1, -2, 2) } },
	Tip = { { 0, 14 } },
	Jaw = { { 0, 5 } },
	Strain = { { 0, 0.06 } },
}
-- He has them: that arm sinks and gathers, trembling, and heaves it up out of the floor; it stands, and he with it.
Of.HuntFist = {
	Look = { { 0, 1 }, { 3.6, 1 }, { 4.2, 0 } },
	Turn = { { 0, 0.4 }, { 3.5, 0.4 }, { 4.3, 0 } },
	Pitch = { { 0, 5 }, { 1.16, 8 }, { 1.36, -6, 0.6 }, { 1.9, -2 }, { 3.5, -2 }, { 4.3, 0 } },
	Lean = { { 0, 3 }, { 1.16, 4 }, { 1.4, -4, 0.6 }, { 3.5, -2 }, { 4.3, 0 } },
	Shift = {
		{ 0, V(0.6, 0.3, 1.2) },
		{ 1.16, V(0.6, -0.2, 1.2) },
		{ 1.38, V(0, 0.6, -0.8), 0.6 },
		{ 2, ZERO },
		{ 3.5, ZERO },
		{ 4.3, ZERO },
	},
	Chest = { { 0, ZERO }, { 1.16, V(-0.4, -0.6, 0) }, { 1.36, V(1, 1.4, 1), 0.6 }, { 2.2, ZERO } },
	Shoulder = {
		{ 0, V(0.5, -1.5, 1) },
		{ 1.16, V(0, -4, 2) },
		{ 1.38, V(1.6, 6.5, 1.5), 0.6 },
		{ 2, V(1, 4, 1.5) },
		{ 3.5, V(1, 4, 1.5) },
		{ 4.35, ZERO },
	},
	Arm = {
		{ 0, V(1, -2, 2) },
		{ 1.16, V(0, -5, 3) },
		{ 1.4, V(2, 10, 3), 0.6 },
		{ 2.05, V(1, 6.5, 3) },
		{ 3.5, V(1, 6.5, 3) },
		{ 4.4, ZERO },
	},
	Tip = { { 0, 14 }, { 1.16, 20 }, { 1.38, -28, 0.6 }, { 2.1, -14 }, { 3.5, -14 }, { 4.35, 0 } },
	Nod = { { 0, 0 }, { 1.2, 2 }, { 1.36, -5, 0.6 }, { 2, 0 } },
	Split = { { 0, 0 }, { 1.24, 0 }, { 1.38, 1.4, 0.6 }, { 2.2, 0 } },
	Jaw = { { 0, 5 }, { 1.16, 0 }, { 1.34, 26, 0.6 }, { 1.9, 12 }, { 2.6, 4 }, { 4.3, 0 } },
	Hold = { { 0, 1 }, { 1.1, 1.2 }, { 1.24, 2.2 }, { 1.5, 1.5 }, { 1.9, 1 } },
	Strain = { { 0, 0.06 }, { 1.2, 0.35 }, { 1.26, 0 } },
	Blows = { { At = 1.25, Out = 16, Along = V(2, 10, -3) } },
}

-- ============================== A hand worn, broken and whole again

-- Thrown to that side as if by the stump of it, his skull knocked apart, and back; that arm is left hanging.
Of.HandBreak = {
	Waits = 0.05,
	Look = { { 0, 0 }, { 0.5, 0.3 }, { 0.9, 0.8 }, { 1.7, 0.8 }, { 2.2, 0 } },
	Pitch = { { 0, 0 }, { 0.18, -7, 0.5 }, { 0.4, -6 }, { 1.2, 0 } },
	Lean = { { 0, 0 }, { 0.16, 11, 0.5 }, { 0.42, 11 }, { 1.3, 1.5 } },
	Yaw = { { 0, 0 }, { 0.18, 12, 0.5 }, { 0.42, 11 }, { 1.3, 0 } },
	Shift = { { 0, ZERO }, { 0.18, V(2.2, 0.3, -1), 0.5 }, { 0.42, V(2.2, -0.4, -1) }, { 1.3, ZERO } },
	Spread = { { 0, 0 }, { 0.18, 0.12, 0.5 }, { 0.5, 0.1 }, { 1.3, 0 } },
	Shoulder = { { 0, ZERO }, { 0.16, V(4, -1, -4), 0.5 }, { 0.5, V(3.4, -3, -3) }, { 1.3, V(0, -2.5, 0) } },
	Arm = { { 0, ZERO }, { 0.18, V(6.5, 0, -6), 0.5 }, { 0.5, V(5, -2, -4) }, { 1.35, V(0, -2.5, 0) } },
	OtherArm = { { 0, ZERO }, { 0.4, V(-1, 2, 2) }, { 1.1, V(-3, 1, 4) }, { 1.9, ZERO } },
	Tip = { { 0, 0 }, { 0.2, -30, 0.5 }, { 0.6, -14 }, { 1.4, 4 } },
	Nod = { { 0, 0 }, { 0.18, -12, 0.5 }, { 0.5, -8 }, { 1.1, 0 } },
	Split = { { 0, 0 }, { 0.16, 3.8, 0.5 }, { 0.8, 3.4 }, { 1.3, -0.4, 1.6 }, { 1.6, 0 } },
	Jaw = { { 0, 0 }, { 0.14, 30, 0.5 }, { 0.6, 22 }, { 1.3, 0 } },
	Hold = { { 0, 1.6 }, { 0.2, 1.3 }, { 0.5, 0.9 }, { 1.2, 1.2 }, { 1.6, 1 } },
	Blows = { { At = 0, Out = 30, Along = V(10, 6, -9) } },
}
-- The light finds it again: he watches it come together, and that shoulder comes up with it.
Of.HandMend = {
	Look = { { 0, 0 }, { 0.4, 0.7 }, { 1.6, 0.7 }, { 2, 0 } },
	Lean = { { 0, 1.5 }, { 1.4, 0 } },
	Shoulder = { { 0, V(0, -2.5, 0) }, { 1, V(0, -2.5, 0) }, { 1.35, V(0, 1.6, 0), 0.7 }, { 2, ZERO } },
	Arm = { { 0, V(0, -2.5, 0) }, { 1.05, V(0, -2.5, 0) }, { 1.4, V(0, 2.2, 0), 0.7 }, { 2, ZERO } },
	Jaw = { { 0, 0 }, { 1.1, 0 }, { 1.3, 10 }, { 1.9, 0 } },
}
-- Cracked: it stings.
Of.HandHurt = {
	Look = { { 0, 0 }, { 0.2, 0.5 }, { 0.7, 0 } },
	Lean = { { 0, 0 }, { 0.12, 3, 0.5 }, { 0.7, 0 } },
	Shoulder = { { 0, ZERO }, { 0.14, V(-1.6, 1.6, -2.6), 0.5 }, { 0.7, ZERO } },
	Arm = { { 0, ZERO }, { 0.18, V(-2.2, 2.2, -3.2), 0.5 }, { 0.7, ZERO } },
	Nod = { { 0, 0 }, { 0.14, -5, 0.5 }, { 0.7, 0 } },
	Jaw = { { 0, 0 }, { 0.12, 12, 0.5 }, { 0.7, 0 } },
	Blows = { { At = 0.02, Out = 7 } },
}
-- It comes home up through the floor beside him, and he draws it up.
Of.HandUp = {
	Look = { { 0, 0.4 }, { 0.4, 0.4 }, { 1.2, 0 } },
	Shoulder = { { 0, V(0, -1.6, 0.5) }, { 0.4, V(0, 1.6, 0) }, { 1.3, ZERO } },
	Arm = { { 0, V(0, -1.8, 0.5) }, { 0.45, V(0, 2.2, 0) }, { 1.3, ZERO } },
}

-- ============================== The clap

-- Both of them round somebody: his arms open as they do and shut on the blow; again, as they stand the second time, and he presses.
Of.Clap = {
	IsBoth = true,
	Look = { { 0, 0 }, { 0.16, 1 }, { 3.9, 1 }, { 4.5, 0 } },
	Turn = { { 0, 0 }, { 0.5, 0.35 }, { 3.9, 0.35 }, { 4.7, 0 } },
	Pitch = {
		{ 0, 0 },
		{ 1.16, -3 },
		{ 1.33, 7, 1.8 },
		{ 1.6, 5 },
		{ 2.66, -3 },
		{ 2.88, 8, 1.8 },
		{ 3.9, 7 },
		{ 4.8, 0 },
	},
	Shift = {
		{ 0, ZERO },
		{ 1.18, V(0, 0.8, -0.4) },
		{ 1.34, V(0, -0.8, 1.4), 1.8 },
		{ 1.6, V(0, -0.6, 1) },
		{ 2.68, V(0, 0.8, -0.4) },
		{ 2.9, V(0, -1, 1.5), 1.8 },
		{ 3.9, V(0, -1, 1.5) },
		{ 4.8, ZERO },
	},
	Chest = {
		{ 0, ZERO },
		{ 1.18, V(3, 0.2, -0.8) },
		{ 1.34, V(-0.6, 0, 1.4), 1.8 },
		{ 1.6, ZERO },
		{ 2.68, V(3.2, 0.2, -0.8) },
		{ 2.89, V(-0.7, 0, 1.5), 1.8 },
		{ 3.9, V(-0.7, 0, 1.5) },
		{ 4.8, ZERO },
	},
	Shoulder = {
		{ 0, ZERO },
		{ 1.18, V(5, 1.4, -3) },
		{ 1.34, V(-2.4, -1, 3.4), 1.8 },
		{ 1.6, V(-1.4, -0.6, 2.2) },
		{ 2.68, V(5.4, 1.4, -3) },
		{ 2.9, V(-2.4, -1.4, 3.4), 1.8 },
		{ 3.9, V(-2.4, -1.4, 3.4) },
		{ 4.85, ZERO },
	},
	Arm = {
		{ 0, ZERO },
		{ 1.2, V(7.5, 2.4, -2) },
		{ 1.35, V(-3, 0, 6), 1.8 },
		{ 1.6, V(-2, 0, 4) },
		{ 2.7, V(8, 2.4, -2) },
		{ 2.9, V(-3, -0.6, 6), 1.8 },
		{ 3.9, V(-3, -0.6, 6) },
		{ 4.9, ZERO },
	},
	Tip = {
		{ 0, 0 },
		{ 1.18, -18 },
		{ 1.34, 22, 1.8 },
		{ 1.7, 12 },
		{ 2.68, -18 },
		{ 2.9, 24, 1.8 },
		{ 3.9, 22 },
		{ 4.7, 0 },
	},
	Jaw = { { 0, 0 }, { 1.18, 18 }, { 1.33, -3, 1.8 }, { 1.7, 5 }, { 2.68, 20 }, { 2.88, -4, 1.8 }, { 3.9, 0 } },
	Split = { { 0, 0 }, { 1.18, 0.8 }, { 1.34, -0.6, 1.8 }, { 1.7, 0 }, { 2.68, 0.8 }, { 2.9, -0.6, 1.8 }, { 4, 0 } },
	Hold = {
		{ 0, 1 },
		{ 1.14, 1.2 },
		{ 1.24, 2.5 },
		{ 1.38, 2.5 },
		{ 1.7, 1.1 },
		{ 2.62, 1.2 },
		{ 2.76, 2.5 },
		{ 2.94, 2.5 },
		{ 3.2, 1.5 },
		{ 3.9, 1.2 },
		{ 4.8, 1 },
	},
	Strain = { { 0, 0 }, { 2.95, 0 }, { 3.2, 0.08 }, { 3.85, 0.35 }, { 3.92, 0 } },
	Blows = {
		{ At = 1.35, Out = 26, Along = V(0, 6, -10), IsMiddle = true },
		{ At = 2.9, Out = 32, Along = V(0, 8, -12), IsMiddle = true },
	},
}

-- ============================== The torn floor

-- That arm goes up with it and comes down on the strip, hauls it through the floor, and heaves up what it took.
Of.Rip = {
	Look = { { 0, 0 }, { 0.15, 1 }, { 2.3, 1 }, { 2.7, 0.4 } },
	Turn = { { 0, 0 }, { 0.4, 0.3 }, { 2.2, 0.35 }, { 3.4, 0.2 } },
	Pitch = { { 0, 0 }, { 0.98, -4 }, { 1.2, 8, 1.7 }, { 2.05, 5 }, { 2.5, -4, 0.7 }, { 3.4, -1 } },
	Yaw = { { 0, 0 }, { 0.98, 9 }, { 1.2, -6, 1.7 }, { 1.9, 6 }, { 3.4, 3 } },
	Shift = {
		{ 0, ZERO },
		{ 0.98, V(0, 0.8, -0.8) },
		{ 1.2, V(0.8, -1, 1.4), 1.7 },
		{ 2.05, V(0, -1, -0.6) },
		{ 2.5, V(0, 1.4, -0.4), 0.7 },
		{ 3.4, V(0, 0.4, 0) },
	},
	Shoulder = {
		{ 0, ZERO },
		{ 0.98, V(0.6, 3.4, -3.6) },
		{ 1.2, V(0.4, -3, 3), 1.7 },
		{ 2.05, V(0.6, -3, -2.6) },
		{ 2.5, V(1, 5, 1.4), 0.7 },
		{ 3.4, V(0.6, 3, 2) },
	},
	Arm = {
		{ 0, ZERO },
		{ 0.98, V(1, 5, -4.6) },
		{ 1.22, V(0.6, -3.4, 5.4), 1.7 },
		{ 2.05, V(1, -3, -3.4) },
		{ 2.52, V(1.4, 7.6, 2.6), 0.7 },
		{ 3.4, V(1, 4.6, 3) },
	},
	Tip = { { 0, 0 }, { 0.98, -24 }, { 1.22, 26, 1.7 }, { 2.05, 14 }, { 2.5, -24, 0.7 }, { 3.4, -10 } },
	Nod = { { 0, 0 }, { 2.05, 0 }, { 2.5, -7, 0.7 }, { 3.2, 0 } },
	Jaw = { { 0, 0 }, { 0.98, 8 }, { 1.18, 20 }, { 1.4, 0 }, { 2.05, 0 }, { 2.45, 24, 0.7 }, { 3.2, 4 } },
	Hold = {
		{ 0, 1 },
		{ 0.98, 1.1 },
		{ 1.08, 2.1 },
		{ 1.24, 2.1 },
		{ 1.5, 1.2 },
		{ 2.05, 1.2 },
		{ 2.14, 1.9 },
		{ 2.6, 1.1 },
		{ 3.4, 1 },
	},
	Strain = { { 0, 0 }, { 1.24, 0 }, { 1.95, 0.3 }, { 2.15, 0 } },
	Blows = { { At = 1.2, Out = 16, Along = V(2, 14, -7) } },
}
-- They turn over him by that arm alone: it holds them up, and gives a little where they weigh on it (the hand's own beats).
Of.RipHold = {
	Looped = 3,
	Look = { { 0, 0.4 } },
	Turn = { { 0, 0.2 } },
	Pitch = { { 0, -1 } },
	Shift = { { 0, V(0, 0.4, 0) } },
	Shoulder = { { 0, V(0.6, 3, 2) }, { 0.85, V(0.6, 1.8, 2.2) }, { 1.55, V(0.6, 3.8, 1.8) }, { 3, V(0.6, 3, 2) } },
	Arm = { { 0, V(1, 4.6, 3) }, { 0.9, V(1, 2.8, 3.4) }, { 1.6, V(1, 5.8, 2.6) }, { 3, V(1, 4.6, 3) } },
	Tip = { { 0, -10 } },
	Jaw = { { 0, 4 } },
	Strain = { { 0, 0.05 }, { 0.85, 0.16 }, { 1.6, 0.05 }, { 3, 0.05 } },
}
-- A throw is that side's: back with it, over, and held out after it till it lands.
Of.RipDrop = {
	Pitch = { { 0, -1 }, { 0.22, -5 }, { 0.44, 8, 1.6 }, { 1.05, 6 }, { 1.3, 1 } },
	Yaw = { { 0, 3 }, { 0.22, 14 }, { 0.44, -9, 1.6 }, { 1.05, -7 }, { 1.3, 0 } },
	Shift = {
		{ 0, V(0, 0.4, 0) },
		{ 0.22, V(0.4, 1, -1.4) },
		{ 0.44, V(-0.4, -0.5, 2), 1.6 },
		{ 1.05, V(-0.4, -0.5, 1.6) },
		{ 1.3, V(0, 0.3, 0.3) },
	},
	Chest = {
		{ 0, ZERO },
		{ 0.22, V(0.4, 0.4, -1.4) },
		{ 0.44, V(0, 0, 2), 1.6 },
		{ 1.05, V(0, 0, 1.6) },
		{ 1.3, ZERO },
	},
	Shoulder = {
		{ 0, V(0.6, 3, 2) },
		{ 0.22, V(1, 5.5, -5) },
		{ 0.45, V(2, 0, 4.5), 1.6 },
		{ 1.05, V(2, 0, 4) },
		{ 1.3, V(0.6, 2.6, 2.4) },
	},
	Arm = {
		{ 0, V(1, 4.6, 3) },
		{ 0.24, V(1.6, 8, -5) },
		{ 0.47, V(2.4, 2, 8), 1.6 },
		{ 0.93, V(2.4, 3, 7.4) },
		{ 1.09, V(2.4, -0.6, 7.6), 1.6 },
		{ 1.3, V(1, 4, 4) },
	},
	Tip = { { 0, -10 }, { 0.22, -28 }, { 0.45, 24, 1.6 }, { 1.08, 20 }, { 1.3, -4 } },
	Jaw = { { 0, 4 }, { 0.22, 4 }, { 0.42, 26, 1.6 }, { 0.9, 6 }, { 1.3, 4 } },
	Hold = { { 0, 1.3 }, { 0.2, 1.5 }, { 0.3, 2.3 }, { 0.5, 2 }, { 0.8, 1.2 }, { 1.3, 1.2 } },
	Blows = { { At = 0.46, Out = 9, Along = V(0, 3, -9) } },
}

-- ============================== The cage

-- That arm goes down after the hand and up with its fingers; then all of him closes round them as slowly as they close, and shuts with the fist.
Of.Cage = {
	Look = { { 0, 0.4 }, { 0.25, 1 }, { 4.4, 1 }, { 5, 0 } },
	Turn = { { 0, 0.2 }, { 0.45, 0.4 }, { 4.4, 0.4 }, { 5.2, 0 } },
	Pitch = { { 0, 0 }, { 0.45, 3 }, { 1, 0 }, { 3, 4 }, { 3.2, 9, 1.8 }, { 4.4, 8 }, { 5.2, 0 } },
	Shift = {
		{ 0, ZERO },
		{ 0.45, V(0.4, -0.8, 0.6) },
		{ 1, V(0, 0.4, 0) },
		{ 3, V(0.4, 0, 1) },
		{ 3.2, V(0.6, -1.2, 1.6), 1.8 },
		{ 4.4, V(0.6, -1.2, 1.6) },
		{ 5.2, ZERO },
	},
	Spread = { { 0, 0 }, { 1, 0.05 }, { 3, 0 }, { 3.2, -0.1, 1.8 }, { 4.4, -0.1 }, { 5.2, 0 } },
	Shoulder = {
		{ 0, ZERO },
		{ 0.45, V(0.4, -3.6, 2) },
		{ 1, V(1.4, 3.6, 0.6), 0.7 },
		{ 3, V(0.4, 2, 3) },
		{ 3.2, V(-1, -2, 4), 1.8 },
		{ 4.4, V(-1, -2, 4) },
		{ 5.3, ZERO },
	},
	Arm = {
		{ 0, ZERO },
		{ 0.45, V(0.6, -4, 2.6) },
		{ 1, V(2, 5.4, 2), 0.7 },
		{ 3, V(0.4, 3.4, 5.4) },
		{ 3.22, V(-1.6, -1, 6.6), 1.8 },
		{ 4.4, V(-1.6, -1, 6.6) },
		{ 5.35, ZERO },
	},
	OtherArm = {
		{ 0, ZERO },
		{ 1, V(1, 0, 0) },
		{ 3, V(-0.4, 0.6, 2.6) },
		{ 3.24, V(-2, 0, 4), 1.8 },
		{ 4.4, V(-2, 0, 4) },
		{ 5.2, ZERO },
	},
	Tip = { { 0, 0 }, { 0.45, 14 }, { 1, -16, 0.7 }, { 3, 4 }, { 3.2, 22, 1.8 }, { 4.4, 22 }, { 5.2, 0 } },
	Jaw = { { 0, 0 }, { 1, 5 }, { 3, 18 }, { 3.2, -4, 1.8 }, { 4.4, 0 } },
	Hold = { { 0, 1 }, { 3, 1.2 }, { 3.08, 2.3 }, { 3.26, 2.3 }, { 3.6, 1.3 }, { 4.4, 1.2 }, { 5.2, 1 } },
	Strain = { { 0, 0 }, { 1.4, 0 }, { 3.1, 0.12 }, { 3.2, 0.05 }, { 4.35, 0.35 }, { 4.45, 0 } },
	Blows = { { At = 3.2, Out = 18, Along = V(0, 7, -5) } },
}
-- Its fingers are broken open: he is thrown back off it with that arm flung wide, and draws it in to him.
Of.CageBreak = {
	Waits = 0.05,
	Look = { { 0, 0 }, { 0.4, 0.3 }, { 0.8, 0.8 }, { 1.6, 0 } },
	Pitch = { { 0, 0 }, { 0.17, -9, 0.5 }, { 0.45, -7 }, { 1.3, 0 } },
	Lean = { { 0, 0 }, { 0.17, -6, 0.5 }, { 0.45, -5 }, { 1.3, 0 } },
	Yaw = { { 0, 0 }, { 0.17, 12, 0.5 }, { 0.45, 10 }, { 1.3, 0 } },
	Shift = { { 0, ZERO }, { 0.17, V(-0.8, 0.8, -2.2), 0.5 }, { 0.45, V(-0.8, 0, -2) }, { 1.3, ZERO } },
	Spread = { { 0, 0 }, { 0.17, 0.12, 0.5 }, { 0.5, 0.1 }, { 1.3, 0 } },
	Shoulder = { { 0, ZERO }, { 0.17, V(4, 3.4, -5), 0.5 }, { 0.5, V(3.4, 1.4, -4) }, { 1.4, ZERO } },
	Arm = {
		{ 0, ZERO },
		{ 0.19, V(6.4, 5.4, -6), 0.5 },
		{ 0.52, V(5.4, 2.4, -5) },
		{ 1.1, V(-2, 0, 3) },
		{ 1.6, ZERO },
	},
	Tip = { { 0, 0 }, { 0.2, -30, 0.5 }, { 0.6, -12 }, { 1.4, 0 } },
	Nod = { { 0, 0 }, { 0.17, -11, 0.5 }, { 0.5, -6 }, { 1.2, 0 } },
	Split = { { 0, 0 }, { 0.16, 2.6, 0.5 }, { 0.6, 2.2 }, { 1.2, 0 } },
	Jaw = { { 0, 0 }, { 0.14, 30, 0.5 }, { 0.55, 20 }, { 1.2, 0 } },
	Hold = { { 0, 1.6 }, { 0.2, 1.3 }, { 0.5, 0.9 }, { 1, 1.1 }, { 1.6, 1 } },
	Blows = { { At = 0, Out = 26, Along = V(5, 7, -11) } },
}

-- The Core's light held in one fist. He gathers over it, small and tight; it leaves him (at 2.8: it runs 0.2 before what it strikes), and from then on it pushes him ONE way: shoved back off it at once, his
-- wheel blown wide open round it and his skull's halves apart, and slid slowly further for as long as it burns, trembling more and more; as it stops there is
-- nothing left to hold him up and he falls forward, once.
Of.RayHold = {
	Look = { { 0, 0 }, { 0.6, 1 }, { 9.3, 1 }, { 10, 0 } },
	Pitch = {
		{ 0, 0 },
		{ 2.48, 5 },
		{ 2.76, 6 },
		{ 2.92, -8, 0.5 },
		{ 9, -13 },
		{ 9.26, 7, 1.6 },
		{ 9.6, 6 },
		{ 10.4, 0 },
	},
	Shift = {
		{ 0, ZERO },
		{ 2.76, V(0, -0.6, 1.2) },
		{ 2.92, V(0, 0.4, -2.4), 0.5 },
		{ 9, V(0, 0.8, -4) },
		{ 9.28, V(0, -1.2, 1.8), 1.6 },
		{ 9.6, V(0, -1, 1.5) },
		{ 10.4, ZERO },
	},
	Spread = {
		{ 0, 0 },
		{ 1, 0 },
		{ 2.76, -0.14 },
		{ 2.9, 0.14, 0.5 },
		{ 9, 0.24 },
		{ 9.24, -0.08, 1.6 },
		{ 10.2, 0 },
	},
	Shoulder = {
		{ 0, ZERO },
		{ 2.76, V(-1, -1, 3) },
		{ 2.94, V(1, 1, -5), 0.5 },
		{ 9, V(1.6, 1.4, -8) },
		{ 9.28, V(0, -2, 3), 1.6 },
		{ 10.3, ZERO },
	},
	Arm = {
		{ 0, ZERO },
		{ 2.76, V(-1, -1.4, 4) },
		{ 2.96, V(1.4, 1, -6), 0.5 },
		{ 9, V(2.2, 1.6, -10) },
		{ 9.3, V(0, -3, 4), 1.6 },
		{ 10.4, ZERO },
	},
	OtherShoulder = {
		{ 0, ZERO },
		{ 2.76, V(-1, -1, 2) },
		{ 2.94, V(1, 1, -4), 0.5 },
		{ 9, V(1.6, 1.4, -6.4) },
		{ 9.28, V(0, -2, 2), 1.6 },
		{ 10.3, ZERO },
	},
	OtherArm = {
		{ 0, ZERO },
		{ 2.76, V(-1, -1.4, 3) },
		{ 2.96, V(1.4, 1, -5), 0.5 },
		{ 9, V(2.2, 1.6, -8) },
		{ 9.3, V(0, -3, 3), 1.6 },
		{ 10.4, ZERO },
	},
	Split = { { 0, 0 }, { 2.76, -0.5 }, { 2.9, 2, 0.5 }, { 9, 3.2 }, { 9.24, 0, 1.6 } },
	Jaw = { { 0, 0 }, { 2.68, 0 }, { 2.88, 24, 0.5 }, { 9, 32 }, { 9.24, -2, 1.6 }, { 9.8, 0 } },
	Hold = {
		{ 0, 1 },
		{ 2.68, 1.3 },
		{ 2.78, 2.2 },
		{ 3.08, 1.2 },
		{ 9, 1.2 },
		{ 9.1, 1.8 },
		{ 9.5, 0.9 },
		{ 10.4, 1 },
	},
	Strain = { { 0, 0 }, { 1.6, 0 }, { 2.72, 0.3 }, { 2.77, 0 }, { 2.98, 0.12 }, { 8.9, 0.62 }, { 9.02, 0 } },
	Blows = {
		{ At = 2.78, Out = 26, Along = V(0, 4, -12), IsMiddle = true },
		{ At = 9.26, Out = 10, Along = V(0, -8, 4), IsMiddle = true },
	},
}

-- ============================== All of him

-- Both of them on his core, and he shuts round it: the closing, the tremble and the blast are his clip's. What is his here is the shock of the blast.
Of.Lock = {
	IsBoth = true,
	IsHeld = true,
	Clear = { { 0, 0 }, { 1.5, 0 }, { 2, 1 }, { 9.15, 1 }, { 9.25, 0 } },
	Blows = { { At = 9.2, Out = 18, Along = V(0, 5, 0), IsCore = true } },
}
-- One of them is broken off it: a jolt from that side, and that side of him springs open and hangs there, trembling, while the other goes on.
Of.LockBreak = {
	Waits = 0.05,
	Lean = { { 0, 0 }, { 0.16, 7, 0.5 }, { 0.6, 3 }, { 9, 3 }, { 9.6, 0 } },
	Yaw = { { 0, 0 }, { 0.18, 9, 0.5 }, { 0.6, 4 }, { 9, 4 }, { 9.6, 0 } },
	Chest = { { 0, ZERO }, { 0.16, V(7, 1, -2), 0.5 }, { 0.55, V(4.6, 0, -1) }, { 9, V(4.6, 0, -1) }, { 9.6, ZERO } },
	Shoulder = { { 0, ZERO }, { 0.18, V(11, 3, -7), 0.5 }, { 0.6, V(7, 0.6, -5) }, { 9, V(7, 0.6, -5) }, { 9.7, ZERO } },
	Arm = { { 0, ZERO }, { 0.2, V(14, 4, -10), 0.5 }, { 0.65, V(9.5, -1, -8) }, { 9, V(9.5, -1, -8) }, { 9.7, ZERO } },
	Tip = { { 0, 0 }, { 0.2, -26, 0.5 }, { 0.7, -8 }, { 9, -8 }, { 9.7, 0 } },
	Nod = { { 0, 0 }, { 0.16, -9, 0.5 }, { 0.7, 0 } },
	Split = { { 0, 0 }, { 0.16, 2.6, 0.5 }, { 0.8, 0.8 }, { 9, 0.8 }, { 9.6, 0 } },
	Jaw = { { 0, 0 }, { 0.14, 26, 0.5 }, { 0.7, 4 }, { 1.4, 0 } },
	Hold = { { 0, 1.5 }, { 0.2, 1.2 }, { 0.6, 0.9 }, { 1.2, 1 } },
	Strain = { { 0, 0 }, { 0.6, 0.06 }, { 9, 0.2 }, { 9.2, 0 } },
	Blows = { { At = 0, Out = 26, Along = V(7, 6, -8) } },
}
-- The Core draws the floor in: its ring opens, slowly, all the way to the blow, and shakes more and more. (The Shattered Giant's is all in his clip.)
Of.CoreCollapse = {
	IsBoth = true,
	Pitch = { { 0, 0 }, { 4.5, -5 }, { 4.7, 8, 1.8 }, { 5.6, 0 } },
	Spread = { { 0, 0 }, { 1, 0.06 }, { 4.5, 0.22 }, { 4.7, 0, 1.8 } },
	Nod = { { 0, 0 }, { 4.5, -9 }, { 4.7, 7, 1.8 }, { 5.5, 0 } },
	Jaw = { { 0, 0 }, { 4.5, 22 }, { 4.7, -4, 1.8 }, { 5.2, 6 }, { 6, 0 } },
	Hold = { { 0, 1 }, { 4.5, 1.2 }, { 4.6, 2.4 }, { 4.76, 2.4 }, { 5.2, 1.1 }, { 6.1, 1 } },
	Strain = { { 0, 0 }, { 2.4, 0 }, { 4.55, 0.6 }, { 4.65, 0 } },
	Blows = { { At = 4.7, Out = 28, Along = V(0, 7, 0), IsMiddle = true } },
}
-- The Core calls the lava up and a part of the floor goes under: his wheel rises and opens as if he hauled it out of the deep, higher and higher, and
-- comes down with all its weight as the platforms sink (1.6). Laid over whatever his hands are at.
Of.Flood = {
	IsBoth = true,
	Length = 3.2,
	Shift = { { 0, ZERO }, { 1.4, V(0, 2.6, 0) }, { 1.6, V(0, -2.6, 0.6), 1.8 }, { 1.9, V(0, -2, 0.4) }, { 3, ZERO } },
	Pitch = { { 0, 0 }, { 1.4, -6 }, { 1.6, 8, 1.8 }, { 2, 5 }, { 3, 0 } },
	Spread = { { 0, 0 }, { 1.4, 0.13 }, { 1.6, -0.05, 1.8 }, { 2.8, 0 } },
	Shoulder = { { 0, ZERO }, { 1.42, V(1.6, 4, -1) }, { 1.6, V(0, -3, 1.5), 1.8 }, { 2.9, ZERO } },
	Arm = { { 0, ZERO }, { 1.44, V(2.4, 6.4, -1) }, { 1.62, V(0, -4, 2), 1.8 }, { 3, ZERO } },
	Nod = { { 0, 0 }, { 1.4, -8 }, { 1.6, 6, 1.8 }, { 2.6, 0 } },
	Jaw = { { 0, 0 }, { 1.3, 12 }, { 1.6, 30, 0.6 }, { 2.4, 12 }, { 3, 0 } },
	Hold = { { 0, 1 }, { 1.4, 1.1 }, { 1.48, 2.3 }, { 1.64, 2.3 }, { 2.1, 1.1 }, { 3, 1 } },
	Strain = { { 0, 0 }, { 0.6, 0 }, { 1.5, 0.3 }, { 1.6, 0 } },
	Blows = { { At = 1.6, Out = 14, Along = V(0, -16, 0), IsMiddle = true } },
}
-- The last of it: all that is left of the floor. The same, slower and far bigger, and out of the blow he opens and roars over what he has made of the map.
Of.FloodLast = {
	IsBoth = true,
	Length = 7.6,
	Shift = {
		{ 0, ZERO },
		{ 2.6, V(0, 3.4, 0) },
		{ 2.84, V(0, -3.4, 1), 1.8 },
		{ 3.2, V(0, -2.6, 0.6) },
		{ 3.7, V(0, 1.6, -0.6), 0.6 },
		{ 6.4, V(0, 2, -0.8) },
		{ 7.5, ZERO },
	},
	Pitch = { { 0, 0 }, { 2.6, -8 }, { 2.84, 10, 1.8 }, { 3.2, 8 }, { 3.7, -9, 0.6 }, { 6.4, -11 }, { 7.5, 0 } },
	Spread = {
		{ 0, 0 },
		{ 2.6, 0.2 },
		{ 2.84, -0.12, 1.8 },
		{ 3.2, -0.1 },
		{ 3.6, 0.22, 0.6 },
		{ 6.4, 0.3 },
		{ 7.4, 0 },
	},
	Shoulder = {
		{ 0, ZERO },
		{ 2.62, V(2, 5, -1.4) },
		{ 2.84, V(0, -4, 2), 1.8 },
		{ 3.2, V(0, -3, 1.6) },
		{ 3.7, V(3, 3, -2), 0.6 },
		{ 6.4, V(3.6, 3.6, -2.4) },
		{ 7.5, ZERO },
	},
	Arm = {
		{ 0, ZERO },
		{ 2.64, V(3, 8, -1.4) },
		{ 2.86, V(0, -5, 2.6), 1.8 },
		{ 3.2, V(0, -4, 2) },
		{ 3.74, V(5, 3, -2), 0.6 },
		{ 6.4, V(6, 4, -2.4) },
		{ 7.5, ZERO },
	},
	Nod = { { 0, 0 }, { 2.6, -10 }, { 2.84, 8, 1.8 }, { 3.3, 6 }, { 3.7, -12, 0.6 }, { 6.4, -12 }, { 7.4, 0 } },
	Split = { { 0, 0 }, { 3.3, 0 }, { 3.7, 2.4, 0.6 }, { 6.4, 3 }, { 7.2, 0 } },
	Jaw = { { 0, 0 }, { 2.6, 10 }, { 2.84, 0 }, { 3.3, 0 }, { 3.62, 34, 0.6 }, { 6.3, 34 }, { 6.9, 0 } },
	Hold = { { 0, 1 }, { 2.6, 1.1 }, { 2.7, 2.4 }, { 2.9, 2.4 }, { 3.3, 1.4 }, { 3.6, 1.4 }, { 4.4, 1.1 }, { 7.6, 1 } },
	Strain = { { 0, 0 }, { 1, 0 }, { 2.7, 0.5 }, { 2.84, 0 }, { 3.5, 0 }, { 3.7, 0.34 }, { 6.2, 0.4 }, { 6.6, 0 } },
	Blows = {
		{ At = 2.84, Out = 20, Along = V(0, -22, 0), IsMiddle = true },
		{ At = 3.6, Out = 24, Along = V(0, 4, 0), IsMiddle = true },
	},
}
-- Nothing holds him: his stones fall by their own weight, all of it in his clip. Nothing is laid over them, and they make way for no hand, till he
-- is whole.
Of.Bare = {
	IsBoth = true,
	IsAlone = true,
	IsHeld = true,
	Clear = { { 0, 1 }, { 5.8, 1 }, { 6.5, 0 } },
}
Of.CoreBare = Of.Bare

return shatteredGestures
