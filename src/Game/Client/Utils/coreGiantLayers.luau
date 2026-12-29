-- The bursts the crystal giant is drawn with (coreGiantFx), in two materials and never a third: the house's fire (GlobalClient/Utils/
-- houseFire) for his lava, and his violet, which is the living crystal's alone, born near white and ending dark; and the grey of his rock.
-- Built in code, six copies taken in turn, so that several blows in one frame all draw (dinoFx.NewThrower).
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local coreGiantLava = require(script.Parent.coreGiantLava)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)

local coreGiantLayers = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local Flame = houseFire.Flame

coreGiantLayers.VIOLET = table.freeze({
	Pale = Color3.fromRGB(244, 226, 255),
	Hue = Color3.fromRGB(176, 104, 255),
	Deep = Color3.fromRGB(98, 38, 196),
	Cool = Color3.fromRGB(40, 16, 84),
})
local VIOLET = coreGiantLayers.VIOLET
coreGiantLayers.ROCK = table.freeze({
	Pale = Color3.fromRGB(128, 112, 112),
	Full = Color3.fromRGB(72, 62, 68),
	Deep = Color3.fromRGB(38, 32, 40),
})
local ROCK = coreGiantLayers.ROCK

local violet = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
local violetDark = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool)
-- Lava thrown: past white already, a dark skin on it before it lands.
local lava = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Yellow),
	ColorSequenceKeypoint.new(0.12, Flame.Amber),
	ColorSequenceKeypoint.new(0.4, Flame.Orange),
	ColorSequenceKeypoint.new(0.7, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.Ember),
})
coreGiantLayers.Ramps = table.freeze({ Violet = violet, Lava = lava })
-- A point of light that comes and goes as it drifts.
local flicker = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.65, 0.7, 0.8, 0.1, 1, 1 })
coreGiantLayers.Flicker = flicker

-- What is the floor's own dust, and its colour (the rock's until Tint says).
local dusty: { ParticleEmitter } = {}
local dust: ColorSequence? = nil

-- `emitter` throws the floor's dust, in its colour from now on.
function coreGiantLayers.Dusty(emitter: ParticleEmitter)
	emitter.Color = dust or ramp(ROCK.Pale, ROCK.Full)
	table.insert(dusty, emitter)
end

-- His dust in the colour of the floor it comes off.
function coreGiantLayers.Tint(color: Color3)
	local made = ramp(color:Lerp(Color3.new(1, 1, 1), 0.28), color:Lerp(Color3.new(1, 1, 1), 0.08))
	dust = made
	for _, emitter in dusty do
		emitter.Color = made
	end
end

coreGiantLayers.Throw = dinoFx.NewThrower("CoreGiantBurst", 6, function(layer)
	-- A blow's heart, one of each light: gone in a blink, biggest on its first frame; and the glow that stays after it.
	for name, color in
		{ FireCore = ramp(Flame.Hot, Flame.Amber), VioletCore = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Hue) }
	do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.08, 0.11)
			emitter.Speed = NumberRange.new(0)
			emitter.Size =
				numbers(if name == "FireCore" then { 0, 7, 0.4, 4, 1, 0.6 } else { 0, 3.6, 0.4, 2.2, 1, 0.4 })
			emitter.Color = color
			emitter.LightEmission = 1
			emitter.Brightness = 1.5
			emitter.ZOffset = 1.5
		end)
	end
	for name, color in { FireGlow = ramp(Flame.Orange, Flame.Red), VioletGlow = ramp(VIOLET.Hue, VIOLET.Deep) } do
		layer(name, SPRITES.SOFT, function(emitter)
			emitter.Lifetime = NumberRange.new(0.45, 0.6)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 15, 0.4, 21, 1, 24 })
			emitter.Transparency = numbers({ 0, 0.6, 0.5, 0.78, 1, 1 })
			emitter.Color = color
			emitter.LightEmission = 1
			emitter.ZOffset = -0.5
		end)
	end
	-- Long bars on the first frame and thick streaks after them, never seen to slow (VFX.md 69).
	for name, color in { FireBars = ramp(Flame.Hot, Flame.Amber, Flame.Red), VioletBars = violet } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(78, 78)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3.4, 1, -1.6 })
			emitter.Lifetime = NumberRange.new(0.12, 0.18)
			emitter.Speed = NumberRange.new(70, 120)
			emitter.Drag = 6
			emitter.Size = numbers({ 0, 1.4, 1, 0.45 })
			emitter.Color = color
			emitter.LightEmission = 1
			emitter.Brightness = 1.7
		end)
	end
	for name, color in { FireStreaks = ramp(Flame.Yellow, Flame.Orange, Flame.Red), VioletStreaks = violet } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(58, 58)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -2.8, 1, -1 })
			emitter.Lifetime = NumberRange.new(0.35, 0.55)
			emitter.Speed = NumberRange.new(55, 105)
			emitter.Drag = 1.6
			emitter.Acceleration = Vector3.new(0, -48, 0)
			emitter.Size = numbers({ 0, 1.25, 0.6, 0.85, 1, 0.1 })
			emitter.Color = color
			emitter.LightEmission = 0.8
			emitter.Brightness = 1.7
		end)
	end
	-- Lava thrown up: heavy cubes of it that climb, hang and come down, and its cooled skin with them.
	layer("Lava", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(24, 24)
		emitter.Lifetime = NumberRange.new(0.9, 1.5)
		emitter.Speed = NumberRange.new(26, 66)
		emitter.Acceleration = Vector3.new(0, -62, 0)
		emitter.Size = numbers({ 0, 1.3, 0.2, 2.5, 0.7, 1.9, 1, 0.5 })
		emitter.Color = lava
		emitter.LightEmission = 0.4
		emitter.Brightness = 1.5
	end)
	layer("Skin", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(30, 30)
		emitter.Lifetime = NumberRange.new(0.9, 1.4)
		emitter.Speed = NumberRange.new(24, 58)
		emitter.Acceleration = Vector3.new(0, -62, 0)
		emitter.Size = numbers({ 0, 1, 0.2, 1.9, 0.8, 1.5, 1, 0.4 })
		emitter.Color = ramp(Flame.Burnt, ROCK.Deep)
		emitter.LightEmission = 0
	end)
	-- A splash: small, quick, low.
	-- One drop of what runs off him: upright, its string over it.
	layer("Drop", coreGiantLava.DRIP, function(emitter)
		emitter.SpreadAngle = Vector2.zero
		emitter.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		emitter.Lifetime = NumberRange.new(0.6, 0.85)
		emitter.Speed = NumberRange.new(0)
		emitter.Acceleration = Vector3.new(0, -60, 0)
		emitter.Size = numbers({ 0, 0.8, 0.25, 2.3, 0.8, 2, 1, 0.6 })
		emitter.Color = coreGiantLava.COOLING
		emitter.LightEmission = 0.15
		emitter.Brightness = 1.15
	end)
	layer("Splash", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(52, 52)
		emitter.Lifetime = NumberRange.new(0.4, 0.7)
		emitter.Speed = NumberRange.new(13, 32)
		emitter.Acceleration = Vector3.new(0, -70, 0)
		emitter.Size = numbers({ 0, 0.6, 0.2, 1.2, 0.75, 0.9, 1, 0 })
		emitter.Color = lava
		emitter.LightEmission = 0.4
		emitter.Brightness = 1.5
	end)
	layer("Embers", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Lifetime = NumberRange.new(1.3, 2.4)
		emitter.Speed = NumberRange.new(6, 20)
		emitter.Drag = 1.6
		emitter.Acceleration = Vector3.new(0, 6, 0)
		emitter.Size = numbers({ 0, 0.5, 0.7, 0.4, 1, 0 })
		emitter.Transparency = flicker
		emitter.Color = houseFire.RAMP
		emitter.LightEmission = 0.8
	end)
	layer("Soot", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(45, 45)
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Speed = NumberRange.new(8, 20)
		emitter.Drag = 1.8
		emitter.Acceleration = Vector3.new(0, 5, 0)
		emitter.Size = numbers({ 0, 3, 0.35, 7, 1, 10.5 })
		emitter.Transparency = numbers({ 0, 0.55, 0.5, 0.72, 1, 1 })
		emitter.Color = ramp(Flame.Soot, Flame.SootPale)
		emitter.LightEmission = 0.03
		emitter.ZOffset = -2
	end)
	-- Rock: its dust, and the grit that falls back.
	layer("Dust", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(75, 75)
		emitter.Lifetime = NumberRange.new(0.7, 1.2)
		emitter.Speed = NumberRange.new(8, 20)
		emitter.Drag = 3.4
		emitter.Acceleration = Vector3.new(0, -4, 0)
		emitter.Size = numbers({ 0, 1.8, 0.3, 4, 1, 5.6 })
		emitter.Transparency = numbers({ 0, 0.3, 0.5, 0.55, 1, 1 })
		emitter.Color = ramp(ROCK.Pale, ROCK.Full)
		emitter.LightEmission = 0
		coreGiantLayers.Dusty(emitter)
	end)
	-- Lava drawn up into his mouth as he drinks: a rope of it, slowing as it comes.
	layer("Draw", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(7, 7)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -1.6, 1, -0.4 })
		emitter.Lifetime = NumberRange.new(0.3, 0.5)
		emitter.Speed = NumberRange.new(14, 24)
		emitter.Drag = 1.5
		emitter.Size = numbers({ 0, 0.6, 0.3, 1.3, 1, 0.3 })
		emitter.Color = lava
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.5
	end)
	-- The air of his roar going by: long pale streaks, gone before they slow.
	layer("Gust", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(9, 5)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3, 1, -3 })
		emitter.Lifetime = NumberRange.new(0.28, 0.42)
		emitter.Speed = NumberRange.new(95, 135)
		emitter.Drag = 1
		emitter.Size = numbers({ 0, 0.3, 0.3, 1.1, 1, 0.1 })
		emitter.Transparency = numbers({ 0, 0.25, 0.6, 0.45, 1, 1 })
		emitter.Color = ramp(Color3.fromRGB(255, 226, 190), Color3.fromRGB(255, 176, 110))
		emitter.LightEmission = 0.6
	end)
	-- The same pressed out sideways by a blow: it runs off along the floor.
	layer("Press", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(24, 10)
		emitter.Lifetime = NumberRange.new(0.65, 1.05)
		emitter.Speed = NumberRange.new(30, 40)
		emitter.Drag = 3.6
		emitter.Size = numbers({ 0, 1.6, 0.3, 3.4, 1, 4.4 })
		emitter.Transparency = numbers({ 0, 0, 0.55, 0.12, 1, 1 })
		emitter.LightEmission = 0
		coreGiantLayers.Dusty(emitter)
	end)
	layer("Grit", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Speed = NumberRange.new(14, 38)
		emitter.Acceleration = Vector3.new(0, -66, 0)
		emitter.Size = numbers({ 0, 0.8, 0.8, 0.6, 1, 0 })
		emitter.Color = ramp(ROCK.Pale, ROCK.Full, ROCK.Deep)
		emitter.LightEmission = 0
	end)
	-- His crystal: its pixels, their dark, the big slow squares of a burst, splinters that fall and what glints on.
	layer("Violet", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Lifetime = NumberRange.new(0.35, 0.7)
		emitter.Speed = NumberRange.new(18, 48)
		emitter.Drag = 4.5
		emitter.Size = numbers({ 0, 0.8, 0.25, 1.6, 0.7, 1.2, 1, 0 })
		emitter.Color = violetDark
		emitter.LightEmission = 0.45
		emitter.Brightness = 1.4
	end)
	layer("VioletShade", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Lifetime = NumberRange.new(0.45, 0.8)
		emitter.Speed = NumberRange.new(16, 42)
		emitter.Drag = 4.5
		emitter.Size = numbers({ 0, 0.8, 0.25, 1.5, 0.75, 1.1, 1, 0 })
		emitter.Color = ramp(VIOLET.Deep, VIOLET.Cool)
		emitter.LightEmission = 0
	end)
	layer("Chunks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(85, 85)
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Speed = NumberRange.new(14, 40)
		emitter.Drag = 4
		emitter.Size = numbers({ 0, 1.6, 0.2, 4, 0.65, 3.2, 1, 0 })
		emitter.Color = violetDark
		emitter.LightEmission = 0.35
		emitter.Brightness = 1.3
	end)
	layer("Splinters", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(62, 62)
		emitter.Lifetime = NumberRange.new(0.7, 1.2)
		emitter.Speed = NumberRange.new(20, 48)
		emitter.Acceleration = Vector3.new(0, -70, 0)
		emitter.Size = numbers({ 0, 0.8, 0.8, 0.6, 1, 0 })
		emitter.Color = violet
		emitter.LightEmission = 0.3
		emitter.Brightness = 1.3
	end)
	layer("Glints", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Lifetime = NumberRange.new(1, 1.9)
		emitter.Speed = NumberRange.new(6, 20)
		emitter.Drag = 2.2
		emitter.Acceleration = Vector3.new(0, 3, 0)
		emitter.Size = numbers({ 0, 0.55, 0.7, 0.42, 1, 0 })
		emitter.Transparency = flicker
		emitter.Color = violet
		emitter.LightEmission = 0.8
	end)
	-- A bullet on him, by what it struck: its heart, and what it knocks off, small beside every blow of his own.
	for name, color in
		{
			RockHit = ramp(Color3.fromRGB(255, 226, 176), Color3.fromRGB(255, 170, 72)),
			VioletHit = ramp(VIOLET.Pale, VIOLET.Hue),
			FireHit = ramp(Flame.Hot, Flame.Amber),
		}
	do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.07, 0.09)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers({ 0, 3.4, 0.5, 2.4, 1, 0.4 })
			emitter.Color = color
			emitter.LightEmission = 1
			emitter.Brightness = 1.5
			emitter.ZOffset = 1.5
		end)
	end
	for name, color in
		{
			RockChips = ramp(ROCK.Pale, ROCK.Full, ROCK.Deep),
			VioletChips = violet,
			FireChips = lava,
		}
	do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(42, 42)
			emitter.Lifetime = NumberRange.new(0.35, 0.6)
			emitter.Speed = NumberRange.new(13, 30)
			emitter.Acceleration = Vector3.new(0, -58, 0)
			emitter.Size = numbers({ 0, 1, 0.8, 0.8, 1, 0 })
			emitter.Color = color
			emitter.LightEmission = if name == "RockChips" then 0 else 0.4
			emitter.Brightness = if name == "RockChips" then 1 else 1.4
		end)
	end
	layer("HitSparks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(50, 50)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -2.6, 1, -1 })
		emitter.Lifetime = NumberRange.new(0.12, 0.2)
		emitter.Speed = NumberRange.new(26, 50)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 0.85, 1, 0.2 })
		emitter.Color = ramp(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 178, 64))
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
	end)
	-- A light lying flat on what it is on.
	layer("Pool", SPRITES.SOFT, function(emitter)
		emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		emitter.SpreadAngle = Vector2.zero
		emitter.Lifetime = NumberRange.new(0.5, 0.6)
		emitter.Speed = NumberRange.new(0.01)
		emitter.Size = numbers({ 0, 12, 1, 17 })
		emitter.Transparency = numbers({ 0, 0.62, 1, 1 })
		emitter.Color = ramp(Flame.Orange, Flame.Red)
		emitter.LightEmission = 1
	end)
end)

return coreGiantLayers
