-- The Fireball as every side keeps it (PlanWeapons.md, the tier 1 Epic): pushed out of the open palm, it leaves the
-- hand RELEASE after the cast and flies straight from the head along the aim at the gun's ProjectileSpeed, bursting in
-- the first body or on the first surface it meets (or at its Range): the body it burst in takes Damage, everything
-- else within SplashRadius SPLASH_SHARE of it, and each survivor is shoved out of it (TGun.Knockback). The server deals
-- on these numbers (WeaponService/Spells/Fireball, RangeService), the clients draw them (FireballController,
-- fireballFx) and the balance tools score them (tools/lune/crowd.luau), so a change here moves all three. No engine
-- object at load: the headless tools read it.
local FireballCore = {}

FireballCore.Tune = table.freeze({
	-- The ball leaves the palm this long after the cast is asked (fireballMotion's release key): its flight starts then
	-- on every side, from the head the server shoots from. Short: a push, not a wind-up, on the tier's quickest throw.
	RELEASE = 0.1,
})

-- Seconds from the cast to the burst, for a ball that stops `distance` studs along its line.
function FireballCore.Seconds(speed: number, distance: number): number
	return FireballCore.Tune.RELEASE + distance / speed
end

return FireballCore
