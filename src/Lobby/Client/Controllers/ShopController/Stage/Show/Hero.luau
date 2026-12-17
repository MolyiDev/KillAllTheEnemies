-- A show's hero: the cast's character model (its body, clothes and everything it wears, e.g. minotaur/character.luau's)
-- posed by code every frame, holding its weapon as the game holds it. The weapon is the game's own tool (buildGunTool),
-- its grips where gunGrips puts them, posed by its hold's own motion: the Double Axe by axeMotion as AxeController
-- poses it (the torso twisted and leaned by the swing about the hips, both rigid arms on the haft), the Skull Staff by
-- skullStaffMotion as SkullStaffController poses it (the right fist on its grip, its jaw opening on the cast, the left
-- hand free for the moves). A move sets a Pose; Hero.Pose places every part from it, scaled about the feet (Frenzy's
-- giant), the tail swaying in a chain, the belt's skulls swinging on their pivots, and what floats off the body (the
-- Lich's crown over the head, its soul jar beside it) bobbing and trailing on springs; a gliding body (the Lich) floats
-- over the floor on the glide's numbers (BodyPoseController/Glide), a winged one (the Gargoyle) on its wingbeat
-- (BodyPoseController/Wingbeat), its worn wings moved by the game's own EquipmentWearController Joints and Wings; the
-- Boulder is held as BoulderController holds it (boulderMotion: the open right palm, the rock floating over it drawn by
-- the moves through boulderFx); the Frog Launcher is carried on the shoulder as BodyPoseController's Aim carries it,
-- its toad, ram and toadstools worked by the game's own frogAction, and the Mandrake's Spitter Shoulders are moved by
-- the game's own Spitters; the Potion Flask is held up in the right hand and thrown as FlaskController poses it
-- (flaskMotion: the next potion's look in the hand, the big one grown), and a body that rides (the Witch her broom, the
-- Mandrake its toad) sits on its mount as BodyPoseController seats it (its seat pose the mount's own, rideFx.SeatPose
-- or toadRide.SeatPose, which a move hands in as SeatOf). Its modules (axeMotion, which is the arms' reach for every
-- hold, skullStaffMotion for the staff, boulderMotion for the rock, flaskMotion for the flask, gunGrips, buildGunTool,
-- frogAction, and for worn pieces that move equipmentPieces, Joints, Wings, Wingbeat and Spitters) come from whoever
-- runs the show.
local Hero = {}

local BODY = { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local TAIL = { Tail1 = 1, Tail2 = 2, Tail3 = 3, Tail4 = 4, Tail5 = 5, Tail6 = 6, Tuft = 7, TuftTip = 8 }
-- What floats off the body, as one piece each (Models.Equipment's LichCrown and Phylactery): the crown over the head
-- (EquipmentWearController/Crown's float), the soul jar beside the body (its Phylactery's).
local FLOATS = {
	Crown = "Crown",
	Crystal = "Crown",
	Phylactery = "Jar",
	Lid = "Jar",
	Skull = "Jar",
	Soul = "Jar",
	Chain1 = "Jar",
	Chain2 = "Jar",
	Chain3 = "Jar",
}

-- What a move sets on the hero each frame (Hero.Rest makes one): where it stands (its feet) and faces, how high it is
-- off the floor, its size (an avatar's is 1), the lean from the feet (+ forward) and roll, the hips' drop, the chest
-- (+ back) and twist, the head, each leg's pitch (+ forward) and roll out, the tail's lift and how fast it runs.
export type TPose = {
	At: Vector3,
	Way: Vector3,
	Lift: number,
	Scale: number,
	Lean: number,
	Roll: number,
	Drop: number,
	Chest: number,
	Twist: number,
	HeadPitch: number,
	HeadTurn: number,
	HeadRoll: number,
	Left: Vector2,
	Right: Vector2,
	Tail: number,
	Run: number,
	Hold: THold?,
	-- How far it glides (0 stands, 1 floats as the Lich does), and the free left fist (torso space) a move puts
	-- somewhere: a hold that leaves the left hand free hangs it at rest when nil.
	Glide: number,
	Hand: Vector3?,
	-- How far the weapon's jaw is open (the Skull Staff's), over its motion's own: a move's laugh or snap.
	Jaw: number?,
	-- Seated on a broom: leaning over its stick, as a body holding nothing does (the ride's flight).
	Grip: boolean?,
}

-- The weapon held by a move itself instead of its swings (axeMotion's), in axeMotion's torso space: the held frame
-- (on the right palm at rest on its grip, -Z along the haft to the head) and where each fist closes. Each `On...`
-- set says that one is given on the ground instead (the hero's feet at the origin, facing -Z, in an avatar's units,
-- unleaned): what stays put in the world while the body moves (a weapon planted in the floor, a fist on it).
export type THold = {
	Held: CFrame,
	Right: Vector3,
	Left: Vector3?,
	HeldOnGround: boolean?,
	RightOnGround: boolean?,
	LeftOnGround: boolean?,
}

function Hero.Rest(at: Vector3, way: Vector3, scale: number): TPose
	return {
		At = at,
		Way = way,
		Lift = 0,
		Scale = scale,
		Lean = 0,
		Roll = 0,
		Drop = 0,
		Chest = 0,
		Twist = 0,
		HeadPitch = 0,
		HeadTurn = 0,
		HeadRoll = 0,
		Left = Vector2.zero,
		Right = Vector2.zero,
		Tail = 0,
		Run = 0,
		Glide = 0,
	}
end

-- How fast each of the pose's angles follows what the moves ask (radians a second of a critically damped spring: it
-- settles in about 4 / that): a move's pose is written in steps (a wind-up, the run, the roar) and moves hand the
-- body over to each other, and followed straight that is a jump of the whole body in one frame. The legs follow
-- fastest, so a run's stride keeps most of its swing; the way it faces turns as a body does, never in a frame.
local FOLLOW = table.freeze({
	Way = 9,
	Lean = 12,
	Roll = 12,
	Drop = 14,
	Chest = 12,
	Twist = 12,
	HeadPitch = 10,
	HeadTurn = 10,
	HeadRoll = 10,
	Left = 26,
	Right = 26,
	Tail = 7,
	Run = 7,
	Glide = 6,
})

-- The glide (BodyPoseController/Glide's numbers, at an avatar's size): the feet LIFT over the floor bobbing BOB at
-- BOB_RATE (MOVING_BOB of it at full speed), the chest swaying; the legs hung back (LEGS, one more than the other),
-- trailing DRAG at full speed (SPEED studs a second) and drifting; the body leant into its speed.
local Glide = table.freeze({
	LIFT = 1.1,
	BOB = 0.14,
	BOB_RATE = 0.5,
	MOVING_BOB = 0.45,
	SWAY_PITCH = 0.03,
	SWAY_PITCH_RATE = 0.41,
	SWAY_ROLL = 0.035,
	SWAY_ROLL_RATE = 0.27,
	LEGS = Vector2.new(0.16, 0.04),
	SPLAY = 0.05,
	DRAG = 0.34,
	DRIFT = 0.05,
	DRIFT_RATES = Vector2.new(0.31, 0.37),
	LEAN = 0.2,
	SPEED = 22,
	SPEED_EASE = 5,
	-- Winged (the Gargoyle's): the feet WING_LIFT over the floor on the wingbeat's lift instead of the bob, the legs
	-- hung WING_LEGS further back, and each downstroke swinging them back FLAP_LEGS and nodding the chest FLAP_NOD,
	-- peaking FLAP_PEAK seconds after the stroke begins.
	WING_LIFT = 1.4,
	WING_LEGS = 0.14,
	FLAP_LEGS = 0.22,
	FLAP_NOD = 0.05,
	FLAP_PEAK = 0.14,
	-- The stroke's lift is followed at this rate (a second): a hard stroke a cast kicks off starts its beat over, and
	-- its lift taken straight jumped the body a third of a stud in a frame.
	WING_LIFT_RATE = 18,
})
-- The worn wings' pieces (Models.Equipment.GargoyleWings): moved by the game's Wings, never ridden as still pieces.
local WING_PIECES = table.freeze({
	WingRight = true,
	WingLeft = true,
	Finger1Right = true,
	Finger2Right = true,
	Finger3Right = true,
	Finger4Right = true,
	Finger1Left = true,
	Finger2Left = true,
	Finger3Left = true,
	Finger4Left = true,
})

-- The Spitter Shoulders' heads and jaws (Models.Equipment.SpitterShoulders): moved by the game's Spitters on their
-- joints; its arms' pieces ride as still pieces.
local SPITTER_PIECES = table.freeze({ RightHead = true, RightJaw = true, LeftHead = true, LeftJaw = true })

-- The Frog Launcher carried (BodyPoseController's Tune.HOLDS.Frog and its kick, Aim's): the barrel's line through GRIP
-- in the aim's frame about PIVOT over the torso's middle, the torso turned BLADE off the aim (the left shoulder
-- forward), the launcher tipped up TILT, each hand DROP under its grip; a shot's kick a spring (KICK_SPEED radians a
-- second, KICK_DAMPER) pitching the aim and the chest (KICK_CHEST), shoving the launcher back KICK_BACK and tipping
-- its muzzle KICK_MUZZLE; the aim followed at AIM_RATE, held to PITCH and YAW_MOST either way; the arms slide out of
-- their shoulders at most SLIDE_OUT to reach it.
local LAUNCHER = table.freeze({
	GRIP = Vector3.new(1.6, 1.55, -1.0),
	BLADE = math.rad(60),
	DROP = Vector2.new(0.25, 0.25),
	TILT = math.rad(6),
	PIVOT = 1,
	KICK_SPEED = 30,
	KICK_DAMPER = 0.45,
	KICK_ANGLE = math.rad(11),
	KICK_BACK = 1,
	KICK_MUZZLE = 0.6,
	KICK_CHEST = 0.6,
	AIM_RATE = 9,
	PITCH = NumberRange.new(math.rad(-35), math.rad(40)),
	YAW_MOST = math.rad(35),
	SLIDE_OUT = 0.5,
	-- The left hand off its grip (a move's toss or slam) and back on, at this rate (a second).
	FREE_RATE = 11,
	-- The aim is taken from the eye, this far over the root.
	EYE = 1.5,
})

-- Seated astride a broom (BodyPoseController's Tune): each thigh lifted THIGH radians forward and splayed SPLAY out
-- about its hip, eased there at RATE a second; a hand on the stick rests GRIP_DROP over it.
local SEAT = table.freeze({ THIGH = 1.1, SPLAY = 0.38, RATE = 9, GRIP_DROP = 0.3 })

-- A size write on a part in the copy (it holds a Humanoid) rebuilds the whole copy (performance/17), so the body's
-- parts are resized while it grows (Frenzy's giant) only once its scale is this far off what they were drawn at, and
-- once more where it stops. An R6 part's largest side is 2 at scale 1: its edges are then at most 0.01 studs off where
-- it is placed, under half a pixel at the theatre's nearest lens (18 studs, 1080 px).
local BODY_SIZE_STEP = 0.01

-- The Potion Flask's looks in its model (FlaskController's BODY_NAMES), by potion: one shown at a time, the next
-- throw's, and none between a release and the next flask coming up.
local FLASK_LOOKS = table.freeze({
	Body = "Poison",
	BodyFrost = "Frost",
	BodyFire = "Fire",
	BodyShock = "Shock",
	BodyCurse = "Curse",
})

-- What floats off the body: each group's springs (radians a second, damping) after the part it rides, and its bob
-- (studs, a second) and sway (radians, a second), out of step with the glide's.
local FLOAT = table.freeze({
	Crown = { Rate = 22, Damping = 0.9, Bob = 0.06, BobRate = 0.37, Sway = math.rad(5), SwayRate = 0.11 },
	Jar = { Rate = 7, Damping = 0.55, Bob = 0.18, BobRate = 0.29, Sway = math.rad(9), SwayRate = 0.17 },
})

-- The left hand when a hold leaves it free and no move puts it anywhere: hung out from the body a little ahead (the
-- glide's arms), and how fast it follows a move's (radians a second, critically damped).
local FREE_HAND = Vector3.new(-1.62, -0.85, -0.25)
Hero.FREE_HAND = FREE_HAND
local HAND_FOLLOW = 14
-- The Skull Staff's jaw opens this far (SkullStaffController's JAW_TURN).
local JAW_TURN = math.rad(30)

-- The weapon at rest on the right shoulder, as a move holds it (Hero.SHOULDERED): the haft lying on the shoulder's
-- outer top under the horn, rising 31 degrees behind it to the head out behind the shoulder, the right fist out in
-- front of the shoulder 2.08 down the haft toward the pommel, the left arm hanging a little out. Searched by
-- lib/plan/shoulder_plan.py: nothing of the axe in the horns, the torso or the head nor across the face from the
-- front, 0.13 into the arm by the fist, the haft 0.03 over the shoulder, both arms in reach.
local SHOULDER = table.freeze({
	Hand = Vector3.new(1.76, 0.9, -0.79),
	Tip = Vector3.new(0.323, 0.524, 0.788).Unit,
	Face = Vector3.new(0, 0, -1),
	Slide = -2.08,
	Left = Vector3.new(-1.45, -0.85, -0.2),
})
Hero.SHOULDER = SHOULDER
-- How fast the tail sways at rest (radians a second): a film's closing loop lasts a whole number of its swings.
Hero.TAIL_RATE = 2.2
-- One exact step of a critically damped spring: `value` moving at `speed` toward `goal` over `dt` (no overshoot at any
-- dt), as Client/Utils/cameraPath's.
local function spring(value: any, speed: any, goal: any, omega: number, dt: number): (any, any)
	local off = value - goal
	local decay = math.exp(-omega * dt)
	local carried = speed + off * omega
	return goal + (off + carried * dt) * decay, (speed - carried * (omega * dt)) * decay
end

-- The pose the body is drawn in: `pose` with every angle followed on its spring (FOLLOW); where it stands, how high
-- and how big are the moves' own, exactly (the effects are placed from them).
local function follow(hero, pose: TPose, dt: number)
	local springs = hero.Springs
	local yaw = math.atan2(-pose.Way.X, -pose.Way.Z)
	for name, omega in FOLLOW do
		local goal = if name == "Way" then yaw else (pose :: any)[name]
		local state = springs[name]
		if not state then
			state = { Value = goal, Speed = goal * 0 }
			springs[name] = state
		end
		if name == "Way" then
			-- The shortest turn round to the goal.
			goal = state.Value + (goal - state.Value + math.pi) % (2 * math.pi) - math.pi
		end
		if dt > 0 then
			state.Value, state.Speed = spring(state.Value, state.Speed, goal, omega, dt)
		end
		if name == "Way" then
			pose.Way = Vector3.new(-math.sin(state.Value), 0, -math.cos(state.Value))
		else
			(pose :: any)[name] = state.Value
		end
	end
end

-- A place scaled about the origin of the frame it is in: `scale` times as far, its turn kept.
local function scaled(frame: CFrame, scale: number): CFrame
	return CFrame.new(frame.Position * scale) * frame.Rotation
end

-- A kick that rings down from `size`, `hz` swings a second, gone in about `seconds` (0 long after, or never kicked).
local function ring(since: number, size: number, hz: number, seconds: number): number
	if since < 0 or since > seconds * 12 then return 0 end
	return size * math.exp(-since / seconds) * math.sin(since * hz * 2 * math.pi)
end

local function sizesOf(root: Instance, into: { any })
	local list = if root:IsA("BasePart") then { root, table.unpack(root:GetDescendants()) } else root:GetDescendants()
	for _, part in list do
		if not part:IsA("BasePart") then continue end
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		table.insert(into, { Part = part, Size = part.Size, Mesh = mesh, MeshScale = if mesh then mesh.Scale else nil })
	end
end

-- How each hold is posed (its motion module's state, stepped by the Director): the body's twist, chest and sink, the
-- held frame on the right palm (torso space), and each fist (torso space; a free left hand is the hero's own).
-- The Double Axe, two hands on its haft.
local AXE = {}
function AXE.New(modules)
	return modules.axeMotion.New()
end
function AXE.Step(hero, dt: number)
	hero.axeMotion.Step(hero.Motion, dt)
end
function AXE.Body(hero): (number, number, number)
	return hero.axeMotion.Body(hero.Motion)
end
function AXE.Held(hero): CFrame
	return hero.axeMotion.Held(hero.Motion)
end
function AXE.Fists(hero, held: CFrame): (Vector3, Vector3?)
	local motion = hero.Motion
	return motion.Hand, held * hero.axeMotion.LeftFist(motion, hero.LeftPalm - hero.Palm)
end

-- The Skull Staff, in the right fist on its grip, its jaw on the motion's.
local STAFF = {}
function STAFF.New(modules)
	return modules.skullStaffMotion.New()
end
function STAFF.Step(hero, dt: number)
	hero.staffMotion.Step(hero.Motion, dt)
end
function STAFF.Body(_): (number, number, number)
	return 0, 0, 0
end
function STAFF.Held(hero): CFrame
	return hero.staffMotion.Held(hero.Motion)
end
function STAFF.Fists(_, held: CFrame): (Vector3, Vector3?)
	return held.Position, nil
end

-- The Boulder, a rock floating over the open right palm (boulderMotion): Released is true the frame a throw leaves the
-- palm, for the move that threw it.
local ROCK = {}
function ROCK.New(modules)
	return modules.boulderMotion.New(0.6)
end
function ROCK.Step(hero, dt: number)
	hero.Released = hero.rockMotion.Step(hero.Motion, dt)
end
function ROCK.Body(_): (number, number, number)
	return 0, 0, 0
end
function ROCK.Held(hero): CFrame
	return hero.rockMotion.Held(hero.Motion)
end
function ROCK.Fists(_, held: CFrame): (Vector3, Vector3?)
	return held.Position, nil
end

-- The Potion Flask, held up in the right hand and thrown (flaskMotion): Released is true the frame one leaves the hand,
-- for the move that threw it.
local FLASK = {}
function FLASK.New(modules)
	return modules.flaskMotion.New()
end
function FLASK.Step(hero, dt: number)
	hero.Released = hero.flaskMotion.Step(hero.Motion, dt)
end
function FLASK.Body(_): (number, number, number)
	return 0, 0, 0
end
function FLASK.Held(hero): CFrame
	return hero.flaskMotion.Held(hero.Motion)
end
function FLASK.Fists(_, held: CFrame): (Vector3, Vector3?)
	return held.Position, nil
end

-- The Frog Launcher on the right shoulder (LAUNCHER), aimed at its motion's Aim (a world point; level ahead when nil).
local FROG = {}
function FROG.New(_)
	return { Aim = nil :: Vector3?, Pitch = 0, Yaw = 0, Kick = 0, KickSpeed = 0, LeftWant = 0, LeftFree = 0 }
end
function FROG.Step(hero, dt: number)
	local motion = hero.Motion
	local pitch, yaw = 0, 0
	local aim, root = motion.Aim, hero.Frames.Root
	if aim and root then
		local toward = root:VectorToObjectSpace(aim - (root.Position + Vector3.yAxis * LAUNCHER.EYE * hero.Scale))
		if toward.Magnitude > 1 then
			local unit = toward.Unit
			pitch = math.clamp(math.asin(unit.Y), LAUNCHER.PITCH.Min, LAUNCHER.PITCH.Max)
			yaw = math.clamp(math.atan2(-unit.X, -unit.Z), -LAUNCHER.YAW_MOST, LAUNCHER.YAW_MOST)
		end
	end
	local share = 1 - math.exp(-LAUNCHER.AIM_RATE * dt)
	motion.Pitch += (pitch - motion.Pitch) * share
	motion.Yaw += (yaw - motion.Yaw) * share
	-- A move asks for the left hand each frame it wants it (Hero.FrogFree).
	motion.LeftFree += (motion.LeftWant - motion.LeftFree) * (1 - math.exp(-LAUNCHER.FREE_RATE * dt))
	motion.LeftWant = 0
	-- The kick's spring in small steps: one step of a stiff spring over a long frame flies off.
	local omega = LAUNCHER.KICK_SPEED
	local steps = math.max(math.ceil(dt * 240), 1)
	local h = dt / steps
	for _ = 1, steps do
		motion.KickSpeed += (-omega * omega * motion.Kick - 2 * LAUNCHER.KICK_DAMPER * omega * motion.KickSpeed) * h
		motion.Kick += motion.KickSpeed * h
	end
end
-- How far off its grip the left hand is (0 on it, 1 where the move puts it), eased.
local function freed(motion): number
	local free = motion.LeftFree
	return free * free * (3 - 2 * free)
end
-- How far the torso turns off the aim: BLADE while the left hand is on its grip far up the launcher (the left shoulder
-- brought forward to it), square again as it lets go (carried in the right hand alone).
local function bladeOf(motion): number
	return LAUNCHER.BLADE * (1 - freed(motion))
end
function FROG.Body(hero): (number, number, number)
	local motion = hero.Motion
	return motion.Yaw - bladeOf(motion), motion.Kick * LAUNCHER.KICK_CHEST, 0
end
-- `point` brought within a rigid arm's reach of `joint`, moving `shift` (what the whole launcher is moved by).
local function pull(hero, shift: Vector3, joint: Vector3, point: Vector3): Vector3
	local tune = hero.axeMotion.Tune
	local off = point + shift - joint
	local distance = off.Magnitude
	if distance < 1e-3 then return shift end
	local far = tune.ARM_REACH + LAUNCHER.SLIDE_OUT - tune.HAND_INSET
	local near = tune.ARM_REACH - tune.SLIDE_IN - tune.HAND_INSET
	if distance > far then return shift - off / distance * (distance - far) end
	if distance < near then return shift + off / distance * (near - distance) end
	return shift
end
-- The launcher's frame (its Handle's) in torso space: where the aim puts it, moved the least that brings both hands
-- in reach, the left pulled first and the right last (the right carries it), as Aim moves it.
local function launcherFrame(hero): CFrame
	local motion = hero.Motion
	local kick = motion.Kick
	local pivot = CFrame.new(0, LAUNCHER.PIVOT, 0)
	local frame = pivot
		* CFrame.Angles(0, bladeOf(motion), 0)
		* CFrame.Angles(motion.Pitch + kick, 0, 0)
		* pivot:Inverse()
	local barrel = frame * (LAUNCHER.GRIP + Vector3.new(0, 0, kick * LAUNCHER.KICK_BACK))
	local gun = CFrame.new(barrel)
		* frame.Rotation
		* CFrame.Angles(LAUNCHER.TILT + kick * LAUNCHER.KICK_MUZZLE, 0, 0)
		* CFrame.new(-hero.Barrel)
	local tune = hero.axeMotion.Tune
	local up = gun.UpVector
	local right = (gun * hero.Palm) - up * LAUNCHER.DROP.X
	local left = (gun * hero.LeftPalm) - up * LAUNCHER.DROP.Y
	-- With both hands on it, and with the right alone; blended as the left lets go (a switch jumped it a stud).
	local both, alone = Vector3.zero, Vector3.zero
	for _ = 1, 3 do
		both = pull(hero, both, tune.LEFT_JOINT, left)
		both = pull(hero, both, tune.RIGHT_JOINT, right)
		alone = pull(hero, alone, tune.RIGHT_JOINT, right)
	end
	return gun + both:Lerp(alone, freed(motion))
end
function FROG.Held(hero): CFrame
	return launcherFrame(hero) * CFrame.new(hero.Palm)
end
function FROG.Fists(hero, held: CFrame): (Vector3, Vector3?)
	local gun = held * CFrame.new(-hero.Palm)
	local up = gun.UpVector
	local grip = (gun * hero.LeftPalm) - up * LAUNCHER.DROP.Y
	-- Off its grip, the left hand goes where the move puts it (the hero's free hand, on its own spring).
	return held.Position - up * LAUNCHER.DROP.X, grip:Lerp(hero.Free.Value, freed(hero.Motion))
end

-- The part of `tool` (a launcher) that `part` belongs to among frogAction's pieces (Frog, FrogJaw, Ram and the purple
-- twins), or nil.
local function pieceOf(part: Instance, tool: Instance, frogAction): string?
	local at = part.Parent
	while at and at ~= tool do
		if at:IsA("Model") and frogAction.IsPiece(at.Name) then return at.Name end
		at = at.Parent
	end
	return nil
end

-- The hero's weapon motion stepped `dt` seconds (the Director's, once a frame).
function Hero.StepWeapon(hero, dt: number)
	hero.Weapon.Step(hero, dt)
end

-- The hero from `model` (a copy is made) holding `gun` (its data), parented to `parent`.
function Hero.New(parent: Instance, model: Model, gun: any, modules): any
	local axeMotion, buildGunTool, gunGrips = modules.axeMotion, modules.buildGunTool, modules.gunGrips
	local avatar = model:Clone()
	-- The character file's own weapon was only for its stills: the held tool is built as the game builds it.
	local stillAxe = avatar:FindFirstChild("DoubleAxe")
	if stillAxe then stillAxe:Destroy() end
	for _, item in avatar:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
		end
	end
	-- Clothes are drawn only on a body with a Humanoid; ree's copy can come without one.
	if not avatar:FindFirstChildOfClass("Humanoid") then
		local humanoid = Instance.new("Humanoid")
		humanoid.RigType = Enum.HumanoidRigType.R6
		humanoid.Parent = avatar
	end
	avatar.Name = "Hero"
	avatar.Parent = parent

	local body = {}
	for _, name in BODY do
		body[name] = avatar:FindFirstChild(name)
	end
	local root = avatar:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Transparency = 1

	-- Everything worn rides its body part from where the file stands it (an avatar standing with its feet at the
	-- origin): the tail's pieces in a chain from its root, the skulls on their pivots, what floats in its groups, the
	-- rest still.
	local riders, tail, swings, floats, wingPieces, spitterPieces = {}, {}, {}, {}, {}, {}
	for _, accessory in avatar:GetChildren() do
		if not accessory:IsA("Accessory") then continue end
		if WING_PIECES[accessory.Name] then
			table.insert(wingPieces, accessory)
			continue
		end
		if SPITTER_PIECES[accessory.Name] then
			table.insert(spitterPieces, accessory)
			continue
		end
		local handle = accessory:FindFirstChild("Handle") :: BasePart
		local own, pivot = nil, nil
		for _, child in handle:GetChildren() do
			if not child:IsA("Attachment") then continue end
			if child.Name == "Pivot" then
				pivot = child.CFrame
			elseif not own then
				own = child
			end
		end
		local on = nil
		for _, part in body do
			if own and part:FindFirstChild(own.Name) then on = part end
		end
		if not on then continue end
		local rider = {
			Part = handle,
			On = on.Name,
			Rest = on.CFrame:ToObjectSpace(handle.CFrame),
			Name = accessory.Name,
			Pivot = pivot,
		}
		local group = FLOATS[accessory.Name]
		if group then
			local list = floats[group]
			if not list then
				-- The crown over the head; the jar rides the root (its torso-space rest is the root's at rest), so the
				-- torso's lean never swings it.
				list = { Pieces = {}, On = if group == "Crown" then "Head" else "Root" }
				floats[group] = list
			end
			table.insert(list.Pieces, rider)
		elseif TAIL[accessory.Name] then
			table.insert(tail, rider)
		elseif pivot then
			table.insert(swings, rider)
		else
			table.insert(riders, rider)
		end
	end
	table.sort(tail, function(a, b)
		return TAIL[a.Name] < TAIL[b.Name]
	end)
	-- Everything worn is drawn beside the copy, not in it: a glow or size written on a piece inside a model holding a
	-- Humanoid rebuilds the whole dressed copy every frame it changes (performance/17: the wings' pulse, the spitters'
	-- breath, the giant's growth). Every piece is anchored and placed by Pose, so where it is parented moves nothing.
	local worn = Instance.new("Folder")
	worn.Name = "HeroWorn"
	worn.Parent = parent
	for _, accessory in avatar:GetChildren() do
		if accessory:IsA("Accessory") then accessory.Parent = worn end
	end

	-- The weapon: the game's own tool, its parts anchored where its Handle is drawn; an unseen part the effects ride.
	local tool = buildGunTool(gun) :: Tool
	local handle = tool:FindFirstChild("Handle") :: BasePart
	local grips = gunGrips(gun, handle, tool)
	-- A launcher's own pieces are worked by frogAction on a whole copy of the tool, its welds kept and never in the
	-- world (frogAction writes its welds and reads them back as Shift); each part drawn here knows its copy there.
	local frogAction = if gun.Hold == "Frog" then modules.frogAction else nil
	local action = if frogAction then tool:Clone() else nil
	local sourceOf = {}
	if action then
		local copies = action:GetDescendants()
		for index, item in tool:GetDescendants() do
			sourceOf[item] = copies[index]
		end
	end
	-- Where the launcher's toad leaves from (its Muzzle, on the Host the drawn launcher rides).
	local muzzle = handle:FindFirstChild("Muzzle")
	-- Where its shot leaves (a Tip, the staff's fangs), in the Handle's space.
	local tip = handle:FindFirstChild("Tip")
	local tipOffset = if tip and tip:IsA("Attachment") then tip.CFrame else nil
	-- A jaw that opens (the Skull Staff's: its Weld off the Handle turned about the jaw's Pivot), read before the
	-- joints go.
	local jaw = nil
	local jawWeld = handle:FindFirstChild("Jaw")
	if jawWeld and jawWeld:IsA("Weld") and jawWeld.Part1 then
		local pivot = jawWeld.Part1:FindFirstChild("Pivot")
		if pivot and pivot:IsA("Attachment") then
			jaw = { Part = jawWeld.Part1, Rest = jawWeld.C0, Pivot = pivot.CFrame, Inverse = jawWeld.C1:Inverse() }
		end
	end
	local weapon = Instance.new("Model")
	weapon.Name = "Weapon"
	local held = {}
	for _, part in tool:GetDescendants() do
		if not part:IsA("BasePart") or part == handle then continue end
		table.insert(held, {
			Part = part,
			Rest = handle.CFrame:ToObjectSpace(part.CFrame),
			Size = part.Size,
			IsJaw = jaw ~= nil and jaw.Part == part,
			Piece = if frogAction then pieceOf(part, tool, frogAction) else nil,
			Source = sourceOf[part],
			Fade = -1,
			Potion = if gun.Hold == "Throw" then FLASK_LOOKS[part.Name] else nil,
		})
	end
	for _, item in tool:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") then item:Destroy() end
	end
	for _, item in held do
		item.Part.Anchored = true
		item.Part.Parent = weapon
	end
	weapon.Parent = parent
	local host = Instance.new("Part")
	host.Name = "Host"
	host.Anchored = true
	host.Transparency = 1
	host.CanCollide = false
	host.Size = Vector3.one * 0.2
	host.Parent = parent
	if muzzle and muzzle:IsA("Attachment") then muzzle:Clone().Parent = host end
	local heldOf = {}
	for _, item in held do
		if item.Source then heldOf[item.Source] = item.Part end
	end

	local bodyPieces, pieces = {}, {}
	sizesOf(avatar, bodyPieces)
	sizesOf(worn, pieces)

	local hold = if gun.Hold == "Skull"
		then STAFF
		elseif gun.Hold == "Rock" then ROCK
		elseif gun.Hold == "Frog" then FROG
		elseif gun.Hold == "Throw" then FLASK
		else AXE
	-- The flask's looks: each potion's (Hero.FlaskReady picks one); the rest (the rainbow at rest) never in the hand.
	-- The poison's middle in the Handle's space: the big one grows about it.
	local flaskMiddle = Vector3.zero
	if hold == FLASK then
		for _, item in held do
			if item.Potion == "Poison" then flaskMiddle = item.Rest.Position end
			item.Fade = 1
			item.Part.Transparency = 1
		end
	end
	-- The Boulder's own model is never seen: boulderFx draws the rock (BoulderController hides it too).
	if hold == ROCK then
		for _, item in held do
			item.Part.Transparency = 1
		end
	end
	-- How far the weapon runs from the palm toward its foot (+Z of the held frame, which is the Handle's own axes),
	-- for a move that stands it on the floor.
	local foot = 0
	for _, item in { { Rest = CFrame.identity, Size = handle.Size }, table.unpack(held) } do
		local half = item.Size / 2
		for _, corner in
			{
				Vector3.new(1, 1, 1),
				Vector3.new(-1, 1, 1),
				Vector3.new(1, -1, 1),
				Vector3.new(1, 1, -1),
				Vector3.new(-1, -1, 1),
				Vector3.new(-1, 1, -1),
				Vector3.new(1, -1, -1),
				Vector3.new(-1, -1, -1),
			}
		do
			foot = math.max(foot, (item.Rest * (half * corner)).Z - grips.Right.Z)
		end
	end
	-- The wings, on the game's own joints (equipmentPieces.Attach's Motor6D on the torso, whose Transform the Wings
	-- write; Pose places each handle from it), beating on a wingbeat of their own.
	local wingJoints, beat, wingParts = nil, nil, {}
	local Joints = modules.Joints
	if Joints and #wingPieces > 0 then
		for _, accessory in wingPieces do
			local piece = modules.equipmentPieces.Attach(avatar, accessory, worn)
			if not piece then continue end
			piece.Handle.Anchored = true
			piece.Handle.CanCollide = false
			table.insert(wingParts, piece)
		end
		wingJoints = Joints.Rig(wingParts)
		beat = if wingJoints then modules.Wingbeat.New(3) else nil
	end
	-- The spitter shoulders' heads and jaws, on the game's own joints as the wings are, moved by Spitters.
	local spitters, spitterParts = nil, {}
	local Spitters = modules.Spitters
	if Spitters and #spitterPieces > 0 then
		for _, accessory in spitterPieces do
			local piece = modules.equipmentPieces.Attach(avatar, accessory, worn)
			if not piece then continue end
			piece.Handle.Anchored = true
			piece.Handle.CanCollide = false
			table.insert(spitterParts, piece)
		end
		spitters = Spitters.Rig(spitterParts)
	end
	return {
		Model = avatar,
		Body = body,
		Root = root,
		Head = body.Head,
		Torso = body.Torso,
		Riders = riders,
		Tail = tail,
		Swings = swings,
		Floats = floats,
		-- The body's parts (in the copy, resized in BODY_SIZE_STEPs) and the worn pieces (beside it, every frame).
		BodyPieces = bodyPieces,
		Pieces = pieces,
		Held = held,
		Host = host,
		Jaw = jaw,
		Tip = tipOffset,
		Foot = foot,
		Palm = grips.Right,
		LeftPalm = grips.Left,
		Barrel = grips.Barrel,
		-- The launcher's copy frogAction works, and each of its parts' drawn copy.
		Action = action,
		ActionModule = frogAction,
		HeldOf = heldOf,
		Weapon = hold,
		Motion = hold.New(modules),
		Free = { Value = FREE_HAND, Speed = Vector3.zero },
		Speed = 0,
		LastAt = nil,
		Scale = 1,
		-- The scale the body's parts were last sized at, and the one asked last frame (BODY_SIZE_STEP).
		BodyScale = 1,
		AskedScale = 1,
		Clock = 0,
		WhipAt = -math.huge,
		Whip = 0,
		Drawn = CFrame.identity,
		Frames = {},
		Springs = {},
		Holding = { Held = CFrame.identity, Right = Vector3.zero, Left = Vector3.zero },
		TorsoOnGround = CFrame.identity,
		axeMotion = axeMotion,
		staffMotion = modules.skullStaffMotion,
		rockMotion = modules.boulderMotion,
		flaskMotion = modules.flaskMotion,
		Released = false,
		-- The flask: the next throw's potion and whether it is the big one (grown Grow times about the palm), its
		-- middle in the Handle's space, and the look shown.
		Potion = "Poison",
		IsBig = false,
		Grow = 1,
		FlaskMiddle = flaskMiddle,
		-- What it rides (a broom's rideFx.SeatPose, a toad's toadRide.SeatPose, handed in by a move), how far it is
		-- seated (eased toward WantSeat), and what it was drawn with last.
		SeatOf = nil :: ((model: Model, legTurn: number, isHolding: boolean) -> any)?,
		Seat = 0,
		WantSeat = 0,
		SeatPose = nil :: any,
		WingJoints = wingJoints,
		WingParts = wingParts,
		Spitters = spitters,
		SpitterParts = spitterParts,
		SpittersModule = Spitters,
		Beat = beat,
		StrokeAt = -math.huge,
		WingLift = 0,
		StrokeSize = 0,
		Rise = 0,
		LastLift = nil,
		JointsModule = Joints,
		WingsModule = modules.Wings,
		WingbeatModule = modules.Wingbeat,
	}
end

-- Where the weapon's shot leaves (its Tip) and the way it looks (the staff's skull looks out of the Handle's -X), as
-- drawn; the Handle's middle when it has none.
function Hero.Mouth(hero): (Vector3, Vector3)
	local drawn = hero.Drawn
	local tip = hero.Tip
	local at = if tip then drawn * scaled(tip, hero.Scale) else drawn
	return at.Position, -drawn.XVector
end

-- The hero's frame at its feet: where it stands and faces, tipped by its lean.
function Hero.Base(pose: TPose): CFrame
	local way = Vector3.new(pose.Way.X, 0, pose.Way.Z)
	way = if way.Magnitude > 1e-3 then way.Unit else -Vector3.zAxis
	local feet = pose.At + Vector3.new(0, pose.Lift, 0)
	return CFrame.lookAt(feet, feet + way) * CFrame.Angles(-pose.Lean, 0, 0) * CFrame.Angles(0, 0, pose.Roll)
end

-- A point of the hero's body (an avatar's own units, feet at the origin, -Z ahead) in the world, as posed.
function Hero.Point(pose: TPose, point: Vector3): Vector3
	return Hero.Base(pose) * (point * pose.Scale)
end

-- A swing of the weapon (axeMotion's kind: "Left", "Right", "Slam"), at the game's own pace.
function Hero.Swing(hero, kind: string)
	hero.axeMotion.Swing(hero.Motion, kind, 0.5)
end

-- The tail and the skulls kicked by a blow.
function Hero.Kick(hero, size: number)
	hero.WhipAt = hero.Clock
	hero.Whip = size
end

-- A cast told to the worn wings (Wings' "Ward", "Shatter" or "Awaken"), `seconds` its beat.
function Hero.WingsCue(hero, cue: string, seconds: number?)
	local joints = hero.WingJoints
	if joints and joints.Wings then hero.WingsModule.Cue(joints.Wings, cue, hero.Clock, seconds) end
end

-- Whether a cast holds the worn wings now (their beat's cues go unvoiced: Passives/StoneHeart).
function Hero.IsWingsHeld(hero): boolean
	local joints = hero.WingJoints
	return joints ~= nil and joints.Wings ~= nil and hero.WingsModule.IsHeld(joints.Wings, hero.Clock)
end

-- A hard stroke of the wings (a push off, a leap), `strength` 0 to 1.
function Hero.WingsKick(hero, strength: number)
	local beat = hero.Beat
	if beat then hero.WingbeatModule.Kick(beat, hero.Clock, strength) end
end

-- The Frog Launcher aimed at `point` (a world point; level ahead when nil).
function Hero.FrogAim(hero, point: Vector3?)
	if hero.Weapon == FROG then hero.Motion.Aim = point end
end

-- A shot of the Frog Launcher, number `count` (FrogCore's: the bullfrog every BULL_EVERY-th), as WeaponController fires
-- it: the body's kick up the arms and chest (PoseKick times the base), the launcher's own pieces worked (frogAction).
function Hero.FrogFire(hero, count: number, gun: any)
	if hero.Weapon ~= FROG then return end
	hero.Motion.KickSpeed += LAUNCHER.KICK_ANGLE * LAUNCHER.KICK_SPEED * math.exp(1) * (gun.PoseKick or 1)
	if hero.Action then hero.ActionModule.Fire(hero.Action, count, gun) end
end

-- The left hand taken off the launcher this frame (a move asks each frame it wants it): it goes to the pose's Hand.
function Hero.FrogFree(hero)
	if hero.Weapon == FROG then hero.Motion.LeftWant = 1 end
end

-- The toad sitting in the launcher's dish as drawn (the bullfrog's purple twin while it is next), or nil.
function Hero.FrogLying(hero): BasePart?
	local action = hero.Action
	if not action then return nil end
	local source = hero.ActionModule.Frog(action)
	return if source then hero.HeldOf[source] else nil
end

-- The launcher's Muzzle (on the Host its drawn copy rides), or nil.
function Hero.FrogMuzzle(hero): Attachment?
	local found = hero.Host:FindFirstChild("Muzzle")
	return if found and found:IsA("Attachment") then found else nil
end

-- A cast told to the spitter shoulders (Spitters' "Toss", "Bite", "Overgrow" with its seconds, "Wilt").
function Hero.SpittersCue(hero, cue: string, seconds: number?)
	local spitters = hero.Spitters
	if spitters then hero.SpittersModule.Cue(spitters, cue, os.clock(), seconds) end
end

-- The next flask in the hand: `potion`'s look, grown when it `isBig` (FlaskCore's BIG_SIZE: `grow`). Changed only
-- while no flask is in the hand, as FlaskController changes it.
function Hero.FlaskReady(hero, potion: string, isBig: boolean, grow: number)
	hero.Potion, hero.IsBig, hero.Grow = potion, isBig, if isBig then grow else 1
end

-- A throw of the flask begins (flaskMotion's): it leaves the hand at its release (hero.Released that frame).
function Hero.FlaskThrow(hero)
	if hero.Weapon == FLASK then hero.flaskMotion.Throw(hero.Motion) end
end

-- The flask's look shown in the hand (the part drawn, for a throw to copy), or nil while none is.
function Hero.FlaskBody(hero): BasePart?
	if hero.Weapon ~= FLASK then return nil end
	for _, item in hero.Held do
		if item.Potion == hero.Potion then return item.Part end
	end
	return nil
end

-- Where the flask's stopper's top is as drawn, and the way it stands (for its fumes: flaskFx.Held).
function Hero.FlaskTop(hero): (Vector3, Vector3)
	local drawn = hero.Drawn
	local top = drawn * ((hero.Palm - Vector3.zAxis * hero.flaskMotion.Tune.TOP * hero.Grow) * hero.Scale)
	return top, drawn.LookVector
end

-- Whether a flask is in the hand now.
function Hero.IsFlaskHeld(hero): boolean
	return hero.Weapon == FLASK and hero.Motion.IsHolding
end

-- Told by the broom (rideFx.OnSeat) that the body sits on it or no longer does: the seat eased in or out.
function Hero.Seated(hero, isSeated: boolean)
	hero.WantSeat = if isSeated then 1 else 0
end

-- The rock in the right hand where it floats now (world: its middle, turned as boulderMotion turns it), from the
-- torso as last posed.
function Hero.RockFrame(hero): CFrame
	local motion = hero.rockMotion
	local torso = hero.Frames.Torso or CFrame.identity
	return torso * CFrame.new(motion.Rock(hero.Motion) * hero.Scale) * motion.RockTurn(hero.Motion)
end

-- A winged glide (the Gargoyle's) laid on `pose`, `share` of it, going `moving` of full speed: its wingbeat stepped
-- (rising or sinking, as through a hatch, its strokes climb), the stroke hauling the body up, a flare leaning it back,
-- each downstroke swinging the legs back and nodding the chest (a pulse that peaks FLAP_PEAK after the stroke begins
-- and is spent by eight times that).
local function flap(hero, pose: TPose, dt: number, share: number, moving: number)
	local beat = hero.Beat
	local clock = hero.Clock
	local lift = pose.Lift
	if hero.LastLift and dt > 0 then hero.Rise = (lift - hero.LastLift) / dt end
	hero.LastLift = lift
	if dt > 0 then hero.WingbeatModule.Step(beat, dt, clock, hero.Speed, moving, hero.Rise, math.abs(hero.Rise) > 1) end
	if beat.Stroke > 0 then
		hero.StrokeAt, hero.StrokeSize = clock, beat.Stroke
	end
	local since = (clock - hero.StrokeAt) / Glide.FLAP_PEAK
	local swing = if since >= 0 and since < 8 then hero.StrokeSize * since * math.exp(1 - since) else 0
	hero.WingLift += (beat.Lift - hero.WingLift) * (1 - math.exp(-Glide.WING_LIFT_RATE * dt))
	pose.Lift += share * (Glide.WING_LIFT + hero.WingLift) * pose.Scale
	pose.Lean += share * (Glide.LEAN * moving - beat.Lean + Glide.FLAP_NOD * swing)
	local hang = Glide.WING_LEGS + Glide.FLAP_LEGS * swing
	pose.Right += share * Vector2.new(-Glide.LEGS.X - hang - Glide.DRAG * moving, Glide.SPLAY)
	pose.Left += share * Vector2.new(-Glide.LEGS.Y - hang - Glide.DRAG * moving, Glide.SPLAY)
end

-- The glide laid on `pose` before it is followed: the lift and its bob, the chest's sway, the legs hung back and
-- trailing, the lean into the speed it moves at.
local function glide(hero, pose: TPose, dt: number)
	-- How fast it moves across the floor, eased (its own place, which the moves write smoothly).
	local at = pose.At
	if hero.LastAt and dt > 0 then
		local speed = ((at - hero.LastAt) * Vector3.new(1, 0, 1)).Magnitude / dt
		hero.Speed += (math.min(speed, Glide.SPEED * 2) - hero.Speed) * (1 - math.exp(-Glide.SPEED_EASE * dt))
	end
	hero.LastAt = at
	local share = pose.Glide
	if share <= 0 then return end
	local clock = hero.Clock
	local moving = math.clamp(hero.Speed / Glide.SPEED, 0, 1)
	if hero.Beat then
		flap(hero, pose, dt, share, moving)
		return
	end
	local bob = Glide.BOB * (1 - (1 - Glide.MOVING_BOB) * moving)
	pose.Lift += share * (Glide.LIFT + bob * math.sin(clock * Glide.BOB_RATE * 2 * math.pi)) * pose.Scale
	pose.Chest += share * Glide.SWAY_PITCH * math.sin(clock * Glide.SWAY_PITCH_RATE * 2 * math.pi)
	pose.Roll += share * Glide.SWAY_ROLL * math.sin(clock * Glide.SWAY_ROLL_RATE * 2 * math.pi)
	pose.Lean += share * Glide.LEAN * moving
	local drift = Vector2.new(
		math.sin(clock * Glide.DRIFT_RATES.X * 2 * math.pi),
		math.sin(clock * Glide.DRIFT_RATES.Y * 2 * math.pi + 1.3)
	) * Glide.DRIFT
	local trail = Glide.DRAG * moving
	pose.Right += share * Vector2.new(-Glide.LEGS.X - trail + drift.X, Glide.SPLAY)
	pose.Left += share * Vector2.new(-Glide.LEGS.Y - trail + drift.Y, Glide.SPLAY)
end

-- One exact step of a critically damped spring for a group that floats, or a free hand (Vector3s).
local function springTo(state, goal: Vector3, omega: number, damping: number, dt: number)
	if dt <= 0 then return end
	local steps = math.max(math.ceil(dt / (1 / 240)), 1)
	local h = dt / steps
	for _ = 1, steps do
		state.Speed += ((goal - state.Value) * omega * omega - state.Speed * 2 * damping * omega) * h
		state.Value += state.Speed * h
	end
end

-- An arm (its frame in the torso's space, `side` 1 right, -1 left) slid in along the torso's side axis until the
-- inner corner of its top meets the torso's side: an arm opened out turns about the shoulder and leaves a gap under
-- it (the Lich's "shoulders a little too much disconnected", 2026-12-09). Its turn and its other axes are kept.
local ARM_CORNERS = table.freeze({
	Vector3.new(0.5, 1, 0.5),
	Vector3.new(0.5, 1, -0.5),
	Vector3.new(-0.5, 1, 0.5),
	Vector3.new(-0.5, 1, -0.5),
})
local function armIn(arm: CFrame, side: number): CFrame
	local inner = math.huge
	for _, corner in ARM_CORNERS do
		inner = math.min(inner, arm:PointToWorldSpace(corner).X * side)
	end
	local gap = inner - 1
	if gap <= 0 then return arm end
	return arm - Vector3.new(gap * side, 0, 0)
end

-- Every part in `pieces` (sizesOf's) at `s` times its own size.
local function resize(pieces: { any }, s: number)
	for _, piece in pieces do
		piece.Part.Size = piece.Size * s
		if piece.Mesh and piece.Mesh.MeshType == Enum.MeshType.FileMesh then piece.Mesh.Scale = piece.MeshScale * s end
	end
end

function Hero.Pose(hero, pose: TPose, dt: number)
	local axeMotion = hero.axeMotion
	hero.Clock += dt
	glide(hero, pose, dt)
	follow(hero, pose, dt)
	local s = pose.Scale
	if math.abs(s - hero.Scale) > 1e-4 then
		hero.Scale = s
		resize(hero.Pieces, s)
		for _, item in hero.Held do
			item.Part.Size = item.Size * s
		end
	end
	local bodyDrift = math.abs(s - hero.BodyScale)
	local isStill = s == hero.AskedScale
	hero.AskedScale = s
	if bodyDrift >= BODY_SIZE_STEP or (isStill and bodyDrift > 1e-4) then
		hero.BodyScale = s
		resize(hero.BodyPieces, s)
		hero.Root.Size = Vector3.new(2, 2, 1) * s
	end
	local base = Hero.Base(pose)
	local function world(frame: CFrame): CFrame
		return base * scaled(frame, s)
	end
	-- The root first: a broom reads it for its hover (its frame and the stick the hands go to are this frame's).
	local frames = hero.Frames
	frames.Root = world(CFrame.new(0, 3, 0))
	hero.Root.CFrame = frames.Root

	-- Seated on a mount: carried in its frame (a broom's lift, bank and pitch about the seat, a toad's back, in the
	-- root's space), the chest, head and legs as its seat pose has them (BodyPoseController's Motion.Pose).
	local seatOf = hero.SeatOf
	local seatPose = if seatOf then seatOf(hero.Model, 0, pose.Grip ~= true) else nil
	hero.SeatPose = seatPose
	if dt > 0 then
		hero.Seat += (hero.WantSeat - hero.Seat) * (1 - math.exp(-SEAT.RATE * dt))
	end
	local seat = if seatPose then hero.Seat else 0
	if seatPose then
		local up = CFrame.new(0, 3 * s, 0)
		base = base * up * scaled(seatPose.Frame, s) * up:Inverse()
		pose.Chest += seatPose.Chest
		pose.HeadTurn += seatPose.Look
		pose.HeadPitch += seatPose.Nod
	end

	-- The body in an avatar's units: the hips over the feet, the torso twisted and leaned about them by the swing and
	-- the move, the head on the neck, the legs from the hips, both arms on the weapon (axeMotion's torso space).
	local weapon = hero.Weapon
	local twist, chest, drop = weapon.Body(hero)
	local pelvis = CFrame.new(0, 2 - drop - pose.Drop, 0)
	local torso = pelvis
		* CFrame.Angles(0, twist + pose.Twist, 0)
		* CFrame.Angles(chest + pose.Chest, 0, 0)
		* CFrame.new(0, 1, 0)
	local head = torso
		* CFrame.new(0, 1, 0)
		* CFrame.Angles(0, pose.HeadTurn - math.clamp(twist, -math.rad(55), math.rad(55)), 0)
		* CFrame.Angles(pose.HeadPitch, 0, pose.HeadRoll)
		* CFrame.new(0, 0.5, 0)
	local function leg(side: number, angles: Vector2): CFrame
		local free = pelvis * CFrame.new(side * 0.5, 0, 0) * CFrame.Angles(angles.X, 0, side * angles.Y)
		local hung = free * CFrame.new(0, -1, 0)
		if seat <= 0 then return hung end
		-- A wide mount (the toad) lays each leg itself: where it goes from where it hangs, about the torso's middle as
		-- the body is carried (BodyPoseController's Motion), eased there from the move's.
		local laid = seatPose.Legs
		if laid then
			local astride = pelvis
				* CFrame.new(0, 1, 0)
				* laid[if side > 0 then 1 else 2]
				* CFrame.new(side * 0.5, -2, 0)
			return hung:Lerp(astride, seat)
		end
		-- Astride a broom: about the hip joint's own point (the torso's lower outer corner), the thigh splayed out,
		-- then lifted forward and swung by the seat's kick; what the move asks of it gives way to the seat.
		local kick = seatPose.Kicks[if side > 0 then 1 else 2]
		local unseated = CFrame.Angles(angles.X * (1 - seat), 0, side * angles.Y * (1 - seat))
		return pelvis
			* CFrame.new(side, 0, 0)
			* CFrame.Angles(0, 0, SEAT.SPLAY * side * seat)
			* CFrame.Angles((SEAT.THIGH + kick) * seat, 0, 0)
			* CFrame.new(-side * 0.5, 0, 0)
			* unseated
			* CFrame.new(0, -1, 0)
	end
	local heldFrame = weapon.Held(hero)
	local rightFist, heldLeft = weapon.Fists(hero, heldFrame)
	-- A free left hand follows what the move asks on its spring (a hold's own is exact); seated, it rests on the
	-- mount's grip (the broom's stick, the toad's horns).
	local free = hero.Free
	local hand = pose.Hand
	if not hand and seatPose then
		local stick = seatPose.LeftHand + seatPose.HandUp * SEAT.GRIP_DROP * s
		local onStick = torso:PointToObjectSpace(base:PointToObjectSpace(stick) / s)
		hand = FREE_HAND:Lerp(onStick, seat)
	end
	springTo(free, hand or FREE_HAND, HAND_FOLLOW, 1, dt)
	local leftFist = heldLeft or free.Value
	-- The torso on the ground (the frame a THold's ground values are in): leaned and rolled as Hero.Base does.
	local torsoOnGround = CFrame.Angles(-pose.Lean, 0, 0) * CFrame.Angles(0, 0, pose.Roll) * torso
	local toTorso = torsoOnGround:Inverse()
	local hold = pose.Hold
	if hold then
		heldFrame = if hold.HeldOnGround then toTorso * hold.Held else hold.Held
		rightFist = if hold.RightOnGround then toTorso * hold.Right else hold.Right
		-- A one-handed hold leaves the free hand where it was.
		if hold.Left then leftFist = if hold.LeftOnGround then toTorso * hold.Left else hold.Left end
	end
	-- What it holds (torso space), and where the torso stands, for a move that takes the weapon over to start from
	-- (never a jump) or puts something on the ground.
	local holding = hero.Holding
	holding.Held, holding.Right, holding.Left = heldFrame, rightFist, leftFist
	hero.TorsoOnGround = torsoOnGround
	frames.Torso = world(torso)
	frames.Head = world(head)
	local rightArm, leftArm = axeMotion.ArmFrame(1, rightFist), axeMotion.ArmFrame(-1, leftFist)
	if hero.ArmsIn then
		rightArm, leftArm = armIn(rightArm, 1), armIn(leftArm, -1)
	end
	frames["Right Arm"] = world(torso * rightArm)
	frames["Left Arm"] = world(torso * leftArm)
	frames["Right Leg"] = world(leg(1, pose.Right))
	frames["Left Leg"] = world(leg(-1, pose.Left))
	for name, part in hero.Body do
		if part then part.CFrame = frames[name] end
	end

	-- The flask is held by its belly: grown about it, the palm moved off by what that moves the middle.
	local palm = hero.Palm + (hero.Palm - hero.FlaskMiddle) * (hero.Grow - 1)
	local drawn = world(torso * heldFrame * CFrame.new(-palm))
	-- The jaw turned about its pivot as far as the motion opens it (SkullStaffController's setJaw).
	local jaw = hero.Jaw
	local jawRest = nil
	if jaw then
		local open = pose.Jaw or hero.Motion.Jaw or 0
		jawRest = jaw.Rest * jaw.Pivot * CFrame.Angles(JAW_TURN * open, 0, 0) * jaw.Pivot:Inverse() * jaw.Inverse
	end
	local action = hero.Action
	if action then
		-- The launcher's pieces where frogAction has them (its copy's Handle moved with the drawn one: it rests one
		-- far from the camera), the toadstools lit as it lights them.
		local frogAction = hero.ActionModule
		frogAction.Hold(action)
		local actionHandle = action:FindFirstChild("Handle")
		if actionHandle then actionHandle.CFrame = drawn end
		for _, item in hero.Held do
			local piece = item.Piece
			if piece then
				local shift, fade = frogAction.Shift(action, piece)
				item.Part.CFrame = drawn * scaled(shift * item.Rest, s)
				if fade ~= item.Fade then
					item.Fade = fade
					item.Part.Transparency = fade
				end
				continue
			end
			item.Part.CFrame = drawn * scaled(item.Rest, s)
			local source = item.Source
			if source and source.Transparency ~= item.Fade then
				item.Fade = source.Transparency
				item.Part.Transparency = item.Fade
			end
		end
	elseif weapon == FLASK then
		-- The next potion's look in the hand while a flask is, grown for the big one; every other look hidden.
		local shown = if hero.Motion.IsHolding then hero.Potion else nil
		for _, item in hero.Held do
			local fade = if item.Potion and item.Potion == shown then 0 else 1
			if fade ~= item.Fade then
				item.Fade = fade
				item.Part.Transparency = fade
			end
			if fade > 0 then continue end
			local size = item.Size * s * hero.Grow
			if item.Part.Size ~= size then item.Part.Size = size end
			item.Part.CFrame = drawn * scaled(item.Rest, s)
		end
	else
		for _, item in hero.Held do
			item.Part.CFrame = drawn * scaled(if item.IsJaw and jawRest then jawRest else item.Rest, s)
		end
	end
	hero.Drawn = drawn
	hero.Host.CFrame = drawn

	-- The tail: each piece turned about its own pivot after the ones before it, swaying, lifted by the run and
	-- whipped by each blow. The skulls swing on their pivots.
	local clock = hero.Clock
	local whip = ring(clock - hero.WhipAt, hero.Whip, 2.2, 0.45)
	local chain = CFrame.identity
	for index, rider in hero.Tail do
		local on = frames[rider.On]
		local pivot = rider.Rest * (rider.Pivot or CFrame.identity)
		local sway = math.sin(clock * (Hero.TAIL_RATE + pose.Run * 4) - index * 0.55) * (0.07 + 0.05 * pose.Run)
		local lift = -(0.05 + 0.13 * pose.Tail) - whip * 0.18
		chain = chain * pivot * CFrame.Angles(lift, sway, 0) * pivot:Inverse()
		rider.Part.CFrame = on * scaled(chain * rider.Rest, s)
	end
	for index, rider in hero.Swings do
		local on = frames[rider.On]
		local pivot = rider.Rest * rider.Pivot
		local swing = whip * 0.6 * (if index % 2 == 0 then 1 else -0.8)
			+ math.sin(clock * 9 * math.max(pose.Run, 0.15) + index) * 0.25 * pose.Run
		rider.Part.CFrame = on * scaled(pivot * CFrame.Angles(swing, 0, swing * 0.3) * pivot:Inverse() * rider.Rest, s)
	end
	for _, rider in hero.Riders do
		rider.Part.CFrame = frames[rider.On] * scaled(rider.Rest, s)
	end

	-- The wings: the game's Wings write each joint's Transform; each handle is placed where its Motor6D puts it.
	local wingJoints = hero.WingJoints
	if wingJoints then
		hero.JointsModule.Step(wingJoints, dt, clock, hero.Root, hero.Beat, pose.Glide)
		for _, piece in hero.WingParts do
			local weld = piece.Weld
			local on = weld.Part0
			if on then piece.Handle.CFrame = on.CFrame * weld.C0 * weld.Transform * weld.C1:Inverse() end
		end
	end
	-- The spitter shoulders: the game's Spitters write each joint's Transform on its own clock (os.clock, as its cues
	-- are told); each handle is placed where its Motor6D puts it.
	local spitters = hero.Spitters
	if spitters then
		hero.SpittersModule.Step(spitters, dt, os.clock(), hero.Root)
		for _, piece in hero.SpitterParts do
			local weld = piece.Weld
			local on = weld.Part0
			if on then piece.Handle.CFrame = on.CFrame * weld.C0 * weld.Transform * weld.C1:Inverse() end
		end
	end

	-- What floats: each group follows where its part would carry it on a spring (so it trails a move and settles
	-- after), bobbing and swaying on its own clock, kicked up by a blow, its turn the part's.
	for name, group in hero.Floats do
		local tune = FLOAT[name]
		local on = frames[group.On]
		local first = group.Pieces[1]
		local anchor = on * scaled(first.Rest, s)
		local state = group.Spring
		if not state then
			state = { Value = anchor.Position, Speed = Vector3.zero }
			group.Spring = state
		end
		springTo(state, anchor.Position, tune.Rate, tune.Damping, dt)
		local bob = Vector3.new(0, tune.Bob * math.sin(clock * tune.BobRate * 2 * math.pi) + whip * 0.25, 0) * s
		local sway = tune.Sway * math.sin(clock * tune.SwayRate * 2 * math.pi)
		local carried = CFrame.new(state.Value + bob) * CFrame.Angles(0, sway, 0) * anchor.Rotation
		for _, rider in group.Pieces do
			rider.Part.CFrame = carried * anchor:ToObjectSpace(on * scaled(rider.Rest, s))
		end
	end
end

return Hero
