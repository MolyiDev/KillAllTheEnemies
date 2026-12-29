-- The Electric Guitar as it is seen, in the house look (VFX.md 30: glowing pixels, square rings), in its own volt
-- yellow and its strings' white (the outline lit up and thrown); the pyro is fire. Each strum is drawn as sound is:
-- one unbroken line of light runs out over the floor in the cone down the aim from the holder's feet with the strum's
-- front (GuitarCore), a sound wave whose crests settle into the true arc at its reach, a curtain of light standing on
-- it whose hot top edge crackles, tallest down the aim and to nothing at the cone's sides, sparks popping off its front
-- as it runs and an echo of the line just behind; the blow is dealt a little past it (GuitarCore's GRACE), never short
-- of it. Sparks fly off the strings, every body the wave hits throws a note and a zap, and the guitar's light flashes
-- over everything round it. The pyro's arc of fire rolls out over the same cone behind the wave, the same line and
-- curtain in fire, taller, licking, flames thrown off its front, and its jets burst up out of the floor row by row as it
-- passes, each a stage flame projector; a body it kills is thrown burning. At rest a note drifts off the guitar now and
-- then, and with the pyro due the strings sizzle. As the pyro charges the guitar catches fire, a part a strum from the
-- tail round to the headstock, each burning harder every strum, until it is ablaze, and the pyro throws it all off.
-- Sizes in first person are CLOSE_SCALE (VFX.md 46).
-- The look is on templates at ReplicatedStorage.Effects.GuitarFx, a place instance, not Rojo, made by
-- Assets/effects/guitar (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local heldRide = require(script.Parent.heldRide)
local houseFire = require(script.Parent.houseFire)
local kitLayers = require(script.Parent.kitLayers)
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local TData = require(ReplicatedStorage.Types.TData)

local guitarFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "GuitarFx"
-- The guitar's volt (make_electricguitar.py's LOOKS["volt"] shine tint) and the pyro's fire, for the light.
local VOLT = Color3.fromRGB(255, 226, 90)
local FIRE = Color3.fromRGB(255, 150, 40)
-- A wave is drawn through this many points across its arc, each pair joined by a straight Beam: at the reach's 24
-- studs a side of the 60 degree arc is 0.03 studs off the true arc.
local POINTS = 21
local SIDES = POINTS - 1
local GUITAR_TUNE = GuitarCore.Tune
local HALF_ANGLE = math.rad(GUITAR_TUNE.HALF_ANGLE_DEG)

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	STRUM = {
		Flash = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Sparks = NumberRange.new(6, 9),
		-- A third of the pixels in the volt's deep bronze, unlit (VFX.md 68): swapped, not added.
		Pixels = NumberRange.new(3, 4),
		Shade = NumberRange.new(1, 2),
		Note = NumberRange.new(1, 1),
	},
	PYRO = {
		Core = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Sparks = NumberRange.new(14, 20),
		Fire = NumberRange.new(7, 10),
		Shade = NumberRange.new(3, 4),
		Notes = NumberRange.new(4, 6),
	},
	CRACKLE = { Sparks = NumberRange.new(1, 2), Pixels = NumberRange.new(1, 1) },
	-- A jet: thirty or so burst in a pyro, so each throws a few.
	JET = {
		Base = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Column = NumberRange.new(9, 11),
		ColumnShade = NumberRange.new(3, 4),
		Heart = NumberRange.new(4, 5),
		Tongue = NumberRange.new(3, 4),
		Sparks = NumberRange.new(4, 6),
		Embers = NumberRange.new(3, 5),
		Smoke = NumberRange.new(0, 1),
	},
	JET_FLOOR = {
		Wash = NumberRange.new(1, 1),
		Scorch = NumberRange.new(1, 1),
		Cinders = NumberRange.new(2, 3),
	},
	FLICKER = { Flames = NumberRange.new(2, 3), Embers = NumberRange.new(0, 1) },
	BURN = { Flames = NumberRange.new(1, 2), Smoke = NumberRange.new(0, 1) },
	-- A jet's size: each its own, between these.
	JET_SIZE = NumberRange.new(0.85, 1.2),
	STRUCK = { Note = NumberRange.new(1, 1), Zap = NumberRange.new(2, 3) },
	STRUCK_KILL = { Note = NumberRange.new(2, 2), Zap = NumberRange.new(4, 6) },
	-- Each body a strum hits throws a note and a zap, at most STRUCK_MOST a frame.
	STRUCK_MOST = 8,
	-- The wave: its line this high over the floor, shown once the front is FROM out (in first person CLOSE_FROM, out
	-- of the eye's way), lingering LINGER at the reach as it fades; an ECHO of the line ECHO_LAG behind it (line only).
	FLOOR_HEIGHT = 0.12,
	FROM = 3,
	CLOSE_FROM = 4.5,
	LINGER = 0.16,
	ECHO_LAG = 0.05,
	-- The line is a sound wave: WAVE_LOBES crests across the arc, WAVE studs out and in as it leaves, settling into the
	-- true arc at its reach (where a hit is judged by eye), running across at WAVE_SPIN radians a second.
	WAVE = 0.5,
	WAVE_LOBES = 4,
	WAVE_SPIN = 14,
	-- The curtain on it: WALL_HEIGHT studs down the aim (PYRO_WALL times that on the pyro), falling to nothing at the
	-- cone's sides as the cosine to the power WALL_SHAPE, and as the wave's life to the power WALL_FALL runs out. Its top
	-- edge crackles: each point jumps CRACKLE_JUMP of its height, drawn again every CRACKLE_EVERY seconds.
	WALL_HEIGHT = 2.2,
	PYRO_WALL = 1.5,
	WALL_SHAPE = 1.6,
	WALL_FALL = 2,
	CRACKLE_JUMP = 0.35,
	CRACKLE_EVERY = 0.04,
	-- Sparks popping off the front as it runs: this many points of the arc a frame.
	CRACKLE_POINTS = 2,
	-- The arc of fire: its curtain FIRE_HEIGHT tall, fuller to the sides (FIRE_SHAPE), its top licking FIRE_JUMP of its
	-- height, drawn again every FIRE_EVERY (slower than the sound's crackle: flames, not sparks); FIRE_POINTS points of
	-- it a frame throw flames off its front; it lingers FIRE_LINGER at the reach and its line rolls FIRE_WAVE out and in.
	FIRE_HEIGHT = 3.4,
	FIRE_SHAPE = 0.8,
	FIRE_JUMP = 0.55,
	FIRE_EVERY = 0.06,
	FIRE_POINTS = 4,
	FIRE_LINGER = 0.3,
	FIRE_WAVE = 0.3,
	-- First person draws the bursts near the eye this much smaller (VFX.md 46).
	CLOSE_SCALE = 0.5,
	-- The guitar's light: its reach (studs), its glow's share as Brightness, held to MOST; with its fire's (FIRE_LIGHT
	-- at its flicker's top) it peaks at 0.35 (VFX.md 86).
	LIGHT_RANGE = 21,
	LIGHT_SHARE = 0.063,
	LIGHT_MOST = 0.22,
	-- A row's light (on its middle jet): brightness, reach and how long it fades (seconds). One a jet at 3 turned the
	-- crowd round it orange; a row's one light reaches across it.
	JET_LIGHT = 0.38,
	JET_LIGHT_RANGE = 24,
	JET_LIGHT_SECONDS = 0.5,
	-- A body the fire kills burns as it flies: flames off its middle every BURN_EVERY for BURN_SECONDS, at most
	-- MAX_BURNING at once (the oldest gives way); its corpse chars to CHAR_COLOR in place of the ash.
	BURN_EVERY = 0.035,
	BURN_SECONDS = 1.0,
	MAX_BURNING = 12,
	CHAR_COLOR = houseFire.Flame.Burnt,
	-- Notes off the guitar at rest a second, and sparks off the strings a second while the pyro is due.
	IDLE_RATE = 0.5,
	SIZZLE_RATE = 26,
	-- The guitar on fire as the pyro charges (`Ablaze`, each layer born anywhere in a box laid over a part of it). The
	-- boxes in make_electricguitar.py's units (BLAZE_UNITS a stud), whose BLAZE_MIDDLE is the middle of the model's box
	-- (its `Frame`; the Handle is elsewhere, at the hands): along the strings' line from `From` to `To` (x toward the
	-- tail, y across the strings), `Half` either side of it, `Z` its depth (- toward the strings' face); `At` the strum
	-- of the charge it catches on, from the tail round the star to the headstock, so the fire spreads.
	BLAZE_UNITS = 6,
	BLAZE_MIDDLE = Vector3.new(0, 1.75, -0.375),
	BLAZE = {
		{ From = Vector2.new(9, 5), To = Vector2.new(15.6, 6.9), Half = 0.7, Z = Vector2.new(-0.75, 0.75), At = 1 },
		{ From = Vector2.new(8.75, 0), To = Vector2.new(12.4, -2.9), Half = 0.7, Z = Vector2.new(-0.75, 0.75), At = 2 },
		{ From = Vector2.new(3.5, 2), To = Vector2.new(10, 2), Half = 2, Z = Vector2.new(-0.75, 0.75), At = 3 },
		{ From = Vector2.new(3.2, 4.6), To = Vector2.new(2, 6.6), Half = 0.55, Z = Vector2.new(-0.75, 0.75), At = 4 },
		{
			From = Vector2.new(4, 0.25),
			To = Vector2.new(-1.8, -3.4),
			Half = 0.75,
			Z = Vector2.new(-0.75, 0.75),
			At = 5,
		},
		{ From = Vector2.new(2.5, 2.25), To = Vector2.new(-9.5, 2.25), Half = 1.2, Z = Vector2.new(-1, 0.25), At = 6 },
		{ From = Vector2.new(-9.5, 2.25), To = Vector2.new(-16, 2.25), Half = 1.6, Z = Vector2.new(-0.75, 0), At = 7 },
	},
	-- A part burns BLAZE_CATCH of its full rate the strum it catches, full BLAZE_GROW strums later; the whole guitar a
	-- further BLAZE_ROAR with the pyro due. Each layer's rate a second for a square stud of box at full, from its
	-- first strum of the charge (Tongues once the guitar is hot, Smoke and Heat roaring); a layer `IsFar` is never
	-- drawn in first person, where it was over the view.
	BLAZE_CATCH = 0.45,
	BLAZE_GROW = 3,
	BLAZE_ROAR = 1.35,
	BLAZE_RATES = {
		Flames = { Rate = 150, From = 1 },
		Tongues = { Rate = 34, From = 3 },
		Embers = { Rate = 14, From = 1 },
		Smoke = { Rate = 1.6, From = 5, IsFar = true },
		Heat = { Rate = 5, From = 5, IsFar = true },
	},
	-- The flames' size: BLAZE_SIZE at the first strum, growing to BLAZE_SIZE_HOT by the pyro, BLAZE_CLOSE of it in
	-- first person (a guitar 3.6 studs from the eye).
	BLAZE_SIZE = 0.9,
	BLAZE_SIZE_HOT = 1.5,
	BLAZE_CLOSE = 0.5,
	-- A strum stokes every burning part (a burst of flames and embers a square stud), the pyro throws the whole fire off
	-- it (tongues and embers off every part, burning or not).
	STOKE = { Flames = 30, Tongues = 8, Embers = 10 },
	ERUPT = { Tongues = 45, Flames = 40, Embers = 22 },
	-- The guitar's light goes to the fire's colour as it burns, FIRE_LIGHT brighter at full, flickering FIRE_FLICKER of
	-- that FIRE_FLICKER_RATE times a second.
	FIRE_LIGHT = 0.096,
	FIRE_FLICKER = 0.35,
	FIRE_FLICKER_RATE = 9,
})

-- Each burning part's box off the model box's middle, turned as the Handle is (Tune.BLAZE): its frame (+Z along it, +X
-- out of the strings' face), its size, its square studs and the strum it catches on.
local BLAZE_FRAMES: { { Frame: CFrame, Size: Vector3, Area: number, At: number } } = {}
do
	local middle, units = Tune.BLAZE_MIDDLE, Tune.BLAZE_UNITS
	for index, box in Tune.BLAZE do
		local mid = (box.From + box.To) / 2
		local length = (box.To - box.From).Magnitude
		local way = (box.To - box.From).Unit
		local along = Vector3.new(0, way.Y, way.X)
		local depth = (box.Z.X + box.Z.Y) / 2
		local at = Vector3.new(middle.Z - depth, mid.Y - middle.Y, mid.X - middle.X) / units
		local size = Vector3.new(box.Z.Y - box.Z.X, 2 * box.Half, length) / units
		BLAZE_FRAMES[index] = {
			Frame = CFrame.fromMatrix(at, Vector3.xAxis, along:Cross(Vector3.xAxis)),
			Size = size,
			Area = size.Y * size.Z,
			At = box.At,
		}
	end
end

-- Each point's share across the arc (-1 at one side, 1 at the other), its place along the line's wave, and the
-- curtain's share of its height there, the sound's and the fire's.
local ACROSS = table.create(POINTS)
local CRESTS = table.create(POINTS)
local SOUND_SHAPE = table.create(POINTS)
local FIRE_SHAPE = table.create(POINTS)
for index = 1, POINTS do
	local across = (index - 1) / SIDES * 2 - 1
	ACROSS[index] = across
	CRESTS[index] = (across + 1) * math.pi * Tune.WAVE_LOBES
	SOUND_SHAPE[index] = math.cos(across * math.pi / 2) ^ Tune.WALL_SHAPE
	FIRE_SHAPE[index] = math.cos(across * math.pi / 2) ^ Tune.FIRE_SHAPE
end

-- What a kind of wave is drawn with and how it runs: its layers (Beams in the kit, one a side: on the floor a band of
-- light, the line and a white-hot core; standing on it the curtain and its hot top edge), its front, its curtain's
-- height, shape and lick, what its front throws, how long it lingers at the reach and how far its line rolls.
type TKind = {
	Floor: { string },
	Wall: { string },
	Band: string,
	Front: (age: number) -> number,
	Speed: number,
	Start: number,
	Height: number,
	Shape: { number },
	Jump: number,
	Every: number,
	Points: number,
	Thrown: string,
	Counts: { [string]: NumberRange },
	Linger: number,
	Wave: number,
}

local SOUND: TKind = table.freeze({
	Floor = { "WaveGlow", "WaveLine", "WaveCore" },
	Wall = { "WaveBand", "WaveCap" },
	Band = "WaveBand",
	Front = GuitarCore.Front,
	Speed = GUITAR_TUNE.WAVE_SPEED,
	Start = GUITAR_TUNE.STRUM_RELEASE,
	Height = Tune.WALL_HEIGHT,
	Shape = SOUND_SHAPE,
	Jump = Tune.CRACKLE_JUMP,
	Every = Tune.CRACKLE_EVERY,
	Points = Tune.CRACKLE_POINTS,
	Thrown = "Crackle",
	Counts = Tune.CRACKLE,
	Linger = Tune.LINGER,
	Wave = Tune.WAVE,
})

local FIRE_KIND: TKind = table.freeze({
	Floor = { "FireGlow", "FireLine", "FireCore" },
	Wall = { "FireBand", "FireCap" },
	Band = "FireBand",
	Front = GuitarCore.FireFront,
	Speed = GUITAR_TUNE.FIRE_SPEED,
	Start = GUITAR_TUNE.FIRE_START,
	Height = Tune.FIRE_HEIGHT,
	Shape = FIRE_SHAPE,
	Jump = Tune.FIRE_JUMP,
	Every = Tune.FIRE_EVERY,
	Points = Tune.FIRE_POINTS,
	Thrown = "Flicker",
	Counts = Tune.FLICKER,
	Linger = Tune.FIRE_LINGER,
	Wave = Tune.FIRE_WAVE,
})

-- A wave out from `Feet` along `Way`, its front at GuitarCore.Front of its age, `StrumAt` on the caller's clock (the
-- place's: the match's runs on its time scale, as the server's front does). Its points' Attachments: on the floor (+X
-- along the arc, +Y out of it: a lying ribbon's width), and at the curtain's top (+Y up: a standing ribbon's width, half
-- of it under the floor, so its hot edge rides the top).
type TWave = {
	Kind: TKind,
	Floor: { Attachment },
	Wall: { Attachment },
	FloorBeams: { Beam },
	WallBeams: { Beam },
	-- Each layer's sides by its name, and what each fades from (its template's see-through).
	Layers: { [string]: { Beam } },
	Clear: { [string]: number },
	-- Each point's way out, its crackle now and the height now.
	Outs: { Vector3 },
	Jumps: { number },
	Heights: { number },
	Feet: Vector3,
	Height: number,
	Spin: number,
	StrumAt: number,
	CrackleAt: number,
	From: number,
	-- How far it runs out: the cone's reach for the guitar as its holder has it.
	Reach: number,
	HasWall: boolean,
	IsClose: boolean,
	IsOn: boolean,
}

-- One of the guitar's burning parts: its box riding the Handle (its frame there `Frame`), its layers by name and the
-- rate each was last given, and its square studs.
type TBlaze = {
	Part: BasePart,
	Weld: Weld,
	Frame: CFrame,
	Area: number,
	At: number,
	Layers: { [string]: ParticleEmitter },
	Rates: { [string]: number },
}

-- What a holder's guitar carries: an Attachment placed on its strings each frame, on a carrier riding the Handle, with
-- the idle notes, the sizzle and the light, and the boxes its fire burns in, with the charge, the pyro due, the view
-- and the graphics scale they were last set for.
type THolder = {
	Carrier: Weld,
	Attachment: Attachment,
	Notes: ParticleEmitter?,
	Sizzle: ParticleEmitter?,
	Light: PointLight,
	NotesRate: number,
	SizzleRate: number,
	Blazes: { TBlaze },
	Charge: number,
	IsDue: boolean,
	IsClose: boolean?,
	GraphicsScale: number,
}

-- A row's light fading out where it burst.
type TFlare = { Light: PointLight, At: number }

-- A body the fire killed, burning as it flies.
type TBurning = { Body: any, Age: number, NextAt: number }

local kit = kitLayers.New({ Wash = true, Scorch = true })
local waves: { TWave } = {}
local spareWaves: { [TKind]: { TWave } } = { [SOUND] = {}, [FIRE_KIND] = {} }
local holders: { [any]: THolder } = {}
local flares: { TFlare } = {}
local spareFlares: { PointLight } = {}
local burningBodies: { TBurning } = {}
local random = Random.new()
-- Notes thrown off struck bodies since the last Step.
local struckCount = 0

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function burst(layers: TLayers?, counts: { [string]: NumberRange })
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- Template `name` at `at` with +Y along `up`, grown to `size`; nil while the place lacks it.
local function place(name: string, at: Vector3, up: Vector3, size: number): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size, at, up)
end

-- ================================================================ The wave

-- The kit's Beams of `kind` by name, or nil while the place lacks any of them.
local function waveTemplates(kind: TKind): { [string]: Beam }?
	local folder = templates()
	if not folder then return nil end
	local found = {}
	for _, names in { kind.Floor, kind.Wall } do
		for _, name in names do
			local template = folder:FindFirstChild(name)
			if not template or not template:IsA("Beam") then return nil end
			found[name] = template
		end
	end
	return found
end

-- Template `template`'s sides across `points`, each joining a point to the next, into `all`.
local function laySides(template: Beam, points: { Attachment }, all: { Beam }): { Beam }
	local sides = table.create(SIDES)
	for index = 1, SIDES do
		local beam = template:Clone()
		beam.Attachment0 = points[index]
		beam.Attachment1 = points[index + 1]
		beam.Parent = Workspace.Terrain
		sides[index] = beam
		all[#all + 1] = beam
	end
	return sides
end

local function takeWave(kind: TKind): TWave?
	local spare = table.remove(spareWaves[kind])
	if spare then return spare end
	local found = waveTemplates(kind)
	if not found then return nil end

	local floor, wall = table.create(POINTS), table.create(POINTS)
	for index = 1, POINTS do
		local onFloor, onWall = Instance.new("Attachment"), Instance.new("Attachment")
		onFloor.Parent = Workspace.Terrain
		onWall.Parent = Workspace.Terrain
		floor[index] = onFloor
		wall[index] = onWall
	end

	local floorBeams, wallBeams = {}, {}
	local layers, clear = {}, {}
	for _, name in kind.Floor do
		layers[name] = laySides(found[name], floor, floorBeams)
	end
	for _, name in kind.Wall do
		layers[name] = laySides(found[name], wall, wallBeams)
	end
	for name, template in found do
		clear[name] = template.Transparency.Keypoints[1].Value
	end
	return {
		Kind = kind,
		Floor = floor,
		Wall = wall,
		FloorBeams = floorBeams,
		WallBeams = wallBeams,
		Layers = layers,
		Clear = clear,
		Outs = table.create(POINTS, Vector3.xAxis),
		Jumps = table.create(POINTS, 0),
		Heights = table.create(POINTS, 0),
		Feet = Vector3.zero,
		Height = 0,
		Spin = 0,
		StrumAt = 0,
		CrackleAt = -math.huge,
		From = Tune.FROM,
		Reach = GUITAR_TUNE.REACH,
		HasWall = false,
		IsClose = false,
		IsOn = false,
	}
end

-- Every layer of `wave` at its own see-through, unshown.
local function reset(wave: TWave)
	for name, sides in wave.Layers do
		local clear = NumberSequence.new(wave.Clear[name])
		for _, beam in sides do
			beam.Transparency = clear
			beam.Enabled = false
		end
	end
end

-- A wave of `kind` out from the holder's `feet` along the flat unit `way` to `reach`, its front starting `delay` seconds
-- after `now`; `hasWall` false for the echo.
local function startWave(
	kind: TKind,
	feet: Vector3,
	way: Vector3,
	reach: number,
	delay: number,
	isClose: boolean,
	now: number,
	isPyro: boolean,
	hasWall: boolean
)
	local wave = takeWave(kind)
	if not wave then return end
	wave.Feet = feet
	wave.Reach = reach
	wave.StrumAt = now + delay
	wave.From = if isClose then Tune.CLOSE_FROM else Tune.FROM
	-- In first person its foot is under the eye: drawn as tall, it stood across the screen's bottom.
	local pyro = if isPyro and kind == SOUND then Tune.PYRO_WALL else 1
	wave.Height = kind.Height * pyro * (if isClose then Tune.CLOSE_SCALE else 1)
	wave.HasWall = hasWall
	wave.IsClose = isClose
	wave.IsOn = false
	wave.CrackleAt = -math.huge
	wave.Spin = random:NextNumber() * 2 * math.pi
	local yaw = math.atan2(way.X, way.Z)
	for index = 1, POINTS do
		local angle = yaw + ACROSS[index] * HALF_ANGLE
		wave.Outs[index] = Vector3.new(math.sin(angle), 0, math.cos(angle))
	end
	reset(wave)
	waves[#waves + 1] = wave
end

-- Strum number `count` of `gun` (as its holder has it) from the holder's `feet` along the flat unit `way`: its wave and
-- the echo behind it run out from `now` (the clock Step is given), as the server's front does.
function guitarFx.Wave(feet: Vector3, way: Vector3, count: number, isClose: boolean, now: number, gun: TData.TGun?)
	local isPyro = GuitarCore.IsPyro(count, gun)
	local reach = GuitarCore.Reach(gun)
	startWave(SOUND, feet, way, reach, 0, isClose, now, isPyro, true)
	startWave(SOUND, feet, way, reach, Tune.ECHO_LAG, isClose, now, isPyro, false)
end

-- The pyro's arc of fire of `gun` (as its holder has it) from the holder's `feet` along the flat unit `way`, rolling
-- out from `now` as the server's does.
function guitarFx.Fire(feet: Vector3, way: Vector3, isClose: boolean, now: number, gun: TData.TGun?)
	startWave(FIRE_KIND, feet, way, GuitarCore.Reach(gun), 0, isClose, now, true, true)
end

local function show(wave: TWave, isOn: boolean)
	wave.IsOn = isOn
	for _, beam in wave.FloorBeams do
		beam.Enabled = isOn
	end
	local isWallOn = isOn and wave.HasWall
	for _, beam in wave.WallBeams do
		beam.Enabled = isWallOn
	end
end

-- One wave's frame; false once it is done.
local function stepWave(wave: TWave, now: number): boolean
	local kind = wave.Kind
	local age = now - wave.StrumAt
	local front = kind.Front(age)
	local reach = wave.Reach
	local linger = (front - reach) / kind.Speed
	if linger >= kind.Linger then return false end

	local radius = math.min(front, reach)
	local isShown = radius >= wave.From
	if isShown ~= wave.IsOn then show(wave, isShown) end
	if not isShown then return true end

	local sinceStart = age - kind.Start
	local life = math.clamp(sinceStart / (reach / kind.Speed + kind.Linger), 0, 1)
	local wobble = kind.Wave * (1 - radius / reach)
	local spin = wave.Spin + age * Tune.WAVE_SPIN
	local height = wave.Height * (1 - life ^ Tune.WALL_FALL)
	local hasWall = wave.HasWall
	local shape = kind.Shape
	local feet, outs, jumps, heights = wave.Feet, wave.Outs, wave.Jumps, wave.Heights
	local floor, wall = wave.Floor, wave.Wall
	local lift = Vector3.yAxis * Tune.FLOOR_HEIGHT
	-- The crackle is drawn again on its own beat, not every frame: a new jag each frame reads as noise.
	local isCrackle = hasWall and now - wave.CrackleAt >= kind.Every
	if isCrackle then
		wave.CrackleAt = now
		for index = 1, POINTS do
			jumps[index] = (random:NextNumber() * 2 - 1) * kind.Jump
		end
	end
	-- Their Attachments sit in Workspace.Terrain, at the origin: CFrame is world space, without WorldCFrame's walk up.
	for index = 1, POINTS do
		local out = outs[index]
		local along = Vector3.new(-out.Z, 0, out.X)
		local at = feet + out * (radius + wobble * math.sin(CRESTS[index] + spin))
		floor[index].CFrame = CFrame.fromMatrix(at + lift, along, out)
		if not hasWall then continue end
		local tall = height * shape[index] * (1 + jumps[index])
		heights[index] = tall
		wall[index].CFrame = CFrame.fromMatrix(at + Vector3.yAxis * tall, along, Vector3.yAxis)
	end
	if hasWall then
		for index, band in wave.Layers[kind.Band] do
			band.Width0 = heights[index] * 2
			band.Width1 = heights[index + 1] * 2
		end
		-- Its front throws as it runs (not through the linger: it has stopped): sparks off the sound's hot top edge,
		-- flames up off the fire's foot.
		if linger <= 0 then
			local size = if wave.IsClose then Tune.CLOSE_SCALE else 1
			local from = if kind == SOUND then wall else floor
			for _ = 1, kind.Points do
				local index = random:NextInteger(2, POINTS - 1)
				local at = from[index].CFrame.Position
				burst(place(kind.Thrown, at, Vector3.yAxis, size), kind.Counts)
			end
		end
	end
	if linger <= 0 then return true end

	-- At its reach the line fades out where it stands.
	local fade = linger / kind.Linger
	for name, sides in wave.Layers do
		if name == kind.Band then continue end
		local clear = wave.Clear[name]
		local sequence = NumberSequence.new(clear + (1 - clear) * fade)
		for _, beam in sides do
			beam.Transparency = sequence
		end
	end
	return true
end

local function stepWaves(now: number)
	for index = #waves, 1, -1 do
		local wave = waves[index]
		if stepWave(wave, now) then continue end
		show(wave, false)
		waves[index] = waves[#waves]
		waves[#waves] = nil
		local spares = spareWaves[wave.Kind]
		spares[#spares + 1] = wave
	end
end

-- ================================================================ The strum, the pyro, the jets

-- The pick crossing the strings (GuitarCore STRUM_RELEASE after the strum), strum number `count` of `gun` (as its holder
-- has it): sparks off the strings at `strings` (+Y out of their face), the pyro's burst on it. `isClose`: the holder's
-- own first person.
function guitarFx.Strum(strings: CFrame, count: number, isClose: boolean, gun: TData.TGun?)
	local size = if isClose then Tune.CLOSE_SCALE else 1
	local up = strings.UpVector
	burst(place("Strum", strings.Position, up, size), Tune.STRUM)
	if GuitarCore.IsPyro(count, gun) then burst(place("Pyro", strings.Position, up, size), Tune.PYRO) end
end

local function takeFlare(): PointLight
	local light = table.remove(spareFlares)
	if light then return light end
	local attachment = Instance.new("Attachment")
	attachment.Name = "GuitarJet"
	attachment.Parent = Workspace.Terrain
	local made = Instance.new("PointLight")
	made.Color = FIRE
	made.Range = Tune.JET_LIGHT_RANGE
	made.Shadows = false
	made.Parent = attachment
	return made
end

-- A pyro jet bursting up out of the floor at `at`, `now` on Step's clock, `scale` its size: the flame projector and
-- its scorch on the floor; `hasLight` (its row's middle jet) flashes the row's light.
function guitarFx.Jet(at: Vector3, now: number, hasLight: boolean, scale: number)
	local size = (Tune.JET_SIZE.Min + random:NextNumber() * (Tune.JET_SIZE.Max - Tune.JET_SIZE.Min)) * scale
	burst(place("JetFloor", at, Vector3.yAxis, size), Tune.JET_FLOOR)
	burst(place("Jet", at, Vector3.yAxis, size), Tune.JET)
	if not hasLight then return end
	local light = takeFlare()
	local attachment = light.Parent :: Attachment
	attachment.CFrame = CFrame.new(at + Vector3.yAxis * 3)
	light.Brightness = Tune.JET_LIGHT
	light.Enabled = true
	flares[#flares + 1] = { Light = light, At = now }
end

-- A body thrown out of the fire burns as it flies.
local function thrownBurning(body: any)
	if #burningBodies >= Tune.MAX_BURNING then table.remove(burningBodies, 1) end
	burningBodies[#burningBodies + 1] = { Body = body, Age = 0, NextAt = 0 }
end

-- What the pyro's jets do to a body they throw (Utils/blasts): it flies burning and chars.
guitarFx.Burn = table.freeze({ AshColor = Tune.CHAR_COLOR, OnThrown = thrownBurning }) :: blasts.TBurn

local function stepBurning(burning: TBurning, dt: number): boolean
	burning.Age += dt
	if burning.Age >= Tune.BURN_SECONDS then return false end
	if burning.Age < burning.NextAt then return true end
	burning.NextAt = burning.Age + Tune.BURN_EVERY
	local center = burning.Body.center
	if typeof(center) == "Vector3" then burst(place("Burn", center, Vector3.yAxis, 1), Tune.BURN) end
	return true
end

local function stepFlares(now: number)
	for index = #flares, 1, -1 do
		local flare = flares[index]
		local share = (now - flare.At) / Tune.JET_LIGHT_SECONDS
		if share < 1 then
			flare.Light.Brightness = Tune.JET_LIGHT * (1 - share) * (1 - share)
			continue
		end
		flare.Light.Enabled = false
		spareFlares[#spareFlares + 1] = flare.Light
		flares[index] = flares[#flares]
		flares[#flares] = nil
	end
end

-- A body a strum hit, its chest at `at`: a note and a zap pop off it (`isKill`: more).
function guitarFx.Struck(at: Vector3, isKill: boolean)
	if struckCount >= Tune.STRUCK_MOST then return end
	struckCount += 1
	burst(place("Struck", at, Vector3.yAxis, 1), if isKill then Tune.STRUCK_KILL else Tune.STRUCK)
end

-- ================================================================ The guitar

local function rateEmitter(folder: Instance?, template: string, layer: string, parent: Instance): ParticleEmitter?
	local found = if folder then folder:FindFirstChild(template) else nil
	local emitter = if found then found:FindFirstChild(layer) else nil
	if not emitter or not emitter:IsA("ParticleEmitter") then return nil end
	local made = emitter:Clone()
	made.Rate = 0
	made.Enabled = true
	made.Parent = parent
	return made
end

local function setRate(emitter: ParticleEmitter?, rate: number, last: number): number
	if emitter and rate ~= last then emitter.Rate = rate end
	return rate
end

-- The guitar's burning parts, each a box hung on its own carrier with a copy of every `Ablaze` layer the place has,
-- `middle` the model box's middle in the Handle's space.
local function newBlazes(folder: Instance?, middle: Vector3): { TBlaze }
	local template = if folder then folder:FindFirstChild("Ablaze") else nil
	if not template then return {} end
	local blazes = table.create(#BLAZE_FRAMES)
	for index, box in BLAZE_FRAMES do
		local part, weld = heldRide.Carrier("GuitarBlaze")
		part.Size = box.Size
		local layers, rates = {}, {}
		for _, child in template:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			local made = child:Clone()
			made.Rate = 0
			made.Enabled = true
			-- Born anywhere in the box, so the whole part burns.
			made.Shape = Enum.ParticleEmitterShape.Box
			made.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			made.Parent = part
			layers[child.Name] = made
			rates[child.Name] = 0
		end
		blazes[index] = {
			Part = part,
			Weld = weld,
			Frame = box.Frame + middle,
			Area = box.Area,
			At = box.At,
			Layers = layers,
			Rates = rates,
		}
	end
	return blazes
end

-- How hard a part catching at `at` burns at `charge` strums of the pyro's charge: 0 not caught yet, to 1.
local function burnOf(at: number, charge: number): number
	if charge < at then return 0 end
	return math.min(1, Tune.BLAZE_CATCH + (1 - Tune.BLAZE_CATCH) * (charge - at) / Tune.BLAZE_GROW)
end

-- Each layer's size for `charge` and the view: the template's, grown as the guitar heats and shrunk near the eye.
local function sizeBlazes(holder: THolder, folder: Instance?, charge: number, isClose: boolean)
	local template = if folder then folder:FindFirstChild("Ablaze") else nil
	if not template then return end
	local heat = math.clamp((charge - 1) / (GuitarCore.Tune.PYRO_EVERY - 2), 0, 1)
	local grow = (Tune.BLAZE_SIZE + (Tune.BLAZE_SIZE_HOT - Tune.BLAZE_SIZE) * heat)
		* (if isClose then Tune.BLAZE_CLOSE else 1)
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local keys = {}
		for i, key in child.Size.Keypoints do
			keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * grow, key.Envelope * grow)
		end
		local size = NumberSequence.new(keys)
		for _, blaze in holder.Blazes do
			local layer = blaze.Layers[child.Name]
			if not layer then continue end
			layer.Size = size
			-- In first person the copy moves with the view: flames left in the world smeared across it as it turned.
			layer.LockedToPart = isClose
		end
	end
end

-- Every burning part's rates for `charge` (`isDue`: the pyro is due) and the graphics `scale`.
local function rateBlazes(holder: THolder, charge: number, isDue: boolean, isClose: boolean, scale: number)
	local roar = if isDue then Tune.BLAZE_ROAR else 1
	for _, blaze in holder.Blazes do
		local burn = burnOf(blaze.At, charge) * roar * scale * blaze.Area
		for name, layer in blaze.Layers do
			local spec = Tune.BLAZE_RATES[name]
			local isOn = spec and charge >= spec.From and not (isClose and spec.IsFar)
			blaze.Rates[name] = setRate(layer, if isOn then spec.Rate * burn else 0, blaze.Rates[name])
		end
	end
end

-- Each part's box on `host`, and in the place the first time.
local function carryBlazes(holder: THolder, host: BasePart)
	for _, blaze in holder.Blazes do
		local weld = blaze.Weld
		if weld.Part0 ~= host then
			weld.Part0 = host
			weld.C0 = blaze.Frame
		end
		if not blaze.Part.Parent then blaze.Part.Parent = Workspace end
	end
end

-- The guitar held by `key` (a character) drawn with its strings at `strings` this frame (+Y out of their face) on
-- `host` (the Handle it is drawn with, where it stands as `strings` is read; `middle` its model box's middle in the
-- Handle's space): its light at the outline's `glow` (guitarMotion.Glow), notes drifting off it, the strings sizzling
-- while `isPyroDue`, and on fire by `charge` (strums of the pyro's charge, 0 to PYRO_EVERY - 1), smaller and held to it
-- when `isClose` (first person). `isShown` false hides all of it.
function guitarFx.Held(
	key: any,
	host: BasePart,
	middle: Vector3,
	strings: CFrame,
	glow: number,
	isPyroDue: boolean,
	charge: number,
	isClose: boolean,
	isShown: boolean
)
	local holder = holders[key]
	if not holder then
		local carrier, carried = heldRide.Carrier("GuitarHeld")
		local attachment = Instance.new("Attachment")
		attachment.Name = "GuitarHeld"
		attachment.Parent = carrier
		local light = Instance.new("PointLight")
		light.Range = Tune.LIGHT_RANGE
		light.Color = VOLT
		light.Shadows = false
		light.Parent = attachment
		local folder = templates()
		holder = {
			Carrier = carried,
			Attachment = attachment,
			Notes = rateEmitter(folder, "Idle", "Notes", attachment),
			Sizzle = rateEmitter(folder, "Sizzle", "Sparks", attachment),
			Light = light,
			NotesRate = 0,
			SizzleRate = 0,
			Blazes = newBlazes(folder, middle),
			Charge = -1,
			IsDue = false,
			IsClose = nil,
			GraphicsScale = -1,
		}
		holders[key] = holder
	end

	heldRide.Carry(holder.Carrier, host)
	carryBlazes(holder, host)
	holder.Attachment.CFrame = host.CFrame:ToObjectSpace(strings)
	local burning = if isShown then charge else 0
	local fire = burning / (GuitarCore.Tune.PYRO_EVERY - 1)
	local light = holder.Light
	light.Enabled = isShown
	local brightness = math.min(glow * Tune.LIGHT_SHARE, Tune.LIGHT_MOST)
	if fire > 0 then
		local flicker = 1 + Tune.FIRE_FLICKER * math.noise(os.clock() * Tune.FIRE_FLICKER_RATE, 0.5)
		brightness += Tune.FIRE_LIGHT * fire * flicker
	end
	light.Brightness = brightness
	holder.NotesRate = setRate(holder.Notes, if isShown then Tune.IDLE_RATE else 0, holder.NotesRate)
	holder.SizzleRate = setRate(holder.Sizzle, if isShown and isPyroDue then Tune.SIZZLE_RATE else 0, holder.SizzleRate)

	local scale = GraphicsQualityController.Scale()
	if holder.IsClose ~= isClose or (holder.Charge ~= burning and burning > 0) then
		sizeBlazes(holder, templates(), burning, isClose)
	end
	local isDue = isShown and isPyroDue
	local isSame = holder.Charge == burning and holder.IsDue == isDue and holder.IsClose == isClose
	if isSame and holder.GraphicsScale == scale then return end
	if holder.Charge ~= burning then light.Color = VOLT:Lerp(FIRE, fire) end
	holder.Charge = burning
	holder.IsDue = isDue
	holder.IsClose = isClose
	holder.GraphicsScale = scale
	rateBlazes(holder, burning, isDue, isClose, scale)
end

-- The pick across the strings of the guitar held by `key`, strum number `count` of `gun` (as its holder has it): the
-- fire flares up off every part that burns, and on the pyro the whole of it is thrown off (it goes out: the charge is
-- spent).
function guitarFx.Stoke(key: any, count: number, gun: TData.TGun?)
	local holder = holders[key]
	if not holder then return end
	local isPyro = GuitarCore.IsPyro(count, gun)
	local charge = if isPyro then GuitarCore.Tune.PYRO_EVERY - 1 else GuitarCore.Charge(count, gun)
	local counts = if isPyro then Tune.ERUPT else Tune.STOKE
	local close = if holder.IsClose then Tune.BLAZE_CLOSE else 1
	for _, blaze in holder.Blazes do
		local burn = if isPyro then 1 else burnOf(blaze.At, charge)
		if burn <= 0 then continue end
		for name, perArea in counts do
			local layer = blaze.Layers[name]
			if not layer then continue end
			local thrown = math.floor(perArea * blaze.Area * burn * close + 0.5)
			if thrown > 0 then fxBudget.Emit(layer, thrown) end
		end
	end
end

-- The guitar held by `key` is gone: its light, notes, sizzle and fire with it (what is already out drifts on until it
-- goes).
function guitarFx.Drop(key: any)
	local holder = holders[key]
	if not holder then return end
	holders[key] = nil
	if holder.Notes then holder.Notes.Rate = 0 end
	if holder.Sizzle then holder.Sizzle.Rate = 0 end
	for _, blaze in holder.Blazes do
		for _, layer in blaze.Layers do
			layer.Rate = 0
		end
		heldRide.Leave(blaze.Weld)
		task.delay(2, blaze.Part.Destroy, blaze.Part)
	end
	holder.Light:Destroy()
	local carrier = holder.Carrier.Part1
	heldRide.Leave(holder.Carrier)
	if carrier then task.delay(2, carrier.Destroy, carrier) end
end

-- A frame on, `now` on the caller's clock (Wave's, Fire's and Jet's), `dt` its seconds.
function guitarFx.Step(now: number, dt: number)
	struckCount = 0
	stepWaves(now)
	stepFlares(now)
	for index = #burningBodies, 1, -1 do
		if stepBurning(burningBodies[index], dt) then continue end
		table.remove(burningBodies, index)
	end
	kitLayers.EndFrame(kit)
end

-- How it burns, for whatever else burns with the guitar's fire (the loaners' loanerFlames, VFX.md 143): one set of numbers.
guitarFx.Blaze = table.freeze({
	Rates = Tune.BLAZE_RATES,
	Catch = Tune.BLAZE_CATCH,
	Roar = Tune.BLAZE_ROAR,
	Size = Tune.BLAZE_SIZE,
	SizeHot = Tune.BLAZE_SIZE_HOT,
	Close = Tune.BLAZE_CLOSE,
	Stoke = Tune.STOKE,
	Erupt = Tune.ERUPT,
	Light = Tune.FIRE_LIGHT,
	Flicker = Tune.FIRE_FLICKER,
	FlickerRate = Tune.FIRE_FLICKER_RATE,
})

return guitarFx
