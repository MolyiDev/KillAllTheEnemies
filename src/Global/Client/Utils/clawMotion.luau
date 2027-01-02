-- The Dragon Claws' motion: a pair, so two meleeMotions on one clock (meleeKinds/DragonClaw has each hand's own keys, the body's
-- and the screen's). The left one is worked out as a right one and mirrored as it is drawn, joints and all, so a move of one hand
-- is the other's too. What a hand needs besides is here: each gauntlet lies on its forearm and turns with it (its back to where
-- the key looks), in both views; its ten joints open, rake shut and breathe, each finger a moment after the last and each talon
-- after its finger; and the fire in the seams of both climbs a step a rake until it blazes. While nothing is cut it is alive as
-- clawStance has it, laid over the springs and taken off again before they are stepped. Pure: it owns no instance.
-- The joints' places and the poses are the model's own (Assets/models/GunSources/DragonClaw/HANDOFF.md, pivots.json).
local clawStance = require(script.Parent.clawStance)
local meleeMotion = require(script.Parent.meleeMotion)

local clawMotion = table.clone(meleeMotion :: any)

local Tune = table.freeze({
	-- How far a joint may go (degrees): past it the scales open.
	FINGER_UP = Vector2.new(-90, 24),
	FINGER_OUT = 14,
	TALON_UP = Vector2.new(-75, 38),
	-- The fire: what glows in the seams at rest, what each rake adds, the finish's blaze and how soon that dies.
	GLOW = 0.5,
	GLOW_STEP = 0.32,
	BLAZE = 4.2,
	BLAZES = 0.6,
	BLAZE_SECONDS = 0.22,
	-- A rake flares it a little.
	FLARE = 0.7,
	-- Charged, it beats: this much more, this many times a second.
	BEAT = 0.35,
	BEAT_RATE = 2.4,
	-- At rest it breathes with its holder.
	EMBERS = 0.22,
	-- A light is written in steps of this, never every frame.
	STEP = 0.1,
	RAKES = 5,
	-- Third person: how far the arm's middle is from its end.
	HALF_ARM = 1,
	-- The points of the talons that are drawn over each other, from their joints, and how far up its own the one lies at first.
	SCRAPES = { Name = "Talon1", Tip = Vector3.new(0, -0.944, -0.785) },
	SCRAPED = { Name = "Talon2", Tip = Vector3.new(0, -1.054, -0.87) },
	SCRAPED_FROM = 0.25,
	-- First person: how much of a hand's move moves its whole arm, and turns it (degrees a stud).
	VIEW_MOVES = 0.32,
	VIEW_TURNS = 9,
	VIEW_LOW = 0.22,
	-- Lower and in as it runs (studs of a body's hand).
	VIEW_RUN = Vector3.new(0.1, -0.12, 0.12),
	-- How much of the running guard's lean the head takes back: the eyes stay ahead.
	RUN_NOD = 0.85,
	VIEW_CURL = 0.3,
})
clawMotion.Tune = Tune

-- The baked frame of the hand (ahead -X, up +Y, the thumb's side +Z) in the held one (-Z ahead, +Y up, +X out).
local AXES = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)
local UNAXES = AXES:Inverse()

-- Each joint: its place on the hand at rest, what it hangs on, and how long after the outer finger it goes (seconds).
type TJoint = { Name: string, Rest: CFrame, On: string?, Late: number, IsTalon: boolean }
local JOINTS: { TJoint } = {
	{
		Name = "Finger4",
		Rest = CFrame.new(-0.448, 0.024, -0.544, 0.4695, 0, 0.8829, 0, 1, 0, -0.8829, 0, 0.4695),
		Late = 0,
		IsTalon = false,
	},
	{
		Name = "Finger3",
		Rest = CFrame.new(-0.616, 0.08, -0.192, 0.1392, 0, 0.9903, 0, 1, 0, -0.9903, 0, 0.1392),
		Late = 0.016,
		IsTalon = false,
	},
	{
		Name = "Finger2",
		Rest = CFrame.new(-0.624, 0.08, 0.192, -0.1392, 0, 0.9903, 0, 1, 0, -0.9903, 0, -0.1392),
		Late = 0.032,
		IsTalon = false,
	},
	{
		Name = "Finger1",
		Rest = CFrame.new(-0.488, 0.024, 0.544, -0.4226, 0, 0.9063, 0, 1, 0, -0.9063, 0, -0.4226),
		Late = 0.048,
		IsTalon = false,
	},
	{
		Name = "Thumb",
		Rest = CFrame.new(-0.04, -0.136, 0.6, -0.7821, 0.2751, 0.5592, 0.3318, 0.9433, 0, -0.5275, 0.1855, -0.829),
		Late = 0.05,
		IsTalon = false,
	},
	{
		Name = "Talon4",
		Rest = CFrame.new(-0.7799, 0.1608, -0.7205, 0.4695, 0, 0.8829, 0, 1, 0, -0.8829, 0, 0.4695),
		On = "Finger4",
		Late = 0.022,
		IsTalon = true,
	},
	{
		Name = "Talon3",
		Rest = CFrame.new(-1.0552, 0.2414, -0.2537, 0.1392, 0, 0.9903, 0, 1, 0, -0.9903, 0, 0.1392),
		On = "Finger3",
		Late = 0.038,
		IsTalon = true,
	},
	{
		Name = "Talon2",
		Rest = CFrame.new(-1.0707, 0.2442, 0.2548, -0.1392, 0, 0.9903, 0, 1, 0, -0.9903, 0, -0.1392),
		On = "Finger2",
		Late = 0.054,
		IsTalon = true,
	},
	{
		Name = "Talon1",
		Rest = CFrame.new(-0.8491, 0.169, 0.7124, -0.4226, 0, 0.9063, 0, 1, 0, -0.9063, 0, -0.4226),
		On = "Finger1",
		Late = 0.07,
		IsTalon = true,
	},
	{
		Name = "ThumbTalon",
		Rest = CFrame.new(
			-0.1918,
			-0.0224,
			0.8966,
			-0.7821,
			0.2751,
			0.5592,
			0.3318,
			0.9433,
			0,
			-0.5275,
			0.1855,
			-0.829
		),
		On = "Thumb",
		Late = 0.072,
		IsTalon = true,
	},
}
clawMotion.JOINTS = table.freeze(JOINTS)
local TALONS: { [string]: true } = {}
for _, joint in JOINTS do
	if joint.IsTalon then TALONS[joint.Name] = true end
end
-- Each joint on what it hangs on.
local LOCAL: { [string]: CFrame } = {}
do
	local rests = {}
	for _, joint in JOINTS do
		rests[joint.Name] = joint.Rest
	end
	for _, joint in JOINTS do
		LOCAL[joint.Name] = if joint.On then rests[joint.On]:Inverse() * joint.Rest else joint.Rest
	end
end

-- Degrees: how far each joint is lifted (+ opens) and swung (+ to the thumb's side).
type TPose = { [string]: Vector2 }
local function hand(
	one: Vector2,
	two: Vector2,
	three: Vector2,
	four: Vector2,
	talon: number,
	thumb: Vector2,
	last: number
): TPose
	return table.freeze({
		Finger1 = one,
		Finger2 = two,
		Finger3 = three,
		Finger4 = four,
		Talon1 = Vector2.new(talon, 0),
		Talon2 = Vector2.new(talon, 0),
		Talon3 = Vector2.new(talon, 0),
		Talon4 = Vector2.new(talon, 0),
		Thumb = thumb,
		ThumbTalon = Vector2.new(last, 0),
	})
end
local D = Vector2.new
local POSES: { [string]: TPose } = table.freeze({
	-- Half open, about to pounce.
	Rest = hand(D(7, 6), D(8, 2), D(8, -2), D(7, -6), 9, D(12, 12), 8),
	Spread = hand(D(16, 11), D(18, 4), D(18, -4), D(16, -11), 26, D(22, 20), 18),
	Hook = hand(D(-24, 4), D(-26, 1), D(-26, -1), D(-24, -4), -34, D(-12, -14), -26),
	Palm = hand(D(4, 8), D(6, 3), D(6, -3), D(4, -8), 34, D(30, 24), 26),
})
clawMotion.POSES = POSES

-- One hand's joints: how far each is turned and how fast it goes, and where it lies.
local function newJoints(into: any)
	-- Plain numbers by the joint's place in JOINTS (degrees up and out, and their speeds): twenty are stepped a frame a holder.
	into.Up, into.Out, into.UpSpeed, into.OutSpeed, into.Laid = {}, {}, {}, {}, {}
	for index in JOINTS do
		into.Up[index], into.Out[index], into.UpSpeed[index], into.OutSpeed[index] = 0, 0, 0, 0
	end
end

function clawMotion.New(spec: any): any
	local state = meleeMotion.New(spec) :: any
	-- The left hand, as if it were a right one: only its arm is read, the body is the right one's.
	state.Left = meleeMotion.New(spec.LeftSpec)
	newJoints(state)
	newJoints(state.Left)
	local pieces = {
		Fire = { Frame = CFrame.identity, Glow = Tune.GLOW },
		Left_Fire = { Frame = CFrame.identity, Glow = Tune.GLOW },
		Left_Hand = { Frame = CFrame.identity },
	}
	for _, joint in JOINTS do
		pieces[joint.Name] = { Frame = CFrame.identity }
		pieces[`Left_{joint.Name}`] = { Frame = CFrame.identity }
	end
	state.Pieces = pieces
	-- First person's elbows, for the arms (ViewmodelController).
	state.Seen = { Elbow = Vector3.zero, ElbowLeft = Vector3.zero, Off = Vector3.zero }
	state.Stance = clawStance.New()
	-- What the stance is laid over, put back before the springs go on.
	state.Under = { Now = {}, View = {}, LeftHand = nil, LeftFace = nil, LeftView = {} }
	-- How many rakes its fire holds, and when it last blazed or a rake flared it.
	state.Charge = 0
	state.BlazeAt = -math.huge
	state.FlareAt = -math.huge
	return state
end

-- What the stance moves, and where the springs have it.
local BODY = table.freeze({ "Hand", "Face", "Twist", "Chest", "Tilt", "Drop", "Lunge" })
local VIEW = table.freeze({ "Elbow", "Yaw", "Pitch", "Reach", "Twist" })

local function lift(state: any)
	local under, now, left = state.Under, state.Now, state.Left
	for name, value in under.Now do
		now[name] = value
	end
	if under.LeftHand then
		left.Now.Hand, left.Now.Face = under.LeftHand, under.LeftFace
	end
	for name, value in under.View do
		if state.Drawn then state.Drawn[name] = value end
	end
	for name, value in under.LeftView do
		if left.Drawn then left.Drawn[name] = value end
	end
	table.clear(under.Now)
	table.clear(under.View)
	table.clear(under.LeftView)
	under.LeftHand, under.LeftFace = nil, nil
end

function clawMotion.Swing(state: any, kind: string, interval: number)
	lift(state)
	if kind == "Giant" then
		state.Charge = 0
		state.BlazeAt = state.Clock
	else
		-- The third of six is the one from above: whoever comes late to a fight falls in with it there.
		state.Charge = if kind == "Down" then 3 else math.min(state.Charge + 1, Tune.RAKES)
		state.FlareAt = state.Clock + state.Spec.Swings[kind].Hit
	end
	meleeMotion.Swing(state, kind, interval)
	meleeMotion.Swing(state.Left, kind, interval)
end

-- How open the hand is to be `at` seconds into a swing of `kind`, and how quick it goes there (a second).
local function wanted(steps: { any }?, at: number?): (TPose, number, number)
	if not at or not steps then return POSES.Rest, 13, 0.8 end
	local step = steps[1]
	for _, own in steps do
		if at < own.At then break end
		step = own
	end
	return POSES[step.Pose], step.Rate, step.Damping or 0.75
end

-- recoilSpring.Settle's frame as four shares (how much of the way and of the speed is left in each): the same for every joint
-- that goes at one rate, so worked out once for them.
local sharesRate, sharesDamping, sharesDt = -1, -1, -1
local fromOffset, fromSpeed, speedKept, speedPulled = 0, 0, 0, 0
local function shares(rate: number, damping: number, dt: number)
	if rate == sharesRate and damping == sharesDamping and dt == sharesDt then return end
	sharesRate, sharesDamping, sharesDt = rate, damping, dt
	local swing = rate * math.sqrt(1 - damping * damping)
	local decay = math.exp(-damping * rate * dt)
	local cos, sin = math.cos(swing * dt), math.sin(swing * dt) / swing
	local pull = damping * rate
	fromOffset, fromSpeed = (cos + pull * sin) * decay, sin * decay
	speedKept, speedPulled = (cos - pull * sin) * decay, rate * rate * sin * decay
end

-- Joint number `index` a step nearer `up` and `out`, held inside what it can do.
local function settle(state: any, index: number, up: number, out: number, rate: number, damping: number, dt: number)
	shares(rate, damping, dt)
	local joint = JOINTS[index]
	local range = if joint.IsTalon then Tune.TALON_UP else Tune.FINGER_UP
	local offset, speed = state.Up[index] - up, state.UpSpeed[index]
	state.Up[index] = math.clamp(up + offset * fromOffset + speed * fromSpeed, range.X, range.Y)
	state.UpSpeed[index] = speed * speedKept - offset * speedPulled
	-- A talon only curls.
	if joint.IsTalon then return end
	offset, speed = state.Out[index] - out, state.OutSpeed[index]
	local swung = out + offset * fromOffset + speed * fromSpeed
	-- The thumb is made to swing wider than a finger.
	state.Out[index] = if joint.Name == "Thumb" then swung else math.clamp(swung, -Tune.FINGER_OUT, Tune.FINGER_OUT)
	state.OutSpeed[index] = speed * speedKept - offset * speedPulled
end

-- Laid from the hand out, a talon on its finger as that is now.
local function layJoints(state: any)
	local laid, ups, outs = state.Laid, state.Up, state.Out
	for index, joint in JOINTS do
		local on = LOCAL[joint.Name] * CFrame.fromEulerAnglesYXZ(math.rad(ups[index]), math.rad(outs[index]), 0)
		laid[joint.Name] = if joint.On then laid[joint.On] * on else on
	end
end

local function smoothed(share: number): number
	return share * share * (3 - 2 * share)
end

-- `stance` moves hand number `side` (1 right, 2 left) while it cuts nothing.
local function stepJoints(state: any, dt: number, stance: clawStance.TStance, side: number)
	local at = meleeMotion.KeyTime(state)
	local steps = if at then state.Spec.Swings[state.Kind].Hand else nil
	local spread = 1 + 0.9 * clawStance.Wide(stance, side)
	local share = smoothed(stance.Share)
	for index, joint in JOINTS do
		local pose, rate, damping = wanted(steps, if at then math.max(at - joint.Late, 0) else nil)
		local goal = pose[joint.Name]
		local up, out = goal.X, goal.Y
		if pose == POSES.Rest then
			-- Each on its own time, never the whole hand at once.
			if share > 0 then
				up += (clawStance.Finger(stance, side, (index - 1) % 5, joint.IsTalon) - up) * share
			end
			out *= spread
		end
		settle(state, index, up, out, rate, damping, dt)
	end
	layJoints(state)
end

-- `frame` seen in the mirror between the two hands: what a right hand is there, the left one is here.
local function mirrored(frame: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = frame:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

-- A joint of the right hand as the left one's: its mesh is mirrored across its own hinge (game/pair.py), so its frame stays a
-- turn.
local function mirroredJoint(laid: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = laid:GetComponents()
	return CFrame.new(x, y, -z, -r00, r01, r02, -r10, r11, r12, r20, -r21, -r22)
end

local function across(at: Vector3): Vector3
	return Vector3.new(-at.X, at.Y, at.Z)
end

-- A hand with nobody's arm in it (the giant's claw), posed by whoever draws it.
function clawMotion.NewHand(): any
	local state = {}
	newJoints(state)
	for index, joint in JOINTS do
		state.Up[index], state.Out[index] = POSES.Spread[joint.Name].X, POSES.Spread[joint.Name].Y
	end
	layJoints(state)
	return state
end

function clawMotion.PoseHand(state: any, pose: string, rate: number, dt: number)
	for index, joint in JOINTS do
		local goal = POSES[pose][joint.Name]
		settle(state, index, goal.X, goal.Y, rate, 0.7, dt)
	end
	layJoints(state)
end

function clawMotion.IsTalon(name: string): boolean
	return TALONS[name] == true
end

-- Where piece `name`'s own origin is in the world, its hand held at `frame` and grown `size` times.
function clawMotion.PieceAt(state: any, name: string, frame: CFrame, size: number): CFrame
	local laid = state.Laid[name]
	if not laid then return frame * AXES end
	return frame * AXES * (CFrame.new(laid.Position * size) * laid.Rotation)
end

-- Where a talon's point is on the hand (the held frame, studs at its own size), `tip` where it is on its mesh from its joint.
function clawMotion.TalonAt(state: any, name: string, tip: Vector3): Vector3
	local laid = state.Laid[name]
	if not laid then return Vector3.zero end
	return AXES * (laid * tip)
end

-- Third person's arm of a hand (torso space, as a right one): the stiff arm to its hand, turned about itself so the hand's back
-- looks where the key says.
local function armOf(own: any): CFrame
	local now = own.Now
	local arm = meleeMotion.ArmFrame(1, now.Hand)
	local along = -arm.UpVector
	local back = now.Face - along * now.Face:Dot(along)
	if back.Magnitude < 1e-3 then return arm end
	back = back.Unit
	-- The arm's front (its -Z) is the hand's back.
	return CFrame.fromMatrix(arm.Position, along:Cross(back), -along, -back)
end

-- A hand's frame on that arm's end: -Z the way the arm points, +Y the back of the hand.
local function handOn(arm: CFrame): CFrame
	local along = -arm.UpVector
	local back = -arm.ZVector
	return CFrame.fromMatrix(arm.Position + along * Tune.HALF_ARM, along:Cross(back), back, -along)
end

-- The body and both hands as the stance has them, over where the springs do.
local function layBody(state: any)
	local stance, now, left, under = state.Stance, state.Now, state.Left, state.Under
	for _, name in BODY do
		under.Now[name] = now[name]
	end
	under.LeftHand, under.LeftFace = left.Now.Hand, left.Now.Face
	for name, by in stance.Body do
		if name ~= "Sway" then
			now[name] += by
		end
	end
	now.Sway = stance.Body.Sway
	-- The running guard (the kind's Run), in place of the crouch it stands in.
	local run, guard = stance.Run, state.Spec.Run
	local leftGuard = left.Spec.Run
	now.Twist += (guard.Twist - under.Now.Twist) * run
	now.Chest += (guard.Chest - under.Now.Chest) * run
	now.Hand, now.Face = now.Hand:Lerp(guard.Hand, run), now.Face:Lerp(guard.Face, run)
	left.Now.Hand, left.Now.Face = left.Now.Hand:Lerp(leftGuard.Hand, run), left.Now.Face:Lerp(leftGuard.Face, run)
	-- The chest is turned in it; the legs run straight on.
	now.Stance = guard.Twist * run
	now.Nod = -guard.Chest * Tune.RUN_NOD * run
	now.Drop = math.max(now.Drop, 0)
	now.Hand += stance.Hands[1]
	now.Face += stance.Turns[1]
	left.Now.Hand += stance.Hands[2]
	left.Now.Face += stance.Turns[2]
	if stance.Touch > 0 then
		-- Both come to each other until the one's point lies on the other's talon, wherever they were.
		local one, other = Tune.SCRAPES, Tune.SCRAPED
		local along = Tune.SCRAPED_FROM + (1 - Tune.SCRAPED_FROM) * stance.Along
		local from, leftFrom = now.Hand, left.Now.Hand
		for _ = 1, 5 do
			local tip = handOn(armOf(state)) * clawMotion.TalonAt(state, one.Name, one.Tip)
			local on = across(handOn(armOf(left)) * clawMotion.TalonAt(left, other.Name, other.Tip * along))
			local gap = on - tip
			now.Hand += gap * 0.24
			left.Now.Hand -= across(gap) * 0.24
		end
		now.Hand = from:Lerp(now.Hand, stance.Touch)
		left.Now.Hand = leftFrom:Lerp(left.Now.Hand, stance.Touch)
	end
	clawStance.LayLegs(stance, now)
	now.Legs = stance.Legs
	now.Head = clawStance.Head(stance, now)
end

-- First person's: the same moves, as much as the eye wants of them.
local function layHandView(own: any, under: any, stance: clawStance.TStance, side: number)
	local drawn = own.Drawn
	if not drawn then return end
	for _, name in VIEW do
		under[name] = drawn[name]
	end
	local by, turn = stance.Hands[side] + Tune.VIEW_RUN * stance.Run, stance.Turns[side]
	drawn.Elbow += Vector3.new(by.X, by.Y, by.Z) * Tune.VIEW_MOVES
	drawn.Yaw -= by.X * Tune.VIEW_TURNS
	drawn.Pitch += by.Y * Tune.VIEW_TURNS
	drawn.Twist -= turn.X * 40
end
local function layView(state: any)
	local stance, left, under = state.Stance, state.Left, state.Under
	layHandView(state, under.View, stance, 1)
	layHandView(left, under.LeftView, stance, 2)
	if stance.Touch <= 0 or not state.Drawn or not left.Drawn then return end
	local one, other, scale = Tune.SCRAPES, Tune.SCRAPED, state.Spec.Hold.Scale
	local along = Tune.SCRAPED_FROM + (1 - Tune.SCRAPED_FROM) * stance.Along
	local tip = meleeMotion.HeldFirstPerson(state) * (clawMotion.TalonAt(state, one.Name, one.Tip) * scale)
	local on =
		across(meleeMotion.HeldFirstPerson(left) * (clawMotion.TalonAt(left, other.Name, other.Tip * along) * scale))
	-- Low, under what is aimed at.
	local gap, down = (on - tip) * 0.5 * stance.Touch, Vector3.new(0, -Tune.VIEW_LOW * stance.Touch, 0)
	state.Drawn.Elbow += gap + down
	left.Drawn.Elbow += down - across(gap)
end

function clawMotion.Step(state: any, dt: number, isClose: boolean, _speed: number?, turn: number?)
	local left, stance = state.Left, state.Stance
	lift(state)
	meleeMotion.Step(state, dt, isClose)
	meleeMotion.Step(left, dt, isClose)
	local at = meleeMotion.KeyTime(state)
	-- It begins while the hands are still going home, never after they have stopped.
	local isIdle = not at or at > state.Spec.Swings[state.Kind].Hit + state.Spec.StanceAfter
	-- A body nobody sees (SpecialMeleeController: off the screen, or far) only swings; its stance comes in again once it is seen.
	local isUnseen = state.IsUnseen and not isClose
	if isUnseen then
		clawStance.Leave(stance)
		local now = state.Now
		now.Legs, now.Head, now.Sway = nil, nil, 0
		now.Stance, now.Nod = nil, nil
	else
		clawStance.Step(stance, dt, isIdle, state.Root, turn or 0, state.FrameDt or dt, state.IsCarried == true)
	end
	stance.Curl = if isClose then Tune.VIEW_CURL else 1
	if not isUnseen or at then
		stepJoints(state, dt, stance, 1)
		stepJoints(left, dt, stance, 2)
	end
	if isClose then
		layView(state)
	elseif not isUnseen then
		layBody(state)
	end
	if isClose then
		local seen = state.Seen
		seen.Elbow, seen.ElbowLeft = meleeMotion.ViewNow(state).Elbow, across(meleeMotion.ViewNow(left).Elbow)
	end

	local clock = state.Clock
	local share = state.Charge / Tune.RAKES
	local glow = Tune.GLOW + Tune.GLOW_STEP * state.Charge
	if state.Charge >= Tune.RAKES then
		glow += Tune.BEAT * (0.5 + 0.5 * math.sin(clock * Tune.BEAT_RATE * 2 * math.pi))
	else
		glow += Tune.EMBERS * stance.Breath
	end
	if clock >= state.FlareAt then
		glow += Tune.FLARE * share * math.exp(-(clock - state.FlareAt) / 0.12)
	end
	local blaze = clock - state.BlazeAt
	if blaze >= 0 then
		-- Up as the palm opens, held while the giant's claw comes down, and out.
		local level = if blaze < 0.1
			then blaze / 0.1
			else math.exp(-math.max(blaze - Tune.BLAZES, 0) / Tune.BLAZE_SECONDS)
		glow += (Tune.BLAZE - glow) * level
	end
	glow = math.round(glow / Tune.STEP) * Tune.STEP
	state.Pieces.Fire.Glow, state.Pieces.Left_Fire.Glow = glow, glow
end

function clawMotion.ArmFrames(state: any): (CFrame, CFrame?)
	return armOf(state), mirrored(armOf(state.Left))
end

-- The held frame: the right hand's. Every piece is placed from it.
function clawMotion.Held(state: any): CFrame
	return handOn(armOf(state))
end

function clawMotion.FirstPersonFists(state: any, _apart: number): (Vector3, Vector3)
	return meleeMotion.HeldFirstPerson(state).Position, across(meleeMotion.HeldFirstPerson(state.Left).Position)
end

function clawMotion.ViewNow(state: any): any
	return state.Seen
end

-- The left hand's frame where the right one's is (torso space; the view's in first person).
function clawMotion.HeldLeft(state: any, isClose: boolean): CFrame
	return mirrored(if isClose then meleeMotion.HeldFirstPerson(state.Left) else handOn(armOf(state.Left)))
end

function clawMotion.Pieces(state: any, isClose: boolean): any
	local pieces = state.Pieces
	local held = if isClose then meleeMotion.HeldFirstPerson(state) else clawMotion.Held(state)
	local scale = if isClose then state.Spec.Hold.Scale else 1
	local apart = held:ToObjectSpace(clawMotion.HeldLeft(state, isClose))
	local left = CFrame.new(apart.Position / scale) * apart.Rotation
	pieces.Left_Hand.Frame, pieces.Left_Fire.Frame = left, left
	for _, joint in JOINTS do
		local name = joint.Name
		pieces[name].Frame = AXES * state.Laid[name] * UNAXES
		pieces[`Left_{name}`].Frame = left * AXES * mirroredJoint(state.Left.Laid[name]) * UNAXES
	end
	return pieces
end

-- First person's arm turned about itself with the hand (radians, for ViewmodelController's arm, which lies level by itself).
local function rollOf(own: any): number
	local forearm = meleeMotion.Forearm(own)
	local up = -forearm.LookVector
	local flat = Vector3.xAxis - up * up.X
	if flat.Magnitude < 1e-3 then return 0 end
	local side = flat.Unit
	local right = forearm.RightVector
	return math.atan2(-right:Dot(side:Cross(up)), right:Dot(side))
end

function clawMotion.ArmRoll(state: any): number
	return rollOf(state)
end

function clawMotion.ArmRollLeft(state: any): number
	return -rollOf(state.Left)
end

-- Which hands cut in the swing it is in.
function clawMotion.Cuts(state: any): (boolean, boolean)
	local swing = if state.Kind then state.Spec.Swings[state.Kind] else nil
	if not swing or not meleeMotion.IsCutting(state) then return false, false end
	return swing.With ~= "Left", swing.With ~= "Right"
end

return clawMotion
