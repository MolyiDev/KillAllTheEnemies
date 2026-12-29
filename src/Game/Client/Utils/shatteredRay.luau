-- The Core's turning light: his hand holds a prism up out of the lava, his core throws a ray into it (deepRay's, the Molten Giant's own), and what comes
-- out of it is a wall of light 70 studs long, which the hand turns round itself for three quarters of a circle or half of one, by the server's own numbers
-- (GiantCore.CoreLightTurn). What it will not cross lies in the honeycomb from the moment its first line is drawn; it ends in a splash of light, there or
-- on what shades from it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local deepPrism = require(script.Parent.deepPrism)
local deepRay = require(script.Parent.deepRay)
local shatteredTorn = require(script.Parent.shatteredTorn)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local shatteredRay = {}

local UP = Vector3.yAxis
local ID = "ShatteredPrism"

local RAY = GiantCore.Core.Ray
local Tune = table.freeze({
	-- How far out of the prism it burns, how high over the floor it lies there, and how far round it goes in all.
	FIRST = 44,
	HIGH = 4,
	TALL = 13,
	-- The quarter it leaves, drawn from here to there.
	SAFE_FROM = 8,
	SAFE_TO = 48,
	-- This share of it: its edges keep clear of the light where it begins and ends.
	SAFE_WIDE = 0.8,
	SHAKE_EVERY = 0.3,
	-- It ends where it meets a wall, a rock or a slab that stands, and this far into it.
	INTO = 1.5,
	LIT_EVERY = 0.16,
})

local ray = deepRay.New()
local boneOf: ((name: string) -> CFrame?)? = nil
local palmOf: (() -> CFrame?)? = nil
local clock = 0
local drawn: { From: number, Way: number, FiresAt: number, EndsAt: number, IsHalf: boolean, IsOut: boolean }? = nil
local isHeld = false
local standsAt = Vector3.zero
local groundY = 0
local shakesAt = 0
local litAt = 0

function shatteredRay.SetHost(bone: (name: string) -> CFrame?, palm: () -> CFrame?, floor: number)
	boneOf, palmOf, groundY = bone, palm, floor
end

-- The hand has it from now on: it is drawn up out of the lava with it. Not any more: it is under, and gone (no other prism stands in his fight).
function shatteredRay.Hold(isOn: boolean)
	if isHeld and not isOn then deepPrism.Clear() end
	isHeld = isOn
end

-- The prism in the left palm (Assets/models/Bosses/ShatteredGiant/moves/prism.json).
local HELD = CFrame.new(-2.2812, -2.6262, 1.1462, 0, -1, 0, 0.0499, 0, -0.9988, 0.9988, 0, 0.0499)

local function heldAt(): CFrame?
	local palm = if palmOf then palmOf() else nil
	return if palm then palm * HELD else nil
end

local function middleOf(): Vector3?
	local held = heldAt()
	return if held then held.Position else nil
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
	deepRay.Draw(ray, points, math.max(seconds, 0.1), { Bare = 1 })
	-- What it never crosses, behind its first line, an eighth of the round to each side of a middle: one such, or two of them.
	local wide = 2 * math.tan(math.pi / 4 * Tune.SAFE_WIDE)
	for index = 1, if isHalf then 2 else 1 do
		coreSafe.Show(
			`ShatteredRay{index}`,
			{
				Kind = "Wedge",
				Long = Tune.SAFE_TO - Tune.SAFE_FROM,
				Near = wide * Tune.SAFE_FROM,
				Far = wide * Tune.SAFE_TO,
			},
			CFrame.new(at.X, groundY + 2, at.Z)
				* CFrame.Angles(0, from - way * math.pi * (0.5 * index - 0.25), 0)
				* CFrame.new(0, 0, Tune.SAFE_FROM),
			seconds + burns
		)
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
	-- In two lengths: one that runs past the eye bends in it.
	return { heart.Position, middle, foot + out * 6, foot + out * math.min(Tune.FIRST, far * 0.6), foot + out * far }
end

-- Where it ends it is thrown back off what it burns.
local function splash(at: Vector3, way: Vector3)
	coreGiantLayers.Throw(at - way * 1.5, UP * 0.6 - way, {
		{ "VioletHit", 1 },
		{ "VioletBars", 4 },
		{ "VioletChips", 3 },
		{ "Embers", 2 },
	})
	if clock < litAt then return end
	litAt = clock + Tune.LIT_EVERY
	coreGiantLayers.Throw(at - way * 2, -way, {
		{ "VioletCore", 1 },
		{ "VioletGlow", 1 },
		{ "Violet", 5 },
		{ "VioletShade", 4 },
		{ "RockChips", 5 },
	})
end

function shatteredRay.Hurt(left: number)
	deepPrism.Hurt(ID, left)
end

-- The prism is broken in his hand: the light goes into it.
function shatteredRay.Break()
	local middle = deepPrism.Middle(ID)
	drawn, isHeld = nil, false
	deepRay.Cut(ray)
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
	deepRay.Cut(ray)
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
	deepRay.Clear(ray)
	hideSafe()
end

-- Once a frame after he is posed, `dt` of the enemies' time; deepPrism.Step by its owner.
function shatteredRay.Step(dt: number)
	clock += dt
	deepRay.Step(ray, dt)
	if dt <= 0 then return end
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
	if not running.IsOut then
		-- It takes the light a moment to run its way: it is at the map's edge as the server strikes.
		if clock < running.FiresAt - deepRay.RUN then return end
		running.IsOut = true
		deepPrism.Ray(ID, true)
		deepRay.Fire(ray, function(index, at, way)
			coreGiantLayers.Throw(
				at,
				way,
				{ { if index == 1 then "FireCore" else "VioletCore", 1 }, { "VioletBars", 10 }, { "Glints", 6 } }
			)
		end, splash)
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
	deepRay.Cut(ray)
	deepPrism.Ray(ID, false)
	hideSafe()
end

return shatteredRay
