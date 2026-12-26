-- The Toad Hat: dead weight. It snores, and everything else is what is done TO it: every part hangs on a spring of its own, pushed by the
-- body's own moves, so the belly, the arms, the feet and the mushroom each come late by a different amount. Asleep, it still falls off the head,
-- slaps back down, slides off and shuffles up. It wakes for nothing: an eye for a blow, both for a boss.
-- Lengths are pixels (an eighth of a stud) and angles degrees, as the poses of src/ToadHat.py; +X is its right, and a thing that hangs goes back with -X turns.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local PIXEL = 1 / 8
local H = 1 / 120

type TSpring = { Value: number, Speed: number, Rate: number, Damping: number, Most: number }

local function spring(rate: number, damping: number, most: number): TSpring
	return { Value = 0, Speed = 0, Rate = rate, Damping = damping, Most = most }
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Stepped finely, and never past its most: what hits the stop loses its speed there.
local function step(one: TSpring, target: number, dt: number): number
	local steps = math.ceil(dt / H)
	if steps == 0 then return one.Value end
	local h = dt / steps
	for _ = 1, steps do
		one.Speed += (one.Rate * one.Rate * (target - one.Value) - 2 * one.Damping * one.Rate * one.Speed) * h
		one.Value += one.Speed * h
	end
	if math.abs(one.Value) > one.Most then
		one.Value = math.clamp(one.Value, -one.Most, one.Most)
		one.Speed *= 0.3
	end
	return one.Value
end

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function Motion.New(rig: any, stage: any): any
	local fx = stage.Fx
	local state = {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 4),
		-- The belly over its seat: up, aside, tipped back, leaned.
		Up = spring(19, 0.2, 2.6),
		Aside = spring(14, 0.2, 2),
		Tip = spring(12, 0.24, 12),
		Lean = spring(12.5, 0.2, 14),
		-- 1 as it lies spread flat after a slap, a little under 0 as it gathers itself.
		Flat = spring(13, 0.42, 1.3),
		-- Each arm and leg: back and forth, out from the body; then its hand or foot, later still.
		ArmL = spring(9.5, 0.26, 60),
		ArmR = spring(8.7, 0.26, 60),
		HandL = spring(7.4, 0.2, 50),
		HandR = spring(6.9, 0.2, 50),
		OutL = spring(10, 0.3, 120),
		OutR = spring(9, 0.3, 120),
		LegL = spring(9, 0.32, 50),
		LegR = spring(8.2, 0.32, 50),
		FootL = spring(8.4, 0.17, 65),
		FootR = spring(7.7, 0.17, 65),
		-- The mushroom: nodding back, leaning aside.
		Nod = spring(16, 0.13, 26),
		Sway = spring(14.5, 0.13, 26),
		Throat = spring(17, 0.6, 1.4),
		LidL = spring(9, 0.95, 92),
		LidR = spring(9, 0.95, 92),
		Yaw = spring(8, 0.9, 24),
		Pitch = spring(8, 0.9, 20),
		Turned = spring(6, 0.8, 20),
		Brow = spring(6.5, 0.85, 1.2),
		Slid = spring(26, 0.5, 20),
		-- How far off the head it is, and how fast it is going: thrown up by a jump, it falls by itself.
		Lift = 0,
		LiftSpeed = 0,
		AirAt = 0,
		SpeedWas = 0,
		Side = 1,
		-- The snore: where in it, since when, and how it goes this time.
		Part = "Rest",
		PartAt = 0,
		PartFor = 0.15,
		From = 0,
		Fill = 0,
		Deep = 0.8,
		Next = "Plain",
		Snores = 0,
		-- Its slide off the head: since when, to which side (1 its left), how far, and when it stood still.
		Stood = 3.9,
		Patience = 4.2,
		SlideAt = nil :: number?,
		CaughtAt = nil :: number?,
		Caught = 0,
		FlatUntil = 0,
		EyeSaid = false,
		Hitch = 0,
		Way = -1,
		SlideFor = 1.25,
		EyeAt = nil :: number?,
		BossAt = nil :: number?,
		SawBoss = false,
		ScratchAt = nil :: number?,
		-- In a wave blows come every few seconds and coins five a second: each is answered once in a while, on a clock of its own.
		CoinReady = 0,
		HitReady = 0,
		ScratchSide = -1,
		-- The bubble: how big it is (1 its model's size), how big it wants to be, how many breaths have been blown into it.
		Bubble = spring(15, 0.32, 1.3),
		BubbleTo = 0,
		Blown = 0,
		IsPopped = false,
		BubbleMid = Vector3.new(table.unpack(rig.Joints.Bubble.Mid)),
		Pop = nil :: any,
		Spot = nil :: any,
	}
	if fx then
		local spot = Instance.new("Part")
		spot.Name = "ToadBreath"
		spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
		spot.Transparency, spot.Size = 1, Vector3.one * 0.1
		state.Pop = fx:FindFirstChild("Pop", true):Clone()
		state.Pop.Enabled = false
		state.Pop.Parent = spot
		spot.Parent = stage.Folder
		state.Spot = spot
	end
	Rig.Stretch(rig, "Bubble", Vector3.one * 0.04)
	return state
end

-- ------------------------------------------------------------------ the snore
local function part(state: any, clock: number, name: string, seconds: number)
	state.Part, state.PartAt, state.PartFor = name, clock, seconds
	state.From = state.Fill
end

-- How full its throat is, 0 to about 1. No two alike: most are plain, now and then one sticks half way and then comes all at once, or a short one is caught before the long one.
local function breathe(state: any, now: any, holds: boolean): number
	local random: Random = state.Random
	local clock = now.Clock
	local since = clock - state.PartAt
	local k = math.clamp(since / state.PartFor, 0, 1)
	local name = state.Part
	if name == "Rest" then
		state.Fill = state.From * (1 - k)
		if k >= 1 and not holds then
			state.Snores += 1
			local roll = random:NextNumber()
			-- The first sticks and the third is a double, whatever is dealt: both are heard early.
			state.Next = if state.Snores == 1 or (state.Snores > 3 and roll < 0.18)
				then "Stuck"
				elseif state.Snores == 3 or roll > 0.84 then "Double"
				else "Plain"
			state.Deep = if state.Next == "Double" then 0.45 else random:NextNumber(0.85, 1.05)
			-- Each kind keeps the length its sound was cut to.
			part(
				state,
				clock,
				"In",
				if state.Next == "Double"
					then 0.4
					elseif state.Next == "Stuck" then 1.25
					else random:NextNumber(1.1, 1.3)
			)
			state.Stage.Beat(if state.Next == "Plain" then "Snore" else state.Next, clock)
		end
	elseif name == "In" then
		local share = smooth(k)
		if state.Next == "Stuck" then
			-- It catches at a half, strains, and the rest comes in a gulp.
			share = 0.5 * smooth(k / 0.4) + 0.5 * smooth((k - 0.82) / 0.18)
			if k > 0.4 and k < 0.82 then
				share += 0.05 * math.sin(clock * 48) * smooth((k - 0.4) / 0.1)
			end
		end
		state.Fill = state.From + (state.Deep - state.From) * share
		if k >= 1 then
			part(state, clock, "Hold", if state.Next == "Double" then 0.12 else random:NextNumber(0.12, 0.35))
		end
	elseif name == "Hold" then
		state.Fill = state.From + 0.06 * math.sin(math.pi * k)
		if k >= 1 then
			part(state, clock, "Out", if state.Next == "Double" then 0.28 else random:NextNumber(0.75, 1))
			-- Two breaths blow it up, the second bigger; most snores have none.
			if state.Blown == 1 then
				state.Blown = 2
			elseif state.Next ~= "Double" and state.Snores % 3 == 1 then
				state.Blown = 1
			end
			if state.Next ~= "Double" then state.Stage.Beat(if state.Blown > 0 then "Blow" else "Out", clock) end
		end
	else
		-- It goes out in a flutter: the lips beat, slower and smaller as it empties.
		local flutter = math.sin(2 * math.pi * (13 * since - 3 * since * since))
			* 0.17
			* (1 - k)
			* math.min(1, since * 12)
		state.Fill = math.max(0, state.From * (1 - smooth(k)) + flutter)
		if state.Blown > 0 then
			state.BubbleTo = (if state.Blown == 1 then 0.62 else 0.42 + 0.72 * k) * smooth(k * 2) + flutter * 0.5
		end
		if k >= 1 then
			if state.Next == "Double" then
				state.Next, state.Deep = "Plain", 1.1
				part(state, clock, "In", 1.15)
				state.Stage.Beat("Snore", clock)
			else
				part(state, clock, "Rest", random:NextNumber(0.25, 0.8))
			end
		end
	end
	return state.Fill
end

-- The bubble's size: it follows the breath a little late, is sucked half back by the next one in, and bursts when it is full or when anything jolts it.
local function bubble(state: any, now: any, dt: number)
	if state.Blown == 0 then return end
	if state.Part == "In" then state.BubbleTo = 0.42 end
	local size = step(state.Bubble, state.BubbleTo, dt)
	local isJolted = now.Jumped or now.Landed or now.WasHit or (now.Stepped and now.Run > 0.6)
	-- With a boss there it hangs on for the whole long look, and goes as the eyes shut again.
	local bossAt: number? = state.BossAt
	local isFull = state.Blown == 2 and (size > 1.02 or state.Part == "Rest")
	if (isJolted and size > 0.12) or (if bossAt then now.Clock - bossAt > 1.45 else isFull) then
		state.Blown, state.BubbleTo, state.IsPopped = 0, 0, true
		state.Bubble.Value, state.Bubble.Speed = 0, 0
		size = 0
	end
	size = math.max(size, 0.04)
	-- In small steps: a Size written every frame is an engine call for a change nobody sees.
	Rig.Stretch(state.Rig, "Bubble", Vector3.one * math.round(size * 50) / 50)
end

-- ------------------------------------------------------------------ the slide
-- How far off to a side it has slid, in degrees about the head. Slower than you notice, in creeps; it catches itself; then it shuffles back up in three hitches.
local function slide(state: any, now: any): number
	local clock = now.Clock
	local isStill = now.Run < 0.05 and not now.InAir
	state.Stood = if isStill then state.Stood + now.Dt else 0
	if not state.SlideAt then
		if state.Stood < state.Patience or state.EyeAt or state.BossAt then return 0 end
		state.SlideAt, state.CaughtAt, state.Hitch = clock, nil, 0
		state.Stage.Beat("Slide", clock)
	end
	local since = clock - (state.SlideAt :: number)
	if not state.CaughtAt then
		local u = math.clamp(since / state.SlideFor, 0, 1)
		if u < 1 and isStill and now.Boss < 0.1 then
			-- Two creeps and a slip.
			return 17
				* (
					0.16 * smooth(u / 0.3)
					+ 0.2 * smooth((u - 0.36) / 0.3)
					+ 0.64 * math.clamp((u - 0.62) / 0.38, 0, 1) ^ 2
				)
		end
		state.CaughtAt, state.Caught = clock, math.max(state.Slid.Value * state.Way, 3)
		state.Up.Speed += 22
		state.Aside.Speed += -state.Way * 34
		state.Nod.Speed += 120
		state.Sway.Speed += state.Way * 330
		(if state.Way > 0 then state.FootL else state.FootR).Speed += 240
		state.OutL.Speed += 180
		state.OutR.Speed += 180
		state.Stage.Beat("Catch", clock)
	end
	local up = clock - (state.CaughtAt :: number) - 0.2
	local left = 1
	for hitch = 1, 3 do
		local from = (hitch - 1) * 0.23
		left -= smooth((up - from) / 0.14) / 3
		if up >= from and state.Hitch < hitch then
			-- Each hitch: the rump thrown the other way and dropped.
			state.Hitch = hitch
			local way = if hitch % 2 == 1 then 1 else -1
			state.Aside.Speed += way * 26
			state.Lean.Speed += -way * 130
			state.Up.Speed += 24
			(if way > 0 then state.LegL else state.LegR).Speed += -230
			(if way > 0 then state.FootL else state.FootR).Speed += 260
			state.Nod.Speed += 90
			state.Stage.Beat("Shuffle", clock)
		end
	end
	if up > 0.75 then
		state.SlideAt, state.CaughtAt = nil, nil
		state.Stood, state.Patience = 0, state.Random:NextNumber(6, 13)
		state.SlideFor = state.Random:NextNumber(1.8, 3)
		state.Way = if state.Random:NextNumber() < 0.5 then -1 else 1
		return 0
	end
	return state.Caught * math.max(0, left)
end

-- ------------------------------------------------------------------ every frame
function Motion.Step(state: any, now: any)
	local rig, clock, dt = state.Rig, now.Clock, math.min(now.Dt, 1 / 20)
	local stage, run = state.Stage, now.Run

	-- What the body does to it. Speeding up leaves it behind; a turn throws it out; each foot jolts it.
	local push = if dt > 0 then math.clamp((now.Speed - state.SpeedWas) / dt, -70, 70) else 0
	if dt > 0 then state.SpeedWas = now.Speed end
	local turn = math.clamp(now.Turn, -5, 5)
	if now.Stepped then
		state.Side = -state.Side
		local side, hard = state.Side, run
		state.Up.Speed -= 30 * hard
		state.Aside.Speed += side * 15 * hard
		state.Lean.Speed += -side * 62 * hard
		state.Tip.Speed += 26 * hard
		state.Nod.Speed += -150 * hard
		state.Sway.Speed += side * 95 * hard
		state.ArmL.Speed += (if side > 0 then 175 else -70) * hard
		state.ArmR.Speed += (if side > 0 then -70 else 175) * hard
		state.FootL.Speed += (if side > 0 then -230 else 130) * hard
		state.FootR.Speed += (if side > 0 then 130 else -230) * hard
		state.OutL.Speed += 70 * hard
		state.OutR.Speed += 70 * hard
	end

	-- A jump: pressed down as the body leaves the floor, then it is the body that falls first.
	if now.Jumped then
		state.AirAt = clock
		state.Up.Speed -= 55
		state.Nod.Speed -= 220
	end
	local air = 0
	if now.InAir then
		local since = clock - state.AirAt
		air = smooth((since - 0.09) / 0.3)
		local gap = 0.6 * smooth((since - 0.12) / 0.2) + 2.1 * smooth((since - 0.3) / 0.35)
		state.Lift, state.LiftSpeed = gap, 0
	elseif state.Lift > 0 then
		state.LiftSpeed -= 420 * dt
		state.Lift += state.LiftSpeed * dt
		air = 0.8
		if state.Lift <= 0 then
			state.Lift = 0
			state.FlatUntil = clock + 0.26
			state.Flat.Speed = 30
			state.Up.Speed -= 40
			state.Nod.Speed -= 330
			state.Sway.Speed += 160
			state.FootL.Speed += 300
			state.FootR.Speed += 250
			state.LegL.Speed -= 90
			state.LegR.Speed -= 90
			stage.Beat("Slap", clock)
		end
	end
	local flat = step(state.Flat, if clock < state.FlatUntil then 1 else 0, dt)

	-- A blow: it is shaken, and one eye opens to see who, finds the camera, and has seen enough.
	if now.WasHit then
		if clock >= state.HitReady and not state.BossAt then
			state.HitReady = clock + state.Random:NextNumber(4.5, 6)
			state.Up.Speed -= 26
			state.Lean.Speed += 90
			state.Nod.Speed += 200
			state.EyeAt = clock
		else
			state.Up.Speed -= 9
			state.Nod.Speed += 50
		end
	end
	local lidL, lidR, yaw, pitch, turned = 0, 0, 0, 0, 0
	-- How far its brow is up off its chin: all its owner sees of a look, from behind.
	local raised = 0
	local eyeAt: number? = state.EyeAt
	if eyeAt then
		local since = clock - eyeAt
		if since >= 0.22 and not state.EyeSaid then
			state.EyeSaid = true
			stage.Beat("Eye", clock)
		end
		if since > 0.22 then lidR = 66 end
		if since > 0.75 then
			yaw, turned, raised = -12, -12, 0.35
		end
		if since > 1.65 then lidR = 30 end
		if since > 1.95 then lidR = 0 end
		if since > 2.1 then
			state.EyeAt, state.EyeSaid = nil, false
		end
	end

	-- A boss: both eyes, one after the other; it looks up; it thinks about it; it goes back to sleep.
	if now.Boss > 0.25 and not state.SawBoss then
		state.SawBoss, state.BossAt = true, clock
		state.EyeAt, state.EyeSaid = nil, false
		stage.Beat("Eye", clock)
	elseif now.Boss <= 0 then
		state.SawBoss = false
	end
	local bossAt: number? = state.BossAt
	if bossAt then
		local since = clock - bossAt
		lidR = 88
		if since > 0.13 then lidL = 88 end
		if since > 0.35 then
			pitch, raised = -6, 1
		end
		if since > 1.62 then
			lidL, lidR, pitch, raised = 40, 48, -3, 0.5
		end
		if since > 1.95 then
			lidL, lidR, pitch = 0, 0, 0
			state.BossAt = nil
			state.Up.Speed -= 34
		end
	end
	step(state.LidL, lidL, dt)
	step(state.LidR, lidR, dt)
	step(state.Yaw, yaw, dt)
	step(state.Pitch, pitch, dt)
	step(state.Turned, turned, dt)
	local brow = step(state.Brow, raised, dt)

	-- A coin: one hind foot scratches in its sleep.
	if now.GotCoin and clock < state.CoinReady then
		(if state.ScratchSide > 0 then state.FootL else state.FootR).Speed -= 25
	elseif now.GotCoin then
		state.CoinReady = clock + state.Random:NextNumber(4, 6)
		state.ScratchAt = clock
		state.ScratchSide = -state.ScratchSide
		stage.Beat("Scratch", clock)
	end
	local scratch, flick = 0, 0
	if state.ScratchAt then
		local since = clock - state.ScratchAt
		if since < 0.62 then
			scratch = smooth(since / 0.1) * (1 - smooth((since - 0.46) / 0.16))
			flick = math.sin(since * 2 * math.pi * 8.5) * scratch
			state.Up.Speed += flick * 70 * dt
			state.Lean.Speed += -state.ScratchSide * flick * 420 * dt
		end
	end

	local breath = step(state.Throat, breathe(state, now, state.BossAt ~= nil or state.EyeAt ~= nil), dt)
	bubble(state, now, dt)
	local slid = step(state.Slid, slide(state, now) * state.Way, dt)
	local offSide = slid / 17

	local upward = step(state.Up, 1.05 * breath + 0.55 * air + 1.1 * brow, dt)
	local aside = step(state.Aside, turn * 0.34, dt)
	local tip = step(state.Tip, push * 0.13 - 2.5 * breath + 9 * brow, dt)
	local lean = step(state.Lean, -turn * 2.3 + offSide * 5, dt)
	local nod = step(state.Nod, push * 0.22 - 5 * run + 5 * breath, dt)
	local sway = step(state.Sway, -turn * 4 + offSide * 12, dt)

	-- What hangs: straight down of itself, back in the wind of a run, afloat in the air.
	local outward = 84 * air
	local armL = step(state.ArmL, -24 * run - push * 0.3, dt)
	local armR = step(state.ArmR, -24 * run - push * 0.3, dt)
	local handL = step(state.HandL, 0.75 * armL - 6 * run, dt)
	local handR = step(state.HandR, 0.75 * armR - 6 * run, dt)
	local outL = step(state.OutL, outward + 4 * run + turn * -2.5 + math.max(0, slid) * 0.9, dt)
	local outR = step(state.OutR, outward + 4 * run + turn * 2.5 + math.max(0, -slid) * 0.9, dt)
	local legL = step(state.LegL, 34 * air + 3 * run, dt)
	local legR = step(state.LegR, 34 * air + 3 * run, dt)
	local footL = step(state.FootL, -52 * air - 26 * run - push * 0.35, dt)
	local footR = step(state.FootR, -52 * air - 26 * run - push * 0.35, dt)
	-- Neither goes into the head or the back under it.
	outL, outR = math.max(outL, -3), math.max(outR, -3)
	legL, legR = math.max(legL, -4), math.max(legR, -4)
	footL, footR = math.min(footL, 5), math.min(footR, 5)
	local wide = math.max(flat, -0.35)

	-- It slides round the head, not beside it: about the head's middle, two pixels under its seat.
	Rig.Set(
		rig,
		"Body",
		CFrame.new(-0.09 * slid * PIXEL, (state.Lift - 2) * PIXEL, 0)
			* angles(0, state.Turned.Value, slid - turn * 0.9)
			* CFrame.new(0, 2 * PIXEL, 0)
	)
	Rig.Set(
		rig,
		"Body.2",
		CFrame.new(aside * PIXEL, math.max(upward - 1.9 * wide, -2.9) * PIXEL, tip * 0.05 * PIXEL)
			* angles(tip, 0, lean)
	)
	Rig.Set(rig, "Mushroom", angles(nod, 0, sway))

	local full = math.max(0, breath)
	Rig.Set(rig, "Throat.2", CFrame.new(0, (-0.8 * full + 0.4 * wide) * PIXEL, -3 * full * PIXEL))
	Rig.Set(rig, "Throat.3", CFrame.new((-2.4 * full - 0.5 * wide) * PIXEL, 0.5 * full * PIXEL, 0))
	Rig.Set(rig, "Throat.4", CFrame.new((2.4 * full + 0.5 * wide) * PIXEL, 0.5 * full * PIXEL, 0))

	Rig.Set(rig, "Lid_L", angles(math.max(0, state.LidL.Value), 0, 0))
	Rig.Set(rig, "Lid_R", angles(math.max(0, state.LidR.Value), 0, 0))
	local look = angles(state.Pitch.Value, state.Yaw.Value, 0)
	Rig.Set(rig, "Eye_L", look)
	Rig.Set(rig, "Eye_R", look)

	Rig.Set(rig, "Arm_L.1", angles(armL, 0, -outL - 17 * wide))
	Rig.Set(rig, "Arm_R.1", angles(armR, 0, outR + 17 * wide))
	Rig.Set(rig, "Arm_L.2", angles(handL, 0, -0.32 * outL + 8 * wide))
	Rig.Set(rig, "Arm_R.2", angles(handR, 0, 0.32 * outR - 8 * wide))
	local isLeft = state.ScratchSide > 0
	local scratchL, scratchR = if isLeft then scratch else 0, if isLeft then 0 else scratch
	Rig.Set(rig, "Leg_L.1", angles(-8 * air - 7 * scratchL, 0, -legL - 13 * wide - 15 * scratchL))
	Rig.Set(rig, "Leg_R.1", angles(-8 * air - 7 * scratchR, 0, legR + 13 * wide + 15 * scratchR))
	Rig.Set(
		rig,
		"Leg_L.2",
		angles(footL - (34 + 26 * flick) * scratchL, 0, -10 * wide - math.max(0, slid) * 0.9 + 24 * flick * scratchL)
	)
	Rig.Set(
		rig,
		"Leg_R.2",
		angles(footR - (34 + 26 * flick) * scratchR, 0, 10 * wide - math.min(0, slid) * 0.9 - 24 * flick * scratchR)
	)
end

-- Where the bubble was as it burst: a few wet pixels.
function Motion.After(state: any, now: any)
	if not state.IsPopped then return end
	state.IsPopped = false
	if state.Pop then
		state.Spot.CFrame =
			Rig.Real(state.Rig, CFrame.new((Rig.At(state.Rig, "Bubble") * CFrame.new(state.BubbleMid)).Position))
		fxBudget.Emit(state.Pop, 5)
	end
	state.Stage.Beat("Pop", now.Clock)
end

return Motion
