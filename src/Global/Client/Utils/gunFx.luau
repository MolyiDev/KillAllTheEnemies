-- A shot's look, toy style: the flash and casing at the muzzle, the bullet (a Neon bar shedding glowing pixels that
-- taper behind it, the Comet), and where it lands, timed to the bullet's arrival (a flash, a square ring, glowing
-- pixels and a puff of the wall's own colour, and its stud bricks thrown off, bouncing and sinking away, with its
-- material's impact sound). Purely presentation: hits are WeaponService's, and the enemy's own burst comes from its
-- damage events. A kit's look is its templates at ReplicatedStorage.Effects.<kit>, a place instance made by
-- Assets/effects/guns (its README); this module clones them and says how many each layer throws (LOOKS). Step is the
-- owner's to call once a frame (WeaponController).
--
-- **A gun's look is worked out from its data, never picked for it** (VFX.md 46, KitFor): its kit (the colour) is how
-- it fires, its size the damage a bullet does, how often its lesser layers show its fire rate, and a ring stands for
-- each pierce and each shove. A new gun gets its look from its numbers. A special weapon (rarer than Uncommon) draws
-- a kit of its own, named for its model (`<ModelName>Fx`), in its element's colour; one with no element, that fires
-- the way a plain gun does, keeps that way's colour (the Auto Shotgun's pink). Until its kit is made it draws its
-- way's shared one.
--
-- A gun whose shot flies (TGun.ProjectileSpeed, a rocket) flies at its own speed, the server dealing the hit on the
-- same beat; a kit with a `Blast` lands as one wherever the flight ends (on a body, a wall or in the air): its upright
-- burst, its `Ground` burst on the floor under it, the floor's bricks thrown high, a long light, and Utils/blasts and
-- OnBlast told, so the bodies it kills are thrown out of it and the view shakes. A lobbed one (TGun.Lob, Lob) flies the
-- arc GunsCore.Lob traced, throws the kit's `Bounce` burst where it bounces, and blows where the arc ends.
--
-- Bullets are GlobalClient/Utils/motorParts, bricks and casings GlobalClient/Utils/thrownPieces: nothing here is simulated by the
-- engine; Step works out where each one is and writes its joint.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local EnemyImpacts = require(script.Parent.Parent.Parent.GlobalClient.Utils.enemyImpacts)
local blasts = require(script.Parent.blasts)
local burstHost = require(script.Parent.burstHost)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local TData = require(ReplicatedStorage.Types.TData)

local Effects = ReplicatedStorage:WaitForChild("Effects")

local gunFx = {}

-- What thrown bricks and casings land on; nil is Workspace.Arena. The lobby's range sets its own.
gunFx.FloorParams = nil :: RaycastParams?
-- Told of every blast drawn (where, and its radius in studs): the owner shakes the view by how near it is.
gunFx.OnBlast = nil :: ((at: Vector3, radius: number) -> ())?

-- Shown a frame ahead, so a point-blank shot still draws once before it lands.
local LEAD = 1 / 60
-- The impact layers that take the hit surface's colour, and the one that takes it darkened (a wall's pixels in two
-- values, VFX.md 68).
local TINTED = table.freeze({ Puffs = true, Pixels = true })
local DARKENED = "Chips"
-- The layers a fast gun throws fewer of on every shot rather than all of them on some (Tune.PIXELS_SHARE_MIN).
local THINNED = table.freeze({ Pixels = true, Shade = true, Chips = true })
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
-- A hit that is neither a part nor terrain.
local DEFAULT_SURFACE = Color3.new(0.7, 0.7, 0.7)
local ONE = NumberRange.new(1)
-- Layers every shot throws, whatever its gun's fire rate: the first frame's punch and the pool of light.
local ALWAYS = table.freeze({ Bloom = true, Core = true, Wash = true })
-- Where a bullet goes on through a body (one a pierce) and a body a shot shoves: every kit's, thrown every time, since
-- each stands for something that happened.
local PASS_COUNTS = table.freeze({ Core = ONE, Frame = ONE, Pixels = NumberRange.new(2, 4), Shade = ONE })
local SHOVE_COUNTS =
	table.freeze({ RingA = ONE, RingB = ONE, Pixels = NumberRange.new(3, 5), Shade = NumberRange.new(2, 3) })
-- What a look that names none throws and where its casing leaves.
local DEFAULT_DEBRIS = NumberRange.new(3)
local DEFAULT_PORT = Vector3.new(0.1, 0.15, 0.7)

local Tune = table.freeze({
	LIGHT_RANGE = 15,
	LIGHT_BRIGHTNESS = 0.56,
	LIGHT_BRIGHTNESS_CLOSE = 0.3,
	LIGHT_SECONDS = 0.05,
	-- A landing lights the wall round it too, near the camera only: a light is the dearest thing a shot draws.
	IMPACT_LIGHT_RANGE = 14,
	IMPACT_LIGHT_BRIGHTNESS = 0.48,
	IMPACT_LIGHT_NEAR = 90,
	-- First person draws the same effects at this share of their size (the user's call: a muzzle a hand from the eye
	-- fills the screen at full size), and the bullet starts this far out (with a streak this share as wide).
	CLOSE_SCALE = 0.25,
	CLOSE_SKIP = 6,
	CLOSE_WIDTH = 0.5,
	-- A stream that stops smokes off its hot barrel: shots no more than WISP_GAP apart are one stream, and one that ran
	-- WISP_FROM or longer leaves faint smoke rising off the muzzle for WISP_SECONDS, WISP_RATE puffs a second at first
	-- (that share of it for a stream shorter than WISP_FULL_AFTER), thinning to none. A new shot stops it.
	WISP_GAP = 0.3,
	WISP_FROM = 0.5,
	WISP_FULL_AFTER = 1.5,
	WISP_RATE = 9,
	WISP_SECONDS = 2,
	-- A gun's look (KitFor). Its kit is how it fires: pellets are a spread, this many pierces a line, a shot this
	-- often or faster a stream, the rest single shots.
	LINE_PIERCE = 3,
	STREAM_INTERVAL = 0.2,
	-- Its size is the cube root of its bullet's damage over its kit's (the look's volume follows the damage), held
	-- within these: the UZI's is still a shot, the Heavy Sniper's still leaves the target in sight.
	SIZE_POWER = 1 / 3,
	SIZE_MIN = 0.55,
	SIZE_MAX = 1.45,
	-- A gun firing more often than this throws the layers past ALWAYS only that share of its shots (never under
	-- CHANCE_MIN), and its pixels and bricks that share of their count (never under PIXELS_SHARE_MIN), so the light a
	-- second stays near a single shot's and a hose flickers instead of strobing.
	FLICKER_INTERVAL = 0.2,
	CHANCE_MIN = 0.25,
	PIXELS_SHARE_MIN = 0.4,
	-- From a shot to its pump or its break-action opening (WeaponController's CYCLE_DELAY, the cycle's sound): a gun
	-- that has one throws its casing then.
	CYCLE_SECONDS = 0.32,
	-- A pierce's ring shows this far past where the bullet goes into the body (`passes` are where it goes in): about
	-- half a body, so it reads as coming out of the far side.
	PASS_DEPTH = 1,
	-- Studs out of the muzzle a bullet's trail drops its first pixel: the muzzle has its own flash.
	TRAIL_START = 1.5,
	-- Copies of each impact template in turn; a copy's emitters are recoloured per hit, which would recolour the
	-- particles still flying from its last one.
	BURST_SLOTS = 6,
	MAX_BURSTS_PER_FRAME = 8,
	BURST_RANGE = 250,
	-- A landing on the arena plays Sounds.Impacts.<bag> at the impact point (its Sounds' Min and Max decide how far it
	-- carries): the bag its material names, else Brick, since every map is built of Plastic bricks.
	IMPACT_SOUND_GROUP = "Impacts",
	-- A shot that flies (TGun.FlightSound, BlastSound, a lob's BounceSound) plays Sounds.Guns.<bag>: its flight riding
	-- it, faded out over this long when it lands (its blast covers the fade).
	GUN_SOUND_GROUP = "Guns",
	FLIGHT_SOUND_FADE = 0.05,
	IMPACT_SOUND = "Brick",
	IMPACT_SOUNDS = table.freeze({ [Enum.Material.Glass] = "Glass" }),
	-- A casing plays Sounds.Casings.Land where it first comes down and the lighter Bounce where it comes down again.
	CASING_SOUND_GROUP = "Casings",
	CASING_LAND_SOUND = "Land",
	CASING_BOUNCE_SOUND = "Bounce",
	-- Budgets, sized for four players on the fastest guns (four miniguns are 67 shots a second, four shotguns fired
	-- together 72 pellets): a bullet is one part for ~0.3 s; thrown bricks are capped by count (and
	-- by distance, and a hit throws fewer of them as the cap fills: thrownPieces.Allowed). Casings have a cap of
	-- their own, so a minigun's brass never takes a wall's bricks.
	FLIGHT_PARTS = 256,
	PIECE_PARTS = 48,
	CASING_PARTS = 48,
	-- How far toward white a hit surface's colour goes for the dust and pixels knocked off it, and toward black for
	-- its chips.
	PUFF_LIGHTEN = 0.2,
	CHIP_DARKEN = 0.45,
	DEBRIS_SPEED_MIN = 9,
	DEBRIS_SPEED_MAX = 16,
	DEBRIS_SCATTER = 8,
	DEBRIS_LIFT = 10,
	DEBRIS_OUT = 0.5,
	-- The casing leaves the port up and to the gun's right (the muzzle's space: -Z out of the barrel).
	CASING_DIRECTION = Vector3.new(0.8, 0.65, 0.2).Unit,
	CASING_SPEED_MIN = 9,
	CASING_SPEED_MAX = 13,
	-- A blast: drawn this far from the camera at most, lit this far, its light on this many times a muzzle's; it
	-- sits this far off a wall it hit, so the fireball is not half in it; its Ground burst goes on a floor at most
	-- this many radii under it.
	BLAST_RANGE = 400,
	BLAST_LIGHT_NEAR = 180,
	-- Its light goes out over this long, its reach growing by this share as it dies (VFX.md 68: a blink reads as a
	-- muzzle's, a light that spreads as it fades as a blast's).
	BLAST_LIGHT_SECONDS = 0.42,
	BLAST_LIGHT_SPREAD = 0.45,
	-- The floor's bricks leave this long after the flash, so they are seen coming out of it, not born under it.
	BLAST_BRICKS_DELAY = 0.07,
	BLAST_OFF_WALL = 0.8,
	BLAST_FLOOR_REACH = 0.5,
	-- The floor under a blast is looked for from this far over it, so one on the floor finds it.
	BLAST_FLOOR_LOOK_UP = 0.5,
	-- The floor's bricks a blast throws: out at these speeds, up at these.
	BLAST_DEBRIS_OUT_MIN = 8,
	BLAST_DEBRIS_OUT_MAX = 24,
	BLAST_DEBRIS_UP_MIN = 20,
	BLAST_DEBRIS_UP_MAX = 40,
	-- After its bounce a lob tumbles end over end at this many radians a second, instead of spinning on its line.
	LOB_TUMBLE = 22,
	-- Its bounce chips this share of a hit's bricks off the surface.
	LOB_BOUNCE_BRICKS = 0.5,
})

-- How many particles each layer throws a shot: a range, so no two shots are the same.
export type TLayerCounts = { [string]: NumberRange }
export type TLook = {
	-- The damage a bullet does that the templates are drawn for: a gun of this kit is drawn at its own (KitFor).
	Damage: number?,
	Light: Color3,
	-- Studs a second the bullet flies.
	Speed: number,
	-- The share of Speed a bullet may be faster or slower by, so a shotgun's pellets land over a few frames.
	SpeedJitter: number?,
	-- The muzzle's and the landing's lights reach this many times as far.
	LightScale: number?,
	-- Stud bricks a wall throws a hit, in its colour (3 without).
	Debris: NumberRange?,
	-- Where the casing leaves a gun whose Handle carries no `Port` attachment (buildGunTool puts the model's own
	-- there) and whose data names none (TGun.CasingPort), in the muzzle's space (+Z is back along the barrel).
	Port: Vector3?,
	-- The bullet turns about this axis of its own (Z is its flight) at this many radians a second; 0 flies straight.
	SpinAxis: Vector3,
	SpinSpeed: number,
	-- How long a bullet's streak runs behind it at most, studs between the pixels its trail drops, and radians a second
	-- its Orbit parts turn round its flight line (a bullet with no such parts ignores them).
	Length: number?,
	TrailEvery: number?,
	OrbitSpeed: number?,
	-- The gun model's own piece of this name flies too (a launcher's rocket), its front at the bullet's head and the
	-- kit's Bullet parts and trail behind it.
	BulletPiece: string?,
	-- The blast radius (TGun.SplashRadius) the Blast and Ground templates are drawn for: a gun's are drawn at its own.
	Radius: number?,
	-- Its layers at the muzzle, and at the gun's `Port` those of the kit's `Pan` (a flintlock's priming flashing in
	-- its lock, a launcher's back blast), named apart from the muzzle's.
	Muzzle: TLayerCounts,
	Impact: TLayerCounts,
	Hit: TLayerCounts,
	-- A kit that lands as a blast: its upright burst, and its burst on the floor under it.
	Blast: TLayerCounts?,
	Ground: TLayerCounts?,
	-- A lob's bounce (TGun.Lob), +Y off the surface it bounces on.
	Bounce: TLayerCounts?,
}

-- What each kit throws a shot; every other number is on its templates. The four kits are one a way of firing
-- (KitFor): the colour says how a gun fires, and every gun of a kit is drawn at its own bullet's damage against
-- `Damage`.
local LOOKS: { [string]: TLook } = {
	-- Single aimed shots, gold: two fat rings puffed down the shot, a ring on the wall.
	PistolFx = {
		Damage = 12,
		Port = Vector3.new(0.14, 0.11, 0.8),
		Light = Color3.fromRGB(255, 214, 20),
		Speed = 320,
		TrailEvery = 1.6,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			RingB = ONE,
			Pixels = NumberRange.new(4, 6),
			Shade = NumberRange.new(2, 3),
			Puffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Pixels = NumberRange.new(5, 7),
			Chips = NumberRange.new(2, 3),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(4, 5), Shade = NumberRange.new(1, 2) },
	},
	-- A stream, red: three rings in a row down the shot, a tight spray, a ring and its echo on the wall.
	RifleFx = {
		Damage = 43,
		Light = Color3.fromRGB(255, 62, 30),
		Speed = 420,
		TrailEvery = 2,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		Port = Vector3.new(0.1, 0.15, 1.7),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			RingB = ONE,
			RingC = ONE,
			Pixels = NumberRange.new(4, 5),
			Shade = NumberRange.new(1, 2),
			Puffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Echo = ONE,
			Pixels = NumberRange.new(6, 8),
			Chips = NumberRange.new(2, 3),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(4, 5), Shade = NumberRange.new(1, 2) },
	},
	TwinSmgsFx = {
		Damage = 16,
		Light = Color3.fromRGB(255, 196, 228),
		Speed = 420,
		TrailEvery = 2,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		Port = Vector3.new(0.1, 0.15, 1.7),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			RingB = ONE,
			RingC = ONE,
			Pixels = NumberRange.new(4, 5),
			Shade = NumberRange.new(1, 2),
			Puffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Echo = ONE,
			Pixels = NumberRange.new(6, 8),
			Chips = NumberRange.new(2, 3),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(4, 5), Shade = NumberRange.new(1, 2) },
	},
	TwinMinigunsFx = {
		Damage = 90,
		Light = Color3.fromRGB(255, 150, 40),
		Speed = 420,
		TrailEvery = 2,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		Port = Vector3.new(0.1, 0.15, 1.7),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			RingB = ONE,
			RingC = ONE,
			Pixels = NumberRange.new(4, 5),
			Shade = NumberRange.new(1, 2),
			Puffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Echo = ONE,
			Pixels = NumberRange.new(6, 8),
			Chips = NumberRange.new(2, 3),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(4, 5), Shade = NumberRange.new(1, 2) },
	},
	-- A line through the crowd, violet: gates left hanging along its line, the widest landing.
	SniperFx = {
		-- The starting sniper's when the kit was made (160): the Heavy Sniper's 240 is 1.14 times it, the Sniper's 95
		-- 0.84.
		Damage = 160,
		Light = Color3.fromRGB(178, 96, 255),
		Speed = 700,
		TrailEvery = 2.6,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		LightScale = 1.8,
		Debris = NumberRange.new(5, 6),
		Port = Vector3.new(0.1, 0.2, 1.9),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			GateA = ONE,
			GateB = ONE,
			GateC = ONE,
			GateD = ONE,
			Pixels = NumberRange.new(8, 11),
			Shade = NumberRange.new(4, 5),
			Puffs = NumberRange.new(3, 4),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Echo = ONE,
			Slab = ONE,
			LongBars = NumberRange.new(4, 5),
			DarkBars = NumberRange.new(2, 3),
			Pixels = NumberRange.new(10, 12),
			Chips = NumberRange.new(4, 6),
			Puffs = NumberRange.new(4, 5),
		},
		Hit = { Core = ONE, Frame = ONE, Slab = ONE, Pixels = NumberRange.new(6, 8), Shade = NumberRange.new(3, 4) },
	},
	-- A spread, pink: everything at the muzzle; a pellet's landing is a small pop, because eight land together.
	ShotgunFx = {
		Damage = 13,
		Light = Color3.fromRGB(255, 70, 150),
		Speed = 250,
		TrailEvery = 3,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		SpeedJitter = 0.18,
		LightScale = 1.6,
		Debris = NumberRange.new(0, 1),
		Port = Vector3.new(0.1, 0.15, 1.6),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			RingB = ONE,
			Pixels = NumberRange.new(11, 15),
			Shade = NumberRange.new(5, 7),
			Puffs = NumberRange.new(4, 6),
		},
		Impact = {
			Core = ONE,
			Frame = NumberRange.new(0, 1),
			Pixels = NumberRange.new(2, 2),
			Chips = NumberRange.new(0, 1),
			Puffs = NumberRange.new(0, 1),
		},
		Hit = { Core = ONE, Pixels = NumberRange.new(2, 2), Shade = NumberRange.new(0, 1) },
	},
	-- The Rocket Launcher's: a back blast out of the exhaust, the gun's own rocket flying on a flame with fire and smoke
	-- behind it, spinning as a real one does, and a blast where it ends with a ring on the floor out to its reach.
	RocketLauncherFx = {
		Damage = 490,
		Radius = 17.5,
		Light = Color3.fromRGB(255, 130, 30),
		-- The gun's own (TGun.ProjectileSpeed) is what it flies at.
		Speed = 140,
		TrailEvery = 0.7,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 9,
		LightScale = 2.6,
		Debris = NumberRange.new(9, 13),
		BulletPiece = "Rocket",
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			Pixels = NumberRange.new(6, 8),
			Shade = NumberRange.new(2, 3),
			Puffs = NumberRange.new(2, 3),
			BackCore = ONE,
			BackRing = ONE,
			BackFire = NumberRange.new(14, 18),
			BackSmoke = NumberRange.new(6, 8),
		},
		Impact = {},
		Hit = {},
		Blast = {
			Core = ONE,
			Bloom = ONE,
			LongBars = NumberRange.new(5, 6),
			DarkBars = NumberRange.new(3, 4),
			Afterglow = ONE,
			Rays = NumberRange.new(12, 16),
			Streaks = NumberRange.new(18, 24),
			Pops = NumberRange.new(6, 8),
			Glints = NumberRange.new(14, 18),
			Fireball = NumberRange.new(13, 17),
			FireShade = NumberRange.new(6, 8),
			Shell = NumberRange.new(12, 16),
			ShellShade = NumberRange.new(5, 6),
			Sparks = NumberRange.new(14, 20),
			Embers = NumberRange.new(8, 12),
			Smoke = NumberRange.new(8, 11),
		},
		Ground = {
			Under = ONE,
			Ring = ONE,
			Echo = ONE,
			Wash = ONE,
			Scorch = ONE,
			Pixels = NumberRange.new(14, 18),
			Chips = NumberRange.new(6, 8),
			Puffs = NumberRange.new(8, 11),
		},
	},
	-- The Grenade Launcher's: a soft thump of grey smoke and a gold ring out of the fat barrel, the grenade on its arc
	-- spinning nose first with a thin smoke line and sparks, a clink of sparks and the floor's dust where it bounces,
	-- and a blast quicker and flatter than the rocket's: a white-hot pop, a dome of fire pixels, shrapnel flung flat
	-- and far, a ring of dust rolling out along the floor to the blast's reach.
	GrenadeLauncherFx = {
		Damage = 205,
		Radius = 12,
		Light = Color3.fromRGB(255, 190, 60),
		Speed = 100,
		TrailEvery = 0.8,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 16,
		-- Its muzzle's light on the floor round the shooter read as a spill of yellow paint at 2.2.
		LightScale = 1.4,
		Debris = NumberRange.new(8, 11),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			Pixels = NumberRange.new(4, 6),
			Shade = NumberRange.new(2, 3),
			Puffs = NumberRange.new(4, 6),
		},
		Impact = {},
		Hit = {},
		Bounce = {
			Core = ONE,
			Frame = ONE,
			Sparks = NumberRange.new(14, 20),
			Pixels = NumberRange.new(4, 5),
			Chips = NumberRange.new(2, 3),
			Puffs = NumberRange.new(2, 3),
		},
		Blast = {
			Core = ONE,
			Bloom = ONE,
			LongBars = NumberRange.new(4, 5),
			DarkBars = NumberRange.new(2, 3),
			Afterglow = ONE,
			Rays = NumberRange.new(10, 13),
			Pops = NumberRange.new(4, 6),
			Glints = NumberRange.new(10, 13),
			Fireball = NumberRange.new(14, 18),
			FireShade = NumberRange.new(6, 8),
			Shrapnel = NumberRange.new(16, 22),
			ShrapnelShade = NumberRange.new(6, 8),
			Sparks = NumberRange.new(16, 22),
			Smoke = NumberRange.new(5, 7),
		},
		Ground = {
			Under = ONE,
			Ring = ONE,
			Echo = ONE,
			Wash = ONE,
			Scorch = ONE,
			Pixels = NumberRange.new(10, 13),
			Chips = NumberRange.new(4, 6),
			Puffs = NumberRange.new(14, 18),
		},
	},
	-- The Auto Shotgun's, a spread three times a second, so the shotgun's pink: a flash, two rings and a cone of pixels,
	-- the brake's blast fanning out of both sides, the red shell kicked out of the port with a puff; each pellet
	-- a small pop where it lands, with two sparks that drop off a wall.
	AutoShotgunFx = {
		Damage = 5,
		Light = Color3.fromRGB(255, 70, 150),
		Speed = 300,
		TrailEvery = 2.6,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		SpeedJitter = 0.16,
		LightScale = 1.2,
		Debris = NumberRange.new(0, 1),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			RingB = ONE,
			JetL = NumberRange.new(6, 8),
			JetR = NumberRange.new(6, 8),
			Pixels = NumberRange.new(8, 11),
			Shade = NumberRange.new(4, 5),
			Sparks = NumberRange.new(3, 5),
			Puffs = NumberRange.new(3, 4),
			PanPuffs = NumberRange.new(1, 2),
			PanSparks = NumberRange.new(2, 3),
		},
		Impact = {
			Core = ONE,
			Frame = NumberRange.new(0, 1),
			Sparks = NumberRange.new(1, 2),
			Pixels = NumberRange.new(2, 2),
			Chips = NumberRange.new(0, 1),
			Puffs = NumberRange.new(0, 1),
		},
		Hit = { Core = ONE, Pixels = NumberRange.new(2, 2), Shade = NumberRange.new(0, 1) },
	},
}

-- What a gun's data makes of its kit (KitFor).
type TGunLook = {
	Templates: string,
	Gun: TData.TGun,
	-- Its shot's own speed (TGun.ProjectileSpeed), over its kit's.
	Speed: number?,
	-- Its blast's radius over the one its kit is drawn for.
	BlastScale: number,
	-- Every template drawn this many times its size.
	Size: number,
	-- The share of shots that throw the layers past ALWAYS.
	Chance: number,
	IsShoving: boolean,
	Port: Vector3?,
	FlashOffset: Vector3?,
	CasingDelay: number,
	FlightSound: string?,
	BlastSound: string?,
	BounceSound: string?,
}

-- Emitters, the fewest and most each throws and the share of shots it throws them, in parallel arrays, so a burst is
-- a plain loop of Emit calls.
type TBurst = {
	Attachment: Attachment,
	Emitters: { ParticleEmitter },
	Least: { number },
	Most: { number },
	Chances: { number },
	Tinted: { ParticleEmitter },
	Darkened: { ParticleEmitter },
	Light: PointLight?,
}

-- Copies of one impact template, taken in turn, each drawn Scale times its size. An exempt pool's layers show every
-- time (PASS_COUNTS).
type TBurstPool = {
	Template: Attachment,
	Scale: number,
	Counts: TLayerCounts,
	IsExempt: boolean,
	HasLight: boolean,
	Slots: { TBurst },
	Next: number,
}

type TMuzzleRig = {
	Emitters: { ParticleEmitter },
	Least: { number },
	Most: { number },
	Chances: { number },
	Light: PointLight,
	IsClose: boolean,
	-- Where the casing leaves, in the muzzle's space, and the kit's casing at the gun's own scale.
	Port: Vector3,
	Casing: BasePart?,
	-- The muzzle, its smoke (Tune.WISP_*; nil for a kit with no Puffs to draw it from), and its stream so far.
	Muzzle: Attachment,
	Wisp: ParticleEmitter?,
	StreamFrom: number,
	LastShot: number,
}

-- The numbers of a bullet that are not on its templates (TLook's).
export type TBulletNumbers = { Length: number?, TrailEvery: number?, OrbitSpeed: number? }

-- What flies: a kit's `Bullet`, one Part, or a Folder of Parts each placed by its CFrame in the bullet's frame (-Z
-- ahead, the head at the origin), with an optional `Trail` Attachment whose emitters drop a pixel every TrailEvery
-- studs and an optional `Streak` (or the kit's own beside it). A part named Orbit... turns round the flight line.
type TBullet = {
	Pool: motorParts.TPool,
	Parts: { BasePart },
	Offsets: { CFrame },
	-- Studs each part sits behind the head: until the bullet has flown that far it waits at the muzzle.
	Behind: { number },
	IsOrbit: { boolean },
	OrbitSpeed: number,
	Streak: BasePart?,
	StreakLength: number,
	-- In name order, each for pixels dropped a step further behind the head (dropTrail).
	Trails: { ParticleEmitter },
	-- The trail's `Smoke...` emitters: each throws one at every drop, whatever its distance.
	Smokes: { ParticleEmitter },
	-- Studs behind the head the trail drops from: the length of a flying piece (a rocket's tail).
	TrailBack: number,
	TrailAt: Attachment?,
	-- The first emitter's longest life: a pixel dropped at the head lasts this long.
	TrailLife: number,
	TrailEvery: number,
}

-- A kit's templates, found once: looking one up by name is an engine call, and a shot needs eight.
type TKit = {
	Look: TLook,
	SpeedLeast: number,
	SpeedMost: number,
	LightScale: number,
	Size: number,
	Chance: number,
	BricksLeast: number,
	BricksMost: number,
	Port: Vector3,
	CasingDelay: number,
	FlashOffset: Vector3,
	Bullet: TBullet,
	Casing: BasePart?,
	-- The casing at each scale a gun is drawn at (its first-person copy's, its bullet's size), made once: a pool keeps
	-- its parts per template.
	ScaledCasings: { [number]: BasePart },
	Bricks: { BasePart },
	Muzzle: Attachment?,
	Pan: Attachment?,
	Impact: TBurstPool?,
	Hit: TBurstPool?,
	Pass: TBurstPool?,
	Shove: TBurstPool?,
	Blast: TBurstPool?,
	Ground: TBurstPool?,
	Bounce: TBurstPool?,
	BlastRadius: number,
	FlightSound: string?,
	BlastSound: string?,
	BounceSound: string?,
}

type TFlight = {
	Kit: TKit,
	Shape: TBullet,
	-- One a bullet part, in its order; nil once landed, or when the pool could not give them all.
	Movers: { motorParts.TMover }?,
	Streak: motorParts.TMover?,
	-- Studs down the line where the trail's next pixel drops; math.huge with no trail or too far to see.
	NextTrail: number,
	StreakWidth: number,
	-- The streak's length as last written to its mesh.
	Span: number,
	From: Vector3,
	Unit: Vector3,
	Facing: CFrame,
	Length: number,
	-- The way it leaves the muzzle when that is not down its line (the shooter's gun still swinging onto the aim:
	-- gunFx.Shot's `leave`), nil straight. It bends from there onto its line's end (pointAt).
	Leave: Vector3?,
	-- The way it comes in onto its end when that is not down its line (gunFx.Shot's `arrive`), nil along it.
	Arrive: Vector3?,
	Speed: number,
	Born: number,
	-- What it lands on, read when it gets there (gunFx.Shot's `wall`).
	Wall: RaycastResult?,
	IsBody: boolean,
	-- A boss it goes into: its light there (EnemyImpacts.EmitBossHit) as the tip passes BossAlong studs down the line,
	-- then nil.
	BossHit: EnemyImpacts.TBossHit?,
	BossAlong: number,
	-- Studs down the line where it goes on through a body, nearest first, and the next of them still to show.
	Passes: { number }?,
	NextPass: number,
	-- It lands on a body the shot shoves.
	IsShove: boolean,
	HasLanded: boolean,
	FloorParams: RaycastParams?,
	-- Its flight sound and the attachment it plays from, moved with the head until it lands.
	Voice: Sound?,
	VoiceAt: Attachment?,
	-- A lob's (Lob): its arc as drawn (out of the muzzle), where its head was last frame, and whether its bounce has
	-- been drawn.
	Path: GunsCore.TLobPath?,
	LastHead: Vector3,
	HasBounced: boolean,
}

local random = Random.new()
local flightParts = motorParts.NewPool("GunFxShots", Tune.FLIGHT_PARTS)
local pieces = thrownPieces.NewPool("GunFxBits", Tune.PIECE_PARTS)
pieces.Landed = thrownPieces.BrickLanded
local casings = thrownPieces.NewPool("GunFxCasings", Tune.CASING_PARTS)
casings.Landed = function(position: Vector3, bounces: number)
	local sound = if bounces == 1 then Tune.CASING_LAND_SOUND else Tune.CASING_BOUNCE_SOUND
	SoundsCore.PlayWorldRandom(Tune.CASING_SOUND_GROUP, sound, position)
end
-- Casings a bolt or a pump has still to throw, in no order: each kit waits its own time.
local dueCasings: { { At: number, Muzzle: Attachment } } = {}
local kits: { [string]: TKit } = {}
-- Each gun's own look by its kit's name, and that name by the gun's record (KitFor), worked out once.
local gunLooks: { [string]: TGunLook } = {}
local kitNames: { [TData.TGun]: string } = {}
-- A muzzle is one gun's, and a gun has one kit.
local rigs: { [Attachment]: TMuzzleRig } = {}
-- Muzzles firing a stream, and those smoking after one: since when, how hot (a share of WISP_RATE), puffs owed.
local streaming: { [TMuzzleRig]: boolean } = {}
local smoking: { [TMuzzleRig]: { From: number, Last: number, Heat: number, Owed: number } } = {}
local flights: { TFlight } = {}
-- Flight sounds of shots that landed, fading out: when the fade began, the Volume it began from and the throwaway
-- Attachment it plays on, which goes with it (a stopped Sound never ends).
local fadingVoices: { [Sound]: { At: number, Volume: number, Holder: Attachment } } = {}
local lightOffAt: { [PointLight]: number } = {}
-- Blast lights going out: when, from what brightness and reach.
local fadingLights: { [PointLight]: { From: number, Brightness: number, Range: number } } = {}
-- Blasts' floor bricks waiting for their beat.
local dueBricks: fxLater.TCalls = {}
local tints: { [number]: ColorSequence } = {}
local darkTints: { [number]: ColorSequence } = {}
local burstsThisFrame = 0
local warned: { [string]: boolean } = {}

-- The kit `gun` is drawn in, by how it fires: pellets are a spread (pink), a shot every STREAM_INTERVAL or faster a
-- stream (red) whatever it goes through, a bullet through LINE_PIERCE bodies a line (violet), the rest single shots
-- (gold). A special weapon draws its own once it has one: a gun raised past Uncommon before its kit is made keeps its
-- way's, never the plain tracers.
function gunFx.FamilyOf(gun: TData.TGun): string
	if gun.Rarity ~= "Common" and gun.Rarity ~= "Uncommon" then
		local own = `{gun.ModelName}Fx`
		if LOOKS[own] then return own end
	end
	if gun.Pellets > 1 then return "ShotgunFx" end
	if gun.FireInterval <= Tune.STREAM_INTERVAL and not gun.IsBeam then return "RifleFx" end
	if (gun.Pierce or 0) >= Tune.LINE_PIERCE then return "SniperFx" end
	return "PistolFx"
end

-- The kit name `gun` (in the look it is held in) is drawn by, for Muzzle and Shot: its family's templates at its
-- own size and fire rate.
function gunFx.KitFor(gun: TData.TGun): string
	local known = kitNames[gun]
	if known then return known end

	local name = if gun.Skin then `{gun.Name} ({gun.Skin})` else gun.Name
	kitNames[gun] = name
	local family = gunFx.FamilyOf(gun)
	local damage = gun.Damage / gun.Pellets
	local familyLook = LOOKS[family]
	local size = (damage / (if familyLook then familyLook.Damage or damage else damage)) ^ Tune.SIZE_POWER
	local radius = if familyLook then familyLook.Radius else nil
	gunLooks[name] = {
		Templates = family,
		Gun = gun,
		Speed = gun.ProjectileSpeed,
		BlastScale = if radius and gun.SplashRadius then gun.SplashRadius / radius else 1,
		Size = math.clamp(size, Tune.SIZE_MIN, Tune.SIZE_MAX),
		Chance = math.clamp(gun.FireInterval / Tune.FLICKER_INTERVAL, Tune.CHANCE_MIN, 1),
		IsShoving = (gun.Knockback or 0) > 0,
		Port = gun.CasingPort,
		FlashOffset = gun.FlashOffset,
		CasingDelay = if gun.CycleSound then Tune.CYCLE_SECONDS else 0,
		FlightSound = gun.FlightSound,
		BlastSound = gun.BlastSound,
		BounceSound = gun.BounceSound,
	}
	return name
end

local function partNamed(templates: Instance, name: string): BasePart?
	local child = templates:FindFirstChild(name)
	return if child and child:IsA("BasePart") then child else nil
end

local function attachmentNamed(templates: Instance, name: string): Attachment?
	local child = templates:FindFirstChild(name)
	return if child and child:IsA("Attachment") then child else nil
end

local function newPool(
	templates: Instance,
	name: string,
	counts: TLayerCounts?,
	isExempt: boolean,
	hasLight: boolean,
	scale: number
): TBurstPool?
	local template = attachmentNamed(templates, name)
	if not template or not counts then return nil end
	return {
		Template = template,
		Scale = scale,
		Counts = counts,
		IsExempt = isExempt,
		HasLight = hasLight,
		Slots = {},
		Next = 1,
	}
end

local function scaleSequence(sequence: NumberSequence, scale: number): NumberSequence
	local keys = table.create(#sequence.Keypoints)
	for i, key in sequence.Keypoints do
		keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * scale, key.Envelope * scale)
	end

	return NumberSequence.new(keys)
end

-- Every emitter under `attachment` drawn `scale` times as big, flying as far.
local function scaleEmitters(attachment: Attachment, scale: number)
	if scale == 1 then return end
	for _, emitter in attachment:GetChildren() do
		if not emitter:IsA("ParticleEmitter") then continue end
		emitter.Size = scaleSequence(emitter.Size, scale)
		emitter.Speed = NumberRange.new(emitter.Speed.Min * scale, emitter.Speed.Max * scale)
		emitter.Acceleration *= scale
	end
end

-- A bullet Folder's parts, streak and trail into `shape`, drawn `scale` times as big.
local function readParts(shape: TBullet, bullet: Instance, scale: number)
	local count = 0
	for _, child in bullet:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Streak" then
			shape.Streak = child
		elseif child:IsA("BasePart") then
			count += 1
			local part = child
			if scale ~= 1 then
				part = child:Clone()
				part.Size *= scale
			end
			local offset = child.CFrame.Rotation + child.CFrame.Position * scale
			shape.Parts[count] = part
			shape.Offsets[count] = offset
			shape.Behind[count] = math.max(offset.Position.Z, 0)
			shape.IsOrbit[count] = string.sub(child.Name, 1, 5) == "Orbit"
		elseif child:IsA("Attachment") and child.Name == "Trail" then
			-- One attachment a bullet shape, moved to each pixel's spot before an emitter throws it there.
			local at = child:Clone()
			scaleEmitters(at, scale)
			at.Parent = Workspace.Terrain
			shape.TrailAt = at
			local trails, smokes = shape.Trails, shape.Smokes
			for _, emitter in at:GetChildren() do
				if not emitter:IsA("ParticleEmitter") then continue end
				if string.sub(emitter.Name, 1, 5) == "Smoke" then
					smokes[#smokes + 1] = emitter
				else
					trails[#trails + 1] = emitter
				end
			end
			table.sort(trails, function(a, b)
				return a.Name < b.Name
			end)
			if trails[1] then shape.TrailLife = trails[1].Lifetime.Max end
		end
	end
end

local function readBullet(
	bullet: Instance?,
	streak: BasePart?,
	pool: motorParts.TPool,
	numbers: TBulletNumbers,
	scale: number
): TBullet
	local shape: TBullet = {
		Pool = pool,
		Parts = {},
		Offsets = {},
		Behind = {},
		IsOrbit = {},
		OrbitSpeed = numbers.OrbitSpeed or 0,
		Streak = streak,
		StreakLength = 0,
		Trails = {},
		Smokes = {},
		TrailBack = 0,
		TrailAt = nil,
		TrailLife = 0,
		TrailEvery = numbers.TrailEvery or math.huge,
	}
	if bullet and bullet:IsA("BasePart") then
		shape.Parts[1], shape.Offsets[1], shape.Behind[1], shape.IsOrbit[1] = bullet, CFrame.identity, 0, false
	elseif bullet then
		readParts(shape, bullet, scale)
	end
	-- With no streak the flight ends where the bullet lands.
	if shape.Streak then shape.StreakLength = numbers.Length or 0 end

	return shape
end

-- `gun`'s model's own piece `name` added to `shape` as its front: its mesh at the gun's Length, the model's -X (its
-- muzzle's way, Models.md section 20) along the flight, its front at the head, and every other part and the trail
-- moved back behind it. False when the model or the piece is not in the place.
local function addPiece(shape: TBullet, gun: TData.TGun, name: string): boolean
	local model = GunsCore.GetModel(gun)
	local frame = if model then model.PrimaryPart else nil
	local piece = if model then model:FindFirstChild(name) else nil
	local body = if piece and piece:IsA("Model") then piece.PrimaryPart else nil
	if not frame or not body then return false end

	-- The baked model's Frame spans the gun along X, and its meshes are unturned (build_rbxm.luau asserts it).
	local part = body:Clone()
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") then child:Destroy() end
	end
	part.Size *= gun.Length / frame.Size.X
	local length = part.Size.X
	for index, offset in shape.Offsets do
		shape.Offsets[index] = offset + Vector3.new(0, 0, length)
		shape.Behind[index] = 0
	end
	table.insert(shape.Parts, 1, part)
	table.insert(shape.Offsets, 1, CFrame.fromMatrix(Vector3.new(0, 0, length / 2), Vector3.zAxis, Vector3.yAxis))
	table.insert(shape.Behind, 1, 0)
	table.insert(shape.IsOrbit, 1, false)
	shape.TrailBack = length
	return true
end

-- The kit named `name`; nil (said once) while its templates or its look are missing. A miss is asked again next shot,
-- so templates that reach the client late are still found.
local function kitOf(name: string): TKit?
	local kit = kits[name]
	if kit then return kit end

	local gunLook = gunLooks[name]
	local lookName = if gunLook then gunLook.Templates else name
	local look = LOOKS[lookName]
	local templates = if look then Effects:FindFirstChild(lookName) else nil
	if not look or not templates then
		if not warned[name] then
			warned[name] = true
			warn(`[gunFx] no ReplicatedStorage.Effects.{name} or no look for it; this gun draws the plain tracers`)
		end
		return nil
	end

	local bricks = {}
	local debris = templates:FindFirstChild("Debris")
	if debris then
		for _, child in debris:GetChildren() do
			if child:IsA("BasePart") then bricks[#bricks + 1] = child end
		end
	end

	local jitter = look.SpeedJitter or 0
	local speed = (if gunLook then gunLook.Speed else nil) or look.Speed
	local size = if gunLook then gunLook.Size else 1
	local blastScale = size * (if gunLook then gunLook.BlastScale else 1)
	local chance = if gunLook then gunLook.Chance else 1
	-- Bricks follow the bullet's size and, like pixels, the fire rate's share.
	local debrisCount = look.Debris or DEFAULT_DEBRIS
	local brickShare = size * math.max(chance, Tune.PIXELS_SHARE_MIN)
	local bricksLeast = math.floor(debrisCount.Min * brickShare)
	local numbers = { Length = look.Length, TrailEvery = look.TrailEvery, OrbitSpeed = look.OrbitSpeed }
	local bullet = templates:FindFirstChild("Bullet")
	local built: TKit = {
		Look = look,
		SpeedLeast = speed * (1 - jitter),
		SpeedMost = speed * (1 + jitter),
		LightScale = (look.LightScale or 1) * size,
		Size = size,
		Chance = chance,
		BricksLeast = bricksLeast,
		BricksMost = math.max(math.round(debrisCount.Max * brickShare), bricksLeast),
		Port = (if gunLook then gunLook.Port else nil) or look.Port or DEFAULT_PORT,
		CasingDelay = if gunLook then gunLook.CasingDelay else 0,
		FlashOffset = (if gunLook then gunLook.FlashOffset else nil) or Vector3.zero,
		Bullet = readBullet(bullet, partNamed(templates, "Streak"), flightParts, numbers, size),
		Casing = partNamed(templates, "Casing"),
		ScaledCasings = {},
		Bricks = bricks,
		Muzzle = attachmentNamed(templates, "Muzzle"),
		Pan = attachmentNamed(templates, "Pan"),
		Impact = newPool(templates, "Impact", look.Impact, false, true, size),
		Hit = newPool(templates, "Hit", look.Hit, false, true, size),
		Pass = newPool(templates, "Pass", PASS_COUNTS, true, false, size),
		Shove = if gunLook and gunLook.IsShoving
			then newPool(templates, "Shove", SHOVE_COUNTS, true, false, size)
			else nil,
		Blast = newPool(templates, "Blast", look.Blast, false, true, blastScale),
		Ground = newPool(templates, "Ground", look.Ground, false, false, blastScale),
		Bounce = newPool(templates, "Bounce", look.Bounce, false, true, size),
		BlastRadius = (look.Radius or 0) * blastScale,
		FlightSound = if gunLook then gunLook.FlightSound else nil,
		BlastSound = if gunLook then gunLook.BlastSound else nil,
		BounceSound = if gunLook then gunLook.BounceSound else nil,
	}
	-- Its own piece, or the gun draws no rocket: a kit whose piece is missing is asked again next shot.
	local pieceName = look.BulletPiece
	if pieceName and not (gunLook and addPiece(built.Bullet, gunLook.Gun, pieceName)) then
		if not warned[name] then
			warned[name] = true
			warn(`[gunFx] no {pieceName} piece on {name}'s model; it draws the plain tracers`)
		end
		return nil
	end
	kits[name] = built
	return built
end

local function distanceFromCamera(at: Vector3): number
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
end

-- `surface`, lightened, as an emitter's Color. Kept by the colour's bytes: a Color3 used as a table key is its
-- identity, so two equal colours would be two keys and nothing would ever be found again.
local function tintOf(surface: Color3, isDark: boolean?): ColorSequence
	local key = math.round(surface.R * 255) * 65536 + math.round(surface.G * 255) * 256 + math.round(surface.B * 255)
	local cache = if isDark then darkTints else tints
	local sequence = cache[key]
	if not sequence then
		local color = if isDark then surface:Lerp(BLACK, Tune.CHIP_DARKEN) else surface:Lerp(WHITE, Tune.PUFF_LIGHTEN)
		sequence = ColorSequence.new(color)
		cache[key] = sequence
	end

	return sequence
end

-- A burst's layers that take the surface's colour, lightened and darkened.
local function tintBurst(burst: TBurst, surface: Color3)
	local tint = tintOf(surface)
	for _, emitter in burst.Tinted do
		emitter.Color = tint
	end
	if #burst.Darkened == 0 then return end
	local dark = tintOf(surface, true)
	for _, emitter in burst.Darkened do
		emitter.Color = dark
	end
end

-- Every emitter under `attachment` whose layer `counts` names, with the fewest and most it throws and the share of
-- shots it throws them. A gun firing at `chance` throws its layers past ALWAYS that share of its shots, and its pixels
-- on every one but fewer of them; an exempt burst's layers show every time.
local function collect(
	attachment: Attachment,
	counts: TLayerCounts,
	chance: number,
	isExempt: boolean,
	into: TBurst | TMuzzleRig
)
	local emitters, least, most, chances = into.Emitters, into.Least, into.Most, into.Chances
	local pixelShare = math.max(chance, Tune.PIXELS_SHARE_MIN)
	for _, child in attachment:GetChildren() do
		local name = child.Name
		local count = counts[name]
		if not count or not child:IsA("ParticleEmitter") then continue end
		local at = #emitters + 1
		emitters[at] = child
		if THINNED[name] then
			least[at] = math.round(count.Min * pixelShare)
			most[at] = math.max(math.round(count.Max * pixelShare), 1)
			chances[at] = 1
		else
			least[at] = count.Min
			most[at] = count.Max
			chances[at] = if isExempt or ALWAYS[name] then 1 else chance
		end
	end
end

local function emit(emitters: { ParticleEmitter }, least: { number }, most: { number }, chances: { number })
	for i, emitter in emitters do
		local chance = chances[i]
		if chance < 1 and random:NextNumber() >= chance then continue end
		local low, high = least[i], most[i]
		local count = if low == high then low else random:NextInteger(low, high)
		if count > 0 then fxBudget.Emit(emitter, count) end
	end
end

local function newLight(color: Color3, range: number, parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Name = "GunFxLight"
	light.Color = color
	-- At least 12 studs, so a small gun's light still fades wide (VFX.md 86).
	light.Range = math.max(range, 12)
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	return light
end

local function flashLight(light: PointLight, brightness: number, now: number, hold: number?)
	light.Brightness = brightness
	light.Enabled = true
	lightOffAt[light] = now + Tune.LIGHT_SECONDS * (hold or 1)
end

-- The kit's casing at `scale`.
local function casingAt(kit: TKit, scale: number): BasePart?
	local template = kit.Casing
	if not template or scale == 1 then return template end
	local scaled = kit.ScaledCasings[scale]
	if scaled then return scaled end

	scaled = template:Clone()
	scaled.Size *= scale
	kit.ScaledCasings[scale] = scaled
	return scaled
end

-- A muzzle's smoke after a stream: faint grey puffs drawn from the kit's own, rising and thinning off the barrel.
local function newWisp(muzzle: Attachment, template: Attachment, isClose: boolean): ParticleEmitter?
	local puffs = template:FindFirstChild("Puffs")
	if not puffs or not puffs:IsA("ParticleEmitter") then return nil end
	local wisp = puffs:Clone()
	wisp.Name = "Wisp"
	local scale = if isClose then Tune.CLOSE_SCALE * 2 else 1
	wisp.Color = ColorSequence.new(Color3.fromRGB(236, 234, 230))
	wisp.LightEmission = 0
	wisp.LightInfluence = 0.6
	wisp.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	wisp.Size = NumberSequence.new(0.25 * scale, 1.5 * scale)
	wisp.Lifetime = NumberRange.new(1.2, 1.9)
	wisp.Speed = NumberRange.new(0.3 * scale, 0.9 * scale)
	wisp.SpreadAngle = Vector2.new(25, 25)
	wisp.Acceleration = Vector3.new(0, 1.4 * scale, 0)
	wisp.Drag = 1
	wisp.RotSpeed = NumberRange.new(-20, 20)
	wisp.Rotation = NumberRange.new(0, 360)
	wisp.EmissionDirection = Enum.NormalId.Top
	wisp.Rate = 0
	wisp.Enabled = false
	wisp.Parent = muzzle
	return wisp
end

-- The kit's Muzzle attachment cloned onto the gun beside `muzzle`, built once a muzzle.
local function buildRig(muzzle: Attachment, template: Attachment, kit: TKit, isClose: boolean): TMuzzleRig
	-- A first-person copy is the gun scaled down (ViewmodelController's hold), and a held Tool is a Model at 1: the
	-- offsets on the look are in the gun's own studs.
	local holder = muzzle:FindFirstAncestorWhichIsA("Model")
	local gunScale = if holder then holder:GetScale() else 1
	local copy = template:Clone()
	copy.CFrame = muzzle.CFrame * CFrame.new(kit.FlashOffset * gunScale) * template.CFrame
	scaleEmitters(copy, if isClose then kit.Size * Tune.CLOSE_SCALE else kit.Size)
	copy.Parent = muzzle.Parent

	-- The gun's own port, already at its scale: both attachments are the Handle's.
	local port = if muzzle.Parent then muzzle.Parent:FindFirstChild("Port") else nil
	local rig: TMuzzleRig = {
		Emitters = {},
		Least = {},
		Most = {},
		Chances = {},
		Light = newLight(kit.Look.Light, Tune.LIGHT_RANGE * kit.LightScale, muzzle),
		IsClose = isClose,
		Port = if port and port:IsA("Attachment")
			then muzzle.CFrame:PointToObjectSpace(port.Position)
			else kit.Port * gunScale,
		Casing = casingAt(kit, gunScale * kit.Size),
		Muzzle = muzzle,
		Wisp = newWisp(muzzle, template, isClose),
		StreamFrom = -math.huge,
		LastShot = -math.huge,
	}
	collect(copy, kit.Look.Muzzle, kit.Chance, false, rig)

	-- A kit's Pan flashes at the gun's own port (a flintlock's lock), upright in the gun's frame.
	local panTemplate = kit.Pan
	if panTemplate and port and port:IsA("Attachment") then
		local pan = panTemplate:Clone()
		pan.CFrame = muzzle.CFrame.Rotation + port.Position
		scaleEmitters(pan, if isClose then kit.Size * Tune.CLOSE_SCALE else kit.Size)
		pan.Parent = muzzle.Parent
		collect(pan, kit.Look.Muzzle, kit.Chance, false, rig)
	end

	return rig
end

local function ejectCasing(muzzle: Attachment, rig: TMuzzleRig)
	local template = rig.Casing
	if not template then return end
	local frame = muzzle.WorldCFrame
	local position = frame * rig.Port
	if thrownPieces.Allowed(casings, 1, distanceFromCamera(position)) == 0 then return end

	local out = Tune.CASING_DIRECTION
	-- A left hand's gun throws it to the left.
	if rig.Port.X < 0 then out = Vector3.new(-out.X, out.Y, out.Z) end
	local velocity = frame:VectorToWorldSpace(out) * random:NextNumber(Tune.CASING_SPEED_MIN, Tune.CASING_SPEED_MAX)
	thrownPieces.Throw(casings, template, nil, position, velocity, thrownPieces.FloorUnder(position, gunFx.FloorParams))
end

-- A muzzle that is gone has no rig: its casing is dropped.
local function ejectDueCasings(now: number)
	for index = #dueCasings, 1, -1 do
		local due = dueCasings[index]
		if due.At > now then continue end
		dueCasings[index] = dueCasings[#dueCasings]
		dueCasings[#dueCasings] = nil
		local rig = rigs[due.Muzzle]
		if rig then ejectCasing(due.Muzzle, rig) end
	end
end

-- The flash, light and casing of one shot out of `muzzle` (no casing when `hasCasing` is false: a revolver keeps
-- its own). False when the kit's templates are not in the place.
function gunFx.Muzzle(kitName: string, muzzle: Attachment, isClose: boolean, hasCasing: boolean?): boolean
	local kit = kitOf(kitName)
	local template = if kit then kit.Muzzle else nil
	if not kit or not template then return false end

	local rig = rigs[muzzle]
	if not rig then
		rig = buildRig(muzzle, template, kit, isClose)
		rigs[muzzle] = rig
		muzzle.Destroying:Once(function()
			rigs[muzzle] = nil
		end)
	end

	local now = os.clock()
	emit(rig.Emitters, rig.Least, rig.Most, rig.Chances)
	flashLight(rig.Light, if rig.IsClose then Tune.LIGHT_BRIGHTNESS_CLOSE else Tune.LIGHT_BRIGHTNESS, now)
	if now - rig.LastShot > Tune.WISP_GAP then rig.StreamFrom = now end
	rig.LastShot = now
	smoking[rig] = nil
	if rig.Wisp then streaming[rig] = true end

	if hasCasing == false then return true end
	if kit.CasingDelay > 0 then
		dueCasings[#dueCasings + 1] = { At = now + kit.CasingDelay, Muzzle = muzzle }
	else
		ejectCasing(muzzle, rig)
	end

	return true
end

local function newBurst(pool: TBurstPool, kit: TKit): TBurst
	local copy = pool.Template:Clone()
	scaleEmitters(copy, pool.Scale)
	local burst: TBurst = {
		Attachment = copy,
		Emitters = {},
		Least = {},
		Most = {},
		Chances = {},
		Tinted = {},
		Darkened = {},
		Light = if pool.HasLight then newLight(kit.Look.Light, Tune.IMPACT_LIGHT_RANGE * kit.LightScale, copy) else nil,
	}
	collect(copy, pool.Counts, kit.Chance, pool.IsExempt, burst)
	for _, emitter in burst.Emitters do
		if TINTED[emitter.Name] then
			burst.Tinted[#burst.Tinted + 1] = emitter
		elseif emitter.Name == DARKENED then
			burst.Darkened[#burst.Darkened + 1] = emitter
		end
	end

	burstHost.Adopt(copy)
	return burst
end

-- The pool's next copy in turn, made on its first use.
local function takeBurst(pool: TBurstPool, kit: TKit): TBurst
	local slot = pool.Next
	pool.Next = slot % Tune.BURST_SLOTS + 1
	local burst = pool.Slots[slot]
	if not burst then
		burst = newBurst(pool, kit)
		pool.Slots[slot] = burst
	end

	return burst
end

-- A burst's frame: +Y on `up`, the way its layers throw.
local function facing(position: Vector3, up: Vector3): CFrame
	local side = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local right = side:Cross(up).Unit
	return CFrame.fromMatrix(position, right, up)
end

-- `count` of `bricks`, in `color`, thrown out along `out` from `at`.
local function scatter(
	bricks: { BasePart },
	count: number,
	color: Color3,
	at: Vector3,
	out: Vector3,
	params: RaycastParams?
)
	if count == 0 or #bricks == 0 then return end

	local from = at + out * Tune.DEBRIS_OUT
	local floor = thrownPieces.FloorUnder(from, params)
	for _ = 1, count do
		local side = random:NextUnitVector()
		side -= out * side:Dot(out)
		local velocity = out * random:NextNumber(Tune.DEBRIS_SPEED_MIN, Tune.DEBRIS_SPEED_MAX)
			+ side * random:NextNumber(0, Tune.DEBRIS_SCATTER)
			+ Vector3.yAxis * Tune.DEBRIS_LIFT
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], color, from, velocity, floor)
	end
end

-- What a ray hit, as a colour: a part's own, or a terrain material's.
local function surfaceColor(result: RaycastResult): Color3
	local hit = result.Instance
	if hit:IsA("Terrain") then return hit:GetMaterialColor(result.Material) end
	return if hit:IsA("BasePart") then hit.Color else DEFAULT_SURFACE
end

-- A burst of `pool` at `at` with +Y along the shot (`unit`): where the bullet goes on through a body, or the way a
-- body it lands in is shoved. Held to the frame's bursts like a landing.
local function burstAlong(pool: TBurstPool?, kit: TKit, at: Vector3, unit: Vector3)
	if not pool or burstsThisFrame >= Tune.MAX_BURSTS_PER_FRAME then return end
	if distanceFromCamera(at) > Tune.BURST_RANGE then return end

	burstsThisFrame += 1
	local burst = takeBurst(pool, kit)
	burstHost.Place(burst.Attachment, facing(at, unit))
	emit(burst.Emitters, burst.Least, burst.Most, burst.Chances)
end

-- A blast's floor bricks, in the floor's `color`, thrown up and out from `at` all round.
local function scatterUp(bricks: { BasePart }, count: number, color: Color3, at: Vector3, floor: number)
	if count == 0 or #bricks == 0 then return end
	for _ = 1, count do
		local angle = random:NextNumber(0, 2 * math.pi)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local velocity = out * random:NextNumber(Tune.BLAST_DEBRIS_OUT_MIN, Tune.BLAST_DEBRIS_OUT_MAX)
			+ Vector3.yAxis * random:NextNumber(Tune.BLAST_DEBRIS_UP_MIN, Tune.BLAST_DEBRIS_UP_MAX)
		thrownPieces.Throw(pieces, bricks[random:NextInteger(1, #bricks)], color, at + out, velocity, floor)
	end
end

-- Where a kit with a Blast lands, whatever it ended on: the upright burst a little off the wall it hit, its Ground
-- burst on the floor under it (tinted the floor's colour, with its bricks), a long light, and its sound.
local function landBlast(kit: TKit, at: Vector3, wall: RaycastResult?, floorParams: RaycastParams?, now: number)
	if wall then
		at += wall.Normal * Tune.BLAST_OFF_WALL
	end
	blasts.Add(at, kit.BlastRadius)
	local onBlast = gunFx.OnBlast
	if onBlast then onBlast(at, kit.BlastRadius) end
	-- Not held to the bursts' budget or range, as a miss's impact: a blast too far to draw still carries to its Max.
	local blastSound = kit.BlastSound
	if blastSound then SoundsCore.PlayWorldNamed(Tune.GUN_SOUND_GROUP, blastSound, at) end
	local distance = distanceFromCamera(at)
	if burstsThisFrame >= Tune.MAX_BURSTS_PER_FRAME or distance > Tune.BLAST_RANGE then return end

	burstsThisFrame += 1
	local blast = takeBurst(kit.Blast :: TBurstPool, kit)
	burstHost.Place(blast.Attachment, CFrame.new(at))
	emit(blast.Emitters, blast.Least, blast.Most, blast.Chances)
	local light = blast.Light
	if light and distance <= Tune.BLAST_LIGHT_NEAR then
		local fading = fadingLights[light]
		local range = if fading then fading.Range else light.Range
		lightOffAt[light] = nil
		light.Enabled = true
		fadingLights[light] = { From = now, Brightness = Tune.IMPACT_LIGHT_BRIGHTNESS, Range = range }
	end

	local reach = kit.BlastRadius * Tune.BLAST_FLOOR_REACH
	local lookUp = Tune.BLAST_FLOOR_LOOK_UP
	local floor = sightCast(at + Vector3.yAxis * lookUp, Vector3.new(0, -(reach + lookUp), 0), floorParams)
	local ground = kit.Ground
	if not floor or not ground then return end
	local surface = surfaceColor(floor)
	local burst = takeBurst(ground, kit)
	burstHost.Place(burst.Attachment, facing(floor.Position, floor.Normal))
	tintBurst(burst, surface)
	emit(burst.Emitters, burst.Least, burst.Most, burst.Chances)

	local wanted = random:NextInteger(kit.BricksLeast, kit.BricksMost)
	local count = thrownPieces.Allowed(pieces, wanted, distance)
	if count > 0 then
		local position = floor.Position
		fxLater.Add(dueBricks, now + Tune.BLAST_BRICKS_DELAY, function()
			scatterUp(kit.Bricks, count, surface, position, position.Y)
		end)
	end
end

-- Blast lights dimming and spreading, and blasts' bricks whose beat has come.
local function stepBlasts(now: number)
	for light, fading in fadingLights do
		local share = (now - fading.From) / Tune.BLAST_LIGHT_SECONDS
		if share >= 1 then
			light.Enabled = false
			light.Range = fading.Range
			fadingLights[light] = nil
			continue
		end
		local left = 1 - share
		light.Brightness = fading.Brightness * left * left
		light.Range = fading.Range * (1 + Tune.BLAST_LIGHT_SPREAD * share)
	end

	fxLater.Step(dueBricks, now)
end

local function land(flight: TFlight, now: number)
	local kit = flight.Kit
	if kit.Blast then
		landBlast(kit, flight.From + flight.Unit * flight.Length, flight.Wall, flight.FloorParams, now)
		return
	end

	local at = flight.From + flight.Unit * flight.Length
	local wall = flight.Wall
	-- The sound is not held to the bursts' budget: a frame past its eighth burst still hears its misses, and
	-- SoundsCore merges the ones on one frame.
	if wall then
		local sound = Tune.IMPACT_SOUNDS[wall.Material] or Tune.IMPACT_SOUND
		SoundsCore.PlayWorldRandom(Tune.IMPACT_SOUND_GROUP, sound, at)
	end

	if burstsThisFrame >= Tune.MAX_BURSTS_PER_FRAME then return end
	local isBody = flight.IsBody
	local pool = if isBody then kit.Hit else kit.Impact
	local out = if isBody then -flight.Unit elseif wall then wall.Normal else nil
	if not pool or not out then return end
	local distance = distanceFromCamera(at)
	if distance > Tune.BURST_RANGE then return end

	burstsThisFrame += 1
	local burst = takeBurst(pool, kit)
	burstHost.Place(burst.Attachment, facing(at, out))
	-- Read here, not when fired: only a burst that draws needs the wall's colour.
	local surface = if wall then surfaceColor(wall) else nil
	if surface then tintBurst(burst, surface) end
	emit(burst.Emitters, burst.Least, burst.Most, burst.Chances)
	local light = burst.Light
	if light and distance <= Tune.IMPACT_LIGHT_NEAR then flashLight(light, Tune.IMPACT_LIGHT_BRIGHTNESS, now) end
	if isBody and flight.IsShove then burstAlong(kit.Shove, kit, at, flight.Unit) end
	if not surface then return end

	local wanted = random:NextInteger(kit.BricksLeast, kit.BricksMost)
	local count = thrownPieces.Allowed(pieces, wanted, distance)
	scatter(kit.Bricks, count, surface, at, out, flight.FloorParams)
end

-- Every part of `shape` from the pool, or none: a bullet missing a piece reads as a different bullet.
local function takeMovers(shape: TBullet): { motorParts.TMover }?
	local parts = shape.Parts
	if #parts == 0 then return nil end

	local pool = shape.Pool
	local movers = table.create(#parts)
	for i, part in parts do
		local mover = motorParts.Take(pool, part)
		if not mover then
			for _, taken in movers do
				motorParts.Release(pool, taken)
			end
			return nil
		end
		movers[i] = mover
	end

	return movers
end

-- Bullets and lobs still on their way (the debug readout's): a landed one's streak closing is no longer in flight.
function gunFx.Flying(): number
	local count = 0
	for _, flight in flights do
		if not flight.HasLanded then
			count += 1
		end
	end
	return count
end

-- One bullet from `from` to `to`: its parts and streak, a ring at each of `passes` (where it goes on through a body,
-- nearest first) as it gets there, and when it lands, an impact on `wall` (the ray's result on the arena; nil when it
-- ends on a body or at the end of its range), a burst on a body (and a boss's own light for `bossHit`, and the shove
-- for `isShove`), or nothing. `leave`, when given, is the way it leaves the muzzle, bending from there onto `to`, and
-- `arrive` the way it comes in onto `to` (a shot round what is in its way: WeaponController's aim magnets).
-- False when the kit's templates are not in the place. A hot path: no options table.
function gunFx.Shot(
	kitName: string,
	from: Vector3,
	to: Vector3,
	wall: RaycastResult?,
	isBody: boolean,
	isClose: boolean,
	bossHit: EnemyImpacts.TBossHit?,
	passes: { Vector3 }?,
	isShove: boolean?,
	leave: Vector3?,
	arrive: Vector3?
): boolean
	local kit = kitOf(kitName)
	if not kit then return false end

	local whole = to - from
	if isClose and whole.Magnitude > Tune.CLOSE_SKIP + 0.5 then
		from += whole.Unit * Tune.CLOSE_SKIP
	end
	local offset = to - from
	local length = offset.Magnitude
	if length < 0.05 then return true end

	local shape = kit.Bullet
	local streak = if shape.Streak then motorParts.Take(shape.Pool, shape.Streak) else nil
	local unit = offset / length
	local hasTrail = shape.TrailLife > 0 and distanceFromCamera(from) <= Tune.BURST_RANGE
	local along: { number }? = nil
	if passes and kit.Pass and #passes > 0 then
		local distances = table.create(#passes)
		for i, point in passes do
			distances[i] = (point - from):Dot(unit) + Tune.PASS_DEPTH
		end
		along = distances
	end
	local voice: Sound? = nil
	local flightSound = kit.FlightSound
	if flightSound then
		local _, started = SoundsCore.PlayWorldNamed(Tune.GUN_SOUND_GROUP, flightSound, from)
		voice = started
	end
	flights[#flights + 1] = {
		Kit = kit,
		Shape = shape,
		Movers = takeMovers(shape),
		Streak = streak,
		NextTrail = if hasTrail then Tune.TRAIL_START else math.huge,
		StreakWidth = if streak then streak.Width * (if isClose then Tune.CLOSE_WIDTH else 1) else 0,
		Span = 0,
		From = from,
		Unit = unit,
		Facing = CFrame.lookAt(Vector3.zero, unit),
		Length = length,
		Leave = leave,
		Arrive = arrive,
		Speed = random:NextNumber(kit.SpeedLeast, kit.SpeedMost),
		Born = os.clock() - LEAD,
		Wall = wall,
		IsBody = isBody,
		BossHit = bossHit,
		-- Capped: a bullet stopping in the boss goes in where it lands, and rounding must not put that past the landing.
		BossAlong = if bossHit then math.min((bossHit.At - from):Dot(unit), length) else 0,
		Passes = along,
		NextPass = 1,
		IsShove = isShove == true,
		HasLanded = false,
		FloorParams = gunFx.FloorParams,
		Voice = voice,
		-- PlayWorldNamed plays it on a throwaway Attachment of its own.
		VoiceAt = if voice then voice.Parent :: Attachment else nil,
		Path = nil,
		LastHead = from,
		HasBounced = false,
	}
	return true
end

-- A lobbed shot (TGun.Lob) out of a muzzle at `from`, on `path` (GunsCore.Lob, traced from the head as the server
-- traces it): the kit's bullet flies out of the muzzle, spinning on its line, onto the same first stop at the same
-- moment, throws the kit's `Bounce` where it bounces and tumbles on, and blows (the kit's blast) where the arc ends, on
-- its beat. False when the kit's templates are not in the place.
function gunFx.Lob(kitName: string, from: Vector3, path: GunsCore.TLobPath, isClose: boolean): boolean
	local kit = kitOf(kitName)
	if not kit then return false end

	-- The head's first leg drawn from the muzzle instead: the same fall onto the same point in the same time, so it
	-- leaves the gun's tip and lands where the server deals it. Blending from the muzzle onto the head's arc slid the
	-- grenade off the barrel's line.
	local headLeg = path.Legs[1]
	local seconds = headLeg.Seconds
	local first = headLeg
	if seconds > 1e-3 then
		local stop = GunsCore.LobPoint(headLeg, path.Gravity, seconds)
		first = {
			From = from,
			Velocity = (stop - from) / seconds + Vector3.yAxis * (0.5 * path.Gravity * seconds),
			Start = 0,
			Seconds = seconds,
		}
	end
	local drawn = table.clone(path)
	drawn.Legs = { first, path.Legs[2] }

	local shape = kit.Bullet
	local hasTrail = shape.TrailLife > 0 and distanceFromCamera(from) <= Tune.BURST_RANGE
	-- First person starts it CLOSE_SKIP studs out, as a bullet.
	local skip = if isClose then Tune.CLOSE_SKIP / math.max(first.Velocity.Magnitude, 1) else 0
	local voice: Sound? = nil
	local flightSound = kit.FlightSound
	if flightSound then
		local _, started = SoundsCore.PlayWorldNamed(Tune.GUN_SOUND_GROUP, flightSound, from)
		voice = started
	end
	flights[#flights + 1] = {
		Kit = kit,
		Shape = shape,
		Movers = takeMovers(shape),
		Streak = nil,
		NextTrail = if hasTrail then Tune.TRAIL_START else math.huge,
		StreakWidth = 0,
		Span = 0,
		From = from,
		Unit = Vector3.zero,
		Facing = CFrame.identity,
		Length = 0,
		Leave = nil,
		Speed = first.Velocity.Magnitude,
		Born = os.clock() - LEAD - math.min(skip, path.Seconds),
		Wall = nil,
		IsBody = false,
		BossHit = nil,
		BossAlong = 0,
		Passes = nil,
		NextPass = 1,
		IsShove = false,
		HasLanded = false,
		FloorParams = gunFx.FloorParams,
		Voice = voice,
		VoiceAt = if voice then voice.Parent :: Attachment else nil,
		Path = drawn,
		LastHead = from,
		HasBounced = false,
	}
	return true
end

-- Where a flight is `distance` studs down its line: on it, or, bent, on the curve the laser draws (a cubic leaving
-- along Leave and coming in along Arrive, or along the line), the distance taken as that share of the way.
local function pointAt(flight: TFlight, distance: number): Vector3
	local leave, arrive = flight.Leave, flight.Arrive
	if not leave and not arrive then return flight.From + flight.Unit * distance end
	local unit, length = flight.Unit, flight.Length
	local t = math.clamp(distance / length, 0, 1)
	local u = 1 - t
	local out = leave or unit
	if not arrive then return flight.From + out * (length * t * u * u) + unit * (length * t * t * (2 * u + t)) end
	return flight.From + (out * (t * u * u) + unit * (t * t * (3 * u + t)) - arrive * (u * t * t)) * length
end

-- The way a flight goes `distance` studs down its line (pointAt's tangent, a unit).
local function wayAt(flight: TFlight, distance: number): Vector3
	local leave, arrive = flight.Leave, flight.Arrive
	if not leave and not arrive then return flight.Unit end
	local unit = flight.Unit
	local t = math.clamp(distance / flight.Length, 0, 1)
	local out = leave or unit
	if not arrive then return (out * ((1 - t) * (1 - 3 * t)) + unit * (t * (4 - 3 * t))).Unit end
	return (out * ((1 - t) * (1 - 3 * t)) + unit * (6 * t * (1 - t)) - arrive * (t * (2 - 3 * t))).Unit
end

-- The trail's pixels the bullet has passed since last frame, each left where it dropped.
local function dropTrail(flight: TFlight, shape: TBullet, head: number)
	head -= shape.TrailBack
	local nextAt = flight.NextTrail
	if nextAt > head then return end
	local trails, at = shape.Trails, shape.TrailAt
	local count = #trails
	if count == 0 or not at then return end

	-- A frame drops several pixels at once, all born the same age, so a trail that shrank only with age would taper
	-- in steps. A pixel dropped further behind the head goes to an emitter that starts it as small and lives as
	-- little as one dropped that much earlier would: the taper is by distance, like the Train's squares.
	local every = shape.TrailEvery
	local perStud = count / (flight.Speed * shape.TrailLife)
	local smokes = shape.Smokes
	while nextAt <= head do
		local point = pointAt(flight, nextAt)
		at.Position = point
		fxBudget.Emit(trails[math.min(math.floor((head - nextAt) * perStud) + 1, count)], 1, point)
		for _, smoke in smokes do
			fxBudget.Emit(smoke, 1, point)
		end
		nextAt += every
	end
	flight.NextTrail = nextAt
end

-- Where a lob on `path` is `age` seconds after the shot, how fast it goes, and which leg it is on.
local function lobAt(path: GunsCore.TLobPath, age: number): (Vector3, Vector3, number)
	local legs = path.Legs
	local second = legs[2]
	local legIndex = if second and age >= second.Start then 2 else 1
	local leg = legs[legIndex]
	local t = math.clamp(age - leg.Start, 0, leg.Seconds)
	local gravity = path.Gravity
	return GunsCore.LobPoint(leg, gravity, t), leg.Velocity - Vector3.yAxis * gravity * t, legIndex
end

-- A lob's trail: the pixels it passed since last frame, dropped along the chord from `last` to `head`, each further
-- back the smaller (dropTrail's taper, at the lob's speed now).
local function dropLobTrail(flight: TFlight, shape: TBullet, last: Vector3, head: Vector3, speed: number)
	local trails, at = shape.Trails, shape.TrailAt
	local count = #trails
	local chord = head - last
	local length = chord.Magnitude
	if count == 0 or not at or flight.NextTrail == math.huge or length < 1e-3 then return end

	local unit = chord / length
	local perStud = count / (math.max(speed, 1) * shape.TrailLife)
	local smokes = shape.Smokes
	local nextAt = flight.NextTrail
	while nextAt <= length do
		local point = last + unit * nextAt
		at.Position = point
		fxBudget.Emit(trails[math.min(math.floor((length - nextAt) * perStud) + 1, count)], 1, point)
		for _, smoke in smokes do
			fxBudget.Emit(smoke, 1, point)
		end
		nextAt += shape.TrailEvery
	end
	flight.NextTrail = nextAt - length
end

-- A lob's bounce: the kit's `Bounce` off the surface, in its colour, a light, a few of its bricks, the surface's own
-- impact sound and the gun's BounceSound over it.
local function bounceLob(flight: TFlight, kit: TKit, path: GunsCore.TLobPath, now: number)
	local at, surface = path.BounceAt, path.BounceSurface
	if not at or not surface then return end
	local sound = Tune.IMPACT_SOUNDS[surface.Material] or Tune.IMPACT_SOUND
	SoundsCore.PlayWorldRandom(Tune.IMPACT_SOUND_GROUP, sound, at)
	local bounceSound = kit.BounceSound
	if bounceSound then SoundsCore.PlayWorldNamed(Tune.GUN_SOUND_GROUP, bounceSound, at) end
	local pool = kit.Bounce
	local distance = distanceFromCamera(at)
	if not pool or burstsThisFrame >= Tune.MAX_BURSTS_PER_FRAME or distance > Tune.BURST_RANGE then return end

	burstsThisFrame += 1
	local burst = takeBurst(pool, kit)
	burstHost.Place(burst.Attachment, facing(at, surface.Normal))
	local color = surfaceColor(surface)
	tintBurst(burst, color)
	emit(burst.Emitters, burst.Least, burst.Most, burst.Chances)
	local light = burst.Light
	if light and distance <= Tune.IMPACT_LIGHT_NEAR then flashLight(light, Tune.IMPACT_LIGHT_BRIGHTNESS, now) end

	local wanted = math.round(random:NextInteger(kit.BricksLeast, kit.BricksMost) * Tune.LOB_BOUNCE_BRICKS)
	scatter(kit.Bricks, thrownPieces.Allowed(pieces, wanted, distance), color, at, surface.Normal, flight.FloorParams)
end

-- A flight that got there: its parts back to the pool and its sound fading out.
local function release(flight: TFlight, now: number)
	local movers = flight.Movers
	if movers then
		for _, mover in movers do
			motorParts.Release(flight.Shape.Pool, mover)
		end
		flight.Movers = nil
	end
	local voice, voiceAt = flight.Voice, flight.VoiceAt
	if voice and voiceAt then
		fadingVoices[voice] = { At = now, Volume = voice.Volume, Holder = voiceAt }
		flight.Voice = nil
		flight.VoiceAt = nil
	end
end

-- One frame of a lob (gunFx.Lob): on its arc, nose first and spinning, tumbling after the bounce; its blast when the
-- arc ends. False once it has blown (the caller drops it).
local function stepLob(flight: TFlight, path: GunsCore.TLobPath, now: number): boolean
	local kit, shape = flight.Kit, flight.Shape
	local age = now - flight.Born
	local head, velocity, legIndex = lobAt(path, age)
	local speed = velocity.Magnitude
	dropLobTrail(flight, shape, flight.LastHead, head, speed)
	flight.LastHead = head
	local voiceAt = flight.VoiceAt
	if voiceAt then voiceAt.WorldPosition = head end
	if legIndex == 2 and not flight.HasBounced then
		flight.HasBounced = true
		bounceLob(flight, kit, path, now)
	end

	if age >= path.Seconds then
		release(flight, now)
		if kit.Blast then landBlast(kit, path.At, path.Surface, flight.FloorParams, now) end
		return false
	end

	local movers = flight.Movers
	if not movers then return true end
	local look = kit.Look
	local ahead = if speed > 1e-3 then CFrame.lookAt(Vector3.zero, velocity / speed) else flight.Facing
	flight.Facing = ahead
	local turn = if flight.HasBounced
		then CFrame.fromAxisAngle(Vector3.xAxis, (age - path.BounceTime) * Tune.LOB_TUMBLE)
		else CFrame.fromAxisAngle(look.SpinAxis, age * look.SpinSpeed)
	local facingNow = ahead * turn
	local offsets = shape.Offsets
	for i, mover in movers do
		mover.Joint.Transform = facingNow * offsets[i] + head
	end
	return true
end

-- The bullet goes to where it lands and the streak runs on into that point, so it closes rather than vanishing.
local function stepFlights(now: number)
	for index = #flights, 1, -1 do
		local flight = flights[index]
		local path = flight.Path
		if path then
			if stepLob(flight, path, now) then continue end
			flights[index] = flights[#flights]
			flights[#flights] = nil
			continue
		end
		local look = flight.Kit.Look
		local age = now - flight.Born
		local tip = age * flight.Speed
		local length = flight.Length
		local shape = flight.Shape
		local unit = flight.Unit
		local head = math.min(tip, length)
		dropTrail(flight, shape, head)
		local voiceAt = flight.VoiceAt
		if voiceAt then voiceAt.WorldPosition = pointAt(flight, head) end
		local bossHit = flight.BossHit
		if bossHit and tip >= flight.BossAlong then
			flight.BossHit = nil
			EnemyImpacts.EmitBossHit(bossHit, -unit)
		end
		local passes = flight.Passes
		if passes then
			local nextPass = flight.NextPass
			while passes[nextPass] and tip >= passes[nextPass] do
				burstAlong(flight.Kit.Pass, flight.Kit, pointAt(flight, passes[nextPass]), unit)
				nextPass += 1
			end
			flight.NextPass = nextPass
		end
		if not flight.HasLanded and tip >= length then
			flight.HasLanded = true
			release(flight, now)
			land(flight, now)
		end

		local tail = tip - shape.StreakLength
		if tail >= length then
			if flight.Streak then motorParts.Release(shape.Pool, flight.Streak) end
			flights[index] = flights[#flights]
			flights[#flights] = nil
			continue
		end

		local isBent = flight.Leave ~= nil or flight.Arrive ~= nil
		local movers = flight.Movers
		if movers then
			local headWay = if isBent then wayAt(flight, head) else unit
			local facingHead = if isBent then CFrame.lookAt(Vector3.zero, headWay) else flight.Facing
			local facingNow = if look.SpinSpeed ~= 0
				then facingHead * CFrame.fromAxisAngle(look.SpinAxis, age * look.SpinSpeed)
				else facingHead
			local at = pointAt(flight, head)
			local offsets, behind, isOrbit = shape.Offsets, shape.Behind, shape.IsOrbit
			local orbit = if shape.OrbitSpeed ~= 0
				then CFrame.fromAxisAngle(Vector3.zAxis, age * shape.OrbitSpeed)
				else CFrame.identity
			for i, mover in movers do
				local offset = if isOrbit[i] then orbit * offsets[i] else offsets[i]
				-- A part further back than the bullet has flown waits at the muzzle, not behind the gun.
				local held = math.max(behind[i] - head, 0)
				mover.Joint.Transform = facingNow * offset + (at + headWay * held)
			end
		end

		local streak = flight.Streak
		local mesh = if streak then streak.Mesh else nil
		if streak and mesh then
			local back = math.max(tail, 0)
			local span = math.max(head - back, 0.01)
			-- Mid flight the streak holds its length: only its ends write the mesh.
			if span ~= flight.Span then
				flight.Span = span
				mesh.Scale = Vector3.new(flight.StreakWidth, flight.StreakWidth, span)
			end
			-- Bent, it lies along the curve's chord between its ends.
			local tailAt, headAt = pointAt(flight, back), pointAt(flight, back + span)
			local facingStreak = if isBent and (headAt - tailAt).Magnitude > 1e-3
				then CFrame.lookAt(Vector3.zero, headAt - tailAt)
				else flight.Facing
			streak.Joint.Transform = facingStreak + (tailAt + headAt) / 2
		end
	end
end

local function fadeVoices(now: number)
	for voice, fade in fadingVoices do
		local share = 1 - (now - fade.At) / Tune.FLIGHT_SOUND_FADE
		if share > 0 then
			voice.Volume = fade.Volume * share
			continue
		end
		fadingVoices[voice] = nil
		voice:Stop()
		fade.Holder:Destroy()
	end
end

-- A stream that has stopped starts its muzzle smoking (Tune.WISP_*); a smoking muzzle puffs what it owes.
local function stepWisps(now: number)
	for rig in streaming do
		if now - rig.LastShot <= Tune.WISP_GAP then continue end
		streaming[rig] = nil
		local length = rig.LastShot - rig.StreamFrom
		if length < Tune.WISP_FROM then continue end
		smoking[rig] = { From = now, Last = now, Heat = math.min(length / Tune.WISP_FULL_AFTER, 1), Owed = 0 }
	end

	for rig, smoke in smoking do
		local since = now - smoke.From
		local wisp, muzzle = rig.Wisp, rig.Muzzle
		if since >= Tune.WISP_SECONDS or not wisp or not muzzle.Parent then
			smoking[rig] = nil
			continue
		end
		smoke.Owed += Tune.WISP_RATE * smoke.Heat * (1 - since / Tune.WISP_SECONDS) * (now - smoke.Last)
		smoke.Last = now
		local count = smoke.Owed // 1
		if count < 1 then continue end
		smoke.Owed -= count
		fxBudget.Emit(wisp, count, muzzle.WorldPosition)
	end
end

function gunFx.Step()
	burstsThisFrame = 0
	local now = os.clock()
	for light, offAt in lightOffAt do
		if now < offAt then continue end
		light.Enabled = false
		lightOffAt[light] = nil
	end

	stepFlights(now)
	stepBlasts(now)
	fadeVoices(now)
	ejectDueCasings(now)
	stepWisps(now)
	-- Read each frame: the range swaps the floor while it is drawn.
	pieces.FloorParams = gunFx.FloorParams
	casings.FloorParams = gunFx.FloorParams
	thrownPieces.Step(pieces)
	thrownPieces.Step(casings)
end

return gunFx
