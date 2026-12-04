-- The Spatula's smack as both sides keep it (PlanWeapons.md, the tier 1 Mythic): every swing smacks the nearest of what
-- is in the sector in front of its holder (the blade's arc and the air it throws out), every body it kills is batted
-- away low and fast and bowls over whatever it flies through, and every FLIP_EVERY-th swing is the flip: a wider,
-- longer scoop that throws its kills high, each landing in a burst. The server deals on these numbers
-- (WeaponService/Spells/Smack), the clients draw them (spatulaFx, the corpses' flights) and the balance tools score
-- them (tools/lune/crowd.luau), so a change here moves all three. Damage figures are shares of TGun.Damage. No engine
-- object at load: the headless tools read it. A swing's reaches, shoves and flip count follow its holder's passives
-- (PassivesCore: Area, Shove, Charge), so each function taking `gun` takes the record as the holder has it shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local SpatulaCore = {}

SpatulaCore.Tune = table.freeze({
	-- The smack's sector: within REACH flat studs of the holder and HALF_ANGLE of the swing's way, the holder's own
	-- reach and the air out past it.
	REACH = 12,
	HALF_ANGLE_DEG = 55,
	-- The blade meets this many bodies a swing at most, the nearest first (a flip FLIP_STRUCK): the crowd behind is
	-- the batted bodies' to bowl over.
	MAX_STRUCK = 1,
	FLIP_STRUCK = 6,
	-- Every this many swings is the flip (the count since the gun was handed over, as WeaponService counts): this far,
	-- this wide either way, this many times the damage, each survivor shoved FLIP_SHOVE studs.
	FLIP_EVERY = 8,
	FLIP_REACH = 16,
	FLIP_HALF_ANGLE_DEG = 100,
	FLIP_SCALE = 2.5,
	FLIP_SHOVE = 8,
	-- A body a swing kills is batted away from its holder, studs a second along the ground and up, from where it
	-- stood with its middle BAT_HEIGHT over its feet, under its own gravity (the corpse's, so the clients draw the
	-- same arc), and bowls: every body within BOWL_RADIUS flat studs of its line while it is under BOWL_HEIGHT over
	-- where it left takes BOWL_SHARE of the damage once and is shoved BOWL_SHOVE studs along it. A body the bowl kills
	-- is batted on the same way, turned up to DEFLECT_DEG off the line, so a crowd goes down like pins; only the first
	-- BOWL_GENERATIONS of them bowl in turn.
	BAT_SPEED = 58,
	BAT_UP = 22,
	BAT_HEIGHT = 2.5,
	GRAVITY = 118,
	BOWL_RADIUS = 2.6,
	BOWL_HEIGHT = 5,
	BOWL_SHARE = 0.35,
	BOWL_SHOVE = 4,
	BOWL_GENERATIONS = 2,
	DEFLECT_DEG = 22,
	-- A flip's kills go up high and slower, and each lands in a burst of LAND_RADIUS doing LAND_SHARE of the damage;
	-- they bowl nothing on the way (they fly over).
	FLIP_SPEED = 26,
	FLIP_UP = 54,
	LAND_RADIUS = 7,
	LAND_SHARE = 1,
})
local Tune = SpatulaCore.Tune

local COS_HALF = math.cos(math.rad(Tune.HALF_ANGLE_DEG))
local COS_FLIP_HALF = math.cos(math.rad(Tune.FLIP_HALF_ANGLE_DEG))

-- A body in flight: where it left (its middle), its way along the ground (unit, flat), its speeds along it and up,
-- the gravity it falls under, and when it lands (seconds after it left, over the floor it left).
export type TFlight = {
	From: Vector3,
	Way: Vector3,
	Speed: number,
	Up: number,
	Gravity: number,
	Seconds: number,
}

-- Every how many swings of `gun` the flip comes (FLIP_EVERY, sooner by its holder's Charge).
function SpatulaCore.FlipEvery(gun: TData.TGun?): number
	return PassivesCore.Every(Tune.FLIP_EVERY, gun)
end

-- Whether swing number `count` (1 the first since the gun was handed over) of `gun` is the flip.
function SpatulaCore.IsFlip(count: number, gun: TData.TGun?): boolean
	return count % SpatulaCore.FlipEvery(gun) == 0
end

-- The flat reach, the cosine of the half angle and the most bodies met of swing `count` of `gun`.
function SpatulaCore.Sector(count: number, gun: TData.TGun?): (number, number, number)
	local area = PassivesCore.Area(gun)
	if SpatulaCore.IsFlip(count, gun) then return Tune.FLIP_REACH * area, COS_FLIP_HALF, Tune.FLIP_STRUCK end
	return Tune.REACH * area, COS_HALF, Tune.MAX_STRUCK
end

-- How far the flip of `gun` shoves each survivor (FLIP_SHOVE).
function SpatulaCore.FlipShove(gun: TData.TGun?): number
	return Tune.FLIP_SHOVE * PassivesCore.Shove(gun)
end

-- How far across its line a body batted by a swing of `gun` bowls the standing over, and how far it shoves them
-- (BOWL_RADIUS, BOWL_SHOVE).
function SpatulaCore.Bowl(gun: TData.TGun?): (number, number)
	return Tune.BOWL_RADIUS * PassivesCore.Area(gun), Tune.BOWL_SHOVE * PassivesCore.Shove(gun)
end

-- How far round where it comes down a flip's body of `gun` bursts (LAND_RADIUS).
function SpatulaCore.LandRadius(gun: TData.TGun?): number
	return Tune.LAND_RADIUS * PassivesCore.Area(gun)
end

-- Whether a body `bodyRadius` wide with its feet at (dx, dz) flat studs from the holder is in the sector of a swing
-- whose way is (wayX, wayZ) (flat, unit): within the reach past its own width, and inside the angle (a body over the
-- holder's own feet always is).
function SpatulaCore.InSector(
	dx: number,
	dz: number,
	bodyRadius: number,
	wayX: number,
	wayZ: number,
	reach: number,
	cosHalf: number
): boolean
	local distanceSq = dx * dx + dz * dz
	local far = reach + bodyRadius
	if distanceSq > far * far then return false end
	if distanceSq <= bodyRadius * bodyRadius then return true end
	local distance = math.sqrt(distanceSq)
	-- The angle to its nearest edge, not its middle: a fat body half in the sector is in it.
	local slack = math.min(bodyRadius / distance, 1)
	return (dx * wayX + dz * wayZ) / distance >= cosHalf - slack
end

-- The flight of a body batted from feet `feet` along the flat unit `way`: low and fast, or a flip's high throw.
function SpatulaCore.Bat(feet: Vector3, way: Vector3, isFlip: boolean): TFlight
	local speed = if isFlip then Tune.FLIP_SPEED else Tune.BAT_SPEED
	local up = if isFlip then Tune.FLIP_UP else Tune.BAT_UP
	return {
		From = feet + Vector3.new(0, Tune.BAT_HEIGHT, 0),
		Way = way,
		Speed = speed,
		Up = up,
		Gravity = Tune.GRAVITY,
		Seconds = 2 * up / Tune.GRAVITY,
	}
end

-- Where a flight's body is `t` seconds after it left.
function SpatulaCore.At(flight: TFlight, t: number): Vector3
	return flight.From
		+ flight.Way * (flight.Speed * t)
		+ Vector3.new(0, flight.Up * t - 0.5 * flight.Gravity * t * t, 0)
end

-- Its height over where it left, `t` seconds after.
function SpatulaCore.Height(flight: TFlight, t: number): number
	return flight.Up * t - 0.5 * flight.Gravity * t * t
end

-- The way a body batted from `from` (the holder) to `to` (the body's feet) goes: away along the ground; along
-- `fallback` when the two are on top of each other.
function SpatulaCore.Away(from: Vector3, to: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 0.2 then flat = Vector3.new(fallback.X, 0, fallback.Z) end
	if flat.Magnitude < 1e-3 then flat = Vector3.new(0, 0, -1) end
	return flat.Unit
end

-- The way a body knocked by a flying one at `at` (going along `way`) goes on: the flyer's way bent toward the side
-- it was struck on, at most DEFLECT_DEG off it, as a pin goes. Worked from where the two are, so both sides bend it
-- the same way.
function SpatulaCore.Deflect(way: Vector3, at: Vector3, feet: Vector3): Vector3
	local side = Vector3.new(-way.Z, 0, way.X)
	local offset = Vector3.new(feet.X - at.X, 0, feet.Z - at.Z)
	local share = math.clamp(offset:Dot(side) / Tune.BOWL_RADIUS, -1, 1)
	local turn = math.rad(Tune.DEFLECT_DEG) * share
	local c, s = math.cos(turn), math.sin(turn)
	return Vector3.new(way.X * c - way.Z * s, 0, way.X * s + way.Z * c)
end

return table.freeze(SpatulaCore)
