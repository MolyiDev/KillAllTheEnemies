-- What the Long Neck throws, breaks and leaves (its kind in CreaturesController times it): the light it gathers up its neck,
-- the ribbon its snout and its club drag, the lane its neck breaks open, its boulder from the bite to the landing, its
-- feet, its way in and out of the floor and its light going out. The dig's sand and the floor's own colour everywhere;
-- the only light is the T-Rex's green (dinoFx). Stepped by its kind on the enemies' clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local fossilRockShapes = require(script.Parent.fossilRockShapes)
local longNeckPaths = require(script.Parent.longNeckPaths)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local longNeckFx = {}

local C = dinoFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
-- White-hot, but green still: the family's own GREEN_HOT added over sand or sky is plain white.
local HOT = Color3.fromRGB(206, 255, 150)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local SOUNDS = "Enemies.LongNeck"

local Tune = table.freeze({
	-- Each layer is taken from these many copies in turn, so what is thrown at several places in one frame all draws.
	COPIES = 6,
	-- Solid pieces, for all of them together: slabs standing, rocks in the air or lying, strokes of cracks.
	MAX_SLABS = 120,
	MAX_ROCKS = 44,
	MAX_STROKES = 190,
	-- Stood and thrown only this near the camera's focus.
	SOLID_SEEN = 95,
	CHUNKS = table.freeze({ Vector3.new(0.8, 0.6, 0.8), Vector3.new(1, 0.8, 1.2), Vector3.new(1.4, 1, 1.4) }),
	-- Its cracks, its ribbons and the light it gathers, none of them fxBudget's.
	DRAWN_NEAR = 140,
	-- A crack lies this far off the floor, takes this long to shut, in this many steps.
	CRACK_LIFT = 0.05,
	CRACK_SHUTS = 0.6,
	CRACK_STEPS = 8,
	-- How dark the earth in a crack is, of the floor's own colour.
	CRACK_SHADE = 0.33,
	-- The lane, off its ground frame: from its forefeet to its snout, as wide as its warning.
	LANE_FROM = 4.4,
	LANE_TO = 14.6,
	LANE_JOINTS = 10,
	-- Run out along the whole of it in this long.
	LANE_RUNS = 0.034,
	MAX_LANES = 4,
	MAX_GATHERS = 4,
	MAX_RIBBONS = 3,
	-- The hole its boulder comes out of.
	HOLE_RADIUS = 2.5,
	HOLE_DEEP = 0.1,
	HOLE_LIFT = 0.03,
	HOLE_OPENS = 0.06,
	HOLE_SHUTS = 0.7,
	MAX_BOULDERS = 4,
	-- Its seams open by whole pixels of its paint, its light by steps.
	PIXELS = 8,
	GLOW_STEP = 0.25,
	-- How fast a rock let go falls at first (the clip's own), and how fast it tumbles.
	LEAVES_AT = -7,
	TUMBLE = 9.5,
	DROP_GRAVITY = 85,
	MAX_PLATES = 40,
})

type TStroke = {
	Beam: Beam,
	A0: Attachment,
	A1: Attachment,
	Width0: number,
	Width1: number,
	ShowAt: number,
	ShutAt: number,
	-- The step of its width it was last written at (-1 hidden).
	Written: number,
}
type TLane = { Hosts: { Part }, Emitters: { { [string]: ParticleEmitter } } }
type TGather = {
	Part: Part,
	Motes: ParticleEmitter,
	Streaks: ParticleEmitter,
	Glow: ParticleEmitter,
	IsUsed: boolean,
	Step: number,
}
type TRibbonLayer = {
	Joints: { Attachment },
	Beams: { Beam },
	Shown: { boolean },
	-- The joint drawn back to where the body is, off its own point (0 none).
	Cut: number,
}
type TRibbon = {
	Layers: { TRibbonLayer },
	IsUsed: boolean,
	Looks: { TRibbonLook },
	Points: { longNeckPaths.TPoint },
	Ways: { Vector3 },
	Frame: CFrame,
	Middle: Vector3,
	StartAt: number,
}
type TBoulder = {
	Heart: BasePart,
	Joints: { Motor6D },
	Lines: { Vector3 },
	Pixels: { number },
	Templates: { BasePart },
	Surfaces: { SurfaceAppearance },
	Trail: { ParticleEmitter },
	Ribbon: Trail,
	Glow: number,
	IsTrailing: boolean,
}
type TFlight = {
	Rock: TBoulder,
	From: Vector3,
	To: Vector3,
	Turn: CFrame,
	Axis: Vector3,
	LeftAt: number,
	Seconds: number,
	Arc: number,
	Radius: number,
	-- Dropped, not thrown: straight down, and no blow where it lands.
	IsDropped: boolean,
}
export type TNeckGather = TGather
export type TNeckRock = TBoulder
type THole = { Part: Part, At: Vector3, OpenAt: number, ShutAt: number, Written: number }

local slabs: brokenFloor.TPool? = nil
local rocks: thrownPieces.TPool? = nil
local plates: thrownPieces.TPool? = nil
local chunks: { BasePart } = {}
local strokes: { TStroke } = {}
local freeStrokes: { TStroke } = {}
local strokesMade = 0
local lanes: { TLane } = {}
local laneNext = 1
local gathers: { TGather } = {}
local ribbons: { TRibbon } = {}
local holes: { THole } = {}
local freeHoles: { Part } = {}
local boulders: { TBoulder } = {}
local bouldersOut = 0
local flights: { TFlight } = {}
local hasWarnedRock = false
local clock = 0
local random = Random.new()

-- ============================== Particles

local throw = dinoFx.NewThrower("LongNeckBursts", Tune.COPIES, function(layer)
	-- Sand and clods blown straight up out of a break.
	layer("Column", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(24, 24)
		it.Lifetime = NumberRange.new(0.6, 1.05)
		it.Speed = NumberRange.new(24, 58)
		it.Acceleration = Vector3.new(0, -74, 0)
		it.Size = numbers({ 0, 1.05, 0.7, 0.8, 1, 0.4 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- The dust that stands where it did.
	layer("Plume", SPRITES.PUFF, function(it)
		it.SpreadAngle = Vector2.new(38, 38)
		it.Lifetime = NumberRange.new(0.8, 1.4)
		it.Speed = NumberRange.new(10, 28)
		it.Drag = 4.5
		it.Acceleration = Vector3.new(0, -3, 0)
		it.Size = numbers({ 0, 2, 0.25, 4, 1, 5.6 })
		it.Transparency = numbers({ 0, 0.15, 0.5, 0.5, 1, 1 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- Sand pressed out flat from under a foot.
	layer("Press", SPRITES.PUFF, function(it)
		it.SpreadAngle = Vector2.new(82, 82)
		it.Lifetime = NumberRange.new(0.45, 0.8)
		it.Speed = NumberRange.new(9, 19)
		it.Drag = 6
		it.Size = numbers({ 0, 0.9, 0.3, 2, 1, 2.8 })
		it.Transparency = numbers({ 0, 0.05, 0.5, 0.4, 1, 1 })
		-- Deeper than the floor it lies on, or it is not seen on it.
		it.Color = ramp(C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- A wall of sand swept up after its club.
	layer("Wave", SPRITES.PUFF, function(it)
		it.SpreadAngle = Vector2.new(24, 24)
		it.Lifetime = NumberRange.new(0.5, 0.85)
		it.Speed = NumberRange.new(14, 34)
		it.Drag = 5.5
		it.Size = numbers({ 0, 1.6, 0.25, 3.4, 1, 4.4 })
		it.Transparency = numbers({ 0, 0, 0.35, 0.25, 0.7, 0.65, 1, 1 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- Grains hopping off whatever is struck, or pouring off what is lifted.
	layer("Grit", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(40, 40)
		it.Lifetime = NumberRange.new(0.4, 0.7)
		it.Speed = NumberRange.new(10, 22)
		it.Acceleration = Vector3.new(0, -64, 0)
		it.Size = numbers({ 0, 0.55, 1, 0.3 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	layer("Pour", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(180, 180)
		it.Lifetime = NumberRange.new(0.55, 0.9)
		it.Speed = NumberRange.new(1, 5)
		it.Acceleration = Vector3.new(0, -52, 0)
		it.Size = numbers({ 0, 0.7, 1, 0.35 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- A veil of dust falling off with them.
	layer("Veil", SPRITES.PUFF, function(it)
		it.SpreadAngle = Vector2.new(180, 180)
		it.Lifetime = NumberRange.new(0.5, 0.85)
		it.Speed = NumberRange.new(0.5, 2.5)
		it.Drag = 2
		it.Acceleration = Vector3.new(0, -14, 0)
		it.Size = numbers({ 0, 1, 0.4, 1.9, 1, 2.6 })
		it.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
		it.Color = ramp(C.SAND_PALE, C.SAND)
		it.LightEmission = 0
	end)
	-- Its light let out of a crack.
	layer("Seep", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(24, 24)
		it.Lifetime = NumberRange.new(0.45, 0.8)
		it.Speed = NumberRange.new(4, 11)
		it.Drag = 2
		it.Acceleration = Vector3.new(0, 5, 0)
		it.Size = numbers({ 0, 0.8, 0.3, 0.7, 1, 0 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		it.LightEmission = 0.2
		it.Brightness = 1.6
	end)
	-- A blow's first frame: its white-hot heart, its light, its bars, and the pixels that fly on out of them.
	layer("Heart", SPRITES.BLOCK, function(it)
		it.Lifetime = NumberRange.new(0.08, 0.11)
		it.Speed = NumberRange.new(0)
		it.Size = numbers({ 0, 3.8, 1, 0.5 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN)
		it.LightEmission = 0.8
		it.Brightness = 1.7
		it.ZOffset = 2.5
	end)
	layer("Flash", SPRITES.SOFT, function(it)
		it.Lifetime = NumberRange.new(0.26, 0.34)
		it.Speed = NumberRange.new(0)
		it.Size = numbers({ 0, 13, 0.3, 10, 1, 4 })
		it.Transparency = numbers({ 0, 0.4, 1, 1 })
		it.Color = ramp(C.GREEN, C.GREEN_DEEP)
		it.LightEmission = 0.8
		it.ZOffset = 1.5
	end)
	layer("Bars", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(82, 82)
		it.Orientation = Enum.ParticleOrientation.VelocityParallel
		it.Squash = numbers({ 0, -3, 1, -1.6 })
		it.Lifetime = NumberRange.new(0.12, 0.2)
		it.Speed = NumberRange.new(70, 125)
		it.Drag = 6
		it.Size = numbers({ 0, 1.35, 1, 0.5 })
		it.Color = ramp(HOT, C.GREEN, C.GREEN_DEEP)
		it.LightEmission = 0.7
		it.Brightness = 1.9
	end)
	layer("Pixels", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(76, 76)
		it.Lifetime = NumberRange.new(0.4, 0.75)
		it.Speed = NumberRange.new(20, 48)
		it.Drag = 4.5
		it.Acceleration = Vector3.new(0, -6, 0)
		it.Size = numbers({ 0, 0.8, 0.25, 1.45, 0.7, 1.15, 1, 0 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		it.LightEmission = 0.35
		it.Brightness = 1.4
	end)
	-- One bead of its light on its way up its neck.
	layer("Bead", SPRITES.SOFT, function(it)
		it.Lifetime = NumberRange.new(0.12, 0.15)
		it.Speed = NumberRange.new(0)
		it.Size = numbers({ 0, 2.4, 1, 1.4 })
		it.Transparency = numbers({ 0, 0.45, 1, 1 })
		it.Color = ramp(C.GREEN, C.GREEN_DEEP)
		it.LightEmission = 0.6
		it.ZOffset = 2
	end)
	-- Pixels it leaves on the way, and what leaves it for good as it dies.
	layer("Motes", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(180, 180)
		it.Lifetime = NumberRange.new(0.35, 0.6)
		it.Speed = NumberRange.new(3, 9)
		it.Drag = 3
		it.Acceleration = Vector3.new(0, 7, 0)
		it.Size = numbers({ 0, 0.4, 0.3, 0.75, 1, 0 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		it.LightEmission = 0.5
		it.Brightness = 1.5
		it.ZOffset = 1
	end)
	layer("Soul", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(35, 35)
		it.Lifetime = NumberRange.new(1, 1.7)
		it.Speed = NumberRange.new(4, 9)
		it.Drag = 1.6
		it.Acceleration = Vector3.new(0, 7, 0)
		it.Size = numbers({ 0, 0.55, 0.2, 0.95, 0.7, 0.6, 1, 0 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		it.LightEmission = 0.45
		it.Brightness = 1.4
		it.ZOffset = 1.2
	end)
end)

-- ============================== Solid pieces

local function slabPool(): brokenFloor.TPool
	local pool = slabs or brokenFloor.NewPool("LongNeckSlabs", Tune.MAX_SLABS)
	slabs = pool
	return pool
end

-- A slab of the floor pushed up at `at`, its studs turned the way it `leans` (flat) and up; `size` 1 to 4.
local function slab(at: Vector3, leans: Vector3, size: number, color: Color3, delay: number, hold: number)
	local pool = slabPool()
	if #pool.Slabs >= pool.Limit or random:NextNumber() > dinoFx.SolidShare() then return end
	brokenFloor.Push(pool, creatureFx.Rubble()[size], color, at, at + leans * 2 + UP * 2.2, delay, hold)
end

local function rockPool(): thrownPieces.TPool
	local pool = rocks or thrownPieces.NewPool("LongNeckRocks", Tune.MAX_ROCKS)
	rocks = pool
	if #chunks == 0 then chunks = dinoFx.Chunks("NeckChunk", Tune.CHUNKS) end
	return pool
end

local function throwRocks(
	at: Vector3,
	color: Color3,
	count: number,
	reach: number,
	out: number,
	up: number,
	way: Vector3?
)
	local pool = rockPool()
	dinoFx.ThrowRocks(
		pool,
		chunks,
		at,
		color,
		{ Count = count, Reach = reach, Lift = 1.2, Out = out, Up = up, Way = way }
	)
end

-- ============================== Cracks

-- Flat on the floor at `at`, on toward `way`: a Beam's width runs along its attachments' Y.
local function flatAt(at: Vector3, way: Vector3): CFrame
	return CFrame.fromMatrix(at + UP * Tune.CRACK_LIFT, way, way:Cross(UP).Unit)
end

-- Whether a crack, a ribbon or a gathering at `at` is near enough to be drawn.
local function isDrawn(at: Vector3): boolean
	return creatureFx.IsNear(at, Tune.DRAWN_NEAR)
end

local function takeStroke(): TStroke?
	local free = table.remove(freeStrokes)
	if free then return free end
	if strokesMade >= Tune.MAX_STROKES then return nil end
	strokesMade += 1
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "LongNeckCrack", "LongNeckCrack"
	a0.Parent, a1.Parent = Workspace.Terrain, Workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Name = "LongNeckCrack"
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = false
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = 0
	beam.Transparency = NumberSequence.new(0)
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return { Beam = beam, A0 = a0, A1 = a1, Width0 = 0, Width1 = 0, ShowAt = 0, ShutAt = 0, Written = -1 }
end

-- A crack along `points`, `widths` wide at each, in `color`: point i's piece shows at `showAt[i]`, all shut from `shutAt`.
-- Its pieces meet on one line at every joint, so it is never broken.
local function crackLine(
	points: { Vector3 },
	widths: { number },
	color: ColorSequence,
	showAt: { number },
	shutAt: number
)
	local count = #points
	for i = 1, count - 1 do
		local stroke = takeStroke()
		if not stroke then return end
		local before = points[math.max(i - 1, 1)]
		local from, to = points[i], points[i + 1]
		local after = points[math.min(i + 2, count)]
		stroke.A0.WorldCFrame = flatAt(from, ((to - before) * FLAT).Unit)
		stroke.A1.WorldCFrame = flatAt(to, ((after - from) * FLAT).Unit)
		stroke.Width0, stroke.Width1 = widths[i], widths[i + 1]
		stroke.ShowAt, stroke.ShutAt = showAt[i], shutAt
		stroke.Written = -1
		stroke.Beam.Color = color
		table.insert(strokes, stroke)
	end
end

local function crackColor(floor: Color3): ColorSequence
	return ColorSequence.new(Color3.new(0, 0, 0):Lerp(floor, Tune.CRACK_SHADE))
end

-- One jagged arm of a crack out of `from` along `way` (flat unit), down to nothing at its end.
local function crackArm(
	from: Vector3,
	way: Vector3,
	length: number,
	width: number,
	joints: number,
	color: ColorSequence,
	showAt: number,
	shutAt: number
)
	local side = Vector3.new(-way.Z, 0, way.X)
	local points, widths, shows = table.create(joints + 1), table.create(joints + 1), table.create(joints + 1)
	local lean = if random:NextNumber() < 0.5 then 1 else -1
	for i = 0, joints do
		local u = i / joints
		local jag = if i == 0 then 0 else lean * random:NextNumber(0.08, 0.2) * length
		lean = -lean
		points[i + 1] = from + way * (length * u) + side * jag
		widths[i + 1] = if i == joints then 0 else width * (1 - u * 0.75) * random:NextNumber(0.75, 1.2)
		shows[i + 1] = showAt + u * 0.03
	end
	crackLine(points, widths, color, shows, shutAt)
end

-- A star of `count` arms round `at` (on the floor), but toward `closed` (flat unit) when given.
local function crackStar(
	at: Vector3,
	count: number,
	length: number,
	width: number,
	color: ColorSequence,
	showAt: number,
	shutAt: number,
	closed: Vector3?
)
	if not isDrawn(at) then return end
	local offset = random:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local angle = offset + (i + random:NextNumber(-0.22, 0.22)) / count * 2 * math.pi
		local way = Vector3.new(math.sin(angle), 0, math.cos(angle))
		if closed and way:Dot(closed) > 0.75 then continue end
		crackArm(at, way, length * random:NextNumber(0.65, 1.15), width, 3, color, showAt, shutAt)
	end
end

-- That star with a slab of the floor heaved up between each two of its arms, `reach` out, so its cracks show.
local function brokenStar(
	at: Vector3,
	floor: Color3,
	count: number,
	length: number,
	width: number,
	hold: number,
	reach: number,
	size: number,
	closed: Vector3?
)
	if not isDrawn(at) then return end
	local offset = random:NextNumber(0, math.pi * 2)
	local color = crackColor(floor)
	local isSeen = creatureFx.IsNear(at, Tune.SOLID_SEEN)
	for i = 1, count do
		local angle = offset + (i + random:NextNumber(-0.12, 0.12)) / count * 2 * math.pi
		local way = Vector3.new(math.sin(angle), 0, math.cos(angle))
		if not closed or way:Dot(closed) < 0.8 then
			crackArm(at, way, length * random:NextNumber(0.8, 1.15), width, 3, color, clock, clock + hold + 0.4)
		end
		if not isSeen then continue end
		local between = angle + math.pi / count
		local out = Vector3.new(math.sin(between), 0, math.cos(between))
		if closed and out:Dot(closed) > 0.6 then continue end
		local big = math.clamp(size - (if i % 2 == 0 then 1 else 0), 1, 4)
		slab(at + out * reach * random:NextNumber(0.9, 1.15), out, big, floor, 0.02, hold + random:NextNumber(0, 0.3))
		-- A smaller one leaning on every other, so a crack or two runs on past them.
		if i % 2 == 0 then continue end
		slab(at + out * (reach + 0.7 + big * 0.5), out, math.max(big - 1, 1), floor, 0.05, hold * 0.85)
	end
end

local function stepStrokes()
	for index = #strokes, 1, -1 do
		local stroke = strokes[index]
		if clock < stroke.ShowAt then continue end
		local shut = math.clamp((clock - stroke.ShutAt) / Tune.CRACK_SHUTS, 0, 1)
		local step = math.round((1 - shut) * Tune.CRACK_STEPS)
		if step == stroke.Written then continue end
		local beam = stroke.Beam
		if stroke.Written < 0 then beam.Enabled = true end
		stroke.Written = step
		beam.Width0 = stroke.Width0 * step / Tune.CRACK_STEPS
		beam.Width1 = stroke.Width1 * step / Tune.CRACK_STEPS
		if step > 0 then continue end
		beam.Enabled = false
		table.insert(freeStrokes, stroke)
		strokes[index] = strokes[#strokes]
		strokes[#strokes] = nil
	end
end

-- ============================== The light it gathers

local function newGather(): TGather
	local part = dinoFx.HiddenPart("LongNeckGather", Vector3.one * 8)
	part.Shape = Enum.PartType.Ball
	local middle = Instance.new("Attachment")
	middle.Parent = part
	-- Born on the ball's skin, flying into its middle: a life of its radius over their speed.
	local function inward(name: string): ParticleEmitter
		local it = creatureFx.NewEmitter(name, SPRITES.BLOCK, part)
		it.Shape = Enum.ParticleEmitterShape.Sphere
		it.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		it.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		it.SpreadAngle = Vector2.zero
		it.LockedToPart = true
		it.LightEmission = 0.6
		it.Brightness = 1.6
		it.ZOffset = 1.5
		return it
	end
	local motes = inward("Motes")
	motes.Lifetime = NumberRange.new(0.3, 0.36)
	motes.Speed = NumberRange.new(10, 11.5)
	motes.Size = numbers({ 0, 0, 0.25, 0.7, 1, 0.35 })
	motes.Color = ramp(C.GREEN_DEEP, C.GREEN, C.GREEN_HOT)
	local streaks = inward("Streaks")
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = NumberSequence.new(-2.8)
	streaks.Lifetime = NumberRange.new(0.18, 0.21)
	streaks.Speed = NumberRange.new(18, 20)
	streaks.Size = numbers({ 0, 0, 0.3, 0.42, 1, 0.2 })
	streaks.Color = ramp(C.GREEN, C.GREEN_HOT)
	streaks.LightEmission = 1
	local glow = creatureFx.NewEmitter("Glow", SPRITES.SOFT, middle)
	glow.Lifetime = NumberRange.new(0.1, 0.12)
	glow.Speed = NumberRange.new(0)
	glow.LockedToPart = true
	-- Half lit, and its own green from birth: lit whole over the sky it is white.
	glow.Color = ramp(C.GREEN, C.GREEN_DEEP)
	glow.Transparency = numbers({ 0, 0.75, 0.5, 0.6, 1, 0.9 })
	glow.LightEmission = 0.6
	glow.ZOffset = 2
	part.Parent = Workspace.Terrain
	return { Part = part, Motes = motes, Streaks = streaks, Glow = glow, IsUsed = false, Step = -1 }
end

-- Light drawn into a point of its body (`at` now) until LetGo, moved and filled by Gather; nil far off or with as many
-- as may be lit.
function longNeckFx.TakeGather(at: Vector3): TGather?
	if not isDrawn(at) then return nil end
	for index = 1, Tune.MAX_GATHERS do
		local gather = gathers[index]
		if not gather then
			gather = newGather()
			gathers[index] = gather
		end
		if gather.IsUsed then continue end
		gather.IsUsed = true
		gather.Step = -1
		return gather
	end
	return nil
end

-- Its middle at `at`, `fill` (0 to 1) of the way; written in steps, each a new sequence.
function longNeckFx.Gather(gather: TGather, at: Vector3, fill: number)
	gather.Part.Position = at
	local step = math.round(math.clamp(fill, 0, 1) * 8)
	if step == gather.Step then return end
	gather.Step = step
	local share = step / 8
	local scale = fxBudget.Scale()
	gather.Motes.Rate = (12 + 46 * share) * scale
	gather.Streaks.Rate = 34 * share * share * scale
	gather.Glow.Rate = 16
	gather.Glow.Size = NumberSequence.new(1.2 + 5 * share * share)
	gather.Motes.Enabled = true
	gather.Streaks.Enabled = step > 2
	gather.Glow.Enabled = true
end

function longNeckFx.LetGo(gather: TGather)
	gather.IsUsed = false
	gather.Motes.Enabled = false
	gather.Streaks.Enabled = false
	gather.Glow.Enabled = false
end

-- A bead of light on its way up its neck, at `at`; `fill` how far its wind-up is.
function longNeckFx.Bead(at: Vector3, fill: number)
	throw(at, nil, { { "Bead", 1 }, { "Motes", if fill > 0.5 then 2 else 1 } })
end

-- ============================== The ribbon its snout and its club drag

-- A hot edge, its light behind it, a deep one that dies last, each inset toward the middle it swings about.
type TRibbonLook = {
	Width: number,
	Inset: number,
	Life: number,
	Clear: number,
	Light: number,
	From: Color3,
	To: Color3,
}
local function ribbonLook(scale: number, life: number): { TRibbonLook }
	return table.freeze({
		table.freeze({
			Width = 2 * scale,
			Inset = 1.4 * scale,
			Life = life,
			Clear = 0.15,
			Light = 0.1,
			From = C.GREEN_DEEP,
			To = C.GREEN_DEEP,
		}),
		table.freeze({
			Width = 1.9 * scale,
			Inset = 0.6 * scale,
			Life = life * 0.85,
			Clear = 0.1,
			Light = 0.35,
			From = C.GREEN,
			To = C.GREEN_DEEP,
		}),
		table.freeze({
			Width = 0.65 * scale,
			Inset = -0.1 * scale,
			Life = life * 0.65,
			Clear = 0,
			Light = 0.5,
			From = HOT,
			To = C.GREEN,
		}),
	})
end
local FALL_LOOK = ribbonLook(1, 0.2)
local SWING_LOOK = ribbonLook(1.35, 0.3)
-- The ribbon starts from nothing over this long.
local RIBBON_GROWS = 0.09
-- And is whole this far behind what drags it.
local RIBBON_POINT = 0.035

local function newRibbon(most: number): TRibbon
	local made: { TRibbonLayer } = {}
	for order, look in FALL_LOOK do
		local joints, beams, shown = table.create(most), table.create(most - 1), table.create(most - 1, false)
		for i = 1, most do
			local joint = Instance.new("Attachment")
			joint.Name = "LongNeckRibbon"
			joint.Parent = Workspace.Terrain
			joints[i] = joint
		end
		for i = 1, most - 1 do
			local beam = Instance.new("Beam")
			beam.Name = "LongNeckRibbon"
			beam.Attachment0, beam.Attachment1 = joints[i], joints[i + 1]
			beam.FaceCamera = true
			beam.Segments = 5
			beam.LightInfluence = 0
			beam.LightEmission = look.Light
			beam.Brightness = 1.4
			-- Behind the skull or the club it comes off, each layer over the one before.
			beam.ZOffset = order * 0.3 - 2
			beam.Enabled = false
			beam.Parent = Workspace.Terrain
			beams[i] = beam
		end
		made[order] = { Joints = joints, Beams = beams, Shown = shown, Cut = 0 }
	end
	return {
		Layers = made,
		IsUsed = false,
		Looks = FALL_LOOK,
		Points = {},
		Ways = {},
		Frame = CFrame.identity,
		Middle = Vector3.zero,
		StartAt = 0,
	}
end

-- A joint of `ribbon` at `at`, going `way`, `inset` toward the middle it swings about.
local function ribbonJoint(ribbon: TRibbon, at: Vector3, way: Vector3, inset: number): CFrame
	local spot = at + (ribbon.Middle - at).Unit * inset
	return ribbon.Frame * CFrame.lookAlong(spot, way.Unit, UP) * CFrame.Angles(0, math.pi / 2, 0)
end

local function ribbonOf(
	looks: { TRibbonLook },
	points: { longNeckPaths.TPoint },
	frame: CFrame,
	middle: Vector3,
	age: number
)
	if not isDrawn(frame.Position) then return end
	local found: TRibbon? = nil
	for index = 1, Tune.MAX_RIBBONS do
		local ribbon = ribbons[index]
		if not ribbon then
			ribbon = newRibbon(#longNeckPaths.CLUB)
			ribbons[index] = ribbon
		end
		if not ribbon.IsUsed then
			found = ribbon
			break
		end
	end
	if not found then return end
	found.IsUsed = true
	found.Looks = looks
	found.Points = points
	found.Frame = frame
	found.Middle = middle
	found.StartAt = clock - age
	-- How it goes at each point (studs a second of the clip): off the points either side of it.
	table.clear(found.Ways)
	for i in points do
		local before, after = points[math.max(i - 1, 1)], points[math.min(i + 1, #points)]
		found.Ways[i] = (after.At - before.At) / (after.T - before.T)
	end
	for order, look in looks do
		local shown = found.Layers[order]
		shown.Cut = 0
		for i, point in points do
			shown.Joints[i].WorldCFrame = ribbonJoint(found, point.At, found.Ways[i], look.Inset)
		end
	end
end

-- Where `ribbon` is `share` (0 to 1) of the way from its point `i` to the next, and how fast it goes there.
local function cutAt(ribbon: TRibbon, i: number, share: number): (Vector3, Vector3)
	local from, to = ribbon.Points[i], ribbon.Points[i + 1]
	local seconds = to.T - from.T
	local a, b = from.At, to.At
	local va, vb = ribbon.Ways[i] * seconds, ribbon.Ways[i + 1] * seconds
	local s2, s3 = share * share, share * share * share
	local at = a * (2 * s3 - 3 * s2 + 1) + va * (s3 - 2 * s2 + share) + b * (3 * s2 - 2 * s3) + vb * (s3 - s2)
	local way = a * (6 * s2 - 6 * share)
		+ va * (3 * s2 - 4 * share + 1)
		+ b * (6 * share - 6 * s2)
		+ vb * (3 * s2 - 2 * share)
	return at, way / seconds
end

local function hideRibbon(ribbon: TRibbon)
	ribbon.IsUsed = false
	for _, shown in ribbon.Layers do
		for i, beam in shown.Beams do
			if shown.Shown[i] then beam.Enabled = false end
			shown.Shown[i] = false
		end
	end
end

-- `ribbon`'s pieces up to where the body is now, each by its own age: the last one drawn to that very point.
local function stepRibbon(ribbon: TRibbon)
	local points, ways = ribbon.Points, ribbon.Ways
	local t = clock - ribbon.StartAt
	local count = #points
	if t > points[count].T + ribbon.Looks[1].Life then
		hideRibbon(ribbon)
		return
	end

	local first = points[1].T
	-- Below High its light alone: the deep one behind it is a third of the writes.
	local isWhole = fxBudget.Share() >= 1
	for order, look in ribbon.Looks do
		if order == 1 and not isWhole then continue end

		local shown = ribbon.Layers[order]
		local life = look.Life
		-- The body is past the joint it was drawn back to: put on its own point, once.
		local settled = if shown.Cut > 0 and t >= points[shown.Cut].T then shown.Cut else 0
		if settled > 0 then
			shown.Cut = 0
			shown.Joints[settled].WorldCFrame = ribbonJoint(ribbon, points[settled].At, ways[settled], look.Inset)
		end
		for i = 1, count - 1 do
			local t0, t1 = points[i].T, points[i + 1].T
			local beam = shown.Beams[i]
			if t <= t0 or t - t1 >= life then
				if shown.Shown[i] then
					shown.Shown[i] = false
					beam.Enabled = false
				end
				continue
			end

			local front = math.min(t, t1)
			local isCut = front < t1
			if isCut or settled == i + 1 or not shown.Shown[i] then
				local wayEnd = ways[i + 1]
				if isCut then
					local at
					at, wayEnd = cutAt(ribbon, i, (front - t0) / (t1 - t0))
					shown.Joints[i + 1].WorldCFrame = ribbonJoint(ribbon, at, wayEnd, look.Inset)
					shown.Cut = i + 1
				end
				beam.CurveSize0 = ways[i].Magnitude * (front - t0) / 3
				beam.CurveSize1 = wayEnd.Magnitude * (front - t0) / 3
			end

			-- Each end by its own age, so the pieces share every joint's look.
			local u0 = math.clamp((t - t0) / life, 0, 1)
			local u1 = math.clamp((t - front) / life, 0, 1)
			-- From nothing where it starts, and to a point at what drags it.
			local grown0 = math.clamp((t0 - first) / RIBBON_GROWS, 0, 1) * math.clamp((t - t0) / RIBBON_POINT, 0.2, 1)
			local grown1 = math.clamp((front - first) / RIBBON_GROWS, 0, 1)
				* math.clamp((t - front) / RIBBON_POINT, 0.2, 1)
			beam.Width0 = look.Width * grown0 * (1 - u0)
			beam.Width1 = look.Width * grown1 * (1 - u1)
			beam.Transparency = NumberSequence.new(look.Clear + 0.6 * u0 * u0, look.Clear + 0.6 * u1 * u1)
			beam.Color = ColorSequence.new(look.From:Lerp(look.To, u0), look.From:Lerp(look.To, u1))
			if not shown.Shown[i] then
				shown.Shown[i] = true
				beam.Enabled = true
			end
		end
	end
end

-- The light its snout drags down onto the floor, `age` seconds into its NeckSlam, standing in `frame` (Z ahead).
function longNeckFx.Fall(frame: CFrame, age: number)
	ribbonOf(FALL_LOOK, longNeckPaths.SNOUT, frame, Vector3.new(0, 6, 3), age)
end

-- The light its club drags round it, `age` seconds into its TailSpin.
function longNeckFx.Swing(frame: CFrame, age: number)
	ribbonOf(SWING_LOOK, longNeckPaths.CLUB, frame, Vector3.new(0, 3, 0), age)
end

-- ============================== Its blows

local function newLane(): TLane
	local hosts, emitters = table.create(2), table.create(2)
	for side = 1, 2 do
		local host = dinoFx.HiddenPart("LongNeckLane", Vector3.new(0.6, 0.4, Tune.LANE_TO - Tune.LANE_FROM))
		-- A wall of sand thrown sideways off the whole of the lane at once: the part's own length is where it is born.
		local sheet = creatureFx.NewEmitter("Sheet", SPRITES.PUFF, host)
		sheet.EmissionDirection = Enum.NormalId.Right
		sheet.SpreadAngle = Vector2.new(20, 20)
		sheet.Lifetime = NumberRange.new(0.6, 1.05)
		sheet.Speed = NumberRange.new(16, 46)
		sheet.Drag = 5.5
		sheet.Acceleration = Vector3.new(0, -3, 0)
		sheet.Size = numbers({ 0, 1.8, 0.2, 3.6, 1, 4.8 })
		sheet.Transparency = numbers({ 0, 0, 0.35, 0.2, 0.7, 0.6, 1, 1 })
		sheet.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		sheet.LightEmission = 0
		local clods = creatureFx.NewEmitter("Clods", SPRITES.BLOCK, host)
		clods.EmissionDirection = Enum.NormalId.Right
		clods.SpreadAngle = Vector2.new(28, 28)
		clods.Lifetime = NumberRange.new(0.5, 0.9)
		clods.Speed = NumberRange.new(16, 40)
		clods.Acceleration = Vector3.new(0, -66, 0)
		clods.Size = numbers({ 0, 0.85, 1, 0.4 })
		clods.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		clods.LightEmission = 0
		local seep = creatureFx.NewEmitter("Seep", SPRITES.BLOCK, host)
		seep.EmissionDirection = Enum.NormalId.Top
		seep.SpreadAngle = Vector2.new(20, 20)
		seep.Lifetime = NumberRange.new(0.4, 0.8)
		seep.Speed = NumberRange.new(8, 22)
		seep.Drag = 3
		seep.Size = numbers({ 0, 0.7, 0.3, 1, 1, 0 })
		seep.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		seep.LightEmission = 0.3
		seep.Brightness = 1.6
		host.Parent = Workspace.Terrain
		hosts[side] = host
		emitters[side] = { Sheet = sheet, Clods = clods, Seep = seep }
	end
	return { Hosts = hosts, Emitters = emitters }
end

-- The crack run out along the lane to its snout, slabs of the floor heaved up both sides of it, standing `hold` seconds.
local function breakLane(frame: CFrame, snout: Vector3, color: Color3, hold: number)
	if not isDrawn(snout) then return end
	local way = (frame.ZVector * FLAT).Unit
	local side = Vector3.new(way.Z, 0, -way.X)
	local dark = crackColor(color)
	local joints = Tune.LANE_JOINTS
	local shutAt = clock + hold + 0.5
	local points, widths, shows = table.create(joints + 1), table.create(joints + 1), table.create(joints + 1)
	local lean = if random:NextNumber() < 0.5 then 1 else -1
	for i = 0, joints do
		local u = i / joints
		local jag = if i == 0 or i == joints then 0 else lean * random:NextNumber(0.2, 0.6)
		lean = -lean
		local at = frame * Vector3.new(jag, 0, Tune.LANE_FROM + (Tune.LANE_TO - Tune.LANE_FROM) * u)
		local _, floor = creatureFx.FloorAt(at)
		points[i + 1] = floor or at
		-- Widest where the skull came down.
		widths[i + 1] = if i == 0 then 0 else (0.7 + 0.9 * u) * random:NextNumber(0.75, 1.25)
		shows[i + 1] = clock + u * Tune.LANE_RUNS
		if i > 0 and i < joints then
			local out = side * lean
			crackArm(
				points[i + 1],
				(out + way * random:NextNumber(0.3, 1)).Unit,
				random:NextNumber(2.4, 3.6) * (0.75 + 0.4 * u),
				0.45 + 0.35 * u,
				3,
				dark,
				shows[i + 1] + 0.017,
				shutAt
			)
		end
	end
	crackLine(points, widths, dark, shows, shutAt)
	brokenStar(snout, color, 7, 4.4, 1.1, hold, 2.7, 3, -way)

	-- Between the arms, further out toward the skull.
	if not creatureFx.IsNear(snout, Tune.SOLID_SEEN) then return end
	for i = 0, 3 do
		local u = i / 3
		for _, sign in { 1, -1 } do
			local along = 4.9 + 6.6 * u + (if sign > 0 then 0.6 else -0.3) + random:NextNumber(-0.3, 0.3)
			local across = sign * (2.5 + 0.5 * u + random:NextNumber(-0.15, 0.3))
			local out = side * sign
			local spot = frame * Vector3.new(across, 0, along)
			slab(spot, out, if u > 0.6 then 3 else 2, color, u * 0.05, hold + random:NextNumber(0, 0.25))
			slab(spot + out * 1.2 + way * 0.5, out, 1, color, 0.04 + u * 0.05, hold * 0.8)
		end
	end
end

-- Its neck comes down along the lane ahead of `frame` with its snout at `snout`, and is stuck there `stuck` seconds.
function longNeckFx.Slam(frame: CFrame, snout: Vector3, stuck: number)
	local color, floor = creatureFx.FloorAt(snout)
	local at = floor or Vector3.new(snout.X, frame.Position.Y, snout.Z)
	local way = (frame.ZVector * FLAT).Unit

	-- The first frame is the light and the lane's crack; the sand comes out from under it.
	throw(at + UP * 1.4, nil, { { "Heart", 1 }, { "Flash", 1 }, { "Bars", 14 }, { "Pixels", 12 } })
	dinoFx.Flash(at + UP * 4)
	creatureFx.Shake(at, 3.2, 60)
	breakLane(frame, at, color, stuck)

	local lane = lanes[laneNext] or newLane()
	lanes[laneNext] = lane
	laneNext = laneNext % Tune.MAX_LANES + 1
	local middle = frame * CFrame.new(0, 0.5, (Tune.LANE_FROM + Tune.LANE_TO) / 2)
	for side, host in lane.Hosts do
		host.CFrame = middle
			* CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
			* CFrame.new(1.2, 0, 0)
			* CFrame.Angles(0, 0, math.rad(26))
		local emitters = lane.Emitters[side]
		fxBudget.Emit(emitters.Sheet, 20, at)
		fxBudget.Emit(emitters.Clods, 16, at)
		fxBudget.Emit(emitters.Seep, 7, at)
	end

	creatureFx.Later(0.03, function()
		throw(at + UP * 0.5, UP + way * 0.35, { { "Column", 14 }, { "Plume", 5 } })
		dinoFx.Ring("RingSand", 2, at + UP * 0.3, 0.8)
		-- Out to the sides more than up: its skull is what the player shoots next, and must be seen.
		throwRocks(at, color, 7, 2.4, 21, 26, way)
		throwRocks(frame * Vector3.new(0, 0, 8.5), color, 5, 2.6, 19, 22)
		dinoFx.Burst("Bone", 7, at + UP * 1.5)
	end)
	-- What went up comes down, its light last.
	creatureFx.Later(0.3, function()
		dinoFx.Burst("Embers", 9, at + UP)
	end)
	creatureFx.Later(0.7, function()
		throw(at + UP * 0.3, nil, { { "Press", 5 } })
	end)
end

-- A heave at what holds its skull at `snout`.
function longNeckFx.Heave(snout: Vector3, floorY: number)
	local at = Vector3.new(snout.X, floorY + 0.3, snout.Z)
	throw(at, nil, { { "Grit", 8 }, { "Press", 3 }, { "Seep", 3 } })
	creatureFx.Shake(at, 0.45, 32)
end

-- Its skull out of the floor all at once at `snout`, clods and dust with it back toward `foot`.
function longNeckFx.TearOut(snout: Vector3, foot: Vector3)
	local color, floor = creatureFx.FloorAt(snout)
	local at = floor or Vector3.new(snout.X, foot.Y, snout.Z)
	local back = ((foot - at) * FLAT).Unit
	throw(at + UP * 0.5, UP + back * 0.5, { { "Column", 14 }, { "Plume", 5 }, { "Seep", 6 } })
	throwRocks(at, color, 8, 1.4, 12, 34, back)
	dinoFx.Ring("RingSand", 1, at + UP * 0.3, 0.6)
	creatureFx.Shake(at, 1.2, 42)
end

-- Sand poured off a part of it lifted out of the floor, at `at`; `amount` 1 a lot.
function longNeckFx.Pour(at: Vector3, amount: number)
	throw(at, nil, { { "Pour", math.ceil(5 * amount) }, { "Veil", math.ceil(2 * amount) } })
end

-- A foot set down at `foot`, `strength` from a step (0.3) to its whole front dropped on it (1).
function longNeckFx.Foot(foot: Vector3, strength: number)
	throw(foot + UP * 0.25, nil, { { "Press", math.ceil(7 * strength) }, { "Grit", math.round(8 * strength - 1.5) } })
	creatureFx.Shake(foot, 0.85 * strength * strength + 0.1, 34)
end

-- A shot into its skull at `at` while it is stuck: it cracks, and its light sprays out toward whoever did it.
function longNeckFx.Wound(at: Vector3, from: Vector3?)
	local back = if from then (from - at) * FLAT else UP
	local way = (if back.Magnitude > 1e-3 then back.Unit else UP) + UP * 0.75
	throw(at, way, { { "Bead", 1 }, { "Bars", 4 }, { "Motes", 4 } })
	dinoFx.Burst("Bone", 5, at, way)
end

-- Its club comes round low: sand swept up off the floor at `club`, on the way it goes (`way`, flat).
function longNeckFx.Sweep(club: Vector3, floorY: number, way: Vector3, isFirst: boolean)
	local at = Vector3.new(club.X, floorY + 0.3, club.Z)
	throw(at, way + UP * 0.4, { { "Wave", if isFirst then 4 else 5 }, { "Grit", 5 } })
end

-- The spin's blow: its club across the front of it at `club`, the sand blown out to the circle's edge round `foot`.
function longNeckFx.Spin(foot: Vector3, club: Vector3, way: Vector3)
	local color, floor = creatureFx.FloorAt(foot)
	local at = floor or foot
	throw(club, way, { { "Heart", 1 }, { "Flash", 1 }, { "Bars", 12 }, { "Pixels", 14 } })
	dinoFx.Flash(club)
	creatureFx.Shake(foot, 2.3, 50)
	dinoFx.Ring("RingSand", 3, at + UP * 0.4, 0.95)
	throwRocks(at, color, 10, 6.5, 14, 24)

	creatureFx.Later(0.2, function()
		dinoFx.Burst("Embers", 7, club)
	end)
end

-- ============================== Its boulder

local HIDDEN = CFrame.new(0, -400, 0)
local HEART_OFFSET = CFrame.new(fossilRockShapes.HEART)
local PLATE_HERO: thrownPieces.THero = table.freeze({
	Bounce = 0.32,
	Bounces = 3,
	ReboundMax = 13,
	Rest = 0.5,
	Moved = nil,
	MovedBounces = 0,
})

local function newTrail(heart: BasePart): { ParticleEmitter }
	local carrier = Instance.new("Attachment")
	carrier.Parent = heart
	local grit = creatureFx.NewEmitter("Grit", SPRITES.BLOCK, carrier)
	grit.Lifetime = NumberRange.new(0.5, 0.8)
	grit.Speed = NumberRange.new(2, 6)
	grit.Acceleration = Vector3.new(0, -44, 0)
	grit.Size = numbers({ 0, 0.7, 1, 0.35 })
	grit.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
	grit.LightEmission = 0
	local dust = creatureFx.NewEmitter("Dust", SPRITES.PUFF, carrier)
	dust.Lifetime = NumberRange.new(0.45, 0.75)
	dust.Speed = NumberRange.new(0.5, 2)
	dust.Drag = 3
	dust.Size = numbers({ 0, 2.4, 1, 4 })
	dust.Transparency = numbers({ 0, 0.45, 1, 1 })
	dust.Color = ramp(C.SAND_PALE, C.SAND)
	dust.LightEmission = 0
	local sparks = creatureFx.NewEmitter("Sparks", SPRITES.BLOCK, carrier)
	sparks.Lifetime = NumberRange.new(0.35, 0.6)
	sparks.Speed = NumberRange.new(1, 5)
	sparks.Size = numbers({ 0, 0.9, 0.3, 1, 1, 0 })
	sparks.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
	sparks.LightEmission = 0.4
	sparks.Brightness = 1.5
	return { grit, dust, sparks }
end

-- What the trail throws a second: grit, dust, light.
local TRAIL_RATES = table.freeze({ 40, 26, 46 })

local function newBoulder(): TBoulder
	local models = ReplicatedStorage:FindFirstChild("Models")
	local enemies = if models then models:FindFirstChild("Enemies") else nil
	local source = if enemies then enemies:FindFirstChild("FossilRock") else nil
	if not source and not hasWarnedRock then
		hasWarnedRock = true
		warn("longNeckFx: no ReplicatedStorage.Models.Enemies.FossilRock, its rock drawn as a block")
	end

	local model = Instance.new("Model")
	model.Name = "FossilRock"
	local template = if source then source:FindFirstChild("Heart") else nil
	local heart: BasePart
	if template and template:IsA("BasePart") then
		heart = template:Clone()
	else
		heart = dinoFx.HiddenPart("Heart", Vector3.new(4, 4, 4))
		heart.Transparency = 0
		heart.Color = C.SAND_DEEP
	end
	heart.Name = "Heart"
	heart.Anchored = true
	heart.CFrame = HIDDEN
	heart.Parent = model

	local surfaces: { SurfaceAppearance } = {}
	local found = heart:FindFirstChildOfClass("SurfaceAppearance")
	if found then table.insert(surfaces, found) end
	local joints, lines, pixels, templates = {}, {}, {}, {}
	for _, plate in fossilRockShapes.PLATES do
		local piece = if source then source:FindFirstChild(plate.Name) else nil
		if not piece or not piece:IsA("BasePart") then continue end
		local part = piece:Clone()
		part.Anchored = false
		local joint = Instance.new("Motor6D")
		joint.Part0, joint.Part1 = heart, part
		joint.C0 = CFrame.new(plate.Middle - fossilRockShapes.HEART)
		joint.Parent = part
		part.Parent = model
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then table.insert(surfaces, surface) end
		table.insert(joints, joint)
		table.insert(lines, plate.Line)
		table.insert(pixels, 0)
		table.insert(templates, piece)
	end

	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, foot.Position = UP * 1.5, UP * -1.5
	top.Parent, foot.Parent = heart, heart
	local ribbon = Instance.new("Trail")
	ribbon.Attachment0, ribbon.Attachment1 = top, foot
	ribbon.Lifetime = 0.26
	ribbon.MinLength = 0.05
	ribbon.FaceCamera = true
	ribbon.LightInfluence = 0
	ribbon.LightEmission = 0.35
	ribbon.Brightness = 1.4
	ribbon.Color = ramp(C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
	ribbon.Transparency = numbers({ 0, 0.25, 0.6, 0.55, 1, 1 })
	ribbon.WidthScale = numbers({ 0, 1, 1, 0.1 })
	ribbon.Enabled = false
	ribbon.Parent = heart
	model.Parent = Workspace

	return {
		Heart = heart,
		Joints = joints,
		Lines = lines,
		Pixels = pixels,
		Templates = templates,
		Surfaces = surfaces,
		Trail = newTrail(heart),
		Ribbon = ribbon,
		Glow = -1,
		IsTrailing = false,
	}
end

-- A rock to bite out: one freed before, or a new one; nil with as many out as may be.
function longNeckFx.TakeRock(): TBoulder?
	if bouldersOut >= Tune.MAX_BOULDERS then return nil end
	bouldersOut += 1
	return table.remove(boulders) or newBoulder()
end

local function setTrail(rock: TBoulder, isOn: boolean)
	if rock.IsTrailing == isOn then return end
	rock.IsTrailing = isOn
	local scale = fxBudget.Scale()
	for i, emitter in rock.Trail do
		emitter.Rate = TRAIL_RATES[i] * scale
		emitter.Enabled = isOn
	end
	-- From where it was parked it would draw a line across the map.
	if isOn then rock.Ribbon:Clear() end
	rock.Ribbon.Enabled = isOn
end

-- Done with: out of sight, kept for the next one.
function longNeckFx.FreeRock(rock: TBoulder)
	setTrail(rock, false)
	rock.Heart.CFrame = HIDDEN
	bouldersOut = math.max(bouldersOut - 1, 0)
	table.insert(boulders, rock)
end

-- Its middle at `at`, its seams `open` (0 shut to 1 as far as they go), its light `glow`: each written as it changes.
function longNeckFx.PlaceRock(rock: TBoulder, at: CFrame, open: number, glow: number)
	rock.Heart.CFrame = at * HEART_OFFSET
	local pixel = math.round(fossilRockShapes.OPEN * Tune.PIXELS * math.clamp(open, 0, 1))
	for i, joint in rock.Joints do
		if rock.Pixels[i] == pixel then continue end
		rock.Pixels[i] = pixel
		joint.Transform = CFrame.new(rock.Lines[i] * (pixel / Tune.PIXELS))
	end
	local stepped = math.round(glow / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if stepped == rock.Glow then return end
	rock.Glow = stepped
	for _, surface in rock.Surfaces do
		surface.EmissiveStrength = stepped
	end
end

-- The sling: its trail on while the neck still carries it.
function longNeckFx.Sling(rock: TBoulder)
	setTrail(rock, true)
end

-- Its jaws through the floor at `at`, or heaving at what they hold (`isTug`): cracks out from round them, wider each time.
function longNeckFx.Bite(at: Vector3, isTug: boolean, hold: number)
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	local dark = crackColor(color)
	if isTug then
		brokenStar(floor, color, 7, 4.8, 0.85, hold - 0.4, 2.9, 2)
		throw(floor + UP * 0.3, nil, { { "Grit", 12 }, { "Press", 5 }, { "Seep", 6 } })
		creatureFx.Shake(floor, 0.9, 38)
		return
	end
	crackStar(floor, 6, 3, 0.6, dark, clock, clock + hold)
	throw(floor + UP * 0.3, nil, { { "Column", 7 }, { "Grit", 8 }, { "Press", 7 } })
	dinoFx.Burst("Bone", 3, floor + UP)
	throwRocks(floor, color, 4, 1.6, 12, 22)
	creatureFx.Shake(floor, 1.2, 40)
end

local function newHolePart(): Part
	local part = dinoFx.HiddenPart("LongNeckHole", Vector3.one)
	part.Shape = Enum.PartType.Cylinder
	-- Neon, near black: anything lit came out grey (VFX.md 122).
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(20, 13, 7)
	part.Parent = Workspace.Terrain
	return part
end

-- The rock torn out of the floor at `at`: the floor breaks open, all of it up at once, and a hole is left that shuts in
-- `hold` seconds.
function longNeckFx.TearRock(at: Vector3, hold: number)
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	throw(floor + UP * 0.5, nil, { { "Column", 24 }, { "Plume", 7 }, { "Seep", 10 }, { "Flash", 1 } })
	dinoFx.Ring("RingSand", 2, floor + UP * 0.3, 0.7)
	throwRocks(floor, color, 12, 2, 14, 42)
	brokenStar(floor, color, 8, 6, 0.9, hold, 3.5, 4)
	creatureFx.Shake(floor, 2, 48)

	local part = table.remove(freeHoles) or newHolePart()
	part.CFrame = CFrame.new(floor + UP * (Tune.HOLE_LIFT - Tune.HOLE_DEEP / 2)) * CFrame.Angles(0, 0, math.pi / 2)
	table.insert(holes, { Part = part, At = floor, OpenAt = clock, ShutAt = clock + hold, Written = -1 })
	creatureFx.Later(hold, function()
		throw(floor + UP * 0.3, nil, { { "Press", 7 }, { "Grit", 6 } })
	end)
end

local function stepHoles()
	for index = #holes, 1, -1 do
		local hole = holes[index]
		local open = math.clamp((clock - hole.OpenAt) / Tune.HOLE_OPENS, 0, 1)
		local shut = math.clamp((clock - hole.ShutAt) / Tune.HOLE_SHUTS, 0, 1)
		local share = math.round(open * (1 - shut * shut) * 20) / 20
		if share ~= hole.Written then
			hole.Written = share
			hole.Part.Transparency = if share <= 0 then 1 else 0
			local across = math.max(Tune.HOLE_RADIUS * 2 * share, 0.1)
			hole.Part.Size = Vector3.new(Tune.HOLE_DEEP, across, across)
		end
		if shut < 1 then continue end
		table.insert(freeHoles, hole.Part)
		holes[index] = holes[#holes]
		holes[#holes] = nil
	end
end

-- `rock` let go where it is, to land on `target` (on the floor, `radius` its blow's) in `seconds`.
function longNeckFx.ThrowRock(rock: TBoulder, target: Vector3, radius: number, seconds: number)
	local held = rock.Heart.CFrame * HEART_OFFSET:Inverse()
	local from = held.Position
	local to = target + UP * 1.3
	local way = (to - from) * FLAT
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis
	table.insert(flights, {
		Rock = rock,
		From = from,
		To = to,
		Turn = held.Rotation,
		Axis = UP:Cross(way),
		LeftAt = clock,
		Seconds = seconds,
		-- It leaves on the clip's own line, whatever is left of the way down.
		Arc = math.max((Tune.LEAVES_AT * seconds - (to.Y - from.Y)) / 4, 0),
		Radius = radius,
		IsDropped = false,
	})
	setTrail(rock, true)
	throw(from, way, { { "Heart", 1 }, { "Flash", 1 }, { "Bars", 7 }, { "Pixels", 8 }, { "Pour", 8 } })
	SoundsCore.PlayNamedOnPart(SOUNDS, "RockFlight", rock.Heart)
end

-- `rock` falls out of jaws that let it go dead.
function longNeckFx.DropRock(rock: TBoulder)
	local held = rock.Heart.CFrame * HEART_OFFSET:Inverse()
	local _, floor = creatureFx.FloorAt(held.Position)
	local to = Vector3.new(held.X, (if floor then floor.Y else held.Y - 8) + 1.6, held.Z)
	local fall = math.max(held.Y - to.Y, 0)
	table.insert(flights, {
		Rock = rock,
		From = held.Position,
		To = to,
		Turn = held.Rotation,
		Axis = held.XVector,
		LeftAt = clock,
		Seconds = math.max(math.sqrt(2 * fall / Tune.DROP_GRAVITY), 0.02),
		Arc = 0,
		Radius = 3,
		IsDropped = true,
	})
end

-- Every plate of `rock` thrown off along its line, `strength` as hard.
local function throwPlates(rock: TBoulder, floorY: number, strength: number)
	local pool = plates or thrownPieces.NewPool("LongNeckPlates", Tune.MAX_PLATES)
	plates = pool
	pool.Landed = thrownPieces.BrickLanded
	local heart = rock.Heart.CFrame
	local allowed = thrownPieces.Allowed(pool, #rock.Joints, creatureFx.DistanceTo(heart.Position))
	for i, joint in rock.Joints do
		if i > allowed then break end
		local at = (heart * joint.C0 * joint.Transform).Position
		local flat = heart:VectorToWorldSpace(rock.Lines[i]) * FLAT
		if flat.Magnitude < 0.25 then flat = Vector3.new(math.cos(i), 0, math.sin(i)) end
		thrownPieces.ThrowHero(
			pool,
			rock.Templates[i],
			nil,
			Vector3.new(at.X, math.max(at.Y, floorY + 1), at.Z),
			flat.Unit * random:NextNumber(12, 23) * strength + UP * random:NextNumber(24, 40) * strength,
			floorY,
			PLATE_HERO
		)
	end
end

local function landRock(flight: TFlight)
	local color, floor = creatureFx.FloorAt(flight.To)
	local at = floor or flight.To - UP * 1.3
	throwPlates(flight.Rock, at.Y, if flight.IsDropped then 0.55 else 1)
	longNeckFx.FreeRock(flight.Rock)
	if flight.IsDropped then
		throw(at + UP * 1.2, nil, { { "Flash", 1 }, { "Pixels", 12 }, { "Column", 10 }, { "Plume", 4 } })
		dinoFx.Ring("RingSand", 1, at + UP * 0.3, 0.6)
		crackStar(at, 5, 2.6, 0.5, crackColor(color), clock, clock + 1.4)
		creatureFx.Shake(at, 1.4, 42)
		return
	end

	throw(at + UP * 1.6, nil, { { "Heart", 1 }, { "Flash", 1 }, { "Bars", 16 }, { "Pixels", 26 } })
	dinoFx.Flash(at + UP * 4)
	creatureFx.Shake(at, 3, 58)

	creatureFx.Later(0.03, function()
		throw(at + UP * 0.5, nil, { { "Column", 20 }, { "Plume", 9 }, { "Seep", 10 } })
		dinoFx.Ring("RingSand", 3, at + UP * 0.3, 0.75)
		brokenStar(at, color, 9, flight.Radius * 0.95, 1.15, 1.2, 3.5, 3)
		throwRocks(at, color, 10, 2, 17, 34)
	end)

	creatureFx.Later(0.28, function()
		dinoFx.Burst("Embers", 14, at + UP)
	end)
end

local function stepFlights()
	for index = #flights, 1, -1 do
		local flight = flights[index]
		local age = clock - flight.LeftAt
		local u = math.clamp(age / flight.Seconds, 0, 1)
		local at = if flight.IsDropped
			then flight.From:Lerp(flight.To, u * u)
			else flight.From:Lerp(flight.To, u) + UP * (flight.Arc * 4 * u * (1 - u))
		local spin = if flight.IsDropped then 1.5 else Tune.TUMBLE
		longNeckFx.PlaceRock(
			flight.Rock,
			CFrame.fromAxisAngle(flight.Axis, spin * age) * flight.Turn + at,
			0.5 + 0.5 * u,
			2 + 1.5 * u
		)
		if u < 1 then continue end
		flights[index] = flights[#flights]
		flights[#flights] = nil
		landRock(flight)
	end
end

-- ============================== In, out and dead

-- Its skull breaks the floor over it at `at`; the floor stays broken round it `hold` seconds.
function longNeckFx.Breach(at: Vector3, hold: number)
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	throw(floor + UP * 0.5, nil, { { "Column", 26 }, { "Plume", 9 }, { "Seep", 12 }, { "Flash", 1 }, { "Bars", 9 } })
	dinoFx.Ring("RingSand", 2, floor + UP * 0.3, 0.9)
	brokenStar(floor, color, 9, 8, 1, hold, 4.6, 4)
	throwRocks(floor, color, 12, 3, 15, 40)
	creatureFx.Shake(floor, 2.2, 55)
end

-- A forefoot slammed down at `at` to haul the rest of it out, or some other weight of it as hard.
function longNeckFx.Slap(at: Vector3, strength: number)
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	throw(floor + UP * 0.3, nil, {
		{ "Press", math.round(12 * strength) },
		{ "Column", math.round(13 * strength) },
		{ "Plume", math.round(4 * strength) },
	})
	crackStar(floor, 5, 3 * strength, 0.5 * strength, crackColor(color), clock, clock + 1.1)
	creatureFx.Shake(floor, 1.4 * strength, 42)
end

-- It goes through the floor at `at`: broken open under its forefeet, sand running in after it.
function longNeckFx.GoUnder(at: Vector3, hold: number)
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	throw(floor + UP * 0.4, nil, { { "Column", 18 }, { "Plume", 10 }, { "Press", 8 } })
	dinoFx.Ring("RingSand", 2, floor + UP * 0.3, 0.8)
	brokenStar(floor, color, 9, 7, 0.9, hold, 4.2, 4)
	throwRocks(floor, color, 8, 3, 13, 30)
	creatureFx.Shake(floor, 1.9, 48)
end

-- Sand swallowing what is left of it at `at`.
function longNeckFx.Swallow(at: Vector3)
	throw(at + UP * 0.3, nil, { { "Press", 4 }, { "Grit", 4 } })
end

-- The blow that kills it: its light bursts out of its ribs at `heart`.
function longNeckFx.Die(heart: Vector3)
	throw(heart, nil, { { "Heart", 1 }, { "Flash", 2 }, { "Bars", 12 }, { "Pixels", 18 } })
	dinoFx.Flash(heart)
	dinoFx.Burst("Bone", 14, heart)
	dinoFx.Burst("Linen", 9, heart + UP)
	creatureFx.Shake(heart, 1.5, 45)
end

-- A little of its light leaving it for good at `at`.
function longNeckFx.Soul(at: Vector3, count: number)
	throw(at, nil, { { "Soul", count } })
end

-- A dead weight of it comes down at `at`; `strength` 1 its hardest.
function longNeckFx.Drop(at: Vector3, strength: number)
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	throw(floor + UP * 0.4, nil, {
		{ "Press", math.round(10 * strength) },
		{ "Column", math.round(9 * strength) },
		{ "Plume", math.round(5 * strength) },
	})
	dinoFx.Burst("Bone", math.round(9 * strength), floor + UP)
	creatureFx.Shake(floor, 2 * strength, 46)
	if strength < 0.6 then return end
	dinoFx.Ring("RingSand", if strength >= 1 then 2 else 1, floor + UP * 0.3, 0.7)
	brokenStar(floor, color, 6, 5 * strength, 0.8, 1.8, 3.3 * strength, 2)
	throwRocks(floor, color, math.round(6 * strength), 2.5, 13, 24)
end

-- Once a frame: `dt` of enemy time, 0 while the match is held.
function longNeckFx.Step(dt: number)
	clock += dt
	if #strokes > 0 then stepStrokes() end
	if #holes > 0 then stepHoles() end
	if #flights > 0 then stepFlights() end
	for _, ribbon in ribbons do
		if ribbon.IsUsed then stepRibbon(ribbon) end
	end
	if slabs then brokenFloor.Step(slabs, TimeCore.TimeScale) end
	if rocks then thrownPieces.Step(rocks, TimeCore.TimeScale) end
	if plates then thrownPieces.Step(plates, TimeCore.TimeScale) end
end

-- The floor it breaks and the rocks it throws built ahead, a piece a call: true once they are.
function longNeckFx.Warm(): boolean
	return brokenFloor.Warm(slabPool(), creatureFx.Rubble(), Tune.MAX_SLABS, 1)
		and thrownPieces.Warm(rockPool(), chunks)
end

return longNeckFx
