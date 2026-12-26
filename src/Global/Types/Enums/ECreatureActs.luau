-- What a body did (Enemies.Acted, a u8): the first two are any body's, the rest each creature's own (CreaturesService's
-- and CreaturesController's kinds), ten numbers a kind.
return table.freeze({
	-- It goes under the floor where it stands, to come up elsewhere (EnemiesService.Burrow).
	Burrow = 0,
	-- It is in a new state, `other` (EnemiesService.SetState).
	State = 1,

	-- Cave Scorpion: 10 to 19.
	-- Bent Miner: 20 to 29.
	-- Its line leaves its mouth: `to` where it comes down, `other` the character it goes to (0 none), `seconds` its flight.
	SilkSpit = 20,
	-- It hauls on the character `other` it holds: `seconds` which heave this is, 0 the catch itself. Told to everybody.
	SilkHeave = 21,
	-- Its line snaps off the character `other` (0: it held nobody yet): `seconds` why (SilkSnaps in the kinds: 0 a blow on
	-- it, 1 its death, 2 a wall or too far). Told to everybody.
	SilkSnap = 22,
	-- It lets go of the character `other` by itself. Told to everybody.
	SilkDrop = 23,
	-- Burst Tick: 30 to 39.
	-- The mine goes off `seconds` from now; `other` 1: a player shot it (0: it was walked into, or another set it off).
	TickBlow = 30,
	-- Cart Crab: 40 to 49.
	-- The shut cart is about to spring open and snap at `to`, its claw landing `seconds` from now.
	CrabAmbush = 40,
	-- Rock Worm: 50 to 59.
	-- It went on under the floor from `at` to `to` over `seconds`. This and the boil are told to everybody: nobody holds a
	-- body that is under the floor.
	WormTrail = 50,
	-- The rock boils at `at`: it comes up there `seconds` from now.
	WormBoil = 51,
	-- It goes back under where it stands (its Burrow clip starts now).
	WormSink = 52,
	-- Nest Walker: 60 to 69.
	-- Its egg `other` was shot off its back at `at`; `seconds` over 0 is how long it stands and grieves for it.
	EggPopped = 60,
	-- Its egg `other` opens `seconds` from now; `to` is above its feet when it kneels to brood over it.
	EggHatching = 61,
	-- What was in an egg is thrown from `at` to land at `to` in `seconds`: the monster `other`.
	EggFlung = 62,
	-- Crystal Eye: 70 to 79.
	-- Its beam is on its way: down the line from its feet `at` to `to`, burning from `seconds` from now. Told to everybody:
	-- it reaches past whoever is shown its body.
	EyeBeam = 70,
	-- Its beam is over before its time: `other` 1 when it was killed, 0 when it was thrown off it or taken away.
	EyeStopped = 71,
	-- Its beam burned a player at `at`.
	EyeBurned = 72,
	-- Web Spinner: 80 to 89.
	-- Its left or right hand's thread goes to the monster `other`: thrown `seconds` from now, or with 0 already on it (said
	-- again each turn of its Tend, for whoever came into view of it since).
	TieLeft = 80,
	TieRight = 81,
	-- Its thread to the monster `other` snaps, too long.
	TieSnap = 82,
	-- It is dead and the monster `other` it held drops stunned for `seconds`. Told to everybody.
	TieFall = 83,
})
