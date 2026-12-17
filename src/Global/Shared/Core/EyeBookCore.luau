-- The Eye Book's shot as both sides keep it (PlanWeapons.md, the tier 4 Mythic): every shot is a small eye that flies
-- to the aim, gathers the bodies round its point for a moment and bursts; every HOLE_EVERY-th is the hole, thrown on
-- an arc to the floor under the aim, where it opens, drags the crowd in and bursts. The server deals the gather, the
-- pull and the damage on these beats (WeaponService) and the client draws them on the same ones (eyeBookFx), so a
-- change here moves both. Damage figures are the gun's (TGun.Damage, TGun.HoleDamage). No engine object at load: the
-- headless tools read it (tools/lune/crowd.luau). The gather, pull and burst radii and the hole's count follow the
-- holder's passives (PassivesCore: Area, Charge), so each function taking `gun` takes the record as the holder has it
-- shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local EyeBookCore = {}

EyeBookCore.Tune = table.freeze({
	-- A small eye: this fast on average, in this many seconds at least and at most; it gathers the bodies within
	-- GATHER_RADIUS onto its point at GATHER_SPEED (studs a second, stopping GATHER_STOP short) for GATHER_SECONDS,
	-- then bursts on everything within BURST_RADIUS.
	EYE_SPEED = 170,
	EYE_SECONDS_MIN = 0.12,
	EYE_SECONDS_MAX = 0.4,
	GATHER_RADIUS = 8,
	GATHER_SPEED = 24,
	GATHER_STOP = 1.2,
	GATHER_SECONDS = 0.16,
	BURST_RADIUS = 7.2,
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

-- Every how many shots of `gun` the hole comes (HOLE_EVERY, sooner by its holder's Charge).
function EyeBookCore.HoleEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.HOLE_EVERY, gun)
end

-- Whether shot number `count` (1 the first since the gun was handed over, as WeaponService counts) of `gun` is the
-- hole.
function EyeBookCore.IsHole(count: number, gun: TData.TGun?): boolean
	return count % EyeBookCore.HoleEvery(gun) == 0
end

-- A small eye of `gun`'s reaches: how far round it gathers (GATHER_RADIUS) and bursts (BURST_RADIUS).
function EyeBookCore.EyeRadii(gun: TData.TGun?): (number, number)
	local area = PassivesCore.Area(gun)
	return Tune.GATHER_RADIUS * area, Tune.BURST_RADIUS * area
end

-- The hole of `gun`'s reaches: how far round it pulls (PULL_RADIUS) and bursts (HOLE_BURST_RADIUS).
function EyeBookCore.HoleRadii(gun: TData.TGun?): (number, number)
	local area = PassivesCore.Area(gun)
	return Tune.PULL_RADIUS * area, Tune.HOLE_BURST_RADIUS * area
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
