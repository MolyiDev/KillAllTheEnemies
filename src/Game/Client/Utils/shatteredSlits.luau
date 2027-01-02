-- Both his hands are shut on his core and shut further (the Lock): its light leaks out between the fingers, the bosses' own shine (storyScene's Ray), each leak out
-- of a gap of its own, a thread at the hand that opens outward. They flicker each by itself, thinner and brighter as he closes, and a few spurt before the blast.
-- A hand that breaks: its leaks are out, and that side of the core stands open for a moment. shatteredShow begins it and steps it.
-- A leak is written when it flickers, not every frame: about 9 times a second each, 8 properties a time (counted: 6 a frame for five of them at 60 a second).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Ray = require(script.Parent.storyScene.Ray)

local shatteredSlits = {}

type TGap = { Side: string, A: string, B: string, Turn: number, Long: number, Pours: number }
-- The two bones it comes out between, and which way, as he is seen from ahead: 0 to his left, 90 up. No two of them are within 20 degrees of
-- opposite: two that are read as one needle through the core. `Pours`: where it stands as its hand is gone. The first few are all there are below High.
local GAPS: { TGap } = table.freeze({
	{ Side = "L", A = "TipThumb", B = "TipA", Turn = 84, Long = 11, Pours = 46 },
	{ Side = "R", A = "TipB", B = "TipC", Turn = -128, Long = 14, Pours = -148 },
	{ Side = "L", A = "FingerC", B = "FingerD", Turn = 24, Long = 8.5, Pours = 4 },
	{ Side = "R", A = "TipThumb", B = "TipA", Turn = 172, Long = 6.5, Pours = 168 },
	{ Side = "R", A = "TipC", B = "TipD", Turn = -75, Long = 5, Pours = 128 },
})
local FEW = 3

local Tune = table.freeze({
	-- Studs of paint across at its far end (Ray draws it half as wide again), as they grip and as they have closed; at the hand, this share.
	WIDE = 1.7,
	WIDE_SHUT = 0.95,
	TAPER = 0.16,
	-- How much brighter than a ray is made by then, in so many steps (each a write).
	BRIGHTER = 1.5,
	STEPS = 8,
	-- Toward whoever stands before him, a share; and no nearer to the lens itself than this, or it is a pane.
	NEARS = 0.25,
	LENS = 0.45,
	-- Seconds one stands as it is, and how far it falls short or over, from the grip to the blast.
	STANDS = NumberRange.new(0.07, 0.16),
	JUMPS = 0.16,
	JUMPS_SHUT = 0.42,
	-- { seconds before the blast, which }: it spurts this many times as long, for so long.
	SPURTS = table.freeze({ { 0.8, 2 }, { 0.46, 1 }, { 0.2, 3 } }),
	SPURT = 1.9,
	SPURT_SECONDS = 0.13,
	SHUTS = 0.08,
	-- That side open: studs long and wide, and drawn back in within so long, broad to the end (closed to a hair it is a needle).
	POUR_LONG = 25,
	POUR_WIDE = 3,
	POUR_SECONDS = 0.42,
	POUR_LEAST = 0.55,
})
-- The Crystal Giant's end's own (deepShafts).
local COLORS = { Color3.new(1, 1, 1), Color3.fromRGB(255, 200, 255), Color3.fromRGB(200, 74, 255) }

type TSlit = {
	Ray: Ray.TRay,
	Gap: TGap,
	Way: Vector3,
	Pours: Vector3,
	Bright: { number },
	-- When it flickers next, and since when its side is open.
	NextAt: number,
	OpenAt: number?,
}
local slits: { TSlit } = {}
local heartAt: (() -> Vector3?)? = nil
local handAt: ((side: string, bone: string) -> Vector3?)? = nil
local frame = CFrame.identity
local age, length, shutsAt = 0, 0, math.huge
local shown, spurted = 0, 0
local random = Random.new()

local function hide(slit: TSlit)
	Ray.Show(slit.Ray, Vector3.zero, Vector3.zero, 0, 1)
end

local function wayOf(degrees: number): Vector3
	local turn = math.rad(degrees)
	return Vector3.new(math.cos(turn), math.sin(turn), Tune.NEARS).Unit
end

local function build()
	for index, gap in GAPS do
		local ray = Ray.New(COLORS)
		local bright = {}
		for i, beam in ray.Beams do
			bright[i] = beam.Brightness
		end
		slits[index] =
			{ Ray = ray, Gap = gap, Way = wayOf(gap.Turn), Pours = wayOf(gap.Pours), Bright = bright, NextAt = 0 }
	end
end

-- For `seconds` out of `heart`, between the fingers of `hand`; he stands at `ground`.
function shatteredSlits.Begin(
	heart: () -> Vector3?,
	hand: (side: string, bone: string) -> Vector3?,
	ground: CFrame,
	seconds: number
)
	if #slits == 0 then build() end
	heartAt, handAt, frame = heart, hand, ground
	age, length, shutsAt, shown, spurted = 0, seconds, seconds, -1, 0
	for _, slit in slits do
		slit.NextAt, slit.OpenAt = 0, nil
	end
end

-- The hand of `side` ("L", "R") is off it.
function shatteredSlits.Open(side: string)
	if not heartAt then return end
	for _, slit in slits do
		if slit.Gap.Side == side and not slit.OpenAt then slit.OpenAt = age end
	end
end

function shatteredSlits.LetGo()
	shutsAt = math.min(shutsAt, age)
end

-- `way` of the world's from `from`, turned off the lens where it would run at it.
local function offLens(from: Vector3, way: Vector3): Vector3
	local back = (Workspace.CurrentCamera.CFrame.Position - from).Unit
	local toward = way:Dot(back)
	if toward < Tune.LENS then return way end
	local flat = way - back * toward
	return if flat.Magnitude > 0.02 then flat.Unit * math.sqrt(1 - Tune.LENS * Tune.LENS) + back * Tune.LENS else way
end

-- That side stands open: broad, out of the core itself, and gone.
local function pour(slit: TSlit, heart: Vector3, since: number)
	local left = 1 - since / Tune.POUR_SECONDS
	if left <= 0 then
		hide(slit)
		return
	end
	local way = offLens(heart, frame:VectorToWorldSpace(slit.Pours))
	local long = Tune.POUR_LONG * math.min(since / 0.06, 1) * (1 - (1 - left) ^ 2.2)
	Ray.Show(
		slit.Ray,
		heart,
		heart + way * long,
		Tune.POUR_WIDE * (Tune.POUR_LEAST + (1 - Tune.POUR_LEAST) * left),
		0.3
	)
end

local function flicker(slit: TSlit, u: number, left: number, spurt: number)
	local hand, gap = handAt :: (string, string) -> Vector3?, slit.Gap
	local a, b = hand(gap.Side, gap.A), hand(gap.Side, gap.B)
	if not a or not b then
		hide(slit)
		return
	end
	local from = (a + b) / 2
	local jumps = Tune.JUMPS + (Tune.JUMPS_SHUT - Tune.JUMPS) * u
	local long = gap.Long * (1 + random:NextNumber(-jumps, jumps * 0.5)) * spurt * left
	local wide = (Tune.WIDE + (Tune.WIDE_SHUT - Tune.WIDE) * u) * (1 + random:NextNumber(-jumps, jumps) * 0.5) * left
	Ray.Show(slit.Ray, from, from + offLens(from, frame:VectorToWorldSpace(slit.Way)) * long, wide, Tune.TAPER)
end

function shatteredSlits.Step(dt: number)
	local heart = heartAt
	if not heart or dt <= 0 then return end
	age += dt
	local at = heart()
	local isOver = not at or age >= shutsAt + Tune.POUR_SECONDS
	local left = 1 - math.clamp((age - shutsAt) / Tune.SHUTS, 0, 1)
	local u = math.clamp(age / length, 0, 1)
	local step = math.floor(u * Tune.STEPS)
	local isBrighter = step ~= shown
	shown = step
	local spurt = Tune.SPURTS[spurted + 1]
	local spurts = if spurt and age >= length - spurt[1] then spurt[2] else 0
	if spurts > 0 then
		spurted += 1
	end
	local count = if GraphicsQualityController.Tier() < GraphicsQualityController.HIGH then FEW else #GAPS
	for index, slit in slits do
		if isOver or not at then
			hide(slit)
			continue
		end
		if isBrighter then
			for i, beam in slit.Ray.Beams do
				beam.Brightness = slit.Bright[i] * (1 + Tune.BRIGHTER * step / Tune.STEPS)
			end
		end
		local openAt = slit.OpenAt
		if openAt then
			if slit.Ray.IsOn or age - openAt < Tune.POUR_SECONDS then pour(slit, at, age - openAt) end
		elseif index > count or left <= 0 then
			hide(slit)
		elseif index == spurts then
			slit.NextAt = age + Tune.SPURT_SECONDS
			flicker(slit, u, 1, Tune.SPURT)
		elseif left < 1 or age >= slit.NextAt then
			slit.NextAt = age + random:NextNumber(Tune.STANDS.Min, Tune.STANDS.Max)
			flicker(slit, u, left, 1)
		end
	end
	if isOver then heartAt = nil end
end

function shatteredSlits.Clear()
	heartAt = nil
	for _, slit in slits do
		local anchor = slit.Ray.Low.Parent
		if anchor then anchor:Destroy() end
	end
	table.clear(slits)
end

return shatteredSlits
