--!native
-- Where a shot that bursts does most (a rocket, a grenade, a fireball, a flask, a Potion Toss): the body to send it at
-- among the drawn bodies near the aim (GunsCore.TBodies), counting what its burst would reach where it would really
-- burst: a straight shot on the first body in its way, a lobbed gun's shot where its own flight takes it (GunsCore.Lob:
-- the grenade's and the flask's are all but straight, measured by tools/lune/areaaim.luau), anything else on its spot. A body under the crosshair
-- stays in the burst; between spots worth the same, the one nearer the aim wins. Pure: the client gathers the bodies
-- and asks, and the server deals wherever the shot lands, as it does for any aim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local AreaAimCore = {}

-- Called for every spot weighed: kept in locals (a call into another module is not inlined).
local castBodies = GunsCore.CastBodies
local traceLob = GunsCore.Lob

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
	-- A lobbed gun (TGun.Lob) whose shot it is, traced through CastLob (the bodies, then the arena): where its flight
	-- really bursts. Nil for anything else.
	Lob: TData.TGun?,
	CastLob: GunsCore.TLobCast?,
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

-- Where a shot sent at body `index` bursts (where it touches what stops it, at that body's floor): a straight one on
-- the first body in its way, a lobbed gun's where its flight ends, anything else on that body's middle.
local function burstOf(shot: TAreaShot, index: number): Vector3
	local bodies = shot.Bodies
	local point = AreaAimCore.Point(bodies, index)
	local lob, castLob = shot.Lob, shot.CastLob
	if lob and castLob then
		local path = traceLob(lob, shot.Origin, point, castLob)
		local body = path.Body
		return if body > 0 then Vector3.new(path.At.X, bodies.FloorY[body], path.At.Z) else path.At
	end
	if shot.IsStraight then
		local offset = point - shot.Origin
		local length = offset.Magnitude
		if length > 1e-3 then
			local unit = offset / length
			local body, distance = castBodies(bodies, shot.Origin, unit, length, AreaAimCore.Tune.PAD, -1)
			if body > 0 then
				local touch = shot.Origin + unit * distance
				return Vector3.new(touch.X, bodies.FloorY[body], touch.Z)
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
