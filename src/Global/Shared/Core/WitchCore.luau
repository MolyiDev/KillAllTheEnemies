-- The Witch's numbers and shapes both sides agree on (PlanAbilities.md, Witch): a Potion Toss bottle's flight, a
-- Cauldron's fall and boil, a Midnight Ride's mount, height, steering and first pass. The server heals and boils by
-- them; every client draws by them.
local WitchCore = {}

WitchCore.Potion = table.freeze({
	-- A bottle's flight: FLIGHT_MIN seconds and FLIGHT_PER_STUD more a stud of the way, at most FLIGHT_MAX, on an arc
	-- APEX_MIN plus APEX_PER_STUD of the way over the straight line.
	FLIGHT_MIN = 0.4,
	FLIGHT_PER_STUD = 1 / 110,
	FLIGHT_MAX = 0.85,
	APEX_MIN = 2.5,
	APEX_PER_STUD = 0.14,
	-- The second bottle of an empowered throw leaves this long after the first.
	TWIN_DELAY = 0.12,
	-- A teammate counts as hurt below this share of their health: at or over it the press picks the nearest instead.
	HURT_BELOW = 0.995,
	-- The aim point on the floor within SELF_REACH of the Witch's feet (looking down at them, SELF_HEIGHT over or under
	-- them at most) throws the bottle at her.
	SELF_REACH = 3.5,
	SELF_HEIGHT = 2.5,
	-- Its smash heals every player and structure in its splash (BlastRadius) by how near: all of the ability's Heal
	-- within FULL_REACH of where it smashes (a structure's edge), falling evenly to EDGE_SHARE of it at the splash's
	-- edge (the user's, 2026-12-08).
	FULL_REACH = 1.5,
	EDGE_SHARE = 0.25,
	-- How far over a body's root the bottle smashes (its chest), and over a structure's foot at most (its middle if
	-- lower).
	CHEST = 0.6,
	STRUCTURE_UP = 3,
	-- Its splash burns no monster whose feet are further than SPLASH_HEIGHT over or under the teammate's root, and
	-- shoves each it burns SPLASH_SHOVE studs back from them.
	SPLASH_HEIGHT = 8,
	SPLASH_SHOVE = 4,
	-- Aimed: the client sends the point where the crosshair's ray goes into the body it is on (a ray meets only the
	-- arena, so without one the point is past what is aimed at). A body the aim point is on (within ON_BODY of its
	-- shape) comes first, then the first whose middle the line from the Witch's head (HEAD_UP over her root) to the aim
	-- point passes within AIM_WIDTH of (plus its half width), then one within the ability's Radius of the aim point.
	HEAD_UP = 1.5,
	ON_BODY = 1,
	AIM_WIDTH = 2,
	-- A body's middle over its feet and its height when its shape is unknown, and an avatar's root over its feet.
	BODY_MIDDLE = 2.5,
	BODY_HEIGHT = 5,
	ROOT_UP = 3,
})

WitchCore.Cauldron = table.freeze({
	-- It falls from DROP_HEIGHT studs over its spot for its ability's FlightSeconds (DROP if none).
	DROP = 0.55,
	DROP_HEIGHT = 34,
	-- Every HEAL_TICK seconds teammates in the ring are healed; every BOIL_TICK the monsters in it are boiled, tossed
	-- up at SPIT_UP and thrown out past the ring by SPIT_PAST studs (a boss is boiled where it stands).
	HEAL_TICK = 0.5,
	BOIL_TICK = 1,
	SPIT_UP = 32,
	SPIT_PAST = 4,
	-- The landing's blow is this many times the boil's, the survivors thrown LAND_SHOVE studs out.
	LAND_HIT = 1.5,
	LAND_SHOVE = 9,
	-- Neither reaches a body whose feet are this far above or below the cauldron's.
	HEIGHT = 10,
	-- The model is drawn this many times its file: its belt BELT studs across.
	SCALE = 1.35,
	-- Seconds it takes to sink away once its time is out.
	SINK = 0.7,
})

WitchCore.Ride = table.freeze({
	-- The mount: the broom swings off the back and under the Witch, who is lifted off the floor, over MOUNT seconds;
	-- the ride after it is the ability's Duration; then she comes down over DISMOUNT.
	MOUNT = 0.55,
	DISMOUNT = 0.6,
	-- She flies HEIGHT studs over the floor under her, climbing or sinking to it at CLIMB studs a second at most,
	-- leaning into it.
	HEIGHT = 11,
	CLIMB = 22,
	-- Steered by the aim: the broom turns toward where the camera looks, TURN degrees a second at most, eased so it
	-- never swings past it, at the ability's Speed.
	TURN = 150,
	-- Its first pass, a wave of light from where she takes off, each teammate healed to full as it reaches them:
	-- WAVE_SPEED studs a second from the end of the mount.
	WAVE_SPEED = 120,
	-- Its sparks heal every SPARK_TICK seconds, reaching a teammate whose feet are up to SPARK_DOWN under her.
	SPARK_TICK = 0.25,
	SPARK_DOWN = 30,
})

-- A bottle's flight in seconds over `distance` studs.
function WitchCore.PotionFlight(distance: number): number
	local tune = WitchCore.Potion
	return math.clamp(tune.FLIGHT_MIN + distance * tune.FLIGHT_PER_STUD, tune.FLIGHT_MIN, tune.FLIGHT_MAX)
end

-- What a bottle's smash heals out of `heal` on something `distance` studs (flat) from where it smashes, its splash
-- reaching `reach`: all of it close in, less farther out, nothing past the splash.
function WitchCore.SplashHeal(heal: number, distance: number, reach: number): number
	local tune = WitchCore.Potion
	if distance > reach then return 0 end
	if distance <= tune.FULL_REACH or reach <= tune.FULL_REACH then return heal end
	local share = (distance - tune.FULL_REACH) / (reach - tune.FULL_REACH)
	return heal * (1 - share * (1 - tune.EDGE_SHARE))
end

-- Where a bottle is `share` of the way from `from` to `to` (0 to 1), on its arc.
function WitchCore.PotionAt(from: Vector3, to: Vector3, share: number): Vector3
	local tune = WitchCore.Potion
	local apex = tune.APEX_MIN + (to - from).Magnitude * tune.APEX_PER_STUD
	return from:Lerp(to, share) + Vector3.new(0, 4 * apex * share * (1 - share), 0)
end

-- The flat way a broom heading `heading` turns toward `wanted` over `dt` seconds (both flat units): eased onto it at
-- most TURN degrees a second, never past it.
function WitchCore.Steer(heading: Vector3, wanted: Vector3, dt: number): Vector3
	local tune = WitchCore.Ride
	local across = heading:Cross(wanted).Y
	local angle = math.atan2(across, heading:Dot(wanted))
	local most = math.rad(tune.TURN) * dt
	-- Eased: what is left shrinks at a rate of 7 a second, never faster than the most.
	local eased = angle * (1 - math.exp(-dt * 7))
	local turn = math.clamp(eased, -most, most)
	local cos, sin = math.cos(turn), math.sin(turn)
	local turned = Vector3.new(heading.X * cos + heading.Z * sin, 0, -heading.X * sin + heading.Z * cos)
	return if turned.Magnitude > 1e-6 then turned.Unit else heading
end

return WitchCore
