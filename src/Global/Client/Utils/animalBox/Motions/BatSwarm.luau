-- The Bat Swarm: nine bats that each fly for themselves round their player. A bat is a body on springs after a place that
-- never stops wandering; how it looks, tips and beats its wings is read off how it flies. What the colony does together
-- (hang and land, gather and burst, close in on a boss) only says where each wants to be.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local COUNT = 9
local SCALE = 0.78 / 8
-- From a bat's middle down to its toes.
local TOE = 5 * SCALE
-- Kit pixels in the bat's own middle: the eyes' line, for their streak.
local EYES = Vector3.new(0, 3.1, -3.3) * SCALE

local Tune = {
	-- The column: how long it winds up, and how often it comes while its player stands.
	GATHER_LONG = 2.1,
	GATHER_EVERY = { 8, 14 },
	REST_AFTER = 2,
	STAY_LONG = 7.5,
	-- Seconds between two answers to a blow, and to a coin: in a wave both come all the time.
	ANSWERS_EVERY = { 4.5, 6 },
	-- Studs a second a burst and a blow throw them at, and the start a blow between two answers gives them.
	BURST = 21,
	SCATTER = 19,
	START = 3.5,
	-- As its player sets off: up, and out to its side.
	OFF_UP = 9,
	OFF_OUT = 5,
	-- How much of its player's change of speed a bat has at once: the less, the further it is left behind.
	CARRIED = 0.9,
	-- How much of the player's own speed a bat flies at by itself: the rest it has to catch up, so the flock streams.
	KEEPS_UP = 0.9,
	HARDEST = 95,
}

-- Its lane round a standing player: how wide, how deep, high on their left, low on their right, how fast round (radians
-- a second), how stiffly it holds it, its wing rate, where it starts.
local LANES = {
	{ 4.4, 3.6, -0.4, -1.5, 0.74, 3.4, 5.5, 2.1 },
	{ 4.2, 3.3, 1.1, -1.1, 0.86, 3.9, 6.3, 5.0 },
	{ 3.7, 3.7, -1.3, -1.8, 0.69, 3.1, 5.2, 5.9 },
	{ 5.5, 4.0, 0.6, -0.5, 0.79, 3.5, 6.0, 1.3 },
	{ 4.2, 3.9, 3.7, -0.9, 0.93, 4.2, 6.6, 4.4 },
	{ 4.9, 3.8, -1.1, -1.7, 0.63, 3.0, 5.4, 2.9 },
	{ 3.6, 3.3, 4.5, -0.6, 0.83, 3.7, 6.8, 3.7 },
	{ 5.6, 4.3, 2.4, -0.8, 0.71, 3.3, 5.7, 4.75 },
	{ 4.0, 4.1, 0.2, -1.9, 0.9, 3.8, 6.1, 0.4 },
}
-- The places beside a running player: to their right, up, behind. A loose V at their shoulders and head, clear of the aim on
-- the right and of the line from the camera to their back. The first four are its right arm, near to far: three or four fly there.
local TAIL = {
	Vector3.new(4.2, -0.3, -0.2),
	Vector3.new(5.5, 0.2, 1),
	Vector3.new(6.8, -0.2, 2.1),
	Vector3.new(7.4, 0.9, 2.7),
	Vector3.new(-2.9, 0.9, -0.1),
	Vector3.new(-4, 1.9, 0.7),
	Vector3.new(-4.4, 0, 0.9),
	Vector3.new(-5.5, 1.1, 1.6),
	Vector3.new(-6.2, 2.3, 2.4),
	Vector3.new(-6.6, 0.2, 2.5),
}
local RIGHT = 4
-- What a resting bat holds: the head, the right hand, the left.
local HEAD = 0
local HOLDS = { 1, HEAD, -1 }

-- The owner's aim, from 12 studs behind them over their right shoulder: a line nothing rests on.
local AIM_FROM, AIM_WAY = Vector3.new(3, 3.4, 12), Vector3.new(-1.4, -2.4, -18).Unit
local AIM_CLEAR = 2.5

local FLY, HANG, PERCH, SCATTER, SNATCH, DRIFT = 1, 2, 3, 4, 5, 6

type TBat = {
	Name: string,
	Keys: { string },
	Base: CFrame,
	Eyes: Trail?,
	Mode: number,
	-- 1 their right hand, -1 the left, 0 the head.
	Side: number,
	Since: number,
	Until: number,
	Spot: Vector3,
	Speed: Vector3,
	Want: Vector3,
	WantSpeed: Vector3,
	Pull: Vector3,
	Way: number,
	Yaw: number,
	YawSpeed: number,
	Pitch: number,
	PitchSpeed: number,
	Bank: number,
	BankSpeed: number,
	Roll: number,
	Beat: number,
	Glide: number,
	Effort: number,
	NextDip: number,
	DipUntil: number,
	Cloak: number,
	CloakSpeed: number,
	Stretch: number,
	HeadYaw: number,
	HeadYawSpeed: number,
	HeadPitch: number,
	HeadPitchSpeed: number,
	Swing: number,
	SwingSpeed: number,
	IsHeld: boolean,
	Held: number,
	From: CFrame,
	World: CFrame,
	-- Which of TAIL's places is its own.
	Tail: number,
}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- A spring's next speed: `rate` radians a second, `damping` 1 for no overshoot.
local function pulled(at: number, speed: number, want: number, rate: number, damping: number, dt: number): number
	return speed + ((want - at) * rate * rate - 2 * damping * rate * speed) * dt
end

local function wrapped(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function Motion.New(rig: any, stage: any): any
	local random = Random.new(stage.Seed + 11)
	local bats: { TBat } = {}
	for index = 1, COUNT do
		local name = `Bat_{index}`
		local joint = rig.Joints[name]
		local at, turn = joint.At, joint.Turn
		local keys = {}
		for bone = 1, 6 do
			keys[bone] = `{name}.{bone}`
		end
		bats[index] = {
			Name = name,
			Keys = keys,
			Base = CFrame.new(at[1], at[2] - 3, at[3])
				* CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3])),
			Eyes = nil,
			Mode = FLY,
			Side = 0,
			Since = 0,
			Until = 0,
			Spot = Vector3.zero,
			Speed = Vector3.zero,
			Want = Vector3.zero,
			WantSpeed = Vector3.zero,
			Pull = Vector3.zero,
			Way = LANES[index][8],
			Yaw = 0,
			YawSpeed = 0,
			Pitch = 0,
			PitchSpeed = 0,
			Bank = 0,
			BankSpeed = 0,
			Roll = 0,
			Beat = random:NextNumber(0, 6),
			Glide = 0,
			Effort = 0,
			NextDip = random:NextNumber(0.6, 4),
			DipUntil = 0,
			Cloak = 0,
			CloakSpeed = 0,
			Stretch = 0,
			HeadYaw = 0,
			HeadYawSpeed = 0,
			HeadPitch = 0,
			HeadPitchSpeed = 0,
			Swing = 0,
			SwingSpeed = 0,
			IsHeld = false,
			Held = 0,
			From = CFrame.identity,
			World = CFrame.identity,
			Tail = index,
		}
		local streak = stage.Fx and stage.Fx:FindFirstChild("Eyes", true)
		if streak then
			local part = rig.Parts[name]
			local middle = Vector3.new(joint.Mid[1], joint.Mid[2], joint.Mid[3])
			local line = streak:Clone()
			for side = -1, 1, 2 do
				local pin = Instance.new("Attachment")
				pin.Position = EYES + Vector3.new(0, side * 0.09, 0) - middle
				pin.Parent = part
				if side < 0 then
					line.Attachment0 = pin
				else
					line.Attachment1 = pin
				end
			end
			line.Enabled = false
			line.Parent = part
			bats[index].Eyes = line
		end
	end
	local burst, smoke = nil, nil
	if stage.Fx then
		burst, smoke = stage.Fx:FindFirstChild("Burst", true), stage.Fx:FindFirstChild("Smoke", true)
		burst, smoke = burst and burst:Clone(), smoke and smoke:Clone()
		if burst and smoke then
			burst.Parent, smoke.Parent = stage.Folder, stage.Folder
		end
	end
	return {
		Rig = rig,
		Stage = stage,
		Random = random,
		Bats = bats,
		Burst = burst,
		Smoke = smoke,
		IsNew = true,
		IsOff = false,
		-- The height they fly by: the player's own, late.
		High = 0,
		-- Where they last stood on something.
		Stand = 0,
		-- 0 a player who stands, 1 one at a run.
		Run = 0,
		-- A player just come in has stood a moment already: the first of them settle at once.
		Stood = stage.Stood or 1.5,
		Rests = 0,
		Gather = -1,
		NextGather = stage.GatherAt or random:NextNumber(Tune.GATHER_EVERY[1], Tune.GATHER_EVERY[2]),
		Spin = 0,
		Ring = 0,
		RingWay = 0,
		BurstAt = -10,
		NextFlap = 0.4,
		QuietUntil = 0,
		NextSnatch = 0,
		NextScatter = 0,
		Yawned = false,
	}
end

local function beat(state: any, what: string, clock: number)
	state.Stage.Beat(what, clock)
end

local function setMode(bat: TBat, mode: number, clock: number)
	bat.Mode, bat.Since = mode, clock
end

-- A resting bat lets go: thrown off its perch, its wings out at once.
local function letGo(state: any, bat: TBat, clock: number, away: Vector3)
	if bat.Mode ~= HANG and bat.Mode ~= PERCH then return end
	setMode(bat, FLY, clock)
	if bat.IsHeld then
		bat.Spot = bat.World.Position
		bat.Speed = away
		-- Off a hand it falls head down and rolls upright as its wings catch: carried on from how it hung.
		local _, yaw = bat.World:ToOrientation()
		if bat.World.UpVector.Y < 0 then
			bat.Roll = math.pi
			yaw += 0
		end
		bat.Yaw, bat.YawSpeed = yaw, 0
		bat.Pitch, bat.Bank = 0, 0
	end
	bat.IsHeld = false
	bat.CloakSpeed = -14
	bat.Effort = 1.4
end

-- Where a bat flying free wants to be round its player: in the player's own frame, level with the floor.
local function wander(state: any, bat: TBat, index: number, clock: number): Vector3
	local lane = LANES[index]
	local own = index * 7.31
	local x = math.sin(bat.Way) * lane[1] * (1 + 0.2 * math.noise(own, clock * 0.31))
	local z = math.cos(bat.Way) * lane[2] * (1 + 0.2 * math.noise(own + 3, clock * 0.27))
	-- High on the left and low on the right, where the aim passes; low before the face; behind them, over or under the back.
	local low = math.max(smooth((x + 1.2) / 3), smooth((-z - 0.6) / 1.6) * (if lane[3] > 3 then 0 else 1))
	local y = mix(lane[3], lane[4], low) + 0.75 * math.noise(own + 9, clock * 0.42)
	local behind = smooth(z / 2) * math.exp(-(x / 1.7) ^ 2)
	if y > 0.8 then
		y += behind * math.max(0, 3.1 - y)
	else
		y += behind * math.min(0, -1.5 - y)
	end
	local standing = Vector3.new(x, y, z)
	local tail = TAIL[bat.Tail]
		+ Vector3.new(
			1.1 * math.noise(own + 21, clock * 0.55),
			1 * math.noise(own + 27, clock * 0.7),
			2 * math.noise(own + 33, clock * 0.45)
		)
	local at = standing:Lerp(tail, state.Run)
	local off = at - AIM_FROM
	local near = off - AIM_WAY * off:Dot(AIM_WAY)
	local gap = near.Magnitude
	if gap < AIM_CLEAR and gap > 1e-3 then
		at += near / gap * (AIM_CLEAR - gap) * 1.2
	end
	return at
end

-- Off: each to the place in the V on its own side, so none crosses the back, up and out as its player leaves.
local function setOff(state: any, now: any)
	local upright = CFrame.new(now.Root.Position) * CFrame.Angles(0, now.Heading, 0)
	local order = table.clone(state.Bats)
	table.sort(order, function(a: TBat, b: TBat): boolean
		return upright:PointToObjectSpace(a.Spot).X > upright:PointToObjectSpace(b.Spot).X
	end)
	local fourth = upright:PointToObjectSpace(order[RIGHT].Spot).X
	local many = if fourth > 0.5 then RIGHT else RIGHT - 1
	for place, bat: TBat in order do
		bat.Tail = if place <= many then place else COUNT + RIGHT + 1 - place
		if bat.Mode == SCATTER then continue end
		local side = if place <= many then 1 else -1
		bat.Speed += upright:VectorToWorldSpace(Vector3.new(side * Tune.OFF_OUT, Tune.OFF_UP, -2))
		bat.Effort = 1.4
	end
end

-- The flying bat that has the least way to a hand, on that hand's own side, or to the head: none crosses the body.
local function nearest(state: any, now: any, side: number): number?
	local goal = if side == HEAD then Vector3.new(0, 3, 0) else Vector3.new(side * 2.2, -1.4, 0)
	local best, least = nil, 1e9
	for index, bat in state.Bats do
		if bat.Mode ~= FLY then continue end
		local at = now.Root:PointToObjectSpace(bat.Spot)
		local far = (at - goal).Magnitude + (if side ~= HEAD and at.X * side < 0.8 then 6 else 0)
		if far < least then
			best, least = index, far
		end
	end
	return best
end

local function director(state: any, now: any, dt: number)
	local clock = now.Clock
	local bats: { TBat } = state.Bats
	local isStill = now.Run < 0.2 and not now.InAir
	local isBoss = now.Boss > 0.25
	state.Run += (now.Run - state.Run) * (1 - math.exp(-dt * 5))
	if isStill then
		state.Stood += dt
	else
		state.Stood, state.Rests = 0, 0
	end
	local isOff = now.Run > 0.2 and not state.IsOff
	state.IsOff = now.Run > 0.2

	-- The boss's ring closes and opens.
	local wasRing = state.Ring
	state.Ring += ((if isBoss then 1 else 0) - state.Ring) * (1 - math.exp(-dt * (if isBoss then 5 else 2.6)))
	state.RingWay += dt * (4.4 + 0.5 * math.noise(clock * 0.8, 4))
	if isBoss and wasRing < 0.05 and state.Ring >= 0.05 then beat(state, "Ring", clock) end

	-- A runner, a blow or a boss: whoever hangs or sits is off at once, one a moment after the other.
	local isRude = not isStill or now.WasHit or isBoss
	if isRude then
		local left = false
		for _, bat in bats do
			if bat.Mode == HANG or bat.Mode == PERCH then
				left = left or bat.IsHeld
				local side = bat.Side
				letGo(
					state,
					bat,
					clock,
					now.Root:VectorToWorldSpace(Vector3.new(side * 5, if side == 0 then 9 else 1, 5))
						+ Vector3.new(0, 2, 0)
				)
			end
		end
		if left then beat(state, "Leave", clock) end
	end
	if not isStill or isBoss then
		if state.Gather >= 0 then state.Gather = -1 end
	end

	if isOff then setOff(state, now) end

	if now.WasHit and clock < state.NextScatter then
		for _, bat in bats do
			bat.Speed += Vector3.new(0, Tune.START * state.Random:NextNumber(0.3, 1), 0)
		end
	elseif now.WasHit then
		state.NextScatter = clock + state.Random:NextNumber(Tune.ANSWERS_EVERY[1], Tune.ANSWERS_EVERY[2])
		beat(state, "Scatter", clock)
		state.QuietUntil = clock + 0.7
		for index, bat in bats do
			-- Out to both sides, up and ahead: thrown back, one would fill its player's screen.
			local side = if index % 2 == 0 then 1 else -1
			local around = side * (0.95 + 0.9 * ((index * 5) % COUNT) / COUNT)
			local out = now.Root:VectorToWorldSpace(
				Vector3.new(
					math.sin(around),
					if side > 0 then 0.1 else state.Random:NextNumber(0.3, 0.8),
					-math.cos(around)
				)
			)
			bat.Speed += out * Tune.SCATTER * state.Random:NextNumber(0.8, 1.15)
			bat.Roll += state.Random:NextNumber(3, 6) * (if index % 2 == 0 then 1 else -1)
			setMode(bat, SCATTER, clock)
			-- They come back one by one.
			bat.Until = clock + 0.35 + ((index * 4) % COUNT) * 0.13
			bat.Effort = 1.5
		end
	end

	if now.GotCoin and clock >= state.NextSnatch and state.Gather < 0 and not isBoss then
		local aim = now.Root * Vector3.new(0, -0.2, -2.2)
		local best, least = nil, 1e9
		for _, bat in bats do
			if bat.Mode ~= FLY then continue end
			local far = (bat.Spot - aim).Magnitude
			if far < least then
				best, least = bat, far
			end
		end
		if best then
			setMode(best, SNATCH, clock)
			best.Until = clock + 0.34
			best.Effort = 1.6
			state.NextSnatch = clock + state.Random:NextNumber(Tune.ANSWERS_EVERY[1], Tune.ANSWERS_EVERY[2])
			beat(state, "Snatch", clock)
		end
	end

	if isStill and not isBoss then
		-- The colony's own act: winds up round its player, and flies apart.
		if state.Gather < 0 then
			state.NextGather -= dt
			if state.NextGather <= 0 and clock - state.BurstAt > 3 then
				state.Gather, state.Spin = 0, 0
				beat(state, "Gather", clock)
			end
		else
			local before = state.Gather
			state.Gather += dt
			state.Spin += dt * mix(2.6, 8.5, smooth(state.Gather / Tune.GATHER_LONG))
			for _, bat in bats do
				local isHead = bat.Side == HEAD
				local mine = 0.2 + (if isHead then 0.33 else 0.12 * bat.Side)
				if before < mine and state.Gather >= mine then
					letGo(state, bat, clock, Vector3.new(0, if isHead then 6 else -1, 0) + now.Root.LookVector * -3)
				end
			end
			if state.Gather >= Tune.GATHER_LONG then
				state.Gather = -1
				state.BurstAt = clock
				state.NextGather = state.Random:NextNumber(Tune.GATHER_EVERY[1], Tune.GATHER_EVERY[2])
				state.Stood, state.Rests = -1.6, 0
				beat(state, "Burst", clock)
				for index, bat in bats do
					local out = (bat.Spot - now.Root.Position) * Vector3.new(1, 0, 1)
					out = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
					-- The one that would fly at its player's own camera goes up instead.
					local back = math.max(0, -out:Dot(now.Root.LookVector))
					out = (out + now.Root.LookVector * back * 0.7 + Vector3.yAxis * back * 0.5).Unit
					bat.Speed = bat.Speed * 0.3
						+ out * Tune.BURST * state.Random:NextNumber(0.85, 1.2)
						+ Vector3.yAxis * state.Random:NextNumber(1, 6)
					setMode(bat, DRIFT, clock)
					bat.Until = clock + 0.75 + index * 0.09
					bat.Effort = 0.5
				end
			end
		end
		-- Stood long enough: two hang from the hands, one takes the head.
		if state.Gather < 0 and state.Stood >= Tune.REST_AFTER and state.Rests < 3 and state.NextGather > 2 then
			if state.Stood >= Tune.REST_AFTER + state.Rests * 0.28 then
				state.Rests += 1
				local side = HOLDS[state.Rests]
				local index = nearest(state, now, side)
				if index then
					local bat = bats[index]
					bat.Side = side
					setMode(bat, if side == HEAD then PERCH else HANG, clock)
					bat.IsHeld = false
					bat.Effort = 0.8
					if side == HEAD then state.Yawned = false end
				end
			end
		end
	end
end

-- Where the thing a resting bat holds is, and how the bat would sit there: the hand's underside, the head's top.
local function seat(bat: TBat, now: any, upright: CFrame): CFrame
	if bat.Side == HEAD then return CFrame.new((now.Limbs.Head * CFrame.new(0, 0.6, 0)).Position) * upright.Rotation end
	local side = bat.Side
	local arm = now.Limbs[if side > 0 then "Right Arm" else "Left Arm"]
	return CFrame.new((arm * CFrame.new(side * 0.2, -0.97, 0.05)).Position) * upright.Rotation
end

local function fly(state: any, bat: TBat, index: number, now: any, upright: CFrame, rootSpeed: Vector3, dt: number)
	local clock = now.Clock
	local lane = LANES[index]
	local rate, damping, feed = lane[6], 0.62, Tune.KEEPS_UP
	-- Round its lane, a little away from whoever flies there too, or in time they all come round in one bunch.
	local apart = 0
	for other, near in state.Bats do
		if other ~= index then
			apart += math.sin(bat.Way - near.Way) + 0.5 * math.sin(2 * (bat.Way - near.Way))
		end
	end
	local round = lane[5] * (1 + 0.55 * math.noise(index * 3.7, clock * 0.23)) + math.clamp(apart * 0.16, -0.45, 0.5)
	-- Behind a runner it has a place of its own, and starts round from there when they stop.
	local tail = TAIL[bat.Tail]
	-- It hurries across its player's back, and lingers where it hides nobody.
	round *= mix(0.8, 2.1, smooth((math.cos(bat.Way) - 0.55) / 0.4))
	bat.Way += dt * mix(round, 3 * math.sin(math.atan2(tail.X, tail.Z) - bat.Way), smooth(state.Run * 1.5))
	local want
	if bat.Mode == SNATCH then
		-- Past its player's side, where they see it: the coins come in from ahead.
		local side = if upright:PointToObjectSpace(bat.Spot).X < 0 then -1 else 1
		want = upright * Vector3.new(side * 2.3, if side < 0 then 0.4 else -0.5, -2.4)
		rate, damping, feed = 13, 0.7, 1
		if clock >= bat.Until then
			setMode(bat, FLY, clock)
			-- Off with it: a roll, up and away.
			bat.Roll += 2 * math.pi
			bat.Speed += Vector3.new(0, 6, 0) + upright.RightVector * (if upright:PointToObjectSpace(bat.Spot).X
					< 0
				then -7
				else 7)
		end
	elseif bat.Mode == HANG or bat.Mode == PERCH then
		local held = seat(bat, now, upright)
		local side = bat.Side
		want = held.Position
			+ (
				if side ~= HEAD
					then upright:VectorToWorldSpace(Vector3.new(side * 0.35, 0.05, -0.55))
					else Vector3.new(0, 0.75, 0)
			)
		rate, damping, feed = 7.5, 0.85, 1
	elseif state.Gather >= 0 then
		-- The column: two strands winding up it, tighter and faster to the end.
		local share = smooth(state.Gather / Tune.GATHER_LONG)
		local around = state.Spin + index * 2 * math.pi * 4 / COUNT + bat.Way * 0
		local wide = mix(3.5, 2.35, share)
		local high = mix(-1.9 + 0.12 * index, -1.7 + (index - 1) / (COUNT - 1) * 6.4, share)
		want = upright * Vector3.new(math.sin(around) * wide, high, math.cos(around) * wide)
		rate, damping, feed = mix(4, 11, smooth(state.Gather / 0.8)), 0.8, 1
	else
		want = upright * wander(state, bat, index, clock)
		if state.Ring > 0.02 then
			local around = state.RingWay + index * 2 * math.pi / COUNT + 0.25 * math.noise(index * 5.1, clock * 0.9)
			local wide = 2.95 + 0.35 * math.noise(index * 2.3, clock * 1.1)
			local ring = Vector3.new(
				math.sin(around) * wide,
				-0.75 - 0.5 * math.sin(around) + 0.4 * math.sin(round * 2 + index * 1.7),
				math.cos(around) * wide
			)
			want = want:Lerp(upright * ring, smooth(state.Ring))
			rate, damping, feed = mix(rate, 10, state.Ring), mix(damping, 0.8, state.Ring), 1
		end
		if bat.Mode == DRIFT then
			-- Let go: it sails out and comes about by itself.
			local back = smooth((clock - bat.Since) / (bat.Until - bat.Since))
			rate, damping = mix(0.9, rate, back), mix(1.1, damping, back)
			if clock >= bat.Until then setMode(bat, FLY, clock) end
		elseif bat.Mode == SCATTER then
			rate, damping = 0.6, 2.2
			if clock >= bat.Until then setMode(bat, FLY, clock) end
		elseif clock - bat.Since < 1 then
			-- Just back to flying: it takes hold of its lane gently.
			rate *= mix(0.55, 1, clock - bat.Since)
		end
	end
	-- How fast the place itself moves; one that jumped is no speed.
	local moved = want - bat.Want
	local wantSpeed = if dt > 0 and moved.Magnitude < 4 then moved / dt else rootSpeed
	bat.Want = want
	bat.WantSpeed = bat.WantSpeed:Lerp(wantSpeed, 1 - math.exp(-dt * 20))
	local carried = bat.WantSpeed * feed

	-- A dip: it lets itself fall a quarter second on open wings, and beats its way up again.
	if bat.Mode == FLY and clock >= bat.NextDip then
		bat.NextDip = clock + state.Random:NextNumber(1.8, 4.6)
		bat.DipUntil = clock + state.Random:NextNumber(0.22, 0.34)
	end
	local isDip = clock < bat.DipUntil
		and state.Gather < 0
		and state.Ring < 0.3
		and (bat.Mode == FLY or bat.Mode == DRIFT)
	local steps = math.clamp(math.ceil(dt * 120), 1, 5)
	local h = dt / steps
	local push = Vector3.zero
	if isDip then push = Vector3.new(0, -15, 0) end
	if bat.Mode ~= SCATTER then
		-- Clumsy: small shoves it did not ask for.
		push += Vector3.new(
			math.noise(index * 1.9, clock * 2.3, 1),
			math.noise(index * 1.9, clock * 2.7, 5),
			math.noise(index * 1.9, clock * 2.1, 9)
		) * 9
	end
	-- Clear of the others, and of its player's body.
	if bat.Mode == FLY or bat.Mode == DRIFT then
		for other, near in state.Bats do
			if other == index then continue end
			local off = bat.Spot - near.Spot
			local gap = off.Magnitude
			if gap < 2.3 and gap > 0.01 then
				push += off / gap * (2.3 - gap) * 34
			end
		end
	end
	if bat.Mode ~= HANG and bat.Mode ~= PERCH then
		local off = upright:PointToObjectSpace(bat.Spot)
		local flat = Vector3.new(off.X * 0.8, 0, off.Z)
		local gap = flat.Magnitude
		if gap < 2 and off.Y > -3.4 and off.Y < 2.7 and gap > 0.01 then
			push += upright:VectorToWorldSpace(flat / gap) * (2 - gap) * 90
		end
		-- And out of the line of their player's aim, wherever it was thrown.
		if state.Gather < 0 then
			local from = off - AIM_FROM
			local near = from - AIM_WAY * from:Dot(AIM_WAY)
			local wide = near.Magnitude
			if wide < 2.4 and wide > 0.01 then
				push += upright:VectorToWorldSpace(near / wide) * (2.4 - wide) * 70
			end
		end
	end
	-- Beside a runner, never below the waist, never between them and the camera behind them.
	if state.Run > 0.08 and bat.Mode ~= SNATCH then
		local share = math.min(1, state.Run * 3)
		local off = upright:PointToObjectSpace(bat.Spot)
		local side = if bat.Tail <= RIGHT then 1 else -1
		local aside = if off.Z > -0.4 then math.max(0, 2.7 - off.X * side) else 0
		push += upright:VectorToWorldSpace(
			Vector3.new(
				side * aside * 60,
				math.max(0, -0.5 - off.Y) * 90 + math.min(aside, 1) * 22,
				-math.max(0, off.Z - 2.6) * 90
			)
		) * share
	end
	local spot, speed = bat.Spot, bat.Speed
	local pull = Vector3.zero
	for _ = 1, steps do
		pull = (want - spot) * rate * rate + (carried - speed) * 2 * damping * rate + push
		local size = pull.Magnitude
		if size > Tune.HARDEST * (if state.Gather >= 0 or state.Ring > 0.4 or bat.Mode == SNATCH then 2.4 else 1) then
			pull *= Tune.HARDEST * (if state.Gather >= 0 or state.Ring > 0.4 or bat.Mode == SNATCH then 2.4 else 1) / size
		end
		speed += pull * h
		spot += speed * h
	end
	-- Never under the floor.
	local floor = now.Root.Y - 3 + 0.75
	if spot.Y < floor and not now.InAir then
		spot = Vector3.new(spot.X, floor, spot.Z)
		speed = Vector3.new(speed.X, math.max(speed.Y, 0), speed.Z)
	end
	bat.Spot, bat.Speed = spot, speed
	bat.Pull = bat.Pull:Lerp(pull, 1 - math.exp(-dt * 12))

	-- Its attitude, read off its flight.
	local flat = Vector3.new(speed.X, 0, speed.Z)
	local fast = flat.Magnitude
	local wantYaw = bat.Yaw
	if bat.Mode == HANG then
		wantYaw = bat.Yaw + wrapped(select(2, upright:ToOrientation()) + bat.Side * 0.35 - bat.Yaw)
	elseif fast > 0.9 then
		wantYaw = bat.Yaw + wrapped(math.atan2(-speed.X, -speed.Z) - bat.Yaw)
	end
	local right = Vector3.new(math.cos(bat.Yaw), 0, -math.sin(bat.Yaw))
	local wantBank = math.clamp(-bat.Pull:Dot(right) / 26, -1, 1) * 0.95
	local wantPitch = math.clamp(0.1 + fast * 0.034 - speed.Y * 0.035, -0.45, 0.75)
	for _ = 1, steps do
		bat.YawSpeed = pulled(bat.Yaw, bat.YawSpeed, wantYaw, 9.5, 0.8, h)
		bat.Yaw += bat.YawSpeed * h
		bat.BankSpeed = pulled(bat.Bank, bat.BankSpeed, wantBank, 11, 0.6, h)
		bat.Bank += bat.BankSpeed * h
		bat.PitchSpeed = pulled(bat.Pitch, bat.PitchSpeed, wantPitch, 10, 0.65, h)
		bat.Pitch += bat.PitchSpeed * h
	end
	bat.Roll *= math.exp(-dt * 5.5)

	-- Its wings: quicker as it climbs or is late, still as it dips or sails out.
	local climbs = math.clamp((speed.Y - rootSpeed.Y) * 0.32, -0.5, 1.8)
	local late = math.clamp(((want - spot).Magnitude - 1) * 0.3, 0, 1.4)
	bat.Effort = math.max(bat.Effort * math.exp(-dt * 2.2), 0)
	local isSailing = isDip or (bat.Mode == DRIFT and clock - bat.Since < 0.42)
	bat.Glide += ((if isSailing then 1 else 0) - bat.Glide) * (1 - math.exp(-dt * (if isSailing then 16 else 11)))
	local wingRate = (lane[7] + 0.5 * math.noise(index * 9.1, clock * 0.8) + climbs + late + bat.Effort)
		* (1 - 0.8 * bat.Glide)
	local was = bat.Beat
	bat.Beat += wingRate * dt
	-- One beat in several is heard, none under a moment that has all the wings in it already.
	local isLoud = state.Gather >= 0 or clock - state.BurstAt < 0.9 or clock < state.QuietUntil
	if math.floor(bat.Beat) ~= math.floor(was) and clock >= state.NextFlap and bat.Glide < 0.3 and not isLoud then
		state.NextFlap = clock + state.Random:NextNumber(0.6, 1.4) * (if state.Ring > 0.4 then 0.4 else 1)
		beat(state, "Flap", clock)
	end
end

-- Held by the toes: under a hand it swings as a pendulum, on the head it sits; either way it wraps itself up.
local function rest(state: any, bat: TBat, index: number, now: any, upright: CFrame, dt: number)
	local clock = now.Clock
	local held = seat(bat, now, upright)
	local side = if bat.Side ~= HEAD then bat.Side else nil
	if not bat.IsHeld then
		local gap = (bat.Spot - bat.Want).Magnitude
		if gap > 0.4 and clock - bat.Since < 1.6 then return end
		bat.IsHeld, bat.Held = true, 0
		bat.Swing, bat.SwingSpeed = (if side then 1.75 else 0), (if side then 2 else -4.5)
		bat.From = bat.World
		bat.HeadYaw, bat.HeadPitch, bat.HeadYawSpeed, bat.HeadPitchSpeed = 0, 0, 0, 0
		beat(state, if side then "Hang" else "Perch", clock)
	end
	bat.Held += dt
	local t = bat.Held
	local steps = math.clamp(math.ceil(dt * 120), 1, 5)
	local h = dt / steps
	local wantYaw, wantNod = 0, 0
	local at
	if side then
		-- Swing: how far it still is from hanging straight down, forward of the hand.
		for _ = 1, steps do
			bat.SwingSpeed = math.clamp(
				pulled(bat.Swing, bat.SwingSpeed, 0.06 * math.sin(clock * 1.7 + index), 7.5, 0.24, h),
				-16,
				16
			)
			bat.Swing += bat.SwingSpeed * h
		end
		at = held
			* CFrame.Angles(0, side * 0.5, 0)
			* CFrame.Angles(-math.pi + bat.Swing, 0, side * 0.04)
			* CFrame.new(0, TOE, 0)
		-- Now and then one eye round for its player.
		local look = (clock + index * 1.3) % 3.4
		wantYaw = if t > 1 and look < 1 then side * 0.75 else 0
		wantNod = if t > 1 and look < 1 then 0.25 else 0
	else
		-- It lands with a squat, turns about by hops, looks left and right, yawns at its player's back.
		for _ = 1, steps do
			bat.SwingSpeed = pulled(bat.Swing, bat.SwingSpeed, 0, 17, 0.32, h)
			bat.Swing += bat.SwingSpeed * h
		end
		local turned = mix(0, 2.75, smooth((t - 1.15) / 0.22)) + 0.35 * smooth((t - 3.6) / 0.15)
		local hop = math.max(0, math.sin(math.clamp((t - 1.15) / 0.24, 0, 1) * math.pi)) * 0.24
			+ math.max(0, math.sin(math.clamp((t - 3.6) / 0.17, 0, 1) * math.pi)) * 0.13
		if t > 0.35 and t < 0.75 then
			wantYaw = 0.95
		elseif t >= 0.75 and t < 1.15 then
			wantYaw = -0.95
		elseif t > 3 and t < 3.5 then
			wantYaw = 0.7
		elseif t > 3.9 then
			wantYaw = 0.8 * math.sign(math.noise(math.floor(t * 0.9) * 1.37, 2.2)) * (if t % 1.1 < 0.6 then 1 else 0)
		end
		-- The yawn: the head goes back, the wings open and shiver, a shake, wrapped again.
		local yawn = smooth((t - 1.7) / 0.3) * (1 - smooth((t - 2.55) / 0.22))
		if yawn > 0.05 and not state.Yawned then
			state.Yawned = true
			beat(state, "Yawn", clock)
		end
		wantNod = -0.7 * yawn + 0.3 * smooth((t - 2.6) / 0.1) * (1 - smooth((t - 2.9) / 0.2))
		if t > 2.62 and t < 2.95 then wantYaw = 0.45 * math.sin((t - 2.62) * 44) end
		bat.Stretch = yawn * (1 + 0.1 * math.sin(clock * 38))
		at = held
			* CFrame.Angles(0, turned, 0)
			* CFrame.new(0, TOE - 0.03 + hop + math.clamp(bat.Swing, -0.14, 0.2) + 0.012 * math.sin(clock * 3), 0)
			* CFrame.Angles(-0.08 + 0.16 * yawn + 0.3 * bat.Swing, 0, 0)
	end
	for _ = 1, steps do
		bat.HeadYawSpeed = pulled(bat.HeadYaw, bat.HeadYawSpeed, wantYaw, 19, 0.6, h)
		bat.HeadYaw += bat.HeadYawSpeed * h
		bat.HeadPitchSpeed = pulled(bat.HeadPitch, bat.HeadPitchSpeed, wantNod, 14, 0.6, h)
		bat.HeadPitch += bat.HeadPitchSpeed * h
	end
	-- Off the wing and onto its hold in a fifth of a second.
	local taken = smooth(t / 0.2)
	bat.World = if taken < 1 then bat.From:Lerp(at, taken) else at
	bat.Spot, bat.Speed = bat.World.Position, Vector3.zero
	bat.Beat += dt * 6 * (1 - smooth(t / 0.35))
end

-- The wings, every angle from the same few numbers, so a beat runs into the cloak and out of it without a joint jumping.
local function dress(state: any, bat: TBat, index: number, now: any, dt: number)
	local rig = state.Rig
	local isWrapped = bat.IsHeld and (bat.Mode == HANG or bat.Mode == PERCH) and bat.Held > 0.16
	local steps = math.clamp(math.ceil(dt * 120), 1, 5)
	local h = dt / steps
	for _ = 1, steps do
		bat.CloakSpeed = pulled(bat.Cloak, bat.CloakSpeed, if isWrapped then 1 else 0, 9.5, 0.78, h)
		bat.Cloak += bat.CloakSpeed * h
	end
	local cloak = math.clamp(bat.Cloak, 0, 1.03) * (1 - 0.85 * math.clamp(bat.Stretch, 0, 1.2))
	if bat.Mode ~= PERCH then
		bat.Stretch *= math.exp(-dt * 12)
	end
	-- The arms come in first and open last; the hands wrap after them.
	local arm, hand = smooth(cloak * 1.35), smooth((cloak - 0.18) / 0.82)
	local phase = bat.Beat * 2 * math.pi
	-- Down as long as up, a moment held at the top; the hand comes after the arm.
	local up = math.cos(phase + 0.35 * math.sin(phase))
	local after = math.cos(phase - 0.95)
	local size = math.clamp(0.86 + 0.2 * bat.Effort + 0.1 * math.noise(index * 4.3, now.Clock * 1.4), 0.7, 1.15)
	local glide = bat.Glide
	local lift = mix(8 + 44 * up * size, 17, glide) + 58 * bat.Stretch
	local tip = mix(24 * after * size - 5, -9, glide) + 12 * bat.Stretch
	local sweep = mix(-8 - 15 * up * size, -10, glide)
	local cup = mix(10 - 17 * after * size, 3, glide)
	-- One wing never quite with the other.
	local apart = 5 * math.noise(index * 6.7, now.Clock * 1.9)
	local rad = math.rad
	local keys = bat.Keys
	Rig.Set(rig, keys[2], CFrame.Angles(0, rad(mix(-sweep, -62, arm)), rad(mix(-lift - apart, 31, arm))))
	Rig.Set(rig, keys[3], CFrame.Angles(0, rad(mix(-cup, -112, hand)), rad(mix(-tip, 8, hand))))
	Rig.Set(rig, keys[4], CFrame.Angles(0, rad(mix(sweep, 68, arm)), rad(mix(lift - apart, -27, arm))))
	Rig.Set(rig, keys[5], CFrame.Angles(0, rad(mix(cup, 118, hand)), rad(mix(tip, -8, hand))))
	if not bat.IsHeld then
		-- On the wing its head stays level while the body tips under it.
		bat.HeadYaw *= math.exp(-dt * 9)
		bat.HeadPitch += (math.clamp(-bat.Pitch * 0.55, -0.5, 0.3) - bat.HeadPitch) * (1 - math.exp(-dt * 9))
	end
	Rig.Set(
		rig,
		keys[6],
		CFrame.Angles(0, bat.HeadYaw, 0) * CFrame.Angles(-bat.HeadPitch, 0, if bat.IsHeld then 0 else -0.45 * bat.Bank)
	)
	if not bat.IsHeld then
		-- The body rides against its wings: up as they come down.
		local bob = -0.1 * math.cos(phase - 0.7) * size * (1 - glide)
		bat.World = CFrame.new(bat.Spot)
			* CFrame.Angles(0, bat.Yaw, 0)
			* CFrame.Angles(-bat.Pitch, 0, 0)
			* CFrame.Angles(0, 0, bat.Bank + bat.Roll)
			* CFrame.new(0, bob, 0)
	end
	Rig.Set(rig, bat.Name, (now.Root * bat.Base):ToObjectSpace(bat.World))
end

function Motion.Step(state: any, now: any)
	local dt = now.Dt
	-- A hop lifts them a quarter of its way: thrown up with it, those on the right came over the aim as their player landed.
	local high = now.Root.Y
	if state.IsNew or not now.InAir then state.Stand = high end
	if high > state.Stand then high = mix(state.Stand, high, 0.25) end
	state.High = if state.IsNew then high else high + math.clamp((state.High - high) * math.exp(-dt * 7), -3.5, 3.5)
	local upright = CFrame.new(now.Root.X, state.High, now.Root.Z) * CFrame.Angles(0, now.Heading, 0)
	if state.IsNew then
		state.IsNew = false
		state.Was = now.Root.Position
		state.RootSpeed = Vector3.zero
		state.Carried = Vector3.zero
		for index, bat in state.Bats do
			bat.Spot = upright * wander(state, bat, index, now.Clock)
			bat.Want = bat.Spot
			local lane = LANES[index]
			local round = Vector3.new(math.cos(bat.Way) * lane[1], 0, -math.sin(bat.Way) * lane[2]) * lane[5]
			bat.Speed = upright:VectorToWorldSpace(round)
			bat.WantSpeed = bat.Speed
			bat.Yaw = math.atan2(-bat.Speed.X, -bat.Speed.Z)
			bat.World = CFrame.new(bat.Spot)
		end
	end
	if dt > 0 then
		state.RootSpeed = state.RootSpeed:Lerp((now.Root.Position - state.Was) / dt, 1 - math.exp(-dt * 25))
	end
	state.Was = now.Root.Position
	director(state, now, dt)
	-- What their player's own speed gained this frame is given to them too, or a start leaves them all at the lens.
	local gained = (state.RootSpeed - state.Carried) * Vector3.new(1, 0, 1) * Tune.CARRIED
	state.Carried = state.RootSpeed
	for index, bat in state.Bats do
		if not bat.IsHeld then
			bat.Speed += gained
		end
		local isResting = bat.Mode == HANG or bat.Mode == PERCH
		if not (isResting and bat.IsHeld) then fly(state, bat, index, now, upright, state.RootSpeed, dt) end
		if isResting then rest(state, bat, index, now, upright, dt) end
		dress(state, bat, index, now, dt)
	end
end

function Motion.After(state: any, now: any)
	local clock = now.Clock
	local isLit = state.Ring > 0.35 or clock - state.BurstAt < 0.5
	for _, bat in state.Bats do
		if bat.Eyes and bat.Eyes.Enabled ~= isLit then bat.Eyes.Enabled = isLit end
	end
	if state.Burst and state.BurstAt == clock then
		state.Burst.CFrame = Rig.Real(state.Rig, CFrame.new(now.Root.Position + Vector3.new(0, 0.6, 0)))
		state.Smoke.CFrame = Rig.Real(state.Rig, CFrame.new(now.Root.Position + Vector3.new(0, -1.5, 0)))
		fxBudget.Emit(state.Burst.Pixels, 12)
		fxBudget.Emit(state.Smoke.Puffs, 3)
	end
end

return Motion
