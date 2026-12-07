-- The Harpoon Gun as every side keeps it (PlanWeapons.md, tier 4's Epic): every shot is a harpoon fired from the head
-- down the aim, to the first wall or floor on its line (where the crosshair is), a boss, or the gun's Range. Every body on
-- its line takes the shot's Damage as the harpoon reaches it, and the first TGunHarpoon.Most that live ride the shaft,
-- carried with it (EnemyMovementService.Carry). It flies at TGunHarpoon.Speed until it meets its first body, then drags its
-- load at DRAG_SPEED, under the crowd's own speed cap so the carried bodies keep up on the server. Where it stops it slams:
-- every body round the stop takes the slam, harder and wider the more it carried, and the survivors are shoved out of it.
-- The bodies keep coming after the drop: it moves them, never holds them (PlanWeapons.md section 2).
-- The server deals on these numbers (WeaponService/Spells/Harpoon, RangeService), the clients draw them (HarpoonController,
-- harpoonFx) and the balance tools score them (tools/lune/crowd.luau), so a change here moves all three. No engine object
-- at load: the headless tools read it. Each function taking `gun` takes the record as its holder has it shaped
-- (PassivesCore.Shape: Area grows the slam, Pierce carries one more, ShotSpeed the flight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local HarpoonCore = {}

HarpoonCore.Tune = table.freeze({
	-- Studs a second the harpoon drags its load once it has met a body: a carried body moves up to enemiesUpdate's
	-- CARRIED_SPEED_CAP (150), so it keeps up. At 46 (under a walking body's cap of 50) the drag read as slow.
	DRAG_SPEED = 120,
	-- A carried body is sent where its place on the shaft will be CARRY_LEAD seconds on (the movement's tick), so it
	-- arrives with the harpoon rather than a tick behind it.
	CARRY_LEAD = 0.1,
	-- Where a carried body rides: its middle HEAD_BACK studs behind the tip (behind the blades), each next SLOT further
	-- back along the shaft.
	HEAD_BACK = 2.2,
	SLOT = 2.2,
	-- A carried body this far (flat) from its place on the shaft (a ledge it would not step off, a post) is let go.
	LOST = 14,
	-- It stops this short of the wall or floor it meets, its blades sunk in.
	WALL_GAP = 0.3,
	-- What stopped it (the server's: a boss takes the slam wherever its feet are): nothing (the end of its Range, in
	-- the air), the arena, a boss.
	STOP_AIR = 0,
	STOP_ARENA = 1,
	STOP_BOSS = 2,
	-- A slam in the air comes down on the floor under it when there is one within this many studs.
	DROP = 14,
	-- The slam reaches a body whose feet are within this many studs over or under its floor.
	HEIGHT = 7,
	-- A player's area blow is dealt a little past what is drawn (BoomboxCore's rule).
	GRACE = 1.5,
	-- The bodies near the line are widened by this, for the server's lag (GunsCore's LAG_PAD's role).
	PAD = 0.5,
	-- At most this many bodies on one line are met (a crowd queued down a corridor).
	LINE_MOST = 24,
	-- One harpoon out at a time: after the stop the pile is crushed onto the head over CRUSH, it stays HOLD, is torn out
	-- and reeled home at RETURN_SPEED (at least RETURN_LEAST seconds, at most RETURN_MOST), and seats over SEAT. The
	-- next shot waits for it (HomeAfter), on the shooter's client and on the server, which takes one up to EARLY seconds
	-- sooner for the jitter between the two clocks.
	CRUSH = 0.06,
	HOLD = 0.08,
	RETURN_SPEED = 260,
	RETURN_LEAST = 0.08,
	RETURN_MOST = 0.2,
	SEAT = 0.08,
	EARLY = 0.15,
})
local Tune = HarpoonCore.Tune

-- A cast for the arena: what it meets and how far, as sightCast answers.
export type TCast = (origin: Vector3, direction: Vector3) -> (any, number)

-- The harpoon's way and where it stops, fired from `origin` toward `aimPoint`: the unit way, the distance to its stop,
-- and what stops it (STOP_AIR or STOP_ARENA; a boss is found with the bodies). With no `cast` (the tools' flat field)
-- it flies to the aim point when that is on the floor (y 0 or under) within its range.
function HarpoonCore.Line(origin: Vector3, aimPoint: Vector3, range: number, cast: TCast?): (Vector3, number, number)
	local offset = aimPoint - origin
	local way = if offset.Magnitude > 1e-3 then offset.Unit else Vector3.new(0, 0, -1)
	if cast then
		local hit, distance = cast(origin, way * range)
		if hit then return way, math.max(distance - Tune.WALL_GAP, 0), Tune.STOP_ARENA end
		return way, range, Tune.STOP_AIR
	end

	if way.Y < -1e-3 then
		local floor = -origin.Y / way.Y
		if floor <= range then return way, math.max(floor - Tune.WALL_GAP, 0), Tune.STOP_ARENA end
	end
	return way, range, Tune.STOP_AIR
end

-- The harpoon's flight, studs a second until it meets its first body.
function HarpoonCore.Speed(gun: TData.TGun): number
	return (gun.Harpoon :: TData.TGunHarpoon).Speed
end

-- How many bodies ride the shaft at most.
function HarpoonCore.Most(gun: TData.TGun): number
	return (gun.Harpoon :: TData.TGunHarpoon).Most
end

-- Seconds from the shot until the tip is `along` studs out, its first body met `first` studs out (nil: none).
function HarpoonCore.TimeAt(along: number, first: number?, speed: number): number
	if not first or along <= first then return along / speed end
	return first / speed + (along - first) / Tune.DRAG_SPEED
end

-- How far out the tip is `age` seconds after the shot, its first body met `first` studs out (nil: none), never past
-- `stop`.
function HarpoonCore.TipAt(age: number, first: number?, speed: number, stop: number): number
	local reached = age * speed
	if first and reached > first then reached = first + (age - first / speed) * Tune.DRAG_SPEED end
	return math.clamp(reached, 0, stop)
end

-- Seconds the harpoon takes to come home from `stop` studs out once it is torn out.
function HarpoonCore.ReturnTime(stop: number): number
	return math.clamp(stop / Tune.RETURN_SPEED, Tune.RETURN_LEAST, Tune.RETURN_MOST)
end

-- Seconds from the shot until the harpoon is seated again, stopping `stop` studs out, its first body met `first` studs
-- out (nil: none): when the next shot may be fired.
function HarpoonCore.HomeAfter(stop: number, first: number?, speed: number): number
	return HarpoonCore.TimeAt(stop, first, speed) + Tune.CRUSH + Tune.HOLD + HarpoonCore.ReturnTime(stop) + Tune.SEAT
end

-- How far behind the tip the `slot`-th carried body rides (1 the first it took).
function HarpoonCore.SlotBack(slot: number): number
	return Tune.HEAD_BACK + Tune.SLOT * (slot - 1)
end

-- The slam's reach, flat studs round its floor, and its blow, with `carried` bodies on the shaft as it lands. A part of
-- a second kind (the slam is Blast) takes its own kind's damage (PassivesCore.Shape's PartScale).
function HarpoonCore.Slam(gun: TData.TGun, carried: number): (number, number)
	local harpoon = gun.Harpoon :: TData.TGunHarpoon
	local area = gun.AreaScale or 1
	local radius = (harpoon.Radius + harpoon.RadiusPerBody * carried) * area
	local damage = gun.Damage * (harpoon.Slam + harpoon.PerBody * carried) * (gun.PartScale or 1)
	return radius, damage
end

-- How far a survivor of the slam is shoved out of it: all of TGun.Knockback at its middle, half at its edge.
function HarpoonCore.Shove(gun: TData.TGun, distance: number, radius: number): number
	local share = 1 - 0.5 * math.clamp(distance / math.max(radius, 1e-3), 0, 1)
	return (gun.Knockback or 0) * share
end

return HarpoonCore
