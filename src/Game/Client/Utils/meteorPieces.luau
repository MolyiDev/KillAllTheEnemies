-- The meteor shower's meteors and crystals as drawn (EventsController.Meteor, and `Assets/effects/meteor` films them
-- through this module). A meteor is `meteorShapes`' heart alight in plates of dark rock
-- (ReplicatedStorage.Models.Events.Meteor, Assets/models/Events/Meteor: a Folder a colourway): it tumbles as it falls,
-- its plates opening on a quickening beat, and where it lands they are thrown out along their lines; one that carries a
-- crystal is that crystal's colour, its prisms standing in its breaks. A crystal is one of `meteorLayouts`' clusters of
-- cut prisms on a rock, cloned from ReplicatedStorage.Models.Events.MeteorCrystal (Studio-owned,
-- Assets/models/Events/MeteorCrystal: a Folder a colour, each holding every prism and rock wearing that colour's pixel
-- map, and a Texture `Shine`): it shoots up out of the crater a prism at a time, a shine climbing its facets; a blow
-- flashes and rocks a prism; a step mined throws prisms off tumbling; it glows and shines faster as its fuse runs out
-- and shakes over its last moment, and hums as it stands (meteorFx's twinkles on its faces, a breath on each beat of
-- its shine, light drawn into it). Each thing is a table its owner keeps and steps; nothing here keeps a list of them.
-- Every piece is a loose part (never a Humanoid's or a skinned mesh's), so its appearance's writes are cheap; they are
-- still written only on a step of what they show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GraphicsQualityController =
	require(script.Parent.Parent.Parent.GlobalClient.Controllers.GraphicsQualityController)
local meteorFx = require(script.Parent.meteorFx)
local meteorFacets = require(script.Parent.Parent.Parent.GlobalClient.Utils.meteorFacets)
local meteorLayouts = require(script.Parent.Parent.Parent.GlobalClient.Utils.meteorLayouts)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local meteorShapes = require(script.Parent.Parent.Parent.GlobalClient.Utils.meteorShapes)

local meteorPieces = {}

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local Crystal = meteorFx.CRYSTAL
-- A template folder's colour as the effects draw it (its chips, its light).
local WAY_COLORS: { [string]: Color3 } = table.freeze({
	violet = Crystal.Hue,
	pink = Crystal.Pink,
	cyan = Crystal.Cyan,
	green = Crystal.Green,
	azure = meteorFx.BLUE.Hue,
})
-- A colour with no maps of its own: another's, its appearances tinted (SurfaceAppearance.Color and its glow).
local DYES: { [string]: { Way: string, Tint: Color3 } } =
	table.freeze({ azure = table.freeze({ Way = "cyan", Tint = Color3.fromRGB(112, 138, 255) }) })
local MIDDLES = meteorLayouts.MIDDLES
-- The colourways in the order a meteor's id picks them (paletteOf).
local PALETTES =
	table.freeze({ meteorLayouts.PALETTES.Amethyst, meteorLayouts.PALETTES.Frost, meteorLayouts.PALETTES.Rose })
-- The shine's tile, in pixels a side.
local SHINE_TILE = math.round(1 / meteorLayouts.SHINE_PIXEL.Y)

-- The meteor's layouts by whether they carry a crystal, and the heart's middle off the meteor's.
local PLAIN_SHAPES: { meteorShapes.TLayout } = {}
local CRYSTAL_SHAPES: { meteorShapes.TLayout } = {}
for _, layout in meteorShapes.LAYOUTS do
	table.insert(if layout.HasCrystal then CRYSTAL_SHAPES else PLAIN_SHAPES, layout)
end
local HEART_OFFSET = CFrame.new(meteorShapes.HEART)
local HEART_BACK = HEART_OFFSET:Inverse()
-- A plain meteor's map; one that carries a crystal wears its crystal's main colour.
local FIRE_WAY = "fire"

local Tune = table.freeze({
	-- How big a prism broken short is of what it was (Trim).
	STUMP = 0.18,
	-- A meteor falling: its plates stand out from the heart, wider as it comes (OPEN_GROW of meteorShapes.OPEN at
	-- its landing, on the fall's share squared) and on a beat that quickens from OPEN_BEAT_FROM a second by
	-- OPEN_BEAT_RAMP a second each second (OPEN_BEAT of it at full), each plate its own share of it (PLATE_REACH),
	-- moved a whole pixel of the map at a time (PIXELS a stud). Its heart and seams glow from HEART_REST to HEART_FULL
	-- with the opening, written in steps of HEART_STEP.
	OPEN_GROW = 0.62,
	OPEN_BEAT = 0.2,
	OPEN_BEAT_FROM = 2,
	OPEN_BEAT_RAMP = 8,
	PLATE_REACH = NumberRange.new(0.8, 1.2),
	PIXELS = 8,
	HEART_REST = 1,
	HEART_FULL = 2.6,
	HEART_STEP = 0.2,
	-- Where it lands every plate is thrown out along its own line, flattened (OUT studs a second) and up (LIFT), from
	-- LAND_UP over the floor.
	PLATE_OUT = NumberRange.new(13, 24),
	PLATE_LIFT = NumberRange.new(15, 27),
	LAND_UP = 1.5,

	-- Growing: the rock comes up over ROCK_SECONDS, then each prism, in the layout's order (the tallest first), every
	-- PRISM_DELAY over PRISM_SECONDS on a back-out ease (this much overshoot), stretched STRETCH taller as it shoots and
	-- squashed as it lands (its volume kept), flashing FLASH bright as it breaks the rock's face (u BIRTH).
	ROCK_SECONDS = 0.18,
	ROCK_DROP = 2.6,
	PRISM_DELAY = 0.055,
	PRISM_SECONDS = 0.36,
	OVERSHOOT = 2.4,
	STRETCH = 0.32,
	BIRTH = 0.3,
	-- Pushed out of its rock (Push): the rock wakes over WAKE_SECONDS, trembling WAKE_SHAKE, and lights; then each prism,
	-- the shortest first and the tallest last, PUSH_DELAY apart, slides out of its own socket along its own lean, a stud
	-- of it every PUSH_A_STUD on top of PUSH_SECONDS, in two shoves: PUSH_FIRST of the way in the first PUSH_SPLIT of
	-- its time, held by the rock, then the rest, slowing to its stand. It never passes it: past it its foot would leave
	-- the rock. Each shove kicks the rock back PUSH_KICK studs and lights the prism PUSH_FLASH.
	WAKE_SECONDS = 0.45,
	WAKE_SHAKE = 0.07,
	PUSH_DELAY = 0.11,
	PUSH_SECONDS = 0.42,
	PUSH_A_STUD = 0.055,
	PUSH_FIRST = 0.36,
	PUSH_SPLIT = 0.36,
	-- Its tip waits this far under its foot's place (studs at the shower's size).
	PUSH_UNDER = 0.6,
	PUSH_KICK = 0.12,
	PUSH_FLASH = 0.55,
	-- One that bursts out of the floor (Drive) has no rock standing there: it comes up with it over DRIVE_ROCK seconds, and
	-- its first prism with that.
	DRIVE_ROCK = 0.2,
	DRIVE_FROM = 0.07,
	-- A blow jolts it this far (studs, along the blow), easing back at JOLT_DECAY; the prism it lands on rocks back
	-- from it on a spring (WOBBLE radians a blow at most WOBBLE_MAX, its stiffness and damping) and flashes, its
	-- neighbours NEIGHBOUR_FLASH of that; a flash fades at FLASH_DECAY.
	JOLT = 0.14,
	JOLT_MAX = 0.4,
	JOLT_DECAY = 14,
	WOBBLE = 2.6,
	WOBBLE_MAX = 0.22,
	WOBBLE_STIFF = 420,
	WOBBLE_DAMP = 11,
	NEIGHBOUR_FLASH = 0.3,
	FLASH_DECAY = 13,
	-- A prism thrown off: OUT studs a second away from the middle and LIFT up, under GRAVITY, tumbling at SPIN radians
	-- a second, shrinking away over FLY_SECONDS (the last FLY_SHRINK of it) to glints. A shatter throws them SHATTER
	-- times as hard and as fast.
	OUT = 9,
	LIFT = 17,
	GRAVITY = 62,
	SPIN = 11,
	FLY_SECONDS = 0.62,
	FLY_SHRINK = 0.55,
	SHATTER = 1.55,
	-- Its glow (the appearance's EmissiveStrength) at rest and at its fuse's end, a flash's on top, the rock's own,
	-- written in steps of GLOW_STEP.
	GLOW_REST = 0.9,
	GLOW_FULL = 2.4,
	FLASH = 3.2,
	ROCK_REST = 1,
	ROCK_FULL = 2.2,
	GLOW_STEP = 0.1,
	-- Its shine: SHINE_SPEED pixels of the tile a second, SHINE_FAST times that more at its fuse's end, on a shell
	-- SHELL_PAD studs wider than its prism every way, on these faces of it.
	SHINE_SPEED = 30,
	SHINE_FAST = 2,
	-- It climbs only this near the camera (studs for each size it is drawn at, times the graphics Scale: past it a
	-- pixel of the shine is less than one of the screen's), and below the High tier SHINE_LEAP pixels at a time: it is
	-- ~35 Textures written a crystal.
	SHINE_SEEN = 140,
	SHINE_LEAP = 3,
	-- Where it stands still, its surfaces are only looked over once in this many pixels: which of them face the camera,
	-- and whether it is past SHINE_SEEN at full graphics, where none is drawn (two pictures with and without were alike).
	SHINE_FAR_EVERY = 5,
	-- What is in the camera's view: within VIEW_CONE of where it looks (a cosine) and VIEW_FAR of it (the tutorial's
	-- scenes in space look from far off), or nearer than VIEW_BESIDE for each size it is drawn at. One at rest out of
	-- it is not stepped at all: the tutorial stands 50, and they were 80% of what its code cost.
	VIEW_CONE = 0.4,
	VIEW_BESIDE = 20,
	VIEW_FAR = 600,
	-- Nearer the eye than the player's body by NEAR_RAMP studs or more it is NEAR_MOST see-through, going there and back
	-- over NEAR_SECONDS in NEAR_STEPS (each is some fifty writes a crystal).
	NEAR_RAMP = 4,
	NEAR_MOST = 0.8,
	NEAR_SECONDS = 0.2,
	NEAR_STEPS = 6,
	SHELL_PAD = 0.05,
	-- Its bars' colour (shineColorOf).
	SHINE_BRIGHT = 2.4,
	SHINE_TINT = 0.3,
	-- Its shine over its fuse: the beat runs BEAT_FROM to BEAT_TO a second, faster on the fuse squared; the glow climbs
	-- from GLOW_FROM on the fuse to the power GLOW_CURVE, beating by BEAT_DEPTH of it. Over its last WARN seconds it
	-- flashes at FLASH_HZ and shakes up to SHAKE studs. The light runs LIGHT_REST to LIGHT_FULL (a glow that stays:
	-- VFX.md 86's 0.35 at most).
	BEAT_FROM = 0.5,
	BEAT_TO = 7,
	GLOW_FROM = 0.12,
	GLOW_CURVE = 1.6,
	BEAT_DEPTH = 0.45,
	WARN = 2,
	FLASH_HZ = 11,
	SHAKE = 0.28,
	LIGHT_REST = 0.12,
	LIGHT_FULL = 0.35,
	-- Its middle stands this far over its feet (what bursts out of it bursts from there).
	MIDDLE_UP = 4,
	-- Its hum: a twinkle on a standing prism's face every TWINKLE_EVERY seconds at its fuse's start, TWINKLE_FAST at
	-- its end, and BEAT_TWINKLES more with a breath (HUM_UP over its middle, the cluster's own middle) on each beat of
	-- its shine until its last moment (WARN), when its light rushes in instead. A twinkle sits TWINKLE_SPAN up its
	-- prism, on the face toward the camera, the prism narrowing by TWINKLE_TAPER of its width to its tip.
	TWINKLE_EVERY = 0.3,
	TWINKLE_FAST = 0.07,
	BEAT_TWINKLES = 2,
	TWINKLE_SPAN = NumberRange.new(0.25, 0.88),
	TWINKLE_TAPER = 0.6,
	HUM_UP = 0,
	-- What its rock is darkened to with nothing alight in it.
	SPENT = Color3.fromRGB(96, 98, 112),
	-- Falling off a ceiling, its prisms turn this far together (radians) by the floor.
	FALL_TURN = 1.1,
	-- Sinking at its end: this far down over this long.
	SINK_DEPTH = 9,
	SINK_SECONDS = 0.8,
})

meteorPieces.WARN = Tune.WARN

export type TRock = {
	Model: Model,
	-- Its heart, the one part placed: every plate rides it on a Motor6D, every prism on a Weld.
	Root: BasePart,
	-- Its free list (its layout and colourway), and its colourway's colour (nil for fire: its sparks and light).
	Key: string,
	Color: Color3?,
	-- Its plates: each one's joint, line out of the heart, share of the opening, the pixels it stands out
	-- (last written; nil to write it next) and the template it is thrown as.
	Joints: { Motor6D },
	Lines: { Vector3 },
	Reach: { number },
	Pixels: { number? },
	Templates: { BasePart },
	-- Every appearance whose glow beats, and the glow last written.
	Surfaces: { SurfaceAppearance },
	Glow: number,
	-- It tumbles about this axis at this rate (radians a second).
	Axis: Vector3,
	Spin: number,
	-- How many times its own size it is drawn (1 but for a scene's GrowRock).
	Scale: number,
}

local random = Random.new()
-- Meteors whose fall is done, out of sight under the map, kept by their layout and colourway.
local freeRocks: { [string]: { TRock } } = {}
-- Where a piece waits out of sight.
local HIDDEN = CFrame.new(0, -500, 0)

-- A glowing block standing in for a mesh in a place without the templates.
local function standIn(size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- 0 to 1 with an overshoot past 1 on the way (a back-out ease).
local function backOut(u: number): number
	local k = Tune.OVERSHOOT
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end

-- ReplicatedStorage.Models.Events[name] (Studio-owned, Assets/models/Events: a Folder a colour of MeshParts), or nil
-- in a place without it.
local eventModels: { [string]: Instance } = {}
-- Names looked for and not found (warned once).
local missingModels: { [string]: boolean } = {}
local function eventModel(name: string): Instance?
	local known = eventModels[name]
	if known then return known end
	if missingModels[name] then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local model = if events then events:FindFirstChild(name) else nil
	if not model then
		missingModels[name] = true
		warn(`meteorPieces: no ReplicatedStorage.Models.Events.{name}, drawn as plain blocks`)
		return nil
	end
	eventModels[name] = model
	return model
end

-- The template of mesh `name` in colour `way` of event model `model`, or nil.
local function templateOf(model: string, way: string, name: string): BasePart?
	local root = eventModel(model)
	local folder = if root then root:FindFirstChild(way) else nil
	local template = if folder then folder:FindFirstChild(name) else nil
	return if template and template:IsA("BasePart") then template else nil
end

-- A copy of the crystal's mesh `name` in colour `way`, or a plain block where the place has no templates.
local function pieceOf(way: string, name: string): BasePart
	local dye = DYES[way]
	local template = templateOf("MeteorCrystal", if dye then dye.Way else way, name)
	if template then
		local piece = template:Clone()
		local surface = if dye then piece:FindFirstChildOfClass("SurfaceAppearance") else nil
		if dye and surface then
			surface.Color = dye.Tint
			surface.EmissiveTint = dye.Tint
		end
		return piece
	end
	return standIn(Vector3.new(1, 3, 1), WAY_COLORS[way] or WHITE)
end

-- The crystal colourway a meteor's id picks: its crystal's and, when it carries one, its own.
local function paletteOf(meteorId: number): { string }
	return PALETTES[(meteorId // #meteorLayouts.LAYOUTS) % #PALETTES + 1]
end

-- ============================== A meteor

-- A new meteor of `layout` in colourway `way` (its prisms in `palette`'s colours) in `parent`, out of sight: its heart
-- the root, each plate on a Motor6D to it (opened through its Transform), each prism on a Weld.
local function newRock(
	layout: meteorShapes.TLayout,
	way: string,
	palette: { string }?,
	key: string,
	parent: Instance
): TRock
	local model = Instance.new("Model")
	model.Name = `Meteor{layout.Name}`
	local heartTemplate = templateOf("Meteor", way, "Heart")
	local root: BasePart = if heartTemplate
		then heartTemplate:Clone()
		else standIn(Vector3.new(3.4, 3.4, 3.4), meteorFx.FIRE.Hue)
	root.Name = "Heart"
	root.Anchored = true
	root.CFrame = HIDDEN
	root.Parent = model

	local surfaces: { SurfaceAppearance } = {}
	local surface = root:FindFirstChildOfClass("SurfaceAppearance")
	if surface then table.insert(surfaces, surface) end
	local joints, lines, reach, pixels, templates = {}, {}, {}, {}, {}
	for _, index in layout.Plates do
		local plate = meteorShapes.PLATES[index]
		local template = templateOf("Meteor", way, plate.Name)
		if not template then continue end
		local part = template:Clone()
		part.Anchored = false
		local joint = Instance.new("Motor6D")
		joint.Part0, joint.Part1 = root, part
		joint.C0 = CFrame.new(plate.Middle - meteorShapes.HEART)
		joint.Parent = part
		part.Parent = model
		local plateSurface = part:FindFirstChildOfClass("SurfaceAppearance")
		if plateSurface then table.insert(surfaces, plateSurface) end
		table.insert(joints, joint)
		table.insert(lines, plate.Line)
		table.insert(reach, random:NextNumber(Tune.PLATE_REACH.Min, Tune.PLATE_REACH.Max))
		table.insert(templates, template)
	end
	if palette then
		for _, prism in layout.Prisms do
			local part = pieceOf(palette[prism.Colour], prism.Kind)
			part.Anchored = false
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = root, part
			weld.C0 = CFrame.new(-meteorShapes.HEART)
				* prism.Foot
				* CFrame.new(MIDDLES[prism.Kind] or Vector3.new(0, part.Size.Y / 2, 0))
			weld.Parent = part
			part.Parent = model
		end
	end
	model.Parent = parent

	local axis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	return {
		Model = model,
		Root = root,
		Key = key,
		Color = if way == FIRE_WAY then nil else WAY_COLORS[way],
		Joints = joints,
		Lines = lines,
		Reach = reach,
		Pixels = pixels,
		Templates = templates,
		Surfaces = surfaces,
		Glow = -1,
		Axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis,
		Spin = random:NextNumber(7, 11),
		Scale = 1,
	}
end

-- Meteor `meteorId` (carrying a crystal with `hasCrystal`): one freed before, or a new one in `parent`. A plain one is
-- fire; one that carries a crystal is the colourway its crystal will be (NewCrystal picks it from the same id), with
-- that crystal's prisms standing in its breaks. `paletteName` (a meteorLayouts.PALETTES key) takes a colourway no
-- shower picks: the tutorial's meteor, in the T-Rex's green (Venom).
function meteorPieces.TakeRock(meteorId: number, hasCrystal: boolean, parent: Instance, paletteName: string?): TRock
	local shapes = if hasCrystal then CRYSTAL_SHAPES else PLAIN_SHAPES
	local layout = shapes[meteorId % #shapes + 1]
	local named = if paletteName then meteorLayouts.PALETTES[paletteName] else nil
	local palette = if not hasCrystal then nil elseif named then named else paletteOf(meteorId)
	local way = if palette then palette[1] else FIRE_WAY
	local key = `{layout.Name}/{way}`
	local free = freeRocks[key]
	local rock = if free then table.remove(free) else nil
	if rock then return rock end
	return newRock(layout, way, palette, key, parent)
end

-- Drawn `scale` times its own size from here on (a scene's one giant meteor): its plates, prisms and joints grown
-- with it, its opening too (PlaceRock). Never freed after: FreeRock destroys it, so no shower draws it grown.
function meteorPieces.GrowRock(rock: TRock, scale: number)
	rock.Model:ScaleTo(scale)
	rock.Scale = scale
	table.clear(rock.Pixels)
end

-- Done with (it landed, or burned up): out of sight, kept for the next meteor. Its plates are shut by its next
-- PlaceRock, which writes every joint again (none is written while it is hidden).
function meteorPieces.FreeRock(rock: TRock)
	if rock.Scale ~= 1 then
		rock.Model:Destroy()
		return
	end
	rock.Root.CFrame = HIDDEN
	table.clear(rock.Pixels)
	local free = freeRocks[rock.Key]
	if not free then
		free = {}
		freeRocks[rock.Key] = free
	end
	table.insert(free, rock)
end

-- Where it is at `at`, tumbling with `clock`, `fallen` seconds after it was let go and `share` of its fall done: its
-- plates stand out on a quickening beat, wider as it comes, its heart glowing with them.
function meteorPieces.PlaceRock(rock: TRock, at: Vector3, clock: number, fallen: number, share: number)
	local scale = rock.Scale
	local heart = if scale == 1 then HEART_OFFSET else CFrame.new(meteorShapes.HEART * scale)
	rock.Root.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(rock.Axis, rock.Spin * clock) * heart

	local beat = 0.5
		+ 0.5 * math.sin(2 * math.pi * (Tune.OPEN_BEAT_FROM * fallen + 0.5 * Tune.OPEN_BEAT_RAMP * fallen * fallen))
	local open = Tune.OPEN_GROW * share * share + Tune.OPEN_BEAT * share * beat
	local reach = meteorShapes.OPEN * Tune.PIXELS * open
	local pixels, reaches, lines = rock.Pixels, rock.Reach, rock.Lines
	for i, joint in rock.Joints do
		local pixel = math.round(reach * reaches[i])
		if pixel == pixels[i] then continue end
		pixels[i] = pixel
		joint.Transform = CFrame.new(lines[i] * (pixel * scale / Tune.PIXELS))
	end

	-- HEART_FULL at its widest (both parts of the opening at full).
	local wide = open / (Tune.OPEN_GROW + Tune.OPEN_BEAT)
	local step = Tune.HEART_STEP
	local glow = math.round((Tune.HEART_REST + (Tune.HEART_FULL - Tune.HEART_REST) * wide) / step) * step
	if glow == rock.Glow then return end
	rock.Glow = glow
	for _, surface in rock.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- Down at `feet` over a floor at its height: every plate thrown out along its own line from the blow,
-- tumbling, glowing side and all (FreeRock it after).
function meteorPieces.BreakRock(rock: TRock, feet: Vector3)
	local root = rock.Root.CFrame
	local heart = feet + UP * Tune.LAND_UP
	local middle = (root * HEART_BACK).Position
	for i, joint in rock.Joints do
		local at = (root * joint.C0 * joint.Transform).Position - middle + heart
		local line = root:VectorToWorldSpace(rock.Lines[i])
		local flat = Vector3.new(line.X, 0, line.Z)
		if flat.Magnitude < 0.2 then
			local yaw = random:NextNumber(0, 2 * math.pi)
			flat = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
		end
		local velocity = flat.Unit * random:NextNumber(Tune.PLATE_OUT.Min, Tune.PLATE_OUT.Max)
			+ UP * random:NextNumber(Tune.PLATE_LIFT.Min, Tune.PLATE_LIFT.Max)
		meteorFx.ThrowPlate(rock.Templates[i], at, velocity, feet.Y)
	end
end

-- ============================== A crystal

type TPrism = {
	Spec: meteorLayouts.TPrism,
	Part: BasePart,
	Surface: SurfaceAppearance?,
	-- Its shine: a see-through copy of it a hair wider, the tile on its sides and top, and where its bars start.
	Shell: BasePart?,
	Skin: { Texture },
	-- Which way the surfaces under each of Skin look, and the prism's middle, both about the crystal's feet before its turn.
	Facets: { { Vector3 } },
	-- Those of Skin put out for looking away from the camera: unseen either way, each was a draw of its own.
	Away: { [number]: boolean },
	Heart: Vector3,
	ShinePhase: number,
	Color: Color3,
	-- Its foot's frame about the crystal's feet (before the crystal's turn), and its middle off its foot.
	Foot: CFrame,
	Middle: Vector3,
	-- Its size at rest (and how tall it stands), and the stretch last written (1 at rest).
	Size: Vector3,
	Height: number,
	Stretch: number,
	IsOn: boolean,
	-- A blow's flash on it (0 to 1, fading), and its glow last written.
	Flash: number,
	Glow: number,
	-- Its wobble from a blow: a turn about its foot (axis times radians, in the world) and how fast it turns.
	Tilt: Vector3,
	TiltSpeed: Vector3,
	-- Thrown off: the clock it left at, its frame then, its velocity, and its tumble; nil while it stands.
	FlyFrom: number?,
	FlyStart: CFrame,
	FlyVelocity: Vector3,
	FlyAxis: Vector3,
	FlySpin: number,
	-- Shoves of its pushing already felt (0 to 2).
	Shoves: number,
}

export type TCrystal = {
	InstanceId: number,
	Feet: Vector3,
	Turn: CFrame,
	-- The way it grows: up, or out of the wall or the ceiling it is on (its Turn's).
	Up: Vector3,
	-- How many times the shower's own size it is drawn (1 for the shower's).
	Scale: number,
	MaxHealth: number,
	Health: number,
	Stage: number,
	Model: Model,
	Rock: BasePart,
	RockSurface: SurfaceAppearance?,
	RockMiddle: Vector3,
	RockGlow: number,
	Prisms: { TPrism },
	Light: PointLight,
	-- Its main colour, its hum, its next twinkle (its clock) and the last beat of its shine counted (nil until read).
	Tint: Color3,
	Hum: meteorFx.THum,
	NextTwinkleAt: number,
	Beat: number?,
	-- The clock its growing started at; nil once grown.
	GrownFrom: number?,
	-- It is pushed out of its rock (Push) and what each shove of a prism calls: (its socket, the way it comes, its colour,
	-- whether it is the last shove of all); nil when it shoots up (Grow).
	Pushed: ((at: Vector3, way: Vector3, color: Color3, isLast: boolean) -> ())?,
	-- How many times faster than a Push it comes, and whether it bursts out of the floor (Drive).
	Pace: number,
	IsDriven: boolean,
	Jolt: Vector3,
	-- Its shine: the beat's phase, the fuse's glow (0 to 1), how hard it shakes, the tile's place in pixels and the
	-- pixel last written.
	Phase: number,
	Fuse: number,
	Shake: number,
	ShineAt: number,
	ShinePixel: number,
	IsShineStill: boolean,
	-- The prism the last blow rocked (0: none yet).
	LastStruck: number,
	-- Sinking at its end: the clock it started; nil while it stands.
	SinkFrom: number?,
	-- Come loose of the rock it hangs from (Loosen): the clock it lets go at, how far it falls and over how long, and the
	-- axis it turns about as it does; nil while it holds.
	Fall: { From: number, By: Vector3, Seconds: number, Axis: Vector3 }?,
	IsAwake: boolean,
	-- Stood as built through its last step with no flash left on it, so all its prisms glow alike: that glow as last written.
	IsCalm: boolean,
	CalmGlow: number,
	-- At rest out of the camera's view, or under the floor, and so not stepped.
	IsAsleep: boolean,
	-- Shattered with its rock left standing dull (Spend): no hum, no light.
	IsSpent: boolean,
	-- How far its rock is lit again as it is pushed (Push), as last written.
	Woken: number,
	-- How see-through it is for standing between the eye and the player's body, and as last written.
	Fade: number,
	Faded: number,
	-- Its light stands steady: no beat, and its shine lies where it is (a map's crystals, which stand by the dozen).
	IsSteady: boolean,
}

-- The faces of a prism's shell the shine is laid on: every side and the top (its crown's facets look up).
local SHINE_FACES = table.freeze({
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
	Enum.NormalId.Top,
})
-- Shell templates by colour, then prism; and a pixel of the shine's tile in studs (read off its Texture).
local shells: { [string]: { [string]: BasePart } } = {}
local shineTexelStuds = 0

-- The colour a shine is drawn in on a prism of colour `way`: light, not paint (lit by the scene a white Texture reads
-- grey), so SHINE_BRIGHT times over white (a Texture's Color3 past 1 brightens it), SHINE_TINT of the way to `way`.
local function shineColorOf(way: string): Color3
	local tint = WHITE:Lerp(WAY_COLORS[way] or WHITE, Tune.SHINE_TINT)
	local bright = Tune.SHINE_BRIGHT
	-- selene: allow(roblox_incorrect_color3_new_bounds)
	return Color3.new(tint.R * bright, tint.G * bright, tint.B * bright)
end

-- A shine's shell for prism `kind` of colour `way` (sized `size`), its Textures added to `skin`, or nil in a place
-- without the templates. `facets` gets, for each of them, which way the surfaces under it look (meteorFacets), turned as
-- `foot`. The shell is the prism's mesh with no appearance, drawn see-through, so only its Textures
-- show: a Decal moved by UVOffset on the prism itself drew no shine in the game (2026-12-10), and a Texture on a
-- mesh is laid face by face.
local function shellOf(
	way: string,
	kind: string,
	size: Vector3,
	foot: CFrame,
	skin: { Texture },
	facets: { { Vector3 } }
): BasePart?
	local found = eventModel("MeteorCrystal")
	if not found then return nil end
	local byKind = shells[way]
	if not byKind then
		byKind = {}
		shells[way] = byKind
	end
	local template = byKind[kind]
	if not template then
		local tile = found:FindFirstChild("Shine")
		local dye = DYES[way]
		local folder = found:FindFirstChild(if dye then dye.Way else way)
		local mesh = if folder then folder:FindFirstChild(kind) else nil
		if not tile or not tile:IsA("Texture") or not mesh or not mesh:IsA("BasePart") then return nil end
		shineTexelStuds = tile.StudsPerTileV / SHINE_TILE
		local made = mesh:Clone()
		for _, child in made:GetChildren() do
			child:Destroy()
		end
		made.Name = "Shine"
		made.Transparency = 1
		local color = shineColorOf(way)
		for _, face in SHINE_FACES do
			-- No surface looks that way (half a Blade's): its Texture would draw nothing, and be written all the same.
			if not meteorFacets[kind][face.Name] then continue end
			local texture = tile:Clone()
			texture.Face = face
			texture.Color3 = color
			texture.Parent = made
		end
		byKind[kind] = made
		template = made
	end

	local shell = template:Clone()
	shell.Size = size + Vector3.one * (2 * Tune.SHELL_PAD)
	for _, child in shell:GetChildren() do
		if not child:IsA("Texture") then continue end
		local turned = {}
		for _, normal in meteorFacets[kind][child.Face.Name] do
			table.insert(turned, foot:VectorToWorldSpace(normal))
		end
		table.insert(skin, child)
		table.insert(facets, turned)
	end

	return shell
end

-- Body `instanceId`'s crystal at `feet` turned `turn`, of `maxHealth`, out of sight under the floor until it grows
-- (Grow) or is shown (Show). Its layout and colourway follow the id of meteor `meteorId` it came on, so every player
-- sees the same one and the meteor (TakeRock) wore its colour. Its owner parents its Model. `scale` grows it (a
-- mission's giant crystal), 1 without. `turn` may lay it on a wall or a ceiling. `paletteName`: a colourway no shower picks
-- (a meteorLayouts.PALETTES key).
function meteorPieces.NewCrystal(
	instanceId: number,
	meteorId: number,
	feet: Vector3,
	turn: CFrame,
	maxHealth: number,
	scale: number?,
	paletteName: string?
): TCrystal
	local grown = scale or 1
	local layouts = meteorLayouts.LAYOUTS
	local layout = layouts[meteorId % #layouts + 1]
	local named = if paletteName then meteorLayouts.PALETTES[paletteName] else nil
	local palette = named or paletteOf(meteorId)

	local model = Instance.new("Model")
	model.Name = `MeteorCrystal{instanceId}`
	local up = turn.UpVector
	local hidden = CFrame.new(feet - up * 30 * grown)

	local rock = pieceOf(palette[1], layout.Rock)
	if grown ~= 1 then
		rock.Size *= grown
	end
	rock.CFrame = hidden
	rock.Parent = model

	local prisms: { TPrism } = table.create(#layout.Prisms)
	for i, prismSpec in layout.Prisms do
		local way = palette[prismSpec.Colour]
		local part = pieceOf(way, prismSpec.Kind)
		part.Name = `Prism{i}`
		if grown ~= 1 then
			part.Size *= grown
		end
		part.CFrame = hidden
		part.Parent = model
		local skin: { Texture }, facets: { { Vector3 } } = {}, {}
		local shell = shellOf(way, prismSpec.Kind, part.Size, prismSpec.Foot, skin, facets)
		if shell then
			shell.CFrame = hidden
			shell.Parent = model
		end
		local foot = prismSpec.Foot.Rotation + prismSpec.Foot.Position * grown
		local middle = (MIDDLES[prismSpec.Kind] or Vector3.new(0, prismSpec.Height / 2, 0)) * grown
		prisms[i] = {
			Spec = prismSpec,
			Part = part,
			Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
			Shell = shell,
			Skin = skin,
			Facets = facets,
			Away = {},
			Heart = foot * middle,
			ShinePhase = random:NextInteger(0, SHINE_TILE - 1),
			Color = WAY_COLORS[way],
			Foot = foot,
			Middle = middle,
			Size = part.Size,
			Height = prismSpec.Height * grown,
			Stretch = 1,
			IsOn = true,
			Flash = 0,
			Glow = -1,
			Tilt = Vector3.zero,
			TiltSpeed = Vector3.zero,
			FlyFrom = nil,
			FlyStart = hidden,
			FlyVelocity = Vector3.zero,
			FlyAxis = Vector3.xAxis,
			FlySpin = 0,
			Shoves = 0,
		}
	end

	local tint = WAY_COLORS[palette[1]]
	local light = meteorFx.NewLight(rock)
	light.Color = tint
	local hum = meteorFx.NewHum(tint)
	hum.Part.CFrame = hidden
	return {
		InstanceId = instanceId,
		Feet = feet,
		Turn = turn,
		Up = up,
		Scale = grown,
		MaxHealth = math.max(maxHealth, 1),
		Health = maxHealth,
		Stage = 0,
		Model = model,
		Rock = rock,
		RockSurface = rock:FindFirstChildOfClass("SurfaceAppearance"),
		RockMiddle = (MIDDLES[layout.Rock] or Vector3.new(0, 1, 0)) * grown,
		RockGlow = -1,
		Prisms = prisms,
		Light = light,
		Tint = tint,
		Hum = hum,
		NextTwinkleAt = 0,
		Beat = nil,
		GrownFrom = nil,
		Pushed = nil,
		Pace = 1,
		IsDriven = false,
		Jolt = Vector3.zero,
		Phase = 0,
		Fuse = 0,
		Shake = 0,
		ShineAt = random:NextNumber(0, SHINE_TILE),
		ShinePixel = -1,
		IsShineStill = false,
		LastStruck = 0,
		SinkFrom = nil,
		Fall = nil,
		IsAwake = true,
		IsCalm = false,
		CalmGlow = -1,
		IsAsleep = false,
		IsSpent = false,
		Woken = 0,
		Fade = 0,
		Faded = 0,
		IsSteady = false,
	}
end

-- Only the prisms `keeps` of its cluster (by number) left on it whole, for good, and `stumps` broken short on their patches
-- of the rock (STUMP of their size, with no shine): the first, its spire, is always whole.
function meteorPieces.Trim(crystal: TCrystal, keeps: { number }, stumps: { number })
	for i = #crystal.Prisms, 2, -1 do
		if table.find(keeps, i) then continue end
		local item = crystal.Prisms[i]
		local shell = item.Shell
		item.Shell = nil
		table.clear(item.Skin)
		table.clear(item.Away)
		if shell then shell:Destroy() end
		if table.find(stumps, i) then
			item.Size *= Tune.STUMP
			item.Middle *= Tune.STUMP
			item.Height *= Tune.STUMP
			item.Part.Size = item.Size
		else
			table.remove(crystal.Prisms, i)
			item.Part:Destroy()
		end
	end
end

-- Its climbing shine taken off it for good: some eight see-through shells and forty Textures, for one of dozens.
function meteorPieces.DropShine(crystal: TCrystal)
	for _, item in crystal.Prisms do
		local shell = item.Shell
		if shell then shell:Destroy() end
		item.Shell = nil
		table.clear(item.Skin)
		table.clear(item.Away)
	end
end

-- A crystal done with, whole again as New made it, at `feet` turned `turn` and out of sight there (the rain drops a dozen,
-- one after another): its layout and colours are the ones it had.
function meteorPieces.Again(crystal: TCrystal, feet: Vector3, turn: CFrame)
	crystal.Feet, crystal.Turn, crystal.Up = feet, turn, turn.UpVector
	crystal.Health, crystal.Stage = crystal.MaxHealth, 0
	crystal.GrownFrom, crystal.Pushed, crystal.SinkFrom, crystal.Fall, crystal.Beat = nil, nil, nil, nil, nil
	crystal.Pace, crystal.IsDriven = 1, false
	crystal.Jolt, crystal.Shake, crystal.Fuse, crystal.Phase = Vector3.zero, 0, 0, 0
	crystal.IsSpent, crystal.IsAsleep, crystal.IsAwake, crystal.Woken = false, false, true, 0
	crystal.RockGlow, crystal.LastStruck = -1, 0
	crystal.Light.Enabled = true
	crystal.Rock.Parent = crystal.Model
	for _, item in crystal.Prisms do
		item.IsOn, item.FlyFrom, item.Shoves = true, nil, 0
		item.Flash, item.Glow = 0, -1
		item.Tilt, item.TiltSpeed = Vector3.zero, Vector3.zero
		if item.Stretch ~= 1 then
			item.Stretch = 1
			item.Part.Size = item.Size
		end
		item.Part.Parent = crystal.Model
		local shell = item.Shell
		if shell then shell.Parent = crystal.Model end
	end
end

-- Its middle, for what bursts out of it.
function meteorPieces.MiddleOf(crystal: TCrystal): Vector3
	return crystal.Feet + crystal.Up * (Tune.MIDDLE_UP * crystal.Scale)
end

-- Its top (the tallest prism still on it), for its sparkle.
function meteorPieces.TopOf(crystal: TCrystal): Vector3
	local height = 1
	for _, item in crystal.Prisms do
		if not item.IsOn then continue end
		local foot = item.Foot
		height = math.max(height, foot.Position.Y + foot.UpVector.Y * item.Height)
	end
	return crystal.Feet + crystal.Up * height
end

-- When prism `i` starts to push, from the crystal's start (the layout has the tallest first), and for how long.
local function pushFrom(crystal: TCrystal, i: number): number
	local wake = if crystal.IsDriven then Tune.DRIVE_FROM else Tune.WAKE_SECONDS
	return wake + (#crystal.Prisms - i) * Tune.PUSH_DELAY / crystal.Pace
end

local function pushSeconds(crystal: TCrystal, item: TPrism): number
	return (Tune.PUSH_SECONDS + item.Height / crystal.Scale * Tune.PUSH_A_STUD) / crystal.Pace
end

-- One shove at `u` of it (0 to 1): it gives, runs, and is held.
local function shove(u: number): number
	return 1 - (1 - u ^ 1.4) ^ 3
end

-- How far out of its socket a prism is at `u` of its pushing.
local function pushOut(u: number): number
	local split = Tune.PUSH_SPLIT
	if u < split then return Tune.PUSH_FIRST * shove(u / split) end
	return Tune.PUSH_FIRST + (1 - Tune.PUSH_FIRST) * shove((u - split) / (1 - split))
end

-- Growing out of its crater from `clock` (math.huge: under the floor until it is told when).
function meteorPieces.Grow(crystal: TCrystal, clock: number)
	crystal.GrownFrom = clock
	crystal.IsAwake = true
end

-- Pushed up out of its rock from `clock`, a prism after another, its rock standing there already (one that grows again).
-- `shoved` answers each shove. Returns the clock its tallest comes to rest at.
function meteorPieces.Push(
	crystal: TCrystal,
	clock: number,
	shoved: (at: Vector3, way: Vector3, color: Color3, isLast: boolean) -> ()
): number
	crystal.GrownFrom = clock
	crystal.Pushed = shoved
	crystal.IsAwake = true
	local rockSurface = crystal.RockSurface
	if rockSurface then rockSurface.Color = Tune.SPENT end
	for _, item in crystal.Prisms do
		item.Shoves = 0
	end
	return clock + pushFrom(crystal, 1) + pushSeconds(crystal, crystal.Prisms[1])
end

-- Burst up out of the floor from `clock`: as Push, `pace` times as fast, its rock coming up with it. Returns the clock its
-- tallest comes to rest at.
function meteorPieces.Drive(
	crystal: TCrystal,
	clock: number,
	pace: number,
	shoved: (at: Vector3, way: Vector3, color: Color3, isLast: boolean) -> ()
): number
	crystal.Pace = pace
	crystal.IsDriven = true
	local restsAt = meteorPieces.Push(crystal, clock, shoved)
	local rockSurface = crystal.RockSurface
	if rockSurface then rockSurface.Color = WHITE end
	crystal.Woken = 1
	return restsAt
end

-- Its prisms lit in turn as a light runs up it, from the shortest to the tallest: those between `from` and `to` of the way.
function meteorPieces.Surge(crystal: TCrystal, from: number, to: number)
	local count = #crystal.Prisms
	for i, item in crystal.Prisms do
		local share = (count - i + 1) / count
		if item.IsOn and share > from and share <= to then item.Flash = 1 end
	end
end

-- Shown grown at once (a player who came in).
function meteorPieces.Show(crystal: TCrystal)
	crystal.GrownFrom = nil
	crystal.IsAwake = true
end

-- Where its prism's middle is in the world now, standing.
local function middleOf(crystal: TCrystal, item: TPrism): Vector3
	return (CFrame.new(crystal.Feet) * crystal.Turn * item.Foot * CFrame.new(item.Middle)).Position
end

-- Its shine taken off it (it is off the crystal).
local function dropShell(item: TPrism)
	local shell = item.Shell
	if shell then shell.Parent = nil end
end

-- How far through its fall a loosened crystal is at `clock` (0 to 1, faster as it goes), and what that does to its
-- prisms in the world: nil while it holds.
local function fallOf(crystal: TCrystal, clock: number): (CFrame?, number)
	local fall = crystal.Fall
	if not fall or clock <= fall.From then return nil, 0 end
	local t = math.min((clock - fall.From) / fall.Seconds, 1)
	local middle = meteorPieces.MiddleOf(crystal)
	-- Its way across is even, its way down gathers.
	local by = Vector3.new(fall.By.X * t, fall.By.Y * t * t, fall.By.Z * t)
	return CFrame.new(middle + by) * CFrame.fromAxisAngle(fall.Axis, Tune.FALL_TURN * t * t) * CFrame.new(-middle), t
end

-- `item` thrown off from where it stands, `power` times as hard: up and away from the crystal's middle, tumbling.
local function throwOff(crystal: TCrystal, item: TPrism, clock: number, power: number)
	item.IsOn = false
	dropShell(item)
	local start = CFrame.new(crystal.Feet + crystal.Jolt) * crystal.Turn * item.Foot * CFrame.new(item.Middle)
	local from, up = crystal.Feet, crystal.Up
	local fallen = fallOf(crystal, clock)
	if fallen then
		-- Down on the floor: it flies up off it as any does.
		start = fallen * start
		from, up = fallen * meteorPieces.MiddleOf(crystal), UP
	end
	local away = start.Position - from
	away -= up * away:Dot(up)
	if away.Magnitude < 0.2 then
		local yaw = random:NextNumber(0, 2 * math.pi)
		away = crystal.Turn * Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	end
	local axis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.3, 0.3), random:NextNumber(-1, 1))
	item.FlyFrom = clock
	item.FlyStart = start
	item.FlyVelocity = (
		away.Unit * Tune.OUT * random:NextNumber(0.8, 1.2) + up * Tune.LIFT * random:NextNumber(0.85, 1.1)
	) * power
	item.FlyAxis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis
	item.FlySpin = Tune.SPIN * random:NextNumber(0.7, 1.3) * power * (if random:NextNumber() < 0.5 then -1 else 1)
	item.Flash = 1
end

-- Mined down to `stage` (0 to STEPS - 1): every prism that breaks at it or before goes. Live (`broke` given), each is
-- thrown off tumbling, and `broke` is called with its middle and colour; otherwise it is gone at once (a player who
-- came in). `clock` is the pieces' clock (Step's).
function meteorPieces.MineTo(crystal: TCrystal, stage: number, broke: ((Vector3, Color3) -> ())?, clock: number?)
	crystal.Stage = math.max(crystal.Stage, stage)
	crystal.Health = math.min(crystal.Health, crystal.MaxHealth * (1 - crystal.Stage / meteorLayouts.STEPS))
	for _, item in crystal.Prisms do
		if not item.IsOn or item.Spec.BreaksAt > crystal.Stage then continue end
		if broke and clock then
			local middle = middleOf(crystal, item)
			throwOff(crystal, item, clock, 1)
			broke(middle, item.Color)
		else
			item.IsOn = false
			item.Part.Parent = nil
			dropShell(item)
		end
	end
	crystal.IsAwake = true
end

-- Every prism off it at once, hard (mined out, or burst): thrown, or with `every` one in that many and the rest gone. Its rock
-- stays to sink.
function meteorPieces.Shatter(crystal: TCrystal, clock: number, every: number?)
	local least = every or 1
	for index, item in crystal.Prisms do
		if not item.IsOn then continue end
		if index % least == 0 then
			throwOff(crystal, item, clock, Tune.SHATTER)
			continue
		end
		item.IsOn = false
		item.Part.Parent = nil
		dropShell(item)
	end
	crystal.Light.Enabled = false
	crystal.Fall = nil
	crystal.IsAwake = true
end

-- Loose of the rock it is on at `clock`: its prisms fall `by` over `seconds`, turning together, and stay there until its
-- owner shatters them (Shatter). Its rock holds.
function meteorPieces.Loosen(crystal: TCrystal, clock: number, by: Vector3, seconds: number)
	local axis = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
	crystal.Fall = {
		From = clock,
		By = by,
		Seconds = seconds,
		Axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis,
	}
	crystal.Shake = 0
	crystal.IsAwake = true
end

-- Its middle as it falls (Loosen), at `clock`.
function meteorPieces.FallingAt(crystal: TCrystal, clock: number): Vector3
	local middle = meteorPieces.MiddleOf(crystal)
	local fallen = fallOf(crystal, clock)
	return if fallen then fallen * middle else middle
end

-- Its rock left standing with nothing alight in it, until it is freed: what is left of one that grows again. `isBare`:
-- its prisms gone at once too (a player who comes in on it broken).
function meteorPieces.Spend(crystal: TCrystal, isBare: boolean?)
	crystal.IsSpent = true
	crystal.Light.Enabled = false
	local rockSurface = crystal.RockSurface
	if rockSurface then rockSurface.Color = Tune.SPENT end
	if isBare then
		for _, item in crystal.Prisms do
			item.IsOn = false
			item.Part.Parent = nil
			dropShell(item)
		end
	end
	crystal.IsAwake = true
end

-- A blow of `damage` on it landing at `at`, seen from `from`: jolted along the blow, one prism rocked back and lit.
function meteorPieces.Strike(crystal: TCrystal, damage: number, at: Vector3, from: Vector3)
	crystal.Health = math.max(crystal.Health - damage, 0)
	local way = at - from
	way = Vector3.new(way.X, 0, way.Z)
	if way.Magnitude < 1e-3 then return end
	local jolt = crystal.Jolt + way.Unit * Tune.JOLT
	crystal.Jolt = if jolt.Magnitude > Tune.JOLT_MAX then jolt.Unit * Tune.JOLT_MAX else jolt
	crystal.IsAwake = true

	-- A prism still on it, never the last one struck twice running (each blow lands somewhere new), picked in one pass:
	-- the n-th that may be struck takes the place of the one picked so far with a chance of 1 in n.
	local last = crystal.LastStruck
	local index = if crystal.Prisms[last] and crystal.Prisms[last].IsOn then last else 0
	local seen = 0
	for i, item in crystal.Prisms do
		if not item.IsOn then continue end
		item.Flash = math.max(item.Flash, Tune.NEIGHBOUR_FLASH)
		if i == last then continue end
		seen += 1
		if random:NextInteger(1, seen) == 1 then index = i end
	end
	if index == 0 then return end
	crystal.LastStruck = index
	local struck = crystal.Prisms[index]
	struck.Flash = 1
	-- Its top rocks away along the blow: a turn about the axis across it.
	local speed = struck.TiltSpeed + crystal.Up:Cross(way.Unit) * Tune.WOBBLE
	struck.TiltSpeed = speed
end

-- Sinking into the floor from `clock` (its end).
function meteorPieces.Sink(crystal: TCrystal, clock: number)
	if crystal.SinkFrom then return end
	crystal.SinkFrom = clock
	crystal.IsAwake = true
end

-- Done with: its hum kept for the next crystal, its Model destroyed.
function meteorPieces.FreeCrystal(crystal: TCrystal)
	meteorFx.FreeHum(crystal.Hum)
	crystal.Model:Destroy()
end

-- Its fuse's glow at `left` seconds of its `fuse` on `clock`: (the glow, 0 to 1, how hard it shakes, studs), its beat
-- run on by `dt`.
local function fuseOf(crystal: TCrystal, left: number, fuse: number, dt: number, clock: number): (number, number)
	local u = 1 - math.clamp(left / math.max(fuse, 1e-3), 0, 1)
	local hz = Tune.BEAT_FROM + (Tune.BEAT_TO - Tune.BEAT_FROM) * u * u
	crystal.Phase += 2 * math.pi * hz * dt
	if left <= Tune.WARN then
		local flash = if math.sin(clock * 2 * math.pi * Tune.FLASH_HZ) > 0 then 1 else 0.55
		local share = 1 - math.max(left, 0) / Tune.WARN
		return flash, Tune.SHAKE * (0.2 + 0.8 * share)
	end
	local beat = if crystal.IsSteady then 0.5 else 0.5 + 0.5 * math.sin(crystal.Phase)
	local glow = (Tune.GLOW_FROM + (1 - Tune.GLOW_FROM) * u ^ Tune.GLOW_CURVE)
		* (1 - Tune.BEAT_DEPTH + Tune.BEAT_DEPTH * beat)
	return glow, 0
end

-- Every prism's glow (the fuse's and its own flash) and the rock's, and the light, each written on a new step.
-- A calm crystal's glow is worked out in this many steps from none to full, finer than what is written of it (GLOW_STEP
-- of the prisms' whole way).
local CALM_STEPS = math.ceil((Tune.GLOW_FULL - Tune.GLOW_REST) / Tune.GLOW_STEP) * 2

local function paintGlow(crystal: TCrystal, glow: number)
	local stepOf = Tune.GLOW_STEP
	local base = Tune.GLOW_REST + (Tune.GLOW_FULL - Tune.GLOW_REST) * glow
	for _, item in crystal.Prisms do
		local surface = item.Surface
		if not surface or (not item.IsOn and not item.FlyFrom) then continue end
		local strength = math.round((base + Tune.FLASH * item.Flash) / stepOf) * stepOf
		if strength == item.Glow then continue end
		item.Glow = strength
		surface.EmissiveStrength = strength
	end
	local rock = if crystal.IsSpent
		then 0
		else math.round((Tune.ROCK_REST + (Tune.ROCK_FULL - Tune.ROCK_REST) * glow) / stepOf) * stepOf
	if crystal.Pushed then rock = math.round(rock * crystal.Woken / stepOf) * stepOf end
	if rock == crystal.RockGlow then return end
	crystal.RockGlow = rock
	local rockSurface = crystal.RockSurface
	if rockSurface then rockSurface.EmissiveStrength = rock end
	crystal.Light.Brightness = Tune.LIGHT_REST + (Tune.LIGHT_FULL - Tune.LIGHT_REST) * glow
end

-- Whether `crystal` may be in the camera's view, and how far from it.
-- The view, when its owner has read it for all of theirs (Watch).
local watched: CFrame? = nil
-- How far from its eye the player's body stands (nearView.BodyAway), read with it.
local watchedBody: number? = nil

-- For an owner of dozens, round a frame's Steps: the camera's frame once for them all, and nil after.
function meteorPieces.Watch(view: CFrame?)
	watched = view
	watchedBody = if view then nearView.BodyAway() else nil
end

local function inView(crystal: TCrystal): (boolean, number, number)
	local view = watched or Workspace.CurrentCamera.CFrame
	local offset = crystal.Feet + crystal.Up * (Tune.MIDDLE_UP * crystal.Scale) - view.Position
	local distance = offset.Magnitude
	local depth = view.LookVector:Dot(offset)
	local isAhead = distance < Tune.VIEW_FAR and depth > Tune.VIEW_CONE * distance
	return isAhead or distance < Tune.VIEW_BESIDE * crystal.Scale, distance, depth
end

-- See-through while it stands nearer the eye than the player's own body does (`depth` along the view), so it never hides
-- the fight; one they face, to break, is past their body and stays solid. Out of the view it is solid again at once.
local function stepFade(crystal: TCrystal, isSeen: boolean, depth: number, dt: number)
	local body = if watched then watchedBody else nearView.BodyAway()
	if not isSeen or not body then
		crystal.Fade = 0
	else
		local goal = math.clamp((body - depth) / Tune.NEAR_RAMP, 0, 1)
		local step = dt / Tune.NEAR_SECONDS
		crystal.Fade += math.clamp(goal - crystal.Fade, -step, step)
	end
	local faded = math.round(crystal.Fade * Tune.NEAR_STEPS) / Tune.NEAR_STEPS * Tune.NEAR_MOST
	if faded == crystal.Faded then return end

	crystal.Faded = faded
	crystal.Rock.LocalTransparencyModifier = faded
	-- Its motes go out whole: one of them near the lens is a bright square over the view.
	crystal.Hum.Motes.LocalTransparencyModifier = faded / Tune.NEAR_MOST
	for _, item in crystal.Prisms do
		item.Part.LocalTransparencyModifier = faded
		-- Those facing away are out already (stepShine).
		for index, texture in item.Skin do
			if not item.Away[index] then texture.LocalTransparencyModifier = faded end
		end
	end
end

-- The shine a whole pixel up every prism when its place crosses one, faster as the fuse runs out; each prism's bars
-- start at a place of their own, so they never climb in step.
-- `isStill`: it stands as it was built, so only the Textures with a surface toward the camera are written and drawn: every
-- one is written whole, so one that comes into view is right at the next step. The cave's 37 drew 490 more things a frame
-- with the rest left on, on High (2026-12-25).
local function stepShine(crystal: TCrystal, dt: number, distance: number, isStill: boolean)
	crystal.ShineAt += dt * Tune.SHINE_SPEED * (1 + Tune.SHINE_FAST * crystal.Fuse)
	local reach = Tune.SHINE_SEEN * crystal.Scale
	local isFar = distance > reach * GraphicsQualityController.Scale()
	local isGone = distance > reach
	local leap = if isFar
		then Tune.SHINE_FAR_EVERY
		elseif GraphicsQualityController.Tier() < GraphicsQualityController.HIGH then Tune.SHINE_LEAP
		else 1
	local pixel = math.floor(crystal.ShineAt / leap) * leap % SHINE_TILE
	-- Woken, it may turn any way: none of it waits for the next pixel to be drawn.
	if pixel == crystal.ShinePixel and isStill == crystal.IsShineStill then return end
	crystal.ShinePixel, crystal.IsShineStill = pixel, isStill
	local eye = (crystal.Turn + crystal.Feet):PointToObjectSpace((watched or Workspace.CurrentCamera.CFrame).Position)
	for _, item in crystal.Prisms do
		if not item.IsOn then continue end
		-- Negative climbs on the side faces.
		local offset = -(((if crystal.IsSteady then 0 else pixel) + item.ShinePhase) % SHINE_TILE) * shineTexelStuds
		local toward = eye - item.Heart
		local facets, away = item.Facets, item.Away
		for index, texture in item.Skin do
			local isToward = not isStill and not isGone
			if isStill and not isGone then
				for _, normal in facets[index] do
					if vector.dot(normal, toward) <= 0 then continue end
					isToward = true
					break
				end
			end
			if isToward == (away[index] == true) then
				away[index] = not isToward
				texture.LocalTransparencyModifier = if isToward then crystal.Faded else 1
			end
			if isToward and not isFar then texture.OffsetStudsV = offset end
		end
	end
end

-- A prism's size stretched `stretch` taller (its width kept to its volume), written on a change.
local function stretchTo(item: TPrism, stretch: number)
	local rounded = math.round(stretch * 50) / 50
	if rounded == item.Stretch then return end
	item.Stretch = rounded
	local across = 1 / math.sqrt(math.max(rounded, 0.05))
	local size = item.Size * Vector3.new(across, rounded, across)
	item.Part.Size = size
	local shell = item.Shell
	if shell then shell.Size = size + Vector3.one * (2 * Tune.SHELL_PAD) end
end

-- A prism shrunk to `scale` of itself (thrown off), written on a change.
local function shrinkTo(item: TPrism, scale: number)
	local rounded = math.round(scale * 40) / 40
	if rounded == item.Stretch then return end
	item.Stretch = rounded
	item.Part.Size = item.Size * math.max(rounded, 0.02)
end

-- How tall it stands as it shoots up at `u` of its growing: stretched as it rises, squashed as it lands.
local function stretchOf(u: number): number
	return 1 + Tune.STRETCH * (1 - u) * (1 - 2 * u)
end

-- Every piece still on it placed for its growing, jolt, wobble, shake and sinking at `clock`, and every prism in the
-- air on its arc, added to `parts` and `frames` after `count` for one BulkMoveTo. Returns the new count and whether
-- anything is still moving of itself.
local function draw(
	crystal: TCrystal,
	clock: number,
	parts: { BasePart },
	frames: { CFrame },
	count: number
): (number, boolean)
	local isMoving = false
	local sink = 0
	local sinkFrom = crystal.SinkFrom
	if sinkFrom then
		local u = math.clamp((clock - sinkFrom) / Tune.SINK_SECONDS, 0, 1)
		sink = Tune.SINK_DEPTH * crystal.Scale * u * u
	end
	local shake = crystal.Shake
	local wobble = if shake > 0
		then Vector3.new(math.sin(clock * 53) * shake, 0, math.cos(clock * 47) * shake)
		else Vector3.zero
	local up = crystal.Up
	local base = CFrame.new(crystal.Feet + crystal.Jolt + wobble - up * sink) * crystal.Turn
	local fallen, fallShare = fallOf(crystal, clock)
	if crystal.Fall then isMoving = fallShare < 1 end

	local grownFrom = crystal.GrownFrom
	local rockDrop = 0
	local pushed = crystal.Pushed
	if grownFrom and pushed and crystal.IsDriven then
		local u = math.clamp((clock - grownFrom) / Tune.DRIVE_ROCK, 0, 1)
		rockDrop = Tune.ROCK_DROP * crystal.Scale * (1 - shove(u))
		if u < 1 then isMoving = true end
	elseif grownFrom and pushed then
		-- Its rock stands there already: it trembles and its light comes back up through it.
		local u = math.clamp((clock - grownFrom) / Tune.WAKE_SECONDS, 0, 1)
		if u < 1 then
			isMoving = true
			local tremble = Tune.WAKE_SHAKE * u
			base *= CFrame.new(math.sin(clock * 61) * tremble, 0, math.cos(clock * 53) * tremble)
		end
		local rockSurface = crystal.RockSurface
		if rockSurface and u ~= crystal.Woken then
			crystal.Woken = u
			rockSurface.Color = Tune.SPENT:Lerp(WHITE, math.round(u * 10) / 10)
		end
	elseif grownFrom then
		local u = math.clamp((clock - grownFrom) / Tune.ROCK_SECONDS, 0, 1)
		rockDrop = Tune.ROCK_DROP * crystal.Scale * (1 - backOut(u))
		if u < 1 then isMoving = true end
	end
	count += 1
	parts[count] = crystal.Rock
	frames[count] = base * CFrame.new(crystal.RockMiddle - UP * rockDrop)
	count += 1
	parts[count] = crystal.Hum.Part
	frames[count] = CFrame.new(base.Position + up * ((Tune.MIDDLE_UP + Tune.HUM_UP) * crystal.Scale))

	for i, item in crystal.Prisms do
		local flyFrom = item.FlyFrom
		if flyFrom then
			local t = clock - flyFrom
			local u = t / Tune.FLY_SECONDS
			if u >= 1 then
				item.FlyFrom = nil
				item.Part.Parent = nil
				meteorFx.Sparkle(item.FlyStart.Position + item.FlyVelocity * t - UP * (0.5 * Tune.GRAVITY * t * t), 2)
				continue
			end
			isMoving = true
			local at = item.FlyStart.Position + item.FlyVelocity * t - UP * (0.5 * Tune.GRAVITY * t * t)
			local shrinkFrom = 1 - Tune.FLY_SHRINK
			local shrink = if u < shrinkFrom then 1 else 1 - ((u - shrinkFrom) / Tune.FLY_SHRINK) ^ 2
			shrinkTo(item, shrink)
			count += 1
			parts[count] = item.Part
			frames[count] = CFrame.new(at)
				* CFrame.fromAxisAngle(item.FlyAxis, item.FlySpin * t)
				* item.FlyStart.Rotation
			continue
		end
		if not item.IsOn then continue end

		local drop = 0
		-- The way it comes out: straight up with a shower's, along its own lean when it is pushed.
		local along = up
		if grownFrom and pushed then
			local u = math.clamp((clock - grownFrom - pushFrom(crystal, i)) / pushSeconds(crystal, item), 0, 1)
			if u < 1 then isMoving = true end
			local foot = base * item.Foot
			along = foot.UpVector
			drop = (item.Height + Tune.PUSH_UNDER * crystal.Scale) * (1 - pushOut(u))
			local shoves = if u >= Tune.PUSH_SPLIT then 2 elseif u > 0 then 1 else 0
			if shoves > item.Shoves then
				item.Shoves = shoves
				item.Flash = math.max(item.Flash, Tune.PUSH_FLASH)
				crystal.Jolt -= along * (Tune.PUSH_KICK * item.Height / crystal.Prisms[1].Height)
				pushed(foot.Position, along, item.Color, i == 1 and shoves == 2)
			end
		elseif grownFrom then
			local from = grownFrom + Tune.ROCK_SECONDS * 0.5 + (i - 1) * Tune.PRISM_DELAY
			local u = math.clamp((clock - from) / Tune.PRISM_SECONDS, 0, 1)
			if u < 1 then isMoving = true end
			if u > 0 and u < 1 then
				stretchTo(item, stretchOf(u))
			elseif u >= 1 then
				stretchTo(item, 1)
			end
			if u >= Tune.BIRTH and item.Flash == 0 and u < 1 then
				item.Flash = 1
				meteorFx.Sparkle(middleOf(crystal, item) + up * item.Height * 0.4, 1)
			end
			drop = (item.Height + item.Foot.Position.Y + 1) * (1 - backOut(u))
		end
		local foot = base * item.Foot
		local tilt = item.Tilt
		local angle = tilt.Magnitude
		local stood = if angle > 1e-4
			then CFrame.new(foot.Position - along * drop) * CFrame.fromAxisAngle(tilt / angle, angle) * foot.Rotation
			else foot - along * drop
		local middle = item.Middle
		local frame = stood * CFrame.new(middle.X, middle.Y * item.Stretch, middle.Z)
		if fallen then frame = fallen * frame end
		count += 1
		parts[count] = item.Part
		frames[count] = frame
		local shell = item.Shell
		if shell then
			count += 1
			parts[count] = shell
			frames[count] = frame
		end
	end
	if grownFrom and not isMoving then
		crystal.GrownFrom = nil
		crystal.Pushed = nil
	end

	return count, isMoving
end

-- Every prism's flash fading and wobble springing back over `dt`. Returns whether any still wobbles.
local function settle(crystal: TCrystal, dt: number): (boolean, boolean)
	local isMoving, isLit = false, false
	local fade = math.exp(-Tune.FLASH_DECAY * dt)
	-- The spring over the whole frame at once (its exact solution, damped under critical), its four shares worked out once
	-- for every prism: in steps of 1/240 s a phone's long frame took 24 a prism.
	local decay = Tune.WOBBLE_DAMP / 2
	local rate = math.sqrt(Tune.WOBBLE_STIFF - decay * decay)
	local left = math.exp(-decay * dt)
	local swung = left * math.sin(rate * dt) / rate
	local held = left * math.cos(rate * dt)
	local tiltKept, tiltGained = held + decay * swung, swung
	local speedKept, speedLost = held - decay * swung, Tune.WOBBLE_STIFF * swung
	for _, item in crystal.Prisms do
		-- A flash only changes the glow (written every step), so it moves nothing.
		if item.Flash > 0 then
			item.Flash = if item.Flash > 0.02 then item.Flash * fade else 0
			isLit = true
		end
		local tilt, speed = item.Tilt, item.TiltSpeed
		if tilt == Vector3.zero and speed == Vector3.zero then continue end
		tilt, speed = tilt * tiltKept + speed * tiltGained, speed * speedKept - tilt * speedLost
		if tilt.Magnitude > Tune.WOBBLE_MAX then tilt = tilt.Unit * Tune.WOBBLE_MAX end
		if tilt.Magnitude < 1e-3 and speed.Magnitude < 1e-2 then
			tilt, speed = Vector3.zero, Vector3.zero
		end
		item.Tilt, item.TiltSpeed = tilt, speed
		isMoving = true
	end

	return isMoving, isLit
end

-- A point on the face of one of its standing prisms, picked at random, turned to `toward`, and that prism's colour.
local function facetOf(crystal: TCrystal, toward: Vector3): (Vector3?, Color3?)
	local standing = 0
	for _, item in crystal.Prisms do
		if item.IsOn then
			standing += 1
		end
	end
	if standing == 0 then return nil, nil end

	local pick = random:NextInteger(1, standing)
	for _, item in crystal.Prisms do
		if not item.IsOn then continue end
		pick -= 1
		if pick > 0 then continue end
		local stood = CFrame.new(crystal.Feet + crystal.Jolt) * crystal.Turn * item.Foot
		local up = stood.UpVector
		local share = random:NextNumber(Tune.TWINKLE_SPAN.Min, Tune.TWINKLE_SPAN.Max)
		local axis = stood.Position + up * (item.Height * share)
		local out = toward - axis
		out -= up * out:Dot(up)
		if out.Magnitude < 1e-3 then return axis, item.Color end
		local half = math.min(item.Size.X, item.Size.Z) * 0.5 * (1 - Tune.TWINKLE_TAPER * share)
		return axis + out.Unit * half, item.Color
	end
	return nil, nil
end

-- `count` twinkles on its faces, seen from the camera.
local function twinkle(crystal: TCrystal, count: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local toward = camera.CFrame.Position
	for _ = 1, count do
		local at, color = facetOf(crystal, toward)
		if not at or not color then return end
		meteorFx.Twinkle(at, color)
	end
end

-- Its hum standing at `clock`, `left` seconds of its fuse to go: light drawn in faster as it runs out (rushing in over
-- its last moment), a twinkle on its faces now and then, faster as it runs out, and on each beat of its shine (a peak of
-- its phase, the controller's tick) a breath and twinkles. Quiet while it grows or sinks.
local function stepHum(crystal: TCrystal, clock: number, left: number)
	local isQuiet = crystal.GrownFrom ~= nil or crystal.SinkFrom ~= nil or crystal.Fall ~= nil or crystal.IsSpent
	-- A calm one's changes with its fuse alone, so slowly that its next twinkle is soon enough.
	if not crystal.IsCalm or clock >= crystal.NextTwinkleAt then
		meteorFx.DriveHum(crystal.Hum, crystal.Fuse, left <= Tune.WARN, isQuiet)
	end
	if isQuiet or crystal.Faded > 0 then return end

	if clock >= crystal.NextTwinkleAt then
		crystal.NextTwinkleAt = clock + Tune.TWINKLE_EVERY + (Tune.TWINKLE_FAST - Tune.TWINKLE_EVERY) * crystal.Fuse
		twinkle(crystal, 1)
	end
	local beat = math.floor((crystal.Phase - math.pi / 2) / (2 * math.pi))
	local last = crystal.Beat
	crystal.Beat = beat
	if not last or beat <= last or left <= Tune.WARN then return end
	meteorFx.Breath(
		crystal.Feet + crystal.Jolt + crystal.Up * ((Tune.MIDDLE_UP + Tune.HUM_UP) * crystal.Scale),
		crystal.Tint
	)
	twinkle(crystal, Tune.BEAT_TWINKLES)
end

-- One frame of it at `clock`, `left` seconds of its `fuse` to go: its glow, shine, flashes and wobbles, its jolt easing
-- off, and if anything moved it is drawn (once more as it settles), its frames added to `parts` and `frames` after
-- `count`. Returns the new count, and whether it has sunk away (its owner destroys it).
function meteorPieces.Step(
	crystal: TCrystal,
	clock: number,
	dt: number,
	left: number,
	fuse: number,
	parts: { BasePart },
	frames: { CFrame },
	count: number
): (number, boolean)
	local isBuried = crystal.GrownFrom == math.huge
	if isBuried and crystal.IsAsleep then return count, false end
	local isSeen, distance, depth = inView(crystal)
	stepFade(crystal, isSeen, depth, dt)
	local isStill = not crystal.IsAwake and crystal.GrownFrom == nil and crystal.SinkFrom == nil and left > Tune.WARN
	if isStill and not isSeen and crystal.Jolt == Vector3.zero then
		crystal.IsAsleep = true
		return count, false
	end
	if crystal.IsAsleep then
		crystal.IsAsleep = false
		-- The camera may have gone round it meanwhile.
		crystal.ShinePixel = -1
		-- What lit it while nobody looked is long over.
		for _, item in crystal.Prisms do
			item.Flash = 0
		end
	end

	if isStill and crystal.IsCalm then
		local glow = fuseOf(crystal, left, fuse, dt, clock)
		crystal.Fuse = 1 - math.clamp(left / math.max(fuse, 1e-3), 0, 1)
		-- The prisms' and the rock's are written in steps of one size: neither has moved a step while this has not.
		local step = math.round(glow * CALM_STEPS)
		if step ~= crystal.CalmGlow then
			crystal.CalmGlow = step
			paintGlow(crystal, step / CALM_STEPS)
		end
		stepShine(crystal, dt, distance, true)
		stepHum(crystal, clock, left)
		return count, false
	end

	crystal.Jolt *= math.exp(-Tune.JOLT_DECAY * dt)
	if crystal.Jolt.Magnitude < 0.005 then crystal.Jolt = Vector3.zero end
	local sinkFrom = crystal.SinkFrom
	if sinkFrom then
		crystal.Shake = 0
		crystal.Fuse = 0
		paintGlow(crystal, 0)
	else
		local glow, shake = fuseOf(crystal, left, fuse, dt, clock)
		crystal.Shake = shake
		crystal.Fuse = 1 - math.clamp(left / math.max(fuse, 1e-3), 0, 1)
		paintGlow(crystal, glow)
		stepShine(crystal, dt, distance, isStill)
	end
	stepHum(crystal, clock, left)
	local isSettling, isLit = settle(crystal, dt)

	local isAwake = crystal.GrownFrom ~= nil
		or sinkFrom ~= nil
		or crystal.Fall ~= nil
		or crystal.Jolt ~= Vector3.zero
		or crystal.Shake > 0
		or isSettling
	local isMoving = false
	if isAwake or crystal.IsAwake then
		count, isMoving = draw(crystal, clock, parts, frames, count)
	end
	crystal.IsAwake = isAwake or isMoving
	crystal.IsCalm = isStill and not crystal.IsAwake and not isLit and not crystal.IsSpent
	crystal.CalmGlow = -1
	-- Put under the floor once, and left there: a tutorial's 38 were moved every frame until its meteor.
	crystal.IsAsleep = isBuried

	local isGone = sinkFrom ~= nil and clock - sinkFrom >= Tune.SINK_SECONDS
	return count, isGone
end

return meteorPieces
