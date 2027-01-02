-- The Spatula's swings and the bodies they send flying, as this client saw them (SpatulaCore's numbers, which the
-- server deals on), so a body it kills falls the way the server batted it: away from its swing, from a body flying
-- into it, or from where a flip's body came down. The kill reaches this client a round trip after the swing, so
-- each is kept for HOLD_SECONDS. A leaf: SpatulaController writes the swings, EnemiesController asks as a body falls
-- (Take) and hands back the corpse it threw (Fly), and SpatulaController draws every flight (OnFlying).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local TData = require(ReplicatedStorage.Types.TData)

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

-- A swing seen: `Left` is how many more bodies it may have killed (the most it meets); `Gun` as its holder has it,
-- whose reaches its whole chain keeps.
type TSwing = {
	Gun: TData.TGun?,
	Feet: Vector3,
	Way: Vector3,
	Reach: number,
	CosHalf: number,
	IsFlip: boolean,
	Left: number,
	Until: number,
}

-- A body thrown: its flight on os.clock, which generation of its chain, whether it is a flip's, and its swing's gun.
export type TLaunch = {
	Swing: TData.TGun?,
	Flight: SpatulaCore.TFlight,
	LeftAt: number,
	Generation: number,
	IsFlip: boolean,
	-- Thrown by its own weapon (Thrown), not batted: no chain, no trail.
	IsThrown: boolean?,
}

-- A thrown body's fall, studs a second squared (the films' own).
local THROWN_GRAVITY = 95

type TBurst = { Left: number, Emit: (...any) -> (), With: any }
local bursts: { TBurst } = {}
local swings: { TSwing } = {}
local flying: { TLaunch } = {}
-- Where a flip's body came down a moment ago: its kills are thrown away from it.
local landings: { { At: Vector3, Gun: TData.TGun?, Radius: number, Until: number } } = {}

-- Called for every flight a body starts (with the corpse it is), to draw it. SpatulaController sets it.
launches.OnFlying = nil :: ((launch: TLaunch, corpse: any) -> ())?
-- How a body somebody killed leaves, for a weapon that says so (SpecialMeleeController sets it): the throw it takes, and
-- whether it bursts on the spot (true), never does (false) or as its blow has it (nil), and whether it goes down the
-- weapon's own mouth with no bricks of its own (true). `damage`: the killing blow's.
launches.Ask = nil :: ((killerId: number, feet: Vector3, damage: number) -> (TLaunch?, boolean?, boolean?))?
-- The same asked of every other weapon that says so, first (a controller adds its own as it starts): nil, nil passes it on.
launches.Asks = {} :: { (killerId: number, feet: Vector3, damage: number) -> (TLaunch?, boolean?, boolean?) }
-- Whether a blow by `attackerId` throws no hit bricks off body `id` now: a weapon that hurts many times a second
-- (SpecialMeleeController sets it).
launches.IsQuiet = nil :: ((id: number, attackerId: number) -> boolean)?
-- How long after a body is broken by its weapon (Ask) its burst comes, set by Ask as it answers.
launches.BurstDelay = 0
-- The last kill told of, for whoever drops its body: EnemiesController writes it.
launches.KillDamage = 0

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

-- A swing number `count` of `gun` (as its holder has it) from a holder whose feet are at `feet`, along the flat unit
-- `way`, now.
function launches.Swing(feet: Vector3, way: Vector3, count: number, gun: TData.TGun?)
	local now = os.clock()
	prune(now)
	local reach, cosHalf, most = SpatulaCore.Sector(count, gun)
	swings[#swings + 1] = {
		Gun = gun,
		Feet = feet,
		Way = way,
		Reach = reach + Tune.REACH_SLACK,
		CosHalf = math.cos(math.min(math.acos(cosHalf) + math.rad(Tune.ANGLE_SLACK_DEG), math.pi)),
		IsFlip = SpatulaCore.IsFlip(count, gun),
		Left = most,
		Until = now + Tune.HOLD_SECONDS,
	}
end

-- Where a flip's body of a swing of `gun` came down, now: what dies round it is thrown away from it.
function launches.Landed(at: Vector3, gun: TData.TGun?)
	local now = os.clock()
	landings[#landings + 1] =
		{ At = at, Gun = gun, Radius = SpatulaCore.LandRadius(gun), Until = now + Tune.HOLD_SECONDS }
end

local function fromSwing(feet: Vector3, now: number): TLaunch?
	for index = #swings, 1, -1 do
		local swing = swings[index]
		if swing.Left <= 0 then continue end
		local dx, dz = feet.X - swing.Feet.X, feet.Z - swing.Feet.Z
		if not SpatulaCore.InSector(dx, dz, 1, swing.Way.X, swing.Way.Z, swing.Reach, swing.CosHalf) then continue end
		swing.Left -= 1
		local way = SpatulaCore.Away(swing.Feet, feet, swing.Way)
		return {
			Swing = swing.Gun,
			Flight = SpatulaCore.Bat(feet, way, swing.IsFlip),
			LeftAt = now,
			Generation = 1,
			IsFlip = swing.IsFlip,
		}
	end
	return nil
end

local function fromFlying(feet: Vector3, now: number): TLaunch?
	local best, bestSq = nil, math.huge
	local bestAt = Vector3.zero
	for _, launch in flying do
		if launch.IsFlip or launch.Generation >= Tune.GENERATIONS then continue end
		local flight = launch.Flight
		-- Where it was a moment ago (the kill comes a round trip after the blow): the nearest point of its way so far.
		local t = math.min(now - launch.LeftAt, flight.Seconds)
		local along = math.clamp((feet - flight.From):Dot(flight.Way) / flight.Speed, 0, t)
		local at = SpatulaCore.At(flight, along)
		local dx, dz = feet.X - at.X, feet.Z - at.Z
		local distanceSq = dx * dx + dz * dz
		-- Each within its own swing's bowling reach.
		local bowlRadius = SpatulaCore.Bowl(launch.Swing)
		if distanceSq < (bowlRadius * Tune.BOWL_SLACK) ^ 2 and distanceSq < bestSq then
			best, bestSq, bestAt = launch, distanceSq, at
		end
	end
	if not best then return nil end
	local way = SpatulaCore.Deflect(best.Flight.Way, bestAt, feet)
	return {
		Swing = best.Swing,
		Flight = SpatulaCore.Bat(feet, way, false),
		LeftAt = now,
		Generation = best.Generation + 1,
		IsFlip = false,
	}
end

local function fromLanding(feet: Vector3, now: number): TLaunch?
	for _, landing in landings do
		local dx, dz = feet.X - landing.At.X, feet.Z - landing.At.Z
		if dx * dx + dz * dz > (landing.Radius + Tune.REACH_SLACK) ^ 2 then continue end
		local way = SpatulaCore.Away(landing.At, feet, Vector3.new(dx, 0, dz))
		return {
			Swing = landing.Gun,
			Flight = SpatulaCore.Bat(feet, way, false),
			LeftAt = now,
			Generation = 2,
			IsFlip = false,
		}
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

-- A throw of its own from `feet` at `velocity` (studs a second), no swing's: nothing is bowled over by it.
function launches.Thrown(feet: Vector3, velocity: Vector3): TLaunch
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	return {
		Swing = nil,
		Flight = {
			From = feet,
			Way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis,
			Speed = flat.Magnitude,
			Up = velocity.Y,
			Gravity = THROWN_GRAVITY,
			Seconds = 2 * math.max(velocity.Y, 0) / THROWN_GRAVITY,
		},
		LeftAt = os.clock(),
		Generation = Tune.GENERATIONS,
		IsFlip = false,
		IsThrown = true,
	}
end

-- What killed a body with its feet at `feet` does with it (Ask): nil, nil when nobody says.
function launches.AskOf(killerId: number?, feet: Vector3): (TLaunch?, boolean?, boolean?)
	if not killerId or killerId == 0 then return nil, nil, nil end
	for _, own in launches.Asks do
		local launch, breaks, isEaten = own(killerId, feet, launches.KillDamage)
		if launch or breaks ~= nil then return launch, breaks, isEaten end
	end
	local ask = launches.Ask
	if not ask then return nil, nil, nil end
	return ask(killerId, feet, launches.KillDamage)
end

-- Whether the burst of a body that `breaks` is held back for its weapon's own beat (BurstDelay): `emit` is then called with
-- the rest once it is due (StepBursts, each frame while a special melee weapon is about).
function launches.HoldBurst(breaks: boolean?, emit: (...any) -> (), ...: any): boolean
	if not breaks or launches.BurstDelay <= 0 then return false end
	table.insert(bursts, { Left = launches.BurstDelay, Emit = emit, With = table.pack(...) })
	return true
end

function launches.StepBursts(dt: number)
	for index = #bursts, 1, -1 do
		local burst = bursts[index]
		burst.Left -= dt
		if burst.Left > 0 then continue end
		table.remove(bursts, index)
		burst.Emit(table.unpack(burst.With, 1, burst.With.n))
	end
end

-- The corpse thrown on `launch` (EnemiesController's): its chain goes on from it, and it is drawn.
function launches.Fly(launch: TLaunch, corpse: any)
	if launch.IsThrown then return end
	flying[#flying + 1] = launch
	local onFlying = launches.OnFlying
	if onFlying then onFlying(launch, corpse) end
end

return launches
