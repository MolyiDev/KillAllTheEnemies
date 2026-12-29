-- The Molten Giant's moves as they are seen and felt: his own beats (moltenMarks) put to the first giant's pool, floor, lava and rock (coreGiantFx and the
-- rest), and to his own light (deepRay, deepPrism, deepSweep, deepRings). coreGiantShow plays them once it is told who he is (Wake): his owner drives him as
-- the first one, through coreGiantShow, and steps this beside it. A clip only moves him: his light, the Lighthouse, the Meltdown's rings and all that ends
-- them come by calls of their own (Light, Turns, Ring, Break), as the server tells them (GiantCore's header); his crystals' state is his owner's (deepPrism).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantCrack = require(script.Parent.coreGiantCrack)
local coreGiantFloor = require(script.Parent.coreGiantFloor)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantPool = require(script.Parent.coreGiantPool)
local coreGiantShow = require(script.Parent.coreGiantShow)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local deepLayers = require(script.Parent.deepLayers)
local deepPrism = require(script.Parent.deepPrism)
local deepRay = require(script.Parent.deepRay)
local deepRings = require(script.Parent.deepRings)
local deepShafts = require(script.Parent.deepShafts)
local deepSweep = require(script.Parent.deepSweep)
local moltenMarks = require(script.Parent.moltenMarks)
local moltenRay = require(script.Parent.moltenRay)
local moltenSpots = require(script.Parent.moltenSpots)

local moltenShow = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local HAMMER = GiantCore.Molten.Hammer

local Tune = table.freeze({
	WAIST = 9,
	-- His hammer comes out of the lava beside him so far into his entrance.
	HAMMER_OUT = 6.33,
	PALM_HALF = 7,
	-- His entrance's fin: how often its wake is thrown, and how wide it cuts the crust.
	WAKE = 0.07,
	CUTS = 3.4,
	-- A crack in the floor stays so long.
	STAYS = 3,
	-- What his claws tear out of the rock as they come back in, at each step of his Overload.
	CLAWS_FROM = 0.08,
	CLAWS_TO = 0.42,
	-- The light of his end stands this high, and leans this much.
	COLUMN = 90,
	COLUMN_LEANS = 7,
	-- The edge of his pool as his shoulders go through it: from and to so far out, in blocks this big, and the hardest any of them is thrown.
	EDGE_FROM = 15,
	EDGE_TO = 22,
	EDGE_BLOCK = 2,
	EDGE_OUT = 26,
	EDGE_UP = 46,
	BEAT_BARE = 0.4,
	LAST_BEAT = 2.4,
})

type TSpot = { Bone: string, Offset: Vector3 }
type TMarks = { [string]: number }
type TAt = (seconds: number, run: () -> ()) -> ()
-- One of the server's legs of light, or a crack: both ends on the floor's height.
export type TLeg = moltenRay.TLeg
-- What the server says of a move, filled as it is told: each is read at its own beat. Prisms: which crystal goes where, by the blade. Hammer: the circles its
-- drips come down in, its cracks from his pool's edge to their far ends, and where the first two cross.
export type TOrder = {
	Throws: { [number]: { Id: any, At: Vector3 } }?,
	Drips: { [number]: { At: Vector3, Radius: number } }?,
	Lines: { [number]: TLeg }?,
	Cross: Vector3?,
}

local point, ahead, land = coreGiantShow.Point, coreGiantShow.Ahead, coreGiantShow.Land
local column = deepRay.New()
local MOVES: { [string]: (marks: TMarks, at: TAt, order: TOrder) -> () } = {}

local function on(spot: TSpot): () -> Vector3?
	return function()
		return point(spot)
	end
end

local lens = on(moltenSpots.Lens)
local random = Random.new()

local function middleOf(blade: { Bone: string, Root: Vector3, Tip: Vector3 }, share: number): Vector3?
	return point({ Bone = blade.Bone, Offset = blade.Root:Lerp(blade.Tip, share) })
end

-- His pool's middle at the ground's height.
local function groundAt(): Vector3
	local host = coreGiantShow.Host()
	return if host then host.Ground().Position else Vector3.zero
end

-- The hammer down: the floor under all of its head, and it is lava he hits with.
local function hammerDown(size: number)
	local at = point(moltenSpots.HammerFloor)
	if not at then return end
	local color, floor = coreGiantGround.At(at + UP * 3)
	local down = floor or at
	coreGiantFloor.Jump(down, Tune.PALM_HALF, 1.35 * size)
	coreGiantFx.Club(down, color, 1.1 * size)
	coreGiantFx.Gouts(down + UP, math.round(5 * size), 16, 26, 4)
	local _, pool = coreGiantShow.Host()
	if pool then coreGiantPool.Wave(pool, 1.1 * size) end
end

-- What cuts through his pool's crust as he goes round under it: his tallest blade, where it stands out of the lava.
local function cut(isFirst: boolean, share: number)
	local _, pool = coreGiantShow.Host()
	local blade = moltenSpots.Fan[3]
	local root, tip = middleOf(blade, 0), middleOf(blade, 1)
	if not pool or not root or not tip or tip.Y < pool.At.Y then return end
	local where = root:Lerp(tip, math.clamp((pool.At.Y - root.Y) / math.max(tip.Y - root.Y, 0.1), 0, 1))
	coreGiantPool.Break(pool, where, Tune.CUTS, if isFirst then 0.6 else 0.25)
	coreGiantFx.Circling(where, share, false)
	if isFirst then coreGiantFx.Splash(where, 2, 6, 26) end
end

-- The ground `degrees` to his left, `out` from the middle of his pool.
local function edgeAt(degrees: number, out: number): Vector3
	local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(ahead())
	local at = groundAt() + way * out
	local _, floor = coreGiantGround.At(at + UP * 2)
	return floor or at
end

-- He leans on the edge of his pool from `from` to `till`: it splits outward at each of `turns` and spits stones.
local function strains(at: TAt, from: number, till: number, turns: { number })
	for index, turn in turns do
		at(from + (till - from) * (index - 1) / #turns, function()
			local edge = edgeAt(turn, Tune.EDGE_FROM + 1)
			coreGiantCrack.Split(edge, ((edge - groundAt()) * FLAT).Unit, 8, 0.1, Tune.STAYS)
			coreGiantFx.Shed({ edge + UP }, 0.6)
			creatureFx.Shake(edge, 0.4, 90)
		end)
	end
end

-- The edge goes, from `near` to `left` degrees on his left and to `right` on the other side: two pieces of the floor with all that is on them, and
-- the rest of it in its own blocks, up and out of his way, his lava after them.
local function breakEdge(near: number, left: number, right: number)
	for side, far in { left, right } do
		local way = if side == 1 then 1 else -1
		local middle = edgeAt(way * (near + math.min(far, 78)) / 2, (Tune.EDGE_FROM + Tune.EDGE_TO) / 2)
		coreGiantFloor.Jump(middle, 6, 1.6)
		coreGiantFx.Palm(middle, coreGiantGround.At(middle + UP * 2), 0.9)
		creatureFx.Later(0.05 * side, function()
			coreGiantFx.Gouts(middle, 6, 12, 28, 6)
		end)
		for out = Tune.EDGE_FROM + 1, Tune.EDGE_TO, Tune.EDGE_BLOCK do
			for turn = near, far, math.deg(Tune.EDGE_BLOCK / out) * 1.4 do
				local cell = coreBlocks.Read(coreBlocks.Snap(edgeAt(way * turn, out), Tune.EDGE_BLOCK))
				local block = if cell
					then coreBlocks.Take(cell, Vector3.new(Tune.EDGE_BLOCK, 1.6, Tune.EDGE_BLOCK))
					else nil
				if not cell or not block then continue end
				coreBlocks.Place(block, block.Rest)
				coreBlocks.Throw(
					block,
					((cell.At - groundAt()) * FLAT).Unit * Tune.EDGE_OUT * random:NextNumber(0.35, 1)
						+ UP * Tune.EDGE_UP * random:NextNumber(0.4, 1),
					random:NextNumber(3, 9)
				)
			end
		end
	end
	creatureFx.Shake(groundAt(), 1.6, 140)
end

function MOVES.Rise(marks, at)
	local host, pool = coreGiantShow.Host()
	if not host or not pool then return end
	host.OnLook("Eyes", false)
	host.OnLook("Crystal", true)
	coreGiantShow.LightHeart(false)
	-- A light that turns, under the crust.
	at(marks.Glow, function()
		coreGiantFx.Circles()
		coreGiantPool.Knock(pool, 0.3, 0.25)
		coreGiantFx.Under(pool.At, 0.3, pool.Radius * 0.6)
	end)
	at(marks.Fin, function()
		cut(true, 0)
	end)
	for seconds = marks.Fin + Tune.WAKE, marks.Still, Tune.WAKE do
		at(seconds, function()
			cut(false, (seconds - marks.Fin) / (marks.Still - marks.Fin))
		end)
	end
	-- It sinks, and nothing moves.
	at(marks.Still + 0.1, function()
		coreGiantPool.Settle(pool, 0.05)
		coreGiantFx.PoolLight(0.3)
	end)
	at(marks.Go, function()
		coreGiantPool.Knock(pool, 1, 0.9)
		coreGiantFx.Under(pool.At, 1, pool.Radius * 0.8)
		creatureFx.Shake(pool.At, 1, 130)
	end)
	at(marks.Out, function()
		coreGiantPool.Break(pool, pool.At, pool.Radius * 0.9, 1)
		coreGiantPool.Let(pool)
		coreGiantFx.Arrived()
		coreGiantFx.Break(pool.At, pool.Radius)
		coreGiantFx.PoolLight(1)
		coreGiantFx.Churn(2.4, Tune.WAIST)
	end)
	-- His shoulders catch on the pool's edge, and it goes.
	strains(at, marks.Rim - 0.34, marks.Rim, { -60, -32, 32, 60 })
	at(marks.Rim, function()
		breakEdge(15, 78, 78)
		coreGiantFx.Wall(pool.At, pool.Radius * 0.7, 0.3)
		coreGiantPool.Wave(pool, 1.6)
		coreGiantFx.Drip(moltenSpots.Drip, 4)
	end)
	-- His fan opens like a hand: a light runs up each blade in turn.
	for index, blade in moltenSpots.Fan do
		at(marks.Up - 0.5 + 0.08 * index, function()
			local tip, root = middleOf(blade, 0.96), middleOf(blade, 0.1)
			if tip then deepLayers.Throw(tip, UP, { { "Glint", 1 }, { "Pixels", 3 } }) end
			if root and index % 2 == 1 then coreGiantFx.Shed({ root }, 1) end
		end)
	end
	at(marks.Up + 0.2, function()
		host.OnLook("Eyes", true)
		local left, right, head = point(moltenSpots.Eyes[1]), point(moltenSpots.Eyes[2]), host.Bone("Head")
		if left and right and head then coreGiantFx.Eyes({ left, right }, head:VectorToWorldSpace(Vector3.zAxis)) end
		coreGiantFx.Churn(0.8, Tune.WAIST)
	end)
	at(marks.Claws, function()
		land(moltenSpots.Palm, 1, Tune.PALM_HALF)
	end)
	at(Tune.HAMMER_OUT, function()
		coreGiantShow.BreakOut(moltenSpots.Hammer)
		local out = point(moltenSpots.Hammer)
		if out then coreGiantFx.Gouts(out, 6, 9, 16, 5) end
	end)
	at(marks.Blow, function()
		hammerDown(1.3)
		-- The floor goes from under it, three ways.
		local from, way = point(moltenSpots.HammerFloor), ahead()
		if not from then return end
		for _, turn in { -0.7, 0.1, 0.9 } do
			coreGiantCrack.Split(
				Vector3.new(from.X, groundAt().Y, from.Z) + way * 5,
				CFrame.Angles(0, turn, 0):VectorToWorldSpace(way),
				13,
				0.16,
				Tune.STAYS
			)
		end
	end)
	-- The light in him is too much for the ribs, and they go.
	at(marks.Open, function()
		coreGiantShow.LightHeart(true)
		local heart = lens()
		if not heart then return end
		deepLayers.Throw(
			heart,
			ahead(),
			{ { "Star", 1 }, { "Blast", 1 }, { "Halo", 1 }, { "Streaks", 26 }, { "Pixels", 24 } }
		)
		deepShafts.Out(lens, ahead(), 1, 8, 1.1)
		coreGiantFx.HeartLit(heart, ahead())
		coreGiantFx.Shed({ heart }, 1.3)
		coreGiantFx.Flash(heart + ahead() * 5, 0.8, 58, 0.7, true)
		creatureFx.Shake(heart, 1.6, 150)
	end)
	at(marks.RoarFrom, function()
		coreGiantPool.Wave(pool, 1.4)
		coreGiantFx.Churn(1.8, Tune.WAIST)
		coreGiantFx.Roar(function()
			local head = host.Bone("Head")
			return point(moltenSpots.Mouth), if head then head:VectorToWorldSpace(Vector3.zAxis) else nil
		end, groundAt(), marks.RoarTo - marks.RoarFrom)
	end)
	at(marks.RoarTo, function()
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
end

-- `blades` of them out of his own back.
local function prisms(marks: TMarks, at: TAt, order: TOrder)
	at(marks.Grip, function()
		for index = 1, 3 do
			local root = middleOf(moltenSpots.Fan[index], 0.25)
			if root then coreGiantFx.Glint(root) end
		end
	end)
	at(marks.Snap, function()
		local roots = {}
		for index = 1, 3 do
			local root = middleOf(moltenSpots.Fan[index], 0.05)
			if not root then continue end
			coreGiantFx.Shatter(root, UP, 0.6)
			table.insert(roots, root)
		end
		coreGiantFx.Shed(roots, 1)
	end)
	for index, blade in moltenSpots.Fan do
		local off = marks["Off" .. string.sub(blade.Bone, 4)]
		if not off then continue end
		at(off, function()
			local throw = if order.Throws then order.Throws[index] else nil
			local from = middleOf(blade, 0.45)
			if not throw or not from then return end
			deepPrism.Throw(throw.Id, from, throw.At, GiantCore.Molten.Prisms.Flight)
			-- The last ones go off his back by themselves.
			if index > 3 then coreGiantFx.Shatter(from, UP, 0.5) end
		end)
	end
	at(marks.Grow + 0.35, function()
		for _, blade in moltenSpots.Fan do
			if not marks["Off" .. string.sub(blade.Bone, 4)] then continue end
			local tip = middleOf(blade, 0.9)
			if tip then deepLayers.Throw(tip, UP, { { "Glint", 1 }, { "Pixels", 2 } }) end
		end
	end)
	at(marks.Hand or marks.Length - 0.4, function()
		land(moltenSpots.Palm, 0.7, Tune.PALM_HALF)
	end)
end
MOVES.Prisms, MOVES.Prisms4, MOVES.Prisms5 = prisms, prisms, prisms

-- He opens: the light in him is Light's.
local function opens(marks: TMarks, at: TAt)
	at(marks.Open, function()
		local heart = lens()
		if heart then coreGiantFx.HeartLit(heart, ahead()) end
	end)
end
MOVES.Ray, MOVES.RayL, MOVES.RayR = opens, opens, opens

local function goesRound(marks: TMarks, at: TAt)
	opens(marks, at)
	at(marks.Light, function()
		coreGiantFx.Churn(1.8, Tune.WAIST)
	end)
	-- His hands take him round.
	for index = 1, 17 do
		local step = marks[`Step{index}`]
		if not step then break end
		at(step, function()
			land(moltenSpots.Palm, 0.35, Tune.PALM_HALF)
		end)
	end
	at(marks.Round, function()
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
end
MOVES.LighthouseL, MOVES.LighthouseR = goesRound, goesRound

function MOVES.Meltdown(marks, at)
	for index = 1, 3 do
		local hit = marks[`Hit{index}`]
		at(hit, function()
			land(moltenSpots.Palm, 0.8, Tune.PALM_HALF)
			coreGiantFx.Churn(2, Tune.WAIST)
		end)
		at(hit + 0.03, function()
			hammerDown(0.9)
		end)
		at(hit + 0.5, function()
			coreGiantFx.Churn(1, Tune.WAIST)
		end)
	end
end

-- They run from his pool's edge, and the lava under where the first two meet stands up as they come to it.
local function cracks(order: TOrder)
	local cross, runs = order.Cross, 0
	for index, line in order.Lines or {} do
		local way = (line.To - line.From) * FLAT
		local long = way.Magnitude
		if long < 1 then continue end
		coreGiantCrack.Split(line.From, way.Unit, long, long / HAMMER.Speed, Tune.STAYS, coreGiantShow.CrackOut)
		if index == 1 and cross then runs = ((cross - line.From) * FLAT).Magnitude / HAMMER.Speed end
	end
	if not cross then return end
	creatureFx.Later(runs, function()
		coreGiantFx.Splash(cross, HAMMER.CrossRadius * 0.55, 9, 52)
		coreGiantFx.Flash(cross + UP * 6, 0.7, 44, 0.45)
		creatureFx.Shake(cross, 1.4, 90)
	end)
end

-- The lava on its head goes on to where it comes down.
local function drips(from: Vector3, circles: { [number]: { At: Vector3, Radius: number } })
	for _, circle in circles do
		coreGiantFx.Lob(from, circle.At, HAMMER.DripAfter)
	end
	coreGiantFx.Gouts(from, 4, 26, 32, 3)
end

local function hammer(marks: TMarks, at: TAt, order: TOrder)
	at(marks.Raise, function()
		coreGiantFx.Drip(
			{ moltenSpots.CapOuter, moltenSpots.CapInner, moltenSpots.HammerFace },
			marks.Hit - marks.Raise
		)
	end)
	at(marks.Hit, function()
		hammerDown(1.2)
		cracks(order)
		-- What was on its head flies on.
		local face = point(moltenSpots.HammerFace)
		if face and order.Drips then drips(face, order.Drips) end
	end)
	at(marks.Hit + HAMMER.DripAfter, function()
		coreGiantShow.Burst(order.Drips :: any)
	end)
	at(marks.Free, function()
		local face = point(moltenSpots.HammerFloor)
		if face then coreGiantFx.Shed({ face }, 1) end
	end)
end
MOVES.Hammer, MOVES.HammerL, MOVES.HammerR = hammer, hammer, hammer

-- He gives all of his light to his crystals: it burns in them, and hardly in him.
function MOVES.OverloadIn(marks, at)
	at(marks.Give, function()
		local heart = lens()
		if heart then deepLayers.Throw(heart, ahead(), { { "Gather", 1 }, { "Streaks", 16 }, { "Pixels", 12 } }) end
		coreGiantFx.PoolLight(0.4)
	end)
end

-- It grows in them in three steps, and each time he is drawn in after it: his claws tear through the rock.
function MOVES.Overload(marks, at)
	for beat = 1, 7 do
		at(marks[`Beat{beat}`], function()
			local heart = lens()
			if not heart then return end
			local far = 1 + (beat - 1) // 2
			deepLayers.Throw(heart, ahead(), { { "Glint", 1 }, { "Pixels", 2 + 2 * far } })
			creatureFx.Shake(heart, 0.15 * far, 90)
		end)
	end
	for number = 1, 3 do
		local step = marks[`Step{number}`]
		at(step, function()
			local heart, _, pool = lens(), coreGiantShow.Host()
			if heart then
				deepLayers.Throw(heart, ahead(), { { "Star", 1 }, { "Halo", 1 }, { "Streaks", 6 * number } })
			end
			if pool then coreGiantPool.Wave(pool, 0.5 + 0.3 * number) end
			coreGiantFx.Churn(1 + 0.4 * number, Tune.WAIST)
		end)
		at(step - Tune.CLAWS_FROM, function()
			local claw = moltenSpots.Claws[2]
			coreGiantFx.Rake(function()
				return point(moltenSpots.Palm), point(claw)
			end, Tune.CLAWS_FROM + Tune.CLAWS_TO)
		end)
	end
end

-- Nobody broke it: the links burn by themselves (moltenRay's own clock), and he takes it back.
function MOVES.Release(marks, at)
	at(marks.Fire, function()
		coreGiantFx.PoolLight(1)
		coreGiantFx.Churn(1.8, Tune.WAIST)
		local heart = lens()
		if heart then coreGiantFx.HeartLit(heart, ahead()) end
	end)
	at(marks.End, function()
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
end

function MOVES.Stagger(marks, at)
	local _, pool = coreGiantShow.Host()
	at(marks.Down, function()
		if pool then
			coreGiantFx.Sink(pool.At, pool.Radius)
			coreGiantPool.Wave(pool, 1.6)
		end
	end)
	at(marks.Open, function()
		coreGiantShow.Beat(Tune.BEAT_BARE, true)
		local heart = point(moltenSpots.Heart)
		if heart then coreGiantFx.HeartLit(heart, UP) end
		coreGiantFx.Drip(moltenSpots.Drip, marks.Shut - marks.Open)
	end)
	at(marks.Slip, function()
		if pool then coreGiantPool.Wave(pool, 1.1) end
	end)
	at(marks.Shut, function()
		coreGiantShow.Beat(nil, false)
		local heart = lens()
		if heart then coreGiantFx.Shatter(heart, ahead(), 0.4) end
	end)
	at(marks.Hand, function()
		land(moltenSpots.Palm, 0.8, Tune.PALM_HALF)
	end)
end

-- Straight up out of him to the roof, wherever he is thrown.
local function columnFrom(heart: Vector3): { Vector3 }
	return { heart, heart + UP * Tune.COLUMN + ahead() * Tune.COLUMN_LEANS }
end

function MOVES.Death(marks, at)
	local _, pool = coreGiantShow.Host()
	if not pool then return end
	moltenRay.Clear()
	deepSweep.Clear()
	deepRings.Clear()
	coreGiantShow.Beat(0.24, true)
	coreGiantFx.Churn(1.6, Tune.WAIST)
	-- He holds it in; it blows one door open, then the other.
	for index, bone in { "RibR", "RibL" } do
		at(marks[`Burst{index}`], function()
			local heart = lens()
			if not heart then return end
			local side = groundAt()
				+ CFrame.lookAlong(Vector3.zero, ahead()):VectorToWorldSpace(Vector3.xAxis)
					* (if index == 1 then 1 else -1)
			local out = ((side - groundAt()) * FLAT + ahead() * 1.2 + UP * 0.3).Unit
			coreGiantFx.Burst(point({ Bone = bone, Offset = Vector3.zero }) or heart, out, 0.8 + 0.2 * index)
			deepShafts.Out(lens, out, 0.5, 3 + index, 0.6)
			deepLayers.Throw(
				heart,
				out,
				{ { "Star", 1 }, { "Heart", 1 }, { "Halo", 1 }, { "Streaks", 14 }, { "Pixels", 12 } }
			)
			coreGiantPool.Wave(pool, 0.6 + 0.3 * index)
		end)
	end
	-- And it stands straight up out of him, to the roof.
	at(marks.Column - 0.12, function()
		local heart = lens()
		if not heart then return end
		deepRay.Draw(column, columnFrom(heart), 0.12, { Bare = 1 })
	end)
	at(marks.Column, function()
		local heart = lens()
		if not heart then return end
		deepRay.Fire(column)
		deepLayers.Throw(
			heart,
			UP,
			{ { "Star", 1 }, { "Blast", 1 }, { "Halo", 1 }, { "Streaks", 30 }, { "Pixels", 30 } }
		)
		coreGiantFx.HeartBursts(heart, {})
		coreGiantFx.Flash(heart + UP * 8, 0.8, 60, marks.Dark - marks.Column, true)
		creatureFx.Shake(heart, 2.6, 170)
		coreGiantPool.Wave(pool, 1.7)
	end)
	for seconds = marks.Column + 0.25, marks.Dark - 0.2, 0.25 do
		at(seconds, function()
			local heart = lens()
			if not heart then return end
			deepLayers.Throw(heart, UP, { { "Crackle", 1 }, { "Streaks", 5 }, { "Pixels", 4 } })
			creatureFx.Shake(heart, 1.1, 150)
		end)
	end
	at(marks.Column + 0.5, function()
		local heart = lens()
		if heart then deepLayers.Throw(heart + UP * 34, UP, { { "Rain", 40 } }) end
	end)
	-- His blades go, one after another.
	for _, blade in moltenSpots.Fan do
		local when = marks[`Blade{string.sub(blade.Bone, 4)}`]
		if not when then continue end
		at(when, function()
			local root = middleOf(blade, 0.08)
			if not root then return end
			coreGiantFx.Shatter(root, UP, 0.9)
			coreGiantFx.Shed({ root }, 1)
			creatureFx.Shake(root, 0.7, 110)
		end)
	end
	-- All at once it is out.
	at(marks.Dark, function()
		deepRay.Cut(column)
		coreGiantShow.Beat(nil, false)
		coreGiantShow.LightHeart(false)
		coreGiantFx.PoolLight(0.55)
		coreGiantFx.Churn(0.6, Tune.WAIST)
	end)
	at(marks.Fall, function()
		land(moltenSpots.Palm, 1, Tune.PALM_HALF)
		coreGiantPool.Wave(pool, 1.3)
		coreGiantFx.Splash(pool.At, pool.Radius * 0.85, 8, 26)
	end)
	at(marks.Last, function()
		local host = coreGiantShow.Host()
		if host then host.OnLook("Eyes", false) end
		coreGiantFx.PoolLight(0.35)
	end)
	-- He hangs in it by the shoulders until the edge gives.
	strains(at, 8, marks.Rim, { -90, -50, 50 })
	at(marks.Rim, function()
		breakEdge(15, 78, 135)
		coreGiantPool.Wave(pool, 1.4)
		coreGiantFx.Splash(pool.At, pool.Radius * 0.8, 10, 30)
	end)
	at(marks.Sink + 0.7, function()
		coreGiantPool.Wave(pool, 0.7)
		coreGiantFx.Churn(0.3, Tune.WAIST)
	end)
	-- The tall blade alone turns once more, as it came.
	for seconds = marks.Alone, marks.Gone - 0.35, Tune.WAKE * 2 do
		at(seconds, function()
			cut(false, 0)
		end)
	end
	at(marks.Gone - 0.1, coreGiantShow.Bury)
	at(marks.Gone + Tune.LAST_BEAT, function()
		coreGiantPool.Beat(pool)
		coreGiantFx.LastBeat(pool.At)
	end)
	at(marks.Gone + Tune.LAST_BEAT + 0.16, function()
		coreGiantFx.PoolLight(0)
	end)
end

local TIPS = {}
for _, claw in moltenSpots.Claws do
	if claw.Bone ~= "ThumbL" then TIPS[claw.Bone] = claw.Offset end
end

-- It is he who is in the pool: before coreGiantShow.SetHost.
function moltenShow.Wake()
	coreGiantShow.Be({ Moves = MOVES, Marks = moltenMarks :: any, Heart = moltenSpots.Lens, Tips = TIPS })
end

-- Everything of his gone at once, his crystals too: with coreGiantShow.Clear.
function moltenShow.Clear()
	moltenRay.Clear()
	deepSweep.Clear()
	deepRings.Clear()
	deepRay.Clear(column)
	deepShafts.Clear()
	deepPrism.Clear()
	coreSafe.Clear()
	coreBlocks.Clear()
end

-- His light goes along `legs` (all of them, in the order they are told, him first; two last ones from one crystal: it splits there): on the floor from now,
-- lit in `seconds` (0 or less: that long ago), for `lasts`. Which crystals it turns in, it finds by where they stand.
function moltenShow.Light(legs: { TLeg }, seconds: number, lasts: number)
	moltenRay.Charge({ At = groundAt(), Heart = lens, Legs = legs, Charge = seconds, Burns = lasts })
end

-- The Lighthouse: its first line lies along `yaw` from now, lit in `seconds` (less than 0: that long ago); `way` 1 to his left, 2 to his right.
function moltenShow.Turns(yaw: number, way: number, seconds: number)
	deepSweep.Start({ At = groundAt(), Heart = lens, From = yaw, Way = if way == 1 then 1 else -1, Lit = seconds })
end

-- Ring `number` of the Meltdown: its gaps' middles at `yaw` and `other`, on the floor from now; it leaves the pool in `seconds` (less than 0: that
-- long ago).
function moltenShow.Ring(number: number, yaw: number, other: number, seconds: number)
	deepRings.Tell(number, groundAt(), { yaw, other }, seconds)
end

-- He is broken off what he does, before the next clip is played. `isLight`: his crystal was broken in time, and his light runs home and goes off in him.
function moltenShow.Break(isLight: boolean?)
	deepSweep.Clear()
	if isLight then
		moltenRay.Backfire(
			{ on(moltenSpots.ShoulderL), on(moltenSpots.Mouth), on(moltenSpots.ShoulderR), on(moltenSpots.Hammer) },
			ahead()
		)
	else
		moltenRay.Cut()
	end
end

-- Once a frame, `dt` of the enemies' time, after his body is posed and beside coreGiantShow.Step.
function moltenShow.Step(dt: number)
	moltenRay.Step(dt)
	deepSweep.Step(dt)
	deepRings.Step(dt)
	if deepRay.IsOn(column) then
		local heart = lens()
		if heart then deepRay.Move(column, columnFrom(heart)) end
	end
	deepRay.Step(column, dt)
	coreSafe.Step(dt)
	coreBlocks.Step(dt)
end

return moltenShow
