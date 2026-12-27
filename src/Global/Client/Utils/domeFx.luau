-- Scalable energy domes in the house look (Assets/effects/dome, VFX.md 89): half a ball of flat facets with a glowing
-- rim on the floor, a honeycomb painted whole over the shell's own UVs (dome/seamless: no line ever breaks, and the
-- shell turns to move it) and a line of light running down it from its crown to the floor, rings of the `Sweep` tile
-- stepped one whole pixel at a time. It rises on a snappy
-- spring with a floor shockwave, shimmers with hexagonal impact ripples when shots or abilities strike it from inside,
-- blinks faster over its last seconds, and bursts outward in a shockwave when it drops.
--
-- Any system (the upgrade pod, a chest, an ability, an event) can stand a dome of any radius and colour through
-- `domeFx.New`; passing a `Key` registers it in `GlobalShared/Utils/domes` with its shell Part so sightCast stops rays
-- leaving it and `domeFx.StrikePart` ripples where they hit. `domeFx.Step(scale)` steps every live dome and ripple once
-- a frame (idempotent within a frame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local ghostPictures = require(script.Parent.ghostPictures)
local scaledEmitters = require(script.Parent.scaledEmitters)
local trexFx = require(script.Parent.trexFx)
local voxels = require(script.Parent.voxels)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)

local domeFx = {}

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
-- The scanline's tile lies only on the 4 side faces: on the top it would cut sideways across the ceiling.
local SIDE_FACES = table.freeze({
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
})

-- The house sprite (Assets/effects/pistol/images.json, VFX.md 30) for pixel sparks.
local Sprites = table.freeze({
	BLOCK = "rbxassetid://89149759592651",
})

-- Default gold look (matches the upgrade pod's landing zone). Callers can pass any Color.
local DEFAULT_COLOR = Color3.fromRGB(255, 190, 60)
-- Shared boss dome cues (Sounds.Bosses.TRex: ShieldUp, ShieldHit, ShieldBreak).
local SOUND_GROUP = "Bosses.TRex"

-- Radius where trexFx's boss shield bursts play at authored size 1 (reusing the boss's own template).
local BOSS_SHIELD_RADIUS = 28
-- The honeycomb pictures by the radius each is painted for (dome/seamless): a dome wears the nearest, so its cells and
-- pixels stay near one size in the world.
local HONEY_SIZES = table.freeze({ 14, 28, 56 })
-- The scanline's tile (Assets/effects/dome/dome.py): its height in pixels, and its shape.
local SWEEP_PX_V = 96
local SWEEP_STUDS_U, SWEEP_STUDS_V = 3.2, 19.2
-- The rim is two rings, one each side of the shell's foot: with the outer one alone, whoever stood inside saw the
-- honeycomb's last half a stud, and the floor under it, before the light. The inner clears the shell's flats, whose
-- middles stand in at 0.991 of its radius.
local RIM_OUT, RIM_IN = 1.008, 0.988
-- The scanline on a standing dome: rings that slide down the ball, each keeping its own rows of the tile (its bar, then
-- its dots thinning behind it), so it runs from the crown to the floor; the shell's own flat sides end 0.57 of the way
-- up. { rows from the tile's top, how many }.
local SWEEP_RINGS = table.freeze({ { 0, 2 }, { 2, 4 }, { 6, 4 }, { 10, 4 } })
-- The tile's rows with anything on them.
local SWEEP_TAIL = 14

local Tune = table.freeze({
	-- Rise: snaps up from the floor on a back-out spring, stretching slightly tall before settling.
	RISE_SECONDS = 0.44,
	RISE_FROM = 0.14,
	RISE_OVERSHOOT = 1.75,
	RISE_STRETCH = 0.18,
	-- Steady shell and texture look.
	CELLS_TRANSPARENCY = 0.36,
	SWEEP_TRANSPARENCY = 0.24,
	RIM_TRANSPARENCY = 0.16,
	RIM_HEIGHT = 0.56,
	-- Texture over-bright multiplier (Texture.Color3 past 1 glows as light, meteorPieces' trick).
	SWEEP_BRIGHT = 1.95,
	-- The honeycomb is painted whole round the shell, so it moves by the shell turning (radians a second); its glow at
	-- rest and what a flash adds.
	TURN_SPEED = 0.05,
	GLOW = 0.8,
	GLOW_FLASH = 1.6,
	-- The scanline's run down the ball, a whole pixel of its arc at a time (pixels a second), and how long it is gone
	-- between two runs (pixels).
	SWEEP_SPEED_V = 56,
	SWEEP_REST = 14,
	SWEEP_WARN_BOOST = 1.4,
	-- A scanline laid flat on a shell's sides (NewShell) fades out over these shares of its height (SweepFade).
	SWEEP_FADE_FROM = 0.36,
	SWEEP_FADE_TO = 0.56,
	-- Subtle rim breath (Hz, amplitude) and sparse ambient rim sparks per second (at reference radius).
	BREATH_HZ = 0.9,
	BREATH_AMP = 0.08,
	AMBIENT_EVERY = 0.24,
	-- Warning blink over the last WARN_SECONDS before expiry.
	WARN_SECONDS = 3,
	-- Burst outward when the dome drops (matches the server's shove past the wall).
	BURST_SECONDS = 0.42,
	BURST_GROW = 1.36,
	-- Expanding circular floor shockwave (uses the dome's own Rim mesh, never a square particle).
	WAVE_SECONDS = 0.42,
	-- Impact ripple where a shot or ability strikes the inner wall.
	RIPPLE_SECONDS = 0.34,
	RIPPLE_FROM = 1.5,
	RIPPLE_TO = 5.6,
	RIPPLE_INSET = 0.08,
	RIPPLE_COOLDOWN = 0.055,
	HIT_SOUND_GAP = 0.15,
	MAX_RIPPLES = 12,
	SHIMMER_DECAY = 5.5,
	-- Perimeter bursts: sparks thrown around the rim on rise and burst.
	RISE_SPARKS = 22,
	BURST_SPARKS = 32,
	STRIKE_SPARKS = 7,
})

export type TDomeSpec = {
	Key: any?,
	At: Vector3,
	Radius: number,
	Color: Color3?,
	Parent: Instance?,
	Register: boolean?,
	IsSilent: boolean?,
	IsQuietStart: boolean?,
}

export type TDome = {
	Key: any?,
	At: Vector3,
	Radius: number,
	Color: Color3,
	SparkColor: ColorSequence,
	IsSilent: boolean,
	Model: Model,
	Shell: BasePart,
	Rim: BasePart,
	RimIn: BasePart,
	Light: PointLight,
	Look: SurfaceAppearance?,
	Sweeps: { TSweepRing },
	-- How far the shell has turned (radians) and the scanline run down from the crown (tile pixels), and what was last
	-- written of each.
	Turn: number,
	SweepV: number,
	LastTurn: number,
	LastSweepV: number,
	-- The scanline's see-through as the look asks it.
	SweepTrans: number,
	-- Lifecycle clocks (domeFx's match-scaled clock).
	BornAt: number,
	BurstAt: number?,
	WarnLeft: number?,
	Shimmer: number,
	LastStrikeAt: number,
	LastHitSoundAt: number,
	AmbientAt: number,
	-- Cached geometry and visual steps to skip redundant property reads and writes.
	LastAt: Vector3,
	LastShellRadius: number,
	LastShellHeight: number,
	LastRimRadius: number,
	LastRimHeight: number,
	LastLookKey: number,
	LastShellTrans: number,
	LastRimTrans: number,
	LastRimColor: Color3?,
	LastLight: number,
	IsDone: boolean,
}

type TSweepRing = {
	Part: BasePart,
	Tiles: { Texture },
	-- How far behind the bar it runs and how tall it is, in the tile's pixels.
	Behind: number,
	Rows: number,
	LastTrans: number,
}

type TRipple = {
	Part: Part,
	Front: Texture,
	Back: Texture,
	StartAt: number,
	Strength: number,
}

type TWave = {
	Part: BasePart,
	At: Vector3,
	FromRadius: number,
	ToRadius: number,
	Height: number,
	StartAt: number,
	Duration: number,
}

type TKit = {
	Anchor: Attachment,
	Sparks: ParticleEmitter,
	RimPart: Part,
	RimSparks: ParticleEmitter,
	LastSparkColor: ColorSequence?,
	LastRimSparkColor: ColorSequence?,
}

local TREX_SETTLE_SECONDS = 4.5

local folder: Folder? = nil
local templateFolder: Folder? = nil
local missingTemplate = false
local isWarmed = false
local kit: TKit? = nil
local particles = scaledEmitters.New()
local active: { TDome } = {}
local byPart: { [BasePart]: TDome } = {}
local activeRipples: { TRipple } = {}
local freeRipples: { TRipple } = {}
local activeWaves: { TWave } = {}
local freeWaves: { BasePart } = {}
local later: fxLater.TCalls = {}
local clock = 0
local lastStepAt = -1
local trexUntil = -1
local random = Random.new()

local function swapRemove<T>(list: { T }, index: number)
	local last = #list
	if index ~= last then list[index] = list[last] end
	list[last] = nil
end

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function sparkSequence(color: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(), 0.4)),
	})
end

local function brightColor(color: Color3, scale: number, whiten: number?): Color3
	local c = if whiten and whiten > 0 then color:Lerp(WHITE, whiten) else color
	-- selene: allow(roblox_incorrect_color3_new_bounds)
	return Color3.new(c.R * scale, c.G * scale, c.B * scale)
end

local function backOut(u: number): number
	local k = Tune.RISE_OVERSHOOT
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end

-- Ensures trexFx has fresh camera/clock before a dome burst and stays stepped until its shards and flash settle.
local function wakeTrex()
	if clock > trexUntil then trexFx.StepUnlessDriven(0, os.clock()) end
	trexUntil = math.max(trexUntil, clock + TREX_SETTLE_SECONDS)
end

local function getFolder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "DomeFx"
	made.Parent = Workspace
	folder = made
	return made
end

local function templateOf(): Folder?
	if templateFolder and templateFolder.Parent then return templateFolder end
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("Dome") else nil
	if found and found:IsA("Folder") and found:FindFirstChild("Shell") then
		templateFolder = found
		return found
	end
	-- ror preview mount: ReplicatedStorage.Models.Events.Dome may be wrapped one level inside its model file.
	if found then
		local inner = found:FindFirstChild("Dome", true)
		if inner and inner:IsA("Folder") and inner:FindFirstChild("Shell") then
			templateFolder = inner
			return inner
		end
	end
	missingTemplate = true
	warn("domeFx: no ReplicatedStorage.Models.Events.Dome, falling back to plain dome")
	return nil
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

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = Instance.new("Attachment")
	anchor.Name = "DomeFxBursts"
	anchor.Parent = Workspace.Terrain

	local sparks = newEmitter("DomeSparks", Sprites.BLOCK, anchor)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(65, 65)
	sparks.Lifetime = NumberRange.new(0.24, 0.48)
	sparks.Speed = NumberRange.new(10, 26)
	sparks.Drag = 4.5
	sparks.Acceleration = Vector3.new(0, -14, 0)
	sparks.Size = numbers({ 0, 0.55, 0.5, 0.35, 1, 0 })
	sparks.LightEmission = 1
	sparks.Brightness = 1.9

	-- A Cylinder emitter throws perimeter bursts in ONE Emit call (moving one emitter many times in one frame only
	-- draws the last burst in the engine).
	local rimPart = Instance.new("Part")
	rimPart.Name = "DomePerimeterBurst"
	rimPart.Shape = Enum.PartType.Cylinder
	rimPart.Size = Vector3.new(1, 32, 32)
	rimPart.Transparency = 1
	rimPart.Anchored = true
	rimPart.CanCollide = false
	rimPart.CanQuery = false
	rimPart.CanTouch = false
	rimPart.CastShadow = false
	rimPart.Parent = getFolder()

	local rimSparks = newEmitter("DomeRimSparks", Sprites.BLOCK, rimPart)
	rimSparks.Shape = Enum.ParticleEmitterShape.Cylinder
	rimSparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	rimSparks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	rimSparks.EmissionDirection = Enum.NormalId.Right
	rimSparks.SpreadAngle = Vector2.new(55, 55)
	rimSparks.Lifetime = NumberRange.new(0.32, 0.62)
	rimSparks.Speed = NumberRange.new(12, 28)
	rimSparks.Drag = 3.5
	rimSparks.Acceleration = Vector3.new(0, -10, 0)
	rimSparks.Size = numbers({ 0, 0.65, 0.5, 0.4, 1, 0 })
	rimSparks.LightEmission = 1
	rimSparks.Brightness = 1.9

	local made: TKit = {
		Anchor = anchor,
		Sparks = sparks,
		RimPart = rimPart,
		RimSparks = rimSparks,
		LastSparkColor = nil,
		LastRimSparkColor = nil,
	}
	kit = made
	return made
end

local function emitSparks(at: Vector3, up: Vector3, sparkColor: ColorSequence, count: number)
	if count <= 0 then return end
	local made = kitOf()
	local way = if up.Magnitude > 1e-4 then up.Unit else UP
	if way == UP then
		made.Anchor.WorldCFrame = CFrame.new(at)
	else
		local across = if math.abs(way.Z) > 0.9 then Vector3.xAxis else Vector3.zAxis
		made.Anchor.WorldCFrame = CFrame.fromMatrix(at, way:Cross(across).Unit, way)
	end
	if made.LastSparkColor ~= sparkColor then
		made.LastSparkColor = sparkColor
		made.Sparks.Color = sparkColor
	end
	fxBudget.Emit(made.Sparks, count, at)
end

-- Expanding circular shockwave ring along the floor using the dome's own Rim mesh.
local function emitWave(
	at: Vector3,
	fromRadius: number,
	toRadius: number,
	color: Color3,
	height: number,
	duration: number
)
	local part = table.remove(freeWaves)
	if not part then
		local template = templateOf()
		local rimTemplate = if template then template:FindFirstChild("Rim") else nil
		local made: BasePart
		if rimTemplate and rimTemplate:IsA("BasePart") then
			made = rimTemplate:Clone()
		else
			local fallback = Instance.new("Part")
			fallback.Shape = Enum.PartType.Cylinder
			made = fallback
		end
		made.Name = "DomeWave"
		made.Material = Enum.Material.Neon
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.CastShadow = false
		part = made
	end
	local ring = part :: BasePart
	ring.Color = color:Lerp(WHITE, 0.35)
	ring.Transparency = 0.08
	local diameter = 2 * fromRadius
	ring.Size = Vector3.new(diameter, height, diameter)
	ring.CFrame = CFrame.new(at.X, at.Y + height * 0.5, at.Z)
	ring.Parent = getFolder()
	activeWaves[#activeWaves + 1] = {
		Part = ring,
		At = at,
		FromRadius = fromRadius,
		ToRadius = toRadius,
		Height = height,
		StartAt = clock,
		Duration = duration,
	}
end

local function emitPerimeter(at: Vector3, radius: number, sparkColor: ColorSequence, count: number, outward: boolean)
	if count <= 0 then return end
	local made = kitOf()
	local diameter = math.max(radius * 2, 2)
	made.RimPart.Size = Vector3.new(1.2, diameter, diameter)
	-- Cylinder's axis is X; turn it upright so its surface ring lies around the dome's foot.
	made.RimPart.CFrame = CFrame.new(at + UP * 0.6) * CFrame.Angles(0, 0, math.pi * 0.5)
	made.RimSparks.ShapeInOut = if outward
		then Enum.ParticleEmitterShapeInOut.Outward
		else Enum.ParticleEmitterShapeInOut.InAndOut
	made.RimSparks.Speed = if outward then NumberRange.new(16, 34) else NumberRange.new(8, 20)
	if made.LastRimSparkColor ~= sparkColor then
		made.LastRimSparkColor = sparkColor
		made.RimSparks.Color = sparkColor
	end
	fxBudget.Emit(made.RimSparks, count, at)
end

-- Quantized scale for trexFx's boss shield bursts (kitLayers.PlaceSized caches per size: keep to 1/8 steps).
local function trexScaleFor(radius: number): number
	return math.clamp(math.round(radius / BOSS_SHIELD_RADIUS * 8) / 8, 0.25, 1.5)
end

local function applyTileSizes(dome: TDome, radius: number)
	-- A tile as tall as the dome, its pixels square. On a mesh it starts at the part's middle, so the middle of a ring's
	-- own rows is brought up there.
	local sweepU, sweepV = radius * SWEEP_STUDS_U / SWEEP_STUDS_V, radius
	for i, ring in dome.Sweeps do
		local rows = SWEEP_RINGS[i]
		local offset = (rows[1] + rows[2] / 2) * sweepV / SWEEP_PX_V
		for _, texture in ring.Tiles do
			texture.StudsPerTileU = sweepU
			texture.StudsPerTileV = sweepV
			texture.OffsetStudsV = offset
		end
	end
end

-- Writes Shell and Rim transforms independently only when each changed, so idle rim breathing never rebuilds Shell.
local function placeGeometry(dome: TDome, radius: number, height: number, rimHeight: number)
	local at = dome.At
	local moved = at ~= dome.LastAt
	local isSized = math.abs(radius - dome.LastShellRadius) > 0.01 or math.abs(height - dome.LastShellHeight) > 0.01
	if isSized then
		dome.LastShellRadius = radius
		dome.LastShellHeight = height
		dome.Shell.Size = Vector3.new(2 * radius, height, 2 * radius)
	end
	if moved or isSized or dome.Turn ~= dome.LastTurn then
		dome.LastTurn = dome.Turn
		dome.Shell.CFrame = CFrame.new(at.X, at.Y + height * 0.5, at.Z) * CFrame.Angles(0, dome.Turn, 0)
	end
	if moved or math.abs(radius - dome.LastRimRadius) > 0.01 or math.abs(rimHeight - dome.LastRimHeight) > 0.005 then
		dome.LastRimRadius = radius
		dome.LastRimHeight = rimHeight
		local rimAcross = 2 * radius * RIM_OUT
		local rimInside = 2 * radius * RIM_IN
		dome.Rim.Size = Vector3.new(rimAcross, rimHeight, rimAcross)
		dome.Rim.CFrame = CFrame.new(at.X, at.Y + rimHeight * 0.5, at.Z)
		dome.RimIn.Size = Vector3.new(rimInside, rimHeight, rimInside)
		dome.RimIn.CFrame = dome.Rim.CFrame
	end
	if moved then dome.LastAt = at end
end

local function setLook(
	dome: TDome,
	cellsTrans: number,
	sweepTrans: number,
	rimTrans: number,
	flash: number,
	lightBrightness: number
)
	-- The glass and the walls are one picture (the glass faint in its alpha): solid at rest, both fading together.
	local look = dome.Look
	local trans = math.clamp((cellsTrans - Tune.CELLS_TRANSPARENCY) / (1 - Tune.CELLS_TRANSPARENCY), 0.02, 1)
	if dome.LastShellTrans ~= trans then
		dome.LastShellTrans = trans
		dome.Shell.Transparency = trans
	end
	if dome.LastRimTrans ~= rimTrans then
		dome.LastRimTrans = rimTrans
		dome.Rim.Transparency = rimTrans
		dome.RimIn.Transparency = rimTrans
	end
	local rimColor = if flash > 0.01 then dome.Color:Lerp(WHITE, flash * 0.75) else dome.Color
	if dome.LastRimColor ~= rimColor then
		dome.LastRimColor = rimColor
		dome.Rim.Color = rimColor
		dome.RimIn.Color = rimColor
	end

	if look then
		local cellsColor = dome.Color:Lerp(WHITE, flash * 0.65)
		look.Color = cellsColor
		look.EmissiveTint = cellsColor
		look.EmissiveStrength = Tune.GLOW + flash * Tune.GLOW_FLASH
	end
	local sweepColor = brightColor(dome.Color, Tune.SWEEP_BRIGHT + flash * 1.0, 0.2 + flash * 0.6)
	dome.SweepTrans = sweepTrans
	for _, ring in dome.Sweeps do
		for _, texture in ring.Tiles do
			texture.Color3 = sweepColor
		end
	end
	if dome.LastLight ~= lightBrightness then
		dome.LastLight = lightBrightness
		dome.Light.Brightness = lightBrightness
	end
end

local function makeRippleSide(rippleTile: Instance?, face: Enum.NormalId, parent: Part): Texture
	local tex = if rippleTile and rippleTile:IsA("Texture") then rippleTile:Clone() else Instance.new("Texture")
	tex.Face = face
	tex.Parent = parent
	return tex
end

local function clearDome(dome: TDome)
	if dome.IsDone then return end
	dome.IsDone = true
	if dome.Key ~= nil then domes.Clear(dome.Key) end
	byPart[dome.Shell] = nil
	dome.Model:Destroy()
	local idx = table.find(active, dome)
	if idx then swapRemove(active, idx) end
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- The honeycomb a dome of `radius` wears, by the radius it is painted for.
local function honeyFor(radius: number): number
	local nearest = HONEY_SIZES[1]
	for _, size in HONEY_SIZES do
		-- By ratio: 40 is as far from 28 as from 56.
		if math.abs(math.log(radius / size)) < math.abs(math.log(radius / nearest)) then nearest = size end
	end
	return nearest
end

-- ============================== Public API

local function layTiles(source: Texture, part: BasePart): { Texture }
	local tiles = table.create(#SIDE_FACES)
	for i, face in SIDE_FACES do
		local texture = source:Clone()
		texture.Face = face
		texture.Parent = part
		tiles[i] = texture
	end
	return tiles
end

-- The rings of a dome's scanline, unseen but for the tile on them. Loose parts in the dome's own model: a Size written
-- there rebuilds nothing else (performance/17).
local function newSweeps(template: any, parent: Instance): { TSweepRing }
	local rings = table.create(#SWEEP_RINGS)
	for i, rows in SWEEP_RINGS do
		local part = template.Rim:Clone() :: BasePart
		still(part)
		part.Name = "SweepRing"
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 1
		rings[i] = {
			Part = part,
			Tiles = layTiles(template.Sweep, part),
			Behind = rows[1],
			Rows = rows[2],
			LastTrans = -1,
		}
		part.Parent = parent
	end
	return rings
end

-- A shell with the honeycomb for `radius` painted on it and, unless `isBare`, its scanline's four Textures, not yet in
-- the world; nothing with no dome kit in the place.
function domeFx.NewShell(radius: number, isBare: boolean?): (BasePart?, SurfaceAppearance?, { Texture })
	local template = templateOf() :: any
	if not template then return nil, nil, {} end
	local shell = template.Shell:Clone() :: BasePart
	still(shell)
	shell.Material = Enum.Material.SmoothPlastic
	local look = template[`Honey{honeyFor(radius)}`]:Clone() :: SurfaceAppearance
	look.Parent = shell
	return shell, look, if isBare then {} else layTiles(template.Sweep, shell)
end

-- How far gone the scanline is (0 to 1) with its bar at `share` of the shell's height: it is flat tiles on the four
-- sides, which end 0.57 of the way up at their corners, so it fades out under there and is never cut.
function domeFx.SweepFade(share: number): number
	return math.clamp((share - Tune.SWEEP_FADE_FROM) / (Tune.SWEEP_FADE_TO - Tune.SWEEP_FADE_FROM), 0, 1)
end

-- Where domes and ripples live: outside Workspace.Arena so nothing aims at them except through `domes`.
function domeFx.Folder(): Folder
	return getFolder()
end

-- Keeps the dome's pieces in the scene from join: its rim and ripple parked far under the world, each honeycomb a ghost
-- (ghostPictures) that Ready draws at full size before it is wanted.
function domeFx.Warm()
	if isWarmed then return end
	local template = templateOf()
	if not template then return end
	isWarmed = true
	for _, size in HONEY_SIZES do
		local shell = domeFx.NewShell(size)
		if shell then ghostPictures.Keep(`Honey{size}`, shell) end
	end
	local rim = template:FindFirstChild("Rim")
	if not rim or not rim:IsA("BasePart") then return end
	local part = rim:Clone()
	local ripple = template:FindFirstChild("Ripple")
	if ripple and ripple:IsA("Texture") then ripple:Clone().Parent = part end
	part.Name = "DomeWarm"
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new(0, -4400, 0)
	still(part)
	part.Parent = domeFx.Folder()
end

-- A dome of `radius` goes up within `seconds`: its honeycomb streams in, unseen, until then.
function domeFx.Ready(radius: number, seconds: number)
	domeFx.Warm()
	ghostPictures.Draw(`Honey{honeyFor(radius)}`, seconds)
end

-- Stands a new dome described by `spec` (At, Radius, optional Key, Color, Parent, Register).
function domeFx.New(spec: TDomeSpec): TDome
	local template = templateOf()
	local color = spec.Color or DEFAULT_COLOR
	local radius = math.max(spec.Radius, 1)
	local at = spec.At
	local isSilent = spec.IsSilent == true

	local model = Instance.new("Model")
	model.Name = if spec.Key then `Dome_{tostring(spec.Key)}` else "Dome"

	local shell: BasePart
	local rim: BasePart
	local look: SurfaceAppearance? = nil
	local sweeps: { TSweepRing } = {}

	if template then
		local made, madeLook = domeFx.NewShell(radius, true)
		shell, look, sweeps = made :: BasePart, madeLook, newSweeps(template, model)
		rim = (template:FindFirstChild("Rim") :: BasePart):Clone()
	else
		local fallbackShell = Instance.new("Part")
		fallbackShell.Shape = Enum.PartType.Ball
		fallbackShell.Material = Enum.Material.ForceField
		still(fallbackShell)
		shell = fallbackShell
		local fallbackRim = Instance.new("Part")
		fallbackRim.Shape = Enum.PartType.Cylinder
		rim = fallbackRim
	end

	shell.Name = "Shell"
	shell.Color = color
	shell.Parent = model

	still(rim)
	rim.Name = "Rim"
	rim.Color = color
	rim.Material = Enum.Material.Neon
	rim.Transparency = Tune.RIM_TRANSPARENCY
	rim.Parent = model
	local rimIn = rim:Clone()
	rimIn.Name = "RimIn"
	rimIn.Parent = model

	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = color
	light.Range = math.min(radius * 1.4, 34)
	light.Brightness = 0.25
	light.Shadows = false
	light.Parent = rim

	local dome: TDome = {
		Key = spec.Key,
		At = at,
		Radius = radius,
		Color = color,
		SparkColor = sparkSequence(color),
		IsSilent = isSilent,
		Model = model,
		Shell = shell,
		Rim = rim,
		RimIn = rimIn,
		Light = light,
		Look = look,
		Sweeps = sweeps,
		Turn = 0,
		SweepV = 0,
		LastTurn = -1,
		LastSweepV = -1,
		SweepTrans = 1,
		BornAt = clock,
		BurstAt = nil,
		WarnLeft = nil,
		Shimmer = 0,
		LastStrikeAt = -math.huge,
		LastHitSoundAt = -math.huge,
		AmbientAt = clock + Tune.AMBIENT_EVERY,
		LastAt = Vector3.new(math.huge, math.huge, math.huge),
		LastShellRadius = -1,
		LastShellHeight = -1,
		LastRimRadius = -1,
		LastRimHeight = -1,
		LastLookKey = -1,
		LastShellTrans = -1,
		LastRimTrans = -1,
		LastRimColor = nil,
		LastLight = -1,
		IsDone = false,
	}

	applyTileSizes(dome, radius)
	local startRadius = radius * Tune.RISE_FROM
	placeGeometry(dome, startRadius, startRadius, Tune.RIM_HEIGHT)
	setLook(dome, 0.08, 0, 0, 1, 0.35)
	model.Parent = spec.Parent or getFolder()

	active[#active + 1] = dome
	byPart[shell] = dome
	if spec.Key ~= nil and spec.Register ~= false then domes.Set(spec.Key, at :: any, radius, shell) end

	-- Juicy raise beat: boss shield rise burst + circular floor shockwave + perimeter sparks + boss shield cue.
	local burstCenter = at + UP * (radius * 0.32)
	wakeTrex()
	trexFx.ShieldUp(burstCenter, color, trexScaleFor(radius))
	emitWave(at, radius * 0.25, radius * 1.18, color, 0.7, Tune.WAVE_SECONDS)
	emitPerimeter(at, radius * 0.96, dome.SparkColor, Tune.RISE_SPARKS, false)
	if not isSilent and not spec.IsQuietStart then SoundsCore.PlayWorldNamed(SOUND_GROUP, "ShieldUp", at) end

	return dome
end

-- Scales a standing dome to a new radius (for growing/shrinking domes).
function domeFx.Resize(dome: TDome, radius: number)
	if dome.IsDone or dome.BurstAt then return end
	local nextRadius = math.max(radius, 1)
	if math.abs(nextRadius - dome.Radius) < 1e-3 then return end
	dome.Radius = nextRadius
	applyTileSizes(dome, nextRadius)
	if dome.Key ~= nil then domes.Set(dome.Key, dome.At :: any, nextRadius, dome.Shell) end
end

-- Moves a standing dome to a new floor center.
function domeFx.Move(dome: TDome, at: Vector3)
	if dome.IsDone or dome.BurstAt then return end
	dome.At = at
	if dome.Key ~= nil then domes.Set(dome.Key, at :: any, dome.Radius, dome.Shell) end
end

-- Tells the dome how many seconds it has left (nil when not expiring soon): blinks faster over its last WARN_SECONDS.
function domeFx.SetWarning(dome: TDome, leftSeconds: number?)
	dome.WarnLeft = leftSeconds
end

-- Hexagonal impact ripple + inward sparks where a shot or ability struck `dome` at `at` (normal facing inward).
function domeFx.Strike(dome: TDome, at: Vector3, normal: Vector3, strength: number?)
	if dome.IsDone or dome.BurstAt then return end
	if clock - dome.LastStrikeAt < Tune.RIPPLE_COOLDOWN then return end
	dome.LastStrikeAt = clock
	local power = math.clamp(strength or 1, 0.6, 1.8)
	dome.Shimmer = math.min(dome.Shimmer + 0.55 * power, 1)

	local inward = if normal.Magnitude > 1e-4 then normal.Unit else (dome.At - at).Unit
	wakeTrex()
	trexFx.ShieldHit(at, 0, at + inward, dome.Color, math.clamp(math.round(0.375 * power * 8) / 8, 0.25, 0.75))
	emitSparks(at + inward * 0.15, inward, dome.SparkColor, math.round(Tune.STRIKE_SPARKS * power))
	if not dome.IsSilent and clock - dome.LastHitSoundAt >= Tune.HIT_SOUND_GAP then
		dome.LastHitSoundAt = clock
		SoundsCore.PlayWorldNamed(SOUND_GROUP, "ShieldHit", at)
	end

	if #activeRipples >= Tune.MAX_RIPPLES then return end
	local ripple = table.remove(freeRipples)
	if not ripple then
		local part = Instance.new("Part")
		part.Name = "DomeRipple"
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		local template = templateOf()
		local rippleTile = if template then template:FindFirstChild("Ripple") else nil
		ripple = {
			Part = part,
			Front = makeRippleSide(rippleTile, Enum.NormalId.Front, part),
			Back = makeRippleSide(rippleTile, Enum.NormalId.Back, part),
			StartAt = clock,
			Strength = power,
		}
	end

	local item = ripple :: TRipple
	local spot = at + inward * Tune.RIPPLE_INSET
	item.StartAt = clock
	item.Strength = power
	local size = Tune.RIPPLE_FROM * power
	item.Part.Size = Vector3.new(size, size, 0.05)
	item.Part.CFrame = CFrame.lookAt(spot, spot + inward)
	local tint = brightColor(dome.Color, 2.2, 0.45)
	item.Front.Color3 = tint
	item.Back.Color3 = tint
	item.Front.StudsPerTileU, item.Front.StudsPerTileV = size, size
	item.Back.StudsPerTileU, item.Back.StudsPerTileV = size, size
	item.Front.Transparency = 0.05
	item.Back.Transparency = 0.05
	item.Part.Parent = getFolder()
	activeRipples[#activeRipples + 1] = item
end

-- Strikes the dome whose shell `part` is (from a sightCast RaycastResult), if any, immediately or `delaySeconds` later
-- (a projectile or lob hitting the inner wall). Returns true if it hit a dome.
function domeFx.StrikePart(
	part: BasePart?,
	at: Vector3,
	normal: Vector3,
	strength: number?,
	delaySeconds: number?
): boolean
	if not part then return false end
	local dome = byPart[part]
	if not dome then return false end
	if delaySeconds and delaySeconds > 0 then
		fxLater.Add(later, clock + delaySeconds, function()
			domeFx.Strike(dome, at, normal, strength)
		end)
		return true
	end
	domeFx.Strike(dome, at, normal, strength)
	return true
end

-- Strikes the dome `target` belongs to (from `domes.Clip`), computing the inward normal from its center.
function domeFx.StrikeDome(target: domes.TDome?, at: Vector3, strength: number?): boolean
	if not target or not target.Part then return false end
	local dome = byPart[target.Part]
	if not dome then return false end
	local normal = dome.At - at
	domeFx.Strike(dome, at, normal, strength)
	return true
end

-- Expands the dome outward in a bright shockwave and dissolves it (mirroring the server's shove).
function domeFx.Burst(dome: TDome)
	if dome.IsDone or dome.BurstAt then return end
	dome.BurstAt = clock
	-- Combat resumes at once as the shield breaks: boss shield shatter (particles, flying shards, light & screen
	-- flash) + expanding circular floor shockwave + outward perimeter sparks + boss break cue.
	if dome.Key ~= nil then domes.Clear(dome.Key) end
	byPart[dome.Shell] = nil
	local burstCenter = dome.At + UP * (dome.Radius * 0.32)
	wakeTrex()
	trexFx.ShieldBreak(burstCenter, dome.Radius * 0.85, dome.Color, trexScaleFor(dome.Radius))
	emitWave(dome.At, dome.Radius * 0.98, dome.Radius * 1.52, dome.Color, 0.9, Tune.WAVE_SECONDS)
	emitPerimeter(dome.At, dome.Radius, dome.SparkColor, Tune.BURST_SPARKS, true)
	if not dome.IsSilent then SoundsCore.PlayWorldNamed(SOUND_GROUP, "ShieldBreak", dome.At) end
end

-- Tears the dome down at once with no burst (match reset, cleanup).
function domeFx.Drop(dome: TDome)
	clearDome(dome)
end

-- ============================== Per-frame step

local function stepUv(dome: TDome, dt: number, sweepBoost: number)
	dome.Turn = (dome.Turn + dt * Tune.TURN_SPEED) % (2 * math.pi)
	-- From the crown to the floor along the ball, its last dots after it, then gone a moment.
	local arc = SWEEP_PX_V * math.pi / 2
	dome.SweepV = (dome.SweepV + dt * Tune.SWEEP_SPEED_V * sweepBoost) % (arc + SWEEP_TAIL + Tune.SWEEP_REST)
	local sweepV = math.floor(dome.SweepV)
	local isMoved = sweepV ~= dome.LastSweepV
	dome.LastSweepV = sweepV

	local at, radius, height = dome.At, dome.LastShellRadius, dome.LastShellHeight
	local texel = radius / SWEEP_PX_V
	for _, ring in dome.Sweeps do
		local down = sweepV - ring.Behind
		local isOut = down < 1 or down > arc
		local trans = if isOut then 1 else dome.SweepTrans
		if trans ~= ring.LastTrans then
			ring.LastTrans = trans
			for _, texture in ring.Tiles do
				texture.Transparency = trans
			end
		end
		if isOut or not isMoved then continue end
		local angle = down / SWEEP_PX_V
		local across, tall = 2 * radius * math.sin(angle), ring.Rows * texel
		ring.Part.Size = Vector3.new(across, tall, across)
		ring.Part.CFrame = CFrame.new(at.X, at.Y + height * math.cos(angle) + tall * 0.5, at.Z)
	end
end

local function stepDome(dome: TDome, dt: number)
	local burstAt = dome.BurstAt
	if burstAt then
		local u = math.clamp((clock - burstAt) / Tune.BURST_SECONDS, 0, 1)
		if u >= 1 then
			clearDome(dome)
			return
		end
		local ease = 1 - (1 - u) ^ 2
		local r = dome.Radius * (1 + (Tune.BURST_GROW - 1) * ease)
		placeGeometry(dome, r, r, Tune.RIM_HEIGHT * (1 - u * 0.7))
		local fade = u * u
		local flash = math.max(1 - u * 3.5, 0)
		setLook(
			dome,
			Tune.CELLS_TRANSPARENCY + (1 - Tune.CELLS_TRANSPARENCY) * fade,
			Tune.SWEEP_TRANSPARENCY + (1 - Tune.SWEEP_TRANSPARENCY) * fade,
			Tune.RIM_TRANSPARENCY + (1 - Tune.RIM_TRANSPARENCY) * fade,
			flash,
			0.35 * (1 - fade)
		)
		stepUv(dome, dt, 2.4)
		return
	end

	local age = clock - dome.BornAt
	local isRising = age < Tune.RISE_SECONDS
	local riseFlash = 0
	local radius = dome.Radius
	local height = radius
	local rimHeight = Tune.RIM_HEIGHT

	if isRising then
		local u = math.clamp(age / Tune.RISE_SECONDS, 0, 1)
		local sprung = backOut(u)
		local share = Tune.RISE_FROM + (1 - Tune.RISE_FROM) * sprung
		local stretch = 1 + Tune.RISE_STRETCH * math.sin(u * math.pi)
		radius = dome.Radius * share
		height = radius * stretch
		riseFlash = (1 - u) ^ 2
		placeGeometry(dome, radius, height, rimHeight * (0.5 + 0.5 * math.min(sprung, 1.25)))
	else
		-- Subtle rim breath once settled, quantized so Rim is written only on visible steps and Shell stays untouched.
		local breath = math.sin(clock * 2 * math.pi * Tune.BREATH_HZ)
		local nextRim = math.round((Tune.RIM_HEIGHT * (1 + Tune.BREATH_AMP * breath)) * 40) / 40
		placeGeometry(dome, radius, height, nextRim)
	end

	-- Warning blink over the last WARN_SECONDS (cadence speeds up each second: 0.3 s -> 0.2 s -> 0.1 s).
	local warnLeft = dome.WarnLeft
	local warnBoost = 1
	local blink = 0
	if warnLeft and warnLeft <= Tune.WARN_SECONDS and warnLeft > 0 then
		local step = if warnLeft < 1 then 0.1 else if warnLeft < 2 then 0.2 else 0.3
		blink = if math.floor(clock / step) % 2 == 0 then 1 else -0.5
		warnBoost = 1 + Tune.SWEEP_WARN_BOOST * (1 - warnLeft / Tune.WARN_SECONDS)
	end

	if dome.Shimmer > 0 then dome.Shimmer = math.max(dome.Shimmer - dt * Tune.SHIMMER_DECAY, 0) end

	local flash = math.clamp(riseFlash + dome.Shimmer * 0.75 + math.max(blink, 0) * 0.45, 0, 1)
	local dip = if blink < 0 then 0.2 else 0
	local lookKey = math.round(flash * 20) * 10000 + math.round(riseFlash * 20) * 100 + math.round(dip * 10)
	if lookKey ~= dome.LastLookKey then
		dome.LastLookKey = lookKey
		setLook(
			dome,
			math.clamp(Tune.CELLS_TRANSPARENCY - flash * 0.26 + dip, 0.04, 0.85),
			math.clamp(Tune.SWEEP_TRANSPARENCY - flash * 0.12 + dip * 0.5, 0, 0.7),
			math.clamp(Tune.RIM_TRANSPARENCY - flash * 0.16 + dip * 0.6, 0, 0.7),
			flash,
			math.round((0.22 + flash * 0.13) * 20) / 20
		)
	end

	stepUv(dome, dt, if isRising then 2.2 else warnBoost)

	-- Gentle ambient sparks climbing the rim.
	if not isRising and clock >= dome.AmbientAt then
		local rateScale = math.max(fxBudget.Scale(), 0.25)
		dome.AmbientAt = clock + Tune.AMBIENT_EVERY / rateScale
		local angle = random:NextNumber(0, 2 * math.pi)
		local spot = dome.At + Vector3.new(math.cos(angle) * radius, 0.4, math.sin(angle) * radius)
		emitSparks(spot, UP, dome.SparkColor, 1)
	end
end

local function stepRipples()
	for i = #activeRipples, 1, -1 do
		local item = activeRipples[i]
		local u = math.clamp((clock - item.StartAt) / Tune.RIPPLE_SECONDS, 0, 1)
		if u >= 1 then
			item.Part.Parent = nil
			swapRemove(activeRipples, i)
			freeRipples[#freeRipples + 1] = item
			continue
		end
		local ease = 1 - (1 - u) ^ 2.2
		local size = (Tune.RIPPLE_FROM + (Tune.RIPPLE_TO - Tune.RIPPLE_FROM) * ease) * item.Strength
		item.Part.Size = Vector3.new(size, size, 0.05)
		item.Front.StudsPerTileU, item.Front.StudsPerTileV = size, size
		item.Back.StudsPerTileU, item.Back.StudsPerTileV = size, size
		local trans = 0.05 + 0.95 * (u ^ 1.4)
		item.Front.Transparency = trans
		item.Back.Transparency = trans
	end
end

local function stepWaves()
	for i = #activeWaves, 1, -1 do
		local wave = activeWaves[i]
		local u = math.clamp((clock - wave.StartAt) / wave.Duration, 0, 1)
		if u >= 1 then
			wave.Part.Parent = nil
			swapRemove(activeWaves, i)
			freeWaves[#freeWaves + 1] = wave.Part
			continue
		end
		local ease = 1 - (1 - u) ^ 2.4
		local r = wave.FromRadius + (wave.ToRadius - wave.FromRadius) * ease
		local h = wave.Height * (1 - u * 0.75)
		wave.Part.Size = Vector3.new(2 * r, h, 2 * r)
		wave.Part.CFrame = CFrame.new(wave.At.X, wave.At.Y + h * 0.5, wave.At.Z)
		wave.Part.Transparency = 0.08 + 0.92 * (u ^ 1.5)
	end
end

-- Once a frame, at `scale` (the match's TimeScale): steps every live dome, ripple, wave and particle emitter.
function domeFx.Step(scale: number)
	local now = os.clock()
	if lastStepAt == now then return end
	if lastStepAt < 0 then lastStepAt = now end
	local dt = math.min(now - lastStepAt, 1 / 20) * scale
	lastStepAt = now
	clock += dt
	if kit then scaledEmitters.Set(particles, scale) end
	if clock <= trexUntil then trexFx.StepUnlessDriven(dt, now) end
	if #later > 0 then fxLater.Step(later, clock) end
	for i = #active, 1, -1 do
		stepDome(active[i], dt)
	end
	if #activeRipples > 0 then stepRipples() end
	if #activeWaves > 0 then stepWaves() end
end

return domeFx
