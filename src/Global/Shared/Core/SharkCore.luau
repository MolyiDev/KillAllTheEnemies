-- The Shark Launcher as every side keeps it (PlanWeapons.md, tier 4's Mythic): every shot a shark flies out of the
-- launcher a little up, slowing and growing, bites every body it flies through, then arcs down nose first into the
-- ground where it was aimed, its dive biting every body round it and tossing the survivors out. It bites harder and
-- wider the bigger it has grown (Growth), so a shark shot from far builds up. Its nose follows one curve: nothing on it
-- turns in a step. Every GIANT_EVERY-th shot is the giant, black, bigger and harder.
-- The server deals on these numbers (WeaponService/Spells/Shark, RangeService), the clients draw them (SharkController,
-- sharkFx) and the balance tools score them (tools/lune/crowd.luau), so a change here moves all three. No engine object
-- at load: the headless tools read it. Each function taking `gun` takes the record as its holder has it shaped
-- (PassivesCore.Shape: Area grows the dive and the swath, Shove the toss, ShotSpeed the flight, Charge the giant).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local SharkCore = {}

SharkCore.Tune = table.freeze({
	-- The ram punches RELEASE after the press and the shark leaves: its flight starts MUZZLE_AHEAD studs (flat) in front
	-- of the head, about where the launcher's muzzle is.
	RELEASE = 0.04,
	MUZZLE_AHEAD = 3,
	-- Its push runs out: it leaves at its Speed and slows evenly along its flight to END_SPEED of it where it dives in.
	END_SPEED = 0.6,
	-- It dives in at least this far out (flat) from its holder: aimed nearer, it flies on past the aim.
	MIN_REACH = 8,
	-- The curve, one cubic from the muzzle to where its nose goes into the ground: out of the muzzle LAUNCH_DEG up (the
	-- launcher is held with its tip up), its first handle LEVEL of the way out at most ARC_MAX studs over the muzzle;
	-- its second handle back along the dive so its nose goes in ENTRY_DEG down, as far back as keeps that handle no
	-- higher than the first (a short shot dives sooner and steeper, never over its own top).
	LAUNCH_DEG = 9,
	ARC_MAX = 4,
	LEVEL = 0.45,
	ENTRY_DEG = 42,
	SAMPLES = 20,
	-- A wall on its way stops it WALL_CLEAR short and it dives on the floor under that, looked for FLOOR_SEARCH down (a
	-- surface at least FLOOR_NORMAL_Y up is floor: meeting one on its way, it dives in there).
	WALL_CLEAR = 1,
	FLOOR_NORMAL_Y = 0.6,
	FLOOR_SEARCH = 30,
	-- It bites every body it flies through: its nose's line within PASS_RADIUS (flat, a body's own radius on top) of the
	-- body's line, between PASS_LOW under its feet and PASS_HIGH over its head; once a body, shoving it PASS_SHOVE
	-- studs off its line.
	PASS_RADIUS = 3.2,
	PASS_LOW = 1.5,
	PASS_HIGH = 2,
	PASS_SHOVE = 3,
	-- The dive's bite reaches a body whose feet are within HEIGHT over or under its floor; dealt GRACE past what is
	-- drawn (BoomboxCore's rule). A boss takes BOSS_SCALE of each blow (one big body takes the whole bite where a crowd
	-- shares it).
	HEIGHT = 7,
	GRACE = 1.5,
	BOSS_SCALE = 0.58,
	-- A survivor is shoved all of TGun.Knockback at the bite's middle, EDGE_SHOVE of it at its edge, and every client
	-- draws it tossed TOSS_HEIGHT up over TOSS_SECONDS on its way.
	EDGE_SHOVE = 0.45,
	TOSS_HEIGHT = 5.5,
	TOSS_SECONDS = 0.62,
	-- After the dive it goes on under the ground along its way and is gone SINK later.
	SINK = 0.35,
	-- The launcher's next shark comes up out of the water this long after the last left (the gun's own piece:
	-- sharkAction). FireInterval is never under it.
	RELOAD = 0.42,
	-- A launched shark leaves at the launcher's own size (its Shark piece, about 6 studs nose to tail) and grows to SIZE
	-- times it (the giant GIANT_SIZE times that) over its first GROW_STUDS of flight, never faster than it flies (its
	-- tail never goes back past where it left). Its blows grow with it: NEAR_POWER of the shot as it leaves to FAR_POWER
	-- at its full size, the dive's reach NEAR_REACH of SplashRadius to all of it.
	SIZE = 2,
	GROW_STUDS = 40,
	NEAR_POWER = 0.6,
	FAR_POWER = 1.3,
	NEAR_REACH = 0.8,
	-- Every GIANT_EVERY-th shot is the giant shark, black: GIANT_SIZE times as big, flying GIANT_SPEED of the speed,
	-- biting GIANT_PASS times as wide on its way, its dive GIANT_RADIUS times as wide and GIANT_DAMAGE times as hard; what
	-- its bite kills it swallows.
	GIANT_EVERY = 6,
	GIANT_SIZE = 2.6,
	GIANT_SPEED = 0.8,
	GIANT_PASS = 1.8,
	GIANT_RADIUS = 1.85,
	GIANT_DAMAGE = 2.6,
	-- A trace with no cast (the tools' flat field) dives in at this height.
	FLAT_Y = 0,
	-- The head is this far over the holder's feet (GunsCore EYE_HEIGHT over an R6 root 3 over them).
	FEET_BELOW_HEAD = 4.5,
})
local Tune = SharkCore.Tune

local UP = Vector3.yAxis
-- Its speed falls evenly with the distance flown, from its Speed to END_SPEED of it at its run's Length: ds/dt =
-- speed (1 - SLOWING s / length), so s(t) = length / SLOWING (1 - e^(-SLOWING speed t / length)).
local SLOWING = 1 - Tune.END_SPEED

-- A cast for the arena: what it meets (Position, Normal, Distance), as sightCast answers; nil where there is nothing.
export type TCast = (origin: Vector3, direction: Vector3) -> any

-- One shark's flight, from the shot: its flat way, the points of its curve (its nose's line; each `Along` studs along
-- it from the first), how long it is, where it dives into the ground and bites (the curve's last point, on the floor),
-- whether it is the giant and the seconds of each beat from the press: it leaves, it dives in, it is gone under.
export type TRun = {
	Way: Vector3,
	Points: { Vector3 },
	Along: { number },
	Length: number,
	Bite: Vector3,
	-- Stopped by a wall: the point it met on the wall's face and the face's normal (toward where it came from), which
	-- its nose goes on into; nil for a dive into the floor.
	WallAt: Vector3?,
	WallNormal: Vector3?,
	IsGiant: boolean,
	LeaveAt: number,
	BiteAt: number,
	EndAt: number,
}

-- Every how many shots of `gun` the giant comes (sooner by its holder's Charge).
function SharkCore.GiantEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.GIANT_EVERY, gun)
end

-- Whether shot number `count` (1 the first since the launcher was handed over, as WeaponService counts) is the giant.
function SharkCore.IsGiant(count: number, gun: TData.TGun?): boolean
	return count > 0 and count % SharkCore.GiantEvery(gun) == 0
end

-- The giant's charge after shot `count`: how many of the cylinder's windows are lit, and whether the next is it.
function SharkCore.Charge(count: number, gun: TData.TGun?): (number, boolean)
	local every = SharkCore.GiantEvery(gun)
	return count % every, (count + 1) % every == 0
end

-- Studs a second it leaves the muzzle at (ShotSpeed), the giant slower.
function SharkCore.Speed(gun: TData.TGun, isGiant: boolean): number
	return (gun.Shark :: TData.TGunShark).Speed * (if isGiant then Tune.GIANT_SPEED else 1)
end

-- How big it is drawn against the launcher's own shark at its full size.
function SharkCore.Size(isGiant: boolean): number
	return Tune.SIZE * (if isGiant then Tune.GIANT_SIZE else 1)
end

-- How far it has grown `distance` studs into its flight: 0 as it leaves, 1 at its full size (eased in and out, at
-- most 1.5 / GROW_STUDS a stud, so even the giant grows slower than it flies).
function SharkCore.Growth(distance: number): number
	local share = math.clamp(distance / Tune.GROW_STUDS, 0, 1)
	return share * share * (3 - 2 * share)
end

-- How big it is drawn `distance` studs into its flight, against the launcher's own shark.
function SharkCore.SizeAt(isGiant: boolean, distance: number): number
	return 1 + (SharkCore.Size(isGiant) - 1) * SharkCore.Growth(distance)
end

-- What its blows are multiplied by `distance` studs into its flight.
function SharkCore.Power(distance: number): number
	return Tune.NEAR_POWER + (Tune.FAR_POWER - Tune.NEAR_POWER) * SharkCore.Growth(distance)
end

-- What its reaches are multiplied by `distance` studs into its flight.
local function reachAt(distance: number): number
	return Tune.NEAR_REACH + (1 - Tune.NEAR_REACH) * SharkCore.Growth(distance)
end

-- How wide it bites on its way `distance` studs into its flight, flat studs off its line.
function SharkCore.PassRadius(gun: TData.TGun?, isGiant: boolean, distance: number): number
	return Tune.PASS_RADIUS * PassivesCore.Area(gun) * (if isGiant then Tune.GIANT_PASS else 1) * reachAt(distance)
end

-- What it deals a body it flies through `distance` studs into its flight: a part of the second kind (Melee), its own
-- kind's damage (PassivesCore's PartScale).
function SharkCore.PassDamage(gun: TData.TGun, isGiant: boolean, distance: number): number
	local shark = gun.Shark :: TData.TGunShark
	return gun.Damage
		* shark.PassShare
		* (if isGiant then Tune.GIANT_DAMAGE else 1)
		* (gun.PartScale or 1)
		* SharkCore.Power(distance)
end

-- How far it shoves a body it flies through off its line.
function SharkCore.PassShove(gun: TData.TGun?, isGiant: boolean): number
	return Tune.PASS_SHOVE * PassivesCore.Shove(gun) * (if isGiant then Tune.GIANT_PASS else 1)
end

-- The dive's reach (flat studs round where it goes in, drawn) and its blow, `distance` studs into its flight (its
-- run's Length): both grow with it.
function SharkCore.Bite(gun: TData.TGun, isGiant: boolean, distance: number): (number, number)
	local radius = (gun.SplashRadius or 0) * (if isGiant then Tune.GIANT_RADIUS else 1) * reachAt(distance)
	local damage = gun.Damage * (if isGiant then Tune.GIANT_DAMAGE else 1) * SharkCore.Power(distance)
	return radius, damage
end

-- How far a survivor of the bite `distance` flat studs from its middle is shoved out of it.
function SharkCore.Shove(gun: TData.TGun, distance: number, radius: number): number
	local share = 1 - (1 - Tune.EDGE_SHOVE) * math.clamp(distance / math.max(radius, 1e-3), 0, 1)
	return (gun.Knockback or 0) * share
end

-- The floor under `point`, looked for from `over` (a height) down FLOOR_SEARCH, or nil. With no cast, the flat field.
local function floorUnder(cast: TCast?, point: Vector3, over: number): Vector3?
	if not cast then return Vector3.new(point.X, Tune.FLAT_Y, point.Z) end
	local hit = cast(Vector3.new(point.X, over, point.Z), -UP * Tune.FLOOR_SEARCH)
	if not hit or hit.Normal.Y < Tune.FLOOR_NORMAL_Y then return nil end
	return hit.Position
end

-- Seconds it takes to fly `length` studs leaving at `speed`.
function SharkCore.FlightSeconds(length: number, speed: number): number
	if length <= 0 then return 0 end
	return -length / (SLOWING * speed) * math.log(1 - SLOWING)
end

-- Shot number `count` of `gun` from the head at `origin` toward `aimPoint`, traced over the arena with `cast` (nil:
-- the flat field). The flight every side draws and deals.
function SharkCore.Run(gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number, cast: TCast?): TRun
	local isGiant = SharkCore.IsGiant(count, gun)
	local flat = Vector3.new(aimPoint.X - origin.X, 0, aimPoint.Z - origin.Z)
	local way = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
	local reach = math.clamp(flat.Magnitude, Tune.MIN_REACH, math.max(gun.Range, Tune.MIN_REACH))

	-- Where it dives in: the floor under the aim (as far as it reaches).
	local start = origin + way * Tune.MUZZLE_AHEAD
	local diveFlat = origin + way * reach
	local over = math.max(origin.Y, aimPoint.Y) + 2
	local entry = floorUnder(cast, diveFlat, over)
		or Vector3.new(diveFlat.X, origin.Y - Tune.FEET_BELOW_HEAD, diveFlat.Z)

	-- The curve: up out of the muzzle LAUNCH_DEG, then down into the ground ENTRY_DEG steep.
	local span = math.max(reach - Tune.MUZZLE_AHEAD, 1)
	local rise = math.min(span * Tune.LEVEL * math.tan(math.rad(Tune.LAUNCH_DEG)), Tune.ARC_MAX)
	local top = math.max(start.Y + rise, entry.Y + 0.5)
	local entryRad = math.rad(Tune.ENTRY_DEG)
	local first = start + way * (span * Tune.LEVEL)
	first = Vector3.new(first.X, top, first.Z)
	local back = math.min(span * (1 - Tune.LEVEL), math.max(top - entry.Y, 0.5) / math.sin(entryRad))
	local second = entry - way * (back * math.cos(entryRad)) + UP * (back * math.sin(entryRad))
	local points, along = table.create(Tune.SAMPLES + 1), table.create(Tune.SAMPLES + 1)
	points[1], along[1] = start, 0
	local length = 0
	local bite = entry
	local wallAt, wallNormal = nil, nil
	for index = 1, Tune.SAMPLES do
		local t = index / Tune.SAMPLES
		local u = 1 - t
		local point = start * (u * u * u) + first * (3 * u * u * t) + second * (3 * u * t * t) + entry * (t * t * t)
		local last = points[index]
		local hit = if cast and index < Tune.SAMPLES then cast(last, point - last) else nil
		if hit then
			local stepWay = (point - last).Unit
			if hit.Normal.Y >= Tune.FLOOR_NORMAL_Y then
				-- Meeting the floor on its way, it dives in there.
				length += hit.Distance
				points[index + 1], along[index + 1] = hit.Position, length
				bite = hit.Position
				break
			end
			-- Stopped by a wall: it dives on the floor under where it stops.
			local stop = last + stepWay * math.max(hit.Distance - Tune.WALL_CLEAR, 0)
			length += (stop - last).Magnitude
			points[index + 1], along[index + 1] = stop, length
			bite = floorUnder(cast, stop, stop.Y + 1) or Vector3.new(stop.X, stop.Y - 1, stop.Z)
			wallAt, wallNormal = hit.Position, hit.Normal
			break
		end
		length += (point - last).Magnitude
		points[index + 1], along[index + 1] = point, length
	end

	local biteAt = Tune.RELEASE + SharkCore.FlightSeconds(length, SharkCore.Speed(gun, isGiant))
	return {
		Way = way,
		Points = points,
		Along = along,
		Length = length,
		Bite = bite,
		WallAt = wallAt,
		WallNormal = wallNormal,
		IsGiant = isGiant,
		LeaveAt = Tune.RELEASE,
		BiteAt = biteAt,
		EndAt = biteAt + Tune.SINK,
	}
end

-- Its nose `distance` studs along its flight, and the unit way it is heading there (the curve's, so it follows the
-- curve and never turns in a step).
function SharkCore.At(run: TRun, distance: number): (Vector3, Vector3)
	local points, along = run.Points, run.Along
	for index = 2, #points do
		if distance <= along[index] or index == #points then
			local from = along[index - 1]
			local span = along[index] - from
			local share = if span > 1e-6 then math.clamp((distance - from) / span, 0, 1) else 1
			local a, b = points[index - 1], points[index]
			local heading = b - a
			-- The heading eased toward the next segment's over each segment's second half, so it turns smoothly.
			local nextPoint = points[index + 1]
			if nextPoint and share > 0.5 then
				heading = heading.Unit:Lerp((nextPoint - b).Unit, share - 0.5)
			elseif index > 2 and share < 0.5 then
				heading = heading.Unit:Lerp((a - points[index - 2]).Unit, 0.5 - share)
			end
			local unit = if heading.Magnitude > 1e-6 then heading.Unit else run.Way
			return a:Lerp(b, share), unit
		end
	end
	return points[1], run.Way
end

-- How far along its flight it is `t` seconds after the press (0 before it leaves, its Length once it has dived in).
function SharkCore.Flown(run: TRun, t: number, gun: TData.TGun): number
	if t <= run.LeaveAt or run.Length <= 0 then return 0 end
	local speed = SharkCore.Speed(gun, run.IsGiant)
	local flown = run.Length / SLOWING * (1 - math.exp(-SLOWING * speed * (t - run.LeaveAt) / run.Length))
	return math.min(flown, run.Length)
end

-- Whether its nose going from `a` to `b` bites a body standing with its feet at `feet`, `bodyRadius` wide and
-- `bodyHeight` tall, within `radius` (PassRadius).
function SharkCore.Passes(
	a: Vector3,
	b: Vector3,
	radius: number,
	feet: Vector3,
	bodyRadius: number,
	bodyHeight: number
): boolean
	local lineX, lineZ = b.X - a.X, b.Z - a.Z
	local lineSq = lineX * lineX + lineZ * lineZ
	local offsetX, offsetZ = feet.X - a.X, feet.Z - a.Z
	local share = if lineSq > 0 then math.clamp((offsetX * lineX + offsetZ * lineZ) / lineSq, 0, 1) else 0
	local sideX, sideZ = offsetX - lineX * share, offsetZ - lineZ * share
	local edge = radius + bodyRadius
	if sideX * sideX + sideZ * sideZ > edge * edge then return false end
	local height = a.Y + (b.Y - a.Y) * share - feet.Y
	return height >= -Tune.PASS_LOW and height <= bodyHeight + Tune.PASS_HIGH
end

-- Whether `feet` are within `radius` flat studs (a body's own `bodyRadius` on top) of `center` on its floor.
function SharkCore.Within(center: Vector3, radius: number, feet: Vector3, bodyRadius: number): boolean
	if math.abs(feet.Y - center.Y) > Tune.HEIGHT then return false end
	local dx, dz = feet.X - center.X, feet.Z - center.Z
	local edge = radius + bodyRadius
	return dx * dx + dz * dz <= edge * edge
end

return SharkCore
