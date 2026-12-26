-- What every emote's effects are built of (emoteFx, danceFx), in the house look (VFX.md 30, 39, 68, 105): studded cubes, a
-- square ring, a white-hot heart, dust, what a limb leaves behind it, and a colour as each of them wears it.
local dapKit = require(script.Parent.dapKit)
local fxBudget = require(script.Parent.fxBudget)
local voxels = require(script.Parent.voxels)

local emoteLayers = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
local BLOCK = voxels.BLOCK
local numbers, ramp = dapKit.Numbers, dapKit.Ramp

-- A colour, worked out once: hot to dark for what is solid, light, a ring on the floor (never born white: on sand it is a
-- slab of light), what a limb leaves (many of them lie over one another there: no white), and the deep tone among the bright.
export type THue = {
	Main: Color3,
	Paint: ColorSequence,
	Light: ColorSequence,
	Ring: ColorSequence,
	Trail: ColorSequence,
	Wash: ColorSequence,
	Deep: ColorSequence,
}
export type TMake = (name: string, texture: string) -> ParticleEmitter
export type TCubes = { Size: number, Life: NumberRange, Speed: NumberRange, Spread: number, Drag: number, Lift: number }

-- Where a dancer is, this frame: how far into its dance, how long a round of that is, its feet, both palms and both soles
-- (right then left), and how its chest and head stand.
export type TDancer = {
	Name: string,
	At: number,
	Round: number,
	Scale: number,
	Feet: Vector3,
	Palms: { Vector3 },
	Soles: { Vector3 },
	Torso: CFrame,
	Head: CFrame,
	Look: Vector3,
}
-- What is heard (the bank's `Emotes`): its cue, where, how loud and how fast beside itself.
export type TPlay = (cue: string, at: Vector3, volume: number?, speed: number?) -> ()

function emoteLayers.Hue(color: Color3): THue
	local hot = color:Lerp(WHITE, 0.85)
	return table.freeze({
		Main = color,
		Paint = ramp({ hot, color, color:Lerp(BLACK, 0.22), color:Lerp(BLACK, 0.5) }, { 0, 0.15, 0.65, 1 }),
		Light = ramp({ hot, color, color:Lerp(BLACK, 0.12) }, { 0, 0.18, 1 }),
		Ring = ramp({ color:Lerp(WHITE, 0.45), color, color:Lerp(BLACK, 0.12) }, { 0, 0.2, 1 }),
		Trail = ColorSequence.new(color:Lerp(WHITE, 0.15), color:Lerp(BLACK, 0.3)),
		Wash = ColorSequence.new(color),
		Deep = ColorSequence.new(color:Lerp(BLACK, 0.35), color:Lerp(BLACK, 0.62)),
	})
end

-- Studded cubes: they swell as they fly out, hang and pop.
function emoteLayers.Cubes(make: TMake, name: string, of: TCubes): ParticleEmitter
	local one = make(name, BLOCK)
	one.SpreadAngle = Vector2.new(of.Spread, of.Spread)
	one.Lifetime, one.Speed, one.Drag = of.Life, of.Speed, of.Drag
	one.Acceleration = Vector3.new(0, of.Lift, 0)
	one.Size = numbers({ 0, 0.5, 0.25, 1, 0.75, 0.8, 1, 0 }, of.Size, 0.3)
	one.LightEmission, one.Brightness, one.ZOffset = 0.5, 1.4, 0.4

	return one
end

function emoteLayers.Heart(make: TMake, size: number)
	local core = dapKit.Drawn(make, "Core", BLOCK, { 0, 1, 1, 0.12 }, 0.1, 1)
	core.Size = numbers({ 0, 1, 1, 0.12 }, size)
	core.LightEmission, core.Brightness = 1, 1.6
end

-- A square ring lying flat, most of its growth in its first quarter. `glow` and `bright`: its LightEmission and Brightness.
function emoteLayers.Ring(
	make: TMake,
	name: string,
	texture: string,
	points: { number },
	seconds: number,
	glow: number,
	bright: number
): ParticleEmitter
	local one = dapKit.Flat(make, name, texture, points, seconds, 0.25)
	one.Transparency = numbers({ 0, 0, 0.5, 0.12, 1, 1 })
	one.LightEmission, one.Brightness = glow, bright

	return one
end

function emoteLayers.Dust(
	make: TMake,
	name: string,
	size: number,
	speed: NumberRange,
	spread: number,
	life: NumberRange
): ParticleEmitter
	local puffs = make(name, dapKit.PUFF)
	puffs.SpreadAngle = Vector2.new(spread, spread)
	puffs.Lifetime, puffs.Speed, puffs.Drag = life, speed, 5
	puffs.Size = numbers({ 0, 0.4, 0.3, 1, 1, 1.5 }, size)
	puffs.Transparency = numbers({ 0, 0.4, 0.4, 0.6, 1, 1 })
	puffs.LightEmission = 0

	return puffs
end

-- (A pool has as many copies as one frame can ask of it: what is in the air does not mind its copy being moved on.)
local trailPool = dapKit.NewPool(16, function(make)
	local trail = make("Trail", BLOCK)
	trail.SpreadAngle = Vector2.new(180, 180)
	trail.Lifetime, trail.Speed = NumberRange.new(0.22, 0.36), NumberRange.new(0.1, 0.7)
	trail.Size = numbers({ 0, 0.62, 0.4, 0.46, 1, 0 })
	trail.LightEmission, trail.Brightness, trail.ZOffset = 0.2, 1.2, 0.2
end)
emoteLayers.TrailPool = trailPool

-- Blocks left along the way `limb` has gone since the last frame, `at` where it is now. `limbs` is the caller's to keep.
function emoteLayers.Trail(limbs: { [string]: Vector3 }, limb: string, at: Vector3, color: THue, dt: number)
	local from = limbs[limb] or at
	limbs[limb] = at
	local many = math.min(dapKit.Many(85, dt), 5)
	for k = 1, many do
		local on = from:Lerp(at, k / many)
		local copy = dapKit.Take(trailPool, on)
		copy.Layers.Trail.Color = color.Trail
		fxBudget.Emit(copy.Layers.Trail, 1, on)
	end
end

return table.freeze(emoteLayers)
