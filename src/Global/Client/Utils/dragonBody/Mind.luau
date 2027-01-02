--!native
-- The dragon under a hand, a frame at a time: what the player asks for made its pace, its turning, its feet's places and all its
-- body does about them. The python the user passed, line for line (Assets/models/Abilities/Dragon/anim/steer.py, Animations.md 90):
-- on the ground nothing is a clip, each foot is planted and planned (Feet); TakeOff, Fly and Crash are the clips themselves with
-- the player's turning, looking and fire laid over them (Row).
local Clip = require(script.Parent.Clip)
local Feet = require(script.Parent.Feet)
local Fire = require(script.Parent.Fire)
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local Row = require(script.Parent.Row)
local State = require(script.Parent.State)
local Tidy = require(script.Parent.Tidy)
local Tune = require(script.Parent.Tune)

type TState = State.TState

local Mind = {}

local between, smooth, wrap = Maths.Between, Maths.Smooth, Maths.Wrap
local BONE, HEADS = Pose.BONE, Rest.HEADS
local TAU = 2 * math.pi
local ROUND_BACK = math.rad(196)
local FIFTY_SIX = math.rad(56)
local TAIL_WAVE = { math.rad(3), math.rad(4), math.rad(5), math.rad(6), math.rad(7), math.rad(7) }
local HANG_MOST = { 34, 34, 34, 500, 500 }
-- The share of a beat it may come down off: from the one, past the beat's own start, to the other.
local DOWN_FROM, DOWN_TO = 0.97, 0.3
local ENDS = { BONE.Hand_L, BONE.Hand_R, BONE.Toes_L, BONE.Toes_R }

-- `new` as the turn nearest `was`: past the back it goes on round the side it was on.
local function side(new: number, was: number): number
	local on = new + TAU * math.round((was - new) / TAU)
	return if math.abs(on) < ROUND_BACK then on else new
end

local function towards(from: number, to: number, rate: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-rate * dt))
end

local function aim(s: TState, stick: number?, look: number, isHalf: boolean, push: number, isOnGround: boolean)
	s.Off = side(wrap(look - s.Face), s.Off)
	local isBusy = Fire.IsBusy(s.Fire)
	local want = stick
	if want then
		s.IsComing = false
	elseif not isOnGround then
		want = look
	else
		local aside = math.abs(math.deg(s.Off))
		if aside > Tune.LOOK_FREE or isBusy and aside > 12 then s.IsComing = true end
		if aside < 2.5 and math.abs(s.Turning) < math.rad(4) then s.IsComing = false end
		want = if s.IsComing then look else s.Face
	end
	local isAsked = s.IsComing or stick ~= nil or not isOnGround
	s.Err = side(wrap(want :: number - s.Face), if isAsked then s.Err else 0)
	s.Want = 0
	if stick then
		s.Want = if isHalf or isBusy
			then Tune.WALK * math.min(1, push * 2)
			else Tune.WALK + (Tune.RUN - Tune.WALK) * push
	end
	if math.abs(s.Err) > Tune.BIG_FROM then
		s.IsBig = true
	elseif math.abs(s.Err) < math.rad(12) then
		s.IsBig = false
	end
end

local function goGround(s: TState, dt: number)
	local err, pace = s.Err, s.Pace
	s.Bigness = towards(s.Bigness, if s.IsBig then 1 else 0, 6, dt)
	local most = between(pace, Tune.TURN_PACE, Tune.TURN)
	most += (Tune.BIG - most) * (1 - smooth((pace - 0.3) / 3.5)) * s.Bigness
	local push = Tune.TURN_PUSH * (1 - 0.35 * s.Run)
	-- The body waits for a foot at its end.
	local tight = Feet.Stretch(s)
	s.Hurry = math.clamp((tight - 0.5 - 0.32 * math.max(s.Walk, s.Run)) / 0.4, 0, 1)
	s.Slow = towards(s.Slow, math.clamp((1.16 - tight) / 0.26, 0.15, 1), 9, dt)
	local wait = 1 - (1 - s.Slow) * (1 - 0.7 * s.Run)
	local isLoose = s.State == "land"
	local far = math.abs(err)
	local w = wait * math.min(most, math.sqrt(2 * push * 0.36 * far), 3.2 * far)
	if err < 0 then w = -w end
	if isLoose then
		w *= smooth((s.At - Tune.DROP) / 0.4)
	end
	s.Turning += math.clamp(w - s.Turning, -push * dt, push * dt)

	local go = s.Want
		* math.max(0, math.cos(math.clamp(err, -math.pi / 2, math.pi / 2))) ^ 1.5
		* (1 - 0.22 * math.min(1, math.abs(s.Turn)) * s.Walk * (1 - s.Run))
	if isLoose then
		go *= smooth((s.At - Tune.DROP - 0.1) / 0.5)
	end
	local last = 0
	for _, foot in s.Feet do
		if not foot.IsUp then last = math.max(last, foot.Soon) end
	end
	s.Ease = towards(s.Ease, math.clamp((1.05 - last) / 0.06, 0.25, 1), 14, dt)
	local step = go * (if s.Run < 0.5 then s.Ease else 1) - pace
	s.Pace += math.clamp(step, -Tune.STOP * dt, Tune.GO * (0.4 + 0.6 * math.min(1, pace / 6)) * dt)
	s.Goal = go
	s.Acc += ((s.Pace - pace) / dt - s.Acc) * (1 - math.exp(-9 * dt))
	s.Walk = towards(s.Walk, smooth(s.Pace / 3.4), 6, dt)
	s.Run = towards(s.Run, smooth((s.Pace - 8.8) / 4.6), 7, dt)
	s.Turn = towards(s.Turn, s.Turning / FIFTY_SIX, 8, dt)
	-- The hand on the side it turns to lands last.
	if math.abs(s.Turning) > math.rad(9) then s.Lead = towards(s.Lead, if s.Turning > 0 then -1 else 1, 1.2, dt) end

	local pivot = between(s.Pace, Tune.PIVOT_PACE, Tune.PIVOT)
	s.Pivot = pivot
	local x, y = s.X - math.sin(s.Face) * pivot, s.Y + math.cos(s.Face) * pivot
	s.Face += s.Turning * dt
	local on = s.Pace * dt - pivot
	s.X, s.Y = x - math.sin(s.Face) * on, y + math.cos(s.Face) * on
	Feet.Walk(s, dt, true)
end

-- How fast it turns in the air `dt` seconds on, `err` radians from where it looks.
function Mind.AirTurning(turning: number, err: number, dt: number, free: number, brake: number): number
	local far = math.abs(err)
	local push = Tune.AIR_PUSH
	local w = math.min(Tune.TURN_AIR, math.sqrt(2 * push * 0.4 * far), 1.5 * far) * free
	if err < 0 then w = -w end
	local most = push * dt * (1 + 2 * brake)
	return turning + math.clamp(w - turning, -most, most)
end

local function flyTurn(s: TState, dt: number, free: number, brake: number)
	s.Turning = Mind.AirTurning(s.Turning, s.Err, dt, free, brake)
	s.Face += s.Turning * dt
	s.X -= math.sin(s.Face) * s.Pace * dt
	s.Y += math.cos(s.Face) * s.Pace * dt
	if s.State ~= "air" then
		s.Turn += (s.Turning / FIFTY_SIX - s.Turn) * (1 - math.exp(-8 * dt))
	else
		s.Turn -= s.Turn * (1 - math.exp(-4 * dt))
	end
end

-- Where a foot's place lies in the space of what carries its leg, this row: ax, ay, az and its pitches there.
local function hung(s: TState, foot: Feet.TFoot, row: { number }, into: { number })
	local pose = s.Pose
	Pose.Trunk(pose, row)
	local g, at = pose.Turn, pose.Place
	local carrier = if foot.IsHand then BONE.Chest else BONE.Hips
	local i, p = (carrier - 1) * 9, (carrier - 1) * 3
	local o, mirror = foot.At, -foot.Side
	local x, y, z = row[o] * mirror - at[p + 1], row[o + 1] - at[p + 2], row[o + 2] - at[p + 3]
	local bent = row[Pose.IX.hips] + (if foot.IsHand then row[Pose.IX.spine] + row[Pose.IX.chest] else 0)
	into[1] = (HEADS[p + 1] + g[i + 1] * x + g[i + 4] * y + g[i + 7] * z) * mirror
	into[2] = HEADS[p + 2] + g[i + 2] * x + g[i + 5] * y + g[i + 8] * z
	into[3] = HEADS[p + 3] + g[i + 3] * x + g[i + 6] * y + g[i + 9] * z
	into[4], into[5] = row[o + 3] - bent, row[o + 5] - bent
end

-- A foot lets go of the floor: from here it is carried, out of where it was and as fast as it was going.
local function letGo(s: TState, foot: Feet.TFoot, dt: number)
	hung(s, foot, s.Prev, foot.HangSpeed)
	hung(s, foot, s.Last, foot.Hang)
	for index, most in HANG_MOST do
		foot.HangSpeed[index] = math.clamp((foot.Hang[index] - foot.HangSpeed[index]) / dt * 0.55, -most, most)
	end
	foot.IsUp, foot.Lift, foot.Gone = false, 0, s.At
end

local function goOff(s: TState, dt: number)
	local t = s.At
	local pace = Clip.PaceAt(Clip.Get("TakeOff"), t)
	if t < 0.85 then
		s.Pace = math.max(s.PaceFrom * (1 - 0.25 * smooth(t / 0.5)), pace)
	else
		s.Pace += math.clamp(pace - s.Pace, 0, 90 * dt)
	end
	s.Pace = math.min(s.Pace, Tune.FLY)
	s.Goal = s.Pace
	flyTurn(s, dt, smooth((t - Tune.RISEN + 0.3) / 0.6), 1 - smooth(t / 0.5))
	if t > 0.4 then
		s.Walk *= math.exp(-4 * dt)
		s.Run *= math.exp(-3 * dt)
	end
	s.Pivot = 0
	s.Acc *= math.exp(-5 * dt)
	if t < 0.84 then
		local isGoing = s.PaceFrom > 1
		for _, foot in s.Feet do
			if foot.IsUp then isGoing = true end
		end
		if isGoing then Feet.Walk(s, dt, t < 0.42) end
	end
	for _, foot in s.Feet do
		if foot.Gone then continue end
		local isHand = foot.IsHand
		local isOff = foot.IsUp and t > (if isHand then 0.52 else 0.6)
			or t >= (if isHand then 0.66 else 0.8)
			or t > 0.12 and foot.Taut > 0.955
			or t > 0.3 and foot.Soon > (if isHand and t > 0.5 then 0.9 else 0.95)
		if isOff then
			letGo(s, foot, dt)
		elseif not isHand and not foot.IsUp and t > 0.55 then
			foot.Pitch += math.clamp(-62 * smooth((t - 0.58) / 0.24) - foot.Pitch, -420 * dt, 420 * dt)
			foot.Toes = -5 * smooth((t - 0.72) / 0.1)
		end
	end
end

local function goLand(s: TState, dt: number)
	local clip, from = Clip.Get("Crash"), s.CameAt
	s.Pace = Clip.PaceAt(clip, s.At) + (s.PaceFrom - Clip.PaceAt(clip, from)) * (1 - smooth((s.At - from) / 0.3))
	flyTurn(s, dt, 0, 0.6)
	s.Walk, s.Run, s.Pivot, s.Goal = 0, 0, 0, 0
	s.IsBig, s.IsFreed = false, false
	if s.At + dt < Tune.DROP then return end

	-- The slide is over: every foot is where the clip left it, and stays.
	local pose, row = s.Pose, s.Last
	Pose.Trunk(pose, row)
	s.Pace = 0
	local c, n = math.cos(s.Face), math.sin(s.Face)
	for index, foot in s.Feet do
		Pose.Leg(pose, row, index)
		local p = (ENDS[index] - 1) * 3
		local x, y = pose.Place[p + 1], pose.Place[p + 2]
		foot.X, foot.Y = s.X + c * x - n * y, s.Y + n * x + c * y
		foot.Yaw = s.Face - math.rad(row[foot.At + 4]) * foot.Side
		foot.Floor = s.FloorAt(foot, foot.X, foot.Y)
		foot.Gone, foot.IsUp, foot.Clock = nil, false, 0.3
		foot.Lift, foot.Pitch, foot.Toes = 0, 0, 0
	end
	s.IsGoing = false
end

local function body(s: TState, dt: number)
	local state = s.State
	local isGround = state == "ground" or state == "land" and s.At >= Tune.DROP
	local isAir = state == "off" or state == "air"
	local walk, run = s.Walk, s.Run
	local x, y, count = 0, 0, 0
	if isGround then
		local homeX, homeY = 0, 0
		local c, n = math.cos(s.Face), math.sin(s.Face)
		for _, foot in s.Feet do
			local hx, hy = Feet.Home(foot, s.Pace, 0, 0)
			homeX += hx / 4
			homeY += hy / 4
			if foot.IsUp then continue end
			local dx, dy = foot.X - s.X, foot.Y - s.Y
			x += c * dx + n * dy
			y += -n * dx + c * dy
			count += 1
		end
		if count > 0 then
			local share = (1 - 0.6 * walk) * (1 - run)
			x = math.clamp((x / count - homeX) * 0.42, -0.8, 0.8) * share
			y = math.clamp((y / count - homeY) * 0.3, -0.8, 0.8) * share
		end
	end
	s.ShiftXSpeed += (49 * (x - s.ShiftX) - 14 * s.ShiftXSpeed) * dt
	s.ShiftYSpeed += (49 * (y - s.ShiftY) - 14 * s.ShiftYSpeed) * dt
	s.ShiftX += s.ShiftXSpeed * dt
	s.ShiftY += s.ShiftYSpeed * dt

	local fire = s.Fire
	local to = s.Turn * (Tune.LEAD * (1 - walk) + Tune.BEND * walk)
	s.ForeSpeed += (49 * (to - s.Fore) - 14 * s.ForeSpeed) * dt
	s.Fore += s.ForeSpeed * dt
	to = -s.Turn * Tune.TRAIL * (1 - 0.3 * walk)
	s.AftSpeed += (25 * (to - s.Aft) - 10 * s.AftSpeed) * dt
	s.Aft += s.AftSpeed * dt
	local rate = 8 + 3 * run
	s.DipSpeed += (-rate * rate * s.Dip - 1.5 * rate * s.DipSpeed) * dt
	s.Dip += s.DipSpeed * dt
	to = math.clamp(if isGround then s.Acc else 0, -20, 15)
	s.SurgeSpeed += (49 * (to - s.Surge) - 10.08 * s.SurgeSpeed) * dt
	s.Surge += s.SurgeSpeed * dt

	local lean = 0
	if isAir then
		lean = s.Turning / Tune.TURN_AIR * Tune.BANK
		if state == "off" then
			lean *= smooth((s.At - Tune.RISEN + 0.5) / 0.8)
		end
	elseif isGround then
		lean = s.Turn * (Tune.LEAN_WALK * walk * (1 - run) + (Tune.LEAN_RUN / 0.64) * run)
	end
	rate = if isGround then 7 else 5
	s.BankSpeed += (rate * rate * (-lean - s.Bank) - 2 * rate * s.BankSpeed) * dt
	s.Bank += s.BankSpeed * dt

	local off = fire.Off
	local isBreathing = fire.Age < 90 and (not off or fire.Age < off) and state == "ground"
	to = if isBreathing then 1 - 0.55 * walk else 0
	s.BraceSpeed += (49 * (to - s.Brace) - 14 * s.BraceSpeed) * dt
	s.Brace += s.BraceSpeed * dt
	to = if Fire.IsBusy(fire) and state == "ground" and s.Want == 0 and not s.IsComing then 1 - walk else 0
	s.Wide = towards(s.Wide, to, 9, dt)
	s.Thrust = towards(s.Thrust, if isAir or state == "land" and s.At < 1 then 1 else 0, 5, dt)

	local most = Tune.NECK + (Tune.NECK_AIR - Tune.NECK) * s.Thrust
	local look = math.clamp(math.deg(s.Off), -most, most)
	if state == "off" then
		look *= smooth((s.At - Tune.RISEN + 0.4) / 0.4)
	elseif state == "land" then
		look *= if isGround then smooth((s.At - Tune.DROP) / 0.5) else 0
	end
	for index = 1, 5 do
		local r = Tune.NECK_RATE[index]
		s.NeckSpeed[index] += (r * r * (look * Tune.NECK_SHARE[index] - s.Neck[index]) - 2 * r * s.NeckSpeed[index]) * dt
		s.Neck[index] += s.NeckSpeed[index] * dt
	end

	-- The tail, in the world: each length goes after the one before it.
	local before = s.Face + math.rad(s.Aft)
	local stiff = Tune.TAIL * (1 + 0.35 * s.Thrust)
	local wave = (1 - 0.5 * walk) * (1 - 0.7 * s.Thrust)
	for index = 1, 6 do
		local way = before + TAIL_WAVE[index] * math.sin(TAU * s.Time / 6.5 - 0.55 * (index - 1)) * wave
		local d = wrap(way - s.TailWay[index])
		s.TailSpeed[index] += (stiff * stiff * d - 1.9 * stiff * s.TailSpeed[index]) * dt
		s.TailWay[index] += s.TailSpeed[index] * dt
		local soft = 26 * math.tanh(math.deg(wrap(s.TailWay[index] - before)) / 26)
		before += math.rad(soft)
		s.TailWay[index] = before
		s.Tail[index] = soft
	end
end

-- The floor's height and slope under it, as its feet stand (the python's floor was flat: both stay 0 there).
local function ground(s: TState, dt: number)
	local isStanding = s.State == "ground" or s.State == "land" and s.At >= Tune.DROP or s.State == "off" and s.At < 0.5
	if not isStanding then
		s.Ground = towards(s.Ground, s.FloorAt(nil, s.X, s.Y), 3, dt)
		s.Slope = towards(s.Slope, 0, 5, dt)
		s.TailSlope = towards(s.TailSlope, 0, 5, dt)
		return
	end
	local feet = s.Feet
	local hands, hinds = (feet[1].Floor + feet[2].Floor) / 2, (feet[3].Floor + feet[4].Floor) / 2
	local most = math.rad(Tune.SLOPE_MOST)
	local slope = math.clamp(math.atan((hands - hinds) / Tune.SLOPE_SPAN), -most, most)
	s.Ground = towards(s.Ground, (hands + hinds) / 2, Tune.GROUND_RATE, dt)
	s.Slope = towards(s.Slope, slope, Tune.SLOPE_RATE, dt)
	local hipsBack = -HEADS[(BONE.Hips - 1) * 3 + 2]
	local back = Tune.TAIL_BACK
	local behind = s.FloorAt(feet[3], s.X + math.sin(s.Face) * back, s.Y - math.cos(s.Face) * back)
	local rise = s.Ground - math.tan(s.Slope) * hipsBack - behind
	local tailSlope = math.clamp(math.atan(rise / (back - hipsBack)), -most, most)
	s.TailSlope = towards(s.TailSlope, tailSlope, Tune.SLOPE_RATE, dt)
end

-- Seconds until a beat it may come down off, `phase` beats into its flight.
function Mind.BeatIn(phase: number): number
	local share = phase % 1
	return if share < DOWN_TO or share > DOWN_FROM then 0 else (DOWN_FROM - share) * Tune.BEAT
end

-- How far it still goes `at` seconds into coming down, at its own pace.
local slides: { number }? = nil
function Mind.SlideLeft(at: number): number
	local left = slides
	if not left then
		local clip = Clip.Get("Crash")
		local frames = math.ceil(Tune.DROP * 60)
		left = table.create(frames + 1, 0)
		for index = frames, 1, -1 do
			left[index] = left[index + 1] + Clip.PaceAt(clip, (index - 0.5) / 60) / 60
		end
		slides = left
	end
	return left[math.clamp(math.floor(at * 60) + 1, 1, #left)]
end

-- One step of at most 1/30 s. `stick`: the way it is pushed in the world (radians) or nil, and how far; `look`: where the
-- camera looks. `pace`, `beat`, `hand`: held by somebody else while in the air (nil: its own).
function Mind.Step(
	s: TState,
	dt: number,
	stick: number?,
	push: number,
	isHalf: boolean,
	look: number,
	isFiring: boolean,
	isFlying: boolean,
	pace: number?,
	beat: number?,
	hand: number?
)
	s.Time += dt
	s.At += dt
	local isQuiet = s.Fire.Age > 90
	if s.State == "ground" and isFlying and isQuiet and s.DipSpeed > -3 then
		s.State, s.At, s.PaceFrom = "off", 0, s.Pace
		for _, foot in s.Feet do
			foot.Gone = nil
		end
		Row.Begin(s, 0.4, Row.ALL)
	end
	if s.State == "off" and s.At >= Clip.Get("TakeOff").Seconds then
		s.State, s.At, s.Beat = "air", 0, 0
		Row.Begin(s, 0.25, Row.ALL)
	end
	if s.State == "air" and not isFlying and isQuiet and s.At > 0.3 then
		-- It comes down off a beat: from the stroke's own moment, or, if its wings are on their way up, once they are there.
		local phase = s.Beat / Tune.BEAT
		if Mind.BeatIn(phase) == 0 then
			local share = phase % 1 % DOWN_FROM
			s.State, s.PaceFrom = "land", pace or s.Pace
			s.At = if share < 0.14 then share / 0.14 * 0.12 else 0.12 + math.min(1, (share - 0.14) / 0.2) * 0.12
			s.CameAt = s.At
			Row.Begin(s, 0.34, Row.ALL_AND_TUCK)
		end
	end
	local state = s.State
	local isOnGround = state == "ground" or state == "land" and s.At >= Tune.DROP
	local mayFire = state == "ground" or state == "air" or isOnGround and s.At > 2.4 or state == "off" and s.At > 1.5
	Fire.Step(s.Fire, dt, isFiring and mayFire)
	aim(s, stick, look, isHalf, push, isOnGround)
	if isOnGround then
		goGround(s, dt)
	elseif state == "off" then
		goOff(s, dt)
	elseif state == "air" then
		if pace then
			s.Pace = pace
		else
			s.Pace += math.clamp(Tune.FLY - s.Pace, -20 * dt, 30 * dt)
		end
		if beat then
			s.Beat = beat
		else
			s.Beat += dt * (1 + 0.06 * math.abs(s.Turning) / Tune.TURN_AIR)
		end
		flyTurn(s, dt, hand or 1, 0)
	else
		goLand(s, dt)
	end
	if state == "land" then
		if s.At >= Clip.Get("Crash").Seconds then
			s.State = "ground"
			Row.Begin(s, 0.5, Row.ALL)
		elseif s.At >= Tune.DROP + 0.1 and (stick or s.Fire.Age < 90) and not s.IsFreed then
			s.IsFreed = true
			Row.Begin(s, 0.8, Row.BODY)
		end
	end
	if s.State == "ground" then
		for _, foot in s.Feet do
			foot.Gone = nil
		end
	end

	ground(s, dt)
	body(s, dt)
	Row.Make(s, dt)
	Row.Settle(s, dt)
	Tidy.Run(s, dt)
end

return Mind
