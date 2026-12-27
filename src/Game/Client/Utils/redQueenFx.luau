-- The Red Queen's own effects (BossController/RedQueen says when and where): the thread she swings on, shot up into the
-- roof, taking her weight and let go of; her blades raking the floor; the wind of a body that size going by; and her
-- coming down when it gives. Her silk, cuts and landings are spiderFx's, her red light and the cave's rock creatureFx's;
-- what is here is built in code on dinoFx's throwers. Everything the thread holds is on something at both ends: the roof
-- and her spinnerets, or, let go of, the roof alone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.brokenFloor)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local motorParts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.motorParts)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)
local spiderFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.spiderFx)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local redQueenFx = {}

local UP = Vector3.yAxis
local SPRITES, C = creatureFx.SPRITES, creatureFx.COLORS
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local random = Random.new()
-- What is stone and dust is lit by the cave: by its own light it was blue smoke in the dark.
local STONE_LIT = 0.9
-- The biggest pieces of floor she throws up as she comes down.
local chunks = thrownPieces.NewPool("RedQueenChunks", 12)
chunks.Landed = thrownPieces.BrickLanded
local CHUNK_SIZES = table.freeze({ Vector3.new(3, 1.2, 2), Vector3.new(2, 1.2, 2), Vector3.new(4, 1.2, 2) })
local chunkTemplates: { BasePart } = {}

local Tune = table.freeze({
	-- Her thread: LENGTHS lengths of it, shorter near her where it is looked at, THICK thick (spiderFx.LayThread's), shot up
	-- in SHOOT seconds with waves WAVE wide running up it; caught, it rings RING wide at RING_HZ, dying at RING_DIES, and a
	-- hump of its glow runs from her to the roof over PULSE.
	LENGTHS = 18,
	SHORTER = 1.5,
	THICK = 0.2,
	SHOOT = 0.16,
	WAVE = 1.5,
	WAVES = 2,
	RING = 1.7,
	RING_HZ = 6.5,
	RING_DIES = 4.2,
	PULSE = 0.3,
	PULSE_WIDE = 0.16,
	-- Under her weight at speed it hums HUM wide for each weight of hers past the first, HUM_HZ times a second, and is bent
	-- back by BEND studs at most.
	HUM = 0.6,
	HUM_HZ = 19,
	BEND = 2.6,
	BENDS = 26,
	-- Let go of, it falls back from the roof it still holds to: KNOTS of a rope that weighs GRAVITY, its loose end flung
	-- FLUNG studs a second, thinning to nothing over its last THINS of SECONDS and shedding silk.
	KNOTS = 19,
	-- Let go of slack it curls aside at this many studs a second at least.
	CURL = 13,
	GRAVITY = 74,
	DRAG = 1.1,
	TIGHTEN = 6,
	STEP = 1 / 90,
	SECONDS = 1.9,
	THINS = 0.8,
	FLECKS = 14,
	-- What is left on her when it gives, this long, streaming out behind her.
	STUB = 6,
	STUB_KNOTS = 8,
	STUB_SECONDS = 2.2,
	-- The wind of her, at SPEED studs a second and over: dust driven out from under her this far either side of her way every
	-- DUST_EVERY studs, streaks of air down her sides every AIR_EVERY, the gravel hopping this far ahead every HOP_EVERY.
	SPEED = 22,
	DUST_EVERY = 3.4,
	DUST_OUT = 6,
	AIR_EVERY = 3.2,
	HOP_EVERY = 5,
	HOP_AHEAD = 16,
	-- Under this high over the floor her push lays the dust flat.
	SHEET_UNDER = 8,
	-- Her blades' streaks last this long, only while she goes at STREAK studs a second or more.
	STREAK = 46,
	STREAK_SECONDS = 0.16,
	-- Her shadow on the floor under her: how wide with her on it and SHADOW_HIGH over it, and how dark at most.
	SHADOW = NumberRange.new(17, 30),
	SHADOW_HIGH = 24,
	SHADOW_CLEAR = 0.45,
	-- Coming down: her landing's size (spiderFx.Slam's), the rings of floor stood up round it, the wall of dust WALL ways
	-- round, TEARS cracks torn out of it as long as TEAR_FAR over TEAR_SECONDS, and the roof shaken loose at ROOF_SPOTS
	-- places round her over ROOF_SECONDS, up to ROOF_OUT off.
	CRASH_SIZE = 1.45,
	CRATER = table.freeze({ 11, 16 }),
	CRATER_SLABS = 9,
	CRATER_HOLD = 3.6,
	TEARS = 9,
	TEAR_FAR = NumberRange.new(13, 21),
	TEAR_SECONDS = 0.22,
	CHUNKS = 9,
	WALL = 11,
	ROOF_SPOTS = 9,
	ROOF_SECONDS = 1.1,
	ROOF_OUT = 34,
	-- The heap she ploughs up before her: a row of slabs across her way every HEAP_EVERY studs, HEAP_WIDE to either side
	-- at the end of it, standing HEAP_HOLD.
	HEAP_EVERY = 2,
	HEAP_WIDE = 9,
	HEAP_HOLD = 3.4,
	-- Her own light goes with her, or in the cave's dark she is a shadow, on the floor as in the air: how bright, how far,
	-- and how long it takes to come and go.
	LAMP = 0.35,
	LAMP_RANGE = 34,
	LAMP_SECONDS = 0.5,
	-- The roof is looked for this far up her thread.
	ROOF = 130,
	-- How many gusts run down a lane before her.
	GUSTS = 9,
	-- Nothing is thrown this far off.
	SEEN = 170,
})

-- What her streaks begin at (studs a second).
redQueenFx.STREAK = Tune.STREAK

type TKnots = { Vector3 }
-- A thread let go of: held at `Held` (what it answers each frame, the last of it once it answers nil).
type TLoose = {
	Movers: { motorParts.TMover },
	Knots: TKnots,
	Before: TKnots,
	Length: number,
	Held: () -> Vector3?,
	Seconds: number,
	Age: number,
	Owed: number,
}
-- The thread she is on, from what `Body` answers to `Anchor`.
export type TLine = {
	Movers: { motorParts.TMover },
	Body: () -> Vector3?,
	Anchor: Vector3,
	Age: number,
	-- Its age as it took her weight, and how hard.
	TautAt: number?,
	Strength: number,
	-- Where it goes into the roof, and the way the roof faces there; nil under none.
	Roof: Vector3?,
	RoofNormal: Vector3,
	HasStuck: boolean,
	Last: Vector3,
}

local line: TLine? = nil
-- The one she is letting go of, held a breath longer beside the new one.
local leaving: TLine? = nil
-- What her thread carries (Load): the way the air bends it, and how hard it is pulled (1 her own weight).
local bend = Vector3.zero
local load = 1
-- How much everything a pass throws is thrown by: each is a little more than the last (SetPower).
local power = 1
local loose: { TLoose } = {}
-- Threads that hung taut until this moment, a frame more: where a length is drawn comes a frame behind how long it is, and one
-- laid anew in the same frame was a row of dashes.
local spent: { { Movers: { motorParts.TMover }, Frames: number } } = {}
-- The light at her heart, and how bright it is now.
local lamp: PointLight? = nil
local lit = 0

-- ============================== What it throws ==============================

-- What comes off the roof where her thread pulls at it: stone dust hanging, and grit falling out of it.
local throwRoof = dinoFx.NewThrower("RedQueenRoof", 2, function(layer)
	layer("Dust", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Lifetime = NumberRange.new(0.9, 1.5)
		emitter.Speed = NumberRange.new(5, 12)
		emitter.Drag = 3
		emitter.Acceleration = Vector3.new(0, -9, 0)
		emitter.Size = numbers({ 0, 1.6, 0.3, 3.2, 1, 4.4 })
		emitter.Transparency = numbers({ 0, 0.2, 0.6, 0.5, 1, 1 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
	layer("Grit", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(40, 40)
		emitter.Lifetime = NumberRange.new(0.9, 1.4)
		emitter.Speed = NumberRange.new(4, 14)
		emitter.Acceleration = Vector3.new(0, -70, 0)
		emitter.Size = numbers({ 0, 0.6, 0.8, 0.5, 1, 0 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
end)

-- The air she drives before and beside her.
local throwWind = dinoFx.NewThrower("RedQueenWind", 12, function(layer)
	layer("Dust", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(24, 12)
		emitter.Lifetime = NumberRange.new(0.5, 0.85)
		emitter.Speed = NumberRange.new(26, 44)
		emitter.Drag = 5
		emitter.Acceleration = Vector3.new(0, 5, 0)
		emitter.Size = numbers({ 0, 0.9, 0.3, 2.2, 1, 3.2 })
		emitter.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
	-- A streak lies along its way and is gone while it still flies (VFX.md 69).
	layer("Air", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(4, 4)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.4, 1, -3 })
		emitter.Lifetime = NumberRange.new(0.16, 0.26)
		emitter.Speed = NumberRange.new(34, 52)
		emitter.Drag = 0.6
		emitter.Size = numbers({ 0, 0.2, 0.3, 0.75, 1, 0.1 })
		emitter.Transparency = numbers({ 0, 0.5, 0.4, 0.35, 1, 1 })
		emitter.Color = ramp(C.RED_HOT, C.SILK, C.SILK_DEEP)
		emitter.LightEmission = 0.5
	end)
	-- Dust laid flat along the floor by the push of her: low, fast, held down.
	layer("Sheet", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(16, 4)
		emitter.Lifetime = NumberRange.new(0.45, 0.8)
		emitter.Speed = NumberRange.new(58, 92)
		emitter.Drag = 6.5
		emitter.Acceleration = Vector3.new(0, -4, 0)
		emitter.Size = numbers({ 0, 0.7, 0.25, 1.7, 1, 2.8 })
		emitter.Transparency = numbers({ 0, 0.25, 0.5, 0.55, 1, 1 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
	layer("Hop", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(20, 20)
		emitter.Lifetime = NumberRange.new(0.35, 0.55)
		emitter.Speed = NumberRange.new(7, 15)
		emitter.Acceleration = Vector3.new(0, -52, 0)
		emitter.Size = numbers({ 0, 0.42, 0.9, 0.36, 1, 0 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
end)

-- Stone still hot from a blade, between its gold and its dark.
local HOT_STONE = Color3.fromRGB(255, 122, 34)

-- Steel on stone, blade after blade: thick sparks flung back over the cut.
local throwSteel = dinoFx.NewThrower("RedQueenSteel", 16, function(layer)
	layer("Sparks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(24, 24)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -2.8, 1, -1.8 })
		emitter.Lifetime = NumberRange.new(0.16, 0.3)
		emitter.Speed = NumberRange.new(38, 72)
		emitter.Drag = 2.5
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = numbers({ 0, 0.85, 0.7, 0.5, 1, 0.1 })
		emitter.Color = ramp(C.STEEL_HOT, C.STEEL, C.BONE_DEEP)
		emitter.LightEmission = 1
		emitter.Brightness = 2
	end)
	-- It cools gold, orange, dark, never her red: red bits off a floor read as blood.
	layer("Hot", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(50, 50)
		emitter.Lifetime = NumberRange.new(0.4, 0.8)
		emitter.Speed = NumberRange.new(12, 30)
		emitter.Drag = 2
		emitter.Acceleration = Vector3.new(0, -34, 0)
		emitter.Size = numbers({ 0, 0.7, 0.5, 0.5, 1, 0 })
		emitter.Color = ramp(C.RED_HOT, C.STEEL, HOT_STONE, C.BONE_DEEP, C.ROCK_DEEP)
		emitter.LightEmission = 0.6
		emitter.Brightness = 1.4
	end)
	-- The floor torn out as the blades leave it, thrown up and on in a sheet.
	layer("Earth", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(26, 16)
		emitter.Lifetime = NumberRange.new(0.6, 1.05)
		emitter.Speed = NumberRange.new(26, 54)
		emitter.Acceleration = Vector3.new(0, -66, 0)
		emitter.Size = numbers({ 0, 0.9, 0.9, 0.7, 1, 0 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
	layer("Cloud", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(30, 20)
		emitter.Lifetime = NumberRange.new(0.7, 1.15)
		emitter.Speed = NumberRange.new(16, 34)
		emitter.Drag = 3.5
		emitter.Acceleration = Vector3.new(0, 1, 0)
		emitter.Size = numbers({ 0, 1.3, 0.3, 3, 1, 4.6 })
		emitter.Transparency = numbers({ 0, 0.2, 0.5, 0.5, 1, 1 })
		emitter.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
		emitter.LightEmission = 0
		emitter.LightInfluence = STONE_LIT
	end)
end)

-- Her silk parting: a white heart, bars cracked off it down the line both ways, shreds hanging pale (red ones fall like
-- drops).
local throwSilk = dinoFx.NewThrower("RedQueenSilk", 4, function(layer)
	layer("Heart", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.08, 0.11)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 5.4, 1, 0.5 })
		emitter.Color = ramp(Color3.new(1, 1, 1), C.RED_HOT)
		emitter.LightEmission = 1
		emitter.Brightness = 1.8
		emitter.ZOffset = 2
	end)
	layer("Blink", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.06, 0.08)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 2.6, 1, 0.3 })
		emitter.Color = ramp(Color3.new(1, 1, 1), C.RED_HOT)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
		emitter.ZOffset = 1
	end)
	layer("Crack", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.4, 1, -2 })
		emitter.Lifetime = NumberRange.new(0.12, 0.2)
		emitter.Speed = NumberRange.new(70, 120)
		emitter.Drag = 4
		emitter.Size = numbers({ 0, 1.2, 1, 0.3 })
		emitter.Color = ramp(Color3.new(1, 1, 1), C.RED_HOT, C.SILK)
		emitter.LightEmission = 1
		emitter.Brightness = 2
	end)
	layer("Shreds", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.7, 1.3)
		emitter.Speed = NumberRange.new(10, 34)
		emitter.Drag = 4
		emitter.Acceleration = Vector3.new(0, -12, 0)
		emitter.Size = numbers({ 0, 0.8, 0.7, 0.55, 1, 0 })
		emitter.Color = ramp(C.SILK, C.SILK, C.SILK_DEEP)
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.3
	end)
	layer("Fleck", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.4, 0.8)
		emitter.Speed = NumberRange.new(1, 5)
		emitter.Acceleration = Vector3.new(0, -14, 0)
		emitter.Size = numbers({ 0, 0.5, 0.7, 0.35, 1, 0 })
		emitter.Color = ramp(C.SILK, C.SILK, C.SILK_DEEP)
		emitter.LightEmission = 0.4
	end)
end)

-- ============================== Her thread ==============================

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

local function around(angle: number): Vector3
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

-- Shot up out of what `body` answers (her spinnerets) at `anchor`, held there until Drop. `isUp`: it holds her already
-- (she is shown to somebody in the middle of a swing).
-- With one up already it is the one she is leaving: the two hold her until that is dropped.
function redQueenFx.Shoot(body: () -> Vector3?, anchor: Vector3, isUp: boolean?)
	if leaving then redQueenFx.Drop(0) end
	leaving, line = line, nil
	local from = body()
	if not from then return end
	local way = (anchor - from).Unit
	local roof = sightCast(from + way * 3, way * Tune.ROOF)
	line = {
		Movers = spiderFx.TakeThreads(Tune.LENGTHS, true),
		Body = body,
		Anchor = anchor,
		Age = if isUp then Tune.SHOOT else 0,
		TautAt = if isUp then 0 else nil,
		Strength = 0,
		Roof = if roof then roof.Position else nil,
		RoofNormal = if roof then roof.Normal else -UP,
		HasStuck = isUp == true,
		Last = from,
	}
	if not isUp then spiderFx.Spit(from, anchor) end
end

-- Her weight coming on it, `strength` 1 the most: it cracks straight and rings, and the roof it holds to gives up its dust.
function redQueenFx.Catch(strength: number)
	local held = line
	if not held then return end
	held.TautAt = held.Age
	held.Strength = strength
	-- The crack of it: a white blink where it holds her, and one run up it.
	local along = (held.Anchor - held.Last).Unit
	throwSilk(held.Last + along, along, { { "Blink", 1 }, { "Crack", math.round(7 * strength * power) } })
	throwSilk(held.Last + along * 9, along, { { "Crack", math.round(4 * strength * power) } })
	-- Shaken off it where it holds her, and nothing square in the air (spiderFx.Snap's ring).
	throwSilk(held.Last, UP, { { "Shreds", math.round(9 * strength) }, { "Fleck", math.round(8 * strength) } })
	local roof = held.Roof
	if not roof then return end
	throwRoof(
		roof - UP,
		held.RoofNormal,
		{ { "Dust", math.round(9 * strength) }, { "Grit", math.round(18 * strength) } }
	)
end

local function loosen(
	movers: { motorParts.TMover },
	knots: TKnots,
	flung: Vector3,
	held: () -> Vector3?,
	seconds: number
)
	local count = #knots
	local before = table.create(count)
	-- The loose end goes first and furthest, and in a curl: never straight back up its own line.
	local angle = random:NextNumber(0, math.pi * 2)
	local aside = around(angle) * math.max(flung.Magnitude * 0.2, Tune.CURL)
	for i, knot in knots do
		local share = (i - 1) / (count - 1)
		before[i] = knot - (flung * share * share + aside * (share * math.sin(share * 4))) * Tune.STEP
	end
	loose[#loose + 1] = {
		Movers = movers,
		Knots = knots,
		Before = before,
		Length = (knots[1] - knots[count]).Magnitude / (count - 1),
		Held = held,
		Seconds = seconds,
		Age = 0,
		Owed = 0,
	}
end

-- The oldest she holds, let go of: it springs up off her at `flung` studs a second and falls back slack from the roof, curling.
function redQueenFx.Drop(flung: number)
	local held = leaving or line
	if not held then return end
	if leaving then
		leaving = nil
	else
		line = nil
	end
	-- From where it is seen to go in, so what hangs is what falls: the rest of it was never on the screen.
	local top = held.Roof or held.Anchor
	local body = held.Last
	local knots = table.create(Tune.KNOTS)
	for i = 1, Tune.KNOTS do
		knots[i] = top:Lerp(body, (i - 1) / (Tune.KNOTS - 1))
	end
	spent[#spent + 1] = { Movers = held.Movers, Frames = 2 }
	loosen(spiderFx.TakeThreads(Tune.KNOTS - 1, true), knots, (top - body).Unit * flung, function()
		return top
	end, Tune.SECONDS)
end

-- It gives, `at` her spinnerets: a crack of silk, its long end whipped up at the roof, and what is left on her streaming
-- behind (`body` answers where it is on her).
function redQueenFx.Part(at: Vector3, body: () -> Vector3?)
	local held = line
	local up = if held then (held.Anchor - at).Unit else UP
	throwSilk(at + up * 2, up, { { "Heart", 1 }, { "Crack", 14 }, { "Shreds", 26 } })
	throwSilk(at + up * 9, -up, { { "Crack", 8 }, { "Shreds", 12 } })
	if leaving then redQueenFx.Drop(60) end
	redQueenFx.Drop(150)
	local stub = table.create(Tune.STUB_KNOTS)
	for i = 1, Tune.STUB_KNOTS do
		stub[i] = at + up * (Tune.STUB * (i - 1) / (Tune.STUB_KNOTS - 1))
	end
	loosen(spiderFx.TakeThreads(Tune.STUB_KNOTS - 1, true), stub, up * 40, body, Tune.STUB_SECONDS)
end

function redQueenFx.IsHeld(): boolean
	return line ~= nil
end

-- Whether any of her thread is still to be drawn.
function redQueenFx.IsBusy(): boolean
	return line ~= nil or leaving ~= nil or #loose > 0 or #spent > 0 or lit > 0
end

local function layLine(held: TLine, body: Vector3)
	local movers = held.Movers
	local top = held.Anchor
	local shot = math.min(held.Age / Tune.SHOOT, 1)
	local way = top - body
	local side = way:Cross(Vector3.zAxis)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local over = side:Cross(way.Unit)

	-- Flying up it is slack and runs in waves; her weight on it cracks it straight, and it rings.
	local tautAt = held.TautAt
	local slack, ringing, pulse = Tune.WAVE, 0, -1
	if tautAt then
		local since = held.Age - tautAt
		slack = 0
		ringing = Tune.RING
			* held.Strength
			* math.exp(-Tune.RING_DIES * since)
			* math.cos(since * Tune.RING_HZ * 2 * math.pi)
		pulse = since / Tune.PULSE
	end
	-- Loaded, it hums, and the air she tears through bends it back behind her, most of it down by her.
	local hum = if tautAt then math.sin(held.Age * Tune.HUM_HZ * 2 * math.pi) * Tune.HUM * math.max(load - 1, 0) else 0
	local last = body
	local lastThick = 1
	local count = Tune.LENGTHS
	for i = 1, count do
		local share = (i / count) ^ Tune.SHORTER
		local along = share * shot
		local arch = math.sin(math.pi * math.min(share, 1))
		local wave = math.sin(share * Tune.WAVES * 2 * math.pi - held.Age * 30) * slack * arch
		local point = body
			+ way * along
			+ side * (wave + (ringing + hum) * arch)
			+ over * (wave * 0.5)
			+ (if tautAt then bend * (math.sin(math.pi * math.min(share, 1) ^ 0.6)) else Vector3.zero)
		local thick = 1 + 1.4 * math.max(1 - math.abs(share - pulse) / Tune.PULSE_WIDE, 0)
		local mover = movers[i]
		if mover then spiderFx.LayThread(mover, last, point, Tune.THICK * math.max(thick, lastThick)) end
		last, lastThick = point, thick
	end
	if shot < 1 or held.HasStuck then return end
	held.HasStuck = true
	-- Where it takes hold of the rock.
	if held.Roof then spiderFx.Splat(held.Roof, held.RoofNormal, 0.6) end
end

local function simulate(rope: TLoose, h: number, top: Vector3)
	local knots, before = rope.Knots, rope.Before
	local keep = math.exp(-Tune.DRAG * h)
	local fall = UP * (-Tune.GRAVITY * h * h)
	for i = 2, #knots do
		local now = knots[i]
		knots[i] = now + (now - before[i]) * keep + fall
		before[i] = now
	end
	knots[1] = top
	for _ = 1, Tune.TIGHTEN do
		for i = 2, #knots do
			local gap = knots[i] - knots[i - 1]
			local far = gap.Magnitude
			if far <= rope.Length then continue end
			local back = gap * ((far - rope.Length) / far)
			if i == 2 then
				knots[i] -= back
			else
				knots[i] -= back * 0.5
				knots[i - 1] += back * 0.5
			end
		end
	end
end

local function stepLoose(dt: number)
	for n = #loose, 1, -1 do
		local rope = loose[n]
		rope.Age += dt
		local top = rope.Held() or rope.Knots[1]
		-- A hitch is not caught up: the rope would jump. Its step stays its own, or a slow frame would throw it.
		for _ = 1, math.clamp(math.round(dt / Tune.STEP), 0, 5) do
			simulate(rope, Tune.STEP, top)
		end
		local left = math.clamp((rope.Seconds - rope.Age) / Tune.THINS, 0, 1)
		if left <= 0 then
			spiderFx.FreeThreads(rope.Movers)
			loose[n] = loose[#loose]
			loose[#loose] = nil
			continue
		end

		local knots = rope.Knots
		local thick = Tune.THICK * smooth(left)
		for i, mover in rope.Movers do
			-- Laid from as many lengths as it was flown on: past its knots there is nothing of it.
			local from, to = knots[i], knots[i + 1]
			spiderFx.LayThread(mover, from or knots[#knots], to or knots[#knots], thick)
		end
		if left >= 1 then continue end
		rope.Owed += Tune.FLECKS * dt
		if rope.Owed < 1 then continue end
		rope.Owed -= 1
		throwSilk(knots[random:NextInteger(2, #knots)], UP, { { "Fleck", 2 } })
	end
end

-- ============================== Her swing ==============================

-- Dust pressed out over `floor` all round, `ways` ways, `count` puffs each.
local function dustRing(floor: Vector3, ways: number, count: number)
	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, ways do
		local angle = turn + i / ways * math.pi * 2
		local out = around(angle)
		throwWind(floor + out * 3 + UP * 0.5, out + UP * 0.08, { { "Dust", count } })
	end
end

-- One foot put down on `floor` or pulled out of it.
function redQueenFx.Foot(floor: Vector3)
	throwSteel(floor + UP * 0.3, UP, { { "Earth", 4 }, { "Cloud", 1 } })
end

-- Hauled off `floor`: the dust and grit her feet held down go up after her.
function redQueenFx.Leave(floor: Vector3)
	dustRing(floor, 6, 2)
	throwSteel(floor + UP * 0.5, UP, { { "Earth", 16 }, { "Cloud", 6 } })
end

-- Both blades biting into the floor at `at` or tearing out of it, going `way`: `isOut`, the floor goes with them.
function redQueenFx.Bite(at: Vector3, way: Vector3, isOut: boolean)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	if isOut then
		throwSteel(at, way + UP * 0.75, {
			{ "Earth", math.round(26 * power) },
			{ "Cloud", 6 },
			{ "Sparks", math.round(9 * power) },
			{ "Hot", 9 },
		})
		return
	end
	throwSteel(
		at,
		UP - way * 0.5,
		{ { "Sparks", math.round(14 * power) }, { "Hot", math.round(10 * power) }, { "Cloud", 4 } }
	)
	creatureFx.Burst("Core", 1, at + UP * 0.6)
end

-- One frame of a blade in the floor at `at`, going `way`: a hot piece now and then.
local GRIND = table.freeze({ { "Sparks", 2 } :: { any } })
local GRIND_HOT = table.freeze({ { "Sparks", 2 } :: { any }, { "Hot", 1 } :: { any } })
function redQueenFx.Grind(at: Vector3, way: Vector3)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	throwSteel(at, UP * 0.7 - way, if random:NextNumber() < 0.4 then GRIND_HOT else GRIND)
end

-- The wind of her going by, over `floor` (under her) at `speed` studs a second along `way`, `travelled` studs on since the
-- last frame: `owed` is her own count of what is due. `body` is her middle.
export type TWind = { Dust: number, Air: number, Hop: number }
function redQueenFx.Wind(owed: TWind, body: Vector3, floor: Vector3, way: Vector3, speed: number, travelled: number)
	if speed < Tune.SPEED or not creatureFx.IsNear(body, Tune.SEEN) then return end
	local side = way:Cross(UP)
	local over = body.Y - floor.Y
	owed.Air += travelled / Tune.AIR_EVERY
	while owed.Air >= 1 do
		owed.Air -= 1
		local angle = random:NextNumber(0, math.pi * 2)
		local off = side * (math.cos(angle) * random:NextNumber(6, 10))
			+ UP * (math.sin(angle) * random:NextNumber(3, 6))
		throwWind(body + off - way * random:NextNumber(0, 10), way, { { "Air", 1 } })
	end
	-- Only so near the floor does she move what lies on it.
	if over > 14 then return end
	owed.Dust += travelled / Tune.DUST_EVERY
	while owed.Dust >= 1 do
		owed.Dust -= 1
		for _, sign in { -1, 1 } do
			local out = side * sign
			throwWind(floor + out * Tune.DUST_OUT + UP * 0.6, out + way * 0.55 + UP * 0.18, { { "Dust", 2 } })
			if over > Tune.SHEET_UNDER then continue end
			throwWind(
				floor + out * Tune.DUST_OUT + UP * 0.35,
				out + way * 0.8 + UP * 0.03,
				{ { "Sheet", math.round(3 * power) } }
			)
		end
	end
	owed.Hop += travelled / Tune.HOP_EVERY
	if owed.Hop < 1 then return end
	owed.Hop -= 1
	local ahead = floor + way * Tune.HOP_AHEAD + side * random:NextNumber(-9, 9)
	throwWind(ahead + UP * 0.2, UP, { { "Hop", 4 } })
	spiderFx.Shiver(floor, 12)
end

-- The next pass felt before it lands: the air she pushes before her runs down the lane's middle ahead of her, dust and
-- hopping grit off `floor` along `way`, over `seconds` while she drops into it. Dust alone: nothing here is a mark.
function redQueenFx.Gust(floor: Vector3, way: Vector3, length: number, seconds: number)
	local side = way:Cross(UP)
	for i = 0, Tune.GUSTS - 1 do
		local share = i / Tune.GUSTS
		creatureFx.Later(seconds * share, function()
			local at = floor + way * (length * (0.12 + 0.75 * share)) + side * random:NextNumber(-7, 7)
			if not creatureFx.IsNear(at, Tune.SEEN) then return end
			throwWind(at + UP * 0.35, way + UP * 0.03, { { "Sheet", 2 } })
			throwWind(at + side * random:NextNumber(-4, 4) + UP * 0.2, UP + way * 0.4, { { "Hop", 3 } })
		end)
	end
end

-- She goes by somebody at `feet`, `side` the way from her to them: the push of air takes the floor's dust past them, at
-- their legs and no higher.
function redQueenFx.Miss(feet: Vector3, side: Vector3, way: Vector3)
	throwWind(feet - side * 3 + UP * 0.35, side + way * 0.9 + UP * 0.02, { { "Sheet", math.round(9 * power) } })
	throwWind(feet - side * 2 + UP * 0.2, side * 0.7 + way + UP * 0.8, { { "Hop", 7 } })
end

-- Each pass a little more than the last: 1 the first.
function redQueenFx.SetPower(more: number)
	power = more
end

-- What her thread carries this frame: `back` the way the air bends it (its length 0 to 1), `pull` in weights of hers.
function redQueenFx.Load(back: Vector3, pull: number, dt: number)
	bend = bend:Lerp(back * Tune.BEND, 1 - math.exp(-Tune.BENDS * dt))
	load = pull
end

-- Her two front blades' streaks, `edges` where each blade is now (its root and its tip) or nil while she is not that fast.
-- A Trail on each, so a frame is two attachments moved.
local streaks: { { Trail: Trail, Root: Attachment, Tip: Attachment, IsOn: boolean } } = {}
function redQueenFx.Streak(index: number, root: Vector3?, tip: Vector3?)
	local streak = streaks[index]
	local isOn = root ~= nil and tip ~= nil
	if not streak then
		if not isOn then return end
		local a, b = creatureFx.NewHost("RedQueenBlade"), creatureFx.NewHost("RedQueenBlade")
		local trail = Instance.new("Trail")
		trail.Attachment0 = a
		trail.Attachment1 = b
		trail.Lifetime = Tune.STREAK_SECONDS
		trail.FaceCamera = false
		-- Paint, not light: added to the cave's blue it was pink.
		trail.LightEmission = 0.2
		trail.LightInfluence = 0
		trail.Color = ramp(C.RED, C.RED_DEEP)
		trail.Transparency = numbers({ 0, 0.45, 0.4, 0.65, 1, 1 })
		trail.WidthScale = numbers({ 0, 1, 1, 0.35 })
		trail.Enabled = false
		trail.Parent = a
		streak = { Trail = trail, Root = a, Tip = b, IsOn = false }
		streaks[index] = streak
	end
	if root and tip then
		-- Its outer half: from the root it was a sheet before her face.
		streak.Root.WorldPosition = root:Lerp(tip, 0.5)
		streak.Tip.WorldPosition = tip
	end
	if streak.IsOn == isOn then return end
	streak.IsOn = isOn
	streak.Trail.Enabled = isOn
end

type TShadow = { Part: Part, Picture: Decal, IsUp: boolean, Wide: number, Clear: number }
local shadow: TShadow? = nil
local function newShadow(): TShadow
	local part = dinoFx.HiddenPart("RedQueenShadow", Vector3.new(1, 0.05, 1))
	local picture = Instance.new("Decal")
	picture.Name = "Picture"
	picture.Face = Enum.NormalId.Top
	picture.Texture = SPRITES.SOFT
	picture.Color3 = Color3.new()
	picture.Parent = part
	part.Parent = Workspace
	return { Part = part, Picture = picture, IsUp = false, Wide = 0, Clear = -1 }
end

-- Her shadow on `floor` with her `over` it (nil: gone): soft and dark, on every device, so she is felt coming from behind.
function redQueenFx.Shadow(floor: Vector3?, over: number)
	if not floor then
		if shadow and shadow.IsUp then
			shadow.Part.CFrame = motorParts.PARK
			shadow.IsUp = false
		end
		return
	end
	local cast = shadow or newShadow()
	shadow = cast
	cast.IsUp = true
	cast.Part.CFrame = CFrame.new(floor + UP * 0.06)

	-- In steps: a Size write rebuilds it.
	local high = math.clamp(over / Tune.SHADOW_HIGH, 0, 1)
	local wide = math.round(Tune.SHADOW.Min + (Tune.SHADOW.Max - Tune.SHADOW.Min) * high)
	if cast.Wide ~= wide then
		cast.Wide = wide
		cast.Part.Size = Vector3.new(wide, 0.05, wide)
	end
	local clear = Tune.SHADOW_CLEAR + 0.4 * math.round(high * 32) / 32
	if cast.Clear == clear then return end
	cast.Clear = clear
	cast.Picture.Transparency = clear
end

-- ============================== Her fall ==============================

-- All of her on the floor at once, at `floor` in `color`, flung down it along `way`: the most this fight does to a floor.
function redQueenFx.Crash(floor: Vector3, normal: Vector3, color: Color3, way: Vector3)
	-- No square of light rolled out over the floor: this near the lens it is a red wall, and what rolls out is the floor.
	spiderFx.Slam(floor, normal, color, Tune.CRASH_SIZE, nil, true)
	throwSteel(floor + way * 5 + UP, way + UP * 0.7, { { "Earth", 40 }, { "Cloud", 9 } })
	throwSteel(floor - way * 4 + UP, UP, { { "Earth", 24 }, { "Cloud", 7 }, { "Hot", 14 } })
	spiderFx.Shiver(floor, 46)
	if not creatureFx.IsNear(floor, Tune.SEEN) then return end

	-- A wall of dust driven out from under her, the most of it on ahead of her.
	for i = 1, Tune.WALL do
		local angle = i / Tune.WALL * math.pi * 2
		local out = around(angle)
		throwSteel(floor + out * 9 + UP, out + way * 0.4 + UP * 0.35, { { "Cloud", 4 }, { "Earth", 3 } })
	end

	local solid = dinoFx.SolidShare()
	local count = math.round(Tune.TEARS * solid)
	local turn = random:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local angle = turn + (i + random:NextNumber(-0.3, 0.3)) / count * math.pi * 2
		local out = around(angle)
		local far = random:NextNumber(Tune.TEAR_FAR.Min, Tune.TEAR_FAR.Max)
		spiderFx.Fissure(floor + out * 5, floor + out * far, color, Tune.TEAR_SECONDS)
	end
	-- The floor stands up round where she lies, never under her: two rings of slabs, the outer one a moment behind.
	local rubble = creatureFx.Rubble()
	for ring, radius in Tune.CRATER do
		local slabs = math.round(Tune.CRATER_SLABS * ring * solid)
		for i = 1, slabs do
			local angle = turn + (i + random:NextNumber(-0.25, 0.25)) / slabs * math.pi * 2
			local out = around(angle)
			local spot = floor + out * (radius + random:NextNumber(-1.2, 1.2))
			brokenFloor.Push(
				creatureFx.Slabs(),
				rubble[random:NextInteger(#rubble - 1, #rubble)],
				color,
				spot,
				spot + out + UP * random:NextNumber(0.7, 1.4),
				(ring - 1) * 0.05,
				Tune.CRATER_HOLD * random:NextNumber(0.8, 1.2)
			)
		end
	end
	local templates = chunkTemplates
	if #templates == 0 then
		templates = dinoFx.Chunks("RedQueenChunk", CHUNK_SIZES :: any)
		chunkTemplates = templates
	end
	for _ = 1, thrownPieces.Allowed(chunks, math.round(Tune.CHUNKS * solid), creatureFx.DistanceTo(floor)) do
		local angle = random:NextNumber(0, math.pi * 2)
		local out = around(angle) + way * 0.6
		thrownPieces.Throw(
			chunks,
			templates[random:NextInteger(1, #templates)],
			color,
			floor + out * 3 + UP,
			out * random:NextNumber(12, 26) + UP * random:NextNumber(30, 52),
			floor.Y
		)
	end
	-- The whole cave takes it: the roof lets go of its dust, nearest first.
	for i = 1, Tune.ROOF_SPOTS do
		local share = i / Tune.ROOF_SPOTS
		local angle = turn + i * 2.4
		local spot = floor + around(angle) * (Tune.ROOF_OUT * math.sqrt(share))
		creatureFx.Later(0.08 + Tune.ROOF_SECONDS * share * share, function()
			local roof = sightCast(spot + UP * 6, UP * Tune.ROOF)
			if roof then throwRoof(roof.Position - UP, -UP, { { "Dust", 4 }, { "Grit", 12 } }) end
		end)
	end
end

-- Her belly after her shoulder, on the same floor: a second blow, all dust.
function redQueenFx.Belly(floor: Vector3)
	dustRing(floor, 8, 3)
	throwSteel(floor + UP, UP, { { "Earth", 18 }, { "Cloud", 6 } })
end

-- What she ploughs up as she skids: `at` the floor before her, in `color`, `share` of the way through the skid (the heap
-- grows as she slows), `owed` studs since the last row; answers what is left of it.
function redQueenFx.Plough(at: Vector3, color: Color3, way: Vector3, share: number, owed: number): number
	if owed < Tune.HEAP_EVERY then return owed end
	if not creatureFx.IsNear(at, Tune.SEEN) then return 0 end
	local side = way:Cross(UP)
	local rubble = creatureFx.Rubble()
	local count = math.round((4 + 4 * share) * math.max(fxBudget.Share(), 0.5))
	local wide = Tune.HEAP_WIDE * (0.6 + 0.4 * share)
	for i = 1, count do
		local across = if count > 1 then (i - 1) / (count - 1) * 2 - 1 else 0
		local size = math.clamp(math.round(1.6 + share * 2 + random:NextNumber(-0.6, 0.9)), 1, #rubble)
		-- A bow round her head, its ends drawn back along her sides, every slab leaning away from her.
		local spot = at + side * (across * wide) - way * (across * across * 5) + way * random:NextNumber(-0.8, 0.8)
		brokenFloor.Push(
			creatureFx.Slabs(),
			rubble[size],
			color,
			spot,
			spot + UP * 0.9 + way + side * across,
			0,
			Tune.HEAP_HOLD * random:NextNumber(0.8, 1.2)
		)
	end
	for _, sign in { -1, 1 } do
		local out = side * sign
		throwSteel(
			at + out * wide * 0.7 + UP * 0.6,
			out * 0.8 + way * 0.6 + UP * 0.7,
			{ { "Earth", 6 }, { "Cloud", 2 } }
		)
	end
	return owed - Tune.HEAP_EVERY
end

-- Her weight let down on `floor`, or what she drove before her settling as she stops: dust pressed out, and no light.
function redQueenFx.Settle(floor: Vector3)
	dustRing(floor, 6, 2)
	throwSteel(floor + UP, UP, { { "Cloud", 5 }, { "Earth", 8 } })
end

-- ============================== Each frame ==============================

local function newLamp(): PointLight
	local made = Instance.new("PointLight")
	made.Color = C.RED
	made.Shadows = false
	made.Range = Tune.LAMP_RANGE
	made.Parent = creatureFx.NewHost("RedQueenLamp")
	return made
end

-- Her light, at `heart` (nil: going out where it was), `dt` on. A soft one, never a disc on the floor under her.
function redQueenFx.Lamp(heart: Vector3?, dt: number)
	local want = if heart then 1 else 0
	local now = lit + math.clamp(want - lit, -dt / Tune.LAMP_SECONDS, dt / Tune.LAMP_SECONDS)
	if now <= 0 and lit <= 0 then return end
	local light = lamp or newLamp()
	lamp = light
	if heart then (light.Parent :: Attachment).WorldPosition = heart end
	if now == lit then return end
	lit = now
	light.Brightness = Tune.LAMP * smooth(now)
	light.Enabled = now > 0
end

-- Everything of hers let go of at once: she is dead, or her fight is over.
function redQueenFx.LetGo()
	while line or leaving do
		redQueenFx.Drop(30)
	end
	redQueenFx.Streak(1, nil, nil)
	redQueenFx.Streak(2, nil, nil)
	redQueenFx.Shadow(nil, 0)
end

local function stepLine(held: TLine, dt: number)
	held.Age += dt
	local body = held.Body()
	if not body then
		redQueenFx.Drop(20)
		return
	end
	held.Last = body
	layLine(held, body)
end

-- Once a frame after her bones are posed: `dt` of the enemies' time.
function redQueenFx.Step(dt: number)
	for n = #spent, 1, -1 do
		local thread = spent[n]
		thread.Frames -= 1
		if thread.Frames > 0 then continue end
		spiderFx.FreeThreads(thread.Movers)
		table.remove(spent, n)
	end
	-- The older first: with nothing to hang from, Drop lets go of that one.
	local older, newer = leaving, line
	if older then stepLine(older, dt) end
	if newer then stepLine(newer, dt) end
	if #loose > 0 then stepLoose(dt) end
	thrownPieces.Step(chunks, TimeCore.TimeScale * TimeCore.EnemyTimeScale)
end

return redQueenFx
