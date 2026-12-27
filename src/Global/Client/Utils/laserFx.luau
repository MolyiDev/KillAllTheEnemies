-- A beam gun's beam as it is seen (TGun.IsBeam, the Laser Cannon; VFX.md 55): each shooter's stream of ticks joined
-- into one live beam from the muzzle to where the server's line stops, redrawn every frame, and what it burns.
-- The look is on templates at ReplicatedStorage.Effects.LaserCannonFx, a place instance, not Rojo, made by
-- Assets/effects/laser (its README.md); without them nothing is drawn but the bodies' own hits.
-- Purely presentation: hits are the server's. Step is the owner's to call once a frame (WeaponController).
-- It plays the beam's own sounds on its beats (Sounds.Guns.LaserCannon): Light, the Looped Beam and Off riding the gun,
-- Land where it first touches a surface and the Looped Burn riding where it burns. The data has no Sound, so
-- WeaponController plays nothing a tick.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local rayShape = require(script.Parent.rayShape)
local burstLayers = require(script.Parent.burstLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local shotBend = require(script.Parent.shotBend)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local laserFx = {}

-- What the beam stops on and its bricks land on: nil for sightCast's default, Workspace.Arena. The lobby has no
-- arena, so its range names its own hall (RangeController), as it does for WeaponController and gunFx.
laserFx.SightParams = nil :: RaycastParams?

local KIT = "LaserCannonFx"
local SOUND_GROUP = "Guns.LaserCannon"
local emit = burstLayers.Emit
local roll = burstLayers.Roll

local Tune = table.freeze({
	-- The ribbons' widths (studs) at full heat, inside to out, and the share of them a beam starts at as it warms.
	-- Edge, a dark red rim under the body, is a little wider than it (VFX.md 68's value gap).
	WIDTHS = table.freeze({ Core = 0.55, Body = 1.5, Edge = 2.05, Glow = 2.6, Stream = 1.8, Motes = 0.9 }),
	COLD_SHARE = 0.8,
	-- Seconds of steady fire to the hottest beam, and its core's brightness cold and how much more at the hottest.
	HEAT_SECONDS = 1.4,
	CORE_BRIGHTNESS = 1.6,
	HOT_BRIGHTNESS = 0.6,
	-- Lighting: the beam shoots out from the crystal to its end over IGNITE_SECONDS, and is OVERSHOOT times as wide
	-- at first, settling over OVERSHOOT_SECONDS: the punch is the first frames (VFX.md 30).
	IGNITE_SECONDS = 0.07,
	OVERSHOOT = 1.9,
	OVERSHOOT_SECONDS = 0.16,
	-- Its throb: two waves (Hz) and their depths, and a jitter a frame, so it is never still.
	THROB_HZ = Vector2.new(13, 29),
	THROB = Vector2.new(0.09, 0.05),
	JITTER = 0.05,
	-- A beam with no tick for this long has been let go (the shooter's own; anybody else's waits out the network's
	-- jitter too). Its FireInterval is 0.1 s.
	OWN_LET_GO = 0.16,
	OTHER_LET_GO = 0.3,
	-- Letting go: the ribbons collapse over this, the outer ones first, the core a hairline to the end.
	COLLAPSE_SECONDS = 0.16,
	-- Anybody else's beam eases toward each tick's target at this rate (per second, exponential).
	AIM_RATE = 18,
	-- The shooter's own beam, while their gun still swings onto the aim (WeaponController's pose), leaves the crystal
	-- along the gun's lagging aim and bends onto where it goes, at most MAX_BEND off its straight line; its curve
	-- leans this share of its length out of each end.
	MAX_BEND = math.rad(40),
	BEND_REACH = 1 / 3,
	-- In first person the ribbons leave the crystal this share of their width (a few studs off the eye, a beam its full
	-- width filled the screen) and end this many times as wide: looked at along its length, the far end of a beam its
	-- third-person width was a hairline. What leaves the cannon is drawn this size (VFX.md 46).
	CLOSE_START = 0.55,
	CLOSE_FAR = 1.7,
	-- It leaves the crystal thin and opens over this many studs (rayShape), and in first person, beside the eye.
	NECK = 6,
	CLOSE_NECK = 2.5,
	CLOSE_SCALE = 0.45,
	-- Continuous layers, thrown a second (each through fxBudget): at the crystal, along the beam (rings, and pixels shed
	-- SHED_RATE a second per 50 studs of it), where it burns, and where it runs out in the air.
	MUZZLE_RATES = table.freeze({ Glare = 32, Heart = 22, Spit = 22 }),
	RING_RATE = 12,
	SHED_RATE = 50,
	IMPACT_RATES = table.freeze({
		Wash = 26,
		Heart = 22,
		Spray = 42,
		SprayShade = 18,
		Jet = 30,
		Sparks = 50,
		Rise = 34,
		Embers = 20,
		Smoke = 9,
	}),
	-- A square ring pulsed out over what it burns this often.
	PULSE_SECONDS = 0.16,
	AIR_RATES = table.freeze({ Fade = 24 }),
	-- The scorch: one every SCORCH_STEP studs its end moves over a surface, and at least SCORCH_RATE a second, at most
	-- MARKS_A_FRAME a frame laid along the way it moved (closer than MARK_BRIDGE: further is a jump, marked once).
	SCORCH_STEP = 0.9,
	SCORCH_RATE = 4,
	MARKS_A_FRAME = 6,
	MARK_BRIDGE = 10,
	-- A scorch lies on its surface's normal rounded to this many steps a unit (its copies' key), this far off it.
	MARK_STEPS = 8,
	MARK_LIFT = 0.15,
	-- A scorch gives off embers, flame and smoke for TRAIL_SECONDS: TRAIL_PER_MARK a second each, fewer as it cools,
	-- at most TRAIL_MAX a second over every beam's, from at most TRAIL_PLACES of them a frame. The last MARKS laid
	-- are remembered for it.
	TRAIL_SECONDS = 0.9,
	TRAIL_PER_MARK = 5,
	TRAIL_MAX = 70,
	TRAIL_PLACES = 3,
	TRAIL_SMOKE = 0.35,
	MARKS = 96,
	-- The stud bricks torn out of what it burns: this many a second, thrown off the surface this fast and this much to
	-- the side, from a pool of PIECES.
	BRICKS_RATE = 9,
	BRICK_OUT = NumberRange.new(10, 22),
	BRICK_SIDE = 8,
	PIECES = 40,
	-- Its first touch on a surface lands as a shot, at most once in this long (a beam flicking off the edge of a wall
	-- and back is one landing).
	LAND_SECONDS = 0.35,
	-- The rings' speed down the beam (the template's): their life is the beam's length over it.
	RING_SPEED = 150,
	-- The pixel rows' speed, studs a second (a wrapped sprite moves its tile's length times TextureSpeed a second).
	STREAM_SPEED = 95,
	MOTES_SPEED = 140,
	-- A tick's burns: at most this many bodies drawn, and what each throws.
	MAX_BURNS = 6,
	BURN = table.freeze({
		Heart = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Pixels = NumberRange.new(3, 6),
		Sparks = NumberRange.new(2, 4),
		Smoke = NumberRange.new(0, 1),
	}),
	LAND = table.freeze({
		Heart = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(2, 3),
		Shock = NumberRange.new(1, 1),
		Pixels = NumberRange.new(10, 14),
		Shell = NumberRange.new(8, 10),
		Shade = NumberRange.new(3, 4),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(8, 10),
		Streaks = NumberRange.new(8, 12),
		Pops = NumberRange.new(3, 4),
		Glints = NumberRange.new(8, 10),
	}),
	QUENCH = table.freeze({
		Heart = NumberRange.new(1, 1),
		Ring = NumberRange.new(1, 1),
		Embers = NumberRange.new(8, 12),
		Smoke = NumberRange.new(3, 4),
	}),
	MARK = table.freeze({ Scorch = NumberRange.new(1, 1), Melt = NumberRange.new(1, 1) }),
	IGNITE = table.freeze({
		Flash = NumberRange.new(1, 1),
		RingA = NumberRange.new(1, 1),
		RingB = NumberRange.new(1, 1),
	}),
	OFF = table.freeze({ Heart = NumberRange.new(1, 1), Pixels = NumberRange.new(6, 9) }),
	VENT = table.freeze({ Steam = NumberRange.new(4, 6), Pixels = NumberRange.new(3, 5) }),
	-- Lights, near the camera only, flickering: where it leaves and where it burns. They stay while it fires: each
	-- peaks at 0.35 at the top of its flicker (VFX.md 86).
	LIGHT_NEAR = 140,
	MUZZLE_LIGHT = Vector2.new(0.17, 18),
	IMPACT_LIGHT = Vector2.new(0.26, 24),
	FLICKER = 0.35,
	-- Off a surface by this much, so nothing it throws is born inside it.
	LIFT = 0.08,
	-- The core's ends stand this far toward the camera off the beam's, so it is drawn over the red body whatever the
	-- renderer sorts two ribbons on the same ends by: ror drew the body over it looking along the beam, at 0.08 too.
	-- Seen from the over-the-shoulder camera the offset is under two degrees; first person looks along it.
	CORE_LIFT = 0.25,
	-- The held loop fades out over this from the let-go (the ribbons collapse over COLLAPSE_SECONDS), under Off.
	HUM_FADE_SECONDS = 0.1,
	-- The burn's loop comes up over the first and goes over the second as the beam meets and leaves a surface.
	SIZZLE_IN_SECONDS = 0.06,
	SIZZLE_OUT_SECONDS = 0.1,
})

-- What one beam draws with: its ribbons on its two ends (the start riding the gun, the end in the world) and its own
-- copies of the templates it holds on a spot over many frames.
type TRig = {
	Ribbons: { [string]: Beam },
	A0: Attachment,
	A1: Attachment,
	-- The core's own ends (CORE_LIFT).
	C0: Attachment,
	C1: Attachment,
	Muzzle: burstLayers.TLayers,
	MuzzleClose: burstLayers.TLayers,
	Line: burstLayers.TLayers,
	Impact: burstLayers.TLayers,
	Air: burstLayers.TLayers,
	MuzzleLight: PointLight?,
	ImpactLight: PointLight?,
}

type TBeam = {
	Rig: TRig,
	Gun: TData.TGun,
	Muzzle: Attachment,
	-- The muzzle the rig's start and the crystal's layers were last hung on.
	HungOn: Attachment?,
	IsClose: boolean,
	IsOwn: boolean,
	Eye: Vector3,
	Target: Vector3,
	Aim: Vector3,
	-- The shooter's own gun's aim (laserFx.Aim), nil for anybody else's: the beam bends from it onto Aim.
	Pose: Vector3?,
	StartedAt: number,
	TickAt: number,
	SteppedAt: number,
	-- heldFx.Now it was let go, 0 while on.
	EndedAt: number,
	Heat: number,
	-- Each continuous layer's share of a particle still owed, by its emitter.
	Owed: { [ParticleEmitter]: number },
	-- Where it burned last frame and the surface's normal (nil: in the air), for the scorch's spacing, the first
	-- contact's landing and where it goes out.
	BurnedAt: Vector3?,
	BurnNormal: Vector3,
	ScorchOwed: number,
	BricksOwed: number,
	-- heldFx.Now of its last landing (LAND_SECONDS) and of its next pulse.
	LandedAt: number,
	PulseAt: number,
	-- The held loop riding the gun while it is on (nil: not in the place's sounds) and its Volume as authored.
	Hum: Sound?,
	HumVolume: number,
	-- The burn's loop riding the impact's attachment (nil until it first burns), its authored Volume and its share
	-- of it now.
	Sizzle: Sound?,
	SizzleVolume: number,
	SizzleShare: number,
}

-- A scorch the trail still burns on.
type TMark = { At: Vector3, Up: Vector3, Born: number }

-- Only the crystal's layers are ever grown (MuzzleClose), and none of them lies on a surface.
local kit = heldFx.Kit(kitLayers.New({}))
local beams: { [Model]: TBeam } = {}
local spareRigs: { TRig } = {}
local random = Random.new()
-- Turns an attachment's +Y out of a muzzle (its -Z).
local OUT_OF_BARREL = CFrame.Angles(-math.pi / 2, 0, 0)
local RIBBON_NAMES = table.freeze({ "Glow", "Body", "Core", "Stream", "Motes" })
-- Ribbons drawn when the place's kit has them (the 2026-12-05 sweep's dark rim): an older kit draws without them.
local EXTRA_RIBBON_NAMES = table.freeze({ "Edge" })
local TEMPLATE_NAMES = table.freeze({
	"Muzzle",
	"Line",
	"Impact",
	"Mark",
	"Trail",
	"Land",
	"Quench",
	"Air",
	"Burn",
	"Vent",
	"Off",
})
-- The scorches laid, a ring of MARKS, when the last was, and the trail's share of a particle still owed.
local marks: { TMark } = table.create(Tune.MARKS)
local markCount = 0
local markedAt = -math.huge
local trailOwed = 0
-- Scratch: the scorches still hot this frame.
local liveMarks: { TMark } = table.create(Tune.MARKS)
-- The scorch's copies by the rounded normal they lie on, each turned once and never again: ror turns every flat
-- particle an emitter has thrown with it, so a copy turned from the floor to a wall took the floor's line with it
-- (not checked in the engine; copies that never turn are right either way). As many a normal as a frame lays.
local markCopies: { [number]: { burstLayers.TLayers } } = {}
local markTurns: { [number]: number } = {}
local steppedAt = heldFx.Now()
-- The stud bricks (made on the first one thrown) and the templates they are copies of.
local pieces: thrownPieces.TPool? = nil
local bricks: { BasePart } = {}

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	if not folder then return nil end
	for _, name in RIBBON_NAMES do
		if not folder:FindFirstChild(name) then return nil end
	end
	for _, name in TEMPLATE_NAMES do
		if not folder:FindFirstChild(name) then return nil end
	end

	-- Pasted again, the folder is new: its bricks replace the old ones.
	table.clear(bricks)
	local debris = folder:FindFirstChild("Debris")
	if debris then
		for _, child in debris:GetChildren() do
			if child:IsA("BasePart") then bricks[#bricks + 1] = child end
		end
	end

	kit.Templates = folder
	return folder
end

local function isNear(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude <= Tune.LIGHT_NEAR
end

local function lightOf(layers: burstLayers.TLayers, name: string): PointLight?
	local found = layers.Attachment:FindFirstChild(name)
	return if found and found:IsA("PointLight") then found else nil
end

local function newRig(folder: Instance): TRig
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name = "LaserStart"
	a1.Name = "LaserEnd"
	a0.Parent = Workspace.Terrain
	a1.Parent = Workspace.Terrain
	local c0, c1 = Instance.new("Attachment"), Instance.new("Attachment")
	c0.Name = "LaserCoreStart"
	c1.Name = "LaserCoreEnd"
	c0.Parent = Workspace.Terrain
	c1.Parent = Workspace.Terrain
	local ribbons = {}
	for _, name in RIBBON_NAMES do
		local ribbon = (folder:FindFirstChild(name) :: Beam):Clone()
		local isCore = name == "Core"
		ribbon.Attachment0 = if isCore then c0 else a0
		ribbon.Attachment1 = if isCore then c1 else a1
		ribbon.Enabled = false
		ribbon.Parent = Workspace.Terrain
		ribbons[name] = ribbon
	end
	for _, name in EXTRA_RIBBON_NAMES do
		local template = folder:FindFirstChild(name)
		if not template or not template:IsA("Beam") then continue end
		local ribbon = template:Clone()
		ribbon.Attachment0 = a0
		ribbon.Attachment1 = a1
		ribbon.Enabled = false
		ribbon.Parent = Workspace.Terrain
		ribbons[name] = ribbon
	end
	for name, ribbon in ribbons do
		if name ~= "Stream" and name ~= "Motes" then rayShape.Dress(ribbon, name == "Glow") end
	end
	ribbons.Stream.TextureSpeed = Tune.STREAM_SPEED / ribbons.Stream.TextureLength
	ribbons.Motes.TextureSpeed = Tune.MOTES_SPEED / ribbons.Motes.TextureLength

	local muzzle = kitLayers.CopyOf(kit, folder:FindFirstChild("Muzzle") :: Instance)
	-- Its sizes are grown by the square root of what it is given: CLOSE_SCALE squared draws it at CLOSE_SCALE.
	local muzzleClose = kitLayers.CopyOf(kit, folder:FindFirstChild("Muzzle") :: Instance, Tune.CLOSE_SCALE ^ 2)
	local impact = kitLayers.CopyOf(kit, folder:FindFirstChild("Impact") :: Instance)
	local muzzleLight, impactLight = lightOf(muzzle, "MuzzleLight"), lightOf(impact, "ImpactLight")
	if muzzleLight then muzzleLight.Range = Tune.MUZZLE_LIGHT.Y end
	if impactLight then impactLight.Range = Tune.IMPACT_LIGHT.Y end

	return {
		Ribbons = ribbons,
		A0 = a0,
		A1 = a1,
		C0 = c0,
		C1 = c1,
		Muzzle = muzzle,
		MuzzleClose = muzzleClose,
		Line = kitLayers.CopyOf(kit, folder:FindFirstChild("Line") :: Instance),
		Impact = impact,
		Air = kitLayers.CopyOf(kit, folder:FindFirstChild("Air") :: Instance),
		MuzzleLight = muzzleLight,
		ImpactLight = impactLight,
	}
end

-- A rig whose start was hung on a gun that has since gone (destroyed with it) is no use again.
local function isWhole(rig: TRig): boolean
	return rig.A0.Parent ~= nil
		and rig.C0.Parent ~= nil
		and rig.Muzzle.Attachment.Parent ~= nil
		and rig.MuzzleClose.Attachment.Parent ~= nil
end

local function takeRig(folder: Instance): TRig
	while #spareRigs > 0 do
		local rig = table.remove(spareRigs) :: TRig
		if isWhole(rig) then return rig end
	end
	return newRig(folder)
end

local function lights(rig: TRig, isOn: boolean)
	if rig.MuzzleLight then rig.MuzzleLight.Enabled = isOn end
	if rig.ImpactLight then rig.ImpactLight.Enabled = isOn end
end

-- Back to the spares: drawn nothing, its start and the crystal's layers taken off the gun into the world.
local function release(rig: TRig)
	for _, ribbon in rig.Ribbons do
		ribbon.Enabled = false
	end
	lights(rig, false)
	if not isWhole(rig) then return end
	rig.A0.Parent = Workspace.Terrain
	rig.C0.Parent = Workspace.Terrain
	rig.Muzzle.Attachment.Parent = Workspace.Terrain
	rig.MuzzleClose.Attachment.Parent = Workspace.Terrain
	spareRigs[#spareRigs + 1] = rig
end

-- Each layer of `layers` throws its count out of `counts`.
local function throw(layers: burstLayers.TLayers, counts: { [string]: NumberRange })
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- A burst of template `name` at `at` (+Y along `up`), this frame's own copy.
local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?)
	throw(kitLayers.Place(kit, name, at, up), counts)
end

-- The crystal's own layers on `beam`'s gun this frame.
local function muzzleLayers(beam: TBeam): burstLayers.TLayers
	return if beam.IsClose then beam.Rig.MuzzleClose else beam.Rig.Muzzle
end

-- The rig's start and the crystal's layers ride the muzzle's part, so they move with the gun on the frame it moves
-- (placed from its world frame each step, they were a frame behind it: VFX.md 30).
local function hang(beam: TBeam)
	local muzzle = beam.Muzzle
	if beam.HungOn == muzzle then return end
	local holder = muzzle.Parent
	if not holder then return end
	beam.HungOn = muzzle
	if beam.Hum then beam.Hum.Parent = holder end
	local rig = beam.Rig
	rig.A0.Parent = holder
	rig.A0.CFrame = muzzle.CFrame
	rig.C0.Parent = holder
	local outOfBarrel = muzzle.CFrame * OUT_OF_BARREL
	rig.Muzzle.Attachment.Parent = holder
	rig.Muzzle.Attachment.CFrame = outOfBarrel
	rig.MuzzleClose.Attachment.Parent = holder
	rig.MuzzleClose.Attachment.CFrame = outOfBarrel
end

-- `rate` a second of `layers`' layer `layer`, for `dt` of it: whole particles thrown, the rest owed to the next frame.
local function pourOne(beam: TBeam, layers: burstLayers.TLayers, layer: string, rate: number, dt: number)
	local emitter = layers.Emitters[layer]
	if not emitter then return end
	local owed = beam.Owed
	local due = (owed[emitter] or 0) + rate * dt
	local count = math.floor(due)
	owed[emitter] = due - count
	if count > 0 then emit(layers, layer, count) end
end

local function pour(beam: TBeam, layers: burstLayers.TLayers, rates: { [string]: number }, dt: number)
	for layer, rate in rates do
		pourOne(beam, layers, layer, rate, dt)
	end
end

-- The held loop, started with the beam on the part its muzzle rides.
local function startHum(beam: TBeam, holder: Instance)
	local source = SoundsCore.FindNamed(SOUND_GROUP, "Beam")
	if not source then return end
	local hum = source:Clone()
	hum.Parent = holder
	hum:Play()
	beam.Hum = hum
	beam.HumVolume = source.Volume
end

-- The burn's loop, made the first time the beam burns, on the rig's impact (moved to where it burns each frame).
local function startSizzle(beam: TBeam): Sound?
	local source = SoundsCore.FindNamed(SOUND_GROUP, "Burn")
	if not source then return nil end
	local sizzle = source:Clone()
	sizzle.Volume = 0
	sizzle.Parent = beam.Rig.Impact.Attachment
	beam.Sizzle = sizzle
	beam.SizzleVolume = source.Volume
	return sizzle
end

-- The burn's loop toward full while it burns a surface and toward nothing in the air or let go: a sizzle cut in one
-- frame clicks. Written only while it moves.
local function stepSizzle(beam: TBeam, isBurning: boolean, dt: number)
	local sizzle = beam.Sizzle
	if not sizzle and isBurning then sizzle = startSizzle(beam) end
	if not sizzle then return end

	local was = beam.SizzleShare
	local share = if isBurning
		then math.min(1, was + dt / Tune.SIZZLE_IN_SECONDS)
		else math.max(0, was - dt / Tune.SIZZLE_OUT_SECONDS)
	if share == was then return end
	beam.SizzleShare = share
	sizzle.Volume = beam.SizzleVolume * share
	if was == 0 then sizzle:Play() end
	if share == 0 then sizzle:Stop() end
end

local function stopSounds(beam: TBeam)
	local hum, sizzle = beam.Hum, beam.Sizzle
	beam.Hum = nil
	beam.Sizzle = nil
	if hum then hum:Destroy() end
	if sizzle then sizzle:Destroy() end
end

-- The beam lets go: the crystal puffs, the cannon's back vents (not in first person, where it is behind the eye).
local function letGo(beam: TBeam, now: number)
	beam.EndedAt = now
	lights(beam.Rig, false)
	local burnedAt = beam.BurnedAt
	if burnedAt then burst("Quench", Tune.QUENCH, burnedAt, beam.BurnNormal) end
	local muzzle = beam.Muzzle
	local holder = muzzle.Parent
	if not holder then return end
	if holder:IsA("BasePart") then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Off", holder) end
	local frame = muzzle.WorldCFrame
	if not beam.IsClose then
		burst("Off", Tune.OFF, frame.Position, frame.LookVector)
		burst("Vent", Tune.VENT, (frame * CFrame.new(0, 0, beam.Gun.Length)).Position, -frame.LookVector)
	end
end

-- A tick of `gun`'s beam from `shooter` (WeaponController's drawShot, for every shooter this client sees): `muzzle` the
-- one it is seen leaving (the first-person copy's for the player's own in first person), the server's line from `eye`
-- toward `target`, and the bodies it goes through. True when this tick lit the beam.
function laserFx.Tick(
	shooter: Model,
	gun: TData.TGun,
	muzzle: Attachment,
	eye: Vector3,
	target: Vector3,
	burns: { Vector3 },
	isClose: boolean,
	isOwn: boolean
): boolean
	local folder = templates()
	if not folder then return false end

	local now = heldFx.Now()
	local current = beams[shooter]
	local isNew = current == nil or current.EndedAt > 0
	local beam: TBeam
	if isNew then
		-- A beam still collapsing is cut short: the new one takes over its shooter.
		if current then
			release(current.Rig)
			stopSounds(current)
		end
		beam = {
			Rig = takeRig(folder),
			Gun = gun,
			Muzzle = muzzle,
			HungOn = nil,
			IsClose = isClose,
			IsOwn = isOwn,
			Eye = eye,
			Target = target,
			Aim = target,
			Pose = nil,
			StartedAt = now,
			TickAt = now,
			SteppedAt = now,
			EndedAt = 0,
			Heat = 0,
			Owed = {},
			BurnedAt = nil,
			BurnNormal = Vector3.yAxis,
			ScorchOwed = 0,
			BricksOwed = 0,
			LandedAt = -math.huge,
			PulseAt = 0,
			Hum = nil,
			HumVolume = 0,
			Sizzle = nil,
			SizzleVolume = 0,
			SizzleShare = 0,
		}
		beams[shooter] = beam
		lights(beam.Rig, true)
	else
		beam = current :: TBeam
	end

	beam.Gun = gun
	beam.Muzzle = muzzle
	beam.IsClose = isClose
	beam.Eye = eye
	beam.Target = target
	beam.TickAt = now
	hang(beam)
	if isNew then
		throw(muzzleLayers(beam), Tune.IGNITE)
		local holder = muzzle.Parent
		if holder and holder:IsA("BasePart") then
			SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Light", holder)
			startHum(beam, holder)
		end
	end

	local back = eye - target
	local up = if back.Magnitude > 1e-3 then back.Unit else Vector3.yAxis
	for index, at in burns do
		if index > Tune.MAX_BURNS then break end
		burst("Burn", Tune.BURN, at, up)
	end

	return isNew
end

-- The shooter's own beam follows the aim every frame, between its ticks, bent from where their gun aims (`pose`).
function laserFx.Aim(
	shooter: Model,
	muzzle: Attachment?,
	eye: Vector3,
	target: Vector3,
	isClose: boolean,
	pose: Vector3?
)
	local beam = beams[shooter]
	if not beam or beam.EndedAt > 0 then return end
	beam.Eye = eye
	beam.Target = target
	beam.Aim = target
	beam.Pose = pose
	beam.IsClose = isClose
	if muzzle then beam.Muzzle = muzzle end
end

-- Whether `shooter`'s beam is on now.
function laserFx.IsOn(shooter: Model): boolean
	local beam = beams[shooter]
	return beam ~= nil and beam.EndedAt == 0
end

-- The ribbons' widths this frame, `length` studs of them: warming, throbbing, overshooting as it lights, collapsing as it lets go.
local function drawRibbons(beam: TBeam, now: number, length: number)
	local rig = beam.Rig
	local age = now - beam.StartedAt
	local heat = beam.Heat
	local warmth = Tune.COLD_SHARE + (1 - Tune.COLD_SHARE) * heat
	local throb = 1
		+ Tune.THROB.X * math.sin(2 * math.pi * Tune.THROB_HZ.X * now)
		+ Tune.THROB.Y * math.sin(2 * math.pi * Tune.THROB_HZ.Y * now + 1.7)
		+ Tune.JITTER * (random:NextNumber() - 0.5)
	local overshoot = 1 + (Tune.OVERSHOOT - 1) * math.max(0, 1 - age / Tune.OVERSHOOT_SECONDS) ^ 2
	local collapse = 1
	if beam.EndedAt > 0 then collapse = math.max(0, 1 - (now - beam.EndedAt) / Tune.COLLAPSE_SECONDS) end

	local startShare = if beam.IsClose then Tune.CLOSE_START else 1
	local endShare = if beam.IsClose then Tune.CLOSE_FAR else 1
	local neck = if beam.IsClose then Tune.CLOSE_NECK else Tune.NECK
	for name, ribbon in rig.Ribbons do
		-- The outer light goes first and the core last, a hairline to the end.
		local fade = if name == "Core" then collapse else collapse * collapse
		local width = Tune.WIDTHS[name] * warmth * throb * overshoot * fade
		if name == "Stream" or name == "Motes" then
			-- The rows fade in up the neck: half as wide where they start.
			ribbon.Width0 = width * startShare * 0.5
		else
			ribbon.Width0 = width * startShare
			rayShape.Fit(ribbon, length, neck)
		end
		ribbon.Width1 = width * endShare
		if not ribbon.Enabled then ribbon.Enabled = true end
	end

	rig.Ribbons.Core.Brightness = Tune.CORE_BRIGHTNESS + Tune.HOT_BRIGHTNESS * heat
end

local function flicker(): number
	return 1 + Tune.FLICKER * (random:NextNumber() * 2 - 1)
end

-- A scorch copy lying on `up` rounded, free this frame.
local function markCopy(up: Vector3): burstLayers.TLayers
	local steps = Tune.MARK_STEPS
	local x, y, z = math.round(up.X * steps), math.round(up.Y * steps), math.round(up.Z * steps)
	local key = ((x + steps) * (2 * steps + 1) + (y + steps)) * (2 * steps + 1) + (z + steps)
	local list = markCopies[key]
	if not list then
		list = {}
		markCopies[key] = list
	end
	local turn = (markTurns[key] or 0) + 1
	markTurns[key] = turn
	local found = list[turn]
	if found then return found end
	if turn > Tune.MARKS_A_FRAME then return list[(turn - 1) % Tune.MARKS_A_FRAME + 1] end

	found = kitLayers.CopyOf(kit, (kit.Templates :: Instance):FindFirstChild("Mark") :: Instance)
	found.Attachment.CFrame = kitLayers.Aimed(Vector3.zero, Vector3.new(x, y, z))
	list[turn] = found
	return found
end

-- A scorch laid at `at` on a surface facing `up`, remembered for the trail. Its copy is only moved, never turned.
local function lay(at: Vector3, up: Vector3, now: number)
	local copy = markCopy(up)
	copy.Attachment.Position = at + up * Tune.MARK_LIFT
	throw(copy, Tune.MARK)
	markCount += 1
	markedAt = now
	local index = (markCount - 1) % Tune.MARKS + 1
	local mark = marks[index]
	if not mark then
		marks[index] = { At = at, Up = up, Born = now }
		return
	end
	mark.At = at
	mark.Up = up
	mark.Born = now
end

-- `count` stud bricks torn out of `surface` at `at` (facing `up`), thrown off it in its colour.
local function tearBricks(surface: Instance, at: Vector3, up: Vector3, count: number)
	if count <= 0 or #bricks == 0 then return end
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local pool = pieces
	if not pool then
		pool = thrownPieces.NewPool("LaserPieces", Tune.PIECES)
		pool.Landed = thrownPieces.BrickLanded
		pieces = pool
	end
	pool.FloorParams = laserFx.SightParams
	local allowed = thrownPieces.Allowed(pool, count, (camera.CFrame.Position - at).Magnitude)
	if allowed <= 0 then return end

	local color = if surface:IsA("BasePart") then surface.Color else nil
	local isFloor = up.Y > 0.7
	local floor = if isFloor then at.Y else thrownPieces.FloorUnder(at + up, laserFx.SightParams)
	local side = up:Cross(if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis).Unit
	local across = up:Cross(side)
	for _ = 1, allowed do
		local turn = random:NextNumber(0, math.pi * 2)
		local sideways = (side * math.cos(turn) + across * math.sin(turn)) * random:NextNumber(0, Tune.BRICK_SIDE)
		local velocity = up * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max) + sideways
		thrownPieces.Throw(pool, bricks[random:NextInteger(1, #bricks)], color, at + up * 0.6, velocity, floor)
	end
end

-- The surface it burns this frame: the scorch written along the way its end moved, the first touch's landing, the
-- pulse, and the bricks.
local function burnSurface(beam: TBeam, wall: RaycastResult, at: Vector3, now: number, dt: number)
	local normal = wall.Normal
	local impact = beam.Rig.Impact
	impact.Attachment.CFrame = kitLayers.Aimed(at, normal)
	local last = beam.BurnedAt
	if not last then
		if now - beam.LandedAt >= Tune.LAND_SECONDS then
			burst("Land", Tune.LAND, at, normal)
			SoundsCore.PlayWorldNamed(SOUND_GROUP, "Land", at)
		end
		beam.LandedAt = now
	end
	pour(beam, impact, Tune.IMPACT_RATES, dt)
	if now >= beam.PulseAt then
		beam.PulseAt = now + Tune.PULSE_SECONDS
		emit(impact, "Pulse", 1)
	end

	local moved = if last then (at - last).Magnitude else 0
	beam.ScorchOwed += math.max(moved / Tune.SCORCH_STEP, Tune.SCORCH_RATE * dt)
	local scorches = math.floor(beam.ScorchOwed)
	beam.ScorchOwed -= scorches
	scorches = math.min(scorches, Tune.MARKS_A_FRAME)
	local isBridged = last ~= nil and moved < Tune.MARK_BRIDGE
	local from = if isBridged then last :: Vector3 else at
	if not isBridged then scorches = math.min(scorches, 1) end
	for index = 1, scorches do
		lay(from:Lerp(at, index / scorches), normal, now)
	end

	beam.BricksOwed += Tune.BRICKS_RATE * dt
	local count = math.floor(beam.BricksOwed)
	beam.BricksOwed -= count
	tearBricks(wall.Instance, at, normal, count)
	beam.BurnedAt = at
	beam.BurnNormal = normal
end

-- A turn whose X axis is `way` (a unit), its roll any: the ribbons face the camera.
local function alongX(way: Vector3): CFrame
	local side = way:Cross(Vector3.yAxis)
	if side.Magnitude < 1e-3 then side = way:Cross(Vector3.xAxis) end
	local up = side.Unit:Cross(way)
	return CFrame.fromMatrix(Vector3.zero, way, up)
end

-- One beam a frame on. False once it has let go and collapsed.
local function stepBeam(beam: TBeam, now: number, dt: number): boolean
	local muzzle = beam.Muzzle
	local isAlive = muzzle.Parent ~= nil and muzzle:IsDescendantOf(Workspace)
	if beam.EndedAt == 0 then
		local letGoAfter = if beam.IsOwn then Tune.OWN_LET_GO else Tune.OTHER_LET_GO
		if not isAlive then
			beam.EndedAt = now - Tune.COLLAPSE_SECONDS
		elseif now - beam.TickAt > letGoAfter then
			letGo(beam, now)
		end
	end
	if beam.EndedAt > 0 and now - beam.EndedAt >= Tune.COLLAPSE_SECONDS then return false end
	if beam.EndedAt > 0 then
		local hum = beam.Hum
		if hum then hum.Volume = beam.HumVolume * math.max(0, 1 - (now - beam.EndedAt) / Tune.HUM_FADE_SECONDS) end
		stepSizzle(beam, false, dt)
	end
	if not isAlive then return false end

	hang(beam)
	local isOn = beam.EndedAt == 0
	if isOn then beam.Heat = math.min(1, beam.Heat + dt / Tune.HEAT_SECONDS) end
	if not beam.IsOwn then beam.Aim = beam.Aim:Lerp(beam.Target, 1 - math.exp(-Tune.AIM_RATE * dt)) end

	-- The server's line: from the eye toward the aim, to the arena or the gun's range. Drawn from the crystal.
	local toAim = beam.Aim - beam.Eye
	local direction = if toAim.Magnitude > 1e-3 then toAim.Unit else muzzle.WorldCFrame.LookVector
	local wall, distance = sightCast(beam.Eye, direction * beam.Gun.Range, laserFx.SightParams)
	local stop = beam.Eye + direction * distance
	local start = muzzle.WorldPosition
	local reach = math.min(1, (now - beam.StartedAt) / Tune.IGNITE_SECONDS)
	local shown = start:Lerp(stop, 1 - (1 - reach) ^ 2)
	local rig = beam.Rig
	local length = (shown - start).Magnitude
	-- Its curve: out of the crystal along `leave`, into its end along its straight line (a Beam leaves Attachment0
	-- along its X axis and comes in to Attachment1 along its X axis). Straight, the ends keep no turn.
	local pose = beam.Pose
	local leave = if pose then shotBend(start, beam.Aim, pose, shown, Tune.MAX_BEND) else nil
	local holder = rig.C0.Parent
	local holderFrame = if holder and holder:IsA("BasePart") then holder.CFrame else CFrame.identity
	local leaveTurn = if leave then alongX(holderFrame:VectorToObjectSpace(leave)) else CFrame.identity
	local endTurn = if leave then alongX((shown - start) / length) else CFrame.identity
	rig.A0.CFrame = leaveTurn + muzzle.Position
	rig.A1.CFrame = endTurn + shown
	local curve = if leave then length * Tune.BEND_REACH else 0
	for _, ribbon in rig.Ribbons do
		if ribbon.CurveSize0 ~= curve then
			ribbon.CurveSize0 = curve
			ribbon.CurveSize1 = curve
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		local eyeAt = camera.CFrame.Position
		local lift = (eyeAt - start).Unit * Tune.CORE_LIFT
		rig.C0.CFrame = leaveTurn + muzzle.Position + holderFrame:VectorToObjectSpace(lift)
		rig.C1.CFrame = endTurn + shown + (eyeAt - shown).Unit * Tune.CORE_LIFT
	end
	drawRibbons(beam, now, length)
	if not isOn then return true end

	-- The crystal blazing, and its light.
	pour(beam, muzzleLayers(beam), Tune.MUZZLE_RATES, dt)
	local muzzleLight = rig.MuzzleLight
	if muzzleLight then
		muzzleLight.Enabled = isNear(start)
		muzzleLight.Brightness = Tune.MUZZLE_LIGHT.X * flicker()
	end

	-- Along it: rings racing down it that die where it stops, and pixels shed off it.
	if length > 1 then
		local line = rig.Line
		line.Attachment.CFrame = kitLayers.Aimed(start, shown - start)
		local rings = line.Emitters.Rings
		if rings then
			local life = math.max(0.02, length / Tune.RING_SPEED)
			if math.abs(rings.Lifetime.Min - life) > 0.01 then rings.Lifetime = NumberRange.new(life) end
		end
		pourOne(beam, line, "Rings", Tune.RING_RATE, dt)
		pourOne(beam, line, "Shed", Tune.SHED_RATE * length / 50, dt)
	end

	-- Where it stops: burning a surface, or running out in the air.
	local impactLight = rig.ImpactLight
	if wall and reach >= 1 then
		local at = stop + wall.Normal * Tune.LIFT
		burnSurface(beam, wall, at, now, dt)
		stepSizzle(beam, true, dt)
		if impactLight then
			impactLight.Enabled = isNear(at)
			impactLight.Brightness = Tune.IMPACT_LIGHT.X * flicker()
		end
	else
		beam.BurnedAt = nil
		stepSizzle(beam, false, dt)
		if impactLight then impactLight.Enabled = false end
		if reach >= 1 then
			local air = rig.Air
			air.Attachment.CFrame = CFrame.new(stop)
			pour(beam, air, Tune.AIR_RATES, dt)
		end
	end

	return true
end

-- The scorches still hot give off embers, flame and smoke: the trail's rate over all of them, fewer as they cool,
-- thrown from a few picked at random each frame.
local function stepTrail(now: number, dt: number)
	table.clear(liveMarks)
	local live = 0
	local heat = 0
	for _, mark in marks do
		local age = now - mark.Born
		if age >= Tune.TRAIL_SECONDS then continue end
		live += 1
		liveMarks[live] = mark
		heat += 1 - age / Tune.TRAIL_SECONDS
	end
	if live == 0 then return end

	trailOwed += math.min(heat * Tune.TRAIL_PER_MARK, Tune.TRAIL_MAX) * dt
	local count = math.floor(trailOwed)
	trailOwed -= count
	for _ = 1, math.min(count, Tune.TRAIL_PLACES) do
		local mark = liveMarks[random:NextInteger(1, live)]
		local layers = kitLayers.Place(kit, "Trail", mark.At, mark.Up)
		emit(layers, "Embers", 1)
		emit(layers, "Flame", 1)
		if random:NextNumber() < Tune.TRAIL_SMOKE then emit(layers, "Smoke", 1) end
	end
end

function laserFx.Step()
	local now = heldFx.Now()
	local dt = math.min(now - steppedAt, 0.1)
	steppedAt = now
	for shooter, beam in beams do
		local beamDt = now - beam.SteppedAt
		beam.SteppedAt = now
		if stepBeam(beam, now, math.min(beamDt, 0.1)) then continue end
		release(beam.Rig)
		stopSounds(beam)
		beams[shooter] = nil
	end

	if now - markedAt < Tune.TRAIL_SECONDS then
		stepTrail(now, dt)
	else
		trailOwed = 0
	end
	if pieces then thrownPieces.Step(pieces) end
	kitLayers.EndFrame(kit)
	table.clear(markTurns)
end

return laserFx
