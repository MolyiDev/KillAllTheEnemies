-- The Dice Cup's throws as every side keeps them (PlanWeapons.md, the tier 2 Mythic): the dice's faces, their tosses and
-- rolls over the floor, where each blows by its face, and the dice that fuse into a giant (a pair, or three of a kind).
-- A throw is worked out from the head, the aim, its count (every LUCKY_EVERY-th lucky, every MEGA_EVERY-th three dice)
-- and its seed (the count and the thrower's id, which every side knows), traced with each side's own cast, so the
-- server deals it (WeaponService/Spells/Dice, RangeService), every client draws it (DiceController, diceFx) and the
-- balance tools score it (tools/lune/crowd.luau, guns.luau) alike. No engine object at load: the headless tools read it.
-- The blows' reaches and the lucky and mega counts follow the thrower's passives (PassivesCore: Area, Charge), so each
-- function taking `gun` takes the record as the thrower has it shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local DiceCore = {}

DiceCore.Tune = table.freeze({
	-- The dice leave the mouth this long after the shot (diceMotion's slam): every side starts the toss then.
	RELEASE = 0.22,
	-- Where each die stops: the aim's flat distance from the head, held between these (and the gun's Range), and off
	-- the aim line this far to one side (one die each side) and this far along, by the seed.
	MIN_REACH = 9,
	SPREAD_MIN = 1.1,
	SPREAD_MAX = 2.4,
	ALONG = 1.5,
	-- Each lands this far short of its stop and rolls the rest (never landing nearer the head than LAND_MIN).
	ROLL = 8,
	LAND_MIN = 3.5,
	-- The toss: in the air TOSS_HANG and its flat way at TOSS_SPEED studs a second.
	TOSS_HANG = 0.06,
	TOSS_SPEED = 75,
	-- A full roll takes this long, slowing to a stop; a shorter one (a wall in the way) less, as a slowing roll does.
	ROLL_SECONDS = 0.5,
	ROLL_LEAST = 0.12,
	-- The roll is traced a stud at a time over the floor: it climbs a step up to STEP_UP, drops off a ledge down to
	-- LEDGE_DROP, and stops at a wall (met at WALL_HEIGHT over the floor) or a drop deeper. A surface this upright is
	-- no floor.
	ROLL_STEP = 1,
	STEP_UP = 2.5,
	LEDGE_DROP = 8,
	WALL_HEIGHT = 0.9,
	WALL_CLEAR = 1,
	FLOOR_NORMAL_Y = 0.6,
	-- The floor under a point is looked for from this far over the head down this far.
	FLOOR_SEARCH = 30,
	-- A die in flight is this big a side (studs): what it hits as it rolls is within its half and a body's width.
	DIE_SIZE = 1.8,
	CONTACT_RADIUS = 2.2,
	-- Each body a die rolls through takes this share of the shot's Damage, once a die.
	ROLL_SHARE = 0.3,
	-- From the stop to the blow: the face is up and read.
	SETTLE = 0.2,
	-- The blow of each face, 1 to 6: a square as the die is, square to the way it rolled, this far from its middle to
	-- its sides (studs), and its share of the shot's Damage. The shares average 1, so a throw is worth two blows of
	-- Damage whatever it rolls (Balance.md section 3 placed them): a 1 pops, a 6 booms. Round, it read as another
	-- weapon's under a square die (2026-12-03). Dealt GRACE further than it is drawn: a body is drawn where the server had
	-- it a moment ago and the drawn line has a width, so one the player sees inside it is always hit.
	FACE_REACH = table.freeze({ 2.25, 3, 3.75, 4.5, 5.5, 6.75 }),
	GRACE = 0.75,
	FACE_SHARE = table.freeze({ 0.55, 0.7, 0.85, 1.05, 1.3, 1.55 }),
	-- Doubles: from the later die's stop the two rise and fuse (FUSE), then the giant die drops (GIANT_DROP) and
	-- crushes everything within its face's reach and GIANT_REACH more (a square too), for GIANT_SHARE times both dice's
	-- blows. Three of a kind fuse all three (TRIPLE_REACH further). Sixes are the jackpot: JACKPOT_REACH further and
	-- JACKPOT_SHARE times harder.
	FUSE = 0.32,
	GIANT_DROP = 0.3,
	GIANT_REACH = 2.5,
	GIANT_SHARE = 1.5,
	TRIPLE_REACH = 2,
	JACKPOT_REACH = 3,
	JACKPOT_SHARE = 1.5,
	-- A body this far above or below a blow is on another floor, untouched.
	RISE = 4,
	-- Every LUCKY_EVERY-th throw (the server's count since the cup was handed over) rolls each die LUCKY_ROLLS times and
	-- keeps the best: each die a 5 or 6 seven times in ten, doubles 30% of the time against a plain throw's 1 in 6
	-- (Balance.md section 3 has what it adds).
	LUCKY_EVERY = 6,
	LUCKY_ROLLS = 3,
	-- Every MEGA_EVERY-th throw (a lucky one too: LUCKY_EVERY of them) throws MEGA_DICE dice with triple the luck, each
	-- the best of MEGA_ROLLS: a 6 four times in five, three of a kind about half the time.
	MEGA_EVERY = 36,
	MEGA_DICE = 3,
	MEGA_ROLLS = 9,
	-- Three dice spread this much wider, so the middle one has room.
	MEGA_SPREAD = 1.6,
})

local Tune = DiceCore.Tune
local UP = Vector3.yAxis
-- Big primes mixing a throw's count and its thrower into one seed.
local SEED_COUNT = 7919
local SEED_THROWER = 104729
local SEED_SPACE = 2 ^ 31 - 1

-- A cast for the arena: what it meets along `direction` (its full length), or nil. Each side passes its own.
export type TCast = (origin: Vector3, direction: Vector3) -> RaycastResult?

-- One die of a throw: its face, its toss (from the head to its landing, in the air TossSeconds), its roll (the floor
-- points it rolls over, how far along the roll each is, the roll's length and seconds), where it stops, the way it
-- rolls (flat), and its moments in seconds after the shot: landing, stopping, blowing.
export type TDie = {
	Face: number,
	From: Vector3,
	Land: Vector3,
	TossSeconds: number,
	Points: { Vector3 },
	Along: { number },
	Length: number,
	RollSeconds: number,
	Stop: Vector3,
	Way: Vector3,
	LandAt: number,
	StopAt: number,
	BlowAt: number,
}

-- A throw: the cup as its thrower has it (whose reaches its blows take), its dice (two, a mega throw's three), the
-- way they rolled (flat: every blow's square is square to it), whether it is lucky or a mega throw, the dice that fuse
-- into the giant (Fused, by index, and IsFused by index; none: no giant) and the giant's face, spot and moment.
export type TThrow = {
	Gun: TData.TGun?,
	Dice: { TDie },
	Way: Vector3,
	IsLucky: boolean,
	IsMega: boolean,
	IsDouble: boolean,
	Fused: { number },
	IsFused: { boolean },
	GiantFace: number,
	Giant: Vector3,
	GiantAt: number,
}

-- The seed of shot `count` (the server's count since the cup was handed over) by the character `throwerId`.
function DiceCore.Seed(count: number, throwerId: number): number
	return (count * SEED_COUNT + throwerId * SEED_THROWER) % SEED_SPACE
end

-- Every how many throws of `gun` one is lucky (LUCKY_EVERY, sooner by its thrower's Charge).
function DiceCore.LuckyEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.LUCKY_EVERY, gun)
end

-- Every how many throws of `gun` one is the mega: the same lucky throw of each MEGA_EVERY / LUCKY_EVERY as with no
-- Charge, so it is always a lucky one and the cup's gems count to it alike.
function DiceCore.MegaEvery(gun: TData.TGun?): number
	return DiceCore.LuckyEvery(gun) * (Tune.MEGA_EVERY // Tune.LUCKY_EVERY)
end

-- Whether throw number `count` of `gun` is lucky.
function DiceCore.IsLucky(count: number, gun: TData.TGun?): boolean
	return count % DiceCore.LuckyEvery(gun) == 0
end

-- How much luck is in after throw `count` of `gun`, in the cup's LUCKY_EVERY - 1 pips: 0 just after a lucky one,
-- LUCKY_EVERY - 1 when the next is lucky, whatever the thrower's Charge brings it down to.
function DiceCore.Luck(count: number, gun: TData.TGun?): number
	local every = DiceCore.LuckyEvery(gun)
	return math.round((count % every) * (Tune.LUCKY_EVERY - 1) / (every - 1))
end

-- Whether throw number `count` of `gun` is the mega throw (three dice, triple the luck).
function DiceCore.IsMega(count: number, gun: TData.TGun?): boolean
	return count % DiceCore.MegaEvery(gun) == 0
end

-- How many lucky throws of `gun` are in after throw `count` toward the mega one: 0 just after it,
-- MEGA_EVERY / LUCKY_EVERY - 1 once the next lucky throw is the mega.
function DiceCore.MegaLuck(count: number, gun: TData.TGun?): number
	return (count // DiceCore.LuckyEvery(gun)) % (Tune.MEGA_EVERY // Tune.LUCKY_EVERY)
end

-- Throw `count`'s dice and how many times each is rolled for its best.
local function kindOf(count: number, gun: TData.TGun?): (number, number)
	if DiceCore.IsMega(count, gun) then return Tune.MEGA_DICE, Tune.MEGA_ROLLS end
	if DiceCore.IsLucky(count, gun) then return 2, Tune.LUCKY_ROLLS end
	return 2, 1
end

-- One die's face off `random`: the best of `rolls`.
local function rollFace(random: Random, rolls: number): number
	local face = random:NextInteger(1, 6)
	for _ = 2, rolls do
		face = math.max(face, random:NextInteger(1, 6))
	end
	return face
end

-- The faces throw `count` of `gun`'s seed rolls: its Random's first draws, so they read the same on every side.
function DiceCore.Faces(seed: number, count: number, gun: TData.TGun?): { number }
	local random = Random.new(seed)
	local dice, rolls = kindOf(count, gun)
	local faces = table.create(dice)
	for index = 1, dice do
		faces[index] = rollFace(random, rolls)
	end
	return faces
end

-- The dice of `faces` that fuse into the giant: all three of three of a kind, else the pair of a kind (the first
-- pair), else none.
function DiceCore.Fused(faces: { number }): { number }
	local fused = {}
	for first = 1, #faces - 1 do
		for second = first + 1, #faces do
			if faces[first] ~= faces[second] then continue end
			for index, face in faces do
				if face == faces[first] then fused[#fused + 1] = index end
			end
			return fused
		end
	end
	return fused
end

-- What a throw of `faces` is worth when every blow lands on one body: the share of the shot's Damage each die's roll,
-- each die's blow that does not fuse, and the giant's.
function DiceCore.Worth(faces: { number }): number
	local fused = DiceCore.Fused(faces)
	local isFused = {}
	for _, index in fused do
		isFused[index] = true
	end
	local worth = #faces * Tune.ROLL_SHARE
	for index, face in faces do
		if not isFused[index] then
			worth += Tune.FACE_SHARE[face]
		end
	end
	if #fused > 0 then
		local _, share = DiceCore.Giant(faces[fused[1]], #fused)
		worth += share
	end
	return worth
end

-- A face's blow by a cup `gun`: its reach as drawn (the middle to a side of its square) and its share of the shot's
-- Damage.
function DiceCore.Blow(face: number, gun: TData.TGun?): (number, number)
	return Tune.FACE_REACH[face] * PassivesCore.Area(gun), Tune.FACE_SHARE[face]
end

-- `count` dice of `face` fused by a cup `gun`: the giant die's reach as drawn and its share of the shot's Damage.
function DiceCore.Giant(face: number, count: number, gun: TData.TGun?): (number, number)
	local isJackpot = face == 6
	local reach = (
		Tune.FACE_REACH[face]
		+ Tune.GIANT_REACH
		+ (if count >= 3 then Tune.TRIPLE_REACH else 0)
		+ (if isJackpot then Tune.JACKPOT_REACH else 0)
	) * PassivesCore.Area(gun)
	local share = count * Tune.FACE_SHARE[face] * Tune.GIANT_SHARE * (if isJackpot then Tune.JACKPOT_SHARE else 1)
	return reach, share
end

-- How far from a rolling die's middle a body it touches is, for a cup `gun` (CONTACT_RADIUS).
function DiceCore.Contact(gun: TData.TGun?): number
	return Tune.CONTACT_RADIUS * PassivesCore.Area(gun)
end

-- Whether `feet` are hit by a blow drawn `reach` from `center` (its square square to `way`), on its floor: dealt GRACE
-- past what is drawn.
function DiceCore.InBlow(center: Vector3, reach: number, way: Vector3, feet: Vector3): boolean
	if math.abs(feet.Y - center.Y) > Tune.RISE then return false end
	local dx, dz = feet.X - center.X, feet.Z - center.Z
	local half = reach + Tune.GRACE
	return math.abs(dx * way.X + dz * way.Z) <= half and math.abs(dx * way.Z - dz * way.X) <= half
end

-- How far round a blow's middle a radius query has to look to find every body InBlow can hit.
function DiceCore.QueryRadius(reach: number): number
	return (reach + Tune.GRACE) * math.sqrt(2)
end

-- The floor under `point`, looked for from `over` (a height) down FLOOR_SEARCH, or nil.
local function floorUnder(cast: TCast, point: Vector3, over: number): Vector3?
	local from = Vector3.new(point.X, over, point.Z)
	local hit = cast(from, -UP * Tune.FLOOR_SEARCH)
	if not hit or hit.Normal.Y < Tune.FLOOR_NORMAL_Y then return nil end
	return hit.Position
end

-- One die, stopping `reach` studs out along `way` and `side` studs to its right of the aim line.
local function traceDie(origin: Vector3, way: Vector3, reach: number, side: number, face: number, cast: TCast): TDie
	local right = way:Cross(UP)
	local flatOrigin = Vector3.new(origin.X, 0, origin.Z)
	local landReach = math.max(reach - Tune.ROLL, Tune.LAND_MIN)
	local rollWanted = math.max(reach - landReach, 0)
	local landFlat = flatOrigin + way * landReach + right * side
	-- Short of a wall between the head and its landing.
	local landGuess = floorUnder(cast, landFlat, origin.Y) or Vector3.new(landFlat.X, origin.Y - 4.5, landFlat.Z)
	local toLand = landGuess + UP * 1 - origin
	local wall = cast(origin, toLand)
	if wall then
		local short = wall.Position - way * Tune.WALL_CLEAR
		landGuess = floorUnder(cast, short, origin.Y) or Vector3.new(short.X, landGuess.Y, short.Z)
		rollWanted = 0
	end
	local land = landGuess

	-- The roll, a step at a time over the floor.
	local points, along = { land }, { 0 }
	local current, length = land, 0
	local count = 1
	while rollWanted - length > 1e-3 do
		local step = math.min(Tune.ROLL_STEP, rollWanted - length)
		local lift = UP * Tune.WALL_HEIGHT
		local blocked = cast(current + lift, way * (step + Tune.WALL_CLEAR))
		if blocked then
			local room = blocked.Distance - Tune.WALL_CLEAR
			if room > 0.05 then
				count += 1
				length += room
				current += way * room
				points[count], along[count] = current, length
			end
			break
		end
		local nextFlat = current + way * step
		local floor = cast(nextFlat + UP * Tune.STEP_UP, -UP * (Tune.STEP_UP + Tune.LEDGE_DROP))
		if not floor or floor.Normal.Y < Tune.FLOOR_NORMAL_Y then break end
		count += 1
		length += step
		current = floor.Position
		points[count], along[count] = current, length
	end

	local tossFlat = Vector3.new(land.X - origin.X, 0, land.Z - origin.Z).Magnitude
	local tossSeconds = Tune.TOSS_HANG + tossFlat / Tune.TOSS_SPEED
	local rollSeconds = if length > 0
		then math.max(Tune.ROLL_SECONDS * math.sqrt(length / Tune.ROLL), Tune.ROLL_LEAST)
		else 0
	local landAt = Tune.RELEASE + tossSeconds
	return {
		Face = face,
		From = origin,
		Land = land,
		TossSeconds = tossSeconds,
		Points = points,
		Along = along,
		Length = length,
		RollSeconds = rollSeconds,
		Stop = current,
		Way = way,
		LandAt = landAt,
		StopAt = landAt + rollSeconds,
		BlowAt = landAt + rollSeconds + Tune.SETTLE,
	}
end

-- Throw number `count` (its seed `seed`) from the head at `origin` toward `aimPoint`, by a cup reaching `range`
-- studs (`gun` as its thrower has it), traced with `cast`.
function DiceCore.Throw(
	range: number,
	origin: Vector3,
	aimPoint: Vector3,
	seed: number,
	count: number,
	cast: TCast,
	gun: TData.TGun?
): TThrow
	local faces = DiceCore.Faces(seed, count, gun)
	-- The spread's draws come after the faces' on a Random of its own seed, so a throw's faces are Faces' exactly.
	local random = Random.new(seed + 1)
	local flat = Vector3.new(aimPoint.X - origin.X, 0, aimPoint.Z - origin.Z)
	local way = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
	local reach = math.clamp(flat.Magnitude, Tune.MIN_REACH, math.max(range, Tune.MIN_REACH))

	-- One die each side of the aim; a third down its middle, further on.
	local dice = table.create(#faces)
	for index, face in faces do
		local sign = if index == 1 then -1 elseif index == 2 then 1 else 0
		local side = sign
			* random:NextNumber(Tune.SPREAD_MIN, Tune.SPREAD_MAX)
			* (if #faces > 2 then Tune.MEGA_SPREAD else 1)
		local along = random:NextNumber(-Tune.ALONG, Tune.ALONG) + (if index == 3 then Tune.SPREAD_MAX else 0)
		dice[index] = traceDie(origin, way, reach + along, side, face, cast)
	end

	local fused = DiceCore.Fused(faces)
	local isFused = table.create(#faces, false)
	local middle, lastStop = Vector3.zero, 0
	for _, index in fused do
		isFused[index] = true
		middle += dice[index].Stop / #fused
		lastStop = math.max(lastStop, dice[index].StopAt)
	end
	local giant = if #fused > 0 then floorUnder(cast, middle, middle.Y + Tune.STEP_UP) or middle else Vector3.zero
	return {
		Gun = gun,
		Dice = dice,
		Way = way,
		IsLucky = DiceCore.IsLucky(count, gun),
		IsMega = DiceCore.IsMega(count, gun),
		IsDouble = #fused > 0,
		Fused = fused,
		IsFused = isFused,
		GiantFace = if #fused > 0 then faces[fused[1]] else 0,
		Giant = giant,
		GiantAt = lastStop + Tune.FUSE + Tune.GIANT_DROP,
	}
end

-- How far along its roll die `die` is `t` seconds after the shot (0 before it lands): it slows to a stop.
function DiceCore.Rolled(die: TDie, t: number): number
	if t <= die.LandAt or die.Length <= 0 then return 0 end
	local share = math.min((t - die.LandAt) / die.RollSeconds, 1)
	return die.Length * (1 - (1 - share) * (1 - share))
end

-- The floor point `distance` studs along die `die`'s roll.
function DiceCore.Along(die: TDie, distance: number): Vector3
	local points, along = die.Points, die.Along
	for index = 2, #points do
		if distance <= along[index] then
			local from = along[index - 1]
			local span = along[index] - from
			local share = if span > 1e-6 then (distance - from) / span else 1
			return points[index - 1]:Lerp(points[index], share)
		end
	end
	return die.Stop
end

-- Whether `feet` are within `radius` flat studs of `center` on its floor.
function DiceCore.Within(center: Vector3, radius: number, feet: Vector3): boolean
	if math.abs(feet.Y - center.Y) > Tune.RISE then return false end
	local dx, dz = feet.X - center.X, feet.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

return DiceCore
