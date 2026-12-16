# Balance.md

How the guns, bosses, runs, rewards and classes are balanced, by measuring them with the headless tools in
`tools/lune/` (`guns.luau`, `one_gun.luau`, `crowd.luau`, `aim.luau`, `areaaim.luau`, `boss.luau`, `run.luau`,
`worn.luau`, `classes.luau`, `blackmarket.luau`). Read it before adding a gun or changing numbers in `src/Global/Data/Weapons`,
`Data/Enemies`, `Data/Abilities` or `RoundCore`. Current tuning lives in the data and the Cores: this file keeps the
rules, the methods, the scores to keep spacing against, and why values sit where they do. Section 9 is the order of
work for a rebalance.

**A score written down is the last run's.** Change the tool (a rule in `crowd.luau`, how it aims) and run `guns.luau`
again before recording any number: the Eye Book's 6.72 stayed here after the aim it was measured with was taken out of
the tool, while the gun as it stood scored 5.07. A rule the tool models has to be one the game plays (the aim's pass is
`WeaponController`'s, not a better player). Scores only mean something against scores of the same tool and bodies.

## 1. The ladder a run climbs

- **Four tiers, four steps.** The lobby loadout holds one gun per tier (`LoadoutCore`, `TProfile.Loadout.Equipped`).
  A run starts on the tier 1 gun and buys each next tier's for run Gold (`GunsCore.LADDER_PRICES`, `GunsCore.Ladder`,
  `WeaponService`). Section 9 has the wave each is bought on.
- **Every step must be a step up, whatever the player equipped.** So a tier's weakest gun, its free starter, has to
  beat the strongest gun of the tier below.
- **The four starters set the difficulty.** A player who bought nothing climbs Pistol, Double Barrel, Assault Rifle,
  Starter Minigun, and the waves are tuned against that climb. Change a starter only together with the rounds
  (`RoundCore`), then run `tools/lune/run.luau` (section 9) and `tools/lune/sim.luau`.

## 2. Price, rarity and tier go together

A gun's price is its tier's: what it is worth in a run. Its rarity is how special it is **inside its tier**, not among
every gun (the user, 2026-11-30: "they are uncommon in their tier"): the free starter is Common, a plain paid gun
Uncommon (every gun of the BlockyGunz pack: "they are the base weapons"), and Rare to Mythic are kept for the special
weapons (PlanWeapons.md). **Every class bundle's weapon is its tier's Mythic** (the user, 2026-12-09).

| Tier | Starter (free) | Paid guns (Uncommon) and specials | Gems band |
| --- | --- | --- | --- |
| 1 | Pistol | UZI, Revolver; Rare Multi Pistol, Epic Fireball, Legendary Hand Crossbow, Mythic Spatula, Mythic Potion Flask (the Witch Bundle's) | 700-900, specials 1,200-2,100 |
| 2 | Double Barrel | SMG, Pump Shotgun; Rare Auto Shotgun, Epic Whip, Legendary Boombox, Mythic Dice Cup, Mythic Frog Launcher (the Mandrake's) | 1,800-2,600, specials 3,400-5,000 |
| 3 | Assault Rifle | AK-47, Sniper; Rare SCAR (the free rewards' prize, section 14), Rare Grenade Launcher, and the specials of section 3's table | 6,000-7,000, specials from 7,500 |
| 4 | Starter Minigun | Heavy Sniper, Machine Gun, and the specials of section 3's table | 12,000-13,000, specials 25,000-28,000 |

Each gun's price and rarity are in its data file.

- A starter is `Price = 0` and `Rarity = "Common"`, and only a starter is either. One per tier: `LoadoutCore` takes
  the gun of price 0 as the tier's starter.
- A new gun's price sits inside its tier's band, and its rarity says how special it is in that tier.
- **A gun only the daily rewards give** (`TGun.IsDailyPrize`: the Rocket Launcher, week 1's day 7) and **one only a
  bundle gives** (`Bundle`) keep a price as their worth (their place in the tier, their upgrades' cost), but no Gems
  buy them and no shop features them (section 10).
- **Gems buy Uncommon and Rare weapons only** (the user's, 2026-12-15): every Epic, Legendary and Mythic they bought is
  the black market's (`TGun.IsBlackMarket`, section 16), its price kept as its worth in shards and its levels' cost.
- **A bundle weapon's Gems twin is plainer**, never better than the paid one (the Fireball under the flask).
- **The rarity is also a folder.** `GunsCore.GetModel` loads the model from `Assets/models/Guns/<rarity>/`, so a
  rarity change moves the model file.

## 3. Power follows price

**The rule:** every gun kills faster than the cheaper guns of its tier and every gun of the tiers below. A starter is
the weakest of its tier and still beats the whole tier below, because buying it is the run's next step.

**And on a boss:** no paid gun deals one big body less damage a second than its tier's free gun. A boss is one body,
where pierce and splash count for nothing, so a crowd gun can top the crowd score and still be the worse buy against a
boss (until 2026-11-28 five old guns were: two tier 2 snipers and all three paid tier 3 guns).

**How it is measured:** `lune run tools/lune/guns.luau "$PWD"`. Its last table ranks every gun by tier, then price, and
marks any not above the one before it, and any under its tier's free gun on a boss. The score is the geometric mean of
kills a second over five crowds of the round's own mix (round 4 at 20 alive; round 8 at 6, 20 and 45; round 12 at 45):
geometric, so a gun that shines in one crowd cannot top the list on it alone. Damage a second says nothing here: a
slow gun that one-shots wastes most of its damage, and a gun that pierces kills several bodies a shot. The boss column
is damage a second into each boss's body standing 20 and 45 studs off, misses and a slow gun's wait counted, crits
counted. `lune run tools/lune/one_gun.luau "$PWD" "<Gun Name>" [Field=value ...]` scores one gun the same way in two
seconds: tune with it, then run `guns.luau` once for the table.

The scores, the spacing to keep (2026-12-09), with each gun's damage a second into a boss in brackets:

| Tier | Starter | Paid guns, by price |
| --- | --- | --- |
| 1 | Pistol 0.32 (33) | UZI 0.58 (61), Revolver 0.95 (60), Multi Pistol 1.00 (66), Fireball 1.15 (47), Flare Gun 1.24 (55, Plus members' own), Hand Crossbow 1.40 (59), Spatula 1.43 (74), Potion Flask 1.44 (70, the Witch's) |
| 2 | Double Barrel 1.59 (127) | SMG 2.23 (132), Pump Shotgun 2.38 (149), Auto Shotgun 2.64 (145), Whip 2.73 (149), Boombox 2.77 (136), Dice Cup 2.83 (136), Frog Launcher 2.84 (136, the Mandrake's) |
| 3 | Assault Rifle 2.85 (176) | AK-47 3.51 (234), Sniper 4.29 (224), SCAR 4.42 (299), Grenade Launcher 4.52 (236), Freeze Ray 4.62 (253), Lightning Staff 4.65 (296), Electric Guitar 4.71 (304), Boulder 4.72 (364, every press timed; 4.27 on the plain rhythm, the Gargoyle bundle's) |
| 4 | Minigun 4.75 (308) | Heavy Sniper 5.36 (377), Machine Gun 6.06 (462), Rocket Launcher 6.42 (550), Harpoon Gun 6.44 (579), Laser Cannon 6.48 (594), Eye Book 6.60 (933), Double Axe 6.63 (616, the Minotaur bundle's), Skull Staff 6.69 (604, the Lich bundle's), Shark Launcher 7.21 (615, its own bundle's) |

**Since every area grew 1.25 times (2026-12-14) the numbers above are old** (2026-12-15, `crowd.luau` now dealing the
spells' own reaches at the gun's `AreaScale`, which it had left out, so every spell gun read low). Tier 4: Minigun 4.67,
Heavy Sniper 5.09, Machine Gun 6.15, Rocket Launcher 6.38, Harpoon Gun 6.87, Laser Cannon 6.51 (it has no area to
grow), Eye Book 7.14, Skull Staff 7.15, Double Axe 7.60, Shark Launcher 8.94. **The Rocket Launcher's blast went 25 to
21 studs** (the user's yes): at 25 it scored 8.18, a Rare over every Epic, Legendary and all the Mythics but the Shark.
The Laser Cannon still sits under the Harpoon Gun. The weapon pads sell by these scores (`WeaponPadCore.POWER`).

A new paid gun goes between its tier's starter and the next tier's starter, at the place its price gives it, with room
on both sides: about 5-15% over the gun priced just below it. Tier 2's band between its Legendary and the next starter
is thin (the Dice Cup and the Frog Launcher both sit at 2.83-2.84 under the Assault Rifle's 2.85): real room there means
raising the Assault Rifle, a whole-run rebalance (section 9). **The boss cap** is about 970 a second (section 9, step
4): no gun's boss column passes it, so the wave 30 Spider Queen's fight on her body stays over a minute.

**Every other tier's Legendary has a moment of about 10 studs** (the Boombox's ring, the Lightning Staff's strike) and
sits x1.01-1.02 under its Mythic.

**Crits and the bodies' 10% more health (2026-12-02) cancel on the starters**: their scores moved under 0.05, and every
boss column rose about 10%, as every boss's health did. A spell's bursts are never crits, so a spell takes 10% more
damage to keep its place (the Eye Book).

**The SCAR went Rare (2026-12-06)**, the free rewards' prize, between the Sniper and the Grenade Launcher. Its damage
alone could not land there (33 scored 4.16, 34 scored 4.59: 34 kills a round 8 body a shot sooner), so the fire rate
takes the step: 34 every 0.125 s scores 4.42.

**A bundle's weapon one tier a class rarity (2026-12-08)** (PlanWeapons.md's opening): the Witch's flask moved to tier
1 (below, "The flask in tier 1", then "The Potion Flask"). The Mandrake's **Frog Launcher** (2026-12-09) is tier 2's
Mythic, level with the Dice Cup: four landings a shot, each a squash and half of it splashed; its worth is the
landings' damage (20 scored 3.21, 16 2.96, 15 2.84), and `FrogCore.BOSS_SCALE` lifts its boss column over its tier's
free gun (at 1 it dealt 113). The tools aim it at the nearest body's feet, not by the smart aim, so they count it low.

**A shot that bursts aims itself (2026-12-05).** Every gun with a `SplashRadius` but the Boombox and the Eye Book is
sent where its burst reaches the most bodies near the crosshair (`AreaAimCore`; Architecture.md, WeaponService).
`guns.luau` does not aim that way yet: it counts these guns' crowds low, so aim the tool through `AreaAimCore` before
the next rebalance of them. The grenade's and the flask's lobs fly all but flat (an apex of a tenth of a stud over 25
studs, `tools/lune/areaaim.luau`): a front row stops them, so they cannot be counted as landing past it.

Each special weapon below is dealt in the tools as its server code deals it (`tools/lune/crowd.luau`), and the note
says what places it. Its numbers are in its data file and its Core.

**A spell (the Eye Book, 2026-11-30)** (`WeaponService/Spells/Eye`): a small eye lands after its flight where its
body now is (it homes), gathers and bursts; every 12th shot the hole. **A spell's aim passes over any body an eye
already up will burst on** (`WeaponController`'s `spellPoint`; the tool aims the same): aimed at one body until it
fell, the eyes after the first were wasted (5.07). With the pass, damage counts and the cast rate less; without it no
rate or damage reached the Machine Gun. Its boss column is the bursts alone, capped by the boss cap (933).

**A shot that flies (the Rocket Launcher, 2026-12-01)**: stops in the first body on its line (or at its range) and
bursts when it gets there, the bodies having walked on. Its worth is the blast's width, not its rate. Slowed to a
rocket a second (2026-12-02, the user: it "should have less fire rate"), the blast grew to keep its place (24 studs
6.22, 25 studs 6.42). The shove costs a little score (about 0.2) by spreading the next rocket's crowd. Its look is sized
from the radius (`gunFx`'s `BlastScale`).

**A harpoon that carries what it skewers (the Harpoon Gun, 2026-12-06)** (`WeaponService/Spells/Harpoon`): fired at
the floor behind the nearest body, every body on its line takes Damage as the tip reaches it, the first `Most` that
live ride the shaft, and the slam at the stop grows with the pile (`Slam` + `PerBody`, `Radius` + `RadiusPerBody`). A
boss stops it. **One harpoon is out at a time** (the user: firing again while one flew was wrong): the tool waits for
`HarpoonCore.HomeAfter` too, `FireInterval` being only the least between two. A slam big on its own could not reach
the Rocket Launcher without dealing a boss far past the Laser Cannon, so the slam is small and grows with the pile;
the tool's crowds die on the shaft, so it counts the pile's slam low.

**A lob (the Grenade Launcher, 2026-12-01)** comes down on the body aimed at after its hang (`TGun.Lob`), dealt as a
rocket from there. Played as a rocket on its line it scored less: the line stops at the first body and the lob does
not. Its worth is the crowd (8.1 kills a second into 45, the Sniper's 5.8); into 6 bodies it is under the Sniper.

**A chill (the Freeze Ray, 2026-12-07)** (DebuffsService, the gun's Chill mark): each hit on a body that lives builds
it (never on a boss), slowing it; built through, the body is brittle for `BRITTLE_SECONDS` (every blow times
`BRITTLE_SCALE`), and one killed brittle shatters into its nearest neighbours, which can shatter in turn. `guns.luau`'s
single body adds the brittle (`chillScale`). **A charged ray** (`TGun.Charge` inside its `FireInterval`: the tools
count the cycle, not the first press's wait) through up to 8 bodies, the second ray freezing. A slow gun lives on its
line (through 4 bodies it was 3.66, through 10 5.13). Its first numbers (a ray every 0.25 s through one body) scored
the same and read as a stream of bolts (the user): a ray goes through.

**A fire that travels (the Flare Gun, 2026-12-06)** (DebuffsService, the gun's Burn mark): a flying shot with no blast
sticks in its body, lit before the blow; every burning body ticks, its `Catch` lights every body that close, its
`Spread` passes the fire from a body that dies burning to the nearest; always the same fire with the time it has left.
`guns.luau` adds the burn the next shot relights (`burnShare`). **A flare that burns only its body is a single-body
gun** (1.16 at tier 3, a kill a shot at most). **The catch spreads one body a tick**: a tool that let a caught body
light its neighbours in the same pass scored too high. Moved to tier 1 (free for Roblox Plus members, PlanWeapons.md
section 3) and scaled to its crowds; **`Catch` is the number to move first** (the crowds' spacing answers it: 2.8
scored 0.94, 3 1.26).

**A shotgun that fires as fast as you click (the Auto Shotgun, 2026-12-01)**: the Pump Shotgun's pellets every 0.3 s
instead of 0.7, each weaker. **Pierce places it**, as section 4 says for a paid shotgun: with pierce 1 it took damage
that dealt a boss more than the Assault Rifle. Its worth is the crowd; its shove is small so a fast shot does not
spread the crowd its next shot meets. `aim.luau`'s "worse" column is 0 on every floor.

**A swing (the Spatula, 2026-12-02)** (`WeaponService/Spells/Smack`): swings at the nearest body once it is in reach
(a melee waits for the crowd to walk in, so the 6-alive crowd is its weakest), the body it meets takes the blow, each
body it kills is batted on SpatulaCore's flight and bowls over the bodies near its line (two deep), every 8th swing the
flip. **The blade meets the nearest body only** (`MAX_STRUCK` 1): every body in a sector scored 4.10, since the crowd
queues at the feet; narrowing the sector or the damage made a smack a tickle. The bowl is worth a little (about 0.1).
**One smack puts a wave 1 Basic (33) down**, the fantasy of the weapon. The boss column is every blow landing on a
boss stood at: a melee's range is not the guns' 20 and 45 studs.

**A fireball (the Fireball, 2026-12-03)**: a shot that flies, dealt as a rocket, leaving the palm `FireballCore`
RELEASE after the cast. Its worth is the burst's width, and it jumps where the crowd's spacing is passed (5 studs 0.91,
6 studs 1.27). It still takes a wave 1 Basic in one ball.

**A bolt that sticks (the Hand Crossbow, 2026-12-03)**: a flying shot that hurts its body and joins its stack, which
blows `Stick.Fuse` after its first bolt, the body the whole of it and the rest within the stack's radius the splash's
share. **Its worth is the blow's radius, not its damage.** The first round (a 1 s fuse holding two or three bolts, a
blow of 5 studs at best) read as underwhelming next to the Fireball (the user); the fuse now outlasts four shots, and
four bolts blow about 8 studs wide. **A bigger bolt hit scores less**: the bolts kill the body before its stack grows.

**A thrown flask (the Poison Flask, 2026-12-02)** (`WeaponService/Spells/Flask`): breaks where its body stood after
its lob, everything within its splash takes Damage, and its puddle lies there; a body in any puddle takes one puddle's
tick each FlaskCore TICK, so piled puddles do not stack. **Its worth is the puddle's radius and how long it lies**,
more than the break.

**The flask in tier 1 (2026-12-08).** At a quarter of its tier 3 numbers in the same puddle it still scored 2.92: only
a smaller puddle (5 studs for 3 s) brings it into tier 1's band. The break steps the score where it starts to take
round 4's bodies alone. Its splash stays its puddle's radius, so what is drawn is what is dealt.

**The Potion Flask (2026-12-09, Mythic).** Five potions, one a throw from a shuffled bag (`FlaskCore.PotionOf`: every
five throws hold all five, never one twice running), each laying its own debuff with its break and from its puddle
every second tick (`POTION_MARKS`), each its own damage kind (`FlaskCore.KINDS`), and every 8th throw the big potion
(`BIG_*`). `crowd.luau` keeps every debuff a mark lays and `guns.luau` runs its boss figure as a loop of its throws.
What it taught:

- **Its puddle is most of its worth, so the big puddle grows least**: with reach and damage both 2.5 times, one big
  throw in eight added 0.41 with no marks.
- **A puddle lays its marks as a blow of its own ticks since the last mark tick** (`TThrow.PuddleBlow`): a shock built
  by blows of the break's damage struck again and again.
- Frost through at once on the big potion shatters chains through a crowd: it chills partway.
- Alone, each potion scores about 1.2 to 1.3; the bag with the big one 1.44, level with the Spatula (a bundle's Mythic
  sits on its tier's Gems Mythic), most of its boss column the poison's stacks.
- A piece favouring a damage kind boosts a fifth of the throws (the Queen's Fangs' Poison, the Phylactery's Arcane).

**A bolt that jumps (the Lightning Staff, 2026-12-02)**: a plain shot, and from the body it stops in the bodies
`GunsCore.ChainOrder` picks as it is fired, each struck shortly after the one before for its share; every 6th shot a
thunder strike (`TGun.Strike`, the user's) on that body. With the strike the bolt and its jumps came down to keep the
chain-alone score (a bigger strike reached past the next tier's starter). Its best crowd is the thick one.

**A beat (the Boombox, 2026-12-03)** (`WeaponService/Spells/Beat`): beats once a body is in reach, the ring runs out
at RING_SPEED, each body reached takes the blow and walks slowed, every 4th beat the drop. **A ring round the feet hits
every body queued there**, so past a small blow its score hardly moves and a small blow places it. That deals a boss
far under its tier's free gun, so a boss takes `BOSS_SCALE` of each beat. The slow buys the player room the tool does
not count. **The beat's grace (2026-12-03)**: the blow runs `BoomboxCore.Tune.GRACE` ahead of the drawn ring and past
its edge (a body the player sees touched is always hit; `BoomboxCore.HitFront` in the tools), which cost a point of
damage to keep its place.

**A strum (the Electric Guitar, 2026-12-03)** (`WeaponService/Spells/Strum`): a wave in a cone down the aim from the
feet (`WAVE_SPEED`), shoving each body back; every 8th strum's pyro rolls fire over the cone. **A cone is weak on a few
bodies and strong on a crowd, and its size places it, not its blow**: a big enough cone kills bodies about as fast as
they walk in (round 2's wider, longer wave at 32 studs scored 5.76, so the reach came back to 28). The damage keeps a
round 1 Basic to one strum. A boss takes `BOSS_SCALE` of each strum.

**A crack (the Whip, 2026-12-03)** (`WeaponService/Spells/Crack`): the lash reaches its body's distance
(`WhipCore.Reach`), and `CRACK_AFTER` later the bodies at its sweet spot take the crack's power, those its lash crossed
`LINE_SHARE`. **A lash of fixed length scored 1.22**: the crowd walks in under it, so the cracker lands where the aim
is and distance is worth more damage (the design's "rewards keeping your distance"; `NEAR_POWER` is what the tool's
queuing crowd punishes most). A player who backs off gets more than the tool counts. One crack takes a wave 1 Basic at
any reach. `CRACK_AFTER` was lengthened because the wind-up read as a snap (2026-12-03); the score held.

**A combo of sweeps and a slam (the Double Axe, 2026-12-04)** (`WeaponService/Spells/Chop`): a sweep lands on every
body within `AxeCore` REACH and GRACE and HALF_ANGLE_DEG either side of the aim; every fifth swing the slam, bursting
ahead and running a fissure on. The tool's player stands at full health, so the rage and the heal on each kill are
never in its score. **Its worth is its reach, not its damage**: a sweep kills what it reaches (at 20 studs every damage
from 160 to 320 scored the same). As the tier 4 Mythic (the user's) each stud of reach moved it about 0.15. A bundle's
weapon at a rarity with a free one to come (the Eye Book's twin), so it needs no twin of its own.

**The Double Axe nerfed (2026-12-06).** Its place was right but its shape was not: the most kills of any gun into the
crowds of 45 and under the free Minigun into 6, so the mean hid the peak. The tools' crowds stop at 45 alive and a
match holds 255, where a sweep's kills grow with the floor it covers, so the real lead is bigger than the table's; and
the rage put it past the boss cap below 54% of its holder's health. **The arc costs little score, because the tools'
crowds come at the front; a crowd that surrounds its holder pays it in full:**

| Reach, half arc | Score | r8/6 | r8/45 | r12/45 | Floor a sweep |
| --- | --- | --- | --- | --- | --- |
| 34, 90 (until 2026-12-06) | 6.78 | 1.91 | 13.23 | 13.56 | 1,816 |
| 34, 80 | 6.71 | 1.89 | 13.00 | 13.39 | 1,614 |
| **34, 70** | **6.63** | 1.89 | 12.84 | 13.13 | 1,412 |
| 34, 60 | 6.53 | 1.87 | 12.62 | 12.95 | 1,211 |
| 33, 90 | 6.64 | 1.86 | 12.90 | 13.29 | 1,711 |
| 33, 75 | 6.53 | 1.86 | 12.72 | 13.02 | 1,426 |
| 32, 90 | 6.46 | 1.82 | 12.54 | 12.93 | 1,608 |

So `HALF_ANGLE_DEG` 90 -> 70 (a fifth less floor a sweep, still over the Eye Book) and `RAGE_MOST` 2 -> 1.5 (full rage
under the boss cap). The slash and its floor arc are drawn from the same number (filmed from above,
`Assets/effects/axe/preview/nerf_compare.png`). Not played.

**A hunt of skulls (the Skull Staff, 2026-12-06)** (`WeaponService/Spells/Skulls`, both on `SkullStaffCore.Plan`):
three skulls' bites planned from where the bodies stand, three a skull, each on another body; every 6th cast the
Death's Head chomps its line and bursts into more skulls. A hunter's shape is a melee's turned round: it finds the few,
and its bites a second cap it in the thick. What it taught:

- **A plan has to know what is already coming**: each cast planned onto bodies the last had already doomed (399 of 682
  bites into 6 bodies landed on the dead). `TPrey.Left` is a body's health less the bites on their way, and a doomed
  one counts `DOOMED_STUDS` further off.
- **The few are found by reach, and their cap is travel**: a new body 60 to 85 studs out waits for the next cast, so
  into the few a skull is the Eye Book's case, not the Machine Gun's.
- **The rate is the knob for the thick crowds.** One bite kills a round 12 Basic and Fast; a skull bites a boss once
  and burns out (`BOSS_SCALE` 1).
- Not counted: the Death's Head's swallowed kills, a body's walk between plan and bite. Not played in a match.

**A launched shark (the Shark Launcher, 2026-12-07)** (`WeaponService/Spells/Shark`, both on `SharkCore.Run`): it
leaves fast and slows as it bends down and dives nose first into the ground on its target, biting each body its line
passes (`PassShare`), its dive biting every body round it; every 6th shot the giant. The user asked for the best weapon
by stats, so it is the top of tier 4, about 6% over the Skull Staff. What it taught:

- **Its worth is the dive's reach, and the few are found by range** (55 studs of range left the far bodies waiting; at
  90 each stud of bite moved the score about 0.4, at any damage over about 230, which kills every common body).
- It flies, never swims (the user: under the floor "it loses the shark element"), and dives smoothly at the end of its
  power (the user: "when it has no more 'power' it does a smoothly arc to the ground and goes under").
- **It grows as it flies and bites harder the bigger it is** (the user: "if the player shoots far from the enemy and
  lets the shark build up the size it does more damage"; `NEAR_POWER` to `FAR_POWER`). The tool's crowds are near, so
  `NEAR_REACH` is what holds the score: a near shark a little smaller, a far one much harder. What it bites on its way
  moves the score little (it is sent at the nearest body).
- Not counted: the smart aim, the toss, a wall on its way. Not played in a match.

**A throw of dice (the Dice Cup, 2026-12-03)** (`WeaponService/Spells/Dice`): thrown at the nearest body's feet on a
flat floor (`Crowd.FlatCast`), `DiceCore.Throw` works out the dice on the shot's seed, each body a die rolls through
takes ROLL_SHARE, each die blows where it stops by its face (an average share of 1), doubles are one giant crush.
**The score and the boss pull apart**: width buys crowd score and damage buys the boss column, so width was narrowed
until the damage that kept the boss column over the Double Barrel fit the band. Its best crowd is the thick one.

- **Its lucky throw (2026-12-03)**: every sixth throw (`LUCKY_EVERY`, on the server's count) rolls each die three
  times and keeps the best (`LUCKY_ROLLS`). `guns.luau`'s boss figure weighs every pair of faces at its odds, plain and
  lucky. The luck was paid for in width (`FACE_RADIUS`), not damage (less damage hit the boss floor first).
- **Square blows (2026-12-03)**: drawn and dealt as a square square to the die's way (`DiceCore.InBlow`), dealt `GRACE`
  past its drawn sides as every player blow is. A square holds 4/pi of the circle's ground, so the reaches came in.
- **The mega throw and the jackpot (2026-12-03)**: every 36th throw three dice, each the best of nine rolls
  (`MEGA_ROLLS`); fused dice are a group (`DiceCore.Fused`), fused sixes the jackpot. `DiceCore.Worth(faces)` is a
  throw's value on one body, weighed at its odds (30 plain, 5 lucky, 1 mega in 36). Crowd kills are capped by width,
  not by blow, so the giant's reach came in (`GIANT_REACH`) and the damage down to keep its place.
- **Width moves the score in steps the tool's runs do not hold to a hundredth: read three runs before trusting one.**
  The lune harness's `Random` is not Roblox's, so a seed's faces differ from the game's; their odds are the same.

**A rock that grows each throw and a timed press (the Boulder, 2026-12-07)** (`WeaponService/Spells/Boulder` on
`BoulderCore`): thrown at the nearest body's chest lined up, each throw's stage (eight, then again) goes through its
Plough bodies and bursts in the next with its stage's reach. `crowd.luau`'s `Crowd.BoulderTimed` scores it with every
press timed (thrown at the window's middle, the rock `TIMED_*` bigger), or on the plain rhythm with
`BOULDER_PLAIN=1 lune run tools/lune/guns.luau "$PWD"`. The table's score is the timed one, under the next tier's
starter; the plain rhythm is what a held trigger gets. The user wanted it slower and harder (round 2), and the timed
rock thrown once whole, `SNAP_SECONDS` after the press (round 3, which cost 0.2). **Its reach is its worth**: damage
past a kill moved it little.

## 4. Which number to turn

Keep a gun's `FireInterval`, `SpreadDeg` and `Range` where they are: they are how it feels and sounds. Tune the rest
by what the gun is:

- **Automatic guns** (UZI, AK-47, SCAR, Machine Gun): `Damage`. Once a bullet kills in one hit, more damage does
  nothing, and the gun tops out near one kill a shot. Past that, `Pierce = 1`.
- **An automatic gun that would out-shoot the next tier's starter on one body takes `Pierce = 1` instead of the
  damage** (SMG): the score is a crowd's, and a boss is one body. Without pierce an old tier 2 gatling needed more
  damage a second than the rifle for its place, so the run's step to tier 3 was a step down on a boss.
- **Slow guns** (Revolver, Sniper, Heavy Sniper): `Damage` first, until the gun deals a boss more than its tier's free
  gun, then `Pierce` for its place in the crowd. Every shot is lined up through the crowd (`GunsCore.LineUp`), so a
  point of pierce is worth nearly a body a shot in a queue. More damage also one-shots more of the crowd, so the pierce
  that places it goes down.
- **Snipers also get a wide shot**: `HitRadius` 0.8 to 2.0 studs instead of a thin line, so a pierce through a crowd
  meets the bodies beside its line too.
- **A paid shotgun** (Pump Shotgun) takes `Pierce` over the starter's before damage: more pellets and damage put it
  past the next tier's starter on a boss.
- **A score moves in jumps** where one bullet or shot fewer kills the commonest body (the Sniper at the damage where a
  shot kills a round 8 Exploding Zombie outright; an automatic gun where a bullet fewer kills a Basic). Try the values
  either side of one before settling.
- **Only when nothing else reaches the score, `FireInterval`.** With few enemies about, a slow gun kills at most one
  body a shot, so pierce and splash cannot lift it there (the Heavy Sniper at a shot a second stayed under the minigun
  it is bought over at any damage and pierce).
- **Pin the kick when damage changes.** A gun without `RecoilDeg` kicks the camera by its damage (`GunsCore.KickDeg`),
  and its arm jolt and shake follow the kick. A rebalanced gun writes its old kick into `RecoilDeg`.

## 5. Adding a gun

1. Pick its tier, then a price inside that tier's band (section 2), and set its rarity to match. Put the model in that
   rarity's folder.
2. Try numbers before they go into its data: `lune run tools/lune/one_gun.luau "$PWD" "<Gun Name>" Field=value ...`,
   or an overrides file (`return { ["Gun Name"] = { Damage = 40, Pierce = 2 } }`) for
   `lune run tools/lune/guns.luau "$PWD" overrides.luau` (about 20 s a run of every gun).
3. Turn the number its kind calls for (section 4) until its score sits between its neighbours, with no gun marked.
4. Write the numbers into `src/Global/Data/Weapons/<Gun>.luau`, set `RecoilDeg` if the derived kick is not the feel
   wanted, and run the tool once more on the real data: the table must match the overrides run.
5. Update section 3's table here.
6. A gun that pierces: `lune run tools/lune/aim.luau "$PWD" "<Gun Name>"` shows how many bodies its shot goes into on
   flat ground, slopes, a deck and stairs, aimed plain and lined up. Its "worse" column must stay 0.

## 6. What the tool does not show

- **A single tough body's own moves.** The boss column is damage into a body that stands still and is always open: a
  boss's dives, leaps and shields, and how much of a fight a slow gun's wait is wasted in, are not counted. Elites are
  not measured.
- **Floors.** The crowds stand on flat open ground. Slopes, decks and stairs are measured by `tools/lune/aim.luau`.
- **Splash from a miss.** A rocket that hits the arena still blasts; the tool blasts only where a rocket stops in a
  body, so a launcher is a little better than its score.
- **A shove's second.** A shoved body takes about a second to get back up to speed, not modelled: the Double Barrel
  holds a crowd off better than its score.
- **Loadout levels.** The lobby's upgrade levels (`LoadoutCore.Damage`, `DAMAGE_PER_LEVEL` a level, up to
  `LoadoutCore.MAX_LEVEL`; costs `LoadoutCore.LevelCost`) are not counted, and are applied only on the lobby's range,
  not in a run yet.
- **How a gun works.** Break-actions, pumps and cylinders are pictures (`Client/Utils/gunAction`), with no reload and
  no cost in time: `FireInterval` is all the tools count.
- **Focus.** Holding the aim keeps `GunsCore.Tune.FOCUS_SPREAD` of a gun's cone. The tools shoot the full cone, so a
  player who holds the aim lands more pellets at range than the tables say, most on the widest cones.
- **Crits, pierce kept on an overkill, jackpots** are modelled (since 2026-12-02): a crit is rolled per shot in the
  crowds (`GunsCore.Tune.CRIT_*`, its own random stream so the crowd drawn is the same) and taken at its average on a
  boss; a spell's bursts are never one. A body a pellet pulverizes costs it no pierce (`OVERKILL_PIERCE_KEEP`); past
  wave 4 few bodies are that weak. `run.luau` pays kill Gold at the jackpots' average (`RoundCore.JACKPOT_*`, never a
  boss's). What none shows is luck: a ladder step can come a wave early on a good streak of jackpots.

## 7. Ability prices in a run

An ability's run Gold price goes up by a step every time it is cast, and goes back to `Cost` when a new run starts
(`AbilityService.ResetRun`). A death keeps it. Each ability's data (`Data/Abilities/`) sets:

- `CostStep`: what each cast adds to the next price.
- `CostStepGrowth`: what each cast adds to the step itself (0 for a flat climb).
- `AbilitiesCore.CastCost` works out the price; the Discount upgrade comes off after it, on both sides.

The two shapes come from Survive a Million Monkeys, measured in game:

| Kind | Cost | Step | Growth | Prices |
| --- | --- | --- | --- | --- |
| A grenade (cheap, cast often) | 50 | 6 | 0 | 50, 56, 62, 68 |
| A turret (what stays out and fights) | 50 | 20 | 5 | 50, 70, 95, 125, 160 |

- A move that just hits takes the flat climb (Foam Cannon). A move that leaves something on the field that keeps
  working takes the growing one, so it can't be spammed (the Decoy, the turret's curve scaled to its price; Stone Ward
  and the Mandrake's Spitter Pod, gently, for a cheap cast made often).
- A level fed to a pod is a price of its own (a kind's `Price`, `BogCore`), never climbing.
- Check a new ladder with `AbilitiesCore.CastCost` in lune, not by hand.
- **An ability's levels** (`Levels`, bought with Gems in the lobby, played in a run) are one entry a level past the
  first, up to level 6. Their numbers are placed by the classes' runs (section 15).

## 8. Bosses

**The rule** (PlanBosses.md, "Every warning is a dodge"): a boss's warning is a dodge for a player who looks and a
hit for one who doesn't.

- Near death, when its wind-ups are at their fastest (`WindupTempoMin`), the worst spot of a close move leaves a player
  about 0.3 s to react, after 0.1 s of ping. The T-Rex's leave 0.29 to 0.37 s.
- A player standing in a warning is always hit. A move that leads its target (globs, spines, a pounce, the dive) also
  hits one who runs on without looking.
- **No single blow downs a player at full health** (`CharacterService.Damage`, the user's, 2026-12-11): it leaves them
  at 1, so a death always takes two blows. Before, the rule was that no blow took more than 100 at the third boss; at
  wave 60 the T-Rex's Chomp and Charge deal 101. A sequence (the Quake, the Impale, the Flurry) still downs one who
  stands through all of it, and the Hot Potato still kills at once (`CharacterService.Kill`).
- The one exception, the user's: the Spider Queen's web from her line is warned by its flight, so close to her it is
  all but sure to hit (PlanBosses.md, "Making the Spider Queen her own"). Still measured per distance.

**How it is measured:** `lune run tools/lune/boss.luau "$PWD" "<Boss Name>"`. It makes each move as `BossService`
makes it (only where it would land on its target, a blade turned onto them, a pounce or glob led), on flat ground, and
gives per move: the warning at full health and near death, the reaction its worst spot leaves, the share of spots
dodged at 0.3 and 0.4 s, the share of players hit who run on or stand, and the damage a blow (and the most one move
deals to a player standing in it) at waves 20, 40 and 60. Try numbers with an overrides file keyed by the attack's
`AnimationName` (`return { Impale = { Radius = 7 } }`) as a third argument. Charges, dives and rings are not measured:
PlanBosses.md has the T-Rex's.

**The goal-changer** (the T-Rex's guards, the Spider Queen's sacs) asks a solo player for a damage a second to beat it
in time, and that stays under the starter a player holds by then with no card (the Assault Rifle's boss column at wave
20, 176, the Minigun's after, 308):

| Boss, wave | Summons | Time | Needed a second, solo (2026-12-11) |
| --- | --- | --- | --- |
| T-Rex, 20 | 4 Fossil Guards (180 each) | 25 s | 111 |
| Spider Queen, 40 | 4 Egg Sacs (137 each) | 20 s, about 7 s of it running between them | 289 |
| T-Rex, 60 | 4 Fossil Guards | 25 s | 284 |

With the bosses moved to waves 20, 40 and 60 (section 9) the sacs at 40 asked 371 of the Minigun's 308: they went from
176 to 137, and the guards from 187 to 180 (the wave 60 shield had asked 295).

Summons take the wave's and the party's health scale (`RoundCore.GetSummonHealthScale`, put on the boss as
`Components.SummonScale` by `RoundService`), never what a later boss has over it (section 9): a shield asks the same of
the guns at every boss. A party's need a second grows with its size.

### The Spider Queen (2026-11-27)

Measured near death after her tuning (numbers in `Data/Enemies/SpiderQueen.luau`):

| Move | Warning (full / near death) | Reaction left near death | Runner on autopilot hit | Blow at wave 45 (most a move) |
| --- | --- | --- | --- | --- |
| Scythe Cross | 0.72 / 0.59 s | 0.32 s | 3% | 77 (77) |
| Impale | 0.99 / 0.81 | 0.36 | 11% | 54 (108) |
| Impale (under 50%) | 0.99 / 0.81 | 0.36 | 11% | 46 (139) |
| Scythe Flurry | 0.77 / 0.63 | 0.37 | 0% | 46 (139) |
| Pounce (circle 18) | 1.43 / 1.27 | 0.35 | 100% | 77 (77) |
| Web Volley | 1.10 / 0.90 | 0.57 | 100% | 31 (31) |
| Brood's drop | 1.20 / 1.20 | 0.55 | 0% | 46 (46) |

Before, every close move left 0.39 to 0.58 s and every spot was dodged even at 0.4 s, and the sacs asked a solo player
for 641 a second, so they always hatched. What fixed it: wider blades and stab circles, warnings shown earlier in the
clip, sacs up longer with less health, and two code faults (PlanBosses.md, the Spider Queen's set): **a blade landed by
its edge** (now its middle, `BossesCore.StrikeTurn`) and **the Flurry never opened on its target**.

**The pounce's circle is 18** (the user, 2026-11-28: "her pounce is too little for her size"; she is about 25 studs
across): 13 was her legs alone and her easiest move; 16 left 0.44 s near death, 18 0.51 / 0.35 and hit every runner, 20
left 0.26. Its landing effect is sized to the circle (`spiderFx.SLAM_RADIUS`). The volley leaves more than 0.3 s (a
glob's flight is long) and leads, so a player who does not look is hit; the sticky patch is the rest of its threat.

How long her fight lasts is timed in section 9, not fought: how long she is open to fire (the hang, the flights) is an
estimate.

### What the tool does not show

- **The web patch's slow**: a player in one is easier to hit than the table says.
- **Several players.** Each glob, pounce and blade is measured on one player.
- **Floors.** A warning stops at walls and ledges in the game (`TelegraphCore`); the tool's ground is open and flat.
- **One move after another.** Each move is measured on its own, from a standing start.

## 9. The run

**The rules**, for one player on the starter guns who takes every card the pod brings (two every 5 waves, section
"The boss after 20 waves" below):

- **A body is worth more than one bullet.** A Basic Zombie takes 3 or 4 pistol shots in the first waves, and 0.3 to
  0.4 s of the Assault Rifle or the Minigun after. Only the shotgun's blast puts one down at once.
- **Each gun step comes as the gun held starts to lose the wave.** The Double Barrel after wave 3, the Assault Rifle
  after wave 9, the Starter Minigun after wave 22 (the first boss's Gold and two waves), for a player who buys nothing
  else. Health levels and abilities push each a wave or two later. The first boss is the Assault Rifle's exam, and the
  Minigun what its Gold goes toward.
- **A wave grows from seconds to over two minutes**: about 6 s of fire at wave 1, 28 s at 15, 39 s at 20 (the Rifle's
  last), 47 s at 30, 85 s at 45, 132 s at 60.
- **Each boss lasts longer than the one before**: about 3, 4 and 5 minutes with the free guns, under half of what its
  20 waves took. A paid gun shortens it, never past about 2 minutes.
- **A blow always counts.** After a blow a player takes no weaker one for 0.35 s (`CharacterService`'s hurt window), so
  a crowd costs its hardest blow a window, not one a body. A harder blow in the window lands for what it is over the
  hardest so far: a Fast Zombie's scratch never shields a player from a Heavy's fist or a boss's bite. (Before, any
  blow shut out every other: a player standing in 36 bodies took nothing from more than half their blows.)

**How it is measured:** `lune run tools/lune/run.luau "$PWD" [players] [last wave]`. It fights every wave as
`guns.luau` fights a crowd (`tools/lune/crowd.luau`: the player stands still and shoots the nearest body), buys the
next gun step the moment the Gold is there, adds the average hand of cards, and times each boss: its health over the
gun's damage a second while it can be shot (70% of the fight, an estimate), plus each shield (its summons' health, or
the shield's own seconds). Per wave: the bodies and their health, shots and seconds on a Basic, the wave's seconds,
the share of bodies that reached a player who never moved and the health their blows took, the Gold. Per boss: the
fight against the way there, for three hands (no damage card, the average, Damage or Fire Rate whenever shown). Last,
how many blows of each enemy down a player, bare and built.

On 2026-12-11, solo, crits and jackpots counted (the Basic's shots are without a crit):

| Wave | Bodies | Gun held | Basic: shots, seconds | Wave, seconds | Bought after it |
| --- | --- | --- | --- | --- | --- |
| 1 | 6 | Pistol | 3, 0.80 | 6 | |
| 3 | 14 | Pistol | 4, 1.20 | 19 | Double Barrel |
| 4 | 18 | Double Barrel | 1, 0 | 9 | |
| 9 | 38 | Double Barrel | 1, 0 | 23 | Assault Rifle |
| 10 | 42 | Assault Rifle | 4, 0.43 | 18 | |
| 15 | 62 | Assault Rifle | 4, 0.41 | 28 | |
| 20 | 82 | Assault Rifle | 5, 0.52 | 39 | |
| 22 | 90 | Assault Rifle | 5, 0.50 | 42 | Minigun |
| 23 | 94 | Minigun | 9, 0.33 | 31 | |
| 30 | 122 | Minigun | 10, 0.36 | 47 | |
| 45 | 182 | Minigun | 12, 0.39 | 85 | |
| 60 | 242 | Minigun | 14, 0.43 | 132 | |

| Boss, wave | Health, solo | Gun | Way there | No damage card | Average hand | Damage and Fire Rate first |
| --- | --- | --- | --- | --- | --- | --- |
| T-Rex, 20 | 19,635 | Assault Rifle | 8:59 | 3:56 | 2:58 (0.33 of the way) | 2:05 |
| Spider Queen, 40 | 82,673 | Minigun | 18:03 | 7:30 | 3:59 (0.22) | 3:15 |
| T-Rex, 60 | 131,837 | Minigun | 35:07 | 11:38 | 4:58 (0.14) | 4:58 |

A party of four: 2:30, 3:20 and 4:08 with the average hand, the gun steps after waves 3, 10 and 26. The paid guns'
fights were not timed again: the T-Rex at 20 has about the health it had at 15 (19,635 against 20,460) against the same
Rifle and about the same cards, so theirs at the first boss stand (2:21 SCAR to 2:36 Sniper); the later bosses have more
health and the player more cards, measure them before trusting the old 2:57 to 4:12.

Enemy damage, a player's health and its levels and the wave rewards were left: a bare player stands 13 blows of a
Basic at wave 1 and 8 at wave 20, 4 and 2 of a boss (never 1, section 8), and a built one (every health level, the
average hand's armor) about twice that.

### Crits and jackpots (2026-12-02)

Crits (+10% to every gun's damage on average, never a spell's) and jackpots (+8% kill Gold) went into the tools with
the overkill pierce. Counted on the numbers before, every wave was about 9% shorter, every boss about 8%, and the
Assault Rifle bought a wave early. Set again in the order below:

- **A body takes what crits add**: 10% more health for every body put the waves and the starters' scores back where
  they were, and the Basic's shots stay 3 or 4 from the Pistol.
- **The bosses and their summons took the same 10%**, so every fight is the same to the second, and a shield asks the
  same share of the starter it did. The Decoy's pop, which never crits, took it too.
- **The ladder's price is the jackpots' 8%**: the tier 3 step went to the price that buys the rifle after wave 9 again
  (a run's jackpots by then vary by about 25 Gold, an estimate), and the Minigun's keeps its wave 16.
- Four guns were set again for crits: the Sniper (back to one-shooting a round 8 Exploding Zombie), the SCAR, the Eye
  Book (its bursts never crit) and the Rocket Launcher.

### Rebalancing the run

The order of work, each step measured before the next, since each moves the ones after it:

1. **Bodies** (`RoundCore`'s `HEALTH_PER_ROUND` and counts, `Data/Enemies` health), read off `run.luau`'s wave seconds
   and its shots on a Basic.
2. **The starters**, when a gun step stops being one (`guns.luau`'s first tables and `run.luau`'s wave seconds either
   side of a buy): a starter's damage, never its `FireInterval`.
3. **The ladder's prices** (`GunsCore.LADDER_PRICES`), from the Gold a run has made by the wave each step should be
   bought on, less the steps before it (`run.luau` prints the Gold a wave).
4. **Each boss's health**, from the gun held on its wave with the average hand: the fight's seconds, less its three
   shields, times 0.7, times that gun's damage a second, over the boss's health scale (the wave's, times
   `LATER_BOSS_HEALTH` for each boss of the run before it). Then the best paid gun of that tier: its fight must not
   drop to a single minute on the boss itself.
5. **Its summons**, from the same starter with no card: all of them within the shield's seconds (section 8).
6. **The paid guns**, back in order between the starters (sections 3 to 5, an overrides file), then `aim.luau` for
   every gun whose pierce changed.
7. `sim.luau`, the linters, and the two tables above written again.

What the rebalance of 2026-11-27 taught (bodies +50% health, +15% a wave, the ladder moved; before it the whole ladder
was bought by wave 10 and a Basic fell to 1 or 2 bullets):

- **Tougher bodies favour a blast and a pierce over a stream of bullets.** With health up by half, the shotgun's step
  over the Pistol grew (3.7 to 5.1 times its score) and the Rifle's over the shotgun shrank (1.7 to 1.3), leaving the
  paid tier 2 guns no room. Raising enemy health means checking every ladder step again, not only the waves.
- **Stronger guns or fewer bodies give the same wave seconds.** The horde was kept: the starters went up instead.
- **A boss's fight cannot be made longer with the waves by its health alone.** Its health grows in a straight line
  with the wave, so from wave 15 to 45 it can at most triple, while a player's damage on it grows 2.8 times over the
  same waves (a gun step and thirty cards), more with a paid tier 4 gun (5 times the Rifle's). So each boss after a
  run's first has `LATER_BOSS_HEALTH` (1.5) times the one before over the wave (2026-11-28), and only the body: its
  summons stay on the wave's scale.
- **Which gun is held at the boss decides its health more than anything else.** The Minigun deals 1.75 times the
  Rifle. Moving the last gun step from before the first boss to after it is a bigger change to that fight than any
  health number, so fix the ladder before the bosses.
- **Lifesteal pays by the kill**, so tougher bodies weaken it (four levels heal about 22 a second at wave 15).
  Regeneration is still far behind it in a wave. Left as it is.
- **The Gold that outlasts the ladder is large**: 19,400 by wave 30 and 52,000 by wave 45 against about 5,250 for the
  ladder and 800 for every health level. Abilities, whose price climbs with each cast (section 7), and redeals are what
  it goes on.

**Survive a Million Monkeys, for scale** (measured in game on 2026-11-27, and its weapon pages): the Pistol deals 18 a
shot and 45 a second, the first monkey takes 4 shots and a big one 12; waves 1 to 5 bring 5, 7, 7, 9 and 12; a kill
pays 10 (a big one 15, a bomber 12); the gun steps cost 150, 750 and 2,500, the last bought about wave 20; each tier's
free gun deals 45, 100, 186 and 605 a second; a health level costs 10 more each time, from 10.

### The boss after 20 waves and the pod every 5 (2026-12-11)

The user reached the first boss in 2:22 of play ("it's too little"): its way went from 15 waves to 20
(`RoundCore.BOSS_EVERY`), and the upgrade pod from a hand a wave, brought every 3 waves, to two hands every 5
(`UpgradesCore.WAVES_PER_POD`, `HANDS_PER_POD`). Set again in the order above:

- **The cards keep their sum.** Two cards every 5 waves are 0.4 of a card a wave, so a card adds
  `UpgradesCore.PICK_SCALE` (2.5) times its upgrade's `Value` and every upgrade stops at level 2 (5 or 4 before): a run's
  cards add up wave for wave to what they did, every upgrade's ceiling is where it was (Damage +50% at Common), and all
  twenty levels are dealt by about wave 50 (48 before). A potion's effects still add the `Value` itself. `run.luau`
  counts the cards the same way (`cardsBy`, `cardSum`).
- **The ladder keeps its waves.** The Rifle's 1,100 still buys it after wave 9; the Minigun went from 4,000 to 9,000 so
  that the first boss is still the Rifle's: bought after wave 22 (the boss's 487 Gold and two waves), after 21 for a
  player who completes every event (`TREASURE=1`), never before the boss. At 4,000 it came after wave 17 and the boss
  at 20 would have been the Minigun's. The Rifle now holds 13 waves, its last ones about 40 s each and half the bodies
  reaching a player who never moves: the hardest stretch of the way, before the boss pays for the next gun.
- **The bosses keep their minutes.** The T-Rex went from 6,600 to 5,100 (its health at 20 is about what it had at 15),
  the Spider Queen from 8,800 to 7,450 and `LATER_BOSS_HEALTH` from 1.5 to 1.62: 2:58, 3:59 and 4:58 with the average
  hand. Their summons, section 8.
- **A blow never downs a player at full health** (section 8): the third boss's Chomp reached 101 at wave 60.
- **A boss's wave pays 80 Gems** (60 before): a boss every 20 waves keeps a run's 10 Gems a wave.
- **The way there**: 8:59 solo in the model (it was 5:40), 6:27 for four. The model's player stands still and plays no
  skip: the user's 2:22 was about 0.4 of the model's 5:40, so expect about 3:45 now.

The events' bodies, on a boss summon's scale (`run.luau`'s last table), against the gun the wave is fought with and the
average hand: a Dirt Mound 1.7 to 2.6 s (its data says about 2), a Meteor Crystal 2.0 to 3.2 s (2.5), the Cursed Totem
8.8 to 13.9 s (10), a Gold Zombie 2.9 to 4.6 s, a Gem Zombie 4.4 to 6.9 s. The long end of each is waves 16 to 22, the
Rifle's last; the short end the Minigun's first. Left as they are: the spread is the gun steps', and every body scales
alike.

What the events pay: each pays about the Gold Zombie's jackpot (0.7 of the party's wave) and some Gems, so the table
below stands for all of them. Two did not: **the treasure hunt's coins** were a Basic's kill Gold each (about 8 a mound),
on top of its chests, so a solo hunt at wave 10 paid about 290 against the 175 of every other event. Its coins now pay
`COIN_SHARE` (35%) of the jackpot over the mounds a hunt is expected to dig (a chest a player hidden among them at
random), and its chests the rest. **The Crystal Siege** pays 0.35 to 2 jackpots by the souls each player took (its top
step only to whoever earned it): left. The hunt's time went from 90 s to 60 (the user's).

**One thing at a time**: no event starts while the pod is out or due, and a pod due waits for the event running
(before, only the Drill, the Hot Potato, the Boulder Run, the Crusher and the Siege held it). An event that comes due
under the pod starts once it has gone. **Then a quiet** (2026-12-12): neither comes for 12 s after the other ends, and
events start at least 45 s apart from the last one's end, however fast the waves are skipped.

**The Crystal Siege** (2026-12-12; a solo player at wave 12 was overrun manning its one turret): always at least 4
turrets, each standing still; its gun kills the toughest body of the wave's draw at the rush's toughest in one shot (it
dealt 40 times the wave's scale), an empty turret fires at a manned one's pace (half before), the whole crowd goes for
the crystal and no player (pull 0, 0.08 before), and a gunner takes no blow. What it can cost is the event, never a
life.

**Then it could not be lost** (the user, the same day: every empty turret aimed for itself, so the siege was won with
nobody on one, and manned it was "almost zero chance to lose"). Each turret fires about 12 one-shot kills a second
against a rush of at most 2 a second, and an empty turret's slice covered two thirds of its neighbour's. Now **each
player holds a side**: the turret they man, else the one dealt to them, silent until they man one; a held side raises
the heavy rush (`HELD_EVERY_FIRST` 1.3 s to `HELD_EVERY_LAST` 0.5, at most 10), every other turret fires on its own
only at its own rush and its own quarter's crowd. The wave's crowd bites the crystal for a tenth (`CROWD_BITE`), so the
rush is what breaks it and the crowd only takes the gunner's time; the crystal is 1,600 times the wave's damage scale,
as much again for each player past the first (each brings a held side). `tools/lune/siege.luau` models one held side
(the rush, a wave's crowd at the dome as it drops and the next 20 s on, the gun's pierce and splash, and a body inside
`AIM_MIN` biting to the end) against gunners taking 0.55 / 0.35 / 0.22 s to bring the crosshair onto a new body
(less in a sweep). Health left, median (broken):

| Wave | Nobody on it | Slow (0.55 s) | Fair (0.35 s) | Quick (0.22 s) |
| --- | --- | --- | --- | --- |
| 6 | broken at 26 s | 44% (6%) | 100% | 100% |
| 12 | broken at 25 s | 0% (81%) | 80% | 100% |
| 20 | broken at 24 s | broken | 39% (7%) | 100% |
| 30 | broken at 22 s | broken | 0% (84%) | 67% |

Before (every side's rush 1.5 s to 0.5, at most 8), with no crowd a slow gunner kept 83% at wave 12 and a fair one all of it. The late
waves are hard because the crowd grows 4 a wave and every one of it takes the gunner's time; two waves' crowd (waves
skipped) makes wave 20 a loss for a fair gunner as well. That and the gunners' times are the model's guesses: check it
in play.

**Then every gun turned all the way round** (the user, the same day: bodies got behind a turret, into the ring inside
it, and nothing could shoot them), and the table above went to 95% or more for every gunner at every wave: what broke it
was a body inside `AIM_MIN`, which was now in reach. Faster and bigger rushes did not bring it back (a slow gunner
kept 65% against ten a second): the gun's pierce 3 and 3-stud burst cleared a line of the rush in one shot, and any
burst at all (1 stud) flattened the waves again. So its gun hits **one body a shot** (pierce 1, no burst; still one
shot a kill), the held side's rush is 0.8 s to 0.2 s, at most 30, the crowd bites for 30% (it grows 4 a wave, so later
waves are harder) and the crystal is 1,100 times the wave's damage scale. The user asked for it "like before 360
turrets": a slow gunner matches; the gap between gunners is steeper than before (a fair gunner losing at wave 30 makes a
slow one lose from wave 6), so a fair one keeps more late.

| Wave | Nobody on it | Slow (0.55 s) | Fair (0.35 s) | Quick (0.22 s) |
| --- | --- | --- | --- | --- |
| 6 | broken at 16 s | 69% | 99% | 100% |
| 12 | broken at 15 s | 28% (17%) | 99% | 100% |
| 20 | broken at 13 s | broken (98%) | 93% | 100% |
| 30 | broken at 12 s | broken | 57% | 99% |

**Then the waves waited for it** (the user, the same day: "a lot of waves went through because of that event"): no wave
is skipped and none opens while it stands (`RoundService.HoldWaves`), so the second wave's crowd the model brought in 20 s
on never comes (`NEXT_WAVE=1` brings it back). Without it a slow gunner kept 70% at wave 12; to keep it "like before 360
turrets" the held side's rush is 0.75 s to 0.16 s and the crowd bites for 70% (health stays 1,100):

| Wave | Nobody on it | Slow (0.55 s) | Fair (0.35 s) | Quick (0.22 s) |
| --- | --- | --- | --- | --- |
| 6 | broken at 14 s | 54% | 99% | 100% |
| 12 | broken at 12 s | 44% (1%) | 98% | 100% |
| 20 | broken at 10 s | 11% (27%) | 93% | 100% |
| 30 | broken at 9 s | broken (99%) | 70% | 98% |

A slow gunner keeps more at waves 12 and 20 than the table before and a fair one more at 30: a rush hard enough to break
it for them there broke it at wave 6 too (the rush's rate is the same at every wave; only the crowd and its health
grow with the wave).

**Then the rush became a swarm** (the user, the same day: "it should feel like a swarm, hitting the 200 count or
more"): packs of 3 topping each slice up to its most, a held side's 40 rising to 110, every other's 35 to 60 (the cap
holds the rest). Bodies at the crystal bite only so many at once (the model's `BITE_ROOM`, 14 on a held side: two
ranks round its third of the plinth). A swarm rising faster than a gunner shoots buries a slow and a fair one alike
(both kept about 50%: a pack every 0.5 s to 0.25 s), so the held side's packs come every 0.9 s down to 0.32 s,
between their rates, and each of its bites lands 12% (`RUSH_BITE`); a side nobody holds bites for nothing (its turret
fires every 0.2 s, crowd first, so its swarm stands). Health left, median (broken), and the held side's swarm at its
most:

| Wave | Nobody on it | Slow (0.55 s) | Fair (0.35 s) | Quick (0.22 s) |
| --- | --- | --- | --- | --- |
| 6 | broken at 29 s | 54%, 82 standing | 85%, 39 | 100%, 19 |
| 12 | broken at 19 s | 43%, 85 | 84%, 38 | 100%, 20 |
| 20 | broken at 17 s | 26%, 91 | 78%, 36 | 100%, 19 |
| 30 | broken at 16 s | 7% (11%), 101 | 60%, 35 | 96%, 19 |

A slow gunner now loses mostly late; nobody on the turret still breaks it in the first half.

**Then the swarm rose far off and took more shots** (the user, the same day: "the zombies spawn too close to the
turrets ... make them have more life to get more closer but still make them spawn further away"): 70 to 95 studs out
(40 to 56 before), each taking 2 to 3 of the turret's shots (one before; the gun is now set to one-shot the wave's
crowd, not the rush). With the old pace every gunner was buried (a quick one kept 72% at wave 30 with 84 standing),
so the held side's packs come every 1.4 s down to 0.5 s and each bite lands 16%. The model holds a body under the
crosshair until it falls, a shot every 0.085 s:

| Wave | Nobody on it | Slow (0.55 s) | Fair (0.35 s) | Quick (0.22 s) |
| --- | --- | --- | --- | --- |
| 6 | broken at 28 s | 62%, 58 standing | 83%, 43 | 95%, 33 |
| 12 | broken at 19 s | 58%, 58 | 77%, 44 | 94%, 33 |
| 20 | broken at 17 s | 40%, 58 | 74%, 43 | 93%, 32 |
| 30 | broken at 16 s | broken (54%), 57 | 58%, 42 | 91%, 31 |

**What it pays** (the user, the same day: no coins flying in during it, the rush charging the ultimate): no kill pays
while it stands; each is a soul, and the Gold the wave's bodies would have paid is a pot split by souls at its end, on
top of the steps' jackpot shares, the steps past Gold each a chest with a relic of its rarity (Architecture.md, the
Crystal Siege). Played: 358 kills put 1,334 Gold in the pot of a solo siege at wave 8, paid at its end.

### The treasure bodies (2026-12-10)

`RoundCore.GetTreasurePot` is the pot for the party in the run as it comes on; the kill splits it by each player's
share of the damage (none to a player who never hit it), so a party that shares the damage evenly is each paid about
one player's part. **The rule: killing every one may bring a gun step at most a wave early, and never the Minigun to
the first boss** (the first boss is the Assault Rifle's exam). Measured with `TREASURE=1 lune run tools/lune/run.luau
"$PWD" [players] 30`, which kills every one at EventsService's schedule (from wave 4, gaps of 2 and 3 in turn, never a
boss wave) at its odds' average (a Gem Zombie one in four from wave 6):

| | Solo | Solo, every one killed | Four | Four, every one killed |
| --- | --- | --- | --- | --- |
| Double Barrel, Rifle, Minigun after waves | 3, 9, 22 | 3, 8, 21 | 3, 10, 26 | 3, 9, 24 |
| T-Rex (wave 20) fought with | Rifle, 2:58 | Rifle, 2:58 | Rifle, 2:30 | Rifle, 2:30 |
| Gold to wave 30 (a player) | 20,767 | +2,868 (+14%) | 14,075 | +2,015 (+14%) |
| Gems to wave 30 (a player) | 254 | +46 (+18%) | 254 | +46 |

(Measured again 2026-12-11 with the boss at 20 and the Minigun at 9,000; before it, 3, 9, 16 solo and the T-Rex at 15.
The Gems to 30 hold one boss's 80 where they held two of 60: `BOSS_ROUND_GEMS` keeps a run's 10 Gems a wave.)

- **Gold is 0.7 of the party's wave** (`TREASURE_GOLD_WAVES`): its bodies at 3 Gold (with `KILL_GOLD_PER_ROUND`) and a
  clear a player, rounded to 5 (solo 70 at wave 4, 155 at 9, 265 at 14, 710 at 29; four players 220, 460, 755, 1,950).
  A whole wave's worth (the first build, one player's wave times the players) brought the Minigun to the T-Rex solo
  (its fight 3:03 to 1:57) and paid a party player more than their own wave. At 0.7 the solo player who kills every
  one ends wave 15 with 3,751 of the Minigun's 4,000 (249 to spare, against jackpots' luck of about 25). A party's top
  dealer takes more than their part: even one who dealt every blow of every one has about 3,600 at wave 15.
- **Gems are 10 and half a Gem more a wave, a player** (13 at wave 6, 24 at 29): about two to four wave clears each,
  so the Gem Zombies add a sixth to a run's Gems (20 and 1 a wave added a third, against the AFK world and daily
  rewards measured in runs, sections 10 and 13).
- **Spills come out of one player's part** (`GetTreasureSpill`: 40% of it in up to ten steps of at least 1). A pot too
  small for ten steps of 1 spills fewer (a 13 Gem pot five), so the jackpot stays most of it.
- Health is a boss summon's: 300 (450 the Gem one) times the wave's and the party's scale.

### The Cursed Totem (2026-12-10)

**The rule: its kill and its monsters pay nothing; breaking it pays one prize**: its kill and every body it raises are
`Tags.Cursed` (no Gold, Gems, ultimate charge, kill count, quest or lifesteal), and none of them counts toward a wave or
a boss's way. Breaking it pays the Gold Zombie's jackpot for the same wave and party (`RoundCore.GetTreasurePot`, 30
Gold solo at wave 1), split by damage, once, so an event pays the same whichever kind comes and the tables above stand
(events alternate between the two; a Gem Zombie's turn pays Gems instead). Sunk, it pays nothing. To be swapped for a
chest (PlanEvents.md section 12). What it costs is time and health: about 10 s of the gun held at its wave to
break (900 health on a boss summon's scale: 2,115 at wave 10 solo against the Rifle's ~236 a second on a boss with the
average hand, 4,700 at wave 29 against the Minigun's ~530), while its monsters (1.6 times the wave's health, 1.4 its
damage, 1.15 its speed) press in two a raise. Its landing hurts 24 times the wave's damage scale (about a Heavy's fist)
inside its warning. Not in `run.luau`: it is a fight, not a payout. Numbers in `EventsService/Kinds/Totem`'s `Tune`.

### The Gem Drill (2026-12-11)

**It pays what the shower does, to everyone at once**: the Gold Zombie's jackpot for the wave and party and 60% of a Gem
Zombie's in Gems (`RoundCore.GetTreasurePot`), over four veins (20%, 20%, 20%, then 40% at the bottom), every player paid
an even part of each vein (the shower and the hunt pay whoever mined or dug: a drill is defended by the party). Broken or
recalled, what it paid is kept and the rest is lost. What it costs is the fight round it: its noise draws the crowd
(pull 0.45: a monster up to about twice as far from it as from a player goes for it), and its health is 800 times the
wave's damage scale, half again a player past the first (about a hundred bites of a Basic; a crowd of ten on it breaks
it in about ten seconds). Unbitten it digs 42 s; bitten it digs at 40%. Not playtested: the pull and the health are the
numbers to tune first. Numbers in `EventsService/Kinds/Drill`'s `Tune`.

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

- **Every week climbs the same** on days 1 to 6, its climb at our prices, about a tenth of its (its Laser Cannon
  250,000, ours 21,000). Six days pay about twelve solo runs to wave 30 (`RoundCore`: 6 Gems a wave, 60 a boss wave).
- **Day 7**: a gun found nowhere else in week 1 (the Rocket Launcher, `TGun.IsDailyPrize`, section 2; its Gems once
  owned, as the 28 days start again), then growing Gem prizes. Never a gun also sold for Gems.

## 11. Equipment sets

**The rule** (the user, 2026-12-04): each boss's set has a role, and a set is compared with the others by how far it
carries a run, never one piece's damage against another's. The Tyrant (the T-Rex's) is a lot of defence and a little
burst; the Brood (the Spider Queen's) is damage and a little sustain. Each boss's set is a little better than the last
boss's, with room left for the bosses still to come.

**How it is measured:** `lune run tools/lune/run.luau "$PWD" 1 45 Tyrant` (or `Brood`). `tools/lune/worn.luau` plays
the whole set in every wave through `crowd.luau`'s hooks (a step a frame, each gun hit for its marks, each kill, each
blow that lands on the player), counts the player's own health through it (max, regeneration, every heal and down),
and adds its damage a second on a boss, at the guns' 20 to 45 studs and within its tricks' reach ("near"). Both sets
are played on the game's numbers (`TricksCore`, the pieces' data; `worn.luau`'s `BROOD` mirrors the Brood's). Try
numbers without an edit: `BROOD="IMPALE_SHARE=2,POISON_STRENGTH=0.001" lune run tools/lune/run.luau ...`. Its last
table is the run with the set: the whole clock, the health blows took, the health bites and regeneration gave back,
the downs, and how often each trick went off. With no set worn every number of section 9 is the same.

On 2026-12-04, solo, starter guns, the average hand:

| Set | Whole run | Blows took | Back from bites | Downs | T-Rex 15 | Spider Queen 30 | T-Rex 45 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| None | 47:55 | 27,514 | 0 | 211 | 3:03 | 4:00 | 4:56 |
| Tyrant | 38:29 | 9,137 | 0 | 45.7 | 3:03 (near 2:47) | 4:00 (3:53) | 4:56 (4:48) |
| Brood (as built, heads) | 37:26 | 13,439 | 7,489 | 44.7 | about 2:49 | about 3:32 | about 4:13 |

The Brood finishes the run a little sooner than the Tyrant and every boss sooner, at about its downs: the faster
killer, where the Tyrant takes fewer blows and the Brood heals back what it takes. A little better, as its place says.
(The Brood's boss times are from round 3, not rerun.)

**The user's changes held the place by the bite's heal**: the legs stab only as far as they reach and bring each body
to the fangs (round 2), the legs longer (round 3: "the legs range is too low, make them more longer"), and the legs
take only the head, eaten whole as the body goes down while the fangs are free (heads: "the whole body can still
explode normally"). Each cut the bites a run, and the heal a bite went up until the downs matched the Tyrant's again.

**What placed the Brood.** The plan gave no number for the impale's damage or the poison's strength. First guesses put
it a quarter faster than the Tyrant with a third of its downs. Taken out one at a time:

| Out | What it shows |
| --- | --- |
| The impale | the most of its damage: a blow round the feet every 12 kills, into a crowd queued there |
| The bites | the whole of its defence (downs doubled without them) |
| The poison | the most on a boss: a stack is a share of the body's max health, so it grows with the boss (at 0.5% it doubled the Minigun on the Spider Queen) |
| The stabs, the silk | little, as modelled |

So `TricksCore.TRICKS.Impale.SHARE` is 2 and a poison stack 0.1% of max health a second (the Queen's Fangs' mark).
**The poison is the number to watch on a boss**: a boss takes `DebuffsCore`'s `POISON_BOSS_SHARE` of it, on its whole
health.

**The Tyrant against no set**: the waves' seconds add up to a third less, and its blows take a third of the health.
That is likely more than PlanEquipment.md section 10 allows a set (+30% at most), though that cap is written for a
gun's score: not changed, the user's call.

### What the tool does not show

- **A player who moves.** The crowd queues at the feet of a player who never moves, so a blow round the feet (the
  stomp, the impale, the shield's burst) meets more bodies than it would, for both sets. A standing Brood player lays no
  trail: the silk is a ring of `SILK_REACH` round them, a guess. The Tyrant stomps the moment one is ready and a body is
  in its reach (a jump in place).
- **A run's health and shield.** Each wave starts at full health with no shield, as `run.luau` fights every wave alone.
- **A boss's blows.** On a boss only the set's damage is counted: the Tyrant's stomp each recharge and a shield's burst
  each time it grows, near; the Brood's poison always and its stabs near.
- **One piece, or two.** Only a whole set is played.

## 12. The level rewards

`LevelRewardsCore.RewardAt` (PlanLevels.md section 9), set on 2026-12-04. A level is 25 cleared waves, about 250 Gems of
waves (6 a wave, 60 a boss wave).

- **Free row**, from level 2: Gems growing a level up to a cap, a fifth to two thirds on top of the waves; a daily spin
  every 5th level, a Mutation Lab brew every 10th, a big Gem prize every 25th.
- **Premium row** (the `LevelPass` pass, 499 Robux): twice the free row. Against the shop (2,500 Gems for 99 Robux, a
  spin or a brew about 22 Robux) it pays 400 to 550 Robux by level 25 and 1,100 to 1,500 by 50: a player buying it
  near level 25 gets about their money's worth at once, and it pays on after.
- Where paid random items are restricted, a premium spin or brew is 150 Gems each.

## 13. The AFK world

`AfkCore.DEFAULTS` (the live `Afk` config key overrides them), set on 2026-12-05. A player in the AFK world is paid
every interval just for being there (Premium doubles the Gems, as the old AFK place paid).

- **Against playing**: `tools/lune/run.luau` gives 30 waves in about 20 minutes for one player, 288 Gems and 120% of a
  level, so about 860 Gems and 3.6 levels an hour of waves. An hour in the AFK world is about a seventh of the Gems and
  a twelfth of the XP: worth leaving a client in, **never worth more than playing**.
- **Nothing else scales it**: no Double Gems, no equipment, no streak. A session's totals ride a rejoin only to be
  shown again (the client carries them), so no rate may ever be read from them.
- A change goes in `MainConfig.json`'s `Afk` and `tools/configs/upload.py Afk`; the panel shows whatever the server
  sends.
- **Milestones** (planned 2026-12-08, `PlanAfk.md`, not built): a daily ladder of 600 Gems in all over 4 h (50 at 15
  min, 50 at 30, 100 at 1 h, 150 at 2 h, 250 and a chest at 4 h) and a lifetime one (chests, VIP at 100 h, an AFK-only
  weapon at 200 h). The user's first numbers (800 Gems in the first hour) paid more than an hour of waves; with the
  ladder, four hours pay about 270 Gems an hour, still under a third of playing. Time is counted on the server and
  saved in the profile, never read from what a rejoin carries.

## 14. The free rewards

`FreeRewardsCore`, set on 2026-12-06. Four steps that support the game (like, favorite, notifications, the group) pay
Gems each, once; all four done unlock the prize: the SCAR (Rare, `TGun.IsFreeReward`, never sold for Gems, kept at its
7,500 worth for its levels' costs) and more Gems. Survive a Million Monkeys' free gift is 1,000 Gems and a gun; its
prices are about ten times ours (section 10), so its 1,000 is our 100, doubled by the user (2026-12-06: "50 and 100 is
too low"), and a step pays what a code does. 600 Gems in all, about two solo runs to wave 30: the gun is still the
prize. A player who already owned the SCAR gets the Gems alone.

## 15. The classes

How the six classes are balanced against each other (since 2026-12-07) with `tools/lune/classes.luau`: each class's two
abilities, ultimate and passive are played in `run.luau`'s waves beside the starter guns (crowd.luau calls its hooks, as
it calls a worn set's), on each kind's server numbers. Run it as
`lune run tools/lune/run.luau "$PWD" 1 45 none <Class> <level> <pro|normal|noob>`; about 15 s a run, so the whole grid
(six classes, levels 1 and 6, three skills) is a minute on every core. `TUNE` tries numbers without editing data
(`TUNE="Spitter Pod.Damage=18,Frenzy.ChargeKills*=0.9,Pod.LIMIT=8"`: an ability's field at the level run, `*=` for a
share of its own value, and the pod's limit, feeding prices and `BogCore.LEVELS`): sweep with it, then write the pick
into the data and run the grid again.

**The rule** is the guns' (section 3): power follows rarity. Human (Common) < Witch (Uncommon) < Mandrake (Rare) <
Gargoyle (Epic) < Minotaur (Legendary) < Lich (Mythic), at level 1 and at level 6, for a normal player, **each about 40
s or more ahead of the one below** (a class must beat the one under it clearly, not tie it: the user's, on the Gargoyle
and the Witch); a pro and a noob are checked for the same order as far as the measure can tell. A run is the same every
time, but an unrelated change moves it by up to 40 s (bodies' tables are walked in hash order, which follows memory),
so classes closer than that are a tie. **The measure** is the whole run's time to wave 45 with the downs beside it: a
class is stronger when its run is shorter.

**The players** are three bots (`SKILLS` in classes.luau), so a class that needs a good aim to work is seen: a pro casts
the moment an ability is ready and aims at the spot that takes the most bodies; a normal player reacts in 0.6 s and
aims at the nearest body, 2 studs off; a noob reacts in 2.5 s, aims at any body in reach, 4 studs off, and sits on a
charged ultimate for 6 s. What the server aims by itself (a Grasp's hunt, the swoops, the guards, the Orbital Cannon's
beam, the smart aim round a splash's crosshair) is the same for all three.

**Gold**: abilities may spend 30% of each wave's Gold while a gun step is left to buy, then everything (a player with
the Minigun holds 50,000 by wave 45 otherwise). Every class spends about 48,000 in a run, so the comparison is at one
budget; the price climbs (section 7) decide which ability gets cast.

The runs, normal player (2026-12-08, after the Mandrake was placed and the ladder spaced; the gun alone runs 47:55 with
211 downs):

| Class | Level 1 | Level 6 |
| --- | --- | --- |
| Human | 39:28 (99 downs) | 33:53 (46) |
| Witch | 38:42 (124) | 33:10 (35) |
| Mandrake | 38:04 (56) | 32:11 (4) |
| Gargoyle | 37:15 (20) | 31:35 (3) |
| Minotaur | 36:34 (87) | 30:54 (37) |
| Lich | 35:34 (92) | 30:15 (38) |

Pro, level 1: 38:41, 36:47, 36:51, 36:30, 34:55, 34:39; level 6: 33:12, 30:54, 31:12, 30:25, 29:41, 29:35 (the Witch
ties the Mandrake and the Gargoyle: a pro gets the most from the classes that aim). Noob, level 1: 39:20, 39:14, 38:53,
39:09, 38:04, 36:44; level 6: 34:19, 34:38, 34:59, 32:45, 31:54, 32:29 (the Mandrake's noob is the weakest at level 6,
below; the order breaks there by under 40 s but for it). A noob Human runs ahead of the aimed classes' noobs: the
Orbital Cannon finds its own crowds, potions and statues are aimed.

What placed each class (the numbers are in the data and the Cores):

- **The lever is each ultimate's charge** (kills to fill): a damage figure 20% higher moved a run about 10 s, a charge
  12% shorter 30 to 50 s. Steps that small are inside the run's noise, so read the sweep, not one run.
- **Human**: the Orbital Cannon kills every body it touches, so it carried the free class past every other until its
  beam was shortened and its charge lengthened. The Human's levels were worth the most (6:46 from level 1 to 6), so its
  level 6 charge went up too.
- **Witch**: her heals on teammates, statues and structures count for nothing solo, so a tie with her here is a Witch
  ahead in a party. Her splash heals herself.
- **Gargoyle**: a statue's health grows with the wave's blows (`TField.WaveScale`, `Statues.Stand`: bites grow 2.8x by
  wave 45, and a fixed health stood a third as long there). Shatter is where the statues pay. Every ability needs all
  its levels (it had four: levels 5 and 6 cost Gems and gave nothing). **Awakening brings the statues up to 4**
  (2026-12-08, the user's): before, more than half of a level 1 bot's Awakenings found 2 statues or fewer, so the old
  ultimate was weak early; the gain tied it with the Minotaur and the Lich, so its early charge went up.
- **Mandrake**: **a pod either outlives its biters or not, and the run jumps by three minutes between the two** (about
  30:00 against 34:30 at level 6, flipped by 4 kills of charge or 15 health): a pod that kills its biters faster than
  they chew it stands for good and walls the player in, mended by every Overgrowth. A class balanced on that edge swings
  with any change, so the Mandrake sits well inside the other side, where pods are chewed down and planted again, as the
  plan has it ("health that monsters chew through", Gold the main limit): low pod health with no level adding any, at
  most 8 pods (the statues' number), feeding priced high, planting on the Stone Ward's climb. Placed first, twelve pods
  never fell, all were fed to the top by wave 25 and the class had nothing left to buy (20,000 Gold spent where the
  others spend 48,000): it outran the Lich by seven minutes. The bot keeps Big Bite's next price in hand. The giant
  itself is worth about a minute; mending every pod is the rest.
- **Minotaur**: its levels were worth less than the others'; they climb more now.
- **Lich**: Corpse Lance and the Grasp hit harder, the Doomsday guards' blows level with the ray (they never levelled).
  The Lich's level 6 does not go under about 30:08 by its own numbers.

### What the tool does not show

- **A noob Mandrake plants few pods**: the bot waits its 2.5 s on an ability with a 1 s cooldown, so it plants about
  half a normal player's pods and a third of the free ones Overgrowth gives, where a real slow player would still press
  E again and again. Its noob runs are the class's floor, not its usual play.
- **Pods are planted 8 to 15 studs from a player who never moves.** In play the garden is left behind and chewed more,
  or planted in a choke and chewed less; which side of the edge above a real garden is on is the player's.
- **The player stands still**: a Bull Rush is dumped where it ends but its charger is back at the start; a Witch never
  walks into her ring; a Gargoyle never leaves its statues behind. Every class but the Gargoyle is hurt more here than
  in play, and the Gargoyle least of all: a body nearer a statue than the player bites it (`enemiesUpdate`'s ward
  targets), eight at a time a statue, so a standing Gargoyle behind eight statues is all but never reached. Its downs
  are the model's, not the game's.
- **Solo**: a heal on a teammate counts for nothing, so the Witch's Cauldron ring, her potions on others and Midnight
  Ride's sparks are worth more in a party than here.
- **Bosses**: an ability on a boss is not counted (run.luau's boss fights are the gun's). The Orbital Cannon's boss
  share is a share a tick, so its shorter beam takes a third less off a boss.
- **Health levels, cards other than Damage, potions and equipment** are not in it.

## 16. The black market

The Spider Queen's shop (PlanBlackMarket.md): six weapons a half hour for shards. `BlackMarketCore` holds the rules,
`tools/lune/run.luau`'s last table what a run pays in shards, `tools/lune/blackmarket.luau` the pool, the prices and the
odds. Set on 2026-12-14, the shards made types and the Epic to Mythic weapons the market's alone on 2026-12-15.

**What a run pays in shards** (`run.luau <players> 60 none`, the Baseplate, a player's from the run's start). A wave
body's shard goes to its killer (`Chance` 3-5%), so a party's player gets their share of the wave; a boss's to every
player at 50%. Gems: the waves' 10 a wave (treasure bodies off).

| Players, wave | Gems | Basic | Fast | Explosive | Heavy | Armored | Magic | Boss |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1, 20 | 194 | 11.8 | 7.8 | 3.7 | 4.1 | 3.5 | 3.9 | 0.5 |
| 1, 40 | 388 | 42.6 | 30.4 | 13.9 | 18.2 | 13.8 | 16.7 | 1.0 |
| 1, 60 | 582 | 93.2 | 67.6 | 30.8 | 41.4 | 30.7 | 37.8 | 1.5 |
| 2, 40 | 388 | 32.2 | 23.0 | 10.5 | 13.8 | 10.4 | 12.6 | 1.0 |
| 4, 40 | 388 | 26.6 | 19.0 | 8.7 | 11.4 | 8.6 | 10.5 | 1.0 |
| 4, 60 | 582 | 58.3 | 42.2 | 19.3 | 25.9 | 19.2 | 23.6 | 1.5 |

**The seven types** (`Data/Shards`): Basic (Mummy), Fast (Tomb Cat, Falcon Diver), Explosive (Statue), Heavy (Croc Brute
5%, Stone Colossus 25%), Armored (Sarcophagus Guard), Magic (Cursed Priest, Embalmer), Boss (every boss). **A new enemy
raises its type's income**: give it a lower `Chance`, or measure again and copy the row below.

- **A shard price takes 0.85 of the time the weapon's Gems take** (`TIME_SHARE`): each kind asks for its Gems price
  times the shards that kind pays a Gem, times 0.85 (rounded to 5 under 100, 10 under 1,000, 100 above: what a card can write). The kinds are
  earned side by side, so each one alone takes the 0.85, not half of it. **The rate is a party of two's run to wave
  40** (`SHARDS_PER_GEM`): a solo player gets a third more a Gem, four players a fifth less, and every kind pays more a
  Gem the deeper a run goes (wave counts grow, a wave's Gems do not).
- **Two horde types a weapon, always the same two** (`KINDS`), spread so each type is asked for by seven to nine
  weapons; a Legendary or Mythic also asks for Boss shards, by the same rule: 4 to 55. **A Boss shard comes only from a
  run that reaches a boss**: a player of short runs gets horde shards and no Boss shards.
- Today's prices run from the UZI's 50 Basic and 35 Fast to the Eye Book's 1,800 Basic, 720 Magic and 55 Boss. **The lab
  spends the same shards** (a brew takes `Cost` of each of its two types, 10 Basic for one): a player who saves for a
  weapon brews less.
- Measure again after a drop chance, a spawn weight, an `IntroRound`, the boss order or a wave's Gems changes, and
  copy the 2-player, wave-40 row into `SHARDS_PER_GEM`.

**Robux, any time** (`BlackMarketCore.ROBUX`, 2026-12-15; the user asked for other games' prices): tier 1 Fireball 49,
Hand Crossbow 79, Spatula 99; tier 2 Whip 129, Boombox 149, Dice Cup 199; tier 3 Freeze Ray 299, Lightning Staff 349,
Electric Guitar 449; tier 4 Harpoon Gun 499, Laser Cannon 649, Eye Book 799. The dearest stays under a class bundle (Lich
899) and the Harpoon Gun under the Arsenal Bundle (599), which holds it. Looked up that day: Grow a Garden 2's seeds about
34 (Uncommon) to 899-1,199 (Mythic) and 1,499-1,599 for its Robux-only Super, from one fan wiki; Grow a Garden's restock
79; Survive a Million Monkeys' class bundles 899 and 949, no single gun for Robux found.

**The odds** (`blackmarket.luau`, worked out exactly by `BlackMarketCore.Odds` and matched by 200,000 windows rolled):
each weapon weighs its rarity's weight (Uncommon 40, Rare 25, Epic 18, Legendary 11, Mythic 6), one cocoon a tier and
two of any tier.

| | Uncommon | Rare | Epic | Legendary | Mythic |
| --- | --- | --- | --- | --- | --- |
| A cocoon | 60.0% | 14.6% | 11.0% | 9.3% | 5.1% |
| A stock holds one | 99.9% | 66.0% | 53.4% | 46.0% | 27.9% |
| Each weapon of it, a stock holds it | 42-47% | 28-31% | 21-23% | 14-16% | 8-9% |

(With the Freeze Ray held until Christmas: 22 weapons. Switched on, a cocoon's are 57.9, 14.0, 14.2, 8.9 and 4.9%.)

- **A Mythic is in about one stock in four**: a player who looks 3 times a day spread over it sees one on 65% of
  days, 6 times 86%, once 30% (with the guarantees, below). Most days for one who checks back, never every time.
- **Guaranteed: a Mythic at least every 8 half hours (4 hours), a Legendary every 4 (2 hours)** (the user's,
  2026-12-14; `BlackMarketCore.GUARANTEED`). A stretch that would run longer has one put into its last window's any-tier
  cocoon (the one of lower rarity). The roll alone leaves a Mythic out of 8 stocks running 1 time in 12, a Legendary out
  of 4 running 1 time in 10, so the guarantees move the odds a little: a stock holds a Mythic 30.1% of the time (27.9%
  by its roll), a Legendary 50.2% (46.0%). The table above is the roll alone; `blackmarket.luau` prints both and
  asserts the longest stretch. The screen's GUARANTEED line counts down to the latest stock each is sure
  to be in (`BlackMarketCore.GuaranteedIn`: the last stock that held one, plus its stretch), never to the next one the
  roll brings (the user's, 2026-12-14): any half hour before it may hold one by chance, and the countdown starts again
  from it.
- **The weight is each weapon's, not its rarity's** (the user's, 2026-12-14): a rarity's weight split among its
  weapons put each Rare (one a tier) ahead of each Uncommon (two a tier), the Multi Pistol in 41% of windows and the
  UZI in 31%. Weighed by weapon, a rarer weapon is always rarer to see; a rarity's share of a cocoon grows with how
  many weapons it has (four Epics against three Rares: the two rarities are 14% each). Tier 4 has no Rare for Gems
  (the Rocket Launcher is the daily prize), so its weapons show up 10-15% more than the other tiers' of the same
  rarity.
- A restock skips what its buyer owns; its odds are worked out for their pool (`Odds(owned)`, about 5 ms under lune:
  once as the screen opens, never a frame).

## 17. The achievements

`AchievementsCore.LIST`, set on 2026-12-16. Thirty-six, each paid once: **68,050 Gems and 2,020 XP (20 levels) in all**.

| Rarity | How many | Gems each | Gems in all | XP each |
| --- | --- | --- | --- | --- |
| Common | 5 | 50-100 | 400 | 10 |
| Uncommon | 7 | 100-300 | 1,400 | 20 |
| Rare | 7 | 300-750 | 2,750 | 40 |
| Epic | 6 | 750-1,000 | 5,000 | 75 |
| Legendary | 5 | 1,500-4,000 | 12,000 | 100 |
| Mythic | 6 | 4,000-10,000 | 46,500 | 100 |

- **Against the rest**: the missions pay about 4,000 Gems a week (a daily board about 295, a weekly one about 2,000), six
  days of the daily rewards 3,400. A first week's achievements (Common and most Uncommon) come to about 1,500: a tier 1
  weapon and a half. Everything but the six hardest is about eight weeks of missions, over the months it takes.
- **The far ones are sized to what they ask**: a million kills is some hundred and seventy hours of solo waves, about 150,000
  Gems of them, so its 10,000 is the biggest prize here and still 7% on top; its title is the rest. Owning every class
  costs 73,000 Gems and gives 4,000 back.
- **The six hardest** (NOT A SCRATCH, LONE WOLF, FLAWLESS, KING OF HELL, IMPOSSIBLE and 100%, 35,500 Gems) are for the
  players who collect hard badges. A solo run to wave 20 is about 880 kills, so FLAWLESS is six times UNTOUCHABLE's 150 in
  a row and a boss; Hell opens at wave 50 on Nightmare. Their waves are estimates: nobody has played them, so see that a
  good player can reach them before their badges are made.
- A prize is Gems and XP alone: no spins or brews, so `PolicyService` never changes one.
