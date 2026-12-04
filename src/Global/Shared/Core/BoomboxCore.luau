-- The Boombox as every side keeps it (PlanWeapons.md, the tier 2 Legendary): each shot is one beat, a ring of sound
-- pulsing out across the floor from the holder's feet with no aim. Its front leaves the box RELEASE after the beat (the
-- speakers' punch) and runs out at RING_SPEED to the gun's SplashRadius: each body it passes takes the beat's Damage as
-- the front reaches it and walks slowed for a moment (a slow, never a hold: PlanWeapons.md section 2). Every DROP_EVERY-th
-- beat is the bass drop, a bigger, harder ring that also shoves what it leaves standing out of it (TGun.Knockback). The
-- server deals on these numbers (WeaponService/Spells/Beat, RangeService), the clients draw them (BoomboxController,
-- boomboxFx) and the balance tools score them (tools/lune/crowd.luau), so a change here moves all three. No engine
-- object at load: the headless tools read it. The drop's count and the slows' seconds follow the holder's passives
-- (PassivesCore: Charge, Duration), so each function taking `gun` takes the record as the holder has it shaped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local BoomboxCore = {}

BoomboxCore.Tune = table.freeze({
	-- The front leaves this long after the beat is asked: the box's pump lands then (boomboxMotion's punch).
	RELEASE = 0.06,
	-- Studs a second the front runs out: a beat's ring is out in about a fifth of a second, a ripple the eye follows.
	RING_SPEED = 60,
	-- The blow's front runs GRACE studs ahead of the drawn ring and reaches GRACE past its edge: a body the player
	-- sees the ring touch is always hit (a body is drawn where the server had it a moment ago, and the drawn line has
	-- a width), so the player is given a little more than they see, never less.
	GRACE = 1.5,
	-- A body whose feet are further than this above or below the holder's is on another floor: the ring passes it by.
	HEIGHT = 8,
	-- Every DROP_EVERY-th beat is the drop: DROP_RADIUS times the beat's reach, DROP_DAMAGE times its blow.
	DROP_EVERY = 4,
	DROP_RADIUS = 1.6,
	DROP_DAMAGE = 2.5,
	-- What the ring leaves a body walking at (a share of its speed) and for how long, a beat's and the drop's.
	SLOW_SHARE = 0.7,
	SLOW_SECONDS = 0.45,
	DROP_SLOW_SHARE = 0.4,
	DROP_SLOW_SECONDS = 1.1,
	-- A survivor at the drop's edge is shoved this share of one at its middle.
	SHOVE_EDGE = 0.5,
	-- A boss takes this many times the beat (a giant's whole body shakes to the bass): a ring hits every body round
	-- the feet, so its blow is small (Balance.md section 3), and one body alone would get only that.
	BOSS_SCALE = 3.45,
})

local Tune = BoomboxCore.Tune

-- Whether beat number `count` (counted from the gun's handing over, the server's) of `gun` is the bass drop.
function BoomboxCore.IsDrop(count: number, gun: TData.TGun?): boolean
	return count % PassivesCore.Every(Tune.DROP_EVERY, gun) == 0
end

-- How much of the next drop's charge is in after beat `count` of `gun`, on the box's meter (its DROP_EVERY - 1 cells):
-- 0 just after a drop, DROP_EVERY - 1 when the next beat is the drop, whatever the holder's Charge brings it down to.
function BoomboxCore.Charge(count: number, gun: TData.TGun?): number
	local every = PassivesCore.Every(Tune.DROP_EVERY, gun)
	return math.round((count % every) * (Tune.DROP_EVERY - 1) / (every - 1))
end

-- Beat `count`'s drawn reach in studs (the blow's is GRACE past it: HitFront) and its blow, for a gun of `radius`
-- (SplashRadius) and `damage`.
function BoomboxCore.Ring(count: number, radius: number, damage: number, gun: TData.TGun?): (number, number)
	if BoomboxCore.IsDrop(count, gun) then return radius * Tune.DROP_RADIUS, damage * Tune.DROP_DAMAGE end
	return radius, damage
end

-- What a beat of `gun` leaves a body walking at and for how many seconds, a beat's or the drop's (`isDrop`).
function BoomboxCore.Slow(isDrop: boolean, gun: TData.TGun?): (number, number)
	local duration = PassivesCore.Duration(gun)
	if isDrop then return Tune.DROP_SLOW_SHARE, Tune.DROP_SLOW_SECONDS * duration end
	return Tune.SLOW_SHARE, Tune.SLOW_SECONDS * duration
end

-- Seconds from the beat to its front reaching `distance` studs out.
function BoomboxCore.Seconds(distance: number): number
	return Tune.RELEASE + distance / Tune.RING_SPEED
end

-- How far out the front is `age` seconds after the beat (0 before it leaves).
function BoomboxCore.Front(age: number): number
	return math.max(0, age - Tune.RELEASE) * Tune.RING_SPEED
end

-- How far out the blow's front is `age` seconds after a beat whose ring is drawn out to `reach`: GRACE ahead of the
-- drawn front once it leaves, out to GRACE past the reach. The server, the range and the balance tools deal on it.
function BoomboxCore.HitFront(age: number, reach: number): number
	if age < Tune.RELEASE then return 0 end
	return math.min(BoomboxCore.Front(age) + Tune.GRACE, reach + Tune.GRACE)
end

return BoomboxCore
