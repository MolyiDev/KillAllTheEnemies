-- The Dog Ears: two heavy soft flaps, each joint a spring the one before it drags along. They are never quite together: one hears a foot
-- later and is slower. A cheek stops them, and they come off it again. Now and then the whole dog shakes them round.
local Rig = require(script.Parent.Parent.Rig)

local Motion = {}

local STEP = 1 / 240
local COUNT = 4
local QUICK = { 17, 13.5, 12, 11 }
local DAMP = { 0.5, 0.36, 0.33, 0.32 }
-- How much of the joint before it a joint is dragged by.
local DRAG = 0.3
-- An answer to a coin or to a hit is given once in so long.
local COIN_REST, HIT_REST = 5, 5
local SHAKE = 0.62

-- Degrees a joint, root to tip. Out: away from the cheek and up. Ahead: toward the face.
local RUN_OUT, RUN_AHEAD = { 0, 4, 2, 0 }, { -4, -13, -12, -8 }
local FALL_OUT, FALL_AHEAD = { 4, 44, 36, 26 }, { 0, -4, -2, 0 }
local RISE_OUT, RISE_AHEAD = { -7, -2, 2, 2 }, { 0, -8, -6, -4 }
local PERK_OUT, PERK_AHEAD = { 34, -8, -10, -6 }, { 8, 9, 3, 0 }
local LIFT_OUT, LIFT_AHEAD = { 27, 4, -9, -8 }, { 5, 10, 6, 3 }
local DROP_OUT, DROP_AHEAD = { -9, 2, 4, 4 }, { -2, -5, -3, 0 }
-- Low along the back of the head, both ends together: PIN_ROUND turns each root that way.
local PIN_OUT, PIN_AHEAD = { -15, 6, 0, -3 }, { -9, -13, -6, 0 }
local PIN_ROUND = 34
local BOSS_OUT, BOSS_AHEAD = { 14, -3, -4, -3 }, { 7, 10, 5, 2 }
local THROW_OUT = { 3, 26, 17, 12 }
local SHAKE_OUT, SHAKE_AHEAD = { 8, 46, 34, 26 }, { 4, 26, 22, 18 }

type TEar = {
	Names: { string },
	-- 1 its left, -1 its right.
	Side: number,
	Quick: number,
	Late: number,
	Out: { number },
	OutSpeed: { number },
	Ahead: { number },
	AheadSpeed: { number },
	Round: number,
	JoltAt: number,
	Lift: number,
	LiftWant: number,
}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- 0 to 1 and back: up over `rise`, held, down over `fall` seconds.
local function swell(age: number, rise: number, held: number, fall: number): number
	if age < 0 then return 0 end
	return smooth(age / rise) * (1 - smooth((age - rise - held) / fall))
end

local function ear(name: string, side: number, quick: number, late: number): TEar
	local names = {}
	for index = 1, COUNT do
		names[index] = `{name}.{index}`
	end
	return {
		Names = names,
		Side = side,
		Quick = quick,
		Late = late,
		Out = table.create(COUNT, 0),
		OutSpeed = table.create(COUNT, 0),
		Ahead = table.create(COUNT, 0),
		AheadSpeed = table.create(COUNT, 0),
		Round = 0,
		JoltAt = math.huge,
		Lift = 0,
		LiftWant = 0,
	}
end

function Motion.New(rig: any, stage: any)
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 4),
		Ears = { ear("Ear_L", 1, 1.05, 0.02), ear("Ear_R", -1, 0.92, 0.07) },
		Left = 0,
		Foot = 1,
		-- What it does standing: one ear up (what was that?), then the tilted look.
		NextAct = 0.35,
		ActEnds = 0,
		IsTilt = false,
		LastSide = 1,
		NextShake = 6,
		StoodAt = 0,
		ShakeAt = -99,
		CoinAt = -99,
		HitAt = -99,
		FlapAt = -99,
	}
end

local function flap(state: any, clock: number)
	if clock - state.FlapAt < 0.35 then return end
	state.FlapAt = clock
	state.Stage.Beat("Flap", clock)
end

function Motion.Step(state: any, now: any)
	local clock: number, dt: number = now.Clock, now.Dt
	local random: Random = state.Random
	local ears: { TEar } = state.Ears

	if now.WasHit and clock - state.HitAt > HIT_REST then state.HitAt = clock end
	local hitAge = clock - state.HitAt
	local pin = swell(hitAge, 0.06, 0.6, 0.55)
	if now.GotCoin and clock - state.CoinAt > COIN_REST and hitAge > 1.1 then
		state.CoinAt = clock
		state.Stage.Beat("Perk", clock)
	end
	local perk = swell(clock - state.CoinAt, 0.1, 0.62, 0.4) * (1 - pin)
	local boss = smooth(now.Boss * 1.5) * (1 - pin)
	local run = now.Run
	local fall = if now.InAir then smooth((-now.Rise + 6) / 20) else 0
	local rise = if now.InAir then smooth((now.Rise - 4) / 16) else 0

	if now.Stepped and run > 0.3 then
		state.Foot = -state.Foot
		for _, one in ears do
			one.JoltAt = clock + one.Late + (if one.Side == state.Foot then 0 else 0.025)
		end
	end

	-- The dog's shake: due once in a while, and taken as soon as it stands.
	local isCalm = run < 0.05 and not now.InAir and boss < 0.05 and pin < 0.05 and perk < 0.05
	if not isCalm then state.StoodAt = clock end
	local shakeAge = clock - state.ShakeAt
	if clock >= state.NextShake and clock - state.StoodAt > 0.12 then
		state.ShakeAt, shakeAge = clock, 0
		state.NextShake = clock + random:NextNumber(9, 13)
		state.NextAct = clock + SHAKE + random:NextNumber(0.8, 1.4)
		ears[1].LiftWant, ears[2].LiftWant = 0, 0
		state.Stage.Beat("Shake", clock)
	end
	local shake = swell(shakeAge, 0.1, SHAKE - 0.25, 0.22)

	if not isCalm or shake > 0 then
		ears[1].LiftWant, ears[2].LiftWant = 0, 0
		state.ActEnds = 0
		state.NextAct = math.max(state.NextAct, clock + 0.5)
	elseif state.ActEnds > 0 and clock >= state.ActEnds then
		state.ActEnds = 0
		if state.IsTilt then
			state.NextAct = clock + random:NextNumber(1.4, 3.2)
		else
			-- It heard right: the head-tilt look, with the other ear.
			state.NextAct = clock + random:NextNumber(0.05, 0.25)
		end
		ears[1].LiftWant, ears[2].LiftWant = 0, 0
	elseif state.ActEnds == 0 and clock >= state.NextAct then
		state.IsTilt = not state.IsTilt
		state.LastSide = -state.LastSide
		for _, one in ears do
			if one.Side == state.LastSide then
				one.LiftWant = 1
			else
				one.LiftWant = if state.IsTilt then -1 else 0
			end
		end
		state.ActEnds = clock + (if state.IsTilt then random:NextNumber(0.9, 1.4) else random:NextNumber(0.3, 0.45))
	end

	-- Its middle swings from ear to ear three times and a half: one is flung out as the other slaps in.
	local spin = shakeAge / SHAKE * math.pi * 7
	local steer = math.clamp(now.Turn / 3.2, -1, 1)
	local isTurning = math.abs(now.Turn) > 2
	if isTurning and not state.WasTurning then flap(state, clock) end
	state.WasTurning = isTurning
	if now.Landed then flap(state, clock) end

	state.Left = math.min(state.Left + dt, 0.1)
	local steps = math.floor(state.Left / STEP)
	state.Left -= steps * STEP
	for _, one in ears do
		local out, outSpeed, ahead, aheadSpeed = one.Out, one.OutSpeed, one.Ahead, one.AheadSpeed
		if clock >= one.JoltAt then
			one.JoltAt = math.huge
			-- The body comes up under them and they slap down after.
			local hard = run * random:NextNumber(0.8, 1.2)
			outSpeed[2] += 390 * hard
			outSpeed[3] += 310 * hard
			outSpeed[4] += 230 * hard
		end
		if now.Landed then
			for index = 2, COUNT do
				outSpeed[index] -= 420
			end
			outSpeed[1] -= 150
		end
		if now.Jumped then
			outSpeed[2] -= 160
			outSpeed[3] -= 120
		end
		one.Lift += (one.LiftWant - one.Lift) * (1 - math.exp(-dt * 15))
		one.Round += (PIN_ROUND * pin - one.Round) * (1 - math.exp(-dt * (if pin > 0.5 then 26 else 8)))
		local lifted, dropped = math.max(one.Lift, 0), math.max(-one.Lift, 0)
		-- The outer one is thrown out, the inner one hangs on.
		local thrown = math.max(-steer * one.Side, 0)
		local side = math.sin(spin) * one.Side
		local flung = shake * (0.42 + 0.58 * side)
		local round = shake * math.cos(spin) * one.Side
		-- The wind of a run never holds them still.
		local wind = run * 5 * math.noise(clock * 3.1, 5.5 * one.Side)
		local free = 1 - math.max(pin, fall)
		local quicker = one.Quick * (1 + 1.5 * shake + 0.7 * pin + 0.35 * perk)
		for _ = 1, steps do
			local dragOut, dragAhead = 0, 0
			local stands = 0
			for index = 1, COUNT do
				local wantOut = RUN_OUT[index] * run * free
					+ FALL_OUT[index] * fall
					+ RISE_OUT[index] * rise
					+ PERK_OUT[index] * perk
					+ LIFT_OUT[index] * lifted
					+ DROP_OUT[index] * dropped
					+ PIN_OUT[index] * pin
					+ BOSS_OUT[index] * boss
					+ THROW_OUT[index] * thrown
					+ SHAKE_OUT[index] * flung
				local wantAhead = (RUN_AHEAD[index] * run + (if index > 1 then wind else 0)) * free * (1 - 0.5 * perk)
					+ FALL_AHEAD[index] * fall
					+ RISE_AHEAD[index] * rise
					+ PERK_AHEAD[index] * perk
					+ LIFT_AHEAD[index] * lifted
					+ DROP_AHEAD[index] * dropped
					+ PIN_AHEAD[index] * pin
					+ BOSS_AHEAD[index] * boss
					+ SHAKE_AHEAD[index] * round
				local quick = QUICK[index] * quicker
				local damp = DAMP[index] * (1 + 0.9 * pin)
				local pull = (wantOut - out[index]) * quick * quick - 2 * damp * quick * outSpeed[index]
				outSpeed[index] += (pull - dragOut * DRAG) * STEP
				out[index] = math.clamp(out[index] + outSpeed[index] * STEP, -24, 74)
				dragOut = pull
				pull = (wantAhead - ahead[index]) * quick * quick - 2 * damp * quick * aheadSpeed[index]
				aheadSpeed[index] += (pull - dragAhead * DRAG) * STEP
				ahead[index] = math.clamp(ahead[index] + aheadSpeed[index] * STEP, -46, 46)
				dragAhead = pull
				-- The cheek: it slaps on it and comes off.
				stands += out[index]
				if index > 1 and stands < -9 then
					out[index] += -9 - stands
					stands = -9
					if outSpeed[index] < 0 then
						outSpeed[index] *= -0.35
					end
				end
			end
		end
		for index = 1, COUNT do
			Rig.Set(
				state.Rig,
				one.Names[index],
				CFrame.Angles(
					math.rad(ahead[index]),
					if index == 1 then math.rad(one.Round * one.Side) else 0,
					math.rad(-out[index] * one.Side)
				)
			)
		end
	end
end

return Motion
