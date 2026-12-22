-- The scan's ray from the sky (PlanTutorial.md section 3, the scan; the user's, 2026-12-20: "a ray from the sky should go
-- to the floor and then from that the scan shockwaves to all the places"), seen in play from the player's own view, in
-- the Orbital Cannon's way (orbitalFx: a mark, then a square beam landing at its widest), smaller and in the crystals'
-- violet. A thin line drops out of the sky onto a glow on the floor, squares closing onto it and pixels drawn in and
-- climbing the line faster as the moment nears; a breath held; then the beam slams down white-hot and fat, settles,
-- burns a moment over a fountain of pixels and thins to a line. Square rings and studded voxels (VFX.md 30, 66, 105),
-- its deep tone in the dark pixels it throws (VFX.md 68; a dark box round a column hid its white core), its light a
-- soft glow under 0.35 but for the flash (VFX.md 86). Timed on the game clock, as the server's throw is
-- (TutorialCore.SCAN_LANDS). A rare moment: its columns' Size is written as they move, rounded so a still one writes
-- nothing.
-- A plain module: TutorialController makes one, steps it and lets it go; the wave out of it is Scan's and Field's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local meteorFx = require(script.Parent.Parent.Parent.Utils.meteorFx)
local fxBudget = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Ray = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
})

local Crystal = meteorFx.CRYSTAL
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local HIDDEN = CFrame.new(0, -1000, 0)

local Tune = table.freeze({
	-- Its beats, in seconds before (negative) and after it lands: the build-up from BUILD before, its line falling
	-- out of the sky over GUIDE_DROP; the breath held over the HUSH before the beam's front leaves the sky, DROP before
	-- it lands; landed, it is SLAM_WIDTH too fat and settles over SLAM, burns for BURN, thins over END, and its last
	-- pixels are let go LINGER after.
	BUILD = 1.7,
	GUIDE_DROP = 0.35,
	HUSH = 0.14,
	DROP = 0.09,
	SLAM = 0.2,
	SLAM_WIDTH = 2.4,
	BURN = 0.8,
	END = 0.45,
	END_WIDTH = 0.04,
	LINGER = 1.4,
	-- How tall it stands (seen from anywhere on the map: least draw distance is 500) and how far under the floor it
	-- starts so no gap shows on a slope.
	HEIGHT = 600,
	SINK = 1,
	-- The line to the sky as it falls and as the beam is about to land (studs across), and how clear.
	GUIDE_FROM = 0.22,
	GUIDE_TO = 0.95,
	GUIDE_CLEAR = 0.45,
	-- The beam (studs across): its white core and the see-through violet round it, the core showing through.
	-- Burning, its width shivers by FLICKER at two rates that never line up.
	CORE = 2.2,
	SHELL = 4.2,
	SHELL_CLEAR = 0.45,
	FLICKER = 0.08,
	FLICKER_RATE = 47,
	FLICKER_RATE_SLOW = 31,
	-- Widths are written in steps this small; a column's foot and top in steps of TOP_STEP.
	WIDTH_STEP = 0.04,
	TOP_STEP = 4,
	-- The glow on the floor: thrown every POOL_EVERY, POOL_FROM to POOL_TO studs across over the build-up.
	POOL_EVERY = 0.08,
	POOL_FROM = 3,
	POOL_TO = 13,
	-- A square closing onto the spot every RETICLE_FROM seconds at the start, RETICLE_TO by the end.
	RETICLE_FROM = 0.32,
	RETICLE_TO = 0.11,
	-- Pixels a second climbing the line (and the beam, burning) and drawn in off the floor round it, from the start
	-- of the build-up to its end; GATHER_RADIUS out.
	CLIMB = Vector2.new(12, 46),
	CLIMB_BURN = 70,
	GATHER = Vector2.new(8, 40),
	GATHER_RADIUS = 11,
	-- What the landing throws (the crystal's burst, meteorFx.Burst, out to BURST_RADIUS, is thrown with it).
	LAND = table.freeze({ Flash = 1, Wash = 1, Ring = 1, Pillar = 34, Shade = 12 }),
	-- A second ring a beat after the first (VFX.md 68: staged beats).
	RING_AGAIN = 0.09,
	BURST_RADIUS = 16,
	-- Glints let go as it goes out.
	OUT_SPARKLE = 14,
	-- Its light: rising to BUILD_LIGHT over the build-up (Range from BUILD_RANGE to RANGE), the flash at FLASH falling
	-- to BURN_LIGHT over FLASH_FALL, out over END.
	BUILD_LIGHT = 0.3,
	BUILD_RANGE = 14,
	RANGE = 40,
	FLASH = 0.8,
	FLASH_FALL = 0.25,
	BURN_LIGHT = 0.33,
	HUSH_LIGHT = 0.08,
	-- The floor under it is looked for from this far over the spot to this far under.
	FLOOR_LOOK_UP = 6,
	FLOOR_SEARCH = 40,
})

-- A column (a Part standing from the floor to the sky) and the width, foot and top last written.
type TColumn = { Part: Part, Width: number, From: number, To: number }

export type TRay = {
	Ground: Vector3,
	-- The game clock it lands at.
	LandsAt: number,
	Folder: Folder,
	Guide: TColumn,
	Core: TColumn,
	Shell: TColumn,
	Anchor: Attachment,
	Carrier: Part,
	Emitters: { [string]: ParticleEmitter },
	Particles: scaledEmitters.TSet,
	Light: PointLight,
	LastLight: number,
	-- What each steady stream is owed, carried between frames, and when the floor's glow and the closing squares were
	-- last thrown.
	Owed: { [string]: number },
	PoolAt: number,
	ReticleAt: number,
	HasLanded: boolean,
	HasRungAgain: boolean,
	HasGone: boolean,
}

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

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function newColumn(name: string, color: Color3, material: Enum.Material, clear: number, folder: Folder): TColumn
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Transparency = clear
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = folder
	return { Part = part, Width = -1, From = -1, To = -1 }
end

-- `column` stands `width` across on `ground` from `from` to `to` studs over it (nothing with no width or no height),
-- written only where a step changed.
local function place(column: TColumn, ground: Vector3, width: number, from: number, to: number)
	width = math.round(width / Tune.WIDTH_STEP) * Tune.WIDTH_STEP
	from = math.round(from / Tune.TOP_STEP) * Tune.TOP_STEP
	to = math.round(to / Tune.TOP_STEP) * Tune.TOP_STEP
	if width == column.Width and from == column.From and to == column.To then return end
	column.Width, column.From, column.To = width, from, to
	local part = column.Part
	if width <= 0 or to <= from then
		part.CFrame = HIDDEN
		return
	end
	local foot = if from <= 0 then -Tune.SINK else from
	local height = to - foot
	part.Size = Vector3.new(width, height, width)
	part.CFrame = CFrame.new(ground.X, ground.Y + foot + height / 2, ground.Z)
end

local function newEmitter(name: string, texture: string, parent: Instance, set: scaledEmitters.TSet): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	scaledEmitters.Add(set, emitter)
	emitter.Parent = parent
	return emitter
end

-- A sprite lying flat on the floor, not moving.
local function flat(emitter: ParticleEmitter)
	emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.zero
	emitter.Speed = NumberRange.new(0.01)
end

local function buildEmitters(anchor: Attachment, carrier: Part, set: scaledEmitters.TSet): { [string]: ParticleEmitter }
	local made: { [string]: ParticleEmitter } = {}

	-- The glow on the spot, thrown again and again bigger: a pool of light that grows as it nears.
	local pool = newEmitter("Pool", Sprites.SOFT, anchor, set)
	flat(pool)
	pool.Lifetime = NumberRange.new(0.24)
	pool.Transparency = numbers({ 0, 0.55, 0.5, 0.7, 1, 1 })
	pool.Color = colors(Crystal.Pale, Crystal.Hue)
	pool.LightEmission = 1
	pool.Brightness = 1.4
	made.Pool = pool

	-- A square closing onto the spot: the aim, found.
	local reticle = newEmitter("Reticle", Sprites.FATFRAME, anchor, set)
	flat(reticle)
	reticle.Lifetime = NumberRange.new(0.3)
	reticle.Size = numbers({ 0, 13, 0.75, 2.6, 1, 1.6 })
	reticle.Transparency = numbers({ 0, 1, 0.2, 0.2, 0.8, 0.05, 1, 1 })
	reticle.Color = colors(Crystal.Hue, Crystal.Pale, WHITE)
	reticle.LightEmission = 0.6
	reticle.Brightness = 1.5
	made.Reticle = reticle

	-- Pixels climbing the line to the sky.
	local climb = newEmitter("Climb", Sprites.BLOCK, anchor, set)
	climb.EmissionDirection = Enum.NormalId.Top
	climb.SpreadAngle = Vector2.new(5, 5)
	climb.Speed = NumberRange.new(26, 64)
	climb.Lifetime = NumberRange.new(0.6, 1)
	climb.Size = numbers({ 0, 0.3, 0.2, 0.75, 0.7, 0.55, 1, 0 })
	climb.Color = colors(WHITE, Crystal.Pale, Crystal.Hue, Crystal.Pink)
	climb.LightEmission = 0.5
	climb.Brightness = 1.5
	voxels.Dress(climb)
	made.Climb = climb

	-- Pixels drawn in off the floor round the spot (born on a ring, flying to its middle).
	local gather = newEmitter("Gather", Sprites.BLOCK, carrier, set)
	gather.Shape = Enum.ParticleEmitterShape.Cylinder
	gather.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gather.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gather.ShapePartial = 1
	gather.Speed = NumberRange.new(17, 21)
	gather.Lifetime = NumberRange.new(0.5, 0.58)
	gather.Size = numbers({ 0, 0, 0.2, 0.7, 0.8, 0.6, 1, 0.15 })
	gather.Transparency = numbers({ 0, 0.6, 0.3, 0, 1, 0 })
	gather.Color = colors(Crystal.Deep, Crystal.Hue, Crystal.Pale)
	gather.LightEmission = 0.5
	gather.Brightness = 1.4
	voxels.Dress(gather)
	made.Gather = gather

	-- The landing's white-hot heart, biggest on its first frame (stays a flat square: a flash's heart).
	local flash = newEmitter("Flash", Sprites.BLOCK, anchor, set)
	flash.Speed = NumberRange.new(0)
	flash.Lifetime = NumberRange.new(0.09)
	flash.Size = numbers({ 0, 10, 1, 0.5 })
	flash.Color = colors(WHITE, Crystal.Pale)
	flash.LightEmission = 1
	flash.Brightness = 2
	flash.ZOffset = 1
	made.Flash = flash

	-- The pool of light it leaves on the floor.
	local wash = newEmitter("Wash", Sprites.SOFT, anchor, set)
	flat(wash)
	wash.Lifetime = NumberRange.new(0.42)
	wash.Size = numbers({ 0, 16, 1, 28 })
	wash.Transparency = numbers({ 0, 0.25, 1, 1 })
	wash.Color = colors(WHITE, Crystal.Pale, Crystal.Hue)
	wash.LightEmission = 1
	wash.Brightness = 1.4
	made.Wash = wash

	-- Its square ring thrown out flat along the floor, in the crystal's ramp ending deep (VFX.md 66, 68).
	local ring = newEmitter("Ring", Sprites.FATFRAME, anchor, set)
	flat(ring)
	ring.Lifetime = NumberRange.new(0.36, 0.42)
	ring.Size = numbers({ 0, 4, 0.3, 22, 1, 30 })
	ring.Transparency = numbers({ 0, 0.1, 0.55, 0.45, 1, 1 })
	ring.Color = colors(WHITE, Crystal.Hue, Crystal.Deep)
	ring.LightEmission = 0.6
	ring.Brightness = 1.6
	made.Ring = ring

	-- A pillar of pixels thrown up the beam as it lands.
	local pillar = newEmitter("Pillar", Sprites.BLOCK, anchor, set)
	pillar.EmissionDirection = Enum.NormalId.Top
	pillar.SpreadAngle = Vector2.new(9, 9)
	pillar.Speed = NumberRange.new(48, 110)
	pillar.Drag = 1.5
	pillar.Lifetime = NumberRange.new(0.55, 0.95)
	pillar.Size = numbers({ 0, 0.4, 0.15, 1.1, 0.6, 0.8, 1, 0 })
	pillar.Color = colors(WHITE, Crystal.Pale, Crystal.Hue)
	pillar.LightEmission = 0.5
	pillar.Brightness = 1.6
	voxels.Dress(pillar)
	made.Pillar = pillar

	-- Dark pixels of its deep tone thrown out low: the paint under the light (VFX.md 68).
	local shade = newEmitter("Shade", Sprites.BLOCK, anchor, set)
	shade.EmissionDirection = Enum.NormalId.Top
	shade.SpreadAngle = Vector2.new(70, 70)
	shade.Speed = NumberRange.new(22, 44)
	shade.Drag = 4
	shade.Acceleration = Vector3.new(0, -20, 0)
	shade.Lifetime = NumberRange.new(0.45, 0.7)
	shade.Size = numbers({ 0, 0.9, 0.7, 0.7, 1, 0 })
	shade.Color = colors(Crystal.Deep, Crystal.Cool)
	shade.LightEmission = 0
	shade.Brightness = 1
	voxels.Dress(shade)
	made.Shade = shade

	return made
end

-- How many of a stream thrown `rate` a second this frame owes, the remainder carried to the next.
local function owed(ray: TRay, name: string, rate: number, dt: number): number
	local total = (ray.Owed[name] or 0) + rate * dt
	local count = math.floor(total)
	ray.Owed[name] = total - count
	return count
end

local function emit(ray: TRay, name: string, count: number, at: Vector3)
	if count <= 0 then return end
	fxBudget.Emit(ray.Emitters[name], count, at)
end

local function light(ray: TRay, brightness: number, range: number)
	brightness = math.round(brightness * 100) / 100
	if brightness == ray.LastLight then return end
	ray.LastLight = brightness
	ray.Light.Brightness = brightness
	ray.Light.Range = range
	ray.Light.Enabled = brightness > 0
end

-- Its build-up's seconds before it lands (its sound starts with it).
Ray.BUILD = Tune.BUILD

-- A ray landing on the floor at `at` at the game clock `landsAt`, its build-up starting BUILD before.
function Ray.New(at: Vector3, landsAt: number): TRay
	local hit = sightCast(at + UP * Tune.FLOOR_LOOK_UP, -UP * Tune.FLOOR_SEARCH)
	local ground = if hit then hit.Position else at

	local folder = Instance.new("Folder")
	folder.Name = "TutorialScanRay"
	folder.Parent = Workspace
	local anchor = Instance.new("Attachment")
	anchor.Name = "TutorialScanRay"
	anchor.WorldPosition = ground + UP * 0.15
	anchor.Parent = Workspace.Terrain
	local carrier = Instance.new("Part")
	carrier.Name = "Gather"
	carrier.Anchored = true
	carrier.CanCollide, carrier.CanQuery, carrier.CanTouch = false, false, false
	carrier.CastShadow = false
	carrier.Transparency = 1
	carrier.Size = Vector3.new(Tune.GATHER_RADIUS * 2, 0.4, Tune.GATHER_RADIUS * 2)
	carrier.CFrame = CFrame.new(ground + UP * 0.6)
	carrier.Parent = folder
	local particles = scaledEmitters.New()
	local glow = Instance.new("PointLight")
	glow.Color = Crystal.Hue
	glow.Shadows = false
	glow.Brightness = 0
	glow.Range = Tune.BUILD_RANGE
	glow.Enabled = false
	glow.Parent = anchor

	return {
		Ground = ground,
		LandsAt = landsAt,
		Folder = folder,
		Guide = newColumn("Guide", Crystal.Hue, Enum.Material.Neon, Tune.GUIDE_CLEAR, folder),
		Core = newColumn("Core", WHITE, Enum.Material.Neon, 0, folder),
		Shell = newColumn("Shell", Crystal.Hue, Enum.Material.Neon, Tune.SHELL_CLEAR, folder),
		Anchor = anchor,
		Carrier = carrier,
		Emitters = buildEmitters(anchor, carrier, particles),
		Particles = particles,
		Light = glow,
		LastLight = -1,
		Owed = {},
		PoolAt = -math.huge,
		ReticleAt = -math.huge,
		HasLanded = false,
		HasRungAgain = false,
		HasGone = false,
	}
end

-- The build-up, `t` seconds to its landing (BUILD down to 0): the line falling and fattening, the glow, the squares
-- closing and the pixels, quicker as it nears, all of it holding its breath over the HUSH.
local function build(ray: TRay, t: number, now: number, dt: number)
	local ground = ray.Ground
	local share = math.clamp(1 - t / Tune.BUILD, 0, 1)
	local isHush = t <= Tune.DROP + Tune.HUSH
	local fall = ease((Tune.BUILD - t) / Tune.GUIDE_DROP)
	local width = Tune.GUIDE_FROM + (Tune.GUIDE_TO - Tune.GUIDE_FROM) * share * share
	if isHush then
		width *= 0.4
	end
	place(ray.Guide, ground, width, Tune.HEIGHT * (1 - fall), Tune.HEIGHT)

	-- The beam's front leaving the sky: down onto the floor over DROP.
	if t <= Tune.DROP then
		local front = Tune.HEIGHT * (t / Tune.DROP)
		place(ray.Core, ground, Tune.CORE, front, Tune.HEIGHT)
		place(ray.Shell, ground, Tune.SHELL, front, Tune.HEIGHT)
	end

	if isHush then
		light(ray, Tune.HUSH_LIGHT, Tune.BUILD_RANGE)
		return
	end
	light(ray, Tune.BUILD_LIGHT * share * share, Tune.BUILD_RANGE + (Tune.RANGE * 0.6 - Tune.BUILD_RANGE) * share)
	if fall < 1 then return end
	local at = ray.Anchor.WorldPosition
	if now - ray.PoolAt >= Tune.POOL_EVERY then
		ray.PoolAt = now
		local size = Tune.POOL_FROM + (Tune.POOL_TO - Tune.POOL_FROM) * share
		ray.Emitters.Pool.Size = NumberSequence.new(size)
		emit(ray, "Pool", 1, at)
	end
	if now - ray.ReticleAt >= Tune.RETICLE_FROM + (Tune.RETICLE_TO - Tune.RETICLE_FROM) * share then
		ray.ReticleAt = now
		emit(ray, "Reticle", 1, at)
	end
	emit(ray, "Climb", owed(ray, "Climb", Tune.CLIMB.X + (Tune.CLIMB.Y - Tune.CLIMB.X) * share, dt), at)
	emit(ray, "Gather", owed(ray, "Gather", Tune.GATHER.X + (Tune.GATHER.Y - Tune.GATHER.X) * share, dt), at)
end

-- The frame it lands: everything at its biggest and whitest.
local function slam(ray: TRay)
	local at = ray.Anchor.WorldPosition
	for name, count in Tune.LAND :: { [string]: number } do
		emit(ray, name, count, at)
	end
	meteorFx.Burst(ray.Ground, ray.Ground + UP * 2, Tune.BURST_RADIUS)
	place(ray.Guide, ray.Ground, 0, 0, 0)
end

-- Landed `t` seconds ago: settling from too fat, burning with a shiver over its fountain, then thinning to nothing.
local function burn(ray: TRay, t: number, dt: number)
	local ground = ray.Ground
	local width = 1 + (Tune.SLAM_WIDTH - 1) * (1 - ease(t / Tune.SLAM))
	width *= 1 + Tune.FLICKER * 0.5 * (math.sin(t * Tune.FLICKER_RATE) + math.sin(t * Tune.FLICKER_RATE_SLOW + 1.7))
	local over = t - Tune.BURN
	if over > 0 then
		-- Slowly, then all at once.
		local share = math.clamp(over / Tune.END, 0, 1)
		width *= 1 - (1 - Tune.END_WIDTH) * share * share
		if share >= 1 then width = 0 end
	end
	place(ray.Core, ground, Tune.CORE * width, 0, Tune.HEIGHT)
	place(ray.Shell, ground, Tune.SHELL * width, 0, Tune.HEIGHT)

	local flashShare = math.clamp(t / Tune.FLASH_FALL, 0, 1)
	local brightness = Tune.FLASH + (Tune.BURN_LIGHT - Tune.FLASH) * flashShare
	if over > 0 then brightness = Tune.BURN_LIGHT * (1 - math.clamp(over / Tune.END, 0, 1)) end
	light(ray, brightness, Tune.RANGE)

	if over < 0 then emit(ray, "Climb", owed(ray, "Climb", Tune.CLIMB_BURN, dt), ray.Anchor.WorldPosition) end
end

-- One frame at the game clock `now`, `dt` of it since the last, its particles at the match's `scale`: whether it is
-- still there (Destroy it once not), and whether it landed this frame.
function Ray.Step(ray: TRay, now: number, dt: number, scale: number): (boolean, boolean)
	scaledEmitters.Set(ray.Particles, scale)
	local t = now - ray.LandsAt
	if t < -Tune.BUILD then return true, false end
	if t < 0 then
		build(ray, -t, now, dt)
		return true, false
	end

	local isLanded = not ray.HasLanded
	if isLanded then
		ray.HasLanded = true
		slam(ray)
	end
	if not ray.HasRungAgain and t >= Tune.RING_AGAIN then
		ray.HasRungAgain = true
		emit(ray, "Ring", 1, ray.Anchor.WorldPosition)
	end
	burn(ray, t, dt)
	if not ray.HasGone and t >= Tune.BURN + Tune.END then
		ray.HasGone = true
		meteorFx.Sparkle(ray.Ground + UP * 3, Tune.OUT_SPARKLE)
	end

	return t < Tune.BURN + Tune.END + Tune.LINGER, isLanded
end

function Ray.Destroy(ray: TRay)
	for _, emitter in ray.Emitters do
		scaledEmitters.Remove(ray.Particles, emitter)
	end
	ray.Anchor:Destroy()
	ray.Folder:Destroy()
end

return Ray
