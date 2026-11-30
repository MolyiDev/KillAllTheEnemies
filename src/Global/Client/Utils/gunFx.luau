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
-- a kit of its own in its element's colour, named for its model (`<ModelName>Fx`): the four firing colours say how a
-- plain gun fires.
--
-- Bullets are GlobalClient/Utils/motorParts, bricks and casings GlobalClient/Utils/thrownPieces: nothing here is simulated by the
-- engine; Step works out where each one is and writes its joint. Multi-part bullets, Orbit parts and streaks are drawn
-- only by the benches' losing looks (SetBullet, pistolBenchLooks) and go with them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local EnemyImpacts = require(script.Parent.Parent.Parent.GlobalClient.Utils.enemyImpacts)
local fxBudget = require(script.Parent.fxBudget)
local TData = require(ReplicatedStorage.Types.TData)

local Effects = ReplicatedStorage:WaitForChild("Effects")

local gunFx = {}

-- What thrown bricks and casings land on; nil is Workspace.Arena. The bench sets its own while it stands.
gunFx.FloorParams = nil :: RaycastParams?

-- Shown a frame ahead, so a point-blank shot still draws once before it lands.
local LEAD = 1 / 60
-- The impact layers that take the hit surface's colour.
local TINTED = table.freeze({ Puffs = true, Pixels = true })
local WHITE = Color3.new(1, 1, 1)
-- A hit that is neither a part nor terrain.
local DEFAULT_SURFACE = Color3.new(0.7, 0.7, 0.7)
local ONE = NumberRange.new(1)
-- Layers every shot throws, whatever its gun's fire rate: the first frame's punch and the pool of light.
local ALWAYS = table.freeze({ Bloom = true, Core = true, Wash = true })
-- Where a bullet goes on through a body (one a pierce) and a body a shot shoves: every kit's, thrown every time, since
-- each stands for something that happened.
local PASS_COUNTS = table.freeze({ Core = ONE, Frame = ONE, Pixels = NumberRange.new(3, 5) })
local SHOVE_COUNTS = table.freeze({ RingA = ONE, RingB = ONE, Pixels = NumberRange.new(5, 7) })
-- What a look that names none throws and where its casing leaves.
local DEFAULT_DEBRIS = NumberRange.new(3)
local DEFAULT_PORT = Vector3.new(0.1, 0.15, 0.7)

local Tune = table.freeze({
	LIGHT_RANGE = 10,
	LIGHT_BRIGHTNESS = 4,
	LIGHT_BRIGHTNESS_CLOSE = 1.2,
	LIGHT_SECONDS = 0.05,
	-- A landing lights the wall round it too, near the camera only: a light is the dearest thing a shot draws.
	IMPACT_LIGHT_RANGE = 9,
	IMPACT_LIGHT_BRIGHTNESS = 3,
	IMPACT_LIGHT_NEAR = 90,
	-- First person draws the same effects at this share of their size (the user's call: a muzzle a hand from the eye
	-- fills the screen at full size), and the bullet starts this far out (with a streak this share as wide).
	CLOSE_SCALE = 0.25,
	CLOSE_SKIP = 6,
	CLOSE_WIDTH = 0.5,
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
	-- How far toward white a hit surface's colour goes for the dust and pixels knocked off it.
	PUFF_LIGHTEN = 0.2,
	DEBRIS_SPEED_MIN = 9,
	DEBRIS_SPEED_MAX = 16,
	DEBRIS_SCATTER = 8,
	DEBRIS_LIFT = 10,
	DEBRIS_OUT = 0.5,
	-- The casing leaves the port up and to the gun's right (the muzzle's space: -Z out of the barrel).
	CASING_DIRECTION = Vector3.new(0.8, 0.65, 0.2).Unit,
	CASING_SPEED_MIN = 9,
	CASING_SPEED_MAX = 13,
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
	-- Its layers at the muzzle, and at the gun's `Port` those of the kit's `Pan` (a flintlock's priming flashing in
	-- its lock), named apart from the muzzle's.
	Muzzle: TLayerCounts,
	Impact: TLayerCounts,
	Hit: TLayerCounts,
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
			Pixels = NumberRange.new(6, 9),
			Puffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Pixels = NumberRange.new(7, 10),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(5, 7) },
	},
	-- A stream, red: three rings in a row down the shot, a tight spray, a ring and its echo on the wall.
	RifleFx = {
		Damage = 24,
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
			Pixels = NumberRange.new(5, 7),
			Puffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Echo = ONE,
			Pixels = NumberRange.new(8, 11),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(5, 7) },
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
			Pixels = NumberRange.new(12, 16),
			Puffs = NumberRange.new(3, 4),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Echo = ONE,
			Slab = ONE,
			Pixels = NumberRange.new(14, 18),
			Puffs = NumberRange.new(4, 5),
		},
		Hit = { Core = ONE, Frame = ONE, Slab = ONE, Pixels = NumberRange.new(9, 12) },
	},
	-- A spread, pink: everything at the muzzle; a pellet's landing is a small pop, because eight land together.
	ShotgunFx = {
		Damage = 11,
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
			Pixels = NumberRange.new(16, 22),
			Puffs = NumberRange.new(4, 6),
		},
		Impact = {
			Core = ONE,
			Frame = NumberRange.new(0, 1),
			Pixels = NumberRange.new(2, 3),
			Puffs = NumberRange.new(0, 1),
		},
		Hit = { Core = ONE, Pixels = NumberRange.new(2, 3) },
	},
	-- The Multi Pistol's, black powder: its lock's priming flashes and spits sparks, then three barrels go off in a
	-- flat fan of embers and a white cloud that hangs over the gun; each lead ball's embers cool to ash.
	MultiPistolFx = {
		Damage = 12,
		Light = Color3.fromRGB(255, 118, 36),
		Speed = 230,
		SpeedJitter = 0.06,
		TrailEvery = 1.4,
		SpinAxis = Vector3.zAxis,
		SpinSpeed = 0,
		LightScale = 1.5,
		Debris = NumberRange.new(2, 3),
		Muzzle = {
			Bloom = ONE,
			Core = ONE,
			RingA = ONE,
			Fan = NumberRange.new(14, 18),
			Embers = NumberRange.new(6, 9),
			Pixels = NumberRange.new(8, 11),
			Puffs = NumberRange.new(5, 7),
			PanCore = ONE,
			PanSparks = NumberRange.new(5, 7),
			PanPuffs = NumberRange.new(1, 2),
		},
		Impact = {
			Wash = ONE,
			Core = ONE,
			Frame = ONE,
			Pixels = NumberRange.new(6, 9),
			Puffs = NumberRange.new(2, 3),
		},
		Hit = { Core = ONE, Frame = ONE, Pixels = NumberRange.new(5, 7) },
	},
}

-- What a gun's data makes of its kit (KitFor).
type TGunLook = {
	Templates: string,
	-- Every template drawn this many times its size.
	Size: number,
	-- The share of shots that throw the layers past ALWAYS.
	Chance: number,
	IsShoving: boolean,
	Port: Vector3?,
	FlashOffset: Vector3?,
	CasingDelay: number,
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
	Light: PointLight?,
}

-- Copies of one impact template, taken in turn. An exempt pool's layers show every time (PASS_COUNTS).
type TBurstPool = {
	Template: Attachment,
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
}

local random = Random.new()
local flightParts = motorParts.NewPool("GunFxShots", Tune.FLIGHT_PARTS)
-- A bench's bullets, in a pool of their own so a bench's flights never take the game's guns' parts.
local benchParts = motorParts.NewPool("GunFxBenchShots", Tune.FLIGHT_PARTS)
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
local flights: { TFlight } = {}
local lightOffAt: { [PointLight]: number } = {}
local tints: { [number]: ColorSequence } = {}
local burstsThisFrame = 0
local warned: { [string]: boolean } = {}

-- Stands `look` for `kit` (its templates at ReplicatedStorage.Effects.<kit>): a bench showing a look the game does
-- not draw.
function gunFx.SetLook(kit: string, look: TLook)
	-- The same look again keeps the kit and the bursts it has made.
	if LOOKS[kit] == look then return end
	LOOKS[kit] = look
	kits[kit] = nil
end

-- The kit `gun` is drawn in, by how it fires: pellets are a spread (pink), a bullet through LINE_PIERCE bodies a line
-- (violet), a shot every STREAM_INTERVAL or faster a stream (red), the rest single shots (gold). A special weapon
-- draws its own.
function gunFx.FamilyOf(gun: TData.TGun): string
	if gun.Rarity ~= "Common" and gun.Rarity ~= "Uncommon" then return `{gun.ModelName}Fx` end
	if gun.Pellets > 1 then return "ShotgunFx" end
	if (gun.Pierce or 0) >= Tune.LINE_PIERCE then return "SniperFx" end
	if gun.FireInterval <= Tune.STREAM_INTERVAL then return "RifleFx" end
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
	gunLooks[name] = {
		Templates = family,
		Size = math.clamp(size, Tune.SIZE_MIN, Tune.SIZE_MAX),
		Chance = math.clamp(gun.FireInterval / Tune.FLICKER_INTERVAL, Tune.CHANCE_MIN, 1),
		IsShoving = (gun.Knockback or 0) > 0,
		Port = gun.CasingPort,
		FlashOffset = gun.FlashOffset,
		CasingDelay = if gun.CycleSound then Tune.CYCLE_SECONDS else 0,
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
	counts: TLayerCounts,
	isExempt: boolean,
	hasLight: boolean
): TBurstPool?
	local template = attachmentNamed(templates, name)
	if not template then return nil end
	return { Template = template, Counts = counts, IsExempt = isExempt, HasLight = hasLight, Slots = {}, Next = 1 }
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
			local trails = shape.Trails
			for _, emitter in at:GetChildren() do
				if emitter:IsA("ParticleEmitter") then trails[#trails + 1] = emitter end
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
	local size = if gunLook then gunLook.Size else 1
	local chance = if gunLook then gunLook.Chance else 1
	-- Bricks follow the bullet's size and, like pixels, the fire rate's share.
	local debrisCount = look.Debris or DEFAULT_DEBRIS
	local brickShare = size * math.max(chance, Tune.PIXELS_SHARE_MIN)
	local bricksLeast = math.floor(debrisCount.Min * brickShare)
	local numbers = { Length = look.Length, TrailEvery = look.TrailEvery, OrbitSpeed = look.OrbitSpeed }
	local bullet = templates:FindFirstChild("Bullet")
	kit = {
		Look = look,
		SpeedLeast = look.Speed * (1 - jitter),
		SpeedMost = look.Speed * (1 + jitter),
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
		Impact = newPool(templates, "Impact", look.Impact, false, true),
		Hit = newPool(templates, "Hit", look.Hit, false, true),
		Pass = newPool(templates, "Pass", PASS_COUNTS, true, false),
		Shove = if gunLook and gunLook.IsShoving then newPool(templates, "Shove", SHOVE_COUNTS, true, false) else nil,
	}
	kits[name] = kit
	return kit
end

-- Bench only (VFX.md 1): the kit `name`, drawn as `baseName`'s with its bullet read from `bullet` (a Folder laid out
-- like a kit's `Bullet`) and `numbers`. Put up again, a bench keeps what it read: a trail's attachment is a clone.
function gunFx.SetBullet(name: string, baseName: string, bullet: Instance, numbers: TBulletNumbers)
	if kits[name] then return end
	local base = kitOf(baseName)
	if not base then return end

	local kit = table.clone(base)
	kit.Bullet = readBullet(bullet, nil, benchParts, numbers, 1)
	kits[name] = kit
end

local function distanceFromCamera(at: Vector3): number
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
end

-- `surface`, lightened, as an emitter's Color. Kept by the colour's bytes: a Color3 used as a table key is its
-- identity, so two equal colours would be two keys and nothing would ever be found again.
local function tintOf(surface: Color3): ColorSequence
	local key = math.round(surface.R * 255) * 65536 + math.round(surface.G * 255) * 256 + math.round(surface.B * 255)
	local sequence = tints[key]
	if not sequence then
		sequence = ColorSequence.new(surface:Lerp(WHITE, Tune.PUFF_LIGHTEN))
		tints[key] = sequence
	end

	return sequence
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
		if name == "Pixels" then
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
	light.Range = range
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	return light
end

local function flashLight(light: PointLight, brightness: number, now: number)
	light.Brightness = brightness
	light.Enabled = true
	lightOffAt[light] = now + Tune.LIGHT_SECONDS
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

	local velocity = frame:VectorToWorldSpace(Tune.CASING_DIRECTION)
		* random:NextNumber(Tune.CASING_SPEED_MIN, Tune.CASING_SPEED_MAX)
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
	scaleEmitters(copy, kit.Size)
	local burst: TBurst = {
		Attachment = copy,
		Emitters = {},
		Least = {},
		Most = {},
		Chances = {},
		Tinted = {},
		Light = if pool.HasLight then newLight(kit.Look.Light, Tune.IMPACT_LIGHT_RANGE * kit.LightScale, copy) else nil,
	}
	collect(copy, pool.Counts, kit.Chance, pool.IsExempt, burst)
	for _, emitter in burst.Emitters do
		if TINTED[emitter.Name] then burst.Tinted[#burst.Tinted + 1] = emitter end
	end

	copy.Parent = Workspace.Terrain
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
	burst.Attachment.CFrame = facing(at, unit)
	emit(burst.Emitters, burst.Least, burst.Most, burst.Chances)
end

local function land(flight: TFlight, now: number)
	local at = flight.From + flight.Unit * flight.Length
	local wall = flight.Wall
	-- The sound is not held to the bursts' budget: a frame past its eighth burst still hears its misses, and
	-- SoundsCore merges the ones on one frame.
	if wall then
		local sound = Tune.IMPACT_SOUNDS[wall.Material] or Tune.IMPACT_SOUND
		SoundsCore.PlayWorldRandom(Tune.IMPACT_SOUND_GROUP, sound, at)
	end

	if burstsThisFrame >= Tune.MAX_BURSTS_PER_FRAME then return end
	local kit = flight.Kit
	local isBody = flight.IsBody
	local pool = if isBody then kit.Hit else kit.Impact
	local out = if isBody then -flight.Unit elseif wall then wall.Normal else nil
	if not pool or not out then return end
	local distance = distanceFromCamera(at)
	if distance > Tune.BURST_RANGE then return end

	burstsThisFrame += 1
	local burst = takeBurst(pool, kit)
	burst.Attachment.CFrame = facing(at, out)
	-- Read here, not when fired: only a burst that draws needs the wall's colour.
	local surface = if wall then surfaceColor(wall) else nil
	if surface then
		local tint = tintOf(surface)
		for _, emitter in burst.Tinted do
			emitter.Color = tint
		end
	end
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

-- One bullet from `from` to `to`: its parts and streak, a ring at each of `passes` (where it goes on through a body,
-- nearest first) as it gets there, and when it lands, an impact on `wall` (the ray's result on the arena; nil when it
-- ends on a body or at the end of its range), a burst on a body (and a boss's own light for `bossHit`, and the shove
-- for `isShove`), or nothing. False when the kit's templates are not in the place. A hot path: no options table.
function gunFx.Shot(
	kitName: string,
	from: Vector3,
	to: Vector3,
	wall: RaycastResult?,
	isBody: boolean,
	isClose: boolean,
	bossHit: EnemyImpacts.TBossHit?,
	passes: { Vector3 }?,
	isShove: boolean?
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
	}
	return true
end

-- The trail's pixels the bullet has passed since last frame, each left where it dropped.
local function dropTrail(flight: TFlight, shape: TBullet, head: number)
	local nextAt = flight.NextTrail
	if nextAt > head then return end
	local trails, at = shape.Trails, shape.TrailAt
	local count = #trails
	if count == 0 or not at then return end

	-- A frame drops several pixels at once, all born the same age, so a trail that shrank only with age would taper
	-- in steps. A pixel dropped further behind the head goes to an emitter that starts it as small and lives as
	-- little as one dropped that much earlier would: the taper is by distance, like the Train's squares.
	local from, unit, every = flight.From, flight.Unit, shape.TrailEvery
	local perStud = count / (flight.Speed * shape.TrailLife)
	while nextAt <= head do
		at.Position = from + unit * nextAt
		fxBudget.Emit(trails[math.min(math.floor((head - nextAt) * perStud) + 1, count)], 1, at.Position)
		nextAt += every
	end
	flight.NextTrail = nextAt
end

-- The bullet goes to where it lands and the streak runs on into that point, so it closes rather than vanishing.
local function stepFlights(now: number)
	for index = #flights, 1, -1 do
		local flight = flights[index]
		local look = flight.Kit.Look
		local age = now - flight.Born
		local tip = age * flight.Speed
		local length = flight.Length
		local shape = flight.Shape
		local from, unit = flight.From, flight.Unit
		local head = math.min(tip, length)
		dropTrail(flight, shape, head)
		local bossHit = flight.BossHit
		if bossHit and tip >= flight.BossAlong then
			flight.BossHit = nil
			EnemyImpacts.EmitBossHit(bossHit, -unit)
		end
		local passes = flight.Passes
		if passes then
			local nextPass = flight.NextPass
			while passes[nextPass] and tip >= passes[nextPass] do
				burstAlong(flight.Kit.Pass, flight.Kit, from + unit * passes[nextPass], unit)
				nextPass += 1
			end
			flight.NextPass = nextPass
		end
		if not flight.HasLanded and tip >= length then
			flight.HasLanded = true
			local movers = flight.Movers
			if movers then
				for _, mover in movers do
					motorParts.Release(shape.Pool, mover)
				end
				flight.Movers = nil
			end
			land(flight, now)
		end

		local tail = tip - shape.StreakLength
		if tail >= length then
			if flight.Streak then motorParts.Release(shape.Pool, flight.Streak) end
			flights[index] = flights[#flights]
			flights[#flights] = nil
			continue
		end

		local movers = flight.Movers
		if movers then
			local facingNow = if look.SpinSpeed ~= 0
				then flight.Facing * CFrame.fromAxisAngle(look.SpinAxis, age * look.SpinSpeed)
				else flight.Facing
			local at = from + unit * head
			local offsets, behind, isOrbit = shape.Offsets, shape.Behind, shape.IsOrbit
			local orbit = if shape.OrbitSpeed ~= 0
				then CFrame.fromAxisAngle(Vector3.zAxis, age * shape.OrbitSpeed)
				else CFrame.identity
			for i, mover in movers do
				local offset = if isOrbit[i] then orbit * offsets[i] else offsets[i]
				-- A part further back than the bullet has flown waits at the muzzle, not behind the gun.
				local held = math.max(behind[i] - head, 0)
				mover.Joint.Transform = facingNow * offset + (at + unit * held)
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
			streak.Joint.Transform = flight.Facing + (from + unit * (back + span / 2))
		end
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
	ejectDueCasings(now)
	-- Read each frame: a bench swaps the floor while it stands.
	pieces.FloorParams = gunFx.FloorParams
	casings.FloorParams = gunFx.FloorParams
	thrownPieces.Step(pieces)
	thrownPieces.Step(casings)
end

return gunFx
