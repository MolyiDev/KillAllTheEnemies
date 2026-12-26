-- The Nine Tails, as the fox of Naruto carries them: nine long tails out of one place, open behind the player in an even fan, the
-- same on both sides, and every one of them always rolling, a slow wave that runs from its root out to its fire. They stream when the
-- player runs, stand and burn before a boss, and never go through the body: each is held out of the limbs, frame by frame.
-- Each tail is six ways it goes (a unit vector a bone, in the world), each on its own spring toward where its mode wants it, the
-- tip's latest, so every change runs out to the fire and can be cut short at any frame.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local COUNT, BONES = 9, 6
-- The flame past its own bone, in studs.
local FIRE = 6.7 / 8
local FEET = Vector3.new(0, 3, 0)
-- How thick a tail is at the end of each of its bones, in studs, with its fur.
local THICK = { 0.26, 0.38, 0.5, 0.47, 0.42, 0.2 }

local Tune = {
	ACT_EVERY = { 7, 11 },
	-- A coin's and a blow's answer, at most once in so long.
	ANSWER_EVERY = { 4, 6 },
	SWEEP_LONG = 1.5,
	BRISTLE_LONG = 0.34,
	SNATCH_LONG = 0.2,
}

type TMode = {
	-- How quick its springs are (radians a second at the root's bone) and how much they ring (1: not at all).
	Quick: number,
	Ring: number,
	-- How much later each pair goes than the one inside it.
	Late: number,
	-- Degrees from upright: the middle one, then the pairs outward.
	Lean: { number },
	-- Degrees out of the back, bone by bone (0 lies in the fan's plane), and how much further out than its lean each bone of the
	-- outermost looks (the others by their share, so the tips stand as evenly as the roots).
	Back: { number },
	Curl: { number },
	-- The wave: degrees aside at the tip, how fast it runs, and how far on each pair is.
	Wave: number,
	Rate: number,
	Fire: number,
}

local MODES: { [string]: TMode } = {
	Rest = {
		Quick = 9,
		Ring = 0.6,
		Late = 0.05,
		Lean = { 0, 28, 56, 84, 112 },
		Back = { 62, 30, 12, 4, 0, -4 },
		Curl = { 0, 0, -2, -8, -18, -26 },
		Wave = 30,
		Rate = 2.0,
		Fire = 0.1,
	},
	Run = {
		Quick = 13,
		Ring = 0.55,
		Late = 0.015,
		Lean = { 0, 32, 64, 96, 128 },
		Back = { 62, 46, 38, 34, 30, 26 },
		Curl = { 0, 0, -4, -8, -14, -20 },
		Wave = 24,
		Rate = 7.5,
		Fire = 0.45,
	},
	-- The same on the ghost fox: held up off its rump, so its haunches and its paws are seen under them.
	Ride = {
		Quick = 13,
		Ring = 0.5,
		Late = 0.015,
		Lean = { 0, 27, 54, 80, 103 },
		Back = { 58, 40, 32, 28, 26, 24 },
		Curl = { 0, 0, -4, -8, -12, -16 },
		Wave = 22,
		Rate = 7.5,
		Fire = 0.45,
	},
	-- On the fox as it stands: the fan at rest, clear of its rump.
	Perch = {
		Quick = 9,
		Ring = 0.6,
		Late = 0.05,
		Lean = { 0, 27, 54, 80, 104 },
		Back = { 58, 32, 16, 8, 4, 0 },
		Curl = { 0, 0, -2, -7, -14, -20 },
		Wave = 28,
		Rate = 2,
		Fire = 0.12,
	},
	-- Its fire runs down out of them all at once, for the fox to stand up in.
	Pour = {
		Quick = 21,
		Ring = 0.6,
		Late = 0.006,
		Lean = { 0, 36, 72, 106, 138 },
		Back = { 62, 44, 40, 44, 50, 54 },
		Curl = { 0, 0, 2, 8, 16, 22 },
		Wave = 4,
		Rate = 6,
		Fire = 1.2,
	},
	Air = {
		Quick = 15,
		Ring = 0.5,
		Late = 0.01,
		Lean = { 0, 32, 64, 96, 128 },
		Back = { 62, 42, 32, 26, 22, 18 },
		Curl = { 0, 0, 0, 0, 0, 0 },
		Wave = 14,
		Rate = 6,
		Fire = 0.3,
	},
	Flare = {
		Quick = 13,
		Ring = 0.42,
		Late = 0.035,
		Lean = { 0, 27, 54, 81, 108 },
		Back = { 58, 24, 6, 0, -4, -8 },
		Curl = { 0, 0, -4, -10, -20, -28 },
		Wave = 24,
		Rate = 4.6,
		Fire = 1.1,
	},
	Bristle = {
		Quick = 34,
		Ring = 0.5,
		Late = 0.006,
		Lean = { 0, 31, 62, 93, 124 },
		Back = { 56, 22, 8, 2, 0, 0 },
		Curl = { 0, 0, 0, 4, 8, 12 },
		Wave = 6,
		Rate = 14,
		Fire = 0.8,
	},
	-- The second pair whips round past the shoulders, both at once.
	Snatch = {
		Quick = 30,
		Ring = 0.6,
		Late = 0,
		Lean = { 0, 28, 54, 90, 118 },
		Back = { 46, 10, -22, -46, -62, -70 },
		Curl = { 0, 0, 0, 0, 0, 0 },
		Wave = 0,
		Rate = 6,
		Fire = 0.8,
	},
}

-- How wide a tail is at the end of each of its bones, half of it, in studs: what keeps two neighbours apart.
local WIDE = { 0.17, 0.32, 0.45, 0.4, 0.38, 0.12 }
-- How much of the wave goes aside, from the middle tail out: by its place, so all the gaps of the fan open and shut together and it
-- stays an even one. In and out of the fan each rolls in full.
local SWAY = { 0.3, 0.42, 0.7, 0.95, 1.15 }
-- Neighbours in the fan, from the middle out, a pair of each side after the other.
local PAIRS = { { 1, 2 }, { 1, 3 }, { 2, 4 }, { 3, 5 }, { 4, 6 }, { 5, 7 }, { 6, 8 }, { 7, 9 } }

-- What a tail is held out of: each limb's half size.
local LIMBS = {
	{ "Torso", Vector3.new(1, 1, 0.5) },
	{ "Head", Vector3.new(0.6, 0.62, 0.6) },
	{ "Right Arm", Vector3.new(0.5, 1, 0.5) },
	{ "Left Arm", Vector3.new(0.5, 1, 0.5) },
	{ "Right Leg", Vector3.new(0.5, 1, 0.5) },
	{ "Left Leg", Vector3.new(0.5, 1, 0.5) },
	-- The ghost fox's, while it is ridden.
	{ "FoxRump", Vector3.new(0.72, 0.62, 1.15) },
}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function between(range: { number }, random: Random): number
	return random:NextNumber(range[1], range[2])
end

-- The least turn that brings one way to another.
local function turnTo(from: Vector3, to: Vector3): CFrame
	local axis, share = from:Cross(to), from:Dot(to)
	if axis.Magnitude < 1e-5 then
		return if share > 0
			then CFrame.identity
			else CFrame.fromAxisAngle(from:Cross(Vector3.new(0.3, 0.5, 0.8)).Unit, math.pi)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, share))
end

function Motion.New(rig, stage)
	local tails = {}
	for index = 1, COUNT do
		local name = `Tail_{index}`
		local joint = rig.Joints[name]
		local bones, keys, ways, lengths = {}, {}, {}, {}
		for bone, told in joint.Bones do
			bones[bone], keys[bone] = Vector3.new(told[1], told[2], told[3]), `{name}.{bone}`
		end
		local turn = CFrame.Angles(math.rad(joint.Turn[1]), math.rad(joint.Turn[2]), math.rad(joint.Turn[3]))
		local dirs, speeds, frame = {}, {}, turn
		for bone = 1, BONES do
			local along = if bone < BONES
				then bones[bone + 1] - bones[bone]
				else (bones[BONES] - bones[BONES - 1]).Unit * FIRE
			ways[bone], lengths[bone] = along.Unit, along.Magnitude
			dirs[bone], speeds[bone] = frame * along.Unit, Vector3.zero
		end
		tails[index] = {
			Keys = keys,
			At = Vector3.new(joint.At[1], joint.At[2], joint.At[3]) - FEET,
			Turn = turn,
			Ways = ways,
			Lengths = lengths,
			-- How far out in the fan it is (0 the middle one), and its side: 1 the player's right, -1 their left, as the game's x.
			Order = index // 2,
			Side = if index == 1 then 0 elseif index % 2 == 0 then -1 else 1,
			Dirs = dirs,
			Speeds = speeds,
			Points = table.create(BONES, Vector3.zero),
			Moves = table.create(BONES, Vector3.zero),
			Mode = "Rest",
			Next = "Rest",
			NextAt = 0,
			Own = nil :: string?,
			OwnUntil = 0,
			-- Its wave's size and its fan's angles go over to a new mode's, they never jump.
			Wave = MODES.Rest.Wave,
			-- Its fire: how much longer it stands, and how fast that changes.
			Fire = 0,
			FireSpeed = 0,
			Ember = nil :: BasePart?,
			Shed = nil :: ParticleEmitter?,
			Trail = nil :: ParticleEmitter?,
			White = nil :: ParticleEmitter?,
		}
	end
	local fx = stage.Fx
	fx = fx and (fx:FindFirstChild("NineTails", true) or fx)
	local burst, burstFire
	if fx then
		for _, tail in tails do
			local ember = fx.Ember:Clone()
			ember.Parent = stage.Folder
			tail.Ember, tail.Shed, tail.Trail, tail.White = ember, ember.Shed, ember.Trail, ember.White
			ember.Shed.Enabled, ember.Trail.Enabled, ember.Glow.Enabled = true, true, true
			ember.Trail.Rate, ember.Glow.Rate = 0, 1.6
		end
		burst = fx.Burst:Clone()
		burst.Parent = stage.Folder
		burstFire = burst.Pixels
	end
	return {
		Rig = rig,
		Stage = stage,
		Tails = tails,
		Random = Random.new(stage.Seed + 9),
		Mode = "Rest",
		IsRunning = false,
		LastRun = 0,
		Ran = 0,
		WasInAir = false,
		ActAt = 2.2,
		SweepAt = -9,
		BristleUntil = 0,
		CoinAt = 0,
		HitAt = 0,
		IsBoss = false,
		-- One clock for all nine waves, so both sides roll together; its rate goes over to a new mode's.
		Phase = 0,
		Rate = MODES.Rest.Rate,
		Brush = 0,
		BrushSpeed = 0,
		Last = nil :: Vector3?,
		Velocity = Vector3.zero,
		Push = Vector3.zero,
		Burst = burst,
		BurstFire = burstFire,
	}
end

local function throwBurst(state, at: Vector3, many: number)
	if not state.Burst then return end
	state.Burst.CFrame = Rig.Real(state.Rig, CFrame.new(at))
	fxBudget.Emit(state.BurstFire, many)
end

-- One mode for all nine, each pair at its own moment, its two sides together.
local function turnAll(state, mode: string, clock: number)
	if state.Mode == mode then return end
	state.Mode = mode
	for _, tail in state.Tails do
		tail.Next, tail.NextAt = mode, clock + MODES[mode].Late * tail.Order
	end
end

-- What the whole of it is doing: read off the body every frame, so anything can be cut short.
local function quiet() end

local function decide(state, now)
	local clock, dt, stage = now.Clock, now.Dt, state.Stage
	-- On the ghost fox its starts, stops and jumps are the fox's to be heard.
	local isCarried = (stage.Shared.Ride or 0) > 0.4
	-- Told by which way its speed goes, so a start and a stop are answered on their first frames.
	local change = if dt > 0 then (now.Run - state.LastRun) / dt else 0
	state.LastRun = now.Run
	local isRunning = if state.IsRunning
		then now.Run > 0.04 and not (now.Run < 0.7 and change < -1.5)
		else now.Run > 0.04 and change > -0.5
	if now.InAir then isRunning = state.IsRunning end
	if isRunning ~= state.IsRunning then
		state.IsRunning = isRunning
		if isRunning then
			state.Ran = 0
			(if isCarried then quiet else stage.Beat)("Rise", clock)
		elseif state.Ran > 0.45 then
			(if isCarried then quiet else stage.Beat)("Open", clock)
			state.ActAt = clock + between(Tune.ACT_EVERY, state.Random)
		end
	end
	if isRunning then
		state.Ran += dt
	end
	if now.Jumped then (if isCarried then quiet else stage.Beat)("Spring", clock) end
	if now.InAir and now.Rise < 0 and not state.WasFalling then
		(if isCarried then quiet else stage.Beat)("Chute", clock)
	end
	state.WasFalling = now.InAir and now.Rise < 0

	-- A blow: every tail stands out at once and every fire goes white.
	if now.WasHit then
		if clock >= state.HitAt then
			state.HitAt = clock + between(Tune.ANSWER_EVERY, state.Random)
			state.BristleUntil = clock + Tune.BRISTLE_LONG
			stage.Beat("Shield", clock)
			for _, tail in state.Tails do
				tail.FireSpeed += 15
				if tail.White then fxBudget.Emit(tail.White, 1) end
			end
		end
	end
	local mode_: string? = nil
	local isBoss = now.Boss > 0.25
	if isBoss and not state.IsBoss then
		stage.Beat("Flare", clock)
		throwBurst(state, now.Root.Position + now.Root.LookVector * -1.2, 12)
	end
	state.IsBoss = isBoss

	local ride = stage.Shared.Ride or 0
	-- The fire the fox gave back.
	if stage.Shared.Returned and stage.Shared.Returned ~= state.Returned then
		state.Returned = stage.Shared.Returned
		for _, tail in state.Tails do
			tail.FireSpeed += 17
		end
	end
	if stage.Shared.IsPouring then mode_ = "Pour" end
	local mode = if clock < state.BristleUntil
		then "Bristle"
		elseif mode_ then mode_
		elseif ride > 0.4 and (isRunning or now.InAir) then "Ride"
		elseif ride > 0.4 and not isBoss then "Perch"
		elseif now.InAir then "Air"
		elseif isRunning then "Run"
		elseif isBoss then "Flare"
		else "Rest"
	turnAll(state, mode, clock)
	-- Standing about, now and then one great wave goes out through all of them.
	if (mode == "Rest" or mode == "Perch") and clock >= state.ActAt then
		state.ActAt, state.SweepAt = clock + between(Tune.ACT_EVERY, state.Random), clock
		stage.Beat("Whoosh", clock)
	end

	-- A coin: the second pair whips round and has it.
	if now.GotCoin and mode ~= "Bristle" and not now.InAir then
		if clock >= state.CoinAt then
			state.CoinAt = clock + between(Tune.ANSWER_EVERY, state.Random)
			for index = 4, 5 do
				local tail = state.Tails[index]
				tail.Own, tail.OwnUntil = "Snatch", clock + Tune.SNATCH_LONG
				tail.FireSpeed += 9
			end
			stage.Beat("Snatch", clock)
		else
			state.Tails[4].FireSpeed += 4
			state.Tails[5].FireSpeed += 4
		end
	end
end

-- How a place on a tail has to move to stand clear of the body, or nil. Out of the torso and the head it is always to the back; out of
-- an arm or a leg by the nearest side, never to the front.
local function clear(limbs, back: Vector3, at: Vector3, thick: number): Vector3?
	local moved: Vector3? = nil
	for index, limb in LIMBS do
		local frame, half = limbs[limb[1]], limb[2] :: Vector3
		if not frame then continue end
		local place = at + (moved or Vector3.zero)
		local q = frame:PointToObjectSpace(place)
		local x, y, z = half.X + thick - math.abs(q.X), half.Y + thick - math.abs(q.Y), half.Z + thick - math.abs(q.Z)
		if x <= 0 or y <= 0 or z <= 0 then continue end
		local push
		if index <= 2 then
			push = frame.LookVector * -(half.Z + thick - q.Z)
		elseif index == 7 then
			-- Off its back upward, off its side sideways.
			push = if y < x * 1.6 then frame.UpVector * y else frame.RightVector * (if q.X < 0 then -x else x)
		else
			local best = math.huge
			for axis, deep in { x, y, z } do
				local way = if axis == 1
					then frame.RightVector * (if q.X < 0 then -1 else 1)
					elseif axis == 2 then frame.UpVector * (if q.Y < 0 then -1 else 1)
					else frame.LookVector * (if q.Z < 0 then 1 else -1)
				if way:Dot(back) < -0.5 then
					-- Its near side is the front: the way round is through to the back.
					way, deep = -way, deep + 2 * math.abs(if axis == 1 then q.X elseif axis == 2 then q.Y else q.Z)
				end
				if deep < best then
					best, push = deep, way * deep
				end
			end
		end
		moved = (moved or Vector3.zero) + push
	end
	return moved
end

-- How near a tail may come to the middle of the wearer's screen, past its own fur, and the most it is moved for it, in studs.
local AIM_ROOM, AIM_MOST = 0.2, 0.7

-- No tail lies in another: neighbours that come nearer than their fur is wide push each other off, each by half. And on the wearer's
-- own screen (`aim`: their camera) none lies over what they aim at: it bends round it.
local function keepApart(tails, torso: CFrame, aim: CFrame?)
	for _ = 1, 3 do
		local isAny = false
		for _, tail in tails do
			local last = torso * tail.At
			for bone = 1, BONES do
				last += tail.Dirs[bone] * tail.Lengths[bone]
				tail.Points[bone], tail.Moves[bone] = last, Vector3.zero
			end
		end
		for _, pair in PAIRS do
			local one, other = tails[pair[1]], tails[pair[2]]
			for bone = 1, BONES do
				local between_ = other.Points[bone] - one.Points[bone]
				local far, need = between_.Magnitude, WIDE[bone] * 2
				if far >= need then continue end
				isAny = true
				local way = if far > 0.02 then between_ / far else torso.RightVector * other.Side
				local push = way * ((need - far) * 0.5)
				one.Moves[bone] -= push
				other.Moves[bone] += push
			end
		end
		if aim then
			for _, tail in tails do
				local last = aim:PointToObjectSpace(torso * tail.At)
				for bone = 1, BONES do
					local at = aim:PointToObjectSpace(tail.Points[bone])
					local along, from = Vector3.new(at.X - last.X, at.Y - last.Y, 0), Vector3.new(last.X, last.Y, 0)
					local share = if along.Magnitude > 0.01
						then math.clamp(-from:Dot(along) / along:Dot(along), 0, 1)
						else 1
					local near = from + along * share
					local far, need = near.Magnitude, WIDE[bone] + AIM_ROOM
					if bone > 1 and at.Z < 0 and far < need and far > 0.001 then
						isAny = true
						local push = aim:VectorToWorldSpace(near / far * math.min(need - far, AIM_MOST))
						tail.Moves[bone] += push * math.max(share, 0.5)
						tail.Moves[bone - 1] += push * (1 - share)
					end
					last = at
				end
			end
		end
		if not isAny then return end
		for _, tail in tails do
			local last = torso * tail.At
			for bone = 1, BONES do
				local dir = (tail.Points[bone] + tail.Moves[bone] - last).Unit
				tail.Dirs[bone] = dir
				last += dir * tail.Lengths[bone]
			end
		end
	end
end

-- A tail's ways, bent so that none of it is in the body.
local function holdOut(tail, limbs, torso: CFrame)
	local back = -torso.LookVector
	local last = torso * tail.At
	for bone = 1, BONES do
		local dir, long = tail.Dirs[bone], tail.Lengths[bone] + (if bone == BONES then tail.Fire else 0)
		local before = if bone == 1 then 0.2 else THICK[bone - 1]
		local isBent = false
		for _ = 1, 3 do
			local ends = clear(limbs, back, last + dir * long, THICK[bone])
			-- (The first bone's own middle is in the seat.)
			local middle = if bone == 1
				then nil
				else clear(limbs, back, last + dir * (long * 0.5), (before + THICK[bone]) / 2)
			if not ends and not middle then break end
			dir = (dir * long + (ends or Vector3.zero) + (middle or Vector3.zero) * 1.6).Unit
			isBent = true
		end
		if isBent then
			-- What would carry it on into the body goes.
			tail.Dirs[bone] = dir
			tail.Speeds[bone] = (tail.Speeds[bone] - dir * tail.Speeds[bone]:Dot(dir)) * 0.7
		end
		last += dir * long
	end
end

-- How the wearer's place gathers speed: what the air does to the fan as they start and stop.
local function feelPush(state, now)
	local dt, place = now.Dt, now.Root.Position
	if state.Last and dt > 0 then
		local fresh = (place - state.Last) / dt
		fresh = Vector3.new(fresh.X, 0, fresh.Z)
		if fresh.Magnitude > 60 then fresh = state.Velocity end
		state.Push = state.Push:Lerp((fresh - state.Velocity) / dt, 1 - math.exp(-dt * 18))
		state.Velocity = fresh
	end
	state.Last = place
end

function Motion.Step(state, now)
	local clock, dt, rig = now.Clock, now.Dt, state.Rig
	decide(state, now)
	feelPush(state, now)
	local torso = now.Limbs.Torso
	local steps = math.max(1, math.ceil(dt * 120))
	local h = dt / steps
	local rising = if now.InAir then now.Rise else 0
	-- In a turn all of it swings out, late, and past its place once.
	local turned = if state.IsRunning then math.clamp(now.Turn * 0.04, -0.1, 0.1) else 0
	for _ = 1, steps do
		state.BrushSpeed += (56 * (turned - state.Brush) - 7 * state.BrushSpeed) * h
		state.Brush = math.clamp(state.Brush + state.BrushSpeed * h, -0.25, 0.25)
	end
	local goingOver = 1 - math.exp(-dt * 6)
	-- The great wave that goes out now and then: up in a third of a second, gone by its end.
	local sweep = (clock - state.SweepAt) / Tune.SWEEP_LONG
	sweep = if sweep > 0 and sweep < 1 then smooth(sweep * 3) * (1 - smooth((sweep - 0.35) / 0.65)) else 0
	local rate = MODES[state.Mode].Rate * (1 + 1.3 * sweep)
	state.Rate += (rate - state.Rate) * goingOver
	state.Phase += state.Rate * dt
	-- The air it moves through: down as the player rises, up as they fall, back as they start.
	-- (Down only so far, the rest of it goes to the back: the upper ones never come down through the lower.)
	local blown = Vector3.yAxis * math.clamp(-rising * 0.05, -0.42, 0.4)
		- torso.LookVector * math.clamp(rising * 0.03, 0, 0.6)
		- state.Push * 0.0014
	-- The whole fan breathes: opens and shuts a little, slower than any wave.
	local breath = 3.5 * math.sin(clock * 0.9)

	for index, tail in state.Tails do
		if tail.Next ~= tail.Mode and clock >= tail.NextAt then tail.Mode = tail.Next end
		if tail.Own and clock >= tail.OwnUntil then tail.Own = nil end
		local mode = MODES[tail.Own or tail.Mode]
		tail.Wave += (mode.Wave * (1 + 0.75 * sweep) - tail.Wave) * goingOver
		local out = mode.Lean[tail.Order + 1] + breath * tail.Order * 0.5
		local side = tail.Side
		for bone = 1, BONES do
			-- The wave: aside in the fan's plane and, a quarter behind, in and out of it, so a tip draws a slow ring. It grows toward the tip
			-- and each pair is a little behind the one inside it; both sides are each other's mirror.
			local ramp = ((bone - 0.55) / 5.45) ^ 0.9
			local at = state.Phase - bone * 0.95 - tail.Order * 0.25
			local aside = tail.Wave * ramp * SWAY[tail.Order + 1] * (math.sin(at) + 0.2 * math.sin(at * 1.73))
			local inOut = tail.Wave * 0.75 * ramp * math.sin(at - 1.4)
			local lean = math.rad(out + mode.Curl[bone] * tail.Order / 4 + aside)
			local deep = math.rad(mode.Back[bone] + inOut)
			local want = Vector3.new(
				(if side == 0 then 1 else side) * math.sin(lean) * math.cos(deep),
				math.cos(lean) * math.cos(deep),
				math.sin(deep)
			)
			if bone == BONES then
				-- The fire licks on its own.
				want += Vector3.new(
					0.16 * math.sin(clock * 7.1 + index * 2) + 0.1 * math.sin(clock * 11.7 + index),
					0,
					0.13 * math.sin(clock * 8.3 + index * 3.1)
				)
			end
			if state.Brush ~= 0 then
				local swung = state.Brush * (0.5 + 0.1 * bone)
				local sine, cosine = math.sin(swung), math.cos(swung)
				want = Vector3.new(want.X * cosine + want.Y * sine, want.Y * cosine - want.X * sine, want.Z)
			end
			local target = (torso:VectorToWorldSpace(want) + blown * (0.15 + 0.17 * bone)).Unit
			local quick, ring = mode.Quick * (1.22 - 0.095 * bone), mode.Ring
			local dir, speed = tail.Dirs[bone], tail.Speeds[bone]
			for _ = 1, steps do
				local aside_ = target - dir * target:Dot(dir)
				local off = aside_.Magnitude
				if off < 0.02 and target:Dot(dir) < 0 then
					aside_, off = -torso.LookVector, 1
				end
				local pull = if off > 1e-5 then aside_ / off * math.atan2(off, target:Dot(dir)) else Vector3.zero
				speed += (pull * (quick * quick) - speed * (2 * ring * quick)) * h
				if speed.Magnitude > 45 then speed = speed.Unit * 45 end
				dir = (dir + speed * h).Unit
				speed -= dir * speed:Dot(dir)
			end
			tail.Dirs[bone], tail.Speeds[bone] = dir, speed
		end

		-- Its fire: drawn out before a boss, never still.
		local fireAim = mode.Fire
			+ 0.35 * sweep
			+ 0.07 * math.sin(clock * 6.3 + index * 1.9)
			+ 0.05 * math.sin(clock * 10.1 + index * 4.1)
		for _ = 1, steps do
			tail.FireSpeed += (260 * (fireAim - tail.Fire) - 15 * tail.FireSpeed) * h
			tail.Fire = math.clamp(tail.Fire + tail.FireSpeed * h, -0.12, 1.5)
		end
	end

	keepApart(state.Tails, torso, now.Aim)
	for _, tail in state.Tails do
		holdOut(tail, now.Limbs, torso)

		local frame = tail.Turn
		for bone = 1, BONES do
			local way = frame:VectorToObjectSpace(torso:VectorToObjectSpace(tail.Dirs[bone]))
			local own = turnTo(tail.Ways[bone], way)
			frame *= own
			if bone == BONES then
				own += way * tail.Fire
			end
			Rig.Set(rig, tail.Keys[bone], own)
		end
	end
end

-- The fires' pixels, once the tails are where they are.
function Motion.After(state, now)
	local tips = state.Stage.Shared.Tips or {}
	state.Stage.Shared.Tips = tips
	for index, tail in state.Tails do
		tips[index] = Rig.At(state.Rig, tail.Keys[BONES]).Position + tail.Dirs[BONES] * 0.5
	end
	local isFast = now.Run > 0.4 or now.InAir
	local rate = if isFast then 0 elseif state.Mode == "Flare" then 3.6 else 2.4
	local trail = if isFast then 6.5 else 0
	for _, tail in state.Tails do
		if not tail.Ember then return end
		local at = Rig.At(state.Rig, tail.Keys[BONES])
		tail.Ember.CFrame = Rig.Real(state.Rig, CFrame.new(at.Position + tail.Dirs[BONES] * 0.25))
		if tail.Shed.Rate ~= rate then
			tail.Shed.Rate, tail.Trail.Rate = rate, trail
		end
	end
end

return Motion
