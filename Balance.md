# Balance.md

How the guns, bosses, runs, rewards and classes are balanced, by measuring them with the headless tools in
`tools/lune/` (`guns.luau` and `one_gun.luau` on `score.luau`, `crowd.luau`, `early.luau`, `pads.luau`, `aim.luau`,
`areaaim.luau`, `boss.luau`, `run.luau`, `worn.luau`, `classes.luau`, `blackmarket.luau`, `economy.luau`). Read it before adding a gun or changing numbers in `src/Global/Data/Weapons`,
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
- **Every step is felt, then wears off** (the user, 2026-12-16: "it should be like a big power spike that gets loosened
  over time while the enemies get stronger"). On the wave it is bought a free gun kills at least 2.5 times as fast as the
  one before it, and the waves then grow until the next step. Section 9, "The steps as spikes".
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
| 1 | Pistol | UZI, Knight Sword (won, section 17), Revolver; Rare Twin Pistols, Rare Yo-Yo (won), Epic Fireball, Legendary Hand Crossbow, Mythic Spatula, Mythic Potion Flask (the Witch Bundle's), Mythic Slime Blaster (the Slime bundle's) | 700-900, specials 1,200-2,100 |
| 2 | Double Barrel | SMG, Mace (won), Pump Shotgun (the daily rewards' day 2); Rare Auto Shotgun, Rare Frying Pan (won), Epic Twin SMGs (off until played), Epic Whip, Legendary Boombox, Mythic Dice Cup, Mythic Frog Launcher (the Mandrake's) | 1,800-2,600, specials 3,400-5,000 |
| 3 | Assault Rifle | AK-47, Spear (won), Sniper; Rare SCAR (the free rewards' prize, section 14), Rare Grenade Launcher, and the specials of section 3's table | 4,000-5,200, specials 5,000-9,700 (a third less since 2026-12-25) |
| 4 | Starter Minigun | Heavy Sniper, Machine Gun, Rare Lawn Mower (won), and the specials of section 3's table | 12,000-13,000, specials 25,000-28,000 |

Each gun's price and rarity are in its data file.

- A starter is `Price = 0` and `Rarity = "Common"`, and only a starter is either. One per tier: `LoadoutCore` takes
  the gun of price 0 as the tier's starter.
- A new gun's price sits inside its tier's band, and its rarity says how special it is in that tier.
- **A gun only the daily rewards give** (`TGun.IsDailyPrize`: week 1's Pump Shotgun on day 2 and Rocket Launcher on day 7) and **one only a
  bundle gives** (`Bundle`) keep a price as their worth (their place in the tier, their upgrades' cost), but no Gems
  buy them and no shop features them (section 10).
- **Guns are bought, melee weapons are won** (the user's, 2027-01-01): the Knight Sword, Yo-Yo, Mace, Frying Pan, Spear and Lawn Mower come from
  an achievement alone (`TGun.Achievement`; section 17, "The weapons achievements give"), their price kept as their worth.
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

**How it is measured:** `lune run tools/lune/guns.luau "$PWD"` (about two minutes). Each gun is taken as the game hands it
over (`PassivesCore.Shape`, so every area with its growth for the spaced crowd), with the cards an average hand holds
by then, and scored on **the waves its own tier is held on** (`score.luau`'s `CROWDS`): the geometric mean of its kills a
second over four or five crowds, so a gun that shines in one crowd cannot top the list on it alone. Until 2026-12-16
every gun was scored on waves 4 to 12, where a tier 4 gun never stands. Damage a second says nothing here: a slow gun
that one-shots wastes most of its damage, and a gun that pierces kills several bodies a shot. Its table also gives each
gun at the top loadout level, its damage a second into a boss (each boss's body standing 20 and 45 studs off, misses
and a slow gun's wait counted, crits counted), and, on the wave the next step is bought, its kills beside the next free
gun's. It marks a gun not above the one before it, one under its tier's free gun on a boss, and one the next step does
not beat. `one_gun.luau "$PWD" "<Gun Name>" [Field=a/b/c ...]` scores one gun the same way in a few seconds, every mix of
the values given: tune with it, then run `guns.luau` once for the table.

**A last-tier gun is measured on the first waves too**: `lune run tools/lune/early.luau "$PWD"`. A weapon pad sells one on
wave 1, and **it has to run over waves 1 to 3 in a few seconds with no blow taken**. The Eye Book did not (the user,
2026-12-16: "they seem incredible strong, or the weapon was incredible weak"): each eye took up to 0.85 s from the press
to the burst, so it cleared wave 3 in 5.2 s where the free Assault Rifle took 3.2. Its eyes now land in 0.12 to 0.4 s,
burst 0.16 s later and leave every 0.2 s: 2.3 s. The score counts on a crowd hid it: **a spell's wait shows only where
bodies are few**.

**Since 2027-01-01 waves 4 to 20 have 30% less health (section 9), and fifteen weapons were raised for it** (the user: "Raise any weapon that needs a raise"). On softer waves a bullet fewer
kills a body, so the fast guns jumped (the SMG 2.60 -> 3.97) and the slow ones and the melees did not: dearer weapons stood under cheaper ones. Each was raised until it does not, none was lowered; the table
under this is from before. As they are (`TIER=1 lune run tools/lune/guns.luau "$PWD"`, a tier at a time, prints them):

| Tier | Free | By price, a boss's damage in brackets (raised: before -> after) |
| --- | --- | --- |
| 1 | Pistol 0.81 (33) | UZI 1.46 (53), Revolver 1.63 (80), **Knight Sword 1.64** (48), **Twin Pistols 1.56 -> 1.66** (78: a shot every 0.24 -> 0.225 s), **Fireball 1.61 -> 1.68** (50: burst 6 -> 6.25 studs), Yo-Yo 1.65 (95), Flare Gun 1.70 (69), **Hand Crossbow 1.57 -> 1.70** (81: bolt 16 -> 17, blow 4.5 -> 5 studs), Spatula 1.72 (56), Slime Blaster 1.69 (75), Potion Flask 1.70 (75), Boxing Gloves 1.79 (172) |
| 2 | Double Barrel 2.84 (150) | SMG 3.97 (154), **Mace 3.02 -> 3.35** (185: 152 -> 160, circle 4.5 -> 5.8 studs), **Frying Pan 3.36 -> 3.40** (172: 98 -> 102), Pump Shotgun 3.29 (159), **Auto Shotgun 3.79 -> 3.99** (167: 42 -> 46), Twin SMGs 3.93 (264), **Whip 3.43 -> 3.86** (304: a crack every 0.45 -> 0.42 s, its tip 4 -> 6 studs wide), **Boombox 3.47 -> 3.98** (292: 22 -> 28, ring 11 -> 13 studs), **Dice Cup 3.33 -> 3.78** (264: 53 -> 60, every face's blow 1.5 studs wider), **Frog Launcher 3.85 -> 4.09** (253: 26 -> 28, splash 5 -> 5.5) |
| 3 | Assault Rifle 3.34 (315) | AK-47 3.82 (371), Sniper 3.87 (370), SCAR 4.51 (440), **Spear 4.54** (550), Grenade Launcher 4.59 (322), Katana 4.72 (378), **Freeze Ray 4.59 -> 4.81** (352: 300 -> 320), Lightning Staff 5.22 (573), **Vacuum 4.97 -> 5.20** (688: 58 -> 70 a tick), Electric Guitar 5.53 (438), **Boulder 5.12 -> 5.55** (322: burst 14 -> 15.5 studs) |
| 4 | Minigun 4.52 (968) | none needed it: its waves were not eased |

- **The SMG tops most of its tier on the score and is meant to be read with its crowds**: 6.12 kills a second on wave 4 and 2.92 on wave 9's 38, the fewest of any paid gun but the Twin SMGs'. What its
  tier's dearer ones give is the thick crowd (4.4 to 6.4 there). The guns Gems sell now rise with their price (SMG, Auto Shotgun); what a gift or an achievement gives may stand under it.
- **Tier 2 was not raised further because of the next step**: on wave 10 its best (the Dice Cup, 5.77) has to be clearly under the free Assault Rifle (6.78: x1.17, x1.4 before). That is the thinnest step of the ladder now.
- A difference under about 3% is the tool's own noise: the Yo-Yo, Slime Blaster and Potion Flask were left alone.
- The loans were measured again for all of them (`LoanerCore.ROWS`).

The scores (2026-12-16), with each gun's damage a second into a boss in brackets:

| Tier | Starter | Paid guns, by price |
| --- | --- | --- |
| 1 | Pistol 0.73 (33) | UZI 1.30 (53), Knight Sword 1.42 (37), Revolver 1.45 (80), Twin Pistols 1.56 (73; in the Multi Pistol's place since 2027-01-01, which was 1.50 and 55), Fireball 1.60 (50), Flare Gun 1.63 (69, Plus members' own), Hand Crossbow 1.65 (79), Spatula 1.70 (56), Potion Flask 1.75 (88, the Witch's) |
| 2 | Double Barrel 2.34 (150) | SMG 2.60 (154), Mace 2.97 (176; the SMG 2.95 the same day, 2026-12-30), Pump Shotgun 2.87 (159), Auto Shotgun 2.99 (152), Twin SMGs 3.14 (264; the Auto Shotgun 3.10 and the Whip 3.11 the same day, 2026-12-31), Whip 3.07 (284), Boombox 3.06 (230), Dice Cup 3.12 (233), Frog Launcher 3.17 (235, the Mandrake's) |
| 3 | Assault Rifle 2.75 (315) | AK-47 3.17 (371), Spear 3.37 (385), Sniper 3.49 (370), SCAR 3.71 (440), Grenade Launcher 4.16 (322), Freeze Ray 4.32 (330), Lightning Staff 4.50 (573), Electric Guitar 4.65 (438), Boulder 4.80 (322, every press timed, the Gargoyle bundle's) |
| 4 (2026-12-28) | Minigun 4.52 (968) | Heavy Sniper 5.36 (1,137), Machine Gun 5.67 (1,496), Rocket Launcher 7.00 (1,100), Harpoon Gun 7.42 (1,647), Twin Miniguns 7.51 (1,980), Laser Cannon 7.68 (1,870), Drum Sticks 8.07 (1,858), Eye Book 8.42 (2,092), Double Axe 9.66 (970, the Minotaur bundle's), Skull Staff 9.55 (2,017, the Lich bundle's), Dragon Claw 9.83 (1,663, the Dragon bundle's, 2026-12-31: its giant down at 0.76 s instead of 0.415, 9.73 before; one flying arc that cuts a body once, damage 390 -> 420, a boss's share of an edge 0.62 -> 0.505 as the X cuts too; three lanes before it: 9.64), Shark Launcher 10.74 (1,796, its own bundle's), Giant Hands 10.47 (2,066, FINAL BOSS's alone: 1,100 a hit every 0.85 s, 2027-01-01) |

**A score is compared inside its tier only**: each tier's crowds are its own waves. Between tiers read the step. On the
wave it is bought even the tier's best paid gun gains from the next tier's **free** gun (tier 1's by 1.45 times, tier 2's
and tier 3's by 1.3), and a player with paid guns in every tier gains about 1.6, 1.9 and 2.2 times. Tier 1's and 2's paid guns
are held low for that (at first tier 1's sat at 1.48 to 2.25 and tier 2's at 2.80 to 3.37: nobody who had bought one felt
the next step).
Into a boss the free Minigun deals about twice what tier 3's best does.

**The numbers in the weapons' stories below are from before 2026-12-16** (the old crowds, the old health): they say
what moves a gun, not where it stands.

A new paid gun goes between its tier's starter and the next tier's starter, at the place its price gives it, with room
on both sides: about 5-15% over the gun priced just below it. Tier 2's band between its Legendary and the next starter
is thin (melees and areas wait for a crowd to walk in, so they top out together). **The boss cap** is about 2,100 a
second (section 9, step 4): at it, with the average hand, the wave 40 Spider Queen still lasts 1:20, a minute at the top
level.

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
sent where its burst reaches the most bodies near the crosshair (`AreaAimCore`; Architecture.md, WeaponService), and the
tools send it there too since 2026-12-16 (`Crowd.AreaAim`). It is worth most to the widest blast (the Rocket Launcher
6.38 to 8.14 on the old crowds) and nothing to a lob: the grenade's and the flask's fly all but flat, so a front row stops
them, which the tools now trace as well (the flask fell from 0.96 to 0.79).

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

**The Slime Blaster (2026-12-31, Mythic, the Slime bundle's).** Placed level with the Potion Flask, measured the same day by the same tool: 1.65 to its 1.65, 75 into a boss to its 75. A blob is 13 as it lands and the pop is where the rest is
(`SlimeBlasterCore`: 2.6 times that to the body, 0.6 of it to everybody within 5.2, 0.72 of the pop before for each one down the chain). What it taught:

- **The chain is held in by its decay (0.72 a link), its depth (5) and its count (22)**; the 0.09 s between two pops is for the eye, and scored the same as 0.07.
- It is a little behind the Flask on a few bodies (1.40 to 1.45 on wave 2) and ahead on wave 4 (2.49 to 2.41): three blobs into one is slow, and a chain needs neighbours.
- A boss's eight are worth half a pop each: at a whole one each it would be about 117 a second, over everything else in the tier but the Boxing Gloves.

**A weapon in each hand (the pairs, 2026-12-31; all four on since 2027-01-01).** Each was first tried on a plain gun's numbers, and that was wrong for three of the four: the way of its own has to be in the tool (`crowd.luau`) before a number is believed.

- **Twin Pistols** (1,200 Gems): a plain shot by turns, 16 each, 1.56.
- **Twin SMGs** (3,600): the left hand's shots at the second nearest body (`Crowd.PairAim`) changed the score by nothing (3.13 -> 3.14): what it gives is a boss's 264, as both hands are on one body there. It falls off in a crowd (1.79 on 38), as the SMG does.
- **Twin Miniguns** (20,000): the sweep off the aim (15 degrees either way, closing every 1.5 s) cost a fifth: 80 damage and pierce 4 went from 7.51 to 6.12. Damage alone does not buy it back (110: 7.55, and 2,420 into a boss, over everything in the tier), as a boss has both streams; pierce does: 90 and pierce 8, 7.51 and 1,980.
- **Drum Sticks** (23,000): a whole arc hit by each of seven beats is far more than a strum every other beat: 185 damage scored 9.8. At 115 it is 8.07, and `DrumCore.BOSS_SCALE` went 2.8 -> 4.7 to keep the boss (1,858). The beat of rest after the skull is counted.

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
5. Update section 3's table here, and give it its two shard types (`ShardsCore.GUN_KINDS`): its last levels ask for them,
   and the black market if it sells it. `lune run tools/lune/levels.luau "$PWD"` fails on a weapon with none.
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
- **Loadout levels.** A level adds `LoadoutCore`'s `DAMAGE_PER_LEVEL` (10%) to every blow of the gun, up to half again at
  the top one. They count in a run since 2026-12-16 (`PassivesCore.Shape`'s `levelScale`; before, only on the lobby's
  range: every Gem spent on them bought nothing in a match). `guns.luau` shows the top level beside the first; `run.luau`
  plays the free guns at level 1.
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
20, 315, the Minigun's after, 968):

| Boss, wave | Summons | Time | Needed a second, solo (2026-12-16) |
| --- | --- | --- | --- |
| Spider Queen, 20 | 4 Egg Sacs (70 each) | 20 s, about 7 s of it running between them | 224 |
| T-Rex, 40 | 4 Long Necks as he raises them (90 each: 600 x `Raised.Health` 0.15) | 25 s | 521 |
| Spider Queen, 60 | 4 Egg Sacs | 20 s, 7 of it running | 1,378 (over the bare Minigun; the average hand has 2,455) |

Summons take the wave's and the party's health scale (`RoundCore.GetSummonHealthScale`, put on the boss as
`Components.SummonScale` by `RoundService`), never what a later boss has over it (section 9): a shield asks the same of
the guns at every boss. A party's need a second grows with its size.

### The Queen first, the T-Rex harder (2026-12-23)

The user's: the two trade places (PlanBosses.md, "The roster and the rotation") and **the T-Rex is the harder one**. Harder is
four numbers, and none of them is a shorter warning than a player can answer:

| | Spider Queen (before) | T-Rex (before) |
| --- | --- | --- |
| `BaseMaxHealth` | 3,300 (4,850) | 4,850 (3,300) |
| `TempoStart` / `TempoEnd` | 1.2 / 0.85 (1.1 / 0.7) | 1 / 0.6 (1.15 / 0.7) |
| `WindupTempoMin` | 0.95 (0.9) | 0.9, as it was |
| A spine's `DamageScale` | | 0.6 (0.45) |
| Moves a minute, near / far | 13.8 / 10.7 (15.0 / 11.8) | 24.9 / 11.0 (23.3 / 10.8) |
| Damage a minute on one who dodges none, wave 20, near / far | 948 / 730 (1,023 / 800) | 1,295 / 814 (1,208 / 714) |

- **On the same wave he has 1.47 times her health and throws 37% more up close, 12% more from afar.** Met in their turns he also hits
  for wave 40's damage. Before, from afar, she threw more than he did.
- **The slots kept their minutes**: a boss's health is its base times its wave's, so trading the bases left each turn's
  health as it was (section 9's table).
- **His warnings near death are what they were** (0.29 s left on the Chomp's worst spot): he was at the floor already.
  What changed is that he opens quicker (the Chomp warns 0.90 s at full health, 1.03 before) and rests less.
- **Her floor stops at 0.95**: at 1, 43% of the players running on without looking left the pounce's circle.
- **From afar his pace cannot grow**: he is always in a move already, and a charge's skid and a dive last what their clips do. So a
  quicker tempo gave him 1% there and shorter cooldowns nothing: his spines hit harder instead (32 at wave 20, 46 at 40), the
  move a player gets out of from every spot at 0.4 s.
- **On the Fossil Dig he is still the first boss, and the only one**, until the missions move to the cave: there the first fight
  is 3:01 with the average hand (2:19 before), 3:59 with no damage card (3:01) (`MAP=FossilDig lune run tools/lune/run.luau`).

`boss.luau`'s last table is the pace: its moves drawn as `BossService` draws them, on a player who stands about 8 to 20 studs
off on any side (near) or 30 to 60 ahead (far). Not in it: the shields, the webs she slings from her line, her young, his
guards, and the walk between moves.

### Her dodgeable moves (2026-12-25)

The Spider Queen's, after the tester above: a player who never looks lost about 140 health a minute to her. Only the moves a player who looks gets
out of from every spot hit harder: `DamageScale` 1.25 for the pounce (1), 0.45 for the web storm (0.3), 0.5 for the volleys (0.4). Her
blades, her drop and the web from her line (the user's own near-certain hit, and most of what a careful player takes) are as they were, and so
is the Red Queen, who copies her attacks: her pounce says its own `DamageScale` now.

| A fight at wave 17, 100 health (6 fights; the T-Rex 3) | Before: health, falls | Now | Broken T-Rex |
| --- | --- | --- | --- |
| Looks (`normal`) | 220, 0.2 | 233, 0.3 | 397, 0 |
| Reacts late (`noob`) | 340, 0.2 | 373, 0.3 | |
| Strafes, never looks (`blind`) | 412, 0.7 | 473, 1.3 | 1,085, 6 |
| Runs round her, never looks (`runner`) | 524, 1.7 | 601, 2.8 | |

Before the bosses' aim was fixed later that day (section 9, "Every enemy's aim").

- **On one who stands through everything from afar she now throws more than he does on the same wave** (948 a minute, 814; 730 before), up close
  less (1,053, 1,295). In a fight he takes over twice as much. Volleys at 0.65 made it 1,064 and landed little more: left out.
- A player of 180 health healing 2 a second (tried at volleys of 0.65) still almost never fell to her (0 to 0.25 a fight): what holds a strong player up is health
  and healing, not her blows.

### The Crystal T-Rex, over the wreck (2026-12-24)

Mission 4's boss has to be harder than mission 3's (the Broken T-Rex, today's T-Rex in every number) and still fair. Measured two ways: each
move's dodge (`boss.luau`), and whole fights (`bossfight.luau`: the real `BossService` and `crystalRex` against made up players who see a
warning 0.28 to 0.5 s late plus 0.1 s of ping, miss some altogether, and shoot less while they run). At wave 17, 438 damage a second a
player (`run.luau`'s average hand there), 100 health and no armor:

| | Broken: fight | blows | health taken | Crystal: fight | blows | health taken |
| --- | --- | --- | --- | --- | --- | --- |
| Solo, average (6 fights each) | 3:05 | 6.8 | 274 | 4:02 | 11.2 | 311 |
| Solo, good (3) | 2:40 | 3.7 | 154 | 3:18 | 6.3 | 179 |
| Solo, poor (3) | 3:50 | 18.3 | 707 | 4:58 | 24.3 | 692 |
| Four, average, each (3) | 2:12 | 4.3 | 150 | 2:42 | 7.2 | 188 |

- **`BaseMaxHealth` 7,400, 1.53 times the wreck's 4,850**, over the plan's "about 1.4": the wreck's three shields are time his health does not
  show, and at 6,800 (1.4) the fight was 3:37, not the 4 minutes the plan asks. `run.luau` times the wreck at 3:01, `bossfight.luau` at 3:05.
- **He is harder by more blows, not harder ones**: his hardest is the T-Rex's (30 at wave 1, 53 at wave 20), the ones only he has 0.2 (a row)
  to 1 (the club) of it.
- Reaction his worst spot leaves, full health / near death (about 0.3 s is the target):

| Move | Warning | Reaction left | Worth (of 30) |
| --- | --- | --- | --- |
| Chomp (the T-Rex's) | 0.90 / 0.81 s | 0.38 / 0.29 | 1 |
| Club swing, and its fan | 0.78 / 0.70 | 0.47 / 0.38 | 1, 0.6 |
| Crystal rain | 1.10 / 0.99 | 0.64 / 0.53 (it leads: whoever runs on is hit) | 0.6 |
| Breath | 1.12 / 1.01 at his right, 2.2 / 2.0 at his left | 1.33 / 1.14 | 0.9 |
| Dive, and its star | 1.20 | 0.41 | 0.9, 0.5 |
| The pull's lines (its rings are jumped) | 1.08 / 0.97 | 0.88 / 0.77 | 0.8 |

- **The most of what he lands is the pull's rings**: four, each sooner than the last. At 0.5 of his damage and 42 studs a poor player went down
  4.3 times a fight, at 0.4 and 36 3.7, and 2.0 (the wreck's 1.7) once the breath's cone was cut in six slices that each fill as the
  stream gets there: one cone that filled as the stream ended read as safe while it already hurt. A poor player takes more blows from him than from
  the wreck, and about the same health.
- Up close he makes fewer moves a minute than the wreck while his armor is on (15.9 against 24.9 over the fight): slow and heavy is the point of it.
- **What it does not show**: the crowd his wave pours in, a wall in the way, cards and equipment, a guard's own clip (the wreck's four count by
  their warnings alone), and whether a ring under a bite reads. The players are made up: the two columns compare, neither is what a squad takes.
- An ambush's piece: 475 times the wave's health, set by the mission (`MissionsService/Kinds/TRex`).

### The Red Queen, out of the bone Queen's shell (2026-12-24)

`bossfight.luau` as above, and since that day its players wade through a web at 0.45 of their speed and are dragged by her Haul (so the bone Queen's
row is not the one of the section below). Wave 17, 438 a second a player:

| | bone Queen | Red Queen | Broken T-Rex |
| --- | --- | --- | --- |
| Solo, average | 2:45, 8.4 blows, 222 health | 3:05, 6.9 blows, 228 health | 3:23, 9.1 blows, 376 health |
| Solo, good | 2:33, 4.8, 131 | 2:39, 2, 68 | 2:47, 3.5, 148 |
| Solo, poor | 3:09, 11.8, 325 | 3:41, 13.4, 433 | 3:55, 20.2, 810 |
| Four, average, each | 2:20, 3.9, 101 | 2:32, 4.5, 141 | 2:22, 5.4, 185 |

- Her column is her second swing's, with no pause at a high end and her lanes laid through where somebody will be (PlanBosses.md); the first one's was 3:01, 5.3, 152 / 2:41, 3.8, 137 / 3:48, 22, 674 / 2:24, 4.6, 152.
- Her solo rows are measured again with each lane one warning her blow runs down (20 average, 5 good, 5 poor); the squad's is from before it.
- **A small sample**: 8 fights for each other average solo, 4 for the good and the poor, 3 a squad (hers 2). The blows move by about 1 from one set of seeds to
  the next, the seconds by about 5.
- **She lands no more blows on an average player than the bone Queen, and asks more of them.** 6.2 of the bone Queen's 8.4 come out of her Brood, nearly
  all of them the web from her line, which is near sure to hit on purpose. Without it she lands 2.2 to the Red Queen's 6.9.
- **Not made harder than this** (settled 2026-12-24): the poor player takes a third more than the bone Queen costs them already, and her young's bites come on top. The tool
  counts only warned blows, so no bite of anybody's young or guards is in the table.
- `BaseMaxHealth` 4,600, set by the kill time. Three shows of 10 to 15 s and a daze of 3.3 s each are in it.
- Under blows worth her whole bar all three shows still happen and she falls after 46 s (the bone Queen 19).

| Move | Warning, full health / near death | Reaction left | Worth (of 28) |
| --- | --- | --- | --- |
| Scythe Cross | 0.70 / 0.62 s | 0.44 / 0.35 | 1 |
| Flurry (under 75%) | 0.76 / 0.66 | 0.49 / 0.40 | 0.6 |
| Pounce, chained once, twice under 50% | 1.41 / 1.31 | 0.49 / 0.39 | 1 |
| Volley, two or three globs a spit | 1.08 / 0.95 | 0.62 / 0.50 | 0.5 |
| Web Storm | 0.86 / 0.76 | 0.55 / 0.45 | 0.35 |
| A web pulled by the Haul, from anywhere on it at a wade | 0.97 / 0.85 | 0.38 / 0.26 | 0 (it drags) |
| The Haul's cross, on one just let go of | 0.86 / 0.76 after the release | 0.60 / 0.50 | 1 |
| A lane of her swing: 90 studs at full health, 50 in her last quarter | 0.90 / 0.72 as her blades get to its near end | 0.74 / 0.46 | 0.9 |

- **A pass's seconds are the pendulum's** (1.18 to 1.91 by its lane and the quarter), and one begins as the last ends, so the time to dodge a lane is when it is shown: as her turn
  onto it starts (0.225 of a pass before the top), and up to 0.25 s sooner for a short lane, whose near end she is over sooner. Never under 0.78 s before the pass is 0.25 done, about when her blades are at its near end. No sooner than that: shown 1.6 s and more before,
  an average player was hit by 0 or 1 of a fight's 12 passes.
- With no pause in it a show needs more passes to be as long: four whole ones before her thread may give (two before), 10 to 15 s in all.
- **A web's slow is most of its warning**: from the middle of a web of 6 studs at 0.45 of a run it takes 0.6 s to be off it. So what the Haul catches in is 0.85 of
  a web's width.

### The T-Rexes' dive leads a runner (2026-12-24)

It was meant to from the start (`Lead` 0.85) and in the game came up right where a runner was (`.claude/rules/enemies.md`, `getCharacterFeet`). Mended, at the game's own feet height (`HIPS=2`), solo, average hands, wave 17:

| | before | after |
| --- | --- | --- |
| Broken T-Rex (12 fights each) | 3:16, 9.1 blows, 369 health, the dive 0.83 | 3:22, 8.2, 337, the dive 1.17 |
| Crystal T-Rex (28 each) | 3:50, 10.5, 331, the dive 0.99 | 3:48, 10.8, 340, the dive 1.31 |

The dive hits a third more often and neither fight is harder for it. In Studio it came up 15 to 16 studs ahead of a player at a full run, and 4 to 5 from where they were by then.

### Every phase happens (2026-12-24)

The stop at each quarter and the shield that goes up right at it (PlanBosses.md, "No phase is ever skipped"), `bossfight.luau`, wave 17, 438 a second, solo, average, 8 fights each:

| | Before | With it |
| --- | --- | --- |
| Spider Queen | 2:35, 7.3 blows, 187 health | 2:44, 6.7 blows, 177 health |
| Broken T-Rex | 3:12, 8.0 blows, 335 health | 3:23, 9.1 blows, 375 health |

About 10 s more: the seconds between a line and the roar used to take health, and now meet a shield. The Crystal T-Rex has no shield and is as he was.

### The Spider Queen (2026-11-27)

Measured near death after her tuning (numbers in `Data/Enemies/SpiderQueen.luau`; since 2026-12-23 each warning is 5 to 9%
longer and leaves 0.03 to 0.07 s more, above):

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

### The great pool's giants (2026-12-28; the user has played all four, 2027-01-01)

**They do not stop** (the user's, 2027-01-01, after playing them: "really easy", "most of the time they are still", "they should not really stop"; the Molten Giant was the
most fun). It was never the damage: whoever broke their health fast met break, drink, break, drink. Easy means too little to dodge, and nobody is to fall to one blow: **small mistakes add up**.

- **A move count between two stops**, so no gun skips the fight: `TKind.Between` moves between one health line's answer and the next (Crystal 3, Molten 2, Shattered and The Core 4), and
  `MOVES` (5) between two falls of the last two. Until then a hand holds at 30% of its health (`HELD_SHARE`, drawn about to break) and **what hits it still counts on him**.
- **Something to get out of in every stop.** `Geysers.Through` (his turns, his Dive, the Drink, the Stagger) and the last two's `boil` (nothing of his on the floor for 1 s): his lava comes up
  at them, told 1.5 s ahead, for a quarter of a blow (`Geysers.LESS`). Every one is laid only where everybody has a way out, a few studs aside on a small platform (`Geysers.Places`).
- **The Drink gives him something**: 0.8% of his health back a second, which nobody shoots off him while he drinks, and the last hand holds 4.5 s at least. A Lock holds until its ring is told.
- **His core bare, the first hand is back after 1.35 s and strikes while it is.** The Core answers each quarter of his health with a Collapse. The Crystal Giant rests 1.2 s alone, not 3.
- **No Collapse as a flood is about to be told**: the floor they ran to was what it took (in the game before this too, 1 in some 500).

What `giant.luau` now prints, **nothing to dodge** (the share of the fight with no mark and no pull, and the longest such stretch), alone, by how many times the median's damage, 12 fights a cell:

| | x1 before | x1 now | x3 before | x3 now | x6 before | x6 now |
| --- | --- | --- | --- | --- | --- | --- |
| Crystal | 69%, 23 s | 38%, 5 s | 79%, 19 s | 37%, 5 s | 91%, 38 s | 37%, 5 s |
| Molten | 43%, 13 s | 34%, 8 s | 46%, 14 s | 32%, 8 s | 44%, 7 s | 34%, 7 s |
| Shattered | 55%, 17 s | 35%, 9 s | 51%, 13 s | 34%, 10 s | 97%, 27 s | 32%, 9 s |
| The Core | 54%, 15 s | 30%, 13 s | 77%, 31 s | 34%, 8 s | 79%, 22 s | 34%, 8 s |

Fights at x6 last 1:03 to 1:40 (0:23 to 1:10 before), at x1 within half a minute of what they did (the Shattered Giant 45 s longer). Alone on the cave's platforms, fights won of 24, before and now:
noob 10 and 12, 17 and 19, 5 and 5, 3 and 1; pro 24, 24, 24 and 23 both times. **The tables below are from before this.** They are without `RoundCore.GetBlowShare`, which halves the Crystal Giant's blows on Normal.


The bosses of waves 40, 60, 80 and 100 for a squad that stays (`TEnemyBoss.Giant`). `tools/lune/giant.luau` plays each one's real server code
against made-up players on a flat floor or on the platforms; WAVE's health scale is `RoundCore.GetBossHealthScale`'s as for any boss.

**The player they are weighed against is `deep.luau`'s, not `run.luau`'s** (free guns, the Spider Cave, `PLAY_SEED` 1 to 10, damage a second on a
boss before its uptime). `run.luau`'s average hand counts no relic and no run weapon level, which by wave 40 are most of what a player does
(1,960 a second there against 3,800): weighed by it the Crystal Giant would have had less health than the T-Rex of the same wave.

| Wave | Lowest | Median | Highest | Taken |
| --- | --- | --- | --- | --- |
| 40 | 2,920 | 3,770 | 6,190 | 3,800 |
| 60 | 3,940 | 5,340 | 9,220 | 5,300 |
| 80 | 5,760 | 8,500 | 15,910 | 8,500 |
| 100 | 6,350 | 10,680 | 28,010 | 10,600 |

**Each is fiercer than the last**, on the platforms the tide leaves round him (PlanDeep.md section 8; both maps' layouts, 24 fights on each,
the crowd `DeepCore.TideAlive` lets up walking at them). What he costs each player a minute and in the whole fight, in % of a full bar (blows,
his lava and the crowd together); how long he lasts; and in how many of 24 fights he falls with somebody standing all the way (one alone
is lost at the first down, somebody of a squad is stood up again in 15 s). Measured 2026-12-28 (evening) with `OWED` and `COURSE` on
`giant.luau`, UNTESTED by a player.

**The players err** (`giant.luau`'s `noob`, `normal` and `pro`, on platforms): beside seeing late, they run a wrong way at `bossfight.luau`'s rate and miss
10%, 4% and 1% of their jumps from one platform to the next, half a second in the lava each time. **The missed jumps are a guess, nobody has measured them.**
Every row before that evening was made with players who never erred, and is too kind.

| | BaseMaxHealth | asked for | normal alone | normal, 2 | normal, 3 | normal, 4 | noob alone | pro alone |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Crystal Giant (40) | 10,300 | 3:30 | 47, 165 in 3:28, 22 | 45, 175 in 3:51, 24 | 42, 162 in 3:51, 24 | 42, 164 in 3:55, 24 | 133, 568 in 4:15, 6 | 16, 50 in 3:09, 24 |
| Molten Giant (60) | 7,000 | 4:15 | 38, 188 in 4:54, 22.5 | 36, 191 in 5:15, 24 | 34, 181 in 5:15, 24 | 32, 168 in 5:16, 24 | 94, 560 in 5:56, 10.5 | 17, 72 in 4:15, 24 |
| Shattered Giant (80) | 5,700 | 5:00 | 49, 226 in 4:37, 20 | 48, 251 in 5:14, 24 | 46, 248 in 5:24, 24 | 41, 213 in 5:08, 24 | 128, 729 in 5:42, 5 | 18, 74 in 4:08, 24 |
| The Core (100) | 4,700 | 4:30, then no floor | 56, 249 in 4:24, 10.5 | 52, 228 in 4:21, 12 | 48, 214 in 4:25, 10.5 | 48, 212 in 4:25, 11.5 | 138, 621 in 4:30, 1 | 23, 95 in 4:08, 23 |

The last two, every squad:

| | Alone | 2 | 3 | 4 |
| --- | --- | --- | --- | --- |
| Shattered Giant, noob | 128, 729 in 5:42, 5 | 120, 719 in 5:59, 20 | 113, 683 in 6:01, 23 | 99, 587 in 5:54, 24 |
| normal | 49, 226 in 4:37, 20 | 48, 251 in 5:14, 24 | 46, 248 in 5:24, 24 | 41, 213 in 5:08, 24 |
| pro | 18, 74 in 4:08, 24 | 17, 80 in 4:43, 24 | 14, 69 in 4:49, 24 | 12, 59 in 4:47, 24 |
| The Core, noob | 138, 621 in 4:30, 1 | 118, 531 in 4:30, 2 | 117, 528 in 4:30, 1 | 110, 495 in 4:30, 1.5 |
| normal | 56, 249 in 4:24, 10.5 | 52, 228 in 4:21, 12 | 48, 214 in 4:25, 10.5 | 48, 212 in 4:25, 11.5 |
| pro | 23, 95 in 4:08, 23 | 18, 75 in 4:11, 20 | 17, 73 in 4:18, 15.5 | 16, 71 in 4:19, 14.5 |

(The last two measured again the same night, once The Core did his light and the islands' posts stood in the tool. Before that he never did it on platforms, and was measured
without it.)

**The Core is a damage race**: his fights end within seconds of his floor's end at 4:30, so what wins is fire, more than dodging. Wins in 24, average players:

| | Alone | 2 | 3 | 4 |
| --- | --- | --- | --- | --- |
| As above | 10.5 | 12 | 10.5 | 11.5 |
| 10% less damage | 0 | 3 | 1 | 2 |
| 10% more | 20 | 22 | 20.5 | 19 |
| Half the jumps missed | 9.5 | | | 12.5 |
| Twice the jumps missed | 9 | | | 10.5 |
| A pro's fire, dodging as before (`FIRE=pro`) | 19.5 | | | 15 |
| A pro dodging with an average one's fire (`FIRE=normal`) | 11.5 | | | 13.5 |

- **A pro alone wins 23, and most of that is fire**: with an average player's fire 11.5, and in a squad of four dodging alone wins little (13.5 against 11.5).
  A tenth more or less damage moves him by 8 to 11 wins in 24, so whoever comes with a better gun or more relics than the median beats him nearly always and
  whoever comes with less nearly never. The missed jumps move him by about 1. **Only a real playtest settles his number**; the lever is `Shattered.Core.Heads`.
- **Every squad beats the Shattered Giant**: he has no clock, and a squad loses only with all of it down at once. He is hard by what he costs. Decided so, not
  overlooked: 20 in 24 would need a clock or blows with no way out.
- **A new player alone loses to the Crystal Giant three times in four.** (Who never erred beat him always.)
- **The Crystal Giant's Drinks, by what a gun hits of him** (24 fights a cell, the tool's shots at his hands cast past his body; until 2026-12-28 every one counted).
  Broken off, average players, alone / 2 / 3 / 4: 93, 68, 72, 78% with his standing cylinders, 97, 93, 97, 97% with the low ones (`Drink.Pieces`). His fights last 3:29, 3:58,
  3:53, 3:59, and nobody's wins move past what one set of fights does from the next: his health stays.
- **How far to trust it**: a cell moves by about a fifth from one set of fights to the next, and by 2 or 3 wins in 24.
- **Against the bosses of wave 20 only a minute's cost is fair to compare.** `bossfight.luau`, average player alone, wave 20, 438 a second (wave 17's hand, so
  its whole fights run too long): Broken T-Rex 102% of a bar a minute, Crystal T-Rex 91, Spider Queen 72, Red Queen 55; the Crystal Giant 47. And the two tools'
  players do not move alike: `bossfight`'s picks one of a few directions, `giant`'s looks for a whole way out, so the wave 20 bosses likely read too hard beside him.
  A real playtest has to close that gap; those bosses were left as they are.
- **What makes the order**, all of it on platforms only but for the shares: a blow takes 38% from the Crystal Giant (three down somebody), 48% from the Molten,
  55% from the last two (two down somebody). The Crystal rests 3 s alone, his lava is smaller and cools sooner, and **once his hand has struck, lava comes up twice under
  whoever it was at, while he still rests**; the Molten's once. The Molten's rings take 16% and his Lighthouse 30%, and both come less often. The Shattered and The
  Core have two blows on their way at one player, send a hand from fist to fist under the floor, and every fist and slab leaves a
  hole of lava for 13 or 14 s (dark again before a Collapse or a Lock). No warning is shorter than it was.
- **What makes a squad's fight** (nothing for one alone): beside a blow at one, lava comes up under one, two or three of the others; slabs drop two at once, four
  for four players; a hand of the last two holds 1.4, 1.7 and 2 times as long; and his health is, past what every boss gets from a squad (75% a head more), `Kind.Heads`:

  | | Alone | 2 | 3 | 4 |
  | --- | --- | --- | --- | --- |
  | Crystal | 1 | 1.15 | 1.2 | 1.25 |
  | Molten | 1 | 1.15 | 1.2 | 1.25 |
  | Shattered | 0.94 | 1.35 | 1.6 | 2.35 |
  | The Core | 0.85 | 1.17 | 1.33 | 1.54 |

  `run.luau` and `deep.luau` do not know `Heads`: a squad's giants last longer than they say.
- **The crowd there** is `DeepCore`'s `TIDE_ALIVE` (12 alone to 30 for four at 40, 6 to 15 at 100) with one more every 2 s (over the players
  standing): 0 to 2% of a full bar a minute. With the cap alone and another at once for each that dies, a squad's guns never left the crowd:
  four at 100 took 370% a minute and never finished him.
- **A way out**: 65 of over 35,000 fists, slabs and Cages of the last two still found somebody with none by the tool's finer cells (counted one set of numbers before
  these); each giant's check on the eight layouts finds none. The Core has no Cage in the cave, where one did.
- **Whoever keeps dry off the platforms** is struck every 2 to 4 s by all four (the check "one keeps dry off the platforms").
- **How long a player goes without a mark** (25 s at most was asked for): whoever has gone 14 s is next, with whatever reaches them
  (`Pick.Due`). Longer than 25 s nearly only over a stage of his own (a Drink, an Overload, a Lock, his fall): by squad and skill 0 to 10%
  of waits with the Crystal Giant, 0 to 3% with the Molten, 0 to 7% with the Shattered Giant (14% for four who shoot his hands off as fast as they come, 5% for three), 0 to 5% with The Core, 42 s the longest;
  outside those stages 7 waits in 188 fights, 29 s the longest. The Lighthouse, The Core's light and a blow the squad breaks off count
  as laid: until 2026-12-28 they did not, and the longest was 59 s.
- **Seconds of fire are the unit of whatever of theirs is broken**, kept as a share of their health (so it grows with the squad): a hand in
  a Drink about 5 (1.9%: with FIGHT.md's 4% the median player alone cannot break both in 12 s), a prism 3, a free hand 14, in a Lock 3, a
  Cage's finger 1.5, a slab 2.5, The Core's prism 5. Change his BaseMaxHealth and these move with it: set the shares again
  (`GiantCore.Crystal.Drink`, `Kinds/Molten`, `Kinds/Shattered`'s Tune).
- **NUKE ALL takes 25% of what he has**, a mega dap twice a super's share; neither ends him.
- **A blow is a share of the player's own health** (55%, two in a row down somebody; the Crystal Giant's 38%, the Molten's 48%, the Lighthouse 30%, rings 16%, drips
  35%, a prism 40%, a slab 30%), so the
  health levels do not outgrow them; armour still counts.
- **Not in these numbers**: how the real crowd fights (one common body stands in for all of it), the map's walls, a class's abilities, a player hiding, anybody meeting him for the first
  time.

## 9. The run

**The rules**, for one player on the starter guns who takes every card the pod brings (two every 5 waves, section
"The boss after 20 waves" below):

- **A body is worth more than one bullet.** A Basic takes 3 or 4 pistol shots in the first waves, and 0.3 s of a new Assault
  Rifle or Minigun, up to 0.9 by the end of its stretch. Only the shotgun's blast puts one down at once.
- **Each gun step comes as the gun held starts to lose the wave.** The Double Barrel after wave 3, the Assault Rifle
  after wave 9, the Starter Minigun after wave 17 (22 before 2026-12-25), for a player who buys nothing
  else. Health levels and abilities push each a wave or two later. The first boss is the Minigun's exam
  (the Rifle's until 2026-12-25), and what its Gold goes toward is chests and the stall.
- **A wave grows from seconds to over a minute and a half, in a saw's teeth**: about 6 s of fire at wave 1, 24 at 9, 13 at 10,
  44 at 22, 14 at 23, 49 at 45, 83 at 60.
- **Each boss lasts longer than the one before**: about 3, 4 and 5 minutes with the free guns, under half of what its
  20 waves took. The dearest paid gun shortens it to about a minute and a half, at its top level to about a minute.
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
how many blows of each enemy down a player, bare and built. Since 2026-12-17 the bosses, the pod and the events also
come by time ("The boss at any wave", below), so how fast the player is matters: `PACE` (0.5 a quick human, 1 the
model's own, 1.5 and up one taking their time) and `SKIP=1` (auto-skip) set it, and `TIME=0` brings everything by its
waves alone, as before.

On 2026-12-16, solo, crits and jackpots counted (the Basic's shots are without a crit; `TIME=0`, or a quick player
skipping, who meets the same bosses on the same waves):

| Wave | Bodies | Gun held | Basic: shots, seconds | Wave, seconds | Seconds a body | Bought after it |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 6 | Pistol | 3, 0.80 | 6 | 1.00 | |
| 3 | 14 | Pistol | 4, 1.20 | 19 | 1.33 | Double Barrel |
| 4 | 18 | Double Barrel | 1, 0 | 8 | 0.45 | |
| 9 | 38 | Double Barrel | 1, 0 | 24 | 0.63 | Assault Rifle |
| 10 | 42 | Assault Rifle | 3, 0.28 | 13 | 0.30 | |
| 15 | 62 | Assault Rifle | 5, 0.54 | 24 | 0.38 | |
| 20 | 82 | Assault Rifle | 7, 0.78 | 38 | 0.47 | |
| 22 | 90 | Assault Rifle | 8, 0.87 | 44 | 0.49 | Minigun |
| 23 | 94 | Minigun | 8, 0.29 | 14 | 0.15 | |
| 30 | 122 | Minigun | 13, 0.47 | 24 | 0.20 | |
| 45 | 182 | Minigun | 22, 0.74 | 49 | 0.27 | |
| 60 | 242 | Minigun | 29, 0.92 | 83 | 0.34 | |

| Boss, wave | Health, solo | Gun | Way there | No damage card | Average hand | Damage and Fire Rate first |
| --- | --- | --- | --- | --- | --- | --- |
| Spider Queen, 20 | 34,244 | Assault Rifle | 8:13 | 3:32 | 2:41 (0.33 of the way) | 1:54 |
| T-Rex, 40 | 238,526 | Minigun | 10:53 | 7:02 | 3:45 (0.35) | 3:04 |
| Spider Queen, 60 | 390,636 | Minigun | 21:14 | 10:48 | 4:39 (0.22) | 4:39 |

(The bosses' rows measured again on 2026-12-23, the Queen first; with the T-Rex first 2:47, 3:41 and 4:45.)

A party of four: 2:17, 3:09 and 3:52 with the average hand, the gun steps after waves 3, 10 and 26; of two 2:25, 3:21 and
4:08, after 3, 10 and 24. The dearest paid gun of the tier shortens the first boss to about 1:50 and the second to 1:20,
its top level to 1:23 and 1:03.

### The steps as spikes (2026-12-16)

**The user's rule**: every gun step is a big jump in power that the waves then wear down until the next one. Before, the
steps were 2.6, 1.6 and 1.4 times a body's seconds and nothing wore them off: a body took 0.43 s at wave 10 and 0.45 at 22.

- **The free guns jump**: kills a second on the wave each is bought, 5.3 times (Pistol to Double Barrel), 2.5 (Assault
  Rifle) and 4.6 (Minigun). Most of it is pierce (2, 2 and 4), which clears crowds and leaves a boss alone, the rest damage.
- **The waves' health climbs in four lines** (`RoundCore`'s `HEALTH`: 1 at wave 1, 1.45 at 4, 3.3 at 10, 12.5 at 23, 64 at
  60, where it was 1, 1.45, 2.35, 4.3 and 9.85), one a gun's stretch, steep enough to take the jump back by the next.
  **Its waves are the ones the steps are bought after**: move `GunsCore.LADDER_PRICES` and it moves.
- **Whatever deals a figure of its own must keep up.** An ability's damage is times `RoundCore.GetAbilityScale` (health over
  the old even line: 1.4 at wave 10, 2.9 at 23, 6.5 at 60), laid on in one place (`abilitiesArena`). Relics and tricks
  deal shares of a shot or of a body's health, events' blasts ride the wave's health: they follow alone.
- **One tough body is not a crowd.** The guns grew less on one body (1.8 and 3.1 times) than on a crowd, so the bosses,
  their summons and the events' bodies came down (T-Rex 5,100 to 3,300, Spider Queen 7,450 to 4,850, `LATER_BOSS_HEALTH`
  1.62 to 1.36, the events' a quarter): every boss keeps its minutes. An event's body is short work just after a step
  and long just before one (a Gold Zombie 2.1 s at wave 10, 5.5 at 22, 2.8 at 30): the spike again.
- The run to wave 60 is 52 minutes in the model (67 before).
- **A gun faster than the model's step** (0.05 s: the Minigun with any Fire Rate card) fired no faster in the tools until
  2026-12-16, so every late wave read a third too long. It shoots as often as it is due in a step now.

Enemy damage, a player's health and its levels and the wave rewards were left: a bare player stands 13 blows of a
Basic at wave 1 and 8 at wave 20, 4 and 2 of a boss (never 1, section 8), and a built one (every health level, the
average hand's armor) about twice that.

### GOOBER's loaners (2026-12-28)

A weapon that is not theirs for 15 s on waves 3, 8, 13, ... (PlanLoaner.md; Architecture.md, "GOOBER's loaners"): it kills about three
times as fast as the gun it stands in for, whichever gun, level, run weapon level and wave.

- **`LoanerCore.ROWS`, one row a weapon**: how hard it hits as somebody's own (`Own`) and with its loan's passives on (`Lent`), on few
  monsters, many and one tough one. A loan's damage is the own gun's worth over the lent one's, times the own gun's level
  (`LoanerCore.DamageOf`), never less than the weapon's own: a Shark Launcher on wave 3 is a Shark Launcher. The worth is a share of the
  damage a weapon needs for so many kills a second, so 36 rows stand for all 1,260 pairs.
- **The passives come first**: a Pistol at a hundred times its damage still kills one body a shot. Pierce, pellets, area and rate were
  raised until each weapon could kill most of what a wave of 60 brings; the rest is damage.
- **Measured** (`tools/lune/loaners.sh`; crowds of 10 to 60 on waves 3 to 43, the gun at its first and top levels and at three times that):
  every pair kills at least twice as fast, or 80% of what comes as it comes. In the middle of all pairs it is 4 times with 10 alive and 6 with 60:
  a player stands still in the tool, and where the gun replaced already kills all that comes nothing beats it. The closest are the Whip, whose
  reach never grows (`WhipCore`), and the Flare Gun, one body a shot.
- **A weapon added or changed, the waves' health or `EnemiesCore`'s bodies**: `WRITE=1 lune run tools/lune/loaners.luau "$PWD" rows`, its lines into
  `ROWS`, then `loaners.sh`. A row with no `Lent` keeps a weapon out of the draw.
- The runs of `run.luau`, `deep.luau` and `economy.luau` have no loaners in them: 15 s in 5 waves shorten those waves and pay nothing of
  their own (a wave's Gold is its bodies').

### Weapon levels and deeper Gems (2026-12-19)

**The user's two complaints**: Gems an hour fell the deeper a run went, which is no reason to go deeper, and the Gold of a
late run should still buy power. Measured with `tools/lune/deep.luau` (every way a player grows counted: the pod's and the
stall's cards, relics from chests, boss chests and the stall, a class's casts; a solo quick player who buys everything),
today's rules to wave 200: a Basic took 0.43 s at wave 60, 0.70 at 100 and 0.98 at 150; Gems an hour were 2,800 over
waves 1 to 20, 1,450 over 60 to 100 and 890 over 150 to 200; Gold did not pile up for a buyer (chests 1.75M of 4.0M).

- **Run weapon levels** (these prices until 2026-12-27; now "The Gold past the ladder" below) (`GunsCore.RunLevelPrice`, `WeaponService`'s `buyLevel`): past the ladder's top the HUD's weapon
  card sells DAMAGE +6%, +12%, ... of the gun in hand for the rest of the run, the n-th for 100,000 + 300 n² Gold. Measured
  over five runs (`PLAY_SEED` 1 to 5) against the same player with no levels: the first is bought about wave 106 by a
  player buying the chests and the stall as they come, so the first hundred waves are as they were (the boss at 100 5.9
  minutes, a Basic 0.63 s); after it a Basic holds about wave 100's (0.66 s at 150, 0.59 at 200, where it drifted to 0.79
  and 0.74), and the bosses at 160 and 200 take 20 and 34 minutes (23 and 38). Relics at wave 200: 74 (93), a player's
  choice between them. **The first price was 50,000 for a day**: the tool then left the Greed card's share of kill Gold out
  (the game pays it on kills and clears), and with it counted the first level came at wave 74 and waves 100 to 200 went
  easier than wave 100 (0.51 s). Levels sold from the ladder's top at 30 n² were refused: bosses 59 to 99 fell to 2.6 to
  5.6 minutes and chests to a fifteenth. **Saving for one is no shortcut**: a saver (`SAVER=1`) gets the first at wave 56
  but gives up the relics and ends far weaker (a Basic 1.0 s at 200, its boss 57 minutes). **Potions keep their own
  share** (section 19): a Common Gold Hunter or a Mythic Fast Shots still first buys about 106, three Gold Hunters
  (Epic, Rare, Common) about 105; only three Mythic ones bring it to 71.
- **Deeper pays more** (`RoundCore.GetWaveGems`): past wave 20 a wave pays 6 x (its bodies / wave 20's)^0.75, 3% more for
  every boss the run has beaten; the boss's own 74 stays. A run to 45 pays 641 (567 before), to 100 2,273 (1,589), to 200
  8,591 (5,969), and the hour at wave 150 to 200 1,715 Gems, about a run to 45's (1,811) where it was half (one run,
  before the Greed recount; over five runs since, with the levels: 607, 2,212 and 8,372, 2,023 Gems an hour at 200). The bodies'
  own growth (power 1) overshot: deep play paid 2 to 4 times a short run's hour. Section 18's players: a new one (wave
  12) and a regular (25) earn the same, a good one (45) about 5% more a day; nothing else was lowered for it, as the
  levels alone cut a deep run's Gems (5,969 -> 4,983 by 200: faster waves see fewer events, which come by time).
- DOUBLE YOUR GEMS' tiers (section 18) keep a deep run's doubling from being a pack's worth for 33 Robux.

### The Gold past the ladder (2026-12-27)

A new player on the weapon card after the Minigun: "this price jump from 3500 is a lot, only for a 6% damage increase"
($100,300, DAMAGE +6%). They were right. The card came up at wave 17, a player has made about 30,000 Gold by wave 30,
and the first level was bought about wave 60 to 75: a regular (wave 25) or a good player (45) never could. A chest gave
65 to 80 times the damage a Gold at wave 30, 4 times at 100. And since chests went to half price without a climb
(2026-12-25) late bosses had stopped lasting: 4 minutes at wave 200 where the old prices gave 20 (188 relics
against 73). **The levels and the relics' prices are one balance**, so both changed together:

- **Weapon levels follow the ladder**: +10% of the gun's own damage each (added, never multiplied by each other), 10,000
  Gold and 1.8 times more each (10,000, 18,000, 32,400, 58,300, 105,000), then from the 6th 166,500 + 500 n²: 5/3 of the
  old price for 5/3 of the old damage, so Gold with no end always has something to buy and late Gold buys what it did.
- **A relic climbs past wave 40** (`ChestsCore.RelicClimb`): its price in waves of Gold, once more for every 30 waves (2 times at
  70, 3 at 100, 6.3 at 200), in a chest and on the stall's counter alike. To wave 40 nothing moved. What a relic sells
  for does not climb. Cards (they have a most), one-use abilities and the dice keep their prices.
- **The card from the second level on reads DAMAGE, +10% → +20%**: a bare total read as what the buy adds.

Ten runs each (`PLAY_SEED` 1 to 10, the Spider Cave, medians, minutes a boss takes):

| Player | Prices | 40 | 60 | 100 | 140 | 200 | 240 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| The free guns, solo | before | 1.9 | 2.8 | 3.1 | 3.2 | 3.8 | 4.0 |
| | now | 1.6 | 2.4 | 3.6 | 5.5 | 11.7 | 20.1 |
| The same, chests always first (`BUYER=chests`) | before | 1.9 | 2.5 | 2.9 | 3.5 | 4.0 | 4.5 |
| | now | 1.7 | 2.5 | 3.8 | 5.8 | 11.7 | 19.1 |
| Four of them | before | 1.6 | 2.4 | 2.6 | 2.6 | 3.2 | 3.4 |
| | now | 1.4 | 2.0 | 3.1 | 4.6 | 9.6 | 16.4 |
| The best without Robux (no boss set) | before | 0.7 | 0.7 | 0.8 | 0.8 | 0.9 | 0.8 |
| | now | 0.6 | 0.7 | 0.8 | 0.9 | 1.3 | 1.9 |

The first level comes at wave 28 (62 before); 5 by wave 100 and 16 by 200 (3 and 17). Relics at wave 200: 81 (156).

- **Refused**: levels that multiply each other with the old price as their most (bosses got shorter with depth: 1.1 to
  2.3 minutes at 200); the same with no most (about 1.4 million Gold unspent on the best kit); a climb every 60 or 120 waves (6.8 and
  4.8 minutes at 200) and every 15 (14.0). One run moves a boss by half either way: never judge by three.
- **`deep.luau` was wrong and is mended**: it added a level to the Damage cards, where the game multiplies the lot. It also
  buys a relic now only while that is the better buy a Gold (`BUYER=even`), as a player who reads the card would.
- **To watch**: nobody has played it. Half the relics late is also half the armour and healing they bring (the tool's
  player is never hurt). A Legendary on the counter at wave 200 is 910,000, worse than three levels; at 100 it is 121,000, a real choice. The best kit
  still has no wall by wave 240. The tables of "The highest wave" below are from before the half price and this.

### After wave 20 (2026-12-28, UNTESTED: every number here is a tool's, nobody has played it)

What staying does to a run on the Spider Cave and the Fossil Dig (PlanDeep.md; `DeepCore`; off in the live game). Asked for: bosses on
waves 20, 40, 60, 80 and 100 exactly, no longer way there for a slow player, harder at every stay, no wave over about 90 s, and
staying to pay clearly more. "Before" is the game with the gate off, which is the game as it was.

**The bosses' waves and the way there**, one player with the average hand and no relics (`MAP=SpiderCave PACE=... run.luau 1 40
none`, `DEEP=1` for after; the pace is times the model's seconds, the user's own run was 0.4):

| Pace | 1st boss before | after | 2nd boss before | after |
| --- | --- | --- | --- | --- |
| 0.5 | wave 20, 4:10 | wave 20, 4:07 | wave 40, 5:47 more | wave 40, 8:56 more |
| 1 | wave 18, 5:59 | wave 20, 6:34 | wave 38, 8:26 | wave 40, 14:37 |
| 2 | wave 14, 6:42 | wave 20, 8:15 | wave 30, 9:12 | wave 40, 15:27 |
| 3 | wave 11, 7:01 | wave 20, 9:44 | wave 24, 9:44 | wave 40, 19:52 |

- **A slow player's waves are smaller, each body worth as much more** (`DeepCore.WaveShare`, `RoundService`'s `sizeForPace`): on the real
  RoundService (`deepwaves.luau`) a player three times slower than the model meets 13 of wave 10's 36 bodies, 30 of 82 at 20 and 96
  of 242 at 60, for the same Gold within a tenth, and is at each boss in 8.2, 15.2, 16.9, 19.5 and 26.7 minutes.
- **How hard**: the bodies' health x2, 3, 4.05, 5.06 and 5.06 by stay and their damage +25, 35, 45, 55 and 55%, on top of the wave's own; the
  crowd hunts one, two, then three difficulties cleverer and the fight is paced none, one, one, two and two harder. Never a boss's blows.
- **How long a wave is** for who buys relics, cards and levels (`DEEP=1 SKIP=0 WAVES=1 deep.luau 130 free A`, two runs at each pace): the longest up to wave 100
  is 70 s at pace 0.5, 62 to 74 at 1 and 70 to 72 at 2, and no way to a boss is over 16.7 minutes but the last at pace 2 (19.7).
  Who stops buying is not held to it: with cards alone and 200,000 Gold unspent, wave 61 takes 143 s at pace 1.
- **The first five waves after a stay hit hardest** (`DeepCore.Surge`: half as many bodies more and, at the first stay, half as much health more, a quarter at the others; a
  tenth of it less each wave). The Minigun comes at wave 18, so the waves before the first boss were the easiest of the run and wave
  21 was easier than 17. One player standing still with the average hand (`run.luau 1 101 none` at `PACE=0.5`): bodies, how many get to them
  (the share), and the health their blows take in all, the stay's extra damage in it:

| Wave | Before | With the stay's health | And the surge (as it is) |
| --- | --- | --- | --- |
| 17 | 70, 15 (22%), 187 | the same | the same |
| 19 | 78, 4 (5%), 0 | the same | the same |
| 20 | 82, 5 (6%), 0 | the same | the same |
| 21 | 86, 4 (5%), 0 | 86, 13 (15%), 164 | 129, 21 (16%), 406 |
| 25 | 102, 10 (10%), 110 | 102, 18 (18%), 318 | 112, 18 (16%), 413 |
| 40 | 162, 26 (16%), 469 | 162, 36 (22%), 1,295 | the same |
| 41 | 166, 25 (15%), 478 | 144, 35 (24%), 2,200 | 196, 51 (26%), 3,777 |
| 45 | 182, 33 (18%), 644 | 113, 25 (22%), 1,734 | 113, 25 (22%), 1,853 |
| 60 | 242, 44 (18%), 1,516 | 80, 20 (25%), 2,648 | 78, 20 (26%), 2,569 |
| 61 | 246, 47 (19%), 1,573 | 74, 19 (26%), 3,952 | 92, 24 (26%), 5,760 |
| 81 | 326, 68 (21%), 3,853 | 98, 28 (29%), 11,295 | 98, 28 (29%), 13,864 |
| 101 | 406, 81 (20%), 7,607 | 122, 33 (27%), 22,467 | not run to its end |

  **From wave 41 on, a player who stands still takes about eight times what the game before dealt them (478 -> 3,777): after the Gems this is the first number to look at in a
  playtest.**
  **The share does not go up with more bodies**: it stops at about a quarter however many come (tried: 0.6 to 2 times the bodies, 1.3 times as fast, 1.5 times
  as tough), as the pour (20 a second) is quicker than any gun. How many get there and what they take does, so that is what the surge is set on.

- **Past 100** each wave has 1.06 times the last one's health on top: at pace 1 the longest of waves 101 to 120 is 84 to 110 s, at 2 175 to 179. It is meant to end every run.

**What staying pays** (these multipliers until "What a giant pays", below). At first x1.5 to 3.5 on the waves' Gems, and it was refused: the waves take longer, so the hour to wave 40 paid 2,862
Gems where going home at 20 paid 3,078. Now x2.5, 3, 3.5, 4 and 4.5 (`economy.luau`, home by pod each time, 0.6 of the model's seconds):

| Home at wave | Before: minutes, Gems, an hour | After |
| --- | --- | --- |
| 20 | 8.0, 414, 3,119 | 8.1, 414, 3,078 |
| 25 | 8.9, 476, 3,193 | 9.6, 536, 3,349 |
| 40 | 17.7, 963, 3,273 | 23.7, 1,461, 3,704 |
| 60 | 34.9, 1,843, 3,166 | 47.3, 3,409, 4,320 |

A quick solo buyer to wave 100 (`deep.luau`, three runs): 2,262 to 2,311 Gems in 41 to 46 minutes before, 5,946 to 5,982 in 67 to 72 after; the last forty
waves' hour 3,274 to 3,886 -> 6,109 to 6,373, **about twice a run to 20's**: the first thing to lower if good players make too much. Section 18's players an
hour of runs: new 1,137 -> 1,106, regular (wave 25) 2,239 -> 2,355, good (45) 2,997 -> 3,498.

**The Crystal Giant at 40** on the gun alone: 5:08 solo at the average hand, 4:10 for four (the Queen there took 2:45 and 2:13); 2 to 3 minutes for who
bought relics. Molten, Shattered and the Core are not in these tables.

- The model a squad is set against (`DeepCore`'s `MODEL`) is `run.luau`'s to wave 20 and `deep.luau`'s past it: measure it again (its comment says how) after changing
  the bodies' health.
- Not in any of it: the lava's burn, the bursts under players, the floor lost to lava, the cleverer crowd. All of them only make it harder.

### What a giant pays (2026-12-28, UNTESTED: a tool's numbers, not played)

The giants drop no equipment yet, so the user asked for more Gems "because of the difficulty", and for a deep run's double hour to stay "balanced so the
difficulty pays the price". A giant paid a boss's 74 times his stage's multiplier. Now each has his own (`RoundCore`'s `GIANT_GEMS`), never multiplied, and the waves'
multiplier came down for it (`DeepCore`'s `GEMS` 2.5, 3, 3.5, 4, 4.5 -> 2, 2.4, 2.8, 3.2, 3.6). Bosses at wave 20 still pay 74. Difficulty, passes and friends raise all of it as ever.

| Giant | Gems before | now | His fight, normal player alone | Gems a minute of it, before | now | The waves before him, a minute, before | now |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Crystal Giant (40) | 185 | 450 | 3:34 | 52 | 126 | 121 | 98 |
| Molten Giant (60) | 222 | 550 | 4:43 | 47 | 117 | 91 | 75 |
| Shattered Giant (80) | 259 | 750 | 5:01 | 52 | 149 | 85 | 70 |
| The Core (100) | 296 | 1,000 | 4:30 at most | 66 | 222 | 113 | 93 |

(`deep.luau` with `DEEP=1`, the cave, three runs, medians: a quick buyer, the monsters' old calendar. The fights are section 8's.) **Before, every giant paid about half of what the waves
round him did.**

| Gems an hour | Before | Now |
| --- | --- | --- |
| Waves 1 to 20, the quick buyer | 3,275 | 3,275 |
| Waves 60 to 100, the same | 5,864 (1.8 times) | 6,832 (2.1 times) |
| Home at 20 (`economy.luau`, pace 0.6, lobby counted) | 3,078 | 3,197 |
| Home at 40 | 3,611 | 4,058 |
| Home at 60 | 4,231 | 4,743 |
| Runs of a new player (wave 12) | 1,106 | 1,184 |
| Of a regular (25) | 2,207 | 2,128 |
| Of a good one (45) | 3,284 | 3,561 |

With the gate off (the live game) the same three: 1,137 -> 1,184, 2,239 -> 2,208 and 2,997 -> 2,891, all of it from the new calendar of monsters.

**Who loses to a giant** keeps the waves' Gems but not the pods' bonus (20% a boss) nor the missions' prize (100 on Normal; the quick buyer above):

| | Went home before him | Lost to him | Beat him and went home |
| --- | --- | --- | --- |
| Crystal Giant | 378 at 4 min | 570 at 8 | 1,606 at 11 |
| Molten Giant | 1,606 at 11 | 1,740 at 20 | 3,895 at 24 |
| Shattered Giant | 3,895 at 24 | 3,414 at 39 | 7,795 at 44 |
| The Core | 7,795 at 44 | 5,719 at 59 | 13,824 at 64 |

**What trying him pays** (section 8's wins in 24 on the table above: the Gems expected of trying, and an hour of it). The minutes and Gems are the lone quick
buyer's for every row, whatever the squad or the skill: read them against each other, not as anybody's income.

| | Going home before him | | Alone | 2 | 3 | 4 |
| --- | --- | --- | --- | --- | --- | --- |
| Shattered Giant | 3,895, 9,738 an hour | new | 5 wins: 4,327, 6,483 an hour | 20 wins: 7,065, 9,820 an hour | 23 wins: 7,612, 10,430 an hour | 24 wins: 7,795, 10,630 an hour |
|  |  | average | 20 wins: 7,065, 9,820 an hour | 24 wins: 7,795, 10,630 an hour | 24 wins: 7,795, 10,630 an hour | 24 wins: 7,795, 10,630 an hour |
|  |  | good | 24 wins: 7,795, 10,630 an hour | 24 wins: 7,795, 10,630 an hour | 24 wins: 7,795, 10,630 an hour | 24 wins: 7,795, 10,630 an hour |
| The Core | 7,795, 10,630 an hour | new | 1 win: 6,057, 6,138 an hour | 2 wins: 6,394, 6,457 an hour | 1 win: 6,057, 6,138 an hour | 1.5 wins: 6,226, 6,298 an hour |
|  |  | average | 10.5 wins: 9,265, 9,085 an hour | 12 wins: 9,771, 9,533 an hour | 10.5 wins: 9,265, 9,085 an hour | 11.5 wins: 9,603, 9,385 an hour |
|  |  | good | 23 wins: 13,486, 12,685 an hour | 20 wins: 12,473, 11,848 an hour | 15.5 wins: 10,953, 10,561 an hour | 14.5 wins: 10,616, 10,270 an hour |

Trying beats going home from about 20 wins in 24 against the Shattered Giant and 16 against The Core: average players lose by trying The Core, good ones gain alone and by two; a good
squad of three or four is about level. An average player alone is about level against the Shattered Giant, average and good squads gain.

- **The risk is real**: losing to the Shattered Giant or The Core leaves less than going home before him.
- **To watch**: whoever beats all five and goes home makes 13,824 in about an hour (11,840 before), since the pods' bonus is 100% by then: far over "double". The median player beats The
  Core two times in five. If good squads beat it often, lower the pods' bonus past the third boss before the giants' Gems.
- The pod's KEEP GOING says it: "Tougher waves: x2 Gems. Next boss: 450 Gems, then home with +40%", by the run's difficulty.

### The highest wave (2026-12-22)

**Everything a player can carry, counted** (`tools/lune/deep.luau`, its settings in its header): the ladder's guns at
their loadout level and the tier 4 gun picked (`GUN4`, `LOADOUT_LEVEL`), the class and its level (the Lich's Doom on a
boss too: +15%), the Tyrant set played beside the gun and the pieces' stats (`SET`, `EQUIP`), the potions drunk, the
pod's and the stall's cards, every relic chest, the stall, the run weapon levels, the squad (`PLAYERS`) and the Robux
bought in a run (`MYTHIC_CHEST`, `GOLD_PACKS`, `NUKE`), on Fossil Dig, where every squad is sent (the T-Rex its only
boss). A quick player skipping (`PACE` 0.5), who never moves and is never hurt, so how many blows down them is printed
beside. **Bosses are the wall**: a wave is short to the end (never quicker than its bodies spawn), while a boss's health
grows 1.36 times every 20 waves on top of the waves'. The ceiling is where a boss fight passes 30 and 60 minutes, over
four draws of the run's luck (`PLAY_SEED` 1, 2, 3, 7: which relics and cards turn up moves it by about 80 waves):

| Player, solo | Kit | 30 minute boss | 60 minute boss | Hours to wave 400 |
| --- | --- | --- | --- | --- |
| Today's usual | Human level 1, the free ladder at level 1 | 200 | 240 | 38 |
| The best without Robux | Laser Cannon (black market shards), every ladder gun at level 6, Lich level 6 played well, the Tyrant set and the Bravo Pack, two Mythic Gold Hunters (the free slot and level 150's) | 360 to past 400 | about 400 to 470 | 7 to 9 |
| The best with Robux before the run (stays on the boards) | the same with the Shark Launcher at level 6 and a third Mythic Gold Hunter (the slot pass) | 380 to 460 | 400 to 500 | 6.5 to 7 |
| Robux in the run too (off the boards) | the same, a Mythic Chest and a $99,999 pack at every rest, every boss nuked | none | none | 4.5 (about 15,000 Robux to 600) |

- **A squad of four went no further** (the best with Robux: 30 minutes at 420 against 440 solo, wave 400 in 13 hours
  against 6.5): every player's Gold was a share of a wave 2.5 times the size, so fewer levels and relics, and a wave of
  2.5 times the bodies took as long to spawn. **Since the evening of 2026-12-22 a squad's wave is a whole solo wave a
  player, poured in as much faster** ("How a squad shares a run"): each player of four is as strong as one alone, and the
  boss at wave 400 takes 20 minutes against 25 alone, with either kit (as it was, 42 with Robux and 97 without); wave
  400 in 6.6 hours. A boss's share per extra player (75%) was tried lower instead: 30% fixed the kit with Robux (23
  minutes) but left the one without far behind (34), its players still poorer than one alone.
- **Survival is the other wall, and it is printed, not played**: on Hell (no mercy) from wave 300 two T-Rex blows and
  three of a Heavy down the best player (345 health, armour at its 60%), so a boss fight of half an hour wants every
  warning dodged. A down in a squad is stood up at the wave's end; solo it ends the run but for a bought revive.
- **Gems**: the best player with Robux before the run earns about 5,000 Gems an hour on Normal all the way down (wave 300
  in 3:14 pays 16,718; Hell 50,000), twice a run to 45, so deep play pays (section 18); its doubling is the 999 tier.
- Left out, each of them more reach: the class's abilities and ultimate and the set's tricks on a boss (the gun and
  Doom alone), the relics `relics.luau` does not play (Red Moon, Boom Barrel, Ghost Lamp, Poison Flower,
  Toxic Crystal, Bug Jar, Bitten Coin and Purse, Dragon Gold), the one-use abilities of the stall and the Mythic Chest,
  redeals and the dice. A boss's harder moves than its BaseDamage are left out of the blows.
- **The Brood set cannot be had today**: the Spider Queen is a boss only on Baseplate, and the lobby sends nobody
  there (`MapsCore`).

### What a party's bots are worth (2026-12-31)

Each bot's share is 0.15 of its player's fire (`BotsService`'s `SHARE`, the user's; 0.1 before, and for each of Bravo's four). Measured with
`tools/lune/bots.luau`: **three together deal 26 to 28% of what their player does** (19 to 21% at 0.1), with Bravo's four too 47 to 49%. Their player's
Damage card and equipment are in that share already and are not laid on it again (`TGunner.IsPlain`): before, +100% made each bot worth twice as much. A real friend as good as the player deals 100%, but brings
a wave of their own; bots bring none, so three of them are a run about a quarter easier than alone, and pay nothing more. Three cast 9 to 12 abilities in 80 s
between them, at 0.4 of the damage and 0.6 of the healing. Not measured: how many waves further a solo player gets with them.

### How a squad shares a run (2026-12-22)

**The user's rule**: a squad never makes more Gold in a run just for having teammates. So Gold is shared out, never made.
Before, everything a kill pays went to whoever landed the last bullet: a friend half as good made 27,000 Gold to wave 45
beside 61,000, and bought the Minigun 11 waves later. `Utils/squadShare` holds the rules and the numbers.

- **A kill's Gold**: 20% goes to a teammate who is behind (25% between two, 30% between three), the killer keeps the rest.
  Behind is having made less than 60% of the killer's Gold off kills this run (`BEHIND`), so a weaker friend keeps all of
  their own kills, is held near 60% of the best and never passes them, and players as good as each other keep their own.
  **It was 90% and 30 / 40 / 50% until the same day's evening** (the user's: the killer was left with too little over the
  friend: one half as good ended with 88% of the best's Gold; now 63%, the Minigun bought 5 waves after the best, not 11).
  The coins add up to the kill's Gold every time. Alone, nothing changes, to the coin.
- **Who has a part**: a teammate standing who landed a blow, or healed a teammate, in the last 12 s (`FIGHT_SECONDS`).
  Down, idle or gone home: nothing. Somebody who comes in part way starts level with whoever has made least.
- **What passives and luck add stays the killer's** (Gold from kills, a jackpot's extra): nobody is ever paid by a
  teammate's passives, and nobody's passives multiply what they are given.
- **A squad's wave is a whole solo wave a player** (`RoundCore.COUNT_PER_EXTRA_PLAYER` 1, 0.5 before; poured in as much
  faster, `GetSquadScale`), so every player of an even squad kills and earns what a solo player does, never more, and
  their guns together on a boss carry them a little further than alone (section 9, "The highest wave"). It is sized for
  the players playing (`squadShare.Squad`): one who has landed no blow and healed nobody for 3 minutes (longer than a rest
  at the stall) counts for nothing, so idle friends bring no bigger waves to farm.
- **Whoever does all the killing makes at least what they would alone**: a squad's wave brings 2, 3 and 4 times a solo
  one's bodies, and 0.8, 0.75 and 0.7 of those are 1.6, 2.25 and 2.8. Never raise a share past 1 - 1 / those. So a
  carry beside a friend who plays but kills little is paid for the friend's bodies: 87,081 to wave 45 beside one firing
  now and then, against 56,991 alone (the squad's sum still two solo runs).
- **A boss's own Gold** (250, 488 at wave 20) is split evenly among everybody with a tenth of a fair share of its damage
  (heals counted), down or not. It was the last bullet's.
- **Shards and orders are the killer's alone**: each player of a squad kills what a solo player does (a squad's wave is a
  whole solo one a player), so a part of a teammate's put a squad over a solo player's shards an hour (four players 36%
  more, `run.luau 4 45 none`). Tried and taken out on 2026-12-22.
- **A boss's chest**: healing a teammate under a boss counts for the healer's grade, 0.1 of a fair share for each whole
  health bar really given back, 0.5 at most (`ChestsCore.Tune.HEAL_BAR`, `HEAL_MOST`): alone it is the Rare chest,
  and the Legendary still asks for half a fair share of damage. Nobody else's grade moves, and the chest's Gold still goes
  by the damage alone.
- **A friend adds 10% Gems** (5% before; `ShopCore.FRIEND_GEMS`), shown as FRIEND BOOST on the results and on EXTRACTED's
  RUN GEMS.

`lune run tools/lune/squad.luau "$PWD"` plays all of it on the real services (10,000 kills to the coin, idle, down,
leaving, coming in late) and then runs to wave 45, each player buying the next gun step as the Gold is there. Skill is
kills a second with the same gun, against the best's:

| Squad | Player | Gold, the killer keeping it all | Shared | Gun steps after waves, keeping all | Shared |
| --- | --- | --- | --- | --- | --- |
| Alone | 1 | 56,991 | 56,991 | 3, 9, 22 | the same |
| Two alike | each | 56,429 | 56,429 | 3, 9, 22 | the same |
| Two | 1 | 78,665 | 69,350 | 3, 8, 20 | 3, 8, 21 |
| | 0.5 | 34,192 | 43,508 | 3, 10, 31 | 3, 10, 26 |
| Two | 1 | 89,615 | 69,951 | 3, 8, 19 | 3, 8, 21 |
| | 0.33 | 23,243 | 42,906 | 4, 12, 36 | 3, 10, 26 |
| Two, one idle | 1 | 106,782 | 106,782 | 2, 7, 17 | the same |
| Two, one firing now and then | 1 | 106,233 | 87,081 | 2, 7, 17 | 3, 7, 19 |
| | 0.02 | 6,625 | 25,776 | 5, 18 | 4, 12, 31 |
| Three alike | each | 56,241 | 56,241 | 3, 9, 22 | the same |
| Three | 1, 1 | 74,721 | 64,459 | 3, 8, 20 | 3, 8, 21 |
| | 0.33 | 19,282 | 39,805 | 4, 13, 38 | 3, 10, 26 |
| Four alike | each | 56,147 | 56,147 | 3, 9, 22 | the same |
| Four | 1, 1, 1 | 68,924 | 62,042 | 3, 8, 21 | 3, 8, 22 |
| | 0.33 | 17,818 | 38,465 | 4, 13, 39 | 3, 10, 26 |

(On the evening of 2026-12-22, a squad's wave a whole solo one a player, `BEHIND` 0.6, shares 20 / 25 / 30%. `squad.luau`
plays a friend who stopped playing as idle all run, so "one idle" still shows the squad's wave: in the game they drop out
of its size after 3 minutes.) The squad's sum is the same keeping all and shared in every row. **Shards an hour**: with no
assist, every player of a squad gets what a solo player does to the shard (`run.luau <players> 45 none`: 53.4 Basic to
wave 45 alone, 64.0 a player of two and 72.6 of four with the old assists). Before that day's evening:

| Players | To wave 25, before | Now | To wave 45, before | Now | Gems an hour, strangers | All friends, before | Now |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 250 | 250 | 374 | 374 | 1,053 | | |
| 2 | 197 | 237 | 308 | 369 | 1,146 | 1,203 | 1,261 |
| 3 | 178 | 231 | 278 | 360 | 1,169 | 1,286 | 1,403 |
| 4 | 172 | 233 | 269 | 365 | 1,208 | 1,389 | 1,570 |

(Gems: the waves' alone.)

**What the tool does not show:** a good player beside a weaker friend makes less than before, and less than alone (47,000
against 57,000): what the friend's own kills would have paid them alone. Real skill is not one number, and a class that
gathers crowds for others to kill is a weaker player here. Nobody is ever down in the runs, and a player down for
long has no part meanwhile. How much a Witch really heals under a boss is not measured: 0.1 a bar is a guess. The
ultimate's charge is still the killer's alone. None of it has been played by a real squad.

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

1. **Bodies** (`RoundCore`'s `HEALTH` and counts, `Data/Enemies` health), read off `run.luau`'s wave seconds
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
- **Lifesteal pays by the kill**, so tougher bodies weaken it, but faster guns more than make up for it. Cut on
  2026-12-17 (Value 2 -> 0.4, the potions kept at 2 through `PotionValue`): the pod's 2.5x pick scale had made a Common
  card 5 a kill, and the guns kill about twice as fast as when it was measured. Solo to wave 45, a player who never
  moves (`run.luau` with the stat set by hand):

  | Cards | Downs |
  | --- | --- |
  | none | 57 |
  | Lifesteal, one average card at Value 2 (6 a kill) / two (12) | 0.7 / 0 |
  | Lifesteal, one at Value 0.4 (1.2 a kill) / two (2.4) | 39 / 21 |
  | Armor, one (18%) / two (35%) | 44 / 31 |
  | Regeneration, one (+6 a second) / two (+12) | 54 / 53 |

  Lifesteal is still the strongest of the three, never immortal. Regeneration does almost nothing in a fight: it waits for
  4 s unhurt (`CharacterService`'s `REGEN_DELAY_SECONDS`), which a wave rarely gives. Left for now.
- **The Gold that outlasts the ladder is large**: 19,400 by wave 30 and 52,000 by wave 45 against about 5,250 for the
  ladder and 800 for every health level. Abilities, whose price climbs with each cast (section 7), and redeals are what
  it goes on.

**Survive a Million Monkeys, for scale** (measured in game on 2026-11-27, and its weapon pages): the Pistol deals 18 a
shot and 45 a second, the first monkey takes 4 shots and a big one 12; waves 1 to 5 bring 5, 7, 7, 9 and 12; a kill
pays 10 (a big one 15, a bomber 12); the gun steps cost 150, 750 and 2,500, the last bought about wave 20; each tier's
free gun deals 45, 100, 186 and 605 a second; a health level costs 10 more each time, from 10.

### Fewer, slower monsters to start (2026-12-25)

A player: Guard the Drill on Normal "spawns in so many enemies when u auto skip its unplayable"; the user: it is the
early game. It was auto-skip in every mission: the next wave opens with the last one still up, and on the Pistol two
or three waves pile up before the second gun can be bought.

- **Waves 1 to 13 bring 5, 7, 8, 10, 13, 17, 21, 26, 31, 36, 41, 46 and 52** (`RoundCore`'s `OPENING_COUNTS`; 6 to 54, 4
  more a wave, before), and from 14 (58) on the line is as it was. Survive a Million Monkeys brings 5, 7, 7, 9, 12, 16, 17,
  21, 22, 28, 29, 36, 39, read off its waves and again off its body count on screen, which had about 24 alive as wave 6
  opened for a slow player skipping.
- **Monsters start at 0.8 of their speed** and climb evenly to all of it by wave 10 (`OPENING_SPEED`).
- **Skipping is never held back for the crowd** (the user's: the big swarms are the game).

A player who stands still on the free guns and auto-skips, no abilities, in the Spider Cave with the drill (six seeds):

| Pace | Alive as waves 4, 6, 8, 10 open | Second gun | Downs by wave 14 | Health lost |
| --- | --- | --- | --- | --- |
| 1, before | 17, 49, 5, 31 | 44 s | 1.8 | 353 |
| 1, now | 8, 20, 1, 19 | 33 s | 1.0 | 315 |
| 0.75, before | 13, 42, 3, 18 | 35 s | 1.0 | 194 |
| 0.75, now | 5, 0, 0, 0 | 25 s | 0 | 28 |

- **Pouring a wave in over 7 s, as that game does, was tried and left out**: with these waves it took the 0.75 player from 0
  downs to 0.2, and from 50 health lost to 136 (at the old gun prices): new ones keep coming while the old are up.
- **The Rifle costs 1,000 Gold (1,100)**: fewer early kills left it a wave late; it is back after wave 9. The Minigun's price is
  the next section's.

- **`run.luau SKIP=1` cannot show this**: it takes each wave as dead before the next opens. The table is from a crowd kept
  going from wave to wave. Not playtested.

### A new player's first three runs (2026-12-28, the user's; numbers unmeasured)

Live saves, 72 hours, new players alone: 244 first runs, 68 ended by a fall, 45 of those by wave 9; of 29 who tried
again, 16 fell again. So in a player's first 3 real runs (`NewcomerCore`, kept as `TProfile.EarlyRuns`; PLAY AGAIN is the
next one, coming in late or back into the same run is none):

- **Waves 3 to 9 are softer**: 0.8 of the bodies and 0.7 of every blow to wave 7, then evenly back to the whole at 10.
  Bodies only when everybody in the run is new (`newcomers.AreAll`); blows on whoever is.
- **Such a wave pays the same Gold** (`RoundService`'s `bodyWorth`): fewer bodies on their own would bring the second gun
  later. The part of a coin a kill leaves is paid by the next.
- **The first time nobody is left standing, the whole squad gets back up by itself, free** (alone too; the user, the same day:
  "it should also work in a squad, only if all the players die"): once a run, with one new player in it or more, the
  results' own revive and its blasts (which kill the crowd and spare a boss), 1 s after the last fall. A boss does not
  finish the body that falls last (`newcomers.HasChance`): its scene held them
  down 17 s with the paid REVIVE on the screen. One it is finishing already breaks out. It raises no price and shows no offer.

`tools/lune/newcomers.luau` checks them; the console's `newcomer` plays a run as one. To look at once live: how many clear
wave 10 (28% of first runs before) and how many of those who fall stay.

### The monsters come in one by one (2026-12-28, UNTESTED: a tool's numbers, not played)

**The user's rule**: "some monsters should spawn progressively the more harder it makes the game, for example in wave 20-40 start spawning the
nest walkers and not before", and all of them shown between waves 1 and 60. Every ordinary type was in by wave 15 (`TEnemy.IntroRound`). Both
maps keep one calendar, so that neither is easier. **It is not behind the giants' gate.**

| Wave | Spider Cave (before) | Fossil Dig (before) |
| --- | --- | --- |
| 1 | Infested Miner (1) | Mummy (1) |
| 3 | Cave Scorpion (3) | Tomb Cat (3) |
| 5 | Burst Tick (4) | Exploding Statue (4) |
| 7 | Cart Crab (6) | Sarcophagus Guard (5) |
| 10 | Rock Worm (8) | Cursed Priest (7) |
| 14 | Crystal Eye (7) | Croc Brute (6) |
| 15 to 20 | the boss | the boss |
| 21 | Bent Miner (5) | Pterodactyl (9) |
| 28 | **Nest Walker** (14) | Long Neck, then every 5 waves, two from 48 (10, two from 30) |
| 41 | Web Spinner (10) | Embalmer (10) |
| 50 | none | Stone Colossus (15) |

- **The cave has nine types and the calendar asks for ten**, so its second stay brings one new monster, not two. Six are needed before wave 15:
  each daily order of a kind names a shard type (fast, armored, exploding, heavy) and new players have only the cave. A tenth cave monster fits wave 50.
- **The order** is about what each costs somebody who runs round the crowd (health a minute a body, `runner.luau` with `ONLY`, wave 20): Scorpion 55, Crab
  55, Tick 88, Worm 113, Eye 147, Walker 294; Cat 8, Croc 35, Statue 59, Guard 60, Priest 88, Pterodactyl 91. Out of it on purpose: the Tick and
  the Statue early, since whoever looks loses nothing to them; the Croc after the Guard and the Priest, to keep the dig's waves 7 to 13 as tough to shoot through as they were (below); the Web Spinner and the Embalmer late, since
  they do nothing alone and need a big, tough crowd to matter; and the Bent Miner (6) at 21, whose drag needs one too.
- **The Rock Worm made again (2026-12-31: two hunt at a time, the rest throw rocks; up to 6 alive, was 4) costs what it did**: 109 (+- 6) health a minute a body
  against 107 (+- 4) before, 0 to who looks in both (`runner.luau`, `ONLY`, wave 20, 4 bodies, `KILLS=0 BURST=0`, 12 crowds; the Tick 88 and the Eye 131 beside
  it). Kept, and its place on wave 10. `KILLS=0` and no more bodies than the type's `MostAlive`: with kills they die before they act, with more the tool never ends.
- **The crowd walks, falls and winds up at 0.91 of what its data says** (`TimeCore.CROWD_DT`, 2026-12-31): the live server always did (its step ran 9.1 times a second, not 10), and every number was tuned as that played; now the step is a true ten and the pace is
  written down. A headless tool that goes through `EnemyMovementService` has it; one with a tick of its own (`swarm`, `passby`, `warnings`, `sim`, `bossfight`, `stairs`) walks the crowd at 1.0, a tenth harder than the game.
- **The first wave of a type always has one**, first out of the floor (`RoundService`'s `oweVisits`): on the draw alone a Nest Walker's first wave had none
  half the time. `deepwaves.luau` checks it on both maps, with the gate off and on.
- **Weights** (`SpawnWeight`) up for what fills waves 5 to 20: Tick and Statue 2 -> 2.6, Crab 1.8 -> 2.2, Worm 0.7 -> 1.2, Eye 1.2 -> 1.4, Croc 2 -> 2.2, Priest 1.5 -> 1.8,
  Guard 2 -> 2.4. The late ones keep theirs.

How hard a whole crowd is: health lost a minute, the mean of four players (one who circles and never looks, one who runs through, the same out of every
warning, one who stands), 8 seeds, Normal (`runner.luau`; from 21 on 6 seeds, without the Long Neck, which it does not play):

| Wave | Cave before | now | Dig before | now |
| --- | --- | --- | --- | --- |
| 8 | 292 | 216 | 289 | 251 |
| 10 | 365 | 327 | 341 | 324 |
| 12 | 392 | 341 | 365 | 357 |
| 14 | 428 | 406 | 422 | 387 |
| 18 | 460 | 494 | 480 | 445 |
| 21 | 534 | 491 | 513 | 524 |
| 25 | 570 | 528 | 592 | 610 |
| 30 | 632 | 699 | 589 | 638 |
| 41 | 712 | 736 | 675 | 702 |
| 50 | 778 | 797 | 785 | 742 |

- **Waves 5 to 9 are about a fifth easier**, 10 to 13 and 21 to 27 of the cave about a tenth, the rest as they were or a little harder (the draw alone moves it by a tenth). The Crystal Siege is lost by the weakest player of its
  tool at wave 20 45% of the time (24%), as good as unchanged for the others (`siege.luau`). First tried: the Web Spinner and
  the Embalmer at 15 with the Eye and the Priest at 41, which left the dig's 15 to 20 a fifth to a third easier, as nothing reached who runs. More weight than this did not close waves 10 to 13.
- **How long a wave takes to shoot is a second measure, and the first round missed it.** With the Guard at 14 and the Croc at 7 the table above
  read as good as unchanged, yet the dig's waves 5 to 13 died about 20% faster: the Guard's lid takes two thirds of a shot from the front, so it is worth three
  bodies. Swapped the same day. A player who stands still on the Assault Rifle, 16 seeds, seconds to clear a wave and health lost, on the dig:

  | Wave | Before | Guard at 14 | Now (Guard at 7) | The cave, before -> now |
  | --- | --- | --- | --- | --- |
  | 6 | 4.9 s, 0 | 3.4 s, 0 | 3.4 s, 0 | 3.6 -> 3.3 s, 0 -> 0 |
  | 8 | 8.3 s, 0 | 6.2 s, 0 | 8.2 s, 0 | 6.1 -> 5.7 s, 0 -> 0 |
  | 10 | 10.8 s, 17 | 8.3 s, 0 | 10.6 s, 15 | 8.5 -> 9.0 s, 4 -> 6 |
  | 12 | 13.8 s, 36 | 10.7 s, 0 | 13.7 s, 54 | 11.7 -> 13.0 s, 24 -> 41 |
  | 14 | 20.7 s, 89 | 22.2 s, 116 | the same | 21.0 -> 21.1 s, 102 -> 116 |
  | 20 | 42.0 s, 316 | 42.3 s, 350 | the same | 40.7 -> 42.4 s, 354 -> 384 |

- `passby.luau` and `warnings.luau` give the same numbers to the digit, before and now: they put named types on the floor themselves, whose blows did not change.
  `swarm.luau` with `mix` spaces, surrounds and shows the crowd as before; the Rock Worm (weight 1.2) is now in its mix, which takes types of weight 1 and up from both maps at once,
  and there, burrow unplayed, it stands in front of the 255 and keeps the rest's blows off a player who stands still (1.7 -> 0.2 a second). `runner.luau`, which plays its burrow on one map, shows no such thing.
- **Gold**: each gun step is on its wave in the cave; on the dig the Rifle comes after wave 10 (9 before), as it does in the cave. The first boss is at the same time within
  15 s (`run.luau`, pace 1).
- **Shards**: the drop chances moved with the weights so that a run pays about what it did: Scorpion and Cat 4% -> 4.5%, Tick and Statue 5% -> 4%, Crab 5% -> 4.5%, Worm 8% -> 7%, Croc 5% ->
  7.5%, Guard 5% -> 4.2%, Eye 5% -> 8%, Priest 5% -> 7%. To wave 40 Magic, Heavy and Armored are within about a tenth of before (cave Magic 14.8 -> 14.6, Heavy 13.2 -> 14.6), so
  `ShardsCore`'s prices stay. **A run that ends at wave 12 has no Magic in the cave (0.8 before) and no Heavy on the dig (1.0).**
- **Daily orders, one solo run to wave 12**, kills before -> now: cave fast 65 -> 54 (asked 40), exploding 23 -> 31 (25), armored 18 -> 23 (20), heavy 6 -> 7 (10, two runs). On the
  dig armored 20 -> 24, heavy 19 -> 0: a run to 15 (11) does it.
- **Weapon pads**: the scores a pad compares weapons by (`WeaponPadCore.POWER`) are copied again. The Shark Launcher's moved the most, 10.41 -> 10.74 (12.42 -> 12.97 at the top level), since
  the Stone Colossus, 600 health it cannot bite through, is off waves 23 to 45 on the dig, the only map the score plays (`crowd.luau`'s "Baseplate" is the dig's mix). Over 16 seeds it is 3 to 4% stronger there on
  waves 23 to 49 and 1 to 2% weaker in the cave: no price or wave moved. It was and is the strongest a pad sells.
- **Lobby weapons**: tiers 1, 3 and 4 keep their order but for ties. In tier 2 **the SMG (2,000 Gems) scores over the Pump Shotgun (2,600) in the cave, 3.43 to 3.12, as it did before (3.17 to 2.95)**; on
  the dig they are level now (2.92 to 2.89; 2.62 to 2.76 before). Left as it is: a price is the user's to move.
- **The index**: its order follows the calendar; THREAT reads LOW to wave 2, MEDIUM to 9 (4 before), HIGH past it. MONSTER EXPERT and CURATOR now ask for wave 50.
- Unchanged by it: the Gem Zombie (6), the tutorial's own monsters, Rescue Bravo's Colossus, the T-Rex's Long Necks, the Nest Walker's crawlers, the black market, the analytics. The
  monsters of the missions, the totem and the siege are drawn from the wave's pool, so they follow.

### Set beside Survive a Million Monkeys' whole run (2026-12-25)

Its Gold counter read every second through two of the user's solo runs to its second boss, with every purchase and both shops
(their guns were levelled, which makes them faster and changes no price). **Its income is ours**: about $10.7 a kill
all run, 7,400 to 7,900 earned by the first boss and 28,000 to 41,000 by the second (ours 7,758 and 41,371), so its prices
can be read against ours as they are:

| | Theirs | Ours before | Ours now |
| --- | --- | --- | --- |
| The last gun | 2,500, waves 14 to 17 | 9,000, after wave 22 | 3,500, after 17 |
| The basic chest, a Common on the counter: wave 22 | 506 | 1,030 | 515 |
| The same at wave 40 | 1,506 | 2,485 | 1,245 |
| A chest after five bought, wave 22 | 506 | 1,815 | 515 |
| The first boss's fight | about 1:35 | 2:41 | 1:34 |

- **Chests and the counter's relics cost half** (`ChestsCore`'s `PRICE_WAVES` 0.75, `StallCore`'s `RELIC_WAVES`), and a chest no longer
  climbs with the ones bought (`PRICE_CLIMB` 0, 12% before). A relic still sells for half its price. Its Commons give what ours
  do (6 to 10%). Upgrade cards, one-use abilities and the dice keep their prices, so a roll (1 wave) now costs more than a Common.
- **The Minigun costs 3,500** (9,000, and 8,000 for a few hours): the first boss is its exam now, no longer the Rifle's. From wave
  16 to the boss kills a second went from about 2.3 to 6 (theirs 7.5). The waves' health was left as it was.
- **A boss's health has a line of its own to wave 40** (`RoundCore`'s `BOSS_HEALTH`: nothing more to wave 16, 1.6 times at 20, down to
  the old 1.36 at 40), so the first lasts 1:34 with the Minigun; the ones at 40 and 60 are as they were. A slow player who
  meets it by wave 16, still on the Rifle, has the old fight (2:05). One who reaches wave 20 without buying the Minigun has a
  longer one than before (about 3:50 by the same sum, 2:41 before).
- **A run past wave 50 is stronger** (`deep.luau` to 100, three runs): 76, 73 and 78 relics at wave 100 (59, 49 and 41), its boss 1.9, 4.5
  and 2.8 minutes (3.8, 5.1 and 6.1), and the first run weapon level bought about wave 70 (none by 100). To watch.
- An hour of runs pays a regular 2,239 Gems and a good player 2,997 (1,838 and 2,708): the first boss falls sooner. A new one's
  1,137 is the same.

**Its Gems** (one run to wave 42, 3,610 kills, about 18 minutes: 21,113; one of 10 kills: 50, so about 5 a kill and the rest from
bosses). A run as long pays 978 here, so one of our Gems is about 21 of theirs. Prices in such runs:

| | Theirs | Ours |
| --- | --- | --- |
| Classes sold for Gems, cheapest up (theirs read again on `samm/sammstats.mp4`) | 0.7, 1.4, 3.6, 5.7, 14, 47, 118 | 4.1, 8.2, 14, 20, 28 |
| Tier 2 weapons | 0.9 to 2.4 | 2.0 to 4.6 |
| Tier 3 weapons | 2.1 to 4.3 | 4.1 to 9.5 (6.1 to 14 until the same day) |
| Tier 4 weapons | 12 to 21 | 12 to 27 |
| A tier 4 weapon's first level | 0.9 (free Minigun) to 1.8 (RPG), +20 to 27% | 1.5 (+10%) |

- By the day ours is the kinder: at an hour a day theirs pays about 80,000 (runs 66,000, login 12,000 averaged over its week, bounties
  2,000) and ours 7,600, of which runs are 39%. A tier 4 weapon is 3 to 5.6 days there and 1.6 to 3.4 here, their dearest
  class 31 days, ours 3.5.
- **Theirs pays going deep far more**: about 6 times as much for a run to 42 as for one to 22 by the kills; ours 2.3 times
  (wave 40 against 20). Nothing was changed for it.
- **Tier 3 weapons cost a third less** (the user's yes): AK-47 4,000 (6,000), Sniper 4,700 (7,000), SCAR 5,000 (7,500), Grenade Launcher
  5,300 (8,000), Freeze Ray 6,700 (10,000), Lightning Staff 8,000 (12,000), Electric Guitar 9,300 (14,000), Boulder 9,700 (14,500);
  their levels and shards follow, and the Assault Rifle's levels with them (`STARTER_PRICES` 4,000 -> 2,700: 4,275 in all). The Robux
  prices of the market's three (299, 349, 449) were left: a Robux there now buys 21 to 23 Gems' worth, the smallest pack 25.
- **Its long goals**: the Valkyrie, 1,000,000 Gems, and the Commander, 2,500,000 (about 35 hours of runs, a month at an hour a day),
  **each 599 Robux in its bundle, its cheapest class bundles**; and the Techie, 10,000 medals (a raid 150, an event 50 to 70, a
  bounty 25 to 100) or 0.3% from its Medal Vault. Our dearest class is about four days.
- **Its cheap classes** (Medic 15,000, Engineer 30,000) are under two long runs where our Witch is four, but its short runs pay little (5
  a kill): a new player who dies about wave 12 is by estimate at the Medic in a bit over an hour, as here at the Witch (1.3).
- **Its Gem packs**: 15,000 for 149, 40,000 for 339, 150,000 for 1,099, 1,000,000 for 3,499, 5,000,000 for 6,999. In runs a 100 Robux buys
  0.5 to 3.4 there, 2.6 to 3.9 here: our small packs are far kinder, the biggest about even.

**Do the cheaper chests make a run easy?** `deep.luau`'s player is never hurt, so the crowd was kept going wave to wave with a player who
is: standing still, auto-skip, free guns, average cards, every health level, chests bought one each 40 s once the Minigun is
in hand, no abilities, bosses not fought (four seeds; the same run but for the chests' and the counter's prices):

| Pace, wave | Alive: old, now | Downs so far: old, now | Relics: old, now |
| --- | --- | --- | --- |
| 1, wave 40 | 707, 700 | 15, 14 | 9, 17 |
| 0.75, wave 40 | 694, 692 | 6.8, 6.0 | 10, 17 |
| 0.5, wave 40 | 327, 259 | 0.5, 0.2 | 12, 20 |
| 0.5, wave 60 | 692, 476 | 2.0, 1.2 | 20, 40 |

- **No: to wave 40 it hardly moves**, and a slow or medium player still ends under a full map. The user fell at wave 42 of the other game with
  about 19 relics, where ours now has 17 to 20. **Past wave 60 is where it adds up** (6.9 times the gun's power against 4.0): if deep
  runs prove too easy, a small `PRICE_CLIMB` is the number to bring back (they did; a climb by wave was picked: "The Gold past the
  ladder"). Paid guns, levelled classes and squads were not played.

### Warnings that threaten who does not look (2026-12-25)

A tester, on Normal: "NEVER get hit", "I also did not even have to dodge besides running around", "the health regen is just ridiculous",
"lower attack speed for enemies", "make threats actually challenging". The user's reading, borne out: it is the warned attacks, not the
swings, which are random to a player and leave no room to dodge. `tools/lune/runner.luau` (new: the real enemy, attack and creature
services against a player who runs) at wave 29, 150 alive: **a player running in circles who never looks met 250 warnings a minute in the cave and 4
landed**. The rule for a boss is now the crowd's too: a warning is a dodge for who looks and a hit for who does not. Two faults:

- **Reach.** A warned attack starts only on a spot in its `Range`, and a runner covers 22 studs in the second it is shown: the spot ahead of them was
  past the Cave Scorpion's 20, so it went where they had been. `Range` is now the scorpion's 30 (20), the Pterodactyl's 38 (26), the Cursed
  Priest's 42 (30), and with the spot ahead out of reach it waits (`enemiesUpdate`).
- **Aim.** A run is smoothed over 0.35 s, so on a turn it points where they headed that long ago: everything led round a circling player landed 4
  studs off (`runAhead.CaughtUp`; the swings keep the old aim, on purpose).
- **Fewer**: `Cooldown` 7 (3.5), 7 (4.2) and 6.5 (3.5). Circles, wind-ups and damage are as they were.
- **The healing was on kills**, not the regeneration (5 a second after 4 s unhurt): 6 kills a second at 2 each gave back every blow. It counts
  2 kills a second at most (`UpgradesCore.LIFESTEAL_KILLS`), so a second card or copy still adds all of its own. The Double Axe's own heal is apart.

Normal, wave 29, 150 alive, 180 health, 2 health a kill, no armour, abilities or mercy, 6 seeds, before -> now:

| Player | Warned blows a minute, cave | Fossil Dig | Falls a minute, cave | Fossil Dig |
| --- | --- | --- | --- | --- |
| Runs in circles, never looks | 4 -> 50 | 9 -> 59 | 0 -> 3.0 | 0.4 -> 5.4 |
| Runs through the crowd, turning all the time, never looks | 11 -> 14 | 13 -> 9 | 0 -> 1.2 | 0 -> 0.6 |
| The same, and out of every warning seen 0.4 s | 0 -> 0 | 0.2 -> 0.4 | 0 -> 0 | 0 -> 0 |

- Early (100 health, no healing, 4 seeds): a circling player who never looks falls 0 -> 0.3 a minute at wave 5 and about 2 -> 3.5 at 10; one who
  looks takes no warned blow at either.
- **Tried and taken out the same day**: monsters stepping in as they swing. It only added the blows nobody can dodge.
- **The bosses already land on who does not look**: `bossfight.luau`'s `blind` (strafes, never looks) falls 5 to 8 times a fight to the T-Rexes and
  the Red Queen. Only the Spider Queen was raised (section 8, "Her dodgeable moves").
- One seed misleads. Not playtested.

**Every enemy's aim, the same day** (the user's "fix all the enemies"): whatever leads a player does it by `Utils/runAhead`, along their arc from
where they head now. It was late or straight in the Bent Miner's line, the Rock Worm's burst (which led half its wind-up too), the Crystal Eye's
beam (aimed where they stood), the Guard's charge (it left out its own run there, and turned 15 degrees at most: `ChargeLeadDeg` 45, 60, 70, 80
by difficulty, from 15, 25, 35, 45) and every boss's lead. Each alone at wave 29, a player circling who never looks, share of its warnings that
land, before -> now: Bent Miner 4% -> 95%, Rock Worm 0 -> 82%, Crystal Eye 6 -> 49%, Guard 2 -> 8% (at 45 degrees; still easy to run past). One
who looks is hit by none of the first three, and 0.2% of the Guard's.

- In a whole crowd it adds little, those four being few (6 seeds, warned blows a minute on the circler): cave 63 -> 72 at wave 29, 22 -> 32 at 10,
  Fossil Dig 60 -> 57. One who looks: 0 in both. One who stands and leaves each circle late: 0.5 -> 2.5 at wave 10, no falls.
- The Burst Tick led by the arc landed no more (25% -> 17%), so it was put back as it was.

| A boss fight at wave 17, 100 health: health lost, before -> now | Looks | Reacts late | Runs round it, never looks |
| --- | --- | --- | --- |
| Spider Queen | 196 -> 210 | 458 -> 447 | 500 -> 924 |
| Red Queen | 230 -> 158 | 632 -> 607 | 895 -> 1,336 |
| Broken T-Rex | 360 -> 315 | 871 -> 719 | 1,233 -> 1,449 |
| Crystal T-Rex | 381 -> 331 | 851 -> 742 | 1,389 -> 1,418 |

8 fights each (the last column 3, but 8 for the Red Queen). This table is after her moves were raised (section 8).

### Shorter waves (2027-01-01, UNTESTED: a tool's numbers, not played)

**The user's**: one boss every 20 waves and on no other wave, wave 20 sooner, the events a little shorter with the same prizes. It replaces
"The boss at any wave", below: time brought a new player's first boss at 7:30 on waves 10 to 13, and at their pace wave 20 was 17 minutes away.

Why: first runs of new players in the Run funnel (28 December, 303 of them; 29 December, 157, after GOOBER's loans and the softer first
waves): cleared wave 3 78 and 89%, wave 5 62 and 80%, **wave 10 30 and 56%**, met the first boss 28 and 47%. In the visits of 30 December (47
players) 12 of 17 first runs were left standing, half of them by 3:30, and wave 10 was cleared at 6:35 (the median of 7): 50 s a wave from 6 to 10.

- **The boss comes as waves 20, 40, 60... open**, at any pace, skipping or not. First built in the middle of the wave, on half its kills: the user skipped
  wave 20 and met him on 22. His wave brings half its bodies, each worth twice.
- **Blows take 0.3 of what they did to wave 20 and 0.5 from 21 to 40, on Normal alone** (`RoundCore`'s `EASED`; the user, after playing it: "1-20 is still too
  difficult, it should be easier for noob players, really easy", 20 to 40 "a little too"). A boss's too. The pacing director still reads the whole blow.
  A weak player (`runner.luau`, 30 round them, walking at 16, 2 kills a second, never healed, no mercy from the director) goes down 0.5 -> 0 times a minute at wave 12 and
  4.0 -> 1.0 at 19; at 0.6 of a blow 3.5 -> 3.0 at wave 30.
- **Never by cutting the bodies' health further**: at 0.5 to wave 20 and 0.8 to 40 the dear guns stopped beating the cheap ones (`guns.luau`: the SMG over nearly all of its tier; the Jackhammer under the Rocket Launcher) and 188 of the loaners' numbers were off.
- **The ordinary bodies of waves 4 to 20 have 0.7 of their health** (`RoundCore`'s `EASED`). Not a boss, his summons, a treasure
  body, a totem, a mound nor a crystal. Wave 21 is the whole again, so it is a step up (1.4 times) on top of what it was.
- **To wave 20 the next countdown starts with a quarter of the newest wave left** (`WayCore.EARLY_SHARE`), all of it poured in.
- **A player behind the pace has smaller waves for the same Gold** (`WayCore.WaveShare`, the deep waves' rule until then): 0.3 of the wave at
  least, and never under 10 bodies, so that the first boss is within about 6 minutes of waves at the model's sizes (`WAY_SECONDS`, 360; 700, 900 and 1,000 for the next, and none past the last giant: those waves are meant to end the run). On the real
  RoundService (`deepwaves.luau`) the slow player's stages pay 0.99 to 1.00 of a quick one's Gold.

Solo, the average hand, no relics, no events in it (`MAP=SpiderCave SEEDS=1 run.luau 1 41 none`): when each boss comes, from the run's start and from the last one's fall.

| Pace | 1st boss before | now | Kills to it | 2nd boss now, from the first's fall |
| --- | --- | --- | --- | --- |
| 0.5, skipping | wave 20 | wave 20, 2:53 | 721 | wave 40, 4:16 |
| 1 | wave 18, 5:55 | wave 20, 4:34 | 721 | wave 40, 9:48 |
| 2 | wave 14, 6:42 | wave 20, 5:49 | 274 | wave 40, 11:06 |
| 3.5 (a new player's) | wave 10, 7:06 | wave 20, 8:38 | 255 | wave 40, 14:22 |

- **A new player meets the boss about 1:30 later than before**, twenty waves in and with the Minigun. Cutting their waves to 0.2 took only 2 minutes off and left
  waves of 3 to 8 bodies. To look at once live: wave 10 and `BossArrived` in the Run funnel's `First`. If fewer get to him, lower `EASED`'s blows first, then the waves' size (`WAY_SECONDS`).
- **The gun steps keep their waves** (the second after 3, the Rifle after 10, the Minigun after 16): a wave's Gold is what it was.
- **Gems an hour of runs** (`economy.luau`): new 1,184 -> 1,181, regular 2,208 -> 2,324, good 2,891 -> 2,975.
- **The events**: the Gem Drill digs 30 s (42), the hunt lasts 45 s (60) with a mound fewer, the totem stands 45 s (60) with 506 health (675), the
  boulder rolls 24 s (30), the siege runs 24 s (30), the shower has 3 meteors fewer. The Gold Zombie keeps its 22 s: new players caught 6 of 20. The siege's
  souls came to 0.8 of what they were (`siege.luau`: 66, 72 and 79 for a normal gunner at waves 6, 12 and 20; 84, 90 and 97 in 30 s), so its prize steps did too: 10, 22, 40 and 64.

### The boss at any wave (2026-12-17; replaced 2027-01-01 by "Shorter waves", above)

**The user's rule, after Survive a Million Monkeys**: a player who goes slow must not wait for ever for the boss. In it, the
user met the first boss at wave 22 after 700 kills, skipping every wave (3:20 to it, the kill at about 5:00), and at wave
14 after 291 kills, not skipping (5:20 to it). Its waves bring the same bodies either way: 5, 7, 7, 9, 12, 16, 17, 21,
22, 28, 29, 36, 39 and about 43 (ours 6 to 58, 448 by wave 14 against its 291, about level after). So its boss bar fills
from time as well as kills. Ours was the kills of 20 waves (880 solo), a slow player's 8 minutes or more.

- **The way to a boss fills from kills and from time** (`RoundCore.GetWayShare`): the kills since the last boss fell over the
  bodies of the 20 waves after it, and once the way has run `WAY_GRACE_SECONDS` (5:30), time too, full
  `WAY_FILL_SECONDS` (2 minutes) later with no kill. Each later way allows `WAY_TIME_GROWTH` (1.5) times the one before's
  seconds. The boss comes in whatever wave is on as it fills: a squad killing fast meets every boss on its kills, on
  waves 20, 40 and 60 as before, with the same fights; one taking its time meets it sooner, on an earlier wave.
- **A boss's health follows its wave**, never the bosses before (`LATER_BOSS_HEALTH` for every 20 waves past the 20th): a
  squad meeting its bosses early meets more of them, never tougher ones. Counted by the bosses before, a slow squad's
  fourth boss at wave 60 took 20 minutes with no damage card.
- **The pod and the events come by time too**, whichever is first (the user: "things should come before too"): the pod's
  hands every 5 waves' kills or `UpgradesCore.POD_EVERY_SECONDS` (120) of waves since the last were owed; an event every
  2 or 3 waves or 60 s of waves since the last ended (`EventsService.EVERY_SECONDS`, still 45 s at least, the quiet
  after the pod as ever). A quick squad's waves bring them first (the pod on waves 5, 10, 15...); a slow one's long
  waves bring the pod every 2 to 4 waves and an event every 2 or 3 (pace 1.5 to 2, waves 10 to 30).
- **The run's Gold and prices stay** (2026-12-17, measured): a wave pays the same Gold however long it takes, so a player
  holds the same by every wave (wave 30: 11,038 on the waves alone, 11,575 at the model's pace, 11,401 at pace 2; wave
  45 about 47,000 for all three) and buys each gun step on the same wave. A slow squad's events, coming by time, pay it
  more (the treasure bodies +22% of the waves' Gold by wave 60 against +12%), still never the Minigun before a first
  boss, and on the 50,000 left after the ladder by wave 45 it moves nothing. A boss come early pays its wave's kill
  Gold, a little less. The ability, health-level, redeal and chest prices count casts, levels and waves, not time.
- **Its cards come sooner**: a slow squad's pods by time bring it more cards a wave (9 pods by wave 30 at pace 2, 6 on the
  waves), every level dealt by about wave 33 instead of 50. Its mercy, and its later waves go faster for it. A player
  with every upgrade at its top is owed no hands now (`UpgradesService`'s `hasCardLeft`): before, a pod still came,
  dealt nothing and took off, from wave 50 for everybody.
- **Nothing for going slow**: a slow squad meets more bosses a wave, but fewer an hour (5 in 85 minutes to wave 60 at
  pace 2, 3 in 29 for a quick one), so the Gems an hour stay where they were (section 18: +2 to +4%).

Solo, gun alone, the average hand, by pace (`PACE`, `SKIP=1`): each boss's wave, kills, way there, fight and the run's
clock at its kill.

| Player | First boss | Second | Third |
| --- | --- | --- | --- |
| Quick, skipping (0.5) | wave 20, 880 kills, 3:35, fight 2:47, killed 6:22 | 40, 4:44, 3:41 | 60, 9:13, 4:45 |
| Quick (0.5) | 19, 740, 4:19, 2:38, 7:10 | 39, 6:06, 3:31 | 57, 9:32, 4:19 |
| The model's (1) | 15, 470, 4:55, 2:10, 7:21 | 29, 7:09, 2:13 | 46, 10:04, 2:57 |
| Taking their time (1.5) | 12, 332, 5:14, 1:39, 6:55 | 22, 7:51, 1:27 | 39, 10:04, 2:14 |
| Slow (2) | 10, 231, 5:28, 1:18, 6:52 | 20, 7:55, 3:02 (the Rifle) | 35, 10:39, 1:53 |
| Very slow (3) | 8, 150, 5:39, 1:51 (the Double Barrel), 7:47 | 17, 8:06, 2:30 | 28, 11:33, 1:20 |

The gun steps stay on their waves (the Double Barrel after 3, the Rifle after 9, the Minigun after 22: a wave pays the
same Gold however long it takes), so the first boss is still the Rifle's exam for every pace but the slowest, and a slow
squad's second boss may come before the Minigun (pace 2: the Spider Queen at wave 20 with the Rifle, 3:02). Every
treasure body killed (`TREASURE=1`) buys the Rifle a wave sooner and the Minigun after 21, never before a first boss.
After a stay the same held only from 2026-12-28 on: the first waves' extra bodies (`DeepCore.Surge`) paid a quick squad and not a
slow one, which was 5.5% of those twenty waves' Gold (`deepwaves.luau`, the middle one of seven runs: now within 4%).

### What the tool does not show

- **How fast a real squad is.** `PACE` is a guess laid on the model's seconds: the user's run in Survive a Million
  Monkeys and their 2:22 here (0.4 of the model) put a quick human near 0.5. The way's seconds are real game seconds, so
  a playtest timed to the first boss, skipping and not, is what to set `WAY_GRACE_SECONDS` by.
- **Set by a playtest, 2026-12-19**: the user, not skipping, met the T-Rex in wave 13 here and Survive a Million
  Monkeys' boss near the end of wave 14 ("a lot less"). The model brings it in wave 13 at pace 1.4, so that is their
  pace; `WAY_GRACE_SECONDS` 240 -> 330 moves it to wave 15 (476 kills, 6:25). Pace 1, not skipping: wave 17, 6:04;
  pace 2: wave 13, 6:44; pace 3: wave 9, 7:03. A squad skipping still meets it on its kills, at wave 20.
- **A boss's fight is not sped up by pace** (it is the gun's damage a second), and a wave's bodies still about when the
  boss comes are fought beside it, not before it.

### The boss after 20 waves and the pod every 5 (2026-12-11)

The user reached the first boss in 2:22 of play ("it's too little"): its way went from 15 waves to 20
(`RoundCore.BOSS_EVERY`), and the upgrade pod from a hand a wave, brought every 3 waves, to two hands every 5
(`UpgradesCore.WAVES_PER_POD`, `HANDS_PER_POD`). Set again in the order above:

- **The cards keep their sum.** Two cards every 5 waves are 0.4 of a card a wave, so a card adds
  `UpgradesCore.PICK_SCALE` (2.5) times its upgrade's `Value` and every upgrade stops at level 2 (5 or 4 before): a run's
  cards add up wave for wave to what they did, every upgrade's ceiling is where it was (Damage +50% at Common), and all
  twenty levels are dealt by about wave 50 (48 before). A potion's effects still add the `Value` itself. `run.luau`
  counts the cards the same way (`cardsBy`, `cardSum`).
- **The ladder keeps its waves** (prices since 2026-12-25: 1,000 and 3,500, the Minigun before the first boss). The Rifle's 1,100 still buys it after wave 9; the Minigun went from 4,000 to 9,000 so
  that the first boss is still the Rifle's: bought after wave 22 (the boss's 487 Gold and two waves), after 21 for a
  player who completes every event (`TREASURE=1`), never before the boss. At 4,000 it came after wave 17 and the boss
  at 20 would have been the Minigun's. The Rifle now holds 13 waves, its last ones about 40 s each and half the bodies
  reaching a player who never moves: the hardest stretch of the way, before the boss pays for the next gun.
- **The bosses keep their minutes.** The T-Rex went from 6,600 to 5,100 (its health at 20 is about what it had at 15),
  the Spider Queen from 8,800 to 7,450 and `LATER_BOSS_HEALTH` from 1.5 to 1.62: 2:58, 3:59 and 4:58 with the average
  hand. Their summons, section 8.
- **A blow never downs a player at full health** (section 8): the third boss's Chomp reached 101 at wave 60.
- **A boss's wave pays 80 Gems** (60 before): a boss every 20 waves keeps a run's 10 Gems a wave. Since 2026-12-18, 74
  of them are paid on its killing blow (`RoundCore.GetBossKillGems`, thrown out of its body as Gems on the floor) and the
  wave's clear pays the other 6, so the sum and every tool's numbers stay the same. A giant pays his own (below, "What a giant pays").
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

**Then shorter and harder** (the user, 2026-12-17: "takes too much to finish and probably it's too easy"). It held the
waves about 56 s from its warning to its end (2.8 s fall, an 8 s dome, a 45 s siege), and the model above had a slow
gunner keep 60% to wave 12 and every gunner past the Legendary step (80 souls: 95 to 150 each). Now the dome is 6 s and
the siege 30 (`SiegeCore`), about 39 s in all. A shorter siege alone was easier (less time for the swarm to pile up:
a slow gunner kept 78% at wave 12), and nobody on the turret no longer always broke it (the rush's cap and the bites'
room hold how fast it can fall). So the crystal is 750 times the wave's damage scale (1,100), the held side's packs
come every 0.9 s down to 0.35 s (1.4 to 0.5), each bite lands 20% (16%) and the crowd's whole (70%):

| Wave | Nobody on it | Slow (0.55 s) | Fair (0.35 s) | Quick (0.22 s) |
| --- | --- | --- | --- | --- |
| 6 | broken at 16 s | 35%, 84 standing, 68 souls | 57%, 69, 86 | 77%, 56, 100 |
| 12 | broken at 12 s | 32%, 87, 73 | 55%, 69, 91 | 74%, 58, 104 |
| 20 | broken at 10 s | 5% (27%), 89, 76 | 44%, 69, 98 | 72%, 57, 112 |
| 30 | broken at 10 s | broken, 55, 51 | 6% (27%), 69, 104 | 66%, 56, 123 |

The souls are the gunner's own kills in the model, crowd and rush. The prize steps (`SiegeCore.STEPS`, then 12 / 28 / 50 /
80, set before any count) are still passed by every gunner who holds it: a fair one reaches the Legendary chest at
every wave. Not yet changed: they are what a siege pays.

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
`Tags.Cursed` (no Gold, Gems, ultimate charge, kill count, order or lifesteal), and none of them counts toward a wave or
a boss's way. Breaking it pays the Gold Zombie's jackpot for the same wave and party (`RoundCore.GetTreasurePot`, 30
Gold solo at wave 1), split by damage, once, so an event pays the same whichever kind comes and the tables above stand
(events alternate between the two; a Gem Zombie's turn pays Gems instead). Sunk, it pays nothing. To be swapped for a
chest (PlanEvents.md section 12). What it costs is time and health: about 10 s of the gun held at its wave to
break (900 health on a boss summon's scale then, 506 since 2027-01-01: 2,115 at wave 10 solo against the Rifle's ~236 a second on a boss with the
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
it in about ten seconds). Unbitten it digs 30 s (42 until 2027-01-01); bitten it digs at 40%. Not playtested: the pull and the health are the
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
- **Day 2 of week 1 is a gun: the Pump Shotgun, with 250 Gems and a daily spin** (the user's, 2026-12-29: a small big prize on the second day, when most new
  players are lost). Tier 2 was the one tier no gift gave a gun for (tier 1's is the tutorial's Revolver, tier 3's the free rewards' SCAR, tier 4's
  day 7's Rocket Launcher). Worth 2,600 Gems, Uncommon, so day 7 stays the big one. **It is given nowhere else** (`IsDailyPrize`, 2026-12-29, off sale for its
  2,600 Gems): its card says DAY 2, as the Rocket Launcher's says DAY 7. The 28 days over again pay 750 more in its place, day 5's 1,000 in all. Its Gems are day 3's, so the climb never steps down after it.
  **Weeks 2 to 4 pay their 100 Gems and a spin** (a spin is worth about 134 Gems).
- **Day 4 of each week pays its 500 Gems, a brew and 3 shards** (2026-12-29): Basic, Fast, Heavy, then Magic. **Boss shards only on the last two
  weeks' ends**: 1 on day 21, 2 on day 28 (what a brew of them takes).
- **Day 5 of each week pays its 1,000 Gems and a BOX SNACK on top** (the user's, 2026-12-29). From 2026-12-26 the snack stood in the Gems' place:
  it opens only cosmetics, so for whoever wants weapons and classes the day before the week's biggest prizes paid nothing. **A snack is never
  a reward by itself on a screen where the rest pay Gems.** With 50 held it pays 1,000 more in its place.
- **Day 7 of week 1**: a gun found nowhere else (the Rocket Launcher, `TGun.IsDailyPrize`, section 2; never a gun also sold for Gems), **with 2,500
  Gems and a BOX SNACK** (the user's, 2026-12-29: whoever comes seven days running may hold a better gun by then; a regular has made some 36,000
  Gems and the Harpoon Gun is 18,500). So the four day 7s climb 2,500, 5,000, 7,500, 10,000. The gun owned already (the 28 days over again) pays
  2,500 more in its place: 5,000 in all, as before, never past week 2's. A first week pays 5,900 Gems (3,400).
- **Days 14 and 21 are what Gems cannot buy** (2026-12-30): the **War Horn** (a worn piece, Epic) over day 14's 5,000 Gems and the **Mine Cart** (a ride, Legendary) over day 21's 7,500 and a Boss shard. Held already (the 28 days over again), each pays
  2,500 more in its place, as day 7's does (the user's yes, 2026-12-31). Whoever claimed those days while they paid Gems alone is given them on load (`DailyRewardsCore.Owed`).
  **The horn**: 30 kills fill it, reach 22 studs, shove 17 to 10, +40% attack speed for 6 s: 0.080 s of the held gun a kill (the Phylactery 0.080, the Crystal Heart 0.075). In a rough fight (`Assets/effects/warhorn/worth.luau`) a rifle
  kills 12% more and a rocket 3% fewer, and its wearer is hit 12% to 32% less: its worth is the room it makes. `RATE` stays under 0.43 or a Freeze Ray's charge does not fit between its shots.
- **Day 28 is the Scythe** (tier 4 Mythic, `IsDailyPrize`: no other way, never a pass or a bundle; the user's, 2026-12-30), over that day's 10,000 Gems and
  2 Boss shards. **The 28 days over again pay 5,000 more in its place** (15,000 in all): it is worth 26,500, so about a sixth of it, as the Rocket Launcher's
  2,500 is; 179 a day, +2.6% for a regular. The other day 7s climb on under it.
- **Only week 1's day 7 gives a snack**: a month's free ones go from about 13 to 14, a Legendary by day 30 from 43% to 47% of regulars. One on every
  day 7 is 18 and 93% (`Assets/models/CosmeticBoxes/AnimalBox/snacks.py`): nobody could brag.
- **Days missed cost a week, never the streak** (the owner's, 2026-12-22): a gap over 2 days puts it 7 days back, never
  under day 1. Days 9 to 15 again pay 8,400 Gems over 7 claims, but the days skipped pay nothing: slipping is never
  worth more than coming every day.
- **The gift for coming back** (`ComebackCore`): 500 Gems, 2 spins and 1 brew after 3 days away, once in 14 days. As much
  as day 4, so nobody stays away for it.

## 11. Equipment sets

**The two sets trade places (2026-12-23, the user's)**: the T-Rex is the second boss and the harder one now (section 8), so his
pieces are Rare (4% each, a new one within 25 kills: a whole set in 28 kills half the time, never over 51) and the Queen's
Uncommon (5%, within 15: 19, never over 31). Their strength follows, solo to wave 45 (`run.luau 1 45 <set>`):

| Set | Run | Blows took | Downs | Before |
| --- | --- | --- | --- | --- |
| None | 27:34 | 8,742 | 57.3 | |
| Brood (Queen, Uncommon) | 25:25 | 3,746 | 12.0 | 24:37, 1.3 downs |
| Tyrant (T-Rex, Rare) | 24:23 | 2,012 | 5.0 | 25:44, 17.7 downs |

- **The Tyrant**: the Bone Shield grows back in 10 s (20), the Stomp deals 1.5 s of the gun (1) every 3.5 s (5). The shield alone was
  not enough: at 8 s it still went down 9.3 times and saved 14 s.
- **The Brood**: a bite gives 8 health (18) and +3% damage (5%, 6 stacks at most as before), the Impale 0.2 s of the gun (0.4), the
  Fangs' poison 0.1% a stack (0.2%). The heal alone moved little (6 health: 6.7 downs). The legs' stabs and the silk were left: fewer
  stabs reads as a nerf (the user's). Taken out one at a time, the poison carried the most (24:37 to 25:27), then the
  stacks, the Impale and the stabs.
- The highest wave (section 9, 2026-12-22) was measured with the Tyrant as it was: not measured again.

**Changed on 2026-12-22, the user's** (what is below it is from before, its method still good):

- **A boss is one rarity** (which is whose: swapped, above): every T-Rex piece Uncommon, every Spider Queen piece Rare, the next bosses Epic, Legendary and
  Mythic. A bigger boss gives a better colour: a child reads it at once (each boss had an Epic, a Legendary and a Mythic, so
  the second had nowhere to go). Bravo's armor, plain stats, is Common (Rare before).
- **A set has no bonus** (`EquipmentCore.SETS` is gone): it tied the pieces' tricks together, so the whole set was the only
  right answer. Pieces are to be picked one by one for how somebody plays (one chestplate heals, another blocks), across a
  rarity as well as up it. A set is now one boss's look, and what the "whole set" achievement counts.
- **The odds**: 5% a piece from the T-Rex, 4% from the Queen (5, 3 and 1% before), Bravo's 10% a mission (5% before: it is
  the lowest rarity, so it comes easiest).
- **The promise is on the screen** (`EquipmentCore.SURE`, `SureIn`, `TProfile.BossDry`): the first kill of a boss always gives
  a piece, and then no more than 15 T-Rex kills or 25 Queen kills go by without a new one; a piece not got says NEW PIECE
  GUARANTEED IN 12 BOSS KILLS. A whole set (`tools/lune/luck.luau`, 2,000 players): the T-Rex's in 19 kills half the time, never
  over 31; the Queen's in 29, never over 51 (about 60 each before, the Legendary with no promise at all). All four of
  Bravo's in 18 missions half the time, 35 at 9 in 10.
- **What the bonus was worth** (`run.luau 1 45 <set>`, the bot that never moves): none worn 27:35 and 57 downs; the Tyrant 25:13
  and 1.7 downs with it, 25:45 and 17.7 without (every stomp grew the shield back); the Brood 24:22 with it, 24:37 and 1.3
  downs without. The Queen's pieces stay the stronger.


**The rule** (the user, 2026-12-04): each boss's set has a role, and a set is compared with the others by how far it
carries a run, never one piece's damage against another's. The Tyrant (the T-Rex's) is a lot of defence and a little
burst; the Brood (the Spider Queen's) is damage and a little sustain. Each boss's set is a little better than the last
boss's, with room left for the bosses still to come.

**How it is measured:** `lune run tools/lune/run.luau "$PWD" 1 45 Tyrant` (or `Brood`). `tools/lune/worn.luau` plays
the whole set in every wave through `crowd.luau`'s hooks (a step a frame, each gun hit for its marks, each kill, each
blow that lands on the player), counts the player's own health through it (max, regeneration, every heal and down),
and adds its damage a second on a boss, at the guns' 20 to 45 studs and within its tricks' reach ("near"). Both sets
are played on the game's numbers (`TricksCore`, the pieces' data). Try
numbers without an edit: `BROOD="IMPALE_SHARE=2,POISON_STRENGTH=0.001" lune run tools/lune/run.luau ...`. Its last
table is the run with the set: the whole clock, the health blows took, the health bites and regeneration gave back,
the downs, and how often each trick went off. With no set worn every number of section 9 is the same.

On 2026-12-16, solo, starter guns, the average hand, to wave 60:

| Set | Whole run | Blows took | Back from bites | Downs | T-Rex 20 | Spider Queen 40 | T-Rex 60 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| None | 51:36 | 24,196 | 0 | 174 | 2:47 | 3:41 | 4:45 |
| Tyrant | 44:12 (14% less) | 5,258 | 0 | 14.7 | 2:47 (near 2:23) | 3:41 (3:07) | 4:45 (4:00) |
| Brood | 41:04 (20% less) | 7,075 | 4,159 | 20.0 | 2:43 (2:19) | 3:33 (3:00) | 4:32 (3:49) |

The Brood finishes a little sooner, the Tyrant goes down a little less: each its role, and both under the plan's +30%.

**A trick's blow is so many seconds of the held gun's damage** (`GUN_SECONDS` in `TricksCore`, 2026-12-16): the stomp 1 s, the
bone shield 0.75, a leg's stab 0.1, the impale 0.4, a soul ray and a trophy 0.1. It was a share of one **shot**, so the same
stomp dealt 176 with a Minigun in hand and 3,200 with a Rocket Launcher, and a new gun's rate moved every set.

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

So the impale was 0.4 s of the gun and a poison stack 0.2% of max health a second (the Queen's Fangs' mark); half of each since
2026-12-23.
**The poison is the number to watch on a boss**: a boss takes `DebuffsCore`'s `POISON_BOSS_SHARE` of it, on its whole
health.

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

- **Free row**, from level 2: Gems growing a level up to a cap of 250 (400 until 2026-12-16, when it paid more than the runs
  themselves), a quarter of a level's waves to as much again; a big Gem prize every 25th.
- **A spin comes on top of a plain level's Gems, one of them however much the level took** (the user's, 2026-12-29; alone and growing with the
  level until then): on every 5th level that is no snack's, brew's or pile's (5, 35, 55, 65, 85, 95 and on), and at 12, 18, 24 and 28, as from
  5 to 35 there was none. Two on the premium row.
- **A brew comes with 3 shards of one type** (the user's, 2026-12-29: 1 to 3): 20, 40, 70, 80, 110 and on, the next horde type each time, the
  premium row's never the free one's. **Never a Boss shard**: those are won from bosses, and on days 21 and 28 (section 10). Three do not make a
  brew (one takes 4 to 10 of each of its two types): they are a taste of the lab, not a stand-in for the runs.
- **The slots a level gives are given in no other way** (the user's, 2026-12-29: "always locked and cannot be unlocked"): outfit slots 2 and 3 at 10
  and 50 (`EquipmentCore.REWARD_OUTFITS`), the emote wheel's two on the left at 25 and 75 (`EmotesCore.REWARD_SLOTS`), and the lab's level slot at
  150 (`PotionsCore.SLOT_LEVEL`), some eight weeks of a regular's hour a day away. Each stands closed in its own place under its level, LV 25; the
  others are sold as they were (six outfit slots and two emote slots at 49 Robux, the potion pass's). The potion slot was 100,000 Gems until then:
  the lab sells nothing for Gems but the bag.
- **Emotes** are the level's own, never claimed: ROCK, PAPER, SCISSORS at 5 and FLOSS at 10 (`TEmote.From`).
- **Every 15th level (never a 75th) gives a BOX SNACK, 2 on the premium row, on top of a plain level's Gems** (2026-12-29; since 2026-12-26 the
  snack alone, section 10): 200 at 15, 360 at 30, 550 at 45, 740 at 60 and 750 from 90 on, twice that on the premium row.
- **Premium row** (the `LevelPass` pass, 499 Robux): twice the free row. Against the shop (2,500 Gems for 99 Robux, a
  brew about 22 Robux; a spin was too, 8 to 9 since 2026-12-22, not worked in here) it pays 400 to 550 Robux by level 25 and 1,100 to 1,500 by 50: a player buying it
  near level 25 gets about their money's worth at once, and it pays on after.
- Where paid random items are restricted, a premium spin or brew is 150 Gems each.

### Levels that slow (2026-12-22)

At 100 XP each for ever a regular went up six levels a day and a good player twelve, so a level said nothing. The first
twenty still take 100 XP; each after takes 5 more than the one before it, up to 300 at level 60 (`PrizesCore.XpOf`).

- **The Gems an hour stay**: a level that takes 1.5 times the XP pays 1.5 times the reward on both rows
  (`LevelRewardsCore`'s `growthOf`: Gems, the piles, spins and brews, rounded). A plain level pays 250 at 20 and 750 from 61.
- **Level 100 is 21,800 XP** (9,900 before): about five weeks of a regular's hour a day, where it was sixteen days.
- **Three levels pay a prize of their own on the free row** (`SPECIAL`): an outfit slot at 10 and at 50, 10,000 Gems at 100.
- A save keeps its level and its XP into it: nothing to migrate.

### The difficulties' pay (2026-12-16)

**What opens them** (the user's, 2026-12-16; `MapsCore.UNLOCK_BOSSES`): the first boss killed on Normal opens Hard, the second
on Hard opens Nightmare, the second on Nightmare opens Hell. It was wave 50 on each, past where the economy tool's good
player ends (45). It is said as a boss, never as "wave 20" (reaching the wave is not enough), and the kill itself opens it.
`tools/lune/unlocks.luau` checks it.

**A run's Gems are worth 1, 1.5, 2 and 3 times as many on Normal, Hard, Nightmare and Hell** (`MissionsCore.PRIZE_SCALES`, laid
on by `EconomyService.AddGameplayGems`: waves, bosses, events and chests; the lobby's cards say PRIZES x3). Before, the cards
said so and only a mission's own prize did it: Hell paid the 194 Gems to wave 20 that Normal does, so the only reason to
play it was the badge. Now 194, 291, 388 and 582. The bodies are the same on every difficulty (only how they hunt and how
little rest they give changes), so a good player earns about that many times as much an hour, and has killed a boss on
each one before it to get there. Gold, XP and shards are the same everywhere. What a pay is rounded down by goes into the next one,
so a treasure spilling single Gems pays its x1.5 (and VIP its 10%) too.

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

How the classes (six until 2026-12-31, eight since: "The Slime and the Dragon" below) are balanced against each other (since 2026-12-07) with `tools/lune/classes.luau`: each class's two
abilities, ultimate and passive are played in `run.luau`'s waves beside the starter guns (crowd.luau calls its hooks, as
it calls a worn set's), on each kind's server numbers. Run it as
`TIME=0 lune run tools/lune/run.luau "$PWD" 1 45 none <Class> <level> <pro|normal|noob>`; about 15 s a run. `TUNE` tries numbers without editing data
(`TUNE="Spitter Pod.Damage=18,Frenzy.ChargeKills*=0.9,Pod.LIMIT=8"`: an ability's field at the level run, `*=` for a
share of its own value, and the pod's limit, feeding prices and `BogCore.LEVELS`): sweep with it, then write the pick
into the data and run the grid again.

**The rule** is the guns' (section 3): power follows rarity. Human (Common) < Witch (Uncommon) < Mandrake (Rare) <
Gargoyle (Epic) < Minotaur (Legendary) < Lich (Mythic), at levels 1, 4 and 6, for a normal player, **each about 40
s or more ahead of the one below** (a class must beat the one under it clearly, not tie it: the user's, on the Gargoyle
and the Witch); a pro and a noob are checked for the same order as far as the measure can tell. **And a class just bought
must not play worse than a cheaper one at the top**: with the head start (below) it starts at level 4, so a class's level 4
is held against the level 6 of the one under it. **The measure** is the whole run's time to wave 45 with the downs beside
it: a class is stronger when its run is shorter.

**One run tells nothing** (found 2026-12-22): a gun step bought a wave sooner or later moves the whole run, all its seeds
together, so one run is off by one to two minutes and more seeds in it hardly help. The grids to 2026-12-16 were one run a
class, and read the Witch 90 s ahead of the Human where she was 18 s behind. So a class is **eight runs of four seeds**
(`SEEDS=4` with `SEED_FROM=1`, `5`, `9` to `29`), averaged. Every class meets the same eight, so a gap between two is good
to about 10 to 20 s. A sweep compares its candidates on the same eight too. The whole grid is 432 runs, about a quarter of
an hour on 24 cores.

**The players** are three bots (`SKILLS` in classes.luau), so a class that needs a good aim to work is seen: a pro casts
the moment an ability is ready and aims at the spot that takes the most bodies; a normal player reacts in 0.6 s and
aims at the nearest body, 2 studs off; a noob reacts in 2.5 s, aims at any body in reach, 4 studs off, and sits on a
charged ultimate for 6 s. What the server aims by itself (a Grasp's hunt, the swoops, the guards, the Orbital Cannon's
beam, the smart aim round a splash's crosshair) is the same for all three.

**Gold**: abilities may spend 30% of each wave's Gold while a gun step is left to buy, then everything (a player with
the Minigun holds 50,000 by wave 45 otherwise). The Human spends about 43,500 in a run, the dearer classes 21,000 to
43,000 since 2026-12-22, as their waves end sooner; the price climbs (section 7) decide which ability gets cast. **Measured with `TIME=0`** (since 2026-12-17, section 9, "The boss at any wave"): with the bosses, the pod and the
events coming by time, a slower class meets them sooner and the grid shrinks to hide what it is slower by.

**Set again on 2026-12-22** (and on 2026-12-25, whose numbers stand: "The ultimate's charge" below). Read as above, the old numbers had no order below the Lich: at level 1 the Witch was behind
the Human, and the Mandrake, the Gargoyle and the Minotaur within 34 s of each other. A Human at level 6 also beat every
class but the Lich at level 1 by one and a half to three minutes, so a purchase played worse than what it replaced. The Human is as it
was; the five sold are stronger, most of it at levels 2 to 4. Normal player, time to wave 45 and downs:

| Class | Level 1 (before) | Level 4 (before) | Level 6 (before) |
| --- | --- | --- | --- |
| Human | 28:28, 35 (the same) | 26:20, 25 (the same) | 25:32, 21 (the same) |
| Witch | 27:36, 28 (28:46, 39) | 25:22, 10 (26:35, 18) | 24:04, 6 (24:50, 9) |
| Mandrake | 26:34, 18 (27:44, 25) | 24:24, 9 (26:53, 21) | 23:25, 9 (24:26, 10) |
| Gargoyle | 25:46, 5 (27:24, 5) | 23:48, 3 (25:58, 4) | 22:29, 1 (24:27, 2) |
| Minotaur | 25:10, 12 (27:10, 26) | 22:49, 6 (25:02, 18) | 21:47, 3 (23:25, 12) |
| Lich | 24:26, 13 (25:17, 19) | 22:10, 7 (23:50, 14) | 20:57, 4 (22:12, 10) |

The gaps, in the order above: 52, 62, 48, 36, 44 s at level 1; 58, 58, 36, 58, 40 at level 4; 88, 39, 56, 42, 50 at level 6.

| Player | Level | Human | Witch | Mandrake | Gargoyle | Minotaur | Lich |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Pro | 1 | 26:38 | 24:52 (26:52) | 25:58 (27:29) | 25:39 (28:07) | 23:21 (25:33) | 23:43 (24:30) |
| Pro | 4 | 24:04 | 23:00 (24:07) | 23:52 (26:04) | 23:40 (26:12) | 21:12 (23:16) | 21:11 (23:03) |
| Pro | 6 | 23:45 | 21:56 (22:42) | 22:16 (24:10) | 22:55 (24:25) | 20:18 (21:41) | 19:56 (21:20) |
| Noob | 1 | 26:50 | 28:53 (29:53) | 27:21 (28:22) | 28:10 (30:14) | 26:05 (27:35) | 26:19 (26:38) |
| Noob | 4 | 24:58 | 26:48 (27:48) | 24:41 (27:12) | 25:35 (27:23) | 23:56 (25:43) | 24:31 (25:41) |
| Noob | 6 | 24:44 | 25:18 (26:11) | 23:44 (24:56) | 23:55 (25:14) | 22:42 (24:07) | 23:10 (24:18) |

The order does not hold everywhere for those two: a pro's Witch passes the Mandrake and the Gargoyle (a good aim is worth
the most to her), a noob's Human still passes the Witch (what the Human has aims itself), and the Minotaur ties the Lich
for both (the Lich was about a minute ahead of it at level 1 before).

**What moved** (level 1 / the levels that set it; before in brackets):

- **Witch**: Midnight Ride's charge 66 / 60 / 58 kills (80 / 72 / 65); the Cauldron's boil 96 / 104 (78 / 85); Potion Toss's
  splash 105 at level 3 (95).
- **Mandrake**: Big Bite every 10 s, 8 at level 4 (12, 10), each cast adding 8 Gold (10); a pod's health 90 (80) and thorns 18 / 20
  / 21 / 23 (16 / 17 / 18 / 19); Overgrowth's charge 120 at level 4 and 108 at level 6 (144, 119). **A pod's health is the edge
  below**: 100 was worth over a minute alone.
- **Gargoyle**: Shatter every 7 s (8), each cast adding 5 Gold (10), its shards 80 / 100 / 115 / 140 (70 / 85 / 100 / 130);
  Stone Ward's landing 100 / 160 / 200 / 250 (70 / 100 / 140 / 180); Awakening's swoops 340 / 480 / 560 / 620 (260 / 320 / 420 / 460), its
  charge 90 / 72 / 68 (103 / 95 / 76). **Shatter's price was what held the class**: harder or quicker shards did nothing at the
  same Gold.
- **Minotaur**: Frenzy's charge 44 / 38 / 36 (64 / 57 / 51); the Ghost Axe 230 / 300 / 420 / 560 (180 / 240 / 320 / 480); the Bull
  Rush's heap 80 / 130 / 200 / 300 (60 / 95 / 140 / 240).
- **Lich**: Doomsday's charge 56 / 46 / 44 (71 / 66 / 60); at level 4, Corpse Lance's spikes 135 (120) and the Grasp 390 (340).

**The head start** (2026-12-22, the user's go): a class just got, for Gems, in a bundle, as a gift or as a prize, starts with
its three abilities at **the average level of the best class owned, rounded down, at most 4** (`AbilitiesCore.StartLevel`,
given in one place, `AbilitiesCore.GiveClass`). Levels 5 and 6 ask for shards, so they are always earned on the class itself.
A class owned already never changes, and no saved level goes down. The classes screen shows a class not owned at the levels it
would start at. A cheaper class at the top against the next one just bought (plus: the new one is ahead):

| From, at level 6 | To | Normal: level 1, before | Normal: level 4, now | Pro, now | Noob, now | Normal, once at 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Human | Witch | -193 s | +11 s | +45 s | -124 s | +88 s |
| Witch | Mandrake | -174 s | -20 s | -116 s | +37 s | +39 s |
| Mandrake | Gargoyle | -178 s | -23 s | -84 s | -112 s | +56 s |
| Gargoyle | Minotaur | -163 s | -20 s | +104 s | -1 s | +42 s |
| Minotaur | Lich | -112 s | -23 s | -53 s | -109 s | +50 s |

For a normal player that is a tie in a run of 22 to 25 minutes, with two levels still to buy. What it costs the Gem sink is
in section 18.

**What moved before** (2026-12-16 and 17: after the crowd's spacing had put the free Human ahead of every class sold, then after
the waves' health and the guns moved, section 9, "The steps as spikes", abilities growing with the waves). Its times are single runs:

- **Human**: the Orbital Cannon's levels had made it three times itself (11 s, 12 studs), and **a beam that long fills its
  own next charge**, so its charge did nothing to the run (110 to 200 kills, the same 26 minutes). Its levels add half a
  second, half a stud and boss damage now; the foam's and the Decoy's last levels came down a little.
- **Witch**: her potions and her cauldron hurt more, her ride charges a little sooner. Her heals on others still count for
  nothing here, so she is worth more than this in a squad.
- **Mandrake**: the giant charges later. **Gargoyle**, **Minotaur** and **Lich**: sooner.
- **Run the grid after anything that changes how the crowd stands or an ability's reach**.
- **Lich, 2026-12-17** (Corpse Lance's ring, PlanAbilities.md): every cast spears the 10 nearest bodies within 16 studs
  (14 and 19 by its levels) and fires its own five spikes, the piles' on top. Corpse Lance deals 1.7 times what it did
  over a run (normal, level 1: 371,000 to 621,000), and the Lich ran 17 s faster at level 1 and 34 s at level 6
  (24:39, 21:30). Its last level's spike damage barely moved that (160 to 245: 15 s): the kills fill Doomsday sooner,
  so **Doomsday's charge took it back** (57 / 50 / 42 kills to 62 / 54 / 46), the run where it was with Corpse Lance
  carrying more of it. Pro 24:17, 23:41, 20:51; noob 26:26, 25:42, 24:14. What it was for is measured in "The first
  waves" below.

### The first waves (2026-12-17)

**A class is judged at the start too, not only by its whole run** (the user's, 2026-12-17: the Decoy and the Bull Rush
"feel safe" and pay from the first wave, Corpse Lance had to be built up). Measured as a whole class, never one ability
alone: the Human's Decoy kills and lures while its Foam Cannon kills nothing but holds and makes the crowd brittle.

- **The measure**: `run.luau ... 1 10` and `1 20` (waves 1 to 10 and 1 to 20), level 1, `SEEDS=12` (the early waves
  swing: one weaker ultimate came out safer on 3 seeds), at `SHARE=0.3` and `SHARE=0.6` (a player who leans on their
  abilities). Beside time and downs a class run prints **left alone**: the share of the fight with no body in reach of
  the player, one walking to a Decoy, a statue or a pod not counted. It is the time a lure, a wall or a throw buys,
  which a damage figure never shows (gun alone: 64% to wave 10, 52% to 20).
- **What it found**: early casts are bought with Gold, not held by cooldowns (about one cast an ability by wave 5),
  so **a price is the lever for the start** and an ultimate's charge the lever for the run; and the paid classes kept
  their power in their ultimates, the Human in its abilities: its pair was the best pair of all to wave 20 (5.0 downs,
  68% left alone, where the paid pairs went down 9 to 10 times, about the gun's 10.7).
- **The bot cast Corpse Lance with 3 bodies within 50 studs**, so its ring mostly speared nothing: it now casts paid
  ones once 3 are inside the ring (as a player does), worth 2.7 fewer downs by wave 20 on its own (`SHARE=0.6`).
- **What changed**: the ring Stuns what it spears for 2 s (no swing, a tenth of its speed: `LichCore.Lance.RING_HOLD`,
  `RING_SLOW`); first casts cheaper for Corpse Lance (40 to 30), the Bull Rush (45 to 30), the Ghost Axe (55 to 40)
  and Big Bite (45 to 35); the Decoy dearer (40 to 55: cheap, its lure made the free class the safest of all once a
  player leaned on it); Corpse Lance's piles counted from anywhere on the field (the user's: they were gathered within
  25, 32 and 40 studs by level; a far pile's spikes hunt round it), its last level's spike damage 245 to 210; and the
  ultimates took back what the run gained (Doomsday 62 / 54 / 46 kills to 71 / 66 / 60,
  Frenzy 61 / 53 / 46 to 64 / 57 / 51, Overgrowth 150 / 125 / 108 to 180 / 144 / 119), every whole run within 20 s of
  where it was. A cheaper Cauldron (60 to 45) was tried and left out: it barely moved the start and made the Witch's
  whole run 30 s slower. A weaker Decoy pop (70%, 50%) was tried and left out: the same safety to wave 20, a run 40 to
  110 s slower.

Normal player, level 1, time / downs / left alone (before is the game as it was, with the bot's Corpse Lance fixed):

| Class | Waves 1-20, `SHARE=0.3` | Waves 1-10, `SHARE=0.6` | Waves 1-20, `SHARE=0.6` |
| --- | --- | --- | --- |
| Human | 10:20 / 4.3 / 68% (was 10:15 / 4.4 / 68%) | 3:09 / 1.2 / 79% (2:52 / 0.1 / 89%) | 10:33 / 5.3 / 72% |
| Witch | 10:04 / 5.2 / 61% | 2:41 / 0.0 / 82% | 9:23 / 2.8 / 74% |
| Mandrake | 10:15 / 3.4 / 67% (10:27 / 5.5 / 66%) | 2:46 / 0.0 / 88% (2:53 / 0.4 / 80%) | 10:07 / 3.9 / 76% |
| Gargoyle | 10:35 / 0.2 / 96% | 3:15 / 0.0 / 92% | 10:44 / 0.2 / 94% |
| Minotaur | 9:37 / 4.5 / 66% (9:37 / 4.3 / 66%) | 2:51 / 0.4 / 75% (3:06 / 1.2 / 67%) | 10:21 / 7.8 / 61% |
| Lich | 9:09 / 3.9 / 69% (9:34 / 5.2 / 63%) | 2:57 / 1.2 / 68% (2:57 / 1.3 / 66%) | 9:32 / 4.0 / 68% |

**After the numbers of 2026-12-22** (the same measure) the start is where it was, but for the Gargoyle 37 s quicker to wave 20 and
the Minotaur going down less when leaned on. The Human is the same to the second:

| Class | Waves 1-10, `SHARE=0.3` | Waves 1-20, `SHARE=0.3` | Waves 1-10, `SHARE=0.6` | Waves 1-20, `SHARE=0.6` |
| --- | --- | --- | --- | --- |
| Human | 3:08 / 0.5 / 77% | 10:20 / 4.3 / 68% | 3:09 / 1.2 / 79% | 10:33 / 5.3 / 72% |
| Witch | 3:09 / 1.3 / 67% (3:14 / 1.3 / 64%) | 10:01 / 5.2 / 62% | 2:50 / 0.4 / 75% (2:41 / 0.0 / 82%) | 9:19 / 2.4 / 72% |
| Mandrake | 3:06 / 0.3 / 73% (3:08 / 0.3 / 72%) | 10:06 / 2.2 / 70% | 2:48 / 0.1 / 86% (2:46 / 0.0 / 88%) | 9:51 / 2.2 / 78% |
| Gargoyle | 2:57 / 0.0 / 94% (3:12 / 0.0 / 94%) | 9:58 / 0.0 / 96% | 2:59 / 0.0 / 91% (3:15 / 0.0 / 92%) | 10:21 / 0.2 / 95% |
| Minotaur | 2:50 / 0.7 / 71% (2:55 / 0.8 / 72%) | 9:29 / 3.5 / 64% | 2:49 / 0.8 / 75% (2:51 / 0.4 / 75%) | 9:44 / 5.0 / 66% |
| Lich | 2:39 / 0.7 / 76% (2:42 / 0.8 / 74%) | 9:16 / 4.0 / 67% | 2:52 / 1.1 / 68% (2:57 / 1.2 / 68%) | 9:41 / 4.5 / 66% |

What it still does not show: the Bull Rush carries its Minotaur out of the crowd (the bot stands still, so the
Minotaur's ability-heavy run reads weakest here, against the user's feel in play); the Witch's heals on teammates
count for nothing solo, so she is the least left alone at `SHARE=0.3`; a Lich leaning on its abilities is still less
left alone than the Human to wave 10 (68% to 79%), with the same downs and a minute and more ahead by wave 20.

The runs before that, normal player (2026-12-08, after the Mandrake was placed and the ladder spaced; the gun alone runs 47:55 with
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

### The ultimate's charge (2026-12-25)

A player's suggestion ("Gain more ult by using abilities instead of gun spamming") and the user's: an ultimate takes as long
to fill in wave 60 as in wave 10, an ability's kill fills what it did, a weapon's less. Until then every kill charged 1, in any
wave, so the same ultimate filled two to four times as fast from wave 23 as in wave 10.

**The rule** (`RoundCore.GetUltimateCharge`, on the server alone; no `ChargeKills` changed): an ability's kill charges 1 and
any other (a gun's, a relic's, a trick's, a nuke's) `OTHER_KILL_CHARGE`, 0.5, both divided by `KILL_PACE`: 1 to wave 10, 2.6 at
wave 22, 3 at wave 60, straight lines between and on past it. So nothing fills faster than it did.

**Why the pace is that shape**: what matters is bodies a second, not bodies. From wave 10 to 22 they come about 2.6 times as
fast (the last guns); after it a wave's bodies and its seconds grow together. Against wave 10, wave 60 is 2.2 to 2.6 times as
fast for the model's player, who stands and skips nothing, about 3 at half the model's time, and about 4 for one held only by
the skip. The line sits between them: a slow player's last waves fill slower, one who skips everything fills quicker.

**The five sold classes were set again with it** (the user's go, the same day). The charge took most from them, since their power is
in their ultimates: the rule alone left the Gargoyle behind the free Human at levels 1 and 4 and the Minotaur behind it at
level 6. **No ultimate's `ChargeKills` was touched** (an ability's kill fills what it did); their abilities were raised, which
is where the user wants the play. Normal player, time to wave 45, downs after the comma (in brackets: before the charge
changed, then with it alone):

| Class | Level 1 | Level 4 | Level 6 |
| --- | --- | --- | --- |
| Human | 25:49, 30 (24:42; the same) | 23:56, 22 (22:43; the same) | 23:34, 21 (22:06; the same) |
| Witch | 25:01, 34 (24:04; 25:36) | 23:08, 17 (22:26; 23:51) | 22:27, 16 (21:23; 23:11) |
| Mandrake | 24:36, 23 (20:50; 24:54) | 22:42, 13 (19:56; 23:26) | 21:34, 8 (19:16; 21:42) |
| Gargoyle | 24:02, 13 (22:34; 26:45) | 22:23, 3 (20:52; 24:59) | 20:36, 1 (20:10; 22:03) |
| Minotaur | 22:44, 15 (22:01; 25:09) | 21:02, 9 (20:09; 23:26) | 20:06, 6 (19:19; 22:46) |
| Lich | 22:15, 14 (21:04; 23:31) | 20:32, 8 (19:36; 21:24) | 19:34, 4 (18:31; 20:06) |

The order holds at every level, but not every gap is the 40 s asked for: 48, 25, 34, 78, 29 s at level 1; 48, 26, 19, 81, 30 at
level 4; 67, 53, 58, 30, 32 at level 6. A class just bought at level 4 against the one under it at level 6: Witch +26 s,
Mandrake -15, Gargoyle -49, Minotaur -26, Lich -26. Pro, levels 1 and 6 (four blocks): Human 25:39, 24:08; Witch 24:24,
21:19; Mandrake 24:46, 22:30; Gargoyle 25:13, 20:11; Minotaur 21:57, 19:26; Lich 22:18, 19:23. Noob: 25:52, 23:50; 25:24,
22:12; 25:04, 22:17; 26:07, 22:11; 23:14, 20:43; 23:30, 20:42. The Gargoyle's noob is 15 s behind the Human's at level 1, and
the Minotaur ties or passes the Lich for both, as on 2026-12-22.

**What moved** (level 1, then the levels that set it; before in brackets):

- **Witch**: Potion Toss 86 / 116 / 122 (78 / 105 / 110); the Cauldron 114 / 128 (96 / 104).
- **Mandrake**: thorns 21 / 22 / 24 / 25 (18 / 20 / 21 / 23); Big Bite 190 / 230 / 300 / 350 (180 / 220 / 290 / 350), every 9 s (10).
- **Gargoyle**: Shatter 30 Gold and 3 more a cast (40, 5), 145 / 160 / 175 / 185 a shard (80 / 100 / 115 / 140), 8 shards a statue
  and 9 at level 3 (5, 7, 9), every 6.5 s and 5.5 at level 5 (7, 6). **More shards never hurt a boss more**: a volley's each go
  at a body of their own. Its cooldown does nothing to a run, its price does.
- **Minotaur**: **the Bull Rush's price grew faster every cast (`CostStepGrowth` 3) and ate the class's Gold by the late
  waves**: 6 more a cast now (12), nothing more. That was worth more than any damage. Heap 140 / 210 / 320 / 500 (80 / 130 / 200
  / 300), half width 5.5 / 7 (4 / 5.5), every 9 s, 7 at level 5 (12, 9). Ghost Axe 370 / 460 / 640 / 900 (230 / 300 / 420 / 560), 30 / 34 /
  38 studs long (24 / 28 / 32), half width 7.5 (6), every 11 / 9 / 7 s (13 / 11 / 8), 4 more a cast (8).
- **Lich**: Corpse Lance 88 / 116 / 168 / 228 a spike (65 / 90 / 135 / 210), 5 more a cast (8), every 5.5 s at level 5 (6). Grave Grasp
  255 / 320 / 470 / 570 (200 / 260 / 390 / 520), radius 8.5 / 9.5 / 10.5 (7 / 8.2 / 9.5), every 9 s, 7.5 at level 5 (12, 9.5), 5 more a
  cast (8).
- **What did nothing**: longer or harder ultimates (Awakening's swoops half as hard again and 1.4 times as long: 8 s; Frenzy 1.4
  times as long: 1 s; Doomsday's guards: 2 s), and a cheaper, harder Stone Ward.

**The Decoy's price, tried and not changed** (2026-12-25, a player's "make decoys actually do something"; the same eight blocks,
levels 1 / 4 / 6). Its `CostStepGrowth` is 4: at 3 the Human runs 25:29 / 23:37 / 23:16 (4 more casts a run), at 2 25:18 / 23:27 /
23:19 (6 more), which leaves the Witch 17 and 19 s ahead at levels 1 and 4; at 0 24:22 / 22:17 / 21:52 with 10, 5 and 3 downs, ahead
of the Witch and the Mandrake at levels 1 and 4: the climb is what holds the free class in its place.

Seconds to fill, each wave's countdown counted, normal player, no skips (before the change -> now). Every one is longer than
it was, and close to flat over the run:

| Class, level | Waves 8-12 | 18-22 | 31-40 | 51-62 |
| --- | --- | --- | --- | --- |
| Human 1 | 102 -> 128 | 25 -> 106 | 25 -> 130 | 39 -> 210 |
| Witch 1 | 39 -> 72 | 20 -> 76 | 16 -> 61 | 22 -> 102 |
| Mandrake 1 | 103 -> 180 | 54 -> 226 | 30 -> 151 | 33 -> 269 |
| Gargoyle 1 | 58 -> 94 | 28 -> 97 | 18 -> 80 | 25 -> 137 |
| Minotaur 1 | 26 -> 47 | 13 -> 45 | 12 -> 41 | 16 -> 41 |
| Lich 1 | 32 -> 55 | 16 -> 59 | 15 -> 49 | 19 -> 64 |
| Lich 6 | 18 -> 36 | 11 -> 34 | 10 -> 30 | 12 -> 27 |

(`run.luau` prints it as `RAWCHARGE wave seconds ability-kills other-kills`: the seconds the meter was filling and the kills
that filled it.)

### The Slime and the Dragon (2026-12-31)

**The targets** (the user's, PlanAbilities.md): the Slime (Common, 1,500 Gems) about 20 s ahead of the Human and never ahead of the Witch; the Dragon
(level 250 or its bundle) about 20 s ahead of the Lich, no more: play gives the same class Robux does. Dealt in `tools/lune/slimedragon.luau` on their
server kinds' numbers, and held against the makers' own headless checks on the same crowds: Slime Ball 8.9 times its damage (8.9), the pad 78 times over 49 bodies
(75), a breath 10,738 (10,608), a tornado 23,262 (27,360: the model's is 15% low). The other classes were measured again beside them, as `tools/lune/classgrid.py` does it
(the eight blocks of four seeds, a cell a place in the PC's queue). Normal player, time to wave 45 and downs (before in brackets):

| Class | Level 1 | Level 4 | Level 6 |
| --- | --- | --- | --- |
| Human | 25:14, 29 | 23:41, 22 | 23:12, 18 |
| **Slime** | **24:51, 28** (22:23, 11) | **23:30, 21** (21:20, 8) | **22:46, 19** (20:47, 7) |
| Witch | 24:22, 31 | 22:11, 13 | 21:24, 12 |
| Mandrake | 24:10, 21 | 22:30, 12 | 21:28, 8 |
| Gargoyle | 23:57, 12 | 21:35, 2 | 20:01, 0 |
| Minotaur | 22:02, 14 | 20:36, 9 | 19:55, 6 |
| Lich | 22:16, 14 | 20:25, 8 | 19:19, 4 |
| **Dragon** | **21:55, 9** (21:34, 9) | **20:01, 2** (20:07, 4) | **19:05, 1** (19:22, 1) |

The Slime is 22, 12 and 26 s ahead of the Human, the Dragon 21, 24 and 14 s ahead of the Lich (its tornado hunting as below; 28, 29 and 13 with the one it was made with). **As it was made the Slime tied the Lich**, for 1,500 Gems.

| Player | Level | Human | Slime | Witch | Minotaur | Lich | Dragon |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Pro | 1 | 24:59 | 24:24 | 23:28 | 21:10 | 21:59 | 21:31 |
| Pro | 4 | 23:14 | 22:45 | 20:57 | 19:58 | 20:06 | 19:39 |
| Pro | 6 | 22:56 | 22:18 | 20:34 | 19:14 | 19:04 | 18:39 |
| Noob | 1 | 25:04 | 24:43 | 24:20 | 22:24 | 23:03 | 21:47 |
| Noob | 4 | 23:15 | 24:07 | 22:40 | 20:52 | 21:36 | 19:39 |
| Noob | 6 | 23:07 | 23:28 | 21:27 | 20:08 | 20:15 | 18:36 |

**The Fire Tornado hunts as the Orbital Cannon's beam** (the user's, 2026-12-31: "it should move mostly like the orbital cannon"): straight at the thickest crowd in reach at 22 studs a second, a boss counting for 12, no turning circle, no slowing in a crowd, over walls. At its old blows that put
the Dragon 61, 49 and 27 s ahead of the Lich (levels 1, 4, 6), so a blow is 18 / 24 / 31 / 46 (26 / 33 / 40 / 52): 21, 24 and 14 for a normal player, 28, 27 and 25 for a pro (60 at level 1 before), 76, 117 and 99 for a noob. Damage alone, level 1: 18 leads by 21, 21 by 36, 26 by 61.

**Open: the target does not hold for a noob** (measured with the first tornado). Their Dragon is 89 to 121 s ahead of their Lich (50 to 90 ahead of their Minotaur, the noob's best until now) and a pro's 60 at level 1: a tornado hunts
by itself, a breath is held and swept, and a dragon has health and a shield to stand in. **It is the Fire Tornado**: it deals a noob as
much as a normal player on fewer casts (2.05 million beside 1.81 at level 1), where every other ability of the three loses a fifth to a third in weak hands. One number at a time, the Dragon's lead over the Lich at
levels 1, 4 and 6 (normal, then noob; 28 / 28 / 13 and 89 / 121 / 98 as it is): its damage down 15% 13 / 12 / -2 and 66 / 102 / 83; its life down a quarter 2 / 3 / -12 and 53 / 101 / 90; its cooldown up a quarter 23 / 19 / 5 and
82 / 117 / 97; twice the blows taken in the form 28 / 28 / 13 and 89 / 121 / 98. So none brings a noob under 60 and leaves the normal player's 20: left as it is. What would is a tornado that goes where it is aimed; the user chose the hunting one. Their Slime
falls 51 and 21 s behind their Human at levels 4 and 6, as the Witch's did: what the Human has aims itself.

**What moved** (level 1 / the levels that set it; before in brackets), data alone, never a time, a speed, a size or a count:

- **Slime Ball**: 36 / 43 / 50 / 54 / 58 (60 / 75 / 90 / 90 / 110), 6 Gold more a cast (5). Level 5 adds damage to its wider splat.
- **Bounce Pad**: 70 / 84 / 94 a splat (110 / 140 / 170), 10 more a cast (7).
- **Giant Slime**: 60 / 52 / 50 kills to fill (44 / 38 / 36); its burst as it was.
- **Fire Breath**: 24 / 31 / 44 a blow (24 / 30 / 38), 9 more a cast (7). **Fire Tornado**: 18 / 24 / 31 / 46 since it hunts as the beam (26 / 33 / 40 / 52 before that, 26 / 33 / 33 / 41 as made), 12 more a cast (9).
- **Dragon Form**: 360 / 460 / 600 / 860 (420 / 560 / 560 / 760).

**What each lever did** (level 1, alone): the ball's damage or the pad's down a third 24 to 30 s, a steeper price 17 to 24, the giant's charge 44 to 80 60 s. **The Dragon hardly answers to its charge** (48 to 66 kills: 1 s): it is
out so long that the meter fills behind it, and most tornadoes are the free ones of the form. Its form's damage and the tornado's are its levers.

**Each level bought** (seconds of a normal run): Slime 24, 12, 46, 14, 30; Dragon 33, 46, 33, 33, 17. The Dragon's level 4 bought 2 (its charge and the tornado's size alone), for 3,225 Gems: it adds damage now. The Slime's
3rd and 5th are inside the noise. **Just bought at level 4** against the one under it at level 6: the Slime 18 s behind the Human, the Dragon 37 behind the Lich, as the others are.

**The start** (level 1, twelve seeds): to wave 10 leaning on the abilities (`SHARE=0.6`) the Slime 2:28 with 0.8 downs beside the Human's 2:39 and 0; to wave 20 8:16 and 5.8 beside 8:32 and 4.7 (Witch 8:04, 4.1; Lich 7:44, 2.7; Dragon 7:23, 1.7).

**Bosses**, by hand as below (wave 20, a boss with nobody round it, levels 1 and 6): Slime 150 and 358 a second beside the Witch's 201 and 356; Dragon about 270 and 750 beside the Lich's 254 and 875. With twenty monsters round
the boss the pad's fall on it too, about 230 more at level 6. No boss number was needed.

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
- **The Slime and the Dragon travel** (`slimedragon.luau`): the player stays at the origin and the field goes past them, so a flight leaves the crowd to walk after it, on an open floor. On a map its walls end a pass early and
  a player leads the crowd into one: the Dragon is worth more there, and the giant less in a corridor (it squeezes). Nobody bounces off the pad to get away, bursts the slime early, or stops breathing to run.
- **Bosses**: an ability on a boss is not counted (run.luau's boss fights are the gun's). By hand, every blow of the two
  abilities landing at each cooldown on a boss at wave 20, the most they can do at level 6 went, on 2026-12-22, from 647 to 734 a
  second for the Gargoyle (all eight statues in reach of him), 341 to 413 for the Minotaur, 254 to 296 for the Witch, 94 to
  118 for the Mandrake, and stayed 714 for the Lich, beside a gun's 315 to 685. **Since 2026-12-25**: 984 for
  the Gargoyle, 875 for the Lich, 828 for the Minotaur, 356 for the Witch, the Mandrake the same. The Orbital Cannon's boss
  share is a share a tick, so its shorter beam takes a third less off a boss.
- **Health levels, cards other than Damage, potions and equipment** are not in it.

## 16. The black market

The Spider Queen's shop (PlanBlackMarket.md): six weapons a half hour for shards. `BlackMarketCore` holds the rules,
`tools/lune/run.luau`'s last table what a run pays in shards, `tools/lune/blackmarket.luau` the pool, the prices and the
odds. Set on 2026-12-14, the shards made types and the Epic to Mythic weapons the market's alone on 2026-12-15.

**What a run pays in shards** (`run.luau <players> 60 none`, the Baseplate, a player's from the run's start). A wave
body's shard goes to its killer (`Chance` 3-5%), so a party's player gets their share of the wave; a boss's to every
player at 50%. Gems: the waves' 10 a wave (treasure bodies off). **The rows of 2 and 4 are the killers' alone**: since
2026-12-22 a teammate near a kill has a chance of a shard too, so all but the Boss's are 1.2 and 1.36 times these (1.3 for
three; section 9, "How a squad shares a run"). The prices were left on the row below.

| Players, wave | Gems | Basic | Fast | Explosive | Heavy | Armored | Magic | Boss |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1, 20 | 194 | 11.8 | 7.8 | 3.7 | 4.1 | 3.5 | 3.9 | 0.5 |
| 1, 40 | 388 | 42.6 | 30.4 | 13.9 | 18.2 | 13.8 | 16.7 | 1.0 |
| 1, 60 | 582 | 93.2 | 67.6 | 30.8 | 41.4 | 30.7 | 37.8 | 1.5 |
| 2, 40 | 388 | 32.2 | 23.0 | 10.5 | 13.8 | 10.4 | 12.6 | 1.0 |
| 4, 40 | 388 | 26.6 | 19.0 | 8.7 | 11.4 | 8.6 | 10.5 | 1.0 |
| 4, 60 | 582 | 58.3 | 42.2 | 19.3 | 25.9 | 19.2 | 23.6 | 1.5 |

**The seven types** (`Data/Shards`): Basic (Mummy), Fast (Tomb Cat, Pterodactyl), Explosive (Statue), Heavy (Croc Brute
7.5%, Stone Colossus 25%, Long Neck 25%, none from the T-Rex's guards), Armored (Sarcophagus Guard), Magic (Cursed Priest, Embalmer), Boss (every boss). **A new enemy
raises its type's income**: give it a lower `Chance`, or measure again and copy the row below.

- **A shard price takes half the time the weapon's Gems would from runs alone** (`TIME_SHARE`, 0.85 until 2026-12-16: runs
  are about a quarter of a player's Gems and all of their shards, so a market weapon took four to five times as long as
  one sold for Gems at its price; now about twice): each kind asks for its Gems price times the shards that kind pays a
  Gem (`ShardsCore.SHARDS_PER_GEM`), times 0.5 (rounded to 5 under 100, 10 under 1,000, 100 above: what a card can write). The kinds are
  earned side by side, so each one alone takes the whole of it. **The rate is a party of two's run to wave
  40**: a solo player gets a third more a Gem, four players a fifth less, and every kind pays more a
  Gem the deeper a run goes (wave counts grow, a wave's Gems do not).
- **A weapon the shop sells for Gems too asks for half as many again** (`TIME_SHARE_ALSO_FOR_GEMS`, 0.75, 2026-12-16, the
  user's: shards must not stand in for the shop). Shards come in beside the Gems, so at 0.5 they bought the shop's eleven
  weapons in 18 hours with every Gem kept for classes and levels; now 26, each about three times as long as its Gems (the
  AK-47 5.1 hours to 1.7). Hers alone stay at 0.5: they are what shards are for. A few of the shop's then ask longer than
  one of her better Epics (the Auto Shotgun 3.1 hours, the Whip 2.2).
- **Two horde types a weapon, always the same two** (`ShardsCore.GUN_KINDS`), spread so each type is asked for by seven to nine
  weapons; a Legendary or Mythic also asks for Boss shards, by the same rule: 2 to 35. **A Boss shard comes only from a
  run that reaches a boss**: a player of short runs gets horde shards and no Boss shards.
- Today's prices run from the UZI's 45 Basic and 30 Fast to the Eye Book's 1,100 Basic, 420 Magic and 35 Boss. **The lab
  spends the same shards** (a brew takes `Cost` of each of its two types, 10 Basic for one): a player who saves for a
  weapon brews less.
- **A player holds at most so many of each type** (`ShardsCore.MaxHeld`, the user's, 2026-12-18: shards never stack for
  ever): Basic 2,000, Fast 1,500, Explosive 700, Heavy 900, Armored 700, Magic 800, Boss 60. About twice the dearest
  thing each type buys (the Eye Book's 1,100 Basic), and each in proportion to `SHARDS_PER_GEM`, so every type fills
  in about the same runs (about 25,000 Gems' worth). A kill drops nothing of a full type; a potion dissolved and the
  console's gifts fill only to it; a save already over it keeps what it holds. `blackmarket.luau` fails on any
  price, market or level, over its type's cap: raise the cap with the price.
- **DOUBLE SHARDS** (249 Robux, 2026-12-21; `ShopCore.ShardsPerDrop`): a drop gives two shards at the same chance, so
  every shard price takes half the runs (the Eye Book 16 hours -> about 8 for a regular), and its owner holds twice as
  many of each type (`ShopCore.MaxShards`, the user's, 2026-12-23: Basic 4,000, Boss 120), so a type still fills in the
  same runs. Prices, `SHARDS_PER_GEM` and `MaxHeld` are for a player without it, and no price may need the pass's room.
  A pass of its own and not part of DOUBLE LUCK: nearly all of the currency is a kill's.
- Measure again after a drop chance, a spawn weight, an `IntroRound`, the boss order or a wave's Gems changes, and
  copy the 2-player, wave-40 row into `SHARDS_PER_GEM`, its horde types divided by 1.2 (the teammates' part, which
  `run.luau` now counts): copied whole, every price would go up a fifth, a solo player's too.

**The last two levels of a weapon or an ability ask for shards too** (the user's, 2026-12-16; `ShardsCore`,
`LoadoutCore.UpgradeShards`, `AbilitiesCore.UpgradeShards`), beside the same Gems as before. Levels 2 to 4 ask for Gems
alone; a starter and the Human ask for Gems all the way; no level asks for Boss shards (a player of short runs would
never finish one).

- **A weapon's level 5 asks for 10% of its price in shards and level 6 for 20%** (`SHARD_SHARES`), in its own two types: the
  AK-47 25 Basic and 8 Armored, then 50 and 15; the Eye Book 110 Basic and 40 Magic, then 220 and 85.
- **A weapon never sold for shards asks for at least as many as its tier's Mythic** (the user's: it does not matter that it
  was bought in a bundle), and the best of all for the most: the Shark Launcher 640 in all, the Eye Book 455. Its two
  types are picked for that count as well as for what it is.
- **An ability asks for its class's one type** (Witch and Lich Magic, Mandrake Basic, Gargoyle Armored, Minotaur Heavy): the
  three between them ask for what a weapon of the class's price would, at least 5 and then 10 each (the Witch's).
- Hours of runs for both levels, nothing else bought with the shards: a tier 1 weapon under half an hour, the AK-47 0.8 for
  a regular, the Eye Book 4.6, the Shark Launcher 5.2, the Lich's three abilities 5.0 (a new player three times that, a
  good one half). Under a third of the weapon's own price, so levelling never costs more shards than the next weapon.
- `tools/lune/levels.luau` presses every one on the real services; `economy.luau`'s last table is the hours.

**Robux, any time** (`BlackMarketCore.ROBUX`, 2026-12-15; the user asked for other games' prices): tier 1 Fireball 49,
Hand Crossbow 79, Spatula 99; tier 2 Whip 129, Boombox 149, Dice Cup 199; tier 3 Freeze Ray 299, Lightning Staff 349,
Electric Guitar 449; tier 4 Harpoon Gun 499, Laser Cannon 649, Eye Book 799. Since 2026-12-31 the melee weapons too, each at its tier's other weapon of its rarity (the user's yes):
Boxing Gloves 49, Katana 299, Vacuum 349, Jackhammer 499. The dearest stays under a class bundle (Lich
899) and the Harpoon Gun under the Arsenal Bundle (599), which holds it. Looked up that day: Grow a Garden 2's seeds about
34 (Uncommon) to 899-1,199 (Mythic) and 1,499-1,599 for its Robux-only Super, from one fan wiki; Grow a Garden's restock
79; Survive a Million Monkeys' class bundles 899 and 949, no single gun for Robux found.

**The odds** (`blackmarket.luau`, worked out exactly by `BlackMarketCore.Odds` and matched by 200,000 windows rolled):
each weapon weighs its rarity's weight (Uncommon 40, Rare 25, Epic 18, Legendary 11, Mythic 6), one cocoon a tier and
two of any tier.

| | Uncommon | Rare | Epic | Legendary | Mythic |
| --- | --- | --- | --- | --- | --- |
| A cocoon | 57.9% | 14.0% | 14.2% | 8.9% | 4.9% |
| A stock holds one | 99.8% | 63.9% | 63.1% | 44.5% | 26.8% |
| Each weapon of it, a stock holds it | 41-47% | 28% | 21-23% | 14-16% | 8-9% |

(23 weapons, the Freeze Ray on since 2026-12-23.)

- **A Mythic is in about one stock in four**: a player who looks 3 times a day spread over it sees one on 65% of
  days, 6 times 86%, once 30% (with the guarantees, below). Most days for one who checks back, never every time.
- **Guaranteed: a Mythic at least every 8 half hours (4 hours), a Legendary every 4 (2 hours)** (the user's,
  2026-12-14; `BlackMarketCore.GUARANTEED`). A stretch that would run longer has one put into its last window's any-tier
  cocoon (the one of lower rarity). The roll alone leaves a Mythic out of 8 stocks running 1 time in 12, a Legendary out
  of 4 running 1 time in 10, so the guarantees move the odds a little: a stock holds a Mythic 29.3% of the time (26.8%
  by its roll), a Legendary 49.2% (44.5%). The table above is the roll alone; `blackmarket.luau` prints both and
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
- **Since 2027-01-01 the six melee weapons Gems sold are not in it** (section 17, "The weapons achievements give"): 29 weapons. A cocoon is now 44.3% Uncommon,
  12.9% Rare, 25.0% Epic, 13.4% Legendary and 4.3% Mythic, and a stock holds a Mythic 26.9% of the time with the guarantees.
- A restock skips what its buyer owns; its odds are worked out for their pool (`Odds(owned)`, about 5 ms under lune:
  once as the screen opens, never a frame).

## 17. The achievements

`AchievementsCore.LIST`, set on 2026-12-16. Sixty-one since 2027-01-01 (nine of them give a weapon, below), and ten more the same day (below): sixty-six in the live game, **369,900 Gems**, and seventy-one where the waves past 20 are on, **416,900**, each paid once (the Decoy's 67, Gangnam Style and Dab, Common, 100 each, and RESCUE BRAVO, Rare, 500; each also gives its emote). The T-Rex has two since then: BONE TO PICK (the Broken one, Rare, 400) and
EXTINCT (the Crystal one, Uncommon 200 -> Epic 1,000).

| Rarity | How many | Gems each | Gems in all | XP each |
| --- | --- | --- | --- | --- |
| Common | 10 | 50-150 | 950 | 10 |
| Uncommon | 11 | 100-300 | 2,450 | 20 |
| Rare | 13 | 300-3,000 | 8,200 | 40 |
| Epic | 13 | 1,000-5,000 | 23,000 | 75 |
| Legendary | 8 | 2,500-19,000 | 66,500 | 300-500 |
| Mythic | 6 (7 with FINAL BOSS) | 15,000-100,000 | 260,000 (290,000) | 800-2,000 |

(The six hardest are counted in their rarities: 210,000 of it.)

- **The seven added the same day** (the user's yes to the list): MISSION ACCOMPLISHED (a mission done, 100), HOME SAFE (a pod
  ridden home, 200), MAD SCIENTIST (25 brews, 300), NOT ONE BOLT LOST (Guard the Drill and it never breaks down, 400), OLD SCHOOL
  (wave 10 alone on the Pistol, 1,500), WEB COLLECTOR (the weapons only the Queen sells pay a
  tenth as every class does: 19,000 since 2027-01-01 for nineteen worth 188,650; 10,000 before, for eleven worth 100,550: **set it again when she gets more**) and IN A HURRY (the first boss in 6:00 on Hard or harder, 5,000). **Two numbers to
  play**: OLD SCHOOL (the model's standing player takes 157 s for wave 8 alone on a level 1 Pistol) and the 6:00 (wave 20
  cannot open before 2:45, the user's pace gets there at about 3:45, a T-Rex lasts 2 to 3 minutes).
- OLD SCHOOL and IN A HURRY count only in a run nothing was bought for with Robux: a NUKE ends either.
- **Against the rest**: the missions pay about 4,000 Gems a week (a daily board about 295, a weekly one about 2,000), six
  days of the daily rewards 3,400. A first week's achievements (Common and most Uncommon) come to about 1,500: a tier 1
  weapon and a half. Nothing a first month brings was changed.
- **The far ones are sized to the hours they ask** (2026-12-16), an hour of play paying about 2,500 Gems in all (waves,
  level rewards, missions). Wave 100 was then about three hours solo in one run on the free guns (`run.luau`; about an hour to an hour and a half since 2026-12-27): UNBREAKABLE
  2,000 -> 10,000. NIGHT TERROR and HELL AND BACK opened behind wave 50 on two and three difficulties (one boss on
  Normal and two on each after it since, so about a third less play: the prizes were left): 2,000 -> 7,500 and
  5,000 -> 15,000, TOUGH COOKIE 750 -> 1,500. A million kills is some hundred and seventy hours: 10,000 -> 50,000, as much as
  the hardest skill. A whole set is about 55 of one boss (a 1% Mythic promised by the 60th), ten hours: 750 -> 3,000, and every
  relic about as long: the same. Owning every class costs 73,000 Gems and gives 7,500 back.
- **What there is to spend them on**: 410,000 Gems buy and level everything Gems sell, and 207,000 more level the guns that
  come from bundles and gifts. Everything short of the six hardest pays 105,800.
- **The six hardest** (NOT A SCRATCH, LONE WOLF, FLAWLESS, KING OF HELL, IMPOSSIBLE and 100%) are for the players who
  collect hard badges, and pay a prize worth telling (the user, 2026-12-16: the first numbers, 35,500 in all, gave "too
  little for how difficult they are"): 5,000, 10,000, 15,000, 30,000, 50,000 and 100,000 Gems, 300 to 2,000 XP, and each
  a title. Nearly nobody is paid them, each once, and nothing bought in the run helps, so they move no price; 100%'s
  comes when there is little left to buy. A solo run to wave 20 is about 880 kills, so FLAWLESS is six times UNTOUCHABLE's 150 in
  a row and a boss; Hell opens with the second boss on Nightmare. Their waves are estimates: nobody has played them, so see that a
  good player can reach them before their badges are made.
- A prize is Gems and XP alone: no spins or brews, so `PolicyService` never changes one.

### The weapons achievements give (2027-01-01, hours from a tool, not played)

Nobody had a reason to buy a tier's lesser weapons: a player saves for a good one. So the six melee weapons Gems sold are won instead, and three that only
the market sells can be won too (they stay on sale there). `TGun.Achievement` names the achievement; `AchievementsCore` adds the weapon to its prizes.

| Tier | Weapon | Achievement | A regular's time | The same in shards |
| --- | --- | --- | --- | --- |
| 1 | Knight Sword | EXTERMINATOR: 1,000 kills | 8 min (a new player 23) | |
| 1 | Yo-Yo | CROWD CONTROL: 5,000 kills | 0.7 h | |
| 1 | Boxing Gloves (market) | HORDE BREAKER: 10,000 kills | 1.3 h | 1.1 h |
| 2 | Mace | HEAVY HITTER: any boss | the first boss | |
| 2 | Frying Pan | CHECKMATE: the Red Queen | mission 2 | |
| 3 | Spear | BONE TO PICK: the Broken T-Rex | mission 3 | |
| 4 | Lawn Mower | MOWED DOWN: 25,000 kills | 3.3 h | |
| 4 | Jackhammer (market) | DEMOLITION CREW: 60,000 kills | 8.0 h | 7.9 h |
| 4 | Twin Miniguns (market) | ARMED TO THE TEETH: every weapon Gems buy or another achievement gives (18) | about 8 h | 8.9 h |

- **A better one never comes before a worse one of its tier** (the user's: the Yo-Yo, from a pod's ride home, could come before the sword). Each goal holds the goal
  of the one before it, so no way of playing turns them round: more kills, or a boss that is a boss. `achievements.luau` fails on one that does not.
- **A weapon won is no worse than the one a gift has put in its tier already**: the sword stands over the tutorial's Revolver, the Spear over the free rewards' SCAR.
  By `one_gun.luau` on the eased waves (section 9): Revolver 1.63, **Knight Sword 1.64** (damage 20 -> 26, reach 7 -> 7.5; 1.59 at 22), Yo-Yo 1.65, Boxing Gloves 1.79;
  SCAR 4.51, **Spear 4.54** (damage 210 -> 300, half width 2 -> 2.75; 550 into a boss), Grenade Launcher 4.59. Their worth went 800 -> 1,000 and 4,300 -> 5,200.
  The Mace (3.02 -> 3.35) and the Frying Pan (3.36 -> 3.40) the same day, over the daily rewards' Pump Shotgun (day 2, 3.29).
- **One the market sells takes as long to win as its shards do** (the user's rule). None that a pack or a bundle holds (the Harpoon Gun was refused: the Arsenal Bundle's).
- **ARMED TO THE TEETH is what makes a lesser gun worth buying**: each is a step to a Legendary. `KeptBy` keeps it for whoever has it when a gun is added.
- Whoever has the weapon already is paid its price in Gems. The price is its worth and its levels' cost, as a prize's always is.
- **What it takes out of what Gems buy**: 26,800 Gems of weapons, so everything Gems buy goes 344,500 -> 319,400. The seven new ones pay 6,550 Gems and leave 61 in all at 352,100 (361,100 with WEB COLLECTOR set again the same day).

### The nine for what was new (2027-01-01, the user's "Yes, add them"; not played)

| Achievement | Rarity | For | Prize | Counted by |
| --- | --- | --- | --- | --- |
| JUST BORROWING IT | Uncommon | 100 kills with one of GOOBER's loans in hand | 300 | the `LoanKills` feat (a kill of an ability meanwhile counts too) |
| CASE CLOSED | Epic | every mission finished, goal and boss | 2,000 | goal `Story` (`MissionsCore.FinishedCount`), kept for whoever has it when a mission is added |
| NO GUNS ALLOWED | Epic | wave 20 cleared with melee weapons alone since the run began | 1,500, BERSERKER | the `WaveMelee` feat: one kill or one cleared wave with a gun of their own ends it; a loan is forgiven, as nobody asks for it |
| PERFECT ATTENDANCE | Epic | day 28 of the daily rewards claimed | the title (and 75 XP) | goal `Daily`; a streak that slips a week costs that week |
| GLASS JAW, COOL DOWN, PICK UP THE PIECES | Epic | the Crystal, Molten and Shattered Giant | 1,000, 2,000, 4,000 | `BossFights` |
| HARDCORE | Mythic | The Core, once | 10,000, HARDCORE | the same |
| DAPPED INTO ORBIT (secret) | Legendary | a mega dap in a match, one in 1,000 (`EmotesCore.MEGA_ODDS`), once a wave a pair | 5,000, DAP GOD | the `MegaDaps` feat, both of the pair |

- **The four of the giants and FINAL BOSS are in no list until the waves past 20 are live** (`TitlesCore.DEEP_ONLY`), and 100% does not ask for them before that.
- A fight with a boss that drops nothing was never counted (`EquipmentDropsService`): none of the giants was in `BossFights`. It is now, so they also count as bosses for BIG GAME HUNTER and HEAVY HITTER.

### FINAL BOSS (2027-01-01; its card seen in Studio, no win played)

The user's own: wave 100's boss on every mission and every difficulty, "it should also include future missions". Mythic, 30,000 Gems, 1,500 XP and a title; its Mythic weapon is the **Giant Hands** (`TGun.Achievement = "FinalBoss"`
gives it, left out of ARMED TO THE TEETH's count by `TitlesCore.FINAL`, never on a weapon pad, and held back wherever weapons are shown until the waves past 20 are on: `ShopCore.IsGunHeldBack`).

- **What it asks**: `MissionsCore.FINALS` (every mission in the game whose map has him, `MapsCore.DEEP.Maps`) times the difficulties: 16 today. A mission added later is a row more by itself once its map has the
  giants, for whoever has not finished it (`KeptBy`); `achievements.luau` tells of one whose map has none.
- **How long**: about 64 minutes a win for a quick buyer alone (section 9, "What a giant pays"), so 17 hours with no loss, and about 37 for an average player alone, who beats him 10 times in 24. Normal's numbers: the harder ones were not measured.
- **Its own count**: a feat a mission and difficulty (`MissionsCore.FinalFeat`), written as The Core falls for everybody there from the first waves, standing or down. `DifficultyBest` could not say it: it writes 100 for any run's fifth boss, a command's run too.
- **A run something was bought for with Robux does not count**, as for the other hardest: an hour lost to a friend's nuke. The first thing to change if players are angry.
- Not in the live game until `MapsCore.DEEP.IsLive`: neither it nor its title is listed, and 100% does not ask for it.

### The index's prizes (2026-12-22)

`IndexCore`; `lune run tools/lune/index.luau "$PWD" pace` prints both tables. Each discovery pays once, as its page of the index is looked at (or with CLAIM ALL):

| Page | How many today | Gems each | XP each | Gems in all | The whole page (its achievement) |
| --- | --- | --- | --- | --- | --- |
| MONSTERS | 21 | 25 | 5 | 525 | MONSTER EXPERT 500 (new) |
| BOSSES | 5 (each version its own since 2026-12-25; the tutorial's T-Rex since 2026-12-26) | 250 | 50 | 1,250 | BUG SPRAY 400, BONE TO PICK 400, EXTINCT 1,000 |
| EVENTS | 10 | 50 | 10 | 500 | SEEN IT ALL 1,000 (as it was) |
| POTIONS | 21 | 50 | 10 | 1,050 | POTION MASTER 1,000 (new) |
| RELICS | 33 | 25, 50, 100, 200 by rarity | 5, 10, 15, 25 | 2,175 | RELIC HUNTER 3,000 (as it was) |
| PASSIVES | 10 | 25 | 5 | 250 | POWERED UP 250 (new) |
| **All** | **100** | | | **5,750** (1,065 XP) | **1,750 new** |

So 7,500 new Gems in all, a little over a regular's day of play. By the end of a day, an hour a day, discoveries + new achievements
(how many events, cards and relics a run brings is a guess at the script's foot, the relics' above all; the table is from 2026-12-22,
with 85 discoveries):

| | First run | Day 1 | Day 2 | Day 7 | Day 28 | Day 60 |
| --- | --- | --- | --- | --- | --- | --- |
| New (wave 12) | 311 | 881 | 1,259 + 162 | 2,068 + 249 | 2,429 + 249 | 2,544 + 249 |
| Regular (wave 25) | 847 | 1,595 + 554 | 2,088 + 720 | 3,298 + 750 | 4,133 + 1,750 | 4,321 + 1,750 |
| Good (wave 45) | 1,287 | 1,852 + 533 | 2,725 + 733 | 3,855 + 750 | 4,461 + 1,750 | 4,475 + 1,750 |

- **The tutorial's kills count** (the user's, 2026-12-26): its mummies, its Tomb Cats and the T-Rex are 300 Gems waiting on a new player's
  first look at the index, on top of the table (the `pace` tables have them in).
- **A new player's first run gives about 310**: under half of the first paid gun (700), so it skips nothing. Their first day is a
  quarter richer, the first week a tenth; after a month it pays nearly nothing.
- **One deed, one pay**: a page has no prize beside its achievement's. MONSTER EXPERT is 500 and POWERED UP 250, since ten
  passives take two or three days; POTION MASTER is 1,000: two free brews a day and six potions of Boss shards.
- **100% leaves out what cannot be done yet**: an achievement whose boss no mission's map has (BUG SPRAY, until the Spider
  Queen's map) is not in its count, and joins it by itself once a map has her (`TitlesCore.ASKS_FOR_BOSS`).
- **Since 2026-12-28 the monsters come in up to wave 50** (section 9, "The monsters come in one by one"): a first run finds less (the `pace` table's 786 -> 611, 1,372 -> 1,247 and 1,812 ->
  1,787 for the three players) and MONSTER EXPERT's 500 waits for who reaches 50.
- **SEEN IT ALL asks to see every event** (to complete one of each before), as its page counts. **CURATOR is the whole index**
  (every monster and boss before, which asked for a Spider Queen nobody can meet), at 5,000 Gems (1,000 before; the user's).
- The passes that double a run's Gems do not double these. `economy.luau` counts the achievements but not the claims.

## 18. What an hour pays and what it buys

`lune run tools/lune/economy.luau "$PWD"` works it all out from the Cores (several minutes: it runs `run.luau` itself): what
each way of playing pays in Gems and shards, the hours to every weapon, class and level, and what each Robux price
saves. Its guesses are the tables at its top (how deep a new, a regular and a good player get, and how much of the
model's seconds they take, which also sets when their bosses come: it runs `run.luau` at each one's `PACE`). Run it after
changing anything that pays or costs Gems. On 2026-12-17 (the boss at any wave, section 9), solo, Normal, an hour a day,
after the first month (the runs again on 2026-12-19, with the growing wave Gems of section 9):

**Shorter waves (2027-01-01, section 9)** put an hour of runs at 1,181 / 2,324 / 2,975 Gems (1,184 / 2,208 / 2,891 before). No price was moved.
With six weapons now won and not sold (section 17), every weapon and level Gems sell is 186,100 Gems (36 / 28 / 27 h), and with the classes 319,400
(58 / 47 / 42 h; 344,500 before).

**The snacks' Gems (2026-12-29, sections 10 and 12)**: 143 a day from day 5 and 81 to 94 from the levels, so 5,062 / 6,450 / 7,260 Gems a day
after the first month are 5,285 / 6,687 / 7,497 (+3 to 4%), and everything Gems sell takes 53 / 42 / 37 hours (55 / 43 / 38). No price was moved. Day 7's
2,500 are the first week's alone: 4,292 / 5,576 / 6,413 a day in it (3,935 / 5,219 / 6,055 without). **Day 2's Gems and spin** then put it at 4,334 /
5,618 / 6,455 a day in the first week and 5,338 / 6,740 / 7,549 after the first month (+1%; the gun itself is not counted), and **the levels' spins on
top of their Gems** at 4,472 / 5,756 / 6,593 and 5,388 / 6,797 / 7,607 (+2.5% and +1%; brews, shards and slots are not Gems, so not counted). The tables below are from before both.

| Gems a day | New (wave 12) | Regular (wave 25) | Good (wave 45) |
| --- | --- | --- | --- |
| Runs | 1,042 | 1,764 | 2,711 |
| Missions, daily and weekly | 383 | 540 | 570 |
| Level rewards | 1,387 | 1,555 | 1,676 |
| Daily login, spins, achievements | 1,964 | 1,964 | 1,964 |
| **All** | **4,776** | **5,822** | **6,921** |
| On top: AFK overnight, 8 h (with Premium) | 960 (1,920) | 960 (1,920) | 960 (1,920) |
| On top: Double Gems | 1,042 | 1,764 | 2,711 |
| On top: the same runs on Hard, on Hell | 521, 2,085 | 882, 3,528 | 1,356, 5,422 |

| Hours for | Gems | New | Regular | Good |
| --- | --- | --- | --- | --- |
| The first paid gun (UZI) | 700 | 0.3 | 0.2 | 0.2 |
| The first class (Witch) | 4,000 | 1.4 | 1.1 | 0.9 |
| The first paid tier 4 gun | 12,000 | 3.8 | 3.0 | 2.5 |
| The Lich | 27,000 | 7.5 | 5.7 | 4.8 |
| The Lich's three abilities to the top | 12,825 | 4.0 | 3.1 | 2.7 |
| Every class | 73,000 | 18 | 14 | 13 |
| Every weapon, class and level Gems sell (2026-12-25) | 259,150 | 53 | 41 | 36 |
| The Eye Book, in shards | | needs a boss | 16 | 13 |

- **A run's mission pays 100 Gems** (40 before, a tenth of a regular's run: finishing it hardly mattered; a quarter now), the
  ones to come 140, 180 and 200.
- **The free guns' levels cost what they are worth** (`LoadoutCore`'s `STARTER_PRICES`, by tier): now that levels count in a
  run, a free gun at the top is worth about its tier's first paid one, so it costs about that (775, 2,350, 4,275, 12,650; the third 6,325 until 2026-12-25).
  At one price for all, 775 Gems bought the free Minigun half again its damage.
- **An ability's levels are priced by its class** (`AbilitiesCore.UpgradeCost`: a tenth of the class's price, 500 at least): all
  three to the top cost about half the class again. They were 2,325 for every class, an hour's play for the Lich's.
- **The last two levels of each ask for shards as well** (section 16), which leaves these Gems as they are.
- **A class's head start takes up to 12,675 Gems of levels out of the sink** (2026-12-22, section 15): whoever raises the Human to
  level 4 first (825 Gems) and then buys every class never pays for its levels 2 to 4 (375 for the Witch's, 1,425 the
  Mandrake's, 2,400, 3,450 and 4,575 the Lich's). That is 36% of the levels of the classes sold (35,175), 4.5% of everything Gems sell, about
  two days of a regular player's Gems. The tables above are without it. A head start of at most 3 would take 6,675.
- **The lab's second slot is level 150's reward**, never sold (100,000 Gems until 2026-12-29, section 12).
- **A spin** averages 146 Gems (66 before; bundles count one as 150): 2,500, 400, 200, 100 and 50. **With the cosmetic boxes (2026-12-26) 2% is a BOX SNACK, out of the 50 Gems' 28%**: 165 counting it as its 1,000.
- **DOUBLE LUCK is a true double** (2026-12-21, `tools/lune/luck.luau`): each lucky spin prize and each potion from Epic up
  comes up twice as often, the rest giving up the room (`Utils/luckyOdds`). Doubling the weights
  alone made it 1.7 times while the card said twice. A spin averages 214 Gems with it (193 before), Epic or better potions
  30% (26%). **It doubles each piece's chance from a boss too**, added to the DropLuck passive: a 1% Mythic takes 35 fights on
  average (45 without; the 60th promises it), a 3% piece 17 (33). Pieces never drop twice, so it is sooner, never stronger.
  **A completed mission's Bravo armor too** (2026-12-21): each lacking piece's 5% is 10%, one with all four missing 40%.
  Never relics, upgrade cards, crits or jackpots: power in every run, which counts on no leaderboard once Robux buys it.
- **DOUBLE GEMS and DOUBLE XP leave the orders alone** and say so; no DOUBLE ORDERS, which would sell their buyers what they
  thought they had.
- **DOUBLE YOUR GEMS** asks the small price (11) up to 550 Gems and the medium (22) to 825 (30 and 100 before: 33 Robux
  doubled a 104 Gem run), so past the small one it is never dearer than the same Gems in a pack. **Since 2026-12-19 it has
  seven tiers** (`RunProductsCore.DOUBLE_GEMS`): 33 from 825, 99 from 2,500, 249 from 7,000, 499 from 15,000 and 999 from
  33,000, each starting where its Robux buy that many Gems in the pack of its price. Before, 33 Robux doubled any run past
  825: a Hell marathon's 21,000 Gems for 33 was about 640 Gems a Robux against the biggest pack's 38. Survive a Million
  Monkeys asks 19, 59 and 149, its dearest about its smallest pack (15,000 Gems for 159). A doubling never given pays in
  the lobby what it would have doubled up to the next tier's start (`RunProductsCore.DoubleCapOf`).
- **VIP** (349) was worth 17 to 24 days of play to earn back, the weakest pass. Since 2026-12-22 it gives 2,500 Gems at once,
  +20% to a run's Gems (10% before) and +20% to its XP, beside its spin and brew: about 740 / 880 / 1,090 Gems a day for a
  new, regular and good player, so 9 / 7 / 6 days. Still a little behind DOUBLE GEMS (8 / 5 / 3) and PREMIUM REWARDS (5 to 6):
  it gives a little of everything and never the most of one thing.
- **DOUBLE GEMS, DOUBLE XP and VIP count a completed mission's prize too** (2026-12-22): their cards say every Gem and XP a run
  pays, and the mission's was left out. The daily and weekly orders still are, and the cards say so.
- **The AFK world** pays 120 Gems an hour (240 with Premium), a ninth of a new player's hour of runs. A night of it adds 15 to
  20% to a day, 30 to 40% with Premium; left so (the user's long grind).
- Not in it: invites (1,000 a friend, 20 at most), codes but the launch one, a party (the Hot Potato pays its holder
  Gems only in one).
- Left as they are: weapon and class prices, the daily login, the missions, the achievements, the Gem packs, the run's Gold
  (all health levels cost 800, abilities climb, a chest 900 at wave 20).
- **The Witch's bundle is 399** (2026-12-22, the user's: every bundle gives the same 2,000 Gems, so the price moves; 499 before,
  699 at first) **and the Mandrake's 649** (749 before; both on Roblox too):
  `ShopCore.GemsWorth` counts only Gems, weapons and classes, never a ride, a title or an accessory. At the smallest pack's
  rate that part is worth 321 and 594 Robux in these two (Gargoyle 1,208, Minotaur 1,940, Lich 2,218), so their rides were
  paid 378 and 155 where the others' come on top of a saving. The Gargoyle's is 799. A card's WORTH line
  still leaves the rides out.
- **The Slime's bundle is 199 and the Dragon's 999** (2026-12-31, checked against the others): worth 222 and 2,732 Robux by the same count (Witch 321, Mandrake 594, Gargoyle 1,018, Minotaur 1,940, Lich 2,218), so they ask 90% and 37% of it. The Slime was 249, 112%: the Witch (124%) and the
  Mandrake (109%) ask more than their worth too, but a ride is in those.
- **Dragon's Hoard**, the Dragon bundle's accessory (2026-12-31): +10% fire damage as the Phylactery's arcane, and a trick worth the same a kill. 25 coins (one a kill that pays, 6 a jackpot) throw 24 of 0.055 s
  of the held gun each, with a burn of a quarter of that a second for 2 s: 0.079 a kill on paper (the Phylactery 0.080), 0.055 on a boss alone, where the burn never adds up. `tools/lune/hoard.luau` holds it under 0.085.

### The products bought in a match (measured 2026-12-16)

By `run.luau`'s solo waves and the files; nothing here was set against the rest before. Only CHARGE NOW was changed: the user left the
rest as it is. On 2026-12-19 (the user's: "increase the others if you think it is right", after Survive a Million Monkeys'
list) the results' revive climbed and NUKE and HEAL ALL went to its prices; CHARGE NOW and the quick revive stayed at 9.

| Product | Robux | What it is worth | |
| --- | --- | --- | --- |
| $1,000 | 67 | 2.9 waves' Gold at wave 10, 1.1 at 20, 0.6 at 30, 0.4 at 40 | dies out, left |
| $99,999 | 367 | all the Gold of a run to about wave 59 | left |
| CHARGE NOW | 9 | 17 to 45 s of firing at wave 10, 27 to 70 at 20, 11 to 36 past 25 | 19 until 2026-12-17 (the user's) |
| NUKE | 49 | everything alive, a boss too (2 to 5 minutes), paying its Gold and charging the ultimate | 24 until 2026-12-19: it kills a boss of any wave, the one wall of a run |
| The pad's weapon | 79 | at least as good as any gun they own, to the run's end | left |
| HEAL ALL, REVIVE | 29, 9 | the squad up, one up | HEAL ALL 14 until 2026-12-19 |
| The results' REVIVE | 29, 49, 69, 99, 129, then 129 each | the whole run back, dearer with each one the run has had (`RunProductsCore.REVIVES`) | a flat 67 until 2026-12-19, which made an endless paid run cheap |

### A mission opened before its level (2026-12-24, the user's)

`MissionsCore.ROBUX`: Guard the Drill 49 (level 5, about 4 runs), Rescue Bravo 49 (level 7, 2 more), Defeat the T-Rex 99 (level 15, 8
more); 197 for the whole story. Cheap on purpose: all the levels it skips are about 4 hours, and the cheapest weapon sold for Robux is
49. Only the level is sold: the mission before must be finished, which also keeps a starter's guns off the T-Rex. One that opened some
other way under the dialog pays its worth in Gems.

## 19. The relics and the potions

`lune run tools/lune/relics.luau "$PWD" ["<Relic>"] [Field=value ...]` plays every relic at 1, 3 and 6 copies beside the Assault
Rifle, the Minigun and a Rocket Launcher: how many times as fast the waves go, the share of the health a standing player
still loses, how many times as fast a boss falls. Set on 2026-12-16; before, the numbers were a first pass nobody had
measured.

**The rule**: one copy of a Common is worth about 5 to 10% somewhere, a Rare 10 to 15%, an Epic 10 to 25%, and six copies of
one relic never more than 1.6 times the waves or twice the boss. What was off:

- **A share of a hit is worth what the hit is**: an Zap Bones or Boom Bullets, going off at most every 0.2 s, took the share of
  one bullet with a Minigun and of a whole rocket. They take it of every hit since the last one (`Shared.Bank`), and a
  Fire Bug's fire is as hot as what the hits deal a second (`Shared.Pace`).
- **A poison is a share of the body's health, so it was a boss weapon by accident**: ten stacks of a Toad Poison, a Common,
  added half to the Minigun on the wave 40 boss and did nothing to a crowd. A stack is 1% a second now (0.4%) and a boss takes
  0.015 of it (0.1): an eighth more on the boss, 9% on the waves. The Queen's Fangs (0.2%) and Toxic Crystal (1%) moved with it.
- **A flat blow dies out**: the Spiky Collar dealt 3 times the blow, nothing by wave 30. It takes 15% of the health of what
  stands round its holder now, once a hurt window.
- **Too slow to matter**: Kill Counter is +4% each 500 kills (1%: 3% by wave 25), Dragon Gold +2% each 1,000 Gold up to 60%,
  Silver Bullets +60% on an unhurt body (25%), the Boom Barrel's blast 5 times (3), Monster Eye +8%, Croc Skin 8%, Angry Tusk to
  +50%, the Giant's Club 3% of hits.
- **Too strong**: the Leech heals 1 a kill (2: guns kill twice as many a second as when it was set), the Ice Feather 5% of
  hits (8%: it froze a Minigun's whole crowd).
- **The Lifesteal card healed by the kill too**, and was the one that went too far: cut to 1 a kill at Common on 2026-12-17
  (section 9, "Rebalancing the run"). The Leech stays at 1.
- **No relic does nothing for its holder** (2026-12-22): two of the four Legendaries needed another thing to work, so a boss's
  chest was a dud half the time. The Poison Flower poisons by itself (15% of hits: 7 to 14% on the waves of the free guns, a
  boss 20 to 31% faster), the Boom Barrel blows up every 10th body (16% on the waves), and the Rock Head, which only the
  Gargoyle's statues and the Mandrake's pods felt, gives 15 health as well (its defenses' share 20% -> 15%).
- Not played by the tool: what asks for Gold, abilities, walking, defenses, a downing, or another relic's fire or poison.

**The potions**, played whole on 2026-12-16 (`POTIONS="Gold Hunter:Common,..." lune run tools/lune/run.luau "$PWD" 1 60 none`;
speed and ability effects not played). Runs to wave 60, starter guns, 51:36 and 174 downs with none:

| Drunk | Run | Downs | T-Rex 20 | Minigun after wave |
| --- | --- | --- | --- | --- |
| Iron Skin, Common | 51:36 | 161 | 2:47 | 22 |
| Tough Root, Common | 51:36 | 115 | 2:47 | 22 |
| Vampire Bite, Common | 48:51 (5% less) | 103 | 2:36 | 22 |
| Fast Shots, Common | 48:51 (5%) | 158 | 2:36 | 22 |
| Gold Hunter, Common | 46:18 (10%) | 144 | 2:28 | 21 |
| Fast Shots, Mythic | 44:34 (14%) | 134 | 2:19 | 22 |
| Gold Hunter, Mythic, or three Commons | 39:07 (24%) | 108 | 2:01 | 21 |
| Gold Hunter, Epic, Rare and Common | 35:46 (31%) | 93 | 0:57 | 20 |
| Gold Hunter, three Mythics | 26:18 (49%) | 29 | 0:45 | 18 |

- **The recipes made even (the user's, 2026-12-22: none better than another, but those of Boss shards or of types that spawn
  less).** What a Common adds is `TUpgrade.PotionValue`, apart from the cards: Damage 12%, Armor 14%, Lifesteal 1 a kill
  (2 before: every Heavy recipe cut the downs by a third), Regeneration 6, Speed 8%, Haste 12%, Fire Rate 20%, Greed 10%,
  Overcharge 15%. Basic and Fast are the common types (weights 10 and 5.5), Explosive, Heavy, Armored and Magic the
  rarer (2 to 2.5). Played as a Common drunk from the first boss on (`STALL="Iron Skin:Common" lune run
  tools/lune/run.luau "$PWD" 1 60 none`; 48:08 and 167 downs with none), scored as the % fewer downs plus the % less time:

  | Recipe | Score |
  | --- | --- |
  | Quick Feet (common + common; its speed not played) | 4 |
  | Rocket Run, Tough Root, Iron Skin, Bull Rage (common + rarer) | 15 to 19 |
  | Gold Rush (common + Boss) | 23 |
  | Big Tank, Bone Shield, Vampire Bite (rarer + rarer) | 28 to 31 |
  | Gold Hunter, Gold Lock, King's Cup (rarer + Boss; the ultimate not played) | 32 to 37 |

  Speed, Haste and Overcharge are set by eye beside the others (the tool plays none of them), and Regeneration reads low there: its
  player never leaves the crowd. Drunk from the start, a Mythic Gold Hunter makes the run 31% shorter and three 57% (24%
  and 49% in the table above, on an older baseline). The table above is from before this.
- A Common is worth 5%, and one of Boss shards twice that (it has four effects for two): right, at one such brew an hour.
- Two free brews a day and one drunk a slot keep a stash from being power: one slot is free, the others a pass and level
  150. A Mythic is one brew in a hundred, so three at once is nobody's plan.
- **The bag holds 24 potions at most** (`PotionsCore.BagSize`, the user's, 2026-12-18: potions never stack for ever): a row
  of 6 free, then three rows of 6 bought a slot at a time for Gems, each 250 dearer than the last (`BagSlotPrice`: 500 to
  4,750, 47,250 for all 18, about eight days of a regular's Gems). A full bag brews nothing and a batch stops at its
  last slot; brews bought with Robux wait; the console's gifts fill only to it; a save holding more keeps them.
- **With the run weapon levels** (2026-12-20, `tools/lune/deep.luau` to wave 200 with `POTIONS`, five runs each): a potion
  keeps about the share measured above, the levels being bought on the same wave (section 9). A Basic at wave 200 against
  0.59 s with none: Common Gold Hunter 0.52, Mythic Fast Shots 0.46, Epic, Rare and Common Gold Hunters 0.34 (the
  wave-200 boss 20 minutes against 34), three Mythic ones 0.27 (13 minutes, the first level at 71). Gold a potion brings
  goes where any Gold goes, so a Gold brew turns into chests and levels, never past them.
- **To watch**: three slots of Boss potions bring enough Gold for the Minigun at the first boss, which then falls in under a
  minute. Left: it asks for both bought slots and lucky brews.
