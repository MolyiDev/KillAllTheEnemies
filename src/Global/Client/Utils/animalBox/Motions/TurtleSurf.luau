-- Turtle Surf: a player side on on the back of a giant turtle that glides on a wave of its own. Every angle is a spring toward what the
-- board, the beast or its rider wants just now: an act only says where, the ground and the body kick. The soles are laid on the shell's
-- worn plates each frame and the trunk hangs over them, so they never leave it but in a hop.
local Rig = require(script.Parent.Parent.Rig)
local water = require(script.Parent.TurtleSurfWater)

local Motion = {}

-- What a spring is of. Flippers and fins are told for the left, the right's are its mirror. Degrees; lift, slides and drops in studs.
local LIFT, PITCH, ROLL, LEAD, ASIDE = 1, 2, 3, 4, 5
local TORSO_YAW, TORSO_ROLL, TORSO_PITCH, DROP = 6, 7, 8, 9
local ARM_LX, ARM_LZ, ARM_RX, ARM_RZ = 10, 11, 12, 13
local NECK_X, NECK_Y, NECK_Z, NECK_IN, NECK_DOWN, NAPE_X, NAPE_Y, NAPE_Z = 14, 15, 16, 17, 18, 19, 20, 21
local HEAD_X, HEAD_Y, HEAD_Z, JAW, LID = 22, 23, 24, 25, 26
local TAIL_X, TAIL_Y = 27, 28
-- A side's own: three joints' sweeps (y, back is more) and dips (z, down is more) and the first's twist; the fin's.
local SWEEP_1, DIP_1, SWEEP_2, DIP_2, SWEEP_3, DIP_3, TWIST = 1, 2, 3, 4, 5, 6, 7
local FIN_X, FIN_Y, FIN_Z, FIN_END = 8, 9, 10, 11
local SIDE = 11
local LEFT, RIGHT = 28, 28 + SIDE
local STANCE = 28 + SIDE * 2 + 1
local CHANNELS = STANCE

-- Radians a second and damping: looser and later the further out.
local RATE, DAMP = table.create(CHANNELS, 10), table.create(CHANNELS, 0.5)
for channel, told in
	{
		[LIFT] = { 9, 0.42 },
		[PITCH] = { 9.5, 0.42 },
		[ROLL] = { 6.6, 0.4 },
		[LEAD] = { 6.5, 0.5 },
		[ASIDE] = { 9, 0.6 },
		[TORSO_YAW] = { 9, 0.75 },
		[TORSO_ROLL] = { 7.4, 0.42 },
		[TORSO_PITCH] = { 7.6, 0.42 },
		[DROP] = { 13, 0.42 },
		[ARM_LX] = { 7.5, 0.4 },
		[ARM_LZ] = { 7, 0.36 },
		[ARM_RX] = { 7, 0.4 },
		[ARM_RZ] = { 6.4, 0.36 },
		[NECK_X] = { 11, 0.5 },
		[NECK_Y] = { 9.5, 0.6 },
		[NECK_Z] = { 9, 0.5 },
		[NECK_IN] = { 15, 0.55 },
		[NECK_DOWN] = { 15, 0.55 },
		[NAPE_X] = { 10, 0.46 },
		[NAPE_Y] = { 8.5, 0.55 },
		[NAPE_Z] = { 8.5, 0.5 },
		[HEAD_X] = { 13, 0.46 },
		[HEAD_Y] = { 8, 0.55 },
		[HEAD_Z] = { 8, 0.46 },
		[JAW] = { 30, 0.6 },
		[LID] = { 24, 0.8 },
		[TAIL_X] = { 9, 0.3 },
		[TAIL_Y] = { 8, 0.3 },
		[STANCE] = { 16, 0.9 },
	} :: { [number]: { number } }
do
	RATE[channel], DAMP[channel] = told[1], told[2]
end
for _, side in { LEFT, RIGHT } do
	for channel, told in
		{
			[SWEEP_1] = { 13, 0.55 },
			[DIP_1] = { 13, 0.5 },
			[TWIST] = { 13, 0.6 },
			[SWEEP_2] = { 10.5, 0.45 },
			[DIP_2] = { 10, 0.42 },
			[SWEEP_3] = { 8.5, 0.36 },
			[DIP_3] = { 8, 0.34 },
			[FIN_X] = { 10, 0.42 },
			[FIN_Y] = { 10, 0.42 },
			[FIN_Z] = { 10, 0.42 },
			[FIN_END] = { 8, 0.34 },
		} :: { [number]: { number } }
	do
		RATE[side + channel], DAMP[side + channel] = told[1], told[2]
	end
end
-- The furthest a spring goes from nothing.
local MOST = table.create(CHANNELS, 70)
for channel, most in
	{
		[LIFT] = 1.4,
		[ASIDE] = 1.2,
		[NECK_IN] = 0.5,
		[NECK_DOWN] = 0.5,
		[DROP] = 0.42,
		[PITCH] = 34,
		[ROLL] = 27,
		[LEAD] = 24,
		[TORSO_ROLL] = 34,
		[TORSO_PITCH] = 30,
		[LID] = 30,
		[JAW] = 36,
		[STANCE] = 1.1,
		[ARM_LX] = 100,
		[ARM_LZ] = 130,
		[ARM_RX] = 100,
		[ARM_RZ] = 130,
	} :: { [number]: number }
do
	MOST[channel] = most
end
local STEP = 1 / 120

local Tune = {
	-- Its belly on the floor, and how high it rides, in studs.
	LIES = -0.055,
	RIDES = 0.5,
	-- A swell: how much of a stud it lifts, how many a second.
	SWELL = 0.24,
	SWELL_RATE = 0.62,
	-- A turn banks it this far, all of it from so many radians a second.
	BANK = 21,
	FULL_TURN = 2.1,
	-- It stands so long before it spins.
	SPIN_AFTER = 0.35,
	SPIN_WIND = 0.2,
	SPIN_LONG = 1.15,
	SPIN_BACK = -34,
	SETTLE_LONG = 0.95,
	SETTLE_TILT = 11,
	PATIENCE = 5,
	-- Side on: how far its rider stands turned on the move, and lying still.
	STANDS = 50,
	FACES = 24,
	HOP = 0.24,
}

-- The shell's worn plates in its own studs: the height of their inner ends, where those are, how steeply they climb outward.
local PLATE_Y, PLATE_Z, CLIMB = 12.2 / 8, 2.2 / 8, math.tan(math.rad(13))
local JOINT = CFrame.new(0, 5 / 8, 0)
local UNJOINT = JOINT:Inverse()

-- R6's own joints (Squad.luau): Torso, Head, Right Arm, Left Arm, Right Leg, Left Leg.
local frame = CFrame.new
local JOINTS = {
	{ frame(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), frame(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ frame(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), frame(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ frame(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), frame(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ frame(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), frame(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ frame(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), frame(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ frame(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), frame(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}
local IN, OUT = {}, {}
for index, joint in JOINTS do
	IN[index], OUT[index] = joint[1]:Inverse(), joint[2]
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Up over `rise`, down over `fall`, held `stay`: 0 to 1.
local function swell(t: number, rise: number, stay: number, fall: number): number
	if t <= 0 then return 0 end
	return smooth(t / rise) * (1 - smooth((t - rise - stay) / fall))
end

local function degrees(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- A flipper in the shell's own studs, the left one's: its three joints, and what of it can touch the floor (a place, the joint it hangs on).
local WING_JOINTS =
	{ Vector3.new(-11, 3.6, -9.4) / 8, Vector3.new(-18.6, 3.6, -12.1) / 8, Vector3.new(-27.4, 2.8, -7.4) / 8 }
local TOUCHES = {
	{ Vector3.new(-34.2, 0.7, 5.6) / 8 - WING_JOINTS[3], 3 },
	{ Vector3.new(-30.5, 1.4, -4) / 8 - WING_JOINTS[3], 3 },
	{ Vector3.new(-27, 1.8, -13.5) / 8 - WING_JOINTS[2], 2 },
	{ Vector3.new(-19.6, 2, -14.5) / 8 - WING_JOINTS[2], 2 },
}

-- What of the shell, its neck and its tail comes to the floor first, from the middle of where it stands.
local KEEL = {
	Vector3.new(0, 0.6, -2.15),
	Vector3.new(0, 0.64, 2.4),
	Vector3.new(2.25, 0.55, 0),
	Vector3.new(-2.25, 0.55, 0),
	Vector3.new(1.75, 0.58, 1.6),
	Vector3.new(-1.75, 0.58, 1.6),
	Vector3.new(0.85, 0.15, 1.3),
	Vector3.new(-0.85, 0.15, 1.3),
	Vector3.new(0.85, 0.15, -1.3),
	Vector3.new(-0.85, 0.15, -1.3),
	Vector3.new(0, 0.22, -2.1),
	Vector3.new(0, 0.26, 2.8),
}
local FIN_JOINT, FIN_TIP = Vector3.new(-7.6, 3.6, 12) / 8, Vector3.new(-6, -2.7, 10.8) / 8

function Motion.New(rig: any, stage: any): any
	local state: any = {
		Rig = rig,
		Stage = stage,
		At = table.create(CHANNELS, 0),
		Legs = {},
		Speed = table.create(CHANNELS, 0),
		Want = table.create(CHANNELS, 0),
		Base = CFrame.identity,
		Board = CFrame.identity,
		Floor = 0,
		IsNew = true,
		Go = 0,
		IsMoving = false,
		MovedAt = -9,
		StoodAt = 0,
		SurgeAt = -9,
		-- Its own turn on the spot, in degrees and degrees a second.
		Yaw = 0,
		YawSpeed = 0,
		SpinAt = -9,
		IsSpinning = false,
		HasSpun = true,
		SettleAt = -9,
		HopAt = -9,
		StrokeAt = -9,
		StrokeLong = 1,
		NextStroke = 0,
		Phase = 0,
		Tilt = 0,
		TipPitch = 0,
		TipRoll = 0,
		Swell = 0,
		JumpAt = -9,
		LandAt = -9,
		HitAt = -9,
		CoinAt = -9,
		BossAt = -9,
		HadBoss = false,
		CarveAt = -9,
		Bank = 0,
		Act = "",
		ActAt = -9,
		ActLong = 0,
		ActCount = 0,
		NextAct = 0.35,
		BlinkAt = 1,
		Random = Random.new(stage.Seed + 11),
	}
	state.At[LIFT], state.At[TORSO_YAW], state.At[LID] = Tune.LIES, Tune.STANDS, 6
	-- The names it poses, a side's with its spring's place and its sign.
	state.Sides = {
		{ "Flipper_L.1", "Flipper_L.2", "Flipper_L.3", "Fin_L.1", "Fin_L.2", LEFT, 1, "Lid_L" },
		{ "Flipper_R.1", "Flipper_R.2", "Flipper_R.3", "Fin_R.1", "Fin_R.2", RIGHT, -1, "Lid_R" },
	}
	-- A lid turns about the eye's own level line (the model's `blink`).
	local shut = rig.Poses.tucked["Lid_L"].Rotation
	local axis, angle = shut:ToAxisAngle()
	state.LidAxis = axis * math.sign(angle)
	state.Sea = water.New(stage, rig.Scale)
	return state
end

-- A stroke: reached ahead and up, pulled down and back, brought home high. (sweep, dip)
local function stroke(u: number): (number, number)
	if u <= 0 or u >= 1 then return 0, 0 end
	local reach = smooth(u / 0.34) * (1 - smooth((u - 0.34) / 0.3))
	local pull = smooth((u - 0.34) / 0.34) * (1 - smooth((u - 0.7) / 0.3))
	return -34 * reach + 30 * pull,
		-20 * reach + 13 * smooth((u - 0.3) / 0.22) * (1 - smooth((u - 0.55) / 0.2)) - 9 * pull
end

local function begin(state: any, act: string, long: number, clock: number)
	state.Act, state.ActAt, state.ActLong = act, clock, long
end

-- What happens, and when: the only place that starts anything.
local function direct(state: any, now: any, dt: number)
	local clock = now.Clock
	local beat = state.Stage.Beat
	local isRunning = now.Run > 0.3
	if isRunning and not state.IsMoving then
		state.IsMoving, state.MovedAt = true, clock
		beat("SurfOn", clock)
		-- Off again in the middle of a fight it has no time for a start.
		if clock - state.StoodAt > 0.5 and not now.InAir then
			state.SurgeAt = clock
			state.StrokeAt, state.StrokeLong = clock, 0.42
			state.Speed[PITCH] += 95
			state.Speed[TORSO_PITCH] += 110
			beat("Surge", clock + 0.12)
		end
		state.NextStroke = clock + 1.6
		if state.At[STANCE] > 0.3 then state.HopAt = clock end
		state.IsSpinning = false
	elseif not isRunning and state.IsMoving then
		state.IsMoving, state.StoodAt = false, clock
		state.HasSpun = clock - state.MovedAt < 0.8
		state.NextAct = clock + 2.6
		beat("SurfOff", clock)
		-- The nose digs in, its rider is thrown over the front foot.
		state.Speed[PITCH] -= 120
		state.Speed[TORSO_PITCH] -= 90
		state.Speed[LIFT] -= 2.2
	end
	if state.IsMoving then
		if clock > state.NextStroke and clock - state.SurgeAt > 1.2 then
			state.StrokeAt, state.StrokeLong = clock, state.Random:NextNumber(1.15, 1.45)
			state.NextStroke = clock + state.Random:NextNumber(2.1, 3.6)
		end
		if clock - state.SurgeAt > 0.36 and clock - state.SurgeAt - dt <= 0.36 then
			state.StrokeAt, state.StrokeLong = clock, 0.5
		end
	end

	-- The spin on the spot.
	if not state.IsMoving and not state.HasSpun and not now.InAir and clock - state.StoodAt >= Tune.SPIN_AFTER then
		state.HasSpun, state.IsSpinning, state.SpinAt, state.HopAt = true, true, clock, clock + 0.02
		state.NextAct = clock + 3.4
		beat("Spin", clock + Tune.SPIN_WIND)
	end
	if state.IsSpinning and clock - state.SpinAt >= Tune.SPIN_WIND + Tune.SPIN_LONG then
		state.IsSpinning, state.SettleAt, state.HopAt = false, clock, clock + 0.05
		beat("Settle", clock)
	end

	if now.Jumped then
		state.JumpAt, state.IsSpinning = clock, false
		if state.At[STANCE] > 0.3 then state.HopAt = clock end
		state.Speed[PITCH] += 330
		state.Speed[DROP] += 6
		state.Speed[TAIL_X] += 500
		beat("Ollie", clock)
	end
	if now.Landed then
		state.LandAt = clock
		state.Speed[LIFT] = -9
		state.Speed[DROP] += 6.5
		state.Speed[TORSO_PITCH] -= 60
		state.Speed[PITCH] *= 0.2
		beat("Splash", clock)
	end
	if now.WasHit and clock - state.HitAt > Tune.PATIENCE then
		state.HitAt = clock
		state.Speed[TORSO_ROLL] += 120
		state.Speed[ROLL] += 70
		state.Speed[LIFT] -= 2.5
		beat("Duck", clock)
	end
	if now.GotCoin and clock - state.CoinAt > Tune.PATIENCE and not state.IsSpinning and clock - state.HitAt > 0.8 then
		state.CoinAt = clock
		beat("Chomp", clock + 0.17)
	end
	if now.Boss > 0.2 and not state.HadBoss then state.BossAt = clock end
	state.HadBoss = now.Boss > 0.2

	-- A will of its own, once it has lain a while.
	local isBusy = state.IsMoving or state.IsSpinning or now.InAir or now.Boss > 0.05
	if isBusy then
		if state.Act ~= "" and clock - state.ActAt < state.ActLong then state.Act = "" end
		state.NextAct = math.max(state.NextAct, clock + 1.1)
	elseif clock > state.NextAct then
		state.ActCount += 1
		local turn = state.ActCount % 3
		if turn == 1 then
			begin(state, "Look", 1.95, clock)
		elseif turn == 2 then
			begin(state, "Yawn", 2.1, clock)
			beat("Yawn", clock + 0.3)
		else
			begin(state, "Scratch", 1.7, clock)
		end
		state.NextAct = clock + state.ActLong + state.Random:NextNumber(1.2, 2.6)
	end
	if clock > state.BlinkAt + 0.4 then state.BlinkAt = clock + state.Random:NextNumber(1.4, 4) end

	local bank = math.clamp(now.Turn / Tune.FULL_TURN, -1, 1)
	if math.abs(bank) > 0.45 and math.abs(state.Bank) <= 0.45 and clock - state.CarveAt > 0.6 then
		state.CarveAt = clock
		beat("Carve", clock)
	end
	state.Bank = bank
end

-- Where every spring wants to be this frame.
local function want(state: any, now: any, dt: number)
	local clock, to = now.Clock, state.Want
	local go, bank = state.Go, state.Bank * state.Go
	local still = 1 - go
	local lean = math.abs(bank)
	local air = if now.InAir then smooth((clock - state.JumpAt) / 0.16) else 0
	local up = if now.InAir then math.clamp(now.Rise / 22, -1, 1) else 0
	local top = air * (1 - up * up)

	-- The sea under it: waves come in sets, none as long or as high as the last.
	local wander = math.noise(clock * 0.31, 4.2)
	state.Phase += dt * 2 * math.pi * (Tune.SWELL_RATE + 0.3 * wander + 0.12 * go)
	local set = 0.55 + 1.1 * math.max(0, math.noise(clock * 0.42, 9.7) + 0.25)
	local wave = (math.sin(state.Phase) + 0.32 * math.sin(state.Phase * 1.73 + 1.1)) * set
	local before = state.Swell
	state.Swell = wave
	local climb = if dt > 0 then math.clamp((wave - before) / dt, -6, 6) else 0

	local settle = clock - state.SettleAt
	local tilt = if settle < Tune.SETTLE_LONG and not state.IsMoving
		then Tune.SETTLE_TILT * (1 - settle / Tune.SETTLE_LONG) ^ 1.3 * smooth(settle / 0.08)
		else 0
	-- As a coin's: the flatter it lies, the faster it goes round.
	local round = 11 * settle + 9 * settle * settle
	-- Quicker than its springs are: laid on the board as it is, and let go of softly.
	state.Tilt += (tilt - state.Tilt) * (1 - math.exp(-dt * 26))
	state.TipPitch, state.TipRoll = state.Tilt * math.sin(round), state.Tilt * math.cos(round)
	local spin = if state.IsSpinning then smooth((clock - state.SpinAt) / 0.15) else 0
	local breath = math.sin(clock * 1.7)

	local surge = clock - state.SurgeAt
	local rock = swell(surge, 0.12, 0.08, 0.3)
	local land = clock - state.LandAt
	local flop = swell(land, 0.05, 0.1, 0.3)
	local hit = clock - state.HitAt
	local duck = swell(hit, 0.07, 0.42, 0.45)
	local coin = clock - state.CoinAt
	local boss = now.Boss
	local stare = clock - state.BossAt
	local wide = boss * (1 - smooth((stare - 0.75) / 0.3))
	local bored = boss * smooth((stare - 0.75) / 0.3)

	local rides = Tune.LIES * still + go * (Tune.RIDES + Tune.SWELL * wave + 0.17 * lean) + 0.02 * breath * still
	to[LIFT] = if now.InAir
		then 0.35
		else rides - 0.32 * flop * go - 0.3 * duck * go + 0.1 * swell(surge, 0.1, 0.1, 0.3)
	to[PITCH] = go * climb * 2.7 + 8 * rock + air * (15 * math.max(up, 0) + 5 + 5 * math.min(up, 0)) - 4 * go * now.Boss
	to[ROLL] = Tune.BANK * bank + go * 2.2 * math.noise(clock * 0.8, 2.2)
	to[LEAD] = 11 * bank
	to[ASIDE] = 0

	-- Its rider.
	local stance = if state.IsSpinning then 1 else 0
	to[STANCE] = stance
	to[TORSO_YAW] = Tune.STANDS - 5 * lean + (Tune.FACES - Tune.STANDS) * stance
	to[TORSO_ROLL] = 28 * bank + 0.5 * (state.At[ROLL] - Tune.BANK * bank) + 3 * duck * math.sin(hit * 13)
	to[TORSO_PITCH] = 0.55 * state.At[PITCH]
		- 6 * go
		- go * climb * 1.7
		+ 13 * swell(surge, 0.1, 0.1, 0.22)
		- 13 * swell(surge - 0.3, 0.12, 0.1, 0.4)
		- 9 * air * up
		- 8 * flop
		- 3 * lean
	to[DROP] = 0.1 * go
		+ 0.09 * go * climb * 0.25
		+ 0.15 * lean
		+ 0.12 * air * (1 - top)
		- 0.1 * top
		+ 0.16 * flop
		+ 0.05 * spin
		+ 0.012 * breath * still
	local flail = swell(clock - state.HitAt, 0.08, 0.5, 0.35)
	local out = math.max(go, spin * 0.9, smooth(tilt / 4) * 0.8)
	to[ARM_LX] = -8 * go + 16 * bank - 10 * climb * go * 0.4 + 10 * top
	to[ARM_RX] = 8 * go + 16 * bank + 10 * climb * go * 0.4 - 10 * top
	to[ARM_LZ] = 8 + 52 * out - 34 * bank + 10 * wave * go + 34 * top + 26 * rock + 22 * flop
	to[ARM_RZ] = 8 + 48 * out + 34 * bank - 9 * wave * go + 34 * top + 20 * rock + 26 * flop
	to[ARM_RZ] += (24 - to[ARM_RZ]) * flail

	-- Its flippers.
	local sweep, dip = stroke((clock - state.StrokeAt) / state.StrokeLong)
	local pull = go * (1 - lean * 0.8) * (1 - air)
	local drag = math.clamp(-state.Speed[LIFT] * 3.2, -12, 12)
	for _, side in state.Sides do
		local s, sign = side[6], side[7]
		-- 1 on the inside of the turn, -1 on its outside.
		local inner = math.clamp(bank * sign, 0, 1)
		local outer = math.clamp(-bank * sign, 0, 1)
		local late = if sign > 0 then 0 else 0.07
		local wag = math.noise(clock * 0.9, 20 + s) * go
		to[s + SWEEP_1] = sweep * pull
			- 8 * inner
			- 10 * outer
			+ 5 * go
			- 12 * top
			- 24 * spin
			+ 10 * flop
			+ 34 * duck
			+ 6 * wag
		to[s + DIP_1] = dip * 0.6 * pull
			+ 3 * go
			- 7 * outer
			- 4 * inner
			- 6 * air * (0.5 + 0.5 * up)
			- 4 * top
			- 2 * spin
			+ drag * 0.4
		to[s + TWIST] = -0.12 * sweep * pull + 8 * inner
		to[s + SWEEP_2] = sweep * 0.55 * pull
			- 6 * inner
			- 4 * outer
			+ 6 * go * now.Run
			- 16 * spin
			+ 16 * flop
			+ 44 * duck
		to[s + DIP_2] = dip * 0.9 * pull
			+ 7 * go
			- 12 * inner
			- 34 * outer
			- 58 * top
			+ 10 * air * math.max(up, 0)
			- 9 * flop
			+ 5 * wag * 2
			+ drag
		to[s + SWEEP_3] = sweep * 0.7 * pull + 6 * go + 12 * flop + 34 * duck + 8 * wag
		to[s + DIP_3] = dip * 0.8 * pull
			+ 3 * go
			+ 5 * inner
			- 14 * outer
			- 26 * top
			+ 14 * air * math.max(up, 0)
			- 8 * flop
			+ drag * 1.4
		to[s + FIN_X] = -3 * go - 3 * top + 8 * flop * 0.5
		to[s + FIN_Y] = 10 * bank * sign + 7 * go * math.sin(state.Phase * 1.5 + late * 20)
		to[s + FIN_Z] = -7 * flop
		to[s + FIN_END] = -4 * go - 24 * top - 8 * go * math.sin(state.Phase * 1.5 - 0.9)
	end
	to[TAIL_X] = -3 * go - 6 * top + 2 * breath * still
	to[TAIL_Y] = -20 * bank + 10 * go * math.sin(state.Phase * 2.1)

	-- Its face. The neck and the head share a turn; it squints into the wind.
	local look = math.clamp(now.Gaze or 0, -40, 40) * 0.35 * still
	to[NECK_X] = 4 * go + 2 * breath * still - to[PITCH] * 0.3 + 6 * top
	to[NECK_Y] = 13 * bank + look * 0.4
	to[NECK_Z] = -6 * bank
	to[NECK_IN] = 0
	to[NECK_DOWN] = 0
	to[NAPE_X] = -8 * go - to[PITCH] * 0.3 + 6 * top - 1.5 * breath * still
	to[NAPE_Y] = 16 * bank + look * 0.6
	to[NAPE_Z] = -6 * bank
	to[HEAD_X] = -go * climb * 1.2
	to[HEAD_Y] = 5 * bank + 3 * go * wander
	to[HEAD_Z] = -tilt * math.cos(round) * 0.5
	to[JAW] = -24 * top - 13 * flop - 4 * rock
	local blink = swell(clock - state.BlinkAt, 0.09, 0.04, 0.17)
	to[LID] = 7 + 4 * go - 26 * top + 20 * blink + 14 * flop

	-- Spinning, its head is half in and its eyes are shut tight; then it peeks out, pleased.
	local hidden = math.max(spin, if settle < 1.4 and not state.IsMoving then 1 - smooth((settle - 0.55) / 0.4) else 0)
	local pleased = if state.IsMoving then 0 else swell(settle - 0.6, 0.35, 0.8, 0.5)
	hidden = math.max(hidden * (1 - boss), duck)
	to[NECK_IN] = 0.21 * hidden + 0.27 * duck
	to[NECK_DOWN] = (0.19 * hidden + 0.13 * duck) * (1 - 0.8 * flop)
	to[NAPE_X] += 11 * pleased - 3 * hidden
	to[HEAD_X] += -7 * pleased + 5 * pleased * math.sin(settle * 9)
	to[HEAD_Z] += 9 * pleased
	to[LID] += 15 * hidden * (1 - duck) + 9 * pleased - 20 * duck

	if coin < 1.7 then
		-- Up at it like a snake, shut on it, chewed with its eyes half closed.
		local lunge = swell(coin, 0.1, 0.07, 0.22)
		local chew = swell(coin - 0.3, 0.12, 0.8, 0.3)
		to[NECK_X] += 15 * lunge
		to[NAPE_X] += 20 * lunge + 4 * chew
		to[HEAD_X] += 13 * lunge + 4 * chew * math.sin(coin * 17)
		to[NECK_IN] -= 0.16 * lunge
		to[JAW] -= 32 * swell(coin, 0.09, 0.035, 0.05) + 9 * chew * math.max(0, math.sin(coin * 17))
		to[HEAD_Z] += 7 * chew * math.sin(coin * 8.5)
		to[LID] += -18 * lunge + 15 * chew
	end
	if boss > 0 then
		to[NECK_X] += 13 * wide + 5 * bored
		to[NAPE_X] += 15 * wide + 8 * bored
		to[HEAD_X] += -9 * wide - 10 * bored
		to[NECK_DOWN] -= 0.09 * wide
		to[HEAD_Z] += 10 * bored
		to[LID] += -30 * wide + 11 * bored
		to[JAW] -= 5 * wide
	end
	local act = clock - state.ActAt
	if state.Act == "Look" and act < state.ActLong then
		-- Round at the one on its back, over its left shoulder, a slow blink, a nod.
		local turned = swell(act, 0.5, 0.95, 0.5)
		-- Its neck goes round the shell's front, not through it.
		to[ASIDE] = turned
		to[NECK_X] += 10 * turned
		to[NECK_Y] += 34 * turned
		to[NAPE_X] += 14 * turned
		to[NAPE_Y] += 38 * turned
		to[HEAD_X] += 14 * turned + 6 * swell(act - 0.95, 0.12, 0, 0.25)
		to[HEAD_Y] += 13 * turned
		to[LID] += -10 * turned + 26 * swell(act - 0.72, 0.16, 0.1, 0.2)
	elseif state.Act == "Yawn" and act < state.ActLong then
		local gape = swell(act - 0.15, 0.55, 0.5, 0.35)
		to[NECK_X] += 11 * gape
		to[NAPE_X] += 15 * gape
		to[HEAD_X] += 12 * gape
		to[HEAD_Z] += 8 * gape * math.sin(act * 3)
		to[JAW] -= 33 * gape
		to[LID] += 20 * gape + 8 * swell(act - 1.3, 0.2, 0.2, 0.4)
		for _, side in state.Sides do
			to[side[6] + SWEEP_1] -= 16 * gape
			to[side[6] + SWEEP_2] -= 12 * gape
		end
	elseif state.Act == "Scratch" and act < state.ActLong then
		local busy = swell(act, 0.25, 1.0, 0.35)
		local rub = math.sin(act * 27)
		to[RIGHT + FIN_X] += 6 * busy
		to[RIGHT + FIN_Y] += -30 * busy + 11 * rub * busy
		to[RIGHT + FIN_Z] += -26 * busy
		to[RIGHT + FIN_END] += (18 * rub - 22) * busy
		to[ROLL] += 6.5 * busy + 1.6 * rub * busy
		to[LIFT] += 0.05 * busy
		to[NECK_Y] -= 12 * busy
		to[NAPE_Y] -= 15 * busy
		to[HEAD_Z] += 10 * busy
		to[LID] += 15 * busy
	end
end

-- Its turn on the spot: wound up, thrown round once, slowing; left off anywhere it goes home the short way, at the speed it had.
local function turnOnSpot(state: any, now: any, dt: number)
	local yaw: number = state.Yaw
	if state.IsSpinning then
		local t = now.Clock - state.SpinAt
		local at
		if t < Tune.SPIN_WIND then
			at = Tune.SPIN_BACK * smooth(t / Tune.SPIN_WIND)
		else
			local u = math.clamp((t - Tune.SPIN_WIND) / Tune.SPIN_LONG, 0, 1)
			local gone = 1 - (1 - u) ^ 2.1
			at = Tune.SPIN_BACK + (360 - Tune.SPIN_BACK) * gone * smooth(u / 0.12 + 0.35)
		end
		at *= -1
		if dt > 0 then state.YawSpeed = math.clamp((at - yaw) / dt, -900, 900) end
		state.Yaw = at
		return
	end
	-- Home is the nearest whole turn ahead of the way it goes.
	local home = 360 * math.round((yaw + state.YawSpeed * 0.12) / 360)
	local left = dt
	while left > 0 do
		local step = math.min(left, STEP)
		state.YawSpeed += (100 * (home - state.Yaw) - 2 * 0.62 * 10 * state.YawSpeed) * step
		state.Yaw += state.YawSpeed * step
		left -= step
	end
	if home ~= 0 and math.abs(state.Yaw - home) < 40 then
		state.Yaw -= home
	end
end

-- The top of the shell under a place on it (studs from its middle), and how it slopes there toward its front and back.
local function plate(x: number, z: number): (number, number)
	local across = 1 - smooth((math.abs(x) - 0.45) / 0.55)
	local along = math.abs(z)
	return PLATE_Y + 0.1 * (1 - across) + math.max(0, along - PLATE_Z) * CLIMB * across,
		math.sign(z) * CLIMB * across * smooth(along / 0.5)
end

function Motion.Body(state: any, transforms: { CFrame }, now: any): ({ CFrame }, CFrame)
	local dt = math.min(now.Dt, 1 / 30)
	local clock = now.Clock
	local _, yaw = now.Root:ToOrientation()
	local root = CFrame.new(now.Root.Position) * CFrame.Angles(0, yaw, 0)
	local base = root * CFrame.new(0, -3, 0)
	if not now.InAir then state.Floor = base.Y end
	state.Base = base
	direct(state, now, dt)
	state.Go += ((if state.IsMoving then 1 else 0) - state.Go) * (1 - math.exp(-dt * (if state.IsMoving then 7 else 9)))
	want(state, now, dt)
	turnOnSpot(state, now, dt)
	local at, speed, to = state.At, state.Speed, state.Want
	local left = dt
	while left > 1e-6 do
		local step = math.min(left, STEP)
		for channel = 1, CHANNELS do
			local rate = RATE[channel]
			local moved = speed[channel]
				+ (rate * rate * (to[channel] - at[channel]) - 2 * DAMP[channel] * rate * speed[channel]) * step
			local place, most = at[channel] + moved * step, MOST[channel]
			if place > most or place < -most then
				place, moved = math.clamp(place, -most, most), 0
			end
			speed[channel], at[channel] = moved, place
		end
		left -= step
	end
	-- The floor throws it back once.
	local low = if now.InAir then -9 else Tune.LIES - 0.02
	if at[LIFT] < low then
		at[LIFT] = low
		if speed[LIFT] < 0 then
			speed[LIFT] *= -0.42
		end
	end

	-- The board, as tipped, before its turn on the spot; then with it.
	local level = base
		* JOINT
		* CFrame.new(0, at[LIFT], 0)
		* CFrame.Angles(0, math.rad(at[LEAD]), 0)
		* CFrame.Angles(math.rad(at[PITCH] + state.TipPitch), 0, 0)
		* CFrame.Angles(0, 0, math.rad(at[ROLL] + state.TipRoll))
	local spun = CFrame.Angles(0, math.rad(state.Yaw), 0)
	-- No corner of it goes into the floor: tipped low it stands on that corner.
	local deep = 0
	for _, place in KEEL do
		deep = math.max(deep, state.Floor + Tune.LIES - 0.02 - (level * spun * UNJOINT * place).Y + 0.15 * 0.4)
	end
	if deep > 0 then level = CFrame.new(0, deep, 0) * level end
	state.Shell = (base * JOINT):ToObjectSpace(level * spun)
	state.Board = level * spun * UNJOINT
	local deck = level * UNJOINT

	-- The soles: apart on the two plates, or together while it goes round under them.
	local narrow = math.clamp(at[STANCE], 0, 1)
	local stands = math.rad(at[TORSO_YAW])
	local sin, cos = math.sin(stands), math.cos(stands)
	local reach = 0.5 * sin + 0.45 * (1 - narrow)
	local hop = clock - state.HopAt
	local legs = state.Legs
	local middle = Vector3.zero
	for side = -1, 1, 2 do
		-- The left foot is ahead (side -1): the body stands turned to its right.
		local x, z = 0.5 * cos * side, reach * side
		local on = spun:PointToObjectSpace(Vector3.new(x, 0, z))
		local high, slope = plate(on.X, on.Z)
		local normal = spun:VectorToWorldSpace(Vector3.new(0, 1, -slope).Unit)
		local late = hop - (if side < 0 then 0 else 0.04)
		local lifted = Tune.HOP * math.max(0, math.sin(math.pi * math.clamp(late / 0.26, 0, 1)))
		local toe = -(stands + math.rad(if side < 0 then -6 else 10) * (1 - narrow))
		local ahead = Vector3.new(-math.sin(toe), 0, -math.cos(toe))
		local right = ahead:Cross(normal).Unit
		local sole = CFrame.fromMatrix(Vector3.new(x, high + 0.1 * narrow, z) + normal * (lifted - 0.02), right, normal)
		local leg = deck * sole * CFrame.new(0, 1, 0)
		legs[side] = leg
		middle += (leg * CFrame.new(0, 1, 0)).Position / 2
	end
	-- The trunk over them, turned side on, leaning on its own springs in the level world.
	local leans = CFrame.Angles(0, yaw, 0) * degrees(at[TORSO_PITCH], 0, at[TORSO_ROLL])
	-- Bent at the hips it sits down into them, or they would gape.
	local bent = math.sqrt(math.max(0, 1 - leans.UpVector:Dot(deck.UpVector) ^ 2))
	local torso = CFrame.new(middle)
		* leans
		* CFrame.Angles(0, -stands, 0)
		* CFrame.new(0, 1 - math.clamp(at[DROP] + 0.55 * bent + 0.04, -0.02, 0.5), 0)
	state.Torso = torso
	local out = state.Out or table.create(6, CFrame.identity)
	state.Out = out
	out[1] = IN[1] * root:ToObjectSpace(torso) * OUT[1]
	-- Its face is the player's own look, whatever the trunk does.
	local looked = JOINTS[2][1].Rotation * transforms[2].Rotation * JOINTS[2][1].Rotation:Inverse()
	local face = torso.Rotation:Inverse()
		* CFrame.Angles(0, yaw, 0)
		* degrees(at[TORSO_PITCH] * 0.35, 0, at[TORSO_ROLL] * 0.45)
		* looked
	out[2] = IN[2] * CFrame.new(0, 1, 0) * face * CFrame.new(0, 0.5, 0) * OUT[2]
	-- The windmill of the arm behind: once round, thrown.
	local spinArm = 0
	local hit = clock - state.HitAt
	if hit < 0.8 then
		local u = math.clamp(hit / 0.8, 0, 1)
		spinArm = 360 * (0.6 * smooth(u) + 0.4 * (1 - (1 - u) ^ 2))
	end
	local loose = if now.IsArmed then 0 else 1
	local armR = CFrame.new(1, 0.5, 0) * degrees(at[ARM_RX] + spinArm, 0, at[ARM_RZ]) * CFrame.new(0.5, -0.5, 0)
	local armL = CFrame.new(-1, 0.5, 0) * degrees(at[ARM_LX], 0, -at[ARM_LZ]) * CFrame.new(-0.5, -0.5, 0)
	out[3] = transforms[3]:Lerp(IN[3] * armR * OUT[3], loose)
	out[4] = transforms[4]:Lerp(IN[4] * armL * OUT[4], loose)
	out[5] = IN[5] * torso:ToObjectSpace(legs[1]) * OUT[5]
	out[6] = IN[6] * torso:ToObjectSpace(legs[-1]) * OUT[6]
	state.IsNew = false
	return out, root
end

function Motion.Step(state: any, _now: any)
	local rig, at = state.Rig, state.At
	local aside = at[ASIDE]
	Rig.Set(rig, "Shell", state.Shell)
	Rig.Set(
		rig,
		"Neck.1",
		CFrame.new(-0.27 * aside, 0.03 * aside - at[NECK_DOWN] * 0.25, at[NECK_IN] * 0.6 - 0.2 * aside)
			* degrees(at[NECK_X], at[NECK_Y], at[NECK_Z])
	)
	Rig.Set(
		rig,
		"Neck.2",
		CFrame.new(-0.08 * aside, 0.14 * aside - at[NECK_DOWN], at[NECK_IN] * 0.4 - 0.08 * aside)
			* degrees(at[NAPE_X], at[NAPE_Y], at[NAPE_Z])
	)
	Rig.Set(
		rig,
		"TurtleHead",
		CFrame.new(-0.12 * aside, 0.12 * aside, -0.2 * aside) * degrees(at[HEAD_X], at[HEAD_Y], at[HEAD_Z])
	)
	Rig.Set(rig, "Jaw", degrees(math.min(at[JAW], 0), 0, 0))
	Rig.Set(rig, "Tail", degrees(at[TAIL_X] * 0.5, at[TAIL_Y], 0))
	local lid = math.rad(math.clamp(at[LID], -24, 22))
	local axis: Vector3 = state.LidAxis
	local shell = state.Base:ToObjectSpace(state.Board)
	local floor = state.Floor - state.Base.Y + 0.02
	for _, side in state.Sides do
		local s, sign = side[6], side[7]
		local mirror = Vector3.new(sign, 1, 1)
		local first = degrees(at[s + TWIST], sign * at[s + SWEEP_1], sign * math.max(at[s + DIP_1], -5))
		local shoulder = shell
			* CFrame.new(WING_JOINTS[1] * mirror)
			* first
			* CFrame.new((WING_JOINTS[2] - WING_JOINTS[1]) * mirror)
		-- What would go into the floor lies on it: the elbow gives, then the tip.
		local give, bend = 0, 0
		local second, third
		for _ = 1, 5 do
			second = degrees(0, sign * at[s + SWEEP_2], sign * (at[s + DIP_2] - give))
			third = degrees(0, sign * at[s + SWEEP_3], sign * (at[s + DIP_3] - bend))
			local elbow = shoulder * second
			local wrist = elbow * CFrame.new((WING_JOINTS[3] - WING_JOINTS[2]) * mirror) * third
			for _, touch in TOUCHES do
				local under = floor - ((if touch[2] == 3 then wrist else elbow) * (touch[1] * mirror)).Y
				if under <= 0 then continue end
				if touch[2] == 3 then
					give += under * 13
					bend += under * 16
				else
					give += under * 34
				end
			end
		end
		Rig.Set(rig, side[1], first)
		Rig.Set(rig, side[2], second)
		Rig.Set(rig, side[3], third)
		local lifted = at[s + FIN_X]
		for _ = 1, 2 do
			local tip = shell
				* CFrame.new(FIN_JOINT * mirror)
				* degrees(lifted, sign * at[s + FIN_Y], sign * at[s + FIN_Z])
				* (FIN_TIP * mirror)
			lifted -= math.max(0, floor - tip.Y) * 40
		end
		Rig.Set(rig, side[4], degrees(lifted, sign * at[s + FIN_Y], sign * at[s + FIN_Z]))
		Rig.Set(rig, side[5], degrees(at[s + FIN_END], 0, 0))
		Rig.Set(
			rig,
			side[8],
			CFrame.fromAxisAngle(if sign > 0 then axis else Vector3.new(axis.X, -axis.Y, -axis.Z), lid)
		)
	end
end

function Motion.After(state: any, now: any)
	if state.Sea then water.Step(state.Sea, state, now, state.At[ROLL] / Tune.BANK, state.At[PITCH]) end
end

return Motion
