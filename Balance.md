# Balance.md

How the guns are balanced against each other, worked out on 2026-11-22 by measuring every gun in
`tools/lune/guns.luau`. The guns themselves changed on 2026-11-29: the old place's twenty went, and the twelve of the
BlockyGunz pack came in beside the Starter Minigun (Models.md section 20), each new starter with the numbers of the
starter it replaced, so the run did not move. Read it before adding a gun or changing one's numbers in `src/Global/Data/Guns`. Section 7 is
what abilities cost in a run, section 8 how hard a boss hits and how fair its warnings are, section 9 the pace of a
whole run: how long waves and bosses last, when each gun step is bought, how tough a body is.

## 1. The ladder a run climbs

- **Four tiers, four steps.** The lobby loadout holds one gun per tier (`LoadoutCore`, `TProfile.Loadout.Equipped`).
  A run starts on the tier 1 gun and buys the next tier's gun for run Gold: `GunsCore.LADDER_PRICES` is
  0 / 150 / 1000 / 4000 (`GunsCore.Ladder`, `WeaponService`). Section 9 has the wave each is bought on.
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
| 1 | Pistol | UZI, Revolver (and the Rare Multi Pistol, 1,200) | 700-900 |
| 2 | Double Barrel | SMG, Pump Shotgun | 1,800-2,600 |
| 3 | Assault Rifle | AK-47, SCAR, Sniper | 6,000-7,000 |
| 4 | Starter Minigun | Heavy Sniper, Machine Gun | 12,000-13,000 (a Legendary or Mythic to come: 25,000-28,000) |

- A starter is `Price = 0` and `Rarity = "Common"`, and only a starter is either. One per tier: `LoadoutCore`
  takes the gun of price 0 as the tier's starter.
- A new gun's price sits inside its tier's band, and its rarity says how special it is in that tier.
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

The scores on 2026-11-29, the spacing to keep, with each gun's damage a second into a boss:

| Tier | Starter | Paid guns, by price |
| --- | --- | --- |
| 1 | Pistol 0.31 (30) | UZI 0.58 (56), Revolver 0.90 (55), Multi Pistol 0.96 (60) |
| 2 | Double Barrel 1.59 (115) | SMG 2.19 (120), Pump Shotgun 2.44 (136) |
| 3 | Assault Rifle 2.82 (160) | AK-47 3.45 (212), SCAR 3.89 (250), Sniper 4.31 (190) |
| 4 | Starter Minigun 4.70 (280) | Heavy Sniper 5.53 (343), Machine Gun 6.07 (420), Eye Book 6.60 (848) |

The starters' scores are the old starters' to the hundredth (the Starter Pistol's, the Terminator Gun's, the Starter
Rifle's): their numbers were carried over whole. Every score fell on 2026-11-27 because the bodies got tougher
(section 9), not the guns weaker: a score only means something against the scores of the same run. That day's
rebalance raised the rifle and the minigun (damage 18 -> 24 and 10 -> 14) so tiers 3 and 4 are a clear step over the
shotgun, and on 2026-11-28 the guns under their free gun on a boss took more damage a shot and less pierce (section 4).

A new paid gun goes between its tier's starter and the next tier's starter, at the place its price gives it, with
room on both sides: about 5-15% over the gun priced just below it.

**A spell (the Eye Book, 2026-11-30)** is dealt in the tools as `WeaponService/Spells/Eye` deals it (`tools/lune/crowd.luau`): a
small eye lands after its flight where the body it was aimed at now is (it homes: an eye at a spot lands 6 to 13 studs
behind a walking body), gathers and bursts; every 12th shot the hole pulls its reach in and bursts. Aimed at one body
until it falls, the eyes after the first were spent on it (5.07 at a cast every 0.16 s; an earlier 6.72 was measured
with an aim the game did not have). So a spell's aim passes over any body an eye up, flying or gathering, will burst
on (WeaponController's `spellPoint`, the tool's the same), and the eyes spread over the crowd. With that, damage counts
and the cast rate counts less: slowed to 0.28 s at Damage 190 (the hole 760), with the eye's gather 7 and burst 6.5
studs wide, it scores 6.60. Without the aim's pass, no rate or damage reached the Machine Gun (0.22 to 0.32 s at the
boss cap: 4.65 to 4.90). Its boss column is the bursts' damage alone: capped at about 880 so the wave 30 Spider Queen's
fight on her body stays over a minute (section 9, step 4).

**A score written down is the last run's.** Change the tool (a rule in `crowd.luau`, how it aims) and run `guns.luau`
again before recording any number: the Eye Book's 6.72 stayed in this table after the aim it was measured with was
taken out of the tool, while the gun as it stood scored 5.07. A rule the tool models has to be one the game plays (the
aim's pass is `WeaponController`'s, not a better player).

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
- **A slow gun's score moves in jumps too**: the Sniper is 3.92 at 92 damage and 4.31 at 95, where a shot starts
  to kill the commonest body outright. Try the values either side.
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
4. Write the numbers into `src/Global/Data/Guns/<Gun>.luau`, set `RecoilDeg` if the derived kick is not the feel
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
- Check a new ladder with `AbilitiesCore.CastCost` in lune, not by hand.
- **An ability's levels** (`Levels`, bought with Gems in the lobby, played in a run) are one entry a level past the
  first. The fifth (level 6, 2026-11-30) carries on each ability's own line, picked, not measured: Decoy pop 195 -> 270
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
in time, and that stays under the starter a player holds by then with no card adding to it (the Assault Rifle's 160 a
second at wave 15, the Starter Minigun's 280 after):

| Boss, wave | Summons, health each (wave 1) | Time | Needed a second, solo |
| --- | --- | --- | --- |
| T-Rex, 15 | 4 Fossil Guards, 170 | 25 s | 84 |
| Spider Queen, 30 | 4 Egg Sacs, 160 | 20 s, about 7 s of it running between them | 263 |
| T-Rex, 45 | 4 Fossil Guards, 170 | 25 s | 207 |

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
solo, with a later boss's 1.5 times) and 160 a sac. How long its fight lasts is timed there, not fought: how long it is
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

On 2026-11-27, solo (run again on 2026-11-29 with the pack's guns: the same to the second):

| Wave | Bodies | Gun held | Basic: shots, seconds | Wave, seconds | Bought after it |
| --- | --- | --- | --- | --- | --- |
| 1 | 6 | Pistol | 3, 0.80 | 7 | |
| 3 | 14 | Pistol | 4, 1.18 | 19 | Double Barrel |
| 4 | 18 | Double Barrel | 1, 0 | 9 | |
| 9 | 38 | Double Barrel | 1, 0 | 24 | Assault Rifle |
| 10 | 42 | Assault Rifle | 3, 0.28 | 16 | |
| 15 | 62 | Assault Rifle | 4, 0.40 | 26 | |
| 16 | 66 | Assault Rifle | 4, 0.39 | 29 | Starter Minigun |
| 17 | 70 | Starter Minigun | 7, 0.26 | 21 | |
| 30 | 122 | Starter Minigun | 9, 0.31 | 47 | |
| 45 | 182 | Starter Minigun | 11, 0.35 | 86 | |

| Boss, wave | Health, solo | Gun | Way there | No damage card | Average hand | Damage and Fire Rate first |
| --- | --- | --- | --- | --- | --- | --- |
| T-Rex, 15 | 18,600 | Assault Rifle | 6:37 | 3:55 | 3:03 (0.46 of the way) | 2:11 |
| Spider Queen, 30 | 64,200 | Starter Minigun | 10:22 | 6:34 | 4:00 (0.39) | 3:06 |
| T-Rex, 45 | 102,600 | Starter Minigun | 18:53 | 10:08 | 4:56 (0.26) | 4:38 |

A party of four: 2:34, 3:20 and 4:06 with the average hand. With the average hand and a paid gun (worked from the
table: the fight's shield seconds kept, its time on the body scaled by the gun's damage a second into a boss): 2:19
(SCAR) to 2:43 (Sniper) at wave 15, 2:57 (Machine Gun) and 3:25 (Heavy Sniper) at 30, 3:36 and 4:12 at 45.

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
