-- The core the shattered giant hangs round, laid bare, and what The Core is made of: its heat (a soft glow, embers off it, a light that beats), the
-- lightning that jumps between his pieces and finds the pool, and its fall onto the lava when both his hands are down.
local Workspace = game:GetService("Workspace")
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local deepLamps = require(script.Parent.deepLamps)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredLinks = require(script.Parent.shatteredLinks)

local shatteredCore = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis
local GOLD, AMBER, EMBER = Color3.fromRGB(255, 242, 206), Color3.fromRGB(255, 178, 78), Color3.fromRGB(226, 70, 24)

local Tune = table.freeze({
	-- Its glow as it hangs and bare, and its light's (a light that stays: 0.35 at most with every beat in it).
	GLOW = 11,
	GLOW_BARE = 19,
	LIGHT = 0.2,
	LIGHT_BARE = 0.3,
	RANGE = 34,
	STEP = 0.05,
	-- Beats a second as it hangs and bare, and how fast one goes out.
	BEATS = 0.7,
	BEATS_BARE = 2.4,
	FADES = 5,
	-- Embers a second off it.
	EMBERS = 7,
	EMBERS_BARE = 26,
	-- Lightning (The Core's): bolts at once, how long one stands, how long between, how wide.
	BOLTS = 4,
	STANDS = NumberRange.new(0.05, 0.13),
	RESTS = NumberRange.new(0.05, 0.5),
	WIDE = NumberRange.new(2.2, 4),
	-- One in so many goes down into the pool.
	DOWN = 0.3,
	SEEN = 260,
})

type TBolt = {
	A: Attachment,
	B: Attachment,
	Beam: Beam,
	EndsAt: number,
	NextAt: number,
	Of: shatteredBinds.TPair?,
	Foot: Vector3?,
}

local host: Attachment? = nil
local glow: ParticleEmitter? = nil
local ember: ParticleEmitter? = nil
local lamp: PointLight? = nil
local lit = 0
local bolts: { TBolt } = {}
local boneOf: ((name: string) -> CFrame?)? = nil
local lavaTop = 0
-- How hot it burns, 0 out to 1 his own; whether it lies bare; how wild his lightning is (0 none).
local heat, isBare, wild = 0, false, 0
local beat, beatAt = 0, 0
local shown = -1
local clock = 0
local random = Random.new()

local throwBare = dinoFx.NewThrower("ShatteredCore", 3, function(layer)
	-- One beat of it, bare: heat let go all round, low.
	layer("Beat", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.34)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 14, 0.4, 24, 1, 27 })
		emitter.Transparency = numbers({ 0, 0.45, 0.5, 0.72, 1, 1 })
		emitter.Color = ramp(GOLD, AMBER, EMBER)
		emitter.LightEmission = 1
		emitter.Brightness = 1.3
	end)
	layer("Rays", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3, 1, -1.8 })
		emitter.Lifetime = NumberRange.new(0.16, 0.28)
		emitter.Speed = NumberRange.new(50, 90)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 1.8, 1, 0.4 })
		emitter.Color = ramp(GOLD, AMBER, EMBER)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
	end)
	-- Out of a seam he can hardly keep shut.
	layer("Leak", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(13, 13)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.4, 1, -2.4 })
		emitter.Lifetime = NumberRange.new(0.14, 0.24)
		emitter.Speed = NumberRange.new(70, 130)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 2.6, 1, 0.5 })
		emitter.ZOffset = 6
		emitter.Color = ramp(GOLD, AMBER, VIOLET.Hue)
		emitter.LightEmission = 1
		emitter.Brightness = 1.7
	end)
	-- The lava boiling off where it lies.
	layer("Steam", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(34, 34)
		emitter.Lifetime = NumberRange.new(0.9, 1.5)
		emitter.Speed = NumberRange.new(9, 20)
		emitter.Drag = 1.4
		emitter.Size = numbers({ 0, 2, 0.4, 5, 1, 7.5 })
		emitter.Transparency = numbers({ 0, 0.5, 0.4, 0.65, 1, 1 })
		emitter.Color = ramp(Color3.fromRGB(150, 108, 88), Color3.fromRGB(70, 46, 48))
	end)
	-- What a bolt throws where it ends.
	layer("Bite", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Lifetime = NumberRange.new(0.2, 0.42)
		emitter.Speed = NumberRange.new(16, 40)
		emitter.Drag = 3
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = numbers({ 0, 0.9, 0.6, 0.6, 1, 0 })
		emitter.Color = ramp(Color3.new(1, 1, 1), VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		emitter.LightEmission = 0.9
		emitter.Brightness = 1.8
	end)
end)

local function build(): Attachment
	local made = creatureFx.NewHost("ShatteredCoreHeat")
	local soft = creatureFx.NewEmitter("CoreGlow", SPRITES.SOFT, made)
	soft.LockedToPart = true
	soft.Lifetime = NumberRange.new(0.5)
	soft.Speed = NumberRange.new(0)
	soft.Transparency = numbers({ 0, 1, 0.3, 0.66, 0.7, 0.66, 1, 1 })
	soft.Color = ramp(GOLD, AMBER)
	soft.LightEmission = 1
	-- Behind the core itself: a halo, never a disc over it.
	soft.ZOffset = -4
	glow = soft
	local up = creatureFx.NewEmitter("CoreEmbers", SPRITES.BLOCK, made)
	up.EmissionDirection = Enum.NormalId.Top
	up.SpreadAngle = Vector2.new(60, 60)
	up.Lifetime = NumberRange.new(0.8, 1.5)
	up.Speed = NumberRange.new(6, 13)
	up.Drag = 0.8
	up.Acceleration = Vector3.new(0, 7, 0)
	up.Size = numbers({ 0, 0, 0.15, 0.75, 0.7, 0.5, 1, 0 })
	up.Color = ramp(GOLD, AMBER, EMBER, Color3.fromRGB(70, 20, 24))
	up.LightEmission = 0.7
	up.Brightness = 1.5
	ember = up
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Range = Tune.RANGE
	light.Shadows = false
	light.Brightness = 0
	light.Enabled = false
	light.Parent = made
	lamp = light
	host = made
	return made
end

local function buildBolts()
	local part = dinoFx.HiddenPart("ShatteredBolts", Vector3.one * 0.2)
	part.CFrame = CFrame.new()
	for index = 1, Tune.BOLTS do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = part, part
		local beam = Instance.new("Beam")
		beam.Name = "Bolt"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.LightEmission = 0.8
		beam.Brightness = 2.4
		beam.Segments = 6
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 10
		beam.TextureSpeed = 0
		beam.ZOffset = 1.4
		beam.Enabled = false
		beam.Parent = part
		bolts[index] = { A = a, B = b, Beam = beam, EndsAt = 0, NextAt = 0, Of = nil, Foot = nil }
	end
	part.Parent = Workspace.Terrain
end

-- Whose core it is, and how high his pool's lava stands.
function shatteredCore.SetHost(bone: (name: string) -> CFrame?, top: number)
	boneOf, lavaTop = bone, top
end

-- How hot it burns: 0 out, 1 as it hangs, more in a move.
function shatteredCore.Heat(share: number)
	heat = share
end

-- How wild his lightning is: 0 none (the shattered giant), 1 The Core's.
function shatteredCore.Lightning(share: number)
	wild = share
	if share > 0 and #bolts == 0 then buildBolts() end
end

-- Both hands are down: the light lets go of every piece at once.
function shatteredCore.Break()
	shatteredBinds.Snap("Body")
	local bone = if boneOf then boneOf("Heart") else nil
	if not bone then return end
	coreGiantFx.HeartLit(bone.Position, UP)
	creatureFx.Shake(bone.Position, 2.6, 130)
end

-- It is down on the lava, open: it beats fast, and all its heat comes off it.
function shatteredCore.Lie()
	isBare = true
	beatAt = clock
	local bone = if boneOf then boneOf("Heart") else nil
	if not bone then return end
	local at = Vector3.new(bone.Position.X, lavaTop, bone.Position.Z)
	coreGiantFx.Splash(at, 11, 12, 40)
	coreGiantFx.Flash(at + UP * 7, 0.75, 70, 0.6)
	throwBare(at + UP * 2, UP, { { "Beat", 1 }, { "Rays", 24 }, { "Steam", 12 } })
	coreGiantLayers.Throw(at + UP * 3, UP, { { "FireStreaks", 18 }, { "Lava", 12 }, { "Embers", 14 } })
	creatureFx.Shake(at, 4, 140)
end

-- It tries to rise and falls back.
function shatteredCore.Try()
	shatteredBinds.Join("Body", nil, 0.3)
	creatureFx.Later(0.55, function()
		if isBare then shatteredBinds.Snap("Body") end
	end)
	local bone = if boneOf then boneOf("Heart") else nil
	if bone then coreGiantFx.Splash(Vector3.new(bone.Position.X, lavaTop, bone.Position.Z), 8, 6, 24) end
end

-- His pieces have it again.
function shatteredCore.Shut()
	isBare = false
	shatteredBinds.Join("Body", nil, 0.4)
	local bone = if boneOf then boneOf("Heart") else nil
	if not bone then return end
	throwBare(bone.Position, UP, { { "Beat", 1 }, { "Rays", 12 } })
	coreGiantFx.Flash(bone.Position, 0.5, 46, 0.4)
	creatureFx.Shake(bone.Position, 2, 110)
end

-- His light out through a seam at `at`, along `out`: `hard` 0 to 1.
function shatteredCore.Leak(at: Vector3, out: Vector3, hard: number)
	throwBare(at, out, { { "Leak", 3 + math.round(6 * hard) } })
end

function shatteredCore.Clear()
	heat, isBare, wild, shown = 0, false, 0, -1
	if glow then glow.Enabled = false end
	if ember then ember.Enabled = false end
	if lamp then deepLamps.Turn(lamp, false) end
	lit = 0
	for _, bolt in bolts do
		bolt.Beam.Enabled = false
	end
end

local function stepBolt(index: number, bolt: TBolt)
	local bones = boneOf
	if not bones then return end
	local pair, foot = bolt.Of, bolt.Foot
	if pair then
		-- Its ends stay on what it struck.
		local a, b = bones(pair.A.Bone), bones(pair.B.Bone)
		if clock >= bolt.EndsAt or not a then
			bolt.Of, bolt.Beam.Enabled = nil, false
			bolt.NextAt = clock + random:NextNumber(Tune.RESTS.Min, Tune.RESTS.Max) / wild
			return
		end
		bolt.A.WorldPosition = a * pair.A.Offset
		bolt.B.WorldPosition = foot or (if b then b * pair.B.Offset else a.Position)
		return
	end
	if clock < bolt.NextAt or wild <= 0 or heat <= 0 then return end
	pair = shatteredLinks[random:NextInteger(1, #shatteredLinks)]
	local a, b = bones(pair.A.Bone), bones(pair.B.Bone)
	if not a or not b then return end
	local from, to = a * pair.A.Offset, b * pair.B.Offset
	if index == 1 and random:NextNumber() < Tune.DOWN then
		local turn = random:NextNumber(0, 6.28)
		to = Vector3.new(from.X + math.cos(turn) * 9, lavaTop, from.Z + math.sin(turn) * 9)
		bolt.Foot = to
	else
		bolt.Foot = nil
	end
	bolt.Of = pair
	bolt.EndsAt = clock + random:NextNumber(Tune.STANDS.Min, Tune.STANDS.Max)
	local wide = random:NextNumber(Tune.WIDE.Min, Tune.WIDE.Max)
	bolt.Beam.Width0, bolt.Beam.Width1 = wide * 1.2, wide * 0.7
	bolt.Beam.Texture = shatteredBinds.IMAGES[`Bolt{random:NextInteger(1, 3)}`]
	local long = (to - from).Magnitude
	local way = (to - from) / math.max(long, 0.1)
	bolt.A.WorldCFrame = CFrame.lookAlong(from, (way + random:NextUnitVector() * 0.7).Unit)
		* CFrame.Angles(0, math.pi / 2, 0)
	bolt.B.WorldCFrame = CFrame.lookAlong(to, (way + random:NextUnitVector() * 0.7).Unit)
		* CFrame.Angles(0, math.pi / 2, 0)
	bolt.Beam.CurveSize0, bolt.Beam.CurveSize1 = long * 0.3, long * 0.3
	bolt.Beam.Enabled = true
	throwBare(to, if bolt.Foot then UP else -way, { { "Bite", if bolt.Foot then 7 else 4 } })
end

-- Once a frame after his bones are posed, `dt` of the enemies' time.
function shatteredCore.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	local bone = if boneOf then boneOf("Heart") else nil
	if heat <= 0 or not bone or not creatureFx.IsNear(bone.Position, Tune.SEEN) then
		if shown ~= 0 and host then
			shown = 0
			if glow then glow.Enabled = false end
			if ember then ember.Enabled = false end
			if lamp then deepLamps.Turn(lamp, false) end
			lit = 0
		end
		return
	end
	local at = host or build()
	at.WorldPosition = bone.Position
	beat = math.max(beat - Tune.FADES * dt * beat, 0)
	if clock >= beatAt then
		beatAt = clock + 1 / ((if isBare then Tune.BEATS_BARE else Tune.BEATS) * math.max(heat, 0.4))
		beat = 1
		if isBare then throwBare(bone.Position, UP, { { "Beat", 1 }, { "Rays", 7 }, { "Steam", 3 } }) end
	end
	local look = (if isBare then 100 else 0) + math.round(heat * 10)
	if look ~= shown then
		shown = look
		local size = (if isBare then Tune.GLOW_BARE else Tune.GLOW) * math.min(heat, 1.5)
		local share = fxBudget.Share()
		if glow then
			glow.Size = NumberSequence.new(size)
			glow.Rate = 5
			glow.Enabled = true
		end
		if ember then
			ember.Rate = (if isBare then Tune.EMBERS_BARE else Tune.EMBERS) * heat * share
			ember.Enabled = true
		end
	end
	local light = lamp
	if light then
		local peak = (if isBare then Tune.LIGHT_BARE else Tune.LIGHT) * math.min(heat, 1.15)
		local now = if fxBudget.Share() <= 0.4
			then 0
			else math.round(peak * (0.75 + 0.25 * beat) / Tune.STEP) * Tune.STEP
		if now ~= lit then
			lit = now
			light.Brightness = now
			deepLamps.Turn(light, now > 0)
		end
	end
	for index, bolt in bolts do
		stepBolt(index, bolt)
	end
end

return shatteredCore
