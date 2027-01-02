-- How the Shattered Giant comes and how he dies, seen (giantScenes). His own: he does not climb out, he is put together before us, stone by stone, by a light no
-- bigger than a man; and it cannot hold him. A storm stands over it, and every time stone meets stone it strikes.
local Kit = require(script.Parent.giantSceneKit)

local V, rgb = Vector3.new, Color3.fromRGB
local effects, key, turns = Kit.Effects, Kit.Key, Kit.Turns
local chunks, mote = Kit.Chunks, Kit.Mote

local giantSceneShattered = {}

local WHITE, VIOLET = rgb(206, 218, 255), rgb(196, 96, 255)
local COLD, EMBER = rgb(178, 192, 255), rgb(255, 190, 110)
local FLASH = rgb(214, 226, 255)

-- { when, how bright (1 the most), bolts out of the sky: where in his frame, how high, how far they lean, how wide }.
giantSceneShattered.STORM = {
	{ 0.35, 0.3 },
	{ 3.02, 0.5, { V(-52, 0, -34), 88, 12, 10 } },
	{ 5.5, 0.55, { V(34, 0, -44), 92, -14, 10 } },
	{ 5.9, 0.55, { V(-30, 0, -50), 92, 10, 10 } },
	{ 6.7, 0.7, { V(-44, 0, -30), 90, 16, 12 }, { V(56, 0, -52), 96, -8, 9 } },
	{ 7.2, 0.75, { V(40, 0, -34), 90, -16, 12 } },
	{ 8.1, 1, { V(-24, 0, -40), 94, 10, 15 }, { V(28, 0, -38), 94, -12, 14 } },
	{ 11.4, 1, { V(-46, 0, -26), 92, 14, 14 }, { V(48, 0, -30), 92, -12, 14 } },
	{ 12.42, 0.8, { V(-34, 0, -42), 94, -10, 13 } },
	{ 13.32, 0.85, { V(36, 0, -40), 94, 12, 13 }, { V(-60, 0, -44), 96, 8, 10 } },
	{ 14.5, 0.8, { V(-30, 0, -46), 94, 12, 12 } },
	{ 16.9, 0.3, { V(58, 0, -60), 96, -10, 8 } },
}

local function between(keys: { { any } }, at: number): any
	for index = #keys, 1, -1 do
		local from = keys[index]
		if from[1] > at then continue end
		local to = keys[index + 1]
		if not to then return from[2] end
		local u = (at - from[1]) / (to[1] - from[1])
		return if type(from[2]) == "number" then from[2] + (to[2] - from[2]) * u else from[2]:Lerp(to[2], u)
	end
	return keys[1][2]
end

-- `keys` with every flash of `storm` in them: up to `most` in one frame, dark for a beat, up again, and gone in a third of a second.
local BEATS = { { -0.02, 0 }, { 0, 1 }, { 0.06, 0.8 }, { 0.09, 0.25 }, { 0.13, 0.7 }, { 0.24, 0.28 }, { 0.42, 0 } }
function giantSceneShattered.Struck(
	keys: { { any } },
	storm: { { any } },
	most: any,
	beats: { { number } }?
): { { any } }
	local list: { { any } } = {}
	for _, one in keys do
		local isUnder = false
		for _, flash in storm do
			isUnder = isUnder or (one[1] > flash[1] - 0.03 and one[1] < flash[1] + 0.43)
		end
		if not isUnder then table.insert(list, one) end
	end
	for _, flash in storm do
		for _, beat in beats or BEATS do
			local at = flash[1] + beat[1]
			if at < 0 then continue end
			local was = between(keys, at)
			local share = beat[2] * flash[2]
			table.insert(
				list,
				{ at, if type(was) == "number" then was + (most - was) * share else was:Lerp(most, share) }
			)
		end
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	return list
end
local function struck(keys: { { any } }, most: any): { { any } }
	return giantSceneShattered.Struck(keys, giantSceneShattered.STORM, most)
end

-- The dig in the night, a storm over it: cold, and darker each time it has struck. His voice is white; it leaves the violet of him.
local RISE_DIG: Kit.TPlaceLight = {
	Keys = {
		Lighting = {
			ClockTime = { { 0, 5.72 }, { 18.5, 5.76 } },
			Ambient = struck({
				{ 0, rgb(46, 46, 78) },
				{ 1.7, rgb(38, 39, 68) },
				{ 4.2, rgb(42, 43, 74) },
				{ 7.8, rgb(40, 41, 72) },
				{ 8.55, rgb(40, 40, 70) },
				{ 9.9, rgb(40, 40, 70) },
				{ 11.2, rgb(12, 12, 24) },
				{ 11.38, rgb(9, 9, 18) },
				{ 11.9, rgb(70, 72, 118) },
				{ 14.1, rgb(62, 63, 106) },
				{ 15.2, rgb(52, 52, 88) },
				{ 18.5, rgb(52, 52, 88) },
			}, rgb(176, 184, 226)),
			OutdoorAmbient = "Ambient" :: any,
			Brightness = struck({
				{ 0, 0.8 },
				{ 9.9, 0.7 },
				{ 11.2, 0.1 },
				{ 11.38, 0 },
				{ 11.9, 1 },
				{ 15.2, 1 },
			}, 2.6),
			ExposureCompensation = struck({
				{ 0, 0.05 },
				{ 9.9, 0.05 },
				{ 11.2, -0.3 },
				{ 11.38, -0.35 },
				{ 11.9, 0.1 },
				{ 15.2, 0.1 },
			}, 0.3),
		},
		Atmosphere = {
			Density = { { 0, 0.4 }, { 8.1, 0.42 }, { 11.38, 0.46 }, { 11.9, 0.48 }, { 14.1, 0.44 }, { 15.2, 0.38 } },
			Color = struck({
				{ 0, rgb(46, 44, 84) },
				{ 1.7, rgb(38, 37, 72) },
				{ 4.2, rgb(44, 42, 82) },
				{ 7.8, rgb(48, 45, 88) },
				{ 9.9, rgb(44, 40, 80) },
				{ 11.2, rgb(10, 9, 20) },
				{ 11.38, rgb(6, 5, 12) },
				{ 11.9, rgb(104, 96, 178) },
				{ 14.1, rgb(92, 80, 160) },
				{ 15.2, rgb(58, 52, 104) },
				{ 18.5, rgb(54, 49, 98) },
			}, rgb(158, 170, 226)),
			Decay = struck({
				{ 0, rgb(20, 18, 46) },
				{ 9.9, rgb(20, 17, 44) },
				{ 11.2, rgb(4, 3, 9) },
				{ 11.38, rgb(2, 2, 5) },
				{ 11.9, rgb(48, 34, 108) },
				{ 14.1, rgb(42, 29, 96) },
				{ 15.2, rgb(26, 21, 58) },
			}, rgb(92, 92, 158)),
			Haze = { { 0, 3 }, { 11.38, 3 }, { 11.9, 2.2 }, { 15.2, 2 } },
			Glare = { { 0, 0 } },
		},
		SunRays = { Intensity = { { 0, 0 } } },
	},
	Glows = {
		-- What the storm lights behind him.
		{
			At = V(0, 40, -40),
			Wide = 260,
			Long = 130,
			Color = rgb(150, 168, 255),
			Bright = struck({
				{ 0, 0.16 },
				{ 3, 0.2 },
				{ 8.1, 0.3 },
				{ 9.9, 0.26 },
				{ 11.2, 0 },
				{ 11.38, 0 },
				{ 11.9, 0.95 },
				{ 14.1, 0.8 },
				{ 15.2, 0.34 },
			}, 1),
		},
		{
			At = V(0, 30, -20),
			Wide = 110,
			Long = 84,
			Color = rgb(176, 112, 255),
			Bright = {
				{ 0, 0 },
				{ 7.8, 0.12 },
				{ 9.9, 0.2 },
				{ 11.2, 0 },
				{ 11.38, 0 },
				{ 11.42, 1 },
				{ 12.3, 0.85 },
				{ 14.1, 0.75 },
				{ 15.2, 0.24 },
			},
		},
		-- The little light that does it all.
		{
			At = V(0, 14, -6),
			Wide = 40,
			Long = 40,
			Color = rgb(255, 196, 110),
			Bright = { { 1.6, 0 }, { 1.75, 0.5 }, { 3.6, 0.34 }, { 6.6, 0.3 }, { 7.4, 0 } },
		},
	},
}

-- The cave has no night over it and no sky: his storm stands under its roof, and all that lights the place is that.
local RISE_CAVE: Kit.TPlaceLight = {
	Keys = {
		Lighting = {
			Ambient = struck({
				{ 0, rgb(32, 34, 62) },
				{ 1.7, rgb(26, 28, 53) },
				{ 4.2, rgb(29, 31, 58) },
				{ 7.8, rgb(28, 30, 56) },
				{ 8.55, rgb(20, 21, 42) },
				{ 9.9, rgb(20, 21, 42) },
				{ 11.2, rgb(5, 5, 11) },
				{ 11.38, rgb(3, 3, 7) },
				{ 11.9, rgb(50, 52, 92) },
				{ 14.1, rgb(44, 46, 82) },
				{ 15.2, rgb(37, 38, 69) },
			}, rgb(120, 130, 180)),
			Brightness = struck({
				{ 0, 0.24 },
				{ 9.9, 0.2 },
				{ 11.2, 0.04 },
				{ 11.38, 0 },
				{ 11.9, 0.3 },
				{ 15.2, 0.3 },
			}, 0.7),
			ExposureCompensation = struck({
				{ 0, 0.1 },
				{ 9.9, 0.1 },
				{ 11.2, -0.2 },
				{ 11.38, -0.25 },
				{ 11.9, 0.12 },
				{ 15.2, 0.12 },
			}, 0.26),
			OutdoorAmbient = "Ambient" :: any,
		},
		Atmosphere = {
			Density = {
				{ 0, 0.38 },
				{ 8.1, 0.4 },
				{ 11.38, 0.46 },
				{ 11.9, 0.46 },
				{ 14.1, 0.4 },
				{ 15.2, 0.32 },
			},
			Color = struck({
				{ 0, rgb(36, 40, 76) },
				{ 1.7, rgb(30, 33, 64) },
				{ 4.2, rgb(34, 38, 74) },
				{ 7.8, rgb(34, 37, 74) },
				{ 8.55, rgb(17, 18, 40) },
				{ 9.9, rgb(16, 17, 38) },
				{ 11.2, rgb(2, 2, 6) },
				{ 11.38, rgb(1, 1, 3) },
				{ 11.9, rgb(84, 82, 154) },
				{ 14.1, rgb(74, 70, 138) },
				{ 15.2, rgb(46, 45, 90) },
			}, rgb(110, 124, 184)),
			Decay = struck({
				{ 0, rgb(14, 15, 36) },
				{ 7.8, rgb(14, 14, 35) },
				{ 8.55, rgb(6, 6, 16) },
				{ 9.9, rgb(6, 6, 16) },
				{ 11.2, rgb(1, 1, 2) },
				{ 11.38, rgb(0, 0, 1) },
				{ 11.9, rgb(38, 30, 90) },
				{ 14.1, rgb(33, 25, 80) },
				{ 15.2, rgb(19, 17, 46) },
			}, rgb(60, 62, 116)),
			Haze = {
				{ 0, 1.8 },
				{ 11.38, 1.8 },
				{ 11.9, 1.6 },
				{ 15.2, 1.4 },
			},
		},
	},
	Glows = {
		RISE_DIG.Glows[1],
		RISE_DIG.Glows[2],
		RISE_DIG.Glows[3],
		-- And before the roof.
		{
			At = V(0, 74, 6),
			Wide = 260,
			Long = 84,
			Color = rgb(176, 150, 255),
			Bright = {
				{ 11.38, 0 },
				{ 11.42, 0.8 },
				{ 12.3, 0.66 },
				{ 14.1, 0.55 },
				{ 15.2, 0.1 },
				{ 16.4, 0 },
			},
		},
	},
}

giantSceneShattered.Rise = {
	Seconds = 18.5,
	Hue = "White",
	Slow = { { At = 11.44, Scale = 0.4, In = 0.04, Hold = 0.3, Out = 0.3 } },
	Glide = 1.2,
	Shots = {
		-- A light comes up out of the crust, small, and hangs there. Nothing else is in the picture. And in one move back from it, slow at both ends, till
		-- the squad and two hands, each as big as a house, are in it on both sides; and what they call comes past the lens and round it.
		{
			key(0, V(-3, 4, 33), V(0, 1.4, 1), 48),
			key(1.7, V(-2, 4, 30), V(0, 3.4, 1), 47),
			key(2.05, V(-2.13, 4.23, 30.89), V(0.49, 6.2, 1.1), 47.8),
			key(2.4, V(-2.78, 5.23, 35.41), V(0.41, 9.8, 1.7), 51.8),
			key(2.7, V(-3.75, 6.25, 42.06), V(0.30, 11.6, 2.6), 57.7),
			key(3, V(-4.8, 5, 47), V(0.18, 10.6, 4.5), 62),
			key(3.3, V(-5.7, 3.8, 54.6), V(0.07, 8.8, 4.5), 70),
			key(3.6, V(-6.2, 3, 58.6), V(0, 9.0, 4.5), 74),
			key(3.95, V(-6.3, 2.8, 59.4), V(0, 9.4, 4.5), 74),
			key(5.5, V(-2, 2.6, 36), V(0, 17.1, 10), 70),
			key(6.7, V(1, 2.6, 33), V(0, 25.5, 10), 74),
			key(7.8, V(2, 2.7, 29.5), V(-0.8, 20.0, 10), 72),
			key(8.1, V(2, 3, 29.5), V(-0.3, 21.2, 10), 70),
			key(8.45, V(1.8, 5.4, 30.4), V(-0.4, 27.6, 11.1), 58),
			key(8.75, V(1.6, 7, 30), V(-0.4, 30.6, 9.7), 42),
			key(9.9, V(1.2, 7.4, 28.8), V(-0.4, 31.2, 9.9), 37.5),
			-- (Up with his breath, and down with him.)
			key(10.25, V(1, 6.6, 30), V(-0.4, 30, 10), 45),
			key(10.6, V(0.8, 5.2, 31.2), V(-0.5, 25.6, 10.1), 55),
			key(11.2, V(0.5, 3.2, 32), V(-0.2, 20.1, 10), 63),
			key(11.38, V(0.5, 3, 32), V(-0.3, 21.5, 10), 64),
			key(11.7, V(0.4, 2.7, 31), V(-0.4, 22.9, 10), 72),
			key(12.6, V(0.4, 2.6, 30.4), V(1, 25.6, 10), 72),
			key(13.5, V(0.4, 2.6, 30), V(-1.4, 29.2, 10), 72),
			key(14.1, V(0.4, 2.6, 33), V(-1, 27.7, 10), 70),
			key(14.6, V(0, 2.7, 35.5), V(-0.3, 23.1, 10), 64),
			turns(15.2, V(-3.4, 2.8, 28.6), V(0.4, 23.2, 10), 68),
			turns(16.2, V(-6.6, 2.9, 28.6), V(1, 21.2, 10), 67),
			turns(18.4, V(-8, 3, 29), V(0.8, 20.8, 10), 67),
		},
	},
	Light = { SpiderCave = RISE_CAVE, FossilDig = RISE_DIG } :: any,
	Blink = { { 8.48, 0 }, { 8.55, 1 }, { 8.6, 1 }, { 8.62, 0.5 }, { 8.8, 1 }, { 9.1, 1 }, { 9.3, 0 } },
	Dims = { { 0, 0.5, 0.2 }, { 1.7, 0.8, 0.1 }, { 9.95, 0.1, 1.2, 1 }, { 11.4, 1.1, 0.05 } },
	White = {
		{ 8.08, 0 },
		{ 8.11, 0.3 },
		{ 8.2, 0 },
		{ 11.37, 0 },
		{ 11.4, 0.7 },
		{ 11.44, 0.2 },
		{ 11.52, 0 },
		{ 14.48, 0 },
		{ 14.51, 0.2 },
		{ 14.6, 0 },
	},
	Bricks = {
		{ At = 1.2, IsOn = false, Seconds = 0.3 },
		{ At = 1.7, IsOn = true, Seconds = 0.05 },
		{ At = 11.2, IsOn = false, Seconds = 0.1 },
		{ At = 11.4, IsOn = true, Seconds = 0.05 },
	},
	Broken = { { 3, 5 }, { 11.4, 12 } },
	Effects = effects({
		{ T = 1.7, Kind = "Footfall", At = V(0, 0.5, 2), Size = 0.9, Color = WHITE },
		{ T = 3, Kind = "Slam", At = V(42, 0.5, 24), Size = 0.6, Color = VIOLET },
		{ T = 3.09, Kind = "Slam", At = V(-41, 0.5, 31), Size = 0.6, Color = VIOLET },
		{ T = 4.2, Kind = "Rise", At = V(0, 0.5, 2), Color = VIOLET },
		{ T = 5.5, Kind = "Wave", At = V(0, 0.5, 2), Reach = 16, Speed = 60, Size = 1, Color = WHITE },
		{ T = 6.7, Kind = "Wave", At = V(0, 0.5, 2), Reach = 26, Speed = 62, Size = 1.3, Color = WHITE },
		{ T = 8.1, Kind = "Wave", At = V(0, 0.5, 2), Reach = 60, Speed = 64, Size = 1.8, Color = WHITE },
		{ T = 8.12, Kind = "Dust", At = V(-22, 1.4, 12), Box = V(10, 2, 20), Count = 12, Scale = 1.3, Life = 1.3 },
		{ T = 8.12, Kind = "Dust", At = V(22, 1.4, 12), Box = V(10, 2, 20), Count = 12, Scale = 1.3, Life = 1.3 },
		-- It cannot hold him.
		{ T = 11.4, Kind = "ShieldBreak", At = V(0, 20, 4), Radius = 7, Size = 1.6, Color = VIOLET },
		{ T = 11.41, Kind = "Launch", At = V(0, 18, 4), Size = 2.6, Color = WHITE },
		{ T = 11.42, Kind = "Wave", At = V(0, 0.5, 2), Reach = 70, Speed = 70, Size = 2, Color = WHITE },
		{ T = 12.4, Kind = "Wave", At = V(0, 0.5, 2), Reach = 40, Speed = 66, Size = 1.5, Color = WHITE },
		{ T = 13.3, Kind = "Wave", At = V(0, 0.5, 2), Reach = 50, Speed = 66, Size = 1.7, Color = WHITE },
		{ T = 14.5, Kind = "Wave", At = V(0, 0.5, 2), Reach = 30, Speed = 62, Size = 1.5, Color = WHITE },
	}),
	Chunks = {
		chunks(3, V(42, 0.5, 24), V(8, 1, 8), V(-0.2, 1, 0.1), 0.7, { 16, 34 }, { 0.6, 1.8 }, 16, "Crust"),
		chunks(3.09, V(-41, 0.5, 31), V(8, 1, 8), V(0.2, 1, 0.1), 0.7, { 16, 34 }, { 0.6, 1.8 }, 16, "Crust"),
		chunks(4.2, V(0, 1, 2), V(22, 1, 18), V(0, 1, 0.1), 0.6, { 20, 40 }, { 0.6, 2 }, 26, "Crust"),
		-- Crumbs out of the seam as the half of his skull that slipped grinds home, and off his shoulders as he draws breath.
		chunks(9.24, V(0.2, 30.5, 9.4), V(0.7, 3, 0.5), V(0, -0.3, 1), 0.5, { 1, 4 }, { 0.35, 0.6 }, 6, "Rock"),
		chunks(9.52, V(0.2, 32, 9.4), V(0.8, 5, 0.6), V(0, 0.1, 1), 0.7, { 2, 9 }, { 0.45, 1.3 }, 18, "Rock"),
		chunks(10, V(14, 28, 5), V(5, 1, 3), V(0.2, 0, 1), 0.6, { 1, 5 }, { 0.35, 0.8 }, 7, "Rock"),
		chunks(10.08, V(-14, 27, 5), V(5, 1, 3), V(-0.2, 0, 1), 0.6, { 1, 5 }, { 0.35, 0.8 }, 7, "Rock"),
		chunks(8.1, V(0, 20, 3), V(12, 10, 5), V(0, 0.5, 0.4), 1, { 14, 30 }, { 0.3, 1 }, 18, "Rock"),
		chunks(11.4, V(0, 20, 3), V(12, 12, 6), V(0, 0.5, 0.3), 1.1, { 26, 54 }, { 0.4, 1.7 }, 40, "Rock"),
		chunks(11.4, V(0, 22, 0), V(12, 8, 6), V(0, 0.8, 0.1), 1, { 26, 50 }, { 0.3, 0.9 }, 18, "Crystal"),
	},
	Jolts = {
		{ 1.7, 0.4 },
		{ 3.02, 1.4 },
		{ 4.2, 0.6 },
		{ 5.5, 0.8 },
		{ 5.9, 0.9 },
		{ 6.7, 1.2 },
		{ 7.2, 1.3 },
		{ 8.1, 5 },
		{ 9.52, 0.55 },
		{ 10.5, 0.15 },
		{ 10.9, 0.25 },
		{ 11.4, 6 },
		{ 12.42, 2.4 },
		{ 13.32, 2.8 },
		-- Shut, from his waist to his jaw.
		{ 14.2, 0.8 },
		{ 14.5, 6 },
	},
	Alone = 3,
	Sway = { { 11.5, 0 }, { 11.8, 1 }, { 13.6, 0.9 }, { 14.05, 0 } },
	Handheld = {
		{ 0, 0.04 },
		{ 2.9, 0.03 },
		{ 3.1, 0.1 },
		{ 8.1, 0.08 },
		{ 8.6, 0.03 },
		{ 11.5, 0.05 },
		{ 14.6, 0.04 },
	},
	Saturation = {
		{ 0, -0.18 },
		{ 8.1, -0.12 },
		{ 9.9, -0.16 },
		{ 11.2, -0.35 },
		{ 11.45, 0.05 },
		{ 14.1, 0.04 },
		{ 15.2, -0.06 },
	},
	Contrast = { { 0, 0.16 }, { 8.6, 0.18 }, { 11.2, 0.26 }, { 11.45, 0.22 }, { 15.2, 0.14 } },
	Brightness = {
		{ 0, 0 },
		{ 9.9, 0 },
		{ 11.2, -0.08 },
		{ 11.38, -0.12 },
		{ 11.42, 0.12 },
		{ 11.7, 0 },
	},
	Tint = {
		{ 0, rgb(214, 218, 248) },
		{ 9.9, rgb(214, 214, 246) },
		{ 11.38, rgb(198, 200, 236) },
		{ 11.45, rgb(236, 236, 255) },
		{ 14.1, rgb(232, 230, 255) },
		{ 15.2, rgb(228, 228, 250) },
	},
	Lamps = {
		-- The little light, on all that comes to it.
		{
			Bone = "Heart",
			Offset = V(0, 0, 5),
			Color = EMBER,
			Range = 34,
			Lit = {
				{ 1.6, 0 },
				{ 1.72, 1 },
				{ 6.6, 0.9 },
				{ 7.2, 0.4 },
				{ 9.9, 0.3 },
				{ 11, 0.7 },
				{ 11.22, 0.05 },
				{ 11.38, 0 },
				{ 11.42, 1.2 },
				{ 14.1, 0.8 },
				{ 14.6, 0.4 },
			},
		},
		-- The storm's, on him: from behind, and from the side.
		{
			Offset = V(-16, 44, -20),
			Color = COLD,
			Range = 56,
			Lit = struck({ { 0, 0.5 }, { 4.2, 0.9 }, { 11.2, 0.5 }, { 11.5, 1 }, { 15.2, 0.9 } }, 2.4),
		},
		{
			Offset = V(26, 26, 40),
			Color = FLASH,
			Range = 60,
			Lit = struck(
				{ { 0, 0 }, { 4.2, 0.12 }, { 8.6, 0.3 }, { 11, 0.2 }, { 11.4, 0.1 }, { 15.2, 0.3 }, { 18, 0.3 } },
				0.9
			),
		},
		{
			Offset = V(-30, 14, 34),
			Color = VIOLET,
			Range = 50,
			Lit = { { 3, 0 }, { 5, 0.3 }, { 11.2, 0.1 }, { 11.5, 0.6 }, { 14.1, 0.4 }, { 15.2, 0.2 } },
		},
	},
	TitleAt = 15.1,
} :: Kit.TScene

-- ============================== He dies ==============================

-- { when, how bright, bolts }: nothing holds him, and every stone that lets go is struck; then all of it at once; and the storm goes away over the sea.
giantSceneShattered.LAST_STORM = {
	{ 0.1, 0.5, { V(-40, 0, -40), 92, 12, 11 } },
	{ 3.5, 0.5, { V(40, 0, -46), 92, -12, 10 } },
	{ 4.18, 0.55, { V(-36, 0, -44), 92, 10, 11 } },
	{ 4.7, 0.7, { V(30, 0, -36), 92, -14, 12 } },
	{ 5.6, 1, { V(-34, 0, -30), 94, 14, 15 }, { V(36, 0, -34), 94, -12, 15 }, { V(2, 0, -46), 96, 8, 14 } },
	{ 7.82, 0.3, { V(-54, 0, -60), 96, 10, 9 } },
}
local function last(keys: { { any } }, most: any): { { any } }
	return giantSceneShattered.Struck(keys, giantSceneShattered.LAST_STORM, most)
end

local DAY = rgb(116, 108, 122)
local FALL_DIG: Kit.TPlaceLight = {
	Keys = {
		Lighting = {
			ClockTime = { { 0, 5.72 }, { 11.6, 5.86 }, { 12.6, 7.3 }, { 14, 8.2 }, { 17.6, 8.67 } },
			Ambient = last({
				{ 0, rgb(52, 52, 88) },
				{ 2.6, rgb(44, 44, 76) },
				{ 4.613, rgb(36, 36, 64) },
				{ 5.007, rgb(24, 24, 44) },
				{ 5.2, rgb(3, 3, 7) },
				{ 5.57, rgb(3, 3, 7) },
				{ 6.1, rgb(84, 88, 136) },
				{ 7, rgb(66, 68, 110) },
				{ 7.8, rgb(58, 59, 96) },
				{ 11.2, rgb(52, 53, 88) },
				{ 11.7, rgb(46, 47, 78) },
				{ 12.7, rgb(98, 92, 108) },
				{ 14, DAY },
			}, rgb(186, 194, 234)),
			OutdoorAmbient = "Ambient" :: any,
			Brightness = last({
				{ 0, 1 },
				{ 4.613, 0.8 },
				{ 5.2, 0 },
				{ 5.57, 0 },
				{ 6.1, 1.1 },
				{ 11.7, 0.9 },
				{ 12.8, 2.5 },
				{ 14, 3 },
			}, 2.6),
			ExposureCompensation = last({
				{ 0, 0.05 },
				{ 4.963, 0 },
				{ 5.2, -0.55 },
				{ 5.57, -0.55 },
				{ 6.1, 0.1 },
				{ 7.8, 0.16 },
				{ 12.8, 0.12 },
			}, 0.3),
		},
		Atmosphere = {
			Color = last({
				{ 0, rgb(56, 50, 100) },
				{ 2.6, rgb(48, 43, 88) },
				{ 4.613, rgb(38, 34, 72) },
				{ 5.007, rgb(22, 20, 42) },
				{ 5.2, rgb(1, 1, 3) },
				{ 5.57, rgb(1, 1, 3) },
				{ 6.1, rgb(116, 112, 190) },
				{ 7, rgb(80, 76, 140) },
				{ 7.8, rgb(56, 52, 98) },
				{ 11.7, rgb(42, 40, 74) },
				{ 12.7, rgb(146, 134, 146) },
				{ 14, rgb(184, 188, 202) },
			}, rgb(168, 180, 234)),
			Decay = last({
				{ 0, rgb(26, 21, 58) },
				{ 4.613, rgb(16, 13, 36) },
				{ 5.2, rgb(0, 0, 1) },
				{ 5.57, rgb(0, 0, 1) },
				{ 6.1, rgb(54, 42, 118) },
				{ 7.8, rgb(28, 24, 58) },
				{ 11.7, rgb(24, 21, 46) },
				{ 12.7, rgb(94, 86, 102) },
				{ 14, rgb(122, 118, 130) },
			}, rgb(96, 96, 164)),
			Haze = { { 0, 3 }, { 11.7, 3 }, { 12.7, 1.6 }, { 14, 1 } },
			Glare = { { 0, 0 }, { 11.7, 0 }, { 14, 0.2 } },
		},
		SunRays = { Intensity = { { 0, 0 }, { 11.7, 0 }, { 14, 0.1 } } },
	},
	Glows = {
		{
			At = V(0, 40, -40),
			Wide = 280,
			Long = 140,
			Color = rgb(150, 168, 255),
			Bright = last({
				{ 0, 0.6 },
				{ 4.613, 0.44 },
				{ 5.2, 0 },
				{ 5.57, 0 },
				{ 6.1, 0.7 },
				{ 7.8, 0.24 },
				{ 11.7, 0.12 },
				{ 12.7, 0 },
			}, 1),
		},
		-- All he had, white with the violet round it.
		{
			At = V(0, 26, -18),
			Wide = 420,
			Long = 220,
			Color = rgb(186, 140, 255),
			Bright = { { 5.57, 0 }, { 5.6, 1 }, { 6.2, 0.9 }, { 7, 0.4 }, { 7.7, 0 } },
		},
		{
			At = V(0, 24, -10),
			Wide = 110,
			Long = 110,
			Color = rgb(255, 214, 150),
			Bright = { { 5.57, 0 }, { 5.6, 1 }, { 6, 0.5 }, { 6.8, 0 } },
		},
		-- Low behind what is left of his face.
		{
			At = V(0, 9, -2),
			Wide = 76,
			Long = 40,
			Color = rgb(150, 170, 235),
			Emission = 0.6,
			Bright = { { 7.4, 0 }, { 8.2, 0.5 }, { 11.2, 0.5 }, { 12.4, 0 } },
		},
		{
			At = V(0, 20, -34),
			Wide = 150,
			Long = 80,
			Color = rgb(255, 206, 150),
			Emission = 0.6,
			Bright = { { 11.7, 0 }, { 12.7, 0.45 }, { 15.5, 0.4 }, { 16.4, 0.3 } },
		},
	},
}
-- And in the cave: the storm under its roof, all of it at once, and the lanterns once it has gone.
local FALL_CAVE: Kit.TPlaceLight = {
	Keys = {
		Lighting = {
			Ambient = last({
				{ 0, rgb(36, 38, 68) },
				{ 2.6, rgb(30, 32, 58) },
				{ 4.613, rgb(24, 26, 48) },
				{ 5.007, rgb(16, 17, 32) },
				{ 5.2, rgb(2, 2, 5) },
				{ 5.57, rgb(2, 2, 5) },
				{ 6.1, rgb(60, 62, 104) },
				{ 7, rgb(44, 46, 80) },
				{ 7.8, rgb(32, 35, 64) },
				{ 11.2, rgb(28, 31, 58) },
				{ 11.7, rgb(24, 26, 48) },
				{ 12.7, rgb(66, 60, 66) },
				{ 14, rgb(70, 64, 70) },
			}, rgb(130, 140, 190)),
			Brightness = last({
				{ 0, 0.26 },
				{ 4.613, 0.18 },
				{ 5.2, 0 },
				{ 5.57, 0 },
				{ 6.1, 0.26 },
				{ 7.8, 0.14 },
				{ 11.7, 0.14 },
				{ 12.8, 0.7 },
			}, 0.7),
			ExposureCompensation = last({
				{ 0, 0.1 },
				{ 4.963, 0.06 },
				{ 5.2, -0.4 },
				{ 5.57, -0.4 },
				{ 6.1, 0.12 },
				{ 7.8, 0.14 },
				{ 12.8, 0.2 },
			}, 0.26),
			OutdoorAmbient = "Ambient" :: any,
		},
		Atmosphere = {
			Density = {
				{ 0, 0.38 },
				{ 4.613, 0.4 },
				{ 5.2, 0.5 },
				{ 5.57, 0.5 },
				{ 5.62, 0.54 },
				{ 7, 0.4 },
				{ 8.4, 0.28 },
				{ 11.7, 0.24 },
				{ 12.7, 0.26 },
			},
			Color = last({
				{ 0, rgb(44, 44, 86) },
				{ 2.6, rgb(36, 37, 74) },
				{ 4.613, rgb(28, 29, 58) },
				{ 5.007, rgb(16, 16, 34) },
				{ 5.2, rgb(0, 0, 1) },
				{ 5.57, rgb(0, 0, 1) },
				{ 6.1, rgb(94, 92, 166) },
				{ 7, rgb(60, 61, 118) },
				{ 7.8, rgb(38, 42, 82) },
				{ 11.7, rgb(26, 31, 58) },
				{ 12.7, rgb(64, 52, 46) },
			}, rgb(124, 138, 196)),
			Decay = last({
				{ 0, rgb(18, 17, 44) },
				{ 4.613, rgb(11, 11, 28) },
				{ 5.2, rgb(0, 0, 0) },
				{ 5.57, rgb(0, 0, 0) },
				{ 6.1, rgb(42, 36, 98) },
				{ 7.8, rgb(15, 16, 40) },
				{ 11.7, rgb(9, 11, 24) },
				{ 12.7, rgb(30, 23, 22) },
			}, rgb(66, 68, 126)),
			Haze = {
				{ 0, 1.8 },
				{ 5.2, 2.2 },
				{ 5.62, 1.8 },
				{ 11.7, 1.4 },
				{ 12.7, 0.8 },
			},
		},
	},
	Glows = {
		FALL_DIG.Glows[1],
		FALL_DIG.Glows[2],
		FALL_DIG.Glows[3],
		FALL_DIG.Glows[4],
		-- The lanterns' light.
		{
			At = V(0, 26, -32),
			Wide = 140,
			Long = 84,
			Color = rgb(255, 178, 92),
			Emission = 0.6,
			Bright = {
				{ 11.7, 0 },
				{ 12.7, 0.5 },
				{ 16.4, 0.5 },
			},
		},
	},
}
local BLAZES = { { 5.57, 0 }, { 5.61, 2.2 }, { 6.1, 1.8 }, { 6.8, 0.7 }, { 7.6, 0 } }

giantSceneShattered.Fall = {
	Seconds = 17.6,
	Hue = "White",
	Slow = {
		{ At = 5.2, Scale = 0.6, In = 0.04, Hold = 0.3, Out = 0.06 },
		{ At = 5.86, Scale = 0.5, In = 0.18, Hold = 0.26, Out = 1.1 },
		-- And as what is left of him looks at us, before the hand comes. (As long in both as the one beat they replaced.)
		{ At = 8.19, Scale = 0.35, In = 0.12, Hold = 1.03, Out = 0.24 },
	},
	Shots = {
		-- It is about to blow: he slaps one hand on it, and the other, and it does not hold.
		{
			key(0, V(-2, 6.2, 45), V(-0.3, 30.0, 9.1), 64),
			key(1, V(-1.6, 6.2, 45.5), V(0.3, 25.6, 11.5), 62),
			key(1.8, V(-0.8, 6.3, 46.5), V(0, 24.4, 10), 61),
			key(2.9, V(0.2, 6.4, 46), V(0, 25.8, 10), 65),
			key(3.2, V(0.5, 6.5, 44.8), V(0, 26.6, 10), 67),
			key(3.48, V(0.6, 6.5, 44.4), V(0, 26.2, 10), 66),
			key(5.1, V(0.2, 7, 46.5), V(0.4, 24.4, 9), 61),
			key(5.58, V(-0.4, 7.2, 44.5), V(0.5, 24.4, 7), 59),
		},
		-- All of it, whole in the sky; it hangs, and comes down; and what of him still sees us lands before us.
		{
			key(5.6, V(3, 4.4, 42), V(0, 21, 2), 82),
			key(6.2, V(3.4, 4.4, 45), V(0, 22, 2), 84),
			key(7, V(3.6, 4.6, 48), V(-1, 21, 6), 76),
			key(7.4, V(3.8, 4.8, 47), V(-3, 14, 14), 64),
			key(7.82, V(4, 4.8, 45), V(-4, 6, 20), 55),
			key(8.4, V(4, 4.8, 42), V(0.8, 4.4, 20), 47),
			key(8.9, V(4, 4.8, 41), V(1.8, 4.4, 19), 46),
			-- A hand comes for it, by itself.
			key(9.6, V(4.4, 5, 41), V(5.4, 3.8, 16), 48),
			key(10.7, V(5, 4.9, 39.4), V(5.6, 3.8, 17), 46),
			-- (Back, and to its side, as it falls that way: it and his head are both whole in the picture.)
			key(11.3, V(5.6, 4.8, 39.7), V(6.6, 3.7, 18), 50),
			key(12, V(5.6, 5.1, 40.4), V(6.6, 3.1, 18), 50.5),
			key(13, V(4.9, 6.8, 42), V(5.2, 2, 16), 50.5),
			key(15.6, V(4, 8.4, 44.6), V(3, 1.8, 14), 50),
			key(17.6, V(3.2, 7.4, 41), V(3, 1.8, 14), 48),
		},
	},
	-- The blow; each slap; and each beat it is pushed off with, harder and harder (giantShatteredScene's PUMPS).
	Jolts = {
		{ 0.1, 1.6 },
		{ 1.4, 0.7 },
		{ 1.8, 2 },
		{ 2.16, 1 },
		{ 2.5, 1.4 },
		{ 2.87, 2.8 },
		{ 3.5, 1.4 },
		{ 3.86, 1.5 },
		{ 4.18, 1.8 },
		{ 4.46, 2 },
		{ 4.7, 2.3 },
		{ 4.9, 2.6 },
		{ 5.06, 3 },
		{ 5.15, 0.4 },
		{ 5.6, 5.4 },
		{ 7.82, 2.2 },
		{ 8.3, 0.4 },
		-- Its claws bite; two heaves; a finger lost; and the palm slaps down.
		{ 8.88, 0.6 },
		{ 9.72, 0.3 },
		{ 10.24, 0.4 },
		{ 10.92, 0.6 },
		{ 11.38, 1.5 },
	},
	Handheld = {
		{ 0, 0.12 },
		{ 3.45, 0.12 },
		{ 5.1, 0.4 },
		{ 5.2, 0.16 },
		{ 5.528, 0.24 },
		{ 5.58, 0.02 },
		{ 5.62, 0.2 },
		{ 7.8, 0.1 },
		{ 8.5, 0.04 },
		{ 11.4, 0.025 },
		{ 15, 0.02 },
	},
	Saturation = {
		{ 0, -0.1 },
		{ 4.92, -0.12 },
		{ 5.23, -0.35 },
		{ 5.6, 0.08 },
		{ 7, 0 },
		{ 8.4, -0.16 },
		{ 11.4, -0.24 },
		{ 12.8, 0.04 },
	},
	Contrast = {
		{ 0, 0.14 },
		{ 5.23, 0.3 },
		{ 5.6, 0.22 },
		{ 7.8, 0.2 },
		{ 11.4, 0.26 },
		{ 12.8, 0.13 },
	},
	Brightness = {
		{ 0, 0 },
		{ 4.963, 0 },
		{ 5.23, -0.1 },
		{ 5.597, -0.14 },
		{ 5.6, 0.3 },
		{ 5.8, 0 },
		{ 11.4, 0.02 },
		{ 12.8, 0.03 },
	},
	Tint = {
		{ 0, rgb(222, 222, 250) },
		{ 5.23, rgb(200, 202, 236) },
		{ 5.62, rgb(238, 228, 255) },
		{ 7, rgb(226, 224, 252) },
		{ 11.4, rgb(208, 214, 240) },
		{ 12.8, rgb(255, 242, 228) },
	},
	Lamps = {
		-- The one light he has, on his hands and on half a face.
		{
			Bone = "Heart",
			Offset = V(0, 0, 5),
			Color = EMBER,
			Range = 30,
			Lit = {
				-- (Up with each beat, and down under each hand: giantShatteredScene's PUMPS.)
				{ 0, 0.6 },
				{ 0.62, 0.65 },
				{ 0.66, 1 },
				{ 0.9, 0.6 },
				{ 1.02, 0.65 },
				{ 1.06, 1.2 },
				{ 1.3, 0.7 },
				{ 1.4, 0.75 },
				{ 1.44, 1.5 },
				{ 1.76, 0.9 },
				{ 1.84, 0.5 },
				{ 2.14, 0.55 },
				{ 2.2, 1.5 },
				{ 2.45, 0.8 },
				{ 2.54, 1.7 },
				{ 2.82, 0.9 },
				{ 2.9, 0.4 },
				{ 3.48, 0.4 },
				{ 3.55, 1.4 },
				{ 3.82, 0.9 },
				{ 3.9, 1.5 },
				{ 4.14, 1 },
				{ 4.22, 1.7 },
				{ 4.42, 1.1 },
				{ 4.5, 1.8 },
				{ 4.67, 1.2 },
				{ 4.74, 1.9 },
				{ 4.87, 1.3 },
				{ 4.94, 2 },
				{ 5.04, 1.5 },
				{ 5.1, 2.2 },
				{ 5.2, 0.34 },
				{ 5.57, 0.26 },
				{ 5.59, 0 },
			},
		},
		{
			Offset = V(-16, 44, -20),
			Color = COLD,
			Range = 56,
			Lit = last(
				{ { 0, 0.9 }, { 5.179, 0.3 }, { 5.57, 0.2 }, { 6, 0.6 }, { 7.8, 0.8 }, { 11.4, 0.6 }, { 12.6, 0.2 } },
				2.4
			),
		},
		-- Cold on what is left of his face, and on the hand, from over the lens.
		{
			Offset = V(-5, 13, 33),
			Color = COLD,
			Range = 48,
			Lit = { { 7, 0 }, { 8, 0.8 }, { 12, 0.8 }, { 12.8, 0.3 } },
		},
		{ Offset = V(-50, 16, -30), Color = rgb(170, 140, 255), Range = 48, Lit = BLAZES },
		{ Offset = V(50, 16, -30), Color = rgb(170, 140, 255), Range = 48, Lit = BLAZES },
		{ Offset = V(-46, 10, 26), Color = WHITE, Range = 44, Lit = BLAZES },
		{ Offset = V(48, 10, 24), Color = WHITE, Range = 44, Lit = BLAZES },
		-- What one eye gives, on its own cheek; and goes.
		{
			Bone = "HeadL",
			Offset = V(-0.6, 1, 8),
			Color = VIOLET,
			Range = 12,
			Lit = { { 7.8, 0 }, { 8.4, 0.6 }, { 12, 0.6 }, { 12.5, 0.1 }, { 12.9, 0 } },
		},
	},
	Dims = { { 0, 0.6, 0.3 }, { 4.92, 0.08, 0.5, 1 }, { 5.23, 0, 0.1 }, { 5.6, 1.1, 0.05 }, { 7.4, 0.55, 0.6 } },
	White = {
		{ 5.597, 0 },
		{ 5.6, 0.94 },
		{ 5.63, 0.4 },
		{ 5.66, 0.08 },
		{ 5.69, 0 },
		{ 7.8, 0 },
		{ 7.83, 0.1 },
		{ 7.92, 0 },
	},
	Backs = { { 5.007, 0 }, { 5.2, 1 }, { 5.58, 1 }, { 5.6, 0 } },
	TitleAt = 12.6,
	TitleOut = 15.4,
	Word = { Name = "Obliterated", Role = "The Shattered Giant" },
	Falls = 7.8,
	-- Those his hand comes over and dies on: they give under what falls here, and it lies on the floor itself, which stays.
	Under = { SpiderCave = { 11, 13, 3, 2, 4 }, FossilDig = { 16, 18 } },
	TideAt = 9,
	-- The desert's own wind, as its sky opens again: his eye is out by then.
	Dust = rgb(100, 90, 130),
	Bed = { Map = "FossilDig", At = 12.3, In = 1.2, Group = "Bosses.TRexStory", Name = "OpeningWind", From = 13.2 },
	Light = { SpiderCave = FALL_CAVE, FossilDig = FALL_DIG } :: any,
	Clear = { 4.92, 5.6 },
	Broken = { { 7.8, 3 } },
	Effects = effects({
		{ T = 3.627, Kind = "Dust", At = V(-13, 1, 10), Box = V(6, 1, 6), Count = 6, Scale = 1, Life = 1 },
		{ T = 5.6, Kind = "ShieldBreak", At = V(0, 18, 4), Radius = 8, Size = 2.2, Color = WHITE },
		{
			T = 5.62,
			Kind = "Dust",
			At = V(0, 1.4, 4),
			Box = V(12, 2, 8),
			Count = 9,
			Scale = 1.2,
			Life = 1.2,
			Tint = rgb(118, 106, 152),
		},
		{ T = 5.61, Kind = "Launch", At = V(0, 18, 4), Size = 4, Color = VIOLET },
		{ T = 5.62, Kind = "Wave", At = V(0, 0.5, 2), Reach = 90, Speed = 76, Size = 2.2, Color = WHITE },
		{ T = 5.66, Kind = "Dust", At = V(-23, 2, 16), Box = V(12, 3, 24), Count = 16, Scale = 1.6, Life = 1.4 },
		{ T = 5.66, Kind = "Dust", At = V(24, 2, 16), Box = V(12, 3, 24), Count = 16, Scale = 1.6, Life = 1.4 },
		-- Half his skull; it goes over once.
		{ T = 7.8, Kind = "Slam", At = V(-8, 0.5, 20.6), Size = 0.6, Color = VIOLET },
		{ T = 7.81, Kind = "Dust", At = V(-10, 1.2, 20), Box = V(8, 1.6, 7), Count = 12, Scale = 1.1, Life = 1.3 },
		{ T = 7.76, Kind = "Dust", At = V(20, 1.2, -10), Box = V(12, 2, 16), Count = 10, Scale = 1.3, Life = 1.4 },
		{ T = 8.25, Kind = "Dust", At = V(-1, 1, 22), Box = V(5, 1, 3), Count = 4, Scale = 0.7, Life = 0.9 },
		-- Where each claw bites; where the palm is dragged over the edge; where each finger goes; and the slap.
		{ T = 8.9, Kind = "Dust", At = V(8.5, 0.4, 14.5), Box = V(1, 0.4, 1), Count = 2, Scale = 0.35, Life = 0.6 },
		{ T = 9.04, Kind = "Dust", At = V(10.8, 0.4, 15.1), Box = V(1, 0.4, 1), Count = 2, Scale = 0.35, Life = 0.6 },
		{ T = 9.2, Kind = "Dust", At = V(13.4, 0.4, 14.3), Box = V(1, 0.4, 1), Count = 2, Scale = 0.35, Life = 0.6 },
		{ T = 9.4, Kind = "Dust", At = V(15.6, 0.4, 12.5), Box = V(1, 0.4, 1), Count = 2, Scale = 0.35, Life = 0.6 },
		{ T = 10.24, Kind = "Dust", At = V(12, 0.5, 11), Box = V(5, 0.5, 2), Count = 3, Scale = 0.45, Life = 0.7 },
		{ T = 10.96, Kind = "Dust", At = V(18.4, 0.4, 17), Box = V(3, 0.4, 3), Count = 3, Scale = 0.45, Life = 0.7 },
		{ T = 11.27, Kind = "Dust", At = V(17, 0.4, 20.5), Box = V(2, 0.4, 3), Count = 2, Scale = 0.4, Life = 0.7 },
		{ T = 11.38, Kind = "Dust", At = V(16.2, 0.6, 11), Box = V(9, 0.8, 7), Count = 7, Scale = 0.7, Life = 0.9 },
		{ T = 11.66, Kind = "Dust", At = V(9.8, 0.4, 19.6), Box = V(2, 0.4, 2), Count = 2, Scale = 0.35, Life = 0.6 },
		{ T = 11.86, Kind = "Dust", At = V(13.6, 0.4, 19.6), Box = V(1, 0.4, 1), Count = 1, Scale = 0.35, Life = 0.6 },
	}),
	Chunks = {
		chunks(5.6, V(0, 18, 3), V(12, 10, 6), V(0, 0.6, 0.2), 1.1, { 24, 60 }, { 0.5, 2.6 }, 58, "Rock"),
		chunks(5.6, V(-6, 16, 5), V(6, 8, 4), V(-0.6, 0.4, 1), 0.45, { 34, 60 }, { 0.6, 2.2 }, 20, "Rock"),
		chunks(5.6, V(6, 16, 5), V(6, 8, 4), V(0.6, 0.4, 1), 0.45, { 34, 60 }, { 0.6, 2.2 }, 20, "Rock"),
		chunks(5.6, V(0, 20, 0), V(12, 8, 6), V(0, 0.9, 0.1), 1, { 26, 56 }, { 0.3, 1 }, 30, "Crystal"),
		chunks(7.8, V(-8, 0.5, 20.6), V(6, 1, 5), V(-0.2, 1, 0.3), 0.7, { 10, 26 }, { 0.4, 1.4 }, 16, "Crust"),
		chunks(8.89, V(8.5, 0.4, 14.6), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 3, "Rock"),
		chunks(9.03, V(10.8, 0.4, 15.2), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 3, "Rock"),
		chunks(9.19, V(13.4, 0.4, 14.4), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 3, "Rock"),
		chunks(9.39, V(15.6, 0.4, 12.6), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 3, "Rock"),
		chunks(10.94, V(18.4, 0.4, 17), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 5, "Rock"),
		chunks(11.26, V(17, 0.4, 21), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 3, "Rock"),
		chunks(11.38, V(16.2, 0.4, 12), V(7, 0.5, 6), V(0, 1, 0.4), 0.7, { 7, 15 }, { 0.2, 0.7 }, 8, "Rock"),
		chunks(11.65, V(9.8, 0.4, 20), V(1, 0.5, 1), V(0, 1, 0.4), 0.7, { 5, 11 }, { 0.15, 0.5 }, 2, "Rock"),
	},
	After = {
		Column = { At = 5.6, Bone = "HeadL", Behind = 7, Wide = 9 },
		Motes = {
			mote(5.6, V(0, 18, 4), V(4, 4, 4), "Bright", 80, { IsSpray = true }),
			mote(5.6, V(0, 18, 4), V(4, 4, 4), "Hue", 80, { IsSpray = true }),
			mote(5.6, V(0, 18, 4), V(4, 4, 4), "Deep", 50, { IsSpray = true }),
			mote(5.75, V(0, 30, -8), V(76, 34, 56), "Hue", 110, { Over = 1, Life = { 4, 9 }, Speed = { 2.8, 5.1 } }),
			mote(5.8, V(-24, 24, 28), V(26, 32, 40), "Bright", 28, { Over = 1, Life = { 4, 9 }, Speed = { 2.8, 5.1 } }),
			mote(5.8, V(25, 24, 28), V(26, 32, 40), "Bright", 28, { Over = 1, Life = { 4, 9 }, Speed = { 2.8, 5.1 } }),
			mote(7.9, V(-26, 18, 12), V(26, 24, 50), "Hue", 36, { Over = 1.9 }),
			mote(7.9, V(28, 18, 12), V(26, 24, 50), "Hue", 36, { Over = 1.9 }),
			mote(8, V(-8, 12, 14), V(10, 14, 12), "Bright", 16, { Over = 2 }),
			mote(10, V(0, 18, 2), V(52, 18, 40), "Hue", 32, { Over = 1.9 }),
			mote(11.4, V(0, 18, 4), V(46, 14, 36), "Deep", 18, { Over = 1.6 }),
			mote(12.6, V(0, 18, 6), V(56, 16, 44), "Gold", 26, { Over = 1.8, Life = { 2.4, 3.6 } }),
		},
		StillAt = 7.6,
		Pieces = {
			{ -19, 2, 0.8, 20, 7.4 },
			{ -23, 8, 0.45, 95, 7.7 },
			{ 22, -6, 0.9, 200, 7.4 },
			{ 26, 3, 0.5, 250, 7.6 },
			{ -12, -16, 0.7, 70, 7.3 },
			{ 8, -18, 0.6, 130, 7.4 },
			{ 28, 16, 0.5, 340, 7.8 },
			{ -30, 14, 0.7, 285, 7.7 },
		},
	},
	Faces = { SpiderCave = -110, FossilDig = 60 },
} :: Kit.TScene

return giantSceneShattered
