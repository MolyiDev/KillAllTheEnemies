-- The bursts of the deep giants' light (deepRay, deepPrism and their owners): the star a crystal throws when a ray turns in it, white-gold at its heart
-- and violet at its ends, and the pixels a ray strikes off whatever it meets. Eight copies taken in turn: a ray comes to several crystals in a few frames.
local Workspace = game:GetService("Workspace")
local creatureFx = require(script.Parent.creatureFx)
local deepRay = require(script.Parent.deepRay)
local dinoFx = require(script.Parent.dinoFx)

local deepLayers = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local COLORS = deepRay.COLORS

-- Assets/effects/core/moltenfx/textures/make_star.py: four stars in a sheet.
deepLayers.STAR = "rbxassetid://108318512345066"

local throw = dinoFx.NewThrower("DeepBurst", 8, function(layer)
	for name, look in
		{
			-- The light come into it; the light standing in it; a glint.
			Star = { 0.14, { 0, 15, 0.4, 11, 1, 4 } },
			Crackle = { 0.08, { 0, 7.5, 1, 6 } },
			Glint = { 0.24, { 0, 3, 0.3, 9, 1, 2 } },
		}
	do
		layer(name, deepLayers.STAR, function(emitter)
			emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
			emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			emitter.FlipbookFramerate = NumberRange.new(0)
			emitter.FlipbookStartRandom = true
			emitter.Lifetime = NumberRange.new(look[1])
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers(look[2])
			emitter.LightEmission = 0
			emitter.Brightness = 1
			-- Out of the stone it stands in.
			emitter.ZOffset = 5
		end)
	end
	layer("Heart", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.09, 0.12)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 6, 0.4, 3.6, 1, 0.6 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale)
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.1
		emitter.ZOffset = 5
	end)
	-- A giant's whole light let go at once.
	layer("Blast", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.14)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 15, 0.35, 10, 1, 1 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale)
		emitter.LightEmission = 0.6
		emitter.Brightness = 1.2
		emitter.ZOffset = 5
	end)
	-- Bigger than he is, for as long as it takes to see: the light itself and what stands out of it.
	layer("Whole", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.2)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 40, 0.3, 66, 1, 60 })
		emitter.Transparency = numbers({ 0, 0.3, 0.6, 0.4, 1, 1 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale)
		emitter.LightEmission = 1
		emitter.Brightness = 1.4
		emitter.ZOffset = 5
	end)
	layer("Flare", deepLayers.STAR, function(emitter)
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		emitter.FlipbookFramerate = NumberRange.new(0)
		emitter.FlipbookStartRandom = true
		emitter.Lifetime = NumberRange.new(0.18)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 34, 0.3, 50, 0.8, 36, 1, 10 })
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.7
		emitter.ZOffset = 7
	end)
	-- All the light round it closing on it.
	layer("Gather", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.22)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 26, 0.6, 9, 1, 1 })
		emitter.Transparency = numbers({ 0, 0.95, 0.5, 0.6, 1, 0.1 })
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
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale, COLORS.Rose, COLORS.Hue)
		emitter.LightEmission = 0.6
		emitter.Brightness = 1.6
	end)
	layer("Halo", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.35, 0.45)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 14, 0.4, 20, 1, 23 })
		emitter.Transparency = numbers({ 0, 0.55, 0.5, 0.76, 1, 1 })
		emitter.Color = ramp(COLORS.Rose, COLORS.Hue)
		emitter.LightEmission = 1
		emitter.ZOffset = -0.5
	end)
	layer("Streaks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(34, 34)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3, 1, -1.4 })
		emitter.Lifetime = NumberRange.new(0.16, 0.3)
		emitter.Speed = NumberRange.new(70, 130)
		emitter.Drag = 3
		emitter.Size = numbers({ 0, 1.3, 0.6, 0.9, 1, 0.1 })
		emitter.Color = deepRay.LIGHT
		emitter.LightEmission = 0.9
		emitter.Brightness = 1.7
	end)
	-- Stone knocked off one that is about to burn.
	layer("Chips", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(45, 45)
		emitter.Lifetime = NumberRange.new(0.5, 0.8)
		emitter.Speed = NumberRange.new(10, 24)
		emitter.Acceleration = Vector3.new(0, -60, 0)
		emitter.Size = numbers({ 0, 1, 0.8, 0.8, 1, 0 })
		emitter.Color = ramp(COLORS.Gold, COLORS.Pale, Color3.fromRGB(196, 132, 60))
		emitter.LightEmission = 0.3
		emitter.Brightness = 1.3
	end)
	layer("Pixels", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Lifetime = NumberRange.new(0.4, 0.8)
		emitter.Speed = NumberRange.new(18, 50)
		emitter.Drag = 2
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = numbers({ 0, 0.8, 0.2, 1.7, 0.75, 1.2, 1, 0 })
		emitter.Color = deepRay.LIGHT
		emitter.LightEmission = 0.4
		emitter.Brightness = 1.5
	end)
end)

-- Soft light: near the eye it would be all that is seen.
local SOFT = table.freeze({ Halo = true, Gather = true, Blast = true, Whole = true, Flare = true })
local NEAR = 24
local far: { { any } } = {}

-- The layers of `list` ({ name, count }) thrown at `at`, `direction` up for them.
function deepLayers.Throw(at: Vector3, direction: Vector3?, list: { { any } })
	if (Workspace.CurrentCamera.CFrame.Position - at).Magnitude >= NEAR then
		throw(at, direction, list)
		return
	end
	table.clear(far)
	for _, entry in list do
		if not SOFT[entry[1]] then table.insert(far, entry) end
	end
	throw(at, direction, far)
end

return deepLayers
