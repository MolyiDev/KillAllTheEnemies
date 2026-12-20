-- The Game place lit as the station is, on this client alone, and put back after: the lobby's sky and its wide soft bloom,
-- none of the desert's sun, air or grade. The fall's shots have lights of their own over it (Shot): out in space, inside
-- the pod on fire, inside it in the dark. The room writes Ambient itself (Room.Step); LightingStyle cannot be set at run
-- time, so the place's own stays.
local Lighting = game:GetService("Lighting")
local Room = require(script.Parent.Room)

local Look = {}

-- Noon: at night the engine darkens the sky's own picture. With no Brightness there is no sun either way.
local PLACE = table.freeze({
	ClockTime = 12,
	Brightness = 0,
	Ambient = Room.AIR.Calm,
	OutdoorAmbient = Room.AIR.Calm,
	ColorShift_Top = Color3.new(),
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0.25,
	ExposureCompensation = 0,
})
-- By class. A tier that switches Bloom off (GraphicsQualityController) keeps it off.
local EFFECTS: { [string]: { [string]: any } } = {
	BloomEffect = { Intensity = 1, Size = 24, Threshold = 2 },
	ColorCorrectionEffect = { Enabled = false },
	ColorGradingEffect = { Enabled = false },
	SunRaysEffect = { Enabled = false },
	DepthOfFieldEffect = { Enabled = false },
	Atmosphere = { Density = 0, Haze = 0, Glare = 0 },
}
-- The lobby's painted sky (lobby.project.json's DeepSpace, written there by Assets/models/Lobby/Sky/upload.py: change both).
local SKY = table.freeze({
	Bk = 95907513001403,
	Dn = 126248690405138,
	Ft = 105367321398100,
	Lf = 89037752926628,
	Rt = 92480219852266,
	Up = 91828237360269,
})

-- The fall's and the landing's lights, each over whatever was lit before it.
local SHOTS: { [string]: { [string]: any } } = table.freeze({
	-- Out in space, by day: the planet lit from above, its night side dark.
	Space = table.freeze({
		ClockTime = 10.5,
		Brightness = 1.6,
		Ambient = Color3.fromRGB(128, 134, 156),
		OutdoorAmbient = Color3.fromRGB(128, 134, 156),
		ExposureCompensation = 0.15,
	}),
	-- Inside the pod on fire: no sun, a warm dim cabin, the fire's own light through its slits.
	Inside = table.freeze({
		Brightness = 0,
		Ambient = Color3.fromRGB(70, 56, 60),
		OutdoorAmbient = Color3.fromRGB(70, 56, 60),
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0,
		ExposureCompensation = 0.3,
	}),
	-- The escape's pod over the planet, seen from outside and through its window: space's day, its shadows lifted so
	-- the cabin and its rider read (a dark coat in a dark cabin is black).
	Window = table.freeze({
		ClockTime = 10.5,
		Brightness = 1.6,
		Ambient = Color3.fromRGB(132, 136, 160),
		OutdoorAmbient = Color3.fromRGB(132, 136, 160),
		ExposureCompensation = 0.25,
	}),
	-- Inside it down on the map, shut in the dark.
	-- The place's sky lights a room through the Environment scales whatever the ambient: off too.
	Dark = table.freeze({
		Brightness = 0,
		Ambient = Color3.fromRGB(34, 30, 40),
		OutdoorAmbient = Color3.fromRGB(34, 30, 40),
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0,
		ExposureCompensation = -0.4,
	}),
})

local undo: { () -> () } = {}

local function set(instance: any, props: { [string]: any })
	for key, value in props do
		local was = instance[key]
		table.insert(undo, function()
			instance[key] = was
		end)
		instance[key] = value
	end
end

function Look.On()
	if #undo > 0 then return end
	set(Lighting, PLACE)
	for _, child in Lighting:GetChildren() do
		local wanted = EFFECTS[child.ClassName]
		if wanted then set(child, wanted) end
		if child:IsA("Sky") then
			child.Parent = nil
			table.insert(undo, function()
				child.Parent = Lighting
			end)
		end
	end
	local sky = Instance.new("Sky")
	sky.Name = "DeepSpace"
	for face, id in SKY do
		(sky :: any)[`Skybox{face}`] = `rbxassetid://{id}`
	end
	sky.CelestialBodiesShown = false
	sky.StarCount = 0
	sky.Parent = Lighting
	table.insert(undo, function()
		sky:Destroy()
	end)
end

-- A shot's light (SHOTS) over what is lit now; nil puts the place's own back.
function Look.Shot(name: string?)
	if not name then
		Look.Off()
		return
	end
	set(Lighting, SHOTS[name])
end

-- The impact frame's grade (a blow's first frames): grey, hard and bright.
function Look.Impact(isOn: boolean)
	local grade = Lighting:FindFirstChild("StationImpact") :: ColorCorrectionEffect?
	if not grade then
		if not isOn then return end
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "StationImpact"
		made.Saturation, made.Contrast, made.Brightness = -1, 0.5, 0.22
		made.Parent = Lighting
		table.insert(undo, function()
			made:Destroy()
		end)
		grade = made
	end
	(grade :: ColorCorrectionEffect).Enabled = isOn
end

function Look.Off()
	for i = #undo, 1, -1 do
		undo[i]()
	end
	table.clear(undo)
end

return Look
