-- What GOOBER's loaners throw (loanerShow says when: PlanLoaner.md, VFX.md 143): the capsule's braking fire and ribbon, its
-- slam, the light in its seams and its burst, the power landing in a body, what rides that body and its weapon while the
-- charge lasts, the coughs as it runs out and the weapon's bricks. All of it built in code in the house look (VFX.md 30, 68,
-- 69, 105). The capsule's own light is the cyan of GOOBER's lamps; the weapon in the hands BURNS (loanerFlames), and what it hits
-- and kills goes up in the same fire (Tune.FIRE says which). A set (TKit) a loan, handed back for the next: four players' bursts
-- share no emitter, so none is moved twice in a frame. Its clock is the match's.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local loanerFlames = require(script.Parent.loanerFlames)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local heldRide = require(script.Parent.Parent.Parent.GlobalClient.Utils.heldRide)
local guitarFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.guitarFx)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	PUFF = "rbxassetid://137289777881204",
	FATFRAME = "rbxassetid://75984748419851",
	-- Soft across a beam, whole along it (Assets/effects/chestbeam/images.json).
	HALO = "rbxassetid://73630841936567",
})
-- A pulse's pictures at its middle width, its rim and the squares torn off behind it (VFX.md 113, pulse_ids.json).
local Pulse = table.freeze({
	FRONT = "rbxassetid://72440489890955",
	TILES = "rbxassetid://137055204911156",
})

local loanerFx = {}

-- The charge's colour, its pale and its deep tones (VFX.md 68: a ramp ends in the hue's dark while solid).
local Power = table.freeze({
	Pale = Color3.fromRGB(206, 250, 255),
	Hue = Color3.fromRGB(50, 208, 255),
	Mid = Color3.fromRGB(24, 142, 246),
	Deep = Color3.fromRGB(20, 84, 196),
	Dark = Color3.fromRGB(18, 46, 122),
})
loanerFx.Power = Power

local Tune = table.freeze({
	-- What the weapon burns with (FIRES): "Goober", the Guitar's fire in his blue (the user's pick), or "House", in its own colours.
	FIRE = "Goober",
	-- Where it lands: a mark this wide (its radius), and a stream of light standing on it this tall.
	MARK = 5,
	BEAM_TALL = 70,
	-- Its braking fire and embers a second as it falls, its ribbon's width.
	FIRE_RATE = 70,
	SHADE_RATE = 30,
	SOOT_RATE = 14,
	RIBBON = 1.9,
	-- The floor it breaks: its slabs this far out and this big, sinking on their own CRATER_HOLD seconds later, and the
	-- bricks of it thrown.
	CRATER = 4.2,
	CRATER_SIZE = 0.5,
	CRATER_HOLD = 0.9,
	SLABS = 70,
	SLAM = table.freeze({
		Core = 1,
		Bars = 6,
		DarkBars = 3,
		Glow = 1,
		Rays = 12,
		Streaks = 18,
		Pixels = 16,
		Shade = 9,
		Puffs = 9,
		Glints = 12,
	}),
	DUST = 12,
	SLAM_BRICKS = 9,
	-- The light in its seams before it bursts, a second at the end, and the burst itself.
	SEAM_RATE = 60,
	BURST = table.freeze({
		Core = 1,
		Bars = 7,
		Glow = 1,
		Rays = 14,
		Streaks = 16,
		Pixels = 9,
		Fire = 22,
		Shade = 6,
		Steam = 4,
		Glints = 14,
	}),
	-- Its lid clapping back on, and its lift-off.
	CLAP = table.freeze({ Streaks = 6, Steam = 5 }),
	LIFT = table.freeze({ Streaks = 8, Steam = 7 }),
	-- The weapon hanging: one shine off it, and the sparks of its way.
	SHINE = table.freeze({ Core = 1, Rays = 11, Glints = 8 }),
	TRAIL_RATE = 60,
	-- The power landing in the body.
	POWER = table.freeze({
		Core = 1,
		Bars = 9,
		DarkBars = 4,
		Glow = 1,
		Rays = 16,
		Streaks = 20,
		Fountain = 24,
		Shade = 12,
		Glints = 18,
		Halo = 1,
	}),
	-- First person throws this share of it, round the hands and not the lens.
	POWER_FIRST = table.freeze({ Rays = 9, Streaks = 14, Near = 34 }),
	-- Embers off the body that holds it, a second.
	AURA = 15,
	-- A shot of the loaner's, out of its front.
	SHOT = table.freeze({ ShotFire = 9, ShotSparks = 5 }),
	-- Its edge leaves fire this long as it swings.
	SWING_SECONDS = 0.3,
	-- Where one lands, and where a body falls to it.
	HIT = table.freeze({ Fire = 9, Shade = 2, Sparks = 4 }),
	KILL = table.freeze({ Core = 1, Bars = 5, Fire = 16, Shade = 5, Sparks = 6, Glints = 7, Soot = 2 }),
	-- Within NEAR studs of the eye: the weapon's own flames, small and many, and no white heart and no bars.
	HIT_NEAR = table.freeze({ Near = 11, Sparks = 3 }),
	KILL_NEAR = table.freeze({ Near = 30, Sparks = 5, Soot = 1 }),
	NEAR = 16,
	HITS = 8,
	KILLS = 6,
	-- No more of either in a frame, nor in a second: past that a crowd is one white blot.
	LANDINGS_FRAME = 3,
	HITS_SECOND = 16,
	KILLS_SECOND = 12,
	-- A cough: soot, dead sparks, and at its end the click.
	COUGH = table.freeze({ Soot = 4, Fizz = 7 }),
	CLICK = table.freeze({ Soot = 9, Fizz = 14, Pop = 1 }),
	-- The most of its smoke by the lens: off a gun looked along all of it was a ball that hid the throw.
	SOOT_NEAR = 2,
	-- The weapon bursting.
	BREAK = table.freeze({ Core = 1, Bars = 5, Dust = 8, Fizz = 12, Streaks = 9 }),
	-- By the lens, no white heart and no bars.
	BREAK_NEAR = table.freeze({ Dust = 5, Fizz = 10, Streaks = 7 }),
	BREAK_BRICKS = 16,
	BREAK_OUT = NumberRange.new(5, 15),
	BREAK_LIFT = NumberRange.new(8, 22),
	PIECES = 80,
	-- Lights: one that stays (0.35 at most: VFX.md 86) and the most a flash of it reaches.
	-- In the hands it is the Guitar's light: the glow of its body at rest and at a strum (guitarFx's), and its fire's over it, which
	-- flickers (guitarFx.Blaze).
	LIGHT = 0.06,
	LIGHT_STOKED = 0.2,
	LIGHT_MOST = 0.75,
	LIGHT_RANGE = 21,
	LIGHT_DECAY = 5,
	-- The pulse out over the floor.
	WAVE_THICKNESS = 0.05,
	WAVE_FILL = 0.94,
	WAVE_LIFT = 0.25,
	WAVE_HOT = 3.6,
	WAVE_COOL = 1.5,
	WAVE_STEPS = 20,
})

type TEmitters = { [string]: ParticleEmitter }
-- A burst: an attachment in the world and what it throws.
type TBurst = { At: Attachment, Emitters: TEmitters }
type TSheet = { Part: Part, Front: Decal, Tiles: Decal, Heat: number, Out: number }
type TWave = { Sheet: TSheet, Age: number, Seconds: number, Reach: number, Hue: Color3 }

export type TKit = {
	-- Where it lands.
	Mark: floorWarning.TFlat,
	MarkAge: number,
	Beams: { Beam },
	IsBeamOn: boolean,
	BeamTop: Attachment,
	BeamFoot: Attachment,
	BeamClear: number,
	-- The capsule's: its fire under it, its ribbon, the light in its seams.
	Tail: Part,
	TailEmitters: TEmitters,
	Ribbon: Trail,
	Seam: TBurst,
	-- The weapon's on its flight.
	Flight: Part,
	FlightEmitters: TEmitters,
	FlightTrail: Trail,
	-- What is thrown at once.
	Slam: TBurst,
	Dust: { TBurst },
	Burst: TBurst,
	Shine: TBurst,
	Power: TBurst,
	Break: TBurst,
	-- What rides the body, and the weapon in its hands.
	Aura: Part,
	AuraWeld: Weld,
	AuraEmitters: TEmitters,
	Gun: Part,
	GunWeld: Weld,
	GunEmitters: TEmitters,
	-- What burns along it, until when its edge leaves fire, and how big its own throws are drawn now.
	Flames: loanerFlames.TFlames,
	SwingUntil: number,
	Drawn: number,
	-- Where its smoke leaves it.
	Cough: Attachment,
	Light: PointLight,
	Bright: number,
	Flash: number,
	-- How far a shot has just lifted its fire, 0 to 1.
	Stoked: number,
	-- Each running emitter's Rate as last written: a frame asks no property.
	Rates: { [ParticleEmitter]: number },
	-- The share of every count it throws: a teammate's is thinner.
	Share: number,
}

local random = Random.new()
local particles = scaledEmitters.New()
local slabs = brokenFloor.NewPool("LoanerSlabs", Tune.SLABS)
local pieces = thrownPieces.NewPool("LoanerPieces", Tune.PIECES)
pieces.Landed = thrownPieces.BrickLanded
local folder: Folder? = nil
local freeKits: { TKit } = {}
local freeSheets: { TSheet } = {}
local waves: { TWave } = {}
local slabTemplates: { BasePart } = {}
local brickTemplates: { BasePart } = {}
local lastStepAt = -1

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "LoanerFx"
	made.Parent = Workspace
	folder = made
	return made
end
loanerFx.Folder = folderOf

-- Keys of (time, value); `varied`'s of (time, value, how far apart two particles' may be).
local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[(i + 1) // 2] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function varied(points: { number }): NumberSequence
	local keys = table.create(#points // 3)
	for i = 1, #points, 3 do
		keys[(i + 2) // 3] = NumberSequenceKeypoint.new(points[i], points[i + 1], points[i + 2])
	end
	return NumberSequence.new(keys)
end

local function ramp(...: any): ColorSequence
	local list = { ... }
	local keys = table.create(#list // 2)
	for i = 1, #list, 2 do
		keys[(i + 1) // 2] = ColorSequenceKeypoint.new(list[i], list[i + 1])
	end
	return ColorSequence.new(keys)
end

-- White-hot only as it is born, the hue, then its deep and dark while still solid. Under the dig's sky whatever adds its light
-- is white whatever its colour, so what must read as the charge's is laid on more than it is added (GLOW).
local GLOW = 0.35
local PAINT = ramp(0, WHITE, 0.1, Power.Pale, 0.3, Power.Hue, 0.7, Power.Deep, 1, Power.Dark)
local STREAK = ramp(0, Power.Pale, 0.15, Power.Pale, 0.45, Power.Hue, 1, Power.Mid)
local RAY = ramp(0, Power.Pale, 0.12, Power.Pale, 0.35, Power.Hue, 1, Power.Mid)
local DEEP = ramp(0, Power.Deep, 1, Power.Dark)
-- What it throws as it runs dry: a few points gone out into the grey of a burnt fuse.
local DUST = Color3.fromRGB(196, 178, 146)

-- The fires the weapon can burn with. Flames are the Guitar's ramp (VFX.md 59): yellow at birth and orange by a third of its life, as
-- from a white start short flames die yellow and read as sparkles. Hot is a burst's, Light what it throws on what is round it.
type TFire = {
	-- Laid over the Guitar's own; nil: its own.
	Palette: loanerFlames.TPalette?,
	Embers: ColorSequence,
	Fizz: ColorSequence,
	Pop: ColorSequence,
	Hot: ColorSequence,
	Shade: ColorSequence,
	Spark: ColorSequence,
	Core: ColorSequence,
	Hue: Color3,
	Light: Color3,
}
local Flame = houseFire.Flame
-- Off his lamps' cyan at once: any longer near white and by day it is steam.
-- On the Guitar's own keys (yellow, amber, orange, red, deep): white-hot at the root, then blues darker than they are meant to be seen:
-- the kit's sheet is lit half as bright again, and his cyan there was the dig's own sky.
local GOOBER = ramp(
	0,
	WHITE,
	0.1,
	Color3.fromRGB(64, 190, 255),
	0.3,
	Color3.fromRGB(12, 92, 224),
	0.62,
	Color3.fromRGB(14, 50, 168),
	1,
	Color3.fromRGB(12, 26, 100)
)
local FIRES: { [string]: TFire } = table.freeze({
	House = table.freeze({
		Embers = ramp(0, Flame.Hot, 0.15, Flame.Yellow, 0.5, Flame.Amber, 1, Flame.Red),
		Hot = houseFire.RAMP,
		Fizz = ramp(0, WHITE, 0.15, Flame.Yellow, 0.5, Flame.Orange, 1, Flame.BurntDark),
		Pop = ramp(0, WHITE, 1, Flame.Amber),
		Shade = ramp(0, Flame.Burnt, 1, Flame.BurntDark),
		Spark = ramp(0, Flame.Yellow, 0.08, Flame.Amber, 0.35, Flame.Orange, 1, Flame.Red),
		Core = ramp(0, WHITE, 0.4, Flame.Yellow, 1, Flame.Amber),
		Hue = Flame.Orange,
		-- The Guitar's as it burns.
		Light = Color3.fromRGB(255, 150, 40),
	}),
	Goober = table.freeze({
		Palette = table.freeze({
			Flames = GOOBER,
			Embers = ramp(0, WHITE, 0.15, Power.Pale, 0.5, Power.Hue, 1, Power.Mid),
			Heat = ramp(0, Power.Hue, 1, Power.Mid),
		}),
		Embers = ramp(0, WHITE, 0.15, Power.Pale, 0.5, Power.Hue, 1, Power.Mid),
		Hot = ramp(0, WHITE, 0.06, Power.Pale, 0.2, Power.Hue, 0.5, Power.Mid, 1, Power.Deep),
		Fizz = ramp(0, WHITE, 0.15, Power.Pale, 0.5, Power.Mid, 1, Power.Dark),
		Pop = ramp(0, WHITE, 1, Power.Hue),
		Shade = ramp(0, Power.Deep, 1, Power.Dark),
		Spark = STREAK,
		Core = ramp(0, WHITE, 0.4, Power.Pale, 1, Power.Hue),
		Hue = Power.Hue,
		Light = Power.Hue,
	}),
}) :: any
local Fire = FIRES[Tune.FIRE]
local Blaze = guitarFx.Blaze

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
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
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
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.EmissionDirection = Enum.NormalId.Top
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- ============================== The layers every burst here is made of (VFX.md 51, 68), `size` times a small blast's

-- Its white heart, whole on its first frame.
local function coreOf(parent: Instance, size: number)
	local core = newEmitter("Core", Sprites.BLOCK, parent)
	core.Lifetime = NumberRange.new(0.07, 0.09)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 4.6 * size, 1, 0.6 * size })
	core.Color = ramp(0, WHITE, 0.4, Power.Pale, 1, Power.Hue)
	core.LightEmission = 1
	core.Brightness = 1.8
	core.ZOffset = 1.5
end

-- The first frame's own picture: a few very long thin bars.
local function barsOf(parent: Instance, size: number, spread: number, hasDark: boolean)
	local kinds: { boolean } = if hasDark then { false, true } else { false }
	for _, isDark in kinds do
		local bars = newEmitter(if isDark then "DarkBars" else "Bars", Sprites.BLOCK, parent)
		bars.Lifetime = NumberRange.new(0.05, 0.075)
		bars.Speed = NumberRange.new(80 * size, 130 * size)
		bars.SpreadAngle = Vector2.new(spread, spread)
		bars.Drag = 14
		bars.Size = numbers({ 0, 2.6 * size, 1, 2 * size })
		bars.Squash = numbers({ 0, -3.6, 1, -3.6 })
		bars.Orientation = Enum.ParticleOrientation.VelocityParallel
		bars.Color = if isDark then DEEP else RAY
		bars.Transparency = numbers({ 0, 0.05, 0.6, 0.25, 1, 1 })
		bars.LightEmission = if isDark then 0 else GLOW
		bars.Brightness = if isDark then 1 else 1.8
		bars.ZOffset = 2
	end
end

-- The light it leaves standing once its heart is gone, behind the rest.
local function glowOf(parent: Instance, size: number)
	local glow = newEmitter("Glow", Sprites.SOFT, parent)
	glow.Lifetime = NumberRange.new(0.38, 0.46)
	glow.Speed = NumberRange.new(0.01)
	glow.Size = numbers({ 0, 8 * size, 0.3, 11 * size, 1, 12.5 * size })
	glow.Color = ramp(0, Power.Pale, 0.4, Power.Hue, 1, Power.Deep)
	glow.Transparency = numbers({ 0, 0.5, 0.35, 0.66, 1, 1 })
	glow.LightEmission = 1
	glow.ZOffset = -0.8
end

local function raysOf(parent: Instance, size: number)
	local rays = newEmitter("Rays", Sprites.BLOCK, parent)
	rays.Lifetime = NumberRange.new(0.16, 0.26)
	rays.Speed = NumberRange.new(26 * size, 42 * size)
	rays.Drag = 9
	rays.Size = numbers({ 0, 0.5 * size, 0.25, 2.3 * size, 0.6, 2 * size, 1, 0 })
	rays.Squash = numbers({ 0, -2.8, 1, -2.8 })
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Color = RAY
	rays.Transparency = numbers({ 0, 0.3, 0.5, 0.5, 1, 1 })
	rays.LightEmission = GLOW
	rays.Brightness = 1.25
	rays.ZOffset = 1.8
end

-- Thick glowing sparks flung past the burst's edge, gone before they turn to fall (VFX.md 69).
local function streaksOf(parent: Instance, size: number, spread: number, colors: ColorSequence): ParticleEmitter
	local streaks = newEmitter("Streaks", Sprites.BLOCK, parent)
	streaks.Lifetime = NumberRange.new(0.28, 0.42)
	streaks.Speed = NumberRange.new(38 * size, 70 * size)
	streaks.SpreadAngle = Vector2.new(spread, spread)
	streaks.Drag = 2.5
	streaks.Acceleration = Vector3.new(0, -30 * size, 0)
	streaks.Size = numbers({ 0, 0.95 * size, 0.7, 0.72 * size, 1, 0 })
	streaks.Squash = numbers({ 0, -2.7, 1, -2.2 })
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Color = colors
	streaks.LightEmission = GLOW
	streaks.Brightness = 1.7
	return streaks
end

-- Its cubes of light and their unlit deep third, out in three frames and hanging.
local function pixelsOf(parent: Instance, name: string, size: number, speed: NumberRange, spread: number, lift: number)
	local bright = newEmitter(name, Sprites.BLOCK, parent)
	voxels.Dress(bright)
	bright.Lifetime = NumberRange.new(0.4, 0.75)
	bright.Speed = speed
	bright.SpreadAngle = Vector2.new(spread, spread)
	bright.Drag = 6
	bright.Acceleration = Vector3.new(0, lift, 0)
	bright.Size = varied({ 0, 0.55 * size, 0.15 * size, 0.25, size, 0.3 * size, 0.85, 0.8 * size, 0.2 * size, 1, 0, 0 })
	bright.Color = PAINT
	bright.LightEmission = GLOW
	bright.Brightness = 1.4
	bright.ZOffset = 0.4
	local shade = newEmitter("Shade", Sprites.BLOCK, parent)
	voxels.Dress(shade)
	shade.Lifetime = NumberRange.new(0.45, 0.85)
	shade.Speed = speed
	shade.SpreadAngle = Vector2.new(spread, spread)
	shade.Drag = 6
	shade.Acceleration = Vector3.new(0, lift, 0)
	shade.Size =
		varied({ 0, 0.5 * size, 0.1 * size, 0.25, 0.9 * size, 0.2 * size, 0.85, 0.7 * size, 0.2 * size, 1, 0, 0 })
	shade.Color = DEEP
	shade.LightEmission = 0
	shade.ZOffset = 0.1
end

-- Small points left twinkling after it.
local function glintsOf(parent: Instance, size: number, colors: ColorSequence)
	local glints = newEmitter("Glints", Sprites.BLOCK, parent)
	voxels.Dress(glints)
	glints.Lifetime = NumberRange.new(0.6, 1.1)
	glints.Speed = NumberRange.new(9 * size, 22 * size)
	glints.Drag = 3.4
	glints.Acceleration = Vector3.new(0, 3, 0)
	glints.Size = numbers({ 0, 0.4 * size, 0.8, 0.3 * size, 1, 0 })
	glints.Color = colors
	glints.Transparency = numbers({ 0, 0, 0.2, 0.6, 0.35, 0, 0.5, 0.7, 0.65, 0, 0.82, 0.6, 1, 1 })
	glints.LightEmission = GLOW
	glints.Brightness = 1.6
end

local function puffsOf(
	parent: Instance,
	name: string,
	size: number,
	speed: NumberRange,
	spread: number,
	colors: ColorSequence
)
	local puffs = newEmitter(name, Sprites.PUFF, parent)
	puffs.Lifetime = NumberRange.new(0.5, 0.85)
	puffs.Speed = speed
	puffs.SpreadAngle = Vector2.new(spread, spread)
	puffs.Drag = 5
	puffs.Acceleration = Vector3.new(0, 3, 0)
	puffs.Size = numbers({ 0, 0.5 * size, 0.3, 1.2 * size, 1, 1.9 * size })
	puffs.Transparency = numbers({ 0, 0.35, 0.45, 0.6, 1, 1 })
	puffs.RotSpeed = NumberRange.new(-40, 40)
	puffs.Color = colors
	puffs.LightInfluence = 0.4
end

-- What builds a set ahead stops here for the frame (loanerFx.Warm); a set wanted at once is built through.
local isAhead = false
local function breathe()
	if isAhead then coroutine.yield() end
end

local function newBurst(name: string, build: (Attachment) -> ()): TBurst
	breathe()
	local at = Instance.new("Attachment")
	at.Name = `Loaner{name}`
	at.Parent = Workspace.Terrain
	build(at)
	local emitters: TEmitters = {}
	for _, child in at:GetChildren() do
		if child:IsA("ParticleEmitter") then emitters[child.Name] = child end
	end
	return { At = at, Emitters = emitters }
end

local function emittersOf(holder: Instance): TEmitters
	local emitters: TEmitters = {}
	for _, child in holder:GetChildren() do
		if child:IsA("ParticleEmitter") then emitters[child.Name] = child end
	end
	return emitters
end

-- The layers of a burst that are the weapon's fire and not the capsule's light, in its colours.
local function ignite(at: Attachment)
	local colors: { [string]: ColorSequence } = {
		Core = Fire.Core,
		Bars = Fire.Spark,
		Rays = Fire.Spark,
		Streaks = Fire.Spark,
		Glints = Fire.Embers,
		Glow = ramp(0, Fire.Hue, 1, Fire.Hue),
		Fountain = Fire.Hot,
		Shade = Fire.Shade,
		Halo = Fire.Spark,
	}
	for name, sequence in colors do
		local emitter = at:FindFirstChild(name)
		if emitter then (emitter :: ParticleEmitter).Color = sequence end
	end
end

-- The house fire thrown as a burst (Fire, and its unlit twin Shade), and thick sparks past it (Sparks).
local function blazeOf(parent: Instance, look: houseFire.TFire, sparks: number)
	look.Colors, look.Shades = Fire.Hot, Fire.Shade
	houseFire.Tongue(newEmitter("Fire", Sprites.BLOCK, parent), look)
	houseFire.Shade(newEmitter("Shade", Sprites.BLOCK, parent), look)
	streaksOf(parent, sparks, look.Spread, Fire.Spark).Name = "Sparks"
end

local function adopt(emitter: ParticleEmitter)
	scaledEmitters.Add(particles, emitter)
end

-- The same thrown by the lens (Near): the flames that burn on the weapon, `by` their size.
local function nearOf(parent: Instance, by: number, speed: NumberRange, spread: number)
	local near = loanerFlames.Burst("Near", parent, by, Fire.Palette, adopt)
	near.Lifetime = NumberRange.new(0.22, 0.55)
	near.Speed = speed
	near.SpreadAngle = Vector2.new(spread, spread)
	near.Drag = 6
	near.Acceleration = Vector3.new(0, 15, 0)
end

-- A ribbon `wide` across behind `part`: white-hot at its head, gone before what sheds it stops.
local function ribbonOf(part: Part, wide: number, seconds: number, colors: ColorSequence): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, wide / 2, 0), Vector3.new(0, -wide / 2, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.FaceCamera = true
	trail.Lifetime = seconds
	trail.MinLength = 0.1
	trail.LightEmission = 1
	trail.Brightness = 2
	trail.Color = colors
	trail.Transparency = numbers({ 0, 0.05, 0.6, 0.35, 1, 1 })
	trail.WidthScale = numbers({ 0, 1, 1, 0.1 })
	trail.Enabled = false
	trail.Parent = part
	return trail
end

-- ============================== A set

-- What rides the body that holds it: embers of its fire, rising.
local function buildAura(part: Part)
	local embers = newEmitter("Embers", Sprites.BLOCK, part)
	voxels.Dress(embers)
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Lifetime = NumberRange.new(0.6, 1.1)
	embers.Speed = NumberRange.new(2.5, 6)
	embers.Drag = 0.8
	embers.Size = varied({ 0, 0.14, 0, 0.2, 0.3, 0.1, 0.7, 0.22, 0.07, 1, 0, 0 })
	embers.Color = Fire.Embers
	embers.LightEmission = GLOW
	embers.Brightness = 1.6
	embers.Shape = Enum.ParticleEmitterShape.Box
	embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	-- Behind the body's own paint where it can be: it is worn, it never covers.
	embers.ZOffset = -0.6
end

-- What the weapon throws at once: its fire is loanerFlames'.
local function buildGun(part: Part)
	-- Its coughs, out of it and up, and a shot's fire, thrown the way it points (-Z).
	local cough = Instance.new("Attachment")
	cough.Name = "Cough"
	cough.Parent = part
	puffsOf(
		cough,
		"Soot",
		1,
		NumberRange.new(2.5, 5),
		35,
		ColorSequence.new(houseFire.Flame.Soot, houseFire.Flame.SootPale)
	)
	local fizz = newEmitter("Fizz", Sprites.BLOCK, cough)
	voxels.Dress(fizz)
	fizz.Lifetime = NumberRange.new(0.25, 0.5)
	fizz.Speed = NumberRange.new(5, 13)
	fizz.SpreadAngle = Vector2.new(80, 80)
	fizz.Drag = 1.5
	fizz.Acceleration = Vector3.new(0, -34, 0)
	fizz.Size = numbers({ 0, 0.24, 0.7, 0.17, 1, 0 })
	fizz.Color = Fire.Fizz
	fizz.LightEmission = GLOW
	fizz.Brightness = 1.6
	local pop = newEmitter("Pop", Sprites.SOFT, cough)
	pop.Lifetime = NumberRange.new(0.1)
	pop.Speed = NumberRange.new(0)
	pop.Size = numbers({ 0, 1.2, 1, 0.3 })
	pop.Color = Fire.Pop
	pop.Transparency = numbers({ 0, 0.3, 1, 1 })
	pop.LightEmission = 1
	local shot = Instance.new("Attachment")
	shot.Name = "Shot"
	shot.CFrame = CFrame.fromMatrix(Vector3.new(0, 0, -part.Size.Z / 2), Vector3.xAxis, -Vector3.zAxis)
	shot.Parent = part
	local fire = loanerFlames.Burst("Fire", shot, 0.7, Fire.Palette, adopt)
	fire.Lifetime = NumberRange.new(0.12, 0.26)
	fire.Speed = NumberRange.new(9, 26)
	fire.SpreadAngle = Vector2.new(34, 34)
	fire.Drag = 7
	fire.Acceleration = Vector3.new(0, 5, 0)
	streaksOf(shot, 0.5, 34, Fire.Spark).Name = "Sparks"
end

-- The stream of light over its place, chestBeam's three layers: the dig's sky is the charge's own colour, so its stroke is paint
-- a tone deeper and never added light.
type TBeamLook = { Texture: string, Wide: number, Color: Color3, Glow: number, Clear: number }
local BEAMS: { TBeamLook } = table.freeze({
	table.freeze({ Texture = Sprites.HALO, Wide = 5.5, Color = Power.Mid, Glow = 0.3, Clear = 0.45 }),
	table.freeze({ Texture = "", Wide = 1.1, Color = Power.Mid, Glow = 0, Clear = 0.15 }),
	table.freeze({ Texture = "", Wide = 0.45, Color = Power.Pale, Glow = 0.6, Clear = 0 }),
}) :: any

local function newKit(): TKit
	local home = folderOf()
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, foot.Name = "LoanerBeamTop", "LoanerBeamFoot"
	top.Parent, foot.Parent = Workspace.Terrain, Workspace.Terrain
	local beams = table.create(#BEAMS)
	for index, look in BEAMS do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = foot, top
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Texture = look.Texture
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = 0
		beam.Width0, beam.Width1 = look.Wide, look.Wide
		beam.Color = ColorSequence.new(look.Color)
		beam.LightEmission = look.Glow
		beam.LightInfluence = 0
		beam.ZOffset = index * 0.05
		beam.Enabled = false
		beam.Parent = foot
		beams[index] = beam
	end

	breathe()
	local tail = newPart("Tail", Vector3.new(1.5, 0.6, 1.5))
	local fire: houseFire.TFire = {
		Size = 1.7,
		Life = NumberRange.new(0.16, 0.3),
		Speed = NumberRange.new(2, 8),
		Spread = 180,
		Rise = 3,
		Drag = 4,
		Colors = ramp(0, WHITE, 0.08, Power.Pale, 0.3, Power.Hue, 0.7, Power.Mid, 1, Power.Deep),
		Shades = DEEP,
	}
	houseFire.Tongue(newEmitter("Fire", Sprites.BLOCK, tail), fire)
	houseFire.Shade(newEmitter("FireShade", Sprites.BLOCK, tail), fire)
	houseFire.Soot(newEmitter("Soot", Sprites.PUFF, tail), 3)
	local ribbon = ribbonOf(tail, Tune.RIBBON, 0.32, ramp(0, WHITE, 0.2, Power.Pale, 0.6, Power.Hue, 1, Power.Deep))
	tail.Parent = home

	local flight = newPart("Flight", Vector3.new(0.8, 0.8, 0.8))
	local shed = newEmitter("Shed", Sprites.BLOCK, flight)
	voxels.Dress(shed)
	shed.Lifetime = NumberRange.new(0.3, 0.55)
	shed.Speed = NumberRange.new(1, 4)
	shed.Drag = 3
	shed.Size = numbers({ 0, 0.5, 0.7, 0.32, 1, 0 })
	shed.Color = PAINT
	shed.LightEmission = 0.5
	shed.Brightness = 1.6
	local halo = newEmitter("Halo", Sprites.SOFT, flight)
	halo.Lifetime = NumberRange.new(0.3)
	halo.Speed = NumberRange.new(0)
	halo.Size = numbers({ 0, 7, 0.5, 8, 1, 7 })
	halo.Color = ColorSequence.new(Power.Hue)
	halo.Transparency = numbers({ 0, 1, 0.5, 0.72, 1, 1 })
	halo.LightEmission = 1
	halo.LockedToPart = true
	halo.ZOffset = -2.5
	local flightTrail = ribbonOf(flight, 1.1, 0.14, ramp(0, Power.Pale, 0.3, Power.Hue, 1, Power.Deep))
	flightTrail.LightEmission = GLOW
	flightTrail.Brightness = 1.4
	flight.Parent = home

	breathe()
	local aura = newPart("Aura", Vector3.new(3.4, 5, 2.6))
	buildAura(aura)
	local auraWeld = heldRide.Weld(aura)
	local auraEmitters = emittersOf(aura)
	local gun = newPart("Charge", Vector3.new(0.7, 0.9, 2.8))
	buildGun(gun)
	local gunWeld = heldRide.Weld(gun)
	local gunEmitters = emittersOf(gun)
	for _, holder in { "Cough", "Shot" } do
		for name, emitter in emittersOf(gun:FindFirstChild(holder) :: Instance) do
			gunEmitters[if holder == "Shot" then `Shot{name}` else name] = emitter
		end
	end
	local cough = gun:FindFirstChild("Cough") :: Attachment
	cough.Parent = Workspace.Terrain
	local flames = loanerFlames.New(gun, Fire.Palette, adopt, breathe)
	local light = Instance.new("PointLight")
	light.Color = Power.Hue
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = gun

	-- Flat along the floor, each its own way (an emitter's spread is a cone, never a disc).
	local dust = table.create(Tune.DUST // 2)
	for index = 1, Tune.DUST // 2 do
		dust[index] = newBurst(`Dust{index}`, function(at)
			local puffs = newEmitter("Dust", Sprites.PUFF, at)
			puffs.Lifetime = NumberRange.new(0.6, 0.95)
			puffs.Speed = NumberRange.new(34, 58)
			puffs.SpreadAngle = Vector2.new(9, 26)
			puffs.Drag = 8
			puffs.Acceleration = Vector3.new(0, 2, 0)
			puffs.Size = numbers({ 0, 0.9, 0.25, 2.1, 1, 3 })
			puffs.Transparency = numbers({ 0, 0.5, 0.4, 0.64, 1, 1 })
			puffs.RotSpeed = NumberRange.new(-40, 40)
			puffs.Color = ColorSequence.new(DUST)
			puffs.LightInfluence = 0.6
		end)
	end

	return {
		Mark = floorWarning.NewFlat("LoanerMark", ETelegraphs.Circle, Tune.MARK, home),
		MarkAge = 0,
		Beams = beams,
		IsBeamOn = false,
		BeamTop = top,
		BeamFoot = foot,
		BeamClear = 1,
		Tail = tail,
		TailEmitters = emittersOf(tail),
		Ribbon = ribbon,
		-- Light out between its petals as they strain, up its sides.
		Seam = newBurst("Seam", function(at)
			streaksOf(at, 0.5, 62, STREAK)
			puffsOf(
				at,
				"Steam",
				1.1,
				NumberRange.new(5, 11),
				80,
				ColorSequence.new(WHITE, Color3.fromRGB(196, 220, 236))
			)
		end),
		Flight = flight,
		FlightEmitters = emittersOf(flight),
		FlightTrail = flightTrail,
		Slam = newBurst("Slam", function(at)
			coreOf(at, 1)
			barsOf(at, 1, 80, true)
			glowOf(at, 1)
			raysOf(at, 1)
			streaksOf(at, 0.9, 72, STREAK)
			pixelsOf(at, "Pixels", 0.75, NumberRange.new(18, 40), 74, -18)
			glintsOf(at, 1, STREAK)
			puffsOf(at, "Puffs", 1.9, NumberRange.new(6, 15), 65, ColorSequence.new(DUST, DUST:Lerp(WHITE, 0.25)))
		end),
		Dust = dust,
		Burst = newBurst("Burst", function(at)
			coreOf(at, 1.1)
			barsOf(at, 1, 60, false)
			glowOf(at, 0.9)
			raysOf(at, 1.05)
			streaksOf(at, 0.95, 42, STREAK)
			pixelsOf(at, "Pixels", 0.6, NumberRange.new(16, 40), 48, -16)
			-- What was in it is burning already: its flash's heart and half its pixels are the weapon's fire, the rest the lamps' light.
			local core = at:FindFirstChild("Core") :: ParticleEmitter
			core.Color = Fire.Core
			houseFire.Tongue(newEmitter("Fire", Sprites.BLOCK, at), {
				Size = 0.8,
				Life = NumberRange.new(0.35, 0.65),
				Speed = NumberRange.new(16, 40),
				Spread = 40,
				Rise = 6,
				Drag = 6,
				Colors = Fire.Hot,
			})
			glintsOf(at, 1, STREAK)
			puffsOf(
				at,
				"Steam",
				1.8,
				NumberRange.new(8, 18),
				85,
				ColorSequence.new(WHITE, Color3.fromRGB(196, 220, 236))
			)
		end),
		Shine = newBurst("Shine", function(at)
			coreOf(at, 0.8)
			raysOf(at, 1.1)
			glintsOf(at, 0.8, STREAK)
			ignite(at)
		end),
		Power = newBurst("Power", function(at)
			coreOf(at, 1.1)
			barsOf(at, 1.15, 180, true)
			glowOf(at, 1)
			raysOf(at, 1.25)
			streaksOf(at, 1, 110, STREAK)
			pixelsOf(at, "Fountain", 0.6, NumberRange.new(14, 38), 50, -14)
			nearOf(at, 0.4, NumberRange.new(6, 22), 180)
			glintsOf(at, 1, STREAK)
			local ring = newEmitter("Halo", Sprites.FATFRAME, at)
			ring.SpreadAngle = Vector2.zero
			ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			ring.Lifetime = NumberRange.new(0.32)
			ring.Speed = NumberRange.new(9)
			ring.Size = numbers({ 0, 3, 0.3, 7, 1, 8.5 })
			ring.Color = RAY
			ring.Transparency = numbers({ 0, 0.1, 0.5, 0.45, 1, 1 })
			ring.LightEmission = 0.8
			ring.Brightness = 1.6
			ignite(at)
		end),
		Break = newBurst("Break", function(at)
			coreOf(at, 0.7)
			barsOf(at, 0.7, 180, false)
			streaksOf(at, 0.6, 180, Fire.Fizz)
			puffsOf(at, "Dust", 1.5, NumberRange.new(5, 12), 180, ColorSequence.new(DUST:Lerp(WHITE, 0.3), DUST))
			local fizz = newEmitter("Fizz", Sprites.BLOCK, at)
			voxels.Dress(fizz)
			fizz.Lifetime = NumberRange.new(0.3, 0.6)
			fizz.Speed = NumberRange.new(9, 22)
			fizz.Drag = 2
			fizz.Acceleration = Vector3.new(0, -30, 0)
			fizz.Size = numbers({ 0, 0.42, 0.7, 0.3, 1, 0 })
			fizz.Color = Fire.Fizz
			fizz.LightEmission = GLOW
			fizz.Brightness = 1.6
			ignite(at)
		end),
		Aura = aura,
		AuraWeld = auraWeld,
		AuraEmitters = auraEmitters,
		Gun = gun,
		GunWeld = gunWeld,
		GunEmitters = gunEmitters,
		Flames = flames,
		SwingUntil = 0,
		Drawn = 1,
		Cough = cough,
		Light = light,
		Bright = 0,
		Flash = 0,
		Stoked = 0,
		Rates = {},
		Share = 1,
	}
end

local building: thread? = nil
local built: TKit? = nil

-- One more piece of the set being built ahead.
local function buildOn()
	local thread = building or coroutine.create(function()
		built = newKit()
	end)
	building = thread
	isAhead = true
	local isFine, failed = coroutine.resume(thread)
	isAhead = false
	if coroutine.status(thread) ~= "dead" then return end
	building = nil
	if not isFine then warn(`[loanerFx] {failed}`) end
	local made = built
	built = nil
	if made then table.insert(freeKits, made) end
end

-- Sets built ahead of a drop, a piece a call, until `count` wait: true once they do.
function loanerFx.Warm(count: number): boolean
	if #freeKits >= count then return true end
	buildOn()
	return false
end

-- A set for one loan, throwing `share` of every count.
function loanerFx.TakeKit(share: number): TKit
	-- One half built is nearly there.
	while #freeKits == 0 and building do
		buildOn()
	end
	local kit = table.remove(freeKits) or newKit()
	kit.Share = share
	kit.MarkAge = 0
	kit.Flash = 0
	kit.Stoked = 0
	return kit
end

local function setRate(kit: TKit, emitter: ParticleEmitter, perSecond: number)
	local whole = math.round(perSecond * fxBudget.Scale() * kit.Share)
	-- A trickle on a low screen is still a trickle.
	if whole == 0 and perSecond > 0 then whole = 1 end
	if kit.Rates[emitter] == whole then return end
	kit.Rates[emitter] = whole
	emitter.Rate = whole
	emitter.Enabled = whole > 0
end

local function throw(kit: TKit, burst: TBurst, layers: { [string]: number }, at: CFrame)
	burst.At.WorldCFrame = at
	for name, count in layers do
		local emitter = burst.Emitters[name]
		if emitter then fxBudget.Emit(emitter, if count > 1 then math.max(count * kit.Share, 1) else 1, at.Position) end
	end
end

-- Done with: nothing of it runs, and it waits for the next loan (what it threw lives out where it is).
function loanerFx.FreeKit(kit: TKit)
	loanerFx.Rest(kit)
	loanerFx.HideMark(kit)
	loanerFx.Tail(kit, nil)
	loanerFx.Fly(kit, nil)
	table.insert(freeKits, kit)
end

-- ============================== Coming down

local function showBeam(kit: TKit, isOn: boolean)
	if kit.IsBeamOn == isOn then return end
	kit.IsBeamOn = isOn
	for _, beam in kit.Beams do
		beam.Enabled = isOn
	end
end

-- Where it lands, `at` its floor, `left` seconds before it does and `share` of its fall gone: the players' mark in GOOBER's
-- light, and a stream of it standing there, which the eye finds before the capsule is in the picture.
function loanerFx.DrawMark(kit: TKit, at: Vector3, share: number, left: number, dt: number)
	kit.MarkAge += dt
	local age = kit.MarkAge
	local heat = floorWarning.Heat(left)
	floorWarning.DrawFlat(
		kit.Mark,
		CFrame.new(at),
		Tune.MARK,
		0,
		floorWarning.PopScale(age),
		floorWarning.Pulse(kit.Mark, Power.Hue, dt, floorWarning.PulseHz(share), heat),
		floorWarning.PopClear(age),
		share,
		floorWarning.FillTint(Power.Hue, heat),
		0
	)
	if not kit.IsBeamOn then
		kit.BeamFoot.WorldPosition = at
		kit.BeamTop.WorldPosition = at + UP * Tune.BEAM_TALL
		kit.BeamClear = -1
		showBeam(kit, true)
	end
	-- In over a blink, breathing, and thinned away as the capsule comes down behind it: that is what the eye is on by then.
	local whole = math.min(age / 0.15, 1) * math.clamp((left - 0.15) / 0.5, 0, 1)
	local clear = math.round((1 - whole * (0.88 + 0.12 * math.sin(age * 16))) * 20) / 20
	if clear == kit.BeamClear then return end
	kit.BeamClear = clear
	for index, beam in kit.Beams do
		local foot = 1 - (1 - BEAMS[index].Clear) * (1 - clear)
		beam.Transparency = numbers({ 0, foot, 0.45, 0.4 + 0.6 * foot, 1, 1 })
	end
end

function loanerFx.HideMark(kit: TKit)
	showBeam(kit, false)
	floorWarning.DrawFlat(kit.Mark, CFrame.new(0, -400, 0), Tune.MARK, 0, 1, WHITE, 1, 0, WHITE, 1)
end

-- The mark flashing white as it lands, `t` of the way through it: false once it has.
function loanerFx.FlashMark(kit: TKit, at: Vector3, age: number): boolean
	showBeam(kit, false)
	local t = age / floorWarning.Look.IMPACT_SECONDS
	if t >= 1 then
		loanerFx.HideMark(kit)
		return false
	end
	local swell, tint, clear = floorWarning.Impact(Power.Hue, t)
	floorWarning.DrawFlat(kit.Mark, CFrame.new(at), Tune.MARK, 0, swell, tint, clear, 0, tint, 1)
	return true
end

-- Its fire, soot and ribbon at `frame` (under it, +Y the way they are shed); nil: out.
function loanerFx.Tail(kit: TKit, frame: CFrame?)
	local emitters = kit.TailEmitters
	local isOn = frame ~= nil
	if frame then kit.Tail.CFrame = frame end
	if isOn and not kit.Ribbon.Enabled then kit.Ribbon:Clear() end
	if kit.Ribbon.Enabled ~= isOn then kit.Ribbon.Enabled = isOn end
	setRate(kit, emitters.Fire, if isOn then Tune.FIRE_RATE else 0)
	setRate(kit, emitters.FireShade, if isOn then Tune.SHADE_RATE else 0)
	setRate(kit, emitters.Soot, if isOn then Tune.SOOT_RATE else 0)
end

local function studBlock(name: string, size: Vector3): Part
	local part = newPart(name, size)
	part.Transparency = 0
	part.Material = Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Inlet
	return part
end

local function slabsOf(): { BasePart }
	if #slabTemplates == 0 then
		for index, size in { Vector3.new(1.2, 0.8, 1.2), Vector3.new(1.8, 1.1, 1.5), Vector3.new(2.4, 1.4, 2) } do
			slabTemplates[index] = studBlock(`Slab{index}`, size)
		end
	end
	return slabTemplates
end

local function bricksOf(): { BasePart }
	if #brickTemplates == 0 then
		for index, size in { Vector3.new(0.9, 0.36, 0.9), Vector3.new(0.6, 0.6, 0.6), Vector3.new(0.45, 0.3, 0.9) } do
			brickTemplates[index] = studBlock(`Brick{index}`, size)
		end
	end
	return brickTemplates
end

-- What a drop breaks and throws, built a few a call before it: true once it all waits.
function loanerFx.WarmPieces(): boolean
	return brokenFloor.Warm(slabs, slabsOf(), Tune.SLABS // 2, 1) and thrownPieces.Warm(pieces, bricksOf())
end

-- `count` bricks in `colors` thrown out of `at`, over a floor at `floorY`.
local function throwBricks(
	at: Vector3,
	colors: { Color3 },
	count: number,
	out: NumberRange,
	lift: NumberRange,
	floorY: number
)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - at).Magnitude else 0
	local templates = bricksOf()
	for index = 1, thrownPieces.Allowed(pieces, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			pieces,
			templates[random:NextInteger(1, #templates)],
			colors[(index - 1) % #colors + 1],
			at + way * random:NextNumber(0.1, 0.6) + UP * random:NextNumber(-0.3, 0.3),
			way * random:NextNumber(out.Min, out.Max) + UP * random:NextNumber(lift.Min, lift.Max),
			floorY
		)
	end
end

-- Dust out along the floor all round `at`, `share` of the slam's.
local function throwDust(kit: TKit, at: Vector3, share: number)
	local turn = random:NextNumber(0, math.pi)
	for index, dust in kit.Dust do
		local angle = turn + index / #kit.Dust * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0.06, math.sin(angle)).Unit
		dust.At.WorldCFrame = CFrame.fromMatrix(at + way * 1.5 + UP * 0.5, way:Cross(UP).Unit, way)
		fxBudget.Emit(dust.Emitters.Dust, Tune.DUST / #kit.Dust * kit.Share * share, at)
	end
end

-- Down at `at` on a floor of `color`, throwing the crowd back out to `reach`: whole on its frame, the dust and the pulse out
-- over the floor after it.
function loanerFx.Slam(kit: TKit, at: Vector3, color: Color3, reach: number)
	throw(kit, kit.Slam, Tune.SLAM, CFrame.new(at + UP * 1.2))
	throwDust(kit, at, 1)
	brokenFloor.Crater(slabs, slabsOf(), at, color, Tune.CRATER, Tune.CRATER_HOLD, { Size = Tune.CRATER_SIZE })
	throwBricks(
		at + UP,
		{ color },
		math.round(Tune.SLAM_BRICKS * kit.Share),
		NumberRange.new(6, 16),
		NumberRange.new(14, 28),
		at.Y
	)
	loanerFx.Wave(at, reach, 0.42)
	loanerFx.Light(kit, at + UP * 3)
	kit.Flash = 1
end

-- ============================== Opening

-- The light forced out of its seams at `at`, `share` of the way to its burst: a few more each frame.
function loanerFx.Strain(kit: TKit, at: Vector3, share: number, dt: number)
	local count = Tune.SEAM_RATE * share * dt
	kit.Seam.At.WorldCFrame = CFrame.new(at)
	local whole = math.floor(count) + (if random:NextNumber() < count % 1 then 1 else 0)
	if whole > 0 then fxBudget.Emit(kit.Seam.Emitters.Streaks, whole, at) end
	if random:NextNumber() < 14 * dt then fxBudget.Emit(kit.Seam.Emitters.Steam, 1, at) end
end

-- Its petals off at `at`: what was in it goes up.
function loanerFx.Burst(kit: TKit, at: Vector3)
	throw(kit, kit.Burst, Tune.BURST, CFrame.new(at))
	loanerFx.Light(kit, at + UP * 2)
	kit.Flash = 1
end

-- What the weapon sheds as it flies, its middle at `at`; nil: it is there.
function loanerFx.Fly(kit: TKit, at: CFrame?)
	local isOn = at ~= nil
	if at then kit.Flight.CFrame = at end
	if isOn and not kit.FlightTrail.Enabled then kit.FlightTrail:Clear() end
	if kit.FlightTrail.Enabled ~= isOn then
		kit.FlightTrail.Enabled = isOn
		-- In first person it ends across the lens.
		if not isOn then kit.FlightTrail:Clear() end
	end
	setRate(kit, kit.FlightEmitters.Shed, if isOn then Tune.TRAIL_RATE else 0)
	setRate(kit, kit.FlightEmitters.Halo, if isOn then 9 else 0)
end

-- It hangs at `at`, and shines.
function loanerFx.Shine(kit: TKit, at: Vector3)
	throw(kit, kit.Shine, Tune.SHINE, CFrame.new(at))
end

-- ============================== In the hands

-- The power lands in the body whose hands are at `at`, its floor at `feet`; `isFirst`, seen through its own eyes.
function loanerFx.PowerUp(kit: TKit, at: Vector3, feet: Vector3, reach: number, isFirst: boolean)
	throw(kit, kit.Power, if isFirst then Tune.POWER_FIRST else Tune.POWER, CFrame.new(at))
	loanerFx.Wave(feet, reach, 0.5, Fire.Hue)
	kit.Flash = 1
end

-- What it throws off the weapon, as big as the weapon is drawn.
local function drawGunAt(kit: TKit, scale: number)
	local by = scale / kit.Drawn
	if math.abs(by - 1) < 0.02 then return end
	kit.Drawn = scale
	for _, emitter in kit.GunEmitters do
		local keys = emitter.Size.Keypoints
		for index, key in keys do
			keys[index] = NumberSequenceKeypoint.new(key.Time, key.Value * by, key.Envelope * by)
		end
		emitter.Size = NumberSequence.new(keys)
		emitter.Speed = NumberRange.new(emitter.Speed.Min * by, emitter.Speed.Max * by)
	end
end

-- Its fire fitted to the weapon of `modelName`, its box `size` big as it is drawn, at `scale` of the Tool's own size. `isFirst`: seen
-- through its holder's eyes; `isAimed`: one looked along there.
function loanerFx.FitGun(kit: TKit, modelName: string, size: Vector3, scale: number, isFirst: boolean, isAimed: boolean)
	drawGunAt(kit, scale)
	loanerFlames.Fit(kit.Flames, modelName, size, isFirst, isAimed)
	local shot = kit.GunEmitters.ShotFire.Parent :: Attachment
	shot.Position = Vector3.new(0, kit.Flames.Front.Y * 0.5, -size.Z / 2)
end

-- What rides the body (its root, nil: not drawn, or its own eyes) and the weapon (its Handle as it is drawn), at `power` (0 to
-- 1) of its fire, `heat` of what it has just killed. `offset` is the weapon's middle in the Handle's space, `sighted` how far its
-- sights are up to the eye.
function loanerFx.Ride(
	kit: TKit,
	root: BasePart?,
	handle: BasePart?,
	offset: CFrame,
	power: number,
	isFirst: boolean,
	heat: number,
	sighted: number
)
	if root then
		heldRide.Place(kit.AuraWeld, root, CFrame.identity, CFrame.new(0, -0.4, 0))
		if kit.Aura.Parent == nil then kit.Aura.Parent = folderOf() end
	end
	setRate(kit, kit.AuraEmitters.Embers, if root then Tune.AURA * power else 0)

	if handle then
		heldRide.Place(kit.GunWeld, handle, CFrame.identity, offset)
		if kit.Gun.Parent == nil then kit.Gun.Parent = folderOf() end
		if kit.Light.Parent ~= kit.Gun then
			kit.Light.Parent = kit.Gun
			kit.Light.Color = Fire.Light
		end
	end
	local now = os.clock()
	loanerFlames.Step(
		kit.Flames,
		now,
		if handle then power else 0,
		heat,
		kit.Share,
		if isFirst then Workspace.CurrentCamera.CFrame else nil,
		sighted,
		handle ~= nil and power > 0 and now < kit.SwingUntil
	)
	kit.Stoked = math.max(kit.Stoked, heat)
end

-- Nothing rides anybody.
function loanerFx.Rest(kit: TKit)
	setRate(kit, kit.AuraEmitters.Embers, 0)
	loanerFlames.Rest(kit.Flames)
	kit.SwingUntil = 0
end

-- The body and its weapon are gone from the world with what rode them: the parts are kept.
function loanerFx.LetGo(kit: TKit)
	loanerFx.Rest(kit)
	loanerFlames.Cool(kit.Flames)
	kit.AuraWeld.Part0 = nil
	kit.GunWeld.Part0 = nil
	kit.Aura.Parent = nil
	kit.Gun.Parent = nil
end

-- A shot of it, `strength` (a stream's tick is a little of one): its fire flares, and leaves its front with the gun's own.
-- `isSwing`: it cuts, so its edge leaves fire behind it and nothing leaves its front.
function loanerFx.Shot(kit: TKit, strength: number, isSwing: boolean)
	loanerFlames.Stoke(kit.Flames, strength, kit.Share)
	kit.Stoked = 1
	if isSwing then
		kit.SwingUntil = os.clock() + Tune.SWING_SECONDS
		return
	end
	local at = kit.Gun.Position
	for name, count in Tune.SHOT :: { [string]: number } do
		fxBudget.Emit(kit.GunEmitters[name], math.max(count * strength * kit.Share, 1), at)
	end
end

-- ============================== Where it lands

type TLandings = {
	List: { TBurst },
	Next: number,
	Frame: number,
	InFrame: number,
	Left: number,
	At: number,
	Second: number,
}

local function newLandings(second: number): TLandings
	return { List = {}, Next = 1, Frame = 0, InFrame = 0, Left = second / 4, At = 0, Second = second }
end
local hits, kills = newLandings(Tune.HITS_SECOND), newLandings(Tune.KILLS_SECOND)
local frame = 0

local function newHit(): TBurst
	return newBurst("Hit", function(at)
		blazeOf(at, {
			Size = 0.62,
			Life = NumberRange.new(0.22, 0.42),
			Speed = NumberRange.new(5, 15),
			Spread = 100,
			Rise = 12,
			Drag = 5,
		}, 0.55)
		nearOf(at, 0.5, NumberRange.new(5, 14), 100)
	end)
end

local function newKill(): TBurst
	return newBurst("Kill", function(at)
		coreOf(at, 0.6)
		barsOf(at, 0.65, 150, false)
		blazeOf(at, {
			Size = 0.95,
			Life = NumberRange.new(0.35, 0.65),
			Speed = NumberRange.new(7, 24),
			Spread = 75,
			Rise = 14,
			Drag = 5,
		}, 0.75)
		nearOf(at, 0.6, NumberRange.new(7, 22), 75)
		glintsOf(at, 0.8, Fire.Embers)
		houseFire.Soot(newEmitter("Soot", Sprites.PUFF, at), 2.2)
		ignite(at)
	end)
end

-- What its shots land with, built one a call: true once all wait.
function loanerFx.WarmLandings(): boolean
	if #hits.List < Tune.HITS then
		table.insert(hits.List, newHit())
		return false
	end
	if #kills.List < Tune.KILLS then
		table.insert(kills.List, newKill())
		return false
	end
	return true
end

-- The next of `landings` to throw, nil when enough were.
local function takeLanding(landings: TLandings, most: number, build: () -> TBurst): TBurst?
	local now = os.clock()
	landings.Left = math.min(landings.Left + (now - landings.At) * landings.Second, landings.Second / 4)
	landings.At = now
	if landings.Frame ~= frame then
		landings.Frame, landings.InFrame = frame, 0
	end
	if landings.Left < 1 or landings.InFrame >= Tune.LANDINGS_FRAME then return nil end
	landings.Left -= 1
	landings.InFrame += 1
	local index = landings.Next
	landings.Next = index % most + 1
	local burst = landings.List[index]
	if not burst then
		burst = build()
		landings.List[index] = burst
	end
	return burst
end

local function isByLens(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude < Tune.NEAR
end

-- A blow of it landing at `at`.
function loanerFx.Hit(kit: TKit, at: Vector3)
	local burst = takeLanding(hits, Tune.HITS, newHit)
	if burst then throw(kit, burst, if isByLens(at) then Tune.HIT_NEAR else Tune.HIT, CFrame.new(at)) end
end

-- A body fallen to it, its chest at `at`.
function loanerFx.Kill(kit: TKit, at: Vector3)
	local burst = takeLanding(kills, Tune.KILLS, newKill)
	if burst then throw(kit, burst, if isByLens(at) then Tune.KILL_NEAR else Tune.KILL, CFrame.new(at)) end
end

-- Thrown in the world: the Tool is gone a blink after its last, and took the smoke with it.
local function cough(kit: TKit, layers: { [string]: number }, strength: number)
	kit.Cough.WorldPosition = kit.Gun.Position
	local isNear = isByLens(kit.Gun.Position)
	for name, whole in layers do
		local emitter = kit.GunEmitters[name]
		local count = if isNear and name == "Soot" then math.min(whole, Tune.SOOT_NEAR) else whole
		fxBudget.Emit(emitter, math.max(math.round(count * strength * kit.Share), 1), kit.Gun.Position)
	end
end

-- It coughs, `strength` (0 to 1) as it runs out.
function loanerFx.Cough(kit: TKit, strength: number)
	cough(kit, Tune.COUGH, 0.4 + 0.6 * strength)
end

-- Dry: a dead click.
function loanerFx.Click(kit: TKit)
	cough(kit, Tune.CLICK, 1)
end

-- The weapon bursts at `at` into bricks of `colors`, over a floor at `floorY`; `isNear`, right before its player's own eyes.
function loanerFx.Break(kit: TKit, at: Vector3, colors: { Color3 }, floorY: number, isNear: boolean)
	throw(kit, kit.Break, if isNear then Tune.BREAK_NEAR else Tune.BREAK, CFrame.new(at))
	throwBricks(
		at,
		colors,
		math.max(math.round(Tune.BREAK_BRICKS * kit.Share), 6),
		Tune.BREAK_OUT,
		Tune.BREAK_LIFT,
		floorY
	)
end

-- ============================== Leaving

-- Its lid back on at `at`: a clunk of light and steam.
function loanerFx.Clap(kit: TKit, at: Vector3)
	throw(kit, kit.Seam, Tune.CLAP, CFrame.new(at))
end

-- Off the floor at `at` on its own fire.
function loanerFx.Lift(kit: TKit, at: Vector3)
	throwDust(kit, at, 0.7)
	throw(kit, kit.Seam, Tune.LIFT, CFrame.new(at + UP * 0.4))
end

-- ============================== Its light and its pulses

-- The set's one light, stood at `at` in the world until it next rides a weapon.
function loanerFx.Light(kit: TKit, at: Vector3)
	kit.Shine.At.WorldPosition = at
	if kit.Light.Parent ~= kit.Shine.At then
		kit.Light.Parent = kit.Shine.At
		kit.Light.Color = Power.Hue
	end
end

-- One frame of it, at `steady` (0 to 1) of what stays, its flash dying away.
function loanerFx.StepLight(kit: TKit, steady: number, dt: number)
	kit.Flash *= math.exp(-Tune.LIGHT_DECAY * dt)
	kit.Stoked *= math.exp(-Tune.LIGHT_DECAY * dt)
	local flicker = 1 + Blaze.Flicker * math.noise(os.clock() * Blaze.FlickerRate, 0.5)
	local rest = (Tune.LIGHT + (Tune.LIGHT_STOKED - Tune.LIGHT) * kit.Stoked + Blaze.Light * flicker) * steady
	local bright = rest + (Tune.LIGHT_MOST - rest) * kit.Flash
	local written = math.round(bright * 50) / 50
	if written == kit.Bright then return end
	kit.Bright = written
	kit.Light.Brightness = written
end

local function newSheet(): TSheet
	local part = newPart("LoanerPulse", Vector3.new(1, Tune.WAVE_THICKNESS, 1))
	part.Material = Enum.Material.SmoothPlastic
	local function picture(name: string, texture: string, order: number): Decal
		local decal = Instance.new("Decal")
		decal.Name = name
		decal.Texture = texture
		decal.Face = Enum.NormalId.Top
		decal.ZIndex = order
		decal.Parent = part
		return decal
	end
	local made: TSheet = {
		Part = part,
		Front = picture("Front", Pulse.FRONT, 2),
		Tiles = picture("Tiles", Pulse.TILES, 1),
		Heat = -1,
		Out = -1,
	}
	part.Parent = folderOf()
	return made
end

-- A pulse of `hue` (the charge's) out over the floor from `at` to `reach` studs: how far the push goes (VFX.md 113's, one Part and two pictures).
function loanerFx.Wave(at: Vector3, reach: number, seconds: number, hue: Color3?)
	local sheet = table.remove(freeSheets) or newSheet()
	sheet.Part.CFrame = CFrame.new(at + UP * Tune.WAVE_LIFT)
		* CFrame.Angles(0, random:NextInteger(0, 3) * math.pi / 2, 0)
	sheet.Heat, sheet.Out = -1, -1
	table.insert(waves, { Sheet = sheet, Age = 0, Seconds = seconds, Reach = reach, Hue = hue or Power.Hue })
end

local function stepWaves(dt: number)
	for index = #waves, 1, -1 do
		local wave = waves[index]
		wave.Age += dt
		local t = wave.Age / wave.Seconds
		local sheet = wave.Sheet
		if t >= 1 then
			sheet.Part.CFrame = CFrame.new(0, -400, 0)
			table.insert(freeSheets, sheet)
			table.remove(waves, index)
			continue
		end
		local across = 2 * math.max(wave.Reach * (1 - (1 - t) ^ 3), 0.5) / Tune.WAVE_FILL
		sheet.Part.Size = Vector3.new(across, Tune.WAVE_THICKNESS, across)
		local heat = math.round((1 - t) * (1 - t) * Tune.WAVE_STEPS) / Tune.WAVE_STEPS
		if heat ~= sheet.Heat then
			sheet.Heat = heat
			local gain = Tune.WAVE_COOL + (Tune.WAVE_HOT - Tune.WAVE_COOL) * heat
			local hue = wave.Hue
			local color = Color3.new(hue.R * gain, hue.G * gain, hue.B * gain)
			sheet.Front.Color3, sheet.Tiles.Color3 = color, color
		end
		local out = math.round(math.clamp((t - 0.4) / 0.6, 0, 1) ^ 2 * Tune.WAVE_STEPS) / Tune.WAVE_STEPS
		if out ~= sheet.Out then
			sheet.Out = out
			sheet.Front.Transparency = out
			sheet.Tiles.Transparency = math.min(out * 0.8 + 0.1, 1)
		end
	end
end

-- Every set and piece at rest (a run starting over).
function loanerFx.Clear()
	for _, wave in waves do
		wave.Sheet.Part.CFrame = CFrame.new(0, -400, 0)
		table.insert(freeSheets, wave.Sheet)
	end
	table.clear(waves)
end

-- Once a frame while anything of it runs, at `scale` (the match's clock).
function loanerFx.Step(scale: number)
	local now = os.clock()
	local dt = if lastStepAt < 0 then 0 else math.min(now - lastStepAt, 1 / 15) * scale
	lastStepAt = now
	frame += 1
	scaledEmitters.Set(particles, scale)
	thrownPieces.Step(pieces, scale)
	brokenFloor.Step(slabs, scale)
	if dt > 0 and #waves > 0 then stepWaves(dt) end
end

-- Whether what it threw is still about: its pieces are stepped until they are under the floor.
function loanerFx.IsBusy(): boolean
	return #waves > 0 or #pieces.Pieces > 0 or #slabs.Slabs > 0
end

-- A pulse is over sooner than its pictures come in.
task.spawn(function()
	ContentProvider:PreloadAsync({ Pulse.FRONT, Pulse.TILES })
end)

return loanerFx
