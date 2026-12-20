-- The squad the results' REVIVE brings back, as it is seen (VFX.md 111): each body built from its bricks in the held
-- match draws its breath as it stands (Charge: light pulled into it, a ring closing on it), then goes off (Blast): a
-- white-hot heart, a fountain of pink pixels over it, rings climbing it and a front rolling out along the floor at the
-- speed the server kills by, tearing the floor's bricks loose and throwing the crowd it reaches away from the body
-- (GlobalClient/Utils/blasts: their corpses fly from it). reviveFx calls Charge, ItemsController calls Blast and steps
-- it. The look is the revive kit's templates (ReplicatedStorage.Effects.ReviveFx, Assets/effects/death). No --!native:
-- engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local reviveBlastFx = {}

local KIT = "ReviveFx"
local UP = Vector3.yAxis
local PINK = Color3.fromRGB(255, 46, 139)
local SOUND_GROUP = "Revive"

local Tune = table.freeze({
	-- Over the floor, so a flat ring never fights it for depth; the chest over the feet; how far under a body the
	-- floor is looked for.
	LIFT = 0.08,
	CHEST = 3,
	FLOOR_SEARCH = 30,
	-- The breath (the kit's BREATH): light pulled in for this long (real seconds: the match is held through it), from
	-- the body showing to its blast (EnemiesCore.REVIVE_BLAST_AFTER less reviveFx's MORPH_AT), at this many pixels
	-- and streaks a second.
	BREATH = 0.22,
	GATHER_MOTES = 90,
	GATHER_STREAKS = 60,
	-- What the blast throws, a layer (an emitter has no burst count).
	FLOOR = table.freeze({
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Wave = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
		Scorch = NumberRange.new(1, 1),
		Puffs = NumberRange.new(6, 8),
	}),
	CHEST_LAYERS = table.freeze({
		Slit = NumberRange.new(6, 7),
		DarkSlit = NumberRange.new(3, 4),
		Bloom = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Molten = NumberRange.new(8, 9),
		Pixels = NumberRange.new(18, 22),
		Shade = NumberRange.new(9, 11),
		Fountain = NumberRange.new(24, 28),
		Flecks = NumberRange.new(18, 22),
		Halo = NumberRange.new(1, 1),
		Halo2 = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(14, 18),
		Streaks = NumberRange.new(20, 26),
		Pops = NumberRange.new(7, 9),
		Glints = NumberRange.new(18, 22),
	}),
	-- The light the blast throws on the world, near the camera only, spreading as it dies (VFX.md 86: a flash peaks at
	-- 0.8; at that over the crowd round it every body and the floor went pink, its own paint gone).
	LIGHT_RANGE = 40,
	LIGHT_BRIGHTNESS = 0.5,
	LIGHT_SECONDS = 0.5,
	LIGHT_SPREAD = 0.5,
	LIGHT_REACH = 160,
	-- The front, a frame: a point every FRONT_SPACING studs round it (between the two counts, all its fronts together
	-- at most FRONT_POINTS_MAX), each looked for on the floor from this far over the blast to this far down, none
	-- further than this from the camera.
	FRONT_SPACING = 16,
	FRONT_POINTS_MIN = 8,
	FRONT_POINTS_MAX = 24,
	FRONT_LOOK_UP = 14,
	FRONT_SEARCH = 44,
	FRONT_RANGE = 190,
	FRONT_FENCE = NumberRange.new(1, 2),
	FRONT_SHADE_CHANCE = 0.2,
	FRONT_PUFF_CHANCE = 0.15,
	-- A point throws one of the floor's bricks this often, out along the front's way and up, studs a second.
	BRICK_CHANCE = 0.3,
	BRICK_OUT = NumberRange.new(4, 14),
	BRICK_LIFT = NumberRange.new(16, 30),
	BRICK_RISE = 0.6,
	PIECE_PARTS = 64,
	-- What the front kills is thrown away from the body (blasts.Add, which keeps each a moment for the kills still on
	-- their way to this client): a blast THROW_REACH times as wide as the front has gone, and THROW_PAST more, so a body
	-- it reaches is near enough to its middle to fly (the force falls to blasts' least at its edge), thrown THROW_LIFT
	-- times higher than a rocket's. Laid again each THROW_STEP studs the front goes, and once more as it ends for the
	-- rest of the crowd, which goes then.
	THROW_REACH = 2,
	THROW_PAST = 10,
	THROW_LIFT = 1.15,
	THROW_STEP = 6,
})

type TLayers = { Attachment: Attachment, Emitters: { [string]: ParticleEmitter } }

type TKit = {
	Gather: BasePart,
	Charge: Attachment,
	Blast: Attachment,
	Burst: Attachment,
	FrontTemplate: Attachment,
	Fronts: { TLayers },
	Bricks: { BasePart },
}

-- A blast rolling: the floor it went off on, the time on the clock it started, its speed (studs a second), how long it
-- rolls, how far it had reached on the last frame, and the reach its throw was last laid for.
type TFront = {
	Origin: Vector3,
	StartedAt: number,
	Speed: number,
	Seconds: number,
	Reach: number,
	ThrownTo: number,
}

-- A body's breath: its Gather part and Charge copy, and the os.clock they go at (the match is held through it).
type TCharge = { Gather: BasePart, Charge: Attachment, EndsAt: number, GoneAt: number }

local random = Random.new()
local pieces = thrownPieces.NewPool("RevivePieces", Tune.PIECE_PARTS)
pieces.Landed = thrownPieces.BrickLanded
local kit: TKit? = nil
local hasWarned = false
-- Its own clock (real seconds at the match's scale, Step) and every emitter of a blast run at that scale, so the slow
-- motion the first blast lets the match go into slows its fire with the bodies it throws. A breath is not on it: the
-- match is held still through it.
local clock = 0
local lastStepAt = -1
local particles = scaledEmitters.New()
local fronts: { TFront } = {}
local charges: { TCharge } = {}
-- Bursts placed this frame, so a second body's blast in one frame takes a copy of its own (VFX.md 6).
local copies: { [string]: { TLayers } } = {}
local blastsThisFrame = 0
local light: PointLight? = nil
-- The time on the clock the light came on at, nil while it is out.
local lightOnAt: number? = nil

local function layersOf(template: Instance, isScaled: boolean): TLayers
	local attachment = template:Clone() :: Attachment
	local emitters = {}
	for _, child in attachment:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		emitters[child.Name] = child
		if isScaled then scaledEmitters.Add(particles, child) end
	end

	attachment.Parent = Workspace.Terrain
	return { Attachment = attachment, Emitters = emitters }
end

-- The kit's templates; nil (said once) while they are not in the place, when the blast draws nothing. A miss is asked
-- again, so templates that reach the client late are still found.
local function kitOf(): TKit?
	if kit then return kit end

	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local templates = if effects then effects:FindFirstChild(KIT) else nil
	local gather = if templates then templates:FindFirstChild("Gather") else nil
	local charge = if templates then templates:FindFirstChild("Charge") else nil
	local blast = if templates then templates:FindFirstChild("Blast") else nil
	local burst = if templates then templates:FindFirstChild("Burst") else nil
	local front = if templates then templates:FindFirstChild("Front") else nil
	if
		not (gather and gather:IsA("BasePart"))
		or not (charge and charge:IsA("Attachment"))
		or not (blast and blast:IsA("Attachment"))
		or not (burst and burst:IsA("Attachment"))
		or not (front and front:IsA("Attachment"))
	then
		if not hasWarned then
			hasWarned = true
			warn(`[reviveBlastFx] no blast in ReplicatedStorage.Effects.{KIT}; a revived squad's blast draws nothing`)
		end
		return nil
	end

	local bricks = {}
	local debris = (templates :: Instance):FindFirstChild("Debris")
	if debris then
		for _, child in debris:GetChildren() do
			if child:IsA("BasePart") then bricks[#bricks + 1] = child end
		end
	end

	local found: TKit = {
		Gather = gather :: BasePart,
		Charge = charge :: Attachment,
		Blast = blast :: Attachment,
		Burst = burst :: Attachment,
		FrontTemplate = front :: Attachment,
		Fronts = {},
		Bricks = bricks,
	}
	kit = found
	return found
end

local function roll(range: NumberRange): number
	return random:NextInteger(range.Min, range.Max)
end

-- The `index`th copy of `template` this frame: the blasts of two bodies in one frame are fired from copies of their own.
local function copyOf(name: string, template: Attachment, index: number): TLayers
	local list = copies[name]
	if not list then
		list = {}
		copies[name] = list
	end
	local layers = list[index]
	if not layers then
		layers = layersOf(template, true)
		list[index] = layers
	end

	return layers
end

local function emitAll(layers: TLayers, counts: { [string]: NumberRange }, at: Vector3)
	for name, count in counts do
		local emitter = layers.Emitters[name]
		if emitter then fxBudget.Emit(emitter, roll(count), at) end
	end
end

local function floorUnder(at: Vector3): Vector3
	local floor = sightCast(at, Vector3.new(0, -Tune.FLOOR_SEARCH, 0))
	return if floor then floor.Position else at - UP * Tune.CHEST
end

-- A body of the revived squad stands at `feet`: its breath, light pulled into its chest and a ring closing on it, until
-- its blast. On real time: the match is held still through it.
function reviveBlastFx.Charge(feet: Vector3)
	local found = kitOf()
	if not found then return end

	local chest = feet + UP * Tune.CHEST
	local gather = found.Gather:Clone()
	gather.CFrame = CFrame.new(chest)
	gather.Parent = Workspace.Terrain
	for _, child in gather:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		child.Rate = if child.Name == "Streaks" then Tune.GATHER_STREAKS else Tune.GATHER_MOTES
		child.Enabled = true
	end
	local charge = found.Charge:Clone()
	charge.WorldCFrame = CFrame.new(feet + UP * Tune.LIFT)
	charge.Parent = Workspace.Terrain
	for _, child in charge:GetChildren() do
		if child:IsA("ParticleEmitter") then fxBudget.Emit(child, 1, chest) end
	end

	local now = os.clock()
	charges[#charges + 1] = { Gather = gather, Charge = charge, EndsAt = now + Tune.BREATH, GoneAt = now + 1 }
	SoundsCore.PlayWorldNamed(SOUND_GROUP, "Charge", chest)
end

-- `index`: which body's blast this is in its frame (1 for the first).
local function goOff(found: TKit, ground: Vector3, index: number)
	local blast = copyOf("Blast", found.Blast, index)
	blast.Attachment.CFrame = CFrame.new(ground + UP * Tune.LIFT)
	emitAll(blast, Tune.FLOOR, ground)
	local chest = ground + UP * Tune.CHEST
	local burst = copyOf("Burst", found.Burst, index)
	burst.Attachment.CFrame = CFrame.new(chest)
	emitAll(burst, Tune.CHEST_LAYERS, chest)
end

-- The blast's one light, made on its first use.
local function lightOf(): PointLight
	if light then return light end
	local holder = Instance.new("Attachment")
	holder.Name = "ReviveBlastLight"
	holder.Parent = Workspace.Terrain
	local glow = Instance.new("PointLight")
	glow.Color = PINK
	glow.Shadows = false
	glow.Parent = holder
	light = glow
	return glow
end

-- A revived body's blast goes off at `origin` (its root): the burst there, and its front rolling out from it at `speed`
-- studs a second for `seconds`.
function reviveBlastFx.Blast(origin: Vector3, speed: number, seconds: number)
	local found = kitOf()
	if not found then return end

	local ground = floorUnder(origin)
	blastsThisFrame += 1
	goOff(found, ground, blastsThisFrame)

	if (Workspace.CurrentCamera.CFrame.Position - ground).Magnitude <= Tune.LIGHT_REACH then
		local glow = lightOf()
		local holder = glow.Parent :: Attachment
		holder.WorldCFrame = CFrame.new(ground + UP * Tune.CHEST)
		glow.Brightness = Tune.LIGHT_BRIGHTNESS
		glow.Range = Tune.LIGHT_RANGE
		glow.Enabled = true
		lightOnAt = clock
	end

	table.insert(
		fronts,
		{ Origin = ground, StartedAt = clock, Speed = speed, Seconds = seconds, Reach = 0, ThrownTo = -math.huge }
	)
	blasts.Add(ground + UP * Tune.CHEST, Tune.THROW_PAST, nil, Tune.THROW_LIFT)
	SoundsCore.PlayFlatNamed(SOUND_GROUP, "Blast")
end

-- One frame of a front: points round the ring it crossed since the last frame, each put on the floor that is really
-- there (a point over a drop or past the map's edge draws nothing), and the throw laid wider. True once it is over.
local function stepFront(found: TKit, front: TFront, now: number, drawn: number): (boolean, number)
	local elapsed = now - front.StartedAt
	local origin = front.Origin
	if elapsed >= front.Seconds then
		local farthest = front.Speed * front.Seconds
		blasts.Add(origin + UP * Tune.CHEST, farthest * Tune.THROW_REACH + Tune.THROW_PAST, nil, Tune.THROW_LIFT)
		return true, drawn
	end

	local reach = elapsed * front.Speed
	local last = front.Reach
	front.Reach = reach
	if reach - front.ThrownTo >= Tune.THROW_STEP then
		front.ThrownTo = reach
		blasts.Add(origin + UP * Tune.CHEST, reach * Tune.THROW_REACH + Tune.THROW_PAST, nil, Tune.THROW_LIFT)
	end

	local count =
		math.clamp(math.round(reach * 2 * math.pi / Tune.FRONT_SPACING), Tune.FRONT_POINTS_MIN, Tune.FRONT_POINTS_MAX)
	count = math.min(count, Tune.FRONT_POINTS_MAX - drawn)
	local cameraPosition = Workspace.CurrentCamera.CFrame.Position
	local copiesOf = found.Fronts
	local fenceLeast, fenceMost = Tune.FRONT_FENCE.Min, Tune.FRONT_FENCE.Max
	local outLeast, outMost = Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max
	local liftLeast, liftMost = Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max
	local rise = UP * Tune.BRICK_RISE
	local bricks = found.Bricks
	local turn = random:NextNumber(0, math.pi * 2)
	local over = UP * Tune.FRONT_LOOK_UP
	local down = Vector3.new(0, -Tune.FRONT_SEARCH, 0)
	local lift = UP * Tune.LIFT

	for i = 1, count do
		local angle = turn + (i + random:NextNumber(-0.4, 0.4)) / count * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = origin + out * random:NextNumber(last, reach)
		local distance = (at - cameraPosition).Magnitude
		if distance > Tune.FRONT_RANGE then continue end
		local floor = sightCast(at + over, down)
		if not floor then continue end

		local ground = floor.Position
		drawn += 1
		local copy = copiesOf[drawn]
		if not copy then
			copy = layersOf(found.FrontTemplate, true)
			copiesOf[drawn] = copy
		end
		copy.Attachment.CFrame = CFrame.new(ground + lift)
		local emitters = copy.Emitters
		local flash, fence, puffs, shade = emitters.Flash, emitters.Fence, emitters.Puffs, emitters.Shade
		if flash then fxBudget.Emit(flash, 1, ground) end
		if fence then fxBudget.Emit(fence, random:NextInteger(fenceLeast, fenceMost), ground) end
		if puffs and random:NextNumber() < Tune.FRONT_PUFF_CHANCE then fxBudget.Emit(puffs, 1, ground) end
		if shade and random:NextNumber() < Tune.FRONT_SHADE_CHANCE then fxBudget.Emit(shade, 1, ground) end

		if #bricks == 0 or random:NextNumber() > Tune.BRICK_CHANCE then continue end
		if thrownPieces.Allowed(pieces, 1, distance) == 0 then continue end
		local velocity = out * random:NextNumber(outLeast, outMost) + UP * random:NextNumber(liftLeast, liftMost)
		local brick = bricks[random:NextInteger(1, #bricks)]
		thrownPieces.Throw(pieces, brick, floor.Instance.Color, ground + rise, velocity, ground.Y)
	end

	return false, drawn
end

local function stepCharges(now: number)
	for index = #charges, 1, -1 do
		local charge = charges[index]
		if now >= charge.EndsAt and charge.Gather.Parent then
			for _, child in charge.Gather:GetChildren() do
				if child:IsA("ParticleEmitter") then child.Enabled = false end
			end
		end
		if now < charge.GoneAt then continue end
		charge.Gather:Destroy()
		charge.Charge:Destroy()
		charges[index] = charges[#charges]
		charges[#charges] = nil
	end
end

-- Once a frame, at `scale` (the match's clock, 1 with none): the breaths, the light going out, the fronts and the
-- bricks in the air.
function reviveBlastFx.Step(scale: number?)
	local real = os.clock()
	if lastStepAt < 0 then lastStepAt = real end
	local matchScale = scale or 1
	clock += (real - lastStepAt) * matchScale
	lastStepAt = real
	blastsThisFrame = 0
	scaledEmitters.Set(particles, matchScale)
	thrownPieces.Step(pieces, matchScale)
	if #charges > 0 then stepCharges(real) end
	local found = kit
	if not found then return end

	local now = clock
	local glow, onAt = light, lightOnAt
	if glow and onAt then
		local share = (now - onAt) / Tune.LIGHT_SECONDS
		if share >= 1 then
			lightOnAt = nil
			glow.Enabled = false
		else
			glow.Brightness = Tune.LIGHT_BRIGHTNESS * (1 - share) * (1 - share)
			glow.Range = Tune.LIGHT_RANGE * (1 + Tune.LIGHT_SPREAD * share)
		end
	end

	if #fronts == 0 then return end
	local drawn = 0
	for index = #fronts, 1, -1 do
		local isOver
		isOver, drawn = stepFront(found, fronts[index], now, drawn)
		if isOver then table.remove(fronts, index) end
	end
end

return reviveBlastFx
