-- The flight of the Dragon's own wings (the Dragon Flight movement: PlanCosmetics.md section 8): the body lies forward into it,
-- near level at speed, its head up and its legs trailing, one wing low in a turn; it goes by a few big slow strokes and a
-- short glide after them, swoops up on a jump, rides down, flares over the floor and hangs upright and low where it stops. Not
-- the Gargoyle's (BodyPoseController/Glide, winged), which stands upright on one steady beat. Read off the root's motion
-- alone, so every client has it for every body, and drawn only. The body is laid out as a seat's is (SeatPose, for
-- BodyPoseController), the worn wings read the stroke from dragonWorn.FlyOf. Who flies is the DragonMoves movement's word.
local Workspace = game:GetService("Workspace")
local bodyFit = require(script.Parent.bodyFit)
local dragonMoveFx = require(script.Parent.dragonMoveFx)
local dragonWorn = require(script.Parent.dragonWorn)
local hiddenBodies = require(script.Parent.hiddenBodies)
local springStep = require(script.Parent.springStep)

local dragonFlight = {}

local TAU = math.pi * 2
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 20

-- Distances are at an avatar's own size, angles radians, rates a second.
local Tune = table.freeze({
	STAND = 3,
	-- How far the flight is in eases toward its goal at this rate.
	SHARE_RATE = 7,
	FULL_SPEED = 22,
	VELOCITY_RATE = 16,
	-- How far it lies forward: hanging still, at full speed with empty hands and with something in them (its arms aim it), going
	-- backward. It takes it on a spring of its own.
	HANG = 0.1,
	LIE = 1.13,
	LIE_HOLDING = 0.84,
	BACK = -0.24,
	TILT_FREQUENCY = 7.5,
	TILT_DAMPING = 0.72,
	-- A swoop: its front up with the climb (a stud a second) and down with the fall, each at most.
	CLIMB = 0.019,
	CLIMB_MOST = 0.72,
	DIVE = 0.006,
	DIVE_MOST = 0.24,
	-- Rolled into a turn of its way (radians, a radian a second of it at full speed), and into a drift.
	BANK = 0.17,
	BANK_MOST = 0.68,
	DRIFT = 0.4,
	ROLL_FREQUENCY = 7,
	ROLL_DAMPING = 0.7,
	COURSE_RATE = 9,
	-- The torso's middle over where it stands: hanging, and lying at speed. A downstroke hauls it up HEAVE and a glide lets it
	-- sink SINK.
	HANG_LIFT = 0.95,
	LIE_LIFT = 0.8,
	HEAVE = 0.24,
	SINK = 0.16,
	BOB = 0.1,
	BOB_RATE = 0.45,
	LIFT_FREQUENCY = 8.5,
	LIFT_DAMPING = 0.62,
	LAG_MOST = 1.1,
	LAND_DIP = 0.1,
	LAND_DIP_MOST = 5,
	JUMP_DIP = 2.6,
	-- The strokes. Beats a second hanging, going and climbing; how big each is (1 the wings' own).
	HANG_RATE = 0.95,
	GO_RATE = 1.42,
	CLIMB_BEAT = 2.1,
	RATE_EASE = 5,
	HANG_SIZE = 0.8,
	GO_SIZE = 1.05,
	JUMP_SIZE = 1.3,
	SIZE_EASE = 5,
	-- Going, it glides after a few strokes: this many of them, least and most, for this long (seconds).
	STROKES_LEAST = 2,
	STROKES_MOST = 3,
	GLIDE_LEAST = 0.55,
	GLIDE_MOST = 1,
	-- A stroke hands over to the glide past its foot as the wings come level (a share of a beat), and the next begins there.
	LEVEL = 0.7,
	AGAIN = 0.86,
	GLIDE_IN = 6.5,
	GLIDE_OUT = 9,
	-- The foot of a stroke, and where its sound is told.
	FOOT = 0.42,
	TOLD = 0.12,
	-- A flare: over a landing and a stop, let go of over this long.
	FLARE_SECONDS = 0.5,
	FLARE_LEAN = 0.34,
	STOP_FROM = 13,
	STOP_TO = 6,
	STOP_WINDOW = 0.3,
	-- Only a run this long is braked from: a body pushed at a wall starts and stops many times a second.
	STOP_AFTER = 0.5,
	-- (dragonRide's: a stair is not the air.)
	JUMP = 26,
	AIR_GRACE = 0.16,
	RISE = 6,
	LAND_FROM = 12,
	-- The legs, in the world's terms: how far each trails the body's own lie, streaming and kicking a little at speed.
	LEG_HANG = { 0.2, 0.06 },
	LEG_TRAIL = 0.98,
	LEG_FREQUENCY = { 6.2, 5.6 },
	LEG_DAMPING = 0.42,
	LEG_WAVE = 0.075,
	LEG_WAVE_RATE = 0.85,
	LEG_KICK = 1.3,
	LEG_LEAST = -0.75,
	LEG_MOST = 0.6,
	LEG_APART = 0.05,
	LEG_ROLL = 0.35,
	-- Empty arms, off the body (+ back, + out): hanging, streaming, and gliding.
	ARM_HANG = -0.2,
	ARM_TRAIL = 0.28,
	ARM_OUT_HANG = 0.24,
	ARM_OUT_TRAIL = 0.2,
	ARM_OUT_GLIDE = 0.3,
	ARM_FREQUENCY = 7,
	ARM_DAMPING = 0.5,
	HEAD_LEVEL = 0.84,
	HEAD_TURN = 0.09,
	HEAD_TURN_MOST = 0.42,
	HANDS_RATE = 8,
	TELEPORT = 12,
	FAR = 80,
	-- Embers let go of the wings' tips, a second, stroking and gliding; only this near the camera.
	EMBERS = 13,
	EMBERS_GLIDING = 5,
	EMBERS_NEAR = 70,
	GUST_REACH = 5,
	SHOW_SECONDS = 3.2,
	LET_GO = 0.2,
})

export type TCue = "Stroke" | "Surge" | "Land" | "Brake" | "Glide"

type TSpring = { At: number, Speed: number }

export type TSeatPose = {
	Frame: CFrame,
	Chest: number,
	Nod: number,
	Look: number,
	Kicks: { number },
	Hands: number,
	RightHand: Vector3,
	LeftHand: Vector3,
	HandUp: Vector3,
	Legs: { CFrame }?,
	Arms: { CFrame }?,
	Ride: string?,
}

type TFlight = {
	Character: Model,
	Root: BasePart,
	Humanoid: Humanoid?,
	Want: number,
	Share: number,
	SteppedAt: number,
	IsSkipped: boolean,
	Clock: number,
	Seed: number,
	LastAt: Vector3?,
	Velocity: Vector3,
	Course: number,
	Tilt: TSpring,
	Roll: TSpring,
	Lift: TSpring,
	Legs: { TSpring },
	Arms: { TSpring },
	Outs: { TSpring },
	Hands: number,
	-- The beat: where in it, how fast and how big, the strokes left before a glide and how long that has been.
	Fly: dragonWorn.TFly,
	Rate: number,
	Strokes: number,
	GlideFor: number,
	GlideLasts: number,
	IsGliding: boolean,
	WasTold: boolean,
	WasAir: boolean,
	HasJumped: boolean,
	Fall: number,
	FastAt: number,
	FastFor: number,
	OffFor: number,
	HasFlared: boolean,
	FlareAt: number,
	Owed: number,
	IsStaged: boolean,
	ShowUntil: number,
	Pose: TSeatPose,
}

local flights: { [Model]: TFlight } = {}
local timeScale = 1
local random = Random.new()

dragonFlight.OnSeat = nil :: ((character: Model, isSeated: boolean) -> ())?
-- Each of its sounds, on its `root`: how hard (0 to 1).
dragonFlight.OnCue = nil :: ((root: BasePart, name: TCue, strength: number) -> ())?

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function spring(of: TSpring, to: number, frequency: number, damping: number, dt: number)
	of.At, of.Speed = springStep(of.At, of.Speed, to, frequency, damping, dt)
end

local function new(): TSpring
	return { At = 0, Speed = 0 }
end

local function newFlight(character: Model, root: BasePart, isStaged: boolean): TFlight
	return {
		Character = character,
		Root = root,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		Want = 1,
		Share = if isStaged then 1 else 0,
		SteppedAt = os.clock() - 1 / 60,
		IsSkipped = false,
		Clock = random:NextNumber(0, 50),
		Seed = random:NextNumber(0, 100),
		LastAt = nil,
		Velocity = Vector3.zero,
		Course = 0,
		Tilt = new(),
		Roll = new(),
		Lift = new(),
		Legs = { new(), new() },
		Arms = { new(), new() },
		Outs = { new(), new() },
		Hands = 1,
		Fly = {
			Phase = random:NextNumber(),
			Size = 1,
			Share = 0,
			Lie = 0,
			Glide = 0,
			Flare = 0,
			Bank = 0,
			Tilt = 0,
			Frame = CFrame.identity,
			Tips = {},
		},
		Rate = Tune.HANG_RATE,
		Strokes = 2,
		GlideFor = 0,
		GlideLasts = 0,
		IsGliding = false,
		WasTold = false,
		WasAir = false,
		HasJumped = false,
		Fall = 0,
		FastAt = -math.huge,
		FastFor = 0,
		OffFor = 0,
		HasFlared = true,
		FlareAt = -math.huge,
		Owed = 0,
		IsStaged = isStaged,
		ShowUntil = if isStaged then os.clock() + Tune.SHOW_SECONDS else 0,
		Pose = {
			Frame = CFrame.identity,
			Chest = 0,
			Nod = 0,
			Look = 0,
			Kicks = { 0, 0 },
			Hands = 1,
			RightHand = root.Position,
			LeftHand = root.Position,
			HandUp = UP,
			Legs = { CFrame.identity, CFrame.identity },
			Arms = { CFrame.identity, CFrame.identity },
		},
	}
end

local function tell(flight: TFlight, name: TCue, strength: number)
	if flight.IsStaged or hiddenBodies.Is(flight.Character) then return end
	local onCue = dragonFlight.OnCue
	if onCue then onCue(flight.Root, name, strength) end
end

-- The air of a stroke, on the floor under a body `height` studs over where it stands.
local function gust(flight: TFlight, strength: number, scale: number, height: number)
	if flight.IsStaged or hiddenBodies.Is(flight.Character) then return end
	local thin = 1 - math.clamp(height / Tune.GUST_REACH, 0, 1)
	local at = flight.Root.Position - UP * (Tune.STAND * scale + height)
	dragonMoveFx.Gust(at, strength * thin, scale)
end

-- The strokes: a clock of their own, by how it goes. Returns how hard a downstroke hauls this frame.
local function beat(flight: TFlight, dt: number, going: number, rise: number, isAir: boolean, scale: number): number
	local fly = flight.Fly
	local isClimbing = isAir and rise > Tune.RISE
	local isFalling = isAir and rise < -Tune.RISE
	local rate = if isClimbing then Tune.CLIMB_BEAT else Tune.HANG_RATE + (Tune.GO_RATE - Tune.HANG_RATE) * going
	local size = if isClimbing then Tune.JUMP_SIZE else Tune.HANG_SIZE + (Tune.GO_SIZE - Tune.HANG_SIZE) * going
	local t = flight.Clock + flight.Seed
	rate *= 1 + 0.05 * math.sin(t * 1.7) + 0.03 * math.sin(t * 0.61)
	size *= 1 + 0.07 * math.sin(t * 1.1 + 2)
	flight.Rate += (rate - flight.Rate) * (1 - math.exp(-Tune.RATE_EASE * dt))
	fly.Size += (size - fly.Size) * (1 - math.exp(-Tune.SIZE_EASE * dt))

	if flight.IsGliding then
		flight.GlideFor += dt
		-- It strokes again when it has glided long enough, slows, or is thrown up.
		local isOver = if isFalling then false else flight.GlideFor > flight.GlideLasts or going < 0.45 or isClimbing
		if isOver then
			flight.IsGliding = false
			flight.Strokes = random:NextInteger(Tune.STROKES_LEAST, Tune.STROKES_MOST)
			fly.Phase = math.floor(fly.Phase) + Tune.AGAIN
			flight.WasTold = false
		end
	else
		local before = fly.Phase
		fly.Phase += flight.Rate * dt
		local isPast = before % 1 < Tune.LEVEL and (fly.Phase % 1 >= Tune.LEVEL or fly.Phase % 1 < before % 1)
		if isPast then
			flight.Strokes -= 1
			if (flight.Strokes <= 0 and going > 0.6) or isFalling then
				flight.IsGliding = true
				flight.GlideFor = 0
				flight.GlideLasts = random:NextNumber(Tune.GLIDE_LEAST, Tune.GLIDE_MOST)
				tell(flight, "Glide", going)
			end
		end
		if fly.Phase % 1 < before % 1 then flight.WasTold = false end
		if not flight.WasTold and fly.Phase % 1 >= Tune.TOLD and fly.Phase % 1 < Tune.FOOT then
			flight.WasTold = true
			tell(flight, if flight.HasJumped and isAir then "Surge" else "Stroke", math.clamp(fly.Size, 0, 1.3) / 1.3)
		end
		if before % 1 < Tune.FOOT and fly.Phase % 1 >= Tune.FOOT then
			gust(flight, (1 - 0.45 * going) * fly.Size, scale, math.max(flight.Lift.At, 0))
		end
	end
	local goal = if flight.IsGliding or isFalling then 1 else 0
	fly.Glide += (goal - fly.Glide) * (1 - math.exp(-(if goal > 0 then Tune.GLIDE_IN else Tune.GLIDE_OUT) * dt))
	local u = fly.Phase % 1
	return if u < 0.6 then math.sin(u / 0.6 * math.pi) * fly.Size * (1 - fly.Glide) else 0
end

-- The embers a stroke shakes off the tips, thrown where the wings drew them last.
local function embers(flight: TFlight, dt: number, going: number, away: number)
	local fly = flight.Fly
	if away > Tune.EMBERS_NEAR or #fly.Tips < 2 or flight.IsStaged or hiddenBodies.Is(flight.Character) then return end
	local down = if fly.Phase % 1 < 0.5 then 1 else 0.25
	local rate = (Tune.EMBERS * down * (1 - fly.Glide) + Tune.EMBERS_GLIDING * fly.Glide) * (0.35 + 0.65 * going)
	flight.Owed += rate * dt * flight.Share
	while flight.Owed >= 1 do
		flight.Owed -= 1
		dragonMoveFx.Ember(fly.Tips[random:NextInteger(1, 2)])
	end
end

local function limb(at: Vector3, turn: CFrame): CFrame
	return CFrame.new(at) * turn * CFrame.new(-at)
end

local function drop(flight: TFlight)
	flights[flight.Character] = nil
	dragonWorn.Fly(flight.Character, nil)
	local onSeat = dragonFlight.OnSeat
	if onSeat then onSeat(flight.Character, false) end
end

-- What `character`'s body is drawn with in flight this frame (BodyPoseController's seats), nil for one that does not fly.
function dragonFlight.SeatPose(character: Model, legTurn: number, isHolding: boolean?): TSeatPose?
	local flight = flights[character]
	if not flight then return nil end
	local root, pose, fly = flight.Root, flight.Pose, flight.Fly
	local away = (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude
	flight.IsSkipped = not flight.IsSkipped and not flight.IsStaged and away > Tune.FAR
	if flight.IsSkipped then return pose end
	local now = os.clock()
	local dt = math.min(now - flight.SteppedAt, MAX_DT) * timeScale
	flight.SteppedAt = now
	if dt <= 0 then return pose end

	flight.Share += (flight.Want - flight.Share) * (1 - math.exp(-Tune.SHARE_RATE * dt))
	if flight.Want == 0 and flight.Share < 0.015 then
		drop(flight)
		return nil
	end
	flight.Clock += dt
	local scale = bodyFit.Of(root)
	local frame = root.CFrame
	local velocity, isAir = root.AssemblyLinearVelocity / scale, false
	if flight.IsStaged then
		-- One its stage walks somewhere goes as it is carried.
		local moved = if flight.LastAt then (root.Position - flight.LastAt) * FLAT else Vector3.zero
		if moved.Magnitude > 0.01 and moved.Magnitude < Tune.TELEPORT then
			velocity = moved / (dt * scale)
		else
			velocity = if now < flight.ShowUntil then frame.LookVector * Tune.FULL_SPEED else Vector3.zero
		end
	else
		local humanoid = flight.Humanoid
		if humanoid then
			local state = humanoid:GetState()
			local isOff = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
			flight.OffFor = if isOff then flight.OffFor + dt else 0
			isAir = isOff and (flight.WasAir or velocity.Y > Tune.JUMP or flight.OffFor > Tune.AIR_GRACE)
		end
	end
	local rise = velocity.Y
	local lastFlat = flight.Velocity
	local flat = lastFlat + (velocity * FLAT - lastFlat) * (1 - math.exp(-Tune.VELOCITY_RATE * dt))
	flight.Velocity = flat
	local speed = flat.Magnitude
	local going = math.clamp(speed / Tune.FULL_SPEED, 0, 1)
	-- How fast its way turns (+ to its left), which is what it banks into.
	local course = 0
	if speed > 5 and lastFlat.Magnitude > 5 then
		course = math.clamp((lastFlat.Z * flat.X - lastFlat.X * flat.Z) / (speed * lastFlat.Magnitude) / dt, -9, 9)
	end
	flight.Course += (course - flight.Course) * (1 - math.exp(-Tune.COURSE_RATE * dt))
	local way = frame:VectorToObjectSpace(flat) / Tune.FULL_SPEED
	local ahead, aside = math.clamp(-way.Z, -1, 1), math.clamp(way.X, -1, 1)

	-- Off the floor and down again, and a stop.
	local lift = flight.Lift
	if isAir and not flight.WasAir then
		flight.Fall = 0
		if rise > 25 then
			flight.HasJumped = true
			lift.Speed -= Tune.JUMP_DIP
			fly.Phase, flight.IsGliding, flight.WasTold = math.floor(fly.Phase) + 0.97, false, false
			for _, leg in flight.Legs do
				leg.Speed += Tune.LEG_KICK * 1.6
			end
			gust(flight, 1.2, scale, 0)
		end
	elseif not isAir and flight.WasAir then
		flight.HasJumped = false
		if flight.Fall > Tune.LAND_FROM then
			flight.FlareAt = now
			lift.Speed -= math.min(flight.Fall * Tune.LAND_DIP, Tune.LAND_DIP_MOST)
			fly.Phase, flight.IsGliding, flight.WasTold = math.floor(fly.Phase) + 0.05, false, true
			local hard = math.clamp(flight.Fall / 60, 0.3, 1)
			tell(flight, "Land", hard)
			gust(flight, 0.7 + 0.6 * hard, scale, 0)
		end
	end
	flight.WasAir = isAir
	flight.Fall = math.max(flight.Fall, -rise)
	if speed > Tune.STOP_FROM then
		flight.FastAt, flight.HasFlared = now, false
		flight.FastFor += dt
	elseif speed < Tune.STOP_TO and not flight.HasFlared and not isAir then
		flight.HasFlared = true
		local wasRun = flight.FastFor > Tune.STOP_AFTER
		flight.FastFor = 0
		if wasRun and now - flight.FastAt < Tune.STOP_WINDOW then
			flight.FlareAt = now
			fly.Phase, flight.IsGliding, flight.WasTold = math.floor(fly.Phase) + 0.05, false, true
			tell(flight, "Brake", 1)
			gust(flight, 0.8, scale, 0)
			for _, leg in flight.Legs do
				leg.Speed -= Tune.LEG_KICK * 2
			end
		end
	end
	local flare = 1 - smooth((now - flight.FlareAt) / Tune.FLARE_SECONDS)
	fly.Flare = flare
	local haul = beat(flight, dt, going, rise, isAir, scale)

	-- How it lies.
	flight.Hands += ((if isHolding then 0 else 1) - flight.Hands) * (1 - math.exp(-Tune.HANDS_RATE * dt))
	local hands = flight.Hands
	local full = Tune.LIE_HOLDING + (Tune.LIE - Tune.LIE_HOLDING) * hands
	local lying = smooth(math.max(ahead, 0) * 1.12)
	local tilt = Tune.HANG + (full - Tune.HANG) * lying + Tune.BACK * math.max(-ahead, 0)
	if isAir then
		tilt += if rise > 0
			then -math.min(rise * Tune.CLIMB, Tune.CLIMB_MOST)
			else math.min(-rise * Tune.DIVE, Tune.DIVE_MOST)
	end
	tilt -= flare * Tune.FLARE_LEAN * (1 - 0.35 * going)
	tilt -= haul * 0.06
	spring(flight.Tilt, tilt, Tune.TILT_FREQUENCY, Tune.TILT_DAMPING, dt)
	local t = flight.Clock + flight.Seed
	local roll = math.clamp(-flight.Course * Tune.BANK * going, -Tune.BANK_MOST, Tune.BANK_MOST)
		+ aside * Tune.DRIFT
		+ 0.03 * math.sin(t * 1.3)
	spring(flight.Roll, roll, Tune.ROLL_FREQUENCY, Tune.ROLL_DAMPING, dt)
	local lie = smooth((flight.Tilt.At - 0.25) / 0.55)
	fly.Lie = lie
	fly.Bank = flight.Roll.At
	fly.Tilt = flight.Tilt.At
	fly.Share = flight.Share

	-- Where it hangs: a stair is floated up and a ledge floated down, near the floor.
	local at = root.Position
	local last = flight.LastAt
	flight.LastAt = at
	if last and not isAir and (at - last).Magnitude < Tune.TELEPORT then
		lift.At -= (at.Y - last.Y) / scale
	end
	local rest = Tune.HANG_LIFT + (Tune.LIE_LIFT - Tune.HANG_LIFT) * lie
	rest += haul * Tune.HEAVE - fly.Glide * Tune.SINK + Tune.BOB * math.sin(t * TAU * Tune.BOB_RATE) * (1 - 0.6 * going)
	spring(lift, rest, Tune.LIFT_FREQUENCY, Tune.LIFT_DAMPING, dt)
	lift.At = math.clamp(lift.At, rest - Tune.LAG_MOST, rest + Tune.LAG_MOST)

	local share = flight.Share
	pose.Frame = CFrame.new(0, lift.At * share * scale, 0)
		* CFrame.Angles(0, 0, -flight.Roll.At * share)
		* CFrame.Angles(-flight.Tilt.At * share, 0, 0)
	fly.Frame = pose.Frame
	pose.Nod = flight.Tilt.At * Tune.HEAD_LEVEL * share
	pose.Look = math.clamp(flight.Course * Tune.HEAD_TURN, -Tune.HEAD_TURN_MOST, Tune.HEAD_TURN_MOST) * hands * share

	-- The legs hang in the world's terms and stream behind; under a gun's aim they go with the body, not with the walk.
	local legs = pose.Legs :: { CFrame }
	for index, leg in flight.Legs do
		local side = if index == 1 then 1 else -1
		local want = Tune.LEG_HANG[index]
			+ math.max(flight.Tilt.At, 0) * Tune.LEG_TRAIL
			+ Tune.LEG_WAVE * going * math.sin(t * TAU * Tune.LEG_WAVE_RATE + index * 2.4)
			+ haul * 0.12
		spring(leg, want, Tune.LEG_FREQUENCY[index], Tune.LEG_DAMPING, dt)
		local off = math.clamp(leg.At - flight.Tilt.At, Tune.LEG_LEAST, Tune.LEG_MOST)
		local hip = Vector3.new(side, -1, 0) * scale
		local turn = CFrame.Angles(
			0,
			0,
			Tune.LEG_APART * side - math.clamp(flight.Roll.At, -1, 1) * Tune.LEG_ROLL * (1 - lie)
		) * CFrame.Angles(-off, 0, 0)
		legs[index] = CFrame.Angles(0, -legTurn * 0.85 * share, 0) * CFrame.identity:Lerp(limb(hip, turn), share)
	end
	local arms = pose.Arms :: { CFrame }
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		local back = Tune.ARM_HANG + (Tune.ARM_TRAIL - Tune.ARM_HANG) * lie - 0.35 * flare
		local out = Tune.ARM_OUT_HANG
			+ (Tune.ARM_OUT_TRAIL - Tune.ARM_OUT_HANG) * lie
			+ Tune.ARM_OUT_GLIDE * fly.Glide * lie
		out += 0.3 * flare + math.max(0, flight.Roll.At * side) * 0.5
		spring(flight.Arms[index], back + haul * 0.1, Tune.ARM_FREQUENCY, Tune.ARM_DAMPING, dt)
		spring(flight.Outs[index], out, Tune.ARM_FREQUENCY * 0.9, Tune.ARM_DAMPING, dt)
		local shoulder = Vector3.new(side, 0.5, 0) * scale
		arms[index] = CFrame.new(shoulder)
			* CFrame.Angles(0, 0, math.max(flight.Outs[index].At, 0.04) * side)
			* CFrame.Angles(-flight.Arms[index].At, 0, 0)
			* CFrame.new(Vector3.new(0.5 * side, -0.5, 0) * scale)
	end
	pose.Hands = hands * share
	embers(flight, dt, going, away)
	return pose
end

local function put(character: Model, isStaged: boolean): TFlight?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local made = newFlight(character, root, isStaged)
	flights[character] = made
	dragonWorn.Fly(character, made.Fly)
	local onSeat = dragonFlight.OnSeat
	if onSeat then onSeat(character, true) end
	return made
end

-- `character` flies on its wings, eased into it.
function dragonFlight.Wear(character: Model)
	local flight = flights[character]
	if flight then
		flight.Want = 1
		return
	end
	put(character, false)
end

-- It stands again: eased, or at once (it went down).
function dragonFlight.Unwear(character: Model, isAtOnce: boolean?)
	local flight = flights[character]
	if not flight then return end
	if isAtOnce or flight.IsStaged then
		drop(flight)
	else
		flight.Want = 0
	end
end

-- `character`, a copy of an avatar on a stage: it flies on the spot a moment, then hangs there.
function dragonFlight.Stage(character: Model)
	if flights[character] then return end
	local made = put(character, true)
	if not made then return end
	character.Destroying:Once(function()
		if flights[character] == made then drop(made) end
	end)
end

-- How high a flight at rest holds `character`'s feet over the floor at the least (studs).
function dragonFlight.HoverOf(character: Model): number
	local flight = flights[character]
	return if flight then (Tune.HANG_LIFT - Tune.BOB) * flight.Share * bodyFit.Of(flight.Root) else 0
end

-- Once a frame: the match's time scale.
function dragonFlight.Step(scale: number)
	timeScale = scale
	for character, flight in flights do
		-- On its way out and not asked for (its body is held whole by a clip, or not drawn): gone.
		local isLeft = flight.Want == 0 and os.clock() - flight.SteppedAt > Tune.LET_GO
		if isLeft or (not character.Parent and not flight.IsStaged) then drop(flight) end
	end
end

return dragonFlight
