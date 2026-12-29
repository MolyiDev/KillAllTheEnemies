-- What a boss's body is doing, sent as a u8 with Bosses.Move (instance, move, attack index, from, to, value, tempo) so the
-- client plays its clips, drives its body where the server moves it and throws its effects. Append only.
--   Attack      one of its attacks began: the index into TEnemy.Attacks, `from` where it stands, value its yaw, its
--               clip and beats `tempo` times as long as authored.
--   ChargeRun   it runs the charge's line from `from` to `to` at value studs a second.
--   Skid        it bleeds the run (value studs a second) off from `from` to `to` over TEnemyBoss.SkidStop.
--   ChargeTurn  it turns round on the spot over TEnemyBoss.TurnLength, ending in the launch pose: onto a chained
--               charge's line, or a first one off its front. `to` is a point ahead of it once turned, value how far
--               round it goes (radians, + to its left: the side it was picked to turn).
--   DiveSink    it sinks into the floor where it stands.
--   DiveRise    it bursts up at `to`, facing the yaw in value.
--   Spine       one spine of a volley flies off its back and lands on `to` in value seconds. A web glob's patch
--               lasts `tempo` times as long as its attack's PatchSeconds.
--   Crack       one leg of the dive's crack, run along the floor from `from` to `to` over value seconds: sent as it
--               goes, since it steers after its target.
--   Pace        it walks at value times its own speed from now (slowed by foam; 1 when let go).
--   Surface     the dive's crack stops under `to`, and the floor there heaves for value seconds until it bursts up.
--   Dart        the dive's crack, caught up with its target, shoots on from `from` to `to` (where it comes up) in value
--               seconds.
--   Leap        a pounce leaves the floor at `from` and lands on `to` in value seconds.
--   Drop        a brood ends: it lets go of its line and lands back on `to` in value seconds.
--   Hatch       an egg sac still whole at `to` bursts and lets its young out.
--   Turn        it steps round on the spot (BossesCore.TURNS): `to` a point ahead of it once turned, value how far
--               round it goes (radians, + to its left), its clip picked by BossesCore.TurnClip.
--   Webbed      a web's middle caught the character whose instance id is in tempo, standing at `to`: held there for
--               value seconds (the hold itself is said to that player alone, Bosses.Webbed).
--   WebWind     a Brood's web is wound between its blades on its line (its BroodWeb clip from now): thrown, with its
--               warning, in value seconds (TEnemyBoss.BroodWebThrow), unless the brood ends first.
--   YoungPace   one of its young (its instance id in tempo) runs at value times its own speed, its Walk clip sped to
--               match so its feet hold; 1 is its own speed again.
-- The Crystal T-Rex's (TEnemyBoss.Armor). A piece is its place in BossesCore.ARMOR, sent as the attack index:
--   Burst       an ambush: it tears out of the floor at `to`, facing the yaw in value (its AmbushIn clip).
--   GoUnder     an ambush ends: it goes back into the floor where it stands (its AmbushOut clip).
--   ArmorCrack  piece `attack` is cracked: it wears its Cracked look from now.
--   ArmorBreak  piece `attack` breaks off it: its stump from now, and its Stagger clip, value seconds long.
--   Shard       a crystal number `tempo` flies off it at `from`, stands in the floor at `to` in value seconds and stays.
--   ShardPulled crystal number `tempo` leaves the floor at `from` and is dragged into it (`to`) over value seconds: its
--               line was warned already.
--   Row         crystals burst out of the floor from `from` to `to`, all of them up in value seconds, and stay `tempo` more.
--   HeartOpen   its last piece is off and its heart is bare: the Heart clips from now.
--   Beat        its heart beats: a ring leaves `from` at value studs a second and dies at `tempo` studs.
-- The Red Queen's (Server/Utils/redQueen). A lane's floor is `to`'s height; `from` is at the last one's.
--   EggBurst    the eggs of a quarter (`attack`, 1 to 3: BossesCore.RED_EGGS) burst, its EggBurst clip from now, `tempo`
--               times as long as authored. Told in place of Attack.
--   EggThrown   egg number `attack` (0 to 9) bursts now: the young whose instance id is in `tempo` is thrown out of it, from
--               `from` onto `to` in value seconds (BossesCore.EggPoint). It holds a moment there, then goes.
--   EggsGrown   every egg gone from her back swells back over value seconds; at once when it is 0 (she fell meanwhile).
--   ThreadUp    she shoots her thread up at `from` and is hauled up it to the high end over `to` (BossesCore.ThreadPoint once
--               she is off the floor), value seconds in all: her first lane starts there, down the yaw in `tempo`, and is
--               `attack` studs long. She swings it at once.
--   SwingAim    her next lane is settled: from the high end over `from`, which she reaches in value seconds, to the one over
--               `to` (its warning is shown as this is told). She turns onto it over the top, BossesCore.SwingTurn's window.
--               Told as she leaves the floor too: down which way her first lane goes, in place of ThreadUp's.
--   Swing       she passes a high end and swings the lane from `from` to `to` (floor points under its high ends) in value
--               seconds, as BossesCore.SwingPoint has it, `tempo` seconds of them already gone (0 but for a player shown her
--               in the middle of it). One pass ends in the instant the next begins.
--   SwingFall   her thread gives in the middle of a swing, her Root at `from`: she comes down on `to`, at rest there in value
--               seconds (BossesCore.SwingFallPoint), and lies dazed for `tempo` more before she gets up.
--   HaulTaut    the web on the floor at `to` (number `tempo`) is taken up by a thread to her blades, and is pulled in value
--               seconds: whoever is off it by then is free.
--   Hauled      that pull: web number `tempo` (`attack` 0), or the character whose instance id is in `tempo` (`attack` 1), is
--               dragged from `from` to `to` in value seconds, both heaves of it (BossesCore.DragShare). Told once for each.
-- Any boss's:
--   BreakOff    it breaks off the move it is in: what that still had coming is gone (its warnings are taken back apart), its
--               clip blends into what comes next. `attack` is that move.
--   SprayOver   it gives up the Web Storm it is in (nobody is before it, or its shield is owed): no more of it is aimed, and its
--               clip goes on from its last heave (BossesCore.STORM_OVER), `tempo` times as long as authored.
--   Wake        the Red Queen, lying dazed, gets up now, over value seconds.
-- The giants' (GiantUnder and on): Game/Shared/Core/GiantCore says what each one's fields are.
return table.freeze({
	Attack = 1,
	ChargeRun = 2,
	Skid = 3,
	ChargeTurn = 4,
	DiveSink = 5,
	DiveRise = 6,
	Spine = 7,
	Crack = 8,
	Pace = 9,
	Surface = 10,
	Dart = 11,
	Leap = 12,
	Drop = 13,
	Hatch = 14,
	Webbed = 15,
	Turn = 16,
	WebWind = 17,
	YoungPace = 18,
	Burst = 19,
	GoUnder = 20,
	ArmorCrack = 21,
	ArmorBreak = 22,
	Shard = 23,
	ShardPulled = 24,
	Row = 25,
	HeartOpen = 26,
	Beat = 27,
	EggBurst = 28,
	EggThrown = 29,
	EggsGrown = 30,
	ThreadUp = 31,
	SwingAim = 32,
	Swing = 33,
	SwingFall = 34,
	HaulTaut = 35,
	Hauled = 36,
	BreakOff = 37,
	Wake = 38,
	SprayOver = 39,
	GiantUnder = 40,
	GiantThrow = 41,
	GiantWell = 42,
	LavaLies = 43,
	LavaCools = 44,
	PoolRises = 45,
	PoolFalls = 46,
	HandOff = 47,
	HeartBare = 48,
	LightLeg = 49,
	LightTurns = 50,
	LavaRing = 51,
	HandClip = 52,
	HandCarry = 53,
	GapRing = 54,
	PullIn = 55,
	SlabGone = 56,
	LightRound = 57,
	SlabsOver = 58,
	HammerLine = 59,
})
