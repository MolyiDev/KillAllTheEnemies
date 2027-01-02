-- The Giant Hands as every side keeps them (PlanWeapons.md, tier 4's Mythic, FINAL BOSS's prize): the heart of The Core
-- floats before its holder, and each of their arms works one of his giant hands. Every shot a hand of
-- stone three times a player tall bursts out of the floor under the body aimed at, and does one of three things, by the
-- shot's count (Of):
--   Slam  it comes up fist first under them (Rise), opens, and falls forward flat on those behind (Fall);
--   Grab  its fingers come up open round them (Rise), and shut on everything between them (Shut);
--   Clap  every CLAP_EVERY-th: two bigger hands come up either side of the crowd (Rise), stand open for a
--         moment, and meet (Meet), sweeping all that stands between them to the middle; a ring runs out, hurts whoever
--         was not between them and throws them back.
-- The hands take turns, right then left, so one is still going down as the next comes up.
--
-- A shot is a plan (Plan) made once as it is fired, from its count and the ground it comes out of (Ground: the floor under
-- its aim, never past a wall, and the way there is room for it): the server finds the ground, tells every client
-- (NetworkClasses' GiantHands) and deals each of the plan's blows on its second (WeaponService/Spells/Hands, rangeHands),
-- every client draws the hand of the same plan on the same seconds (GiantHandsController), and the balance tools score it
-- (tools/lune/crowd.luau): a change here moves all three. Reaches grow by the holder's Area, shoves by Shove, and the Clap comes sooner by Charge (PassivesCore.Shape),
-- so each function taking `gun` takes the record as its holder has it shaped. No engine object at load: the headless
-- tools read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

export type TKind = "Slam" | "Grab" | "Clap"
export type TBeat = "Rise" | "Fall" | "Shut" | "Meet"
-- One blow of a plan, `At` seconds after the shot, on everything that stands within UNDER under and OVER over the floor
-- there (`Center` is on it): a circle of `Radius` round `Center`, or with `Along` a box as far as `Radius` either way along
-- `Along` and `Half` either way across it. `Share` of the gun's Damage, `Lift` studs a second up for what it kills and
-- `Toss` for what it does not, `Shove` of the gun's Knockback out of it (under 0: in toward its middle). Blows of one
-- second are one blow: a body in two of them takes one.
export type TBlow = {
	Beat: TBeat,
	At: number,
	Center: Vector3,
	Radius: number,
	Along: Vector3?,
	Half: number?,
	Share: number,
	Lift: number,
	Toss: number,
	Shove: number,
}
-- A shot: `Hands` are where each wrist comes out of the floor, which hand it is (1 right, -1 left), the flat way its
-- palm looks as it stands, and how many times the plain hand's size it is.
export type THand = { At: Vector3, Side: number, Facing: Vector3, Size: number }
-- The ring out of two hands that met, from `At` on: its front runs out from `Center` at `Speed` studs a second to `Radius`,
-- and deals `Share` to each body it comes to that the two did not meet on.
export type TRing = { At: number, Center: Vector3, Radius: number, Speed: number, Share: number }
-- `Floor` is the spot under the aim; `Ring` a Clap's.
export type TPlan = {
	Kind: TKind,
	Count: number,
	Floor: Vector3,
	Way: Vector3,
	Hands: { THand },
	Blows: { TBlow },
	Ring: TRing?,
	Gone: number,
}
-- The bodies near, as GunsCore.TBodies has them.
export type TBodies = { Count: number, X: { number }, Z: { number }, FloorY: { number }, Radius: { number } }
-- What the crosshair is on: whether the shot is not sent away from it (a boss, a crystal), which of the TBodies are it (a long
-- body's are its pieces), and the middle of the pool it stands in (a giant's).
export type TAimed = { IsKept: boolean, Mass: { number }, Pool: Vector3? }
-- What a ray meets of the map (sightCast, on the match's arena or the range's hall), and how far off: its length for nothing.
export type TCast = (from: Vector3, offset: Vector3) -> (RaycastResult?, number)

local GiantHandsCore = {}

GiantHandsCore.Tune = table.freeze({
	CLAP_EVERY = 6,
	-- The plain hand, from wrist to the longest claw's point, in studs: the model's (Models.Guns.Mythic.GiantHand).
	LENGTH = 11,
	-- How many times that each kind's is, the holder's area on top.
	SLAM_SIZE = 1.2,
	GRAB_SIZE = 1.35,
	CLAP_SIZE = 1.6,
	-- Seconds after the press. The floor cracks at once; a fist is through it at RISE.
	RISE = 0.14,
	FALL = 0.42,
	SHUT = 0.38,
	CLAP_RISE = 0.16,
	-- What stands between the two hands is swept in by them just before they meet.
	SWEEP = 0.46,
	MEET = 0.56,
	-- It is gone into the floor again by then, and no blow comes after its last.
	GONE = 1.28,
	CLAP_GONE = 1.5,
	-- A hand comes up at least this far ahead of its holder (a Clap's middle), or it fills their whole view: its blows still
	-- reach their feet.
	SLAM_NEAR = 7.2,
	GRAB_NEAR = 9.6,
	CLAP_NEAREST = 11.2,
	-- A body this near its holder (its edge), and this far to their side at most (the cosine), is one that hurts them now: no
	-- hand is sent where it would leave it standing (AimAt).
	TOUCH = 5,
	TOUCH_COS = 0.5,
	-- A body wider than this (its half) hides a hand that comes up in it: the hand comes up before it, as its shooter sees it,
	-- clear of it by its own half depth (HALF_DEEP times its size), the Clap's two clear of it either side (AimAt). What
	-- of it is over HIGH studs up is over the hand.
	WIDE = 2.5,
	HALF_DEEP = 2.5,
	HIGH = 14,
	-- GiantCore.POOL_RADIUS, and how far from its edge a hand comes up at least.
	POOL = 15,
	POOL_CLEAR = 1.5,
	-- The uppercut under the one aimed at, then the palm this far on, past them, into those behind.
	RISE_RADIUS = 6,
	RISE_SHARE = 1,
	-- It falls to its own hand's side, this far off the shot's way (the right hand to its holder's left), or its holder sees only
	-- its back go away from them.
	FALL_LEAN_DEG = 26,
	FALL_AHEAD = 6.5,
	FALL_RADIUS = 11,
	FALL_SHARE = 1,
	-- The fingers come up in a ring, and shut.
	GRAB_RADIUS = 8.5,
	GRAB_RISE_SHARE = 0.9,
	SHUT_SHARE = 1.3,
	-- The Clap: a wrist this far either side of the aim, across the way it was fired; what stands between is swept in.
	CLAP_OUT = 14,
	CLAP_HALF = 9,
	CLAP_NEAR = 4,
	CLAP_RISE_RADIUS = 5,
	CLAP_RISE_SHARE = 0.8,
	MEET_SHARE = 2.6,
	-- How much of its way to the middle the sweep takes a body (the heavy less, a boss none).
	SWEEP_SHARE = 0.75,
	-- The ring after it, and the shove it gives: RING_EDGE of it at its edge.
	RING = 22,
	RING_SPEED = 110,
	RING_SHARE = 0.8,
	RING_SHOVE = 1.6,
	RING_EDGE = 0.4,
	-- Studs a second up, for what each beat kills.
	LIFT_RISE = 46,
	LIFT_FALL = 10,
	LIFT_MEET = 30,
	-- And for what an uppercut leaves standing: a hop, down again before the next hand.
	TOSS_RISE = 20,
	-- Dealt GRACE past what is drawn, as every blow of a player's.
	GRACE = 1.5,
	UNDER = 8,
	OVER = 10,
	-- A boss takes this share of each blow: both of a shot's always find a body that big.
	BOSS_SCALE = 0.65,
})
local Tune = GiantHandsCore.Tune

local SIZES: { [TKind]: number } =
	table.freeze({ Slam = Tune.SLAM_SIZE, Grab = Tune.GRAB_SIZE, Clap = Tune.CLAP_SIZE }) :: any

-- Ground's own measures, in studs.
local GroundTune = table.freeze({
	-- The floor is looked for from this far over a point to this far under it, and with none there, back along the aim's line
	-- a step at a time.
	LOOK_UP = 1.5,
	LOOK_DOWN = 90,
	BACK_STEP = 4,
	-- A surface steeper than this (its normal's Y) is a wall: the spot is this far off it.
	WALL_Y = 0.5,
	WALL_BACK = 1.5,
	-- A hand comes up at least this far off every wall round it, where there is room.
	CLEAR = 3.5,
	-- The floor is walked in steps this long, looking ahead at CHEST height: a wall there, or a drop over DROP, is the end.
	STEP = 3.75,
	CHEST = 3,
	DROP = 6,
	WALL_GAP = 1,
	-- Half as wide as the plain hand: it does not go through a door narrower than itself.
	HALF_WIDE = 2.5,
	-- A walk this close to its whole length has room.
	SLACK = 0.5,
	-- The holder's feet under the head a shot leaves from.
	FEET_UNDER_EYE = 4.5,
})
-- How what a blow kills flies (Throw), in studs a second out of its middle; its way up is the blow's Lift.
local ThrowTune = table.freeze({
	-- A Slam's uppercut: out, and on the way its hand goes. The others' toss theirs in.
	RISE_OUT = 9,
	RISE_ON = 7,
	RISE_IN = 8,
	FALL_OUT = 30,
	-- Under the palm, this share of its reach, it breaks where it is.
	FALL_BREAKS = 0.55,
	SHUT_OUT = 12,
	RING_OUT = 38,
	RING_UP = 24,
	-- A blow's kill may be told of this long before its second and after it.
	EARLY = 0.1,
	LATE = 0.3,
})
-- The ways tried for a falling hand, in degrees back over the shot's way off its own (FALL_LEAN_DEG), and for the line between
-- two that clap, off the shot's: the first with room taken.
local FALL_TURNS = table.freeze({ 0, 35, -35, 70, -70, 110, -110, 150, -150, 180 })
local CLAP_TURNS = table.freeze({ 0, 30, -30, 60, -60, 90 })
-- What a wrist nearer the holder than a Slam comes up costs, against a stud of room.
local CLAP_FACE_COST = 4
-- What a stud the meeting place is moved off the aim costs against a stud of room.
local CLAP_MOVE_COST = 0.5
-- Two that clap stand at least this far from the middle.
local CLAP_LEAST_OUT = 2.5

-- Every how many shots the Clap comes.
function GiantHandsCore.ClapEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.CLAP_EVERY, gun)
end

-- What shot number `count` (the server's, since the gun was handed over) does, and with which hand.
function GiantHandsCore.Of(count: number, gun: TData.TGun?): (TKind, number)
	local every = GiantHandsCore.ClapEvery(gun)
	local cycle, place = (count - 1) // every, (count - 1) % every
	-- Each cycle the other hand first: with a Clap every 6th all the Slams of one cycle are one hand's.
	local side = if (cycle + place) % 2 == 0 then 1 else -1
	if place == every - 1 then return "Clap", side end
	return if place % 2 == 0 then "Slam" else "Grab", side
end

-- The least a hand of shot `count` comes up ahead of its holder, flat (a Clap: the middle of its two).
function GiantHandsCore.Nearest(count: number, gun: TData.TGun?): number
	local kind = GiantHandsCore.Of(count, gun)
	local near = if kind == "Clap" then Tune.CLAP_NEAREST elseif kind == "Grab" then Tune.GRAB_NEAR else Tune.SLAM_NEAR
	return near * PassivesCore.Area(gun)
end

-- How much of the next Clap's charge is in after shot `count`, 0 to 1.
function GiantHandsCore.Charge(count: number, gun: TData.TGun?): number
	local every = GiantHandsCore.ClapEvery(gun)
	return (count % every) / math.max(every - 1, 1)
end

local function turned(way: Vector3, degrees: number): Vector3
	if degrees == 0 then return way end
	local sin, cos = math.sin(math.rad(degrees)), math.cos(math.rad(degrees))
	return Vector3.new(way.X * cos - way.Z * sin, 0, way.X * sin + way.Z * cos)
end

-- The way a hand of side `side` falls, `turn` degrees back over the shot's way `way`.
local function fallWay(way: Vector3, side: number, turn: number): Vector3
	return turned(way, side * (turn - Tune.FALL_LEAN_DEG))
end

-- The floor under `point`, nil over nothing.
local function floorUnder(point: Vector3, cast: TCast): Vector3?
	local from = point + Vector3.yAxis * GroundTune.LOOK_UP
	local hit = cast(from, -Vector3.yAxis * (GroundTune.LOOK_UP + GroundTune.LOOK_DOWN))
	return if hit then hit.Position else nil
end

-- Walks the floor from `from` along the flat unit way `way`, up and down its stairs and slopes, `length` studs or to the
-- first wall or ledge: how far it got, and the floor there. With `half`, as something that far out to both its sides.
local function walk(from: Vector3, way: Vector3, length: number, cast: TCast, half: number?): (number, Vector3)
	local at, gone = from, 0
	local beside = if half then Vector3.new(-way.Z, 0, way.X) * half else nil
	while gone < length - 1e-3 do
		local step = math.min(GroundTune.STEP, length - gone)
		local eye = at + Vector3.yAxis * GroundTune.CHEST
		local ahead = way * (step + GroundTune.WALL_GAP)
		local wall, distance = cast(eye, ahead)
		if beside then
			local right, rightDistance = cast(eye + beside, ahead)
			local left, leftDistance = cast(eye - beside, ahead)
			wall = wall or right or left
			distance = math.min(distance, rightDistance, leftDistance)
		end
		if wall then step = math.min(distance - GroundTune.WALL_GAP, step) end
		if step <= 0 then break end
		local down = cast(eye + way * step, -Vector3.yAxis * (GroundTune.CHEST + GroundTune.DROP))
		if not down then break end
		at, gone = down.Position, gone + step
		if wall then break end
	end
	return gone, at
end

-- The spot of a shot from the head at `head` toward `aim`: the floor under the aim, or under the first wall in its way, no
-- further than `range`; over nothing, the nearest floor back along the aim's line.
local function spotOf(head: Vector3, aim: Vector3, range: number, cast: TCast): Vector3
	local offset = aim - head
	local length = offset.Magnitude
	local unit = if length > 1e-3 then offset / length else -Vector3.yAxis
	length = math.min(length, range)
	local wall, distance = cast(head, unit * length)
	local reach = length
	if wall then
		reach = distance - (if math.abs(wall.Normal.Y) < GroundTune.WALL_Y then GroundTune.WALL_BACK else 0.1)
	end
	while reach > 0 do
		local floor = floorUnder(head + unit * reach, cast)
		if floor then return floor end
		reach -= GroundTune.BACK_STEP
	end
	return floorUnder(head, cast) or head - Vector3.yAxis * GroundTune.FEET_UNDER_EYE
end

-- `floor` moved off the walls nearer than CLEAR, half way between two that are both too near.
local function cleared(floor: Vector3, way: Vector3, cast: TCast): Vector3
	local push = Vector3.zero
	for turn = 0, 270, 90 do
		local side = turned(way, turn)
		local wall, distance = cast(floor + Vector3.yAxis * GroundTune.CHEST, side * GroundTune.CLEAR)
		if wall then
			push -= side * (GroundTune.CLEAR - distance)
		end
	end
	local length = push.Magnitude
	if length < 0.1 then return floor end
	local _, at = walk(floor, push / length, length, cast)
	return at
end

-- The ground shot `count` of `gun` comes out of, fired from the head at `head` toward `aim`: the floor of its spot, the way
-- it goes (a Clap's: the one its two stand across) and the floor of its other places (a Slam's palm; a Clap's two wrists, right then left; none of a Grab), for Plan.
-- Never past a wall: where a hand has no room to fall, or two to stand, they turn.
function GiantHandsCore.Ground(
	gun: TData.TGun,
	count: number,
	head: Vector3,
	aim: Vector3,
	cast: TCast
): (Vector3, Vector3, { Vector3 })
	local spot = spotOf(head, aim, gun.Range, cast)
	local flat = Vector3.new(spot.X - head.X, 0, spot.Z - head.Z)
	if flat.Magnitude < 0.5 then flat = Vector3.new(aim.X - head.X, 0, aim.Z - head.Z) end
	local way = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
	-- Too near, it goes on down the way as far as there is floor: what its kind asks over that is AimAt's.
	local far = Vector3.new(spot.X - head.X, 0, spot.Z - head.Z).Magnitude
	local short = Tune.SLAM_NEAR * PassivesCore.Area(gun) - far
	if short > 0 then
		local _, ahead = walk(spot, way, short, cast)
		spot = ahead
	end
	local floor = cleared(spot, way, cast)
	local kind, side = GiantHandsCore.Of(count, gun)
	local area = PassivesCore.Area(gun)
	local half = GroundTune.HALF_WIDE * area
	if kind == "Grab" then return floor, way, {} end

	if kind == "Slam" then
		local ahead = Tune.FALL_AHEAD * area
		local whole = Tune.LENGTH * Tune.SLAM_SIZE * area
		local bestRoom, bestPalm = -1, floor + fallWay(way, side, 0) * ahead
		for _, turn in FALL_TURNS do
			local tried = fallWay(way, side, turn)
			local room, palm = walk(floor, tried, ahead, cast, half)
			if room >= ahead - GroundTune.SLACK then
				room += walk(palm, tried, whole - ahead, cast, half)
			end
			if room > bestRoom + GroundTune.SLACK then
				bestRoom, bestPalm = room, palm
			end
			if room >= whole - GroundTune.SLACK then break end
		end
		return floor, way, { bestPalm }
	end

	local out = Tune.CLAP_OUT * area
	local best, bestWay, bestMove, bestOut = -math.huge, way, 0, out
	for _, turn in CLAP_TURNS do
		local tried = turned(way, turn)
		local across = Vector3.new(-tried.Z, 0, tried.X)
		local right = walk(floor, across, out, cast, half)
		-- However much there is on the other side, no better than one already found.
		if (right + out) / 2 <= best then continue end
		local left = walk(floor, -across, out, cast, half)
		-- The middle moves to the side with room when the other has less than half of what there is.
		local own = math.min(out, (right + left) / 2)
		local move = if right < own then right - own elseif left < own then own - left else 0
		local worth = own - math.abs(move) * CLAP_MOVE_COST
		for _, along in { move + own, move - own } do
			local wrist = floor + across * along
			local off = Vector3.new(wrist.X - head.X, 0, wrist.Z - head.Z).Magnitude
			if off < Tune.SLAM_NEAR * area then
				worth -= CLAP_FACE_COST
			end
		end
		if worth > best + GroundTune.SLACK then
			best, bestWay, bestMove, bestOut = worth, tried, move, own
		end
		if worth >= out - GroundTune.SLACK then break end
	end
	local across = Vector3.new(-bestWay.Z, 0, bestWay.X)
	if math.abs(bestMove) > 0.1 then
		local _, moved = walk(floor, across * math.sign(bestMove), math.abs(bestMove), cast)
		floor = moved
	end
	-- Each on its own floor, as far as there is room for it from there, and they meet half way.
	local own = math.max(bestOut, CLAP_LEAST_OUT)
	local _, right = walk(floor, across, own, cast)
	local _, left = walk(floor, -across, own, cast)
	local middle = (right + left) / 2
	local off = Vector3.new(middle.X - floor.X, 0, middle.Z - floor.Z)
	if off.Magnitude > 0.1 then
		local _, moved = walk(floor, off.Unit, off.Magnitude, cast)
		floor = moved
	end
	return floor, bestWay, { right, left }
end

-- Shot `count` of `gun` out of the ground Ground found: `floor`, the flat unit way `way` and its other `spots` (nil: one flat
-- floor with room all round).
function GiantHandsCore.Plan(gun: TData.TGun?, count: number, floor: Vector3, way: Vector3, spots: { Vector3 }?): TPlan
	local kind, side = GiantHandsCore.Of(count, gun)
	local area = PassivesCore.Area(gun)
	local first = if spots then spots[1] else nil
	local second = if spots then spots[2] else nil
	if kind == "Clap" then
		-- `across` is to the holder's right.
		local across = Vector3.new(-way.Z, 0, way.X)
		local right = first or floor + across * Tune.CLAP_OUT * area
		local left = second or floor - across * Tune.CLAP_OUT * area
		-- In a nook they stand one against the other, and still reach as far as a hand is thick.
		local out = math.max(Vector3.new(right.X - left.X, 0, right.Z - left.Z).Magnitude / 2, Tune.CLAP_NEAR * area)
		local function rise(at: Vector3): TBlow
			return {
				Beat = "Rise",
				At = Tune.CLAP_RISE,
				Center = at,
				Radius = Tune.CLAP_RISE_RADIUS * area,
				Share = Tune.CLAP_RISE_SHARE,
				Lift = Tune.LIFT_RISE,
				Toss = 0,
				-- The sweep's (Swept).
				Shove = 0,
			}
		end
		local size = SIZES.Clap * area
		return {
			Kind = kind,
			Count = count,
			Floor = floor,
			Way = way,
			Hands = {
				{ At = right, Side = 1, Facing = -across, Size = size },
				{ At = left, Side = -1, Facing = across, Size = size },
			},
			Blows = {
				rise(right),
				rise(left),
				{
					Beat = "Meet",
					At = Tune.MEET,
					Center = floor,
					Radius = out,
					Along = across,
					Half = Tune.CLAP_HALF * area,
					Share = Tune.MEET_SHARE,
					Lift = Tune.LIFT_MEET,
					Toss = 0,
					-- The ring's (Ring).
					Shove = 0,
				},
			},
			Ring = {
				At = Tune.MEET,
				Center = floor,
				Radius = Tune.RING * area,
				Speed = Tune.RING_SPEED,
				Share = Tune.RING_SHARE,
			},
			Gone = Tune.CLAP_GONE,
		}
	end

	-- A Slam looks where its palm comes down.
	local facing = way
	if kind == "Slam" then
		local off = if first then Vector3.new(first.X - floor.X, 0, first.Z - floor.Z) else Vector3.zero
		facing = if off.Magnitude > 0.5 then off.Unit else fallWay(way, side, 0)
	end
	local hands = { { At = floor, Side = side, Facing = facing, Size = SIZES[kind] * area } }
	if kind == "Grab" then
		return {
			Kind = kind,
			Count = count,
			Floor = floor,
			Way = way,
			Hands = hands,
			Blows = {
				{
					Beat = "Rise",
					At = Tune.RISE,
					Center = floor,
					Radius = Tune.GRAB_RADIUS * area,
					Share = Tune.GRAB_RISE_SHARE,
					Lift = Tune.LIFT_RISE * 0.6,
					Toss = 0,
					Shove = -0.6,
				},
				{
					Beat = "Shut",
					At = Tune.SHUT,
					Center = floor,
					Radius = Tune.GRAB_RADIUS * area,
					Share = Tune.SHUT_SHARE,
					Lift = Tune.LIFT_MEET,
					Toss = 0,
					Shove = 0,
				},
			},
			Gone = Tune.GONE,
		}
	end
	return {
		Kind = kind,
		Count = count,
		Floor = floor,
		Way = way,
		Hands = hands,
		Blows = {
			{
				Beat = "Rise",
				At = Tune.RISE,
				Center = floor,
				Radius = Tune.RISE_RADIUS * area,
				Share = Tune.RISE_SHARE,
				Lift = Tune.LIFT_RISE,
				Toss = Tune.TOSS_RISE,
				Shove = 0.3,
			},
			{
				Beat = "Fall",
				At = Tune.FALL,
				Center = first or floor + facing * Tune.FALL_AHEAD * area,
				Radius = Tune.FALL_RADIUS * area,
				Share = Tune.FALL_SHARE,
				Lift = Tune.LIFT_FALL,
				Toss = 0,
				Shove = 1,
			},
		},
		Gone = Tune.GONE,
	}
end

-- Whether a body (or a long one's piece: TEnemy.AimPieces) whose foot is at (x, y, z), `bodyRadius` wide and `tall`, takes
-- `blow`, `more` studs past what it is dealt at (GRACE past what is drawn).
function GiantHandsCore.InBlow(
	blow: TBlow,
	x: number,
	y: number,
	z: number,
	bodyRadius: number,
	tall: number?,
	more: number?
): boolean
	local center = blow.Center
	if y > center.Y + Tune.OVER or y + (tall or 0) < center.Y - Tune.UNDER then return false end
	local dx, dz = x - center.X, z - center.Z
	local past = Tune.GRACE + bodyRadius + (more or 0)
	local reach = blow.Radius + past
	local along = blow.Along
	if not along then return dx * dx + dz * dz <= reach * reach end
	local far = math.abs(dx * along.X + dz * along.Z)
	local wide = math.abs(dx * along.Z - dz * along.X)
	return far <= reach and wide <= (blow.Half or 0) + past
end

-- How far from its Center `blow` can meet a body's edge: what to gather.
function GiantHandsCore.Reach(blow: TBlow): number
	local reach = blow.Radius + Tune.GRACE
	local half = blow.Half
	return if half then math.sqrt(reach * reach + (half + Tune.GRACE) ^ 2) else reach
end

-- How far along the flat unit way `way` from the head a hand of shot `count` comes up so that it stands before what is aimed
-- at and not in it, `far` studs off as it was sent: no nearer than `nearest`.
local function before(
	gun: TData.TGun,
	count: number,
	head: Vector3,
	way: Vector3,
	far: number,
	nearest: number,
	bodies: TBodies,
	aimed: TAimed
): number
	local widest = 0
	for _, index in aimed.Mass do
		widest = math.max(widest, bodies.Radius[index])
	end
	if widest <= Tune.WIDE then return far end
	local kind = GiantHandsCore.Of(count, gun)
	local area = PassivesCore.Area(gun)
	local deep = Tune.HALF_DEEP * SIZES[kind] * area
	local out = if kind == "Clap" then Tune.CLAP_OUT * area else 0
	local feetY = head.Y - GroundTune.FEET_UNDER_EYE
	local pool = aimed.Pool

	local function isIn(along: number, side: number): boolean
		local x, z = head.X + way.X * along - way.Z * side, head.Z + way.Z * along + way.X * side
		for _, index in aimed.Mass do
			if bodies.FloorY[index] - feetY > Tune.HIGH then continue end
			local dx, dz, reach = bodies.X[index] - x, bodies.Z[index] - z, bodies.Radius[index] + deep
			if dx * dx + dz * dz < reach * reach then return true end
		end
		if not pool then return false end
		local dx, dz, reach = pool.X - x, pool.Z - z, Tune.POOL + Tune.POOL_CLEAR
		return dx * dx + dz * dz < reach * reach
	end

	while far > nearest and (isIn(far, out) or (out > 0 and isIn(far, -out))) do
		far -= 0.5
	end
	return math.max(far, nearest)
end

-- Where shot `count` is sent from the head at `head`, the crosshair at `aim` and the smart aim's best spot `spot` (nil: none):
-- the spot, but before a wide body the crosshair is on (`aimed`, nil for nothing), and unless a hand there would leave a
-- body of `bodies` standing that is at its holder's feet (TOUCH) and before them (TOUCH_COS): then straight ahead along
-- the crosshair, as near as a hand comes up, which takes in every one of those. The point is what the server is sent, so
-- it finds the same ground its shooter draws on.
function GiantHandsCore.AimAt(
	gun: TData.TGun,
	count: number,
	head: Vector3,
	aim: Vector3,
	spot: Vector3?,
	bodies: TBodies,
	aimed: TAimed?
): Vector3
	local to = spot or aim
	local ahead = Vector3.new(aim.X - head.X, 0, aim.Z - head.Z)
	local way = Vector3.new(to.X - head.X, 0, to.Z - head.Z)
	local far = way.Magnitude
	if ahead.Magnitude < 1e-3 or far < 1e-3 then return to end
	ahead = ahead.Unit
	way = way.Unit
	local nearest = GiantHandsCore.Nearest(count, gun)
	-- Out of a giant's pool before all: there as near as any hand comes up.
	if aimed and aimed.Pool then nearest = math.min(nearest, Tune.SLAM_NEAR * PassivesCore.Area(gun)) end
	local stands = math.max(far, nearest)
	if aimed then stands = before(gun, count, head, way, stands, nearest, bodies, aimed) end
	if stands ~= far then
		far = stands
		to = Vector3.new(head.X + way.X * far, to.Y, head.Z + way.Z * far)
	end
	if aimed and aimed.IsKept then return to end

	local feetY = head.Y - GroundTune.FEET_UNDER_EYE
	local plan = nil
	for index = 1, bodies.Count do
		local dx, dz, radius = bodies.X[index] - head.X, bodies.Z[index] - head.Z, bodies.Radius[index]
		local off = math.sqrt(dx * dx + dz * dz)
		if off > Tune.TOUCH + radius or dx * ahead.X + dz * ahead.Z < off * Tune.TOUCH_COS then continue end
		if math.abs(bodies.FloorY[index] - feetY) > Tune.TOUCH then continue end
		if not plan then
			local floor = Vector3.new(head.X, feetY, head.Z) + way * math.max(far, nearest)
			plan = GiantHandsCore.Plan(gun, count, floor, way)
		end
		local isTaken = false
		for _, blow in plan.Blows do
			if not GiantHandsCore.InBlow(blow, bodies.X[index], feetY, bodies.Z[index], radius) then continue end
			isTaken = true
			break
		end
		if isTaken then continue end
		return Vector3.new(head.X + ahead.X * nearest, to.Y, head.Z + ahead.Z * nearest)
	end
	return to
end

-- The studs the two hands sweep a body at (x, z) in by as they close, along which way: nil out from between them, or for
-- a plan with no Clap.
function GiantHandsCore.Swept(plan: TPlan, x: number, y: number, z: number, bodyRadius: number): (Vector3?, number)
	if plan.Kind ~= "Clap" then return nil, 0 end
	local meet = plan.Blows[#plan.Blows]
	if not GiantHandsCore.InBlow(meet, x, y, z, bodyRadius) then return nil, 0 end
	local along = meet.Along :: Vector3
	local off = (x - meet.Center.X) * along.X + (z - meet.Center.Z) * along.Z
	return if off > 0 then -along else along, math.abs(off) * Tune.SWEEP_SHARE
end

-- How far the front of `ring` has run `age` seconds after the shot: under 0 before it is out.
function GiantHandsCore.RingFront(ring: TRing, age: number): number
	return math.min((age - ring.At) * ring.Speed, ring.Radius)
end

-- Whether a front `front` studs out has come to a body (or a long one's piece) as InBlow takes one.
function GiantHandsCore.InRing(
	ring: TRing,
	front: number,
	x: number,
	y: number,
	z: number,
	bodyRadius: number,
	tall: number?
): boolean
	local center = ring.Center
	if y > center.Y + Tune.OVER or y + (tall or 0) < center.Y - Tune.UNDER then return false end
	local dx, dz = x - center.X, z - center.Z
	local reach = front + Tune.GRACE + bodyRadius
	return dx * dx + dz * dz <= reach * reach
end

-- The studs `ring` shoves a body `distance` off its middle.
function GiantHandsCore.RingShove(ring: TRing, gun: TData.TGun?, distance: number): number
	local knockback = if gun then gun.Knockback or 0 else 0
	return knockback * Tune.RING_SHOVE * (1 - (1 - Tune.RING_EDGE) * math.min(distance / ring.Radius, 1))
end

-- What a body the plan killed, `age` seconds after its shot with its feet at `feet`, does: the studs a second it is thrown at,
-- and whether it breaks into its bricks where it is instead (shut in a fist, clapped, or flat under the palm). nil when
-- no blow of this plan was there then.
function GiantHandsCore.Throw(plan: TPlan, age: number, feet: Vector3): (Vector3?, boolean)
	for index = #plan.Blows, 1, -1 do
		local blow = plan.Blows[index]
		if age < blow.At - ThrowTune.EARLY or age > blow.At + ThrowTune.LATE then continue end
		if not GiantHandsCore.InBlow(blow, feet.X, feet.Y, feet.Z, 1, 0, 3) then continue end
		local out = Vector3.new(feet.X - blow.Center.X, 0, feet.Z - blow.Center.Z)
		local distance = out.Magnitude
		out = if distance > 0.3 then out / distance else plan.Way
		-- Whoever stands nearest its middle goes highest, and no two alike: thrown at one speed they hung in the air in a row.
		local near = 1.2 - 0.5 * math.min(distance / blow.Radius, 1)
		local own = math.noise(feet.X * 1.37, feet.Z * 1.37, plan.Count * 0.71)
		local up = Vector3.yAxis * blow.Lift * near * (1 + math.clamp(own, -0.5, 0.5) * 0.6)
		if blow.Beat == "Rise" then
			-- An uppercut: up, and on the way the hand goes; the Clap's toss theirs in between them.
			if plan.Kind == "Slam" then
				return up + out * ThrowTune.RISE_OUT + plan.Hands[1].Facing * ThrowTune.RISE_ON, false
			end
			return up - out * ThrowTune.RISE_IN, false
		elseif blow.Beat == "Fall" then
			return up + out * ThrowTune.FALL_OUT, distance < blow.Radius * ThrowTune.FALL_BREAKS
		end
		return up + out * ThrowTune.SHUT_OUT, true
	end
	local ring = plan.Ring
	if not ring or age < ring.At then return nil, false end
	if age > ring.At + ring.Radius / ring.Speed + ThrowTune.LATE then return nil, false end
	if not GiantHandsCore.InRing(ring, ring.Radius, feet.X, feet.Y, feet.Z, 1) then return nil, false end
	local out = Vector3.new(feet.X - ring.Center.X, 0, feet.Z - ring.Center.Z)
	local way = if out.Magnitude > 0.3 then out.Unit else plan.Way
	return way * ThrowTune.RING_OUT + Vector3.yAxis * ThrowTune.RING_UP, false
end

return GiantHandsCore
