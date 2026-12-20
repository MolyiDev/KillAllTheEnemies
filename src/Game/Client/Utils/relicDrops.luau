-- The relics lying on the floor (PlanRelics.md; RelicsController adds and takes them as the server says, and
-- RelicsService decides who picks one up): each its own model hanging over where it lies, turning and bobbing, in BCL's
-- dropped-item light with its numbers (../BeACastleLord/src/FeedTheCore/Client/Utils/GroundGlow.luau and Rays.luau: a
-- thin line of its rarity out of the floor, streams winding up round it, a fan of rays out of it, a few tiny square
-- sparks drifting up off the floor), pixels rising up its line, its light pooled round it, and a GRAB prompt drawn in
-- the house look (PromptController). One just dropped is thrown there from its dropper on an arc, spinning, and lands
-- with a hop, a flash and a burst; picked up, it is gone in a burst and relicShow carries it into its taker from where
-- it hung. One lying unseen (glowView) writes nothing. Built in code (VFX.md 30); a drop's parts are its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local glowView = require(script.Parent.glowView)
local kindMark = require(script.Parent.kindMark)
local relicShow = require(script.Parent.relicShow)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

type TRelic = TData.TRelic

-- The house block sprite (Assets/effects/pistol/images.json, VFX.md 30).
local BLOCK_SPRITE = "rbxassetid://89149759592651"
-- A ray's cross-section: soft long edges and a hot filament (Assets/effects/relic/light_ray.png, BCL's).
local RAY_SPRITE = "rbxassetid://127895582027365"
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local TAU = 2 * math.pi
local GOLDEN = math.pi * (3 - math.sqrt(5))
local SOUNDS = "Events"

local Tune = table.freeze({
	-- At rest: its middle HOVER over the floor, bobbing BOB at BOB_HZ, turning SPIN turns a second, leant LEAN degrees
	-- so its top shows.
	HOVER = 1.6,
	-- Its kind's mark (kindMark) this far over its top.
	MARK_UP = 0.9,
	BOB = 0.16,
	BOB_HZ = 0.7,
	SPIN = 0.22,
	LEAN = 12,
	-- Thrown: TOSS seconds on an arc TOSS_HIGH over the line, from TOSS_FROM of its size, spinning TOSS_SPIN turns a
	-- second, slowing to SPIN as it hops HOP high and settles over HOP_SECONDS.
	TOSS = 0.5,
	TOSS_HIGH = 3.4,
	TOSS_FROM = 0.5,
	TOSS_SPIN = 2.4,
	HOP = 0.7,
	HOP_SECONDS = 0.5,
	-- Its line, streams and fan come in over OPEN seconds as it lands.
	OPEN = 0.4,
	-- The line out of the floor, TALL high: a CORE wide bright line in a STROKE of its hue, breathing BREATH of its
	-- width at BREATH_HZ. No wider halo round it: a plane of light that wide cut hard against the floor (the user: a
	-- chest's shaft, not a dropped thing's).
	CORE = 0.2,
	STROKE = 0.52,
	BREATH = 0.14,
	BREATH_HZ = 0.55,
	-- Streams of light winding up round it out of the floor: STREAMS, one more every STREAM_TIERS rarities, each
	-- STREAM_WIDE across and LENGTH long, climbing CLIMB studs a second on a helix RADIUS out turning TURN rad a stud,
	-- its head stopping at TOP of TALL (plus TALL_PER_RARITY a rarity over the first), the next born GAP later.
	STREAMS = 2,
	STREAM_TIERS = 3,
	STREAM_WIDE = 0.085,
	STREAM_LENGTH = NumberRange.new(3.5, 6),
	STREAM_CLIMB = NumberRange.new(7, 12),
	STREAM_RADIUS = NumberRange.new(0.4, 1),
	STREAM_TURN = NumberRange.new(0.14, 0.34),
	STREAM_TOP = NumberRange.new(0.55, 0.9),
	STREAM_GAP = NumberRange.new(0.1, 0.9),
	TALL = 9,
	TALL_PER_RARITY = 3.5,
	-- The fan of rays out of its middle: RAYS a second plus RAYS_PER_RARITY a rarity, each living RAY_LIFE (rolled
	-- RAY_LIFE_JITTER either way: growing over its first third, closing over its last), LENGTH long (plus
	-- LENGTH_PER_RARITY a rarity, plus RAY_CLEAR of its half size to clear it), WIDE across (rolled squared: most
	-- thin), turning SPIN degrees a second (rolled SPIN_JITTER either way) and leant up to TILT rad off the view's plane.
	RAYS = 2,
	RAYS_PER_RARITY = 0.4,
	RAY_LIFE = 1.3,
	RAY_LIFE_JITTER = 0.4,
	RAY_LENGTH = NumberRange.new(1.3, 2.8),
	RAY_LENGTH_PER_RARITY = 0.35,
	RAY_CLEAR = 0.6,
	RAY_WIDE = NumberRange.new(0.1, 0.42),
	RAY_BRIGHTNESS = 2.4,
	RAY_SPIN = 30,
	RAY_SPIN_JITTER = 0.5,
	RAY_TILT = 0.7,
	-- Its light on the floor: GLOW at rest, FLASH as it lands, RANGE wide, easing back at DECAY (VFX.md 86).
	GLOW = 0.35,
	FLASH = 0.45,
	RANGE = 13.5,
	DECAY = 3,
	-- Its painted glow, so its own tell shines where it lies.
	EMISSIVE = 1.2,
	-- A few tiny square sparks drifting up off a patch of floor SPARK_GROUND wide under it (BCL's GroundGlow): SPARKS
	-- a second plus SPARKS_PER_RARITY a rarity over the first, SPARK across at most, rising SPARK_SPEED for SPARK_LIFE.
	SPARKS = 1.2,
	SPARKS_PER_RARITY = 0.3,
	SPARK = 0.16,
	SPARK_SPEED = NumberRange.new(0.8, 2),
	SPARK_LIFE = NumberRange.new(1, 2),
	SPARK_GROUND = 2.3,
	-- Pixels rising up its line, a second.
	RISING = 3,
	-- Pixels thrown as it lands and as it is picked up.
	LAND_PIXELS = 12,
	TAKE_PIXELS = 8,
})

-- Along a stream: see-through at both ends, so it is never seen to start or stop.
local STREAM_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.2),
	NumberSequenceKeypoint.new(0.7, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
-- Along the line: whole at the floor and run out before its top.
local CORE_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0.25),
	NumberSequenceKeypoint.new(1, 1),
})
local STROKE_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.1),
	NumberSequenceKeypoint.new(0.55, 0.45),
	NumberSequenceKeypoint.new(1, 1),
})
-- Along a ray: whole at its heart, so every ray meets in one knot on the relic, and run out before its tip.
local RAY_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.28, 0.06),
	NumberSequenceKeypoint.new(0.62, 0.46),
	NumberSequenceKeypoint.new(1, 1),
})

-- The prompt's name (PromptController draws it) and its keys: the upgrade pod's, so one key picks things up.
local PROMPT = "RelicGrab"

-- A stream of light up round it; Height is how far its head has climbed, Wait the seconds until it is born.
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

-- A ray of the fan, flying while Age < Life; Lit is its Brightness as last written.
type TRay = {
	Beam: Beam,
	Base: Attachment,
	Tip: Attachment,
	Bearing: number,
	Spin: number,
	Tilt: number,
	Length: number,
	Life: number,
	Age: number,
	Lit: number,
}

type TDrop = {
	Relic: TRelic,
	Color: Color3,
	At: Vector3,
	From: Vector3?,
	Age: number,
	-- Seconds since it landed, nil while it is thrown.
	Rested: number?,
	Yaw: number,
	Body: BasePart,
	BodySize: Vector3,
	ScaleShown: number,
	Anchor: Part,
	-- How tall its line stands and its streams climb, and how far its line, streams and fan are open.
	Tall: number,
	Open: number,
	-- Its line's top, its stroke and core, and their width as last written.
	Top: Attachment,
	Shaft: { Beam },
	ShaftShown: number,
	Streams: { TStream },
	-- Its fan's pool of rays, how many it has launched (the golden step's count), the share of a ray owed, and how far
	-- a ray reaches to clear its body.
	Rays: { TRay },
	RaysBorn: number,
	RaysOwed: number,
	Reach: number,
	Light: PointLight,
	LightLevel: number,
	LightShown: number,
	Rising: ParticleEmitter,
	Sparks: ParticleEmitter,
	Pixels: ParticleEmitter,
	-- Whether the camera sees it (glowView), and whether its rising pixels and sparks are on as last written: only a
	-- landed drop that is seen has them, and one lying unseen writes nothing.
	IsSeen: boolean,
	IsLive: boolean,
	Prompt: ProximityPrompt,
	Connections: { RBXScriptConnection },
	-- What it is, over it once it has landed (kindMark).
	Mark: kindMark.TMark,
}

local relicDrops = {}

relicDrops.PROMPT = PROMPT
-- How high over the floor a relic lying there hangs: a pick-up flies out of there.
relicDrops.HOVER = Tune.HOVER
-- About half a relic's height round where it hangs (they are 14 to 23 px tall at 0.125 studs, with their bob): its GRAB
-- plate stands under it and its tip over it.
relicDrops.AROUND = 1.4

local folder: Folder? = nil
local drops: { [number]: TDrop } = {}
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

local function smoothstep(t: number): number
	local u = math.clamp(t, 0, 1)
	return u * u * (3 - 2 * u)
end

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "RelicDrops"
	made.Parent = Workspace
	folder = made
	return made
end

-- An unseen anchored part out of every query, for parts to hang things on.
local function newPart(name: string, size: Vector3, parent: Instance?): Part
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
	beam.Width0, beam.Width1 = 0, 0
	beam.Parent = parent
	return beam
end

local function roll(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- One stream born again at the floor: which helix it winds up, which way, how fast and how far.
local function rebirth(drop: TDrop, stream: TStream)
	stream.Bearing = random:NextNumber(0, TAU)
	stream.Turn = roll(Tune.STREAM_TURN) * (if random:NextInteger(0, 1) == 0 then -1 else 1)
	stream.Radius = roll(Tune.STREAM_RADIUS)
	stream.Length = roll(Tune.STREAM_LENGTH)
	stream.Climb = roll(Tune.STREAM_CLIMB)
	stream.Top = drop.Tall * roll(Tune.STREAM_TOP)
	stream.Height = 0
end

-- Its line, streams and the pool of its fan's rays, on the anchor (never turned, so their places are the world's
-- offsets).
local function buildLight(drop: TDrop, anchor: Part, bright: Color3)
	local color = drop.Color
	local rarity = drop.Relic.Rarity
	local hue = ColorSequence.new(color)

	local foot = Instance.new("Attachment")
	foot.Parent = anchor
	local top = Instance.new("Attachment")
	top.Parent = anchor
	drop.Top = top
	-- The stroke is paint, not light, so a bright sky never whitens it and the line inside it is what glows.
	local stroke = newBeam("Stroke", foot, top, anchor)
	stroke.Color = hue
	stroke.LightEmission = 0
	stroke.Transparency = STROKE_FADE
	local core = newBeam("Core", foot, top, anchor)
	core.Color = ColorSequence.new(bright)
	core.Transparency = CORE_FADE
	core.ZOffset = 0.05
	drop.Shaft = { stroke, core }

	for index = 1, Tune.STREAMS + (rarity - 1) // Tune.STREAM_TIERS do
		local tail = Instance.new("Attachment")
		tail.Parent = anchor
		local head = Instance.new("Attachment")
		head.Parent = anchor
		local beam = newBeam(`Stream{index}`, tail, head, anchor)
		beam.Segments = 16
		-- Born only once its light is fully open, so always this wide.
		beam.Width0, beam.Width1 = Tune.STREAM_WIDE, Tune.STREAM_WIDE
		beam.Color = hue
		beam.Transparency = STREAM_FADE
		beam.ZOffset = 0.1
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
			Wait = roll(Tune.STREAM_GAP),
		}
		rebirth(drop, stream)
		table.insert(drop.Streams, stream)
	end

	-- What its rate keeps in the air at a ray's longest life.
	local rate = Tune.RAYS + Tune.RAYS_PER_RARITY * rarity
	local toTip = colors(color, bright)
	for index = 1, math.ceil(rate * Tune.RAY_LIFE * (1 + Tune.RAY_LIFE_JITTER)) do
		local base = Instance.new("Attachment")
		base.Parent = anchor
		local tip = Instance.new("Attachment")
		tip.Parent = anchor
		local beam = newBeam(`Ray{index}`, base, tip, anchor)
		beam.Texture = RAY_SPRITE
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.Color = toTip
		beam.Transparency = RAY_FADE
		beam.Brightness = 0
		beam.Enabled = false
		table.insert(drop.Rays, {
			Beam = beam,
			Base = base,
			Tip = tip,
			Bearing = 0,
			Spin = 0,
			Tilt = 0,
			Length = 0,
			Life = 0,
			Age = 0,
			Lit = 0,
		})
	end
end

-- The anchor on the floor: its streams and fan, the light, the bursts and the prompt.
local function buildAnchor(drop: TDrop, parent: Instance)
	local color = drop.Color
	local bright = color:Lerp(WHITE, 0.55)
	local anchor = drop.Anchor
	anchor.CFrame = CFrame.new(drop.At)
	buildLight(drop, anchor, bright)

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = Tune.RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = anchor
	drop.Light = light

	local rising = newEmitter("Rising", anchor)
	rising.EmissionDirection = Enum.NormalId.Top
	rising.SpreadAngle = Vector2.new(8, 8)
	rising.Lifetime = NumberRange.new(0.9, 1.5)
	rising.Speed = NumberRange.new(2.5, 4.5)
	rising.Size = numbers({ 0, 0, 0.2, 0.26, 1, 0 })
	rising.Color = colors(WHITE, bright, color)
	rising.LightEmission = 1
	rising.Brightness = 1.6
	rising.Rate = Tune.RISING * fxBudget.Scale()
	drop.Rising = rising

	-- An emitter sends from anywhere in its part's box, so the floor they come off is a flat part.
	local ground = newPart("SparkGround", Vector3.new(Tune.SPARK_GROUND, 0.05, Tune.SPARK_GROUND), anchor)
	ground.CFrame = CFrame.new(drop.At + UP * 0.06)
	local sparks = newEmitter("Sparks", ground)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(6, 6)
	sparks.Lifetime = Tune.SPARK_LIFE
	sparks.Speed = Tune.SPARK_SPEED
	sparks.Size = numbers({ 0, 0, 0.2, Tune.SPARK, 1, 0 })
	sparks.Color = colors(bright, color)
	sparks.LightEmission = 1
	sparks.Brightness = 2
	sparks.Rate = (Tune.SPARKS + Tune.SPARKS_PER_RARITY * (drop.Relic.Rarity - 1)) * fxBudget.Scale()
	drop.Sparks = sparks

	local pixels = newEmitter("Pixels", anchor)
	pixels.SpreadAngle = Vector2.new(70, 70)
	pixels.EmissionDirection = Enum.NormalId.Top
	pixels.Lifetime = NumberRange.new(0.35, 0.7)
	pixels.Speed = NumberRange.new(7, 15)
	pixels.Drag = 5
	pixels.Acceleration = Vector3.new(0, -12, 0)
	pixels.Size = numbers({ 0, 0.45, 0.3, 0.6, 1, 0 })
	pixels.Color = colors(bright, color, color:Lerp(Color3.new(), 0.45))
	pixels.LightEmission = 0.5
	pixels.Brightness = 1.4
	drop.Pixels = pixels

	-- The prompt stands at the relic, not on the floor: a prompt on the floor's face loses its line of sight to the
	-- floor itself and flickers in and out.
	local spot = Instance.new("Attachment")
	spot.Position = Vector3.new(0, Tune.HOVER, 0)
	spot.Parent = anchor
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = Translate.Mark("GRAB")
	prompt.ObjectText = string.upper(drop.Relic.Name)
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	-- X and the face buttons are abilities and the jump; the stick's press is free (the pod's).
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = RelicsCore.GRAB_REACH
	-- Never through a wall; a drop's own parts take no ray.
	prompt.RequiresLineOfSight = true
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Enabled = false
	prompt.Parent = spot
	drop.Prompt = prompt

	anchor.Parent = parent
end

-- Its rising pixels and sparks on while it lies landed and seen, written only on a change.
local function setLive(drop: TDrop)
	local isLive = drop.Rested ~= nil and drop.IsSeen
	if isLive == drop.IsLive then return end
	drop.IsLive = isLive
	drop.Rising.Enabled = isLive
	drop.Sparks.Enabled = isLive
end

-- Where `drop`'s body hangs at rest `rested` seconds after landing, and how high its hop still carries it.
local function restAt(drop: TDrop, rested: number): Vector3
	local hop = 0
	if rested < Tune.HOP_SECONDS then
		local t = rested / Tune.HOP_SECONDS
		-- A hop and a smaller one, dying out.
		hop = Tune.HOP * math.abs(math.sin(t * TAU)) * (1 - t) * (1 - t)
	end
	local bob = Tune.BOB * math.sin(rested * Tune.BOB_HZ * TAU)
	return drop.At + UP * (Tune.HOVER + hop + bob * smoothstep(rested / Tune.HOP_SECONDS))
end

-- It lands: a flash on the floor, a burst, its prompt live, its line, streams and fan opening.
local function land(drop: TDrop)
	drop.Rested = 0
	drop.LightLevel = Tune.FLASH
	drop.Prompt.Enabled = true
	setLive(drop)
	kindMark.Show(drop.Mark, drop.Age)
	fxBudget.Emit(drop.Pixels, Tune.LAND_PIXELS, drop.At)
	SoundsCore.PlayWorldNamed(SOUNDS, "HuntReveal", drop.At)
end

-- Adds relic drop `id`: `relic` drawn in `color` (its rarity's) lying at `at` (the floor), thrown there from `from`
-- (nil: already lying there, drawn at rest and silently). `onGrab` runs as its prompt is pressed, `onNear` as its
-- prompt comes up (true) and goes (false).
function relicDrops.Add(
	id: number,
	relic: TRelic,
	color: Color3,
	at: Vector3,
	from: Vector3?,
	onGrab: () -> (),
	onNear: (isNear: boolean) -> ()
)
	relicDrops.Take(id)
	local parent = folderOf()
	local anchor = newPart(`Drop{id}`, Vector3.one * 0.2)
	local body = relicShow.Body(relic, color, parent)
	body.CastShadow = false
	local appearance = body:FindFirstChildWhichIsA("SurfaceAppearance")
	if appearance then appearance.EmissiveStrength = Tune.EMISSIVE end

	local drop: TDrop = {
		Relic = relic,
		Color = color,
		At = at,
		From = from,
		Age = 0,
		Rested = nil,
		Yaw = random:NextNumber(0, TAU),
		Body = body,
		BodySize = body.Size,
		ScaleShown = 1,
		Anchor = anchor,
		Tall = Tune.TALL + Tune.TALL_PER_RARITY * (relic.Rarity - 1),
		Open = 0,
		Top = nil :: any,
		Shaft = {},
		ShaftShown = -1,
		Streams = {},
		Rays = {},
		RaysBorn = random:NextInteger(0, 1000),
		RaysOwed = 0,
		Reach = Tune.RAY_CLEAR * math.max(body.Size.X, body.Size.Y, body.Size.Z) * 0.5,
		Light = nil :: any,
		LightLevel = 0,
		LightShown = -1,
		Rising = nil :: any,
		Sparks = nil :: any,
		Pixels = nil :: any,
		IsSeen = true,
		IsLive = false,
		Prompt = nil :: any,
		Connections = {},
		Mark = kindMark.New("Relic", body, body.Size.Y / 2 + Tune.MARK_UP),
	}
	buildAnchor(drop, parent)
	table.insert(drop.Connections, drop.Prompt.Triggered:Connect(onGrab))
	table.insert(
		drop.Connections,
		drop.Prompt.PromptShown:Connect(function()
			onNear(true)
		end)
	)
	table.insert(
		drop.Connections,
		drop.Prompt.PromptHidden:Connect(function()
			onNear(false)
		end)
	)
	drops[id] = drop

	if from then
		body.Size = drop.BodySize * Tune.TOSS_FROM
		drop.ScaleShown = Tune.TOSS_FROM
		body.CFrame = CFrame.new(from)
		SoundsCore.PlayWorldNamed(SOUNDS, "PodCardFly", from)
		return
	end
	-- Already lying there: at rest, its light open, no sound.
	drop.Rested = Tune.HOP_SECONDS + Tune.OPEN
	drop.LightLevel = Tune.GLOW
	drop.Prompt.Enabled = true
	setLive(drop)
	kindMark.Show(drop.Mark, -1)
end

-- Takes drop `id` away (picked up, or gone). Returns where its body hung, for its flight to its taker; nil if there was
-- none. `isPicked`: it bursts as it goes.
function relicDrops.Take(id: number, isPicked: boolean?): Vector3?
	local drop = drops[id]
	if not drop then return nil end
	drops[id] = nil
	local hung = drop.Body.Position
	for _, connection in drop.Connections do
		connection:Disconnect()
	end
	drop.Prompt.Enabled = false
	kindMark.Destroy(drop.Mark)
	drop.Body:Destroy()
	scaledEmitters.Remove(particles, drop.Rising)
	scaledEmitters.Remove(particles, drop.Sparks)
	scaledEmitters.Remove(particles, drop.Pixels)
	if not isPicked then
		drop.Anchor:Destroy()
		return hung
	end

	-- Its line, streams, fan and light go out; its last pixels fly from where it hung, then the anchor goes.
	drop.Rising.Enabled = false
	drop.Sparks.Enabled = false
	drop.Light.Brightness = 0
	for _, beam in drop.Shaft do
		beam.Enabled = false
	end
	for _, stream in drop.Streams do
		stream.Beam.Enabled = false
	end
	for _, ray in drop.Rays do
		ray.Beam.Enabled = false
	end
	drop.Pixels.Acceleration = Vector3.new(0, 4, 0)
	fxBudget.Emit(drop.Pixels, Tune.TAKE_PIXELS, hung)
	task.delay(0.9, function()
		drop.Anchor:Destroy()
	end)

	return hung
end

-- Every drop gone at once (a new run), silently.
function relicDrops.Clear()
	for id in table.clone(drops) do
		relicDrops.Take(id)
	end
end

-- A stream's end on its helix `height` up (BCL's GroundGlow): each end's right along the helix and the bezier's
-- handles a third of the arc, so the one beam traces it.
local function placeStream(stream: TStream, attachment: Attachment, height: number)
	local bearing = stream.Bearing + stream.Turn * height
	local radial = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
	local round = stream.Radius * stream.Turn
	local tangent = Vector3.new(-radial.Z * round, 1, radial.X * round).Unit
	attachment.CFrame = CFrame.fromMatrix(radial * stream.Radius + UP * height, tangent, radial)
end

-- Each stream climbs out of the floor, its head stopping at its top while its tail comes on, and is born again after a
-- gap; none is born until the drop's light is fully open nor while it is unseen.
local function stepStreams(drop: TDrop, dt: number)
	local canBear = drop.Open >= 1 and drop.IsSeen
	for _, stream in drop.Streams do
		local beam = stream.Beam
		if stream.Wait > 0 then
			stream.Wait -= dt
			if stream.Wait > 0 then continue end
			if not canBear then
				stream.Wait = Tune.STREAM_GAP.Max
				continue
			end
			stream.Wait = 0
			rebirth(drop, stream)
		end
		stream.Height += stream.Climb * dt
		local headAt = math.min(stream.Height, stream.Top)
		local tailAt = math.max(stream.Height - stream.Length, 0)
		if tailAt >= headAt then
			beam.Enabled = false
			stream.Wait = roll(Tune.STREAM_GAP)
			continue
		end
		placeStream(stream, stream.Tail, tailAt)
		placeStream(stream, stream.Head, headAt)
		local handle = (headAt - tailAt) * math.sqrt(1 + (stream.Radius * stream.Turn) ^ 2) / 3
		beam.CurveSize0 = handle
		beam.CurveSize1 = handle
		if not beam.Enabled then beam.Enabled = true end
	end
end

-- A ray launched on the next golden bearing (BCL's Rays): its turn, lean, length, width and life rolled.
local function launch(drop: TDrop, ray: TRay, age: number)
	drop.RaysBorn += 1
	ray.Bearing = drop.RaysBorn * GOLDEN
	ray.Spin = math.rad(Tune.RAY_SPIN) * (1 + random:NextNumber(-1, 1) * Tune.RAY_SPIN_JITTER)
	ray.Tilt = random:NextNumber(-1, 1) * Tune.RAY_TILT
	ray.Length = roll(Tune.RAY_LENGTH) + Tune.RAY_LENGTH_PER_RARITY * drop.Relic.Rarity + drop.Reach
	ray.Life = Tune.RAY_LIFE * (1 + random:NextNumber(-1, 1) * Tune.RAY_LIFE_JITTER)
	ray.Age = math.min(age, ray.Life * 0.5)
	local wide = Tune.RAY_WIDE.Min + (Tune.RAY_WIDE.Max - Tune.RAY_WIDE.Min) * random:NextNumber() ^ 2
	ray.Beam.Width0, ray.Beam.Width1 = wide, wide
	ray.Beam.Enabled = true
end

-- The fan out of `middle` (its body's place against the anchor): rays born at the open's share of the rate, each
-- standing out across the view (the plane square to the line from `eye`), turning, opening, holding and closing on its
-- own life. None is born while it is unseen; those in the air live out.
local function stepRays(drop: TDrop, dt: number, middle: Vector3, eye: Vector3)
	local rate = if drop.IsSeen then (Tune.RAYS + Tune.RAYS_PER_RARITY * drop.Relic.Rarity) * drop.Open else 0
	if rate > 0 then
		local owed = drop.RaysOwed + rate * dt
		for _, ray in drop.Rays do
			if owed < 1 then break end
			if ray.Age < ray.Life then continue end
			owed -= 1
			launch(drop, ray, owed / rate)
		end
		drop.RaysOwed = math.min(owed, 1)
	end

	local axis = drop.At + middle - eye
	axis = if axis.Magnitude > 1e-3 then axis.Unit else -UP
	local right = axis:Cross(UP)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	local up = right:Cross(axis)
	local brightness = Tune.RAY_BRIGHTNESS * (0.55 + 0.45 * drop.Open)
	for _, ray in drop.Rays do
		if ray.Age >= ray.Life then continue end
		ray.Age += dt
		local t = ray.Age / ray.Life
		if t >= 1 then
			ray.Beam.Enabled = false
			continue
		end
		-- Out to full by a third of its life, held to two thirds, and back; lit by a fifth, out over its back half.
		local grow = if t < 0.33 then smoothstep(t / 0.33) elseif t <= 0.66 then 1 else 1 - smoothstep((t - 0.66) / 0.34)
		local lit = if t < 0.22 then t / 0.22 elseif t <= 0.5 then 1 else 1 - ((t - 0.5) / 0.5) ^ 2
		local angle = ray.Bearing + ray.Spin * ray.Age
		local flat = right * math.cos(angle) + up * math.sin(angle)
		local out = flat * math.cos(ray.Tilt) + axis * math.sin(ray.Tilt)
		ray.Base.Position = middle
		ray.Tip.Position = middle + out * (ray.Length * grow)
		local shown = math.round(brightness * lit * 20) / 20
		if shown ~= ray.Lit then
			ray.Lit = shown
			ray.Beam.Brightness = shown
		end
	end
end

local function stepDrop(drop: TDrop, dt: number, view: glowView.TView)
	drop.Age += dt
	local isSeen = glowView.IsSeen(view, drop.At)
	if isSeen ~= drop.IsSeen then
		drop.IsSeen = isSeen
		setLive(drop)
	end
	local at = drop.At + UP * Tune.HOVER
	local scale = 1
	local spin = Tune.SPIN
	local from = drop.From
	if not drop.Rested and from then
		local t = math.clamp(drop.Age / Tune.TOSS, 0, 1)
		local rest = drop.At + UP * Tune.HOVER
		at = from:Lerp(rest, t) + UP * (4 * Tune.TOSS_HIGH * t * (1 - t))
		scale = Tune.TOSS_FROM + (1 - Tune.TOSS_FROM) * smoothstep(t * 1.6)
		spin = Tune.TOSS_SPIN
		if t >= 1 then land(drop) end
	end
	local rested = drop.Rested
	if rested then
		rested += dt
		drop.Rested = rested
		at = restAt(drop, rested)
		spin = Tune.SPIN + (Tune.TOSS_SPIN - Tune.SPIN) * math.exp(-4 * rested)
	end
	drop.Yaw += spin * TAU * dt
	-- One lying where nobody can see it writes nothing (its turn, breath and light), so dozens cost nothing; what it put
	-- in the air lives out.
	local isQuiet = rested ~= nil and not isSeen
	if not isQuiet then
		drop.Body.CFrame = CFrame.new(at) * CFrame.Angles(0, drop.Yaw, 0) * CFrame.Angles(math.rad(Tune.LEAN), 0, 0)
		local shownScale = math.round(scale * 100) / 100
		if shownScale ~= drop.ScaleShown then
			drop.ScaleShown = shownScale
			drop.Body.Size = drop.BodySize * shownScale
		end
	end

	-- Its line, streams and fan come in once it has landed; the line rises as it widens, then only breathes, written in
	-- steps.
	local open = if rested then smoothstep(rested / Tune.OPEN) else 0
	drop.Open = open
	local breath = 1 + Tune.BREATH * math.sin(drop.Age * Tune.BREATH_HZ * TAU)
	local shaft = math.round(open * breath * 50) / 50
	if not isQuiet and shaft ~= drop.ShaftShown then
		drop.ShaftShown = shaft
		drop.Top.Position = UP * (drop.Tall * (1 - (1 - open) * (1 - open)))
		local stroke, core = drop.Shaft[1], drop.Shaft[2]
		stroke.Width0, stroke.Width1 = Tune.STROKE * shaft, Tune.STROKE * shaft
		core.Width0, core.Width1 = Tune.CORE * shaft, Tune.CORE * shaft
	end
	stepStreams(drop, dt)
	stepRays(drop, dt, at - drop.At, view.Eye)
	if not isQuiet then kindMark.Step(drop.Mark, drop.Age) end

	local glow = if rested then Tune.GLOW else 0
	drop.LightLevel = glow + (drop.LightLevel - glow) * math.exp(-Tune.DECAY * dt)
	local light = math.round(drop.LightLevel * 40) / 40
	if not isQuiet and light ~= drop.LightShown then
		drop.LightShown = light
		drop.Light.Brightness = light
	end
end

-- Once a frame: `realDt` seconds at the match's clock `scale` (a stopped match holds every drop where it is).
function relicDrops.Step(realDt: number, scale: number)
	scaledEmitters.Set(particles, scale)
	if next(drops) == nil then return end
	local dt = math.min(realDt, 1 / 15) * scale
	if dt <= 0 then return end
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local view = glowView.Frame(camera)
	for _, drop in drops do
		stepDrop(drop, dt, view)
	end
end

return relicDrops
