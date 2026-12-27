-- The Fireball as it is seen, in the house look (VFX.md 30: glowing pixels, square rings), in the ball's own fire
-- (VFX.md 46: a special keeps its element's colour). Over the palm, fire licks up off the ball and embers drift away,
-- its light flickering on the hand; once it is gone a seed of fire grows there, spitting sparks, the new ball forming
-- round it out of its own parts, and flashes whole.
-- Pushed out, a copy of the ball leaves the palm in a flash and a spray of fire, turns so its flames stream back and
-- flies straight, spinning, shedding fire, embers and soot, lighting what it passes; where it stops it bursts: a
-- white-hot heart, a ball of fire pixels, the explosion's glow, sparks thrown up, a ring on the floor out to its reach,
-- a scorch that keeps burning a moment, and the bodies it kills thrown out of it trailing fire (Utils/blasts), charred.
-- Sizes in first person are a quarter at the palm (VFX.md 46's CLOSE_SCALE), its held fire half.
-- The look is on templates at ReplicatedStorage.Effects.FireballFx, a place instance, not Rojo, made by
-- Assets/effects/fireball (its README.md); a template the place lacks is skipped, so this ships before they are
-- pasted: the ball still flies, grows back and lights its burst, which are parts made here.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local heldRide = require(script.Parent.heldRide)
local heldFx = require(script.Parent.heldFx)
local houseFire = require(script.Parent.houseFire)
local kitLayers = require(script.Parent.kitLayers)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local fireballFx = {}

-- Called where a ball bursts, with the floor its scorch burns on (nil when it found none), for the view's shake and the
-- sounds (FireballController sets it): this module plays nothing, so its previews run with no bank.
fireballFx.OnBurst = nil :: ((at: Vector3, floor: Vector3?) -> ())?

-- Where a ball flies: the stop the cast was traced to, its seconds there (from the palm), what it stopped on (nil in a
-- body or at its range), its burst's radius, and whether it is the caster's own first person.
export type TFlight = { Stop: Vector3, Seconds: number, Surface: RaycastResult?, Radius: number, IsClose: boolean }

-- The held ball as a new one forms from it: its drawn parts, those that are its flames, the held tool's Handle they sit
-- on, and the ball's middle in the Handle's space.
export type TBallLook = {
	Parts: { BasePart },
	Flames: { [BasePart]: boolean },
	Handle: BasePart,
	Ball: Vector3,
}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "FireballFx"
local UP = Vector3.yAxis

-- The fire's light (make_fireball.py's F): its amber and its seed's yellow.
local FIRE_LIGHT = Color3.fromRGB(255, 166, 38)
local SEED_COLOR = Color3.fromRGB(255, 210, 66)

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	BURST = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(2, 3),
		Rays = NumberRange.new(9, 12),
		DarkRays = NumberRange.new(4, 6),
		Streaks = NumberRange.new(12, 16),
		Pops = NumberRange.new(5, 7),
		Glints = NumberRange.new(8, 10),
		Shell = NumberRange.new(10, 14),
		ShellShade = NumberRange.new(4, 6),
		Fireball = NumberRange.new(9, 12),
		FireShade = NumberRange.new(3, 5),
		Sparks = NumberRange.new(10, 14),
		Embers = NumberRange.new(8, 12),
		Smoke = NumberRange.new(3, 4),
	},
	GROUND = {
		Under = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Scorch = NumberRange.new(1, 1),
		Cinders = NumberRange.new(10, 14),
		Dust = NumberRange.new(5, 7),
	},
	RELEASE = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Pixels = NumberRange.new(6, 8),
		Shade = NumberRange.new(2, 3),
		Puff = NumberRange.new(1, 2),
	},
	IGNITE = { Core = NumberRange.new(1, 1), Whoosh = NumberRange.new(5, 7), Pixels = NumberRange.new(6, 9) },
	BURN = { Flames = NumberRange.new(1, 2), Smoke = NumberRange.new(0, 1) },
	-- The floor's dust thrown flat round a burst on the floor: this many puffs, each along its own way (an emitter's
	-- spread is a cone, never a disc), the first turned at random.
	DUST_FLAT = table.freeze({ Dust = NumberRange.new(1, 1) }),
	DUST_THROWS = 8,
	-- The radius the Burst and Ground are drawn for (make_fireball_effects_rbxmx.py's DRAWN_RADIUS).
	DRAWN_RADIUS = 6,
	-- First person draws the palm's flash a quarter of the size (VFX.md 46) and the held fire half.
	CLOSE_SCALE = 0.25,
	CLOSE_HELD = 0.5,
	-- The held box over the ball's middle, where its fire is born: its upper half, so the flames come out of its top
	-- (born at its middle, they were hidden inside it).
	HELD_BOX = Vector3.new(0.9, 0.5, 0.9),
	HELD_LIFT = 0.4,
	KINDLE_EMITTERS = table.freeze({ KindleSparks = true, KindleGlow = true }),
	-- The held ball's light: this bright, this far, flickering by FLICKER; while a new one grows, up to it.
	HELD_LIGHT = 0.25,
	HELD_LIGHT_RANGE = 15,
	FLICKER = 0.35,
	-- The seed: the ball's width when whole, turning this fast (radians a second), see-through this much.
	SEED_SIZE = 1.15,
	SEED_SPIN = 9,
	SEED_SEE_THROUGH = 0.15,
	-- The new ball forms round the seed as a copy of its own parts: the ball from this share of the growing, its flames
	-- from this one, each swelling a little past its size (a back-out ease: 1.4 is 7% past, at three fifths of its
	-- grow) and settling to it the frame the real ball shows. Shown whole in one frame, it snapped into being.
	FORM_BALL_FROM = 0.1,
	FORM_FLAMES_FROM = 0.4,
	FORM_OVERSHOOT = 1.4,
	-- Smaller than this share it is not drawn.
	FORM_LEAST = 0.02,
	-- A flying ball turns its flames to stream back over this long, and spins about its way this fast.
	TURN_SECONDS = 0.07,
	FLIGHT_SPIN = 11,
	-- Its trail starts once it is this far from the palm: in first person, nearer than that it filled the view.
	TRAIL_CLEAR = 1.5,
	TRAIL_CLEAR_CLOSE = 7,
	-- Its trail's and its tail's pixels outlive it by this much at most (the soot's longest life).
	TRAIL_AFTER = 0.9,
	-- Its tail (the Tail template's emitters in a box stretched over the way it came each frame, from the same moment
	-- as its trail): studs apart each is laid, at the ball's speed, times the graphics Scale; the box this wide.
	TAIL_SPACING = table.freeze({ Fire = 0.35, Smoke = 0.9 }),
	TAIL_WIDTH = 0.5,
	-- Its light.
	FLIGHT_LIGHT = 0.25,
	FLIGHT_LIGHT_RANGE = 21,
	-- The burst sits this far off a wall it stopped on, so its fire is not half in it; its Ground goes on a floor at
	-- most BURST_FLOOR_REACH radii under it, looked for from BURST_FLOOR_LOOK_UP over it.
	BURST_OFF_WALL = 0.8,
	BURST_FLOOR_REACH = 0.75,
	BURST_FLOOR_LOOK_UP = 1.5,
	-- A surface this upright is no floor (a wall under a burst in the air).
	FLOOR_NORMAL_Y = 0.6,
	-- The burst's light: this bright, this far a stud of radius, fading over LIGHT_SECONDS.
	BURST_LIGHT = 0.63,
	BURST_LIGHT_RANGE = 5,
	BURST_LIGHT_SECONDS = 0.55,
	-- ...its reach growing this share as it goes out: a light that spreads as it dies, never a blink (VFX.md 68).
	BURST_LIGHT_SPREAD = 0.45,
	-- The scorch keeps burning this long (Burning's emitters on, their Rate times the graphics Scale), its box this
	-- share of the reach across; the box goes BURNING_AFTER later, when the last flames are gone.
	BURNING_SECONDS = 1.1,
	BURNING_SHARE = 0.55,
	BURNING_AFTER = 1.4,
	-- A body it kills is thrown burning: flames off its middle every BURN_EVERY seconds for BURN_SECONDS, at most
	-- MAX_BURNING bodies at once (the oldest gives way). The corpse chars to this in place of the ash.
	BURN_EVERY = 0.035,
	BURN_SECONDS = 1.0,
	MAX_BURNING = 12,
	CHAR_COLOR = houseFire.Flame.Burnt,
})

-- One part of a forming ball: its copy, the held part it copies (where it sits on the Handle), its full size, its
-- copy's SpecialMesh and that mesh's full scale (a FileMesh is not sized by its part), whether it is a flame, and
-- whether it is drawn.
type TFormPart = {
	Copy: BasePart,
	Weld: Weld,
	Source: BasePart,
	Size: Vector3,
	Mesh: SpecialMesh?,
	MeshScale: Vector3,
	IsFlame: boolean,
	IsShown: boolean,
}

-- A holder's fire: an unseen box on the ball's upper half, its emitters (locked to it, as authored) in two sets, the
-- ball's own and the kindling's, with their authored sizes, its light, the seed growing there, which set is on, its
-- flicker's phase, and the new ball forming (made on its first forming, out of the place while not forming).
type THeld = {
	Box: BasePart,
	BoxWeld: Weld,
	Held: { ParticleEmitter },
	Kindle: { ParticleEmitter },
	Sizes: { [ParticleEmitter]: NumberSequence },
	Light: PointLight,
	Seed: Part,
	SeedWeld: Weld,
	IsHolding: boolean?,
	IsKindling: boolean,
	IsClose: boolean,
	Phase: number,
	Form: { TFormPart }?,
	IsForming: boolean,
}

-- A ball in the air: its copies and each one's frame off the ball's middle, the light riding it, its trail (on once it
-- is TrailClear studs out), its tail's box, emitters and where it was last frame, where it goes from and to, how old it is and how long it flies, its turn as it left the
-- palm, its turn with its flames streaming back and its spin about its way, what it stopped on and its burst's radius.
type TBall = {
	Parts: { BasePart },
	Offsets: { CFrame },
	Light: PointLight,
	Trail: Attachment?,
	IsTrailing: boolean,
	TrailClear: number,
	Tail: BasePart?,
	TailEmitters: { ParticleEmitter },
	Last: Vector3,
	From: Vector3,
	Stop: Vector3,
	Age: number,
	Seconds: number,
	Start: CFrame,
	Back: CFrame,
	Spin: number,
	Surface: RaycastResult?,
	Radius: number,
}

-- A light fading where a ball burst: its part and how old (BURST_LIGHT_SECONDS long).
type TFlash = { Part: BasePart, Light: PointLight, Range: number, Age: number }

-- A scorch burning a moment: its box, how old, and whether its flames are off.
type TBurning = { Box: BasePart, Age: number, IsOut: boolean }

-- A body it killed flying: its ragdoll's body (its `center`, Client/Utils/ragdoll's), how old, and its next flames.
type TBurningBody = { Body: any, Age: number, NextAt: number }

-- The layers lying flat grow with the burst's radius; the rest are thrown further.
local kit = heldFx.Kit(kitLayers.New({ Under = true, Ring = true, Echo = true, Wash = true, Scorch = true }))
local helds: { [any]: THeld } = {}
local balls: { TBall } = {}
local flashes: { TFlash } = {}
local burnings: { TBurning } = {}
local burningBodies: { TBurningBody } = {}
local random = Random.new()
local clock = 0

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function newLight(parent: BasePart, range: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = FIRE_LIGHT
	light.Brightness = 0
	light.Range = range
	light.Shadows = false
	light.Parent = parent
	return light
end

-- A copy of each emitter of template `name` in `parent`, off until switched on; nil while the place lacks it.
local function emittersInto(name: string, parent: Instance): { ParticleEmitter }?
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	if not template then return nil end
	local made = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local emitter = child:Clone()
		heldFx.Add(emitter)
		emitter.Enabled = false
		emitter.Parent = parent
		made[#made + 1] = emitter
	end
	return made
end

local function setEnabled(emitters: { ParticleEmitter }, isOn: boolean)
	for _, emitter in emitters do
		emitter.Enabled = isOn
	end
end

-- A copy of a held part's look alone, anchored and out of the place: joints and anything else hung on it stay behind.
local function lookCopy(part: BasePart): BasePart
	local copy = part:Clone()
	for _, child in copy:GetChildren() do
		if not child:IsA("SurfaceAppearance") and not child:IsA("DataModelMesh") then child:Destroy() end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = false
	copy.Transparency = 0
	copy.LocalTransparencyModifier = 0
	return copy
end

-- ================================================================ Over the palm

local function heldOf(key: any): THeld
	local found = helds[key]
	if found then return found end

	local box = newPart("FireballHeld")
	box.Transparency = 1
	box.Size = Tune.HELD_BOX
	local seed = newPart("FireballSeed")
	seed.Material = Enum.Material.Neon
	seed.Color = SEED_COLOR
	seed.Transparency = 1
	seed.Size = Vector3.one * 0.05
	local heldEmitters, kindle, sizes = {}, {}, {}
	for _, emitter in emittersInto("Held", box) or {} do
		sizes[emitter] = emitter.Size
		if Tune.KINDLE_EMITTERS[emitter.Name] then
			kindle[#kindle + 1] = emitter
		else
			heldEmitters[#heldEmitters + 1] = emitter
		end
	end
	found = {
		Box = box,
		BoxWeld = heldRide.Weld(box),
		Held = heldEmitters,
		Kindle = kindle,
		Sizes = sizes,
		Light = newLight(box, Tune.HELD_LIGHT_RANGE),
		Seed = seed,
		SeedWeld = heldRide.Weld(seed),
		IsHolding = nil,
		IsKindling = false,
		IsClose = false,
		Phase = random:NextNumber(0, 100),
		Form = nil,
		IsForming = false,
	}
	helds[key] = found
	return found
end

local function scaleSizes(found: THeld, scale: number)
	for emitter, size in found.Sizes do
		local keys = size.Keypoints
		local scaled = table.create(#keys)
		for at, point in keys do
			scaled[at] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
		end
		emitter.Size = NumberSequence.new(scaled)
	end
end

-- How grown a forming part is (its share of its size) when the new ball is `grown` of the way, growing from `from`.
local function formScale(grown: number, from: number): number
	local x = math.clamp((grown - from) / (1 - from), 0, 1)
	local y = x - 1
	local overshoot = Tune.FORM_OVERSHOOT
	return 1 + (overshoot + 1) * y * y * y + overshoot * y * y
end

-- `key`'s ball (a character) is drawn on `host` (the Handle it is drawn with, where it stands as `ball` is read) with
-- its middle at `ball`, standing along `up`: its fire rides it while `isHolding`; meanwhile the next grows there,
-- `grown` of the way. `isClose`: the holder's own first person.
function fireballFx.Held(
	key: any,
	host: BasePart,
	ball: Vector3,
	up: Vector3,
	isHolding: boolean,
	grown: number,
	isClose: boolean
)
	local found = heldOf(key)
	local frame = kitLayers.Aimed(ball, up)
	local unhost = host.CFrame:Inverse()
	heldRide.Place(found.BoxWeld, host, unhost, frame * CFrame.new(0, Tune.HELD_LIFT, 0))
	if not found.Box.Parent then found.Box.Parent = Workspace end
	if isHolding ~= found.IsHolding then
		found.IsHolding = isHolding
		setEnabled(found.Held, isHolding)
	end
	-- The sparks come with the seed, not at the release.
	local isKindling = not isHolding and grown > 0
	if isKindling ~= found.IsKindling then
		found.IsKindling = isKindling
		setEnabled(found.Kindle, isKindling)
	end
	if isClose ~= found.IsClose then
		found.IsClose = isClose
		scaleSizes(found, if isClose then Tune.CLOSE_HELD else 1)
	end

	local t = clock + found.Phase
	local flicker = 1 + Tune.FLICKER * (0.6 * math.sin(t * 17.3) + 0.4 * math.sin(t * 7.9 + 1.3))
	local seed = found.Seed
	-- On its host even unseen, or it falls out of the place.
	heldRide.Place(
		found.SeedWeld,
		host,
		unhost,
		frame * CFrame.Angles(t * Tune.SEED_SPIN * 0.7, t * Tune.SEED_SPIN, t * Tune.SEED_SPIN * 0.4)
	)
	if not seed.Parent then seed.Parent = Workspace end
	if isHolding then
		found.Light.Brightness = Tune.HELD_LIGHT * flicker
		if seed.Transparency < 1 then seed.Transparency = 1 end
		return
	end

	-- The seed swells from nothing, eased so it comes on fast, and sinks into the ball forming round it (Form): its
	-- corners turning wider than the ball, it fades as the ball comes to its size.
	local swell = 1 - (1 - grown) * (1 - grown)
	found.Light.Brightness = Tune.HELD_LIGHT * swell * flicker
	local size = math.max(Tune.SEED_SIZE * swell, 0.05)
	seed.Size = Vector3.new(size, size, size)
	local engulfed = math.min(formScale(grown, Tune.FORM_BALL_FROM), 1) ^ 2
	local seeThrough = Tune.SEED_SEE_THROUGH + (1 - Tune.SEED_SEE_THROUGH) * (1 - swell) ^ 3
	seed.Transparency = if grown > 0 then seeThrough + (1 - seeThrough) * engulfed else 1
end

local function setForming(found: THeld, form: { TFormPart }, isForming: boolean)
	if found.IsForming == isForming then return end
	found.IsForming = isForming
	for _, piece in form do
		piece.Copy.Parent = if isForming then Workspace else nil
	end
end

local function formOf(found: THeld, look: TBallLook): { TFormPart }
	local form = found.Form
	if form then return form end
	local flames = look.Flames
	local made: { TFormPart } = table.create(#look.Parts)
	for index, part in look.Parts do
		local copy = lookCopy(part)
		local mesh = copy:FindFirstChildOfClass("SpecialMesh")
		made[index] = {
			Copy = copy,
			Weld = heldRide.Weld(copy),
			Source = part,
			Size = part.Size,
			Mesh = mesh,
			MeshScale = if mesh then mesh.Scale else Vector3.one,
			IsFlame = flames[part] == true,
			IsShown = true,
		}
	end
	found.Form = made
	return made
end

-- While a new ball grows over `key`'s palm (`grown` of the way, `isHolding` false until it is whole), it forms round
-- the seed: a copy of `look`'s parts as each sits on its Handle now, drawn where the Handle is drawn (`drawn`, riding
-- `host`) and grown about the ball's middle, whole the frame the held ball shows.
function fireballFx.Form(key: any, look: TBallLook, host: BasePart, drawn: CFrame, isHolding: boolean, grown: number)
	local found = heldOf(key)
	if isHolding or grown <= 0 then
		local form = found.Form
		if form then setForming(found, form, false) end
		return
	end

	local form = formOf(found, look)
	local handle, ball = look.Handle.CFrame, look.Ball
	local unhost = host.CFrame:Inverse()
	local ballScale = formScale(grown, Tune.FORM_BALL_FROM)
	local flameScale = formScale(grown, Tune.FORM_FLAMES_FROM)
	for _, piece in form do
		local scale = if piece.IsFlame then flameScale else ballScale
		local isShown = scale >= Tune.FORM_LEAST
		local copy = piece.Copy
		if isShown ~= piece.IsShown then
			piece.IsShown = isShown
			copy.Transparency = if isShown then 0 else 1
		end
		-- On its host even unseen, or it falls out of the place.
		local offset = handle:ToObjectSpace(piece.Source.CFrame)
		local at = drawn * CFrame.new(ball + (offset.Position - ball) * scale) * offset.Rotation
		heldRide.Place(piece.Weld, host, unhost, at)
		if not isShown then continue end
		copy.Size = piece.Size * scale
		local mesh = piece.Mesh
		if mesh then mesh.Scale = piece.MeshScale * scale end
	end
	setForming(found, form, true)
end

-- A new ball is whole over `key`'s palm at `ball`.
function fireballFx.Ignite(ball: Vector3, up: Vector3, isClose: boolean)
	burst("Ignite", Tune.IGNITE, ball, up, if isClose then Tune.CLOSE_HELD else 1)
end

-- The holder `key` has put the ball away: its fire goes. What it cast flies on.
function fireballFx.Drop(key: any)
	local found = helds[key]
	if not found then return end
	helds[key] = nil
	found.Box:Destroy()
	found.Seed:Destroy()
	local form = found.Form
	if not form then return end
	for _, piece in form do
		piece.Copy:Destroy()
	end
end

-- ================================================================ The cast

-- A flying ball's tail, laid by distance from a box the flight stretches over the way it came each frame (stepBall),
-- at `speed` studs a second; nil while the place lacks the template. Riding the ball at their own Rate, the Trail's
-- pixels come 1.7 studs apart at 120 studs a second and draw a lone ball.
local function newTail(from: Vector3, speed: number): (BasePart?, { ParticleEmitter })
	local box = newPart("FireballTail")
	local emitters = emittersInto("Tail", box)
	if not emitters then
		box:Destroy()
		return nil, {}
	end

	box.Transparency = 1
	box.Size = Vector3.one * Tune.TAIL_WIDTH
	box.CFrame = CFrame.new(from)
	box.Parent = Workspace
	-- The kit's emitters are authored with no shape: from a box's volume, they are born anywhere along the way.
	local scale = GraphicsQualityController.Scale()
	for _, emitter in emitters do
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		emitter.Rate = speed / (Tune.TAIL_SPACING[emitter.Name] or 1) * scale
	end
	return box, emitters
end

-- Balls in the air (the debug readout's).
function fireballFx.Flying(): number
	return #balls
end

-- The ball leaves the palm: `parts` are the held ball's drawn parts (copied to fly), `handle` the held tool's Handle
-- and `drawn` where its Handle is drawn now (first person's copy, or the same), `ball` the ball's middle in the
-- Handle's space. It flies straight from where it is drawn to `flight.Stop`, getting there in `flight.Seconds`.
function fireballFx.Throw(parts: { BasePart }, handle: CFrame, drawn: CFrame, ball: Vector3, flight: TFlight)
	local start = drawn * CFrame.new(ball)
	local from = start.Position
	local offset = flight.Stop - from
	local way = if offset.Magnitude > 1e-3 then offset.Unit else drawn.LookVector
	burst("Release", Tune.RELEASE, from, way, if flight.IsClose then Tune.CLOSE_SCALE else 1)

	-- Only their look flies.
	local ballFrame = handle * CFrame.new(ball)
	local copies, offsets = table.create(#parts), table.create(#parts)
	for index, part in parts do
		local copy = lookCopy(part)
		local relative = ballFrame:ToObjectSpace(part.CFrame)
		offsets[index] = relative
		copy.CFrame = start * relative
		copy.Parent = Workspace
		copies[index] = copy
	end

	-- The light and the trail ride the first copy, and go with it.
	local host = copies[1]
	if not host then return end
	local light = newLight(host, Tune.FLIGHT_LIGHT_RANGE)
	light.Brightness = Tune.FLIGHT_LIGHT
	local trail: Attachment? = nil
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Trail") else nil
	if template and template:IsA("Attachment") then
		trail = template:Clone()
		trail.CFrame = host.CFrame:ToObjectSpace(start)
		trail.Parent = host
	end

	local seconds = math.max(flight.Seconds, 1e-3)
	local tail, tailEmitters = newTail(from, offset.Magnitude / seconds)

	balls[#balls + 1] = {
		Parts = copies,
		Offsets = offsets,
		Light = light,
		Trail = trail,
		IsTrailing = false,
		TrailClear = if flight.IsClose then Tune.TRAIL_CLEAR_CLOSE else Tune.TRAIL_CLEAR,
		Tail = tail,
		TailEmitters = tailEmitters,
		Last = from,
		From = from,
		Stop = flight.Stop,
		Age = 0,
		Seconds = seconds,
		Start = start.Rotation,
		Back = CFrame.lookAt(Vector3.zero, -way),
		Spin = random:NextNumber(0, math.pi * 2),
		Surface = flight.Surface,
		Radius = flight.Radius,
	}
end

-- ================================================================ The burst

-- A body thrown out of a burst burns as it flies.
local function thrownBurning(body: any)
	if #burningBodies >= Tune.MAX_BURNING then table.remove(burningBodies, 1) end
	burningBodies[#burningBodies + 1] = { Body = body, Age = 0, NextAt = 0 }
end

local BURN: blasts.TBurn = table.freeze({ AshColor = Tune.CHAR_COLOR, OnThrown = thrownBurning })

local function flashAt(at: Vector3, radius: number)
	local part = newPart("FireballFlash")
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new(at)
	part.Parent = Workspace
	local range = radius * Tune.BURST_LIGHT_RANGE
	local light = newLight(part, range)
	light.Brightness = Tune.BURST_LIGHT
	flashes[#flashes + 1] = { Part = part, Light = light, Range = range, Age = 0 }
end

-- The floor burns a moment in a flat box over the scorch: its Rate thinned by the graphics Scale, read as it is laid
-- (a Rate never passes through fxBudget).
local function burnFloor(floor: Vector3, normal: Vector3, radius: number)
	local across = radius * 2 * Tune.BURNING_SHARE
	local box = newPart("FireballBurning")
	box.Transparency = 1
	box.Size = Vector3.new(across, 0.3, across)
	box.CFrame = kitLayers.Aimed(floor + normal * 0.3, normal)
	box.Parent = Workspace
	local scale = GraphicsQualityController.Scale()
	local emitters = emittersInto("Burning", box)
	if not emitters then
		box:Destroy()
		return
	end
	for _, emitter in emitters do
		emitter.Rate *= scale
		emitter.Enabled = true
	end
	burnings[#burnings + 1] = { Box = box, Age = 0, IsOut = false }
end

-- The floor's dust thrown flat round a burst: DUST_THROWS puffs, each along the floor its own way.
local function dustFlat(floor: Vector3, normal: Vector3, size: number)
	local frame = kitLayers.Aimed(floor + normal * 0.4, normal)
	local turn = random:NextNumber(0, math.pi * 2)
	local throws = Tune.DUST_THROWS
	for index = 1, throws do
		local angle = turn + index / throws * math.pi * 2
		local way = frame:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))
		burst("DustFlat", Tune.DUST_FLAT, frame.Position, way, size)
	end
end

local function burstAt(ball: TBall)
	local at = ball.Stop
	local surface = ball.Surface
	if surface then
		at += surface.Normal * Tune.BURST_OFF_WALL
	end
	local radius = ball.Radius
	local size = radius / Tune.DRAWN_RADIUS
	blasts.Add(at, radius, BURN)
	burst("Burst", Tune.BURST, at, UP, size)
	flashAt(at, radius)

	local lookUp = Tune.BURST_FLOOR_LOOK_UP
	local floor = sightCast(at + UP * lookUp, -UP * (radius * Tune.BURST_FLOOR_REACH + lookUp))
	local burnsAt: Vector3? = nil
	if floor and floor.Normal.Y >= Tune.FLOOR_NORMAL_Y then
		burst("Ground", Tune.GROUND, floor.Position, floor.Normal, size)
		dustFlat(floor.Position, floor.Normal, size)
		burnFloor(floor.Position, floor.Normal, radius)
		burnsAt = floor.Position
	end

	local onBurst = fireballFx.OnBurst
	if onBurst then onBurst(at, burnsAt) end
end

local function stepBall(ball: TBall, dt: number): boolean
	ball.Age += dt
	local share = math.min(ball.Age / ball.Seconds, 1)
	local at = ball.From:Lerp(ball.Stop, share)
	ball.Spin += Tune.FLIGHT_SPIN * dt
	-- Its flames turn to stream back: the Handle's -Z (up through the ball) along -way, spinning about it.
	local back = ball.Back * CFrame.Angles(0, 0, ball.Spin)
	local turn = math.min(ball.Age / Tune.TURN_SECONDS, 1)
	local frame = CFrame.new(at) * ball.Start:Lerp(back, turn * turn * (3 - 2 * turn))
	for index, part in ball.Parts do
		part.CFrame = frame * ball.Offsets[index]
	end

	-- The tail's box over the way it came since the last frame.
	local tail = ball.Tail
	local came = (at - ball.Last).Magnitude
	if tail and came > 1e-3 then
		tail.Size = Vector3.new(Tune.TAIL_WIDTH, Tune.TAIL_WIDTH, came)
		tail.CFrame = CFrame.lookAt(ball.Last:Lerp(at, 0.5), at)
	end
	ball.Last = at

	local trail = ball.Trail
	if not ball.IsTrailing and (at - ball.From).Magnitude >= ball.TrailClear then
		ball.IsTrailing = true
		if trail then
			for _, child in trail:GetChildren() do
				if child:IsA("ParticleEmitter") then child.Enabled = true end
			end
		end
		setEnabled(ball.TailEmitters, true)
	end
	ball.Light.Brightness = Tune.FLIGHT_LIGHT * (1 + Tune.FLICKER * math.sin(ball.Age * 23))
	if share < 1 then return true end

	-- Its trail stays where it stopped, off, until its last pixels are out: destroyed with the ball, every particle in
	-- the air would go in one frame.
	if trail then
		local world = trail.WorldCFrame
		trail.Parent = Workspace.Terrain
		trail.CFrame = world
		for _, child in trail:GetChildren() do
			if child:IsA("ParticleEmitter") then child.Enabled = false end
		end
		task.delay(Tune.TRAIL_AFTER, trail.Destroy, trail)
	end
	if tail then
		setEnabled(ball.TailEmitters, false)
		task.delay(Tune.TRAIL_AFTER, tail.Destroy, tail)
	end
	for _, part in ball.Parts do
		part:Destroy()
	end
	burstAt(ball)
	return false
end

local function stepFlash(flash: TFlash, dt: number): boolean
	flash.Age += dt
	local share = 1 - flash.Age / Tune.BURST_LIGHT_SECONDS
	if share <= 0 then
		flash.Part:Destroy()
		return false
	end
	flash.Light.Brightness = Tune.BURST_LIGHT * share * share
	flash.Light.Range = flash.Range * (1 + Tune.BURST_LIGHT_SPREAD * (1 - share))
	return true
end

local function stepBurning(burning: TBurning, dt: number): boolean
	burning.Age += dt
	if not burning.IsOut and burning.Age >= Tune.BURNING_SECONDS then
		burning.IsOut = true
		for _, child in burning.Box:GetChildren() do
			if child:IsA("ParticleEmitter") then child.Enabled = false end
		end
	end
	if burning.Age < Tune.BURNING_SECONDS + Tune.BURNING_AFTER then return true end
	burning.Box:Destroy()
	return false
end

local function stepBurningBody(burning: TBurningBody, dt: number): boolean
	burning.Age += dt
	if burning.Age >= Tune.BURN_SECONDS then return false end
	if burning.Age < burning.NextAt then return true end
	burning.NextAt = burning.Age + Tune.BURN_EVERY
	local center = burning.Body.center
	if typeof(center) == "Vector3" then burst("Burn", Tune.BURN, center, UP, 1) end
	return true
end

-- Each frame, after everything cast that frame: `dt` is the frame's seconds on the place's clock.
function fireballFx.Step(dt: number)
	clock += dt
	for index = #balls, 1, -1 do
		if stepBall(balls[index], dt) then continue end
		balls[index] = balls[#balls]
		balls[#balls] = nil
	end
	for index = #flashes, 1, -1 do
		if stepFlash(flashes[index], dt) then continue end
		flashes[index] = flashes[#flashes]
		flashes[#flashes] = nil
	end
	for index = #burnings, 1, -1 do
		if stepBurning(burnings[index], dt) then continue end
		burnings[index] = burnings[#burnings]
		burnings[#burnings] = nil
	end
	for index = #burningBodies, 1, -1 do
		if stepBurningBody(burningBodies[index], dt) then continue end
		table.remove(burningBodies, index)
	end
	kitLayers.EndFrame(kit)
end

return fireballFx
