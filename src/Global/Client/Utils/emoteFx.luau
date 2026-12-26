-- What every emote but the dap throws (EmotesController/Show), in both places: the Decoy's dances and rock, paper,
-- scissors. The house look alone (VFX.md 30), its layers an upgrade's on the body (VFX.md 39): square rings lying on
-- the floor and climbing the body, a white-hot heart, studded cubes, dust. The daps' painted spikes (dapRays) are the
-- 67's too, once a round, and no other's.
-- 67: a 6 and a 7 popped off each hand as it tops, more and more of them as it speeds up, and the whole number over the
-- last trade in a burst of spikes. Gangnam Style: a dance floor of nine tiles lit under every beat, a rope off the
-- lasso, blocks off each kick. The Dab: both arms' way left in the air, and one hit off the hand thrown up.
-- Told where it is in a dance each frame, it plays what has gone by since the last one, so any frame rate has every beat.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local dapKit = require(script.Parent.dapKit)
local dapRays = require(script.Parent.dapRays)
local emoteLayers = require(script.Parent.emoteLayers)
local fxBudget = require(script.Parent.fxBudget)
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)

local emoteFx = {}

local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
-- The pistol kit's (Assets/effects/pistol/images.json).
local SOFT = "rbxassetid://131076345923453"
local FRAME = "rbxassetid://95964908646384"
local FAT_FRAME = "rbxassetid://75984748419851"
local numbers = dapKit.Numbers

-- Changed by the films alone, to the pictures on the disk (Assets/effects/dance).
emoteFx.Art = {
	Six = "rbxassetid://86988403183458",
	Seven = "rbxassetid://89548610348280",
	Both = "rbxassetid://82392878245218",
	Floor = "rbxassetid://75837349342211",
}

type THue = emoteLayers.THue
local hue, cubes, heart = emoteLayers.Hue, emoteLayers.Cubes, emoteLayers.Heart
local GOLD, PINK, BLUE, VIOLET =
	hue(rgb(255, 193, 59)), hue(rgb(255, 84, 160)), hue(rgb(56, 184, 250)), hue(rgb(140, 92, 255))
local LAMPS = table.freeze({ PINK, BLUE, GOLD, VIOLET })

local Tune = table.freeze({
	-- The Dab: wound back until the one, hit at the other (Bodies/Moves has its way there).
	DAB_WOUND = 0.1,
	DAB_LANDS = 0.24,
	-- A number starts this far over the palm, and at the blur is this much of its size.
	OVER = 0.9,
	SMALL = 0.7,
	-- How long it is up and how fast it leaves, at the start and at the blur: a slow one there stood on the last, and a
	-- stack of numbers is no number.
	UP = NumberRange.new(0.28, 0.6),
	OUT = NumberRange.new(9, 17),
	-- The whole number stands this far over the feet; its two rings start up the body this long before it.
	HEAD = 9.2,
	CLIMBS = table.freeze({ 0.36, 0.22 }),
	-- Its burst stands this far over where it starts (it drifts up). Of a crowd's on one beat only this many go off,
	-- but for the one the lens is on: more would take the spikes a dap needs. None past FAR.
	BURST_UP = 0.6,
	BURSTS = 2,
	BURST_SECONDS = 0.5,
	MINE = 8,
	FAR = 150,
	-- Beats of Gangnam Style: from which to which the lasso turns and the kicks go (decoyPose), of a round's twelve.
	LASSO = table.freeze({ 4, 8 }),
	KICKS = table.freeze({ 8, 12 }),
	ROUND = 12,
	-- What lies on the floor lies this far over it.
	LYING = 0.06,
	-- Longer than this between two frames and what went by is not played late.
	STALE = 0.5,
	-- A kick is heard from this far into its beat (its cue starts before the leg is out), and the Dab's arms coming
	-- down at this many seconds. A number of 67 climbs this much in speed by the blur, and loses this many dB.
	KICK_HEARD = 0.236,
	DAB_DOWN = 1.7,
	DAB_DOWN_VOLUME = 0.7,
	NUMBER_CLIMB = 0.35,
	NUMBER_DROP = 3,
})
local NUMBER_LIFE = table.freeze({ 0, 0.5, 0.1, 2.7, 0.2, 2.1, 0.7, 2.1, 1, 0 })
-- White, gold, then blue on the 6's side and pink on the 7's, all of it well behind the number: a picture this near to what
-- is solid is faded by the engine.
local BURST: { dapRays.TRing } = {
	{ Color = "White", Count = 10, Long = 6, Second = 0.7, Back = 5, Hold = 0.24 },
	{ Color = "Flash", Count = 14, Long = 9, Second = 0.72, Back = 5.7, Hold = 0.26 },
	{ Color = "Sea", Other = "Hot", Count = 16, Long = 12, Second = 0.76, Back = 6.4, Hold = 0.24, Delay = 0.02 },
}

type TDancer = emoteLayers.TDancer
type TPlay = emoteLayers.TPlay
-- Kept by the caller, one a dancer: where in it the last frame was, and where its limbs were.
export type TDance = { Was: number?, Limbs: { [string]: Vector3 }? }

local numberPool = dapKit.NewPool(16, function(make)
	for name, texture in { Six = emoteFx.Art.Six, Seven = emoteFx.Art.Seven } do
		local one = dapKit.Drawn(make, name, texture, NUMBER_LIFE :: any, 0.6, 1.2)
		one.Speed, one.Drag = NumberRange.new(9), 4.5
		one.SpreadAngle = Vector2.new(5, 5)
		one.Rotation, one.RotSpeed = NumberRange.new(-9, 9), NumberRange.new(-14, 14)
	end
end)
local bothPool = dapKit.NewPool(2, function(make)
	local life = { 0, 1, 0.08, 5.6, 0.16, 4.1, 0.8, 4.3, 1, 0 }
	local both = dapKit.Drawn(make, "Both", emoteFx.Art.Both, life, 1.1, 1)
	both.Speed, both.Drag = NumberRange.new(4), 5
end)
-- Off a hand or a foot, thrown along `way`.
local hitPool = dapKit.NewPool(16, function(make)
	heart(make, 1.9)
	cubes(make, "Flecks", {
		Size = 0.85,
		Life = NumberRange.new(0.35, 0.65),
		Speed = NumberRange.new(14, 30),
		Spread = 34,
		Drag = 4.5,
		Lift = -8,
	})
	local puffs = emoteLayers.Dust(make, "Dust", 1, NumberRange.new(4, 9), 80, NumberRange.new(0.35, 0.55))
	puffs.Color = ColorSequence.new(rgb(232, 222, 210))
end)
local floorPool = dapKit.NewPool(8, function(make)
	-- Nine tiles, whole at once and gone as the next beat lights.
	local tiles = dapKit.Flat(make, "Tiles", emoteFx.Art.Floor, { 0, 8.6, 0.12, 9.6, 1, 9.2 }, 0.62, 0)
	tiles.Transparency = numbers({ 0, 0, 0.35, 0.12, 0.7, 0.5, 1, 1 })
	tiles.LightEmission, tiles.Brightness = 0.1, 1.15
	local wash = dapKit.Flat(make, "Wash", SOFT, { 0, 6.5, 1, 9 }, 0.42, 0.1)
	wash.Transparency = numbers({ 0, 0.35, 0.3, 0.55, 1, 1 })
	emoteLayers.Ring(make, "Frame", FRAME, { 0, 1.8, 0.25, 6.4, 1, 8.2 }, 0.42, 0.5, 1.6)
	-- Out low, then pulled up: they stand round the body as a column.
	cubes(make, "Rise", {
		Size = 0.8,
		Life = NumberRange.new(0.6, 0.95),
		Speed = NumberRange.new(5, 9),
		Spread = 70,
		Drag = 3,
		Lift = 20,
	})
end)
-- Up the body in a third of a second and closed over the head.
local climbPool = dapKit.NewPool(6, function(make)
	local climb = emoteLayers.Ring(make, "Climb", FAT_FRAME, { 0, 5.2, 0.5, 4.3, 1, 2.2 }, 0.36, 0.5, 1.6)
	climb.Speed, climb.Drag = NumberRange.new(21), 3.6
	climb.Brightness = 1.7
end)
-- Over a head or a raised hand: a halo, cubes straight up out of it and a crown's points.
local crownPool = dapKit.NewPool(3, function(make)
	heart(make, 1.9)
	emoteLayers.Ring(make, "Halo", FAT_FRAME, { 0, 1.2, 0.25, 3.9, 1, 4.8 }, 0.34, 0.5, 1.6)
	cubes(make, "Spout", {
		Size = 1,
		Life = NumberRange.new(0.55, 0.9),
		Speed = NumberRange.new(16, 30),
		Spread = 16,
		Drag = 4.5,
		Lift = 1,
	})
	cubes(make, "Sparks", {
		Size = 0.85,
		Life = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(10, 21),
		Spread = 80,
		Drag = 4.5,
		Lift = 4,
	})
end)

-- The pools a dance throws from, built ahead of it.
function emoteFx.Warm(name: string)
	local pools = if name == "SixSeven"
		then { numberPool, bothPool, hitPool, climbPool, crownPool, floorPool }
		elseif name == "RockPaperScissors" then { hitPool, climbPool, crownPool }
		else { floorPool, hitPool, emoteLayers.TrailPool }
	for _, pool in pools do
		dapKit.Warm(pool)
	end
	if name == "SixSeven" then dapRays.Warm(BURST, true) end
end

local function hit(at: Vector3, way: Vector3, color: THue, count: number, isHot: boolean)
	local copy = dapKit.Take(hitPool, at, way)
	copy.Layers.Flecks.Color, copy.Layers.Core.Color = color.Paint, color.Light
	dapKit.Throw(copy, { Flecks = count, Core = if isHot then 1 else 0 }, at)
end

local function dustAt(at: Vector3, count: number)
	dapKit.Throw(dapKit.Take(hitPool, at), { Dust = count }, at)
end

local function rise(at: Vector3, layers: dapKit.TLayers, color: THue, count: number)
	layers.Rise.Color = color.Paint
	fxBudget.Emit(layers.Rise, count, at)
end

local function lit(feet: Vector3, color: THue, risen: number)
	local at = feet + UP * Tune.LYING
	local layers = dapKit.Take(floorPool, at).Layers
	layers.Wash.Color, layers.Frame.Color = color.Wash, color.Light
	fxBudget.Emit(layers.Wash, 1, at)
	fxBudget.Emit(layers.Frame, 1, at)
	rise(at, layers, color, risen)
end

local function tiled(feet: Vector3, color: THue, risen: number)
	local at = feet + UP * Tune.LYING
	local layers = dapKit.Take(floorPool, at).Layers
	layers.Tiles.Color = color.Wash
	fxBudget.Emit(layers.Tiles, 1, at)
	rise(at, layers, color, risen)
end

local function climb(feet: Vector3, color: THue)
	local copy = dapKit.Take(climbPool, feet + UP * 0.2)
	copy.Layers.Climb.Color = color.Light
	fxBudget.Emit(copy.Layers.Climb, 1, feet)
end

local function trail(dance: TDance, limb: string, at: Vector3, color: THue, dt: number)
	local limbs = dance.Limbs or {}
	dance.Limbs = limbs
	emoteLayers.Trail(limbs, limb, at, color, dt)
end

-- ============================== Rock, paper, scissors ==============================

-- A hand shown, in its player's `color`.
function emoteFx.Shown(at: Vector3, color: Color3)
	hit(at, UP, hue(color), 6, true)
end

-- The hand that won, held up at `at` over its player's `feet`: gold up the body and out of the hand.
function emoteFx.Won(at: Vector3, feet: Vector3)
	climb(feet, GOLD)
	local layers = dapKit.Take(crownPool, at).Layers
	layers.Core.Color = GOLD.Light
	fxBudget.Emit(layers.Core, 1, at)
	layers.Spout.Color, layers.Sparks.Color = GOLD.Paint, GOLD.Paint
	fxBudget.Emit(layers.Spout, 8, at)
	fxBudget.Emit(layers.Sparks, 7, at)
end

-- ============================== The dances ==============================

-- A hand tops: `side` 1 the right, 2 the left, `share` of the way to the blur. The 6 is off whichever hand is on the left
-- of the screen, so it reads 67 from the front and to whoever dances it.
local function weigh(dancer: TDancer, side: number, share: number, play: TPlay)
	local palm = dancer.Palms[side]
	local at = palm + UP * Tune.OVER * dancer.Scale
	local copy = dapKit.Take(numberPool, at)
	local across = Workspace.CurrentCamera.CFrame.RightVector:Dot(dancer.Palms[1] - dancer.Palms[2])
	local isSix = (across < 0) == (side == 1)
	local layer = if isSix then copy.Layers.Six else copy.Layers.Seven
	layer.Size = numbers(NUMBER_LIFE :: any, dancer.Scale * (1 - (1 - Tune.SMALL) * share))
	layer.Lifetime = NumberRange.new(Tune.UP.Max + (Tune.UP.Min - Tune.UP.Max) * share)
	layer.Speed = NumberRange.new(Tune.OUT.Min + (Tune.OUT.Max - Tune.OUT.Min) * share)
	fxBudget.Emit(layer, 1, at)
	hit(palm, UP, if isSix then BLUE else PINK, if share < 0.6 then 4 else 2, false)
	local late = share * share
	play(if isSix then "Six" else "Seven", palm, 10 ^ (-Tune.NUMBER_DROP * late / 20), 1 + Tune.NUMBER_CLIMB * late)
end

local function sixSeven(dancer: TDancer, was: number, play: TPlay)
	-- The right hand tops a quarter into a trade, the left three quarters in.
	local from, to = decoyPose.Trades(was, dancer.Round), decoyPose.Trades(dancer.At, dancer.Round)
	local share = dancer.At / dancer.Round
	if math.floor(to - 0.25) > math.floor(from - 0.25) then weigh(dancer, 1, share, play) end
	if math.floor(to - 0.75) > math.floor(from - 0.75) then weigh(dancer, 2, share, play) end
	for k, before in Tune.CLIMBS do
		local due = dancer.Round - before
		if was >= due or dancer.At < due then continue end
		climb(dancer.Feet, if k == 1 then BLUE else PINK)
		-- It rises with the rings and slams with the number.
		if k == 1 then play("Both", dancer.Feet + UP * 4 * dancer.Scale) end
	end
end

local burstAt, bursts = 0, 0

local function burst(at: Vector3, scale: number)
	local camera = Workspace.CurrentCamera
	if (camera.CFrame.Position - at).Magnitude > Tune.FAR then return end
	local now = os.clock()
	if now - burstAt > Tune.BURST_SECONDS then
		burstAt, bursts = now, 0
	end
	local isMine = ((camera.Focus.Position - at) * FLAT).Magnitude < Tune.MINE
	if bursts >= Tune.BURSTS and not isMine then return end
	bursts += 1
	dapRays.Burst(at, BURST, scale, camera.CFrame.RightVector)
end

-- The last trade of a round: the whole of it, over their head.
local function sixSevenOver(dancer: TDancer)
	local at = dancer.Feet + UP * Tune.HEAD * dancer.Scale
	fxBudget.Emit(dapKit.Take(bothPool, at).Layers.Both, 1, at)
	burst(at + UP * Tune.BURST_UP * dancer.Scale, dancer.Scale)
	lit(dancer.Feet, BLUE, 0)
	for k, color in { BLUE, PINK } do
		local layers = dapKit.Take(crownPool, at - UP * 2 * dancer.Scale).Layers
		layers.Sparks.Color, layers.Spout.Color = color.Paint, color.Paint
		fxBudget.Emit(layers.Sparks, 9, at)
		if k == 1 then continue end
		layers.Halo.Color = color.Light
		fxBudget.Emit(layers.Halo, 1, at)
	end
end

local function beat(dancer: TDancer, count: number, play: TPlay)
	-- A new move of the three: a bigger one.
	local isNew = count % 4 == 0
	tiled(dancer.Feet, LAMPS[count % #LAMPS + 1], if isNew then 9 else 4)
	play(if isNew then "BeatNew" else "Beat", dancer.Feet)
	for _, sole in dancer.Soles do
		dustAt(sole, 2)
	end
end

local function gangnam(dance: TDance, dancer: TDancer, was: number, dt: number, play: TPlay)
	local each = decoyPose.BEAT_SECONDS
	local from, now = was / each, dancer.At / each
	if math.floor(now) > math.floor(from) then beat(dancer, math.floor(now), play) end
	local move = now % Tune.ROUND
	if move > Tune.LASSO[1] and move < Tune.LASSO[2] then
		trail(dance, "Rope", dancer.Palms[1], GOLD, dt)
		if math.floor(now) > math.floor(from) then play("Lasso", dancer.Palms[1]) end
		return
	end
	if move < Tune.KICKS[1] then
		dance.Limbs = nil
		return
	end
	local heard = Tune.KICK_HEARD
	if math.floor(now - heard) > math.floor(from - heard) then play("Kick", dancer.Feet) end
	local side = if move % 4 < 2 then 1 else 2
	local sole = dancer.Soles[side]
	local color = LAMPS[math.floor(now) % #LAMPS + 1]
	if move % 1 < 0.5 then
		trail(dance, `Sole{side}`, sole, color, dt)
	else
		dance.Limbs = nil
	end
	if math.floor(now - 0.5) <= math.floor(from - 0.5) then return end
	-- A kick at its furthest: off that foot, the way it went.
	local way = (sole - dancer.Feet) * FLAT
	hit(sole, if way.Magnitude > 0.1 then way.Unit + UP * 0.5 else UP, color, 8, true)
	dustAt(sole, 2)
end

-- Both arms' way out, and the hit as they stop: off the hand thrown up, along its arm, and under both feet.
local function dab(dance: TDance, dancer: TDancer, was: number, dt: number, play: TPlay)
	if was < Tune.DAB_DOWN and dancer.At >= Tune.DAB_DOWN then play("Hand", dancer.Palms[2], Tune.DAB_DOWN_VOLUME) end
	if dancer.At > Tune.DAB_WOUND and was < Tune.DAB_LANDS then
		trail(dance, "Left", dancer.Palms[2], BLUE, dt)
		trail(dance, "Right", dancer.Palms[1], BLUE, dt)
	end
	if was >= Tune.DAB_LANDS or dancer.At < Tune.DAB_LANDS then return end
	local palm = dancer.Palms[2]
	hit(palm, palm - (dancer.Feet + UP * 4 * dancer.Scale), BLUE, 13, true)
	lit(dancer.Feet, BLUE, 6)
	for _, sole in dancer.Soles do
		dustAt(sole, 4)
	end
end

-- A dancer this frame. `dance` is the caller's to keep, one a dancer, new for each.
function emoteFx.Step(dance: TDance, dancer: TDancer, dt: number, play: TPlay)
	local was = dance.Was
	dance.Was = dancer.At
	if not was then
		if dancer.Name == "Gangnam" then beat(dancer, 0, play) end
		-- Its cue is the whole of it, from the arms wound back; one come upon half way is not heard.
		if dancer.Name == "Dab" and dancer.At < Tune.DAB_WOUND then play("Dab", dancer.Feet + UP * 4 * dancer.Scale) end
		return
	end
	if dancer.Name == "Dab" then
		dab(dance, dancer, was, dt, play)
		return
	end
	local isRound = dancer.At < was
	if (if isRound then dancer.At + dancer.Round - was else dancer.At - was) > Tune.STALE then return end
	if dancer.Name == "SixSeven" then
		if isRound then
			sixSevenOver(dancer)
		else
			sixSeven(dancer, was, play)
		end
		return
	end
	gangnam(dance, dancer, if isRound then was - dancer.Round else was, dt, play)
end

return emoteFx
