-- The Cat Tail: every length of it is a direction on a spring, and what is asked of it reaches each length a little after the one before, so
-- whatever it does runs out to the tip. It is a cat's: slow and deep while it stands, the tip alone snapping when it is bored, level behind a
-- run, fat and stiff with fright, low and lashing before a boss.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local STEP = 1 / 120
local COUNT = 6
-- Radians a second and share of critical, from the second bone to the tip (the first is the cuff's, and still).
local QUICK = { 15, 14, 13.5, 13, 14, 17 }
local DAMP = { 0.72, 0.62, 0.54, 0.48, 0.44, 0.42 }
-- How much of the length before it a length is dragged by.
local DRAG = 0.32
-- How fast what is asked travels out, a length: seconds.
local TRAVEL = 0.035
-- An answer to a coin or to a hit is given once in so long.
local COIN_REST, HIT_REST = 5, 5

-- Pixels of fur it leaves as it puffs up.
local SHED = 5

local function way(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z).Unit
end

-- Where each length looks, in the body's own axes: right, up, back.
local SHAPES = {
	Run = { way(0, 0.15, 1), way(0, 0.34, 1), way(0, 0.32, 1), way(0, 0.16, 1), way(0, 0.06, 1), way(0, 0.24, 1) },
	Up = {
		way(0.05, 0.7, 1),
		way(0.16, 1, 0.35),
		way(0.12, 1, 0.05),
		way(-0.1, 1, 0),
		way(-0.5, 1, 0.12),
		way(-0.95, 0.75, 0.2),
	},
	Drop = { way(0, 0.1, 1), way(0, -0.3, 1), way(0, -0.4, 1), way(0, -0.2, 1), way(0, 0.15, 1), way(0, 0.4, 1) },
	Fright = {
		way(0.05, 0.85, 1),
		way(0.3, 1, 0.42),
		way(0.22, 1, 0.12),
		way(-0.12, 1, 0.02),
		way(-0.75, 1, 0.1),
		way(-1, 0.32, 0.25),
	},
	Pleased = {
		way(0.1, 0.55, 1),
		way(0.12, 1, 0.42),
		way(0.05, 1, 0.02),
		way(-0.2, 1, -0.02),
		way(-1, 0.42, 0),
		way(-0.6, -1, 0),
	},
	Boss = { way(0, -0.32, 1), way(0, -0.42, 1), way(0, -0.3, 1), way(0, -0.08, 1), way(0, 0.12, 1), way(0, 0.34, 1) },
}
type TShapes = { [string]: { Vector3 } }

-- How much of a swing aside each length takes.
local SWAY = { 0.35, 0.6, 0.85, 1, 1.1, 1.25 }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- 0 to 1 and back: up over `rise`, held, down over `fall` seconds.
local function swell(age: number, rise: number, held: number, fall: number): number
	if age < 0 then return 0 end
	return smooth(age / rise) * (1 - smooth((age - rise - held) / fall))
end

-- `v` turned about `axis` by an angle.
local function turned(v: Vector3, axis: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return v * c + axis:Cross(v) * s + axis * (axis:Dot(v) * (1 - c))
end

local function shortest(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local long = axis.Magnitude
	if long < 1e-5 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis / long, math.atan2(long, a:Dot(b)))
end

-- What is asked runs down the lengths, each a little after the one before.
local function pass(heard: { number }, asked: number, ease: number)
	for index = 1, COUNT do
		heard[index] += (asked - heard[index]) * ease
		asked = heard[index]
	end
end

function Motion.New(rig: any, stage: any)
	local bones = rig.Joints.Tail.Bones
	local rest, names, at, speed = {}, {}, {}, {}
	for index = 1, COUNT do
		local from = bones[index + 1]
		local to = bones[index + 2]
		local before = bones[index]
		rest[index] = if to
			then way(to[1] - from[1], to[2] - from[2], to[3] - from[3])
			else way(from[1] - before[1], from[2] - before[2] * 1, from[3] - before[3])
		names[index] = `Tail.{index + 1}`
		at[index], speed[index] = rest[index], Vector3.zero
	end
	-- What is asked, as each length hears it.
	local heard = {}
	for name in SHAPES do
		heard[name] = table.create(COUNT, 0)
	end
	local fur: any = nil
	if stage.Fx then
		local template = stage.Fx:FindFirstChild("Shed", true)
		if template then
			local holder = Instance.new("Part")
			holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
			holder.Transparency, holder.Size = 1, Vector3.one * 0.2
			holder.Name = "TailFur"
			holder.Parent = stage.Folder
			fur = template:Clone()
			fur.Parent = holder
		end
	end
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 5),
		Names = names,
		Rest = rest,
		At = at,
		Speed = speed,
		Heard = heard,
		Swing = table.create(COUNT, 0),
		Left = 0,
		Fat = 0,
		FatSpeed = 0,
		Fur = fur,
		-- The slow sway's own clock and how deep it goes: both wander.
		Phase = 0.6,
		Steer = 0,
		NextFlick = 0.75,
		FlicksLeft = 2,
		CoinAt = -99,
		HitAt = -99,
		LandAt = -99,
		NextLash = 0,
		LashSide = 1,
		Lash = 0,
		Foot = 1,
	}
end

-- The tip alone, hard: up and over in its own curl.
local function flick(state: any, size: number)
	local at: { Vector3 }, speed: { Vector3 } = state.At, state.Speed
	speed[6] -= Vector3.zAxis:Cross(at[6]) * 50 * size
	speed[5] -= Vector3.zAxis:Cross(at[5]) * 20 * size
	speed[4] += Vector3.zAxis:Cross(at[4]) * 4 * size
end

function Motion.Step(state: any, now: any)
	local clock: number, dt: number = now.Clock, now.Dt
	local random: Random = state.Random
	local beat = state.Stage.Beat
	local at: { Vector3 }, speed: { Vector3 } = state.At, state.Speed

	if now.GotCoin and clock - state.CoinAt > COIN_REST and clock - state.HitAt > 1.6 then
		state.CoinAt = clock
		beat("Pleased", clock)
	end
	if now.WasHit and clock - state.HitAt > HIT_REST then
		state.HitAt = clock
		-- It is up and fat before the body has flinched.
		for index = 1, COUNT do
			speed[index] += Vector3.yAxis * (6 + 3 * index)
		end
		state.FatSpeed += 5.5
		state.IsShedding = true
		beat("Puff", clock)
	end
	if now.Landed then
		state.LandAt = clock
		state.LashSide = -state.LashSide
	end
	if now.Stepped and now.Run > 0.3 then
		state.Foot = -state.Foot
		-- A foot's jolt starts at the root and is felt as a small wave.
		speed[1] += Vector3.new(0.5 * state.Foot, 1.9, 0) * now.Run
		speed[2] += Vector3.new(0.5 * state.Foot, 1.5, 0) * now.Run
	end

	local hitAge = clock - state.HitAt
	local fright = swell(hitAge, 0.05, 0.62, 0.75)
	local coin = swell(clock - state.CoinAt, 0.16, if now.Run > 0.5 then 0.5 else 0.8, 0.5) * (1 - fright)
	local boss = smooth(now.Boss * 1.4) * (1 - fright)
	local landAge = clock - state.LandAt
	local drop = swell(landAge, 0.07, 0.07, 0.4) * (1 - fright)
	local up = (if now.InAir then smooth((now.Rise + 21) / 14) else 0) * (1 - fright)
	local run = now.Run * (1 - up) * (1 - coin) * (1 - fright) * (1 - 0.6 * drop)
	local calm = math.clamp(1 - run - up - boss - coin - fright - drop, 0, 1)

	-- Bored: the tip snaps, and again a second later, then not for a while.
	local isIdle = calm > 0.8 and now.Run < 0.05
	if not isIdle then
		state.NextFlick = math.max(state.NextFlick, clock + 0.9)
		state.FlicksLeft = 2
	elseif clock >= state.NextFlick then
		flick(state, if state.FlicksLeft == 2 then 1 else random:NextNumber(1, 1.25))
		beat("Flick", clock)
		state.FlicksLeft -= 1
		if state.FlicksLeft > 0 then
			state.NextFlick = clock + random:NextNumber(0.8, 1.15)
		else
			state.FlicksLeft = 2
			state.NextFlick = clock + random:NextNumber(3.2, 6.5)
		end
	end

	-- Low and angry: it is thrown from side to side, never in time.
	if boss > 0.35 then
		if clock >= state.NextLash then
			state.LashSide = -state.LashSide
			state.NextLash = clock + random:NextNumber(0.36, 0.62)
			beat("Lash", clock)
		end
	else
		state.NextLash = clock + 0.05
	end
	local whip = swell(landAge - 0.06, 0.07, 0.02, 0.3) * (1 - fright)
	if whip > 0 and landAge - dt < 0.06 and landAge >= 0.06 then beat("Lash", clock) end
	local lash = boss * state.LashSide * (0.85 + 0.25 * math.noise(clock * 1.7, 4.2)) + whip * 1.15 * state.LashSide

	-- The slow sway: its rate and its depth wander, so it is never the same twice.
	state.Phase += dt * (1.55 + 0.9 * math.noise(clock * 0.31, 8.8))
	local deep = 0.48 + 0.3 * math.noise(clock * 0.23, 2.1)
	-- A turn throws the end out, a rudder's way.
	state.Steer += (math.clamp(now.Turn * 0.34, -0.95, 0.95) - state.Steer) * (1 - math.exp(-dt * 11))

	state.Left = math.min(state.Left + dt, 0.1)
	local heard = state.Heard
	local ease = 1 - math.exp(-STEP / TRAVEL)
	while state.Left >= STEP do
		state.Left -= STEP
		local before = Vector3.zero
		-- Each length hears what the one before it already has. Fright is heard at once.
		pass(heard.Run, run, ease)
		pass(heard.Up, up, ease)
		pass(heard.Drop, drop, ease)
		pass(heard.Fright, fright, math.min(1, ease * 3))
		pass(heard.Pleased, coin, ease)
		pass(heard.Boss, boss, ease)
		pass(state.Swing, lash + state.Steer * run, ease)
		for index = 1, COUNT do
			local toRun, toUp, toDrop = heard.Run[index], heard.Up[index], heard.Drop[index]
			local toFright, toPleased, toBoss = heard.Fright[index], heard.Pleased[index], heard.Boss[index]
			local toSwing = state.Swing[index]
			local still = math.max(0, 1 - toRun - toUp - toDrop - toFright - toPleased - toBoss)
			local want = state.Rest[index] * (still + 0.001)
				+ SHAPES.Run[index] * toRun
				+ SHAPES.Up[index] * toUp
				+ SHAPES.Drop[index] * toDrop
				+ SHAPES.Fright[index] * toFright
				+ SHAPES.Pleased[index] * toPleased
				+ SHAPES.Boss[index] * toBoss
			want = want.Unit
			local lag = index * 0.55
			local sway = math.sin(state.Phase - lag) * deep * still * SWAY[index]
			-- It leans over as a whole while it stands, and swings level while it streams.
			want = turned(want, Vector3.zAxis, sway)
			want = turned(want, Vector3.xAxis, math.sin(state.Phase * 0.63 - lag + 1.3) * 0.16 * still)
			want = turned(want, Vector3.yAxis, toSwing * SWAY[index])
			-- The wind of a run, and a fall's air under it.
			want += Vector3.new(
				math.noise(clock * 1.9 - index * 0.5, 3.3) * 0.2,
				math.noise(clock * 2.3 - index * 0.5, 7.9) * 0.24,
				0
			) * toRun
			local quick = QUICK[index] * (1 + 1.1 * toFright + 0.35 * toBoss)
			local damp = DAMP[index] * (1 + 0.5 * toFright)
			local pull = (want.Unit - at[index]) * (quick * quick) - speed[index] * (2 * damp * quick) - before * DRAG
			speed[index] += pull * STEP
			if speed[index].Magnitude > 60 then speed[index] = speed[index].Unit * 60 end
			local went = (at[index] + speed[index] * STEP).Unit
			speed[index] -= went * went:Dot(speed[index])
			at[index] = went
			before = pull
		end
		-- How fat its fur stands.
		state.FatSpeed += (420 * (fright - state.Fat) - 22 * state.FatSpeed) * STEP
		state.Fat = math.clamp(state.Fat + state.FatSpeed * STEP, -0.1, 1.3)
	end

	-- Rigid, it trembles; pleased, its end quivers.
	local shakes = fright * smooth((hitAge - 0.05) / 0.1)
	local last = CFrame.identity
	for index = 1, COUNT do
		local goes = at[index]
		local size = shakes * 0.05 * (0.5 + 0.14 * index) + coin * 0.055 * math.max(0, index - 3) / 3
		if size > 0.001 then
			size *= 1 + 0.5 * math.noise(clock * 6, index)
			goes = (
				goes
				+ Vector3.new(math.sin(clock * 88 - index * 1.1), 0, math.sin(clock * 71 - index * 0.9) * 0.6)
					* size
			).Unit
		end
		-- A length turns no more over the one before it than fur and bone allow.
		local rested = last:VectorToWorldSpace(state.Rest[index])
		local turn = shortest(rested, goes) * last
		Rig.Set(state.Rig, state.Names[index], last:Inverse() * turn)
		last = turn
	end
end

function Motion.After(state: any)
	-- Fat with fright: the whole of it a fifth bigger, from its root.
	local grown = 1 + 0.2 * state.Fat
	if math.abs(grown - (state.Grown or 1)) > 0.002 then
		state.Grown = grown
		Rig.Stretch(state.Rig, "Tail", Vector3.one * grown)
	end
	local fur = state.Fur
	if state.IsShedding and fur then
		state.IsShedding = false
		fur.Parent.CFrame = Rig.Real(state.Rig, Rig.At(state.Rig, "Tail.4"))
		for _, emitter in fur:GetDescendants() do
			if emitter:IsA("ParticleEmitter") then fxBudget.Emit(emitter, SHED) end
		end
	end
end

return Motion
