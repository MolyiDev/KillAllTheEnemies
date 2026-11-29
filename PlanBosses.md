# Bosses (plan)

Steps 1 and 4-6 of the order of work are built for the T-Rex (2026-11-24, "As built (code)" at the end). Sources are the three scene places in `RBXL/` (`PumpkinScene`,
`spiderscene`, `TrexCutscene(FullyDeveloped)`); renders of them as delivered are in
`Assets/models/Bosses/preview/scenes_as_delivered.png`. **The Skeleton T-Rex comes first.**

## The roster and the rotation

Every map has two bosses: a **principal** and the **filler**. A boss wave comes every 15 waves and they take turns:
wave 15 the principal, 30 the filler, 45 the principal, and so on.

| Map | Principal | Filler |
| --- | --- | --- |
| Pirate Cove | Skeleton T-Rex | Spider Queen |
| Grass Lands | Pumpkin Head | Spider Queen |
| Baseplate | none: a test map, gone from the lobby. Bosses come from the console there. | |

- `MapsCore.MAPS` gets `Bosses = { principal, filler }` (enemy ids), and `RoundCore.GetBoss(round, mapName)` becomes
  `Bosses[(round // BOSS_EVERY - 1) % #Bosses + 1]`. A boss whose rig is not in yet is skipped, so a map plays its
  principal every 15 waves until the Spider is in. `IntroRound` no longer picks the boss.
- The HUD's boss bar already shows the next boss's name. It also needs that boss's picture, not the fixed
  `EIcons.ZombieKing`.

## Removing the Zombie King

End to end: `Data/Enemies/ZombieKing.luau`, its picture in `Icons` / `EIcons`, and every place that names it.

- The id 100 stays retired in `EEnemiesIds` (ids are never reused).
- Saves: pre-release, so nothing is migrated. Its index and quest entries in a profile are left to the wipe.
- The places that use its picture as "a boss" (party map lock, index Bosses tab, lobby stats, equipment source) take
  the T-Rex's picture instead.
- Things the T-Rex takes over: the two boss quests (`QuestsCore` 10 and the other boss quest), the two equipment drops
  (Hip Pack, Knight Shoulders), and the five potions that brew from its souls.
- The Mutation and Index UI stories and `tools/lune/sim.luau` move to the T-Rex.
- `Goliath` and the `Enemies.Troll` sounds stay: the rig list in `Assets/README.md` still lists Goliath.

## The rig: the T-Rex fits the enemy contract with two changes

The T-Rex is already what the game wants: meshes bent by bones (29 bones, `body_1` > legs, spine, `neck_1-3` >
`head` > `mouth`), with an `AnimationController`.

- **Two skinned MeshParts, not 24.** One is the bone white, one the neon green, both on the same skeleton. The neon
  can't share a part with the bone because Neon is per part. That is about 3,700 triangles for one body on screen,
  against the zombies' budget for 255. The renderer and the hit flash (one Highlight on the Model) are checked to
  handle a second part.
- **A `Root` bone above `body_1`**, owned by the renderer as on every enemy (it carries the world CFrame). Front +Z,
  feet at Root's pivot.
- **Rescaled to about 0.7 of delivered**: about 13 studs tall and 33 long, against a 5-stud player and the Zombie
  King's 12. It still reads big. This is checked by a render beside an R6 body before anything is animated, and
  against the narrowest passage on each map's nav grid. Every stud distance in the clips is multiplied by the same
  factor. **Played at 0.875 since the first playtest** (2026-11-24, "a 20-30% more"): built and exported at 0.7, the
  template in the place `ScaleTo`'d 1.25.
- Its sources go in `Assets/models/Bosses/TRex/` and are uploaded by group 34796361. The delivered meshes belong to
  another group (9167302).

Later, the same contract for the other two. The Spider and the Pumpkin are rigid parts on Motor6Ds, played by a
Luau script that writes the joints from saved poses. In Blender each part becomes one mesh weighted 100% to its own
bone, and their saved poses become bone clips. That puts all three on one path: Animator-played clips and no
per-frame Luau. Planned scales: Spider about 0.5 (25 wide, 11 tall), Pumpkin about 0.75 (14 tall).

## The T-Rex's clips (Blender)

Authored in Blender (the live session), the way Animations.md section 7 does enemies.

- The meshes are Roblox mesh version 7 (Draco compressed). They are decoded with their skin weights, and the
  skeleton comes from the place.
- **Import check first:** the delivered intro is brought in as an action, played back, and compared against the
  place's own poses. Only then is anything authored.

| Clip | Use |
| --- | --- |
| Idle, Walk | loops; Walk on its stride at chase speed |
| Chomp | the bite in front |
| TailSweep | the sweep behind |
| Stomp, Quake | one stamp; left, right, left with the last the heaviest |
| ChargeWindup, Charge, Skid, ChargeTurn, ChargeTurnR | crouch and scrape, the run, the braking slide, the turn into a second charge (left, right) |
| TurnL45 / 90 / 180, TurnR45 / 90 / 180 | stepping round on the spot onto a target beside or behind it |
| Barrage | rears up and shakes its spines loose |
| DiveSink, DiveRise, Reassemble | sinks into the floor; bursts up under the target; shakes itself back together |
| Summon | the roar that raises the guards (the intro's roar, shortened) |
| Death | it falls apart; the R6 ragdoll can't take this body |
| Intro | the delivered one, rescaled |

Each attack clip lands its blow at `EnemiesCore.ATTACK_CLIP_IMPACT`. Each clip is rendered with `ror video` for you
before it's uploaded. The enemy design checklist applies: the body leads every move, a menacing stance, and every
stop carries momentum.

**As built (2026-11-24, not uploaded yet).** `Assets/models/Bosses/TRex/TRex.blend` holds the rig and all the clips
(plus `Barrage4`, the phase 2 volley). They are authored in `anim/trex_clips.py` and the intro is carried over by
`anim/intro.py`; `anim/clips.json` lists each clip's length, loop, ground speed and beat times. Renders are in
`preview/`. The `.blend`, `clips.json` and the uploaded clips are at 0.7; the game plays them at 0.875 (the template
`ScaleTo`'d 1.25, and the Animator scales every clip's translations with it), so the studs below are the played ones,
1.25 times the `.blend`'s. Facts the code steps need:

- **The rig:** 30 bones (`Root` > `Hips` > the spine, neck, arms, tail and legs, renamed from the delivered ones),
  two skinned meshes (`Bone` and `Neon`), at 0.875 of delivered: 14.8 studs tall, 42.4 long. Root is on the ground
  under the hips, not at the body's middle: the head is 23.5 ahead of it and the tail tip 18.1 behind.
- **The attack clips are authored at their real timing, with the blow on the attack's own wind-up**, not on
  `ATTACK_CLIP_IMPACT` (0.6). Played sped to 0.6, a 0.9 s bite would be squeezed a third shorter. The boss's attacks
  need an impact time per clip, so they play at speed 1: Chomp 0.9, TailSweep 1.0, Stomp 0.8, Quake 0.75 / 1.45 /
  2.6, Barrage releases 0.9 / 1.5 / 2.1 (/ 2.7), DiveRise 0.15 (the hips burst through the floor), Summon's roar 0.85.
- **The clips' ground speeds**, or the planted feet slide: Walk 16.25 studs/s, Charge 62.5 (the walk's stride at a
  run, a 0.6 s loop), in `TEnemyBoss.WalkSpeed` / `ChargeSpeed`. The body keeps 13 and 50; each clip is played at
  the body's speed over its own (0.8).
- **The bite:** at impact the snout is 26.9 studs ahead of Root and the jaw's underside 1.4 above the floor. **The
  sweep:** the tail tip is fastest crossing the line behind it, 18.3 behind Root and about 6 up.
- **ChargeTurn is a drift:** the game yaws Root 180 degrees at a constant rate over the clip's 1.0 s, to its left
  (ChargeTurn) or right (ChargeTurnR, the mirror). The feet are braced and scrape round with the body; it ends in the
  launch pose. The side is picked by room for the head and tail all the way round, at random when both are clear
  (`BossService`'s `turnWay`; the move carries the turn signed).
- **Turns on the spot are stepped, never spun on idle feet** (2026-11-28, "slides rotates towards me ... looks
  pretty cheap"). Common practice in games: turn clips per side at a few angles, the one nearest the angle needed
  picked and its rotation warped onto it. TurnL/R 45 (1.3 s, 2 steps), 90 (1.6 s, 2 steps), 180 (2.35 s, 4
  steps): the head comes round first with a snort, the body loads, the inside foot steps first and it pivots over the
  planted one, the hips and chest lead and it leans in, the tail drags on a spring and swings past as the last foot
  settles heaviest. Smooth, unlike ChargeTurn's skid: nothing in it judders (Animations.md section 16). Root is yawed along the clip's own curve (`BossesCore.TURNS`, fast while a foot swings, never
  stopped between steps), so its planted feet hold to the stud at the clip's angle; a turn up to 1.41 times off it
  slides them by the difference. Under 30 degrees no clip: the walk turns it at its `TurnRate`, and it goes the way it
  faces (it went down the flowfield's way while its face lagged at 90 degrees a second, and the field's gradient
  swings between its 8 links cell to cell, so it walked a little sideways: "the animation looks that is going other
  place"). Used walking when its
  way is 50 degrees or more off its face (at most once a second), and on the way to an execution (onto its way
  before it sets off, and onto the body on its spot).
- **The dive:** DiveSink leaves the floor at 0.5 s and is entirely under it from 1.35 s; DiveRise starts entirely
  under it and lands at 0.85 s. DiveRise ends shaken loose, which is the pose Reassemble starts from.
- **Death** (4.0 s) is on the floor at 1.6 s and comes apart from there; it ends as a pile of bones lying still,
  and is held on its last frame. The pelvis, belly and ribs stay one piece (their skin is blended).
- **Intro:** the delivered clip at the new size. The body walks in from 15.75 studs behind Root and ends standing on
  it. The delivered camera keys are in the frame of the delivered model's pivot (its `RootPart`, at its feet's height):
  where the walk ENDS, 2.39 studs ahead of Root (`TEnemyBossIntro.ShotsAhead`). Taking it for where the walk started
  put every shot 14.5 studs too far back in the first playtest. One change: where the delivered jaw went 2.3
  studs into the floor (the head sweeping the ground before the roar, 7.0 s), the neck is lifted just enough.

## The T-Rex's attacks

### Why the reference bosses have the attacks they have

Survive a Million Monkeys' bosses, as the user describes them. While a boss is up the waves stop: no crowd spawns,
so the fight is the boss and whatever it brings. Each move answers a problem a boss in a co-op shooter has.

**The monkey boss**

| Its move | The problem it answers |
| --- | --- |
| Jumps out of view and lands on a player | Players outrun and kite a big slow body. Without a way to come to them, the boss becomes a health bar far away. A perch stops being safe too. |
| Throws bananas | Distance is safe from every melee move. A ranged attack gives the players at the back something to dodge. |
| Belly-flops forward | Point blank in front is where everybody shoots from. |
| Lands on its back | The counterpart. Front and back together leave the sides, a position you read and take. |
| Eats a banana to heal | A moment the party must burst it. |
| Summons four special monkeys and shields itself until they die | Every gun on the boss stops working: the party switches targets and spreads out. The fight's midpoint. |

**The gunner**

| Its move | The problem it answers |
| --- | --- |
| Six stomps in a row, each a shockwave to jump or outrun | A rhythm test: not one dodge but six, with two answers (jump each, or get far enough). |
| Sprays bullets at the player | Bullet hell: a dodge you keep doing with your movement, not one step out of a circle. |
| Blasts the ground three times, then a fourth with a small shockwave | A counted sequence with a finisher. The player learns the count, and the last beat changes the answer. |
| Hits in a rectangle in front with its gun | Point blank in front again, in a different shape. |

**The radioactive one**

| Its move | The problem it answers |
| --- | --- |
| Lobs radioactive waste off its back in an arc | Ranged, aimed at the player, slow enough to see coming. |
| Charges at the player | The gap closer. |
| Three floor punches, each a + (four cones, thin at the centre, wide at the ends) | A shape to read: the safe places are the diagonals, and the closer you stand the more room there is. Three in a row move the safe lanes. |
| A punch all around, then a blast off its back that scatters waste everywhere | A close ring, then the whole area: get out, then watch the ground. |

What all three have in common:

- **A way to come to the player:** a leap, a charge. Nobody kites a boss forever.
- **A ranged attack aimed at players:** bananas, bullets, lobs. Distance is never safe.
- **A close punish:** front, back, rectangle, or all around. Standing on it is never safe.
- **At least one sequence:** six stomps, three blasts and a fourth, three punches. A rhythm to learn, often with a
  finisher that is different.
- **Many answers:** step out of a shape, jump a ring, get far, find the diagonal, keep moving. Not the same dodge
  twice.
- **The monkey alone also has a goal-changer** (the summons and the shield) and a heal.

This is the checklist for every boss here, the Spider and the Pumpkin included.

### What makes a good boss (read on the web, 2026-11-24)

- **A boss is a test of the skills the game taught.** List the skills, then make one attack test each (Mike Stout,
  "Boss Battle Design and Structure", Game Developer).
- **Telegraph, attack, punish.** Every attack advertises itself before it hits; every attack has a clear answer, and
  many leave a window to hit back. "If you fail, you should know why" (Aviar dev blog). This game already has the
  telegraph: the ground warning is exactly the hitbox.
- **Don't let the players lock the boss out.** If they can keep it where none of its attacks work, give it a defence
  (a force field, a way out of reach) (Stout). Here that means kiting, answered by the charge; perches, answered by
  the dive; and focus fire, answered by the shield.
- **Escalate in beats.** The same behaviour from full health to zero is dull. A midpoint should raise the stakes, and
  the final stretch tests everything taught (Stout's beats; two or three phases is the usual count).
- **Stay inside the game's rules.** No hit bigger than a player's whole health, and no immunity that makes half the
  kit useless all fight (Josh Bycer, "3 Elements That Every Great Boss Fight Needs").
- **Die spectacularly** (Stout).

### The T-Rex's set

The checklist, answered with the T-Rex's own body: a skeleton (it can sink into the ground and pull itself back
together), green neon spines, a bite, a tail, heavy feet, and a roar. Nothing is a monkey's, gunner's or radioactive
boss's move with a new skin. It walks at about 13 studs a second, against the player's 22. Each attack leaves its own
ground warning in the boss colour, and each has a different answer.

Where the target stands around it decides most of what it does: in front, behind, beside or under it, or far away.

| Attack | Checklist item | When | What happens | Answer and punish window |
| --- | --- | --- | --- | --- |
| **Chomp** | close punish, front | target in front, under 14 studs | Cone in front, 14 long, 60 degrees, 0.9 s wind-up; the head drops and snaps | step out of its face; 0.8 s recovery with its head low |
| **Tail Sweep** | close punish, back | target in the rear arc, under 16 | Cone behind, 16 long, 120 degrees, 1.0 s | don't hang at its back |
| **Stomp** | close punish, all round | target inside its circle on any side, front and back included | stamps; a full circle round its feet, radius 11, 0.8 s, no direction to read | get out from under it, any way |
| **Charge** | the way to the player | target over 25 studs away on its floor, or it has gone 6 s without reaching anyone | crouches and scrapes (1.2 s, a Line 8 wide to the target), then runs the line at about 50 a second, hitting whoever is on it, and skids to a stop | sidestep the line; the skid leaves it open about 2 s |
| **Spine Barrage** | ranged, aimed at players | players over 20 studs, cooldown 8 s | rears up and shakes; one green spine lands on each player's spot, 3 times, 0.6 s apart, each with its own circle (radius 5, 1.0 s warning) | keep moving; each player dodges their own |
| **Fossil Dive** | the way to a player it can't walk to | target on a floor it can't path to for 4 s; cooldown 15 s | sinks into the floor (it can't be hit), a green crack runs to the target, and it bursts up at the nearest floor it can stand on: circle radius 12, 1.4 s warning | run out of the circle; it then stands 1.5 s pulling its bones together |
| **Raise the Guard** (at 75%, 50% and 25% health) | goal-changer | a boss bar segment empties | roars (a ring you jump, the intro's roar), four Fossil Guards rise around the arena, and a green shield takes every hit until all four are dead; a beam runs from each guard to it | split up and kill the guards; the boss bar shows them as four marks |

The Charge is the gap closer; the Dive only answers a player it can't walk to (a deck the nav grid does not link to
it, or one it is stuck under), so the two never compete for the same moment.

Escalation:

- **Phase 1 (100% to 50%): the test.** Chomp, Tail Sweep, Stomp, Charge and Spine Barrage, plus the Dive when it's
  needed. These teach every place to stand.
- **Each quarter gone (75%, 50%, 25%): Raise the Guard.** The target switches and the party spreads out. It
  first came once, at 60%, and the fight went flat after it.
- **Phase 2 (under 50%): the same moves, expanded.** Each new version extends a move already learned, never a new
  instant hit:
  - The Stomp becomes the **Quake**: left, right, left, each a circle round its feet, and the third also sends a
    ring out to 35 studs. That is the sequence with a finisher: get out from under it, then jump the ring or be far.
  - The Charge chains: it skids, turns and charges again, once.
  - The Barrage fires 4 spines instead of 3.
  - Every cooldown is 20% shorter.
- **Death:** it falls apart into its bones, with the overkill burst's weight.

Rules it keeps: no hit is worth a full health bar at the wave it appears, so damage is checked against player health
at wave 15 and 45. The shield never stays up more than 25 s: if the guards aren't all dead by then, they crumble and
it drops. The guards are 4 bodies against the 255 cap. Every landing is a floor enemies can stand on, since there are
no player-only perches.

### The boss wave is the boss alone

Today a boss wave also pours its ordinary bodies (`RoundCore.GetCount`: "A boss round has these and its boss on
top"). To match the reference, a boss wave spawns no crowd: the boss and its guards are the whole wave. Bodies still
alive from an earlier skipped wave stay, frozen through the intro. Skipping is already closed while a boss is up.

Numbers are a first pass, to tune in a playtest, at the 0.875 scale and re-measured off the clips.

New in the code:

- **`Behind`** on an attack: its Cone or Line points opposite to the way the body faces, and it is taken only when
  the target stands inside that shape. The telegraph is the same shape turned around.
- **`Beside`** on an attack: a circle round the body, taken on a target inside it on any side (the Stomp).
- **Health phases** on a boss's attacks: taken only under a health fraction, or at each of its `HealthLines`.
- **A sequence:** one attack repeated a set number of times, apart in time, its last beat able to add a ring (the
  Quake). The same thing gives the volley: one Slam circle at each player in range, repeated.
- **The `Charge` kind:** after the wind-up the body really runs the telegraphed line (EnemyMovementService owns the
  move), hits whoever it passes, then bleeds its speed off in a skid. A wall or a ledge on the line ends it early,
  with the same skid. It can chain once.
- **The dive:** the body leaves the spatial hash while under the floor (nothing can hit it), moves to a standable
  floor at the target, and comes back with a Slam there.
- **A boss wave with no crowd** (`RoundCore`).
- **Summons with a shield:** spawns the guards (a guard type in `Data/Enemies`: an existing zombie rig in bone white
  and green), and holds the boss immune until they are dead or the cap runs out. The beam is drawn by the client.
- `tools/lune/sim.luau` covers each one.

### How a boss picks its move (learned on the T-Rex, 2026-11-25)

The first T-Rex playtest showed four faults: a tail sweep at nobody, charges off to a side the player was not on or
going to, the shield only once a fight, and the triple stomp once or twice in a whole fight with the player close.
Each came from a rule that reads well on paper. The rules below fix them; every boss takes them.

**A move is made only if it would land on its target where they stand now.** "Target behind, under 20 studs" is not
that. A boss faces the way it walks, so walking round a wall, a player on the far side counted as behind it, and the
tail swept the wall. The test is the ground warning's own one (`TelegraphCore`: inside the shape, on the floor it
floods), so no wall, ledge or deck between. Checked with the shape alone first: the flood only runs for a target
inside it. In code: `wouldHit` in `BossService`.

- A cone in front is turned onto its target (the bite), but only within the front arc: the head never snaps round.
- A charge is made only if its run gets as far as its target before a wall or a ledge stops it.
- A chained charge turns onto its target only within 45 degrees of straight back, and only if that run reaches them.
  Farther round, it stops after the first one. Turning onto a side the target is not on was the "charge on the
  wrong side".
- Nothing qualifies: it takes another move, or walks on. Never a move that does nothing.
- A decoy is held to the same rule.

**Lead a target off its smoothed run, never one frame.** One frame's velocity is a jump, a dodge's first step or a
knockback, and a lead off it throws the charge far off. The run is averaged over about 0.35 s, and the charge's lead
is capped off the straight line to its target. Unclamped, close in, the lead turned the charge almost sideways: the
other half of the "wrong side" charges. The cap was 20 degrees until 2026-11-25; measured, a player strafing on at 22
studs a second crosses a 20-degree line long before the run gets there, so the charge never caught anyone moving. It
is 45 degrees now, with the full lead (Lead 1): the narrowest that catches a strafer (`CHARGE_LEAD_ARC`).

**Every warning is a dodge for a player who looks, and a hit for one who doesn't** (2026-11-25). Measured against a
22-stud-a-second player reacting in 0.2 to 0.4 s plus 0.1 s of ping, from the worst spot each move is made at: the
wind-ups go no faster than `WindupTempoMin` (0.9), so near death the Chomp's worst spot needs 0.82 s at 300 ms against
its 0.81 s warning; the faster pace late in the fight comes from cooldowns and rests (down to `TempoEnd`). A move that
a player on autopilot (standing, or strafing on) always walks out of is no threat: the spines and the dive land Lead
of the way to where their target is going, the charge leads them in full. And the warning is the hitbox: the charge's
line is drawn as long and as wide as its front rams, through the skid.

How a move is measured (do it for every new boss move, in lune, before tuning by feel):

- **The player**: 22 studs a second (the Game place's `CharacterWalkSpeed`), turning at once, no dodge roll. Reaction
  0.2 to 0.4 s (a simple reaction is about 0.25 s; reading an attack and choosing a way out, 0.4 to 0.5 s), plus 0.1 s
  of ping (the warning reaches the client half a round trip late, the dodge reaches the server half a round trip late).
- **What it needs**: reaction + ping + (the shortest run out of the shape from the worst spot the boss makes the move
  at) / 22. The worst spot comes from the move's own rules (`think`, `BossesCore.Facing`, `wouldHit`): the Chomp is
  turned onto its target, so its worst spot is on the axis 18.3 studs out (9.1 to run sideways); the tail's is on its
  axis 11.4 out (9.8); a stamp's is under the belly (13.4), 5 from beside it. The hit tests the feet, a point.
- **Against its warning**, at full health and near death (the tempo), and two players who do not look: one standing
  (always hit if in it) and one strafing on (hit only if the move leads). A move both kinds walk out of is no threat;
  one that the 0.3 s player cannot leave from most spots near death is unfair.
- **Fair, not easy**: a 0.3 s player clears the worst spot near death with nothing to spare, a 0.4 s one clears most
  spots; the move's ARE dodges, and the difficulty grows by density (cooldowns, more spines, chained charges), never
  by a wind-up below a reaction. Dark Souls 3's floor for a reaction-only tell is about 0.34 s with a dodge roll that
  is invulnerable for 0.43 s; with no roll, the run out is most of the time.

What it measured (2026-11-25, before: tempo 1.35 to 0.7 for everything; after: the wind-up floor at 0.9):

| Move | Warning before (full / near death) | Dodged at 0.4 s near death | Warning now | Dodged now |
| --- | --- | --- | --- | --- |
| Chomp | 1.22 / 0.63 s | 3% of spots | 1.03 / 0.81 s | 57% (95% at 0.3 s) |
| Tail Sweep | 1.35 / 0.70 | 57% | 1.15 / 0.90 | 98% |
| Quake's first beat | 0.77 / 0.52 | 7% | 0.77 / 0.68 | from beside, all at 0.3 s |
| Spine | 1.35 / 0.70 | 0% (30 ms short) | 1.15 / 0.90 | all |
| Dive | 1.89 / 0.98, on its head behind a runner | a runner never hit | 1.2 flat, 0.85 of the way ahead | runner hit; a turn back at 0.5 s gets out |
| Charge | runner crosses a 20-degree line 0.8 s before the run | never hit | 45 degrees, full lead | runner hit late in the fight; any reaction gets out |

The charge cannot catch a runner at full health with any lead: its wind-up and run last seconds, and only the full
arc ever meets a strafer. It is the readable move of the set. The before and after are on video:
`Assets/effects/trex/preview_dodge.sh` (`preview/dodge/dive.mp4`, `charge.mp4`, `chomp.mp4`). Ballarc's Meteor Shower does the same thing another way
(`../Ballarc/src/Survivors/Server/Quests/MeteorShowerServer.luau`): its lead grows with the target's speed, and half
its meteors fall where the player stands, which catches a player running in circles. The spine volley keeps that
second idea: its first spine leads, the next ones land beside the player and on the spot they stand.

**Draw among the moves that would land, by weight. A fixed order starves moves.** The first T-Rex took the first
match: bite in front, else tail, else stamp. A boss turns to face whoever it chases, so a close player is nearly
always in front, and the bite won every time. Now each move that would land weighs 1, plus up to 2 more as 20 s pass
without it, and the move it just made counts a quarter. Right after a bite, the triple stomp comes about 63% of the
time. Close moves are still drawn before far ones: the close punish comes first. Tuning: `FRESH_WEIGHT`,
`FRESH_SECONDS`, `REPEAT_SHARE` in `BossService`'s `Tune`.

**A circle reaches every side.** A stamp's circle round the body is taken on a target inside it, front and back
included. Tied to "beside only", it almost never came up.

**The goal-changer comes at each boss bar break.** The bar has four segments, so the shield goes up at 75%, 50% and
25% (`TEnemyAttack.HealthLines`). A blow past two lines is one roar, and never while a shield is already up. Once a
fight, the fight went flat after it.

**What the web says** (2026-11-25):

- Each attack has its own conditions (distance, angle, health), and the boss draws at random only among the ones that
  pass. A Behaviour Tree or a weighted draw both work.
  ([Game Developer](https://www.gamedeveloper.com/programming/using-behavior-trees-to-create-retro-boss-ai),
  [weight-based battle AI](https://mpewsey.github.io/2021/10/01/weight-based-battle-ai.html),
  [Unreal forums](https://forums.unrealengine.com/t/2d-platformer-boss-code-design-discussion/109933))
- Weights can depend on distance and on how many players are near.
  ([Unreal forums](https://forums.unrealengine.com/t/what-variables-do-you-most-commonly-use-for-ai-melee-combat/54130))
- Leading a target assumes a steady velocity, and a player who changes direction beats it. One frame's reading is
  unreliable: a stopped player reads as zero for a frame and the shot goes beside them.
  ([Game Developer](https://gamedeveloper.com/programming/shooting-a-moving-target),
  [Roblox DevForum](https://devforum.roblox.com/t/how-could-i-make-this-ai-hit-its-target-more-consistently/746985))
- Nothing found covers smoothing a velocity or holding off a repeated move. Those numbers are ours, to tune in play.

## The intro cutscene

Every time a boss arrives (yes, again each rotation), for every player, including downed ones.

**Server (a small `BossIntroService`, started by RoundService's boss spawn):**

1. **Wait out any open hand.** A boss never arrives while upgrade cards are up: the spawn waits on
   `TimeCore.IsHeld`, a shared state both sides read, so no dependency cycle.
2. **Place the boss on the map's boss stage.** This is an open spot and a facing per map, kept in `MapsCore` by name
   like the rest of the map tuning. It is not a part, so "no spawn parts" still holds. The intro's camera keys are in
   the boss's own frame, so every shot is raycast from the boss against the arena once, and a stage that clips a
   shot is moved.
3. **Show it to everyone** with `AOIService.SubscribeEveryone`, so every client has the rig.
4. **Hold the match**, using a new reason in `TimeCore` beside the upgrade pick's hold. It stops at once rather than
   easing, because a slow ease would let a blow land. Already stopped by a held clock: enemy movement and attacks,
   wave spawns, guns, abilities, turrets, health regen, walking and jumping. Players are also made unable to take
   damage, as a gate in `CharacterService.Damage`, until the hold lets go.
5. **Fire `Bosses.Intro`** (boss id, instance id) to all, and let go after the intro's length.
6. A player who joins mid-intro is simply held with everyone else and skips the show.

**Client (a `BossIntroController`), porting the T-Rex scene's timeline:**

- The intro clip plays on the boss's rig at full speed. It is the one clip exempt from the held clock (EnemiesController
  rescales every other clip by the time scale).
- The camera timeline is the delivered shots, handheld drift and impact shake, scaled to the new size. The camera
  takes over from CameraController and hands back.
- The HUD is hidden. Other players and ordinary enemies stay in the shots, frozen where they stood.
- The grade (colour correction, depth of field) is restored after.
- The letterbox and the title card ("SKELETON T-REX / THE BONE TYRANT") are rebuilt in vide, in the designer's style.
- Effects (dust, ground rings, roar breath, kicked-up rocks) are ported to the project's toy-brick look (VFX.md).
- Sounds (steps, stomp, roar, chomp): none come with the scene. Candidates go through a listening round with you
  before anything is wired.

## Order of work

1. Rotation in `MapsCore` / `RoundCore`, the T-Rex's data stub, and the Zombie King's removal; sim and linters.
2. T-Rex into Blender: decode, import check against the intro, `Root` bone, two parts, rescale. A render beside a
   player for your sign-off on size. **Done 2026-11-24.**
3. Clips: Idle and Walk, then the attacks, then Death and the rescaled Intro, each rendered for you. **Done
   2026-11-24, after three review rounds** (Animations.md section 16 is the recipe and the user's corrections).
4. Upload the rig and clips as group 34796361; place them under `Models.Enemies` and `Animations.Enemies.TRex`.
   **Done 2026-11-24** (Animations.md section 16, "Exporting").
5. The attack code (`Behind`, `Beside`, health phases, sequences, the charge, the dive, summons and shield, the boss
   wave with no crowd), the Fossil Guard, and the boss bar's shield marks, with sim coverage. **Done 2026-11-24.**
6. The intro: hold, damage gate, event, controller, title card, effects; then the sound listening round. **Done**,
   sounds included (2026-11-25: six rounds, `Assets/sounds/Review/TRex/`, wired through `Client/Utils/trexSounds`).
7. Boss stages on both maps, with the camera clearance check. **Picked at run time instead** (below).
8. Playtest in Studio, two players. **One player only so far**, on the test map (the executions and the brood's
   web again on 2026-11-28, through a probe).

Then the Pumpkin Head and the Spider Queen, by the same steps: copy `Assets/models/Bosses/TRex/` (the `anim/`
library is rig-agnostic except `build_rig.py`'s bone map, the leg solver's digitigrade foot and the arm check's
pieces) and start from Animations.md section 16's order of work. Its effects: VFX.md section 44 (the order of work
and what the user expects of a boss's kit), from `Assets/effects/spider/`.

**The Spider Queen (2026-11-26):** modelled (memory and `Spider/concepts/`), re-rigged into 70 rigid pieces with
per-joint leg bones and `Tip` end effectors (Models.md section 16), its Death and every other clip of its set built
(Animations.md sections 18 and 19), exported, uploaded and in the Game place, and its fight in code (below, "As built:
the Spider Queen"). It is Baseplate's filler: waves 15 / 30 / 45 go T-Rex / Spider / T-Rex. Played once in Studio,
one player, every move forced from the console. Its own effects are built (2026-11-27, VFX.md 43) and in the place.
Its sounds are its own (2026-11-28, Sounds.md 8, "The Spider Queen and her young"). Its dodge numbers were measured
the T-Rex's way (2026-11-28, Balance.md section 8: the pounce's circle 13 -> 18, the user finding it "too little for
her size"; every other move was in line). Its picture is in (2026-11-28). Still to do: a playtest of the whole fight
as drawn, with two players.

### The Spider Queen's set

The checklist answered with the spider's own body: eight scythe blades, fangs, spinnerets, a neon core. No move is a
T-Rex shape. Sizes are the `.blend`'s studs (feet about 11 out from the middle, belly 4.6 up).

| Move (clips) | Checklist item | What happens | Answer and punish window |
| --- | --- | --- | --- |
| **Scythe Cross** (`ScytheCross`, impact 0.85) | close punish, front | rears, both front blades cocked over the front, chopped down side by side and raked apart: two Lines in a chevron in front | stand clear of the two lines; the blades stick in the floor about 0.5 s |
| **Impale** (`Impale`) | close punish, all round | rises tall and stabs each foot in turn round its body: a small circle at each foot | in close inside the ring of feet, or out of it; it stands high and open meanwhile |
| **Pounce** (`PounceCrouch`, `PounceAir`, `PounceLand`) | the way to the player, and onto decks | crouches, leaps on an arc onto its target, lands with a circle | step out of the circle; it lands crouched and slow to rise |
| **Web Volley** (`WebVolley`) | ranged, aimed at players | lifts its abdomen and spits 3 web globs, one at each player in range; each leaves a sticky patch that slows | keep moving, then watch the ground |
| **Web Storm** (`WebStorm`) | bullet hell, in its own frame | rears onto its hind legs, swings its abdomen under and sprays web across the floor in front in two sweeps: 49 small circles, near, middle and far in turn | weave between the circles, or get round behind it; it lands spent on its front feet |
| **Scythe Flurry** (`ScytheFlurry`, phase 2) | the sequence with a finisher | left, right, left (each a Line on its own side), then the Scythe Cross | read the side, step to the other; the finisher's answer differs |
| **Brood** (`BroodRise`, `BroodHang`, `BroodDrop`) | goal-changer, at each boss bar break | hauls itself up on a web line and hangs out of reach while 4 egg sacs pulse round the arena, throwing a big web at one player in turn; its middle holds whoever it lands on and sends the small spiders at them; a sac still whole at the end hatches small spiders | split up and pop the sacs, and step out of each web; it drops onto its belly, dazed: the big punish window |

Phase 2: the volley spits 5 (`WebVolley5`), the Impale goes round twice, the second lap faster (`Impale2`), a Pounce
can chain, and the Flurry joins the draw. Its Intro (`Intro`, 12 s): lowered on its thread, hanging nose-down; it
levels onto its feet, studies the players, sharpens its blades on each other as a threat, coils, rears up on its hind
legs with four blades at the sky and screeches (slowed, as the T-Rex's roar), slams them into the floor, snaps its
jaws and settles into the Idle. New code each move needs: the chevron's two lines, the ring of feet, the sticky web patch, the
hang out of reach with the sacs.

### As built: the Spider Queen (2026-11-26)

- **Data**: `Data/Enemies/SpiderQueen.luau` (id 102), `EggSac.luau` (7) and `Spiderling.luau` (8). Spots are in the
  body's frame, +X its left, +Z ahead, read off `Spider/anim/clips.json`.
- **New on an attack** (`TData`): `Strikes` (a Slam made of several shapes, a Line from/to or a Circle, each landing at
  its clip second and shown `Delay` before it: the chevron, the flurry's sides, the ring of stabs); `PatchRadius` /
  `PatchSeconds` (a volley's glob leaves a web patch that slows the body in it to 0.45, on the client,
  `TimeController`); `ClipImpact` (a crowd body's clip made for a boss); the `Pounce` and `Brood` kinds.
- **New on an enemy**: `HasLegIK` (no walk clip; the IK stands and walks the legs, Animations.md section 19). The
  spiderling was the spider's rig at 0.22 on that IK (`ModelScale`, removed with it); since 2026-11-27 it is its
  own model with a Walk clip.
- **Server** (`BossService`): a front strike is turned up to 0.55 rad off its target to lay a blade on them, and made
  only if one would land (`aimedYaw`). The pounce lands Lead of the way to where its target runs, on a nav node, its
  circle shown from the crouch; Root flies `BossesCore.LeapPoint`, out of the hash (`Tags.Submerged`) meanwhile. It
  is taken at range like the charge (MinRange 24, or after `ChaseSeconds`), and when its target stands where it
  cannot walk, onto their deck. Under 50% it chains once. The brood is the goal-changer at each bar break: up its
  line and out of reach (Submerged, immune) from `BroodUp`, four sacs laid at `BROOD_LAY` round the arena (the
  guards' spots, the boss bar's marks), and down when they are all popped or 16 s pass: sacs left hatch three
  spiderlings each, the drop's circle shows 1.2 s, and it lies dazed `BossesCore.BROOD_DAZE` past its clip.
- **Client** (`BossController/Spider.luau`, `Utils/spiderFx`, `Utils/spiderSounds`, `Utils/spiderLegs`): blades cut
  red gashes and throw sparks where the server's lines are, stabs burst at their circles, the leap is drawn on the
  server's arc and lands with a stamp and a wave, globs arc off the spinnerets and splat into patches, the silk line
  is shot up and snaps on the drop, sacs are tied to it by silk and pop, a footfall where each leg group lands, the
  hurt rears its thorax and throws its jaws up. Its effects are its own kit (`Assets/effects/spider`, VFX.md 43); its
  sounds are its own (`Sounds.Bosses.SpiderQueen`, 2026-11-28, `Assets/sounds/Review/SpiderQueen/`), played through
  `spiderSounds`; only Collapse and Fall stay T-Rex takes, by the user's choice.
- **Intro**: `BossIntroController` plays any boss's: each has a `STYLES` entry (grade, handheld wander, title colours
  and moment) and its own beats.

### Making the Spider Queen her own (review, 2026-11-27; nothing built)

The user's verdict after playing: she feels too much like the T-Rex. The shapes differ but the fight's structure is
his, slot for slot: a front punish in one big hit (Chomp / Scythe Cross), an all-round punish (Stomp / Impale), a gap
closer at 24-25 studs that chains under 50% (Charge / Pounce), a volley aimed at each player (Spine Barrage / Web
Volley), a sequence with a finisher joining at 50% (Quake / Scythe Flurry). She also walks at 14 against his 13,
straight at her target, on the same 0.65-1.0 s wind-ups. Both fights ask "where do I stand round a big body". Hers
should ask "where can I still move, and where is she".

- **Add the Web Storm** (the user's idea): she rears onto her two back pairs of legs, swings her abdomen under and
  forward, and sprays a great deal of web, a bullet hell. Proposed: a sweeping pattern in her own frame, not aimed at
  each player, so it is not a second volley. `Strikes` already lands many small circles at clip times (about 40 over
  4 s, sweeping left and right), so it needs no new attack kind; real travelling bolts would be one, with their own
  hit test. The answer: weave through the gaps between sweeps, or get behind her, where she stands open. A new clip,
  and its dodge numbers measured the T-Rex's way before tuning.
  **Built 2026-11-27**: a Slam of 49 circles (radius 4.5, each shown 0.8 s ahead, 0.3 of a blow), one every 0.08 s
  of the spray on the bearing the abdomen's tip points in its clip (`WebStorm`, 7.3 s, two sweeps of about 50
  degrees each way; `Assets/effects/spider/storm_strikes.py` prints them for `Data/Enemies/SpiderQueen.luau`).
  **It is thrown as far as the player stands** (the user, 2026-11-27: "not always on the same place... the same
  motion of left-right but with greater distance and a max distance"): `TEnemyAttack.Reach` moves each circle along
  its bearing to its nearest target's distance as its warning shows, between 22 and 55 studs, every other one on
  them and the rest 9 short and long (`BossesCore.ReachedSpot`), and the server tells clients each spot
  (`EBossMoves.Spine`), which is where the spray is drawn going. Drawn as a close slam, so only when a circle would
  land on its target, out to 60 studs, every 16 s. Measured (`tools/lune/boss.luau`, the target's distance taken as
  the move begins): 0.57 / 0.41 s of reaction left at full health / near death, a 0.3 and a 0.4 s player always
  out (at a 0.75 s warning the 0.4 s one got out of 23% of spots near death: they stand near a circle's middle
  now), one standing still always hit, up to four times (52 of 100 health at wave 15). Its effects: `Spider.luau` `storm`,
  `spiderFx.Storm`. Not played yet.
- **Web Volley stays** (the user, 2026-11-27): the storm is added beside it.
- **Its clip** (2026-11-27, `WebStorm`, 7.3 s; Animations.md section 19): the spray runs 1.5 to 5.5 s in two sweeps
  of 2 s, about 46 degrees each way, and she lies spent from 6.05 s. Approved as a preview, exported and uploaded
  (132951212680580).
- **The Brood hunts from its line** (the user, 2026-11-27: hanging, "it feels less dangerous than the trex, mostly
  because is still and does nothing"). The T-Rex keeps fighting behind his shield (`think` only refuses a second roar
  while guards live); she left the fight. Now, while she hangs, she throws a web at one player in turn, bigger and
  harder than a volley's glob. Whoever stands in its middle as it lands is held where they are, and the small spiders
  go for them:
  1. the ones already out that are near the held player and not at somebody else's feet run at them;
  2. with none free, the sac nearest the held player hatches at once (three, as at the end) and they run at them;
  3. with no sac left and none free, the player is only hurt and held.
  A sac the players pop still lets nothing out, so popping sacs early is the defence. A sac hatched this way counts
  as gone, so a party that keeps getting caught brings her down sooner, with the young to pay for it.
  **Built 2026-11-27, code only** (`TEnemyAttack.Web`, `BossService`'s `throwWeb`, `catchInWeb`, `sendYoung`): a
  circle of radius 9 worth 0.6 of a blow, its middle of radius 4.5 shown as a second warning inside it, both 1.1 s
  ahead and 0.85 of the way to where their target runs; one every 2.5 s from 2 s after the sacs are laid, never at a
  player a web holds or let go under 4 s ago. The hold is 2 s (`Bosses.Webbed`, laid on by the held player's own
  `TimeController`: no walk and no jump; they can still aim and shoot). The young sent rush at 1.45 times their speed
  until it lets go (`EnemyMovementService.SetFocus`), from up to 40 studs away, unless within 8 of another player.
  The web leaves its sticky middle as a patch. **Its warning is as long as its flight from her (the user,
  2026-11-27: "make it almost guaranteed to be hitted by it if the player is close to the spider, so in general goes
  faster")**: 36 studs a second over the floor, 0.5 s at least and the old 1.1 s at most (`TEnemyWeb.Speed`,
  `MinDelay`, `BossesCore.WebDelay`). A deliberate way out of "every warning is a dodge": standing near her while she
  hangs is the mistake. Measured (`tools/lune/boss.luau`, `BroodWeb@<studs>` and `WebHold@<studs>`): at 15 studs
  (0.5 s) nobody gets out of the circle and only a 0.2 s reaction out of the hold; at 25 (0.69 s) a 0.3 s player gets
  out of the circle 94% of the time, a 0.4 s one never, and both out of the hold; at 32 (0.89 s) a 0.3 s player
  always and a 0.4 s one 94%; from 40 out it is as it was, 0.59 s of reaction left from the circle's middle and 0.79
  from the hold's. One standing or running on is always hit and held; 26 of 100 health at wave 15, and the three young bite for
  19 each there, one bite a hurt window. The tethering with her front legs is its own clip (`BroodWeb`, 2.5 s,
  Animations.md section 19, uploaded 89509361574488 and in the place): she winds the silk between her front blades
  for a second, a bead growing into a ball, then slings it from her line. The server says a web is coming 1.6 s
  before its warning (`EBossMoves.WebWind`, the clip's `Throw`, `TEnemyBoss.BroodWebThrow`); the warning stays at the
  launch (the user: "the warning on the floor should be there when the spider launches it, not when is starting to
  tethering it"), so its 1.1 s and its dodge numbers did not change. Every client plays the clip on that word
  (`Spider.OnWebWind`), winds the ball between her blade tips and flies the net from there for the warning's whole
  length. Its effects (VFX.md section 43, the table in `Assets/effects/spider/README.md`; all her silk is one fine
  glowing thread since 2026-11-28, the user's pick from a bench of looks): the ball wound with its thread and rings,
  the throw, the web dragged out of the ball by eight weights that fly apart, a net of string that billows and drapes
  on its own (thrown hard, on an arc), its landing over the whole circle with the patch on its middle. Its sounds
  are the web's Wind, Cast and WebLand and the Brood's Taut. **Played in Studio** (2026-11-28, one player standing,
  through a probe): a web held them, the nearest sac hatched three young and they rushed at 1.45 for the 2 s hold.
  The hold has its effect (2026-11-28: the held player laced in fine thread from ankles to chest and strung to
  the floor all round, pulled at as they struggle, the threads snapping one by one and the lace torn off as it lets
  go; the server now tells everybody who is held, `EBossMoves.Webbed`) and its sound, Bind (2026-11-28). The young have
  their Idle, Attack and Death (`Sounds.Enemies.Spiderling`, the crowd's levels). Their Walk clip is made for 19
  studs a second, so it is sped with them while they rush (`EBossMoves.YoungPace`, the young's id in the move's last
  number, `EnemiesController.SetWalkPace`). **Its sacs raise a shield like the T-Rex's guards, with his ShieldUp and
  ShieldBreak**: the user, 2026-11-28, "The shield sounds of the trex will be for all the bosses that has shields".
  Not built: squadmates shooting the web off the held player (my idea, not asked for).
- **She skitters. Built 2026-11-27** (`TEnemyBoss.Skitter`, `BossService`'s `stepWalk`, `enemiesUpdate`'s
  `TTick.Veers`): her legs are the IK's, so no clip was needed. She walks in darts of 0.45 to 0.9 s at 1.55 times
  her speed (about a player's 22), with holds of 0.2 to 0.45 s between. Far off, a dart goes straight for her target;
  within 34 studs it goes round them, 65 degrees off the straight line (three in ten close in at 20 degrees instead),
  and nearer than 11 she backs away at 125 degrees. Off her way she keeps her face on her target, so her front
  strikes still come. In the sim a 1 s dart at 90 degrees goes 12.4 studs across at speed 13, facing 2 degrees off
  its target. Not played: how the IK legs take a sideways run is to be seen. Her blows are as heavy as before.
- **Web is her terrain. Built 2026-11-27**: the server keeps the patches her globs leave (`layPatch`), and a player
  wading in one, 14 studs off or more, is who a Pounce goes for ahead of her nearest target, from inside its
  MinRange too, at three times the weight in the draw (`snaredTarget`). A close strike that would land still comes
  first.
- **Her own escalation. Built 2026-11-27** (`TEnemyBoss.LateWalkScale` 1.25, `LatePatchScale` 2): as her health goes
  she walks faster and her patches last longer, growing evenly from full health, where his is "more of each at 50%".
  Her phase 2 moves are unchanged.
- Scythe Cross, Impale and Pounce are already hers.

## Executions (2026-11-27; both built with their effects; both with their own sounds since 2026-11-28)

A player killed by an enemy while a boss is up is not burst into bricks: the body lies on the floor in a downed pose, the
boss comes to it and finishes it in a scene, and heals 10% of its health. Made to be clipped. The player who is
eaten sees it as a cinematic, like the intro; everybody else plays on as normal.

Both are in the game ("As built" below for the Spider Queen's, "The T-Rex's, as built" after it). Every time the
server needs (the trigger, the lock before it, the heal, each ending's length) is the kit's `Execution`, read off the
clips.

**The scenes (the user's):**

- **T-Rex:** walks up to the body and stamps, which throws the body into the air. He catches it in his mouth, shakes
  it left and right like a dog with its toy, tosses it up, and eats it as it comes down.
- **Spider Queen:** picks the body off the floor with her front pair of legs, bites its head off, and throws the body
  aside, where it bursts to pieces.

**Coming to the body (the user's, 2026-11-27):** each boss shows its hunger its own way while it comes to the body
or waits over it.

- **T-Rex:** dripping with saliva: a brute's hunger, nothing held back. The loop is built (`ExecuteStalk`, 4 s,
  "The T-Rex's, as built" below) and is subtle on purpose (the user, of a busy first take: "looks like it's having a
  seizure rather than being hungry... the 'hungry' will come from the saliva effect"): the jaw hanging open on a
  slow breath, the head drifting from side to side, one swallow; neck, head and jaw only. The drool is built (`trexFx.Drool`, VFX.md 45) and heard: a wet breath and a gulp on
  the loop's seconds, a drip as each drop lands (Sounds.md 8, "A boss's scene with a player in it").
- **Spider Queen:** smarter, so nothing drips: hungry but composed, her meal just served, her fangs at work. Built
  ("She takes her time" below). Its effect (2026-11-27, `spiderFx.Snare`, VFX.md 43; seen in ror, not played): she
  has the body on a silk line from her jaws, tied to the floor by strings, and pulls at the line each time her
  fangs work; the line drops as she prods the body and the strings snap as she lifts it.
- **The timing is every boss's** (`BossService`'s `EXECUTION_BUY_SECONDS` and `EXECUTION_APPROACH`): once his scene
  has clips the T-Rex waits as long, walks in as slowly alone, and fights on first with somebody else standing.

**The crawl and the snare (the user's, 2026-11-28; built the same day for both bosses, "As built" at the end of
this block; played in Studio through a probe as numbers, not seen; its own sounds wait on a listening round).** A
body that lies still until it is eaten gives the player nothing to feel through the 8.5 to 11 s the boss takes.
So a claimed body is awake: it falls on its front and crawls away, and the player's camera stays on the boss
behind it.

- **The crawl is automatic** (the user): no steering, since the view is locked on the boss and REVIVE is the one
  thing to press. The server picks where it ends as it picks the boss's spot now, on checked floor, away from the
  boss. It tires: about 3.4 studs a second at first, a third of that 7 s on (8.5 studs by the time her web lands,
  about 14 by the T-Rex's stamp).
- **T-Rex:** the body crawls until his stamp, which is already the first beat of his kill, throws it up. The crawl
  is the same clip for both bosses (the user: "reuse most of the crawl animation of the player for the trex too"):
  its acting is `Assets/animations/Executions/crawl.py` and its R6 clip `Crawl.rbxm` beside it, and neither knows
  which boss it is for. His own clips are untouched: his body's track starts on its back and the crawl leaves it
  on its front, so the stamp's shock turns it over as it throws it up (the game blends the body from where it
  crawled onto his bone over 0.3 s from the stamp).
- **Spider Queen: she does not go to the body, she brings it to her** (the user: "the spider acts like an actual
  spider, traps his prey with webs and then eats it"). Three new clips, played in a row, in place of her walk:
  - `ExecuteWeb` (2.7 s): one web from her tail, as the volley's but one (the user). The abdomen is raised behind
    her, the ball swells on her spinnerets with four heaves (`Swell` 0.45 to 1.5 s), both front blades are driven
    into the floor to brace, the tail is drawn back and whipped forward over her head (`Spit` 1.74, the tip at 100
    studs a second and 38 degrees up, the way the net's arc starts). **It is the Brood's net thrown from another
    place** (the user: "be also a net like in the brood attack, so you should reuse the same code from it, it just
    comes from a different place"): wound with `spiderFx.Wind` on the kit's `Spinnerets` (the point she hangs from in
    the Brood) and thrown with `spiderFx.Cast`, its flight by `BossesCore.WebDelay` (1.1 s onto a body 40 studs off)
    on the net's own arc. The first take had the tail curled over her back from the start, so the ball sat over her
    head, and it flew nearly flat in 0.42 s: "it should be more at the back ... and the ball should go mostly in an
    arc". The net binds the body's legs and waist.
  - `ExecuteLine` (1.3 s): she draws back with her jaws shut, darts her head out and spits a line onto the bound
    body (`Spit` 0.5), is rocked back as it snaps tight (`Taut` 0.72), and her left blade comes up and over onto
    the line where the line is (`Take` 1.0), presses it down to the floor and starts it in. It ends on the reel's
    first frame.
  - `ExecuteReel` (1.6 s loop): hand over hand with her two front blades, slow and steady (the user). **The blade
    goes to the line, never the line to the blade** (the user, of the first take: "it snaps onto it instead of the
    leg grabbing it smoothly"). A blade comes down onto the line 14.6 studs ahead already going back at the line's
    own pace, rides it level 0.85 studs over the floor for half a loop, then lifts its part up to her jaws and lets
    go where the line from her jaws to the other blade runs (`PullL` 0, `PullR` 0.8, the line 5 studs a second).
    Measured in the staging: the line would have to jump 0.02 studs to meet a blade as it takes it (0.06 for the
    first). Her other six feet never move, so the clip has her legs whole.
  - **How the game draws the line** (so it never jumps): straight from her jaws through each blade that has it to
    the body's ankles, a blade having it from its `Pull` to 0.64 of a loop later. The body is where its ANKLES are,
    on the line at 0.85 studs; its torso swings about them (in the `Hauled` clip).
  - **The last blade takes the line at the body's bands** and brings the body the last 4 studs itself, so the body
    ends with its ankles under her jaws, where the kill finds it.
  - **The times fit the buy window as it is** (11 s to the lock; the scene 8.65 s in, a tenth later than now).
    Staged from the moment she is free, for a body 24 studs off as it falls: the web starts at 1.16 s, is thrown at
    2.9 and lands at 4.0, the line is tight at 4.87, her blade is on it at 5.15, four pulls bring the body 22.7
    studs onto her spot by 8.65 (9.4 studs a second at most). So with somebody else standing she no longer fights
    on for 5 s first: the whole wait is hers.
  - **The body arrives on its front, and the prod turns it over** (`ExecuteKill` and `ExecuteEscape`, the same to
    the trigger as before, 0 apart): her left blade hooks in under its side at 0.5 s and flicks it onto its back
    in 0.45 s with one hop. The kit's `Lie` is face down now.
  - **The avatar's clips are in the R6 kit's style** (the user: "look at the animations of the r6 to make it that
    style", `Assets/animations/R6Reference`): the torso does the acting, the arms go far out to the sides, a leg
    leaves its hip, the sides never mirror. Three clips from before the scene are written as files, not uploaded:
    `Crawl` (a 2.2 s loop, shared), `Webbed` (0.87 s, from the net's landing to the line going tight) and `Hauled`
    (a 2.4 s loop), in `Assets/animations/Executions/` and `Spider/fbx/victim/`. The arms took three takes
    (Animations.md section 19, "The body awake"): in the head on the first, spinning about themselves and no longer
    reaching forward on the second, and on the third the first take's reach and pull again with the arm slid off
    its shoulder to clear the head (0.10 studs in at most, on 6 frames; the first take 0.47 on 600).
  - **The body is awake and bound** (the avatar's clips, `victim.py`'s `bound`): legs and waist in bands, both arms
    and the head free so the avatar is still seen and the head is there to bite. It claws as it is hauled, throws
    its arms up as it is turned over, flails and kicks both legs as one in the blades, pushes the jaws off with its
    head turned away, and goes limp at the bite.
  - **Her escape: the web burst, then the shots** (the user's pick). From the trigger the player curls in over the
    bands and shakes with the strain, tears them open at `Burst` 3.12 (arms and legs thrown wide, the head back),
    she jerks her head back off her meal and comes in again, and the first shot goes into that mouth. Every later
    beat is 0.4 s later than it was (shots 3.9, 4.2, 4.5; free 4.54; landing 4.86; standing 5.7; 7.18 s long).
- **The player's view while it waits** (previewed as `Snare*_victim.mp4`): 12.5 studs
  before the body and 2 studs up, looking back past it at her head, eased after the body so each pull is felt as a
  pull away from the camera. It stops as her blades close, where the scene's own shots have the view.
- **When the boss is already on top of the body** (agreed, 2026-11-28: "that fix is good, just make sure the player
  doesn't land on a place that the boss cannot reach"): the fear is the gap, and there is none when it kills at
  arm's length. Two rules: the boss's own killing blow throws the body clear (it flies, tumbles and skids to at
  least about 24 studs off, where the crawl starts), and the boss holds and watches before it moves. A kill by the
  crowd right beside the boss has no throw, only the crawl. **Where it lands and where it crawls to are spots the
  boss can reach**: on the nav grid, on the boss's level, with a path cost to the boss, tried away from it first
  and round to either side, and nearer when nothing farther passes (the rule of Maps.md: no player where enemies
  cannot follow).
- **Previews** (`Spider/preview/clips/`): `SnareKill_*` and `SnareEscape_*` (the whole staging, from the side, close
  on the body, on her, and the waiting player's view), `ExecuteWeb`, `ExecuteLine`, `ExecuteReel` (each clip
  alone). The ball, the bands and the line in them are stand-ins.
- **Uploaded (2026-11-28; ids in `Spider/fbx/ids.json` and `Assets/README.md`)**: her `ExecuteWeb`, `ExecuteLine`,
  `ExecuteReel` and the changed `ExecuteKill` and `ExecuteEscape` on the user's word after the second preview; the
  avatar's five (`Crawl`, `Webbed`, `Hauled` and the changed `VictimKill` and `VictimEscape`) after the third. All
  ten are Animations in the Game place (`Animations.Enemies.Spider`, `Animations.Executions.Spider` and
  `Animations.Executions.Crawl`), set through Tripwire in the open Studio: **the place has to be saved**. A place
  closed without saving gets them back with `python3 Assets/models/Bosses/Spider/anim/place_build.py clips`.
- **As built (2026-11-28).**
  - **The server lays the body out as it dies** (`BossService`'s `layOut`): its middle on the floor, the way the
    scene faces, which is the way it crawls, and how much room it has (at most 18 studs, 4 short of a wall or a
    ledge). Tried away from the boss first and round by the same bearings as before; a way with under 8 studs to
    crawl counts as part blocked. Clients get the `Claim` and a new `Crawl` stage (where the crawl ends, and how
    long after the claim its clock starts).
  - **Thrown clear** when the blow was the boss's own and the body fell within 20 studs of it: onto the farthest of
    26, 21 or 16 studs from the boss that is level floor the boss can walk a straight line to, with the body's own
    way there clear of walls, the way the blow sent it or up to 90 degrees to either side (the user: "make sure the
    player doesn't land on a place that the boss cannot reach"). In the air for its distance at 30 studs a second
    (0.55 to 0.95 s), a 3 stud skid, 0.3 s dazed, then the crawl. A kill by anything else, or with nowhere to throw
    it, goes down where it stood.
  - **The crawl is one function of time on both sides** (`BossesCore.CrawlDistance`, crawl.py's pace: 8.5 studs by
    4 s, 15 by 8.5 s, 17 by 11 s), so the server knows where the body is without a message a frame, and the body
    follows the floor under it on the client.
  - **The T-Rex stands for where the body will be** as his scene takes it, following the crawl with his spot, and
    the body crawls on under him through the scene's first 0.9 s: his stamp is what stops it, throws it up and
    turns it over (the kit's `Take`, 0.9 to 1.2 s: the body goes from where it crawled to onto the bone, and its
    limbs from the crawl to his clip). His clips are untouched.
  - **The Spider Queen plans her throw the moment she is free** (`planSnare`): the net is to land 4.65 s before
    the scene may start, on where the body will have crawled to. From where she stands when that is 24 to 42 studs
    off on a clear level line; else from 30 studs off it, the first way round from her own side with such a line,
    which she walks to facing the body (backing off one that lies at her feet) or leaps to as she reached a body
    before. Nowhere to throw from: the body bursts as any other and the scene is not used up. The `Snare` stage
    starts her web's clip on every client, which stage the net, the line and the haul off that one word; the
    scene's `Start` comes when the server's own clock says the body is in.
  - **The haul brings the body exactly onto the scene's spot** whatever the distance: the line's own travel is
    the reel's (5 studs a second), and the body comes in by a share of it worked out for the distance, the last
    blade's pull at its own (`Execution`'s `haulOf`; the staging's `haul_share`).
  - **The view while it waits** is the staging's: 12.5 studs before the body the way it crawls, 2.1 up, looking
    back past it 0.55 of the way to the boss's head, eased after the body. It hands over to the scene's shots as
    they did before.
  - **Effects** (VFX.md 43, "The body awake and the snare"; filmed in ror, `Spider/preview/snare*`): a thud as it
    goes down, a trail of itself in the air and a harder thud with a skid of scuffs when thrown, a scuff under each
    hand set down and under its dragged legs; her ball wound on her spinnerets, her braced blades, the Brood's net
    from her tail, a lace wound round the body's legs, a fine line from her jaws through each blade that has it to
    its ankles, which rings as it snaps tight and falls as the prod turns the body over; grooves torn in the floor
    by each hand the haul tears loose; the lace burst off the legs in the escape. No new templates: nothing to
    paste.
  - **Sounds** (`Sounds.Executions`, `Assets/sounds/Review/Crawl/`): all seven of the body's cues are picked
    (`Fall`, `Flung`, `Land`, `Slap`, `Netted` and `Yanked` on round 1, `Drag` on round 2), uploaded and in the
    bank (2026-11-28; silent until moderation approves them, not heard in the game). Her web, line and reel have
    her own sounds since 2026-11-28 (Swell, Cast, WebLand, Shoot, Taut, Reel; the prod and the grip take the reel's
    leg tick).
  - **Played** (2026-11-28, five runs through a probe, numbers only): her kill with the body going down where it
    stood (web 2.1 s after the claim, net on the body at 4.8, line tight at 5.6, the scene at 9.4, the body on its
    spot to a tenth of a stud); her escape; her kill with the body thrown 17 studs clear; the T-Rex's kill with the
    body thrown 14 studs, crawling 13.7 more with him walking after it, crawling on until the stamp. Played
    2026-11-28 (a probe): his escape whole, its stamp warned as a real Stomp and the cry at its blast; her killed
    11.5 s after a claim, the body falling as the normal pile and revived from it without an error (the scene's
    phase at the kill not read). Not played: a second player standing, her leap or her backing off to throw.
  - The line she pulled at while she waited (`spiderFx.Snare`, `Pluck`, `SnareLoose`, `SnareSnap`) was removed
    with its code on 2026-11-28.

**As previewed and approved (2026-11-27; clips `ExecuteKill` and `ExecuteEscape`, Animations.md section 19, renders
in `Spider/preview/clips/`; nothing is uploaded or in the game). The opening and the escape have since changed
("The crawl and the snare" above); the game still plays these:**

- **The Spider Queen's kill** (4.9 s): she prods the body, closes both front blades on its chest like tongs, lifts
  it to her jaws and turns it over, bites the head, shakes it, tears the body off, whips it aside (it bursts where
  it lands) and snaps her fangs shut through the head, which bursts. No toss and swallow: throwing its food up is
  the T-Rex's.
- **Her escape** (6.78 s, the same to the trigger at 2.75 s): the player wakes, draws and fires three times into
  her open mouth (3.5, 3.8, 4.1 s); each of the first two knocks her head back, the third throws her up screeching
  and her blades open; the player drops, lands low with a hand to the floor about 15 studs ahead of her middle and
  rises with the gun on her; she comes down reeling, open. The fling the plan proposed became a consequence of
  the shots.
- **Decided**: the body follows a `Victim` bone on her rig (the open point under "What it needs"), and plays its
  own R6 clip for its limbs.
- **As built (2026-11-27, played in Studio through a probe; Animations.md section 19, "In the game")**: the
  `Victim` bone is on her rig (a new model asset), the avatar's two clips are Roblox animations, and the two endings
  are whole clips swapped at the same time rather than an opening and two endings (they are the same to the
  trigger). In code:
  - **Claimed as it dies**: a kill by her own blow (a warning's, a ring's, a charge's) or any other enemy's
    ("When it starts" below), when she has not finished
    that player this arrival, is not finishing somebody else, shielded, up her line or under the floor, and there
    is level floor for her to stand on 13.4 studs before the body with the escape's landing spot on it too (tried
    from the side she is on, round to the far one). Clients are told before the health that downs the body.
  - **Reaching it**: once the move she is in ends, straight to her spot on her legs when that is a clear line of
    at most 34 studs, else one pounce onto it (a real one, with its circle). Not there within 9 s of setting off
    (or of when the scene may start), or killed on the way: the body bursts as any other and the scene is not used
    up.
  - **She takes her time, so the escape can be bought** (the user, 2026-11-27: "I don't have time to buy the
    revive", then "still too fast, give it 2 s more", then "it should not count the time that the boss is still
    attacking"): the ending is settled no sooner than 11 s after the move the kill found her in ends
    (`EXECUTION_BUY_SECONDS`: REVIVE is pressable 3.3 s into the down, then the dialog, the pay button's hold, the
    payment and the save), so the scene starts no sooner than 8.55 s after that. A revive of a body she has does
    not wait for the purchase dialog's OK as other revives do (`MatchService`'s QuickRevive, the user's). Alone
    with the body she walks slower, paced to stand on her spot as the scene may start (1.6 times her walk at most), or waits on it,
    with her jaws at work (`ExecuteStalk`, over the IK's walk; `EExecutionStages.Approach` tells clients). With
    somebody else standing she fights on for the first 5 s and sets off 3.5 s before the scene
    (`EXECUTION_APPROACH`), starting no move that would not be over by then and never the Brood. Played alone in
    Studio as numbers (free of her move to the scene 8.55 s, to the lock 11.0 s, also killed 4 s before the end
    of a Web Storm; the loop on her through the walk); the fight with others standing and a real purchase are
    not played.
  - **The ending is settled 0.3 s before the trigger.** A revive of that player before then, however it comes,
    makes it the escape; after, on a kill, it is given once the scene ends. The wipe waits for the scene, and for
    the victim's view of a kill to run out ("Solo" below).
  - **Kill**: she heals 10% as the body is torn off its head, and the pile lies where the body lands when a body
    can stand there (else where it fell). **Escape**: the new body is loaded on its landing spot, unseen and held,
    and let go as the clip stands the player up.
  - **The victim's view** (since 2026-11-28 the user's pick A from a second round of variants, Animations.md
    section 21): one move in profile for both endings, from her right as she prods, up with the body beside her
    jaws, under the blade she throws with for the snap; the escape ends on the player's own camera, so the hand-back
    has no cut. Both on a smooth path (`Client/Utils/cameraPath`) with every beat's shake and kick felt in full, and
    the whole match slowed on the bite, the snap and the escape's last shot (`BossesCore.EXECUTION_SLOW`). The view
    goes back as the escape stands them up, or about a second after the kill's clip ends. A revive after a kill is built, and watched, at
    the pile where the body was thrown. The Intro's last two cuts became one move (variant C, on the game's own
    curve). Animations.md section 19 has what the user said of each round.
  - **Its effects (2026-11-27, VFX.md 43, the table in `Assets/effects/spider/README.md`; seen in ror from the
    scene's own shots and from beside it, not played)**: what comes off the body is the avatar's own colours as
    pixels and bricks; her open jaws glow; the bite, the tear and the snap each burst; the heal is a bead of light
    run to her core and motes rising off her; each shot spits back out of her mouth and the last breaks chips off
    her fangs; the revive's own flash on the body as it wakes; her jaws smoulder after; her front blades stab the
    floor either side of the freed player (one landing between them was on top of the player). Seven new
    templates, in the place with the rest of her kit.
  - **Sounds**: her own since 2026-11-28 (the prod, grip, gape, lift, bite, tear, crunch, the body's burst and flop,
    the escape's shots, shriek, web burst, draw and feet; Sounds.md 8, "The Spider Queen and her young").
  - **Not done**: no letterbox or grade on the victim's view, on purpose: the REVIVE offer has to stay on screen
    through it ("What it needs" below), and the intro's letterbox hides the whole HUD. The body going down is heard
    since the crawl (`Sounds.Executions`: Fall, Flung, Land). Played by the user; by me as numbers in playtests and
    as offline renders of the clips and the shots.

**The T-Rex's, as built (2026-11-27; clips approved as previews, then exported, uploaded and played in Studio through
a probe; not seen there: Studio was off screen).**

- **Clips** (Animations.md section 16, "The executions"): `ExecuteKill` 7.75 s (stamp 0.9, catch 1.5, shake
  1.84-3.06, toss 3.45, trigger 3.8, gulp 4.42, bites 4.76 and 5.03, swallow 5.32, spit 6.74), `ExecuteEscape` 9.3 s
  (in the jaws 4.42, blast 6.3, on the floor 6.82, standing 7.72), `ExecuteStalk` 4 s. The body lies 16.25 ahead of
  him and 4.25 to his right, so `executionStand` now stands a boss off the body by its kit's whole `Lie`, not only
  how far ahead it is.
- **In code**: his kit's `Execution` (`Data/Enemies/TRex.luau`; `Tear`, `Snap`, `Draw`, `Shots` and `Free` are now
  the Spider Queen's alone and optional, `Gone` and `Spit` his), his beats in `BossController/Execution` (`TREX`,
  `trexOpening` / `trexKill` / `trexEscape`), his shots in `BossesCore.EXECUTION_SHOTS.TRex` (since 2026-11-28 the
  user's pick B, "ride the throw": up with the body each time it is thrown, over the open jaws, over the player's
  shoulder in the escape and ending on their own camera; Animations.md section 21), and the match slowed on the
  stamp, the body over the jaws, the bite and the blast (`BossesCore.EXECUTION_SLOW`). The clips changed 2026-11-29:
  he tips his head back to meet the falling body (it came through his skull), and the escape's jaws open wider.
- **Eaten, then spat out**: the head is unseen from the first bite and the whole body from `Gone` (by
  `LocalTransparencyModifier`, so its looks are still there to cut bricks from); at `Spit` its bricks are thrown
  out of his mouth onto `Land` (`reviveFx.Spill`), which is the pile a revive stands out of. Each brick is
  thrown at a spot of its own (the user: bricks "stacked on top of another making a tower"; measured, a quarter of
  them stacked when thrown anywhere within 1.8 studs, none now).
- **He waits, then walks in**: his legs are his Walk clip, so going to the body paced by the time in hand he crept
  at 0.1 studs a second with the clip at full speed (stepping on the spot for 7 s, read back in the playtest). A
  body with no leg IK now waits where it is, hungry over its Idle, then walks the whole way at one pace of at
  least 0.45 of its speed that clients are told (`EXECUTION_PACE_MIN`, `EBossMoves.Pace`).
- **A boss that cannot leap walks any clear line to the body.** Past `EXECUTION_WALK_MAX` (34 studs) only a pounce
  went, so the T-Rex, who stands 40 studs and more off after his intro, gave the body up at once (read in the
  code; `stepExecution`). A wall or a ledge on the line still leaves the body.
- **For the effects and sounds step**: every beat's second is `TREX` in `BossController/Execution` (the same as
  `anim/clips.json`'s markers), thrown from `trexOpening` / `trexKill` / `trexEscape`, where each cue and effect
  goes. Anchors: `mouthOf` (the kit's `Mouth` in his Head bone), `ToeL` / `ToeR`, `Chest` for the blast, the
  scene's body (`scene.Root`, `colorOf`), the pile at `Frame * kit.Land`. ExecuteStalk's one beat is its swallow
  at 2.9 s; the drool runs off the Jaw bone for as long as that loop plays.
- **Its effects (2026-11-27, VFX.md 45, the table in `Assets/effects/trex/README.md`; seen in ror from beside it and
  through the scene's own shots; the wait and the escape run once in a playtest by probe, the kill's swallow not; the
  templates are in the place)**: he drools while he waits (strings off his jaw and between his
  teeth, drops, wet spots); the stamp is a full Stomp with the floor kicked up under the body; every bite throws
  the body's own pixels and bricks; the swallow runs down his neck as a lump of light and the heal lights each
  spike of his back in turn; the escape's fuse, its blast in his chest and out of his jaws and eye sockets, and
  smoke out of him to the end. Twenty-one new templates (`trex_effects.luau`).
- **Sounds** (2026-11-28, `Assets/sounds/Review/TRexExecution/README.md` has the table): picked over four listening
  rounds and wired in `Execution.luau` on these same seconds, the player's clothes, grab and landings included.
  Uploaded 2026-11-28 (silent until moderation approves them). Its cry at the blast is his fight's `Hurt` (the
  user's pick, 2026-11-28: `Assets/sounds/Review/BossHits/`, cry 1). The shake's effects answer all seven of the
  head's swings (`TREX.SWINGS`, the Worry cue's `MIDS`). The escape was played in Studio through a probe
  (2026-11-28): every cue on its beat.
- **The launch stamp is his fight's Stomp** (2026-11-28, the kit's `Stamp`: the attack named by its clip, round the
  right toe as it lands, `X_STAMP_AT`'s foot at 0.9): its warning shows as the scene starts and it lands 0.9 s later,
  radius 13.75, as hard as in the fight.

**The escape, on a revive bought mid-scene (the user's):** the revive waits for the scene's trigger, then the player
breaks out instead of dying.

- **T-Rex, trigger: the body in the air, coming down to the mouth.** The player wakes up in the air, lands in the
  jaws and holds them open with their strength, takes explosives off their back and throws them down his throat; they
  go off and the player is blown clear.
- **Spider Queen, trigger: just before the bite.** The player takes out the starting tier one gun and shoots her.
  Proposed for the rest: she rears back screeching and flings them clear.
- A revive bought after the trigger is a normal one, once the debris is on the floor.

**Rules:**

- **Once per player per boss arrival** (the user). It counts as used the moment the scene starts, whichever ending
  plays. That player's next death to the same boss bursts as normal, with no scene and no heal. A death whose scene
  never starts (the boss cannot reach the body, or is on another execution) does not use it up. So a party of four
  feeds a boss 40% at most, a paid revive never feeds it twice, and the scene stays worth recording.
- **When it starts:** a kill by any enemy's blow while a boss is up, with the boss free: not shielded, hanging or
  under the floor. One scene at a time; a second death meanwhile falls as the normal pile. It was the boss's own
  attack only until 2026-11-27 (the user, killed by the bodies round her: "it should still execute me the boss"):
  a guard's, a spiderling's or the crowd's kill is hers to finish too, the nearest boss free to when it was not a
  boss's blow (`BossService`'s `executioner`). A death by no enemy (the console's `kill`) still bursts.
- **Reaching the body:** the walk is capped. The spider can pounce onto it, decks included; the T-Rex skips a body he
  cannot path to.
- **The heal lands with the kill ending**, never on an escape. `HealthLines` fire once each, also when a heal takes
  the boss back over one.
- **Revive needs bricks:** a revive builds the body from its pile where it fell (`CharacterService`). So the T-Rex
  spits the bricks back out, and the spider's thrown body bursting IS the pile, on a floor a body can stand on.
- **The abort path:** the boss dies, or the victim leaves, and the body drops into the normal pile at once.
- **Solo:** the last death ends the match, so the wipe waits for the scene, and for the victim's view of it, which
  outlasts a kill's clip (`BossesCore.KillViewEnd`, 5.8 s against the Spider Queen's 4.9) plus 0.25 s for their
  client's clock running a ping behind. The boss is let go at the clip's end as with others standing; only the
  player stays held. Ended at the clip's end (2026-11-27, measured alone in Studio), the results came up over the
  last shot, which stayed frozen under them. With it, the scene is what a lone player sees of their death: claim to
  results 8.5 s there, the view over 0.25 s before them.
- **The T-Rex's launch stamp is a real Stomp with its warning**, so players near the body still have something to
  dodge. Otherwise the boss is open for the scene's 6-8 s: the party's price for the heal.

**What it needs:**

- **Clips, one shared opening and two endings per boss** (kill, escape), the hand-over authored into them
  (Animations.md section 17). The player's side of the escape is R6 clips for the avatar (waking in the air, holding
  the jaws, reaching back, the throw, the flight; for the spider, drawing and firing): the biggest piece of work here.
- **The server locks the ending a little before the trigger** (about 0.3 s proposed): a client cannot know the branch,
  so the decision must arrive before the moment. A purchase landing after the lock is the normal revive, a Robux
  dialog opened in time but confirmed late included. A squadmate's revive and Heal All count as the victim's own.
- **The revive offer stays on screen through the victim's cinematic.** The intro's letterbox hides the whole HUD;
  hidden here, nobody could buy the escape. No countdown on it: the scene is the timer.
- **The landing:** the server picks a standable spot before the escape starts, and the new body stands there, inside
  the revive's own held and unhurt window.
- **The body is a client puppet**; the server decides only the start, the ending, the heal and the abort. Its flight
  (launch, catch, toss) must match the clip: a `Victim` bone on each rig, authored in Blender (a rig re-export), or
  code arcs to the jaw bone (cheaper, harder to keep in step). Open.
- **The victim's camera** reuses the intro's shot machinery with no match hold, on that client only. The intro picks a
  stage its shots can see; an execution happens anywhere, so its shots pull in where the arena blocks them.
- **To measure first:** the T-Rex's gape against a standing 5-stud avatar bracing it open, in the `.blend`.
- Sounds through a listening round, effects by VFX.md section 44.

**Open:**

- What an escape does to the boss: a stagger that leaves it open and no damage is proposed (a Robux revive that also
  hurts the boss leans pay-to-win).
- The explosives are in no kit: a prop of the scene only (`ReplicatedStorage.Models.Dynamite`).
- Squadmates making the boss drop the body, with no heal, by dealing enough damage during the scene: an idea, not
  asked for.
- A head bitten off an avatar, against the experience's maturity answers, even as a brick popping off.

## As built (code, 2026-11-24)

- **Server.** `BossService` runs every boss's fight: it draws its move among those that would land on its target where
  they stand ("How a boss picks its move" above),
  holds the body while busy (its `AttackWindup` > 0; `enemiesUpdate` never starts a boss's attack), moves it itself
  through a charge (run, skid, chained turn), a turn on the spot (`EBossMoves.Turn`) and a dive (`Tags.Submerged`: out of the movement update and the spatial
  hash, immune), raises the guards and holds `Tags.Shielded` (EnemiesService refuses every blow and sends
  `Bosses.ShieldHit`). Warnings go through `EnemyAttacksService.Telegraph` (any yaw, delay and length). A charge's run
  hits what its front meets and throws the player (`Bosses.Knocked`, laid on by their own client).
  `BossIntroService` places and holds (`TimeCore.IsCutscene`, stopped at once; `CharacterService.Damage` refuses
  meanwhile) and fires `Bosses.Intro`. `RoundService` brings the boss on through it, never over an open upgrade hand,
  and a boss wave is the boss alone.
- **The stage is picked, not kept in `MapsCore`.** Round the party (50, 40 or 62 studs, twelve directions), facing them,
  scored on floor for the walk-in and the body and on the intro's shots seeing the boss past the arena. Every map gets
  one with no hand data.
- **Client.** `BossController` plays each move's clips at speed 1 (`Bosses.Move`, `EBossMoves`), draws runs, turns and
  the dive exactly (`EnemiesController.Drive`), and throws the weight: footfalls on the clips' own step times
  (`TEnemyBoss.WalkSteps`, read off the `.blend`), stomps, the skid's scrape and catch, spines flying to their circles,
  the dive's crack, the shield bubble and the guards' beams, the fall. `BossIntroController` ports the delivered
  cutscene (shots in `BossesCore.INTRO_SHOTS`, handheld drift, jolts, grade, letterbox and title card in vide).
  `EnemiesController` plays a set's Death clip instead of the ragdoll and holds it, never parks a driven body, lights
  a guard's glow on its own Highlight, and a boss flinches at 0.15 of a zombie.
- **Console:** `boss trex` brings it on as its wave does (stage, intro, fight); `bossmove <clip or kind>` makes the boss
  up take that move next, out of range or cooling down.
- **Still to do:** the bosses in general (the index's BOSSES tab, the party's BEAT THE BOSS row) are `EIcons.BossSigil` and the monsters
  `EIcons.MonsterHorde` (2026-11-28, the user's picks). Each boss's own picture is in (the user's pick): `EIcons.SkeletonTRex` and `.SpiderQueen`, its head rendered from its own mesh, lit as the index's viewport
  and dropped its shadow (`Assets/ui/rendered/heads/`), named by `TEnemyBoss.Icon`, which the NEXT BOSS portrait
  and the equipment screen's "drops from" glyph read; a new boss needs one. The Pumpkin Head; a two-player
  playtest.
