-- How a pair of guns moves (the Twin Pistols, SMGs and Miniguns): each hand has springs of its own, so one kicks while the other
-- settles, and the chest swings between them. The same hands are laid in the view (first person) and on the body (third person,
-- torso space); what a weapon weighs, how it kicks and what of it moves is its kind's (pairKinds). Pure: it owns no instance and
-- makes no table a frame.
--
-- A hand's own space is a right hand's: x out to its side, y up, z back; turns are pitch (tip up), yaw (tip out), roll (its top
-- out), degrees in the kinds and radians here. The left hand is the right one's mirror. A gun is placed by its palm (-Z ahead, +Y
-- up), its pieces by their baked frame (ahead -X, up +Y, the right gun's outer side -Z).
local recoilSpring = require(script.Parent.recoilSpring)
local stepSwing = require(script.Parent.stepSwing)

local V = Vector3.new
local settle, rad = recoilSpring.Settle, math.rad

local pairMotion = {}

local Tune = table.freeze({
	-- A shot's push is there on its own frame by this share, the rest is the spring's.
	AT_ONCE = 0.55,
	-- Seconds a slide stays open and then takes to run home.
	OPEN = 0.03,
	HOME = 0.045,
	-- Still firing this long after the last shot of either hand.
	FIRING = 0.22,
	-- After a burst: quiet this long, then the kind's flourish.
	QUIET = 0.34,
	AIM_RATE = 24,
	FOCUS_KICK = 0.72,
	-- A run: the hands go by turns (studs in the view, degrees on the body), one stride for this many studs.
	STRIDE = 0.4,
	RUN_SPEED = 16,
	RUN_RATE = 8,
	STRAIN_REST = 2.4,
	-- As the pair comes up, the whirl waits this long.
	RAISE_WHIRL = 0.05,
	-- A whirl: the wrist's cock back (seconds, radians), how it slows, when the hand comes back to it (share), the slap of the grip.
	WHIRL_WIND = 0.08,
	WHIRL_COCK = 0.35,
	WHIRL_OFF = 1.15,
	WHIRL_IN = 0.75,
	WHIRL_BACK = 0.8,
	YIELD_RATE = 26,
	CATCH_MOVE = V(0, -0.9, -1.3),
	CATCH_TURN = 230,
	-- Third person: the shoulder, how far its arm's middle is from it, and how far the arm slides back into it and out.
	SHOULDER = V(1.5, 0.5, 0),
	HALF = 0.5,
	SLIDE_IN = 0.55,
	SLIDE_OUT = 0.35,
})
pairMotion.Tune = Tune

export type THand = {
	Side: number,
	Name: string,
	ShotAt: number,
	Shots: number,
	Move: Vector3,
	MoveSpeed: Vector3,
	Turn: Vector3,
	TurnSpeed: Vector3,
	Roll: number,
	RollSpeed: number,
	-- Where it is asked to point, off straight ahead (yaw + out, pitch + up), and does.
	Want: Vector2,
	Aim: Vector2,
	AimSpeed: Vector2,
	-- 0 to 1: how far back the slide is; whether it still has to knock home.
	Open: number,
	IsOpen: boolean,
	-- The barrels' turn and speed (radians), their heat, and the feed's turn.
	Spin: number,
	SpinSpeed: number,
	Heat: number,
	Feed: number,
	FeedSpeed: number,
	FeedGoal: number,
	-- The gun's turn about the finger (radians), its speed and where it is going.
	Whirl: number,
	WhirlSpeed: number,
	-- When it was thrown, how far round it goes and in how long; how far the hand has let the gun go to its finger (0 to 1).
	WhirlAt: number,
	WhirlGoal: number,
	WhirlSeconds: number,
	Yield: number,
	YieldSpeed: number,
	-- It has been racked or whirled as it came up; a flourish's whirl waits for its turn.
	IsUp: boolean,
	IsWhirlDue: boolean,
	-- The gun in the view and on the body, by its palm; the arm part on the body.
	Palm: CFrame,
	Fist: Vector3,
	Arm: CFrame,
	Pieces: { [string]: { Frame: CFrame, Glow: number? } },
}

local function newHand(side: number, spec: any): THand
	local pieces = {}
	for name in spec.Pieces do
		pieces[name] = { Frame = CFrame.identity }
	end
	return {
		Side = side,
		Name = if side > 0 then "Right" else "Left",
		ShotAt = -math.huge,
		Shots = 0,
		Move = Vector3.zero,
		MoveSpeed = Vector3.zero,
		Turn = Vector3.zero,
		TurnSpeed = Vector3.zero,
		Roll = 0,
		RollSpeed = 0,
		Want = Vector2.zero,
		Aim = Vector2.zero,
		AimSpeed = Vector2.zero,
		Open = 0,
		IsOpen = false,
		Spin = 0,
		SpinSpeed = 0,
		Heat = 0,
		Feed = 0,
		FeedSpeed = 0,
		FeedGoal = 0,
		Whirl = 0,
		WhirlSpeed = 0,
		WhirlAt = math.huge,
		WhirlGoal = 0,
		WhirlSeconds = 1,
		Yield = 0,
		YieldSpeed = 0,
		IsUp = false,
		IsWhirlDue = false,
		Palm = CFrame.identity,
		Fist = Vector3.zero,
		Arm = CFrame.identity,
		Pieces = pieces,
	}
end

function pairMotion.New(spec: any): any
	local right, left = newHand(1, spec), newHand(-1, spec)
	local state = {
		Spec = spec,
		Clock = 0,
		Right = right,
		Left = left,
		Hands = { right, left },
		-- What the holder does, written by whoever steps it: the aim held (0 to 1), the trigger held (a minigun's spin), the look's
		-- pitch (third person; radians) and the body's speed.
		Focus = 0,
		IsHeld = false,
		Look = 0,
		Speed = 0,
		LastShot = -math.huge,
		Burst = 0,
		HasFlourished = true,
		FlourishAt = -math.huge,
		Strain = 0,
		-- The chest's turn (degrees, + to the right), its lean back and how low it sits, with their speeds.
		Chest = Vector3.zero,
		ChestSpeed = Vector3.zero,
		Stride = 0,
		Run = 0,
		Sweep = 0,
		SweepAt = 0,
		-- A boss is under the aim: both streams stay on it.
		IsOnBoss = false,
		Now = { Twist = 0, Chest = 0, Drop = 0, Tilt = 0, Lunge = 0, Stride = 0 },
		View = { Elbow = Vector3.zero, ElbowLeft = Vector3.zero },
	}
	pairMotion.Raise(state)
	return state
end

-- The hand (1 right, -1 left) shot number `count` leaves: the right one first.
function pairMotion.SideOf(count: number): number
	return if count % 2 == 1 then 1 else -1
end

local function handOf(state: any, side: number): THand
	return if side > 0 then state.Right else state.Left
end

-- The pair comes to hand: each from low and outside, the left a moment after the right, whirled about its finger or racked as
-- its kind says.
function pairMotion.Raise(state: any)
	local raise = state.Spec.Raise
	for _, hand in state.Hands do
		hand.Move, hand.MoveSpeed = raise.Move, Vector3.zero
		hand.Turn, hand.TurnSpeed = raise.Turn * rad(1), Vector3.zero
		hand.Whirl, hand.WhirlSpeed, hand.WhirlGoal, hand.WhirlAt = 0, 0, 0, math.huge
		hand.Yield, hand.YieldSpeed = 0, 0
		hand.Open, hand.IsOpen = 0, false
		hand.IsUp = false
	end
	state.RaisedAt = state.Clock
end

-- A kick to the springs of `hand`: `move` studs, `turn` radians, there at once by AT_ONCE.
local function shove(hand: THand, feel: any, move: Vector3, turn: Vector3, roll: number)
	local once = Tune.AT_ONCE
	hand.Move += move * once
	hand.MoveSpeed += move * ((1 - once) * recoilSpring.SpeedFor(feel.PushRate, feel.PushDamping))
	hand.Turn += turn * once * 0.6
	hand.TurnSpeed += turn * ((1 - once * 0.6) * recoilSpring.SpeedFor(feel.TurnRate, feel.TurnDamping))
	hand.Roll += roll * once
	hand.RollSpeed += roll * ((1 - once) * recoilSpring.SpeedFor(feel.TurnRate, feel.TurnDamping))
end

function pairMotion.Shot(state: any, side: number, scale: number)
	local spec = state.Spec
	local feel = spec.Feel
	local hand, other = handOf(state, side), handOf(state, -side)
	local clock = state.Clock
	if clock - state.LastShot > Tune.QUIET then
		state.Burst, state.SweepAt = 0, clock
	end
	state.LastShot = clock
	state.Burst += 1
	state.HasFlourished = false
	hand.ShotAt = clock
	hand.Shots += 1
	hand.Open, hand.IsOpen = 1, true
	-- A whirl is caught where it is: on to the next whole turn, at once.
	hand.WhirlGoal = math.round(hand.Whirl / (2 * math.pi)) * 2 * math.pi
	hand.FeedGoal += rad(spec.FeedStep or 0)
	hand.Heat = math.min(1, hand.Heat + (spec.HeatShot or 0))
	state.Strain = math.min(1, state.Strain + feel.StrainShot * scale)

	local share = scale * (1 - state.Focus * (1 - Tune.FOCUS_KICK))
	local stray = recoilSpring.Stray(hand.Shots + (if side > 0 then 0 else 3))
	local kick = feel.Turn * rad(1)
	shove(
		hand,
		feel,
		feel.Push * share,
		V(kick.X * (1 + 0.18 * stray), kick.Y * (0.6 + 0.4 * stray), 0) * share,
		kick.Z * (0.75 + 0.25 * recoilSpring.Side(hand.Shots)) * share
	)
	-- The other hand comes forward as this one goes back: the chest is between them.
	shove(other, feel, feel.Other * share, V(rad(feel.OtherTurn), 0, 0) * share, 0)
	state.ChestSpeed += V(feel.Chest.X * side, feel.Chest.Y, feel.Chest.Z) * (share * recoilSpring.SpeedFor(
		feel.ChestRate,
		feel.ChestDamping
	))
end

-- A flourish of its kind, now (its own time comes after a long burst).
function pairMotion.Flourish(state: any)
	state.HasFlourished = true
	state.FlourishAt = state.Clock
	if state.Spec.Flourish ~= "Whirl" then return end
	state.Right.IsWhirlDue, state.Left.IsWhirlDue = true, true
end

local function whirl(hand: THand, clock: number, turns: number, seconds: number)
	hand.WhirlAt, hand.WhirlGoal, hand.WhirlSeconds = clock, turns * 2 * math.pi, seconds
end

-- The slide's way home, and the knock as it gets there.
local function stepSlide(hand: THand, feel: any, clock: number)
	if not hand.IsOpen then return end
	local age = clock - hand.ShotAt
	local open = feel.OpenSeconds or Tune.OPEN
	if age <= open then
		hand.Open = 1
		return
	end
	local u = math.min((age - open) / (feel.HomeSeconds or Tune.HOME), 1)
	hand.Open = 1 - u * u
	if u < 1 then return end
	hand.IsOpen = false
	hand.MoveSpeed += V(0, 0, -feel.Knock)
	hand.TurnSpeed += V(rad(-feel.KnockTurn), 0, 0)
end

local function stepSpin(state: any, hand: THand, dt: number, isFiring: boolean)
	local spec = state.Spec
	if not spec.SpinSpeed then return end
	local isOn = state.IsHeld or isFiring
	local rate = if isOn then spec.SpinUp else spec.SpinDown
	hand.SpinSpeed += ((if isOn then spec.SpinSpeed else 0) - hand.SpinSpeed) * (1 - math.exp(-rate * dt))
	hand.Spin = (hand.Spin + hand.SpinSpeed * dt) % (2 * math.pi)
	hand.Heat *= math.exp(-(if isFiring then 0 else spec.Cool) * dt)
	hand.Feed, hand.FeedSpeed = settle(hand.Feed, hand.FeedSpeed, hand.FeedGoal, 70, 0.6, dt)
end

-- The whirl, as it is done by hand: the wrist cocks back, the barrel is dropped ahead and goes round the finger, fast at first and
-- slower each quarter, and the grip slaps back into the palm. Both guns go the same way at the same time.
local function stepWhirl(hand: THand, clock: number, dt: number, isCaught: boolean)
	local isOut = false
	if hand.WhirlAt < math.huge and isCaught then
		-- A shot in the middle of it: on to the nearest whole turn, at once.
		hand.Whirl, hand.WhirlSpeed = settle(hand.Whirl, hand.WhirlSpeed, hand.WhirlGoal, 60, 0.75, dt)
		if math.abs(hand.WhirlGoal - hand.Whirl) < 0.01 then
			hand.Whirl, hand.WhirlSpeed, hand.WhirlAt = 0, 0, math.huge
		end
	elseif hand.WhirlAt < math.huge then
		local age = clock - hand.WhirlAt
		local last = hand.Whirl
		local x = (age - Tune.WHIRL_WIND) / hand.WhirlSeconds
		if x < 0 then
			hand.Whirl = -Tune.WHIRL_COCK * math.sin(math.clamp(age / Tune.WHIRL_WIND, 0, 1) * math.pi / 2)
		elseif x < 1 then
			-- Off at once, a little slower each quarter, and still going round as the palm closes on it: caught, never run down.
			local way = hand.WhirlGoal + Tune.WHIRL_COCK
			local x2, x3 = x * x, x * x * x
			hand.Whirl = -Tune.WHIRL_COCK
				+ way * (3 * x2 - 2 * x3 + Tune.WHIRL_OFF * (x3 - 2 * x2 + x) + Tune.WHIRL_IN * (x3 - x2))
		else
			-- Caught: the whole hand is knocked down and ahead by it.
			hand.Whirl, hand.WhirlSpeed, hand.WhirlAt = 0, 0, math.huge
			hand.MoveSpeed += Tune.CATCH_MOVE
			hand.TurnSpeed += V(-rad(Tune.CATCH_TURN), 0, 0)
			last = 0
		end
		if dt > 0 then hand.WhirlSpeed = (hand.Whirl - last) / dt end
		isOut = x < Tune.WHIRL_BACK
	end
	hand.Yield, hand.YieldSpeed =
		settle(hand.Yield, hand.YieldSpeed, if isOut then 1 else 0, if isCaught then 60 else Tune.YIELD_RATE, 0.85, dt)
end

-- Both hands' springs, one frame.
local function stepHand(state: any, hand: THand, dt: number, isFiring: boolean)
	local spec = state.Spec
	local feel = spec.Feel
	local clock = state.Clock
	local isRight = hand.Side > 0
	stepSlide(hand, feel, clock)
	stepSpin(state, hand, dt, isFiring)

	-- As it comes up, each hand on its own beat: racked (the slide is drawn and let go), or whirled once about its finger.
	local raise = spec.Raise
	local raised = clock - state.RaisedAt
	if not hand.IsUp and raised >= (raise.Rack or Tune.RAISE_WHIRL) + (if isRight then 0 else raise.Late) then
		hand.IsUp = true
		if raise.Rack then
			hand.ShotAt, hand.Open, hand.IsOpen = clock, 1, true
			shove(hand, feel, V(0, 0.02, 0.06), V(rad(5), 0, 0), rad(4))
		elseif raise.Whirl and not isFiring then
			whirl(hand, clock, raise.Whirl, raise.WhirlSeconds)
		end
	end
	-- After a long burst, once the smoke hangs.
	if hand.IsWhirlDue and clock - state.FlourishAt >= (if isRight then 0 else spec.WhirlLate) then
		hand.IsWhirlDue = false
		if not isFiring then whirl(hand, clock, spec.WhirlTurns, spec.WhirlSeconds) end
	end
	stepWhirl(hand, clock, dt, hand.ShotAt >= hand.WhirlAt)

	-- Where it rests: the hold, moved by a flourish of the whole arm (tipped up to smoke, sagging hot).
	local goalMove, goalTurn = Vector3.zero, Vector3.zero
	local since = clock - state.FlourishAt
	local rest = spec.Rest
	if rest and since < rest.Seconds and not isFiring then
		local late = since - (if isRight then 0 else rest.Late)
		if late > 0 and late < rest.Seconds - rest.Late then
			goalMove, goalTurn = rest.Move, rest.Turn * rad(1)
		end
	end
	local isRaising = raised < 0.5
	local isResting = goalMove ~= Vector3.zero
	if not isRaising or isRight or raised >= raise.Late then
		local pushRate = if isRaising then raise.Rate elseif isResting then rest.Rate else feel.PushRate
		local pushDamping = if isRaising then raise.Damping else feel.PushDamping
		hand.Move, hand.MoveSpeed = settle(hand.Move, hand.MoveSpeed, goalMove, pushRate, pushDamping, dt)
		local turnRate = if isRaising then raise.Rate * 0.8 elseif isResting then rest.Rate else feel.TurnRate
		hand.Turn, hand.TurnSpeed = settle(hand.Turn, hand.TurnSpeed, goalTurn, turnRate, feel.TurnDamping, dt)
		hand.Roll, hand.RollSpeed = settle(hand.Roll, hand.RollSpeed, 0, feel.TurnRate, feel.TurnDamping, dt)
	end

	local want = hand.Want
	if spec.Sweep then
		want += Vector2.new(state.Sweep, 0)
	end
	hand.Aim, hand.AimSpeed = settle(hand.Aim, hand.AimSpeed, want, spec.AimRate or Tune.AIM_RATE, 0.85, dt)
end

-- The gun in its hand: turned about the wrist by its kick and about the finger by its whirl. `palm` is the gun's palm with neither.
-- `out`: where the finger carries it while it goes round (out, up, back).
local function turned(state: any, hand: THand, palm: CFrame, scale: number, out: Vector3?): CFrame
	local side = hand.Side
	local wander = state.Strain
	local clock = state.Clock
	local shake = state.Spec.Feel.Tremble * wander
	local jitter = if shake > 0
		then V(
			math.sin(clock * 71 + side) * shake,
			math.sin(clock * 57 + side * 2) * shake * 0.6,
			math.sin(clock * 63) * shake
		)
		else Vector3.zero
	local turn = hand.Turn + jitter * rad(1)
	local gun = palm * CFrame.fromEulerAnglesYXZ(turn.X, -turn.Y * side, -(turn.Z + hand.Roll) * side)
	if not out or (hand.Whirl == 0 and math.abs(hand.Yield) < 1e-3) then return gun end
	local finger = state.Spec.Finger * scale
	return gun
		* CFrame.new(finger + out * V(side, 1, 1) * hand.Yield)
		* CFrame.Angles(-hand.Whirl, 0, 0)
		* CFrame.new(-finger)
end

-- The small circle the hand drives a whirl with, a quarter of a turn ahead of the gun; `size` studs.
local function circle(hand: THand, size: number): Vector3
	return V(0, -math.sin(hand.Whirl + 0.6), -math.cos(hand.Whirl + 0.6)) * (size * hand.Yield)
end

local function breath(state: any, hand: THand): Vector3
	local b = state.Clock * 1.7 + (if hand.Side > 0 then 0 else 1.1)
	return V(math.sin(b * 0.63), math.sin(b), 0)
end

-- First person: the fists and the guns in the view.
local function layView(state: any)
	local spec = state.Spec
	local hold = spec.Hold
	local focus = state.Focus
	local run, stride = state.Run, state.Stride
	local chest = state.Chest
	local strain = state.Strain
	for _, hand in state.Hands do
		local side = hand.Side
		local fist = hold.Hand:Lerp(hold.FocusHand, focus) + hand.Move + breath(state, hand) * V(0.004, 0.007, 0)
		-- By turns as it runs: one goes ahead and down as the other comes back and up.
		local beat = math.sin(stride + (if side > 0 then 0 else math.pi))
		fist += V(0, math.abs(beat) * 0.018 - 0.009, beat * 0.045) * (run * (1 - focus * 0.6))
		fist += V(0, 0.012, 0.03) * strain
		-- The chest's swing carries both to one side: the firing side back, the other ahead.
		fist += V(0, chest.Y * 0.01, chest.Y * 0.012 + chest.X * side * 0.006)
		local x = fist.X * side + chest.X * 0.0035
		local at = Vector3.new(x, fist.Y, fist.Z)
		if hold.WhirlGun then
			at += circle(hand, hold.WhirlCircle)
		end
		local cant = hold.Turn:Lerp(hold.FocusTurn, focus) * rad(1)
		local palm = CFrame.new(at)
			* CFrame.fromEulerAnglesYXZ(
				cant.X + hand.Aim.Y + rad(beat * 0.9) * run,
				-(cant.Y + hand.Aim.X) * side,
				-(cant.Z + rad(beat * 1.2) * run) * side
			)
		hand.Palm = turned(state, hand, palm, hold.Scale, hold.WhirlGun)
		-- The hand stays on the grip as the gun is thrown, and gives way beside it while it goes round its finger.
		local fistAt = hold.FistAt
		if hold.WhirlHand then
			fistAt += hold.WhirlHand * hand.Yield
		end
		hand.Fist = palm * (fistAt * V(side, 1, 1))
		local elbow = hold.Elbow + V(0, hand.Move.Y * 0.4, 0)
		local from = Vector3.new(elbow.X * side, elbow.Y, elbow.Z)
		if side > 0 then
			state.View.Elbow = from
		else
			state.View.ElbowLeft = from
		end
	end
end

-- Third person: each stiff arm out of its shoulder toward where its hand points, the gun on its end.
local function layBody(state: any)
	local spec = state.Spec
	local body = spec.Body
	local run, stride = state.Run, state.Stride
	local now = state.Now
	local chest = state.Chest
	now.Twist = -rad(chest.X * body.Chest)
	now.Lunge = body.Lunge - chest.Y * body.Back
	now.Drop = body.Drop + math.max(chest.Z, 0) * 0.02
	now.Tilt = 0
	now.Chest = rad(body.Lean + chest.Y * body.LeanBack)
	now.Stride = body.Stride
	for _, hand in state.Hands do
		local side = hand.Side
		local beat = math.sin(stride + (if side > 0 then 0 else math.pi))
		local move, turn = hand.Move, hand.Turn
		-- The chest's own turn is taken back out, so the guns stay on their target as it swings.
		local yaw = rad(body.ArmIn) - hand.Aim.X - turn.Y * 0.5 - move.X * 0.5
		local pitch = state.Look
			+ hand.Aim.Y * 0.9
			+ rad(body.ArmUp + beat * 2.5 * run)
			+ turn.X * body.Climb
			+ move.Y * body.Rise
			- now.Chest
		local way = CFrame.Angles(0, yaw * side - now.Twist, 0) * CFrame.Angles(pitch, 0, 0)
		-- The arm gives way beside the gun as it goes round the finger; the gun stays where it was.
		local armWay = way
		if body.WhirlArm then
			local round = circle(hand, body.WhirlCircle)
			armWay = way
				* CFrame.Angles(0, rad(body.WhirlArm.Y) * hand.Yield * side, 0)
				* CFrame.Angles(rad(body.WhirlArm.X) * hand.Yield + round.Y, 0, 0)
		end
		local slide = math.clamp(-move.Z * body.Push - body.Tuck, -Tune.SLIDE_IN, Tune.SLIDE_OUT)
		local ahead = way.LookVector
		local shoulder = Tune.SHOULDER * V(side, 1, 1)
		local along = armWay.LookVector
		local middle = shoulder + along * (Tune.HALF + slide)
		-- The arm part hangs along its own -Y; its front (-Z) is up.
		hand.Arm = CFrame.fromMatrix(middle, armWay.RightVector, -along, -armWay.UpVector)
			* CFrame.Angles(0, rad(body.ArmRoll) * side, 0)
		local grip = way.Rotation + shoulder + ahead * (body.At + slide)
		local palm = grip
			* CFrame.new(body.Off * V(side, 1, 1))
			* CFrame.fromEulerAnglesYXZ(
				rad(body.Turn.X),
				-(rad(body.ArmIn) + rad(body.Turn.Y)) * side,
				-rad(body.Turn.Z) * side
			)
		if body.WhirlGun then
			palm += circle(hand, body.WhirlCircle)
		end
		hand.Palm = turned(state, hand, palm, 1, body.WhirlGun)
	end
end

-- Each moving piece in its own gun's baked frame.
local function layPieces(state: any, hand: THand)
	local spec = state.Spec
	local side = hand.Side
	local sinceShot = state.Clock - hand.ShotAt
	for name, own in spec.Pieces do
		local told = hand.Pieces[name]
		local kind = own.Kind
		if own.Glow then told.Glow = own.Glow.X + (own.Glow.Y - own.Glow.X) * hand.Heat end
		if kind == "Slide" then
			told.Frame = CFrame.new(own.Way * hand.Open)
		elseif kind == "Turn" then
			-- A hammer is cocked at rest, down on the shot's first moments and pushed back by the slide; a trigger the other way.
			local amount = if own.Is == "Hammer"
				then (if sinceShot < 0.012 then 0 else 1)
				else math.clamp(1 - (sinceShot - 0.05) / 0.05, 0, 1)
			told.Frame = CFrame.new(own.Pivot) * CFrame.Angles(0, 0, rad(own.Degrees * amount)) * CFrame.new(-own.Pivot)
		elseif kind == "Spin" then
			told.Frame = CFrame.Angles(hand.Spin * side, 0, 0)
		elseif kind == "Feed" then
			local pivot = own.Pivot * V(1, 1, side)
			told.Frame = CFrame.new(pivot) * CFrame.Angles(hand.Feed * side, 0, 0) * CFrame.new(-pivot)
		end
	end
end

function pairMotion.Step(state: any, dt: number, isClose: boolean)
	state.Clock += dt
	local spec = state.Spec
	local feel = spec.Feel
	local clock = state.Clock
	local isFiring = clock - state.LastShot < Tune.FIRING
	state.Strain *= math.exp(-(if isFiring then 0.6 else Tune.STRAIN_REST) * dt)
	state.Chest, state.ChestSpeed =
		settle(state.Chest, state.ChestSpeed, Vector3.zero, feel.ChestRate, feel.ChestDamping, dt)
	local run = math.clamp(state.Speed / Tune.RUN_SPEED, 0, 1) * stepSwing(state.Speed, state.IsCarried)
	state.Run += (run - state.Run) * (1 - math.exp(-Tune.RUN_RATE * dt))
	state.Stride += state.Speed * Tune.STRIDE * dt

	local sweep = spec.Sweep
	if sweep then
		-- Wide at first, closing like scissors on the aim, and open again.
		local age = clock - state.SweepAt
		local goal = if isFiring
			then rad(sweep.Wide)
				* (0.5 + 0.5 * math.cos(math.min(age, 1e4) * 2 * math.pi / sweep.Seconds))
				* (if state.IsOnBoss then 0 else 1 - state.Focus)
			else 0
		state.Sweep += (goal - state.Sweep) * (1 - math.exp(-sweep.Rate * dt))
	end

	if not state.HasFlourished and clock - state.LastShot > Tune.QUIET then
		state.HasFlourished = true
		if state.Burst >= spec.FlourishAfter then pairMotion.Flourish(state) end
	end
	for _, hand in state.Hands do
		stepHand(state, hand, dt, isFiring)
	end
	if isClose then
		layView(state)
	else
		layBody(state)
	end
	for _, hand in state.Hands do
		layPieces(state, hand)
	end
end

return pairMotion
