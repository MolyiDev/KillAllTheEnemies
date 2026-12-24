-- The light of a mission whose sun goes down as its boss draws near (TMission.Sunset: the T-Rex's two), on this client: the
-- map's own sunny day as the squad lands, lower with every kill on the way to him, through a red evening, to the very light
-- his scenes are played in (the last second of storyScene/Scenes/CrystalEntrance over TutorialController/Dusk: change
-- all three), so none of them starts or ends on a jump of the sky. StoryScenesController says how far along it is. Laid
-- over the place's own light and taken off it. Only what a graphics tier leaves alone is written (GraphicsQualityController
-- switches Bloom, SunRays and shadows): the effects' strengths, never their Enabled.
local Lighting = game:GetService("Lighting")

local missionDusk = {}

type TProps = { [string]: any }
type TLook = { [string]: TProps }

local rgb = Color3.fromRGB

-- The least of the way worth a write: each moves the sun, and every shadow is drawn again.
local LEAST = 1 / 400

-- The two looks on the way down, from the place's own day. The sun goes back over the sky to the side the scenes have it
-- on: too slowly for anybody to see. First a red evening, this far along (TMission.Sunset has Rescue Bravo's stay here).
local EVENING_AT = 0.6
local EVENING: TLook = table.freeze({
	Lighting = table.freeze({
		ClockTime = 7.5,
		GeographicLatitude = -20,
		Brightness = 2.4,
		Ambient = rgb(116, 94, 108),
		OutdoorAmbient = rgb(146, 118, 128),
		ColorShift_Top = rgb(255, 160, 92),
		EnvironmentDiffuseScale = 0.4,
		EnvironmentSpecularScale = 0.25,
		ExposureCompensation = 0.12,
	}),
	Atmosphere = table.freeze({
		Density = 0.34,
		Offset = 1,
		Color = rgb(214, 124, 84),
		Decay = rgb(150, 70, 58),
		Glare = 0.4,
		Haze = 2.2,
	}),
	Bloom = table.freeze({ Intensity = 0.4, Size = 22, Threshold = 1.7 }),
	ColorCorrection = table.freeze({
		Brightness = 0.04,
		Contrast = 0.15,
		Saturation = 0.2,
		TintColor = rgb(255, 230, 222),
	}),
	SunRays = table.freeze({ Intensity = 0.12, Spread = 0.9 }),
})
-- Then his scenes', their sky to the letter and the shade under it lifted (80, 68, 100 there, 106, 88, 124 and 0.08): a
-- scene lights him with lamps, and here a crowd has to stand out of the sand.
local DARK: TLook = table.freeze({
	Lighting = table.freeze({
		ClockTime = 6.2,
		GeographicLatitude = -30,
		Brightness = 2.3,
		Ambient = rgb(118, 100, 138),
		OutdoorAmbient = rgb(150, 126, 164),
		ColorShift_Top = rgb(255, 150, 80),
		EnvironmentDiffuseScale = 0.6,
		EnvironmentSpecularScale = 0.4,
		ExposureCompensation = 0.2,
	}),
	Atmosphere = table.freeze({
		Density = 0.44,
		Offset = 1,
		Color = rgb(92, 46, 62),
		Decay = rgb(48, 25, 54),
		Glare = 0.7,
		Haze = 5,
	}),
	Bloom = table.freeze({ Intensity = 0.45, Size = 22, Threshold = 1.6 }),
	-- The place grades its arena hard (Saturation 0.85): the dusk's reds would burn under it.
	ColorCorrection = table.freeze({
		Brightness = 0,
		Contrast = 0.16,
		Saturation = -0.08,
		TintColor = rgb(255, 214, 206),
	}),
	SunRays = table.freeze({ Intensity = 0.14, Spread = 0.9 }),
})

-- The place's own values as the first of it was laid over them; nil while none is.
local day: TLook? = nil
-- How far along it is, 0 the day to 1 his scenes' light, what was last written, and where it is going, how fast (a share a
-- second).
local share, written = 0, 0
local goal, rate = 0, 0

local function targetOf(name: string): Instance?
	return if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
end

local function readDay(): TLook
	local own: TLook = {}
	for name, look in EVENING do
		local target = targetOf(name) :: any
		if not target then continue end
		local kept: TProps = {}
		for key in look do
			kept[key] = target[key]
		end
		own[name] = kept
	end
	return own
end

local function write()
	written = share
	local own = day or readDay()
	local from, to, u = own, EVENING, share / EVENING_AT
	if share > EVENING_AT then
		from, to, u = EVENING, DARK, (share - EVENING_AT) / (1 - EVENING_AT)
	end

	for name, kept in own do
		local target = targetOf(name) :: any
		if not target then continue end
		for key in kept do
			local a, b = from[name][key], to[name][key]
			target[key] = if type(a) == "number" then a + (b - a) * u else a:Lerp(b, u)
		end
	end
	day = if share > 0 then own else nil
end

-- To `to` (0 the day, 1 his scenes' light), the whole way over `seconds`; at once with none.
function missionDusk.Set(to: number, seconds: number)
	goal = to
	if seconds > 0 then
		rate = 1 / seconds
		return
	end
	share = goal
	if share ~= written then write() end
end

-- One frame of it. Never while a scene has the light: what it wrote would be put back over this.
function missionDusk.Step(dt: number)
	if share == goal then return end
	local step = rate * dt
	share = if goal > share then math.min(share + step, goal) else math.max(share - step, goal)
	if math.abs(share - written) >= LEAST or share == 0 or share == 1 then write() end
end

return missionDusk
