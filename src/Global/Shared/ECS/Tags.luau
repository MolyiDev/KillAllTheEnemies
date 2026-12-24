local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)

local Tags = {
	-- Character
	Alive = jecs.tag(),
	Character = jecs.tag(),
	Player = jecs.tag(),

	-- Enemy
	Enemy = jecs.tag(),
	-- A boss (TEnemy.IsBoss): never staggered, has the round's health bar.
	Boss = jecs.tag(),
	-- A boss come up in the middle of a wave for one attack (BossService.BeginAmbush), beside Boss: a giant to every weapon,
	-- but no round's boss, so it has no bar and nobody's fight starts or ends with it. It cannot die (EnemiesService).
	Ambush = jecs.tag(),
	-- A boss under the floor (its dive, BossService): out of the movement update and the spatial hash, so nothing
	-- moves it, streams it or hits it.
	Submerged = jecs.tag(),
	-- A boss behind its guards' shield (BossService): every blow is the shield's (EnemiesService).
	Shielded = jecs.tag(),
	-- A boss going for a decoy (BossService): the only kind of boss the movement update walks to a lure.
	Baited = jecs.tag(),
	-- Raised by an event's curse (EventsService's Cursed Totem, the totem itself too): its kill pays nothing, no Gold, no
	-- ultimate charge, no kill counted, no order, index or lifesteal (EnemiesService leaves it out of OnEnemyDied,
	-- OnEnemyKilled and a volley's kill count), so the event can never be farmed.
	Cursed = jecs.tag(),
	-- Never moved by a blow (EnemyMovementService's Push, Carry, Toss and Slow skip it, as they skip a boss): the
	-- Cursed Totem.
	Rooted = jecs.tag(),
	-- Part of the map (TEnemy.IsScenery): never moved at all, not even by gravity (enemiesUpdate), picked by nothing, and
	-- in no count of the monsters.
	Scenery = jecs.tag(),
	-- An aim magnet (TEnemy.IsAimMagnet, set at spawn on the server): a straight shot aimed into it goes into it
	-- (WeaponService's shootMagnet).
	AimMagnet = jecs.tag(),
	-- A body carrying its family's standard (the Banner Bearer form, BannerCore): the crowd round it walks faster.
	Banner = jecs.tag(),
}

for key, component in Tags :: { [string]: jecs.Entity<any> } do
	jecs.meta(component, jecs.Name, key)
end

return Tags
