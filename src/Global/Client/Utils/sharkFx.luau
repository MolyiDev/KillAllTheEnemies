-- The Shark Launcher's shot as it is seen (VFX.md 80 has every layer and why), drawn on SharkCore's beats: the ram's
-- blow and the channel's water at the muzzle (a crescent sheet of it thrown off), a copy of the launcher's own shark
-- leaving exactly where that one is drawn and growing as it flies (its build-up: tail, jaw, water and a glow of water
-- round it growing with it); flying on with its jaws open, a water ribbon and spray dragged behind it, its nose on the
-- curve (never turned faster than TURN_RATE); every body it flies through bitten on its way; then, its push run out,
-- bending down and diving nose first into the ground, as big as it has built up: its jaws slammed shut, the floor
-- breaking open round the hole, the dive's beats (a crown of water fingers, sheets arching off, foam ripples, the bite's
-- square ring at its reach, a crater, bricks, a flash), the survivors tossed up out of it (Bodies.Drive) and what it
-- kills thrown high (blasts, with a lift) or, for the giant (black), swallowed into the hole (swallows); and it goes on
-- under the ground along its heading, a last flick of its tail. Every side traces the same flight (SharkCore.Run over
-- its own arena) on the place's clock (Step's time scale: the match's slows with it), so the bites are drawn on the
-- beats they are dealt.
-- The look is on templates at ReplicatedStorage.Effects.SharkFx, a place instance, not Rojo, made by Assets/effects/shark
-- (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local fxLater = require(script.Parent.fxLater)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local sharkAction = require(script.Parent.sharkAction)
local swallows = require(script.Parent.swallows)
local thrownPieces = require(script.Parent.thrownPieces)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local sharkFx = {}

type TLayers = kitLayers.TLayers

-- The bodies it bites on its way and tosses where it dives, as the place draws them (AbilityController's Bodies leaf,
-- which the match's EnemiesController and the range's RangeController fill), and the ones near a point
-- (SharkController's).
export type TBodies = {
	GetCFrame: (id: number) -> CFrame?,
	Shape: (id: number) -> (vector?, boolean),
	Drive: (id: number, driver: (() -> CFrame?)?) -> (),
	-- The ids of the drawn bodies whose feet are within `radius` (flat) of `at`, into `into`: how many.
	Near: (at: Vector3, radius: number, into: { number }) -> number,
}
sharkFx.Bodies = nil :: TBodies?
-- A shark's beats, for the view's answer and its sounds (SharkController, Client/Utils/sharkSounds): this module plays
-- none, so its previews run with no bank. Out of the muzzle (with where it is each frame until it dives: nil after); a
-- body bitten on its way; the dive into the ground (its bite and shockwave); gone. A bite and the dive carry its power
-- there (SharkCore.Power of the distance flown: how hard it hits, built up).
sharkFx.OnLaunch = nil :: ((shark: TShark, at: Vector3, getAt: () -> Vector3?) -> ())?
sharkFx.OnPass = nil :: ((shark: TShark, at: Vector3, power: number) -> ())?
sharkFx.OnDive = nil :: ((shark: TShark, at: Vector3, radius: number, power: number) -> ())?
sharkFx.OnFinish = nil :: ((shark: TShark) -> ())?

local emit = burstLayers.Emit
local rollCount = burstLayers.Roll

local KIT = "SharkFx"
local SharkTune = SharkCore.Tune
local UP = Vector3.yAxis
local FLAT_XZ = Vector3.new(1, 0, 1)
local LIGHT_COLOR = Color3.fromRGB(200, 250, 246)
-- The shark drawn when the place has no launcher model yet: the launcher's colours on plain blocks, the size of its own
-- on a 6.2 stud launcher (4.4 studs nose to tail), its nose to -X.
local SLATE = Color3.fromRGB(90, 112, 136)
local SLATE_LIGHT = Color3.fromRGB(114, 138, 164)
local BELLY = Color3.fromRGB(232, 236, 239)
local MOUTH = Color3.fromRGB(170, 36, 44)
-- The launched shark's model (Assets/models/GunSources/SharkLauncher, `swim_build`), the giant's black one, and the
-- launcher's length they and the blocks are built for (each is grown by the launcher's Length over it to its own
-- shark's size). A giant model the place lacks draws it blue.
local SWIM_MODEL = "SwimShark"
local GIANT_MODEL = "SwimSharkBlack"
local FALLBACK_LAUNCHER = 6.2
-- The launched shark's length every burst is drawn for: 4.4 studs times SharkCore.SIZE. A bigger one grows its bursts
-- with it (TShark.Bulk).
local DRAWN_LENGTH = 8.8

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer.
	LAUNCH = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 4),
		Spray = NumberRange.new(12, 16),
		Shade = NumberRange.new(5, 7),
		Mist = NumberRange.new(3, 5),
	},
	RISE = {
		Spray = NumberRange.new(5, 7),
		Shade = NumberRange.new(2, 3),
		Mist = NumberRange.new(1, 2),
	},
	PASS = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 4),
		DarkBars = NumberRange.new(2, 3),
		Chips = NumberRange.new(7, 10),
		Spray = NumberRange.new(6, 8),
	},
	PASS_CHOMP = {
		Teeth = NumberRange.new(3, 4),
		Chips = NumberRange.new(4, 6),
	},
	-- The dive in beats: its first frame's picture, then the column of spray and what the flash throws, then the shell
	-- and the crown falling back, then what hangs and what stays.
	DIVE_STAGES = {
		{
			At = 0,
			Layers = {
				Core = NumberRange.new(1, 1),
				Slit = NumberRange.new(5, 6),
				DarkSlit = NumberRange.new(2, 3),
				Rays = NumberRange.new(14, 17),
				DarkRays = NumberRange.new(5, 6),
			},
		},
		{
			At = 0.03,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Geyser = NumberRange.new(12, 16),
				Streaks = NumberRange.new(12, 16),
				Splash = NumberRange.new(16, 20),
				SplashShade = NumberRange.new(6, 8),
				Body = NumberRange.new(5, 6),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(10, 13),
				ShellShade = NumberRange.new(4, 6),
				Chips = NumberRange.new(14, 18),
				Pops = NumberRange.new(3, 5),
			},
		},
		{
			At = 0.11,
			Layers = {
				Glints = NumberRange.new(6, 8),
				Puffs = NumberRange.new(7, 9),
				Mist = NumberRange.new(5, 7),
				Stain = NumberRange.new(1, 1),
			},
		},
	},
	JET = {
		Finger = NumberRange.new(2, 3),
		Tip = NumberRange.new(4, 6),
		TipShade = NumberRange.new(2, 3),
	},
	RIPPLE = { First = NumberRange.new(1, 1), Second = NumberRange.new(1, 1) },
	CHOMP = {
		Core = NumberRange.new(1, 1),
		Teeth = NumberRange.new(6, 8),
		DarkTeeth = NumberRange.new(3, 4),
		Chips = NumberRange.new(8, 12),
	},
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	-- The bite's reach the kit's Erupt, Ring and Ripple are drawn for (the generator's BITE_DRAWN): grown to the bite's
	-- own. The ring leaves RING_AT after the flash, the ripples RIPPLE_AT, the floor breaks at FLOOR_AT, DUST_PUFFS puffs
	-- go flat at DUST_AT, the ring ends as pixels at CRUMBS_AT. A size is rounded to SIZE_STEP (kitLayers.PlaceSized
	-- keeps a copy a size).
	BITE_DRAWN = 11,
	RING_AT = 0.03,
	RIPPLE_AT = 0.06,
	FLOOR_AT = 0.02,
	DUST_AT = 0.08,
	DUST_PUFFS = 10,
	CRUMBS_AT = 0.36,
	FLOOR_HEIGHT = 0.12,
	SIZE_STEP = 0.05,
	-- The crown: JETS fingers round the hole, JET_OUT studs (times its bulk) out from it, each leaning JET_LEAN out of
	-- upright.
	JETS = 11,
	JET_OUT = 1.6,
	JET_LEAN = math.rad(32),
	-- The sheets (Sheet): SHEETS crescents arching off the dive, out to SHEET_REACH of the bite's reach and SHEET_HEIGHT
	-- studs high (times its bulk), SHEET_WIDTH wide, over SHEET_SECONDS; one at the launch, LAUNCH_SHEET of that.
	SHEETS = 5,
	SHEET_REACH = 0.85,
	SHEET_HEIGHT = 6,
	SHEET_WIDTH = 3.2,
	SHEET_SECONDS = 0.6,
	LAUNCH_SHEET = 0.45,
	LAUNCH_SHEET_REACH = 6,
	LAUNCH_SHEET_SECONDS = 0.35,
	-- Out of the launcher: from exactly where and how big its own shark lies there (first person: the copy's), eased onto
	-- its flight over its first BLEND studs, place, turn and size, then drawn at SharkCore.SizeAt (it grows as it flies).
	-- A burst in first person is CLOSE_SCALE big.
	BLEND = 7,
	CLOSE_SCALE = 0.35,
	-- The giant's bursts are GIANT_BURST times as big (its bites on its way GIANT_PASS_BURST).
	GIANT_BURST = 1.6,
	GIANT_PASS_BURST = 1.4,
	-- Where on it things ride, shares of its own size: its mouth MOUTH_AT of its nose ahead of its middle; its wake
	-- WAKE_AT of its length behind; the water ribbon's ends TRAIL_BACK of the tail's length back and TRAIL_HALF of its
	-- height either side.
	MOUTH_AT = 0.88,
	WAKE_AT = 0.45,
	TRAIL_BACK = 0.35,
	TRAIL_HALF = 0.25,
	-- Its parts' Size is written in steps of this share of the launcher's shark, so one growing is not a Size write a
	-- piece every frame.
	PIECE_SIZE_STEP = 0.02,
	-- The bodies looked for round a stretch of its flight or its bite are this much past its reach (their own radius).
	PASS_PAD = 4,
	TOSS_PAD = 2,
	-- Nothing streams off it while its middle is within this (plus half its length) of the camera.
	CAMERA_CLEAR = 6,
	-- The build-up as it grows (SharkCore.Growth): its tail beats BUILD_BEAT times faster and BUILD_WAG times wider
	-- full grown, its jaw works JAW_WORK of its gape at JAW_RATE; its water off it from BUILD_LOW of the rate to twice
	-- it, the glow of water round it (Aura) from nothing to AURA_RATE, set by RATE_STEPS steps.
	BUILD_BEAT = 0.6,
	BUILD_WAG = 0.8,
	JAW_RATE = 18,
	JAW_WORK = 0.6,
	BUILD_LOW = 0.3,
	AURA_RATE = 60,
	RATE_STEPS = 10,
	-- Its dive by how far it has built up: bursts from BURST_LOW of their size and COUNT_LOW of their counts, the crown
	-- from JETS_LOW fingers and SHEETS_LOW sheets, the light from LIGHT_LOW (the ring stays at the dealt reach).
	BURST_LOW = 0.6,
	COUNT_LOW = 0.45,
	JETS_LOW = 4,
	SHEETS_LOW = 2,
	LIGHT_LOW = 0.5,
	-- Its nose never turns faster than this (radians a second): the curve's own heading turns smoothly, but a wall or a
	-- floor met on its way leaves a last segment of its own way (a 23 degree step in one frame in the range's hall).
	TURN_RATE = math.rad(240),
	-- In flight: its jaws open JAW_OPEN (radians about their hinge from the model's own, which is shut), slammed shut over
	-- the last JAW_CLOSE seconds before it dives in; its tail beating TAIL_WAG at TAIL_RATE radians a second; its body
	-- rolling ROLL at ROLL_RATE.
	JAW_OPEN = math.rad(34),
	JAW_CLOSE = 0.07,
	TAIL_WAG = math.rad(22),
	TAIL_RATE = 24,
	ROLL = math.rad(8),
	ROLL_RATE = 7,
	-- Going under: on along its heading at its last speed, its tail flicking TAIL_FLICK at FLICK_RATE as it goes; a
	-- piece wholly under the floor's top is hidden, so nothing shows under a thin floor.
	TAIL_FLICK = math.rad(50),
	FLICK_RATE = 30,
	-- A body bitten on its way: the jaws snap shut over PASS_SNAP and open again over PASS_OPEN. At most PASSES are drawn
	-- a shark; what one of them kills is thrown off its line (a blast PASS_THROW round the shark, PASS_LIFT).
	PASS_SNAP = 0.04,
	PASS_OPEN = 0.1,
	PASSES = 10,
	PASS_THROW = 4,
	PASS_LIFT = 1.4,
	-- What the dive kills is thrown out of it with LIFT times a blast's up (blasts), the giant's swallowed into the hole
	-- for SWALLOW seconds (a kill reaches a client a round trip after it is dealt).
	LIFT = 2.1,
	SWALLOW = 0.8,
	-- The dive's crater: CRATER of its reach, standing CRATER_HOLD; the hole's own ring HOLE (times its bulk) standing
	-- HOLE_HOLD, the floor breaking open round where it goes in.
	CRATER = 0.5,
	CRATER_HOLD = 0.9,
	HOLE = 2.6,
	HOLE_HOLD = 0.5,
	-- Bricks thrown out of the dive (GIANT_BRICKS times as many for the giant); how fast out and up.
	GIANT_BRICKS = 2.5,
	BRICKS_THROWN = NumberRange.new(10, 14),
	BRICK_OUT = NumberRange.new(10, 28),
	BRICK_LIFT = NumberRange.new(34, 58),
	-- Pools, and nothing broken past SLAB_RANGE from the camera.
	SLABS = 150,
	BRICKS = 60,
	SHEET_POOL = 24,
	SLAB_RANGE = 140,
	FLOOR_COLOR = Color3.fromRGB(150, 150, 150),
	-- Particles a second off it in flight (the giant's more).
	DRIP_RATE = 40,
	WAKE_RATE = 55,
	GIANT_RATE = 1.8,
	-- A survivor's toss: tipped back TOSS_TILT off the bite at its top, landing where it is shoved.
	TOSS_TILT = math.rad(48),
	-- The dive's light.
	LIGHT_BRIGHTNESS = 0.47,
	LIGHT_RANGE = 36,
	LIGHT_SECONDS = 0.45,
	LIGHT_UP = 4,
	LIGHT_REACH = 140,
})

-- A piece of the drawn shark: its part, its place in the shark's own frame at size 1 (the launcher's own size), its
-- size there, and what it is (0 its body, 1 its jaw, 2 its tail).
type TPiece = { Part: BasePart, Offset: CFrame, Size: Vector3, Kind: number }
-- A copy of the shark: its pieces, the jaw's hinge and the tail's root in its frame (size 1), its nose ahead of its
-- middle and its length nose to tail, the size its parts were last written at, and the source it was made from (spares
-- are kept for the next shot of the same source).
type TCopy = {
	Pieces: { TPiece },
	Hinge: Vector3,
	TailRoot: Vector3,
	Nose: number,
	Length: number,
	Drawn: number,
	Source: Instance,
	Parts: { BasePart },
	Frames: { CFrame },
	-- The water ribbon's two ends on its tail and the ribbon (nil while the place lacks the template), and which pieces
	-- are hidden under the floor.
	TrailTop: Attachment?,
	TrailBottom: Attachment?,
	Trail: Trail?,
	Hidden: { [BasePart]: true },
}

-- A body tossed by the bite: its id, where it stood, where it lands, and when (the module's clock).
type TToss = { Id: number, From: CFrame, To: Vector3, At: number, Away: Vector3 }

export type TShark = {
	Holder: Model,
	Gun: TData.TGun,
	IsOwn: boolean,
	IsGiant: boolean,
	Muzzle: () -> Attachment?,
	NearScale: number,
	Run: SharkCore.TRun,
	-- When it was fired, and when it was last drawn (the module's clock).
	StartAt: number,
	StepAt: number,
	-- Its full size against the launcher's own shark, and how big it is drawn against the length the bursts are drawn
	-- for (DRAWN_LENGTH): its full size from its launch, the size it has grown to from its dive.
	Size: number,
	Bulk: number,
	-- The dive's reach, as it will have grown by then.
	Radius: number,
	-- Where its nose leaves (the muzzle) and the way it points then (level along the aim).
	Start: Vector3,
	StartWay: Vector3,
	-- The floor where it dives in and its colour.
	BiteFloor: Vector3,
	BiteColor: Color3,
	HasLaunched: boolean,
	HasDived: boolean,
	Flown: number,
	Passed: { [number]: true },
	Passes: number,
	PassAt: number,
	Tossed: { TToss },
	Seed: number,
	-- The shark lying in the launcher it leaves from (nil: none drawn), as it was last drawn before it left; the copy's
	-- frame and size as it leaves, made to lie exactly on it (set at its launch).
	Lying: BasePart?,
	LyingFrame: CFrame?,
	LyingSize: Vector3?,
	StartFrame: CFrame,
	StartSize: number,
	-- How far it has grown (SharkCore.Growth: 0 as it leaves, 1 full grown) and the size it is drawn at now; how far it
	-- will have grown where it dives in.
	Growth: number,
	Grown: number,
	FinalGrowth: number,
	-- Its tail's and jaw's beat, run on as their rates grow; the rate step its emitters were last set at.
	TailPhase: number,
	JawPhase: number,
	RateStep: number,
	-- The curve's heading, turned no faster than TURN_RATE (what its nose follows once clear of the launcher).
	Heading: Vector3,
	-- Where it is drawn now: its middle and its nose's way; its mouth; the way it dives in along and how fast it goes on
	-- under the ground (its speed as it dives in).
	Middle: Vector3,
	Nose: Vector3,
	Mouth: Vector3?,
	DiveWay: Vector3,
	SinkSpeed: number,
	-- Drawn: the copy, the rated emitters riding it.
	Copy: TCopy?,
	Drip: TLayers?,
	Wake: TLayers?,
	Aura: TLayers?,
}

local kit = heldFx.Kit(kitLayers.New({ Stain = true, Under = true, Wash = true, Shock = true, Echo = true }))
local slabs = brokenFloor.NewPool("SharkSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("SharkBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local sharks: { TShark } = {}
local spareDrips: { TLayers } = {}
local spareWakes: { TLayers } = {}
local spareAuras: { TLayers } = {}
local spareCopies: { [Instance]: { TCopy } } = {}
local laters: fxLater.TCalls = {}
local near: { number } = {}
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightFrom, lightPeak = 0, 0
-- The crescent sheets out (Sheet: a Beam between two attachments, bent and thinned by code), and spares.
type TSheet = {
	Beam: Beam,
	From: Attachment,
	To: Attachment,
	Start: number,
	Seconds: number,
	At: Vector3,
	Out: Vector3,
	Reach: number,
	Height: number,
	Width: number,
}
local sheets: { TSheet } = {}
local spareSheets: { TSheet } = {}
local random = Random.new()
local folder: Folder? = nil
local fallback: Model? = nil
-- The module's clock: real seconds run at the scale each Step is given (the match's slows and stops with it), and the
-- os.clock of the last Step. Every beat is timed on it.
local clock = 0
local lastReal = os.clock()
-- Where the camera is, read once a Step.
local cameraAt = Vector3.zero
-- What a shark flies through and breaks: decided once the place's world is in (the match's arena: sightCast's own,
-- nil; the lobby's world in the lobby).
local isCastKnown = false
local castParams: RaycastParams? = nil

local function later(delay: number, run: () -> ())
	fxLater.Add(laters, clock + delay, run)
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kitFolder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = kitFolder
	return kitFolder
end

local function template(name: string): Instance?
	local found = templates()
	return if found then found:FindFirstChild(name) else nil
end

-- A size rounded to SIZE_STEP: a size worked out from a passive is kept to a few copies (kitLayers.PlaceSized).
local function stepped(size: number): number
	return math.max(math.round(size / Tune.SIZE_STEP) * Tune.SIZE_STEP, Tune.SIZE_STEP)
end

local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	if not template(name) then return nil end
	return kitLayers.PlaceSized(kit, name, stepped(size or 1), at, up)
end

-- Template `name` thrown at `at` (+Y along `up`), grown `size`, each layer's count `more` times its roll.
local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3?,
	size: number?,
	more: number?
)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, math.round(rollCount(range) * (more or 1)))
	end
end

-- The kit's parts under folder `name`, in name order, kept in `into` once found (empty while the place lacks them).
local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

builtAhead.Add("SharkFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end)

-- What a shark flies through and breaks: the arena in a match (sightCast's own: nil), the lobby's world in the lobby.
local function getCastParams(): RaycastParams?
	if isCastKnown then return castParams end
	if Workspace:FindFirstChild("Arena") then
		isCastKnown = true
		return nil
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	isCastKnown, castParams = true, params
	return params
end

-- What SharkCore.Run traces with on this client.
local function cast(origin: Vector3, direction: Vector3): RaycastResult?
	return (sightCast(origin, direction, getCastParams()))
end

-- The floor under `at` (looked for from a little over it) and its colour, or `at` itself and a grey.
local function floorUnder(at: Vector3): (Vector3, Color3)
	local hit = sightCast(at + UP * 2, -UP * 10, getCastParams())
	if not hit then return at, Tune.FLOOR_COLOR end
	local part = hit.Instance
	return hit.Position, if part:IsA("BasePart") and not part:IsA("Terrain") then part.Color else Tune.FLOOR_COLOR
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function easeOut(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

-- From `low` at no build-up to 1 at a full one.
local function built(low: number, build: number): number
	return low + (1 - low) * build
end

-- How far a box `size` big turned by `frame` reaches either way along the world's (or its parent frame's) axes.
local function halfExtent(frame: CFrame, size: Vector3): Vector3
	return (frame.RightVector * size.X):Abs() / 2
		+ (frame.UpVector * size.Y):Abs() / 2
		+ (frame.LookVector * size.Z):Abs() / 2
end

-- Its back's way for a nose along `heading`: up, square to the heading (`otherwise` when it points straight up or down).
local function dorsalOf(heading: Vector3, otherwise: Vector3): Vector3
	local dorsal = UP - heading * heading:Dot(UP)
	return if dorsal.Magnitude > 1e-3 then dorsal.Unit else otherwise
end

local function cameraDistance(at: Vector3): number
	return (at - cameraAt).Magnitude
end

-- A spare copy of the rated template `name` (its emitters off), or a new one; nil while the place lacks it.
local function takeRated(name: string, spares: { TLayers }, rate: number): TLayers?
	local layers = table.remove(spares)
	if not layers then
		local found = template(name)
		if not found then return nil end
		layers = kitLayers.CopyOf(kit, found)
	end
	local taken = layers :: TLayers
	for _, emitter in taken.Emitters do
		emitter.Rate = rate
		emitter.Enabled = true
	end
	return taken
end

-- Every emitter of `layers` at `rate` a second.
local function setRate(layers: TLayers?, rate: number)
	if not layers then return end
	for _, emitter in layers.Emitters do
		emitter.Rate = rate
	end
end

local function giveRated(layers: TLayers?, spares: { TLayers })
	if not layers then return end
	for _, emitter in layers.Emitters do
		emitter.Enabled = false
	end
	layers.Attachment.Parent = Workspace.Terrain
	spares[#spares + 1] = layers
end

-- ================================================================ The drawn shark

local function fxFolder(): Folder
	local made = folder
	if made and made.Parent then return made end
	local new = Instance.new("Folder")
	new.Name = "SharkFx"
	new.Parent = Workspace
	folder = new
	return new
end

-- A shark of plain blocks in the launcher's colours, for a place without the launcher's model.
local function fallbackShark(): Model
	local made = fallback
	if made then return made end
	local model = Instance.new("Model")
	model.Name = "Shark"
	local function block(name: string, size: Vector3, at: Vector3, color: Color3, isWedge: boolean?, turn: CFrame?)
		local part: BasePart = if isWedge then Instance.new("WedgePart") else Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(at) * (turn or CFrame.identity)
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
		return part
	end
	local body = block("Body", Vector3.new(3, 0.95, 0.95), Vector3.new(0.4, 0.15, 0), SLATE)
	block("Belly", Vector3.new(2.6, 0.3, 0.8), Vector3.new(0.1, -0.42, 0), BELLY)
	block("Head", Vector3.new(1.3, 0.75, 0.9), Vector3.new(-1.65, 0.25, 0), SLATE_LIGHT)
	block("Mouth", Vector3.new(0.9, 0.2, 0.7), Vector3.new(-1.75, -0.2, 0), MOUTH)
	block("Jaw", Vector3.new(1.1, 0.25, 0.75), Vector3.new(-1.7, -0.42, 0), BELLY)
	-- The dorsal fin and the tail: wedges whose slope faces back.
	block(
		"Fin",
		Vector3.new(0.15, 0.95, 1.0),
		Vector3.new(0.05, 1.05, 0),
		SLATE,
		true,
		CFrame.Angles(0, math.pi / 2, 0)
	)
	block(
		"Tail",
		Vector3.new(0.15, 1.2, 0.8),
		Vector3.new(2.25, 0.35, 0),
		SLATE,
		true,
		CFrame.Angles(0, math.pi / 2, 0)
	)
	block("FinLeft", Vector3.new(0.7, 0.1, 0.6), Vector3.new(-0.5, -0.3, 0.75), SLATE_LIGHT)
	block("FinRight", Vector3.new(0.7, 0.1, 0.6), Vector3.new(-0.5, -0.3, -0.75), SLATE_LIGHT)
	model.PrimaryPart = body
	fallback = model
	return model
end

-- What a copy is made from, how much it is grown to the gun's Length, and its frame: the launched shark the launcher's
-- build makes beside it (Models.Guns.Mythic.SwimShark, the giant's SwimSharkBlack), placed by its Frame (its box, nose
-- to -X), its jaw and tail pieces of their own with Pivots; or the blocks.
local function sourceOf(gun: TData.TGun, isGiant: boolean): (Instance, number, CFrame)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local rarity = if guns then guns:FindFirstChild(gun.Rarity) else nil
	local black = if rarity and isGiant then rarity:FindFirstChild(GIANT_MODEL) else nil
	local swim = black or (if rarity then rarity:FindFirstChild(SWIM_MODEL) else nil)
	local frame = if swim then swim:FindFirstChild("Frame") else nil
	if swim and swim:IsA("Model") and frame and frame:IsA("BasePart") then
		return swim, gun.Length / FALLBACK_LAUNCHER, frame.CFrame
	end
	-- Else blocks, grown to the launcher's own shark (4.4 studs on a 6.2 stud launcher).
	return fallbackShark(), gun.Length / FALLBACK_LAUNCHER, CFrame.identity
end

local function kindOf(part: Instance, root: Instance): number
	local at: Instance? = part
	while at and at ~= root do
		if string.find(at.Name, "Jaw") then return 1 end
		if string.find(at.Name, "Tail") then return 2 end
		at = at.Parent
	end
	return 0
end

-- A copy of the shark (its own meshes and paint), its pieces placed in its own frame; a spare one when there is.
local function takeCopy(gun: TData.TGun, isGiant: boolean): TCopy
	local source, scale, reference = sourceOf(gun, isGiant)
	local spares = spareCopies[source]
	local spare = if spares then table.remove(spares) else nil
	if spare then
		for _, part in spare.Parts do
			part.Parent = fxFolder()
		end
		return spare
	end

	local pieces: { TPiece } = {}
	local parts: { BasePart } = {}
	local hinge, tailRoot = nil :: Vector3?, nil :: Vector3?
	local nose, tailEnd = 0, 0
	local jawFront, jawBack, tailFront = math.huge, -math.huge, math.huge
	local jawTop = -math.huge
	for _, descendant in source:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == "Pivot" then
			local kind = kindOf(descendant, source)
			local at = reference:PointToObjectSpace(descendant.WorldPosition) * scale
			if kind == 1 then
				hinge = at
			elseif kind == 2 then
				tailRoot = at
			end
			continue
		end
		if not descendant:IsA("BasePart") or descendant.Name == "Frame" then continue end
		local part = descendant:Clone()
		for _, child in part:GetChildren() do
			if child:IsA("Attachment") or child:IsA("JointInstance") or child:IsA("Constraint") then child:Destroy() end
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Parent = fxFolder()
		local offset = reference:ToObjectSpace(descendant.CFrame)
		offset = CFrame.new(offset.Position * scale) * offset.Rotation
		local size = descendant.Size * scale
		-- Drawn at size 1 (the launcher's own shark) until pose writes another.
		part.Size = size
		local kind = kindOf(descendant, source)
		-- How far each piece reaches in the shark's frame (its box turned into it).
		local half = halfExtent(offset, size)
		nose = math.max(nose, -(offset.Position.X - half.X))
		tailEnd = math.max(tailEnd, offset.Position.X + half.X)
		if kind == 1 then
			jawFront = math.min(jawFront, offset.Position.X - half.X)
			jawBack = math.max(jawBack, offset.Position.X + half.X)
			jawTop = math.max(jawTop, offset.Position.Y + half.Y)
		elseif kind == 2 then
			tailFront = math.min(tailFront, offset.Position.X - half.X)
		end
		pieces[#pieces + 1] = { Part = part, Offset = offset, Size = size, Kind = kind }
		parts[#parts + 1] = part
	end
	-- With no Pivot in the model: the jaw turns about its back top edge, the tail about its front.
	if not hinge then hinge = if jawBack > -math.huge then Vector3.new(jawBack, jawTop, 0) else Vector3.zero end
	if not tailRoot then tailRoot = if tailFront < math.huge then Vector3.new(tailFront, 0, 0) else Vector3.zero end
	local frames = table.create(#parts, CFrame.identity)
	-- The water ribbon off its tail.
	local tailPart: BasePart? = nil
	for _, piece in pieces do
		if piece.Kind == 2 then tailPart = piece.Part end
	end
	local streak = template("Streak")
	local trailTop, trailBottom, trail = nil, nil, nil
	if tailPart and streak and streak:IsA("Trail") then
		trailTop = Instance.new("Attachment")
		trailTop.Parent = tailPart
		trailBottom = Instance.new("Attachment")
		trailBottom.Parent = tailPart
		local made = streak:Clone()
		made.Attachment0 = trailTop
		made.Attachment1 = trailBottom
		made.Parent = tailPart
		trail = made
	end
	return {
		Pieces = pieces,
		Hinge = hinge :: Vector3,
		TailRoot = tailRoot :: Vector3,
		Nose = nose,
		Length = nose + tailEnd,
		Drawn = 1,
		Source = source,
		Parts = parts,
		Frames = frames,
		TrailTop = trailTop,
		TrailBottom = trailBottom,
		Trail = trail,
		Hidden = {},
	}
end

local function giveCopy(copy: TCopy?)
	if not copy then return end
	for _, piece in copy.Pieces do
		piece.Part.Parent = nil
	end
	for part in copy.Hidden do
		part.Transparency = 0
	end
	table.clear(copy.Hidden)
	local trail = copy.Trail
	if trail then trail.Enabled = false end
	local spares = spareCopies[copy.Source]
	if not spares then
		spares = {}
		spareCopies[copy.Source] = spares
	end
	table.insert(spares :: { TCopy }, copy)
end

-- The shark's frame with its middle at `center`, its nose along `nose` and its back along `dorsal` (its dorsal fin's
-- way): the model's nose is its -X.
local function frameOf(center: Vector3, nose: Vector3, dorsal: Vector3): CFrame
	local tail = -nose
	local up = dorsal - tail * dorsal:Dot(tail)
	up = if up.Magnitude > 1e-3 then up.Unit else UP
	return CFrame.fromMatrix(center, tail, up)
end

-- The copy drawn at `frame`, grown `size`, its jaw turned `jaw` and its tail `tail` (radians) about their roots. Its
-- parts' Size is written only when its size passes another PIECE_SIZE_STEP.
local function pose(copy: TCopy, frame: CFrame, size: number, jaw: number, tail: number)
	local written = math.max(math.round(size / Tune.PIECE_SIZE_STEP) * Tune.PIECE_SIZE_STEP, Tune.PIECE_SIZE_STEP)
	local resize = written ~= copy.Drawn
	if resize then copy.Drawn = written end
	local hinge = copy.Hinge * size
	local root = copy.TailRoot * size
	local jawTurn = CFrame.new(hinge) * CFrame.Angles(0, 0, jaw) * CFrame.new(-hinge)
	local tailTurn = CFrame.new(root) * CFrame.Angles(0, tail, 0) * CFrame.new(-root)
	local frames = copy.Frames
	for index, piece in copy.Pieces do
		local offset = piece.Offset
		local placed = CFrame.new(offset.Position * size) * offset.Rotation
		if piece.Kind == 1 then
			placed = jawTurn * placed
		elseif piece.Kind == 2 then
			placed = tailTurn * placed
		end
		frames[index] = frame * placed
		if resize then
			local partSize = piece.Size * written
			piece.Part.Size = partSize
			if piece.Kind == 2 and copy.TrailTop and copy.TrailBottom then
				local back, half = partSize.X * Tune.TRAIL_BACK, partSize.Y * Tune.TRAIL_HALF
				copy.TrailTop.Position = Vector3.new(back, half, 0)
				copy.TrailBottom.Position = Vector3.new(back, -half, 0)
			end
		end
	end
	Workspace:BulkMoveTo(copy.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ================================================================ The floor

local function flash(at: Vector3, strength: number)
	local made, holderAttachment = light, lightHolder
	if not made or not holderAttachment then
		holderAttachment = Instance.new("Attachment")
		holderAttachment.Name = "SharkLight"
		holderAttachment.Parent = Workspace.Terrain
		made = Instance.new("PointLight")
		made.Shadows = false
		made.Color = LIGHT_COLOR
		made.Parent = holderAttachment
		light, lightHolder = made, holderAttachment
	end
	holderAttachment.WorldPosition = at + UP * Tune.LIGHT_UP
	made.Range = Tune.LIGHT_RANGE * strength
	made.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	made.Enabled = true
	lightFrom, lightPeak = clock, Tune.LIGHT_BRIGHTNESS * strength
end

-- Bricks of the floor (in `color`) thrown out of `at`: `count` of them, up and out.
local function throwBricks(at: Vector3, color: Color3, count: number, out: NumberRange, lift: NumberRange)
	local thrown = partsOf("Debris", debris)
	if #thrown == 0 then return end
	bricks.FloorParams = getCastParams()
	for _ = 1, thrownPieces.Allowed(bricks, count, cameraDistance(at)) do
		local angle = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		thrownPieces.Throw(
			bricks,
			thrown[random:NextInteger(1, #thrown)],
			color,
			at + way * random:NextNumber(0, 1.5) + UP * 0.6,
			way * random:NextNumber(out.Min, out.Max) + UP * random:NextNumber(lift.Min, lift.Max),
			at.Y
		)
	end
end

-- A crater of the floor's chunks round `at`, `radius` round, standing `hold`.
local function crater(at: Vector3, color: Color3, radius: number, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 or cameraDistance(at) > Tune.SLAB_RANGE then return end
	slabs.Params = getCastParams()
	brokenFloor.Crater(slabs, chunks, at, color, radius, hold)
end

-- ================================================================ Bodies

-- Where a tossed body is drawn `now`: up off the floor and out of the bite onto where it is shoved, tipped back off it.
local function tossFrame(toss: TToss, now: number): CFrame?
	local share = (now - toss.At) / SharkTune.TOSS_SECONDS
	if share >= 1 then return nil end
	share = math.max(share, 0)
	local from = toss.From.Position
	local flat = from:Lerp(toss.To, easeOut(share))
	local height = SharkTune.TOSS_HEIGHT * 4 * share * (1 - share)
	local tilt = math.sin(math.pi * share) * Tune.TOSS_TILT
	local axis = toss.Away:Cross(UP)
	local turn = if axis.Magnitude > 1e-3 then CFrame.fromAxisAngle(axis.Unit, -tilt) else CFrame.identity
	return CFrame.new(flat + UP * height) * turn * toss.From.Rotation
end

-- The bodies the bite leaves standing, tossed up and out of it.
local function toss(shark: TShark, now: number)
	local bodies = sharkFx.Bodies
	if not bodies then return end
	local at = shark.Run.Bite
	local count = bodies.Near(at, shark.Radius + SharkTune.GRACE + Tune.TOSS_PAD, near)
	for index = 1, count do
		local id = near[index]
		local frame = bodies.GetCFrame(id)
		if not frame then continue end
		local shape, isBoss = bodies.Shape(id)
		if isBoss then continue end
		local flat = (frame.Position - at) * FLAT_XZ
		local distance = flat.Magnitude
		if distance > shark.Radius + SharkTune.GRACE + (if shape then shape.z else 1) then continue end
		local away = if distance > 0.3 then flat / distance else shark.Run.Way
		local shove = SharkCore.Shove(shark.Gun, distance, shark.Radius)
		local entry: TToss = { Id = id, From = frame, To = frame.Position + away * shove, At = now, Away = away }
		shark.Tossed[#shark.Tossed + 1] = entry
		bodies.Drive(id, function()
			return tossFrame(entry, clock)
		end)
	end
end

-- The tossed bodies whose hop is over given back (with `now` nil, all of them), a puff where each lands.
local function letGo(shark: TShark, now: number?)
	local bodies = sharkFx.Bodies
	for index = #shark.Tossed, 1, -1 do
		local entry = shark.Tossed[index]
		if now and now - entry.At < SharkTune.TOSS_SECONDS then continue end
		if bodies then bodies.Drive(entry.Id, nil) end
		if now then burst("DustFlat", Tune.DUST_FLAT, entry.To + UP * 0.6, entry.Away) end
		table.remove(shark.Tossed, index)
	end
end

-- ================================================================ Water

-- A crescent sheet of water arching from `at` out along `out` (flat) to `reach` studs, `height` high, `width` wide,
-- over `seconds`; nothing while the place lacks the template or the pool is out.
local function throwSheet(at: Vector3, out: Vector3, reach: number, height: number, width: number, seconds: number)
	local spare = table.remove(spareSheets)
	if not spare then
		if #sheets >= Tune.SHEET_POOL then return end
		local found = template("Sheet")
		if not found or not found:IsA("Beam") then return end
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = Workspace.Terrain, Workspace.Terrain
		local beam = found:Clone()
		beam.Attachment0, beam.Attachment1 = from, to
		beam.Parent = Workspace.Terrain
		spare = {
			Beam = beam,
			From = from,
			To = to,
			Start = 0,
			Seconds = 1,
			At = at,
			Out = out,
			Reach = 1,
			Height = 1,
			Width = 1,
		}
	end
	local sheet = spare :: TSheet
	sheet.Start, sheet.Seconds, sheet.At, sheet.Out = clock, seconds, at, out
	sheet.Reach, sheet.Height, sheet.Width = reach, height, width
	sheets[#sheets + 1] = sheet
end

-- Each sheet a frame on: its far end running out and its arch rising, then falling as it thins to nothing. Both ends
-- turned with their axis up, so the beam's curve arches over the floor.
local function stepSheets(now: number)
	for index = #sheets, 1, -1 do
		local sheet = sheets[index]
		local share = (now - sheet.Start) / sheet.Seconds
		local beam = sheet.Beam
		if share >= 1 then
			beam.Enabled = false
			sheets[index] = sheets[#sheets]
			sheets[#sheets] = nil
			spareSheets[#spareSheets + 1] = sheet
			continue
		end
		local out = easeOut(share)
		local rise = math.sin(math.min(share * 1.3, 1) * math.pi)
		local inner = sheet.At + sheet.Out * (sheet.Reach * 0.15 * out)
		local far = sheet.At + sheet.Out * (sheet.Reach * out) + UP * (sheet.Height * 0.1)
		local up = CFrame.fromMatrix(Vector3.zero, UP, sheet.Out:Cross(UP))
		sheet.From.WorldCFrame = up + inner
		sheet.To.WorldCFrame = up + far
		local arch = sheet.Height * (0.4 + 0.6 * out) * math.max(rise, 0.15)
		beam.CurveSize0 = arch
		beam.CurveSize1 = arch * 0.35
		local width = sheet.Width * (1 - share) + 0.05
		beam.Width0 = width * 0.6
		beam.Width1 = width
		if not beam.Enabled then beam.Enabled = true end
	end
end

-- ================================================================ The beats

local function launch(shark: TShark)
	shark.HasLaunched = true
	local muzzle = shark.Muzzle()
	local at = if muzzle then muzzle.WorldPosition else shark.Start
	local way = shark.StartWay
	local isClose = shark.NearScale < 1
	burst(
		"Launch",
		Tune.LAUNCH,
		at,
		way,
		if isClose then Tune.CLOSE_SCALE elseif shark.IsGiant then Tune.GIANT_BURST else 1
	)
	local copy = takeCopy(shark.Gun, shark.IsGiant)
	shark.Copy = copy
	shark.Bulk = copy.Length * shark.Size / DRAWN_LENGTH
	-- Lying exactly on the launcher's own shark as it was last drawn: its body piece on that body, at its size.
	local lyingFrame, lyingSize = shark.LyingFrame, shark.LyingSize
	local body: TPiece? = nil
	for _, piece in copy.Pieces do
		if piece.Kind == 0 and (not body or piece.Size.Magnitude > (body :: TPiece).Size.Magnitude) then
			body = piece
		end
	end
	if lyingFrame and lyingSize and body then
		local scale = lyingSize.X / math.max(body.Size.X, 1e-3)
		local offset = CFrame.new(body.Offset.Position * scale) * body.Offset.Rotation
		shark.StartFrame = lyingFrame * offset:Inverse()
		shark.StartSize = scale
	else
		-- From the muzzle, its nose there, level along the aim, at the launcher's size.
		local nose = shark.StartWay
		shark.StartFrame = frameOf(shark.Start - nose * (copy.Nose * shark.NearScale), nose, UP)
		shark.StartSize = shark.NearScale
	end
	shark.Grown = shark.StartSize
	-- A crescent of the channel's water thrown off as it leaves, curling out to its side.
	if not isClose then
		local side = way:Cross(UP)
		side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
		local scale = Tune.LAUNCH_SHEET * shark.Bulk
		throwSheet(
			at - UP * 0.5,
			(side + way).Unit,
			Tune.LAUNCH_SHEET_REACH * scale,
			Tune.SHEET_HEIGHT * scale,
			Tune.SHEET_WIDTH * scale,
			Tune.LAUNCH_SHEET_SECONDS
		)
	end
	local rate = if shark.IsGiant then Tune.GIANT_RATE else 1
	shark.Drip = takeRated("Drip", spareDrips, Tune.DRIP_RATE * rate)
	shark.Wake = takeRated("Wake", spareWakes, Tune.WAKE_RATE * rate)
	shark.Aura = takeRated("Aura", spareAuras, 0)
	local launched = sharkFx.OnLaunch
	if launched then
		launched(shark, at, function(): Vector3?
			if shark.HasDived or not shark.Copy then return nil end
			return shark.Middle
		end)
	end
end

-- Every body its nose has passed since `from` (studs along its flight) up to `to` and not yet bitten: a chomp of its
-- jaws, a bite through the body's chest, and what it kills thrown off its line.
local function passAlong(shark: TShark, from: number, to: number, now: number)
	local bodies = sharkFx.Bodies
	if not bodies then return end
	local run = shark.Run
	local a = SharkCore.At(run, from)
	local b = SharkCore.At(run, to)
	local radius = SharkCore.PassRadius(shark.Gun, shark.IsGiant, to)
	local count = bodies.Near((a + b) / 2, ((b - a) * FLAT_XZ).Magnitude / 2 + radius + Tune.PASS_PAD, near)
	for index = 1, count do
		local id = near[index]
		if shark.Passed[id] then continue end
		local frame = bodies.GetCFrame(id)
		if not frame then continue end
		local shape = bodies.Shape(id)
		local bodyRadius = if shape then shape.z else 1
		local height = if shape then shape.y else 5
		if not SharkCore.Passes(a, b, radius, frame.Position, bodyRadius, height) then continue end
		shark.Passed[id] = true
		local chest = frame.Position + UP * (if shape then shape.x else 2.5)
		if shark.Passes < Tune.PASSES then
			shark.Passes += 1
			shark.PassAt = now
			burst("Slash", Tune.PASS, chest, shark.Nose, if shark.IsGiant then Tune.GIANT_PASS_BURST else 1)
			local mouth = shark.Mouth
			if mouth then burst("Chomp", Tune.PASS_CHOMP, mouth, shark.Nose, shark.Bulk * 0.6) end
			local passed = sharkFx.OnPass
			if passed then passed(shark, chest, SharkCore.Power(to)) end
		end
		blasts.Add(Vector3.new(b.X, frame.Position.Y + 1, b.Z), Tune.PASS_THROW * shark.Bulk, nil, Tune.PASS_LIFT)
	end
end

-- The dive into the ground, as big as it has built up: the floor breaking open round the hole, its beats sized to the
-- bite's reach, the crown of water fingers and the sheets, what it hits tossed or thrown or swallowed. A point-blank
-- shark is a small splash, a full-grown one the biggest in the game; the ring stays at the dealt reach.
local function dive(shark: TShark, now: number)
	shark.HasDived = true
	local floor, color = shark.BiteFloor, shark.BiteColor
	local radius = shark.Radius
	local build = shark.FinalGrowth
	local boost = built(Tune.BURST_LOW, build)
	local more = built(Tune.COUNT_LOW, build)
	local size = radius / Tune.BITE_DRAWN
	local bulk = shark.Bulk
	local way = shark.DiveWay * FLAT_XZ
	way = if way.Magnitude > 1e-3 then way.Unit else shark.Run.Way
	-- Into a wall, the water bursts off the wall's face where its nose went in, as well as off the floor at its foot.
	local wallAt, wallNormal = shark.Run.WallAt, shark.Run.WallNormal
	local function erupt(layers)
		burst("Erupt", layers, floor, UP, size * boost, more)
		if wallAt and wallNormal then burst("Erupt", layers, wallAt, wallNormal, size * boost, more) end
	end
	for _, stage in Tune.DIVE_STAGES do
		if stage.At == 0 then
			erupt(stage.Layers)
		else
			later(stage.At, function()
				erupt(stage.Layers)
			end)
		end
	end
	local mouth = shark.Mouth
	if mouth then burst("Chomp", Tune.CHOMP, mouth, UP, bulk, more) end
	if cameraDistance(floor) <= Tune.LIGHT_REACH then
		flash(floor, built(Tune.LIGHT_LOW, build) * (if shark.IsGiant then Tune.GIANT_BURST else 1))
	end
	-- The floor breaking open round where it goes in, then the shockwave's crater.
	crater(floor, color, Tune.HOLE * bulk, Tune.HOLE_HOLD)
	-- The crown: fingers of water round the hole, leaning out, more of them the more it has built up.
	local jets = math.round(Tune.JETS_LOW + (Tune.JETS - Tune.JETS_LOW) * build)
	for index = 1, jets do
		local angle = (index + random:NextNumber(-0.3, 0.3)) / jets * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local up = (UP * math.cos(Tune.JET_LEAN) + out * math.sin(Tune.JET_LEAN)).Unit
		burst("Jet", Tune.JET, floor + out * (Tune.JET_OUT * bulk) + UP * 0.3, up, bulk)
	end
	-- The sheets: crescents arching off it, ahead and either side of where it goes.
	local side = way:Cross(UP)
	local sheetCount = math.round(Tune.SHEETS_LOW + (Tune.SHEETS - Tune.SHEETS_LOW) * build)
	for index = 1, sheetCount do
		local pick = index - (sheetCount + 1) / 2
		local out = (way * (1 - math.abs(pick) * 0.6) + side * pick).Unit
		throwSheet(
			floor + UP * 0.2,
			out,
			radius * Tune.SHEET_REACH * random:NextNumber(0.85, 1.1),
			Tune.SHEET_HEIGHT * bulk * random:NextNumber(0.8, 1.2),
			Tune.SHEET_WIDTH * bulk,
			Tune.SHEET_SECONDS
		)
	end
	later(Tune.RING_AT, function()
		burst("Ring", Tune.RING, floor + UP * Tune.FLOOR_HEIGHT, UP, size)
	end)
	later(Tune.RIPPLE_AT, function()
		burst("Ripple", Tune.RIPPLE, floor + UP * Tune.FLOOR_HEIGHT, UP, size)
	end)
	later(Tune.FLOOR_AT, function()
		crater(floor, color, radius * Tune.CRATER * boost, Tune.CRATER_HOLD)
		local thrown = (if shark.IsGiant then Tune.GIANT_BRICKS else 1) * more
		throwBricks(
			floor,
			color,
			math.round(rollCount(Tune.BRICKS_THROWN) * thrown),
			Tune.BRICK_OUT,
			NumberRange.new(Tune.BRICK_LIFT.Min * math.sqrt(thrown), Tune.BRICK_LIFT.Max * math.sqrt(thrown))
		)
	end)
	later(Tune.DUST_AT, function()
		for index = 1, Tune.DUST_PUFFS do
			local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
			burst(
				"DustFlat",
				Tune.DUST_FLAT,
				floor + UP * 0.9,
				Vector3.new(math.cos(angle), 0.05, math.sin(angle)),
				math.max(size, 1)
			)
		end
	end)
	later(Tune.CRUMBS_AT, function()
		local half = radius * 0.7071
		for edge = 0, 3 do
			for step = -1, 1 do
				local along = step * half * 0.62 + random:NextNumber(-0.6, 0.6)
				local offset = if edge == 0
					then Vector3.new(along, 0, half)
					elseif edge == 1 then Vector3.new(along, 0, -half)
					elseif edge == 2 then Vector3.new(half, 0, along)
					else Vector3.new(-half, 0, along)
				burst("RingCrumbs", Tune.RING_CRUMBS, floor + offset + UP * 0.3, UP)
			end
		end
	end)

	-- What it kills: the giant swallows it into the hole, a shark throws it high.
	if shark.IsGiant then
		local swallowUntil = now + SharkTune.SINK + Tune.SWALLOW
		swallows.Open(shark, function(): Vector3?
			if clock > swallowUntil then return nil end
			return floor + UP * 1
		end, radius + SharkTune.GRACE)
		later(SharkTune.SINK + Tune.SWALLOW, function()
			swallows.Close(shark)
		end)
	else
		blasts.Add(floor + UP * 1.5, radius * 1.1, nil, Tune.LIFT * boost)
	end
	toss(shark, now)
	-- Nothing streams off it any more: its water stops where it went in.
	giveRated(shark.Drip, spareDrips)
	giveRated(shark.Wake, spareWakes)
	giveRated(shark.Aura, spareAuras)
	shark.Drip, shark.Wake, shark.Aura = nil, nil, nil
	local copy = shark.Copy
	local trail = if copy then copy.Trail else nil
	if trail then trail.Enabled = false end
	local dived = sharkFx.OnDive
	if dived then dived(shark, floor, radius, SharkCore.Power(shark.Run.Length)) end
end

-- ================================================================ A shark's frame

-- In flight, `t` seconds after the press: its nose on the curve (the curve's heading turned no faster than TURN_RATE),
-- drawn at the size it has grown to, eased in from exactly where and how big it lay in the launcher over its first
-- BLEND studs; its tail beating and its jaw working harder as it grows, the jaw snapping shut on each body it bites and
-- slammed shut as it dives in.
local function stepFlight(shark: TShark, copy: TCopy, t: number, now: number)
	local run = shark.Run
	local dt = math.max(now - shark.StepAt, 0)
	local flown = shark.Flown
	local growth = SharkCore.Growth(flown)
	shark.Growth = growth
	local curveSize = SharkCore.SizeAt(shark.IsGiant, flown)
	local noseAt, wanted = SharkCore.At(run, flown)
	local heading = shark.Heading
	local turn = math.acos(math.clamp(heading:Dot(wanted), -1, 1))
	local allowed = Tune.TURN_RATE * dt
	heading = if turn > allowed and turn > 1e-4 then heading:Lerp(wanted, allowed / turn) else wanted
	heading = if heading.Magnitude > 1e-3 then heading.Unit else run.Way
	shark.Heading = heading
	local roll = math.sin(now * Tune.ROLL_RATE + shark.Seed) * Tune.ROLL
	local dorsal = dorsalOf(heading, -run.Way)
	dorsal = (dorsal * math.cos(roll) + heading:Cross(dorsal) * math.sin(roll)).Unit
	local onCurve = frameOf(noseAt - heading * (copy.Nose * curveSize), heading, dorsal)
	local blend = ease(flown / Tune.BLEND)
	local frame = shark.StartFrame:Lerp(onCurve, blend)
	local grown = shark.StartSize + (curveSize - shark.StartSize) * blend
	shark.Grown = grown

	shark.TailPhase += dt * Tune.TAIL_RATE * (1 + Tune.BUILD_BEAT * growth)
	shark.JawPhase += dt * Tune.JAW_RATE * (1 + Tune.BUILD_BEAT * growth)
	local tail = math.sin(shark.TailPhase + shark.Seed) * Tune.TAIL_WAG * (1 + Tune.BUILD_WAG * growth)
	local jaw = Tune.JAW_OPEN * (1 - Tune.JAW_WORK * growth * (0.5 + 0.5 * math.sin(shark.JawPhase)))
	local since = now - shark.PassAt
	if since < Tune.PASS_SNAP then
		jaw *= 1 - since / Tune.PASS_SNAP
	elseif since < Tune.PASS_SNAP + Tune.PASS_OPEN then
		jaw *= ease((since - Tune.PASS_SNAP) / Tune.PASS_OPEN)
	end
	jaw *= math.clamp((run.BiteAt - t) / Tune.JAW_CLOSE, 0, 1)
	pose(copy, frame, grown, jaw, tail)

	local nose = -frame.XVector
	shark.Middle, shark.Nose = frame.Position, nose
	shark.Mouth = frame.Position + nose * (copy.Nose * grown * Tune.MOUTH_AT)
end

-- Under the ground: on along the way it dived in at its last speed, its tail flicking as it goes; a piece wholly under
-- the floor's top is hidden, so nothing is left showing under a thin floor once it is through. Stopped by a wall, it
-- goes on from where its flight ended into the wall's face the same way, a piece wholly behind the face hidden: put
-- on the floor under the wall, its nose jumped down in one frame (the lobby theatre's finale, 2026-12-08).
local function stepUnder(shark: TShark, copy: TCopy, t: number)
	local run = shark.Run
	local under = math.max(t - run.BiteAt, 0)
	local heading = shark.DiveWay
	local grown = shark.Grown
	local wallAt, wallNormal = run.WallAt, run.WallNormal
	local from = if wallAt then run.Points[#run.Points] else run.Bite
	local noseAt = from + heading * (shark.SinkSpeed * under)
	local tail = math.sin(under * Tune.FLICK_RATE + shark.Seed) * Tune.TAIL_FLICK * math.min(under / 0.1, 1)
	local middle = noseAt - heading * (copy.Nose * grown)
	pose(copy, frameOf(middle, heading, dorsalOf(heading, -run.Way)), grown, 0, tail)
	shark.Middle, shark.Nose = middle, heading

	local top = run.Bite.Y
	for index, piece in copy.Pieces do
		local part = piece.Part
		if copy.Hidden[part] then continue end
		local frame = copy.Frames[index]
		local half = halfExtent(frame, piece.Size * grown)
		local isGone = if wallAt and wallNormal
			then (frame.Position - wallAt):Dot(wallNormal) + half:Dot(wallNormal:Abs()) < 0
			else frame.Position.Y + half.Y < top
		if isGone then
			copy.Hidden[part] = true
			part.Transparency = 1
		end
	end
end

-- The water riding it in flight: the drip at its middle, the build-up's glow round it, the wake off its tail; their
-- rates growing with it by steps of its growth (written only when the step changes), none while it is still within
-- CAMERA_CLEAR (plus half its length) of the camera (first person: its water filled the view); the ribbon once it is
-- clear of the launcher.
local function stepWater(shark: TShark, copy: TCopy)
	local drip, wake, aura = shark.Drip, shark.Wake, shark.Aura
	if drip then drip.Attachment.WorldCFrame = CFrame.new(shark.Middle) end
	if aura then aura.Attachment.WorldCFrame = CFrame.new(shark.Middle) end
	if wake then
		local tailAt = shark.Middle - shark.Nose * (copy.Length * shark.Grown * Tune.WAKE_AT)
		wake.Attachment.WorldCFrame = kitLayers.Aimed(tailAt, -shark.Nose)
	end
	local step = math.floor(shark.Growth * Tune.RATE_STEPS + 0.5)
	local clear = Tune.CAMERA_CLEAR + copy.Length * shark.Grown * 0.5
	if cameraDistance(shark.Middle) < clear then step = -1 end
	if step ~= shark.RateStep then
		shark.RateStep = step
		local build = math.max(step, 0) / Tune.RATE_STEPS
		local on = if step < 0 then 0 else 1
		local giant = if shark.IsGiant then Tune.GIANT_RATE else 1
		local streaming = built(Tune.BUILD_LOW, build) * 2 * giant * on
		setRate(drip, Tune.DRIP_RATE * streaming)
		setRate(wake, Tune.WAKE_RATE * streaming)
		setRate(aura, Tune.AURA_RATE * giant * build * on)
	end
	local trail = copy.Trail
	if trail and not trail.Enabled and shark.Flown > Tune.BLEND * 0.5 and step >= 0 then
		-- A reused ribbon would draw a streak from where the last shark ended.
		trail:Clear()
		trail.Enabled = true
	end
end

local function stepShark(shark: TShark, now: number): boolean
	local t = now - shark.StartAt
	local run = shark.Run
	-- The launcher's shark as it rides the ram out until it is gone (hidden, it stays where it was last put).
	local lying = shark.Lying
	if lying and not shark.HasLaunched and lying.Transparency < 1 then
		shark.LyingFrame, shark.LyingSize = lying.CFrame, lying.Size
	end
	if t < SharkTune.RELEASE then return true end
	if not shark.HasLaunched then launch(shark) end
	local copy = shark.Copy

	if not shark.HasDived then
		local flown = SharkCore.Flown(run, math.min(t, run.BiteAt), shark.Gun)
		if flown > shark.Flown then
			passAlong(shark, shark.Flown, flown, now)
			shark.Flown = flown
		end
		-- Dived in even if a long frame took it past its end: its beats and bites always land.
		if t >= run.BiteAt then
			if copy then stepFlight(shark, copy, run.BiteAt - 1e-3, now) end
			shark.DiveWay = shark.Heading
			shark.SinkSpeed = SharkCore.Speed(shark.Gun, shark.IsGiant) * SharkTune.END_SPEED
			shark.Bulk = (if copy then copy.Length else DRAWN_LENGTH) * shark.Grown / DRAWN_LENGTH
			dive(shark, now)
		end
	end
	if t >= run.EndAt and #shark.Tossed == 0 then return false end
	if #shark.Tossed > 0 then letGo(shark, now) end

	if copy and t < run.EndAt then
		if shark.HasDived then
			stepUnder(shark, copy, t)
		else
			stepFlight(shark, copy, t, now)
			stepWater(shark, copy)
		end
	elseif copy then
		giveCopy(copy)
		shark.Copy = nil
	end
	shark.StepAt = now
	return true
end

-- Everything a shark drew, gone.
local function finish(shark: TShark)
	local finished = sharkFx.OnFinish
	if finished then finished(shark) end
	letGo(shark, nil)
	giveRated(shark.Drip, spareDrips)
	giveRated(shark.Wake, spareWakes)
	giveRated(shark.Aura, spareAuras)
	shark.Drip, shark.Wake, shark.Aura = nil, nil, nil
	giveCopy(shark.Copy)
	shark.Copy = nil
end

-- ================================================================ Public

export type TShot = {
	-- Who fired it and the tool it left, the launcher as they hold it.
	Holder: Model,
	Tool: Tool?,
	Gun: TData.TGun,
	IsOwn: boolean,
	-- The muzzle it is drawn leaving, each frame (first person's copy's while that is drawn).
	Muzzle: () -> Attachment?,
	-- The muzzle's shark is this many times the held gun's (first person's copy is smaller).
	NearScale: number,
	-- The shark lying in the launcher as it is drawn (third person: the held tool's; first person: its copy's), which
	-- the flying copy leaves exactly on; nil for none.
	Lying: (() -> BasePart?)?,
	-- The head it left from, where it was aimed, and its shot count (the giant's every GiantEvery-th).
	Origin: Vector3,
	Aim: Vector3,
	Count: number,
}

export type THandle = TShark

-- A shark fired now, its flight traced on this client's arena as the server traces it. Returns its handle.
function sharkFx.Fire(shot: TShot): THandle
	local gun = shot.Gun
	local run = SharkCore.Run(gun, shot.Origin, shot.Aim, shot.Count, cast)
	-- Level along the aim: a gun's Muzzle attachment is placed by the model and not turned along its barrel (the
	-- launcher's pointed 43 degrees down in a playtest, and every shark left nose down).
	local muzzle = shot.Muzzle()
	local startWay = run.Way
	local start = if muzzle then muzzle.WorldPosition else run.Points[1]
	-- The shark lying in the launcher, which it leaves exactly on (else from the muzzle, level along the aim).
	local lying = if shot.Lying then shot.Lying() elseif shot.Tool then sharkAction.Shark(shot.Tool) else nil
	local _, biteColor = floorUnder(run.Bite)
	local radius = SharkCore.Bite(gun, run.IsGiant, run.Length)
	local shark: TShark = {
		Holder = shot.Holder,
		Gun = gun,
		IsOwn = shot.IsOwn,
		IsGiant = run.IsGiant,
		Muzzle = shot.Muzzle,
		NearScale = shot.NearScale,
		Run = run,
		StartAt = clock,
		StepAt = clock,
		Size = SharkCore.Size(run.IsGiant),
		Bulk = 1,
		Radius = radius,
		Start = start,
		StartWay = startWay,
		BiteFloor = run.Bite,
		BiteColor = biteColor,
		HasLaunched = false,
		HasDived = false,
		Flown = 0,
		Passed = {},
		Passes = 0,
		PassAt = -math.huge,
		Tossed = {},
		Seed = random:NextNumber(0, 2 * math.pi),
		Lying = lying,
		LyingFrame = if lying then lying.CFrame else nil,
		LyingSize = if lying then lying.Size else nil,
		StartFrame = CFrame.identity,
		StartSize = shot.NearScale,
		Growth = 0,
		Grown = shot.NearScale,
		FinalGrowth = SharkCore.Growth(run.Length),
		TailPhase = 0,
		JawPhase = 0,
		RateStep = -1,
		Heading = startWay,
		Middle = start,
		Nose = startWay,
		Mouth = nil,
		DiveWay = startWay,
		SinkSpeed = 0,
		Copy = nil,
		Drip = nil,
		Wake = nil,
		Aura = nil,
	}
	sharks[#sharks + 1] = shark
	return shark
end

-- The launcher's next shark coming up out of its water at `at` (sharkAction.OnRise): a splash in the channel, small in
-- first person.
function sharkFx.Rise(at: Vector3, isClose: boolean)
	burst("Launch", Tune.RISE, at, UP, if isClose then Tune.CLOSE_SCALE else 0.5)
end

-- Every shark of `holder` gone at once (its character is removed), its bodies given back.
function sharkFx.Drop(holder: Model)
	for index = #sharks, 1, -1 do
		local shark = sharks[index]
		if shark.Holder ~= holder then continue end
		finish(shark)
		sharks[index] = sharks[#sharks]
		sharks[#sharks] = nil
	end
end

-- How many sharks are out (for the films' counts).
function sharkFx.Count(): number
	return #sharks
end

-- A frame: the module's clock run on at `timeScale` (the match's; nil is real time), which the broken floor and the
-- bricks also run at.
function sharkFx.Step(timeScale: number?)
	local real = os.clock()
	clock += (real - lastReal) * (timeScale or 1)
	lastReal = real
	local now = clock
	cameraAt = Workspace.CurrentCamera.CFrame.Position
	if #laters > 0 then fxLater.Step(laters, now) end
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	if #sheets > 0 then stepSheets(now) end
	local made = light
	if made and made.Enabled then
		local left = 1 - (now - lightFrom) / Tune.LIGHT_SECONDS
		if left <= 0 then
			made.Enabled = false
		else
			made.Brightness = lightPeak * left * left
		end
	end
	for index = #sharks, 1, -1 do
		local shark = sharks[index]
		if stepShark(shark, now) then continue end
		finish(shark)
		sharks[index] = sharks[#sharks]
		sharks[#sharks] = nil
	end
	kitLayers.EndFrame(kit)
end

return sharkFx
