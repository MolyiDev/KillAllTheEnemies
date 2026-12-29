# Bosses (plan)

The **Skeleton T-Rex** (`Data/Enemies/TRex.luau`, id 101) and the **Spider Queen** (`SpiderQueen.luau`, 102) are
built: rigs, clips, fights (`BossService`, `BossesCore`, `BossController`), intros (`BossIntroService`,
`BossIntroController`), executions, effects and sounds. Still to build: the **Pumpkin Head**, the roster on the real
maps, and a playtest of both fights with two players (every playtest so far was one player, most through a probe).
Console: `boss <name>`, `bossmove <move>`, `execute` (Commands.md). This file keeps the design rules every boss
follows, the user's calls, and the plan for the next boss. The source scene places as delivered are rendered in
`Assets/models/Bosses/preview/scenes_as_delivered.png`; the Pumpkin's is `Assets/PumpkinScene.rbxl`.

## The roster and the rotation

A map's bosses take turns, the easier first: `MapsCore.LIST`'s `Bosses`, picked by `RoundCore.GetBoss`, one after 20 waves'
bodies or sooner by time (`MapsCore.BOSS_EVERY`; Balance.md section 9). A boss whose rig is not in the place is skipped.

- Baseplate has both (Spider Queen, then T-Rex), the Fossil Dig the T-Rex, the Spider Cave the Queen.
- Planned: Pirate Cove (T-Rex, Spider Queen), Grass Lands (Pumpkin Head, Spider Queen).
- **Decided 2026-12-22**: the Spider Queen's cave comes first, then the Fossil Dig (T-Rex), then the Gardener's farm grown
  over into a jungle (PlanMissions.md section 2, "The roots"). It replaces the planned line above.
- **The two bosses' strength is swapped (2026-12-23, not playtested)**: she has 3,300 base health and slower attacks, he
  4,850 and quicker ones (Balance.md section 8, "The Queen first, the T-Rex harder"). Their equipment is swapped too
  (Balance.md section 11). Not yet: the missions' maps, so on the Fossil Dig he is still the first boss a player meets.
- **Since 2026-12-24 the T-Rex is three bosses** (not playtested): himself, the Broken T-Rex (his fight in a broken body) and the Crystal T-Rex, whose
  armor and heart are `Server/Utils/crystalRex` (Architecture.md, BossService; Balance.md section 8). As agreed 2026-12-23:
- **The T-Rex gets two more models (agreed 2026-12-23, not built)**: a wreck who escapes in Rescue Bravo, and one remade in
  crystal who dies for good in his own mission, the Spider Queen the boss after him there (PlanMissions.md section 2, "The T-Rex's story").
- **The Spider Queen gets a second model (2026-12-24, not made)**: she sheds her shell in Break the crystals and is the red Queen in Guard the drill.
  Each boss gets an ending scene and each mission an opening (PlanMissions.md section 2, "The Queen's story" and "The scenes").
- A boss needs its own picture (`TEnemyBoss.Icon`, its head rendered from its own mesh in `Assets/ui/rendered/heads/`),
  read by the NEXT BOSS portrait and the equipment screen's "drops from". Bosses in general are `EIcons.BossSigil`,
  the monsters `EIcons.MonsterHorde` (the user's picks).

## Removing the Zombie King

Done. Its id 100 stays retired in `EEnemiesIds` (ids are never reused). Its picture `EIcons.ZombieKing` is still the
heavy zombies' order picture in `OrdersCore`.

## The rig: the T-Rex fits the enemy contract with two changes

- **Two skinned MeshParts** (`Bone` and `Neon`) on one skeleton: Neon is per part. One Highlight on the Model flashes
  both.
- **A `Root` bone above the hips**, owned by the renderer as on every enemy (it carries the world CFrame). Front +Z,
  feet at Root's pivot. Root is on the ground under the hips, not at the body's middle (head 23.5 ahead, tail tip 18.1
  behind, at played size).
- **Scale:** built and exported at 0.7 of delivered, played at 0.875 (the template `ScaleTo` 1.25, after the first
  playtest: "a 20-30% more"). The `.blend`, `clips.json` and the uploaded clips are at 0.7; the Animator scales
  translations with the template, so every played stud is 1.25 times the `.blend`'s.
- Sources in `Assets/models/Bosses/TRex/`, uploaded by group 34796361 (the delivered meshes belong to group 9167302).

The Spider and the Pumpkin were delivered as rigid parts on Motor6Ds driven by a script. The rule for every boss: each
part becomes one mesh weighted 100% to its own bone, and saved poses become bone clips, so all bosses are
Animator-played clips with no per-frame Luau (the Spider Queen: 70 rigid pieces, leg bones with `Tip` effectors,
Models.md section 16). Planned Pumpkin scale about 0.75 (14 tall).

## The T-Rex's clips (Blender)

Authored in Blender as Animations.md section 7 does enemies; section 16 is the recipe and the user's corrections.
`Assets/models/Bosses/TRex/TRex.blend` holds the rig and clips, authored in `anim/trex_clips.py` (the intro carried over
by `anim/intro.py`); `anim/clips.json` lists each clip's length, loop, ground speed and beat times. Each clip is
rendered with `ror video` for the user before upload. Import check first: the delivered intro is brought in as an action
and compared against the place's own poses before anything is authored.

Facts the code rests on:

- **Boss attack clips are authored at their real timing and played at speed 1**, with an impact time per clip, not on
  `EnemiesCore.ATTACK_CLIP_IMPACT` (sped to 0.6, a 0.9 s bite would be squeezed a third shorter).
- **Ground speeds** (`TEnemyBoss.WalkSpeed` / `ChargeSpeed`) are the clips' own, or planted feet slide; the body's
  speed is lower and each clip plays at the body's speed over its own.
- **ChargeTurn is a drift**: Root is yawed 180 degrees at a constant rate over the clip, side picked by room for head
  and tail (`turnWay`, at random when both are clear).
- **Turns on the spot are stepped, never spun on idle feet** (the user, 2026-11-28: "slides rotates towards me ...
  looks pretty cheap"). Turn clips per side at 45, 90 and 180, the nearest picked and warped onto the angle needed;
  Root yawed along the clip's own curve (`BossesCore.TURNS`), so planted feet hold. Under 30 degrees no clip: the walk
  turns it at its `TurnRate`, and it walks the way it faces (walking down the flowfield's way with its face lagging
  read as "the animation looks that is going other place"). Used when its way is 50 degrees or more off its face (at
  most once a second) and on the way to an execution. Smooth: a skid's judder is not a model for it.
- **Death** comes apart into a pile of bones and holds its last frame (the R6 ragdoll cannot take this body).
- **Intro camera keys are in the delivered model's pivot frame, where the walk ENDS** (`TEnemyBossIntro.ShotsAhead`).
  Taking it for where the walk started put every shot 14.5 studs too far back. Where the delivered jaw went into the
  floor, the neck is lifted just enough.

## The T-Rex's attacks

### Why the reference bosses have the attacks they have

Survive a Million Monkeys' bosses (the monkey, the gunner, the radioactive one, as the user describes them): while a
boss is up the waves stop, and each move answers a problem a boss in a co-op shooter has. What all three have, and
the **checklist for every boss here**:

- **A way to come to the player** (a leap, a charge): nobody kites a boss forever, and a perch stops being safe.
- **A ranged attack aimed at players** (bananas, bullets, lobs): distance is never safe.
- **A close punish** (front, back, rectangle, all round): standing on it is never safe. Front and back together leave
  the sides, a position to read and take.
- **At least one sequence** with a finisher that changes the answer (six stomps; three blasts and a fourth with a
  shockwave; three + shaped punches whose safe diagonals move).
- **Many answers**: step out of a shape, jump a ring, get far, find the diagonal, keep moving. Not the same dodge twice.
- **A goal-changer** (the monkey's four summons and shield until they die: the party switches targets and spreads out).

### What makes a good boss (read on the web, 2026-11-24)

- A boss tests the skills the game taught: one attack per skill (Mike Stout, "Boss Battle Design and Structure").
- **Telegraph, attack, punish**: every attack advertises itself, has a clear answer, and many leave a window to hit
  back. "If you fail, you should know why." Here the ground warning is exactly the hitbox.
- **Don't let players lock the boss out**: kiting is answered by the charge, perches by the dive, focus fire by the
  shield.
- **Escalate in beats**: a midpoint raises the stakes, the last stretch tests everything (two or three phases).
- **Stay inside the game's rules**: no hit bigger than a player's whole health, no immunity that makes half the kit
  useless all fight (Josh Bycer).
- **Die spectacularly.**

### The T-Rex's set

The checklist answered with the T-Rex's own body (a skeleton that sinks and reassembles, neon spines, bite, tail, heavy
feet, roar): no move is a reference boss's move with a new skin. Where the target stands round it decides most of
what it does. Numbers live in `Data/Enemies/TRex.luau`.

| Attack | Checklist item | When | Answer and punish window |
| --- | --- | --- | --- |
| **Chomp** | close punish, front | target in its front cone | step out of its face; recovers with its head low |
| **Tail Sweep** | close punish, back | target in the rear cone (`Behind`) | don't hang at its back |
| **Stomp** | close punish, all round | target inside its circle, any side (`Beside`) | get out from under it |
| **Charge** | the way to the player | target far on its floor, or no one reached for a while | sidestep the line; the skid leaves it open |
| **Spine Barrage** | ranged | players far, on a cooldown | keep moving; each player dodges their own spines |
| **Fossil Dive** | the way to a player it can't walk to | target on a floor it can't path to | run out of the circle; it then stands reassembling |
| **Raise the Guard** | goal-changer, each boss bar break | 75%, 50%, 25% (`HealthLines`) | split up and kill the four guards; their shield takes every hit |

The Charge and the Dive never compete: the Dive answers only a player it cannot walk to. Phase 2 (under 50%) expands
learned moves, never a new instant hit: the Stomp becomes the **Quake** (left, right, left, the last sending a ring
out), the Charge chains once, the Barrage fires one more spine, cooldowns shorten. The shield never stays up more
than its cap (the guards crumble). The guards are 4 bodies against the 255 cap. Every landing is a floor enemies can
stand on (no player-only perches).

**No phase is ever skipped (2026-12-24, the user: "the long pause is made so the battle is longer and the players not just oneshot the bosses").** Until a quarter's shield (or, on
the Crystal T-Rex, its piece of armor) has begun, no blow takes a boss past that quarter: `Components.HealthStop`, written by `BossService.updateStop` and `crystalRex.StopShare`, read in
`EnemiesService.Damage` and `damageBatch`. Before it, one blow through two quarters gave one shield, and a bigger one killed outright. **The line breaks off whatever it is doing and the move that raises its shield begins there and then; the shield comes up in that
move, never before it** (2026-12-26, the user: "the shield should be only when they do the thing"; before, it went up at the line in the middle of any move and the move came up to 8 s later). `BossService.stepLine` calls the
move off (`breakOff`: its warnings, its globs in the air, its steps, whoever she was dragging; `EBossMoves.BreakOff` tells the clients, whose clips blend from the pose on screen) and starts the goal-changer with no rest.
The Spider Queen's shield is up with her sacs (1.4 s), the T-Rex's with his guards at the roar (0.9 s), the Red Queen's with the first of her young thrown out (0.75 s). Until then blows go on counting, down to half of the next quarter
(`Tune.RAISING_SHARE`), so nobody shoots a body that takes nothing. **What is not cut short is waited for** (`TBoss.HeldUntil`): a body in its jaws or waiting for it, a leap and its landing, a dive until it is up, a brood's drop until she is on her feet;
a run skids to its stop first.
**Up on her hind legs in a Web Storm she comes down before the move starts** (2026-12-27, the user on the cut of the day before: "it cutted too much in a snap, make it smoother"): `endSpray` puts the clip on its own last heave
(`BossesCore.STORM_OVER`), so the sweep swings home while the spray thins out, she falls on her front blades, takes the weight, and `STORM_DOWN` (1.15 s on) is where the next move starts out of that crouch. Blows count the whole time under the same
half-quarter floor. Any other move is cut into the next over 0.55 s: at most 83 degrees at any joint, none by the wrong way round, never faster than the next move itself (measured on every move, early, middle and late). The Red Queen lying dazed is seen to lie for 1 s and is then woken (`redQueen.Wake`, `EBossMoves.Wake`: up over 1.1 s). Once the last phase has begun the next blow may kill, and goes to the ending's scene as ever.
`lune run tools/lune/bossfight.luau "$PWD" check stops` (blows worth its whole bar: no quarter skipped; 14 s on the Spider Queen, 6 on the T-Rex, 10 on the Crystal one, 40 on the Red Queen) and `check gate` (at a real squad's damage: how long after the line the move begins, how long until its shield, and how long it takes nothing meanwhile).

**What is aimed is aimed at somebody it can see (2026-12-26, the user: the Red Queen "got up and started to shoot the wall, I was nowhere near").** Two causes: her volley was spat the way she happened to face (her fall leaves her facing anywhere, and 7 in 10 of the
five-glob ones had nobody before them), and her Web Storm, turned once as it starts, went on for its 7 s at the wall with the players behind her. Now a volley of hers waits until its nearest player is before her and in sight and is turned onto them (`TEnemyAttack.Facing`
"Front" beside `IsVolley`), a storm starts only at a player in sight, never at a decoy, and is given up 0.45 s after the last player leaves its sweep (`stepSpray`, `EBossMoves.SprayOver`: the same last heave, fall and landing as at a line, and she is spent as after a whole one). The Spider Queen shares all of it; the T-Rexes'
spines are thrown up off his back at every player and need no facing. `check aim`, on the flat and with a MAP.

### The boss wave is the boss alone

A boss wave spawns no crowd: the boss and its summons are the whole wave. Bodies alive from an earlier skipped wave
stay, held through the intro. Skipping is closed while a boss is up.

What the fight code has for this (in `TData` and `BossService`): `Behind` and `Beside` on an attack, health phases and
`HealthLines`, sequences (one attack repeated, its last beat able to add a ring; also the volley), the `Charge` kind
(the body runs the telegraphed line, hits what it passes, skids; a wall or ledge ends it early), the dive (out of the
spatial hash, `Tags.Submerged`), summons with a shield (`Tags.Shielded`: EnemiesService refuses every blow and sends
`Bosses.ShieldHit`). `tools/lune/sim.luau` covers each.

### How a boss picks its move (learned on the T-Rex, 2026-11-25)

The first playtest showed a tail sweep at nobody, charges to the wrong side, the shield once a fight and the triple
stomp almost never. Each came from a rule that reads well on paper. Every boss takes these:

**A move is made only if it would land on its target where they stand now** (`wouldHit` in `BossService`). "Target
behind, under 20 studs" is not that: a boss walking round a wall counted a player on the far side as behind it and
swept the wall. The test is the ground warning's own (`TelegraphCore`: inside the shape, on the floor it floods),
checked with the shape alone first.

- A front cone is turned onto its target, only within the front arc: the head never snaps round.
- A charge is made only if its run reaches the target before a wall or ledge. A chained charge turns onto its target
  only within 45 degrees of straight back and only if that run reaches them; farther round it stops.
- Nothing qualifies: another move, or walk on. Never a move that does nothing. A decoy is held to the same rule.

**Lead a target off its smoothed run, never one frame.** One frame's velocity is a jump, a dodge's first step or a
knockback. The run is averaged over about 0.35 s, and the charge's lead is capped off the straight line to the target
(`CHARGE_LEAD_ARC`, 45 degrees: the narrowest that catches a player strafing on at 22 studs a second; at 20 it never
caught anyone moving).

**Every warning is a dodge for a player who looks, and a hit for one who doesn't** (2026-11-25). The method, for every
new boss move, in lune before tuning by feel (`tools/lune/boss.luau`; Balance.md section 8):

- **The player**: 22 studs a second (the Game place's `CharacterWalkSpeed`), turning at once, no dodge roll. Reaction
  0.2 to 0.4 s (simple reaction about 0.25 s; reading an attack and choosing a way out 0.4 to 0.5 s), plus 0.1 s of
  ping (the warning reaches the client half a round trip late, the dodge reaches the server half a round trip late).
- **What it needs**: reaction + ping + (shortest run out of the shape from the worst spot the boss makes the move at) /
  22. The worst spot comes from the move's own rules (`think`, `BossesCore.Facing`, `wouldHit`). The hit tests the
  feet, a point.
- **Against its warning**, at full health and near death, and two players who do not look: one standing (always hit
  if in it) and one strafing on (hit only if the move leads).
- **Fair, not easy**: a 0.3 s player clears the worst spot near death with nothing to spare, a 0.4 s one clears most
  spots. Difficulty grows by density (cooldowns, more spines, chained charges), never by a wind-up below a reaction:
  wind-ups go no faster than `TEnemyBoss.WindupTempoMin`, while cooldowns and rests go down to `TempoEnd`. Dark Souls
  3's floor for a reaction-only tell is about 0.34 s with an invulnerable roll; with no roll, the run out is most of
  the time.
- **A move a player on autopilot always walks out of is no threat**: spines and the dive land `Lead` of the way to
  where the target is going, the charge leads in full. The warning is the hitbox: a charge's line is drawn as long and
  wide as its front rams, through the skid.

What it measured on the T-Rex (2026-11-25, tempo 1.35 to 0.7 for everything before; the wind-up floor at 0.9 after):

| Move | Warning before (full / near death) | Dodged at 0.4 s near death | Warning now | Dodged now |
| --- | --- | --- | --- | --- |
| Chomp | 1.22 / 0.63 s | 3% of spots | 1.03 / 0.81 s | 57% (95% at 0.3 s) |
| Tail Sweep | 1.35 / 0.70 | 57% | 1.15 / 0.90 | 98% |
| Quake's first beat | 0.77 / 0.52 | 7% | 0.77 / 0.68 | from beside, all at 0.3 s |
| Spine | 1.35 / 0.70 | 0% (30 ms short) | 1.15 / 0.90 | all |
| Dive | 1.89 / 0.98, on its head behind a runner | a runner never hit | 1.2 flat, 0.85 of the way ahead | runner hit; a turn back at 0.5 s gets out |
| Charge | runner crosses a 20-degree line 0.8 s before the run | never hit | 45 degrees, full lead | runner hit late in the fight; any reaction gets out |

The charge cannot catch a runner at full health with any lead: it is the readable move of the set. Before and after on
video: `Assets/effects/trex/preview_dodge.sh`. A second way to catch circling players (Ballarc's Meteor Shower,
`../Ballarc/src/Survivors/Server/Quests/MeteorShowerServer.luau`): half of a volley lands where the player stands. The
spine volley does it: its first spine leads, the rest land beside and on the spot.

**Draw among the moves that would land, by weight. A fixed order starves moves.** A boss faces whoever it chases, so
"bite, else tail, else stamp" always bit. Each move that would land weighs 1, plus up to `FRESH_WEIGHT` more as
`FRESH_SECONDS` pass without it, the move just made at `REPEAT_SHARE` (`BossService`'s `Tune`). Close moves are still
drawn before far ones.

**A circle reaches every side**: a stamp is taken on a target inside it, front and back included ("beside only" almost
never came up).

**The goal-changer comes at each boss bar break** (four segments: 75, 50, 25%). A blow past two lines is one roar,
never while a shield is up. Once a fight, the fight went flat after it.

From the web (2026-11-25): each attack has its own conditions and the boss draws at random among those that pass
(behaviour tree or weighted draw); weights can depend on distance and players near; leading assumes steady velocity
and one frame's reading is unreliable. Nothing found on smoothing a velocity or holding off a repeat: those numbers
are ours.

## The intro cutscene

Every time a boss arrives (again each rotation), for every player, downed ones included. Built for both bosses.

- **Server** (`BossIntroService`, started by RoundService's boss spawn): never over an open upgrade hand (waits on
  `TimeCore.IsHeld`); places the boss on a stage **picked at run time**, not kept per map: round the party (50, 40 or 62
  studs, twelve directions), facing them, scored on floor for the walk-in and on the intro's shots seeing the boss
  past the arena (`BossesCore.ShotsBlocked`). Shows it to everyone (`AOIService.SubscribeEveryone`), holds the match
  at once (`TimeCore.IsCutscene`: an ease would let a blow land; `CharacterService.Damage` refuses meanwhile), fires
  `Bosses.Intro`, lets go after the intro's length. A player joining mid-intro is held and skips the show.
- **Client** (`BossIntroController`): the intro clip plays at full speed, the one clip exempt from the held clock.
  Shots from `BossesCore.INTRO_SHOTS` with handheld drift and jolts; each boss has a `STYLES` entry (grade, wander,
  title colours and moment). HUD hidden; other players and enemies stay in shot, frozen. Grade restored after.
  Letterbox and title card in vide. The camera sees past what stands in it (`Client/Utils/clearView`).
- Effects in the toy-brick look (VFX.md); sounds through a listening round with the user before wiring.

## Order of work

For the next boss (the Pumpkin Head), as the T-Rex and the Spider Queen were done:

1. Its line in `MapsCore`'s `Bosses`, its data stub; sim and linters.
2. Into Blender: decode, import check against the delivered intro, `Root` bone, parts as one-bone meshes, rescale. A
   render beside an R6 body and a check against each map's narrowest passage for the user's sign-off on size.
3. Clips: Idle and Walk, then attacks, then Death and the Intro, each rendered for the user (Animations.md section 16's
   order of work; copy `Assets/models/Bosses/TRex/anim/`, rig-agnostic but `build_rig.py`'s bone map, the leg solver's
   foot and the arm check's pieces).
4. Upload as group 34796361; models under `Models.Enemies`, clips under `Animations.Enemies.<Set>`.
5. The fight: its set against the checklist, every move measured by "Every warning is a dodge" before tuning; its
   goal-changer measured by Balance.md section 8.
6. Intro, its `STYLES` entry and title; effects by VFX.md section 44 (from `Assets/effects/spider/`); sounds through a
   listening round.
7. Its execution (below), its picture (`TEnemyBoss.Icon`), its equipment set.
8. Playtest with two players.

### The Spider Queen's set

The checklist answered with the spider's own body (eight scythe blades, fangs, spinnerets, a neon core). No move is a
T-Rex shape. Numbers in `Data/Enemies/SpiderQueen.luau` (spots in the body's frame, +X its left, +Z ahead, read off
`Spider/anim/clips.json`).

| Move (clips) | Checklist item | What happens | Answer and punish window |
| --- | --- | --- | --- |
| **Scythe Cross** (`ScytheCross`) | close punish, front | both front blades chopped down side by side and raked apart: two Lines in a chevron | stand clear of the lines; the blades stick in the floor |
| **Impale** (`Impale`) | close punish, all round | rises tall and stabs each foot in turn: a circle at each foot | in close inside the ring of feet, or out of it |
| **Pounce** (`PounceCrouch`, `PounceAir`, `PounceLand`) | the way to the player, onto decks | leaps on an arc onto the target, lands with a circle | step out of the circle; it lands slow to rise |
| **Web Volley** (`WebVolley`) | ranged | spits a glob at each player in range; each leaves a sticky patch that slows | keep moving, watch the ground |
| **Web Storm** (`WebStorm`) | bullet hell, in her own frame | rears onto her hind legs and sprays web in two sweeps: 49 small circles | weave between, or get behind her; she lands spent |
| **Scythe Flurry** (`ScytheFlurry`, phase 2) | sequence with a finisher | left, right, left, then the Scythe Cross | read the side, step to the other |
| **Brood** (`BroodRise`, `BroodHang`, `BroodDrop`) | goal-changer, each bar break | hangs out of reach on her line while 4 egg sacs shield her and she throws webs; sacs left hatch spiderlings | pop the sacs, step out of each web; she drops dazed: the big punish window |

Phase 2: the volley spits 5, the Impale goes round twice, a Pounce can chain, the Flurry joins. Intro (12 s): lowered on
her thread, levels onto her feet, sharpens her blades, rears and screeches, slams them into the floor.

What the code does for her (`BossService`, `BossController/Spider.luau`, `Utils/spiderFx`, `spiderSounds`,
`spiderLegs`):

- `TEnemyAttack.Strikes` (a Slam of several shapes landing at clip seconds); `PatchRadius` / `PatchSeconds` (a web
  patch slowing the body in it, laid on by the client's `TimeController`); `HasLegIK` (no walk clip: the IK stands and
  walks her legs, Animations.md section 19). Spiderlings are their own model with a Walk clip.
- **A front strike lays the blade's middle on its target** (`BossesCore.StrikeTurn`, at most 0.55 rad). Turned by fixed
  steps, the target stood at the blade's edge. The Flurry's first strike that would land is laid on them (the mirrored
  chops always laid the second).
- The pounce lands `Lead` of the way to where its target runs, on a nav node; Root flies `BossesCore.LeapPoint`, out
  of the hash (`Tags.Submerged`). A boss out of the stream is held where its move ends until packets return
  (`LAND_HOLD`).
- Her sounds are her own (Sounds.md 8, "The Spider Queen and her young"); only Collapse and Fall are T-Rex takes, the
  user's choice. **The shield sounds are the T-Rex's for every boss with a shield** (the user, 2026-11-28).

### Making the Spider Queen her own (review, 2026-11-27)

The user's verdict after playing: she felt too much like the T-Rex. Her moves filled his slots one for one (front
punish, all-round punish, gap closer chaining under 50%, volley, sequence at 50%), on the same wind-ups. Both fights
asked "where do I stand round a big body". **Hers asks "where can I still move, and where is she".** Built:

- **Web Storm** (the user's idea): a sweep in her own frame, not aimed at each player, so not a second volley. **It is
  thrown as far as the player stands** (the user: "the same motion of left-right but with greater distance and a max
  distance"): `TEnemyAttack.Reach` moves each circle along its bearing to its nearest target's distance (22 to 55
  studs), every other one on them and the rest short and long (`BossesCore.ReachedSpot`); the server tells clients
  each spot. Circles printed for the data by `Assets/effects/spider/storm_strikes.py`. **Web Volley stays** beside it.
- **The Brood hunts from its line** (the user: hanging, "it feels less dangerous than the trex, mostly because is
  still and does nothing"). While she hangs she winds a web between her front blades (`BroodWeb` clip) and slings it at
  one player in turn. Whoever stands in its middle as it lands is held (no walk or jump; they can aim and shoot), and
  the young go for them: free ones near the held player first; else the nearest sac hatches at once; else the player
  is only hurt and held. A sac popped early lets nothing out, so popping is the defence; a party that keeps getting
  caught brings her down sooner, with the young to pay for it. **The warning shows at the launch, not the wind**
  (the user: "the warning on the floor should be there when the spider launches it, not when is starting to tethering
  it"). Not built: squadmates shooting the web off a held player (my idea, not asked for).
- **The web's warning is its flight from her** (the user: "make it almost guaranteed to be hitted by it if the player
  is close to the spider"): `BossesCore.WebDelay` (`TEnemyWeb.Speed`, `MinDelay`). The one deliberate exception to
  "every warning is a dodge": standing near her while she hangs is the mistake. Still measured per distance
  (`tools/lune/boss.luau`, `BroodWeb@<studs>`, `WebHold@<studs>`).
- **She skitters** (`TEnemyBoss.Skitter`, `stepWalk`): darts at about a player's speed with holds between; far off
  straight at her target, close in round them, nearer still backing away, keeping her face on them so front strikes
  still come. How the IK legs take a sideways run is not yet seen in play.
- **Web is her terrain**: the server keeps her patches (`layPatch`); a player wading in one is who a Pounce goes for,
  even inside its MinRange, at three times the weight (`snaredTarget`). A close strike that would land still comes
  first.
- **Her own escalation** (`TEnemyBoss.LateWalkScale`, `LatePatchScale`): she walks faster and her patches last longer
  as her health goes, evenly from full health, where his is "more of each at 50%".

### The Red Queen's own fight (2026-12-24, in the Game place, unpublished)

She asks "am I standing on her silk, and which way does she come through next?". What was agreed and who made what: `Assets/models/Bosses/Spider/story/fight/BRIEF.md`.
Her data is `Enemies/RedQueen.luau`; what she does past any boss is `Server/Utils/redQueen`,
lent `BossService`'s functions as `crystalRex` is; what both sides agree on is in `BossesCore` (`SwingPoint`, `ThreadPoint`, `SwingFallPoint`, `EggPoint`, `DragShare`); her times are
`TEnemyBoss.Swings`, off her clips.

- **The show, at each quarter** (an attack of Kind "Own" with `HealthLines`: the goal-changer needs no Kind of its own): `Eggs` > `Up` > `Swing`, one lane after another > `Fall`.
  Her young are real bodies thrown through the air, held as one climbing out of the floor is, and are her shield's guards. Off the floor she is out of the spatial hash and
  shielded, as the bone Queen on her line, so shots find her by `BroodAimPieces`.
- **Where a lane may lie**: clear floor 7 studs across, level within 3.2 and with no deck over it, where she is lowest (the middle quarter of it); what is clear past that she rakes too, up to its middle 60%,
  and only that is warned of. Over the rest she is high in the air, which rays look through (`sightCast`). Asked of all she could rake, 16 studs wide, the cave let 24% of her lanes meet anybody. What is too thin to stop
  her (a post, an arch's foot) counts against a lane (`Clutter`).
- **A real pendulum** (round 2, the user: "she stops for a lot of time on the air ... do physics calculations"): a pass takes `BossesCore.SwingSeconds` of its lane, and one ends in the instant the next begins,
  from the same point, in another plane: at rest that costs nothing. There is no phase between them; her turn (`SwingTurn`, a twist round the thread, the shorter way) is laid over the top.
- **Each lane goes where somebody will be**: every way round the coming high end is looked down while she is on the pass before it (`fanOf`, a slice a frame), and as her turn starts the one that best meets a player is taken, weighed in
  studs of a miss (`costOf`): their run read along its arc as the crowd reads it (`EnemyMovementService.AheadOf`), under her lowest point, the players in turn, its far end within reach of somebody for the lane after it, and never the way she came by
  for a small gain. The first lane's way is settled as her feet leave the floor (`SwingAim` then too). By her own aim 95% go through where somebody will be on open ground, 50 to 67% in the cave. Choosing costs under 1 ms.
  Whether her thread gives is settled before the next lane is, so none is ever warned of and not swung.
- **A lane's warning is one rectangle** (the user, 2026-12-24, on five end to end: "it cannot just be one big rectangle?"): it fills, full as her blades get to its near end, and is wiped away under them as they run down it, so all
  that is still drawn still hurts. Any line can do it: `EnemyAttacksService.Telegraph`'s last argument, `front`, how fast its blow runs down it (`LaneRun` works hers out: a steady run within about 3 studs of her blades).
- **No lane at all** (a narrow way): she never leaves the floor; her young hold the shield while she fights on, and it falls with them, with no daze.
- **Her thread gives** on the way up of the fifth pass at the soonest, where there is floor to come down on and 12 studs clear to lie in; 5 s past her time, wherever she is.
- **The Haul** trusts nobody: the server says who stood on a web as she heaved and how far they may come (`TraceLine`: a wall or a ledge ends it), their own client moves them, and the cross lands on where
  everybody really is. A web's circle is taken back at the pull (`EnemyAttacksService.TakeBack`): it warned of a drag, not of a blow.
- Checks: `bossfight.luau "$PWD" check queen [1 to 5]` (her order of events; 5 is no room, let go and killed in the middle of a show), `check stops`, and `MAP=<built map> ... check lanes`.

## Executions (2026-11-27; both built with their effects; both with their own sounds since 2026-11-28)

A player killed by an enemy while a boss is up is not burst into bricks: the boss comes to the body and finishes it in
a scene, and heals 10% of its health. Made to be clipped. The player finished sees it as a cinematic; everybody else
plays on. Every time the server needs (trigger, lock, heal, each ending's length) is the kit's `Execution`
(`TEnemyExecution`), read off the clips. Architecture.md, BossService's executions, has the code's shape.

**The scenes (the user's):**

- **T-Rex:** stamps by the body, throwing it into the air; catches it in his mouth, shakes it like a dog with a toy,
  tosses it up and eats it as it comes down; spits its bricks out (the pile a revive stands out of). Beat seconds in
  `BossController/Execution`'s `TREX` (as `anim/clips.json`'s markers), cues and effects from `trexOpening` /
  `trexKill` / `trexEscape`.
- **Spider Queen** (the user's pick, 2026-12-27; she bit the head off until then, and the game shows no gore: VFX.md 142):
  closes her front blades on the body like tongs and lifts it, charges a ball of silk between her fangs and shoots it, winds the
  body shut in a cocoon on her blades, drinks through its thread (her heal, gold), and swings it round her and over her back
  onto the floor, where it bursts into the body's bricks (the pile). 9 s. No toss and swallow: throwing food up is the T-Rex's.

**The escape, on a revive bought before the trigger (the user's):**

- **T-Rex** (trigger: the body in the air over his mouth): the player lands in the jaws, holds them open, throws
  explosives down his throat (`ReplicatedStorage.Models.Dynamite`, a prop of the scene only) and is blown clear.
- **Spider Queen** (trigger: just before she lets the web go): the player tears the web bands open, draws the tier 1 starter and
  fires three times into her mouth, the first bursting the silk in it; she is thrown up screeching, the player drops and rises with the gun on her.
- A revive after the trigger is a normal one, once the debris is down.

**Coming to the body (the user's):** each boss shows its hunger its own way.

- **T-Rex:** a brute's hunger. `ExecuteStalk` is subtle on purpose (the user, of a busy first take: "looks like it's
  having a seizure rather than being hungry... the 'hungry' will come from the saliva effect"): jaw hanging on a slow
  breath, head drifting, one swallow; the drool (`trexFx.Drool`, VFX.md 45) and its wet sounds carry it.
- **Spider Queen:** smarter, nothing drips: composed, her fangs at work.

**He waits, then walks in.** A boss's legs are its Walk clip: paced to arrive on time it crept at 0.1 studs a second on
a full-speed clip. A body with no leg IK waits where it is, hungry over its Idle, then walks the whole way at one pace
of at least `EXECUTION_PACE_MIN` of its speed, which clients are told (`EBossMoves.Pace`; Animations.md, "A walk the
server paces needs its pace sent"). A boss that cannot leap walks any clear line to the body; past
`EXECUTION_WALK_MAX` only a pounce went, so the T-Rex (40 studs and more off after his intro) gave every body up.

**She takes her time, so the escape can be bought** (the user: "I don't have time to buy the revive", then "still too
fast, give it 2 s more", then "it should not count the time that the boss is still attacking"): the ending is settled
no sooner than `EXECUTION_BUY_SECONDS` after the move the kill found the boss in ends (REVIVE pressable 3.3 s into the
down, then the dialog, the pay button's hold, the payment, the save). A revive of a claimed body does not wait for the
purchase dialog's OK (`MatchService`'s QuickRevive, the user's). Alone with the body the boss is paced to arrive as the
scene may start; with somebody else standing it fights on first and sets off `EXECUTION_APPROACH` before the scene (a
dive's own length for one that dives), starting no move that would not be over by then. **A wall between it and the
body is leapt or dived under, whatever the move's cooldown** (the user, 2026-12-16: the T-Rex fought on, ended with a
wall between it and the body and gave the scene up; "just leap to him, it doesn't matter the cooldown"): the T-Rex,
with no leap, dives and comes up on the scene's spot, its warning ring on the floor there.

**The crawl and the snare (the user's, 2026-11-28; built for both).** A body that lies still for the 8.5 to 11 s the
boss takes gives the player nothing to feel. So a claimed body is awake: it falls on its front and crawls away, and the
player's camera stays on the boss behind it.

- **The crawl is automatic** (the user): no steering; REVIVE is the one thing to press. It tires
  (`BossesCore.CrawlDistance`, one function of time on both sides, so the server knows where the body is with no
  message a frame). One clip for every boss (the user: "reuse most of the crawl animation of the player for the trex
  too"): `Assets/animations/Executions/crawl.py`, `Crawl.rbxm`.
- **The server lays the body out as it dies** (`layOut`): the way it crawls and how much room it has, away from the
  boss first, round to either side.
- **Thrown clear** when the boss's own blow killed it at arm's length: onto level floor the boss can walk a straight
  line to, with the body's way there clear, then a skid, a daze and the crawl. A kill by anything else, or with nowhere
  to throw, goes down where it stood. **Where it lands and where it crawls to are spots the boss can reach** (the user:
  "make sure the player doesn't land on a place that the boss cannot reach"; Maps.md: no player where enemies cannot
  follow).
- **T-Rex:** stands for where the body will be and follows the crawl; his stamp, the scene's first beat, stops it,
  throws it up and turns it over (the kit's `Take`: the body blends from where it crawled onto his bone). **The launch
  stamp is his fight's real Stomp with its warning**, so players near the body still have something to dodge.
- **Spider Queen: she does not go to the body, she brings it to her** (the user: "the spider acts like an actual
  spider, traps his prey with webs and then eats it"). She plans her throw the moment she is free (`planSnare`): from
  where she stands on a clear level line, else from a spot she walks or leaps to; nowhere to throw from, the body
  bursts and the scene is not used up. `ExecuteWeb` throws **the Brood's net from her tail** (the user: "be also a net
  like in the brood attack, so you should reuse the same code from it, it just comes from a different place"),
  abdomen raised behind her, the ball arcing (a ball over her head flying flat was sent back: "it should be more at the
  back ... and the ball should go mostly in an arc"). `ExecuteLine` spits a line onto the bound body; `ExecuteReel`
  hauls it hand over hand, slow and steady.
- **The blade goes to the line, never the line to the blade** (the user: "it snaps onto it instead of the leg grabbing
  it smoothly"): a blade comes down onto the line already moving at the line's pace. The line is drawn straight from
  her jaws through each blade that has it to the body's ankles, so it never jumps. The haul lands the body exactly on
  the scene's spot whatever the distance (`Execution`'s `haulOf`). The body arrives on its front and her prod turns it
  over (the kit's `Lie` is face down).
- **The avatar's clips are in the R6 kit's style** (the user: "look at the animations of the r6 to make it that
  style", `Assets/animations/R6Reference`): the torso acts, the arms go far out, a leg leaves its hip, the sides never
  mirror, no limb through the head (Animations.md section 19, "The body awake"). Bound: legs and waist in bands, arms
  and head free so the avatar is still seen.
- **The view while it waits**: before the body the way it crawls, a little up, looking back past it at the boss's
  head, eased after the body so each pull is felt; it hands over to the scene's shots.

**The victim's view** (picked from rendered variants: Animations.md section 21;
`Assets/models/Bosses/execution_variants.py`): the Spider Queen's is pick A (one move in profile, ending on the player's
own camera so the hand-back has no cut), the T-Rex's pick B ("ride the throw"). Shots in `BossesCore.EXECUTION_SHOTS`,
on `Client/Utils/cameraPath`, and the whole match slowed on the scene's beats (`BossesCore.EXECUTION_SLOW`). **No
letterbox or grade on it**: the REVIVE offer has to stay on screen through it, with no countdown (the scene is the
timer).

**Rules:**

- **Once per player per boss arrival** (the user), used the moment the scene starts, whichever ending plays. A death
  whose scene never starts does not use it. So a party of four feeds a boss 40% at most, and a paid revive never feeds
  it twice.
- **When it starts:** a kill by any enemy's blow while a boss is up and free (not shielded, hanging or under the floor),
  the nearest free boss when it was not a boss's blow (`executioner`; the user, killed by the crowd round her: "it
  should still execute me the boss"). One scene at a time; a body killed meanwhile crawls and waits its turn (the
  user, 2026-12-16: "queue them"), its time to buy the escape counted from its death. A
  death by no enemy (the console's `kill`) bursts.
- **The ending is settled about 0.3 s before the trigger**: a client cannot know the branch, so the decision arrives
  before the moment. A revive of that player by then, however it comes (their own, Heal All), is the escape; after,
  it is a normal revive once the scene ends.
- **The heal lands with the kill ending**, never on an escape. `HealthLines` fire once each, also when a heal takes the
  boss back over one.
- **Revive needs bricks**: a revive builds the body from its pile, so the T-Rex spits the bricks back out (each at a
  spot of its own: thrown anywhere close, a quarter stacked into a tower) and the spider's cocoon bursting is the
  pile.
- **Escape:** the new body is loaded on a standable landing spot picked before the escape, unseen and held, and let go
  as the clip stands the player up.
- **Abort**: the boss dies or the victim leaves, and the body drops into the normal pile at once. The boss not at its
  spot in time, or killed on the way, the body bursts and the scene is not used up.
- **Solo:** the wipe waits for the scene and the victim's view of it (`BossesCore.KillViewEnd`, plus 0.25 s for the
  client's clock a ping behind). Ended at the clip's end, the results came up over the last shot.
- Otherwise the boss is open for the scene's seconds: the party's price for the heal.

**Open:**

- What an escape does to the boss: a stagger that leaves it open and no damage is proposed (a Robux revive that also
  hurts the boss leans pay-to-win). Not built.
- Squadmates making the boss drop the body, with no heal, by dealing enough damage during the scene: an idea, not asked
  for.
- Not played: a second player standing through a scene, her leap or backing off to throw, a real Robux purchase
  mid-scene. The crawl's body sounds were silent pending moderation when last checked.

## The giants of the great pool (2026-12-28)

Bosses of waves 40, 60, 80 and 100 for a squad that stays past wave 20: PlanDeep.md section 2 is their plan, Architecture.md
("coreGiant") how they are built, `Assets/models/Bosses/{CoreGiant,MoltenGiant,ShatteredGiant}/moves/FIGHT.md` each fight.

| | His question | What the squad breaks |
| --- | --- | --- |
| Crystal Giant (40) | whose turn is it, and what floor is still dry? | both hands off the pool's edge as he drinks |
| Molten Giant (60) | where does the light go? | the prism his light goes through |
| Shattered Giant (80) | where are his hands? | both hands, best at once |
| The Core (100) | how much floor is left? | the same, before the floor is gone at 4:30 |

- **Done**: the server of all four, checked headless (`tools/lune/giant.luau`); every blow leaves 0.54 s or more to whoever starts 0.3 s
  after its mark.
- **On platforms** (2026-12-28, PlanDeep.md section 8): all four fight on the tide's ring of them; no blow of theirs is made at somebody it
  leaves no way out (Architecture.md, "coreGiant"). Checked headless on both maps' layouts, the players walking and jumping.
- **In a squad** more comes at once, never sooner: lava up under others beside a blow at one, slabs together, more health a head. Average squads beat the first
  three always and The Core about one time in two or three, by a tool (Balance.md section 8).
- **Not done**: nobody has played one. Health is by a tool's median player (Balance.md section 8, "The great pool's giants").
- **Changed from the papers while building**: a hand in a Drink holds 1.9% of his health, not 4% (the median player alone could not
  break both in the 12 s); a prism the Lighthouse spends breaks 20 degrees after the light has passed, so nobody loses their shade under
  it; The Core's light reaches 70 past its prism, and he shades from it himself.
