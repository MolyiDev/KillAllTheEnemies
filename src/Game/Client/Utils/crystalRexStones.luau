-- The Crystal T-Rex's loose crystals: thrown off him point first and stuck in the floor, standing there until they
-- crumble, jumping as his heart beats, torn out and dragged home; rows of them breaking out of the floor; the small ones
-- his breath is made of; and the pieces a broken armor comes apart into. The models are TRexStory's, used at their own
-- size (never scaled), pooled, moved together once a frame, on the clock Step is given. What a landing throws is
-- crystalRexFx's: a stone only says when.
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local crystalRexLook = require(script.Parent.crystalRexLook)

local crystalRexStones = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local PARK = CFrame.new(0, -400, 0)
local BIG = table.freeze({ "Spear", "Twins", "Slab", "Clump", "Needle" })
local SMALL = table.freeze({ "Sliver", "Chip", "Dart", "Fork" })
local ROWS = table.freeze({ "Row1", "Row2", "Row3" })

local Tune = table.freeze({
	-- A stone stands with a third of it in the floor: its middle this share of its length out of where it went in.
	OUT = 1 / 2 - 1 / 3,
	-- Landed, it is knocked this much of the way upright over KNOCK, and shivers.
	UPRIGHT = 0.45,
	KNOCK = 0.07,
	SHIVER = 0.12,
	-- Going away: it cracks loose, then drops back into the floor.
	SINK = 0.45,
	CRUMBLE_AFTER = 1.5,
	-- A row's piece is this long and this high, comes up over RISE (a little past, and back), and each goes under
	-- ROW_WAVE after the one before it.
	ROW_LONG = 2.9,
	ROW_HIGH = 3.75,
	RISE = 0.1,
	ROW_WAVE = 0.03,
	ROWS_MOST = 84,
	-- Dragged home: popped out of the floor over POP this high, then slow, and all at once.
	POP = 0.1,
	POP_HIGH = 1.6,
	-- Loose pieces: what they fall at, what a bounce keeps, how long they lie.
	FALL = 100,
	KEPT = 0.32,
	LIE = 0.9,
	LOOSE_MOST = 26,
	-- The breath's: this fast, this many a second, falling a little.
	POUR_SPEED = 82,
	POUR_RATE = 75,
	POUR_FALL = 15,
	POUR_WILD = 0.055,
	POUR_MOST = 24,
	-- How many of each are built ahead.
	WARM_BIG = 4,
	WARM_SMALL = 6,
	WARM_ROW = 9,
})

-- `Offset` takes a frame of its pivot (a row's is on the floor) to its part's own.
type TPart = { Part: MeshPart, Name: string, Long: number, Offset: CFrame, Trail: Trail? }
type TStone = {
	Held: TPart,
	Kind: "Fly" | "Stand" | "Pull" | "Sink",
	-- The clock this kind began.
	At: number,
	-- In the air, where its middle left and where it stops; standing, To is the spot in the floor it went in by.
	From: Vector3,
	To: Vector3,
	Seconds: number,
	Fall: number,
	Spin: number,
	Turn: number,
	-- The way it points as it strikes.
	Way: Vector3,
	-- Nothing of it moves: it is not written.
	IsStill: boolean,
	CrumblesAt: number,
	Landed: ((at: Vector3) -> ())?,
	-- How far the beats have lifted it out of the floor, and the last one: when it gets here, how hard.
	Risen: number,
	RisenFrom: number,
	KnockAt: number,
	Knock: number,
	Target: (() -> Vector3?)?,
	Taken: ((at: Vector3) -> ())?,
}
type TRowPiece = { Held: TPart, Rest: CFrame, UpAt: number, GoesAt: number, IsStill: boolean }
type TLoose = {
	Held: TPart,
	At: Vector3,
	Velocity: Vector3,
	Turned: CFrame,
	Axis: Vector3,
	Rate: number,
	Floor: number,
	Reach: number,
	Bounces: number,
	LiesFrom: number?,
}
type TDrop = { Held: TPart, From: Vector3, Velocity: Vector3, At: number, Lands: number, Spin: number }
type TPour = {
	Mouth: () -> (Vector3?, Vector3?),
	Floor: number,
	EndsAt: number,
	Owed: number,
	Landed: (at: Vector3) -> (),
}

export type TThrow = {
	-- EBossMoves.Shard's number; 0 crumbles where it lands.
	Number: number,
	From: Vector3,
	To: Vector3,
	Seconds: number,
	-- What it falls at (studs a second squared): the height of its arc over that time.
	Fall: number,
	-- Told as it strikes the floor.
	Landed: ((at: Vector3) -> ())?,
}

local free: { [string]: { TPart } } = {}
local built: { [string]: number } = {}
-- The standing ones by number; the ones on their way to being gone have none.
local standing: { [number]: TStone } = {}
local passing: { TStone } = {}
local rows: { TRowPiece } = {}
local loose: { TLoose } = {}
local drops: { TDrop } = {}
local pour: TPour? = nil
local clock = 0
local lastBig = 0
local lastRow = 0
local random = Random.new()
-- This frame's moves, written together.
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}
local movedCount = 0

-- ============================== Parts ==============================

local function templateOf(name: string): MeshPart?
	local models = crystalRexLook.Models()
	if not models then return nil end
	local found = models:FindFirstChild(name)
	if not found then
		local shards = models:FindFirstChild("Shards")
		found = if shards then shards:FindFirstChild(name) else nil
	end
	return if found and found:IsA("MeshPart") then found else nil
end

-- What a thrown one leaves behind it while it flies: a solid ribbon going dark along its life.
local function newTrail(part: MeshPart): Trail
	local wide = math.min(part.Size.X, part.Size.Z) * 0.3
	local left, right = Instance.new("Attachment"), Instance.new("Attachment")
	left.Position = Vector3.new(-wide, 0, 0)
	right.Position = Vector3.new(wide, 0, 0)
	left.Parent = part
	right.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = left
	trail.Attachment1 = right
	trail.Lifetime = 0.2
	trail.MinLength = 0.4
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.LightEmission = 0.45
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 255, 150)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(70, 214, 88)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 66, 58)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new(1, 0.15)
	trail.Enabled = false
	trail.Parent = part
	return trail
end

local function build(name: string): TPart?
	local template = templateOf(name)
	if not template then return nil end
	local part = template:Clone()
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = PARK
	part.Parent = crystalRexLook.Folder()
	built[name] = (built[name] or 0) + 1
	local isThrown = table.find(BIG, name) ~= nil
	return {
		Part = part,
		Name = name,
		Long = template.Size.Y,
		Offset = template.PivotOffset:Inverse(),
		Trail = if isThrown then newTrail(part) else nil,
	}
end

local function take(name: string): TPart?
	local list = free[name]
	local held = if list then table.remove(list) else nil
	return held or build(name)
end

local function move(held: TPart, to: CFrame)
	movedCount += 1
	movedParts[movedCount] = held.Part
	movedTo[movedCount] = to * held.Offset
end

local function setTrail(held: TPart, isOn: boolean)
	local trail = held.Trail
	if trail then trail.Enabled = isOn and fxBudget.Share() > 0.5 end
end

local function give(held: TPart)
	setTrail(held, false)
	move(held, PARK)
	local list = free[held.Name]
	if not list then
		list = {}
		free[held.Name] = list
	end
	list[#list + 1] = held
end

-- `at` with +Y (its point) along `way`, turned `spin` round it.
local function aimed(at: Vector3, way: Vector3, spin: number): CFrame
	local side = way:Cross(if math.abs(way.Y) > 0.95 then Vector3.xAxis else UP).Unit
	return CFrame.fromMatrix(at, side, way) * CFrame.Angles(0, spin, 0)
end

local function smooth(u: number): number
	local x = math.clamp(u, 0, 1)
	return x * x * (3 - 2 * x)
end

-- A beat as a thing in the floor feels it, `seconds` after it got there: thrown up in a few hundredths, let go slower.
local function kick(seconds: number): number
	if seconds <= 0 then return 0 end
	if seconds < 0.04 then return math.sin(math.pi / 2 * seconds / 0.04) end
	return math.exp(-(((seconds - 0.04) / 0.1) ^ 1.3))
end

-- ============================== Thrown, standing, dragged ==============================

-- `stone` in the floor from now, however far it had got.
local function ground(stone: TStone)
	if stone.Kind ~= "Fly" then return end
	stone.Kind = "Stand"
	stone.At = clock
	stone.Spin += stone.Turn * stone.Seconds
	stone.To += stone.Way * (stone.Held.Long * Tune.OUT)
	setTrail(stone.Held, false)
end

local function sink(stone: TStone)
	ground(stone)
	stone.Kind = "Sink"
	stone.At = clock
end

-- One big crystal off him, point first, onto `To`: standing there until it is pulled, or crumbling.
function crystalRexStones.Throw(throw: TThrow)
	-- None beside its like.
	lastBig = (lastBig + random:NextInteger(0, #BIG - 2)) % #BIG + 1
	local held = take(BIG[lastBig])
	if not held then return end
	local number = throw.Number
	local was = if number > 0 then standing[number] else nil
	if was then
		sink(was)
		passing[#passing + 1] = was
	end

	local seconds = math.max(throw.Seconds, 0.05)
	local falling = (throw.To - throw.From) / seconds - UP * (throw.Fall * seconds / 2)
	local way = if falling.Magnitude > 1e-3 then falling.Unit else -UP
	local stone: TStone = {
		Held = held,
		Kind = "Fly",
		At = clock,
		From = throw.From,
		-- Its middle stops short of the spot, its point goes into the floor under it, never past it: the spot is where its
		-- warning ends.
		To = throw.To - way * (held.Long * Tune.OUT) - way * FLAT * (held.Long / 3),
		Seconds = seconds,
		Fall = throw.Fall,
		Spin = random:NextNumber(0, 6.2),
		Turn = random:NextNumber(-5, 5),
		Way = way,
		IsStill = false,
		CrumblesAt = if number > 0 then math.huge else clock + seconds + Tune.CRUMBLE_AFTER + random:NextNumber(0, 0.5),
		Landed = throw.Landed,
		Risen = 0,
		RisenFrom = 0,
		KnockAt = -math.huge,
		Knock = 0,
		Target = nil,
		Taken = nil,
	}
	move(held, aimed(throw.From, way, stone.Spin))
	setTrail(held, true)
	if number > 0 then
		standing[number] = stone
	else
		passing[#passing + 1] = stone
	end
end

-- Standing crystal `number` torn out and dragged to `target` over `seconds`; `taken` as it gets there. One this client
-- never saw land is stood where it `stood` first.
function crystalRexStones.Pull(
	number: number,
	stood: Vector3,
	target: () -> Vector3?,
	seconds: number,
	taken: (at: Vector3) -> ()
)
	if not standing[number] then
		crystalRexStones.Throw({ Number = number, From = stood + UP * 2, To = stood, Seconds = 0.05, Fall = 60 })
	end
	local stone = standing[number]
	if not stone then return end
	standing[number] = nil
	passing[#passing + 1] = stone
	ground(stone)
	stone.Kind = "Pull"
	stone.At = clock
	stone.Seconds = math.max(seconds, 0.05)
	stone.Target = target
	stone.Taken = taken
	setTrail(stone.Held, true)
end

-- A beat of his going out from `center` at `speed`: every standing crystal jumps as it gets there, `knock` hard, and
-- stays `risen` studs further out of the floor. Answers the nearest one's spot and how long until it gets there.
function crystalRexStones.Loosen(center: Vector3, speed: number, knock: number, risen: number): (Vector3?, number)
	local nearest, soonest = nil, math.huge
	for _, stone in standing do
		if stone.Kind ~= "Stand" then continue end
		local wait = ((stone.To - center) * FLAT).Magnitude / speed
		stone.RisenFrom = stone.Risen
		stone.Risen += risen
		stone.KnockAt = clock + wait
		stone.Knock = knock
		stone.IsStill = false
		if wait < soonest then
			nearest, soonest = stone.To, wait
		end
	end

	return nearest, if nearest then soonest else 0
end

local function stepFlight(stone: TStone, age: number)
	local seconds, fall = stone.Seconds, stone.Fall
	local u = age / seconds
	local flat = stone.To - stone.From
	local at = stone.From + flat * u + UP * (fall * seconds * seconds / 2 * u * (1 - u))
	local velocity = flat / seconds + UP * (fall * seconds * (0.5 - u))
	local way = if velocity.Magnitude > 1e-3 then velocity.Unit else stone.Way
	move(stone.Held, aimed(at, way, stone.Spin + stone.Turn * age))
end

local function stepStanding(stone: TStone, age: number)
	if stone.IsStill then return end
	-- Knocked toward upright by its own blow, about the point it went in by.
	local way = stone.Way:Lerp(-UP, Tune.UPRIGHT * math.min(age / Tune.KNOCK, 1)).Unit
	local shiver = Tune.SHIVER * math.exp(-age / 0.07) * math.sin(age * 90)
	local since = clock - stone.KnockAt
	local jump = kick(since) * stone.Knock
	local risen = stone.RisenFrom + (stone.Risen - stone.RisenFrom) * smooth(since / 0.12)
	local tilt = 0.1 * jump * math.sin(since * 70 + stone.Spin)
	local out = stone.Held.Long * Tune.OUT + risen + 0.4 * jump
	move(stone.Held, aimed(stone.To - way * out, way, stone.Spin) * CFrame.Angles(shiver + tilt, 0, shiver))
	if age > 0.6 and since > 0.8 then stone.IsStill = true end
end

-- One stone's frame; true once it is done with.
local function stepStone(stone: TStone): boolean
	local held = stone.Held
	local age = clock - stone.At
	if stone.Kind == "Fly" then
		if age < stone.Seconds then
			stepFlight(stone, age)
			return false
		end
		ground(stone)
		age = 0
		if stone.Landed then stone.Landed(stone.To) end
	end
	if stone.Kind == "Stand" then
		if clock < stone.CrumblesAt then
			stepStanding(stone, age)
			return false
		end
		sink(stone)
		age = 0
	end

	local way = stone.Way:Lerp(-UP, Tune.UPRIGHT).Unit
	local out = held.Long * Tune.OUT + stone.Risen
	if stone.Kind == "Sink" then
		local u = age / Tune.SINK
		if u >= 1 then return true end
		local sunk = out - held.Long * (u * u) + 0.25 * math.sin(math.min(u * 4, 1) * math.pi)
		local shiver = 0.05 * math.sin(age * 80) * (1 - u)
		move(held, aimed(stone.To - way * sunk, way, stone.Spin) * CFrame.Angles(shiver, 0, shiver))
		return false
	end

	-- Dragged: out of the floor with a pop, its point left behind it, then faster and faster into him.
	local target = if stone.Target then stone.Target() else nil
	if not target then return true end
	local u = age / stone.Seconds
	if u >= 1 then
		if stone.Taken then stone.Taken(target) end
		return true
	end
	local popped = stone.To - way * out + UP * (Tune.POP_HIGH * smooth(age / Tune.POP) * (1 - u))
	local at = popped:Lerp(target, 0.15 * u + 0.85 * u ^ 2)
	local back = at - target
	local trailing = if back.Magnitude > 1e-3 then back.Unit else way
	local turned = way:Lerp(trailing, smooth(age / 0.16))
	move(held, aimed(at, if turned.Magnitude > 1e-3 then turned.Unit else trailing, stone.Spin))
	return false
end

-- ============================== Rows ==============================

-- Crystals out of the floor from `from` to `to`, unbroken on any device (they hurt whoever walks into them), one piece after another over `seconds`, standing `stay` more, their far
-- side turned away from `away`. `floorAt` puts a point on the floor (nil over none); `came` hears of each piece as the
-- row is laid: where, its place in the row, and how long until it comes up. Answers how many.
function crystalRexStones.Row(
	from: Vector3,
	to: Vector3,
	seconds: number,
	stay: number,
	away: Vector3,
	floorAt: (at: Vector3) -> Vector3?,
	came: ((at: Vector3, index: number, delay: number) -> ())?
): number
	local flat = (to - from) * FLAT
	local length = flat.Magnitude
	if length < 0.1 then return 0 end
	local side = (flat / length):Cross(UP)
	local out = if side:Dot(away - from) < 0 then side else -side
	local count = math.max(math.round(length / Tune.ROW_LONG), 1)
	local stood = 0
	for i = 1, count do
		if #rows >= Tune.ROWS_MOST then break end
		local share = (i - 0.5) / count
		local spot = floorAt(from + (to - from) * share)
		if not spot then continue end
		lastRow = (lastRow + random:NextInteger(0, 1)) % #ROWS + 1
		local held = take(ROWS[lastRow])
		if not held then break end
		rows[#rows + 1] = {
			Held = held,
			Rest = CFrame.fromMatrix(spot, out:Cross(UP), UP) * CFrame.Angles(0, random:NextNumber(-0.12, 0.12), 0),
			UpAt = clock + seconds * share,
			GoesAt = clock + seconds + stay + i * Tune.ROW_WAVE,
			IsStill = false,
		}
		stood += 1
		if came then came(spot, i, seconds * share) end
	end

	return stood
end

-- Every row standing goes now (his armor broke: they hurt nobody any more).
function crystalRexStones.SinkRows()
	for _, piece in rows do
		piece.GoesAt = math.min(piece.GoesAt, clock + random:NextNumber(0, 0.12))
		-- One still to come up never does.
		if clock < piece.UpAt then piece.UpAt = math.huge end
	end
end

local function stepRow(piece: TRowPiece): boolean
	local age = clock - piece.UpAt
	if age < 0 then return piece.UpAt == math.huge end
	local going = clock - piece.GoesAt
	if going >= 0 then
		local u = going / Tune.SINK
		if u >= 1 then return true end
		move(piece.Held, piece.Rest * CFrame.new(0.06 * math.sin(going * 80) * (1 - u), -Tune.ROW_HIGH * u * u, 0))
		return false
	end

	if piece.IsStill then return false end
	local u = math.min(age / Tune.RISE, 1)
	local rise = (1 - (1 - u) ^ 3) + 0.1 * math.exp(-age / 0.08) * math.sin(math.min(age, 0.4) * 30)
	move(piece.Held, piece.Rest * CFrame.new(0, (rise - 1) * Tune.ROW_HIGH, 0))
	if age > 0.5 then piece.IsStill = true end
	return false
end

-- ============================== Loose pieces ==============================

local function throwLoose(name: string, at: Vector3, velocity: Vector3, floor: number)
	if #loose >= Tune.LOOSE_MOST then return end
	local held = take(name)
	if not held then return end
	local size = held.Part.Size
	loose[#loose + 1] = {
		Held = held,
		At = at,
		Velocity = velocity,
		Turned = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
		Axis = random:NextUnitVector(),
		Rate = random:NextNumber(4, 11),
		Floor = floor,
		Reach = math.min(size.X, size.Y, size.Z) * 0.5,
		Bounces = 0,
		LiesFrom = nil,
	}
end

local function thrownOut(out: Vector3, pace: number, lift: number): Vector3
	local angle = random:NextNumber(0, 2 * math.pi)
	return Vector3.new(math.cos(angle), 0, math.sin(angle)) * pace + out * (pace * 0.6) + UP * lift
end

-- A piece of his armor comes apart at `spots`: its own big pieces (TRexStory.Shards, `<name>1` on) and `small` crystals
-- thrown all ways and mostly `out`, bouncing over a floor at `floor` and sinking.
function crystalRexStones.BreakOff(name: string, spots: { Vector3 }, out: Vector3, floor: number, small: number)
	if #spots == 0 then return end
	local models = crystalRexLook.Models()
	local shards = if models then models:FindFirstChild("Shards") else nil
	if shards then
		local thrown = 0
		for _, piece in shards:GetChildren() do
			if string.sub(piece.Name, 1, #name) ~= name then continue end
			thrown += 1
			local velocity = thrownOut(out, random:NextNumber(12, 24), random:NextNumber(22, 40))
			throwLoose(piece.Name, spots[(thrown - 1) % #spots + 1], velocity, floor)
		end
	end
	for i = 1, math.round(small * math.max(fxBudget.Share(), 0.5)) do
		local at = spots[i % #spots + 1] + random:NextUnitVector() * 1.5
		local velocity = thrownOut(out, random:NextNumber(14, 38), random:NextNumber(18, 48))
		throwLoose(SMALL[i % #SMALL + 1], at, velocity, floor)
	end
end

local function stepLoose(piece: TLoose, dt: number): boolean
	local lies = piece.LiesFrom
	if lies then
		local u = (clock - lies - Tune.LIE) / Tune.SINK
		if u < 0 then return false end
		if u >= 1 then return true end
		move(piece.Held, piece.Turned + (piece.At - UP * (piece.Held.Long * u * u)))
		return false
	end

	piece.Velocity -= UP * (Tune.FALL * dt)
	piece.At += piece.Velocity * dt
	piece.Turned = CFrame.fromAxisAngle(piece.Axis, piece.Rate * dt) * piece.Turned
	local low = piece.Floor + piece.Reach
	if piece.At.Y < low and piece.Velocity.Y < 0 then
		local velocity = piece.Velocity
		piece.At = Vector3.new(piece.At.X, low, piece.At.Z)
		piece.Velocity = Vector3.new(velocity.X * 0.5, -velocity.Y * Tune.KEPT, velocity.Z * 0.5)
		piece.Rate *= 0.55
		piece.Bounces += 1
		if piece.Bounces >= 3 then piece.LiesFrom = clock + random:NextNumber(0, 0.4) end
	end
	move(piece.Held, piece.Turned + piece.At)
	return false
end

-- ============================== The breath ==============================

-- Small crystals poured out of `mouth` (where, and which way; nil ends it) for `seconds` onto a floor at `floor`;
-- `landed` hears of each strike.
function crystalRexStones.Pour(
	mouth: () -> (Vector3?, Vector3?),
	seconds: number,
	floor: number,
	landed: (at: Vector3) -> ()
)
	pour = { Mouth = mouth, Floor = floor, EndsAt = clock + seconds, Owed = 0, Landed = landed }
end

-- The breath stops (his move was broken); what is in the air still lands.
function crystalRexStones.StopPour()
	pour = nil
end

local function pourDrop(running: TPour, at: Vector3, way: Vector3, late: number)
	if #drops >= Tune.POUR_MOST then return end
	local held = take(SMALL[random:NextInteger(1, #SMALL)])
	if not held then return end
	local wild = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	local velocity = (way + wild * Tune.POUR_WILD).Unit * Tune.POUR_SPEED
	-- Born along this frame's way, not all on the lip of it.
	local from = at + velocity * late
	local down = velocity.Y
	local fall = Tune.POUR_FALL
	local lands = (down + math.sqrt(math.max(down * down + 2 * fall * (from.Y - running.Floor), 0))) / fall
	drops[#drops + 1] = {
		Held = held,
		From = from,
		Velocity = velocity,
		At = clock,
		Lands = clock + math.min(lands, 0.8),
		Spin = random:NextNumber(0, 6.2),
	}
end

local function stepPour(dt: number)
	local running = pour
	if running then
		local at, way = running.Mouth()
		if at and way and clock < running.EndsAt then
			local rate = Tune.POUR_RATE * math.max(fxBudget.Share(), 0.5)
			local owed = running.Owed + rate * dt
			while owed >= 1 do
				owed -= 1
				pourDrop(running, at, way, owed / rate)
			end
			running.Owed = owed
		else
			pour = nil
		end
	end

	for i = #drops, 1, -1 do
		local drop = drops[i]
		local age = clock - drop.At
		local at = drop.From + drop.Velocity * age - UP * (Tune.POUR_FALL * age * age / 2)
		if clock < drop.Lands then
			move(drop.Held, aimed(at, (drop.Velocity - UP * (Tune.POUR_FALL * age)).Unit, drop.Spin + age * 9))
			continue
		end
		give(drop.Held)
		if running then running.Landed(at) end
		drops[i] = drops[#drops]
		drops[#drops] = nil
	end
end

-- ============================== All of them ==============================

-- Everything of his in the floor and the air goes: at once (a scene has cut away), or crumbling where it is.
function crystalRexStones.Clear(isAtOnce: boolean)
	pour = nil
	if not isAtOnce then
		for number, stone in standing do
			stone.CrumblesAt = clock + random:NextNumber(0, 0.6)
			passing[#passing + 1] = stone
			standing[number] = nil
		end
		crystalRexStones.SinkRows()
		return
	end

	for _, stone in standing do
		give(stone.Held)
	end
	table.clear(standing)
	for _, list in { passing, rows, loose, drops } :: { { any } } do
		for _, entry in list do
			give(entry.Held)
		end
		table.clear(list)
	end
end

-- How many are out now, for the debug readout.
function crystalRexStones.Count(): number
	local count = #passing + #rows + #loose + #drops
	for _ in standing do
		count += 1
	end
	return count
end

local function wanted(names: { string }, most: number): string?
	for _, name in names do
		if (built[name] or 0) < most and templateOf(name) then return name end
	end
	return nil
end

-- Built a few ahead of the fight, one a call: a move that throws a dozen at once then clones none. True once all are.
function crystalRexStones.Warm(): boolean
	local name = wanted(ROWS, Tune.WARM_ROW) or wanted(BIG, Tune.WARM_BIG) or wanted(SMALL, Tune.WARM_SMALL)
	if not name then return true end
	local held = build(name)
	if held then give(held) end
	return false
end

local function sweep(list: { any }, step: (entry: any, dt: number) -> boolean, dt: number)
	for i = #list, 1, -1 do
		local entry = list[i]
		if not step(entry, dt) then continue end
		give(entry.Held)
		list[i] = list[#list]
		list[#list] = nil
	end
end

-- Once a frame: `now` the clock they run on, `dt` what of it has passed (0 holds them).
function crystalRexStones.Step(now: number, dt: number)
	clock = now
	if dt > 0 then
		for _, stone in standing do
			stepStone(stone)
		end
		sweep(passing, stepStone, dt)
		sweep(rows, stepRow, dt)
		sweep(loose, stepLoose, dt)
		stepPour(dt)
	end
	if movedCount == 0 then return end

	-- Cut to this frame's count: a longer frame's would be moved again.
	for i = #movedParts, movedCount + 1, -1 do
		movedParts[i] = nil
		movedTo[i] = nil
	end
	Workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	movedCount = 0
end

return crystalRexStones
