-- The Lawn Mower as it is seen: what goes under its deck comes out of its right side. The blade is a blur of steel at the
-- front lip and strikes sparks at the shins of what it meets; the body goes down under the deck
-- (swallows), and a beat later the machine coughs it out of its chute: a thick fast hose of that body's own bricks and of
-- clippings, out sideways, bent ahead, raking the crowd on that side. The engine puffs as it works and backfires as it swallows.
-- Everything thrown is in the world at its true size and depth: in first person the machine is a small copy near the eye,
-- so what leaves it is thrown from the point of the world the copy's chute or lip stands in front of (`spot`).
-- Templates: ReplicatedStorage.Effects.LawnMowerFx (make_kit.py); one the place lacks is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local fxLater = require(script.Parent.Parent.fxLater)
local heldRide = require(script.Parent.Parent.heldRide)
local kitLayers = require(script.Parent.Parent.kitLayers)
local mowerMotion = require(script.Parent.Parent.mowerMotion)
local swallows = require(script.Parent.Parent.swallows)
local thrownPieces = require(script.Parent.Parent.thrownPieces)

local lawnMowerFx = {}

local KIT = "LawnMowerFx"
local V = Vector3.new
local range = NumberRange.new

-- Places on the machine, in its baked frame (ahead -X, up +Y, its right -Z), and the middle of its Body's box there.
local MIDDLE = V(1.1059, 1.6438, -0.2149)
local CHUTE = V(0.04, 0.5, -2.15)
local EXHAUST = V(-1.4, 1.36, 0.1)
local CORD = V(-0.3, 1.3, 0.76)
local LIP = V(-2.05, 0.5, 0)
local SHAFT = V(-1.085, 0.42, 0)
local FRONT_WHEELS = table.freeze({ V(-1.2, 0.05, 1.5), V(-1.2, 0.05, -1.5) })
local SKIRTS = table.freeze({ V(-1.3, 0.2, 1.7), V(1.4, 0.2, 1.2), V(-1.6, 0.2, -1.2) })

local Tune = table.freeze({
	-- It is eating for this long after a bite.
	EATS_FOR = 0.17,
	-- The lane a bite counts as the blade's in (the rest are the jet's), as the rule has it with a body's edge.
	LANE_AHEAD = 7.2,
	LANE_HALF = 2.4,
	-- The jet: out of the chute sideways, bent ahead by BENT studs on: to the right of the way (degrees) as the rule deals
	-- it, its middle swung SWEEP either side of that SWEEPS times a second and each throw askew by up to ASKEW, so a thick
	-- hose rakes the whole of what it hurts. Bricks go UP degrees over level at SPEED: 13 to 30 studs.
	RIGHT = 28,
	BENT_RIGHT = 1.5,
	BENT_AHEAD = 1.6,
	SWEEP = 13,
	SWEEPS = 1.7,
	ASKEW = 6,
	UP = range(8, 13),
	SPEED = range(62, 76),
	-- What pours a second: from the bend on, round the bend, and the bricks. Poured every frame, so it is one stream
	-- with no beat in it.
	HOSE = { Lit = 92, Dry = 46, Shade = 46, Streaks = 34 },
	THROAT = { Lit = 52, Dry = 14, Glow = 14 },
	POURED_BRICKS = 64,
	-- Running with nothing under it: the grass it cuts, a few a second out of the chute, more as it rolls faster.
	SPILL = 12,
	SPILL_ROLLING = 1.4,
	-- A body come through: thrown once it is down under the deck, this many bricks.
	THROUGH = 0.05,
	SPIT = {
		Core = range(1, 1),
		Afterglow = range(1, 1),
		Streaks = range(4, 5),
		Lit = range(7, 9),
		Dry = range(6, 8),
		Shade = range(3, 4),
	},
	SPIT_BRICKS = 8,
	-- Spat no more often than this: what is swallowed between goes out with the next.
	SPIT_GAP = 0.09,
	BRICKS = 100,
	-- From the chute to the floor, and how often the landing is heard and dusts.
	LANDS = 0.32,
	LAND_EVERY = 0.145,
	LAND_OUT = range(14, 23),
	-- The blade through a body: the first this many of a tick are drawn, the rest only their chips.
	CHOPS = 2,
	CUT = { Streaks = range(2, 3) },
	CHOP_HIGH = 1.3,
	-- And its bits thrown off the front lip to both sides, low, as a bow throws water.
	WAVE = { Dry = range(2, 3), Lit = range(1, 2) },
	PELTS = 3,
	PELT = { Core = range(1, 1), Lit = range(1, 1), Dry = range(1, 2) },
	SPARKS = { Streaks = range(3, 4), Dry = range(2, 3) },
	-- Clippings blown out from under it, and the exhaust's puffs: seconds between, at full revs.
	SPRAY = { Lit = range(1, 2) },
	SPRAY_EVERY = 0.07,
	PUFF_EVERY = 0.16,
	PUFF_LOADED = 0.1,
	-- First person's smoke is this much of its size: it stands under the aim.
	CLOSE_SMOKE = 0.45,
	PUFF = { Puffs = range(1, 1) },
	CATCHES = { Puffs = range(4, 4) },
	POP = { Core = range(1, 1), Fire = range(3, 4) },
	DUST = { Puffs = range(1, 2) },
	-- The mouth under the deck: how far ahead of the feet, how deep, how wide it takes what dies.
	MOUTH_AHEAD = 5.9,
	MOUTH_DEEP = -0.7,
	MOUTH_RADIUS = 5.2,
	-- The blur at the blade's two ends: how far round each is drawn, and from what revs.
	BLUR = math.rad(115),
	BLUR_FROM = 0.3,
	BLUR_RADIUS = 0.86,
	-- The holder's own view: a nibble's shake, a gulp's jolt (degrees) and shake.
	NIBBLE_SHAKE = 0.1,
	GULP_KICK = V(0.55, 0, 0.5),
	GULP_SHAKE = 0.34,
})

-- A body with no bricks of its own.
local PLAIN =
	table.freeze({ Color3.fromRGB(216, 192, 146), Color3.fromRGB(236, 218, 180), Color3.fromRGB(122, 94, 66) })
export type TFx = {
	On: any,
	Clock: number,
	Feet: Vector3,
	Way: Vector3,
	Later: fxLater.TCalls,
	-- Since the last frame.
	Bodies: number,
	Kills: number,
	IsBig: boolean,
	EatingUntil: number,
	Swallowed: number,
	IsSpitting: boolean,
	SpatAt: number,
	-- The colours of what it has in it now.
	Bricks: { Color3 },
	Turn: number,
	NextSpray: number,
	NextPuff: number,
	LandedAt: number,
	Starts: number,
	Slams: number,
	WasRunning: boolean,
	IsOpen: boolean,
	HasRun: boolean,
	IsChewing: boolean,
	Carried: Weld?,
	Carrier: BasePart?,
	Blurs: { { Beam: Beam, Front: Attachment, Back: Attachment } },
	IsBlurred: boolean,
	-- What each layer of the pour is owed (a frame's share of its rate is no whole number).
	Owed: { [string]: number },
	-- What the holder's reach makes of the jet's speed.
	Far: number,
	Cord: Beam?,
	CordEnd: Attachment?,
	IsPulled: boolean,
}

local kit = kitLayers.New({})
local bricks = thrownPieces.NewPool("LawnMowerBricks", Tune.BRICKS)
local random = Random.new()
local emit, roll, between = burstLayers.Emit, burstLayers.Roll, burstLayers.Between

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
	end
	return if folder then folder:FindFirstChild(name) else nil
end

-- What each emitter is painted, and the sequences made: a body's colour is seldom new.
local painted: { [ParticleEmitter]: ColorSequence } = {}
local sequences: { [string]: ColorSequence } = {}
local function dryColor(color: Color3): ColorSequence
	local key = color:ToHex()
	local made = sequences[key]
	if made then return made end
	-- Born hot, then its own colour, and dark while it is still solid: as the house fire cools.
	made = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(1, 1, 1), 0.2)),
		ColorSequenceKeypoint.new(0.1, color:Lerp(Color3.new(1, 1, 1), 0.05)),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(), 0.5)),
	})
	sequences[key] = made
	return made
end

-- A copy's Dry layer painted in one of `colors`: a body's own bricks.
local function paint(layers: any, colors: { Color3 }, turn: number)
	local emitter = layers.Emitters.Dry
	if not emitter then return end
	local color = dryColor(colors[turn % #colors + 1])
	if painted[emitter] == color then return end
	painted[emitter] = color
	emitter.Color = color
end

local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	colors: { Color3 }?,
	turn: number?,
	size: number?
)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	if colors then paint(layers, colors, turn or 0) end
	for layer, count in counts do
		emit(layers, layer, roll(count))
	end
end

function lawnMowerFx.New(on: any): TFx
	bricks.FloorParams = on.FloorParams
	local self: TFx = {
		On = on,
		Clock = 0,
		Feet = Vector3.zero,
		Way = -Vector3.zAxis,
		Later = {},
		Bodies = 0,
		Kills = 0,
		IsBig = false,
		EatingUntil = -math.huge,
		Swallowed = 0,
		IsSpitting = false,
		SpatAt = -math.huge,
		Bricks = PLAIN,
		Turn = 0,
		NextSpray = 0,
		NextPuff = 0,
		LandedAt = -math.huge,
		Starts = 0,
		Slams = 0,
		WasRunning = false,
		IsOpen = false,
		HasRun = false,
		IsChewing = false,
		Carried = nil,
		Carrier = nil,
		Blurs = {},
		IsBlurred = false,
		Owed = {},
		Far = math.sqrt(PassivesCore.Area(on.Gun)),
		Cord = nil,
		CordEnd = nil,
		IsPulled = false,
	}
	local blade, cord = template("Blade"), template("Cord")
	if not blade or not cord then return self end
	-- What rides the machine: the blade's blur and the cord.
	local carrier, carried = heldRide.Carrier("LawnMowerRide")
	self.Carrier, self.Carried = carrier, carried
	local function hang(name: string): Attachment
		local made = Instance.new("Attachment")
		made.Name = name
		made.Parent = carrier
		return made
	end
	for index = 1, 2 do
		local beam = blade:Clone() :: Beam
		local front, back = hang("BladeFront"), hang("BladeBack")
		beam.Attachment0, beam.Attachment1 = front, back
		local radius = Tune.BLUR_RADIUS * on.Scale
		beam.CurveSize0 = 4 / 3 * math.tan(Tune.BLUR / 4) * radius
		beam.CurveSize1 = beam.CurveSize0
		beam.Width0 *= on.Scale
		beam.Width1 *= on.Scale
		beam.Parent = carrier
		self.Blurs[index] = { Beam = beam, Front = front, Back = back }
	end
	local line = cord:Clone() :: Beam
	local anchor = hang("Cord")
	anchor.CFrame = CFrame.new((CORD - MIDDLE) * on.Scale)
	self.CordEnd = hang("CordEnd")
	line.Attachment0, line.Attachment1 = anchor, self.CordEnd
	line.Width0 *= on.Scale
	line.Width1 *= on.Scale
	line.Parent = carrier
	self.Cord = line
	return self
end

function lawnMowerFx.Destroy(self: TFx)
	swallows.Close(self)
	local on = self.On
	if self.HasRun then on.Loop("Run", false) end
	if self.IsChewing then on.Loop("Chew", false) end
	if self.Carrier then self.Carrier:Destroy() end
end

-- Where a place on the machine is in the world: in first person, the point behind the small copy's, at its true depth.
local function spot(self: TFx, baked: Vector3): Vector3?
	local on = self.On
	local body: BasePart? = on.Piece("Body")
	if not body then return nil end
	local at = body.CFrame * ((baked - MIDDLE) * on.Scale)
	if not on.IsClose then return at end
	local eye = Workspace.CurrentCamera.CFrame.Position
	return eye + (at - eye) / on.Scale
end

local function rightOf(way: Vector3): Vector3
	return V(-way.Z, 0, way.X)
end

-- The jet's way now, `up` degrees over level, `askew` round from its middle.
local function jetWay(self: TFx, up: number, askew: number): Vector3
	local turn = math.rad(Tune.RIGHT + math.sin(self.Clock * Tune.SWEEPS * math.pi * 2) * Tune.SWEEP + askew)
	local flat = self.Way * math.cos(turn) + rightOf(self.Way) * math.sin(turn)
	return flat * math.cos(math.rad(up)) + V(0, math.sin(math.rad(up)), 0)
end

-- Where the jet has bent ahead: what it throws is seen from there.
local function bend(self: TFx): Vector3?
	local chute = spot(self, CHUTE)
	return if chute then chute + rightOf(self.Way) * Tune.BENT_RIGHT + self.Way * Tune.BENT_AHEAD else nil
end

-- Two hops and gone: the floor is never paved with them.
local HOP = table.freeze({ Bounce = 0.4, Bounces = 2, ReboundMax = 12, Rest = 0 })

local function throwBricks(self: TFx, from: Vector3, wanted: number)
	local folder = template("Debris")
	if not folder then return end
	local parts = folder:GetChildren() :: { any }
	local floor = self.Feet.Y
	local colors = self.Bricks
	local away = (from - Workspace.CurrentCamera.CFrame.Position).Magnitude
	for _ = 1, thrownPieces.Allowed(bricks, wanted, away) do
		self.Turn += 1
		local way = jetWay(self, between(Tune.UP), random:NextNumber(-Tune.ASKEW, Tune.ASKEW))
		thrownPieces.ThrowHero(
			bricks,
			parts[random:NextInteger(1, #parts)],
			colors[self.Turn % #colors + 1],
			from + way * random:NextNumber(0, 2.4) + random:NextUnitVector() * 0.3,
			way * between(Tune.SPEED) * self.Far,
			floor,
			HOP
		)
	end
end

-- Where the jet comes down: heard, and dusted, at most so often.
local function lands(self: TFx)
	if self.Clock - self.LandedAt < Tune.LAND_EVERY then return end
	self.LandedAt = self.Clock
	fxLater.Add(self.Later, self.Clock + Tune.LANDS, function()
		local way = jetWay(self, 0, random:NextNumber(-Tune.ASKEW, Tune.ASKEW))
		local chute = self.Feet + self.Way * 5.2 + rightOf(self.Way) * 2.1
		local at = self.On.FloorUnder(chute + way * between(Tune.LAND_OUT) * self.Far * self.Far)
		self.On.Sound("Bricks", at)
		burst("Dust", Tune.DUST, at + V(0, 0.4, 0), way + V(0, 0.12, 0))
	end)
end

-- The exhaust blows up, off to the left and back over the deck; in first person nearly level to the left, out of the aim.
local function exhaustWay(self: TFx): Vector3
	local left = -rightOf(self.Way)
	return if self.On.IsClose then left + V(0, 0.25, 0) else V(0, 1, 0) + left * 0.5 - self.Way * 0.25
end

local function puff(self: TFx, counts: { [string]: NumberRange })
	local exhaust = spot(self, EXHAUST)
	if not exhaust then return end
	local size = if self.On.IsClose then Tune.CLOSE_SMOKE else 1
	burst("Exhaust", counts, exhaust, exhaustWay(self), nil, nil, size)
end

-- What it has swallowed since the last goes out of the chute in one cough.
local function spit(self: TFx)
	self.IsSpitting = false
	local many = self.Swallowed
	if many == 0 then return end
	self.Swallowed = 0
	self.SpatAt = self.Clock
	local from = bend(self)
	if not from then return end
	self.Turn += 1
	burst("Spit", Tune.SPIT, from, jetWay(self, 9, 0), self.Bricks, self.Turn)
	throwBricks(self, from, Tune.SPIT_BRICKS + math.min(many - 1, 3) * 2)
	lands(self)
	local on = self.On
	local exhaust = spot(self, EXHAUST)
	if exhaust then
		burst("Pop", Tune.POP, exhaust, exhaustWay(self), nil, nil, if on.IsClose then Tune.CLOSE_SMOKE else 1)
	end
	if not on.IsClose then return end
	local side = random:NextInteger(0, 1) * 2 - 1
	on.Answer(Tune.GULP_KICK * V(1, 0, side), Tune.GULP_SHAKE, 0)
end

local function gulped(self: TFx)
	self.Swallowed += 1
	if self.IsSpitting then return end
	self.IsSpitting = true
	fxLater.Add(self.Later, math.max(self.Clock + Tune.THROUGH, self.SpatAt + Tune.SPIT_GAP), function()
		spit(self)
	end)
end

function lawnMowerFx.Swing(self: TFx, swing: { Feet: Vector3, Way: Vector3 })
	self.Feet, self.Way = swing.Feet, swing.Way
end

function lawnMowerFx.Blow(_self: TFx) end

function lawnMowerFx.Told(_self: TFx, _code: number, _value: number, _spot: Vector3?) end

-- A body the blade met, or one the jet did.
function lawnMowerFx.Bite(self: TFx, bite: any)
	local colors = bite.Bricks or PLAIN
	local way = self.Way
	local right = rightOf(way)
	local out = bite.Feet - self.Feet
	local radius = bite.Radius or 1
	local ahead, across = out:Dot(way), out:Dot(right)
	self.Turn += 1
	local isMown = ahead <= Tune.LANE_AHEAD + radius + 0.2
		and ahead > -radius
		and math.abs(across) <= Tune.LANE_HALF + radius + 0.2
	if not isMown then
		if bite.Index % Tune.PELTS ~= 0 and not bite.IsKill then return end
		burst("Pelt", Tune.PELT, bite.At - jetWay(self, 0, 0) * 0.7, jetWay(self, 14, 0), colors, self.Turn)
		return
	end
	self.Bodies += 1
	self.Bricks = colors
	self.EatingUntil = self.Clock + Tune.EATS_FOR
	if bite.IsKill then
		self.Kills += 1
	end
	if radius > 1.8 then
		self.IsBig = true
		local lip = spot(self, LIP)
		if lip then
			burst("Sparks", Tune.SPARKS, lip + V(0, 0.4, 0), V(0, 0.8, 0) - way * 0.35 - right * 0.3, colors, self.Turn)
		end
		return
	end
	-- Across the shins, on the holder's side of them; the bits off the lip, to one side and the other in turn.
	if bite.Index > Tune.CHOPS then return end
	local side = if self.Turn % 2 == 0 then 1 else -1
	local at = bite.Feet + V(0, Tune.CHOP_HIGH + random:NextNumber(-0.35, 0.35), 0) - way * 0.6
	burst("Cut", Tune.CUT, at, right * side - way * 0.3 + V(0, 0.2, 0))
	local lip = spot(self, LIP)
	if not lip then return end
	burst("Wave", Tune.WAVE, lip + right * side * 0.9, right * side + way * 0.35 + V(0, 0.75, 0), colors, self.Turn)
end

-- What is owed of `key` at `rate` a second, whole.
local function due(self: TFx, key: string, rate: number, dt: number): number
	local owed = (self.Owed[key] or random:NextNumber()) + rate * dt
	local count = math.floor(owed)
	self.Owed[key] = owed - count
	return count
end

-- A frame of the hose: out of the chute's mouth, round the bend and on. In first person too it is in the world where it
-- is, at its true depth: what stands in front of it hides it.
local function pour(self: TFx, dt: number)
	local chute, bent = spot(self, CHUTE), bend(self)
	if not chute or not bent or not template("Hose") then return end
	self.Turn += 1
	local colors, turn = self.Bricks, self.Turn
	local way = jetWay(self, 8, random:NextNumber(-Tune.ASKEW, Tune.ASKEW))
	local hose = kitLayers.Place(kit, "Hose", bent + way * random:NextNumber(0, 1), way)
	paint(hose, colors, turn)
	for layer, rate in Tune.HOSE do
		emit(hose, layer, due(self, layer, rate, dt))
	end
	-- A point of the bend's quarter circle, and the way along it there.
	local along = random:NextNumber(0, 0.9)
	local right = rightOf(self.Way)
	local around = math.rad(90 - Tune.RIGHT) * along
	local throat = kitLayers.Place(
		kit,
		"Throat",
		chute
			+ right * math.sin(math.pi / 2 * along) * Tune.BENT_RIGHT
			+ self.Way * (1 - math.cos(math.pi / 2 * along)) * Tune.BENT_AHEAD,
		right * math.cos(around) + self.Way * math.sin(around)
	)
	paint(throat, colors, turn + 1)
	for layer, rate in Tune.THROAT do
		emit(throat, layer, due(self, layer .. "Throat", rate, dt))
	end
	local thrown = due(self, "Bricks", Tune.POURED_BRICKS, dt)
	if thrown > 0 then throwBricks(self, bent, thrown) end
	lands(self)
end

-- With nothing to eat it cuts grass: a few clippings out of the chute, low and short.
local function spill(self: TFx, dt: number, walk: number)
	local count = due(self, "Spill", Tune.SPILL * (1 + math.abs(walk) * Tune.SPILL_ROLLING), dt)
	if count == 0 or not template("Spill") then return end
	local chute = spot(self, CHUTE)
	if not chute then return end
	local way = rightOf(self.Way) + self.Way * random:NextNumber(-0.1, 0.5) + V(0, 0.25, 0)
	emit(kitLayers.Place(kit, "Spill", chute, way), "Lit", count)
end

-- The blade's two ends as strokes, and the cord to the hand that pulls it.
local function stepRide(self: TFx, frame: any)
	local carried, host = self.Carried, self.On.Piece("Body")
	if not carried or not host then return end
	heldRide.Carry(carried, host)
	local state = frame.State
	local scale = self.On.Scale
	local isBlurred = state.Rev > Tune.BLUR_FROM
	if isBlurred ~= self.IsBlurred then
		self.IsBlurred = isBlurred
		for _, blur in self.Blurs do
			blur.Beam.Enabled = isBlurred
		end
	end
	if isBlurred then
		local middle, radius = (SHAFT - MIDDLE) * scale, Tune.BLUR_RADIUS * scale
		for index, blur in self.Blurs do
			local front = state.BladeTurn + index * math.pi
			for step, place in { blur.Front, blur.Back } do
				local angle = front - (step - 1) * Tune.BLUR
				local out = V(math.cos(angle), 0, -math.sin(angle))
				-- Both along the stroke, from its front back.
				local along = V(math.sin(angle), 0, math.cos(angle))
				place.CFrame = CFrame.fromMatrix(middle + out * radius, along, out)
			end
		end
	end
	local pulled = mowerMotion.Pulled(state)
	local isPulled = pulled > 0.02
	local cord, cordEnd = self.Cord, self.CordEnd
	if not cord or not cordEnd then return end
	if isPulled ~= self.IsPulled then
		self.IsPulled = isPulled
		cord.Enabled = isPulled
	end
	if not isPulled then return end
	local fist
	if self.On.IsClose then
		local _, left = mowerMotion.FirstPersonFists(state, 0)
		fist = mowerMotion.HeldFirstPerson(state):PointToObjectSpace(left)
	else
		fist = mowerMotion.Held(state):PointToObjectSpace(mowerMotion.LeftHand(state))
	end
	cordEnd.CFrame = CFrame.new(host.CFrame:PointToObjectSpace(frame.Held * fist))
end

-- The engine: its loops, its puffs, what it blows out from under it.
local function stepEngine(self: TFx, state: any, isEating: boolean)
	local on = self.On
	local clock, rev, load = self.Clock, state.Rev, state.Load
	local isRunning = state.IsRunning
	if state.Starts ~= self.Starts then
		self.Starts = state.Starts
		on.Sound("Start")
		puff(self, Tune.CATCHES)
	end
	if self.WasRunning and not isRunning then on.Sound("Stop") end
	self.WasRunning = isRunning
	if isRunning or self.HasRun then
		on.Loop("Run", isRunning, math.clamp(0.35 + math.abs(state.Walk) * 0.3 + load * 0.35, 0, 1))
	end
	self.HasRun = isRunning
	if isEating or self.IsChewing then on.Loop("Chew", isEating, load) end
	self.IsChewing = isEating

	if rev > 0.15 and clock >= self.NextPuff then
		self.NextPuff = clock
			+ (if isEating and not on.IsClose then Tune.PUFF_LOADED else Tune.PUFF_EVERY / math.max(rev, 0.3))
		puff(self, Tune.PUFF)
	end
	if rev > 0.5 and clock >= self.NextSpray then
		self.NextSpray = clock + Tune.SPRAY_EVERY
		self.Turn += 1
		local skirt = SKIRTS[self.Turn % #SKIRTS + 1]
		local from = spot(self, skirt)
		if from then
			local out = rightOf(self.Way) * -math.sign(skirt.Z) - self.Way * 0.35 + V(0, 0.45, 0)
			burst("Spray", Tune.SPRAY, from, out)
		end
	end
	if state.Slams ~= self.Slams then
		self.Slams = state.Slams
		for _, wheel in FRONT_WHEELS do
			local at = spot(self, wheel)
			if at then burst("Dust", Tune.DUST, at, rightOf(self.Way) * -math.sign(wheel.Z) + V(0, 0.1, 0)) end
		end
	end
end

function lawnMowerFx.Step(self: TFx, frame: any)
	self.Clock += frame.Dt
	self.Feet, self.Way = frame.Feet, frame.Way
	local state = frame.State
	local clock = self.Clock
	local isEating = clock < self.EatingUntil

	-- The mouth under the deck, open while the blade turns.
	local isOpen = state.IsRunning
	if isOpen ~= self.IsOpen then
		self.IsOpen = isOpen
		if isOpen then
			swallows.Open(
				self,
				function(): Vector3?
					return self.Feet + self.Way * Tune.MOUTH_AHEAD + V(0, Tune.MOUTH_DEEP, 0)
				end,
				Tune.MOUTH_RADIUS,
				function()
					gulped(self)
				end
			)
		else
			swallows.Close(self)
		end
	end

	if self.Bodies > 0 then
		mowerMotion.Feed(state, self.Bodies, self.Kills, self.IsBig)
		if self.On.IsClose and self.Kills == 0 then self.On.Answer(Vector3.zero, Tune.NIBBLE_SHAKE, 0) end
		self.Bodies, self.Kills, self.IsBig = 0, 0, false
	end
	fxLater.Step(self.Later, clock)
	if isEating then
		pour(self, frame.Dt)
	elseif state.IsRunning then
		spill(self, frame.Dt, state.Walk)
	end
	stepEngine(self, state, isEating)
	stepRide(self, frame)
end

-- The frame's last burst is behind it, whoever's: once a frame after every holder's Step.
function lawnMowerFx.EndFrame(timeScale: number)
	thrownPieces.Step(bricks, timeScale)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(lawnMowerFx)
