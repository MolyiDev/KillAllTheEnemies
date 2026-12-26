-- The Cat Ears: two radars, each with a mind of its own. A turn is quick and exact and stops dead, is held, and comes back slowly; the tip
-- folds a hair later. They are on what the player looks at before the head is, half back in a run, forward at a coin, flat at a hit.
local Rig = require(script.Parent.Parent.Rig)

local Motion = {}

local STEP = 1 / 240
-- Radians a second: a turn to something, the way back, a hit.
local SHARP, SLOW, SNAP = 46, 7.5, 150
-- The tip is thrown by its ear.
local TIP_QUICK, TIP_DAMP, TIP_THROWN = 24, 0.3, 0.05
local COIN_REST, HIT_REST = 5, 5

type TEar = {
	Turner: string,
	Tip: string,
	-- 1 its left ear, -1 its right one.
	Side: number,
	-- Degrees and degrees a second: back, to its left, over to its left.
	Pitch: number,
	PitchSpeed: number,
	Yaw: number,
	YawSpeed: number,
	Roll: number,
	RollSpeed: number,
	Quick: number,
	TipPitch: number,
	TipPitchSpeed: number,
	TipRoll: number,
	TipRollSpeed: number,
	-- What it listens to by itself: how far it is turned, till when; and when it next hears something.
	Heard: number,
	HeardPitch: number,
	HeldTill: number,
	NextHear: number,
	-- When it comes up again after a hit.
	UpAt: number,
	IsUp: boolean,
}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function ear(name: string, side: number, first: number): TEar
	return {
		Turner = `{name}.2`,
		Tip = `{name}.3`,
		Side = side,
		Pitch = 0,
		PitchSpeed = 0,
		Yaw = 0,
		YawSpeed = 0,
		Roll = 0,
		RollSpeed = 0,
		Quick = SLOW,
		TipPitch = 0,
		TipPitchSpeed = 0,
		TipRoll = 0,
		TipRollSpeed = 0,
		Heard = 0,
		HeardPitch = 0,
		HeldTill = -9,
		NextHear = first,
		UpAt = -99,
		IsUp = true,
	}
end

function Motion.New(rig: any, stage: any)
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 8),
		Ears = { ear("Ear_L", 1, 0.25), ear("Ear_R", -1, 0.62) },
		Left = 0,
		Gaze = 0,
		Look = 0,
		WasLooking = false,
		CoinAt = -99,
		HitAt = -99,
		LandAt = -99,
		WasBoss = false,
		LastTurn = -9,
	}
end

-- One fixed step of a joint that settles without a swing: it stops where it meant to.
local function settle(at: number, speed: number, want: number, quick: number): (number, number)
	speed += ((want - at) * quick * quick - 2 * quick * speed) * STEP
	return at + speed * STEP, speed
end

function Motion.Step(state: any, now: any)
	local clock: number, dt: number = now.Clock, now.Dt
	local random: Random = state.Random
	local beat = state.Stage.Beat
	local ears: { TEar } = state.Ears

	-- Where the player is about to look: the head is still on its way.
	local rate = if dt > 1e-4 then (now.Gaze - state.Gaze) / dt else 0
	state.Gaze = now.Gaze
	local look = math.clamp(now.Gaze + math.clamp(rate * 0.3, -30, 30), -46, 46)
	local isLooking = math.abs(rate) > 25
	if isLooking and not state.WasLooking and now.Run < 0.1 then
		beat("Turn", clock)
		state.LastTurn = clock
	end
	state.WasLooking = isLooking
	state.Look = look

	if now.GotCoin and clock - state.CoinAt > COIN_REST and clock - state.HitAt > 1.4 then
		state.CoinAt = clock
		beat("Perk", clock)
	end
	if now.WasHit and clock - state.HitAt > HIT_REST then
		state.HitAt = clock
		ears[1].UpAt, ears[2].UpAt = clock + 0.95, clock + 0.62
		ears[1].IsUp, ears[2].IsUp = false, false
		beat("Flatten", clock)
	end
	local isBoss = now.Boss > 0.25
	if isBoss and not state.WasBoss then beat("Flatten", clock) end
	state.WasBoss = isBoss
	if now.Landed then state.LandAt = clock end

	local coinAge = clock - state.CoinAt
	local isPerked = coinAge > 0.05 and coinAge < 0.85
	-- They dip before they jump forward.
	local isDipping = coinAge >= 0 and coinAge <= 0.05
	local isIdle = now.Run < 0.05 and not now.InAir and not isBoss
	for index, one in ears do
		local side = one.Side
		local isFlat = clock < one.UpAt
		if not isFlat and not one.IsUp then
			one.IsUp = true
			-- The first one up looks round before the other dares.
			one.Heard, one.HeardPitch, one.HeldTill = side * 44, -4, clock + 0.32
			one.NextHear = clock + random:NextNumber(0.9, 1.6)
			beat("Turn", clock)
			state.LastTurn = clock
		end
		if not isIdle or isFlat or isPerked then
			one.NextHear = math.max(one.NextHear, clock + 0.25 + 0.3 * index)
			if not isFlat and clock > one.UpAt + 0.4 then one.HeldTill = math.min(one.HeldTill, clock) end
		elseif clock >= one.NextHear and not isLooking then
			-- Out to its side, right round behind, or ahead: never a little.
			local dice = random:NextNumber()
			one.Heard = side
				* (
					if dice < 0.5
						then random:NextNumber(38, 58)
						elseif dice < 0.75 then random:NextNumber(72, 88)
						else -random:NextNumber(26, 36)
				)
			one.HeardPitch = if dice >= 0.75 then -10 else random:NextNumber(0, 9)
			one.HeldTill = clock + random:NextNumber(0.35, 0.95)
			one.NextHear = one.HeldTill + random:NextNumber(0.35, 1.9)
			if clock - state.LastTurn > 0.3 then beat("Turn", clock) end
			state.LastTurn = clock
		end
		if now.Stepped and now.Run > 0.3 and not isFlat then
			one.PitchSpeed += 330 * now.Run * (if index == 1 then 1 else 0.85)
		end
		if now.Landed then
			one.PitchSpeed += 520
			one.RollSpeed += side * 260
		end
	end

	-- A jump lays them back, a fall lifts them.
	local rise = if now.InAir then math.clamp(now.Rise / 26, -1, 1) else 0
	state.Left = math.min(state.Left + dt, 0.1)
	while state.Left >= STEP do
		state.Left -= STEP
		for _, one in ears do
			local side = one.Side
			local isFlat = clock < one.UpAt
			-- At rest an ear breathes, no more.
			local pitch = math.noise(clock * 0.5, side * 3.1) * 5
			local yaw = math.noise(clock * 0.37, side * 7.7) * 7 + look
			local roll = math.noise(clock * 0.43, side * 5.3) * 3
			local quick = SLOW
			if math.abs(look) > 3 or isLooking then quick = 34 end
			if clock < one.HeldTill then
				pitch, yaw, quick = one.HeardPitch, one.Heard + look * 0.5, SHARP
			end
			local run = now.Run
			pitch += (23 - pitch) * run + 21 * rise
			yaw += (side * 17 - yaw) * run
			roll += (side * 7 - roll) * run - side * 5 * rise
			if run > 0.05 or rise ~= 0 then quick = math.max(quick, 19) end
			if isDipping then
				pitch, yaw, roll, quick = pitch + 16, yaw, roll, 60
			elseif isPerked then
				pitch, yaw, roll, quick = -15, side * -20, side * 3, 40
			end
			if now.Boss > 0 then
				local boss = smooth(now.Boss * 1.5)
				pitch += (48 - pitch) * boss
				yaw += (side * 18 - yaw) * boss
				roll += (side * 13 - roll) * boss
				quick = math.max(quick, 26 * boss)
			end
			if isFlat then
				pitch, yaw, roll, quick = 60, side * 34, side * 27, SNAP
			elseif clock - one.UpAt < 0.35 then
				quick = math.max(quick, 30)
			end
			one.Quick += (quick - one.Quick) * math.min(1, STEP * (if quick > one.Quick then 400 else 9))
			local wasPitch, wasRoll, wasYaw = one.PitchSpeed, one.RollSpeed, one.YawSpeed
			one.Pitch, one.PitchSpeed = settle(one.Pitch, one.PitchSpeed, pitch, one.Quick)
			one.Yaw, one.YawSpeed = settle(one.Yaw, one.YawSpeed, yaw, one.Quick)
			one.Roll, one.RollSpeed = settle(one.Roll, one.RollSpeed, roll, one.Quick)
			-- The tip stays behind what moves it, then swings past it once. A turn folds it over as well.
			local tipPitch = 9 * run + (if isFlat then 14 else 0)
			local throw = (one.PitchSpeed - wasPitch) + 0.45 * math.abs(one.YawSpeed - wasYaw)
			one.TipPitchSpeed += ((tipPitch - one.TipPitch) * TIP_QUICK * TIP_QUICK - 2 * TIP_DAMP * TIP_QUICK * one.TipPitchSpeed) * STEP - math.clamp(
				throw * TIP_THROWN * 8,
				-60,
				60
			)
			one.TipPitch = math.clamp(one.TipPitch + one.TipPitchSpeed * STEP, -48, 40)
			one.TipRollSpeed += (-one.TipRoll * TIP_QUICK * TIP_QUICK - 2 * TIP_DAMP * TIP_QUICK * one.TipRollSpeed) * STEP - math.clamp(
				(one.RollSpeed - wasRoll) * TIP_THROWN * 8,
				-60,
				60
			)
			one.TipRoll = math.clamp(one.TipRoll + one.TipRollSpeed * STEP, -30, 30)
		end
	end

	local hitAge = clock - state.HitAt
	for _, one in ears do
		-- Flat, it quivers.
		local shake = now.Boss * (0.7 + 0.6 * math.noise(clock * 4, one.Side))
			+ (if clock < one.UpAt then 0.7 * (1 - smooth(hitAge / 0.9)) else 0)
		local pitch = one.Pitch + shake * 1.9 * math.sin(clock * 92 + one.Side)
		local roll = one.Roll + shake * 1.6 * math.sin(clock * 79 + one.Side * 2)
		Rig.Set(
			state.Rig,
			one.Turner,
			CFrame.Angles(
				math.rad(math.clamp(pitch, -34, 72)),
				math.rad(math.clamp(one.Yaw, -95, 95)),
				math.rad(math.clamp(roll, -40, 40))
			)
		)
		Rig.Set(
			state.Rig,
			one.Tip,
			CFrame.Angles(
				math.rad(one.TipPitch + shake * 2.6 * math.sin(clock * 92 + one.Side - 1.2)),
				0,
				math.rad(one.TipRoll)
			)
		)
	end
end

return Motion
