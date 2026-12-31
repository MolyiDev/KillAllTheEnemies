# After wave 20: the giants and the maps to wave 100 (plan)

The game's title is "20 Waves to Escape". This is what happens to whoever stays. Agreed with the user 2026-12-27/28; on 2026-12-28 they went to sleep and asked for all of it: "make the other two variants of the
boss, think the attacks, implement them ... each one even fiercer, stronger and impossible than the last, they need to be different enough to feel like something new, a new mechanic or something different. Make
the other maps variants too towards wave 100 ... the most satisfying and juicier it can be." What is marked **(mine)** was decided while they slept: they may change it.

## 1. The story (agreed: do not change it)

The violet crystals are ONE hungry thing with roots to the planet's core. It fights only as hard as it is hurt. At wave 20 it sends its guard (the mission's boss). He falls, all goes quiet, the pods can land.
Leave and it calms down. **Stay and it is cornered**: it digs its roots into the core for power, though the core burns it too. So lava comes up through its roots' holes, and at wave 40 it comes up itself.
Every time it is beaten and nobody leaves, it digs deeper: **each version is stronger, more cracked and more burning.**
After wave 100 there is no boss: it is beaten for good, and the waves go on for ever, each fiercer than the last.

| Wave | Boss | The map from then on |
| --- | --- | --- |
| 20 | the mission's (or map's) own | **Stage 1**: the ground cracks, first lava, the great pool in the middle. DONE (field, coreLava, edge D) |
| 40 | **Crystal Giant** (`CrystalGiant`) | **Stage 2**: the map is broken |
| 60 | **Molten Giant** (`MoltenGiant`) (mine: the names) | **Stage 3**: the map comes apart |
| 80 | **Shattered Giant** (`ShatteredGiant`) | **Stage 4**: the core shows |
| 100 | **The Core** (`TheCore`): the Shattered Giant's body at its end, on a floor that goes under (mine) | **Stage 5**: it is dead, the sky is its own again but dark, the lava stays; every wave fiercer |

Violet is the living crystal's alone. All the giants stay in the ONE pool in the MIDDLE for the whole fight (the user: "I really like that the boss he stays on the middle / lava part, so the players only go and
dodge its attacks"). None of them walks.

## 2. Rules for every giant

- **Fair and brutal**: every warned blow leaves 0.45 s or more to somebody who starts 0.3 s after its mark at 22 studs a second (`FIGHT.md`, "What each blow leaves to spare"). Harder comes from more at once, less
  floor and less rest, never from a warning nobody can answer. No blow downs a player at full health; two in a row do (55% each).
- The ground warning is the hitbox. Violet = the giant's blow, red = the crowd's. **What glows burns, dark rock is safe.** What is safe inside a blow is drawn with the honeycomb (safe) look.
- Nobody goes over about 25 s without a blow aimed at them; nobody is safe far away, close in, or behind a rock unless the move says so. Never the same move three times.
- Each has ONE thing the squad does to him rather than runs from (its goal), with a clear picture of what to shoot, and its reward is the open Heart: double damage for about 3 s.
- `EXECUTION`: none (he cannot walk to a body): a player who falls bursts as with an ordinary enemy.
- NUKE ALL never kills a giant: it takes 25% of the health he has (mine).
- Health by feel, solo with the average hand of that wave (`tools/lune/run.luau`, `bossfight.luau`): 40 about 3:30, 60 about 4:15, 80 about 5:00. **The Core: 4:30 before there is no floor left**; only a hand well over the
  average, dodging well, kills it in time. Numbers UNTESTED until played: say so in every table.

### The Crystal Giant (40): whose turn is it?
`Assets/models/Bosses/CoreGiant/moves/FIGHT.md` whole, `pick.py` is the rule. Slam, Sweep/SweepIn, Spear, Dive, Drink -> Stagger. DONE offline: model, 18 clips, effects.

### The Molten Giant (60): where does the light go?
**What is new: light that bends, and cover.** He has torn more of the core out than his body holds: his ribs stand open like two doors and the Heart behind them burns white through a crystal lens. The rock has
half melted off him: broken black plates float on molten rock whose cracks MOVE toward the Heart. His back's crystals have grown into a tall fan of five blades (his outline: a great crown standing over him,
38 high at most). His club burst: that arm ends in a molten hammer that drips; the other hand is now crystal claws. Nobody may mistake him for the first one in black outline.
1. **Prisms**: he snaps blades off the fan and throws 3 to 5 at once (3 alone, 5 for four); each lands on a mark and STANDS there, 13 tall, clear crystal with health (about 3 s of a solo player's fire). Six stand at most.
   His fan grows back while they stand.
2. **The Ray**: his ribs open, the Heart charges for 2 s while the whole way is DRAWN on the floor: from him to a prism, on to the next and the next (3 legs alone, up to 6). The first prism blazes. Then it fires: every leg a
   wall of light 6 wide for 1.4 s, leaving molten floor 4 s. **Break the blazing prism before it fires and the ray has nowhere to go: it bursts in his own chest** and he hangs open (`Stagger`). That is the goal.
3. **The Lighthouse**: he leans back, the Ray comes out level and goes ROUND the whole arena once in 7 s (never faster than a warning shows: its first line stands 1.2 s). Nobody can outrun it far out: be **behind a prism**
   (its shadow is drawn safe on the floor) or **right in at his pool's edge**, under it (inside 20). So every prism broken for the Ray is a shelter less for this: the squad chooses.
4. **Meltdown**: both fists into the pool: three rings of lava run out over the ground one after the other, each with two gaps that are not in line: read them and run through.
5. **Hammer**: the Slam's child: two lines that cross, and where they cross a well stays; in a squad a third.
6. **Overload** at 75, 50, 25%: all prisms light at once and link; ONE of them pulses violet (the weak one): break it in 7 s, or the Ray goes through all of them and the Lighthouse follows at once.

### The Shattered Giant (80): where are his hands?
**What is new: he is no longer in one place.** All of him is out, and he has come apart: a bare white-hot core the size of a car hanging over the pool, and round it the pieces of a giant (skull in two halves, chest
plates, shoulders, spine) held by violet light, breathing apart and together. His **two hands are free, each 14 studs long, and go anywhere on the map**, through the floor, under it and over it. Taller than all before:
45 in the dig, what the roof lets in the cave (62 clear at the pool).
1. **Hunting hands**: a hand dives into the ground and a wake of lifted bricks runs after a player (a little slower than they run), stops under them, and bursts up as a fist (circle 9). Both hands on two players in a squad.
2. **Clap**: the hands rise either side of somebody, 26 apart, stand a moment, and come together: everything between them. Out through the open sides. A second one at once, turned a quarter.
3. **Cage**: five fingers grow out of the floor round a player, 7 out, and close in 3 s. Out through the gap by the thumb, or break a finger. In a squad somebody outside can break it for them.
4. **Collapse**: his pieces drift far apart (that is the tell), then everything is pulled IN for 3 s: loose bricks, coins, the crowd, and the players at 11 studs a second (their own clients move them, as the Red Queen's Haul does);
   run outward; then the pieces slam together and a ring bursts to 34.
5. **Torn floor**: a hand rips three or four real pieces of floor out (lava shows where they were for 10 s), holds them turning overhead as armor (they take his hits), and drops them one after the other on marks.
6. **His goal: his hands can be broken.** Each has health of its own. One broken: it lies as rubble 12 s and he fights with the other. **Both down at the same time: the core falls, bare**, for 4 s. At 75, 50, 25% the
   Collapse comes with both hands locked on the core: break them off it in 8 s or the ring goes out to 60 with two gaps.

### The Core (100): the wall
The Shattered Giant's body with every piece white-hot and hardly holding, violet lightning between them. All his moves, plus the Molten one's prisms and Lighthouse (**a hand carries a prism and turns the ray**). No goal at quarters: the
clock is the floor. **The lava rises**: five levels, one every 45 s after the first 45 (the field's `Flood` list says what goes under), each level warned 6 s before (the ground there dims, cracks and sinks), until only the last
islands are left and then nothing. His rest is half. Beaten: everything stops at once, the light goes out of every violet crystal on the map from the middle outward, the core falls in the pool, one long quiet,
then the sky. It has to be the best ending in the game. A prize nobody else has: **not decided, leave it out and leave a place for it.**

## 3. The maps

Same rules as stage 1 (`Assets/effects/core/BRIEF.md`, `field/SERVER.md`, edge D: `lava/edge/D`): real studded bricks of the map, never painted ground; organic, never pipes; lava burns players, not monsters;
**parts drawn never over today's (cave 2,362, dig 2,638), triangles never over today's +15%**: what sinks, falls and burns pays for what comes. His ring stays: 15 to 38 out flat and clear as FIGHT.md asks.
Every stage is another PLACE, not only more red: one thing nobody saw before, and one big thing that happens as it comes.

| Stage | Floor under lava | What it is | What happens as it comes (8 to 12 s, after the squad stays) |
| --- | --- | --- | --- |
| 1 | 9% | cracks, the great pool, violet sprouts; red sky / blue cave lit from below | done |
| 2 | 15 to 18% | **broken**: rivers that flow; the living crystal as arches of root bursting over the ground; ash falls. Dig: a crane topples into the lava, a mesa splits. Cave: part of the roof caves in and lies as an island, the first violet in the roof | the landmark falls |
| 3 | 22 to 26% | **coming apart**: the ground in great plates with lava between, every one joined to the next by at least two ways 8 wide; lava falls down the walls; ember storm. Sky nearly black with a red rim | the plates shift, tilt and settle: the whole floor moves under everybody |
| 4 | 28 to 32% | **the core shows**: white-gold light from below, violet lightning, pieces of the map hanging in the air round the edge, crystal everywhere the crowd does not walk | pieces of the map lift off and stay up |
| 5 | as 4 after the Core's flood runs back to it | dead crystals grey, lava slow and dark, the first stars | the light goes out |

- **Eruptions** from stage 2 on (server decides): warned bursts of lava under players between waves' fights, circle 6, red-orange lip, 1.3 s; stage 2 one every 14 s, 3 every 9, 4 every 6; never with a giant up, never in a rest.
- Every stage: a new bake of the crowd's grid in the quiet, no floor cut off, no player where the crowd cannot follow, all pods', stall's, pads' and events' places still open (or given up by name), no narrow way under 4 studs in the cave.
- Who stands where the ground changes is lifted, pushed or warned off: nobody is ever dropped into lava by a scene.

## 4. The run

- **All of it is behind `DeepCore.IsOn(mapName)`**: on in Studio and the test universe (`EPlaceIds.IsTest`), **off in the live game** (`MapsCore.DEEP.IsLive = false`), and `SwitchesCore` system `Deep` on top. With it off the game is exactly
  as it is today, for every mission and map. A map without fields has none of it.
- With it on: **the boss comes at waves 20, 40, 60, 80, 100**, exactly (the user's), never by time. For a slow player the way there must not get long: a player behind the model's pace gets smaller waves for the same Gold
  (agreed), so that wave 20 comes at about 8 to 9 minutes for them too.
- **A jump at every stay** (agreed, measured with `run.luau`: right now it gets EASIER after the first boss): stage 1 health x2 and damage +25%, stage 2 x1.5 more, 3 x1.35, 4 x1.25, each with smarter tactics; no wave over about
  90 s. After 100 each wave x1.06 on top, for ever, more bodies at once up to the cap, no rest but the pod every 5 waves.
- Staying pays clearly more Gems, and the pod's choice says both the danger and the prize before it is made (words: short, plain, a kid reads them).
- No boss after 100: the pods after every 20 waves still land (a quiet of 45 s), or nobody could go home.

## 5. Who makes what

Every maker reads `CLAUDE.md`, this file, `Assets/effects/core/BRIEF.md` ("Hard rules": its line "nothing in `src/`, no Studio, no upload" holds for all but the three marked GAME), and the rules file and MD sections of
its part **whole, before the first line**. Look at your own work six rounds or more; name the worst thing each time.

| Maker | Part | Writes in |
| --- | --- | --- |
| giantmodel | the Molten Giant's model, then the Shattered Giant's (body and hands), the prism, the Core's heat paint | `Assets/models/Bosses/{MoltenGiant,ShatteredGiant}/model/` |
| moves | the Molten Giant's clips and `FIGHT.md` + `pick.py` | `Assets/models/Bosses/MoltenGiant/moves/` |
| moves3 | the Shattered Giant's and the Core's | `Assets/models/Bosses/ShatteredGiant/moves/` |
| giantfx | the Molten Giant's effects | `Assets/effects/core/moltenfx/` |
| fx3 | the Shattered Giant's and the Core's, the Core's end | `Assets/effects/core/shatteredfx/` |
| field | stages 2, 3, 4 and the Core's flood, both maps | `Assets/effects/core/field/` |
| lava | edge D into coreLava (first), then what stages 2 to 5 look like and how they come | `Assets/effects/core/lava/` |
| run (GAME) | `DeepCore`, `DeepService`, `DeepController`, the floor, the burn, the bake, eruptions, the wave rules, the rest | `src` files named in its task |
| fight (GAME) | the four giants on the server, their data, the headless checks | `src` files named in its task |
| body (GAME) | the giants on the client: bodies, clips, effects, entrance, bar, pictures; uploads; the Game place in Studio; then sounds | `src` files named in its task |

- **Contracts first**: a model maker gives `rig.json` and a blockout within the first hour, a moves maker `clips.json` (length, beats, reach) before polishing; everybody else starts on stand-ins. The first giant's rig, names and
  `clips.json` are the pattern. The Molten one keeps every bone of the first and adds `RibL, RibR, Lens, FanA..FanE`. The Shattered one keeps the first's names for the pieces of the body and has each hand as a model of its own.
- **`src` is shared with other sessions**: new files first, hooks in existing files last, small and only yours; read a file again right before you edit it; never revert, reformat or checkout anything; no commit. The game network has ONE event id left:
  it is run's. Everything of the giants goes by `Bosses.Move` (`EBossMoves`, append only), `EnemiesService.SetState` and `Act`.
- **Studio**: only `body` opens a playtest; the others ask it. Before one: `get_studio_state`, `ListAgents`; if somebody else plays, wait. Save the Game place, never publish. No Robux, no badge, pass or product, no live config, no live universe.
- PC: 30 GB for about fifteen sessions: heavy programs behind `heavy`, one at a time each, big files in /tmp deleted, no polling loops.
- Say what was checked and how, and what was not. A report is under 20 lines and starts with what does not work.

## 6. Where it stands (2026-12-28, 09:35)
All of 2 to 4 is in `src` and in the Game place (version 3845), off in the live game by `MapsCore.DEEP.IsLive`, on in Studio and in the test game. Played in a Studio without a window: the
Crystal Giant and The Core on both maps, the Molten and the Shattered on the Fossil Dig, THE END on both. No script error left.

Open:
- the phone: not measured. The cave's stages 3 and 4 are 43 and 90 parts over the limit of 3, the dig's stage 4 is at +19% triangles: kept until the phone has said.
- a squad and a late joiner: headless only.
- sounds: three families drawn for the Crystal Giant, none picked, none in the game; the other three giants wait for that pick.
- the prize for wave 100, and whether the giants drop equipment of their own.
- the tutorial told by its waves: built (PlanTutorial.md 3a), off live and not played yet.

## 7. Decided by the user, 2026-12-28 midday (this replaces what is said otherwise above)
- **Sounds: family C ("Everything together") for all 50 of the Crystal Giant's.** The other three giants' are made in that family.
- **Names stay**: Molten Giant, Shattered Giant, The Core. **The Index asks for the giants**: "finishing the index is finishing the entire index". Other bosses' cards show their real health too.
- **Equipment (the wave 100 prize, the burning Heart worn on the back, and any of the giants' own) comes later.** Until then a giant pays **more Gems than a boss before him**, by how hard he is: 450, 550, 750 and 1,000 against 74 (Balance.md section 9, "What a giant pays").
- **Gems of deep runs**: about double an hour is fine as long as "the difficulty pays the price" (Balance.md). NUKE ALL's 25% is fine.
- ~~His fist and whatever of his stands between the lens and the player turns see-through, as the crystals do.~~ Taken back by the user the same day: no part of a boss does (section 10).
- **The fight is a boss fight and an obstacle course**: "the entire map is full of lava outside of close to the boss platforms", parts placed on purpose to jump between, so there is limited room and the squad is forced to stay close
  to him. "This needs to be balanced to give player always escape room." **When he dies more platforms show**, so that in the ordinary waves nobody is always in the middle.
- **Monsters are let in progressively**: all of them shown between waves 1 and 60; the Nest Walker for one starts in 20 to 40, not before. In `src` since the same day, not behind the gate (Balance.md section 9, "The monsters come in one by one").
- **The tutorial is told by its waves**: it starts at wave 1, goes slowly to about 3 with the first guns, runs up fast to 20 in the minigun's part, the boss comes AT wave 20 and dies to the Orbital Cannon; then GOOBER, in few words:
  leave now, the crystals are getting angry, staying makes it worse for the squad; let them rest.

## 8. The tide: a giant's fight is an obstacle course (2026-12-28; the shape is mine, the wish is the user's: section 7)

**In the ordinary waves** the map is as section 3 has it (9 to 32% lava, wide ways everywhere). **As a giant comes up the lava rises with him** and takes the whole map but a ring of platforms close round his pool. **As he dies it falls
back**, from him outward, the map's own floor comes up out of it again and more platforms than before stand over the lava that stays, so the squad has the whole map for the waves.

**The platforms** (field makes them: a new list `Course` in the field files, one a giant and map; the same list is burnt, drawn, baked and checked):
- Real studded pieces of that map's own floor, broken off at random (edge D's rule: turned and tipped every way a little, mixed sizes), never a row of alike tiles. Tops within a step of each other; the floor under the lava stays solid.
- **Close to him**: all of them 16 to about 50 studs from his middle; nobody can shoot him from farther. Two loose rings and a few between, never one circle to run round for ever.
- **Always a way out** (the user's: "always escape room"): every platform has two or more others a jump away in different directions; no dead end; a jump is never more than 60% of what a plain standing player can clear at 22 studs a second, so a
  phone's thumb can make it (measure the real jump first). Room for four players on the biggest ones.
- **Every blow of his is answerable from every platform**: from its mark, 0.3 s to see it, then on foot and by jump at 22 studs a second to floor that is dry AND outside it, 0.45 s to spare. `giant.luau` with `FIELD` says so for each giant,
  each map, each platform. Where one is not, the platform moves or his pick does not use it there: never a longer warning for all.
- Harder by giant: 40: large (10 to 14 across), short gaps (4 to 6), about a third of the ring dry. 60: smaller, and his prisms stand on platforms. 80: smaller again, and some sink for 6 s after they are stood on too long (told 1.5 s ahead by a shake), never two neighbours
  at once. 100: The Core's flood as it is, starting from 80's platforms; its last islands stay.
- **In the lava**: it burns (10% each half second, as now), it does not kill at once, and its edge can always be jumped out of. Never a body pushed or pulled by a giant into lava with no way to answer: the Collapse's pull is judged on the platforms too.
- **The crowd** walks through lava as ever and up onto the platforms: no platform it cannot reach, none over a step. Fewer of them while a giant is up if the platforms get full (fight measures).
- **How it rises**: with his own arrival (his hands come down and the lava comes up over the edge, front running outward), told first: the platforms' edges light, everything else dims, 5 s; arrows or light toward the platforms for whoever is far; whoever is still out is thrown to
  the nearest free platform, never burnt by the scene. Loot, chests, pads, the stall and pods stand where they stood when it falls. Downed players out in the lava are drawn onto a platform before it rises.
- **How it falls**: from his death's last blow, outward in about 6 s, floor breaking the surface piece by piece. It must feel like a prize.
- Parts, triangles and lights inside section 3's limits. The phone is measured by "Optimization".

## 9. Who has what now (2026-12-28 afternoon)
field: `Course` for the four giants on both maps, first a picture from above of each, then the checks. run: `DeepService` (the tide's rise and fall, burn, bake, throw), `DeepController`. fight: the blows on platforms, `giant.luau`. lava: how it all looks and comes.
body: whatever of a giant's stands before the lens turns see-through; ships the sounds; the only one in Studio. sounds: C of the Crystal Giant made ready for the game, then the other three giants in the same family. waves: which monster starts when; a giant's Gems. story: the tutorial by its waves.
- **Sounds picked, 2026-12-28**: C for everything, all four giants, THE END, the ground, the tide, and round 2 for what the fights became. All in the bank; the cues are in the client's code, not yet heard in a playtest (`Assets/sounds/Review/DeepGiants/TABLE.md`).

## 10. The giants' films approved, 2026-12-29 (this replaces what is said otherwise above)

**The user judged all 32 films of the Crystal, Molten and Shattered Giant "GOOD"** (attacks, entrances, deaths; five rounds in one day). None of it is in `src`, uploaded or played: it waits in the overlays and folders below. How they move: Animations.md 88. How they look: VFX.md 144. Their words, round by round: `Assets/effects/core/style/BRIEF.md`.

**Decided on the way**
- His light is violet. The eyes light as the T-Rex's. The word over the Crystal Giant's death is DEMOLISHED; the Molten's EXTINGUISHED and the Shattered's OBLITERATED are in the approved films.
- **No part of a boss goes see-through** ("I Don't like how the transparency on the boss works, remove it"). This undoes section 7's line on his fist.
- **He holds himself up by his hands**: both off the edge at once and he sinks or tips. The Shattered Giant and The Core are held up by their core.
- Safe ground is a yellow green telegraph with the pads' arrow, the user's design. The exact tone was asked apart and not answered in words; every film that shows it is approved in yellow green.

- **The Core's cracks: A, as they are** (2026-12-29, shown beside B, a few big ones, and C, almost none). Its model is not touched, back crystal and claws included. Its ten films were made on the user's go (2026-12-30), wait for their yes: `style/core/REPORT.md`.
- **The rising lava's signs: the new ones** (2026-12-29, `style/molten/tide/tide_sign_pick.png`): platforms that stay are yellow green with the pads' arrow, in all four fights; one about to sink fills with the enemies' violet (the Shattered Giant's, 5 s stood on; The Core's, for good). Green = go here, violet = get out, everywhere.

**What goes into `src`, together, with the user's yes**
1. The code: `~/Documents/Headless/overlay`, then `overlay_scenes`, then `overlay_style`, then `overlay_core`, then **`overlay_r6`** (2026-12-30: The Core sent back, and the same faults in all four; `Assets/effects/core/style/r6/BRIEF.md` and each maker's `REPORT.md`; all 42 films approved 2026-12-31, waits for the sounds of `DeepGiants/round3` and a yes to put it in) over it, with TOGETHER: server patches 1 to 7 (`ShatteredGiant/patches`; 7 is needed by the new hands), `r6/rise/patches/crowd-leaves-under-the-glide.patch`, and the new clips (`ShatteredGiant/moves/v9`, `CoreGiant/moves/v8`, `MoltenGiant/moves/v8`) (the later one wins; `overlay_style`'s `coreGiantFx` never beside `overlay_scenes`' older `coreGiantShow`). `src` has moved since: merge file by file.
2. The server's patches: `Assets/models/Bosses/ShatteredGiant/patches/` 1, 2, 3, 4 in this order; `Assets/effects/core/style/moves/patches/1-enemies-soften-blend.patch` (without it a giant's death errors); the Molten's hammer head (`Assets/models/Bosses/MoltenGiant/patches/1-hammer-head.patch`), measured again first.
3. The deaths' and entrances' seconds on the server, and the platforms that break under them: `Assets/cinematics/giants/SERVER.md`, written, not built.
4. Clips, pictures and meshes to upload (the user's account, `tools/asset_owner.py`): the lists at the end of each `style/*/REPORT.md`. **Never apart**: `Lock`, `LockHands_L/_R` and `LockUp`, and those with the new `GiantHands.luau`. `Backfire`, `BackfireL`, `BackfireR` need rows in `Data/Enemies/MoltenGiant.luau`.
5. Then `giant.luau`, the fights, the test game. Never checked so far: Studio, a phone, the cost of a frame, Low, two players, first person, a skip half way, the sounds by ear.

Known and left: a shot at a drawn hand misses for about a second as the Lock begins; the Crystal Giant's arm is 2.4 studs in his shoulder at 5.4 to 6 s of his entrance; the beats with no sound are listed in the REPORT files.
