-- The giants' scenes as numbers, for both sides: how he comes and how he dies, seen. Each is told on his clip's own clock (a second of the scene is a second
-- of his clip), and Slow holds that clock back where there is something to look at: the server's hold, his body, what he throws and the lens all go by it.
-- Places are in his own frame: his left +X, up +Y from the floor his hands rest on, ahead of him +Z. The lens PASSES its keys (GlobalClient's cameraPath).
local Kit = require(script.Parent.giantSceneKit)
local giantSceneMolten = require(script.Parent.giantSceneMolten)
local giantSceneShattered = require(script.Parent.giantSceneShattered)
local giantSceneCore = require(script.Parent.giantSceneCore)

local giantScenes = {}

export type TKey = Kit.TKey
export type TSlow = Kit.TSlow
export type TMark = Kit.TMark
export type TLamp = Kit.TLamp
export type TGlow = Kit.TGlow
export type TPlaceLight = Kit.TPlaceLight
export type TChunks = Kit.TChunks
export type TMote = Kit.TMote
export type TAfter = Kit.TAfter
export type TScene = Kit.TScene

local V, rgb = Vector3.new, Color3.fromRGB
local effects, key, beside, turns = Kit.Effects, Kit.Key, Kit.Beside, Kit.Turns
local his, chunks, mote = Kit.His, Kit.Chunks, Kit.Mote

-- ============================== The clock ==============================

-- How far a slow beat has taken the clock `s` real seconds after it began, and how fast it goes there; nil past it.
local function within(beat: TSlow, s: number): (number?, number)
	local a, b, c = beat.In, beat.Hold, beat.Out
	local lost = 1 - beat.Scale
	if s < a then return s - lost * s * s / (2 * a), 1 - lost * s / a end
	local covered = a * (1 + beat.Scale) / 2
	if s < a + b then return covered + (s - a) * beat.Scale, beat.Scale end
	covered += b * beat.Scale
	local u = s - a - b
	if u < c then return covered + u * beat.Scale + lost * u * u / (2 * c), beat.Scale + lost * u / c end
	return nil, 1
end

local function coveredBy(beat: TSlow): number
	return (beat.In + beat.Out) * (1 + beat.Scale) / 2 + beat.Hold * beat.Scale
end

-- The scene's clock after `seconds` of real time, and how fast it goes.
function giantScenes.Clock(scene: TScene, seconds: number): (number, number)
	local clock, left = 0, seconds
	for _, beat in scene.Slow do
		local free = beat.At - clock
		if left <= free then return clock + left, 1 end
		left -= free
		local gone, speed = within(beat, left)
		if gone then return beat.At + gone, speed end
		left -= beat.In + beat.Hold + beat.Out
		clock = beat.At + coveredBy(beat)
	end
	return clock + left, 1
end

-- When the clock reads `clock`, in real seconds. (Not asked for inside a slow beat's ramps: read there as at its start.)
function giantScenes.RealAt(scene: TScene, clock: number): number
	local lost = 0
	for _, beat in scene.Slow do
		if clock >= beat.At + coveredBy(beat) then
			lost += beat.In + beat.Hold + beat.Out - coveredBy(beat)
		end
	end
	return clock + lost
end

-- ============================== He comes ==============================

local VIOLET, EMBER, COLD = rgb(200, 150, 255), rgb(255, 196, 130), rgb(176, 196, 255)

-- What his light is as it breaks out of him: "Fire" (his Heart's) or "Violet" (his crystals'); and how the star stands in an eye of his that lights: "Upright",
-- "Along" it, or the T-Rex's "Line" of light across the picture (the user's pick).
giantScenes.LIGHT = { Rays = "Violet", Star = "Line" }
-- And what it is over all the place, as he bursts.
local BLAZE = rgb(255, 92, 26)
giantScenes.BLAZE = BLAZE
local BLAZED = { Fire = BLAZE, Violet = rgb(176, 72, 255), White = rgb(150, 176, 255), Gold = rgb(255, 196, 70) }
function giantScenes.Blaze(): Color3
	return (BLAZED :: { [string]: Color3 })[giantScenes.LIGHT.Rays] or BLAZE
end

-- What is left of him under the crust: deeper than his crystals, or on the lava's red it is pink.
local DEEP = rgb(112, 52, 255)

-- His light in the air of the place, by LIGHT.Rays: the fog, its shade, what it leaves on all that stands in it (little of its colour: he is dark stone before
-- it), and a field of it.
local AIRS = {
	Fire = { Fog = rgb(170, 62, 22), Shade = rgb(84, 20, 48), All = rgb(150, 70, 40), Field = rgb(255, 98, 26) },
	White = { Fog = rgb(120, 132, 196), Shade = rgb(48, 34, 112), All = rgb(84, 88, 128), Field = rgb(150, 168, 255) },
	Gold = { Fog = rgb(176, 118, 34), Shade = rgb(84, 30, 86), All = rgb(140, 104, 62), Field = rgb(255, 176, 40) },
	Violet = { Fog = rgb(172, 52, 186), Shade = rgb(80, 22, 98), All = rgb(48, 44, 60), Field = rgb(222, 70, 236) },
}
function giantScenes.Resolve(value: any): any
	if type(value) ~= "table" then return value end
	local airs: { [string]: Color3 } = (AIRS :: any)[giantScenes.LIGHT.Rays] or AIRS.Fire
	return value.Over:Lerp(airs[value.Kind], value.Share)
end

-- The kits' light in his colour; the steam that closes over him.
local HUE, STEAM = rgb(196, 96, 255), rgb(112, 130, 164)
-- The cave, as the Red Queen's entrance has it: a cold haze lit from behind, him black before it; and what burns in him runs out into it.
local COOL = rgb(130, 185, 235)
local RISE_CAVE: TPlaceLight = {
	Keys = {
		Lighting = {
			Ambient = {
				{ 0, rgb(34, 40, 74) },
				{ 2.3, rgb(28, 33, 62) },
				{ 2.45, rgb(44, 42, 66) },
				{ 4, rgb(25, 30, 56) },
				{ 4.15, rgb(44, 40, 62) },
				{ 5.45, rgb(28, 33, 62) },
				{ 6.8, rgb(15, 18, 37) },
				{ 7.7, rgb(9, 11, 24) },
				{ 7.95, rgb(48, 36, 44) },
				{ 8.3, rgb(32, 33, 54) },
				{ 9.02, rgb(17, 17, 32) },
				{ 9.31, rgb(15, 13, 28) },
				{ 9.41, his("All", 0.9, rgb(40, 46, 84)) },
				{ 12.1, his("All", 0.85, rgb(30, 34, 62)) },
				{ 12.55, rgb(36, 41, 74) },
				{ 13.3, rgb(44, 50, 90) },
				{ 16.5, rgb(40, 46, 84) },
			},
			OutdoorAmbient = "Ambient" :: any,
			Brightness = {
				{ 0, 0.3 },
				{ 6.8, 0.08 },
				{ 7.8, 0.08 },
				{ 9.02, 0.02 },
				{ 9.31, 0.02 },
				{ 9.41, 0.2 },
				{ 12.36, 0.2 },
				{ 13.3, 0.3 },
			},
			ExposureCompensation = {
				{ 0, 0.1 },
				{ 7.7, 0.06 },
				{ 8.1, 0.12 },
				{ 9.02, 0.02 },
				{ 9.31, 0.02 },
				{ 9.41, 0.1 },
				{ 12.36, 0.1 },
				{ 13.3, 0.12 },
			},
		},
		Atmosphere = {
			Density = {
				{ 0, 0.36 },
				{ 2.3, 0.36 },
				{ 2.6, 0.42 },
				{ 4, 0.38 },
				{ 4.3, 0.44 },
				{ 5.7, 0.4 },
				{ 6.8, 0.42 },
				{ 7.7, 0.36 },
				{ 9.02, 0.44 },
				{ 9.31, 0.44 },
				{ 9.41, 0.5 },
				{ 12.1, 0.38 },
				{ 13.3, 0.3 },
			},
			Color = {
				{ 0, rgb(38, 60, 100) },
				{ 2.3, rgb(32, 52, 88) },
				{ 2.45, rgb(48, 56, 84) },
				{ 4, rgb(28, 46, 80) },
				{ 4.15, rgb(50, 52, 78) },
				{ 5.45, rgb(36, 58, 98) },
				{ 6.8, rgb(42, 66, 108) },
				{ 7.7, rgb(13, 20, 38) },
				{ 8, rgb(98, 50, 36) },
				{ 8.35, rgb(46, 52, 80) },
				{ 9.02, rgb(17, 17, 36) },
				{ 9.31, rgb(22, 14, 34) },
				{ 9.41, his("Fog", 1, rgb(0, 0, 0)) },
				{ 12.1, his("Fog", 0.85, rgb(24, 34, 64)) },
				{ 12.55, his("Fog", 0.3, rgb(30, 42, 78)) },
				{ 13.3, rgb(32, 46, 88) },
				{ 16.5, rgb(26, 38, 76) },
			},
			Decay = {
				{ 0, rgb(14, 24, 48) },
				{ 6.8, rgb(12, 22, 48) },
				{ 7.7, rgb(5, 7, 17) },
				{ 8, rgb(46, 22, 18) },
				{ 9.02, rgb(3, 4, 9) },
				{ 9.31, rgb(3, 4, 9) },
				{ 9.41, his("Shade", 1, rgb(0, 0, 0)) },
				{ 12.55, his("Shade", 0.3, rgb(12, 18, 38)) },
				{ 13.3, rgb(12, 17, 38) },
			},
			Haze = { { 0, 1.6 }, { 6.8, 2 }, { 7.7, 1.2 }, { 9.02, 1.4 }, { 9.41, 2 }, { 12.36, 1.8 }, { 13.3, 1.2 } },
		},
	},
	Glows = {
		{
			At = V(0, 30, -30),
			Wide = 130,
			Long = 110,
			Color = COOL,
			Bright = {
				{ 0, 0.5 },
				{ 2.3, 0.44 },
				{ 2.5, 0.28 },
				{ 4, 0.42 },
				{ 4.2, 0.26 },
				{ 5.52, 0.6 },
				{ 6.1, 0.95 },
				{ 6.9, 1 },
				{ 7.7, 0.1 },
				{ 8, 0.22 },
				{ 8.35, 0.4 },
				{ 9.02, 0.02 },
				{ 9.31, 0.02 },
				{ 9.41, 0.12 },
				{ 12.1, 0.16 },
				{ 12.55, 0.34 },
				{ 13.3, 0.55 },
				{ 16.5, 0.48 },
			},
		},
		-- Nearer, small: what his outline stands on.
		{
			At = V(0, 14, -17),
			Wide = 74,
			Long = 56,
			Color = rgb(165, 212, 245),
			Bright = {
				{ 0, 0.2 },
				{ 5.52, 0.3 },
				{ 6.1, 0.75 },
				{ 6.9, 0.9 },
				{ 7.65, 0.04 },
				{ 8.1, 0.06 },
				{ 9.02, 0 },
				{ 12.36, 0.02 },
				{ 13.3, 0.26 },
				{ 16.5, 0.24 },
			},
		},
		-- His Heart's, warm; and the roar's, his.
		{
			At = V(0, 34, -21),
			Wide = 120,
			Long = 80,
			Color = rgb(255, 120, 50),
			Bright = {
				{ 7.8, 0 },
				{ 7.96, 0.8 },
				{ 9.02, 0.7 },
				{ 9.31, 0.5 },
				{ 9.5, 0 },
			},
		},
		{
			At = V(0, 38, -10),
			Wide = 290,
			Long = 150,
			Color = his("Field", 1, rgb(0, 0, 0)),
			Bright = {
				{ 9.31, 0 },
				{ 9.41, 1 },
				{ 12.1, 0.85 },
				{ 12.4, 0.6 },
				{ 13.3, 0.12 },
				{ 14.5, 0.06 },
			},
		}, -- And over him, before the roof: the roar's is no wall that ends under the rocks.
		{
			At = V(0, 74, 6),
			Wide = 260,
			Long = 84,
			Color = his("Field", 1, rgb(0, 0, 0)),
			Bright = {
				{ 9.31, 0 },
				{ 9.41, 1 },
				{ 12.1, 0.85 },
				{ 12.4, 0.6 },
				{ 13.3, 0.12 },
				{ 14.5, 0.06 },
			},
		},
	},
}

-- The dig, at its last light: the sun low behind all of it, his fog red till his own takes it.
local RISE_DIG: TPlaceLight = {
	Keys = {
		Lighting = {
			ClockTime = { { 0, 6.32 }, { 6.5, 6.26 }, { 9.31, 6.12 }, { 9.41, 6.18 }, { 13.3, 6.24 }, { 16.8, 6.28 } },
			Ambient = {
				{ 0, rgb(78, 54, 78) },
				{ 2.3, rgb(68, 48, 72) },
				{ 2.45, rgb(98, 62, 72) },
				{ 4, rgb(64, 46, 70) },
				{ 4.15, rgb(98, 62, 70) },
				{ 5.45, rgb(66, 48, 72) },
				{ 6.8, rgb(46, 34, 54) },
				{ 7.7, rgb(24, 18, 32) },
				{ 7.95, rgb(94, 62, 66) },
				{ 8.3, rgb(74, 52, 72) },
				{ 9.02, rgb(36, 26, 42) },
				{ 9.31, rgb(32, 22, 40) },
				{ 9.41, his("All", 0.7, rgb(96, 68, 96)) },
				{ 12.55, rgb(76, 54, 80) },
				{ 13.3, rgb(86, 60, 86) },
			},
			OutdoorAmbient = "Ambient" :: any,
			Brightness = {
				{ 0, 1.5 },
				{ 6.5, 1.2 },
				{ 7.7, 0.4 },
				{ 8, 1.1 },
				{ 9.02, 0.3 },
				{ 9.31, 0.3 },
				{ 9.41, 1.2 },
				{ 13.3, 1.5 },
			},
			ExposureCompensation = {
				{ 0, 0.02 },
				{ 6.5, 0 },
				{ 7.7, -0.25 },
				{ 7.95, 0.02 },
				{ 9.02, -0.32 },
				{ 9.31, -0.32 },
				{ 9.41, 0.06 },
				{ 13.3, 0.04 },
			},
		},
		Atmosphere = {
			Density = {
				{ 0, 0.42 },
				{ 2.6, 0.46 },
				{ 6.5, 0.44 },
				{ 9.31, 0.44 },
				{ 9.41, 0.5 },
				{ 12.1, 0.44 },
				{ 13.3, 0.4 },
			},
			Color = {
				{ 0, rgb(118, 40, 38) },
				{ 2.3, rgb(104, 34, 36) },
				{ 2.45, rgb(142, 54, 42) },
				{ 4, rgb(100, 34, 38) },
				{ 4.15, rgb(142, 54, 42) },
				{ 5.45, rgb(116, 42, 48) },
				{ 6.8, rgb(110, 42, 54) },
				{ 7.7, rgb(36, 15, 26) },
				{ 8, rgb(142, 60, 38) },
				{ 8.35, rgb(100, 40, 48) },
				{ 9.02, rgb(48, 20, 30) },
				{ 9.31, rgb(42, 17, 30) },
				{ 9.41, his("Fog", 0.95, rgb(120, 40, 60)) },
				{ 12.1, his("Fog", 0.85, rgb(90, 34, 52)) },
				{ 13.3, rgb(108, 40, 50) },
			},
			Decay = {
				{ 0, rgb(66, 18, 28) },
				{ 6.8, rgb(58, 20, 34) },
				{ 7.7, rgb(18, 7, 14) },
				{ 8, rgb(74, 28, 24) },
				{ 9.02, rgb(12, 5, 10) },
				{ 9.31, rgb(12, 5, 10) },
				{ 9.41, his("Shade", 1, rgb(0, 0, 0)) },
				{ 12.1, his("Shade", 0.85, rgb(50, 18, 32)) },
				{ 13.3, rgb(58, 18, 30) },
			},
			Glare = {
				{ 0, 0.5 },
				{ 6.8, 0.4 },
				{ 7.7, 0.05 },
				{ 8, 0.4 },
				{ 9.02, 0 },
				{ 9.41, 0.3 },
				{ 13.3, 0.5 },
			},
		},
		SunRays = { Intensity = { { 0, 0.1 }, { 6.8, 0.08 }, { 7.7, 0 }, { 9.31, 0 }, { 13.3, 0.08 } } },
	},
	Glows = {
		{
			At = V(0, 26, -30),
			Wide = 130,
			Long = 90,
			Color = rgb(255, 118, 56),
			Bright = {
				{ 0, 0.2 },
				{ 5.52, 0.28 },
				{ 6.2, 0.6 },
				{ 6.9, 0.62 },
				{ 7.7, 0.04 },
				{ 8, 0.3 },
				{ 9.02, 0 },
				{ 12.55, 0.12 },
				{ 13.3, 0.36 },
			},
		},
		RISE_CAVE.Glows[3],
		RISE_CAVE.Glows[4],
		RISE_CAVE.Glows[5],
	},
}

-- His beats, his light and his one slow roar; the lens is his body's.
local function entrance(shots: { { TKey } }): TScene
	return {
		Seconds = 16.8,
		-- As he breaks out over the lens. The roar has none: he is slow himself.
		Slow = {
			{ At = 5.72, Scale = 0.42, In = 0.05, Hold = 0.35, Out = 0.3 },
		},
		Shots = shots,
		Glide = 1.2,
		Light = { SpiderCave = RISE_CAVE, FossilDig = RISE_DIG } :: any,
		Blink = { { 7.02, 0 }, { 7.1, 1 }, { 7.15, 1 }, { 7.17, 0.5 }, { 7.32, 1 }, { 7.66, 1 }, { 7.84, 0 } },
		-- What he gathers he takes from the lava's light too, and gives it back with the blow.
		Dims = { { 8.15, 0.45, 0.8 }, { 9.35, 1.25, 0.03 }, { 9.7, 1, 0.8 } },
		White = {
			{ 5.63, 0 },
			{ 5.65, 0.5 },
			{ 5.7, 0.16 },
			{ 5.78, 0 },
			{ 9.34, 0 },
			{ 9.37, 0.26 },
			{ 9.52, 0 },
			{ 12.34, 0 },
			{ 12.37, 0.2 },
			{ 12.48, 0 },
		},
		Broken = { { 2.3, 2.9 }, { 4, 4.6 }, { 9.35, 12.9 } },
		Effects = effects({
			{ T = 1.23, Kind = "Dust", At = V(6, 1, 12), Box = V(12, 1, 8), Count = 5, Scale = 0.8, Life = 0.9 },
			-- His hand and his club: a wave over the floor, and dust to both sides.
			{ T = 2.36, Kind = "Slam", At = V(9.5, 0.5, 14), Size = 0.6, Color = HUE },
			{ T = 2.36, Kind = "Wave", At = V(9.5, 0.5, 13), Reach = 9, Speed = 62, Size = 1.2, Color = HUE },
			{ T = 2.38, Kind = "Dust", At = V(17, 1.2, 14), Box = V(7, 1.5, 10), Count = 10, Scale = 1.1, Life = 1.1 },
			{ T = 4.06, Kind = "Slam", At = V(-17, 0.5, 8), Size = 0.65, Color = HUE },
			{ T = 4.06, Kind = "Wave", At = V(-17, 0.5, 8), Reach = 9, Speed = 62, Size = 1.4, Color = HUE },
			{ T = 4.08, Kind = "Dust", At = V(-18, 1.2, 14), Box = V(7, 1.5, 10), Count = 12, Scale = 1.2, Life = 1.1 },
			-- Out, and the steam closes over him: his eyes light in it, and it opens on his face.
			{ T = 5.65, Kind = "Rise", At = V(0, 0.5, 6), Color = HUE },
			{ T = 5.65, Kind = "Launch", At = V(0, 7, 6), Size = 2, Color = HUE },
			{ T = 5.67, Kind = "Wave", At = V(0, 0.5, 4), Reach = 70, Speed = 66, Size = 1.6, Color = HUE },
			{
				T = 6.05,
				Kind = "Dust",
				At = V(-14, 5, 17),
				Box = V(9, 7, 4),
				Count = 8,
				Scale = 1.7,
				Life = 1,
				Tint = STEAM,
			},
			{
				T = 6.07,
				Kind = "Dust",
				At = V(15, 5, 17),
				Box = V(9, 7, 4),
				Count = 8,
				Scale = 1.7,
				Life = 1,
				Tint = STEAM,
			},
			{
				T = 6.32,
				Kind = "Dust",
				At = V(0, 5, 21),
				Box = V(16, 5, 3),
				Count = 6,
				Scale = 1.6,
				Life = 1.1,
				Tint = STEAM,
			},
			{
				T = 6.55,
				Kind = "Dust",
				At = V(-12, 9, 17),
				Box = V(6, 6, 3),
				Count = 4,
				Scale = 1.4,
				Life = 1,
				Tint = STEAM,
			},
			-- Both hands on the edge at once, and the floor breaks under them: the widest dust of the scene, out to both sides and never up before his face.
			{ T = 9.35, Kind = "Slam", At = V(14, 0.5, 14), Size = 1, Color = HUE },
			{ T = 9.35, Kind = "Slam", At = V(-15, 0.5, 15), Size = 1, Color = HUE },
			{ T = 9.36, Kind = "Footfall", At = V(12.8, 0.5, 14.2), Size = 2.2, Color = HUE },
			{ T = 9.36, Kind = "Footfall", At = V(-14, 0.5, 16.4), Size = 2.2, Color = HUE },
			{ T = 9.36, Kind = "Wave", At = V(0, 0.5, 8), Reach = 70, Speed = 58, Size = 1.9, Color = HUE },
			{ T = 9.37, Kind = "Dust", At = V(24, 1.4, 14), Box = V(9, 2, 14), Count = 20, Scale = 1.6, Life = 1.7 },
			{ T = 9.37, Kind = "Dust", At = V(-26, 1.4, 14), Box = V(9, 2, 14), Count = 20, Scale = 1.6, Life = 1.7 },
			-- The place answers twice more: as his voice starts, and to his weight.
			-- (Not the T-Rex's floor ring, "Roar": its dust rolls out over a lens this low and hides him.)
			{ T = 9.4, Kind = "Wave", At = V(0, 0.5, 4), Reach = 9, Speed = 62, Size = 1.2, Color = HUE },
			{ T = 12.36, Kind = "Slam", At = V(16, 0.5, 10), Size = 0.7, Color = HUE },
			{ T = 12.36, Kind = "Slam", At = V(-17, 0.5, 10), Size = 0.7, Color = HUE },
			{ T = 12.36, Kind = "Wave", At = V(0, 0.5, 6), Reach = 20, Speed = 62, Size = 1.6, Color = HUE },
			{ T = 12.36, Kind = "Footfall", At = V(16, 0.5, 11), Size = 1.6, Color = HUE },
			{ T = 12.37, Kind = "Footfall", At = V(-17, 0.5, 11), Size = 1.6, Color = HUE },
			{ T = 12.39, Kind = "Dust", At = V(23, 1.3, 11), Box = V(8, 1.6, 12), Count = 14, Scale = 1.3, Life = 1.3 },
			{
				T = 12.41,
				Kind = "Dust",
				At = V(-24, 1.3, 11),
				Box = V(8, 1.6, 12),
				Count = 14,
				Scale = 1.3,
				Life = 1.3,
			},
			-- One breath under his name, out of his jaws, down and away.
			{ T = 13.95, Kind = "Snort", At = V(1.3, 17.2, 17), Along = V(0.35, -0.5, 1), Color = HUE },
			{ T = 13.95, Kind = "Snort", At = V(-1.3, 17.2, 17), Along = V(-0.35, -0.5, 1), Color = HUE },
		}),
		Chunks = {
			chunks(2.36, V(12, 0.5, 8), V(7, 1, 6), V(0.4, 1, -0.2), 0.75, { 14, 30 }, { 0.5, 1 }, 16, "Crust"),
			chunks(4.06, V(-12.5, 0.5, 8), V(7, 1, 6), V(-0.4, 1, -0.2), 0.75, { 14, 32 }, { 0.5, 1.1 }, 18, "Crust"),
			-- Past the lens, on both sides of it.
			chunks(5.65, V(-6, 3, 9), V(8, 4, 5), V(-0.5, 0.62, 1), 0.4, { 30, 48 }, { 0.6, 2.3 }, 20, "Crust"),
			chunks(5.65, V(6, 3, 9), V(8, 4, 5), V(0.5, 0.62, 1), 0.4, { 30, 48 }, { 0.6, 2.3 }, 20, "Crust"),
			chunks(5.65, V(0, 4, 2), V(20, 4, 10), V(0, 1, -0.1), 0.6, { 26, 44 }, { 0.6, 1.8 }, 22, "Rock"),
			-- The floor under his hands, thrown out past the lens on both sides of it, and up.
			chunks(9.35, V(13, 0.5, 14), V(9, 1, 7), V(0.7, 0.8, 0.5), 0.55, { 26, 46 }, { 0.7, 2.6 }, 26, "Crust"),
			chunks(9.35, V(-14, 0.5, 16), V(9, 1, 7), V(-0.7, 0.8, 0.5), 0.55, { 26, 46 }, { 0.7, 2.6 }, 26, "Crust"),
			chunks(9.35, V(0, 1, 4), V(30, 2, 10), V(0, 1, 0), 0.6, { 24, 44 }, { 0.5, 1.6 }, 22, "Rock"),
			-- Loose off his back as his voice starts; and out of the crust under his hands.
			chunks(9.41, V(0, 23, -5), V(18, 5, 6), V(0, 1, -0.1), 0.7, { 10, 22 }, { 0.4, 1.2 }, 12, "Rock"),
			chunks(12.36, V(16, 0.5, 10), V(7, 1, 6), V(0.5, 1, 0), 0.6, { 14, 30 }, { 0.5, 1.5 }, 15, "Crust"),
			chunks(12.36, V(-17, 0.5, 10), V(7, 1, 6), V(-0.5, 1, 0), 0.6, { 14, 30 }, { 0.5, 1.5 }, 15, "Crust"),
		},
		-- A blow each, and still between them: what is seen is him.
		Jolts = {
			{ 1.23, 0.4 },
			{ 2.36, 1.2 },
			{ 4.06, 1.3 },
			{ 5.65, 1.8 },
			-- Both his hands, and his voice out of the same blow: the hardest there is in it. It goes through the floor for as long as it lasts (Sway).
			{ 9.35, 8 },
			{ 10, 0.2 },
			{ 10.65, 0.2 },
			{ 11.3, 0.2 },
			-- His weight comes down on his hands.
			{ 12.36, 7.4 },
		},
		-- From here on none of the squad stands by the lens.
		Alone = 8.4,
		Sway = { { 9.4, 0 }, { 9.65, 1 }, { 11.4, 0.85 }, { 12.1, 0 } },
		Handheld = {
			{ 0, 0.05 },
			{ 2.4, 0.09 },
			{ 5.6, 0.12 },
			{ 7, 0.03 },
			{ 7.8, 0.04 },
			{ 12.36, 0.04 },
		},
		-- Dark and cold until he is out; then only what burns in him is warm.
		Saturation = {
			{ 0, -0.25 },
			{ 5.6, -0.2 },
			{ 5.8, 0 },
			{ 6.8, -0.25 },
			{ 7.8, -0.15 },
			{ 8, 0.08 },
			{ 9.02, -0.3 },
			{ 9.41, 0.16 },
			{ 12.36, 0.1 },
			{ 13.5, 0 },
		},
		Contrast = { { 0, 0.16 }, { 6.9, 0.22 }, { 9.02, 0.26 }, { 9.41, 0.3 }, { 12.6, 0.14 } },
		Brightness = {
			{ 0, 0 },
			{ 5.6, 0 },
			{ 6.8, -0.05 },
			{ 7.8, -0.04 },
			{ 8, 0 },
			{ 8.2, 0 },
			{ 9.02, -0.12 },
			{ 9.31, -0.14 },
			{ 9.41, 0.1 },
			{ 9.55, 0 },
		},
		Tint = {
			{ 0, rgb(206, 214, 244) },
			{ 7, rgb(196, 202, 240) },
			{ 8, rgb(244, 230, 236) },
			{ 9.02, rgb(200, 204, 236) },
			{ 9.41, rgb(246, 214, 255) },
			{ 12.1, rgb(240, 212, 255) },
			{ 13.3, rgb(242, 234, 246) },
		},
		Lamps = {
			-- Cold, over the lens: what his hand and his club are, before anything of his is lit.
			{
				Offset = V(-2, 15, 31),
				Color = COLD,
				Range = 40,
				Lit = {
					{ 0, 0.5 },
					{ 1.2, 0.9 },
					{ 5.45, 0.9 },
					{ 6.6, 0.35 },
					{ 7.8, 0.3 },
					{ 8.7, 0.8 },
					{ 9.35, 0.5 },
					{ 9.5, 0 },
				},
			},
			-- The lava's own on them from below.
			{
				Offset = V(0, 1.5, 15),
				Color = EMBER,
				Range = 20,
				Lit = { { 1.2, 0 }, { 1.6, 0.6 }, { 5.45, 0.5 }, { 6.6, 0 } },
			},
			-- On his back and shoulders, from behind: his outline while his face is dark.
			{
				Offset = V(-14, 34, -16),
				Color = COLD,
				Range = 46,
				Lit = { { 5.52, 0 }, { 6, 1 }, { 9.02, 0.8 }, { 9.31, 0.6 }, { 9.55, 0.9 }, { 13.9, 0.6 } },
			},
			-- His Heart on his chest, his jaw and his arms, from below.
			{
				Bone = "Heart",
				Offset = V(0, -6, 8),
				Color = EMBER,
				Range = 26,
				Lit = {
					{ 7.78, 0 },
					{ 7.86, 1.2 },
					{ 8.2, 0.6 },
					{ 9.02, 1.5 },
					{ 9.31, 1.9 },
					{ 9.41, 0.8 },
					{ 12.1, 0.34 },
					{ 13.9, 0.26 },
				},
			},
			-- A little of his eyes on his own brow.
			{
				Bone = "Head",
				Offset = V(0, 2, 7),
				Color = VIOLET,
				Range = 13,
				Lit = {
					{ 7.1, 0 },
					{ 7.2, 1 },
					{ 7.8, 0.5 },
					{ 9.31, 0.4 },
					{ 9.55, 0.15 },
					{ 13.9, 0.15 },
				},
			},
			-- What gathers in his jaws, on his teeth and brow; and his crystals over him, brighter with it.
			{
				Bone = "Head",
				Offset = V(0, -4, 9),
				Color = EMBER,
				Range = 20,
				Lit = { { 8.25, 0 }, { 9.02, 1.1 }, { 9.33, 2 }, { 9.5, 0 } },
			},
			{
				Offset = V(0, 37, 24),
				Color = VIOLET,
				Range = 50,
				Lit = { { 8.3, 0 }, { 8.85, 1 }, { 9.2, 1.5 }, { 9.33, 0.7 }, { 9.38, 0 } },
			},
			-- For his name: a soft near white from the side the lens goes to.
			{
				Offset = V(26, 22, 36),
				Color = rgb(236, 232, 255),
				Range = 58,
				Lit = { { 12.55, 0 }, { 13.3, 0.3 }, { 16, 0.3 } },
			},
		},
		TitleAt = 13.1,
	}
end

-- One move, no cut: down in the gap between his hands, and he comes over it; he bends over us as his eyes light, so the lens is where they look. Then it goes
-- back as his arms go up, takes the blow on the floor before it, and all but stands still: he hangs on his fists out of the light, fills, and rises in the
-- middle of it to the top of his voice.
local function overHim(): { { TKey } }
	return {
		{
			key(0, V(-1, 3.4, 28), V(1, 0, 4), 56),
			-- Off to its side and low: the fingers are seen coming down, and what they break.
			key(1.2, V(0.4, 2.8, 26.6), V(4, 1.8, 7), 54),
			key(1.9, V(-1.2, 2.4, 26.2), V(7, 6.4, 10), 56),
			key(2.36, V(-1.6, 2.3, 26), V(7.6, 3.6, 12), 52),
			key(2.8, V(-1.8, 2.4, 25.8), V(7, 3.6, 11), 53),
			key(3.3, V(-2.2, 2.7, 25), V(-1.4, 5, 9), 57),
			key(3.7, V(-2.8, 3, 24), V(-8, 6.4, 9.6), 60),
			key(4.06, V(-3, 3.2, 23.4), V(-9.5, 4.5, 13.5), 62),
			key(4.34, V(-2.9, 3.1, 24.6), V(-7.5, 4.2, 11.5), 62),
			-- Back over the crust while he hauls, till one of the squad stands small at the picture's edge.
			beside(5.22, V(-1.5, 3.6, 37), V(0, 4.5, 5), 60, V(8, 2.7, 9)),
			-- And in between the platforms, low, as he comes up through the top of the picture.
			key(5.65, V(0.2, 2.8, 33), V(0.6, 8, 8), 62),
			key(6.05, V(0.4, 2.7, 28.6), V(0.8, 12, 9), 64),
			key(6.55, V(1.2, 3, 26.8), V(1.6, 15, 12.6), 62),
			-- His eyes stand at four to five tenths of the picture from here on, his crown under the top bar.
			key(7.1, V(2.2, 3.4, 26.6), V(2.3, 13, 16.3), 55),
			key(7.5, V(3, 3.6, 26.4), V(2.4, 13.2, 15.9), 47),
			key(7.9, V(2.4, 4, 27.6), V(1.8, 17.4, 12.3), 60),
			key(8.15, V(2.1, 4.4, 30), V(0.8, 18.4, 10.9), 62),
			key(8.4, V(1.6, 5.4, 34), V(0.2, 18.4, 11), 68),
			key(8.7, V(1.1, 6.2, 34.4), V(0, 19.8, 9), 69),
			key(9.03, V(0.8, 6.6, 34.2), V(0.2, 21, 7), 69),
			key(9.2, V(0.7, 6.8, 35), V(0.2, 20.2, 8), 70),
			-- The blow, and his face is in it with his voice.
			key(9.35, V(0.7, 7, 37.6), V(0.2, 15.5, 13), 71),
			key(9.52, V(0.6, 7, 39), V(0, 12.5, 16), 70),
			key(9.8, V(0.5, 7.6, 38.6), V(0, 16, 14), 67),
			key(10.4, V(0.4, 8.4, 37.6), V(-0.1, 22.8, 12.1), 63),
			key(11.2, V(0.4, 8.4, 37.4), V(-0.2, 22.3, 13.9), 63),
			key(12, V(0.4, 8.4, 37.4), V(-0.0, 21.4, 16.2), 63),
			key(12.36, V(0.4, 8.4, 37.8), V(0.0, 18.5, 19.0), 65),
			key(12.7, V(0.3, 8.6, 39.4), V(0.0, 12.8, 21.6), 68),
			-- And up to his name, round to his side.
			key(13.2, V(-1.5, 9.2, 42.4), V(0.0, 13.9, 19.6), 66),
			turns(13.8, V(-6, 9.4, 44), V(0.3, 18.4, 15.6), 61),
			turns(14.7, V(-12.6, 10, 45), V(0.7, 17.6, 14.8), 59),
			turns(16.7, V(-14.4, 10.4, 46.5), V(-1.3, 16.4, 14.1), 58),
		},
	}
end

-- By name (TEnemyBossIntro.Scene). His hands stay on the floor all through it: his arms carry him, or he would sink.
giantScenes.Rise = {
	CrystalA = entrance(overHim()),
	Molten = giantSceneMolten.Rise,
	Shattered = giantSceneShattered.Rise,
	Core = giantSceneCore.Rise,
} :: { [string]: TScene }

-- ============================== He dies ==============================

-- Seconds after his blow that the first of them gives, and the rest.
giantScenes.BREAKS = { 0.2, 0.45 }

local BLAZES = { { 4.59, 0 }, { 4.62, 2.3 }, { 4.95, 2 }, { 5.4, 0.9 }, { 6.2, 0.15 }, { 6.6, 0 } }

-- And as he dies: each burst lights the fog further and leaves it lower; it goes out from the far walls to him; all of it is his; cold and quiet; and the lanterns.
local LANTERN = rgb(40, 38, 46)
local FALL_CAVE: TPlaceLight = {
	Keys = {
		Lighting = {
			Ambient = {
				{ 0, rgb(28, 32, 58) },
				{ 0.98, rgb(24, 27, 50) },
				{ 1.03, his("All", 0.35, rgb(30, 32, 52)) },
				{ 1.45, rgb(20, 23, 42) },
				{ 1.68, rgb(20, 23, 42) },
				{ 1.73, his("All", 0.48, rgb(28, 30, 48)) },
				{ 2.15, rgb(17, 19, 35) },
				{ 2.28, rgb(17, 19, 35) },
				{ 2.33, his("All", 0.6, rgb(26, 27, 42)) },
				{ 2.7, rgb(14, 15, 28) },
				{ 2.78, rgb(14, 15, 28) },
				{ 2.83, his("All", 0.75, rgb(24, 24, 36)) },
				{ 3.3, rgb(12, 13, 24) },
				{ 4.15, rgb(2, 2, 4) },
				{ 4.58, rgb(2, 2, 4) },
				{ 4.61, his("All", 1, rgb(0, 0, 0)) },
				{ 4.98, his("All", 0.95, rgb(20, 20, 30)) },
				{ 5.4, his("All", 0.45, rgb(20, 22, 36)) },
				{ 6.2, his("All", 0.12, rgb(16, 19, 36)) },
				{ 6.6, rgb(24, 28, 52) },
				{ 8.45, rgb(20, 24, 46) },
				{ 9.05, rgb(13, 16, 33) },
				{ 10.05, rgb(10, 12, 27) },
				{ 13, rgb(10, 12, 26) },
				{ 13.75, LANTERN },
				{ 15.6, LANTERN },
				{ 16.3, rgb(56, 40, 84) },
				{ 17.3, LANTERN },
			},
			OutdoorAmbient = "Ambient" :: any,
			Brightness = { { 0, 0.2 }, { 4.15, 0 }, { 4.6, 0.1 }, { 6.6, 0.06 }, { 13, 0.06 }, { 13.75, 0.34 } },
			ExposureCompensation = { { 0, 0.1 }, { 4.6, 0.2 }, { 5.4, 0.12 }, { 13, 0.1 }, { 13.75, 0.2 } },
		},
		Atmosphere = {
			Density = {
				{ 0, 0.38 },
				{ 3.2, 0.38 },
				{ 4.15, 0.5 },
				{ 4.58, 0.5 },
				{ 4.61, 0.58 },
				{ 6.6, 0.36 },
				{ 8.45, 0.27 },
				{ 10.05, 0.2 },
				{ 13, 0.2 },
				{ 13.75, 0.26 },
			},
			Color = {
				{ 0, rgb(28, 42, 74) },
				{ 0.98, rgb(24, 37, 66) },
				{ 1.03, his("Fog", 0.42, rgb(30, 40, 62)) },
				{ 1.45, rgb(20, 31, 57) },
				{ 1.68, rgb(20, 31, 57) },
				{ 1.73, his("Fog", 0.58, rgb(28, 36, 56)) },
				{ 2.15, rgb(17, 26, 48) },
				{ 2.28, rgb(17, 26, 48) },
				{ 2.33, his("Fog", 0.74, rgb(24, 30, 48)) },
				{ 2.7, rgb(14, 21, 39) },
				{ 2.78, rgb(14, 21, 39) },
				{ 2.83, his("Fog", 0.9, rgb(20, 24, 40)) },
				{ 3.3, his("Fog", 0.12, rgb(12, 17, 32)) },
				{ 3.8, rgb(4, 6, 12) },
				{ 4.15, rgb(0, 0, 0) },
				{ 4.58, rgb(0, 0, 0) },
				{ 4.61, his("Fog", 1, rgb(0, 0, 0)) },
				{ 4.98, his("Fog", 1, rgb(0, 0, 0)) },
				{ 5.4, his("Fog", 0.62, rgb(14, 20, 36)) },
				{ 6.2, his("Fog", 0.2, rgb(20, 31, 58)) },
				{ 6.6, rgb(26, 40, 72) },
				{ 8.45, rgb(30, 46, 82) },
				{ 9.05, rgb(22, 35, 64) },
				{ 10.05, rgb(19, 29, 54) },
				{ 13, rgb(18, 27, 48) },
				{ 13.75, rgb(64, 52, 46) },
				{ 15.6, rgb(64, 52, 46) },
				{ 16.3, rgb(66, 42, 108) },
				{ 17.3, rgb(64, 52, 46) },
			},
			Decay = {
				{ 0, rgb(10, 16, 32) },
				{ 2.8, rgb(6, 9, 18) },
				{ 2.83, his("Shade", 0.6, rgb(8, 10, 18)) },
				{ 3.3, rgb(5, 7, 14) },
				{ 4.15, rgb(0, 0, 0) },
				{ 4.58, rgb(0, 0, 0) },
				{ 4.61, his("Shade", 1, rgb(0, 0, 0)) },
				{ 5.4, his("Shade", 0.5, rgb(6, 9, 18)) },
				{ 6.6, rgb(8, 13, 28) },
				{ 10.05, rgb(5, 8, 17) },
				{ 13, rgb(5, 8, 16) },
				{ 13.75, rgb(30, 23, 22) },
			},
			Haze = { { 0, 1.4 }, { 4.15, 2.4 }, { 4.6, 1.8 }, { 6.6, 1.6 }, { 13, 1.4 }, { 13.75, 0.8 } },
		},
	},
	Glows = {
		{
			At = V(0, 26, -30),
			Wide = 130,
			Long = 100,
			Color = rgb(150, 190, 235),
			Bright = {
				{ 0, 0.55 },
				{ 1, 0.5 },
				{ 1.7, 0.42 },
				{ 2.3, 0.34 },
				{ 2.8, 0.26 },
				{ 3.3, 0.2 },
				{ 3.9, 0 },
				{ 5.4, 0 },
				{ 6.3, 0.3 },
				{ 6.9, 0.62 },
				{ 8.45, 0.7 },
				{ 9.05, 0.72 },
				{ 10.05, 0.74 },
				{ 12.9, 0.6 },
				{ 13.75, 0.1 },
			},
		},
		{
			At = V(0, 26, -21),
			Wide = 460,
			Long = 210,
			Color = his("Field", 1, rgb(0, 0, 0)),
			Bright = {
				{ 0.98, 0 },
				{ 1.03, 0.34 },
				{ 1.4, 0.04 },
				{ 1.68, 0.03 },
				{ 1.73, 0.48 },
				{ 2.1, 0.05 },
				{ 2.28, 0.04 },
				{ 2.33, 0.62 },
				{ 2.68, 0.06 },
				{ 2.78, 0.05 },
				{ 2.83, 0.8 },
				{ 3.3, 0.16 },
				{ 3.75, 0 },
				{ 4.58, 0 },
				{ 4.61, 1 },
				{ 4.98, 1 },
				{ 5.4, 0.62 },
				{ 6.2, 0.16 },
				{ 6.7, 0 },
			},
		},
		-- And to his left, where the lens turns to.
		{
			At = V(46, 26, -12),
			Wide = 330,
			Long = 210,
			Color = his("Field", 1, rgb(0, 0, 0)),
			Bright = { { 4.58, 0 }, { 4.61, 0.8 }, { 4.98, 0.8 }, { 5.4, 0.5 }, { 6.2, 0.12 }, { 6.7, 0 } },
		},
		-- Soft and low, behind his head as he lies over the edge.
		{
			At = V(0, 13, -8),
			Wide = 84,
			Long = 46,
			Color = rgb(150, 190, 235),
			Emission = 0.6,
			Bright = {
				{ 6.6, 0 },
				{ 7.2, 0.5 },
				{ 8.45, 0.58 },
				{ 9.05, 0.6 },
				{ 10.05, 0.55 },
				{ 12.8, 0.45 },
				{ 13.3, 0 },
			},
		},
		{
			At = V(0, 26, -32),
			Wide = 140,
			Long = 84,
			Color = rgb(255, 178, 92),
			Emission = 0.6,
			Bright = { { 13, 0 }, { 13.75, 0.5 }, { 15.6, 0.55 }, { 16.2, 0.14 }, { 16.7, 0.16 }, { 17.4, 0.55 } },
		},
		{
			At = V(0, 5, -3),
			Wide = 46,
			Long = 22,
			Color = DEEP,
			Bright = { { 15.6, 0 }, { 16.3, 0.5 }, { 17.3, 0 } },
		},
	},
}

-- On the dig his last dusk goes out with him, and the day comes back with the word (the Crystal T-Rex's own hours).
local DAY = rgb(112, 104, 116)
local FALL_DIG: TPlaceLight = {
	Keys = {
		Lighting = {
			ClockTime = {
				{ 0, 6.25 },
				{ 6.6, 6.22 },
				{ 8.45, 6.1 },
				{ 10.05, 5.93 },
				{ 12.9, 5.91 },
				{ 13.75, 7.5 },
				{ 15, 8.3 },
				{ 17.9, 8.67 },
			},
			Ambient = {
				{ 0, rgb(66, 50, 78) },
				{ 0.98, rgb(60, 46, 72) },
				{ 1.03, his("All", 0.35, rgb(92, 66, 92)) },
				{ 1.45, rgb(52, 40, 64) },
				{ 1.68, rgb(52, 40, 64) },
				{ 1.73, his("All", 0.4, rgb(92, 66, 92)) },
				{ 2.15, rgb(46, 35, 57) },
				{ 2.28, rgb(46, 35, 57) },
				{ 2.33, his("All", 0.5, rgb(92, 66, 92)) },
				{ 2.7, rgb(40, 30, 50) },
				{ 2.78, rgb(40, 30, 50) },
				{ 2.83, his("All", 0.6, rgb(92, 66, 92)) },
				{ 3.3, rgb(34, 26, 44) },
				{ 4.15, rgb(3, 2, 5) },
				{ 4.58, rgb(3, 2, 5) },
				{ 4.61, his("All", 0.7, rgb(120, 84, 120)) },
				{ 5.4, his("All", 0.4, rgb(66, 56, 88)) },
				{ 6.6, rgb(56, 54, 86) },
				{ 8.45, rgb(58, 58, 92) },
				{ 9.05, rgb(48, 48, 78) },
				{ 10.05, rgb(42, 43, 70) },
				{ 13, rgb(46, 46, 74) },
				{ 13.75, rgb(98, 88, 104) },
				{ 15, DAY },
				{ 15.6, DAY },
				{ 16.3, rgb(104, 78, 128) },
				{ 17.3, DAY },
			},
			OutdoorAmbient = "Ambient" :: any,
			Brightness = {
				{ 0, 1.4 },
				{ 3.2, 1.2 },
				{ 4.15, 0 },
				{ 4.58, 0 },
				{ 4.62, 1 },
				{ 6.6, 1 },
				{ 10.05, 0.85 },
				{ 13, 0.9 },
				{ 13.9, 2.5 },
				{ 15, 3 },
			},
			ExposureCompensation = {
				{ 0, 0.05 },
				{ 3.2, 0 },
				{ 4.15, -0.6 },
				{ 4.58, -0.6 },
				{ 4.61, 0.12 },
				{ 10.05, 0.18 },
				{ 13.9, 0.12 },
			},
		},
		Atmosphere = {
			Color = {
				{ 0, rgb(82, 40, 62) },
				{ 0.98, rgb(74, 36, 58) },
				{ 1.03, his("Fog", 0.42, rgb(96, 44, 66)) },
				{ 1.45, rgb(62, 31, 52) },
				{ 1.68, rgb(62, 31, 52) },
				{ 1.73, his("Fog", 0.58, rgb(96, 44, 66)) },
				{ 2.15, rgb(54, 27, 46) },
				{ 2.28, rgb(54, 27, 46) },
				{ 2.33, his("Fog", 0.74, rgb(96, 44, 66)) },
				{ 2.7, rgb(46, 23, 40) },
				{ 2.78, rgb(46, 23, 40) },
				{ 2.83, his("Fog", 0.9, rgb(96, 44, 66)) },
				{ 3.3, rgb(30, 15, 28) },
				{ 4.15, rgb(0, 0, 0) },
				{ 4.58, rgb(0, 0, 0) },
				{ 4.61, his("Fog", 1, rgb(0, 0, 0)) },
				{ 4.98, his("Fog", 1, rgb(0, 0, 0)) },
				{ 5.4, his("Fog", 0.6, rgb(48, 34, 58)) },
				{ 6.6, rgb(52, 38, 60) },
				{ 8.45, rgb(48, 38, 62) },
				{ 10.05, rgb(33, 28, 53) },
				{ 13, rgb(36, 31, 56) },
				{ 13.75, rgb(134, 128, 146) },
				{ 15, rgb(178, 188, 206) },
				{ 15.6, rgb(178, 188, 206) },
				{ 16.3, rgb(160, 134, 206) },
				{ 17.3, rgb(178, 188, 206) },
			},
			Decay = {
				{ 0, rgb(46, 24, 50) },
				{ 3.3, rgb(20, 11, 22) },
				{ 4.15, rgb(0, 0, 0) },
				{ 4.58, rgb(0, 0, 0) },
				{ 4.61, his("Shade", 1, rgb(0, 0, 0)) },
				{ 6.6, rgb(30, 24, 42) },
				{ 10.05, rgb(21, 18, 40) },
				{ 13, rgb(23, 20, 42) },
				{ 13.75, rgb(90, 86, 100) },
				{ 15, rgb(120, 118, 128) },
			},
			Haze = { { 0, 4 }, { 13, 4 }, { 13.75, 1.6 }, { 15, 1 } },
			Glare = { { 0, 0.5 }, { 4.15, 0 }, { 4.6, 0.3 }, { 10.05, 0 }, { 13, 0 }, { 15, 0.2 } },
		},
		SunRays = { Intensity = { { 0, 0.1 }, { 4.15, 0 }, { 13, 0 }, { 15, 0.1 } } },
	},
	Glows = { FALL_CAVE.Glows[2], FALL_CAVE.Glows[3], FALL_CAVE.Glows[4], FALL_CAVE.Glows[6] },
}

giantScenes.Fall = {
	Molten = giantSceneMolten.Fall,
	Shattered = giantSceneShattered.Fall,
	Core = giantSceneCore.Fall,
	Crystal = {
		Seconds = 17.9,
		-- The breath before it, dark; and all of him thrown open.
		Slow = {
			{ At = 4.3, Scale = 0.45, In = 0.04, Hold = 0.4, Out = 0.06 },
			{ At = 4.66, Scale = 0.26, In = 0.04, Hold = 1.25, Out = 0.5 },
		},
		Shots = {
			-- By the hand he holds over his Heart, nearer with every blow out of it; with air over him, for what of his light goes up behind him.
			{
				key(0, V(5, 4.4, 37), V(-0.4, 16, 8), 54),
				key(1, V(2, 4.2, 36.6), V(0, 18, 8), 62),
				key(1.7, V(-2.6, 4, 36), V(0.4, 18.2, 8), 63),
				key(2.3, V(-6.6, 4, 35.4), V(-0.6, 18.2, 8), 64),
				key(2.8, V(-9.2, 4.2, 34.8), V(0.2, 18, 9), 65),
				key(3.2, V(-8, 4.2, 34.6), V(0.8, 17.4, 7), 66),
				key(3.7, V(-3.6, 3.9, 34.4), V(1, 13.4, 11), 53),
				-- Before his face: both eyes, and nothing else, in the dark.
				key(4.15, V(0.2, 3.7, 33.8), V(0.5, 9.8, 16), 48),
				key(4.3, V(0.6, 3.6, 33.4), V(0.5, 9.4, 16), 47),
			},
			-- Whole, from low and near, as it opens him; and he comes down over the edge at us, his eyes on us.
			{
				key(4.44, V(-3.4, 3, 27.5), V(0, 14.5, 3), 80),
				key(5.4, V(-4.2, 3, 32), V(0, 17.5, 0), 86),
				-- Back and up as he comes over: the platforms he falls on lie under it, to both sides of him.
				key(6, V(-1.6, 8, 48), V(0, 12, 8), 76),
				key(6.6, V(0, 12.5, 57), V(0, 5, 22), 66),
				key(7.1, V(0.8, 12, 56), V(0, 4.4, 23), 62),
				key(7.5, V(1.4, 7, 47), V(0, 6, 23), 54),
				key(7.95, V(1.8, 3.6, 38.6), V(0, 6.8, 23), 48),
				key(9.05, V(2.2, 3.7, 36.8), V(-0.2, 6.4, 23), 44),
				key(9.6, V(3, 3.6, 38), V(1.6, 5.6, 21), 48),
				key(10.6, V(6, 3.4, 38), V(9, 4, 16), 54),
				key(11.2, V(8, 3.6, 33), V(9.4, 3.8, 10), 50),
				key(11.9, V(8.4, 4.4, 31.5), V(8, 1.4, 7), 52),
				key(12.9, V(5.4, 9.6, 38), V(1, 1.6, 2), 58),
				key(15.5, V(3.4, 12, 41), V(0, 1.4, 1), 58),
				key(17.9, V(2.4, 9.4, 33), V(0, 0.6, 1), 56),
			},
		},
		Jolts = {
			{ 0.05, 0.4 },
			{ 1, 1 },
			{ 1.7, 1.1 },
			{ 2.3, 1.2 },
			{ 2.8, 1.3 },
			-- All of him; he comes down, and what is under him gives.
			{ 4.6, 4.8 },
			{ 6.6, 2.4 },
			{ 7.05, 0.4 },
			{ 11.95, 0.2 },
		},
		Handheld = {
			{ 0, 0.12 },
			{ 3.2, 0.2 },
			{ 4.25, 0.34 },
			{ 4.3, 0.02 },
			{ 4.6, 0.2 },
			{ 6.6, 0.12 },
			{ 7.6, 0.04 },
			{ 9.3, 0.03 },
			{ 16, 0.02 },
		},
		Saturation = {
			{ 0, -0.05 },
			{ 3.2, -0.05 },
			{ 4.25, -0.35 },
			{ 4.6, 0.1 },
			{ 6, 0 },
			{ 8.4, -0.12 },
			{ 9.3, -0.22 },
			{ 13, -0.22 },
			{ 13.75, 0.04 },
		},
		Contrast = {
			{ 0, 0.14 },
			{ 4.25, 0.3 },
			{ 4.6, 0.24 },
			{ 6.6, 0.2 },
			{ 9.3, 0.32 },
			{ 13, 0.3 },
			{ 13.75, 0.13 },
		},
		Brightness = {
			{ 0, 0 },
			{ 3.2, 0 },
			{ 4.25, -0.08 },
			{ 4.32, -0.2 },
			{ 4.597, -0.2 },
			{ 4.6, 0.3 },
			{ 4.8, 0 },
			{ 9.05, 0 },
			{ 9.6, 0.02 },
			{ 13, 0.02 },
			{ 13.75, 0.03 },
		},
		Tint = {
			{ 0, rgb(240, 226, 240) },
			{ 4.25, rgb(206, 206, 240) },
			{ 4.62, rgb(255, 178, 250) },
			{ 5.4, rgb(250, 186, 250) },
			{ 6.6, rgb(232, 224, 246) },
			{ 9.3, rgb(206, 214, 240) },
			{ 13, rgb(206, 214, 238) },
			{ 13.75, rgb(255, 242, 224) },
		},
		Lamps = {
			-- And further into the cave with each.
			{
				Offset = V(0, 24, -54),
				Color = BLAZE,
				Range = 48,
				Lit = {
					{ 0.99, 0 },
					{ 1.03, 0.25 },
					{ 1.35, 0 },
					{ 1.69, 0 },
					{ 1.73, 0.45 },
					{ 2.1, 0 },
					{ 2.29, 0 },
					{ 2.33, 0.7 },
					{ 2.7, 0 },
					{ 2.79, 0 },
					{ 2.83, 1.05 },
					{ 3.25, 0 },
					{ 4.59, 0 },
					{ 4.62, 1.4 },
					{ 5.6, 0.2 },
					{ 6.4, 0 },
				},
			},
			-- What breaks out of him, on his hand, his jaw and his arms: harder every time, then drawn in, nothing, and all of it.
			{
				Bone = "Heart",
				Offset = V(-1, -7, 8),
				Color = EMBER,
				Range = 24,
				Lit = {
					{ 0, 0.06 },
					{ 0.98, 0.06 },
					{ 1.03, 0.17 },
					{ 1.4, 0.06 },
					{ 1.68, 0.06 },
					{ 1.73, 0.21 },
					{ 2.1, 0.07 },
					{ 2.28, 0.07 },
					{ 2.33, 0.24 },
					{ 2.6, 0.08 },
					{ 2.78, 0.08 },
					{ 2.83, 0.28 },
					{ 3.2, 0.09 },
					{ 4.25, 0.18 },
					{ 4.32, 0.00 },
					{ 4.58, 0.00 },
					{ 4.63, 0.44 },
					{ 5.4, 0.21 },
					{ 6.6, 0.06 },
					{ 9.05, 0.02 },
					{ 9.4, 0.00 },
				},
			},
			{
				Offset = V(-14, 34, -16),
				Color = COLD,
				Range = 48,
				Lit = {
					{ 0, 0.85 },
					{ 4.55, 0.9 },
					{ 4.6, 0 },
					{ 6.1, 0.1 },
					{ 6.6, 0.7 },
					{ 8.6, 0.6 },
					{ 10, 0.32 },
					{ 13, 0.28 },
				},
			},
			-- Cold on his face and on his hand, from over the lens, once he is down.
			{
				Offset = V(3, 13, 42),
				Color = COLD,
				Range = 40,
				Lit = { { 5.6, 0 }, { 6.6, 0.32 }, { 9, 0.4 }, { 12, 0.42 }, { 13, 0.3 } },
			},
			-- All the place in his light for as long as it is slow: on the walls to both sides and behind, none of it on him.
			{ Offset = V(-50, 16, -30), Color = BLAZE, Range = 48, Lit = BLAZES },
			{ Offset = V(50, 16, -30), Color = BLAZE, Range = 48, Lit = BLAZES },
			{ Offset = V(0, 40, -52), Color = BLAZE, Range = 52, Lit = BLAZES },
			{ Offset = V(-46, 10, 26), Color = BLAZE, Range = 44, Lit = BLAZES },
			{ Offset = V(48, 10, 24), Color = BLAZE, Range = 44, Lit = BLAZES },
			-- And on the roof before him.
			{ Offset = V(-42, 44, 10), Color = BLAZE, Range = 42, Lit = BLAZES },
			{ Offset = V(42, 44, 10), Color = BLAZE, Range = 42, Lit = BLAZES },
			-- The word lands, and the cave has its light back, warm.
			{
				Offset = V(-27, 15, -8),
				Color = rgb(255, 206, 150),
				Range = 54,
				Lit = { { 13, 0 }, { 13.75, 0.62 }, { 15.6, 0.62 }, { 16.2, 0.22 }, { 16.7, 0.25 }, { 17.4, 0.62 } },
			},
			{
				Offset = V(25, 15, -14),
				Color = rgb(255, 210, 158),
				Range = 54,
				Lit = { { 13.1, 0 }, { 13.85, 0.62 }, { 15.6, 0.62 }, { 16.2, 0.22 }, { 16.7, 0.25 }, { 17.4, 0.62 } },
			},
			{ Offset = V(4, 20, 26), Color = rgb(255, 220, 180), Range = 46, Lit = { { 13.05, 0 }, { 13.85, 0.25 } } },
			-- The last of him, far under the crust: one violet beat.
			{
				Offset = V(0, 2.5, 0),
				Color = DEEP,
				Range = 30,
				Lit = { { 15.6, 0 }, { 16.3, 2 }, { 17.3, 0 } },
			},
			-- His own eyes on his cheeks.
			{
				Bone = "Head",
				Offset = V(0, 2, 7),
				Color = VIOLET,
				Range = 12,
				Lit = {
					{ 6.6, 0 },
					{ 7.6, 0.4 },
					{ 8.44, 0.4 },
					{ 8.9, 0.27 },
					{ 9.04, 0.24 },
					{ 9.5, 0.08 },
					{ 10, 0 },
				},
			},
		},
		Dims = { { 0, 0.55, 0.3 }, { 3.25, 0.06, 0.95, 1 }, { 4.3, 0, 0.12 }, { 4.6, 1, 0.05 } },
		White = {
			{ 4.597, 0 },
			{ 4.6, 0.92 },
			{ 4.62, 0.3 },
			{ 4.645, 0.06 },
			{ 4.66, 0 },
			{ 6.58, 0 },
			{ 6.61, 0.14 },
			{ 6.7, 0 },
		},
		Backs = { { 3.55, 0 }, { 4.1, 1 }, { 4.58, 1 }, { 4.6, 0 } },
		TitleAt = 13.4,
		TitleOut = 15.5,
		Word = { Name = "Demolished", Role = "The Crystal Giant" },
		Falls = 6.6,
		Under = { SpiderCave = { 4, 5, 6, 3 }, FossilDig = { 15, 13, 12 } },
		TideAt = 10,
		Light = { SpiderCave = FALL_CAVE, FossilDig = FALL_DIG } :: any,
		-- All of it goes into him: what the last bursts throw is down again by then.
		Clear = { 2.25, 4.6 },
		Broken = { { 6.55, 7.1 } },
		Effects = effects({
			-- Every one that breaks out of him, with a burst of its own.
			{ T = 1, Kind = "Launch", At = V(0, 14, 7), Size = 0.70, Color = HUE },
			{ T = 1.42, Kind = "Launch", At = V(0, 14, 7), Size = 0.76, Color = HUE },
			{ T = 1.7, Kind = "Launch", At = V(0, 14, 7), Size = 0.82, Color = HUE },
			{ T = 2.02, Kind = "Launch", At = V(0, 14, 7), Size = 0.88, Color = HUE },
			-- Off his back from here on: their stones come down behind him, none before his face in the dark.
			{ T = 2.3, Kind = "Launch", At = V(0, 15, -6), Size = 0.94, Color = HUE },
			{ T = 2.56, Kind = "Launch", At = V(0, 15, -6), Size = 1.00, Color = HUE },
			{ T = 2.8, Kind = "Launch", At = V(0, 15, -6), Size = 1.06, Color = HUE },
			-- The T-Rex's: his light off him in one, the floor struck, and what it drives before it.
			{ T = 4.6, Kind = "ShieldBreak", At = V(0, 13, 4), Radius = 7, Size = 2, Color = HUE },
			{ T = 4.6, Kind = "Roar", At = V(0, 0.5, 2), Reach = 13, Size = 1, Color = HUE },
			{ T = 4.61, Kind = "Launch", At = V(0, 14, 5), Size = 4, Color = HUE },
			{ T = 4.62, Kind = "Wave", At = V(0, 0.5, 2), Reach = 24, Speed = 72, Size = 2, Color = HUE },
			{ T = 4.66, Kind = "Dust", At = V(-22, 2, 18), Box = V(12, 3, 24), Count = 16, Scale = 1.6, Life = 1.4 },
			{ T = 4.66, Kind = "Dust", At = V(23, 2, 18), Box = V(12, 3, 24), Count = 16, Scale = 1.6, Life = 1.4 },
			-- As he comes down: a roll to both sides, and what it presses on ahead of it.
			{ T = 6.6, Kind = "Slam", At = V(0, 0.5, 23), Size = 0.8, Color = HUE },
			{ T = 6.6, Kind = "Wave", At = V(0, 0.5, 20), Reach = 90, Speed = 64, Size = 2, Color = HUE },
			{ T = 6.6, Kind = "Footfall", At = V(9, 0.5, 24), Size = 1.7, Color = HUE },
			{ T = 6.62, Kind = "Footfall", At = V(-9, 0.5, 24), Size = 1.7, Color = HUE },
			{ T = 6.61, Kind = "Dust", At = V(-15, 1.6, 14), Box = V(8, 2, 30), Count = 22, Scale = 1.5, Life = 1.6 },
			{ T = 6.61, Kind = "Dust", At = V(16, 1.6, 14), Box = V(8, 2, 30), Count = 22, Scale = 1.5, Life = 1.6 },
			{ T = 6.72, Kind = "Dust", At = V(-22, 1.4, 16), Box = V(9, 2, 34), Count = 14, Scale = 1.3, Life = 1.8 },
			{ T = 6.72, Kind = "Dust", At = V(23, 1.4, 16), Box = V(9, 2, 34), Count = 14, Scale = 1.3, Life = 1.8 },
			{ T = 6.9, Kind = "Dust", At = V(-30, 1.2, 12), Box = V(8, 2, 34), Count = 8, Scale = 1.1, Life = 1.8 },
			{ T = 6.9, Kind = "Dust", At = V(31, 1.2, 12), Box = V(8, 2, 34), Count = 8, Scale = 1.1, Life = 1.8 },
			{ T = 11.97, Kind = "Dust", At = V(8, 1.2, 12), Box = V(5, 1, 5), Count = 5, Scale = 0.8, Life = 1 },
		}),
		Chunks = {
			chunks(1, V(-6, 16, 6), V(3, 3, 3), V(-1, 0.7, 0.8), 0.5, { 12, 26 }, { 0.4, 1.1 }, 8, "Rock"),
			chunks(1.7, V(6, 13, 6), V(3, 3, 3), V(1, 0.5, 1), 0.5, { 12, 28 }, { 0.4, 1.2 }, 9, "Rock"),
			chunks(2.3, V(6, 17, 2), V(3, 3, 3), V(1, 0.7, -0.1), 0.35, { 14, 30 }, { 0.4, 1.3 }, 10, "Rock"),
			chunks(2.8, V(-6, 14, 3), V(4, 3, 3), V(-1, 0.4, -0.1), 0.3, { 14, 32 }, { 0.4, 1.4 }, 12, "Rock"),
			-- All of it open: off him every way, and past the lens on both sides.
			chunks(4.6, V(0, 15, 2), V(14, 12, 6), V(0, 0.7, 0.1), 1.1, { 24, 58 }, { 0.5, 2.6 }, 62, "Rock"),
			chunks(4.6, V(-7, 12, 5), V(8, 9, 4), V(-0.6, 0.4, 1), 0.45, { 34, 60 }, { 0.6, 2.2 }, 22, "Rock"),
			chunks(4.6, V(7, 12, 5), V(8, 9, 4), V(0.6, 0.4, 1), 0.45, { 34, 60 }, { 0.6, 2.2 }, 22, "Rock"),
			chunks(4.6, V(0, 17, 0), V(12, 8, 6), V(0, 0.9, 0.1), 1, { 26, 54 }, { 0.3, 0.9 }, 26, "Crystal"),
			-- What he falls on.
			chunks(6.6, V(-12, 1, 20), V(8, 1, 16), V(-0.6, 1, 0.3), 0.6, { 16, 38 }, { 0.5, 2.2 }, 30, "Crust"),
			chunks(6.6, V(12, 1, 20), V(8, 1, 16), V(0.6, 1, 0.3), 0.6, { 16, 38 }, { 0.5, 2.2 }, 30, "Crust"),
			chunks(7.05, V(0, 1, 27), V(20, 1, 6), V(0, 1, 0.4), 0.6, { 10, 24 }, { 0.4, 1.4 }, 16, "Crust"),
			chunks(11.95, V(8, 3, 12), V(4, 1, 3), V(0, 0.6, 0.4), 0.7, { 4, 10 }, { 0.3, 0.8 }, 6, "Rock"),
		},
		After = {
			Column = { At = 4.6, Bone = "Heart", Behind = 7, Wide = 6.2 },
			Motes = {
				-- Thrown out of him, all of it on High.
				mote(4.6, V(0, 14, 4), V(4, 4, 4), "Bright", 70, { IsSpray = true }),
				mote(4.6, V(0, 14, 4), V(4, 4, 4), "Hue", 80, { IsSpray = true }),
				mote(4.6, V(0, 14, 4), V(4, 4, 4), "Deep", 50, { IsSpray = true }),
				-- And what of it stays in the air, coming down to the end: at his sides, behind him, and a few right by the lens, none before his eyes.
				mote(
					4.7,
					V(0, 25, -8),
					V(70, 34, 56),
					"Hue",
					110,
					{ Over = 0.95, Life = { 4, 9 }, Speed = { 2.8, 5.1 } }
				),
				mote(
					4.75,
					V(-24, 22, 30),
					V(26, 32, 40),
					"Bright",
					26,
					{ Over = 0.95, Life = { 4, 9 }, Speed = { 2.8, 5.1 } }
				),
				mote(
					4.75,
					V(25, 22, 30),
					V(26, 32, 40),
					"Bright",
					26,
					{ Over = 0.95, Life = { 4, 9 }, Speed = { 2.8, 5.1 } }
				),
				mote(6.8, V(-26, 20, 12), V(26, 26, 50), "Hue", 38, { Over = 1.9 }),
				mote(6.8, V(28, 20, 12), V(26, 26, 50), "Hue", 38, { Over = 1.9 }),
				mote(6.9, V(0, 30, -16), V(44, 20, 24), "Bright", 24, { Over = 1.8 }),
				mote(7, V(7.4, 12, 30), V(3.4, 10, 9), "Bright", 13, { Over = 2.6 }),
				mote(7.1, V(-7, 12, 31), V(3.4, 10, 9), "Hue", 11, { Over = 2.6 }),
				mote(8.9, V(-24, 20, 12), V(22, 24, 48), "Hue", 24, { Over = 1.8 }),
				mote(8.9, V(27, 20, 12), V(24, 24, 48), "Hue", 24, { Over = 1.8 }),
				mote(9.4, V(8, 11, 30), V(3.4, 9, 9), "Hue", 4, { Over = 2 }),
				-- Beside his head, as he looks at us.
				mote(6.9, V(12, 15, 20), V(8, 16, 14), "Hue", 24, { Over = 1.8 }),
				mote(6.9, V(-12, 15, 20), V(8, 16, 14), "Bright", 24, { Over = 1.8 }),
				mote(8.7, V(12, 14, 20), V(8, 14, 14), "Hue", 18, { Over = 1.8 }),
				mote(8.7, V(-12, 14, 20), V(8, 14, 14), "Hue", 18, { Over = 1.8 }),
				-- Fewer now; and the last of it lies down on what was his pool.
				mote(10.8, V(0, 20, 2), V(52, 18, 40), "Hue", 34, { Over = 1.9 }),
				mote(12.4, V(0, 18, 4), V(46, 14, 36), "Deep", 20, { Over = 1.6 }),
				mote(13.5, V(0, 18, 6), V(56, 16, 44), "Gold", 26, { Over = 1.8, Life = { 2.4, 3.6 } }),
			},
			StillAt = 6.7,
			-- Of his crystals, thrown off his back: { x, z, size, turned, when it is down }.
			Pieces = {
				{ -17, 6, 0.8, 20, 5.9 },
				{ -20.5, 9, 0.45, 95, 6.2 },
				{ -15, 11, 0.32, 160, 6.3 },
				{ 17, -3, 0.9, 200, 5.8 },
				{ 20, 1.5, 0.5, 250, 6.1 },
				{ 14.5, 2.5, 0.3, 310, 6.4 },
				{ -11, -14, 0.7, 70, 5.8 },
				{ 7, -17, 0.6, 130, 5.9 },
				{ 25, -13, 0.85, 340, 6 },
				{ -28, -7, 0.9, 285, 6 },
				{ -25, -3, 0.4, 30, 6.3 },
				{ 23, 14, 0.5, 60, 6.2 },
				{ -26, 17, 0.55, 220, 6.3 },
			},
		},
		Faces = { SpiderCave = 105, FossilDig = 105 },
	},
} :: { [string]: TScene }

return giantScenes
