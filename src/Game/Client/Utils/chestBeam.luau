-- A chest's stream of light (ChestsController): a tall column out of the chest up into the sky in its rarity's colour,
-- seen from across the map, so a chest turning up anywhere is found by eye. It strikes down out of the sky as the chest
-- comes, breathes while it waits (pixels streaming up it, streams winding round its foot, a square ping out over the
-- floor), swells as the chest is opened, falls into the chest as it pops (the relic's own shaft takes over: relicShow)
-- and thins away to nothing when the chest sinks unopened. Its column is drawn at any distance; what it throws
-- into the air is born only where it is seen (glowView). Built in code (VFX.md 30, 98); each beam's parts are its own.
local Workspace = game:GetService("Workspace")
local glowView = require(script.Parent.glowView)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local chestBeam = {}

-- The view a frame's beams are stepped in (glowView's).
export type TView = glowView.TView

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30) and the halo's soft edge across a beam
-- (Assets/effects/chestbeam/images.json: a beam runs an image's Y along itself and its X across).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	HALO = "rbxassetid://73630841936567",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local TAU = 2 * math.pi

-- Each grade's colours (1 the Wooden up to 4 the Legendary, the user's: grey, violet, pink, yellow): its pale, its hue,
-- the colour its halo and flow are painted, and its deep tone.
export type TColors = { Pale: Color3, Hue: Color3, Halo: Color3, Deep: Color3 }
local function colors(pale: Color3, hue: Color3, halo: Color3, deep: Color3): TColors
	return table.freeze({ Pale = pale, Hue = hue, Halo = halo, Deep = deep })
end
chestBeam.COLORS = table.freeze({
	colors(
		Color3.fromRGB(226, 229, 236),
		Color3.fromRGB(170, 176, 188),
		Color3.fromRGB(150, 156, 170),
		Color3.fromRGB(96, 102, 116)
	),
	colors(
		Color3.fromRGB(232, 214, 255),
		Color3.fromRGB(160, 96, 255),
		Color3.fromRGB(176, 120, 255),
		Color3.fromRGB(92, 40, 196)
	),
	colors(
		Color3.fromRGB(255, 218, 242),
		Color3.fromRGB(255, 72, 196),
		Color3.fromRGB(255, 110, 210),
		Color3.fromRGB(176, 20, 120)
	),
	colors(
		Color3.fromRGB(255, 248, 204),
		Color3.fromRGB(255, 204, 36),
		Color3.fromRGB(255, 222, 96),
		Color3.fromRGB(204, 128, 8)
	),
})

local Tune = table.freeze({
	-- The column TALL[grade] high, every width grown WIDE_PER_GRADE a grade over the Wooden's: a HALO wide soft glow of
	-- the ray's cross-section, a STROKE of its hue as paint (a bright sky never whitens it), a CORE of its pale, and two
	-- FLOWs of pixels streaming up it (the block sprite wrapped every FLOW_LENGTH studs, scrolling FLOW_SPEED), the
	-- second wider, fainter and slower.
	TALL = table.freeze({ 110, 140, 170, 210 }),
	WIDE_PER_GRADE = 0.2,
	HALO = 9,
	STROKE = 1.5,
	CORE = 0.42,
	FLOW = 1.05,
	FLOW_LENGTH = 3.2,
	FLOW_SPEED = 0.9,
	FLOW_WIDE = 2.4,
	FLOW_WIDE_LENGTH = 6.5,
	FLOW_WIDE_SPEED = 0.45,
	-- Seen from far it widens, so it still reads across a map: from FAR_FROM studs off its halo, stroke and wide flow
	-- grow up to FAR_GROW more by FAR_FULL studs (its core stays a line), in steps of FAR_STEP.
	FAR_FROM = 50,
	FAR_FULL = 260,
	FAR_GROW = 2.2,
	FAR_STEP = 0.1,
	-- It breathes BREATH of its width at BREATH_HZ.
	BREATH = 0.08,
	BREATH_HZ = 0.45,
	-- Striking down out of the sky over STRIKE seconds (accelerating), STRIKE_SWELL times as wide as it lands and
	-- settling at SETTLE a second.
	STRIKE = 0.24,
	STRIKE_SWELL = 2.1,
	SETTLE = 5,
	-- Opened: SURGE more of its width, easing back at SURGE_DECAY a second to SURGE_HELD of it while it rattles, its flow
	-- scrolling SURGE_FLOW times as fast; no ping (the chest's own rings and wave are its opening's echo).
	SURGE = 1.1,
	SURGE_DECAY = 3,
	SURGE_HELD = 0.35,
	SURGE_FLOW = 2.6,
	-- Popped: its top falls into the chest's mouth over COLLAPSE (accelerating), its widths swelling COLLAPSE_SWELL and
	-- thinning to nothing; it is let go LINGER after (what it threw lives out).
	COLLAPSE = 0.32,
	COLLAPSE_SWELL = 0.6,
	-- Gone unopened: it thins to nothing over RETRACT, its whole length standing (the user: pulled up from its foot
	-- read as wrong).
	RETRACT = 0.45,
	LINGER = 1.6,
	-- Its last seconds (ChestsCore's WARN) it flickers at WARN_HZ climbing to WARN_HZ_END, dipping to WARN_DIP of its
	-- width.
	WARN_HZ = 2,
	WARN_HZ_END = 7,
	WARN_DIP = 0.35,
	-- Streams of light winding up round its foot: STREAMS plus one a grade, each STREAM_WIDE across and LENGTH long,
	-- climbing CLIMB studs a second on a helix RADIUS out turning TURN rad a stud, its head stopping at TOP, the next
	-- born GAP later.
	STREAMS = 2,
	STREAM_WIDE = 0.14,
	STREAM_LENGTH = NumberRange.new(4, 8),
	STREAM_CLIMB = NumberRange.new(10, 17),
	STREAM_RADIUS = NumberRange.new(1.3, 2.8),
	STREAM_TURN = NumberRange.new(0.12, 0.3),
	STREAM_TOP = NumberRange.new(14, 30),
	STREAM_GAP = NumberRange.new(0.15, 0.8),
	-- Pixels climbing the column, MOTES a second plus MOTES_PER_GRADE a grade (SURGE_MOTES times as many opened);
	-- sparks drifting up off the floor round its foot, SPARKS a second.
	MOTES = 5,
	MOTES_PER_GRADE = 2.5,
	SURGE_MOTES = 3,
	SPARKS = 4,
	-- A square ping out over the floor as it lands and every PING_EVERY seconds while it waits, PING_REACH studs across at its
	-- widest (grown a grade as the widths are), PING_LIFE long.
	PING_EVERY = 1.9,
	PING_REACH = 12,
	PING_LIFE = 1.4,
	-- Pixels thrown as it lands and as it falls into the chest.
	LAND_PIXELS = 26,
	POP_PIXELS = 18,
	-- Its light on the floor: GLOW at rest, FLASH as it lands or pops, easing back at DECAY; RANGE wide (VFX.md 86).
	-- It adds to its chest's own light (huntPieces: 0.25 risen, a 0.5 flash as it pops) in the same place: the two
	-- rest at 0.35 and flash at 0.8 together.
	LIGHT_AT = 2,
	GLOW = 0.1,
	FLASH = 0.3,
	DECAY = 2.4,
	RANGE = 18,
})

-- Along the column: whole at the floor, run out before the top.
local function fade(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[(i + 1) // 2] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end
local HALO_FADE = fade({ 0, 0.5, 0.08, 0.6, 0.6, 0.82, 1, 1 })
local STROKE_FADE = fade({ 0, 0.12, 0.45, 0.42, 0.8, 0.8, 1, 1 })
local CORE_FADE = fade({ 0, 0, 0.35, 0.18, 0.75, 0.7, 1, 1 })
local FLOW_FADE = fade({ 0, 0.15, 0.5, 0.45, 1, 1 })
local FLOW_WIDE_FADE = fade({ 0, 0.55, 0.4, 0.75, 1, 1 })
local STREAM_FADE = fade({ 0, 1, 0.3, 0.15, 0.7, 0.15, 1, 1 })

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

-- One column's widths: halo, stroke, core and the two flows, at its grade.
type TWidths = { number }

export type TBeam = {
	Grade: number,
	Colors: TColors,
	Feet: Vector3,
	Tall: number,
	Anchor: Part,
	-- Its foot (moved as it strikes and retracts) and top (moved as it falls into the chest).
	Low: Attachment,
	Top: Attachment,
	Column: { Beam },
	Widths: TWidths,
	Streams: { TStream },
	Motes: ParticleEmitter,
	Sparks: ParticleEmitter,
	Ping: ParticleEmitter,
	Burst: ParticleEmitter,
	Flash: ParticleEmitter,
	Light: PointLight,
	-- Clock: made at, opened (nil until), popped (nil until), gone (nil until); the warning's start (nil until) and its
	-- end; the mouth it falls into.
	Age: number,
	BornAt: number,
	SurgeFrom: number?,
	CollapseFrom: number?,
	RetractFrom: number?,
	WarnFrom: number?,
	WarnUntil: number,
	Mouth: number,
	IsLanded: boolean,
	-- What its streams of particles owe, its next ping, its light, and its widths as last written.
	MotesOwed: number,
	SparksOwed: number,
	PingAt: number,
	LightLevel: number,
	LightShown: number,
	WidthShown: number,
	FarShown: number,
}

local random = Random.new()
-- Every beam's emitters, run at the match's clock.
local particles = scaledEmitters.New()

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[(i + 1) // 2] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function ramp(...: Color3): ColorSequence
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

local function roll(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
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

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- One stream born again at the floor: its helix, its way round, how fast and how far.
local function rebirth(stream: TStream)
	stream.Bearing = random:NextNumber(0, TAU)
	stream.Turn = roll(Tune.STREAM_TURN) * (if random:NextInteger(0, 1) == 0 then -1 else 1)
	stream.Radius = roll(Tune.STREAM_RADIUS)
	stream.Length = roll(Tune.STREAM_LENGTH)
	stream.Climb = roll(Tune.STREAM_CLIMB)
	stream.Top = roll(Tune.STREAM_TOP)
	stream.Height = 0
end

-- The column's five beams from `low` to `top`, in its colours.
local function buildColumn(beam: TBeam, low: Attachment, top: Attachment)
	local palette = beam.Colors
	local anchor = beam.Anchor
	-- The halo's edges are soft across its width (its own picture): a bare beam that wide reads as a lit panel with
	-- hard edges, the soft sprite wrapped along it as rows, and the rays' sprite fades along a beam, not across it.
	local grown = 1 + Tune.WIDE_PER_GRADE * (beam.Grade - 1)
	local halo = newBeam("Halo", low, top, anchor)
	halo.Texture = Sprites.HALO
	halo.TextureMode = Enum.TextureMode.Stretch
	halo.LightEmission = 0.6
	halo.Color = ColorSequence.new(palette.Halo)
	halo.Transparency = HALO_FADE
	halo.Brightness = 1.6
	local stroke = newBeam("Stroke", low, top, anchor)
	stroke.Color = ColorSequence.new(palette.Hue)
	stroke.LightEmission = 0
	stroke.Transparency = STROKE_FADE
	stroke.ZOffset = 0.05
	local core = newBeam("Core", low, top, anchor)
	core.Color = ramp(WHITE, palette.Pale, palette.Pale)
	core.Transparency = CORE_FADE
	core.Brightness = 2
	core.ZOffset = 0.1
	local flow = newBeam("Flow", low, top, anchor)
	flow.Texture = Sprites.BLOCK
	flow.TextureMode = Enum.TextureMode.Wrap
	flow.TextureLength = Tune.FLOW_LENGTH
	flow.TextureSpeed = Tune.FLOW_SPEED
	flow.Color = ramp(palette.Pale, palette.Halo, palette.Hue)
	flow.Transparency = FLOW_FADE
	flow.Brightness = 2.2
	flow.ZOffset = 0.15
	local wide = newBeam("FlowWide", low, top, anchor)
	wide.Texture = Sprites.BLOCK
	wide.TextureMode = Enum.TextureMode.Wrap
	wide.TextureLength = Tune.FLOW_WIDE_LENGTH
	wide.TextureSpeed = Tune.FLOW_WIDE_SPEED
	wide.Color = ColorSequence.new(palette.Halo)
	wide.Transparency = FLOW_WIDE_FADE
	wide.ZOffset = 0.02
	beam.Column = { halo, stroke, core, flow, wide }
	beam.Widths = {
		Tune.HALO * grown,
		Tune.STROKE * grown,
		Tune.CORE * grown,
		Tune.FLOW * grown,
		Tune.FLOW_WIDE * grown,
	}
end

local function buildStreams(beam: TBeam)
	local anchor = beam.Anchor
	local hue = ColorSequence.new(beam.Colors.Halo)
	for index = 1, Tune.STREAMS + beam.Grade do
		local tail = Instance.new("Attachment")
		tail.Parent = anchor
		local head = Instance.new("Attachment")
		head.Parent = anchor
		local line = newBeam(`Stream{index}`, tail, head, anchor)
		line.Segments = 16
		line.Width0, line.Width1 = Tune.STREAM_WIDE, Tune.STREAM_WIDE
		line.Color = hue
		line.Transparency = STREAM_FADE
		line.Brightness = 1.6
		line.ZOffset = 0.2
		line.Enabled = false
		local stream: TStream = {
			Beam = line,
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
		rebirth(stream)
		table.insert(beam.Streams, stream)
	end
end

-- Its emitters and light, on its anchor and a flat part on the floor (an emitter sends from anywhere in its part's
-- box, so what comes off the floor comes off a flat part).
local function buildEmitters(beam: TBeam)
	local palette = beam.Colors
	local anchor = beam.Anchor
	local grown = 1 + Tune.WIDE_PER_GRADE * (beam.Grade - 1)

	local column = newPart("Column", Vector3.new(1.4 * grown, 0.05, 1.4 * grown), anchor)
	column.CFrame = CFrame.new(beam.Feet + UP * 0.6)
	local motes = newEmitter("Motes", Sprites.BLOCK, column)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(3, 3)
	motes.Lifetime = NumberRange.new(2.4, 4.2)
	motes.Speed = NumberRange.new(16, 30)
	motes.Size = numbers({ 0, 0, 0.08, 0.5, 0.7, 0.36, 1, 0 })
	motes.Color = ramp(WHITE, palette.Pale, palette.Halo)
	motes.LightEmission = 1
	motes.Brightness = 2.2
	beam.Motes = motes

	local ground = newPart("Ground", Vector3.new(4 * grown, 0.05, 4 * grown), anchor)
	ground.CFrame = CFrame.new(beam.Feet + UP * 0.08)
	local sparks = newEmitter("Sparks", Sprites.BLOCK, ground)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(8, 8)
	sparks.Lifetime = NumberRange.new(1, 2.1)
	sparks.Speed = NumberRange.new(1, 3.2)
	sparks.Size = numbers({ 0, 0, 0.2, 0.2, 1, 0 })
	sparks.Color = ramp(palette.Pale, palette.Halo)
	sparks.LightEmission = 1
	sparks.Brightness = 2
	beam.Sparks = sparks

	-- The ping lies flat on the floor (square to its own speed, which is straight up), out of one point under the
	-- chest's middle (out of the flat part, each was off its middle) and squared as the chest's own rings are.
	local foot = Instance.new("Attachment")
	foot.Name = "Foot"
	foot.Position = UP * 0.1
	foot.Parent = anchor
	local ping = newEmitter("Ping", Sprites.FATFRAME, foot)
	ping.EmissionDirection = Enum.NormalId.Top
	ping.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ping.Speed = NumberRange.new(0.01)
	ping.Lifetime = NumberRange.new(Tune.PING_LIFE)
	-- Grown by the root of the widths' growth: a ping the size of the column's growth covered the floor.
	local reach = Tune.PING_REACH * math.sqrt(grown)
	ping.Size = numbers({ 0, 1.5, 0.35, reach * 0.62, 1, reach })
	ping.Transparency = numbers({ 0, 0.25, 0.45, 0.55, 1, 1 })
	ping.Color = ramp(palette.Pale, palette.Halo, palette.Deep)
	ping.LightEmission = 1
	ping.Brightness = 1.1
	ping.ZOffset = 0.3
	beam.Ping = ping

	-- What it throws as it lands and as it pops leaves from about the chest's mouth.
	local mouthAt = Instance.new("Attachment")
	mouthAt.Name = "Mouth"
	mouthAt.Position = UP * beam.Mouth
	mouthAt.Parent = anchor
	local burst = newEmitter("Burst", Sprites.BLOCK, mouthAt)
	burst.EmissionDirection = Enum.NormalId.Top
	burst.SpreadAngle = Vector2.new(80, 80)
	burst.Lifetime = NumberRange.new(0.5, 1)
	burst.Speed = NumberRange.new(12, 28)
	burst.Drag = 4
	burst.Acceleration = Vector3.new(0, -24, 0)
	burst.Size = numbers({ 0, 0.55, 0.3, 0.7, 1, 0 })
	burst.Color = ramp(WHITE, palette.Halo, palette.Deep)
	burst.LightEmission = 0.6
	burst.Brightness = 1.6
	beam.Burst = burst

	local flash = newEmitter("Flash", Sprites.SOFT, mouthAt)
	flash.Speed = NumberRange.new(0)
	flash.Lifetime = NumberRange.new(0.32)
	flash.Size = numbers({ 0, 6 * grown, 0.3, 11 * grown, 1, 13 * grown })
	flash.Transparency = numbers({ 0, 0.15, 0.4, 0.6, 1, 1 })
	flash.Color = ramp(WHITE, palette.Halo)
	flash.LightEmission = 1
	flash.Brightness = 2
	flash.ZOffset = 1
	beam.Flash = flash

	local lightAt = Instance.new("Attachment")
	lightAt.Position = UP * Tune.LIGHT_AT
	lightAt.Parent = anchor
	local light = Instance.new("PointLight")
	light.Color = palette.Hue
	light.Range = Tune.RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lightAt
	beam.Light = light
end

-- A beam for a chest of `grade` standing at `feet` (its floor), its mouth `mouth` studs up,
-- at `clock`: striking down out of the sky now (`isNew`), else standing already.
function chestBeam.New(
	grade: number,
	feet: Vector3,
	mouth: number,
	parent: Instance,
	clock: number,
	isNew: boolean
): TBeam
	local palette = chestBeam.COLORS[grade] or chestBeam.COLORS[1]
	local tall = Tune.TALL[grade] or Tune.TALL[1]
	local anchor = newPart("ChestBeam", Vector3.one * 0.2)
	anchor.CFrame = CFrame.new(feet)
	local low = Instance.new("Attachment")
	low.Name = "Low"
	low.Position = if isNew then UP * tall else Vector3.zero
	low.Parent = anchor
	local top = Instance.new("Attachment")
	top.Name = "Top"
	top.Position = UP * tall
	top.Parent = anchor

	local beam: TBeam = {
		Grade = grade,
		Colors = palette,
		Feet = feet,
		Tall = tall,
		Anchor = anchor,
		Low = low,
		Top = top,
		Column = {},
		Widths = {},
		Streams = {},
		Motes = nil :: any,
		Sparks = nil :: any,
		Ping = nil :: any,
		Burst = nil :: any,
		Flash = nil :: any,
		Light = nil :: any,
		Age = 0,
		BornAt = if isNew then clock else clock - Tune.STRIKE - 2,
		SurgeFrom = nil,
		CollapseFrom = nil,
		RetractFrom = nil,
		WarnFrom = nil,
		WarnUntil = 0,
		Mouth = mouth,
		IsLanded = not isNew,
		MotesOwed = 0,
		SparksOwed = 0,
		PingAt = clock + Tune.STRIKE + Tune.PING_EVERY,
		LightLevel = if isNew then 0 else Tune.GLOW,
		LightShown = -1,
		WidthShown = -1,
		FarShown = -1,
	}
	buildColumn(beam, low, top)
	buildStreams(beam)
	buildEmitters(beam)
	anchor.Parent = parent
	return beam
end

-- Its chest opened at `clock`: it swells and its flow races while the chest rattles.
function chestBeam.Surge(beam: TBeam, clock: number)
	if beam.SurgeFrom then return end
	beam.SurgeFrom = clock
	local column = beam.Column
	column[4].TextureSpeed = Tune.FLOW_SPEED * Tune.SURGE_FLOW
	column[5].TextureSpeed = Tune.FLOW_WIDE_SPEED * Tune.SURGE_FLOW
end

-- Its chest popped at `clock`: it falls into the chest's mouth in a flash.
function chestBeam.Collapse(beam: TBeam, clock: number)
	if beam.CollapseFrom or beam.RetractFrom then return end
	beam.CollapseFrom = clock
	beam.LightLevel = Tune.FLASH
	local mouth = beam.Feet + UP * beam.Mouth
	fxBudget.Emit(beam.Flash, 1, mouth)
	fxBudget.Emit(beam.Burst, Tune.POP_PIXELS, mouth)
end

-- Its chest sinks unopened from `clock`: it thins away.
function chestBeam.Retract(beam: TBeam, clock: number)
	if beam.CollapseFrom or beam.RetractFrom then return end
	beam.RetractFrom = clock
end

-- Its chest's last seconds, from `clock` to `untilClock`: it flickers, faster toward the end.
function chestBeam.Warn(beam: TBeam, clock: number, untilClock: number)
	if beam.WarnFrom then return end
	beam.WarnFrom = clock
	beam.WarnUntil = untilClock
end

-- How far its column reaches round its foot standing: its halo's half width.
function chestBeam.RadiusOf(beam: TBeam): number
	return beam.Widths[1] * 0.5
end

-- Takes it away at once, silently.
function chestBeam.Destroy(beam: TBeam)
	for _, emitter in { beam.Motes, beam.Sparks, beam.Ping, beam.Burst, beam.Flash } do
		scaledEmitters.Remove(particles, emitter)
	end
	beam.Anchor:Destroy()
end

-- A stream's end on its helix `height` up: each end's right along the helix and the bezier's handles a third of the
-- arc, so the one beam traces it (relicDrops').
local function placeStream(stream: TStream, attachment: Attachment, height: number)
	local bearing = stream.Bearing + stream.Turn * height
	local radial = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
	local round = stream.Radius * stream.Turn
	local tangent = Vector3.new(-radial.Z * round, 1, radial.X * round).Unit
	attachment.CFrame = CFrame.fromMatrix(radial * stream.Radius + UP * height, tangent, radial)
end

-- Each stream climbs out of the floor and is born again after a gap; none is born unseen nor once it is going.
local function stepStreams(beam: TBeam, dt: number, canBear: boolean)
	for _, stream in beam.Streams do
		local line = stream.Beam
		if stream.Wait > 0 then
			stream.Wait -= dt
			if stream.Wait > 0 then continue end
			if not canBear then
				stream.Wait = Tune.STREAM_GAP.Max
				continue
			end
			stream.Wait = 0
			rebirth(stream)
		end
		stream.Height += stream.Climb * dt
		local headAt = math.min(stream.Height, stream.Top)
		local tailAt = math.max(stream.Height - stream.Length, 0)
		if tailAt >= headAt then
			line.Enabled = false
			stream.Wait = roll(Tune.STREAM_GAP)
			continue
		end
		placeStream(stream, stream.Tail, tailAt)
		placeStream(stream, stream.Head, headAt)
		local handle = (headAt - tailAt) * math.sqrt(1 + (stream.Radius * stream.Turn) ^ 2) / 3
		line.CurveSize0 = handle
		line.CurveSize1 = handle
		if not line.Enabled then line.Enabled = true end
	end
end

-- The column's lines that widen with distance (its halo, stroke and wide flow), by index.
local FAR_LINES = table.freeze({ true, true, false, false, true })

-- How much wider its far lines are drawn from where `view` looks, so it is seen across a map.
local function farOf(beam: TBeam, view: TView): number
	local away = (beam.Feet - view.Eye).Magnitude
	return 1 + Tune.FAR_GROW * math.clamp((away - Tune.FAR_FROM) / (Tune.FAR_FULL - Tune.FAR_FROM), 0, 1)
end

-- Its widths times `share`, its far lines `far` times more, written only when either moved a step.
local function setWidths(beam: TBeam, share: number, far: number)
	local shown = math.round(share * 60) / 60
	local farShown = math.round(far / Tune.FAR_STEP) * Tune.FAR_STEP
	if shown == beam.WidthShown and farShown == beam.FarShown then return end
	beam.WidthShown = shown
	beam.FarShown = farShown
	for index, line in beam.Column do
		local width = beam.Widths[index] * shown * (if FAR_LINES[index] then farShown else 1)
		line.Width0, line.Width1 = width, width
	end
end

-- Its streams gone until it is stirred again (Step's `isStill`), each to climb anew after a gap of its own.
local function restStreams(beam: TBeam)
	for _, stream in beam.Streams do
		if stream.Wait > 0 then continue end
		stream.Wait = roll(Tune.STREAM_GAP)
		stream.Beam.Enabled = false
	end
end

-- One frame of it at `clock`, `dt` on, in `view`; `isStill`: nobody is near it, so its column stands lit and nothing of it
-- moves or is thrown. Returns whether it still stands (false: let it go), and true second
-- on the frame it lands out of the sky.
function chestBeam.Step(beam: TBeam, clock: number, dt: number, view: TView, isStill: boolean?): (boolean, boolean)
	if isStill then
		restStreams(beam)
		setWidths(beam, 1, farOf(beam, view))
		return true, false
	end
	beam.Age += dt
	local isSeen = glowView.IsSeen(view, beam.Feet + UP * 4)
	local since = clock - beam.BornAt
	local share = 1
	local isLanding = false

	-- Striking down out of the sky: its foot falls from its top, accelerating, as wide as it will land.
	if not beam.IsLanded then
		local u = math.clamp(since / Tune.STRIKE, 0, 1)
		beam.Low.Position = UP * (beam.Tall * (1 - u * u))
		share = Tune.STRIKE_SWELL * (0.6 + 0.4 * u)
		if u >= 1 then
			beam.IsLanded = true
			isLanding = true
			beam.LightLevel = Tune.FLASH
			fxBudget.Emit(beam.Flash, 1, beam.Feet + UP)
			fxBudget.Emit(beam.Burst, Tune.LAND_PIXELS, beam.Feet + UP)
			fxBudget.Emit(beam.Ping, 1, beam.Feet)
		end
	else
		local landed = since - Tune.STRIKE
		share = 1 + (Tune.STRIKE_SWELL - 1) * math.exp(-landed * Tune.SETTLE)
		share *= 1 + Tune.BREATH * math.sin(beam.Age * Tune.BREATH_HZ * TAU)
	end

	local surgeFrom = beam.SurgeFrom
	if surgeFrom then
		local s = clock - surgeFrom
		share += Tune.SURGE * (Tune.SURGE_HELD + (1 - Tune.SURGE_HELD) * math.exp(-s * Tune.SURGE_DECAY))
	end

	local warnFrom = beam.WarnFrom
	if warnFrom and not surgeFrom then
		local span = math.max(beam.WarnUntil - warnFrom, 0.1)
		local u = math.clamp((clock - warnFrom) / span, 0, 1)
		local hz = Tune.WARN_HZ + (Tune.WARN_HZ_END - Tune.WARN_HZ) * u
		local phase = (clock - warnFrom) * (Tune.WARN_HZ + (hz - Tune.WARN_HZ) * 0.5)
		local blink = 0.5 + 0.5 * math.cos(phase * TAU)
		share *= 1 - (1 - Tune.WARN_DIP) * (1 - blink) * smoothstep(u * 4)
	end

	-- Falling into the chest: its top drops to the mouth, swelling then thinning out.
	local isGoing = false
	local collapseFrom = beam.CollapseFrom
	if collapseFrom then
		isGoing = true
		local c = clock - collapseFrom
		if c >= Tune.COLLAPSE + Tune.LINGER then return false, false end
		local u = math.clamp(c / Tune.COLLAPSE, 0, 1)
		beam.Top.Position = UP * (beam.Mouth + (beam.Tall - beam.Mouth) * (1 - u * u))
		beam.Low.Position = UP * (beam.Mouth * u)
		share *= (1 + Tune.COLLAPSE_SWELL * math.sin(math.pi * u)) * (1 - smoothstep(
			(c - Tune.COLLAPSE * 0.5) / (Tune.COLLAPSE * 0.6)
		))
	end
	-- Gone: it thins to nothing where it stands.
	local retractFrom = beam.RetractFrom
	if retractFrom then
		isGoing = true
		local r = clock - retractFrom
		if r >= Tune.RETRACT + Tune.LINGER then return false, false end
		share *= 1 - smoothstep(r / Tune.RETRACT)
	end
	setWidths(beam, math.max(share, 0), farOf(beam, view))

	-- What it throws into the air, only where it is seen and while it stands.
	local canBear = isSeen and beam.IsLanded and not isGoing
	stepStreams(beam, dt, canBear)
	if canBear then
		local motes = Tune.MOTES + Tune.MOTES_PER_GRADE * (beam.Grade - 1)
		if surgeFrom then
			motes *= Tune.SURGE_MOTES
		end
		local due = beam.MotesOwed + motes * dt
		local count = math.floor(due)
		beam.MotesOwed = due - count
		if count > 0 then fxBudget.Emit(beam.Motes, count, beam.Feet) end
		local sparksDue = beam.SparksOwed + Tune.SPARKS * dt
		local sparks = math.floor(sparksDue)
		beam.SparksOwed = sparksDue - sparks
		if sparks > 0 then fxBudget.Emit(beam.Sparks, sparks, beam.Feet) end
		if not surgeFrom and clock >= beam.PingAt then
			beam.PingAt = clock + Tune.PING_EVERY
			fxBudget.Emit(beam.Ping, 1, beam.Feet)
		end
	end

	local glow = if beam.IsLanded and not isGoing then Tune.GLOW else 0
	beam.LightLevel = glow + (beam.LightLevel - glow) * math.exp(-Tune.DECAY * dt)
	local light = math.round(beam.LightLevel * 40) / 40
	if light ~= beam.LightShown then
		beam.LightShown = light
		beam.Light.Brightness = light
	end

	return true, isLanding
end

-- Once a frame, at `scale` (the match's clock): its particles.
function chestBeam.StepFrame(scale: number)
	scaledEmitters.Set(particles, scale)
end

-- The view this frame (glowView's), for each beam's Step.
function chestBeam.View(): TView?
	local camera = Workspace.CurrentCamera
	return if camera then glowView.Frame(camera) else nil
end

return chestBeam
