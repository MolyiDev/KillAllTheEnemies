-- Where the deep giants' ray lands and burns (deepRay): the breaker's own landing (breakerBlast.Burn, VFX.md 131) in his violet, the brightest place of the whole ray: a
-- white heart, a stream of studded voxels thrown back out along it, half of them dark and unlit, sparks, a jet along the ray and a little smoke. One for
-- each place it lands on, named by its owner and kept. A rate is written on a change alone.
local coreGiantGround = require(script.Parent.coreGiantGround)
local creatureFx = require(script.Parent.creatureFx)
local deepRay = require(script.Parent.deepRay)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local deepBurn = {}

local UP = Vector3.yAxis
local SPRITES, COLORS = creatureFx.SPRITES, deepRay.COLORS
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

-- Each a second at full strength.
local RATES: { [string]: number } = table.freeze({
	Heart = 18,
	Floor = 14,
	Spray = 62,
	SprayShade = 42,
	Sparks = 44,
	Jet = 20,
	Smoke = 5,
})
local STEPS = 6
-- So many places burning at once; one over it is not drawn.
local MOST = 6

type TKit = { Host: Attachment, Flat: Attachment, Layers: { [string]: ParticleEmitter }, Shown: number }
local burning: { [any]: TKit } = {}
local spare: { TKit } = {}
local made = 0

local function build(): TKit
	local host = burstHost.New("DeepBurn")
	local layers: { [string]: ParticleEmitter } = {}
	local flat = burstHost.New("DeepBurnFloor")
	local function layer(name: string, texture: string, at: Attachment?): ParticleEmitter
		local emitter = creatureFx.NewEmitter(name, texture, at or host)
		emitter.EmissionDirection = Enum.NormalId.Top
		layers[name] = emitter
		return emitter
	end
	local heart = layer("Heart", SPRITES.SOFT)
	heart.Lifetime = NumberRange.new(0.08, 0.14)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 12, 1, 17 })
	heart.Transparency = numbers({ 0, 0.3, 1, 0.82 })
	heart.Color = ramp(COLORS.Gold, COLORS.Rose)
	heart.LightEmission = 1
	heart.Brightness = 1.4
	heart.ZOffset = 2.5
	-- Its light on the slabs it lands on.
	local floor = layer("Floor", SPRITES.SOFT, flat)
	floor.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	floor.LockedToPart = false
	floor.Lifetime = NumberRange.new(0.16, 0.26)
	floor.Speed = NumberRange.new(0.02)
	floor.Size = numbers({ 0, 20, 1, 26 })
	floor.Transparency = numbers({ 0, 0.45, 1, 1 })
	floor.Color = ramp(COLORS.Pale, COLORS.Hue)
	floor.LightEmission = 1
	floor.Brightness = 1.2
	for name, isShade in { Spray = false, SprayShade = true } :: { [string]: boolean } do
		local spray = layer(name, SPRITES.BLOCK)
		spray.SpreadAngle = Vector2.new(74, 74)
		spray.Lifetime = NumberRange.new(0.35, 0.75)
		spray.Speed = NumberRange.new(24, 70)
		spray.Drag = 2.6
		spray.Acceleration = Vector3.new(0, -52, 0)
		spray.Size = numbers({ 0, 0.7, 0.3, 1.4, 0.8, 0.9, 1, 0 })
		spray.Color = if isShade
			then ramp(COLORS.Hue, COLORS.Deep, COLORS.Night)
			else ramp(COLORS.Gold, COLORS.Pale, COLORS.Hue, COLORS.Deep)
		spray.LightEmission = if isShade then 0 else 0.45
		spray.Brightness = if isShade then 1.1 else 1.5
		spray.ZOffset = 0.6
	end
	for name, look in
		{ Sparks = { 66, 0.42, 58, 124, 1.2, -2.5 }, Jet = { 24, 0.2, 80, 150, 2, -3.4 } } :: { [string]: { number } }
	do
		local sparks = layer(name, SPRITES.BLOCK)
		sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparks.Squash = numbers({ 0, look[6], 1, look[6] * 0.6 })
		sparks.SpreadAngle = Vector2.new(look[1], look[1])
		sparks.Lifetime = NumberRange.new(look[2] / 2, look[2])
		sparks.Speed = NumberRange.new(look[3], look[4])
		sparks.Drag = 2.5
		sparks.Acceleration = Vector3.new(0, -40, 0)
		sparks.Size = numbers({ 0, look[5], 1, 0.4 })
		sparks.Transparency = numbers({ 0, 0.1, 1, 0.4 })
		sparks.Color = ramp(COLORS.Gold, COLORS.Pale, COLORS.Hue)
		sparks.LightEmission = 1
		sparks.Brightness = 2
		sparks.ZOffset = 0.8
	end
	local smoke = layer("Smoke", SPRITES.PUFF)
	smoke.SpreadAngle = Vector2.new(50, 50)
	smoke.Lifetime = NumberRange.new(0.8, 1.3)
	smoke.Speed = NumberRange.new(8, 16)
	smoke.Drag = 2
	smoke.Acceleration = Vector3.new(0, 9, 0)
	smoke.Size = numbers({ 0, 2, 1, 5 })
	smoke.Transparency = numbers({ 0, 0.62, 0.5, 0.78, 1, 1 })
	smoke.Color = ramp(COLORS.Rose, COLORS.Deep)
	return { Host = host, Flat = flat, Layers = layers, Shown = 0 }
end

local function rate(kit: TKit, strength: number)
	local step = math.ceil(math.clamp(strength, 0, 1) * STEPS) / STEPS
	if step == kit.Shown then return end
	kit.Shown = step
	local share = step * fxBudget.Share()
	for name, each in RATES do
		local emitter = kit.Layers[name]
		emitter.Rate = each * share
		emitter.Enabled = share > 0
	end
end

-- The ray burns at `at` from now on, thrown back along `back`: again each time that moves. `strength` 0 to 1.
function deepBurn.At(id: any, at: Vector3, back: Vector3, strength: number)
	local kit = burning[id]
	if not kit then
		local free = table.remove(spare)
		if not free then
			if made >= MOST then return end
			made += 1
			free = build()
		end
		kit = free :: TKit
		burning[id] = kit
	end
	-- Off the face it lands on: thrown from it, half of the stream is inside.
	local way = back + UP * 0.25
	local _, floor = coreGiantGround.At(at + UP, true)
	local off = at + back * 1.5
	burstHost.Place(kit.Host, CFrame.lookAt(off, off + way) * CFrame.Angles(-math.pi / 2, 0, 0))
	burstHost.PlaceAt(kit.Flat, Vector3.new(at.X, (floor and floor.Y or at.Y - 1) + 0.3, at.Z))
	rate(kit, strength)
end

-- `id` burns no more (nil: none of them does).
function deepBurn.Out(id: any?)
	for name, kit in burning do
		if id ~= nil and name ~= id then continue end
		rate(kit, 0)
		burning[name] = nil
		table.insert(spare, kit)
	end
end

return deepBurn
