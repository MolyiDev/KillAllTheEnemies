-- Bull Rush as both sides keep it (PlanAbilities.md, Minotaur): a charge that takes every body in its way along in a
-- heap ahead of the horns, brakes, and dumps the heap in a tight clump as its charger roars, each body hurt more the
-- bigger the heap was; against a wall or a boss the heap is crushed there instead (the slam). The server catches, carries and deals on these numbers (AbilityService/Kinds/BullRush), the clients pile and
-- throw the bodies by them (AbilityController/Kinds/BullRush). No engine object at load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local BullRushCore = {}

BullRushCore.Tune = table.freeze({
	-- The heap rides in rows across the charge: the first FRONT studs ahead of the charger's feet (times their size),
	-- ROW_GAP between rows and BODY_GAP between two bodies of a row, LAYERS of them on each spot (the server keeps them
	-- all on the floor; the clients pile them LAYER_RISE apart). HEAP_MOST at most: the rest are left where they stand.
	FRONT = 3.4,
	ROW_GAP = 1.8,
	BODY_GAP = 1.9,
	LAYERS = 2,
	LAYER_RISE = 2.1,
	HEAP_MOST = 36,
	-- A body is caught within the heap's half width of the charge's line (and its own), from CATCH_BEHIND behind the
	-- charger's feet to CATCH_AHEAD ahead of them plus LEAD_SECONDS of the charge (the server sees the charger a
	-- moment late, so it catches ahead of where it has them), on the charger's own floor (HEIGHT).
	CATCH_BEHIND = 0.5,
	CATCH_AHEAD = 5,
	LEAD_SECONDS = 0.15,
	HEIGHT = 7,
	-- A body taken on the horns takes CATCH_SHARE of the damage there and then. Dumped, each takes the damage times up
	-- to 1 + HEAP_BONUS, all of it from HEAP_FULL bodies caught.
	CATCH_SHARE = 0.2,
	HEAP_BONUS = 1.5,
	HEAP_FULL = 20,
	-- The dump: the heap is thrown into a clump (CLUMP_GAP between its bodies) whose middle is DUMP_AHEAD past the
	-- heap's own, landing DUMP_SECONDS after the charge ends. Everything else within DUMP_REACH of the clump takes the
	-- blow too. Survivors hop (DUMP_TOSS, studs a second up) and walk at SLOW_SHARE of their speed for SLOW_SECONDS: a
	-- clump that stays one for a moment, never a hold.
	DUMP_SECONDS = 0.3,
	DUMP_AHEAD = 2.5,
	DUMP_REACH = 3,
	CLUMP_GAP = 1.3,
	DUMP_TOSS = 24,
	SLOW_SHARE = 0.3,
	SLOW_SECONDS = 1.2,
	-- It steers TURN_DEG a second at most, and its body faces the way it runs, never the aim. It sets off at RAMP_FROM of
	-- its speed, at full speed RAMP_SECONDS in, and brakes over its last BRAKE_SECONDS down to BRAKE_TO of it: a skid
	-- into the roar, never a dead stop.
	TURN_DEG = 110,
	RAMP_FROM = 0.55,
	RAMP_SECONDS = 0.22,
	BRAKE_SECONDS = 0.5,
	BRAKE_TO = 0.28,
	-- It ends early against a wall or into a boss, which stands its ground and takes the dump. A wall is looked for
	-- ahead of where the charge really runs as it closes on one, never once it has stuck (WallAhead): walked over the
	-- floor a PROBE_STRIDE at a time (each cast PROBE_SKIN past its end), it is anything upright STEP over the floor
	-- (the nav grid's MAX_STEP: a counter is a wall, a stair or a slope is not), as far ahead as the heap's front
	-- (HEAP_FRONT past its front row; with no heap BODY_FRONT times their size: the torso's half depth, which meets the
	-- wall, measured as it charges) plus some seconds of the charge. The caster's client looks a round trip (at most
	-- PROBE_LATEST) plus the slam's flight (SLAM_SECONDS), BUMP_LEAD and LOOK_MARGIN ahead (LOOK_LEAST to LOOK_MOST) and
	-- claims the wall with the seconds left until it meets it; the server grants it when it finds the wall too (with
	-- TRUST_SECONDS more of the charge and TRUST_STUDS of slack), and the slam lands BUMP_LEAD before the charge gets
	-- there: as the caster's client sees its body close in, on everybody else's when the server says.
	-- The server's own look, for a charge no client claims, is PROBE_SECONDS plus the round trip ahead. A charge slower
	-- than STALL_SHARE of the speed it should have (once START_SECONDS in, never while it brakes) has run into something
	-- no look saw: it ends after STALL_SECONDS of it.
	STALL_SHARE = 0.35,
	STALL_SECONDS = 0.18,
	START_SECONDS = 0.3,
	STEP = 2.5,
	PROBE_STRIDE = 2,
	PROBE_SKIN = 0.5,
	HEAP_FRONT = 0.8,
	BODY_FRONT = 0.5,
	PROBE_SECONDS = 0.05,
	PROBE_LATEST = 0.3,
	BUMP_LEAD = 0.04,
	LOOK_MARGIN = 0.05,
	LOOK_LEAST = 0.12,
	LOOK_MOST = 0.5,
	TRUST_SECONDS = 0.15,
	TRUST_STUDS = 3,
	WALL_UPRIGHT = 0.6,
	BOSS_REACH = 3,
	-- Pressed again CUT_AFTER or more into the charge and before it brakes, it skids to a stop over CUT_BRAKE_SECONDS
	-- and dumps the heap with its roar, as a charge run out does.
	CUT_AFTER = 0.2,
	CUT_BRAKE_SECONDS = 0.2,
	-- The roar a charge ends on by itself, as its heap lands: a shockwave round the charger's feet out to ROAR_RADIUS
	-- (times their size). Every body in it that was not on the heap takes ROAR_SHARE of the damage, hops (ROAR_TOSS)
	-- and is shoved ROAR_SHOVE studs out.
	ROAR_RADIUS = 11,
	ROAR_SHARE = 0.5,
	ROAR_TOSS = 18,
	ROAR_SHOVE = 5,
	-- The slam, a charge stopped by a wall or a boss: the heap is crushed where it is SLAM_SECONDS after, and it and
	-- everything within SLAM_RADIUS (times the charger's size) of the horns takes the dump's blow SLAM_BONUS times
	-- over, thrown up (SLAM_TOSS) and SLAM_SHOVE studs back off the wall.
	SLAM_SECONDS = 0.1,
	SLAM_RADIUS = 13,
	SLAM_BONUS = 1.4,
	SLAM_TOSS = 34,
	SLAM_SHOVE = 6,
	-- A shockwave is dealt GRACE past what is drawn (a player's area blow never falls short of its picture).
	GRACE = 1,
	-- A body left more than this far behind its place in the heap (a ledge it would not step off) is let go.
	LOST = 12,
})
local Tune = BullRushCore.Tune

-- Why a charge ended, on the wire.
BullRushCore.END_TIME = 0
BullRushCore.END_WALL = 1
BullRushCore.END_BOSS = 2

local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5))

-- The heap's half width for a caster `size` times their own body (an ultimate's).
function BullRushCore.HalfWidth(ability: TData.TAbility, size: number): number
	return ability.Radius * size
end

local function perRow(halfWidth: number): number
	return math.max(2, math.floor(2 * halfWidth / Tune.BODY_GAP) + 1)
end

-- Where body number `index` of a heap rides: studs ahead of the charger's feet, across the charge (right is
-- positive) and its layer (0 on the floor). Rows fill from the middle out, front row first.
function BullRushCore.Slot(index: number, halfWidth: number, size: number): (number, number, number)
	local count = perRow(halfWidth)
	local cell = (index - 1) // Tune.LAYERS
	local layer = (index - 1) % Tune.LAYERS
	local row = cell // count
	local column = cell % count
	-- 0, +1, -1, +2, -2... about the middle (half a gap off it when a row holds an even number).
	local step = (column + 1) // 2
	local side = if column % 2 == 1 then step else -step
	local shift = if count % 2 == 0 then 0.5 else 0
	return Tune.FRONT * size + row * Tune.ROW_GAP, (side + shift) * Tune.BODY_GAP, layer
end

-- How deep a heap of `count` bodies is, front row to last.
function BullRushCore.Depth(count: number, halfWidth: number): number
	local rows = math.ceil(math.ceil(count / Tune.LAYERS) / perRow(halfWidth))
	return math.max(rows - 1, 0) * Tune.ROW_GAP
end

-- What the dump's blow is multiplied by for a charge that caught `caught` bodies.
function BullRushCore.DumpScale(caught: number): number
	return 1 + Tune.HEAP_BONUS * math.min(caught, Tune.HEAP_FULL) / Tune.HEAP_FULL
end

-- A clump of `count` bodies reaches this far from its middle.
function BullRushCore.ClumpRadius(count: number): number
	return Tune.CLUMP_GAP * math.sqrt(math.max(count, 1)) + 1
end

-- Where body number `index` lands in the clump, off its middle (x, z): a sunflower's seeds, so any count packs.
function BullRushCore.ClumpSpot(index: number): (number, number)
	local radius = Tune.CLUMP_GAP * math.sqrt(index - 0.5)
	local turn = index * GOLDEN_ANGLE
	return math.cos(turn) * radius, math.sin(turn) * radius
end

-- What a charge `age` seconds old that lasts `duration` runs at, as a share of its speed: up from RAMP_FROM as it sets
-- off, braking over its last `brakeSeconds` (BRAKE_SECONDS; CUT_BRAKE_SECONDS for one pressed again).
function BullRushCore.Pace(age: number, duration: number, brakeSeconds: number): number
	local ramp = math.clamp(age / Tune.RAMP_SECONDS, 0, 1)
	local pace = Tune.RAMP_FROM + (1 - Tune.RAMP_FROM) * ramp
	local left = math.clamp((duration - age) / brakeSeconds, 0, 1)
	-- Eased out of the run and into the stop.
	local brake = left * left * (3 - 2 * left)
	return pace * (Tune.BRAKE_TO + (1 - Tune.BRAKE_TO) * brake)
end

-- Whether a charge `age` seconds old that lasts `duration` is braking over its last `brakeSeconds`.
function BullRushCore.IsBraking(age: number, duration: number, brakeSeconds: number): boolean
	return age >= duration - brakeSeconds
end

-- How long a charge `age` seconds old that lasts `duration` lasts once pressed again, or nil when it cannot be cut
-- short (CUT_AFTER, or already braking): its brake starts where it is, so its pace runs on without a jump.
function BullRushCore.Cut(age: number, duration: number): number?
	if age < Tune.CUT_AFTER or BullRushCore.IsBraking(age, duration, Tune.BRAKE_SECONDS) then return nil end
	return age + Tune.CUT_BRAKE_SECONDS
end

-- How far ahead of the charger's feet a wall stops a charge carrying `count` bodies: where its heap's front (or its
-- own, with none) meets it.
function BullRushCore.WallReach(count: number, halfWidth: number, size: number): number
	if count == 0 then return Tune.BODY_FRONT * size end
	return Tune.FRONT * size + BullRushCore.Depth(count, halfWidth) + Tune.HEAP_FRONT
end

-- The wall a charge running `way` from `feet` (on the floor) is about to meet, where it is, or nil: within `reach`,
-- walked over the floor a stride at a time so a stair or a slope it climbs is no wall, and anything upright a step
-- over that floor is (a ray from the chest passes over a counter). `sight` is the side's own ray, `floorY` the floor
-- under (x, z) looked for down from a height.
function BullRushCore.WallAhead(
	feet: Vector3,
	way: Vector3,
	reach: number,
	sight: (origin: Vector3, direction: Vector3) -> (RaycastResult?, number),
	floorY: (x: number, z: number, fromY: number) -> number?
): Vector3?
	local at = feet
	local walked = 0
	while walked < reach do
		local stride = math.min(Tune.PROBE_STRIDE, reach - walked)
		local hit = sight(at + Vector3.yAxis * Tune.STEP, way * (stride + Tune.PROBE_SKIN))
		if hit and math.abs(hit.Normal.Y) <= Tune.WALL_UPRIGHT then return hit.Position end
		walked += stride
		if walked >= reach then return nil end

		local ahead = at + way * stride
		local y = floorY(ahead.X, ahead.Z, at.Y + Tune.STEP)
		-- Off a ledge there is nothing to run into.
		if not y then return nil end
		at = Vector3.new(ahead.X, y, ahead.Z)
	end
	return nil
end

-- How long a charge running `way` from `feet` at `speed` takes to meet the wall at `wallAt` with its front `front`
-- studs ahead of its feet (WallReach).
function BullRushCore.ContactSeconds(feet: Vector3, way: Vector3, wallAt: Vector3, front: number, speed: number): number
	local ahead = (wallAt.X - feet.X) * way.X + (wallAt.Z - feet.Z) * way.Z
	return math.max(ahead - front, 0) / math.max(speed, 1)
end

-- How far the shockwave a charge ends on reaches for a charger `size` times their own body: the roar's round their
-- feet (END_TIME), or the slam's round the horns.
function BullRushCore.ShockRadius(cause: number, size: number): number
	return (if cause == BullRushCore.END_TIME then Tune.ROAR_RADIUS else Tune.SLAM_RADIUS) * size
end

-- How far ahead of the charger's feet the clump's middle lands.
function BullRushCore.DumpAhead(count: number, halfWidth: number, size: number): number
	return Tune.FRONT * size
		+ BullRushCore.Depth(count, halfWidth) / 2
		+ BullRushCore.ClumpRadius(count) / 2
		+ Tune.DUMP_AHEAD
end

return BullRushCore
