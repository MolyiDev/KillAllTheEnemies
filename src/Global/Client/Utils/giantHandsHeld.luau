-- What burns round the heart a Giant Hands holder keeps between their hands, and what goes from it to the arm that strikes
-- (giantHandsFx): a gush of its melt thrown to that hand at the press and caught there; the arm itself, its glow and its
-- lightning are giantHandsStone's. The heart itself: embers drawn up off it, small violet arcs between its stones, and a blaze as the
-- sixth shot nears; all of it rides the held tool's Handle (heldRide), so it is where the heart is drawn.
local Workspace = game:GetService("Workspace")

local fxBudget = require(script.Parent.fxBudget)
local giantHandsStone = require(script.Parent.giantHandsStone)
local heldFx = require(script.Parent.heldFx)
local heldRide = require(script.Parent.heldRide)

local giantHandsHeld = {}

-- Heart: its middle, drawn `Scale` times its size. Charge: how near the sixth shot is. Beat: how long since its last thump, 0 to 1.
-- IsClose: first person's. Host: the part it is drawn on. The rest: giantHandsStone.THolding.
export type TView = {
	Heart: CFrame,
	Scale: number,
	Charge: number,
	IsClose: boolean,
	IsFresh: boolean,
	Host: BasePart,
	Beat: number?,
	Base: CFrame,
	Ground: number?,
	Meet: Vector3,
	IsGold: boolean,
	RightThrow: giantHandsStone.TThrow,
	LeftThrow: giantHandsStone.TThrow,
}

local UP = Vector3.yAxis
local Tune = table.freeze({
	-- A second, at rest and at the sixth.
	EMBERS = { 5, 14 },
	VIOLET = { 3, 8 },
	BLAZE = { 0, 20 },
	BLAZE_FROM = 0.5,
	GLOW = 4,
	-- Its light, never over 0.35 with every thump in it.
	LIGHT = { 0.1, 0.24 },
	LIGHT_THUMP = 0.1,
	-- The arcs: how far out of the middle they jump, how long one stands, how long until the next (at rest, at the sixth).
	ARC_OUT = 1.15,
	ARC_LIVES = 0.07,
	ARC_WAITS = { 0.5, 0.1 },
	ARC_WIDE = 0.42,

	-- The heart is full once its charge has come up past this, and the Clap is next: a flash, cubes off it, and a pulse that runs
	-- PULSE_TURNS times round it in PULSE seconds, as wide as that; then all of it burns FULL_MORE times as hard until the Clap.
	FULL = 0.9,
	PULSE = 0.4,
	PULSE_TURNS = 1.5,
	PULSE_WIDE = 1.9,
	PULSE_LONG = 2,
	SPARKS = 12,
	FULL_MORE = 1.7,
	-- Its melt thrown to a fist: for so long, so many cubes each time, there in FEED_LIVES; then caught.
	FEED = 0.07,
	FEED_EACH = 2,
	FEED_EVERY = 0.016,
	FEED_LIVES = 0.08,
	-- The catch stays on the hand for so long.
	CATCH_LIVES = 0.12,
	CATCH = 5,
	CLOSE_LIGHT = 0.55,
	FAR = 90,
})
type TArc = { Beam: Beam, A: Attachment, B: Attachment, Until: number, Next: number }
-- A hand of theirs: where it is, and until when it is fed.
type TArm = {
	Side: number,
	Palm: Vector3,
	-- How fast it goes, beside the heart.
	Moves: Vector3,
	Was: Vector3?,
	FedUntil: number,
	NextAt: number,
	CatchAt: number,
	-- What bursts on the hand as it has it, kept on it until then.
	Catch: Attachment?,
	CaughtUntil: number,
}
type THeld = {
	Carrier: BasePart,
	Weld: Weld,
	Streams: { [string]: ParticleEmitter },
	Rates: { [string]: number },
	Lamp: PointLight?,
	Arcs: { TArc },
	Feed: Attachment?,
	SteppedAt: number,
	Sides: { TArm },
	-- Full, and since when.
	IsFull: boolean,
	FullAt: number,
	IsClose: boolean,
}

local helds: { [Model]: THeld } = {}
local kit: Instance? = nil
local clock = 0
local random = Random.new()
local ARCS = giantHandsStone.BOLTS

function giantHandsHeld.SetKit(folder: Instance?)
	kit = folder
end

local function newArcs(thread: Beam, carrier: BasePart): { TArc }
	local arcs = {}
	for index = 1, 2 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = carrier, carrier
		local beam = thread:Clone()
		beam.Texture = ARCS[index]
		beam.LightEmission, beam.Brightness, beam.Segments = 1, 2, 4
		beam.Color = ColorSequence.new(Color3.fromRGB(214, 160, 255))
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Parent = carrier
		arcs[index] = { Beam = beam, A = a, B = b, Until = 0, Next = random:NextNumber(0, 0.4) }
	end
	return arcs
end

local function newArm(side: number, catch: Attachment?): TArm
	return {
		Side = side,
		-- Until it is first looked for (Held).
		Palm = Vector3.zero,
		Moves = Vector3.zero,
		Was = nil,
		FedUntil = -math.huge,
		Catch = catch,
		CaughtUntil = -math.huge,
		NextAt = 0,
		CatchAt = math.huge,
	}
end

-- The kit's `name` on `carrier`, its emitters off.
local function newBurst(folder: Instance, name: string, carrier: BasePart): Attachment?
	local source = folder:FindFirstChild(name)
	if not source or not source:IsA("Attachment") then return nil end
	local copy = source:Clone()
	copy.Parent = carrier
	for _, child in copy:GetChildren() do
		if child:IsA("ParticleEmitter") then heldFx.Add(child) end
	end
	return copy
end

local function newHeld(view: TView): THeld?
	local folder = kit
	if not folder then return nil end
	local source = folder:FindFirstChild(if view.IsClose then "HeartClose" else "Heart")
	local thread = folder:FindFirstChild("Arc")
	if not source or not thread or not thread:IsA("Beam") then return nil end
	local carrier, weld = heldRide.Carrier("GiantHandsHeart")
	local streams = {}
	local fires = source:Clone()
	fires.Parent = carrier
	for _, child in fires:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		child.Rate, child.Enabled = 0, true
		heldFx.Add(child)
		streams[child.Name] = child
	end
	local lamp = nil
	local lampSource = folder:FindFirstChild("HeartLight")
	if lampSource then
		local copy = lampSource:Clone()
		copy.Parent = carrier
		lamp = copy:FindFirstChildOfClass("PointLight")
		if lamp then lamp.Enabled = true end
	end
	local catch = if view.IsClose then "CatchClose" else "Catch"
	return {
		Carrier = carrier,
		Weld = weld,
		Streams = streams,
		Rates = {},
		Lamp = lamp,
		Arcs = newArcs(thread, carrier),
		Feed = newBurst(folder, if view.IsClose then "FeedClose" else "Feed", carrier),
		Sides = {
			newArm(1, newBurst(folder, catch, carrier)),
			newArm(-1, newBurst(folder, catch, carrier)),
		},
		SteppedAt = clock,
		-- Taken out full, it was told of already.
		IsFull = view.Charge >= Tune.FULL,
		FullAt = -math.huge,
		IsClose = view.IsClose,
	}
end

function giantHandsHeld.Drop(shooter: Model)
	local held = helds[shooter]
	if not held then return end
	helds[shooter] = nil
	held.Carrier:Destroy()
end

local function mix(range: { number }, share: number): number
	return range[1] + (range[2] - range[1]) * share
end

local function rate(held: THeld, name: string, asked: number)
	-- In steps of a half: each is a write.
	local own = math.round(asked * 2) / 2
	local emitter = held.Streams[name]
	if not emitter or held.Rates[name] == own then return end
	held.Rates[name] = own
	emitter.Rate = own
end

-- The pulse: its two arcs on opposite sides, chasing each other round the heart.
local function stepPulse(held: THeld, view: TView): boolean
	local share = (clock - held.FullAt) / Tune.PULSE
	if share >= 1 then return false end
	-- Seen whole from where you are: round its rim, leant a little.
	local camera = Workspace.CurrentCamera.CFrame
	local right, up = camera.XVector, (camera.YVector + camera.ZVector * 0.5).Unit
	local out = Tune.ARC_OUT * 1.15 * view.Scale
	local wide = Tune.PULSE_WIDE * view.Scale * (1 - share * 0.4)
	for index, arc in held.Arcs do
		local from = share * Tune.PULSE_TURNS * 2 * math.pi + index * math.pi
		local to = from - Tune.PULSE_LONG
		arc.A.Position = (right * math.cos(from) + up * math.sin(from)) * out
		arc.B.Position = (right * math.cos(to) + up * math.sin(to)) * out
		arc.Beam.Width0, arc.Beam.Width1 = wide, wide * 0.5
		arc.Beam.Enabled = true
		arc.Until, arc.Next = clock, clock
	end
	return true
end

local function stepArcs(held: THeld, view: TView)
	if stepPulse(held, view) then return end
	for _, arc in held.Arcs do
		if arc.Beam.Enabled then
			if clock >= arc.Until then arc.Beam.Enabled = false end
			continue
		end
		if clock < arc.Next then continue end
		arc.Until = clock + Tune.ARC_LIVES
		arc.Next = arc.Until + mix(Tune.ARC_WAITS, view.Charge) * random:NextNumber(0.5, 1.5)
		local out = Tune.ARC_OUT * view.Scale
		local from = random:NextUnitVector()
		local to = (from + random:NextUnitVector() * 1.2).Unit
		arc.A.Position, arc.B.Position = from * out, to * out
		arc.Beam.Texture = ARCS[random:NextInteger(1, #ARCS)]
		local wide = Tune.ARC_WIDE * view.Scale
		arc.Beam.Width0, arc.Beam.Width1 = wide, wide
		arc.Beam.Enabled = true
	end
end

local function emit(holder: Attachment, name: string, count: number)
	local emitter = holder:FindFirstChild(name)
	if emitter and emitter:IsA("ParticleEmitter") then fxBudget.Emit(emitter, count) end
end

-- Its melt on the way to a fist, aimed anew each time at where that will be: it is thrown up as it is fed.
local function stepFeed(held: THeld, view: TView, own: TArm, dt: number)
	local feed, catch = held.Feed, own.Catch
	if not feed or not catch then return end
	local now = own.Palm - view.Heart.Position
	local was = own.Was
	own.Was = now
	if was and dt > 1e-3 then own.Moves = (now - was) / dt end
	local off = now + own.Moves * Tune.FEED_LIVES
	local far = off.Magnitude
	if clock >= own.CatchAt then
		own.CatchAt = math.huge
		own.CaughtUntil = clock + Tune.CATCH_LIVES
		catch.CFrame = CFrame.new(now)
		emit(catch, "Glow", 1)
		emit(catch, "Cubes", Tune.CATCH)
	end
	if clock < own.CaughtUntil then catch.CFrame = CFrame.new(now) end
	if clock > own.FedUntil or clock < own.NextAt or far < 0.1 then return end
	own.NextAt = clock + Tune.FEED_EVERY
	local up = off / far
	local side = if math.abs(up.Y) < 0.9 then up:Cross(UP).Unit else Vector3.xAxis
	feed.CFrame = CFrame.fromMatrix(Vector3.zero, side, up)
	local speed = far / Tune.FEED_LIVES
	local emitter = feed:FindFirstChild("Cubes")
	if emitter and emitter:IsA("ParticleEmitter") then
		emitter.Speed = NumberRange.new(speed * 0.85, speed)
		fxBudget.Emit(emitter, Tune.FEED_EACH)
	end
end

-- Where `shooter`'s hand of `side` is; nil with nothing held.
function giantHandsHeld.Palm(shooter: Model, side: number): Vector3?
	local held = helds[shooter]
	return if held then held.Sides[if side == 1 then 1 else 2].Palm else nil
end

-- The heart gives `shooter`'s arm of `side` what it strikes with.
function giantHandsHeld.Feed(shooter: Model, side: number)
	local held = helds[shooter]
	if not held then return end
	local own = held.Sides[if side == 1 then 1 else 2]
	own.FedUntil, own.NextAt, own.CatchAt = clock + Tune.FEED, clock, clock + Tune.FEED_LIVES
end

-- Each frame for each holder, after its hands are where they are (giantHandsStone.Hold).
function giantHandsHeld.Held(shooter: Model, view: TView)
	local held = helds[shooter]
	if held and held.IsClose ~= view.IsClose then
		giantHandsHeld.Drop(shooter)
		held = nil
	end
	if not held then
		local made = newHeld(view)
		if not made then return end
		helds[shooter] = made
		held = made
	end
	heldRide.Place(held.Weld, view.Host, view.Host.CFrame:Inverse(), CFrame.new(view.Heart.Position))
	if not held.Carrier.Parent then held.Carrier.Parent = Workspace end
	local isFar = (Workspace.CurrentCamera.CFrame.Position - view.Heart.Position).Magnitude > Tune.FAR
	local share = if isFar then 0 else math.clamp(fxBudget.Share(), 0.35, 1)
	local charge = math.clamp(view.Charge, 0, 1)
	local isFull = charge >= Tune.FULL
	if isFull and not held.IsFull and not isFar then
		held.FullAt = clock
		if held.Streams.Flash then fxBudget.Throw(held.Streams.Flash, 1) end
		if held.Streams.Spark then fxBudget.Emit(held.Streams.Spark, Tune.SPARKS) end
	end
	held.IsFull = isFull
	if isFull then
		share *= Tune.FULL_MORE
	end
	local thump = math.exp(-(view.Beat or 1) * 5)
	rate(held, "Embers", mix(Tune.EMBERS, charge) * share)
	rate(held, "Violet", mix(Tune.VIOLET, charge) * share)
	rate(held, "Blaze", mix(Tune.BLAZE, math.clamp((charge - Tune.BLAZE_FROM) / (1 - Tune.BLAZE_FROM), 0, 1)) * share)
	rate(held, "Glow", if isFar then 0 else Tune.GLOW)
	local lamp = held.Lamp
	if lamp then
		-- In steps too: a light's write draws anew all it lights.
		local bright = if isFar
			then 0
			else math.round(
				(mix(Tune.LIGHT, charge) + Tune.LIGHT_THUMP * thump)
					* (if view.IsClose then Tune.CLOSE_LIGHT else 1)
					* 50
			) / 50
		if held.Rates.Lamp ~= bright then
			held.Rates.Lamp = bright
			lamp.Brightness = bright
		end
	end
	if not isFar then stepArcs(held, view) end
	local since = clock - held.SteppedAt
	held.SteppedAt = clock
	for _, own in held.Sides do
		-- With no arm of his drawn (no model in this place), all of it stays at the heart.
		own.Palm = giantHandsStone.Tip(shooter, own.Side) or view.Heart.Position
		if not isFar then stepFeed(held, view, own, since) end
	end
end

function giantHandsHeld.Step(dt: number)
	clock += dt
end

return giantHandsHeld
