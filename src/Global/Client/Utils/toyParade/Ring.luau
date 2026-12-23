-- The ring the toys stand in round their wearer, and the way back along what was walked: where a hop or a flight may
-- land. Always a floor the wearer could have stepped to, on this wearer's side of any other near by, and never through
-- them.
local Kit = require(script.Parent.Kit)

local TAU = math.pi * 2

-- Studs, on a body of an avatar's own size.
local Tune = table.freeze({
	RADIUS = 3.9,
	-- How much of a bigger body's growth the ring takes, and how far from its middle the body fills.
	RADIUS_GROWS = 1.7,
	BODY = 2.35,
	-- A floor this far over or under the wearer's is no floor of the ring's.
	STEP = 2.6,
	-- The floor this far to either side is looked at too, and one up to STEP_UP higher is stood on instead.
	EDGE = 0.5,
	STEP_UP = 1.4,
	-- A floor whose normal is more upright than this is level.
	LEVEL = 0.995,
	-- The ring keeps this side of the line half way to another wearer, and this clear of its own.
	MARGIN = 0.95,
	CLEARANCE = 0.3,
	-- A place with no floor is looked for again this share of the way out.
	PULLED_IN = 0.78,
	-- A hop toward a place far round the ring goes this much of it at a time.
	REACH = 2.6,
	-- A footprint is kept every so far, so many of them.
	CRUMB = 0.7,
	CRUMBS = 40,
	-- In line behind a wearer on the move: the first toy so far behind, each the next so far behind it.
	LINE_FIRST = 4.9,
	LINE_GAP = 1.75,
	-- The places looked at for whether there is room.
	PLACES = 6,
})

export type TRing = {
	-- What is under the wearer, however high they jump or ride, and the ring's middle: left where they set off from.
	Floor: Vector3,
	Centre: Vector3,
	Radius: number,
	Body: number,
	-- The bearing of the first toy's place.
	Turn: number,
	-- The floor walked over, the latest last.
	Crumbs: { Vector3 },
}

local Ring = { REACH = Tune.REACH, STEP = Tune.STEP }

local function flat(way: Vector3): Vector3
	return Vector3.new(way.X, 0, way.Z)
end

local function toward(bearing: number): Vector3
	return Vector3.new(math.sin(bearing), 0, math.cos(bearing))
end

function Ring.New(floor: Vector3, scale: number, turn: number): TRing
	return {
		Floor = floor,
		Centre = floor,
		Radius = Tune.RADIUS + Tune.RADIUS_GROWS * (scale - 1),
		Body = Tune.BODY * scale,
		Turn = turn,
		Crumbs = {},
	}
end

-- The bearing of the place of toy `index` of `count`.
function Ring.Bearing(ring: TRing, index: number, count: number): number
	return ring.Turn + (index - 1) * TAU / count
end

-- The floor by `at` as the wearer at height `nearY` could have stepped to it, and its lean; nil for a drop, a wall or a
-- step too tall. On a slope the toy leans with it; across a step it stands on the higher tread, never sunk in it.
function Ring.Footing(at: Vector3, nearY: number, way: Vector3?): (Vector3?, Vector3)
	local y, up = Kit.Floor(at, nearY)
	if not y or math.abs(y - nearY) > Tune.STEP then return nil, Vector3.yAxis end
	if up.Y > Tune.LEVEL then
		local side = (if way and way.Magnitude > 0.1 then way.Unit else Vector3.zAxis) * Tune.EDGE
		local ahead = Kit.Floor(at + side, nearY)
		if ahead and ahead > y and ahead - y < Tune.STEP_UP then y = ahead end
		local behind = Kit.Floor(at - side, nearY)
		if behind and behind > y and behind - y < Tune.STEP_UP then y = behind end
	end

	return Vector3.new(at.X, y, at.Z), up
end

-- `at` moved to this wearer's side of every other near by, and out of its own body.
local function keepToOwn(ring: TRing, at: Vector3, others: { Vector3 }): Vector3
	local centre = ring.Centre
	for _, other in others do
		local way = flat(other - centre)
		local far = way.Magnitude
		if far < 0.1 or far > ring.Radius * 2 + 4 then continue end
		way /= far
		local over = flat(at - centre):Dot(way) - (far / 2 - Tune.MARGIN)
		if over > 0 then
			at -= way * over
		end
	end
	local off = flat(at - centre)
	local least = ring.Body + Tune.CLEARANCE
	if off.Magnitude >= least then return at end

	return centre + (if off.Magnitude > 0.05 then off.Unit else Vector3.zAxis) * least
end

-- The ring's place at `bearing` with a floor under it and no wall before it, and that floor's lean: pulled in toward
-- the wearer when there is none further out.
function Ring.Place(ring: TRing, bearing: number, others: { Vector3 }): (Vector3?, Vector3)
	local centre, way = ring.Centre, toward(bearing)
	local out = keepToOwn(ring, centre + way * ring.Radius, others)
	local place, up = Ring.Footing(out, centre.Y, way)
	if place and Kit.Clear(centre, place) then return place, up end

	place, up = Ring.Footing(keepToOwn(ring, centre + way * (ring.Radius * Tune.PULLED_IN), others), centre.Y, way)
	if place and Kit.Clear(centre, place) then return place, up end

	return nil, Vector3.yAxis
end

-- Whether Place would find one at `at`, for less: a step's edges only move it up.
local function isOpen(ring: TRing, at: Vector3): boolean
	local y = Kit.Floor(at, ring.Centre.Y)
	return y ~= nil and math.abs(y - ring.Centre.Y) <= Tune.STEP and Kit.Clear(ring.Centre, at)
end

-- Whether at least `least` of the PLACES round the ring can be stood on. Stops looking once it is known: each is up to
-- four rays.
function Ring.HasRoom(ring: TRing, others: { Vector3 }, least: number): boolean
	local found = 0
	for index = 1, Tune.PLACES do
		local out = toward(index / Tune.PLACES * TAU) * ring.Radius
		if
			isOpen(ring, keepToOwn(ring, ring.Centre + out, others))
			or isOpen(ring, keepToOwn(ring, ring.Centre + out * Tune.PULLED_IN, others))
		then
			found += 1
			if found >= least then return true end
		elseif found + Tune.PLACES - index < least then
			return false
		end
	end

	return false
end

-- One hop's worth of the way round the ring from `from` to the place at `bearing`, `far` off; nil with no floor there.
function Ring.Toward(ring: TRing, from: Vector3, bearing: number, far: number, others: { Vector3 }): (Vector3?, Vector3)
	local off = flat(from - ring.Centre)
	local now = math.atan2(off.X, off.Z)
	local turn = (bearing - now + math.pi) % TAU - math.pi
	local share = math.min(1, Tune.REACH / far)
	local out = math.max(off.Magnitude + (ring.Radius - off.Magnitude) * share, ring.Body + 1.1)
	local most = Tune.REACH / math.max(out, 2)
	local way = toward(now + math.clamp(turn, -most, most))

	return Ring.Footing(keepToOwn(ring, ring.Centre + way * out, others), ring.Centre.Y, off)
end

-- Where a hop from `from` to `to` lands so as not to pass through whoever stands at `centre`: round them, a hop at a
-- time.
function Ring.Around(from: Vector3, to: Vector3, centre: Vector3, room: number): Vector3
	local way = flat(to - from)
	local far = way.Magnitude
	if far < 0.1 then return to end
	way /= far
	local near = from + way * math.clamp((centre - from):Dot(way), 0, far)
	local off = flat(near - centre)
	if off.Magnitude >= room then return to end
	local side = Vector3.new(-way.Z, 0, way.X)
	if off:Dot(side) < 0 then side = -side end

	return centre + side * (room + 0.5)
end

-- Keeps the floor the wearer is on as one walked over.
function Ring.Tread(ring: TRing)
	local crumbs = ring.Crumbs
	local last = crumbs[#crumbs]
	if last and (ring.Floor - last).Magnitude <= Tune.CRUMB then return end
	table.insert(crumbs, ring.Floor)
	if #crumbs > Tune.CRUMBS then table.remove(crumbs, 1) end
end

-- The point `far` studs back along the way walked and which way it was walked (nil: not that far yet).
local function behind(ring: TRing, far: number): (Vector3?, Vector3)
	local at = ring.Floor
	for index = #ring.Crumbs, 1, -1 do
		local crumb = ring.Crumbs[index]
		local step = (at - crumb).Magnitude
		if step >= far then
			local way = (at - crumb) / math.max(step, 1e-3)
			return at - way * far, way
		end
		far -= step
		at = crumb
	end

	return nil, Vector3.zero
end

-- The place of toy `index` in line behind the wearer, `spread` of the line's whole gaps, and which way the line goes;
-- nil while they have not walked that far.
function Ring.InLine(ring: TRing, index: number, spread: number): (Vector3?, Vector3)
	return behind(ring, Tune.LINE_FIRST + (index - 1) * Tune.LINE_GAP * spread)
end

return table.freeze(Ring)
