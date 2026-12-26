-- The Pocket Spider: it LIVES on the shoulders. Mostly it sits in a long still look, one foot shifting now and then. It moves as a real jumping spider does, a dash, a freeze, a look:
-- every 10 to 18 seconds it crosses behind the neck to the other shoulder (never in a run: then it sits low and holds on), and once in a while it turns round to its player. It waves at a
-- coin (facing them), throws itself flat against the neck at a hit, is left behind by a jump and lands late, and rears up as big as it can at a boss, then hides behind the head and peeks.
-- Its body is a handful of springs over six feet that stay where they are put (PocketSpider_legs).
--
-- FAR AWAY (a player over 60 studs off): Step may be called every third frame, and its feet still hold. What it needs: `Dt` the whole time since the last call (up to a tenth of a second),
-- each flag of `now` (WasHit, GotCoin, Jumped, Landed, Stepped) kept until a call has seen it, and the pieces still hung on the torso every frame (Place, or welds): all it works out is in
-- the torso's space. Measured on the film, how far a planted sole slides on what it stands on: every frame, nine holds in ten under 0.3 pixel; every third frame, under 1.5 pixels (0.18 stud),
-- on the arm of a runner, which swings on between two calls.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local legs = require(script.Parent.PocketSpiderLegs)

local Motion = {}

local PX = 1 / 8
local HUB = Vector3.new(0, 4.3, 0)
-- The way from a shoulder to behind the neck: how far across (1 a shoulder, 0 the middle), the hub in pixels from the middle of
-- the shoulders' line (across, up, back), and how far its back is tipped from up toward the player's back (degrees).
local WAY = {
	{ 1, 11, 2.4, 0.1, 0 },
	{ 0.62, 8.6, 1.3, 5.4, 40 },
	{ 0.3, 4.2, -1.4, 7.3, 62 },
	{ 0, 0, -2.2, 7.7, 66 },
}
-- Which way it faces, in degrees to the player's left of ahead, on the left shoulder (the right one mirrored).
local AHEAD, AT_NECK = 12, -88
-- Turned to its player: the camera stands behind them and to their right, so from each shoulder that is another way.
local AT_PLAYER = { [1] = 194, [-1] = -164 }
-- Pixels its abdomen's and its face's middles keep from the neck's line, so neither goes into the head.
local CLEAR = 9.4
-- Seconds from one crossing to the next: it is worn for hours, so it mostly sits and looks.
local CROSS_LEAST, CROSS_MOST = 10, 18
-- A wave of monsters pays five coins a second and hits every few: it answers one of each in this many seconds, a clock for each,
-- and between them only twitches.
local ANSWER_LEAST, ANSWER_MOST = 4, 6
-- How fast it turns at most (degrees a second).
local TURNS = 520
local GRAVITY, LEAP = 5.4, 3

-- Every channel is a spring: how quick (radians a second) and how damped, one unlike the next, so no two parts stop together.
local SPRINGS = {
	Facing = { 17, 0.86 },
	Pitch = { 15, 0.55 },
	Roll = { 13, 0.5 },
	Height = { 21, 0.42 },
	SwayX = { 12, 0.5 },
	SwayZ = { 11, 0.5 },
	Look = { 34, 0.8 },
	Nod = { 28, 0.7 },
	Tilt = { 16, 0.55 },
	Bob = { 11, 0.32 },
	Wag = { 9, 0.35 },
	FangLeft = { 26, 0.5 },
	FangRight = { 23, 0.5 },
}
-- Small steps in one update at most: enough for a tenth of a second (a far player, below).
local LIMIT = 12

type TSpring = { At: number, Speed: number, Goal: number, Rate: number, Damping: number }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- The hub's place across the shoulders and its tip back, `across` from 1 (left) to -1 (right), in studs of the torso's space.
local function wayAt(across: number): (Vector3, number)
	local k, side = math.min(math.abs(across), 1), if across < 0 then -1 else 1
	local low, high = WAY[4], WAY[3]
	for index = 1, 3 do
		if k <= WAY[index][1] and k >= WAY[index + 1][1] then
			low, high = WAY[index + 1], WAY[index]
			break
		end
	end
	local t = (k - low[1]) / (high[1] - low[1])
	local x = low[2] + (high[2] - low[2]) * t
	local y = low[3] + (high[3] - low[3]) * t
	local z = low[4] + (high[4] - low[4]) * t
	return Vector3.new(-side * x * PX, 4 + y * PX, z * PX), math.rad(low[5] + (high[5] - low[5]) * t)
end

function Motion.New(rig: any, stage: any)
	local springs: { [string]: TSpring } = {}
	local every: { TSpring } = {}
	for name, told in SPRINGS do
		springs[name] = { At = 0, Speed = 0, Goal = 0, Rate = told[1], Damping = told[2] }
		table.insert(every, springs[name])
	end
	springs.Facing.At, springs.Facing.Goal = AHEAD, AHEAD
	local rest = rig.Joints.Body
	-- The landing's puff: four pixels off an unseen Part under it.
	local floor, puff = nil, stage.Fx and stage.Fx:FindFirstChild("Puff", true)
	if puff then
		floor = Instance.new("Part")
		floor.Name, floor.Size, floor.Transparency = "SpiderPuff", Vector3.new(0.9, 0.05, 0.7), 1
		floor.Anchored, floor.CanCollide, floor.CanQuery, floor.CanTouch = true, false, false, false
		puff = puff:Clone()
		puff.Rate, puff.Enabled, puff.Parent = 0, true, floor
		floor.Parent = stage.Folder
	end
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 9),
		Springs = springs,
		Every = every,
		Legs = legs.New(rig, HUB),
		Places = { CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity },
		Rest = (CFrame.new(rest.At[1], rest.At[2], rest.At[3]) * CFrame.Angles(0, math.rad(rest.Turn[2]), 0)):Inverse(),
		-- Where it is across the shoulders, where the dash under way goes, and the shoulder it lives on now.
		Across = 1,
		DashFrom = 1,
		DashTo = 1,
		Dash = 1,
		Sided = nil :: number?,
		DashTakes = 0.25,
		Side = 1,
		-- The stops still ahead of it on a crossing, the next one last.
		Stops = { 0, 0, 0, 0 },
		StopsLeft = 0,
		Act = "Live",
		Since = 0,
		Until = 0,
		Wait = 0.45,
		CrossIn = 0.15,
		LookIn = 0.3,
		LookAt = 0,
		NodAt = 0,
		TiltAt = 0,
		GlanceIn = 5,
		ShiftIn = 3,
		CoinIn = 0,
		HurtIn = 0,
		Glance = 0,
		-- Off the shoulder in a jump: how high over it and how fast.
		High = 0,
		Fall = 0,
		Aloft = false,
		LeapIn = 0,
		Hub = Vector3.zero,
		Velocity = Vector3.zero,
		LastSpeed = 0,
		-- What its feet add to it: an arm that swings lifts and tips it.
		Lift = 0,
		Lean = 0,
		Planted = false,
		Torso = CFrame.identity,
		Body = CFrame.new((wayAt(1))),
		Floor = floor,
		Puff = puff,
		Puffs = false,
	}
end

local function act(state: any, what: string, lasts: number)
	state.Act, state.Since, state.Until = what, 0, lasts
end

-- `clock`: its patter is a sound of its own, begun now (nil: it is part of an act that has one).
local function dash(state: any, to: number, takes: number, clock: number?)
	state.DashFrom, state.DashTo, state.Dash, state.DashTakes = state.Across, to, 0, takes
	if clock then state.Stage.Beat("Dash", clock) end
end

local function drop(state: any, body: CFrame, takes: number)
	for _, leg in state.Legs do
		legs.Down(leg, body, state.Places, takes)
	end
end

-- What it is doing: only says where each spring and each front foot should be.
local function choose(state: any, now: any, body: CFrame, dt: number)
	local springs, random, clock = state.Springs, state.Random, now.Clock
	local side = state.Side
	state.Since += dt
	state.CrossIn -= dt
	state.GlanceIn -= dt
	state.Glance = math.max(0, state.Glance - dt)
	local since = state.Since
	local pitch, nod, tilt, height, bob = 0, 0, 0, 0, 0
	local fangs = 0

	state.CoinIn -= dt
	state.HurtIn -= dt
	if now.WasHit and state.HurtIn > 0 then
		springs.Height.Speed -= 4
		springs.Nod.Speed -= 60
	end
	if now.GotCoin and state.CoinIn > 0 then
		springs.Nod.Speed += 70
		springs.Bob.Speed -= 40
	end

	-- What happens to it comes first.
	if now.WasHit and state.HurtIn <= 0 then
		state.HurtIn = random:NextNumber(ANSWER_LEAST, ANSWER_MOST)
		act(state, "Flat", 1.05)
		since = 0
		state.StopsLeft = 0
		state.Side = if state.Across >= 0 then 1 else -1
		side = state.Side
		dash(state, side, 0.12, nil)
		drop(state, body, 0.07)
		springs.Height.Speed -= 9
		springs.Look.Speed += 300 * side
		state.Stage.Beat("Flatten", clock)
	elseif
		now.Boss > 0.4
		and state.Act ~= "Rear"
		and state.Act ~= "Hide"
		and state.Act ~= "Flat"
		and not state.Aloft
	then
		act(state, "Rear", 1.05)
		since = 0
		state.StopsLeft = 0
		state.Side = if state.Across >= 0 then 1 else -1
		side = state.Side
		dash(state, side, 0.15, nil)
		springs.Pitch.Speed -= 160
		springs.Height.Speed -= 3
		state.Stage.Beat("Rear", clock)
	elseif now.GotCoin and state.CoinIn <= 0 and state.Act == "Live" and not state.Aloft then
		state.CoinIn = random:NextNumber(ANSWER_LEAST, ANSWER_MOST)
		act(state, "Wave", 1.3)
		since = 0
		state.StopsLeft = 0
		springs.Height.Speed -= 3
		state.Stage.Beat("Wave", clock)
	end

	local facing = AHEAD * side
	local what = state.Act
	if what == "Wave" then
		-- To its player, up on its hind four, both front feet going like a child's.
		facing = AT_PLAYER[side]
		local up = smooth((since - 0.1) / 0.16) * (1 - smooth((since - state.Until + 0.2) / 0.2))
		pitch, nod, height, bob = 13 * up, 9 * up, 0.5 * up + 0.35 * math.sin(since * 21) * up, -8 * up
		tilt = 15 * math.sin(since * 7.4) * up
		fangs = 16 * math.max(0, math.sin(since * 21)) * up
		if since > 0.12 and since < state.Until - 0.16 then
			local beat = since * 23
			legs.Lift(
				state.Legs[1],
				Vector3.new(-(6.6 + 1.5 * math.sin(beat)), 6.6 + 0.9 * math.cos(beat), -4.6) * PX,
				true
			)
			legs.Lift(
				state.Legs[4],
				Vector3.new(6.6 + 1.5 * math.sin(beat + 2.4), 6.6 + 0.9 * math.cos(beat + 2.4), -4.6) * PX,
				true
			)
		elseif since >= state.Until - 0.16 then
			drop(state, body, 0.13)
		end
		if since > state.Until then
			act(state, "Live", 0)
			state.Wait, state.LookIn = 0.5, 0.1
		end
	elseif what == "Flat" then
		-- As low as it goes, its face in the neck, both front feet round it; then one eye comes up.
		facing = AT_NECK * side
		local down = 1 - smooth((since - 0.72) / 0.3)
		height, bob, nod = -1.35 * down, 10 * down, -8 * down
		tilt = 1.6 * math.sin(clock * 47) * down * smooth(since / 0.1)
		fangs = 26 * down
		if since > 0.08 and since < 0.8 then
			legs.Lift(state.Legs[1], Vector3.new(-3.6, 1.4, -6.7) * PX, true)
			legs.Lift(state.Legs[4], Vector3.new(3.6, 1.7, -6.7) * PX, true)
		elseif since >= 0.8 then
			drop(state, body, 0.16)
		end
		if since > state.Until then
			act(state, "Live", 0)
			-- Its first look is up at its player.
			state.Wait, state.Glance, state.LookIn = 0.9, 0.8, 0.85
			state.LookAt, state.NodAt, state.TiltAt = 0, 9, 15 * side
			state.CrossIn = math.max(state.CrossIn, 1.6)
		end
	elseif what == "Rear" then
		-- As big as it can: up on its hind legs, the front ones wide, its mouth parts open, rocking from side to side.
		facing = 4 * side
		local up = smooth((since - 0.07) / 0.17)
		pitch, height, bob = 40 * up, 2.2 * up, -26 * up
		nod = -14 * up
		tilt = 9 * math.sin(since * 11) * up
		fangs = 34 * up
		if since > 0.08 then
			local shake = math.sin(since * 26) * 0.5
			legs.Lift(state.Legs[1], Vector3.new(-8.2 - shake, 6.4 + shake, -2.6) * PX, true)
			legs.Lift(state.Legs[4], Vector3.new(8.2 + shake, 6.4 - shake, -2.6) * PX, true)
		end
		if since > state.Until then
			-- And its courage is gone.
			act(state, "Hide", 0)
			drop(state, body, 0.08)
			dash(state, 0.05 * side, 0.34, clock)
			state.LookIn = 0.62
			state.Stage.Beat("Hide", clock)
		end
	elseif what == "Hide" then
		-- Behind the head, facing out past it: out comes one side of a face, and back it goes.
		bob = 8
		state.LookIn -= dt
		if state.Dash >= 1 and state.LookIn <= 0 then
			local out = math.abs(state.Across) < 0.14
			dash(
				state,
				if out then -0.52 * side else 0.02 * side,
				if out then 0.2 else 0.11,
				if out then nil else clock
			)
			state.LookIn = if out then random:NextNumber(0.5, 0.85) else random:NextNumber(0.35, 0.6)
			if out then state.Stage.Beat("Peek", clock) end
		end
		local out = smooth((math.abs(state.Across) - 0.12) / 0.2)
		facing = (-88 + 34 * out) * side
		state.LookAt = 44 * side * out
		tilt, nod, height, pitch = -13 * side * out, 4 * out, -0.8 + 2.4 * out, 8 * out
		if now.Boss < 0.15 and since > 0.9 then
			act(state, "Live", 0)
			-- It comes out on the side it is nearer to.
			state.Side = if state.Across > 0.05 then 1 elseif state.Across < -0.05 then -1 else -side
			dash(state, state.Side, 0.42, clock)
			state.Wait, state.CrossIn = 0.4, random:NextNumber(3, 5)
		end
	else
		-- Living there. A crossing is four dashes with a freeze after each.
		if state.Dash >= 1 then
			state.Wait -= dt
			if state.StopsLeft > 0 and state.Wait <= 0 and not state.Aloft and state.LeapIn <= 0 then
				local to = state.Stops[state.StopsLeft]
				state.StopsLeft -= 1
				dash(state, to, 0.09 + 0.24 * math.abs(to - state.Across), clock)
				state.Wait = if state.StopsLeft == 0 then 0.5 else random:NextNumber(0.13, 0.36)
				state.LookIn = state.DashTakes + 0.02
			elseif
				state.StopsLeft == 0
				and state.CrossIn <= 0
				and now.Run < 0.2
				and not state.Aloft
				and math.abs(now.Gaze) < 12
			then
				state.Stops[1] = -side
				state.Stops[2] = -side * random:NextNumber(0.42, 0.6)
				state.Stops[3] = side * random:NextNumber(-0.12, 0.12)
				state.Stops[4] = side * random:NextNumber(0.5, 0.62)
				state.StopsLeft, state.Side, side = 4, -side, -side
				state.Wait = 0.12
				state.CrossIn = random:NextNumber(CROSS_LEAST, CROSS_MOST)
			end
		end
		local crossing = state.StopsLeft > 0 or state.Dash < 1
		facing = AHEAD * side
		if crossing then
			-- It goes toward the shoulder it now belongs to, and turns ahead again only as it comes onto it.
			local turned = smooth((side * state.Across - 0.72) / 0.28)
			facing = 90 * side * (1 - turned) + AHEAD * side * turned
			pitch = -4
		elseif state.Glance > 0 then
			facing = AT_PLAYER[side]
		elseif state.GlanceIn <= 0 and state.CrossIn > 1.6 and now.Run < 0.2 and not state.Aloft then
			-- One look in a while is for its player: all of it turns round, and its head tips.
			state.GlanceIn, state.Glance = random:NextNumber(14, 24), random:NextNumber(1.1, 1.6)
			state.LookIn, state.LookAt, state.NodAt, state.TiltAt = 1.6, 0, 7, 17 * side
			state.Stage.Beat("Look", clock)
		end
		-- The head goes in snaps and is dead still between them.
		state.LookIn -= dt
		if state.LookIn <= 0 then
			state.LookIn = if crossing then random:NextNumber(0.35, 0.8) else random:NextNumber(1.3, 4.2)
			state.LookAt = random:NextNumber(-42, 42)
			state.NodAt = random:NextNumber(-6, 17)
			-- At a stop on its way over it looks where its player does.
			if crossing then
				state.LookAt = math.clamp(state.LookAt * 0.5 + now.Gaze - springs.Facing.At * 0.25, -48, 48)
			end
			state.TiltAt = if random:NextNumber() < 0.45 then random:NextNumber(-17, 17) else 0
		end
		if math.abs(now.Gaze) > 8 and not crossing and state.Glance <= 0 then
			-- What its player looks at, it looks at: the body follows once the neck is not enough.
			facing += now.Gaze * 0.9
			state.LookAt, state.NodAt, state.TiltAt = now.Gaze * 0.45, 4, 0
			state.LookIn = 0.25
		end
		tilt, nod = state.TiltAt, state.NodAt
		-- One foot, now and then two, is all that moves while it sits.
		state.ShiftIn -= dt
		if state.ShiftIn <= 0 and not crossing and not state.Aloft and now.Run < 0.2 then
			state.ShiftIn = if random:NextNumber() < 0.3 then 0.22 else random:NextNumber(3, 8)
			local aside = Vector3.new(random:NextNumber(-0.6, 0.6), 0, random:NextNumber(-0.6, 0.6)) * PX
			legs.Shift(state.Legs[random:NextInteger(1, 6)], body, state.Places, aside)
		end
		-- A rub of its hands now and then, never at one rate.
		local rub = math.max(0, math.sin(clock * 1.13) + math.sin(clock * 0.71 + 2) - 0.9)
		fangs = rub * 22 * math.sin(clock * 19)
		height = 0.12 * math.sin(clock * 2.3)
		-- In a run it holds on: low, its head down behind its feet.
		if not crossing then
			height -= 0.55 * now.Run
			pitch -= 3 * now.Run
			nod *= 1 - 0.6 * now.Run
		end
	end
	if what == "Wave" or what == "Flat" or what == "Rear" then state.LookAt = 0 end

	if state.Aloft then
		pitch, bob, nod = -9, -16, 14
	end
	-- Round by the short way.
	springs.Facing.Goal = facing + 360 * math.round((springs.Facing.At - facing) / 360)
	springs.Pitch.Goal = pitch
	springs.Height.Goal = height
	springs.Look.Goal = math.clamp(state.LookAt, -52, 52)
	springs.Nod.Goal = nod
	springs.Tilt.Goal = tilt
	springs.Bob.Goal = bob
	springs.FangLeft.Goal, springs.FangRight.Goal = fangs, if what == "Live" then -fangs else fangs
end

-- A jump: pressed down as the shoulder shoves off, let go over its top, and down again a moment after its player.
local function fly(state: any, now: any, body: CFrame, dt: number)
	local springs = state.Springs
	if now.Jumped then
		springs.Height.Speed -= 13
		springs.Pitch.Speed -= 60
		state.LeapIn = 0.13
		drop(state, body, 0.08)
		if state.Act == "Wave" then act(state, "Live", 0) end
	end
	if state.LeapIn > 0 then
		state.LeapIn -= dt
		if state.LeapIn <= 0 and now.InAir then
			state.Aloft, state.High, state.Fall = true, 0.01, LEAP
			state.Stage.Beat("Hop", now.Clock)
		end
	end
	if not state.Aloft then return end
	state.Fall -= GRAVITY * dt
	-- Its player has stopped and it has not.
	if now.Landed then state.Fall = math.min(state.Fall, -4.2) end
	if not now.InAir then
		state.Fall -= 38 * dt
	end
	state.High = math.min(state.High + state.Fall * dt, 0.95)
	if state.High > 0 then return end
	local hard = math.clamp(-state.Fall / 9, 0.4, 1)
	state.High, state.Aloft = 0, false
	springs.Height.Speed -= 24 * hard
	springs.Pitch.Speed -= 90 * hard
	springs.Bob.Speed += 260 * hard
	springs.Nod.Speed -= 240 * hard
	drop(state, body, 0.05)
	state.Puffs = true
	state.Wait, state.LookIn = math.max(state.Wait, 0.45), 0.4
	state.Stage.Beat("Touch", now.Clock)
end

-- How far a middle of it, `far` along the way it faces, is pushed out to stay clear of the head.
local function clear(hub: Vector3, ahead: Vector3, far: number): Vector3
	local x, z = hub.X + ahead.X * far, hub.Z + ahead.Z * far
	local off = math.sqrt(x * x + z * z)
	if off >= CLEAR * PX or off < 1e-3 then return hub end
	local out = (CLEAR * PX - off) / off
	return hub + Vector3.new(x * out, 0, z * out)
end

function Motion.Step(state: any, now: any)
	local rig, springs, dt = state.Rig, state.Springs, now.Dt
	state.Torso = legs.Limbs(state.Places, now.Limbs)
	local body = state.Body
	choose(state, now, body, dt)
	fly(state, now, body, dt)

	-- The player's own moves reach it through its feet: what they do suddenly it does late.
	if dt > 0 then
		local pull = math.clamp((now.Speed - state.LastSpeed) / dt, -90, 90)
		state.LastSpeed = now.Speed
		local swerve = now.Turn * now.Speed
		springs.SwayZ.Speed += pull * 0.6 * dt
		springs.Pitch.Speed += pull * 7 * dt
		springs.SwayX.Speed += swerve * 0.5 * dt
		springs.Roll.Speed -= swerve * 11 * dt
		springs.Wag.Speed -= swerve * 9 * dt
	end
	if now.Stepped then
		springs.Height.Speed -= 2.6 * now.Run
		springs.Bob.Speed += 46 * now.Run
		springs.Nod.Speed -= 26 * now.Run
	end

	-- Where it is on its way across.
	if state.Dash < 1 then
		state.Dash = math.min(1, state.Dash + dt / state.DashTakes)
		local k = state.Dash
		-- Off at once, and stopped short.
		state.Across = state.DashFrom
			+ (state.DashTo - state.DashFrom) * (0.25 * smooth(k) + 0.75 * (1 - (1 - k) ^ 2.2))
		if k >= 1 then
			springs.Pitch.Speed += 55
			springs.Bob.Speed -= 90
			state.Stage.Beat("Freeze", now.Clock)
		end
	end

	-- The springs, in small steps.
	local steps = math.clamp(math.ceil(dt * 120), 1, LIMIT)
	local small = dt / steps
	for _ = 1, steps do
		for _, spring in state.Every do
			local rate = spring.Rate
			spring.Speed += ((spring.Goal - spring.At) * rate * rate - 2 * spring.Damping * rate * spring.Speed) * small
			spring.At += spring.Speed * small
		end
	end
	-- No quicker round than its feet can walk.
	springs.Facing.Speed = math.clamp(springs.Facing.Speed, -TURNS, TURNS)
	springs.Height.At = math.clamp(springs.Height.At, -1.7, 2.6)
	springs.Pitch.At = math.clamp(springs.Pitch.At, -22, 46)
	springs.Roll.At = math.clamp(springs.Roll.At, -20, 20)
	springs.SwayX.At = math.clamp(springs.SwayX.At, -1.2, 1.2)
	springs.SwayZ.At = math.clamp(springs.SwayZ.At, -1.2, 1.2)
	springs.Bob.At = math.clamp(springs.Bob.At, -34, 26)
	springs.Wag.At = math.clamp(springs.Wag.At, -24, 24)
	springs.Nod.At = math.clamp(springs.Nod.At, -26, 34)

	-- The hub: on its way, tipped as the way is, and clear of the head whichever way it faces.
	local hub, tip = wayAt(state.Across)
	local turn = CFrame.Angles(tip, 0, 0) * CFrame.Angles(0, math.rad(springs.Facing.At), 0)
	hub = clear(hub, turn.LookVector, -3.7 * PX)
	hub = clear(hub, turn.LookVector, 2.6 * PX)
	-- Its feet carry it: an arm that swings lifts the side that stands on it.
	local lift, lean, stood = 0, 0, 0
	if not state.Aloft then
		for index, leg in state.Legs do
			if leg.Free or leg.Step < 1 then continue end
			local up = turn.UpVector:Dot(leg.At.Position - hub) + 2.4 * PX
			lift += up
			lean += if index <= 3 then up else -up
			stood += 1
		end
	end
	lift = if stood > 2 then math.clamp(lift / stood, -0.12, 0.2) else 0
	lean = if stood > 2 then math.clamp(lean / stood, -0.2, 0.2) else 0
	local soft = 1 - math.exp(-dt * 13)
	state.Lift += (lift * 0.7 - state.Lift) * soft
	state.Lean += (lean * 0.8 - state.Lean) * soft
	local before = state.Hub
	state.Hub = hub
	body = CFrame.new(
		hub
			+ turn.UpVector * (springs.Height.At * PX + state.Lift)
			+ Vector3.new(springs.SwayX.At * PX, state.High, springs.SwayZ.At * PX)
	) * turn * CFrame.Angles(math.rad(springs.Pitch.At), 0, math.rad(springs.Roll.At) - state.Lean * 1.4)
	state.Body = body

	-- The feet stand under where it would stand, not under how it sways.
	local stance = CFrame.new(hub) * turn
	if state.Across ~= state.Sided then
		state.Sided = state.Across
		legs.Side(state.Legs, state.Across)
	end
	if not state.Planted then
		state.Planted = true
		legs.Plant(state.Legs, stance, state.Places)
	elseif state.Aloft then
		-- Every leg out, and a little late.
		local open = math.clamp(state.High / 0.5, 0, 1)
		for index, leg in state.Legs do
			local row = (index - 1) % 3
			local out = (6 + 2 * open) * (if index <= 3 then -1 else 1)
			legs.Lift(leg, Vector3.new(out, -0.8 + 1.9 * open - row * 0.4, (row - 1) * (4.4 + 1.4 * open)) * PX, false)
		end
	else
		local velocity = if dt > 0 then (hub - before) / dt else Vector3.zero
		state.Velocity = state.Velocity:Lerp(velocity, 1 - math.exp(-dt * 30))
		if legs.Move(state.Legs, stance, state.Places, state.Velocity, math.rad(springs.Facing.Speed), now.Run, dt) then
			state.Stage.Beat("Patter", now.Clock)
		end
	end

	Rig.Set(rig, "Body", state.Rest * body)
	Rig.Set(
		rig,
		"Muzzle",
		CFrame.Angles(math.rad(springs.Nod.At), math.rad(springs.Look.At), math.rad(springs.Tilt.At))
	)
	Rig.Set(
		rig,
		"Abdomen",
		CFrame.Angles(math.rad(springs.Bob.At), math.rad(springs.Wag.At - springs.Look.At * 0.16), 0)
	)
	local left, right = math.rad(springs.FangLeft.At), math.rad(springs.FangRight.At)
	Rig.Set(rig, "Fang_L", CFrame.Angles(left, 0, math.abs(left) * 0.5))
	Rig.Set(rig, "Fang_R", CFrame.Angles(right, 0, -math.abs(right) * 0.5))
	legs.Reach(state.Legs, rig, body, dt, if state.Aloft then 16 else 30)
end

function Motion.After(state: any, _now: any)
	if not state.Floor then return end
	state.Floor.CFrame = Rig.Real(state.Rig, state.Torso * CFrame.new(state.Hub - Vector3.yAxis * 0.26))
	if state.Puffs then
		state.Puffs = false
		fxBudget.Emit(state.Puff, 4)
	end
end

return Motion
