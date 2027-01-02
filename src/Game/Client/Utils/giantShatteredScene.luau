-- The Shattered Giant's two scenes and The Core's on him: what is seen in them besides the fight's own telling of the same moves (shatteredShow), on the
-- clips' own beats. The lens, the place's light and the floor are giantLens's (Shared's giantSceneShattered and giantSceneCore).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local giantSceneShattered = require(ReplicatedStorage.Shared.Utils.giantSceneShattered)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantShow = require(script.Parent.coreGiantShow)
local giantLens = require(script.Parent.giantLens)
local giantSceneFx = require(script.Parent.giantSceneFx)
local lavaTouch = require(script.Parent.lavaTouch)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredCore = require(script.Parent.shatteredCore)
local shatteredShow = require(script.Parent.shatteredShow)

type TMarks = { [string]: number }
type TAt = (seconds: number, run: () -> ()) -> ()
type TSpot = giantSceneFx.TSpot

local V = Vector3.new
-- The middle of what is seen of each eye under his brow (Assets/effects/core/style/scenes/eyes_fit.py).
local EYES: { TSpot } =
	{ { Bone = "HeadL", Offset = V(2.21, 0.9, 5) }, { Bone = "HeadR", Offset = V(-3.31, 1.84, 5.55) } }
-- As his eyes lie in their halves (the mesh's own axes), a hair over them.
local LIDS: { giantSceneFx.TLid } = {
	{
		Bone = "HeadL",
		At = CFrame.fromMatrix(V(2.02, 0.79, 4.02), V(0.923, 0.339, 0.183), V(-0.33, 0.941, -0.077)),
		Size = V(3.62, 1.42, 2.44),
	},
	{
		Bone = "HeadR",
		At = CFrame.fromMatrix(V(-3.04, 1.88, 4.46), V(0.953, -0.252, -0.169), V(0.258, 0.966, 0.01)),
		Size = V(3.62, 1.42, 2.44),
	},
}
local HEART: TSpot = { Bone = "Heart", Offset = V(0, 0, 0) }

local MARKS: { [string]: TMarks } = {
	Rise = {
		Length = 18.5,
		Glow = 0.6,
		CoreOut = 1.7,
		HandsOut = 3,
		First = 4.2,
		Waist = 5.5,
		Spine = 5.9,
		Chest = 6.7,
		Shoulders = 7.2,
		Skull = 7.8,
		Whole = 8.1,
		Eyes = 8.55,
		-- His own: an eye, and the other.
		EyeL = 8.6,
		EyeR = 8.85,
		Strain = 9.9,
		Hush = 11.24,
		Break = 11.4,
		RoarFrom = 11.5,
		RoarTo = 14.1,
		Snap = 14.5,
	},
	Death = {
		Length = 15,
		Break = 0.1,
		-- Nothing holds him from here (shatteredShow's own Hold): the second hand is on it.
		Hold = 2.85,
		Slip1 = 3.5,
		Slip2 = 4.18,
		Slip3 = 4.7,
		Fall = 5.06,
		Caught = 5.62,
		-- His own: each hand on it, the breath, the burst, what lands, the hand that comes, and the last of it.
		Slap1 = 1.78,
		Slap2 = 2.85,
		Dark = 5.15,
		Burst = 5.6,
		Lands = 7.8,
		Edge = 8.8,
		Over = 10.26,
		Slap3 = 11.38,
		-- It is still; and then his eye.
		Dead = 12.15,
		Gone = 12,
		-- (Nothing of him goes under as he did.)
		Sink = 60,
	},
}
local MOVES: { [string]: (marks: TMarks, at: TAt, order: any) -> () } = {}

local function before(move: string, marks: TMarks, at: TAt, order: any)
	local own = shatteredShow.Own(move)
	if own then own(marks, at, order) end
end

-- The storm over him: a bolt at every flash of the place's light (giantSceneShattered.STORM).
local function storm(list: { { any } }, at: TAt)
	for _, one in list do
		at(one[1], function()
			for index = 3, #one do
				local bolt = one[index]
				giantSceneFx.Strike(bolt[1], bolt[2], bolt[3], bolt[4], 0.5)
			end
		end)
	end
end

-- What holds him, worked harder and harder: { seconds before he breaks, from, to }.
local ARCS: { { any } } = table.freeze({
	{ 1.3, "ShoulderL", "HeadL" },
	{ 1.1, "ChestR", "UpperArmR" },
	{ 0.92, "Spine", "CrownR" },
	{ 0.76, "HeadL", "HeadR" },
	{ 0.62, "ChestL", "ShoulderL" },
	{ 0.5, "Waist", "Spine" },
	{ 0.4, "ShoulderR", "HeadR" },
	{ 0.32, "ChestR", "Jaw" },
	{ 0.25, "CrownL", "ShoulderL" },
	{ 0.2, "HeadL", "ChestL" },
})
local THROWN = table.freeze({
	{ Turn = 8, Thick = 1.5, Long = 1 },
	{ Turn = 48, Thick = 1.2, Long = 1 },
	{ Turn = 88, Thick = 1.6, Long = 1 },
	{ Turn = 130, Thick = 1.2, Long = 1 },
	{ Turn = 172, Thick = 1.5, Long = 1 },
	{ Turn = 212, Thick = 1.2, Long = 0.8 },
	{ Turn = 252, Thick = 1.3, Long = 0.7 },
	{ Turn = 296, Thick = 1.2, Long = 0.7 },
	{ Turn = 334, Thick = 1.3, Long = 0.9 },
})

function MOVES.Rise(marks, at, order)
	before("Rise", marks, at, order)
	storm(giantSceneShattered.STORM, at)
	at(0.05, function()
		giantSceneFx.Lids(LIDS)
	end)
	at(marks.Whole, function()
		giantSceneFx.Lid(1, true, 0)
		giantSceneFx.Lid(2, true, 0)
	end)
	at(marks.EyeL, function()
		giantSceneFx.Lid(1, false, 0.12)
		giantSceneFx.Catch(EYES[1], 3.2, 0.5, true)
		giantSceneFx.EyesBurn(EYES)
	end)
	at(marks.EyeR, function()
		giantSceneFx.Lid(2, false, 0.12)
		giantSceneFx.Catch(EYES[2], 3.2, 0.5, true)
	end)
	at(marks.Strain + 0.1, function()
		if giantLens.IsOn() then coreGiantFx.BreatheIn(HEART, marks.Hush - marks.Strain - 0.1) end
	end)
	for _, arc in ARCS do
		at(marks.Break - arc[1], function()
			giantSceneFx.Arc(
				{ Bone = arc[2], Offset = Vector3.zero },
				{ Bone = arc[3], Offset = Vector3.zero },
				3,
				0.35
			)
		end)
	end
	at(marks.Break, function()
		giantSceneFx.RaysBurst(HEART, THROWN)
	end)
end

-- Where it bursts, whatever his bones do.
local MIDDLE: TSpot = { Bone = "Root", Offset = V(0, 17, 3) }
local ALL = table.freeze({
	{ Turn = 90, Thick = 2, Long = 1 },
	{ Turn = 62, Thick = 1.5, Long = 1 },
	{ Turn = 118, Thick = 1.5, Long = 1 },
	{ Turn = 30, Thick = 1.6, Long = 1 },
	{ Turn = 148, Thick = 1.6, Long = 1 },
	{ Turn = 2, Thick = 1.4, Long = 1 },
	{ Turn = 178, Thick = 1.4, Long = 1 },
	{ Turn = 212, Thick = 1.3, Long = 0.8 },
	{ Turn = 246, Thick = 1.2, Long = 0.7 },
	{ Turn = 292, Thick = 1.2, Long = 0.7 },
	{ Turn = 330, Thick = 1.3, Long = 0.8 },
})
-- Its beats (c_death.py's PUMPS), each a few thick rays out of it for as long as it lasts: { when, how hard, the rays }. Degrees as he is seen from ahead: 0 is
-- his left. The first hand cuts what came out on its side; then it is out between the fingers, thin, and thick on the other side; under both, slits; and then
-- through every gap, more with each.
local function ray(turn: number, thick: number, long: number, lasts: number): giantSceneFx.TRayWay
	return { Turn = turn, Thick = thick, Long = long, Lasts = lasts }
end
local PUMPS: { { any } } = table.freeze({
	{ 0.62, 0.3, {} },
	{ 1.02, 0.5, { ray(114, 2.8, 1, 0.28), ray(26, 2.4, 0.9, 0.28) } },
	{ 1.4, 0.65, { ray(4, 3, 1, 1), ray(152, 3, 1, 0.32), ray(80, 2.4, 1, 0.3) } },
	{ 2.16, 0.7, { ray(170, 3, 1, 0.26), ray(122, 1.8, 1, 0.22), ray(24, 0.8, 0.5, 0.2) } },
	{ 2.5, 0.85, { ray(186, 3.4, 1, 0.9), ray(142, 2.4, 1, 0.9), ray(44, 1, 0.6, 0.24), ray(-10, 0.8, 0.5, 0.2) } },
	{ 3.5, 0.8, { ray(88, 1.8, 1, 0.26), ray(160, 1.2, 0.7, 0.24) } },
	{ 3.86, 0.85, { ray(62, 2, 1, 0.26), ray(196, 1.7, 0.9, 0.24) } },
	{ 4.18, 0.9, { ray(108, 2.4, 1, 0.24), ray(14, 2.2, 1, 0.22) } },
	{ 4.46, 0.95, { ray(76, 2.7, 1, 0.22), ray(166, 2.5, 1, 0.2), ray(-20, 1.9, 0.9, 0.2) } },
	{ 4.7, 1, { ray(98, 3, 1, 0.18), ray(32, 2.8, 1, 0.18), ray(200, 2.2, 1, 0.18) } },
	{ 4.9, 1, { ray(64, 3.3, 1, 0.14), ray(148, 3.1, 1, 0.14), ray(0, 2.6, 1, 0.14) } },
	{ 5.06, 1, { ray(112, 3.6, 1, 0.16), ray(38, 3.4, 1, 0.16), ray(178, 3.2, 1, 0.16) } },
})
-- What is still seen of it while both hands hold.
local SLITS = table.freeze({ ray(84, 0.3, 0.3, 0.55), ray(-90, 0.4, 0.25, 0.55), ray(24, 0.22, 0.2, 0.55) })
-- What gets out in the dark: { seconds before it bursts, the ray }.
local LEAKS = table.freeze({
	{ 0.26, { Turn = 24, Thick = 0.3, Long = 0.3 } },
	{ 0.15, { Turn = 156, Thick = 0.4, Long = 0.35 } },
})

-- A hand comes down on it: what stood out of it is cut, and the stone of both flies.
local function slapped(size: number)
	giantSceneFx.RaysBack(0.03)
	local heart = giantSceneFx.At(HEART)
	if not heart then return end
	shatteredBurst.Throw(
		heart,
		nil,
		{ { "RockChips", 10 * size }, { "VioletStreaks", 6 * size }, { "Dust", 3 * size } }
	)
	coreGiantFx.Flash(heart, 0.6, 40, 0.2, true)
end

function MOVES.Death(marks, at, order)
	before("Death", marks, at, order)
	storm(giantSceneShattered.LAST_STORM, at)
	at(0.05, function()
		giantSceneFx.Lids(LIDS)
	end)
	for index, pump in PUMPS do
		at(pump[1], function()
			for _, one in pump[3] do
				giantSceneFx.Ray(HEART, one)
			end
			local heart = giantSceneFx.At(HEART)
			if not heart then return end
			coreGiantFx.Flash(heart, 0.3 + 0.45 * pump[2], 44, 0.24, true)
			shatteredBurst.Throw(heart, nil, { { "VioletStreaks", 7 * pump[2] }, { "Violet", 6 * pump[2] } })
			shatteredCore.Heat(1 + 0.12 * index)
		end)
	end
	at(marks.Slap1, function()
		slapped(1)
	end)
	at(marks.Slap2, function()
		slapped(1.5)
		for _, slit in SLITS do
			giantSceneFx.Ray(HEART, slit)
		end
	end)
	for _, leak in LEAKS do
		at(marks.Burst - (leak[1] :: number), function()
			giantSceneFx.Ray(HEART, leak[2] :: any)
		end)
	end
	at(marks.Dark, function()
		giantSceneFx.RaysBack(0.06)
		if giantLens.IsOn() then coreGiantFx.BreatheIn(HEART, marks.Burst - marks.Dark - 0.08) end
	end)
	at(marks.Burst - 0.05, function()
		giantSceneFx.RaysBack(0.01)
	end)
	at(marks.Burst, function()
		giantSceneFx.RaysBurst(MIDDLE, ALL)
	end)
	-- (Nothing the lava throws comes between the lens and his eye.)
	at(marks.Lands - 0.4, function()
		lavaTouch.Mute("HeadL", 2)
	end)
	at(marks.Lands + 0.5, function()
		giantSceneFx.EyesBurn({ EYES[1] })
	end)
	at(marks.Dead, function()
		giantSceneFx.Lid(1, true, 0.7)
		giantSceneFx.EyesBurn(nil)
	end)
end

local TELLS: coreGiantShow.TScened = { Moves = MOVES, Marks = MARKS }
coreGiantShow.TakeScene("Shattered", TELLS)

-- ============================== The Core ==============================

local CORE_MARKS: { [string]: TMarks } = {
	CoreRise = {
		Length = 16.5,
		Dark = 0.4,
		Pull = 1.2,
		Burst = 2.6,
		Hands = 3.5,
		Tear = 4.6,
		Wheel = 5.6,
		Face = 7,
		EyeL = 7.72,
		EyeR = 7.98,
		DrawFrom = 8.9,
		DrawTo = 9.9,
		RoarFrom = 10.1,
		RoarTo = 12.8,
		Slam = 13.2,
	},
	End = {
		Length = 18,
		Stop = 0.05,
		LetGo = 0.45,
		HandsDown = 1.13,
		Gather = 2.4,
		Whole = 5,
		Look = 5.6,
		DrawFrom = 6,
		DrawTo = 8.2,
		Dark = 8.2,
		Burst = 8.8,
		Slow = 9,
		Falls = 9.02,
		Pool = 10.6,
		Slip = 11.05,
		Alone = 11.55,
		Flick1 = 12.6,
		Flick2 = 13.5,
		Out = 14.3,
		CoreFall = 14.7,
		Splash = 15.5,
		-- A second before the night comes in.
		Quiet = 15.3,
	},
}
local CORE_MOVES: { [string]: (marks: TMarks, at: TAt, order: any) -> () } = {}

local POOL: TSpot = { Bone = "Root", Offset = V(0, 4, 0) }
local CORE: TSpot = { Bone = "Root", Offset = V(0, 24, 1) }
local OUT_OF_POOL = table.freeze({
	{ Turn = 90, Thick = 2.2, Long = 1 },
	{ Turn = 66, Thick = 1.4, Long = 1 },
	{ Turn = 114, Thick = 1.4, Long = 1 },
	{ Turn = 40, Thick = 1.2, Long = 0.9 },
	{ Turn = 140, Thick = 1.2, Long = 0.9 },
	{ Turn = 14, Thick = 1, Long = 0.8 },
	{ Turn = 166, Thick = 1, Long = 0.8 },
})
-- { seconds before he is out, where on the dome, the ray }
local CRACKS: { { any } } = table.freeze({
	{ 0.95, V(3, 2.4, 3), { Turn = 62, Thick = 0.5, Long = 0.3, Grows = 0.7 } },
	{ 0.76, V(-4, 2.6, 2), { Turn = 128, Thick = 0.6, Long = 0.36, Grows = 0.6 } },
	{ 0.6, V(6, 2.6, 1), { Turn = 34, Thick = 0.6, Long = 0.34, Grows = 0.5 } },
	{ 0.47, V(-7, 2.4, 1), { Turn = 152, Thick = 0.7, Long = 0.4, Grows = 0.45 } },
	{ 0.36, V(0, 4, 0), { Turn = 94, Thick = 1.2, Long = 0.6, Grows = 0.36 } },
	{ 0.24, V(8, 2, 2), { Turn = 14, Thick = 0.8, Long = 0.5, Grows = 0.24 } },
	{ 0.18, V(-8, 2, 2), { Turn = 168, Thick = 0.8, Long = 0.5, Grows = 0.2 } },
})
-- The spokes of his wheel: they turn with it.
local SPOKES, SPIN = 8, 26

local function round(count: number, from: number, thick: number, long: number): { giantSceneFx.TRayWay }
	local list = {}
	for index = 1, count do
		local isOdd = index % 2 == 1
		list[index] = {
			Turn = from + (index - 1) * 360 / count,
			Thick = thick * (if isOdd then 1 else 0.72),
			Long = long * (if isOdd then 1 else 0.86),
		}
	end
	return list
end
local FREE = table.freeze(round(12, 8, 1.7, 1))
local LAST = table.freeze(round(14, 90, 2.1, 1))

function CORE_MOVES.CoreRise(marks, at, order)
	before("CoreRise", marks, at, order)
	at(0.05, function()
		giantSceneFx.Lids(LIDS)
		giantSceneFx.Lid(1, true, 0)
		giantSceneFx.Lid(2, true, 0)
	end)
	-- It leaks out where the crust opens, more of it and quicker, till it is all one light.
	for _, leak in CRACKS do
		at(marks.Burst - (leak[1] :: number), function()
			giantSceneFx.Ray({ Bone = "Root", Offset = leak[2] :: any }, leak[3] :: any)
		end)
	end
	at(marks.Burst, function()
		giantSceneFx.RaysBack(0.12)
		giantSceneFx.RaysBurst(POOL, OUT_OF_POOL)
	end)
	for index, mark in { marks.EyeL, marks.EyeR } do
		at(mark, function()
			giantSceneFx.Lid(index, false, 0.12)
			giantSceneFx.Catch(EYES[index], 3.2, 0.5, true)
			if index == 1 then giantSceneFx.EyesBurn(EYES) end
		end)
	end
	at(marks.DrawFrom + 0.05, function()
		if giantLens.IsOn() then coreGiantFx.BreatheIn(HEART, marks.DrawTo - marks.DrawFrom - 0.05) end
	end)
	at(marks.RoarFrom, function()
		giantSceneFx.RaysBurst(HEART, FREE)
	end)
	for index = 1, SPOKES do
		at(marks.RoarFrom + 0.3 + index * 0.05, function()
			giantSceneFx.Ray(HEART, {
				Turn = index * 360 / SPOKES,
				Thick = if index % 2 == 0 then 1.1 else 1.7,
				Long = if index % 2 == 0 then 0.8 else 1,
				Spin = SPIN,
			})
		end)
	end
	-- It stops dead.
	at(marks.Slam, function()
		giantSceneFx.RaysBack(0)
		giantSceneFx.RaysBurst(HEART, FREE)
	end)
end

function CORE_MOVES.End(marks, at, order)
	before("End", marks, at, order)
	at(0.05, function()
		giantSceneFx.Lids(LIDS)
	end)
	at(marks.Look, function()
		giantSceneFx.Catch(EYES[1], 3, 0.5, false)
		giantSceneFx.Catch(EYES[2], 3, 0.5, true)
		giantSceneFx.EyesBurn(EYES)
	end)
	at(marks.Dark, function()
		giantSceneFx.EyesBurn(nil)
	end)
	at(marks.Burst, function()
		giantSceneFx.RaysBurst(CORE, LAST)
	end)
end

coreGiantShow.TakeScene("Core", { Moves = CORE_MOVES, Marks = CORE_MARKS })

return {}
