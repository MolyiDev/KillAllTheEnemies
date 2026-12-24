-- What a machine drilling through a cave's rock throws (bore has its way; the drop pod, the upgrade pod and GOOBER), in
-- the house look (VFX.md 30, 51, 68, 121): the roof crumbling and glowing where its point is about to come, the burst
-- as it breaks through, sparks torn off the rock all round its body where it goes through it (the roof as it comes, the
-- floor as it goes) with stud chunks and dust, its bite into the floor, the slam as its foot is down in the floor's own
-- rock, and the floor closing over it as it is gone. The rock is the map's own: its chunks take the colour of what was
-- drilled. Built in code from the house sprites, no place instance: `Assets/effects/bore` films it through this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local boreHoles = require(script.Parent.boreHoles)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local boreFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local UP = Vector3.yAxis
local DOWN = -Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
-- The cave's rock where nothing under a point says its own, and its dust.
local ROCK = Color3.fromRGB(85, 114, 136)
local DUST = Color3.fromRGB(118, 134, 156)
boreFx.ROCK = ROCK
local Flame = houseFire.Flame

-- What the rock is torn by: a drill's white-hot steel, or the crystal's own violet (the missions' and the rain's: VFX.md 123).
export type TLook = {
	-- A cube's life hot off the rock, and what is left of it.
	Ramp: ColorSequence,
	Late: ColorSequence,
	-- A streak off the roof, one off the floor, a burst's heart, its ring, and the light on the rock.
	Streak: { Color3 },
	FloorStreak: { Color3 },
	Core: { Color3 },
	RingHot: { Color3 },
	Light: Color3,
}
local DRILL: TLook = table.freeze({
	Ramp = houseFire.RAMP,
	Late = houseFire.LATE_RAMP,
	Streak = { Flame.Hot, Flame.Amber, Flame.Orange, Flame.Deep },
	FloorStreak = { Flame.Yellow, Flame.Amber, Flame.Orange, Flame.Deep },
	Core = { WHITE, Flame.Yellow, Flame.Orange },
	RingHot = { Flame.Hot, Flame.Amber, Flame.Red },
	Light = Color3.fromRGB(255, 150, 60),
})
local Violet = table.freeze({
	Pale = Color3.fromRGB(246, 226, 255),
	Pink = Color3.fromRGB(240, 150, 255),
	Hue = Color3.fromRGB(196, 92, 255),
	Mid = Color3.fromRGB(150, 58, 232),
	Deep = Color3.fromRGB(92, 34, 168),
	Dark = Color3.fromRGB(48, 20, 92),
})
local CRYSTAL: TLook = table.freeze({
	Ramp = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Violet.Pale),
		ColorSequenceKeypoint.new(0.08, Violet.Pink),
		ColorSequenceKeypoint.new(0.3, Violet.Hue),
		ColorSequenceKeypoint.new(0.6, Violet.Mid),
		ColorSequenceKeypoint.new(1, Violet.Deep),
	}),
	Late = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Violet.Pink),
		ColorSequenceKeypoint.new(0.3, Violet.Mid),
		ColorSequenceKeypoint.new(0.65, Violet.Deep),
		ColorSequenceKeypoint.new(1, Violet.Dark),
	}),
	Streak = { Violet.Pale, Violet.Pink, Violet.Hue, Violet.Deep },
	FloorStreak = { Violet.Pink, Violet.Hue, Violet.Mid, Violet.Deep },
	Core = { WHITE, Violet.Pink, Violet.Hue },
	RingHot = { Violet.Pale, Violet.Hue, Violet.Deep },
	Light = Color3.fromRGB(190, 96, 255),
})
local LOOKS: { [string]: TLook } = { Drill = DRILL, Crystal = CRYSTAL }

local Tune = table.freeze({
	-- Sparks, embers, grit and dust a second at the rock round a body going through it at full power.
	SPARK_RATE = 85,
	EMBER_RATE = 36,
	-- Off the floor they are this big against the roof's: that is seen from 40 studs and more, the floor from 10 (a cube
	-- right for the one was as big as a head at the other).
	FLOOR_SIZE = 0.58,
	-- Streaks are for the blows alone, off the whole ring of the cutter: as many as this as its point breaks through or
	-- bites, and as the rock that held it gives.
	BREAK_STREAKS = 14,
	GIVE_STREAKS = 9,
	-- Off the floor they are this big, and shorter and golder: past the lens a long white one is a plank.
	FLOOR_STREAK = 0.38,
	-- It is held once it has slowed to HELD of the fastest it has gone, and the rock has given once it is GIVEN times as
	-- fast as the slowest it went there, and faster than LURCH studs a second.
	HELD = 0.65,
	GIVEN = 1.7,
	LURCH = 5,
	GRIT_RATE = 70,
	DUST_RATE = 26,
	-- And a stud chunk of it every this many seconds, thrown out and (off a floor) up.
	CHUNK_EVERY = 0.055,
	CHUNK_OUT = NumberRange.new(7, 17),
	CHUNK_LIFT = NumberRange.new(16, 34),
	CHUNK_DROP = NumberRange.new(-14, 0),
	-- The roof before it breaks: grit and dust trickling off it at up to this many a second.
	TRICKLE_RATE = 40,
	TRICKLE_DUST = 7,
	-- Its light at the rock: warming to WARM before it breaks, GLOW as it grinds, flickering (VFX.md 86).
	LIGHT_RANGE = 26,
	WARM = 0.35,
	GLOW = 0.6,
	FLICKER_HZ = 19,
	-- The burst out of the roof, the bite into the floor, the slam of its foot and the floor closing over it.
	BREAK = table.freeze({
		Core = 1,
		Wash = 1,
		SparkBurst = 38,
		EmberBurst = 24,
		GritBurst = 26,
		DustBurst = 20,
		Ring = 1,
	}),
	BREAK_CHUNKS = 16,
	BITE = table.freeze({ Core = 1, FloorSparks = 44, FloorEmbers = 16, GritBurst = 14, DustBurst = 5 }),
	BITE_CHUNKS = 6,
	LAND = table.freeze({ Wash = 1, FloorEmbers = 18, GritBurst = 20, DustBurst = 16, Ring = 1, RingHot = 1 }),
	LAND_CHUNKS = 14,
	START = table.freeze({ GritBurst = 8, DustBurst = 6 }),
	CLOSE = table.freeze({ Wash = 1, FloorEmbers = 26, GritBurst = 26, DustBurst = 16, Ring = 1 }),
	CLOSE_CHUNKS = 14,
	-- The broken floor falling back into a hole.
	FILL = table.freeze({ GritBurst = 12, DustBurst = 14, Ring = 1 }),
	FILL_ROOT = table.freeze({ GritBurst = 12, DustBurst = 14 }),
	FILL_CHUNKS = 8,
	-- All of it is sized for a body of this radius: a bigger one throws more, wider and further, by as much as GROWN_MOST.
	RADIUS = 4.7,
	BIG = 7,
	GROWN_MOST = 2.2,
	-- A crystal torn out of the roof, one bursting out of the floor (ROOT across) and its root pulled back down. No rings: a
	-- square frame this wide reads as a pane of glass hung up there, or lying on the floor.
	TEAR = table.freeze({
		Core = 1,
		Wash = 1,
		SparkBurst = 20,
		EmberBurst = 12,
		GritBurst = 14,
		DustBurst = 8,
	}),
	TEAR_CHUNKS = 7,
	ERUPT = table.freeze({
		Core = 1,
		Wash = 1,
		FloorSparks = 40,
		FloorEmbers = 26,
		GritBurst = 24,
		DustBurst = 18,
	}),
	ERUPT_CHUNKS = 18,
	SWALLOW = table.freeze({ Wash = 1, FloorEmbers = 24, GritBurst = 14, DustBurst = 14 }),
	SWALLOW_CHUNKS = 8,
	ROOT = 6.4,
	SOCKET = 3.9,
	CRYSTAL_STREAKS = 12,
	-- The floor broken round it: its slabs CRATER times its radius out, this big, standing until it goes; closing, they
	-- sink this long after it.
	CRATER = 1.5,
	CRATER_SIZE = 0.52,
	DOOR = 3.6,
	CLOSE_AFTER = 0.12,
	-- The rock pushed out of the roof round a body coming through, hanging there until it is through, then dropped: this
	-- many blocks, pushed out over CRUST_OUT.
	CRUST = 13,
	CRUST_OUT = 0.14,
	FREE_AFTER = 2,
	-- Steps closer than this are one frame's (everything that drills steps it): the first does all of it.
	TOGETHER = 0.002,
	SLABS = 130,
	PIECES = 90,
})

type TKit = {
	-- What is thrown from the middle, and for a big body the disc the rest comes off.
	Anchor: Attachment,
	Host: Part?,
	Bursts: { [string]: ParticleEmitter },
}

type TShed = {
	-- What a hot hole lets go of, on a spot of its own: an emitter moved and fired twice in a frame draws one.
	Shed: Attachment,
	Crumbs: ParticleEmitter,
	Wisp: ParticleEmitter,
}

-- What pours off the rock round a body going through it, at one face of the rock.
type TCollar = { Part: Part, Emitters: { [string]: ParticleEmitter }, Power: number }

-- One machine's: at the roof as it comes and at the floor as it goes, and the light its drill throws on the rock.
export type TRunner = {
	Roof: TCollar,
	Floor: TCollar,
	Lamp: Part,
	Light: PointLight,
	Brightness: number,
	ChunkAt: number,
	-- Its crust on the roof: each block, where it hangs and since when.
	Crust: { { Part: Part, Rest: CFrame } },
	CrustAt: number,
	Trickle: number,
	Radius: number,
	Look: TLook,
	Grown: number,
	-- Where its top was and when, the fastest or slowest it has gone since it was last let go or held, and which.
	Top: number,
	TopAt: number,
	Pace: number,
	IsHeld: boolean,
}

-- A look's bursts at a size.
local kits: { [TLook]: { [number]: TKit } } = {}
local shedKit: TShed? = nil
-- A crystal's streaks, which no body goes through the rock with: off a roof and off a floor.
local crystalStreaks: { [boolean]: TCollar } = {}
local folder: Folder? = nil
local particles = scaledEmitters.New()
local pieces = thrownPieces.NewPool("BorePieces", Tune.PIECES)
local slabs = brokenFloor.NewPool("BoreSlabs", Tune.SLABS)
local chunkTemplates: { BasePart } = {}
local slabTemplates: { BasePart } = {}
local freed: { { Runner: TRunner, At: number } } = {}
local clock = 0
local lastStepAt = -1
-- A scene that plays while the match is held runs these on real time (RunFree).
local isFree = false
local random = Random.new()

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

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
function boreFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "BoreFx"
	made.Parent = Workspace
	folder = made
	return made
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
	emitter.EmissionDirection = Enum.NormalId.Top
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- A size over a life, `grown` times over, each particle its own by up to `loose` of it.
local function varied(points: { number }, loose: number, grown: number): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1] * grown, points[i + 1] * grown * loose)
	end
	return NumberSequence.new(keys)
end

-- Hot metal torn off rock: studded cubes flung off it, white to deep red as they tumble. What pours is never lines
-- (needles, and from below a lens star: the user, 2026-12-23): those are streaksOf's, on the blows.
local function sparksOf(name: string, parent: Instance, spread: number, grown: number, look: TLook): ParticleEmitter
	local sparks = newEmitter(name, Sprites.BLOCK, parent)
	sparks.SpreadAngle = Vector2.new(spread, spread)
	sparks.Lifetime = NumberRange.new(0.35, 0.75)
	sparks.Speed = NumberRange.new(20, 56)
	sparks.Drag = 2.2
	sparks.Acceleration = Vector3.new(0, -62, 0)
	sparks.Size = varied({ 0, 2.6, 0.3, 2.3, 0.7, 1.5, 1, 0 }, 0.4, grown)
	sparks.Color = look.Ramp
	-- Under voxels' LIT: the crisp fire cube. A light's wide halo rounds it into a ball from afar.
	sparks.LightEmission = 0.5
	return sparks
end

-- Thrown out by a blow: thick, glowing, few, and gone while they still fly (VFX.md 69).
local function streaksOf(parent: Instance, spread: number, isFloor: boolean, look: TLook): ParticleEmitter
	local streaks = newEmitter("Streaks", Sprites.BLOCK, parent)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.SpreadAngle = Vector2.new(spread, spread)
	streaks.Lifetime = NumberRange.new(0.26, 0.42)
	streaks.Speed = NumberRange.new(44, 82)
	streaks.Drag = 2.5
	streaks.Acceleration = Vector3.new(0, -14, 0)
	streaks.Squash = if isFloor then numbers({ 0, -2.1, 1, -1.1 }) else numbers({ 0, -2.5, 1, -1.3 })
	streaks.Size = varied({ 0, 3.4, 0.6, 2.6, 1, 0.6 }, 0.25, if isFloor then Tune.FLOOR_STREAK else 1)
	streaks.Color = colors(table.unpack(if isFloor then look.FloorStreak else look.Streak))
	streaks.LightEmission = 1
	streaks.Brightness = if isFloor then 1.4 else 2
	return streaks
end

-- What is left of them: smaller ones, past white, falling a long way.
local function embersOf(name: string, parent: Instance, spread: number, grown: number, look: TLook): ParticleEmitter
	local embers = newEmitter(name, Sprites.BLOCK, parent)
	embers.SpreadAngle = Vector2.new(spread, spread)
	embers.Lifetime = NumberRange.new(0.8, 1.5)
	embers.Speed = NumberRange.new(6, 24)
	embers.Drag = 0.6
	embers.Acceleration = Vector3.new(0, -46, 0)
	embers.Size = varied({ 0, 1.9, 0.6, 1.5, 1, 0 }, 0.35, grown)
	embers.Color = look.Late
	embers.LightEmission = 0.5
	return embers
end

local function gritOf(name: string, parent: Instance, spread: number): ParticleEmitter
	local grit = newEmitter(name, Sprites.BLOCK, parent)
	grit.SpreadAngle = Vector2.new(spread, spread)
	grit.Lifetime = NumberRange.new(0.6, 1.1)
	grit.Speed = NumberRange.new(8, 24)
	grit.Acceleration = Vector3.new(0, -68, 0)
	grit.Size = numbers({ 0, 0.9, 0.8, 0.75, 1, 0 })
	grit.Color = colors(ROCK, ROCK:Lerp(BLACK, 0.35))
	grit.LightInfluence = 1
	return grit
end

local function dustOf(name: string, parent: Instance, spread: number, grown: number): ParticleEmitter
	local dust = newEmitter(name, Sprites.PUFF, parent)
	dust.SpreadAngle = Vector2.new(spread, spread)
	dust.Lifetime = NumberRange.new(0.9, 1.6)
	dust.Speed = NumberRange.new(6, 17)
	dust.Drag = 3.4
	dust.Acceleration = Vector3.new(0, -3, 0)
	dust.Size = numbers({ 0, 1.8 * grown, 0.35, 4 * grown, 1, 6 * grown })
	dust.Transparency = numbers({ 0, 0.4, 0.4, 0.62, 1, 1 })
	dust.RotSpeed = NumberRange.new(-30, 30)
	dust.Rotation = NumberRange.new(0, 360)
	dust.Color = colors(DUST, DUST:Lerp(BLACK, 0.3))
	dust.LightInfluence = 0.7
	return dust
end

-- A square frame of dust or heat run out along the rock's face.
local function ringOf(name: string, parent: Instance, across: number, seconds: number, tint: ColorSequence, lit: number)
	local ring = newEmitter(name, Sprites.FATFRAME, parent)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(seconds)
	ring.Size = numbers({ 0, across * 0.3, 0.25, across * 0.8, 1, across })
	ring.Transparency = numbers({ 0, 0.4, 0.5, 0.7, 1, 1 })
	ring.Color = tint
	ring.LightEmission = lit
	ring.LightInfluence = 1 - lit
	return ring
end

-- How much bigger than the pods' what a body of `radius` throws is: both pods' and GOOBER's is one size.
local function grownOf(radius: number): number
	if radius < Tune.BIG then return 1 end
	return math.round(math.clamp(radius / Tune.RADIUS, 1, Tune.GROWN_MOST) * 10) / 10
end

-- A burst's one-offs, thrown from its middle; the rest come off the whole of the body's round.
local MIDDLE = table.freeze({ Core = true, Wash = true, Ring = true, RingHot = true }) :: { [string]: boolean }

local function kitOf(look: TLook, grown: number): TKit
	local sizes = kits[look]
	if not sizes then
		sizes = {}
		kits[look] = sizes
	end
	local found = sizes[grown]
	if found then return found end
	local middle = Instance.new("Attachment")
	middle.Name = "BoreBursts"
	local host: Part? = nil
	if grown > 1 then
		local across = Tune.RADIUS * grown * 2
		local disc = newPart("BoreBursts", Vector3.new(across, 0.4, across))
		disc.Parent = boreFx.Folder()
		host = disc
	end
	middle.Parent = host or Workspace.Terrain
	local anchor: Instance = host or middle
	local bursts: { [string]: ParticleEmitter } = {}

	local core = newEmitter("Core", Sprites.BLOCK, middle)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	-- A crystal's own light is in it already: half a machine's.
	local heart = if look == CRYSTAL then 0.45 else grown ^ 0.6
	core.Size = numbers({ 0, 15 * heart, 0.4, 8 * heart, 1, 0 })
	core.Color = colors(table.unpack(look.Core))
	core.LightEmission = 1
	core.Brightness = 2
	bursts.Core = core

	local wash = newEmitter("Wash", Sprites.SOFT, middle)
	wash.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wash.SpreadAngle = Vector2.zero
	wash.Speed = NumberRange.new(0.01)
	wash.Lifetime = NumberRange.new(0.3, 0.34)
	wash.Size = numbers({ 0, 20 * grown, 1, 30 * grown })
	wash.Transparency = numbers({ 0, 0.45, 1, 1 })
	wash.Color = ColorSequence.new(look.Light)
	wash.LightEmission = 1
	bursts.Wash = wash

	-- A bigger one's cubes are bigger by less than it is: it is more of them that makes it big.
	local cube = grown ^ 0.4
	for name, size in { SparkBurst = 1, FloorSparks = Tune.FLOOR_SIZE } do
		local sparks = sparksOf(name, anchor, 78, size * cube, look)
		sparks.Speed = NumberRange.new(28, 74)
		sparks.Lifetime = NumberRange.new(0.4, 0.85)
		bursts[name] = sparks
	end
	bursts.EmberBurst = embersOf("EmberBurst", anchor, 65, cube, look)
	bursts.FloorEmbers = embersOf("FloorEmbers", anchor, 65, Tune.FLOOR_SIZE * cube, look)
	local grit = gritOf("GritBurst", anchor, 62)
	grit.Speed = NumberRange.new(12, 36)
	bursts.GritBurst = grit
	bursts.DustBurst = dustOf("DustBurst", anchor, 82, 1.25 * cube)
	bursts.Ring = ringOf("Ring", middle, 27 * grown, 0.55, ColorSequence.new(DUST), 0)
	bursts.RingHot = ringOf("RingHot", middle, 21 * grown, 0.3, colors(table.unpack(look.RingHot)), 1)
	if host then
		for name, emitter in bursts do
			if MIDDLE[name] then continue end
			emitter.Shape = Enum.ParticleEmitterShape.Disc
			emitter.ShapePartial = 0.4
		end
	end

	local made: TKit = { Anchor = middle, Host = host, Bursts = bursts }
	sizes[grown] = made
	return made
end

local function turnedTo(at: Vector3, way: Vector3): CFrame
	return CFrame.new(at) * (if way.Y < 0 then CFrame.Angles(math.pi, 0, 0) else CFrame.identity)
end

-- `layers` thrown at `at` along `way` (up off a floor, down off a roof), in `look`, `grown` times a pod's.
local function emitAll(layers: { [string]: number }, at: Vector3, way: Vector3, look: TLook, grown: number)
	local made = kitOf(look, grown)
	local host, frame = made.Host, turnedTo(at, way)
	if host then
		host.CFrame = frame
	else
		made.Anchor.WorldCFrame = frame
	end
	for name, count in layers do
		-- A square frame wider than a pod's reads as a pane of glass, on a floor or a roof.
		if grown > 1 and (name == "Ring" or name == "RingHot") then continue end
		fxBudget.Emit(made.Bursts[name], if MIDDLE[name] then count else math.round(count * grown), at)
	end
end

local function shedOf(): TShed
	local found = shedKit
	if found then return found end
	local shed = Instance.new("Attachment")
	shed.Name = "BoreShed"
	shed.Parent = Workspace.Terrain
	local crumbs = gritOf("Crumbs", shed, 25)
	crumbs.Speed = NumberRange.new(1, 6)
	crumbs.Lifetime = NumberRange.new(0.8, 1.2)
	local made = { Shed = shed, Crumbs = crumbs, Wisp = dustOf("Wisp", shed, 20, 0.5) }
	shedKit = made
	return made
end

-- A hot hole's own: a wisp out of it at `at` along `way`, and off a roof a few crumbs.
local function shedAt(at: Vector3, way: Vector3)
	local made = shedOf()
	made.Shed.WorldCFrame = turnedTo(at, way)
	if way.Y < 0 then fxBudget.Emit(made.Crumbs, 1, at) end
	fxBudget.Emit(made.Wisp, 1, at)
end

-- ============================== The rock itself

local function studBlock(name: string, size: Vector3): Part
	local part = newPart(name, size)
	part.Transparency = 0
	part.Material = Enum.Material.Plastic
	-- The map's own rock (its studs are a MaterialVariant's; a place without it shows plain plastic).
	part.MaterialVariant = "Studs"
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function chunks(): { BasePart }
	if #chunkTemplates > 0 then return chunkTemplates end
	local sizes =
		{ Vector3.new(0.6, 0.5, 0.6), Vector3.new(1, 0.8, 0.9), Vector3.new(1.5, 1.1, 1.2), Vector3.new(2, 1.4, 1.7) }
	for index, size in sizes do
		chunkTemplates[index] = studBlock(`Chunk{index}`, size)
	end
	return chunkTemplates
end

local function floorSlabs(): { BasePart }
	if #slabTemplates > 0 then return slabTemplates end
	for index, size in { Vector3.new(1.4, 1, 1.4), Vector3.new(2.2, 1.4, 1.8), Vector3.new(3, 1.8, 2.4) } do
		slabTemplates[index] = studBlock(`Slab{index}`, size)
	end
	return slabTemplates
end

-- The colour of the floor under `at`.
function boreFx.FloorColor(at: Vector3): Color3
	local result = sightCast(at + UP * 2, DOWN * 6)
	return if result then result.Instance.Color else ROCK
end

-- `count` chunks of rock in `color` thrown from round `at` (`radius` out) over a floor at `floorY`, off a floor or a roof.
local function throwChunks(at: Vector3, radius: number, way: Vector3, color: Color3?, floorY: number, count: number)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - at).Magnitude else 0
	local lift = if way.Y > 0 then Tune.CHUNK_LIFT else Tune.CHUNK_DROP
	local templates = chunks()
	local rock = color or ROCK
	for _ = 1, thrownPieces.Allowed(pieces, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		-- More small ones than big.
		local index = math.ceil(#templates * random:NextNumber() ^ 1.6)
		thrownPieces.Throw(
			pieces,
			templates[math.max(index, 1)],
			rock:Lerp(BLACK, random:NextNumber(0, 0.3)),
			at + out * radius * random:NextNumber(0.7, 1) + way * 0.6,
			out * random:NextNumber(Tune.CHUNK_OUT.Min, Tune.CHUNK_OUT.Max) + UP * random:NextNumber(lift.Min, lift.Max),
			floorY
		)
	end
end

-- The crust round `runner`'s way in, dropped onto a floor at `floorY`.
local function dropCrust(runner: TRunner, floorY: number)
	for _, block in runner.Crust do
		local part = block.Part
		local out = block.Rest.Position - runner.Roof.Part.Position
		thrownPieces.Throw(
			pieces,
			chunks()[3 + random:NextInteger(0, 1)],
			part.Color,
			part.Position,
			Vector3.new(out.X, 0, out.Z) * random:NextNumber(0.3, 1.1) - UP * random:NextNumber(0, 8),
			floorY
		)
		part:Destroy()
	end
	table.clear(runner.Crust)
end

-- It pushed out of the rock as the point breaks through, then still.
local function stepCrust(runner: TRunner)
	local u = (clock - runner.CrustAt) / Tune.CRUST_OUT
	if #runner.Crust == 0 or u > 1.5 then return end
	local left = 1 - math.clamp(u, 0, 1)
	for _, block in runner.Crust do
		block.Part.CFrame = block.Rest + UP * (2.5 * left * left)
	end
end

-- ============================== What pours off the rock as a body goes through it

local function newCollar(name: string, radius: number, way: Vector3, look: TLook): TCollar
	local part = newPart(name, Vector3.new(radius * 2, 0.4, radius * 2))
	local grown = if way.Y > 0 then Tune.FLOOR_SIZE else 1
	local emitters = {
		Sparks = sparksOf("Sparks", part, 66, grown, look),
		Embers = embersOf("Embers", part, 50, grown, look),
		Grit = gritOf("Grit", part, 40),
		Dust = dustOf("Dust", part, 75, 0.9),
		Streaks = streaksOf(part, 62, way.Y > 0, look),
	}
	for _, emitter in emitters do
		-- The rim of a disc lying on the rock: a Cylinder's axis never runs up (VFX.md 77), so one threw it all from two
		-- ends of a line, half of it into the rock.
		emitter.Shape = Enum.ParticleEmitterShape.Disc
		emitter.ShapePartial = 0.85
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.EmissionDirection = if way.Y > 0 then Enum.NormalId.Top else Enum.NormalId.Bottom
	end
	if way.Y < 0 then
		-- Crumbling before it breaks: straight down off the whole patch.
		for _, made in { gritOf("Trickle", part, 8), dustOf("TrickleDust", part, 40, 0.7) } do
			made.Shape = Enum.ParticleEmitterShape.Box
			made.EmissionDirection = Enum.NormalId.Bottom
			made.Speed = NumberRange.new(1, 7)
			emitters[made.Name] = made
		end
		emitters.Trickle.Lifetime = NumberRange.new(0.9, 1.3)
	end
	part.Parent = boreFx.Folder()
	return { Part = part, Emitters = emitters, Power = 0 }
end

-- One machine's runner, `radius` its cutter's; "Crystal" for `look` where a crystal does the tearing.
function boreFx.NewRunner(radius: number, look: string?): TRunner
	local own = LOOKS[look or "Drill"]
	local grown = grownOf(radius)
	local lamp = newPart("BoreLamp", Vector3.one)
	local light = Instance.new("PointLight")
	light.Color = own.Light
	light.Range = Tune.LIGHT_RANGE * grown
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	light.Parent = lamp
	lamp.Parent = boreFx.Folder()
	return {
		Roof = newCollar("BoreRoof", radius, DOWN, own),
		Floor = newCollar("BoreFloor", radius, UP, own),
		Lamp = lamp,
		Light = light,
		Brightness = 0,
		ChunkAt = 0,
		Crust = {},
		CrustAt = 0,
		Trickle = 0,
		Radius = radius,
		Look = own,
		Grown = grown,
		Top = 0,
		TopAt = -1,
		Pace = 0,
		IsHeld = false,
	}
end

local function rate(emitter: ParticleEmitter, perSecond: number)
	local whole = math.round(perSecond * fxBudget.Scale())
	if emitter.Rate == whole then return end
	emitter.Rate = whole
	emitter.Enabled = whole > 0
end

local function drive(collar: TCollar, power: number, grown: number)
	local stepped = math.round(math.clamp(power, 0, 1) * 5) / 5
	if stepped == collar.Power then return end
	collar.Power = stepped
	local emitters = collar.Emitters
	rate(emitters.Sparks, Tune.SPARK_RATE * grown * stepped)
	rate(emitters.Embers, Tune.EMBER_RATE * grown * stepped)
	rate(emitters.Grit, Tune.GRIT_RATE * grown * stepped)
	rate(emitters.Dust, Tune.DUST_RATE * grown * stepped)
end

local function shine(runner: TRunner, at: Vector3, bright: number)
	local flicker = if bright > 0 then 0.78 + 0.22 * math.noise(math.floor(clock * Tune.FLICKER_HZ) * 0.37, 4.5) else 0
	local written = math.round(bright * flicker * 25) / 25
	if written > 0 and runner.Lamp.Position ~= at then runner.Lamp.CFrame = CFrame.new(at) end
	if written == runner.Brightness then return end
	runner.Brightness = written
	runner.Light.Brightness = written
	runner.Light.Enabled = written > 0
end

-- The roof over `foot` crumbling before it breaks, `share` of the way there (0: not any more).
function boreFx.Crumble(runner: TRunner, roof: Vector3, share: number)
	local stepped = math.round(math.clamp(share, 0, 1) * 5) / 5
	shine(runner, roof - UP * 2.5, Tune.WARM * share * share)
	if stepped == runner.Trickle then return end
	runner.Trickle = stepped
	local collar = runner.Roof
	if stepped > 0 then collar.Part.CFrame = CFrame.new(roof) end
	rate(collar.Emitters.Trickle, Tune.TRICKLE_RATE * runner.Grown * stepped)
	rate(collar.Emitters.TrickleDust, Tune.TRICKLE_DUST * runner.Grown * stepped)
end

local function throwStreaks(collar: TCollar, at: Vector3, count: number)
	collar.Part.CFrame = CFrame.new(at)
	fxBudget.Emit(collar.Emitters.Streaks, count, at)
end

-- Whether the rock gave this frame: its body, its top now at `top`, held and then lurching on.
local function gave(runner: TRunner, top: number): boolean
	local seconds = clock - runner.TopAt
	if seconds <= 0 then return false end
	local speed = (runner.Top - top) / seconds
	runner.Top, runner.TopAt = top, clock
	-- The first it is seen moving.
	if seconds > 0.2 then
		runner.Pace, runner.IsHeld = 0, false
		return false
	end
	if runner.IsHeld then
		runner.Pace = math.min(runner.Pace, speed)
		if speed < Tune.LURCH or speed < runner.Pace * Tune.GIVEN then return false end
		runner.Pace, runner.IsHeld = speed, false
		return true
	end
	runner.Pace = math.max(runner.Pace, speed)
	if speed < runner.Pace * Tune.HELD then
		runner.Pace, runner.IsHeld = speed, true
	end
	return false
end

-- One frame of a body from `tip` up to `top` (heights in the world) over the floor point `foot`, its drill turning at
-- `power`: the rock it goes through at `roofY` (nil: no roof) and at the floor torn all round it.
function boreFx.Grind(
	runner: TRunner,
	foot: Vector3,
	tip: number,
	top: number,
	roofY: number?,
	power: number,
	roofColor: Color3?,
	floorColor: Color3?
)
	stepCrust(runner)
	local inRoof = roofY ~= nil and tip < roofY and top > roofY
	local inFloor = tip < foot.Y and top > foot.Y
	if inRoof and roofY then runner.Roof.Part.CFrame = CFrame.new(foot.X, roofY, foot.Z) end
	if inFloor then runner.Floor.Part.CFrame = CFrame.new(foot) end
	drive(runner.Roof, if inRoof then power else 0, runner.Grown)
	drive(runner.Floor, if inFloor then power else 0, runner.Grown)
	if gave(runner, top) then
		if inRoof and roofY then
			throwStreaks(runner.Roof, Vector3.new(foot.X, roofY, foot.Z), math.round(Tune.GIVE_STREAKS * runner.Grown))
		elseif inFloor then
			throwStreaks(runner.Floor, foot, math.round(Tune.GIVE_STREAKS * runner.Grown))
		end
	end
	local isGrinding = (inRoof or inFloor) and power > 0.15
	if isGrinding then boreHoles.Rub(foot, inRoof) end
	local at = if inRoof and roofY then Vector3.new(foot.X, roofY - 3, foot.Z) else foot + UP * 2.5
	shine(runner, at, if isGrinding then Tune.GLOW * power else 0)
	if not isGrinding or clock < runner.ChunkAt then return end
	runner.ChunkAt = clock + Tune.CHUNK_EVERY / (math.max(power, 0.3) * runner.Grown)
	if inRoof and roofY then
		throwChunks(Vector3.new(foot.X, roofY, foot.Z), runner.Radius, DOWN, roofColor, foot.Y, 1)
	else
		throwChunks(foot, runner.Radius, UP, floorColor, foot.Y, 1)
	end
end

-- Its rock at rest: nothing more pours.
function boreFx.Quiet(runner: TRunner)
	drive(runner.Roof, 0, runner.Grown)
	drive(runner.Floor, 0, runner.Grown)
	boreFx.Crumble(runner, Vector3.zero, 0)
	shine(runner, Vector3.zero, 0)
end

-- Done with: it pours no more, and goes once what it threw has.
function boreFx.FreeRunner(runner: TRunner)
	boreFx.Quiet(runner)
	table.insert(freed, { Runner = runner, At = os.clock() + Tune.FREE_AFTER })
end

local function stepFreed(now: number)
	for index = #freed, 1, -1 do
		local entry = freed[index]
		if now < entry.At then continue end
		table.remove(freed, index)
		for _, collar in { entry.Runner.Roof, entry.Runner.Floor } do
			scaledEmitters.Destroy(particles, collar.Part)
		end
		entry.Runner.Lamp:Destroy()
		for _, block in entry.Runner.Crust do
			block.Part:Destroy()
		end
	end
end

-- ============================== Its moments

-- Its point through the roof at `roof`, over a floor at `floorY`: a burst, and the rock round it pushed out. `isPoint`: a point far
-- ahead of its body, which breaks no hole open yet.
function boreFx.Break(runner: TRunner, roof: Vector3, floorY: number, color: Color3?, isPoint: boolean?)
	emitAll(Tune.BREAK, roof - UP * 0.4, DOWN, runner.Look, runner.Grown)
	throwStreaks(runner.Roof, roof, math.round(Tune.BREAK_STREAKS * runner.Grown))
	throwChunks(roof, runner.Radius * 0.64, DOWN, color, floorY, math.round(Tune.BREAK_CHUNKS * runner.Grown))
	dropCrust(runner, floorY)
	-- A hole there breaks open; plain rock is only pushed out round it.
	if not isPoint and boreHoles.BreakRoof(roof) then return end
	runner.CrustAt = clock
	local rock = color or ROCK
	local count = math.max(math.round(Tune.CRUST * fxBudget.Share()), 6)
	for index = 1, count do
		local part = studBlock("Crust", Vector3.new(2.6, 2, 2) * random:NextNumber(0.75, 1.2))
		part.Color = rock:Lerp(BLACK, random:NextNumber(0.05, 0.3))
		local turn = CFrame.Angles(0, index / count * 2 * math.pi + random:NextNumber(-0.15, 0.15), 0)
		local rest = CFrame.new(roof)
			* turn
			* CFrame.new(0, random:NextNumber(-0.7, 0.1), -runner.Radius * random:NextNumber(0.92, 1.12))
			* CFrame.Angles(random:NextNumber(0.25, 0.7), random:NextNumber(-0.4, 0.4), random:NextNumber(-0.3, 0.3))
		part.CFrame = rest + UP * 2.5
		part.Parent = boreFx.Folder()
		table.insert(runner.Crust, { Part = part, Rest = rest })
	end
end

-- Its body through the roof: what it pushed out of it lets go.
function boreFx.Through(runner: TRunner, floorY: number)
	dropCrust(runner, floorY)
end

-- Its point into the floor at `foot`, where a hole kept there breaks open round it, for what faces
-- `look` to stand in, or to go down (`isLeaving`).
function boreFx.Bite(runner: TRunner, foot: Vector3, color: Color3?, look: Vector3?, isLeaving: boolean?)
	boreHoles.BreakFloor(foot, look, isLeaving == true)
	emitAll(Tune.BITE, foot + UP * 0.4, UP, runner.Look, runner.Grown)
	throwStreaks(runner.Floor, foot, math.round(Tune.BREAK_STREAKS * runner.Grown))
	throwChunks(foot, runner.Radius * 0.32, UP, color, foot.Y, math.round(Tune.BITE_CHUNKS * runner.Grown))
end

-- Its foot down at `foot`, the floor broken round it and standing so for `hold` seconds (Close ends it sooner).
function boreFx.Land(foot: Vector3, radius: number, hold: number, color: Color3?, door: Vector3?)
	local grown = grownOf(radius)
	emitAll(Tune.LAND, foot + UP * 0.4, UP, DRILL, grown)
	throwChunks(foot, radius, UP, color, foot.Y, math.round(Tune.LAND_CHUNKS * grown))
	boreFx.Crater(foot, radius, hold, color, door)
end

-- The floor broken in a ring round `foot`, left whole before its `door` (the way it faces), which people walk out of.
function boreFx.Crater(foot: Vector3, radius: number, hold: number, color: Color3?, door: Vector3?)
	-- A hole has slabs of its own.
	if boreHoles.IsAt(foot) then return end
	local out = radius * Tune.CRATER
	brokenFloor.Crater(slabs, floorSlabs(), foot, (color or ROCK):Lerp(BLACK, 0.12), out, hold, {
		Size = Tune.CRATER_SIZE,
		OpenAt = if door then foot + door * out else nil,
		OpenRadius = Tune.DOOR,
	})
end

-- Its drill coming up to speed under it as it is told to go: grit jumping round its foot.
function boreFx.Start(foot: Vector3)
	emitAll(Tune.START, foot + UP * 0.3, UP, DRILL, 1)
end

-- Its top under `foot`: a last gush, and the hole left open behind it (or, with none kept there, the floor shut over it).
function boreFx.Close(foot: Vector3, radius: number, color: Color3?)
	local grown = grownOf(radius)
	emitAll(Tune.CLOSE, foot + UP * 0.4, UP, DRILL, grown)
	throwChunks(foot, radius * 0.7, UP, color, foot.Y, math.round(Tune.CLOSE_CHUNKS * grown))
	brokenFloor.SinkNear(slabs, foot, radius * Tune.CRATER + 3, Tune.CLOSE_AFTER)
	boreHoles.Leave(foot)
end

-- ============================== A crystal's (VFX.md 123)

local function crystalStreaksOf(isFloor: boolean): TCollar
	local found = crystalStreaks[isFloor]
	if found then return found end
	local across = (if isFloor then Tune.ROOT else Tune.SOCKET) * 2
	local part = newPart("CrystalStreaks", Vector3.new(across, 0.4, across))
	local streaks = streaksOf(part, 62, isFloor, CRYSTAL)
	streaks.Shape = Enum.ParticleEmitterShape.Disc
	streaks.ShapePartial = 0.85
	streaks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	streaks.EmissionDirection = if isFloor then Enum.NormalId.Top else Enum.NormalId.Bottom
	part.Parent = boreFx.Folder()
	local made = { Part = part, Emitters = { Streaks = streaks }, Power = 0 }
	crystalStreaks[isFloor] = made
	return made
end

-- A crystal lets go of the roof at `roof`, over a floor at `floorY`: its Socket opens where it held (boreHoles.Make before).
function boreFx.Tear(roof: Vector3, floorY: number, color: Color3?)
	boreHoles.BreakRoof(roof, "Socket")
	emitAll(Tune.TEAR, roof - UP * 0.4, DOWN, CRYSTAL, 1)
	throwStreaks(crystalStreaksOf(false), roof, Tune.CRYSTAL_STREAKS)
	throwChunks(roof, Tune.SOCKET, DOWN, color, floorY, Tune.TEAR_CHUNKS)
end

-- A giant crystal bursts out of the floor at `foot`: its Root opens round it and stays up while it stands.
function boreFx.Erupt(foot: Vector3, color: Color3?, look: Vector3?)
	boreHoles.BreakFloor(foot, look, true, "Root")
	local grown = grownOf(Tune.ROOT * 1.2)
	emitAll(Tune.ERUPT, foot + UP * 0.4, UP, CRYSTAL, grown)
	throwStreaks(crystalStreaksOf(true), foot, Tune.CRYSTAL_STREAKS)
	throwChunks(foot, Tune.ROOT, UP, color or boreFx.FloorColor(foot), foot.Y, Tune.ERUPT_CHUNKS)
end

-- What is left of it is pulled back down: the pit stands open a moment and its floor falls back in.
function boreFx.Swallow(foot: Vector3, color: Color3?)
	emitAll(Tune.SWALLOW, foot + UP * 0.4, UP, CRYSTAL, grownOf(Tune.ROOT * 1.2))
	throwChunks(foot, Tune.ROOT * 0.7, UP, color or boreFx.FloorColor(foot), foot.Y, Tune.SWALLOW_CHUNKS)
	boreHoles.Leave(foot)
end

-- The broken floor fallen back into the hole at `at`, `reach` across.
local function fillAt(at: Vector3, reach: number, isCrystal: boolean)
	local grown = grownOf(reach)
	emitAll(if isCrystal then Tune.FILL_ROOT else Tune.FILL, at + UP * 0.3, UP, DRILL, grown)
	throwChunks(at, reach, UP, boreFx.FloorColor(at), at.Y, math.round(Tune.FILL_CHUNKS * grown))
	SoundsCore.PlayWorldNamed("Abilities", "PlinthCrumble", at)
end

-- How far down past the floor at `foot` what leaves there goes on being seen.
function boreFx.DeepAt(foot: Vector3): number
	return boreHoles.DeepAt(foot)
end

-- Its bursts on real time while a scene holds the match, or back on the match's.
function boreFx.RunFree(isOn: boolean)
	isFree = isOn
end

-- Once a frame, at `scale` (the match's clock); called again in a frame, it does nothing.
function boreFx.Step(scale: number)
	if isFree then scale = 1 end
	local now = os.clock()
	if lastStepAt < 0 then
		lastStepAt = now
	elseif now - lastStepAt < Tune.TOGETHER then
		return
	end
	clock += math.min(now - lastStepAt, 1 / 20) * scale
	lastStepAt = now
	if #freed > 0 then stepFreed(now) end
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(pieces, scale)
	brokenFloor.Step(slabs, scale)
	boreHoles.Step(clock, shedAt, fillAt)
end

return boreFx
