-- The Boulder as it is seen (PlanWeapons.md, "The Boulder: what to build"): a rock of pieces, every piece a copy of the
-- game's model's own (Models.Guns.Mythic.Boulder for throws 4 to 8, BoulderSmall for 1 to 3: Models.md 67), so the rock
-- is formed from its pieces and bursts back into them.
-- Over the palm: its amber heart swells, then its stones are torn out of the floor round its holder one after another
-- and swing up round it to their places, its crystals grow out of the heart and its debris drops in under the break,
-- dust and amber gathering round it all the while. Stones circle it trailing amber; on its holder's own screen they
-- close on it as a ring through the timed window, which a glint and a beating glow mark; a timed press bursts out of
-- it and rushes it whole, a cracked rock drops its ring. Every piece rides its rock's heart on a Weld, written only when
-- its place in the rock changes, so a whole rock costs its heart's one write a frame.
-- Thrown, it tumbles down its line trailing amber, its debris strung out behind, knocking a stone off into each body
-- it goes through, and bursts where it stops: every piece flung out, bouncing and settling, over the Gargoyle's blow on
-- the floor (its slam, its square ring, the floor broken and its bricks thrown) and the bodies it kills thrown out of
-- it (Utils/blasts). Its look is the Gargoyle's (gargoyleFx and the GargoyleFx kit's templates), its weapon's class.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoulderCore = require(ReplicatedStorage.GlobalShared.Core.BoulderCore)
local blasts = require(script.Parent.blasts)
local fxBudget = require(script.Parent.fxBudget)
local gargoyleFx = require(script.Parent.gargoyleFx)
local heldRide = require(script.Parent.heldRide)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local boulderFx = {}

-- Called where a rock bursts (its middle, the floor under it or nil, its throw's stage and whether it was timed), where
-- it goes through a body, and on a holder's timed press and cracked rock: for the view's shakes (BoulderController).
-- This module plays nothing, so its previews run with no bank.
boulderFx.OnBurst = nil :: ((at: Vector3, floor: Vector3?, stage: number, isTimed: boolean) -> ())?
boulderFx.OnPlough = nil :: ((at: Vector3, stage: number) -> ())?
-- Called on every beat a sound voices (its sounds' module): "Ignite", "Tear" and "Click" (each stone torn out of the
-- floor and snapping into place), "Grow" (the crystals), "Window" (its holder's own screen only), "Perfect" and "Crack"
-- (its holder's press), "Snap", "Throw" (as it leaves the palm), "Plough", "Burst" and "Bounce" (a loose piece's first
-- hit on the floor). `part` is the rock's heart, which flies from the Throw to the Burst: what rides it is cut there.
boulderFx.OnCue = nil :: ((cue: string, at: Vector3, stage: number, part: BasePart?) -> ())?

local UP = Vector3.yAxis
local AMBER = Color3.fromRGB(255, 171, 46)
local HOT = Color3.fromRGB(255, 236, 200)
local MODEL_RARITY = "Mythic"

local Tune = table.freeze({
	-- The mask's glow (EmissiveStrength) a throw (the eight's), its stone burnt darker as it grows (the colour map's
	-- tint, its stones and debris only: the amber is the mask's, and burns the brighter for it), the glow on a timed rock,
	-- a cracked one, and the flare as a rock comes whole or snaps. The lights it casts are tuned for a glow of GLOW_MID
	-- and grow with its glow.
	GLOWS = { 1.2, 1.6, 2.1, 2.7, 3.4, 4.2, 5.1, 6.2 },
	BURNT = { 1, 0.95, 0.9, 0.84, 0.78, 0.72, 0.65, 0.58 },
	GLOW_MID = 3.2,
	GLOW_TIMED = 1.35,
	GLOW_CRACKED = 0.35,
	GLOW_FLARE = 3,
	GLOW_FLARE_SECONDS = 0.3,
	-- A glow is written when it moves this much.
	GLOW_STEP = 0.08,
	-- The seams open with the power (a stage's Spread, studs at its size, times this).
	SPREAD = 3,
	-- The forming, shares of the wait between two throws after the last: the heart swells from HEART_FROM to
	-- HEART_WHOLE (overshooting a little), each stone leaves the floor between STONES_FROM and STONES_UNTIL in its join
	-- order and flies STONE_FLIGHT of the wait, the crystals grow from CRYSTALS_FROM, the debris drops in from DEBRIS_FROM,
	-- and everything is whole by WHOLE (BoulderCore's window closing).
	HEART_FROM = 0.18,
	HEART_WHOLE = 0.36,
	STONES_FROM = 0.2,
	STONES_UNTIL = 0.58,
	STONE_FLIGHT = 0.28,
	CRYSTALS_FROM = 0.68,
	DEBRIS_FROM = 0.76,
	WHOLE = BoulderCore.Tune.WINDOW_CLOSE,
	-- A part grows with an overshoot (a back-out ease: 1.4 is 7% past), and smaller than FORM_LEAST it is not drawn.
	OVERSHOOT = 1.4,
	FORM_LEAST = 0.03,
	-- A torn stone starts on the floor TEAR_NEAR to TEAR_FAR studs from its holder's feet (times the drawn size), on
	-- the rock's side of them within TEAR_SPREAD of it (so it never swirls up through the body), and lands with a little
	-- overshoot past its place (LAND_OVERSHOOT, a back-out ease's). The floor is looked for from TEAR_LOOK_UP over the
	-- feet; none torn over TEAR_RANGE studs from the camera (the stones swell in where they sit instead).
	TEAR_NEAR = 2,
	TEAR_FAR = 4.5,
	TEAR_SPREAD = math.rad(70),
	TEAR_LOOK_UP = 3,
	TEAR_RANGE = 90,
	LAND_OVERSHOOT = 1.1,
	-- A torn stone does not fly straight up: it swings round the rock to its place, the short way round and VORTEX_TURNS
	-- of a turn more (a share), out at VORTEX_REACH of the rock's half width, rising to VORTEX_RISE half widths over its
	-- place, tumbling VORTEX_SPIN turns, for VORTEX_SNAP of its flight; then it settles in from the circle with the
	-- back-out landing. Every RIBBON_EVERY-th one trails a ribbon (the kit's Shard) while it flies. Each stone's whole
	-- way round (up to 1.5 turns, the long way) and two turns of tumble in a third of a second were a blur (round 3).
	VORTEX_TURNS = NumberRange.new(0.1, 0.3),
	RIBBON_EVERY = 2,
	VORTEX_REACH = 1.6,
	VORTEX_RISE = 0.35,
	VORTEX_SPIN = 0.6,
	VORTEX_SNAP = 0.72,
	VORTEX_APPROACH = 0.45,
	-- Each stone snapping in pulses the rock: its glow up PULSE_GLOW, its size PULSE_SIZE, gone over PULSE_SECONDS.
	PULSE_GLOW = 1.6,
	PULSE_SIZE = 0.035,
	PULSE_SECONDS = 0.14,
	-- A tear throws the floor's dust and chips (the kit's Settle and Chips) and, every TEAR_CRATER_EVERY-th stone,
	-- breaks the floor TEAR_CRATER studs round where it left; every stone snapping into place a blink, amber pixels and
	-- grit out of its seam (the kit's Wake) and a puff of its dust.
	TEAR = { Dust = NumberRange.new(1, 2), Grit = NumberRange.new(2, 3) },
	TEAR_CHIPS = { Chips = NumberRange.new(2, 3), Grit = NumberRange.new(1, 2) },
	TEAR_CRATER_EVERY = 9,
	TEAR_CRATER = 1.1,
	TEAR_CRATER_HOLD = 0.7,
	LAND = { Core = NumberRange.new(1, 1), Cracks = NumberRange.new(1, 2), Grit = NumberRange.new(1, 2) },
	LAND_PUFF = { Dust = NumberRange.new(1, 1) },
	-- While a rock forms, the kit's Gather (amber drawn into its heart, a glow swelling) and Fall (dust and grit
	-- swirling off it, sparks) are fed round it, these many a second (times its size, SMOKE_RADIUS's); once it is
	-- whole and waiting, grit and a little dust trickle off its break (HOLD_RATES, Fall's). The floor under it is
	-- pressed out in dust (the kit's Settle) every FLOOR_EVERY seconds while it forms, looked for FLOOR_REACH under it.
	GATHER_RATES = { Inward = 16, Glow = 0.5, Grit = 3 },
	SMOKE_RATES = { Dust = 2.5, Grit = 5, Sparks = 3 },
	HOLD_RATES = { Grit = 3, Dust = 0.5 },
	-- The kits' particles are drawn for the boulder (SMOKE_RADIUS studs half wide): a smaller rock's are smaller, and
	-- fewer, by its half width over it (never under SMOKE_LEAST).
	SMOKE_RADIUS = 1.8,
	SMOKE_LEAST = 0.3,
	FLOOR_EVERY = 0.28,
	FLOOR_REACH = 14,
	PRESSURE = { Dust = NumberRange.new(1, 2), Grit = NumberRange.new(1, 2) },
	-- The heart lighting (the kit's Burst's heart and pixels, a small light), and the rock coming whole (a bigger one).
	IGNITE = { Core = NumberRange.new(1, 1), Pixels = NumberRange.new(5, 7), Shade = NumberRange.new(2, 2) },
	-- On its holder's own screen, the timed press's window opening on the rock: a glint of long bars and rays (the kit's
	-- Slam's first frame) and a light, thrown on the camera's side of the rock and sized past it (GLINT_SIZE of its half
	-- width: drawn small from its middle, a big rock hid it), then the rock beating WINDOW_GLOW brighter WINDOW_BEAT
	-- times a second until it shuts, a smaller glint (BEAT_GLINT) and its light flaring white on every beat. A press
	-- inside it: the slam's whole first frame and its pops and streaks, the Burst's pixels and a big light; the stones
	-- still on their way rush in over BoulderCore's SNAP_SECONDS and it flies as it is whole.
	GLINT = { Core = NumberRange.new(1, 1), Slit = NumberRange.new(3, 4), Rays = NumberRange.new(6, 8) },
	GLINT_SIZE = 0.9,
	BEAT_GLINT = { Slit = NumberRange.new(2, 2), Rays = NumberRange.new(3, 4) },
	BEAT_LIGHT = 1,
	WINDOW_GLOW = 3.5,
	WINDOW_BEAT = 4,
	PERFECT = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		Rays = NumberRange.new(10, 12),
		Pops = NumberRange.new(4, 6),
		Streaks = NumberRange.new(6, 8),
	},
	WHOLE_BURST = { Core = NumberRange.new(1, 1), Pixels = NumberRange.new(10, 14), Shade = NumberRange.new(3, 4) },
	-- The stones circling a rock: how many a stage (its debris' own meshes), their speed (radians a second) and the
	-- tilt of their rings; at ORBIT_RADIUS of the rock's half width, from ORBIT_FROM of the forming. On its holder's own
	-- screen they are the timed press's ring: from RING_FROM they close from RING_FAR to RING_TOUCH half widths by the
	-- window's close, lit (their glow RING_LIT) while a press is good.
	ORBITERS = { 1, 2, 2, 2, 3, 3, 3, 4 },
	ORBITER_SIZE = 0.8,
	ORBIT_SPEED = 1.3,
	ORBIT_TILT = math.rad(24),
	ORBIT_RADIUS = 1.6,
	ORBIT_FROM = 0.25,
	RING_FROM = 0.4,
	RING_FAR = 2.8,
	RING_TOUCH = 1.05,
	RING_LIT = 6,
	-- A timed rock swells to BoulderCore's TIMED_SIZE over TIMED_GROW seconds, a little past it and back (a back-out
	-- ease of TIMED_OVERSHOOT), with the kit's Burst's heart and pixels and a light: it popped in one frame (round 5).
	-- A cracked rock throws the kit's Wake's dust and chips and its ring falls, and shakes its head: no (its sound is a
	-- refusal, the user's): CRACK_SHAKES swings side to side over CRACK_SHAKE_SECONDS, CRACK_SHAKE of its half width
	-- across, turned CRACK_YAW and rolled CRACK_ROLL with them, dying away as the time left to the CRACK_FADE (it starts
	-- and ends still, never a jolt). Its sound smashes at once and says no 0.2-0.3 s in: the head still swings then.
	CRACK_SHAKE = 0.14,
	CRACK_YAW = math.rad(9),
	CRACK_ROLL = math.rad(4),
	CRACK_SHAKES = 3,
	CRACK_SHAKE_SECONDS = 0.5,
	CRACK_FADE = 1.5,
	TIMED_GROW = 0.32,
	TIMED_OVERSHOOT = 0.9,
	SNAP = { Core = NumberRange.new(1, 1), Pixels = NumberRange.new(10, 14), Shade = NumberRange.new(3, 4) },
	CRACK = {
		Core = NumberRange.new(1, 1),
		Dust = NumberRange.new(2, 3),
		Grit = NumberRange.new(4, 6),
		Chips = NumberRange.new(3, 5),
	},
	-- The held rock's light, this far a stud of its half width.
	HELD_LIGHT = 0.3,
	HELD_LIGHT_RANGE = 8,
	-- Thrown: its leaving (the kit's ShardHit's chips and pixels along its way), its tumble (radians a second over a
	-- stud of its half width), the drawn size grown to the world's over GROW_SECONDS (first person draws it smaller),
	-- its light, its debris strung out DEBRIS_LAG studs apart behind it, and the kit's Wings' grit and motes shed every
	-- FEED studs.
	RELEASE = { Chips = NumberRange.new(4, 6), Pixels = NumberRange.new(4, 6) },
	TUMBLE = 7,
	GROW_SECONDS = 0.12,
	FLIGHT_LIGHT = 0.43,
	-- Its ribbon is this share of its half width either side of its heart: as wide as the rock, it read as a beam.
	RIBBON = 0.16,
	FLIGHT_LIGHT_RANGE = 9,
	DEBRIS_LAG = 0.9,
	FEED = 3.5,
	SHED = { Grit = NumberRange.new(2, 3), Dust = NumberRange.new(1, 1), Motes = NumberRange.new(1, 2) },
	-- A body it goes through: the kit's ShardHit and a stone knocked off sideways.
	PLOUGH = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(6, 9),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
		Sparks = NumberRange.new(3, 5),
		Dust = NumberRange.new(1, 2),
	},
	KNOCK_OUT = NumberRange.new(14, 22),
	-- At most this many stones knocked off on the way: the boulder through a lane of 14 arrived as its heart alone.
	KNOCK_MOST = 3,
	KNOCK_UP = NumberRange.new(10, 18),
	-- The burst: every piece flung OUT studs a second out of the middle (times the square root of its size), LIFT up,
	-- CARRY of the way it flew on, spinning; it falls at GRAVITY, bounces once BOUNCE of its fall and loses FRICTION
	-- of its slide, lies LIE seconds and shrinks away over SHRINK_SECONDS. The floor is looked for BURST_FLOOR_REACH
	-- radii under it.
	OUT = NumberRange.new(16, 30),
	LIFT = NumberRange.new(10, 26),
	CARRY = 0.15,
	SPIN = 14,
	GRAVITY = 90,
	BOUNCE = 0.32,
	FRICTION = 0.55,
	LIE = NumberRange.new(0.7, 1.3),
	SHRINK_SECONDS = 0.35,
	BURST_OFF_WALL = 1,
	BURST_FLOOR_REACH = 0.9,
	BURST_LOOK_UP = 2,
	-- Its burst at the middle (the kit's Crumble and Burst, at a size by its reach), and on the floor under it the
	-- Gargoyle's blow: the floor broken CRATER of its reach round it and BRICKS bricks a stud of its reach thrown.
	CRUMBLE = {
		Core = NumberRange.new(1, 1),
		Dust = NumberRange.new(6, 9),
		Chips = NumberRange.new(14, 20),
		Rock = NumberRange.new(4, 6),
		Sparks = NumberRange.new(8, 12),
		Embers = NumberRange.new(6, 9),
		Smoke = NumberRange.new(2, 3),
	},
	HEART = { Core = NumberRange.new(1, 1), Pixels = NumberRange.new(14, 20), Shade = NumberRange.new(5, 7) },
	DRAWN_REACH = 7,
	CRATER = 0.7,
	BRICKS = 1,
	-- A second shock rolls out past the first, ECHO of its reach, ECHO_AT later, from the 4th throw on.
	ECHO = 1.3,
	ECHO_AT = 0.12,
	ECHO_FROM = 4,
	-- Pieces in the air at once at most (the oldest give way), and a rig's parts kept for reuse a model.
	MOST_LOOSE = 260,
	SPARE_RIGS = 6,
})

-- A piece of a rock as the model has it: its kind, its mesh, its rest in rock space at the model's size (X right, Y
-- up, -Z away from the side its holder sees), where it grows from (a crystal's root; else its middle), the way out of
-- the rock's middle to it, and when it joins (its share of the forming, from its kind's start).
type TKind = "Core" | "Stone" | "Crystal" | "Debris"
type TPiece = {
	Kind: TKind,
	Mesh: MeshPart,
	At: CFrame,
	Root: Vector3,
	Out: Vector3,
	Join: number,
	-- Its number among its kind (the debris from the break down: a stage hangs its first so many).
	Rank: number,
}

-- A model read once: its pieces in join order, its half width, and the meshes its debris are (the orbiters' looks).
type TShape = { Name: string, Pieces: { TPiece }, Radius: number, DebrisMeshes: { MeshPart } }

-- A rock's parts: one copy a piece, the heart first. The heart rides its holder's Handle on its Weld (anchored in
-- flight) and every other piece rides the heart on its own, its place in the rock (`Offsets`, the C0 last written)
-- written only when it changes; a piece let loose is anchored. Its surface, whether it is drawn, the size share it is
-- drawn at, its rig's glow, a light and a ribbon on its heart.
type TRig = {
	Shape: TShape,
	Parts: { MeshPart },
	Welds: { Weld },
	Offsets: { [number]: CFrame },
	Surfaces: { SurfaceAppearance? },
	Shown: { boolean },
	Sizes: { number },
	Glow: number,
	-- The throw whose darkness its stone is burnt to (0 before any).
	Burnt: number,
	Light: PointLight,
	Trail: Trail?,
	TrailA: Attachment,
	TrailB: Attachment,
	-- Each stone's ribbon, on while it swirls in.
	Ribbons: { [number]: Trail },
	-- Its parts loose in the air (knocked off or burst), counted down to 0 before it goes back.
	Loose: number,
}

-- A stone flying up from the floor to its place: where it left (world), its turn there, and whether it has landed.
type TTear = { From: Vector3, Turn: CFrame, Axis: Vector3, Turns: number, IsLanded: boolean }

-- A stone circling a rock: its part, its weld, its ribbon, its phase and ring.
type TOrbiter = {
	Part: MeshPart,
	Mesh: MeshPart,
	Surface: SurfaceAppearance?,
	Weld: Weld,
	Trail: Trail?,
	Phase: number,
	Tilt: CFrame,
	Shown: boolean,
	Size: number,
}

-- What a holder's rock is this frame (BoulderController): the part it rides and the rock's middle and turn there
-- (world), its holder's feet (where its stones are torn from: nil, none), the throw it will be, how far it has formed
-- (shares of the wait since the last throw; 1 or more is whole), whether it was timed, cracked, the drawn size besides
-- its stage's (a body's size, or first person's), and whether the timed press's ring is drawn (its holder's own screen,
-- with a press still to be judged).
export type TView = {
	Host: BasePart,
	Rock: CFrame,
	Feet: Vector3?,
	Count: number,
	Form: number,
	IsTimed: boolean,
	IsCracked: boolean,
	Scale: number,
	IsRing: boolean,
	-- Its holder's own first person: the floor it is torn from is never broken (its slabs filled the view).
	IsClose: boolean?,
}

-- The fed kits round a forming rock: an unseen carrier on its holder's Handle, an Attachment at the rock's middle with
-- the kit's Gather and Fall emitters on it, and what each layer is owed of its rate.
type TForming = {
	Part: BasePart,
	Weld: Weld,
	At: Attachment,
	Gather: { [string]: ParticleEmitter },
	Smoke: { [string]: ParticleEmitter },
	Owed: { [string]: number },
	-- Every emitter's authored sizes, and the share they are drawn at.
	Sizes: { [ParticleEmitter]: NumberSequence },
	Scale: number,
}

-- A holder's rock over the palm.
type THeld = {
	Rig: TRig?,
	Count: number,
	Tears: { [number]: TTear },
	Orbiters: { TOrbiter },
	PopAt: number,
	FlareAt: number,
	IsWhole: boolean,
	IsCracked: boolean,
	-- The last frame's drawn rock (world) and its drawn size: what a throw starts from.
	Rock: CFrame,
	Size: number,
	-- Its fed kits (nil while the place lacks them), when they were last fed, when the floor was last pressed, and
	-- whether this rock's heart has lit and its crystals begun.
	Forming: TForming?,
	FedAt: number,
	FloorAt: number,
	IsLit: boolean,
	IsGrown: boolean,
	-- When a stone last snapped in (the rock's pulse), when its window opened on its holder's screen (nil before) and
	-- last beat, when its timed swell began (nil for a plain rock), when a timed press began rushing it whole and how
	-- formed it was then (nil while none has), and how formed it was last drawn.
	PulseAt: number,
	-- When it was cracked (its shake).
	CrackAt: number,
	WindowAt: number?,
	BeatAt: number,
	GrowAt: number?,
	-- This frame's: its heart's host and that host's inverse frame, how far its timed swell (0 to past 1) and its pulse
	-- (1 to 0) are, and whether it is whole.
	Host: BasePart?,
	Unhost: CFrame,
	Timed: number,
	Pulse: number,
	IsDrawnWhole: boolean,
	SnapAt: number?,
	SnapForm: number,
	Form: number,
}

-- A thrown rock: its rig, its line, its age, how long it flies, its tumble, the sizes it grows between, the bodies it
-- goes through (seconds into its flight, where), the next of them, where it bursts and on what, its burst's reach, its
-- throw's stage, the stones still on it, and the distance it has come since it last shed.
export type TThrow = {
	From: Vector3,
	Stop: Vector3,
	Seconds: number,
	Ploughs: { { At: number, Point: Vector3 } },
	Surface: RaycastResult?,
	Radius: number,
	Count: number,
	IsTimed: boolean,
	-- The holder's world size (its body's): first person draws it smaller and the flight grows it to this.
	Scale: number,
}
type TFlight = {
	Rig: TRig,
	Throw: TThrow,
	Age: number,
	Way: Vector3,
	Axis: Vector3,
	Spin: number,
	Turn: CFrame,
	SizeFrom: number,
	SizeTo: number,
	Size: number,
	-- The size its pieces were last placed on its heart at, and its heart's frame last frame (what a piece let loose
	-- leaves from).
	PlacedSize: number,
	Heart: CFrame,
	NextPlough: number,
	Knocked: number,
	OnRock: { boolean },
	Shed: number,
	Last: Vector3,
}

-- A part loose in the air: its rig and index, where it is, how fast, its spin, the floor it lands on, how long it lies
-- once down, its age once down (nil in the air), its drawn size share.
type TLoose = {
	Rig: TRig,
	Index: number,
	At: Vector3,
	Velocity: Vector3,
	Turn: CFrame,
	Spin: Vector3,
	FloorY: number,
	Lie: number,
	DownFor: number?,
	Size: number,
	Bounced: boolean,
}

local shapes: { [string]: TShape | false } = {}
local spareRigs: { [string]: { TRig } } = {}
local helds: { [any]: THeld } = {}
local flights: { TFlight } = {}
local looses: { TLoose } = {}
local folder: Folder? = nil
local floorParams: RaycastParams? = nil
local random = Random.new()
local clock = 0
-- Scratch for one frame's BulkMoveTo.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

-- ================================================================ The model

local function cue(name: string, at: Vector3, stage: number, part: BasePart?)
	local onCue = boulderFx.OnCue
	if onCue then onCue(name, at, stage, part) end
end

local function partsFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "BoulderFx"
	made.Parent = gargoyleFx.Root()
	folder = made
	return made
end

-- What the stones are torn from and land on: nil is Workspace.Arena. The lobby's range names its own hall.
function boulderFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
end

local KIND_OF: { [string]: TKind } = table.freeze({
	Stone = "Stone" :: TKind,
	Crystal = "Crystal" :: TKind,
	Debris = "Debris" :: TKind,
})

-- The model `name` read once (nil while the place lacks it): every piece in rock space, in join order.
local function shapeOf(name: string): TShape?
	local cached = shapes[name]
	if cached == false then return nil end
	if cached then return cached :: TShape end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local rarity = if guns then guns:FindFirstChild(MODEL_RARITY) else nil
	local model = if rarity then rarity:FindFirstChild(name) else nil
	local frame = if model then model:FindFirstChild("Frame") else nil
	local middle = if frame then frame:FindFirstChild("Port") else nil
	local body = if model then model:FindFirstChild("Body") else nil
	if
		not (frame and frame:IsA("BasePart") and middle and middle:IsA("Attachment") and body and body:IsA("MeshPart"))
	then
		return nil
	end

	-- Rock space: X the file's Y (to its right), Y its -X (its top lies at -X), Z its Z (the skull its holder sees).
	local basis = frame.CFrame * middle.CFrame * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.xAxis)
	local pieces: { TPiece } = {
		{
			Kind = "Core" :: TKind,
			Mesh = body,
			At = basis:ToObjectSpace(body.CFrame),
			Root = Vector3.zero,
			Out = UP,
			Join = 0,
			Rank = 1,
		},
	}
	local width = 0
	local debrisMeshes = {}
	for _, child in model:GetChildren() do
		if not child:IsA("Model") then continue end
		local kind = KIND_OF[string.match(child.Name, "^(%a+)") or ""]
		local mesh = child:FindFirstChild(child.Name)
		local pivot = if mesh then mesh:FindFirstChild("Pivot") else nil
		if not kind or not mesh or not mesh:IsA("MeshPart") or not pivot or not pivot:IsA("Attachment") then
			continue
		end
		local at = basis:ToObjectSpace(mesh.CFrame)
		local root = basis:PointToObjectSpace(mesh.CFrame * pivot.Position)
		local out = at.Position
		pieces[#pieces + 1] = {
			Kind = kind :: TKind,
			Mesh = mesh,
			At = at,
			Root = if kind == "Crystal" then root else at.Position,
			Out = if out.Magnitude > 1e-3 then out.Unit else UP,
			-- Its number in its kind (Stone07 is the 7th to join).
			Join = tonumber(string.match(child.Name, "(%d+)$")) or 0,
			Rank = tonumber(string.match(child.Name, "(%d+)$")) or 0,
		}
		if kind == "Stone" then width = math.max(width, math.abs(at.Position.X) + mesh.Size.Magnitude * 0.3) end
		if kind == "Debris" then debrisMeshes[#debrisMeshes + 1] = mesh end
	end

	local order: { [TKind]: number } = { Core = 0, Stone = 1, Crystal = 2, Debris = 3 }
	table.sort(pieces, function(a, b)
		if a.Kind ~= b.Kind then return order[a.Kind] < order[b.Kind] end
		return a.Join < b.Join
	end)
	-- Each kind's joining share, 0 to 1 through its own span.
	local counts: { [TKind]: number } = { Core = 0, Stone = 0, Crystal = 0, Debris = 0 }
	for _, piece in pieces do
		counts[piece.Kind] += 1
	end
	local seen: { [TKind]: number } = { Core = 0, Stone = 0, Crystal = 0, Debris = 0 }
	for _, piece in pieces do
		seen[piece.Kind] += 1
		piece.Join = if counts[piece.Kind] > 1 then (seen[piece.Kind] - 1) / (counts[piece.Kind] - 1) else 0
	end
	table.sort(debrisMeshes, function(a, b)
		return a.Name < b.Name
	end)

	local made: TShape = { Name = name, Pieces = pieces, Radius = math.max(width, 0.3), DebrisMeshes = debrisMeshes }
	shapes[name] = made
	return made
end

-- A copy of a model's mesh: touching nothing, casting no shadow, its pixels sharp, its mask unlit until written.
local function copyMesh(mesh: MeshPart): MeshPart
	local part = mesh:Clone()
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child.ResampleMode = Enum.ResamplerMode.Pixelated
			child.EmissiveStrength = 0
		else
			child:Destroy()
		end
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 0
	return part
end

-- The kit's ribbon between `a` and `b` on `part`, off; nil while the place lacks it.
local function ribbonOn(part: BasePart, a: Attachment, b: Attachment): Trail?
	local template = gargoyleFx.Template("Shard")
	if not template or not template:IsA("Trail") then return nil end
	local trail = template:Clone()
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Enabled = false
	trail.Parent = part
	return trail
end

local function newRig(shape: TShape): TRig
	local parts, welds, surfaces = table.create(#shape.Pieces), table.create(#shape.Pieces), table.create(#shape.Pieces)
	local ribbons: { [number]: Trail } = {}
	for index, piece in shape.Pieces do
		local part = copyMesh(piece.Mesh)
		parts[index] = part
		welds[index] = heldRide.Weld(part)
		part.Anchored = true
		surfaces[index] = part:FindFirstChildOfClass("SurfaceAppearance")
		if piece.Kind == "Stone" and piece.Rank % Tune.RIBBON_EVERY == 0 then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			local half = piece.Mesh.Size.Y * 0.14
			a.Position, b.Position = Vector3.new(0, half, 0), Vector3.new(0, -half, 0)
			a.Parent, b.Parent = part, part
			local ribbon = ribbonOn(part, a, b)
			if ribbon then ribbons[index] = ribbon end
		end
	end
	-- The heart carries its light and its ribbon's two ends, set across its flight as it leaves.
	local heart = parts[1]
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Shadows = false
	light.Brightness = 0
	light.Parent = heart
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = heart, heart
	return {
		Shape = shape,
		Parts = parts,
		Welds = welds,
		Offsets = {},
		Surfaces = surfaces,
		Shown = table.create(#parts, true),
		Sizes = table.create(#parts, 1),
		Glow = -1,
		Burnt = 0,
		Light = light,
		Trail = ribbonOn(heart, a, b),
		TrailA = a,
		TrailB = b,
		Ribbons = ribbons,
		Loose = 0,
	}
end

-- A rig of model `name` taken from its spares (or made), nil while the place lacks the model. Out of the place until
-- placed: a held one is put on its host before it is parented.
local function takeRig(name: string): TRig?
	local shape = shapeOf(name)
	if not shape then return nil end
	local spare = spareRigs[name]
	local rig = if spare then table.remove(spare) else nil
	if rig then return rig end
	return newRig(shape)
end

local function putBack(rig: TRig)
	for index, part in rig.Parts do
		part.Parent = nil
		part.Anchored = true
		rig.Welds[index].Part0 = nil
	end
	rig.Light.Brightness = 0
	local trail = rig.Trail
	if trail then trail.Enabled = false end
	for _, ribbon in rig.Ribbons do
		ribbon.Enabled = false
	end
	rig.Loose = 0
	local name = rig.Shape.Name
	local spare = spareRigs[name]
	if not spare then
		spare = {}
		spareRigs[name] = spare
	end
	if #spare >= Tune.SPARE_RIGS then
		for _, part in rig.Parts do
			part:Destroy()
		end
		return
	end
	spare[#spare + 1] = rig
end

local function setShown(rig: TRig, index: number, isShown: boolean)
	if rig.Shown[index] == isShown then return end
	rig.Shown[index] = isShown
	rig.Parts[index].Transparency = if isShown then 0 else 1
end

-- Piece `index` (not the heart) placed at `offset` in its heart's frame; written when it changes.
local function setOffset(rig: TRig, index: number, offset: CFrame)
	if rig.Offsets[index] == offset then return end
	rig.Offsets[index] = offset
	rig.Welds[index].C0 = offset
end

-- A rig taken for a rock over a palm: every piece unseen, the heart to be put on its host, every other piece on the
-- heart (each placed before it is parented, or it falls).
local function holdRig(rig: TRig)
	local heart = rig.Parts[1]
	table.clear(rig.Offsets)
	for index, part in rig.Parts do
		setShown(rig, index, false)
		part.Anchored = false
		rig.Welds[index].Part0 = if index == 1 then nil else heart
	end
end

-- Piece `index` off the heart, anchored at `frame` (world).
local function anchorAt(rig: TRig, index: number, frame: CFrame)
	local part = rig.Parts[index]
	rig.Welds[index].Part0 = nil
	part.Anchored = true
	part.CFrame = frame
end

-- Piece `index` let off the heart where it is drawn now: the heart's frame `heart` times its place on it.
local function looseFrom(rig: TRig, index: number, heart: CFrame): CFrame
	local frame = heart * (rig.Offsets[index] or CFrame.identity)
	anchorAt(rig, index, frame)
	return frame
end

-- Piece `index` drawn `size` times its model's size; written when it changes.
local function setSize(rig: TRig, index: number, size: number)
	if math.abs(rig.Sizes[index] - size) < 1e-3 then return end
	rig.Sizes[index] = size
	rig.Parts[index].Size = rig.Shape.Pieces[index].Mesh.Size * math.max(size, 0.01)
end

-- The rig's stones and debris burnt to throw `count`'s darkness; written when it changes.
local function setBurnt(rig: TRig, count: number)
	local stage = BoulderCore.Stage(count)
	if rig.Burnt == stage then return end
	rig.Burnt = stage
	-- Darker and warmer as it burns: the blue goes first, so the grey turns to a scorched brown-black.
	local shade = Tune.BURNT[stage] or 1
	local color = Color3.new(shade, shade * (0.85 + 0.15 * shade), shade * (0.72 + 0.28 * shade))
	for index, surface in rig.Surfaces do
		local kind = rig.Shape.Pieces[index].Kind
		if surface and (kind == "Stone" or kind == "Debris") then surface.Color = color end
	end
end

local function setGlow(rig: TRig, glow: number)
	if math.abs(rig.Glow - glow) < Tune.GLOW_STEP then return end
	rig.Glow = glow
	for _, surface in rig.Surfaces do
		if surface then surface.EmissiveStrength = glow end
	end
end

-- ================================================================ Over the palm

local function backOut(x: number, overshoot: number): number
	local y = math.clamp(x, 0, 1) - 1
	return 1 + (overshoot + 1) * y * y * y + overshoot * y * y
end

local function share(form: number, from: number, to: number): number
	return math.clamp((form - from) / (to - from), 0, 1)
end

-- When piece `piece` begins joining and is whole, shares of the forming.
local function joinSpan(piece: TPiece): (number, number)
	if piece.Kind == "Core" then return Tune.HEART_FROM, Tune.HEART_WHOLE end
	if piece.Kind == "Stone" then
		local from = Tune.STONES_FROM + (Tune.STONES_UNTIL - Tune.STONES_FROM) * piece.Join
		return from, math.min(from + Tune.STONE_FLIGHT, Tune.WHOLE)
	end
	if piece.Kind == "Crystal" then
		local from = Tune.CRYSTALS_FROM + 0.06 * piece.Join
		return from, Tune.WHOLE
	end
	local from = Tune.DEBRIS_FROM + 0.06 * piece.Join
	return from, math.min(from + 0.1, Tune.WHOLE)
end

-- The floor straight down from `from` within `length` and how much it faces up (1 flat), or nil: gargoyleFx's flat
-- floor in a show's viewport, else what the arena holds there.
local function floorDown(from: Vector3, length: number): (Vector3?, number)
	local flat = gargoyleFx.FlatFloor()
	if flat then
		if from.Y < flat or from.Y - length > flat then return nil, 0 end
		return Vector3.new(from.X, flat, from.Z), 1
	end
	local result = sightCast(from, -UP * length, floorParams)
	if not result then return nil, 0 end
	return result.Position, result.Normal.Y
end

-- The floor under `feet`, or nil.
local function floorUnder(feet: Vector3): Vector3?
	return (floorDown(feet + UP * Tune.TEAR_LOOK_UP, Tune.TEAR_LOOK_UP * 2 + 6))
end

-- A piece's rest in the rock (rock space, at `size` of the model): a stone pushed out along its way by the seams'
-- opening.
local function restOf(piece: TPiece, size: number, spread: number): CFrame
	local at = piece.At
	local push = if piece.Kind == "Stone" then spread else 0
	return CFrame.new(at.Position * size + piece.Out * push) * at.Rotation
end

local function orbitersOf(found: THeld, count: number): { TOrbiter }
	local want = Tune.ORBITERS[BoulderCore.Stage(count)]
	local orbiters = found.Orbiters
	if #orbiters >= want then return orbiters end
	-- Their looks are the boulder's own debris (the small rock has too few kinds of it).
	local shape = shapeOf("Boulder") or shapeOf("BoulderSmall")
	if not shape or #shape.DebrisMeshes == 0 then return orbiters end
	for index = #orbiters + 1, want do
		local mesh = shape.DebrisMeshes[(index - 1) % #shape.DebrisMeshes + 1]
		local part = copyMesh(mesh)
		local weld = heldRide.Weld(part)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.12, 0), Vector3.new(0, -0.12, 0)
		a.Parent, b.Parent = part, part
		part.Transparency = 1
		orbiters[index] = {
			Part = part,
			Mesh = mesh,
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			Weld = weld,
			Trail = ribbonOn(part, a, b),
			Phase = (index - 1) / want * 2 * math.pi + random:NextNumber(-0.3, 0.3),
			Tilt = CFrame.Angles(
				random:NextNumber(-1, 1) * Tune.ORBIT_TILT,
				0,
				random:NextNumber(-1, 1) * Tune.ORBIT_TILT
			),
			Shown = false,
			Size = -1,
		}
	end
	return orbiters
end

local function setOrbiterShown(orbiter: TOrbiter, isShown: boolean)
	if orbiter.Shown == isShown then return end
	orbiter.Shown = isShown
	orbiter.Part.Transparency = if isShown then 0 else 1
	local trail = orbiter.Trail
	if trail then
		trail.Enabled = isShown
		if isShown then trail:Clear() end
	end
end

-- The stones circling the rock: hidden until ORBIT_FROM; on the holder's own screen the timed press's ring, closing on
-- the rock through the window and lit while a press is good; dropped off a cracked rock.
local function stepOrbit(found: THeld, view: TView, radius: number)
	local host, unhost, rock = found.Host :: BasePart, found.Unhost, found.Rock
	local orbiters = orbitersOf(found, view.Count)
	local want = Tune.ORBITERS[BoulderCore.Stage(view.Count)]
	local form = found.Form
	local isOn = form >= Tune.ORBIT_FROM and form < 1 and not found.IsCracked and not found.SnapAt
	local appear = backOut(share(form, Tune.ORBIT_FROM, Tune.ORBIT_FROM + 0.12), Tune.OVERSHOOT)
	local reach = Tune.ORBIT_RADIUS
	local isLit = false
	if view.IsRing then
		local ring = share(form, Tune.RING_FROM, Tune.WHOLE)
		reach = Tune.RING_FAR + (Tune.RING_TOUCH - Tune.RING_FAR) * ring * ring
		isLit = form >= BoulderCore.Tune.WINDOW_OPEN
	end
	local glow = if isLit then Tune.RING_LIT else Tune.GLOW_MID * 0.5
	for index, orbiter in orbiters do
		local isShown = isOn and index <= want and appear > Tune.FORM_LEAST
		setOrbiterShown(orbiter, isShown)
		if not isShown then continue end
		local surface = orbiter.Surface
		if surface and surface.EmissiveStrength ~= glow then surface.EmissiveStrength = glow end
		local angle = orbiter.Phase + clock * Tune.ORBIT_SPEED
		local place = rock.Rotation * orbiter.Tilt * Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * reach
		local spin = CFrame.Angles(clock * 3 + orbiter.Phase, clock * 2, 0)
		local size = math.max(Tune.ORBITER_SIZE * view.Scale * appear, 0.02)
		if math.abs(orbiter.Size - size) > 1e-3 then
			orbiter.Size = size
			orbiter.Part.Size = orbiter.Mesh.Size * size
		end
		heldRide.Place(orbiter.Weld, host, unhost, CFrame.new(rock.Position + place) * spin)
		if not orbiter.Part.Parent then orbiter.Part.Parent = partsFolder() end
	end
end

-- The fed kits round `found`'s rock, made on first use; nil while the place lacks them.
local function formingOf(found: THeld): TForming?
	local made = found.Forming
	if made then return made end
	local gather, fall = gargoyleFx.Template("Gather"), gargoyleFx.Template("Fall")
	if not gather and not fall then return nil end
	local part, weld = heldRide.Carrier("BoulderForming")
	local at = Instance.new("Attachment")
	at.Parent = part
	local sizes = {}
	local function copies(template: Instance?): { [string]: ParticleEmitter }
		local into = {}
		if not template then return into end
		for _, child in template:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			local copy = child:Clone()
			copy.Parent = at
			into[copy.Name] = copy
			sizes[copy] = copy.Size
		end
		return into
	end
	made = {
		Part = part,
		Weld = weld,
		At = at,
		Gather = copies(gather),
		Smoke = copies(fall),
		Owed = {},
		Sizes = sizes,
		Scale = 1,
	}
	found.Forming = made
	return made
end

local function feed(
	forming: TForming,
	emitters: { [string]: ParticleEmitter },
	rates: { [string]: number },
	key: string,
	amount: number
)
	local at = forming.At.WorldPosition
	for layer, rate in rates do
		local emitter = emitters[layer]
		if not emitter then continue end
		local owedKey = key .. layer
		local owed = (forming.Owed[owedKey] or 0) + rate * amount
		local count = math.floor(owed)
		forming.Owed[owedKey] = owed - count
		if count > 0 then fxBudget.Emit(emitter, count, at) end
	end
end

-- While the rock forms: amber drawn into its heart, dust and grit swirling off it, the floor under it pressed out; once
-- it is whole, grit trickling off its break.
local function stepForming(found: THeld, radius: number)
	local form, isWhole, rock = found.Form, found.IsDrawnWhole, found.Rock
	local dt = math.min(clock - found.FedAt, 0.1)
	found.FedAt = clock
	local forming = formingOf(found)
	if not forming or dt <= 0 then return end
	heldRide.Carry(forming.Weld, found.Host :: BasePart)
	forming.At.CFrame = found.Unhost * rock
	-- The kits are the boulder's size: a smaller rock's particles smaller and fewer.
	local scale = math.clamp(radius / Tune.SMOKE_RADIUS, Tune.SMOKE_LEAST, 1)
	if math.abs(scale - forming.Scale) > 0.04 then
		forming.Scale = scale
		for emitter, sized in forming.Sizes do
			local keys = sized.Keypoints
			local scaled = table.create(#keys)
			for at, point in keys do
				scaled[at] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
			end
			emitter.Size = NumberSequence.new(scaled)
		end
	end
	local amount = dt * scale
	if found.IsCracked then return end
	if isWhole then
		feed(forming, forming.Smoke, Tune.HOLD_RATES, "Hold", amount)
		return
	end
	if form < Tune.HEART_FROM then return end
	feed(forming, forming.Gather, Tune.GATHER_RATES, "Gather", amount)
	feed(forming, forming.Smoke, Tune.SMOKE_RATES, "Smoke", amount)
	if clock - found.FloorAt < Tune.FLOOR_EVERY then return end
	found.FloorAt = clock
	local floor = floorDown(rock.Position, Tune.FLOOR_REACH)
	if floor then
		gargoyleFx.Burst("Settle", Tune.PRESSURE, floor + UP * 0.3, UP, gargoyleFx.Sized(math.max(scale, 0.35)))
	end
end

-- Where a torn stone is `x` of its flight (0 to 1) toward its place `rest` in a rock whose middle is `middle` and half
-- width `reach`: swirling round the rock from where it left the floor, rising, then snapping in from its circle.
local function vortex(tear: TTear, middle: Vector3, rest: CFrame, x: number, reach: number): CFrame
	local from = tear.From - middle
	local to = rest.Position - middle
	local fromAngle = math.atan2(from.Z, from.X)
	local toAngle = math.atan2(to.Z, to.X) - Tune.VORTEX_APPROACH
	-- The short way round to its place, and a little more the same way.
	local delta = (toAngle - fromAngle + math.pi) % (2 * math.pi) - math.pi
	local sweep = delta + (if delta < 0 then -1 else 1) * tear.Turns * 2 * math.pi
	local fromRadius = Vector3.new(from.X, 0, from.Z).Magnitude
	local circle = Vector3.new(to.X, 0, to.Z).Magnitude + reach * (Tune.VORTEX_REACH - 1)
	local high = to.Y + reach * Tune.VORTEX_RISE
	local snapFrom = Tune.VORTEX_SNAP
	local u = math.min(x / snapFrom, 1)
	local around = u * u * (3 - 2 * u)
	local out = 1 - (1 - u) * (1 - u)
	local angle = fromAngle + sweep * around
	local radius = fromRadius + (circle - fromRadius) * out
	local height = from.Y + (high - from.Y) * out
	local orbit = middle + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
	local tumble = CFrame.fromAxisAngle(tear.Axis, u * Tune.VORTEX_SPIN * 2 * math.pi) * tear.Turn
	if x < snapFrom then return CFrame.new(orbit) * tumble.Rotation end

	local v = (x - snapFrom) / (1 - snapFrom)
	local snapped = backOut(v, Tune.LAND_OVERSHOOT)
	local settle = v * v * (3 - 2 * v)
	return CFrame.new(orbit:Lerp(rest.Position, snapped)) * tumble.Rotation:Lerp(rest.Rotation, settle)
end

local function newHeld(view: TView): THeld
	return {
		Rig = nil,
		Count = 0,
		Tears = {},
		Orbiters = {},
		PopAt = -math.huge,
		FlareAt = -math.huge,
		IsWhole = view.Form >= 1,
		IsCracked = false,
		Rock = view.Rock,
		Size = 1,
		Forming = nil,
		FedAt = clock,
		FloorAt = -math.huge,
		IsLit = view.Form >= 1,
		IsGrown = view.Form >= 1,
		PulseAt = -math.huge,
		CrackAt = -math.huge,
		WindowAt = nil,
		BeatAt = 0,
		GrowAt = nil,
		Host = nil,
		Unhost = CFrame.identity,
		Timed = 0,
		Pulse = 0,
		IsDrawnWhole = view.Form >= 1,
		SnapAt = nil,
		SnapForm = 0,
		Form = view.Form,
	}
end

-- A new rock over `found`'s palm (the last was thrown, or the stage's model changed): a fresh rig, nothing of it torn,
-- lit or timed yet.
local function beginRock(found: THeld, view: TView, model: string): TRig?
	local old = found.Rig
	if old then putBack(old) end
	local rig = takeRig(model)
	found.Rig = rig
	found.Count = view.Count
	table.clear(found.Tears)
	found.IsWhole = view.Form >= 1
	found.IsLit = found.IsWhole
	found.IsGrown = found.IsWhole
	found.WindowAt = nil
	found.SnapAt = nil
	found.GrowAt = nil
	if rig then holdRig(rig) end
	return rig
end

-- Stone `index` of `found`'s rock torn out of the floor near `feet` on the rock's side of its holder (so it never swings
-- up through the body), with the floor's dust and chips; nil where there is no floor.
local function tear(found: THeld, rig: TRig, index: number, rock: Vector3, feet: Vector3, view: TView): TTear?
	local floor = floorUnder(feet)
	if not floor then return nil end
	local side = (rock - feet) * Vector3.new(1, 0, 1)
	local toward = if side.Magnitude > 1e-3 then math.atan2(side.Z, side.X) else 0
	local angle = toward + random:NextNumber(-Tune.TEAR_SPREAD, Tune.TEAR_SPREAD)
	local place = floor
		+ Vector3.new(math.cos(angle), 0, math.sin(angle))
			* random:NextNumber(Tune.TEAR_NEAR, Tune.TEAR_FAR)
			* view.Scale
	local made: TTear = {
		From = place + UP * 0.2,
		Turn = CFrame.Angles(
			random:NextNumber(-math.pi, math.pi),
			random:NextNumber(-math.pi, math.pi),
			random:NextNumber(-math.pi, math.pi)
		),
		Axis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.3, 1), random:NextNumber(-1, 1)).Unit,
		Turns = random:NextNumber(Tune.VORTEX_TURNS.Min, Tune.VORTEX_TURNS.Max),
		IsLanded = false,
	}
	found.Tears[index] = made
	local ribbon = rig.Ribbons[index]
	if ribbon then
		ribbon:Clear()
		ribbon.Enabled = true
	end
	local dustSize = gargoyleFx.Sized(0.5 * view.Scale)
	gargoyleFx.Burst("Settle", Tune.TEAR, place + UP * 0.3, UP, dustSize)
	gargoyleFx.Burst("Chips", Tune.TEAR_CHIPS, place + UP * 0.3, UP, dustSize)
	cue("Tear", place, BoulderCore.Stage(view.Count))
	-- Never on its holder's own first person: the broken floor's slabs filled the view.
	local piece = rig.Shape.Pieces[index]
	if piece.Rank % Tune.TEAR_CRATER_EVERY == 0 and not view.IsClose then
		gargoyleFx.Crater(place, Tune.TEAR_CRATER * view.Scale, Tune.TEAR_CRATER_HOLD)
	end
	return made
end

-- Stone `index` snapping into its place `rest` (world) in a rock whose middle is `middle`: the rock pulses, its ribbon
-- goes off, a blink and grit out of its seam and a puff of its dust.
local function land(found: THeld, rig: TRig, index: number, rest: Vector3, middle: Vector3)
	found.PulseAt = clock
	local ribbon = rig.Ribbons[index]
	if ribbon then ribbon.Enabled = false end
	local out = rest - middle
	gargoyleFx.Burst("Wake", Tune.LAND, rest, out, 0.35)
	gargoyleFx.Burst("Settle", Tune.LAND_PUFF, rest, out, 0.35)
	cue("Click", rest, BoulderCore.Stage(found.Count))
end

-- Every piece of `found`'s rock where this frame's forming has it, its heart on its host at its middle.
local function placePieces(found: THeld, rig: TRig, view: TView)
	local rock, size, form, isWhole = found.Rock, found.Size, found.Form, found.IsDrawnWhole
	local stage = BoulderCore.StageOf(view.Count)
	local shape = rig.Shape
	local spread = stage.Spread * Tune.SPREAD * size
	local feet = view.Feet
	local canTear = feet ~= nil and (feet - gargoyleFx.Eye()).Magnitude <= Tune.TEAR_RANGE
	local reach = shape.Radius * size

	-- The heart first, on its host even unseen, or the rest fall with it.
	local heartRest = restOf(shape.Pieces[1], size, spread)
	local heartFrame = rock * heartRest
	local unheart = heartRest:Inverse()
	local unheartWorld = heartFrame:Inverse()
	heldRide.Place(rig.Welds[1], found.Host :: BasePart, found.Unhost, heartFrame)
	local heart = rig.Parts[1]
	if not heart.Parent then heart.Parent = partsFolder() end

	for index, piece in shape.Pieces do
		local from, whole = joinSpan(piece)
		-- Its debris beyond the stage's count stays off.
		if piece.Kind == "Debris" and piece.Rank > stage.Debris then
			setShown(rig, index, false)
			continue
		end
		local grown = if isWhole then 1 else share(form, from, whole)
		if grown <= 0 then
			setShown(rig, index, false)
			continue
		end

		local rest = restOf(piece, size, spread)
		local offset = unheart * rest
		if piece.Kind == "Core" then
			setSize(rig, index, size * backOut(grown, Tune.OVERSHOOT))
		elseif piece.Kind == "Stone" then
			local torn: TTear? = found.Tears[index]
			if grown < 1 and not isWhole then
				if not torn and canTear then torn = tear(found, rig, index, rock.Position, feet :: Vector3, view) end
				-- Swung in from where it left the floor; too far from the camera to be torn, it swells in where it sits.
				if torn then offset = unheartWorld * vortex(torn, rock.Position, rock * rest, grown, reach) end
				setSize(rig, index, if torn then size else size * backOut(grown, Tune.OVERSHOOT))
			else
				if torn and not torn.IsLanded then
					torn.IsLanded = true
					land(found, rig, index, (rock * rest).Position, rock.Position)
				end
				setSize(rig, index, size)
			end
		elseif piece.Kind == "Crystal" then
			-- Grown out of its root to its stage's length.
			local length = backOut(grown, Tune.OVERSHOOT) * stage.Grown
			local root = piece.Root * size
			offset = unheart * (CFrame.new(root + (rest.Position - root) * length) * rest.Rotation)
			setSize(rig, index, size * length)
		else
			-- The debris drops in under the break.
			offset = unheart * (rest + -rest.Position * (1 - grown) * 0.5)
			setSize(rig, index, size * backOut(grown, Tune.OVERSHOOT))
		end
		setShown(rig, index, true)
		if index > 1 then setOffset(rig, index, offset) end
		local part = rig.Parts[index]
		if not part.Parent then part.Parent = partsFolder() end
	end
end

-- On its holder's own screen, the timed press's window: a glint on the camera's side of the rock (past its surface, so
-- the rock never hides it) as it opens and again on every beat, the rock beating until it shuts. Its glow's beat (0 when
-- shut).
local function stepWindow(found: THeld, view: TView, radius: number): number
	local form = found.Form
	if not view.IsRing or found.IsCracked or form < BoulderCore.Tune.WINDOW_OPEN or form >= 1 then return 0 end
	local rock = found.Rock.Position
	local toEye = gargoyleFx.Eye() - rock
	local front = rock + (if toEye.Magnitude > 1e-3 then toEye.Unit else UP) * (radius + 0.3)
	local glintSize = gargoyleFx.Sized(math.max(radius * Tune.GLINT_SIZE, 0.5))
	if not found.WindowAt then
		found.WindowAt = clock
		found.BeatAt = clock
		gargoyleFx.Burst("Slam", Tune.GLINT, front, UP, glintSize)
		gargoyleFx.Flash(rock, 0.9, HOT, 0.22)
		cue("Window", rock, BoulderCore.Stage(view.Count))
	elseif clock - found.BeatAt >= 1 / Tune.WINDOW_BEAT then
		found.BeatAt = clock
		gargoyleFx.Burst("Slam", Tune.BEAT_GLINT, front, UP, glintSize)
	end
	local windowAt = found.WindowAt or clock
	return Tune.WINDOW_GLOW * (0.5 + 0.5 * math.cos((clock - windowAt) * Tune.WINDOW_BEAT * 2 * math.pi))
end

-- The rock's glow and light: its throw's, timed, cracked, coming whole, flaring, pulsing and beating.
local function stepGlow(found: THeld, rig: TRig, view: TView, radius: number, beat: number)
	local form, timed, pulse = found.Form, found.Timed, found.Pulse
	local flare = Tune.GLOW_FLARE
		* math.max(1 - (clock - math.max(found.FlareAt, found.PopAt)) / Tune.GLOW_FLARE_SECONDS, 0)
	local stageGlow = Tune.GLOWS[BoulderCore.Stage(view.Count)]
	local lit = math.min(form / Tune.HEART_WHOLE, 1) * (if found.IsCracked then Tune.GLOW_CRACKED else 1)
	local glow = stageGlow * (1 + (Tune.GLOW_TIMED - 1) * math.min(timed, 1)) * lit
	setGlow(rig, glow + flare + beat + Tune.PULSE_GLOW * pulse)
	local light = rig.Light
	light.Range = radius * Tune.HELD_LIGHT_RANGE
	light.Brightness = Tune.HELD_LIGHT * stageGlow / Tune.GLOW_MID * lit + Tune.BEAT_LIGHT * beat / Tune.WINDOW_GLOW
	local color = if beat > 0 then HOT else AMBER
	if light.Color ~= color then light.Color = color end
end

-- The holder `key`'s rock this frame as `view` says.
function boulderFx.Held(key: any, view: TView)
	local found = helds[key]
	if not found then
		found = newHeld(view)
		helds[key] = found
	end
	local stage = BoulderCore.StageOf(view.Count)
	local rig = found.Rig
	if not rig or found.Count ~= view.Count or rig.Shape.Name ~= stage.Model then
		rig = beginRock(found, view, stage.Model)
	end
	if not rig then return end
	if view.IsCracked then
		found.IsCracked = true
	elseif view.Form < Tune.HEART_FROM then
		found.IsCracked = false
	end

	-- A timed press rushes it whole over SNAP_SECONDS, from however formed it was.
	local form = view.Form
	local snapAt = found.SnapAt
	if snapAt then
		local rush = math.clamp((clock - snapAt) / BoulderCore.Tune.SNAP_SECONDS, 0, 1)
		form = math.max(form, found.SnapForm + (1 - found.SnapForm) * rush * (2 - rush))
	end
	found.Form = form
	-- A timed rock swells into its bigger size, never in one frame (another's starts as its throw arrives).
	if view.IsTimed and not found.GrowAt then found.GrowAt = clock end
	local growAt = found.GrowAt
	local timed = if growAt then backOut(math.min((clock - growAt) / Tune.TIMED_GROW, 1), Tune.TIMED_OVERSHOOT) else 0
	local pulse = math.max(1 - (clock - found.PulseAt) / Tune.PULSE_SECONDS, 0)
	local size = stage.Size
		* view.Scale
		* (1 + (BoulderCore.Tune.TIMED_SIZE - 1) * timed)
		* (1 + Tune.PULSE_SIZE * pulse)
	local rock = view.Rock
	local shaken = (clock - found.CrackAt) / Tune.CRACK_SHAKE_SECONDS
	if shaken < 1 then
		local swing = math.sin(shaken * Tune.CRACK_SHAKES * 2 * math.pi) * (1 - shaken) ^ Tune.CRACK_FADE
		local across = swing * Tune.CRACK_SHAKE * rig.Shape.Radius * size
		rock *= CFrame.new(across, 0, 0) * CFrame.Angles(0, swing * Tune.CRACK_YAW, swing * Tune.CRACK_ROLL)
	end
	found.Rock, found.Size, found.Timed, found.Pulse = rock, size, timed, pulse
	found.Host, found.Unhost = view.Host, view.Host.CFrame:Inverse()
	found.IsDrawnWhole = form >= 1 or found.IsWhole
	setBurnt(rig, view.Count)
	placePieces(found, rig, view)
	if form >= 1 and not found.IsWhole then
		found.IsWhole = true
		found.FlareAt = clock
		-- It comes whole: a flash out of its heart.
		gargoyleFx.Burst("Burst", Tune.WHOLE_BURST, rock.Position, UP, gargoyleFx.Sized(math.max(size, 0.35)))
		gargoyleFx.Flash(rock.Position, 0.5, HOT, 0.3)
	end
	if not found.IsLit and form >= Tune.HEART_FROM then
		found.IsLit = true
		gargoyleFx.Burst("Burst", Tune.IGNITE, rock.Position, UP, 0.35)
		gargoyleFx.Flash(rock.Position, 0.3, AMBER, 0.25)
		cue("Ignite", rock.Position, BoulderCore.Stage(view.Count))
	end
	if not found.IsGrown and form >= Tune.CRYSTALS_FROM then
		found.IsGrown = true
		cue("Grow", rock.Position, BoulderCore.Stage(view.Count))
	end

	local radius = rig.Shape.Radius * size
	stepForming(found, radius)
	stepGlow(found, rig, view, radius, stepWindow(found, view, radius))
	stepOrbit(found, view, radius)
end

-- A timed press on `key`'s rock, on its holder's own screen: a burst of light and rays out of it, its ring snapping
-- into it, and every stone still on its way rushing in over SNAP_SECONDS (it is thrown as it is whole).
function boulderFx.Perfect(key: any)
	local found = helds[key]
	if not found or found.SnapAt then return end
	found.SnapAt = clock
	found.SnapForm = found.Form
	found.PulseAt = clock
	found.GrowAt = clock
	local at = found.Rock.Position
	local size = gargoyleFx.Sized(math.max(found.Size * 0.6, 0.35))
	gargoyleFx.Burst("Slam", Tune.PERFECT, at, UP, size)
	gargoyleFx.Burst("Burst", Tune.SNAP, at, UP, size)
	gargoyleFx.Flash(at, 1.1, HOT, 0.35)
	cue("Perfect", at, BoulderCore.Stage(found.Count))
	for _, orbiter in found.Orbiters do
		if orbiter.Shown then gargoyleFx.Burst("Wake", Tune.LAND, orbiter.Part.Position, UP, 0.35) end
		setOrbiterShown(orbiter, false)
	end
end

-- A timed rock thrown (every side's word, as it leaves the hand): whatever is still flying to it snaps into place, it
-- pops with a flash and its ring goes into it.
function boulderFx.Snap(key: any)
	local found = helds[key]
	if not found then return end
	found.PopAt = clock
	found.IsWhole = true
	if not found.GrowAt then found.GrowAt = clock end
	local at = found.Rock.Position
	local size = gargoyleFx.Sized(math.max(found.Size, 0.35))
	gargoyleFx.Burst("Burst", Tune.SNAP, at, UP, size)
	gargoyleFx.Flash(at, 0.6, HOT, 0.25)
	cue("Snap", at, BoulderCore.Stage(found.Count))
	for _, orbiter in found.Orbiters do
		if orbiter.Shown then gargoyleFx.Burst("Wake", Tune.LAND, orbiter.Part.Position, UP, 0.35) end
		setOrbiterShown(orbiter, false)
	end
end

-- A press too early on `key`'s rock: it cracks, its glow dims, dust and chips fall off it and its ring drops.
function boulderFx.Crack(key: any)
	local found = helds[key]
	if not found then return end
	found.IsCracked = true
	found.CrackAt = clock
	gargoyleFx.Burst("Wake", Tune.CRACK, found.Rock.Position, UP, gargoyleFx.Sized(math.max(found.Size, 0.35)))
	cue("Crack", found.Rock.Position, BoulderCore.Stage(found.Count))
	for _, orbiter in found.Orbiters do
		if orbiter.Shown then gargoyleFx.Burst("Chips", Tune.TEAR_CHIPS, orbiter.Part.Position, -UP, 0.35) end
		setOrbiterShown(orbiter, false)
	end
end

-- The holder `key` put the rock away: it goes. What it threw flies on.
function boulderFx.Drop(key: any)
	local found = helds[key]
	if not found then return end
	helds[key] = nil
	local rig = found.Rig
	if rig then putBack(rig) end
	for _, orbiter in found.Orbiters do
		orbiter.Part:Destroy()
	end
	local forming = found.Forming
	if forming then forming.Part:Destroy() end
end

-- ================================================================ The throw

-- `key`'s rock leaves the palm from where it was drawn last (written into `throw.From`), and flies as `throw` says.
function boulderFx.Throw(key: any, throw: TThrow)
	local found = helds[key]
	local rig = if found then found.Rig else nil
	if not found or not rig then return end
	found.Rig = nil
	found.Count = -1
	local rock, size = found.Rock, found.Size
	throw.From = rock.Position

	-- Its heart flies anchored and its pieces ride it, every one in its place (whatever was still on its way to it: it
	-- is thrown whole); its debris is strung out behind it on its own.
	local stage = BoulderCore.StageOf(throw.Count)
	local spread = stage.Spread * Tune.SPREAD * size
	local shape = rig.Shape
	local heartRest = restOf(shape.Pieces[1], size, spread)
	local unheart = heartRest:Inverse()
	local heart = rig.Parts[1]
	rig.Welds[1].Part0 = nil
	heart.Anchored = true
	heart.CFrame = rock * heartRest
	local folderNow = partsFolder()
	for index, piece in shape.Pieces do
		local part = rig.Parts[index]
		if piece.Kind == "Debris" and piece.Rank > stage.Debris then
			setShown(rig, index, false)
			continue
		end
		setShown(rig, index, true)
		setSize(rig, index, if piece.Kind == "Crystal" then size * stage.Grown else size)
		if piece.Kind == "Debris" then
			anchorAt(rig, index, rock * restOf(piece, size, spread))
		elseif index > 1 then
			setOffset(rig, index, unheart * restOf(piece, size, spread))
		end
		if not part.Parent then part.Parent = folderNow end
	end
	for _, orbiter in found.Orbiters do
		setOrbiterShown(orbiter, false)
	end

	local offset = throw.Stop - rock.Position
	local way = if offset.Magnitude > 1e-3 then offset.Unit else rock.LookVector
	local side = way:Cross(UP)
	local axis = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local worldSize = stage.Size * throw.Scale * (if throw.IsTimed then BoulderCore.Tune.TIMED_SIZE else 1)
	local radius = shape.Radius * worldSize
	gargoyleFx.Burst("ShardHit", Tune.RELEASE, rock.Position, way, gargoyleFx.Sized(math.max(radius * 0.6, 0.35)))
	cue("Throw", rock.Position, BoulderCore.Stage(throw.Count), heart)

	local stageGlow = Tune.GLOWS[BoulderCore.Stage(throw.Count)]
	rig.Light.Brightness = Tune.FLIGHT_LIGHT * stageGlow / Tune.GLOW_MID
	rig.Light.Color = AMBER
	rig.Light.Range = radius * Tune.FLIGHT_LIGHT_RANGE
	rig.TrailA.Position = Vector3.new(0, radius * Tune.RIBBON, 0)
	rig.TrailB.Position = Vector3.new(0, -radius * Tune.RIBBON, 0)
	local trail = rig.Trail
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	setGlow(rig, stageGlow * (if throw.IsTimed then Tune.GLOW_TIMED else 1) + Tune.GLOW_FLARE * 0.5)
	setBurnt(rig, throw.Count)

	flights[#flights + 1] = {
		Rig = rig,
		Throw = throw,
		Age = 0,
		Way = way,
		Axis = axis,
		Spin = Tune.TUMBLE / math.max(radius, 0.5),
		Turn = rock.Rotation,
		SizeFrom = size,
		SizeTo = worldSize,
		Size = size,
		PlacedSize = size,
		Heart = heart.CFrame,
		NextPlough = 1,
		Knocked = 0,
		OnRock = table.create(#rig.Parts, true),
		Shed = 0,
		Last = rock.Position,
	}
end

-- Part `index` of `rig` let loose at `at` turned `turn`, flying `velocity`, landing on a floor at `floorY`.
local function loosen(rig: TRig, index: number, at: Vector3, turn: CFrame, velocity: Vector3, floorY: number)
	-- Past MOST_LOOSE one gives way (an early one: the list is not kept in order).
	if #looses >= Tune.MOST_LOOSE then
		local oldest = looses[1]
		looses[1] = looses[#looses]
		looses[#looses] = nil
		setShown(oldest.Rig, oldest.Index, false)
		oldest.Rig.Loose -= 1
		if oldest.Rig.Loose <= 0 then putBack(oldest.Rig) end
	end
	rig.Loose += 1
	local spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	looses[#looses + 1] = {
		Rig = rig,
		Index = index,
		At = at,
		Velocity = velocity,
		Turn = turn,
		Spin = if spin.Magnitude > 1e-3 then spin.Unit * Tune.SPIN * random:NextNumber(0.5, 1) else UP,
		FloorY = floorY,
		Lie = random:NextNumber(Tune.LIE.Min, Tune.LIE.Max),
		DownFor = nil,
		Size = rig.Sizes[index],
		Bounced = false,
	}
end

local function floorYUnder(at: Vector3, reach: number): number
	local floor = floorDown(at + UP * Tune.BURST_LOOK_UP, reach + Tune.BURST_LOOK_UP + 40)
	return if floor then floor.Y else at.Y - reach - 20
end

-- A rock gets to a body on its line: chips and pixels thrown on through, and a stone knocked off it sideways.
local function plough(flight: TFlight, point: Vector3, rockAt: CFrame)
	gargoyleFx.Burst("ShardHit", Tune.PLOUGH, point, flight.Way, gargoyleFx.Sized(math.max(flight.Size * 0.8, 0.5)))
	local onPlough = boulderFx.OnPlough
	if onPlough then onPlough(point, BoulderCore.Stage(flight.Throw.Count)) end
	cue("Plough", point, BoulderCore.Stage(flight.Throw.Count))

	if flight.Knocked >= Tune.KNOCK_MOST then return end
	flight.Knocked += 1
	-- A stone still on it, at random.
	local rig = flight.Rig
	local best, bestScore = 0, -math.huge
	for index, piece in rig.Shape.Pieces do
		if piece.Kind ~= "Stone" or not flight.OnRock[index] then continue end
		local score = random:NextNumber()
		if score > bestScore then
			best, bestScore = index, score
		end
	end
	if best == 0 then return end
	flight.OnRock[best] = false
	local frame = looseFrom(rig, best, flight.Heart)
	local out = frame.Position - rockAt.Position
	local away = if out.Magnitude > 1e-3 then out.Unit else UP
	local velocity = away * random:NextNumber(Tune.KNOCK_OUT.Min, Tune.KNOCK_OUT.Max)
		+ UP * random:NextNumber(Tune.KNOCK_UP.Min, Tune.KNOCK_UP.Max)
		+ flight.Way * 10
	loosen(rig, best, frame.Position, frame.Rotation, velocity, floorYUnder(frame.Position, 10))
end

local function burst(flight: TFlight, rockAt: CFrame)
	local throw = flight.Throw
	local rig = flight.Rig
	local at = throw.Stop
	local surface = throw.Surface
	if surface then
		at += surface.Normal * Tune.BURST_OFF_WALL * flight.Size
	end
	local radius = throw.Radius
	local stage = BoulderCore.Stage(throw.Count)
	local reach = radius * Tune.BURST_FLOOR_REACH
	local found, facing = floorDown(at + UP * Tune.BURST_LOOK_UP, reach + Tune.BURST_LOOK_UP)
	local floor = if found and facing > 0.6 then found else nil
	local floorY = if floor then floor.Y else floorYUnder(at, 40)

	-- Every piece still on it flung out of its middle.
	local trail = rig.Trail
	if trail then trail.Enabled = false end
	rig.Light.Brightness = 0
	local fling = math.sqrt(math.max(flight.Size, 0.2))
	local speed = (throw.Stop - throw.From).Magnitude / math.max(throw.Seconds, 1e-3)
	-- Every piece let off the heart where it is drawn (the debris already flies on its own, and the heart is anchored).
	for index, part in rig.Parts do
		if not flight.OnRock[index] or not rig.Shown[index] then continue end
		local frame = if index == 1 or part.Anchored then part.CFrame else looseFrom(rig, index, flight.Heart)
		local out = frame.Position - rockAt.Position
		local away = if out.Magnitude > 1e-3 then out.Unit else UP
		local velocity = away * random:NextNumber(Tune.OUT.Min, Tune.OUT.Max) * fling
			+ UP * random:NextNumber(Tune.LIFT.Min, Tune.LIFT.Max) * fling
			+ flight.Way * speed * Tune.CARRY
		loosen(rig, index, frame.Position, frame.Rotation, velocity, floorY)
	end
	if rig.Loose <= 0 then putBack(rig) end

	local size = gargoyleFx.Sized(radius / Tune.DRAWN_REACH)
	gargoyleFx.Burst("Crumble", Tune.CRUMBLE, at, UP, size)
	gargoyleFx.Burst("Burst", Tune.HEART, at, UP, size)
	if floor then
		gargoyleFx.Blow(floor, radius, radius * Tune.CRATER, math.round(radius * Tune.BRICKS))
		if stage >= Tune.ECHO_FROM then gargoyleFx.Shock(floor, radius * Tune.ECHO, Tune.ECHO_AT) end
	else
		gargoyleFx.Flash(at, math.clamp(radius / Tune.DRAWN_REACH, 0.5, 1.6))
	end
	blasts.Add(at, radius, nil, 1 + 0.06 * stage)

	local onBurst = boulderFx.OnBurst
	if onBurst then onBurst(at, floor, stage, throw.IsTimed) end
	cue("Burst", at, stage, rig.Parts[1])
end

local function stepFlight(flight: TFlight, dt: number): boolean
	flight.Age += dt
	local throw = flight.Throw
	local flown = math.min(flight.Age / math.max(throw.Seconds, 1e-3), 1)
	local center = throw.From:Lerp(throw.Stop, flown)
	local grow = math.min(flight.Age / Tune.GROW_SECONDS, 1)
	local size = flight.SizeFrom + (flight.SizeTo - flight.SizeFrom) * (grow * grow * (3 - 2 * grow))
	flight.Size = size
	local turn = CFrame.fromAxisAngle(flight.Axis, -flight.Age * flight.Spin) * flight.Turn
	local rock = CFrame.new(center) * turn

	-- The bodies it goes through on the way.
	local ploughs = throw.Ploughs
	while flight.NextPlough <= #ploughs and flight.Age >= ploughs[flight.NextPlough].At do
		plough(flight, ploughs[flight.NextPlough].Point, rock)
		flight.NextPlough += 1
	end

	if flown >= 1 then
		burst(flight, rock)
		return false
	end

	-- Its heart moved and its pieces riding it, placed again only while it grows to its world size; its debris strung out
	-- behind it, tumbling on their own.
	local rig = flight.Rig
	local shape = rig.Shape
	local stage = BoulderCore.StageOf(throw.Count)
	local spread = stage.Spread * Tune.SPREAD * size
	local heartRest = restOf(shape.Pieces[1], size, spread)
	flight.Heart = rock * heartRest
	moveParts[#moveParts + 1] = rig.Parts[1]
	moveFrames[#moveFrames + 1] = flight.Heart
	local isGrowing = flight.PlacedSize ~= size
	flight.PlacedSize = size
	local unheart = heartRest:Inverse()
	local debrisAt = 0
	for index, piece in shape.Pieces do
		if index == 1 or not flight.OnRock[index] or not rig.Shown[index] then continue end
		if piece.Kind == "Debris" then
			debrisAt += 1
			setSize(rig, index, size)
			local behind = center - flight.Way * (shape.Radius * size + Tune.DEBRIS_LAG * debrisAt * size)
			moveParts[#moveParts + 1] = rig.Parts[index]
			moveFrames[#moveFrames + 1] = CFrame.new(behind + piece.Out * 0.35 * size)
				* CFrame.Angles(flight.Age * 5 + debrisAt, flight.Age * 3, 0)
		elseif isGrowing then
			setSize(rig, index, if piece.Kind == "Crystal" then size * stage.Grown else size)
			setOffset(rig, index, unheart * restOf(piece, size, spread))
		end
	end

	-- Grit and motes shed along the way.
	flight.Shed += (center - flight.Last).Magnitude
	flight.Last = center
	if flight.Shed >= Tune.FEED then
		flight.Shed = 0
		gargoyleFx.Burst("Wings", Tune.SHED, center, UP, gargoyleFx.Sized(math.max(size, 0.35)))
	end
	return true
end

-- A loose part a frame on: falling, bouncing once, sliding to a stop, lying, shrinking away. False once gone.
local function stepLoose(loose: TLoose, dt: number): boolean
	local rig = loose.Rig
	local index = loose.Index
	local half = rig.Parts[index].Size.Y * 0.35
	local downFor = loose.DownFor
	if downFor then
		downFor += dt
		loose.DownFor = downFor
		local gone = (downFor - loose.Lie) / Tune.SHRINK_SECONDS
		if gone >= 1 then
			setShown(rig, index, false)
			rig.Loose -= 1
			if rig.Loose <= 0 then putBack(rig) end
			return false
		end
		if gone > 0 then setSize(rig, index, loose.Size * (1 - gone)) end
		local slide = Vector3.new(loose.Velocity.X, 0, loose.Velocity.Z) * math.exp(-8 * downFor)
		loose.At += slide * dt
	else
		loose.Velocity -= UP * Tune.GRAVITY * dt
		loose.At += loose.Velocity * dt
		loose.Turn = CFrame.fromAxisAngle(loose.Spin.Unit, loose.Spin.Magnitude * dt) * loose.Turn
		if loose.At.Y - half <= loose.FloorY and loose.Velocity.Y < 0 then
			loose.At = Vector3.new(loose.At.X, loose.FloorY + half, loose.At.Z)
			if not loose.Bounced and -loose.Velocity.Y > 8 then
				loose.Bounced = true
				cue("Bounce", loose.At, 0)
				loose.Velocity = Vector3.new(
					loose.Velocity.X * Tune.FRICTION,
					-loose.Velocity.Y * Tune.BOUNCE,
					loose.Velocity.Z * Tune.FRICTION
				)
				loose.Spin *= 0.5
			else
				loose.DownFor = 0
				loose.Velocity = Vector3.new(loose.Velocity.X * Tune.FRICTION, 0, loose.Velocity.Z * Tune.FRICTION)
			end
		end
	end
	moveParts[#moveParts + 1] = rig.Parts[index]
	moveFrames[#moveFrames + 1] = CFrame.new(loose.At) * loose.Turn
	return true
end

-- Each frame, after every holder's Held: `dt` is the frame's seconds on the place's clock, `timeScale` the match's.
function boulderFx.Step(dt: number, timeScale: number)
	clock += dt
	table.clear(moveParts)
	table.clear(moveFrames)
	for index = #flights, 1, -1 do
		if stepFlight(flights[index], dt) then continue end
		flights[index] = flights[#flights]
		flights[#flights] = nil
	end
	for index = #looses, 1, -1 do
		if stepLoose(looses[index], dt) then continue end
		looses[index] = looses[#looses]
		looses[#looses] = nil
	end
	if #moveParts > 0 then gargoyleFx.Root():BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged) end
	gargoyleFx.Step(timeScale)
end

-- Half the width of throw `count`'s rock at a body's own size (studs), or nil while the place lacks its model: where
-- its holder's palm rests.
function boulderFx.Radius(count: number, isTimed: boolean): number?
	local stage = BoulderCore.StageOf(count)
	local shape = shapeOf(stage.Model)
	if not shape then return nil end
	return shape.Radius * stage.Size * (if isTimed then BoulderCore.Tune.TIMED_SIZE else 1)
end

return boulderFx
