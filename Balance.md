# Balance.md

How the guns are balanced against each other, worked out on 2026-11-22 by measuring every gun in `tools/lune/guns.luau`.
The guns themselves changed on 2026-11-29: the old place's twenty went, and the twelve of the BlockyGunz pack came in
beside the Starter Minigun (Models.md section 20), each new starter with the numbers of the starter it replaced, so the
run did not move. On 2026-12-02 the tools learned crits, the overkill pierce and jackpots, and the bodies, the bosses,
the ladder and four guns were set again for them (section 9, "Crits and jackpots"). Read it before adding a gun or
changing one's numbers in `src/Global/Data/Weapons`. Section 7 is what abilities cost in a run, section 8 how hard a
boss hits and how fair its warnings are, section 9 the pace of a whole run: how long waves and bosses last, when each
gun step is bought, how tough a body is. Section 10 is what the daily rewards pay, section 11 what a boss's whole set of
equipment is worth in a run, section 15 how the classes are measured against each other.

## 1. The ladder a run climbs

- **Four tiers, four steps.** The lobby loadout holds one gun per tier (`LoadoutCore`, `TProfile.Loadout.Equipped`).
  A run starts on the tier 1 gun and buys the next tier's gun for run Gold: `GunsCore.LADDER_PRICES` is
  0 / 150 / 1100 / 4000 (`GunsCore.Ladder`, `WeaponService`). Section 9 has the wave each is bought on.
- **Every step must be a step up, whatever the player equipped.** So the weakest gun of a tier, its free starter,
  has to beat the strongest gun of the tier below it.
- **The four starters set the difficulty.** A player who bought nothing climbs Pistol, Double Barrel (shotgun),
  Assault Rifle, Starter Minigun, and the waves were tuned against that climb. Change a starter only together with
  the rounds (`RoundCore`), then run `tools/lune/run.luau` (section 9) and `tools/lune/sim.luau` as well.

## 2. Price, rarity and tier go together

A gun's price is its tier's: what it is worth in a run. Its rarity is how special it is **inside its tier**, not
among every gun (the user, 2026-11-30: "they are uncommon in their tier"): the free starter is Common, a plain paid
gun Uncommon (every gun of the pack: "they are the base weapons", 2026-11-29), and Rare to Mythic are kept for the
special weapons (PlanWeapons.md).

| Tier | Starter (free) | Paid guns (Uncommon) | Gems |
| --- | --- | --- | --- |
| 1 | Pistol | UZI, Revolver (and the Rare Multi Pistol, 1,200; the Epic Fireball, 1,500; the Legendary Hand Crossbow, 1,750; the Mythic Spatula, 2,000; the Mythic Potion Flask, 2,100 as its worth, the Witch Bundle's) | 700-900 |
| 2 | Double Barrel | SMG, Pump Shotgun (and the Rare Auto Shotgun, 3,400; the Epic Whip, 3,800; the Legendary Boombox, 4,200; the Mythic Dice Cup, 4,500) | 1,800-2,600 |
| 3 | Assault Rifle | AK-47, Sniper (and the Rare SCAR, 7,500, the free rewards' prize, section 14; the Rare Grenade Launcher, 8,000) | 6,000-7,000 |
| 4 | Starter Minigun | Heavy Sniper, Machine Gun | 12,000-13,000 (a Legendary or Mythic to come: 25,000-28,000) |

- A starter is `Price = 0` and `Rarity = "Common"`, and only a starter is either. One per tier: `LoadoutCore`
  takes the gun of price 0 as the tier's starter.
- A new gun's price sits inside its tier's band, and its rarity says how special it is in that tier.
- **A gun only the daily rewards give** (`TGun.IsDailyPrize`: the Rocket Launcher, week 1's day 7, since 2026-12-03)
  keeps its price as its worth (its place in the tier, its upgrades' cost), but no Gems buy it, no shop features it
  and no bundle holds it (section 10).
- **The rarity is also a folder.** `GunsCore.GetModel` loads the model from `Assets/models/Guns/<rarity>/`,
  so changing a gun's rarity means moving its model file to the matching folder.

## 3. Power follows price

**The rule:** every gun kills faster than the cheaper guns of its tier and every gun of the tiers below. A starter
is the weakest gun of its tier. It still beats the whole tier below, because buying it is the run's next step.

**And on a boss:** no paid gun deals one big body less damage a second than its tier's free gun. A boss is one body,
where pierce and splash count for nothing, so a gun tuned for crowds can top the crowd score and still be the worse
buy against a boss. Until 2026-11-28 five of the old guns were: two snipers of tier 2 (58 and 75 against the
shotgun's 115) and all three paid guns of tier 3 (120 to 128 against the rifle's 160).

**How it is measured:** `lune run tools/lune/guns.luau "$PWD"`. Its last table ranks every gun by tier, then price, and
marks any that is not above the one before it, and any under its tier's free gun on a boss. The score is the geometric
mean of kills a second over five crowds of the round's own mix (round 4 at 20 alive; round 8 at 6, 20 and 45; round 12
at 45). A geometric mean, so a gun that only shines in one crowd (a sniper in a thick one) cannot top the list on that
crowd alone. Damage a second says nothing here: a slow gun that one-shots wastes most of its damage, and a gun that
pierces kills several bodies a shot. The boss column is damage a second into each boss's body standing 20 and 45 studs
off, pellets that miss and a slow gun's wait counted.

The scores on 2026-12-02, the spacing to keep, with each gun's damage a second into a boss (crits counted):

| Tier | Starter | Paid guns, by price |
| --- | --- | --- |
| 1 | Pistol 0.32 (33) | UZI 0.58 (61), Revolver 0.95 (60), Multi Pistol 1.00 (66), Fireball 1.15 (47), Flare Gun 1.24 (55, Plus members' own), Hand Crossbow 1.40 (59), Spatula 1.43 (74), Potion Flask 1.44 (70, the Witch's) |
| 2 | Double Barrel 1.59 (127) | SMG 2.23 (132), Pump Shotgun 2.38 (149), Auto Shotgun 2.64 (145), Whip 2.73 (149), Boombox 2.77 (136), Dice Cup 2.83 (136) |
| 3 | Assault Rifle 2.85 (176) | AK-47 3.51 (234), Sniper 4.29 (224), SCAR 4.42 (299), Grenade Launcher 4.52 (236), Freeze Ray 4.62 (253), Lightning Staff 4.65 (296), Electric Guitar 4.71 (304), Boulder 4.72 (364, every press timed; 4.27 on the plain rhythm, the Gargoyle bundle's) |
| 4 | Minigun 4.75 (308) | Heavy Sniper 5.36 (377), Machine Gun 6.06 (462), Rocket Launcher 6.42 (550), Harpoon Gun 6.44 (579), Laser Cannon 6.48 (594), Eye Book 6.60 (933), Double Axe 6.63 (616, the Minotaur bundle's; 6.78 until 2026-12-06), Skull Staff 6.69 (604, the Lich bundle's), Shark Launcher 7.21 (615, its own bundle's) |

Crits and the bodies' 10% more health (2026-12-02) cancel on the starters: their scores are within 0.05 of the
2026-11-29 ones (0.31, 1.59, 2.82, 4.70), and every boss column is about 10% over what it was, as every boss's health
is. Four guns moved: the Sniper 95 -> 102 damage (at 95 it no longer one-shot the Exploding Zombie of round 8, and
fell to 4.07, level with the SCAR), the SCAR 30 -> 29 (4.06, x1.16 over the AK-47; 29 is x1.13), the Eye Book 190 ->
209 and its hole 760 -> 836 (a burst is never a crit, so it fell to 6.10, under the Machine Gun), and the Rocket
Launcher (below).

**The SCAR went Rare (2026-12-06)**, the free rewards' prize (section 14), at 7,500 between the Sniper (7,000, 4.29) and
the Grenade Launcher (8,000, 4.52). Its damage alone could not land there: 33 scored 4.16 and 34 scored 4.59 (34 kills
a body a shot sooner in round 8's mix), so the rate takes the step: 34 every 0.125 s scores 4.42, 3% over the Sniper
and 2% under the Grenade Launcher, 299 a second into a boss (33 every 0.11 s was 4.48, too close to the launcher).

The starters' scores on 2026-11-29 were the old starters' to the hundredth (the Starter Pistol's, the Terminator Gun's,
the Starter Rifle's): their numbers were carried over whole. Every score fell on 2026-11-27 because the bodies got
tougher (section 9), not the guns weaker: a score only means something against the scores of the same run. That day's
rebalance raised the rifle and the minigun (damage 18 -> 24 and 10 -> 14) so tiers 3 and 4 are a clear step over the
shotgun, and on 2026-11-28 the guns under their free gun on a boss took more damage a shot and less pierce (section 4).

**A bundle's weapon one tier a class rarity (2026-12-08)** (PlanWeapons.md's opening). The Witch's **Poison Flask**
moved from tier 3 to tier 1, still Epic, the Starter Pack's: 1.33 (x1.07 over the Flare Gun's 1.24, x1.05 under the
Hand Crossbow's 1.40) at 41 a second into a boss, over the Pistol's 33; the Fireball (1.15), its Gems twin, stays the
plainer. How it got there is under "A thrown flask" below; on 2026-12-09 it became the **Potion Flask**, tier 1's
Mythic at 1.44 ("The Potion Flask" below). The Mandrake's **Frog Launcher** (built 2026-12-09) is
tier 2's Mythic, where there is no room over the Dice Cup: 2.83 against the Assault Rifle's 2.85. It scores level with
the cup: **2.84 at 15 a landing** (four landings a shot, each a squash and half of it splashed within 5 studs, a shot
every 0.7 s; 20 scored 3.21, 16 2.96), 136 a second into a boss (the cup's 136) with `FrogCore.BOSS_SCALE` 1.2 (at 1 it
dealt 113, under its tier's free gun), its worth 5,000. The tools aim it at the nearest body's feet: the smart aim
(AreaAimCore) is not modelled, so it counts low. Real room over the cup means raising the Assault Rifle, a whole-run
rebalance (section 9).

A new paid gun goes between its tier's starter and the next tier's starter, at the place its price gives it, with
room on both sides: about 5-15% over the gun priced just below it.

**A shot that bursts aims itself (2026-12-05).** Every gun with a `SplashRadius` but the Boombox and the Eye Book (the
Rocket Launcher, the Grenade Launcher, the Fireball, the Poison Flask) is sent where its burst reaches the most bodies
near the crosshair (`AreaAimCore`, counted where the shot really bursts; CLAUDE.md, WeaponService). `tools/lune/guns.luau`
does not aim that way yet: it counts these guns' crowds low until it does, so aim the tool through `AreaAimCore` before
the next rebalance of them. The grenade's and the flask's lobs fly all but flat (an apex of a tenth of a stud over 25
studs, `tools/lune/areaaim.luau`): a front row stops them, so they cannot be counted as landing past it.

**A spell (the Eye Book, 2026-11-30)** is dealt in the tools as `WeaponService/Spells/Eye` deals it (`tools/lune/crowd.luau`): a
small eye lands after its flight where the body it was aimed at now is (it homes: an eye at a spot lands 6 to 13 studs
behind a walking body), gathers and bursts; every 12th shot the hole pulls its reach in and bursts. Aimed at one body
until it falls, the eyes after the first were spent on it (5.07 at a cast every 0.16 s; an earlier 6.72 was measured
with an aim the game did not have). So a spell's aim passes over any body an eye up, flying or gathering, will burst
on (WeaponController's `spellPoint`, the tool's the same), and the eyes spread over the crowd. With that, damage counts
and the cast rate counts less: slowed to 0.28 s at Damage 190 (the hole 760), with the eye's gather 7 and burst 6.5
studs wide, it scores 6.60. Without the aim's pass, no rate or damage reached the Machine Gun (0.22 to 0.32 s at the
boss cap: 4.65 to 4.90). Its boss column is the bursts' damage alone: capped so the wave 30 Spider Queen's fight on
her body stays over a minute (section 9, step 4), about 970 since her health went to 8,800 (933 is 62 s with the
average hand). Its bursts are never crits, so once every gun's crits were counted it took 10% more damage to keep its
place (209, the hole 836, on 2026-12-02: 6.60 again).

**A shot that flies (the Rocket Launcher, 2026-12-01)** is dealt in the tools as `WeaponService` deals it: it stops in
the first body on its line (or at its range) and bursts when it gets there, the bodies having walked on meanwhile. Its
worth is the blast's width, not its rate: a 10 stud blast once a second scored 3.84, 14 studs every half second 5.80,
and 17.5 studs every 0.6 s with 300 damage and a shove of 4 scored 6.36, between the Machine Gun and the Eye Book.
The shove spreads the crowd the next rocket meets, so it costs a little score (0 to 4: about 0.2). On 2026-12-02 it
was slowed to one rocket a second (the user: it "should have less fire rate"), and the blast had to grow to keep its
place: 24 studs scored 6.22 at 450 damage, 25 studs 6.42 at 450 or 500 (500 keeps its boss column at 550, the old 500
and its crits); 23 studs every 0.9 s was 6.38. Its look is sized from the radius (`gunFx`'s `BlastScale`).

**A harpoon that carries what it skewers (the Harpoon Gun, 2026-12-06)** is dealt in the tools as
`WeaponService/Spells/Harpoon` deals it (`tools/lune/crowd.luau`): fired at the floor 4 studs behind the nearest body
(where the crosshair over a body meets the floor), every body on its line takes Damage as the tip reaches it, the
first Most that live ride the shaft (carried: they walk no more), and at the stop the slam lands on everything round
it, `Slam` + `PerBody` a body carried times Damage within `Radius` + `RadiusPerBody` a body, the survivors shoved out. A
boss stops it and takes the shot and an empty slam. Its worth is the slam's reach and its rate: at a shot a second no
slam reached the Rocket Launcher without dealing a boss far past the Laser Cannon (300 damage and a 2x slam 14 studs
wide: 5.45 at 990 a second). So the slam is small on its own and grows with the pile. **One harpoon is out at a time**
(the user, 2026-12-06: firing again while one flew was wrong): the next shot waits until it is home
(`HarpoonCore.HomeAfter`: its flight, the crush and hold, the reel home and the seat, about half a second at 25 studs),
which the tool waits for too, `FireInterval` (0.35) being only the least between two. Faster (220 studs a second out,
dragging at 120, the user's "a little bit slow") and gated so, Damage 130, Slam 1, PerBody 0.5, 11 studs and 1 more a
body and a HitRadius of 1.6 score 6.44 at 579 a second into a boss (the boss column takes the cycle at each of its
distances). The reach moves it in steps; PerBody hardly moves it, since the tool's rounds 4 to 12 die on the shaft. A
tier 4 crowd lives to ride it, so the pile's slam is the gun's own and the tool counts it low.

**A lob (the Grenade Launcher, 2026-12-01)** comes down on the body aimed at in the tools, after its hang and its time
over the ground (`TGun.Lob`), as `GunsCore.Lob` brings it down on the aim in the game; dealt as a rocket from there.
Played as a rocket on its line it scored 4.29 at 140 every 0.7 s: the line stops at the first body and the lob does not.
At 150 every 0.7 s with a 12 stud blast and a shove of 3 it scores 4.49, between the Sniper and the Minigun with room
either side (150 every 0.65 s was 4.67), on the flatter lob of the same day (4.53 on the first, higher one). Its worth
is the crowd (8.1 kills a second into 45 bodies, the Sniper's 5.8); into 6 bodies it is under the Sniper (1.6 to 2.0).

**A chill (the Freeze Ray, 2026-12-07)** is dealt in the tools as DebuffsService deals it (`tools/lune/crowd.luau`, the
gun's own Chill mark): each hit on a body that lives builds it by the mark's Strength (never on a boss, never in its
respite), walking it slower the more; built through, the body is brittle (every blow times `BRITTLE_SCALE`) and walks at
its slowest for `BRITTLE_SECONDS`, and one killed brittle shatters on the next step into the `SHATTER_MOST` nearest within
`SHATTER_RADIUS` for `SHATTER_SHARE` of its max health (what that kills brittle shatters in turn). `guns.luau`'s single
body adds the brittle (`chillScale`); a boss is never chilled. **A charged ray** (`TGun.Charge` 0.7 s inside its
`FireInterval` of 1 s: the tools count the cycle, not the first press's wait): 230 a ray through up to 8 bodies, a hit
radius of 2, Strength 0.5 (the second ray freezes) scores **4.62** (5.26 1.60 4.50 7.50 7.38), 253 into a boss, between
the Grenade Launcher's 4.52 and the Lightning Staff's 4.65; 4.45 with no mark. Its spread is part of it: with none it was
4.69. A slow gun lives on its line: through 4 bodies at 200 every second it was 3.66, through 10 at 220 every 0.9 s 5.13.
**Its first numbers**, a ray every 0.25 s through one body (66, Strength 0.34), also scored 4.62 and read as a stream of
bolts (the user); a shot that flew and stopped in its first body scored 2.81.

**A fire that travels (the Flare Gun, 2026-12-06)** is dealt in the tools as DebuffsService deals it
(`tools/lune/crowd.luau`, the gun's own Burn mark): a flying shot with no blast takes the body it stopped in (it sticks),
its fire lit on that body before the blow, every burning body's tick each DebuffsCore TICK, its `Catch` setting alight
every body that close to a burning one, its `Spread` passing the fire from a body that dies burning (or to the blow that
lit it) to the nearest; always the same fire with the time it has left. `guns.luau`'s single body and boss figures add
the burn the next shot relights (`burnShare`). **A flare that burns only the body it hits scored 1.16**, a kill a shot at
most: no damage or rate put a single-body gun in the flask's band (4.60), which its free twin must reach (PlanEquipment.md
section 7). Passed on alone it reached 2.26 at a burn hotter than the flask's boss figure; catching alone 3.08 (the thin
crowds capped at a kill a shot, since a body the flare kills never burns); both 4.08, and 4.59 at Damage 80 every 0.55 s,
a burn of 0.9 a second for 3 s, Catch 5.5 and Spread 16, at 239 into a boss (the flask's 233). Catch 6 and Spread 15 was
4.48; Catch 6 and Spread 16 4.64. **Those scores are too high**: the tool's catch then spread through a whole crowd in
one tick (a body caught walked its neighbours alight in the same pass), where the server spreads it one body a tick.
With the tool fixed (2026-12-06) the same numbers score **4.39** (5.08 1.62 3.57 7.57 7.39), under the Grenade
Launcher: not balanced yet, left for the user to balance (2026-12-06). **Moved to tier 1 the same day** (free for Roblox Plus members, PlanWeapons.md section 3) and scaled to its crowds: Damage 20 every 0.55 s, a burn of 0.7 a second for 2 s, Catch 3 and Spread 8 score **1.24** (2.45 0.61 1.25 1.43 1.07), 55 into a boss, between the Fireball's 1.15 and the Hand Crossbow's 1.40. Alone on each body it hits it scores 0.54; Catch is what the crowds' spacing answers (2.8 scored 0.94, 3 1.26, 5.5 with the rest kept 2.6), so it is the number to move first. A flare that goes through 2 bodies and bursts
in a 6 stud blast where it stops, with the plain burn and no travel, scored 4.60 at 72 damage (215 into a boss) on a
tool that pierced a flying shot: the game does not pierce one yet, so that tool change was not kept.

**A shotgun that fires as fast as you click (the Auto Shotgun, 2026-12-01)** is the Pump Shotgun's eight pellets and
pierce 2 every 0.3 s instead of 0.7, each pellet 5 instead of 12. Pierce is what places it, as section 4 says for a
paid shotgun: with pierce 1 it took 52 damage to reach 2.48, and that dealt a boss 171, over the Assault Rifle's 160;
with pierce 2, 38 to 42 damage scores 2.61 to 2.77. At 40 it scores 2.70 (x1.11 over the Pump Shotgun, x1.04 under
the Assault Rifle) and deals a boss 132, a little under the Pump Shotgun's 136: its worth is the crowd (3.23 kills a
second into 45 bodies, the pump's 2.82). Its shove is 3, under the pump's 7, so a shot every 0.3 s does not spread
the crowd its next shot meets. `aim.luau`'s "worse" column is 0 on every floor.

**A swing (the Spatula, 2026-12-02)** is dealt in the tools as `WeaponService/Spells/Smack` deals it
(`crowd.luau`): the player swings at the nearest body once it is in the swing's reach (a melee waits for the crowd to
walk in, so the 6-alive crowd is its weakest: 0.85), the body it meets takes the blow, each body it kills is batted on
SpatulaCore's flight and bowls over the bodies near its line for 35% of the blow (those it kills batted on in turn,
two deep), and every 8th swing is the flip (2.5 times, the nearest 6 in a wide 16 stud sector, thrown high to land in
a 7 stud burst). What it measured:

- **Every body in the sector, the first design, scored 4.10** (8 kills a second into 45 bodies): the crowd walks in and
  queues at the player's feet, so a 12 stud, 110 degree sector caught all of it every 0.45 s. Narrowing the sector
  (7 studs, 40 degrees: 3.28) or the damage (8 a blow to reach 1.54, under the Pistol on a boss) could not place it
  without making a smack a tickle. **The blade meets the nearest body only** (`MAX_STRUCK` 1, the flip 6): the crowd
  behind is the batted bodies' to bowl over, which is the weapon's trick.
- **Damage 34 every 0.6 s** puts a wave 1 Basic (33) down in one smack, the fantasy of the weapon, and scores 1.43
  (x1.43 over the Multi Pistol, x1.11 under the Double Barrel, room for the Epic and Legendary books between) at 74 a
  second into a boss (the Pistol's 33, the Multi Pistol's 66). 24 every 0.45 s scored 1.37 but took two smacks a Basic.
- **The bowl is worth a little** (gens 0 to 2: about 0.1); it shows most in a packed crowd (2.05 kills a second into
  45 bodies, the Double Barrel's 1.56). A bowled body that lives is shoved 4 studs along the flight.
- The boss column is every blow landing (the flip's too) on a boss stood at: a melee's range is not the guns' 20 and
  45 studs.

**A fireball (the Fireball, 2026-12-03)** is a shot that flies, dealt in the tools as a rocket is (`crowd.luau`), leaving
the palm `FireballCore` RELEASE (0.1 s) after the cast: it stops in the first body on its line, and when it gets there
that body takes Damage, the rest within SplashRadius SPLASH_SHARE of it, the survivors shoved out. Its worth is the
burst's width, and it jumps where the crowd's spacing is passed: at 36 every 0.75 s a 5 stud burst scored 0.91 and a 6
stud one 1.27. At 34 every 0.8 s within 6 studs (a shove of 2.5) it scores 1.15 (x1.15 over the Multi Pistol, x1.24
under the Spatula, room for the tier's Legendary between) at 47 a second into a boss, over the Pistol's 33; 34 still
takes a wave 1 Basic (33) in one ball. 50 every 0.6 s within 8 studs, the first guess, scored 2.45.

**A bolt that sticks (the Hand Crossbow, 2026-12-03)** is a shot that flies, dealt in the tools as `WeaponService`
deals it (`crowd.luau`): it stops in the first body on its line and hurts it for Damage when it gets there, then joins
that body's stack, which blows `Stick.Fuse` after its first bolt for `Stick.Damage` a bolt, the body the whole of it and
the rest within the stack's radius the splash's share, where the body stands or fell. Aimed at the nearest body, the
bolts pile into it until the blow. Its worth is the blow's radius, not its damage. The first round (9 and 24 a bolt
every 0.5 s, a 1 s fuse, 3.25 studs and 1 a bolt) scored 1.34 at 73 into a boss, and the user found it underwhelming
next to the Fireball: a 1 s fuse holds two or three bolts, so its blow reached 5 studs at best, under the Fireball's 6
on every shot. Each other tier's Legendary has a moment of 10 studs (the Boombox's ring, the Lightning Staff's strike)
and sits x1.01-1.02 under its Mythic. So the fuse outlasts four shots (1.55 s; at 1.5 the fourth bolt races the blow)
and four bolts blow 8 studs wide: 3.5 studs and 1.5 a bolt, 12 a bolt's hit and 15 a bolt in its blow, a shove of 4,
scores 1.40 (x1.22 over the Fireball, x1.02 under the Spatula) at 59 a second into a boss. A wider blow did not fit the
tier: 3 studs and 2 a bolt (7 at three bolts, every 0.4 s on a 1 s fuse) scored 1.67, 5 studs and 2.5 a bolt 2.13. **A bigger
bolt hit scores less** (16 and 12: 1.23): the bolts kill the body before its stack grows. Firing every 0.4 s with a
1.25 s fuse, 7 and 12, 3.25 studs and 1.5 a bolt, also scored 1.40, at 7 a hit and 52 into a boss. A bolt and its
blow (27) no longer take a wave 1 Basic alone; two do, and a full stack's splash (45) takes every Basic within 8 studs.

**A thrown flask (the Poison Flask, 2026-12-02)** is dealt in the tools as `WeaponService/Spells/Flask` deals it
(`crowd.luau`): thrown at the nearest body, it breaks where that body stood after its release and its lob, everything
within its splash takes Damage, and its puddle lies there; every body standing in any puddle takes one puddle's tick
each FlaskCore TICK (0.25 s), so piled puddles do not stack. Its worth is the puddle's radius and how long it lies:
a 7 stud puddle for 4 s scored 3.87 at 90 and 14 a tick, and no damage placed it (130 and 14: 3.96); 9 studs for 5 s
scored 4.77 at 110 and 20. At 110 every 0.75 s, a 9 stud splash and a 9 stud puddle for 4 s at 18 a tick it scores
4.60 (x1.02 over the Grenade Launcher, under the Lightning Staff's 4.67) at 233 a second into a boss: its break and a
puddle under the boss all the while (72 a second). Its weakest crowd is the small one (1.58 into 6 bodies).

**The flask in tier 1 (2026-12-08).** Its worth is the puddle more than the break: at a quarter of the tier 3 numbers
(28 a break, 5 a tick) in the same 9 stud puddle for 4 s it still scored 2.92, and 12 and 2 there scored 1.75. Only a
smaller puddle brings it into tier 1's band: at 5 studs for 3 s, a throw every 0.8 s, 20 a break and 3 a tick scored
1.30 (40 into a boss), 21 scored **1.33** (41), 23 scored 1.38, and 4 a tick 1.43. The break steps the score where it
starts to take round 4's bodies alone (26 scored 1.52). Its splash stays its puddle's radius, so what is drawn (the
smog, grown to the radius in code) is what is dealt.

**The Potion Flask (2026-12-09, Mythic).** The user made the Witch's flask her tier's Mythic (every class bundle's
weapon is its tier's Mythic) and gave it five potions, one a throw from a shuffled bag (`FlaskCore.PotionOf`: every
five throws hold all five, never one twice running), each laying its own debuff with its break and from its puddle
every second tick (`FlaskCore.POTION_MARKS`), and every 8th throw the big potion (`BIG_*`: its splash 1.5 times as wide
and its break twice as hard, its puddle 1.3 times as wide with ticks 1.5 times as hard, its debuff stronger). The tools
deal it as the server does: `crowd.luau` now keeps every debuff a mark lays (poison's stacks, a shock's build and
strike, a curse's stacks, each fire's own Catch and Spread) and takes a blow's marks per call, and `guns.luau` runs the
flask's boss figure as a loop of its throws (a burn, a poison at its boss share of the boss's own health, a curse on
every blow). What was measured on the way:
- On the plain flask's numbers (21 a break, 3 a tick) the bag scored **3.10**, the big one alone adding about 1. Its
  puddle is most of its worth, so the big puddle grows least: with the reach and the damage both 2.5 times, one big
  throw in eight added 0.41 with no marks at all.
- A shock built by the puddle as blows of the break's damage struck for the break again and again (2.98 alone): the
  puddle lays its marks as a blow of its own ticks since the last mark tick (`TThrow.PuddleBlow`).
- Frost through at once on the big potion shatters chains through a crowd (3.77 a big alone); it chills 0.6.
- Alone, each potion (no big one) at the numbers kept: poison 1.18, frost 1.22, fire 1.22, shock 1.33, curse 1.16
  (its value to the team is not scored). The bag without the big one 1.14, with it **1.44** (2.60, 0.67, 1.42, 1.76,
  1.44), at **12 a break and 1.6 a tick**, level with the Spatula's 1.43 as a bundle's Mythic sits on its tier's Gems
  Mythic. Into a boss **70** a second (the Pistol's 33, the Spatula's 74), most of it the poison's stacks.
- **Each potion is its own damage kind** (2026-12-09, `FlaskCore.KINDS`: Poison, Ice, Fire, Lightning, Arcane). The
  tools shape no passives, so the score is the same (guns.luau again: 1.44, 70, no gun flagged); in a match a piece
  favouring a kind now boosts a fifth of the throws, where every throw counted as poison before (the Queen's Fangs'
  +15% Poison, the Phylactery's +10% Arcane).

**A bolt that jumps (the Lightning Staff, 2026-12-02)** is dealt in the tools as `WeaponService` deals it
(`crowd.luau`): a plain shot, and from the body it stops in the bodies `GunsCore.ChainOrder` picks as it is fired (the
nearest not yet struck within the radius of the last), each struck 0.05 s after the one before for its share of the
shot, if still standing; every 6th shot also a thunder strike (`TGun.Strike`) on the body it stopped in, 0.3 s later,
on everything within its radius, shoving the survivors out. The chain alone, four jumps at 80% within 13 studs, scored
4.67 at 120 every 0.5 s (264 into a boss). With the strike (the user asked for it, 2026-12-02) the bolt and its jumps
came down to keep that place: at 95 damage, four jumps at 60% and a strike every 6th cast at 250% within 10 studs it
scores 4.65 (x1.01 over the Poison Flask, x1.02 under the Minigun) at 296 a second into a boss, the strike landing on a
boss with the shot (under the Minigun's 308). A strike every 6th at 200% within 10 studs and the bolt's 120 scored
5.26 at 352: past the next tier's starter. Its best crowd is the thick one (7.2 kills a second into 45 bodies, the
Sniper's 5.5).

**A beat (the Boombox, 2026-12-03)** is dealt in the tools as `WeaponService/Spells/Beat` deals it (`crowd.luau`): the
player beats once a body is in the ring's reach (as a swing waits), the ring runs out from the feet at BoomboxCore's
RING_SPEED, each body it reaches takes the blow and walks slowed, every 4th beat is the drop (2.5 times the blow, 1.6
times the reach, the survivors shoved out). **A ring round the feet hits every body queued there**, so past about 20 a
beat its score hardly moves (3.2 at 20, 3.2 to 3.5 at 40 to 50, any radius 5 to 8) and a small blow places it: 14
every 0.5 s within 10 studs scores 2.75 (x1.04 over the Auto Shotgun, x0.96 under the Assault Rifle), 10 scored 2.31
and 12 within 12 studs 2.78. Its slow costs it score here (the bodies arrive later) and buys the player room the tool
does not count. A blow that small deals a boss 42 a second, under the Double Barrel's 127, so a boss takes BOSS_SCALE
(3.2) of each beat: 136. Its worth is the thick crowd (5.0 kills a second into 45 bodies, the Auto Shotgun's 3.1); into
6 bodies it is the tier's weakest (0.79).

**The beat's grace (2026-12-03)**: the blow's front runs `BoomboxCore.Tune.GRACE` (1.5 studs) ahead of the drawn ring
and reaches 1.5 past its edge, so a body the player sees the ring touch is always hit. The tools deal on it
(`BoomboxCore.HitFront`): 14 a beat then scored 2.90, over the Dice Cup and the Assault Rifle, so the beat went to 13
(2.77) and BOSS_SCALE to 3.45 to keep a boss's 136.

**A strum (the Electric Guitar, 2026-12-03)** is dealt in the tools as `WeaponService/Spells/Strum` deals it
(`crowd.luau`): the player strums at the nearest body once one is in the cone's reach (as a swing waits), the wave runs
out from the feet at GuitarCore's WAVE_SPEED in a cone down the aim (40 degrees either way, 4 more dealt), each body
its front reaches takes the strum and is shoved back (Knockback, 40% of it at the reach), and every 8th strum's pyro
rolls an arc of fire over the same cone behind it (FIRE_SPEED), each body it reaches burnt once for FIRE_SCALE (5) of
the strum and thrown FIRE_SHOVE back. **A cone is weak on a few bodies and strong on a crowd, and its size places it,
not its blow**: the bodies are only struck once they walk into it, and a big enough cone kills them about as fast as
they come. Round 1 (24 studs, 30 degrees, six jets down the aim line): 50 every 0.35 s scored 4.69. Round 2 (the user
asked for a wider, longer wave and a stronger pyro): at 32 studs and 40 degrees, 50 every 0.35 s scored 5.76 and 30 every
0.35 s still 5.14, so the reach came back to 28; 34 every 0.44 s scores 4.71 (x1.01 over the Lightning Staff, x0.99
under the Minigun), 1.34 kills a second into 6 bodies (the staff's 1.79) and 8.4 into 45 (its 6.9). 34 keeps a round 1
Basic (33) to one strum: 30 every 0.38 s scored 4.69 too, but took two. A boss takes BOSS_SCALE (2.2) of each strum and
the fire once: 304 a second, under the Minigun's 308.

**A crack (the Whip, 2026-12-03)** is dealt in the tools as `WeaponService/Spells/Crack` deals it (`crowd.luau`): the
player cracks at the nearest body once one is in the lash's reach, the lash reaches that body's distance
(`WhipCore.Reach`, 5 to 24.7 studs; the blow `WhipCore.Strike` of it), and CRACK_AFTER later the bodies at its sweet spot take the crack's Power there and
are shoved on along it, those its lash crossed LINE_SHARE of it. **A lash of fixed length scored 1.22**: the crowd
walks in under it and only the lash's body touched what came close, so the cracker lands where the aim is and its
distance is worth more damage instead (the design's "rewards keeping your distance"). That penalty is what the tool
punishes most, since its crowd queues at the feet: at NEAR_POWER 0.5 it scored 1.39, 0.75 about 2.4, 1 (none) 2.81.
At 0.85, a sweet spot 4 studs round the lash's last 7, half to what the lash crosses, 61 every 0.45 s scores 2.74
(x1.04 over the Auto Shotgun, x0.99 under the Boombox) at 149 a second into a boss kept at the lash's length; 60
scored 2.66 and 62 2.77. A player who backs off to keep the crowd at the lash's length gets more than the tool
counts. Its weakest crowd is the small one (1.10 into 6 bodies); 61 still takes a wave 1 Basic (33) in one crack at any
reach. With the crack 0.28 s after the press (CRACK_AFTER, from 0.17: the wind-up was a snap, 2026-12-03) it scores 2.73
(149), the same within the tool's noise.

**A combo of sweeps and a slam (the Double Axe, 2026-12-04)** is dealt in the tools as `WeaponService/Spells/Chop`
deals it (`crowd.luau`): the player swings at the nearest body once one is in a sweep's reach; a sweep lands on every
body within `AxeCore` REACH and GRACE and HALF_ANGLE_DEG either side of the aim as its slash reaches it, the survivors
shoved away; every fifth swing is the slam, SLAM_SCALE (3) times as hard, bursting 11 studs round a point 6.5 ahead (where its head lands) and
running a fissure 3.5 wide on to 46 studs. The tool's player stands at full health, so the rage (up to RAGE_MOST times the damage
at a fifth of the holder's health) and the heal on each kill are never in its score: a player fighting hurt gets more
than it counts. **Its worth is its reach, not its damage**: a sweep kills what it reaches, so at 20 studs 160 to 320
every 0.45 to 0.55 s all scored 5.07 to 5.13. As a tier 3 Legendary (round 1, one cleave 75 degrees either side) 18
studs scored 4.66. As the tier 4 Mythic (the user's, round 2) at 200 every 0.5 s: 24 studs 5.46, 28 5.92, 32 6.48, 33
6.61, **34 scored 6.80** with the slash's flight (6.78 since the slam's burst moved from 4 to 6.5 studs ahead, round 3) (x1.03 over the Eye Book, the tier's top at 27,000 Gems as its worth)
and 35 6.91. 616 a second into a boss it stands at (1,232 in full rage): under the Eye Book's 933 at full health, past
the boss cap (about 970, section 9 step 4) only deep in the rage, which a player risks a down to reach. A bundle's
weapon at a rarity that has a free one to come (the Eye Book's twin), so it needs no twin of its own (PlanEquipment.md
section 7). Its weakest crowd is the small one (1.91 kills a second into 6 bodies: a melee waits for them to walk in).

**The Double Axe nerfed (2026-12-06).** At 6.78 its place was right, but its shape was not: 13.2 and 13.6 kills a
second into the two crowds of 45, the most of any gun (the Rocket Launcher's 11.5, the Eye Book's 10.0), and under
the free Minigun into 6 bodies, so the mean hid the peak. The tools' crowds stop at 45 alive and a match holds up to
255, where a sweep's kills grow with the floor it covers while one body a shot does not, so the real lead is bigger
than the table's. And the rage put it past the boss cap below 54% of its holder's health (twice at a fifth: 1,232).
Scored on the axe alone (reach, arc), the reach is the score: 32 studs 6.46, 30 6.18, 28 5.97, under the Machine Gun.
The arc costs little score, because the tools' crowds come at the front, and a crowd that surrounds its holder pays
it in full:

| Reach, half arc | Score | r8/6 | r8/45 | r12/45 | Floor a sweep |
| --- | --- | --- | --- | --- | --- |
| 34, 90 (until 2026-12-06) | 6.78 | 1.91 | 13.23 | 13.56 | 1,816 |
| 34, 80 | 6.71 | 1.89 | 13.00 | 13.39 | 1,614 |
| **34, 70** | **6.63** | 1.89 | 12.84 | 13.13 | 1,412 |
| 34, 60 | 6.53 | 1.87 | 12.62 | 12.95 | 1,211 |
| 33, 90 | 6.64 | 1.86 | 12.90 | 13.29 | 1,711 |
| 33, 75 | 6.53 | 1.86 | 12.72 | 13.02 | 1,426 |
| 32, 90 | 6.46 | 1.82 | 12.54 | 12.93 | 1,608 |

So `HALF_ANGLE_DEG` 90 -> 70 (a fifth less floor a sweep, 6.63: still over the Eye Book, the top of tier 4) and
`RAGE_MOST` 2 -> 1.5 (924 a second into a boss in full rage, under the cap). Damage, swing rate, the slam and the heal
are as they were. The slash and its arc on the floor are drawn from the same number: filmed from above before and
after (`Assets/effects/axe/preview/nerf_compare.png`, `nerf_arc90`, `nerf_arc70`). Not played.

**A hunt of skulls (the Skull Staff, 2026-12-06)** is dealt in the tools as `WeaponService/Spells/Skulls` deals it
(`crowd.luau`, both on `SkullStaffCore.Plan`): cast at the nearest body's chest, its three skulls' bites are planned
from where the bodies stand, three a skull, each on another body, and each lands on its beat if its body still stands;
every 6th cast the Death's Head flies its line, chomping each body it closes on, and bursts into eight more skulls at
its stop. A hunter's shape is a melee's turned round: it finds the few, and its bites a second cap it in the thick.
What its rounds taught:

- **A plan has to know what is already coming.** Each cast planned onto the bodies as they stood, so every cast after
  the first spent its bites on bodies the last one had already doomed: 399 of 682 bites over a minute into 6 bodies
  landed on the dead. `TPrey.Left` is a body's health less the bites on their way to it, and a doomed one counts
  `DOOMED_STUDS` further off (taken only with nothing else in reach).
- **The few are found by reach, and their cap is travel.** At 16 and 18 studs (the first body round the aim, the next
  round the last bitten) it killed 1.87 a second into 6 bodies spread over the spawn arc; 60 and 60 only 2.95. A new
  body at 60 to 85 studs waits for the next cast, the fan and the flight, so into the few a skull is the Eye Book's
  case, not the Machine Gun's (4.07). 28 and 26 with skulls at 80 studs a second: 2.26.
- **Its numbers**: Damage 112 a bite (one bite kills a round 12 Basic and Fast), a cast every 0.85 s, `BOSS_SCALE` 1
  (a skull bites a boss once and burns out). 6.69 (7.76, 2.26, 6.89, 11.16, 9.95 over the five crowds), the top of
  tier 4 beside the Double Axe's 6.63, under 1% over it as the plan asked; 604 a second into a boss, the axe's 616 and
  well under the Eye Book's 933 and the cap. A cast every 0.5 s at 135 scored 6.41 with 11.6 and 11.8 into 45 and 619
  on a boss; every 0.75 s at 135 with long reaches 7.69: the rate is the knob for the thick crowds.
- Not counted by the tools: the Death's Head's swallowed kills fall nowhere (they count as kills), and a body's walk
  between the plan and the bite (a skull always reaches it: it homes). Not played in a match.

**A launched shark (the Shark Launcher, 2026-12-07)** is dealt in the tools as `WeaponService/Spells/Shark` deals
it (`crowd.luau`, both on `SharkCore.Run`): launched at the nearest body's feet on a flat floor, the shark leaves at 115
studs a second and slows evenly to 60% of it as it bends down and dives nose first into the ground on them, biting each
body its line passes within 3.2 studs of on its way (`PassShare` of the shot, shoved off its line); its dive bites every
body round it, the survivors shoved out. Every 6th shot the giant (2.6 times the blow, 1.85 times the reach, 0.8 of the
speed). The user asked for the best weapon by stats, so it is the top of tier 4, 6% over the Skull Staff. What its
rounds taught:

- **Its worth is the dive's reach, and the few are found by range.** At 55 studs of range every 0.8 s with a 7 stud
  bite it scored 4.74 (1.64 into 6 bodies: a body at 60 to 85 studs waits until it walks into range). With 90 studs
  of range, a 9 stud bite scored 6.0 to 6.2, 10 scored 6.4 to 6.6 and 11 scored 6.8, at any damage from 230 to 300 (a
  bite over about 230 kills every common body of the tool's crowds already).
- **It first swam under the floor** (dived 4 then 8 studs ahead, 6.84 then 6.94). The user sent it back ("it loses the
  shark element"): it flies now, lands sooner and bites what is at head height on its way, and scored 7.63 at the same
  numbers; a shot every 0.55 s with `PassShare` 0.3 brings it to 7.14. Then it dove into the ground at the end of its
  flight instead of landing (the user: "when it has no more 'power' it does a smoothly arc to the ground and goes
  under"), slowing as it goes, at 115 leaving (95 flat before): 7.12. Then it grew as it flew and hit harder the bigger
  it was (the user: "if the player shoots far from the enemy and lets the shark build up the size it does more damage"):
  0.6 of the shot as it leaves to 1.3 at full size (40 studs of flight), its reach 0.8 to all of it. The tool's crowds
  are fought near, so the score fell to 5.93 with the reach starting at 0.55; it is the reach that holds the score
  (0.55: 6.4 to 6.5, 0.7: 6.5, 0.85: 6.8 to 6.9 at a shot every 0.55 s), so a near shark is a little smaller and a far
  one much harder: 0.8 and a shot every 0.5 s, 7.21. What it bites on its way moves the score little
  (0.2 or 0.3 of the shot: 0.15), since it is sent at the nearest body and few stand on its line.
- **Its numbers**: Damage 260, a shot every 0.5 s, an 11 stud bite at full size (`SplashRadius`, which the smart aim
  weighs by), `PassShare` 0.3, `BOSS_SCALE` 0.58, `Speed` 115 slowing to 60%, `NEAR_POWER` 0.6 to `FAR_POWER` 1.3,
  `NEAR_REACH` 0.8. 7.21 (7.35, 3.09, 6.87, 11.55, 10.81 over the five crowds), 615 a second into a boss (at 20 and 45
  studs) beside the Double Axe's 616 and well under the cap (about 970).
- Not counted by the tools: the smart aim (it is sent at the nearest body), the toss (a survivor lands where it is
  shoved, drawn in the air meanwhile) and a wall or a ledge on its way (it dives in there). Not played in
  a match.

**A throw of dice (the Dice Cup, 2026-12-03)** is dealt in the tools as `WeaponService/Spells/Dice` deals it
(`crowd.luau`): thrown at the nearest body's feet on a flat floor (`Crowd.FlatCast`), `DiceCore.Throw` works out the
two dice on the shot's seed, each body a die rolls through takes ROLL_SHARE once, each die blows where it stops by its
face (shares 0.55 a 1 to 1.55 a 6, an average of 1), the survivors shoved out by the share's root, and doubles (one in
six) are one giant crush at 1.5 times both blows, 5 studs wider. Its worth is the blows' width: at 46 every 0.8 s with
blows 5 to 11 studs wide it scored 3.60, past the next tier's starter. **The score and the boss pull apart**: with
blows 4.5 to 10.5 studs, 28 fit the band (2.84) and dealt a boss 107, under the Double Barrel's 127. Narrowed to 3.5 to
9.5 studs, 34 scores 2.81 (x1.02 over the Boombox, x1.01 under the Assault Rifle) at 129 a second into a boss (both
dice rolling into it and blowing on it, a double's crush at its share); 33 scored 2.77 at 126 and 36 2.87. The band
between the tier's Legendary and the next starter is that thin: section 2's open question. Its best crowd is the thick
one (5.2 kills a second into 45 bodies, the Auto Shotgun's 3.1); into 6 bodies it is near the bottom of its tier (0.82).

**Its lucky throw (2026-12-03)**: every sixth throw (`DiceCore` LUCKY_EVERY, on the server's count) rolls each die
three times and keeps the best (LUCKY_ROLLS): each die a 5 or 6 seven times in ten (a plain one's one in three) and
doubles 30% of the time (one in six). Its blows are worth 3.02 shares of Damage on that throw against a plain throw's
2.17 (a double's crush counted), and the tools roll it too (`guns.luau`'s bossDps
weighs every pair of faces at its odds, plain and lucky). At 34 with blows 3.5 to 9.5 it scored 3.01 and 136 on a boss,
past the Assault Rifle. Less damage hit the boss floor first (32: 2.91 and 128, the Double Barrel's 127 under it), so
the luck was paid for in width: blows 3 to 8.5 studs (`FACE_RADIUS` 3, 4, 5, 6, 7, 8.5) at 34 score **2.81** again, at
136 a second into a boss. Width moves the score in steps the tool's runs do not hold to a hundredth (33 with 3 to 8.5
scored 2.74, 32 2.79): read three runs before trusting one.

**Square blows (2026-12-03).** The blow is drawn and dealt as a square square to the die's way (`DiceCore.InBlow`),
and dealt `GRACE` (0.75 studs) past its drawn sides, as every player blow is. At the round blows' 3 to 8.5 that scored
3.18 (a square holds 4/pi of the circle's ground, more with the pad). The reaches (the middle to a side) came in:
2, 2.75, 3.5, 4.5, 5.5, 6.75 scored 2.75; 2.25, 3, 3.75, 4.75, 5.75, 7 scored 2.92; **2.25, 3, 3.75, 4.5, 5.5, 6.75**
scores **2.79** (the Boombox 2.77, the Assault Rifle 2.85) at 136 a second into a boss, Damage 34 unchanged.

**The mega throw and the jackpot (2026-12-03).** Every 36th throw (`DiceCore` MEGA_EVERY) throws three dice, each the
best of nine rolls (MEGA_ROLLS: triple a lucky die's luck); fused dice are now a group (`DiceCore.Fused`: three of a kind
all three, TRIPLE_REACH 2 wider; else the first pair, the third blowing alone), and fused sixes are the jackpot
(JACKPOT_REACH 3 wider, JACKPOT_SHARE 1.5 harder). `DiceCore.Worth(faces)` is a throw's value on one body; the tools roll
it (`guns.luau`'s bossDps weighs every throw of faces at its odds: 30 plain, 5 lucky and 1 mega in 36). At Damage 34
that scored 3.09 at 149 on a boss. Damage alone barely moved it (31: 3.01; 30: 2.99): crowd kills are capped by width,
not by blow. The giant's extra reach came in (GIANT_REACH 5 to 2.5, the jackpot's kept) and Damage to **31**: **2.83**
(the Boombox 2.77, the Assault Rifle 2.85) at **136** a second into a boss. The lune harness's `Random` is not Roblox's,
so a seed's faces in the tools differ from the game's; their odds are the same.

**A score written down is the last run's.** Change the tool (a rule in `crowd.luau`, how it aims) and run `guns.luau`
again before recording any number: the Eye Book's 6.72 stayed in this table after the aim it was measured with was
taken out of the tool, while the gun as it stood scored 5.07. A rule the tool models has to be one the game plays (the
aim's pass is `WeaponController`'s, not a better player).

**A rock that grows each throw and a timed press (the Boulder, 2026-12-07)** is dealt in the tools as
`WeaponService/Spells/Boulder` deals it on `BoulderCore`: thrown at the nearest body's chest lined up, its line ends on
the floor; the throw's stage (eight, then again) goes through its Plough bodies, each taking the blow as it gets there
and shoved off the line, and bursts in the next with its stage's reach. `crowd.luau`'s `Crowd.BoulderTimed` scores it
with every press timed (thrown at the window's middle, 0.8 of the wait, the rock `TIMED_*` bigger) or on the plain
rhythm (`BOULDER_PLAIN=1 lune run tools/lune/guns.luau "$PWD"`); `tools/lune/one_gun.luau "$PWD" Boulder field=value`
scores one gun in two seconds. The score is the timed one, under the next tier's starter; the plain rhythm is what a
held trigger gets. At a throw a second, 220 and 12 studs scored 4.73 and 4.01; the user wanted it slower and harder
(round 2), and at 1.6 s 420 and 16 studs score 4.74 and 4.11. Round 3 throws a timed rock once it is whole,
SNAP_SECONDS (0.15) after the press, which cost 0.2 (4.53): 430 and 17.6 studs score 4.72 and 4.27. Its reach is its worth: at a throw a second 10 studs
scored 4.20 and 14 studs 5.00, where damage past a kill moved it little (150 to 190: 4.20 to 4.37).

## 4. Which number to turn

Keep a gun's `FireInterval`, `SpreadDeg` and `Range` where they are: they are how it feels and sounds. Tune the rest
by what the gun is:

- **Automatic guns** (UZI, AK-47, SCAR, Machine Gun): `Damage`. Once a bullet kills in one hit, more damage does
  nothing, and the gun tops out near one kill a shot. Past that, `Pierce = 1`.
- **An automatic gun that would out-shoot the next tier's starter on one body takes `Pierce = 1` instead of the
  damage** (SMG): the score is a crowd's, and a boss is one body. Without pierce an old tier 2 gatling needed 229
  damage a second for its place, over the rifle's 160, so the run's step to tier 3 was a step down on a boss.
- **Slow guns** (Revolver, Sniper, Heavy Sniper): `Damage` first, until the gun deals a boss more than its tier's free gun,
  then `Pierce` for its place in the crowd, so one bullet kills several bodies in a line and makes up for the wait
  between shots. Every shot is lined up through the crowd (`GunsCore.LineUp`), so a point of pierce is worth nearly
  a body a shot in a queue. More damage also one-shots more of the crowd, so the pierce that places it goes down
  (an old sniper went from 70 and pierce 4 to 160 and pierce 2).
- **Snipers also get a wide shot**: `HitRadius` 0.8 to 2.0 studs instead of a thin line, so a pierce through a crowd
  meets the bodies beside its line too (Sniper 0.8 and pierce 3, Heavy Sniper 2.0 and pierce 6).
- **A paid shotgun** (Pump Shotgun) takes `Pierce` over the starter's before damage: 96 over the Double Barrel's 88 with
  pierce 2 put it over the SMG (2.44) at 136 a second into a boss, under the Assault Rifle's 160. Ten pellets and 110 damage
  came out at 2.75 and 168: past the next tier's starter on a boss.
- **A slow gun's score moves in jumps too**: the Sniper was 3.92 at 92 damage and 4.31 at 95, where a shot starts
  to kill the commonest body outright; with the bodies 10% tougher (2026-12-02) the same jump is 4.07 at 100 and 4.29
  at 102 (an Exploding Zombie of round 8 has 102.5). Try the values either side.
- **Only when nothing else reaches the score, `FireInterval`.** With few enemies about, a slow gun kills at most one
  body a shot, so pierce and splash cannot lift it there. The Heavy Sniper at one shot a second scored 3.98 with 330 damage
  and pierce 5, under the minigun it is bought over; at 0.7 s, 240 and pierce 6 it is 5.53. It is still the cheaper
  of its tier's two: no slow gun reached the M249's 6.07.
- **Pin the kick when damage changes.** A gun without `RecoilDeg` kicks the camera by its damage
  (`GunsCore.KickDeg`: 0.35 + 0.03 per point, 0.4 to 3.5 degrees), and its arm jolt and shake follow the kick. A
  damage change alone would change the feel, so a rebalanced gun writes its old kick into `RecoilDeg`.

## 5. Adding a gun

1. Pick its tier, then a price inside that tier's band (section 2), and set its rarity to match. Put the model in
   that rarity's folder.
2. Try numbers before they go into its data: an overrides file
   (`return { ["Gun Name"] = { Damage = 40, Pierce = 2 } }`), then
   `lune run tools/lune/guns.luau "$PWD" overrides.luau`. Each run of every gun takes about 20 seconds.
3. Turn the number its kind calls for (section 4) until its score sits between its neighbours, with no gun marked.
4. Write the numbers into `src/Global/Data/Weapons/<Gun>.luau`, set `RecoilDeg` if the derived kick is not the feel
   wanted, and run the tool once more on the real data: the table must match the overrides run.
5. Update section 3's table here.
6. A gun that pierces: `lune run tools/lune/aim.luau "$PWD" "<Gun Name>"` shows how many bodies its shot goes into
   on flat ground, slopes, a deck and stairs, aimed plain and lined up. Its "worse" column must stay 0.

## 6. What the tool does not show

- **A single tough body's own moves.** The boss column is damage into a body that stands still and is always open to
  fire: a boss's dives, leaps and shields, and how much of a fight a slow gun's wait is wasted in, are not counted.
  Elites are not measured.
- **Floors.** The crowds stand on flat open ground. Slopes, decks and stairs, where a lined-up shot gains most, are
  measured by `tools/lune/aim.luau`.
- **Splash from a miss.** A rocket that hits the arena still blasts; the tool only blasts where a rocket stops in a
  body, so a launcher is a little better than its score.
- **A shove's second.** A shoved body then takes about a second to get back up to speed, which the tool does not
  model: the Double Barrel holds a crowd off better than its score.
- **Loadout levels.** The lobby's upgrade levels (`LoadoutCore.Damage`, +10% a level) are not counted, and are not
  applied in a run yet. Guns and abilities go to level 6 (five stars, one an upgrade bought; 5 until 2026-11-30), each
  upgrade `LoadoutCore.LevelCost`: 50 / 100 / 125 / 200 / 300 Gems for a starter or an ability, the price's 12% growing
  1.5 times a level for a paid gun (13,000: 1,550 up to 7,900).
- **How a gun works.** The Double Barrel breaks open and the Pump Shotgun is pumped after every shot, and the Revolver's
  cylinder turns: pictures (`Client/Utils/gunAction`), with no reload and no cost in time. A gun's `FireInterval` is
  all the tools count.
- **Focus.** Holding the aim keeps 0.4 of a gun's cone (`GunsCore.Tune.FOCUS_SPREAD`, 2026-11-29). Every tool here
  shoots the full cone: a player who holds the aim lands more pellets at range than the tables say, most on the
  guns with the widest cones (the shotguns, the miniguns). Not measured, and it costs the player nothing to hold.
- **Crits, pierce kept on an overkill, jackpots** (2026-12-01, VFX.md section 50) are modelled since 2026-12-02. A
  trigger pull is a crit 10% of the time at double damage (`GunsCore.Tune.CRIT_*`), rolled per shot in the crowds
  (`crowd.luau`, its own stream, so the crowd drawn is the same) and at its average (x1.1) on a boss; a spell's bursts
  are never one. A body a pellet pulverizes (4x its max health) costs it no pierce and the pellet goes on at 75%
  (`OVERKILL_PIERCE_KEEP`), as WeaponService deals it; past wave 4 few bodies are that weak, so it moves no score by
  more than the crits' noise. 2% of kills pay 5x their Gold (`RoundCore.JACKPOT_*`): `run.luau` pays kill Gold at its
  average (x1.08, never a boss's). What none of them shows is luck: a run's ladder step can come a wave early on a
  good streak of jackpots.

## 7. Ability prices in a run

An ability's run Gold price goes up by a step every time it is cast, and goes back to `Cost` when a new run starts
(`AbilityService.ResetRun`). A death keeps it. The step is set in each ability's data (`Data/Abilities/`):

- `CostStep` is what each cast adds to the next price.
- `CostStepGrowth` is what each cast adds to the step itself: 0 for a flat climb.
- `AbilitiesCore.CastCost` works out the price, and the Discount upgrade comes off after it, on both sides.

The two shapes come from Survive a Million Monkeys, measured in game:

| Kind | Cost | Step | Growth | Prices |
| --- | --- | --- | --- | --- |
| A grenade (cheap, cast often) | 50 | 6 | 0 | 50, 56, 62, 68 |
| A turret (what stays out and fights) | 50 | 20 | 5 | 50, 70, 95, 125, 160 |

- A move that just hits takes the flat climb. A move that leaves something on the field that keeps working takes the
  growing one, so it can't be spammed.
- Human: Foam Cannon has the grenade's numbers (50, 56, 62, 68, 74). Decoy has the turret's curve scaled to its 40
  price (step 16, growth 4: 40, 56, 76, 100, 128, 160).
- Gargoyle: Stone Ward leaves a statue that works, so it climbs too, gently, for a cheap cast made often (step 8,
  growth 1: 30, 38, 47, 57, 68). The Mandrake's Spitter Pod is the same kind of cast and takes the same climb; a
  level fed to a pod is a price of its own (`BogCore.Pod.UPGRADES`, 300 / 700 / 1,500), never climbing.
- Check a new ladder with `AbilitiesCore.CastCost` in lune, not by hand.
- **An ability's levels** (`Levels`, bought with Gems in the lobby, played in a run) are one entry a level past the
  first. The fifth (level 6, 2026-11-30) carries on each ability's own line, picked, not measured: Decoy pop 195 -> 270
  (215 -> 300 since 2026-12-02, with the bodies' health)
  and lure range 40 -> 48, Foam Cannon extra damage 1.8 -> 2.0 and range 36 -> 42, Orbital Cannon beam 10 -> 12 and
  charge 65 -> 55 kills.

## 8. Bosses

**The rule** (PlanBosses.md, "Every warning is a dodge"): a boss's warning is a dodge for a player who looks and a
hit for one who doesn't.

- Near death, when its wind-ups are at their fastest (`WindupTempoMin`), the worst spot of a close move leaves a player
  about 0.3 s to react, after 0.1 s of ping. The T-Rex's leave 0.29 to 0.37 s.
- A player standing in a warning is always hit. A move that leads its target (globs, spines, a pounce, the dive) also
  hits one who runs on without looking.
- No single blow takes more than a player's 100 health at wave 45. A sequence (the Quake, the Impale, the Flurry) may
  take more from one who stands through all of it.

**How it is measured:** `lune run tools/lune/boss.luau "$PWD" "<Boss Name>"`. It makes each move as `BossService` makes
it (only where it would land on its target, a blade turned onto them, a pounce or glob led), on flat ground, and gives
per move: the warning at full health and near death, the reaction its worst spot leaves, the share of spots dodged at
0.3 and 0.4 s, the share of players hit who run on or stand, and the damage a blow (and the most one move deals to a
player standing in it) at waves 15, 30 and 45. Try numbers with an overrides file keyed by the attack's
`AnimationName` (`return { Impale = { Radius = 7 } }`) as a third argument. Charges, dives and rings are not measured:
PlanBosses.md has the T-Rex's.

**The goal-changer** (the T-Rex's guards, the Spider Queen's sacs) asks a solo player for a damage a second to beat it
in time, and that stays under the starter a player holds by then with no card adding to it (the Assault Rifle's 176 a
second at wave 15 with its crits, the Minigun's 308 after; 160 and 280 until 2026-12-02, with the summons at 170 and
160):

| Boss, wave | Summons, health each (wave 1) | Time | Needed a second, solo |
| --- | --- | --- | --- |
| T-Rex, 15 | 4 Fossil Guards, 187 | 25 s | 93 |
| Spider Queen, 30 | 4 Egg Sacs, 176 | 20 s, about 7 s of it running between them | 290 |
| T-Rex, 45 | 4 Fossil Guards, 187 | 25 s | 227 |

Summons take the wave's and the party's health scale (`RoundCore.GetSummonHealthScale`, put on the boss as
`Components.SummonScale` by `RoundService`), never what a later boss has over it (section 9): a shield asks the same of
the guns at every boss. A party's need a second grows with its size.

### The Spider Queen (2026-11-27)

The scores near death, and what changed to get them:

| Move | Warning (full / near death) | Reaction left near death | Runner on autopilot hit | Blow at wave 45 (most a move) | Changed |
| --- | --- | --- | --- | --- | --- |
| Scythe Cross | 0.72 / 0.59 s | 0.32 s | 3% | 77 (77) | blades 5 -> 7 wide, warning from 0.2 s into the clip (`Delay` 0.85 -> 0.65) |
| Impale | 0.99 / 0.81 | 0.36 | 11% | 54 (108) | each stab's circle radius 4 -> 7 |
| Impale (under 50%) | 0.99 / 0.81 | 0.36 | 11% | 46 (139) | the same |
| Scythe Flurry | 0.77 / 0.63 | 0.37 | 0% | 46 (139) | blades 5 -> 7 wide, `DamageScale` 0.7 -> 0.6 (the Quake's) |
| Pounce | 1.43 / 1.27 | 0.35 | 100% | 77 (77) | circle 11 -> 13 (its legs' span), `Lead` 0.7 -> 0.85 (the dive's); 13 -> 18 on 2026-11-28 (below) |
| Web Volley | 1.10 / 0.90 | 0.57 | 100% | 31 (31) | none |
| Brood's drop | 1.20 / 1.20 | 0.55 | 0% | 46 (46) | sacs up 16 -> 20 s, sac health 450 -> 200 |

Before, every close move left 0.39 to 0.58 s near death and every spot was dodged even at 0.4 s, and the sacs asked a
solo player for 641 a second, so they always hatched. Two of the causes were in the code:

- **A blade landed by its edge.** A front strike was turned by fixed steps (0, 0.3, 0.55 rad either way) and took the
  first that touched its target, so the target stood at the blade's edge, one step from clear. Now it is turned to lay
  the blade's middle on them (`BossesCore.StrikeTurn`, still at most 0.55 rad).
- **The Flurry never opened on its target.** Its chops are mirrored (left, right, left) and the steps tried right
  before left, so the second chop was always the one laid on them. Now the first strike in its list that would land is
  laid on them.

The volley leaves more than 0.3 s: its warning is long (a glob's flight), and it leads, so a player who does not look
is hit.

**The pounce's circle 13 -> 18 (2026-11-28).** The user, having played it: "her pounce is too little for her size". At
13 the circle was her legs alone (she is about 25 studs across): the easiest of her moves, 0.73 / 0.58 s of reaction
left and a player running on hit 43% of the time. Tried in `tools/lune/boss.luau`: 16 left 0.44 near death and hit 55%
of runners, 18 left 0.51 / 0.35 and hit every one, 20 left 0.26 (a 0.4 s player out of 99%). 18 is in line with her
other moves; its landing effect is sized to the circle (`spiderFx.SLAM_RADIUS`). The volley spits one glob a beat at each player, where the T-Rex throws up to five
spines, and the sticky patch it leaves is the rest of its threat.

Its health and its sacs' were set again the same day with the rest of the run (section 9): 8,000 (64,200 at wave 30,
solo, with a later boss's 1.5 times) and 160 a sac; 8,800 (70,620) and 176 since 2026-12-02, for the guns' crits. How long its fight lasts is timed there, not fought: how long it is
open to fire (the hang, the flights) is an estimate.

### What the tool does not show

- **The web patch's slow** (0.45 of a player's speed for 6 s): a player in one is easier to hit than the table says.
- **Several players.** Each glob, pounce and blade is measured on one player.
- **Floors.** A warning stops at walls and ledges in the game (`TelegraphCore`); the tool's ground is open and flat.
- **One move after another.** Each move is measured on its own, from a standing start.

## 9. The run

**The rules**, for one player on the starter guns who takes a card after every wave:

- **A body is worth more than one bullet.** A Basic Zombie takes 3 or 4 pistol shots in the first waves, and 0.3 to
  0.4 s of the Assault Rifle or the Minigun after. Only the shotgun's blast puts one down at once.
- **Each gun step comes as the gun held starts to lose the wave.** The Double Barrel after wave 3, the Assault Rifle after
  wave 9, the Starter Minigun after wave 16, for a player who buys nothing else. Health levels and abilities push
  each a wave or two later. The first boss is the Assault Rifle's exam, and the Minigun what its Gold goes toward.
- **A wave grows from seconds to a minute and a half**: about 7 s of fire at wave 1, 26 s at 15, 47 s at 30, 86 s at 45.
- **Each boss lasts longer than the one before**: about 3, 4 and 5 minutes with the free guns, under half of what
  its 15 waves took. A paid gun shortens it, never past about 2 minutes.
- **A blow always counts.** After a blow a player takes no weaker one for 0.35 s (`CharacterService`'s hurt window), so
  a crowd costs its hardest blow a window, not one a body. A harder blow in the window lands for what it is over the
  hardest so far: a Fast Zombie's scratch never shields a player from a Heavy's fist or a boss's bite.

**How it is measured:** `lune run tools/lune/run.luau "$PWD" [players] [last wave]`. It fights every wave as
`guns.luau` fights a crowd (`tools/lune/crowd.luau`: the player stands still and shoots the nearest body), buys the next
gun step the moment the Gold is there, adds the average hand of cards, and times each boss: its health over the gun's
damage a second while it can be shot (70% of the fight, an estimate), plus each shield (its summons' health, or the
shield's own seconds). Per wave: the bodies and their health, shots and seconds on a Basic, the wave's seconds, the
share of bodies that reached a player who never moved and the health their blows took, the Gold. Per boss: the fight
against the way there, for three hands (no damage card, the average, Damage or Fire Rate whenever shown). Last, how
many blows of each enemy down a player, bare and built.

On 2026-12-02, solo, crits and jackpots counted (the Basic's shots are without a crit):

| Wave | Bodies | Gun held | Basic: shots, seconds | Wave, seconds | Bought after it |
| --- | --- | --- | --- | --- | --- |
| 1 | 6 | Pistol | 3, 0.80 | 6 | |
| 3 | 14 | Pistol | 4, 1.18 | 19 | Double Barrel |
| 4 | 18 | Double Barrel | 1, 0 | 9 | |
| 9 | 38 | Double Barrel | 1, 0 | 24 | Assault Rifle |
| 10 | 42 | Assault Rifle | 3, 0.28 | 16 | |
| 15 | 62 | Assault Rifle | 4, 0.40 | 26 | |
| 16 | 66 | Assault Rifle | 4, 0.39 | 29 | Minigun |
| 17 | 70 | Minigun | 7, 0.26 | 20 | |
| 30 | 122 | Minigun | 10, 0.35 | 47 | |
| 45 | 182 | Minigun | 12, 0.39 | 85 | |

| Boss, wave | Health, solo | Gun | Way there | No damage card | Average hand | Damage and Fire Rate first |
| --- | --- | --- | --- | --- | --- | --- |
| T-Rex, 15 | 20,460 | Assault Rifle | 6:40 | 3:55 | 3:03 (0.46 of the way) | 2:11 |
| Spider Queen, 30 | 70,620 | Minigun | 10:21 | 6:34 | 4:00 (0.39) | 3:06 |
| T-Rex, 45 | 112,860 | Minigun | 18:53 | 10:08 | 4:56 (0.26) | 4:38 |

A party of four: 2:34, 3:20 and 4:06 with the average hand, and the gun steps after waves 3, 10 and 19, as before
2026-12-02. With the average hand and a paid gun (worked from the table: the fight's shield seconds kept, its time on
the body scaled by the gun's damage a second into a boss): 2:21 (SCAR) to 2:36 (Sniper) at wave 15, 2:57 (Machine
Gun) and 3:25 (Heavy Sniper) at 30, 3:36 and 4:12 at 45; the Eye Book 1:53 at 30, 62 s of it on her body.

**What it was before, and what changed.** The same tool on the numbers of 2026-11-26: the whole ladder was bought by
wave 10, a Basic fell to 1 or 2 bullets until then, waves 1 to 15 took 6 to 12 s each, and the wave 15 T-Rex (63,600)
took 6:37 after a 4:58 way there (8:42 with no damage card). In a playtest, a player standing in 36 bodies took
nothing from more than half of their blows: any blow, however weak, shut out every other for 0.35 s.

| What | Before | Now |
| --- | --- | --- |
| Health a wave (`RoundCore` `HEALTH_PER_ROUND`) | +8% | +15% |
| First wave (`BASE_COUNT`) | 8 bodies | 6, still 4 more a wave |
| Basic, Fast, Heavy, Exploding, AoE Zombie health | 20, 12, 120, 30, 60 | 30, 18, 180, 45, 90 |
| A Basic's Gold | 2 | 3 |
| Ladder prices | 150 / 450 / 1000 | 150 / 1000 / 4000 |
| Starter Rifle, Starter Minigun damage | 18, 10 | 24, 14 |
| T-Rex, Spider Queen health (wave 1) | 30,000, 26,000 | 6,000, 8,000 |
| A later boss's health (`LATER_BOSS_HEALTH`, 2026-11-28) | the wave's alone | 1.5 times the boss before's, over it |
| Fossil Guard, Egg Sac, Spiderling health | 300, 200, 140 | 170, 160, 120 |
| The Decoy's pop | 60 (90, 130 by level) | 90 (135, 195) |
| A harder blow in the hurt window | nothing | what it is over the hardest so far |

Enemy damage, a player's health and its levels, the cards and the wave rewards were measured and left: a bare player
stands 13 blows of a Basic at wave 1 and 9 at wave 15, 4 and 3 of a boss, and a built one (every health level, the
average hand's armor) twice that.

### Crits and jackpots (2026-12-02)

Crits (+10% to every gun's damage, never a spell's) and jackpots (+8% kill Gold) went into `crowd.luau`, `guns.luau`
and `run.luau`, with the overkill pierce. Measured on the numbers of the day before, solo: every wave about 9% shorter
(6.0 s at wave 1, 24 at 15, 43 at 30, 78 at 45), every boss about 8% (2:49, 3:41, 4:32 with the average hand), the
Assault Rifle bought a wave early (after wave 8, with 43 Gold to spare), and the Machine Gun level with the Rocket
Launcher. Set again in the order of section 9's rebalance:

| What | Before | Now |
| --- | --- | --- |
| Basic, Fast, Heavy, Exploding, AoE Zombie, Spiderling health | 30, 18, 180, 45, 90, 120 | 33, 20, 198, 50, 99, 132 |
| T-Rex, Spider Queen health (wave 1) | 6,000, 8,000 | 6,600, 8,800 |
| Fossil Guard, Egg Sac health | 170, 160 | 187, 176 |
| Ladder prices | 150 / 1000 / 4000 | 150 / 1100 / 4000 |
| The Decoy's pop (it never crits) | 90 (135, 195, 270 by level) | 100 (150, 215, 300) |
| Sniper, SCAR, Eye Book (its hole) damage | 95, 30, 190 (760) | 102, 29, 209 (836) |
| Rocket Launcher | 300 every 0.6 s, 17.5 stud blast | 500 every 1 s, 25 stud blast |

- **A body takes what crits add**: 10% more health puts the waves and the starters' scores back where they were, and
  the Basic's shots stay 3 or 4 from the Pistol. The Pistol's 3 shots on a Basic of wave 2 became 4 (13.7 s, 11.6
  before), and wave 1 stays a second short (a crit and a shot kill a Basic).
- **The bosses and their summons took the same 10%**, so every fight is the same to the second, and a shield asks
  the same share of the starter it did.
- **The ladder's price is the jackpots' 8%**: the Gold by wave 8 is now 1,043 and by wave 9 1,354 (after the 150), so
  1,100 buys the rifle after wave 9 again, 57 Gold over the low end (a run's jackpots by then vary by about 25, an
  estimate). The Minigun's 4,000 keeps its wave 16, now with 207 to spare (9 before).

### Rebalancing the run

The order of work, each step measured before the next, since each moves the ones after it:

1. **Bodies** (`RoundCore`'s `HEALTH_PER_ROUND` and counts, `Data/Enemies` health), read off `run.luau`'s wave seconds
   and its shots on a Basic.
2. **The starters**, when a gun step stops being one (`guns.luau`'s first tables and `run.luau`'s wave seconds either
   side of a buy): a starter's damage, never its `FireInterval`.
3. **The ladder's prices**, from the Gold a run has made by the wave each step should be bought on, less the steps
   before it. On 2026-11-27, solo: 180 by wave 3, 1,129 by 8, 1,422 by 9, 4,131 by 15, 4,983 by 16 and 5,620 by 17
   (the boss's 250 counted from 16).
4. **Each boss's health**, from the gun held on its wave with the average hand: the fight's seconds, less its three
   shields, times 0.7, times that gun's damage a second, over the boss's health scale (the wave's, times
   `LATER_BOSS_HEALTH` for each boss of the run before it). Then the best paid gun of that tier: its fight must not
   drop to a single minute on the boss itself.
5. **Its summons**, from the same starter with no card: all of them within the shield's seconds (section 8).
6. **The paid guns**, back in order between the starters (sections 3 to 5, an overrides file), then `aim.luau` for
   every gun whose pierce changed.
7. `sim.luau`, the linters, and the two tables above written again.

What 2026-11-27 taught:

- **Tougher bodies favour a blast and a pierce over a stream of bullets.** With health up by half, the shotgun's step
  over the Pistol grew (3.7 to 5.1 times its score) and the Rifle's over the shotgun shrank (1.7 to 1.3), which left
  the paid guns of tier 2 no room. Raising enemy health means checking every ladder step again, not only the waves.
- **Stronger guns or fewer bodies give the same wave seconds.** Three more bodies a wave with the old Rifle and
  Minigun gave 27 s at wave 15 and 91 s at wave 45; four more with the new ones, 26 s and 86 s. The horde was kept.
- **An automatic gun's score moves in jumps**, where one bullet fewer kills the commonest body: Lavaforge went from
  6.98 at 60 damage to 8.52 at 66, the Corrupted Runes AK from 7.57 at 60 to 9.07 at 63. Try the values either side of
  one before settling.
- **A boss's fight cannot be made longer with the waves by its health alone.** Its health grows in a straight line
  with the wave, so from wave 15 to 45 it can at most triple (3.14 times, however steep the growth), and a player's
  damage on it grows 2.8 times over the same waves (a gun step and thirty cards), more with a paid tier 4 gun (5 times
  the Rifle's). On 2026-11-27 the wave 45 T-Rex fell in 1:28 to the Corrupted Runes AK, under a minute of it on the
  body. So each boss after a run's first has 1.5 times the one before over the wave (2026-11-28), and only the body:
  its summons stay on the wave's scale.
- **Which gun is held at the boss decides its health more than anything else.** The Minigun deals 1.75 times the
  Rifle. Moving the last gun step from before the first boss to after it is a bigger change to that fight than any
  health number, so fix the ladder before the bosses.
- **Lifesteal pays by the kill**, so tougher bodies weaken it: four levels heal about 22 a second at wave 15 now, about
  48 before. Regeneration (2 a second a level, after 4 s unhurt) is still far behind it in a wave. Left as it is.
- **The Gold that outlasts the ladder is large**: 19,400 by wave 30 and 52,000 by wave 45 against 5,150 for the ladder
  and 800 for every health level. Abilities, whose price climbs with each cast (section 7), and redeals are what it
  goes on.

**Survive a Million Monkeys, for scale** (measured in game on 2026-11-27, and its weapon pages): the Pistol deals 18 a
shot and 45 a second, the first monkey takes 4 shots and a big one 12; waves 1 to 5 bring 5, 7, 7, 9 and 12; a kill
pays 10 (a big one 15, a bomber 12); the gun steps cost 150, 750 and 2,500, the last bought about wave 20; each tier's
free gun deals 45, 100, 186 and 605 a second; a health level costs 10 more each time, from 10.

### What the tool does not show

- **A player who moves.** The model's player stands still: a wave's seconds are the gun's best, and the bodies that
  reach them and the health they take a worst case. Compare them between two sets of numbers, not with a playtest.
- **A boss fight itself.** The 70% of it the gun is on the boss is an estimate, the same for every boss.
- **Gold spent on anything but guns** (health levels, abilities, redeals), paid guns, equipment and potions.
- **Skipped waves.** Each wave is fought alone, to its last body, with 5 s of countdown and 4 s of cards between.

## 10. The daily rewards

`DailyRewardsCore.REWARDS`, set on 2026-12-03 after Survive a Million Monkeys' (it pays 500, 1,000, 2,500, 5,000,
10,000 and 15,000 Gems on days 1 to 6, a PERMANENT RPG found nowhere else on day 7 of week 1, and a 50,000 Gem chest on
day 7 of week 2):

- **Every week climbs the same**: 50 / 100 / 250 / 500 / 1,000 / 1,500 Gems on days 1 to 6, its climb at our prices,
  about a tenth of its (its Laser Cannon 250,000, ours 21,000). Six days pay 3,400, about twelve solo runs to wave 30
  (`RoundCore`: 6 Gems a wave, 60 a boss wave, 288 by wave 30).
- **Day 7**: the Rocket Launcher in week 1 (`TGun.IsDailyPrize`, section 2; 5,000 Gems once owned, as the 28 days
  start again), then 5,000, 7,500 and 10,000 Gems.
- Before, the days paid 50 to 500 (825 in week 1) and every week ended on a gun also sold for Gems (AK-47, SCAR, Heavy
  Sniper, Machine Gun).

## 11. Equipment sets

**The rule** (the user, 2026-12-04): each boss's set has a role, and a set is compared with the others by how far it
carries a run, never one piece's damage against another's. The Tyrant (the T-Rex's) is a lot of defence and a little
burst; the Brood (the Spider Queen's) is damage and a little sustain. Each boss's set is a little better than the last
boss's, with room left for the bosses still to come.

**How it is measured:** `lune run tools/lune/run.luau "$PWD" 1 45 Tyrant` (or `Brood`). `tools/lune/worn.luau` plays
the whole set in every wave through `crowd.luau`'s hooks (a step a frame, each gun hit for its marks, each kill, each
blow that lands on the player), counts the player's own health through it (their max, the regeneration, every heal and
down), and adds its damage a second on a boss, at the guns' 20 to 45 studs and within its tricks' reach ("near"). The
Tyrant is played on the game's numbers (`TricksCore`, its pieces' data). The Brood is not built, so it is played on
PlanEquipment.md section 5's numbers, and the two the plan has none for are set here (below); any of its numbers can be
tried without an edit: `BROOD="IMPALE_SHARE=2,POISON_STRENGTH=0.001" lune run tools/lune/run.luau ...`. Its last table
is the run with the set: the whole clock, the health blows took, the health bites and the regeneration gave back, the
downs, and how often each trick went off. With no set worn every number of section 9 is the same.

On 2026-12-04, solo, starter guns, the average hand:

| Set | Whole run | Blows took | Back from bites | Downs | T-Rex 15 | Spider Queen 30 | T-Rex 45 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| None | 47:55 | 27,514 | 0 | 211 | 3:03 | 4:00 | 4:56 |
| Tyrant | 38:29 | 9,137 | 0 | 45.7 | 3:03 (near 2:47) | 4:00 (3:53) | 4:56 (4:48) |
| Brood, first guesses | 29:06 | 6,677 | 4,101 | 17.3 | 2:12 | 2:29 | 2:45 |
| Brood | 36:01 | 11,914 | 5,510 | 47.3 | 2:49 | 3:32 | 4:13 |
| Brood, round 2 | 37:13 | 13,016 | 6,740 | 48.0 | | | |
| Brood, round 3 | 36:53 | 12,763 | 6,809 | 46.7 | 2:49 | 3:32 | 4:13 |
| Brood, heads | 37:26 | 13,439 | 7,489 | 44.7 | | | |

The Brood finishes the run about 6% sooner than the Tyrant and every boss sooner, and goes down as often: the faster
killer, where the Tyrant takes fewer blows and the Brood heals back what it takes. A little better, as its place says.

**Round 2** (2026-12-04, the user's: the legs stab only as far as they reach, and bring each body to the fangs): the
stabs' reach fell from 12 studs to 4.5 and the bites from every body within 10 to one at a time (1.1 s each) within
4.5. On the old numbers that ran 38:57 with 103 downs, behind the Tyrant (bites fell from 3,517 a run to 792). So a
bite is 15 health and +5% damage (was 3 and 3%) and a stab the whole shot (was half): 37:13 with 48 downs, again a
little ahead of the Tyrant at about its downs. Tried on the way: heal 7, 38:57 / 90.3 downs; heal 7 and the whole shot,
38:23 / 82.3; heal 12, 37:13 / 59.0; heal 15 with stabs every 0.3 s, 36:55 / 49.3. The boss times above are the first
row's: not rerun.

**Round 3** (2026-12-04, the user: "the legs range is too low, make them more longer"): the legs 1.8 times their first
length (were 1.35), the stab's and the bite's reach 6.5 (were 4.5), the webs 1.5 s (were 4: the balance's silk is a
reach round a standing player, so it does not see that). 36:53 with 46.7 downs: a little faster, at the Tyrant's downs,
so nothing else moved.

**Heads** (2026-12-04, the user: the legs take only the head, "the whole body can still explode normally", and it is
eaten whole): a body is eaten only as it goes down while the fangs are free, no longer queued for 0.6 s, so bites fell
from 805 a run to 682 (37:26 with 53.7 downs). A bite is 18 health (was 15): 44.7 downs, the Tyrant's 45.7, on a run a
minute faster. Tried: 17, 48.0 downs; 20, 40.3.

**What placed the Brood.** The plan gives no number for the impale's damage or the poison's strength. The first guesses
(the impale every 12 kills at the stomp's 4 times the shot, a poison stack 0.5% of a body's max health a second) put it
about a quarter faster than the Tyrant and with a third of its downs. Taken out one at a time from those guesses:

| Out | Whole run | Downs | What it shows |
| --- | --- | --- | --- |
| The impale | 35:11 | 44.0 | the most of its damage: 4 times the shot round the feet every 12 kills, into a crowd queued there |
| The bites | 33:05 | 95.3 | the whole of its defence: 3 health a kill near the player, and the damage stack |
| The poison | 34:49 | 31.7 | the most on a boss: a stack is a share of the body's max health, so it grows with the boss (0.5% doubled the Minigun on the Spider Queen, 4:00 to 2:29) |
| The stabs | 29:36 | 25.3 | little |
| The silk | 29:09 | 22.7 | little, as modelled |

So the impale is 2 times the shot (`worn.luau`'s `IMPALE_SHARE`) and a poison stack 0.1% of max health a second
(`POISON_STRENGTH`): 1.5 and 0.001 ran 36:54, 2 and 0.0005 36:51, 1.5 and 0.0015 36:09 (every one about as many
downs). Both are in the game since 2026-12-04 (`TricksCore.TRICKS.Impale.SHARE`, the Queen's Fangs' poison mark), and
`worn.luau`'s BROOD is the game's numbers. **The poison is the number to watch on a boss**: a
boss takes `DebuffsCore`'s `POISON_BOSS_SHARE` of it, on its whole health.

**The Tyrant against no set**: the waves' seconds add up to 1,185 against 1,750, a third less, and its blows take a
third of the health. That is likely more than PlanEquipment.md section 10 allows a set (+30% at most), though that cap
is written for a gun's score: not changed, the user's call.

### What the tool does not show

- **A player who moves.** The crowd queues at the feet of a player who never moves, so a blow round the feet (the stomp,
  the impale, the shield's burst) meets more bodies than it would, for both sets. A Brood player lays no trail standing
  still: the silk is a ring of `SILK_REACH` (15 studs) round them where a moving player's chasers would walk on it, a
  guess. The Tyrant stomps the moment one is ready and a body is in its reach (a jump in place).
- **A run's health and shield.** Each wave starts at full health with no shield (it grows 3 s in), as `run.luau` fights
  every wave alone.
- **A boss's blows.** On a boss only the set's damage is counted: the Tyrant's stomp each recharge and a shield's burst
  each time it grows, near; the Brood's poison always and its stabs near.
- **One piece, or two.** Only a whole set is played.

## 12. The level rewards

`LevelRewardsCore.RewardAt` (PlanLevels.md section 9), set on 2026-12-04. A level is 25 cleared waves, about 250 Gems of
waves (6 a wave, 60 a boss wave).

- **Free row**, from level 2: 50 + 10 Gems a level, at most 400 (from level 35), so a fifth to two thirds on top of the
  waves; a daily spin every 5th level, a Mutation Lab brew every 10th, 1,000 Gems every 25th.
- **Premium row** (the `LevelPass` pass, 499 Robux): twice the free row, 2,500 Gems every 25th. By level 25 it has paid
  about 9,400 Gems, 4 spins and 4 brews; by level 50 about 27,000 Gems, 8 spins and 8 brews. Against the shop (2,500
  Gems for 99 Robux, a spin or a brew about 22 Robux) that is 400 to 550 Robux by level 25 and 1,100 to 1,500 by 50:
  a player buying it near level 25 gets about their money's worth at once, and it pays on after.
- Where paid random items are restricted, a premium spin or brew is 150 Gems each.

## 13. The AFK world

`AfkCore.DEFAULTS` (the live `Afk` config key overrides them), set on 2026-12-05. A player in the AFK world is paid
every 60 s just for being there: 2 Gems (4 for a Roblox Premium member, as the old AFK place paid) and 0.5% of a level.

- **Against playing**: `tools/lune/run.luau` gives 30 waves in about 20 minutes for one player, 288 Gems and 120% of a
  level, so about 860 Gems and 3.6 levels an hour of waves. An hour in the AFK world is 120 Gems (a seventh) and 30% of
  a level (a twelfth): worth leaving a client in, never worth more than playing.
- **Nothing else scales it**: no Double Gems, no equipment, no streak. A session's totals ride a rejoin only to be
  shown again (the client carries them), so no rate may ever be read from them.
- A change goes in `MainConfig.json`'s `Afk` and `tools/configs/upload.py Afk`; the panel shows whatever the server
  sends.
- **Milestones** (planned 2026-12-08, `PlanAfk.md`): a daily ladder of 600 Gems in all over 4 h (50 at 15 min, 50 at
  30, 100 at 1 h, 150 at 2 h, 250 and a chest at 4 h) and a lifetime one (chests, VIP at 100 h, an AFK-only weapon at
  200 h). The user's first numbers (800 Gems in the first hour) paid more than an hour of waves; with the ladder, four
  hours pay about 270 Gems an hour, still under a third of playing. Time is counted on the server and saved in the
  profile, never read from what a rejoin carries.

## 14. The free rewards

`FreeRewardsCore`, set on 2026-12-06. Four steps that support the game (like, favorite, notifications, the group) pay
100 Gems each, once; all four done unlock the prize: the SCAR (Rare, `TGun.IsFreeReward`, never sold for Gems, kept
at its 7,500 worth for its levels' costs) and 200 Gems. Survive a Million Monkeys' free gift is 1,000 Gems and a gun;
its prices are about ten times ours (section 10), so its 1,000 is our 100, doubled by the user (2026-12-06: "50 and 100
is too low"), and a step pays a code's (`LAUNCH`, 100). 600 Gems in all, about two solo runs to wave 30: the gun is
still the prize. A player who already owned the SCAR gets the Gems alone.

## 15. The classes

How the six classes are balanced against each other, worked out on 2026-12-07 with `tools/lune/classes.luau`: each
class's two abilities, ultimate and passive are played in `run.luau`'s waves beside the starter guns (crowd.luau calls
its hooks, as it calls a worn set's), on each kind's server numbers. Run it as
`lune run tools/lune/run.luau "$PWD" 1 45 none <Class> <level> <pro|normal|noob>`; about 15 s a run, so the whole grid
(six classes, levels 1 and 6, three skills) is a minute on every core. `TUNE` tries numbers without editing
data (`TUNE="Spitter Pod.Damage=18,Frenzy.ChargeKills*=0.9,Pod.LIMIT=8"`: an ability's field at the level run, `*=`
for a share of its own value, and the pod's limit, feeding prices and `BogCore.LEVELS`): sweep with it, then write the
pick into the data and run the grid again.

**The rule** is the guns' (section 3): power follows rarity. Human (Common) < Witch (Uncommon) < Mandrake (Rare) <
Gargoyle (Epic) < Minotaur (Legendary) < Lich (Mythic), at level 1 and at level 6, for a normal player, each about 40 s
or more ahead of the one below (a class must beat the one under it clearly, not tie it: the user's, on the Gargoyle and
the Witch); a pro and a noob are checked for
the same order as far as the measure can tell. A run is the same every time, but an unrelated change moves it by up to
40 s (bodies' tables are walked in hash order, which follows memory), so classes closer than that are a tie. **The
measure** is the whole run's time to wave 45 with the downs beside it: a class is stronger
when its run is shorter.

**The players** are three bots (`SKILLS` in classes.luau), so a class that needs a good aim to work is seen: a pro casts
the moment an ability is ready and aims at the spot that takes the most bodies; a normal player reacts in 0.6 s and
aims at the nearest body, 2 studs off; a noob reacts in 2.5 s, aims at any body in reach, 4 studs off, and sits on a
charged ultimate for 6 s. What the server aims by itself (a Grasp's hunt, the swoops, the guards, the Orbital Cannon's
beam, the smart aim round a splash's crosshair) is the same for all three.

**Gold**: abilities may spend 30% of each wave's Gold while a gun step is left to buy, then everything (a player with
the Minigun holds 50,000 by wave 45 otherwise). Every class spends about 48,000 in a run, so the comparison is at one
budget; the price climbs (section 7) decide which ability gets cast.

The runs, normal player, before (the data of 2026-12-06) and after:

| Class | Level 1 before | Level 1 after | Level 6 before | Level 6 after |
| --- | --- | --- | --- | --- |
| Human | 35:55 (68 downs) | 39:28 (99) | 29:03 (7) | 32:42 (36) |
| Witch | 38:55 (137) | 38:55 (137) | 32:19 (31) | 32:30 (34) |
| Gargoyle | 37:28 (16) | 38:09 (29) | 32:25 (8) | 31:31 (6) |
| Minotaur | 37:06 (93) | 37:06 (93) | 32:16 (51) | 31:26 (44) |
| Lich | 37:08 (104) | 36:35 (101) | 31:13 (46) | 30:32 (38) |

After, pro: 38:41, 36:55, 36:21, 36:25, 36:00 at level 1; 31:26, 30:41, 30:37, 30:41, 29:38 at level 6 (the Witch,
Gargoyle and Minotaur tie: a pro gets the most from the classes that aim). Noob: 39:20, 40:23, 40:25, 38:48, 36:56;
33:23, 33:51, 32:43, 32:32, 32:33. A noob Human is ahead of a noob Witch and Gargoyle: the Orbital Cannon finds its own
crowds, the potions and the statues are aimed. The gun alone runs 47:55 with 211 downs.

What changed:

- **Human**: the Orbital Cannon kills every body it touches, so it carried the free class past every other: 6 s and 80
  kills became 4 s and 110 (levels 5, 95, 6 and 85). The Decoy's top levels climb less (pop 140 / 190 / 250, blast 15,
  cooldown 11, lure 44).
- **Witch**: Potion Toss's level 6 splash 80 -> 72 (a pro Witch at level 6 was second only to the Lich).
- **Gargoyle**: a statue's health grows with the wave's blows (`TField.WaveScale`, `Statues.Stand`): bites grow 2.8x by
  wave 45 and a fixed 600 stood a third as long there. Its base is 300 for it (400 / 550 / 700 by level). Stone Ward
  takes a growing climb (step 8, growth 1: section 7, it stays out and works). Shatter is where the statues pay (shard
  45 -> 70, 85 / 100 / 105), Awakening's swoop 200 -> 260 (320 / 420 / 460, reach 13 at level 5, 75 kills at level
  6), and all three have their fifth level (they had four: levels 5 and 6 cost Gems and gave nothing).
- **Minotaur**: its levels were worth less than the others': Bull Rush's heap 95 / 140 / 240, the Ghost Axe's level 6
  480 and 8 s, Frenzy's landing 600 / 850, 13 s at level 5, 60 kills at level 6.
- **Lich**: Corpse Lance spikes 50 -> 65 (90 / 120 / 190) and +8 a cast, the Grasp 160 -> 200 (260 / 340 / 520), and
  the guards' blows level with the ray (140 -> 160, 190 at level 3, 240 at level 6; they never levelled).

**2026-12-08, the Gargoyle's Shatter and Awakening reworked** (the user's): the Gargoyle always throws its own 4 shards
with its statues', awake statues shatter where they fly, and Awakening brings the statues up to 4 (the missing ones
dropped round the player, each a Stone Ward blow, waking as they land). No number changed. Normal player, level 1
38:09 (29 downs) -> 36:52 (15), level 6 31:31 (6) -> 31:43 (4); pro 36:21 -> 36:02 and 30:37 -> 30:29; noob 40:25 ->
39:07 and 32:43 -> 32:46. The gain is Awakening's (215,000 -> 262,000 dealt at level 1, normal): its own shards cut
from 4 to 3 changed nothing measurable (36:55). Before it, more than half of a level 1 bot's Awakenings found 2
statues or fewer (a fifth none, when one was dropped), so the old ultimate was weak early; at level 6 the bot stands
its 8 nearly every cast and the top-up never fires. That tied the Gargoyle with the Minotaur (37:06) and the Lich
(36:35) at level 1, so its charge went 90 -> 96 kills (levels 1 to 3; levels 4 and 6 keep 78 and 75), measured
against the other levers at level 1, normal: the swoop's 260 -> 190 only 37:19 (early bodies die to a swoop either
way), 10 -> 7 s nothing (36:50), charge 95 37:30, 96 37:15, 97 38:19, 100 38:31, 105 38:37, 115 40:20 (a step this
small is inside the run's noise). **The Gargoyle must beat the Witch clearly, not tie her** (the user's): her heals on
teammates, statues and turrets count for nothing solo, so a tie here is a Witch ahead in a party. Every class run
again on the same code (the Witch's splash now heals herself), normal level 1: Human 39:28, Witch 38:52, Gargoyle
37:15, Minotaur 37:06, Lich 36:17; pro 38:41, 36:54, 36:30, 36:25, 36:20; noob 39:20, 40:18, 39:09, 38:48, 36:59.
Level 6, normal: 32:42, 32:30, 31:43, 31:26, 30:34 (the Gargoyle's charge there is its own 75, unchanged).

**2026-12-08, the Mandrake placed and the ladder spaced.** The Mandrake came in at 29:12 with no downs (level 1,
normal): twelve pods never fell, all were level 4 by wave 25 and the class then had nothing to buy (20,000 Gold spent
where the others spend 48,000), so it outran the Lich by seven minutes. **A pod either outlives its biters or not, and
the run jumps by three minutes between the two** (about 30:00 against 34:30 at level 6, flipped by 4 kills of charge
or 15 health): a pod that kills its biters faster than they chew it stands for good and walls the player in, mended by
every Overgrowth. A class balanced on that edge swings with any change, so the Mandrake sits well inside the other
side, where pods are chewed down and planted again, as the plan has it ("health that monsters chew through", Gold the
main limit): pod health 160 -> 80 with no level adding health, at most 8 pods (12; the statues' number: 12 gave a pro
35:15 at level 1), feeding 60 / 120 / 220 -> 300 / 700 / 1,500 Gold, planting on the Stone Ward's climb (step 6 ->
8, growth 1), the thorns' level line 16 / 17 / 17 / 18 / 18 / 19 (up to 32 before; 18 at level 6 was 33:00, 19 32:11, the
steps are that coarse), spit reach 34 to 42 as before, Overgrowth 90 -> 105 kills (92 at level 4, 76 at level 6).
The bot keeps Big Bite's next price in hand (a 1 s cooldown spent every coin on pods and Big Bite was cast 40 times
instead of 63). Its parts at level 1 before the pods were cut: no ultimate 44:19, the ultimate alone 40:13, both
34:53, pods that deal nothing 39:04; the giant itself is worth about a minute, mending every pod the rest.

Five of the eight pairs of neighbours were under 40 s apart before (the Gargoyle and the Minotaur 9 s at level 1, the
Human and the Witch 12 s at level 6), so the ladder was spaced from the free Human down, with the charge of each ultimate as the lever (a damage figure 20% higher moved a run 10 s;
a charge 12% shorter 30 s to 50 s): Doomsday 100 -> 84 kills (75 at level 4, 66 at level 6) and Corpse Lance's top
spikes 190 -> 245 (the Lich's level 6 does not go under about 30:08 by its own numbers), Frenzy 90 -> 85 (70, 55),
Shatter's top shard 105 -> 110, the Cauldron's boil 30 -> 31 at level 1 and 45 -> 40 from level 4, the Orbital
Cannon's level 6 charge 85 -> 96 (the Human's levels were worth the most, 6:46 from level 1 to 6).

The runs, normal player (before: the day's earlier numbers above):

| Class | Level 1 before | Level 1 after | Level 6 before | Level 6 after |
| --- | --- | --- | --- | --- |
| Human | 39:28 (99) | 39:28 (99) | 32:42 (36) | 33:53 (46) |
| Witch | 38:52 (136) | 38:42 (124) | 32:30 (28) | 33:10 (35) |
| Mandrake | 29:12 (0) | 38:04 (56) | 26:59 (0) | 32:11 (4) |
| Gargoyle | 37:15 (20) | 37:15 (20) | 31:43 (4) | 31:35 (3) |
| Minotaur | 37:06 (93) | 36:34 (87) | 31:26 (44) | 30:54 (37) |
| Lich | 36:42 (102) | 35:34 (92) | 30:34 (39) | 30:15 (38) |

Pro, level 1: 38:41, 36:47, 36:51, 36:30, 34:55, 34:39; level 6: 33:12, 30:54, 31:12, 30:25, 29:41, 29:35 (the Witch
ties the Mandrake and the Gargoyle: a pro gets the most from the classes that aim). Noob, level 1: 39:20, 39:14,
38:53, 39:09, 38:04, 36:44; level 6: 34:19, 34:38, 34:59, 32:45, 31:54, 32:29 (the Mandrake's noob is the weakest
at level 6, below: the order breaks there by under 40 s but for it).

### What the tool does not show

- **A noob Mandrake plants few pods**: the bot waits its 2.5 s on an ability with a 1 s cooldown, so it plants
  about half a normal player's pods and a third of the free ones Overgrowth gives (0.35 s apart), where a real slow
  player would still press E again and again. Its noob runs are the class's floor, not its usual play.
- **Pods are planted 8 to 15 studs from a player who never moves.** In play the garden is left behind and chewed
  more, or planted in a choke and chewed less; which side of the edge above a real garden is on is the player's.
- **The player stands still**: a Bull Rush is dumped where it ends but its charger is back at the start; a Witch never
  walks into her ring; a Gargoyle never leaves its statues behind. Every class but the Gargoyle is hurt more here than
  in play, and the Gargoyle is hurt least of all: a body nearer a statue than the player bites it (the game's own rule,
  `enemiesUpdate`'s ward targets), eight at a time a statue, so a standing Gargoyle behind eight statues is all but
  never reached. Its downs are the model's, not the game's.
- **Solo**: a heal on a teammate counts for nothing, so the Witch's Cauldron ring, her potions on others and Midnight
  Ride's sparks are worth more in a party than here.
- **Bosses**: an ability on a boss is not counted (run.luau's boss fights are the gun's). The Orbital Cannon's boss
  share is a share a tick, so its shorter beam takes a third less off a boss.
- **Health levels, cards other than Damage, potions and equipment** are not in it.
