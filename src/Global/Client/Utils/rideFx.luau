-- The Witch's broom and Midnight Ride as they are drawn (over witchFx). Every body whose Movement is Broom Ride rides
-- it all the time, drawn only: her body walks, jumps and is hit as any other, and the broom and her seat on it are a
-- pose over that. She sits astride (BodyPoseController.Seat, through OnSeat) a little off the floor, bobbing, banking
-- into her turns and pitching into her climbs, her body idling on it and, holding nothing, her hands on its stick
-- (SeatPose, what her body's pose is drawn with), its brush shedding sparkles, its glass heart hanging as a pendulum; a
-- jump is a hop of the broom and a landing a bounce of it. Midnight Ride is the broom climbing to WitchCore.Ride's
-- height: its brush rains sparkles on the team below, trails a ribbon of rose into midnight, a light rides it, the eyes
-- near it go a shade of midnight; its first pass is a square ring racing out from where she took off, each teammate it
-- reaches healed in a column of light. Her body going down throws the broom (Throw): it bucks, tumbles sputtering,
-- clatters onto the floor and lies there until her next body shows, when it wakes and flies back under her. Said when
-- by the MidnightRide kind; a broom is kept by its owner (her player), whatever body she has.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local witchFx = require(script.Parent.witchFx)
local ownRide = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.ownRide)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)

local rideFx = {}

local RideTune = WitchCore.Ride
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
-- The springs are explicit Euler: a long frame is advanced as this much, never more.
local MAX_DT = 1 / 30
local MIN_DT = 1 / 240

local Tune = table.freeze({
	-- The broom is drawn this many times its model (7.5 studs long): 6 studs, a body and a bit.
	SCALE = 0.8,
	-- Ridden (in the root's space): its seat SEAT_DOWN under the root's middle, its tip lifted SEAT_TIP.
	SEAT_DOWN = 1.15,
	SEAT_TIP = 0.14,
	-- The hover, all drawn: the whole seated body lifted HOVER_LIFT off where it walks, bobbing BOB studs BOB_RATE
	-- times a second, swaying SWAY_ROLL and SWAY_PITCH radians at their rates, about the seat.
	HOVER_LIFT = 0.5,
	BOB = 0.12,
	BOB_RATE = 0.62,
	SWAY_ROLL = 0.035,
	SWAY_ROLL_RATE = 0.31,
	SWAY_PITCH = 0.025,
	SWAY_PITCH_RATE = 0.47,
	-- Banked into a turn BANK_YAW radians a radian a second, toward a sideways push (at ACCEL_REFERENCE studs a second
	-- a second) BANK_ACCEL and a sideways drift (at SPEED_REFERENCE) BANK_SPEED, at most BANK_MAX; RIDE_BANK times that
	-- flying. Pitched up PITCH_CLIMB a stud a second of climb (at most PITCH_CLIMB_MOST, down at most PITCH_DIVE_MOST),
	-- down into a push forward PITCH_ACCEL and a run PITCH_SPEED.
	BANK_YAW = 0.2,
	BANK_ACCEL = 0.2,
	BANK_SPEED = 0.1,
	BANK_MAX = 0.55,
	RIDE_BANK = 1.35,
	PITCH_CLIMB = 0.022,
	PITCH_CLIMB_MOST = 0.42,
	PITCH_DIVE_MOST = 0.3,
	PITCH_ACCEL = 0.18,
	PITCH_SPEED = 0.07,
	TILT_MOST = 0.8,
	ACCEL_REFERENCE = 110,
	SPEED_REFERENCE = 22,
	-- Its way and push are smoothed over these (seconds), its turn at this rate a second.
	VELOCITY_SMOOTHING = 0.05,
	ACCEL_SMOOTHING = 0.08,
	YAW_SMOOTHING = 8,
	-- The tilt's springs overshoot once and settle; the lift's bounces (a landing, a catch).
	TILT_FREQUENCY = 8,
	TILT_DAMPING = 0.5,
	LIFT_FREQUENCY = 11,
	LIFT_DAMPING = 0.38,
	-- How far the hover is in eases toward its goal at this rate a second.
	SHARE_RATE = 9,
	-- Her body on it, idle: breathing (her chest BREATH radians at BREATH_RATE), her legs swinging KICK radians
	-- together (the left KICK_LAG behind: out of step they read as a walk), and now and then (LOOK_EVERY seconds apart) a look round, her head turned up to LOOK and
	-- tipped up to LOOK_TIP, held, then back ahead; every SHIFT_EVERY seconds a shift in the seat (its lift thrown
	-- SHIFT_LIFT, its roll SHIFT_ROLL). All of it fades out as she goes (none at SPEED_REFERENCE) but the breath.
	-- Going, her legs are swept back SWEEP. Legs and head are springs.
	BREATH = 0.035,
	BREATH_RATE = 0.27,
	KICK = 0.07,
	KICK_RATE = 0.45,
	KICK_LAG = 0.35,
	KICK_FREQUENCY = 6,
	KICK_DAMPING = 0.35,
	SWEEP = 0.18,
	HOP_KICK = -2.5,
	LAND_KICK = 0.6,
	LOOK = 0.6,
	LOOK_TIP = 0.12,
	LOOK_EVERY = NumberRange.new(2.5, 5),
	LOOK_HOLD = NumberRange.new(0.9, 1.8),
	LOOK_FREQUENCY = 5,
	LOOK_DAMPING = 0.7,
	SHIFT_EVERY = NumberRange.new(6, 11),
	SHIFT_LIFT = 2.2,
	SHIFT_ROLL = 0.9,
	IDLE_RATE = 3,
	-- Holding nothing, her hands are on the stick by the knob (in the broom's own space, at its drawn size: the right
	-- ahead of the left) and she leans over it, chest HOLD_CHEST forward and head HOLD_NOD up, eased in and out at
	-- HANDS_RATE.
	RIGHT_HAND = Vector3.new(-2.75, 0.2, 0),
	LEFT_HAND = Vector3.new(-2.35, 0.16, 0),
	HOLD_CHEST = -0.5,
	HOLD_NOD = 0.34,
	HANDS_RATE = 8,
	-- A jump: climbing faster than HOP_SPEED off the floor (a stair's step is slower), its nose thrown up HOP_PITCH and
	-- its lift HOP_LIFT (spring speeds). A landing: down from faster than LAND_SPEED (a jump's apex passes through no
	-- speed at all, and a hop off a step falls slower), its lift thrown down
	-- LAND_PER_SPEED a stud a second of the fall (between LAND_LEAST and LAND_MOST) and its nose with LAND_PITCH of it.
	-- Faster than AIRBORNE_SPEED up or down is off the floor; HOP_GAP between two.
	AIRBORNE_SPEED = 6,
	HOP_SPEED = 20,
	HOP_PITCH = 4,
	HOP_LIFT = 2,
	LAND_SPEED = 14,
	LAND_PER_SPEED = 0.09,
	LAND_LEAST = 1.5,
	LAND_MOST = 6,
	LAND_PITCH = 0.4,
	HOP_GAP = 0.2,
	HOP = {
		Core = NumberRange.new(1, 1),
		Smoke = NumberRange.new(2, 3),
		Glints = NumberRange.new(5, 7),
		Puffs = NumberRange.new(3, 4),
	},
	LAND = {
		Core = NumberRange.new(1, 1),
		Smoke = NumberRange.new(3, 4),
		Glints = NumberRange.new(6, 8),
		Puffs = NumberRange.new(5, 7),
	},
	-- What its brush sheds: sparkles and motes a second standing, and more by how fast she goes (all of it at
	-- SPEED_REFERENCE, held at SHED_MOST times that).
	SHED_SPARKS = 1.5,
	SHED_SPARKS_MOVING = 9,
	SHED_MOTES = 1,
	SHED_MOTES_MOVING = 4,
	SHED_MOST = 1.5,
	-- The charm hangs on its cord as a pendulum would: toward the world's down, less the broom's own push (GRAVITY
	-- studs a second a second against its acceleration), so it stays hanging as the broom tilts and swings out as it
	-- starts, stops and turns; sprung there at CHARM_FREQUENCY a second, damped CHARM_DAMPING, along the stick and across
	-- it, at most CHARM_MOST either way. The broom's way and push are smoothed over CHARM_SMOOTHING seconds. Lying, it
	-- flops over its cord CHARM_DROOP. Moved farther than CHARM_TELEPORT in a frame, it starts again.
	CHARM_GRAVITY = 196.2,
	-- The broom's push counts up to this share of gravity: a hard stop or a landing swings it, never flings it.
	CHARM_PUSH_MOST = 0.6,
	CHARM_FREQUENCY = 2.4,
	CHARM_DAMPING = 0.22,
	CHARM_SMOOTHING = 0.06,
	CHARM_MOST = 0.7,
	CHARM_DROOP = 0.4,
	CHARM_TELEPORT = 10,
	-- What the hands, the brush and the ribbon shed a second.
	HAND_SPARKS = 2.5,
	HAND_MOTES = 1.5,
	RAIN_SPARKS = 34,
	RAIN_HEARTS = 12,
	RAIN_NIGHT = 10,
	LIGHT_RANGE = 24,
	LIGHT_BRIGHTNESS = 0.35,
	-- Midnight Ride: the broom crouches (its lift thrown RISE_DIP) and its nose throws up (RISE_PITCH) as it climbs;
	-- its landing bounces it LAND_DIP.
	RISE_DIP = -5,
	RISE_PITCH = 3.5,
	RIDE_LAND_DIP = -4,
	MOUNT = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Glints = NumberRange.new(16, 20),
		Rise = NumberRange.new(12, 16),
		Shade = NumberRange.new(4, 6),
		Smoke = NumberRange.new(6, 8),
	},
	WAVE = {
		Under = NumberRange.new(1, 1),
		Front = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	DISMOUNT = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Smoke = NumberRange.new(5, 7),
		Glints = NumberRange.new(10, 13),
		Puffs = NumberRange.new(5, 7),
	},
	-- Thrown off her body going down: carrying THROW_CARRY of her way, kicked THROW_AHEAD on and THROW_UP up, up to
	-- THROW_SIDE aside, flipping end over end (tip first) and rolling about its length at these speeds (radians a
	-- second), falling at GRAVITY. Each touch of the floor gives back BOUNCE_UP of its fall and BOUNCE_ALONG of its way
	-- and BOUNCE_SPIN of its spin, the charm thrown CHARM_KNOCK; after BOUNCES, or slower than REST_SPEED off it, it
	-- settles: laid down on its side over SETTLE (hopping SETTLE_HOP), skidding on and slowed at SKID_FRICTION a
	-- second, its tip LIE_TIP lower than its brush, dust off it every DUST_EVERY while it skids faster than DUST_SPEED.
	THROW_CARRY = 0.5,
	THROW_AHEAD = 10,
	THROW_UP = 21,
	THROW_SIDE = 3,
	THROW_FLIP = NumberRange.new(8, 11),
	THROW_ROLL = NumberRange.new(-6, 6),
	GRAVITY = 62,
	BOUNCE_UP = 0.36,
	BOUNCE_ALONG = 0.6,
	BOUNCE_SPIN = 0.5,
	BOUNCES = 2,
	REST_SPEED = 4,
	CHARM_KNOCK = 8,
	SETTLE = 0.24,
	SETTLE_HOP = 0.25,
	SKID_FRICTION = 7,
	LIE_TIP = -0.1,
	DUST_EVERY = 0.07,
	DUST_SPEED = 2,
	-- It sputters as it tumbles: SPUTTER_RATE a second in SPUTTER_BEAT spurts a second, for SPUTTER_SECONDS.
	SPUTTER_RATE = 46,
	SPUTTER_BEAT = 9,
	SPUTTER_SECONDS = 1.1,
	-- Lying, the charm breathes a mote now and then: waiting for her.
	LIE_MOTES = 0.8,
	BUCK = {
		Core = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Straws = NumberRange.new(9, 12),
		Glints = NumberRange.new(12, 16),
		Smoke = NumberRange.new(4, 6),
	},
	CLATTER = {
		Core = NumberRange.new(1, 1),
		Straws = NumberRange.new(4, 6),
		Glints = NumberRange.new(5, 7),
		Puffs = NumberRange.new(5, 7),
	},
	CLATTER_SECOND = 0.6,
	-- Called back to a body: it rises WAKE_HOP off where it lay and righting itself, then flies on an arc COME_ARC over
	-- the straight way (COME_SECONDS and COME_PER_STUD more a stud, at most COME_MOST), twirling once about its length,
	-- onto her seat. She sits astride SEAT_LEAD before it arrives; landing under her, its lift is thrown CATCH_DIP.
	-- Further than SUMMON_PAST, or with no broom yet, it is summoned: it appears in a puff at SUMMON_AT beside her (in
	-- her root's space) and comes from there.
	WAKE_HOP = 1.8,
	COME_ARC = 3.5,
	COME_SECONDS = 0.45,
	COME_PER_STUD = 1 / 80,
	COME_MOST = 0.9,
	COME_TWIRL = TAU,
	SEAT_LEAD = 0.18,
	CATCH_DIP = -4.5,
	CATCH_PITCH = -2,
	CATCH_HEART = 0.7,
	SUMMON_PAST = 60,
	SUMMON_AT = Vector3.new(2.8, 2.2, 1.5),
	COMING_SPARKS = 30,
	WAKE = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Frame = NumberRange.new(1, 1),
		Glints = NumberRange.new(10, 14),
		Rise = NumberRange.new(8, 11),
	},
	POOF = {
		Core = NumberRange.new(1, 1),
		Smoke = NumberRange.new(5, 7),
		Glints = NumberRange.new(10, 14),
		Frame = NumberRange.new(1, 1),
	},
	-- Her body gone with no down (a new body on its way): the broom waits where it was, bobbing.
	WAIT_BOB = 0.15,
	WAIT_BOB_RATE = 0.7,
	HEAL_BIG = {
		Ring = NumberRange.new(1, 1),
		Pool = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Rise = NumberRange.new(20, 26),
		Shade = NumberRange.new(7, 9),
		Glints = NumberRange.new(14, 18),
	},
	HEAL_SMALL = {
		Ring = NumberRange.new(1, 1),
		Rise = NumberRange.new(4, 6),
		Shade = NumberRange.new(1, 2),
		Glints = NumberRange.new(3, 4),
	},
	HEART_BIG = 1.7,
	HEART_SMALL = 0.7,
	HEART_EVERY = 1.2,
	-- The midnight on the eyes within NIGHT_NEAR of a rider (none past NIGHT_REACH), eased in and out at NIGHT_RATE.
	NIGHT_NEAR = 70,
	NIGHT_REACH = 160,
	NIGHT_RATE = 4,
	NIGHT_TINT = Color3.fromRGB(222, 214, 255),
	NIGHT_BRIGHTNESS = -0.05,
	NIGHT_CONTRAST = 0.1,
	NIGHT_SATURATION = 0.08,
})

-- What a seated body is drawn with this frame (BodyPoseController.SeatOf): the hover's frame it is carried in (in the
-- root's space), its chest's lean (+ back), its head's nod (+ up) and turn (+ to its left), each thigh's lift on top of
-- the seat's (1 the right, 2 the left), and how far its hands are on the stick (0 to 1) and where (the world's, with the
-- stick's up).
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
	Ride: string?,
}

local SEAT_PIVOT = CFrame.new(0, -Tune.SEAT_DOWN, 0)
local UNSEAT_PIVOT = SEAT_PIVOT:Inverse()

-- Seated: welded under her body. Coming: flying to her body. Waiting: her body is gone with no down. Thrown: tumbling
-- off a body that went down. Lying: on the floor, settling, then still.
type TMode = "Seated" | "Coming" | "Waiting" | "Thrown" | "Lying"

-- One Witch's broom: its model and pieces, what it is under, and what it is doing.
type TBroom = {
	Owner: any,
	Model: Model,
	Body: BasePart,
	-- Its seat on a root, in the root's space, its joint there while Seated and the seat last written to it. Both of
	-- its joints are Motor6Ds moved by their Transform, their C0 and C1 at rest: the seat and the charm move every
	-- frame, and a C0 write solves the whole body again (performance/18). They live outside the body (witchFx.Folder, a
	-- stage's worn folder), where no Animator writes a Transform.
	SeatC0: CFrame,
	Weld: Motor6D?,
	SeatWritten: CFrame?,
	-- How far its rider's own first person has it moved (ownRide), nil for not at all.
	Shift: CFrame?,
	-- Half its length along its X and half its thickness, and its brush's end (in its own space).
	Half: number,
	Thick: number,
	Brush: Vector3,
	-- The body it is under or flying to, and its parts.
	Character: Model?,
	Root: BasePart?,
	Head: BasePart?,
	Mode: TMode,
	-- Told OnSeat for its character.
	IsSeated: boolean,
	-- The charm, its joint (about its pivot), its rest in the body's space, its swing along the stick and across it and
	-- how fast each goes, and the broom's last place, way and push (smoothed, the world's).
	Charm: BasePart?,
	CharmWeld: Motor6D?,
	CharmRest: CFrame,
	Swing: number,
	SwingVelocity: number,
	Sway: number,
	SwayVelocity: number,
	LastBodyAt: Vector3,
	BodyVelocity: Vector3,
	BodyAccel: Vector3,
	Hands: { witchFx.TRider },
	Shed: witchFx.TRider?,
	Sputter: witchFx.TRider?,
	Idle: witchFx.TRider?,
	-- The hover (all in the root's space): how far it is in, its lift, pitch and roll springs, what drives them, its own
	-- clock and the frame it last worked out (Frame, on `time()` FrameAt).
	Share: number,
	Lift: number,
	LiftVelocity: number,
	Pitch: number,
	PitchVelocity: number,
	Roll: number,
	RollVelocity: number,
	LastAt: Vector3?,
	Velocity: Vector3,
	LastFlat: Vector3,
	Accel: Vector3,
	LastYaw: number,
	YawRate: number,
	IsAirborne: boolean,
	FallSpeed: number,
	-- This time off the floor began with a hop.
	HasHopped: boolean,
	HopAt: number,
	Phase: number,
	Clock: number,
	HoverClock: number,
	Frame: CFrame,
	FrameAt: number,
	-- Her body on it: the legs' turn under her (BodyPoseController's, which the broom takes too), her legs' springs,
	-- her head's look (where it is going, when it next changes), the next shift in the seat, how idle she is and how
	-- far her hands are on the stick; and the pose handed out, one table kept.
	LegTurn: number,
	Kicks: { number },
	KickVelocities: { number },
	Look: number,
	LookVelocity: number,
	LookWant: number,
	LookTip: number,
	LookAt: number,
	ShiftAt: number,
	IdleShare: number,
	IsHolding: boolean,
	HandsShare: number,
	Pose: TSeatPose,
	-- Out of the weld: where it is, its way and spin, how often it has hit the floor, the floor's height (and where it
	-- was looked for), when it was thrown; lying, how it lies, from where it settles and when, and its skid.
	At: CFrame,
	Fly: Vector3,
	Spin: Vector3,
	Bounces: number,
	FloorY: number,
	FloorLook: Vector3,
	ThrownAt: number,
	Rest: CFrame,
	SettleFrom: CFrame,
	SettleAt: number,
	Skid: Vector3,
	SkidAt: Vector3,
	DustAt: number,
	IsStill: boolean,
	-- Coming: from where, when, over how long, and whether she is already sitting.
	ComeFrom: CFrame,
	ComeAt: number,
	ComeSeconds: number,
	-- On a stage (Stage): seated for good, nothing thrown or sounded.
	IsStaged: boolean,
	-- Midnight Ride: its clock (os.clock), where it took off, what it sheds, and whether it tints the night (a show's
	-- ride, behind glass, does not).
	IsRiding: boolean,
	IsNightless: boolean,
	FlyAt: number,
	EndsAt: number,
	From: Vector3,
	HasWaved: boolean,
	Rain: witchFx.TRider?,
	Trail: Trail?,
	Light: PointLight?,
}

local brooms: { [any]: TBroom } = {}
local heartAt: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
-- The same for healed structures, by their top (which never moves while one stands).
local mendHeartAt: { [Vector3]: number } = {}
local night: ColorCorrectionEffect? = nil
local nightShare = 0
local timeScale = 1
local random = Random.new()

-- Called as a ride's first pass leaves where she took off.
rideFx.OnWave = nil :: ((at: Vector3) -> ())?
-- Called as `character` sits astride her broom (true) or no longer does: the body's pose takes it (and its steps go
-- quiet).
rideFx.OnSeat = nil :: ((character: Model, isSeated: boolean) -> ())?
-- Called for each of the broom's sounds, `name` at `at`.
rideFx.OnCue = nil :: ((name: string, at: Vector3) -> ())?

local function partOf(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function cue(name: string, at: Vector3)
	local onCue = rideFx.OnCue
	if onCue then onCue(name, at) end
end

local function setSeated(entry: TBroom, isSeated: boolean)
	if entry.IsSeated == isSeated then return end
	entry.IsSeated = isSeated
	local character = entry.Character
	local onSeat = rideFx.OnSeat
	if character and onSeat then onSeat(character, isSeated) end
end

local function unride(rider: witchFx.TRider?, linger: number)
	if rider then witchFx.Unride(rider, linger) end
end

-- Her hands' sparkles on `character`'s arms, or none.
local function dressHands(entry: TBroom, character: Model?)
	for _, rider in entry.Hands do
		witchFx.Unride(rider, 0)
	end
	table.clear(entry.Hands)
	if not character then return end
	for _, name in { "Left Arm", "Right Arm" } do
		local arm = partOf(character, name)
		local rider = if arm then witchFx.Ride("Hands", arm, Vector3.new(0.8, 0.4, 0.8), CFrame.new(0, -1, 0)) else nil
		if rider then table.insert(entry.Hands, rider) end
	end
end

-- The broom's seat on its root this frame: the hover's frame and the legs' turn under her.
local function seatC0(entry: TBroom): CFrame
	return entry.Frame * CFrame.Angles(0, entry.LegTurn, 0) * entry.SeatC0
end

-- Moves a seated broom to this frame's seat.
local function placeSeat(entry: TBroom)
	local weld = entry.Weld
	if not weld then return end
	local shift = entry.Shift
	local seat = if shift then shift * seatC0(entry) else seatC0(entry)
	if seat == entry.SeatWritten then return end
	entry.SeatWritten = seat
	weld.Transform = seat
end

local function weldTo(entry: TBroom, root: BasePart)
	local body = entry.Body
	local weld = entry.Weld
	if not weld then
		local made = Instance.new("Motor6D")
		made.Part1 = body
		weld = made
		entry.Weld = made
	end
	local held = weld :: Motor6D
	held.Part0 = root
	local seat = seatC0(entry)
	held.Transform = seat
	entry.SeatWritten = seat
	body.Anchored = false
	held.Parent = body
end

-- Out of the weld, left where it is: from here code moves it.
local function unweld(entry: TBroom)
	local body = entry.Body
	local at = body.CFrame
	if entry.Weld then entry.Weld:Destroy() end
	entry.Weld = nil
	body.Anchored = true
	body.CFrame = at
	entry.At = at
end

local function endRide(entry: TBroom, linger: number)
	entry.IsRiding = false
	unride(entry.Rain, linger)
	entry.Rain = nil
	if entry.Trail then entry.Trail.Enabled = false end
	if entry.Light then entry.Light:Destroy() end
	entry.Light = nil
end

-- A broom for `owner`, standing at `at`, out of the weld; nil while the place lacks the model. Made in `stage` (a
-- ViewportFrame's world), it sheds nothing: what it would shed is drawn in the place's world.
local function newBroom(owner: any, at: CFrame, stage: Instance?): TBroom?
	local model = witchFx.Model("Broom")
	if not model then return nil end
	model:ScaleTo(Tune.SCALE)
	local body = partOf(model, "Body")
	if not body then
		model:Destroy()
		return nil
	end
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = part == body
		part.Massless = true
		-- Its own shadow under her is what shows it is off the floor.
		part.CastShadow = true
	end

	local seat = witchFx.Point(body, "Seat")
	local seatAt = if seat then seat.Position else Vector3.new(-0.55 * Tune.SCALE, 0.475 * Tune.SCALE, 0)
	local made: TBroom = {
		Owner = owner,
		Model = model,
		Body = body,
		SeatC0 = SEAT_PIVOT * CFrame.Angles(Tune.SEAT_TIP, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(
			-seatAt
		),
		Weld = nil,
		SeatWritten = nil,
		Half = body.Size.X / 2,
		Thick = body.Size.Y / 2,
		Brush = (witchFx.Point(body, "Trail") or CFrame.new(body.Size.X / 2, 0, 0)).Position,
		Character = nil,
		Root = nil,
		Head = nil,
		Mode = "Waiting",
		IsSeated = false,
		Charm = nil,
		CharmWeld = nil,
		CharmRest = CFrame.identity,
		Swing = 0,
		SwingVelocity = 0,
		Sway = 0,
		SwayVelocity = 0,
		LastBodyAt = at.Position,
		BodyVelocity = Vector3.zero,
		BodyAccel = Vector3.zero,
		Hands = {},
		Shed = nil,
		Sputter = nil,
		Idle = nil,
		Share = 0,
		Lift = 0,
		LiftVelocity = 0,
		Pitch = 0,
		PitchVelocity = 0,
		Roll = 0,
		RollVelocity = 0,
		LastAt = nil,
		Velocity = Vector3.zero,
		LastFlat = Vector3.zero,
		Accel = Vector3.zero,
		LastYaw = 0,
		YawRate = 0,
		IsAirborne = false,
		FallSpeed = 0,
		HasHopped = false,
		HopAt = -math.huge,
		Phase = random:NextNumber(0, TAU),
		Clock = 0,
		HoverClock = os.clock(),
		Frame = CFrame.identity,
		FrameAt = -1,
		LegTurn = 0,
		Kicks = { 0, 0 },
		KickVelocities = { 0, 0 },
		Look = 0,
		LookVelocity = 0,
		LookWant = 0,
		LookTip = 0,
		LookAt = os.clock() + random:NextNumber(Tune.LOOK_EVERY.Min, Tune.LOOK_EVERY.Max),
		ShiftAt = os.clock() + random:NextNumber(Tune.SHIFT_EVERY.Min, Tune.SHIFT_EVERY.Max),
		IdleShare = 1,
		IsHolding = false,
		HandsShare = 0,
		Pose = {
			Frame = CFrame.identity,
			Chest = 0,
			Nod = 0,
			Look = 0,
			Kicks = { 0, 0 },
			Hands = 0,
			RightHand = at.Position,
			LeftHand = at.Position,
			HandUp = UP,
			Ride = "BroomRide",
		},
		At = at,
		Fly = Vector3.zero,
		Spin = Vector3.zero,
		Bounces = 0,
		FloorY = at.Position.Y,
		FloorLook = at.Position,
		ThrownAt = -math.huge,
		Rest = CFrame.identity,
		SettleFrom = at,
		SettleAt = -math.huge,
		Skid = Vector3.zero,
		SkidAt = at.Position,
		DustAt = -math.huge,
		IsStill = true,
		ComeFrom = at,
		ComeAt = -math.huge,
		ComeSeconds = 1,
		IsStaged = stage ~= nil,
		IsRiding = false,
		IsNightless = false,
		FlyAt = 0,
		EndsAt = 0,
		From = Vector3.zero,
		HasWaved = true,
		Rain = nil,
		Trail = nil,
		Light = nil,
	}

	local charm = partOf(model, "Charm")
	if charm then
		local pivot = witchFx.Point(charm, "Pivot") or CFrame.identity
		made.Charm = charm
		made.CharmRest = body.CFrame:ToObjectSpace(charm.CFrame)
		-- About its pivot: the swing is its Transform alone.
		local charmWeld = Instance.new("Motor6D")
		charmWeld.Part0 = body
		charmWeld.Part1 = charm
		charmWeld.C0 = made.CharmRest * pivot
		charmWeld.C1 = pivot
		charmWeld.Parent = charm
		made.CharmWeld = charmWeld
	end
	body.CFrame = at
	if stage then
		model.Parent = stage
		return made
	end
	model.Parent = witchFx.Folder()
	made.Shed = witchFx.Ride("Hover", body, Vector3.new(0.6, 0.6, 0.6), CFrame.new(made.Brush))
	return made
end

local function spring(
	position: number,
	velocity: number,
	target: number,
	frequency: number,
	damping: number,
	dt: number
): (number, number)
	local omega = frequency
	velocity += (omega * omega * (target - position) - 2 * damping * omega * velocity) * dt
	return position + velocity * dt, velocity
end

local function hop(entry: TBroom, now: number)
	entry.HopAt = now
	entry.PitchVelocity += Tune.HOP_PITCH
	entry.LiftVelocity += Tune.HOP_LIFT
	for index in entry.KickVelocities do
		entry.KickVelocities[index] += Tune.HOP_KICK
	end
	local brush = entry.Body.CFrame * entry.Brush
	witchFx.Burst("Hop", Tune.HOP, brush, -UP, 0.75)
	cue("BroomHop", brush)
end

local function land(entry: TBroom, now: number, fall: number)
	entry.HopAt = now
	local dip = math.clamp(fall * Tune.LAND_PER_SPEED, Tune.LAND_LEAST, Tune.LAND_MOST)
	entry.LiftVelocity -= dip
	entry.PitchVelocity -= dip * Tune.LAND_PITCH
	for index in entry.KickVelocities do
		entry.KickVelocities[index] += dip * Tune.LAND_KICK
	end
	local floor = witchFx.Floor(entry.Body.CFrame * entry.Brush)
	witchFx.Burst("Hop", Tune.LAND, floor, UP, 1)
	cue("BroomLand", floor)
end

-- The root's motion this frame (its way, push and turn, smoothed), and a hop or a landing off its own climb and fall,
-- not the Humanoid's state, which only the local body has. Flying, the ride's own climb is neither.
local function readMotion(entry: TBroom, root: BasePart, dt: number, now: number)
	local at = root.Position
	local last = entry.LastAt or at
	entry.LastAt = at
	entry.Velocity = entry.Velocity:Lerp((at - last) / dt, 1 - math.exp(-dt / Tune.VELOCITY_SMOOTHING))
	local velocity = entry.Velocity
	local flat = velocity * FLAT
	entry.Accel = entry.Accel:Lerp((flat - entry.LastFlat) / dt, 1 - math.exp(-dt / Tune.ACCEL_SMOOTHING))
	entry.LastFlat = flat
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local turned = (yaw - entry.LastYaw + math.pi) % TAU - math.pi
	entry.LastYaw = yaw
	entry.YawRate += (turned / dt - entry.YawRate) * (1 - math.exp(-dt * Tune.YAW_SMOOTHING))

	local isAirborne = math.abs(velocity.Y) > Tune.AIRBORNE_SPEED
	if isAirborne then entry.FallSpeed = math.max(entry.FallSpeed, -velocity.Y) end
	if not entry.IsRiding and not entry.IsStaged and entry.Mode == "Seated" and now - entry.HopAt > Tune.HOP_GAP then
		if velocity.Y > Tune.HOP_SPEED and not entry.HasHopped then
			entry.HasHopped = true
			hop(entry, now)
		elseif not isAirborne and entry.IsAirborne and entry.FallSpeed > Tune.LAND_SPEED then
			land(entry, now, entry.FallSpeed)
		end
	end
	if not isAirborne then
		entry.FallSpeed = 0
		entry.HasHopped = false
	end
	entry.IsAirborne = isAirborne
end

-- The broom's tilt and lift springs, and the hover's frame from them (about the seat). Forward is -Z, right +X; a
-- roll of + tips her left, a pitch of + lifts the tip.
local function tilt(entry: TBroom, cframe: CFrame, dt: number)
	local velocity = entry.Velocity
	local localVelocity = cframe:VectorToObjectSpace(velocity * FLAT)
	local localAccel = cframe:VectorToObjectSpace(entry.Accel)
	local clock = entry.Clock
	local bank = if entry.IsRiding then Tune.RIDE_BANK else 1
	local roll = math.clamp(
		entry.YawRate * Tune.BANK_YAW
			- math.clamp(localAccel.X / Tune.ACCEL_REFERENCE, -1, 1) * Tune.BANK_ACCEL
			- math.clamp(localVelocity.X / Tune.SPEED_REFERENCE, -1, 1) * Tune.BANK_SPEED,
		-Tune.BANK_MAX,
		Tune.BANK_MAX
	) * bank + math.sin(clock * TAU * Tune.SWAY_ROLL_RATE + entry.Phase) * Tune.SWAY_ROLL
	local pitch = math.clamp(velocity.Y * Tune.PITCH_CLIMB, -Tune.PITCH_DIVE_MOST, Tune.PITCH_CLIMB_MOST)
		+ math.clamp(localAccel.Z / Tune.ACCEL_REFERENCE, -1, 1) * Tune.PITCH_ACCEL
		+ math.clamp(localVelocity.Z / Tune.SPEED_REFERENCE, -1, 1) * Tune.PITCH_SPEED
		+ math.sin(clock * TAU * Tune.SWAY_PITCH_RATE + entry.Phase * 1.7) * Tune.SWAY_PITCH
	entry.Roll, entry.RollVelocity =
		spring(entry.Roll, entry.RollVelocity, roll, Tune.TILT_FREQUENCY, Tune.TILT_DAMPING, dt)
	entry.Pitch, entry.PitchVelocity =
		spring(entry.Pitch, entry.PitchVelocity, pitch, Tune.TILT_FREQUENCY, Tune.TILT_DAMPING, dt)
	entry.Lift, entry.LiftVelocity =
		spring(entry.Lift, entry.LiftVelocity, 0, Tune.LIFT_FREQUENCY, Tune.LIFT_DAMPING, dt)
	entry.Roll = math.clamp(entry.Roll, -Tune.TILT_MOST, Tune.TILT_MOST)
	entry.Pitch = math.clamp(entry.Pitch, -Tune.TILT_MOST, Tune.TILT_MOST)

	local want = if entry.Mode == "Seated" or entry.IsSeated then 1 else 0
	entry.Share += (want - entry.Share) * (1 - math.exp(-Tune.SHARE_RATE * dt))
	local share = entry.Share
	local lift = Tune.HOVER_LIFT + math.sin(clock * TAU * Tune.BOB_RATE + entry.Phase) * Tune.BOB + entry.Lift
	entry.Frame = CFrame.new(0, lift * share, 0)
		* SEAT_PIVOT
		* CFrame.Angles(entry.Pitch * share, 0, 0)
		* CFrame.Angles(0, 0, entry.Roll * share)
		* UNSEAT_PIVOT
end

-- Her body's own idle on it: her hands to the stick while they hold nothing, her legs swinging together and swept
-- back as she goes, a look round now and then, a shift in the seat.
local function idleBody(entry: TBroom, dt: number, now: number)
	entry.HandsShare += ((if entry.IsHolding then 0 else 1) - entry.HandsShare) * (1 - math.exp(-Tune.HANDS_RATE * dt))
	local speedShare = math.clamp((entry.Velocity * FLAT).Magnitude / Tune.SPEED_REFERENCE, 0, 1)
	local idleWant = if entry.IsRiding or entry.IsAirborne then 0 else 1 - speedShare
	entry.IdleShare += (idleWant - entry.IdleShare) * (1 - math.exp(-Tune.IDLE_RATE * dt))
	local idle = entry.IdleShare
	for index, kick in entry.Kicks do
		local swing = math.sin(entry.Clock * TAU * Tune.KICK_RATE + entry.Phase - (index - 1) * Tune.KICK_LAG)
				* Tune.KICK
				* idle
			- Tune.SWEEP * speedShare
		entry.Kicks[index], entry.KickVelocities[index] =
			spring(kick, entry.KickVelocities[index], swing, Tune.KICK_FREQUENCY, Tune.KICK_DAMPING, dt)
	end

	if now >= entry.LookAt then
		local isLooking = entry.LookWant == 0 and idle > 0.6
		entry.LookWant = if isLooking then random:NextNumber(-1, 1) * Tune.LOOK else 0
		entry.LookTip = if isLooking then random:NextNumber(-0.3, 1) * Tune.LOOK_TIP else 0
		local wait = if isLooking then Tune.LOOK_HOLD else Tune.LOOK_EVERY
		entry.LookAt = now + random:NextNumber(wait.Min, wait.Max)
	end
	entry.Look, entry.LookVelocity =
		spring(entry.Look, entry.LookVelocity, entry.LookWant * idle, Tune.LOOK_FREQUENCY, Tune.LOOK_DAMPING, dt)

	if now < entry.ShiftAt then return end
	entry.ShiftAt = now + random:NextNumber(Tune.SHIFT_EVERY.Min, Tune.SHIFT_EVERY.Max)
	if idle <= 0.6 then return end
	entry.LiftVelocity += Tune.SHIFT_LIFT
	entry.RollVelocity += Tune.SHIFT_ROLL * (if random:NextNumber() < 0.5 then -1 else 1)
	for index in entry.KickVelocities do
		entry.KickVelocities[index] += Tune.HOP_KICK * 0.4
	end
end

-- The pose handed to her body (one table, rewritten), all eased in with the seat, and the stick where the broom is
-- drawn this frame for her hands.
local function writePose(entry: TBroom, cframe: CFrame)
	local pose = entry.Pose
	local share = entry.Share
	local hands = entry.HandsShare
	local breath = math.sin(entry.Clock * TAU * Tune.BREATH_RATE) * Tune.BREATH
	pose.Frame = entry.Frame
	pose.Chest = (Tune.HOLD_CHEST * hands + breath) * share
	pose.Nod = (Tune.HOLD_NOD * hands + entry.LookTip * entry.IdleShare) * share
	pose.Look = entry.Look * share
	pose.Kicks[1] = entry.Kicks[1] * share
	pose.Kicks[2] = entry.Kicks[2] * share
	pose.Hands = hands * share
	local stick = cframe * seatC0(entry)
	pose.RightHand = stick * Tune.RIGHT_HAND
	pose.LeftHand = stick * Tune.LEFT_HAND
	pose.HandUp = stick.UpVector
end

-- The hover and her body on it this frame, worked out once a frame whoever asks first (keyed on `time()`): the body's
-- pose and the broom's weld are both written from it, whatever order RunService fires them in.
local function stepHover(entry: TBroom)
	local frameId = time()
	if entry.FrameAt == frameId then return end
	entry.FrameAt = frameId
	local now = os.clock()
	local dt = math.clamp(now - entry.HoverClock, MIN_DT, MAX_DT) * timeScale
	entry.HoverClock = now
	local root = entry.Root
	if not root or dt <= 0 then return end

	readMotion(entry, root, dt, now)
	entry.Clock += dt
	local cframe = root.CFrame
	tilt(entry, cframe, dt)
	idleBody(entry, dt, now)
	writePose(entry, cframe)
end

-- What `character`'s seated body is drawn with this frame (BodyPoseController.SeatOf): its legs turned `legTurn`
-- radians under it (+ to its left), which the broom is turned with too, so a walk's turn reads at once as it does on
-- foot; `isHolding` a tool, its hands leave the stick. nil for a body not on its broom. The broom's weld is written
-- here, in the same frame as the body.
function rideFx.SeatPose(character: Model, legTurn: number, isHolding: boolean?): TSeatPose?
	for _, entry in brooms do
		if entry.Character ~= character then continue end
		if entry.Mode ~= "Seated" and entry.Mode ~= "Coming" then return nil end
		entry.LegTurn = legTurn
		entry.IsHolding = isHolding == true
		entry.Shift = ownRide.Shift(character)
		stepHover(entry)
		placeSeat(entry)
		return entry.Pose
	end
	return nil
end

-- The broom flies to `character` from where it is: woken off the floor, or summoned in a puff beside her.
local function come(entry: TBroom, character: Model, isSummoned: boolean)
	local root = partOf(character, "HumanoidRootPart")
	if not root then return end
	local body = entry.Body
	if entry.Mode == "Seated" then unweld(entry) end
	setSeated(entry, false)
	entry.Character = character
	entry.Root = root
	entry.Head = partOf(character, "Head")
	entry.Mode = "Coming"
	entry.IsStill = false
	entry.LastAt = nil
	entry.Velocity = Vector3.zero
	entry.LastFlat = Vector3.zero
	entry.Accel = Vector3.zero
	local look = root.CFrame.LookVector
	entry.LastYaw = math.atan2(-look.X, -look.Z)
	entry.YawRate = 0
	entry.Share = 0
	dressHands(entry, character)
	unride(entry.Sputter, 1.2)
	entry.Sputter = nil
	unride(entry.Idle, 1)
	entry.Idle = nil

	local now = os.clock()
	if isSummoned then
		local at = root.CFrame * CFrame.new(Tune.SUMMON_AT)
		body.CFrame = at * CFrame.Angles(0, math.pi / 2, 0)
		witchFx.Burst("Poof", Tune.POOF, at.Position, UP, 0.35)
		cue("BroomSummon", at.Position)
	else
		local charm = entry.Charm
		local at = if charm then charm.Position else body.Position
		witchFx.Burst("Wake", Tune.WAKE, at, UP, 1)
		witchFx.Flash(at, 0.5)
		cue("BroomWake", at)
	end
	entry.At = body.CFrame
	entry.ComeFrom = body.CFrame
	entry.ComeAt = now
	local distance = (body.Position - root.Position).Magnitude
	entry.ComeSeconds = math.min(Tune.COME_SECONDS + distance * Tune.COME_PER_STUD, Tune.COME_MOST)
end

local function arrive(entry: TBroom)
	local root = entry.Root
	if not root then return end
	entry.Mode = "Seated"
	setSeated(entry, true)
	stepHover(entry)
	weldTo(entry, root)
	entry.LiftVelocity += Tune.CATCH_DIP
	entry.PitchVelocity += Tune.CATCH_PITCH
	local seat = root.CFrame * entry.Frame * SEAT_PIVOT
	witchFx.Burst("Hop", Tune.LAND, seat.Position, UP, 0.75)
	if entry.Head then witchFx.Heart(entry.Head, Tune.CATCH_HEART) end
	cue("BroomCatch", seat.Position)
end

-- `owner`'s broom under `character` (a Witch's body, up and shown), or (nil) her body is gone for now. A broom is
-- made on her first body, summoned beside her; a later body calls it back from wherever it lies.
function rideFx.Wear(owner: any, character: Model?)
	local entry = brooms[owner]
	if not entry then
		if not character then return end
		local root = partOf(character, "HumanoidRootPart")
		if not root then return end
		-- A place that lacks the model gets one on a later call.
		local made = newBroom(owner, root.CFrame)
		if not made then return end
		brooms[owner] = made
		come(made, character, true)
		return
	end
	if character == entry.Character then return end
	if not character then
		if entry.Mode ~= "Seated" and entry.Mode ~= "Coming" then return end
		unweld(entry)
		setSeated(entry, false)
		endRide(entry, 0.6)
		dressHands(entry, nil)
		entry.Character = nil
		entry.Root = nil
		entry.Head = nil
		entry.Mode = "Waiting"
		return
	end

	local root = partOf(character, "HumanoidRootPart")
	local isFar = not root or (root.Position - entry.Body.Position).Magnitude > Tune.SUMMON_PAST
	if isFar then
		witchFx.Burst("Poof", Tune.POOF, entry.Body.Position, UP, 0.5)
		if entry.Mode == "Seated" then unweld(entry) end
	end
	come(entry, character, isFar)
end

-- A broom seated under `character` at once, a copy of an avatar standing on a stage (a ViewportFrame's world), made
-- in `folder` (the copy's own, so it goes with it): its hover and her seat on it play as under a body in the world, with
-- nothing shed, thrown or sounded. The copy is posed by BodyPoseController (Adopt) to sit on it.
function rideFx.Stage(character: Model, folder: Instance)
	local root = partOf(character, "HumanoidRootPart")
	if not root or brooms[character] then return end
	local entry = newBroom(character, root.CFrame, folder)
	if not entry then return end
	brooms[character] = entry
	entry.Character = character
	entry.Root = root
	entry.Head = partOf(character, "Head")
	entry.Mode = "Seated"
	-- Its hover is first worked out once the stage has stood the copy where it is drawn: worked out here, the move
	-- there would read as a flight.
	weldTo(entry, root)
	setSeated(entry, true)
	-- Seated from its first frame: the stage stands the copy where its hover puts it (HoverOf).
	entry.Share = 1
	character.Destroying:Once(function()
		if brooms[character] == entry then brooms[character] = nil end
		setSeated(entry, false)
	end)
end

-- Whether `character` sits on a broom, or one is on its way to them.
function rideFx.IsRidden(character: Model): boolean
	for _, entry in brooms do
		if entry.Character == character and (entry.Mode == "Seated" or entry.Mode == "Coming") then return true end
	end
	return false
end

-- How high the broom seated under `character` (a stage's copy, rideFx.Stage) lifts it at rest at the lowest of its bob
-- (studs), 0 for none.
function rideFx.HoverOf(character: Model): number
	local entry = brooms[character]
	return if entry and entry.Mode == "Seated" then Tune.HOVER_LIFT - Tune.BOB else 0
end

-- `owner` is no Witch now: her broom goes in a puff.
function rideFx.Unwear(owner: any)
	local entry = brooms[owner]
	if not entry then return end
	brooms[owner] = nil
	setSeated(entry, false)
	local at = entry.Body.Position
	witchFx.Burst("Poof", Tune.POOF, at, UP, 0.5)
	cue("BroomGone", at)
	endRide(entry, 0)
	dressHands(entry, nil)
	unride(entry.Shed, 0)
	unride(entry.Sputter, 0)
	unride(entry.Idle, 0)
	entry.Model:Destroy()
end

-- How `owner`'s broom moves while she sits on it on foot (for its sounds): the broom's part and its flat speed (studs a
-- second) as its hover last read it (smoothed). The part is nil when she is not so on it: riding, thrown, lying,
-- coming, on a stage, gone.
function rideFx.Motion(owner: any): (BasePart?, number)
	local entry = brooms[owner]
	if not entry or entry.Mode ~= "Seated" or entry.IsRiding or entry.IsStaged then return nil, 0 end

	return entry.Body, (entry.Velocity * FLAT).Magnitude
end

-- `owner`'s body went down: the broom is kicked out from under her, tumbles, sputtering, clatters onto the floor and
-- lies there.
function rideFx.Throw(owner: any)
	local entry = brooms[owner]
	if not entry or entry.Mode == "Thrown" or entry.Mode == "Lying" then return end
	local root = entry.Root
	if entry.Mode == "Seated" then unweld(entry) end
	setSeated(entry, false)
	endRide(entry, 0.8)
	dressHands(entry, nil)
	local body = entry.Body
	entry.At = body.CFrame
	entry.Mode = "Thrown"
	entry.IsStill = false
	entry.Character = nil
	entry.Root = nil
	entry.Head = nil
	entry.Bounces = 0
	entry.ThrownAt = os.clock()

	local ahead = (if root then root.CFrame.LookVector else -body.CFrame.LookVector) * FLAT
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else -Vector3.zAxis
	local side = ahead:Cross(UP)
	entry.Fly = entry.Velocity * FLAT * Tune.THROW_CARRY
		+ ahead * Tune.THROW_AHEAD
		+ side * random:NextNumber(-1, 1) * Tune.THROW_SIDE
		+ UP * Tune.THROW_UP
	entry.Spin = side * random:NextNumber(Tune.THROW_FLIP.Min, Tune.THROW_FLIP.Max)
		+ body.CFrame.RightVector * random:NextNumber(Tune.THROW_ROLL.Min, Tune.THROW_ROLL.Max)
	local floor = if root then witchFx.Floor(root.Position) else witchFx.Floor(body.Position)
	entry.FloorY = floor.Y
	entry.FloorLook = body.Position
	entry.SwingVelocity += Tune.CHARM_KNOCK

	local seat = body.Position
	witchFx.Burst("Buck", Tune.BUCK, seat, UP, 1)
	witchFx.Flash(seat, 0.7)
	cue("BroomBuck", seat)
	entry.Sputter = witchFx.Ride("Sputter", body, Vector3.new(0.6, 0.6, 0.6), CFrame.new(entry.Brush))
end

-- Laid down on its side, the way it points kept, skidding on from where it last hit the floor.
local function settle(entry: TBroom, position: Vector3, rotation: CFrame, fly: Vector3)
	local along = rotation.RightVector * FLAT
	along = if along.Magnitude > 0.1 then along.Unit else Vector3.xAxis
	-- Its X along the floor and its Z up: its charm, hanging along its -Y, lies flat beside it.
	entry.Rest = CFrame.fromMatrix(Vector3.zero, along, UP:Cross(along)) * CFrame.Angles(0, Tune.LIE_TIP, 0)
	entry.SettleFrom = CFrame.new(position) * rotation
	entry.SettleAt = os.clock()
	entry.Skid = fly * FLAT
	entry.SkidAt = Vector3.new(position.X, entry.FloorY + entry.Thick, position.Z)
	entry.Mode = "Lying"
end

local function stepThrown(entry: TBroom, dt: number, now: number)
	local fly = entry.Fly - UP * Tune.GRAVITY * dt
	local position = entry.At.Position + fly * dt
	local rotation = entry.At.Rotation
	local spin = entry.Spin
	local speed = spin.Magnitude
	if speed > 1e-3 then rotation = CFrame.fromAxisAngle(spin / speed, speed * dt) * rotation end
	if ((position - entry.FloorLook) * FLAT).Magnitude > 1 then
		local floor = witchFx.Floor(position + UP * 2)
		-- Over no floor at all, the last one found.
		if floor ~= position + UP * 2 then entry.FloorY = floor.Y end
		entry.FloorLook = position
	end

	-- Its lowest point: the lower of its two ends, a half thickness under it.
	local reach = rotation.RightVector * entry.Half
	local lowerEnd = if reach.Y < 0 then reach else -reach
	local lowest = position.Y + lowerEnd.Y - entry.Thick
	if lowest < entry.FloorY and fly.Y < 0 then
		position += UP * (entry.FloorY - lowest)
		entry.Bounces += 1
		local contact = position + lowerEnd - UP * entry.Thick
		local size = if entry.Bounces == 1 then 1 else Tune.CLATTER_SECOND
		witchFx.Burst("Clatter", Tune.CLATTER, contact, UP, size)
		cue("BroomClatter", contact)
		entry.SwingVelocity += random:NextNumber(-Tune.CHARM_KNOCK, Tune.CHARM_KNOCK)
		-- The end that hits is stopped: the rest of it goes on over it.
		local over = lowerEnd:Cross(UP)
		local flip = if over.Magnitude > 1e-3 then over.Unit * -fly.Y * 0.15 else Vector3.zero
		fly = Vector3.new(fly.X * Tune.BOUNCE_ALONG, -fly.Y * Tune.BOUNCE_UP, fly.Z * Tune.BOUNCE_ALONG)
		spin = spin * Tune.BOUNCE_SPIN + flip
		if entry.Bounces >= Tune.BOUNCES or fly.Y < Tune.REST_SPEED then
			entry.Spin = spin
			settle(entry, position, rotation, fly)
			return
		end
	end
	entry.Fly = fly
	entry.Spin = spin
	entry.At = CFrame.new(position) * rotation
	entry.Body.CFrame = entry.At

	local sputter = entry.Sputter
	local since = now - entry.ThrownAt
	if sputter and since < Tune.SPUTTER_SECONDS and math.sin(since * TAU * Tune.SPUTTER_BEAT) > 0 then
		witchFx.Feed(sputter, "Sparks", Tune.SPUTTER_RATE, dt)
		witchFx.Feed(sputter, "Straws", Tune.SPUTTER_RATE * 0.15, dt)
		witchFx.Feed(sputter, "Smoke", Tune.SPUTTER_RATE * 0.25, dt)
	end
end

local function stepLying(entry: TBroom, dt: number, now: number)
	if entry.IsStill then
		local idle = entry.Idle
		if idle then witchFx.Feed(idle, "Motes", Tune.LIE_MOTES, dt) end
		return
	end
	local share = math.min((now - entry.SettleAt) / Tune.SETTLE, 1)
	entry.SkidAt += entry.Skid * dt
	entry.Skid *= math.exp(-Tune.SKID_FRICTION * dt)
	local eased = 1 - (1 - share) ^ 3
	local bounce = math.sin(math.pi * share) * Tune.SETTLE_HOP
	local rotation = entry.SettleFrom.Rotation:Lerp(entry.Rest, eased)
	local from = entry.SettleFrom.Position
	local at = entry.SkidAt
	local position = Vector3.new(at.X, from.Y + (at.Y - from.Y) * eased + bounce, at.Z)
	entry.At = CFrame.new(position) * rotation
	entry.Body.CFrame = entry.At

	local skid = entry.Skid.Magnitude
	if skid > Tune.DUST_SPEED and now - entry.DustAt > Tune.DUST_EVERY then
		entry.DustAt = now
		local brush = entry.At * entry.Brush
		witchFx.Burst(
			"DustFlat",
			{ Dust = NumberRange.new(1, 1) },
			Vector3.new(brush.X, entry.FloorY, brush.Z),
			entry.Skid.Unit,
			0.5
		)
	end
	if share < 1 or skid > 0.2 then return end
	entry.IsStill = true
	unride(entry.Sputter, 1.2)
	entry.Sputter = nil
	local charm = entry.Charm
	entry.Idle = if charm then witchFx.Ride("Hands", charm, Vector3.new(0.4, 0.4, 0.4), CFrame.identity) else nil
end

-- A broom flying to her body: off the floor and righting itself, then on an arc onto her seat, which moves with her.
local function stepComing(entry: TBroom, dt: number, now: number)
	local root = entry.Root
	if not root or not root.Parent then
		rideFx.Wear(entry.Owner, nil)
		return
	end
	local t = (now - entry.ComeAt) / entry.ComeSeconds
	if not entry.IsSeated and (1 - t) * entry.ComeSeconds <= Tune.SEAT_LEAD then setSeated(entry, true) end
	stepHover(entry)
	if t >= 1 then
		arrive(entry)
		return
	end

	local goal = root.CFrame * seatC0(entry)
	local e = t * t * (3 - 2 * t)
	local from = entry.ComeFrom.Position
	local over = from + UP * Tune.WAKE_HOP * 2
	local onto = goal.Position + UP * Tune.COME_ARC
	local u = 1 - e
	local position = from * (u * u * u) + over * (3 * u * u * e) + onto * (3 * u * e * e) + goal.Position * (e * e * e)
	local rotation = entry.ComeFrom.Rotation:Lerp(goal.Rotation, math.min(e * 1.4, 1))
		* CFrame.Angles(Tune.COME_TWIRL * (1 - e), 0, 0)
	entry.At = CFrame.new(position) * rotation
	entry.Body.CFrame = entry.At
	local shed = entry.Shed
	if shed then witchFx.Feed(shed, "Sparks", Tune.COMING_SPARKS, dt) end
end

-- `character` takes off on her broom for a ride of `seconds` once up (WitchCore.Ride.MOUNT from now): it crouches and
-- climbs. `isNightless`: the eyes near it are not tinted midnight (a shop show's ride, which stays behind its glass).
function rideFx.Mount(character: Model, seconds: number, isNightless: boolean?)
	local entry: TBroom? = nil
	for _, broom in brooms do
		if broom.Character == character then entry = broom end
	end
	if not entry then return end
	if entry.Mode == "Coming" then arrive(entry) end
	if entry.Mode ~= "Seated" then return end
	local root = entry.Root
	if not root then return end
	local now = os.clock()
	entry.IsRiding = true
	entry.IsNightless = isNightless == true
	entry.FlyAt = now + RideTune.MOUNT
	entry.EndsAt = entry.FlyAt + seconds
	entry.From = witchFx.Floor(root.Position)
	entry.HasWaved = false
	entry.LiftVelocity += Tune.RISE_DIP
	entry.PitchVelocity += Tune.RISE_PITCH
	witchFx.Burst("Mount", Tune.MOUNT, entry.From, UP, 1)
	witchFx.Flash(entry.From, 0.9)

	local body = entry.Body
	local trailAt = entry.Brush
	unride(entry.Rain, 0)
	entry.Rain = witchFx.Ride("Rain", body, Vector3.new(1, 1, 1), CFrame.new(trailAt))
	if not entry.Trail then
		entry.Trail =
			witchFx.Ribbon("RideTrail", body, trailAt + Vector3.new(0, 0.45, 0), trailAt - Vector3.new(0, 0.45, 0))
	end
	if entry.Trail then entry.Trail.Enabled = true end
	if entry.Light then entry.Light:Destroy() end
	local light = Instance.new("PointLight")
	light.Color = witchFx.ROSE
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = Tune.LIGHT_BRIGHTNESS
	light.Shadows = false
	light.Parent = body
	entry.Light = light
end

-- `character`'s ride is over: she comes down onto the floor, still on her broom.
function rideFx.Dismount(character: Model)
	for _, entry in brooms do
		if entry.Character ~= character or not entry.IsRiding then continue end
		endRide(entry, 1.2)
		entry.LiftVelocity += Tune.RIDE_LAND_DIP
		local root = entry.Root
		if not root then return end
		local floor = witchFx.Floor(root.Position)
		witchFx.Burst("Dismount", Tune.DISMOUNT, floor, UP, 1)
		witchFx.Flash(floor, 0.6)
		return
	end
end

-- Teammates (their roots) healed by a ride: `isFull`, its first pass reaching them (a column of light and a big
-- heart); else its sparks (a glow, and now and then a small heart).
function rideFx.Healed(roots: { BasePart }, isFull: boolean)
	local now = os.clock()
	for _, root in roots do
		local model = root.Parent
		local head = if model then model:FindFirstChild("Head") else nil
		local over = if head and head:IsA("BasePart") then head else root
		if isFull then
			witchFx.OnBody("HealBig", root, CFrame.new(0, -2.8, 0), Tune.HEAL_BIG, 1.6)
			witchFx.Heart(over, Tune.HEART_BIG)
			witchFx.Flash(root.Position, 0.8)
			heartAt[root] = now
			continue
		end
		witchFx.OnBody("HealSmall", root, CFrame.new(0, -2.8, 0), Tune.HEAL_SMALL, 1)
		if now - (heartAt[root] or -math.huge) < Tune.HEART_EVERY then continue end
		heartAt[root] = now
		witchFx.Heart(over, Tune.HEART_SMALL)
	end
end

-- Structures healed (the top of each): by the first pass, to full (`isFull`), the big heal on the floor under each and
-- the big heart over it; by the sparks, a small glow and now and then a small heart.
function rideFx.Mended(tops: { Vector3 }, isFull: boolean)
	local now = os.clock()
	for _, top in tops do
		if isFull then
			witchFx.Mend("HealBig", Tune.HEAL_BIG, top, Tune.HEART_BIG)
			witchFx.Flash(top, 0.8)
			mendHeartAt[top] = now
			continue
		end
		local isHeart = now - (mendHeartAt[top] or -math.huge) >= Tune.HEART_EVERY
		if isHeart then mendHeartAt[top] = now end
		witchFx.Mend("HealSmall", Tune.HEAL_SMALL, top, if isHeart then Tune.HEART_SMALL else nil)
	end
end

-- The charm hangs on its cord as a pendulum: toward the world's down less the broom's push (in the broom's own space,
-- so a tilt of the broom is taken back), along the stick and across it; lying, flopped over beside it. `dt` is real
-- seconds (what the broom moved over), `fed` the match's.
local function stepCharm(entry: TBroom, dt: number, fed: number)
	local weld = entry.CharmWeld
	if not weld or dt <= 0 or fed <= 0 then return end
	local body = entry.Body
	local cframe = body.CFrame
	local at = cframe.Position
	local moved = at - entry.LastBodyAt
	entry.LastBodyAt = at
	if moved.Magnitude > Tune.CHARM_TELEPORT then
		entry.BodyVelocity = Vector3.zero
		entry.BodyAccel = Vector3.zero
		return
	end
	local smooth = 1 - math.exp(-dt / Tune.CHARM_SMOOTHING)
	local velocity = entry.BodyVelocity:Lerp(moved / dt, smooth)
	entry.BodyAccel = entry.BodyAccel:Lerp((velocity - entry.BodyVelocity) / dt, smooth)
	entry.BodyVelocity = velocity

	local swing, sway = 0, Tune.CHARM_DROOP
	if entry.Mode ~= "Lying" then
		local push = entry.BodyAccel
		local pushMost = Tune.CHARM_GRAVITY * Tune.CHARM_PUSH_MOST
		if push.Magnitude > pushMost then push = push.Unit * pushMost end
		local hang = cframe:VectorToObjectSpace(-UP * Tune.CHARM_GRAVITY - push)
		local most = Tune.CHARM_MOST
		swing = math.clamp(math.atan2(hang.X, -hang.Y), -most, most)
		sway = math.clamp(math.atan2(-hang.Z, -hang.Y), -most, most)
	end
	local omega = TAU * Tune.CHARM_FREQUENCY
	entry.Swing, entry.SwingVelocity =
		spring(entry.Swing, entry.SwingVelocity, swing, omega, Tune.CHARM_DAMPING, math.min(fed, MAX_DT))
	entry.Sway, entry.SwayVelocity =
		spring(entry.Sway, entry.SwayVelocity, sway, omega, Tune.CHARM_DAMPING, math.min(fed, MAX_DT))
	local most = Tune.CHARM_MOST
	entry.Swing = math.clamp(entry.Swing, -most, most)
	entry.Sway = math.clamp(entry.Sway, -most, most)
	weld.Transform = CFrame.Angles(entry.Sway, 0, entry.Swing)
end

local function stepNight(dt: number, wanted: number)
	if wanted <= 0 and nightShare <= 0 then return end
	nightShare += (wanted - nightShare) * (1 - math.exp(-Tune.NIGHT_RATE * dt))
	if wanted <= 0 and nightShare < 0.01 then nightShare = 0 end
	local effect = night
	if not effect or not effect.Parent then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "WitchNight"
		made.Parent = Lighting
		effect = made
		night = made
	end
	local grade = effect :: ColorCorrectionEffect
	grade.Enabled = nightShare > 0
	grade.TintColor = Color3.new(1, 1, 1):Lerp(Tune.NIGHT_TINT, nightShare)
	grade.Brightness = Tune.NIGHT_BRIGHTNESS * nightShare
	grade.Contrast = Tune.NIGHT_CONTRAST * nightShare
	grade.Saturation = Tune.NIGHT_SATURATION * nightShare
end

-- A seated broom, one frame: its weld on the hover's frame, what its brush sheds, and its ride.
local function stepSeated(entry: TBroom, fed: number, now: number, eye: Vector3): number
	local root = entry.Root
	if not root or not root.Parent then
		rideFx.Wear(entry.Owner, nil)
		return 0
	end
	stepHover(entry)
	placeSeat(entry)
	local shed = entry.Shed
	if shed then
		local moving = math.min(entry.Velocity.Magnitude / Tune.SPEED_REFERENCE, Tune.SHED_MOST)
		witchFx.Feed(shed, "Sparks", Tune.SHED_SPARKS + Tune.SHED_SPARKS_MOVING * moving, fed)
		witchFx.Feed(shed, "Motes", Tune.SHED_MOTES + Tune.SHED_MOTES_MOVING * moving, fed)
	end
	if not entry.IsRiding then return 0 end

	if not entry.HasWaved and now >= entry.FlyAt then
		entry.HasWaved = true
		witchFx.Burst("Wave", Tune.WAVE, entry.From, UP, 1)
		witchFx.Shock(entry.From, 7)
		witchFx.Flash(entry.From, 1.2)
		local onWave = rideFx.OnWave
		if onWave then onWave(entry.From) end
	end
	local rain = entry.Rain
	if rain and now >= entry.FlyAt then
		witchFx.Feed(rain, "Sparks", Tune.RAIN_SPARKS, fed)
		witchFx.Feed(rain, "Hearts", Tune.RAIN_HEARTS, fed)
		witchFx.Feed(rain, "Night", Tune.RAIN_NIGHT, fed)
	end
	if entry.IsNightless or witchFx.Root() ~= Workspace then return 0 end
	local distance = (entry.Body.Position - eye).Magnitude
	return 1 - math.clamp((distance - Tune.NIGHT_NEAR) / (Tune.NIGHT_REACH - Tune.NIGHT_NEAR), 0, 1)
end

function rideFx.Step(dt: number, scale: number)
	witchFx.Step(scale)
	timeScale = scale
	local now = os.clock()
	local fed = dt * scale
	local eye = witchFx.Eye()
	local wanted = 0
	for owner, entry in brooms do
		if not entry.Model.Parent then
			brooms[owner] = nil
			continue
		end
		local mode = entry.Mode
		if mode == "Seated" then
			wanted = math.max(wanted, stepSeated(entry, fed, now, eye))
		elseif mode == "Coming" then
			stepComing(entry, fed, now)
		elseif mode == "Thrown" then
			stepThrown(entry, math.min(fed, MAX_DT), now)
		elseif mode == "Lying" then
			stepLying(entry, math.min(fed, MAX_DT), now)
		else
			local bob = math.sin(now * TAU * Tune.WAIT_BOB_RATE + entry.Phase) * Tune.WAIT_BOB
			entry.Body.CFrame = entry.At + UP * bob
		end
		stepCharm(entry, dt, fed)
		for _, rider in entry.Hands do
			witchFx.Feed(rider, "Sparks", Tune.HAND_SPARKS, fed)
			witchFx.Feed(rider, "Motes", Tune.HAND_MOTES, fed)
		end
	end
	stepNight(dt, wanted)
end

return rideFx
