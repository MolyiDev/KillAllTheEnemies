# The phone loop (asked by the user 2026-12-25)

"A recursive loop in the phone so you catch everything there, fix it and then go on again": measure on the Galaxy A13, fix, publish, measure again.

**Rules**
- Rounds are published to the private TEST universe only (`tools/publish_test.py`, after a save of each place in Studio). The live game: one publish at
  the end, after asking the user once.
- Never lower how anything looks to gain speed without asking.
- A round: save the 3 places, publish to test, full bench on the phone (Lobby `bench`, Game `bench` in the Spider Cave, Game `bench @fossildig,ofmap`,
  AFK), fix down the ranked list, check each fix in Studio, again with only what changed and what was slow. One full run closes it.
- **Not only the big things: "the most optimized it can be"** (the user, 2026-12-25). Freezes first, then every phase's mean and p99, every labelled
  hook by its cost, what each case leaves behind (instances, memory), the loading times, down the whole list. Each round works from a ranked list of
  all of it, kept under the round; an item leaves it fixed, or with the measurement that says it cannot be made cheaper without changing the look.
- It stops when that list is empty and a full run shows no script error and nothing slower than the run before.
- After each round: a short before and after table to the user, and a line below.
- Test place ids: Lobby 98738088429658, Game 131663110055306, AFK 122709818965099. Compare with `runs/*phone-lobby-second.json`, `*phone-game-second.json`.
- After a killed phone run: `adb shell settings put global stay_on_while_plugged_in 0`.
- **The phone never idles** (the user, 2026-12-25): no player gone AFK, and never Samsung's idle mode, which holds Roblox to 15 fps and spoils every
  number. `bench.py phone` touches the screen every 60 s (150 s inside a long case). Outside a run nothing does: start each run fresh with
  `tools/phone/run_bench.sh <label> "<words>" <place id> lobby|game`, which rejoins, and never measure on a session left waiting. A run whose phases read
  a flat 65 or 200 ms was capped: throw it away and run it again.
- **Before each publish's first run: `python3 tools/grant_test.py`** (the group's animations and sounds to the test universe, with the key in `.env`, the
  user's yes). Without it they are refused there (403) and monsters stand still, so the run reads cheaper than the game.
- Nobody is there at night: what needs the user (a change of look, Robux, the live game) is written down for the morning and the loop goes on.
- One Studio playtest at a time; ask the other sessions first; `StudioMap` rests at FossilDig (as the Bravo session left it).

**Before round 1**
- [x] Fossil Dig and Lobby in Studio on the final code: no script error (`2026-12-25_0158-game-safe-dig3.json`, the `safe-lobby` run).
- [x] Spider Cave with the freeze fix, both Queens: no script error, p99 6 to 16 ms (was 160 to 220) (`2026-12-25_0215-game-safe-cave3.json`).
- [ ] Two single frames left there: the Spider Queen dying (173 ms) and coming back (205 ms); the Red Queen's eggs bursting (76 ms).
- [ ] The emotes' sounds in and played in Game and Lobby (session "Emote wheel and super dap", from about 03:00).
- [ ] The three places saved, then published to test.

**Rounds**
Round 1 (2026-12-25, from 02:39): Lobby on the phone, `phone-r1-lobby`, test place version 3.
- Cave: `phone-r1-cave` (313 cases, version 3, no error, no cap; idle P50 36 ms at the start and at the end). **Its body was an R15**: the test universe's
  avatar setting is R15 and the live one's R6, so no potion was drunk there. `loadCharacter` asks for R6 in the test universe since version 4
  (`LoadCharacterWithAvatarRulesAsync`; rules on a HumanoidDescription do not pick the rig). Compare bodies' costs only from version 4 on.
- Its "idle" cases at 6.5 to 7 ms of `WeaponController` are most likely the gun shooting a crystal by itself (touch auto-fire; reasoned, not profiled): read them as firing.
- Dig: `phone-r1-dig` (62 cases, version 4). Lobby's fixes are in test version 4 of the Lobby, not measured yet.
- `tools/publish_test.py` closes the test servers on older versions, and `run_bench.sh` refuses to measure on one (exit 2).
- A FREEZE line marked "(the phone, short of memory)" had Android's own memory trouble in it: not the game's.

Round 1's fixes, in Studio (phone numbers to come): Spider Queen's egg sacs, map crystals 0.28 to 0.16 ms, sky and range hooks, the class page and the Index
built in parts (Index open 44 to 23 ms), Lobby streaming (`StreamingMinRadius` 1024), creatures' floor, rocks and silk built ahead (first crater 4.1 to
about 2 ms), the stall's words resting off screen, empty piece pools doing nothing, class checks on every object a screen moves.
Tried and taken out: kept voices for `PlayWorldRandom` (41 us a landing either way; the engine's Play is the cost).

Round 2 (from 06:28): `phone-r2-lobby` (Lobby 5), `phone-r2-game` (Game 7), `phone-r2-guns` (--catch), then `phone-r3-lobby` (Lobby 6).
- Lobby, the same 327 phases over r1, r2 and r3: mean 72, 64, 62 ms; p99 162, 132, 125; phases with a frame over 250 ms 44, 31, 28; over 1 s: 6, 0, 0.
- r1's `place/` cases (41 ms) are no baseline: parts of the lobby were not streamed in (323 draws against 415 to 455, the theatre and the boards at 0).
  Whole, it was 53 to 59 on 22 and 23 December, and 51 to 56 now.
- Crowds have not moved: 740 at 121 ms in both, our Luau about 40 of it; the rest is the engine's drawing and physics.
- **A regression of this night's own, fixed in Game 8**: pieces built ahead one a frame INTO the world cost the engine about 40 ms a frame each time (it
  rebuilds the whole Model a jointed part joins): `run/rest` pods 60 to 134, stall 54 to 103. `motorParts` now builds them out of the world and puts them in
  a hundred at a time. Read `run/rest` first in `phone-r3-game`.
- The guns' long freezes of `phone-r2-game` (Dice Cup 1,243 ms, Glock 545, Dragunov 519) did not come back in `phone-r2-guns` (134, 119, 193): other apps on
  the phone (a screen-time tracker took 78% of a core). Never close them: one is an alarm clock. Repeat a case before fixing a freeze with no label of ours.
- Fixed in Lobby 6: the theatre ran behind the eight screens that do not blur the lobby (it asks `RangeController.IsCovered` too), the lab's bag a card a turn
  (480 to 90 ms), the welcome back card in parts (394 to 245), the locker's colours, adjust and emotes pages in parts (range 313 to 197).
- Fixed in Game 8: the dice's six relics made one at a time, a weapon's floor, bricks and boxes built ahead (`builtAhead`; the bench warms a gun as a
  run's ladder does, so its first shots are a player's).
- AFK 3 is published to test (radius 1024, the Lobby's code and assets), not measured yet. It was opened in a Studio with no window (`Vinegar --headless`,
  then `open_place`), which leaves the user's two alone.
- `run_bench.sh`: commas between the words (it refuses spaces) and 60 letters at most.
- Left: opens of Classes (608), Weapons (498), Admin's pages (603, only for admins), the lobby tutorial (707), none with a label of ours in the long frame.

Round 3 (from 08:13): `phone-r3-game` (Game 8), `phone-r3-rest-a/b`, `phone-r3-afk` (AFK 3), `phone-r4-game` (Game 9), `phone-r5-redq` (Game 10, --catch).
- The rest alone is faster than round 1 at every moment (dice 85 to 71, ability 82 to 57, sent back 111 to 78). After a boss it read slower only because the
  bench's home was wherever the pod landed: since Game 9 it is the map's SpawnLocation. **Compare Game runs from `phone-r4-game` on only with each other.**
- AFK: 25 cases, no error, no cap, 42 ms against the Lobby's 55 on the same phases.
- The red Queen's haul 392 to 100 ms: every parked piece waited on ONE point, and leaving it costs the physics step by how many share it. Each now has a
  spot of its own (`motorParts.nextSpot`), and her net's threads come under it over the 0.36 s before they are drawn (`redQueenHaul.bringNet`).
- Her ending (568 to 987 ms) and escape: a story scene cast a ray for each of its floor's 651 cells as it began, and walked every object in the world for its
  emitters. Cells ask as they lift (`Floor.hasFloor`), the sweep uses `QueryDescendants`. Game 11, to be read in `phone-r5-game`.
- The first screen opened after joining fought the shut screens still being built behind it: they wait while one is up (`Kept.Hold`, Lobby 8). Weapons
  at rest 167 to 61 ms, Classes' open 244 to 129; the price is one 280 to 370 ms frame at the first visit of each of Classes' tabs.
- Dead ends, measured: parked pools cost no draw calls; a show room goes in and out in 0.6 ms; `ScreenGui.Enabled` is free; the 18 ms writes seen in Studio
  between cases are the bench's own result.
- Not looked for further: Weapons' first open (756 ms, the phone short of memory in it), the crowds' engine cost.

Round 4 (2026-12-25, from 10:32; from 11:00 on the fight and the maps, as the user asked): `phone-r6-dig` (Game 12), `phone-r7-parts` and `phone-r7-digmass`
(Game 13), `phone-r8-cave` (Game 17).
- The Fossil Dig, version 4 to 12, same 259 phases: p99 122 to 89 ms, frames over 250 ms 32 to 20, the mean 45 to 48.
- New cases: `mass/<Enemy>` (150 of one kind), `part/<part>` (740 held still, a part of the picture taken out: `Bench/Parts.luau`), `crowd/as a wave`.
- **`horde` is no wave**: it brings as many of every kind. In a wave most of the cave's creatures are capped (`MostAlive`: Nest Walker 2, Rock Worm 4,
  Web Spinner and Crystal Eye 5), Egg Sac and Spiderling never come (weight 0): Infested Miners and Skull Crawlers are the crowd. Judge by `crowd/as a wave`.
- The map costs next to nothing on a PC (all 2,900 of the cave's pieces hidden: no change outside the noise); on the phone `part/` drifts up to 45 ms
  between two looks at the same fight, so it says nothing there.
- The cave drew 605 things with nobody about, the dig 35: the climbing shine of its 37 crystals (High graphics only), a Texture a surface. Those facing
  away and those past SHINE_SEEN are put out (`meteorPieces.stepShine`): 608 to 346 from one spot, under 1 ms of the frame.
- A rig over the 4 a type kept with a Highlight is made a plain one instead of destroyed and cloned again (`Swap.TakeFlash`): through `crowd/740`, 284
  destroyed to 155, 866 built to 776.
- **A PC reading is worth nothing alone**: other sessions' jobs (load 14 to 16) made the same crowd 23 ms, then 13.
- Dead end: the interface writes 0.2 properties a frame with a crowd standing and 7.6 firing; its ~10 to 16 ms on the phone are the engine drawing it.

- **Game 14 never set up a match** (sky alone, 20 minutes): saved in the same second as another session rebuilt the network files. Before a save, nothing
  under `src` changed in the last minute and the network files in Studio are the disk's.
- The admin panel shuts by itself on the phone a moment after its search box brings the keyboard up (seen filmed on Game 15; cause not found).
- `run_bench.sh` presses nothing any more: it joins by a link that carries the words (`BenchService.OnDataLoaded`, the test experience alone). A start that
  fails says "Error: NOT STARTED" in the run's log.

- `phone-r8-cave` (Game 17) against `phone-r5-game`, 32 same phases: mean 78 to 81 ms, p99 148 to 144. **No fair match**: skin 41.4 degrees and thermal status 3
  against 36.4 and 1. `run_bench.sh` now waits for the phone to cool (battery 35.0 or less, status 1 or less, 15 minutes at most). As a wave makes it, 391
  alive: 87 ms standing, 101 firing.
- Burst Tick again, not first in its run: 76 ms a frame for 150 (115 before was the run's first case).
- Save with `python3 tools/phone/ready.py` (it compares every script in Studio with the disk's, and refuses), then `publish_test.py`.
- Game 18: a label for each creature kind (`Creature.<Kind>`), Web Spinners past 95 studs laid one frame in two, a Nest Walker's egg names not put together
  each frame. `phone-r9-cave` measures it, cooled.
- `creatures_worm.luau` run beside others at once may say a file is missing or lose a check; alone it holds 55 of 55.

**For the user in the morning**
- The TEST experience's avatar type is R15; the live one's is R6. The code works round it. To make them the same for good: Studio on a test place, Avatar
  Settings, R6 Only. Your click.
- Question: the names over the stall's pads wave all the time (about 10 ms a frame on the A13 while all are in view). Still on the lowest graphics? Nothing
  changed there; only words off the screen rest.
- The TEST experience has EditableImage switched off, so painted looks are neither drawn nor measured there: Creator Hub, KILL ALL MONSTERS TEST,
  Settings, Security, "Allow Mesh / Image APIs". Your click.
- **The cap is 600 alive since 12:45 PM on 2026-12-25** (the user's; 740 before): `crowd/740` is now `crowd/600`, so no case matches it by name; compare per body or against `crowd/as a wave`. `MainConfig.json` says 600 too, not uploaded (the code's cap clamps the old 740).
- One lighter model an enemy, used at every distance (no far copy: the user's), is being done **in another session**: do not touch the enemies' models here.
- `phone-r9-cave` (Game 18, 740): started cooled at 32.5 but the phone's skin was at 41 through all of it (r5: 36): the same 32 phases 78 -> 95 ms, physics slower alike. The heat, no verdict on the fixes. `crowd/as a wave` 114 standing (508 stood).
- Map (12:55 PM): the webs are 31,700 triangles, `Silk/Corners` 9,418 of them one mesh 244 studs wide, never culled: **the user splits the webs and makes the lighter models themselves**. Blocks sealed in rock taken out (`tools/maps/sealed.py`): 33 and 188.
- Holes (1:20 PM, the user's ask): each was 1,300 to 1,900 triangles and 29 to 54 parts for the whole run. Now put away whole 10 s after closing, once off the screen (VFX.md 123). In Studio, not in test Game 19.
- `phone-r10-cave` (Game 19, cap 600) against `phone-r9-cave` (Game 18, cap 740), both at 40.3 to 41.5 skin: full crowd standing 159 -> 132 ms, running 179 -> 157, firing 185 -> 164, nuke 121 -> 107; the same 28 phases that keep their count 84 -> 77, p99 147 -> 134. `crowd/255` firing alone moved 147 -> 97 with nothing changed for it: one case swings that much between runs. `crowd/as a wave` stood 508 against 293: no match, its count must be fixed.
- Holes checked in Studio (1:25 PM, Spider Cave, the real module): each stays while looked at, goes in the frame after (0.3 to 0.6 ms), the rock back part for part; the arrival pod's roof hole went by itself. Next test version: with the webs session's Silk (their `mapSilk`), once saved, after `phone-r10-dig`.
- `phone-r10-dig` (Game 19, cap 600, skin 40.5) against `phone-r6-dig` (Game 12, cap 740, skin 37): 60 to 255 bodies no better, full crowd standing 148 -> 133, firing 180 -> 175; `wave/20` fight 62 -> 59, where the cave's is 81. `horde` brings the cave's kinds on the dig too. `crowd/as a wave` 49 standing, 55 firing (257 left).
- Game 20 (1:40 PM): the holes put away, `crowd/as a wave` looked round first and counted before the firing. `phone-r11-cave` runs on it. The webs session's Silk waits for the user's look: not in it.
- For Game 21: `EnemiesController`'s parts have labels of their own in the bench (`Enemies.rigs` the building, `Enemies.swaps`, `EnemiesRender` the moving, `Enemies.blends`, `Enemies.legs`): it is our dearest code (11 to 18 ms in a full crowd) and which part is not known since the rigs stopped being destroyed.
- `phone-r11-cave` (Game 20, skin 40.3) against `phone-r10-cave` (Game 19, 41.0): the same 34 phases 86 -> 82 ms, p99 145 -> 144; full crowd 132 -> 140 standing, 164 -> 169 firing; `wave/20` 82 -> 89. Within what one build moves between runs. `crowd/as a wave` now stands 534 (counted before the firing): 69 standing, 93 firing.
- Game 21: only the new labels, so `phone-r12-cave` against r11 is also what the same game moves by between two runs.
- For Game 22: the webs session's Silk (approved by the user, by that session's word): 31,708 -> 8,162 triangles solid, 1,394 as pictures, which is all a phone draws (`mapSilk`). **Below High the roof's cobwebs were already taken out** (`trimSilk`, now gone), so the phone never paid for `Corners`' 9,418: its gain is the big webs alone. Watch the overdraw (alpha-blended sheets): `part/map Silk`.
- Moving webs: verdict given (draught and big blasts, High only, no shots; about 0.1 ms, reckoned, not measured). To be measured before it goes in.
- **What the same game moves by**: `phone-r12-cave` (Game 21, only labels) against r11 (Game 20), both 39 to 41 skin: 35 phases 81.9 -> 84.5 ms; one phase by 6% in the middle, 21% at the 90th, 57% at worst. A change is judged by the mean of all phases over two runs, or by its own label, never by one phase.
- `EnemiesController` in `crowd/as a wave` (549 bodies): 11.4 ms standing, 12.9 firing: `EnemiesRender` 6.7 / 6.5, `Enemies.rigs` 1.2 / 1.4 (8.1 while they come into view), `Enemies.swaps` 1.2 / 2.0, blends 0.8. `WeaponController` firing 10.0.
- Game 22 (1:58 PM): the lighter webs. `phone-r13-cave` runs on it.
- Looked into and left alone (2:10 PM): `EnemiesRender` (jecs' `World:set` is 0.05 us a body on the PC, `Bone.Transform` 0.2, the engine's), `Enemies.rigs` (its refill's 1.6% of a frame), `Weapon.findAim` (one pass over the drawn bodies), the chain of `Index ==` in Blink's client (the crowd's events are 33rd to 45th in it).
- **The server's messages are the dearest of ours not seen before**: under `Script_Network` in the dump of 740 standing (2026-12-25_061441, an old build), about 23 ms a frame of 144, listeners included. For Game 23: `blink/postprocess.py` times each event in a benchmark as `Net.<Event>`.
- The webs stay still in the game (the user's, by the webs session): no movement to measure.
- `phone-r13-cave` (Game 22, the lighter webs, skin 40.2) against r11 and r12 (Games 20 and 21, skin 40.3 and 40.7): the same phases 81.9 / 84.5 -> 76.3 ms, p99 146 / 186 -> 142, GPU 50 / 54 -> 48, triangles 187k / 202k -> 179k, draws 345 / 342 -> 322. No overdraw seen: the GPU is lower in the open of `wave/45` too (17 -> 16, 19k -> 15k triangles). About 7 to 10%, past the 3% the mean moves by itself; r14 is the second run with them.
- Game 23 (2:15 PM): `Net.<Event>` labels. `phone-r14-cave` runs on it.
- `phone-r14-cave` (Game 23, skin 40.2): the same phases 77.9 ms (Games 20, 21, 22: 81.9, 84.5, 76.3), so the webs' gain stands: about 7%. **The server's messages are cheap**: `Net.*` 1 to 2 ms in `crowd/as a wave`, 1 in `wave/20`, 11 firing into the full crowd (`Acted` 5.4), and a nuke's one frame (`KilledMultiple` 49 to 64, `Coins` 13 to 20). The 23 ms read off the old dump was wrong: `Script_Network` there is every thread first run by a listener, whatever it did after. `phone-r15-dump` (`crowd/as`, `wave/20`, `--dumps`) says what a frame of Game 23 is made of.
- `phone-r15-dump` (Game 23, `crowd/as a wave`): standing 105 ms a frame, 28 of it the main thread waiting on the GPU (`queuePresent`); firing 109, the main thread itself. Beside the GPU: **`FastCluster::updateGeometry` 1.1 to 1.4 a frame, 7.7 ms, standing too: not found yet what rebuilds one every frame**; the UI's drawing and layout about 16; `Enemies.swaps` 3.6.
- `Swap` (for Game 24): bodies playing clips were queued and tried 16 a frame for nothing, and after a turn round only 30 of 150 bodies in view wore a Highlight: off the screen they gave theirs up, and coming back their clips started before they could take one. Now one off the screen keeps it while slots are spare (`SHOWN_SPARE`), and one coming into view takes it before its clips. Studio, `crowd/as` in the cave: 24 to 35 of 130 to 160 drawn -> 91 to 105 of 124 to 138. Whether 70 more Highlights cost the phone: `phone-r16-cave`.
- `phone-r16-cave` (Game 24, skin 40.5): the same phases 76.3 / 77.9 (Games 22, 23) -> 75.3 ms, `EnemiesController` 7.9 / 7.6 -> 6.3, `Enemies.swaps` 0.7 / 0.8 -> 0.2. `crowd/as a wave` 105 and 118 ms with 503k triangles in view against 341k to 414k: the view, or the Highlights. `phone-r17-hla` to `hlc` ask it with the crowd frozen (`part/highlights`).
- The interface (the user's question, 2:35 PM): in a fight 226 UIStroke, 217 UICorner, 148 UIGradient, about 100 texts and 60 pictures shown, `Process GuiEffect` 440 to 464 a frame, all of it gone over by the engine every frame: about 15 to 17 ms on the main thread, 5 to 7 of layout beside. By panel: HudLive 253 pieces, Hud 226, HudAbilities 127, Topbar 117, HudUltimate 89, HudGold 89. REVIVE's word being laid out again was the bench's player really down, before the case: no waste. **Asked: may one panel's plates be baked into one picture, as a trial.**
- **The interface's panels are baked already** (`UI/Baked`, UI.md "Baked faces"; the user said so, the count above took in pieces that draw nothing). Still live in a fight, for a colour that is a source (`Components.Card`'s `fields()` gives nil) or a part never baked: an ability's card (14 pieces), the ultimate's (14), AUTO SKIP (12), the top bar's three buttons (12 each), NUKE ALL (10), two tags (7 each), the health and weapon cards' edges (5 each), the packs' prices. About 120 pieces; the brackets (some 50 strokes) are live on purpose. To do: a baked picture for each state such a card can be in, swapped as a slab's `Kind` is; before and after pictures to the user first.
- The flash models (`phone-r17-hla` to `hlc`, the crowd frozen, off and on): 55 ms with, 55 without; GPU 53 and 50. They stay.
- For Game 25: the top bar's buttons baked (`Panel`'s `LitStroke`, two pictures), SQUAD without its corner brackets (the user's). Next to bake: the ability's and the ultimate's cards, AUTO SKIP, NUKE ALL, tags.
- Also for Game 25 (in Studio, unpublished): the ability, ultimate, health and weapon cards, AUTO SKIP, the view button, NUKE ALL, the charge, price and boss tags are baked (UI.md "Baked faces"); SQUAD's right padding 16 -> 14. Measure `crowd/as a wave` against r14 and r16 once published.
- **Game 25** (3 PM; `phone-r18-cave`, `phone-r19-cave`): the same 35 phases 79.1 and 77.9 ms (Games 23, 24: 77.9, 75.3), noise. `phone-r20-dump` against `r15-dump`: drawing the interface (`fillGuiVertices` + `Pass2d` + `UI`) 14.6 -> 12.6 ms in the mean of 5 dumps (shooting 16.9 -> 12.3, turning 11.7 -> 12.1), its effects 440-464 -> 367-403 a frame. **The FastCluster rebuilds went with Game 24's swap fix**: standing 8.0 -> 2.9 ms a frame (1.1 -> 0.3 a frame), shooting 8.0 -> 4.3, `wave/20` fight 1.2 -> 0.2; still 8 while the camera turns.
- Looked into and cleared: `Script_NetworkMeta` 570 ms in a dump is the bench's own thread (an order from the server starts it); the avatar's joints written every frame (`wave/20` writes as many and rebuilds a third); `UpgradePickController` 226 and 784 ms in one frame (on the PC everything it steps is under 2 ms: the phone held up, not the code).
- For Game 26: no corner brackets on the Gold counter, the wave plate and the boss's bar (the user's yes, for looks).
- **The freeze about 2 minutes after a launch is Roblox's own** (Games 26, 27): `Dynamic Flag Reloader`, 200 to 236 ms inside `ExclusiveTasks`, which holds every other job. `phone-r25-when`, `r26-when`: `wave/45` froze 23.5 and 24.1 s in, whichever wave stood at that second; `r29-mark1`: recorded at 124.8 s after launch (`mp/2026-12-25_160346-mark-at116`), none in 236 to 252 s. Also in `mp/2026-12-25_154205` (crowd/600 run, 201 of 341 ms) and the Red Queen's intro. Nothing of ours to fix; leave its frame out when judging a phase's longest.
- In the same recording: a 366 ms frame of `AssetCacheRead` (the phone's disk), a 158 ms one of `Id_Opaque` 105 ms (something drawn for the first time). `wave/20 open` as the first case after a join: 357 `MeshJob` in one frame, 211 ms (`fitIntoMeshesBudget`): the place still coming in.
- **Tried and taken out: a nuke's deaths held to 16 ms a frame** (`phone-r28-nuke`, Game 27): the longest frame the same (254, 261 ms against 167 to 298), the mean 176 and 150 ms against 81 to 117 (the whole run was slower too). The deaths are a quarter of that frame at most.
- `bench.py phone --catch` now records a phase through, one recording after another, and a FREEZE line says how far into its phase it came. The phone's profiler answered only every other launch.
- Next: the layout passes (3 a frame, 7 to 9 in the slow frames of `crowd/600`: `UpdateUILayouts` under PreRender); what else is in the nuke's frame; the freezes of 200 to 300 ms in the 600 crowd that are neither.
- **The layout passes are what moves, not waste** (Studio, `crowd/600`): 4.5 to 5.4 layers written a tenth of a second (the numbers, Gold, NUKE ALL's pulse, the hit's vignette, the pad's sign), one pass each; HudSquad is written while shut but its layer is off; the numbers' text caps go with sizes that change anyway (all text shaping is 0.5 ms a frame).
- **The lighter enemy models** (another session's; Models.md 141) are in test versions 26 to 28 (26 and 27 all but the last `SkullCrawler`), the old ones in 25 and before (read out of the published files). PC, `flash/swap 600` in one build with the old meshes put in `Models.Bench` for the playtest: triangles in view 371k -> 263k (tomb), 423k -> 272k (cave), GPU ~1.6 ms both. Phone, `crowd/600` in the cave, versions 23-25 against 26-27: GPU standing 71 -> 62 ms, closing in 74 -> 59, running 71 -> 64, firing 88 -> 81; triangles 27 to 40% fewer. Whole frames NOT comparable: see the next line.
- **A crowd as the first case after a join is no match for one later in a run**: `r28-nuke` had `WarmAssetsStage` at 8 ms a frame and the Heartbeat at 8 to 16 ms (2 in `r14`, `r16`, `r18`, `r19`). Its nuke comparison (the death budget taken out) was unfair for `crowd/255`; `crowd/600` came second and its longest frame was no better.
- To run on the phone: `r31-cave`, `r32-dig`, `r33-cave` with `crowd/,wave/`, the list of `r18`, `r19` and `r10-dig`.
- **Emotes**: the bench plays every record of `Data/Emotes` by itself (`emote/`, wheel, both of a pair, a dap at each luck). Measured on the phone in Games 3 and 5 and Lobbies 3, 5: the first six only. Aura, Copy Me, Copy Them, Floss and Huss came after: `phone-r34-emotes` (Game 28) is their first. Rock Paper Scissors held the phone 416 to 762 ms (Game 3) and 200 to 429 (Game 5). Not in the bench: joining a dance, several dancing at once, one played in a crowd.
- `phone-r31-cave` (Game 28, new models) against `r14`, `r16`, `r18`, `r19` (Games 23 to 25), without `crowd/60` (first after the join): GPU 51.6 -> 45.5 ms, frame 79 -> 80; without `crowd/600` too (812 draws against 427 to 607: more in view), GPU 47 -> 37, frame 71 -> 66.
- `phone-r32-dig` (Game 28) against `r10-dig` (Game 19), without `crowd/60`: GPU 49.6 -> 41.8 ms, frame 76.8 -> 75.4. `crowd/600` 133 -> 121 standing, 176 -> 158 firing, 120 -> 106 closing in; the waves 5 and 45 and first person 4 to 18 ms slower, one run each. `crowd/as a wave` is no match: 257 stood against 600.
- **Never add the labels up**: `EnemiesController` holds `EnemiesRender` and every `Enemies.*`, `CreaturesController` every `Creature.*`. `crowd/600` standing: about 75 ms of scripts in the cave, 50 on the dig (not 111 and 74). `CreaturesController` is 17 to 23 ms there and 0.6 to 5 in `crowd/as a wave`: that crowd's many cave kinds, not a real wave's.
- **`phone-r33-cave` (Game 28 again) says the same: the new models take the GPU from 51.6 to 44.1 ms (29 phases without `crowd/60`, 4 runs before, 2 after), the frame does not follow (79.3 -> 82.0)**: `crowd/as a wave` standing 93 -> 79 and firing 100 -> 95, `crowd/255` running 111 -> 93 and firing 127 -> 115, `wave/20` fight 75 -> 69; `crowd/600` slower in both runs (standing 114 -> 145) with 30% more draws in view; `wave/5` 52 -> 56.
- `wave/5` drew 250 against 142 to 187 in nine runs before: not the place (version 25's map has the same pieces as 28's, its scripts differ in emotes, names and the brackets) but what the crowd before it left behind. `phone-r29-mark1` (Game 27, no crowd before it) drew 136. A wave measured for itself goes first or alone.
- Next: `EnemiesController` (18 to 30 ms in the full crowd, 10 in a real wave's) and `WeaponController` while firing (11 to 13).
- **Found in the phone's log after `r33-cave`: the Cave Scorpion's six new clips (Walk, Idle, Death, Pounce, Spawn, Attack) and the new emotes' sounds were refused in the test universe**, asked for again over 1,100 times in one run. So in `r31` to `r33` it stood without a clip: frame times there are to be taken again (`phone-r36-cave`). `tools/grant_test.py` granted all 4,551 (5:07 PM). After any new clip or sound: run it before the publish. The live universe was not looked at.
- `phone-r35-emotes` (Game 28, sounds granted, no error): 26 to 33 ms a frame; longest Rock Paper Scissors 257 ms (762 in Game 3), Floss 272, Super 224 and Mega 177 on their first time only. **From `emote/Floss` on every frame is ~12 ms longer (28 to 42 ms), the empty arena's too**: `UiClock` 0 to 1.4 ms with it, its first sign in Aura's second time, as `UpgradePickController` wakes. The cause is not known.
- `phone-r37-ult` (Game 29, new case `hud/ultimate waiting`): NOT the ultimate. Its waiting card costs 2 to 4 ms (P50 31.0 with it off, 33.3 with it on), and `UiClock` is not in the frame there. The first two phases still had the join's warm-up in them. `phone-r38-clock` records the emotes again with a dump a phase: the dump names each gesture (`UiClock <script>:<line>`).
- **`phone-r36-cave` (Game 29: the new models with the scorpion's clips, and what other sessions saved by then; no error in the log)** against the four runs before the models, without `crowd/60`: frame 79.3 -> 75.4 ms, GPU 51.6 -> 42.7, CPU 48.5 -> 44.9; without `crowd/600` too 70.8 -> 61.7, GPU 47.0 -> 34.1. `crowd/as a wave` 93 -> 74 standing, 100 -> 82 firing; `crowd/255` 111 -> 82 running, 127 -> 91 firing. One run: `r33` (Game 28) was 73.4 where this is 61.7.
- **`crowd/600` is slower in all three runs with the new models** (closing in 109 -> 118 to 128 mean, standing 114 -> 132 to 145) and draws more each time: 522 -> 680 (mean of two) -> 757 standing, while `crowd/as a wave` draws as before (652, 636, 633). That is the view, not the models (next line).
- **`crowd/600` is read against the objects in view, never run against run** (the models session's finding, checked): the means of its phases ran 646 to 756 objects in `r10` to `r13`, 337 to 563 in `r14` to `r19`, 558 to 775 with the new models. Fitted (40 phases old, 15 new): at 550 objects GPU 79 -> 61 ms, frame 126 -> 124; at 750 GPU 99 -> 81, frame 154 -> 147. To do: the same places for its bodies each run.
- **`PhysicsStepTime` is the whole Simulation stage, our PreSimulation scripts in it** (`EnemiesController`): in `mp/2026-12-25_154154` 17.6 ms a frame, of which physics 8.0 (its 16 world steps 4.5, the Humanoid 0.8).
- **The 12 ms from `emote/Floss` on was the boss way's strip** (`phone-r38-clock`: `UpdateUILayouts` 0.7 -> 7.9 ms, a gesture `UiClock ?:0` 1.2 ms). The way fills with time while the bench holds the spawns, and full it charged until its boss came: `updateWay` kept `state.Now` running for good, though all of it stands still after `BOSS_ARRIVE_SECONDS`. In a match it lasted as long as an event held the boss. Game 30 lets the clock go once it has charged; `phone-r39-still` measures it. **Every idle and late case of a long run before Game 30 has it in.**
- `UiClock ?:0` in a dump = a clock made at the top of its module (`state.Now` of a controller).
- **`phone-r39-still`: Game 30's fix did nothing (idle 42 to 45 ms as before): the strip was never full.** `phone-r40-caps` (a pair of screenshots a phase) shows the way empty in Huss, starting to fill as Floss begins and creeping from there: `GetWayShare` adds time after `WAY_GRACE_SECONDS` (330), over 120 s. Each step of it counts as kills: `Surge` swells the whole strip by up to 1.2% (its lettering shaped again: ~50 `Typesetter::shape` a frame) and the fill kept `state.Now` running. The lines above that blame the full strip are wrong. Every kill of a fight does the same.
- **Fixed in Game 31** (the user's yes for the look): the clock runs only for a segment struck and the charge, and kills no longer scale the strip (its portrait and head still answer). `phone-r41-strip` against `r35`, `r38`, `r39`: the empty arena late in a run 41 to 45 -> 30 ms, looking round 43 to 45 -> 35, Floss 42 to 45 -> 32, `UiClock` 1.4 -> 0.2. The cases before the way fills are as they were. What it gives a fight: `phone-r42-cave`.
- **A scale over a piece with lettering is never tied to something that fires per kill**: every step shapes all its words again.
- **`phone-r42-cave` (Game 31): 69.0 ms on the 20 phases it shares with `r1-cave` (Game 3: 67.5), where `r36` had 59.3: a run's luck.** All 14 cave runs of today fitted at the same view (phase + log of the objects drawn, crowds under 600 and waves): against the first run the frame is +1% with the new models (90%: -3 to +7), the GPU -15% (-17 to -12), the render CPU -9% (-11 to -5). **The frame in a fight has not moved today**; what has is the GPU, the freezes and the idle (39 -> 30 ms).
- From Game 32 `horde` brings the same bodies on the same floors every time (`HORDE_SEED`): its crowds are compared from there on, not with the runs before.
- **Two runs of the same crowd** (`phone-r43-same`, `r44-same`, Game 32): 106 and 111 ms in the mean of 14 phases, single phases up to 35% apart (`crowd/255 run` 101 and 136). A gain under ~5% in the mean, or shown by one phase, is not one.
- **What a full crowd's frame waits for is one thread** (`mp/2026-12-25_182803`, 600 standing, 100 ms): the data model's 77 ms (PreRender 30, Simulation 27, network 11, the rest), the drawing's 50 beside it. In it: physics 9 to 12 (its 16 world steps 4 to 5), 13 to 18 raycasts a frame 2 to 4 (4.1 in `wave/20`), `EnemiesController` 9 to 10 (4 in `wave/20`), `CreaturesController` 6 to 12 (3), the layout 2.6 to 7.
- `Script_TopbarPlus`, ~20 calls and 2.5 ms a frame: not the top bar. Network handlers run on a thread its Signal made; the label is the thread's.
- Next: who casts those rays (`RaycastBroadphase` under PreRender) and which of them can be fewer.
- **Physics looked into (the user's question)**: every enemy template part is anchored with collide, touch and query off; in a full crowd the one loose assembly is the player (8 parts and what they wear), and the ~700 to 1,100 jointed effect pieces (`motorParts`) have all three off too. What is left is the engine's 16 steps for that one body (4 to 5 ms) and the moving of the jointed pieces (`applyJointTransforms` 2.4 in a wave, 4 to 6 in `horde`).
- **Two tries, neither a gain** (same crowd, `r43`, `r44` before: 106, 111 ms): CanTouch off on the map's 1,270 parts (`arenaMap`, Game 33, `r45`: 124), then `PhysicsSteppingMethod` Adaptive with it (Game 34, `r46`: 119). The two were 10% slower in the mean with more in view (`crowd/600` standing 507, 428 objects before, 686, 495 after), so no slowdown is shown either. The touches stay off (nothing listens for them; the user's wish; the lobby's too, `tools/maps/no_touch.py`); Adaptive was on all along: `Default` resolves to it (Roblox's enum docs; the phone's dumps name `newStepContacts - Adaptive`), so `r46` compared the same thing twice.
- `horde`'s fixed places do not make two runs alike yet: what is in view still differs by up to a half.
- 2026-12-25 19:00: the user said yes to ONE live publish (Lobby, Game, AFK, settings). The key was refused for the live places while they are open in Studio, so the user publishes from Studio; the settings are up. Test copies: Lobby 9, Game 35, AFK 5, all of the same code. CanTouch off in the Lobby (782) and AFK (297) maps.
- **Live since 2026-12-25 19:05, published by the user from Studio**: Game 3418, Lobby 3524, AFK 644 (`GET assets/v1/assets/<place>/versions` marks the live one `published: true`). The one live publish is used up: the next needs a new yes.
- **Players' reports, 2026-12-25 evening.** An empty Shop or Index that would not shut: live Lobby 3439's `UiClock` stopped for good at one gesture's error (the Lich's card); both fixed before Lobby 3524. The tutorial's opening on bare bodies: not fixed in Game 3418. Now `bravoSquad.Warm` starts at `Tutorial.Coming` and the loading screen stays up until the kit and guns are painted (`bravoSquad.IsDrawn`, `SQUAD_HOLD` 20 s at most): their images are fetched as pictures first (`GetAssetFetchStatus` stays None for a SurfaceAppearance's own), then drawn once. `warmAssets.Set` gave its pictures as bare ids, which PreloadAsync fails: on ImageLabels now (the stall's and the daps' too). Seen in Studio in order, never on a slow connection; **not live, needs a yes**.
- **The sound step (`stepInstances`, under `Sound`) is on the thread a fight's frame waits for: 0.05 ms idle, 2 to 20 ms in a fight on the phone** (round 7 to 16's notes in `performance/phone` had it at 3 to 6). It follows sounds being LOADED: dumps of `crowd/740` with `WarmAssetsHear` off 0.1 to 1.6 ms, guns fired 0.2 to 0.6; with it on 4 to 8. Logged (Game 38): 1,650 sounds asked for, up to 300 come in every 10 s, 30 to 200 are held: the phone lets go of nearly all at once, and each countdown asked again.
- Tries, `crowd/255` and `wave/20`, mean of 8 phases: as it was 103.6, 104.9 (`r47`, `r49`); no fetching at all past 25 s 93.4 (`r48`); banks slowed by the round's state 102.8 (`r51`); all but the hands' slowed by the same 98 to 122 (`r52`, `r53`). **The last two never took hold: the bench holds the round in its countdown**, so by the round's state no fight was on. From Game 43 it goes by monsters about (`EnemiesController.Count`).
- `r50`, and `r53`'s first try, were no crash (`dumpsys activity exit-info`: every exit is our force-stop): the phone's MicroProfiler hung up once and `mp.fetch` ended the reader. It asks three times now, and a lost dump no longer ends a run.
- **Two runs of one crowd cannot show a gain under a third** (`r54`, `r55`: the same code 123.5 and 93.2 ms). From Game 44 the bench has **`turns/`**: one fight, one thing turned off and on in it (with, without, without, with, twice over), read by `python3 tools/bench/turns.py <label> ...`. What is claimed from here on is shown by it.
- **Fetching sounds in a fight cost 15 ms a frame** (`turns/`, 255 bodies, fired at): paused against running 92.5 / 76.8 and 103.5 / 89.1 (`r56`, `r57`), slower with it in all 8 pairs. The crowd's voices: no difference (-3.9 +- 3.7, +3.8 +- 4.9). The UI: not settled (-0.1 +- 10.0, +16.4 +- 8.3).
- **Fixed** (`warmAssets`, HEAR.FIGHT_GAP_SECONDS; Low tier): while monsters are about (`EnemiesController.Count`) only the hands' (guns, classes, tricks) and what is asked for by name (`Next`) come at full pace, the rest one a second; `Refresh(true)` (a countdown's) asks nothing of a client that kept under half of what it was given. **The fix turned off and on in one fight** (`r60`, `r61`): 85.3 against 104.7, 95.7 against 106.4: -15 ms (95%: -27 to -3), better in 6 of 8 pairs. Pausing what is left changes +12.2 +- 9.1 (one pair) and +0.7 +- 1.1. Not heard by anybody yet: a cue's first play in a new player's first fight may be late.
- It failed twice first: by the round's state (the bench holds the round), then because a story scene's `storyScene.Refresh` calls `Next` every few seconds and each opened the gate for everything.
- **Nothing that is only drawn shows in a fight's frame** (`turns/`, Game 47, `r62` and `r63`, 8 pairs each, 95%): the UI's ScreenGuis off -0.3 ms (-12 to +11), shadows -6.2 (-18 to +6), lights +0.2 (-7 to +8), particles -7.7 (-18 to +3), Highlights -0.3 (-10 to +10), the whole map -0.7 (-14 to +13); a plus is what it costs. No look is worth giving up for a phone's fight: what it waits for is the script thread. (A gain under ~10 ms does not show in 8 pairs.)
- Next: the same for the scripts, by label (`frameLabel`): CreaturesController (3 ms in a wave, 12 in `horde`), EnemiesController, TelegraphController, the network's handlers.
- **A dump is the frames AFTER it is asked for** (30 frames are 4 s of a phone's crowd), and each was asked for while the one before was still coming: every `crowd/*` dump up to 2026-12-25 21:52 is of a later phase than its name says (`fire` is the nuke's or after). Now asked 0.3 s into a phase, by a thread, 18 frames (`DUMP_FRAMES`); one that cannot be in time is left out.
- Scripts by phase (`r55`, `Labels`): `WeaponController` 2 to 3 ms standing, **10 firing**; `CreaturesController` 9 / 18; `EnemiesController` 8 / 14 to 20. A shot (`r64`): `Weapon.shoot` 3.3 (cast 0.9, gather 0.7, muzzle 0.9), `findAim` 2.3, `effects` 1.3, `pickPoint` 0.8: no one step stands out.
- Rays, firing: 36 a frame, 9.5 ms, ~0.26 each, over a dozen users (the engine's pointer 1.5, `EnemiesController` 1.1, `Creature.RockWorm` 1.0, `TelegraphController` 0.9).
- **`stepInstances` was still 13 ms firing, with the fetching held back**: 60 to 190 Sounds made every 6 s in a crowd of 250 (counted in Studio), the Focus ones all fresh clones (`NestWalker_Hatch`, `WebSpinner_Cast` / `ThreadSnap`, the blows of `TelegraphController`, the map crystals' burst), as the Crowd's were before `performance/phone` round 7. `SoundsCore`'s kept voices are now for these too (`isKept`; 6 a clip on Focus); `turns/moments on kept voices` proves it or not (`r65`, `r66`).
- **Sound is done with** (Game 49, 50). Moments on kept voices, turned off and on: +4.2 +- 6.4, -2.3 +- 1.7, +1.0 +- 3.1, -4.2 +- 4.0, and `stepInstances` the same with and without (taken out again). Every one-shot in the world silenced: +2.0 +- 5.7, +5.8 +- 5.7. `stepInstances` falls by itself from 15 ms to 0.1 to 2 over a run as `WarmAssetsHear` runs dry: it is the loading, not the playing.
- **The HUD forced a layout** (Game 51): `updateTopbarRoom` read where the top bar stands at every HUD update, 0.2 layouts a frame of 4 ms each in `wave/20`; now once a second (`Tune.TOPBAR_LOOK`) and as the screen changes: 0.87 -> 0 to 0.1 ms.
- **Coins were made as they were short** (Game 52): 8 at a time, 29 and 11 ms of two long frames (`Pool Repoblate`); stocked one a frame to the tier's most (`stockCoins`): none in the five recordings since.
- `wave/20` cave 87 (`r1`) -> 71, 76, 63 (`r69`, `r74` recorded, `r76`), its worst frame 264 -> 117; dig 81 -> 52, 48 (`r70`, `r75`), 3,195 -> 332, 269.
- **The longest freezes of real waves are Roblox's voice chat gathering its statistics** (`ClientVoiceRtcStatsEmitVoiceRtcStatsState`): 272, 203, 48, 42, 38 ms, in 5 of about 22 recordings. `VoiceChatService.EnableDefaultVoice` is on (the engine's own default). `r77`, `r78`: a copy with it off, on the test game alone. **Needs the user's word: whether players keep voice chat.**
- `r77`, `r78`, voice chat off: the statistics ran once all the same (38 ms) and the worst frames were as long (343, 244): **left on**, nothing to ask. The test game has the normal copy again (54).
- `wave/45`'s one long frame of ours (`CameraController` 41 to 46 ms, 1,253 threads) is a boss's scene handing back, under its own black: left.
- **The loop stopped here, 2026-12-25 22:50**: what is left in a wave's long frames is the engine's (voice statistics, meshes unpacked after a join, a cache read of 275 ms), and in its ordinary ones nothing of ours above 5 ms. Open: joining a dance, several dancing at once and an emote in a crowd are not in the bench yet; Lobby and AFK last measured this morning.

## The check before a publish, night of 2026-12-26

- **New cases:** `emote/together/joined` and `/dancing` (copies of the player's own body round them: `EmotesController.ShowDancers`; 3 in a match, 11 in the lobby), `emote/in a crowd` (255 alive), `emote/daps on <boss>` (the real super and mega), `show/brew guide`, `show/how to brew`.
- **A mission's case starts from `wave 3`**: a boss's way fills by time alone (after 5.5 minutes), and that or a boss's rest holds every stage back. `phone-check-dig` measured both missions on an empty map (`StagesCame` 0).
- **`r1-dig` and `r6-dig` never played the tutorial's scenes 2 to 4** (`load` 45 s, scene 1 at 11,000 triangles): no measure of it. Those that did, 2026-12-22 and 23: scene 1 at 51 to 75 ms; with the new loading (`phone-new-tutorial`) 61.
- **Ids written bare in an ability's Core were not granted to the test game** (Bog, Gargoyle, Lich: 42 clips): `tools/grant_test.py` reads them now. In the live game they load.
- Results: Studio, Dig 297 + 61 cases, no error; phone, Dig, Cave (17) and the lobby at version 10 (160), no error of ours. `boss/SpiderQueen` froze 533 and 621 ms once and at most 266 ms when recorded again: none of our labels in it.
- **`start_stop_play` can hang with the mode at Edit** (`bench.py` prints nothing while it does): stop the bench and start again, the second call takes StudioTestService's way. Killing the `timeout` round a bench ends the bench too.

## The next loop (asked by the user 2026-12-26, to start once the other sessions have ended)

"Optimize and playtest the game a lot of times on the phone, fix anything you find." The rules at the top hold, and these:

- **Before round 1:** `ListAgents`; ask every session still open in this project whether it is finished, and wait for the ones that are not. Then every headless check
  (`.claude/rules/checks.md`), Selene, StyLua, compile; the three places saved with Studio the same as the disk; `tools/grant_test.py`; `tools/publish_test.py`.
- **A round:** the phone plays the whole game on the TEST versions (Lobby, both maps, the tutorial, the missions, the bosses, the AFK world), with the errors of its
  log kept from start to end. Read the errors first, then what never opened, then the freezes, then the slowest. Fix, check in Studio, save, publish to TEST, run
  again what changed. A number is claimed only from two runs or from `turns/`: one run differs from the next by up to a third.
- **Playing is more than the benchmark:** each round also a run from the lobby's pad to its end the way a player does it, with pictures read by eye (a thing unpainted,
  cut off, empty, standing still, floating), and one thing nobody has tried: leaving half way, joining late, dying in a scene, buying while something plays.
- **Each round ends with** a short table to the user (before, after), what was fixed, what waits for them, and lines here.
- **It ends** when a whole round finds no error and nothing left worth fixing. Not after a number of rounds.
- **For the user, never decided alone:** how anything looks or sounds, prices and balance, Robux, passes and badges, a feature taken out. Written down; the loop goes on.

**The live game.** Published only when it is BROKEN for players and the fix cannot wait, and only in a loop whose prompt says so. Broken means a player cannot join, start or
finish a run, loses their save or something they bought, is stuck on a screen, or a server stops. Slow, ugly, one piece not drawn, or an error nobody notices is not: that goes to TEST.
Before `tools/publish_live.py --broken "..."`, all of these:
1. The fault is seen to happen in what is live now (`published: true` in the versions list, or its code read), not only in newer work never published.
2. The fix is made, checked in Studio, and played on the phone from the TEST game, with the errors read.
3. Everything else that goes out with it is known: a publish sends all that is saved. With work in it that somebody has not finished or the user has not approved, the fix
   waits for them, unless it can be put on the version that is live now.
4. No session is half way through an edit, and the three saves are the same as the disk. Nothing of the user's is closed to get past "Server is busy": it is written down.
After it: read back, join the live game once on the phone, and tell the user at once what was broken, what went out and the versions before it, to go back to.

**One live publish asked for, 2026-12-26 02:40** ("Can you publish yourself when you're finished?"): of this night's version, once the final round is clean (the cave and the
Dig in Studio, both maps on the phone, the squad start's last fix seen). `tools/publish_live.py --asked "..."`, once; used up by it. Not with a failure open.

**The loop started 2026-12-26 02:50** (the user's prompt; they are asleep). First this night's version goes live, then the rounds. The prompt also lets the three places' Studio
windows be closed and opened. Where it stands:
- [x] Squad start's last fixes in the tree (`~/.cache/katm-squad-start/review-fixes.patch`, from the session that closed); headless checks pass.
- [x] Lobby and AFK saved in step with the tree but for one comment in LoadingScreen.client (test Lobby 15, AFK 7); their Studios are closed.
- [x] Cave in Studio (`v60-cave`, 67 cases), both maps on the phone (`phone-v60-dig`, `phone-v60-cave`, 13 and 13), on Game v60: no error, no stall.
- [x] The stuck player's case with two players in Studio: told of the run at 45 s while loading, lifted onto the results after the wipe. Game saved (3499), test 61.
- [x] On the phone `phone-v61-game`, `phone-v15-lobby` and pictures of the UI (`phone-look-ui`: every baked look moved); the Dig in Studio with the fixes (`final-dig`, waits for the scratch file dig.go).
- [x] **Published live 2026-12-26 03:39: Game 3500, AFK 652, Lobby 3598**, read back identical (the one publish asked for is used up). Refused while the Game place was open in
  Studio: `close_place` first, `open_place` after.
- [x] Joined on the phone: lobby in 16.4 s, a solo Break the Crystals from PLAY to the results, no script error. **Tonight's version is done.**
- **Round 1** starts 03:50 from Game 3500 / Lobby 3598; its "before" is `phone-v15-lobby`, `phone-v60-dig`, `phone-v60-cave`, `phone-v61-game`.
- [x] `phone-v61-game` 5 of 5, `phone-v15-lobby` 97 of 97, no script error. GOOBER's 27 clips were never granted to the test universe (grant_test.py reads Clips.luau now).

**Targets for the rounds, found on the way:**
1. **The seconds after a join to the lobby**: the first case of every lobby run freezes whatever its screen is (SaveNotice at index 0: 3219, 1975, 758 and 2034-3664 ms in the last four
   runs; 54-321 at index 8 on the 25th). Not the screen's. In v15's 2034 ms frame `LobbyController` ran 464 ms and `UiClock` 953 (434-499 and 113-135 in the runs before): ours. The
   3664 ms one has under 2 ms of ours in it: the phone's.
2. Bravo's mission, 799 ms once (`phone-v60-dig`, phase stage; under 3 ms of ours in it); the tutorial's load, 587 ms (`Net.TutorialIntro` 261, `CameraController` 118, `Net.TutorialField` 87).
2b. **The tutorial's stand** (18 s, the first big fight a new player sees): 97-152 ms a frame in every phone run since the 22nd, its neighbours 45; `RenderCPUFrameTime` 60 of it.
3. `event/gold` end, 416 ms once in Studio (`v60-cave`; 17 the night before).
4. Rows still empty while a list scrolls (seen in `phone-look-ui`'s pictures: Level Rewards, the locker's Titles, the index's Potions): built or shown a moment late.
- [x] The UI looked at in 178 pictures of the phone (`phone-look-ui`): every baked look drawn, none missing or swapped.
5. The loading screen into a match is bare (no title, no bar) for about 14 s on the phone, between the lobby's 0% and the Game place's 88%.

**Round 1, fixed so far:**
- The lobby's first seconds: each of the three leaderboards built its 50 rows in one frame (33-35 ms on a PC, three in a row, then the donate screen, 19): rows are built as somebody
  stands on them and the list comes near, a few a frame (6-7 ms a board); the donate screen on its turn, in parts. The daily screen, which opens by itself, was built whole in that
  frame (35 ms on a PC): in parts, and it opens once they are there (`DailyController.Prepare`). Phone, first case after the join: longest frame 836 -> 374 ms, then 402 -> 203
  (`phone-r1-join`, `phone-r1-join2`).
- **A place opened by `open_place` is not synced**: Rojo's plugin asks "Connect" and waits. `tools/studio_sources.py lobby|game|afk [--save]` sends what differs; `ready.py` / a save after it.
  The Studio open now is one window: `close_place`, then `open_place` for another place.
- **The full lobby run did not confirm the join's gain** (`phone-r1-lobby`: 829 ms at the first open, under 40 of ours in it): what is left there is the phone short of memory. Ours went from
  half a second to under 40 ms. The lobby whole: 66.6 -> 68.0 ms over 92 shared cases (v13), no gain.
- The index's categories a piece at a time (14 ms on a PC in one frame -> 3.3). The donate screen registers at the start, not a second after the lift: the phone's runs had left
  `screen/Donate` out without a word since 12-25.
- The theatre's show stands still unseen and goes on when looked at again (taken down after 45 s): set up at every look back, `TheatreController` was a 72-77 ms frame each.
- The tutorial's stand: a crystal nobody sees is over with its jolt, flash and white at once (`meteorPieces.Step`'s calmDown). `phone-r1-tut2` measures it, `phone-r1-tutmid` records 9 s into it.
- Lobby test 18, Game test 62. `bench.py phone --dumps=9`: a dump that many seconds into each phase.
- The theatre: 47-66 ms in a frame at each look back -> 0-7 (`phone-r1-look`, `phone-r1-lobby2`), one spot 37.
- The stand after calmDown: 99 -> 93 ms, within the noise. In its middle (`phone-r1-tutmid`) no one thing is heavy: 520 draws (wave 20: 191), the server's messages 17 ms a frame, the crystals'
  instances 13, TutorialController 11 (its field 0.2-0.4 ms on a PC). The draws: a struck crystal's shine was on for every face, hidden ones too; by facing with a slack now
  (`stepShine`). Game test 63; `phone-r1-tut3` and `phone-r1-cave` measure it.
- The bare 14 s into a match: a pad's launch holds the cover for the fall, and the teleport left with the flat base alone. A teleport now carries the join's own screen, title and bar, until its cover
  is up (`TeleportCoverController.keepJoiningAsync`); and a copy could be taken before its title was drawn (`WaitReady` read the real clock). Checked in Studio by what the copy holds; **the teleport
  itself is still to be seen on the phone** (PLAY from the lobby). Lobby test 19, AFK test 8 (all of the round's lobby work); Game saved, publish once `r1c` is over.
- `phone-r1-tut3` thrown away: Android took back a third of the game's memory from scene 3 on (a 10 s frame), all of it 40% slower.
- **The tutorial's draws, found by hiding one kind of thing at a time in Studio** (`LocalTransparencyModifier` on each group, `Stats.SceneDrawcallCount`): the climbing shine of the field's 55
  crystals, 180 of the stand's 490. Below High the 51 that are not Bravo's go without it, as the cave's do. Draws: second wave 364 -> 150, the stand 588 -> 359, the shard 421 -> 199. Game test 64.
  calmDown and the slack of the round's first two tries measured nothing and are out again.
- `phone-r1-cave`: 7 shared cases 48.9 -> 45.7 ms, longest frames 246 -> 214 on average.
- A receipt's lines, buttons and particles a piece at a time under the falling card (the same picture to the pixel); the box's page likewise (14.3 -> 6.9 ms on a PC). Lobby test 20.
- `phone-r1-tut4` (Game 64): draws halved on the phone too (the stand 554 -> 300, RenderCPU 60 -> 49 ms), **the frame did not follow** (99 -> 100 ms; the whole tutorial 22.3 -> 23.5 fps): what
  holds it is scripts, and they cost more the longer the frame is. Shown in Studio with 90 ms of busy wait a frame (`slow.py`): TutorialController x5.8, UiClock x5.2, WeaponController x3.3. The
  crystals' wobble took 24 steps a prism there: its exact solution now (`meteorPieces.settle`), 1.39 -> 0.93 ms. The rest of the stand is a crowd fight's, spread thin. Game test 65.
- `UiClock`'s labels were one caller off on a live client (it inlines): the dumps' "?:0". Fixed.
- **Publishing to test closes its servers**: a phone run on one is sent to the lobby. `publish_test.py` refuses while a bench reads the phone (`--under-phone`).
- `phone-r1-lobby3` (Lobby 21): 26 shared cases 69.2 -> 57.2 ms, longest frames 240 -> 206 on average; the index's opening 1633 -> 156, a receipt's own 148 -> 0.
- **Open: a freeze of 1 to 5 s in the first seconds of the lobby**, in most of the long lobby runs, none of it in our labels (under 100 ms). Not the first join of a version (310 ms), not every join
  (five of 280-435 ms), nor of a match before it (seven more tries: four without one).
- **It is not the game's**: caught twice with `tools/phone/threads.py` (new: which threads ran, and what they waited for, beside any run): for 3.5 s all of the client's 156 threads slept, no CPU, no
  storage wait, only the sound going on. **It is Roblox's Android app**: it reads the phone every 15 s (`rbx.perfdata` in logcat), and the fourth reading, about 60 s after the
  app starts, sometimes stops everything for 2.5 to 5 s (5 of 14 starts; never one of the other hundred). Whatever the case on then is, throw its longest frame away; a player gets it once a start.
- A shorter one (329 ms, lobby's first walk) was the storage: the app's own files being written while the worker that draws read. Not ours either.
- **A player who left as an event named them lost everybody else the rest of the packet** (`Expected an Instance, got nil`: Blink raised an error; a joining phone never got its bench words, and would
  have lost its profile). Only that event is passed over now, and a list keeps a gap (`blink/postprocess.py`'s `tolerate`; `tools/lune/leavers.luau`, which fails on the old code). Lobby test 23, Game test 66.
- **Played by hand on the phone** (PLAY, SOLO, BREAK THE CRYSTALS, a death in wave 1, LOBBY): the loading screen keeps its title and bar through both teleports. One tap of `adb shell input tap` is
  too short to be heard at 15 fps: `input swipe x y x y+2 130` is a finger's.
- **The join** (`[JP]` timers in the lobby's entry script, `join-*.html` dumps): our modules load in 1.7 s and start in 0.5, then come ten frames of 0.5 to 1.6 s. In them: a sound stopped while it
  loads is released on a worker that holds FMOD's lock until it is in, and the sound step stood behind it 413 and 463 ms (`warmAssets.stepHear` started and stopped every sound of the place). A
  sound given its id fetches itself, so the first fetch starts nothing now: `release` 25.9 -> 4.3 ms a frame. Roblox's own `PlayerBillboards` takes 760 ms once (voice chat's; not ours).
- The loading screen waited for all 73 pages of pictures and lifted at its 6 s cap with none in, 11 joins of 13; it waits for the first screen's 29 now, the baked faces with them (they were never
  waited for). In by 7.3 to 11.3 s after its start, before or just as it lifts.
- That was not enough (0% at the cap on two joins of four): they were asked for only once every script had loaded, 5.3 s in, behind the map. Their ids are in ReplicatedFirst now
  (`firstImages`, written by `tools/uimatt/first_images.py`) and asked for at once: **in by 4.0-4.6 s on eight joins of eight, the lobby open at 8.2-9.3 s instead of 10.0-13.7** (10.3-11.2 the first
  join of a new server). The six music tracks are no longer loaded at every join, and the lobby's sounds and models start with the lift, not under it.
- Loading the lobby's sounds: 24.9 s of the phone's CPU in its first minute -> 8.9.
- What is left of the join: 1.7 s our modules, 0.5 their starts, about 1.5 Roblox's own menus (`PlayerBillboards`, `AppChatMain`, `TopBarApp`, `SettingsHub`), then `PadsCore.GetPads`, whose three
  yields each cost a frame of over a second (3.5-5.5 s) while the profile is long in. A dump of those frames never came (the phone answers 5 s late, and its ring has lost them).
- `studio_sources.py` and `ready.py` never looked at a place's entry script nor at `GlobalFirstShared`: they do now, and a new file is made.
- Lobby test 34, Game test 67, AFK test 9: the same code in all three.
- `phone-r1-tut5` (Game 67): the whole tutorial 23.9 -> 27.6 fps, the stand 100 -> 83 ms, scene 1 62 -> 38, Bravo's stand 69 -> 45 (its 806 ms freeze 115), longest 806 -> 399.
- `phone-r1-dig`: 5 shared cases 42.9 -> 41.0 ms. `mission/bravo`'s 850 ms (799 before) as the pods and the stall come: 780 ms of it the main worker reading the storage, 350 MB left on the phone.
- The lobby streams in round a body, which came only once its avatar was off the web: round a spawn until then **made it worse** (open at 10.9-14.0 s against 8.1-10.2 without, joins side by side): out again, Lobby test 36.
- `phone-r1-lobby4`, `-lobby5`: 10 to 15% slower than `-lobby3`, hot or cool, everything alike: not the game but the phone's own load, 25 `logcat` left by the night's chains and `threads.py` beside
  the run. Every run since about 04:30 carried more and more of it, so round 1's gains are larger than its table says. Cleaned at 08:38; `phone-r1-lobby6` is the first clean one.

### Round 2 (2026-12-26, from 08:40)

- `phone-r1-lobby6`, the first clean run: 59.4 ms on ten shared cases (73.9 as the round began, 60.0 in `-lobby3`): the lobby is no slower.
- **Sounds fetched again in a match froze it for half a second.** A phone lets go of most of what it was given (415 of 443 at 40 s, 288 of 571 at 60). Tried side by side in a match (17 lots of 15 lost
  sounds each way, `lostprobe`): started and stopped, a frame of 418 to 563 ms followed in 7; given their id again, none over 81 once the match had settled (159 to 243 in its first half minute); all came back both ways.
  `warmAssets.fetchAgain` gives the id. Game test 69, Lobby 37, AFK 10.
- **The tutorial, three clean runs: 24.6, 26.6, 24.4 fps, 25.2 on average, from 22.1** (`-r2-tut`, `-tut2`, `-tut3`). One run says no more than +-12% (27.6 was a phone 3 degrees colder): quote three. Slower than before: the drop,
  38 -> 46 ms, longest 190 -> 305-486. `WarmAssetsStage` and `Turns` there 0.3 -> 1.5-4 ms: `runOrdered` lets the next group go only once this one's sounds are in, so the models come later since the sounds truly load.
- `phone-r2-cave`, clean: 51.5 -> 50.4 ms (v60 -> now, every frame counted alike), wave/20 78 -> 74: hardly past what two runs differ by. `cmp.py`'s 73 -> 65 was the mean of its two phases.
- A UI sound the phone let go of costs nothing to play (`PlayOnRemove` clone destroyed, 35 tries: longest frame after, median 47 and most 134, against 52 and 224 playing nothing). Left as it is.
- Looked at and left: `PhysicsStepTime` 15 of a wave's 80 has 5 of our own `PreSimulation` hooks in it; `Sound|stepInstances` is under 0.2 with nothing loading.
- **A boss's entrance froze a phone (every boss, every run; 376-416 ms in the tutorial).** Each thing it does in one frame, tried alone on the phone in a calm field (9 times each, longest frame after, median): nothing 46 ms; the
  HUD's fade **149** (`UiFade` puts it in groups), its cut 49; the name card built **65-104** (28 of script); the grade 46, the blur 39, a camera cut of 30 or 150 studs 37-45, `warmAssets.Refresh` 40.
  So below High the HUD goes with the cut (`UiFade.Cut`, back under the black; at High the fade as it was), and each boss's card is made ahead (`BossIntroController.ReadyCard`: the next boss's, and the tutorial's T-Rex, which
  is no next boss). **On the phone: the stand's last frame 360-404 -> 156 and 174 ms, the drop 46 -> 31 ms a frame** (`phone-r2-tut4`, `-tut5`).
- **A boss's blow cost 40 to 100 ms of `BossController` in the frame it landed** (quake, barrage, stomp, tail, dive; the Queens' scythes and volleys): `brokenFloor.Crater`. From slabs already there 0.1 ms on a PC; each one built, and
  once the pool is full each one destroyed for it, makes it up to 5.8 (52 of both in the quake's last). The pool held as many of all 24 chunks and craters ask for about six. Now: the nearest one to spare stands in (`pick`), what is
  built ahead is what craters ask for (`likely`), all of a boss's pool is (320 and 200), four rebuilt a crater at most, and the Spider Queen's floor and the tutorial's T-Rex's are built ahead too (`BossController.warmNext`).
  Why not resize a slab instead (the user asked)? 52 in one frame on a PC: used as they are 0.04 ms, resized 2.2, destroyed and built 4.7. So the right mix first; four are left to rebuild, too few to matter.
  Two more of the kind: **the Red Queen's shots destroyed and built 30 threads each**, every volley and scythe (their rings are of a second shade, and `WarmWhole` turned them back: 210 are kept apart now, `spiderFx.Warm`), and
  **every match's pod landed on a cold pool**, 27 slabs in that frame (`meteorFx` in `builtAhead`). Seen by counting `motorParts.Take`'s builds a frame in Studio while the moves are played.
  Check: `lune run tools/lune/craters.luau "$PWD"` (the most built by one blow 51 -> 4). Not on the phone yet.
- **FOUND, IN THE LIVE GAME TOO (Lobby 3598): the lobby left near black after a run's results, its dim taking every press.** `LobbyEnteringController.update` wrote its clock only up to 0.67 s after the close: a long frame over that end left the cut half way for good. Seen once
  on the phone after a tutorial (Lobby 40), not in 3 other closes; made again in Studio with a 0.5 s freeze (old code: layer on, black, presses taken; fixed: gone). It writes until what it drew is past the end. In test Lobby 41, not live: the user is told.
- **Every run of a mission opens with its opening, its boss beaten or not (the user, 2026-12-26)**: `StoryScenesService.openingOf`. Test Game 92. The T-Rex's first monsters standing are another session's work.
- **The black lobby's fix seen on the phone (test Lobby 41), 13:40 to 13:50**: two real trips back from the tutorial, LOBBY pressed 1 s after the results opened and at once: bright both times, the daily screen came and went, the buttons there.
  (The phone locks with a code when it is let sleep: `stay_on` stays on through a loop.) Today's new sounds (GOOBER's lines, GunReady, UltReady) were refused in the test universe: granted with `tools/grant_test.py`.
- `phone-r2-lobby4` (Lobby 41, begun at 29.9 C, `phone-r2-lobby3` at 28.6): the turns a gap of 4 apart (`Kept`) cost 12.2 ms a frame by the pads (14.6 at 2), the same work over a longer while: little gained, nothing lost, kept. The 3.6 s stall once at the range is the known one (the phone's, no thread of ours running).
- `phone-r2-afk4` (AFK 13): first walk 64 -> 46 ms, pads 76 -> 65 and 62 -> 64, the rest alike. **Round 2 done, 14:04.**
- **Round 3** (Game 93, Lobby 41, AFK 13; `r3a.sh`): `phone-r3-dig`, `phone-r3-cave` with `phone-v60-*`'s cases (the live version) and the bosses, `phone-r3-game`. Then by hand: a whole ordinary run, leaving half way, dying in it, a mission played again with its opening.
- `phone-r3-dig` (Game 93) against `phone-v60-dig` (live's): 70 shared phases, our labels 12.4 -> 12.8 ms, GPU 24.4 -> 23.2, means 8% up: **heat** (skin 38 to 39 and thermal status 1 at the end, 36 to 37.6 then; a hot afternoon). The bosses, run last, are not to be read from it: again, cooler.
  To look at with `--catch` on that run: one frame of 201 ms in `EnemiesController` at the tutorial's stand (174 in all in `phone-r2-tut5`, nothing of ours), 165 in the camera's step of Bravo's see-off. `MaxLabels` are the longest frame's own: a spike hidden under a longer one before is not a new one.
- `phone-r3-cave` (Game 95, skin 34 -> 38, `phone-v60-cave` 36): wave 20 72.7 -> 60.1, crystals' start 45.5 -> 39.6, Red Queen 52.8 -> 47.3, Spider Queen 44.8 -> 43.3; her ending 29.1 -> 38.0 (again, cooler). The phone left USB at about 15:15: `phone-r3-dig2` (T-Rex's new opening, bosses) and `phone-r3-game` are still to run.
- **Cases new on 2026-12-26 (15:30)**: `hud/first run` (GOOBER's lessons), `hud/next gun`, `hud/nuke asks`, `mission/drill`'s "guarded in its ring" (note RingFuel: 15 s = 0.25), `run/rest`'s "relic only tapped" (HOLD TO BUY). `goalGuide.Place()` says where the run wants the player.
- **The boss's bar (a boss's, a Gem Enemy's, NEXT BOSS) was under the top bar's buttons on phones no wider than 16:9** (and under the staff's shield on the A13): it stands under them there now (`state.TopbarLeft`, `BossBar`'s `underIcons`; Hud story's `Icons`; `Assets/ui/preview/boss_bar_under_topbar_before_after.png`).
- `show/box` in Studio read 1,941 ms once with three checks running beside it: the PC's (13 and 27 ms alone, 170 to 260 on the phone).
- After new sounds: `python3 tools/grant_test.py --code` (4 minutes less than with the Studios), or the test game plays them silent (the T-Rex opening's twelve were).
- **Played by hand on the A13, 15:45 to 16:00** (Lobby 43, Game 98): results, GOOBER's first brew whole (Epic, equipped, drunk next match with its card), "?", the box and its Mythic, index, tutorial's lobby, SOLO on BREAK THE CRYSTALS twice (its opening plays again), HOLD TO SKIP, HEAL ALL, the wipe, the way home. Found: EQUIP's ring over "LASTS 1 MATCH" (fixed, `Spotlight.Focus`'s `room`); **the HUD's pictures blurred or missing 8 to 10 s after it shows** (the gun, the next boss, the mission's mark, GOOBER's face, the potion's bottle): the engine readies a picture only while something draws it. `UI/HeldPictures` + `Utils/hudAhead` draw them through the opening: seen on the phone, Game 100: sharp from the HUD's first frame (held at 4 px they came blurred: a picture is readied only as sharp as it is drawn large). `Assets/ui/preview/hud_pictures_ready_before_after.png`.
- The T-Rex's opening is final in Game 3601 (16:45: 4 floor meshes, all of his armor's pieces below High too): `start/trex` in `phone-r3-dig2` (Game 100) is the version before it, so again on the next one.
- (16:55) The Glock19 and RocketLauncher models are in all three places: the hold is over. Test: Game 102, Lobby 46, AFK 18, the whole disk of 16:59.
- As an opening ends, its putting away, the HUD's return and GOOBER's line came in one frame (118 of 358 ms on the A13): the HUD a frame later, the line 0.35 s after it.
- **On test (17:56): Game 106, Lobby 48, AFK 21** = saved Game 3616 (3608, the stall's names at rest, the Pistol's new hold, the Pistol's and Rocket Launcher's new icons), Lobby 3660 and the whole disk: the HUD back on the next PreRender after an opening, REVIVE at the foot when alone (played with `killtest`), the first person HUD's last round. A probe that needs a console command in a playtest uses `tools/bench/hitch.py`'s DOOR: `execute_luau` has a conch of its own with no commands in it, and says nothing.
- **To find out: standing at the stall after the potion, every run is 62 to 87 ms a frame** (40 to 45 just before it), old and not from today: draws 140 -> 400, render CPU 33 -> 51 ms, UiClock 1.5 -> 7 ms. `phone-r3-stall` records each phase (`--dumps=3`): read its UiClock labels and what is drawn.
  Counted in Studio (17:20), at a table: 17 names and 4 prices of `WorldWords`, each letter four labels rewritten a step (78 writes a frame), and about 100 different meshes in view, 34 of them the TraderRobot's, 13 the Counter's, 10 the CardStand's, 9 the PotionTable's (each a draw: the models session's, one sheet a stand). Done: a name whose bob is under half a px of the screen rests (`WorldWords.IsWaveSeen`: past 13 studs on a phone, 36 at 1080), prices as before. To be measured: `phone-r3-rest` against `phone-r3-cave2`.
- **Round 3 closed on the phone (18:32), Game 107 / Lobby 48 / AFK 21 = saves Game 3618, Lobby 3660, AFK 671: nothing broken found. Since then Game 108 (save 3619): the weapon card's gun in the card's middle on touch, where no key stands beside it (the user, 18:33; rendered and swept, not seen on the phone). Published live after it.** First person seen on the A13 (health bar just under the thumbstick, the user's to judge); the next boss's picture ready after a countdown too (`hudAhead`'s SOON). Not seen: two real players (squad opening, REVIVE over the spectate card).
- Round 3's numbers: cave landing's longest 257 (v60) -> 147, T-Rex's 358 -> 304 (left: the engine's first draw of the HUD), Queen's ending 38.0 -> 30.7, the stall 72.9 -> 64.6 (cooler; UiClock 8.6 -> 4.2 at the table). **A case run first after the join has the warming in it** (first wave 50 to 52 against 45 as the 5th case): compare a case only in the same place of a run.
- Next: the stall's models, one sheet a stand (the models session's); "ability bought" 70 -> 82 unexplained; UiClock HudController:613 about 1.2 ms a frame at rest.
- **LIVE since 18:37 on 2026-12-26, with the user's yes: Game 3620, AFK 672, Lobby 3661** (= saves Game 3619, AFK 671, Lobby 3660; each read back identical; not joined live by us yet). The hold of 14:05 is over; the black lobby's fix is in it. The next live publish needs a new yes, but for the loop's emergency rule. Undo: each place's version history on Roblox (before it: Game 3500, AFK 652, Lobby 3598).
- **The user on the solo countdowns (2026-12-26 12:30): the 3 s after CREATE stays (START NOW skips it).** Wave 1 has no countdown already where the opening leaves its monsters standing (`RoundService.BeginStanding`: Break the Crystals, Guard the Drill, Rescue Bravo, until their boss is beaten).
  The 5 s (`RoundCore.PREPARE_SECONDS`) is left with no opening (no mission, or its boss beaten) and in the T-Rex's mission, whose opening leaves nobody. Left as it is.
- **A tester's feedback (the user showed it, 2026-12-26 10:20): the first loading 22 s, WAITING FOR THE SQUAD alone, 31 s from CREATE to a shot, countdowns when solo.** Their visit (`tools/visits.py`) was 12-25 21:03,
  before the live publish: the words are gone since. The 22 s was the tutorial's screen (23 s for them). It waits HOLD_SECONDS (8) for its opening at most, and on the phone nothing of it was in by then, every time. Why, in the order found:
  the group held Bravo's 31 lines (3 are said there), the dead and the T-Rex (seen 10.6 and 18.4 s in); 105 sounds "Pod..." of an ordinary arrival were queued ahead (56 of them the upgrade pod's vases; every match waited for them too);
  and `EnemiesController.getTemplate` asked for every clip of every type and boss at once, a hundred requests in front (`ContentProvider.RequestQueueSize` 160). Now Dig, Stand, Arrival, Cave and RockRoof are split by when each is
  first seen, and those clips come with warmAssets in their turn. **Test Game 83: the opening in at 5.8 and 5.7 s, the screen off at 12.7 and 12.8 (14.5 to 14.7 before)**, the stand 4.6 to 7.7 s behind it.
  A new player's join on the phone: a link with launchData `tutorial` (`BenchService.IsTutorialAsked`, the test game alone; a fresh server each, 60 s apart).
  **For the user: take the 3 s after CREATE and the 5 s before wave 1 away when solo?** Asked, not answered.
- **Bosses with the slabs' fix on the phone** (`phone-r2-boss` -> `-boss2`, Game 84, started 1.6 degrees warmer): longest frame of the T-Rex's quake 112 -> 57, stomp 89 -> 46, tail 115 -> 63, barrage 120 -> 80, the Crystal's dive 82 -> 43;
  the mean of all 34.1 -> 32.4 ms. The Red Queen's volleys (`-r1-cave2` -> `-r2-cave2`) 165 -> 77 and 117 -> 74. Her scythecross still has 89 ms of `BossController1` in one frame. wave/20 77 (74 to 78 before), the cave's starts as they were.
  Left, none of it in our labels: the T-Rex's summon 268 and 296, intros and deaths 170 to 270, one 799 at the Queen's broodrise (once). `phone-r2-catch` records them.
- **The new order of loading made the landing dearer** (start/trex 34 -> 55 ms for its 6 s): the monsters' staging came in it, and every staged copy was moved each frame until 3 s after the last of all. Each leaves on its own now
  (`stagedUntil`); `phone-r2-start` measures it.
- The cave's crystals were all stood in the frame the server says so (`Net.Stood` 325 ms in both openings; at a rest too): one a frame now (`MapCrystalsController.stepRising`). Not on the phone yet.
- `phone-r2-start` (Game 85): the landing no better (57 ms), the first wave worse (34 -> 51): with the clips left to the ordered groups, nothing was staged in the 13 s opening (6 to 202 instances, 900 before) and all of it in the landing and the wave. The clips
  come as the screen is let go now, beside the rest (`warmAssets.Clips`; after the stand in the tutorial). Game 86, `phone-r2-start2`. **If the landing is not back at about 34, that part is taken out again.**
- Both Queens' silk (900 threads) was built in her entrance, 15 a frame (3 to 4 ms a frame on a PC): two a frame while the way leads to her (`spiderFx.WarmAhead`).
- `phone-r2-catch`, what the freezes are: an entrance's 233 ms is the packet that brings her (73), and `StorySceneBuild` run in dozens of heartbeats inside one frame (50): the engine catches up on heartbeats after a long frame, seen in 1 recording of 11.
  Built at PreRender now. A 203 ms: voice chat's statistics again. **713 and 198 ms (`Write Marshalled`, `AsyncTask`) are the recording being written: never read a `--catch` run's longest frames.**
- **Landing back: `phone-r2-start2` (Game 86)** 57.3 -> 32.7 ms, first wave 50.7 -> 33.4, opening 33.5. Tutorial joins 12.4, 12.4 (86), 12.2 (87): the clips part stays. `Place Arrival` a frame later saved nothing measurable: taken out.
- `phone-r2-cavestart` (Game 86): cave openings 442 -> 160 and 424 -> 241 ms, landing 467 -> 221; Red Queen intro 55 -> 49 mean (211 -> 166), scythecross BossController1 89 -> 28, flurry 32 -> 18, eggburst 335 -> 127. Left: drill landing 53 ms mean, her death 249.
- **A whole tutorial played by hand on the phone (Game 87) and back to the lobby**: plays right to the end, skips too, results 207 kills. Found: the travelling screen a narrow column for 9 s (a copy taken while the app was upright: `LoadingScreen.Fit`), the desert behind EXTRACTED
  in its last second (`StationController.Escape`, another session's fix). Both unpublished until played again.
- `phone-r2-crystal` (Game 87): his entrance's own part is gone (`StorySceneBuild` 51 and `Net.StoryScene` 45 ms -> under 5 in all), the 206 ms frame is not: nothing of ours in it, nor in the breath's 215. Leave them.
- **The drop's 250 ms is Roblox's** (`phone-r2-tutcatch`: 199 ms of `Dynamic Flag Reloader`). Its slower mean is ours: `runOrdered` now lets the next group's models go one ahead of the last one's sounds (`fetchorder.luau`, whose
  Sounds still came only when played: brought up to date).
- `tools/phone/mpline.py`: one long frame laid out in time, a thread at a time, or a timer frame by frame (`--series`).
- **Two freezes come in every tutorial run**: the stand's last frame, as the T-Rex's entrance begins (376-416 ms, 48-50 of them `BossIntroController.begin`, the rest the engine), and scene 1's first (341-411). To be read in
  `phone-r2-tutcatch` (`--catch`). `tutorial scene 9` in Studio is no stand-in: it builds the whole field in the frame before.

**For the user, in the morning (nothing waits on these):**
- **Worth a live publish when you are up** (not an emergency, so not done): the test game has the fix for lost events when a player leaves (a joining player could miss their first messages), pictures
  that are there as the loading screen lifts, a lobby that opens about 2 s sooner on a phone, and the round's cuts.
- An order's Gems and XP are held back from the HUD until ORDERS is opened (OrdersController, on purpose), so the top bar said LV 11 and 33,724 while the player list said 12 and
  34.3K, for as long as the board stayed shut. Leave it, or let them land by themselves?
- Joining the live lobby with your account took the WELCOME BACK gift (500 Gems, 2 spins, a brew), and a solo run left to die at wave 1 (0 kills) is on it.
