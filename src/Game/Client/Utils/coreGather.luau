-- How The Core comes: what lies on his lava lifts off it and goes round its middle, slowly, then faster, nearer and more of it, till the pool has it; and all of
-- it comes out again with him (giantChunks throws the very same pieces). Under them the pool's crust is lifted into a dome and what it lies on shows through it,
-- hotter as the light of the whole lake runs in. A piece's way is known from the start and asked by the scene's own clock, so nothing here is stepped twice.
local Workspace = game:GetService("Workspace")
local coreLava = require(script.Parent.coreLava)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local Piece = require(script.Parent.storyScene.Piece)

local coreGather = {}

local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local Tune = table.freeze({
	-- The turning, all of it as one: radians a second as it begins, and so much more by the time it is under.
	TURNS = 0.5,
	TURNS_MORE = 3.4,
	-- One that is lifted takes this long to be carried along; its own share of the turning.
	CATCHES = 0.35,
	OWN = 0.14,
	-- In toward the middle later rather than sooner; so near before it goes under, and how long it takes to.
	CLOSES = 1.9,
	NEAR = NumberRange.new(5.5, 10),
	DIVES = 0.36,
	-- How high they ride (the near ones higher), and how soon they are there.
	HIGH = NumberRange.new(2.2, 12),
	RISES = 0.6,
	-- The bed under the dome: cells of so many studs, so far under the plates' tops, and the dome's own height and shape (coreGiantPool's).
	CELL = 3,
	UNDER = 1.05,
	DOME = 7,
	BED_LIES = 0.7,
	STEPS = 12,
	FALLS = 15,
	-- The dust and embers dragged in low: hosts round the pool, how far out, how fast in and round.
	WAYS = 9,
	OUT = 27,
	IN_BY = 15,
	DUST = 7,
	EMBERS = 11,
})
-- The bed's heat, from the lava's own to past white.
local HEAT = table.freeze({ rgb(120, 22, 4), rgb(232, 70, 8), rgb(255, 150, 34), rgb(255, 226, 150) })

-- A scene's row for it: from when to when they are lifted, from when to when they are under, how far out they lie.
export type TGather = { From: number, Last: number, Under: number, Shut: number, Out: { number } }
-- One piece's way: lifted at Lift, diving at Dive; where it lay (its turn and how far out, its floor there), and what is its own.
export type TWay = {
	Row: TGather,
	Lift: number,
	Dive: number,
	Turn: number,
	Far: number,
	Near: number,
	High: number,
	Floor: number,
	Own: number,
	Phase: number,
	Size: number,
}

local function eased(u: number): number
	return u * u * (3 - 2 * u)
end

-- How far all of it has turned by `clock`.
local function turned(row: TGather, clock: number): number
	local long = row.Shut - row.From
	local u = math.max(clock - row.From, 0) / long
	return long * (Tune.TURNS * u + Tune.TURNS_MORE * u * u * u / 3)
end

-- A way for a piece of `size`: what lies furthest out is lifted first, and so on in. `frame`: his place. Nil where no lava lies.
function coreGather.Way(row: TGather, size: number, frame: CFrame, random: Random): TWay?
	-- The great ones lie near: one that is big and far out would come by before the lens.
	local out = row.Out
	for _ = 1, 8 do
		local far = out[1] + (out[2] - out[1]) * random:NextNumber() ^ (0.6 + 0.5 * size)
		local turn = random:NextNumber(0, 2 * math.pi)
		local at = frame * Vector3.new(math.cos(turn) * far, 0, math.sin(turn) * far)
		local lava = coreLava.TopAt(at.X, at.Z)
		if not lava or coreLava.PlatformAt(at.X, at.Z) then continue end
		local inward = (out[2] - far) / (out[2] - out[1])
		local lift = row.From + (row.Last - row.From) * inward ^ 0.95 + random:NextNumber(0, 0.22)
		local dive = row.Under + (row.Shut - Tune.DIVES - row.Under) * random:NextNumber() ^ 0.7
		local near = 1 - (far - out[1]) / math.max(out[2] - out[1], 1)
		return {
			Row = row,
			Lift = lift,
			Dive = math.max(dive, lift + 0.45),
			Turn = turn,
			Far = far,
			Near = random:NextNumber(Tune.NEAR.Min, Tune.NEAR.Max),
			High = Tune.HIGH.Min + (Tune.HIGH.Max - Tune.HIGH.Min) * random:NextNumber() * (0.35 + 0.65 * near),
			Floor = lava - frame.Position.Y,
			Own = 1 + random:NextNumber(-Tune.OWN, Tune.OWN),
			Phase = random:NextNumber(0, 2 * math.pi),
			Size = size,
		}
	end
	return nil
end

-- Where it is at `clock`, in his frame; nil while it lies under the lava still, and once it is under for good.
function coreGather.At(way: TWay, clock: number): Vector3?
	local since = clock - way.Lift
	if since <= 0 or clock >= way.Dive + Tune.DIVES then return nil end
	-- Carried along as it comes up, never at once.
	local carried = since - Tune.CATCHES * (1 - math.exp(-since / Tune.CATCHES))
	local u = math.min(since / (way.Dive - way.Lift), 1)
	local far = way.Far + (way.Near - way.Far) * u ^ Tune.CLOSES
	local turn = way.Turn + (turned(way.Row, way.Lift + carried) - turned(way.Row, way.Lift)) * way.Own
	-- What comes nearer goes round quicker.
	turn += 0.3 * (way.Far / far - 1)
	local up = 1 - math.exp(-(since / Tune.RISES) ^ 1.5)
	local high = way.Floor - way.Size + (way.High + way.Size) * up + 0.35 * math.sin(clock * 3.1 + way.Phase) * up
	local diving = math.max(clock - way.Dive, 0) / Tune.DIVES
	if diving > 0 then
		far *= 1 - 0.8 * diving
		turn += 1.5 * diving * diving
		high += (way.Floor - way.Size - 1 - high) * diving * diving
	end
	return Vector3.new(math.cos(turn) * far, high, math.sin(turn) * far)
end

-- ============================== The veins ==============================

-- The lake's light running in to him: streaks of it lying on the lava, along the joints of its crust (the world's own axes), first one way and then the other.
local Vein = table.freeze({
	COUNT = 80,
	-- How far out each is born and how near it ends; from when to when they set off, by the scene's clock from the first of it.
	OUT = NumberRange.new(13, 27),
	IN = 5,
	OVER = 0.95,
	-- Studs a second as it sets off, and so much more a second.
	FAST = 15,
	QUICKENS = 34,
	LONG = NumberRange.new(5, 9),
	WIDE = NumberRange.new(0.5, 1),
	-- So far over the pool's lava they lie: its loose plates reach 0.75, the platforms' tops 1.
	OVER_LAVA = 0.85,
	-- A tail's width, of its head's.
	TAIL = 0.35,
	JOINT = 4,
})
type TVein = {
	Beams: { Beam },
	Ends: { Attachment },
	Points: { Vector3 },
	Lengths: { number },
	All: number,
	At: number,
	Long: number,
}

local function snapped(x: number): number
	return math.round(x / Vein.JOINT) * Vein.JOINT
end

local function newVein(pool: Vector3, from: number, holder: BasePart, random: Random): TVein?
	local turn, far = random:NextNumber(0, 2 * math.pi), random:NextNumber(Vein.OUT.Min, Vein.OUT.Max)
	local a = Vector3.new(snapped(pool.X + math.cos(turn) * far), pool.Y, snapped(pool.Z + math.sin(turn) * far))
	local to = random:NextNumber(0, 2 * math.pi)
	local c = Vector3.new(
		snapped(pool.X + math.cos(turn + (to - math.pi) * 0.25) * Vein.IN),
		pool.Y,
		snapped(pool.Z + math.sin(turn + (to - math.pi) * 0.25) * Vein.IN)
	)
	-- Two bends: half of one way, all of the other, and the rest.
	local isAlong = math.abs(a.X - c.X) > math.abs(a.Z - c.Z)
	local half = random:NextNumber(0.35, 0.65)
	local b1, b2
	if isAlong then
		local x = snapped(a.X + (c.X - a.X) * half)
		b1, b2 = Vector3.new(x, a.Y, a.Z), Vector3.new(x, a.Y, c.Z)
	else
		local z = snapped(a.Z + (c.Z - a.Z) * half)
		b1, b2 = Vector3.new(a.X, a.Y, z), Vector3.new(c.X, a.Y, z)
	end
	local points, lengths, all = { a, b1, b2, c }, { 0 }, 0
	for index = 2, #points do
		all += (points[index] - points[index - 1]).Magnitude
		lengths[index] = all
	end
	if all < Vein.LONG.Max then return nil end
	-- Level, over the loose plates of the crust and under the platforms: a streak runs in beneath them.
	for index, point in points do
		points[index] = Vector3.new(point.X, pool.Y + Vein.OVER_LAVA, point.Z)
	end
	local ends, beams = {}, {}
	for index = 1, 4 do
		local attachment = Instance.new("Attachment")
		attachment.Name = "GatherVein"
		attachment.Parent = holder
		ends[index] = attachment
	end
	local wide = random:NextNumber(Vein.WIDE.Min, Vein.WIDE.Max)
	for index = 1, 2 do
		local beam = Instance.new("Beam")
		beam.Name = "GatherVein"
		beam.Transparency = NumberSequence.new(0)
		beam.FaceCamera, beam.Segments = false, 1
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, 0.6, 2.1
		beam.Width0, beam.Width1 = wide * Vein.TAIL, wide
		beam.Color = ColorSequence.new(rgb(255, 74, 14), rgb(255, 184, 60))
		beam.Attachment0, beam.Attachment1 = ends[index * 2 - 1], ends[index * 2]
		beam.Enabled = false
		beam.Parent = holder
		beams[index] = beam
	end
	return {
		Beams = beams,
		Ends = ends,
		Points = points,
		Lengths = lengths,
		All = all,
		-- What is furthest off sets off first.
		At = from
			+ Vein.OVER * (1 - (far - Vein.OUT.Min) / (Vein.OUT.Max - Vein.OUT.Min)) * 0.4
			+ random:NextNumber(0, Vein.OVER * 0.6),
		Long = random:NextNumber(Vein.LONG.Min, Vein.LONG.Max),
	}
end

-- Where a vein's way is `s` studs on, and on which of its legs.
local function legAt(vein: TVein, s: number): (Vector3, number)
	s = math.clamp(s, 0, vein.All)
	for index = 2, #vein.Points do
		local a, b = vein.Lengths[index - 1], vein.Lengths[index]
		if s <= b or index == #vein.Points then
			return vein.Points[index - 1]:Lerp(vein.Points[index], (s - a) / math.max(b - a, 1e-3)), index
		end
	end
	return vein.Points[1], 2
end

local function layBeam(vein: TVein, index: number, a: Vector3, b: Vector3)
	local beam, way = vein.Beams[index], b - a
	local isSeen = way.Magnitude > 0.2
	if beam.Enabled ~= isSeen then beam.Enabled = isSeen end
	if not isSeen then return end
	-- (A Beam's width runs along its ends' Y: level.)
	local frame = CFrame.fromMatrix(a, way.Unit, way.Unit:Cross(UP).Unit)
	vein.Ends[index * 2 - 1].WorldCFrame = frame
	vein.Ends[index * 2].WorldCFrame = frame + way
end

local function stepVein(vein: TVein, clock: number): boolean
	local since = clock - vein.At
	if since <= 0 then return true end
	local head = Vein.FAST * since + Vein.QUICKENS / 2 * since * since
	local tail = math.max(head - vein.Long * math.min(since / 0.25, 1), 0)
	if tail >= vein.All then
		for _, beam in vein.Beams do
			beam:Destroy()
		end
		return false
	end
	local to, leg = legAt(vein, head)
	local from, last = legAt(vein, tail)
	-- (Never over two corners at once.)
	if leg - last > 1 then from = vein.Points[leg - 2] end
	if leg == last then
		layBeam(vein, 1, from, to)
		layBeam(vein, 2, to, to)
	else
		-- Round the corner: what is past it and what is not.
		local corner = vein.Points[leg - 1]
		layBeam(vein, 1, from, corner)
		layBeam(vein, 2, corner, to)
	end
	return true
end

-- ============================== The dome ==============================

type TCell = { Part: Part, At: Vector3, Share: number, Far: number, Step: number }
export type TMarks = { From: number, Burst: number }
-- The pool he lies in, and how its crust is held up and knocked: told by who draws him (coreGiantPool asks giantLens, which comes here).
export type TPool = { At: Vector3, Radius: number, Lift: number }
export type THold = (held: number, knock: number?) -> ()
type TSwell = {
	Pool: TPool,
	Hold: THold,
	Marks: TMarks,
	Folder: Folder,
	Cells: { TCell },
	Parts: { BasePart },
	Frames: { CFrame },
	Ways: { { Host: Attachment, Dust: ParticleEmitter, Embers: ParticleEmitter, Turn: number } },
	Veins: { TVein },
	Rate: number,
	Knocked: number,
}
local swell: TSwell? = nil

-- How far the crust is held up, by the seconds left till he is out; and what knocks it from under: { seconds before, how hard }.
local HELD = table.freeze({ { 1.75, 0 }, { 1.2, 0.2 }, { 0.75, 0.55 }, { 0.35, 1.05 }, { 0.05, 1.7 } })
local KNOCKS = table.freeze({ { 1.45, 0.16 }, { 0.98, 0.26 }, { 0.62, 0.36 }, { 0.36, 0.46 }, { 0.17, 0.6 } })

local function heatAt(share: number): Color3
	local at = math.clamp(share, 0, 1) * (#HEAT - 1)
	local index = math.min(math.floor(at) + 1, #HEAT - 1)
	return HEAT[index]:Lerp(HEAT[index + 1], at - index + 1)
end

local function buildWays(
	holder: Folder
): { { Host: Attachment, Dust: ParticleEmitter, Embers: ParticleEmitter, Turn: number } }
	local numbers, ramp, SPRITES = creatureFx.Numbers, creatureFx.Ramp, creatureFx.SPRITES
	local ways = {}
	for index = 1, Tune.WAYS do
		local host = burstHost.New("GatherWay")
		local speck = host.Parent :: BasePart
		speck.Parent = holder
		-- Dust off the floor, low, in toward the middle and round it: seen come and seen go.
		local dust = creatureFx.NewEmitter("GatherDust", SPRITES.PUFF, host)
		dust.EmissionDirection = Enum.NormalId.Front
		dust.SpreadAngle = Vector2.new(16, 5)
		dust.Lifetime = NumberRange.new(1, 1.5)
		dust.Speed = NumberRange.new(9, 15)
		dust.Drag = -0.7
		dust.Size = numbers({ 0, 1.2, 0.5, 3.6, 1, 1.6 })
		dust.Transparency = numbers({ 0, 1, 0.35, 0.62, 0.7, 0.68, 1, 1 })
		coreGiantLayers.Dusty(dust)
		local embers = creatureFx.NewEmitter("GatherEmbers", SPRITES.BLOCK, host)
		embers.EmissionDirection = Enum.NormalId.Front
		embers.SpreadAngle = Vector2.new(22, 14)
		embers.Lifetime = NumberRange.new(0.9, 1.5)
		embers.Speed = NumberRange.new(9, 17)
		embers.Drag = -0.8
		embers.Acceleration = Vector3.new(0, 3, 0)
		embers.Size = numbers({ 0, 0, 0.3, 0.55, 0.8, 0.45, 1, 0 })
		embers.Color = ramp(rgb(255, 150, 40), rgb(255, 196, 90), rgb(255, 236, 170))
		embers.LightEmission = 0.8
		embers.Brightness = 1.5
		for _, emitter in { dust, embers } do
			emitter.Rate, emitter.Enabled = 0, false
		end
		ways[index] = { Host = host, Dust = dust, Embers = embers, Turn = (index - 1) / Tune.WAYS * 2 * math.pi }
	end
	return ways
end

-- `pool` is lifted from now on, and he is out of it at `marks.Burst` of the scene's clock.
function coreGather.Swell(pool: TPool, marks: TMarks, hold: THold)
	coreGather.End()
	local folder = Instance.new("Folder")
	folder.Name = "CoreGather"
	local cells: { TCell } = {}
	local half = math.ceil(pool.Radius / Tune.CELL)
	for x = -half, half do
		for z = -half, half do
			local off = Vector3.new(x * Tune.CELL, 0, z * Tune.CELL)
			local far = off.Magnitude / pool.Radius
			if far > 0.9 then continue end
			local part = Piece.New("GatherBed", Vector3.new(Tune.CELL + 0.1, 2, Tune.CELL + 0.1), folder)
			part.Material, part.Color = Enum.Material.Neon, HEAT[1]
			table.insert(
				cells,
				{ Part = part, At = pool.At + off, Share = math.cos(far * math.pi / 2) ^ 1.3, Far = far, Step = 0 }
			)
		end
	end
	folder.Parent = Workspace
	local holder = Piece.Unseen("GatherVeins", Vector3.one, folder)
	holder.CFrame = CFrame.identity
	local veins, own = {}, Random.new(23)
	for _ = 1, math.max(math.round(Vein.COUNT * fxBudget.Share()), 8) do
		local vein = newVein(pool.At, marks.From, holder, own)
		if vein then table.insert(veins, vein) end
	end
	swell = {
		Pool = pool,
		Hold = hold,
		Marks = marks,
		Folder = folder,
		Cells = cells,
		Parts = table.create(#cells),
		Frames = table.create(#cells),
		Ways = buildWays(folder),
		Veins = veins,
		Rate = -1,
		Knocked = 0,
	}
end

local function rowAt(rows: { { number } }, left: number): number
	if left >= rows[1][1] then return rows[1][2] end
	for index = 1, #rows - 1 do
		local a, b = rows[index], rows[index + 1]
		if left >= b[1] then return a[2] + (b[2] - a[2]) * eased((a[1] - left) / (a[1] - b[1])) end
	end
	return rows[#rows][2]
end

local function stepWays(one: TSwell, clock: number)
	local u = math.clamp((clock - one.Marks.From) / (one.Marks.Burst - 0.35 - one.Marks.From), 0, 1)
	-- None that would still be on its way in as he comes out.
	local rate = if clock < one.Marks.Burst - 0.4 then math.round(8 * u ^ 1.5) / 8 else 0
	if rate ~= one.Rate then
		one.Rate = rate
		for _, way in one.Ways do
			way.Dust.Rate, way.Embers.Rate =
				Tune.DUST * rate * fxBudget.Share(), Tune.EMBERS * (0.25 + 0.75 * rate) * rate * fxBudget.Share()
			way.Dust.Enabled, way.Embers.Enabled = rate > 0, rate > 0
		end
	end
	if rate == 0 then return end
	local far = Tune.OUT + (Tune.IN_BY - Tune.OUT) * u
	local turning = clock * (0.5 + 1.1 * u)
	for index, way in one.Ways do
		local turn = way.Turn + turning
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		-- As the stones go round: that way, and in.
		local along = Vector3.new(-out.Z, 0, out.X)
		local at = one.Pool.At + out * far * (0.8 + 0.4 * (index % 3) / 2) + UP * 1.2
		burstHost.Place(way.Host, CFrame.lookAlong(at, along * 0.85 - out * 0.55 + UP * 0.12))
	end
end

-- Once a frame, by the scene's clock.
function coreGather.Step(clock: number)
	local one = swell
	if not one then return end
	local pool, burst = one.Pool, one.Marks.Burst
	local left = burst - clock
	stepWays(one, clock)
	for index = #one.Veins, 1, -1 do
		if not stepVein(one.Veins[index], clock) then table.remove(one.Veins, index) end
	end
	if left > 0 then
		one.Hold(rowAt(HELD :: any, left))
		local knock = KNOCKS[one.Knocked + 1]
		if knock and left <= knock[1] then
			one.Knocked += 1
			one.Hold(rowAt(HELD :: any, left), knock[2])
		end
	end
	local sunk = if left < 0 then -left * Tune.FALLS else 0
	if sunk > Tune.DOME * 2 then
		-- Under the lava, all of it: he stands where it was.
		if left < -3 then coreGather.End() end
		return
	end
	local hot = math.clamp(1 - left / 1.5, 0, 1)
	for index, cell in one.Cells do
		local high = Tune.DOME * pool.Lift * cell.Share
		-- Under the lava's own top while nothing is lifted: it is never seen come.
		local lies = Tune.BED_LIES * (1 - math.min(high / 1.5, 1))
		one.Parts[index] = cell.Part
		one.Frames[index] = CFrame.new(cell.At + UP * (high - Tune.UNDER - 1 - lies - sunk))
		local step = math.round(math.clamp(hot * 1.35 - cell.Far * 0.55, 0, 1) * Tune.STEPS)
		if step ~= cell.Step then
			cell.Step = step
			cell.Part.Color = heatAt(step / Tune.STEPS)
		end
	end
	Workspace:BulkMoveTo(one.Parts, one.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function coreGather.End()
	local one = swell
	if not one then return end
	swell = nil
	one.Folder:Destroy()
end

return coreGather
