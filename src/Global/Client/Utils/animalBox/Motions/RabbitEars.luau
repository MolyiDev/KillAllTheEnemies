-- The Rabbit Ears: two long soft levers, each joint a spring that the one under it drags along, so every move travels up and the tip comes
-- last. The bent one is heavier and later, and its end swings by itself about its fold. On top of that a will: they listen in turn, perk at
-- a coin, lie flat at a hit (one comes up to look first), and stand trembling before a boss.
local Rig = require(script.Parent.Parent.Rig)

local Motion = {}

local STEP = 1 / 120
-- How much of the joint under it a joint is dragged by: what makes the tip whip.
local DRAG = 0.42

type TLever = {
	Names: { string },
	-- Radians a second and share of critical, root to tip.
	Quick: { number },
	Damp: { number },
	Pitch: { number },
	PitchSpeed: { number },
	Roll: { number },
	RollSpeed: { number },
	-- How far its bend is open, a joint (the bent ear only).
	Fold: { number },
	FoldSpeed: { number },
	Twist: number,
	TwistSpeed: number,
	-- What it listens to: how far it turns, from when, how long.
	Turned: number,
	TurnAt: number,
	TurnFor: number,
	Side: number,
	-- How far it goes back: the bent one less, or its end stands up behind it (a hook) and points ahead (a beak).
	Gives: number,
	-- A foot's jolt on its way to it, and which foot.
	JoltAt: number,
	JoltSide: number,
	-- When it comes up again after a hit.
	Up: number,
}

-- Degrees a joint, root to tip; the bent ear's last three are past its fold, where the fold does the work.
local RUN = { 11, 8, 9, 9, 4 }
local PRESSED = { 9, 8, 9, 9, 3 }
local FALLING = { -5, -6, -7, -9, 0 }
local LANDING = { 13, 14, 14, 13, 2 }
local LANDING_OUT = { 9, 7, 4, 2, 0 }
local FLAT = { 33, 20, 15, 11, 3 }
local PERK = { -5, -4, -5, -6, 0 }
local BOSS = { -4, -3, -3, -3, 0 }
local THROWN = { 2.4, 3.2, 4.4, 5.4, 4 }
local FOLD_FALL = { 0, 0, 34, 29, 30 }
local FOLD_LAND = { 0, 0, -6, -8, -10 }
local FOLD_PERK = { 0, 0, 22, 18, 12 }
local FOLD_BOSS = { 0, 0, 32, 28, 16 }
-- The wind of a run lays the end against the ear (open, it is a beak from the side).
local FOLD_RUN = { 0, 0, -4, -7, -9 }
local MOST, FOLD_LEAST, FOLD_MOST = 46, -15, 40

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- 0 to 1 and back: up over `rise`, held, down over `fall` seconds.
local function swell(age: number, rise: number, held: number, fall: number): number
	if age < 0 then return 0 end
	return smooth(age / rise) * (1 - smooth((age - rise - held) / fall))
end

local function lever(
	name: string,
	joints: number,
	quick: { number },
	damp: { number },
	side: number,
	gives: number
): TLever
	local names = {}
	for index = 1, joints do
		names[index] = `{name}.{index}`
	end
	return {
		Names = names,
		Quick = quick,
		Damp = damp,
		Pitch = table.create(joints, 0),
		PitchSpeed = table.create(joints, 0),
		Roll = table.create(joints, 0),
		RollSpeed = table.create(joints, 0),
		Fold = table.create(joints, 0),
		FoldSpeed = table.create(joints, 0),
		Twist = 0,
		TwistSpeed = 0,
		Turned = 0,
		TurnAt = -9,
		TurnFor = 0,
		Side = side,
		Gives = gives,
		JoltAt = math.huge,
		JoltSide = 1,
		Up = -9,
	}
end

function Motion.New(rig: any, stage: any)
	local axis = rig.Poses.fall["Ear_R.3"]:ToAxisAngle()
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 11),
		Tall = lever("Ear_L", 4, { 17, 14.5, 12, 10 }, { 0.40, 0.36, 0.33, 0.32 }, 1, 1),
		Bent = lever("Ear_R", 5, { 13.5, 12, 11, 9.5, 8 }, { 0.42, 0.38, 0.36, 0.30, 0.26 }, -1, 0.5),
		-- The way the bend opens, in the ear's own frame.
		Opens = axis,
		Left = 0,
		Heading = nil :: number?,
		Swing = 0,
		PerkAt = -9,
		LandAt = -9,
		HitAt = -9,
		-- In a wave coins and blows never stop: each is answered once in a while, from then on.
		NextPerk = 0,
		NextFlat = 0,
		Slapped = true,
		Bossed = false,
		NextListen = 0.35,
		IsTallNext = true,
		NextFlick = 1.9,
		Foot = 1,
	}
end

-- An ear turns like a dish to something it heard.
local function listen(state: any, ear: TLever, clock: number)
	local random: Random = state.Random
	-- Out to its own side, as often as not right round behind.
	ear.Turned = ear.Side
		* (if random:NextNumber() < 0.6 then random:NextNumber(48, 66) else -random:NextNumber(30, 40))
	ear.TurnAt, ear.TurnFor = clock, random:NextNumber(0.45, 0.95)
	state.Stage.Beat("Listen", clock)
end

local function kick(ear: TLever, pitch: number, roll: number, fold: number)
	pitch *= if ear.Gives < 1 then 0.65 else 1
	ear.PitchSpeed[1] += pitch
	ear.PitchSpeed[2] += pitch * 0.5
	ear.RollSpeed[1] += roll
	if #ear.Names > 4 then
		ear.FoldSpeed[3] += fold * 0.4
		ear.FoldSpeed[4] += fold * 0.7
		ear.FoldSpeed[5] += fold
	end
end

-- One fixed step of an ear's joints toward what is asked of it.
local function settle(
	ear: TLever,
	clock: number,
	run: number,
	pressed: number,
	falling: number,
	landing: number,
	flat: number,
	perk: number,
	boss: number,
	thrown: number
)
	local count = #ear.Names
	local isBent = count > 4
	local before, beforeRoll, beforeFold = 0, 0, 0
	local free = (1 - flat) * (1 - boss)
	local streams = run * free * (1 - 0.8 * perk) * (1 - falling)
	for index = 1, count do
		local quick, damp = ear.Quick[index], ear.Damp[index]
		-- The wind of a run never holds still.
		local gust = math.noise(clock * 2.3, index * 0.35 + ear.Side * 7) * 9 * streams * (index / count)
		local breath = math.noise(clock * 0.55, 3.7 + ear.Side) * 3.2 * (1 - run) * free
		local pitch = (RUN[index] * streams + PRESSED[index] * pressed * free + LANDING[index] * landing * free)
				* ear.Gives
			+ FLAT[index] * flat * math.min(1, ear.Gives + 0.25)
			+ FALLING[index] * falling * free
			+ PERK[index] * perk * free
			+ BOSS[index] * boss
			+ gust
			+ breath
		local roll = LANDING_OUT[index] * ear.Side * landing * free
			- THROWN[index] * thrown
			- 3 * ear.Side * flat
			- 2.6 * ear.Side * boss
			+ math.noise(clock * 0.45, 9.1 + ear.Side * 2) * 2.4 * free
		local pull = quick * quick * (pitch - ear.Pitch[index])
			- 2 * damp * quick * ear.PitchSpeed[index]
			- DRAG * before
		ear.PitchSpeed[index] += pull * STEP
		ear.Pitch[index] = math.clamp(ear.Pitch[index] + ear.PitchSpeed[index] * STEP, -MOST, MOST)
		before = pull
		pull = quick * quick * (roll - ear.Roll[index]) - 2 * damp * quick * ear.RollSpeed[index] - DRAG * beforeRoll
		ear.RollSpeed[index] += pull * STEP
		ear.Roll[index] = math.clamp(ear.Roll[index] + ear.RollSpeed[index] * STEP, -MOST, MOST)
		beforeRoll = pull
		if not isBent or index < 3 then continue end
		local open = FOLD_FALL[index] * falling
			+ FOLD_LAND[index] * landing
			+ FOLD_PERK[index] * perk * free
			+ FOLD_BOSS[index] * boss
			+ FOLD_RUN[index] * streams
			- 8 * flat
			+ gust * 1.5
			+ math.noise(clock * 0.6, 21.3) * 5 * free
		pull = quick * quick * (open - ear.Fold[index]) - 2 * damp * quick * ear.FoldSpeed[index] - DRAG * beforeFold
		-- The whole ear thrown back leaves its end behind.
		pull += 0.05 * ear.PitchSpeed[1] * quick
		ear.FoldSpeed[index] += pull * STEP
		local at = ear.Fold[index] + ear.FoldSpeed[index] * STEP
		if at < FOLD_LEAST or at > FOLD_MOST then
			ear.FoldSpeed[index] *= -0.2
		end
		ear.Fold[index] = math.clamp(at, FOLD_LEAST, FOLD_MOST)
		beforeFold = pull
	end
	local turn = ear.Turned * swell(clock - ear.TurnAt, 0.13, ear.TurnFor, 0.3) * free * (1 - run) * (1 - perk)
	ear.TwistSpeed += (260 * (turn - ear.Twist) - 17 * ear.TwistSpeed) * STEP
	ear.Twist = math.clamp(ear.Twist + ear.TwistSpeed * STEP, -80, 80)
end

local function draw(state: any, ear: TLever, clock: number, boss: number)
	local rig = state.Rig
	for index, name in ear.Names do
		-- A tremble: quick and small, more of it toward the tip, its size never still.
		local shake = boss * (0.6 + 0.4 * math.noise(clock * 5, ear.Side * 3)) * index
		local pitch = ear.Pitch[index] + shake * 0.75 * math.sin(clock * 96 + ear.Side + index * 0.8)
		local roll = ear.Roll[index] + shake * 0.85 * math.sin(clock * 83 + ear.Side * 2 + index)
		local twist = if index == 1 then ear.Twist * 0.75 elseif index == 2 then ear.Twist * 0.25 else 0
		local turned = CFrame.Angles(math.rad(pitch), math.rad(twist), math.rad(roll))
		if ear.Fold[index] ~= 0 then turned = CFrame.fromAxisAngle(state.Opens, math.rad(ear.Fold[index])) * turned end
		Rig.Set(rig, name, turned)
	end
end

function Motion.Step(state: any, now: any)
	local clock: number, dt: number = now.Clock, now.Dt
	local tall: TLever, bent: TLever = state.Tall, state.Bent
	local beat = state.Stage.Beat

	-- How fast the head itself turns: a turn of the body and a look are one thing to an ear.
	local look: Vector3 = now.Limbs.Head.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	if dt > 1e-4 then
		local was = state.Heading or heading
		local rate = math.clamp(((heading - was + math.pi) % (2 * math.pi) - math.pi) / dt, -7, 7)
		state.Swing += (rate - state.Swing) * (1 - math.exp(-dt * 14))
		state.Heading = heading
	end

	if now.Stepped and now.Run > 0.3 then
		state.Foot = -state.Foot
		tall.JoltAt, bent.JoltAt = clock, clock + 0.055
		tall.JoltSide, bent.JoltSide = state.Foot, state.Foot
	end
	for _, ear in { tall, bent } do
		if clock < ear.JoltAt then continue end
		ear.JoltAt = math.huge
		-- Pinned flat, a foot barely shakes it.
		local size = now.Run * state.Random:NextNumber(0.8, 1.15) * (if clock < ear.Up then 0.35 else 1)
		kick(ear, 480 * size, 170 * ear.JoltSide * size, -380 * size)
	end
	if now.Jumped then
		-- The body goes, the ears stay.
		kick(tall, 240, 0, 0)
		kick(bent, 190, 0, -260)
	end
	if now.Landed then
		state.LandAt, state.Slapped = clock, false
		kick(tall, 200, 90, 0)
		kick(bent, 150, -50, -300)
	end
	if not state.Slapped and clock - state.LandAt > 0.07 then
		state.Slapped = true
		beat("Slap", clock)
	end
	if now.GotCoin then
		if clock >= state.NextPerk then
			-- A dip first, then up.
			state.NextPerk = clock + state.Random:NextNumber(4, 6)
			state.PerkAt = clock
			state.NextListen = math.max(state.NextListen, clock + 1.6)
			kick(tall, 60, 0, 0)
			kick(bent, 50, 0, 210)
			beat("Perk", clock)
		else
			kick(bent, 0, 0, 90)
		end
	end
	if now.WasHit and clock < state.NextFlat then
		kick(tall, 70, 0, 0)
	elseif now.WasHit then
		state.NextFlat = clock + state.Random:NextNumber(4, 6)
		state.HitAt = clock
		tall.Up = clock + 0.62
		bent.Up = clock + 1.12
		kick(tall, 420, 40, 0)
		kick(bent, 330, -40, -300)
		beat("Flat", clock)
	end
	local isBoss = now.Boss > 0.05
	if isBoss and not state.Bossed then
		kick(tall, -260, 0, 0)
		kick(bent, -200, 0, 420)
		beat("Perk", clock)
	end
	state.Bossed = isBoss

	local isIdle = now.Run < 0.05 and not now.InAir and not isBoss and clock > bent.Up + 0.3
	if not isIdle then
		state.NextListen = math.max(state.NextListen, clock + 0.55)
	elseif clock >= state.NextListen then
		listen(state, if state.IsTallNext then tall else bent, clock)
		-- One, then soon the other, then a pause.
		state.NextListen = clock
			+ (if state.IsTallNext then state.Random:NextNumber(0.5, 0.8) else state.Random:NextNumber(1.6, 3.6))
		state.IsTallNext = not state.IsTallNext
	end
	if isIdle and clock >= state.NextFlick then
		-- A fly at the bent one's end.
		state.NextFlick = clock + state.Random:NextNumber(2.2, 5)
		bent.FoldSpeed[5] += 520
		bent.FoldSpeed[4] += 240
	end

	local perkAge = clock - state.PerkAt - 0.04
	local perk = swell(perkAge, 0.07, 0.26, 0.4)
	local latePerk = swell(perkAge - 0.06, 0.09, 0.26, 0.5)
	local pressed = if now.InAir then math.clamp(now.Rise / 24, 0, 1) else 0
	local falling = if now.InAir then smooth(math.clamp((4 - now.Rise) / 18, 0, 1)) else 0
	local landAge = clock - state.LandAt
	local landing = if landAge >= 0 then swell(landAge, 0.03, 0.06, 0.2) else 0
	local lateLanding = if landAge >= 0 then swell(landAge - 0.04, 0.04, 0.07, 0.26) else 0
	local hitAge = clock - state.HitAt
	local flat = smooth(hitAge / 0.06) * (1 - smooth((clock - tall.Up) / 0.22))
	local lateFlat = smooth(hitAge / 0.08) * (1 - smooth((clock - bent.Up) / 0.34))
	if clock - dt < tall.Up and clock >= tall.Up and tall.Up > 0 then listen(state, tall, clock) end

	state.Left = math.min(state.Left + dt, 0.1)
	while state.Left >= STEP do
		state.Left -= STEP
		settle(tall, clock, now.Run, pressed, falling, landing, flat, perk, now.Boss, state.Swing)
		settle(bent, clock, now.Run, pressed, falling, lateLanding, lateFlat, latePerk, now.Boss, state.Swing)
	end
	draw(state, tall, clock, now.Boss)
	draw(state, bent, clock, now.Boss)
end

return Motion
