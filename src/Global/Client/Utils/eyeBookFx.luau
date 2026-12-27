-- The Eye Book's shots as they are seen, in the house look (VFX.md 30), crimson out of black like the book's own eye
-- (PlanWeapons.md: one button, no hold). Every shot is a small eye: a little black stud brick with crimson edges that
-- rises out of the pages through a seal stamped on them and swerves down onto its mark, gathers what is round it for
-- a moment and bursts. Shot by shot the big one fills over the book, growing and drinking in rays and the runes
-- lifting off the pages, a seal stamped under it at each shot; full, the next shot throws it on an arc that
-- slows into place, where it opens as a hole (a halo, a disc of pixels orbiting it, rays and pixels sucked in, square
-- rings closing on it and across the floor, the floor's own bricks torn up and drawn in), pulls the crowd for its
-- seconds, collapses and shatters into black bricks. At rest (shut, or on the lobby's back) the book glows and sheds
-- light of its own (Idle).
-- One word starts each shot (Shot, Release): every beat after it is on Tune's clock, which the server keeps to.
-- The look is on templates at ReplicatedStorage.Effects.EyeBookFx, a place instance, not Rojo, made by
-- Assets/effects/eyebook (its README.md). No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local motorParts = require(script.Parent.motorParts)
local thrownPieces = require(script.Parent.thrownPieces)
local burstLayers = require(script.Parent.burstLayers)
local kitLayers = require(script.Parent.kitLayers)
local EyeBookCore = require(ReplicatedStorage.GlobalShared.Core.EyeBookCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local eyeBookFx = {}

type TLayers = burstLayers.TLayers
type TMover = motorParts.TMover

local emit = burstLayers.Emit
local roll = burstLayers.Roll
local between = burstLayers.Between

local KIT = "EyeBookFx"
-- The shots' sounds (Assets/sounds/Review/EyeBook): the eye's burst pooled like a blow, the hole's where it hangs.
local SOUND_GROUP = "Guns.EyeBook"
local Core = EyeBookCore.Tune

local Tune = table.freeze({
	-- A small eye (its flight, gather and burst are EyeBookCore's, which the server deals on): rising this far out of
	-- the pages and swerving this far to one side (each shot the other), this big.
	EYE_RISE = 2.4,
	EYE_SWERVE = 2.2,
	EYE_SIZE = 0.75,
	GATHER_SECONDS = Core.GATHER_SECONDS,
	EYES = 12,
	-- The big one filling over the book: it grows from the first size to the second as it fills, turning faster,
	-- rays drawn in from this far round it, one every this often (empty, then full).
	CHARGE_SIZE_MIN = 0.35,
	CHARGE_SIZE = 1.15,
	CHARGE_SPIN = NumberRange.new(1.5, 7),
	CHARGE_RAY_FROM = NumberRange.new(2.5, 5.5),
	CHARGE_RAY_SECONDS = NumberRange.new(0.035, 0.12),
	-- Runes streaming off the pages into it, a second (empty, then full), and how far under it its seal lies.
	FEED_RATE = NumberRange.new(4, 22),
	SEAL_UNDER = 0.35,
	-- The longest a seal stamped on the pages lives (PageSeal's and BookWake's in make_eyebook_effects_rbxmx.py): its
	-- copy follows the book that long after a stamp.
	PAGE_SEAL_SECONDS = 0.4,
	-- Its colour (and the book's glow) going from this, empty (the cover's blue), to the hole's crimson, full: size and count alone did
	-- not say how charged it was.
	CHARGE_EMPTY_COLOR = Color3.fromRGB(70, 100, 255),
	-- Its light on the hands and the book, growing with it (range and brightness, empty to full); swallowed by the
	-- shut book it keeps this share of its brightness.
	CHARGE_LIGHT_RANGE = NumberRange.new(12, 18),
	CHARGE_LIGHT_BRIGHTNESS = NumberRange.new(0.05, 0.25),
	CHARGE_LIGHT_SHUT = 0.6,
	-- The hole (its beats and reach are EyeBookCore's): how big the cube is, and how long its tail outlasts the burst.
	-- The templates are drawn to PULL_RADIUS and BURST_RADIUS (make_eyebook_effects_rbxmx.py) and grown down for a
	-- small eye.
	PULL_RADIUS = Core.PULL_RADIUS,
	BURST_RADIUS = Core.HOLE_BURST_RADIUS,
	PULL_SECONDS = Core.PULL_SECONDS,
	CUBE_SIZE = 3.8,
	HOLE_HEIGHT = Core.HOLE_HEIGHT,
	OPEN_SECONDS = Core.OPEN_SECONDS,
	COLLAPSE_SECONDS = Core.COLLAPSE_SECONDS,
	TAIL_SECONDS = 0.3,
	-- The throw (its speed and seconds EyeBookCore's, HoleFlight): rising this share of the way over the straight line (and this
	-- much more), most of the way covered early so it slows into place.
	ARC = 0.16,
	ARC_LIFT = 1.2,
	SHOTS = 6,
	PARTS = 320,
	PIECES = 80,
	-- The floor under the hole is looked for from this far over it to this far under.
	FLOOR_LOOK_UP = 6,
	FLOOR_SEARCH = 40,
	-- Its light on the world: pulsing while it pulls, a flash as it bursts, only this near the camera.
	LIGHT_COLOR = Color3.fromRGB(255, 50, 80),
	LIGHT_RANGE = 24,
	LIGHT_BRIGHTNESS = 0.3,
	LIGHT_BURST_RANGE = 34,
	LIGHT_BURST_BRIGHTNESS = 0.44,
	LIGHT_REACH = 160,
	-- Voices a take for the eye's burst: a stream of six a second, a few ringing at once.
	BURST_VOICES = 4,
	-- Past this from the camera nothing is thrown off the floor; the hole itself is always drawn.
	RANGE = 260,
	-- The hole's burst in beats (VFX.md 68): a first frame of long bars, light and deep; paint pixels with a deep
	-- third among them; flecks that hang on its edge; a body of big slow pixels; the void's smoke a moment after.
	BURST_BARS = NumberRange.new(5, 6),
	BURST_DARK_BARS = NumberRange.new(5, 6),
	BURST_PIXELS = NumberRange.new(26, 32),
	BURST_SHADE = NumberRange.new(12, 14),
	BURST_MOLTEN = NumberRange.new(7, 9),
	BURST_FLECKS = NumberRange.new(20, 26),
	BURST_PUFFS = NumberRange.new(10, 13),
	BLAST_DUST = NumberRange.new(14, 18),
	-- The book at rest (shut in hand, or on the lobby's back): drawn only this near the camera (times the graphics
	-- scale). Its eye glows IDLE_GLOW more (EmissiveStrength), breathing IDLE_BREATH of it IDLE_BREATH_RATE times a
	-- second, and every IDLE_PULSE seconds beats: flaring by IDLE_PULSE_GLOW, fading over IDLE_PULSE_FADE, as its seal
	-- and the seal's echo go out across the cover. Its light (range, brightness, and the beat's flare on it) is in the
	-- charge's colour.
	IDLE_REACH = 110,
	IDLE_GLOW = 0.9,
	IDLE_BREATH = 0.35,
	IDLE_BREATH_RATE = 0.45,
	IDLE_PULSE = NumberRange.new(2.4, 3.4),
	IDLE_PULSE_GLOW = 3,
	IDLE_PULSE_FADE = 0.35,
	IDLE_PULSE_SPARKS = NumberRange.new(5, 8),
	IDLE_LIGHT_RANGE = 12,
	IDLE_LIGHT_BRIGHTNESS = 0.125,
	IDLE_LIGHT_PULSE = 1.4,
	-- Two lights circle it a little over its cover, round once in WISP_SECONDS, out this far along the book and
	-- along its spine (the second a little wider, so the two never mirror), rising and dipping WISP_TILT a stud out
	-- from the middle. Their trails are fitted to this round and reach (make_eyebook_effects_rbxmx.py's WISP_*):
	-- change either and fit them again.
	WISP_SECONDS = 2.4,
	WISP_REACH = Vector2.new(1.3, 1.55),
	WISP_WIDER = 1.12,
	WISP_LIFT = 0.25,
	WISP_TILT = 0.16,
	-- And bobbing this far, twice a round.
	WISP_BOB = 0.08,
	-- The cover's motes and runes are locked to it, so their lift is in its frame: turned to the world's up again
	-- once the book has turned past this (the cosine of a degree).
	AURA_LIFT_TURN = 0.99985,
})

-- The cube's own numbers.
local CUBE = table.freeze({
	GROW = 0.5,
	EDGE = 0.16,
	-- Tumble: radians a second as it opens and at the pull's end, and as it collapses.
	SPIN = 1.4,
	SPIN_FED = 4.5,
	SPIN_COLLAPSE = 16,
	-- A ray is born this often, this far out (times the hole's reach share) and this long, and flies in this fast.
	RAY_SECONDS = 0.03,
	RAY_FROM = NumberRange.new(8, 15),
	RAY_LENGTH = NumberRange.new(2.5, 5),
	RAY_SPEED = 46,
	RAY_WIDTH = 0.22,
	RAYS = 32,
	-- Square rings close on it level through its middle this often.
	RING_SECONDS = 0.2,
	-- The disc orbiting it: pixels this many, from just outside it to this far out (times the reach share), this
	-- tilted; a pixel at the inside goes round this fast (radians a second) and drifts in this fast.
	PIXELS = 22,
	DISC_IN = 2.9,
	DISC_OUT = 9,
	DISC_TILT = math.rad(16),
	SPIN_IN = 8,
	DRIFT = 2.2,
	PIXEL_SIZE = 0.7,
	-- The floor: the Eye's closing rings this often, the Vortex's turning rings this often turned this far each.
	FLOOR_SECONDS = 0.3,
	SWIRL_SECONDS = 0.22,
	SWIRL_TURN = math.rad(17),
	-- A floor brick tears free this often, this far out (times the reach share), sucked in at this many turns a
	-- second, swallowed over its last this many studs.
	TEAR_SECONDS = 0.08,
	TEAR_REACH = NumberRange.new(6, 18),
	TEAR_SPIN = 1.4,
	TEAR_IN = 9,
	TEARS = 20,
	SWALLOW = 2.2,
})

local CRIMSON = Color3.fromRGB(255, 40, 72)
local RED_HOT = Color3.fromRGB(255, 236, 236)
local PINK = Color3.fromRGB(255, 120, 140)
-- One in five of the pieces it tears loose: the void's violet (red bits flying off a floor read as blood).
local VOID = Color3.fromRGB(112, 44, 160)
local UP = Vector3.yAxis

type TCube = {
	Cube: TMover?,
	Edges: { TMover? },
	-- Its edges' and rays' colour (pooled pieces keep the last owner's, so every take is painted).
	Color: Color3,
	Turn: CFrame,
	Axis: Vector3,
	-- The Size its Part was last given: it carries studs, so its Size is written, and only when it changes.
	Size: number,
	Rays: { any },
	NextRay: number,
}

type TCharge = {
	Cube: TCube,
	Movers: { TMover },
	Glow: TLayers?,
	-- The runes off the pages and the seal under it.
	Pages: TLayers?,
	Seal: TLayers?,
	Light: PointLight?,
	-- The share its colour was last painted at.
	TintShare: number,
	At: Vector3,
	-- The open spread (its up their facing), when the book is open.
	PagesAt: CFrame?,
	Share: number,
	-- How much of it shows (0 sucked into the shut book, past 1 as the covers fling open), and whether it was drawn.
	Shown: number,
	IsDrawn: boolean,
	-- The share its seal was last stamped at, and the Feed rate last written.
	StampedShare: number,
	FeedRate: number,
	IsFull: boolean,
}

-- The seals a book's casts stamp on its pages: held copies moved with the book while a seal they stamped lives, their
-- particles locked to them (the templates' LockedToPart), so a seal rides the pages it was stamped on.
type TBookSeals = {
	Shot: TLayers?,
	Wake: TLayers?,
	-- Where Follow last put the pages, and until when (Clock) each copy has a seal to carry.
	Above: Vector3,
	Pages: CFrame,
	ShotUntil: number,
	WakeUntil: number,
}

-- A book at rest: the light and pieces on its cover, how much of it is drawn (0 to 1, in tenths: a Rate is written
-- only when it moves), and its beats.
type TIdle = {
	Layers: TLayers?,
	Wisps: { TLayers },
	Aura: TMover?,
	AuraEmitters: { [string]: ParticleEmitter },
	-- Each lifting emitter's lift (studs a second², the template's Acceleration's length), and the world's up in the
	-- cover's frame it was last turned to.
	AuraLifts: { [string]: number },
	AuraUp: Vector3,
	-- The part it rides when Idle was given one: its layers are copies of its own put on it, its aura a part welded
	-- to it (Aura nil then), all let go of when the rest is.
	Host: BasePart?,
	AuraWeld: Weld?,
	Light: PointLight?,
	Shown: number,
	TintShare: number,
	NextPulseAt: number,
	PulsedAt: number,
	-- Where its wisps start round it, so two books never circle in step.
	Phase: number,
}

export type TShot = {
	From: Vector3,
	Centre: Vector3,
	Floor: Vector3,
	FloorColor: Color3,
	PullRadius: number,
	BurstRadius: number,
	Size: number,
	-- The floor layers' growth (kitLayers.PlaceSized).
	Grow: number,
	-- Module clock times of each beat.
	FiredAt: number,
	LandAt: number,
	PullAt: number,
	CollapseAt: number,
	BurstAt: number,
	EndAt: number,
	Stage: number,
	Cube: TCube,
	Movers: { TMover },
	Held: { TLayers },
	Light: PointLight?,
	State: { [string]: any },
}

export type TEye = {
	Cube: TCube,
	Movers: { TMover },
	Trail: TLayers?,
	From: Vector3,
	To: Vector3,
	Floor: Vector3,
	-- Which way it swerves (level, across the shot).
	Swerve: Vector3,
	-- Where the body it homes on is, until it lands (the server lands it there).
	Follow: (() -> Vector3?)?,
	-- Module clock times of each beat; the server's gather and burst keep to them.
	FiredAt: number,
	LandAt: number,
	BurstAt: number,
	Radius: number,
	BurstRadius: number,
	Stage: number,
	-- This client's own shot: its burst is heard from the camera, the answer to the player's cast at any range.
	IsOwn: boolean,
}

local random = Random.new()
local kit = kitLayers.New({
	Mark = true,
	Close = true,
	Pool = true,
	Wash = true,
	Shock = true,
	Echo = true,
	Ring = true,
	Under = true,
	Scorch = true,
})
local parts = motorParts.NewPool("EyeBookParts", Tune.PARTS)
local pieces = thrownPieces.NewPool("EyeBookPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded

local templates: Instance? = nil
local hasWarned = false
local clock = 0
local shots: { TShot } = {}
local charges: { [any]: TCharge } = {}
local bookSeals: { [any]: TBookSeals } = {}
local eyes: { TEye } = {}
local burstPools: { SoundsCore.TSoundPool }? = nil
local swerveSide = 1
-- Copies of a held template (a trail, a glow) put back when done, by name and growth; each copy's key.
local heldFree: { [string]: { TLayers } } = {}
local heldKey: { [TLayers]: string } = {}
local lights: { PointLight } = {}
-- Each charge layer's emitter's own colours, read once, so a tint is worked out from them and not from the last tint.
local templateColors: { [ParticleEmitter]: ColorSequence } = {}
-- Each rest layer's emitter's own Rate, read before any is written, so a book drawn at a share is worked out from it.
local authoredRates: { [ParticleEmitter]: number } = {}
local idles: { [any]: TIdle } = {}
local partTemplates: { [string]: BasePart } = {}
local debris: { BasePart } = {}
local blackBricks: { BasePart } = {}

local LAYERS = {
	"Debris",
	"CubeParts",
	"PageSeal",
	"EyeCast",
	"EyeTrail",
	"ChargeGlow",
	"ChargeSeal",
	"Charged",
	"Pages",
	"Cast",
	"Trail",
	"Open",
	"Glow",
	"Rings",
	"Floor",
	"Swirl",
	"Tear",
	"Burst",
	"Blast",
}
-- Added after the kit was first pasted into the place: drawn only when there, so a place still holding the older kit
-- draws everything else (VFX.md 44, "Templates added to a kit that is already in the place").
local BOOK_LAYERS = { "BookShut", "BookWake" }
local hasBookLayers = false
-- The book at rest's, added later still.
local IDLE_LAYERS = { "BookAura", "BookIdle", "BookWisp" }
local hasIdleLayers = false

-- ================================================================ Public API

-- The module's own clock, which every shot's beats are on: real seconds at the scale Step is given.
function eyeBookFx.Clock(): number
	return clock
end

eyeBookFx.Tune = Tune

-- The big one's colour filled to `share` (0 to 1): the book's glow takes it too.
function eyeBookFx.ChargeColor(share: number): Color3
	return Tune.CHARGE_EMPTY_COLOR:Lerp(CRIMSON, math.clamp(share, 0, 1))
end

local function children(folder: Instance?, into: { BasePart })
	if not folder then return end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
end

-- Whether the kit is in the place, found whole once.
function eyeBookFx.Ready(): boolean
	if templates then return true end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local found = if effects then effects:FindFirstChild(KIT) else nil
	local isComplete = found ~= nil
	if found then
		for _, name in LAYERS do
			if not found:FindFirstChild(name) then isComplete = false end
		end
	end
	if not found or not isComplete then
		if not hasWarned then
			hasWarned = true
			warn(`[eyeBookFx] no ReplicatedStorage.Effects.{KIT}; the Eye Book draws no effects`)
		end
		return false
	end

	for _, folder in found:GetChildren() do
		if not folder:IsA("Folder") then continue end
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then partTemplates[`{folder.Name}.{child.Name}`] = child end
		end
	end
	children(found:FindFirstChild("Debris"), debris)
	local cubeParts = found:FindFirstChild("CubeParts")
	children(if cubeParts then cubeParts:FindFirstChild("Bricks") else nil, blackBricks)
	hasBookLayers = true
	for _, name in BOOK_LAYERS do
		if not found:FindFirstChild(name) then hasBookLayers = false end
	end
	hasIdleLayers = true
	for _, name in IDLE_LAYERS do
		if not found:FindFirstChild(name) then hasIdleLayers = false end
	end
	kit.Templates = found
	templates = found
	return true
end

-- ================================================================ Pieces

local function take(folder: string, name: string): TMover?
	local template = partTemplates[`{folder}.{name}`]
	if not template then return nil end
	return motorParts.Take(parts, template)
end

local function own(list: { TMover }, folder: string, name: string): TMover?
	local mover = take(folder, name)
	if mover then list[#list + 1] = mover end
	return mover
end

local function put(mover: TMover?, frame: CFrame, scale: Vector3)
	if not mover then return end
	mover.Joint.Transform = frame
	local mesh = mover.Mesh
	if mesh then mesh.Scale = scale end
end

local function park(mover: TMover?)
	if mover then motorParts.Hide(mover) end
end

-- A copy of `name` (grown by `size`) held across frames, switched on.
local function hold(name: string, size: number?): TLayers?
	local key = `{name}{size or 1}`
	local free = heldFree[key]
	local layers = if free then table.remove(free) else nil
	if not layers then
		local template = (templates :: Instance):FindFirstChild(name)
		if not template then return nil end
		local made = kitLayers.CopyOf(kit, template, size)
		heldKey[made] = key
		layers = made
	end
	for _, emitter in (layers :: TLayers).Emitters do
		emitter.Enabled = true
	end
	return layers
end

-- Switches a held copy off (its particles live out their lives where they are) and gives it back.
local function letGo(layers: TLayers?)
	if not layers then return end
	for _, emitter in layers.Emitters do
		emitter.Enabled = false
	end
	local key = heldKey[layers]
	local free = heldFree[key]
	if not free then
		free = {}
		heldFree[key] = free
	end
	free[#free + 1] = layers
end

-- Puts a book's seal copies on its pages, each only while it has a seal to carry: an idle copy is not written.
local function carrySeals(seals: TBookSeals)
	local pages = seals.Pages
	local shot, wake = seals.Shot, seals.Wake
	if shot and clock < seals.ShotUntil then shot.Attachment.CFrame = kitLayers.Aimed(seals.Above, pages.UpVector) end
	if wake and clock < seals.WakeUntil then
		wake.Attachment.CFrame = kitLayers.Aimed(pages.Position, pages.UpVector)
	end
end

local function heldBy(shot: TShot, name: string, size: number?): TLayers?
	local layers = hold(name, size)
	if layers then shot.Held[#shot.Held + 1] = layers end
	return layers
end

local function letGoOf(shot: TShot, layers: TLayers?)
	if not layers then return end
	local index = table.find(shot.Held, layers)
	if index then table.remove(shot.Held, index) end
	letGo(layers)
end

local function setHost(mover: TMover?, isOn: boolean)
	if not mover then return end
	for _, child in mover.Part:GetChildren() do
		if child:IsA("ParticleEmitter") then child.Enabled = isOn end
	end
end

local function cameraAt(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.new(0, 10, 30)
end

local function isNear(at: Vector3, reach: number): boolean
	return (cameraAt() - at).Magnitude <= reach
end

local function lerp(range: NumberRange, k: number): number
	return range.Min + (range.Max - range.Min) * k
end

-- 0 to 1 over a beat, with an overshoot that settles (a pop, not a slide).
local function popOut(k: number): number
	if k >= 1 then return 1 end
	local s = 2.2
	local t = k - 1
	return 1 + (s + 1) * t * t * t + s * t * t
end

local function easeIn(k: number): number
	return k * k * k
end

local function easeOut(k: number): number
	local t = 1 - k
	return 1 - t * t * t
end

-- Out of `centre`, `count` stud pieces from `list` in `color` (or their own), thrown out and up.
local function throwBricks(
	list: { BasePart },
	color: Color3?,
	centre: Vector3,
	floorY: number,
	count: number,
	speed: NumberRange,
	lift: NumberRange
)
	if #list == 0 then return end
	local wanted = thrownPieces.Allowed(pieces, count, (cameraAt() - centre).Magnitude)
	for _ = 1, wanted do
		local out = random:NextUnitVector()
		local flat = Vector3.new(out.X, 0, out.Z)
		if flat.Magnitude < 0.1 then flat = Vector3.xAxis end
		local velocity = flat.Unit * between(speed) + UP * between(lift)
		thrownPieces.Throw(pieces, list[random:NextInteger(1, #list)], color, centre + out * 0.8, velocity, floorY)
	end
end

-- ================================================================ The cube
-- A black stud brick with glowing crimson edges, tumbling.

-- Each edge of a unit cube: the axis it runs along and where its middle sits.
local EDGES = {}
for axis = 1, 3 do
	for _, a in { -0.5, 0.5 } do
		for _, b in { -0.5, 0.5 } do
			local middle = if axis == 1
				then Vector3.new(0, a, b)
				elseif axis == 2 then Vector3.new(a, 0, b)
				else Vector3.new(a, b, 0)
			EDGES[#EDGES + 1] = { Axis = axis, Middle = middle }
		end
	end
end

local function newCube(movers: { TMover }, color: Color3?): TCube
	local painted = color or CRIMSON
	local edges = {}
	for i = 1, #EDGES do
		local edge = own(movers, "CubeParts", "Edge")
		if edge then edge.Part.Color = painted end
		edges[i] = edge
	end
	return {
		Cube = own(movers, "CubeParts", "Cube"),
		Edges = edges,
		Color = painted,
		Turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
		Axis = Vector3.new(1, 1.4, 0.6).Unit,
		Size = 0,
		Rays = {},
		NextRay = clock,
	}
end

local function drawCube(cube: TCube, at: Vector3, size: number, edge: number)
	local mover = cube.Cube
	if mover then
		if math.abs(size - cube.Size) > 0.01 then
			cube.Size = size
			mover.Part.Size = Vector3.one * size
		end
		mover.Joint.Transform = cube.Turn + at
	end
	local frame = cube.Turn + at
	local long = size + edge
	for i, info in EDGES do
		local scale = if info.Axis == 1
			then Vector3.new(long, edge, edge)
			elseif info.Axis == 2 then Vector3.new(edge, long, edge)
			else Vector3.new(edge, edge, long)
		put(cube.Edges[i], frame * CFrame.new(info.Middle * size), scale)
	end
end

-- Its edges and the rays flying into it, in `color`.
local function paintCube(cube: TCube, color: Color3)
	if color == cube.Color then return end
	cube.Color = color
	for _, edge in cube.Edges do
		if edge then edge.Part.Color = color end
	end
	for _, ray in cube.Rays do
		ray.Mover.Part.Color = color
	end
end

local function hideCube(cube: TCube)
	park(cube.Cube)
	for _, edge in cube.Edges do
		park(edge)
	end
	for _, ray in cube.Rays do
		park(ray.Mover)
	end
	table.clear(cube.Rays)
end

-- Rays born every `every` seconds `from` studs out (while `isFeeding`), flying into the cube at `at` and swallowed at
-- its skin; `scale` sizes them (the charge's are small).
local function stepRays(
	cube: TCube,
	movers: { TMover },
	at: Vector3,
	dt: number,
	size: number,
	isFeeding: boolean,
	every: number,
	from: NumberRange,
	scale: number
)
	local rays = cube.Rays
	while isFeeding and clock >= cube.NextRay and #rays < CUBE.RAYS do
		cube.NextRay += every
		local mover = own(movers, "CubeParts", "Ray")
		if not mover then break end
		mover.Part.Color = cube.Color
		local out = random:NextUnitVector()
		if out.Y < -0.25 then out = Vector3.new(out.X, -out.Y, out.Z) end
		rays[#rays + 1] =
			{ Mover = mover, Out = out, Distance = between(from), Length = between(CUBE.RAY_LENGTH) * scale }
	end
	if not isFeeding then cube.NextRay = clock end

	local surface = size * 0.55
	local speed = CUBE.RAY_SPEED * math.max(scale, 0.5)
	for i = #rays, 1, -1 do
		local ray = rays[i]
		ray.Distance -= speed * dt
		local near = math.max(ray.Distance, surface)
		local far = ray.Distance + ray.Length
		local length = far - near
		if length <= 0.05 then
			park(ray.Mover)
			table.remove(rays, i)
			continue
		end
		local middle = at + ray.Out * (near + far) / 2
		local width = CUBE.RAY_WIDTH * math.max(scale, 0.5) * math.clamp(length / ray.Length, 0.4, 1)
		put(ray.Mover, CFrame.lookAt(middle, middle + ray.Out), Vector3.new(width, width, length))
	end
end

-- ================================================================ A small eye

local function floorUnder(at: Vector3): (Vector3, Color3)
	local result = sightCast(at + UP * Tune.FLOOR_LOOK_UP, Vector3.new(0, -(Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH), 0))
	if not result then return at, Color3.fromRGB(160, 160, 160) end
	local hit = result.Instance
	return result.Position, if hit:IsA("BasePart") then hit.Color else Color3.fromRGB(160, 160, 160)
end

-- A small eye rising out of the pages at `from` (stamping its seal on book `book`'s pages, where Follow last put them;
-- none when nil, a shut book thrown open by this shot, whose wake stamps its own) onto `to` (a body's chest or the
-- floor), homing on wherever `follow` says that body now is, gathering and bursting as far as `gun` (as its holder has
-- it) reaches. Returns its record, whose beats are on Clock; nil when the kit is not in the place or every eye is out.
function eyeBookFx.Shot(
	from: Vector3,
	to: Vector3,
	book: any?,
	follow: (() -> Vector3?)?,
	isOwn: boolean?,
	gun: TData.TGun?
): TEye?
	if not eyeBookFx.Ready() or #eyes >= Tune.EYES then return nil end
	local seconds = EyeBookCore.EyeFlight(from, to)
	local across = (to - from):Cross(UP)
	swerveSide = -swerveSide
	local swerve = if across.Magnitude > 1e-3 then across.Unit * swerveSide else Vector3.xAxis
	local movers = {}
	local seals = if book then bookSeals[book] else nil
	if seals and seals.Shot then
		seals.ShotUntil = clock + Tune.PAGE_SEAL_SECONDS
		carrySeals(seals)
		emit(seals.Shot, "Seal", 1)
	end
	local found = kitLayers.Place(kit, "EyeCast", from, UP)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Runes", roll(NumberRange.new(3, 5)))
	emit(found, "Pixels", roll(NumberRange.new(3, 4)))
	emit(found, "Shade", roll(NumberRange.new(1, 2)))
	local trail = hold("EyeTrail")
	if trail then trail.Attachment.CFrame = CFrame.new(from) end
	local gather, eyeBurst = EyeBookCore.EyeRadii(gun)
	local eye: TEye = {
		Cube = newCube(movers),
		Movers = movers,
		Trail = trail,
		From = from,
		To = to,
		Floor = (floorUnder(to)),
		Swerve = swerve,
		Follow = follow,
		FiredAt = clock,
		LandAt = clock + seconds,
		BurstAt = clock + seconds + Tune.GATHER_SECONDS,
		Radius = gather,
		BurstRadius = eyeBurst,
		Stage = 1,
		IsOwn = isOwn == true,
	}
	eyes[#eyes + 1] = eye
	return eye
end

-- Where a small eye is `k` of the way: up out of the pages, swerving to its side, diving onto its mark faster and
-- faster.
local function eyeAt(eye: TEye, k: number): Vector3
	local s = k ^ 1.3
	local a, d = eye.From, eye.To
	local b = a + UP * Tune.EYE_RISE + eye.Swerve * Tune.EYE_SWERVE
	local c = d + UP * Tune.EYE_RISE * 1.2 + eye.Swerve * Tune.EYE_SWERVE * 0.5
	local t = 1 - s
	return a * (t * t * t) + b * (3 * t * t * s) + c * (3 * t * s * s) + d * (s * s * s)
end

-- The eye's burst's pools, made once its bag is in the tree (an empty answer is asked again on the next burst).
local function burstPoolsOf(): { SoundsCore.TSoundPool }
	if burstPools then return burstPools end
	local pools = SoundsCore.CreateVariantPools(SOUND_GROUP, "EyeBurst", Tune.BURST_VOICES)
	if #pools > 0 then burstPools = pools end
	return pools
end

local function stepEye(eye: TEye, dt: number): boolean
	local cube = eye.Cube
	if eye.Stage == 1 then
		local follow = eye.Follow
		local followed = if follow then follow() else nil
		if followed then eye.To = followed end
		if clock < eye.LandAt then
			local k = (clock - eye.FiredAt) / (eye.LandAt - eye.FiredAt)
			local at = eyeAt(eye, k)
			cube.Turn = CFrame.fromAxisAngle(cube.Axis, 14 * dt) * cube.Turn
			drawCube(cube, at, Tune.EYE_SIZE, CUBE.EDGE * 0.5)
			if eye.Trail then eye.Trail.Attachment.CFrame = CFrame.new(at) end
			return true
		end
		eye.Stage = 2
		eye.Follow = nil
		if follow then eye.Floor = (floorUnder(eye.To)) end
		letGo(eye.Trail)
		local grow = eye.Radius / Tune.PULL_RADIUS
		local found = kitLayers.PlaceSized(kit, "Open", grow, eye.To, UP)
		emit(found, "Core", 1)
		emit(found, "Ring", 1)
		emit(found, "Pixels", roll(NumberRange.new(5, 7)))
		if isNear(eye.Floor, Tune.RANGE) then
			local floor = kitLayers.PlaceSized(kit, "Floor", grow, eye.Floor + UP * 0.06, UP)
			emit(floor, "Close", 1)
			emit(floor, "Pool", 1)
		end
		emit(kitLayers.PlaceSized(kit, "Rings", grow, eye.To, UP), "Close", 1)
		cube.NextRay = clock
	end
	if eye.Stage == 2 then
		if clock < eye.BurstAt then
			-- It swells as it gathers, spinning up, and pinches in over its last third.
			local k = (clock - eye.LandAt) / Tune.GATHER_SECONDS
			local size = Tune.EYE_SIZE
				* (1 + 0.5 * popOut(math.min(k * 3, 1)))
				* (1 - 0.6 * easeIn(math.max(k - 0.66, 0) * 3))
			cube.Turn = CFrame.fromAxisAngle(cube.Axis, (6 + 20 * k) * dt) * cube.Turn
			drawCube(cube, eye.To, size, CUBE.EDGE * (0.6 + 0.6 * k))
			stepRays(cube, eye.Movers, eye.To, dt, size, k < 0.7, 0.02, NumberRange.new(1.5, 3.5), 0.3)
			return true
		end
		eye.Stage = 3
		hideCube(cube)
		local burstGrow = eye.BurstRadius / Tune.BURST_RADIUS
		local found = kitLayers.PlaceSized(kit, "Burst", burstGrow, eye.To, UP)
		emit(found, "Bloom", 1)
		emit(found, "Core", 1)
		emit(found, "Ring", 1)
		emit(found, "Bars", 2)
		emit(found, "DarkBars", 2)
		emit(found, "Nova", roll(NumberRange.new(6, 8)))
		emit(found, "Shade", roll(NumberRange.new(3, 4)))
		emit(found, "Flecks", roll(NumberRange.new(5, 7)))
		emit(found, "Puffs", roll(NumberRange.new(2, 3)))
		if isNear(eye.Floor, Tune.RANGE) then
			local blast = kitLayers.PlaceSized(kit, "Blast", burstGrow, eye.Floor + UP * 0.08, UP)
			emit(blast, "Shock", 1)
			emit(blast, "Scorch", 1)
			emit(blast, "Dust", roll(NumberRange.new(3, 4)))
		end
		throwBricks(blackBricks, nil, eye.To, eye.Floor.Y, 3, NumberRange.new(8, 16), NumberRange.new(8, 16))
		SoundsCore.PlayPooledRandom(burstPoolsOf(), if eye.IsOwn then cameraAt() else eye.To)
	end
	for _, mover in eye.Movers do
		motorParts.Release(parts, mover)
	end
	return false
end

-- ================================================================ The big one filling over the book

-- A light from the pool, off, in the hole's colour (a charge's paints its own).
local function newLight(): PointLight
	local light = table.remove(lights)
	if light then return light end
	local attachment = Instance.new("Attachment")
	attachment.Parent = Workspace.Terrain
	local made = Instance.new("PointLight")
	made.Color = Tune.LIGHT_COLOR
	made.Shadows = false
	made.Enabled = false
	made.Parent = attachment
	return made
end

-- Shows book `id`'s big one at `at` (over its pages) filled to `share` (0 to 1) and grown by `shown` (0 swallowed by
-- the shut book), the runes lifting off `pages` (the open spread, its up their facing; nil while the book is shut):
-- call every frame the book is out.
function eyeBookFx.Fill(id: any, at: Vector3, share: number, pages: CFrame?, shown: number?)
	if not eyeBookFx.Ready() then return end
	local charge = charges[id]
	if not charge then
		local movers = {}
		local light = newLight()
		light.Enabled = false
		charge = {
			Cube = newCube(movers, eyeBookFx.ChargeColor(share)),
			Movers = movers,
			Glow = hold("ChargeGlow"),
			Pages = hold("Pages"),
			Seal = hold("ChargeSeal"),
			Light = light,
			TintShare = -1,
			At = at,
			Share = 0,
			Shown = 1,
			IsDrawn = true,
			StampedShare = 0,
			FeedRate = -1,
			IsFull = false,
		}
		charges[id] = charge
	end
	charge.At = at
	charge.PagesAt = pages
	charge.Share = math.clamp(share, 0, 1)
	charge.Shown = math.max(shown or 1, 0)
end

-- The book clapped shut, its free edge at `edge` (+Y out of the pages, +X along the spine): the air squeezed out of it
-- as a fan of pixels and runes, a little paper dust, a square ring level through the clap.
function eyeBookFx.Shut(edge: CFrame)
	if not eyeBookFx.Ready() or not hasBookLayers then return end
	-- On the edge's own axes, not aimed by its up alone: the fan spreads along the spine (+X).
	local found = kitLayers.Place(kit, "BookShut", edge.Position)
	found.Attachment.CFrame = edge
	emit(found, "Core", 1)
	emit(found, "Squeeze", roll(NumberRange.new(10, 13)))
	emit(found, "Runes", roll(NumberRange.new(3, 5)))
	emit(found, "Dust", roll(NumberRange.new(3, 4)))
	local ring = kitLayers.Place(kit, "BookShut", edge.Position, UP)
	emit(ring, "Ring", 1)
end

-- Where book `id`'s pages are this frame: `above` the point a small eye rises from, `pages` the open spread (+Y their
-- facing). Call every frame the book is out, before its Shot and Wake.
function eyeBookFx.Follow(id: any, above: Vector3, pages: CFrame)
	local seals = bookSeals[id]
	if not seals then
		if not eyeBookFx.Ready() then return end
		seals = {
			Shot = hold("PageSeal"),
			Wake = if hasBookLayers then hold("BookWake") else nil,
			Above = above,
			Pages = pages,
			ShotUntil = -math.huge,
			WakeUntil = -math.huge,
		}
		bookSeals[id] = seals
	end
	seals.Above = above
	seals.Pages = pages
	carrySeals(seals)
end

-- Book `id` thrown open, on its spread where Follow last put it: a flash off the pages, the seal stamped wide, runes
-- and pixels flung up out of them.
function eyeBookFx.Wake(id: any)
	local seals = bookSeals[id]
	local found = if seals then seals.Wake else nil
	if not seals or not found then return end
	seals.WakeUntil = clock + Tune.PAGE_SEAL_SECONDS
	carrySeals(seals)
	emit(found, "Core", 1)
	emit(found, "Seal", 1)
	emit(found, "Runes", roll(NumberRange.new(5, 7)))
	emit(found, "Pixels", roll(NumberRange.new(8, 12)))
end

-- A light back to the pool, off and in the hole's colour again.
local function giveBackLight(light: PointLight?)
	if not light then return end
	light.Enabled = false
	light.Color = Tune.LIGHT_COLOR
	lights[#lights + 1] = light
end

local function letGoOfCharge(charge: TCharge)
	letGo(charge.Glow)
	letGo(charge.Pages)
	letGo(charge.Seal)
	giveBackLight(charge.Light)
	charge.Light = nil
end

-- Forgets an emitter about to be destroyed: every table here and the kit's own keeps one by its instance.
local function forget(emitter: ParticleEmitter)
	templateColors[emitter] = nil
	authoredRates[emitter] = nil
	kit.AuthoredScales[emitter] = nil
end

-- Stops a hosted copy's emitters and leaves it where the host last stood while its particles live out their lives,
-- then destroys it. A host already destroyed took the copy with it.
local function dropHosted(holder: Instance, emitters: { [string]: ParticleEmitter })
	local longest = 0
	for _, emitter in emitters do
		emitter.Enabled = false
		longest = math.max(longest, emitter.Lifetime.Max)
		forget(emitter)
	end
	if not holder.Parent then return end

	if holder:IsA("Attachment") then
		local at = holder.WorldCFrame
		holder.Parent = Workspace.Terrain
		holder.CFrame = at
	elseif holder:IsA("BasePart") then
		holder.Anchored = true
		holder.Parent = Workspace
	end
	task.delay(longest, holder.Destroy, holder)
end

local function letGoOfIdle(idle: TIdle)
	giveBackLight(idle.Light)

	if idle.Host then
		local layers = idle.Layers
		if layers then dropHosted(layers.Attachment, layers.Emitters) end
		for _, wisp in idle.Wisps do
			dropHosted(wisp.Attachment, wisp.Emitters)
		end
		local weld = idle.AuraWeld
		if not weld then return end
		local part = weld.Part1 :: BasePart
		weld:Destroy()
		dropHosted(part, idle.AuraEmitters)
		return
	end

	letGo(idle.Layers)
	for _, wisp in idle.Wisps do
		letGo(wisp)
	end
	local aura = idle.Aura
	if not aura then return end
	setHost(aura, false)
	park(aura)
	motorParts.Release(parts, aura)
end

-- Takes book `id`'s big one away unthrown and lets go of its seals and its rest's light (the book put away).
function eyeBookFx.Empty(id: any)
	local idle = idles[id]
	if idle then
		idles[id] = nil
		letGoOfIdle(idle)
	end

	local seals = bookSeals[id]
	if seals then
		bookSeals[id] = nil
		letGo(seals.Shot)
		letGo(seals.Wake)
	end

	local charge = charges[id]
	if not charge then return end
	charges[id] = nil
	hideCube(charge.Cube)
	for _, mover in charge.Movers do
		motorParts.Release(parts, mover)
	end
	letGoOfCharge(charge)
end

-- The runes off the open pages aimed at the big one (thicker as it fills, none while the book is shut), its seal
-- under it: stamped each time a shot feeds it, blazing once full.
local function stepPagesAndSeal(charge: TCharge, at: Vector3, size: number)
	local share = charge.Share
	local pages, layers = charge.PagesAt, charge.Pages
	if layers then
		local feed = if pages then math.floor(lerp(Tune.FEED_RATE, share) + 0.5) else 0
		if feed ~= charge.FeedRate then
			charge.FeedRate = feed
			layers.Emitters.Feed.Rate = feed
			layers.Emitters.Drift.Rate = if pages then 3 else 0
		end
		if pages then layers.Attachment.CFrame = kitLayers.Aimed(pages.Position, at - pages.Position) end
	end

	local seal = charge.Seal
	if not seal then return end
	seal.Attachment.CFrame = CFrame.new(at - UP * (size * 0.5 + Tune.SEAL_UNDER))
	seal.Emitters.Blaze.Enabled = charge.IsFull
	if share > charge.StampedShare + 0.01 then emit(seal, "Stamp", 1) end
	charge.StampedShare = share
end

-- Swallowed by the shut book: the cube, its rays and its seal put away until it shows again. Its glow stays lit round
-- the shut book while it holds a charge, so the charge is seen shut too (the share moves only on a shot, which opens
-- the book, so it is enough to decide it here).
local function showCharge(charge: TCharge, isShown: boolean)
	if isShown == charge.IsDrawn then return end
	charge.IsDrawn = isShown
	if not isShown then hideCube(charge.Cube) end
	local glow = charge.Glow
	if glow then
		for _, emitter in glow.Emitters do
			emitter.Enabled = isShown or charge.Share > 0
		end
	end
	local seal = charge.Seal
	if seal and not isShown then seal.Emitters.Blaze.Enabled = false end
	local pages = charge.Pages
	if pages and not isShown then
		charge.FeedRate = 0
		pages.Emitters.Feed.Rate = 0
		pages.Emitters.Drift.Rate = 0
	end
end

-- Emitters in the charge's colour at `share`: each emitter's own colours drawn toward the empty colour.
local function tintEmitters(emitters: { [string]: ParticleEmitter }, share: number)
	local empty = Tune.CHARGE_EMPTY_COLOR
	for _, emitter in emitters do
		local base = templateColors[emitter]
		if not base then
			base = emitter.Color
			templateColors[emitter] = base
		end
		local points = base.Keypoints
		local keys = table.create(#points)
		for i, key in points do
			keys[i] = ColorSequenceKeypoint.new(key.Time, empty:Lerp(key.Value, share))
		end
		emitter.Color = ColorSequence.new(keys)
	end
end

local function tintLayers(layers: TLayers?, share: number)
	if layers then tintEmitters(layers.Emitters, share) end
end

-- Its colour and its light's reach, written only when a shot moves the share.
local function tintCharge(charge: TCharge, share: number)
	if share == charge.TintShare then return end
	charge.TintShare = share
	local color = eyeBookFx.ChargeColor(share)
	paintCube(charge.Cube, color)
	tintLayers(charge.Glow, share)
	tintLayers(charge.Pages, share)
	tintLayers(charge.Seal, share)
	local light = charge.Light
	if not light then return end
	light.Color = color
	light.Range = lerp(Tune.CHARGE_LIGHT_RANGE, share)
end

-- Its light where it hangs, brighter as it fills, dimmed while the shut book holds it; `throb` (0 to 1) its full
-- pulse.
local function lightCharge(charge: TCharge, share: number, throb: number)
	local light = charge.Light
	if not light then return end
	if share <= 0 or not isNear(charge.At, Tune.LIGHT_REACH) then
		light.Enabled = false
		return
	end
	local shown = if charge.IsDrawn then 1 else Tune.CHARGE_LIGHT_SHUT
	light.Enabled = true
	(light.Parent :: Attachment).WorldPosition = charge.At
	light.Brightness = lerp(Tune.CHARGE_LIGHT_BRIGHTNESS, share) * shown * (1 + 0.4 * throb)
end

local function stepCharge(charge: TCharge, dt: number)
	local share = charge.Share
	local cube = charge.Cube
	cube.Turn = CFrame.fromAxisAngle(cube.Axis, lerp(Tune.CHARGE_SPIN, share) * dt) * cube.Turn
	-- Full, it throbs.
	local throb = if charge.IsFull then math.max(math.sin(clock * 22), 0) else 0
	tintCharge(charge, share)
	showCharge(charge, charge.Shown > 0.03)
	lightCharge(charge, share, throb)
	if charge.Glow then charge.Glow.Attachment.CFrame = CFrame.new(charge.At) end
	if not charge.IsDrawn then return end

	local size = (Tune.CHARGE_SIZE_MIN + (Tune.CHARGE_SIZE - Tune.CHARGE_SIZE_MIN) * share) * charge.Shown
	local pulse = 1 + 0.5 * throb
	-- Full, it shivers where it hangs.
	local at = charge.At + (if charge.IsFull then random:NextUnitVector() * 0.04 else Vector3.zero)
	drawCube(cube, at, size, CUBE.EDGE * 0.55 * pulse)
	local every = Tune.CHARGE_RAY_SECONDS.Max - (Tune.CHARGE_RAY_SECONDS.Max - Tune.CHARGE_RAY_SECONDS.Min) * share
	stepRays(cube, charge.Movers, at, dt, size, charge.Shown > 0.5, every, Tune.CHARGE_RAY_FROM, 0.35)
	stepPagesAndSeal(charge, at, size)
	if share >= 1 and not charge.IsFull then
		charge.IsFull = true
		local found = kitLayers.Place(kit, "Charged", at, UP)
		emit(found, "Core", 1)
		emit(found, "Ring", 1)
		emit(found, "Motes", roll(NumberRange.new(10, 14)))
	end
end

-- ================================================================ The book at rest
-- Shut in hand or worn on the lobby's back, the book is never still: motes and runes rise off its eye cover, glints
-- twinkle on it, two lights circle it trailing pixels, a soft light lies round it, and every few seconds it beats (its
-- eye flares as its seal and the seal's echo go out across the cover). All of it in the charge's colour, as the eye's
-- glow is.

-- The eye cover of a shut book from its hinge (the book's own space: the eye's cover on -Z, the free edge to -X;
-- Assets/models/GunSources/EyeBook's bake): its middle on the cover's face, +Y out of it, Z along the spine.
local IDLE_COVER = CFrame.fromMatrix(Vector3.new(-0.72, 0, -0.39), Vector3.xAxis, -Vector3.zAxis)
-- The Aura's slab lies just over the cover, and the light stands this far off it.
local AURA_LIFT = CFrame.new(0, 0.07, 0)
local LIGHT_LIFT = Vector3.new(0, 0.6, 0)

-- A rest layer `name`, switched on: held from the pool in the Terrain, or with a `host` a copy of its own on it (a
-- host can be destroyed with all it carries, so its copies never go back to the pool).
local function restCopy(name: string, host: BasePart?): TLayers?
	if not host then return hold(name) end
	local template = (templates :: Instance):FindFirstChild(name)
	if not template then return nil end
	local layers = kitLayers.CopyOf(kit, template)
	layers.Attachment.Parent = host
	for _, emitter in layers.Emitters do
		emitter.Enabled = true
	end
	return layers
end

-- The cover's motes, runes and glints on `host`: the template's own slab, welded to it.
local function hostAura(host: BasePart): Weld?
	local template = partTemplates["BookAura.Aura"]
	if not template then return nil end
	local part = template:Clone()
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = host
	weld.Part1 = part
	weld.Parent = part
	part.Parent = host
	return weld
end

local function newIdle(host: BasePart?): TIdle
	local wisps = {}
	for i = 1, 2 do
		wisps[i] = restCopy("BookWisp", host)
	end
	local aura = if host then nil else take("BookAura", "Aura")
	local auraWeld = if host then hostAura(host) else nil
	local auraPart = if aura then aura.Part elseif auraWeld then auraWeld.Part1 else nil
	local auraEmitters = {}
	local auraLifts = {}
	if auraPart then
		for _, child in auraPart:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			auraEmitters[child.Name] = child
			child.Enabled = true
			-- Its length survives the turning, so a copy handed back and taken again still reads its own.
			local lift = child.Acceleration.Magnitude
			if lift > 0 then auraLifts[child.Name] = lift end
		end
	end
	local light = newLight()
	light.Range = Tune.IDLE_LIGHT_RANGE
	return {
		Layers = restCopy("BookIdle", host),
		Wisps = wisps,
		Aura = aura,
		AuraEmitters = auraEmitters,
		AuraLifts = auraLifts,
		AuraUp = Vector3.zero,
		Host = host,
		AuraWeld = auraWeld,
		Light = light,
		Shown = -1,
		TintShare = -1,
		NextPulseAt = clock + between(Tune.IDLE_PULSE) * 0.5,
		PulsedAt = -math.huge,
		Phase = random:NextNumber(0, math.pi * 2),
	}
end

-- Every Rate emitter at `shown` of its own Rate.
local function rateEmitters(emitters: { [string]: ParticleEmitter }, shown: number)
	for _, emitter in emitters do
		local authored = authoredRates[emitter]
		if not authored then
			authored = emitter.Rate
			authoredRates[emitter] = authored
		end
		if authored > 0 then emitter.Rate = authored * shown end
	end
end

local function showIdle(idle: TIdle, shown: number)
	if shown == idle.Shown then return end
	idle.Shown = shown
	if idle.Layers then rateEmitters(idle.Layers.Emitters, shown) end
	for _, wisp in idle.Wisps do
		rateEmitters(wisp.Emitters, shown)
	end
	rateEmitters(idle.AuraEmitters, shown)
	if idle.Light then idle.Light.Enabled = shown > 0 end
end

local function tintIdle(idle: TIdle, share: number)
	if share == idle.TintShare then return end
	idle.TintShare = share
	tintLayers(idle.Layers, share)
	for _, wisp in idle.Wisps do
		tintLayers(wisp, share)
	end
	tintEmitters(idle.AuraEmitters, share)
	if idle.Light then idle.Light.Color = eyeBookFx.ChargeColor(share) end
end

-- The cover's motes and runes lifting to the world's up from the cover's frame (`cover`), once it has turned.
local function liftAura(idle: TIdle, cover: CFrame)
	local up = cover:VectorToObjectSpace(UP)
	if up:Dot(idle.AuraUp) >= Tune.AURA_LIFT_TURN then return end
	idle.AuraUp = up
	for name, lift in idle.AuraLifts do
		idle.AuraEmitters[name].Acceleration = up * lift
	end
end

-- Wisp `i` round the cover (its space), on the module's clock, turned with its orbit: +X towards the orbit's middle,
-- +Z back along it. Its particles are locked to it (they go where the book goes), and the templates lay them back
-- along the orbit in this turning frame (make_eyebook_effects_rbxmx.py's WISP_*).
local function wispFrame(idle: TIdle, i: number): CFrame
	local angle = clock * math.pi * 2 / Tune.WISP_SECONDS + idle.Phase + (i - 1) * math.pi
	local reach = if i == 1 then Tune.WISP_REACH else Tune.WISP_REACH * Tune.WISP_WIDER
	local cos, sin = math.cos(angle), math.sin(angle)
	local x, z = cos * reach.X, sin * reach.Y
	local tilt = if i == 1 then Tune.WISP_TILT else -Tune.WISP_TILT
	local at = Vector3.new(x, Tune.WISP_LIFT + tilt * x + Tune.WISP_BOB * math.sin(angle * 2 + i), z)

	local ahead = Vector3.new(
		-sin * reach.X,
		-tilt * sin * reach.X + 2 * Tune.WISP_BOB * math.cos(angle * 2 + i),
		cos * reach.Y
	).Unit
	local towards = Vector3.new(0, Tune.WISP_LIFT, 0) - at
	local inward = (towards - ahead * towards:Dot(ahead)).Unit

	return CFrame.fromMatrix(at, inward, inward:Cross(ahead))
end

-- The beat: a flash, its seal stamped on the cover and the seal's echo going out past it, a few sparks thrown wide.
local function beatIdle(idle: TIdle)
	local layers = idle.Layers
	if not layers then return end
	idle.PulsedAt = clock
	emit(layers, "Core", 1)
	emit(layers, "Seal", 1)
	emit(layers, "Echo", 1)
	emit(layers, "Sparks", roll(Tune.IDLE_PULSE_SPARKS))
end

-- Book `id` at rest this frame: `hinge` the shut book's hinge (world, the book's own space), `share` the charge's
-- (its colour), `presence` how much of the rest shows (1 shut, 0 open and casting: the casts draw their own). Returns
-- the EmissiveStrength its eye gains (the breath and the beat). Call every frame the book is out; Empty puts it away.
-- `host`, for a book the engine moves (welded into a body), carries the rest, `hinge` then in its space: a welded
-- part's CFrame read before the frame is where it was last frame while the body's joints move, and its locked
-- particles jumped about the book on a walking body (2026-12-02). Given on the first call, kept until Empty.
function eyeBookFx.Idle(id: any, hinge: CFrame, share: number, presence: number, host: BasePart?): number
	if not eyeBookFx.Ready() or not hasIdleLayers then return 0 end
	local idle = idles[id]
	if not idle then
		idle = newIdle(host)
		idles[id] = idle
	end

	local cover = hinge * IDLE_COVER
	local world = if idle.Host then idle.Host.CFrame * cover else cover
	local isShown = isNear(world.Position, Tune.IDLE_REACH * GraphicsQualityController.Scale())
	local shown = if isShown then math.floor(math.clamp(presence, 0, 1) * 10 + 0.5) / 10 else 0
	showIdle(idle, shown)
	tintIdle(idle, share)
	-- Not written while unseen: its last particles live out their lives where they are.
	if shown <= 0 then return 0 end

	local layers = idle.Layers
	if layers then layers.Attachment.CFrame = cover end
	local auraWeld = idle.AuraWeld
	if auraWeld then
		-- A joint written wakes the body's assembly: only when it moves (the back's hinge never does).
		local at = cover * AURA_LIFT
		if auraWeld.C0 ~= at then auraWeld.C0 = at end
	else
		put(idle.Aura, cover * AURA_LIFT, Vector3.one)
	end
	liftAura(idle, world)
	for i, wisp in idle.Wisps do
		wisp.Attachment.CFrame = cover * wispFrame(idle, i)
	end
	if clock >= idle.NextPulseAt then
		idle.NextPulseAt = clock + between(Tune.IDLE_PULSE)
		if shown >= 0.8 then beatIdle(idle) end
	end

	local breath = 1 + Tune.IDLE_BREATH * math.sin(clock * math.pi * 2 * Tune.IDLE_BREATH_RATE)
	local beat = math.exp(-(clock - idle.PulsedAt) / Tune.IDLE_PULSE_FADE)
	local light = idle.Light
	if light then
		(light.Parent :: Attachment).WorldPosition = world * LIGHT_LIFT
		light.Brightness = shown * Tune.IDLE_LIGHT_BRIGHTNESS * (breath + Tune.IDLE_LIGHT_PULSE * beat)
	end

	return shown * (Tune.IDLE_GLOW * breath + Tune.IDLE_PULSE_GLOW * beat)
end

-- ================================================================ The thrown hole

local function lightOf(shot: TShot, brightness: number, range: number)
	local light = shot.Light
	if not light then return end
	if brightness <= 0.01 or not isNear(shot.Centre, Tune.LIGHT_REACH) then
		light.Enabled = false
		return
	end
	light.Enabled = true
	light.Brightness = brightness
	light.Range = range
end

-- Where the throw is `k` of the way: a curve rising over the straight line, most of the way covered early.
local function flightAt(shot: TShot, k: number): Vector3
	local s = easeOut(k)
	local from, to = shot.From, shot.Centre
	local middle = (from + to) / 2 + UP * ((to - from).Magnitude * Tune.ARC + Tune.ARC_LIFT)
	return from:Lerp(middle, s):Lerp(middle:Lerp(to, s), s)
end

-- Throws book `id`'s full big one to land over `to` (a point on the floor or a body). Returns the shot, whose beats
-- (LandAt, PullAt, CollapseAt, BurstAt) are on Clock and whose Centre, PullRadius and BurstRadius the server's pull
-- keeps to (`gun`'s, as its holder has it: the whole hole is drawn grown to them). Nil when the kit is not in the place,
-- the book has none or every slot is busy.
function eyeBookFx.Release(id: any, to: Vector3, gun: TData.TGun?): TShot?
	local charge = charges[id]
	if not charge or not eyeBookFx.Ready() then return nil end
	if #shots >= Tune.SHOTS then
		eyeBookFx.Empty(id)
		return nil
	end
	charges[id] = nil
	letGoOfCharge(charge)
	-- Thrown full: the hole's own colour, even when no frame drew it full.
	paintCube(charge.Cube, CRIMSON)

	local floor, floorColor = floorUnder(to)
	local centre = floor + UP * Tune.HOLE_HEIGHT
	local from = charge.At
	local flight = EyeBookCore.HoleFlight(from, centre)
	local pullRadius, holeBurst = EyeBookCore.HoleRadii(gun)
	local pull = Tune.PULL_SECONDS
	local landAt = clock + flight
	local light = newLight();
	(light.Parent :: Attachment).WorldPosition = centre
	local shot: TShot = {
		From = from,
		Centre = centre,
		Floor = floor,
		FloorColor = floorColor,
		PullRadius = pullRadius,
		BurstRadius = holeBurst,
		Size = Tune.CUBE_SIZE,
		Grow = pullRadius / Tune.PULL_RADIUS,
		FiredAt = clock,
		LandAt = landAt,
		PullAt = landAt + Tune.OPEN_SECONDS,
		CollapseAt = landAt + Tune.OPEN_SECONDS + pull,
		BurstAt = landAt + Tune.OPEN_SECONDS + pull + Tune.COLLAPSE_SECONDS,
		EndAt = landAt + Tune.OPEN_SECONDS + pull + Tune.COLLAPSE_SECONDS + Tune.TAIL_SECONDS,
		Stage = 1,
		Cube = charge.Cube,
		Movers = charge.Movers,
		Held = {},
		Light = light,
		State = { FlySize = charge.Cube.Size, Tears = {} },
	}
	local found = kitLayers.Place(kit, "Cast", from, centre - from)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Seal", 1)
	emit(found, "Bars", roll(NumberRange.new(3, 4)))
	emit(found, "Pixels", roll(NumberRange.new(6, 8)))
	emit(found, "Shade", roll(NumberRange.new(3, 4)))
	shot.State.Trail = heldBy(shot, "Trail")
	shots[#shots + 1] = shot
	return shot
end

local function fly(shot: TShot, dt: number)
	local k = (clock - shot.FiredAt) / (shot.LandAt - shot.FiredAt)
	local at = flightAt(shot, k)
	local cube = shot.Cube
	-- Thrown spinning hard, slowing with the flight.
	cube.Turn = CFrame.fromAxisAngle(cube.Axis, (CUBE.SPIN + 12 * (1 - k) * (1 - k)) * dt) * cube.Turn
	drawCube(cube, at, shot.State.FlySize, CUBE.EDGE * 0.55)
	-- The rays it was drinking at the book go on into it as it leaves.
	stepRays(cube, shot.Movers, at, dt, shot.State.FlySize, false, 1, Tune.CHARGE_RAY_FROM, 0.35)
	local trail = shot.State.Trail
	if trail then trail.Attachment.CFrame = CFrame.new(at) end
end

local function open(shot: TShot)
	local state = shot.State
	letGoOf(shot, state.Trail)
	-- One file from here to the burst: the open, the pull and the collapse rising into it (EyeBookCore's beats).
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Hole", shot.Centre)
	local found = kitLayers.PlaceSized(kit, "Open", shot.Grow, shot.Centre, UP)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Bars", roll(NumberRange.new(5, 6)))
	emit(found, "DarkBars", roll(NumberRange.new(3, 4)))
	emit(found, "Pixels", roll(NumberRange.new(11, 14)))
	emit(found, "Shade", roll(NumberRange.new(5, 7)))
	emit(found, "Smoke", roll(NumberRange.new(5, 7)))
	local floor = kitLayers.PlaceSized(kit, "Floor", shot.Grow, shot.Floor + UP * 0.06, UP)
	emit(floor, "Mark", 1)
	emit(floor, "Pool", 1)
	state.Glow = heldBy(shot, "Glow", shot.Grow)
	if state.Glow then state.Glow.Attachment.CFrame = CFrame.new(shot.Centre) end
	state.Suck = own(shot.Movers, "CubeParts", "Suck")
	put(state.Suck, CFrame.new(shot.Centre), Vector3.one)
	setHost(state.Suck, true)

	local disc = {}
	for i = 1, CUBE.PIXELS do
		local mover = own(shot.Movers, "CubeParts", "Pixel")
		if not mover then break end
		local radius = CUBE.DISC_IN + (CUBE.DISC_OUT - CUBE.DISC_IN) * (i - 0.5) / CUBE.PIXELS
		disc[i] = {
			Mover = mover,
			Radius = radius,
			Angle = random:NextNumber(0, math.pi * 2),
			Lift = random:NextNumber(-0.25, 0.25),
			Band = 0,
		}
	end
	state.Disc = disc
	state.DiscScale = math.max(shot.PullRadius / Tune.PULL_RADIUS, 0.55)
	state.DiscFrame = CFrame.new(shot.Centre) * CFrame.Angles(CUBE.DISC_TILT, random:NextNumber(0, math.pi * 2), 0)
	state.NextRing = clock + 0.1
	state.NextFloor = clock + 0.1
	state.NextSwirl = clock
	state.Swirls = 0
	state.NextTear = clock + 0.05
	shot.Cube.NextRay = clock + 0.05
end

-- A disc pixel's colour band by how far in it is: white-hot at the cube, crimson out.
local BAND_COLORS = { RED_HOT, PINK, CRIMSON }
local function bandOf(radius: number): number
	local k = (radius - CUBE.DISC_IN) / (CUBE.DISC_OUT - CUBE.DISC_IN)
	return if k < 0.25 then 1 elseif k < 0.55 then 2 else 3
end

local function drawDisc(shot: TShot, dt: number, spread: number, drift: number, speedUp: number)
	local state = shot.State
	local frame: CFrame = state.DiscFrame
	local scale: number = state.DiscScale
	local inside = CUBE.DISC_IN
	for _, pixel in state.Disc do
		local radius = pixel.Radius
		pixel.Angle += CUBE.SPIN_IN * speedUp * (inside / math.max(radius, 0.5)) ^ 1.5 * dt
		radius -= drift * dt
		if radius < inside * 0.6 and drift < 10 then radius = CUBE.DISC_OUT end
		pixel.Radius = radius
		local band = bandOf(radius)
		if band ~= pixel.Band then
			pixel.Band = band
			pixel.Mover.Part.Color = BAND_COLORS[band]
		end
		local r = math.max(radius, 0) * spread * scale
		local size = CUBE.PIXEL_SIZE * (0.55 + 0.45 * radius / CUBE.DISC_OUT)
		local at = frame * Vector3.new(math.cos(pixel.Angle) * r, pixel.Lift, math.sin(pixel.Angle) * r)
		put(pixel.Mover, CFrame.new(at), Vector3.one * size)
	end
end

local function releaseTear(tear)
	if tear.Step ~= 1 then tear.Mover.Part.Size = tear.Mover.Size end
	motorParts.Release(parts, tear.Mover)
end

-- The floor's own bricks torn up round the hole and drawn in, rising toward it.
local function stepTears(shot: TShot, dt: number, isTearing: boolean, speedUp: number)
	local state = shot.State
	local tears = state.Tears
	if
		isTearing
		and clock >= state.NextTear
		and #tears < CUBE.TEARS
		and #debris > 0
		and isNear(shot.Floor, Tune.RANGE)
	then
		state.NextTear = clock + CUBE.TEAR_SECONDS
		local mover = take("Debris", debris[random:NextInteger(1, #debris)].Name)
		if mover then
			mover.Part.Color = if random:NextNumber() < 0.8 then shot.FloorColor else VOID
			local angle = random:NextNumber(0, math.pi * 2)
			local reach = between(CUBE.TEAR_REACH) * shot.PullRadius / Tune.PULL_RADIUS
			tears[#tears + 1] =
				{ Mover = mover, Angle = angle, Radius = reach, From = reach, Step = 1, Turn = random:NextUnitVector() }
			local at = shot.Floor + Vector3.new(math.cos(angle) * reach, 0.1, math.sin(angle) * reach)
			local found = kitLayers.Place(kit, "Tear", at, UP)
			emit(found, "Dust", roll(NumberRange.new(2, 3)))
			emit(found, "Pixels", roll(NumberRange.new(2, 4)))
		end
	end

	local top = shot.Centre.Y - shot.Floor.Y
	for i = #tears, 1, -1 do
		local tear = tears[i]
		local radius = tear.Radius - CUBE.TEAR_IN * speedUp * (0.4 + 0.6 * (1 - tear.Radius / tear.From)) * dt
		tear.Radius = radius
		if radius <= 0.1 then
			releaseTear(tear)
			table.remove(tears, i)
			continue
		end
		tear.Angle += CUBE.TEAR_SPIN * math.pi * 2 * speedUp * (2 / math.max(radius, 1.5)) ^ 0.7 * dt
		local share = 1 - radius / tear.From
		local height = 0.4 + top * share * share
		-- Swallowed over its last stretch in three hard steps of its Size (a stud brick's studs need a Part, not a
		-- mesh), so its Size is written three times at most.
		local step = math.ceil(math.clamp(radius / CUBE.SWALLOW, 0, 1) * 3) / 3
		if step ~= tear.Step then
			tear.Step = step
			tear.Mover.Part.Size = tear.Mover.Size * math.max(step, 0.05)
		end
		local at = shot.Floor + Vector3.new(math.cos(tear.Angle) * radius, height, math.sin(tear.Angle) * radius)
		tear.Mover.Joint.Transform = CFrame.fromAxisAngle(tear.Turn, clock * 6 + i) + at
	end
end

local function holdOpen(shot: TShot, dt: number)
	local state = shot.State
	local since = clock - shot.LandAt
	local opened = popOut(math.min(since / Tune.OPEN_SECONDS, 1))
	local pulled = math.clamp((clock - shot.PullAt) / (shot.CollapseAt - shot.PullAt), 0, 1)
	local isPulling = clock >= shot.PullAt
	-- It swells in steps as it feeds, so its Size is rarely written.
	local size = state.FlySize + (shot.Size - state.FlySize) * opened + math.floor(pulled * 3) / 3 * CUBE.GROW
	local cube = shot.Cube
	cube.Turn = CFrame.fromAxisAngle(cube.Axis, (CUBE.SPIN + (CUBE.SPIN_FED - CUBE.SPIN) * pulled) * dt) * cube.Turn
	local pulse = 1 + 0.35 * math.max(math.sin(clock * 18), 0) * pulled
	drawCube(cube, shot.Centre, size, CUBE.EDGE * pulse)
	local reach = shot.PullRadius / Tune.PULL_RADIUS
	local from = NumberRange.new(CUBE.RAY_FROM.Min * reach, CUBE.RAY_FROM.Max * reach)
	stepRays(cube, shot.Movers, shot.Centre, dt, size, isPulling, CUBE.RAY_SECONDS, from, 1)
	drawDisc(shot, dt, math.min(since / 0.35, 1), CUBE.DRIFT, 1 + pulled)
	stepTears(shot, dt, isPulling, 1 + pulled)
	if not isPulling then return end

	if clock >= state.NextRing then
		state.NextRing = clock + CUBE.RING_SECONDS
		emit(kitLayers.PlaceSized(kit, "Rings", shot.Grow, shot.Centre, UP), "Close", 1)
	end
	if clock >= state.NextFloor then
		state.NextFloor = clock + CUBE.FLOOR_SECONDS
		local floor = kitLayers.PlaceSized(kit, "Floor", shot.Grow, shot.Floor + UP * 0.06, UP)
		emit(floor, "Close", 1)
		emit(floor, "Pool", 1)
	end
	if clock >= state.NextSwirl then
		state.NextSwirl = clock + CUBE.SWIRL_SECONDS
		state.Swirls += 1
		local found = kitLayers.PlaceSized(kit, "Swirl", shot.Grow, shot.Floor, UP)
		found.Attachment.CFrame = CFrame.new(shot.Floor + UP * 0.05)
			* CFrame.Angles(0, state.Swirls * CUBE.SWIRL_TURN, 0)
		emit(found, "Close", 1)
	end
end

local function collapse(shot: TShot, k: number, dt: number)
	local state = shot.State
	if not state.Closed then
		state.Closed = true
		setHost(state.Suck, false)
		letGoOf(shot, state.Glow)
	end
	local cube = shot.Cube
	cube.Turn = CFrame.fromAxisAngle(cube.Axis, CUBE.SPIN_COLLAPSE * dt) * cube.Turn
	local size = (shot.Size + CUBE.GROW) * (1 - 0.75 * easeIn(k))
	drawCube(cube, shot.Centre, size, CUBE.EDGE * (1 + 1.2 * k))
	stepRays(cube, shot.Movers, shot.Centre, dt, size, false, 1, CUBE.RAY_FROM, 1)
	drawDisc(shot, dt, 1 - 0.9 * k, 30, 3)
	stepTears(shot, dt, false, 4)
end

local function burst(shot: TShot)
	local state = shot.State
	hideCube(shot.Cube)
	park(state.Suck)
	for _, pixel in state.Disc or {} do
		park(pixel.Mover)
	end
	for _, tear in state.Tears do
		releaseTear(tear)
	end
	table.clear(state.Tears)

	SoundsCore.PlayWorldNamed(SOUND_GROUP, "HoleBurst", shot.Centre)
	local grow = shot.Grow
	local found = kitLayers.PlaceSized(kit, "Burst", grow, shot.Centre, UP)
	emit(found, "Bloom", 1)
	emit(found, "Core", 1)
	emit(found, "Ring", 1)
	emit(found, "Bars", math.ceil(roll(Tune.BURST_BARS) * grow))
	emit(found, "DarkBars", math.ceil(roll(Tune.BURST_DARK_BARS) * grow))
	emit(found, "Nova", math.ceil(roll(Tune.BURST_PIXELS) * grow))
	emit(found, "Shade", math.ceil(roll(Tune.BURST_SHADE) * grow))
	emit(found, "Flecks", math.ceil(roll(Tune.BURST_FLECKS) * grow))
	emit(found, "Molten", math.ceil(roll(Tune.BURST_MOLTEN) * grow))
	emit(found, "Puffs", math.ceil(roll(Tune.BURST_PUFFS) * grow))
	if isNear(shot.Floor, Tune.RANGE) then
		local blast = kitLayers.PlaceSized(kit, "Blast", grow, shot.Floor + UP * 0.08, UP)
		emit(blast, "Wash", 1)
		emit(blast, "Under", 1)
		emit(blast, "Shock", 1)
		emit(blast, "Scorch", 1)
		emit(blast, "Echo", 1)
		emit(blast, "Dust", roll(Tune.BLAST_DUST))
	end
	local floorY = shot.Floor.Y
	throwBricks(
		blackBricks,
		nil,
		shot.Centre,
		floorY,
		math.ceil(14 * grow),
		NumberRange.new(16, 30),
		NumberRange.new(10, 24)
	)
	throwBricks(debris, CRIMSON, shot.Centre, floorY, 4, NumberRange.new(14, 26), NumberRange.new(10, 22))
end

local function finish(shot: TShot)
	for _, mover in shot.Movers do
		motorParts.Release(parts, mover)
	end
	while #shot.Held > 0 do
		letGoOf(shot, shot.Held[1])
	end
	giveBackLight(shot.Light)
end

-- One frame of a thrown hole; false once it is done.
local function stepShot(shot: TShot, dt: number): boolean
	if shot.Stage == 1 then
		if clock < shot.LandAt then
			fly(shot, dt)
			return true
		end
		shot.Stage = 2
		open(shot)
	end
	if shot.Stage == 2 then
		if clock < shot.CollapseAt then
			holdOpen(shot, dt)
			local lit = math.clamp((clock - shot.LandAt) / 0.3, 0, 1)
			lightOf(shot, Tune.LIGHT_BRIGHTNESS * lit * (0.8 + 0.2 * math.sin(clock * 11)), Tune.LIGHT_RANGE)
			return true
		end
		shot.Stage = 3
	end
	if shot.Stage == 3 then
		if clock < shot.BurstAt then
			local k = (clock - shot.CollapseAt) / Tune.COLLAPSE_SECONDS
			collapse(shot, k, dt)
			lightOf(shot, Tune.LIGHT_BRIGHTNESS * (1 - k), Tune.LIGHT_RANGE)
			return true
		end
		shot.Stage = 4
		burst(shot)
	end
	if clock < shot.EndAt then
		local k = (clock - shot.BurstAt) / Tune.TAIL_SECONDS
		lightOf(shot, Tune.LIGHT_BURST_BRIGHTNESS * (1 - k) ^ 2, Tune.LIGHT_BURST_RANGE)
		return true
	end
	finish(shot)
	return false
end

function eyeBookFx.Step(dt: number)
	if not templates then return end
	clock += dt
	for _, charge in charges do
		stepCharge(charge, dt)
	end
	for i = #eyes, 1, -1 do
		if not stepEye(eyes[i], dt) then table.remove(eyes, i) end
	end
	for i = #shots, 1, -1 do
		if not stepShot(shots[i], dt) then table.remove(shots, i) end
	end
	thrownPieces.Step(pieces)
	kitLayers.EndFrame(kit)
end

return eyeBookFx
