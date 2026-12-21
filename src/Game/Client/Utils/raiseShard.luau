-- The shard that wakes one of the dead (PlanTutorial.md, scene 1): the game's own Magic shard (shardPieces: its model,
-- trails, wake and pop; Data/Shards' Magic is what raises the dead) let go out of a crystal, spinning on its long axis
-- as it arcs over and diving tip first into the sand, where it pops; the body climbs out there as it lands. Stepped by
-- whoever flies it (TutorialController/Field), on its own clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ObjectPooler = require(ReplicatedStorage.GlobalShared.Utils.ObjectPooler)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local shardPieces = require(script.Parent.shardPieces)

local raiseShard = {}

local Tune = table.freeze({
	SHARD = EShardsIds.Magic,
	-- At most this many in the air; one past it lands at once.
	MAX = 40,
	-- Its arc: over a point this share of the way to where it lands, this high over the higher end and this much more
	-- a stud it crosses, so it comes down steep; it ends this far under the floor (in, out of sight).
	OVER_AT = 0.68,
	ARC = 2.5,
	ARC_PER_STUD = 0.3,
	DEPTH = 1.6,
	-- How it runs along the arc: its share of the way is EASE * s + (1 - EASE) * s^2 of its time, out of the crystal
	-- at EASE of its middle speed and into the sand at 2 - EASE of it.
	EASE = 0.55,
	-- Its spin on its long axis (radians a second), and the share of its flight its trails stop at, so the ribbon is
	-- gone as it goes in, never left pointing down into the sand (VFX.md 69).
	SPIN = 21,
	TRAIL_OFF = 0.84,
	-- A shard in is hidden and kept this long, so its trail fades where it was.
	RETIRE = 0.3,
	-- Its sounds, each at most this often (a crowd's shards: one voice at a time, never stacked).
	LEAVE_HEARD = 0.1,
	LAND_HEARD = 0.08,
})
local UP = Vector3.yAxis

type TShard = {
	Part: BasePart,
	From: Vector3,
	Over: Vector3,
	To: Vector3,
	Floor: Vector3,
	Seconds: number,
	Age: number,
	Turn: number,
	IsLit: boolean,
	Landed: ((at: Vector3) -> ())?,
}

local shards: { TShard } = table.create(Tune.MAX)
local retired: { { Part: BasePart, ReturnAt: number } } = {}
local moveParts: { BasePart } = table.create(Tune.MAX)
local moveFrames: { CFrame } = table.create(Tune.MAX)
local pool: ObjectPooler.ObjectPoolerAPI<BasePart>? = nil
local clock = 0
local leaveHeardAt = -math.huge
local landHeardAt = -math.huge

local function poolOf(): ObjectPooler.ObjectPoolerAPI<BasePart>
	local made = pool
	if not made then
		local parent = Workspace:FindFirstChild("Temporal") or Workspace
		made = ObjectPooler.new(shardPieces.Template(Tune.SHARD), 4, 4, ObjectPooler.ReturnCF, parent)
		pool = made
	end
	return made :: ObjectPooler.ObjectPoolerAPI<BasePart>
end

-- Where a shard is `s` (0 to 1) of its flight in, and which way it is going.
local function along(shard: TShard, s: number): (Vector3, Vector3)
	local u = Tune.EASE * s + (1 - Tune.EASE) * s * s
	local du = Tune.EASE + 2 * (1 - Tune.EASE) * s
	local a, b = shard.From:Lerp(shard.Over, u), shard.Over:Lerp(shard.To, u)
	local way = (b - a) * 2 * du
	return a:Lerp(b, u), if way.Magnitude > 1e-3 then way.Unit else -UP
end

-- Its long axis (the model stands point up) along `way`, turned `turn` about it.
local function frameOf(at: Vector3, way: Vector3, turn: number): CFrame
	local side = if math.abs(way.Y) < 0.99 then way:Cross(UP).Unit else Vector3.xAxis
	return CFrame.fromMatrix(at, side, way) * CFrame.Angles(0, turn, 0)
end

-- Its part hidden where it went in, kept a trail's lifetime, then back to the pool.
local function retire(index: number)
	local shard = shards[index]
	shardPieces.Light(shard.Part, false)
	shard.Part.Transparency = 1
	table.insert(retired, { Part = shard.Part, ReturnAt = clock + Tune.RETIRE })
	local last = #shards
	shards[index] = shards[last]
	shards[last] = nil
end

-- It goes into the sand at `floor`: the shard's own pop, its sound, then whoever flew it answers (`landed`).
local function land(shard: TShard)
	local floor = shard.Floor
	shardPieces.Pop(Tune.SHARD, floor + UP * 0.3)
	if clock - landHeardAt >= Tune.LAND_HEARD then
		landHeardAt = clock
		SoundsCore.PlayWorldNamed("Events", "MoundHit", floor)
	end
	local landed = shard.Landed
	if landed then landed(floor) end
end

-- A shard out of `from` (inside its crystal), diving into the floor at `floor` over `seconds`; `landed` is called with
-- `floor` as it goes in (the body climbs out there).
function raiseShard.Fly(from: Vector3, floor: Vector3, seconds: number, landed: ((at: Vector3) -> ())?)
	if #shards >= Tune.MAX then
		shardPieces.Pop(Tune.SHARD, floor + UP * 0.3)
		if landed then landed(floor) end
		return
	end
	local apart = Vector3.new(floor.X - from.X, 0, floor.Z - from.Z).Magnitude
	local high = math.max(from.Y, floor.Y) + Tune.ARC + apart * Tune.ARC_PER_STUD
	local over = from:Lerp(floor, Tune.OVER_AT)
	local shard: TShard = {
		Part = poolOf():Get(),
		From = from,
		Over = Vector3.new(over.X, high, over.Z),
		To = floor - UP * Tune.DEPTH,
		Floor = floor,
		Seconds = math.max(seconds, 0.1),
		Age = 0,
		Turn = math.random() * 2 * math.pi,
		IsLit = true,
		Landed = landed,
	}
	local _, way = along(shard, 0)
	shard.Part.CFrame = frameOf(from, way, shard.Turn)
	-- Lit only once placed: lit at the parking spot, its trails would draw a ribbon from there.
	shardPieces.Light(shard.Part, true)
	shardPieces.Twinkle(shard.Part, from)
	table.insert(shards, shard)
	if clock - leaveHeardAt < Tune.LEAVE_HEARD then return end
	leaveHeardAt = clock
	SoundsCore.PlayWorldNamed("Events", "SiegeSoul", from)
end

function raiseShard.Step(dt: number)
	clock += dt
	for i = #retired, 1, -1 do
		local entry = retired[i]
		if clock < entry.ReturnAt then continue end
		entry.Part.Transparency = 0
		poolOf():Return(entry.Part)
		retired[i] = retired[#retired]
		retired[#retired] = nil
	end
	if #shards == 0 then return end

	local moved = 0
	table.clear(moveParts)
	table.clear(moveFrames)
	for index = #shards, 1, -1 do
		local shard = shards[index]
		shard.Age += dt
		local s = shard.Age / shard.Seconds
		if s >= 1 then
			land(shard)
			retire(index)
			continue
		end
		if shard.IsLit and s >= Tune.TRAIL_OFF then
			shard.IsLit = false
			shardPieces.Light(shard.Part, false)
		end
		shard.Turn += Tune.SPIN * dt
		local at, way = along(shard, s)
		moved += 1
		moveParts[moved] = shard.Part
		moveFrames[moved] = frameOf(at, way, shard.Turn)
	end
	if moved > 0 then Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- Every shard in the air gone at once, none landing (the field taken away).
function raiseShard.Clear()
	for index = #shards, 1, -1 do
		retire(index)
	end
end

return raiseShard
