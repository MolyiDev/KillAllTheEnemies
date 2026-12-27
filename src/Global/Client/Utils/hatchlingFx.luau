-- The Egg Sac's hatchlings, and what is thrown round them, in the red Queen's crimson: out of its egg in a leap,
-- scuttling over the floor on two sets of legs, up onto the body it hunts, where it holds on belly in and gnaws in
-- time, off it as it falls and at the next, and at the end swelling, lit from inside, until it bursts. The server says
-- which body and when (TricksCore.FIRED); each bite is drawn on the same clock it is dealt on. The body is the sac's
-- own (Models.Equipment.Hatchling, made by Assets/models/Equipment/blocky/make_variant_goods.py), pooled and moved once
-- a frame, on the match's own time: a pause holds them as it holds what they bite. It is one mesh in two parts: Skin,
-- on three bones (its body and its two sets of legs, their roots held in the body by the weights), and Still, the same
-- with none, in its place while its size or its light changes: either written on a skinned mesh builds every one
-- anchored near it again (VFX.md 76).
-- EquipmentTricksController's Hatch says when.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local codeKit = require(script.Parent.codeKit)
local fxPaint = require(script.Parent.fxPaint)
local kitLayers = require(script.Parent.kitLayers)
local lookPaint = require(script.Parent.lookPaint)
local looseParts = require(script.Parent.looseParts)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local HATCH = TricksCore.TRICKS.Hatch
local MODEL = "Hatchling"
-- Skin's bones: the body, then the two sets of legs. All three stand unturned at the hatchling's middle.
local BONES = table.freeze({ "Body", "LegsA", "LegsB" })
-- Where every Skin is anchored, its bones carrying it to where it is seen: over 1,024 studs from the enemies' homes
-- (EnemiesController's homeRig), so a change to one of these never rebuilds the crowd.
local HOME = Vector3.new(0, 0, 7680)
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local range = NumberRange.new
local TURN = 2 * math.pi
local SPRITES = codeKit.Sprites
local numbers, ramp = codeKit.Numbers, codeKit.Ramp

local HOT = Color3.fromRGB(255, 226, 212)
local RED = Color3.fromRGB(240, 92, 74)
local DEEP = Color3.fromRGB(184, 40, 50)
-- Her sac's own pale shell: nothing that falls off a bitten body is red (VFX.md 142).
local SHELL = Color3.fromRGB(231, 213, 179)
local SHELL_DEEP = Color3.fromRGB(150, 116, 88)
local SILK = Color3.fromRGB(236, 236, 242)
local SILK_DEEP = Color3.fromRGB(168, 166, 184)
-- What painted eggs' colour takes the place of.
local KEY = Color3.fromRGB(216, 84, 74)

local Tune = table.freeze({
	-- Its middle over its feet (make_variant_goods.py HIGH), studs.
	HIGH = 0.55,
	-- Out of its egg: grown from EGG of its size over GROWS seconds.
	EGG = 0.35,
	GROWS = 0.22,
	-- Its size is written in this many steps.
	GROW_STEPS = 5,
	-- The last part of a run is a jump of HOP seconds at the most onto the body, HOP_HIGH studs over the straight way;
	-- a run no longer than that is all jump. Before it, it comes down to the floor over FALLS.
	HOP = 0.3,
	HOP_HIGH = 1.5,
	FALLS = 0.18,
	-- Its legs step in two sets, front and back of one side with the middle of the other. A set's feet are set down
	-- STRIDE studs ahead of where they stand at rest and left behind as far again (more, and a side's feet meet), so
	-- they stay where they are set down; but never over STEPS_HZ steps a second (a run's would flicker). They are
	-- lifted this much (studs), the body rising BOB studs and turning SWAY with them. While it holds on they tread
	-- slowly, TREAD of a stride.
	STRIDE = 0.3,
	STEPS_HZ = 11,
	LIFT = 0.2,
	BOB = 0.05,
	SWAY = math.rad(4),
	TREAD_HZ = 1.4,
	TREAD = 0.35,
	-- Its legs come to life over STIRS seconds once it is grown, and are still again this share of the way into its
	-- swelling: Still has them at rest.
	STIRS = 0.1,
	STILLS = 0.18,
	-- Holding on: it is on its spot this fast (a share a second), off the body's side by STAND_OFF of its height; each
	-- bite throws it in BITE_IN studs with its head down BITE_DOWN, over BITE_SECONDS, drawn back first over BITE_BACK.
	SETTLES = 30,
	STAND_OFF = 0.9,
	BITE_IN = 0.32,
	BITE_DOWN = math.rad(26),
	BITE_BACK = 0.12,
	BITE_SECONDS = 0.16,
	-- With nothing to hunt it runs round its wearer at this distance and pace (turns a second), and is heard at it once
	-- it has been for CIRCLES seconds.
	ROUND = 4.2,
	ROUND_HZ = 0.16,
	CIRCLES = 0.25,
	-- It follows where it should be this fast (a share a second) while it stays, and turns this fast.
	FOLLOW = 7,
	FACE = 14,
	-- Swelling: to SWELL of its size in this many steps (a Size is written at each), shaking up to SHAKE studs, its
	-- light up to SWELL_GLOW from GLOW.
	SWELL = 1.6,
	SWELL_STEPS = 7,
	SHAKE = 0.12,
	GLOW = 1,
	SWELL_GLOW = 9,
	GLOW_STEP = 0.5,
	MOST = 20,
	-- Its texture painted is drawn this many times its size (lookPaint); its egg's burst in first person, this small.
	PAINT_SCALE = 2,
	CLOSE = 0.45,
	-- A body not drawn here is held to where it was last, and let go after this.
	LOST = 1.2,
})

-- What each burst throws, by layer.
local EGG = table.freeze({ Core = range(1), Pixels = range(6, 9), Shell = range(5, 7), Silk = range(5, 7) })
local LATCH = table.freeze({ Pixels = range(4, 6) })
local BITE = table.freeze({ Core = range(1), Drops = range(2, 3) })
local POP = table.freeze({
	Core = range(1),
	Glow = range(1),
	Ring = range(1),
	Bars = range(7, 9),
	Chunks = range(8, 11),
	Shell = range(8, 11),
	Silk = range(6, 9),
})

local kit = codeKit.New("HatchlingFx", {
	-- An egg coming open: its light out of the top, bits of shell and her silk.
	Egg = function(layer)
		layer("Core", SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.07, 0.1)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 2.2, 1, 0.3 })
			emitter.Color = ramp(HOT, RED)
			emitter.LightEmission = 1
			emitter.Brightness = 1.5
			emitter.ZOffset = 1
		end)
		layer("Pixels", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(42, 42)
			emitter.Lifetime = NumberRange.new(0.3, 0.5)
			emitter.Speed = NumberRange.new(9, 20)
			emitter.Drag = 4
			emitter.Acceleration = Vector3.new(0, -14, 0)
			emitter.Size = numbers({ 0, 0.4, 0.25, 0.8, 0.7, 0.6, 1, 0 })
			emitter.Color = ramp(HOT, RED, SHELL, SHELL_DEEP)
			emitter.LightEmission = 0.4
			emitter.Brightness = 1.3
		end)
		layer("Shell", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(50, 50)
			emitter.Lifetime = NumberRange.new(0.45, 0.7)
			emitter.Speed = NumberRange.new(12, 22)
			emitter.Acceleration = Vector3.new(0, -70, 0)
			emitter.Size = numbers({ 0, 0.55, 0.8, 0.45, 1, 0 })
			emitter.Color = ramp(SHELL, SHELL, SHELL_DEEP)
			emitter.LightEmission = 0
		end)
		layer("Silk", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(60, 60)
			emitter.Lifetime = NumberRange.new(0.6, 1)
			emitter.Speed = NumberRange.new(3, 9)
			emitter.Drag = 3
			emitter.Acceleration = Vector3.new(0, -5, 0)
			emitter.Size = numbers({ 0, 0.3, 0.7, 0.26, 1, 0 })
			emitter.Color = ramp(SILK, SILK_DEEP)
			emitter.LightEmission = 0
		end)
	end,
	-- It takes hold of a body.
	Latch = function(layer)
		layer("Pixels", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(70, 70)
			emitter.Lifetime = NumberRange.new(0.2, 0.34)
			emitter.Speed = NumberRange.new(7, 15)
			emitter.Drag = 5
			emitter.Size = numbers({ 0, 0.4, 0.3, 0.75, 1, 0 })
			emitter.Color = ramp(HOT, RED, SILK)
			emitter.LightEmission = 0.4
			emitter.Brightness = 1.3
		end)
	end,
	-- A bite: a nip of light and two bits of silk.
	Bite = function(layer)
		layer("Core", SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.05, 0.07)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 1.2, 1, 0.2 })
			emitter.Color = ramp(HOT, RED)
			emitter.LightEmission = 1
			emitter.Brightness = 1.4
			emitter.ZOffset = 1
		end)
		layer("Drops", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(48, 48)
			emitter.Lifetime = NumberRange.new(0.28, 0.45)
			emitter.Speed = NumberRange.new(6, 13)
			emitter.Acceleration = Vector3.new(0, -48, 0)
			emitter.Size = numbers({ 0, 0.42, 0.7, 0.34, 1, 0 })
			emitter.Color = ramp(SILK, SILK, SILK_DEEP)
			emitter.LightEmission = 0.2
		end)
	end,
	-- It bursts. Its ring's corners stand where the blow ends (HATCH.RADIUS).
	Pop = function(layer)
		layer("Core", SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.08, 0.11)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 5.4, 0.4, 3, 1, 0.5 })
			emitter.Color = ramp(HOT, RED)
			emitter.LightEmission = 1
			emitter.Brightness = 1.6
			emitter.ZOffset = 1.5
		end)
		layer("Glow", SPRITES.SOFT, function(emitter)
			emitter.Lifetime = NumberRange.new(0.3, 0.4)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 7, 0.4, 9.5, 1, 10.5 })
			emitter.Transparency = numbers({ 0, 0.55, 0.5, 0.78, 1, 1 })
			emitter.Color = ramp(RED, DEEP)
			emitter.LightEmission = 1
			emitter.ZOffset = -0.5
		end)
		layer("Ring", SPRITES.FATFRAME, function(emitter)
			emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			emitter.SpreadAngle = Vector2.zero
			emitter.Lifetime = NumberRange.new(0.2, 0.24)
			emitter.Speed = NumberRange.new(0.01)
			emitter.Size = numbers({ 0, 1.8, 0.25, 6.4, 1, 8.6 })
			emitter.Transparency = numbers({ 0, 0.05, 0.5, 0.4, 1, 1 })
			emitter.Color = ramp(HOT, RED, DEEP)
			emitter.LightEmission = 0.5
			emitter.Brightness = 1.3
		end)
		layer("Bars", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(80, 80)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3, 1, -1.4 })
			emitter.Lifetime = NumberRange.new(0.12, 0.18)
			emitter.Speed = NumberRange.new(45, 75)
			emitter.Drag = 6
			emitter.Size = numbers({ 0, 0.95, 1, 0.3 })
			emitter.Color = ramp(HOT, RED, DEEP)
			emitter.LightEmission = 1
			emitter.Brightness = 1.7
		end)
		layer("Chunks", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(75, 75)
			emitter.Lifetime = NumberRange.new(0.4, 0.7)
			emitter.Speed = NumberRange.new(12, 28)
			emitter.Drag = 4.5
			emitter.Acceleration = Vector3.new(0, 2, 0)
			emitter.Size = numbers({ 0, 0.8, 0.2, 1.7, 0.65, 1.4, 1, 0 })
			emitter.Color = ramp(HOT, RED, SHELL, SHELL_DEEP)
			emitter.LightEmission = 0.35
			emitter.Brightness = 1.3
		end)
		layer("Shell", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(48, 48)
			emitter.Lifetime = NumberRange.new(0.55, 0.85)
			emitter.Speed = NumberRange.new(20, 34)
			emitter.Acceleration = Vector3.new(0, -76, 0)
			emitter.Size = numbers({ 0, 0.62, 0.8, 0.5, 1, 0 })
			emitter.Color = ramp(SHELL, SHELL, SHELL_DEEP)
			emitter.LightEmission = 0
		end)
		layer("Silk", SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(70, 70)
			emitter.Lifetime = NumberRange.new(0.8, 1.3)
			emitter.Speed = NumberRange.new(4, 12)
			emitter.Drag = 3
			emitter.Acceleration = Vector3.new(0, -4, 0)
			emitter.Size = numbers({ 0, 0.34, 0.7, 0.28, 1, 0 })
			emitter.Color = ramp(SILK, SILK_DEEP)
			emitter.LightEmission = 0
		end)
	end,
}, { Ring = true })

type TSeen = "Skin" | "Still"
type TBody = {
	Skin: MeshPart,
	Bones: { Bone },
	-- Where the bones stand in the world at rest.
	Rest: Vector3,
	Still: MeshPart,
	-- Still at the model's own size, and from the hatchling's middle.
	StillSize: Vector3,
	StillOffset: CFrame,
	-- Which of the two is seen, nil for neither.
	Seen: TSeen?,
	Size: number,
	Glow: number,
}
type TOne = {
	Which: number,
	Body: TBody,
	Mode: "Run" | "Hold" | "Stay" | "Pop",
	-- The clock it was born, and this mode began.
	BornAt: number,
	Since: number,
	-- Its middle, the way it faces and the way its back does, as last drawn; how far its legs have stepped; which way
	-- it hangs.
	At: Vector3,
	Look: Vector3,
	Back: Vector3,
	Step: number,
	Phase: number,
	-- How much its legs move, 0 at rest to 1.
	Stir: number,
	-- A run: from where, in how long, and whether it has been told of (THeard.Running). The body it is at, where on it from its feet (in the body's own frame once it
	-- holds on), where that body was last drawn (nil: never yet) and when; the bites drawn since it took hold.
	From: Vector3,
	Seconds: number,
	IsHeard: boolean,
	Target: number,
	Hold: Vector3,
	HoldLocal: Vector3?,
	TargetAt: Vector3?,
	SeenAt: number,
	Bitten: number,
}

-- What is told as they go: one runs at a body it is on in `left` seconds (told once no more than RUN_HEARD are left),
-- takes hold, bites, bursts.
export type THeard = {
	Running: (at: Vector3, left: number) -> (),
	Latched: (at: Vector3) -> (),
	Bitten: (at: Vector3) -> (),
	Popped: (at: Vector3) -> (),
}
-- One wearer's young, by which they are.
export type TBrood = {
	Root: BasePart,
	-- Where the egg of one is.
	EggAt: (which: number) -> Vector3,
	Heard: THeard,
	-- How the sac is painted: its colour slots (nil: its own colours), and its light's colour as this kit's paint.
	Paints: { ColorsCore.TPaint }?,
	Paint: fxPaint.TPaint?,
	Ones: { [number]: TOne },
}

local hatchlingFx = {}

-- A run is told of this many seconds before its end at the most: as long as its recording is.
hatchlingFx.RUN_HEARD = 0.82

-- Where the body of an id on the wire stands now (its feet, facing its way), nil for one not drawn: the place's own
-- (EquipmentTricksController.SetBodyFinder).
hatchlingFx.BodyOf = function(_id: number): CFrame?
	return nil
end

local free: { TBody } = {}
local built = 0
-- The broods with any young out.
local broods: { [TBrood]: true } = {}
local clock = 0
local random = Random.new()
local batch = looseParts.NewBatch()

-- The match's time as these run on it.
function hatchlingFx.Clock(): number
	return clock
end

-- `root`'s young, none out yet.
function hatchlingFx.NewBrood(root: BasePart, eggAt: (which: number) -> Vector3, heard: THeard): TBrood
	return { Root = root, EggAt = eggAt, Heard = heard, Paints = nil, Paint = nil, Ones = {} }
end

-- The brood hatched from now on is painted `paints`, and throws its effects in `color`'s family (nil: her own red).
function hatchlingFx.Paint(brood: TBrood, paints: { ColorsCore.TPaint }?, color: Color3?)
	brood.Paints = paints
	brood.Paint = fxPaint.Of(KEY, color)
end

local function build(): TBody?
	if built >= Tune.MOST then return nil end
	-- Either's attachment is the hatchling's middle.
	local still, offset = looseParts.Copy(MODEL, "Still")
	local skin, skinOffset = looseParts.Copy(MODEL, "Skin")
	if not still or not skin then return nil end

	skin.CFrame = CFrame.new(HOME)
	local bones = table.create(#BONES)
	for index, name in BONES do
		bones[index] = skin:FindFirstChild(name) :: Bone
	end
	built += 1
	return {
		Skin = skin,
		Bones = bones,
		Rest = HOME - skinOffset.Position,
		Still = still,
		StillSize = still.Size,
		StillOffset = offset,
		Seen = nil,
		Size = 1,
		Glow = -1,
	}
end

local function resize(body: TBody, size: number)
	if body.Size == size then return end
	body.Size = size
	body.Still.Size = body.StillSize * size
end

-- Its light: Still's alone moves, and Skin's stays as built (Tune.GLOW).
local function setGlow(body: TBody, level: number)
	local stepped = math.round(level / Tune.GLOW_STEP)
	if stepped == body.Glow then return end
	body.Glow = stepped
	local surface = body.Still:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = stepped * Tune.GLOW_STEP end
end

-- Shows one of the two and puts the other out of sight; nil hides both.
local function show(body: TBody, seen: TSeen?)
	if body.Seen == seen then return end
	body.Seen = seen
	if seen ~= "Still" then looseParts.Move(batch, body.Still, looseParts.PARK) end
	if seen == "Skin" then return end

	local away = looseParts.PARK - body.Rest
	for _, bone in body.Bones do
		bone.Transform = away
	end
end

local function park(body: TBody)
	show(body, nil)
	free[#free + 1] = body
end

-- A set of legs `step` along its walk (a whole step is 2 pi): the first half swung forward in the air, the other half
-- left behind on the floor as evenly as the body goes on. `stride`: how much of a whole one.
local function legs(step: number, stride: number, lift: number): CFrame
	local half = step / math.pi % 2
	if half >= 1 then return CFrame.new(0, 0, (2 * half - 3) * Tune.STRIDE * stride) end
	local turn = half * math.pi
	return CFrame.new(0, math.sin(turn) * lift * Tune.LIFT, math.cos(turn) * Tune.STRIDE * stride)
end

-- Draws `one` where it is, its head `dip` down, its legs going `stride` of a whole step and lifted `lift` times.
local function draw(one: TOne, dip: number, stride: number, lift: number)
	local back = one.Back
	local look = one.Look - back * one.Look:Dot(back)
	if look.Magnitude < 1e-3 then look = if math.abs(back.Y) > 0.9 then Vector3.zAxis else UP end
	local frame = CFrame.fromMatrix(one.At, look.Unit:Cross(back), back) * CFrame.Angles(-dip, 0, 0)

	local body = one.Body
	if body.Seen == "Still" then
		local offset = body.StillOffset
		looseParts.Move(batch, body.Still, frame * (offset.Rotation + offset.Position * body.Size))
		return
	end

	stride *= one.Stir
	lift *= one.Stir
	-- The body rises with either set's step and turns with the pair of them; what is on the floor stays there.
	local swayed = frame
		* CFrame.new(0, math.abs(math.sin(one.Step)) * Tune.BOB * stride, 0)
		* CFrame.Angles(0, math.cos(one.Step) * Tune.SWAY * stride, 0)
	-- The two sets step opposite.
	local bones, rest = body.Bones, body.Rest
	bones[1].Transform = swayed - rest
	bones[2].Transform = frame * legs(one.Step, stride, lift) - rest
	bones[3].Transform = frame * legs(one.Step + math.pi, stride, lift) - rest
end

-- Its legs carry it along `way` this frame.
local function walk(one: TOne, way: Vector3, dt: number)
	one.Step += math.min((way * FLAT).Magnitude / (4 * Tune.STRIDE), dt * Tune.STEPS_HZ) * TURN
end

local function burst(brood: TBrood, name: string, counts: codeKit.TCounts, at: Vector3, up: Vector3?, size: number?)
	kitLayers.Painted(kit, brood.Paint, function()
		codeKit.Burst(kit, name, counts, at, up, size)
	end)
end

-- An egg comes open at `at`, its top along `way`.
function hatchlingFx.Egg(brood: TBrood, at: Vector3, way: Vector3, isClose: boolean)
	burst(brood, "Egg", EGG, at, way, if isClose then Tune.CLOSE else 1)
end

local function begin(one: TOne, mode: any)
	one.Mode = mode
	one.Since = clock
end

-- Hatchling `which` of `brood`, born from its egg the first time it is asked for; nil past the most of them.
local function oneOf(brood: TBrood, which: number): TOne?
	local found = brood.Ones[which]
	if found then return found end
	local body = table.remove(free) or build()
	if not body then return nil end

	if lookPaint.CanPaint(MODEL) then
		lookPaint.Paint({ body.Still, body.Skin } :: { any }, MODEL, brood.Paints or {}, Tune.PAINT_SCALE)
		-- Another appearance, at a glow of its own.
		body.Glow = -1
	end
	setGlow(body, Tune.GLOW)
	show(body, "Still")
	local at = brood.EggAt(which)
	local one: TOne = {
		Which = which,
		Body = body,
		Mode = "Stay",
		BornAt = clock,
		Since = clock,
		At = at,
		Look = brood.Root.CFrame.LookVector,
		Back = UP,
		Step = random:NextNumber(0, TURN),
		Phase = random:NextNumber(0, TURN),
		Stir = 0,
		From = at,
		Seconds = 0,
		IsHeard = false,
		Target = 0,
		Hold = Vector3.zero,
		HoldLocal = nil,
		TargetAt = nil,
		SeenAt = clock,
		Bitten = 0,
	}
	brood.Ones[which] = one
	broods[brood] = true
	return one
end

-- Hatchling `which` runs at the body `id`, to hold on to it at `hold` from its feet.
function hatchlingFx.Run(brood: TBrood, which: number, id: number, hold: Vector3)
	local one = oneOf(brood, which)
	if not one then return end
	local frame = hatchlingFx.BodyOf(id)
	begin(one, "Run")
	one.From = one.At
	one.IsHeard = false
	one.Target = id
	one.Hold = hold
	one.HoldLocal = nil
	one.TargetAt = if frame then frame.Position else nil
	one.SeenAt = clock
	one.Seconds = TricksCore.LeapSeconds(if frame then ((frame.Position - one.At) * FLAT).Magnitude else 0)
end

-- It has nothing to hunt, and stays by its wearer.
function hatchlingFx.Stay(brood: TBrood, which: number)
	local one = oneOf(brood, which)
	if one then begin(one, "Stay") end
end

-- Where one of `brood` runs round its wearer, nil with none at it for CIRCLES seconds yet.
function hatchlingFx.CirclingAt(brood: TBrood): Vector3?
	for _, one in brood.Ones do
		if one.Mode == "Stay" and clock - one.Since > Tune.CIRCLES then return one.At end
	end
	return nil
end

-- It swells, and bursts HATCH.POP later. Returns where it is, nil for one not drawn.
function hatchlingFx.Pop(brood: TBrood, which: number): Vector3?
	local one = brood.Ones[which]
	if not one then return nil end
	begin(one, "Pop")
	return one.At
end

-- All of them gone, each in a small puff.
function hatchlingFx.Drop(brood: TBrood)
	for _, one in brood.Ones do
		burst(brood, "Latch", LATCH, one.At)
		park(one.Body)
	end
	table.clear(brood.Ones)
	broods[brood] = nil
end

local function toward(from: Vector3, to: Vector3, share: number): Vector3
	local mixed = from:Lerp(to, share)
	return if mixed.Magnitude > 1e-3 then mixed.Unit else to
end

-- Its middle where it holds on to the body at `frame`, and the way out of that body there.
local function holdOf(one: TOne, frame: CFrame): (Vector3, Vector3)
	local held = if one.HoldLocal then frame:VectorToWorldSpace(one.HoldLocal) else one.Hold
	local flat = held * FLAT
	local out = if flat.Magnitude > 0.05 then flat.Unit else frame.LookVector
	return frame.Position + held + out * (Tune.HIGH * Tune.STAND_OFF), out
end

-- `one`'s height `u` of its run in, and the way its back faces: down to `floor`, over it, and up onto `at`, where the
-- way out of the body is `out`.
local function runHeight(one: TOne, u: number, floor: number, at: Vector3, out: Vector3): (number, Vector3)
	-- The last of the way is the jump: all of a short one, straight off where it was.
	local hop = math.min(Tune.HOP / one.Seconds, 1)
	local jumped = (u - (1 - hop)) / hop
	local from = one.From.Y
	if jumped <= 0 then
		local fallen = math.min(u * one.Seconds / Tune.FALLS, 1)
		return from + (floor - from) * fallen * fallen, UP
	end
	local low = if hop >= 1 then from else floor
	local y = low + (at.Y - low) * jumped + Tune.HOP_HIGH * 4 * jumped * (1 - jumped)
	return y, UP:Lerp(out, jumped * jumped).Unit
end

local function stepRun(brood: TBrood, one: TOne, frame: CFrame, dt: number, turned: number)
	local left = one.Seconds - (clock - one.Since)
	if not one.IsHeard and left <= hatchlingFx.RUN_HEARD then
		one.IsHeard = true
		brood.Heard.Running(one.At, left)
	end

	local u = math.min(1 - left / one.Seconds, 1)
	local at, out = holdOf(one, frame)
	local y, back = runHeight(one, u, frame.Position.Y + Tune.HIGH, at, out)
	local was = one.At
	local along = one.From:Lerp(at, u)
	one.At = Vector3.new(along.X, y, along.Z)
	local way = one.At - was
	one.Back = toward(one.Back, back, turned)
	if way.Magnitude > 1e-3 then one.Look = toward(one.Look, way.Unit, turned) end
	walk(one, way, dt)
	draw(one, 0, 1, 1)
	if u < 1 then return end

	begin(one, "Hold")
	one.Bitten = 0
	one.HoldLocal = frame:VectorToObjectSpace(one.Hold)
	burst(brood, "Latch", LATCH, one.At, out)
	brood.Heard.Latched(one.At)
end

-- How far into the body it is thrown `since` seconds after a bite: 1 as it bites, under 0 drawn back before the next.
local function lunge(since: number): number
	if since < Tune.BITE_SECONDS then return 1 - since / Tune.BITE_SECONDS end
	local before = since - (HATCH.BITE_EVERY - Tune.BITE_BACK)
	return if before > 0 then -0.6 * before / Tune.BITE_BACK else 0
end

local function stepHold(brood: TBrood, one: TOne, frame: CFrame, dt: number, turned: number)
	local at, out = holdOf(one, frame)
	-- Its bites are the server's: the first as it takes hold, then one a beat.
	local age = clock - one.Since
	local bites = math.floor(age / HATCH.BITE_EVERY) + 1
	local thrown = lunge(age % HATCH.BITE_EVERY)
	one.At = one.At:Lerp(at - out * (Tune.BITE_IN * thrown), math.min(dt * Tune.SETTLES, 1))
	one.Back = toward(one.Back, out, turned)
	-- Head up the body, a little to a side of its own.
	one.Look = toward(one.Look, (UP + out:Cross(UP) * (math.sin(one.Phase) * 0.7)).Unit, turned)
	one.Step += dt * Tune.TREAD_HZ * TURN
	draw(one, Tune.BITE_DOWN * thrown, Tune.TREAD, 0.25)
	if bites <= one.Bitten then return end

	one.Bitten = bites
	local mouth = one.At + one.Look * 0.7 - out * 0.4
	burst(brood, "Bite", BITE, mouth, out)
	brood.Heard.Bitten(mouth)
end

local function stepStay(brood: TBrood, one: TOne, dt: number, turned: number)
	local root = brood.Root
	local angle = (one.Which / HATCH.COUNT + clock * Tune.ROUND_HZ) * TURN
	-- An R6's legs are 2 studs under its root part.
	local feet = root.Position - UP * (root.Size.Y / 2 + 2)
	local was = one.At
	one.At = was:Lerp(
		feet + Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.ROUND + UP * Tune.HIGH,
		1 - math.exp(-Tune.FOLLOW * dt)
	)
	local way = (one.At - was) * FLAT
	if way.Magnitude > 0.01 then one.Look = toward(one.Look, way.Unit, turned) end
	one.Back = toward(one.Back, UP, turned)
	walk(one, way, dt)
	draw(one, 0, 1, 1)
end

-- True once it has burst.
local function stepPop(brood: TBrood, one: TOne, dt: number): boolean
	local frame = if one.HoldLocal then hatchlingFx.BodyOf(one.Target) else nil
	if frame then one.At = holdOf(one, frame) end
	local u = (clock - one.Since) / HATCH.POP
	if u >= 1 then
		burst(brood, "Pop", POP, one.At)
		brood.Heard.Popped(one.At)
		return true
	end

	-- Its legs come to rest first, and Still takes its place.
	one.Stir = math.min(one.Stir, math.max(1 - u / Tune.STILLS, 0))
	show(one.Body, if u < Tune.STILLS then "Skin" else "Still")
	if u >= Tune.STILLS then
		local swollen = math.round(u * u * Tune.SWELL_STEPS) / Tune.SWELL_STEPS
		resize(one.Body, 1 + (Tune.SWELL - 1) * swollen)
		setGlow(one.Body, Tune.GLOW + (Tune.SWELL_GLOW - Tune.GLOW) * u * u)
	end
	local still = one.At
	one.At += random:NextUnitVector() * (Tune.SHAKE * u)
	one.Step += dt * (4 + 26 * u)
	draw(one, 0, 1, 0.5)
	one.At = still
	return false
end

-- One frame of a hatchling; true once it is gone.
local function step(brood: TBrood, one: TOne, dt: number): boolean
	if one.Mode == "Pop" then return stepPop(brood, one, dt) end
	local grown = math.min((clock - one.BornAt) / Tune.GROWS, 1)
	show(one.Body, if grown < 1 then "Still" else "Skin")
	if grown < 1 then
		grown = math.round(grown * Tune.GROW_STEPS) / Tune.GROW_STEPS
		resize(one.Body, Tune.EGG + (1 - Tune.EGG) * grown)
	else
		one.Stir = math.min(one.Stir + dt / Tune.STIRS, 1)
	end
	local turned = math.min(dt * Tune.FACE, 1)
	if one.Mode == "Stay" then
		stepStay(brood, one, dt, turned)
		return false
	end

	local frame = hatchlingFx.BodyOf(one.Target)
	if frame then
		one.TargetAt = frame.Position
		one.SeenAt = clock
	elseif clock - one.SeenAt > Tune.LOST then
		-- Its body is drawn no more and no other word has come.
		begin(one, "Stay")
		return false
	elseif one.TargetAt and one.Mode == "Run" then
		frame = CFrame.new(one.TargetAt)
	end
	if not frame then
		draw(one, 0, 0, 0)
	elseif one.Mode == "Run" then
		stepRun(brood, one, frame, dt, turned)
	else
		stepHold(brood, one, frame, dt, turned)
	end
	return false
end

-- Once a frame.
function hatchlingFx.Step(dt: number)
	dt *= TimeCore.TimeScale
	clock += dt
	kitLayers.SetTimeScale(kit, TimeCore.TimeScale)
	for brood in broods do
		for which, one in brood.Ones do
			if not step(brood, one, dt) then continue end
			brood.Ones[which] = nil
			park(one.Body)
		end
		if next(brood.Ones) == nil then broods[brood] = nil end
	end
	looseParts.Flush(batch)
	kitLayers.EndFrame(kit)
end

return hatchlingFx
