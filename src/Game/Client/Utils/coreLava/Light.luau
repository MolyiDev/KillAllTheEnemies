-- A map's light as it is after wave 20, laid over its own and taken off it (as missionDusk is). Only what a graphics tier
-- leaves alone is written: the effects' strengths, never their Enabled. It goes down with each blow of the eruption and
-- over to its new self as the lava runs.
local Lighting = game:GetService("Lighting")

local Light = {}

type TProps = { [string]: any }
type TLook = { [string]: TProps }

local rgb = Color3.fromRGB
local STEPS = 90
local SWING_DIM = 0.55
-- How far down toward the quiet's look it goes before it breaks out.
local QUIET_BY = 0.9

-- After: the cave stays dark and blue overhead with a warm breath from below; the dig goes to a deep red evening.
Light.LOOKS = {
	SpiderCave = {
		Lighting = {
			Ambient = rgb(48, 46, 94),
			OutdoorAmbient = rgb(48, 46, 94),
			ColorShift_Top = rgb(70, 96, 150),
			ColorShift_Bottom = rgb(120, 44, 14),
		},
		Atmosphere = { Density = 0.27, Color = rgb(24, 14, 30), Decay = rgb(16, 8, 16) },
		Bloom = { Intensity = 0.42, Size = 20, Threshold = 1.5 },
	},
	FossilDig = {
		Lighting = {
			ClockTime = 6.35,
			GeographicLatitude = -30,
			Brightness = 1.5,
			Ambient = rgb(92, 62, 84),
			OutdoorAmbient = rgb(112, 72, 92),
			ColorShift_Top = rgb(255, 118, 66),
			EnvironmentDiffuseScale = 0.45,
			EnvironmentSpecularScale = 0.3,
			ExposureCompensation = 0.02,
		},
		Atmosphere = {
			Density = 0.42,
			Offset = 1,
			Color = rgb(120, 34, 30),
			Decay = rgb(70, 14, 22),
			Glare = 0.5,
			Haze = 3.4,
		},
		Bloom = { Intensity = 0.42, Size = 22, Threshold = 1.6 },
		ColorCorrection = { Brightness = -0.01, Contrast = 0.17, Saturation = 0.12, TintColor = rgb(255, 222, 214) },
		SunRays = { Intensity = 0.1, Spread = 0.9 },
	},
} :: { [string]: TLook }

-- The way there, `At` of it gone: a day goes to its red evening through a sunset's orange, quickly, while the burst is what
-- is looked at (blue and red mixed are violet).
Light.WAYS = {
	FossilDig = {
		At = 0.16,
		Look = {
			Lighting = {
				Ambient = rgb(120, 82, 74),
				OutdoorAmbient = rgb(146, 98, 78),
				ColorShift_Top = rgb(255, 214, 184),
			},
			Atmosphere = {
				Density = 0.42,
				Color = rgb(255, 92, 44),
				Decay = rgb(214, 70, 34),
				Haze = 3.4,
			},
			-- The sun crosses the view on its way down: with its rays on, it washed the red air to a pale violet.
			SunRays = { Intensity = 0 },
		},
	},
} :: { [string]: { At: number, Look: TLook } }

-- The quiet: everything a little darker, as a share of the map's own.
Light.QUIET = {
	SpiderCave = 0.68,
	FossilDig = 0.72,
} :: { [string]: number }

-- The later stages, each laid over the one before it: what it does not name stays as that left it.
Light.LATER = {
	SpiderCave = {
		-- Broken: darker, and violet from where the roof is open. The thicker its air, the bluer (the sky's own colour is in it): it is thinned as the light turns.
		{
			Lighting = {
				Brightness = 0.6,
				Ambient = rgb(66, 26, 74),
				OutdoorAmbient = rgb(66, 26, 74),
				ColorShift_Top = rgb(178, 62, 196),
				ColorShift_Bottom = rgb(168, 58, 16),
			},
			Atmosphere = { Density = 0.17, Color = rgb(64, 16, 62), Decay = rgb(44, 10, 40) },
			ColorCorrection = { TintColor = rgb(255, 222, 246) },
		},
		-- Coming apart: the dark takes the walls, and what light there is comes off the curtains of lava.
		{
			Lighting = {
				Brightness = 0.45,
				Ambient = rgb(86, 26, 20),
				OutdoorAmbient = rgb(86, 26, 20),
				ColorShift_Top = rgb(226, 70, 28),
				ColorShift_Bottom = rgb(214, 74, 16),
			},
			Atmosphere = { Density = 0.17, Color = rgb(70, 14, 8), Decay = rgb(26, 6, 6) },
			ColorCorrection = { TintColor = rgb(255, 218, 200) },
		},
		-- The core shows: white gold out of the floor, violet over it.
		{
			Lighting = {
				Brightness = 0.5,
				Ambient = rgb(168, 92, 128),
				OutdoorAmbient = rgb(168, 92, 128),
				ColorShift_Top = rgb(150, 84, 214),
				ColorShift_Bottom = rgb(255, 196, 96),
			},
			Atmosphere = { Density = 0.17, Color = rgb(88, 48, 52), Decay = rgb(120, 70, 30) },
			Bloom = { Intensity = 0.5, Size = 22, Threshold = 1.5 },
			ColorCorrection = { TintColor = rgb(255, 230, 216) },
		},
		-- Dead: grey, cold and clear.
		{
			Lighting = {
				Ambient = rgb(56, 64, 84),
				OutdoorAmbient = rgb(56, 64, 84),
				ColorShift_Top = rgb(74, 88, 116),
				ColorShift_Bottom = rgb(60, 26, 14),
			},
			Atmosphere = { Density = 0.14, Color = rgb(18, 22, 34), Decay = rgb(10, 10, 16) },
			Bloom = { Intensity = 0.38, Size = 18, Threshold = 1.6 },
			ColorCorrection = { TintColor = rgb(226, 236, 255), Saturation = -0.15 },
		},
	},
	FossilDig = {
		-- Broken: the sun is behind the ash, everything greyer but the lava.
		{
			Lighting = {
				Brightness = 1.3,
				Ambient = rgb(112, 92, 92),
				OutdoorAmbient = rgb(132, 104, 100),
				ColorShift_Top = rgb(255, 150, 92),
			},
			Atmosphere = { Density = 0.38, Color = rgb(98, 50, 42), Decay = rgb(164, 50, 20), Haze = 3.4 },
			ColorCorrection = { Contrast = 0.15, Saturation = -0.02, TintColor = rgb(255, 232, 220) },
			SunRays = { Intensity = 0.04 },
		},
		-- Coming apart: nearly black, a red rim.
		{
			Lighting = {
				ClockTime = 5.4,
				Brightness = 1.4,
				Ambient = rgb(146, 100, 104),
				OutdoorAmbient = rgb(160, 106, 100),
				ColorShift_Top = rgb(255, 84, 40),
			},
			Atmosphere = { Density = 0.33, Color = rgb(74, 18, 16), Decay = rgb(190, 34, 14), Haze = 3.6 },
			ColorCorrection = { Contrast = 0.17, Saturation = 0.1, TintColor = rgb(255, 214, 204) },
			-- No moon over it: it stood on the horizon half cut.
			Sky = { MoonAngularSize = 0 },
		},
		-- The core shows.
		{
			Lighting = {
				Brightness = 1.7,
				Ambient = rgb(156, 112, 120),
				OutdoorAmbient = rgb(166, 118, 130),
				ColorShift_Top = rgb(150, 90, 220),
				ColorShift_Bottom = rgb(255, 200, 104),
			},
			Atmosphere = { Density = 0.34, Color = rgb(96, 46, 122), Decay = rgb(226, 132, 60), Haze = 3.6 },
			Bloom = { Intensity = 0.55, Size = 26, Threshold = 1.45 },
		},
		-- Dead: a clear night with its first stars.
		{
			Lighting = {
				ClockTime = 4.6,
				Brightness = 1.25,
				Ambient = rgb(78, 86, 114),
				OutdoorAmbient = rgb(90, 100, 132),
				ColorShift_Top = rgb(96, 112, 160),
				ColorShift_Bottom = rgb(40, 20, 14),
			},
			Atmosphere = { Density = 0.26, Color = rgb(24, 30, 52), Decay = rgb(16, 16, 30), Glare = 0, Haze = 1.2 },
			Bloom = { Intensity = 0.38, Size = 18, Threshold = 1.7 },
			ColorCorrection = { Contrast = 0.1, Saturation = -0.12, TintColor = rgb(232, 236, 255) },
			SunRays = { Intensity = 0 },
		},
	},
} :: { [string]: { TLook } }

-- The beats of the stage whose light it is.
local Tune: any = nil
-- The map's own, to put back, and what this stage's light comes from: that, or the stage's before it.
local kept: TLook? = nil
local own: TLook? = nil
local look: TLook? = nil
local way: { At: number, Look: TLook }? = nil
local quiet = 1
-- Told to go over by itself (Go), from when and in how long; the beats of the stage say it otherwise.
local goes: { From: number, Seconds: number }? = nil
local ownSky: Sky? = nil
-- What Dim has taken down, as it was.
local bright: TLook? = nil
local written = -1
-- The burst's flash over the whole map, in ExposureCompensation, gone over FLASH_SECONDS.
local FLASH, FLASH_SECONDS = 0.55, 0.55
local flashed = 0

local function targetOf(name: string): any
	return if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
end

local function mix(a: any, b: any, u: number): any
	return if type(a) == "number" then a + (b - a) * u else a:Lerp(b, u)
end

-- `dark` of the way down to the quiet, `over` of the way over to its new self.
local function write(dark: number, over: number)
	local from, to = own, look
	if not from or not to then return end
	local dim = 1 - (1 - quiet) * dark * (1 - over)
	for name, props in from do
		local target = targetOf(name)
		if not target then continue end
		for key, value in props do
			local through = if way and way.Look[name] then way.Look[name][key] else nil
			-- The glare last.
			local share = if key == "Glare" or name == "SunRays" then over ^ 4 else over
			local now = mix(value, to[name][key], share)
			if through ~= nil and way then
				local at = way.At
				-- The colour of the shade last: under the orange haze it was mauve before the sky was red.
				local on = math.max(over - at, 0) / (1 - at)
				if name == "Lighting" then
					on *= on
				end
				if name == "SunRays" then on = on ^ 6 end
				now = if over < at then mix(value, through, over / at) else mix(through, to[name][key], on)
			end
			-- The sun dimmed while it swings over to where it sets.
			if key == "Brightness" and name == "Lighting" and Tune.Stage == 1 then
				now *= 1 - SWING_DIM * math.sin(math.pi * over)
			end
			if name == "Sky" then now = to[name][key] end
			if key == "Ambient" or key == "OutdoorAmbient" then
				now = Color3.new(now.R * dim, now.G * dim, now.B * dim)
			end
			target[key] = if key == "ExposureCompensation" then now + flashed else now
		end
	end
end

local function sharesAt(clock: number): (number, number)
	local dark = QUIET_BY * math.clamp((clock - if Tune.Stage > 1 then Tune.LATER else 0) / 2.4, 0, 1)
	if goes then
		local u = math.clamp((clock - goes.From) / goes.Seconds, 0, 1)
		return 0, u * u * (3 - 2 * u)
	end
	local beats = Tune.Beats
	local u = math.clamp((clock - beats.LightFrom) / beats.LightSeconds, 0, 1)
	return dark, u * u * (3 - 2 * u)
end

-- `over` laid on `under`, a new table.
local function lay(under: TLook, over: TLook): TLook
	local laid: TLook = {}
	for name, props in under do
		laid[name] = table.clone(props)
	end
	for name, props in over do
		laid[name] = laid[name] or {}
		for key, value in props do
			laid[name][key] = value
		end
	end
	return laid
end

-- `tune`: the beats of the stage that comes.
function Light.Start(mapName: string, clock: number, stage: number, tune: any)
	Tune = tune
	local first = Light.LOOKS[mapName]
	if not first then return end
	local later = Light.LATER[mapName] or {}
	local to = first
	for index = 1, stage - 1 do
		to = lay(to, later[index] or {})
	end
	local isGoingOn = kept ~= nil
	goes = nil
	-- The place has none of its own (the engine draws its default one): one like it, to be written.
	if to.Sky and not targetOf("Sky") then
		local made = Instance.new("Sky")
		made.Parent = Lighting
		ownSky = made
	end
	way = if stage == 1 then Light.WAYS[mapName] else nil
	quiet = Light.QUIET[mapName] or 1
	local read: TLook = {}
	for name, props in to do
		local target = targetOf(name)
		if not target then continue end
		read[name] = {}
		for key in props do
			read[name][key] = target[key]
		end
	end
	-- From one stage to the next what it puts back stays the map's own.
	kept, look = if kept then lay(read, kept) else read, to
	local from = read
	if stage > 1 and not isGoingOn then
		from = lay(from, first)
		for index = 1, stage - 2 do
			from = lay(from, later[index] or {})
		end
	end
	own = from
	written = -1
	Light.Step(clock)
end

-- What is left of a map's light once the lava and the crystal are out, before the night comes: only what is lit from them goes.
local OUT = {
	Lighting = {
		Brightness = true,
		Ambient = true,
		OutdoorAmbient = true,
		ColorShift_Top = true,
		ColorShift_Bottom = true,
	},
	Bloom = { Intensity = true },
	Atmosphere = { Glare = true },
} :: { [string]: { [string]: boolean } }
local OUT_DIM = 0.7

-- What is lit by the map's own light, by name: a share of what it is, and what that was.
local DIMMED = {
	Lighting = {
		"Brightness",
		"Ambient",
		"OutdoorAmbient",
		"ColorShift_Top",
		"ColorShift_Bottom",
		"EnvironmentDiffuseScale",
		"EnvironmentSpecularScale",
	},
	Atmosphere = { "Color", "Decay", "Glare" },
} :: { [string]: { string } }

-- With the sky (Light.Dim's `isSky`): the haze, black by then, thickens over it. Black haze is all that puts a day's sky out.
local THICK = 10
-- A scene has the place's light (Hold).
local isHeld = false
local clear: number? = nil

-- While `isOn` a scene has the place's light: nothing of the map's writes it, and it is written anew after.
function Light.Hold(isOn: boolean)
	if isOn == isHeld then return end
	if isOn then
		Light.Dim(1)
		Light.Blink(0)
	end
	isHeld = isOn
	written = -1
end

-- All of it at `share` of itself; 1 puts it back.
function Light.Dim(share: number, isSky: boolean?)
	if isHeld then return end
	local was = bright
	if not was then
		if share >= 1 then return end
		local now: TLook = {}
		for name, keys in DIMMED do
			local target = targetOf(name)
			if not target then continue end
			now[name] = {}
			for _, key in keys do
				now[name][key] = target[key]
			end
		end
		was, bright = now, now
		local air = if isSky then targetOf("Atmosphere") else nil
		clear = if air then (air :: any).Haze else nil
	end
	local haze, air = clear, targetOf("Atmosphere")
	if haze and air then (air :: any).Haze = haze + (THICK - haze) * (1 - math.min(share, 1)) end
	for name, props in was :: TLook do
		local target = targetOf(name)
		if not target then continue end
		for key, value in props do
			target[key] = if share >= 1
				then value
				elseif type(value) == "number" then value * share
				else Color3.new():Lerp(value, share)
		end
	end
	if share >= 1 then
		bright, clear = nil, nil
	end
end

-- Over to the last stage's light in `seconds` from here: `isOut`, only what the lava and the crystal lit, and darker than it ends.
function Light.Go(mapName: string, clock: number, seconds: number, isOut: boolean)
	Light.Dim(1)
	local first = Light.LOOKS[mapName]
	if not first or not kept then return end
	local to = first
	for _, over in Light.LATER[mapName] or {} do
		to = lay(to, over)
	end
	local now: TLook, ends: TLook = {}, {}
	for name, props in to do
		local target = targetOf(name)
		if not target then continue end
		now[name], ends[name] = {}, {}
		for key, value in props do
			if isOut and not (OUT[name] and OUT[name][key]) then continue end
			now[name][key] = target[key]
			ends[name][key] = if not isOut or key == "Glare"
				then value
				elseif type(value) == "number" then value * OUT_DIM
				else (value :: Color3):Lerp(Color3.new(), 1 - OUT_DIM)
		end
	end
	-- What it writes that no stage before did is still put back.
	kept = lay(now, kept)
	own, look, way, quiet = now, ends, nil, 1
	goes = { From = clock, Seconds = math.max(seconds, 0.1) }
	written = -1
end

-- Laid over what the look has written, on steps of its own.
local function stepFlash(clock: number)
	if Tune.Stage > 1 then return end
	local age = clock - Tune.BURST
	if age < 0 or (age > FLASH_SECONDS and flashed == 0) then return end
	local flash = math.round(FLASH * math.clamp(1 - age / FLASH_SECONDS, 0, 1) ^ 2 * 40) / 40
	if flash == flashed then return end
	Lighting.ExposureCompensation += flash - flashed
	flashed = flash
end

-- The whole map that much brighter for an instant (0 puts it back): the lightning's.
function Light.Blink(by: number)
	if isHeld or by == flashed then return end
	Lighting.ExposureCompensation += by - flashed
	flashed = by
end

function Light.Step(clock: number)
	if bright or isHeld then return end
	stepFlash(clock)
	if not own or written >= 2 * STEPS then return end
	local dark, over = sharesAt(clock)
	-- One number that only goes up, so each step of either is written once.
	local step = if over > 0 then STEPS + math.floor(over * STEPS) else math.floor(dark * STEPS)
	if step == written then return end
	written = step
	write(dark, over)
end

function Light.Clear()
	Light.Dim(1)
	Lighting.ExposureCompensation -= flashed
	flashed = 0
	for name, props in kept or {} do
		local target = targetOf(name)
		if not target then continue end
		for key, value in props do
			target[key] = value
		end
	end
	own, look, kept, goes = nil, nil, nil, nil
	if ownSky then ownSky:Destroy() end
	ownSky = nil
end

return Light
