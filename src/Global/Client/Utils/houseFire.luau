-- The house fire (VFX.md 88, round 2: the Fireball's and the Electric Guitar's, Assets/effects/fireball): opaque square
-- pixels born white-hot and cooling through yellow and orange to a deep red while still solid, half light, an unlit
-- burnt brown twin on the same flight, and warm soot over it. Never a coloured puff or a soft glow: those read as smoke
-- that changed colour. Each function dresses an emitter its kit made (counted in its kit's own set), so every kit
-- burns with one fire.
local voxels = require(script.Parent.voxels)

local houseFire = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
houseFire.Sprites = table.freeze({
	BLOCK = voxels.BLOCK,
	PUFF = "rbxassetid://137289777881204",
})

houseFire.Flame = table.freeze({
	Hot = Color3.fromRGB(255, 248, 215),
	Yellow = Color3.fromRGB(255, 210, 66),
	Amber = Color3.fromRGB(255, 166, 38),
	Orange = Color3.fromRGB(246, 118, 24),
	Red = Color3.fromRGB(216, 72, 22),
	Deep = Color3.fromRGB(156, 38, 24),
	Ember = Color3.fromRGB(92, 24, 22),
	-- What has no light of its own, never dark red: unlit, that falls like a drop of blood (VFX.md 142).
	Burnt = Color3.fromRGB(142, 68, 28),
	BurntDark = Color3.fromRGB(74, 50, 40),
	Soot = Color3.fromRGB(84, 70, 64),
	SootPale = Color3.fromRGB(138, 128, 122),
})
local Flame = houseFire.Flame

-- A shape that is half light (the kits' SHAPE_EMISSION): fire with a body, not a glow.
houseFire.SHAPE_EMISSION = 0.5

-- A fire pixel's life: it leaves the pale end fast (lingering there, a clump of them over a bright sky read as one
-- washed-out yellow blob).
houseFire.RAMP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Hot),
	ColorSequenceKeypoint.new(0.06, Flame.Yellow),
	ColorSequenceKeypoint.new(0.2, Flame.Amber),
	ColorSequenceKeypoint.new(0.45, Flame.Orange),
	ColorSequenceKeypoint.new(0.75, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.Deep),
})
-- Fire shed away from its source is past white already (the Fireball's FIRE_LATE): a dense pour of fresh pixels all
-- white-hot at once blooms into one white ball.
houseFire.LATE_RAMP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Yellow),
	ColorSequenceKeypoint.new(0.3, Flame.Orange),
	ColorSequenceKeypoint.new(0.65, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.Ember),
})
-- A blast's body (VFX.md 68): the same fire going on to the ember while still solid, so the ball keeps its shape as
-- it cools and never fades out pale.
local BODY_RAMP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Hot),
	ColorSequenceKeypoint.new(0.04, Flame.Yellow),
	ColorSequenceKeypoint.new(0.13, Flame.Amber),
	ColorSequenceKeypoint.new(0.3, Flame.Orange),
	ColorSequenceKeypoint.new(0.55, Flame.Red),
	ColorSequenceKeypoint.new(0.8, Flame.Deep),
	ColorSequenceKeypoint.new(1, Flame.Ember),
})
local SHADE_RAMP = ColorSequence.new(Flame.Burnt, Flame.BurntDark)

-- One fire: its pixels `Size` big at their fullest, living `Life`, thrown at `Speed` in a cone `Spread` degrees about
-- the emitter's `Direction` (Top), rising at `Rise` (8) in `Drag` (2). `Colors` and `Shades` repaint it (a curse's
-- blue fire).
export type TFire = {
	Size: number,
	Life: NumberRange,
	Speed: NumberRange,
	Spread: number,
	Direction: Enum.NormalId?,
	Rise: number?,
	Drag: number?,
	Colors: ColorSequence?,
	Shades: ColorSequence?,
}

-- A size over a particle's life, each key (time, size, envelope): a little apart in their sizes, so the fire is not a
-- grid of one pixel.
local function sized(points: { { number } }): NumberSequence
	local keys = table.create(#points)
	for i, point in points do
		keys[i] = NumberSequenceKeypoint.new(point[1], point[2], point[3] or 0)
	end
	return NumberSequence.new(keys)
end

local function flight(emitter: ParticleEmitter, fire: TFire, share: number)
	emitter.Texture = houseFire.Sprites.BLOCK
	voxels.Dress(emitter)
	emitter.EmissionDirection = fire.Direction or Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(fire.Spread, fire.Spread)
	emitter.Lifetime = NumberRange.new(fire.Life.Min * share, fire.Life.Max * share)
	emitter.Speed = NumberRange.new(fire.Speed.Min * share, fire.Speed.Max * share)
	emitter.Drag = fire.Drag or 2
	emitter.Acceleration = Vector3.new(0, fire.Rise or 8, 0)
	-- A pixel is never turned (VFX.md 30).
	emitter.Rotation = NumberRange.new(0)
	emitter.RotSpeed = NumberRange.new(0)
	emitter.LightInfluence = 0
end

-- Tongues of fire on `emitter`: fire pixels growing, then cooling as they shrink away.
function houseFire.Tongue(emitter: ParticleEmitter, fire: TFire): ParticleEmitter
	local size = fire.Size
	flight(emitter, fire, 1)
	emitter.Size = sized({
		{ 0, size * 0.55, size * 0.15 },
		{ 0.25, size, size * 0.2 },
		{ 0.7, size * 0.7, size * 0.15 },
		{ 1, 0 },
	})
	emitter.Transparency = NumberSequence.new(0)
	emitter.Color = fire.Colors or houseFire.RAMP
	emitter.LightEmission = houseFire.SHAPE_EMISSION
	emitter.Brightness = 1.5
	return emitter
end

-- The fire's unlit dark twin on `emitter`: the deep among the bright on the same flight, a little smaller and shorter
-- lived. Run it at about half the fire's count.
function houseFire.Shade(emitter: ParticleEmitter, fire: TFire): ParticleEmitter
	local size = fire.Size
	flight(emitter, fire, 0.9)
	emitter.SpreadAngle = Vector2.new(fire.Spread + 2, fire.Spread + 2)
	emitter.Size = sized({
		{ 0, size * 0.45, size * 0.12 },
		{ 0.25, size * 0.8, size * 0.15 },
		{ 0.7, size * 0.55, size * 0.1 },
		{ 1, 0 },
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.85, 0),
		NumberSequenceKeypoint.new(1, 0.5),
	})
	emitter.Color = fire.Shades or SHADE_RAMP
	emitter.LightEmission = 0
	emitter.Brightness = 1
	emitter.ZOffset = -0.05
	return emitter
end

-- A blast's ball of fire on `emitter` (the Fireball's burst): big pixels, solid to the end, cooling to the ember,
-- thrown out to about `radius` and rising. Its dark twin is BodyShade.
function houseFire.Body(emitter: ParticleEmitter, radius: number): ParticleEmitter
	local size = radius * 0.65
	flight(emitter, {
		Size = size,
		Life = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(radius * 1.3, radius * 3.3),
		Spread = 180,
		Rise = 7,
		Drag = 6,
	}, 1)
	emitter.Size = sized({
		{ 0, size * 0.45, size * 0.12 },
		{ 0.15, size, size * 0.25 },
		{ 0.6, size * 0.75, size * 0.18 },
		{ 1, 0 },
	})
	emitter.Transparency = NumberSequence.new(0)
	emitter.Color = BODY_RAMP
	emitter.LightEmission = 0.35
	emitter.Brightness = 1.4
	emitter.ZOffset = 1
	return emitter
end

-- The ball's unlit dark twin on `emitter`: Body's flight a little shorter, in the deep, just behind the fire. Throw
-- about half the ball's count.
function houseFire.BodyShade(emitter: ParticleEmitter, radius: number): ParticleEmitter
	houseFire.Body(emitter, radius * 0.85)
	emitter.Color = SHADE_RAMP
	emitter.LightEmission = 0
	emitter.Brightness = 1
	emitter.ZOffset = 0.9
	return emitter
end

-- Soot over fire on `emitter`, puffs `size` big at their fullest: paint, not light, a warm dark grey (never black: a
-- black cloud reads as a hole).
function houseFire.Soot(emitter: ParticleEmitter, size: number): ParticleEmitter
	emitter.Texture = houseFire.Sprites.PUFF
	houseFire.Sheet(emitter)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(20, 20)
	emitter.Lifetime = NumberRange.new(0.8, 1.2)
	emitter.Speed = NumberRange.new(5, 8)
	emitter.Drag = 1.5
	emitter.Acceleration = Vector3.new(0, 4, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.35),
		NumberSequenceKeypoint.new(0.35, size * 0.8),
		NumberSequenceKeypoint.new(1, size * 1.15),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rotation = NumberRange.new(0)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.Color = ColorSequence.new(Flame.Soot, Flame.SootPale)
	emitter.LightEmission = 0.05
	emitter.LightInfluence = 0
	emitter.ZOffset = houseFire.SMOKE_BEHIND
	return emitter
end

-- The puff sprite is four puffs on a 2x2 sheet (the kits' FLIPBOOK_GRID2X2): an emitter drawing it without the sheet
-- draws all four on every particle, a clump of balls. Every emitter of the puff goes through here, and is set back
-- behind whatever shares its place (SMOKE_BEHIND): two emitters at one point with the same ZOffset are sorted in no
-- fixed order, so smoke over a fire or a ribbon covered it on one frame and not the next (the user's, 2026-12-20). A
-- kit that wants a puff in front sets its own ZOffset after this.
houseFire.SMOKE_BEHIND = -0.6
function houseFire.Sheet(emitter: ParticleEmitter)
	emitter.ZOffset = houseFire.SMOKE_BEHIND
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookFramerate = NumberRange.new(0)
	emitter.FlipbookStartRandom = true
end

return houseFire
