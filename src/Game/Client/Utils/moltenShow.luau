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
local deepCharge = require(script.Parent.deepCharge)
local deepHurl = require(script.Parent.deepHurl)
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
	-- His Ray drives him back over the edge: seconds between what his hands tear up of it.
	PLOUGHS = 0.2,
	-- What it throws up of his lava stands behind him and on both sides, so far round from straight back (radians).
	BEHIND = 1.15,
	SURGES = 0.26,
	-- Thrown so much faster than his rising throws it: it stands over his shoulders.
	OVER_HIM = 1.35,
	-- What burnt in him smokes this far out in front of his heart: in it, his head hides it.
	SMOKES = 9,
	-- The light of his end stands this high, and leans this much.
	COLUMN = 90,
	COLUMN_LEANS = 7,
	-- The edge of his pool as his shoulders go through it: from and to so far out, in blocks this big, and the hardest any of them is thrown.
	EDGE_FROM = 15,
	EDGE_TO = 22,
	EDGE_BLOCK = 2,
	-- Its blocks' floor is looked at so many at a time from this long before it goes (planEdge).
	EDGE_READS = 4,
	EDGE_AHEAD = 1.1,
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
-- drips come down in, its cracks from his pool's edge to their far ends, and the middle of its head on the floor (Cross).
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

-- The blocks of the edge that is to go: where each is, and what the floor is made of there once it has been looked at (false where there is none).
type TEdge = {
	Near: number,
	Fars: { number },
	Blocks: { { Turn: number, Out: number, Cell: (coreBlocks.TCell | false)? } },
}

local function readBlock(block: any): coreBlocks.TCell | false
	local cell = coreBlocks.Read(coreBlocks.Snap(edgeAt(block.Turn, block.Out), Tune.EDGE_BLOCK)) or false
	block.Cell = cell
	return cell
end

-- It goes from `near` to `left` degrees on his left and to `right` on the other side, at `till`: its floor is looked at a few blocks at a time in the second
-- before, for all of it in the frame it breaks was 262 of a phone's ms.
local function planEdge(at: TAt, till: number, near: number, left: number, right: number): TEdge
	local edge: TEdge = { Near = near, Fars = { left, right }, Blocks = {} }
	for side, far in edge.Fars do
		local way = if side == 1 then 1 else -1
		for out = Tune.EDGE_FROM + 1, Tune.EDGE_TO, Tune.EDGE_BLOCK do
			for turn = near, far, math.deg(Tune.EDGE_BLOCK / out) * 1.4 do
				table.insert(edge.Blocks, { Turn = way * turn, Out = out, Cell = nil })
			end
		end
	end
	local asked = math.min(#edge.Blocks, coreBlocks.Room())
	for first = 1, asked, Tune.EDGE_READS do
		at(till - Tune.EDGE_AHEAD * (1 - (first - 1) / asked), function()
			for index = first, math.min(first + Tune.EDGE_READS - 1, asked) do
				readBlock(edge.Blocks[index])
			end
		end)
	end
	return edge
end

-- It goes: two pieces of the floor with all that is on them, and the rest of it in its own blocks, up and out of his way, his lava after them.
local function breakEdge(edge: TEdge)
	local near = edge.Near
	for side, far in edge.Fars do
		local way = if side == 1 then 1 else -1
		local middle = edgeAt(way * (near + math.min(far, 78)) / 2, (Tune.EDGE_FROM + Tune.EDGE_TO) / 2)
		coreGiantFloor.Jump(middle, 6, 1.6)
		coreGiantFx.Palm(middle, coreGiantGround.At(middle + UP * 2), 0.9)
		creatureFx.Later(0.05 * side, function()
			coreGiantFx.Gouts(middle, 6, 12, 28, 6)
		end)
	end
	local from = groundAt()
	for _, one in edge.Blocks do
		if coreBlocks.Room() == 0 then break end
		local cell = if one.Cell == nil then readBlock(one) else one.Cell
		local block = if cell then coreBlocks.Take(cell, Vector3.new(Tune.EDGE_BLOCK, 1.6, Tune.EDGE_BLOCK)) else nil
		if not cell or not block then continue end
		coreBlocks.Place(block, block.Rest)
		coreBlocks.Throw(
			block,
			((cell.At - from) * FLAT).Unit * Tune.EDGE_OUT * random:NextNumber(0.35, 1)
				+ UP * Tune.EDGE_UP * random:NextNumber(0.4, 1),
			random:NextNumber(3, 9)
		)
	end
	creatureFx.Shake(from, 1.6, 140)
end

-- The middle of each eye (model v2's own; moltenSpots.Eyes are their corners): a shine sits in the middle of it.
local EYES = table.freeze({
	{ Bone = "Head", Offset = Vector3.new(2.83, 2.44, 4.14) },
	{ Bone = "Head", Offset = Vector3.new(-2.74, 2.15, 4.36) },
})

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
	local edge = planEdge(at, marks.Rim, 15, 78, 78)
	at(marks.Rim, function()
		breakEdge(edge)
		coreGiantFx.Wall(pool.At, pool.Radius * 0.7, 0.3)
		coreGiantPool.Wave(pool, 1.6)
		coreGiantFx.Drip(moltenSpots.Drip, 4)
	end)
	-- His fan opens like a hand: a light runs up each blade in turn.
	for index, blade in moltenSpots.Fan do
		at(marks["Blade" .. string.sub(blade.Bone, 4)] or marks.Up - 0.5 + 0.08 * index, function()
			local tip, root = middleOf(blade, 0.96), middleOf(blade, 0.1)
			if tip then deepLayers.Throw(tip, UP, { { "Glint", 1 }, { "Pixels", 3 } }) end
			if root and index % 2 == 1 then coreGiantFx.Shed({ root }, 1) end
		end)
	end
	at(marks.Up + 0.2, function()
		-- In his scene they light later, by that (giantMoltenScene).
		if marks.EyeL then return end
		host.OnLook("Eyes", true)
		local left, right, head = point(EYES[1]), point(EYES[2]), host.Bone("Head")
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

-- When each of his blades goes, A to E, seconds into the clip: loose off his back, and flung. The same whichever clip it is (moltenMarks' Prisms1 to Prisms5):
-- how many he throws is told after it has begun, at the Snap.
local LOOSE = { 0.95, 1.067, 1, 1.117, 1.183 }
local FLUNG = { 1.55, 1.667, 1.8, 1.617, 1.733 }

-- He takes crystals out of his own back by force: an open hand, they are shaken loose, hang over him and are flung, one for each that lands.
local function prisms(marks: TMarks, at: TAt, order: TOrder)
	local function middle(index: number): Vector3?
		return middleOf(moltenSpots.Fan[index], 0.5)
	end
	at(marks.Grip, function()
		deepHurl.Grip(on(moltenSpots.Palm), #moltenSpots.Fan, middle)
		local palm = point(moltenSpots.Palm)
		if not palm then return end
		deepLayers.Throw(palm, UP, { { "Glint", 1 }, { "Gather", 1 }, { "Streaks", 6 } })
		coreGiantFx.Flash(palm, 0.35, 36, 0.5, true)
	end)
	-- The strain: rock runs off his back, more and more.
	for index = 1, 3 do
		at(marks.Grip + 0.11 * index, function()
			local root = middleOf(moltenSpots.Fan[2 * index - 1], 0.08)
			if not root then return end
			coreGiantFx.Shed({ root }, 0.4 + 0.3 * index)
			creatureFx.Shake(root, 0.2 * index, 90)
		end)
	end
	at(marks.Snap, function()
		deepHurl.Hang()
	end)
	for index, blade in moltenSpots.Fan do
		at(LOOSE[index], function()
			local root = middleOf(blade, 0.05)
			if not order.Throws or not order.Throws[index] then
				deepHurl.LetGo(index)
				return
			end
			if not root then return end
			coreGiantFx.Shatter(root, UP, 0.6)
			coreGiantFx.Shed({ root }, 1)
			deepLayers.Throw(root, UP, { { "Crackle", 1 }, { "Bars", 5 }, { "PixelsShade", 6 }, { "Streaks", 5 } })
			creatureFx.Shake(root, 0.7, 100)
		end)
		at(FLUNG[index], function()
			deepHurl.LetGo(index)
			local throw = if order.Throws then order.Throws[index] else nil
			local host = coreGiantShow.Host()
			local bone = if host then host.Bone(blade.Bone) else nil
			if not throw or not bone then return end
			local from = bone * blade.Root:Lerp(blade.Tip, 0.5)
			local way = bone:VectorToWorldSpace((blade.Tip - blade.Root).Unit)
			-- It goes point first out of the air and comes down on its foot: what goes ahead is what lands.
			deepPrism.Carry(throw.Id, CFrame.lookAt(from, from + way) * CFrame.Angles(math.pi / 2, 0, 0))
			deepPrism.Throw(throw.Id, from, throw.At, GiantCore.Molten.Prisms.Flight)
			deepLayers.Throw(
				from,
				-way,
				{ { "Star", 1 }, { "Bars", 6 }, { "Streaks", 9 }, { "Pixels", 6 }, { "PixelsShade", 6 } }
			)
			creatureFx.Shake(from, 0.6, 110)
		end)
	end
	at(marks.Grow + 0.35, function()
		for index, blade in moltenSpots.Fan do
			if not order.Throws or not order.Throws[index] then continue end
			local tip = middleOf(blade, 0.9)
			if tip then deepLayers.Throw(tip, UP, { { "Glint", 1 }, { "Pixels", 2 } }) end
		end
	end)
	at(marks.Hand, function()
		land(moltenSpots.Palm, 0.7, Tune.PALM_HALF)
	end)
end
MOVES.Prisms1, MOVES.Prisms2 = prisms, prisms
MOVES.Prisms, MOVES.Prisms4, MOVES.Prisms5 = prisms, prisms, prisms

-- He opens: the light in him is Light's.
local function opens(marks: TMarks, at: TAt)
	at(marks.Open, function()
		local heart = lens()
		if heart then coreGiantFx.HeartLit(heart, ahead()) end
	end)
end

-- What drives him back over the edge, `size` 1 the kick: his claws tear through the rock and his hammer scrapes it up, and his lava is thrown up behind him.
local function driven(size: number, seconds: number)
	local claw = moltenSpots.Claws[2]
	coreGiantFx.Rake(function()
		return point(moltenSpots.Palm), point(claw)
	end, seconds)
	local spots = {}
	for _, spot in { moltenSpots.HammerFloor, moltenSpots.Palm } do
		local at = point(spot)
		if at then table.insert(spots, at + UP * 0.6) end
	end
	coreGiantFx.Shed(spots, 1.6 * size)
	local _, pool = coreGiantShow.Host()
	if not pool then return end
	coreGiantPool.Wave(pool, 1.5 * size)
	for turn = -1, 1 do
		local behind = pool.At
			- CFrame.Angles(0, turn * Tune.BEHIND, 0):VectorToWorldSpace(ahead()) * pool.Radius * 0.72
		coreGiantFx.Splash(behind, pool.Radius * 0.22, math.round(5 * size), 14 + 48 * size)
		coreGiantFx.Gouts(behind, math.round(3 * size), 16, 22 + 24 * size, 3)
	end
end

-- And all it takes to let that light go: it shoves him back the once, and goes on pushing him over the edge for as long as it burns; he falls forward as it stops.
local function ray(marks: TMarks, at: TAt)
	opens(marks, at)
	at(marks.Go, function()
		coreGiantFx.Churn(2.6, Tune.WAIST)
		driven(1, marks.End - marks.Go)
		-- All of him goes back through it: one short surge, away behind him.
		local _, pool = coreGiantShow.Host()
		if pool then
			coreGiantFx.Wall(pool.At - ahead() * pool.Radius * 0.42, pool.Radius * 0.6, Tune.SURGES, Tune.OVER_HIM)
		end
	end)
	-- His hands plough and his lava is pushed up behind him, evenly, all the way: never a beat of its own.
	for step = 1, math.floor((marks.End - marks.Go) / Tune.PLOUGHS) do
		at(marks.Go + step * Tune.PLOUGHS, function()
			local palm, face = point(moltenSpots.Palm), point(moltenSpots.HammerFloor)
			local spot = if step % 2 == 0 then palm else face
			if spot then coreGiantFx.Shed({ spot + UP * 0.6 }, 0.5) end
			local _, pool = coreGiantShow.Host()
			if not pool then return end
			local behind = pool.At - ahead() * pool.Radius * 0.72
			coreGiantFx.Gouts(behind, 2, 14, 30, 5)
		end)
	end
	at(marks.End, function()
		coreGiantFx.Churn(1, Tune.WAIST)
	end)
	-- He comes down on both hands; what burnt in him smokes.
	at(marks.Catch, function()
		land(moltenSpots.Palm, 0.7, Tune.PALM_HALF)
		local under = point(moltenSpots.HammerFloor)
		if under then coreGiantFx.Shed({ under }, 1.2) end
	end)
	for index = 0, 7 do
		at(marks.End + 0.15 + index * 0.1, function()
			local heart = lens()
			if heart then coreGiantFx.Smokes(heart + ahead() * Tune.SMOKES, ahead()) end
		end)
	end
end
MOVES.Ray, MOVES.RayL, MOVES.RayR = ray, ray, ray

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

-- They run from his pool's edge as its head lands, and the lava stands up round that, as wide as it hurts.
local function cracks(order: TOrder)
	local under = order.Cross
	for _, line in order.Lines or {} do
		local way = (line.To - line.From) * FLAT
		local long = way.Magnitude
		if long < 1 then continue end
		coreGiantCrack.Split(line.From, way.Unit, long, long / HAMMER.Speed, Tune.STAYS, coreGiantShow.CrackOut)
	end
	if not under then return end
	coreGiantFx.Splash(under, HAMMER.HeadRadius * 0.8, 9, 52)
	coreGiantFx.Flash(under + UP * 6, 0.7, 44, 0.45)
	creatureFx.Shake(under, 1.4, 90)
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
	deepHurl.Clear()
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
		-- His scene draws its own.
		if marks.EyeR then return end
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
	strains(at, marks.Strain or 8, marks.Rim, { -90, -50, 50 })
	-- In his scene its blocks would fly through the lens.
	local edge = if marks.EyeR then nil else planEdge(at, marks.Rim, 15, 78, 135)
	at(marks.Rim, function()
		if edge then breakEdge(edge) end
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
	at(marks.Beat or marks.Gone + Tune.LAST_BEAT, function()
		coreGiantPool.Beat(pool)
		coreGiantFx.LastBeat(pool.At)
	end)
	at((marks.Beat or marks.Gone + Tune.LAST_BEAT) + 0.16, function()
		coreGiantFx.PoolLight(0)
	end)
end

local TIPS = {}
for _, claw in moltenSpots.Claws do
	if claw.Bone ~= "ThumbL" then TIPS[claw.Bone] = claw.Offset end
end

-- His bricks and his charge made before he comes, a few a call: true once they are.
function moltenShow.Warm(): boolean
	deepCharge.Warm()
	return deepLayers.Warm() and deepRings.Warm()
end

-- It is he who is in the pool: before coreGiantShow.SetHost.
function moltenShow.Wake()
	coreGiantShow.Be({
		Moves = MOVES,
		Marks = moltenMarks :: any,
		Heart = moltenSpots.Lens,
		Tips = TIPS,
		Kind = "Molten",
	})
end

-- Everything of his gone at once, his crystals too: with coreGiantShow.Clear.
function moltenShow.Clear()
	moltenRay.Clear()
	deepSweep.Clear()
	deepHurl.Clear()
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

-- Broken off now, his light is home in so many seconds (moltenRay.HomeIn).
moltenShow.HomeIn = moltenRay.HomeIn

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
	if dt > 0 then deepCharge.Step(dt) end
	deepHurl.Step(dt)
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
