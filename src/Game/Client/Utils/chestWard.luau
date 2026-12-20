-- A chest's ward as this client draws it (ChestsService.Ward, VFX.md 109): the push that throws the crowd off a chest
-- as it starts opening, and the circle on the floor no monster walks into until its find has landed, one Texture of
-- the warnings' circle with a shine of its own (Assets/effects/chestward/ward_pictures.py) and a low wall standing up
-- off its rim, never a dome. Runs on the match's clock; everything is written only when it moves a step.
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local chestWard = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	BLOCK = "rbxassetid://89149759592651",
	SOFT = "rbxassetid://131076345923453",
	PUFF = "rbxassetid://137289777881204",
	FRAME = "rbxassetid://95964908646384",
})

-- A ward's picture: its circle for its radius, the radius, and the square it is drawn on (studs).
type TPicture = { Image: string, Radius: number, Width: number }

-- ward_pictures.py's circles (ward_ids.json), drawn as the warnings' small and large ones (LARGE_RADIUS).
local IMAGES = table.freeze({
	Small = "rbxassetid://140637105839544",
	Large = "rbxassetid://123234505557373",
})

-- The low wall up off its rim (wall_pictures.py, its Rising look, ward_ids.json): its picture, its height with the
-- clear gutter over and under its art and the foot's white run on down under it (both sunk into the floor), a repeat's
-- length round the ring, and how far in from the circle's edge it stands (on its white rim, so the rim runs into its
-- foot), in studs. Four Beams a ring, each a quarter of it curved as a circle (a Beam lays its picture's y along
-- itself, so the picture is saved turned).
local WALL = table.freeze({
	Image = "rbxassetid://125553271793237",
	Height = 3.6375,
	Gutter = 6 / 64,
	Sink = 0.15,
	Repeat = 2.59,
	Inset = 0.1,
})
-- A cubic Bezier through a quarter circle: its handles this share of the radius.
local QUARTER_HANDLE = 4 / 3 * math.tan(math.pi / 8)

-- Its colours: a pale, its hue, and a deep tone its ramps end in.
export type TPalette = { Pale: Color3, Hue: Color3, Deep: Color3 }

local WHITE = Color3.new(1, 1, 1)
local WHITE_HOT = floorWarning.WHITE_HOT
local Look = floorWarning.Look
local UP = Vector3.yAxis
local TAU = 2 * math.pi
local DUST = Color3.fromRGB(150, 142, 132)
local PARKED = CFrame.new(0, -500, 0)

local Tune = table.freeze({
	-- The circle stands as a warning does (floorWarning's LIFT and THICKNESS), a little over one beside it.
	LIFT = Look.LIFT + 0.02,
	-- The push: the circle itself bursts out of the chest's feet, white-hot, from BURST_FROM of its size, racing out
	-- (eased out) over LAND_AT as it shoves the crowd before it, and lands there.
	BURST_FROM = 0.1,
	LAND_AT = 0.12,
	-- The circle landing as a warning does (floorWarning's POP_SCALE and POP_SECONDS), white-hot, settling to its pale
	-- tone and by SETTLE_SECONDS to its hue. With no push (the siege's, under its own burst) it lands as it is raised.
	SETTLE_SECONDS = 0.42,
	-- Standing, it glows GLOW past its colour (brighter than a warning's outline, the user's, 2026-12-19), breathing
	-- BREATH more at BREATH_HZ. A punch on it lights only where it lands (a whole crowd punches it at once: a flare of
	-- the whole circle a punch never went out), at most one every STRIKE_GAP a ward.
	GLOW = 1.35,
	BREATH = 0.18,
	BREATH_HZ = 0.8,
	STRIKE_GAP = 0.07,
	-- Its last WARN seconds it blinks from BLINK_HZ to BLINK_HZ_LAST, down to BLINK_LOW of its tint and BLINK_CLEAR
	-- see-through.
	WARN = 0.8,
	BLINK_HZ = 6,
	BLINK_HZ_LAST = 14,
	BLINK_LOW = 0.45,
	BLINK_CLEAR = 0.55,
	-- Its fall: a flash, then grown to FALL_GROW and gone over FALL_SECONDS.
	FALL_SECONDS = 0.28,
	FALL_GROW = 1.12,
	-- Written only in these steps: its size in hundredths, its colour and see-through in STEPS.
	STEPS = 32,
	-- Pixels rising off its rim: RISE_BASE a second and RISE_PER_STUD more a stud of its radius, RISE_MOST at most.
	RISE_BASE = 4,
	RISE_PER_STUD = 0.55,
	RISE_MOST = 28,
	-- What each beat throws, scaled by a ward's size where it is round its rim (the rim's by sqrt(radius / 14)).
	PUSH = table.freeze({
		Core = 1,
		Wash = 1,
		Bars = 5,
		BarsDeep = 1,
		Sparks = 9,
		Shell = 18,
		ShellDeep = 7,
		Dust = 12,
	}),
	LAND = table.freeze({ Crumbs = 22, CrumbsDeep = 8 }),
	FALL = table.freeze({ Fall = 20, FallDeep = 8, FallDust = 10, FallSparks = 12 }),
	STRIKE = table.freeze({ Flash = 1, Spark = 3, Chips = 4 }),
	-- The push's light: a flash of LIGHT, its range LIGHT_RANGE growing LIGHT_SPREAD as it dies over LIGHT_SECONDS.
	LIGHT = 0.8,
	LIGHT_RANGE = 18,
	LIGHT_SPREAD = 0.45,
	LIGHT_SECONDS = 0.42,
	-- The radius its rim's counts are sized at.
	SIZED_AT = 14,
	-- The wall: up out of the floor off the landed circle's rim over WALL_RISE_SECONDS in WALL_RISE_STEPS, glowing
	-- WALL_BRIGHTNESS; it sinks back as the circle falls. A punch flashes it where it lands and throws a square ring
	-- out over it.
	WALL_RISE_SECONDS = 0.1,
	WALL_RISE_STEPS = 5,
	WALL_BRIGHTNESS = 1.6,
	WALL_LIGHT_EMISSION = 0.5,
	WALL_STRIKE = table.freeze({ WallFlash = 1, WallRing = 1 }),
})

type TSlot = {
	Picture: TPicture,
	Floor: Part,
	Texture: Texture,
	-- The push's heart (an attachment at the chest's feet) and a small upright cylinder round it its radial layers are
	-- thrown from; the rim's cylinder, the circle's size; the strike's point.
	Heart: Attachment,
	Light: PointLight,
	Burst: Part,
	Rim: Part,
	Strike: Attachment,
	Layers: { [string]: ParticleEmitter },
	-- The wall (nil with no picture): the part its corners ride, the quarter Beams between them, and the punch's point
	-- on it.
	Wall: Part?,
	Corners: { Attachment },
	Beams: { Beam },
	WallStrike: Attachment,
	-- Whether it shows a ward (false: free), its palette and clocks, and whether it burst out of the chest (a push).
	IsShown: boolean,
	IsPushed: boolean,
	Palette: TPalette,
	At: Vector3,
	RaisedAt: number,
	LandsAt: number,
	EndsAt: number,
	StruckAt: number,
	IsLanded: boolean,
	IsFallen: boolean,
	RiseOwed: number,
	-- What was last written.
	Scale: number,
	Color: Color3,
	Transparency: number,
	LightOn: boolean,
	Tinted: TPalette?,
	WallScale: number,
	WallRise: number,
	WallColor: Color3,
}

local particles = scaledEmitters.New()
local slots: { TSlot } = {}
local pictures: { [number]: TPicture } = {}
-- Punches on a ward still to land: its slot, the way out from its middle to the puncher, the clock it lands at.
type TPunch = { Slot: TSlot, Way: Vector3, LandsAt: number }
local punches: { TPunch } = {}
local folder: Folder? = nil

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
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

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "ChestWards"
	made.Parent = Workspace
	folder = made
	return made
end

local function newPart(name: string, shape: Enum.PartType, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = PARKED
	part.Parent = folderOf()
	return part
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.zero
	emitter.Parent = parent
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	scaledEmitters.Add(particles, emitter)
	return emitter
end

-- Thrown out from a cylinder's curved side (its part's X turned up), every way round at once: one Emit a burst (an
-- emitter moved and fired twice in a frame draws one burst, VFX.md 6). A Cylinder emitter's axis is picked by its
-- EmissionDirection: Top runs it along the part's X, Right and Left along its Z (ror's SHAPE_FRAMES, measured on the
-- client), so a Right one round a part turned up throws a ring standing on its edge.
local function radial(emitter: ParticleEmitter, spread: number)
	emitter.Shape = Enum.ParticleEmitterShape.Cylinder
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(spread, spread)
end

-- A flat layer lying on the floor (faced up by a breath of speed up).
local function flat(emitter: ParticleEmitter)
	emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Speed = NumberRange.new(0.01)
end

-- The pixels of a burst as paint in the full hue (VFX.md 68: white only at birth, a ramp ending in the deep tone,
-- solid to the end, its size bringing it to nothing), or with `isDeep` the third in the deep tone, unlit.
local function paintPixels(emitter: ParticleEmitter, isDeep: boolean)
	emitter.LightEmission = if isDeep then 0 else 0.45
	emitter.Brightness = if isDeep then 1 else 1.5
	emitter.Transparency = numbers({ 0, 0, 1, 0 })
end

-- Each slot's layers, made once and tinted per ward (Tint).
local function newLayers(slot: TSlot): { [string]: ParticleEmitter }
	local heart, burst, rim, strike = slot.Heart, slot.Burst, slot.Rim, slot.Strike
	local radius = slot.Picture.Radius
	local layers: { [string]: ParticleEmitter } = {}

	-- The heart: white-hot and biggest on its first frame, gone in a tenth of a second.
	local core = newEmitter("Core", Sprites.BLOCK, heart)
	core.Speed = NumberRange.new(0)
	core.Lifetime = NumberRange.new(0.09)
	core.Size = numbers({ 0, 5, 0.3, 2.2, 1, 0.3 })
	core.LightEmission = 1
	core.Brightness = 1.8
	layers.Core = core

	-- The pool of light it stands in, lying on the floor.
	local wash = newEmitter("Wash", Sprites.SOFT, heart)
	flat(wash)
	wash.Lifetime = NumberRange.new(0.2)
	wash.Size = numbers({ 0, radius * 1.1, 1, radius * 1.4 })
	wash.Transparency = numbers({ 0, 0.62, 1, 1 })
	wash.LightEmission = 1
	layers.Wash = wash

	-- The first frame's own picture: long thin bars out along the floor, one in the deep tone.
	local bars = newEmitter("Bars", Sprites.BLOCK, burst)
	radial(bars, 3)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.8, 1, -3.8 })
	bars.Speed = NumberRange.new(90, 150)
	bars.Drag = 14
	bars.Lifetime = NumberRange.new(0.05, 0.07)
	bars.Size = numbers({ 0, 1.1, 1, 0.7 })
	bars.LightEmission = 1
	bars.Brightness = 1.8
	layers.Bars = bars
	local barsDeep = newEmitter("BarsDeep", Sprites.BLOCK, burst)
	radial(barsDeep, 3)
	barsDeep.Orientation = Enum.ParticleOrientation.VelocityParallel
	barsDeep.Squash = numbers({ 0, -3.4, 1, -3.4 })
	barsDeep.Speed = NumberRange.new(80, 120)
	barsDeep.Drag = 14
	barsDeep.Lifetime = NumberRange.new(0.06, 0.08)
	barsDeep.Size = numbers({ 0, 1, 1, 0.6 })
	barsDeep.LightEmission = 0
	layers.BarsDeep = barsDeep

	-- Thick glowing streaks flying out (the explosion glow's: VFX.md 69), gone before they slow.
	local sparks = newEmitter("Sparks", Sprites.BLOCK, burst)
	radial(sparks, 14)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = numbers({ 0, -2.6, 1, -1.4 })
	sparks.Speed = NumberRange.new(radius * 1.9, radius * 3.2)
	sparks.Drag = 2.5
	sparks.Lifetime = NumberRange.new(0.3, 0.5)
	sparks.Size = numbers({ 0, 0.55, 0.7, 0.45, 1, 0 })
	sparks.LightEmission = 1
	sparks.Brightness = 2
	layers.Sparks = sparks

	-- Pixels thrown out so the drag stops them on the circle, hanging there (VFX.md 68's jump and hang), a third deep.
	local drag = 10
	local hang = radius * drag * 0.693
	local shell = newEmitter("Shell", Sprites.BLOCK, burst)
	radial(shell, 10)
	shell.Speed = NumberRange.new(hang * 0.82, hang)
	shell.Drag = drag
	shell.Acceleration = Vector3.new(0, 3, 0)
	shell.Lifetime = NumberRange.new(0.55, 0.8)
	shell.Size = numbers({ 0, 0.55, 0.25, 0.95, 0.7, 0.75, 1, 0 })
	paintPixels(shell, false)
	layers.Shell = shell
	local shellDeep = newEmitter("ShellDeep", Sprites.BLOCK, burst)
	radial(shellDeep, 10)
	shellDeep.Speed = NumberRange.new(hang * 0.75, hang * 0.95)
	shellDeep.Drag = drag
	shellDeep.Acceleration = Vector3.new(0, 2, 0)
	shellDeep.Lifetime = NumberRange.new(0.65, 0.9)
	shellDeep.Size = numbers({ 0, 0.5, 0.25, 0.85, 0.7, 0.7, 1, 0 })
	paintPixels(shellDeep, true)
	layers.ShellDeep = shellDeep

	-- Dust blown out flat along the floor, each puff its own way, stopping short of the circle.
	local dust = newEmitter("Dust", Sprites.PUFF, burst)
	radial(dust, 4)
	dust.Speed = NumberRange.new(radius * 5, radius * 7.6)
	dust.Drag = 8
	dust.Acceleration = Vector3.new(0, 1.5, 0)
	dust.Lifetime = NumberRange.new(0.6, 0.9)
	dust.Size = numbers({ 0, 1.2, 0.4, 2.6, 1, 3.4 })
	dust.Transparency = numbers({ 0, 0.62, 0.5, 0.7, 1, 1 })
	dust.LightInfluence = 1
	dust.Color = ramp(DUST, DUST:Lerp(Color3.new(0, 0, 0), 0.25))
	layers.Dust = dust

	-- The circle landing: pixels jumping up off its rim and falling back, a third deep.
	local crumbs = newEmitter("Crumbs", Sprites.BLOCK, rim)
	radial(crumbs, 60)
	crumbs.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
	crumbs.Speed = NumberRange.new(4, 9)
	crumbs.Drag = 2
	crumbs.Acceleration = Vector3.new(0, -22, 0)
	crumbs.Lifetime = NumberRange.new(0.45, 0.75)
	crumbs.Size = numbers({ 0, 0.45, 0.3, 0.6, 1, 0 })
	paintPixels(crumbs, false)
	layers.Crumbs = crumbs
	local crumbsDeep = newEmitter("CrumbsDeep", Sprites.BLOCK, rim)
	radial(crumbsDeep, 60)
	crumbsDeep.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
	crumbsDeep.Speed = NumberRange.new(3, 7)
	crumbsDeep.Drag = 2
	crumbsDeep.Acceleration = Vector3.new(0, -22, 0)
	crumbsDeep.Lifetime = NumberRange.new(0.5, 0.8)
	crumbsDeep.Size = numbers({ 0, 0.45, 0.3, 0.55, 1, 0 })
	paintPixels(crumbsDeep, true)
	layers.CrumbsDeep = crumbsDeep

	-- Standing: pixels rising slowly off its rim (thrown a few a frame, never by Rate: VFX.md 97).
	local rise = newEmitter("Rise", Sprites.BLOCK, rim)
	radial(rise, 20)
	rise.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
	rise.Speed = NumberRange.new(0.2, 0.8)
	rise.Acceleration = Vector3.new(0, 4.5, 0)
	rise.Drag = 1
	rise.Lifetime = NumberRange.new(0.8, 1.3)
	rise.Size = numbers({ 0, 0.15, 0.25, 0.42, 1, 0 })
	rise.LightEmission = 0.5
	rise.Brightness = 1.6
	layers.Rise = rise

	-- Its fall: pixels thrown out off its rim, a third deep, and dust pushed out along the floor with the crowd.
	local fall = newEmitter("Fall", Sprites.BLOCK, rim)
	radial(fall, 24)
	fall.Speed = NumberRange.new(16, 30)
	fall.Drag = 5
	fall.Acceleration = Vector3.new(0, 4, 0)
	fall.Lifetime = NumberRange.new(0.4, 0.65)
	fall.Size = numbers({ 0, 0.5, 0.25, 0.7, 1, 0 })
	paintPixels(fall, false)
	layers.Fall = fall
	local fallDeep = newEmitter("FallDeep", Sprites.BLOCK, rim)
	radial(fallDeep, 24)
	fallDeep.Speed = NumberRange.new(12, 24)
	fallDeep.Drag = 5
	fallDeep.Acceleration = Vector3.new(0, 3, 0)
	fallDeep.Lifetime = NumberRange.new(0.45, 0.7)
	fallDeep.Size = numbers({ 0, 0.45, 0.25, 0.65, 1, 0 })
	paintPixels(fallDeep, true)
	layers.FallDeep = fallDeep
	local fallDust = newEmitter("FallDust", Sprites.PUFF, rim)
	radial(fallDust, 4)
	fallDust.Speed = NumberRange.new(20, 34)
	fallDust.Drag = 8
	fallDust.Acceleration = Vector3.new(0, 1.5, 0)
	fallDust.Lifetime = NumberRange.new(0.5, 0.8)
	fallDust.Size = numbers({ 0, 1, 0.4, 2.2, 1, 2.8 })
	fallDust.Transparency = numbers({ 0, 0.65, 0.5, 0.72, 1, 1 })
	fallDust.LightInfluence = 1
	fallDust.Color = ramp(DUST, DUST:Lerp(Color3.new(0, 0, 0), 0.25))
	layers.FallDust = fallDust
	-- And thick glowing streaks flying out off it with the shove, gone before they slow.
	local fallSparks = newEmitter("FallSparks", Sprites.BLOCK, rim)
	radial(fallSparks, 10)
	fallSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	fallSparks.Squash = numbers({ 0, -2.4, 1, -1.3 })
	fallSparks.Speed = NumberRange.new(24, 40)
	fallSparks.Drag = 2.5
	fallSparks.Lifetime = NumberRange.new(0.25, 0.42)
	fallSparks.Size = numbers({ 0, 0.5, 0.7, 0.4, 1, 0 })
	fallSparks.LightEmission = 1
	fallSparks.Brightness = 2
	layers.FallSparks = fallSparks

	-- A punch on it: a flat flash on the floor where it landed, short streaks jumping up off it over the puncher's
	-- legs, and chips glancing back out at the puncher.
	local flash = newEmitter("Flash", Sprites.BLOCK, strike)
	flat(flash)
	flash.Lifetime = NumberRange.new(0.12)
	flash.Size = numbers({ 0, 3.6, 1, 0.5 })
	flash.Transparency = numbers({ 0, 0, 1, 0.5 })
	flash.LightEmission = 1
	flash.Brightness = 1.8
	layers.Flash = flash
	local spark = newEmitter("Spark", Sprites.BLOCK, strike)
	spark.EmissionDirection = Enum.NormalId.Top
	spark.SpreadAngle = Vector2.new(22, 22)
	spark.Orientation = Enum.ParticleOrientation.VelocityParallel
	spark.Squash = numbers({ 0, -2.4, 1, -1.4 })
	spark.Speed = NumberRange.new(16, 24)
	spark.Drag = 4
	spark.Lifetime = NumberRange.new(0.12, 0.2)
	spark.Size = numbers({ 0, 0.42, 1, 0.2 })
	spark.LightEmission = 1
	spark.Brightness = 2
	layers.Spark = spark
	local chips = newEmitter("Chips", Sprites.BLOCK, strike)
	chips.EmissionDirection = Enum.NormalId.Front
	chips.SpreadAngle = Vector2.new(40, 40)
	chips.Speed = NumberRange.new(8, 15)
	chips.Drag = 2
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.Lifetime = NumberRange.new(0.3, 0.45)
	chips.Size = numbers({ 0, 0.45, 0.3, 0.55, 1, 0 })
	paintPixels(chips, false)
	layers.Chips = chips

	-- And on the wall: a flash facing the puncher and a square ring thrown out over the wall from it.
	local height = WALL.Height
	local wallFlash = newEmitter("WallFlash", Sprites.BLOCK, slot.WallStrike)
	wallFlash.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wallFlash.EmissionDirection = Enum.NormalId.Front
	wallFlash.Speed = NumberRange.new(0.01)
	wallFlash.Lifetime = NumberRange.new(0.12)
	wallFlash.Size = numbers({ 0, height * 1.1, 1, height * 0.4 })
	wallFlash.Transparency = numbers({ 0, 0, 1, 0.5 })
	wallFlash.LightEmission = 1
	wallFlash.Brightness = 1.8
	layers.WallFlash = wallFlash
	local wallRing = newEmitter("WallRing", Sprites.FRAME, slot.WallStrike)
	wallRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wallRing.EmissionDirection = Enum.NormalId.Front
	wallRing.Speed = NumberRange.new(0.01)
	wallRing.Lifetime = NumberRange.new(0.2)
	wallRing.Size = numbers({ 0, height * 0.3, 0.25, height * 0.8, 1, height })
	wallRing.Transparency = numbers({ 0, 0, 0.6, 0.2, 1, 1 })
	wallRing.LightEmission = 1
	wallRing.Brightness = 1.6
	layers.WallRing = wallRing

	for _, emitter in layers do
		if emitter.Texture == Sprites.BLOCK then voxels.Dress(emitter) end
	end

	return layers
end

-- The circle for a ward of `radius` (a smaller one's heavier rim under LARGE_RADIUS), on a square its picture's fill
-- (IMAGE_FILL) makes `radius` round.
local function pictureFor(radius: number): TPicture
	local found = pictures[radius]
	if found then return found end
	local made = table.freeze({
		Image = if radius >= Look.LARGE_RADIUS then IMAGES.Large else IMAGES.Small,
		Radius = radius,
		Width = 2 * radius / Look.IMAGE_FILL,
	})
	pictures[radius] = made
	return made
end

-- `slot`'s wall (with a picture to draw): four corners round its rim, each's X along the ring and its Y up (a Beam's
-- width runs along its attachments' Y), and a Beam curved from each to the next, the picture fitted a whole number of
-- times into each quarter.
local function newWall(slot: TSlot)
	if WALL.Image == "" then return end
	local radius = slot.Picture.Radius
	local wall = newPart("WardWall", Enum.PartType.Block, Vector3.one * 0.2)
	local corners = table.create(4)
	for i = 1, 4 do
		local corner = Instance.new("Attachment")
		corner.Name = `Corner{i}`
		corner.Parent = wall
		corners[i] = corner
	end

	local quarter = math.pi * radius / 2
	local beams = table.create(4)
	for i, corner in corners do
		local beam = Instance.new("Beam")
		beam.Attachment0 = corner
		beam.Attachment1 = corners[i % 4 + 1]
		beam.FaceCamera = false
		beam.Segments = math.clamp(math.round(quarter / 1.2), 8, 48)
		beam.Width0 = WALL.Height
		beam.Width1 = WALL.Height
		beam.Texture = WALL.Image
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = math.max(math.round(quarter / WALL.Repeat), 1)
		beam.LightInfluence = 0
		beam.LightEmission = Tune.WALL_LIGHT_EMISSION
		beam.Brightness = Tune.WALL_BRIGHTNESS
		beam.Parent = wall
		beams[i] = beam
	end
	slot.Wall = wall
	slot.Corners = corners
	slot.Beams = beams
end

-- `slot`'s wall corners at `scale` of its radius.
local function placeCorners(slot: TSlot, scale: number)
	local radius = slot.Picture.Radius * scale - WALL.Inset
	for i, corner in slot.Corners do
		local angle = (i - 1) * math.pi / 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		corner.CFrame = CFrame.fromMatrix(out * radius, Vector3.new(-out.Z, 0, out.X), UP)
	end
	for _, beam in slot.Beams do
		beam.CurveSize0 = radius * QUARTER_HANDLE
		beam.CurveSize1 = radius * QUARTER_HANDLE
	end
end

-- A free slot for a ward of `radius`, made the first time one is wanted.
local function slotFor(radius: number): TSlot
	for _, slot in slots do
		if slot.Picture.Radius == radius and not slot.IsShown then return slot end
	end

	local picture = pictureFor(radius)
	local floor = newPart("Ward", Enum.PartType.Block, Vector3.new(picture.Width, Look.THICKNESS, picture.Width))
	local texture = Instance.new("Texture")
	texture.Face = Enum.NormalId.Top
	texture.Texture = picture.Image
	texture.StudsPerTileU = picture.Width
	texture.StudsPerTileV = picture.Width
	texture.Transparency = 1
	texture.Parent = floor
	local heart = Instance.new("Attachment")
	heart.Name = "WardHeart"
	heart.Parent = Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Brightness = 0
	light.Range = Tune.LIGHT_RANGE
	light.Shadows = false
	light.Enabled = false
	light.Parent = heart
	local strike = Instance.new("Attachment")
	strike.Name = "WardStrike"
	strike.Parent = Workspace.Terrain
	local wallStrike = Instance.new("Attachment")
	wallStrike.Name = "WardWallStrike"
	wallStrike.Parent = Workspace.Terrain
	local diameter = picture.Radius * 2
	local slot: TSlot = {
		Picture = picture,
		Floor = floor,
		Texture = texture,
		Heart = heart,
		Light = light,
		Burst = newPart("WardBurst", Enum.PartType.Cylinder, Vector3.new(0.6, 2.4, 2.4)),
		Rim = newPart("WardRim", Enum.PartType.Cylinder, Vector3.new(0.5, diameter, diameter)),
		Strike = strike,
		Layers = {},
		Wall = nil,
		Corners = {},
		Beams = {},
		WallStrike = wallStrike,
		IsShown = false,
		IsPushed = false,
		Palette = { Pale = WHITE, Hue = WHITE, Deep = WHITE },
		At = Vector3.zero,
		RaisedAt = 0,
		LandsAt = 0,
		EndsAt = 0,
		StruckAt = -math.huge,
		IsLanded = false,
		IsFallen = false,
		RiseOwed = 0,
		Scale = -1,
		Color = texture.Color3,
		Transparency = 1,
		LightOn = false,
		Tinted = nil,
		WallScale = -1,
		WallRise = -1,
		WallColor = WHITE,
	}
	slot.Layers = newLayers(slot)
	newWall(slot)
	table.insert(slots, slot)
	return slot
end

-- `slot`'s layers in `palette`, written only when it changes.
local function tint(slot: TSlot, palette: TPalette)
	if slot.Tinted == palette then return end
	slot.Tinted = palette
	local layers = slot.Layers
	local hot = ramp(WHITE, palette.Pale, palette.Hue)
	layers.Core.Color = ramp(WHITE, WHITE, palette.Pale)
	layers.Wash.Color = ramp(palette.Pale, palette.Hue)
	layers.Bars.Color = ramp(WHITE, palette.Pale)
	layers.BarsDeep.Color = ramp(palette.Deep, palette.Deep)
	layers.Sparks.Color = hot
	layers.FallSparks.Color = hot
	layers.Flash.Color = ramp(WHITE, palette.Pale, palette.Hue)
	layers.Spark.Color = hot
	local paint = ramp(WHITE, palette.Hue, palette.Hue, palette.Deep)
	local deep = ramp(palette.Deep, palette.Deep:Lerp(Color3.new(0, 0, 0), 0.3))
	for _, name in { "Shell", "Crumbs", "Fall", "Chips" } do
		layers[name].Color = paint
	end
	for _, name in { "ShellDeep", "CrumbsDeep", "FallDeep" } do
		layers[name].Color = deep
	end
	layers.Rise.Color = ramp(palette.Pale, palette.Hue, palette.Deep)
	slot.Light.Color = palette.Hue
end

-- How many of `count` a rim's layer throws at `radius` (by the square root of its size, VFX.md 68).
local function sized(count: number, radius: number): number
	return math.round(count * math.sqrt(radius / Tune.SIZED_AT))
end

local function emitAll(slot: TSlot, counts: { [string]: number }, at: Vector3, isRim: boolean)
	local radius = slot.Picture.Radius
	for name, count in counts do
		local emitter = slot.Layers[name]
		if emitter then fxBudget.Emit(emitter, if isRim then sized(count, radius) else count, at) end
	end
end

-- The ward's circle up at `at` (its floor, the chest's feet), `radius` studs round, in `palette`, standing `seconds`
-- of the match's clock; `isPushed` with the push that threw the crowd off it as it rose (the siege's is its own
-- burst's).
function chestWard.Raise(at: Vector3, radius: number, palette: TPalette, seconds: number, isPushed: boolean)
	local clock = scaledEmitters.Tick(particles)
	local slot = slotFor(radius)
	tint(slot, palette)
	slot.IsShown = true
	slot.IsPushed = isPushed
	slot.Palette = palette
	slot.At = at
	slot.RaisedAt = clock
	slot.LandsAt = clock + (if isPushed then Tune.LAND_AT else 0)
	slot.EndsAt = clock + seconds
	slot.StruckAt = -math.huge
	slot.IsLanded = false
	slot.IsFallen = false
	slot.RiseOwed = 0
	slot.Scale = -1
	slot.WallScale = -1
	slot.WallRise = -1

	local up = CFrame.new(at + UP * 0.5) * CFrame.Angles(0, 0, math.pi / 2)
	slot.Burst.CFrame = up
	slot.Rim.CFrame = up
	slot.Heart.WorldCFrame = CFrame.new(at + UP * Tune.LIFT * 2)
	-- Placed once: its size steps grow it about its middle.
	slot.Floor.CFrame = CFrame.new(at + UP * (Tune.LIFT - Look.THICKNESS / 2))
	if not isPushed then return end

	emitAll(slot, Tune.PUSH, at, false)
	slot.Light.Enabled = true
	slot.LightOn = true
end

-- Whether any ward stands (a cheap test before Strike).
function chestWard.IsAny(): boolean
	for _, slot in slots do
		if slot.IsShown then return true end
	end

	return false
end

-- A monster's punch from `at` (its feet), reaching `reach` studs, landing `delay` seconds from now: the ward whose
-- edge it lands on lights there as it lands (a flash on the floor at its rim facing it, streaks up, chips glancing
-- back). Returns whether one is struck.
function chestWard.Strike(at: Vector3, reach: number, delay: number): boolean
	local landsAt = particles.Clock + delay
	for _, slot in slots do
		if not slot.IsShown or slot.IsFallen or landsAt < slot.LandsAt or landsAt >= slot.EndsAt then continue end
		local radius = slot.Picture.Radius
		local out = Vector3.new(at.X - slot.At.X, 0, at.Z - slot.At.Z)
		local distance = out.Magnitude
		if distance < radius - 1 or distance > radius + reach or math.abs(at.Y - slot.At.Y) > 6 then continue end
		if math.abs(landsAt - slot.StruckAt) < Tune.STRIKE_GAP then return true end
		slot.StruckAt = landsAt
		table.insert(
			punches,
			{ Slot = slot, Way = if distance > 1e-3 then out / distance else Vector3.zAxis, LandsAt = landsAt }
		)
		return true
	end

	return false
end

-- Every ward gone at once, unseen (the run over).
function chestWard.Clear()
	table.clear(punches)
	for _, slot in slots do
		if not slot.IsShown then continue end
		slot.IsShown = false
		slot.Floor.CFrame = PARKED
		local wall = slot.Wall
		if wall then wall.CFrame = PARKED end
		slot.Light.Enabled = false
		slot.LightOn = false
	end
end

local function stepped(value: number): number
	return math.round(value * Tune.STEPS) / Tune.STEPS
end

local function glowing(color: Color3, glow: number): Color3
	return Color3.new(color.R * glow, color.G * glow, color.B * glow)
end

-- `slot`'s circle `age` seconds after it landed (negative: not yet), `left` before it falls: its scale, its tint and
-- how see-through it is.
local function circleNow(slot: TSlot, age: number, left: number): (number, Color3, number)
	local palette = slot.Palette
	if age < 0 then
		if not slot.IsPushed then return 1, palette.Hue, 1 end
		local t = math.clamp(1 + age / Tune.LAND_AT, 0, 1)
		local eased = 1 - (1 - t) * (1 - t) * (1 - t)
		return Tune.BURST_FROM + (Look.POP_SCALE - Tune.BURST_FROM) * eased, WHITE_HOT, 0
	end
	if left <= 0 then
		local t = stepped(math.clamp(-left / Tune.FALL_SECONDS, 0, 1))
		local eased = 1 - (1 - t) * (1 - t)
		return 1 + (Tune.FALL_GROW - 1) * eased, WHITE_HOT:Lerp(palette.Hue, t), t
	end
	if age < Look.POP_SECONDS then
		local eased = stepped(1 - (1 - age / Look.POP_SECONDS) ^ 2)
		return Look.POP_SCALE + (1 - Look.POP_SCALE) * eased, WHITE_HOT:Lerp(palette.Pale, eased), 0
	end

	local color = palette.Hue
	if age < Tune.SETTLE_SECONDS then
		color =
			palette.Pale:Lerp(palette.Hue, stepped((age - Look.POP_SECONDS) / (Tune.SETTLE_SECONDS - Look.POP_SECONDS)))
	end
	local breath = stepped(0.5 + 0.5 * math.cos(age * Tune.BREATH_HZ * TAU))
	local lit = glowing(color, Tune.GLOW * (1 + Tune.BREATH * breath))
	if left >= Tune.WARN then return 1, lit, 0 end

	-- Faster toward its end: the blink's phase is the integral of its rate.
	local through = 1 - left / Tune.WARN
	local cycles = Tune.WARN * (Tune.BLINK_HZ * through + (Tune.BLINK_HZ_LAST - Tune.BLINK_HZ) * through * through / 2)
	if cycles % 1 < 0.5 then return 1, lit, 0 end

	return 1, glowing(lit, Tune.BLINK_LOW), Tune.BLINK_CLEAR
end

-- How far up `slot`'s wall stands (0 under the floor, 1 up), `age` seconds after its circle landed and `left` before
-- it falls: up out of the floor as the circle lands, back into it as it falls.
local function wallRise(age: number, left: number): number
	if age < 0 then return 0 end
	if left <= 0 then
		local t = stepped(math.clamp(-left / Tune.FALL_SECONDS, 0, 1))
		return 1 - t * t
	end

	local t = math.min(age / Tune.WALL_RISE_SECONDS, 1)
	return math.round((1 - (1 - t) * (1 - t)) * Tune.WALL_RISE_STEPS) / Tune.WALL_RISE_STEPS
end

-- `slot`'s wall in its circle's `tinted`. A sequence holds no colour past 1 (the wall's glow is its Brightness), so a
-- bright ward's breath often leaves it as it was: written only when it moves.
local function tintWall(slot: TSlot, tinted: Color3)
	local color = Color3.new(math.min(tinted.R, 1), math.min(tinted.G, 1), math.min(tinted.B, 1))
	if color == slot.WallColor then return end
	slot.WallColor = color
	local sequence = ColorSequence.new(color)
	for _, beam in slot.Beams do
		beam.Color = sequence
	end
end

-- `slot`'s wall at `rise` and `scale` (its circle's), placed and its corners moved only when they change.
local function stepWall(slot: TSlot, wall: Part, rise: number, scale: number)
	if rise ~= slot.WallRise then
		slot.WallRise = rise
		-- At 0 it is its whole height and a little more down: its top under the floor, which hides it.
		local height = WALL.Height
		local up = Tune.LIFT + height / 2 - WALL.Gutter - WALL.Sink
		wall.CFrame = CFrame.new(slot.At + UP * (up - (1 - rise) * (height + 0.4)))
	end
	if rise <= 0 or scale == slot.WallScale then return end
	slot.WallScale = scale
	placeCorners(slot, scale)
end

-- `slot` at `clock`: its circle placed and sized when its size moves a step, coloured and faded when they move a step,
-- its light dying, pixels owed rising off its rim, its landing and fall thrown once. Freed once fallen and faded.
local function stepSlot(slot: TSlot, clock: number, dt: number)
	local picture = slot.Picture
	local age = clock - slot.LandsAt
	local left = slot.EndsAt - clock

	if slot.LightOn then
		local t = (clock - slot.RaisedAt) / Tune.LIGHT_SECONDS
		if t >= 1 then
			slot.LightOn = false
			slot.Light.Enabled = false
		else
			slot.Light.Brightness = Tune.LIGHT * (1 - t) * (1 - t)
			slot.Light.Range = Tune.LIGHT_RANGE * (1 + Tune.LIGHT_SPREAD * t)
		end
	end

	if age >= 0 and not slot.IsLanded then
		slot.IsLanded = true
		emitAll(slot, Tune.LAND, slot.At, true)
	end
	if left <= 0 and not slot.IsFallen then
		slot.IsFallen = true
		emitAll(slot, Tune.FALL, slot.At, true)
	end
	if slot.IsLanded and not slot.IsFallen then
		local rate = math.min(Tune.RISE_BASE + Tune.RISE_PER_STUD * picture.Radius, Tune.RISE_MOST)
		local due = slot.RiseOwed + rate * dt
		local count = math.floor(due)
		slot.RiseOwed = due - count
		if count > 0 then fxBudget.Emit(slot.Layers.Rise, count, slot.At) end
	end

	local wall = slot.Wall
	local scale, tinted, transparency = circleNow(slot, age, left)
	scale = math.round(scale * 100) / 100
	if scale ~= slot.Scale then
		slot.Scale = scale
		local width = picture.Width * scale
		slot.Floor.Size = Vector3.new(width, Look.THICKNESS, width)
		slot.Texture.StudsPerTileU = width
		slot.Texture.StudsPerTileV = width
	end
	if tinted ~= slot.Color then
		slot.Color = tinted
		slot.Texture.Color3 = tinted
		if wall then tintWall(slot, tinted) end
	end
	if transparency ~= slot.Transparency then
		slot.Transparency = transparency
		slot.Texture.Transparency = transparency
		if wall then
			local sequence = NumberSequence.new(transparency)
			for _, beam in slot.Beams do
				beam.Transparency = sequence
			end
		end
	end
	if wall then stepWall(slot, wall, wallRise(age, left), scale) end
	if left > -Tune.FALL_SECONDS then return end

	slot.IsShown = false
	slot.Floor.CFrame = PARKED
	if wall then wall.CFrame = PARKED end
	slot.Texture.Transparency = 1
	slot.Transparency = 1
end

-- Once a frame: the match's clock, and every ward shown.
function chestWard.StepFrame()
	local last = particles.Clock
	local clock = scaledEmitters.Tick(particles)
	local dt = clock - last
	for _, slot in slots do
		if slot.IsShown then stepSlot(slot, clock, dt) end
	end

	for index = #punches, 1, -1 do
		local punch = punches[index]
		if clock < punch.LandsAt then continue end
		table.remove(punches, index)
		local slot = punch.Slot
		if not slot.IsShown or slot.IsFallen then continue end
		local point = slot.At + punch.Way * slot.Picture.Radius + UP * (Tune.LIFT * 2)
		-- Upright, its front out at the puncher: the flash lies flat, the streaks jump up, the chips glance out.
		slot.Strike.WorldCFrame = CFrame.lookAt(point, point + punch.Way)
		emitAll(slot, Tune.STRIKE, point, false)
		if not slot.Wall then continue end
		local onWall = point + UP * ((WALL.Height - 2 * WALL.Gutter - WALL.Sink) / 2)
		slot.WallStrike.WorldCFrame = CFrame.lookAt(onWall, onWall + punch.Way)
		emitAll(slot, Tune.WALL_STRIKE, onWall, false)
	end
end

return chestWard
