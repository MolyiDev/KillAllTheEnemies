-- Bodies out of the fight and where they come back: a body far behind the crowd round a player that has come no nearer
-- for a while, on a side much fuller than another, is taken under the floor (RoundService) and climbs out again, the
-- same body, the way round its player the crowd is thinnest and their run is heading. The bodies round a player are
-- counted in SECTORS ways. tools/lune/swarm.luau measures it with the same functions (FLOW=1).
local crowdFlow = {}

crowdFlow.SECTORS = 8

crowdFlow.Tune = table.freeze({
	-- The bodies counted round a player: those this near, by the way they stand from them. Past the spawn ring
	-- (RoundService's RING_MAX_RADIUS), so the bodies just come on count.
	SECTOR_REACH = 90,
	-- A way straight behind a player's run costs this many bodies more than one straight ahead, whole from RUN_FULL
	-- studs a second: a runner meets the bodies coming back, never only trailing them.
	AHEAD_WEIGHT = 6,
	RUN_FULL = 16,
	-- Up to this many bodies of cost at random on each way, so ways about as empty share the bodies coming up.
	JITTER = 2,
	-- A body nearer every player than this is in the fight, whatever it does.
	FAR_STUDS = 45,
	-- Out of the fight: no nearer its nearest player by PROGRESS_STUDS for STALL_SECONDS, unhurt meanwhile...
	PROGRESS_STUDS = 4,
	STALL_SECONDS = 4,
	-- ... and on a way round them holding MARGIN bodies more than their emptiest, or LOST_STUDS from all of them.
	MARGIN = 8,
	LOST_STUDS = 110,
})

local SECTORS = crowdFlow.SECTORS
local SECTOR_WIDTH = 2 * math.pi / SECTORS
local Tune = crowdFlow.Tune

-- Bodies stuck behind the crowd, kept between passes: per body the nearest it has come to its nearest player, the time
-- it came that near, and its health then (a hurt body is in the fight).
export type TWatch = {
	Nearest: { [any]: number },
	Since: { [any]: number },
	Health: { [any]: number },
}

function crowdFlow.NewWatch(): TWatch
	return { Nearest = {}, Since = {}, Health = {} }
end

-- Its sector (1 to SECTORS) of the way (dx, dz) from a player.
function crowdFlow.SectorOf(dx: number, dz: number): number
	return math.floor((math.atan2(dz, dx) + math.pi) / SECTOR_WIDTH) % SECTORS + 1
end

-- `counts` (SECTORS long) filled with the bodies within SECTOR_REACH of `center` by their way from it. `query` yields
-- each body's Position second (an EnemyWorld query of Components.Position).
function crowdFlow.Count(counts: { number }, center: vector, query: any)
	for i = 1, SECTORS do
		counts[i] = 0
	end
	local reachSq = Tune.SECTOR_REACH * Tune.SECTOR_REACH
	for _, position in query do
		local dx, dz = position.x - center.x, position.z - center.z
		local dd = dx * dx + dz * dz
		if dd > reachSq or dd < 1e-6 then continue end
		local sector = crowdFlow.SectorOf(dx, dz)
		counts[sector] += 1
	end
end

-- The way round a player to bring a body up: the sector of `counts` costing least, a body each plus AHEAD_WEIGHT the
-- further behind their `run` it is and JITTER at random, past those `refused` (no floor found there). Returns an
-- angle inside it (as atan2(dz, dx)) and the sector, or nil with every sector refused.
function crowdFlow.PickWay(
	counts: { number },
	run: vector?,
	random: Random,
	refused: { [number]: boolean }
): (number?, number?)
	local speed = if run then vector.magnitude(run) else 0
	local runShare = math.min(speed / Tune.RUN_FULL, 1)
	local runAngle = if speed > 0.1 and run then math.atan2(run.z, run.x) else 0

	local best, bestCost = nil, math.huge
	for sector = 1, SECTORS do
		if refused[sector] then continue end
		local middle = (sector - 0.5) * SECTOR_WIDTH - math.pi
		-- 0 straight ahead of the run, 1 straight behind it.
		local behind = (1 - math.cos(middle - runAngle)) / 2
		local cost = counts[sector] + Tune.AHEAD_WEIGHT * runShare * behind + random:NextNumber(0, Tune.JITTER)
		if cost < bestCost then
			best, bestCost = sector, cost
		end
	end
	if not best then return nil, nil end

	return (best - 1) * SECTOR_WIDTH - math.pi + random:NextNumber(0, SECTOR_WIDTH), best
end

-- Seconds `body` has come no nearer its nearest player, `distance` away now with `health` left, at `now`: 0 when it
-- is near them, came PROGRESS_STUDS nearer or was hurt since it was last watched.
function crowdFlow.Watch(watch: TWatch, body: any, distance: number, health: number, now: number): number
	local nearest = watch.Nearest[body]
	local lastHealth = watch.Health[body]
	watch.Health[body] = health
	if
		distance < Tune.FAR_STUDS
		or not nearest
		or distance < nearest - Tune.PROGRESS_STUDS
		or (lastHealth and health < lastHealth)
	then
		watch.Nearest[body] = distance
		watch.Since[body] = now
		return 0
	end

	return now - watch.Since[body]
end

function crowdFlow.Forget(watch: TWatch, body: any)
	watch.Nearest[body] = nil
	watch.Since[body] = nil
	watch.Health[body] = nil
end

-- Whether a body stuck `stalled` seconds, `distance` from its nearest player in `sector` of their `counts`, is out
-- of the fight: lost far off, or on a way much fuller than the emptiest, so it would reach them sooner from there.
function crowdFlow.IsOutOfFight(counts: { number }, sector: number, distance: number, stalled: number): boolean
	if stalled < Tune.STALL_SECONDS then return false end
	if distance >= Tune.LOST_STUDS then return true end
	local emptiest = math.huge
	for i = 1, SECTORS do
		emptiest = math.min(emptiest, counts[i])
	end

	return counts[sector] - emptiest >= Tune.MARGIN
end

return table.freeze(crowdFlow)
