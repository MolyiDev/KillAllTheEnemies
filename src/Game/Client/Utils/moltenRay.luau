-- The Molten Giant's ray as he fires it: all the light on its way drawn into his Heart in three steps, a dark breath, the ray out of his chest through the
-- crystals he stood in the floor (deepRay, deepPrism), the floor it leaves molten; and its way back when the first of them is broken before that: the
-- light runs home along its first leg and goes off in his own chest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TelegraphController = require(script.Parent.Parent.Controllers.TelegraphController)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)
local coreGiantCrack = require(script.Parent.coreGiantCrack)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local creatureFx = require(script.Parent.creatureFx)
local deepLayers = require(script.Parent.deepLayers)
local deepPrism = require(script.Parent.deepPrism)
local deepRay = require(script.Parent.deepRay)
local deepShafts = require(script.Parent.deepShafts)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local moltenRay = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local numbers = creatureFx.Numbers
local COLORS = deepRay.COLORS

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
	-- How wide the light is drawn in from, how long it takes, and how much of it a second at the last step.
	DRAWN_FROM = 26,
	DRAWN_IN = 0.34,
	DRAWN_RATE = 110,
	CRACKLE = table.freeze({ 0.26, 0.16, 0.09 }),
	-- The floor under it, molten while it burns and this long after: this wide.
	MOLTEN_WIDE = 4.6,
	MOLTEN_HOLD = 0.3,
	-- A leg that begins this near his middle comes out of his Heart; one that begins or ends this near a crystal turns in it; else it ends so high.
	HIS = 3,
	ITS = 4,
	ENDS = 5,
	SHAKE = 1.3,
	LIGHT = 0.8,
	LIGHT_RANGE = 46,
	-- His pool's own light while he holds his breath, and what is left of it as he draws in.
	DIM = 0.25,
	-- Turned back on him: the light is home in HOME seconds and stands for STANDS (his Stagger's Hit and Burst); then it goes off in him.
	HOME = 0.1,
	BEFORE = 9,
	STANDS = 0.15,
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
local since, crackleAt, step = 0, 0, 0
local homeFor = 0
-- Whether it only links them (no light leaves him but to the first), and where the one that holds them all stood last.
local isLinks = false
local weakAt: Vector3? = nil
local drawn: { Part: BasePart, In: ParticleEmitter }? = nil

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

local function drawing(): { Part: BasePart, In: ParticleEmitter }
	local made = drawn
	if made then return made end
	local part = dinoFx.HiddenPart("MoltenDraw", Vector3.one * Tune.DRAWN_FROM)
	local pull = creatureFx.NewEmitter("Drawn", creatureFx.SPRITES.BLOCK, part)
	pull.Shape = Enum.ParticleEmitterShape.Sphere
	pull.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	pull.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	pull.SpreadAngle = Vector2.zero
	pull.Orientation = Enum.ParticleOrientation.VelocityParallel
	pull.Squash = numbers({ 0, -1, 1, -3 })
	pull.Lifetime = NumberRange.new(Tune.DRAWN_IN)
	pull.Speed = NumberRange.new(Tune.DRAWN_FROM / 2 / Tune.DRAWN_IN * 0.95)
	pull.Size = numbers({ 0, 0.4, 0.4, 1.5, 1, 0.7 })
	pull.Transparency = numbers({ 0, 0.5, 0.3, 0, 1, 0 })
	pull.Color = ColorSequence.new(COLORS.Hue, COLORS.Pale)
	pull.LightEmission = 0.6
	pull.Brightness = 1.4
	pull.ZOffset = 2
	part.Parent = Workspace.Terrain
	made = { Part = part, In = pull }
	drawn = made
	return made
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
	if long < 4 or not isFloor then return end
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
			false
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
	phase = "Idle"
	if drawn then drawn.In.Enabled = false end
	eachCrystal(function(id)
		deepPrism.Glow(id, false)
		deepPrism.Ray(id, false)
	end)
	for _, one in chains do
		one.IsOn = false
	end
	if order then coreGiantFx.PoolLight(1) end
end

local function breaksOn(at: Vector3, along: Vector3)
	deepLayers.Throw(at, UP - along * 0.8, { { "Crackle", 1 }, { "Streaks", 2 }, { "Pixels", 3 } })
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
			deepLayers.Throw(
				heart,
				ahead,
				{ { "Star", 1 }, { "Heart", 1 }, { "Halo", 1 }, { "Streaks", 12 }, { "Pixels", 12 } }
			)
			coreGiantFx.Flash(heart + ahead * 4, Tune.LIGHT, Tune.LIGHT_RANGE, 0.5, true)
			creatureFx.Shake(heart, Tune.SHAKE, 140)
		end
		deepRay.Fire(one.Ray, function(point: number, at: Vector3, along: Vector3)
			leaveMolten(one.Points[point - 1], at, from.At, from.Burns)
			local spot = one.Spots[point]
			if spot and spot.Id then
				deepPrism.Ray(spot.Id, true)
				creatureFx.Shake(at, 0.6, 60)
			else
				deepLayers.Throw(at, -along, { { "Heart", 1 }, { "Halo", 1 }, { "Streaks", 10 }, { "Pixels", 12 } })
			end
		end, breaksOn)
	end
end

-- It is told: its line on the floor from now, and it burns in `from.Charge` seconds.
function moltenRay.Charge(from: TOrder)
	moltenRay.Clear()
	order, step, crackleAt = from, 0, 0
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
		deepRay.Draw(one.Ray, way, math.max(runs, 0.01), { Before = one.Before })
	end
	if from.Charge > 0 then warn(from) end
	if runs <= 0 then
		-- He came late: it is lit.
		fire(from)
	elseif isLinks then
		eachCrystal(function(id)
			deepPrism.Glow(id, true)
		end)
	end
end

-- The crystal it hangs on is broken while he charges (the first, or the weak one of all he linked). `spots` are places on him that go off after his chest
-- (his shoulders, his jaw), `out` the way he looks.
function moltenRay.Backfire(spots: { () -> Vector3? }, out: Vector3)
	local from = order
	if phase ~= "Charging" or not from then
		moltenRay.Cut()
		return
	end
	local heart, first = from.Heart(), chains[1].Spots[2]
	local middle = if isLinks then weakAt else first and first.Last
	letGo()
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
		homeFor = Tune.HOME + Tune.STANDS
		deepRay.Fire(home)
	end
	creatureFx.Later(Tune.HOME + Tune.STANDS, function()
		local at = chest() or heart
		-- White, then out of him every way there is: his chest, his back, up past his jaw.
		deepLayers.Throw(at, out, { { "Star", 1 }, { "Streaks", 30 }, { "Pixels", 30 }, { "Chips", 14 } })
		-- And for as long as it takes to see, all of him in it: before him, or he would hide it.
		deepLayers.Throw(at + out * Tune.BEFORE, out, { { "Whole", 1 }, { "Flare", 1 } })
		coreGiantFx.Flash(at + out * 20 + UP * 6, Tune.LIGHT, 60, 0.28)
		deepShafts.Out(chest, (out + UP * 0.5).Unit, 1.25, 8, 0.75)
		coreGiantFx.Burst(at, out, 1.4)
		coreGiantFx.Flash(at + out * 6, Tune.LIGHT, 60, 0.7, true)
		creatureFx.Shake(at, 2.4, 160)
	end)
	-- It is still in him: one place after another gives way.
	for index, spot in spots do
		creatureFx.Later(Tune.HOME + Tune.STANDS + 0.16 + index * 0.15, function()
			local at = spot()
			if not at then return end
			local way = (at - (chest() or heart)).Unit + UP * 0.3
			deepLayers.Throw(at, way, { { "Star", 1 }, { "Heart", 1 }, { "Streaks", 9 }, { "Pixels", 12 } })
			coreGiantFx.Shatter(at, way, 0.7)
			coreGiantFx.Shed({ at }, 1.2)
			creatureFx.Shake(at, 0.9, 120)
		end)
	end
	-- What is left of it comes down over all of them.
	creatureFx.Later(Tune.HOME + Tune.STANDS + 0.25, function()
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
	deepShafts.Clear()
end

-- He is broken off: what burns goes out, and what was only drawn is gone.
function moltenRay.Cut()
	if phase == "Idle" then return end
	local wasFiring = phase == "Firing"
	letGo()
	order = nil
	for _, one in chains do
		if wasFiring then
			deepRay.Cut(one.Ray)
		else
			deepRay.Clear(one.Ray)
		end
	end
end

local function stepCharge(from: TOrder)
	local heart = from.Heart()
	if not heart then return end
	-- Seconds into it, and how long it draws in: it all ends a breath before the light runs out.
	local all = from.Charge - deepRay.RUN
	local draws, gone = all - Tune.BREATH, all + since
	if gone >= draws then
		if drawn and drawn.In.Enabled then
			-- The last of it is in, and there is no light left anywhere.
			drawn.In.Enabled = false
			deepLayers.Throw(heart, UP, { { "Gather", 1 } })
			coreGiantFx.PoolLight(Tune.DIM)
		end
		return
	end
	local now = math.clamp(math.floor(gone / draws * Tune.STEPS) + 1, 1, Tune.STEPS)
	local pull = drawing()
	pull.Part.CFrame = CFrame.new(heart)
	if now ~= step then
		step = now
		pull.In.Rate = Tune.DRAWN_RATE * now / Tune.STEPS * fxBudget.Share()
		pull.In.Enabled = true
		deepLayers.Throw(heart, UP, { { "Glint", 1 }, { "Gather", 1 }, { "Pixels", 3 * now } })
		coreGiantFx.Flash(heart + UP, 0.25 * now, 24 + 6 * now, 0.5, true)
		creatureFx.Shake(heart, 0.2 * now, 90)
	end
	if since < crackleAt then return end
	crackleAt = since + Tune.CRACKLE[now]
	deepLayers.Throw(heart, UP, { { if now == 1 then "Glint" else "Crackle", 1 } })
end

-- Once a frame, `dt` of the enemies' time; after his body is posed.
function moltenRay.Step(dt: number)
	local from = order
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
				-- Linked, he has given it all away: there is nothing to draw in till the last of it.
				if not isLinks or since > -Tune.LAST then stepCharge(from) end
				if since >= 0 then fire(from) end
			elseif since >= from.Burns + deepRay.RUN then
				for _, one in chains do
					if one.IsOn then deepRay.Cut(one.Ray) end
				end
				letGo()
				order = nil
			end
		end
	end
	for _, one in chains do
		deepRay.Step(one.Ray, dt)
	end
	deepRay.Step(home, dt)
	deepShafts.Step(dt)
	deepPrism.Step(dt)
end

return moltenRay
