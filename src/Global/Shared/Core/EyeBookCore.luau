-- The Eye Book's shot as both sides keep it (PlanWeapons.md, the tier 4 Mythic): every shot is a small eye that flies
-- to the aim, gathers the bodies round its point for a moment and bursts; every HOLE_EVERY-th is the hole, thrown on
-- an arc to the floor under the aim, where it opens, drags the crowd in and bursts. The server deals the gather, the
-- pull and the damage on these beats (WeaponService) and the client draws them on the same ones (eyeBookFx), so a
-- change here moves both. Damage figures are the gun's (TGun.Damage, TGun.HoleDamage). No engine object at load: the
-- headless tools read it (tools/lune/crowd.luau).
local EyeBookCore = {}

EyeBookCore.Tune = table.freeze({
	-- A small eye: this fast on average, in this many seconds at least and at most; it gathers the bodies within
	-- GATHER_RADIUS onto its point at GATHER_SPEED (studs a second, stopping GATHER_STOP short) for GATHER_SECONDS,
	-- then bursts on everything within BURST_RADIUS.
	EYE_SPEED = 70,
	EYE_SECONDS_MIN = 0.28,
	EYE_SECONDS_MAX = 0.55,
	GATHER_RADIUS = 7,
	GATHER_SPEED = 14,
	GATHER_STOP = 1.2,
	GATHER_SECONDS = 0.3,
	BURST_RADIUS = 6.5,
	-- Every this many shots is the hole (the count since the gun was handed over).
	HOLE_EVERY = 12,
	-- The hole: thrown this fast on average, in this many seconds at least and at most, to hang this high over the
	-- floor under the aim; it opens, then pulls everything within PULL_RADIUS toward the floor under it (PULL_BASE
	-- studs a second at the edge, PULL_BASE + PULL_NEAR at its middle, stopping PULL_STOP short) for PULL_SECONDS,
	-- collapses, and bursts on everything within HOLE_BURST_RADIUS. A body it pulled is not pulled again for
	-- PULL_RESPITE seconds (PlanWeapons.md section 2: a hold may not be chained).
	FLIGHT_SPEED = 42,
	FLIGHT_SECONDS_MIN = 0.45,
	FLIGHT_SECONDS_MAX = 0.85,
	HOLE_HEIGHT = 7,
	OPEN_SECONDS = 0.22,
	PULL_SECONDS = 1.5,
	COLLAPSE_SECONDS = 0.22,
	PULL_RADIUS = 20,
	PULL_BASE = 6,
	PULL_NEAR = 22,
	PULL_STOP = 1.6,
	PULL_RESPITE = 4,
	HOLE_BURST_RADIUS = 12,
})
local Tune = EyeBookCore.Tune

-- Whether shot number `count` (1 the first since the gun was handed over, as WeaponService counts) is the hole.
function EyeBookCore.IsHole(count: number): boolean
	return count % Tune.HOLE_EVERY == 0
end

-- Seconds a small eye flies from `from` to `to`.
function EyeBookCore.EyeFlight(from: Vector3, to: Vector3): number
	return math.clamp((to - from).Magnitude / Tune.EYE_SPEED, Tune.EYE_SECONDS_MIN, Tune.EYE_SECONDS_MAX)
end

-- Seconds the hole flies from `from` to where it hangs, `centre`.
function EyeBookCore.HoleFlight(from: Vector3, centre: Vector3): number
	return math.clamp((centre - from).Magnitude / Tune.FLIGHT_SPEED, Tune.FLIGHT_SECONDS_MIN, Tune.FLIGHT_SECONDS_MAX)
end

-- The hole's beats after it lands: (pull starts, collapse starts, burst), in seconds from landing.
function EyeBookCore.HoleBeats(): (number, number, number)
	local pullAt = Tune.OPEN_SECONDS
	local collapseAt = pullAt + Tune.PULL_SECONDS
	return pullAt, collapseAt, collapseAt + Tune.COLLAPSE_SECONDS
end

-- How fast the hole drags a body `distance` flat studs from its middle.
function EyeBookCore.PullSpeed(distance: number): number
	return Tune.PULL_BASE + Tune.PULL_NEAR * (1 - math.clamp(distance / Tune.PULL_RADIUS, 0, 1))
end

return table.freeze(EyeBookCore)
