-- The Dice Cup as it is seen (VFX.md 58): the held cup's glints and its luck orbiting the mouth, the dice thrown out of
-- it, tumbling, their numbers, their blows' squares on the floor, and the giant die of fused dice. In the house look
-- (VFX.md 30) and in what it is made of (VFX.md 46): the cup's gold, the dice's ivory and ink, luck's green.
-- The particles are templates at ReplicatedStorage.Effects.DiceFx, a place instance, not Rojo (Assets/effects/dice); a
-- template the place lacks is skipped, and everything else (the dice, ribbons, numbers, squares, luck rings, the giant)
-- is made here, so this draws before they are pasted. No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local heldRide = require(script.Parent.heldRide)
local kitLayers = require(script.Parent.kitLayers)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DiceCore = require(ReplicatedStorage.GlobalShared.Core.DiceCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local TData = require(ReplicatedStorage.Types.TData)

local diceFx = {}

-- Called as each die blows (`face` its face, `isGiant` the giant die's crush, `isLucky` a lucky throw's, `isJackpot`
-- a crush of fused sixes or three of a kind), for the view's shake and the sounds (DiceController sets these): this
-- module plays nothing, so its previews run with no bank.
diceFx.OnBlow = nil :: ((at: Vector3, face: number, isGiant: boolean, isLucky: boolean, isJackpot: boolean) -> ())?
-- A die landing (`share` 1) and each face slapping down as it rolls, softer (`share` toward 0) as the roll slows.
diceFx.OnClack = nil :: ((at: Vector3, share: number) -> ())?
-- A rolling die's number turning to `face`.
diceFx.OnTick = nil :: ((at: Vector3, face: number) -> ())?
-- A die stopped on `face`, its number locked: it blows DiceCore.Tune.SETTLE later unless it fuses (`isFused`).
diceFx.OnStop = nil :: ((at: Vector3, face: number, isFused: boolean) -> ())?
-- Fused dice starting to rise over `spot`: they fuse DiceCore.Tune.FUSE later, the giant lands GIANT_DROP after that.
diceFx.OnFuse = nil :: ((spot: Vector3) -> ())?

-- One held die as a throw copies it: its part, its rest frame in the Handle's space (where a new one drops back to),
-- and its piece's name (Die1, Die2), which says how its faces are turned in its mesh.
export type TDieLook = { Part: BasePart, Seat: CFrame, Name: string }

-- The held cup as its dice leave it and new ones drop in: its dice, the held tool's Handle, and the mouth's middle in
-- the Handle's space (-Z out of it).
export type TCupLook = { Dice: { TDieLook }, Handle: BasePart, Mouth: Vector3 }

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "DiceFx"
local UP = Vector3.yAxis
local QUARTER = math.pi / 2
local LUCKY_EVERY = DiceCore.Tune.LUCKY_EVERY
local MEGA_EVERY = DiceCore.Tune.MEGA_EVERY

-- How each die's faces are turned in its mesh (make_dicecup.py's DICE and DIE_FACES, turned as Blockbench turns a
-- cube): the cube's east, up and south in the part's space, and the way out of the cube each face looks.
local CUBES: { [string]: CFrame } = table.freeze({
	Die1 = CFrame.fromMatrix(
		Vector3.zero,
		Vector3.new(0.8325, -0.4806, -0.2756),
		Vector3.new(0.3597, 0.8472, -0.391),
		Vector3.new(0.4214, 0.2263, 0.8782)
	),
	Die2 = CFrame.fromMatrix(
		Vector3.zero,
		Vector3.new(0.9877, 0.1564, 0),
		Vector3.new(-0.147, 0.9281, 0.342),
		Vector3.new(0.0535, -0.3378, 0.9397)
	),
})
-- A die's corners are cut: what is left of each side's length at them.
local SIDE_LEFT = 5 / 6
local FACES = table.freeze({
	Die1 = table.freeze({
		[1] = Vector3.xAxis,
		[6] = -Vector3.xAxis,
		[3] = Vector3.yAxis,
		[4] = -Vector3.yAxis,
		[2] = -Vector3.zAxis,
		[5] = Vector3.zAxis,
	}),
	Die2 = table.freeze({
		[6] = Vector3.xAxis,
		[1] = -Vector3.xAxis,
		[4] = Vector3.yAxis,
		[3] = -Vector3.yAxis,
		[5] = Vector3.zAxis,
		[2] = -Vector3.zAxis,
	}),
})

-- The lights' gold, the gold dice's, the dice's ink and the one's red, luck's green (a pip a throw, a gem a lucky
-- throw: deep greens, brighter once ready, as Neon blooms and a pale one bloomed into a white blob; gold read as the
-- cup's, not luck, 2026-12-03), and each face's number, 1 to 6: the one's red, warming through ivory and pale gold to the six's hot
-- gold; a lucky throw's all gold. A number is paint, never Neon: lit, it bloomed past reading (2026-12-03).
local GOLD_LIGHT = Color3.fromRGB(255, 206, 90)
local GOLD = Color3.fromRGB(255, 172, 20)
local INK = Color3.fromRGB(38, 30, 44)
local RED = Color3.fromRGB(232, 64, 60)
local SHADOW = Color3.fromRGB(34, 26, 22)
local WHITE = Color3.fromRGB(255, 255, 255)
local PIP_GREEN = Color3.fromRGB(28, 150, 62)
local PIP_READY = Color3.fromRGB(30, 200, 70)
local GEM_GREEN = Color3.fromRGB(16, 120, 70)
local GEM_READY = Color3.fromRGB(20, 210, 90)
local NUMBER_COLORS = table.freeze({
	Color3.fromRGB(255, 84, 72),
	Color3.fromRGB(255, 248, 232),
	Color3.fromRGB(255, 236, 160),
	Color3.fromRGB(255, 218, 96),
	Color3.fromRGB(255, 194, 52),
	Color3.fromRGB(255, 166, 28),
})
local LUCKY_NUMBER = Color3.fromRGB(255, 206, 40)
-- Each digit as rows of pixels, four across: three across, the outline closed the 6's hole (2026-12-03).
local DIGITS = table.freeze({
	{ ".##.", "###.", ".##.", ".##.", "####" },
	{ "####", "...#", "####", "#...", "####" },
	{ "####", "...#", ".###", "...#", "####" },
	{ "#..#", "#..#", "####", "...#", "...#" },
	{ "####", "#...", "####", "...#", "####" },
	{ "####", "#...", "####", "#..#", "####" },
})
local COLUMNS = 4
-- A die face's pips on a three by three (row, column), 1 to 6.
local PIPS = table.freeze({
	{ { 2, 2 } },
	{ { 1, 3 }, { 3, 1 } },
	{ { 1, 3 }, { 2, 2 }, { 3, 1 } },
	{ { 1, 1 }, { 1, 3 }, { 3, 1 }, { 3, 3 } },
	{ { 1, 1 }, { 1, 3 }, { 2, 2 }, { 3, 1 }, { 3, 3 } },
	{ { 1, 1 }, { 1, 3 }, { 2, 1 }, { 2, 3 }, { 3, 1 }, { 3, 3 } },
})

-- What a face shows when it stops (Reveal's counts and size): a low face a sad puff, a high one rays and stars.
local REVEALS = table.freeze({
	{ Dud = NumberRange.new(2, 3) },
	{ Dud = NumberRange.new(1, 2), Stars = NumberRange.new(1, 1) },
	{ Stars = NumberRange.new(2, 3), Core = NumberRange.new(1, 1) },
	{ Stars = NumberRange.new(3, 5), Core = NumberRange.new(1, 1) },
	{
		Stars = NumberRange.new(5, 7),
		Core = NumberRange.new(1, 1),
		Rays = NumberRange.new(4, 6),
	},
	{
		Stars = NumberRange.new(8, 11),
		Core = NumberRange.new(1, 1),
		Rays = NumberRange.new(8, 10),
	},
})

local Tune = table.freeze({
	-- Counts each burst throws, by template and layer (a NumberRange each, so no two match).
	SPILL = {
		Core = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Pixels = NumberRange.new(10, 14),
		Puff = NumberRange.new(1, 2),
	},
	LUCKY_SPILL = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Rays = NumberRange.new(8, 10),
		Stars = NumberRange.new(14, 18),
		Clovers = NumberRange.new(3, 4),
		Ring = NumberRange.new(1, 1),
	},
	REFILL = { Core = NumberRange.new(1, 1), Pixels = NumberRange.new(6, 9), Ring = NumberRange.new(1, 1) },
	PIP = { Core = NumberRange.new(1, 1), Stars = NumberRange.new(3, 4) },
	CLACK = { Dust = NumberRange.new(1, 2), Chips = NumberRange.new(3, 5), Ring = NumberRange.new(1, 1) },
	LAND = { Dust = NumberRange.new(2, 3), Chips = NumberRange.new(5, 7), Ring = NumberRange.new(1, 1) },
	LOCK = { Stars = NumberRange.new(4, 6), Pixels = NumberRange.new(6, 9) },
	BLOW = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(8, 11),
		Streaks = NumberRange.new(10, 14),
		Pops = NumberRange.new(4, 6),
		Glints = NumberRange.new(8, 11),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(2, 3),
		DarkRays = NumberRange.new(3, 5),
		Shell = NumberRange.new(9, 12),
		ShellShade = NumberRange.new(4, 5),
		Molten = NumberRange.new(6, 8),
		MoltenShade = NumberRange.new(2, 3),
		Faces = NumberRange.new(5, 7),
		Stars = NumberRange.new(6, 9),
		Chips = NumberRange.new(8, 12),
		Sparks = NumberRange.new(10, 14),
		Smoke = NumberRange.new(2, 3),
	},
	MEGA_SPILL = {
		Core = NumberRange.new(1, 1),
		Rays = NumberRange.new(10, 12),
		Clovers = NumberRange.new(14, 18),
		Stars = NumberRange.new(16, 20),
		Ring = NumberRange.new(1, 1),
	},
	JACKPOT = {
		Pillar = NumberRange.new(8, 10),
		Rays = NumberRange.new(16, 20),
		Coins = NumberRange.new(24, 30),
		Clovers = NumberRange.new(10, 14),
		Stars = NumberRange.new(20, 26),
		Faces = NumberRange.new(12, 16),
	},
	LUCKY_BLOW = {
		Rays = NumberRange.new(6, 8),
		Stars = NumberRange.new(14, 18),
		Clovers = NumberRange.new(3, 5),
		Coins = NumberRange.new(8, 12),
	},
	FLOOR = {
		Glitter = NumberRange.new(10, 14),
		Dust = NumberRange.new(5, 7),
	},
	FUSE = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Pixels = NumberRange.new(16, 22),
		Stars = NumberRange.new(10, 14),
	},
	CRUSH = {
		Core = NumberRange.new(1, 1),
		Bloom = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(12, 16),
		Streaks = NumberRange.new(16, 22),
		Pops = NumberRange.new(6, 8),
		Glints = NumberRange.new(12, 15),
		Slit = NumberRange.new(5, 6),
		DarkSlit = NumberRange.new(3, 4),
		DarkRays = NumberRange.new(5, 7),
		Shell = NumberRange.new(14, 18),
		ShellShade = NumberRange.new(6, 8),
		Molten = NumberRange.new(8, 10),
		MoltenShade = NumberRange.new(3, 4),
		Sparks = NumberRange.new(14, 18),
		Chunks = NumberRange.new(12, 16),
		Faces = NumberRange.new(10, 14),
		Stars = NumberRange.new(14, 18),
		Column = NumberRange.new(3, 4),
	},
	QUAKE = {
		Glitter = NumberRange.new(16, 22),
		Dust = NumberRange.new(8, 10),
		Wave = NumberRange.new(14, 18),
	},
	SHATTER = {
		Core = NumberRange.new(1, 1),
		Chunks = NumberRange.new(12, 16),
		Pixels = NumberRange.new(14, 18),
		Stars = NumberRange.new(8, 12),
	},
	-- The radius the Blow and Floor are drawn for, and the Crush and Quake (make_dice_effects_rbxmx.py's).
	DRAWN_RADIUS = 8,
	GIANT_DRAWN_RADIUS = 14,
	-- A burst less than a die's blow throws fewer: a 1 pops, a 6 booms. Counts scale between these by the face.
	BLOW_COUNT_LEAST = 0.4,
	-- First person draws what leaves its own cup at this share (VFX.md 46).
	CLOSE_SCALE = 0.4,
	-- The held cup's glints and luck: a box this big on the rim.
	GLINT_BOX = Vector3.new(1.5, 0.25, 1.5),
	-- The luck pips: one a throw since the last lucky one, LUCK_SLOTS round the mouth (one fewer than LUCKY_EVERY, so
	-- the circle closes as the lucky throw is ready), PIP_SIZE studs, PIP_ORBIT off the mouth's middle and PIP_LIFT
	-- over it, going round PIP_SPIN radians a second (PIP_SPIN_READY and pulsing once the lucky throw is ready); each
	-- pops in over PIP_POP, and the lucky throw pulls them into the mouth over PIP_ZIP.
	PIP_SIZE = 0.2,
	PIP_ORBIT = 1.15,
	PIP_LIFT = 0.3,
	PIP_SPIN = 1.4,
	PIP_SPIN_READY = 4.2,
	PIP_PULSE = 0.3,
	PIP_POP = 0.28,
	PIP_ZIP = 0.2,
	-- The mega luck: a green gem a lucky throw since the mega one, on an outer ring GEM_ORBIT out and GEM_LIFT over,
	-- turning the other way at GEM_SPIN (GEM_SPIN_READY once the mega throw is ready), GEM_SIZE studs.
	GEM_SIZE = 0.3,
	GEM_ORBIT = 1.65,
	GEM_LIFT = 0.12,
	GEM_SPIN = -0.7,
	GEM_SPIN_READY = -3,
	-- The luck's stars off the cup (the Luck rider's rate a second), once the lucky throw is ready.
	LUCK_STARS = 14,
	MEGA_STARS = 40,
	-- A die grows from its size in the cup to DiceCore's DIE_SIZE over its first GROW_DISTANCE studs out (first person
	-- GROW_DISTANCE_CLOSE: grown by time, it filled the view leaving the cup), a little past and back (a back-out ease,
	-- OVERSHOOT 1.7 is 10% past).
	GROW_DISTANCE = 3,
	GROW_DISTANCE_CLOSE = 9,
	OVERSHOOT = 1.7,
	-- In the air: turned from the cup's frame onto its spin over BLEND_SECONDS, spinning SPIN_MIN to SPIN_MAX radians a
	-- second about a slant axis; its arc this high a stud of its flat way (and at least ARC_LEAST, at most ARC_MOST).
	BLEND_SECONDS = 0.08,
	SPIN_MIN = 13,
	SPIN_MAX = 19,
	ARC_SHARE = 0.07,
	ARC_LEAST = 1.0,
	ARC_MOST = 3.2,
	-- A roll this short is no tumble: it slides to its face.
	TUMBLE_LEAST = 0.4,
	-- Stopped: it rocks back on its edge this far (radians) and settles; swells to SWELL past its size and trembles
	-- this far (studs) toward its blow; its light comes up.
	ROCK = 0.16,
	ROCK_RATE = 22,
	ROCK_SETTLE = 9,
	-- A higher face is a bigger, angrier die: at its stop it pops POP past its size (by its power: 0 a 1, 1 a 6) and
	-- swells SWELL_LEAST to SWELL_MOST over SETTLE, trembling up to TREMBLE; while it rolls it grows ROLL_GROW a face
	-- over a 1 with the face that is up.
	POP = 0.3,
	SWELL_LEAST = 0.05,
	SWELL_MOST = 0.6,
	TREMBLE = 0.12,
	ROLL_GROW = 0.06,
	ROLL_GROW_RATE = 12,
	DIE_LIGHT = 0.13,
	DIE_LIGHT_RANGE = 14,
	CHARGE_LIGHT = 0.22,
	-- The gold ribbon behind a die: this wide (studs) in the air and as it rolls, its tail this long-lived (seconds); a
	-- lucky die's wider and longer, white-hot at its head. From TRAIL_CLEAR studs out (first person further): born at
	-- the mouth, anything laid along the way hung beside the cup after the dice had gone.
	RIBBON_WIDTH = 0.75,
	RIBBON_ROLL_WIDTH = 0.45,
	RIBBON_LIFE = 0.2,
	LUCKY_RIBBON_WIDTH = 1.25,
	LUCKY_RIBBON_LIFE = 0.32,
	TRAIL_AFTER = 0.6,
	TRAIL_CLEAR = 2,
	TRAIL_CLEAR_CLOSE = 6,
	-- The number over a die: pixels PIXEL + PIXEL_PER_FACE * face studs (a lucky throw's LUCKY_PIXEL more),
	-- NUMBER_LIFT over the floor (over the heads of the crowd it stops in, which hid it lower). Each pixel is the
	-- face's colour, a shade of it under and right of it (SHADE_SHARE of it, SHADE_DROP pixels off) and an ink
	-- outline round both, OUTLINE pixels wide: dark round light reads on sky, grass and a crowd alike, and a dark
	-- plate behind it looked cheap (2026-12-03).
	PIXEL = 0.26,
	PIXEL_PER_FACE = 0.055,
	LUCKY_PIXEL = 0.06,
	NUMBER_LIFT = 6.2,
	MIDDLE_NUMBER_LIFT = 2.6,
	SHADE_DROP = Vector2.new(0.18, 0.26),
	SHADE_SHARE = 0.55,
	OUTLINE = 0.28,
	-- While its die rolls the number shows the face that is up at ROLL_SCALE of its size, each new face a TICK
	-- punch; at the stop it locks: LOCK_PUNCH past its size, rocking LOCK_TILT radians, both settling at LOCK_SETTLE a
	-- second (LOCK_RATE radians a second), and a white SHINE sweeps across it over SHINE_SECONDS (a lucky number's
	-- again every SHINE_EVERY). After the blow it rises NUMBER_RISE studs and shrinks away over NUMBER_OUT.
	NUMBER_POP = 0.14,
	ROLL_SCALE = 0.72,
	TICK = 0.28,
	TICK_SETTLE = 16,
	LOCK_PUNCH = 0.55,
	LOCK_TILT = 0.3,
	LOCK_SETTLE = 7,
	LOCK_RATE = 26,
	SHINE = 0.85,
	SHINE_SECONDS = 0.38,
	SHINE_EVERY = 0.55,
	NUMBER_RISE = 2.4,
	NUMBER_OUT = 0.45,
	-- The blow's square on the floor (its hitbox, drawn; dealt DiceCore GRACE past it), square to its die as the die is
	-- square to its way, its corners cut RING_CUT of the way in as a die's are rounded: eased out from RING_FROM of its
	-- reach to all of it over RING_OUT while it fades in over RING_IN, then faded away by RING_LIFE. Round, under a
	-- square die, it read as another weapon's; a white core in a solid line in a faint glow, popped on whole, read
	-- sharp (2026-12-03): it is one gold in soft layers (RING_LAYERS), eased in and out.
	RING_CUT = 0.2,
	RING_FROM = 0.6,
	RING_OUT = 0.2,
	RING_IN = 0.07,
	RING_LIFE = 0.6,
	RING_STEPS = 40,
	RING_LIFT = 0.12,
	-- Doubles: both rise to FUSE_HEIGHT over the giant's spot, spinning, meeting as the fuse ends; the giant is
	-- GIANT_SIZE a side, grows over GIANT_GROW as it starts its drop, lands with a hop of GIANT_HOP, sits GIANT_SIT and
	-- shrinks away over GIANT_OUT as it breaks up; its shadow grows under it from the fuse to the crush, this dark at
	-- its darkest.
	FUSE_HEIGHT = 7,
	FUSE_SPIN = 22,
	GIANT_SIZE = 4.6,
	-- Fused sixes are the jackpot (and three of a kind bigger still): the giant this much bigger, two more squares
	-- echoing out past its crush (visual: ECHO_REACH times its reach, ECHO_DELAY apart), the screen washed gold
	-- (JACKPOT_WASH, over JACKPOT_WASH_SECONDS, within JACKPOT_WASH_REACH of the camera).
	JACKPOT_SIZE = 1.5,
	TRIPLE_SIZE = 1.25,
	ECHO_REACH = 0.35,
	ECHO_DELAY = 0.09,
	JACKPOT_WASH = 0.22,
	JACKPOT_WASH_SECONDS = 0.5,
	JACKPOT_WASH_REACH = 90,
	GIANT_GROW = 0.1,
	GIANT_HOP = 0.35,
	GIANT_HOP_SECONDS = 0.22,
	GIANT_SIT = 0.5,
	GIANT_OUT = 0.16,
	GIANT_PIXEL = 0.55,
	SHADOW_SEE_THROUGH = 0.35,
	-- Their lights: a blow's this bright, this far a stud of radius, fading over BLOW_LIGHT_SECONDS.
	BLOW_LIGHT = 0.4,
	BLOW_LIGHT_RANGE = 5,
	BLOW_LIGHT_SECONDS = 0.5,
})

-- A pixel number: a BillboardGui on an Attachment in Terrain, a 4 by 5 grid of cells (row by row), each the face's
-- pixel, its shade and its outline, shown where the digit has one; the digit shown, its colours, the pixel size it is
-- drawn at, the size and roll last written, and when its shine last began.
type TCell = { Face: Frame, Shade: Frame, Outline: Frame, IsLit: boolean, Sweep: number, Color: Color3? }
type TNumber = {
	Anchor: Attachment,
	Gui: BillboardGui,
	Root: Frame,
	Cells: { TCell },
	Digit: number,
	Color: Color3,
	Pixel: number,
	Scale: number,
	Tilt: number,
	IsShown: boolean,
	ShineAt: number,
	IsLucky: boolean,
}

-- A die drawn of parts (a lucky die, the giant): its body and pips (each one's frame off its middle, its size at 1),
-- and the way out of it each face looks.
type TPipDie = {
	Parts: { BasePart },
	Offsets: { CFrame },
	Sizes: { Vector3 },
	Normals: { [number]: Vector3 },
	IsShown: boolean,
	-- The size its parts were last written at.
	Scale: number,
}

-- A gold ribbon behind a die: its two ends (Attachments in Terrain) and the Trail between them.
type TRibbon = { Top: Attachment, Bottom: Attachment, Trail: Trail, IsOn: boolean, Life: number }

-- A blow's square on the floor: each layer's sides (a Beam on two Attachments of its own, so each can run past its
-- corner), each layer's width and see-through, where, how far, which way and how old.
type TSegment = { From: Attachment, To: Attachment, Beam: Beam }
type TRing = {
	IsShown: boolean,
	Shown: number,
	Layers: { [string]: { TSegment } },
	Widths: { [string]: number },
	Clear: { [string]: number },
	At: Vector3,
	Reach: number,
	Way: Vector3,
	Age: number,
}

-- A die out of the cup: its body (a copy of the held one, its SpecialMesh and that mesh's scale in a preview's
-- stand-in, its size at 1, its turn from cube to part; or a lucky die of parts), the way each face looks, its path
-- (DiceCore's), where and how turned it left the cup and how big, its spin in the air, how it lands, its roll's axis
-- and quarter turns, the quarters slapped down so far, its half size, its arc, its ribbon, trail, light, charge and
-- number, the face up last drawn and when it came up, whether it has landed, stopped and blown, and its frame last drawn.
type TFlyingDie = {
	Copy: BasePart?,
	Mesh: SpecialMesh?,
	MeshScale: Vector3,
	Size: Vector3,
	Unturn: CFrame,
	PipDie: TPipDie?,
	Host: BasePart,
	Normals: { [number]: Vector3 },
	Die: DiceCore.TDie,
	IsLucky: boolean,
	-- The cup as its thrower has it: its blow's reach.
	Gun: TData.TGun?,
	IsFused: boolean,
	Grow: number,
	NumberLift: number,
	Start: CFrame,
	StartScale: number,
	-- The scale its copy's size was last written at.
	Drawn: number,
	AirAxis: Vector3,
	AirSpin: number,
	Landing: CFrame,
	Axis: Vector3,
	Quarters: number,
	Slapped: number,
	Half: number,
	Arc: number,
	Ribbon: TRibbon?,
	Trail: Attachment?,
	IsTrailing: boolean,
	TrailClear: number,
	GrowDistance: number,
	Light: PointLight,
	Charge: Attachment?,
	Number: TNumber?,
	Up: number,
	UpAt: number,
	NumberAt: number,
	IsLanded: boolean,
	IsStopped: boolean,
	IsBlown: boolean,
	Last: CFrame,
}

-- The giant die of doubles: its body, its number, its shadow and light.
type TGiant = {
	Body: TPipDie,
	Size: number,
	Number: TNumber,
	Shadow: BasePart,
	Light: PointLight,
	Spin: number,
	IsLanded: boolean,
	IsGone: boolean,
}

-- A throw out: its dice, its path, how long since the shot, whether it is the thrower's own first person, the giant's
-- spot and moments (doubles only).
type TThrowFx = {
	Dice: { TFlyingDie },
	Throw: DiceCore.TThrow,
	Age: number,
	IsClose: boolean,
	Giant: TGiant?,
	FuseFrom: number,
	IsFused: boolean,
}

-- A ring of luck round a cup: its parts (a slot each) and the Welds they ride the cup on, how many are out, when each popped in, its turn round the mouth,
-- when a payout pulled them in and how many were out then, whether each part is in the place, and whether it was last
-- drawn ready (its colour).
type TLuckRing = {
	Parts: { BasePart },
	Welds: { Weld },
	Count: number,
	PoppedAt: { number },
	Spin: number,
	ZipAt: number?,
	ZipFrom: number,
	IsPlaced: { boolean },
	IsReady: boolean,
	-- Each part's size as last written.
	Sizes: { number },
}

-- How a ring is drawn: its parts' size, how far out and up off the mouth, its turn a second (and once ready), its
-- colours, how fast it pulses once ready, and whether its parts are diamonds (cubes on a corner).
type TRingLook = {
	Size: number,
	Orbit: number,
	Lift: number,
	Spin: number,
	SpinReady: number,
	Color: Color3,
	ReadyColor: Color3,
	Pulse: number,
	IsDiamond: boolean,
}

-- A holder's cup: its glints' box, whether they are on, its luck (the pips, a throw toward the lucky one; the gems,
-- a lucky throw toward the mega one; the stars' rider), the module clock it was last drawn at, and the new dice
-- dropping in (made on their first drop, out of the place while not dropping).
type TRefillPart = { Copy: BasePart, Weld: Weld, Look: TDieLook, Size: Vector3, Mesh: SpecialMesh?, MeshScale: Vector3 }
type THeld = {
	Box: BasePart,
	BoxWeld: Weld,
	Emitters: { ParticleEmitter },
	IsOn: boolean?,
	Pips: TLuckRing,
	Gems: TLuckRing,
	Stars: { ParticleEmitter },
	StarsRate: number,
	SeenAt: number,
	Refill: { TRefillPart }?,
	IsRefilling: boolean,
}

-- A light fading where something blew: its part and how old.
type TFlash = { Part: BasePart, Light: PointLight, Age: number, Brightness: number }

-- A number shrinking away after its blow: how old.
type TFading = { Number: TNumber, At: Vector3, Age: number }

-- Every layer is thrown further for a bigger blow (none lies flat to be grown).
local kit = kitLayers.New({})
local helds: { [any]: THeld } = {}
local throws: { TThrowFx } = {}
local flashes: { TFlash } = {}
local fadings: { TFading } = {}
local rings: { TRing } = {}
-- The screen's gold wash after a jackpot, and how long since it was lit.
local wash: ColorCorrectionEffect? = nil
local washAge = math.huge
local spareRings: { TRing } = {}
local random = Random.new()
-- The place's clock as diceFx.Step counts it, for the numbers' shine and the rings.
local clock = 0

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

-- Throws template `name`'s layers at `counts`, each times `share` (at least one where it was one).
local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3?,
	size: number?,
	share: number?
)
	local layers = place(name, at, up, size)
	if not layers then return end
	local scale = share or 1
	for layer, range in counts do
		local count = roll(range)
		emit(layers, layer, if count <= 1 then count else math.max(1, math.round(count * scale)))
	end
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function newLight(parent: BasePart, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = GOLD_LIGHT
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
	return light
end

-- A copy of each emitter of template `name` in `parent`, off until switched on; nil while the place lacks it.
local function emittersInto(name: string, parent: Instance): { ParticleEmitter }?
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	if not template then return nil end
	local made = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local emitter = child:Clone()
		emitter.Enabled = false
		emitter.Parent = parent
		made[#made + 1] = emitter
	end
	return made
end

local function setEnabled(emitters: { ParticleEmitter }, isOn: boolean)
	for _, emitter in emitters do
		emitter.Enabled = isOn
	end
end

-- A template Attachment (a Trail, a Charge) riding `host`, its emitters on unless `isOff`.
local function rider(name: string, host: BasePart, isOff: boolean?): Attachment?
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	if not template or not template:IsA("Attachment") then return nil end
	local made = template:Clone()
	made.CFrame = CFrame.identity
	made.Parent = host
	for _, child in made:GetChildren() do
		if child:IsA("ParticleEmitter") then child.Enabled = not isOff end
	end
	return made
end

-- A rider left where it is, off, until its last pixels are out: destroyed with its host, every particle in the air
-- would go in one frame.
local function letGo(attachment: Attachment?)
	if not attachment then return end
	local world = attachment.WorldCFrame
	attachment.Parent = Workspace.Terrain
	attachment.CFrame = world
	for _, child in attachment:GetChildren() do
		if child:IsA("ParticleEmitter") then child.Enabled = false end
	end
	task.delay(Tune.TRAIL_AFTER, attachment.Destroy, attachment)
end

-- A copy of a held part's look alone, anchored and out of the place: joints and anything else hung on it stay behind.
local function lookCopy(part: BasePart): BasePart
	local copy = part:Clone()
	for _, child in copy:GetChildren() do
		if not child:IsA("SurfaceAppearance") and not child:IsA("DataModelMesh") then child:Destroy() end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = false
	copy.Transparency = 0
	copy.LocalTransparencyModifier = 0
	return copy
end

-- A copy drawn `scale` times its held size: its part (a MeshPart's mesh grows with it) and, on a preview's stand-in,
-- its FileMesh, which its part's Size does not move.
local function setScale(copy: BasePart, size: Vector3, mesh: SpecialMesh?, meshScale: Vector3, scale: number)
	copy.Size = size * scale
	if mesh then mesh.Scale = meshScale * scale end
end

-- A back-out ease to 1: past it by OVERSHOOT's share at three fifths, then settling.
local function backOut(x: number): number
	local y = math.clamp(x, 0, 1) - 1
	local overshoot = Tune.OVERSHOOT
	return 1 + (overshoot + 1) * y * y * y + overshoot * y * y
end

-- The face of `normals` (each face's way out of the die) looking most up in `frame`.
local function upFace(normals: { [number]: Vector3 }, frame: CFrame): number
	local best, bestY = 1, -math.huge
	for value, normal in normals do
		local y = frame:VectorToWorldSpace(normal).Y
		if y > bestY then
			best, bestY = value, y
		end
	end
	return best
end

-- ================================================================ Numbers

-- The number's canvas, in pixels: the digit's 4 by 5, its shade's drop and the outline round both.
local CANVAS = Vector2.new(COLUMNS + Tune.SHADE_DROP.X + 2 * Tune.OUTLINE, 5 + Tune.SHADE_DROP.Y + 2 * Tune.OUTLINE)
-- A pixel overlaps its neighbours by this much: frame edges round to whole screen pixels one by one, and abutting
-- ones left hairline seams through the digit (2026-12-03).
local SEAM = 0.06

-- A frame of the number's canvas: `at` and `size` in pixels.
local function newCellFrame(name: string, at: Vector2, size: Vector2, zIndex: number, parent: Frame): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromScale(at.X / CANVAS.X, at.Y / CANVAS.Y)
	frame.Size = UDim2.fromScale(size.X / CANVAS.X, size.Y / CANVAS.Y)
	frame.ZIndex = zIndex
	frame.Visible = false
	frame.Parent = parent
	return frame
end

-- Numbers done with, for the next dice: each is 60 frames to build.
local spareNumbers: { TNumber } = {}

-- A number of `pixel` studs a pixel, every cell made and none shown; set its digit with setDigit. A BillboardGui
-- of pixel frames, unlit: drawn as lit parts, the shaded side of every pixel went olive and grey (2026-12-03).
local function newNumber(pixel: number, isLucky: boolean): TNumber
	local spare = table.remove(spareNumbers)
	if spare then
		spare.Pixel, spare.IsLucky = pixel, isLucky
		return spare
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "DiceNumber"
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Enabled = false
	gui.Adornee = anchor
	gui.Parent = anchor
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui

	local drop, outline = Tune.SHADE_DROP, Tune.OUTLINE
	local cells = table.create(5 * COLUMNS)
	for row = 1, 5 do
		for column = 1, COLUMNS do
			local corner = Vector2.new(column - 1, row - 1)
			local outlineFrame =
				newCellFrame("Outline", corner, Vector2.new(1, 1) + drop + Vector2.one * 2 * outline, 1, root)
			outlineFrame.BackgroundColor3 = INK
			cells[#cells + 1] = {
				Face = newCellFrame("Pixel", corner + Vector2.one * outline, Vector2.one * (1 + SEAM), 3, root),
				Shade = newCellFrame("Shade", corner + Vector2.one * outline + drop, Vector2.one * (1 + SEAM), 2, root),
				Outline = outlineFrame,
				IsLit = false,
				-- Where the shine's band crosses it (0 the first, 1 the last): along the diagonal, top left first.
				Sweep = ((column - 1) + (row - 1) * 0.6) / (COLUMNS - 1 + 2.4),
			}
		end
	end
	anchor.Parent = Workspace.Terrain
	return {
		Anchor = anchor,
		Gui = gui,
		Root = root,
		Cells = cells,
		Digit = 0,
		Color = WHITE,
		Pixel = pixel,
		Scale = 0,
		Tilt = 0,
		IsShown = false,
		ShineAt = -math.huge,
		IsLucky = isLucky,
	}
end

-- Number `number` showing `face`, in its colours.
local function setDigit(number: TNumber, face: number)
	if number.Digit == face then return end
	number.Digit = face
	local color = if number.IsLucky then LUCKY_NUMBER else NUMBER_COLORS[face]
	number.Color = color
	local shade = color:Lerp(INK, 1 - Tune.SHADE_SHARE)
	local rows = DIGITS[face]
	for index, cell in number.Cells do
		local row, column = (index - 1) // COLUMNS + 1, (index - 1) % COLUMNS + 1
		local isLit = string.sub(rows[row], column, column) == "#"
		cell.IsLit = isLit
		cell.Face.BackgroundColor3 = color
		cell.Shade.BackgroundColor3 = shade
		cell.Face.Visible = isLit
		cell.Shade.Visible = isLit
		cell.Outline.Visible = isLit
	end
end

-- Number `number` drawn at `at`, facing the camera, `scale` times its size and rolled `tilt` radians (hidden under a
-- hair), its shine `shine` of the way across (nil: none). Only what changed is written: each write lays the number
-- out again.
local function placeNumber(number: TNumber, at: Vector3, scale: number, tilt: number, shine: number?)
	local isShown = scale > 0.02 and number.Digit ~= 0
	if isShown ~= number.IsShown then
		number.IsShown = isShown
		number.Gui.Enabled = isShown
	end
	if not isShown then return end
	number.Anchor.CFrame = CFrame.new(at)
	if math.abs(scale - number.Scale) > 1e-3 then
		number.Scale = scale
		local studs = CANVAS * number.Pixel * scale
		number.Gui.Size = UDim2.fromScale(studs.X, studs.Y)
	end
	local degrees = math.round(math.deg(tilt) * 4) / 4
	if degrees ~= number.Tilt then
		number.Tilt = degrees
		number.Root.Rotation = degrees
	end
	local base = number.Color
	for _, cell in number.Cells do
		if not cell.IsLit then continue end
		local glow = if shine then math.max(0, 1 - math.abs(cell.Sweep - shine) / 0.22) else 0
		local color = if glow > 0 then base:Lerp(WHITE, glow * Tune.SHINE) else base
		if cell.Color ~= color then
			cell.Color = color
			cell.Face.BackgroundColor3 = color
		end
	end
end

local function dropNumber(number: TNumber)
	number.Gui.Enabled = false
	number.IsShown = false
	-- Its next digit, size and shine are written whatever they are.
	number.Digit, number.Scale, number.ShineAt = 0, 0, -math.huge
	spareNumbers[#spareNumbers + 1] = number
end

-- Where a number's shine is now: the band's way across from before 0 to past 1, nil when none is crossing.
local function shineOf(number: TNumber): number?
	local since = clock - number.ShineAt
	if number.IsLucky and since > Tune.SHINE_EVERY then
		number.ShineAt = clock
		since = 0
	end
	if since < 0 or since > Tune.SHINE_SECONDS then return nil end
	return -0.3 + 1.6 * since / Tune.SHINE_SECONDS
end

-- ================================================================ Dice of parts

-- What grows and shrinks (a die, its pips, the luck round the cup) has its Size written as it moves this much, not each
-- frame.
local SIZE_STEP = 0.01

-- A die of parts `size` a side, `face` on top, the others round it (opposite faces adding up to seven): a gold foil
-- body, ink pips, the one's red. Out of the place until placed.
local function newPipDie(face: number, size: number): TPipDie
	local parts, offsets, sizes = {}, {}, {}
	local body = newPart("GoldDie")
	-- Foil in a deep gold: plain gold plastic read as beige under the sky.
	body.Material = Enum.Material.Foil
	body.Color = GOLD
	body.Reflectance = 0.12
	body.Size = Vector3.one * size
	parts[1], offsets[1], sizes[1] = body, CFrame.identity, body.Size

	local others = {}
	for value = 1, 6 do
		if value ~= face and value ~= 7 - face then others[#others + 1] = value end
	end
	local front, right = others[1], others[2]
	if right == 7 - front then right = others[3] end
	local sides = {
		{ face, CFrame.new(0, size / 2, 0) },
		{ 7 - face, CFrame.new(0, -size / 2, 0) * CFrame.Angles(math.pi, 0, 0) },
		{ front, CFrame.new(0, 0, -size / 2) * CFrame.Angles(-QUARTER, 0, 0) },
		{ 7 - front, CFrame.new(0, 0, size / 2) * CFrame.Angles(QUARTER, 0, 0) },
		{ right, CFrame.new(size / 2, 0, 0) * CFrame.Angles(0, 0, -QUARTER) },
		{ 7 - right, CFrame.new(-size / 2, 0, 0) * CFrame.Angles(0, 0, QUARTER) },
	}
	local normals = {}
	local pip = size * 0.17
	local spacing = size * 0.28
	for _, side in sides do
		local value, onFace = side[1], side[2]
		normals[value] = onFace.UpVector
		for _, spot in PIPS[value] do
			local part = newPart("Pip")
			part.Material = Enum.Material.SmoothPlastic
			local isOne = value == 1
			part.Color = if isOne then RED else INK
			local across = if isOne then pip * 1.7 else pip
			part.Size = Vector3.new(across, 0.06, across)
			parts[#parts + 1] = part
			sizes[#sizes + 1] = part.Size
			offsets[#offsets + 1] = onFace * CFrame.new((spot[2] - 2) * spacing, 0.02, (spot[1] - 2) * spacing)
		end
	end
	return { Parts = parts, Offsets = offsets, Sizes = sizes, Normals = normals, IsShown = false, Scale = 0 }
end

local function placePipDie(die: TPipDie, frame: CFrame, scale: number)
	local isResized = math.abs(scale - die.Scale) >= SIZE_STEP
	if isResized then
		die.Scale = scale
	else
		scale = die.Scale
	end
	for index, part in die.Parts do
		local offset = die.Offsets[index]
		if isResized then
			local size = die.Sizes[index]
			-- A pip keeps its thickness, so it never sinks into the body.
			part.Size = if index == 1 then size * scale else Vector3.new(size.X * scale, size.Y, size.Z * scale)
		end
		part.CFrame = frame * (offset - offset.Position + offset.Position * scale)
		if not die.IsShown then part.Parent = Workspace end
	end
	die.IsShown = true
end

local function dropPipDie(die: TPipDie)
	for _, part in die.Parts do
		part:Destroy()
	end
end

-- ================================================================ Ribbons

-- A gold ribbon (a lucky die's wider and white-hot at its head), off until it first moves.
local function newRibbon(isLucky: boolean): TRibbon
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Parent = Workspace.Terrain
	bottom.Parent = Workspace.Terrain
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.LightEmission = 0.7
	trail.LightInfluence = 0
	trail.Brightness = if isLucky then 1.6 else 1.2
	local life = if isLucky then Tune.LUCKY_RIBBON_LIFE else Tune.RIBBON_LIFE
	trail.Lifetime = life
	trail.MinLength = 0.05
	trail.Color = if isLucky
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 236, 150)),
			ColorSequenceKeypoint.new(1, GOLD),
		})
		else ColorSequence.new(Color3.fromRGB(255, 226, 130), GOLD)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isLucky then 0.05 else 0.25),
		NumberSequenceKeypoint.new(0.6, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new(1, 0.15)
	trail.Enabled = false
	trail.Parent = Workspace.Terrain
	return { Top = top, Bottom = bottom, Trail = trail, IsOn = false, Life = life }
end

-- Ribbon `ribbon`'s head at `at`, `width` studs across (the Trail turns it to the camera).
local function moveRibbon(ribbon: TRibbon, at: Vector3, width: number)
	ribbon.Top.CFrame = CFrame.new(at + UP * (width / 2))
	ribbon.Bottom.CFrame = CFrame.new(at - UP * (width / 2))
	if ribbon.IsOn then return end
	ribbon.IsOn = true
	ribbon.Trail.Enabled = true
end

-- A ribbon stops growing; its tail runs out, then it goes.
local function endRibbon(ribbon: TRibbon?)
	if not ribbon then return end
	ribbon.Trail.Enabled = false
	task.delay(ribbon.Life + 0.05, function()
		ribbon.Trail:Destroy()
		ribbon.Top:Destroy()
		ribbon.Bottom:Destroy()
	end)
end

-- ================================================================ Rings

-- A soft line of one warm gold: wide faint layers under narrow brighter ones, all light (added to what is under them),
-- so it glows out into the floor with no edge; faint enough that together they stay gold (brighter, the four added up
-- to white under the bloom).
local RING_LAYERS = table.freeze({
	-- name, width, see-through, light, z offset, colour
	{ "Halo", 2.2, 0.93, 1, 0.05, Color3.fromRGB(255, 160, 40) },
	{ "Glow", 1.2, 0.86, 1, 0.1, Color3.fromRGB(255, 170, 48) },
	{ "Line", 0.55, 0.74, 1, 0.15, Color3.fromRGB(255, 180, 58) },
	{ "Core", 0.24, 0.6, 1, 0.2, Color3.fromRGB(255, 192, 72) },
})
-- The outline's corners, round from the front right (x across the way, z along it, at a reach of 1, corners cut by
-- RING_CUT): four sides and four cut corners.
local OUTLINE = table.freeze((function()
	local cut = 1 - Tune.RING_CUT
	return {
		Vector2.new(cut, 1),
		Vector2.new(1, cut),
		Vector2.new(1, -cut),
		Vector2.new(cut, -1),
		Vector2.new(-cut, -1),
		Vector2.new(-1, -cut),
		Vector2.new(-1, cut),
		Vector2.new(-cut, 1),
	}
end)())
-- A side runs on past its corners by its width times this (tan 22.5 degrees), so the cut corner's joins close.
local MITRE = math.tan(math.pi / 8)

-- A solid ribbon lying on the floor, on two Attachments of its own: a sprite along it drew dots (VFX.md 57).
local function newSegment(width: number, seeThrough: number, light: number, zoffset: number, color: Color3): TSegment
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent = Workspace.Terrain
	to.Parent = Workspace.Terrain
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Segments = 1
	beam.FaceCamera = false
	beam.Width0 = width
	beam.Width1 = width
	beam.LightEmission = light
	beam.LightInfluence = 0
	beam.ZOffset = zoffset
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(seeThrough)
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return { From = from, To = to, Beam = beam }
end

local function newRing(): TRing
	local layers, widths, clear = {}, {}, {}
	for _, spec in RING_LAYERS do
		local name, width, seeThrough, light, zoffset, color = spec[1], spec[2], spec[3], spec[4], spec[5], spec[6]
		local sides = table.create(#OUTLINE)
		for index = 1, #OUTLINE do
			sides[index] = newSegment(width, seeThrough, light, zoffset, color)
		end
		layers[name], widths[name], clear[name] = sides, width, seeThrough
	end
	return {
		IsShown = false,
		Shown = -1,
		Layers = layers,
		Widths = widths,
		Clear = clear,
		At = Vector3.zero,
		Reach = 0,
		Way = -Vector3.zAxis,
		Age = 0,
	}
end

local function showRing(ring: TRing, isOn: boolean)
	for _, sides in ring.Layers do
		for _, side in sides do
			side.Beam.Enabled = isOn
		end
	end
end

-- A blow's square drawn round `at` (on the floor), `reach` from its middle to its sides, square to `way` as its die,
-- `delay` seconds from now.
local function startRing(at: Vector3, reach: number, way: Vector3, delay: number?)
	local ring = table.remove(spareRings) or newRing()
	ring.At, ring.Reach, ring.Way, ring.Age, ring.Shown = at, reach, way, -(delay or 0), -1
	rings[#rings + 1] = ring
end

-- Segment `segment` from `from` to `to` (world), `extend` studs past each end, lying flat.
local function laySegment(segment: TSegment, from: Vector3, to: Vector3, extend: number)
	local along = to - from
	local length = along.Magnitude
	if length < 1e-4 then return end
	local direction = along / length
	-- In Workspace.Terrain an Attachment's CFrame is world space; its Y across the floor lays the ribbon flat.
	local across = Vector3.new(-direction.Z, 0, direction.X)
	segment.From.CFrame = CFrame.fromMatrix(from - direction * extend, direction, across)
	segment.To.CFrame = CFrame.fromMatrix(to + direction * extend, direction, across)
end

local function stepRing(ring: TRing, dt: number): boolean
	ring.Age += dt
	local age = ring.Age
	if age < 0 then return true end
	if age >= Tune.RING_LIFE then
		showRing(ring, false)
		ring.IsShown = false
		spareRings[#spareRings + 1] = ring
		return false
	end

	-- Running out: its sides laid each frame until it reaches its square, then left where they are.
	if age <= Tune.RING_OUT + dt then
		local out = math.min(age / Tune.RING_OUT, 1)
		local reach = ring.Reach * (Tune.RING_FROM + (1 - Tune.RING_FROM) * (1 - (1 - out) ^ 3))
		local way = ring.Way
		local right = Vector3.new(-way.Z, 0, way.X)
		local middle = ring.At + UP * Tune.RING_LIFT
		local count = #OUTLINE
		for name, sides in ring.Layers do
			local extend = ring.Widths[name] / 2 * MITRE
			for index, side in sides do
				local a, b = OUTLINE[index], OUTLINE[index % count + 1]
				local from = middle + (right * a.X + way * a.Y) * reach
				local to = middle + (right * b.X + way * b.Y) * reach
				laySegment(side, from, to, extend)
			end
		end
	end
	if not ring.IsShown then
		ring.IsShown = true
		showRing(ring, true)
	end

	-- How shown it is: in over RING_IN, held, then out on a smooth curve; its 32 Beams written only as
	-- it changes by one of RING_STEPS (a hundredth of a layer's light: under what is seen).
	local fadeIn = math.min(age / Tune.RING_IN, 1)
	local fadeOut = math.clamp((age - Tune.RING_OUT) / (Tune.RING_LIFE - Tune.RING_OUT), 0, 1)
	local shown = math.round(fadeIn * (1 - fadeOut * fadeOut * (3 - 2 * fadeOut)) * Tune.RING_STEPS) / Tune.RING_STEPS
	if shown == ring.Shown then return true end
	ring.Shown = shown
	for name, sides in ring.Layers do
		local clear = ring.Clear[name]
		local sequence = NumberSequence.new(1 - (1 - clear) * shown)
		for _, side in sides do
			side.Beam.Transparency = sequence
		end
	end
	return true
end

-- ================================================================ Held

local PIP_RING: TRingLook = table.freeze({
	Size = Tune.PIP_SIZE,
	Orbit = Tune.PIP_ORBIT,
	Lift = Tune.PIP_LIFT,
	Spin = Tune.PIP_SPIN,
	SpinReady = Tune.PIP_SPIN_READY,
	Color = PIP_GREEN,
	ReadyColor = PIP_READY,
	Pulse = 14,
	IsDiamond = false,
})
local GEM_RING: TRingLook = table.freeze({
	Size = Tune.GEM_SIZE,
	Orbit = Tune.GEM_ORBIT,
	Lift = Tune.GEM_LIFT,
	Spin = Tune.GEM_SPIN,
	SpinReady = Tune.GEM_SPIN_READY,
	Color = GEM_GREEN,
	ReadyColor = GEM_READY,
	Pulse = 18,
	IsDiamond = true,
})

local function newLuckRing(slots: number, look: TRingLook): TLuckRing
	local parts = table.create(slots)
	local welds = table.create(slots)
	for index = 1, slots do
		local part = newPart("Luck")
		part.Material = Enum.Material.Neon
		part.Color = look.Color
		parts[index] = part
		welds[index] = heldRide.Weld(part)
	end
	return {
		Parts = parts,
		Welds = welds,
		Count = 0,
		PoppedAt = table.create(slots, -math.huge),
		Spin = 0,
		ZipAt = nil,
		ZipFrom = 0,
		IsPlaced = table.create(slots, false),
		IsReady = false,
		Sizes = table.create(slots, 0),
	}
end

local function heldOf(key: any): THeld
	local found = helds[key]
	if found then return found end

	local box = newPart("DiceGlints")
	box.Transparency = 1
	box.Size = Tune.GLINT_BOX
	local boxWeld = heldRide.Weld(box)
	local emitters = emittersInto("Glints", box) or {}
	for _, emitter in emitters do
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	found = {
		Box = box,
		BoxWeld = boxWeld,
		Emitters = emitters,
		IsOn = nil,
		Pips = newLuckRing(LUCKY_EVERY - 1, PIP_RING),
		Gems = newLuckRing(MEGA_EVERY // LUCKY_EVERY - 1, GEM_RING),
		Stars = emittersInto("Luck", box) or {},
		StarsRate = 0,
		SeenAt = clock,
		Refill = nil,
		IsRefilling = false,
	}
	helds[key] = found
	return found
end

-- Ring `ring` now holds `count`: the new ones pop in, and a drop to none (the payout) pulls them into the mouth.
-- Returns whether any popped in.
local function countRing(ring: TLuckRing, count: number): boolean
	if count == ring.Count then return false end
	local isMore = count > ring.Count
	if isMore then
		for index = ring.Count + 1, count do
			ring.PoppedAt[index] = clock
		end
	elseif count == 0 then
		ring.ZipAt = clock
		ring.ZipFrom = ring.Count
	end
	ring.Count = count
	return isMore
end

local function unplace(ring: TLuckRing, index: number)
	if not ring.IsPlaced[index] then return end
	ring.IsPlaced[index] = false
	ring.Parts[index].Parent = nil
end

-- Ring `ring` round the mouth (`frame`, +Y out of it), spinning on, pulsing and lit once `isReady`, welded to `host`
-- (`unhost` its frame's inverse, read as `frame` was). It stays out while the dice are thrown: what the throw changes
-- pops in or is pulled into the mouth, and a ring hidden for the throw snapped out and back on every one.
local function placeRing(
	ring: TLuckRing,
	look: TRingLook,
	frame: CFrame,
	host: BasePart,
	unhost: CFrame,
	isReady: boolean,
	dt: number
)
	local zipAt = ring.ZipAt
	local zip = if zipAt then math.clamp((clock - zipAt) / Tune.PIP_ZIP, 0, 1) else 0
	if zipAt and zip >= 1 then ring.ZipAt = nil end
	-- The payout pulls in a ready ring: it keeps its look (colour, pulse, spin) to the mouth, or its pulse dropped in
	-- a frame as it went.
	isReady = isReady or zipAt ~= nil
	ring.Spin += dt * (if isReady then look.SpinReady else look.Spin)
	local shown = if ring.ZipAt then ring.ZipFrom else ring.Count
	local slots = #ring.Parts
	local pulse = if isReady then 1 + Tune.PIP_PULSE * math.sin(clock * look.Pulse) else 1
	local orbit = look.Orbit * (1 - zip * zip)
	local isRecoloured = isReady ~= ring.IsReady
	ring.IsReady = isReady

	for index, part in ring.Parts do
		if isRecoloured then part.Color = if isReady then look.ReadyColor else look.Color end
		local pop = backOut(math.clamp((clock - ring.PoppedAt[index]) / Tune.PIP_POP, 0, 1))
		local size = look.Size * pop * pulse * (1 - zip)
		if index > shown or size < 0.01 then
			unplace(ring, index)
			continue
		end
		local angle = ring.Spin + (index - 1) / slots * 2 * math.pi
		local bob = if look.IsDiamond then 0 else math.sin(clock * 3 + index * 1.7) * 0.06
		local at = frame * Vector3.new(math.cos(angle) * orbit, look.Lift * (1 - zip) + bob, math.sin(angle) * orbit)
		if math.abs(size - (ring.Sizes[index] or 0)) >= SIZE_STEP * look.Size then
			ring.Sizes[index] = size
			part.Size = Vector3.one * size
		end
		local placed = if look.IsDiamond
			then CFrame.new(at) * CFrame.Angles(0, clock * 2 + index, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4)
			else CFrame.new(at) * CFrame.Angles(clock * 2.3 + index, clock * 3.1, 0)
		heldRide.Place(ring.Welds[index], host, unhost, placed)
		if ring.IsPlaced[index] then continue end
		ring.IsPlaced[index] = true
		part.Parent = Workspace
	end
end

-- `key`'s cup (a character) is drawn on `host` (the Handle it is drawn with, where it stands as `frame` is read) with
-- its mouth's middle on `frame`, opening along its +Y and turned with the cup: its gold glints round the rim while it is
-- drawn (`isShown`), and the luck of throw `count` (the last out of it, `gun` as its thrower has it) orbits it: a green
-- pip a throw toward the lucky one (DiceCore.Luck), a green gem a lucky throw toward the mega one (DiceCore.MegaLuck).
-- Never kitLayers.Aimed: its turn round the mouth swaps as a throw tips the cup, and the ring jumped up to half a turn in
-- a frame.
function diceFx.Held(key: any, host: BasePart, frame: CFrame, isShown: boolean, count: number, gun: TData.TGun?)
	local found = heldOf(key)
	local dt = math.clamp(clock - found.SeenAt, 0, 0.1)
	found.SeenAt = clock
	local unhost = host.CFrame:Inverse()
	local mouth, up = frame.Position, frame.UpVector
	heldRide.Place(found.BoxWeld, host, unhost, frame)
	if not found.Box.Parent then found.Box.Parent = Workspace end
	if countRing(found.Gems, DiceCore.MegaLuck(count, gun)) then
		burst("Pip", Tune.PIP, mouth + up * Tune.GEM_LIFT, up, 1)
	end
	if countRing(found.Pips, DiceCore.Luck(count, gun)) then
		burst("Pip", Tune.PIP, mouth + up * Tune.PIP_LIFT, up, 0.6)
	end

	local isReady = found.Pips.Count >= LUCKY_EVERY - 1
	local isMegaReady = isReady and found.Gems.Count >= #found.Gems.Parts
	placeRing(found.Pips, PIP_RING, frame, host, unhost, isReady, dt)
	placeRing(found.Gems, GEM_RING, frame, host, unhost, isMegaReady, dt)

	-- The stars go on through a throw as the ring does, until the throw it was ready for is out.
	local rate = if isMegaReady then Tune.MEGA_STARS elseif isReady then Tune.LUCK_STARS else 0
	if rate ~= found.StarsRate then
		found.StarsRate = rate
		for _, emitter in found.Stars do
			emitter.Rate = rate
			emitter.Enabled = rate > 0
		end
	end
	if isShown == found.IsOn then return end
	found.IsOn = isShown
	setEnabled(found.Emitters, isShown)
end

local function setRefilling(found: THeld, refill: { TRefillPart }, isRefilling: boolean)
	if found.IsRefilling == isRefilling then return end
	found.IsRefilling = isRefilling
	for _, piece in refill do
		piece.Copy.Parent = if isRefilling then Workspace else nil
	end
end

-- While `key`'s new dice drop in (`grown` of the way, `isHolding` false until they land), copies of `look`'s dice drawn
-- where the Handle is drawn (`drawn`, riding `host`), each `over` studs over its seat along the mouth and growing to its
-- size, in its seat the frame the held ones show.
function diceFx.Refill(
	key: any,
	look: TCupLook,
	host: BasePart,
	drawn: CFrame,
	isHolding: boolean,
	grown: number,
	over: number
)
	local found = heldOf(key)
	local refill = found.Refill
	if isHolding or grown <= 0 then
		if refill then setRefilling(found, refill, false) end
		return
	end

	if not refill then
		local made: { TRefillPart } = {}
		for index, die in look.Dice do
			local copy = lookCopy(die.Part)
			local mesh = copy:FindFirstChildOfClass("SpecialMesh")
			made[index] = {
				Copy = copy,
				Weld = heldRide.Weld(copy),
				Look = die,
				Size = die.Part.Size,
				Mesh = mesh,
				MeshScale = if mesh then mesh.Scale else Vector3.one,
			}
		end
		found.Refill = made
		refill = made
	end
	local scale = math.max(backOut(math.min(grown / 0.6, 1)), 0.02)
	local unhost = host.CFrame:Inverse()
	for index, piece in refill do
		-- The second die drops a beat after the first, so they clack in one by one.
		local lift = over * (if index == 2 then 1.35 else 1)
		local seat = piece.Look.Seat
		heldRide.Place(piece.Weld, host, unhost, drawn * CFrame.new(-Vector3.zAxis * lift) * seat)
		setScale(piece.Copy, piece.Size, piece.Mesh, piece.MeshScale, scale)
	end
	setRefilling(found, refill, true)
end

-- The new dice landed in `key`'s cup, its mouth at `mouth` opening along `up`.
function diceFx.Refilled(mouth: Vector3, up: Vector3, isClose: boolean)
	burst("Refill", Tune.REFILL, mouth, up, if isClose then Tune.CLOSE_SCALE else 1)
end

-- The holder `key` has put the cup away: its glints and luck go. What it threw rolls on.
function diceFx.Drop(key: any)
	local found = helds[key]
	if not found then return end
	helds[key] = nil
	found.Box:Destroy()
	for _, ring in { found.Pips, found.Gems } do
		for _, part in ring.Parts do
			part:Destroy()
		end
	end
	local refill = found.Refill
	if not refill then return end
	for _, piece in refill do
		piece.Copy:Destroy()
	end
end

-- ================================================================ The throw

-- The cube's turn that lies face `face` up (its way out `normals[face]`) with its side square to `way` (one of its
-- four ways round, by `quarter`).
local function restingTurn(normals: { [number]: Vector3 }, face: number, way: Vector3, quarter: number): CFrame
	local normal = normals[face]
	-- The next axis round from the face's: square to it.
	local side = if math.abs(normal.X) > 0.5
		then Vector3.yAxis
		elseif math.abs(normal.Y) > 0.5 then Vector3.zAxis
		else Vector3.xAxis
	local cube = CFrame.fromMatrix(Vector3.zero, side, normal, side:Cross(normal))
	local spun = CFrame.fromAxisAngle(UP, quarter * QUARTER) * way
	local world = CFrame.fromMatrix(Vector3.zero, spun, UP, spun:Cross(UP))
	return world * cube:Inverse()
end

-- How big a side of the cube in part `part` is: its box is the turned cube's, less what its cut corners leave out.
local function sideOf(part: BasePart, cube: CFrame): number
	local x, y, z = math.abs(cube.XVector.X), math.abs(cube.YVector.X), math.abs(cube.ZVector.X)
	local most = math.max(x, y, z)
	return part.Size.X / (most + (x + y + z - most) * SIDE_LEFT)
end

-- One of the cup's own dice, `side` studs a side, still and with no parent, and the turn that squares its cube to what
-- it is placed on: nil with no cup in the place. For whoever shows a die (the upgrade pod's reroll, the trader's stall).
function diceFx.NewDie(side: number): (BasePart?, CFrame)
	local cup = DataCore.Weapons.ById[EWeaponsIds.DiceCup]
	local model = if cup then GunsCore.GetModel(cup) else nil
	local found: BasePart? = nil
	-- The part itself: other things in the cup bear its name (a group, the Handle's weld).
	for _, part in if model then model:GetDescendants() else {} do
		if part.Name == "Die1" and part:IsA("BasePart") then found = part end
	end
	if not found then return nil, CFrame.identity end

	local die = found:Clone()
	for _, child in die:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child:Destroy() end
	end
	die.Size *= side / sideOf(die, CUBES.Die1)
	die.Anchored = true
	die.CanCollide = false
	die.CanQuery = false
	die.CanTouch = false
	die.CastShadow = false
	return die, CUBES.Die1:Inverse()
end

-- What every die of one throw leaves the cup with: where the held tool's Handle is and where it is drawn (first
-- person's copy, or the same), whether it is the thrower's own first person, and the throw.
type TLaunch = { Handle: CFrame, Drawn: CFrame, IsClose: boolean, Throw: DiceCore.TThrow }

-- Die `index` of `launch`'s throw, leaving the cup from held die `look`'s place.
local function newFlyingDie(launch: TLaunch, index: number, look: TDieLook): TFlyingDie
	local throw = launch.Throw
	local die = throw.Dice[index]
	local isLucky, isClose = throw.IsLucky, launch.IsClose
	local part = look.Part
	local unturn = (CUBES[look.Name] or CFrame.identity):Inverse()
	local partFrame = launch.Drawn * launch.Handle:ToObjectSpace(part.CFrame)
	local side = sideOf(part, unturn:Inverse())

	-- A lucky throw's dice are gold, drawn of parts; any other a copy of the held one.
	local copy, mesh, pipDie, host, normals
	if isLucky then
		pipDie = newPipDie(die.Face, DiceCore.Tune.DIE_SIZE)
		host = pipDie.Parts[1]
		normals = pipDie.Normals
		unturn = CFrame.identity
	else
		copy = lookCopy(part)
		mesh = copy:FindFirstChildOfClass("SpecialMesh")
		copy.CFrame = partFrame
		copy.Parent = Workspace
		host = copy
		normals = FACES[look.Name] or FACES.Die1
	end

	local half = DiceCore.Tune.DIE_SIZE / 2
	local length = die.Length
	local quarters = if length < Tune.TUMBLE_LEAST then 0 else math.max(1, math.round(length / DiceCore.Tune.DIE_SIZE))
	local axis = UP:Cross(die.Way)
	axis = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis
	local resting = restingTurn(normals, die.Face, die.Way, random:NextInteger(0, 3))
	local flat = Vector3.new(die.Land.X - partFrame.X, 0, die.Land.Z - partFrame.Z).Magnitude
	local airAxis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.4, 0.4), random:NextNumber(-1, 1))
	return {
		Copy = copy,
		Mesh = mesh,
		MeshScale = if mesh then mesh.Scale else Vector3.one,
		Size = part.Size,
		Unturn = unturn,
		PipDie = pipDie,
		Host = host,
		Normals = normals,
		Die = die,
		IsLucky = isLucky,
		Gun = throw.Gun,
		IsFused = throw.IsFused[index] == true,
		Grow = 1,
		NumberLift = Tune.NUMBER_LIFT,
		-- The cube's own frame as it leaves.
		Start = partFrame * (CUBES[look.Name] or CFrame.identity),
		StartScale = side / DiceCore.Tune.DIE_SIZE,
		Drawn = 0,
		AirAxis = if airAxis.Magnitude > 1e-3 then airAxis.Unit else Vector3.xAxis,
		AirSpin = random:NextNumber(Tune.SPIN_MIN, Tune.SPIN_MAX) * (if random:NextNumber() < 0.5 then -1 else 1),
		Landing = CFrame.fromAxisAngle(axis, -quarters * QUARTER) * resting,
		Axis = axis,
		Quarters = quarters,
		Slapped = 0,
		Half = half,
		Arc = math.clamp(flat * Tune.ARC_SHARE, Tune.ARC_LEAST, Tune.ARC_MOST),
		Ribbon = newRibbon(isLucky),
		Trail = rider(if isLucky then "LuckyTrail" else "Trail", host, true),
		IsTrailing = false,
		TrailClear = if isClose then Tune.TRAIL_CLEAR_CLOSE else Tune.TRAIL_CLEAR,
		GrowDistance = if isClose then Tune.GROW_DISTANCE_CLOSE else Tune.GROW_DISTANCE,
		Light = newLight(host, Tune.DIE_LIGHT_RANGE, if isLucky then Tune.DIE_LIGHT * 2 else Tune.DIE_LIGHT),
		Charge = nil,
		Number = nil,
		Up = 0,
		UpAt = 0,
		NumberAt = 0,
		IsLanded = false,
		IsStopped = false,
		IsBlown = false,
		Last = partFrame,
	}
end

local function flashAt(at: Vector3, radius: number, brightness: number)
	local part = newPart("DiceFlash")
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new(at)
	part.Parent = Workspace
	local light = newLight(part, math.max(radius * Tune.BLOW_LIGHT_RANGE, 12), brightness)
	flashes[#flashes + 1] = { Part = part, Light = light, Age = 0, Brightness = brightness }
end

-- The dice leave `look`'s cup on throw `throw`: drawn from where they are drawn now (the held tool's Handle `handle`,
-- drawn at `drawn`: first person's copy, or the same), each flying its die's path. `isClose`: the thrower's own first
-- person.
function diceFx.Throw(look: TCupLook, handle: CFrame, drawn: CFrame, throw: DiceCore.TThrow, isClose: boolean)
	local mouth = drawn * look.Mouth
	local lands = Vector3.zero
	for _, die in throw.Dice do
		lands += die.Land / #throw.Dice
	end
	local toward = lands - mouth
	local way = if toward.Magnitude > 1e-3 then toward.Unit else drawn.LookVector
	local share = if isClose then Tune.CLOSE_SCALE else 1
	burst("Spill", Tune.SPILL, mouth, way, share)
	if throw.IsLucky then
		burst("LuckySpill", Tune.LUCKY_SPILL, mouth, way, share)
		flashAt(mouth, 3, Tune.BLOW_LIGHT)
	end
	if throw.IsMega then
		burst("MegaSpill", Tune.MEGA_SPILL, mouth, way, share)
		flashAt(mouth, 5, Tune.BLOW_LIGHT * 1.5)
	end

	-- The cup holds two: a mega throw's third leaves from the first's place.
	local launch = { Handle = handle, Drawn = drawn, IsClose = isClose, Throw = throw }
	local dice = {}
	local fuseFrom = 0
	for index, die in throw.Dice do
		local dieLook = look.Dice[index] or look.Dice[1]
		if not dieLook then continue end
		local flying = newFlyingDie(launch, index, dieLook)
		-- A mega throw's middle die is further on, between the other two: its number stands over theirs.
		if index == 3 then
			flying.NumberLift += Tune.MIDDLE_NUMBER_LIFT
		end
		dice[#dice + 1] = flying
		if flying.IsFused then fuseFrom = math.max(fuseFrom, die.StopAt) end
	end
	throws[#throws + 1] = {
		Dice = dice,
		Throw = throw,
		Age = DiceCore.Tune.RELEASE,
		IsClose = isClose,
		Giant = nil,
		FuseFrom = fuseFrom,
		IsFused = false,
	}
end

-- Where a flying die is and how it is turned (the cube's frame) at `t` seconds after the shot, and how big (1 its
-- full size).
local function dieFrame(flying: TFlyingDie, t: number): (CFrame, number)
	local die = flying.Die
	local half = flying.Half
	local scale = 1

	if t < die.LandAt then
		local s = math.clamp((t - DiceCore.Tune.RELEASE) / die.TossSeconds, 0, 1)
		local from = flying.Start.Position
		local to = die.Land + UP * half
		local at = from:Lerp(to, s) + UP * (flying.Arc * 4 * s * (1 - s))
		local spin = CFrame.fromAxisAngle(flying.AirAxis, flying.AirSpin * (die.LandAt - t)) * flying.Landing
		local blend = math.clamp((t - DiceCore.Tune.RELEASE) / Tune.BLEND_SECONDS, 0, 1)
		local turn = flying.Start.Rotation:Lerp(spin, blend * blend * (3 - 2 * blend))
		local grow = math.clamp((at - from).Magnitude / flying.GrowDistance, 0, 1)
		return CFrame.new(at) * turn, flying.StartScale + (1 - flying.StartScale) * backOut(grow)
	end

	local distance = DiceCore.Rolled(die, t)
	local base = DiceCore.Along(die, distance)
	local quarters = flying.Quarters
	if quarters == 0 then return CFrame.new(base + UP * half) * flying.Landing, scale end
	local q = math.min(distance / math.max(die.Length, 1e-3), 1) * quarters
	local within = q - math.floor(q)
	local lift = half * (math.sqrt(2) * math.sin(math.pi / 4 + within * QUARTER) - 1)
	return CFrame.new(base + UP * (half + lift)) * CFrame.fromAxisAngle(flying.Axis, q * QUARTER) * flying.Landing,
		scale
end

-- Die `flying`'s body at the cube frame `frame`, `scale` of its full size.
local function placeBody(flying: TFlyingDie, frame: CFrame, scale: number)
	local pipDie = flying.PipDie
	if pipDie then
		placePipDie(pipDie, frame, scale)
		return
	end
	local copy = flying.Copy :: BasePart
	copy.CFrame = frame * flying.Unturn
	if math.abs(scale - flying.Drawn) < SIZE_STEP then return end
	flying.Drawn = scale
	setScale(copy, flying.Size, flying.Mesh, flying.MeshScale, scale / flying.StartScale)
end

local function dropBody(flying: TFlyingDie)
	local pipDie = flying.PipDie
	if pipDie then
		dropPipDie(pipDie)
	elseif flying.Copy then
		flying.Copy:Destroy()
	end
end

-- A number left to rise and shrink away from `at`.
local function fadeNumber(number: TNumber, at: Vector3)
	fadings[#fadings + 1] = { Number = number, At = at, Age = 0 }
end

-- Die `flying` blows by its face where it stopped.
local function blowDie(flying: TFlyingDie)
	local die = flying.Die
	local face = die.Face
	local radius = DiceCore.Blow(face, flying.Gun)
	local at = die.Stop + UP * flying.Half
	local size = radius / Tune.DRAWN_RADIUS
	local share = Tune.BLOW_COUNT_LEAST + (1 - Tune.BLOW_COUNT_LEAST) * (face - 1) / 5
	blasts.Add(at, DiceCore.QueryRadius(radius))
	burst("Blow", Tune.BLOW, at, UP, size, share)
	burst("Floor", Tune.FLOOR, die.Stop, UP, size, share)
	if flying.IsLucky then burst("LuckyBlow", Tune.LUCKY_BLOW, at, UP, size) end
	startRing(die.Stop, radius, die.Way)
	flashAt(at, radius, Tune.BLOW_LIGHT * (0.6 + 0.4 * share))
	endRibbon(flying.Ribbon)
	flying.Ribbon = nil
	letGo(flying.Trail)
	letGo(flying.Charge)
	dropBody(flying)
	local number = flying.Number
	if number then fadeNumber(number, die.Stop + UP * flying.NumberLift) end
	flying.Number = nil
	flying.IsBlown = true
	local onBlow = diceFx.OnBlow
	if onBlow then onBlow(at, face, false, flying.IsLucky, false) end
end

-- The number over die `flying` at `t`: from its landing the face up (a tick as each comes up), locked at its stop;
-- doubles' shrinking into its die as it rises to fuse (`leaving` of the way).
local function stepNumber(flying: TFlyingDie, t: number, frame: CFrame, leaving: number?)
	local die = flying.Die
	if not flying.IsLanded then return end
	local number = flying.Number
	if not number then
		local pixel = Tune.PIXEL + Tune.PIXEL_PER_FACE * die.Face + (if flying.IsLucky then Tune.LUCKY_PIXEL else 0)
		number = newNumber(pixel, flying.IsLucky)
		flying.Number = number
		flying.NumberAt = t
	end
	local up = if flying.IsStopped then die.Face else upFace(flying.Normals, frame)
	if up ~= flying.Up then
		flying.Up = up
		flying.UpAt = t
		setDigit(number, up)
		local onTick = diceFx.OnTick
		if onTick and not flying.IsStopped then onTick(frame.Position, up) end
	end

	local at = Vector3.new(frame.X, DiceCore.Along(die, DiceCore.Rolled(die, t)).Y + flying.NumberLift, frame.Z)
	local pop = backOut((t - flying.NumberAt) / Tune.NUMBER_POP)
	if leaving then
		placeNumber(number, die.Stop + UP * flying.NumberLift, pop * (1 - leaving), 0, nil)
		return
	end
	if not flying.IsStopped then
		local tick = 1 + Tune.TICK * math.exp(-(t - flying.UpAt) * Tune.TICK_SETTLE)
		placeNumber(number, at, Tune.ROLL_SCALE * pop * tick, 0, nil)
		return
	end
	local after = t - die.StopAt
	local settle = math.exp(-after * Tune.LOCK_SETTLE)
	local wave = math.cos(after * Tune.LOCK_RATE)
	local scale = 1 + Tune.LOCK_PUNCH * settle * wave
	local tilt = Tune.LOCK_TILT * settle * math.sin(after * Tune.LOCK_RATE)
	placeNumber(number, die.Stop + UP * flying.NumberLift, scale, tilt, shineOf(number))
end

-- Die `flying` at `t` seconds after the shot: placed, and its landing, slaps, stop and number on their beats.
local function stepDie(flying: TFlyingDie, t: number, dt: number)
	local isFused = flying.IsFused
	if flying.IsBlown then return end
	local die = flying.Die
	local frame, scale = dieFrame(flying, t)

	local ribbon = flying.Ribbon
	local isClear = (frame.Position - flying.Start.Position).Magnitude >= flying.TrailClear
	if isClear and not flying.IsTrailing then
		flying.IsTrailing = true
		local trail = flying.Trail
		if trail then
			for _, child in trail:GetChildren() do
				if child:IsA("ParticleEmitter") then child.Enabled = true end
			end
		end
	end
	if ribbon and flying.IsTrailing and not flying.IsStopped then
		local width = if flying.IsLanded then Tune.RIBBON_ROLL_WIDTH else Tune.RIBBON_WIDTH
		if flying.IsLucky then
			width *= Tune.LUCKY_RIBBON_WIDTH / Tune.RIBBON_WIDTH
		end
		moveRibbon(ribbon, frame.Position, width * scale)
	end
	if not flying.IsLanded and t >= die.LandAt then
		flying.IsLanded = true
		burst("Clack", Tune.LAND, die.Land, UP, 1)
		local onClack = diceFx.OnClack
		if onClack then onClack(die.Land, 1) end
	end
	if flying.IsLanded and flying.Quarters > 0 and not flying.IsStopped then
		local distance = DiceCore.Rolled(die, t)
		local slapped = math.floor(math.min(distance / math.max(die.Length, 1e-3), 1) * flying.Quarters + 1e-6)
		local at = if flying.Slapped < slapped then DiceCore.Along(die, distance) else nil
		local onClack = diceFx.OnClack
		while at and flying.Slapped < slapped do
			flying.Slapped += 1
			-- Each face slaps down a little softer as the roll slows.
			local share = 1 - flying.Slapped / (flying.Quarters + 1)
			burst("Clack", Tune.CLACK, at, UP, 0.6 + 0.4 * share, 0.5 + 0.5 * share)
			if onClack then onClack(at, share) end
		end
	end

	if not flying.IsStopped and t >= die.StopAt then
		flying.IsStopped = true
		endRibbon(flying.Ribbon)
		flying.Ribbon = nil
		letGo(flying.Trail)
		flying.Trail = nil
		-- The face shown: a 6 in rays and stars, a 1 in a sad puff, the number locked with a burst of its own.
		local face = die.Face
		local reveal = if flying.IsLucky then REVEALS[6] else REVEALS[face]
		burst("Reveal", reveal, die.Stop + UP * flying.Half, UP, 0.6 + 0.1 * face)
		burst("Lock", Tune.LOCK, die.Stop + UP * flying.NumberLift, UP, 0.5 + 0.1 * face)
		if not isFused then flying.Charge = rider("Charge", flying.Host) end
		local onStop = diceFx.OnStop
		if onStop then onStop(die.Stop + UP * flying.Half, face, isFused) end
	end

	-- While it rolls it grows and shrinks with the face that is up; stopped, a higher face pops and swells bigger.
	if flying.IsLanded and not flying.IsStopped and flying.Up > 0 then
		local target = 1 + Tune.ROLL_GROW * (flying.Up - 1)
		flying.Grow += (target - flying.Grow) * (1 - math.exp(-Tune.ROLL_GROW_RATE * dt))
	end
	if flying.IsStopped then
		local after = t - die.StopAt
		local power = (die.Face - 1) / 5
		-- Rocked back on its edge by the stop, settling.
		local rock = Tune.ROCK * math.exp(-after * Tune.ROCK_SETTLE) * math.sin(after * Tune.ROCK_RATE)
		frame = frame * CFrame.fromAxisAngle(frame.Rotation:Inverse() * flying.Axis, -rock)
		local pop = Tune.POP * power * math.exp(-after * 9) * math.cos(after * 24)
		scale *= flying.Grow * (1 + pop)
		if not isFused then
			local toward = math.clamp(after / DiceCore.Tune.SETTLE, 0, 1)
			local swell = Tune.SWELL_LEAST + (Tune.SWELL_MOST - Tune.SWELL_LEAST) * power * power
			scale *= 1 + swell * toward * toward
			local tremble = Tune.TREMBLE * (0.3 + 0.7 * power) * toward
			frame = frame
				+ Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0, 1), random:NextNumber(-1, 1)) * tremble
			local light = if flying.IsLucky then Tune.DIE_LIGHT * 2 else Tune.DIE_LIGHT
			local charge = Tune.CHARGE_LIGHT * (0.5 + power)
			flying.Light.Brightness = light + (charge - light) * toward
		end
	else
		scale *= flying.Grow
	end
	stepNumber(flying, t, frame, nil)

	placeBody(flying, frame, scale)
	flying.Last = frame

	if not isFused and t >= die.BlowAt then blowDie(flying) end
end

-- ================================================================ Doubles

local function newGiant(face: number, count: number, isLucky: boolean): TGiant
	local size = Tune.GIANT_SIZE
		* (if face == 6 then Tune.JACKPOT_SIZE else 1)
		* (if count >= 3 then Tune.TRIPLE_SIZE else 1)
	local body = newPipDie(face, size)
	-- Square, as the die and its crush are.
	local shadow = newPart("GiantShadow")
	shadow.Material = Enum.Material.SmoothPlastic
	shadow.Color = SHADOW
	shadow.Transparency = 1
	shadow.Size = Vector3.new(0.1, 0.05, 0.1)
	shadow.Parent = Workspace
	local number = newNumber(Tune.GIANT_PIXEL * size / Tune.GIANT_SIZE, isLucky or face == 6)
	setDigit(number, face)
	return {
		Body = body,
		Size = size,
		Number = number,
		Shadow = shadow,
		Light = newLight(body.Parts[1], 18, 0),
		Spin = random:NextNumber(-1, 1) * 2.5,
		IsLanded = false,
		IsGone = false,
	}
end

-- The giant's body and shadow go; its number is the caller's.
local function dropGiant(giant: TGiant)
	dropPipDie(giant.Body)
	giant.Shadow:Destroy()
	giant.IsGone = true
end

-- The screen washed gold for a moment (a jackpot near the camera): a ColorCorrection in the camera, this client's own.
local function washScreen(at: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude > Tune.JACKPOT_WASH_REACH then return end
	local found = wash
	if not found or not found.Parent then
		found = Instance.new("ColorCorrectionEffect")
		found.Name = "DiceJackpot"
		found.TintColor = Color3.fromRGB(255, 236, 190)
		found.Parent = camera
		wash = found
	end
	washAge = 0
end

local function stepWash(dt: number)
	local found = wash
	if not found then return end
	washAge += dt
	local share = math.clamp(washAge / Tune.JACKPOT_WASH_SECONDS, 0, 1)
	local strength = (1 - share) ^ 2
	found.Brightness = Tune.JACKPOT_WASH * strength
	found.Saturation = 0.25 * strength
	found.Enabled = strength > 0.001
end

-- A jackpot's crush (fused sixes, or three of a kind): the Jackpot burst, two more squares echoing out past it, the
-- screen washed gold.
local function jackpot(spot: Vector3, reach: number, way: Vector3, drawnSize: number)
	burst("Jackpot", Tune.JACKPOT, spot + UP * 1.5, UP, drawnSize)
	for echo = 1, 2 do
		startRing(spot, reach * (1 + Tune.ECHO_REACH * echo), way, Tune.ECHO_DELAY * echo)
	end
	flashAt(spot + UP * 4, reach * 1.5, Tune.BLOW_LIGHT * 2)
	washScreen(spot)
end

-- A throw of doubles at `t` seconds after the shot: the dice rise and fuse, the giant drops, crushes, sits and breaks.
local function stepDoubles(thrown: TThrowFx, t: number)
	local throw = thrown.Throw
	local spot = throw.Giant
	local fuseAt = spot + UP * Tune.FUSE_HEIGHT
	local fuseFrom = thrown.FuseFrom
	local fuseEnd = fuseFrom + DiceCore.Tune.FUSE
	local face = throw.GiantFace
	local radius = DiceCore.Giant(face, #throw.Fused, throw.Gun)
	-- It lands square to the throw's way, over its square crush and shadow.
	local facing = CFrame.lookAt(Vector3.zero, throw.Way)

	-- Rising to meet, spinning up, their numbers shrinking into them.
	if t >= fuseFrom and not thrown.IsFused then
		local share = math.clamp((t - fuseFrom) / DiceCore.Tune.FUSE, 0, 1)
		local eased = share * share
		for _, flying in thrown.Dice do
			if flying.IsBlown or not flying.IsFused then continue end
			local from = flying.Die.Stop + UP * flying.Half
			local frame = CFrame.new(from:Lerp(fuseAt, eased) + UP * math.sin(share * math.pi) * 1.5)
				* flying.Last.Rotation
				* CFrame.fromAxisAngle(Vector3.new(0.3, 1, 0.2).Unit, Tune.FUSE_SPIN * share * share)
			placeBody(flying, frame, 1 - 0.4 * eased)
			flying.Light.Brightness = Tune.DIE_LIGHT + Tune.CHARGE_LIGHT * eased
			stepNumber(flying, t, frame, share)
		end
	end

	local giant = thrown.Giant
	if not giant and t >= fuseFrom then
		giant = newGiant(face, #throw.Fused, throw.IsLucky)
		thrown.Giant = giant
		local onFuse = diceFx.OnFuse
		if onFuse then onFuse(spot) end
	end
	if not giant or giant.IsGone then return end
	local size = giant.Size

	-- Its shadow, from the fuse to the crush, growing to the crush's reach.
	local toCrush = math.clamp((t - fuseFrom) / (throw.GiantAt - fuseFrom), 0, 1)
	local shadow = giant.Shadow
	if not giant.IsLanded then
		local across = math.max(radius * 2 * toCrush * toCrush, 0.1)
		shadow.Size = Vector3.new(across, 0.06, across)
		shadow.CFrame = CFrame.new(spot + UP * 0.05) * facing
		shadow.Transparency = 1 - (1 - Tune.SHADOW_SEE_THROUGH) * toCrush
	end

	if not thrown.IsFused and t >= fuseEnd then
		thrown.IsFused = true
		for _, flying in thrown.Dice do
			if flying.IsBlown or not flying.IsFused then continue end
			flying.IsBlown = true
			endRibbon(flying.Ribbon)
			flying.Ribbon = nil
			letGo(flying.Trail)
			dropBody(flying)
			if flying.Number then dropNumber(flying.Number) end
			flying.Number = nil
		end
		burst("Fuse", Tune.FUSE, fuseAt, UP, 1)
		flashAt(fuseAt, 8, Tune.BLOW_LIGHT)
	end
	if not thrown.IsFused then return end

	-- Dropping: grown in as it starts to fall, its number over it.
	local landY = spot.Y + size / 2
	if t < throw.GiantAt then
		local share = math.clamp((t - fuseEnd) / DiceCore.Tune.GIANT_DROP, 0, 1)
		local height = fuseAt.Y + (landY - fuseAt.Y) * share * share
		local grow = backOut(math.clamp((t - fuseEnd) / Tune.GIANT_GROW, 0, 1))
		local frame = CFrame.new(spot.X, math.max(height, landY), spot.Z)
			* facing
			* CFrame.Angles(0, giant.Spin * (1 - share), 0)
		placePipDie(giant.Body, frame, math.max(grow, 0.05))
		giant.Light.Brightness = 0.48 * grow
		placeNumber(giant.Number, frame.Position + UP * (size / 2 + 2.2), grow, 0, nil)
		return
	end

	if not giant.IsLanded then
		giant.IsLanded = true
		local drawnSize = radius / Tune.GIANT_DRAWN_RADIUS
		blasts.Add(spot + UP, DiceCore.QueryRadius(radius))
		burst("Crush", Tune.CRUSH, spot + UP * 1.5, UP, drawnSize)
		burst("Quake", Tune.QUAKE, spot, UP, drawnSize)
		if throw.IsLucky then burst("LuckyBlow", Tune.LUCKY_BLOW, spot + UP * 1.5, UP, drawnSize) end
		startRing(spot, radius, throw.Way)
		flashAt(spot + UP * 2, radius, Tune.BLOW_LIGHT * 1.4)
		local isJackpot = face == 6 or #throw.Fused >= 3
		if isJackpot then jackpot(spot, radius, throw.Way, drawnSize) end
		shadow.Transparency = 1
		giant.Number.ShineAt = clock
		local onBlow = diceFx.OnBlow
		if onBlow then onBlow(spot, face, true, throw.IsLucky, isJackpot) end
	end

	-- Landed: a hop, a moment sat, then it shrinks away breaking up.
	local after = t - throw.GiantAt
	local hop = if after < Tune.GIANT_HOP_SECONDS
		then Tune.GIANT_HOP * math.sin(after / Tune.GIANT_HOP_SECONDS * math.pi)
		else 0
	local out = math.clamp((after - Tune.GIANT_SIT) / Tune.GIANT_OUT, 0, 1)
	local scale = 1 - out * out
	local frame = CFrame.new(spot + UP * (size / 2 * scale + hop)) * facing
	local numberAt = spot + UP * (size + 2.2 + after)
	if scale <= 0.03 then
		burst("Shatter", Tune.SHATTER, spot + UP * size / 2, UP, 1)
		fadeNumber(giant.Number, numberAt)
		dropGiant(giant)
		return
	end
	placePipDie(giant.Body, frame, scale)
	giant.Light.Brightness = 0.48 * scale
	local settle = math.exp(-after * Tune.LOCK_SETTLE)
	local punch = 1 + Tune.LOCK_PUNCH * settle * math.cos(after * Tune.LOCK_RATE)
	placeNumber(
		giant.Number,
		numberAt,
		punch,
		Tune.LOCK_TILT * settle * math.sin(after * Tune.LOCK_RATE),
		shineOf(giant.Number)
	)
end

-- A throw a frame on; false once all of it is gone.
local function stepThrow(thrown: TThrowFx, dt: number): boolean
	thrown.Age += dt
	local t = thrown.Age
	local throw = thrown.Throw
	for _, flying in thrown.Dice do
		-- Fused dice are stepDoubles' from the fuse, once each has stopped (its number up).
		if flying.IsFused and t >= thrown.FuseFrom and flying.IsStopped then continue end
		stepDie(flying, t, dt)
	end
	local isGoing = false
	if throw.IsDouble then
		stepDoubles(thrown, t)
		local giant = thrown.Giant
		isGoing = not (giant and giant.IsGone)
	end
	for _, flying in thrown.Dice do
		if not flying.IsBlown then isGoing = true end
	end
	return isGoing
end

local function stepFlash(flash: TFlash, dt: number): boolean
	flash.Age += dt
	local share = 1 - flash.Age / Tune.BLOW_LIGHT_SECONDS
	if share <= 0 then
		flash.Part:Destroy()
		return false
	end
	flash.Light.Brightness = flash.Brightness * share * share
	return true
end

local function stepFading(fading: TFading, dt: number): boolean
	fading.Age += dt
	local share = math.clamp(fading.Age / Tune.NUMBER_OUT, 0, 1)
	if share >= 1 then
		dropNumber(fading.Number)
		return false
	end
	-- A little swell first, then shrinking away as it rises.
	local scale = if share < 0.25 then 1 + 0.25 * math.sin(share / 0.25 * math.pi) else 1 - ((share - 0.25) / 0.75) ^ 2
	placeNumber(fading.Number, fading.At + UP * Tune.NUMBER_RISE * (1 - (1 - share) ^ 2), scale, 0, nil)
	return true
end

-- Each frame, after everything thrown that frame: `dt` is the frame's seconds on the place's clock.
function diceFx.Step(dt: number)
	clock += dt
	for index = #throws, 1, -1 do
		if stepThrow(throws[index], dt) then continue end
		throws[index] = throws[#throws]
		throws[#throws] = nil
	end
	for index = #flashes, 1, -1 do
		if stepFlash(flashes[index], dt) then continue end
		flashes[index] = flashes[#flashes]
		flashes[#flashes] = nil
	end
	for index = #fadings, 1, -1 do
		if stepFading(fadings[index], dt) then continue end
		fadings[index] = fadings[#fadings]
		fadings[#fadings] = nil
	end
	stepWash(dt)
	for index = #rings, 1, -1 do
		if stepRing(rings[index], dt) then continue end
		rings[index] = rings[#rings]
		rings[#rings] = nil
	end
	kitLayers.EndFrame(kit)
end

return diceFx
