-- The dig at dusk on this client while the tutorial plays (PlanTutorial.md section 2: red rock at dusk, the mockup's
-- tuned orange light, Assets/cinematics/intro/src/Dig.luau's LOOK: change both): the sun low down the canyon, haze the
-- colour of the rock. Laid over the place's own light and taken off again by the undo it hands back. Only what a
-- graphics tier leaves alone is written (GraphicsQualityController switches Bloom, SunRays and shadows): the effects'
-- strengths, never their Enabled.
local Lighting = game:GetService("Lighting")

local Dusk = {}

local LIGHTING = table.freeze({
	ClockTime = 17.9,
	GeographicLatitude = 0,
	Brightness = 2.6,
	Ambient = Color3.fromRGB(118, 100, 122),
	OutdoorAmbient = Color3.fromRGB(150, 122, 134),
	ColorShift_Top = Color3.fromRGB(255, 150, 80),
	EnvironmentDiffuseScale = 0.6,
	EnvironmentSpecularScale = 0.4,
	ExposureCompensation = 0.5,
})
-- The place's own effects by name (others come and go under Lighting: the down's grade, the station's impact).
local EFFECTS: { [string]: { [string]: any } } = table.freeze({
	Atmosphere = table.freeze({
		Density = 0.44,
		Offset = 1,
		Color = Color3.fromRGB(255, 140, 84),
		Decay = Color3.fromRGB(255, 90, 50),
		Glare = 2.2,
		Haze = 7,
	}),
	Bloom = table.freeze({ Intensity = 0.45, Size = 22, Threshold = 1.6 }),
	-- The place grades its arena hard (Saturation 0.85): the dusk's oranges would burn under it.
	ColorCorrection = table.freeze({
		Brightness = 0,
		Contrast = 0.16,
		Saturation = -0.08,
		TintColor = Color3.fromRGB(255, 214, 206),
	}),
	SunRays = table.freeze({ Intensity = 0.14, Spread = 0.9 }),
})

-- The same light as the crystals' anger has it (Deepen, the stand's waves counted up to the boss's): the air gone
-- to their violet, the floor less so (what is lit violet on it has to show) and nothing darker, so the crowd reads as it
-- did.
local ANGER: { [string]: { [string]: any } } = table.freeze({
	Lighting = table.freeze({
		Ambient = Color3.fromRGB(117, 96, 132),
		OutdoorAmbient = Color3.fromRGB(148, 116, 146),
		ColorShift_Top = Color3.fromRGB(240, 134, 108),
	}),
	Atmosphere = table.freeze({
		Color = Color3.fromRGB(206, 96, 158),
		Decay = Color3.fromRGB(168, 56, 126),
	}),
	ColorCorrection = table.freeze({ TintColor = Color3.fromRGB(250, 211, 220) }),
})
local deepened = 0

local function set(instance: any, props: { [string]: any }, undo: { () -> () })
	for key, value in props do
		local was = instance[key]
		table.insert(undo, function()
			instance[key] = was
		end)
		instance[key] = value
	end
end

-- Lays the dusk over the place's light; hands back what takes it off.
function Dusk.On(): { () -> () }
	local undo = {}
	set(Lighting, LIGHTING, undo)
	for name, wanted in EFFECTS do
		local effect = Lighting:FindFirstChild(name)
		if effect then set(effect, wanted, undo) end
	end

	return undo
end

-- `share` of the way from the dusk to the anger's light (0: the dusk's own again), over the dusk laid and with no scene's
-- light over it: that puts back what it found under it.
function Dusk.Deepen(share: number)
	if share == deepened then return end
	deepened = share
	for name, wanted in ANGER do
		local instance: any = if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
		if not instance then continue end
		local calm: { [string]: any } = if name == "Lighting" then LIGHTING :: any else EFFECTS[name]
		for key, color in wanted do
			instance[key] = calm[key]:Lerp(color, share)
		end
	end
end

-- Puts the place's own light back.
function Dusk.Off(undo: { () -> () })
	deepened = 0
	for i = #undo, 1, -1 do
		undo[i]()
	end
	table.clear(undo)
end

return Dusk
