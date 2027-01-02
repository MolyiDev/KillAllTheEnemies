-- The Dragon Claws' stance while nothing is cut (clawMotion lays it over its hands, meleeKinds/DragonClaw holds the pose
-- itself): a creature about to pounce, low over legs set wide, and alive. It breathes from the chest out to the hands, its
-- weight goes from foot to foot, each hand drifts on its own time and kneads as a cat does, one while the other lets go; now
-- and then one opens wide, or a talon is drawn over the other hand's. On the move they are carried low and nearly still, rolling
-- slowly from side to side; a start, a stop, a turn, a jump and a landing drag them after the body, each at its own pace.
-- No number here is shared by two parts and nothing is a loop: every beat is made of waves that never fall together. Pure: it
-- owns no instance. Hands are told as RIGHT ones (clawMotion mirrors the left), torso space.
local recoilSpring = require(script.Parent.recoilSpring)
local stepSwing = require(script.Parent.stepSwing)

local clawStance = {}

local V = Vector3.new
local sin, cos, pi = math.sin, math.cos, math.pi
local random = Random.new()

local Tune = table.freeze({
	-- It comes in as the last rake goes home, and is let go of at a press.
	COMES = 0.5,
	GOES = 0.1,
	-- A breath (seconds), and how it moves the chest (radians, studs) and then the hands.
	BREATH = 3.3,
	BREATH_CHEST = 0.034,
	BREATH_RISE = 0.04,
	BREATH_HAND = 0.075,
	-- The weight on one foot and then the other: the hips across (studs), the chest's tilt and turn (radians), the sink between.
	SWAY = 0.19,
	SWAY_TILT = 0.045,
	SWAY_TURN = 0.075,
	SWAY_DIP = 0.05,
	AHEAD = 0.07,
	-- The hands' own drift, and how far one reaches as it kneads (studs).
	DRIFT = 0.085,
	KNEADS = 1.9,
	KNEAD_REACH = 0.1,
	-- A knead's fingers, one after another (seconds apart): open and pressed in (degrees).
	KNEAD_LATE = 0.13,
	OPEN = Vector2.new(13, 16),
	SHUT = Vector2.new(-17, -23),
	CURLED = Vector2.new(-26, -34),
	-- Now and then, and for how long: a hand opened wide, a talon drawn over the other's.
	ACTS = NumberRange.new(4.2, 8.5),
	FLEX = 1.5,
	SCRAPE = 1.7,
	-- The share of the scrape it touches in.
	SCRAPE_ON = 0.4,
	SCRAPE_OFF = 0.68,
	SPARKS = 4,
	-- Walking (over this many studs a second) and back.
	WALKS_AT = 2,
	WALKS_WHOLE = 14,
	WALK_RATE = 10,
	-- On foot: one roll to two strides of the camera's (0.4 radians a stud: in step with it, so nothing beats in first person).
	-- Heavy hands are carried, never pumped with the legs: so far to and fro and up and down (studs), and the chest
	-- with them (radians).
	ROLL = 0.2,
	ROLL_REACH = 0.09,
	ROLL_RISE = 0.035,
	ROLL_TURN = 0.03,
	-- How much of the hands' own life is left on the move.
	WALK_LIFE = 0.5,
	-- Hands dragged after the body: so much a stud a second, so much a radian a second, no more than MOST.
	DRAG = V(0.013, 0.009, 0.012),
	DRAG_TURN = 0.045,
	DRAG_MOST = 0.5,
	-- A turn is read off the view, frame by frame: smoothed over this rate before a hand trails it.
	TURN_RATE = 14,
	-- Off the floor: up or down faster than this, and than this much of the pace along it (a ramp is no jump); told for this long
	-- after, over the top of a jump.
	AIR_AT = 9,
	AIR_STEEP = 0.9,
	AIR_KEEPS = 0.12,
	AIR_RATE = 15,
	-- Where each sole is (right, left: across, behind): the right one ahead, under the other hand's lead.
	FEET = { V(0.72, 0, -0.62), V(-0.7, 0, 0.74) },
	HIP = 2,
	TWIST_HEAD = math.rad(55),
	LEG_SWING = 0.45,
})
clawStance.Tune = Tune

export type TStance = {
	Clock: number,
	-- How much of it is drawn (0 in a rake), how much it walks and is in the air.
	Share: number,
	Walk: number,
	WalkSpeed: number,
	Air: number,
	AirSpeed: number,
	Roll: number,
	Turning: number,
	AirFor: number,
	-- How much of the running guard is drawn (the kind's Run: clawMotion lays it).
	Run: number,
	-- How far the talons curl in it: whole on a body, little in first person, where they are what is seen.
	Curl: number,
	-- How wide it rolls with its steps (stepSwing).
	Steps: number,
	At: Vector3?,
	-- How each hand is dragged after the body: right, then left.
	Drag: { Vector3 },
	DragSpeed: { Vector3 },
	-- What it does now and then: which, since when, when next.
	Act: string?,
	ActAt: number,
	NextAt: number,
	-- How often its talons have struck a spark, and how far the scrape has them on each other (0 to 1) and along.
	Sparks: number,
	Touch: number,
	Along: number,
	-- This frame's: what the body and each hand is moved by.
	Body: { [string]: number },
	Hands: { Vector3 },
	Turns: { Vector3 },
	Legs: { CFrame },
	Breath: number,
	-- How hard each hand kneads and how wide it is opened now: worked out once a frame, not once a finger.
	Hard: { number },
	Flex: { number },
}

function clawStance.New(): TStance
	return {
		-- Two holders side by side are never in step.
		Clock = random:NextNumber(0, 400),
		Share = 1,
		Walk = 0,
		WalkSpeed = 0,
		Air = 0,
		AirSpeed = 0,
		Roll = 0,
		Turning = 0,
		AirFor = 0,
		Run = 0,
		Curl = 1,
		Steps = 1,
		At = nil,
		Drag = { Vector3.zero, Vector3.zero },
		DragSpeed = { Vector3.zero, Vector3.zero },
		Act = nil,
		ActAt = 0,
		NextAt = -1,
		Sparks = 0,
		Touch = 0,
		Along = 0,
		Body = { Sway = 0, Twist = 0, Chest = 0, Tilt = 0, Drop = 0, Lunge = 0 },
		Hands = { Vector3.zero, Vector3.zero },
		Turns = { Vector3.zero, Vector3.zero },
		Legs = { CFrame.identity, CFrame.identity },
		Breath = 0,
		Hard = { 0, 0 },
		Flex = { 0, 0 },
	}
end

local function smooth(share: number): number
	local u = math.clamp(share, 0, 1)
	return u * u * (3 - 2 * u)
end

-- -1 to 1, two waves that never come round together.
local function drift(t: number, rate: number, from: number): number
	return (sin(t * rate + from) + 0.6 * sin(t * rate * 1.618 + from * 2.3)) / 1.6
end

-- In quicker than out, and no two as long.
local function breathAt(t: number): number
	local phase = t * 2 * pi / Tune.BREATH + 0.5 * sin(t * 0.37)
	return sin(phase + 0.35 * sin(phase))
end

-- -1 on the left foot, 1 on the right: it stays a while and goes over.
local function weightAt(t: number): number
	return math.tanh(2.2 * drift(t, 0.93, 0.4))
end

-- How far hand `hand` has pressed in, `late` seconds behind: one as the other lets go, now more, now hardly.
local function kneadAt(t: number, hand: number, late: number): number
	local own = t - late
	local phase = own * 2 * pi / Tune.KNEADS + 0.9 * sin(own * 0.41) + (if hand == 2 then pi * 0.86 else 0)
	return (0.5 + 0.5 * sin(phase)) ^ 1.4
end
local function kneadsHard(t: number, hand: number): number
	return 0.25 + 0.75 * smooth(0.5 + 0.8 * drift(t, 0.31, hand * 2.1))
end

-- The share of an act's way it is at its height: up, held, home.
local function heldAt(share: number, up: number, down: number): number
	return smooth(share / up) * (1 - smooth((share - down) / (1 - down)))
end

local function stepActs(self: TStance, turn: number)
	local t = self.Clock
	if self.NextAt < 0 then self.NextAt = t + random:NextNumber(1.6, 3) end
	-- Only while it stands and nothing is cut.
	local isFree = self.Share > 0.98 and self.Walk < 0.1 and self.Air < 0.05 and math.abs(turn) < 0.8
	if not self.Act then
		if not isFree or t < self.NextAt then return end
		local pick = random:NextNumber()
		self.Act = if pick < 0.36 then "Scrape" elseif pick < 0.68 then "FlexRight" else "FlexLeft"
		self.ActAt, self.Along = t, 0
		return
	end
	local isOver = t - self.ActAt >= (if self.Act == "Scrape" then Tune.SCRAPE else Tune.FLEX)
	if not isOver and self.Share > 0.3 and self.Walk < 0.6 then return end
	self.Act = nil
	self.NextAt = t + random:NextNumber(Tune.ACTS.Min, Tune.ACTS.Max)
end

-- How wide hand `hand` is opened by what it does now and then.
local function flexOf(self: TStance, hand: number): number
	if self.Act ~= (if hand == 1 then "FlexRight" else "FlexLeft") then return 0 end
	return heldAt((self.Clock - self.ActAt) / Tune.FLEX, 0.24, 0.5)
end

-- `frameDt`: the seconds its root has gone on for, whole while a blow's stop holds its hands back (`dt`).
local function readBody(self: TStance, root: CFrame?, turn: number, dt: number, frameDt: number): number
	local velocity = Vector3.zero
	if root and frameDt > 1e-3 then
		local was = self.At
		self.At = root.Position
		if was then velocity = root:VectorToObjectSpace((root.Position - was) / frameDt) end
		-- Carried off (a teleport, a respawn), not running.
		if velocity.Magnitude > 120 then velocity = Vector3.zero end
	end
	local flat = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	self.Roll += flat * Tune.ROLL * dt
	self.Turning += (turn - self.Turning) * (1 - math.exp(-Tune.TURN_RATE * dt))
	local climb = math.abs(velocity.Y)
	self.AirFor = if climb > math.max(Tune.AIR_AT, flat * Tune.AIR_STEEP)
		then Tune.AIR_KEEPS
		else math.max(self.AirFor - dt, 0)
	local walks = smooth((flat - Tune.WALKS_AT) / (Tune.WALKS_WHOLE - Tune.WALKS_AT))
	self.Walk, self.WalkSpeed = recoilSpring.Settle(self.Walk, self.WalkSpeed, walks, Tune.WALK_RATE, 0.98, dt)
	self.Air, self.AirSpeed =
		recoilSpring.Settle(self.Air, self.AirSpeed, if self.AirFor > 0 then 1 else 0, Tune.AIR_RATE, 0.98, dt)
	for hand = 1, 2 do
		local side = if hand == 1 then 1 else -1
		local pull = -velocity * Tune.DRAG + V(self.Turning * Tune.DRAG_TURN, 0, 0)
		pull = V(pull.X * side, pull.Y, pull.Z)
		if pull.Magnitude > Tune.DRAG_MOST then pull = pull.Unit * Tune.DRAG_MOST end
		self.Drag[hand], self.DragSpeed[hand] = recoilSpring.Settle(
			self.Drag[hand],
			self.DragSpeed[hand],
			pull,
			if hand == 1 then 8 else 10,
			if hand == 1 then 0.78 else 0.82,
			dt
		)
	end
	return flat
end

-- `isIdle`: no rake is on, or its hands are on their way home. `turn`: radians a second, + left. `isCarried`: it flies or rides,
-- so there are no steps to roll with (stepSwing).
function clawStance.Step(
	self: TStance,
	dt: number,
	isIdle: boolean,
	root: CFrame?,
	turn: number,
	frameDt: number,
	isCarried: boolean
)
	self.Clock += dt
	local t = self.Clock
	self.Share = math.clamp(self.Share + (if isIdle then dt / Tune.COMES else -dt / Tune.GOES), 0, 1)
	local pace = readBody(self, root, turn, dt, frameDt)
	self.Steps += (stepSwing(pace, isCarried) - self.Steps) * (1 - math.exp(-Tune.WALK_RATE * dt))
	stepActs(self, turn)

	local share = smooth(self.Share)
	local walk, air = self.Walk, self.Air
	local still = share * (1 - walk) * (1 - air)
	local life = share * (1 - (1 - Tune.WALK_LIFE) * walk) * (1 - air)
	local onFoot = walk * self.Steps
	self.Run = walk * share
	local breath = breathAt(t)
	self.Breath = breath * share
	local weight, turned = weightAt(t), weightAt(t - 0.32)
	for hand = 1, 2 do
		self.Hard[hand], self.Flex[hand] = kneadsHard(t, hand), flexOf(self, hand)
	end
	local flex = self.Flex[1] + self.Flex[2]

	local body = self.Body
	body.Sway = Tune.SWAY * weight * still
	body.Tilt = Tune.SWAY_TILT * weightAt(t - 0.14) * still
	body.Twist = (Tune.SWAY_TURN * turned + 0.03 * drift(t, 0.52, 3)) * still
		+ Tune.ROLL_TURN * sin(self.Roll) * onFoot * share
	body.Chest = Tune.BREATH_CHEST * breath * share
		+ (0.07 * flex + 0.02 * drift(t, 0.61, 1.7)) * still
		+ 0.12 * air * share
	body.Drop = (Tune.SWAY_DIP * (1 - weight * weight) - Tune.BREATH_RISE * breath + 0.03 * drift(t, 0.47, 5)) * still
	body.Lunge = Tune.AHEAD * drift(t, 0.71, 2.2) * still

	for hand = 1, 2 do
		local side = if hand == 1 then 1 else -1
		local late = if hand == 1 then 0.26 else 0.43
		local rate = if hand == 1 then 0.83 else 1.07
		local own = V(
			drift(t, rate, hand) - 0.8 * side * weightAt(t - late),
			drift(t, rate * 0.77, hand * 3),
			drift(t, rate * 1.21, hand * 5)
		) * Tune.DRIFT
		own += V(0, Tune.BREATH_HAND * breathAt(t - late), 0.3 * Tune.BREATH_HAND * breathAt(t - late))
		-- It reaches into what it kneads.
		local press = kneadAt(t, hand, -0.1) * self.Hard[hand]
		own += V(-0.25, -0.5, -0.8) * Tune.KNEAD_REACH * press
		own += V(0.16, 0.2, 0.05) * self.Flex[hand]
		-- On the move, one slowly ahead as the other goes back, and a little down as it passes.
		local phase = self.Roll + (if hand == 1 then 0 else pi)
		local going = V(0, Tune.ROLL_RISE * cos(phase), -Tune.ROLL_REACH * sin(phase)) * onFoot
		-- In the air they come up and out.
		local flying = V(0.22, 0.3, 0.05) * (air * (1 - 0.5 * self.Run))
		self.Hands[hand] = own * life + (going + flying + self.Drag[hand]) * share
		self.Turns[hand] = V(0.2 * drift(t, rate * 0.63, hand * 7), 0, 0.16 * drift(t, rate * 0.9, hand)) * still
			+ V(0.3, -0.1, 0.2) * self.Flex[hand] * share
	end

	-- A talon over the other hand's: how near they are, and how far along it is.
	self.Touch, self.Along = 0, 0
	if self.Act == "Scrape" then
		local u = (t - self.ActAt) / Tune.SCRAPE
		self.Touch = heldAt(u, Tune.SCRAPE_ON, Tune.SCRAPE_OFF) * share
		local along = math.clamp((u - Tune.SCRAPE_ON) / (Tune.SCRAPE_OFF - Tune.SCRAPE_ON), 0, 1)
		self.Along = along * along
		local due = math.floor(along * Tune.SPARKS + 0.3)
		local struck = self.Sparks % 16
		if along > 0 and struck < due and along < 1 then
			self.Sparks += 1
		end
	elseif self.Sparks % 16 ~= 0 then
		-- Each scrape counts from a new sixteen.
		self.Sparks += 16 - self.Sparks % 16
	end
end

-- Nobody is looking: it stops where it is, and is let in again from nothing.
function clawStance.Leave(self: TStance)
	if self.Share == 0 and not self.At then return end
	self.Share, self.Breath, self.Touch, self.Along = 0, 0, 0, 0
	self.At, self.Act = nil, nil
	for hand = 1, 2 do
		self.Drag[hand], self.DragSpeed[hand] = Vector3.zero, Vector3.zero
	end
end

-- How finger number `index` of hand `hand` is turned while it stands (degrees, up), its talon too.
function clawStance.Finger(self: TStance, hand: number, index: number, isTalon: boolean): number
	local t = self.Clock
	-- From the outer finger in, the thumb last.
	local press = kneadAt(t, hand, index * Tune.KNEAD_LATE + (if isTalon then 0.07 else 0))
	local hard = self.Hard[hand] * (1 - self.Air) * (1 - self.Walk) * (1 - 0.8 * self.Touch)
	local open = if isTalon then Tune.OPEN.Y else Tune.OPEN.X
	local shut = if isTalon then Tune.SHUT.Y else Tune.SHUT.X
	local flex = self.Flex[hand]
	local wide = math.max(flex, self.Air * (1 - self.Run))
	-- A hand that is opened wide trembles with it.
	local strain = flex * 1.6 * sin(t * 41 + index * 1.9)
	local at = open + (shut - open) * press * hard
	-- Running they are curled, a fist of talons: open, they hang off it like a glove's.
	at += ((if isTalon then Tune.CURLED.Y else Tune.CURLED.X) - at) * self.Run * self.Curl
	return at + ((if isTalon then 30 else 20) - at) * wide + strain
end

-- How far apart its fingers are (0 as posed, 1 wide).
function clawStance.Wide(self: TStance, hand: number): number
	return math.max(self.Flex[hand], self.Air * (1 - self.Run))
end

-- A leg from its sole to its hip: no longer than it is, so a hip that has sunk covers its end.
local function legOf(sole: Vector3, hip: Vector3, turn: number): CFrame
	local up = (hip - sole).Unit
	local ahead = V(-sin(turn), 0, -cos(turn))
	local right = ahead:Cross(up).Unit
	local lift = 0.42 * math.sqrt(math.max(1 - up.Y * up.Y, 0))
	return CFrame.fromMatrix(sole + up + V(0, lift, 0), right, up, right:Cross(up))
end

-- Each leg from the feet (BodyPoseController's Legs): planted while it stands, the swing's own split while it rakes.
function clawStance.LayLegs(self: TStance, now: any)
	local share = smooth(self.Share)
	local sway, twist = now.Sway or 0, now.Twist
	local turn = twist * Tune.LEG_SWING
	local hips = V(sway, Tune.HIP - now.Drop, -now.Lunge)
	for index = 1, 2 do
		local side = if index == 1 then 1 else -1
		local across = V(0.5 * side * cos(turn), 0, -0.5 * side * sin(turn))
		-- As the controller splits a swing's legs about the hips.
		local stride = now.Stride * side
		local stepped = CFrame.new(0, Tune.HIP - Tune.HIP * (1 - cos(now.Stride)), -now.Lunge)
			* CFrame.Angles(0, turn, 0)
			* CFrame.new(0.5 * side, 0, 0)
			* CFrame.Angles(stride, 0, 0)
			* CFrame.new(0, -1, 0)
		if share <= 0 then
			self.Legs[index] = stepped
			continue
		end
		local planted = legOf(Tune.FEET[index], hips + across, turn * 0.6 + (if index == 1 then -0.12 else 0.3))
		-- Going from one to the other a foot is lifted, not slid.
		local lift = V(0, 0.22 * sin(pi * share) * (if index == 1 then 0.6 else 1), 0)
		self.Legs[index] = stepped:Lerp(planted, share) + lift
	end
end

-- The head: what the chest turned under it, taken back, and its own look about.
function clawStance.Head(self: TStance, now: any): CFrame
	local share = smooth(self.Share)
	local t = self.Clock
	local yaw = -math.clamp(now.Twist, -Tune.TWIST_HEAD, Tune.TWIST_HEAD)
	if share <= 0 then return CFrame.Angles(0, yaw, 0) end
	local calm = share * (1 - self.Walk)
	return CFrame.Angles(-0.9 * now.Chest * share, yaw + 0.07 * drift(t, 0.44, 6) * calm, -0.7 * now.Tilt * share)
end

return table.freeze(clawStance)
