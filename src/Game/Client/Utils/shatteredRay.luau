-- The Core's turning light: his hand holds a prism up out of the lava, his core throws a ray into it (deepRay's, the Molten Giant's own), and what comes
-- out of it is a wall of light 70 studs long, which the hand turns round itself for three quarters of a circle or half of one, by the server's own numbers
-- (GiantCore.CoreLightTurn). What it will not cross lies in coreSafe's ground from the moment its first line is drawn; it ends in a splash of light, there or
-- on what shades from it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreLava = require(script.Parent.coreLava)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local deepBurn = require(script.Parent.deepBurn)
local deepCharge = require(script.Parent.deepCharge)
local deepLayers = require(script.Parent.deepLayers)
local deepPrism = require(script.Parent.deepPrism)
local deepRay = require(script.Parent.deepRay)
local lavaTouch = require(script.Parent.lavaTouch)
local shatteredBody = require(script.Parent.shatteredBody)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredFloor = require(script.Parent.shatteredFloor)
local shatteredTorn = require(script.Parent.shatteredTorn)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local shatteredRay = {}

local UP = Vector3.yAxis
local ID = "ShatteredPrism"

local RAY = GiantCore.Core.Ray
local Tune = table.freeze({
	-- How high over the floor it lies out of the prism, so far out of it.
	HIGH = 4,
	LEVELS = 6,
	TALL = 13,
	-- What it leaves, a quarter each: its two sides run beside the lines the light begins and ends along, this far off their middles (the light is 6
	-- wide), so it narrows to a point beside the prism; drawn from here to there, out of that point.
	SAFE_OFF = 4,
	SAFE_FROM = 3,
	SAFE_TO = 42,
	SHAKE_EVERY = 0.3,
	-- It ends where it meets a wall, a rock or a slab that stands, and this far into it.
	INTO = 1.5,
	BURN = "CoreRay",
	-- The cave is dark already.
	DIMS = 0.3,
	-- The charge's steps.
	STEPS = 3,
	-- Planted: how wide its foot is and how fast it comes down for what it lands in; a beat later his core's light answers, and is there after another.
	FOOT = 4.2,
	LANDS = 120,
	-- The ring that runs out from it: over the floor by its blocks, over lava by a low wave so far out, so many of them round it, at this pace.
	RUNS = 46,
	RUNS_TO = 27,
	WAVES = table.freeze({ 10, 18 }),
	WAVES_ROUND = 5,
	WAVE = 1.8,
	WAVE_HARD = 26,
	ANSWERS = 0.13,
	REACHES = 0.09,
	-- How hard it goes through his stones, studs a second.
	SHOCK = 46,
})

local ray = deepRay.New()
local boneOf: ((name: string) -> CFrame?)? = nil
local palmOf: ((side: string) -> CFrame?)? = nil
-- Which hand has it.
local holds = "L"
local clock = 0
local random = Random.new()
local drawn: { From: number, Way: number, FiresAt: number, EndsAt: number, IsHalf: boolean, IsOut: boolean }? = nil
local isHeld = false
local standsAt = Vector3.zero
local groundY = 0
local poolAt = Vector3.zero
local shakesAt = 0
-- How long it draws in, and which of the charge's steps it is in: 0 before it.
local charges, step = 0, 0

-- `pool`: the middle of his, on the floor.
function shatteredRay.SetHost(bone: (name: string) -> CFrame?, palm: (side: string) -> CFrame?, pool: Vector3)
	boneOf, palmOf, groundY, poolAt = bone, palm, pool.Y, pool
end

-- Hand `side` has it from now on (nil: the one that had it): it is drawn up out of the lava with it. Not any more: it is under, and gone (no other prism stands in his fight).
function shatteredRay.Hold(isOn: boolean, side: string?)
	holds = side or holds
	if isHeld and not isOn then deepPrism.Clear() end
	isHeld = isOn
end

-- The prism in the left palm (Assets/models/Bosses/ShatteredGiant/moves/prism.json).
local HELD = CFrame.new(-2.2812, -2.6262, 1.1462, 0, -1, 0, 0.0499, 0, -0.9988, 0.9988, 0, 0.0499)
-- And in the right, which is the left's mirror.
local HELD_RIGHT = CFrame.new(2.2812, -2.6262, 1.1462, 0, 1, 0, -0.0499, 0, -0.9988, -0.9988, 0, 0.0499)

local function heldAt(): CFrame?
	local palm = if palmOf then palmOf(holds) else nil
	return if palm then palm * (if holds == "R" then HELD_RIGHT else HELD) else nil
end

local function middleOf(): Vector3?
	local held = heldAt()
	return if held then held.Position else nil
end

-- The point of the one in his hand, `over` studs along it from its middle (6.5 its point, -6.5 its foot).
function shatteredRay.Along(over: number): Vector3?
	local held = if isHeld then heldAt() else nil
	return if held then held * Vector3.new(0, over, 0) else nil
end

-- It comes up through the floor, point first: what it breaks out of is thrown the way it goes.
function shatteredRay.Out()
	local tip = shatteredRay.Along(6.5)
	if not tip then return end
	local _, floor = coreGiantGround.At(tip + UP * 6)
	local at = floor or Vector3.new(tip.X, groundY, tip.Z)
	local _, isLava = coreLava.Under(at.X, at.Z)
	if not isLava then shatteredFloor.Through(at, 0.9, true) end
	shatteredBurst.Throw(at + UP * 2, UP, { { "VioletStreaks", 7 }, { "Violet", 8 }, { "Splinters", 8 } })
	creatureFx.Shake(at, 1.2, 100)
end

-- What it struck runs out over the lava: a wave of it after another, where there is some.
local function runOut(at: Vector3)
	for _, out in Tune.WAVES do
		creatureFx.Later(out / Tune.RUNS, function()
			local turn = random:NextNumber(0, 2 * math.pi)
			for index = 1, Tune.WAVES_ROUND do
				local angle = turn + index / Tune.WAVES_ROUND * 2 * math.pi
				lavaTouch.Land(at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out, Tune.WAVE, Tune.WAVE_HARD)
			end
		end)
	end
end

-- He plants it: all of the hand's weight comes down on its foot. The floor answers, chips fly off it, it is white from end to end and rings; then his core
-- lights up for it, and its light is seen to run over.
function shatteredRay.Plant()
	local foot = shatteredRay.Along(-6)
	if not foot then return end
	local color, floor = coreGiantGround.At(foot + UP * 6)
	local at = floor or Vector3.new(foot.X, groundY, foot.Z)
	-- (Neither stands a block where there is lava.)
	shatteredFloor.Crown(at, 2.4, 8, 5.4, 1.1)
	shatteredFloor.Ripple(at, 8.2, Tune.RUNS_TO, Tune.RUNS, 4)
	runOut(at)
	if not lavaTouch.Land(at, Tune.FOOT, Tune.LANDS) then
		shatteredBurst.Throw(at + UP, UP, { { "Grit", 22 }, { "Dust", 8 } })
		coreGiantFx.Palm(at, color, 0.9)
	end
	coreGiantFx.Shatter(at + UP * 2.4, UP, 2)
	coreGiantFx.Flash(at + UP * 6, 0.8, 58, 0.45, true)
	creatureFx.Shake(at, 4.2, 160)
	deepPrism.Ring(ID)
	shatteredBody.Shock(at, Tune.SHOCK)
	creatureFx.Later(Tune.ANSWERS, function()
		local heart = if boneOf and isHeld then boneOf("Heart") else nil
		local middle = middleOf()
		if not heart or not middle then return end
		local way = middle - heart.Position
		coreGiantFx.Flash(heart.Position, 0.7, 50, 0.5)
		deepLayers.Throw(
			heart.Position + way.Unit * 4,
			way,
			{ { "Heart", 1 }, { "Bars", 6 }, { "DarkBars", 3 }, { "Streaks", 9 } }
		)
		creatureFx.Later(Tune.REACHES, function()
			local there = if isHeld then middleOf() else nil
			if not there then return end
			deepPrism.Catch(ID, 0.3)
			deepLayers.Throw(there, UP, { { "Glint", 1 }, { "Halo", 1 }, { "Glints", 9 }, { "Pops", 4 } })
		end)
	end)
end

-- The quarter `index` (1 or 2) behind the first line `from` of a light at `at` that goes round `way`: the second as far as his pool.
function shatteredRay.Safe(at: Vector3, from: number, way: number, index: number): (coreSafe.TShape, CFrame)
	local first, last = math.pi / 2 * (index - 1), math.pi / 2 * index
	if index == 2 then
		local far = ((poolAt - at) * Vector3.new(1, 0, 1)).Magnitude
		last = math.min(last, math.pi - math.asin(math.min(GiantCore.POOL_RADIUS / math.max(far, 1), 1)))
	end
	local half = (last - first) / 2
	local wide = 2 * math.tan(half)
	local out = Tune.SAFE_OFF / math.sin(half) + Tune.SAFE_FROM
	return {
		Kind = "Wedge",
		Long = Tune.SAFE_TO - Tune.SAFE_FROM,
		Near = wide * Tune.SAFE_FROM,
		Far = wide * Tune.SAFE_TO,
	},
		CFrame.new(at.X, groundY + 2, at.Z) * CFrame.Angles(0, from - way * (first + half), 0) * CFrame.new(0, 0, out)
end

-- Its first line out of the prism, which stands at `at`, along `from` (yaw in the world): light in it `seconds` from now (0 or less: that long lit
-- already), then round `way` (1 to his left, -1 to his right), half round when `isHalf`, as GiantCore.CoreLightTurn has it.
function shatteredRay.Draw(at: Vector3, from: number, way: number, isHalf: boolean, seconds: number)
	local burns = RAY.Over - RAY.Fire
	standsAt = at
	drawn = {
		From = from,
		Way = way,
		IsHalf = isHalf,
		FiresAt = clock + seconds,
		EndsAt = clock + seconds + burns,
		IsOut = false,
	}
	local points = shatteredRay.Points(from)
	if not points then return end
	-- Out of his core into the prism, and out of that down to where it burns.
	deepRay.Draw(ray, points, math.max(seconds - deepRay.RUN, 0.1), { Bare = 1, Bends = { 3 } })
	charges, step = seconds - deepRay.RUN, 0
	if charges > 0.3 then deepCharge.Begin(points[2], points[4], Tune.DIMS) end
	-- What it never crosses, behind its first line: one quarter, or two of them.
	for index = 1, if isHalf then 2 else 1 do
		local shape, frame = shatteredRay.Safe(at, from, way, index)
		coreSafe.Show(`ShatteredRay{index}`, shape, frame, seconds + burns, seconds)
	end
end

local function hideSafe()
	coreSafe.Hide("ShatteredRay1")
	coreSafe.Hide("ShatteredRay2")
end

-- His core, the prism, and the map's edge along `yaw`: nil while either is not there.
function shatteredRay.Points(yaw: number): { Vector3 }?
	local heart = if boneOf then boneOf("Heart") else nil
	if not heart then return nil end
	-- Out of the prism as it is seen, or as it stands for who does not see his hand.
	local middle = middleOf() or standsAt + UP * Tune.TALL / 2
	local out = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local foot = Vector3.new(middle.X, groundY + Tune.HIGH, middle.Z)
	local far = RAY.Outer
	local hit = sightCast(foot + out * 6, out * far)
	if hit then far = (hit.Position - foot).Magnitude + Tune.INTO end
	far = math.min(far, shatteredTorn.Shade(foot, out) or far)
	-- He shades from it himself.
	local off = (heart.Position - foot) * Vector3.new(1, 0, 1)
	local ahead = off:Dot(out)
	local aside = (off - out * ahead).Magnitude
	if ahead > 0 and aside < GiantCore.BODY_RADIUS then
		far = math.min(far, ahead - math.sqrt(GiantCore.BODY_RADIUS ^ 2 - aside * aside))
	end
	far = math.max(far, 10)
	return { heart.Position, middle, foot + out * Tune.LEVELS, foot + out * far }
end

-- Where it ends it burns.
local function burnsOn(at: Vector3, way: Vector3)
	deepBurn.At(Tune.BURN, at, -way, 1)
end

-- Out: from the outside in, and nothing burns where it was.
local function cut()
	deepCharge.Clear()
	deepBurn.Out(Tune.BURN)
	deepRay.Cut(ray)
	shatteredBody.Light(nil)
	-- One that was only drawn is gone.
	if ray.Phase == "Drawn" then deepRay.Clear(ray) end
end

-- As the Molten Giant's own (moltenRay): what his core's charge is told this frame, nil while there is none.
local function charge(points: { Vector3 }, fires: number): deepCharge.TStep?
	if charges <= 0.3 then return nil end
	local draws = math.max(charges - deepRay.BREATH, 0.1)
	local gone = charges - fires
	local now = math.clamp(math.floor(gone / draws * Tune.STEPS) + 1, 1, Tune.STEPS)
	if now ~= step then
		step = now
		coreGiantFx.Flash(points[1], 0.2 * now, 24 + 6 * now, 0.5, true)
		creatureFx.Shake(points[1], 0.2 * now, 90)
	end
	return {
		Aim = CFrame.lookAt(points[1], points[2]),
		Share = math.clamp(gone / draws, 0, 1),
		Level = now,
		Hush = math.clamp((gone - draws) / deepRay.BREATH, 0, 1),
	}
end

function shatteredRay.Hurt(left: number)
	deepPrism.Hurt(ID, left)
end

-- The prism is broken in his hand: the light goes into it.
function shatteredRay.Break()
	local middle = deepPrism.Middle(ID)
	drawn, isHeld = nil, false
	cut()
	hideSafe()
	deepPrism.Burst(ID)
	if not middle then return end
	coreGiantFx.Shatter(middle, UP, 1)
	coreGiantFx.Flash(middle, 0.8, 60, 0.6)
	creatureFx.Shake(middle, 3, 130)
end

-- He breaks off: the light goes out, the prism stays in his hand until that is called off too (LetGo).
function shatteredRay.Stop()
	drawn = nil
	cut()
	deepPrism.Ray(ID, false)
	hideSafe()
end

-- His hand is called off it: it breaks where he held it up, and is only gone where it was under still, or again.
function shatteredRay.LetGo()
	local middle = deepPrism.Middle(ID)
	if middle and middle.Y > groundY then
		shatteredRay.Break()
		return
	end
	shatteredRay.Stop()
	shatteredRay.Hold(false)
end

function shatteredRay.Clear()
	shatteredRay.Hold(false)
	drawn = nil
	shatteredBody.Light(nil)
	deepCharge.Clear()
	deepBurn.Out(Tune.BURN)
	deepRay.Clear(ray)
	hideSafe()
end

-- Once a frame after he is posed, `dt` of the enemies' time; deepPrism.Step by its owner.
function shatteredRay.Step(dt: number)
	clock += dt
	deepRay.Step(ray, dt)
	if dt <= 0 then return end
	-- What was told of it the frame before.
	deepCharge.Step(dt)
	local held = heldAt()
	if isHeld and held then deepPrism.Carry(ID, held) end
	local running = drawn
	if not running then return end
	local turned = if running.IsOut
		then math.rad(GiantCore.CoreLightTurn(RAY.Fire + clock - running.FiresAt, running.IsHalf))
		else 0
	local points = shatteredRay.Points(running.From + running.Way * turned)
	if not points then
		shatteredRay.Clear()
		return
	end
	deepRay.Move(ray, points)
	if not running.IsOut then deepCharge.Tell(charge(points, running.FiresAt - deepRay.RUN - clock)) end
	if not running.IsOut then
		-- It takes the light a moment to run its way: it is at the map's edge as the server strikes.
		if clock < running.FiresAt - deepRay.RUN then return end
		running.IsOut = true
		shatteredBody.Light(function(): Vector3?
			return middleOf() or standsAt + UP * Tune.TALL / 2
		end)
		deepPrism.Ray(ID, true)
		deepCharge.Fire(CFrame.lookAt(points[1], points[2]))
		deepLayers.Throw(
			points[1],
			points[2] - points[1],
			{ { "Heart", 1 }, { "Bars", 5 }, { "DarkBars", 3 }, { "Streaks", 9 }, { "PixelsShade", 6 } }
		)
		deepRay.Fire(ray, function(index, at, way)
			deepLayers.Strike(at, UP * 0.5 - way, if index == 2 then 0.8 else 1)
		end, burnsOn)
		coreGiantFx.Flash(points[2], 0.8, 60, 0.6)
		creatureFx.Shake(points[2], 2.8, 160)
		return
	end
	if clock >= shakesAt then
		shakesAt = clock + Tune.SHAKE_EVERY
		creatureFx.Shake(points[3], 0.4, 90)
	end
	if clock < running.EndsAt then return end
	drawn = nil
	cut()
	deepPrism.Ray(ID, false)
	hideSafe()
end

-- One of its bursts' copies built a call, ahead of the fight: true once all are there.
shatteredRay.Warm = deepLayers.Warm

return shatteredRay
