-- The Boulder Run's rolling (EventsService/Kinds/Boulder steps it, the client draws its size from it, and
-- tools/lune/boulder.luau runs it against a player round walls): slower than a player at first, it builds speed on a
-- straight until it outruns one and keeps it through its turns, but the faster it goes the wider it has to turn, so a
-- player stepping aside at the last moment lets it charge past, and it drifts round (braking hard) to come again. A
-- player escapes it by making it strike what stands in its way: head on and fast it slams and is stunned a while,
-- glancing it grinds along and slows. It is steered with momentum, never turned standing. Plain numbers, no engine
-- type, so lune runs it.
local BoulderRunCore = {}

BoulderRunCore.Tune = table.freeze({
	-- Studs a second: it sets off at START, builds ACCEL a second up to MOST, and never rolls slower than LEAST (it
	-- never stands but stunned). A player walks at 22.
	START = 13,
	ACCEL = 10,
	MOST = 44,
	LEAST = 9,
	-- Rad a second its heading turns at most: TURN_SLOW at START, TURN_FAST at MOST, so it can never make a corner a
	-- player cuts close at full speed (its arc MOST / TURN_FAST studs round), and a player stepping aside 0.5 to 0.9 s
	-- before it arrives is clear of it (0.7 at its biggest): after raising MOST, lower TURN_FAST until that holds
	-- (tools/lune/boulder.luau). A turn costs it nothing: only once where it wants to go is more than DRIFT_ANGLE rad off
	-- its way does it drift, braking DRIFT_BRAKE a second (exp) so it turns tighter.
	TURN_SLOW = 3.4,
	TURN_FAST = 0.5,
	DRIFT_ANGLE = 2.0,
	DRIFT_BRAKE = 2.5,
	-- Its radius in studs at size 0, RADIUS_STEP more each step up to STEPS; a step every KILLS_PER_STEP monsters
	-- flattened. 10 was set on a crowd that gave it 130 in its 30 s; the spaced crowd (2026-12-14) stands about a sixth
	-- as thick in its reach (tools/lune/swarm.luau CIRCLE=6.65: 4 bodies round one, 26 before), so it is bigger
	-- and grows a step every 3 (3.5 and 0.35 a step before).
	RADIUS = 4.5,
	RADIUS_STEP = 0.45,
	STEPS = 9,
	KILLS_PER_STEP = 3,
	-- The smoke it gathers with speed (the user's, 2026-12-15): a skirt off its front and sides, nothing at START and
	-- SMOKE studs thick at MOST, really close to the rock. It flattens what the rock or the smoke touches: a monster
	-- whose feet are within Reach of its radius, TOUCH (half a body) past the smoke's edge. Players are hit by the rock
	-- alone, or a last-moment sidestep would never clear it.
	SMOKE = 2,
	TOUCH = 1,
	-- What it strikes is felt PROBE_REACH of its radius out of its middle, straight ahead and PROBE_SPREAD rad either
	-- side; the wall's face is read from the floor NORMAL_PROBE studs round the point struck.
	PROBE_REACH = 0.95,
	PROBE_SPREAD = 0.55,
	NORMAL_PROBE = 2,
	-- Striking a wall at SLAM_SPEED or more into it (its speed times how square on it struck, at least SLAM_SQUARE
	-- of square on) slams it: stunned DAZE_LEAST seconds, DAZE_MOST at full speed square on, thrown back off the wall
	-- at RECOIL studs a second braking at RECOIL_BRAKE a second (exp). It wakes at START, enraged RAGE_SECONDS: no
	-- wall stuns it then (it grinds off it), or a player baiting it at one wall kept it stunned 20 s of 30 (the sim).
	SLAM_SPEED = 20,
	SLAM_SQUARE = 0.55,
	DAZE_LEAST = 1.8,
	DAZE_MOST = 3.2,
	RECOIL = 10,
	RECOIL_BRAKE = 6,
	RAGE_SECONDS = 4,
	-- Short of a slam it grinds along the wall, keeping WALL_KEEP of its speed struck square on (more the more it
	-- glanced), and is turned off it a BOUNCE of the way in when it struck nearly square on.
	WALL_KEEP = 0.55,
	BOUNCE = 0.6,
})
local Tune = BoulderRunCore.Tune

-- Contact's probes, ahead and either side (their turn's cosine and sine), and the eight ways round a struck point
-- wallFace reads: worked out once.
local PROBE_COS = { 1, math.cos(Tune.PROBE_SPREAD), math.cos(Tune.PROBE_SPREAD) }
local PROBE_SIN = { 0, math.sin(Tune.PROBE_SPREAD), -math.sin(Tune.PROBE_SPREAD) }
local AROUND_X, AROUND_Z = table.create(8), table.create(8)
for i = 1, 8 do
	local a = (i - 1) * math.pi / 4
	AROUND_X[i], AROUND_Z[i] = math.cos(a), math.sin(a)
end

-- Its radius at size step `steps`.
function BoulderRunCore.Radius(steps: number): number
	return Tune.RADIUS + Tune.RADIUS_STEP * math.clamp(steps, 0, Tune.STEPS)
end

-- Its size step with `kills` flattened.
function BoulderRunCore.StepsOf(kills: number): number
	return math.min(kills // Tune.KILLS_PER_STEP, Tune.STEPS)
end

-- How thick its smoke is at `speed`, studs past the rock: what the client draws and Reach deals.
function BoulderRunCore.Smoke(speed: number): number
	return Tune.SMOKE * math.clamp((speed - Tune.START) / (Tune.MOST - Tune.START), 0, 1)
end

-- How far past its radius a monster's feet are flattened at `speed`.
function BoulderRunCore.Reach(speed: number): number
	return Tune.TOUCH + BoulderRunCore.Smoke(speed)
end

-- How fast its heading may turn at `speed`, rad a second.
function BoulderRunCore.TurnRate(speed: number): number
	local share = math.clamp((speed - Tune.START) / (Tune.MOST - Tune.START), 0, 1)
	return Tune.TURN_SLOW + (Tune.TURN_FAST - Tune.TURN_SLOW) * share
end

-- One step of `dt` seconds: its heading (hx, hz, flat unit) turned toward (wantX, wantZ) (flat, any length; zero to
-- roll on) no faster than its speed lets it, and its speed built, or spent drifting round to where it wants to go far
-- off its way. Returns the new heading, the new speed and the angle it turned (rad, for its skid).
function BoulderRunCore.Steer(
	hx: number,
	hz: number,
	speed: number,
	wantX: number,
	wantZ: number,
	dt: number
): (number, number, number, number)
	local turned = 0
	local isDrifting = false
	local wantLength = math.sqrt(wantX * wantX + wantZ * wantZ)
	if wantLength > 1e-4 then
		local wx, wz = wantX / wantLength, wantZ / wantLength
		-- The signed angle from the heading to the wanted way (+ turns +X toward +Z).
		local angle = math.atan2(hx * wz - hz * wx, hx * wx + hz * wz)
		local most = BoulderRunCore.TurnRate(speed) * dt
		turned = math.clamp(angle, -most, most)
		isDrifting = math.abs(angle) > Tune.DRIFT_ANGLE
		local c, s = math.cos(turned), math.sin(turned)
		hx, hz = hx * c - hz * s, hx * s + hz * c
		local length = math.sqrt(hx * hx + hz * hz)
		hx, hz = hx / length, hz / length
	end
	if isDrifting then
		speed *= math.exp(-Tune.DRIFT_BRAKE * dt)
	else
		speed += Tune.ACCEL * dt
	end
	speed = math.clamp(speed, Tune.LEAST, Tune.MOST)

	return hx, hz, speed, math.abs(turned)
end

-- The face of the wall at (x, z) as it is struck heading (hx, hz): whether one stands against its way, and the unit
-- way out of it (toward open floor), read from which of eight points round it are floor (`isFloor`); straight back
-- when they say nothing or the face runs along its way.
local function wallFace(
	x: number,
	z: number,
	hx: number,
	hz: number,
	isFloor: (number, number) -> boolean
): (boolean, number, number)
	local nx, nz = 0, 0
	local reach = Tune.NORMAL_PROBE
	for i = 1, 8 do
		local dx, dz = AROUND_X[i], AROUND_Z[i]
		if isFloor(x + dx * reach, z + dz * reach) then
			nx += dx
			nz += dz
		end
	end
	local length = math.sqrt(nx * nx + nz * nz)
	if length < 1e-3 or (nx * hx + nz * hz) / length > -0.05 then return false, -hx, -hz end
	return true, nx / length, nz / length
end

-- Whether its middle at (x, z), `radius` round and heading (hx, hz), strikes something (`isFloor` false where it
-- cannot roll): and if so the wall's face (its way out, nx, nz) and the point struck. A wall a side probe only grazes
-- (its face along its way, not against it) is rolled past: taken as struck head on, it turned the boulder straight
-- back, and rolling along a wall it flipped back and forth every frame where it stood (the Baseplate's pit, a sim).
function BoulderRunCore.Contact(
	x: number,
	z: number,
	hx: number,
	hz: number,
	radius: number,
	isFloor: (number, number) -> boolean
): (boolean, number, number, number, number)
	local reach = radius * Tune.PROBE_REACH
	for i = 1, 3 do
		local c, s = PROBE_COS[i], PROBE_SIN[i]
		local px, pz = x + (hx * c - hz * s) * reach, z + (hx * s + hz * c) * reach
		if not isFloor(px, pz) then
			local isFace, nx, nz = wallFace(px, pz, hx, hz, isFloor)
			if isFace or i == 1 then return true, nx, nz, px, pz end
		end
	end
	if not isFloor(x, z) then
		local _, nx, nz = wallFace(x, z, hx, hz, isFloor)
		return true, nx, nz, x, z
	end

	return false, 0, 0, x, z
end

-- Whether its middle at (x, z) on a floor at `y`, `radius` round and heading (hx, hz), strikes one of `posts`
-- (ArenaCore.Posts, struck as round): the nearest it overlaps ahead of its middle, the post's face (from the post's
-- middle to its own) and the point struck, as Contact returns them. One beside or behind its middle is rolled past, as
-- wallFace rolls past a face along its way, so it grinds round a post it glanced. Posts are no part of the grid
-- Contact feels, and too thin for its probes to find between them.
function BoulderRunCore.PostContact(
	x: number,
	z: number,
	y: number,
	hx: number,
	hz: number,
	radius: number,
	posts: { { X: number, Z: number, Radius: number, Bottom: number, Top: number } }
): (boolean, number, number, number, number)
	local nearest = math.huge
	local nx, nz, px, pz = 0, 0, x, z
	for _, post in posts do
		if post.Bottom > y + radius * 2 or post.Top < y + 0.5 then continue end
		local dx, dz = x - post.X, z - post.Z
		local reach = radius + post.Radius
		local squared = dx * dx + dz * dz
		if squared >= reach * reach or squared >= nearest then continue end
		local distance = math.sqrt(squared)
		local fx, fz = -hx, -hz
		if distance > 1e-3 then
			fx, fz = dx / distance, dz / distance
		end
		if fx * hx + fz * hz > -0.05 then continue end
		nearest = squared
		nx, nz = fx, fz
		px, pz = post.X + fx * post.Radius, post.Z + fz * post.Radius
	end

	return nearest < math.huge, nx, nz, px, pz
end

-- What a strike does, heading (hx, hz) at `speed` into a wall whose face is (nx, nz): how square on it struck (0 to
-- 1), the speed it struck at, and the seconds it is stunned (0: it grinds on instead).
function BoulderRunCore.Strike(speed: number, hx: number, hz: number, nx: number, nz: number): (number, number, number)
	local square = math.clamp(-(hx * nx + hz * nz), 0, 1)
	local struck = speed * square
	if square < Tune.SLAM_SQUARE or struck < Tune.SLAM_SPEED then return square, struck, 0 end
	local share = math.clamp((struck - Tune.SLAM_SPEED) / (Tune.MOST - Tune.SLAM_SPEED), 0, 1)
	return square, struck, Tune.DAZE_LEAST + (Tune.DAZE_MOST - Tune.DAZE_LEAST) * share
end

-- Grinding on along a wall whose face is (nx, nz), struck `square` on (Strike's): the way into it taken out of its
-- heading (turned off it a BOUNCE of the way in when it struck nearly square on) and its speed spent by how square.
-- Returns the new heading and speed.
function BoulderRunCore.Grind(
	hx: number,
	hz: number,
	speed: number,
	nx: number,
	nz: number,
	square: number
): (number, number, number)
	local ax, az = hx + nx * square, hz + nz * square
	local length = math.sqrt(ax * ax + az * az)
	if length < 0.3 then
		ax, az = hx + nx * square * (1 + Tune.BOUNCE), hz + nz * square * (1 + Tune.BOUNCE)
		length = math.sqrt(ax * ax + az * az)
	end
	if length < 1e-3 then
		ax, az, length = nx, nz, 1
	end
	speed = math.max(speed * (1 - (1 - Tune.WALL_KEEP) * square), Tune.LEAST)
	return ax / length, az / length, speed
end

return table.freeze(BoulderRunCore)
