-- The floor heaved up round a hole something burst through (VFX.md 122): the drills' (boreHoles) and the Mythic Chest's
-- (StallController's Pieces), one behaviour for both. Its pieces are parts of the hole's own model
-- (Assets/models/Events/BrokenRim/broken_rim.py), each with an Attachment `Joint`, its frame as it stands burst:
--   plates (`SlabNN`, its skin, and `TornNN`, the rock under it): the floor itself, which unturned lies level with it. One
--     heaves up about its far foot, goes over, hangs a moment and slumps back onto its rubble with a knock;
--   loose bricks and stones, hot chunks among them (`BrickNN`, `StoneNN`): thrown out of the mouth, bouncing twice to where they lie;
--   crystals (`ShardNN`): shot up out of the floor, the nearest first;
--   `Crumbs`, grit pushed up out of the floor. No lines drawn out along the floor: the user did not want them.
-- Under a roof (a frame turned over) the plates swing down and hang, and nothing loose is shown: it fell. What is at rest is
-- never written again. It draws nothing of its own: whoever has the hole throws the dust and gives the parts their look.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local brokenRim = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

-- Its parts' names, but their numbers.
local PIECES: { [string]: boolean } =
	table.freeze({ Slab = true, Torn = true, Brick = true, Stone = true, Shard = true, Crumbs = true })

local Tune = table.freeze({
	-- A plate not yet up lies this far under the floor it is cut from, so the two never share a plane.
	UNDER = 0.04,
	-- A plate's heave: up over RISE seconds (the bigger the slower) to PEAK of its throw, back onto its rubble over FALL,
	-- then two knocks, KNOCK of what it fell and a quarter of that. All up within STAGGER, round from the front.
	RISE = NumberRange.new(0.15, 0.24),
	PEAK = NumberRange.new(1.2, 1.36),
	FALL = 0.2,
	KNOCK = 0.3,
	KNOCK_SECONDS = 0.15,
	STAGGER = 0.1,
	STAGGER_EACH = 0.06,
	-- A roof's swings down past its throw and back, slower each time, still after HANG seconds.
	HANG = 1.25,
	HANG_PULL = 4.2,
	HANG_TURN = 10,
	-- A loose piece's throw: how high over the floor it goes, how fast it falls (thrownPieces' toy fall), the share of the way
	-- each of its three hops takes it, and of the height; how far it tumbles (radians).
	HIGH = NumberRange.new(3, 6.5),
	GRAVITY = 85,
	HOPS = table.freeze({ 0.7, 0.22, 0.08 }),
	HOP_HIGH = table.freeze({ 1, 0.15, 0.025 }),
	HOP_TURN = table.freeze({ 1, 0.26, 0.05 }),
	TUMBLE = NumberRange.new(5, 10),
	LOOSE_AFTER = 0.07,
	-- A crystal shoots up over GROW seconds, GROW_POP of its height too far, GROW_EACH later for every stud it is out.
	GROW = 0.26,
	GROW_POP = 0.1,
	GROW_EACH = 0.03,
	-- The crumbs come up from CRUMB_UNDER over CRUMB seconds.
	CRUMB = 0.16,
	CRUMB_UNDER = 0.7,
	-- The hole filled, a fight goes over it: a plate falls until it stands LOW studs at its highest, a loose piece hops as the
	-- floor lands and comes down sunk until LOOSE_LOW of it shows.
	LOW = 0.42,
	LOOSE_LOW = 0.32,
	SETTLE_AFTER = NumberRange.new(0.05, 0.3),
	SETTLE_FALL = 0.24,
	HOP_AFTER = NumberRange.new(0.22, 0.34),
	HOP = 0.8,
	-- Or it closes whole over it: the plates fall back level and the rest sinks through the floor.
	SHUT_FALL = 0.26,
	SHUT_STAGGER = 0.08,
	SHUT_SINK = 0.4,
	-- However it was last set off, all of it is at rest this much later.
	REST = 3,
	-- Written in steps this fine.
	STEPS = 250,
	-- A loose piece lies on the floor under it, looked for this far over and under the hole's; past STEP off it, it is not
	-- thrown there.
	FLOOR_LOOK = 3,
	STEP = 1.2,
	-- A piece's ground is this much of its box: their corners are broken off.
	GROUND = 0.8,
	-- A machine this much off the floor's studs (radians) is askew.
	ASKEW = 0.17,
})
-- How long a hole takes to close whole.
brokenRim.SHUT_SECONDS = 0.45

-- Ground a machine or a player stands on, which no piece comes up through: all within Reach of the line From to To, in the
-- machine's own frame (X its right, Y out of its front).
export type TClear = { From: Vector2, To: Vector2, Reach: number }
-- A machine's: where it stands (looking out of its front) and the ground it keeps.
export type TGround = { Frame: CFrame, Clear: { TClear } }

type TPart = { Part: BasePart, Offset: CFrame }

type TPlate = {
	Parts: { TPart },
	-- In the hole's frame: its foot on the floor, and from there how it stands burst.
	Foot: Vector3,
	Lift: Vector3,
	Axis: Vector3,
	Throw: number,
	Rise: number,
	Peak: number,
	-- Its share of its throw once the hole is filled.
	Low: number,
	-- Its middle, and its corners round it, over the floor as it stands burst (what a machine's ground is asked of).
	Middle: Vector3,
	Spots: { Vector3 },
	BurstAt: number,
	SettleAt: number,
	ShutAt: number,
	Share: number,
	HasLanded: boolean,
	IsShown: boolean,
}

type TLoose = {
	Part: BasePart,
	-- A crystal: it comes up out of the floor where it stands.
	IsGrown: boolean,
	-- Where it lies: as the file has it, and on the floor that is there.
	Own: CFrame,
	Rest: CFrame,
	Spots: { Vector3 },
	From: Vector3,
	High: number,
	Axis: Vector3,
	Tumble: number,
	Sunk: number,
	Tall: number,
	BurstAt: number,
	SettleAt: number,
	ShutAt: number,
	IsStill: boolean,
	IsShown: boolean,
}

export type TRim = {
	Model: Model,
	-- The hole's frame, turned so the debris's front is its machine's; and as it was given.
	Frame: CFrame,
	Given: CFrame,
	IsRoof: boolean,
	Plates: { TPlate },
	Loose: { TLoose },
	Crumbs: BasePart?,
	CrumbsRest: CFrame,
	BurstAt: number,
	ShutAt: number,
	-- When it was last set off, and whether it has come to rest since: nothing of it is worked out then.
	MovedAt: number,
	IsStill: boolean,
	-- The step last written of the crumbs.
	Crumb: number,
}

local random = Random.new()

local function between(range: NumberRange, share: number): number
	return range.Min + (range.Max - range.Min) * share
end

-- Points over `size` at `frame`, down on the floor.
local function spotsOf(frame: CFrame, size: Vector3, into: { Vector3 }): { Vector3 }
	for x = -1, 1, 0.5 do
		for z = -1, 1, 0.5 do
			local own = Vector3.new(x * size.X, 0, z * size.Z) * (Tune.GROUND / 2)
			table.insert(into, (frame * own) * FLAT)
		end
	end
	return into
end

-- How high over the floor the highest corner of `size` at `frame` is.
local function topOf(frame: CFrame, size: Vector3): number
	return frame.Position.Y
		+ math.abs(frame.RightVector.Y) * size.X / 2
		+ math.abs(frame.UpVector.Y) * size.Y / 2
		+ math.abs(frame.LookVector.Y) * size.Z / 2
end

-- The debris of `model`, its parts standing about the world's origin as the file has them, for a hole at `frame` (its Y out of
-- the rock). Every part is taken out of the model until it bursts.
function brokenRim.New(model: Model, frame: CFrame, isRoof: boolean): TRim
	local rim: TRim = {
		Model = model,
		Frame = frame,
		Given = frame,
		IsRoof = isRoof,
		Plates = {},
		Loose = {},
		Crumbs = nil,
		CrumbsRest = CFrame.identity,
		BurstAt = math.huge,
		ShutAt = math.huge,
		MovedAt = 0,
		IsStill = false,
		Crumb = -1,
	}
	local plates: { [string]: TPlate } = {}
	for _, part in model:GetChildren() do
		local joint = part:FindFirstChild("Joint")
		if not part:IsA("BasePart") or not joint or not joint:IsA("Attachment") then continue end
		local kind, number = string.match(part.Name, "^(%a+)(%d*)$")
		-- Its owner's own moving parts (the chest's lava) are left in it.
		if not kind or not number or not PIECES[kind] then continue end
		part.Parent = nil
		if isRoof and kind ~= "Slab" and kind ~= "Torn" then
			part:Destroy()
			continue
		end
		local rest = part.CFrame
		if part.Name == "Crumbs" then
			rim.Crumbs, rim.CrumbsRest = part, rest
			continue
		end

		local burst = rest * joint.CFrame
		if kind == "Brick" or kind == "Stone" or kind == "Shard" then
			local out = (rest.Position * FLAT).Unit
			local axis = UP:Cross(out) + random:NextUnitVector() * 0.5
			local top = topOf(rest, part.Size)
			table.insert(rim.Loose, {
				Part = part,
				IsGrown = kind == "Shard",
				Own = rest,
				Rest = rest,
				Spots = spotsOf(rest, part.Size, {}),
				From = out * math.max(rest.Position.Magnitude - 5, 2) - UP,
				High = between(Tune.HIGH, random:NextNumber()),
				Axis = axis.Unit,
				Tumble = between(Tune.TUMBLE, random:NextNumber()),
				Sunk = math.max(top - Tune.LOOSE_LOW, 0),
				Tall = top + 0.1,
				BurstAt = math.huge,
				SettleAt = math.huge,
				ShutAt = math.huge,
				IsStill = false,
				IsShown = false,
			})
			continue
		end

		local piece = { Part = part, Offset = burst:ToObjectSpace(rest) }
		local plate = plates[number]
		if not plate then
			local axis, throw = burst.Rotation:ToAxisAngle()
			local foot = burst.Position * FLAT
			local made: TPlate = {
				Parts = {},
				Foot = foot,
				Lift = burst.Position - foot,
				Axis = axis,
				Throw = throw,
				Rise = 0,
				Peak = 0,
				Low = 0,
				Middle = foot,
				Spots = {},
				BurstAt = math.huge,
				SettleAt = math.huge,
				ShutAt = math.huge,
				Share = -1,
				HasLanded = false,
				IsShown = false,
			}
			plates[number] = made
			table.insert(rim.Plates, made)
			plate = made
		end
		table.insert(plate.Parts, piece)
		if kind ~= "Slab" then continue end
		local size = part.Size
		spotsOf(rest, size, plate.Spots)
		plate.Middle = rest.Position * FLAT
		-- The biggest are the slowest up and go over the least.
		local weight = math.clamp(size.X * size.Z / 24, 0, 1)
		plate.Rise = between(Tune.RISE, weight)
		plate.Peak = between(Tune.PEAK, 1 - weight)
		plate.Low = math.min(Tune.LOW / math.max(topOf(rest, size), Tune.LOW), 0.5)
	end
	return rim
end

-- How high the floor is at `at`, near its height; nil where nothing is (a film in no arena sets its own).
function brokenRim.FloorAt(at: Vector3): number?
	local found = sightCast(at + UP * Tune.FLOOR_LOOK, UP * (-2 * Tune.FLOOR_LOOK))
	return if found then found.Position.Y else nil
end

-- ============================== What may come up

local function isClear(spots: { Vector3 }, frame: CFrame, ground: TGround): boolean
	local turned = ground.Frame:ToObjectSpace(frame)
	for _, spot in spots do
		local own = turned * spot
		local at = Vector2.new(own.X, -own.Z)
		for _, clear in ground.Clear do
			local way = clear.To - clear.From
			local long = way:Dot(way)
			local along = if long > 0 then math.clamp((at - clear.From):Dot(way) / long, 0, 1) else 0
			if (at - clear.From - way * along).Magnitude < clear.Reach then return false end
		end
	end
	return true
end

local function isClearOf(spots: { Vector3 }, frame: CFrame, grounds: { TGround }?): boolean
	if not grounds then return true end
	for _, ground in grounds do
		if not isClear(spots, frame, ground) then return false end
	end
	return true
end

local function setOff(rim: TRim, now: number)
	rim.MovedAt, rim.IsStill = now, false
end

-- Everything not yet up bursts at `now`, its front to `look`, but what would come up on one of `grounds`: ask again as a
-- machine goes.
function brokenRim.Burst(rim: TRim, now: number, look: Vector3?, grounds: { TGround }?)
	setOff(rim, now)
	local own = if look then rim.Given:VectorToObjectSpace(look) * FLAT else -Vector3.zAxis
	local facing = if own.Magnitude > 0.01 then math.atan2(-own.X, -own.Z) else 0
	if rim.BurstAt == math.huge then
		rim.BurstAt = now
		-- By quarters, so the floor's studs go on over it; or, for a machine standing askew, with it: its legs are where the
		-- debris leaves room for them.
		local quarters = math.round(facing / (math.pi / 2)) * math.pi / 2
		local turn = if math.abs(facing - quarters) > Tune.ASKEW then facing else quarters
		rim.Frame = rim.Given * CFrame.Angles(0, turn, 0)
	end
	local frame = rim.Frame
	local front = (rim.Given * CFrame.Angles(0, facing, 0)):ToObjectSpace(frame)
	for _, plate in rim.Plates do
		if plate.BurstAt < math.huge or not isClearOf(plate.Spots, frame, grounds) then continue end
		local middle = front * plate.Middle
		local turn = math.abs(math.atan2(middle.X, -middle.Z)) / math.pi
		plate.BurstAt = now + Tune.STAGGER * turn + random:NextNumber(0, Tune.STAGGER_EACH)
	end
	if rim.IsRoof then return end
	local count = math.ceil(#rim.Loose * fxBudget.Share())
	for index, loose in rim.Loose do
		if index > count then break end
		if loose.BurstAt < math.huge or not isClearOf(loose.Spots, frame, grounds) then continue end
		local at = (frame * loose.Own).Position * FLAT + UP * frame.Position.Y
		local step = (brokenRim.FloorAt(at) or at.Y) - at.Y
		if math.abs(step) > Tune.STEP then continue end
		loose.Rest = loose.Own + UP * step
		loose.BurstAt = now
			+ Tune.LOOSE_AFTER
			+ random:NextNumber(0, Tune.STAGGER)
			+ (if loose.IsGrown then (loose.Own.Position * FLAT).Magnitude * Tune.GROW_EACH else 0)
	end
end

-- A machine comes down beside the hole at `now`: what lies on its ground goes back into the floor, for good.
function brokenRim.Give(rim: TRim, now: number, ground: TGround)
	setOff(rim, now)
	for _, plate in rim.Plates do
		if plate.BurstAt == math.huge or isClear(plate.Spots, rim.Frame, ground) then continue end
		plate.ShutAt = math.min(plate.ShutAt, now)
	end
	for _, loose in rim.Loose do
		if loose.BurstAt == math.huge or loose.ShutAt < math.huge then continue end
		if isClear(loose.Spots, rim.Frame, ground) then continue end
		loose.ShutAt, loose.IsStill = now, false
	end
end

-- The hole filled at `now`: what is up comes down low enough to be fought over.
function brokenRim.Settle(rim: TRim, now: number)
	setOff(rim, now)
	for _, plate in rim.Plates do
		if plate.SettleAt < math.huge then continue end
		plate.SettleAt = now + between(Tune.SETTLE_AFTER, random:NextNumber())
	end
	for _, loose in rim.Loose do
		if loose.SettleAt < math.huge or loose.ShutAt < math.huge then continue end
		loose.SettleAt = now + between(Tune.HOP_AFTER, random:NextNumber())
		loose.IsStill = false
	end
end

-- The floor closes whole over the hole at `now`: over in SHUT_SECONDS, when its owner takes it out of the world (Reset).
function brokenRim.Shut(rim: TRim, now: number)
	setOff(rim, now)
	rim.ShutAt = now
	for _, plate in rim.Plates do
		plate.ShutAt = now + random:NextNumber(0, Tune.SHUT_STAGGER)
	end
	for _, loose in rim.Loose do
		loose.ShutAt, loose.IsStill = now, false
	end
end

-- The directions its gaps lie in, between each plate and the next (what comes up there: chestHoleFx's spikes), and how far
-- out the plates' inner edges are.
function brokenRim.Gaps(rim: TRim): { Vector3 }
	local turns = {}
	for _, plate in rim.Plates do
		local low, high = math.huge, -math.huge
		local middle = math.atan2(plate.Middle.X, plate.Middle.Z)
		for _, spot in plate.Spots do
			local off = (math.atan2(spot.X, spot.Z) - middle + math.pi) % (2 * math.pi) - math.pi
			low, high = math.min(low, off), math.max(high, off)
		end
		table.insert(turns, { Low = middle + low, High = middle + high, Middle = middle })
	end
	table.sort(turns, function(a, b)
		return a.Middle < b.Middle
	end)
	local gaps = {}
	for index, turn in turns do
		local after = turns[index % #turns + 1]
		local opens = after.Low + (if index == #turns then 2 * math.pi else 0)
		local at = (turn.High + opens) / 2
		gaps[index] = rim.Frame:VectorToWorldSpace(Vector3.new(math.sin(at), 0, math.cos(at)))
	end
	return gaps
end

-- ============================== Its motion

-- Down onto something and two knocks on it: from 1 at 0 to 0 at 1, knocking by KNOCK; over after `knocksEnd`.
local function slump(t: number, seconds: number): number
	if t <= 0 then return 1 end
	if t < seconds then
		local u = t / seconds
		return 1 - u * u
	end
	local after, tall, long = t - seconds, Tune.KNOCK, Tune.KNOCK_SECONDS
	for _ = 1, 2 do
		if after < long then
			local u = after / long
			return tall * 4 * u * (1 - u)
		end
		after -= long
		tall, long = tall / 4, long / 2
	end
	return 0
end

-- A plate's share of its throw, `t` seconds into its burst, and whether it has come down.
local function heave(plate: TPlate, t: number): (number, boolean)
	if t <= 0 then return 0, false end
	if t < plate.Rise then
		local u = 1 - t / plate.Rise
		return plate.Peak * (1 - u * u * u), false
	end
	local since = t - plate.Rise
	return 1 + (plate.Peak - 1) * slump(since, Tune.FALL), since >= Tune.FALL
end

-- A roof's: swinging down past its throw and back, dying away.
local function hang(t: number): number
	if t <= 0 then return 0 end
	if t >= Tune.HANG then return 1 end
	local left = 1 - (t / Tune.HANG) ^ 4
	return 1 - math.exp(-Tune.HANG_PULL * t) * math.cos(Tune.HANG_TURN * t) * left
end

local function placePlate(rim: TRim, plate: TPlate, share: number)
	local frame = rim.Frame
		* CFrame.new(plate.Foot + plate.Lift * share - UP * (Tune.UNDER * math.max(1 - share * 4, 0)))
		* CFrame.fromAxisAngle(plate.Axis, plate.Throw * share)
	for _, piece in plate.Parts do
		piece.Part.CFrame = frame * piece.Offset
	end
	if plate.IsShown then return end
	plate.IsShown = true
	for _, piece in plate.Parts do
		piece.Part.Parent = rim.Model
	end
end

local function stepPlate(rim: TRim, plate: TPlate, now: number): boolean
	if now < plate.BurstAt then return false end
	local share, isDown
	if rim.IsRoof then
		share, isDown = hang(now - plate.BurstAt), false
	else
		share, isDown = heave(plate, now - plate.BurstAt)
	end
	if now > plate.SettleAt then
		share *= plate.Low + (1 - plate.Low) * slump(now - plate.SettleAt, Tune.SETTLE_FALL)
	end
	if now > plate.ShutAt then
		local u = math.min((now - plate.ShutAt) / Tune.SHUT_FALL, 1)
		share *= 1 - u * u
	end
	share = math.round(share * Tune.STEPS) / Tune.STEPS
	if share ~= plate.Share then
		plate.Share = share
		placePlate(rim, plate, share)
	end
	if not isDown or plate.HasLanded then return false end
	plate.HasLanded = true
	return true
end

-- Where a loose piece is `t` seconds into its throw, and whether it lies still.
local function flight(loose: TLoose, t: number): (CFrame, boolean)
	local rest = loose.Rest
	local gone, left, base = 0, loose.Tumble, loose.From
	local floor = rest.Position
	local whole = floor - loose.From
	for index, share in Tune.HOPS do
		local high = loose.High * Tune.HOP_HIGH[index]
		-- The first starts under the floor; the others from it.
		local drop = if index == 1 then floor.Y - loose.From.Y else 0
		local up = math.sqrt(2 * (high + drop) / Tune.GRAVITY)
		local long = up + math.sqrt(2 * high / Tune.GRAVITY)
		local after = Tune.HOP_TURN[index + 1] or 0
		if t < long then
			local u = t / long
			local flat = base * FLAT + whole * FLAT * (share * u)
			local y = (if index == 1 then loose.From.Y else floor.Y) + Tune.GRAVITY * (up * t - t * t / 2)
			local turn = left * (Tune.HOP_TURN[index] + (after - Tune.HOP_TURN[index]) * u)
			return CFrame.new(flat + UP * y) * CFrame.fromAxisAngle(loose.Axis, -turn) * rest.Rotation, false
		end
		t -= long
		gone += share
		base = loose.From + whole * gone
	end
	return rest, true
end

-- Where a crystal is `t` seconds into its growth, and whether it stands still: up fast, a little too far, and back.
local function growth(loose: TLoose, t: number): (CFrame, boolean)
	if t >= Tune.GROW then return loose.Rest, true end
	local u = t / Tune.GROW
	local left = 1 - u
	local up = 1 - left * left * left + Tune.GROW_POP * math.sin(math.pi * u) * u * 2
	return loose.Rest - UP * (loose.Tall * (1 - up)), false
end

local function stepLoose(rim: TRim, loose: TLoose, now: number)
	if loose.IsStill or now < loose.BurstAt then return end
	local move = if loose.IsGrown then growth else flight
	local at, isStill = move(loose, now - loose.BurstAt)
	if now > loose.SettleAt then
		-- A hop as the floor lands beside it, and down into it; a crystal, rooted, only goes down.
		local u = math.min((now - loose.SettleAt) * math.sqrt(Tune.GRAVITY / (8 * Tune.HOP)), 1)
		local hop = if loose.IsGrown then 0 else 4 * Tune.HOP * u * (1 - u)
		at += UP * (hop - loose.Sunk * u * u)
		isStill = isStill and u >= 1
	elseif loose.SettleAt < math.huge then
		isStill = false
	end
	if now > loose.ShutAt then
		local u = math.min((now - loose.ShutAt) / Tune.SHUT_SINK, 1)
		at -= UP * (loose.Tall * u * u)
		isStill = u >= 1
	end
	loose.IsStill = isStill
	loose.Part.CFrame = rim.Frame * at
	if loose.IsShown then return end
	loose.IsShown = true
	loose.Part.Parent = rim.Model
end

local function stepCrumbs(rim: TRim, now: number)
	local crumbs = rim.Crumbs
	if not crumbs or rim.IsRoof then return end
	local left = 1 - math.clamp((now - rim.BurstAt) / Tune.CRUMB, 0, 1)
	local closing = math.clamp((now - rim.ShutAt) / Tune.SHUT_SINK, 0, 1)
	local under = math.round(Tune.CRUMB_UNDER * (left * left + closing * closing) * 50)
	if under == rim.Crumb then return end
	if rim.Crumb < 0 then crumbs.Parent = rim.Model end
	rim.Crumb = under
	crumbs.CFrame = rim.Frame * (rim.CrumbsRest - UP * (under / 50))
end

-- Once a frame at `now`, on the clock it was burst on. Answers where a plate slammed down, one a step.
function brokenRim.Step(rim: TRim, now: number): Vector3?
	if rim.IsStill or now < rim.BurstAt then return nil end
	stepCrumbs(rim, now)
	local landed: TPlate? = nil
	for _, plate in rim.Plates do
		-- One a step: the next is told of on the next.
		if stepPlate(rim, plate, now) then
			if landed then
				plate.HasLanded = false
			else
				landed = plate
			end
		end
	end
	if not rim.IsRoof then
		for _, loose in rim.Loose do
			stepLoose(rim, loose, now)
		end
	end
	-- After the step that laid it at rest, however long that frame was.
	rim.IsStill = landed == nil and now > rim.MovedAt + Tune.REST
	return if landed then rim.Frame * landed.Middle else nil
end

local function takeOut(rim: TRim, act: (part: BasePart) -> ())
	for _, plate in rim.Plates do
		for _, piece in plate.Parts do
			act(piece.Part)
		end
	end
	for _, loose in rim.Loose do
		act(loose.Part)
	end
	if rim.Crumbs then act(rim.Crumbs) end
end

local function unparent(part: BasePart)
	part.Parent = nil
end

local function destroy(part: BasePart)
	part:Destroy()
end

-- Everything down and out of the world again, to be burst anew.
function brokenRim.Reset(rim: TRim)
	if rim.BurstAt == math.huge then return end
	takeOut(rim, unparent)
	rim.BurstAt, rim.ShutAt = math.huge, math.huge
	rim.Crumb = -1
	for _, plate in rim.Plates do
		plate.BurstAt, plate.SettleAt, plate.ShutAt = math.huge, math.huge, math.huge
		plate.Share, plate.HasLanded, plate.IsShown = -1, false, false
	end
	for _, loose in rim.Loose do
		loose.BurstAt, loose.SettleAt, loose.ShutAt = math.huge, math.huge, math.huge
		loose.IsStill, loose.IsShown = false, false
	end
end

function brokenRim.Destroy(rim: TRim)
	takeOut(rim, destroy)
end

return brokenRim
