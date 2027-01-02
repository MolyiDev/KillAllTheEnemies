-- Lines of silk between two moving things (the Bent Miner's drag line, the Web Spinner's threads), each a row of fine
-- glowing threads laid end to end every frame from one end to the other as they stand (never a Beam: VFX.md 43), but for
-- the Web Spinner's own, which hang straight: one Beam each (NewStrand), nothing to lay between its two ends. A held
-- line hangs slack or pulls taut, rings when it is struck and carries a hump of light along it; one in flight ripples
-- behind its tip; one cut is two loose ends that spring back to what they hang from, whip, fall and thin away. Its
-- owner lays each line it holds once a frame; the loose ends are this module's (Step, once a frame for all).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local creatureFx = require(script.Parent.creatureFx)
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local viewEdges = require(script.Parent.Parent.Parent.GlobalClient.Utils.viewEdges)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local UP = Vector3.yAxis
local C = creatureFx.COLORS

local Tune = table.freeze({
	-- Threads out at once, of every line, loose end and lace.
	LIMIT = 300,
	-- Built ahead of the fight: a Bent Miner's line, and three Web Spinners casting or cut from their threads.
	WARMED = 48,
	-- A little short of white: full white blooms into a bar.
	COLOR = Color3.fromRGB(206, 210, 220),
	-- Each length runs on this share of its width past its ends, so a bend shows no notch.
	OVERLAP = 0.4,
	-- A held line is this much of its width at its middle and TIED times it where it is tied, by a power of the way.
	MIDDLE = 0.75,
	TIED = 1.5,
	TIED_POWER = 3,
	-- A struck line: swings a second, how fast they die, and how much thicker it is while they last.
	RING_HZ = 5.5,
	RING_DECAY = 5,
	RING_SWELL = 0.8,
	-- The hump of light along a line: its half length (a share of the line), how much thicker, how high it stands.
	HUMP = 0.16,
	HUMP_SWELL = 1,
	HUMP_UP = 0.35,
	-- In flight: coils along it, how fast they run back from the tip.
	COILS = 1.5,
	COIL_SPEED = 7,
	-- A loose end: seconds it lasts, the pull that sprang it (studs a second at its tip), its throw aside and up, how
	-- short it draws up (never under LEAST studs) and how soon, its fall and how much of its speed it keeps a step.
	LOOSE = 0.8,
	SPRING = 58,
	ASIDE = 26,
	THROWN_UP = 17,
	SHRINK = 0.45,
	LEAST = 2.4,
	SHRINK_SECONDS = 0.22,
	GRAVITY = 70,
	KEEP = 0.975,
	SUB_STEP = 1 / 60,
	SUB_STEPS = 4,
	PASSES = 4,
	-- Bursts of breaking silk that may be thrown at different places in one frame.
	COPIES = 4,
	-- Farther than this from the camera's focus a line is laid in FAR_SHARE of its lengths.
	FAR = 80,
	FAR_SHARE = 0.4,
	-- How far a held line sways and hangs off the straight one between its ends (studs), at most.
	STRAYS = 6,
	-- A sag this near where it is going is there.
	SETTLED = 1e-4,
	-- A fight's thread is given this share of its length more than it needs (SPARE studs at most), hidden in the next one,
	-- and sized again only once it is short or has twice that over, or is this share off its thickness: a new size has
	-- the engine build the part again (3 ms of a phone's frame with 60 monsters: performance/bench/LOOP.md, silk).
	SPARE_SHARE = 0.12,
	SPARE = 0.25,
	WIDE_SHARE = 0.12,
	-- One with a look of its own is seen from near, and sized as soon as it is this far off.
	NEAR_STEP = 0.004,
	NEAR_WIDE_STEP = 0.0005,
	-- A straight thread (a Beam): as bright as the glowing lengths beside it, moved once an end is this far off (studs), as
	-- thick to this share of itself; how many lengths it breaks into when it is cut.
	STRAND_BRIGHTNESS = 3,
	STRAND_STEP = 0.01,
	STRAND_WIDE_STEP = 0.05,
	CUT_LENGTHS = 5,
})

-- A line's own colour and material in place of the fight's glowing silk (a story scene's: the cave's webs near the lens).
export type TLook = { Name: string, Color: Color3, Material: Enum.Material }

export type TLine = {
	Movers: { motorParts.TMover },
	-- Its lengths' joints as last laid, one more than its lengths: what a cut starts from.
	Points: { Vector3 },
	Thick: number,
	Age: number,
	-- How low it hangs, a share of its length; eased toward SagTo at SagRate a second.
	Sag: number,
	SagTo: number,
	SagRate: number,
	-- A ring: how wide it began, and its age.
	Ring: number,
	RingAge: number,
	-- A hump on its way: its age, how long it takes, and whether it runs from the far end back.
	HumpAge: number?,
	HumpSeconds: number,
	IsHumpBack: boolean,
}

-- One straight thread (NewStrand): the points it hangs between, how thick it is, and its ring (TLine's), with what was last
-- written of it.
export type TStrand = {
	Beam: Beam,
	Near: Attachment,
	Far: Attachment,
	From: Vector3,
	To: Vector3,
	Thick: number,
	Wide: number,
	Ring: number,
	RingAge: number,
	IsOn: boolean,
}

-- One end of a cut line: `Pin` says where it hangs from (nil: from nothing any more).
type TLoose = {
	Movers: { motorParts.TMover },
	Points: { Vector3 },
	Last: { Vector3 },
	Pin: (() -> Vector3?)?,
	Rest: number,
	Shrink: number,
	Thick: number,
	Age: number,
	Owed: number,
	FloorY: number,
}

type TBurst = { At: Attachment, Emitters: { [string]: ParticleEmitter } }

local silkLine = {}

local pool = motorParts.NewPool("SilkLines", Tune.LIMIT)
-- What of it is somebody's now; and while none of it is drawn (SetOut), how big each piece was.
local held: { [motorParts.TMover]: boolean } = {}
local sizes: { [motorParts.TMover]: Vector3 } = {}
-- Each thread's thickness and length as last written: no thickness and a length of 0 for one that is not there.
local wides: { [motorParts.TMover]: number }, longs: { [motorParts.TMover]: number } = {}, {}
local isOut = false
local loose: { TLoose } = {}
-- The straight threads somebody holds, and the ones to be used again.
local strands: { [TStrand]: boolean } = {}
local spareStrands: { TStrand } = {}
local threadTemplate: BasePart? = nil
-- A thread of each look asked for, by its name: the pool keeps each one's lengths apart, so none ever changes colour.
local lookTemplates: { [string]: BasePart } = {}
local beadTemplate: BasePart? = nil
local bursts: { TBurst } = {}
-- The ones that run in real time, whatever the match's clock (a story scene's: the match is held under it).
local realBursts: { TBurst } = {}
local nextBurst = 0
local random = Random.new()

local function newTemplate(name: string, shape: Enum.MeshType): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.Color = Tune.COLOR
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = shape
	mesh.Scale = Vector3.new(0.1, 0.1, 1)
	mesh.Parent = part
	return part
end

local function thread(look: TLook?): BasePart
	if look then
		local found = lookTemplates[look.Name]
		if found then return found end
		local made = newTemplate(`Thread{look.Name}`, Enum.MeshType.Brick)
		made.Color, made.Material = look.Color, look.Material
		lookTemplates[look.Name] = made
		return made
	end

	local made = threadTemplate or newTemplate("Thread", Enum.MeshType.Brick)
	threadTemplate = made
	return made
end

local function vanish(mover: motorParts.TMover)
	if longs[mover] == 0 then return end
	wides[mover], longs[mover] = nil, 0
	(mover.Mesh :: SpecialMesh).Scale = Vector3.zero
end

-- The thread `thick` across and `length` from joint to joint, written only when what it is will not do.
local function resize(mover: motorParts.TMover, thick: number, length: number)
	local long = length + thick * Tune.OVERLAP * 2
	local wide, had = wides[mover], longs[mover]
	local spare = 0
	if mover.Template == threadTemplate then
		spare = math.min(long * Tune.SPARE_SHARE, Tune.SPARE)
		if wide and math.abs(thick - wide) <= wide * Tune.WIDE_SHARE and had >= long and had <= long + spare * 2 then
			return
		end
	elseif wide and math.abs(thick - wide) <= Tune.NEAR_WIDE_STEP and math.abs(long - had) <= Tune.NEAR_STEP then
		return
	end

	wides[mover], longs[mover] = thick, long + spare;
	(mover.Mesh :: SpecialMesh).Scale = Vector3.new(thick, thick, long + spare)
end

-- A length laid from `from` to `to`, `thick` across; one of no length is not there.
local function layThread(mover: motorParts.TMover, from: Vector3, to: Vector3, thick: number)
	local span = to - from
	local length = span.Magnitude
	if isOut or length < 1e-3 or thick <= 0 then
		vanish(mover)
		return
	end
	local up = if math.abs(span.Y) > 0.99 * length then Vector3.xAxis else UP
	mover.Joint.Transform = CFrame.lookAt(from:Lerp(to, 0.5), to, up)
	resize(mover, thick, length)
end

-- How thick a held line is `along` its way (0 to 1): it thins to its middle and widens into what it ties.
local function widthAt(along: number): number
	return Tune.MIDDLE + (Tune.TIED - Tune.MIDDLE) * math.abs(2 * along - 1) ^ Tune.TIED_POWER
end

-- That for each length of a line of `lengths`, worked out once.
local widths: { [number]: { number } } = {}
local function widthsOf(lengths: number): { number }
	local found = widths[lengths]
	if found then return found end
	local made = table.create(lengths)
	for n = 1, lengths do
		made[n] = widthAt((n - 0.5) / lengths)
	end
	widths[lengths] = made
	return made
end

-- How many lengths a line at `at` gets of the `lengths` its owner would like: fewer far off and on a weaker device.
function silkLine.LengthsAt(at: Vector3, lengths: number): number
	local share = if creatureFx.IsNear(at, Tune.FAR) then math.max(fxBudget.Share(), Tune.FAR_SHARE) else Tune.FAR_SHARE
	return math.max(math.ceil(lengths * share), 1)
end

local function put(mover: motorParts.TMover)
	held[mover], sizes[mover], wides[mover], longs[mover] = nil, nil, nil, nil
	motorParts.Release(pool, mover)
end

local function release(movers: { motorParts.TMover })
	for _, mover in movers do
		put(mover)
	end
	table.clear(movers)
end

-- `count` threads off the pool, nil when it has not that many left.
local function take(count: number, look: TLook?): { motorParts.TMover }?
	local movers = table.create(count)
	local template = thread(look)
	for i = 1, count do
		local mover = motorParts.Take(pool, template)
		if not mover then
			release(movers)
			return nil
		end
		movers[i] = mover
		held[mover] = true
	end
	return movers
end

-- `count` lengths of `look` built ahead and parked, at most `most` this call: true once they are.
function silkLine.Warm(count: number, look: TLook?, most: number): boolean
	return motorParts.WarmFree(pool, thread(look), count, most)
end

-- The fight's own threads built ahead, one a call: true once they are.
function silkLine.WarmFight(): boolean
	return silkLine.Warm(Tune.WARMED, nil, 1)
end

-- A line of `lengths` lengths `thick` across, nowhere until it is laid; nil when the pool is spent. `look`: not the
-- fight's glowing silk.
function silkLine.New(lengths: number, thick: number, look: TLook?): TLine?
	local movers = take(lengths, look)
	if not movers then return nil end
	return {
		Movers = movers,
		Points = table.create(lengths + 1, Vector3.zero),
		Thick = thick,
		Age = 0,
		Sag = 0,
		SagTo = 0,
		SagRate = 12,
		Ring = 0,
		-- Long still (never math.huge: its sine is not a number).
		RingAge = 1e3,
		HumpAge = nil,
		HumpSeconds = 0.25,
		IsHumpBack = false,
	}
end

function silkLine.Free(line: TLine)
	release(line.Movers)
end

-- The line hangs `share` of its length low from now, getting there at `rate` (a share of the way a second).
function silkLine.Slacken(line: TLine, share: number, rate: number)
	line.SagTo = share
	line.SagRate = rate
end

-- Strikes the line: it rings `size` studs either side.
function silkLine.Pluck(line: TLine, size: number)
	-- Struck while it still rings: never less than what is left of that.
	local left = line.Ring * math.exp(-line.RingAge * Tune.RING_DECAY)
	line.Ring = math.max(size, left)
	line.RingAge = 0
end

-- Sends a hump of light down the line in `seconds`, from its far end back to its near one with `isBack`.
function silkLine.Pulse(line: TLine, seconds: number, isBack: boolean)
	line.HumpAge = 0
	line.HumpSeconds = seconds
	line.IsHumpBack = isBack
end

local function axesOf(from: Vector3, to: Vector3): (Vector3, Vector3, Vector3)
	local way = to - from
	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local over = if way.Magnitude > 1e-3 then side:Cross(way.Unit) else UP
	return way, side, over
end

-- The line laid from `from` to `to` this frame, `dt` of enemy time since the last.
function silkLine.Lay(line: TLine, from: Vector3, to: Vector3, dt: number)
	line.Age += dt
	local sag = line.Sag + (line.SagTo - line.Sag) * (1 - math.exp(-line.SagRate * dt))
	if math.abs(line.SagTo - sag) < Tune.SETTLED then sag = line.SagTo end
	line.Sag = sag
	line.RingAge += dt
	local left = if line.RingAge < 2 then math.exp(-line.RingAge * Tune.RING_DECAY) else 0
	local hump, humpAge = -1, line.HumpAge
	if humpAge then
		humpAge += dt
		hump = humpAge / line.HumpSeconds
		if hump > 1 + Tune.HUMP then
			line.HumpAge = nil
			hump = -1
		else
			line.HumpAge = humpAge
			if line.IsHumpBack then hump = 1 - hump end
		end
	end

	local lengths = #line.Movers
	local points = line.Points
	-- Its joints are kept even unseen: a cut starts from them.
	if isOut or viewEdges.IsLineOff(from, to, Tune.STRAYS) then
		for n = 0, lengths do
			points[n + 1] = from:Lerp(to, n / lengths)
		end
		return
	end

	local isRinging = left > 0 and line.Ring > 0
	local hasHump = line.HumpAge ~= nil
	local way, side, over = axesOf(from, to)
	local span = way.Magnitude
	local wide = widthsOf(lengths)
	-- Taut and still: every length lies one way, turned once for them all.
	if sag == 0 and not isRinging and not hasHump and span > 1e-3 then
		local up = if math.abs(way.Y) > 0.99 * span then Vector3.xAxis else UP
		local turned = CFrame.lookAt(Vector3.zero, way, up)
		local step = way / lengths
		local at = from + step * 0.5
		local reach = span / lengths
		points[1] = from
		for n, mover in line.Movers do
			mover.Joint.Transform = turned + at
			at += step
			points[n + 1] = from + step * n
			resize(mover, line.Thick * wide[n], reach)
		end
		return
	end

	local turn = if isRinging then line.RingAge * Tune.RING_HZ * 2 * math.pi else 0
	-- From rest: it swings out first, then back.
	local swing = line.Ring * left * math.sin(turn)
	local ripple = line.Ring * left * 0.35 * math.sin(turn * 2.3)
	local drop = sag * span
	local thick = line.Thick * (1 + Tune.RING_SWELL * left * math.min(line.Ring, 1))
	local last, lastSwell = from, 0
	points[1] = from
	for n = 1, lengths do
		local along = n / lengths
		local arch = 4 * along * (1 - along)
		local swell = if hasHump then math.max(1 - math.abs(along - hump) / Tune.HUMP, 0) else 0
		local point = from
			+ way * along
			- UP * (drop * arch)
			+ side * (swing * math.sin(math.pi * along) + ripple * math.sin(2 * math.pi * along))
			+ over * (Tune.HUMP_UP * swell * arch)
		points[n + 1] = point
		local widened = wide[n] * (1 + Tune.HUMP_SWELL * math.max(swell, lastSwell))
		local mover = line.Movers[n]
		local length = (point - last).Magnitude
		if length < 1e-3 then
			-- One of no length is not there.
			vanish(mover)
		else
			local up = if math.abs(point.Y - last.Y) > 0.99 * length then Vector3.xAxis else UP
			mover.Joint.Transform = CFrame.lookAt((last + point) * 0.5, point, up)
			resize(mover, thick * widened, length)
		end
		last, lastSwell = point, swell
	end
end

-- The line laid through `points` (one more than its lengths), one width all along: for a line moved by its owner's sums.
function silkLine.LayThrough(line: TLine, points: { Vector3 })
	local own, last = line.Points, points[1]
	own[1] = last
	for n, mover in line.Movers do
		local point = points[n + 1]
		own[n + 1] = point
		layThread(mover, last, point, line.Thick)
		last = point
	end
end

-- The line flying, from what threw it to its `tip`: coils `loose_` studs wide running back along it.
function silkLine.Fly(line: TLine, from: Vector3, tip: Vector3, coil: number, dt: number)
	line.Age += dt
	local way, side, over = axesOf(from, tip)
	local lengths = #line.Movers
	local points = line.Points
	local last = from
	points[1] = from
	for n = 1, lengths do
		local along = n / lengths
		local wide = coil * 4 * along * (1 - along)
		local turn = (along * Tune.COILS - line.Age * Tune.COIL_SPEED) * 2 * math.pi
		local point = from + way * along + side * (math.sin(turn) * wide) + over * (math.cos(turn) * wide * 0.7)
		points[n + 1] = point
		layThread(line.Movers[n], last, point, line.Thick)
		last = point
	end
end

-- `movers` along `points` (one more than them) let loose from their first point's `pin`, sprung toward it.
local function letLoose(
	movers,
	points: { Vector3 },
	pin: (() -> Vector3?)?,
	thick: number,
	floorY: number,
	force: number
)
	local count = #points
	if #movers == 0 or count < 2 then
		release(movers)
		return
	end
	local total = 0
	for i = 2, count do
		total += (points[i] - points[i - 1]).Magnitude
	end
	local way, side = axesOf(points[1], points[count])
	local toPin = if way.Magnitude > 1e-3 then -way.Unit else UP
	local aside = side * (random:NextNumber(0.5, 1) * Tune.ASIDE * (if random:NextNumber() < 0.5 then -1 else 1))
	local last = table.create(count)
	for i, point in points do
		-- More the nearer the cut: the end cracks like a whip.
		local share = (i - 1) / (count - 1)
		local speed = toPin * (Tune.SPRING * share) + aside * (share * share) + UP * (Tune.THROWN_UP * share)
		last[i] = point - speed * (force * Tune.SUB_STEP)
	end
	loose[#loose + 1] = {
		Movers = movers,
		Points = points,
		Last = last,
		Pin = pin,
		Rest = total / (count - 1),
		Shrink = math.clamp(Tune.LEAST / math.max(total, 1e-3), Tune.SHRINK, 1),
		Thick = thick,
		Age = 0,
		Owed = 0,
		FloorY = floorY,
	}
end

-- Cuts the line `share` of the way along: each end springs back to what `nearPin` and `farPin` say it hangs from (nil:
-- from nothing, it falls), over a floor at `floorY`. The line is gone: its owner forgets it. Returns where it broke.
function silkLine.Cut(
	line: TLine,
	share: number,
	nearPin: (() -> Vector3?)?,
	farPin: (() -> Vector3?)?,
	floorY: number
): Vector3
	local movers, points = line.Movers, line.Points
	local lengths = #movers
	local at = math.clamp(math.round(share * lengths), 0, lengths)
	local nearMovers, farMovers = {}, {}
	local nearPoints, farPoints = {}, {}
	for n = 1, lengths do
		if n <= at then
			nearMovers[n] = movers[n]
		else
			farMovers[#farMovers + 1] = movers[lengths + 1 - (n - at)]
		end
	end
	for n = 1, at + 1 do
		nearPoints[n] = points[n]
	end
	for n = lengths + 1, at + 1, -1 do
		farPoints[#farPoints + 1] = points[n]
	end
	line.Movers = {}
	letLoose(nearMovers, nearPoints, nearPin, line.Thick, floorY, 1)
	letLoose(farMovers, farPoints, farPin, line.Thick, floorY, 1)
	return points[at + 1]
end

local function stepLoose(end_: TLoose, dt: number): boolean
	end_.Age += dt
	local life = end_.Age / Tune.LOOSE
	if life >= 1 then return false end
	local points, last = end_.Points, end_.Last
	local count = #points
	local rest = end_.Rest * (1 - (1 - end_.Shrink) * math.min(end_.Age / Tune.SHRINK_SECONDS, 1))
	local pin = if end_.Pin then end_.Pin() else nil
	end_.Owed = math.min(end_.Owed + dt, Tune.SUB_STEP * Tune.SUB_STEPS)
	local fall = UP * (-Tune.GRAVITY * Tune.SUB_STEP * Tune.SUB_STEP)
	local floorY = end_.FloorY + end_.Thick
	while end_.Owed >= Tune.SUB_STEP do
		end_.Owed -= Tune.SUB_STEP
		for i = 1, count do
			local point = points[i]
			points[i] = point + (point - last[i]) * Tune.KEEP + fall
			last[i] = point
		end
		for _ = 1, Tune.PASSES do
			if pin then points[1] = pin end
			for i = 2, count do
				local a, b = points[i - 1], points[i]
				local span = b - a
				local length = span.Magnitude
				-- Silk pulls and never pushes.
				if length <= rest or length < 1e-4 then continue end
				local over = span * ((length - rest) / length)
				if i == 2 and pin then
					points[i] = b - over
				else
					points[i - 1] = a + over * 0.5
					points[i] = b - over * 0.5
				end
			end
		end
		for i = 1, count do
			local point = points[i]
			if point.Y < floorY then points[i] = Vector3.new(point.X, floorY, point.Z) end
		end
	end
	if pin then points[1] = pin end

	local thick = end_.Thick * (1 - life * life)
	for n, mover in end_.Movers do
		layThread(mover, points[n], points[n + 1], thick)
	end
	return true
end

-- ============================== One straight thread ==============================

local function setOn(strand: TStrand, isOn: boolean)
	if strand.IsOn == isOn then return end
	strand.IsOn = isOn
	strand.Beam.Enabled = isOn
end

-- A straight thread `thick` across, one Beam between two points, nowhere until it is laid.
function silkLine.NewStrand(thick: number): TStrand
	local strand = table.remove(spareStrands)
	if not strand then
		local near, far = Instance.new("Attachment"), Instance.new("Attachment")
		near.Name, far.Name = "SilkNear", "SilkFar"
		local beam = Instance.new("Beam")
		beam.Name = "SilkStrand"
		beam.Attachment0, beam.Attachment1 = near, far
		beam.Color = ColorSequence.new(Tune.COLOR)
		beam.Transparency = NumberSequence.new(0)
		beam.Brightness = Tune.STRAND_BRIGHTNESS
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = near
		near.Parent, far.Parent = Workspace.Terrain, Workspace.Terrain
		strand = {
			Beam = beam,
			Near = near,
			Far = far,
			From = Vector3.zero,
			To = Vector3.zero,
			Thick = thick,
			Wide = 0,
			Ring = 0,
			RingAge = 1e3,
			IsOn = false,
		}
	end
	local new = strand :: TStrand
	new.Thick, new.Ring, new.RingAge = thick, 0, 1e3
	strands[new] = true
	return new
end

function silkLine.FreeStrand(strand: TStrand)
	if not strands[strand] then return end
	strands[strand] = nil
	setOn(strand, false)
	spareStrands[#spareStrands + 1] = strand
end

-- Strikes the thread: it swells and settles, `size` (1 at most) how hard.
function silkLine.PluckStrand(strand: TStrand, size: number)
	strand.Ring = math.clamp(size, strand.Ring * math.exp(-strand.RingAge * Tune.RING_DECAY), 1)
	strand.RingAge = 0
end

-- The thread from `from` to `to` this frame, `dt` of enemy time since the last: written only where it moved.
function silkLine.LayStrand(strand: TStrand, from: Vector3, to: Vector3, dt: number)
	strand.RingAge += dt
	-- An end off the screen is caught up before it can be seen (viewEdges' margin).
	if strand.IsOn and viewEdges.IsLineOff(from, to, Tune.STRAYS) then return end
	if (from - strand.From).Magnitude > Tune.STRAND_STEP then
		strand.From = from
		strand.Near.Position = from
	end
	if (to - strand.To).Magnitude > Tune.STRAND_STEP then
		strand.To = to
		strand.Far.Position = to
	end
	local wide = strand.Thick * (1 + Tune.RING_SWELL * strand.Ring * math.exp(-strand.RingAge * Tune.RING_DECAY))
	if math.abs(wide - strand.Wide) > strand.Thick * Tune.STRAND_WIDE_STEP then
		strand.Wide = wide
		strand.Beam.Width0, strand.Beam.Width1 = wide, wide
	end
	setOn(strand, not isOut)
end

-- Cuts the thread as Cut does a line: for as long as they whip, its loose ends are lengths of the pool's. It is gone.
function silkLine.CutStrand(
	strand: TStrand,
	share: number,
	nearPin: (() -> Vector3?)?,
	farPin: (() -> Vector3?)?,
	floorY: number
): Vector3
	local from, to = strand.From, strand.To
	silkLine.FreeStrand(strand)
	local lengths = silkLine.LengthsAt(from, Tune.CUT_LENGTHS)
	local line = silkLine.New(lengths, strand.Thick)
	if not line then return from:Lerp(to, share) end
	for n = 0, lengths do
		line.Points[n + 1] = from:Lerp(to, n / lengths)
	end
	return silkLine.Cut(line, share, nearPin, farPin, floorY)
end

-- ============================== What is wound round a body ==============================

export type TLace = { Movers: { motorParts.TMover }, Corners: { Vector3 } }

-- Silk wound `turns` times round a box `half` across (its half size), from `low` to `high` up it: a lace for Wind.
function silkLine.NewLace(half: Vector3, low: number, high: number, turns: number): TLace?
	local count = turns * 4
	local movers = take(count)
	if not movers then return nil end
	local corners = table.create(count + 1)
	for n = 0, count do
		local quarter = n % 4
		local x = if quarter == 0 or quarter == 3 then half.X else -half.X
		local z = if quarter < 2 then -half.Z else half.Z
		corners[n + 1] = Vector3.new(x, low + (high - low) * n / count, z)
	end
	return { Movers = movers, Corners = corners }
end

-- The lace on a body whose frame is `frame`, `share` of it wound on, `thick` across.
function silkLine.Wind(lace: TLace, frame: CFrame, share: number, thick: number)
	local corners = lace.Corners
	local wound = share * #lace.Movers
	local last = frame * corners[1]
	for n, mover in lace.Movers do
		local on = math.clamp(wound - n + 1, 0, 1)
		local to = frame * corners[n + 1]
		layThread(mover, last, last:Lerp(to, on), thick)
		last = to
	end
end

function silkLine.FreeLace(lace: TLace)
	release(lace.Movers)
end

-- ============================== Beads and bursts ==============================

-- A ball of glowing silk (a line's tip), unsized until PlaceBead; nil when the pool is spent.
function silkLine.NewBead(): motorParts.TMover?
	local made = beadTemplate or newTemplate("Bead", Enum.MeshType.Sphere)
	beadTemplate = made
	local bead = motorParts.Take(pool, made)
	if bead then held[bead] = true end
	return bead
end

function silkLine.PlaceBead(bead: motorParts.TMover, at: Vector3, size: Vector3, along: Vector3?)
	bead.Joint.Transform = if along and along.Magnitude > 1e-3 then CFrame.lookAt(at, at + along) else CFrame.new(at)
	local mesh = bead.Mesh
	if mesh then mesh.Scale = if isOut then Vector3.zero else size end
end

function silkLine.FreeBead(bead: motorParts.TMover)
	put(bead)
end

-- None of it is drawn while `out` (a scene gone truly black: it glows by itself), and what is still held then is back as it was. By its size:
-- out of the world and in again, all of it would be built anew by the engine.
function silkLine.SetOut(out: boolean)
	if isOut == out then return end
	isOut = out
	for mover in held do
		local mesh = mover.Mesh
		if not mesh then continue end
		if out then
			sizes[mover] = mesh.Scale
			mesh.Scale = Vector3.zero
		elseif sizes[mover] then
			mesh.Scale = sizes[mover]
			-- What was written while it was out did not hold.
			wides[mover], longs[mover] = nil, nil
		end
	end
	for strand in strands do
		if out then setOn(strand, false) end
	end
	if not out then table.clear(sizes) end
end

local function newBurst(isReal: boolean): TBurst
	local at = burstHost.New("SilkBurst")
	local numbers, ramp, SPRITES = creatureFx.Numbers, creatureFx.Ramp, creatureFx.SPRITES

	-- Its white-hot heart, gone in a blink, in a soft light of silk.
	local core = creatureFx.NewEmitter("SilkCore", SPRITES.BLOCK, at, isReal)
	core.Lifetime = NumberRange.new(0.07, 0.1)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 1.7, 1, 0.3 })
	core.Color = ramp(Color3.new(1, 1, 1), C.SILK)
	core.LightEmission = 1
	core.Brightness = 2
	core.ZOffset = 1

	local glow = creatureFx.NewEmitter("SilkGlow", SPRITES.SOFT, at, isReal)
	glow.Lifetime = NumberRange.new(0.2, 0.26)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 5.4, 0.3, 4, 1, 1 })
	glow.Transparency = numbers({ 0, 0.62, 1, 1 })
	glow.Color = ramp(Color3.new(1, 1, 1), C.SILK, C.SILK_DEEP)
	glow.LightEmission = 1
	glow.ZOffset = 0.5

	-- Splinters of the line thrown down its own way, gone before they slow.
	local bars = creatureFx.NewEmitter("SilkBars", SPRITES.BLOCK, at, isReal)
	bars.EmissionDirection = Enum.NormalId.Front
	bars.SpreadAngle = Vector2.new(16, 16)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.4, 1, -1.8 })
	bars.Lifetime = NumberRange.new(0.11, 0.19)
	bars.Speed = NumberRange.new(50, 95)
	bars.Drag = 6
	bars.Size = numbers({ 0, 0.62, 1, 0.22 })
	bars.Color = ramp(Color3.new(1, 1, 1), C.SILK, C.SILK_DEEP)
	bars.LightEmission = 0.8
	bars.Brightness = 1.5

	-- Flecks that burst out, slow and hang before they sink.
	local flecks = creatureFx.NewEmitter("SilkFlecks", SPRITES.BLOCK, at, isReal)
	flecks.Lifetime = NumberRange.new(0.55, 1.05)
	flecks.Speed = NumberRange.new(8, 26)
	flecks.Drag = 6
	flecks.Acceleration = Vector3.new(0, -7, 0)
	flecks.Size = numbers({ 0, 0.3, 0.15, 0.52, 0.75, 0.36, 1, 0 })
	flecks.Color = ramp(Color3.new(1, 1, 1), C.SILK, C.SILK_DEEP)
	flecks.LightEmission = 0.35

	return { At = at, Emitters = { Core = core, Glow = glow, Bars = bars, Flecks = flecks } }
end

-- Silk bursting at `at`, its splinters thrown along `along` (nil: none), `size` how much of it (1: a drag line torn).
-- `isReal`: in real time, the match held or not.
function silkLine.Burst(at: Vector3, along: Vector3?, size: number, isReal: boolean?)
	nextBurst = nextBurst % Tune.COPIES + 1
	local list = if isReal then realBursts else bursts
	local burst = list[nextBurst] or newBurst(isReal == true)
	list[nextBurst] = burst
	burstHost.Place(
		burst.At,
		if along and along.Magnitude > 1e-3 then CFrame.lookAt(at, at + along) else CFrame.new(at)
	)
	local emitters = burst.Emitters
	if size >= 0.5 then fxBudget.Emit(emitters.Core, 1, at) end
	if size >= 0.5 then fxBudget.Emit(emitters.Glow, 1, at) end
	if along then fxBudget.Emit(emitters.Bars, math.round(9 * size), at) end
	fxBudget.Emit(emitters.Flecks, math.round(16 * size), at)
end

-- Every loose end gone at once (a story scene over: its own would hang in the held match).
function silkLine.DropLoose()
	for _, end_ in loose do
		release(end_.Movers)
	end
	table.clear(loose)
end

-- Once a frame, by the kinds that hold lines: the loose ends whip on. Asked again in a frame it does nothing. `now`:
-- the clock of a story scene, which plays while the enemies' stands still.
local steppedAt = -1
function silkLine.Step(dt: number, now: number?)
	local clock = now or TimeCore.EnemyClock
	if dt <= 0 or steppedAt == clock then return end
	steppedAt = clock
	for i = #loose, 1, -1 do
		local end_ = loose[i]
		if stepLoose(end_, dt) then continue end
		release(end_.Movers)
		loose[i] = loose[#loose]
		loose[#loose] = nil
	end
end

return silkLine
