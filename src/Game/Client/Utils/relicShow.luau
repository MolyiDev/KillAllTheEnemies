-- A relic found, drawn in the world (PlanRelics.md section 4, VFX.md 95): its own model thrown up out of where it was
-- found (a chest's mouth), hanging in a shaft of light in its rarity's colour with streams of light climbing round it,
-- a fan of rays out of its middle, pixels orbiting it and a few tiny square sparks drifting up off the mouth, then
-- pulled into its taker, where upgradeFx's rings climb the body. Unseen (glowView), only its flight is drawn.
-- RelicsController plays it and hands the find to the HUD once it lands; `Assets/effects/relic` films it through this
-- module. The rarer the relic, the taller its shaft, the more its streams, rays and orbits and the longer it hangs.
-- Built in code from the house sprites (VFX.md 30): a show's parts are its own, destroyed once it has drained.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local glowView = require(script.Parent.glowView)
local kindMark = require(script.Parent.kindMark)
local itemKinds = require(script.Parent.itemKinds)
local upgradeFx = require(script.Parent.upgradeFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local TData = require(ReplicatedStorage.Types.TData)

type TRelic = TData.TRelic

-- The house look's glowing pixel (Assets/effects/pistol/images.json, VFX.md 30).
local BLOCK_SPRITE = "rbxassetid://89149759592651"
-- A ray's cross-section: soft long edges and a hot filament (Assets/effects/relic/light_ray.png, BCL's).
local RAY_SPRITE = "rbxassetid://127895582027365"
-- Along a ray: whole at its heart, so every ray meets in one bright knot on the relic, and run out before its tip.
local RAY_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.28, 0.06),
	NumberSequenceKeypoint.new(0.62, 0.46),
	NumberSequenceKeypoint.new(1, 1),
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local TAU = 2 * math.pi
local GOLDEN = math.pi * (3 - math.sqrt(5))
local EVENT_SOUNDS = "Events"
local BODY_SOUNDS = "Upgrades"

local Tune = table.freeze({
	-- RISE and the take's seconds (DIP_SECONDS, THROW_SECONDS, HOLD, PULL) add up to RelicsCore.FOUND_AROUND: change
	-- them together (a chest's ward stands until a find lands).
	-- Out of the mouth: thrown HOVER_UP over it over RISE seconds (past it and back), grown from POP_FROM of its size
	-- over POP; spinning SPIN_OUT turns a second, slowing to SPIN_HANG as it hangs. More than one out of one place at
	-- once hang ROOM apart round it.
	HOVER_UP = 4.6,
	-- Picked up off the floor (Play's `quick`): it is already full size, thrown QUICK_UP of HOVER_UP and taken at
	-- QUICK_TAKE of its rise: a hop out of where it lay and straight into its taker.
	QUICK_UP = 0.45,
	QUICK_TAKE = 0.75,
	RISE = 0.55,
	POP = 0.24,
	POP_FROM = 0.15,
	SPIN_OUT = 3.2,
	SPIN_HANG = 0.32,
	SPIN_SLOW = 3.5,
	ROOM = 2.6,
	-- Its kind's mark (kindMark) this far over its top.
	MARK_UP = 0.8,
	-- Hanging: bobbing BOB studs at BOB_HZ, swaying SWAY degrees.
	BOB = 0.22,
	BOB_HZ = 0.85,
	SWAY = 7,
	-- Taken (after BCL's loot collect): it dips DIP studs over DIP_SECONDS, is thrown THROW up over THROW_SECONDS
	-- growing to THROW_GROW, hangs HOLD seconds, then is pulled into its taker over PULL seconds on a curve bowed BOW of
	-- the way up (BOW_MOST at most), shrinking to PULL_SHRINK and spinning PULL_SPIN turns a second.
	DIP = 0.35,
	DIP_SECONDS = 0.08,
	THROW = 1.4,
	THROW_SECONDS = 0.17,
	THROW_GROW = 1.18,
	HOLD = 0.06,
	PULL = 0.42,
	BOW = 0.3,
	BOW_MOST = 7,
	PULL_SHRINK = 0.35,
	PULL_SPIN = 2.6,
	-- It lands this far over its taker's root (the chest).
	TARGET_UP = 0.6,
	-- The shaft: CORE and STROKE wide (a narrow bright line in a wider fainter one of its hue, VFX.md 30), opening
	-- over OPEN seconds from OPEN_AT, breathing BREATH of its width at BREATH_HZ, thinned away over SHUT once taken.
	-- No wider halo round them, as the floor's relics have none (the user's, 2026-12-19: a band of the colour across
	-- the shaft, 2.2 studs wide, read as a plane).
	CORE = 0.2,
	STROKE = 0.75,
	OPEN_AT = 0.06,
	OPEN = 0.8,
	BREATH = 0.14,
	BREATH_HZ = 0.55,
	SHUT = 0.45,
	-- A stream of light up the shaft: WIDE across, LENGTH studs long, climbing CLIMB studs a second on a helix RADIUS
	-- out turning TURN rad a stud, its head stopping at TOP of the shaft's height, the next born GAP later.
	STREAM_WIDE = 0.16,
	STREAM_LENGTH = NumberRange.new(3.5, 6),
	STREAM_CLIMB = NumberRange.new(7, 12),
	STREAM_RADIUS = NumberRange.new(0.6, 1.3),
	STREAM_TURN = NumberRange.new(0.14, 0.34),
	STREAM_TOP = NumberRange.new(0.55, 0.9),
	STREAM_GAP = NumberRange.new(0.1, 0.9),
	-- The fan of rays out of its middle (after BCL's Rays): each WIDE across (rolled squared: most thin), CLEAR plus
	-- LENGTH long, whole at its heart so they meet in one knot on the relic (started CLEAR off it, they left a ring of
	-- bars pointing at nothing), living LIFE seconds (growing over its first third,
	-- closing over its last), the fan turning SPIN degrees a second. It blooms to 1 as the relic stops and settles to IDLE over SETTLE;
	-- taken, it is pulled in over PULL_IN.
	RAY_WIDE = NumberRange.new(0.2, 0.8),
	RAY_LENGTH = NumberRange.new(3, 6.5),
	RAY_CLEAR = 0.9,
	RAY_LIFE = NumberRange.new(0.9, 1.6),
	RAY_SPIN = 30,
	RAY_IDLE = 0.75,
	RAY_SETTLE = 1.2,
	RAY_PULL_IN = 0.2,
	-- Its pixels in orbit: ORBIT_PIXEL across, ORBIT_RADIUS out on circles tilted ORBIT_TILT degrees, ORBIT_TURNS a
	-- second; drawn in as it is taken over ORBIT_IN.
	ORBIT_PIXEL = 0.42,
	ORBIT_RADIUS = 1.9,
	ORBIT_TILT = NumberRange.new(25, 70),
	ORBIT_TURNS = NumberRange.new(0.8, 1.3),
	ORBIT_IN = 0.25,
	-- A few tiny square sparks drifting up off a patch SPARK_GROUND wide round the mouth (BCL's GroundGlow): SPARKS a
	-- second plus SPARKS_PER_RARITY a rarity over the first, SPARK across at most, rising SPARK_SPEED for SPARK_LIFE.
	SPARKS = 1.2,
	SPARKS_PER_RARITY = 0.3,
	SPARK = 0.16,
	SPARK_SPEED = NumberRange.new(0.8, 2),
	SPARK_LIFE = NumberRange.new(1, 2),
	SPARK_GROUND = 2.3,
	-- Its light: a flash of FLASH as it stops, settling to GLOW (VFX.md 86), RANGE wide. Its painted glow flares to
	-- EMISSIVE_FLASH and settles to EMISSIVE.
	FLASH = 0.8,
	GLOW = 0.35,
	RANGE = 16,
	LIGHT_DECAY = 3,
	EMISSIVE_FLASH = 3,
	EMISSIVE = 1.2,
	-- After it lands, its parts stay this long for the last of its pixels and its trail to drain.
	LINGER = 1.6,
	-- A relic with no model in the place: a glowing cube this big.
	STAND_IN = 1.2,
})
-- It stops at the top (its throw out past its spot is mostly spent): the reveal.
local REVEAL_AT = Tune.RISE * 0.7
-- How long a find hangs, by rarity: shared with the server, whose chest's ward stands until it lands.
local HANG = RelicsCore.FOUND_HANG

-- By rarity: how long it hangs, its shaft's height, and how many streams, rays at once, orbiting pixels and rising
-- pixels a second it has; SWELL grows its rays and bursts.
type TGrade =
	{ Hang: number, Tall: number, Streams: number, Rays: number, Orbits: number, Rising: number, Swell: number }
local GRADES: { [number]: TGrade } = table.freeze({
	[ERarities.Common] = table.freeze({
		Hang = HANG[ERarities.Common],
		Tall = 14,
		Streams = 2,
		Rays = 7,
		Orbits = 2,
		Rising = 5,
		Swell = 1,
	}),
	[ERarities.Uncommon] = table.freeze({
		Hang = HANG[ERarities.Uncommon],
		Tall = 18,
		Streams = 2,
		Rays = 8,
		Orbits = 3,
		Rising = 6,
		Swell = 1.1,
	}),
	[ERarities.Rare] = table.freeze({
		Hang = HANG[ERarities.Rare],
		Tall = 24,
		Streams = 3,
		Rays = 10,
		Orbits = 3,
		Rising = 8,
		Swell = 1.2,
	}),
	[ERarities.Epic] = table.freeze({
		Hang = HANG[ERarities.Epic],
		Tall = 32,
		Streams = 3,
		Rays = 12,
		Orbits = 4,
		Rising = 10,
		Swell = 1.35,
	}),
	[ERarities.Legendary] = table.freeze({
		Hang = HANG[ERarities.Legendary],
		Tall = 42,
		Streams = 4,
		Rays = 14,
		Orbits = 5,
		Rising = 13,
		Swell = 1.5,
	}),
	[ERarities.Mythic] = table.freeze({
		Hang = HANG[ERarities.Mythic],
		Tall = 50,
		Streams = 5,
		Rays = 16,
		Orbits = 6,
		Rising = 16,
		Swell = 1.65,
	}),
})

-- A stream's head and tail and where it is along its life.
type TStream = {
	Beam: Beam,
	Head: Attachment,
	Tail: Attachment,
	Bearing: number,
	Turn: number,
	Radius: number,
	Length: number,
	Climb: number,
	Top: number,
	Height: number,
	Wait: number,
}

-- A ray of the fan; Reach and Lit are its length and Brightness as last written.
type TRay = {
	Beam: Beam,
	Tip: Attachment,
	Base: Attachment,
	Bearing: number,
	Length: number,
	Life: number,
	Age: number,
	Reach: number,
	Lit: number,
}

-- A pixel in orbit; Size and IsOut as last written.
type TOrbit = { Part: Part, Trail: Trail, Axis: CFrame, Turns: number, Phase: number, Size: number, IsOut: boolean }

-- A find that rides what it came out of (the Mythic Chest, flying with its buyer): its mouth and the place it hangs
-- at (each find of one chest a slot of its own) on `Frame` as it is now, until it is taken; nil once that is gone.
-- `Base` is where its shaft stands, under its place (the floor, or the top of what it rides: nil, HOVER_UP under it).
-- IsTaken is set as its pull starts.
export type TRide = {
	Frame: () -> CFrame?,
	Mouth: Vector3,
	Slot: Vector3,
	Base: (() -> Vector3?)?,
	IsTaken: boolean,
}

-- One find in the world. What it writes every frame is kept as last written (the ...Shown fields): an Instance's
-- property read is an engine call (performance/15), a table's is not.
type TShow = {
	Rarity: number,
	Grade: TGrade,
	Color: Color3,
	Bright: Color3,
	Target: () -> BasePart?,
	OnArrived: () -> (),
	From: Vector3,
	Hover: Vector3,
	Ride: TRide?,
	-- The share of its size it is thrown from (POP_FROM, or 1 for one picked up off the floor).
	PopFrom: number,
	Age: number,
	-- When it is taken (its hang over), and when it landed (nil until then).
	TakeAt: number,
	LandedAt: number?,
	-- Its last taker's place, for one whose body went.
	LastTarget: Vector3?,
	Yaw: number,
	At: Vector3,
	Scale: number,
	ScaleShown: number,
	Body: BasePart,
	BodySize: Vector3,
	-- What it is, over it from its reveal until it is taken (kindMark).
	Mark: kindMark.TMark,
	Appearance: SurfaceAppearance?,
	Emissive: number,
	EmissiveShown: number,
	Trail: Trail,
	Holder: Part,
	Foot: Part,
	Top: Attachment,
	TopShown: number,
	-- How far its shaft's foot stands under HOVER_UP below its place (a ride's Base), as last written.
	Drop: number,
	Shaft: { Beam },
	ShaftWide: { number },
	ShaftShown: number,
	Streams: { TStream },
	Rays: { TRay },
	RaysBorn: number,
	Orbits: { TOrbit },
	Light: PointLight,
	-- Its light's strength as it eases, and as last written.
	LightLevel: number,
	LightShown: number,
	-- Its size against a find's own (a shine seen from close by: NewShine).
	Fit: number,
	-- How bright its rays burn at their most.
	RayLight: number,
	Bursts: { [string]: ParticleEmitter },
	Rising: ParticleEmitter,
	Twinkle: ParticleEmitter,
	Sparks: ParticleEmitter,
	-- Whether the camera sees it (glowView), and whether its rising, twinkling pixels and sparks are on as last written:
	-- only while it hangs revealed and seen. Unseen, nothing of it is born or written but its own flight.
	IsSeen: boolean,
	IsLive: boolean,
	HasRevealed: boolean,
	HasPulled: boolean,
}

local relicShow = {}

local folder: Folder? = nil
local shows: { TShow } = {}
local random = Random.new()
local particles = scaledEmitters.New()

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function roll(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function easeOut(t: number): number
	local u = 1 - math.clamp(t, 0, 1)
	return 1 - u * u * u
end

local function outBack(t: number): number
	local c = 1.70158
	local u = math.clamp(t, 0, 1) - 1
	return 1 + (c + 1) * u * u * u + c * u * u
end

local function smoothstep(t: number): number
	local u = math.clamp(t, 0, 1)
	return u * u * (3 - 2 * u)
end

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "RelicShows"
	made.Parent = Workspace
	folder = made
	return made
end

local function newPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function newEmitter(name: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = BLOCK_SPRITE
	voxels.Dress(emitter)
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

local function newBeam(name: string, a: Attachment, b: Attachment, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = 1
	beam.Parent = parent
	return beam
end

-- Its model: the MeshPart of ReplicatedStorage.Models.Relics named by its ModelName, or a glowing cube.
-- Anchored and out of every query, in `parent`.
local function bodyOf(relic: TRelic, color: Color3, parent: Instance): BasePart
	local models = ReplicatedStorage:FindFirstChild("Models")
	local relics = if models then models:FindFirstChild("Relics") else nil
	local found = if relics then relics:FindFirstChild(relic.ModelName) else nil
	local body: BasePart
	if found and found:IsA("BasePart") then
		body = found:Clone()
	else
		local cube = newPart("Relic", Vector3.one * Tune.STAND_IN, parent)
		cube.Transparency = 0
		cube.Material = Enum.Material.Neon
		cube.Color = color
		body = cube
	end
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = parent
	return body
end

-- `relic`'s own model as a show draws it (relicDrops' relic lying on the floor is the same body).
function relicShow.Body(relic: TRelic, color: Color3, parent: Instance): BasePart
	return bodyOf(relic, color, parent)
end

-- The bursts out of its middle (VFX.md 30's layers in its rarity's ramp): the white-hot heart, the first frame's bars
-- and pixels thrown every way that swell, hang and pop.
local function buildBursts(show: TShow, holder: Part)
	local color, bright = show.Color, show.Bright
	local deep = color:Lerp(Color3.new(0, 0, 0), 0.45)
	local fit = show.Fit
	local swell = show.Grade.Swell * fit

	local core = newEmitter("Core", holder)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 4.5 * swell, 1, 0 })
	core.Color = colors(WHITE, bright, color)
	core.LightEmission = 1
	core.Brightness = 2
	show.Bursts.Core = core

	local bars = newEmitter("Bars", holder)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Lifetime = NumberRange.new(0.05, 0.08)
	bars.Speed = NumberRange.new(80, 130)
	bars.Drag = 14
	bars.Size = numbers({ 0, 1.2 * swell, 1, 0.8 })
	bars.Color = colors(WHITE, bright, color)
	bars.LightEmission = 1
	bars.Brightness = 2
	show.Bursts.Bars = bars

	local pixels = newEmitter("Pixels", holder)
	pixels.Lifetime = NumberRange.new(0.35, 0.75)
	pixels.Speed = NumberRange.new(9 * fit, 20 * fit)
	pixels.Drag = 5
	pixels.Acceleration = Vector3.new(0, 3, 0)
	pixels.Size = numbers({ 0, 0.5 * fit, 0.25, fit, 0.7, 0.8 * fit, 1, 0 })
	pixels.Color = colors(bright, color, deep)
	pixels.LightEmission = 0.5
	pixels.Brightness = 1.4
	show.Bursts.Pixels = pixels
end

local function emit(show: TShow, layer: string, count: number)
	fxBudget.Emit(show.Bursts[layer], count, show.At)
end

-- One stream born again at the shaft's foot.
local function rebirth(stream: TStream)
	stream.Bearing = random:NextNumber(0, TAU)
	stream.Turn = roll(Tune.STREAM_TURN) * (if random:NextInteger(0, 1) == 0 then -1 else 1)
	stream.Radius = roll(Tune.STREAM_RADIUS)
	stream.Length = roll(Tune.STREAM_LENGTH)
	stream.Climb = roll(Tune.STREAM_CLIMB)
	stream.Top = roll(Tune.STREAM_TOP)
	stream.Height = 0
end

-- The shaft out of its foot, its streams and its rising pixels (after BCL's GroundGlow).
local function buildShaft(show: TShow, foot: Part)
	local color, bright = show.Color, show.Bright
	local base = Instance.new("Attachment")
	base.Name = "Base"
	base.Parent = foot
	local top = Instance.new("Attachment")
	top.Name = "Top"
	top.Parent = foot
	show.Top = top

	-- A narrow bright core in a stroke of its hue: one hue, soft by its layers. The stroke is paint, not light (BCL's
	-- GroundGlow): added light over a bright sky goes white and the rarity is lost (VFX.md 30).
	local stroke = newBeam("Stroke", base, top, foot)
	stroke.Color = ColorSequence.new(color)
	stroke.LightEmission = 0
	stroke.Transparency = numbers({ 0, 0.05, 0.55, 0.35, 1, 1 })
	stroke.ZOffset = 0.05
	local core = newBeam("Core", base, top, foot)
	core.Color = ColorSequence.new(bright)
	core.Transparency = numbers({ 0, 0, 0.5, 0.25, 1, 1 })
	core.ZOffset = 0.1
	show.Shaft = { stroke, core }
	show.ShaftWide = { Tune.STROKE, Tune.CORE }
	for _, beam in show.Shaft do
		beam.Width0, beam.Width1 = 0, 0
	end

	for index = 1, show.Grade.Streams do
		local head = Instance.new("Attachment")
		head.Parent = foot
		local tail = Instance.new("Attachment")
		tail.Parent = foot
		local beam = newBeam(`Stream{index}`, tail, head, foot)
		beam.Segments = 16
		beam.Width0, beam.Width1 = Tune.STREAM_WIDE, Tune.STREAM_WIDE
		beam.Color = ColorSequence.new(bright)
		beam.Transparency = numbers({ 0, 1, 0.3, 0.2, 0.7, 0.2, 1, 1 })
		beam.ZOffset = 0.15
		beam.Enabled = false
		local stream: TStream = {
			Beam = beam,
			Head = head,
			Tail = tail,
			Bearing = 0,
			Turn = 0,
			Radius = 0,
			Length = 0,
			Climb = 0,
			Top = 0,
			Height = 0,
			-- The first ones climb out one after the other as the shaft opens.
			Wait = Tune.OPEN_AT + (index - 1) * 0.18,
		}
		rebirth(stream)
		table.insert(show.Streams, stream)
	end

	-- Pixels climbing the shaft off its foot: they swell, hang and pop.
	local rising = newEmitter("Rising", foot)
	rising.EmissionDirection = Enum.NormalId.Top
	rising.SpreadAngle = Vector2.new(6, 6)
	rising.Lifetime = NumberRange.new(0.9, 1.6)
	rising.Speed = NumberRange.new(4, 10)
	rising.Size = numbers({ 0, 0, 0.15, 0.42, 0.7, 0.32, 1, 0 })
	rising.Color = colors(bright, color)
	rising.LightEmission = 1
	rising.Brightness = 1.6
	rising.Rate = show.Grade.Rising * fxBudget.Scale()
	show.Rising = rising

	-- An emitter sends from anywhere in its part's box, so the patch they come off is a flat part round the mouth.
	local ground = newPart("SparkGround", Vector3.new(Tune.SPARK_GROUND, 0.05, Tune.SPARK_GROUND), foot)
	ground.CFrame = foot.CFrame
	local sparks = newEmitter("Sparks", ground)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(6, 6)
	sparks.Lifetime = Tune.SPARK_LIFE
	sparks.Speed = Tune.SPARK_SPEED
	sparks.Size = numbers({ 0, 0, 0.2, Tune.SPARK, 1, 0 })
	sparks.Color = colors(bright, color)
	sparks.LightEmission = 1
	sparks.Brightness = 2
	sparks.Rate = (Tune.SPARKS + Tune.SPARKS_PER_RARITY * (show.Rarity - 1)) * fxBudget.Scale()
	show.Sparks = sparks
end

-- A stream's head and tail on its helix `height` up (BCL's GroundGlow: the bezier's handles a third of the arc each,
-- each end's right along the helix, so the curve traces it).
local function placeStream(stream: TStream, attachment: Attachment, height: number)
	local bearing = stream.Bearing + stream.Turn * height
	local radial = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
	local round = stream.Radius * stream.Turn
	local tangent = Vector3.new(-radial.Z * round, 1, radial.X * round).Unit
	attachment.CFrame = CFrame.fromMatrix(radial * stream.Radius + UP * height, tangent, radial)
end

local function stepStream(stream: TStream, tall: number, dt: number, isShut: boolean, canBear: boolean)
	local beam = stream.Beam
	-- Gone with the shaft once it has half thinned, never reborn.
	if isShut then
		if beam.Enabled then beam.Enabled = false end
		return
	end
	if stream.Wait > 0 then
		stream.Wait -= dt
		if stream.Wait > 0 then return end
	end
	-- None is born while the show is unseen: it asks again after the longest gap. One in the air climbs on.
	if stream.Height == 0 and not canBear then
		stream.Wait = Tune.STREAM_GAP.Max
		return
	end
	stream.Height += stream.Climb * dt
	local headAt = math.min(stream.Height, tall * stream.Top)
	local tailAt = stream.Height - stream.Length
	if tailAt >= headAt then
		beam.Enabled = false
		rebirth(stream)
		stream.Wait = roll(Tune.STREAM_GAP)
		return
	end
	tailAt = math.max(tailAt, 0)
	placeStream(stream, stream.Head, headAt)
	placeStream(stream, stream.Tail, tailAt)
	local handle = (headAt - tailAt) * math.sqrt(1 + (stream.Radius * stream.Turn) ^ 2) / 3
	beam.CurveSize0 = handle
	beam.CurveSize1 = -handle
	if not beam.Enabled then beam.Enabled = true end
end

-- The fan of rays behind it, on its holder (turned to face the eye each frame).
local function buildRays(show: TShow, holder: Part)
	local color = show.Color
	local sequence = colors(color:Lerp(WHITE, 0.3), color)
	local count = show.Grade.Rays
	for index = 1, count do
		-- Its base stays at the holder's heart, the relic's own middle: set back along an eye read here, the fan's heart
		-- drew off the relic wherever that eye was not the one drawing (a camera moved later in the frame, a film's). Nor
		-- set back by ZOffset, which moves a beam along the camera's view axis, so off the middle of the screen the fan's
		-- heart slid toward the middle, off its relic (the user's, 2026-12-19). The relic's own body hides it behind it.
		local base = Instance.new("Attachment")
		base.Parent = holder
		local tip = Instance.new("Attachment")
		tip.Parent = holder
		local beam = newBeam(`Ray{index}`, base, tip, holder)
		local wide = Tune.RAY_WIDE.Min + (Tune.RAY_WIDE.Max - Tune.RAY_WIDE.Min) * random:NextNumber() ^ 2
		wide *= show.Fit
		beam.Width0, beam.Width1 = wide, wide
		beam.Color = sequence
		beam.LightEmission = 0.5
		beam.Texture = RAY_SPRITE
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.Transparency = RAY_FADE
		beam.Brightness = 0
		local life = roll(Tune.RAY_LIFE)
		table.insert(show.Rays, {
			Beam = beam,
			Base = base,
			Tip = tip,
			Bearing = index * GOLDEN,
			Length = roll(Tune.RAY_LENGTH) * show.Grade.Swell,
			Life = life,
			-- Spread through their lives, so the fan never pulses as one.
			Age = -index / count * life,
			Reach = 0,
			Lit = 0,
		})
	end
	show.RaysBorn = count
end

-- `level` 0 to 1 is how far the fan is open; `pullIn` 1 to 0 draws every ray back into its middle.
local function stepRays(show: TShow, dt: number, level: number, pullIn: number)
	for _, ray in show.Rays do
		ray.Age += dt
		if ray.Age >= ray.Life then
			-- Born again on the next golden step, so no two lives fall on one bearing.
			show.RaysBorn += 1
			ray.Age -= ray.Life
			ray.Bearing = show.RaysBorn * GOLDEN
			ray.Length = roll(Tune.RAY_LENGTH) * show.Grade.Swell
			-- Its new bearing is written whatever its reach.
			ray.Reach = -1
		end
		local t = math.max(ray.Age, 0) / ray.Life
		local grow = if t < 0.33 then easeOut(t / 0.33) elseif t < 0.66 then 1 else 1 - smoothstep((t - 0.66) / 0.34)
		local lit = if ray.Age < 0 then 0 elseif t < 0.22 then t / 0.22 elseif t < 0.5 then 1 else 1 - (t - 0.5) / 0.5
		-- In hundredths of a stud: still, it is not written again.
		local reach = math.round((Tune.RAY_CLEAR + ray.Length) * show.Fit * grow * level * pullIn * 100) / 100
		if reach ~= ray.Reach then
			ray.Reach = reach
			local out = Vector3.new(math.cos(ray.Bearing), math.sin(ray.Bearing), 0)
			ray.Tip.Position = out * reach
		end
		local brightness = math.round(show.RayLight * lit * level * 10) / 10
		if brightness ~= ray.Lit then
			ray.Lit = brightness
			ray.Beam.Brightness = brightness
		end
	end
end

-- Its pixels in orbit: Neon squares never turned (VFX.md 30), each on its own tilted circle with a short streak.
local function buildOrbits(show: TShow, parent: Instance)
	local count = show.Grade.Orbits
	for index = 1, count do
		local part = newPart(`Orbit{index}`, Vector3.one * Tune.ORBIT_PIXEL, parent)
		part.Transparency = 0
		part.Material = Enum.Material.Neon
		part.Color = show.Bright
		part.CFrame = CFrame.new(show.From)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position = Vector3.new(0, Tune.ORBIT_PIXEL / 2, 0)
		b.Position = Vector3.new(0, -Tune.ORBIT_PIXEL / 2, 0)
		a.Parent, b.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Lifetime = 0.22
		trail.MinLength = 0.05
		trail.LightEmission = 1
		trail.Brightness = 1.4
		trail.Color = ColorSequence.new(show.Color)
		trail.Transparency = numbers({ 0, 0.25, 1, 1 })
		trail.WidthScale = numbers({ 0, 1, 1, 0 })
		trail.Enabled = false
		trail.Parent = part
		local tilt = math.rad(roll(Tune.ORBIT_TILT))
		local axis = CFrame.Angles(0, index / count * TAU, 0) * CFrame.Angles(tilt, 0, 0)
		table.insert(show.Orbits, {
			Part = part,
			Trail = trail,
			Axis = axis,
			Turns = roll(Tune.ORBIT_TURNS) * (if index % 2 == 0 then -1 else 1),
			Phase = index / count * TAU,
			Size = Tune.ORBIT_PIXEL,
			IsOut = false,
		})
	end
end

-- `out` 0 to 1 is how far out its pixels have flown: they swing out as it stops, and in as it is taken.
local function stepOrbits(show: TShow, out: number)
	local radius = Tune.ORBIT_RADIUS * show.Fit * out
	local isOut = out > 0.02
	for _, orbit in show.Orbits do
		local angle = orbit.Phase + show.Age * orbit.Turns * TAU
		local offset = orbit.Axis:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius)
		orbit.Part.CFrame = CFrame.new(show.At + offset)
		local size = math.round(Tune.ORBIT_PIXEL * show.Fit * math.clamp(out * 1.5, 0, 1) * 100) / 100
		if size ~= orbit.Size then
			orbit.Size = size
			orbit.Part.Size = Vector3.one * size
		end
		if isOut ~= orbit.IsOut then
			orbit.IsOut = isOut
			orbit.Trail.Enabled = isOut
		end
	end
end

-- The streak a find leaves as it is pulled in (or a thing of another's as it is thrown), off until it is, `reach` studs
-- either side of its middle: its own colour all along (a white head burns a swoosh near the camera).
function relicShow.Streak(body: BasePart, color: Color3, reach: number): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position = Vector3.new(0, reach, 0)
	b.Position = Vector3.new(0, -reach, 0)
	a.Parent, b.Parent = body, body
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = 0.18
	trail.MinLength = 0.1
	trail.LightEmission = 0.8
	trail.Brightness = 1.2
	trail.Color = colors(color:Lerp(WHITE, 0.35), color)
	trail.Transparency = numbers({ 0, 0.15, 1, 1 })
	trail.WidthScale = numbers({ 0, 1, 1, 0.2 })
	trail.Enabled = false
	trail.Parent = body
	return trail
end

-- Plays the find of `relic`, drawn in `color` (its rarity's), out of `from` (a chest's mouth), taken by the body whose
-- root `target` gives (nil while it has none: it flies to where it was last, or lands where it was thrown). `onArrived`
-- runs as it lands. `quick`: it is picked up off the floor, where it lay full size, so it hops out and is taken at once.
-- `ride`: it comes out of and hangs on something moving, at a place of its own there.
function relicShow.Play(
	relic: TRelic,
	color: Color3,
	from: Vector3,
	target: () -> BasePart?,
	onArrived: () -> (),
	quick: boolean?,
	ride: TRide?
)
	local parent = folderOf()
	relicShow.PlayBody(relic.Rarity, bodyOf(relic, color, parent), color, from, target, onArrived, quick, ride, "Relic")
end

-- As Play, for a find that is not a relic (the Mythic Chest's ability): `body` (anchored, out of every query; the show's
-- from now on, destroyed with it), at `rarity`'s grade.
function relicShow.PlayBody(
	rarity: number,
	body: BasePart,
	color: Color3,
	from: Vector3,
	target: () -> BasePart?,
	onArrived: () -> (),
	quick: boolean?,
	ride: TRide?,
	kind: itemKinds.TKind?
)
	local grade = GRADES[rarity] or GRADES[ERarities.Common]
	local popFrom = if quick then 1 else Tune.POP_FROM
	local parent = folderOf()
	body.Parent = parent

	-- Another out of the same place at once hangs beside it, round the ring (a ride has a place of its own).
	local near = 0
	for _, other in shows do
		if not ride and not other.LandedAt and (other.From - from).Magnitude < 4 then
			near += 1
		end
	end
	local aside = if near > 0
		then Vector3.new(math.cos(near * 2.4), 0, math.sin(near * 2.4)) * Tune.ROOM
		else Vector3.zero
	local rideFrame = if ride then ride.Frame() else nil
	if ride and rideFrame then from = rideFrame * ride.Mouth end
	local hover = if ride and rideFrame
		then rideFrame * ride.Slot
		else from + UP * Tune.HOVER_UP * (if quick then Tune.QUICK_UP else 1) + aside

	-- Small: the bursts are born in its box.
	local holder = newPart("Holder", Vector3.one * 0.2, parent)
	holder.CFrame = CFrame.new(from)
	local foot = newPart("Foot", Vector3.new(1.6, 0.1, 1.6), parent)
	foot.CFrame = CFrame.new(from)
	if ride then foot.CFrame = CFrame.new(hover - UP * Tune.HOVER_UP) end
	local appearance = body:FindFirstChildWhichIsA("SurfaceAppearance")

	local bright = color:Lerp(WHITE, 0.55)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = Tune.RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = holder

	local trail = relicShow.Streak(body, color, 0.4)

	-- Pixels winking off it as it hangs.
	local twinkle = newEmitter("Twinkle", body)
	twinkle.Lifetime = NumberRange.new(0.35, 0.7)
	twinkle.Speed = NumberRange.new(0.5, 1.8)
	twinkle.Size = numbers({ 0, 0, 0.3, 0.38, 1, 0 })
	twinkle.Color = colors(WHITE, bright, color)
	twinkle.LightEmission = 1
	twinkle.Brightness = 1.8
	twinkle.Rate = (3 + grade.Rising * 0.4) * fxBudget.Scale()

	local show: TShow = {
		Rarity = rarity,
		Grade = grade,
		Color = color,
		Bright = bright,
		Target = target,
		OnArrived = onArrived,
		From = from,
		Hover = hover,
		Ride = ride,
		PopFrom = popFrom,
		Age = 0,
		TakeAt = if quick then Tune.RISE * Tune.QUICK_TAKE else Tune.RISE + grade.Hang,
		LandedAt = nil,
		LastTarget = nil,
		Yaw = random:NextNumber(0, TAU),
		At = from,
		Scale = popFrom,
		ScaleShown = popFrom,
		Body = body,
		BodySize = body.Size,
		Mark = kindMark.New(kind or "Relic", body, body.Size.Y / 2 + Tune.MARK_UP),
		Appearance = appearance,
		Emissive = if appearance then appearance.EmissiveStrength else 0,
		EmissiveShown = if appearance then appearance.EmissiveStrength else 0,
		Trail = trail,
		Holder = holder,
		Foot = foot,
		Top = nil :: any,
		TopShown = 0,
		Drop = 0,
		Shaft = {},
		ShaftWide = {},
		ShaftShown = 0,
		Streams = {},
		Rays = {},
		RaysBorn = 0,
		Orbits = {},
		Light = light,
		LightLevel = 0,
		LightShown = 0,
		Fit = 1,
		RayLight = 3,
		Bursts = {},
		Rising = nil :: any,
		Twinkle = twinkle,
		Sparks = nil :: any,
		IsSeen = true,
		IsLive = false,
		HasRevealed = false,
		HasPulled = false,
	}
	buildBursts(show, holder)
	buildShaft(show, foot)
	buildRays(show, holder)
	buildOrbits(show, parent)
	body.Size = show.BodySize * popFrom
	body.CFrame = CFrame.new(from)

	-- Out of the mouth: a white-hot blink and a handful of pixels in its colour.
	emit(show, "Core", 1)
	emit(show, "Pixels", math.round(8 * grade.Swell))
	table.insert(shows, show)
end

-- Its parts and emitters gone.
local function destroyShow(show: TShow)
	for _, emitter in show.Bursts do
		scaledEmitters.Remove(particles, emitter)
	end
	scaledEmitters.Remove(particles, show.Rising)
	scaledEmitters.Remove(particles, show.Twinkle)
	scaledEmitters.Remove(particles, show.Sparks)
	show.Holder:Destroy()
	show.Foot:Destroy()
	kindMark.Destroy(show.Mark)
	show.Body:Destroy()
	for _, orbit in show.Orbits do
		orbit.Part:Destroy()
	end
end

-- Where the show's taker is now (its root's chest), remembered for one whose body goes.
local function targetOf(show: TShow): Vector3?
	local root = show.Target()
	if root and root.Parent then show.LastTarget = root.Position + UP * Tune.TARGET_UP end
	return show.LastTarget
end

-- Its rising and twinkling pixels and sparks on while it hangs revealed and seen, written only on a change.
local function setLive(show: TShow)
	local isLive = show.HasRevealed and not show.HasPulled and show.IsSeen
	if isLive == show.IsLive then return end
	show.IsLive = isLive
	show.Rising.Enabled = isLive
	show.Twinkle.Enabled = isLive
	show.Sparks.Enabled = isLive
end

-- It lands: the taken look on its taker's body (rings up it and a halo), a burst where it went in, and the HUD told.
local function land(show: TShow)
	show.LandedAt = show.Age
	show.Body.Transparency = 1
	show.Trail.Enabled = false
	show.Twinkle.Enabled = false
	show.Light.Brightness = 0
	emit(show, "Core", 1)
	emit(show, "Pixels", math.round(10 * show.Grade.Swell))
	local root = show.Target()
	if root and root.Parent then
		upgradeFx.Cast(root, show.Rarity)
		SoundsCore.PlayNamedOnPart(BODY_SOUNDS, "LevelUp", root)
	end
	task.spawn(show.OnArrived)
end

-- Where it is and how big while it is taken, `t` seconds after its hang ended: the dip, the throw, the hold and the
-- pull along its bowed curve. True once it has reached its taker.
local function takenAt(show: TShow, t: number): (Vector3, number, boolean)
	local hover = show.Hover
	if t < Tune.DIP_SECONDS then
		local p = smoothstep(t / Tune.DIP_SECONDS)
		return hover - UP * Tune.DIP * p, 1 - 0.12 * p, false
	end
	t -= Tune.DIP_SECONDS
	local low = hover - UP * Tune.DIP
	local high = hover + UP * Tune.THROW
	if t < Tune.THROW_SECONDS then
		local p = easeOut(t / Tune.THROW_SECONDS)
		return low:Lerp(high, p), 0.88 + (Tune.THROW_GROW - 0.88) * p, false
	end
	t -= Tune.THROW_SECONDS
	if t < Tune.HOLD then return high, Tune.THROW_GROW, false end
	t -= Tune.HOLD

	local to = targetOf(show) or high
	local p = math.clamp(t / Tune.PULL, 0, 1)
	-- Faster as it goes: drawn in, never slid.
	local u = p * p * (1.6 - 0.6 * p)
	local bow = math.min((to - high).Magnitude * Tune.BOW, Tune.BOW_MOST)
	local over = high:Lerp(to, 0.5) + UP * bow
	local at = high:Lerp(over, u):Lerp(over:Lerp(to, u), u)
	return at, Tune.THROW_GROW + (Tune.PULL_SHRINK - Tune.THROW_GROW) * u, p >= 1
end

local function stepShow(show: TShow, dt: number, view: glowView.TView): boolean
	show.Age += dt
	local age = show.Age
	-- Riding: its mouth, its place and its shaft's foot where they are on what it rides now.
	local ride = show.Ride
	local rideFrame = if ride and not show.LandedAt then ride.Frame() else nil
	if ride and rideFrame then
		show.From = rideFrame * ride.Mouth
		show.Hover = rideFrame * ride.Slot
		local under = show.Hover - UP * Tune.HOVER_UP
		local base = if ride.Base then ride.Base() else nil
		-- Never stood over its place: its shaft always rises through it.
		show.Drop = if base then math.max(under.Y - base.Y, -Tune.HOVER_UP + 0.5) else 0
		show.Foot.CFrame = CFrame.new(under - UP * show.Drop)
	end
	local grade = show.Grade
	local isSeen = glowView.IsSeen(view, show.Hover)
	if isSeen ~= show.IsSeen then
		show.IsSeen = isSeen
		setLive(show)
	end

	-- Landed, it only waits for its last pixels and trail to drain, then goes.
	local landedAt = show.LandedAt
	if landedAt then
		if age - landedAt < Tune.LINGER then return true end
		destroyShow(show)
		return false
	end

	-- Its place, size and turn.
	local takenFor = age - show.TakeAt
	local isTaken = takenFor >= 0
	local at, scale, hasArrived
	if isTaken then
		at, scale, hasArrived = takenAt(show, takenFor)
	else
		local p = outBack(age / Tune.RISE)
		local bob = Tune.BOB * math.sin(math.max(age - Tune.RISE, 0) * Tune.BOB_HZ * TAU)
		at = show.From:Lerp(show.Hover, p) + UP * bob
		scale = show.PopFrom + (1 - show.PopFrom) * outBack(age / Tune.POP)
		hasArrived = false
	end
	local spin = if isTaken
		then Tune.PULL_SPIN
		else Tune.SPIN_HANG + (Tune.SPIN_OUT - Tune.SPIN_HANG) * math.exp(-Tune.SPIN_SLOW * age)
	show.Yaw += spin * TAU * dt
	show.At, show.Scale = at, scale
	local sway = math.rad(Tune.SWAY) * math.sin(age * 1.3)
	show.Body.CFrame = CFrame.new(at) * CFrame.Angles(0, show.Yaw, 0) * CFrame.Angles(sway * 0.6, 0, sway)
	local shownScale = math.round(scale * 200) / 200
	if shownScale ~= show.ScaleShown then
		show.ScaleShown = shownScale
		show.Body.Size = show.BodySize * shownScale
	end
	-- The fan faces the eye from behind it. Its flight is always drawn (it lands on its taker); unseen, nothing round it
	-- is written.
	if isSeen then
		show.Holder.CFrame = CFrame.lookAt(at, view.Eye) * CFrame.Angles(0, 0, math.rad(Tune.RAY_SPIN * age))
	end
	if hasArrived then
		land(show)
		return true
	end

	-- It stops at the top: the reveal.
	if not show.HasRevealed and age >= REVEAL_AT then
		show.HasRevealed = true
		emit(show, "Core", 1)
		emit(show, "Bars", math.round(5 + 2 * grade.Swell))
		emit(show, "Pixels", math.round(12 * grade.Swell))
		show.LightLevel = Tune.FLASH
		show.Emissive = Tune.EMISSIVE_FLASH
		setLive(show)
		kindMark.Show(show.Mark, age)
		SoundsCore.PlayWorldNamed(EVENT_SOUNDS, "HuntReveal", at)
	end
	-- Taken: the shaft, the streams and the twinkles stop, and it is thrown.
	if isTaken and not show.HasPulled then
		show.HasPulled = true
		if ride then ride.IsTaken = true end
		setLive(show)
		kindMark.Hide(show.Mark, age)
		show.Trail:Clear()
		show.Trail.Enabled = true
		show.LightLevel = Tune.FLASH * 0.8
		show.Emissive = Tune.EMISSIVE_FLASH
		SoundsCore.PlayWorldNamed(EVENT_SOUNDS, "PodCardFly", at)
	end

	-- The shaft: opening, breathing, thinned away once taken.
	local open = smoothstep((age - Tune.OPEN_AT) / Tune.OPEN)
	local shut = if isTaken then 1 - smoothstep(takenFor / Tune.SHUT) else 1
	local tall = grade.Tall * (1 - (1 - open) ^ 2)
	-- Its top where it would stand from its own foot, however far down a ride's Base takes the foot.
	local topY = math.round((tall + show.Drop) * 20) / 20
	if topY ~= show.TopShown then
		show.TopShown = topY
		show.Top.Position = Vector3.new(0, topY, 0)
	end
	-- Its layers' widths as a share of their own, in hundredths.
	local share = math.round(open * shut * (1 + Tune.BREATH * math.sin(age * Tune.BREATH_HZ * TAU)) * 100) / 100
	if isSeen and share ~= show.ShaftShown then
		show.ShaftShown = share
		for index, beam in show.Shaft do
			local wide = show.ShaftWide[index] * share
			beam.Width0, beam.Width1 = wide, wide
		end
	end
	for _, stream in show.Streams do
		stepStream(stream, tall, dt, isTaken and takenFor >= Tune.SHUT * 0.5, isSeen)
	end

	-- The fan: blooming as it stops, settling, pulled in once taken.
	local sinceReveal = age - REVEAL_AT
	local level = if sinceReveal < 0
		then 0
		elseif sinceReveal < 0.15 then sinceReveal / 0.15
		else Tune.RAY_IDLE + (1 - Tune.RAY_IDLE) * math.exp(-3 * (sinceReveal - 0.15) / Tune.RAY_SETTLE)
	local pullIn = if isTaken then 1 - smoothstep(takenFor / Tune.RAY_PULL_IN) else 1
	if isSeen then stepRays(show, dt, level, pullIn) end

	-- Its pixels in orbit.
	local out = if isTaken then 1 - smoothstep(takenFor / Tune.ORBIT_IN) else smoothstep((age - Tune.RISE * 0.5) / 0.35)
	if isSeen then
		stepOrbits(show, out)
		kindMark.Step(show.Mark, age)
	end

	-- Its light and its painted glow: a flash settling to its glow (put out as it lands).
	local glow = if show.HasRevealed then Tune.GLOW else 0
	local decay = math.exp(-Tune.LIGHT_DECAY * dt)
	show.LightLevel = glow + (show.LightLevel - glow) * decay
	local light = math.round(show.LightLevel * 40) / 40
	if light ~= show.LightShown then
		show.LightShown = light
		show.Light.Brightness = light
	end
	local appearance = show.Appearance
	if appearance then
		show.Emissive = Tune.EMISSIVE + (show.Emissive - Tune.EMISSIVE) * decay
		local emissive = math.round(show.Emissive * 20) / 20
		if emissive ~= show.EmissiveShown then
			show.EmissiveShown = emissive
			appearance.EmissiveStrength = emissive
		end
	end
	return true
end

-- Once a frame: `realDt` seconds at the match's clock `scale` (a stopped match holds every show where it is).
function relicShow.Step(realDt: number, scale: number)
	scaledEmitters.Set(particles, scale)
	-- Its taker's rings are upgradeFx's: stepping it again in a frame is harmless.
	upgradeFx.Step()
	if #shows == 0 then return end
	local dt = math.min(realDt, 1 / 15) * scale
	if dt <= 0 then return end
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local view = glowView.Frame(camera)
	for index = #shows, 1, -1 do
		if stepShow(shows[index], dt, view) then continue end
		shows[index] = shows[#shows]
		shows[#shows] = nil
	end
end

-- ============================== What a find has round it, for a thing something else holds

-- A find's fan of rays, its pixels in orbit and its bursts round a thing whose owner places it (the tutorial's shard in
-- the commander's hand), stepped by that owner. Quiet: seconds since it was last open.
export type TShine = { Show: TShow, Quiet: number }

-- `fit`: its size against a find's own.
function relicShow.NewShine(rarity: number, color: Color3, at: Vector3, fit: number): TShine
	local parent = folderOf()
	local holder = newPart("Holder", Vector3.one * 0.2, parent)
	holder.CFrame = CFrame.new(at)
	local show = {
		Grade = GRADES[rarity] or GRADES[ERarities.Common],
		Color = color,
		Bright = color:Lerp(WHITE, 0.55),
		From = at,
		At = at,
		Age = 0,
		Fit = fit,
		RayLight = 1.3,
		Bursts = {},
		Rays = {},
		RaysBorn = 0,
		Orbits = {},
		Holder = holder,
	} :: any
	buildRays(show, holder)
	-- Paint, not light, and its own deep hue: over the dusk's orange, added green went yellow.
	local deep = color:Lerp(Color3.new(), 0.12)
	for _, ray in show.Rays do
		ray.Beam.LightEmission = 0
		ray.Beam.Color = colors(color:Lerp(WHITE, 0.2), color, deep)
	end
	buildOrbits(show, parent)
	buildBursts(show, holder)
	return { Show = show, Quiet = 0 }
end

-- A find's reveal: its white-hot heart, first-frame bars and pixels, `share` of them.
function relicShow.BurstShine(shine: TShine, share: number)
	local show = shine.Show
	emit(show, "Core", 1)
	if share >= 1 then emit(show, "Bars", 7) end
	emit(show, "Pixels", math.round(16 * share))
end

-- Round `at` this frame, `level` (0 to 1) open, facing `eye`.
function relicShow.StepShine(shine: TShine, at: Vector3, eye: Vector3, level: number, dt: number)
	local show = shine.Show
	show.Age += dt
	show.At = at
	shine.Quiet = if level > 0 then 0 else shine.Quiet + dt
	show.Holder.CFrame = CFrame.lookAt(at, eye) * CFrame.Angles(0, 0, math.rad(Tune.RAY_SPIN * show.Age))
	stepRays(show, dt, level, 1)
	stepOrbits(show, level)
end

function relicShow.DestroyShine(shine: TShine)
	local show = shine.Show
	for _, emitter in show.Bursts do
		scaledEmitters.Remove(particles, emitter)
	end
	show.Holder:Destroy()
	for _, orbit in show.Orbits do
		orbit.Part:Destroy()
	end
end

-- Every show gone at once (a new run), none of them landing.
function relicShow.Clear()
	for _, show in shows do
		destroyShow(show)
	end
	table.clear(shows)
end

return relicShow
