-- The Frog Launcher as every side keeps it (PlanWeapons.md, tier 2's Mythic, the Mandrake bundle's): every shot the
-- toad in the launcher leaps out on an arc onto a body near the aim, squashes it with a splash of bog water round it,
-- then hops on from body to body (each hop a short arc onto a body it has not landed on, further from its shooter,
-- where its splash reaches the most), HOPS landings in all, and a last hop into the floor with a plop. Every
-- BULL_EVERY-th shot is the giant bullfrog: bigger, slower and heavier, its landings slams that shove the survivors out.
--
-- The hops are planned when the shot is fired, from the bodies where the server has them (Plan): which body each
-- landing is on and when. The server deals each landing on its beat round where its body is then (or where it was
-- planned, once it has died), and every client draws the toad arcing onto the body it is after so it lands on that
-- beat (FrogController, frogFx). The server deals on these numbers (WeaponService/Spells/Frog, RangeService), the
-- clients draw them and the balance tools score them (tools/lune/crowd.luau), so a change here moves all three. Reaches
-- grow by the holder's Area, shoves by Shove and the bullfrog comes sooner by Charge (PassivesCore.Shape), so each
-- function taking `gun` takes the record as its holder has it shaped. No engine object at load: the headless tools
-- read it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local FrogCore = {}

FrogCore.Tune = table.freeze({
	-- The toadstool punches RELEASE after the press and the toad leaves from MUZZLE_AHEAD studs (flat) in front of the
	-- head, MUZZLE_DROP under it (about where the launcher's dish is).
	RELEASE = 0.06,
	MUZZLE_AHEAD = 2.5,
	MUZZLE_DROP = 0.9,
	-- Its first leap: at LEAP_SPEED studs a second across the floor, never shorter than LEAP_MIN nor longer than
	-- LEAP_MAX seconds; its arc LEAP_ARC of its flat length over the higher end, between ARC_MIN and ARC_MAX studs.
	LEAP_SPEED = 62,
	LEAP_MIN = 0.3,
	LEAP_MAX = 0.75,
	LEAP_ARC = 0.16,
	ARC_MIN = 2.5,
	ARC_MAX = 9,
	-- Its first body: the nearest to the aim (flat) within FIRST_REACH of it; with none, it lands on the floor there.
	FIRST_REACH = 8,
	-- HOPS landings in all. It sits SQUAT seconds on each (the squash: its splash is dealt as it lands), then hops: a
	-- hop of d studs takes HOP_BASE + d HOP_PER seconds, its arc HOP_HEIGHT + d HOP_RISE studs over the higher end.
	HOPS = 4,
	SQUAT = 0.07,
	HOP_BASE = 0.17,
	HOP_PER = 0.011,
	HOP_HEIGHT = 2.2,
	HOP_RISE = 0.28,
	-- Its next body: one it has not landed on, between HOP_MIN and HOP_REACH studs on (flat), within HOP_CONE_DEG
	-- either side of the way it came and no nearer its shooter than where it sits (FURTHER_SLACK studs of give), where
	-- its splash reaches the most bodies that still stand; a hop near HOP_IDEAL studs wins a tie. A body the landings
	-- already planned will kill is never picked. With none, it lands on the same body again while that one stands (a
	-- boss takes every landing), else on the floor HOP_IDEAL on.
	HOP_MIN = 3,
	HOP_REACH = 16,
	HOP_IDEAL = 9,
	HOP_CONE_DEG = 70,
	FURTHER_SLACK = 2,
	-- The last hop: PLOP_STUDS on into the floor over PLOP_SECONDS, an arc PLOP_HEIGHT high; gone with a plop.
	PLOP_STUDS = 5,
	PLOP_SECONDS = 0.3,
	PLOP_HEIGHT = 2.6,
	-- A landing squashes its body for the shot's Damage and splashes SPLASH_SHARE of it onto every other body whose feet
	-- are within SplashRadius (flat, a body's own radius on top, GRACE past what is drawn) and HEIGHT over or under the
	-- floor under it. A boss takes BOSS_SCALE of each blow. A survivor of the splash is shoved Knockback out of it at its
	-- middle, EDGE_SHOVE of that at its edge; the body landed on is shoved down the way the toad goes on.
	SPLASH_SHARE = 0.5,
	GRACE = 1,
	HEIGHT = 7,
	BOSS_SCALE = 1.2,
	EDGE_SHOVE = 0.4,
	-- The toad is drawn SIZE times the launched model (Models.Guns.Mythic.LeapFrog, 2.5 studs: 5 studs nose to legs),
	-- the bullfrog BULL_SIZE times that.
	SIZE = 2,
	-- Every BULL_EVERY-th shot (sooner by Charge) is the giant bullfrog, purple: BULL_SIZE times as big, its flights
	-- BULL_TIME times as long and BULL_HIGH times as high, its splash BULL_RADIUS times as wide and BULL_DAMAGE times as
	-- hard, its shove BULL_SHOVE times as far.
	BULL_EVERY = 6,
	BULL_SIZE = 2,
	BULL_TIME = 1.35,
	BULL_HIGH = 1.45,
	BULL_RADIUS = 1.6,
	BULL_DAMAGE = 2.2,
	BULL_SHOVE = 2.2,
	-- The launcher's next toad climbs up into its dish this long after the last left (frogAction). FireInterval is never
	-- under it.
	RELOAD = 0.4,
	-- The plan's floor with no cast (the tools' flat field).
	FLAT_Y = 0,
	-- A floor is looked for this far over and under a point.
	FLOOR_SEARCH = 30,
})
local Tune = FrogCore.Tune

local UP = Vector3.yAxis

-- A body the plan may land on, as the planner reads it: an id of the caller's, its feet, its height and flat radius,
-- whether it is a boss, and the health it has left after the blows already on their way to it.
export type TPrey = {
	Id: number,
	At: Vector3,
	Height: number,
	Radius: number,
	IsBoss: boolean,
	Left: number,
}

-- One landing: the prey's id (0: the floor), where it lands as planned (on the body's head, or the floor), and its beat
-- (seconds after the press).
export type TLanding = { Id: number, At: Vector3, Beat: number }

-- A shot's plan: where the toad leaves from, each landing, where and when it plops into the floor, and whether it is
-- the bullfrog.
export type TPlan = {
	Start: Vector3,
	Landings: { TLanding },
	PlopAt: Vector3,
	PlopBeat: number,
	IsBull: boolean,
}

-- The floor under (x, z) near `nearY`: its height, or nil where there is none.
export type TFloorAt = (x: number, z: number, nearY: number) -> number?

-- Every how many shots of `gun` the bullfrog comes (sooner by its holder's Charge).
function FrogCore.BullEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.BULL_EVERY, gun)
end

-- Whether shot number `count` (1 the first since the launcher was handed over, as WeaponService counts) is the bullfrog.
function FrogCore.IsBull(count: number, gun: TData.TGun?): boolean
	return count > 0 and count % FrogCore.BullEvery(gun) == 0
end

-- The bullfrog's charge after shot `count`: how many of the log's toadstools are lit, and whether the next is it.
function FrogCore.Charge(count: number, gun: TData.TGun?): (number, boolean)
	local every = FrogCore.BullEvery(gun)
	return count % every, (count + 1) % every == 0
end

-- A landing's splash for `gun`: its reach, the squash on the body landed on and the splash on the rest.
function FrogCore.Splash(gun: TData.TGun, isBull: boolean): (number, number, number)
	local radius = (gun.SplashRadius or 5) * (if isBull then Tune.BULL_RADIUS else 1)
	local damage = gun.Damage * (if isBull then Tune.BULL_DAMAGE else 1)
	return radius, damage, damage * Tune.SPLASH_SHARE
end

-- How far a survivor `distance` studs from a landing's middle is shoved.
function FrogCore.Shove(gun: TData.TGun, isBull: boolean, distance: number, radius: number): number
	local full = (gun.Knockback or 0) * (if isBull then Tune.BULL_SHOVE else 1)
	local share = math.clamp(distance / math.max(radius, 1e-3), 0, 1)
	return full * (1 - (1 - Tune.EDGE_SHOVE) * share)
end

-- Whether a body whose feet are at `feet`, `bodyRadius` wide, is in a splash of `radius` landing at `at` (on a head or
-- the floor: its floor is up to HEIGHT under it).
function FrogCore.Within(at: Vector3, radius: number, feet: Vector3, bodyRadius: number): boolean
	local dx, dz = feet.X - at.X, feet.Z - at.Z
	local reach = radius + Tune.GRACE + bodyRadius
	if dx * dx + dz * dz > reach * reach then return false end
	local dy = feet.Y - at.Y
	return dy <= Tune.HEIGHT and dy >= -Tune.HEIGHT * 2
end

-- The toad's size as drawn: times the launched model.
function FrogCore.Size(isBull: boolean): number
	return Tune.SIZE * (if isBull then Tune.BULL_SIZE else 1)
end

-- Where a shot from the head at `origin` aimed at `aim` leaves the launcher.
function FrogCore.Start(origin: Vector3, aim: Vector3): Vector3
	local flat = Vector3.new(aim.X - origin.X, 0, aim.Z - origin.Z)
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	return origin + way * Tune.MUZZLE_AHEAD - UP * Tune.MUZZLE_DROP
end

-- A flight's seconds from `from` to `to`: the first leap (`isLeap`) or a hop.
function FrogCore.FlightSeconds(from: Vector3, to: Vector3, isLeap: boolean, isBull: boolean): number
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
	local seconds = if isLeap
		then math.clamp(flat / Tune.LEAP_SPEED, Tune.LEAP_MIN, Tune.LEAP_MAX)
		else Tune.HOP_BASE + flat * Tune.HOP_PER
	return seconds * (if isBull then Tune.BULL_TIME else 1)
end

-- How high a flight from `from` to `to` arcs over the higher of its ends.
function FrogCore.ArcHeight(from: Vector3, to: Vector3, isLeap: boolean, isBull: boolean): number
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
	local height = if isLeap
		then math.clamp(flat * Tune.LEAP_ARC, Tune.ARC_MIN, Tune.ARC_MAX)
		else Tune.HOP_HEIGHT + flat * Tune.HOP_RISE
	return height * (if isBull then Tune.BULL_HIGH else 1)
end

-- A point `share` (0 to 1) along an arc from `from` to `to`, `height` over the higher end at its top. The arc is a
-- parabola over the straight line between them lifted so its top clears the higher end by `height`.
function FrogCore.Arc(from: Vector3, to: Vector3, height: number, share: number): Vector3
	local line = from:Lerp(to, share)
	-- A bump of 4 h s (1 - s) over the line, raised by what the line is under the higher end at its middle.
	local lift = height + math.abs(to.Y - from.Y) * 0.5
	return line + UP * (4 * lift * share * (1 - share))
end

-- The way an arc goes at `share` along it (not flattened): for the toad's nose.
function FrogCore.ArcWay(from: Vector3, to: Vector3, height: number, share: number): Vector3
	local lift = height + math.abs(to.Y - from.Y) * 0.5
	local velocity = (to - from) + UP * (4 * lift * (1 - 2 * share))
	return if velocity.Magnitude > 1e-4 then velocity.Unit else Vector3.new(0, 0, -1)
end

-- Bodies within `radius` of `at` (feet, flat) that still stand: how many.
local function crowdAt(prey: { TPrey }, at: Vector3, radius: number, skipId: number): number
	local count = 0
	for _, body in prey do
		if body.Id == skipId or body.Left <= 0 then continue end
		local dx, dz = body.At.X - at.X, body.At.Z - at.Z
		local reach = radius + body.Radius
		if dx * dx + dz * dz <= reach * reach then
			count += 1
		end
	end
	return count
end

-- The blows a landing on `landed` (nil: the floor) at `at` plans onto the prey, taken off what each has left.
local function spend(prey: { TPrey }, landed: TPrey?, at: Vector3, radius: number, squash: number, splash: number)
	for _, body in prey do
		local scale = if body.IsBoss then Tune.BOSS_SCALE else 1
		if body == landed then
			body.Left -= squash * scale
			continue
		end
		local dx, dz = body.At.X - at.X, body.At.Z - at.Z
		local reach = radius + Tune.GRACE + body.Radius
		if dx * dx + dz * dz <= reach * reach then
			body.Left -= splash * scale
		end
	end
end

local function topOf(body: TPrey): Vector3
	return body.At + UP * body.Height
end

-- A floor point `ahead` studs on from `at` along `way`, at the floor there (or at `at`'s floor where there is none).
local function floorAhead(at: Vector3, way: Vector3, ahead: number, floorY: number, floorAt: TFloorAt?): Vector3
	local spot = at + way * ahead
	local y = if floorAt then floorAt(spot.X, spot.Z, floorY) else Tune.FLAT_Y
	return Vector3.new(spot.X, y or floorY, spot.Z)
end

-- Plans shot number `count` of `gun` from the head at `origin` aimed at `aim` over `prey` (spent as it plans: each
-- body's Left falls by the blows planned onto it), into `out`. `floorAt` finds the floor where a landing is on no body
-- (nil: the tools' flat field at FLAT_Y). Its blows are `damageScale` times the gun's (a crit, the range's level).
function FrogCore.Plan(
	prey: { TPrey },
	origin: Vector3,
	aim: Vector3,
	count: number,
	gun: TData.TGun,
	floorAt: TFloorAt?,
	out: TPlan,
	damageScale: number?
)
	local isBull = FrogCore.IsBull(count, gun)
	local radius, squash, splash = FrogCore.Splash(gun, isBull)
	local scale = damageScale or 1
	squash *= scale
	splash *= scale
	local start = FrogCore.Start(origin, aim)
	local landings = out.Landings
	table.clear(landings)
	out.Start = start
	out.IsBull = isBull

	-- Its first body: the nearest to the aim that still stands.
	local current: TPrey? = nil
	local bestSq = Tune.FIRST_REACH * Tune.FIRST_REACH
	for _, body in prey do
		if body.Left <= 0 then continue end
		local dx, dz = body.At.X - aim.X, body.At.Z - aim.Z
		local distanceSq = dx * dx + dz * dz - body.Radius * body.Radius
		if distanceSq < bestSq then
			bestSq = distanceSq
			current = body
		end
	end
	local floorY = aim.Y
	if floorAt then floorY = floorAt(aim.X, aim.Z, aim.Y + 2) or aim.Y end
	local at = if current then topOf(current) else Vector3.new(aim.X, floorY, aim.Z)
	if current then floorY = current.At.Y end
	local beat = Tune.RELEASE + FrogCore.FlightSeconds(start, at, true, isBull)
	landings[1] = { Id = if current then current.Id else 0, At = at, Beat = beat }
	spend(prey, current, at, radius, squash, splash)

	local visited: { [TPrey]: true } = {}
	if current then visited[current] = true end
	local flatWay = Vector3.new(at.X - origin.X, 0, at.Z - origin.Z)
	local way = if flatWay.Magnitude > 1e-3 then flatWay.Unit else Vector3.new(0, 0, -1)
	local cone = math.cos(math.rad(Tune.HOP_CONE_DEG))
	local hopReach = Tune.HOP_REACH * PassivesCore.Area(gun)

	for landing = 2, Tune.HOPS do
		local fromShooter = Vector3.new(at.X - origin.X, 0, at.Z - origin.Z).Magnitude
		local best: TPrey? = nil
		local bestScore = -math.huge
		for _, body in prey do
			if visited[body] or body.Left <= 0 then continue end
			local offset = Vector3.new(body.At.X - at.X, 0, body.At.Z - at.Z)
			local distance = offset.Magnitude
			if distance < Tune.HOP_MIN or distance > hopReach then continue end
			if offset:Dot(way) < cone * distance then continue end
			local further = Vector3.new(body.At.X - origin.X, 0, body.At.Z - origin.Z).Magnitude
			if further < fromShooter - Tune.FURTHER_SLACK then continue end
			local score = crowdAt(prey, body.At, radius, body.Id) - math.abs(distance - Tune.HOP_IDEAL) / Tune.HOP_IDEAL
			if score > bestScore then
				bestScore = score
				best = body
			end
		end

		local nextAt: Vector3
		local nextBody: TPrey? = nil
		if best then
			nextBody = best
			nextAt = topOf(best)
			floorY = best.At.Y
		elseif current and current.Left > 0 then
			-- Nothing else in reach: the same body again.
			nextBody = current
			nextAt = topOf(current)
		else
			nextAt = floorAhead(at, way, Tune.HOP_IDEAL, floorY, floorAt)
			floorY = nextAt.Y
		end

		beat += Tune.SQUAT + FrogCore.FlightSeconds(at, nextAt, false, isBull)
		landings[landing] = { Id = if nextBody then nextBody.Id else 0, At = nextAt, Beat = beat }
		spend(prey, nextBody, nextAt, radius, squash, splash)

		local moved = Vector3.new(nextAt.X - at.X, 0, nextAt.Z - at.Z)
		if moved.Magnitude > 1e-3 then way = moved.Unit end
		if nextBody then visited[nextBody] = true end
		current = nextBody
		at = nextAt
	end

	-- The last hop, into the floor ahead with a plop.
	local plopAt = floorAhead(at, way, Tune.PLOP_STUDS, floorY, floorAt)
	out.PlopAt = plopAt
	out.PlopBeat = beat + Tune.SQUAT + Tune.PLOP_SECONDS * (if isBull then Tune.BULL_TIME else 1)
end

-- Where a shot's toad is between its beats, `age` seconds after the press: the flight it is on (1 the leap out, each
-- later one a hop off landing index - 1, HOPS + 1 the plop), and how far along it (0 to 1); a flight of 0 is its
-- launch still in the launcher, and nil once it has plopped. `isSitting` while it sits on a landing (`index` that
-- landing's, share 0).
function FrogCore.Phase(plan: TPlan, age: number): (number?, number, boolean)
	if age < Tune.RELEASE then return 0, 0, false end
	local landings = plan.Landings
	local leftAt = Tune.RELEASE
	for index, landing in landings do
		if age < landing.Beat then return index, (age - leftAt) / math.max(landing.Beat - leftAt, 1e-3), false end
		local offAt = landing.Beat + Tune.SQUAT
		if age < offAt then return index, 0, true end
		leftAt = offAt
	end
	if age < plan.PlopBeat then return #landings + 1, (age - leftAt) / math.max(plan.PlopBeat - leftAt, 1e-3), false end
	return nil, 1, false
end

return FrogCore
