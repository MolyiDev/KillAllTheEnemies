-- The Ghost Fox, the movement of the Nine Tails' prize: its rider is on it all the time, as on the toad. As they come into the world the
-- fire of their nine tails runs down into the floor under them and stands up as a fox; it goes in a burst only when they do. Every
-- paw is told where it is (planted on the floor while it bears, a curve while it swings) and its leg is worked out from that, so none
-- ever slides; how it stands, runs, leaps, lands and skids are weights that go over into each other. Standing, it has a will of its
-- own: it breathes, looks about, paws the floor, shakes itself, looks back at its rider.
-- Lengths here are the model's pixels, 8 a stud: y up from the floor, f forward of the body's middle.
local Players = game:GetService("Players")
local Rig = require(script.Parent.Parent.Rig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Motion = {
	-- It comes and goes in its own fire (now.IsUp): never just put away.
	GoesItself = true,
}

local PIXEL = 1 / 8
local TAU = math.pi * 2

-- A print over its life: until when (seconds), which of its light's four pictures (0: out) and how far past itself that is lit, how
-- see-through its burn is. White-hot under the paw and as it leaves, cooling into the cut, the burn left lying a moment longer.
local PRINT_LIFE = {
	{ 0.1, 1, 2.2, 0.3 },
	{ 0.24, 2, 1.7, 0.1 },
	{ 0.45, 3, 1.35, 0.05 },
	{ 0.75, 4, 1.1, 0.05 },
	{ 1.3, 0, 1, 0.1 },
	{ 1.55, 0, 1, 0.35 },
	{ 1.8, 0, 1, 0.6 },
	{ 2.05, 0, 1, 0.82 },
}

local Tune = {
	-- Strides a second, standing start and for each stud a second more: few and long (the user, of 2.45 at a run, 9 studs each: "its
	-- moving too fast for the amount of distance traveled"). At 22 studs a second 1.5, near 15 studs each; at the lobby's 33, 1.85.
	CADENCE = 0.8,
	CADENCE_MORE = 0.032,
	-- Seconds from setting off: the fire runs down, the fox stands up out of it, its rider is on it.
	POUR = 0.16,
	STAND_AT = 0.1,
	SEAT_AT = 0.07,
	SEAT_LONG = 0.2,
	-- A skid; and as its rider goes: it sinks, bursts, and the fire is back in the tails.
	SKID = 0.34,
	BACK = 0.26,
	STEP_OFF = 0.2,
	-- How much higher its rider sits than they stand.
	LIFT = 8.6,
	SPLAY = 48.5,
	AHEAD = 34,
	-- How far to a side of the middle of its rider's screen (as a share of the distance) its head begins to go down, and over how much.
	DUCK_FROM = 0.23,
	DUCK_OVER = 0.07,
	-- How far down it goes while its rider looks at it out of their own eyes (1: as far as
	-- in third person): all the time, wherever it is.
	DUCK_OWN = 2,
	ROAR_EVERY = { 5, 8 },
	-- Standing, it does something of its own so often.
	ACT_AFTER = 1.4,
	ACT_EVERY = { 4, 8 },
}

-- ------------------------------------------------------------------ the fox's own bones, side on: y, f
local SEAT, HIPS, CHEST = Vector2.new(18, -1), Vector2.new(18, -7), Vector2.new(18.5, 6)
local ARM, FORE, HAND = Vector2.new(19, 13), Vector2.new(11.6, 11.6), Vector2.new(4, 12.6)
local THIGH, SHANK, HOCK, FOOT =
	Vector2.new(18, -12.5), Vector2.new(11, -8.4), Vector2.new(6.2, -15.8), Vector2.new(1.7, -14)
-- A paw's place across, for its print.
local FORE_ASIDE, HIND_ASIDE = 5.5, 5.3
-- How far the middle of a hind sole is ahead of the joint it turns on.
local SOLE_AHEAD = 1.2
-- How much of a paw's time on the floor has gone as its print lights.
local PRINT_AT = 0.4

-- A paw's way round one stride: at each share of it, forward, up, and its turns (a forepaw's; a hind one's hock and foot). The first
-- stretch is on the floor, straight back under the body at the floor's own speed.
local BEARS = 0.27
local FORE_WAY = {
	{ 0.00, 21.5, 4.0, 4 },
	{ BEARS, 3.4, 4.0, -10 },
	{ 0.36, -2.0, 7.0, -62 },
	{ 0.50, 2.0, 11.5, -78 },
	{ 0.66, 17.0, 17.0, -30 },
	{ 0.82, 32.0, 15.0, 46 },
	{ 0.93, 28.0, 8.0, 30 },
	{ 1.00, 21.5, 4.0, 4 },
}
local HIND_WAY = {
	{ 0.00, 0.5, 1.7, 30, 4 },
	{ BEARS, -17.6, 2.7, -14, -16 },
	{ 0.36, -31.0, 5.0, -60, -78 },
	{ 0.46, -36.0, 10.5, -78, -100 },
	{ 0.62, -24.0, 11.0, -46, -62 },
	{ 0.78, -6.0, 8.0, 14, -10 },
	{ 0.91, 4.5, 4.6, 36, 14 },
	{ 1.00, 0.5, 1.7, 30, 4 },
}
-- When in the stride each paw comes down: the hind pair, a beat of flight with it stretched out, the fore pair, a beat with it bunched.
-- The second of a pair is the one that leads: the inner one in a turn.
local PAIRS = { 0.555, 0.555, 0.05, 0.05 }
local APART = 0.045
-- How far a planted paw goes back under the body, in studs: by its speed that says what share of the stride it bears.
local BORNE = (FORE_WAY[1][2] - FORE_WAY[2][2]) * PIXEL
-- What the body does round one stride, each on a beat of its own: it is let down fast onto each pair and comes up slower, the hips
-- drive it, the ribs answer them later. { share, degrees or pixels }
local UP_WAY = {
	{ 0.11, -1.2 },
	{ 0.2, 1.2 },
	{ 0.38, 8 },
	{ 0.53, 2.6 },
	{ 0.625, -2 },
	{ 0.71, 0.4 },
	{ 0.88, 6.6 },
	{ 1.01, 2.4 },
}
local HIP_WAY = { { 0.04, 24 }, { 0.17, 5 }, { 0.32, -19 }, { 0.5, -15 }, { 0.67, 1 }, { 0.82, 19 }, { 0.94, 26 } }
local BREAST_WAY = { { 0.03, -15 }, { 0.18, -7 }, { 0.38, 11 }, { 0.54, 3 }, { 0.68, -5 }, { 0.88, -14 } }
local PITCH_WAY = { { 0.02, -4 }, { 0.15, 2 }, { 0.28, 7 }, { 0.44, 1 }, { 0.59, -7 }, { 0.72, -1 }, { 0.86, -3 } }

-- What a stance is told by: the body (pitch, up, hips, chest, neck, head, mane, lean) and the four paws.
local PITCH, UP, HIP, BREAST, NECK, HEAD, MANE, LEAN = 1, 2, 3, 4, 5, 6, 7, 8
type TStance = { Body: { number }, Paws: { { number } } }
local function stance(body: { number }, foreL, foreR, hindL, hindR): TStance
	return { Body = body, Paws = { foreL, foreR, hindL, hindR } }
end
local LEAP = stance(
	{ 15, 9, -10, 2, -14, 4, 10, 22 },
	{ 19.5, 21, -58, 0 },
	{ 15.5, 19, -74, 0 },
	{ -33, 10, -70, -96 },
	{ -29, 7, -60, -82 }
)
local REACH = stance(
	{ -9, 6, 4, 2, 6, 6, 18, 6 },
	{ 25, 7, 22, 0 },
	{ 20, 8.5, 6, 0 },
	{ -16, 11, 8, -20 },
	{ -12, 12.5, 18, -14 }
)
local SKID = stance(
	{ 15, -5.2, 10, -4, 8, -8, -12, -6 },
	{ 28, 4.6, 16, 0 },
	{ 24, 4.4, 14, 0 },
	{ -6, 1.7, 40, 0 },
	{ -10, 1.7, 32, 0 }
)
local STAND = stance(
	{ 0, 0, 0, 0, 4, -3, 0, 7 },
	{ 13.4, 4, 0, 0 },
	{ 11.6, 4, 0, 0 },
	{ -13, 1.7, 0, 0 },
	{ -16, 1.7, -8, 0 }
)
-- A boss is near: low, its paws apart.
local GUARD = stance(
	{ -8, -2.6, 7, -4, -24, 20, 18, 12 },
	{ 18.4, 4, 0, 0 },
	{ 14.6, 4, 0, 0 },
	{ -15, 1.7, 0, 0 },
	{ -18.6, 1.7, -8, 0 }
)
-- Folded up on the floor: what it stands up out of.
local CURLED = stance(
	{ 4, -11, 24, -14, -10, 22, -14, 14 },
	{ 6, 4, 0, 0 },
	{ 3, 4, 0, 0 },
	{ -5, 1.7, 40, 0 },
	{ -8, 1.7, 40, 0 }
)

local STANCES = { CURLED, false, LEAP, REACH, SKID, STAND, GUARD } :: { any }
local ALL = #STANCES
-- What it does of its own while it stands, and for how long.
local ACTS = { { "Shake", 0.85 }, { "Kick", 1.25 }, { "Back", 1.5 }, { "Paw", 1.0 }, { "Sniff", 1.3 } }

-- ------------------------------------------------------------------ R6's own joints (Squad.luau)
local frame = CFrame.new
local JOINTS = {
	{ frame(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), frame(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ frame(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), frame(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ frame(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), frame(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ frame(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), frame(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ frame(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), frame(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ frame(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), frame(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}
-- Where a limb turns and where its middle is, on a body whose torso's middle is the origin.
local TURNS = {
	{ frame(0, 1, 0), frame(0, 1.5, 0) },
	{ frame(1, 0.5, 0), frame(1.5, 0, 0) },
	{ frame(-1, 0.5, 0), frame(-1.5, 0, 0) },
	{ frame(0.5, -1, 0), frame(0.5, -2, 0) },
	{ frame(-0.5, -1, 0), frame(-0.5, -2, 0) },
}
local FLOOR = frame(0, -3, 0)
-- Under the end of its muzzle, from the mask's joint.
local CHIN = Vector3.new(0, -1, -2)
local FOX_AT = frame(0, 18 * PIXEL, 1 * PIXEL)
local HIP_AT = frame(0, 2, 0)

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function degrees(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- A place (y, f) turned as a joint's +x turns it: its top to the back.
local function turned(deg: number, at: Vector2): Vector2
	local a = math.rad(deg)
	local cosine, sine = math.cos(a), math.sin(a)
	return Vector2.new(at.X * cosine + at.Y * sine, at.Y * cosine - at.X * sine)
end

local function wayOf(at: Vector2): number
	return math.deg(math.atan2(at.Y, -at.X))
end

local function wrap(deg: number): number
	return (deg + 180) % 360 - 180
end

-- Two bones, `u` and `w` as they lie at rest, from `a` to `b`: how far each is turned. `fold`: 1 their joint goes ahead, -1 behind.
local function reach(a: Vector2, b: Vector2, u: Vector2, w: Vector2, fold: number): (number, number)
	local lu, lw, d = u.Magnitude, w.Magnitude, b - a
	local far = math.clamp(d.Magnitude, math.abs(lu - lw) * 1.02, (lu + lw) * 0.995)
	local off = math.deg(math.acos(math.clamp((lu * lu + far * far - lw * lw) / (2 * lu * far), -1, 1)))
	local first = wayOf(d) + fold * off
	local joint = a + Vector2.new(-math.cos(math.rad(first)), math.sin(math.rad(first))) * lu
	return first - wayOf(u), wayOf(a + d.Unit * far - joint) - wayOf(w)
end

-- A paw's place at `share` of its stride, on a curve through its keys (straight while it bears).
local function along(way: { { number } }, share: number, into: { number })
	local last = #way
	local index = 1
	while index < last - 1 and share >= way[index + 1][1] do
		index += 1
	end
	local a, b = way[index], way[index + 1]
	local k = (share - a[1]) / (b[1] - a[1])
	local before, after = way[if index > 1 then index - 1 else last - 1], way[if index < last - 1 then index + 2 else 2]
	local spanA = if index > 1 then b[1] - before[1] else b[1] - before[1] + 1
	local spanB = if index < last - 1 then after[1] - a[1] else after[1] + 1 - a[1]
	local long = b[1] - a[1]
	local k2, k3 = k * k, k * k * k
	for column = 2, #a do
		if index == 1 then
			into[column - 1] = a[column] + (b[column] - a[column]) * k
			continue
		end
		-- It leaves the floor going back as fast as it bore, and meets it so.
		local slopeA = if index == 2 then (a[column] - way[1][column]) / a[1] else (b[column] - before[column]) / spanA
		local slopeB = if index == last - 1
			then (way[2][column] - way[1][column]) / way[2][1]
			else (after[column] - a[column]) / spanB
		if column == 3 and (index == 2 or index == last - 1) then
			if index == 2 then slopeA = 0 end
			if index == last - 1 then slopeB = (b[column] - a[column]) / long * 1.2 end
		end
		into[column - 1] = (2 * k3 - 3 * k2 + 1) * a[column]
			+ (k3 - 2 * k2 + k) * slopeA * long
			+ (3 * k2 - 2 * k3) * b[column]
			+ (k3 - k2) * slopeB * long
	end
end

-- A loop through keys, flat where it turns, never past one.
local function round(way: { { number } }, share: number): number
	local last = #way
	share %= 1
	local index = last
	while index > 0 and way[index][1] > share do
		index -= 1
	end
	local function key(at: number): (number, number)
		local whole = math.floor((at - 1) / last)
		local told = way[at - whole * last]
		return told[1] + whole, told[2]
	end
	local ta, a = key(index)
	local tb, b = key(index + 1)
	local t0, before = key(index - 1)
	local t3, after = key(index + 2)
	local long = tb - ta
	local mid, first, final = (b - a) / long, (a - before) / (ta - t0), (after - b) / (t3 - tb)
	local slopeA = if first * mid <= 0 then 0 else 2 * first * mid / (first + mid)
	local slopeB = if final * mid <= 0 then 0 else 2 * final * mid / (final + mid)
	local k = (share - ta) / long
	local k2, k3 = k * k, k * k * k
	return (2 * k3 - 3 * k2 + 1) * a
		+ (k3 - 2 * k2 + k) * slopeA * long
		+ (3 * k2 - 2 * k3) * b
		+ (k3 - k2) * slopeB * long
end

-- A blow felt `late` seconds after the part before it: up fast, let down slower.
local function felt(since: number, late: number): number
	local t = since - late
	if t <= 0 then return 0 end
	return 1.75 * (math.exp(-8 * t) - math.exp(-34 * t))
end

function Motion.New(rig, stage)
	local fx = stage.Fx
	fx = fx and (fx:FindFirstChild("GhostFox", true) or fx)
	local function copy(name: string): BasePart?
		if not fx then return nil end
		local made = fx[name]:Clone()
		made.Parent = stage.Folder
		return made
	end
	local drops, paws, prints = {}, {}, {}
	for index = 1, 9 do
		drops[index] = copy("Drop")
	end
	for index = 1, 4 do
		paws[index] = copy("Paw")
	end
	for index = 1, 16 do
		local part = copy("Print")
		if part then
			prints[index] = { Part = part, Char = part.Char, Ember = part.Ember, Lick = part.Lick, At = -9, Step = 0 }
		end
	end
	local heart, ring = copy("Heart"), copy("Ring")
	if heart then
		heart.Shed.Enabled, heart.Shed.Rate = true, 0
	end
	for _, drop in drops do
		drop.Pour.Enabled, drop.Pour.Rate = true, 0
	end
	for _, paw in paws do
		paw.Skid.Enabled, paw.Skid.Rate = true, 0
	end
	stage.Shared.Ride = 0
	return {
		Rig = rig,
		Stage = stage,
		Random = Random.new(stage.Seed + 4),
		HasTails = stage.With.NineTails == true,
		-- "Gone", "Come", "Ridden" or "Go", and since when.
		Mode = "Gone",
		Since = -9,
		WasRunning = false,
		LastRun = 0,
		-- How much of it is there, how far its rider is in the seat.
		Seen = 0,
		Seat = 0,
		SkidUntil = -9,
		-- Its own act: which, since when, and when the next.
		Act = nil :: string?,
		ActFrom = 0,
		ActLong = 1,
		ActAt = 2,
		ActTurn = 0,
		Beats = 0,
		-- Its feet as it turns on the spot.
		StepPhase = 0,
		Stepping = 0,
		LastYaw = nil :: number?,
		-- Where it looks: to its left, up; on springs.
		LookY = 0,
		LookYSpeed = 0,
		LookX = 0,
		LookXSpeed = 0,
		-- What it does, as shares that go over into each other: STANCES' (2: the gallop).
		Shares = { 1, 0, 0, 0, 0, 0, 0 },
		SharesSpeed = { 0, 0, 0, 0, 0, 0, 0 },
		-- A planted paw's place in the world, and how far that is off its curve (forward, across).
		Planted = { false, false, false, false } :: { any },
		OffAhead = { 0, 0, 0, 0 },
		OffAside = { 0, 0, 0, 0 },
		Bear = BEARS,
		Lead = 0,
		-- The last blow that ran through it: when, how hard (a landing 1).
		WaveAt = -9,
		WaveSize = 0,
		Roar = 0,
		RoarSpeed = 0,
		HeadUp = 0,
		HeadSpeed = 0,
		Lift = 0,
		RiderUp = 0,
		RiderSpeed = 0,
		LastSeat = 0,
		Phase = 0,
		-- Springs: its body's drop under a landing, the seat's late follow of the back, its turn, its mane, its jaw.
		Drop = 0,
		DropSpeed = 0,
		Late = 0,
		LateSpeed = 0,
		Turn = 0,
		TurnSpeed = 0,
		Mane = 0,
		ManeSpeed = 0,
		Jaw = 0,
		JawSpeed = 0,
		Shaking = 0,
		IsRaking = nil :: number?,
		LastUp = 0,
		RoarAt = 0,
		IsBoss = false,
		Duck = 0,
		Chin = 0,
		RoarUntil = -9,
		TailTurn = { 0, 0, 0 },
		TailSpeed = { 0, 0, 0 },
		TailSide = { 0, 0, 0 },
		TailSideSpeed = { 0, 0, 0 },
		Body = table.create(8, 0),
		Paws = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } },
		Swing = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } },
		Shares_ = { 0, 0, 0, 0 },
		Fell = { false, false, false, false },
		-- Where each paw last stood, for the print it leaves.
		Spots = {} :: { CFrame },
		Printed = { false, false, false, false },
		PairAt = { -9, -9 },
		PoundAt = -9,
		Drops = drops,
		DropFrom = table.create(9, Vector3.zero),
		PawParts = paws,
		Prints = prints,
		NextPrint = 1,
		Heart = heart,
		Ring = ring,
		Fade = 1,
		FoxOwn = CFrame.identity,
	}
end

local function go(state, mode: string, clock: number)
	state.Mode, state.Since = mode, clock
end

local function burstUp(state, at: Vector3, many: number)
	if not state.Heart then return end
	state.Heart.CFrame = Rig.Real(state.Rig, CFrame.new(at) * state.HeartTurn)
	fxBudget.Emit(state.Heart.Up, many)
end

-- When it comes and goes, and what it is on: off the body every frame, so a start in the middle of a skid is a gallop again at once.
local function decide(state, now)
	local clock, dt, stage = now.Clock, now.Dt, state.Stage
	local change = if dt > 0 then (now.Run - state.LastRun) / dt else 0
	state.LastRun = now.Run
	local wasRunning = state.WasRunning
	local isRunning = if wasRunning
		then now.Run > 0.04 and not (now.Run < 0.7 and change < -1.5)
		else now.Run > 0.04 and change > -0.5
	if now.InAir then isRunning = wasRunning end
	state.WasRunning = isRunning
	local mode, spent = state.Mode, clock - state.Since
	if mode == "Gone" then
		if now.IsUp then
			go(state, "Come", clock)
			state.Phase, state.Bursted = 0.93, false
			for index = 1, ALL do
				state.Shares[index], state.SharesSpeed[index] = if index == 1 then 1 else 0, 0
			end
			stage.Beat("Pour", clock)
		end
	elseif mode == "Come" then
		if spent >= Tune.STAND_AT and not state.Bursted then
			state.Bursted = true
			burstUp(state, now.Root.Position - Vector3.yAxis * 2.4, 30)
			state.DropSpeed, state.JawSpeed = 60, -620
			stage.Beat("Stand", clock)
		end
		if spent >= 0.3 then go(state, "Ridden", clock) end
	elseif mode == "Ridden" then
		if not now.IsUp then
			go(state, "Go", clock)
			burstUp(state, now.Root.Position - Vector3.yAxis * 1.1, 44)
			if state.Ring then
				state.Ring.CFrame = Rig.Real(state.Rig, CFrame.new(now.Root.Position - Vector3.yAxis * 2.7))
				fxBudget.Emit(state.Ring.Pixels, 22)
			end
			stage.Beat("Burst", clock)
		elseif isRunning and not wasRunning then
			state.Act = nil
			-- It sinks into the push and is off.
			state.Phase = 0.95
			state.DropSpeed -= 55
			state.SkidUntil = -9
			stage.Beat("Off", clock)
			stage.Beat("FlameOn", clock)
		elseif wasRunning and not isRunning then
			state.SkidUntil = clock + Tune.SKID
			state.ActAt = clock + Tune.SKID + Tune.ACT_AFTER
			stage.Beat("Skid", clock)
			stage.Beat("FlameOff", clock)
		end
	elseif mode == "Go" and spent >= Tune.BACK then
		go(state, "Gone", clock)
		stage.Shared.Returned = clock
		stage.Beat("Home", clock)
	end
	stage.Shared.IsPouring = state.Mode == "Come" and clock - state.Since < 0.17
	if now.Jumped and state.Mode == "Ridden" then stage.Beat("Leap", clock) end
	if now.Landed and state.Mode == "Ridden" then
		state.DropSpeed -= 130
		state.WaveAt, state.WaveSize = clock, 1
		state.Phase = 0.62
		if state.Ring then
			state.Ring.CFrame = Rig.Real(state.Rig, CFrame.new(now.Root.Position - Vector3.yAxis * 2.7))
			fxBudget.Emit(state.Ring.Pixels, 30)
		end
		state.PoundAt = clock
		stage.Beat("Pound", clock)
	end
	-- A boss, or a blow: its jaw opens, its head goes down.
	-- (A boss as it comes always gets its own, however lately it snapped at a blow.)
	local meets = now.Boss > 0.3 and not state.IsBoss
	state.IsBoss = now.Boss > 0.3
	if state.Seen > 0.9 and (meets or (clock >= state.RoarAt and (state.IsBoss or now.WasHit))) then
		state.RoarAt = clock + state.Random:NextNumber(Tune.ROAR_EVERY[1], Tune.ROAR_EVERY[2])
		state.RoarUntil = clock + (if now.Boss > 0.3 and not isRunning then 0.95 else 0.55)
		state.Act = nil
		if now.WasHit then
			state.WaveAt, state.WaveSize = clock, -0.6
		end
		stage.Beat(if now.WasHit then "Snap" else "Snarl", clock)
	end
	-- What it does of its own, one after another, at uneven times.
	if state.Act and clock - state.ActFrom >= state.ActLong then
		state.Act = nil
		state.ActAt = clock + state.Random:NextNumber(Tune.ACT_EVERY[1], Tune.ACT_EVERY[2])
	end
	if
		not state.Act
		and state.Mode == "Ridden"
		and not isRunning
		and not now.InAir
		and clock >= state.ActAt
		and clock >= state.SkidUntil
		and now.Boss < 0.1
	then
		state.ActTurn = state.ActTurn % #ACTS + 1
		local act = ACTS[state.ActTurn]
		state.Act, state.ActFrom, state.ActLong, state.Beats = act[1], clock, act[2], 0
		stage.Beat(act[1], clock)
	end
end

local function cadence(speed: number): number
	return Tune.CADENCE + Tune.CADENCE_MORE * speed
end

-- The gallop's stance at the stride it is in, into state.Body and state.Swing.
local function gallop(state, now, flat: CFrame, isOn: boolean)
	local phase, body, dt = state.Phase, state.Body, now.Dt
	-- No stride is the last one: its size wanders.
	local size = math.clamp(now.Speed / 18, 0.55, 1.1)
		* (1 + 0.07 * math.sin(now.Clock * 0.71) + 0.05 * math.sin(now.Clock * 1.93 + 1))
	body[PITCH] = round(PITCH_WAY, phase) * size
	body[UP] = 1.6 + (round(UP_WAY, phase) - 1.6) * size
	body[HIP] = 4 + (round(HIP_WAY, phase) - 4) * size
	body[BREAST] = -3 + (round(BREAST_WAY, phase) + 3) * size
	-- The head stays where it looks: the neck takes back what the body does under it.
	body[NECK] = -11 - (body[PITCH] + body[BREAST]) * 0.85
	-- And it comes after the back: up late, down late, still level.
	local late = (round(UP_WAY, phase - 0.075) - round(UP_WAY, phase)) * size
	body[NECK] += 4.2 * late
	body[HEAD] = 9 + 0.1 * round(HIP_WAY, phase - 0.12) - 3.2 * late
	body[MANE] = 14
	body[LEAN] = 15 + 0.17 * round(HIP_WAY, phase - 0.09)
	-- A paw bears for as long as the floor takes to carry it back under the body.
	local quick = cadence(now.Speed)
	state.Bear = math.clamp(BORNE * quick / math.max(now.Speed, 5), 0.13, 0.5)
	state.Lead += (math.clamp(now.Turn, -1, 1) - state.Lead) * (1 - math.exp(-dt * 3.5))
	for paw = 1, 4 do
		local falls = PAIRS[paw] + APART * state.Lead * (if paw % 2 == 1 then 1 else -1)
		if math.abs(state.Lead) < 0.4 then
			falls += (0.4 - math.abs(state.Lead)) * APART * (if paw % 2 == 1 then 1 else -1)
		end
		local share = (phase - falls) % 1
		state.Shares_[paw] = share
		local bear = state.Bear
		local told = if share < bear then share / bear * BEARS else BEARS + (share - bear) / (1 - bear) * (1 - BEARS)
		local swing = state.Swing[paw]
		along(if paw <= 2 then FORE_WAY else HIND_WAY, told, swing)
		-- Down, it is where it came down, whatever the body does over it (a turn, a run aside); up, what that had put it off its curve
		-- dies away.
		local aside = (if paw <= 2 then FORE_ASIDE else HIND_ASIDE) * (if paw % 2 == 1 then -1 else 1)
		if share < bear and isOn then
			if not state.Planted[paw] then
				state.Planted[paw] = (flat * CFrame.new(
					(aside + state.OffAside[paw]) * PIXEL,
					-3,
					-(swing[1] + state.OffAhead[paw]) * PIXEL
				)).Position
			end
			local at = flat:PointToObjectSpace(state.Planted[paw])
			state.OffAhead[paw] = math.clamp(-at.Z / PIXEL - swing[1], -14, 14)
			state.OffAside[paw] = math.clamp(at.X / PIXEL - aside, -9, 9)
		else
			state.Planted[paw] = false
			local left = math.exp(-dt * 13)
			state.OffAhead[paw] *= left
			state.OffAside[paw] *= left
		end
		swing[1] += state.OffAhead[paw]
	end
end

function Motion.Body(state, transforms, now)
	local clock, dt, root = now.Clock, now.Dt, now.Root
	local look = root.LookVector
	state.HeartTurn = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
	decide(state, now)
	local spent = clock - state.Since
	local mode = state.Mode
	local isThere = mode == "Come" or mode == "Ridden"
	local steps = math.max(1, math.ceil(dt * 120))
	local h = dt / steps

	-- How much of it is seen, and where its rider is between the floor and the seat.
	if mode == "Come" then
		state.Seen = math.max(state.Seen, smooth((spent - Tune.STAND_AT) / 0.05))
		state.Seat = math.max(state.Seat, smooth((spent - Tune.SEAT_AT) / Tune.SEAT_LONG))
	elseif isThere then
		state.Seen, state.Seat = 1, math.min(1, state.Seat + dt * 8)
	elseif mode == "Go" then
		state.Seen, state.Seat = 1 - smooth((spent - 0.05) / 0.04), 1 - smooth((spent - 0.03) / Tune.STEP_OFF)
	else
		state.Seen, state.Seat = 0, 0
	end
	state.Stage.Shared.Ride = state.Seat
	if state.Seen <= 0 and state.Seat <= 0 then
		now.RideFrame = nil
		return transforms, root
	end

	-- What it is doing goes over into what it does next.
	local isRunning = state.WasRunning
	local want = if mode == "Come" and spent < Tune.STAND_AT + 0.03
		then 1
		elseif mode == "Go" then 3
		elseif now.InAir then if now.Rise > -3 then 3 else 4
		elseif isRunning then 2
		elseif clock < state.SkidUntil then 5
		elseif now.Boss > 0.3 or clock < state.RoarUntil then 7
		else 6
	-- (Each share a spring that never rings: what it did dies away and what it does grows, no switch moves anything in a frame.)
	local rate = if mode == "Go" then 42 elseif want == 5 then 27 elseif want == 2 then 24 elseif want == 6 then 13 else 19
	-- In the air it goes over from the leap to the reach for the floor as it falls: never a pose held.
	local falling = if now.InAir and mode ~= "Go" then smooth((13 - now.Rise) / 30) else 0
	local shares, shareSpeeds, total = state.Shares, state.SharesSpeed, 0
	for index = 1, ALL do
		local aim = if index == want then 1 else 0
		if now.InAir and mode ~= "Go" then
			aim = if index == 3 then 1 - falling elseif index == 4 then falling else 0
		end
		for _ = 1, steps do
			shareSpeeds[index] += (rate * rate * (aim - shares[index]) - 2 * rate * shareSpeeds[index]) * h
			shares[index] = math.max(0, shares[index] + shareSpeeds[index] * h)
		end
		total += shares[index]
	end
	total = math.max(total, 1e-3)
	if not now.InAir then
		state.Phase = (state.Phase + dt * cadence(now.Speed) * (1 + 0.035 * math.sin(clock * 0.53))) % 1
	end
	local body, paws = state.Body, state.Paws
	gallop(state, now, CFrame.new(root.Position) * state.HeartTurn, isRunning and mode == "Ridden" and not now.InAir)
	local mine = shares[2] / total
	for part = 1, 8 do
		local sum = body[part] * mine
		for index = 1, ALL do
			local other = STANCES[index]
			if other then
				sum += other.Body[part] * shares[index] / total
			end
		end
		body[part] = sum
	end
	for paw = 1, 4 do
		for part = 1, 4 do
			local sum = (state.Swing[paw][part] or 0) * mine
			for index = 1, ALL do
				local other = STANCES[index]
				if other then
					sum += other.Paws[paw][part] * shares[index] / total
				end
			end
			paws[paw][part] = sum
		end
	end

	-- Standing: it breathes, its feet step as it is turned on the spot, and it does as it likes.
	local still = (shares[6] + shares[7]) / total
	local yaw = math.atan2(-look.X, -look.Z)
	local spun = if state.LastYaw and dt > 0 then ((yaw - state.LastYaw + math.pi) % TAU - math.pi) / dt else 0
	state.LastYaw = yaw
	state.Stepping += (math.clamp(math.abs(spun) / 1.6, 0, 1) - state.Stepping) * (1 - math.exp(-dt * 12))
	state.StepPhase += dt * (5 + 3 * state.Stepping)
	local breath = math.sin(clock * 2.3)
	body[UP] += 0.55 * breath * still
	body[BREAST] += 1.6 * breath * still
	body[NECK] -= 1.2 * math.sin(clock * 2.3 - 0.7) * still
	for paw = 1, 4 do
		local step = math.max(0, math.sin(state.StepPhase * 2 + (if paw == 1 or paw == 4 then 0 else math.pi)))
		paws[paw][2] += 3.2 * step * state.Stepping * still
	end
	local lookY, lookX, roll, mane = 0, 0, 0, 0
	-- Its weight goes from one hip to the other.
	local sway, swing = 2.6 * math.sin(clock * 0.9) * still, 3 * math.sin(clock * 0.9 - 0.5) * still
	lookY += 9 * math.sin(clock * 0.43) * still + 0.5 * (now.Gaze or 0) * still
	local act = state.Act
	if act then
		local k = (clock - state.ActFrom) / state.ActLong
		local whole = smooth(k * 5) * (1 - smooth((k - 0.78) / 0.22))
		if act == "Paw" then
			-- Its right forepaw rakes the floor, twice.
			local rake = (k * 2.2 - 0.1) % 1
			local isOn = k > 0.05 and k < 0.95
			local lift = if rake < 0.45 then math.sin(math.pi * rake / 0.45) else 0
			local far = if rake < 0.45 then smooth(rake / 0.45) else 1 - smooth((rake - 0.45) / 0.4)
			if isOn then
				paws[2][1] += (10 * far - 3) * whole
				paws[2][2] += 6 * lift * whole
				paws[2][3] += (-26 * lift + 10 * far) * whole
				if rake > 0.5 and state.Beats < math.floor(k * 2.2 - 0.1) + 1 then
					state.Beats += 1
					state.IsRaking = 2
				end
			end
			lookX = -16 * whole
			body[UP] -= 0.6 * whole
		elseif act == "Shake" then
			-- From the head back, as a wet dog does.
			local wave = math.sin(TAU * 5.2 * (clock - state.ActFrom))
			roll = 15 * wave * whole
			mane = 17 * math.cos(TAU * 5.2 * (clock - state.ActFrom)) * whole
			body[UP] -= 1.2 * whole
			-- (Its rump last, and the widest: what its rider sees.)
			local late = math.sin(TAU * 5.2 * (clock - state.ActFrom) - 1.5)
			local after = smooth((k - 0.12) * 5) * (1 - smooth((k - 0.84) / 0.16))
			sway += 13 * late * after
			swing += 6 * late * after
			state.Shaking = whole
		elseif act == "Kick" then
			-- Its hind paws throw the floor behind it, one, the other, and again.
			local beat = k * 4.3 - 0.15
			local which = math.floor(beat)
			local share = beat - which
			if which >= 0 and which < 4 then
				local paw = 3 + which % 2
				local far = if share < 0.35 then 5 * smooth(share / 0.35) else 5 - 19 * smooth((share - 0.35) / 0.35)
				far *= 1 - smooth((share - 0.7) / 0.3)
				paws[paw][1] += far
				paws[paw][2] += (if share < 0.35 then 3.5 * math.sin(math.pi * share / 0.35) else 0) + 5 * smooth(
					(share - 0.45) / 0.15
				) * (1 - smooth((share - 0.7) / 0.3))
				paws[paw][3] -= 40 * smooth((share - 0.35) / 0.2) * (1 - smooth((share - 0.7) / 0.3))
				paws[paw][4] -= 46 * smooth((share - 0.35) / 0.2) * (1 - smooth((share - 0.7) / 0.3))
				sway += (if paw == 3 then 5 else -5) * math.sin(math.pi * share)
				if share > 0.38 and state.Beats <= which then
					state.Beats = which + 1
					state.IsRaking = paw
				end
			end
			body[HIP] += 5 * whole
			body[UP] += 0.8 * whole
			lookX = 8 * whole
		elseif act == "Back" then
			-- Round to its rider, chin up.
			lookY = 62 * whole
			lookX = 13 * whole
		else
			-- Nose to the floor, side to side.
			lookX = -30 * whole
			lookY = 20 * math.sin(TAU * 1.5 * k) * whole
			body[PITCH] -= 3 * whole
		end
	end
	if act ~= "Shake" then state.Shaking = 0 end

	-- Its paws judder over the floor as they brake.
	local brakes = shares[5] / total
	if brakes > 0.05 then
		body[UP] += 0.45 * math.sin(TAU * 11 * clock) * brakes
		body[PITCH] += 0.9 * math.sin(TAU * 11 * clock + 1) * brakes
		for paw = 1, 4 do
			paws[paw][1] += 0.8 * math.sin(TAU * 12 * clock + paw * 1.7) * brakes
		end
	end
	-- A blow runs through it, each part a moment after the one before.
	local since, blow = clock - state.WaveAt, state.WaveSize
	if since < 1 then
		body[BREAST] -= 9 * blow * felt(since, 0)
		body[HIP] += 11 * blow * felt(since, 0.045)
		body[NECK] -= 13 * blow * felt(since, 0.05)
		body[HEAD] += 15 * blow * felt(since, 0.1)
		body[MANE] -= 26 * blow * felt(since, 0.12)
		body[LEAN] += 13 * blow * felt(since, 0.07)
	end

	-- The springs under all of it.
	local turnAim = math.clamp(now.Turn / 2, -1, 1)
	local roarAim = if clock < state.RoarUntil then 1 else 0
	local maneAim = body[MANE] + 10 * state.Roar - (body[UP] - state.LastUp) * 5
	state.LastUp = body[UP]
	local seatFrom = state.LastSeat
	for step = 1, steps do
		state.RoarSpeed += (330 * (roarAim - state.Roar) - 26 * state.RoarSpeed) * h
		state.Roar += state.RoarSpeed * h
		state.DropSpeed += (-420 * state.Drop - 24 * state.DropSpeed) * h
		state.Drop = math.clamp(state.Drop + state.DropSpeed * h, -8, 5)
		local up = body[UP] + state.Drop
		-- The rider is a weight, met by the seat: over the top of a rise they hang a moment.
		local seatNow = seatFrom + (up - seatFrom) * step / steps
		state.RiderSpeed -= 1150 * h
		state.RiderUp += state.RiderSpeed * h
		if state.RiderUp <= seatNow then
			state.RiderUp = seatNow
			state.RiderSpeed = math.max(state.RiderSpeed, (up - seatFrom) / math.max(dt, 1e-3))
		elseif state.RiderUp > seatNow + 2 then
			state.RiderUp, state.RiderSpeed =
				seatNow + 2, math.min(state.RiderSpeed, (up - seatFrom) / math.max(dt, 1e-3))
		end
		state.HeadSpeed += (330 * (state.Drop - state.HeadUp) - 27 * state.HeadSpeed) * h
		state.HeadUp += state.HeadSpeed * h
		state.LateSpeed += (520 * (up - state.Late) - 26 * state.LateSpeed) * h
		state.Late = math.clamp(state.Late + state.LateSpeed * h, -9, 13)
		state.TurnSpeed += (95 * (turnAim - state.Turn) - 13 * state.TurnSpeed) * h
		state.Turn = math.clamp(state.Turn + state.TurnSpeed * h, -1.2, 1.2)
		state.ManeSpeed += (240 * (maneAim - state.Mane) - 14 * state.ManeSpeed) * h
		state.Mane = math.clamp(state.Mane + state.ManeSpeed * h, -26, 34)
		state.LookYSpeed += (90 * (lookY - state.LookY) - 14 * state.LookYSpeed) * h
		state.LookY += state.LookYSpeed * h
		state.LookXSpeed += (110 * (lookX - state.LookX) - 15 * state.LookXSpeed) * h
		state.LookX += state.LookXSpeed * h
		state.JawSpeed += (300 * (-30 * roarAim - 4 * mine * (0.5 + 0.5 * math.cos(TAU * state.Phase)) - state.Jaw) - 22 * state.JawSpeed) * h
		state.Jaw = math.clamp(state.Jaw + state.JawSpeed * h, -34, 2)
	end
	state.LastSeat = body[UP] + state.Drop
	local roar = state.Roar
	local pitch, up, turn = body[PITCH] - 5 * roar * mine, body[UP] + state.Drop, state.Turn
	local rig, set = state.Rig, Rig.Set
	local fox = CFrame.new(0, up * PIXEL, 0) * degrees(pitch, 7 * turn, 13 * turn + roll * 0.16)
	state.FoxOwn = fox
	set(rig, "Fox", fox)

	-- Its back bends, its neck keeps the head level and looks into the turn.
	local hips, breast = body[HIP], body[BREAST]
	-- (Before a boss its head is low already.)
	local guard = shares[7] / total
	-- (Its head comes after its back: up late, down late.)
	local neck, head =
		body[NECK] + 2 * math.clamp(state.Drop - state.HeadUp, -4, 4) * -1 - 9 * roar * (1 - guard),
		body[HEAD] + 12 * roar
	set(rig, "Fox.2", degrees(hips, -5 * turn + swing, sway))
	set(rig, "Fox.3", degrees(breast, 6 * turn, 0))
	-- On its rider's own screen it runs head down while its ears would stand in what they aim at.
	local duckAim = 0
	if now.IsOwnView then
		duckAim = Tune.DUCK_OWN
	elseif now.Aim and Rig.At(rig, "Mask") then
		local at = now.Aim:PointToObjectSpace(Rig.At(rig, "Mask").Position)
		duckAim = smooth((Tune.DUCK_FROM - math.abs(at.X / math.min(at.Z, -1))) / Tune.DUCK_OVER)
	end
	state.Duck += (duckAim - state.Duck) * (1 - math.exp(-dt * 12))
	-- (Low before a boss already, it only goes on to the floor, not through it.)
	local pressed = math.min(state.Duck, 1)
	local further = state.Duck - pressed
	neck -= (40 + 3 * math.max(0, up - 1)) * pressed * (1 - 0.95 * guard) + 40 * further
	head += 24 * (pressed * (1 - guard) + further)
	-- Its chin never goes into the floor: as low as it may, the nose comes up.
	local mask = Rig.At(rig, "Mask")
	local low = if mask then (mask * CHIN).Y - (root.Position.Y - 3) else 1
	local chinAim = math.clamp((0.42 - low) / PIXEL, 0, 7)
	state.Chin += (chinAim - state.Chin) * (1 - math.exp(-dt * (if chinAim > state.Chin then 40 else 9)))
	head += 5 * state.Chin
	local looks = 8 * turn + state.LookY * 0.5
	set(rig, "Fox.4", degrees(neck + state.LookX * 0.7, looks, 3 * turn + roll * 0.4))
	set(rig, "Fox.5", degrees(head + state.LookX * 0.3, looks, 2 * turn + roll))
	set(rig, "MaskJaw", degrees(state.Jaw, 0, 0))
	-- (Pressed flat while its head is down for the aim.)
	-- (Bent further down than that, its lower spikes would come up through the neck: they stand off it instead.)
	local crest = state.Mane * (1 - 0.8 * pressed) - 16 * pressed + 44 * further
	set(rig, "Fox.20", degrees(crest, 0, mane))
	set(rig, "Fox.21", degrees(0, -crest, mane))
	set(rig, "Fox.22", degrees(0, crest, mane))
	set(rig, "Fox.23", degrees(-state.Mane * 0.6, 0, 0))

	-- Each leg from where its paw is.
	local seat = SEAT + Vector2.new(up, 0)
	local hipsAt, breastAt = seat + turned(pitch, HIPS - SEAT), seat + turned(pitch, CHEST - SEAT)
	local hipTurn, breastTurn = pitch + hips, pitch + breast
	local shoulder = breastAt + turned(breastTurn, ARM - CHEST)
	local hip = hipsAt + turned(hipTurn, THIGH - HIPS)
	-- (The body is turned and banked over them: each paw's place is told in the frame its leg hangs in, and the leg leans out to it.)
	local rootBank = if now.InAir then 0 else root.RightVector.Y
	local bank = math.rad(13 * turn + roll * 0.16) + rootBank
	local function legs(paw: number, isHind: boolean, top: Vector2, twist: number, over: number): (Vector2, number)
		local at = paws[paw]
		local width = (if isHind then HIND_ASIDE else FORE_ASIDE) * (if paw % 2 == 1 then -1 else 1)
		local ahead, across = at[1], width + state.OffAside[paw] * mine
		local cosine, sine = math.cos(twist), math.sin(twist)
		-- (+yaw is to its left: what stands ahead goes left with it.)
		ahead, across = ahead * cosine - across * sine, across * cosine + ahead * sine
		-- Down a banked side the hip is lower, up the other it is higher.
		local tall = top.X + width * math.sin(over) - at[2]
		local tilt = math.atan2(across - width * math.cos(over), math.max(7, tall))
		-- What a leg leaning out needs of its own length; and it leans that much less where the body leans it already.
		return Vector2.new(top.X - tall / math.max(math.cos(tilt), 0.6), ahead), math.deg(tilt - over)
	end
	for paw = 1, 2 do
		local at, first = paws[paw], if paw == 1 then 6 else 9
		local place, out = legs(paw, false, shoulder, math.rad(13 * turn), bank)
		local a, b = reach(shoulder, place, FORE - ARM, HAND - FORE, -1)
		set(rig, `Fox.{first}`, degrees(0, 0, out) * degrees(wrap(a - breastTurn), 0, 0))
		set(rig, `Fox.{first + 1}`, degrees(wrap(b - a), 0, 0))
		set(rig, `Fox.{first + 2}`, degrees(wrap(at[3] - b), 0, 0))
	end
	for paw = 3, 4 do
		local at, first = paws[paw], if paw == 3 then 12 else 16
		local place, out = legs(paw, true, hip, math.rad(2 * turn + swing), bank + math.rad(sway))
		local hock = place - turned(at[3], FOOT - HOCK)
		local a, b = reach(hip, hock, SHANK - THIGH, HOCK - SHANK, 1)
		set(rig, `Fox.{first}`, degrees(0, 0, out) * degrees(wrap(a - hipTurn), 0, 0))
		set(rig, `Fox.{first + 1}`, degrees(wrap(b - a), 0, 0))
		set(rig, `Fox.{first + 2}`, degrees(wrap(at[3] - b), 0, 0))
		set(rig, `Fox.{first + 3}`, degrees(wrap(at[4] - at[3]), 0, 0))
	end

	-- Its own tail, when no nine are worn: up out of the haunches' way, each bone after the one before.
	local side, sideSpeed, bend, bendSpeed = state.TailSide, state.TailSideSpeed, state.TailTurn, state.TailSpeed
	for bone = 1, 3 do
		local lifts = if bone == 1 then 4 - hips * 0.7 else -10 - hips * 0.18 * bone
		local swings = (if bone == 1 then turn * 14 else side[bone - 1])
			+ (
				if isRunning
					then 7 * math.sin(TAU * state.Phase - bone * 0.9)
					else 11 * math.sin(clock * 2.1 - bone * 0.8)
			)
		local quick = 190 - 40 * bone
		for _ = 1, steps do
			bendSpeed[bone] += (quick * (lifts - bend[bone]) - 12 * bendSpeed[bone]) * h
			bend[bone] = math.clamp(bend[bone] + bendSpeed[bone] * h, -40, 34)
			sideSpeed[bone] += (quick * (swings - side[bone]) - 11 * sideSpeed[bone]) * h
			side[bone] = math.clamp(side[bone] + sideSpeed[bone] * h, -30, 30)
		end
		set(rig, `GhostTail.{bone}`, degrees(bend[bone], side[bone] * 0.6, 0))
	end

	-- The rider: in the seat, a little behind it in every rise and fall, over its neck.
	local ride = state.Seat
	local carried = FOX_AT * fox * FOX_AT:Inverse()
	local lean = body[LEAN] - 3 * math.clamp(state.LateSpeed * 0.02, -2, 2)
	state.Lift += (math.clamp(state.RiderUp - up, 0, 2) - state.Lift) * (1 - math.exp(-dt * 20))
	local lift = Tune.LIFT + state.Lift
	local trunk = carried
		* CFrame.new(0, lift * PIXEL, 0)
		* HIP_AT
		* degrees(-lean, -7 * turn, -5 * turn)
		* HIP_AT:Inverse()
	local torso = FLOOR * trunk * FLOOR:Inverse()
	-- It comes up from under them: over the seat a hair before they are in it.
	local hop = math.sin(math.pi * ride) * (if mode == "Come" then 0.3 else 0.12)
	local wanted = JOINTS[1][1]:Inverse() * torso * JOINTS[1][2]
	transforms[1] = transforms[1]:Lerp(wanted, ride) + Vector3.new(0, 0, hop)
	local ahead = Tune.AHEAD + lean - 8 + 3 * math.clamp(state.LateSpeed * 0.02, -2, 2)
	local level = lean - pitch
	local owns = {
		degrees(level * 0.8, 0, 0),
		degrees(74 + lean * 0.4, 0, 12),
		degrees(68 + lean * 0.4, 0, -18),
		degrees(ahead, 0, Tune.SPLAY),
		degrees(ahead, 0, -Tune.SPLAY),
	}
	for limb = 2, 6 do
		local turns = TURNS[limb - 1]
		local place = turns[1] * owns[limb - 1] * turns[1]:Inverse() * turns[2]
		local pose = JOINTS[limb][1]:Inverse() * place * JOINTS[limb][2]
		-- The head keeps its own look on top of what the seat asks of it.
		if limb == 2 then pose = pose * transforms[2] end
		transforms[limb] = transforms[limb]:Lerp(pose, ride)
	end
	return transforms, root
end

function Motion.Step(state, now)
	-- What the nine tails keep clear of: its rump.
	local rump = now.Root * FLOOR * FOX_AT * state.FoxOwn * CFrame.new(0, -0.25, 1.35)
	now.Limbs.FoxRump = if state.Seen > 0.5 then rump else nil
	local clear = if state.Seen >= 0.95 then 0 else math.round((1 - state.Seen) * 4) / 4
	local hasTails = state.Stage.With.NineTails == true
	if clear ~= state.Fade or hasTails ~= state.HasTails or state.IsNew ~= false then
		state.Fade, state.IsNew, state.HasTails = clear, false, hasTails
		for name, part in state.Rig.Parts do
			part.Transparency = if name == "GhostTail" and state.Stage.With.NineTails then 1 else clear
		end
	end
end

-- (A Top face's picture has its top row at the Part's +Z: turned round, the toes point the way the fox goes.)
local function stamp(state, at: CFrame, clock: number)
	local mark = state.Prints[state.NextPrint]
	if not mark then return end
	mark.Part.CFrame =
		Rig.Real(state.Rig, at * CFrame.new(0, 0.005 + 0.0015 * state.NextPrint, 0) * CFrame.Angles(0, math.pi, 0))
	mark.At, mark.Step = clock, 0
	fxBudget.Emit(mark.Lick, 3)
	state.NextPrint = state.NextPrint % #state.Prints + 1
end

function Motion.After(state, now)
	local clock, root, shared = now.Clock, now.Root, state.Stage.Shared
	local flat = CFrame.new(root.Position) * state.HeartTurn
	local spent, mode = clock - state.Since, state.Mode

	-- The fire on its way: down out of the tips as it comes, back up into them as it goes.
	local heart = (flat * CFrame.new(0, -1.7, 0.4)).Position
	for index, drop in state.Drops do
		local tip = shared.Tips and shared.Tips[index]
		if not tip then
			local a = index / 9 * TAU
			tip = (flat * CFrame.new(2.6 * math.cos(a), if mode == "Go" then 1.5 else -2.8, 2.6 * math.sin(a))).Position
		end
		local late = 0.006 * ((index * 5) % 9)
		local long = if mode == "Go" then Tune.BACK - 0.06 else Tune.POUR - 0.04
		local k = (spent - late) / long
		local isOn = (mode == "Come" or mode == "Go") and k > 0 and k < 1
		if isOn then
			local share = if mode == "Go" then 1 - (1 - k) ^ 2 else k * k
			local from, to = if mode == "Go" then heart else tip, if mode == "Go" then tip else heart
			-- Out and round, not straight.
			local bow = flat:VectorToWorldSpace(Vector3.new(math.sign(index - 5) * 0.9, 0.5, 1)) * math.sin(math.pi * k)
			drop.CFrame = Rig.Real(state.Rig, CFrame.new(from:Lerp(to, share) + bow))
		end
		local rate = if isOn then 75 else 0
		if drop.Pour.Rate ~= rate then drop.Pour.Rate = rate end
	end

	-- Each paw as it comes down.
	local isGalloping = mode == "Ridden" and not now.InAir and state.Shares[2] > 0.5
	for paw = 1, 4 do
		local share = state.Shares_[paw]
		local isDown = share < state.Bear and isGalloping
		local at = state.Paws[paw]
		local aside = (if paw <= 2 then FORE_ASIDE else HIND_ASIDE) * (if paw % 2 == 1 then -1 else 1)
		local spot = flat * CFrame.new((aside + state.OffAside[paw]) * PIXEL, -3, -at[1] * PIXEL)
		local part = state.PawParts[paw]
		if part and isDown and not state.Fell[paw] then
			part.CFrame = Rig.Real(state.Rig, spot * CFrame.new(0, 0.1, 0))
			fxBudget.Emit(part.Plant, if paw <= 2 then 4 else 6)
			-- (Two down within a moment are one step, the first's; and a landing has its own.)
			local pair = if paw <= 2 then 1 else 2
			if clock - state.PairAt[pair] > 0.15 and clock - state.PoundAt > 0.2 then
				state.Stage.Beat(if pair == 1 then "Fore" else "Hind", clock)
			end
			state.PairAt[pair] = clock
		end
		-- The hind paws alone leave prints. The fore ones had theirs, and lying some four studs behind the hind feet as those came down
		-- they were read as the hind feet's own, there before them (the user, twice: "the decals spawned much before"). It lights
		-- under the paw as it bears, never as it lands, and is still white as the paw leaves it.
		if paw > 2 then
			if isDown then
				state.Spots[paw] = spot * CFrame.new(0, 0, -SOLE_AHEAD * PIXEL)
				if not state.Printed[paw] and share > state.Bear * PRINT_AT then
					state.Printed[paw] = true
					stamp(state, state.Spots[paw], clock)
				end
			else
				-- (Off the floor before its time: a jump.)
				if state.Fell[paw] and not state.Printed[paw] and now.InAir then
					stamp(state, state.Spots[paw], clock)
				end
				state.Printed[paw] = false
			end
		end
		state.Fell[paw] = isDown
		if part then
			local ploughs = mode == "Ridden" and clock < state.SkidUntil - 0.08
			local rate = if ploughs then (if paw <= 2 then 46 else 24) else 0
			if ploughs then
				part.CFrame = Rig.Real(state.Rig, spot * CFrame.new(0, 0.15, -0.3) * CFrame.Angles(math.rad(-40), 0, 0))
			end
			if part.Skid.Rate ~= rate then part.Skid.Rate = rate end
		end
	end
	local raking = state.IsRaking
	if raking then
		state.IsRaking = nil
		local part = state.PawParts[raking]
		if part then
			local isHind = raking > 2
			local aside = (if isHind then HIND_ASIDE else FORE_ASIDE) * (if raking % 2 == 1 then -1 else 1)
			part.CFrame = Rig.Real(
				state.Rig,
				flat
					* CFrame.new(aside * PIXEL, -2.85, -state.Paws[raking][1] * PIXEL)
					* CFrame.Angles(math.rad(if isHind then 48 else 35), 0, 0)
			)
			fxBudget.Emit(part.Skid, if isHind then 10 else 7)
		end
		state.Stage.Beat("Rake", clock)
	end
	for _, mark in state.Prints do
		local age, step = clock - mark.At, 1
		while PRINT_LIFE[step] and age > PRINT_LIFE[step][1] do
			step += 1
		end
		if step == mark.Step then continue end
		mark.Step = step
		local told = PRINT_LIFE[step]
		mark.Char.Transparency = if told then told[4] else 1
		local picture = if told then told[2] else 0
		mark.Ember.Transparency = if picture > 0 then 0 else 1
		if picture > 0 then
			mark.Ember.OffsetStudsU = (picture - 1) * mark.Part.Size.X
			mark.Ember.Color3 = Color3.new(told[3], told[3], told[3])
		end
	end
	if state.Heart then
		if state.Seen > 0.5 then
			state.Heart.CFrame = Rig.Real(state.Rig, root * FLOOR * FOX_AT * state.FoxOwn * CFrame.new(0, 0.5, 0.2))
		end
		local rate = if mode ~= "Ridden" then 0 elseif state.Shaking > 0.3 then 46 elseif state.WasRunning then 11 else 4
		if state.Heart.Shed.Rate ~= rate then state.Heart.Shed.Rate = rate end
	end
end

return Motion
