-- The Bounce Pad's numbers, for both sides: its throw, how high and how long each bounce sends a body, what a landing
-- deals, and how a player bounces on it. A flung body's height is worked out from its seconds (Height), so one event
-- with a spot and a time says its whole flight and every client draws the one the server lands
-- (Client/Utils/flungBodies).
local BouncePadCore = {}

BouncePadCore.Tune = table.freeze({
	-- The ball of slime from the hands to its floor.
	FLIGHT_SPEED = 70,
	FLIGHT_SECONDS = NumberRange.new(0.3, 0.6),
	-- Bodies this far over or under its floor are on it, and this far past its rim.
	HEIGHT = 4,
	GRACE = 0.75,
	-- A body steps on: the pad gives under it this long, then throws, everyone on it by then; no sooner than GAP after its
	-- last throw.
	GIVE = 0.14,
	-- Its near edge, where its face is (this far out of its radius, this wide to either side of the way it looks), is kept
	-- clear for its owner to see it: who steps on there is thrown after GIVE_NEAR, off to the side between NEAR_ASIDE of
	-- it, never back on the pad, and nobody is thrown down within NEAR_CLEAR in front of it.
	NEAR_OUT = 0.35,
	NEAR_WIDE = math.rad(58),
	GIVE_NEAR = 0.05,
	NEAR_ASIDE = NumberRange.new(math.rad(75), math.rad(125)),
	NEAR_CLEAR = math.rad(38),
	GAP = 0.45,
	-- The most it throws at once.
	MOST = 40,
	-- Each slap of the pad (its landing, and a body it throws up again), of the ability's Damage.
	SLAP = 0.35,
	-- How often one body is thrown before it must come down off the pad, and by which bounce it is: seconds in the air, and
	-- what its landing deals.
	BOUNCES = 3,
	SECONDS = table.freeze({ 1.15, 1.45, 1.75 }),
	LAND = table.freeze({ 1, 1.5, 2.1 }),
	SECONDS_SPREAD = 0.13,
	-- What a landing deals to the bodies under it, of what the falling one takes.
	UNDER = 0.6,
	-- The fall of a flung body, studs a second squared: under half the crowd's own, so it is seen to hang and tumble.
	FALL = 92,
	-- Room kept under a roof, and the least a body goes up however low it is.
	ROOF_ROOM = 7,
	LEAST_HEIGHT = 5,
	-- Where one comes down: this share of them back on the pad (within RETURN_WITHIN of its radius; more of them the
	-- second time, or a third bounce is hardly ever seen), the rest this far past
	-- its rim, up to this far off straight out; the best of TRIES by whom it lands on, a boss worth BOSS bodies.
	RETURN = table.freeze({ 0.34, 0.5 }),
	RETURN_WITHIN = 0.6,
	OUT = NumberRange.new(2.5, 13),
	SIDEWAYS = math.rad(55),
	TRIES = 4,
	BOSS = 3,
	-- With a boss this near the pad's rim, this share of them are thrown at it.
	BOSS_WITHIN = 24,
	AT_BOSS = 0.45,
	-- A landing reaches bodies this far over or under its floor.
	LAND_HEIGHT = 5,
	-- A body that came down lies there this long before it is up, and walks this slowly meanwhile.
	LIE = 0.55,
	LIE_WALK = 0.08,
	-- A player on it: bounced on a jump, or coming down on it faster than FALLING. Up to HEIGHT_UP studs, HANG seconds
	-- there and back, steered at PACE times the walk.
	PLAYER_HEIGHT = 21,
	PLAYER_SECONDS = 1.35,
	PLAYER_PACE = 1.5,
	PLAYER_FALLING = 24,
})

local Tune = BouncePadCore.Tune

function BouncePadCore.FlightSeconds(studs: number): number
	return math.clamp(studs / Tune.FLIGHT_SPEED, Tune.FLIGHT_SECONDS.Min, Tune.FLIGHT_SECONDS.Max)
end

-- How far over its floor a body flung for `seconds` is at its top.
function BouncePadCore.Height(seconds: number): number
	return Tune.FALL * seconds * seconds / 8
end

-- The seconds of a flight `height` studs high.
function BouncePadCore.SecondsTo(height: number): number
	return math.sqrt(8 * math.max(height, Tune.LEAST_HEIGHT) / Tune.FALL)
end

-- How far over the straight line between its ends a flung body is, `share` of the way in time.
function BouncePadCore.Lift(height: number, share: number): number
	return height * 4 * share * (1 - share)
end

return table.freeze(BouncePadCore)
