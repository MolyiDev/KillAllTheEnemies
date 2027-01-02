-- The bursts of the deep giants' light (deepRay, deepPrism and their owners), in the layers of the breaker's strikes and of the explosion's glow (VFX.md 51, 131) in his
-- violet: a white heart that is biggest on its first frame, long thin bars gone with it, a shell of studded voxels that jump out and hang, some of
-- them dark and unlit, streaks, pops that go off after it, and what twinkles after that. Eight copies taken in turn: a ray comes to several crystals in a few frames.
local Workspace = game:GetService("Workspace")
local creatureFx = require(script.Parent.creatureFx)
local deepRay = require(script.Parent.deepRay)
local dinoFx = require(script.Parent.dinoFx)

local deepLayers = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local COLORS = deepRay.COLORS

-- A crystal catching the light: the scenes' own star (storyScene's Gleam), sixteen frames of pixels.
deepLayers.GLEAM = "rbxassetid://124051082918647"

-- A streak: laid along its flight, never turned.
local function streak(emitter: ParticleEmitter, from: number, to: number)
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Squash = numbers({ 0, from, 1, to })
end

local throw, warm = dinoFx.NewThrower("DeepBurst", 8, function(layer)
	-- The light come into it; the light standing in it; all of a giant's let go at once.
	for name, look in
		{
			Star = { 0.1, { 0, 8, 1, 12 }, 0.12 },
			Crackle = { 0.07, { 0, 5, 1, 6.5 }, 0.45 },
			Whole = { 0.22, { 0, 30, 0.3, 44, 1, 40 }, 0.35 },
		} :: { [string]: { any } }
	do
		layer(name, SPRITES.SOFT, function(emitter)
			emitter.Lifetime = NumberRange.new(look[1])
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers(look[2])
			emitter.Transparency = numbers({ 0, look[3], 0.5, look[3] + 0.25, 1, 1 })
			emitter.Color = ramp(COLORS.Gold, COLORS.Pale)
			emitter.LightEmission = 1
			emitter.Brightness = 1.7
			-- Out of the stone it stands in.
			emitter.ZOffset = 4
		end)
	end
	layer("Glint", deepLayers.GLEAM, function(emitter)
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		emitter.Lifetime = NumberRange.new(0.32)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 6.5, 1, 6.5 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale)
		emitter.LightEmission = 1
		emitter.Brightness = 1.8
		emitter.ZOffset = 5
	end)
	for name, size in { Heart = { 0, 5, 0.4, 3, 1, 0.5 }, Blast = { 0, 11, 0.35, 7, 1, 1 } } :: { [string]: { number } } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.Lifetime = NumberRange.new(0.09, 0.12)
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers(size)
			emitter.Color = ramp(COLORS.Gold, COLORS.Pale)
			emitter.LightEmission = 1
			emitter.Brightness = 1.5
			emitter.ZOffset = 4
		end)
	end
	for name, isDark in { Bars = false, DarkBars = true } :: { [string]: boolean } do
		layer(name, SPRITES.BLOCK, function(emitter)
			streak(emitter, -3.8, -3)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Lifetime = NumberRange.new(0.05, 0.09)
			emitter.Speed = NumberRange.new(90, 180)
			emitter.Drag = 12
			emitter.Size = numbers({ 0, 1.2, 1, 0.5 })
			emitter.Color = if isDark then ramp(COLORS.Deep, COLORS.Night) else ramp(COLORS.Gold, COLORS.Pale)
			emitter.LightEmission = if isDark then 0 else 1
			emitter.Brightness = if isDark then 1 else 2
			emitter.ZOffset = if isDark then 0.3 else 0.8
		end)
	end
	-- All the light round it closing on it.
	layer("Gather", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.2)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 20, 0.6, 7, 1, 1 })
		emitter.Transparency = numbers({ 0, 0.95, 0.5, 0.65, 1, 0.2 })
		emitter.Color = ramp(COLORS.Hue, COLORS.Rose, COLORS.Pale)
		emitter.LightEmission = 1
		emitter.ZOffset = 2
	end)
	-- Broken light coming down slowly, over everybody.
	layer("Rain", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(75, 75)
		emitter.Lifetime = NumberRange.new(1.6, 3)
		emitter.Speed = NumberRange.new(30, 85)
		emitter.Drag = 2.6
		emitter.Acceleration = Vector3.new(0, -15, 0)
		emitter.Size = numbers({ 0, 0.5, 0.1, 1.2, 0.8, 0.9, 1, 0 })
		emitter.Color = ramp(COLORS.Pale, COLORS.Rose, COLORS.Hue, COLORS.Deep)
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.5
	end)
	layer("Halo", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.38, 0.46)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 11, 1, 17 })
		emitter.Transparency = numbers({ 0, 0.5, 0.5, 0.72, 1, 1 })
		emitter.Color = ramp(COLORS.Rose, COLORS.Hue, COLORS.Deep)
		emitter.LightEmission = 1
		emitter.ZOffset = -0.5
	end)
	layer("Streaks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(60, 60)
		streak(emitter, -2.6, -1.3)
		emitter.Lifetime = NumberRange.new(0.26, 0.46)
		emitter.Speed = NumberRange.new(65, 130)
		emitter.Drag = 1.8
		emitter.Acceleration = Vector3.new(0, -34, 0)
		emitter.Size = numbers({ 0, 1.15, 0.6, 0.85, 1, 0.2 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale, COLORS.Hue, COLORS.Deep)
		emitter.LightEmission = 0.9
		emitter.Brightness = 1.8
	end)
	-- Stone knocked off one that is about to burn.
	layer("Chips", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(45, 45)
		emitter.Lifetime = NumberRange.new(0.5, 0.8)
		emitter.Speed = NumberRange.new(10, 24)
		emitter.Acceleration = Vector3.new(0, -60, 0)
		emitter.Size = numbers({ 0, 1, 0.8, 0.8, 1, 0 })
		emitter.Color = ramp(COLORS.Rose, COLORS.Paint, COLORS.Deep)
		emitter.LightEmission = 0.1
		emitter.Brightness = 1.2
	end)
	-- Its body: they jump out and hang on its edge, solid to the end, a part of them dark and unlit.
	for name, isShade in { Pixels = false, PixelsShade = true } :: { [string]: boolean } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(80, 80)
			emitter.Lifetime = NumberRange.new(0.4, if isShade then 0.9 else 0.75)
			emitter.Speed = NumberRange.new(22, 66)
			emitter.Drag = 5
			emitter.Acceleration = Vector3.new(0, -26, 0)
			emitter.Size = numbers({ 0, 1.3, 0.7, 1.1, 1, 0 })
			emitter.Color = if isShade then ramp(COLORS.Hue, COLORS.Deep, COLORS.Night) else deepRay.LIGHT
			emitter.LightEmission = if isShade then 0 else 0.4
			emitter.Brightness = if isShade then 1 else 1.5
		end)
	end
	-- What of all that is thrown by the lens: a cube of the others' size would be all there is to see.
	layer("Near", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Lifetime = NumberRange.new(0.4, 0.7)
		emitter.Speed = NumberRange.new(16, 44)
		emitter.Drag = 4
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = numbers({ 0, 0.5, 0.7, 0.42, 1, 0 })
		emitter.Color = deepRay.LIGHT
		emitter.LightEmission = 0.4
		emitter.Brightness = 1.4
	end)
	-- What rolls on after its heart is gone, and what twinkles after that.
	layer("Pops", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.55, 0.85)
		emitter.Speed = NumberRange.new(48, 80)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 0, 0.38, 0, 0.45, 2.4, 0.8, 1.5, 1, 0 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Gold, COLORS.Pale, COLORS.Hue, COLORS.Deep)
		emitter.LightEmission = 0.5
	end)
	layer("Glints", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.8, 1.6)
		emitter.Speed = NumberRange.new(14, 36)
		emitter.Drag = 2.4
		emitter.Acceleration = Vector3.new(0, -3, 0)
		emitter.Size = numbers({ 0, 0.8, 0.8, 0.7, 1, 0 })
		emitter.Transparency = numbers({ 0, 0, 0.25, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 0.75 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale, COLORS.Hue)
		emitter.LightEmission = 1
		emitter.Brightness = 2
	end)
end, 2)

-- Near the eye soft light would be all that is seen, and so would a cube.
local SOFT = table.freeze({ Star = true, Halo = true, Gather = true, Blast = true, Whole = true, Pops = true })
local CUBES = table.freeze({ Pixels = true, PixelsShade = true, Chips = true })
local NEAR = 30
local far: { { any } } = {}

-- The layers of `list` ({ name, count }) thrown at `at`, `direction` up for them.
function deepLayers.Throw(at: Vector3, direction: Vector3?, list: { { any } })
	if (Workspace.CurrentCamera.CFrame.Position - at).Magnitude >= NEAR then
		throw(at, direction, list)
		return
	end
	table.clear(far)
	for _, entry in list do
		if CUBES[entry[1]] then
			table.insert(far, { "Near", math.ceil(entry[2] * 0.6) } :: { any })
		elseif not SOFT[entry[1]] then
			table.insert(far, entry)
		end
	end
	throw(at, direction, far)
end

-- A strike of the light at `at`, thrown `direction`, `size` times its counts: the breaker's burst, whole.
function deepLayers.Strike(at: Vector3, direction: Vector3?, size: number)
	deepLayers.Throw(at, direction, {
		{ "Star", 1 },
		{ "Halo", 1 },
		{ "Bars", math.round(8 * size) },
		{ "DarkBars", math.round(4 * size) },
		{ "Pixels", math.round(16 * size) },
		{ "PixelsShade", math.round(10 * size) },
		{ "Streaks", math.round(12 * size) },
		{ "Pops", math.round(5 * size) },
		{ "Glints", math.round(9 * size) },
	})
end

-- One of its bursts' copies built a call, ahead of the fight: true once all are there.
deepLayers.Warm = warm :: () -> boolean

return deepLayers
