-- The Whip as every side keeps it (PlanWeapons.md, the tier 2 Epic): every shot is a crack thrown straight down the
-- aim's flat way, dealt on the holder's own floor. The lash unrolls out to where the aim is (MIN_REACH to REACH flat
-- studs, short of the first wall in its way) and its cracker breaks the air there; the blow reaches STRIKE times as
-- far (WhipCore.Strike). The cracker is the sweet spot: everything within TIP_RADIUS of the blow's last TIP_LENGTH
-- studs takes the crack's blow and is shoved on along it (TGun.Knockback; never a boss); a body the lash only crosses
-- on its way out (from START on) takes LINE_SHARE of it. The blow is the crack's Power: NEAR_POWER of Damage at
-- MIN_REACH up to all of it at FULL_REACH, so it rewards keeping the crowd at the lash's length, the Spatula's
-- opposite. The server deals on these numbers (WeaponService/Spells/Crack, RangeService), the clients draw them
-- (WhipController, whipFx) and the balance tools score them (tools/lune/crowd.luau), so a change here moves all
-- three. No engine object at load: the headless tools read it. The sweet spot and the lash's body grow with the
-- holder's Area (PassivesCore), so each function taking `gun` takes the record as the holder has it shaped; the reach is
-- where the aim is, and never grows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local WhipCore = {}

WhipCore.Tune = table.freeze({
	-- The lash's reach, flat studs from the holder's middle to the cracker (the drawn lash is stretched to it): where
	-- the aim is, from MIN_REACH to REACH. The blow grows with it from NEAR_POWER of the crack's Damage at MIN_REACH to
	-- all of it at FULL_REACH (the first REACH, kept when the lash grew, so a crack deals what it did at each distance).
	REACH = 24.7,
	FULL_REACH = 19,
	MIN_REACH = 5,
	-- The blow reaches this many times as far as the drawn lash (2026-12-03: the lash drawn 30% longer than its first
	-- 19 studs, its blow 40% further), so the end of the crack lands a little past the cracker.
	STRIKE = 1.4 / 1.3,
	NEAR_POWER = 0.85,
	-- The sweet spot: the lash's last TIP_LENGTH studs, and how far across the line it reaches there.
	TIP_LENGTH = 7,
	TIP_RADIUS = 4,
	-- The lash's body: from START studs out to the sweet spot, LINE_RADIUS across the line, for LINE_SHARE of the crack.
	START = 2,
	LINE_RADIUS = 1,
	LINE_SHARE = 0.5,
	-- A player's area blow is dealt a little past what is drawn (BoomboxCore's rule): the crack reaches GRACE past the
	-- drawn cracker.
	GRACE = 1.5,
	-- A body whose feet are further than this above or below the holder's is on another floor: the lash passes over it.
	HEIGHT = 7,
	-- The wall the lash stops at is looked for this high over the holder's feet; the cracker breaks WALL_GAP short of it.
	WALL_HEIGHT = 2.5,
	WALL_GAP = 0.6,
	-- How long from the press to the crack, for what is drawn (whipMotion's wind-up and throw reach the crack then).
	-- 0.17 s drew the wind-up as a snap (2026-12-03): the lash needs time to lay out behind before it is thrown.
	CRACK_AFTER = 0.28,
	-- Where the cracker breaks, over the holder's feet: on the aim's line from the head at the lash's reach, so a crack
	-- aimed up goes up and one aimed at the floor comes down to it, kept from TIP_LOW to TIP_HIGH. Only what is drawn:
	-- the blow is dealt on the holder's floor (HEIGHT) whatever the height.
	TIP_LOW = 1.2,
	TIP_HIGH = 9,
})
local Tune = WhipCore.Tune

-- A sideways cast for the arena: what it meets and how far, as sightCast answers.
export type TCast = (origin: Vector3, direction: Vector3) -> (any, number)

-- Where a body stands against a crack: not struck, on the lash's body, or at the sweet spot.
export type TPlace = "None" | "Line" | "Tip"

-- The crack's flat way from `from` toward `to`; along `fallback` when the two are on top of each other.
function WhipCore.Way(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 0.2 then flat = Vector3.new(fallback.X, 0, fallback.Z) end
	if flat.Magnitude < 1e-3 then flat = Vector3.new(0, 0, -1) end
	return flat.Unit
end

-- How far the lash reaches from the holder's `feet` along `way` toward `aimPoint`: the aim's flat distance from
-- MIN_REACH to REACH, short of the first wall `cast` meets at WALL_HEIGHT (none on a flat floor with no cast), but
-- never under MIN_REACH (against a wall it folds).
function WhipCore.Reach(feet: Vector3, way: Vector3, aimPoint: Vector3, cast: TCast?): number
	local flat = Vector3.new(aimPoint.X - feet.X, 0, aimPoint.Z - feet.Z).Magnitude
	local aimed = math.clamp(flat, Tune.MIN_REACH, Tune.REACH)
	if not cast then return aimed end
	local from = feet + Vector3.yAxis * Tune.WALL_HEIGHT
	local hit, distance = cast(from, way * (aimed + Tune.WALL_GAP))
	if not hit then return aimed end
	return math.max(distance - Tune.WALL_GAP, Tune.MIN_REACH)
end

-- Where the cracker breaks for a crack from `head` (the holder's feet `feet`) along `way` reaching `reach`, aimed at
-- `aimPoint`: on the aim's line at that flat distance, from TIP_LOW to TIP_HIGH over the feet.
function WhipCore.Tip(head: Vector3, feet: Vector3, way: Vector3, reach: number, aimPoint: Vector3): Vector3
	local flat = Vector3.new(aimPoint.X - head.X, 0, aimPoint.Z - head.Z).Magnitude
	local rise = if flat > 0.5 then (aimPoint.Y - head.Y) * reach / flat else 0
	local height = math.clamp(head.Y + rise - feet.Y, Tune.TIP_LOW, Tune.TIP_HIGH)
	return feet + way * reach + Vector3.yAxis * height
end

-- How far the blow of a crack whose lash reaches `reach` reaches (flat studs from the holder's middle).
function WhipCore.Strike(reach: number): number
	return reach * Tune.STRIKE
end

-- The share of the crack's Damage its cracker lands with at `reach`: NEAR_POWER at MIN_REACH to 1 at FULL_REACH.
function WhipCore.Power(reach: number): number
	local far = math.clamp((reach - Tune.MIN_REACH) / (Tune.FULL_REACH - Tune.MIN_REACH), 0, 1)
	return Tune.NEAR_POWER + (1 - Tune.NEAR_POWER) * far
end

-- How far across the line the sweet spot of a crack of `gun` reaches (TIP_RADIUS).
function WhipCore.TipRadius(gun: TData.TGun?): number
	return Tune.TIP_RADIUS * PassivesCore.Area(gun)
end

-- Where a body `bodyRadius` wide with its feet at (dx, dz) flat studs from the holder stands against a crack of `gun`
-- along (wayX, wayZ) (flat, unit) whose lash reaches `reach`: at the sweet spot, on the lash's body, or neither.
function WhipCore.Place(
	dx: number,
	dz: number,
	bodyRadius: number,
	wayX: number,
	wayZ: number,
	reach: number,
	gun: TData.TGun?
): TPlace
	local area = PassivesCore.Area(gun)
	local strike = reach * Tune.STRIKE
	local along = dx * wayX + dz * wayZ
	if along < Tune.START - bodyRadius or along > strike + Tune.GRACE + bodyRadius then return "None" end
	local across = math.abs(dx * wayZ - dz * wayX)
	if along >= strike - Tune.TIP_LENGTH * area and across <= Tune.TIP_RADIUS * area + bodyRadius then return "Tip" end
	if along <= strike and across <= Tune.LINE_RADIUS * area + bodyRadius then return "Line" end
	return "None"
end

-- The share of the crack's Damage a body takes where it stands, on a crack reaching `reach`.
function WhipCore.Share(place: TPlace, reach: number): number
	if place == "Tip" then return WhipCore.Power(reach) end
	if place == "Line" then return Tune.LINE_SHARE end
	return 0
end

return table.freeze(WhipCore)
