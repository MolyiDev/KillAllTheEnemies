-- The ten eggs on the Red Queen's back in her fight: the cluster that goes next growing restless as her health nears its
-- quarter, swelling and bursting one after another, each throwing out one of her young, and swelling back out of its torn
-- cup. Whole and quiet they are her own skinned mesh and cost nothing. From a cluster's first stir until every egg is
-- whole again they are ten loose meshes of the very same shape (Models.QueenStory.RedEggs, by
-- Assets/models/Bosses/Spider/story/fight/eggs.py) that ride her spine's bones, swell and tear on bones of their own, and
-- may glow: nothing is written on her body but that one mesh's Transparency, once each way.
-- BossController says what the server says, and steps it on the enemies' clock after her bones are posed. An egg's number
-- is the server's (0 to 9).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local creatureFx = require(script.Parent.creatureFx)
local redQueenSounds = require(script.Parent.redQueenSounds)
local silkLine = require(script.Parent.silkLine)
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)

local redQueenEggs = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PARK = CFrame.new(0, -400, 0)
local MODEL = "RedEggs"
local EGGS = 10
local PETALS = 3
local CLUSTERS = BossesCore.RED_EGGS
-- When each egg of a cluster goes, in order, seconds into her clip as authored
-- (Assets/models/Bosses/Spider/story/fight/clips.json, EggBurst1 to 3).
local BURSTS = table.freeze({ 0.75, 0.95, 1.15, 1.3 })
-- The sizes a burst is heard in (redQueenSounds' EggBurst1 to 4).
local SIZES = 4

local Tune = table.freeze({
	-- A cluster stirs from this share of her health over its quarter, harder the nearer it is.
	STIR_FROM = 0.075,
	-- What pushes from inside: how often, how far it bulges the shell (a share of the egg's width), and how long it is
	-- there, sliding round as it goes.
	PUSH_EVERY = NumberRange.new(0.35, 0.95),
	PUSH = 0.42,
	PUSH_SECONDS = 0.55,
	-- A swell of 1: the shell this much wider and this much taller, shares of its own.
	WIDER = 0.3,
	TALLER = 0.24,
	-- An egg about to go swells over SWELL seconds, shivers, shows light through its seams for CRACK, is drawn in for
	-- the last BREATH, and bursts. One the server never threw bursts empty this long after its beat.
	SWELL = 0.7,
	SHIVER = 0.11,
	SHIVER_HZ = 17,
	CRACK = 0.17,
	CRACKED = 0.2,
	BREATH = 0.05,
	LATE = 0.35,
	-- The shell: two petals fly, one is torn back and hangs over the cup.
	SHELL_OUT = NumberRange.new(13, 21),
	SHELL_UP = NumberRange.new(20, 31),
	SHELL_SPIN = NumberRange.new(8, 15),
	SHELL_FALL = 88,
	SHELL_LIES = 0.7,
	SHELL_SINK = 2.6,
	PEELED = 2.15,
	PEEL_SECONDS = 0.26,
	-- The torn cup's paint, dying down over COOL seconds, and how much brighter an egg about to burst is.
	COLD = 0.42,
	COOL = 1.6,
	HOT = 3,
	GLOW_STEP = 0.5,
	GLOW_EVERY = 0.06,
	-- Growing back: this many beats, each pushing it a little too far; one egg after another by STAGGER of the time.
	BEATS = 5,
	STAGGER = 0.35,
	-- One in the air: over and over this many times; its thread parts at THREAD_PARTS of the way.
	TURNS = 1,
	-- It comes out of its egg head first, from this deep in her, over this share of the way.
	DEEP = 2,
	OUT = 0.09,
	THREAD_PARTS = 0.6,
	THREAD_LENGTHS = 12,
	THREAD_THICK = 0.1,
	SHED_EVERY = 0.045,
	-- Down: it gives at the knees for LAND, shakes itself for SHAKE, and goes (the server holds it as long).
	LAND = 0.14,
	SHAKE = 0.31,
	SHAKE_HZ = 8,
	SHAKE_TURN = 0.3,
	PIECES = 30,
	COPIES = 4,
	-- How soon the cry of one killed in the air is let go of.
	HUSH = 0.15,
})

type TSeat = { Bone: string, Frame: CFrame, Tall: number, Wide: number }
-- An egg's own frame (+Y its way out, the origin its foot) on the bone it sits on, as eggs.py prints it.
local function seat(
	bone: string,
	x: number,
	y: number,
	z: number,
	sideX: number,
	sideY: number,
	sideZ: number,
	wayX: number,
	wayY: number,
	wayZ: number,
	tall: number,
	wide: number
): TSeat
	return table.freeze({
		Bone = bone,
		Frame = CFrame.fromMatrix(
			Vector3.new(x, y, z),
			Vector3.new(sideX, sideY, sideZ),
			Vector3.new(wayX, wayY, wayZ)
		),
		Tall = tall,
		Wide = wide,
	})
end
local SEATS: { TSeat } = table.freeze({
	seat("Spine2", -0.150, 0.520, -0.301, -0.996, 0.046, -0.075, 0.000, 0.852, 0.524, 2.05, 0.80),
	seat("Spine2", -1.625, 0.189, -0.466, -0.792, -0.607, 0.062, -0.477, 0.679, 0.559, 1.55, 0.61),
	seat("Spine3", 0.741, 0.085, -0.222, -0.866, 0.407, -0.289, 0.257, 0.861, 0.440, 2.50, 0.98),
	seat("Spine3", -0.848, 0.135, -0.307, -0.902, -0.379, 0.205, -0.261, 0.859, 0.439, 2.30, 0.90),
	seat("Spine4", -0.050, 0.498, 0.416, -0.996, -0.036, 0.085, 0.000, 0.920, 0.391, 2.70, 1.06),
	seat("Spine4", 0.825, -0.364, -0.196, -0.852, 0.016, 0.524, 0.264, 0.877, 0.403, 2.80, 1.10),
	seat("Spine4", -0.969, -0.429, -0.258, -0.835, -0.417, 0.358, -0.263, 0.876, 0.405, 2.95, 1.16),
	seat("Spine5", -0.050, 0.720, 0.488, -0.999, -0.008, 0.032, -0.000, 0.970, 0.243, 2.50, 0.98),
	seat("Spine5", 0.772, -0.769, -0.164, -0.905, 0.183, 0.384, 0.289, 0.927, 0.238, 2.62, 1.03),
	seat("Spine5", -0.881, -0.791, -0.157, -0.919, -0.199, -0.340, -0.289, 0.927, 0.238, 2.45, 0.96),
})

-- What swells under a petal: its left, middle, right and tip. Out is its way off the egg's middle, Place where round the
-- egg it is (0 to 6): both are shared with the petal beside it, or a swell would open the seam between them.
type TBelly = { Bone: Bone, Rest: Vector3, Out: Vector3, Place: number, Folded: Vector3 }
type TFlight = {
	At: Vector3,
	Velocity: Vector3,
	Turned: CFrame,
	Axis: Vector3,
	Spin: number,
	Floor: number,
	LiesFrom: number?,
	HasBounced: boolean,
}
-- Its joint is at the cup's rim (Rest), and it turns out about Hinge.
type TPetal = {
	Bone: Bone,
	Rest: Vector3,
	Out: Vector3,
	Hinge: Vector3,
	Belly: { TBelly },
	Tip: TBelly,
	Flight: TFlight?,
}
type TEgg = {
	Part: MeshPart,
	Surface: SurfaceAppearance?,
	Strength: number,
	-- From its foot's frame to the mesh's own.
	Middle: CFrame,
	Seat: TSeat,
	Host: Bone?,
	Petals: { TPetal },
	-- "Open": its shell is off.
	State: "Quiet" | "Swell" | "Open" | "Grow",
	-- The clock its state began (or begins: Grow), when it bursts, and how long it takes to grow.
	At: number,
	BurstAt: number,
	Seconds: number,
	-- Which of the show's bursts it is, the last always SIZES: each is heard bigger than the one before. Its swelling is
	-- heard already.
	Size: number,
	IsHeard: boolean,
	-- Its shell is not as at rest.
	IsPosed: boolean,
	-- The last push from inside: when, where round it, how far it slides; and the clock of the next.
	Pushed: number,
	PushPlace: number,
	PushTurn: number,
	NextPush: number,
	-- Its glow and its tone as last written.
	Shone: number,
	ShoneAt: number,
	Toned: number,
	-- Its foot's frame as drawn this frame.
	Frame: CFrame,
}
type TBrood = { Model: Model, Skinned: MeshPart?, Eggs: { TEgg }?, Burst: number }
type TYoung = {
	Id: number,
	Egg: TEgg?,
	-- Where it lands; the server's line there, and how far off its start the egg is drawn.
	Spot: Vector3,
	From: vector,
	To: vector,
	Off: Vector3,
	-- The way its egg let it out, and how far that has its nose up.
	Way: Vector3,
	Rise: number,
	Seconds: number,
	At: number,
	Yaw: number,
	Thread: silkLine.TLine?,
	NextShed: number,
	HasLanded: boolean,
	Last: Vector3,
	Cry: Sound?,
}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
-- Her silk's own tone, for the thread each of them trails.
local SILK: silkLine.TLook = table.freeze({
	Name = "RedQueen",
	Color = Color3.fromRGB(236, 128, 116),
	Material = Enum.Material.Neon,
})
local SHELL = table.freeze({ Color3.fromRGB(236, 104, 84), Color3.fromRGB(168, 38, 48), Color3.fromRGB(110, 22, 46) })

local broods: { [number]: TBrood } = {}
local young: { TYoung } = {}
-- A set of loose eggs built and on nobody's back, and one being built.
local spare: { TEgg }? = nil
local building: { TEgg } = {}
local folder: Folder? = nil
local hasWarned = false
local clock = 0
local steppedAt = -1
local random = Random.new()
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}
local pieces: thrownPieces.TPool? = nil
local chip: BasePart? = nil
local throwers: { { At: Attachment, Layers: { [string]: ParticleEmitter } } } = {}
local thrower = 0
local lamp: PointLight? = nil
local lampPeak, lampFrom, lampSeconds = 0, -10, 1

-- ============================== What it throws ==============================

local function newThrower()
	local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
	local host = burstHost.New("RedQueenEgg")
	local layers: { [string]: ParticleEmitter } = {}
	local function layer(name: string, texture: string): ParticleEmitter
		local emitter = creatureFx.NewEmitter(name, texture, host)
		emitter.EmissionDirection = Enum.NormalId.Top
		layers[name] = emitter
		return emitter
	end

	-- The egg's shell in bits, thrown the way it opens: dry, never what was in it (red bits out of it read as blood).
	local bits = layer("Shell", SPRITES.BLOCK)
	bits.SpreadAngle = Vector2.new(27, 27)
	bits.Lifetime = NumberRange.new(0.55, 1.05)
	bits.Speed = NumberRange.new(20, 52)
	bits.Drag = 1.5
	bits.Acceleration = Vector3.new(0, -66, 0)
	bits.Size = numbers({ 0, 0.8, 0.2, 1.35, 0.7, 1, 1, 0 })
	bits.Color = ramp(C.SILK, C.BONE, C.BONE_DEEP)
	bits.LightEmission = 0

	-- Its silk torn open: long and thick, gone before it turns down.
	local torn = layer("Silk", SPRITES.BLOCK)
	torn.SpreadAngle = Vector2.new(34, 34)
	torn.Orientation = Enum.ParticleOrientation.VelocityParallel
	torn.Squash = numbers({ 0, -3, 1, -1.8 })
	torn.Lifetime = NumberRange.new(0.14, 0.24)
	torn.Speed = NumberRange.new(42, 78)
	torn.Drag = 3
	torn.Size = numbers({ 0, 1.15, 1, 0.4 })
	torn.Color = ramp(C.SILK, C.SILK, C.SILK_DEEP)
	torn.LightEmission = 0.6
	torn.Brightness = 1.8

	local heart = layer("Heart", SPRITES.SOFT)
	heart.Lifetime = NumberRange.new(0.18, 0.24)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 8, 0.3, 6, 1, 2 })
	heart.Transparency = numbers({ 0, 0.4, 1, 1 })
	heart.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP)
	heart.LightEmission = 1
	heart.ZOffset = 1.5

	-- A light through its shell as it stirs.
	local stirred = layer("Stir", SPRITES.SOFT)
	stirred.Lifetime = NumberRange.new(0.3, 0.4)
	stirred.Speed = NumberRange.new(0)
	stirred.Size = numbers({ 0, 3, 0.4, 6, 1, 4 })
	stirred.Transparency = numbers({ 0, 1, 0.4, 0.55, 1, 1 })
	stirred.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP)
	stirred.LightEmission = 1
	stirred.ZOffset = 1.2

	local flakes = layer("Flakes", SPRITES.BLOCK)
	flakes.SpreadAngle = Vector2.new(80, 80)
	flakes.Lifetime = NumberRange.new(0.4, 0.7)
	flakes.Speed = NumberRange.new(4, 13)
	flakes.Acceleration = Vector3.new(0, -48, 0)
	flakes.Size = numbers({ 0, 0.5, 0.3, 0.62, 1, 0 })
	flakes.Color = ramp(C.BONE, C.BONE_DEEP)
	flakes.LightEmission = 0

	-- Its dust, left hanging over the cup.
	local steam = layer("Steam", SPRITES.PUFF)
	steam.SpreadAngle = Vector2.new(24, 24)
	steam.Lifetime = NumberRange.new(0.7, 1.2)
	steam.Speed = NumberRange.new(5, 12)
	steam.Drag = 2.2
	steam.Size = numbers({ 0, 0.9, 0.4, 2.3, 1, 3.2 })
	steam.Transparency = numbers({ 0, 0.3, 0.5, 0.6, 1, 1 })
	steam.Color = ramp(C.SILK, C.BONE, C.BONE_DEEP)
	steam.LightEmission = 0.1

	-- What one of them lands in: thrown low and out over the floor, with the floor's own dust.
	local scatter = layer("Scatter", SPRITES.BLOCK)
	scatter.SpreadAngle = Vector2.new(74, 74)
	scatter.Lifetime = NumberRange.new(0.35, 0.65)
	scatter.Speed = NumberRange.new(12, 26)
	scatter.Drag = 1.4
	scatter.Acceleration = Vector3.new(0, -62, 0)
	scatter.Size = numbers({ 0, 0.6, 0.25, 0.95, 1, 0 })
	scatter.Color = ramp(C.BONE, C.BONE_DEEP)
	scatter.LightEmission = 0

	local dust = layer("Dust", SPRITES.PUFF)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Lifetime = NumberRange.new(0.5, 0.85)
	dust.Speed = NumberRange.new(6, 14)
	dust.Drag = 5
	dust.Size = numbers({ 0, 0.8, 0.3, 1.9, 1, 2.7 })
	dust.Transparency = numbers({ 0, 0.25, 0.5, 0.5, 1, 1 })
	dust.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
	dust.LightEmission = 0

	throwers[#throwers + 1] = { At = host, Layers = layers }
end

-- The layers of its next copy, at `at` and thrown along `way` (up with none): an emitter thrown from two places in one
-- frame draws at one of them.
local function throwAt(at: Vector3, way: Vector3?): { [string]: ParticleEmitter }
	while #throwers < Tune.COPIES do
		newThrower()
	end
	thrower = thrower % Tune.COPIES + 1
	local it = throwers[thrower]
	burstHost.Place(
		it.At,
		if way and math.abs(way.Unit.Y) < 0.999
			then CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
			else CFrame.new(at)
	)
	return it.Layers
end

-- A chip of its shell, built once.
local function shellTemplate(): BasePart
	local found = chip
	if found then return found end
	local made = Instance.new("Part")
	made.Name = "Shell"
	made.Size = Vector3.new(0.9, 0.5, 0.7)
	made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
	made.CastShadow = false
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Inlet
	chip = made
	return made
end

local function throwShell(at: Vector3, way: Vector3, floorY: number, count: number)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local pool = pieces or thrownPieces.NewPool("RedEggShell", Tune.PIECES)
	pieces = pool
	local wanted = math.round(count * math.max(fxBudget.Share(), 0.5))
	for i = 1, thrownPieces.Allowed(pool, wanted, (camera.Focus.Position - at).Magnitude) do
		local angle = (i + random:NextNumber(-0.35, 0.35)) / count * 2 * math.pi
		local around = Vector3.new(math.sin(angle), 0, math.cos(angle))
		thrownPieces.Throw(
			pool,
			shellTemplate(),
			SHELL[(i - 1) % #SHELL + 1],
			at + around * 0.4,
			around * random:NextNumber(6, 15) + way * random:NextNumber(14, 26) + UP * random:NextNumber(4, 12),
			floorY
		)
	end
end

local function newLamp(): PointLight
	local made = Instance.new("PointLight")
	made.Color = C.RED
	made.Range = 18
	made.Shadows = false
	made.Parent = creatureFx.NewHost("RedQueenEggLight")
	return made
end

local function flashLamp(at: Vector3, peak: number, seconds: number)
	local light = lamp or newLamp()
	lamp = light
	local host = light.Parent :: Attachment
	host.WorldPosition = at
	lampPeak, lampFrom, lampSeconds = peak, clock, seconds
	light.Brightness = peak
	light.Enabled = true
end

-- ============================== The loose eggs ==============================

local function holder(): Folder
	local found = folder
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "RedQueenEggs"
	made.Parent = Workspace
	folder = made
	return made
end

local function templates(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local story = if models then models:FindFirstChild("QueenStory") else nil
	local found = if story then story:FindFirstChild(MODEL) else nil
	if not found and not hasWarned then
		hasWarned = true
		warn(`[redQueenEggs] no ReplicatedStorage.Models.QueenStory.{MODEL}: the Red Queen's eggs stay whole`)
	end
	return found
end

-- Petal `k` of egg `number`, off its bones (`E3P1`, and under it `E3P1L`, M, R and T).
local function newPetal(part: MeshPart, number: number, k: number, wide: number): TPetal
	local name = `E{number}P{k}`
	local joint = part:FindFirstChild(name, true) :: Bone
	local at = joint.CFrame.Position
	local out = (at * FLAT).Unit
	local around = math.atan2(out.Z, out.X)
	-- Folded away, a petal is bunched low in its cup.
	local function under(side: string, turn: number, place: number, isTip: boolean): TBelly
		local bone = joint:FindFirstChild(name .. side) :: Bone
		local way = Vector3.new(math.cos(around + turn), 0, math.sin(around + turn))
		return {
			Bone = bone,
			Rest = at + bone.CFrame.Position,
			Out = way,
			Place = place,
			Folded = if isTip then UP * (at.Y * 0.4) else way * (wide * 0.3) + UP * (at.Y * 0.45),
		}
	end
	return {
		Bone = joint,
		Rest = at,
		Out = out,
		Hinge = UP:Cross(out),
		Belly = {
			under("L", -math.pi / 3, 2 * k - 1, false),
			under("M", 0, 2 * k, false),
			under("R", math.pi / 3, 2 * k + 1, false),
		},
		Tip = under("T", 0, 0, true),
		Flight = nil,
	}
end

-- Egg `number` (0 to 9), parked.
local function build(source: Instance, number: number): TEgg?
	local template = source:FindFirstChild(`Egg{number}`)
	if not template or not template:IsA("MeshPart") then return nil end
	local part = template:Clone()
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	local own = SEATS[number + 1]
	local petals = table.create(PETALS)
	for k = 1, PETALS do
		petals[k] = newPetal(part, number, k, own.Wide)
	end
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	part.CFrame = PARK
	part.Parent = holder()
	return {
		Part = part,
		Surface = surface,
		Strength = if surface then surface.EmissiveStrength else 1,
		Middle = part.PivotOffset:Inverse(),
		Seat = own,
		Host = nil,
		Petals = petals,
		State = "Quiet",
		At = 0,
		BurstAt = 0,
		Seconds = 1,
		Size = 1,
		IsHeard = false,
		IsPosed = false,
		Pushed = -10,
		PushPlace = 0,
		PushTurn = 0,
		NextPush = 0,
		Shone = 1,
		ShoneAt = -10,
		Toned = 1,
		Frame = PARK,
	}
end

-- Her loose eggs built ahead, one a call, unseen until a cluster stirs: true once they are (or there are none to build).
function redQueenEggs.Warm(): boolean
	if spare then return true end
	local source = templates()
	local egg = if source then build(source, #building) else nil
	if not egg then return true end
	building[#building + 1] = egg
	if #building < EGGS then return false end
	spare, building = building, {}
	return true
end

-- `times` its own glow, in a few steps, seldom: a write builds the mesh again (it is a small one of its own).
local function shine(egg: TEgg, times: number, isNow: boolean?)
	local surface = egg.Surface
	local step = math.round(times / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if not surface or egg.Shone == step then return end
	if not isNow and clock - egg.ShoneAt < Tune.GLOW_EVERY then return end
	egg.Shone, egg.ShoneAt = step, clock
	surface.EmissiveStrength = egg.Strength * step
end

local function tone(egg: TEgg, share: number)
	local step = math.round(share * 32) / 32
	local surface = egg.Surface
	if not surface or egg.Toned == step then return end
	egg.Toned = step
	surface.Color = Color3.new(step, step, step)
end

-- Its shell: swollen `swell` (1 is as big as it gets), its seams open by `open` radians, folded `folded` of the way into
-- its cup, with whatever pushes at it from inside. A petal in the air is not posed.
local function pose(egg: TEgg, swell: number, open: number, folded: number)
	local wide, tall = egg.Seat.Wide, egg.Seat.Tall
	local age = (clock - egg.Pushed) / Tune.PUSH_SECONDS
	local push = if age >= 0 and age < 1 then math.sin(math.pi * age ^ 0.6) * Tune.PUSH * wide else 0
	local place = egg.PushPlace + egg.PushTurn * age
	-- The rim goes in last and comes out first.
	local sunk = math.clamp((folded - 0.75) * 4, 0, 1)
	local lean = Vector3.zero
	for _, petal in egg.Petals do
		if petal.Flight then continue end
		local drop = petal.Out * (-wide * 0.45 * sunk) - UP * (petal.Rest.Y * 0.5 * sunk)
		petal.Bone.Transform = CFrame.fromAxisAngle(petal.Hinge, open) + drop
		for _, belly in petal.Belly do
			local apart = math.abs((belly.Place - place + PETALS) % (2 * PETALS) - PETALS)
			local pushed = push * math.max(1 - apart * 0.8, 0)
			local offset = belly.Out * (wide * Tune.WIDER * swell + pushed) + UP * (tall * 0.08 * swell)
			if folded > 0 then offset = offset:Lerp(belly.Folded - belly.Rest, folded) end
			belly.Bone.Transform = CFrame.new(offset)
			lean += belly.Out * (pushed * 0.12)
		end
	end
	for _, petal in egg.Petals do
		if petal.Flight then continue end
		local tip = petal.Tip
		local offset = UP * (tall * Tune.TALLER * swell) + lean
		if folded > 0 then offset = offset:Lerp(tip.Folded - tip.Rest, folded) end
		tip.Bone.Transform = CFrame.new(offset)
	end
	egg.IsPosed = true
end

local function rest(egg: TEgg)
	if not egg.IsPosed then return end
	for _, petal in egg.Petals do
		petal.Flight = nil
		petal.Bone.Transform = CFrame.identity
		petal.Tip.Bone.Transform = CFrame.identity
		for _, belly in petal.Belly do
			belly.Bone.Transform = CFrame.identity
		end
	end
	egg.IsPosed = false
end

-- ============================== On her back ==============================

-- Her skinned eggs swapped for the loose ones, nil while those are not in the place.
local function takeOut(brood: TBrood): { TEgg }?
	if brood.Eggs then return brood.Eggs end
	local isBuilt = false
	while not isBuilt do
		isBuilt = redQueenEggs.Warm()
	end
	local eggs = spare
	if not eggs then return nil end
	spare = nil
	for _, egg in eggs do
		local host = brood.Model:FindFirstChild(egg.Seat.Bone, true)
		egg.Host = if host and host:IsA("Bone") then host else nil
		egg.State, egg.At = "Quiet", clock
		egg.NextPush = 0
	end
	brood.Eggs = eggs
	if brood.Skinned then brood.Skinned.Transparency = 1 end
	return eggs
end

local function putBack(brood: TBrood)
	local eggs = brood.Eggs
	if not eggs then return end
	brood.Eggs = nil
	if brood.Skinned then brood.Skinned.Transparency = 0 end
	for _, egg in eggs do
		rest(egg)
		shine(egg, 1, true)
		tone(egg, 1)
		egg.State, egg.Host = "Quiet", nil
		egg.Part.CFrame = PARK
	end
	if not spare then
		spare = eggs
		return
	end
	for _, egg in eggs do
		egg.Part:Destroy()
	end
end

local function broodOf(id: number, model: Model?): TBrood?
	local brood = broods[id]
	if brood and brood.Model == model then return brood end
	-- Her rig was made again, or is gone.
	if brood then putBack(brood) end
	if not model then return nil end
	local skinned = model:FindFirstChild("Eggs")
	local made: TBrood = {
		Model = model,
		Skinned = if skinned and skinned:IsA("MeshPart") then skinned else nil,
		Eggs = nil,
		Burst = if brood then brood.Burst else 0,
	}
	broods[id] = made
	return made
end

-- The eggs of quarter `cluster` (1 to 3) of `id`'s go, her clip `tempo` times as long as authored.
function redQueenEggs.Burst(id: number, cluster: number, tempo: number)
	local brood = broodOf(id, EnemiesController.GetModel(id) :: any)
	local numbers = CLUSTERS[cluster]
	if not brood or not numbers then return end
	brood.Burst = math.max(brood.Burst, cluster)
	local eggs = takeOut(brood)
	if not eggs then return end
	for order, number in numbers do
		local egg = eggs[number + 1]
		rest(egg)
		egg.State, egg.At = "Swell", clock
		egg.BurstAt = clock + BURSTS[order] * tempo
		egg.Size = SIZES - #numbers + order
		egg.IsHeard = false
	end
end

-- An egg gives: its shell is thrown off it along its own way out, and what was in it after it.
local function burst(egg: TEgg)
	local frame, own = egg.Frame, egg.Seat
	local way = frame.UpVector
	local mouth = frame * Vector3.new(0, own.Tall * 0.5, 0)
	local floorY = thrownPieces.FloorUnder(mouth)
	egg.State, egg.At = "Open", clock

	-- The petal lowest on her is torn back and stays: that one hangs.
	local kept, lowest = 1, math.huge
	for k, petal in egg.Petals do
		local drop = frame:VectorToWorldSpace(petal.Out).Y
		if drop >= lowest then continue end
		kept, lowest = k, drop
	end
	for k, petal in egg.Petals do
		for _, belly in petal.Belly do
			belly.Bone.Transform = CFrame.new(belly.Out * (own.Wide * 0.1))
		end
		petal.Tip.Bone.Transform = CFrame.new(petal.Out * (own.Wide * 0.25))
		if k == kept then continue end
		petal.Flight = {
			At = frame * petal.Rest,
			Velocity = frame:VectorToWorldSpace(petal.Out) * random:NextNumber(Tune.SHELL_OUT.Min, Tune.SHELL_OUT.Max)
				+ way * random:NextNumber(Tune.SHELL_UP.Min, Tune.SHELL_UP.Max),
			Turned = frame.Rotation,
			Axis = (frame:VectorToWorldSpace(petal.Hinge) + random:NextUnitVector() * 0.35).Unit,
			Spin = random:NextNumber(Tune.SHELL_SPIN.Min, Tune.SHELL_SPIN.Max),
			Floor = floorY,
			LiesFrom = nil,
			HasBounced = false,
		}
	end
	egg.IsPosed = true

	shine(egg, Tune.HOT, true)
	flashLamp(mouth + way * 1.5, 0.8, 0.3)
	local layers = throwAt(mouth, way)
	fxBudget.Emit(layers.Heart, 1, mouth)
	fxBudget.Emit(layers.Shell, 30, mouth)
	fxBudget.Emit(layers.Silk, 14, mouth)
	fxBudget.Emit(layers.Steam, 4, mouth)
	creatureFx.Burst("Core", 1, mouth + way * 0.6)
	creatureFx.Burst("Bone", 7, mouth, way)
	throwShell(mouth, way, floorY, 6)
	redQueenSounds.Play(`EggBurst{egg.Size}`, mouth)
	creatureFx.Shake(mouth, 1.3, 70)
	-- A second, smaller burst as the rest of it comes up.
	creatureFx.Later(0.09, function()
		if egg.State ~= "Open" then return end
		local again = egg.Frame * Vector3.new(0, own.Tall * 0.35, 0)
		local second = throwAt(again, egg.Frame.UpVector)
		fxBudget.Emit(second.Shell, 11, again)
		fxBudget.Emit(second.Flakes, 8, again)
	end)
end

-- Where its thread is stuck in its torn cup.
local function cupOf(egg: TEgg): Vector3
	return egg.Frame * Vector3.new(0, egg.Seat.Tall * 0.3, 0)
end

local function toVector3(at: vector): Vector3
	return Vector3.new(at.x, at.y, at.z)
end

-- Where a thrown one is drawn now, nil once it is let go: heels over head in the air, then down on its feet, giving at
-- the knees, then shaking what it was born in off itself.
local function youngFrame(it: TYoung): CFrame?
	local age = clock - it.At
	local share = age / it.Seconds
	local turned = CFrame.Angles(0, it.Yaw, 0)
	if share < 1 then
		-- Off the egg as drawn, onto the server's line by half way.
		local left = 1 - math.min(share * 2, 1)
		local at = toVector3(BossesCore.EggPoint(it.From, it.To, share)) + it.Off * (left * left)
		local turn = -it.Rise + (1 - (1 - share) ^ 1.6) * (Tune.TURNS * 2 * math.pi + it.Rise)
		at -= it.Way * (Tune.DEEP * math.max(1 - share / Tune.OUT, 0))
		-- Its row is its feet: it turns about its middle, a stud and a half up.
		local lift = 1.5 * math.min(share * 6, (1 - share) * 6, 1)
		return CFrame.new(at + UP * lift) * turned * CFrame.Angles(turn, 0, 0) * CFrame.new(0, -lift, 0)
	end

	local down = age - it.Seconds
	if down < Tune.LAND then
		local give = math.sin(math.pi * down / Tune.LAND)
		return CFrame.new(it.Spot - UP * (0.55 * give)) * turned * CFrame.Angles(0.2 * give, 0, 0)
	end
	local shaken = (down - Tune.LAND) / Tune.SHAKE
	if shaken >= 1 then return nil end
	local fade = math.sin(math.pi * shaken)
	local swing = math.sin((down - Tune.LAND) * Tune.SHAKE_HZ * 2 * math.pi) * fade
	return CFrame.new(it.Spot + UP * (0.25 * fade)) * turned * CFrame.Angles(0, swing * Tune.SHAKE_TURN, swing * 0.22)
end

-- Egg `number` of `id`'s bursts now, and body `youngId` is thrown out of it, from `from` by the server, onto `to` in
-- `seconds`.
function redQueenEggs.Throw(id: number, number: number, from: Vector3, to: Vector3, seconds: number, youngId: number)
	local brood = broodOf(id, EnemiesController.GetModel(id) :: any)
	local eggs = if brood then takeOut(brood) else nil
	local egg = if eggs then eggs[number + 1] else nil
	local at, way = from, UP
	if egg and egg.Host then
		egg.Frame = egg.Host.TransformedWorldCFrame * egg.Seat.Frame
		at, way = egg.Frame * Vector3.new(0, egg.Seat.Tall * 0.4, 0), egg.Frame.UpVector
		if egg.State ~= "Open" then burst(egg) end
	end
	if not EnemiesController.GetPosition(youngId) then return end

	local it: TYoung = {
		Id = youngId,
		Egg = egg,
		From = vector.create(from.X, from.Y, from.Z),
		To = vector.create(to.X, to.Y, to.Z),
		Spot = to,
		Off = at - from,
		Way = way,
		Rise = math.asin(math.clamp(way.Y, -1, 1)),
		Seconds = math.max(seconds, 0.1),
		At = clock,
		Yaw = math.atan2(to.X - at.X, to.Z - at.Z),
		Thread = silkLine.New(silkLine.LengthsAt(at, Tune.THREAD_LENGTHS), Tune.THREAD_THICK, SILK),
		NextShed = 0,
		HasLanded = false,
		Last = at,
		Cry = nil,
	}
	it.Cry = redQueenSounds.Play("YoungFlies", at, nil, {
		Follow = function()
			return it.Last
		end,
	})
	young[#young + 1] = it
	EnemiesController.Drive(youngId, function(): CFrame?
		return youngFrame(it)
	end)
end

-- Every open egg of `id`'s swells back out of its cup over `seconds`; whole at once in none (she fell meanwhile).
function redQueenEggs.Grow(id: number, seconds: number)
	local brood = broods[id]
	local eggs = if brood then brood.Eggs else nil
	if not brood or not eggs then return end
	if seconds <= 0 then
		putBack(brood)
		return
	end
	local count, order = 0, 0
	for _, egg in eggs do
		if egg.State == "Open" then
			count += 1
		end
	end
	-- One cue for all of them, its beats theirs.
	local middle = eggs[#eggs // 2].Frame.Position
	if count > 0 then redQueenSounds.Play("EggsGrow", middle, id) end
	for _, egg in eggs do
		if egg.State ~= "Open" then continue end
		egg.State = "Grow"
		egg.At = clock + seconds * Tune.STAGGER * order / count
		egg.Seconds = seconds * (1 - Tune.STAGGER)
		order += 1
	end
end

-- Her loose eggs put away and her own ten shown whole: she dies, a scene takes her body, she is gone. What is in the air
-- flies on.
function redQueenEggs.Clear(id: number)
	local brood = broods[id]
	if not brood then return end
	broods[id] = nil
	putBack(brood)
end

-- ============================== Each frame ==============================

-- What is in a restless egg pushes at its shell now and then, more the nearer its time (`hard`, 0 to 1).
local function stir(egg: TEgg, hard: number)
	if clock < egg.NextPush then return end
	local wait = random:NextNumber(Tune.PUSH_EVERY.Min, Tune.PUSH_EVERY.Max) * (1.5 - hard)
	-- The first waits its turn, or the whole cluster would twitch as one.
	local isFirst = egg.NextPush == 0
	egg.NextPush = clock + (if isFirst then wait * random:NextNumber(0.1, 1) else Tune.PUSH_SECONDS * 0.7 + wait)
	if isFirst then return end
	egg.Pushed = clock
	egg.PushPlace = random:NextNumber(0, 2 * PETALS)
	egg.PushTurn = random:NextNumber(0.7, 1.7) * (if random:NextNumber() < 0.5 then -1 else 1)
	local at = egg.Frame * Vector3.new(0, egg.Seat.Tall * 0.6, 0)
	local layers = throwAt(at, egg.Frame.UpVector)
	fxBudget.Emit(layers.Stir, 1, at)
	redQueenSounds.Play("EggStir", at, nil, { Volume = 0.6 + 0.4 * hard })
	if hard < 0.4 then return end
	fxBudget.Emit(layers.Flakes, 2, at)
	fxBudget.Emit(layers.Steam, 1, at)
end

-- About to go: swollen more and more, shivering, light through its seams, a breath in, and off.
local function stepSwell(egg: TEgg)
	local left = egg.BurstAt - clock
	local lead = redQueenSounds.Build("EggSwell")
	if not egg.IsHeard and left <= lead then
		egg.IsHeard = true
		redQueenSounds.Play("EggSwell", egg.Frame.Position, nil, { Skipped = lead - left })
	end
	local u = math.clamp(1 - left / Tune.SWELL, 0, 1)
	local swell = u * u * (3 - 2 * u)
	local cracked = math.clamp(1 - (left - Tune.BREATH) / Tune.CRACK, 0, 1)
	if left < Tune.BREATH then
		swell *= 0.72 + 0.28 * math.clamp(left / Tune.BREATH, 0, 1)
	end
	local shiver = u * u * Tune.SHIVER
	local turn = (clock + egg.BurstAt) * Tune.SHIVER_HZ * 2 * math.pi
	egg.Frame *= CFrame.Angles(math.sin(turn) * shiver, 0, math.cos(turn * 0.83) * shiver)
	pose(egg, swell, cracked * Tune.CRACKED, 0)
	shine(egg, 1 + (Tune.HOT - 1) * u)
end

local function stepFlight(egg: TEgg, petal: TPetal, flight: TFlight, dt: number)
	local lies = flight.LiesFrom
	if not lies then
		flight.Velocity -= UP * (Tune.SHELL_FALL * dt)
		flight.At += flight.Velocity * dt
		flight.Turned = CFrame.fromAxisAngle(flight.Axis, flight.Spin * dt) * flight.Turned
		if flight.At.Y <= flight.Floor + 0.3 and flight.Velocity.Y < 0 then
			flight.At = Vector3.new(flight.At.X, flight.Floor + 0.3, flight.At.Z)
			if flight.HasBounced then
				flight.LiesFrom = clock
			else
				flight.HasBounced = true
				flight.Velocity *= Vector3.new(0.5, -0.24, 0.5)
				flight.Spin *= 0.5
				redQueenSounds.Play("ShellLands", flight.At)
				local layers = throwAt(flight.At, nil)
				fxBudget.Emit(layers.Scatter, 5, flight.At)
				fxBudget.Emit(layers.Dust, 1, flight.At)
			end
		end
	elseif clock - lies > Tune.SHELL_LIES then
		flight.At -= UP * (Tune.SHELL_SINK * dt)
	end
	petal.Bone.Transform = CFrame.new(-petal.Rest) * egg.Frame:Inverse() * (flight.Turned.Rotation + flight.At)
end

-- Open: its shell in the air or hanging, its cup dying down.
local function stepOpen(egg: TEgg, dt: number)
	local age = clock - egg.At
	for _, petal in egg.Petals do
		local flight = petal.Flight
		if flight then
			stepFlight(egg, petal, flight, dt)
			continue
		end
		-- Torn back: flung open, past where it hangs, and back.
		local after = age - Tune.PEEL_SECONDS
		local swing = if after < 0
			then 1.25 * math.sin(age / Tune.PEEL_SECONDS * math.pi / 2)
			else 1 + 0.25 * math.exp(-after * 6) * math.cos(after * 15)
		petal.Bone.Transform = CFrame.fromAxisAngle(petal.Hinge, Tune.PEELED * swing)
	end
	local cool = math.clamp(age / Tune.COOL, 0, 1)
	tone(egg, 1 + (Tune.COLD - 1) * cool)
	shine(egg, Tune.HOT * (1 - cool) ^ 2)
	if age < 1.4 and random:NextNumber() < dt * 9 * (1 - age / 1.4) then
		local at = cupOf(egg)
		fxBudget.Emit(throwAt(at, egg.Frame.UpVector).Flakes, 2, at)
	end
end

-- Back out of its cup, a heartbeat at a time, each beat pushing it a little too far.
local function stepGrow(egg: TEgg)
	local u = (clock - egg.At) / egg.Seconds
	for _, petal in egg.Petals do
		petal.Flight = nil
	end
	if u >= 1 then
		egg.State, egg.At = "Quiet", clock
		egg.NextPush = 0
		shine(egg, 1, true)
		tone(egg, 1)
		rest(egg)
		return
	end
	local beat = u * Tune.BEATS
	local whole = math.floor(beat)
	local within = beat - whole
	local pushed = 1 - (1 - math.min(within / 0.45, 1)) ^ 3
	local over = math.sin(math.pi * math.clamp(within / 0.7, 0, 1)) * 0.3
	local grown = (whole + pushed) / Tune.BEATS
	pose(egg, over * grown, 0, 1 - grown)
	tone(egg, Tune.COLD + (1 - Tune.COLD) * grown)
	shine(egg, grown + over * 2)
end

local function stepBrood(brood: TBrood, share: number, dt: number)
	-- The next cluster by her health: her quarters stop it, so it never skips one.
	local cluster = math.floor((1 - share) * 4 + 1e-3) + 1
	local over = share - (1 - cluster * 0.25)
	local stirring = if cluster > brood.Burst and over < Tune.STIR_FROM then CLUSTERS[cluster] else nil
	if stirring then takeOut(brood) end
	local eggs = brood.Eggs
	if not eggs then return end

	local hard = 1 - over / Tune.STIR_FROM
	local isBusy = stirring ~= nil
	for index, egg in eggs do
		local host = egg.Host
		if host then egg.Frame = host.TransformedWorldCFrame * egg.Seat.Frame end
		local state = egg.State
		if state ~= "Quiet" then isBusy = true end
		-- Thrown by nobody (the server's word never came): it goes by itself.
		if state == "Swell" and clock > egg.BurstAt + Tune.LATE then burst(egg) end
		if state == "Swell" then
			if egg.State == "Swell" then stepSwell(egg) end
		elseif state == "Open" or (state == "Grow" and clock < egg.At) then
			stepOpen(egg, dt)
		elseif state == "Grow" then
			stepGrow(egg)
		elseif stirring and table.find(stirring, index - 1) then
			stir(egg, hard)
			local breath = 0.5 + 0.5 * math.sin(clock * (2.4 + 3 * hard) + index)
			pose(egg, hard * (0.16 + 0.12 * breath), 0, 0)
			shine(egg, 1 + 1.6 * hard * breath)
		else
			rest(egg)
			shine(egg, 1)
		end
		movedParts[index] = egg.Part
		movedTo[index] = egg.Frame * egg.Middle
	end
	Workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	if not isBusy then putBack(brood) end
end

-- Its thread parts: one end springs back into the cup, the other after the one it trailed from.
local function partThread(it: TYoung)
	local thread, egg = it.Thread, it.Egg
	it.Thread = nil
	if not thread then return end
	silkLine.Cut(
		thread,
		0.45,
		if egg
			then function()
				return if egg.State == "Open" then cupOf(egg) else nil
			end
			else nil,
		function()
			return if it.HasLanded then nil else it.Last
		end,
		it.Spot.Y
	)
end

local function stepYoung(it: TYoung, dt: number): boolean
	local frame = youngFrame(it)
	if not frame or not EnemiesController.GetPosition(it.Id) then
		partThread(it)
		if not it.HasLanded then redQueenSounds.Fade(it.Cry, Tune.HUSH) end
		return false
	end
	local share = (clock - it.At) / it.Seconds
	it.Last = (frame * CFrame.new(0, 1.4, 0)).Position
	local egg, thread = it.Egg, it.Thread
	if thread and egg and egg.State == "Open" and share < Tune.THREAD_PARTS then
		silkLine.Lay(thread, cupOf(egg), it.Last, dt)
	elseif thread then
		silkLine.Burst(it.Last, nil, 0.3)
		partThread(it)
	end

	if not it.HasLanded and share >= 1 then
		it.HasLanded = true
		it.NextShed = clock + Tune.LAND
		redQueenSounds.Play("YoungLands", it.Spot)
		local spot = it.Spot + UP * 0.3
		local layers = throwAt(spot, nil)
		fxBudget.Emit(layers.Scatter, 15, spot)
		fxBudget.Emit(layers.Dust, 6, spot)
		creatureFx.Burst("Gravel", 4, spot)
		creatureFx.Shake(spot, 0.5, 30)
	elseif clock >= it.NextShed then
		-- What it was born in comes off it: trailing in the air, shaken off on the floor.
		it.NextShed = clock + Tune.SHED_EVERY
		local layers = throwAt(it.Last, nil)
		fxBudget.Emit(if it.HasLanded then layers.Scatter else layers.Flakes, 2, it.Last)
	end
	return true
end

-- What is in the air, whoever's it is.
local function stepShared(dt: number)
	clock += dt
	silkLine.Step(dt)
	for i = #young, 1, -1 do
		if stepYoung(young[i], dt) then continue end
		young[i] = young[#young]
		young[#young] = nil
	end
	if pieces then thrownPieces.Step(pieces, TimeCore.TimeScale) end
	local light = lamp
	if light and light.Enabled then
		local left = 1 - (clock - lampFrom) / lampSeconds
		if left <= 0 then
			light.Enabled = false
		else
			light.Brightness = lampPeak * left * left
		end
	end
end

local function stepOnce(dt: number)
	if steppedAt == TimeCore.EnemyClock then return end
	steppedAt = TimeCore.EnemyClock
	stepShared(dt)
end

-- Once a frame for each of her, after her bones are posed: `model` her rig (nil: none now), `share` of her health left
-- (nil: not told yet), `dt` of the enemies' time.
function redQueenEggs.Step(id: number, model: Model?, share: number?, dt: number)
	stepOnce(dt)
	local brood = broodOf(id, model)
	if brood then stepBrood(brood, share or 1, dt) end
end

-- Once a frame with none of her there: whoever is in the air lands, what was thrown falls. Whether anything is left.
function redQueenEggs.StepAfter(dt: number): boolean
	stepOnce(dt)
	return #young > 0
end

return redQueenEggs
