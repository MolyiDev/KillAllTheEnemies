-- Dragon Form as both sides keep it (PlanAbilities.md, Dragon): the timeline of the change (one leap that never slows, the
-- dragon coming out of it part by part), how fast and how high it flies, the pass that lays the road of fire, the landing,
-- and what the dragon does while it lasts. The caster's own client flies by it, every client draws by it and the server
-- deals by it. The curves are the ones the change was filmed with (Assets/models/Abilities/Dragon/transform/flow.py): seconds
-- from the press, on the match's clock. No engine object at load.
local DragonFormCore = {}

-- The moments of the change: the wings snap open, the legs load, it leaves the floor, then the wings, the tail, the body
-- and the neck are the dragon's. STROKE is when the air of its one great wing stroke is on the floor, BREATH when it draws
-- its breath in, HAND when it is the player's to steer, FLAME when the fire leaves its jaws, FREE when nothing of the change
-- is left on it.
local Beats = table.freeze({
	OPEN = 0.12,
	LOAD = 0.34,
	LEAP = 0.42,
	WINGS = 0.9,
	TAIL = 1.11,
	BODY = 1.21,
	NECK = 1.34,
	BREATH = 1.42,
	STROKE = 1.56,
	HAND = 1.7,
	FLAME = 2,
	FREE = 3.2,
})
DragonFormCore.Beats = Beats

-- The way back, from the moment its time is up (dragonFormBack has its curves): the player's body stands inside the beast
-- (SHOWN), what they wear takes over from its wings and tail (OVER), they are on their feet and theirs to steer (FREE), the
-- last of it is in them (GONE), and it is over; its curves are on a clock SLOWER times as quick. Nothing hurts them until SHIELD more seconds: a client hears of it late.
DragonFormCore.Back = table.freeze({
	SLOWER = 1.15,
	SHOWN = 0.66 * 1.15,
	OVER = 0.96 * 1.15,
	FREE = 1.24 * 1.15,
	GONE = 1.3 * 1.15,
	END = 1.96 * 1.15,
	SHIELD = 0.5,
	-- And how long it takes to go into them where it is cut short.
	SHORT = 0.5,
})

DragonFormCore.Tune = table.freeze({
	-- As it leaps, whatever is in the way of its front is struck once: from HALF_FROM to HALF_TO studs to either side as it
	-- grows, AHEAD to AHEAD_GROWN before its middle, until STRIP_UNTIL. No higher than STRIP_UP over the floor.
	HALF_FROM = 6,
	HALF_TO = 10,
	AHEAD = 4.2,
	AHEAD_GROWN = 7.2,
	STRIP_UNTIL = 1.36,
	STRIP_UP = 9,
	STRIP_SHOVE = 9,
	-- Off to the side they stand on, this many times as far as on ahead.
	ASIDE = 2.2,
	STRIP_TOSS = 40,
	-- A leap asks for this much open ahead of it, looked for this far over the root (it clears what is lower), and turns aside only
	-- for this much more of it (WayFrom).
	OPEN_LEAST = 70,
	OPEN_UP = 5,
	OPEN_WORTH = 12,
	-- The stroke's air: everybody within STROKE_REACH of where it comes down, then a front of it running on ahead at
	-- GUST_SPEED, GUST_HALF to either side, until GUST_UNTIL. STROKE_SHARE of the ability's Damage.
	STROKE_REACH = 13,
	STROKE_SHARE = 0.4,
	STROKE_TOSS = 34,
	STROKE_SHOVE = 6,
	GUST_SPEED = 62,
	GUST_HALF = 13,
	GUST_UNTIL = 2.24,
	-- It flies its chest this high over the floor, and under a roof its own height less ROOF_UNDER, never lower than LOWEST;
	-- under less than ROOM_LEAST of it there is no pass: it comes down as soon as it is a dragon and burns on foot.
	HIGH = 14.7,
	ROOF_UNDER = 21,
	LOWEST = 7.5,
	ROOM_LEAST = 24,
	-- The flame's foot on the floor: under it first, then swept out ahead (studs from its chest), over FOOT_SECONDS.
	FOOT_FROM = 23,
	FOOT_TO = 60,
	FOOT_LOW = 34,
	FOOT_SECONDS = 0.65,
	-- The road: a fire laid each ROAD_STEP studs its foot goes, burning ROAD_SECONDS; what the flame itself lands on takes
	-- FLAME_SHARE of the ability's Damage once, and ROAD_SHARE of it each second it stands in the road.
	ROAD_STEP = 10.5,
	ROAD_SECONDS = 6,
	FLAME_SHARE = 0.75,
	ROAD_SHARE = 0.16,
	FLAME_TOSS = 36,
	FLAME_SHOVE = 10,
	-- How fast it flies at the end of the change and on.
	PACE = 48,
	-- From the moment it lets go of the air to its hind feet and then its hands on the floor, and until it may walk; and
	-- how far it goes meanwhile, the wing beat it waits for with it.
	HIND = 1.04,
	FORE = 1.24,
	SETTLED = 1.72,
	LANDING_STUDS = 40,
	-- The most it may wait for its beat before it comes down.
	BEAT_WAIT = 1.2,
	LAND_SHOVE = 13,
	LAND_TOSS = 46,
	LAND_UP = 10,
	-- Nobody hurts it until this long after its hands are down.
	LANDING_SHIELD = 0.8,
	-- On its feet: studs a second with the stick half pushed or breathing, and pushed home.
	WALK = 8,
	RUN = 18,
	-- Its jaws, over the floor and ahead of its chest, as the server reckons them (every client has the drawn ones).
	MOUTH_UP = 7.5,
	MOUTH_AHEAD = 9.5,
	-- Its breath from the ground: how far, how wide at the end, and what one blow of it (DragonFireCore.Breath.TICK apart)
	-- deals of the ability's Damage. DRAW seconds pass between the fire held and the flame.
	BREATH_REACH = 42,
	BREATH_WIDTH = 22,
	BREATH_SHARE = 0.14,
	BREATH_FLOOR = 6,
	DRAW = 0.58,
	-- A press of the ability's key that is let go at once still breathes this long.
	TAP_SECONDS = 0.9,
	-- Its neck brings the fire no further aside than this from the way it stands (degrees).
	NECK_DEG = 74,
	-- Seconds between two Fire Tornadoes while it is a dragon, each of them free.
	TORNADO_SECONDS = 4,
	-- What its feet land on: a blow of STEP_SHARE of the ability's Damage within STEP_REACH, every STEP_STUDS it goes.
	STEP_SHARE = 0.1,
	STEP_REACH = 7,
	STEP_STUDS = 9,
	-- Its state is sent this often a second.
	SYNCS_PER_SECOND = 10,
})
local Tune = DragonFormCore.Tune

export type TCurve = (at: number) -> number
-- (time, value, slope there: the ends' alone)
type TKnot = { number }

local function soft(share: number): number
	local u = math.clamp(share, 0, 1)
	return u * u * u * (10 - 15 * u + 6 * u * u)
end
DragonFormCore.Soft = soft

local function smooth(share: number): number
	local u = math.clamp(share, 0, 1)
	return u * u * (3 - 2 * u)
end
DragonFormCore.Smooth = smooth

-- A natural cubic through `knots`: no corner in place, speed or pull. A first or last knot given a slope leaves at it.
local function spline(knots: { TKnot }): TCurve
	local n = #knots
	local gaps = table.create(n - 1)
	for i = 1, n - 1 do
		gaps[i] = knots[i + 1][1] - knots[i][1]
	end
	-- The bends at the knots, from the three-wide rows that say speed and pull are the same on both sides of each.
	local low, mid, high, right = table.create(n, 0), table.create(n, 1), table.create(n, 0), table.create(n, 0)
	for i = 2, n - 1 do
		low[i], mid[i], high[i] = gaps[i - 1], 2 * (gaps[i - 1] + gaps[i]), gaps[i]
		right[i] = 6 * ((knots[i + 1][2] - knots[i][2]) / gaps[i] - (knots[i][2] - knots[i - 1][2]) / gaps[i - 1])
	end
	local first, last = knots[1][3], knots[n][3]
	if first then
		mid[1], high[1] = 2 * gaps[1], gaps[1]
		right[1] = 6 * ((knots[2][2] - knots[1][2]) / gaps[1] - first)
	end
	if last then
		mid[n], low[n] = 2 * gaps[n - 1], gaps[n - 1]
		right[n] = -6 * ((knots[n][2] - knots[n - 1][2]) / gaps[n - 1] - last)
	end
	for i = 2, n do
		local share = low[i] / mid[i - 1]
		mid[i] -= share * high[i - 1]
		right[i] -= share * right[i - 1]
	end
	local bends = table.create(n, 0)
	bends[n] = right[n] / mid[n]
	for i = n - 1, 1, -1 do
		bends[i] = (right[i] - high[i] * bends[i + 1]) / mid[i]
	end

	return function(at: number): number
		local t = math.clamp(at, knots[1][1], knots[n][1])
		local i = 1
		while i < n - 1 and t > knots[i + 1][1] do
			i += 1
		end
		local gap = gaps[i]
		local d, e = t - knots[i][1], knots[i + 1][1] - t
		local a, b = bends[i], bends[i + 1]
		return (a * e * e * e + b * d * d * d) / (6 * gap)
			+ (knots[i][2] / gap - a * gap / 6) * e
			+ (knots[i + 1][2] / gap - b * gap / 6) * d
	end
end

-- What a spring after `goal` does (rad/s, damping ratio): one curve with its own small way past the end, worked out once,
-- PER_SECOND steps a second for SPRUNG_SECONDS and held from there.
local PER_SECOND = 240
local SPRUNG_SECONDS = 4
local function sprung(goal: TCurve, rate: number, damping: number): TCurve
	local count = PER_SECOND * SPRUNG_SECONDS
	local values = table.create(count + 1)
	local value, velocity = goal(0), 0
	for i = 0, count do
		values[i + 1] = value
		local pull = rate * rate * (goal(i / PER_SECOND) - value) - 2 * damping * rate * velocity
		velocity += pull / PER_SECOND
		value += velocity / PER_SECOND
	end

	return function(at: number): number
		local x = math.clamp(at * PER_SECOND, 0, count)
		local i = math.min(math.floor(x), count - 1)
		local here = values[i + 1]
		return here + (values[i + 2] - here) * (x - i)
	end
end

-- The torso's middle over the floor at the press, standing, and at the bottom of the crouch.
local STAND, LOW = 3, 1.28
local climb = spline({
	{ Beats.LEAP - 0.02, LOW, 0 },
	{ 0.6, 3 },
	{ 0.8, 4.7 },
	{ 1.1, 8.4 },
	{ 1.45, 12.7 },
	{ 1.8, 15.2 },
	{ 2.1, 15.75 },
	{ 2.6, 15.2 },
	{ 3.1, 14.8 },
	{ 3.6, Tune.HIGH, 0 },
})
-- Down in one soft drop to a little under where it leaps from, and up to it.
local crouch = sprung(function(at: number): number
	if at < 0.04 then return STAND end
	if at < 0.17 then return STAND + (LOW - 0.12 - STAND) * smooth((at - 0.04) / 0.13) end
	return LOW - 0.12 * (1 - smooth((at - 0.17) / (Beats.LEAP - 0.17)))
end, 26, 0.52)

-- How high over the floor it is `at` seconds from the press: the torso's middle, then the dragon's chest. `lift`: 1 in the
-- open, less under a roof (LiftUnder).
function DragonFormCore.Height(at: number, lift: number): number
	local share = smooth((at - Beats.LEAP + 0.02) / 0.09)
	local up = LOW + (climb(at) - LOW) * lift
	return crouch(at) * (1 - share) + up * share
end

local PUSH_FROM = Beats.LEAP - 0.03
local push = spline({ { PUSH_FROM, 0, 0 }, { 0.5, 24 }, { 0.62, 41.5 }, { 0.8, 45, 1 } })
local PACE_AT_LEAP = 45

-- How fast it goes across the floor (studs a second): it never falls until it comes down.
function DragonFormCore.Pace(at: number): number
	if at < PUSH_FROM then return 0 end
	if at < 0.8 then return push(at) end
	local more = Tune.PACE - PACE_AT_LEAP
	return PACE_AT_LEAP + more * soft((at - 0.6) / 2.4) - more * soft(0.2 / 2.4)
end

-- How large the dragon is, times itself.
DragonFormCore.SMALL = 0.6489
local smallest = DragonFormCore.SMALL * 0.9
DragonFormCore.SMALLEST = smallest
DragonFormCore.Size = sprung(function(at: number): number
	return smallest + (1 - smallest) * smooth((at - 0.62) / 1)
end, 7.5, 0.5)

local function out(from: number, to: number, low: number): TCurve
	return sprung(function(at: number): number
		return low + (1 - low) * smooth((at - from) / (to - from))
	end, 10, 0.5)
end
-- The lengths of its tail, limbs and neck as they come out, times their own.
DragonFormCore.TailOut = out(Beats.TAIL - 0.06, 1.66, 0.5)
DragonFormCore.LimbsOut = out(Beats.BODY - 0.05, 1.72, 0.48)
DragonFormCore.NeckOut = out(Beats.NECK - 0.04, 1.86, 0.28)

-- Its wings' own clock through the change, in beats: up and open as they swell, one great stroke that lifts it, and on
-- into the beat it flies on. BEAT_SECONDS is one of those.
DragonFormCore.BEAT_SECONDS = 1.6
DragonFormCore.Phase = spline({
	{ 0.8, 0.86, 0.55 },
	{ 1.12, 1.03 },
	{ 1.34, 1.19 },
	{ 1.52, 1.35 },
	{ 1.76, 1.6 },
	{ 2.02, 1.82 },
	{ 2.4, 2.08 },
	{ 2.8, 2.335 },
	{ Beats.FREE, 2.585, 1 / DragonFormCore.BEAT_SECONDS },
})
-- The pitch of its body as it climbs (degrees up).
DragonFormCore.RiseUp =
	spline({ { Beats.WINGS, 24, 0 }, { 1.25, 26 }, { 1.5, 23 }, { 1.8, 14 }, { 2.1, 5 }, { 2.45, 0 }, { 2.9, 0, 0 } })

-- How far to either side of its middle and how far ahead of it the leap strikes.
function DragonFormCore.Strip(at: number): (number, number)
	local half = Tune.HALF_FROM + (Tune.HALF_TO - Tune.HALF_FROM) * smooth((at - 0.75) / 0.4)
	local ahead = Tune.AHEAD + (Tune.AHEAD_GROWN - Tune.AHEAD) * smooth((at - 0.88) / 0.3)
	return half, ahead
end

-- How high it may fly under a roof `room` studs over the floor (nil: none), as a share of its height in the open; and
-- whether there is room for the pass at all.
function DragonFormCore.LiftUnder(room: number?): (number, boolean)
	if not room then return 1, true end
	local height = math.clamp(room - Tune.ROOF_UNDER, Tune.LOWEST, Tune.HIGH)
	return (height - LOW) / (Tune.HIGH - LOW), room >= Tune.ROOM_LEAST
end

-- Seconds from the press to the end of a pass `range` studs long: from there it comes down on its next beat.
function DragonFormCore.PassEnd(range: number): number
	return Beats.FLAME + range / Tune.PACE
end

-- The latest the landing's blow can come, seconds from the press.
function DragonFormCore.LandsBy(range: number): number
	return DragonFormCore.PassEnd(range) + Tune.BEAT_WAIT + Tune.FORE
end

-- The way a leap from `from` (a root's place) toward the flat unit `way` really goes: that one while OPEN_LEAST studs of it are
-- open, else the nearest to it to either side that is, else the most open of them: it never becomes a dragon in a wall's face.
-- Both sides ask it of the same map.
local TURNS = table.freeze({ 20, -20, 40, -40, 60, -60, 85, -85 }) :: { number }
function DragonFormCore.WayFrom(
	sight: (origin: Vector3, direction: Vector3) -> (RaycastResult?, number),
	from: Vector3,
	way: Vector3
): Vector3
	local least = Tune.OPEN_LEAST
	local at = from + Vector3.yAxis * Tune.OPEN_UP
	local hit, distance = sight(at, way * least)
	if not hit then return way end
	local best, most = way, distance + Tune.OPEN_WORTH
	for _, turn in TURNS do
		local other = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(way)
		hit, distance = sight(at, other * least)
		if not hit then return other end
		if distance > most then
			best, most = other, distance
		end
	end
	return best
end

-- How far ahead of its chest the flame meets the floor, `since` seconds after it leaves the jaws, flying at `lift` of its
-- height: a lower dragon's reaches less far.
function DragonFormCore.FootAt(since: number, lift: number): number
	local far = Tune.FOOT_LOW + (Tune.FOOT_TO - Tune.FOOT_LOW) * math.clamp(lift, 0, 1)
	return Tune.FOOT_FROM + (far - Tune.FOOT_FROM) * smooth(since / Tune.FOOT_SECONDS)
end

-- What is sent of a dragon (Moved): angles as whole numbers, and its flags.
local YAW_SCALE = 32767 / math.pi
local PITCH_SCALE = 127 / (math.pi / 2)
local STICK_SCALE = 256 / (2 * math.pi)
DragonFormCore.Flags = table.freeze({ FIRE = 1, FLYING = 2, PUSHED = 4, HALF = 8 })

-- `angle` (radians) within half a turn of 0.
function DragonFormCore.Wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

function DragonFormCore.PackYaw(yaw: number): number
	return math.clamp(math.round(DragonFormCore.Wrap(yaw) * YAW_SCALE), -32767, 32767)
end

function DragonFormCore.UnpackYaw(packed: number): number
	return packed / YAW_SCALE
end

function DragonFormCore.PackPitch(pitch: number): number
	return math.clamp(math.round(pitch * PITCH_SCALE), -127, 127)
end

function DragonFormCore.UnpackPitch(packed: number): number
	return packed / PITCH_SCALE
end

function DragonFormCore.PackStick(yaw: number): number
	return math.round(yaw * STICK_SCALE) % 256
end

function DragonFormCore.UnpackStick(packed: number): number
	return DragonFormCore.Wrap(packed / STICK_SCALE)
end

return table.freeze(DragonFormCore)
