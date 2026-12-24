-- The Crystal Eye's effects (CreaturesController's CrystalEye times them): the light drawn into its eye, the beam torn out of it
-- that strikes the floor before it and rakes out along its line, the rock thrown up on both sides as it passes, where it burns
-- out, the scorch that cools after, its light let loose when it is shot down holding it, and its blades. What it shares with
-- the family is creatureFx's. A rig (ribbons, the gather, the burn) is pooled and capped: every one runs emitters of its own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local creatureFx = require(script.Parent.creatureFx)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local crystalEyeFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local Tune = table.freeze({
	MAX_RIGS = 6,
	-- The ribbons' widths (studs), and how far toward the camera each one's ends stand, so they are drawn over one another in
	-- this order whatever the renderer sorts by (VFX.md 55).
	WIDTHS = table.freeze({ Glow = 9, Edge = 2.8, Body = 2.2, Stream = 1.9, Core = 0.6 }),
	LIFTS = table.freeze({ Glow = 0, Edge = 0.06, Body = 0.14, Stream = 0.24, Core = 0.34 }),
	STREAM_SPEED = 110,
	-- Lighting: PUNCH times as wide on its first frame, settling over PUNCH_SECONDS.
	PUNCH = 2.1,
	PUNCH_SECONDS = 0.18,
	-- It strikes the floor RAKE_FROM studs out and runs to its line's end in RAKE_SECONDS.
	RAKE_FROM = 7,
	RAKE_SECONDS = 0.17,
	THROB_HZ = Vector2.new(14, 31),
	THROB = Vector2.new(0.08, 0.05),
	-- Its end: the ribbons close, the outer ones first.
	COLLAPSE_SECONDS = 0.2,
	-- Against a wall it burns this high over the floor.
	WALL_UP = 1.7,
	LOOK_UP = 3.2,
	-- The gather: born on a sphere this far round the eye. It holds its breath for the last SILENCE before the shot.
	GATHER_REACH = 7.5,
	GATHER_FROM = 0.2,
	GATHER_RATE = 85,
	SILENCE = 0.1,
	GLOW_MOST = 8.5,
	TREMBLE = 0.28,
	-- The rock along the line: a burst every STEP studs as the beam passes, slabs pushed up at both edges every SLAB_STEP.
	STEP = 5,
	SLAB_STEP = 5.5,
	SLAB_SIDE = 2.3,
	SLAB_HOLD = 0.75,
	SLAB_SEEN = 110,
	-- While it burns, embers jump off the line this often.
	CRACKLE_EVERY = 0.045,
	-- The scorch: a joint every JOINT studs, off the line by up to JAG, cooling over COOL and gone over GONE.
	MAX_SCORCHES = 5,
	JOINT = 3.4,
	JAG = 0.75,
	COOL = 1.5,
	GONE = 1.1,
	COOL_STEP = 0.07,
	LIFT = 0.07,
	SHAKE = 1.5,
	FELT = 46,
	-- The flash on what is round it, near the camera only.
	LIGHT_SECONDS = 0.09,
	LIGHT_NEAR = 90,
})

type TRibbon = { Beam: Beam, A0: Attachment, A1: Attachment, Width: number, Lift: number }
type TRig = {
	Ribbons: { [string]: TRibbon },
	-- The sphere the light is drawn in from, and its middle.
	Host: Part,
	Mouth: Attachment,
	Motes: ParticleEmitter,
	Gather: ParticleEmitter,
	Crackle: ParticleEmitter,
	Glow: ParticleEmitter,
	GlowSize: number,
	Blast: ParticleEmitter,
	-- What it lets loose shot down: big slow pixels cooling as they fly, in a glow that outlasts them.
	Loose: ParticleEmitter,
	Afterglow: ParticleEmitter,
	Light: PointLight,
	LightLeft: number,
	-- Where it burns.
	End: Attachment,
	Burn: { ParticleEmitter },
}
export type TBeam = {
	Rig: TRig,
	PupilOf: () -> Vector3?,
	From: Vector3,
	Way: Vector3,
	Length: number,
	-- Where it burns out, and whether that is a wall.
	Finish: Vector3,
	IsWall: boolean,
	StartAt: number,
	FireAt: number,
	EndAt: number,
	-- The clock it was let go at, 0 while it holds.
	ClosedAt: number,
	HasFired: boolean,
	IsGathering: boolean,
	Thrown: number,
	CrackleAt: number,
	Shaken: number,
	Scorch: TScorch?,
}
type TScorch = {
	Stain: Beam,
	Glow: Beam,
	Cut: { Beam },
	-- The cut's joints, and the two ends the soft ones lie between.
	Ends: { Attachment },
	Start: Attachment,
	Front: Attachment,
	Points: { Vector3 },
	Distances: { number },
	Count: number,
	Shown: number,
	-- The clock the beam let go of it at, 0 while it burns.
	CoolsAt: number,
	NextAt: number,
	IsFree: boolean,
}

local rigs: { TRig } = {}
local rigCount = 0
local beams: { TBeam } = {}
local scorches: { TScorch } = {}
local clock = 0
local random = Random.new()
-- What the passing beam throws, a few copies taken in turn: one emitter moved and fired twice in a frame draws once.
type TWake = { At: Attachment, Fire: ParticleEmitter, Dust: ParticleEmitter, Chips: ParticleEmitter }
local wakes: { TWake } = {}
local wakeNext = 1
local WAKES = 4
local SCORCH_JOINTS = 15

local function attachment(name: string, parent: Instance): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.Parent = parent
	return made
end

local function newRibbon(name: string): TRibbon
	local a0, a1 = attachment(`EyeBeam{name}0`, Workspace.Terrain), attachment(`EyeBeam{name}1`, Workspace.Terrain)
	local beam = Instance.new("Beam")
	beam.Name = `EyeBeam{name}`
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return { Beam = beam, A0 = a0, A1 = a1, Width = Tune.WIDTHS[name], Lift = Tune.LIFTS[name] }
end

local function newRibbons(): { [string]: TRibbon }
	local made: { [string]: TRibbon } = {}
	for name in Tune.WIDTHS :: { [string]: number } do
		made[name] = newRibbon(name)
	end
	-- The body is red paint and only the heart is light: red added over a pale floor is orange, over a bright one white.
	local glow = made.Glow.Beam
	glow.Color = ColorSequence.new(C.RED)
	-- A soft picture stretched along it: a plain ribbon of haze is a pane of glass beside it.
	glow.Texture = SPRITES.SOFT
	glow.TextureMode = Enum.TextureMode.Stretch
	glow.TextureLength = 1
	glow.TextureSpeed = 0
	glow.Transparency = NumberSequence.new(0.35)
	glow.LightEmission = 1
	local edge = made.Edge.Beam
	edge.Color = ColorSequence.new(C.RED_DARK, C.RED_DEEP)
	edge.Transparency = NumberSequence.new(0.2)
	edge.LightEmission = 0
	local body = made.Body.Beam
	body.Color = ColorSequence.new(C.RED)
	body.Transparency = NumberSequence.new(0)
	body.LightEmission = 0.1
	body.Brightness = 1.5
	local stream = made.Stream.Beam
	stream.Texture = SPRITES.BLOCK
	stream.TextureMode = Enum.TextureMode.Wrap
	stream.TextureLength = 3.2
	stream.TextureSpeed = Tune.STREAM_SPEED / 3.2
	stream.Color = ColorSequence.new(C.RED)
	stream.Transparency = NumberSequence.new(0.3)
	stream.LightEmission = 1
	local core = made.Core.Beam
	core.Color = ColorSequence.new(C.RED_HOT)
	core.Transparency = NumberSequence.new(0)
	core.LightEmission = 1
	core.Brightness = 2
	return made
end

-- Pixels and thin streaks born on the sphere's skin flying into its middle, a life of its radius over their speed.
local function inward(emitter: ParticleEmitter, speed: number)
	emitter.Shape = Enum.ParticleEmitterShape.Sphere
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	emitter.LockedToPart = true
	local life = Tune.GATHER_REACH / speed
	emitter.Lifetime = NumberRange.new(life * 0.88, life * 0.96)
	emitter.Speed = NumberRange.new(speed)
	emitter.SpreadAngle = Vector2.zero
end

local function newRig(): TRig
	local host = Instance.new("Part")
	host.Name = "EyeGather"
	host.Shape = Enum.PartType.Ball
	host.Size = Vector3.one * Tune.GATHER_REACH * 2
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	local mouth = attachment("Mouth", host)

	local motes = creatureFx.NewEmitter("Motes", SPRITES.BLOCK, host)
	inward(motes, 17)
	motes.Size = numbers({ 0, 0.4, 0.5, 1, 1, 0.35 })
	motes.Transparency = numbers({ 0, 1, 0.2, 0, 0.85, 0, 1, 0.3 })
	motes.Color = ramp(C.RED_DEEP, C.RED, C.RED_HOT)
	motes.LightEmission = 0.9
	motes.Brightness = 1.8

	local gather = creatureFx.NewEmitter("Gather", SPRITES.BLOCK, host)
	inward(gather, 26)
	gather.Orientation = Enum.ParticleOrientation.VelocityParallel
	gather.Squash = NumberSequence.new(-3)
	gather.Size = numbers({ 0, 0.2, 0.5, 0.5, 1, 0.2 })
	gather.Transparency = numbers({ 0, 1, 0.25, 0.1, 0.85, 0, 1, 0.6 })
	gather.Color = ramp(C.RED_DEEP, C.RED, C.RED_HOT)
	gather.LightEmission = 1
	gather.Brightness = 2

	-- Light spat out under the lid as it fills.
	local crackle = creatureFx.NewEmitter("Crackle", SPRITES.BLOCK, mouth)
	crackle.Lifetime = NumberRange.new(0.14, 0.26)
	crackle.Speed = NumberRange.new(8, 17)
	crackle.Drag = 6
	crackle.Size = numbers({ 0, 0.5, 1, 0 })
	crackle.Color = ramp(C.RED_HOT, C.RED)
	crackle.LightEmission = 1

	local glow = creatureFx.NewEmitter("EyeGlow", SPRITES.SOFT, mouth)
	glow.LockedToPart = true
	glow.Rate = 24
	glow.Lifetime = NumberRange.new(0.11, 0.13)
	glow.Speed = NumberRange.new(0)
	glow.Transparency = numbers({ 0, 0.35, 1, 0.75 })
	glow.Color = ramp(C.RED, C.RED_DEEP)
	glow.LightEmission = 0.8
	glow.ZOffset = 1

	-- The shot's first frame: long bars and pixels thrown out along the beam.
	local blast = creatureFx.NewEmitter("Blast", SPRITES.BLOCK, mouth)
	blast.EmissionDirection = Enum.NormalId.Front
	blast.SpreadAngle = Vector2.new(34, 34)
	blast.Orientation = Enum.ParticleOrientation.VelocityParallel
	blast.Squash = numbers({ 0, -3.4, 1, -1.6 })
	blast.Lifetime = NumberRange.new(0.12, 0.2)
	blast.Speed = NumberRange.new(60, 110)
	blast.Drag = 5
	blast.Size = numbers({ 0, 1, 1, 0.35 })
	blast.Color = ramp(C.RED_HOT, C.STEEL, C.RED)
	blast.LightEmission = 1
	blast.Brightness = 2

	local loose = creatureFx.NewEmitter("Loose", SPRITES.BLOCK, mouth)
	loose.Lifetime = NumberRange.new(0.45, 0.9)
	loose.Speed = NumberRange.new(14, 46)
	loose.Drag = 4.5
	loose.Acceleration = Vector3.new(0, 3, 0)
	loose.Size = numbers({ 0, 1.1, 0.2, 2.2, 0.65, 1.5, 1, 0 })
	loose.Color = ramp(C.RED_HOT, C.RED, C.RED, C.RED_DEEP, C.RED_DARK)
	loose.LightEmission = 0.4
	loose.Brightness = 1.7
	local afterglow = creatureFx.NewEmitter("Afterglow", SPRITES.SOFT, mouth)
	afterglow.Lifetime = NumberRange.new(0.4, 0.5)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 15, 0.3, 19, 1, 21 })
	afterglow.Transparency = numbers({ 0, 0.35, 0.4, 0.6, 1, 1 })
	afterglow.Color = ramp(C.RED, C.RED_DEEP)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5

	local light = Instance.new("PointLight")
	light.Color = C.RED
	light.Range = 26
	light.Brightness = 0.8
	light.Enabled = false
	light.Parent = host
	host.Parent = Workspace.Terrain

	local finish = attachment("EyeBeamEnd", Workspace.Terrain)
	-- A block of light under the beam's end, so it is never a cut ribbon.
	local heart = creatureFx.NewEmitter("Heart", SPRITES.SOFT, finish)
	heart.Rate = 26
	heart.Lifetime = NumberRange.new(0.08, 0.12)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 5.4, 1, 2.6 })
	heart.Transparency = numbers({ 0, 0.3, 1, 0.8 })
	heart.Color = ramp(C.RED_HOT, C.RED)
	heart.LightEmission = 1
	heart.ZOffset = 0.6

	local spray = creatureFx.NewEmitter("Spray", SPRITES.BLOCK, finish)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.SpreadAngle = Vector2.new(62, 62)
	spray.Rate = 60
	spray.Lifetime = NumberRange.new(0.3, 0.55)
	spray.Speed = NumberRange.new(16, 38)
	spray.Drag = 3
	spray.Acceleration = Vector3.new(0, -34, 0)
	spray.Size = numbers({ 0, 0.55, 0.3, 0.9, 1, 0 })
	spray.Color = ramp(C.RED_HOT, C.STEEL, C.RED, C.RED_DARK)
	spray.LightEmission = 0.5
	spray.Brightness = 1.6

	local streaks = creatureFx.NewEmitter("Streaks", SPRITES.BLOCK, finish)
	streaks.EmissionDirection = Enum.NormalId.Top
	streaks.SpreadAngle = Vector2.new(70, 70)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = numbers({ 0, -2.6, 1, -1.2 })
	streaks.Rate = 34
	streaks.Lifetime = NumberRange.new(0.14, 0.24)
	streaks.Speed = NumberRange.new(38, 66)
	streaks.Drag = 3
	streaks.Size = numbers({ 0, 0.7, 1, 0.25 })
	streaks.Color = ramp(C.RED_HOT, C.STEEL, C.RED)
	streaks.LightEmission = 1
	streaks.Brightness = 1.9

	local smoke = creatureFx.NewEmitter("Smoke", SPRITES.PUFF, finish)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.SpreadAngle = Vector2.new(40, 40)
	smoke.Rate = 12
	smoke.Lifetime = NumberRange.new(0.7, 1.1)
	smoke.Speed = NumberRange.new(5, 11)
	smoke.Drag = 2
	smoke.Size = numbers({ 0, 1.2, 1, 3.6 })
	smoke.Transparency = numbers({ 0, 1, 0.15, 0.4, 1, 1 })
	smoke.Color = ramp(C.RED_DEEP, C.ROCK_DEEP, C.ROCK_DEEP)
	smoke.LightEmission = 0

	return {
		Ribbons = newRibbons(),
		Host = host,
		Mouth = mouth,
		Motes = motes,
		Gather = gather,
		Crackle = crackle,
		Glow = glow,
		GlowSize = 0,
		Blast = blast,
		Loose = loose,
		Afterglow = afterglow,
		Light = light,
		LightLeft = 0,
		End = finish,
		Burn = { heart, spray, streaks, smoke },
	}
end

local function newWake(): TWake
	local at = attachment("EyeWake", Workspace.Terrain)
	-- What the beam lifts off the floor as it passes: fire out of the cut, rock dust to both sides, chips of the floor.
	local fire = creatureFx.NewEmitter("WakeFire", SPRITES.BLOCK, at)
	fire.EmissionDirection = Enum.NormalId.Top
	fire.SpreadAngle = Vector2.new(38, 38)
	fire.Lifetime = NumberRange.new(0.3, 0.6)
	fire.Speed = NumberRange.new(16, 34)
	fire.Drag = 4
	fire.Size = numbers({ 0, 0.7, 0.25, 1.25, 0.7, 0.8, 1, 0 })
	fire.Color = ramp(C.RED_HOT, C.STEEL, C.RED, C.RED_DEEP, C.RED_DARK)
	fire.LightEmission = 0.45
	fire.Brightness = 1.6
	local dust = creatureFx.NewEmitter("WakeDust", SPRITES.PUFF, at)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Lifetime = NumberRange.new(0.5, 0.9)
	dust.Speed = NumberRange.new(8, 17)
	dust.Drag = 4.5
	dust.Size = numbers({ 0, 1.2, 0.3, 2.6, 1, 3.4 })
	dust.Transparency = numbers({ 0, 0.25, 0.6, 0.5, 1, 1 })
	dust.Color = ramp(C.ROCK_PALE, C.ROCK)
	dust.LightEmission = 0
	local chips = creatureFx.NewEmitter("WakeChips", SPRITES.BLOCK, at)
	chips.EmissionDirection = Enum.NormalId.Top
	chips.SpreadAngle = Vector2.new(48, 48)
	chips.Lifetime = NumberRange.new(0.5, 0.85)
	chips.Speed = NumberRange.new(16, 30)
	chips.Acceleration = Vector3.new(0, -64, 0)
	chips.Size = numbers({ 0, 0.55, 1, 0.32 })
	chips.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
	chips.LightEmission = 0
	return { At = at, Fire = fire, Dust = dust, Chips = chips }
end

local function wake(at: Vector3, fire: number, dust: number, chips: number)
	local found = wakes[wakeNext]
	if not found then
		found = newWake()
		wakes[wakeNext] = found
	end
	wakeNext = wakeNext % WAKES + 1
	found.At.WorldCFrame = CFrame.new(at)
	-- Never with 0: a burst this small is always given one.
	if fire > 0 then fxBudget.Emit(found.Fire, fire, at) end
	if dust > 0 then fxBudget.Emit(found.Dust, dust, at) end
	if chips > 0 then fxBudget.Emit(found.Chips, chips, at) end
end

-- ============================== The scorch

local function flatBeam(name: string, a0: Attachment, a1: Attachment, emission: number): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = false
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = emission
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return beam
end

-- Stain and Glow are one soft picture each, stretched over the whole line, so they have no edge and no joints; the cut
-- is the jagged line down their middle, pinched at every joint.
local LAYERS = table.freeze({
	Stain = table.freeze({ Width = 9, Clear = 0.12, Lift = 0 }),
	Glow = table.freeze({ Width = 7, Clear = 0.25, Lift = 0.02 }),
	Cut = table.freeze({ Width = 0.75, Clear = 0, Lift = 0.04 }),
})
local PINCH = NumberRange.new(0.25, 1.35)
local SOOT = Color3.fromRGB(26, 12, 20)
local HEATS = table.freeze({ Color3.fromRGB(255, 138, 66), C.RED, C.RED_DEEP, C.RED_DARK, SOOT })

local function heatAt(share: number): Color3
	local at = math.clamp(share, 0, 1) * (#HEATS - 1)
	local index = math.min(math.floor(at), #HEATS - 2)
	return HEATS[index + 1]:Lerp(HEATS[index + 2], at - index)
end

local function paint(beam: Beam, color: Color3, clear: number)
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(clear)
end

local function paintCut(scorch: TScorch, color: Color3, clear: number)
	local colors, clears = ColorSequence.new(color), NumberSequence.new(clear)
	for i = 1, scorch.Count - 1 do
		scorch.Cut[i].Color = colors
		scorch.Cut[i].Transparency = clears
	end
end

local function hideScorch(scorch: TScorch)
	scorch.IsFree = true
	scorch.Stain.Enabled = false
	scorch.Glow.Enabled = false
	for _, beam in scorch.Cut do
		beam.Enabled = false
	end
end

local function newScorch(): TScorch
	local start, front = attachment("EyeScorch0", Workspace.Terrain), attachment("EyeScorch1", Workspace.Terrain)
	local stain, glow = flatBeam("EyeStain", start, front, 0), flatBeam("EyeGlow", start, front, 0.8)
	for name, beam in { Stain = stain, Glow = glow } :: { [string]: Beam } do
		beam.Texture = SPRITES.SOFT
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.Width0 = LAYERS[name].Width
		beam.Width1 = LAYERS[name].Width
	end
	glow.ZOffset = 0.02
	local ends = table.create(SCORCH_JOINTS)
	for i = 1, SCORCH_JOINTS do
		ends[i] = attachment("EyeCut", Workspace.Terrain)
	end
	local cut = table.create(SCORCH_JOINTS - 1)
	for i = 1, SCORCH_JOINTS - 1 do
		cut[i] = flatBeam("EyeCut", ends[i], ends[i + 1], 0.15)
		cut[i].ZOffset = 0.04
	end
	return {
		Stain = stain,
		Glow = glow,
		Cut = cut,
		Ends = ends,
		Start = start,
		Front = front,
		Points = {},
		Distances = {},
		Count = 0,
		Shown = 0,
		CoolsAt = 0,
		NextAt = 0,
		IsFree = true,
	}
end

local function takeScorch(): TScorch
	local oldest = nil
	for _, scorch in scorches do
		if scorch.IsFree then return scorch end
		if scorch.CoolsAt > 0 and (not oldest or scorch.CoolsAt < oldest.CoolsAt) then oldest = scorch end
	end
	if #scorches >= Tune.MAX_SCORCHES and oldest then
		hideScorch(oldest)
		return oldest
	end
	local made = newScorch()
	table.insert(scorches, made)
	return made
end

-- Flat on the floor at `point`, on toward `way`: a Beam's width runs along its attachments' Y.
local function flatAt(point: Vector3, way: Vector3): CFrame
	return CFrame.fromMatrix(point, way, way:Cross(UP).Unit)
end

-- The line's joints put down on the floor under them, where they stay: a look down for each, once.
local function layScorch(beam: TBeam): TScorch
	local scorch = takeScorch()
	local length = beam.Length - Tune.RAKE_FROM * 0.5
	local count = math.clamp(math.ceil(length / Tune.JOINT) + 1, 2, SCORCH_JOINTS)
	local side = beam.Way:Cross(UP)
	table.clear(scorch.Points)
	table.clear(scorch.Distances)
	for i = 1, count do
		local along = Tune.RAKE_FROM * 0.5 + length * (i - 1) / (count - 1)
		local isEnd = i == 1 or i == count
		local at = beam.From + beam.Way * along + side * (if isEnd then 0 else random:NextNumber(-Tune.JAG, Tune.JAG))
		local _, floor = creatureFx.FloorAt(at)
		scorch.Points[i] = floor or at
		scorch.Distances[i] = along
	end
	scorch.Count = count
	scorch.Shown = 0
	scorch.CoolsAt = 0
	scorch.NextAt = 0
	scorch.IsFree = false

	local wide = 0.2
	for i, point in scorch.Points do
		local way = (scorch.Points[math.min(i + 1, count)] - scorch.Points[math.max(i - 1, 1)]).Unit
		scorch.Ends[i].WorldCFrame = flatAt(point + UP * (Tune.LIFT + LAYERS.Cut.Lift), way)
		if i == count then break end
		local next = if i == count - 1 then 0.2 else random:NextNumber(PINCH.Min, PINCH.Max)
		scorch.Cut[i].Width0 = LAYERS.Cut.Width * wide
		scorch.Cut[i].Width1 = LAYERS.Cut.Width * next
		wide = next
	end
	scorch.Start.WorldCFrame = flatAt(scorch.Points[1] + UP * Tune.LIFT, beam.Way)
	scorch.Front.WorldCFrame = scorch.Start.WorldCFrame
	paint(scorch.Stain, SOOT, LAYERS.Stain.Clear)
	paint(scorch.Glow, C.RED, LAYERS.Glow.Clear)
	paintCut(scorch, heatAt(0), LAYERS.Cut.Clear)
	scorch.Stain.Enabled = true
	scorch.Glow.Enabled = true
	return scorch
end

-- As much of the scorch as the beam has reached.
local function showScorch(scorch: TScorch, reach: number)
	if scorch.Shown >= scorch.Count - 1 then return end
	while scorch.Shown < scorch.Count - 1 and scorch.Distances[scorch.Shown + 1] <= reach do
		scorch.Shown += 1
		scorch.Cut[scorch.Shown].Enabled = true
	end
	local first = scorch.Points[1]
	local span = scorch.Points[scorch.Count] - first
	local share = math.clamp((reach - scorch.Distances[1]) / math.max(scorch.Distances[scorch.Count], 1), 0.05, 1)
	if scorch.Shown >= scorch.Count - 1 then share = 1 end
	scorch.Front.WorldCFrame = flatAt(first + span * share + UP * Tune.LIFT, span.Unit)
end

-- Cooling to soot, then gone: written in steps, not every frame.
local function stepScorch(scorch: TScorch)
	if scorch.IsFree or scorch.CoolsAt <= 0 or clock < scorch.NextAt then return end
	scorch.NextAt = clock + Tune.COOL_STEP
	local age = clock - scorch.CoolsAt
	if age < Tune.COOL then
		local share = age / Tune.COOL
		paintCut(scorch, heatAt(0.15 + 0.85 * share), 0)
		paint(scorch.Glow, C.RED:Lerp(C.RED_DARK, share), LAYERS.Glow.Clear + (1 - LAYERS.Glow.Clear) * share)
		return
	end
	local gone = (age - Tune.COOL) / Tune.GONE
	if gone >= 1 then
		hideScorch(scorch)
		return
	end
	scorch.Glow.Enabled = false
	paintCut(scorch, SOOT, gone)
	paint(scorch.Stain, SOOT, LAYERS.Stain.Clear + (1 - LAYERS.Stain.Clear) * gone)
end

-- ============================== The beam

local function flash(rig: TRig)
	if not creatureFx.IsNear(rig.Host.Position, Tune.LIGHT_NEAR) then return end
	rig.LightLeft = Tune.LIGHT_SECONDS
	rig.Light.Enabled = true
end

local function setGather(beam: TBeam, isOn: boolean)
	if beam.IsGathering == isOn then return end
	beam.IsGathering = isOn
	local rig = beam.Rig
	rig.Motes.Enabled = isOn
	rig.Gather.Enabled = isOn
	rig.Crackle.Enabled = isOn
end

local function setGlow(rig: TRig, size: number)
	-- In steps, never every frame: each is a new sequence.
	local rounded = math.round(size * 4) / 4
	if rig.GlowSize == rounded then return end
	rig.GlowSize = rounded
	rig.Glow.Enabled = rounded > 0
	if rounded > 0 then rig.Glow.Size = NumberSequence.new(rounded) end
end

local function freeRig(rig: TRig)
	for _, ribbon in rig.Ribbons do
		ribbon.Beam.Enabled = false
	end
	for _, emitter in rig.Burn do
		emitter.Enabled = false
	end
	rig.Motes.Enabled = false
	rig.Gather.Enabled = false
	rig.Crackle.Enabled = false
	setGlow(rig, 0)
	table.insert(rigs, rig)
end

-- A beam on its way down the line from `from` to `to` (on the floor), out of `pupilOf`'s spot each frame (nil: where that eye
-- would be), burning from `seconds` from now for `burn`. Nil with every rig out.
function crystalEyeFx.Begin(pupilOf: () -> Vector3?, from: Vector3, to: Vector3, seconds: number, burn: number): TBeam?
	local flat = (to - from) * FLAT
	local length = flat.Magnitude
	if length < 1 then return nil end
	local rig = table.remove(rigs)
	if not rig then
		if rigCount >= Tune.MAX_RIGS then return nil end
		rigCount += 1
		rig = newRig()
	end

	local way = flat / length
	-- The server cut the line at a wall: whether that is what ends it.
	local wall = sightCast(from + UP * Tune.LOOK_UP, way * (length + 1.5))
	local _, floor = creatureFx.FloorAt(to)
	local held = rig :: TRig
	local beam: TBeam = {
		Rig = held,
		PupilOf = pupilOf,
		From = from,
		Way = way,
		Length = length,
		Finish = if wall then Vector3.new(wall.Position.X, from.Y + Tune.WALL_UP, wall.Position.Z) else floor or to,
		IsWall = wall ~= nil,
		StartAt = clock,
		FireAt = clock + seconds,
		EndAt = clock + seconds + burn,
		ClosedAt = 0,
		HasFired = false,
		IsGathering = false,
		Thrown = 0,
		CrackleAt = 0,
		Shaken = 0,
		Scorch = nil,
	}
	for name, ribbon in held.Ribbons do
		ribbon.Width = Tune.WIDTHS[name]
	end
	table.insert(beams, beam)
	return beam
end

-- The slabs its passing breaks out of the floor at both edges of the line, each as it gets there.
local function breakFloor(beam: TBeam)
	local middle = beam.From + beam.Way * (beam.Length * 0.5)
	if not creatureFx.IsNear(middle, Tune.SLAB_SEEN) then return end
	local share = fxBudget.Share()
	local color = creatureFx.FloorAt(middle)
	local templates = creatureFx.Rubble()
	local pool = creatureFx.Slabs()
	local side = beam.Way:Cross(UP)
	local pace = Tune.RAKE_SECONDS / beam.Length
	local along = Tune.RAKE_FROM
	local hand = 1
	while along < beam.Length - 1 do
		hand = -hand
		if random:NextNumber() <= share then
			local spot = beam.From
				+ beam.Way * (along + random:NextNumber(-1, 1))
				+ side * (hand * (Tune.SLAB_SIDE + random:NextNumber(0, 0.5)))
			local facing = spot - side * (hand * 1.6) + UP * 1.1
			brokenFloor.Push(
				pool,
				templates[random:NextInteger(1, 2)],
				color,
				spot,
				facing,
				along * pace,
				Tune.SLAB_HOLD + random:NextNumber(0, 0.5)
			)
		end
		along += Tune.SLAB_STEP * 0.5
	end
end

local function fire(beam: TBeam, pupil: Vector3)
	beam.HasFired = true
	local rig = beam.Rig
	setGather(beam, false)
	setGlow(rig, Tune.GLOW_MOST)
	rig.Mouth.WorldCFrame = CFrame.lookAt(pupil, pupil + beam.Way)
	fxBudget.Emit(rig.Blast, 16, pupil)
	creatureFx.Burst("Core", 1, pupil)
	creatureFx.Burst("Glow", 2, pupil)
	creatureFx.Burst("Pixels", 12, pupil, beam.Way + UP * 0.3)
	flash(rig)
	creatureFx.Shake(beam.From + beam.Way * 6, Tune.SHAKE, Tune.FELT)
	for _, ribbon in rig.Ribbons do
		ribbon.Beam.Enabled = true
	end
	local share = fxBudget.Share()
	for _, emitter in rig.Burn do
		emitter.Enabled = share > 0.5 or emitter.Name == "Heart"
	end
	beam.Scorch = layScorch(beam)
	breakFloor(beam)
	-- The kick lifts the dust from under it.
	creatureFx.Ring("RingRock", 1, beam.From, 0.5)
end

-- The ribbons from `pupil` to `finish`, `width` times as wide; `closing` 0 to 1 as they shut, the outer ones first.
local function drawRibbons(beam: TBeam, pupil: Vector3, finish: Vector3, width: number, closing: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	local toEye0, toEye1 = (eye - pupil).Unit, (eye - finish).Unit
	for name, ribbon in beam.Rig.Ribbons do
		local shut = if closing <= 0 then 1 elseif name == "Core" then 1 - closing else math.max(1 - closing * 1.7, 0)
		local wide = ribbon.Width * width * shut
		ribbon.A0.WorldPosition = pupil + toEye0 * ribbon.Lift
		ribbon.A1.WorldPosition = finish + toEye1 * ribbon.Lift
		ribbon.Beam.Width0 = wide * 0.82
		ribbon.Beam.Width1 = wide * 1.12
	end
end

local function charge(beam: TBeam, pupil: Vector3)
	local rig = beam.Rig
	local since, left = clock - beam.StartAt, beam.FireAt - clock
	local fill = math.clamp(since / math.max(beam.FireAt - beam.StartAt, 1e-3), 0, 1)
	setGather(beam, since >= Tune.GATHER_FROM and left > Tune.SILENCE)
	if beam.IsGathering then
		local rate = Tune.GATHER_RATE * fxBudget.Share()
		rig.Motes.Rate = rate * (0.3 + 0.7 * fill)
		rig.Gather.Rate = rate * (0.4 + 0.9 * fill * fill)
		rig.Crackle.Rate = rate * fill * fill
	end
	-- Its last breath: the light squeezed down to a spark behind the shut lid, then the shot.
	local held = if left < Tune.SILENCE then 0.35 else 1
	setGlow(rig, Tune.GLOW_MOST * (0.15 + 0.85 * fill * fill) * held)
	local tremble = Tune.TREMBLE * fill * fill
	rig.Host.CFrame =
		CFrame.new(pupil + Vector3.new(math.sin(clock * 53), math.sin(clock * 47), math.cos(clock * 61)) * tremble)
	-- The floor under it shakes loose, harder as it fills.
	if clock >= beam.CrackleAt then
		beam.CrackleAt = clock + 0.24 - 0.12 * fill
		local spot = beam.From
			+ Vector3.new(random:NextNumber(-3.5, 3.5), 0.1, random:NextNumber(-3.5, 3.5))
			+ beam.Way * (3 * fill)
		creatureFx.Burst("Gravel", if fill > 0.6 then 3 else 1, spot)
	end
end

local function burn(beam: TBeam, pupil: Vector3)
	local rig = beam.Rig
	local age = clock - beam.FireAt
	local rake = math.clamp(age / Tune.RAKE_SECONDS, 0, 1)
	-- Fast off the mark: most of the line in the first half of it.
	local eased = 1 - (1 - rake) * (1 - rake)
	local reach = Tune.RAKE_FROM + (beam.Length - Tune.RAKE_FROM) * eased
	local finish = if rake >= 1
		then beam.Finish
		else beam.From + beam.Way * reach + UP * ((beam.Finish.Y - beam.From.Y) * eased * eased)

	while
		beam.Thrown * Tune.STEP + Tune.RAKE_FROM <= reach and beam.Thrown * Tune.STEP + Tune.RAKE_FROM < beam.Length
	do
		wake(beam.From + beam.Way * (Tune.RAKE_FROM + beam.Thrown * Tune.STEP), 7, 2, 4)
		beam.Thrown += 1
		-- Two a frame at most: the copies are taken in turn.
		if beam.Thrown % 2 == 0 then break end
	end
	if beam.Scorch then showScorch(beam.Scorch, reach) end

	local punch = 1 + (Tune.PUNCH - 1) * math.max(1 - age / Tune.PUNCH_SECONDS, 0) ^ 2
	local throb = Tune.THROB.X * math.sin(clock * 2 * math.pi * Tune.THROB_HZ.X)
		+ Tune.THROB.Y * math.sin(clock * 2 * math.pi * Tune.THROB_HZ.Y)
	drawRibbons(beam, pupil, finish, punch + throb, 0)
	rig.Host.CFrame = CFrame.new(pupil)
	setGlow(rig, Tune.GLOW_MOST * (0.75 + 0.25 * punch) * 0.8)
	rig.End.WorldCFrame = if beam.IsWall and rake >= 1
		then CFrame.lookAt(finish, finish - beam.Way) * CFrame.Angles(-math.pi / 2, 0, 0)
		else CFrame.new(finish + UP * 0.15)

	if clock >= beam.CrackleAt then
		beam.CrackleAt = clock + Tune.CRACKLE_EVERY
		local side = beam.Way:Cross(UP) * (random:NextNumber(-1, 1) * 1.7)
		wake(
			beam.From + beam.Way * random:NextNumber(4, math.max(reach, 5)) + side,
			4,
			if random:NextNumber() < 0.3 then 1 else 0,
			0
		)
	end
	-- Felt all the while by whoever stands by the line, in beats: a shake a frame would pile up.
	if clock >= beam.Shaken then
		beam.Shaken = clock + 0.16
		local camera = Workspace.CurrentCamera
		if camera then
			local along = math.clamp((camera.Focus.Position - beam.From):Dot(beam.Way), 0, reach)
			creatureFx.Shake(beam.From + beam.Way * along, 0.55, 22)
		end
	end
end

local function letGo(beam: TBeam, isWhole: boolean)
	beam.ClosedAt = clock
	local rig = beam.Rig
	setGather(beam, false)
	setGlow(rig, 0)
	for _, emitter in rig.Burn do
		emitter.Enabled = false
	end
	local scorch = beam.Scorch
	if scorch then scorch.CoolsAt = clock end
	if not isWhole then return end
	-- What it burned smokes, and the line gives off its last embers a beat after.
	creatureFx.Burst("Embers", 9, beam.Finish)
	wake(beam.Finish, 5, 4, 3)
	creatureFx.Later(0.12, function()
		creatureFx.Burst("Embers", 8, beam.From + beam.Way * (beam.Length * 0.6))
	end)
	creatureFx.Later(0.24, function()
		creatureFx.Burst("Embers", 6, beam.From + beam.Way * (beam.Length * 0.3))
	end)
end

-- Beam `beam` is over before its time. Shot down holding it (`isKilled`), all it had drawn in goes off in its face.
function crystalEyeFx.Stop(beam: TBeam, isKilled: boolean)
	if beam.ClosedAt > 0 then return end
	local rig = beam.Rig
	-- Its body is thrown up and back as it dies.
	local at = rig.Host.Position + UP
	letGo(beam, false)
	if not isKilled then return end
	local fill = math.clamp((clock - beam.StartAt) / math.max(beam.FireAt - beam.StartAt, 1e-3), 0.25, 1)
	rig.Mouth.WorldCFrame = CFrame.new(at)
	fxBudget.Emit(rig.Loose, math.ceil(34 * fill), at)
	fxBudget.Emit(rig.Afterglow, 1, at)
	creatureFx.Burst("Core", 2, at)
	creatureFx.Burst("Glow", 2, at)
	creatureFx.Burst("Bars", math.ceil(20 * fill), at)
	creatureFx.Burst("Sparks", math.ceil(16 * fill), at)
	flash(rig)
	creatureFx.Shake(at, 1.7 * fill, 50)
	creatureFx.Ring("RingRock", 2, beam.From, 0.7)
	-- The floor under it goes too, and then its shell.
	creatureFx.Crater(beam.From + beam.Way, 3 + 2.5 * fill, 0.7, 0.45)
	creatureFx.Later(0.06, function()
		creatureFx.Burst("Bone", 18, at)
		creatureFx.Burst("Pixels", math.ceil(16 * fill), at)
	end)
	creatureFx.Later(0.2, function()
		creatureFx.Burst("Embers", math.ceil(24 * fill), at)
	end)
end

-- It burned a player at `at`.
function crystalEyeFx.Burned(at: Vector3)
	creatureFx.Burst("Core", 1, at)
	creatureFx.Burst("Sparks", 9, at)
	creatureFx.Burst("Pixels", 8, at)
end

-- Its two blades through the floor at `left`, then `right` a hair later.
function crystalEyeFx.Stab(left: Vector3, right: Vector3)
	local color = creatureFx.FloorAt(left)
	local function through(at: Vector3, other: Vector3)
		wake(at, 0, 4, 9)
		creatureFx.Shake(at, 0.8, 26)
		if not creatureFx.IsNear(at, 60) then return end
		local out = (at - other).Unit
		local templates = creatureFx.Rubble()
		for i = 0, if fxBudget.Share() > 0.5 then 2 else 0 do
			local way = CFrame.fromAxisAngle(UP, (i - 1) * 1.15) * out
			local spot = at + way * 1.25
			brokenFloor.Push(creatureFx.Slabs(), templates[1], color, spot, at + UP * 1.4, 0.01 * i, 0.55)
		end
	end
	through(left, right)
	creatureFx.Burst("Sparks", 7, left + UP * 0.3)
	creatureFx.Later(0.034, function()
		through(right, left)
		creatureFx.Burst("Sparks", 7, right + UP * 0.3)
	end)
end

function crystalEyeFx.Step(dt: number)
	clock += dt
	for i = #beams, 1, -1 do
		local beam = beams[i]
		local rig = beam.Rig
		if rig.LightLeft > 0 then
			rig.LightLeft -= dt
			if rig.LightLeft <= 0 then rig.Light.Enabled = false end
		end
		if beam.ClosedAt <= 0 and clock >= beam.EndAt then letGo(beam, true) end
		local pupil = beam.PupilOf() or rig.Host.Position

		if beam.ClosedAt > 0 then
			local closing = (clock - beam.ClosedAt) / Tune.COLLAPSE_SECONDS
			if closing < 1 then
				if beam.HasFired then drawRibbons(beam, pupil, beam.Finish, 1, closing) end
				continue
			end
			rig.Light.Enabled = false
			rig.LightLeft = 0
			freeRig(rig)
			beams[i] = beams[#beams]
			beams[#beams] = nil
			continue
		end
		if clock < beam.FireAt then
			charge(beam, pupil)
			continue
		end
		if not beam.HasFired then fire(beam, pupil) end
		burn(beam, pupil)
	end
	for _, scorch in scorches do
		stepScorch(scorch)
	end
end

return crystalEyeFx
