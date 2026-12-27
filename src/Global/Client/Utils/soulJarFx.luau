-- The Phylactery as it is seen, in the house look (VFX.md 30: glowing pixels, square rings), in the lich's soul blue:
-- the soul of a body dying near it pulled up out of it and streaking into the jar, a cold pop as it goes in; motes
-- leaking out of a jar near full; the jar thrown open in a column of soul fire; its rays, beams built as the Laser
-- Cannon's (a glow, a blue body, a white core, pixels streaming) shot from the skull's eyes into the bodies they
-- strike, which burst in soul fire; the lid slammed shut in a puff of iron dark.
-- The look is on templates at ReplicatedStorage.Effects.SoulFx, a place instance, not Rojo, made by
-- Assets/effects/accessories (its README.md); a template the place lacks is skipped, so this ships before they are
-- pasted. No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local fxPaint = require(script.Parent.fxPaint)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "SoulFx"
-- The soul's own blue: what a painted soul fire's colour takes the place of (Painted).
local KEY = Color3.fromHex("4a63f0")
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer.
	LIFT = { Core = NumberRange.new(1, 1), Rise = NumberRange.new(4, 6) },
	CATCH = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Pixels = NumberRange.new(4, 5),
		Shade = NumberRange.new(2, 3),
	},
	RELEASE = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Column = NumberRange.new(10, 14),
		Flames = NumberRange.new(18, 24),
		Rays = NumberRange.new(12, 16),
		Pixels = NumberRange.new(14, 19),
		Shade = NumberRange.new(7, 9),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(2, 3),
		Ring = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	EYES = { Core = NumberRange.new(1, 1), Bars = NumberRange.new(2, 3) },
	STRIKE = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Flames = NumberRange.new(6, 9),
		Bars = NumberRange.new(5, 7),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
	},
	SHUT = { Puffs = NumberRange.new(5, 7), Sparks = NumberRange.new(6, 9) },
	-- A soul: pulled up LIFT_UP studs out of its body over LIFT_SECONDS, wobbling, then flown into the jar in
	-- FLY_SECONDS (and FLY_PER_STUD more a stud of its way), arcing up ARC of the way and off to a side, faster as it
	-- nears; its tail TAIL_RATE pixels a second. No more than MOST in the air: the rest go straight in.
	LIFT_UP = 1.4,
	LIFT_SECONDS = 0.16,
	WOBBLE = 0.35,
	FLY_SECONDS = 0.32,
	FLY_PER_STUD = 0.014,
	ARC = 0.3,
	TAIL_RATE = 45,
	HEAD_SIZE = 0.42,
	MOST = 16,
	-- A ray (the Laser Cannon's beam, VFX.md 55, at a ray's size): its ribbons' widths (studs) inside to out; shot out
	-- from the eyes to its mark over IGNITE seconds, OVERSHOOT times as wide at first and settling over
	-- OVERSHOOT_SECONDS, throbbing, held to HOLD, then collapsed over COLLAPSE, the outer ones first and the core a
	-- hairline to the end. Its mark bursts as the ray reaches it. Its pixels stream down it at STREAM studs a second.
	RAY_WIDTHS = table.freeze({ RayCore = 0.32, RayBody = 0.8, RayGlow = 1.7, RayStream = 1.1 }),
	IGNITE = 0.05,
	OVERSHOOT = 2.2,
	OVERSHOOT_SECONDS = 0.12,
	HOLD = 0.14,
	COLLAPSE = 0.12,
	THROB = 0.12,
	THROB_HZ = 27,
	STREAM = 60,
	-- The leak's motes a second at full, riding the lantern's middle.
	LEAK_RATE = 14,
	-- First person draws the jar's own bursts this size: the lantern is beside the eye.
	CLOSE_SCALE = 0.3,
})

-- A soul on its way from `From` (the body's chest) to wherever `To` says the jar is now.
type TSoul = {
	From: Vector3,
	To: () -> Vector3?,
	Side: Vector3,
	BornAt: number,
	Seconds: number,
	Head: BasePart,
	Attachment: Attachment,
	Emitter: ParticleEmitter,
	OnCaught: () -> (),
	IsClose: boolean,
	-- The kit's paint as it flew (Painted), for its catch.
	Paint: fxPaint.TPaint?,
}

-- A ray drawn: its ribbons on two attachments, where its eyes are now (nil: the jar gone), its mark, when it was lit
-- and whether its mark has burst yet.
type TRay = {
	Ribbons: { [string]: Beam },
	From: Attachment,
	To: Attachment,
	Eyes: () -> CFrame?,
	Target: Vector3,
	LitAt: number,
	HasLanded: boolean,
	IsClose: boolean,
	-- The kit's paint as it was shot (Painted), for its strike.
	Paint: fxPaint.TPaint?,
}

-- A leak riding a lantern: its emitter's attachment.
type TLeak = { Attachment: Attachment, Emitter: ParticleEmitter, Rate: number }

local soulJarFx = {}

local kit = heldFx.Kit(kitLayers.New({}))
local souls: { TSoul } = {}
local spareSouls: { TSoul } = {}
local rays: { TRay } = {}
local spareRays: { TRay } = {}
local leaks: { [any]: TLeak } = {}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- The emitter `layer` of template `name`, copied onto a new attachment in the world; nil while the place lacks it.
local function riding(name: string, layer: string): (Attachment?, ParticleEmitter?)
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	local source = if template then template:FindFirstChild(layer) else nil
	if not source or not source:IsA("ParticleEmitter") then return nil, nil end
	local attachment = Instance.new("Attachment")
	attachment.Name = `SoulFx{name}`
	attachment.Parent = Workspace.Terrain
	local emitter = source:Clone()
	heldFx.Add(emitter)
	emitter.Enabled = false
	emitter.Parent = attachment
	return attachment, emitter
end

-- ================================================================ Souls

local function takeSoul(): TSoul?
	local spare = table.remove(spareSouls)
	if spare then return spare end
	local folder = templates()
	local head = if folder then folder:FindFirstChild("WispHead") else nil
	if not head or not head:IsA("BasePart") then return nil end
	local attachment, emitter = riding("Wisp", "Tail")
	if not attachment or not emitter then return nil end
	emitter.Rate = Tune.TAIL_RATE
	local part = head:Clone()
	part.Anchored = true
	part.Transparency = 1
	part.Parent = Workspace
	return {
		From = Vector3.zero,
		To = nil :: any,
		Side = Vector3.zero,
		BornAt = 0,
		Seconds = 0,
		Head = part,
		Attachment = attachment,
		Emitter = emitter,
		OnCaught = nil :: any,
		IsClose = false,
		Paint = nil,
	}
end

-- A body dying with its chest at `from` gives up its soul: pulled up out of it and flown into the jar wherever `to`
-- says it is (nil: the jar is no longer drawn, and the soul goes in unseen), `onCaught` called as it goes in.
-- `isClose`: the jar is the local player's own, seen in first person.
function soulJarFx.Soul(from: Vector3, to: () -> Vector3?, onCaught: () -> (), isClose: boolean)
	burst("Lift", Tune.LIFT, from, UP)
	local soul = if #souls < Tune.MOST then takeSoul() else nil
	if not soul then
		onCaught()
		return
	end
	local jar = to() or from
	local way = jar - from
	local side = UP:Cross(Vector3.new(way.X, 0, way.Z))
	soul.From = from
	soul.To = to
	soul.Side = if side.Magnitude > 1e-3 then side.Unit * random:NextNumber(-1, 1) else Vector3.zero
	soul.BornAt = heldFx.Now()
	soul.Seconds = Tune.FLY_SECONDS + way.Magnitude * Tune.FLY_PER_STUD
	soul.OnCaught = onCaught
	soul.IsClose = isClose
	soul.Paint = kit.Paint
	fxPaint.Apply(soul.Head, kit.Paint)
	fxPaint.Apply(soul.Emitter, kit.Paint)
	soul.Attachment.WorldPosition = from
	soul.Head.CFrame = CFrame.new(from)
	souls[#souls + 1] = soul
end

local function letGo(soul: TSoul)
	soul.Emitter.Enabled = false
	soul.Head.Transparency = 1
	spareSouls[#spareSouls + 1] = soul
end

-- Where a soul is `age` seconds out of its body: pulled up and wobbling first, then on its arc into the jar, sped up
-- as it nears. Also whether it is in.
local function soulAt(soul: TSoul, age: number, jar: Vector3): (Vector3, boolean)
	local lifted = soul.From + UP * Tune.LIFT_UP
	if age < Tune.LIFT_SECONDS then
		local u = age / Tune.LIFT_SECONDS
		local eased = 1 - (1 - u) * (1 - u)
		local wobble = soul.Side * Tune.WOBBLE * math.sin(u * math.pi)
		return soul.From:Lerp(lifted, eased) + wobble, false
	end
	local t = math.clamp((age - Tune.LIFT_SECONDS) / soul.Seconds, 0, 1)
	local way = jar - lifted
	local eased = t * t * (3 - 2 * t) * 0.35 + t * t * 0.65
	local arc = math.sin(t * math.pi) * way.Magnitude * Tune.ARC
	return lifted + way * eased + (UP * 0.6 + soul.Side) * arc, t >= 1
end

local function stepSouls(now: number)
	for index = #souls, 1, -1 do
		local soul = souls[index]
		local jar = soul.To()
		-- The jar no longer drawn: the soul is still caught, unseen.
		if not jar then
			souls[index] = souls[#souls]
			souls[#souls] = nil
			letGo(soul)
			soul.OnCaught()
			continue
		end
		local age = now - soul.BornAt
		local at, isIn = soulAt(soul, age, jar)
		soul.Attachment.WorldPosition = at
		-- It swells as it leaves the body and shrinks into the jar.
		local grown = math.clamp(age / Tune.LIFT_SECONDS, 0, 1)
		local size = Tune.HEAD_SIZE * grown * (if isIn then 0.5 else 1)
		soul.Head.Size = Vector3.one * math.max(size, 0.05)
		soul.Head.CFrame = CFrame.new(at) * CFrame.Angles(0, age * 9, age * 5)
		if soul.Head.Transparency ~= 0 then soul.Head.Transparency = 0 end
		if not soul.Emitter.Enabled then soul.Emitter.Enabled = true end
		if not isIn then continue end
		souls[index] = souls[#souls]
		souls[#souls] = nil
		letGo(soul)
		local was = kitLayers.SetPaint(kit, soul.Paint)
		burst("Catch", Tune.CATCH, jar, UP, if soul.IsClose then Tune.CLOSE_SCALE else 1)
		kit.Paint = was
		soul.OnCaught()
	end
end

-- ================================================================ The jar

-- The jar at `at` (its middle) thrown open: soul fire out of the top, a ring round it, light everywhere.
function soulJarFx.Release(at: Vector3, isClose: boolean)
	burst("Release", Tune.RELEASE, at, UP, if isClose then 0.6 else 1)
end

-- The lid at `at` slammed shut.
function soulJarFx.Shut(at: Vector3, isClose: boolean)
	burst("Shut", Tune.SHUT, at, UP, if isClose then Tune.CLOSE_SCALE else 1)
end

-- `key`'s jar leaking motes at `at` (its middle), `share` of the full rate (0 or nil `at`: none), in `color`'s family
-- (nil: the soul's blue).
function soulJarFx.Leak(key: any, at: Vector3?, share: number, color: Color3?)
	local leak = leaks[key]
	if not at or share <= 0 then
		if leak and leak.Emitter.Enabled then leak.Emitter.Enabled = false end
		return
	end
	if not leak then
		local attachment, emitter = riding("Leak", "Motes")
		if not attachment or not emitter then return end
		leak = { Attachment = attachment, Emitter = emitter, Rate = -1 }
		leaks[key] = leak
	end
	fxPaint.Apply(leak.Emitter, fxPaint.Of(KEY, color))
	leak.Attachment.WorldPosition = at
	local rate = math.round(Tune.LEAK_RATE * share)
	if rate ~= leak.Rate then
		leak.Rate = rate
		leak.Emitter.Rate = rate
	end
	if not leak.Emitter.Enabled then leak.Emitter.Enabled = true end
end

-- `key`'s jar is gone: its leak with it.
function soulJarFx.Drop(key: any)
	local leak = leaks[key]
	if not leak then return end
	leaks[key] = nil
	leak.Attachment:Destroy()
end

-- ================================================================ Rays

local RIBBONS = table.freeze({ "RayGlow", "RayBody", "RayCore", "RayStream" })

local function takeRay(): TRay?
	local spare = table.remove(spareRays)
	if spare then return spare end
	local folder = templates()
	if not folder then return nil end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Name = "SoulRayFrom"
	to.Name = "SoulRayTo"
	from.Parent = Workspace.Terrain
	to.Parent = Workspace.Terrain
	local ribbons = {}
	for _, name in RIBBONS do
		local template = folder:FindFirstChild(name)
		if not template or not template:IsA("Beam") then continue end
		local ribbon = template:Clone()
		ribbon.Attachment0 = from
		ribbon.Attachment1 = to
		ribbon.Enabled = false
		ribbon.Parent = Workspace.Terrain
		ribbons[name] = ribbon
	end
	local stream = ribbons.RayStream
	if stream then stream.TextureSpeed = Tune.STREAM / stream.TextureLength end
	return {
		Ribbons = ribbons,
		From = from,
		To = to,
		Eyes = nil :: any,
		Target = Vector3.zero,
		LitAt = 0,
		HasLanded = false,
		IsClose = false,
		Paint = nil,
	}
end

-- A ray out of the skull's eyes (wherever `eyes` says they are, looking along -Z; nil: the jar is gone) into the body
-- whose chest is at `target`: shot out to it, its mark bursting in soul fire as it arrives.
function soulJarFx.Ray(eyes: () -> CFrame?, target: Vector3, isClose: boolean)
	local from = eyes()
	if not from then
		burst("Strike", Tune.STRIKE, target, UP)
		return
	end
	local way = target - from.Position
	if way.Magnitude < 0.1 then return end
	burst("Eyes", Tune.EYES, from.Position, way.Unit, if isClose then Tune.CLOSE_SCALE else 1)
	local ray = takeRay()
	if not ray then
		burst("Strike", Tune.STRIKE, target, UP)
		return
	end
	ray.Eyes = eyes
	ray.Target = target
	ray.LitAt = heldFx.Now()
	ray.HasLanded = false
	ray.IsClose = isClose
	ray.Paint = kit.Paint
	for _, ribbon in ray.Ribbons do
		fxPaint.Apply(ribbon, kit.Paint)
	end
	ray.From.WorldPosition = from.Position
	ray.To.WorldPosition = from.Position
	rays[#rays + 1] = ray
end

local function stepRays(now: number)
	for index = #rays, 1, -1 do
		local ray = rays[index]
		local age = now - ray.LitAt
		local eyes = ray.Eyes()
		local from = if eyes then eyes.Position else ray.From.WorldPosition
		local reach = math.min(age / Tune.IGNITE, 1)
		ray.From.WorldPosition = from
		ray.To.WorldPosition = from:Lerp(ray.Target, 1 - (1 - reach) * (1 - reach))
		if reach >= 1 and not ray.HasLanded then
			ray.HasLanded = true
			local was = kitLayers.SetPaint(kit, ray.Paint)
			burst("Strike", Tune.STRIKE, ray.Target, UP)
			kit.Paint = was
		end

		local collapse = math.clamp(1 - (age - Tune.HOLD) / Tune.COLLAPSE, 0, 1)
		if collapse <= 0 then
			for _, ribbon in ray.Ribbons do
				ribbon.Enabled = false
			end
			rays[index] = rays[#rays]
			rays[#rays] = nil
			spareRays[#spareRays + 1] = ray
			continue
		end
		local overshoot = 1 + (Tune.OVERSHOOT - 1) * math.max(0, 1 - age / Tune.OVERSHOOT_SECONDS) ^ 2
		local throb = 1 + Tune.THROB * math.sin(2 * math.pi * Tune.THROB_HZ * now + index)
		local close = if ray.IsClose then Tune.CLOSE_SCALE else 1
		for name, ribbon in ray.Ribbons do
			-- The outer light goes first and the core last, a hairline to the end.
			local fade = if name == "RayCore" then collapse else collapse * collapse
			local width = Tune.RAY_WIDTHS[name] * overshoot * throb * fade
			-- Thin where it leaves the eyes (in first person the eye is beside them), full at its mark.
			ribbon.Width0 = width * 0.55 * close
			ribbon.Width1 = width
			if not ribbon.Enabled then ribbon.Enabled = true end
		end
	end
end

-- Runs `run` (this kit's calls for one wearer's jar) with its souls, fire and rays in `color`'s family instead of the
-- soul's blue (nil: as authored); a soul's catch and a ray's strike after it too.
function soulJarFx.Painted(color: Color3?, run: () -> ())
	kitLayers.Painted(kit, fxPaint.Of(KEY, color), run)
end

function soulJarFx.Step()
	local now = heldFx.Now()
	if #souls > 0 then stepSouls(now) end
	if #rays > 0 then stepRays(now) end
	kitLayers.EndFrame(kit)
end

return soulJarFx
