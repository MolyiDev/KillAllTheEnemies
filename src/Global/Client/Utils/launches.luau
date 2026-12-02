-- The Spatula's swings and the bodies they send flying, as this client saw them (SpatulaCore's numbers, which the
-- server deals on), so a body it kills falls the way the server batted it: away from its swing, from a body flying
-- into it, or from where a flip's body came down. The kill reaches this client a round trip after the swing, so
-- each is kept for HOLD_SECONDS. A leaf: SpatulaController writes the swings, EnemiesController asks as a body falls
-- (Take) and hands back the corpse it threw (Fly), and SpatulaController draws every flight (OnFlying).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)

local launches = {}

local SpatulaTune = SpatulaCore.Tune

local Tune = table.freeze({
	HOLD_SECONDS = 0.9,
	-- A body this much past a swing's reach, or this many degrees outside its sector, is still its: the body was
	-- where the server saw it a moment ago.
	REACH_SLACK = 3,
	ANGLE_SLACK_DEG = 15,
	-- A body this many bowling radii from a flying one's line is its.
	BOWL_SLACK = 1.6,
	-- Bodies a chain throws, the swing's first: the server's bowl BOWL_GENERATIONS deep, so the last it kills fly too.
	GENERATIONS = SpatulaTune.BOWL_GENERATIONS + 1,
})

-- A swing seen: `Left` is how many more bodies it may have killed (the most it meets).
type TSwing = {
	Feet: Vector3,
	Way: Vector3,
	Reach: number,
	CosHalf: number,
	IsFlip: boolean,
	Left: number,
	Until: number,
}

-- A body thrown: its flight on os.clock, which generation of its chain, whether it is a flip's.
export type TLaunch = {
	Flight: SpatulaCore.TFlight,
	LeftAt: number,
	Generation: number,
	IsFlip: boolean,
}

local swings: { TSwing } = {}
local flying: { TLaunch } = {}
-- Where a flip's body came down a moment ago: its kills are thrown away from it.
local landings: { { At: Vector3, Until: number } } = {}

-- Called for every flight a body starts (with the corpse it is), to draw it. SpatulaController sets it.
launches.OnFlying = nil :: ((launch: TLaunch, corpse: any) -> ())?

local function prune(now: number)
	for index = #swings, 1, -1 do
		if swings[index].Until > now then continue end
		swings[index] = swings[#swings]
		swings[#swings] = nil
	end
	for index = #flying, 1, -1 do
		local launch = flying[index]
		if now - launch.LeftAt < launch.Flight.Seconds + Tune.HOLD_SECONDS then continue end
		flying[index] = flying[#flying]
		flying[#flying] = nil
	end
	for index = #landings, 1, -1 do
		if landings[index].Until > now then continue end
		landings[index] = landings[#landings]
		landings[#landings] = nil
	end
end

-- A swing number `count` from a holder whose feet are at `feet`, along the flat unit `way`, now.
function launches.Swing(feet: Vector3, way: Vector3, count: number)
	local now = os.clock()
	prune(now)
	local reach, cosHalf, most = SpatulaCore.Sector(count)
	swings[#swings + 1] = {
		Feet = feet,
		Way = way,
		Reach = reach + Tune.REACH_SLACK,
		CosHalf = math.cos(math.min(math.acos(cosHalf) + math.rad(Tune.ANGLE_SLACK_DEG), math.pi)),
		IsFlip = SpatulaCore.IsFlip(count),
		Left = most,
		Until = now + Tune.HOLD_SECONDS,
	}
end

-- Where a flip's body came down, now: what dies round it is thrown away from it.
function launches.Landed(at: Vector3)
	local now = os.clock()
	landings[#landings + 1] = { At = at, Until = now + Tune.HOLD_SECONDS }
end

local function fromSwing(feet: Vector3, now: number): TLaunch?
	for index = #swings, 1, -1 do
		local swing = swings[index]
		if swing.Left <= 0 then continue end
		local dx, dz = feet.X - swing.Feet.X, feet.Z - swing.Feet.Z
		if not SpatulaCore.InSector(dx, dz, 1, swing.Way.X, swing.Way.Z, swing.Reach, swing.CosHalf) then continue end
		swing.Left -= 1
		local way = SpatulaCore.Away(swing.Feet, feet, swing.Way)
		return { Flight = SpatulaCore.Bat(feet, way, swing.IsFlip), LeftAt = now, Generation = 1, IsFlip = swing.IsFlip }
	end
	return nil
end

local function fromFlying(feet: Vector3, now: number): TLaunch?
	local reachSq = (SpatulaTune.BOWL_RADIUS * Tune.BOWL_SLACK) ^ 2
	local best, bestSq = nil, reachSq
	local bestAt = Vector3.zero
	for _, launch in flying do
		if launch.IsFlip or launch.Generation >= Tune.GENERATIONS then continue end
		local flight = launch.Flight
		-- Where it was a moment ago (the kill comes a round trip after the blow): the nearest point of its way so far.
		local t = math.min(now - launch.LeftAt, flight.Seconds)
		local along = math.clamp((feet - flight.From):Dot(flight.Way) / flight.Speed, 0, t)
		local at = SpatulaCore.At(flight, along)
		local dx, dz = feet.X - at.X, feet.Z - at.Z
		if dx * dx + dz * dz < bestSq then
			best, bestSq, bestAt = launch, dx * dx + dz * dz, at
		end
	end
	if not best then return nil end
	local way = SpatulaCore.Deflect(best.Flight.Way, bestAt, feet)
	return { Flight = SpatulaCore.Bat(feet, way, false), LeftAt = now, Generation = best.Generation + 1, IsFlip = false }
end

local function fromLanding(feet: Vector3, now: number): TLaunch?
	local reachSq = (SpatulaTune.LAND_RADIUS + Tune.REACH_SLACK) ^ 2
	for _, landing in landings do
		local dx, dz = feet.X - landing.At.X, feet.Z - landing.At.Z
		if dx * dx + dz * dz > reachSq then continue end
		local way = SpatulaCore.Away(landing.At, feet, Vector3.new(dx, 0, dz))
		return { Flight = SpatulaCore.Bat(feet, way, false), LeftAt = now, Generation = 2, IsFlip = false }
	end
	return nil
end

-- The flight a body killed with its feet at `feet` takes, when a swing, a flying body or a flip's landing near it
-- this client saw killed it; nil when none did. A boss is never asked.
function launches.Take(feet: Vector3): TLaunch?
	if #swings == 0 and #flying == 0 and #landings == 0 then return nil end
	local now = os.clock()
	prune(now)
	return fromSwing(feet, now) or fromFlying(feet, now) or fromLanding(feet, now)
end

-- The corpse thrown on `launch` (EnemiesController's): its chain goes on from it, and it is drawn.
function launches.Fly(launch: TLaunch, corpse: any)
	flying[#flying + 1] = launch
	local onFlying = launches.OnFlying
	if onFlying then onFlying(launch, corpse) end
end

return launches
