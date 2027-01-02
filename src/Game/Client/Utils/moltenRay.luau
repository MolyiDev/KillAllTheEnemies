-- The Molten Giant's ray as he fires it, in the breaker's beats (VFX.md 131): the light drawn into his Heart in three steps (deepCharge), a dark breath, one white
-- frame and the ray out of his chest through the crystals he stood in the floor (deepRay, deepPrism), burning brightest where it lands (deepBurn), the floor
-- thrown up as it runs and left molten under it; and its way back when the first of them is broken before that: the light runs home along its
-- first leg and goes off in his own chest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TelegraphController = require(script.Parent.Parent.Controllers.TelegraphController)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantCrack = require(script.Parent.coreGiantCrack)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local creatureFx = require(script.Parent.creatureFx)
local deepBurn = require(script.Parent.deepBurn)
local deepCharge = require(script.Parent.deepCharge)
local deepLayers = require(script.Parent.deepLayers)
local deepPrism = require(script.Parent.deepPrism)
local deepRay = require(script.Parent.deepRay)
local deepShafts = require(script.Parent.deepShafts)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local moltenRay = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local LIGHT = GiantCore.Molten.Light

local Tune = table.freeze({
	-- Its warnings are numbered down from here: the server's own are over 0.
	MARKS = -7100,
	-- The charge: deepRay's three steps and its breath.
	STEPS = 3,
	-- One told longer before than this only links his crystals (his Overload): he draws in no light until the last so many seconds of it.
	LINKS = 4,
	LAST = 1.2,
	BREATH = 0.2,
	-- The floor thrown up as it runs: a block of it off each side every so many studs, this big.
	KICK_EVERY = 5.5,
	KICK = NumberRange.new(0.9, 1.9),
	-- Where it ends, a piece of it so many of the times it is told.
	CHIPS = 0.45,
	-- The floor under it, molten while it burns and this long after: this wide.
	MOLTEN_WIDE = 4.6,
	MOLTEN_HOLD = 0.3,
	-- A leg that begins this near his middle comes out of his Heart; one that begins or ends this near a crystal turns in it; else it ends so high.
	HIS = 3,
	ITS = 4,
	ENDS = 0.8,
	SHAKE = 1.6,
	LIGHT = 0.8,
	LIGHT_RANGE = 46,
	-- His pool's own light while he holds his breath, and what is left of it as he draws in.
	DIM = 0.25,
	-- Turned back on him: the light is home in HOME seconds and stands for STANDS (his Stagger's Hit and Burst); then it goes off in him.
	HOME = 0.1,
	STANDS = 0.15,
	-- His Ray's own: the crystal breaks, the light leaves it this much later, runs home (deepRay.RUN) and goes off in him as it gets there.
	LEAVES = 0.05,
	-- And till then it swells to so much of a whole charge, and flickers by so much.
	OVERFULL = 1.35,
	FLICKERS = 0.3,
	-- What he bursts with: so many shines all round him, for so long.
	SHINES = 8,
	SHINE_SECONDS = 1.15,
})

type TPhase = "Idle" | "Charging" | "Firing"
export type TLeg = { From: Vector3, To: Vector3 }
export type TOrder = {
	-- The middle of his pool, and his Heart as he is posed.
	At: Vector3,
	Heart: () -> Vector3?,
	-- Its legs on the floor, from him outwards, as the server tells them: one begins where the last one ended, or at another crystal (it splits
	-- there, or links them all). The first comes out of his Heart; the others turn in whichever crystal stands where they begin and end.
	Legs: { TLeg },
	-- How long until it burns (0 or less: it burns already, for that long), and for how long.
	Charge: number,
	Burns: number,
}

-- A run of legs end to end. Where it turns: his Heart, a crystal, or a place in the air; `Last` is where that was, for when the crystal is gone.
type TSpot = { IsHeart: boolean, Id: any, Last: Vector3 }
type TChain = { Ray: deepRay.TRay, Spots: { TSpot }, Points: { Vector3 }, Before: number, IsOn: boolean }

local chains: { TChain } = {}
local home = deepRay.New()
local phase: TPhase = "Idle"
local order: TOrder? = nil
local since, step = 0, 0
local homeFor = 0
-- Whether it only links them (no light leaves him but to the first), and where the one that holds them all stood last.
local isLinks = false
-- How much of its light he has drawn in, and that still filling him with its crystal gone.
type TStrain = { To: Vector3, Share: number, Left: number, All: number }
local drawn = 0
local strain: TStrain? = nil
local weakAt: Vector3? = nil
local random = Random.new()

local function spotAt(from: TOrder, at: Vector3): TSpot
	if ((at - from.At) * FLAT).Magnitude < Tune.HIS then return { IsHeart = true, Id = nil, Last = from.At } end
	local id = deepPrism.Near(at, Tune.ITS)
	return { IsHeart = false, Id = id, Last = (id and deepPrism.Middle(id)) or at + UP * Tune.ENDS }
end

local function isSame(a: Vector3, b: Vector3): boolean
	return ((a - b) * FLAT).Magnitude < 1
end

-- The legs as runs of them, each drawn by a ray of its own.
local function chain(from: TOrder): number
	local used = 0
	local last: Vector3? = nil
	local starts: { Vector3 } = {}
	for _, leg in from.Legs do
		if not last or not isSame(leg.From, last) then
			used += 1
			local one = chains[used] or { Ray = deepRay.New(), Spots = {}, Points = {}, Before = 0, IsOn = false }
			chains[used] = one
			table.clear(one.Spots)
			one.Before, one.IsOn = 0, true
			-- One that leaves another begins as the light comes to where it leaves.
			for index, start in starts do
				if used > 1 and isSame(start, leg.From) then one.Before = index - 1 end
			end
			one.Spots[1] = spotAt(from, leg.From)
			if used == 1 then table.insert(starts, leg.From) end
		end
		table.insert(chains[used].Spots, spotAt(from, leg.To))
		if used == 1 then table.insert(starts, leg.To) end
		last = leg.To
	end
	return used
end

-- Where a run turns now, his Heart and his crystals as they are.
local function lay(from: TOrder, one: TChain): { Vector3 }?
	for index, spot in one.Spots do
		local now = if spot.IsHeart then from.Heart() elseif spot.Id then deepPrism.Middle(spot.Id) else nil
		if now then
			spot.Last = now
		elseif spot.IsHeart then
			return nil
		end
		one.Points[index] = spot.Last
	end
	for index = #one.Points, #one.Spots + 1, -1 do
		one.Points[index] = nil
	end
	return one.Points
end

local function eachCrystal(run: (id: any) -> ())
	for _, one in chains do
		if not one.IsOn then continue end
		for _, spot in one.Spots do
			if spot.Id then run(spot.Id) end
		end
	end
end

-- What of a leg burns: from where, at the floor's height, whether that is known, which way and for how long.
local function burning(from: Vector3, to: Vector3, middle: Vector3): (Vector3, boolean, Vector3, number)
	local flat = (to - from) * FLAT
	local long = flat.Magnitude
	local along = if long > 0.1 then flat / long else Vector3.zAxis
	local skip = math.max(LIGHT.Inner - ((from - middle) * FLAT).Magnitude, 0)
	local start = from + along * skip
	local _, floor = coreGiantGround.At(Vector3.new(start.X, to.Y, start.Z) + UP * 2)
	return floor or start, floor ~= nil, along, long - skip
end

local function leaveMolten(from: Vector3, to: Vector3, middle: Vector3, burns: number)
	local start, isFloor, along, long = burning(from, to, middle)
	if long < 4 then return end
	-- The floor's own blocks off both its banks.
	local side = along:Cross(UP)
	for out = Tune.KICK_EVERY / 2, long, Tune.KICK_EVERY do
		for hand = -1, 1, 2 do
			if coreBlocks.Room() == 0 then break end
			local at = start + along * (out + random:NextNumber(-1.5, 1.5)) + side * hand * LIGHT.Width / 2
			local cell = coreBlocks.Read(at)
			local size = random:NextNumber(Tune.KICK.Min, Tune.KICK.Max)
			local block = if cell then coreBlocks.Take(cell, Vector3.new(size * 1.2, size * 0.8, size)) else nil
			if not block then continue end
			coreBlocks.Place(block, block.Rest)
			coreBlocks.Throw(
				block,
				side * hand * random:NextNumber(9, 24)
					+ UP * random:NextNumber(20, 42)
					+ along * random:NextNumber(-4, 12),
				random:NextNumber(4, 11)
			)
		end
	end
	if not isFloor then return end
	-- Until the server's own lies there.
	coreGiantCrack.Open(start, along, long, Tune.MOLTEN_WIDE, 0.3, burns + Tune.MOLTEN_HOLD - 0.3)
end

-- Every leg on the floor in the game's own warning, as wide as it burns, from where it can burn anybody.
local marks = 0
local function warn(from: TOrder)
	for index, leg in from.Legs do
		local start, _, along, long = burning(leg.From, leg.To, from.At)
		if long < 4 then continue end
		marks = index
		TelegraphController.Show(
			Tune.MARKS - index,
			ETelegraphs.Line,
			start,
			math.atan2(along.X, along.Z),
			long,
			LIGHT.Width,
			from.Charge,
			0,
			true,
			false,
			true
		)
	end
end

local function unwarn()
	for index = 1, marks do
		TelegraphController.End(Tune.MARKS - index)
	end
	marks = 0
end

local function letGo()
	unwarn()
	strain = nil
	phase = "Idle"
	deepBurn.Out()
	eachCrystal(function(id)
		deepPrism.Glow(id, false)
		deepPrism.Ray(id, false)
	end)
	for _, one in chains do
		one.IsOn = false
	end
	if order then coreGiantFx.PoolLight(1) end
end

-- Where it lands it digs: pieces of the floor fly off, on from it and to its sides.
local function chip(at: Vector3, along: Vector3)
	if random:NextNumber() > Tune.CHIPS * fxBudget.Share() then return end
	local flat = (along * FLAT).Unit
	local side = flat:Cross(UP) * random:NextNumber(-1, 1)
	local cell = coreBlocks.Read(at + side * LIGHT.Width / 2)
	local size = random:NextNumber(Tune.KICK.Min, Tune.KICK.Max)
	local block = if cell then coreBlocks.Take(cell, Vector3.new(size * 1.2, size * 0.8, size)) else nil
	if not block then return end
	coreBlocks.Place(block, block.Rest)
	coreBlocks.Throw(
		block,
		side * 26 + flat * random:NextNumber(-8, 20) + UP * random:NextNumber(24, 46),
		random:NextNumber(4, 11)
	)
end

local function fire(from: TOrder)
	phase = "Firing"
	-- Its warnings land by themselves, as the light is everywhere.
	marks = 0
	coreGiantFx.PoolLight(1)
	for index, one in chains do
		if not one.IsOn then continue end
		local way = lay(from, one)
		if not way then
			letGo()
			return
		end
		-- The others leave crystals the light has come to by the first.
		if index == 1 then
			local heart, ahead = way[1], (way[2] - way[1]).Unit
			-- White is for where it lands: off his chest it is small.
			deepLayers.Throw(
				heart,
				ahead,
				{ { "Heart", 1 }, { "Bars", 5 }, { "DarkBars", 3 }, { "Streaks", 9 }, { "PixelsShade", 6 } }
			)
			deepCharge.Fire(CFrame.lookAt(heart, way[2]))
			coreGiantFx.Flash(heart + ahead * 6, Tune.LIGHT, Tune.LIGHT_RANGE, 0.5, true)
			creatureFx.Shake(heart, Tune.SHAKE, 140)
		end
		deepRay.Fire(one.Ray, function(point: number, at: Vector3, along: Vector3)
			leaveMolten(one.Points[point - 1], at, from.At, from.Burns)
			local spot = one.Spots[point]
			if spot and spot.Id then
				deepPrism.Ray(spot.Id, true)
				deepBurn.At(spot, at - along * 2, -along, 0.6)
			end
			deepLayers.Strike(at, UP * 0.5 - along, if point == #one.Points then 1 else 0.7)
			creatureFx.Shake(at, 0.8, 70)
		end, function(at: Vector3, along: Vector3)
			deepBurn.At(one, at, -along, 1)
			chip(at, along)
		end)
	end
end

-- It is told: its line on the floor from now, and it burns in `from.Charge` seconds.
function moltenRay.Charge(from: TOrder)
	moltenRay.Clear()
	order, step = from, 0
	local used = chain(from)
	local first = chains[1]
	if used == 0 or not first.IsOn then return end
	-- It runs its way in the last of the charge, and stands everywhere when it burns.
	local runs = from.Charge - deepRay.RUN
	since = -runs
	phase = "Charging"
	isLinks = deepPrism.WeakAt() ~= nil or from.Charge > Tune.LINKS
	for index = 1, used do
		local one = chains[index]
		local way = lay(from, one)
		if not way then
			letGo()
			return
		end
		deepRay.Draw(one.Ray, way, math.max(runs, 0.01), { Before = one.Before, Around = from.At, Inner = LIGHT.Inner })
	end
	if from.Charge > 0 then warn(from) end
	if runs > 0 and not isLinks then deepCharge.Begin(from.Legs[1].From, from.Legs[1].To) end
	if runs <= 0 then
		-- He came late: it is lit.
		fire(from)
	elseif isLinks then
		eachCrystal(function(id)
			deepPrism.Glow(id, true)
		end)
	end
end

-- A ray of his is on its way out or not yet, and hangs on a crystal: broken now, its light is home in so many seconds. Nil: nothing of it
-- would come back.
function moltenRay.HomeIn(): number?
	local from = order
	if not from or not (phase == "Charging" or phase == "Firing" and since < deepRay.RUN) then return nil end
	local hangsOn = if isLinks then weakAt ~= nil else chains[1].Spots[2] ~= nil
	return if hangsOn and from.Heart() then Tune.LEAVES + deepRay.RUN else nil
end

-- The crystal it hangs on is broken while he charges (the first, or the weak one of all he linked). `spots` are places on him that go off after his chest
-- (his shoulders, his jaw), `out` the way he looks.
function moltenRay.Backfire(spots: { () -> Vector3? }, out: Vector3)
	local from = order
	local homeIn = moltenRay.HomeIn()
	if phase ~= "Charging" and not homeIn or not from then
		moltenRay.Cut()
		return
	end
	local goesOff = homeIn or Tune.HOME + Tune.STANDS
	local heart, first = from.Heart(), chains[1].Spots[2]
	local middle = if isLinks then weakAt else first and first.Last
	letGo()
	-- What he has drawn in is in him still, and goes on filling him till that gets there.
	strain = if homeIn
			and heart
			and middle
			and step > 0
		then { To = middle, Share = drawn, Left = homeIn, All = homeIn }
		else nil
	if not strain then deepCharge.Clear() end
	for _, one in chains do
		deepRay.Clear(one.Ray)
	end
	if not heart then return end
	local function chest(): Vector3?
		return from.Heart()
	end
	if middle then
		-- All of it runs home.
		deepRay.Draw(home, { middle, heart }, 1)
		homeFor = goesOff
		if homeIn then
			creatureFx.Later(Tune.LEAVES, function()
				if homeFor > 0 then deepRay.Fire(home) end
			end)
		else
			deepRay.Fire(home)
		end
	end
	creatureFx.Later(goesOff, function()
		deepCharge.Clear()
		local at = chest() or heart
		-- One white frame, then his own shines out of him every way there is.
		deepLayers.Strike(at + out * 3, out, 1.8)
		deepLayers.Throw(at + out * 3, out, { { "Whole", 1 }, { "Blast", 1 }, { "Chips", 10 } })
		deepShafts.Out(chest, out, 1.45, Tune.SHINES, Tune.SHINE_SECONDS)
		coreGiantFx.Burst(at, out, 1.4)
		coreGiantFx.Flash(at + out * 8, Tune.LIGHT, 60, 0.7, true)
		creatureFx.Shake(at, 2.4, 160)
	end)
	-- It is still in him: one place after another gives way.
	for index, spot in spots do
		creatureFx.Later(goesOff + 0.16 + index * 0.15, function()
			local at = spot()
			if not at then return end
			local way = (at - (chest() or heart)).Unit + UP * 0.3
			deepLayers.Strike(at, way, 0.7)
			deepShafts.Out(spot, way.Unit, 0.7, 3, 0.5)
			coreGiantFx.Shatter(at, way, 0.7)
			coreGiantFx.Shed({ at }, 1.2)
			creatureFx.Shake(at, 0.9, 120)
		end)
	end
	-- What is left of it comes down over all of them.
	creatureFx.Later(goesOff + 0.25, function()
		local at = chest() or heart
		deepLayers.Throw(at + UP * 8, UP, { { "Rain", 46 } })
	end)
end

function moltenRay.Clear()
	letGo()
	order, weakAt, isLinks = nil, nil, false
	homeFor = 0
	for _, one in chains do
		deepRay.Clear(one.Ray)
	end
	deepRay.Clear(home)
	deepCharge.Clear()
	deepShafts.Clear()
end

-- He is broken off: what burns goes out, and what was only drawn is gone.
function moltenRay.Cut()
	if phase == "Idle" then return end
	local wasFiring = phase == "Firing"
	letGo()
	deepCharge.Clear()
	order = nil
	for _, one in chains do
		if wasFiring then
			deepRay.Cut(one.Ray)
		else
			deepRay.Clear(one.Ray)
		end
	end
end

-- What the charge is told this frame: nil while there is none.
local function stepCharge(from: TOrder): deepCharge.TStep?
	local way = chains[1].Points
	local heart, first = from.Heart(), way[2]
	if not heart or not first then return nil end
	-- Seconds into it, and how long it draws in: it all ends a breath before the light runs out. One that only links his crystals draws in the last of it.
	local all = from.Charge - deepRay.RUN
	if isLinks then all = Tune.LAST end
	local gone = all + since
	if gone < 0 then return nil end
	if isLinks and step == 0 then deepCharge.Begin(from.Legs[1].From, from.Legs[1].To) end
	local draws = math.max(all - Tune.BREATH, 0.1)
	local now = math.clamp(math.floor(gone / draws * Tune.STEPS) + 1, 1, Tune.STEPS)
	if now ~= step then
		step = now
		coreGiantFx.Flash(heart + UP, 0.2 * now, 24 + 6 * now, 0.5, true)
		creatureFx.Shake(heart, 0.2 * now, 90)
		if now == Tune.STEPS then coreGiantFx.PoolLight(Tune.DIM) end
	end
	drawn = math.clamp(gone / draws, 0, 1)
	-- Level from him to where it goes: down a slope its frames would lie on their backs.
	return {
		Aim = CFrame.lookAt(heart, first),
		Share = drawn,
		Level = now,
		Hush = math.clamp((gone - draws) / Tune.BREATH, 0, 1),
	}
end

-- Its crystal gone, the ball in his chest swells and flickers till his light is back.
local function stepStrain(from: TOrder, of: TStrain, dt: number): deepCharge.TStep?
	of.Left -= dt
	local heart = from.Heart()
	if of.Left <= 0 or not heart then
		strain = nil
		return nil
	end
	local gone = 1 - of.Left / of.All
	return {
		Aim = CFrame.lookAt(heart, of.To),
		Share = (of.Share + (Tune.OVERFULL - of.Share) * gone) * (1 - Tune.FLICKERS * math.abs(math.sin(gone * 9))),
		Level = step,
		Hush = 0,
	}
end

-- Once a frame, `dt` of the enemies' time; after his body is posed.
function moltenRay.Step(dt: number)
	local from = order
	local charging: deepCharge.TStep? = nil
	if dt > 0 and from then
		if homeFor > 0 then
			homeFor -= dt
			if homeFor <= 0 then deepRay.Cut(home) end
		end
		if phase ~= "Idle" then
			since += dt
			for _, one in chains do
				local way = if one.IsOn then lay(from, one) else nil
				if way and #way == one.Ray.Used + 1 then deepRay.Move(one.Ray, way) end
			end
			if phase == "Charging" then
				weakAt = deepPrism.WeakAt() or weakAt
				if since >= 0 then
					fire(from)
				else
					charging = stepCharge(from)
				end
			elseif since >= from.Burns + deepRay.RUN then
				for _, one in chains do
					if one.IsOn then deepRay.Cut(one.Ray) end
				end
				letGo()
				order = nil
			end
		end
	end
	if not charging and strain and from then charging = stepStrain(from, strain, dt) end
	deepCharge.Tell(charging)
	for _, one in chains do
		deepRay.Step(one.Ray, dt)
	end
	deepRay.Step(home, dt)
	deepShafts.Step(dt)
	deepPrism.Step(dt)
end

return moltenRay
