-- The Crystal Siege's own effects (siegeShow draws them; the fall, crater and blaze are meteorFx's and
-- upgradePodFx's), the missions' and the tutorial's crystals' too: pulses running out over the floor (one flat Part
-- each, two pictures on it: VFX.md 113), souls flying into the crystal, glints and chips (particles), prize pillars
-- and the world's tint. Parts are pooled in one folder, written each frame only while they move.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local HIDDEN = CFrame.new(0, -10000, 0)

local Tune = table.freeze({
	-- A pulse's sheet: this thick, its circle this share of the picture's half (the warnings' FILL), lifted off the
	-- floor by WAVE_LIFT.
	WAVE_THICKNESS = 0.05,
	WAVE_FILL = 0.94,
	WAVE_LIFT = 0.3,
	-- Its tint past its colour: white-hot at HOT, down to its colour's own at COOL (the pictures are drawn at half
	-- light), by the square of what is left of its run; written in STEPS of it, as its see-through is.
	HOT = 4.4,
	COOL = 1.7,
	STEPS = 20,
	-- The rim goes out over this stretch of its run, and the squares torn off behind it over this later one.
	FRONT_OUT = table.freeze({ 0.35, 0.74 }),
	TILES_OUT = table.freeze({ 0.62, 1 }),
	-- A soul: its ball SOUL_SIZE across (own a little bigger), flying an arc SOUL_ARC up plus a share of how far it
	-- goes, SOUL_SECONDS plus SOUL_PER_STUD a stud (to SOUL_MOST), faster as it goes. At most SOUL_LIMIT in the air.
	SOUL_SIZE = 0.6,
	SOUL_ARC = 5,
	SOUL_ARC_SHARE = 0.25,
	SOUL_SECONDS = 0.45,
	SOUL_PER_STUD = 0.008,
	SOUL_MOST = 1.05,
	SOUL_LIMIT = 60,
	-- A prize's pillar: PILLAR_WIDE across, shooting up PILLAR_TALL over PILLAR_UP, fading over PILLAR_SECONDS.
	PILLAR_WIDE = 3.8,
	PILLAR_TALL = 42,
	PILLAR_UP = 0.18,
	PILLAR_SECONDS = 1.8,
	-- Glints and chips: copies of each colour's emitters, taken in turn (one moved and fired twice in a frame draws
	-- one burst).
	COPIES = 4,
	-- The world's tint at its full: TintColor toward its colour by TINT, a little more contrast.
	TINT = 0.14,
	CONTRAST = 0.06,
})

-- A pulse's pictures (Assets/effects/pulses/pulse_pictures.py, pulse_ids.json): its rim with the light trailing in
-- from it, and the squares torn off behind; From: the least thickness over its radius they are drawn for.
type TWidth = { From: number, Front: string, Tiles: string }
local WIDTHS: { TWidth } = {
	{ From = 0.12, Front = "rbxassetid://134626683860508", Tiles = "rbxassetid://117747286566833" },
	{ From = 0.045, Front = "rbxassetid://72440489890955", Tiles = "rbxassetid://137055204911156" },
	{ From = 0, Front = "rbxassetid://106505194819396", Tiles = "rbxassetid://104602488168120" },
}

-- A pulse's flat Part and the two pictures on its top, and what was last written on them.
type TSheet = { Part: Part, Front: Decal, Tiles: Decal, Heat: number, FrontOut: number, TilesOut: number }

type TWave = {
	To: number,
	Seconds: number,
	Age: number,
	Color: Color3,
	Sheet: TSheet,
	IsSteady: boolean,
}

type TSoul = {
	Ball: Part,
	Trail: Trail,
	Top: Attachment,
	Bottom: Attachment,
	From: Vector3,
	Lift: Vector3,
	Target: () -> Vector3,
	Seconds: number,
	Age: number,
	OnArrive: () -> (),
}

type TPillar = { At: Vector3, Age: number, Part: Part, Height: number }

-- One copy of a colour's glints and chips, on an attachment of its own; a colour's copies, `Next` the one that throws
-- next.
type TSpark = { At: Attachment, Glint: ParticleEmitter, Chip: ParticleEmitter }
type TSparks = { Copies: { TSpark }, Next: number }

local siegeFx = {}

local folder: Folder? = nil
local random = Random.new()
local freePillars: { Part } = {}
local freeSheets: { TSheet } = {}
local freeSouls: { TSoul } = {}
local waves: { TWave } = {}
local souls: { TSoul } = {}
local pillars: { TPillar } = {}
local sparks: { [string]: TSparks } = {}
local particles = scaledEmitters.New()
local tint: ColorCorrectionEffect? = nil
local tintShown = -1

function siegeFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "SiegeFx"
	made.Parent = Workspace
	folder = made
	return made
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = siegeFx.Folder()
	return part
end

local function easeOut(t: number): number
	local u = 1 - math.clamp(t, 0, 1)
	return 1 - u * u * u
end

-- ============================== Pulses

local function newSheet(): TSheet
	local part = newPart("Pulse")
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 1
	local function picture(name: string, order: number): Decal
		local decal = Instance.new("Decal")
		decal.Name = name
		decal.Face = Enum.NormalId.Top
		decal.ZIndex = order
		decal.Parent = part
		return decal
	end
	return {
		Part = part,
		Front = picture("Front", 2),
		Tiles = picture("Tiles", 1),
		Heat = -1,
		FrontOut = -1,
		TilesOut = -1,
	}
end

-- A pulse out over the floor from `center` to `radius` over `seconds`, about `thick` across, in `color`: white-hot as
-- it leaves, cooling to its colour, its squares left behind as it goes. It slows as it goes; `isSteady`, it runs at one
-- speed, for a burst that takes each body as it reaches it.
function siegeFx.Wave(
	center: Vector3,
	radius: number,
	seconds: number,
	color: Color3,
	thick: number,
	isSteady: boolean?
)
	local sheet = table.remove(freeSheets) or newSheet()
	for _, width in WIDTHS do
		if thick / radius < width.From then continue end
		sheet.Front.Texture, sheet.Tiles.Texture = width.Front, width.Tiles
		break
	end
	sheet.Heat, sheet.FrontOut, sheet.TilesOut = -1, -1, -1
	-- Turned as it likes, so no two show the same squares.
	sheet.Part.CFrame = CFrame.new(center + UP * Tune.WAVE_LIFT)
		* CFrame.Angles(0, random:NextInteger(0, 3) * math.pi / 2, 0)
	table.insert(waves, {
		To = radius,
		Seconds = seconds,
		Age = 0,
		Color = color,
		Sheet = sheet,
		IsSteady = isSteady == true,
	})
end

-- How far out a picture is at `t` of a pulse's run, in Tune.STEPS steps.
local function outAt(t: number, over: { number }): number
	local u = math.clamp((t - over[1]) / (over[2] - over[1]), 0, 1)
	return math.round(u * u * Tune.STEPS) / Tune.STEPS
end

local function stepWave(wave: TWave, dt: number): boolean
	wave.Age += dt
	local t = wave.Age / wave.Seconds
	local sheet = wave.Sheet
	if t >= 1 then
		sheet.Part.CFrame = HIDDEN
		table.insert(freeSheets, sheet)
		return false
	end
	local radius = math.max(wave.To * (if wave.IsSteady then t else easeOut(t)), 0.5)
	local across = 2 * radius / Tune.WAVE_FILL
	sheet.Part.Size = Vector3.new(across, Tune.WAVE_THICKNESS, across)

	local heat = math.round((1 - t) * (1 - t) * Tune.STEPS) / Tune.STEPS
	if heat ~= sheet.Heat then
		sheet.Heat = heat
		local gain = Tune.COOL + (Tune.HOT - Tune.COOL) * heat
		local color = Color3.new(wave.Color.R * gain, wave.Color.G * gain, wave.Color.B * gain)
		sheet.Front.Color3, sheet.Tiles.Color3 = color, color
	end
	local frontOut, tilesOut = outAt(t, Tune.FRONT_OUT), outAt(t, Tune.TILES_OUT)
	if frontOut ~= sheet.FrontOut then
		sheet.FrontOut = frontOut
		sheet.Front.Transparency = frontOut
	end
	if tilesOut ~= sheet.TilesOut then
		sheet.TilesOut = tilesOut
		sheet.Tiles.Transparency = tilesOut
	end

	return true
end

-- ============================== Souls

local function newSoul(): TSoul
	local ball = newPart("Soul")
	ball.Shape = Enum.PartType.Ball
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.3, 0)
	top.Parent = ball
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -0.3, 0)
	bottom.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Enabled = false
	trail.Parent = ball
	return {
		Ball = ball,
		Trail = trail,
		Top = top,
		Bottom = bottom,
		From = Vector3.zero,
		Lift = Vector3.zero,
		Target = function()
			return Vector3.zero
		end,
		Seconds = 1,
		Age = 0,
		OnArrive = function() end,
	}
end

-- A soul out of a body at `from` flying into whatever `target` says (the crystal's heart as it moves), `isOwn` (this
-- player's kill) bigger and paler, `scale` times a soul's size (1 with none); `onArrive` as it goes in. Past SOUL_LIMIT
-- in the air it goes in at once.
function siegeFx.Soul(
	from: Vector3,
	target: () -> Vector3,
	color: Color3,
	isOwn: boolean,
	onArrive: () -> (),
	scale: number?
)
	if #souls >= Tune.SOUL_LIMIT then
		onArrive()
		return
	end
	local soul = table.remove(freeSouls) or newSoul()
	local distance = (target() - from).Magnitude
	local side = Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3))
	soul.From = from
	soul.Lift = UP * (Tune.SOUL_ARC + distance * Tune.SOUL_ARC_SHARE) + side
	soul.Target = target
	soul.Seconds = math.min(Tune.SOUL_SECONDS + distance * Tune.SOUL_PER_STUD, Tune.SOUL_MOST)
	soul.Age = 0
	soul.OnArrive = onArrive
	local size = (if isOwn then Tune.SOUL_SIZE * 1.4 else Tune.SOUL_SIZE) * (scale or 1)
	-- Its trail as wide as it is, for a bigger one.
	local half = if scale then size / 2 else 0.3
	soul.Top.Position = UP * half
	soul.Bottom.Position = -UP * half
	soul.Ball.Size = Vector3.one * size
	soul.Ball.Color = if isOwn then color:Lerp(WHITE, 0.45) else color
	soul.Ball.Transparency = 0
	soul.Ball.CFrame = CFrame.new(from)
	-- A bigger one's trail wide enough to show its colour: white, it would be a white streak.
	soul.Trail.Color = ColorSequence.new(if scale then color else WHITE, color)
	soul.Trail:Clear()
	soul.Trail.Enabled = true
	table.insert(souls, soul)
end

local function stepSoul(soul: TSoul, dt: number): boolean
	soul.Age += dt
	local t = math.clamp(soul.Age / soul.Seconds, 0, 1)
	-- Slow off the body, quick into the crystal.
	local u = t * t * (1.6 - 0.6 * t)
	local target = soul.Target()
	local control = (soul.From + target) / 2 + soul.Lift
	local a = soul.From:Lerp(control, u)
	local b = control:Lerp(target, u)
	soul.Ball.CFrame = CFrame.new(a:Lerp(b, u))
	if t < 1 then return true end
	soul.Trail.Enabled = false
	soul.Ball.CFrame = HIDDEN
	table.insert(freeSouls, soul)
	soul.OnArrive()
	return false
end

-- ============================== A prize

-- A pillar of light in `color` out of `at` (the floor), the bigger the `height` share.
function siegeFx.Pillar(at: Vector3, color: Color3, height: number)
	local part = table.remove(freePillars) or newPart("Pillar")
	part.Color = color
	table.insert(pillars, { At = at, Age = 0, Part = part, Height = height })
end

local function stepPillar(pillar: TPillar, dt: number): boolean
	pillar.Age += dt
	local height = pillar.Height
	local t = pillar.Age / Tune.PILLAR_SECONDS
	if t >= 1 then
		pillar.Part.CFrame = HIDDEN
		table.insert(freePillars, pillar.Part)
		return false
	end
	local tall = Tune.PILLAR_TALL * height * easeOut(pillar.Age / Tune.PILLAR_UP)
	local wide = Tune.PILLAR_WIDE * (0.6 + 0.4 * height) * (1 - 0.7 * t)
	pillar.Part.Size = Vector3.new(wide, math.max(tall, 0.2), wide)
	pillar.Part.CFrame = CFrame.new(pillar.At + UP * tall / 2) * CFrame.Angles(0, pillar.Age * 3, 0)
	pillar.Part.Transparency = 0.15 + 0.85 * t * t
	return true
end

-- ============================== Glints and chips

local function numbers(...: Vector2): NumberSequence
	local keys = {}
	for i, point in { ... } do
		keys[i] = NumberSequenceKeypoint.new(point.X, point.Y)
	end
	return NumberSequence.new(keys)
end

-- `color`'s emitters, made once: an emitter's Color repaints the particles it already threw.
local function newSparks(color: Color3): TSparks
	local ramp = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.18, color:Lerp(WHITE, 0.25)),
		ColorSequenceKeypoint.new(0.6, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(), 0.5)),
	})
	local function emitter(name: string, at: Attachment): ParticleEmitter
		local made = Instance.new("ParticleEmitter")
		made.Name = name
		made.Texture = voxels.BLOCK
		made.LightInfluence = 0
		made.Rate = 0
		made.Enabled = false
		made.EmissionDirection = Enum.NormalId.Top
		made.Color = ramp
		made.Parent = at
		return made
	end
	local copies = table.create(Tune.COPIES)
	for i = 1, Tune.COPIES do
		local at = burstHost.New("SiegeSparks")
		-- Jumping out quick and hanging there, drifting up.
		local glint = emitter("Glint", at)
		glint.SpreadAngle = Vector2.new(110, 110)
		glint.Lifetime = NumberRange.new(0.4, 0.85)
		glint.Speed = NumberRange.new(7, 20)
		glint.Drag = 5
		glint.Acceleration = Vector3.new(0, 5, 0)
		glint.Size = numbers(Vector2.new(0, 0.9), Vector2.new(0.25, 0.65), Vector2.new(1, 0))
		glint.LightEmission = 0.8
		glint.Brightness = 1.7
		-- A bigger piece of it thrown out and falling, in its colour to the end.
		local chip = emitter("Chip", at)
		chip.SpreadAngle = Vector2.new(60, 60)
		chip.Lifetime = NumberRange.new(0.6, 1)
		chip.Speed = NumberRange.new(15, 30)
		chip.Drag = 0.6
		chip.Acceleration = Vector3.new(0, -60, 0)
		chip.Size = numbers(Vector2.new(0, 1.2), Vector2.new(0.7, 1), Vector2.new(1, 0))
		chip.LightEmission = 0.4
		chip.Brightness = 1.4
		for _, each in { glint, chip } do
			voxels.Dress(each)
			scaledEmitters.Add(particles, each)
		end
		copies[i] = { At = at, Glint = glint, Chip = chip }
	end
	return { Copies = copies, Next = 1 }
end

-- The copy of `color`'s emitters that throws next, moved to `at`.
local function sparkAt(at: Vector3, color: Color3): TSpark
	local key = color:ToHex()
	local kept = sparks[key]
	if not kept then
		kept = newSparks(color)
		sparks[key] = kept
	end
	local spark = kept.Copies[kept.Next]
	kept.Next = kept.Next % #kept.Copies + 1
	burstHost.PlaceAt(spark.At, at)
	return spark
end

-- `count` glints out of `at` in `color`, jumping out, hanging and shrinking away: the crystal's sparkle.
function siegeFx.Glints(at: Vector3, count: number, color: Color3)
	fxBudget.Emit(sparkAt(at, color).Glint, count, at)
end

-- `count` chips of the crystal knocked off `at`, thrown out and falling.
function siegeFx.Chips(at: Vector3, count: number, color: Color3)
	fxBudget.Emit(sparkAt(at, color).Chip, count, at)
end

-- ============================== The world's tint

-- The world tinted `share` (0 to 1) of its full toward `color`, written in steps, only on a change.
function siegeFx.Tint(share: number, color: Color3)
	local stepped = math.round(math.clamp(share, 0, 1) * 30) / 30
	if stepped == tintShown then return end
	tintShown = stepped
	if stepped <= 0 then
		if tint then tint.Enabled = false end
		return
	end
	local made = tint or Instance.new("ColorCorrectionEffect")
	if not tint then
		made.Name = "SiegeTint"
		made.Parent = Lighting
		tint = made
	end
	made.Enabled = true
	made.TintColor = WHITE:Lerp(color, Tune.TINT * stepped)
	made.Contrast = Tune.CONTRAST * stepped
end

-- ============================== The frame

local function stepAll<T>(list: { T }, step: (T, number) -> boolean, dt: number)
	local index = 1
	while index <= #list do
		if step(list[index], dt) then
			index += 1
		else
			table.remove(list, index)
		end
	end
end

-- Once a frame, with the seconds the match moved (0 while it is stopped).
function siegeFx.Step(dt: number)
	scaledEmitters.Tick(particles)
	if dt <= 0 then return end
	stepAll(waves, stepWave, dt)
	stepAll(souls, stepSoul, dt)
	stepAll(pillars, stepPillar, dt)
end

-- Fetched as the client starts, before the first is thrown: a pulse is over sooner than its pictures come in.
task.spawn(function()
	local ids = {}
	for _, width in WIDTHS do
		table.insert(ids, width.Front)
		table.insert(ids, width.Tiles)
	end
	ContentProvider:PreloadAsync(ids)
end)

return siegeFx
