-- What the Lich's abilities and passive draw with (doomFx, corpseLanceFx, graspFx, doomsdayFx and bonePileFx over
-- this): their kit's bursts, a blow on the floor in the house look (a square ring, cracks of glowing squares, the
-- floor broken up and its bricks and bone thrown, a light), a warning on the floor as the enemies' are (floorWarning),
-- the ray's two Beams, what rides a part, and the class's models as rigs of rigid pieces posed by code (lichRigs). The look is on
-- templates at ReplicatedStorage.Effects.LichFx, a place instance, not Rojo, made by Assets/effects/lich (its
-- README.md); the models are ReplicatedStorage.Models.Lich (Assets/models/Abilities/Lich). A template or a model the
-- place lacks is skipped, so this ships before either is in it.
-- A row's Beams and Attachments are written only when they change, and a sized burst comes from a small set of sizes
-- (kitLayers keeps a copy of a template for every size it is asked for). It draws in the Workspace, or in another world
-- a copy of it is pointed at (SetWorld: a shop show's viewport, which draws the game's own pieces).
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local floorMap = require(script.Parent.floorMap)
local floorWarning = require(script.Parent.floorWarning)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local fxPaint = require(script.Parent.fxPaint)
local kitLayers = require(script.Parent.kitLayers)
local motorParts = require(script.Parent.motorParts)
local paintedShapes = require(script.Parent.paintedShapes)
local thrownPieces = require(script.Parent.thrownPieces)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local lichFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "LichFx"
local UP = Vector3.yAxis

-- The kit's colours (make_lich_effects_rbxmx.py's): white-violet where it is hottest down to night, and the soul's
-- blue the bones burn with.
lichFx.HOT = Color3.fromRGB(246, 240, 255)
lichFx.PALE = Color3.fromRGB(216, 198, 255)
lichFx.VIOLET = Color3.fromRGB(160, 106, 255)
lichFx.DEEP = Color3.fromRGB(98, 50, 204)
lichFx.NIGHT = Color3.fromRGB(44, 18, 98)
lichFx.SOUL_PALE = Color3.fromRGB(216, 238, 255)
lichFx.SOUL = Color3.fromRGB(132, 190, 255)
lichFx.BONE = Color3.fromRGB(232, 220, 190)

-- What one Corpse Lance takes past the floor and bricks every blow of it does, counted in the bench (performance/bench/LOOP.md,
-- 2026-12-30): made by the cast itself they were 190 pieces in the second it lands.
local SHAPES_AHEAD: { [string]: number } = table.freeze({
	VioletSpike5 = 36,
	VioletSpike4 = 8,
	SoulSpike5 = 20,
	SoulSpike4 = 6,
	BoneSpike2 = 6,
	BoneSpike3 = 3,
	BoneSpike4 = 3,
	BoneSpike5 = 3,
})
local SLABS_AHEAD: { [string]: number } = table.freeze({ Chunk01 = 80, Chunk03 = 12, Chunk04 = 10, Chunk05 = 10 })

local Tune = table.freeze({
	-- A blow's burst (the `Slam` template, drawn SLAM_DRAWN studs out at a size of 1), thrown at the nearest of SIZES
	-- in beats (the Double Axe's, VFX.md 68): its first frame's long bars light and dark and its rays; the glow, sparks
	-- that jump and hang, a geyser and a body; the shell, rock and pops; glints, dust and the scorch that stays.
	SLAM_STAGES = {
		{
			At = 0,
			Layers = {
				Core = NumberRange.new(1, 1),
				Slit = NumberRange.new(4, 5),
				DarkSlit = NumberRange.new(1, 2),
				Rays = NumberRange.new(12, 15),
				DarkRays = NumberRange.new(4, 5),
			},
		},
		{
			At = 0.05,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Streaks = NumberRange.new(14, 20),
				Geyser = NumberRange.new(10, 14),
				Molten = NumberRange.new(6, 8),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(12, 16),
				ShellShade = NumberRange.new(5, 7),
				Chips = NumberRange.new(18, 26),
				Pops = NumberRange.new(5, 7),
			},
		},
		{
			At = 0.1,
			Layers = {
				Glints = NumberRange.new(12, 16),
				Puffs = NumberRange.new(8, 11),
				Scorch = NumberRange.new(1, 1),
			},
		},
	},
	SLAM_DRAWN = 7,
	SIZES = { 0.35, 0.5, 0.75, 1, 1.5, 2, 3 },
	-- Its shockwave: the kit's `Ring`, a square baked to RING_DRAWN studs of reach, drawn at RING_STEPS steps of it
	-- (rounded down: a player's blow is never drawn past what it deals) and out to it in about RING_OUT seconds.
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	RING_DRAWN = 7,
	-- The ring leaves RING_AT after the flash, the floor breaks and its bricks leave at FLOOR_AT, DUST_PUFFS puffs of
	-- dust are thrown flat along the floor at DUST_AT, and the ring ends as pixels on its edge at CRUMBS_AT.
	RING_AT = 0.04,
	FLOOR_AT = 0.07,
	DUST_AT = 0.08,
	DUST_PUFFS = 9,
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	CRUMBS_AT = 0.36,
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	RING_STEPS = 8,
	RING_OUT = 0.11,
	-- Its cracks: CRACKS rows of glowing squares (the kit's `Print`, PRINT_QUAD studs across at a size of 1) running
	-- out from CRACK_FROM to CRACK_TO of its crater, bent CRACK_BEND radians at each of CRACK_PIECES pieces, each
	-- laid as the ring passes it. Bursts laid for later (Later) wait in a list of at most LATER, LATER_A_FRAME of them
	-- thrown a frame (a template has 24 copies a frame), none over LATER_RANGE studs from the camera.
	PRINT = { Glow = NumberRange.new(1, 1), Rise = NumberRange.new(0, 1) },
	PRINT_QUAD = 3,
	CRACKS = 5,
	CRACK_FROM = 0.25,
	CRACK_TO = 1.15,
	CRACK_PIECES = 3,
	CRACK_BEND = 0.5,
	CRACK_WIDTH = 1.5,
	LATER = 240,
	LATER_A_FRAME = 18,
	LATER_RANGE = 160,
	-- The floor it breaks: at most SLABS chunks out at once, none for a blow over SLAB_RANGE studs from the camera;
	-- its bricks thrown BRICK_OUT out and BRICK_LIFT up, BRICKS in the air at once at most, and BONES bone chips.
	SLABS = 320,
	SLAB_RANGE = 150,
	BRICKS = 48,
	BONES = 40,
	BRICK_OUT = NumberRange.new(12, 30),
	BRICK_LIFT = NumberRange.new(22, 44),
	-- Its painted shapes (paintedShapes, the kit's `Shapes`), at most SHAPES out at once. A spike is narrow at its foot
	-- and widest a quarter of the way up: SPIKE_BURY of it is in the floor, or it looks set down there; drawn SPIKE_GROW
	-- as big, so about as much of it shows (the Minotaur's numbers: they are its meshes). Bone is no light: drawn at
	-- BONE_LIGHT, born at BONE_FLASH (the soul it bursts out of); violet and soul are, drawn as the Minotaur's embers
	-- are. Below High only the tier's share stands, never under SPIKES_LEAST.
	SHAPES = 220,
	SPIKE_BURY = 0.2,
	SPIKE_GROW = 1.14,
	BONE_LIGHT = 1.25,
	BONE_FLASH = 2.2,
	SPIKES_LEAST = 0.5,
	-- A light: this bright (times its strength), this far, gone in LIGHT_SECONDS, its range growing LIGHT_SPREAD more
	-- as it goes out (a blink read as a cut), LIGHT_UP over where it is asked for; none over LIGHT_REACH studs from the
	-- camera. LIGHTS at once at the most.
	LIGHT_BRIGHTNESS = 0.48,
	LIGHT_RANGE = 34,
	LIGHT_SECONDS = 0.42,
	LIGHT_SPREAD = 0.45,
	LIGHT_UP = 3,
	LIGHT_REACH = 120,
	LIGHTS = 3,
	-- The floor under a point is looked for from this far over it to this far under it.
	FLOOR_LOOK_UP = 5,
	FLOOR_SEARCH = 24,
	FLOOR_COLOR = Color3.fromRGB(200, 190, 170),
	-- A warning on the floor is the enemies' own (floorWarning) in the class's violet, above 1 to brighten a Texture
	-- as their magenta is.
	-- selene: allow(roblox_incorrect_color3_new_bounds)
	ZONE_COLOR = Color3.new(1.05, 0.5, 2),
})

-- A row of Beams end to end on a row of attachments (each Beam from its point to the next).
export type TRow = { Beams: { Beam }, Ends: { Attachment } }

-- A box of emitters riding a part: the emitters by name, and what each is owed (a rate over frames of any length).
-- (`Weld` is nil for a box that stands by itself: Stand.)
export type TRider = { Box: BasePart, Weld: Weld?, Emitters: { [string]: ParticleEmitter }, Owed: { [string]: number } }

-- A bone of a rig as lichRigs lists it: parents first, Parent an index into the list (0 for none), Pivot in the
-- model's studs at rest.
export type TBone = { Name: string, Parent: number, Pivot: Vector3 }

-- One of the class's models as rigid pieces posed by code: a piece a bone (nil for a bone that carries none), where
-- each bone is now (World, written by PoseRig), and how many times the model it is drawn.
export type TRig = {
	Model: Model,
	Bones: { TBone },
	Parts: { BasePart },
	-- Each piece's index among the bones, its size and its pivot in its own space at the model's size.
	Indices: { number },
	Sizes: { Vector3 },
	Pivots: { CFrame },
	-- The pivot's inverse at the size drawn now: a piece is at its bone's frame times this.
	Offsets: { CFrame },
	Frames: { CFrame },
	World: { CFrame },
	Scale: number,
	-- In the world: from its first pose on, so it is never seen where its file left it.
	IsOut: boolean,
}

-- A burst laid for later: thrown at ThrowAt (os.clock).
type TLater =
	{ Name: string, Counts: { [string]: NumberRange }, At: Vector3, Up: Vector3, Size: number, ThrowAt: number }
type TLight = { Holder: Attachment, Light: PointLight, From: number, Peak: number, Seconds: number }

-- The ring's layers too: grown by the square root of its share, as the rest are, a ring drawn at half its reach stood
-- at seven tenths of it, past what is dealt (VFX.md 62).
local kit = kitLayers.New({
	Pool = true,
	Scorch = true,
	Heat = true,
	Under = true,
	Wash = true,
	Shock = true,
	Echo = true,
})
local slabs = brokenFloor.NewPool("LichSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("LichBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local bones = thrownPieces.NewPool("LichBones", Tune.BONES)
local shapes = paintedShapes.NewPool("LichShapes", Tune.SHAPES)
-- What the slabs, the bricks and Floor stand on (sightCast's params): nil for Workspace.Arena (SetFloorParams).
local floorParams: RaycastParams? = nil
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local shards: { BasePart } = {}
local spareRows: { [string]: { TRow } } = {}
local laters: { TLater } = {}
-- Calls still to run, at an os.clock: a blow's floor and bricks, after its flash.
local calls: fxLater.TCalls = {}
local lights: { TLight } = {}
local partsFolder: Folder? = nil
local steppedAt = -1
-- Where it draws: the world its parts are in and moved through, the camera its distances are measured from, and a
-- flat floor at a height in its colour instead of the arena's (nil: the Workspace's own).
local drawnIn = {
	Root = Workspace :: WorldRoot,
	Camera = nil :: Camera?,
	Floor = nil :: number?,
	FloorColor = Tune.FLOOR_COLOR,
}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- What the slabs, the bricks and Floor stand on; nil is Workspace.Arena. The lobby's range names its own hall.
function lichFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
	slabs.Params = params
	bricks.FloorParams = params
	bones.FloorParams = params
end

-- Draws in `root` from now on (a copy of this module required for a show's viewport: its WorldModel), its distances
-- measured from `camera`, standing on a flat floor at `floor` in `floorColor`: no light is made there (a viewport
-- draws none) and its bricks land silent. Never called on the game's own copy.
function lichFx.SetWorld(root: WorldRoot, camera: Camera, floor: number, floorColor: Color3)
	drawnIn.Root, drawnIn.Camera, drawnIn.Floor, drawnIn.FloorColor = root, camera, floor, floorColor
	slabs.Parts.Parent = root
	slabs.FlatFloor = floor
	bricks.Parts.Parent = root
	bricks.FlatFloor = floor
	bones.Parts.Parent = root
	bones.FlatFloor = floor
	shapes.Parts.Parent = root
	bricks.Landed = nil
end

-- The world it draws in (the Workspace, or SetWorld's).
function lichFx.Root(): WorldRoot
	return drawnIn.Root
end

-- Whether it draws in the Workspace (lights, the sky's tint), not a show's viewport.
function lichFx.IsInWorkspace(): boolean
	return drawnIn.Root == Workspace
end

-- Where the camera its distances are measured from is, and what it looks at.
function lichFx.Eye(): Vector3
	return (drawnIn.Camera or Workspace.CurrentCamera).CFrame.Position
end

function lichFx.Focus(): Vector3
	return (drawnIn.Camera or Workspace.CurrentCamera).Focus.Position
end

-- The kit's template `name`, or nil while the place lacks it.
function lichFx.Template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

-- Where this kit's own parts live: outside Workspace.Arena (nothing aims at or lands on them) and outside every
-- character (nothing that copies or cuts up a body finds them).
function lichFx.Folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "LichFx"
	made.Parent = drawnIn.Root
	partsFolder = made
	return made
end

-- The one of SIZES nearest `size`.
function lichFx.Sized(size: number): number
	local best, bestOff = 1, math.huge
	for _, candidate in Tune.SIZES do
		local off = math.abs(candidate - size)
		if off < bestOff then
			best, bestOff = candidate, off
		end
	end
	return best
end

-- Runs `run` (calls of this kit's, for a painted Lich Aura's glide: doomFx) with the copies it hands out in `paint`
-- (nil: as authored). The abilities' never are.
function lichFx.Painted(paint: fxPaint.TPaint?, run: () -> ())
	kitLayers.Painted(kit, paint, run)
end

-- Throws template `name` at `at` (+Y along `up`), each layer as many as `counts` says, grown to `size` (one of SIZES).
-- `isFar`: thrown whatever its distance from the camera (what an ultimate does at the end of a long ray is its point,
-- not a burst at the screen's edge); the tier still thins it.
function lichFx.Burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3?,
	size: number?,
	isFar: boolean?
)
	if not lichFx.Template(name) then return end
	local layers: TLayers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	if not isFar then
		for layer, range in counts do
			emit(layers, layer, roll(range))
		end
		return
	end

	local focus = lichFx.Focus()
	for layer, range in counts do
		local emitter = layers.Emitters[layer]
		if emitter then fxBudget.Emit(emitter, roll(range), focus) end
	end
end

-- The floor under `at` and its colour, or `at` and a plain floor's over none.
function lichFx.Floor(at: Vector3): (Vector3, Color3)
	local flat = drawnIn.Floor
	if flat then return Vector3.new(at.X, flat, at.Z), drawnIn.FloorColor end
	local floor, _, part =
		floorMap.Under(at + UP * Tune.FLOOR_LOOK_UP, Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH, floorParams)
	return floor or at, if part then part.Color else Tune.FLOOR_COLOR
end

-- The first visible part along `direction` from `origin`, among what Floor stands on, and how far it is (nil and the
-- whole length with none).
function lichFx.Sight(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	if drawnIn.Floor then return nil, direction.Magnitude end
	return sightCast(origin, direction, floorParams)
end

-- The kit's parts under folder `name`, in name order, kept in `into` once found (empty while the place lacks them).
local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = lichFx.Template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

-- One chunk of the floor pushed up at `at` after `delay`, its studs turned to `facing`, standing `hold`: `width` of
-- the way from the narrowest chunk to the widest.
function lichFx.PushSlab(at: Vector3, facing: Vector3, width: number, delay: number, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 then return end
	if (at - lichFx.Eye()).Magnitude > Tune.SLAB_RANGE then return end
	local floor, color = lichFx.Floor(at)
	local chunk = chunks[math.clamp(math.round(width * (#chunks - 1)) + 1, 1, #chunks)]
	brokenFloor.Push(slabs, chunk, color, floor, facing, delay, hold)
end

-- The floor broken up in a ring round `at` out to `radius`, of rock `size` big, standing `hold` seconds.
function lichFx.Crater(at: Vector3, radius: number, size: number?, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 then return end
	if (at - lichFx.Eye()).Magnitude > Tune.SLAB_RANGE then return end
	local floor, color = lichFx.Floor(at)
	brokenFloor.Crater(slabs, chunks, floor, color, radius, hold, { Size = size })
end

local function throwOut(
	pool: thrownPieces.TPool,
	thrown: { BasePart },
	color: Color3?,
	at: Vector3,
	count: number,
	way: Vector3?,
	fanDeg: number?,
	strength: number
)
	if #thrown == 0 then return end
	local distance = (at - lichFx.Eye()).Magnitude
	local ahead = way or Vector3.zAxis
	local side = Vector3.new(-ahead.Z, 0, ahead.X)
	local fan = if way then math.rad(fanDeg or 180) else math.pi
	for _ = 1, thrownPieces.Allowed(pool, count, distance) do
		local turn = random:NextNumber(-fan, fan)
		local out = ahead * math.cos(turn) + side * math.sin(turn)
		thrownPieces.Throw(
			pool,
			thrown[random:NextInteger(1, #thrown)],
			color,
			at + out * random:NextNumber(0, 2) + UP * 0.6,
			(
				out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max)
			) * strength,
			at.Y
		)
	end
end

-- One more of what a Corpse Lance takes built, true once it all stands ready.
local function buildShapes(): boolean
	local spikes = motorParts.WantsOf(lichFx.Template("Shapes"), SHAPES_AHEAD)
	local chunks = motorParts.WantsOf(lichFx.Template("Rubble"), SLABS_AHEAD)
	if not spikes or not chunks then return false end
	return motorParts.WarmSet(shapes.Parts, spikes, 1) and motorParts.WarmSet(slabs.Parts, chunks, 1)
end

builtAhead.Add("LichFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end, buildShapes)

-- `count` of the floor's bricks thrown out of `at` (on the floor): all round it, or within `fanDeg` either side of
-- the flat unit `way`.
function lichFx.Bricks(at: Vector3, count: number, way: Vector3?, fanDeg: number?)
	local _, color = lichFx.Floor(at)
	throwOut(bricks, partsOf("Debris", debris), color, at, count, way, fanDeg, 1)
end

-- `count` chips of bone thrown out of `at` over a floor at its height, `strength` times as hard as bricks fly.
function lichFx.Bones(at: Vector3, count: number, way: Vector3?, fanDeg: number?, strength: number?)
	throwOut(bones, partsOf("Bones", shards), nil, at, count, way, fanDeg, strength or 0.6)
end

-- A light that is out, a new one while fewer than LIGHTS are made, or else the one lit longest ago.
local function takeLight(): TLight
	local oldest: TLight? = nil
	for _, light in lights do
		if not light.Light.Enabled then return light end
		if not oldest or light.From < oldest.From then oldest = light end
	end
	if oldest and #lights >= Tune.LIGHTS then return oldest end

	local holder = Instance.new("Attachment")
	holder.Name = "LichLight"
	holder.Parent = Workspace.Terrain
	local made = Instance.new("PointLight")
	made.Shadows = false
	made.Parent = holder
	local light: TLight = { Holder = holder, Light = made, From = 0, Peak = 0, Seconds = Tune.LIGHT_SECONDS }
	lights[#lights + 1] = light
	return light
end

-- A light at `at` in `color` for `seconds` (LIGHT_SECONDS when nil), `strength` of a full blow's.
function lichFx.Flash(at: Vector3, strength: number, color: Color3?, seconds: number?)
	if drawnIn.Root ~= Workspace then return end
	if (at - lichFx.Eye()).Magnitude > Tune.LIGHT_REACH then return end
	local now = os.clock()
	local light = takeLight()
	light.Holder.WorldPosition = at + UP * Tune.LIGHT_UP
	light.Light.Color = color or lichFx.VIOLET
	light.Light.Range = Tune.LIGHT_RANGE
	light.Light.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	light.Light.Enabled = true
	light.From, light.Peak, light.Seconds = now, Tune.LIGHT_BRIGHTNESS * strength, seconds or Tune.LIGHT_SECONDS
end

-- ================================================================ Rows of Beams

-- A spare row of `count` Beams of template `name`, or a new one; nil while the place lacks the template.
function lichFx.TakeRow(name: string, count: number): TRow?
	local spares = spareRows[name .. count]
	local spare = if spares then table.remove(spares) else nil
	if spare then return spare end
	local template = lichFx.Template(name)
	if not template or not template:IsA("Beam") then return nil end

	local ends = table.create(count + 1)
	for index = 1, count + 1 do
		local attachment = Instance.new("Attachment")
		attachment.Parent = Workspace.Terrain
		ends[index] = attachment
	end
	local beams = table.create(count)
	for index = 1, count do
		local beam = template:Clone()
		beam.Attachment0 = ends[index]
		beam.Attachment1 = ends[index + 1]
		beam.Enabled = false
		beam.Parent = Workspace.Terrain
		beams[index] = beam
	end
	return { Beams = beams, Ends = ends }
end

function lichFx.GiveRow(name: string, row: TRow?)
	if not row then return end
	for _, beam in row.Beams do
		beam.Enabled = false
	end
	local key = name .. #row.Beams
	local spares = spareRows[key]
	if not spares then
		spares = {}
		spareRows[key] = spares
	end
	spares[#spares + 1] = row
end

-- A Beam shown from `t0` to `t1` (transparencies along it) in `c0` to `c1`, `w0` to `w1` wide; hidden when both ends
-- are clear.
function lichFx.Paint(beam: Beam, t0: number, t1: number, c0: Color3, c1: Color3, w0: number, w1: number)
	local isShown = t0 < 0.99 or t1 < 0.99
	if beam.Enabled ~= isShown then beam.Enabled = isShown end
	if not isShown then return end
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, t0), NumberSequenceKeypoint.new(1, t1) })
	beam.Color = ColorSequence.new(c0, c1)
	beam.Width0 = w0
	beam.Width1 = w1
end

-- Heat `share` of the way from white-violet to night.
local HEAT = { lichFx.HOT, lichFx.PALE, lichFx.VIOLET, lichFx.DEEP, lichFx.NIGHT }
function lichFx.Heat(share: number): Color3
	local at = math.clamp(share, 0, 1) * (#HEAT - 1)
	local index = math.min(math.floor(at), #HEAT - 2)
	return HEAT[index + 1]:Lerp(HEAT[index + 2], at - index)
end

-- A shockwave on the floor from `at` out to `radius`: the kit's square ring, its pool and its echo.
function lichFx.Shock(at: Vector3, radius: number)
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share <= 0 then return end
	lichFx.Burst("Ring", Tune.RING, at, UP, share)
end

-- Template `name` thrown `delay` seconds from now at `at` (+Y along `up`), grown to `size`. Skipped past LATER or far
-- from the camera.
function lichFx.Later(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	delay: number
)
	if #laters >= Tune.LATER then return end
	if (at - lichFx.Eye()).Magnitude > Tune.LATER_RANGE then return end
	laters[#laters + 1] = { Name = name, Counts = counts, At = at, Up = up, Size = size, ThrowAt = os.clock() + delay }
end

-- One glowing square `size` studs across lying on the floor at `at`, laid `delay` seconds from now.
function lichFx.Print(at: Vector3, size: number, delay: number?)
	lichFx.Later("Print", Tune.PRINT, at, UP, lichFx.Sized(size / Tune.PRINT_QUAD), delay or 0)
end

-- A row of glowing squares `size` studs across lying on the floor from `from` to `to`, one every square's width, laid
-- from `delayFrom` seconds from now at the first to `delayTo` at the last.
function lichFx.Prints(from: Vector3, to: Vector3, size: number, delayFrom: number, delayTo: number)
	local flat = (to - from) * Vector3.new(1, 0, 1)
	local count = math.max(math.floor(flat.Magnitude / size + 0.5), 1)
	for index = 0, count - 1 do
		local share = if count > 1 then index / (count - 1) else 0
		lichFx.Print(from:Lerp(to, share), size, delayFrom + (delayTo - delayFrom) * share)
	end
end

-- Cracks running out from `floor` across a crater `reach` out: rows of glowing squares `width` across, narrowing as
-- they go, bent a little at each piece, each laid as the blow's ring (`radius` out in RING_OUT) passes it.
local function layCracks(floor: Vector3, reach: number, radius: number, width: number)
	local turn = random:NextNumber(0, 2 * math.pi)
	for index = 1, Tune.CRACKS do
		local angle = turn + (index + random:NextNumber(-0.3, 0.3)) / Tune.CRACKS * 2 * math.pi
		local out = reach * Tune.CRACK_FROM
		local last = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out
		for piece = 1, Tune.CRACK_PIECES do
			local inner = out
			angle += random:NextNumber(-Tune.CRACK_BEND, Tune.CRACK_BEND)
			out = reach * (Tune.CRACK_FROM + (Tune.CRACK_TO - Tune.CRACK_FROM) * piece / Tune.CRACK_PIECES)
			local point = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out
			local thin = width * (1 - 0.4 * (piece - 1) / Tune.CRACK_PIECES)
			lichFx.Prints(last, point, thin, inner / radius * Tune.RING_OUT, out / radius * Tune.RING_OUT)
			last = point
		end
	end
end

-- A blow on the floor at `at` reaching `radius`: its burst (the palm's `Slam` at that size), its square ring and its
-- light, with `crater` the floor broken up in a ring that far out with cracks of glowing squares running out of it,
-- and `brickCount` of it thrown.
-- `run` called `delay` seconds from now (os.clock), from the frame's Step.
local function later(delay: number, run: () -> ())
	fxLater.Add(calls, os.clock() + delay, run)
end

-- The blow's dust thrown flat along the floor all round it, and its ring ending as pixels on its square's edge.
local function settle(floor: Vector3, radius: number, size: number)
	for index = 1, Tune.DUST_PUFFS do
		local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0.05, math.sin(angle))
		lichFx.Later("DustFlat", Tune.DUST_FLAT, floor + UP * 0.8, way, size, Tune.DUST_AT)
	end
	local half = radius * 0.7071
	for edge = 0, 3 do
		for step = -1, 1 do
			local along = step * half * 0.62 + random:NextNumber(-0.5, 0.5)
			local offset = if edge == 0
				then Vector3.new(along, 0, half)
				elseif edge == 1 then Vector3.new(along, 0, -half)
				elseif edge == 2 then Vector3.new(half, 0, along)
				else Vector3.new(-half, 0, along)
			lichFx.Later("RingCrumbs", Tune.RING_CRUMBS, floor + offset + UP * 0.3, UP, 1, Tune.CRUMBS_AT)
		end
	end
end

function lichFx.Blow(at: Vector3, radius: number, crater: number?, brickCount: number?)
	local floor = lichFx.Floor(at)
	local strength = math.clamp(radius / Tune.SLAM_DRAWN, 0.5, 1.6)
	local size = lichFx.Sized(radius / Tune.SLAM_DRAWN)
	for _, stage in Tune.SLAM_STAGES do
		if stage.At == 0 then
			lichFx.Burst("Slam", stage.Layers, floor, UP, size)
		else
			lichFx.Later("Slam", stage.Layers, floor, UP, size, stage.At)
		end
	end
	local ringShare = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if ringShare > 0 then
		lichFx.Later("Ring", Tune.RING, floor, UP, ringShare, Tune.RING_AT)
		settle(floor, Tune.RING_DRAWN * ringShare, size)
	end
	lichFx.Flash(floor, strength)
	later(Tune.FLOOR_AT, function()
		if brickCount then lichFx.Bricks(floor, brickCount) end
		if crater then lichFx.Crater(floor, crater, nil, 1.2) end
	end)
	if not crater then return end
	layCracks(floor, crater, radius, Tune.CRACK_WIDTH * strength)
end

-- ================================================================ A warning on the floor

-- A blow's warning on the floor, drawn as an enemy's is (floorWarning, the one warning code: it lands a little big and
-- settles, its outline pulses faster as the blow comes while its fill grows to full, it heats over its last moment,
-- and the blow flashes it white-hot) in the class's violet. A circle round its frame's origin, or a line from it
-- along its +Z.
export type TZone = { Flat: floorWarning.TFlat, Age: number }

-- Seconds a warning's flash lasts as its blow lands.
lichFx.ZONE_FLASH = floorWarning.Look.IMPACT_SECONDS

-- A warning to draw: a line (`isLine`), or a circle of `radius` studs.
function lichFx.NewZone(isLine: boolean, radius: number?): TZone
	local kind = if isLine then ETelegraphs.Line else ETelegraphs.Circle
	return { Flat = floorWarning.NewFlat("LichZone", kind, radius or 0, lichFx.Folder()), Age = 0 }
end

-- The warning `progress` of the way to its blow (0 to 1) with `left` seconds to go, `dt` seconds on: lying in `frame`
-- (flat on the floor: its origin the circle's middle or the line's start, its +Z the line's way), `size` big (the
-- radius, or the length) and `halfWidth` either side of a line.
function lichFx.DrawZone(
	zone: TZone,
	frame: CFrame,
	size: number,
	halfWidth: number,
	progress: number,
	left: number,
	dt: number
)
	zone.Age += dt
	local color = Tune.ZONE_COLOR
	local heat = floorWarning.Heat(left)
	local tint = floorWarning.Pulse(zone.Flat, color, dt, floorWarning.PulseHz(progress), heat)
	floorWarning.DrawFlat(
		zone.Flat,
		frame,
		size,
		halfWidth * 2,
		floorWarning.PopScale(zone.Age),
		tint,
		floorWarning.PopClear(zone.Age),
		math.clamp(progress, 0, 1),
		floorWarning.FillTint(color, heat),
		0
	)
end

-- The warning as its blow lands, `t` of the way through its flash (0 to 1): white-hot, swelling a little, fading.
function lichFx.FlashZone(zone: TZone, frame: CFrame, size: number, halfWidth: number, t: number)
	local swell, tint, clear = floorWarning.Impact(Tune.ZONE_COLOR, math.clamp(t, 0, 1))
	floorWarning.DrawFlat(
		zone.Flat,
		frame,
		size,
		halfWidth * 2,
		swell,
		tint,
		clear,
		1,
		floorWarning.FillTint(tint, 0),
		clear
	)
end

function lichFx.DropZone(zone: TZone)
	floorWarning.FreeFlat(zone.Flat)
end

-- ================================================================ What rides a part

local function scaleEmitter(emitter: ParticleEmitter, scale: number)
	local keys = {}
	for index, key in emitter.Size.Keypoints do
		keys[index] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end
	emitter.Size = NumberSequence.new(keys)
	emitter.Speed = NumberRange.new(emitter.Speed.Min * scale, emitter.Speed.Max * scale)
	emitter.Acceleration *= scale
end

-- Template `name`'s emitters in an unseen box `size` big riding `host` at `offset` (in the host's space), or nil
-- while the place lacks the template. Fed by Feed, let go by Unride. `scale` grows its particles with a host drawn
-- that many times its own size (a worn crown ADJUST sized): each as big, as fast and pulled as hard, so they look
-- the same on it; their lives stay as long.
function lichFx.Ride(name: string, host: BasePart, size: Vector3, offset: CFrame, scale: number?): TRider?
	local template = lichFx.Template(name)
	if not template then return nil end
	local box = Instance.new("Part")
	box.Name = name
	box.Size = size
	box.Transparency = 1
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Massless = true
	local emitters = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		if scale and math.abs(scale - 1) > 1e-3 then scaleEmitter(copy, scale) end
		copy.Parent = box
		emitters[copy.Name] = copy
	end
	local weld = Instance.new("Weld")
	weld.Part0 = host
	weld.Part1 = box
	weld.C0 = offset
	weld.Parent = box
	box.Parent = lichFx.Folder()
	local rider: TRider = { Box = box, Weld = weld, Emitters = emitters, Owed = {} }
	return rider
end

-- Template `name`'s emitters in an unseen box `size` big standing at `at` by itself, moved by whoever made it (its
-- Box's CFrame): what is too big or too far to ride a part (a storm's clouds). nil while the place lacks the template.
function lichFx.Stand(name: string, size: Vector3, at: CFrame): TRider?
	local template = lichFx.Template(name)
	if not template then return nil end
	local box = Instance.new("Part")
	box.Name = name
	box.Size = size
	box.CFrame = at
	box.Anchored = true
	box.Transparency = 1
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	local emitters = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		copy.Parent = box
		emitters[copy.Name] = copy
	end
	box.Parent = lichFx.Folder()
	local rider: TRider = { Box = box, Weld = nil, Emitters = emitters, Owed = {} }
	return rider
end

-- `rate` particles a second of the rider's `layer` over a frame of `dt` seconds, whatever the frame's length.
-- `isScenery`: thrown whatever its distance from the camera (a storm overhead is the sky, not a burst at a screen's
-- edge); the tier still thins it.
function lichFx.Feed(rider: TRider, layer: string, rate: number, dt: number, isScenery: boolean?)
	local emitter = rider.Emitters[layer]
	if not emitter then return end
	local owed = (rider.Owed[layer] or 0) + rate * dt
	local count = math.floor(owed)
	rider.Owed[layer] = owed - count
	if count <= 0 then return end
	local at = if isScenery then lichFx.Focus() else rider.Box.Position
	fxBudget.Emit(emitter, count, at)
end

-- Lets a rider go: what it has thrown lives out its life, then it is gone.
function lichFx.Unride(rider: TRider, linger: number)
	task.delay(linger, rider.Box.Destroy, rider.Box)
end

-- A copy of the kit's Trail `name` between `from` and `to` in `host`'s space, dark until its Enabled is set; nil while
-- the place lacks it. It goes with its host.
function lichFx.Ribbon(name: string, host: BasePart, from: Vector3, to: Vector3): Trail?
	local template = lichFx.Template(name)
	if not template or not template:IsA("Trail") then return nil end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = from, to
	a.Parent, b.Parent = host, host
	local trail = template:Clone()
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Enabled = false
	trail.Parent = a
	return trail
end

-- ================================================================ The models, as rigs of rigid pieces

-- The class's model `name` in the place (a child of ReplicatedStorage.Models.Lich, or of `folder` under it), or nil
-- while the place lacks it.
function lichFx.Model(name: string, folder: string?): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local lich = if models then models:FindFirstChild("Lich") else nil
	local from = if lich and folder then lich:FindFirstChild(folder) else lich
	return if from then from:FindFirstChild(name) else nil
end

-- A copy of the multi-bone model `name` as a rig over `boneList` (lichRigs'), put in the world by its first pose; nil
-- while the place lacks the model. Each piece is named for its bone and carries a `Pivot` Attachment at the bone's
-- pivot, in the model's axes.
function lichFx.NewRig(name: string, boneList: { TBone }, folder: string?): TRig?
	local source = lichFx.Model(name, folder)
	if not source or not source:IsA("Model") then return nil end
	local model = source:Clone()
	local parts, indices, sizes, pivots = {}, {}, {}, {}
	for index, bone in boneList do
		local part = model:FindFirstChild(bone.Name)
		local pivot = if part then part:FindFirstChild("Pivot") else nil
		if not part or not part:IsA("BasePart") or not pivot or not pivot:IsA("Attachment") then continue end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		parts[#parts + 1] = part
		indices[#parts] = index
		sizes[#parts] = part.Size
		pivots[#parts] = pivot.CFrame
	end

	local rig: TRig = {
		Model = model,
		Bones = boneList,
		Parts = parts,
		Indices = indices,
		Sizes = sizes,
		Pivots = pivots,
		Offsets = table.create(#parts, CFrame.identity),
		Frames = table.create(#parts, CFrame.identity),
		World = table.create(#boneList, CFrame.identity),
		Scale = 0,
		IsOut = false,
	}
	return rig
end

-- Poses `rig` at `root` (the model's origin and axes), `scale` times the model, each bone turned by its entry of
-- `turns` (rotations relative to the rest pose, lichRigs' poses; nil for the rest pose). A piece is sized only when
-- the scale changes; all are moved in one call.
function lichFx.PoseRig(rig: TRig, root: CFrame, scale: number, turns: { CFrame }?)
	if scale ~= rig.Scale then
		rig.Scale = scale
		for index, part in rig.Parts do
			local pivot = rig.Pivots[index]
			part.Size = rig.Sizes[index] * scale
			rig.Offsets[index] = (CFrame.new(pivot.Position * scale) * pivot.Rotation):Inverse()
		end
	end

	local world = rig.World
	for index, bone in rig.Bones do
		local parent = bone.Parent
		local turn = if turns then turns[index] else CFrame.identity
		if parent == 0 then
			world[index] = root * CFrame.new(bone.Pivot * scale) * turn
		else
			world[index] = world[parent] * CFrame.new((bone.Pivot - rig.Bones[parent].Pivot) * scale) * turn
		end
	end

	local frames = rig.Frames
	for index, boneIndex in rig.Indices do
		frames[index] = world[boneIndex] * rig.Offsets[index]
	end
	drawnIn.Root:BulkMoveTo(rig.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if not rig.IsOut then
		rig.IsOut = true
		rig.Model.Parent = lichFx.Folder()
	end
end

-- The index of bone `name` in `rig`, or 0.
function lichFx.BoneIndex(rig: TRig, name: string): number
	for index, bone in rig.Bones do
		if bone.Name == name then return index end
	end
	return 0
end

-- The piece of `rig` riding bone `name`, or nil.
function lichFx.Piece(rig: TRig, name: string): BasePart?
	local found = rig.Model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

-- Every piece of `rig` `clear` see-through for this client alone (0 gives each its own look back).
function lichFx.FadeRig(rig: TRig, clear: number)
	for _, part in rig.Parts do
		part.LocalTransparencyModifier = clear
	end
end

function lichFx.DropRig(rig: TRig)
	rig.Model:Destroy()
end

-- ================================================================ Painted shapes

-- Whether solid pieces at `at` are worth their parts: asked once by whoever is about to lay many, before it looks for
-- the floor under each.
function lichFx.IsNear(at: Vector3): boolean
	return (at - lichFx.Eye()).Magnitude <= Tune.SLAB_RANGE
end

-- The share of a move's spikes to stand at this graphics tier.
function lichFx.SpikeShare(): number
	return math.max(fxBudget.Share(), Tune.SPIKES_LEAST)
end

-- The spikes as made (the Minotaur's meshes, ../shaped/minotaur/make_shapes.py): how tall each is. Each is in the
-- kit once a paint (Assets/effects/lich/make_shapes.py: `<paint>Spike<n>`).
local SPIKES = table.freeze({
	{ Index = 1, Tall = 12 },
	{ Index = 2, Tall = 9 },
	{ Index = 3, Tall = 6.5 },
	{ Index = 4, Tall = 4 },
	{ Index = 5, Tall = 2.4 },
})

-- The paints a spike comes in: the Corpse Lance picture's bone lances and the violet and soul light round them.
export type TSpikePaint = "Bone" | "Violet" | "Soul"

-- A painted spike `tall` studs out of the floor at `at` in `paint`, leaning `lean` degrees off upright toward the flat
-- unit `out`, after `delay`, standing `hold` seconds and drawn back over `sink`. Nothing while the kit lacks it.
function lichFx.Spike(
	paint: TSpikePaint,
	at: Vector3,
	out: Vector3,
	lean: number,
	tall: number,
	delay: number,
	hold: number,
	sink: number
)
	local folder = lichFx.Template("Shapes")
	if not folder then return end
	local best = SPIKES[#SPIKES]
	for _, candidate in SPIKES do
		if math.abs(candidate.Tall - tall) < math.abs(best.Tall - tall) then best = candidate end
	end
	local isBone = paint == "Bone"
	local angle = math.rad(lean)
	local up = UP * math.cos(angle) + out * math.sin(angle)
	paintedShapes.Stand(
		shapes,
		folder:FindFirstChild(`{paint}Spike{best.Index}`),
		paintedShapes.Along(at - up * (Tune.SPIKE_BURY * tall), up, random:NextNumber(0, 6)),
		Vector3.one * (Tune.SPIKE_GROW * tall / best.Tall),
		{
			Delay = delay,
			Hold = hold,
			Sink = sink,
			Light = if isBone then Tune.BONE_LIGHT else nil,
			Flash = if isBone then Tune.BONE_FLASH else nil,
		}
	)
end

-- ================================================================ The frame

-- Once a frame, whichever of the kinds calls it first: `timeScale` is the match's (0 holds the broken floor, the
-- bricks and the particles where they are).
function lichFx.Step(timeScale: number)
	local frame = time()
	if frame == steppedAt then return end
	steppedAt = frame

	local now = os.clock()
	kitLayers.SetTimeScale(kit, timeScale)
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	thrownPieces.Step(bones, timeScale)
	paintedShapes.Step(shapes, timeScale)
	for _, light in lights do
		if not light.Light.Enabled then continue end
		local left = 1 - (now - light.From) / light.Seconds
		if left <= 0 then
			light.Light.Enabled = false
		else
			light.Light.Brightness = light.Peak * left * left
			light.Light.Range = Tune.LIGHT_RANGE * (1 + Tune.LIGHT_SPREAD * (1 - left))
		end
	end
	fxLater.Step(calls, now)
	-- Bursts laid for later, a few a frame (a template has so many copies a frame).
	local thrown = 0
	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.ThrowAt then continue end
		if thrown >= Tune.LATER_A_FRAME then break end
		thrown += 1
		laters[index] = laters[#laters]
		laters[#laters] = nil
		lichFx.Burst(due.Name, due.Counts, due.At, due.Up, due.Size)
	end
	kitLayers.EndFrame(kit)
end

return lichFx
