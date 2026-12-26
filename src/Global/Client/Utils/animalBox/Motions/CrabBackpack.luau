-- The Crab Backpack's temper. Every joint is a spring toward what the crab wants just now: an act only says where each joint should be and how
-- quickly it goes there, the body's own moves are kicks to the springs' speeds, so nothing starts or ends together and nothing is keyed.
-- The legs' tips stay where they are dug in: their roots follow the shell, the lengths past their knees do not.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {}

local JOINTS = {
	"Shell",
	"Eye_L",
	"Eye_R",
	"Arm_L",
	"Elbow_L",
	"Claw_L",
	"Finger_L",
	"Arm_R",
	"Elbow_R",
	"Claw_R",
	"Finger_R",
}
local LEGS = { "Leg_1_L", "Leg_2_L", "Leg_3_L", "Leg_1_R", "Leg_2_R", "Leg_3_R" }
-- Which way a leg's last length lifts off the chest, in degrees about x and y.
local TAPS = { { -20, 0 }, { 0, 22 }, { 0, 22 }, { -20, 0 }, { 0, -22 }, { 0, -22 } }

-- A joint's six channels: degrees about x, y, z, then studs along them.
local RX, RY, RZ, X, Y, Z = 1, 2, 3, 4, 5, 6
local SHELL, EYE_L, EYE_R = 0, 6, 12
local ARM_L, ELBOW_L, CLAW_L, FINGER_L = 18, 24, 30, 36
local ARM_R, ELBOW_R, CLAW_R, FINGER_R = 42, 48, 54, 60
local CHANNELS = 66

-- Radians a second and damping of each joint's springs at rest: later and looser toward the tips.
local RATE = { 15, 24, 21, 13, 12, 10.5, 15, 15, 14, 13, 24 }
local DAMP = { 0.36, 0.6, 0.6, 0.5, 0.46, 0.42, 0.55, 0.5, 0.46, 0.42, 0.6 }
-- The most a joint turns (x, y, z) and the most it slides.
local MOST = {
	{ 16, 18, 16, 0.24 },
	{ 38, 58, 26, 0.45 },
	{ 38, 58, 26, 0.45 },
	{ 30, 64, 60, 0 },
	{ 60, 30, 55, 0 },
	{ 95, 36, 95, 0 },
	{ 6, 6, 52, 0 },
	{ 30, 40, 60, 0 },
	{ 50, 30, 40, 0 },
	{ 60, 30, 78, 0 },
	{ 6, 6, 40, 0 },
}
local STEP = 1 / 120

-- The pinch, in seconds from its start: it opens, holds its breath, goes; what the claw shuts on is SHUT later. A coin leaves no time to breathe.
local OPEN, BREATH, SHUT, STAY, BACK = 0.4, 0.3, 0.115, 0.36, 0.75
local COIN_OPEN, COIN_BREATH, COIN_STAY = 0.17, 0.04, 0.16
local DRAWN, FURIOUS = 0.3, 1.15
-- In a wave coins come five a second and blows every few: it answers each kind once in so long (seconds).
local PATIENCE = 5
-- From the giant claw's joint to its tips, and along it, in studs.
local TIPS, ALONG = Vector3.new(0.607, 1.89, 0.112), Vector3.new(0.338, 0.939, 0.056)

local rad = math.rad

export type TState = any

function Motion.New(rig: any, stage: any): TState
	local at, speed, want, rate, damp, low =
		table.create(CHANNELS, 0), table.create(CHANNELS, 0), table.create(CHANNELS, 0), {}, {}, {}
	for index = 1, #JOINTS do
		for channel = 1, 6 do
			local key = (index - 1) * 6 + channel
			rate[key], damp[key] = RATE[index], DAMP[index]
			low[key] = if channel <= 3 then MOST[index][channel] else MOST[index][4]
		end
	end
	local shell = rig.Joints.Shell.At
	local legs = {}
	for index, name in LEGS do
		local root = rig.Joints[name].At
		legs[index] = {
			Name = name,
			Knee = name .. ".2",
			Tip = name .. ".3",
			Root = Vector3.new(root[1] - shell[1], root[2] - shell[2], root[3] - shell[3]),
			Lift = 0,
			LiftSpeed = 0,
		}
	end
	local holder, emitters
	if stage.Fx then
		local snap = stage.Fx:FindFirstChild("Snap", true)
		holder = Instance.new("Part")
		holder.Name, holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch =
			"CrabSnap", true, false, false, false
		holder.Transparency, holder.Size = 1, Vector3.one * 0.1
		snap = snap:Clone()
		snap.Parent, holder.Parent = holder, stage.Folder
		emitters = { snap:FindFirstChild("Ring"), snap:FindFirstChild("Pixels") }
		for _, emitter in emitters do
			emitter.Rate, emitter.Enabled = 0, true
		end
	end
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 11),
		At = at,
		Vel = speed,
		Want = want,
		Rate = rate,
		Damp = damp,
		Most = low,
		Legs = legs,
		Left = 0,
		Act = "guard",
		Since = 0,
		IsCoin = false,
		HasShut = false,
		HasHuffed = false,
		NextPinch = 2.0,
		NextSnatch = 0,
		NextRage = 0,
		NextSnip = 0.7,
		Snips = 0,
		SnipAt = 0,
		IsSnipping = false,
		NextTap = 1.6,
		-- Each eye has its own mind: where it looks (degrees to its left, up), until when.
		LookL = 0,
		UpL = 0,
		LookR = 0,
		UpR = 0,
		NextL = 0.3,
		NextR = 0.55,
		Foot = 1,
		Breath = 0,
		Holder = holder,
		Emitters = emitters,
		IsThrowing = false,
		Riding = 0,
		-- How hard the legs hold on: their tips pressed in, as a share of a tap.
		Grip = 0,
	}
end

-- A quick blow to a joint's channel, in degrees or studs a second.
local function kick(state: TState, channel: number, by: number)
	state.Vel[channel] += by
end

-- Where a joint should be: degrees about x, y, z.
local function turn(want: { number }, joint: number, x: number, y: number, z: number)
	want[joint + RX], want[joint + RY], want[joint + RZ] = x, y, z
end

local function hasten(state: TState, joint: number, rate: number, damp: number)
	for channel = joint + 1, joint + 6 do
		state.Rate[channel], state.Damp[channel] = rate, damp
	end
end

local function start(state: TState, act: string)
	state.Act, state.Since = act, 0
	state.HasShut, state.HasHuffed = false, false
end

-- An eye picks something else to look at: whoever is behind (its wearer's camera, up and to its right), ahead past its wearer, or a corner.
local function glance(state: TState, isLeft: boolean, clock: number)
	local random: Random = state.Random
	local pick = random:NextNumber()
	local side, up, stay
	if pick < 0.46 then
		side, up, stay = -14 + random:NextNumber(-4, 4), 13, random:NextNumber(0.7, 1.7)
	elseif pick < 0.72 then
		side, up, stay =
			if isLeft then random:NextNumber(26, 48) else random:NextNumber(-48, -26),
			random:NextNumber(-6, 14),
			random:NextNumber(0.3, 0.8)
	else
		side, up, stay = random:NextNumber(-34, 34), random:NextNumber(-14, 20), random:NextNumber(0.25, 0.7)
	end
	if isLeft then
		state.LookL, state.UpL, state.NextL = side, up, clock + stay
	else
		state.LookR, state.UpR, state.NextR = side, up, clock + stay
	end
end

-- How far behind its wearer a hand is, 0 to 1.
local function reach(torso: CFrame, arm: CFrame): number
	return math.clamp((torso:PointToObjectSpace(arm * Vector3.new(0, -1, 0)).Z - 0.35) / 0.8, 0, 1)
end

local function choose(state: TState, now: any)
	local want, clock = state.Want, now.Clock
	for channel = 1, CHANNELS do
		want[channel] = 0
	end
	for index = 1, #JOINTS do
		hasten(state, (index - 1) * 6, RATE[index], DAMP[index])
	end

	-- Its own breath and weight, at a pace that wanders, and what the body does to it.
	state.Breath += now.Dt * (2.1 + 1.1 * math.noise(clock * 0.37, 3.1) + 1.6 * now.Run)
	local breath = math.sin(state.Breath)
	local wander = math.noise(clock * 0.6, 7.7)
	want[SHELL + Y] = 0.022 * breath - 0.02 * now.Run
	want[SHELL + RX] = 1.2 * breath + 5 * now.Run
	want[SHELL + RY] = math.clamp(-now.Turn * 7, -15, 15)
	want[SHELL + RZ] = math.clamp(-now.Turn * 5, -11, 11) + 2.4 * wander
	turn(want, ARM_L, 0, now.Turn * 3, -3 * breath)
	turn(want, CLAW_L, 2.5 * breath, 0, 5 * math.noise(clock * 0.5, 1.3) + math.clamp(-now.Turn * 5, -14, 14))
	want[FINGER_L + RZ] = 3 + 5 * math.max(0, math.sin(state.Breath * 0.5 + 1))
	turn(want, ARM_R, 0, now.Turn * 3, 3 * breath)
	turn(want, CLAW_R, 3 * breath, 0, 6 * math.noise(clock * 0.55, 9.3) + math.clamp(-now.Turn * 5, -14, 14))

	-- The eyes, each on its own; both go with its wearer's look and into a turn.
	if clock >= state.NextL then glance(state, true, clock) end
	if clock >= state.NextR then glance(state, false, clock) end
	local together = math.clamp(now.Gaze * 1.2 + now.Turn * 16, -46, 46)
	local own = 1 - math.min(math.abs(together) / 24, 1)
	turn(want, EYE_L, -state.UpL * own - 6 * (1 - own), state.LookL * own + together, 0)
	turn(want, EYE_R, -state.UpR * own - 6 * (1 - own), state.LookR * own + together, 0)

	-- Bored: the small claw snips at nothing, once to three times.
	if state.Act == "guard" and not now.InAir and clock >= state.NextSnip and state.Snips == 0 then
		state.Snips, state.SnipAt = state.Random:NextInteger(1, 3), clock
	end
	if state.Snips > 0 then
		local t = clock - state.SnipAt
		turn(want, ARM_R, 0, -6, 12)
		turn(want, ELBOW_R, 9, 0, 4)
		turn(want, CLAW_R, 8, 0, if t < 0.16 then -6 else -22)
		hasten(state, FINGER_R, 46, 0.6)
		want[FINGER_R + RZ] = if t < 0.16 then -30 else 15
		if t >= 0.16 and not state.IsSnipping then
			state.IsSnipping = true
			kick(state, CLAW_R + RZ, -150)
			kick(state, SHELL + RZ, -14)
			state.Stage.Beat("Snip", clock + 0.03)
		end
		if t >= 0.3 then
			state.IsSnipping = false
			state.Snips -= 1
			state.SnipAt = clock
			if state.Snips == 0 then state.NextSnip = clock + state.Random:NextNumber(1.7, 4.6) end
		end
	end

	-- What sets it off.
	local isBoss = now.Boss > 0.35
	if now.WasHit and clock >= state.NextRage then
		state.NextRage = clock + PATIENCE
		start(state, "hit")
		kick(state, SHELL + Z, -3.2)
		kick(state, SHELL + RX, -190)
	elseif now.WasHit then
		-- Struck again too soon: it only flinches.
		kick(state, SHELL + Z, -1.4)
		kick(state, SHELL + RX, -70)
		kick(state, EYE_L + Y, -2)
		kick(state, EYE_R + Y, -2)
	elseif state.Act ~= "hit" then
		if isBoss then
			if state.Act ~= "boss" then
				start(state, "boss")
				state.Stage.Beat("Boast", clock)
				kick(state, SHELL + Y, 2.4)
			end
		elseif state.Act == "boss" then
			start(state, "guard")
		elseif now.GotCoin and clock >= state.NextSnatch and state.Act == "guard" then
			start(state, "pinch")
			state.IsCoin = true
			state.NextSnatch = clock + PATIENCE
		elseif state.Act == "guard" and clock >= state.NextPinch and not now.InAir then
			start(state, "pinch")
			state.IsCoin = false
			state.Stage.Beat("Open", clock)
		end
	end
	state.Since += now.Dt
	local t = state.Since

	if state.Act == "pinch" then
		local open = if state.IsCoin then COIN_OPEN else OPEN
		local go = open + (if state.IsCoin then COIN_BREATH else BREATH)
		local stay = if state.IsCoin then COIN_STAY else STAY
		state.Snips = 0
		-- Both eyes are on whoever it is about to pinch.
		turn(want, EYE_L, -12, -14, 0)
		turn(want, EYE_R, -12, -14, 0)
		if t < go then
			-- It winds up: the body sinks away, the claw is drawn up and back, wide open, and quivers as it holds its breath.
			local quick = if state.IsCoin then 26 else 15
			local still = if t > open then math.sin(clock * 88) else 0
			want[SHELL + RX], want[SHELL + Y], want[SHELL + Z] = -7, -0.05, -0.06
			want[SHELL + RY] = 7
			want[EYE_L + Y], want[EYE_R + Y] = 0.1, 0.1
			turn(want, ARM_L, 0, -14, -20)
			turn(want, ELBOW_L, -10, 0, 8)
			turn(want, CLAW_L, -16 + still, 0, 24 + 1.6 * still)
			want[FINGER_L + RZ] = 46
			hasten(state, ARM_L, quick, 0.62)
			hasten(state, ELBOW_L, quick, 0.6)
			hasten(state, CLAW_L, quick, 0.58)
			hasten(state, FINGER_L, quick * 1.15, 0.5)
		elseif t < go + stay then
			want[SHELL + RX], want[SHELL + Z] = 8, 0.12
			want[SHELL + RY] = -8
			turn(want, ARM_L, 0, 56, -41)
			turn(want, ELBOW_L, 49, 0, -16)
			turn(want, CLAW_L, 69, -27, 77)
			hasten(state, SHELL, 24, 0.4)
			hasten(state, ARM_L, 34, 0.72)
			hasten(state, ELBOW_L, 38, 0.7)
			hasten(state, CLAW_L, 40, 0.68)
			want[FINGER_L + RZ] = if t < go + SHUT - 0.03 then 46 else -7
			hasten(state, FINGER_L, 75, 0.62)
			if t >= go + SHUT and not state.HasShut then
				state.HasShut, state.IsThrowing = true, true
				state.Stage.Beat("Snap", clock)
				-- The whole crab shakes with it.
				kick(state, SHELL + Z, 2.6)
				kick(state, SHELL + RX, 150)
				kick(state, SHELL + RZ, -170)
				kick(state, SHELL + Y, 1.5)
				kick(state, EYE_L + RX, 420)
				kick(state, EYE_R + RX, 360)
				kick(state, EYE_L + Y, -3)
				kick(state, EYE_R + Y, -2.4)
				kick(state, CLAW_R + RZ, 260)
				kick(state, ARM_R + RZ, -120)
			end
		else
			-- Drawn back, pleased with itself: the claw comes home slowly, its finger rubs, the body rocks, one brow up.
			local smug = t - go - stay
			local ease = math.min(smug / BACK, 1)
			hasten(state, ARM_L, 9, 0.75)
			hasten(state, ELBOW_L, 8.5, 0.75)
			hasten(state, CLAW_L, 9.5, 0.7)
			hasten(state, FINGER_L, 18, 0.5)
			want[SHELL + RZ] = 6 * math.sin(smug * 7) * (1 - ease)
			want[SHELL + Y] = 0.05
			want[FINGER_L + RZ] = 9 + 9 * math.sin(smug * 15)
			turn(want, EYE_L, -8, -14, -7)
			turn(want, EYE_R, 4, -10, 7)
			want[EYE_L + Y], want[EYE_R + Y] = 0.09, -0.07
			if smug >= BACK then
				start(state, "guard")
				state.NextPinch = clock + state.Random:NextNumber(5, 9) - 1.5
				state.NextSnip = math.max(state.NextSnip, clock + 0.5)
			end
		end
	elseif state.Act == "hit" then
		state.Snips = 0
		if t < DRAWN then
			-- Everything in: eyes flat on the shell, claws shut before its face.
			want[SHELL + RX], want[SHELL + Y], want[SHELL + Z] = -5, -0.15, -0.1
			turn(want, EYE_L, 10, 0, 12)
			turn(want, EYE_R, 10, 0, -12)
			want[EYE_L + Y], want[EYE_R + Y] = -0.36, -0.36
			want[EYE_L + Z], want[EYE_R + Z] = 0.1, 0.1
			turn(want, ARM_L, 0, 8, 6)
			turn(want, CLAW_L, 6, 0, -14)
			turn(want, ARM_R, 0, -8, -6)
			turn(want, CLAW_R, 6, 0, 18)
			want[FINGER_L + RZ], want[FINGER_R + RZ] = -8, 14
			for index = 1, #JOINTS do
				hasten(state, (index - 1) * 6, 34, 0.7)
			end
		else
			-- Out again, furious: both claws up, shaken at whoever did it, less and less.
			local rage = t - DRAWN
			local left = 1 - math.min(rage / FURIOUS, 1)
			local shake = math.sin(rage * 40) * left
			if not state.HasHuffed then
				state.HasHuffed = true
				state.Stage.Beat("Huff", clock)
				kick(state, SHELL + Y, 2.8)
			end
			want[SHELL + RX], want[SHELL + Y] = 6 * left, 0.1 * left
			want[SHELL + RZ], want[SHELL + RY] = 9 * shake, 8 * math.cos(rage * 33) * left
			turn(want, ARM_L, 0, 10 * left, -30 * left + 13 * shake)
			turn(want, CLAW_L, 8 * left, 0, 40 * left + 24 * shake)
			turn(want, ARM_R, 0, -10 * left, 32 * left + 15 * shake)
			turn(want, CLAW_R, 8 * left, 0, -46 * left + 30 * shake)
			want[FINGER_L + RZ] = 24 * left + 18 * math.sin(rage * 25) * left
			want[FINGER_R + RZ] = -14 * left - 16 * math.sin(rage * 31) * left
			turn(want, EYE_L, -13, -14, 5 * shake)
			turn(want, EYE_R, -13, -14, 5 * shake)
			want[EYE_L + Y], want[EYE_R + Y] = 0.15 * left, 0.15 * left
			hasten(state, SHELL, 36, 0.4)
			hasten(state, ARM_L, 34, 0.45)
			hasten(state, CLAW_L, 36, 0.4)
			hasten(state, ARM_R, 36, 0.45)
			hasten(state, CLAW_R, 40, 0.4)
			hasten(state, FINGER_L, 30, 0.5)
			hasten(state, FINGER_R, 36, 0.5)
			if rage >= FURIOUS then
				start(state, "guard")
				state.NextPinch = math.max(state.NextPinch, clock + 1.2)
				state.NextSnip = clock + 1
			end
		end
	elseif state.Act == "boss" then
		-- As big as it can, and swaying like a boxer: the body goes, the claws come after, each opening as its side leads.
		state.Snips = 0
		local sway = math.sin(t * 6.4 + 0.5 * math.sin(t * 1.7))
		local late = math.sin(t * 6.4 + 0.5 * math.sin(t * 1.7) - 0.8)
		want[SHELL + Y], want[SHELL + RX] = 0.13 + 0.03 * math.abs(sway), 7
		want[SHELL + X], want[SHELL + RZ], want[SHELL + RY] = 0.1 * sway, -8 * sway, -5 * late
		turn(want, ARM_L, 0, 12, -42 + 9 * late)
		turn(want, ELBOW_L, 0, 0, 14)
		turn(want, CLAW_L, 6, 0, 46 + 6 * late)
		turn(want, ARM_R, 0, -12, 42 + 9 * late)
		turn(want, ELBOW_R, 0, 0, -12)
		turn(want, CLAW_R, 6, 0, -52 + 7 * late)
		want[FINGER_L + RZ] = 40 + 8 * late
		want[FINGER_R + RZ] = -28 + 7 * late
		turn(want, EYE_L, -17, 9 - 8 * sway, 6)
		turn(want, EYE_R, -17, -9 - 8 * sway, -6)
		want[EYE_L + Y], want[EYE_R + Y] = 0.16, 0.16
	end

	-- Its wearer's arm swings back into its place: the claw on that side is lifted out of the way.
	if state.Act == "guard" or state.Act == "hit" then
		local torso = now.Limbs.Torso
		local left = reach(torso, now.Limbs["Left Arm"])
		local right = reach(torso, now.Limbs["Right Arm"])
		if right > 0 then hasten(state, ARM_R, 24, 0.7) end
		want[ARM_L + RY] += 12 * left
		want[ARM_L + RZ] -= 14 * left
		want[CLAW_L + RZ] += 14 * left
		want[ARM_R + RY] -= 24 * right
		want[ARM_R + RZ] += 26 * right
		want[CLAW_R + RZ] -= 28 * right
	end

	-- Off the floor: pressed down as it goes, then the eyes and the claws fly up.
	if now.InAir then
		local fall = math.clamp(-now.Rise / 28, -1, 1)
		want[SHELL + Y] += 0.07 + 0.09 * fall
		want[SHELL + RX] -= 5 * fall
		want[EYE_L + Y] += 0.24 + 0.1 * fall
		want[EYE_R + Y] += 0.24 + 0.1 * fall
		want[EYE_L + RX] -= 16
		want[EYE_R + RX] -= 16
		want[EYE_L + RZ] += 10
		want[EYE_R + RZ] -= 10
		if state.Act == "guard" then
			want[ARM_L + RZ] -= 18 + 16 * fall
			want[ARM_R + RZ] += 20 + 18 * fall
			-- A claw stands up whatever its arm does: what the arm turns it in, it is turned back out.
			want[CLAW_L + RZ] += 24 + 14 * fall
			want[CLAW_R + RZ] -= 27 + 16 * fall
			want[FINGER_L + RZ] = 26
			want[FINGER_R + RZ] = -22
		end
	end
	if now.Jumped then
		kick(state, SHELL + Y, -2.6)
		kick(state, EYE_L + Y, -2.4)
		kick(state, EYE_R + Y, -2.4)
	end
	if now.Landed then
		state.Stage.Beat("Squash", clock)
		kick(state, SHELL + Y, -8)
		kick(state, SHELL + RX, 120)
		kick(state, EYE_L + Y, -7.5)
		kick(state, EYE_R + Y, -7)
		kick(state, EYE_L + RZ, -260)
		kick(state, EYE_R + RZ, 260)
		kick(state, ARM_L + RZ, 330)
		kick(state, ARM_R + RZ, -380)
		kick(state, CLAW_L + RZ, -240)
		kick(state, CLAW_R + RZ, 260)
	end
	-- Each foot that comes down: the shell drops on its legs and rolls to that side, the eyes and the claws nod after.
	if now.Stepped then
		local foot = -state.Foot
		state.Foot = foot
		local hard = now.Run * state.Random:NextNumber(0.8, 1.15)
		kick(state, SHELL + Y, -2.7 * hard)
		kick(state, SHELL + RZ, 62 * foot * hard)
		kick(state, SHELL + RX, 30 * hard)
		kick(state, EYE_L + RX, 150 * hard)
		kick(state, EYE_R + RX, 125 * hard)
		kick(state, EYE_L + RZ, 50 * foot * hard)
		kick(state, EYE_R + RZ, 60 * foot * hard)
		kick(state, ARM_L + RZ, 75 * hard)
		kick(state, ARM_R + RZ, -90 * hard)
		kick(state, CLAW_L + RZ, 46 * foot * hard)
		kick(state, CLAW_R + RZ, 60 * foot * hard)
	end
end

local function settle(state: TState, dt: number)
	local at, speed, want, rate, damp, most = state.At, state.Vel, state.Want, state.Rate, state.Damp, state.Most
	for channel = 1, CHANNELS do
		local w = rate[channel]
		local v = speed[channel] + (w * w * (want[channel] - at[channel]) - 2 * damp[channel] * w * speed[channel]) * dt
		local to = at[channel] + v * dt
		local limit = most[channel]
		if to > limit or to < -limit then
			to = math.clamp(to, -limit, limit)
			v = 0
		end
		at[channel], speed[channel] = to, v
	end
	for _, leg in state.Legs do
		leg.LiftSpeed += (-900 * (leg.Lift + state.Grip) - 34 * leg.LiftSpeed) * dt
		leg.Lift = math.max(-state.Grip, leg.Lift + leg.LiftSpeed * dt)
	end
end

function Motion.Step(state: TState, now: any)
	choose(state, now)
	if now.Clock >= state.NextTap then
		-- A leg finds a better hold.
		state.NextTap = now.Clock + state.Random:NextNumber(0.9, 3.2)
		if not now.InAir and state.Act == "guard" then state.Legs[state.Random:NextInteger(1, #LEGS)].LiftSpeed = 62 end
	end
	local grip = if now.InAir or state.Act == "hit" and state.Since < DRAWN then 0.3 else 0
	state.Grip += (grip - state.Grip) * (1 - math.exp(-now.Dt * 26))
	-- `Left` is what the last frame did not fill a whole step with.
	state.Left = math.min(state.Left + now.Dt, 0.1)
	while state.Left >= STEP do
		settle(state, STEP)
		state.Left -= STEP
	end

	local rig, at = state.Rig, state.At
	for index, name in JOINTS do
		local key = (index - 1) * 6
		Rig.Set(
			rig,
			name,
			CFrame.new(at[key + X], at[key + Y], at[key + Z])
				* CFrame.Angles(rad(at[key + RX]), rad(at[key + RY]), rad(at[key + RZ]))
		)
	end
	local shell = rig.Local.Shell
	for index, leg in state.Legs do
		local moved = shell * leg.Root - leg.Root
		local tap = TAPS[index]
		Rig.Set(rig, leg.Name, CFrame.new(moved))
		Rig.Set(rig, leg.Knee, CFrame.new(-moved))
		Rig.Set(rig, leg.Tip, CFrame.Angles(rad(tap[1] * leg.Lift), rad(tap[2] * leg.Lift), 0))
	end
end

function Motion.After(state: TState, now: any)
	-- The burst rides on the claw while it lives: left behind at a run it flew into the camera.
	if not state.Holder or state.Riding <= 0 and not state.IsThrowing then return end
	local claw = Rig.At(state.Rig, "Claw_L")
	local tips, way = claw * TIPS, claw:VectorToWorldSpace(ALONG)
	-- The attachment's +Y looks out along the claw.
	state.Holder.CFrame = Rig.Real(state.Rig, CFrame.lookAt(tips, tips + way) * CFrame.Angles(-math.pi / 2, 0, 0))
	state.Riding -= now.Dt
	if state.IsThrowing then
		state.IsThrowing = false
		state.Riding = 0.25
		fxBudget.Emit(state.Emitters[1], 1)
		fxBudget.Emit(state.Emitters[2], 7)
	end
end

return Motion
