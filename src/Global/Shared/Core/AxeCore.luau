-- The Double Axe's combo as both sides keep it (PlanEquipment.md section 6, the Minotaur bundle's tier 4 Mythic): a
-- sweep to the left, one back to the right, left, right, and every SLAM_EVERY-th swing an overhead slam forward. A
-- sweep cuts the whole front (HALF_ANGLE either side of the aim, out to REACH), landing on each body as the blade
-- passes it, from the right edge to the left on a sweep to the left and back on one to the right. The slam lands SLAM_AFTER after
-- the press where the head hits the floor ahead: a burst round that point and a fissure running on forward from it,
-- each body taking it as the crack reaches it. Every blow hits harder the lower its holder's health (Rage: up to
-- RAGE_MOST times at RAGE_FULL_AT of it), and every body a swing kills gives its holder a little health back (Heal).
-- The server deals on these numbers (WeaponService/Spells/Chop), the clients draw them (axeFx) and the balance tools
-- score them (tools/lune/crowd.luau), so a change here moves all three. No engine object at load: the headless tools
-- read it. Reaches, shoves and the slam's count follow the holder's passives (PassivesCore: Area, Shove, Charge), so
-- each function taking `gun` takes the record as the holder has it shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local AxeCore = {}

AxeCore.Tune = table.freeze({
	-- A sweep: within REACH flat studs of the holder and HALF_ANGLE either side of the aim's flat way; dealt GRACE
	-- past what is drawn (a player's area blow never falls short of its picture). Its blade crosses the arc's first edge
	-- SWEEP_FROM after the press and its last SWEEP_SECONDS later, through the aim at the middle of that, and throws a
	-- slash of air on out from it at WAVE_SPEED studs a second: a body is hit when the slash reaches it. A sweep kills
	-- what it reaches, so its worth is its reach (Balance.md section 3: 20 scored 5.07 whatever the damage). The arc
	-- was 90 until 2026-12-06: 70 covers a fifth less floor a sweep, which a crowd thicker than the tools' 45 pays
	-- most, for 6.63 (from 6.78), still the top of tier 4.
	REACH = 34,
	HALF_ANGLE_DEG = 70,
	GRACE = 1.5,
	SWEEP_FROM = 0.13,
	SWEEP_SECONDS = 0.14,
	WAVE_SPEED = 260,
	-- A body this far above or below the holder's feet is on another floor: no swing reaches it.
	HEIGHT = 7,
	-- The slam: every SLAM_EVERY-th swing (sooner by Charge). Its head hits the floor SLAM_AHEAD studs ahead SLAM_AFTER
	-- after the press (where and when axeMotion's slam puts it, swung from the end of the haft:
	-- GunSources/DoubleAxe/hold/swing_check.luau prints both), bursting within SLAM_RADIUS of that point; a fissure runs
	-- on from there along the aim at FISSURE_SPEED studs a second to FISSURE_LENGTH from the holder, catching what is
	-- within FISSURE_HALF_WIDTH of its line. Both deal SLAM_SCALE times the damage and shove survivors SLAM_SHOVE studs
	-- away.
	SLAM_EVERY = 5,
	SLAM_AFTER = 0.36,
	SLAM_AHEAD = 6.5,
	SLAM_RADIUS = 11,
	FISSURE_LENGTH = 46,
	FISSURE_HALF_WIDTH = 3.5,
	FISSURE_SPEED = 90,
	SLAM_SCALE = 3,
	SLAM_SHOVE = 7,
	-- The rage: 1 time the damage at full health, rising in a straight line to RAGE_MOST times at RAGE_FULL_AT of the
	-- holder's health and under. At 2 (until 2026-12-06) a holder under half health hit a boss past the cap
	-- (Balance.md section 9, step 4); at 1.5 full rage is 924 a second.
	RAGE_MOST = 1.5,
	RAGE_FULL_AT = 0.2,
	-- Every body a swing kills gives back this share of its holder's most health, counting at most HEAL_KILLS a swing.
	HEAL_SHARE = 0.015,
	HEAL_KILLS = 6,
})
local Tune = AxeCore.Tune

local HALF = math.rad(Tune.HALF_ANGLE_DEG)

export type TSwingKind = "Left" | "Right" | "Slam"

-- Every how many swings of `gun` the slam comes (SLAM_EVERY, sooner by its holder's Charge).
function AxeCore.SlamEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.SLAM_EVERY, gun)
end

-- Swing number `count` (1 the first since the axe was handed over, as WeaponService counts) of `gun`: the slam on
-- every SlamEvery-th, else a sweep to the left and one to the right in turn, starting to the left after each slam.
function AxeCore.Kind(count: number, gun: TData.TGun?): TSwingKind
	local into = count % AxeCore.SlamEvery(gun)
	if into == 0 then return "Slam" end
	return if into % 2 == 1 then "Left" else "Right"
end

-- The flat reach (as drawn) of a sweep of `gun`.
function AxeCore.Reach(gun: TData.TGun?): number
	return Tune.REACH * PassivesCore.Area(gun)
end

-- The flat way a swing from `from` (the head) toward `to` (the aim) goes; along `fallback` when they are on top of
-- each other.
function AxeCore.Way(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 0.2 then flat = Vector3.new(fallback.X, 0, fallback.Z) end
	if flat.Magnitude < 1e-3 then flat = Vector3.new(0, 0, -1) end
	return flat.Unit
end

-- Where a body `bodyRadius` wide with its feet at (dx, dz) flat studs from the holder is in a sweep along
-- (wayX, wayZ) reaching `reach` (with its grace): its bearing off the way (radians, + to the left; 0 for a body over
-- the holder's own feet), or nil when it is out of the arc. A fat body half in the arc is in it, at the edge.
function AxeCore.Bearing(dx: number, dz: number, bodyRadius: number, wayX: number, wayZ: number, reach: number): number?
	local distanceSq = dx * dx + dz * dz
	local far = reach + bodyRadius
	if distanceSq > far * far then return nil end
	if distanceSq <= bodyRadius * bodyRadius then return 0 end
	local distance = math.sqrt(distanceSq)
	-- Left of the way is the way turned a quarter counter-clockwise seen from above: (wayZ, -wayX) in x and z.
	local bearing = math.atan2(dx * wayZ - dz * wayX, dx * wayX + dz * wayZ)
	local slack = math.asin(math.min(bodyRadius / distance, 1))
	if math.abs(bearing) > HALF + slack then return nil end
	return math.clamp(bearing, -HALF, HALF)
end

-- Seconds after the press the slash of a sweep `kind` reaches a body at `bearing` (radians, + left) `distance` flat
-- studs out: when the blade passes its bearing (a sweep to the left crosses from the right edge to the left, one to the
-- right the other way), and the slash's flight out to it.
function AxeCore.SweepAt(kind: TSwingKind, bearing: number, distance: number): number
	local share = (bearing + HALF) / (2 * HALF)
	if kind == "Right" then share = 1 - share end
	return Tune.SWEEP_FROM + share * Tune.SWEEP_SECONDS + distance / Tune.WAVE_SPEED
end

-- Seconds after the press a sweep of `gun` is done: its blade across, and its slash out to the reach and its grace.
function AxeCore.SweepEnd(gun: TData.TGun?): number
	return Tune.SWEEP_FROM + Tune.SWEEP_SECONDS + (AxeCore.Reach(gun) + Tune.GRACE) / Tune.WAVE_SPEED
end

-- The slam's reaches as `gun` has them: the burst's radius, the fissure's length (from the holder) and half width.
function AxeCore.SlamReach(gun: TData.TGun?): (number, number, number)
	local area = PassivesCore.Area(gun)
	return Tune.SLAM_RADIUS * area, Tune.FISSURE_LENGTH * area, Tune.FISSURE_HALF_WIDTH * area
end

-- How far a slam of `gun` shoves what it leaves standing.
function AxeCore.SlamShove(gun: TData.TGun?): number
	return Tune.SLAM_SHOVE * PassivesCore.Shove(gun)
end

-- Where a body `bodyRadius` wide with its feet at (dx, dz) flat studs from the holder is in a slam along (wayX, wayZ)
-- of `gun`: seconds after the press it is caught (the burst at SLAM_AFTER, the fissure as it reaches it), or nil.
function AxeCore.SlamAt(
	dx: number,
	dz: number,
	bodyRadius: number,
	wayX: number,
	wayZ: number,
	gun: TData.TGun?
): number?
	local radius, length, halfWidth = AxeCore.SlamReach(gun)
	local along = dx * wayX + dz * wayZ
	local across = math.abs(dx * wayZ - dz * wayX)
	local fromImpact = along - Tune.SLAM_AHEAD
	local far = radius + bodyRadius
	if fromImpact * fromImpact + across * across <= far * far then return Tune.SLAM_AFTER end
	if fromImpact < 0 or along > length + bodyRadius or across > halfWidth + bodyRadius then return nil end
	return Tune.SLAM_AFTER + fromImpact / Tune.FISSURE_SPEED
end

-- Seconds after the press the last of a slam of `gun` is dealt (its fissure's end).
function AxeCore.SlamEnd(gun: TData.TGun?): number
	local _, length = AxeCore.SlamReach(gun)
	return Tune.SLAM_AFTER + (length - Tune.SLAM_AHEAD) / Tune.FISSURE_SPEED
end

-- How many times its damage a swing does with its holder at `healthShare` of their most health (0 to 1).
function AxeCore.Rage(healthShare: number): number
	return 1 + (Tune.RAGE_MOST - 1) * AxeCore.Fury(healthShare)
end

-- How far into its rage a holder at `healthShare` is (0 at full health, 1 at RAGE_FULL_AT and under): what the edges'
-- burn is drawn from.
function AxeCore.Fury(healthShare: number): number
	return math.clamp((1 - healthShare) / (1 - Tune.RAGE_FULL_AT), 0, 1)
end

-- The health a swing that killed `kills` bodies gives back to a holder of `maxHealth`.
function AxeCore.Heal(maxHealth: number, kills: number): number
	return maxHealth * Tune.HEAL_SHARE * math.min(kills, Tune.HEAL_KILLS)
end

return table.freeze(AxeCore)
