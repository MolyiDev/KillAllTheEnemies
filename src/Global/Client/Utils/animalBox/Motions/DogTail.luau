-- The Dog Tail: it is there to be wagged. The root alone is driven, side to side; every length after it hangs on a spring from the one
-- before, so the tip is late and whips past. How fast and how wide goes by its mood, and no two swings are the same: each takes a width, a
-- rate and a middle of its own. On top of the wag its carriage: up, tucked, level like a pointer's, thrown by a jump. It is a sickle, and
-- stays one: nothing it does straightens it out.
local Rig = require(script.Parent.Parent.Rig)

local Motion = {}

local STEP = 1 / 240
local COUNT = 5
-- Radians a second and share of critical, root to tip: the swing's springs, each length after the one before it...
local QUICK = { 62, 36, 31, 27, 24 }
local DAMP = { 0.9, 0.46, 0.4, 0.36, 0.34 }
-- ... and the carriage's.
local CARRY_QUICK = { 21, 19, 17, 15, 14 }
local CARRY_DAMP = { 0.62, 0.56, 0.5, 0.46, 0.42 }
-- Degrees a length may stand off the one before it.
local MOST = { 62, 30, 30, 36, 44 }
-- ... and how far the other way, against its curve: hardly.
local AGAINST = { 62, 16, 8, 7, 8 }
-- An answer to a coin or to a hit is given once in so long.
local COIN_REST, HIT_REST = 5, 5
-- How long it stays tucked, then how long its first small wags last.
local TUCKED, CAREFUL = 0.62, 1.0
local FRANTIC = 1.05

local TAU = math.pi * 2

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- 0 to 1 and back: up over `rise`, held, down over `fall` seconds.
local function swell(age: number, rise: number, held: number, fall: number): number
	if age < 0 then return 0 end
	return smooth(age / rise) * (1 - smooth((age - rise - held) / fall))
end

-- A pose of each length after the wedge at its foot, in degrees: lifted, turned, leant.
local function shape(rig: any, name: string): { Vector3 }
	local made = {}
	for index = 1, COUNT do
		local x, y, z = rig.Poses[name][`Tail.{index + 1}`]:ToEulerAnglesXYZ()
		made[index] = Vector3.new(math.deg(x), math.deg(y), math.deg(z))
	end
	return made
end

function Motion.New(rig: any, stage: any)
	local names = {}
	for index = 1, COUNT do
		names[index] = `Tail.{index + 1}`
	end
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 9),
		Names = names,
		Tuck = shape(rig, "tucked"),
		Point = shape(rig, "pointing"),
		Sink = shape(rig, "sinking"),
		Thrown = shape(rig, "thrown_down"),
		Flung = shape(rig, "flung_up"),
		-- Where each length stands to a side (its own, not over the one before), and how it is carried over the one before.
		Swing = table.create(COUNT, 0),
		SwingSpeed = table.create(COUNT, 0),
		Carry = table.create(COUNT, 0),
		CarrySpeed = table.create(COUNT, 0),
		-- What its carriage is asked to be this frame.
		Pose = table.create(COUNT, Vector3.zero),
		Turned = table.create(COUNT, 0),
		Lean = table.create(COUNT, 0),
		-- How low a boss has brought it.
		Sunk = 0,
		Left = 0,
		-- The wag: where in its swing it is, and what this half swing is like.
		Phase = 0,
		Half = 0,
		Wide = 1,
		Fast = 1,
		Middle = 0,
		MiddleWant = 0,
		Rate = 1.4,
		Width = 0,
		-- Standing, it warms up, stops and starts.
		Joy = 0.25,
		JoyWant = 0.75,
		IsStill = false,
		NextMood = 1.9,
		Look = 0,
		LookedAt = -9,
		Heard = 0,
		CoinAt = -99,
		HitAt = -99,
		Foot = 1,
	}
end

-- The next half swing: a width, a rate and a middle of its own.
local function half(state: any, clock: number, isBig: boolean)
	local random: Random = state.Random
	state.Wide = random:NextNumber(0.74, 1.2)
	state.Fast = random:NextNumber(0.86, 1.16)
	state.MiddleWant = random:NextNumber(-5, 5)
	if not isBig then return end
	state.Heard -= 1
	if state.Heard <= 0 then
		state.Heard = random:NextInteger(2, 3)
		state.Stage.Beat("Wag", clock)
	end
end

function Motion.Step(state: any, now: any)
	local clock: number, dt: number = now.Clock, now.Dt
	local random: Random = state.Random
	local beat = state.Stage.Beat
	local swing: { number }, swingSpeed: { number } = state.Swing, state.SwingSpeed
	local carry: { number }, carrySpeed: { number } = state.Carry, state.CarrySpeed

	if now.WasHit and clock - state.HitAt > HIT_REST then
		state.HitAt = clock
		beat("Tuck", clock)
	end
	local hitAge = clock - state.HitAt
	if now.GotCoin and clock - state.CoinAt > COIN_REST and hitAge > TUCKED + 0.3 then
		state.CoinAt = clock
		beat("Thump", clock)
	end
	local coinAge = clock - state.CoinAt
	if now.Stepped and now.Run > 0.3 then
		state.Foot = -state.Foot
		carrySpeed[1] += 95 * now.Run
		carrySpeed[2] += 60 * now.Run
	end
	if now.Jumped then
		-- The body leaves and the tail has not heard yet.
		carrySpeed[1] += 260
		carrySpeed[2] += 220
	end
	if now.Landed then
		for index = 1, COUNT do
			carrySpeed[index] += 210 + 30 * index
		end
	end

	local tuck = swell(hitAge, 0.07, TUCKED - 0.07, 0.5)
	-- After the beat it is still low, and tries.
	local stays = swell(hitAge - TUCKED + 0.3, 0.3, CAREFUL - 0.1, 0.45)
	local careful = stays * (1 - tuck)
	local boss = smooth(now.Boss * 1.5) * (1 - tuck)
	state.Sunk = if boss > 0.05 then math.min(state.Sunk + dt / 1.7, 1) else math.max(state.Sunk - dt * 2, 0)
	local sunk = boss * smooth(state.Sunk)
	local pointing = boss - sunk
	local frantic = swell(coinAge, 0.07, FRANTIC, 0.5) * (1 - tuck) * (1 - 0.8 * boss)
	local up = if now.InAir then smooth((-now.Rise + 4) / 18) else 0
	local down = if now.InAir then smooth((now.Rise + 2) / 20) else 0
	local run = now.Run

	-- Standing it warms up, stops, thinks, starts again.
	if clock >= state.NextMood then
		state.IsStill = not state.IsStill
		if state.IsStill then
			state.JoyWant = 0
			state.NextMood = clock + random:NextNumber(0.35, 0.8)
		else
			state.Joy = 0.2
			state.JoyWant = random:NextNumber(0.6, 1)
			state.NextMood = clock + random:NextNumber(2.2, 4.2)
		end
	end
	state.Joy += (state.JoyWant - state.Joy) * (1 - math.exp(-dt * (if state.IsStill then 9 else 1.1)))
	-- Glad again after a fright: straight into it.
	if hitAge > TUCKED + CAREFUL and hitAge - dt <= TUCKED + CAREFUL then
		state.IsStill, state.Joy, state.JoyWant = false, 0.8, 1
		state.NextMood = clock + random:NextNumber(2.4, 3.6)
	end

	-- It wags to the side its owner looks to first, and stays a little that way.
	local look = math.clamp(now.Gaze / 24, -1, 1)
	if math.abs(look) > 0.25 and math.abs(state.Look) <= 0.25 and clock - state.LookedAt > 1 and run < 0.3 then
		state.LookedAt = clock
		state.Phase = if look > 0 then 0 else math.pi
		state.Half = if look > 0 then 0 else 1
		state.Wide, state.Fast = 1.2, 1.1
		state.IsStill = false
		state.Joy, state.JoyWant = math.max(state.Joy, 0.6), 1
		state.NextMood = clock + random:NextNumber(1.6, 2.4)
	end
	state.Look = look

	local rate = 1.25 + 1.5 * state.Joy
	local width = 3 + 27 * state.Joy
	rate += (3.1 - rate) * run
	width += (25 - width) * run
	rate += (2.5 - rate) * careful
	width += (15 - width) * careful
	rate += (4.7 - rate) * frantic
	width += (47 - width) * frantic
	width *= (1 - tuck) * (1 - 0.96 * boss) * (1 - 0.55 * math.max(up, down))
	state.Rate += (rate - state.Rate) * (1 - math.exp(-dt * 11))
	state.Width += (width - state.Width) * (1 - math.exp(-dt * (if width < state.Width then 16 else 9)))
	state.Phase += dt * TAU * state.Rate * state.Fast
	local halves = math.floor((state.Phase + math.pi / 2) / math.pi)
	if halves ~= state.Half then
		state.Half = halves
		half(state, clock, state.Width > 17 and frantic < 0.3)
	end
	state.Middle += (state.MiddleWant - state.Middle) * (1 - math.exp(-dt * 6))
	-- A turn leaves the tail behind.
	local steer = math.clamp(now.Turn * 11, -30, 30)

	local wave = math.sin(state.Phase)
	-- On a run the legs swing back to where it hides.
	-- On a run the legs swing back to where it hides.
	local low = math.max(tuck * (1 - 0.36 * run), 0.6 * stays)
	local root = (state.Middle + 15 * look) * (1 - tuck) * (1 - boss) + steer + state.Width * state.Wide * wave
	root = math.clamp(root, -58, 58)
	-- Twice a swing it dips: a wag is a flat eight, not a line.
	local dip = -math.cos(state.Phase * 2) * state.Width * (0.13 + 0.1 * frantic)
	-- Up and proud on a run, a little higher the gladder it is.
	local proud = -7 * run - 5 * state.Joy * (1 - run) - 8 * frantic

	local poses: { Vector3 } = state.Pose
	for index = 1, COUNT do
		poses[index] = state.Tuck[index] * low
			+ state.Point[index] * pointing
			+ state.Sink[index] * sunk
			+ state.Thrown[index] * down
			+ state.Flung[index] * up
	end

	state.Left = math.min(state.Left + dt, 0.1)
	while state.Left >= STEP do
		state.Left -= STEP
		local before = root
		for index = 1, COUNT do
			local quick = QUICK[index] * (1 + 0.6 * frantic + 0.5 * boss)
			local damp = DAMP[index] * (1 + 0.9 * boss + 0.8 * tuck)
			swingSpeed[index] += ((before - swing[index]) * quick * quick - 2 * damp * quick * swingSpeed[index]) * STEP
			swing[index] += swingSpeed[index] * STEP
			local past = swing[index] - before
			local most, against = MOST[index], AGAINST[index]
			if index > 1 and (past > most or past < -against) then
				swing[index] = before + math.clamp(past, -against, most)
				swingSpeed[index] *= 0.8
			end
			before = swing[index]

			local pose = poses[index]
			local want = pose.X
			if index <= 2 then
				want += (proud + dip) * (1 - low)
			end
			local push = CARRY_QUICK[index] * (1 + 0.8 * tuck)
			carrySpeed[index] += ((want - carry[index]) * push * push - 2 * CARRY_DAMP[index] * push * carrySpeed[index]) * STEP
			carry[index] = math.clamp(carry[index] + carrySpeed[index] * STEP, -75, 100)
			local ease = 1 - math.exp(-STEP * (14 + 12 * tuck))
			state.Turned[index] += (pose.Y - state.Turned[index]) * ease
			state.Lean[index] += (pose.Z - state.Lean[index]) * ease
		end
	end

	local rig, names = state.Rig, state.Names
	-- Before a boss it only sinks, but its tip cannot keep quite still.
	local shiver = boss * (1 + 0.6 * math.noise(clock * 3, 1.7))
	local last = 0
	for index = 1, COUNT do
		local aside = swing[index] - last
		last = swing[index]
		local lift = carry[index]
		if index >= 3 then
			aside += shiver * (index - 2) * 1.5 * math.sin(clock * 82 - index)
			lift += shiver * (index - 2) * 0.7 * math.sin(clock * 67 - index)
		end
		if index == 1 then
			-- The root runs back before it stands: it swings about a line between the two.
			Rig.Set(
				rig,
				names[1],
				CFrame.Angles(math.rad(lift), math.rad(state.Turned[1]), math.rad(state.Lean[1]))
					* CFrame.Angles(0, math.rad(aside * 0.62), math.rad(aside * 0.8))
			)
		else
			Rig.Set(
				rig,
				names[index],
				CFrame.Angles(math.rad(lift), math.rad(state.Turned[index]), math.rad(aside + state.Lean[index]))
			)
		end
	end
end

return Motion
