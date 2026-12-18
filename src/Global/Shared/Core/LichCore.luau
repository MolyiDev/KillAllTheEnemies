-- The Lich's numbers both sides agree on (PlanAbilities.md, Lich): the Doom passive's mark, Corpse Lance's volley,
-- the Grasp of the Grave's hand and Doomsday's guards and ray. AbilityService's kinds deal by them and
-- AbilityController's draw by them, so what is drawn is what is dealt. Lengths written "at the size drawn" are the
-- models' own studs (Assets/models/Abilities) and are multiplied by the size the game stands them at.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local LichCore = {}

LichCore.Doom = table.freeze({
	-- The mark is looked for this often (game seconds) among the bodies within REACH of its Lich. It stays on the
	-- body it is on until that one dies or is KEEP times the reach away, or another is STEAL times as tough: a mark
	-- that flicks between two bodies is no mark.
	EVERY = 0.3,
	REACH = 45,
	KEEP = 1.3,
	STEAL = 1.25,
	-- The curse held on the marked body (DebuffsCore's stacks, each CURSE_PER_STACK more from every blow), a boss's
	-- smaller, for HOLD seconds past the last look.
	STACKS = 6,
	BOSS_STACKS = 3,
	HOLD = 1,
	-- The marked body dies into PILES piles of bones (GRASPED_PILES when a Grasp of the Grave killed it), PILE_APART
	-- studs apart, each lying PILE_SECONDS.
	PILES = 1,
	GRASPED_PILES = 2,
	PILE_APART = 3,
	PILE_SECONDS = 14,
})

LichCore.Lance = table.freeze({
	-- Spikes a cast at the most; what a pile of bones the Grasp left and one a guard fell into are worth.
	MOST = 24,
	PILE_SPIKES = 2,
	GUARD_PILE_SPIKES = 6,
	-- The Lich's own, every cast, piles or none (PlanAbilities.md, Lich: what keeps it safe and pays from the first
	-- wave). A ring of bone bursts out of the floor round its feet RING_AT seconds after the cast and rolls out at
	-- RING_SPEED studs a second to TAbility.BlastRadius, a spike driven up under each of the TAbility.Blows nearest
	-- bodies in it as the ring reaches them (RingDelay). Each takes TAbility.Damage, is thrown up at RING_TOSS and
	-- shoved RING_SHOVE studs out from where the Lich stood, then staggers for RING_HOLD seconds: no swing, walking at
	-- RING_SLOW of its speed (the time it buys is the ring's worth early, Balance.md 15; Corpse Lance's description says
	-- the seconds). A boss only takes the blow. A body is in it when its feet are within RING_HEIGHT of the Lich's and
	-- its near side within the reach.
	RING_AT = 0.1,
	RING_SPEED = 60,
	RING_TOSS = 26,
	RING_SHOVE = 7,
	RING_HOLD = 2,
	RING_SLOW = 0.1,
	RING_HEIGHT = 8,
	-- And OWN spikes out of the floor round its feet, OWN_OUT studs off and OWN_FAN_DEG apart about the way it faces,
	-- fly with the piles' (theirs on top, never in place of these).
	OWN = 5,
	OWN_OUT = 4.5,
	OWN_FAN_DEG = 42,
	-- A spike stands out of the floor RISE seconds before the first flies; they fly STAGGER apart, the nearest to
	-- their Lich first. Each goes up from where it hangs and dives onto its body's feet, through it into the floor:
	-- its way is the flat distance and CLIMB studs more (the way up and down), at SPEED studs a second (never in the
	-- air under FLIGHT_LEAST or over FLIGHT_MOST seconds).
	RISE = 0.42,
	STAGGER = 0.045,
	SPEED = 120,
	CLIMB = 12,
	FLIGHT_LEAST = 0.3,
	FLIGHT_MOST = 0.85,
	-- A spike whose body is gone as it lands takes the nearest living one within this of where that stood.
	RETARGET = 9,
	-- What a spike kills is thrown on along its flight: the blast behind it this far, this big.
	THROW_BACK = 3,
	THROW_RADIUS = 7,
})

LichCore.Grasp = table.freeze({
	-- TAbility.Radius of a hand at the size drawn: the hand is Radius / HAND_RADIUS times that.
	HAND_RADIUS = 7,
	-- It claws out of the floor FROM studs ahead of its Lich (times its size) over BURST seconds, then slides on,
	-- from START of TAbility.Speed up to all of it over RAMP seconds, for TRAVEL_LEAST seconds or more
	-- (TAbility.Duration at the most), steering as it goes at most TURN_DEG a second: it never stands to turn. What is
	-- nearer than its palm lands it ploughs on past and comes back round onto in an arc. It may topple as soon as its
	-- palm is lined up: it slides on all through its fall, so it is always seen to travel.
	FROM = 5,
	BURST = 0.55,
	START = 0.35,
	RAMP = 0.4,
	TURN_DEG = 250,
	TRAVEL_LEAST = 0,
	-- What its forearm ploughs through takes PLOUGH of TAbility.Damage once, within PLOUGH_REACH of its hole (times
	-- its size), and is shoved SHOVE studs off its way to the side it stood on.
	PLOUGH = 0.3,
	PLOUGH_REACH = 3.4,
	SHOVE = 8,
	-- Its target is looked for this often, weighed by how many bodies it would hit and how soon it could be over
	-- them (LATE: a crowd a second further off counts this share less); it slams once its palm would land within
	-- NEAR of it (times its size), or within OVER of it as it starts to pass it by.
	LOOK = 0.15,
	LATE = 0.35,
	NEAR = 1.5,
	OVER = 0.5,
	-- The palm lands PALM_AHEAD of the elbow's hole at the size drawn (lichRigs' Smash pose). The slam is one motion
	-- with the slide: it topples over FALL seconds while it slides on, its way held, at its full speed for the first
	-- FALL_HOLD of that and slowing to FALL_END of it as the palm lands (LichCore.GraspSlid).
	PALM_AHEAD = 14,
	-- With what it was sent at behind it or inside its reach, it veers off until it is its reach and ROOM of its
	-- tightest turn's width away, then comes round.
	ROOM = 0.9,
	FALL = 0.6,
	FALL_HOLD = 0.6,
	FALL_END = 0.25,
	-- Dealt GRACE past the palm's reach, to bodies whose feet are within HEIGHT of its floor; survivors are thrown up
	-- at TOSS studs a second.
	GRACE = 1.5,
	HEIGHT = 9,
	TOSS = 34,
	-- It lies LIE seconds where it fell, then sinks over SINK.
	LIE = 0.5,
	SINK = 0.7,
	-- What it kills leaves a pile of bones, PILES_MOST a slam, each standing PILE_SECONDS.
	PILES_MOST = 8,
	PILE_SECONDS = 14,
	-- The floor is broken along its way every this many studs (times its size).
	CRACK_EVERY = 2.4,
})

-- Doomsday's blows, by their number on the wire. Lengths at the size drawn, in the guard's own frame (ahead of it,
-- to its left): a swing rakes a band HALF_WIDE either side of its middle and HALF_DEEP either side of AHEAD; a slam
-- lands a fist RADIUS round a point AHEAD of it and SIDE to each side. IMPACT and CHAIN are the clip's beats (the
-- blow lands; the next may start), LENGTH its whole time.
export type TBlow = {
	Clip: string,
	Impact: number,
	Chain: number,
	Length: number,
	Ahead: number,
	HalfWide: number?,
	HalfDeep: number?,
	Side: number?,
	Radius: number?,
	-- The share of TAbility.GuardDamage it deals, how far it shoves the survivors along its rake (studs; negative to
	-- the right) and how hard it throws them up.
	Share: number,
	Shove: number,
	Toss: number,
}

local swingLeft: TBlow = table.freeze({
	Clip = "SwingLeft",
	Impact = 0.9,
	Chain = 1.35,
	Length = 2,
	Ahead = 10.4,
	HalfWide = 8,
	HalfDeep = 3.4,
	Share = 1,
	Shove = -7,
	Toss = 0,
})
local swingRight: TBlow = table.freeze({
	Clip = "SwingRight",
	Impact = 0.9,
	Chain = 1.35,
	Length = 2,
	Ahead = 10.4,
	HalfWide = 8,
	HalfDeep = 3.4,
	Share = 1,
	Shove = 7,
	Toss = 0,
})
local slam: TBlow = table.freeze({
	Clip = "Slam",
	Impact = 70 / 60,
	Chain = 2,
	Length = 2.55,
	Ahead = 11,
	Side = 5.2,
	Radius = 4.8,
	Share = 1.6,
	Shove = 0,
	Toss = 30,
})

LichCore.BLOWS = table.freeze({ swingLeft, swingRight, slam })

LichCore.SWING_LEFT = 1
LichCore.SWING_RIGHT = 2
LichCore.SLAM = 3

-- When the first guard claws out of the floor, and how far into its Rise a guard is free: past the roar, before the
-- clip's Chain (Animations.md 37), so it sets off as its body settles instead of standing there.
local RISE_AT, RISE_GO = 0.5, 1.5

LichCore.Doomsday = table.freeze({
	-- Two guards a Lich, GUARDS_MOST standing in the place at once (a later Lich gets what is left), each SIZE times
	-- the model, rising POST studs from its Lich to the left and to the right of the way the Lich faced as they cast
	-- (never ahead where the ray goes), and staying there while they rise. RISE_GO into its rise each hunts on its own
	-- (LichCore.GuardGoes).
	GUARDS = 2,
	GUARDS_MOST = 4,
	SIZE = 1,
	POST = 18,
	-- The clouds come over at once; the first guard claws out RISE_AT seconds in and the others RISE_STAGGER apart,
	-- each RISE seconds coming up (the clip's).
	RISE_AT = RISE_AT,
	RISE_STAGGER = 0.16,
	RISE = 1.9,
	RISE_GO = RISE_GO,
	-- The ray: charged from the cast in a ball BALL_AHEAD studs before the Lich and RAY_UP over their feet, and fired
	-- RAY_AT seconds in along the Lich's aim then (its client says where: RAY_LATE later the server fires it the way
	-- the body faces). It burns RAY_SECONDS from its Lich's feet, level, RAY_LENGTH at the most and stopped by the first
	-- wall, and its Lich steers it (their client says where they aim): its near part turns onto the aim like a heavy
	-- thing, gathering speed and slowing onto it (LichCore.RaySteer: RAY_STEER_EASE, at most RAY_STEER_DEG a second),
	-- and its far part, from RAY_SPLIT of its length, follows the near one's way RAY_BEND of the way a second, so it
	-- bends as it is steered (LichCore.RayPoint). Everything it crosses is dealt once, from RAY_FROM out, within
	-- RAY_HEIGHT of the Lich's floor and RAY_GRACE past its sides, until the last RAY_COLLAPSE of it.
	RAY_AT = 2.5,
	RAY_LATE = 0.35,
	RAY_FROM = 2,
	RAY_UP = 4,
	BALL_AHEAD = 4.5,
	RAY_LENGTH = 300,
	RAY_SECONDS = 3.2,
	RAY_COLLAPSE = 0.32,
	RAY_STEER_DEG = 40,
	RAY_STEER_EASE = 6,
	RAY_SPLIT = 0.35,
	RAY_BEND = 3,
	RAY_HEIGHT = 12,
	RAY_GRACE = 1,
	-- The first guard hunts and strikes from GUARD_AT seconds in (how they hunt is the server kind's; the ultimate's
	-- time runs from then), starting each blow REST seconds after the last one's Chain. A guard deals GRACE past each
	-- blow's reach (studs), to bodies within HEIGHT of its floor. A Doomed body counts DOOMED_WEIGHT bodies as it picks.
	GUARD_AT = RISE_AT + RISE_GO,
	REST = 0.2,
	GRACE = 1.2,
	HEIGHT = 10,
	DOOMED_WEIGHT = 3,
	-- Its time over, the guards die one after another, the left one first, each as LichCore.GuardEnd has it: each
	-- once the blow in hand is done (its Chain), and the next no sooner than END_STAGGER after the one before it, so
	-- their death sounds do not land on each other. Until its own turn a guard hunts and strikes on. The meter waits
	-- for the last.
	END_STAGGER = 1,
	-- A guard's pile stands this long.
	PILE_SECONDS = 16,
})

-- The guard's clips as uploaded (Assets/models/Abilities/GiantSkeleton/pixel/fbx/ids.json, by group 34796361, the
-- game's own: an animation plays only in games its owner owns), for the painted rig's 37 bones. A clip at 0 is not
-- played: the cut rig has no Collapse (it falls by its Death).
LichCore.GUARD_CLIPS = table.freeze({
	Idle = 100056304695753,
	SwingLeft = 72496989745090,
	SwingRight = 126171593455574,
	Slam = 88431236394183,
	Rise = 119276101911828,
	Collapse = 0,
	DeathLeft = 117197035435628,
	DeathRight = 72264346199773,
	Hit = 70497659806255,
	HitLeft = 107132851798078,
	HitRight = 139550962137173,
}) :: { [string]: number }

-- How a guard ends, in its clip's own seconds (Assets/models/Abilities/GiantSkeleton/anim/clips.json): the clip that
-- falls on its left and its mirror (one name twice when it has one way to fall), LENGTH its whole time, DOWN when its
-- bones are a pile, and where that pile lies from where the guard floated (studs ahead and to its left at the size
-- drawn, for the clip that falls on its left).
export type TGuardEnd = {
	Left: string,
	Right: string,
	Length: number,
	Down: number,
	PileAhead: number,
	PileLeft: number,
}

local death: TGuardEnd = table.freeze({
	Left = "DeathLeft",
	Right = "DeathRight",
	Length = 6.4,
	Down = 313 / 60,
	PileAhead = 5.7,
	PileLeft = 3.4,
})
-- The first end, a shudder and a straight drop: what plays until the Death's clips are uploaded.
local collapse: TGuardEnd = table.freeze({
	Left = "Collapse",
	Right = "Collapse",
	Length = 1.8,
	Down = 1.1,
	PileAhead = 0,
	PileLeft = 0,
})
local guardEnd = if LichCore.GUARD_CLIPS.DeathLeft ~= 0 and LichCore.GUARD_CLIPS.DeathRight ~= 0
	then death
	else collapse

function LichCore.GuardEnd(): TGuardEnd
	return guardEnd
end

-- Whether guard `index` falls on its left (the other on its right: two guards never fall as one).
function LichCore.GuardFallsLeft(index: number): boolean
	return index % 2 == 1
end

-- The latest guard `index` can start to die, in seconds after its Doomsday's end: each before it, and it, starting a
-- slam on its last moment (a client that never heard of a death lets the guard go by then).
local longestChain = 0
for _, blow in LichCore.BLOWS do
	longestChain = math.max(longestChain, blow.Chain)
end

function LichCore.GuardDiesBy(index: number): number
	return index * longestChain + (index - 1) * LichCore.Doomsday.END_STAGGER
end

-- Where guard `index`'s bones lie, having floated at `at` facing the flat unit `way`.
function LichCore.GuardPile(index: number, at: Vector3, way: Vector3): Vector3
	local left = Vector3.new(way.Z, 0, -way.X)
	local across = if LichCore.GuardFallsLeft(index) then guardEnd.PileLeft else -guardEnd.PileLeft
	return at + (way * guardEnd.PileAhead + left * across) * LichCore.Doomsday.SIZE
end

-- How much of its whole fall's slide a Grasp has slid `share` (0 to 1) of the way through its fall: at its speed
-- then slowing.
function LichCore.GraspFallShare(share: number): number
	local Grasp = LichCore.Grasp
	local hold, last = Grasp.FALL_HOLD, Grasp.FALL_END
	local function slid(u: number): number
		local done = math.min(u, hold)
		if u > hold then
			local past = u - hold
			done += past - (1 - last) * past * past / (2 * (1 - hold))
		end
		return done
	end
	return slid(math.clamp(share, 0, 1)) / slid(1)
end

-- How far a Grasp sliding at `speed` as it starts to topple slides on through its fall.
local function fallSlide(speed: number): number
	local Grasp = LichCore.Grasp
	local hold, last = Grasp.FALL_HOLD, Grasp.FALL_END
	return speed * Grasp.FALL * (hold + (1 - hold) * (1 + last) / 2)
end

-- How far past its pose's reach a Grasp's palm lands from a hand sliding at `speed`: it slides on as it topples.
function LichCore.GraspGlide(speed: number): number
	return fallSlide(speed)
end

-- How much of its speed a Grasp slides at `slid` seconds after it starts to slide.
function LichCore.GraspPace(slid: number): number
	local Grasp = LichCore.Grasp
	local share = math.clamp(slid / Grasp.RAMP, 0, 1)
	return Grasp.START + (1 - Grasp.START) * share * share * (3 - 2 * share)
end

-- One step of a sliding Grasp: its hole at `at` facing the flat unit `way`, sent at `prey` (nil: straight on), going
-- `step` studs and turning at most `most` radians, its palm landing `reach` ahead of the hole. It never stands to turn:
-- with its prey before it and past its palm's reach, it takes the circle whose palm passes over it (going round a
-- circle, the hole and the palm go round one middle), turning hard where that is tighter than it can turn; with its
-- prey behind it or inside its reach, it veers off it until it has ROOM to come round, then turns hard onto it.
-- Returns the hole and the way after the step.
function LichCore.GraspSteer(at: Vector3, way: Vector3, prey: Vector3?, reach: number, step: number, most: number)
	if not prey or step <= 0 or most <= 0 then return at + way * step, way end
	local Grasp = LichCore.Grasp
	local side = Vector3.new(-way.Z, 0, way.X)
	local toPrey = Vector3.new(prey.X - at.X, 0, prey.Z - at.Z)
	local along, across = toPrey:Dot(way), toPrey:Dot(side)
	local sign = if across >= 0 then 1 else -1
	-- Off the circle's middle, `radius` to the prey's side, the prey is on the palm's circle when its distance squared
	-- is radius squared plus reach squared.
	local spare = toPrey:Dot(toPrey) - reach * reach
	local tightest = step / most
	local turn: number
	if along > 0 and spare > 0 then
		local radius = if math.abs(across) < 1e-4 then math.huge else spare / (2 * math.abs(across))
		turn = if radius >= tightest then sign * step / radius else sign * most
	else
		local isRoom = toPrey.Magnitude >= reach + tightest * Grasp.ROOM
		turn = if isRoom then sign * most else -sign * most
	end
	-- `side` is the way turned a quarter toward +X from +Z: a positive turn goes that way.
	local cos, sin = math.cos(turn), math.sin(turn)
	local turned = (way * cos + side * sin).Unit
	return at + turned * step, turned
end

-- How far a Grasp's palm (`reach` ahead of its hole at `at`, facing `way`) would land from `prey`, flat.
function LichCore.GraspOff(at: Vector3, way: Vector3, prey: Vector3, reach: number): number
	return Vector3.new(at.X + way.X * reach - prey.X, 0, at.Z + way.Z * reach - prey.Z).Magnitude
end

-- Whether a Grasp `size` times the model with a reach of `radius` comes down now: its palm within NEAR of its prey,
-- or within OVER of its reach and passing it by (`off` from it now, `lastOff` a step ago).
function LichCore.GraspIsOver(off: number, lastOff: number, size: number, radius: number): boolean
	local Grasp = LichCore.Grasp
	return off <= Grasp.NEAR * size or (off <= Grasp.OVER * radius and off > lastOff)
end

-- How many seconds a Grasp sliding from `at` facing `way` (palm `reach` ahead, `speed` studs and `turnDeg` degrees a
-- second) takes to come down on `prey`, looked at for `seconds` at most in steps of `dt`; nil if it cannot by then.
function LichCore.GraspReach(
	at: Vector3,
	way: Vector3,
	prey: Vector3,
	reach: number,
	speed: number,
	turnDeg: number,
	size: number,
	radius: number,
	seconds: number,
	dt: number
): number?
	local most = math.rad(turnDeg) * dt
	local lastOff = LichCore.GraspOff(at, way, prey, reach)
	local time = 0
	while time < seconds do
		at, way = LichCore.GraspSteer(at, way, prey, reach, speed * dt, most)
		time += dt
		local off = LichCore.GraspOff(at, way, prey, reach)
		if LichCore.GraspIsOver(off, lastOff, size, radius) then return time end
		lastOff = off
	end
	return nil
end

-- The flat unit `way` turned onto the flat unit `want`, at most `most` radians.
function LichCore.TurnFlat(way: Vector3, want: Vector3, most: number): Vector3
	local angle = math.atan2(way.Z * want.X - way.X * want.Z, way.X * want.X + way.Z * want.Z)
	local turn = math.clamp(angle, -most, most)
	local cos, sin = math.cos(turn), math.sin(turn)
	return Vector3.new(way.X * cos + way.Z * sin, 0, -way.X * sin + way.Z * cos)
end

-- A steered ray's near way `way`, turning `spin` radians a second, turned toward the flat unit `want` over `dt`, and
-- its turning speed now. The speed follows what the aim asks at RAY_STEER_EASE a second, and the aim asks for its
-- angle off at a quarter of that rate (critically damped: it gathers speed, slows onto the aim and never swings past
-- it), at most RAY_STEER_DEG a second, so a sweep never starts, stops or turns back in a frame.
function LichCore.RaySteer(way: Vector3, spin: number, want: Vector3, dt: number): (Vector3, number)
	local Doomsday = LichCore.Doomsday
	local off = math.atan2(way.Z * want.X - way.X * want.Z, way.X * want.X + way.Z * want.Z)
	local most = math.rad(Doomsday.RAY_STEER_DEG)
	local ease = Doomsday.RAY_STEER_EASE
	local asked = math.clamp(off * ease / 4, -most, most)
	local turning = spin + (asked - spin) * (1 - math.exp(-ease * dt))
	local turn = turning * dt
	if turn * off > 0 and math.abs(turn) > math.abs(off) then turn = off end
	local cos, sin = math.cos(turn), math.sin(turn)
	return Vector3.new(way.X * cos + way.Z * sin, 0, -way.X * sin + way.Z * cos), turning
end

-- A point `t` (0 to 1) of the way down a bent ray from `from`: its near part `near` studs along the flat unit `way`,
-- then its far part `far` studs bending onto the flat unit `farWay` (a curve through those two legs' corners).
function LichCore.RayPoint(from: Vector3, way: Vector3, farWay: Vector3, near: number, far: number, t: number): Vector3
	local corner = from + way * near
	local finish = corner + farWay * far
	local u = 1 - t
	return from * (u * u) + corner * (2 * u * t) + finish * (t * t)
end

-- How many times its model a Grasp's hand is drawn for `ability`.
function LichCore.HandSize(ability: TData.TAbility): number
	return ability.Radius / LichCore.Grasp.HAND_RADIUS
end

-- When spike `index` of a volley (1 the first) leaves, in seconds after the cast.
function LichCore.LanceLeaves(index: number): number
	local Lance = LichCore.Lance
	return Lance.RISE + (index - 1) * Lance.STAGGER
end

-- When the ring's spike under a body `distance` studs from where its Lich stood bursts up, in seconds after the cast.
function LichCore.RingDelay(distance: number): number
	local Lance = LichCore.Lance
	return Lance.RING_AT + distance / Lance.RING_SPEED
end

-- How long a spike is in the air over `distance` studs.
function LichCore.LanceFlight(distance: number): number
	local Lance = LichCore.Lance
	return math.clamp((distance + Lance.CLIMB) / Lance.SPEED, Lance.FLIGHT_LEAST, Lance.FLIGHT_MOST)
end

-- The flat unit way guard `index` (1 left, 2 right) stands from its Lich, who cast facing the flat unit `way`.
function LichCore.PostWay(index: number, way: Vector3): Vector3
	local right = Vector3.new(-way.Z, 0, way.X)
	return if index % 2 == 1 then -right else right
end

-- When guard `index` starts to rise, in seconds after the cast.
function LichCore.GuardRises(index: number): number
	local Doomsday = LichCore.Doomsday
	return Doomsday.RISE_AT + (index - 1) * Doomsday.RISE_STAGGER
end

-- When guard `index` is free to hunt and strike, in seconds after the cast.
function LichCore.GuardGoes(index: number): number
	return LichCore.GuardRises(index) + LichCore.Doomsday.RISE_GO
end

-- Whether a body `radius` wide standing (`dx`, `dz`) from a guard facing the flat unit (`wayX`, `wayZ`) is under
-- `blow` as a guard `size` times the model deals it, `grace` studs past what is drawn.
function LichCore.IsUnderBlow(
	blow: TBlow,
	size: number,
	dx: number,
	dz: number,
	radius: number,
	wayX: number,
	wayZ: number,
	grace: number
): boolean
	local ahead = dx * wayX + dz * wayZ
	local across = dz * wayX - dx * wayZ
	local pad = radius + grace
	local halfWide, halfDeep = blow.HalfWide, blow.HalfDeep
	if halfWide and halfDeep then
		return math.abs(ahead - blow.Ahead * size) <= halfDeep * size + pad
			and math.abs(across) <= halfWide * size + pad
	end

	local reach = (blow.Radius or 0) * size + pad
	local toAhead = ahead - blow.Ahead * size
	local toSide = math.abs(across) - (blow.Side or 0) * size
	return toAhead * toAhead + toSide * toSide <= reach * reach
end

-- Whether a body `radius` wide standing (`dx`, `dz`) from where a ray starts is in it: along the flat unit (`wayX`,
-- `wayZ`) from `from` to `to` studs, `halfWidth` either side, `grace` past both.
function LichCore.IsInRay(
	dx: number,
	dz: number,
	radius: number,
	wayX: number,
	wayZ: number,
	from: number,
	to: number,
	halfWidth: number,
	grace: number
): boolean
	local ahead = dx * wayX + dz * wayZ
	local across = dz * wayX - dx * wayZ
	local pad = radius + grace
	return ahead >= from - pad and ahead <= to + pad and math.abs(across) <= halfWidth + pad
end

return LichCore
