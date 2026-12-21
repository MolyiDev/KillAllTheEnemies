-- Where the tutorial's one pod comes down (PlanTutorial.md section 3): by the commander as they are now, asked again and
-- again while it falls (TutorialService's aimPod), before them where there is room. It stands on the real floor, never
-- the nav grid's (a height every two studs: a pod set by the one under its middle stood in the ground wherever the
-- floor stepped under it, the user's, 2026-12-21): level under its whole foot, on the highest point of it, the ramp's
-- foot and the walk to it on that floor, nothing of the map in its cabin, its door or the sky over it, clear of the
-- field's crystals and of the T-Rex's remains, with a straight way to its door.
-- A plain module: it keeps nothing but the arena's ray params.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local PodSpot = {}

local Tune = table.freeze({
	-- How far off the commander it lands, and how far round from the way they look, each with its cost: the cheapest
	-- place with room is taken (22 studs ahead: its dome's wall 8 off them, a few strides to its door: the user's,
	-- 2026-12-21, "closer to where the player is").
	OUTS = table.freeze({ 22, 25, 28, 33, 40, 48, 57 }),
	OUT_COST = 0.55,
	TURN = 15,
	TURN_COST = 1.4,
	-- The passes in turn, each from past where it was last tried out to this far: a dome that takes in a crystal's foot
	-- close by comes before one with room a long run off.
	ORDER = table.freeze({
		{ Pass = 1, Past = 0, Most = 33 },
		{ Pass = 2, Past = 0, Most = 28 },
		{ Pass = 1, Past = 33, Most = 40 },
		{ Pass = 2, Past = 28, Most = 40 },
		{ Pass = 1, Past = 40, Most = 57 },
		{ Pass = 2, Past = 40, Most = 57 },
		{ Pass = 3, Past = 0, Most = 57 },
	}),
	-- With no room there it is looked for further out, every FAR_STEP studs to FAR.
	FAR = 150,
	FAR_STEP = 9,
	-- The place it is coming down on is kept while it is this near and far of them and no further round (radians) than
	-- this from the way they look: a pod that swung at every step they took would look lost.
	KEEP_NEAR = 18,
	KEEP_FAR = 31,
	KEEP_TURN = math.rad(48),
	-- The floor under it: how level it must be on each pass, and how far the ramp's foot and the walk up to it may be
	-- under or over it.
	LEVEL = table.freeze({ 0.35, 0.8, 1.6 }),
	RAMP_UNDER = 0.9,
	RAMP_OVER = 0.3,
	-- A floor is looked for from this far over the commander's feet to this far under them.
	LOOK_UP = 9,
	LOOK_DOWN = 26,
	-- The lane from them to its door: its half width, how often its floor is asked for, and the step up and down a body
	-- runs over.
	LANE = 1.4,
	LANE_STEP = 2.5,
	LANE_RISE = 1.7,
	LANE_DROP = 7,
	-- Studs kept between its dome and a crystal's edge, between its hull and one where the dome has no room, and between
	-- its dome and the heap's footprint.
	DOME_GAP = 1,
	HULL_GAP = 2.5,
	REMAINS_GAP = 4,
	-- The sky it falls out of and leaves by, clear this far.
	SKY = 160,
})

-- Its foot: the middle, the four legs' pads and between them; then the ramp's foot and the last strides up to it.
local LEG = 5.4
local FOOT = table.freeze({
	Vector3.zero,
	Vector3.new(LEG, 0, LEG),
	Vector3.new(-LEG, 0, LEG),
	Vector3.new(LEG, 0, -LEG),
	Vector3.new(-LEG, 0, -LEG),
	Vector3.new(LEG, 0, 0),
	Vector3.new(-LEG, 0, 0),
	Vector3.new(0, 0, LEG),
	Vector3.new(0, 0, -LEG),
	Vector3.new(2.8, 0, 2.8),
	Vector3.new(-2.8, 0, 2.8),
	Vector3.new(2.8, 0, -2.8),
	Vector3.new(-2.8, 0, -2.8),
})
local WALK = table.freeze({
	Vector3.new(1.6, 0, PodCore.FOOT.Z),
	Vector3.new(-1.6, 0, PodCore.FOOT.Z),
	Vector3.new(0, 0, PodCore.FOOT.Z - 3),
	Vector3.new(0, 0, PodCore.FOOT.Z - 6),
	Vector3.new(0, 0, PodCore.FOOT.Z - 9),
})
-- Its room over the floor: the hull with its legs, and the way in at its door (each its middle in its frame and size).
local BODY = table.freeze({ At = Vector3.new(0, 6.6, 0), Size = Vector3.new(12, 11.6, 12) })
local DOOR = table.freeze({ At = Vector3.new(0, 4, -11), Size = Vector3.new(5, 6.4, 10) })
-- The way they are seen going in by, open to both sides on the first pass: with a crystal and a crane's mast either side
-- of it, the lens behind them saw little else.
local VIEW = table.freeze({ At = Vector3.new(0, 5.5, -17), Size = Vector3.new(15, 8, 18) })

-- The places tried round the commander, cheapest first (built once).
type TTry = { Out: number, Turn: number, Cost: number }
local TRIES: { TTry } = {}
for _, out in Tune.OUTS do
	for step = -180 // Tune.TURN + 1, 180 // Tune.TURN do
		table.insert(TRIES, {
			Out = out,
			Turn = math.rad(step * Tune.TURN),
			Cost = (out - Tune.OUTS[1]) * Tune.OUT_COST + math.abs(step) * Tune.TURN_COST,
		})
	end
end
table.sort(TRIES, function(a, b)
	return if a.Cost == b.Cost then a.Turn < b.Turn else a.Cost < b.Cost
end)

export type TRock = { At: vector, Reach: number }
export type TGround = {
	World: WorldRoot,
	-- What is seen of the map (the floor, the rock, the sky's roof), and what a body is stopped by (its walls too).
	Seen: RaycastParams,
	Solid: RaycastParams,
	Room: OverlapParams,
	Rocks: { TRock },
	-- The T-Rex's heap as it lies (its Bone part's frame), nil with none.
	Heap: CFrame?,
}

-- The map `arena` in `world` as a pod's place is looked for on it: `rocks` the field's crystals, `rex` the T-Rex's frame
-- where the beam killed him (his heap is laid on it).
function PodSpot.Ground(world: WorldRoot, arena: Instance, rocks: { TRock }, rex: CFrame?): TGround
	local seen, solid = {}, {}
	for _, child in arena:GetChildren() do
		-- The posts too: a crane's mast stops a body by its post alone.
		table.insert(solid, child)
		if child.Name ~= "Posts" and child.Name ~= "Caps" and child.Name ~= "Blockers" then
			table.insert(seen, child)
		end
	end
	local function rays(list: { Instance }): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = list
		params.RespectCanCollide = true
		return params
	end
	local room = OverlapParams.new()
	room.FilterType = Enum.RaycastFilterType.Include
	room.FilterDescendantsInstances = solid
	room.RespectCanCollide = true
	room.MaxParts = 1
	return {
		World = world,
		Seen = rays(seen),
		Solid = rays(solid),
		Room = room,
		Rocks = rocks,
		Heap = if rex then rex * BossesCore.HEAP_ROOT:Inverse() else nil,
	}
end

-- The floor's height at (`x`, `z`) looked for from `y`, or nil.
local function floorAt(ground: TGround, x: number, y: number, z: number): number?
	local hit = ground.World:Raycast(Vector3.new(x, y, z), Vector3.new(0, -Tune.LOOK_DOWN, 0), ground.Seen)
	return if hit then hit.Position.Y else nil
end
PodSpot.FloorAt = floorAt

local function isBoxClear(ground: TGround, frame: CFrame, box: { At: Vector3, Size: Vector3 }): boolean
	return #ground.World:GetPartBoundsInBox(frame * CFrame.new(box.At), box.Size, ground.Room) == 0
end

-- How far (flat) `at` is from the heap's footprint.
local function fromHeap(heap: CFrame, at: Vector3): number
	local here = heap:PointToObjectSpace(at)
	local size = BossesCore.HEAP_SIZE
	local x, z = math.max(math.abs(here.X) - size.X / 2, 0), math.max(math.abs(here.Z) - size.Z / 2, 0)
	return math.sqrt(x * x + z * z)
end

-- Whether a body at `feet` runs straight to `to` (both on the floor): nothing in the lane, its floor walked.
local function isLaneOpen(ground: TGround, feet: Vector3, to: Vector3): boolean
	local way = Vector3.new(to.X - feet.X, 0, to.Z - feet.Z)
	local length = way.Magnitude
	if length < 1e-3 then return true end
	local side = way.Unit:Cross(Vector3.yAxis) * Tune.LANE
	for _, off in { Vector3.zero, side, -side } do
		-- Over what a body steps up, at both ends' heights.
		local from = feet + off + Vector3.new(0, 2.2, 0)
		if ground.World:Raycast(from, to + off + Vector3.new(0, 2.2, 0) - from, ground.Solid) then return false end
	end
	for _, rock in ground.Rocks do
		local along =
			math.clamp(((rock.At.x - feet.X) * way.X + (rock.At.z - feet.Z) * way.Z) / (length * length), 0, 1)
		local x, z = feet.X + way.X * along - rock.At.x, feet.Z + way.Z * along - rock.At.z
		if math.sqrt(x * x + z * z) < rock.Reach + Tune.LANE then return false end
	end
	local was = feet.Y
	for along = Tune.LANE_STEP, length, Tune.LANE_STEP do
		local at = feet + way * (along / length)
		local floor = floorAt(ground, at.X, was + 4, at.Z)
		if not floor or floor - was > Tune.LANE_RISE or was - floor > Tune.LANE_DROP then return false end
		was = floor
	end
	return true
end

-- The pod's frame at (`x`, `z`) with its door toward `feet`, stood on the floor's highest point under it, or nil where it
-- may not stand on `pass` (1: with room for its dome, a straight way to its door and that way open to be seen; 2: its
-- hull's room and the way; 3: its hull's room alone).
local function standAt(ground: TGround, x: number, z: number, feet: Vector3, pass: number): CFrame?
	local flat = Vector3.new(x, feet.Y, z)
	local gap = if pass == 1 then TutorialCore.POD_DOME_RADIUS + Tune.DOME_GAP else PodCore.RADIUS + Tune.HULL_GAP
	for _, rock in ground.Rocks do
		local dx, dz = rock.At.x - x, rock.At.z - z
		local least = rock.Reach + gap
		if dx * dx + dz * dz < least * least then return nil end
	end
	local heap = ground.Heap
	if heap and fromHeap(heap, flat) < TutorialCore.POD_DOME_RADIUS + Tune.REMAINS_GAP then return nil end

	local toward = feet - flat
	if toward.Magnitude < 1e-3 then toward = Vector3.zAxis end
	local frame = CFrame.lookAt(flat, flat + toward)
	local middle = floorAt(ground, x, feet.Y + Tune.LOOK_UP, z)
	if not middle then return nil end
	local low, high = middle, middle
	for i = 2, #FOOT do
		local at = frame * FOOT[i]
		local floor = floorAt(ground, at.X, middle + 4, at.Z)
		if not floor then return nil end
		low, high = math.min(low, floor), math.max(high, floor)
	end
	if high - low > Tune.LEVEL[pass] then return nil end

	local stood = frame.Rotation + Vector3.new(x, high, z)
	for _, spot in WALK do
		local at = stood * spot
		local floor = floorAt(ground, at.X, high + 4, at.Z)
		if not floor or floor - high > Tune.RAMP_OVER or high - floor > Tune.RAMP_UNDER then return nil end
	end
	if not isBoxClear(ground, stood, BODY) or not isBoxClear(ground, stood, DOOR) then return nil end
	if pass == 1 then
		if not isBoxClear(ground, stood, VIEW) then return nil end
		for _, rock in ground.Rocks do
			local at = stood:PointToObjectSpace(Vector3.new(rock.At.x, high, rock.At.z))
			local aside = math.max(math.abs(at.X - VIEW.At.X) - VIEW.Size.X / 2, 0)
			local along = math.max(math.abs(at.Z - VIEW.At.Z) - VIEW.Size.Z / 2, 0)
			if aside * aside + along * along < rock.Reach * rock.Reach then return nil end
		end
	end
	local top = stood * Vector3.new(0, 9, 0)
	if ground.World:Raycast(top, Vector3.new(0, Tune.SKY, 0), ground.Seen) then return nil end
	if pass < 3 then
		if ground.World:Raycast(top, PodCore.FallWay(stood) * Tune.SKY, ground.Seen) then return nil end
		if not isLaneOpen(ground, feet, stood * Vector3.new(0, 0, PodCore.FOOT.Z - 3)) then return nil end
	end
	return stood
end

-- Where it comes down for a commander at `feet` (on the floor) looking along `look`: where it is coming down now
-- (`now`) while that is still good, else the cheapest place with room, on the first pass that has one: ahead of them
-- and near first. With no room anywhere near, the nearest floor its hull fits on, out to FAR. Nil when the map has
-- none (its caller keeps what it had). The pass it was found on too.
function PodSpot.Find(ground: TGround, feet: Vector3, look: Vector3, now: CFrame?): (CFrame?, number)
	local start = if math.abs(look.X) + math.abs(look.Z) > 1e-3 then math.atan2(look.Z, look.X) else 0
	if now then
		local x, z = now.X - feet.X, now.Z - feet.Z
		local away = math.sqrt(x * x + z * z)
		local turn = math.abs((math.atan2(z, x) - start + math.pi) % (2 * math.pi) - math.pi)
		if away >= Tune.KEEP_NEAR and away <= Tune.KEEP_FAR and turn <= Tune.KEEP_TURN then
			local kept = standAt(ground, now.X, now.Z, feet, 1) or standAt(ground, now.X, now.Z, feet, 2)
			if kept then return kept, 1 end
		end
	end
	for _, order in Tune.ORDER do
		local pass = order.Pass
		for _, try in TRIES do
			if try.Out <= order.Past or try.Out > order.Most then continue end
			local angle = start + try.Turn
			local x, z = feet.X + math.cos(angle) * try.Out, feet.Z + math.sin(angle) * try.Out
			local found = standAt(ground, x, z, feet, pass)
			if found then return found, pass end
		end
	end
	for out = Tune.OUTS[#Tune.OUTS] + Tune.FAR_STEP, Tune.FAR, Tune.FAR_STEP do
		local count = math.ceil(2 * math.pi * out / Tune.FAR_STEP)
		for i = 0, count - 1 do
			local angle = start + i * 2 * math.pi / count
			local found = standAt(ground, feet.X + math.cos(angle) * out, feet.Z + math.sin(angle) * out, feet, 3)
			if found then return found, 4 end
		end
	end
	return nil, 0
end

return PodSpot
