-- The Mini GOOBER's moving parts (MiniGoober/mini_goober.py's bones): a small butler floating beside its wearer's
-- head, riding the body's root (never the Torso, which every clip and lean moves), written in the root's own space:
-- its trail and lean come from the body's eased speed, never from a point chased through the world. It bobs, blinks,
-- glances about and leans into its flight, its thruster swinging the other way and its arms and bow tie dragged after.
-- Its trick is one act (Throw): it notices, its cap is popped off by the thing coming up out of its head, it winds up
-- and throws, and the cap comes down on it. Every channel is a spring toward where the act or the idle puts it, so
-- nothing is set in one frame and the parts never move in step. Every turn stays inside rig.json's limits. His lights
-- are the trick's (EquipmentTricksController's Service, through Local's glows), and so is all that the act throws: it is
-- told each beat (TShow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local RAD = math.pi / 180
local TAU = math.pi * 2

export type TFace =
	"Neutral"
	| "Blink"
	| "LookLeft"
	| "LookRight"
	| "Glad"
	| "Cheer"
	| "Wow"
	| "Worried"
	| "Panic"
	| "Alarm"
type TGood = TricksCore.TGood
-- What the act tells whoever draws its throw: the thing coming up out of the head open at `crown`, where it is held over
-- it each frame and at what share of its size, and the cap back on.
export type TShow = {
	OnPop: (crown: CFrame) -> (),
	OnHeld: (at: CFrame, scale: number) -> (),
	OnClink: (crown: CFrame) -> (),
}

-- The act's beats, seconds from its start: the cap pops and the thing comes up, the wind-up begins, it leaves (when both
-- sides time its flight from), the cap is back on, and it is over.
local Act = table.freeze({
	POP = 0.2,
	WIND = 0.42,
	THROW = TricksCore.TRICKS.Service.THROW,
	CAP_ON = 1.26,
	DONE = 2.3,
})

-- The beats that set something off once, in order.
local BEATS = table.freeze({ Act.POP, Act.THROW, Act.CAP_ON })

local Tune = table.freeze({
	-- The body's speed is eased this fast (a share a second); it trails TRAIL studs a stud a second, TRAIL_MOST at most.
	SPEED_EASE = 9,
	TRAIL = 0.028,
	TRAIL_MOST = 0.45,
	-- It leans into its flight (radians a stud a second), and its thruster swings the other way.
	LEAN = 0.95 * RAD,
	LEAN_MOST = 15 * RAD,
	-- As the body turns it trails round it at its own distance, on a spring, banking into its swing.
	SWING_FOLLOW = 8,
	SWING_DAMPING = 0.7,
	SWING_MOST = 80 * RAD,
	BANK = 0.05,
	-- It bobs on two slow waves out of step, so no two bobs are the same size.
	BOB = 0.1,
	BOB_HZ = 0.43,
	BOB_SMALL = 0.035,
	BOB_SMALL_HZ = 0.71,
	-- The glances: how long between them, how far the head turns, how long it looks. The eyes go first, this long ahead.
	GLANCE_EVERY = NumberRange.new(1.6, 3.6),
	GLANCE_TURN = NumberRange.new(16 * RAD, 38 * RAD),
	GLANCE_HOLD = NumberRange.new(0.7, 1.5),
	EYES_AHEAD = 0.14,
	-- Its wearer's camera is behind them both, so its face is turned back to them now and then (one glance in BACK_ODDS),
	-- once a thing has landed, and as long as they are hurt: this far round, past its wearer's side.
	BACK = 128 * RAD,
	BACK_ODDS = 3,
	BACK_FROM = 0.3,
	BLINK_EVERY = NumberRange.new(2.4, 4.6),
	BLINK = 0.1,
	-- The channels' springs: { radians a second, damping }.
	RISE = { 15, 0.55 },
	PITCH = { 17, 0.55 },
	TURN = { 13, 0.72 },
	NOD = { 20, 0.55 },
	HEAD = { 14, 0.75 },
	ARM = { 19, 0.42 },
	TIE = { 21, 0.28 },
	THRUSTER = { 13, 0.4 },
	THRUST_LEAN = 1.2,
	-- The head rides the bob this far, this many seconds late, and tilts this share of a glance.
	HEAD_BOB = 1.6 * RAD,
	HEAD_LATE = 0.35,
	TILT_SHARE = 0.14,
	-- At rest the arms hang a little out and sway; the air drags them back (radians a stud a second, at most DRAG_MOST).
	ARM_OUT = 9 * RAD,
	ARM_SWAY = 4 * RAD,
	ARM_DRAG = 1.3 * RAD,
	DRAG_MOST = 30 * RAD,
	-- The notice: it dips, tucks its chin and presses its arms down; then the pop throws it up (studs a second).
	DIP = -0.26,
	TUCK = 8 * RAD,
	ARMS_PRESSED = -24 * RAD,
	NOTICE_TURN = 0.4,
	LIFT = 0.1,
	ARMS_OPEN = 70 * RAD,
	POP_KICK = 4.6,
	-- The wind-up: leaned back, both arms up and out; the throw: whipped forward, the arms flung down the way it goes.
	WIND_PITCH = 20 * RAD,
	WIND_RISE = 0.22,
	THROW_PITCH = -27 * RAD,
	THROW_SECONDS = 0.16,
	ARMS_UP = 96 * RAD,
	ARMS_THROWN = 82 * RAD,
	-- The cap is popped to CAP_HIGH studs over its seat and falls back on it with a bounce, turning once round.
	CAP_HIGH = 2.75,
	CAP_FREE = 0.6,
	CAP_BOUNCE = 0.12,
	CAP_BOUNCE_SECONDS = 0.16,
	-- What each beat knocks (its own speed, studs or radians a second): the bow tie at all three, the body whipped
	-- forward by the throw, the head and the body by the cap coming down.
	POP_TIE = 9,
	THROW_TIE = -8,
	THROW_KICK = -9,
	CLANK_TIE = 6,
	CLANK_NOD = -7.8,
	CLANK = -2.6,
	-- The thing in the air over its head until it is thrown: this far over the cap's seat, out of the head in GROW.
	GOOD_HIGH = 0.95,
	GROW = 0.2,
	-- Its wearer hurt: it hovers a little nearer, its arms up at its mouth, trembling by turns.
	FRET_ARMS = 58 * RAD,
	FRET_HZ = 2.6,
	FRET = 9 * RAD,
	-- The limits the model was posed at (rig.json).
	NOD_MOST = 6 * RAD,
	TILT_MOST = 4 * RAD,
	TURN_MOST = 60 * RAD,
	TIE_MOST = 15 * RAD,
	SWING_BACK = -40 * RAD,
	SWING_AHEAD = 95 * RAD,
	OUT_MOST = 100 * RAD,
	THRUSTER_MOST = 12 * RAD,
	-- A beat this late (a body stepped again after a while out of sight) is skipped.
	LATE = 0.15,
	-- Longer than this between two frames is taken as this.
	MAX_DT = 1 / 20,
})

type TSpring = { Value: number, Speed: number }
type TLink = { Piece: equipmentPieces.TPiece, Pivot: CFrame, Unpivot: CFrame }

export type TRig = {
	Body: equipmentPieces.TPiece,
	Root: BasePart,
	Spot: CFrame,
	Head: TLink,
	Cap: TLink,
	Screen: TLink?,
	ArmL: TLink?,
	ArmR: TLink?,
	Tie: TLink?,
	Thruster: TLink?,
	-- Its middle in its spot's space, which it leans and turns about.
	Middle: Vector3,
	Phase: number,
	Velocity: Vector3,
	Swung: number?,
	SwingSpeed: number,
	Rise: TSpring,
	Pitch: TSpring,
	Turn: TSpring,
	Nod: TSpring,
	HeadTurn: TSpring,
	SwingL: TSpring,
	SwingR: TSpring,
	OutL: TSpring,
	OutR: TSpring,
	TieTurn: TSpring,
	ThrusterX: TSpring,
	ThrusterZ: TSpring,
	-- The act on: when it began, what it throws and where (world), who draws it, and the last of its beats (BEATS) given.
	ActAt: number?,
	Good: TGood?,
	Target: Vector3?,
	Show: TShow?,
	Beat: number,
	GlanceAt: number,
	GlanceUntil: number,
	Glance: number,
	Glances: number,
	IsBack: boolean,
	BlinkAt: number,
	IsFretting: boolean,
	Face: TFace?,
	-- The head's frame as last drawn, in the spot's space.
	HeadFrame: CFrame,
}

local MiniGoober = {}

-- The face it makes as it is told what to throw, and once it is thrown. Its voice is named for the first
-- (Sounds.Equipment.Goober.Voice).
local FACES: { [TGood]: { Making: TFace, After: TFace } } = table.freeze({
	MedKit = { Making = "Panic", After = "Glad" },
	Bomb = { Making = "Alarm", After = "Cheer" },
	GoldBag = { Making = "Wow", After = "Glad" },
})

-- What voices the act reads its beats and faces here (EquipmentTricksController's Service, on its own clock, seen or not).
MiniGoober.Act = Act
MiniGoober.Faces = FACES

local random = Random.new()

local function at(value: number): TSpring
	return { Value = value, Speed = 0 }
end

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- `angle` as shown: itself near rest, easing toward `most` and never reaching it.
local function soft(angle: number, most: number): number
	return most * math.tanh(angle / most)
end

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

-- Stepped finely: a stiff spring over one long frame flies off.
local function step(spring: TSpring, target: number, tune: { number }, dt: number): number
	local omega, damping = tune[1], tune[2]
	local steps = math.ceil(dt * 120)
	local h = dt / steps
	for _ = 1, steps do
		spring.Speed += (omega * omega * (target - spring.Value) - 2 * damping * omega * spring.Speed) * h
		spring.Value += spring.Speed * h
	end
	return spring.Value
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function linkOf(piece: equipmentPieces.TPiece): TLink?
	local pivot = piece.Pivot
	if not pivot then return nil end
	local spot = CFrame.new((piece.Attachment.CFrame:Inverse() * pivot.CFrame).Position)
	return { Piece = piece, Pivot = spot, Unpivot = spot:Inverse() }
end

-- The Mini GOOBER's parts among `parts` (one piece's), or nil when they are not it.
function MiniGoober.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local named: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		named[piece.Accessory.Name] = piece
	end
	local body = named.MiniGoober
	if not body or not named.Head or not named.Cap then return nil end
	local head, cap = linkOf(named.Head), linkOf(named.Cap)
	local weld = body.Weld
	local character = if weld and weld.Part0 then weld.Part0.Parent else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not head or not cap or not weld or not root or not root:IsA("BasePart") then return nil end
	-- Every piece rides the root, at the spot it was welded to on the Torso: an R6 Torso is the root at rest.
	for _, piece in parts do
		local held = piece.Weld
		if held then held.Part0 = root end
	end

	local function link(name: string): TLink?
		local piece = named[name]
		return if piece then linkOf(piece) else nil
	end
	return {
		Body = body,
		Root = root,
		Spot = weld.C0,
		Head = head,
		Cap = cap,
		Screen = link("Screen"),
		ArmL = link("ArmL"),
		ArmR = link("ArmR"),
		Tie = link("BowTie"),
		Thruster = link("Thruster"),
		Middle = head.Pivot.Position,
		Phase = random:NextNumber(0, 100),
		Velocity = Vector3.zero,
		Swung = nil,
		SwingSpeed = 0,
		Rise = at(0),
		Pitch = at(0),
		Turn = at(0),
		Nod = at(0),
		HeadTurn = at(0),
		SwingL = at(0),
		SwingR = at(0),
		OutL = at(Tune.ARM_OUT),
		OutR = at(Tune.ARM_OUT),
		TieTurn = at(0),
		ThrusterX = at(0),
		ThrusterZ = at(0),
		ActAt = nil,
		Good = nil,
		Target = nil,
		Show = nil,
		Beat = 0,
		GlanceAt = 0,
		GlanceUntil = 0,
		Glance = 0,
		Glances = 0,
		IsBack = false,
		BlinkAt = 0,
		IsFretting = false,
		Face = nil,
		HeadFrame = CFrame.identity,
	}
end

-- Throws `good` toward `target` (world): the act begins at `now`, `show` told each beat.
function MiniGoober.Throw(rig: TRig, good: TGood, target: Vector3, now: number, show: TShow)
	rig.ActAt = now
	rig.Good = good
	rig.Target = target
	rig.Show = show
	rig.Beat = 0
end

-- Whether its wearer is hurt: it frets.
function MiniGoober.SetFretting(rig: TRig, isFretting: boolean)
	rig.IsFretting = isFretting
end

-- The top of its head, open under the popped cap (world).
local function crownOf(rig: TRig): CFrame
	return rig.Root.CFrame * rig.Spot * rig.HeadFrame * rig.Cap.Pivot
end

-- Where what it throws is held over its head, `age` seconds into the act (world), and at what share of its size: shot out
-- of the head past where it stays, and back.
local function heldAt(rig: TRig, age: number): (CFrame, number)
	local out = math.min((age - Act.POP) / Tune.GROW, 1)
	local rise = 1 + 1.9 * (out - 1) ^ 3 + 0.9 * (out - 1) ^ 2
	local high = (Tune.GOOD_HIGH * rise - 0.2 * (1 - out)) * rig.Body.Scale
	-- The flat kit is thrown at its wearer, side on to their camera: its cross is turned to it.
	local side = if rig.Good == "MedKit" then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	return crownOf(rig) * CFrame.new(0, high, 0) * side, 0.2 + 0.8 * smooth(out)
end

local function setFace(rig: TRig, face: TFace)
	if rig.Face == face then return end
	rig.Face = face
	if rig.Screen then equipmentPieces.ShowFace(rig.Screen.Piece, face) end
end

-- The face, and the head's turn asked by a glance.
local function look(rig: TRig, now: number, age: number?): number
	local good = rig.Good
	if age and good and age < Act.DONE then
		local faces = FACES[good]
		setFace(rig, if age < Act.THROW + 0.12 then faces.Making else faces.After)
		return 0
	end
	if now >= rig.GlanceAt then
		if rig.GlanceAt > 0 then
			rig.Glance = between(Tune.GLANCE_TURN) * (if rig.Glance > 0 then -1 else 1)
			rig.GlanceUntil = now + between(Tune.GLANCE_HOLD)
			rig.Glances += 1
			rig.IsBack = rig.Glances % Tune.BACK_ODDS == 0
		end
		rig.GlanceAt = math.max(rig.GlanceUntil, now) + between(Tune.GLANCE_EVERY)
	end
	if now >= rig.BlinkAt + Tune.BLINK then rig.BlinkAt = now + between(Tune.BLINK_EVERY) end

	local isGlancing = now < rig.GlanceUntil
	-- The eyes lead the head there, and come back to the front before it does.
	local isLooking = isGlancing and now < rig.GlanceUntil - Tune.EYES_AHEAD
	if now >= rig.BlinkAt then
		setFace(rig, "Blink")
	elseif rig.IsFretting then
		setFace(rig, "Worried")
	elseif isGlancing and rig.IsBack then
		setFace(rig, "Glad")
	elseif isLooking then
		-- A glance over 0 turns the head to its own left; the faces are named from in front of it, where that is the right.
		setFace(rig, if rig.Glance > 0 then "LookRight" else "LookLeft")
	else
		setFace(rig, "Neutral")
	end
	return if isGlancing and not rig.IsBack then rig.Glance else 0
end

-- The cap over its seat `age` seconds into the act: how high, and how far round.
local function capAt(age: number?): (number, number)
	if not age or age < Act.POP then return 0, 0 end
	if age < Act.CAP_ON then
		local u = (age - Act.POP) / (Act.CAP_ON - Act.POP)
		return Tune.CAP_HIGH * 4 * u * (1 - u), TAU * smooth(u)
	end
	local u = (age - Act.CAP_ON) / Tune.CAP_BOUNCE_SECONDS
	return if u < 1 then Tune.CAP_BOUNCE * 4 * u * (1 - u) else 0, 0
end

-- What a beat knocks, and whoever draws the throw told of it.
local function beat(rig: TRig, index: number)
	local show = rig.Show
	if index == 1 then
		rig.Rise.Speed += Tune.POP_KICK
		rig.TieTurn.Speed += Tune.POP_TIE
		if show then show.OnPop(crownOf(rig)) end
	elseif index == 2 then
		rig.Pitch.Speed += Tune.THROW_KICK
		rig.TieTurn.Speed += Tune.THROW_TIE
	else
		rig.Rise.Speed += Tune.CLANK
		rig.Nod.Speed += Tune.CLANK_NOD
		rig.TieTurn.Speed += Tune.CLANK_TIE
		if show then show.OnClink(crownOf(rig)) end
	end
end

-- Where the act on or the idle wants each channel.
type TWanted = { Rise: number, Pitch: number, Nod: number, Turn: number, Swing: number, Out: number }

local wanted: TWanted = { Rise = 0, Pitch = 0, Nod = 0, Turn = 0, Swing = 0, Out = 0 }

local function want(rise: number, pitch: number, nod: number, swing: number, out: number)
	wanted.Rise, wanted.Pitch, wanted.Nod, wanted.Swing, wanted.Out = rise, pitch, nod, swing, out
end

-- Fills `wanted` for `age` seconds into the act (nil: none on). `behind`: how far its trail round the body has it turned.
local function choose(rig: TRig, now: number, age: number?, behind: number)
	want(0, 0, 0, if rig.IsFretting and not age then Tune.FRET_ARMS else 0, Tune.ARM_OUT)
	-- Round by its wearer's side, whichever side of them it floats on.
	local back = Tune.BACK * math.sign(rig.Spot.Position.X + rig.Middle.X)
	if not age then
		wanted.Turn = if rig.IsFretting or (rig.IsBack and now < rig.GlanceUntil) then back else 0
		return
	end
	if age >= Act.THROW + Tune.BACK_FROM then
		wanted.Turn = back
		return
	end

	local target = rig.Target
	local toward = if target then (rig.Root.CFrame * rig.Spot):PointToObjectSpace(target) - rig.Middle else Vector3.zero
	-- What is right over or in it has no side to turn to.
	local isAside = toward.X * toward.X + toward.Z * toward.Z > 0.25
	local aim = if isAside then wrap(math.atan2(-toward.X, -toward.Z) - behind) else 0
	wanted.Turn = if age < Act.POP then aim * Tune.NOTICE_TURN else aim
	if age < Act.POP then
		want(Tune.DIP, 0, -Tune.TUCK, Tune.ARMS_PRESSED, Tune.ARM_OUT)
	elseif age < Act.WIND then
		want(Tune.LIFT, 0, Tune.TUCK, 0, Tune.ARMS_OPEN)
	elseif age < Act.THROW then
		want(Tune.WIND_RISE, Tune.WIND_PITCH, Tune.TUCK, 0, Tune.ARMS_UP)
	elseif age < Act.THROW + Tune.THROW_SECONDS then
		want(-Tune.LIFT, Tune.THROW_PITCH, -Tune.TUCK, Tune.ARMS_THROWN, Tune.ARM_OUT)
	end
end

-- The body's speed in its own space, eased, and how far round it the trail is left behind.
local function follow(rig: TRig, dt: number): (Vector3, number)
	local root = rig.Root.CFrame
	local speed = root:VectorToObjectSpace(rig.Root.AssemblyLinearVelocity)
	rig.Velocity += (speed - rig.Velocity) * (1 - math.exp(-Tune.SPEED_EASE * dt))

	local ahead = root.LookVector
	local heading = math.atan2(-ahead.X, -ahead.Z)
	local swung = rig.Swung or heading
	local omega = Tune.SWING_FOLLOW
	rig.SwingSpeed += (wrap(heading - swung) * omega * omega - rig.SwingSpeed * 2 * Tune.SWING_DAMPING * omega) * dt
	local behind = wrap(swung + rig.SwingSpeed * dt - heading)
	rig.Swung = heading + behind
	return rig.Velocity, soft(behind, Tune.SWING_MOST)
end

-- `link` turned by `turn` about its pivot, in what carries it.
local function move(link: TLink?, carrier: CFrame, turn: CFrame)
	if link then equipmentPieces.Move(link.Piece, carrier * link.Pivot * turn * link.Unpivot) end
end

-- An arm swung forward (about X) and out to its own side.
local function moveArm(link: TLink?, frame: CFrame, side: number, swing: number, out: number)
	move(
		link,
		frame,
		CFrame.Angles(0, 0, side * math.clamp(out, 0, Tune.OUT_MOST))
			* CFrame.Angles(math.clamp(swing, Tune.SWING_BACK, Tune.SWING_AHEAD), 0, 0)
	)
end

local function moveHead(rig: TRig, frame: CFrame, phase: number)
	-- It rides the bob a beat late, and tilts as it glances.
	local late = Tune.HEAD_BOB * math.sin((phase - Tune.HEAD_LATE) * Tune.BOB_HZ * TAU)
	local turn = soft(rig.HeadTurn.Value, Tune.TURN_MOST)
	local nod = soft(rig.Nod.Value + late, Tune.NOD_MOST)
	local tilt = soft(turn * Tune.TILT_SHARE, Tune.TILT_MOST)
	local head = frame * rig.Head.Pivot * CFrame.fromEulerAnglesYXZ(nod, turn, tilt) * rig.Head.Unpivot
	rig.HeadFrame = head
	equipmentPieces.Move(rig.Head.Piece, head)
	if rig.Screen then equipmentPieces.Move(rig.Screen.Piece, head) end
end

-- On its seat the cap is the head's; in the air it is its own, upright over where the head was, never whipped with it.
local function moveCap(rig: TRig, frame: CFrame, age: number?, facing: number)
	local cap = rig.Cap
	local seat = rig.HeadFrame * cap.Pivot
	local high, round = capAt(age)
	if high > 0 then
		local over = frame * rig.Middle + Vector3.yAxis * (cap.Pivot.Position.Y - rig.Middle.Y)
		local free = smooth(high / Tune.CAP_FREE)
		seat = seat:Lerp(CFrame.new(over) * CFrame.Angles(0, facing, 0), free)
			* CFrame.new(0, high * rig.Body.Scale, 0)
			* CFrame.Angles(0, round, 0)
	end
	equipmentPieces.Move(cap.Piece, seat * cap.Unpivot)
end

-- What hangs, dragged by the flight and by its own bob, each arm a beat of its own.
local function moveArms(rig: TRig, dt: number, frame: CFrame, phase: number, isIdle: boolean)
	local drag = soft(rig.Velocity.Z * Tune.ARM_DRAG, Tune.DRAG_MOST)
	local sway = Tune.ARM_SWAY * math.sin(phase * Tune.BOB_HZ * TAU + 0.9)
	local fret = if rig.IsFretting and isIdle then Tune.FRET * math.sin(phase * Tune.FRET_HZ * TAU) else 0
	local swing = wanted.Swing + drag
	local out = wanted.Out + math.abs(drag) * 0.3
	-- Its left is -X: out turns it there.
	moveArm(rig.ArmL, frame, -1, step(rig.SwingL, swing + sway + fret, Tune.ARM, dt), step(rig.OutL, out, Tune.ARM, dt))
	moveArm(
		rig.ArmR,
		frame,
		1,
		step(rig.SwingR, swing - sway * 0.7 - fret, Tune.ARM, dt),
		step(rig.OutR, out, Tune.ARM, dt)
	)
end

-- One frame of `rig`.
function MiniGoober.Step(rig: TRig, dt: number, now: number)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 or not rig.Root.Parent then return end
	-- Read off its weld each frame: ADJUST moves it there in place (equipmentPieces.Readjust).
	local weld = rig.Body.Weld
	if weld then rig.Spot = weld.C0 end
	local age = if rig.ActAt then now - rig.ActAt else nil
	if age and age >= Act.DONE then
		rig.ActAt = nil
		age = nil
	end

	local velocity, behind = follow(rig, dt)
	local glance = look(rig, now, age)
	choose(rig, now, age, behind)
	while age and rig.Beat < #BEATS and age >= BEATS[rig.Beat + 1] do
		rig.Beat += 1
		if age - BEATS[rig.Beat] < Tune.LATE then beat(rig, rig.Beat) end
	end

	local leanX = soft(velocity.Z * Tune.LEAN, Tune.LEAN_MOST)
	local leanZ = soft(-velocity.X * Tune.LEAN + rig.SwingSpeed * Tune.BANK, Tune.LEAN_MOST)
	local pitch = step(rig.Pitch, wanted.Pitch, Tune.PITCH, dt)
	local turn = step(rig.Turn, rig.Turn.Value + wrap(wanted.Turn - rig.Turn.Value), Tune.TURN, dt)
	step(rig.Nod, wanted.Nod, Tune.NOD, dt)
	step(rig.HeadTurn, glance, Tune.HEAD, dt)

	local phase = rig.Phase + now
	local high = step(rig.Rise, wanted.Rise, Tune.RISE, dt)
		+ Tune.BOB * math.sin(phase * Tune.BOB_HZ * TAU)
		+ Tune.BOB_SMALL * math.sin(phase * Tune.BOB_SMALL_HZ * TAU + 1)
	local lag = -velocity * Tune.TRAIL
	local far = lag.Magnitude
	if far > 1e-3 then
		lag *= soft(far, Tune.TRAIL_MOST) / far
	end

	-- Round the root's upright line at its own distance, then leaned and turned about its middle.
	local axis = CFrame.new(-rig.Spot.Position)
	local middle = CFrame.new(rig.Middle)
	local frame = CFrame.new(lag + Vector3.yAxis * high)
		* axis
		* CFrame.Angles(0, behind, 0)
		* axis:Inverse()
		* middle
		* CFrame.fromEulerAnglesYXZ(leanX + pitch, turn, leanZ)
		* middle:Inverse()
	equipmentPieces.Move(rig.Body, frame)
	moveHead(rig, frame, phase)
	moveCap(rig, frame, age, behind + turn)
	moveArms(rig, dt, frame, phase, age == nil)
	move(rig.Tie, frame, CFrame.Angles(0, 0, soft(step(rig.TieTurn, 0, Tune.TIE, dt), Tune.TIE_MOST)))
	-- Its thruster swings against the lean.
	local thrustX = step(rig.ThrusterX, -leanX * Tune.THRUST_LEAN - pitch * 0.5, Tune.THRUSTER, dt)
	local thrustZ = step(rig.ThrusterZ, -leanZ * Tune.THRUST_LEAN, Tune.THRUSTER, dt)
	move(rig.Thruster, frame, CFrame.Angles(soft(thrustX, Tune.THRUSTER_MOST), 0, soft(thrustZ, Tune.THRUSTER_MOST)))

	local show = rig.Show
	if show and age and age >= Act.POP and age < Act.THROW then show.OnHeld(heldAt(rig, age)) end
end

return MiniGoober
