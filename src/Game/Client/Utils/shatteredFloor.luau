-- What the shattered giant's hands do to the floor they go through, over and along: the map's own blocks (coreBlocks) stood out round a hole like a
-- crown, rolled outward as a ripple from a blow, and pushed along in front of a palm like snow before a plough. A block here has one life: up at once,
-- held, let go, one hop, and flat in the floor again. A cell is up once at a time, whoever asks. The cells are looked at a few a frame.
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local shatteredBurst = require(script.Parent.shatteredBurst)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local shatteredFloor = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	CELL = 2,
	DEEP = 5.8,
	-- Up in RISES, down at FALL, one hop of HOP of its height; lying crooked never: the floor is walked on.
	RISES = 0.06,
	FALL = 62,
	HOP = 0.2,
	SINKS = 0.4,
	TONE = 0.24,
	-- Of cells looked at a frame, all told.
	READS = 8,
	-- A plough's front: this far before the palm, in this many rows; and how high its heap grows with what it has pushed.
	PLOUGH_ROWS = 3,
	PLOUGH_HIGH = 1.6,
	PLOUGH_GROWS = 0.16,
	PLOUGH_MOST = 4.6,
	SEEN = 200,
})

type TLift = {
	At: Vector3,
	Key: number,
	From: number,
	-- How high, how it leans (over which way, how far), and how far it is pushed that way.
	High: number,
	Way: Vector3,
	Lean: number,
	Push: number,
	Hold: number,
	Yaw: number,
	-- It goes back down slowly instead of being let go.
	IsSoft: boolean,
	Block: coreBlocks.TBlock?,
}
type TPlough = { At: Vector3, Way: Vector3, Half: number, Pushed: number, Side: number }

local lifts: { TLift } = {}
local taken: { [number]: boolean } = {}
local ploughs: { [any]: TPlough } = {}
local clock = 0
local reads = 0
local random = Random.new()

local function keyOf(at: Vector3): number
	return math.floor(at.X / Tune.CELL) * 4096 + math.floor(at.Z / Tune.CELL)
end

-- The cell `at` is in goes up in `wait` seconds. False when it is up already.
local function lift(
	at: Vector3,
	wait: number,
	high: number,
	way: Vector3,
	lean: number,
	push: number,
	hold: number,
	isSoft: boolean
): boolean
	local spot = coreBlocks.Snap(at, Tune.CELL)
	local key = keyOf(spot)
	if taken[key] then return false end
	taken[key] = true
	table.insert(lifts, {
		At = spot,
		Key = key,
		From = clock + wait,
		High = high,
		Way = way,
		Lean = lean,
		Push = push,
		Hold = hold,
		Yaw = random:NextNumber(-0.25, 0.25),
		IsSoft = isSoft,
		Block = nil,
	})
	return true
end

local function shareNow(): number
	return math.clamp(fxBudget.Share(), 0.35, 1)
end

-- Something came up through the floor at `at`: the blocks from `inner` to `outer` studs round it stand out of it, `high` at most, leaning away, for
-- `hold` seconds, and go back down. `skip`: a way (level) none of it stands on, a third of the round.
function shatteredFloor.Crown(at: Vector3, inner: number, outer: number, high: number, hold: number, skip: Vector3?)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local reach = math.ceil(outer / Tune.CELL)
	for ix = -reach, reach do
		for iz = -reach, reach do
			local spot = coreBlocks.Snap(at + Vector3.new(ix * Tune.CELL, 0, iz * Tune.CELL), Tune.CELL)
			local off = (spot - at) * Vector3.new(1, 0, 1)
			local far = off.Magnitude
			if far < inner - 0.6 or far > outer or far < 0.1 then continue end
			local way = off / far
			if skip and way:Dot(skip) > 0.5 then continue end
			local near = 1 - math.clamp((far - inner) / math.max(outer - inner, 1), 0, 1)
			lift(
				spot,
				(1 - near) * 0.06,
				high * (0.35 + 0.65 * near) * random:NextNumber(0.7, 1.1),
				way,
				0.3 + 0.55 * random:NextNumber(),
				0.4 + 0.7 * near,
				hold * random:NextNumber(0.75, 1.25),
				true
			)
		end
	end
end

-- A blow at `at`: the floor runs out from it as one ring of blocks, from `inner` to `outer` studs at `speed`, lower the further it gets.
function shatteredFloor.Ripple(at: Vector3, inner: number, outer: number, speed: number, high: number)
	if not creatureFx.IsNear(at, Tune.SEEN) then return end
	local share = shareNow()
	local reach = math.ceil(outer / Tune.CELL)
	for ix = -reach, reach do
		for iz = -reach, reach do
			local spot = coreBlocks.Snap(at + Vector3.new(ix * Tune.CELL, 0, iz * Tune.CELL), Tune.CELL)
			local off = (spot - at) * Vector3.new(1, 0, 1)
			local far = off.Magnitude
			if far < inner or far > outer or random:NextNumber() > share then continue end
			local left = 1 - 0.65 * (far - inner) / math.max(outer - inner, 1)
			lift(
				spot,
				(far - inner) / speed,
				high * left * random:NextNumber(0.8, 1.15),
				off / far,
				0.35 * left,
				0,
				0,
				false
			)
		end
	end
end

-- `id`'s palm is at `at` (the floor's height), pushing `way` (level), `half` studs to each side of it: call it each frame while it does.
function shatteredFloor.Plough(id: any, at: Vector3, way: Vector3, half: number)
	local plough = ploughs[id]
	if not plough then
		ploughs[id] = { At = at, Way = way, Half = half, Pushed = 0, Side = 0 }
		return
	end
	local step = (at - plough.At):Dot(way)
	plough.At = at
	if step <= 0 then return end
	plough.Pushed += step
	local across = Vector3.new(-way.Z, 0, way.X)
	local high = math.min(Tune.PLOUGH_HIGH + plough.Pushed * Tune.PLOUGH_GROWS, Tune.PLOUGH_MOST)
	-- Every row the palm has come to in this step, and the heap before it.
	local rows = math.ceil(step / Tune.CELL) + Tune.PLOUGH_ROWS - 1
	local columns = math.floor(half * 2 / Tune.CELL)
	for row = 0, rows do
		local ahead = 1 + row * Tune.CELL
		local tall = high * (1 - 0.25 * math.max(row - (rows - Tune.PLOUGH_ROWS + 1), 0))
		for column = 0, columns - 1 do
			local aside = -half + (column + 0.5) * Tune.CELL
			local bow = 1 - 0.35 * math.abs(aside) / half
			lift(
				at + way * ahead + across * aside,
				0,
				tall * bow * random:NextNumber(0.75, 1.15),
				way,
				0.5 * random:NextNumber(0.6, 1.3),
				0.8,
				0.06,
				false
			)
		end
	end
	plough.Side += step
	if plough.Side > 3 then
		plough.Side = 0
		local spot = at + way * 2.5 + across * random:NextNumber(-half, half) + UP * 1.4
		shatteredBurst.Throw(spot, (way + UP * 1.2).Unit, { { "Grit", 5 }, { "Dust", 2 }, { "Violet", 2 } })
	end
end

function shatteredFloor.StopPlough(id: any)
	ploughs[id] = nil
end

-- A hand through the floor at `at`, `size` 1 a whole hand's (a finger's 0.3): up out of it, or down into it.
function shatteredFloor.Through(at: Vector3, size: number, isUp: boolean)
	-- Lava answers by itself (lavaTouch).
	local _, isLava = coreLava.Under(at.X, at.Z)
	if isLava then return end
	local _, floor = coreGiantGround.At(at + UP * 4)
	local spot = floor or at
	shatteredFloor.Crown(spot, 3.2 * size, 3.2 * size + 1.2 + 3.4 * size, 1.4 + 2.8 * size, 0.5 + 0.5 * size)
	local throw = shatteredBurst.Throw
	local count = math.max(size, 0.25)
	throw(spot + UP * 0.8, UP, {
		{ "Grit", math.round(16 * count) },
		{ "Dust", math.round(6 * count) },
		{ "Violet", math.round(9 * count) },
		{ "VioletShade", math.round(6 * count) },
		{ "Chunks", if isUp then math.round(6 * count) else math.round(2 * count) },
	})
	if isUp then
		creatureFx.Later(0.04, function()
			throw(
				spot + UP * 2,
				UP,
				{ { "Splinters", math.round(9 * count) }, { "VioletStreaks", math.round(7 * count) } }
			)
		end)
	end
	creatureFx.Shake(spot, if isUp then 1.9 * size else 1.2 * size, 80)
end

function shatteredFloor.Clear()
	for _, row in lifts do
		if row.Block then coreBlocks.Free(row.Block) end
	end
	table.clear(lifts)
	table.clear(taken)
	table.clear(ploughs)
end

-- True once it is down again.
local function stepLift(row: TLift): boolean
	local age = clock - row.From
	if age < 0 then return false end
	local block = row.Block
	if not block then
		if reads <= 0 then
			-- Not this frame: all of its life waits with it.
			row.From = clock
			return false
		end
		reads -= 1
		-- Lava has no blocks to stand up: it answers by itself (lavaTouch).
		local _, isLava = coreLava.Under(row.At.X, row.At.Z)
		if isLava then return true end
		local cell = coreBlocks.Read(row.At)
		if not cell or math.abs(cell.At.Y - row.At.Y) > 5 then return true end
		cell.Color = coreBlocks.Toned(cell.Color, Tune.TONE)
		block = coreBlocks.Take(cell, Vector3.new(Tune.CELL, Tune.DEEP, Tune.CELL))
		if not block then return true end
		row.Block = block
	end
	local up
	if age < Tune.RISES then
		up = 1 - (1 - age / Tune.RISES) ^ 2
	elseif age < Tune.RISES + row.Hold then
		up = 1
	elseif row.IsSoft then
		local u = (age - Tune.RISES - row.Hold) / Tune.SINKS
		if u >= 1 then return true end
		up = 1 - u * u
	else
		local fallen = age - Tune.RISES - row.Hold
		local air = math.sqrt(2 * row.High / Tune.FALL)
		if fallen < air then
			up = 1 - (fallen / air) ^ 2
		else
			local hop = (fallen - air) / (air * 0.7)
			if hop >= 1 then return true end
			up = Tune.HOP * 4 * hop * (1 - hop)
		end
	end
	coreBlocks.Place(
		block,
		CFrame.new(block.Rest.Position + UP * (row.High * up) + row.Way * (row.Push * up))
			* CFrame.fromAxisAngle(UP:Cross(row.Way), row.Lean * up)
			* CFrame.Angles(0, row.Yaw * up, 0)
	)
	return false
end

-- Once a frame, `dt` of the enemies' time; coreBlocks.Step after it.
function shatteredFloor.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	reads = Tune.READS
	for index = #lifts, 1, -1 do
		local row = lifts[index]
		if not stepLift(row) then continue end
		if row.Block then coreBlocks.Free(row.Block) end
		taken[row.Key] = nil
		lifts[index] = lifts[#lifts]
		lifts[#lifts] = nil
	end
end

return shatteredFloor
