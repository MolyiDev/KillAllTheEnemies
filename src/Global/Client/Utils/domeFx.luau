-- Scalable energy domes in the house look (Assets/effects/dome, VFX.md 89): half a geodesic ball of flat facets with a
-- glowing rim on the floor and two pixel-snapped UV-offset Texture layers (a drifting honeycomb `Cells` and a climbing
-- scanline `Sweep`, stepped one whole pixel at a time as the meteor crystal's shine is), rising on a snappy spring with
-- a floor shockwave, shimmering with hexagonal impact ripples when shots or abilities strike it from inside, blinking
-- faster over its last seconds, and bursting outward in a shockwave when it drops.
--
-- Any system (the upgrade pod, a chest, an ability, an event) can stand a dome of any radius and colour through
-- `domeFx.New`; passing a `Key` registers it in `GlobalShared/Utils/domes` with its shell Part so sightCast stops rays
-- leaving it and `domeFx.StrikePart` ripples where they hit. `domeFx.Step(scale)` steps every live dome and ripple once
-- a frame (idempotent within a frame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local scaledEmitters = require(script.Parent.scaledEmitters)
local trexFx = require(script.Parent.trexFx)
local voxels = require(script.Parent.voxels)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)

local domeFx = {}

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
-- Cells wrap all 6 faces so the apex stays seamless inside and out; Sweep runs only on the 4 side faces so the
-- horizontal scanline climbs cleanly up the walls instead of cutting sideways across the ceiling.
local ALL_FACES = Enum.NormalId:GetEnumItems()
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

-- Default gold look (matches the upgrade pod's landing zone). Callers can pass any Color / ShellColor.
local DEFAULT_COLOR = Color3.fromRGB(255, 190, 60)
-- Shared boss dome cues (Sounds.Bosses.TRex: ShieldUp, ShieldHit, ShieldBreak).
local SOUND_GROUP = "Bosses.TRex"

-- Reference geometry and tile pixel sizes from Assets/effects/dome/dome.py.
local REF_RADIUS = 16
-- Reference radius where trexFx's boss shield bursts play at authored size 1 (reusing the boss's own template).
local BOSS_SHIELD_RADIUS = 28
local CELLS_PX_U, CELLS_PX_V = 32, 28
local CELLS_STUDS_U, CELLS_STUDS_V = 6.4, 5.6
local SWEEP_PX_V = 96
local SWEEP_STUDS_U, SWEEP_STUDS_V = 3.2, 19.2
local RIM_OUT = 1.02

local Tune = table.freeze({
	-- Rise: snaps up from the floor on a back-out spring, stretching slightly tall before settling.
	RISE_SECONDS = 0.44,
	RISE_FROM = 0.14,
	RISE_OVERSHOOT = 1.75,
	RISE_STRETCH = 0.18,
	-- Steady shell and texture look.
	SHELL_TRANSPARENCY = 0.84,
	CELLS_TRANSPARENCY = 0.36,
	SWEEP_TRANSPARENCY = 0.24,
	RIM_TRANSPARENCY = 0.16,
	RIM_HEIGHT = 0.56,
	-- Texture over-bright multiplier (Texture.Color3 past 1 glows as light, meteorPieces' trick).
	CELLS_BRIGHT = 1.75,
	SWEEP_BRIGHT = 1.95,
	-- Pixel-snapped scroll speeds (pixels of each tile per second).
	CELLS_SPEED_U = 3.6,
	CELLS_SPEED_V = 2.2,
	SWEEP_SPEED_V = 42,
	SWEEP_WARN_BOOST = 1.4,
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
	ShellColor: Color3?,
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
	ShellColor: Color3,
	SparkColor: ColorSequence,
	IsSilent: boolean,
	Model: Model,
	Shell: BasePart,
	Rim: BasePart,
	Light: PointLight,
	Cells: { Texture },
	Sweeps: { Texture },
	CellsTexelU: number,
	CellsTexelV: number,
	SweepTexelV: number,
	-- Scroll accumulators in tile pixels, and last integer pixels written.
	CellU: number,
	CellV: number,
	SweepV: number,
	LastCellU: number,
	LastCellV: number,
	LastSweepV: number,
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

-- Tile size scales gently with radius so small domes stay crisp and huge domes keep readable hex cells.
local function tileScaleFor(radius: number): number
	return math.clamp(math.sqrt(math.max(radius, 1) / REF_RADIUS), 0.55, 1.75)
end

local function applyTileSizes(dome: TDome, radius: number)
	local scale = tileScaleFor(radius)
	local cellsU, cellsV = CELLS_STUDS_U * scale, CELLS_STUDS_V * scale
	local sweepU, sweepV = SWEEP_STUDS_U * scale, SWEEP_STUDS_V * scale
	dome.CellsTexelU = cellsU / CELLS_PX_U
	dome.CellsTexelV = cellsV / CELLS_PX_V
	dome.SweepTexelV = sweepV / SWEEP_PX_V
	for _, texture in dome.Cells do
		texture.StudsPerTileU = cellsU
		texture.StudsPerTileV = cellsV
	end
	for _, texture in dome.Sweeps do
		texture.StudsPerTileU = sweepU
		texture.StudsPerTileV = sweepV
	end
end

-- Writes Shell and Rim transforms independently only when each changed, so idle rim breathing never rebuilds Shell.
local function placeGeometry(dome: TDome, radius: number, height: number, rimHeight: number)
	local at = dome.At
	local moved = at ~= dome.LastAt
	if moved or math.abs(radius - dome.LastShellRadius) > 0.01 or math.abs(height - dome.LastShellHeight) > 0.01 then
		dome.LastShellRadius = radius
		dome.LastShellHeight = height
		dome.Shell.Size = Vector3.new(2 * radius, height, 2 * radius)
		dome.Shell.CFrame = CFrame.new(at.X, at.Y + height * 0.5, at.Z)
	end
	if moved or math.abs(radius - dome.LastRimRadius) > 0.01 or math.abs(rimHeight - dome.LastRimHeight) > 0.005 then
		dome.LastRimRadius = radius
		dome.LastRimHeight = rimHeight
		local rimAcross = 2 * radius * RIM_OUT
		dome.Rim.Size = Vector3.new(rimAcross, rimHeight, rimAcross)
		dome.Rim.CFrame = CFrame.new(at.X, at.Y + rimHeight * 0.5, at.Z)
	end
	if moved then dome.LastAt = at end
end

local function setLook(
	dome: TDome,
	shellTrans: number,
	cellsTrans: number,
	sweepTrans: number,
	rimTrans: number,
	flash: number,
	lightBrightness: number
)
	if dome.LastShellTrans ~= shellTrans then
		dome.LastShellTrans = shellTrans
		dome.Shell.Transparency = shellTrans
	end
	if dome.LastRimTrans ~= rimTrans then
		dome.LastRimTrans = rimTrans
		dome.Rim.Transparency = rimTrans
	end
	local rimColor = if flash > 0.01 then dome.Color:Lerp(WHITE, flash * 0.75) else dome.Color
	if dome.LastRimColor ~= rimColor then
		dome.LastRimColor = rimColor
		dome.Rim.Color = rimColor
	end

	local cellsColor = brightColor(dome.Color, Tune.CELLS_BRIGHT + flash * 1.1, flash * 0.65)
	for _, texture in dome.Cells do
		texture.Transparency = cellsTrans
		texture.Color3 = cellsColor
	end
	local sweepColor = brightColor(dome.Color, Tune.SWEEP_BRIGHT + flash * 1.0, 0.2 + flash * 0.6)
	for _, texture in dome.Sweeps do
		texture.Transparency = sweepTrans
		texture.Color3 = sweepColor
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

-- ============================== Public API

-- Where domes and ripples live: outside Workspace.Arena so nothing aims at them except through `domes`.
function domeFx.Folder(): Folder
	return getFolder()
end

-- Parks a tiny hidden copy of the Dome meshes and all three Texture tiles under the world so Roblox keeps them
-- uploaded in the GPU texture cache from join (PreloadAsync alone can evict unused textures before Wave 3).
function domeFx.Warm()
	if isWarmed then return end
	local template = templateOf()
	if not template then return end
	isWarmed = true
	local holder = Instance.new("Model")
	holder.Name = "DomeWarm"
	local parked = CFrame.new(0, -4400, 0)
	for _, name in { "Shell", "Rim" } do
		local src = template:FindFirstChild(name)
		if not src or not src:IsA("BasePart") then continue end
		local part = src:Clone()
		part.Size = Vector3.one * 0.2
		part.CFrame = parked
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		if name == "Shell" then
			for _, tileName in { "Cells", "Sweep", "Ripple" } do
				local tile = template:FindFirstChild(tileName)
				if tile and tile:IsA("Texture") then
					local copy = tile:Clone()
					copy.Face = Enum.NormalId.Front
					copy.Parent = part
				end
			end
		end
		part.Parent = holder
	end
	holder.Parent = domeFx.Folder()
end

-- Stands a new dome described by `spec` (At, Radius, optional Key, Color, ShellColor, Parent, Register).
function domeFx.New(spec: TDomeSpec): TDome
	local template = templateOf()
	local color = spec.Color or DEFAULT_COLOR
	local shellColor: Color3
	if spec.ShellColor then
		shellColor = spec.ShellColor
	else
		local h, s, v = color:ToHSV()
		shellColor = Color3.fromHSV(h, math.min(s * 1.1, 1), v * 0.62)
	end
	local radius = math.max(spec.Radius, 1)
	local at = spec.At
	local isSilent = spec.IsSilent == true

	local model = Instance.new("Model")
	model.Name = if spec.Key then `Dome_{tostring(spec.Key)}` else "Dome"

	local shell: BasePart
	local rim: BasePart
	local cells: { Texture } = {}
	local sweeps: { Texture } = {}

	if template then
		local shellTemplate = template:FindFirstChild("Shell") :: BasePart
		local rimTemplate = template:FindFirstChild("Rim") :: BasePart
		shell = shellTemplate:Clone()
		rim = rimTemplate:Clone()
		local cellsTile = template:FindFirstChild("Cells")
		local sweepTile = template:FindFirstChild("Sweep")
		if cellsTile and cellsTile:IsA("Texture") then
			for _, face in ALL_FACES do
				local tex = cellsTile:Clone()
				tex.Face = face
				tex.Parent = shell
				cells[#cells + 1] = tex
			end
		end
		if sweepTile and sweepTile:IsA("Texture") then
			for _, face in SIDE_FACES do
				local tex = sweepTile:Clone()
				tex.Face = face
				tex.Parent = shell
				sweeps[#sweeps + 1] = tex
			end
		end
	else
		local fallbackShell = Instance.new("Part")
		fallbackShell.Name = "Shell"
		fallbackShell.Shape = Enum.PartType.Ball
		fallbackShell.Material = Enum.Material.ForceField
		shell = fallbackShell
		local fallbackRim = Instance.new("Part")
		fallbackRim.Name = "Rim"
		fallbackRim.Shape = Enum.PartType.Cylinder
		rim = fallbackRim
	end

	shell.Name = "Shell"
	shell.Color = shellColor
	shell.Material = if template then Enum.Material.SmoothPlastic else Enum.Material.ForceField
	shell.Transparency = Tune.SHELL_TRANSPARENCY
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Parent = model

	rim.Name = "Rim"
	rim.Color = color
	rim.Material = Enum.Material.Neon
	rim.Transparency = Tune.RIM_TRANSPARENCY
	rim.Anchored = true
	rim.CanCollide = false
	rim.CanQuery = false
	rim.CanTouch = false
	rim.CastShadow = false
	rim.Parent = model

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
		ShellColor = shellColor,
		SparkColor = sparkSequence(color),
		IsSilent = isSilent,
		Model = model,
		Shell = shell,
		Rim = rim,
		Light = light,
		Cells = cells,
		Sweeps = sweeps,
		CellsTexelU = 0.2,
		CellsTexelV = 0.2,
		SweepTexelV = 0.2,
		CellU = 0,
		CellV = 0,
		SweepV = 0,
		LastCellU = -1,
		LastCellV = -1,
		LastSweepV = -1,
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
	setLook(dome, 0.4, 0.08, 0, 0, 1, 0.35)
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
	dome.CellU = (dome.CellU + dt * Tune.CELLS_SPEED_U) % CELLS_PX_U
	dome.CellV = (dome.CellV + dt * Tune.CELLS_SPEED_V) % CELLS_PX_V
	dome.SweepV = (dome.SweepV + dt * Tune.SWEEP_SPEED_V * sweepBoost) % SWEEP_PX_V

	local cellU = math.floor(dome.CellU)
	local cellV = math.floor(dome.CellV)
	if cellU ~= dome.LastCellU or cellV ~= dome.LastCellV then
		dome.LastCellU, dome.LastCellV = cellU, cellV
		local offU = cellU * dome.CellsTexelU
		local offV = -cellV * dome.CellsTexelV
		for _, texture in dome.Cells do
			texture.OffsetStudsU = offU
			texture.OffsetStudsV = offV
		end
	end

	local sweepV = math.floor(dome.SweepV)
	if sweepV ~= dome.LastSweepV then
		dome.LastSweepV = sweepV
		local offV = -sweepV * dome.SweepTexelV
		for _, texture in dome.Sweeps do
			texture.OffsetStudsV = offV
		end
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
			Tune.SHELL_TRANSPARENCY + (1 - Tune.SHELL_TRANSPARENCY) * fade,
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
			math.clamp(Tune.SHELL_TRANSPARENCY - riseFlash * 0.32 + dip * 0.4, 0.3, 0.96),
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
