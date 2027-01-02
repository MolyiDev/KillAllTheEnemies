-- The Molten Giant's two scenes on him: what of his light is seen in them besides his fight's own telling of the same moves (moltenShow), on the clips' own
-- beats. The lens, the place's light and the floor are giantLens's (Shared's giantSceneMolten).
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantPool = require(script.Parent.coreGiantPool)
local coreGiantShow = require(script.Parent.coreGiantShow)
local giantLens = require(script.Parent.giantLens)
local giantSceneFx = require(script.Parent.giantSceneFx)
local moltenSpots = require(script.Parent.moltenSpots)

type TMarks = { [string]: number }
type TAt = (seconds: number, run: () -> ()) -> ()

local V = Vector3.new
local EYES, HEART = moltenSpots.Eyes, moltenSpots.Lens
-- The middle of what is seen of each eye under his brow, where it shines (Assets/effects/core/style/scenes/eyes_fit.py); his sparks come off its outer corner.
local SHINES: { giantSceneFx.TSpot } =
	{ { Bone = "Head", Offset = V(2.83, 2.44, 4.14) }, { Bone = "Head", Offset = V(-2.74, 2.15, 4.36) } }
local LIDS: { giantSceneFx.TLid } = {
	{ Bone = "Head", At = CFrame.new(2.84, 2.45, 3.74), Size = V(2.13, 1.46, 2.18) },
	{ Bone = "Head", At = CFrame.new(-2.84, 2.19, 3.74), Size = V(2.13, 1.46, 2.18) },
}

-- He is folded over it: what gets out before his ribs go comes from between his teeth: { seconds before it, the ray }.
local LEAKS = table.freeze({
	{ 0.98, { Turn = 170, Thick = 0.5, Long = 0.5 } },
	{ 0.72, { Turn = 8, Thick = 0.6, Long = 0.5 } },
	{ 0.5, { Turn = 196, Thick = 0.7, Long = 0.6 } },
	{ 0.36, { Turn = -18, Thick = 0.8, Long = 0.7 } },
	{ 0.24, { Turn = 150, Thick = 0.8, Long = 0.6 } },
})
-- And all of it as they do: every way round him.
local THROWN = table.freeze({
	{ Turn = 12, Thick = 1.5, Long = 1 },
	{ Turn = 52, Thick = 1.1, Long = 0.9 },
	{ Turn = 84, Thick = 1.4, Long = 1 },
	{ Turn = 122, Thick = 1.2, Long = 0.9 },
	{ Turn = 166, Thick = 1.5, Long = 1 },
	{ Turn = 204, Thick = 1.1, Long = 0.8 },
	{ Turn = 246, Thick = 1.3, Long = 0.7 },
	{ Turn = 292, Thick = 1.2, Long = 0.7 },
	{ Turn = 334, Thick = 1.2, Long = 0.9 },
})

local MARKS: { [string]: TMarks } = {
	Rise = {
		Length = 20.8,
		Glow = 0.7,
		Fin = 1.75,
		Still = 4.55,
		Go = 5.05,
		Out = 5.45,
		Rim = 5.9,
		Up = 6.7,
		BladeA = 6.95,
		BladeB = 7.22,
		BladeC = 7.49,
		BladeD = 7.76,
		BladeE = 8.03,
		HammerRests = 8.34,
		Claws = 8.4,
		Blow = 10.6,
		-- His own: an eye, and the other; his chest fills.
		EyeL = 11.98,
		EyeR = 12.15,
		Fill = 12.87,
		Open = 13.9,
		RoarFrom = 14,
		RoarTo = 16.5,
		Shut = 16.8,
	},
	Death = {
		Length = 16,
		Clasp = 0.62,
		Burst1 = 1.4,
		BladeE = 1.42,
		Burst2 = 2.15,
		BladeA = 2.18,
		Fold = 2.78,
		Column = 3.45,
		BladeD = 3.92,
		BladeB = 4.48,
		Dark = 5.25,
		Fall = 5.92,
		EyeR = 8.3,
		Last = 9,
		Strain = 10.4,
		Sink = 10.3,
		Rim = 11.55,
		-- The tall blade turns after him, and stays.
		Alone = 11.65,
		Gone = 13.7,
		Beat = 17.4,
	},
}
-- The knocks under the crust before he comes, closer and closer.
local WINDS_UP = table.freeze({ 2.7, 3.2, 3.62, 3.95, 4.22, 4.44 })
local MOVES: { [string]: (marks: TMarks, at: TAt, order: any) -> () } = {}

local function before(move: string, marks: TMarks, at: TAt, order: any)
	local own = coreGiantShow.OwnMove(move)
	if own then own(marks, at, order) end
end

function MOVES.Rise(marks, at, order)
	before("Rise", marks, at, order)
	at(0.05, function()
		giantSceneFx.Lids(LIDS)
	end)
	-- The crust swells and splits under his fan as it turns quicker, the lava brighter through it; and lets go as he stops.
	for index, seconds in WINDS_UP do
		local share = index / #WINDS_UP
		at(seconds, function()
			local _, pool = coreGiantShow.Host()
			if not pool or not giantLens.IsOn() then return end
			coreGiantPool.Knock(pool, 0.25 + 0.45 * share, 0.3 + 0.5 * share)
			if index < #WINDS_UP - 1 then
				coreGiantFx.Under(pool.At, 0.3 + 0.5 * share, pool.Radius * (0.4 + 0.4 * share))
			else
				coreGiantFx.Boil(pool.At, 0.5 * share, pool.Radius * 0.7)
			end
			coreGiantFx.PoolLight(0.4 + 0.7 * share)
		end)
	end
	at(marks.EyeL, function()
		local host = coreGiantShow.Host()
		if host then host.OnLook("Eyes", true) end
		giantSceneFx.Lid(1, true, 0)
		giantSceneFx.Lid(2, true, 0)
		giantSceneFx.Lid(1, false, 0.12)
		giantSceneFx.Catch(SHINES[1], 3.2, 0.5, true)
		giantSceneFx.EyesBurn(EYES)
	end)
	at(marks.EyeR, function()
		giantSceneFx.Lid(2, false, 0.12)
		giantSceneFx.Catch(SHINES[2], 3.2, 0.5, true)
	end)
	-- All the light there is goes in behind his ribs, and does not stay in.
	at(marks.Fill, function()
		if giantLens.IsOn() then coreGiantFx.BreatheIn(HEART, marks.Open - marks.Fill - 0.15) end
	end)
	for _, leak in LEAKS do
		at(marks.Open - (leak[1] :: number), function()
			giantSceneFx.Ray(moltenSpots.Mouth, leak[2] :: any)
		end)
	end
	at(marks.Open - 0.1, function()
		giantSceneFx.RaysBack(0.04)
	end)
	at(marks.Open, function()
		giantSceneFx.RaysBurst(HEART, THROWN)
	end)
end

-- Out of the door that is blown open, on its own side; and the last of it, all round the light that stands out of him.
local DOORS = table.freeze({
	{
		{ Turn = 206, Thick = 1, Long = 0.8 },
		{ Turn = 158, Thick = 0.8, Long = 0.8 },
		{ Turn = 236, Thick = 0.6, Long = 0.6 },
	},
	{
		{ Turn = -24, Thick = 1.1, Long = 0.9 },
		{ Turn = 24, Thick = 0.8, Long = 0.8 },
		{ Turn = -58, Thick = 0.7, Long = 0.6 },
	},
})
local OUT = table.freeze({
	{ Turn = 62, Thick = 1.5, Long = 1 },
	{ Turn = 116, Thick = 1.5, Long = 1 },
	{ Turn = 28, Thick = 1.2, Long = 0.9 },
	{ Turn = 150, Thick = 1.2, Long = 0.9 },
	{ Turn = -10, Thick = 1.4, Long = 1 },
	{ Turn = 190, Thick = 1.4, Long = 1 },
	{ Turn = 226, Thick = 1.1, Long = 0.7 },
	{ Turn = 270, Thick = 1, Long = 0.6 },
	{ Turn = 312, Thick = 1.1, Long = 0.7 },
})

local STANDS = table.freeze({
	{ Turn = 90, Thick = 9, Long = 1.6 },
	{ Turn = 80, Thick = 2.6, Long = 1.3 },
	{ Turn = 99, Thick = 2.2, Long = 1.3 },
})

function MOVES.Death(marks, at, order)
	before("Death", marks, at, order)
	at(0.05, function()
		giantSceneFx.Lids(LIDS)
	end)
	for index, door in DOORS do
		at(marks[`Burst{index}`], function()
			for _, way in door do
				giantSceneFx.Ray(HEART, way :: any)
			end
		end)
	end
	-- All of it is drawn back into him, and nothing moves.
	at(marks.Fold - 0.1, function()
		if giantLens.IsOn() then coreGiantFx.BreatheIn(HEART, marks.Column - marks.Fold - 0.05) end
		giantSceneFx.RaysBack(0.35)
	end)
	-- It stands straight up out of him, past the top of the picture, till it is out.
	at(marks.Column, function()
		giantSceneFx.RaysBurst(HEART, OUT)
		for _, way in STANDS do
			giantSceneFx.Ray(HEART, way :: any)
		end
	end)
	at(marks.Dark - 0.12, function()
		giantSceneFx.RaysBack(0.06)
	end)
	at(marks.Fall + 0.1, function()
		giantSceneFx.EyesBurn(EYES)
	end)
	at(marks.EyeR, function()
		giantSceneFx.Lid(2, true, 0.45)
	end)
	at(marks.Last - 0.4, function()
		giantSceneFx.Lid(1, true, 0.4)
	end)
	at(marks.Last, function()
		giantSceneFx.EyesBurn(nil)
	end)
end

coreGiantShow.TakeScene("Molten", { Moves = MOVES, Marks = MARKS })

return {}
