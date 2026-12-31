-- The Double Axe as it is seen (VFX.md 64 has every layer and why): the ribbons behind its blades, a sweep's slash
-- flying out to its reach and the line it scorches on the floor, the combo's heat as flames off its head, the slam's
-- raise, its burst in beats, boxes, crater, square ring and fissure, a gash through each body it cuts and a soul of
-- health home from each it kills (VFX.md 68 has the beats, deep tones and boxes). The slash and the slam are timed on AxeCore's numbers, so the light reaches a body as its blow does. Sizes in
-- first person are a quarter (VFX.md 46's CLOSE_SCALE).
-- The look is on templates at ReplicatedStorage.Effects.AxeFx, a place instance, not Rojo, made by Assets/effects/axe
-- (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- A row's Beams and Attachments are written only when they change: a row laid on the floor is laid once, and a Beam
-- that has stopped changing is left alone (each write is an engine call, and a slash is 72 Beams).
-- No --!native: this is engine calls end to end.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local heldRide = require(script.Parent.heldRide)
local kitLayers = require(script.Parent.kitLayers)
local motorParts = require(script.Parent.motorParts)
local thrownPieces = require(script.Parent.thrownPieces)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)

local axeFx = {}

-- Called with the holder a soul reached (its Model), for its own pulse (AxeController sets it).
axeFx.OnMended = nil :: ((holder: Model) -> ())?

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local sweepAt = AxeCore.SweepAt

local KIT = "AxeFx"
local AxeTune = AxeCore.Tune
local HALF = math.rad(AxeTune.HALF_ANGLE_DEG)
local FLAT_XZ = Vector3.new(1, 0, 1)
-- The slash's colours from white-hot to its tail, at no rage and at full rage.
local STEEL = Color3.fromRGB(255, 250, 238)
local PALE = Color3.fromRGB(255, 222, 170)
local EMBER = Color3.fromRGB(255, 132, 64)
local FLAME = Color3.fromRGB(244, 86, 40)
local RED = Color3.fromRGB(214, 40, 30)
-- The hue's deep tones (a dark red of it, never near black: VFX.md 68): what a slash ends in and the tail behind it. Its
-- stain on the floor is soot: a red one reads as blood (VFX.md 142). All unlit.
local DEEP = Color3.fromRGB(150, 40, 22)
local TAIL = Color3.fromRGB(196, 38, 26)
local STAIN = Color3.fromRGB(66, 52, 46)
-- A box's three axes, each edge running along one with the other two across it.
local BOX_AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	CHOP = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(5, 7),
		Sparks = NumberRange.new(8, 12),
		Pixels = NumberRange.new(3, 5),
		Shade = NumberRange.new(2, 3),
		Line = NumberRange.new(1, 1),
		DarkBars = NumberRange.new(1, 2),
	},
	RAGE = { Pool = NumberRange.new(1, 1), Embers = NumberRange.new(10, 16) },
	GASH = {
		Cut = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Sparks = NumberRange.new(4, 6),
		Pixels = NumberRange.new(2, 3),
		Shade = NumberRange.new(1, 2),
	},
	MEND = { Core = NumberRange.new(1, 1), Rise = NumberRange.new(5, 7) },
	-- The slam's burst in beats: its first frame's picture, then what the flash throws.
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
				Streaks = NumberRange.new(16, 22),
				Geyser = NumberRange.new(10, 14),
				Molten = NumberRange.new(7, 9),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(14, 18),
				ShellShade = NumberRange.new(6, 8),
				Chips = NumberRange.new(20, 28),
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
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	GLINT = { Core = NumberRange.new(1, 1), Line = NumberRange.new(1, 1) },
	SLASH_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	-- The ring leaves RING_AT after the flash, the floor breaks and its bricks leave at FLOOR_AT, DUST_PUFFS puffs of
	-- dust are thrown flat at DUST_AT, and the ring ends as pixels on its edge at CRUMBS_AT.
	RING_AT = 0.04,
	FLOOR_AT = 0.07,
	DUST_AT = 0.08,
	DUST_PUFFS = 10,
	CRUMBS_AT = 0.36,
	-- Under a sweep's line on the floor a dark stain STAIN_WIDTH wide, held STAIN_HOLD and gone over STAIN_FADE.
	STAIN_WIDTH = 3.2,
	STAIN_HOLD = 0.4,
	STAIN_FADE = 0.55,
	-- The view dimmed at the impact (the holder's own, a third of it in first person): in over DIM_IN, out over DIM_OUT.
	DIM_IN = 0.03,
	DIM_OUT = 0.42,
	DIM_BRIGHTNESS = -0.14,
	DIM_SATURATION = -0.3,
	DIM_CONTRAST = 0.12,
	-- The head draws light in for GATHER_SECONDS of the raise and glints at GLINT_AT; then nothing until the impact.
	GATHER_SECONDS = 0.24,
	GLINT_AT = 0.2,
	GATHER_RATES = { Motes = 150, Streaks = 60 },
	-- Edge-lit boxes out of the impact: BOXES of them, there whole BOX_AT after it, held to BOX_HOLD, sunk by BOX_GONE,
	-- BOX_EDGE thick bars on their edges. Each is thirteen parts, and at most BOX_PARTS are out at once.
	BOXES = 5,
	BOX_AT = 0.03,
	BOX_POP = 0.05,
	BOX_HOLD = 0.16,
	BOX_GONE = 0.62,
	BOX_EDGE = 0.2,
	BOX_PARTS = 195,
	ERUPT = {
		Chips = NumberRange.new(4, 6),
		Puffs = NumberRange.new(2, 3),
		Sparks = NumberRange.new(3, 5),
		Flames = NumberRange.new(3, 5),
	},
	SMOULDER = { Embers = NumberRange.new(1, 2) },
	SLASH_SPARKS = { Sparks = NumberRange.new(3, 5), Pixels = NumberRange.new(0, 1) },
	LAND = {
		Puffs = NumberRange.new(1, 2),
		Chips = NumberRange.new(1, 2),
		Embers = NumberRange.new(2, 3),
		Flames = NumberRange.new(2, 4),
	},
	-- The rage's burst is thrown from this deep into it (AxeCore.Fury), RAGE_SIZE of its size there and whole at full
	-- fury, in RAGE_STEPS sizes: kitLayers keeps a copy of a template for every size it is asked for.
	RAGE_FROM = 0.35,
	RAGE_SIZE = 0.6,
	RAGE_STEPS = 2,
	-- The slash: SLASH_SEGMENTS Beams along the arc, at SLASH_HEIGHT over the holder's feet (the blade's), leaving the
	-- blade SLASH_FROM studs out and flying out at AxeCore's WAVE_SPEED to the reach. Each point of it is a band
	-- SLASH_THICK studs deep inside its outer edge as the blade throws it, thinning and cooling to nothing over
	-- SLASH_LIFE. Its outer edge is a line EDGE_WIDTH wide. Where it reaches the reach, the floor keeps a line REACH_WIDTH
	-- wide for REACH_LINGER. First person's starts SLASH_FROM_CLOSE out, ahead of the hands, and is CLOSE_THICK as deep.
	SLASH_SEGMENTS = 9,
	SLASH_HEIGHT = 2.4,
	SLASH_FROM = 4,
	SLASH_FROM_CLOSE = 6,
	SLASH_THICK = 5,
	CLOSE_THICK = 0.6,
	SLASH_LIFE = 0.4,
	EDGE_WIDTH = 0.35,
	REACH_WIDTH = 0.45,
	REACH_LINGER = 0.5,
	-- Under the floor's line a red heat GLOW_WIDTH wide, never more than GLOW_ALPHA lit, gone with the line.
	GLOW_WIDTH = 2.2,
	GLOW_ALPHA = 0.45,
	FLOOR_HEIGHT = 0.12,
	-- A sweep is this many times as deep by the combo's heat (none, full): each sweep of a combo is bigger than the
	-- last. It sheds sparks at SLASH_MARKS places along its arc as the blade passes each (SPARKS_OUT studs past where it
	-- leaves the blade) and kicks the floor up at each as it lands on its reach.
	SLASH_GROW = NumberRange.new(0.85, 1.4),
	SLASH_MARKS = 7,
	SPARKS_OUT = 1.5,
	-- The slam's burst and its square ring are drawn to SLAM_DRAWN studs (make_axe_effects_rbxmx.py's).
	SLAM_DRAWN = 11,
	-- The fissure: lit from its start as AxeCore's FISSURE_SPEED runs it out, held FISSURE_HOLD past its end, faded over
	-- FISSURE_FADE, an ember or two lifting off it every SMOULDER_EVERY while it is lit.
	FISSURE_HOLD = 0.9,
	FISSURE_FADE = 0.7,
	SMOULDER_EVERY = 0.07,
	-- A blade of light stands up out of each of the fissure's points as its front passes: SPIKE_HEIGHT tall (the
	-- first, the last; each up to SPIKE_JITTER off), SPIKE_WIDTH wide at the floor and nothing at its top, leaning up
	-- to SPIKE_LEAN studs off upright; up in SPIKE_RISE, held to SPIKE_HOLD, gone by SPIKE_GONE, sinking a little.
	SPIKE_HEIGHT = NumberRange.new(4, 9),
	SPIKE_JITTER = 0.25,
	SPIKE_WIDTH = 2.2,
	SPIKE_LEAN = 0.9,
	SPIKE_RISE = 0.07,
	SPIKE_HOLD = 0.16,
	SPIKE_GONE = 0.42,
	-- The floor the slam breaks (brokenFloor): a crater CRATER studs round its holder, of big rock for its width
	-- (CRATER_SIZE), standing CRATER_HOLD, left open ahead (no slab within CRATER_OPEN of the point CRATER_OPEN_AT
	-- ahead: the front 140 degrees), and both banks of the fissure from BANK_FROM ahead to its end: a chunk every
	-- BANK_EVERY studs, BANK_OUT past its dealt half width, leaning off it (its face turned to a point BANK_LEAN over the
	-- crack), rising as the front passes and standing BANK_HOLD, of the kit's BANK_WIDTHS narrowest widths (BANK_SHAPES
	-- chunks a width), the widest where it starts and narrower the further it runs (the slam losing its force); a cap
	-- of three of the narrowest across its end, CAP_OUT past it. At most SLABS chunks out at once, none for a slam over
	-- SLAB_RANGE studs from the camera.
	CRATER = 7,
	CRATER_SIZE = 0.7,
	CRATER_HOLD = 1.1,
	CRATER_OPEN_AT = 9,
	CRATER_OPEN = 9.5,
	BANK_FROM = 5,
	BANK_EVERY = 3.4,
	BANK_OUT = 0.7,
	BANK_LEAN = 1.6,
	BANK_HOLD = 0.9,
	CAP_OUT = 1.2,
	BANK_SHAPES = 4,
	BANK_WIDTHS = 5,
	SLABS = 160,
	SLAB_RANGE = 140,
	-- The floor's bricks thrown out of the impact: this many, fanned BRICK_FAN_DEG either side of the aim, this fast
	-- out and up. At most BRICKS in the air at once.
	BRICKS = 40,
	BRICKS_THROWN = NumberRange.new(10, 14),
	BRICK_FAN_DEG = 110,
	BRICK_OUT = NumberRange.new(12, 32),
	BRICK_LIFT = NumberRange.new(24, 46),
	-- The impact's light: this bright, this far, gone in LIGHT_SECONDS, LIGHT_UP studs over the floor; none for a slam
	-- over LIGHT_REACH studs from the camera.
	LIGHT_BRIGHTNESS = 0.48,
	LIGHT_RANGE = 34,
	LIGHT_SECONDS = 0.42,
	LIGHT_UP = 3,
	LIGHT_REACH = 120,
	-- First person draws a quarter of the size (VFX.md 46); the slam's burst and eruptions, ahead of the eye on the
	-- floor, CLOSE_SLAM of theirs (at 0.6 its glow and dust stood as a wall across the view).
	CLOSE_SCALE = 0.25,
	CLOSE_SLAM = 0.35,
	-- An ember off the edges every this many seconds deep in the rage (fewest, most), none while under EMBER_FROM of it.
	EMBER_SECONDS = NumberRange.new(0.05, 0.12),
	EMBER_FROM = 0.2,
	-- Flames off the head a second by the combo's heat (at its least, at its most), none under BLAZE_FROM of it; a
	-- tongue with one in BLAZE_TONGUES of them at full heat.
	BLAZE_RATE = NumberRange.new(12, 90),
	BLAZE_FROM = 0.05,
	BLAZE_TONGUES = 0.4,
	-- A soul flies home in SOUL_SECONDS (a little longer the further it starts), arcing up SOUL_ARC of its way's length
	-- and off to a side, its trail at SOUL_RATE pixels a second; it waits SOUL_DELAY after the kill.
	SOUL_SECONDS = 0.38,
	SOUL_PER_STUD = 0.012,
	SOUL_ARC = 0.18,
	SOUL_RATE = 70,
	SOUL_DELAY = 0.06,
	-- Souls in flight at once at most, so a crowd's worth of kills is a stream, not a wall.
	SOUL_MOST = 10,
	-- In the holder's own first person a soul comes home CLOSE_SOUL_AHEAD in front of the root and CLOSE_SOUL_UNDER
	-- under it (the hands), drawn CLOSE_SOUL of its size: home to the chest, under the eye, its trail filled the view.
	CLOSE_SOUL = 0.4,
	CLOSE_SOUL_AHEAD = 3,
	CLOSE_SOUL_UNDER = 1.2,
})

-- A slash's arc between two of its points, and what a Beam between them bends by for each stud of the arc's radius
-- (the control length that makes a cubic follow a circle).
local ARC_STEP = 2 * HALF / Tune.SLASH_SEGMENTS
local ARC_CONTROL = 4 / 3 * math.tan(ARC_STEP / 4)

-- A blade's ribbon: two attachments on its root and edge on a carrier riding the Handle.
type TEdge = { Carrier: Weld, Trail: Trail, IsOn: boolean }

-- A holder's embers and flames: an unseen box riding the axe's head, its emitters in it by name (Ember, the Blaze's
-- Flames and Tongues), each one's size as authored.
type TEmbers = {
	Box: BasePart,
	Weld: Weld,
	Emitters: { [string]: ParticleEmitter },
	Sizes: { [string]: NumberSequence },
	IsClose: boolean,
	-- The Handle it rides now, and flames owed (a rate over frames of any length).
	Host: BasePart?,
	Owed: number,
}

-- A sweep to draw: from the holder's `Feet` along the flat unit `Way`, on `Kind`'s side first, to `Reach`, tinted by
-- the holder's rage `Fury` and grown by the combo's `Heat` (both 0 to 1). `IsClose`: the holder's own first person.
export type TSweep = {
	Feet: Vector3,
	Way: Vector3,
	Kind: AxeCore.TSwingKind,
	Reach: number,
	Fury: number,
	Heat: number,
	IsClose: boolean,
}

-- A slam to draw: its fissure's `Points` on the floor (the impact first, jagged), its burst's `Radius`, the fissure's
-- `Length` from the holder's `Feet` along the flat unit `Way` and its dealt `HalfWidth`, the holder's rage `Fury`, the
-- floor's `Color` under them and what the floor is (`Params`: sightCast's, nil for the arena). `IsClose`: the holder's
-- own first person; `IsOwn`: the local player's own slam, which dims the whole view.
export type TBlow = {
	Points: { Vector3 },
	Radius: number,
	Length: number,
	HalfWidth: number,
	Feet: Vector3,
	Way: Vector3,
	Fury: number,
	Color: Color3,
	Params: RaycastParams?,
	IsClose: boolean,
	IsOwn: boolean,
}

-- A row of Beams end to end on a row of attachments (each Beam from its point to the next), the ribbon a slash, a
-- line, a ring or a crack is drawn with. Clears: the step of its fade each Beam was last written at (fadeBeam), none: hidden.
type TRow = { Beams: { Beam }, Ends: { Attachment }, Clears: { [number]: number } }

-- One sweep's slash: its band, its edge and its line on the floor (rows of SLASH_SEGMENTS), from the holder's `Feet`
-- along `Way`, on `Kind`'s side first, to `Reach`, tinted by `Fury`, thrown at `StartAt` (os.clock of the press).
type TSlash = {
	Band: TRow,
	Edge: TRow,
	Shade: TRow,
	Floor: TRow,
	Glow: TRow,
	Stain: TRow,
	-- Which points of its arc have crumbled.
	Crumbed: { boolean },
	Feet: Vector3,
	Way: Vector3,
	Kind: AxeCore.TSwingKind,
	Reach: number,
	Fury: number,
	From: number,
	Thick: number,
	StartAt: number,
	-- What its sparks and its landings are drawn at (first person's smaller), and which of its marks have shed their
	-- sparks and have landed (a bit each).
	Scale: number,
	Shed: number,
	Landed: number,
}

-- One slam's shockwave and fissure: the ring and the wall (rows closed round the impact `At`, out to `Radius`), and
-- the crack along `Points` (on the floor, the impact first, `Distances` from it), hit at `StartAt` (os.clock).
type TSlam = {
	Crack: TRow,
	Glow: TRow,
	At: Vector3,
	Radius: number,
	Points: { Vector3 },
	Distances: { number },
	Erupted: number,
	StartAt: number,
	Scale: number,
	Fury: number,
	-- Where each of the crack's points lies flat on the floor, how many of its stretches are lit, and the point drawn
	-- at the crack's front instead of its own place (nil: none).
	Frames: { CFrame },
	Lit: number,
	Moved: number?,
	-- The blade of light at each point after the impact (a row of one Beam), how tall it stands and which way it
	-- leans, and when the last of them has gone; when the crack next sheds an ember.
	Spikes: { TRow },
	Heights: { number },
	Leans: { Vector3 },
	SpikesUntil: number,
	NextSmoulderAt: number,
}

-- A soul of health on its way home: from where the body died to its holder's root (followed as it moves; `Ahead`
-- studs in front of it and `Under` below, for the holder's own first person), arcing off to `Side`, its trail an
-- emitter on `Attachment` drawn `Scale` of its size.
type TSoul = {
	From: Vector3,
	Holder: Model,
	Root: BasePart,
	Ahead: number,
	Under: number,
	Scale: number,
	Side: Vector3,
	StartAt: number,
	Seconds: number,
	Attachment: Attachment,
	Emitter: ParticleEmitter,
}

-- One edge-lit box out of a slam: its fill and its twelve edges on their joints, each edge's place in the box, the
-- box's foot `Base` and `Height`, when it stands, and the edges' colour last written.
type TBox = {
	Fill: motorParts.TMover,
	Bars: { motorParts.TMover },
	Offsets: { CFrame },
	Base: CFrame,
	Height: number,
	StartAt: number,
	Edge: Color3?,
}

-- A raised head drawing light in: the part it rides on `Host` at `Head` (in its space), from when.
type TGather = { Part: BasePart, Host: BasePart, Head: CFrame, StartAt: number, HasGlinted: boolean, IsOff: boolean }

local kit = kitLayers.New({
	Pool = true,
	Scorch = true,
	Under = true,
	Wash = true,
	Shock = true,
	Echo = true,
})
-- The floor it breaks up and the bricks it throws, each pool its cap; the slam's light.
local slabs = brokenFloor.NewPool("AxeSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("AxeBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightFrom, lightPeak = 0, 0
local edges: { [any]: { TEdge } } = {}
local embers: { [any]: TEmbers } = {}
local slashes: { TSlash } = {}
local slams: { TSlam } = {}
-- Rows done with, their Beams off, taken again by the next of their template and length.
local spareRows: { [string]: { TRow } } = {}
-- A slash's rows of one look all along (dye).
local EDGE_COLORS = ColorSequence.new(STEEL)
local SHADE_COLORS = ColorSequence.new(TAIL, DEEP)
local GLOW_COLORS = ColorSequence.new(FLAME, RED)
local STAIN_COLORS = ColorSequence.new(STAIN)
local souls: { TSoul } = {}
local spareSouls: { TSoul } = {}
local random = Random.new()

-- Bursts owed a beat after their blow (a slam's stages), run by Step when due.
local laters: fxLater.TCalls = {}
-- The view's dim, its own ColorCorrectionEffect, and how deep it is from when.
local dim: ColorCorrectionEffect? = nil
local dimFrom, dimDepth = 0, 0
-- The slams' boxes on their pool, and the raised heads drawing light in.
local boxParts = motorParts.NewPool("AxeBoxes", Tune.BOX_PARTS)
local boxes: { TBox } = {}
local gathers: { TGather } = {}

local function later(delay: number, run: () -> ())
	fxLater.Add(laters, os.clock() + delay, run)
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- A copy of template `name` placed at `at` (+Y along `up`), grown to `size`, or nil when the place lacks it.
local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- The kit's parts under folder `name`, in name order, kept in `into` once found (empty while the place lacks them).
local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local folder = templates()
	local found = if folder then folder:FindFirstChild(name) else nil
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

-- A light at `at` for LIGHT_SECONDS, `strength` of the slam's.
local function flash(at: Vector3, strength: number)
	local made, holder = light, lightHolder
	if not made or not holder then
		holder = Instance.new("Attachment")
		holder.Name = "AxeLight"
		holder.Parent = Workspace.Terrain
		made = Instance.new("PointLight")
		made.Shadows = false
		made.Color = PALE
		made.Parent = holder
		light, lightHolder = made, holder
	end
	holder.WorldPosition = at + Vector3.yAxis * Tune.LIGHT_UP
	made.Range = Tune.LIGHT_RANGE
	made.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	made.Enabled = true
	lightFrom, lightPeak = os.clock(), Tune.LIGHT_BRIGHTNESS * strength
end

-- ================================================================ Rows of Beams

-- A spare row of `count` Beams of template `name`, or a new one; nil while the place lacks the template.
local function takeRow(name: string, count: number): TRow?
	local spares = spareRows[name .. count]
	local spare = if spares then table.remove(spares) else nil
	if spare then return spare end
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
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
	return { Beams = beams, Ends = ends, Clears = {} }
end

local function giveRow(name: string, row: TRow?)
	if not row then return end
	for _, beam in row.Beams do
		beam.Enabled = false
	end
	table.clear(row.Clears)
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
local function paint(beam: Beam, t0: number, t1: number, c0: Color3, c1: Color3, w0: number, w1: number)
	local isShown = t0 < 0.99 or t1 < 0.99
	if beam.Enabled ~= isShown then beam.Enabled = isShown end
	if not isShown then return end
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, t0), NumberSequenceKeypoint.new(1, t1) })
	beam.Color = ColorSequence.new(c0, c1)
	beam.Width0 = w0
	beam.Width1 = w1
end

-- A row's fades are drawn in this many steps from solid to clear: a step is under what the eye tells apart, and a beam
-- on the step it was on is not written. A slash is six rows and a squad has eight out: painted whole each frame they were
-- most of the axe's 23 ms on the A13 (performance/bench/LOOP.md, 2026-12-30).
local FADE_STEPS = 64
local HIDDEN = FADE_STEPS * (FADE_STEPS + 1) + FADE_STEPS
-- Every fade made, by its two ends' steps: as it is, and at the floor's heat (GLOW_ALPHA of it).
local fades: { [number]: NumberSequence } = {}
local glowFades: { [number]: NumberSequence } = {}

-- Beam `index` of `row` from `t0` to `t1` clear along it, `lit` of that light at most (`made`: that lit's fades), hidden
-- when both ends are clear. Whether it is shown: its colours and widths are the caller's.
local function fadeBeam(
	row: TRow,
	index: number,
	t0: number,
	t1: number,
	made: { [number]: NumberSequence },
	lit: number
): boolean
	local from, to = math.round(t0 * FADE_STEPS), math.round(t1 * FADE_STEPS)
	local step = from * (FADE_STEPS + 1) + to
	local was = row.Clears[index] or HIDDEN
	if step == was then return step ~= HIDDEN end
	row.Clears[index] = step
	local beam = row.Beams[index]
	if step == HIDDEN then
		beam.Enabled = false
		return false
	end
	local sequence = made[step]
	if not sequence then
		sequence = NumberSequence.new(1 - lit + lit * from / FADE_STEPS, 1 - lit + lit * to / FADE_STEPS)
		made[step] = sequence
	end
	beam.Transparency = sequence
	if was == HIDDEN then beam.Enabled = true end
	return true
end

-- What of a row never changes while it is out: its colours along each Beam and its width (nil: written as it moves).
local function dye(row: TRow, colors: ColorSequence, width: number?)
	for _, beam in row.Beams do
		beam.Color = colors
		if width then
			beam.Width0 = width
			beam.Width1 = width
		end
	end
end

-- ================================================================ The swing

-- The blade has crossed the aim at `at` (the blade): a flash facing along the swing's flat `way`. `isClose`: the
-- holder's own first person.
function axeFx.Blow(at: Vector3, way: Vector3, isClose: boolean)
	burst("Chop", Tune.CHOP, at, way, if isClose then Tune.CLOSE_SCALE else 1)
end

-- A holder at rage `fury` (0 to 1) has swung: deep in it, red heat and embers round their `feet`.
function axeFx.Rage(feet: Vector3, fury: number)
	if fury < Tune.RAGE_FROM then return end
	local deep = math.round((fury - Tune.RAGE_FROM) / (1 - Tune.RAGE_FROM) * Tune.RAGE_STEPS) / Tune.RAGE_STEPS
	local size = Tune.RAGE_SIZE + (1 - Tune.RAGE_SIZE) * deep
	burst("Rage", Tune.RAGE, feet + Vector3.yAxis * Tune.FLOOR_HEIGHT, Vector3.yAxis, size)
end

-- A point of a slash's arc at `bearing` (radians off its way, + left), `radius` out from its feet and `height` up: the
-- arc's way on at it (toward its left edge) and out from its middle, so a Beam's ribbon on it lies flat across the arc.
local function arcFrame(slash: TSlash, bearing: number, radius: number, height: number): CFrame
	local way = slash.Way
	local left = Vector3.new(way.Z, 0, -way.X)
	local c, s = math.cos(bearing), math.sin(bearing)
	local out = way * c + left * s
	return CFrame.fromMatrix(slash.Feet + out * radius + Vector3.yAxis * height, left * c - way * s, out)
end

-- A new slash's rows put where they start: the band, its edge and its tail where they leave the blade, the floor's
-- line, its heat and the stain under them along the reach, where they stay; and what of them never changes.
-- (Their Attachments are Terrain's, at the origin: CFrame is world space, without WorldCFrame's walk up.)
local function laySlash(slash: TSlash)
	dye(slash.Edge, EDGE_COLORS, Tune.EDGE_WIDTH)
	dye(slash.Shade, SHADE_COLORS)
	dye(slash.Floor, ColorSequence.new(PALE, EMBER:Lerp(FLAME, slash.Fury)), Tune.REACH_WIDTH)
	dye(slash.Glow, GLOW_COLORS, Tune.GLOW_WIDTH)
	dye(slash.Stain, STAIN_COLORS, Tune.STAIN_WIDTH)
	local reach = slash.Reach
	local curve = ARC_CONTROL * reach
	for index = 1, Tune.SLASH_SEGMENTS + 1 do
		local bearing = -HALF + (index - 1) * ARC_STEP
		local start = arcFrame(slash, bearing, slash.From, Tune.SLASH_HEIGHT)
		slash.Band.Ends[index].CFrame = start
		slash.Edge.Ends[index].CFrame = start
		slash.Shade.Ends[index].CFrame = start
		slash.Floor.Ends[index].CFrame = arcFrame(slash, bearing, reach, Tune.FLOOR_HEIGHT)
		slash.Glow.Ends[index].CFrame = arcFrame(slash, bearing, reach, Tune.FLOOR_HEIGHT - 0.03)
		slash.Stain.Ends[index].CFrame = arcFrame(slash, bearing, reach - 0.6, Tune.FLOOR_HEIGHT - 0.06)
	end
	for index, floorBeam in slash.Floor.Beams do
		local glowBeam, stainBeam = slash.Glow.Beams[index], slash.Stain.Beams[index]
		floorBeam.CurveSize0, floorBeam.CurveSize1 = curve, curve
		glowBeam.CurveSize0, glowBeam.CurveSize1 = curve, curve
		stainBeam.CurveSize0, stainBeam.CurveSize1 = curve, curve
	end
end

-- A sweep pressed now: its slash flies out across the arc to its reach on AxeCore's beats.
function axeFx.Sweep(sweep: TSweep)
	local count = Tune.SLASH_SEGMENTS
	local band, edge, shade = takeRow("Slash", count), takeRow("SlashEdge", count), takeRow("SlashShade", count)
	local floor, glow, stain = takeRow("Reach", count), takeRow("ReachGlow", count), takeRow("ReachStain", count)
	if not band or not edge or not shade or not floor or not glow or not stain then
		giveRow("Slash", band)
		giveRow("SlashEdge", edge)
		giveRow("SlashShade", shade)
		giveRow("Reach", floor)
		giveRow("ReachGlow", glow)
		giveRow("ReachStain", stain)
		return
	end

	local isClose = sweep.IsClose
	local grow = Tune.SLASH_GROW
	local depth = Tune.SLASH_THICK * (grow.Min + (grow.Max - grow.Min) * sweep.Heat)
	local slash: TSlash = {
		Band = band,
		Edge = edge,
		Shade = shade,
		Floor = floor,
		Glow = glow,
		Stain = stain,
		Crumbed = {},
		Feet = sweep.Feet,
		Way = sweep.Way,
		Kind = sweep.Kind,
		Reach = sweep.Reach,
		Fury = sweep.Fury,
		From = if isClose then Tune.SLASH_FROM_CLOSE else Tune.SLASH_FROM,
		Thick = if isClose then depth * Tune.CLOSE_THICK else depth,
		StartAt = os.clock(),
		Scale = if isClose then Tune.CLOSE_SCALE * 2 else 1,
		Shed = 0,
		Landed = 0,
	}
	laySlash(slash)
	slashes[#slashes + 1] = slash
end

-- A body a swing went through, its chest at `at`: a bar of light across the cut (the swing's flat `way`), sparks
-- and pixels thrown on along it.
function axeFx.Gash(at: Vector3, way: Vector3, isClose: boolean)
	burst("Gash", Tune.GASH, at, way, if isClose then 0.6 else 1)
end

-- The floor a slam breaks: a crater round its holder left open ahead, both banks of its fissure and a cap across its
-- end, each chunk rising as the shock or the crack's front reaches it; and the floor's bricks thrown out of the impact.
-- In `into` (another world's pools on its flat floor: minotaurFx.TRubble, a shop show's) or the match's.
function axeFx.BreakFloor(blow: TBlow, into: { Slabs: brokenFloor.TPool, Bricks: thrownPieces.TPool }?)
	local at = blow.Points[1]
	local distance = if into then 0 else (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	local feet, way, color, params = blow.Feet, blow.Way, blow.Color, blow.Params
	local side = Vector3.new(-way.Z, 0, way.X)
	local slabPool = if into then into.Slabs else slabs
	local brickPool = if into then into.Bricks else bricks

	local thrown = partsOf("Debris", debris)
	if #thrown > 0 then
		if not into then brickPool.FloorParams = params end
		local fan = math.rad(Tune.BRICK_FAN_DEG)
		for _ = 1, thrownPieces.Allowed(brickPool, roll(Tune.BRICKS_THROWN), distance) do
			local turn = random:NextNumber(-fan, fan)
			local out = way * math.cos(turn) + side * math.sin(turn)
			thrownPieces.Throw(
				brickPool,
				thrown[random:NextInteger(1, #thrown)],
				color,
				at + out * random:NextNumber(0, 2) + Vector3.yAxis * 0.6,
				out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
					+ Vector3.yAxis * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
				at.Y
			)
		end
	end

	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 or distance > Tune.SLAB_RANGE then return end
	if not into then slabPool.Params = params end
	brokenFloor.Crater(slabPool, chunks, feet, color, Tune.CRATER, Tune.CRATER_HOLD, {
		OpenAt = feet + way * Tune.CRATER_OPEN_AT,
		OpenRadius = Tune.CRATER_OPEN,
		Size = Tune.CRATER_SIZE,
	})

	-- The banks: big where the crack starts, smaller the further it runs (the chunks come BANK_SHAPES to a width,
	-- narrowest first; the banks stand the first BANK_WIDTHS widths of them).
	local length = blow.Length
	local out = blow.HalfWidth + Tune.BANK_OUT
	local pairsCount = math.max(math.floor((length - Tune.BANK_FROM) / Tune.BANK_EVERY), 1)
	local shapes = Tune.BANK_SHAPES
	for index = 0, pairsCount do
		local share = index / pairsCount
		local along = Tune.BANK_FROM + (length - Tune.BANK_FROM) * share
		local first = math.floor((1 - share) * (Tune.BANK_WIDTHS - 0.01)) * shapes
		local delay = math.max(along - AxeTune.SLAM_AHEAD, 0) / AxeTune.FISSURE_SPEED
		local crack = feet + way * along
		for sign = -1, 1, 2 do
			brokenFloor.Push(
				slabPool,
				chunks[math.min(first + random:NextInteger(1, shapes), #chunks)],
				color,
				crack + way * random:NextNumber(-0.7, 0.7) + side * (sign * (out + random:NextNumber(-0.2, 0.5))),
				crack + Vector3.yAxis * Tune.BANK_LEAN,
				delay,
				Tune.BANK_HOLD + random:NextNumber(0, 0.5)
			)
		end
	end
	-- The cap: where the crack ends, and so where its damage does.
	local last = feet + way * length
	local capDelay = math.max(length - AxeTune.SLAM_AHEAD, 0) / AxeTune.FISSURE_SPEED
	for across = -1, 1 do
		brokenFloor.Push(
			slabPool,
			chunks[math.min(random:NextInteger(1, shapes), #chunks)],
			color,
			last + way * (Tune.CAP_OUT - math.abs(across) * 0.9) + side * (across * out * 0.62),
			last - way * 4 + Vector3.yAxis * Tune.BANK_LEAN,
			capDelay,
			Tune.BANK_HOLD + random:NextNumber(0.2, 0.6)
		)
	end
end

-- The view dimmed and drained a moment (the holder's own), so the light reads over a bright floor.
local function dimView(strength: number)
	local made = dim
	if not made then
		made = Instance.new("ColorCorrectionEffect")
		made.Name = "AxeDim"
		made.Parent = Lighting
		dim = made
	end
	made.Enabled = true
	dimFrom, dimDepth = os.clock(), strength
end

-- An edge-lit box `size` big: its fill and a bar of light along each of its twelve edges, taken from the pool and
-- scaled by their meshes; nil when the templates are missing or the pool is out.
local function newBox(size: Vector3): TBox?
	local folder = templates()
	local fillTemplate = if folder then folder:FindFirstChild("BoxFill") else nil
	local edgeTemplate = if folder then folder:FindFirstChild("BoxEdge") else nil
	if not fillTemplate or not fillTemplate:IsA("BasePart") then return nil end
	if not edgeTemplate or not edgeTemplate:IsA("BasePart") then return nil end
	local fill = motorParts.Take(boxParts, fillTemplate)
	if not fill then return nil end

	local thick = Tune.BOX_EDGE
	local half = size / 2
	local bars, offsets = table.create(12), table.create(12)
	local count = 0
	for axis, along in BOX_AXES do
		local a, b = BOX_AXES[axis % 3 + 1], BOX_AXES[(axis + 1) % 3 + 1]
		local length = (size * along).Magnitude + thick
		for sa = -1, 1, 2 do
			for sb = -1, 1, 2 do
				local bar = motorParts.Take(boxParts, edgeTemplate)
				if not bar then
					motorParts.Release(boxParts, fill)
					for _, taken in bars do
						motorParts.Release(boxParts, taken)
					end
					return nil
				end
				local mesh = bar.Mesh
				if mesh then mesh.Scale = along * length + (a + b) * thick end
				count += 1
				bars[count] = bar
				offsets[count] = CFrame.new(a * (half * a).Magnitude * sa + b * (half * b).Magnitude * sb)
			end
		end
	end
	local fillMesh = fill.Mesh
	if fillMesh then fillMesh.Scale = size end

	return {
		Fill = fill,
		Bars = bars,
		Offsets = offsets,
		Base = CFrame.identity,
		Height = size.Y,
		StartAt = 0,
		Edge = nil,
	}
end

-- Boxes out of the impact at `at`, fanned ahead along `way`: whole a beat after the flash, then sinking away.
local function standBoxes(at: Vector3, way: Vector3, scale: number)
	local side = Vector3.new(-way.Z, 0, way.X)
	for index = 1, Tune.BOXES do
		local turn = math.rad(-100 + 200 * (index - 0.5) / Tune.BOXES + random:NextNumber(-14, 14))
		local out = way * math.cos(turn) + side * math.sin(turn)
		local size = Vector3.new(random:NextNumber(2, 3.8), random:NextNumber(3.2, 6.4), random:NextNumber(1.8, 3.2))
			* scale
		local box = newBox(size)
		if not box then return end
		local foot = at + out * random:NextNumber(1.6, 4.4) * scale
		box.Base = CFrame.lookAt(foot, foot + out)
			* CFrame.Angles(math.rad(random:NextNumber(4, 13)), math.rad(random:NextNumber(-25, 25)), 0)
		box.StartAt = os.clock() + Tune.BOX_AT + random:NextNumber(0, 0.03)
		boxes[#boxes + 1] = box
	end
end

-- One slam's boxes ahead of it, a part a call: true once they are.
local function warmBoxes(): boolean
	local folder = templates()
	local fill = if folder then folder:FindFirstChild("BoxFill") else nil
	local edge = if folder then folder:FindFirstChild("BoxEdge") else nil
	if not fill or not fill:IsA("BasePart") or not edge or not edge:IsA("BasePart") then return true end
	return motorParts.WarmFree(boxParts, fill, Tune.BOXES, 1)
		and motorParts.WarmFree(boxParts, edge, Tune.BOXES * 12, 1)
end

builtAhead.Add("AxeFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end, warmBoxes)

local function stepBoxes(now: number)
	for index = #boxes, 1, -1 do
		local box = boxes[index]
		local t = now - box.StartAt
		if t >= Tune.BOX_GONE then
			motorParts.Release(boxParts, box.Fill)
			for _, bar in box.Bars do
				motorParts.Release(boxParts, bar)
			end
			boxes[index] = boxes[#boxes]
			boxes[#boxes] = nil
			continue
		end
		-- Up out of the floor in a blink (a little past and back), held, then sinking faster and faster.
		local height = box.Height
		local shown = if t < 0
			then 0
			elseif t < Tune.BOX_POP then 1.08 * t / Tune.BOX_POP
			elseif t < Tune.BOX_HOLD then 1.08 - 0.08 * math.min((t - Tune.BOX_POP) / 0.04, 1)
			else 1 - ((t - Tune.BOX_HOLD) / (Tune.BOX_GONE - Tune.BOX_HOLD)) ^ 2
		local frame = box.Base * CFrame.new(0, height * (shown - 0.5), 0)
		local sink = math.clamp((t - Tune.BOX_HOLD) / (Tune.BOX_GONE - Tune.BOX_HOLD), 0, 1)
		local edge = if t < Tune.BOX_POP + 0.04 then STEEL else PALE:Lerp(EMBER, sink)
		local isRecoloured = edge ~= box.Edge
		box.Edge = edge
		box.Fill.Joint.Transform = frame
		for at, bar in box.Bars do
			bar.Joint.Transform = frame * box.Offsets[at]
			if isRecoloured then bar.Part.Color = edge end
		end
	end
end

-- The slam's head has hit the floor (`blow.Points[1]`): its first frame's picture, then in beats its ring, its body
-- and shell, the floor broken and its bricks, a flat ring of dust; boxes out of the impact; the holder's view dimmed a
-- moment; and its crack running on forward on AxeCore's beat with its blades of light (the user's pick, 2026-12-05:
-- kept as they were when the rest changed).
function axeFx.Slam(blow: TBlow)
	local points, radius, fury = blow.Points, blow.Radius, blow.Fury
	local at = points[1]
	local scale = if blow.IsClose then Tune.CLOSE_SLAM else 1
	local size = radius / Tune.SLAM_DRAWN * scale
	for _, stage in Tune.SLAM_STAGES do
		if stage.At == 0 then
			burst("Slam", stage.Layers, at, Vector3.yAxis, size)
		else
			later(stage.At, function()
				burst("Slam", stage.Layers, at, Vector3.yAxis, size)
			end)
		end
	end
	axeFx.Rage(at, fury)
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude <= Tune.LIGHT_REACH then flash(at, scale) end
	if blow.IsOwn then dimView(scale) end
	standBoxes(at, blow.Way, scale)
	later(Tune.RING_AT, function()
		burst("Ring", Tune.RING, at + Vector3.yAxis * Tune.FLOOR_HEIGHT, Vector3.yAxis, size)
	end)
	later(Tune.FLOOR_AT, function()
		axeFx.BreakFloor(blow)
	end)
	later(Tune.DUST_AT, function()
		for index = 1, Tune.DUST_PUFFS do
			local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
			burst(
				"DustFlat",
				Tune.DUST_FLAT,
				at + Vector3.yAxis * 0.9,
				Vector3.new(math.cos(angle), 0.05, math.sin(angle))
			)
		end
	end)
	later(Tune.CRUMBS_AT, function()
		local half = radius * 0.7071
		for edge = 0, 3 do
			for step = -1, 1 do
				local along = step * half * 0.62 + random:NextNumber(-0.6, 0.6)
				local offset = if edge == 0
					then Vector3.new(along, 0, half)
					elseif edge == 1 then Vector3.new(along, 0, -half)
					elseif edge == 2 then Vector3.new(half, 0, along)
					else Vector3.new(-half, 0, along)
				burst("RingCrumbs", Tune.RING_CRUMBS, at + offset + Vector3.yAxis * 0.3, Vector3.yAxis)
			end
		end
	end)

	-- The crack laid flat along its points, where it stays: only the stretch at its front moves.
	local segments = #points - 1
	local crack, glow = takeRow("Fissure", segments), takeRow("FissureGlow", segments)
	if not crack or not glow then
		giveRow("Fissure", crack)
		giveRow("FissureGlow", glow)
		return
	end
	local distances, frames = table.create(#points), table.create(#points)
	local along = 0
	for index, point in points do
		local before = points[index - 1]
		if before then
			along += ((point - before) * FLAT_XZ).Magnitude
		end
		distances[index] = along
		local toward = points[index + 1] or point + (point - before)
		local frame = CFrame.lookAt(point, Vector3.new(toward.X, point.Y, toward.Z))
		local flat = CFrame.fromMatrix(point + Vector3.yAxis * Tune.FLOOR_HEIGHT, frame.LookVector, frame.RightVector)
		frames[index] = flat
		crack.Ends[index].WorldCFrame = flat
		glow.Ends[index].WorldCFrame = flat
	end

	-- A blade of light for each point after the impact, taller the further the crack has run.
	local spikes, heights, leans = table.create(segments), table.create(segments), table.create(segments)
	local side = Vector3.new(-blow.Way.Z, 0, blow.Way.X)
	for index = 1, segments do
		local spike = takeRow("Spike", 1)
		if not spike then break end
		local share = if segments > 1 then (index - 1) / (segments - 1) else 1
		local tall = Tune.SPIKE_HEIGHT.Min + (Tune.SPIKE_HEIGHT.Max - Tune.SPIKE_HEIGHT.Min) * share
		spikes[index] = spike
		heights[index] = tall * (1 + random:NextNumber(-Tune.SPIKE_JITTER, Tune.SPIKE_JITTER)) * scale
		leans[index] = (side * random:NextNumber(-1, 1) + blow.Way * random:NextNumber(0, 0.6))
			* Tune.SPIKE_LEAN
			* scale
	end
	slams[#slams + 1] = {
		Crack = crack,
		Glow = glow,
		At = at,
		Radius = radius,
		Points = points,
		Distances = distances,
		Erupted = 1,
		StartAt = os.clock(),
		Scale = scale,
		Fury = fury,
		Frames = frames,
		Lit = 0,
		Moved = nil,
		Spikes = spikes,
		Heights = heights,
		Leans = leans,
		SpikesUntil = along / AxeTune.FISSURE_SPEED + Tune.SPIKE_GONE,
		NextSmoulderAt = 0,
	}
end

-- The slam is raised: the axe's head (`head` in the space of `host`, the Handle it is drawn with) draws light in,
-- glints, and waits for the blow. Not in the holder's own first person (it would fill the view).
function axeFx.Raise(host: BasePart, head: CFrame, isClose: boolean)
	if isClose then return end
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Gather") else nil
	if not template or not template:IsA("BasePart") then return end
	local part = template:Clone()
	local weld = heldRide.Weld(part)
	heldRide.Place(weld, host, CFrame.identity, head)
	part.Parent = Workspace
	for name, rate in Tune.GATHER_RATES do
		local emitter = part:FindFirstChild(name)
		if emitter and emitter:IsA("ParticleEmitter") then
			emitter.Rate = rate
			emitter.Enabled = true
		end
	end
	gathers[#gathers + 1] =
		{ Part = part, Host = host, Head = head, StartAt = os.clock(), HasGlinted = false, IsOff = false }
end

local function stepGathers(now: number)
	for index = #gathers, 1, -1 do
		local gather = gathers[index]
		local t = now - gather.StartAt
		if not gather.HasGlinted and t >= Tune.GLINT_AT then
			gather.HasGlinted = true
			burst("Glint", Tune.GLINT, (gather.Host.CFrame * gather.Head).Position, Vector3.yAxis)
		end
		if not gather.IsOff and t >= Tune.GATHER_SECONDS then
			gather.IsOff = true
			for _, child in gather.Part:GetChildren() do
				if child:IsA("ParticleEmitter") then child.Enabled = false end
			end
		end
		if t < Tune.GATHER_SECONDS + 0.5 and gather.Host.Parent then continue end
		gather.Part:Destroy()
		gathers[index] = gathers[#gathers]
		gathers[#gathers] = nil
	end
end

-- The ribbons behind both blades of the axe held by `key` (a character), riding `host` (the Handle it is drawn with):
-- `blades` is each blade's root and edge in the Handle's space (root 1, edge 1, root 2, edge 2); lit only while
-- `isCutting` (axeMotion.IsCutting).
function axeFx.Edges(key: any, host: BasePart, blades: { Vector3 }, isCutting: boolean)
	local pair = edges[key]
	if not pair then
		local folder = templates()
		local template = if folder then folder:FindFirstChild("Edge") else nil
		if not template or not template:IsA("Trail") then return end
		pair = {}
		for index = 1, 2 do
			local carrier, carried = heldRide.Carrier("AxeEdge")
			local rootAttachment = Instance.new("Attachment")
			rootAttachment.CFrame = CFrame.new(blades[index * 2 - 1])
			rootAttachment.Parent = carrier
			local tipAttachment = Instance.new("Attachment")
			tipAttachment.CFrame = CFrame.new(blades[index * 2])
			tipAttachment.Parent = carrier
			local trail = template:Clone()
			trail.Attachment0 = rootAttachment
			trail.Attachment1 = tipAttachment
			trail.Enabled = false
			trail.Parent = Workspace.Terrain
			pair[index] = { Carrier = carried, Trail = trail, IsOn = false }
		end
		edges[key] = pair
	end

	for _, edge in pair do
		heldRide.Carry(edge.Carrier, host)
		if isCutting == edge.IsOn then continue end
		edge.IsOn = isCutting
		edge.Trail.Enabled = isCutting
	end
end

-- The axe held by `key` has grown or shrunk with its body: its ribbons are laid on `blades` (as Edges takes them) and
-- its ember box rides the head where the next Head puts it, a ribbon that is lit staying lit.
function axeFx.Resize(key: any, blades: { Vector3 })
	local pair = edges[key]
	if pair then
		for index, edge in pair do
			local rootAttachment, tipAttachment = edge.Trail.Attachment0, edge.Trail.Attachment1
			if rootAttachment then rootAttachment.CFrame = CFrame.new(blades[index * 2 - 1]) end
			if tipAttachment then tipAttachment.CFrame = CFrame.new(blades[index * 2]) end
		end
	end
	local found = embers[key]
	if found then found.Host = nil end
end

-- The holder `key` has put the axe away: its ribbons and embers go.
function axeFx.Drop(key: any)
	local box = embers[key]
	if box then
		embers[key] = nil
		box.Box:Destroy()
	end
	local pair = edges[key]
	if pair then
		edges[key] = nil
		for _, edge in pair do
			edge.Trail:Destroy()
			local carrier = edge.Carrier.Part1
			if carrier then carrier:Destroy() end
		end
	end
end

-- ================================================================ The head's embers and flames

local function embersOf(key: any): TEmbers?
	local found = embers[key]
	if found then return found end
	local folder = templates()
	local ember = if folder then folder:FindFirstChild("Ember") else nil
	local source = if ember then ember:FindFirstChildOfClass("ParticleEmitter") else nil
	if not folder or not source then return nil end

	local box = Instance.new("Part")
	box.Name = "AxeEmbers"
	box.Transparency = 1
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	local emitters, sizes = {}, {}
	local function add(name: string, from: Instance)
		local emitter = from:Clone() :: ParticleEmitter
		emitter.Parent = box
		emitters[name] = emitter
		sizes[name] = emitter.Size
	end
	add("Ember", source)
	local blaze = folder:FindFirstChild("Blaze")
	for _, child in if blaze then blaze:GetChildren() else {} do
		if child:IsA("ParticleEmitter") then add(child.Name, child) end
	end
	found = {
		Box = box,
		Weld = heldRide.Weld(box),
		Emitters = emitters,
		Sizes = sizes,
		IsClose = false,
		Host = nil,
		Owed = 0,
	}
	embers[key] = found
	return found
end

-- `key`'s ember box riding `host` at `head` (the axe's head in the Handle's space), `size` big: where its embers and
-- flames are born.
function axeFx.Head(key: any, host: BasePart, head: CFrame, size: Vector3, isClose: boolean)
	local found = embersOf(key)
	if not found then return end
	if found.Host ~= host then
		local box = found.Box
		found.Host = host
		heldRide.Place(found.Weld, host, CFrame.identity, head)
		box.Size = size
		if not box.Parent then box.Parent = Workspace end
	end
	if isClose == found.IsClose then return end
	found.IsClose = isClose
	local scale = if isClose then Tune.CLOSE_SCALE * 2 else 1
	for name, emitter in found.Emitters do
		local keys = found.Sizes[name].Keypoints
		local scaled = table.create(#keys)
		for index, point in keys do
			scaled[index] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
		end
		emitter.Size = NumberSequence.new(scaled)
	end
end

-- An ember off `key`'s edges, somewhere in its box.
function axeFx.Ember(key: any)
	local found = embers[key]
	if found then fxBudget.Emit(found.Emitters.Ember, 1) end
end

-- Seconds to the next ember at rage `fury` (0 to 1); math.huge while it is too shallow for any.
function axeFx.EmberGap(fury: number): number
	if fury < Tune.EMBER_FROM then return math.huge end
	local share = (fury - Tune.EMBER_FROM) / (1 - Tune.EMBER_FROM)
	local most, fewest = Tune.EMBER_SECONDS.Min, Tune.EMBER_SECONDS.Max * 4
	return random:NextNumber(0.8, 1.2) * (fewest + (most - fewest) * share)
end

-- `dt` seconds of flames off `key`'s head at the combo's `heat` (0 to 1), a tongue with some of them the hotter it is.
function axeFx.Blaze(key: any, heat: number, dt: number)
	local found = embers[key]
	if not found or heat < Tune.BLAZE_FROM then return end
	local rate = Tune.BLAZE_RATE
	local owed = found.Owed + (rate.Min + (rate.Max - rate.Min) * heat) * dt
	local count = math.floor(owed)
	found.Owed = owed - count
	if count == 0 then return end
	local flames, tongues = found.Emitters.Flames, found.Emitters.Tongues
	if flames then fxBudget.Emit(flames, count) end
	if tongues and random:NextNumber() < heat * Tune.BLAZE_TONGUES * count then fxBudget.Emit(tongues, 1) end
end

-- ================================================================ Souls of health

-- A spare soul, or a new one on the kit's Mote; nil while the place lacks it.
local function takeSoul(): TSoul?
	local spare = table.remove(spareSouls)
	if spare then return spare end
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Mote") else nil
	local source = if template then template:FindFirstChildOfClass("ParticleEmitter") else nil
	if not source then return nil end
	local attachment = Instance.new("Attachment")
	attachment.Parent = Workspace.Terrain
	local emitter = source:Clone()
	emitter.Rate = Tune.SOUL_RATE
	emitter.Enabled = false
	emitter.Parent = attachment
	return {
		From = Vector3.zero,
		Holder = nil :: any,
		Root = nil :: any,
		Ahead = 0,
		Under = 0,
		Scale = 1,
		Side = Vector3.zero,
		StartAt = 0,
		Seconds = 0,
		Attachment = attachment,
		Emitter = emitter,
	}
end

-- A body killed with its chest at `from` sends a soul of health home into `holder` (its root `root`). `isClose`: the
-- holder's own first person, whose eye is over the root: there it comes home to the hands, in front and below, smaller.
function axeFx.Soul(from: Vector3, holder: Model, root: BasePart, isClose: boolean)
	if #souls >= Tune.SOUL_MOST then return end
	local soul = takeSoul()
	if not soul then return end
	local scale = if isClose then Tune.CLOSE_SOUL else 1
	if scale ~= soul.Scale then
		local keys = soul.Emitter.Size.Keypoints
		local sized = table.create(#keys)
		for index, point in keys do
			sized[index] = NumberSequenceKeypoint.new(
				point.Time,
				point.Value * scale / soul.Scale,
				point.Envelope * scale / soul.Scale
			)
		end
		soul.Emitter.Size = NumberSequence.new(sized)
		soul.Scale = scale
	end
	soul.Ahead = if isClose then Tune.CLOSE_SOUL_AHEAD else 0
	soul.Under = if isClose then Tune.CLOSE_SOUL_UNDER else -0.5
	local way = root.Position - from
	local side = Vector3.yAxis:Cross(way * FLAT_XZ)
	soul.From = from
	soul.Holder = holder
	soul.Root = root
	soul.Side = if side.Magnitude > 1e-3 then side.Unit * random:NextNumber(-1, 1) else Vector3.zero
	soul.StartAt = os.clock() + Tune.SOUL_DELAY + random:NextNumber(0, 0.08)
	soul.Seconds = Tune.SOUL_SECONDS + way.Magnitude * Tune.SOUL_PER_STUD
	soul.Attachment.WorldPosition = from
	souls[#souls + 1] = soul
end

-- Where a soul is a share `t` of its way home: an arc up and off to its side, sped up as it nears.
local function soulHome(soul: TSoul): Vector3
	local root = soul.Root
	return root.Position + root.CFrame.LookVector * soul.Ahead - Vector3.yAxis * soul.Under
end

local function soulAt(soul: TSoul, t: number): Vector3
	local to = soulHome(soul)
	local way = to - soul.From
	local eased = t * t * (3 - 2 * t) * 0.4 + t * t * 0.6
	local lift = math.sin(t * math.pi) * way.Magnitude * Tune.SOUL_ARC
	return soul.From + way * eased + (Vector3.yAxis + soul.Side * 0.8) * lift
end

local function stepSouls(now: number)
	for index = #souls, 1, -1 do
		local soul = souls[index]
		if now < soul.StartAt then continue end
		local isGone = not soul.Root.Parent
		local t = if isGone then 1 else math.clamp((now - soul.StartAt) / soul.Seconds, 0, 1)
		if not isGone then
			soul.Attachment.WorldPosition = soulAt(soul, t)
			if not soul.Emitter.Enabled then soul.Emitter.Enabled = true end
		end
		if t < 1 then continue end
		soul.Emitter.Enabled = false
		souls[index] = souls[#souls]
		souls[#souls] = nil
		spareSouls[#spareSouls + 1] = soul
		if isGone then continue end
		burst("Mend", Tune.MEND, soulHome(soul), Vector3.yAxis, soul.Scale)
		local onMended = axeFx.OnMended
		if onMended then onMended(soul.Holder) end
	end
end

-- ================================================================ The slash and the slam

-- How a point of the slash `age` seconds after the blade threw it looks: its band's transparency and depth, and its
-- colour: white-hot only where it was just thrown, fire through its middle, ending in the hue's dark while it is
-- still solid, then cut.
local function slashLook(slash: TSlash, age: number): (number, number, Color3)
	if age < 0 then return 1, 0, STEEL end
	local share = math.clamp(age / Tune.SLASH_LIFE, 0, 1)
	local fire = FLAME:Lerp(RED, slash.Fury)
	local color = if share < 0.1
		then STEEL:Lerp(PALE, share / 0.1)
		elseif share < 0.3 then PALE:Lerp(EMBER, (share - 0.1) / 0.2)
		elseif share < 0.55 then EMBER:Lerp(fire, (share - 0.3) / 0.25)
		else fire:Lerp(DEEP, (share - 0.55) / 0.45)
	local alpha = if share < 0.72 then 0.05 + 0.2 * share / 0.72 else 0.25 + 0.75 * ((share - 0.72) / 0.28) ^ 1.5
	return alpha, slash.Thick * (1 - share) ^ 0.6, color
end

-- One slash's frame `t` seconds after its press; false once it is done. Each point of the arc is thrown as the blade
-- passes its bearing and flies out to the reach. Behind the band a deep tail trails, a little longer lived; where
-- the band dies it crumbles into pixels; where it lands the floor keeps its line and its heat over a dark stain that
-- outlasts them.
local function stepSlash(slash: TSlash, t: number): boolean
	local reach, from, kind = slash.Reach, slash.From, slash.Kind
	local flight = (reach - from) / AxeTune.WAVE_SPEED
	local band, edge, shade = slash.Band, slash.Edge, slash.Shade
	local floor, glow, stain = slash.Floor, slash.Glow, slash.Stain
	local shadeLife = Tune.SLASH_LIFE * 1.15
	local isAlive = false
	local lastFloor, lastStain = 1, 1
	local lastAlpha, lastThick, lastColor, lastRadius, wasFlying = 1, 0, STEEL, from, false
	local lastShadeAlpha, lastShadeThick, lastShadeRadius, wasShaded = 1, 0, from, false

	for index = 1, Tune.SLASH_SEGMENTS + 1 do
		local bearing = -HALF + (index - 1) * ARC_STEP
		local age = t - sweepAt(kind, bearing, 0)
		local radius = math.clamp(from + math.max(age, 0) * AxeTune.WAVE_SPEED, from, reach)
		local alpha, thick, color = slashLook(slash, age)
		local isFlying = age >= 0 and alpha < 1
		local shadeShare = math.clamp(age / shadeLife, 0, 1)
		local isShaded = age >= 0.03 and shadeShare < 1
		local shadeAlpha = if isShaded then 0.2 + 0.8 * shadeShare ^ 1.8 else 1
		local shadeThick = slash.Thick * (0.5 + 0.6 * shadeShare) * (1 - shadeShare) ^ 0.35
		local shadeRadius = math.max(radius - thick - shadeThick * 0.4, from * 0.5)
		local floorAge = age - flight
		local floorAlpha = if floorAge < 0 then 1 else math.clamp(0.15 + 0.85 * floorAge / Tune.REACH_LINGER, 0, 1)
		-- The stain: eased in as the slash lands, held, then gone: longer than the line it lies under.
		local stainAlpha = if floorAge < 0
			then 1
			elseif floorAge < 0.08 then 1 - 0.5 * floorAge / 0.08
			else math.clamp(0.5 + 0.5 * (floorAge - Tune.STAIN_HOLD) / Tune.STAIN_FADE, 0.5, 1)
		if age < 0 or isFlying or isShaded or stainAlpha < 1 then isAlive = true end
		if isFlying then
			band.Ends[index].CFrame = arcFrame(slash, bearing, radius - thick / 2, Tune.SLASH_HEIGHT)
			edge.Ends[index].CFrame = arcFrame(slash, bearing, radius, Tune.SLASH_HEIGHT)
		end
		if isShaded then shade.Ends[index].CFrame = arcFrame(slash, bearing, shadeRadius, Tune.SLASH_HEIGHT - 0.08) end

		-- The tail breaking up where the band dies.
		if age >= Tune.SLASH_LIFE * 0.5 and not slash.Crumbed[index] then
			slash.Crumbed[index] = true
			-- Twice a Beam: on its point, and half way back to the last.
			for half = 0, if index > 1 then 1 else 0 do
				local frame = arcFrame(slash, bearing - half * ARC_STEP / 2, radius - thick * 0.5, Tune.SLASH_HEIGHT)
				burst("SlashCrumbs", Tune.SLASH_CRUMBS, frame.Position, frame.UpVector, slash.Scale)
			end
		end

		if index > 1 then
			local before = index - 1
			local bandBeam, edgeBeam, shadeBeam = band.Beams[before], edge.Beams[before], shade.Beams[before]
			if fadeBeam(band, before, lastAlpha, alpha, fades, 1) then
				bandBeam.Color = ColorSequence.new(lastColor, color)
				bandBeam.Width0 = lastThick
				bandBeam.Width1 = thick
			end
			fadeBeam(edge, before, lastAlpha * 0.6 + 0.4 * lastAlpha ^ 3, alpha * 0.6 + 0.4 * alpha ^ 3, fades, 1)
			if fadeBeam(shade, before, lastShadeAlpha, shadeAlpha, fades, 1) then
				shadeBeam.Width0 = lastShadeThick
				shadeBeam.Width1 = shadeThick
			end
			fadeBeam(floor, before, lastFloor, floorAlpha, fades, 1)
			fadeBeam(glow, before, lastFloor, floorAlpha, glowFades, Tune.GLOW_ALPHA)
			fadeBeam(stain, before, lastStain, stainAlpha, fades, 1)
			if isFlying or wasFlying then
				local curve = ARC_CONTROL * (lastRadius + radius) / 2
				bandBeam.CurveSize0, bandBeam.CurveSize1 = curve, curve
				edgeBeam.CurveSize0, edgeBeam.CurveSize1 = curve, curve
			end
			if isShaded or wasShaded then
				local curve = ARC_CONTROL * (lastShadeRadius + shadeRadius) / 2
				shadeBeam.CurveSize0, shadeBeam.CurveSize1 = curve, curve
			end
		end
		lastAlpha, lastThick, lastColor, lastRadius, wasFlying = alpha, thick, color, radius, isFlying
		lastShadeAlpha, lastShadeThick, lastShadeRadius, wasShaded = shadeAlpha, shadeThick, shadeRadius, isShaded
		lastFloor, lastStain = floorAlpha, stainAlpha
	end

	-- Sparks shed where the blade has just thrown the slash, and the floor kicked up where it has just landed.
	local marks = Tune.SLASH_MARKS
	if slash.Landed == bit32.lshift(1, marks) - 1 then return isAlive end
	for mark = 1, marks do
		local bit = bit32.lshift(1, mark - 1)
		local hasShed, hasLanded = bit32.band(slash.Shed, bit) ~= 0, bit32.band(slash.Landed, bit) ~= 0
		if hasShed and hasLanded then continue end
		local bearing = -HALF + (mark - 0.5) * 2 * HALF / marks
		local age = t - sweepAt(kind, bearing, 0)
		if age < 0 then continue end
		if not hasShed then
			slash.Shed = bit32.bor(slash.Shed, bit)
			local frame = arcFrame(slash, bearing, from + Tune.SPARKS_OUT, Tune.SLASH_HEIGHT)
			burst("SlashSparks", Tune.SLASH_SPARKS, frame.Position, frame.UpVector, slash.Scale)
		end
		if not hasLanded and age >= flight then
			slash.Landed = bit32.bor(slash.Landed, bit)
			local frame = arcFrame(slash, bearing, reach, Tune.FLOOR_HEIGHT)
			burst("Land", Tune.LAND, frame.Position, Vector3.yAxis)
		end
	end

	return isAlive
end

-- One stretch of a slam's crack and its heat, `alpha` clear.
local function paintCrack(slam: TSlam, index: number, alpha: number)
	local width = 0.6 * slam.Scale + 0.2
	paint(slam.Crack.Beams[index], alpha, alpha, STEEL, EMBER, width, width)
	paint(slam.Glow.Beams[index], 0.35 + 0.65 * alpha, 0.35 + 0.65 * alpha, FLAME, RED, 2.4, 2.4)
end

-- A slam's crack with its front `front` studs along it, `fade` of the way gone (0 while it runs and is held): each
-- stretch lit once as the front passes its near end, the stretch at the front drawn up to it.
local function stepCrack(slam: TSlam, front: number, fade: number)
	local points, distances, frames = slam.Points, slam.Distances, slam.Frames
	local segments = #points - 1
	while slam.Lit < segments and distances[slam.Lit + 1] < front do
		slam.Lit += 1
		paintCrack(slam, slam.Lit, fade)
	end
	if fade > 0 then
		for index = 1, slam.Lit do
			paintCrack(slam, index, fade)
		end
	end

	-- The far end of the front's stretch is drawn where the front is, and put back once the front has passed it.
	local lit = slam.Lit
	local moving = if lit > 0 and distances[lit + 1] > front then lit + 1 else nil
	local moved = slam.Moved
	if moved and moved ~= moving then
		slam.Crack.Ends[moved].WorldCFrame = frames[moved]
		slam.Glow.Ends[moved].WorldCFrame = frames[moved]
	end
	slam.Moved = moving
	if not moving then return end

	local share = (front - distances[lit]) / (distances[moving] - distances[lit])
	local at = frames[moving].Rotation + points[lit]:Lerp(points[moving], share) + Vector3.yAxis * Tune.FLOOR_HEIGHT
	slam.Crack.Ends[moving].WorldCFrame = at
	slam.Glow.Ends[moving].WorldCFrame = at
end

-- The blades of light out of a slam's crack `t` seconds after its impact: each up fast out of its point as the front
-- passes, held a moment, thinning and sinking away.
local function stepSpikes(slam: TSlam, t: number)
	local points, distances = slam.Points, slam.Distances
	local tail = EMBER:Lerp(RED, slam.Fury)
	for index, spike in slam.Spikes do
		local beam = spike.Beams[1]
		local age = t - distances[index + 1] / AxeTune.FISSURE_SPEED
		if age < 0 or age >= Tune.SPIKE_GONE then
			if beam.Enabled then beam.Enabled = false end
			continue
		end
		local rise = 1 - (1 - math.clamp(age / Tune.SPIKE_RISE, 0, 1)) ^ 2
		local gone = math.clamp((age - Tune.SPIKE_HOLD) / (Tune.SPIKE_GONE - Tune.SPIKE_HOLD), 0, 1)
		local foot = points[index + 1]
		local top = foot + Vector3.yAxis * (slam.Heights[index] * rise * (1 - 0.35 * gone)) + slam.Leans[index] * rise
		spike.Ends[1].WorldPosition = foot
		spike.Ends[2].WorldPosition = top
		local alpha = 0.05 + 0.95 * gone
		paint(beam, alpha, math.min(alpha + 0.35, 1), STEEL, tail, Tune.SPIKE_WIDTH * slam.Scale * (1 - 0.5 * gone), 0)
	end
end

-- One slam's frame `t` seconds after its impact; false once it is done.
local function stepSlam(slam: TSlam, t: number): boolean
	local points, distances = slam.Points, slam.Distances
	local front = t * AxeTune.FISSURE_SPEED
	local doneAt = distances[#distances] / AxeTune.FISSURE_SPEED + Tune.FISSURE_HOLD
	local fade = math.clamp((t - doneAt) / Tune.FISSURE_FADE, 0, 1)
	stepCrack(slam, front, fade)
	-- An eruption where the crack has just run.
	while slam.Erupted < #points and distances[slam.Erupted + 1] <= front do
		slam.Erupted += 1
		burst("Erupt", Tune.ERUPT, points[slam.Erupted], Vector3.yAxis, slam.Scale)
	end
	-- One frame past the last blade's end, so it is switched off.
	if t < slam.SpikesUntil + 0.1 then stepSpikes(slam, t) end
	-- Embers off the lit crack while it glows.
	if fade <= 0 and t >= slam.NextSmoulderAt and slam.Erupted > 1 then
		slam.NextSmoulderAt = t + Tune.SMOULDER_EVERY
		local index = random:NextInteger(1, slam.Erupted - 1)
		local at = points[index]:Lerp(points[index + 1], random:NextNumber())
		burst("Smoulder", Tune.SMOULDER, at, Vector3.yAxis, slam.Scale)
	end

	return t < doneAt + Tune.FISSURE_FADE
end

-- The view's dim in fast, then out, then off.
local function stepDim(now: number)
	local made = dim
	if not made then return end
	local t = now - dimFrom
	local share = if t < Tune.DIM_IN then t / Tune.DIM_IN else math.max(1 - (t - Tune.DIM_IN) / Tune.DIM_OUT, 0) ^ 2
	made.Brightness = Tune.DIM_BRIGHTNESS * share * dimDepth
	made.Saturation = Tune.DIM_SATURATION * share * dimDepth
	made.Contrast = Tune.DIM_CONTRAST * share * dimDepth
	if t <= Tune.DIM_IN + Tune.DIM_OUT then return end
	dimDepth = 0
	made.Enabled = false
end

-- `timeScale` runs the broken floor and the bricks slower (a match's clock: 0 holds them where they are); nil is real
-- time.
function axeFx.Step(timeScale: number?)
	local now = os.clock()
	if #laters > 0 then fxLater.Step(laters, now) end
	if #boxes > 0 then stepBoxes(now) end
	if #gathers > 0 then stepGathers(now) end
	if dimDepth > 0 then stepDim(now) end
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	local made = light
	if made and made.Enabled then
		local left = 1 - (now - lightFrom) / Tune.LIGHT_SECONDS
		if left <= 0 then
			made.Enabled = false
		else
			made.Brightness = lightPeak * left * left
			made.Range = Tune.LIGHT_RANGE * (1 + 0.45 * (1 - left))
		end
	end
	for index = #slashes, 1, -1 do
		local slash = slashes[index]
		if stepSlash(slash, now - slash.StartAt) then continue end
		giveRow("Slash", slash.Band)
		giveRow("SlashEdge", slash.Edge)
		giveRow("SlashShade", slash.Shade)
		giveRow("Reach", slash.Floor)
		giveRow("ReachGlow", slash.Glow)
		giveRow("ReachStain", slash.Stain)
		slashes[index] = slashes[#slashes]
		slashes[#slashes] = nil
	end
	for index = #slams, 1, -1 do
		local slam = slams[index]
		if stepSlam(slam, now - slam.StartAt) then continue end
		giveRow("Fissure", slam.Crack)
		giveRow("FissureGlow", slam.Glow)
		for _, spike in slam.Spikes do
			giveRow("Spike", spike)
		end
		slams[index] = slams[#slams]
		slams[#slams] = nil
	end
	if #souls > 0 then stepSouls(now) end
	kitLayers.EndFrame(kit)
end

return axeFx
