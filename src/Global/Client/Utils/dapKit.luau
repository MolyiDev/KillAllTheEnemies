-- What a dap's effects are made with (dapFx, dapBlast): the house's layers built in code (VFX.md 30, 51, 68), so nothing
-- of them stands in a place's files, their copies taken in turn (an emitter moved and fired twice in a frame draws one
-- burst, VFX.md 6) and built a few a frame before they are wanted.
-- They run at the match's clock, but for a pool made real.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.fxBudget)
local houseFire = require(script.Parent.houseFire)
local scaledEmitters = require(script.Parent.scaledEmitters)
local voxels = require(script.Parent.voxels)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local dapKit = {}

dapKit.PUFF = houseFire.Sprites.PUFF

local WHITE = Color3.new(1, 1, 1)
local BLOCK = voxels.BLOCK
local PUFF = dapKit.PUFF
local SOFT = "rbxassetid://131076345923453"
local ALONG = Enum.ParticleOrientation.VelocityParallel
local LYING = Enum.ParticleOrientation.VelocityPerpendicular
local rgb = Color3.fromRGB

-- Hot to dark, as a fire's paint goes.
export type TTones = { Hot: Color3, Pale: Color3, Hue: Color3, Deep: Color3, Dusk: Color3, Dark: Color3 }
dapKit.GOLD = table.freeze({
	Hot = rgb(255, 248, 215),
	Pale = rgb(255, 214, 96),
	Hue = rgb(255, 176, 38),
	Deep = rgb(240, 126, 14),
	Dusk = rgb(184, 84, 16),
	Dark = rgb(112, 50, 18),
})
dapKit.RED = table.freeze({
	Hot = rgb(255, 244, 206),
	Pale = rgb(255, 178, 54),
	Hue = rgb(255, 112, 26),
	Deep = rgb(226, 58, 18),
	Dusk = rgb(150, 32, 18),
	Dark = rgb(82, 20, 20),
})

export type TLayers = { [string]: ParticleEmitter }
export type TCopy = { Host: Attachment, Layers: TLayers }
type TMake = (name: string, texture: string) -> ParticleEmitter
export type TPool = {
	Copies: { TCopy },
	Turn: number,
	Most: number,
	IsReal: boolean,
	Build: (make: TMake) -> (),
	-- Its emitters on the match's clock, kept to it while it has anything in the air (IN_AIR).
	Particles: scaledEmitters.TSet,
	UsedAt: number,
}

-- Everything a pool throws is gone this long after it threw last (real seconds, through a mega one's slow frames).
local IN_AIR = 4
-- Every pool that has thrown: a scale written is an engine call an emitter, and most of them have nothing in the air.
local used: { [TPool]: true } = {}
local lobbyFloor: RaycastParams? = nil
local random = Random.new()
-- Pools with copies still to build (Warm), the first of them first.
local waiting: { TPool } = {}

-- What the floor is, for sightCast: nil in a match (its Workspace.Arena), the lobby's own map where there is none.
function dapKit.FloorParams(): RaycastParams?
	if Workspace:FindFirstChild("Arena") then return nil end
	if lobbyFloor then return lobbyFloor end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyFloor = params

	return params
end

function dapKit.Numbers(points: { number }, scale: number?, loose: number?): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		local value = points[i + 1] * (scale or 1)
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], value, value * (loose or 0))
	end

	return NumberSequence.new(keys)
end
local numbers = dapKit.Numbers

-- Evenly along a life, or at the `times` given.
function dapKit.Ramp(colors: { Color3 }, times: { number }?): ColorSequence
	local keys = table.create(#colors)
	for i, color in colors do
		keys[i] = ColorSequenceKeypoint.new(if times then times[i] else (i - 1) / (#colors - 1), color)
	end

	return ColorSequence.new(keys)
end
local ramp = dapKit.Ramp

-- ============================== Copies ==============================

function dapKit.NewPool(most: number, build: (make: TMake) -> (), isReal: boolean?): TPool
	return {
		Copies = {},
		Turn = 0,
		Most = most,
		IsReal = isReal == true,
		Build = build,
		Particles = scaledEmitters.New(),
		UsedAt = -math.huge,
	}
end

local function build(pool: TPool): TCopy
	local host = Instance.new("Attachment")
	host.Name = "Dap"
	local layers: TLayers = {}
	pool.Build(function(name: string, texture: string): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name, emitter.Texture = name, texture
		if texture == PUFF then houseFire.Sheet(emitter) end
		emitter.Rate, emitter.LightInfluence, emitter.Rotation = 0, 0, NumberRange.new(0)
		emitter.EmissionDirection = Enum.NormalId.Top
		layers[name] = emitter
		return emitter
	end)
	-- Dressed once they are set, and not a frame later (voxels.Dress): the first burst may be in this one.
	for _, emitter in layers do
		voxels.Paint(emitter)
		if not pool.IsReal then scaledEmitters.Add(pool.Particles, emitter) end
		emitter.Parent = host
	end
	host.Parent = Workspace.Terrain
	local copy = { Host = host, Layers = layers }
	table.insert(pool.Copies, copy)

	return copy
end

-- Every copy of `pool` built ahead, a few a frame (Step).
function dapKit.Warm(pool: TPool)
	if #pool.Copies < pool.Most and not table.find(waiting, pool) then table.insert(waiting, pool) end
end

-- The next copy of `pool`, put at `at` with its layers thrown along `way` (up, with none).
function dapKit.Take(pool: TPool, at: Vector3, way: Vector3?): TCopy
	pool.Turn = pool.Turn % pool.Most + 1
	local copy = pool.Copies[pool.Turn] or build(pool)
	pool.UsedAt = os.clock()
	if not pool.IsReal and not used[pool] then
		used[pool] = true
		scaledEmitters.Set(pool.Particles, TimeCore.TimeScale)
	end
	copy.Host.WorldCFrame = if not way
			or way.Magnitude < 1e-3
			or math.abs(way.Unit.Y) > 0.999
		then CFrame.new(at)
		else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)

	return copy
end

-- `counts` of `copy`'s layers thrown; `at` is where the budget takes them to be (fxBudget.Emit).
function dapKit.Throw(copy: TCopy, counts: { [string]: number }, at: Vector3?)
	for name, count in counts do
		local layer = copy.Layers[name]
		if layer and count > 0 then fxBudget.Emit(layer, count, at) end
	end
end

-- Whatever `pool` still has in the air gone: a copy left out of view stops ageing what it threw (VFX.md 25), and it would
-- hang there for good.
function dapKit.Clear(pool: TPool)
	for _, copy in pool.Copies do
		for _, layer in copy.Layers do
			layer:Clear()
		end
	end
end

-- `rate` a second as whole ones this frame, right over many frames whatever their length.
function dapKit.Many(rate: number, dt: number): number
	return math.floor(rate * dt + random:NextNumber())
end

-- Once a frame: the match's clock on every layer, and up to `most` copies built of what waits.
function dapKit.Step(most: number)
	local now, scale = os.clock(), TimeCore.TimeScale
	for pool in used do
		if now - pool.UsedAt > IN_AIR and scale > 0 then
			used[pool] = nil
			continue
		end
		scaledEmitters.Set(pool.Particles, scale)
	end
	for _ = 1, most do
		local pool = waiting[1]
		if not pool then return end
		if #pool.Copies < pool.Most then build(pool) end
		if #pool.Copies >= pool.Most then table.remove(waiting, 1) end
	end
end

-- ============================== Layers ==============================
-- Each is the pistol kit's of its name (Assets/effects/pistol/make_pistol_effects_rbxmx.py), at `size` of the rocket's.

-- A drawn picture standing where it is: `points` its size over its life.
function dapKit.Drawn(make: TMake, name: string, texture: string, points: { number }, seconds: number, z: number)
	local one = make(name, texture)
	one.Lifetime, one.Speed = NumberRange.new(seconds), NumberRange.new(0)
	one.Size, one.ZOffset = numbers(points), z
	one.LightEmission, one.Brightness = 0, 1
	return one
end

-- One picture lying on the floor.
function dapKit.Flat(make: TMake, name: string, texture: string, points: { number }, seconds: number, z: number)
	local one = make(name, texture)
	one.Orientation = LYING
	one.Lifetime, one.Speed = NumberRange.new(seconds), NumberRange.new(0.01)
	one.Size, one.ZOffset = numbers(points), z
	one.LightEmission = 1
	return one
end

-- The light it stands in: a flash, and what stays of it behind the fire.
function dapKit.Glow(make: TMake, size: number, tones: TTones)
	local bloom = make("Bloom", SOFT)
	bloom.Lifetime, bloom.Speed = NumberRange.new(0.3, 0.34), NumberRange.new(0)
	bloom.Size = numbers({ 0, 26, 1, 17 }, size)
	bloom.Color = ramp({ tones.Hot, tones.Pale, tones.Hue })
	bloom.Transparency = numbers({ 0, 0.35, 0.4, 0.65, 1, 1 })
	bloom.LightEmission, bloom.Brightness, bloom.ZOffset = 1, 1.2, -1
	local after = make("Afterglow", SOFT)
	after.Lifetime, after.Speed = NumberRange.new(0.45, 0.55), NumberRange.new(0.01)
	after.Size = numbers({ 0, 14, 0.3, 18, 1, 20 }, size)
	after.Color = ramp({ tones.Pale, tones.Hue, tones.Deep })
	after.Transparency = numbers({ 0, 0.45, 0.35, 0.6, 1, 1 })
	after.LightEmission, after.Brightness, after.ZOffset = 1, 1.2, -0.8
end

-- Light, sparks on arcs, bursts round its edge and points that flicker after it (VFX.md 51). `spread` keeps them in a
-- cone about the way they are thrown: a whole ball of them goes through the lens of whoever stands in it.
function dapKit.Details(make: TMake, size: number, tones: TTones, spread: number)
	local cone = Vector2.new(spread, spread)
	local streaks = make("Streaks", BLOCK)
	streaks.Orientation = ALONG
	streaks.Squash = numbers({ 0, -2.8, 0.5, -1.8, 1, -1.2 })
	streaks.SpreadAngle = cone
	streaks.Lifetime, streaks.Speed = NumberRange.new(0.3, 0.5), NumberRange.new(62 * size, 112 * size)
	streaks.Drag, streaks.Acceleration = 2.5, Vector3.new(0, -34 * size, 0)
	streaks.Size = numbers({ 0, 1.15, 0.7, 0.85, 1, 0 }, size)
	streaks.Color = ramp({ tones.Hot, tones.Pale, tones.Deep, tones.Dusk }, { 0, 0.2, 0.7, 1 })
	streaks.LightEmission, streaks.Brightness = 1, 1.8
	local pops = make("Pops", BLOCK)
	pops.SpreadAngle = cone
	pops.Lifetime, pops.Speed, pops.Drag = NumberRange.new(0.55, 0.8), NumberRange.new(45 * size, 70 * size), 5
	pops.Acceleration = Vector3.new(0, 6 * size, 0)
	pops.Size = numbers({ 0, 0, 0.4, 0, 0.44, 2, 0.58, 2.8, 1, 0 }, size)
	pops.Color = ramp({ tones.Hot, tones.Hot, tones.Hue, tones.Deep, tones.Dusk }, { 0, 0.42, 0.52, 0.72, 1 })
	pops.LightEmission, pops.Brightness, pops.ZOffset = 0.5, 1.6, 1.2
	local glints = make("Glints", BLOCK)
	glints.SpreadAngle = cone
	glints.Lifetime, glints.Speed, glints.Drag = NumberRange.new(0.8, 1.4), NumberRange.new(16 * size, 38 * size), 3
	glints.Acceleration = Vector3.new(0, 3 * size, 0)
	glints.Size = numbers({ 0, 0.8, 0.8, 0.6, 1, 0 }, size)
	glints.Color = ramp({ tones.Hot, tones.Pale, tones.Hue }, { 0, 0.12, 1 })
	glints.Transparency = numbers({ 0, 0, 0.15, 0.7, 0.3, 0, 0.45, 0.8, 0.6, 0.1, 0.8, 0.75, 1, 1 })
	glints.LightEmission, glints.Brightness = 1, 2
end

export type TPaint = {
	Size: number,
	Life: NumberRange,
	Speed: NumberRange,
	Spread: number,
	Drag: number,
	Rise: number,
	Tones: TTones,
	Z: number?,
	Emission: number?,
	-- The deep tone among the bright, on the same flight.
	Shade: boolean?,
}

-- Fire's paint: born white-hot, ending dark while still solid.
function dapKit.Paint(make: TMake, name: string, paint: TPaint)
	local tones = paint.Tones
	local one = make(name, BLOCK)
	one.SpreadAngle = Vector2.new(paint.Spread, paint.Spread)
	one.Lifetime, one.Speed, one.Drag = paint.Life, paint.Speed, paint.Drag
	one.Acceleration = Vector3.new(0, paint.Rise, 0)
	one.Size = numbers({ 0, 0.55, 0.22, 1, 0.8, 0.8, 1, 0 }, paint.Size, 0.25)
	one.Color = if paint.Shade
		then ColorSequence.new(tones.Dusk, tones.Dark)
		else ramp(
			{ tones.Hot, tones.Pale, tones.Hue, tones.Deep, tones.Dusk, tones.Dark },
			{ 0, 0.07, 0.24, 0.5, 0.78, 1 }
		)
	one.LightEmission = if paint.Shade then 0 else paint.Emission or 0.4
	one.Brightness = if paint.Shade then 1 else 1.5
	one.ZOffset = paint.Z or (if paint.Shade then 0.2 else 0.4)
	return one
end

-- Dust, never light; its colour is the floor's (dapKit.Dust writes it).
function dapKit.Puffs(make: TMake, name: string, size: number, life: NumberRange, speed: NumberRange, spread: number)
	local one = make(name, PUFF)
	one.SpreadAngle = Vector2.new(spread, spread)
	one.Lifetime, one.Speed, one.Drag = life, speed, 3.8
	one.Acceleration = Vector3.new(0, 2, 0)
	one.Size = numbers({ 0, 0.3, 0.3, 0.7, 1, 1 }, size)
	one.Transparency = numbers({ 0, 0.3, 0.45, 0.55, 1, 1 })
	one.RotSpeed = NumberRange.new(-40, 40)
	one.LightEmission = 0
	return one
end

-- A floor's own colour as its dust.
function dapKit.Dust(floor: Color3): ColorSequence
	return ColorSequence.new(floor:Lerp(WHITE, 0.45), floor:Lerp(WHITE, 0.25))
end

return dapKit
