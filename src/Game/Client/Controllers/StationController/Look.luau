-- The Game place lit as the station is, on this client alone, and put back after: the lobby's sky and its wide soft bloom,
-- none of the desert's sun, air or grade. The fall's shots have lights of their own over it (Shot): out in space, inside
-- the pod on fire, inside it in the dark. The room writes Ambient itself (Room.Step); LightingStyle cannot be set at run
-- time, so the place's own stays.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Curve = require(script.Parent.Curve)
local Room = require(script.Parent.Room)
-- Through PlayerScripts, the copy that runs.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)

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
	-- Out in space, by day: the planet lit from above, its night side dark, and the pod's window (the lens's side of it)
	-- in the sun.
	Space = table.freeze({
		ClockTime = 14.5,
		Brightness = 1.6,
		Ambient = Color3.fromRGB(128, 134, 156),
		OutdoorAmbient = Color3.fromRGB(128, 134, 156),
		ExposureCompensation = 0.15,
	}),
	-- The fall on fire over the map, over the tutorial's dusk (TutorialController/Dusk): its low sun harder on the pod, up
	-- where no wall keeps it off, and the sky and the shade darker and colder, so its fire is the one bright warm thing.
	Fire = table.freeze({
		Brightness = 4,
		Ambient = Color3.fromRGB(70, 62, 96),
		OutdoorAmbient = Color3.fromRGB(84, 74, 108),
		EnvironmentDiffuseScale = 0.25,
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
	-- The Cannon's satellite over the planet, by day: the world it fires at lit all over.
	Orbit = table.freeze({
		ClockTime = 10.5,
		Brightness = 1.6,
		Ambient = Color3.fromRGB(128, 134, 156),
		OutdoorAmbient = Color3.fromRGB(128, 134, 156),
		ExposureCompensation = 0.15,
	}),
	-- The squad's old photo (Photo), taken in the station's drop bay on a calm day years ago: the station's own light
	-- (Shot brings it first), its air a little warmer, nothing of the alarm or the loss.
	Photo = table.freeze({
		Ambient = Color3.fromRGB(236, 228, 214),
		ExposureCompensation = 0.1,
	}),
	-- The dig (scenes 1 and 2), over the tutorial's dusk (TutorialController/Dusk), whose haze is one flat orange from
	-- wall to wall: the sun is brought round low behind the canyon before Bravo, so the rock stands dark against one
	-- bright edge of the sky, the four pale against the rock, and the meteor's fire is the only one up in the dark.
	DigEvening = table.freeze({
		ClockTime = 6.3,
		GeographicLatitude = -30,
		Brightness = 2.4,
		Ambient = Color3.fromRGB(80, 68, 100),
		OutdoorAmbient = Color3.fromRGB(110, 92, 128),
		ExposureCompensation = 0.45,
	}),
	-- From its blast on: the shade colder under the same fog, so the shard's green, the crystals and the guns are what
	-- lights it. High enough that the four's dark armour is made out in it, and the dusk's orange off the sun and the
	-- sky's bounce: under them his bones were pink (seen in Studio; the offline films do not show it).
	DigAsh = table.freeze({
		Ambient = Color3.fromRGB(94, 94, 116),
		OutdoorAmbient = Color3.fromRGB(116, 114, 144),
		ColorShift_Top = Color3.fromRGB(110, 90, 70),
		EnvironmentDiffuseScale = 0.2,
		ExposureCompensation = 0.45,
	}),
	-- And as he comes at them: the edge behind where he bursts up.
	DigRex = table.freeze({ GeographicLatitude = 40 }),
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

-- What a shot's light does to the place's own effects, by the shot and the effect's name.
local SHOT_EFFECTS: { [string]: { [string]: { [string]: any } } } = table.freeze({
	DigEvening = table.freeze({
		Atmosphere = table.freeze({
			-- The dusk's own fog, a little deeper: painted nearly black, it hid the cliffs and gave no depth (the
			-- user's, 2026-12-22).
			Color = Color3.fromRGB(219, 120, 79),
			Decay = Color3.fromRGB(199, 79, 56),
			Glare = 1,
			Haze = 7,
		}),
	}),
	DigAsh = table.freeze({
		-- The fog as thick and warm as before the hit: thinned or greyed there, it was seen to lift.
		Atmosphere = table.freeze({
			Color = Color3.fromRGB(219, 120, 79),
			Decay = Color3.fromRGB(189, 79, 61),
			Haze = 8,
		}),
		ColorCorrection = table.freeze({ TintColor = Color3.fromRGB(246, 236, 240) }),
	}),
	-- The dusk's haze is a flat red wall up there.
	Fire = table.freeze({
		Atmosphere = table.freeze({
			Color = Color3.fromRGB(84, 52, 96),
			Decay = Color3.fromRGB(150, 60, 60),
			Density = 0.3,
			Glare = 1,
			Haze = 2.4,
		}),
		ColorCorrection = table.freeze({ TintColor = Color3.fromRGB(240, 228, 250) }),
	}),
})

-- The Cannon's slow world (Crawl), over the dig's dusk: the sun nearly out and the haze gone from red to a deep blue, so
-- what is alight (his crystal, the caller's button, the mark on him) is all there is to look at until the beam lands.
local CRAWL: { [string]: { [string]: any } } = table.freeze({
	Lighting = table.freeze({
		Brightness = 1.8,
		Ambient = Color3.fromRGB(100, 104, 160),
		OutdoorAmbient = Color3.fromRGB(112, 116, 174),
		-- The dusk's orange off the sun and the sky's bounce: under them bones and skin are one pink.
		ColorShift_Top = Color3.fromRGB(110, 100, 90),
		EnvironmentDiffuseScale = 0.2,
		ExposureCompensation = 0.3,
	}),
	Atmosphere = table.freeze({
		Color = Color3.fromRGB(96, 92, 156),
		Decay = Color3.fromRGB(66, 56, 112),
		Glare = 0,
		Haze = 7,
	}),
})

-- The lift-off (scene 11), over whatever the dig is lit by (its dusk): the lens' iris shut on the fire as it catches
-- (over IRIS seconds, to EXPOSURE), then out of the haze into a high cold evening by the cut to space.
local LIFT_OFF = table.freeze({
	IRIS = 0.5,
	EXPOSURE = -0.15,
	-- Opened again by this much as it leaves the fire's glare for the cold light.
	OPENED = 0.3,
	STEPS = 30,
	Lighting = table.freeze({
		Ambient = Color3.fromRGB(132, 130, 166),
		OutdoorAmbient = Color3.fromRGB(126, 124, 168),
		ColorShift_Top = Color3.fromRGB(220, 130, 110),
		Brightness = 2.2,
	}),
	Atmosphere = table.freeze({
		Density = 0.3,
		Color = Color3.fromRGB(110, 70, 140),
		Decay = Color3.fromRGB(150, 58, 70),
		Glare = 1.6,
		Haze = 2.6,
	}),
	ColorCorrection = table.freeze({ TintColor = Color3.fromRGB(236, 224, 255) }),
})
local undo: { () -> () } = {}
-- What the slow world's light is laid on and its share last written: each property, as it was and as it is at full.
type TLit = { Instance: any, Key: string, Was: any, Wanted: any }
local crawled: { TLit } = {}
local crawlShare, crawlLift = 0, 0
-- The photo's warm tint at full, and the share last written.
local PHOTO_TINT = Color3.fromRGB(255, 226, 188)
local photoShare = 0
-- The soft dark past what the lens is held close on (Focus), and how far it is sharp to as last written.
local focus: DepthOfFieldEffect? = nil
local focusStuds = 0

-- Each value it moves (what it was, what it goes to), and the step last written; nil when it is off.
type TMoved = { Of: any, Key: string, Was: any, To: any }
local lifting: { TMoved }? = nil
local liftStep = -1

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
	Look.LiftOff(nil)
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

-- A shot's light (SHOTS) over what is lit now; nil puts the place's own back. The photo is in the station: its light
-- comes over the station's (On, when it is not on already).
function Look.Shot(name: string?)
	if not name then
		Look.Off()
		return
	end
	if name == "Photo" then Look.On() end
	set(Lighting, SHOTS[name])
	for effectName, wanted in SHOT_EFFECTS[name] or {} do
		local effect = Lighting:FindFirstChild(effectName)
		if effect then set(effect, wanted) end
	end
end

-- Its painted sky turned by `turn`, so a shot that looks at a bare side of it has its nebulas behind it. Only on a cut:
-- the stars jump.
function Look.TurnSky(turn: CFrame)
	local sky = Lighting:FindFirstChild("DeepSpace") :: Sky?
	if not sky then return end
	-- SkyboxOrientation turns about Y, then X, then Z: the other way about to a part's Orientation.
	local x, y, z = turn:Inverse():ToOrientation()
	sky.SkyboxOrientation = -Vector3.new(math.deg(x), math.deg(y), math.deg(z))
end

-- The lift-off's light `age` seconds from its fire, `long` from the fire to the cut; nil puts back what was lit.
function Look.LiftOff(age: number?, long: number?)
	local moved = lifting
	if not age or not long then
		if moved then
			for _, one in moved do
				one.Of[one.Key] = one.Was
			end
		end
		lifting, liftStep = nil, -1
		return
	end
	if not moved then
		local made: { TMoved } = {}
		local places = {
			[Lighting] = LIFT_OFF.Lighting,
			[Lighting:FindFirstChildOfClass("Atmosphere") or false] = LIFT_OFF.Atmosphere,
			[Lighting:FindFirstChild("ColorCorrection") or false] = LIFT_OFF.ColorCorrection,
		} :: { [any]: any }
		for of, props in places do
			if not of then continue end
			for key, to in props do
				table.insert(made, { Of = of, Key = key, Was = of[key], To = to })
			end
		end
		table.insert(made, {
			Of = Lighting,
			Key = "ExposureCompensation",
			Was = Lighting.ExposureCompensation,
			To = LIFT_OFF.EXPOSURE,
		})
		moved, lifting = made, made
	end
	local step = math.floor(math.clamp(age / long, 0, 1) * LIFT_OFF.STEPS)
	if step == liftStep then return end
	liftStep = step
	local iris, share = Curve.Ease(age / LIFT_OFF.IRIS), Curve.Ease(age / long)
	for _, one in moved :: { TMoved } do
		local u = if one.Key == "ExposureCompensation" then iris else share
		if type(one.Was) ~= "number" then
			one.Of[one.Key] = one.Was:Lerp(one.To, u)
			continue
		end
		local opened = if one.Key == "ExposureCompensation" then LIFT_OFF.OPENED * share else 0
		one.Of[one.Key] = one.Was + (one.To - one.Was) * u + opened
	end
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

-- The photo's grade (Photo) by `share` (0 off, 1 the print): warm, a little faded and soft, as an old print is.
function Look.Photo(share: number)
	share = math.round(math.clamp(share, 0, 1) * 50) / 50
	local grade = Lighting:FindFirstChild("StationPhoto") :: ColorCorrectionEffect?
	if grade and share == photoShare then return end
	if not grade then
		if share <= 0 then return end
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "StationPhoto"
		made.Parent = Lighting
		table.insert(undo, function()
			made:Destroy()
		end)
		grade = made
	end
	photoShare = share
	local effect = grade :: ColorCorrectionEffect
	effect.Enabled = share > 0
	effect.TintColor = Color3.new(1, 1, 1):Lerp(PHOTO_TINT, share)
	effect.Saturation = -0.2 * share
	effect.Contrast = -0.06 * share
	effect.Brightness = 0.03 * share
end

-- The slow world's light (CRAWL) by `share` (0 off, 1 the full crawl), over whatever the place is lit with. Off before
-- the station's light is laid (On), which would keep it as the place's own. `lift` opens the exposure over it by so much.
function Look.Crawl(share: number, lift: number?)
	share = math.round(math.clamp(share, 0, 1) * 24) / 24
	local open = math.round((lift or 0) * 20) / 20
	if share == crawlShare and (share == 0 or open == crawlLift) then return end
	crawlShare, crawlLift = share, open
	if #crawled == 0 then
		for name, props in CRAWL do
			local instance: any = if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
			if not instance then continue end
			for key, wanted in props do
				table.insert(crawled, { Instance = instance, Key = key, Was = instance[key], Wanted = wanted })
			end
		end
	end
	for _, lit in crawled do
		local was, wanted = lit.Was, lit.Wanted
		lit.Instance[lit.Key] = if share == 0
			then was
			elseif typeof(was) == "Color3" then was:Lerp(wanted, share)
			else was + (wanted + (if lit.Key == "ExposureCompensation" then open else 0) - was) * share
	end
	if share == 0 then table.clear(crawled) end
end

-- Sharp to `studs` from the lens and soft past it, for a lens held close on something (the high tier's alone, as the
-- place's own blur is); nil takes it off.
function Look.Focus(studs: number?)
	local blur = focus
	if not studs or GraphicsQualityController.Tier() < GraphicsQualityController.HIGH then
		if blur then blur:Destroy() end
		focus = nil
		return
	end
	studs = math.round(studs * 10) / 10
	if blur and studs == focusStuds then return end
	focusStuds = studs
	local made = blur or Instance.new("DepthOfFieldEffect")
	made.Name = "StationFocus"
	made.FocusDistance, made.InFocusRadius = studs, studs * 0.5
	-- Far off, everything is sharp.
	made.NearIntensity, made.FarIntensity = 0, 0.4 * math.clamp(6 / studs, 0, 1)
	made.Parent = Lighting
	focus = made
end

function Look.Off()
	Look.Focus(nil)
	for i = #undo, 1, -1 do
		undo[i]()
	end
	table.clear(undo)
end

return Look
