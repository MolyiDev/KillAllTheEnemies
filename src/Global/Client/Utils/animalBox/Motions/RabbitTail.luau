-- The Rabbit Tail: a ball of down on two bones. The body's jolts reach it as springs (the root, then the ball, later); squash and swell are
-- the MeshPart's own Size about its root, written only while it changes. Its will: a quick burst of wiggles when it is pleased or bored, and
-- all its down on end at a hit or a boss.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local STEP = 1 / 120
-- The least change of size worth a write.
local GRAIN = 0.004
local PIXEL = 1 / 8
-- A burst's shakes, take by take, and how many a second: the rustles of its sound (RabbitTail.py) lie on them.
local SHAKES, PACE = { 4, 3, 5 }, 7.8

type TSpring = { At: number, Speed: number, Quick: number, Damp: number }

local function spring(quick: number, damp: number): TSpring
	return { At = 0, Speed = 0, Quick = quick, Damp = damp }
end

local function settle(one: TSpring, target: number, least: number, most: number)
	one.Speed += (one.Quick * one.Quick * (target - one.At) - 2 * one.Damp * one.Quick * one.Speed) * STEP
	local at = one.At + one.Speed * STEP
	if at < least or at > most then
		one.Speed *= -0.2
	end
	one.At = math.clamp(at, least, most)
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

function Motion.New(rig: any, stage: any)
	local told: { number } = rig.Joints.Tail.Mid
	local shed: { ParticleEmitter } = {}
	local puff: Attachment? = nil
	local template = stage.Fx and stage.Fx:FindFirstChild("Shed", true)
	if template then
		-- An unseen Part of its own: what it sheds stays in the world.
		local copy = template:Clone()
		copy.Parent = stage.Pin
		for _, emitter in copy:GetChildren() do
			emitter.Rate = 0
			emitter.Enabled = true
			table.insert(shed, emitter)
		end
		puff = copy
	end
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 5),
		Mid = Vector3.new(told[1], told[2], told[3]),
		Shed = shed,
		Puff = puff,
		Left = 0,
		-- Degrees: aside, up and down, and leaning, the root's and the ball's.
		Aside = { spring(17, 0.36), spring(12, 0.28) },
		Tilt = { spring(17, 0.36), spring(12.5, 0.28) },
		Lean = spring(13, 0.3),
		-- How far the ball rides out from the body, in pixels.
		Out = spring(24, 0.24),
		-- How far it has sunk or hopped on its root, in pixels: a step's squash is the bone's, so a run writes no Size.
		Hop = spring(23, 0.22),
		-- Flat (under 0) or tall, and how much bigger than itself.
		Flat = spring(21, 0.24),
		Swell = spring(19, 0.32),
		Drawn = Vector3.one,
		Heading = nil :: number?,
		Swing = 0,
		Foot = 1,
		-- A burst of wiggles: from when, how many shakes, how fast, how wide.
		WiggleAt = -9,
		Shakes = 0,
		Take = 0,
		Wide = 0,
		NextWiggle = 0.55,
		-- In a wave coins, blows and jumps never stop: each is answered once in a while, from then on.
		NextCoin = 0,
		NextFluff = 0,
		NextShed = 0,
		LandAt = -9,
		Popped = true,
		FluffUntil = -9,
		Bossed = false,
	}
end

local function wiggle(state: any, clock: number, wide: number)
	state.Take = state.Take % #SHAKES + 1
	state.WiggleAt, state.Shakes, state.Wide = clock, SHAKES[state.Take], wide
	state.Stage.Beat("Wiggle", clock)
end

local function shed(state: any, many: number)
	if not state.Puff then return end
	local at: CFrame? = state.Ball
	if not at then return end
	-- Out of its back, a little up.
	state.Puff.WorldCFrame = CFrame.lookAlong(at.Position, at.UpVector)
		* CFrame.Angles(math.rad(-90), 0, 0)
		* CFrame.Angles(math.rad(50), 0, 0)
	for _, emitter in state.Shed do
		fxBudget.Emit(emitter, many)
	end
end

function Motion.Step(state: any, now: any)
	local clock: number, dt: number = now.Clock, now.Dt
	local random: Random = state.Random
	local beat = state.Stage.Beat
	local root, ball = 1, 2

	local look: Vector3 = now.Limbs.Torso.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	if dt > 1e-4 then
		local was = state.Heading or heading
		local rate = math.clamp(((heading - was + math.pi) % (2 * math.pi) - math.pi) / dt, -7, 7)
		state.Swing += (rate - state.Swing) * (1 - math.exp(-dt * 12))
		state.Heading = heading
	end

	if now.Stepped and now.Run > 0.3 then
		state.Foot = -state.Foot
		local size = now.Run * random:NextNumber(0.8, 1.2)
		state.Out.Speed -= 30 * size
		state.Hop.Speed -= 40 * size
		state.Tilt[root].Speed += 210 * size
		state.Tilt[ball].Speed += 300 * size
		state.Aside[ball].Speed += 120 * state.Foot * size
		state.Lean.Speed += 90 * state.Foot * size
	end
	if now.Jumped then
		state.Flat.Speed += 4.2
		state.Tilt[root].Speed += 260
	end
	if now.Landed then
		state.LandAt, state.Popped = clock, false
		state.Flat.Speed = -10.5
		state.Tilt[root].Speed += 300
		state.Tilt[ball].Speed += 380
		if clock >= state.NextShed then
			state.NextShed = clock + random:NextNumber(4, 6)
			shed(state, 3)
		end
	end
	if not state.Popped and state.Flat.At > 0.02 and clock - state.LandAt > 0.05 then
		state.Popped = true
		beat("Pop", clock)
	end
	if now.GotCoin then
		-- Never on top of a burst that still runs: it would jump.
		if clock >= state.NextCoin and clock - state.WiggleAt > 0.9 then
			state.NextCoin = clock + random:NextNumber(4, 6)
			state.NextWiggle = math.max(state.NextWiggle, clock + 2)
			wiggle(state, clock, 24)
		else
			state.Aside[ball].Speed += 70 * state.Foot
		end
	end
	if now.WasHit and clock < state.NextFluff then
		state.Tilt[root].Speed -= 90
	elseif now.WasHit then
		state.NextFluff = clock + random:NextNumber(4, 6)
		state.FluffUntil = clock + 0.55
		state.Swell.Speed += 3.4
		state.Tilt[root].Speed -= 420
		state.Aside[ball].Speed += 300 * state.Foot
		shed(state, 4)
		beat("Fluff", clock)
	end
	local isBoss = now.Boss > 0.05
	if isBoss and not state.Bossed then
		state.Swell.Speed += 2.4
		state.Tilt[root].Speed -= 260
		beat("Fluff", clock)
	end
	state.Bossed = isBoss
	if now.Run > 0.05 or now.InAir or isBoss or clock < state.FluffUntil + 0.4 then
		-- Not at once after a run, nor within a breath of a boss.
		state.NextWiggle = math.max(state.NextWiggle, clock + 0.9)
	elseif clock >= state.NextWiggle then
		wiggle(state, clock, random:NextNumber(19, 27))
		-- Seldom: it is worn, and heard, for hours.
		state.NextWiggle = clock + random:NextNumber(7, 14)
	end

	local rising = if now.InAir then math.clamp(now.Rise / 28, -1, 1) else 0
	local fluffed = if clock < state.FluffUntil then 0.2 else 0
	local swell = math.max(fluffed, 0.17 * now.Boss)
	-- A long thing in the air, a round one on the floor.
	local tall = 0.1 * math.abs(rising)
	local tilt = -14 * math.max(-rising, 0)
		+ 9 * math.max(rising, 0)
		- 9 * now.Boss
		- 4 * now.Run
		+ math.noise(clock * 0.5, 4.2) * 4
	local aside = -state.Swing * 5 + math.noise(clock * 0.45, 8.7) * 4 * (1 - now.Run)
	state.Left = math.min(state.Left + dt, 0.1)
	while state.Left >= STEP do
		state.Left -= STEP
		settle(state.Aside[root], aside, -26, 26)
		settle(state.Aside[ball], aside * 0.9 + state.Aside[root].At * 0.4, -30, 30)
		settle(state.Tilt[root], tilt, -26, 20)
		settle(state.Tilt[ball], tilt * 0.8 + state.Tilt[root].At * 0.4, -30, 24)
		settle(state.Lean, -state.Swing * 4, -24, 24)
		settle(state.Out, 1.1 * math.abs(rising), -1.7, 1.8)
		settle(state.Hop, 0, -1.5, 1.4)
		settle(state.Flat, tall, -0.4, 0.26)
		settle(state.Swell, swell, -0.06, 0.3)
	end

	-- The wiggle itself: quick shakes that grow in one and die in one, the ball a little behind its root.
	local age = clock - state.WiggleAt
	local lasts = state.Shakes / PACE
	local much = smooth(age * PACE * 1.6) * (1 - smooth((age - lasts * 0.7) / (lasts * 0.5)))
	local turn = age * PACE * 2 * math.pi
	local first, second = state.Wide * much * math.sin(turn), state.Wide * much * math.sin(turn - 0.9)
	local shake = 1.6 * now.Boss * (0.7 + 0.3 * math.noise(clock * 4, 1.5))
	first += shake * math.sin(clock * 88)
	second += shake * 1.5 * math.sin(clock * 97 + 1)

	local rig = state.Rig
	Rig.Set(rig, "Tail.1", CFrame.Angles(math.rad(state.Tilt[root].At), math.rad(state.Aside[root].At + first), 0))
	Rig.Set(
		rig,
		"Tail.2",
		CFrame.new(first * 0.045 * PIXEL, state.Hop.At * PIXEL, state.Out.At * PIXEL)
			* CFrame.Angles(
				math.rad(state.Tilt[ball].At * 0.6),
				math.rad(state.Aside[ball].At * 0.6 + second * 0.5),
				math.rad(state.Lean.At - second * 0.8)
			)
	)
end

function Motion.After(state: any, _now: any)
	-- Flatter is wider: it keeps what it holds.
	local up = math.clamp(1 + state.Flat.At, 0.6, 1.3)
	local wide = 1 / math.sqrt(up)
	local whole = 1 + state.Swell.At
	local drawn = Vector3.new(wide, up, wide) * whole
	if math.abs(drawn.X - 1) < 0.012 and math.abs(drawn.Y - 1) < 0.012 then drawn = Vector3.one end
	if (drawn - state.Drawn).Magnitude > GRAIN or drawn == Vector3.one and state.Drawn ~= drawn then
		state.Drawn = drawn
		Rig.Stretch(state.Rig, "Tail", drawn)
	end
	state.Ball = Rig.Real(state.Rig, Rig.At(state.Rig, "Tail") * CFrame.new(state.Mid * state.Drawn))
end

return Motion
