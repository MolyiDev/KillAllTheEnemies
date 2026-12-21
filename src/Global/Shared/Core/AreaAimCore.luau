--!native
-- Where a shot that bursts does most (a rocket, a grenade, a fireball, a flask, a Potion Toss): the body to send it at
-- among the drawn bodies near the aim (GunsCore.TBodies), counting what its burst would reach where it would really
-- burst: a straight shot on the first body in its way, a lobbed gun's shot where its own flight takes it (GunsCore.Lob:
-- the grenade's and the flask's are all but straight, measured by tools/lune/areaaim.luau), anything else on its spot.
-- A body under the crosshair stays in the burst; between spots worth the same, the one nearer the aim wins. Pure: the
-- client gathers the bodies and asks, and the server deals wherever the shot lands, as it does for any aim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local AreaAimCore = {}

-- Called for every spot weighed: kept in locals (a call into another module is not inlined).
local castBodies = GunsCore.CastBodies
local traceLob = GunsCore.Lob
local lobPoint = GunsCore.LobPoint

AreaAimCore.Tune = table.freeze({
	-- A body counts as reached when its middle is within EDGE of the burst's radius across the floor (what is drawn
	-- and dealt reaches a little past it: a body on the very edge may be missed) and its feet within HEIGHT of the
	-- burst's floor.
	EDGE = 0.85,
	HEIGHT = 6,
	-- A spot is looked for among the bodies within the burst's radius and REACH more of the aim (across the floor).
	REACH = 8,
	-- What a spot's worth loses for its distance from the aim, at most DRIFT of a body (at REACH plus the radius out),
	-- and what the body under the crosshair gains, so a spot is moved off it only for more bodies.
	DRIFT = 0.6,
	AIMED = 0.35,
	-- A straight shot's way to a spot is looked along this wide (a body's own radius on top).
	PAD = 0.3,
	-- How many of a lob's steps one ray looks through the arena for, only a stretch it meets something in then looked at
	-- step by step (a grenade's way is all but straight over them).
	LOB_AHEAD = 4,
	-- The best few spots are checked for a wall in the way, best first.
	CHECKS = 4,
})

export type TAreaShot = {
	Bodies: GunsCore.TBodies,
	-- Where the shot leaves, and how far it reaches.
	Origin: Vector3,
	Range: number,
	-- Where the crosshair is (on the arena, or on a body), and the body under it (its index, 0 for none).
	Aim: Vector3,
	Aimed: number,
	-- The burst's radius.
	Radius: number,
	-- How far from the aim a spot is looked for (across the floor); nil for the burst's radius and Tune.REACH.
	Reach: number?,
	-- It flies straight (bursting on the first body in its way), or comes down on its spot.
	IsStraight: boolean,
	-- A lobbed gun (TGun.Lob) whose shot it is, its flight traced against the bodies (each LobPad wider, nil for none)
	-- and the arena (CastArena: what a ray meets and how far, its own length for nothing): where it really bursts. Nil
	-- for anything else.
	Lob: TData.TGun?,
	LobPad: number?,
	CastArena: ((from: Vector3, offset: Vector3) -> (RaycastResult?, number))?,
	-- How far a ray goes before the arena stops it (its whole length when nothing does).
	CastWall: (origin: Vector3, vector: Vector3) -> number,
}

-- Scratch, reused: the spots looked at and what each is worth.
local spots: { number } = {}
local worths: { number } = {}
local bursts: { Vector3 } = {}

-- Where a shot is sent at body `index`: its middle.
function AreaAimCore.Point(bodies: GunsCore.TBodies, index: number): Vector3
	return Vector3.new(bodies.X[index], bodies.FloorY[index] + bodies.Height[index] * 0.6, bodies.Z[index])
end

-- How many of the bodies a burst of `radius` at `at` (on the floor) reaches.
local function reached(bodies: GunsCore.TBodies, at: Vector3, radius: number): number
	local tune = AreaAimCore.Tune
	local xs, zs, floors = bodies.X, bodies.Z, bodies.FloorY
	local reachSq = (radius * tune.EDGE) * (radius * tune.EDGE)
	local count = 0
	for index = 1, bodies.Count do
		local dx, dz = xs[index] - at.X, zs[index] - at.Z
		if dx * dx + dz * dz > reachSq or math.abs(floors[index] - at.Y) > tune.HEIGHT then continue end
		count += 1
	end

	return count
end

-- The bodies a shot from one point toward another can meet at all, whatever its height: those the upright plane through
-- both goes through. Each spot is weighed by a flight of its own, and against every body drawn that was most of a lobbed
-- shot's cost (performance/19-actors.md).
local lane = GunsCore.NewBodies()
local laneIndex: { number } = {}
local laneFrom, laneSide = Vector3.zero, Vector3.zero
-- How far off its plane a flight still counts as in it, and how much wider the plane gathers.
local LANE_OFF, LANE_WIDER = 0.05, 0.1

local function gatherLane(bodies: GunsCore.TBodies, origin: Vector3, point: Vector3, pad: number)
	local wayX, wayZ = point.X - origin.X, point.Z - origin.Z
	local length = math.sqrt(wayX * wayX + wayZ * wayZ)
	-- Straight up or down: no plane, so every body.
	local sideX, sideZ = 0, 0
	if length > 1e-3 then
		sideX, sideZ = -wayZ / length, wayX / length
	end
	laneFrom, laneSide = origin, Vector3.new(sideX, 0, sideZ)

	local xs, zs, radii, floors, heights = bodies.X, bodies.Z, bodies.Radius, bodies.FloorY, bodies.Height
	local fromX, fromZ = origin.X, origin.Z
	local count = 0
	for index = 1, bodies.Count do
		local off = (xs[index] - fromX) * sideX + (zs[index] - fromZ) * sideZ
		local reach = radii[index] + pad + LANE_WIDER
		if off > reach or off < -reach then continue end
		count += 1
		laneIndex[count] = index
		lane.X[count], lane.Z[count] = xs[index], zs[index]
		lane.FloorY[count], lane.Height[count], lane.Radius[count] = floors[index], heights[index], radii[index]
	end
	lane.Count = count
end

-- What the shot whose lob laneCast is tracing asks it of.
local lobShot: TAreaShot? = nil
-- The leg its arena was last looked ahead on, how far along it (seconds) the way is known to be clear, and how far it is
-- being looked at step by step.
local aheadLeg: GunsCore.TLobLeg? = nil
local clearTo, slowTo = 0, 0

-- A lob's cast (GunsCore.TLobCast): the arena, then the bodies nearer than what it met.
local function laneCast(
	from: Vector3,
	offset: Vector3,
	leg: GunsCore.TLobLeg,
	t: number
): (number?, RaycastResult?, number)
	local shot = lobShot :: TAreaShot
	local length = offset.Magnitude
	if length < 1e-6 then return nil, nil, 0 end
	local castArena = shot.CastArena :: (Vector3, Vector3) -> (RaycastResult?, number)

	if leg ~= aheadLeg then
		aheadLeg, clearTo, slowTo = leg, 0, 0
	end
	if t >= clearTo - 1e-6 and t >= slowTo - 1e-6 then
		local ahead = t + AreaAimCore.Tune.LOB_AHEAD * GunsCore.Tune.LOB_STEP
		local lob = (shot.Lob :: TData.TGun).Lob :: TData.TGunLob
		if castArena(from, lobPoint(leg, lob.Gravity, ahead) - from) then
			slowTo = ahead
		else
			clearTo = ahead
		end
	end
	local wall, wallDistance = nil, length
	if t < slowTo - 1e-6 then
		wall, wallDistance = castArena(from, offset)
	end

	-- A bounce off a wall leaves the plane: then any body can be in the way.
	local off = from - laneFrom
	local isInLane = math.abs(off:Dot(laneSide)) < LANE_OFF and math.abs((off + offset):Dot(laneSide)) < LANE_OFF
	local among = if isInLane then lane else shot.Bodies
	local body, distance = castBodies(among, from, offset / length, wallDistance, shot.LobPad or 0, -1)
	if body > 0 then return distance, nil, if isInLane then laneIndex[body] else body end
	if wall then return wallDistance, wall, 0 end
	return nil, nil, 0
end

-- Where a shot sent at body `index` bursts (where it touches what stops it, at that body's floor): a straight one on
-- the first body in its way, a lobbed gun's where its flight ends, anything else on that body's middle.
local function burstOf(shot: TAreaShot, index: number): Vector3
	local bodies = shot.Bodies
	local point = AreaAimCore.Point(bodies, index)
	local lob = shot.Lob
	if lob and shot.CastArena then
		gatherLane(bodies, shot.Origin, point, shot.LobPad or 0)
		lobShot, aheadLeg = shot, nil
		local path = traceLob(lob, shot.Origin, point, laneCast)
		local body = path.Body
		return if body > 0 then Vector3.new(path.At.X, bodies.FloorY[body], path.At.Z) else path.At
	end
	if shot.IsStraight then
		local offset = point - shot.Origin
		local length = offset.Magnitude
		if length > 1e-3 then
			local unit = offset / length
			gatherLane(bodies, shot.Origin, point, AreaAimCore.Tune.PAD)
			local body, distance = castBodies(lane, shot.Origin, unit, length, AreaAimCore.Tune.PAD, -1)
			if body > 0 then
				local touch = shot.Origin + unit * distance
				return Vector3.new(touch.X, lane.FloorY[body], touch.Z)
			end
		end
	end
	return Vector3.new(bodies.X[index], bodies.FloorY[index], bodies.Z[index])
end

-- The body to send `shot` at (its index) and how many bodies its burst reaches there; 0 and 0 for none near the aim.
function AreaAimCore.Best(shot: TAreaShot): (number, number)
	local tune = AreaAimCore.Tune
	local bodies = shot.Bodies
	local xs, zs = bodies.X, bodies.Z
	local aim, origin = shot.Aim, shot.Origin
	local radius = shot.Radius
	local look = shot.Reach or (radius + tune.REACH)
	local rangeSq = shot.Range * shot.Range
	local aimed = shot.Aimed
	local edgeSq = (radius * tune.EDGE) * (radius * tune.EDGE)
	local count = 0

	table.clear(spots)
	table.clear(worths)
	table.clear(bursts)
	for index = 1, bodies.Count do
		local dx, dz = xs[index] - aim.X, zs[index] - aim.Z
		local fromAim = math.sqrt(dx * dx + dz * dz)
		if fromAim > look and index ~= aimed then continue end
		local ox, oz = xs[index] - origin.X, zs[index] - origin.Z
		if ox * ox + oz * oz > rangeSq then continue end
		local burst = burstOf(shot, index)
		-- The body under the crosshair stays in the burst.
		if aimed > 0 then
			local ax, az = xs[aimed] - burst.X, zs[aimed] - burst.Z
			if ax * ax + az * az > edgeSq then continue end
		end
		local bx, bz = burst.X - aim.X, burst.Z - aim.Z
		local isOnAimed = aimed > 0 and math.abs(xs[aimed] - burst.X) + math.abs(zs[aimed] - burst.Z) < 0.5
		local worth = reached(bodies, burst, radius)
			- tune.DRIFT * math.min(math.sqrt(bx * bx + bz * bz) / look, 1)
			+ (if isOnAimed then tune.AIMED else 0)
		count += 1
		spots[count] = index
		worths[count] = worth
		bursts[count] = burst
	end
	if count == 0 then return 0, 0 end

	-- The best few, best first, the first with no wall between the shot and its spot.
	for _ = 1, math.min(tune.CHECKS, count) do
		local best, bestWorth = 0, -math.huge
		for slot = 1, count do
			if worths[slot] > bestWorth then
				best, bestWorth = slot, worths[slot]
			end
		end
		if best == 0 then break end
		worths[best] = -math.huge
		local index = spots[best]
		local point = AreaAimCore.Point(bodies, index)
		local offset = point - origin
		if shot.CastWall(origin, offset) >= offset.Magnitude - 0.5 then
			return index, reached(bodies, bursts[best], radius)
		end
	end

	return 0, 0
end

return AreaAimCore
