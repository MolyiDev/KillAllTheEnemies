# What the phone's rounds found (2026-12-25 to 12-29)

The Galaxy A13 at its lowest graphics unless it says otherwise. The diary behind every line, with run names, is
[bench/LOOP.md](bench/LOOP.md); how to run and read a run, [bench/README.md](bench/README.md) and
[phone/README.md](phone/README.md). A run is `bench/runs/<date>-phone-<label>.json`.

## Where it stands

| | Before | After | Runs |
| --- | --- | --- | --- |
| Cave match, 21 shared phases: mean / longest frames' mean | 46.2 / 132 ms | 40.1 / 110 | `phone-r1-cave`, `phone-v148-cave` |
| Fossil Dig match, 37 shared phases | 32.3 / 104 | 28.8 / 99 | `phone-r1-dig`, `phone-v149-dig` |
| Lobby, first half minute: worst frame at four spots | 273 to 507 | 118 to 163 | `phone-lighter-low`, `phone-breath-low` |
| Lobby, nine name tags in view (eight others near), the view moving (low) | 78 | 32 | `p182-tags` |
| Lobby, facing the four STEP IN TO PLAY signs, the view moving (low) | 48 | 37 | `p180-final` |
| Lobby at the highest graphics, nine spots, mean | 162 | 120 | `phone-max-lobby`, `phone-lighter-lobby` |
| Daily rewards open after the loading screen starts to lift | 4.46, 5.14 s | 1.26, 2.08 s | `fresh_day_a.py`, `day3.sh` |

**The whole Lobby at low graphics is not shown to be faster**: `phone-r1-lobby` to `phone-fin2-wide`, 176 shared phases,
69.7 -> 76.0 ms. The last run ended at 42 degrees of skin and the two are not a fair pair; nobody has run a cool one.

## What a frame goes on

- **600 bodies as a wave, 2026-12-30 (`p98-prof`, 75 ms)**: that thread 60 ms (23 in the empty arena), the drawing's 43 beside it (22). Hiding the whole crowd saves only 15.6 (+- 6.4) of 77: its simulation costs more than its picture. In the 60: enemies 7, physics 8.7 (joints 3.9), UI layout 5.6, creatures 3.9, clips 2.7, weapon 2.3.
- **What a crowd's scripts cost with what the engine does for them, by turns, twice each** (`p110`, `p112`): `EnemiesController` 16 to 18 ms, `CreaturesController` 14 (Burst Tick 4.7 of it, the broken floor's moving 2.5), clips about 4. The map 0.4 in the empty arena. Idle Animators taken out: no gain.
- **One quick `turns` case of 28 pairs is no proof with 600 bodies**: 3.5 ms (+- 1.4) was nothing the next time. It has to repeat.
- **A full crowd waits for one thread** (600 standing, 100 ms): the data model's 77 ms (PreRender 30, Simulation 27,
  network 11), the drawing's 50 beside it. Our labels: `EnemiesController` 9 to 10, `CreaturesController` 6 to 12.
- **The interface**: 15 to 17 ms a frame in a fight, 5 to 7 of layout beside. A write lays out its whole ScreenGui.
- **Physics is one body**: every enemy part is anchored with collide, touch and query off. What is left is the engine's 16
  steps for the player (4 to 5 ms) and the jointed effect pieces.
- **The highest graphics are the lights and shadows**: the Lobby 50-96 -> 115-250 ms a frame; its lights alone about 60.

## What helped

| Change | Gain |
| --- | --- |
| 600 alive at most, from 740 | full crowd standing 159 -> 132 ms, firing 185 -> 164 |
| The Spider Cave's silk as pictures | 31,708 -> 1,394 triangles on a phone |
| Shut screens built in slices behind the player (`UI/Breath`) | the first half minute's row above; opening them is no slower |
| More of a screen a frame under the loading screen (`Kept`'s `LOADING_TURN_SECONDS`, 0.1 s) | the daily rewards' row: a frame there is ~0.6 s, so a small share built one card a frame |
| The blur first used under the loading screen | first screen opened 817 -> 294 ms (medians) |
| Lobby studs in one layer, sign lights without shadows | the highest graphics' row (studs 162 -> 129, lights -> 120) |
| A boss's crater from slabs made ready | T-Rex's quake 112 -> 57 ms, stomp 89 -> 46, the Crystal's dive 82 -> 43 |
| The landing's staged copies left one by one | landing 57 -> 33 ms, first wave 51 -> 33 |
| The cave's crystals stood one a frame, silk ahead | openings 442 -> 160, 424 -> 241 ms; landing 467 -> 221 |
| The tutorial's sets brought in ahead of their cuts | the deck's longest 193-284 -> 122-145 ms |
| Kills told by `FireSync`, no thread a listener | a nuke's deaths 350 -> 288 ms at 600; its longest frame did not fall |
- **A far SurfaceGui board as one picture** (`LeaderboardController`, a CanvasGroup past 20 studs, 2026-12-30): +4 to +6 ms standing where the boards are in view, by turns (`p30`, `p31`); one board changed over a look, or the change is a frame of 100 ms.
- **Weapons' effects painted only where they change** (2026-12-30, `p65-ab`, four players firing, old and new by turns): Double Axe -10.3 ms (+- 1.7), Dice Cup -14.3 (+- 4.4), Electric Guitar -6.4 of script (its frame not
  proven). What was dear: a NumberSequence written to every Beam every frame, sizes in too many steps, glow written unchanged; and a copy made for every exact size (`kitLayers.PlaceSized`), which never ended.
- **Below high graphics only the nearest others' auras** (2 on low, 4 on medium; 11 others in the Lobby): -2.6 ms (`p55`, `p60`, `p61`), a look the user agreed to.
- **Effects find the floor by the map's nav grid** (`GlobalClient/Utils/floorMap`, 2026-12-30): 14 us a look where a ray is 165 to 274 on the A13; it answers 88 to 89% of them (level floor), the ray the rest. The Lance's floor looks 283 -> 27 ms a cast, Bull Rush's end 112 -> 81 ms a frame
  (31 +- 11, 7 of 8; `p86`, `p87`); the other casts' frames are within the noise. New floor looks go through `floorMap.Under`.
- **A straight taut thread is one Beam** (the Web Spinner's, `silkLine.NewStrand`): eight spinners' 3.3 ms -> 0.2 (`p90-web`).
- **Corpse Lance's lances kept and used again, a painted shape's piece taken as it rises**: abilities' script in a cast by four 21.9 -> 13.8 ms a frame (8.1 +- 3.2), objects made 732 -> 280 (`p95-lance`). Its pieces and the Ghost Axe's are built ahead too (`p91-ahead`: a match's first casts alone).
- **Threads and textures written less**: the Web Spinners' silk sized in wider steps, +2.2 (+- 1.1) with 60 bodies (`p19-silk`). A Texture's colour, tiling or transparency is what a write costs; a part's CFrame and a Motor6D's Transform are next to free (`p9-writes`).
- **An Attachment moved by its own CFrame builds every emitter on it again, off ones too** (`updateInvalidParts`, inside Prepare, which the whole frame waits for): about 0.1 ms an emitter, held to some 4 ms a frame. Carried by a Part it costs nothing (`p143-emit`).
  `burstHost` does it: 2.0 ms a frame (+- 0.9) in a crowd of 600 (`p148-hosts`). One holder was nearly all of it: the cave crystals', 30 emitters moved up to four times a frame.
- **A pool whose user draws in several templates keeps each one's copies apart** (`motorParts.WarmFree`, then `WarmWhole` with them `spared`): the red Queen's 900 threads were destroyed and built white through her entrance and red again after (her script 7.1 -> 2.1 ms a frame), her glowing rope's the same in the egg burst (5.8 -> 4.1) (`p155`, `p157`, `p158`).

## Tried, no gain: do not try again

- **Particles held back further at low graphics, in a mass kill** (12 to 16 pairs each): half of them -0.9 ms (+- 2.1), a bank for the kills' bursts -0.3 (+- 2.4), a hard bank for every burst at 25 a second -1.2 (+- 1.1), and none at all only +2.6 (+- 1.9) (`p208`, `p209`, `p211`). One coin a kill and half the bricks: nothing either.
- `CanTouch` off on the map, and `PhysicsSteppingMethod` Adaptive (`Default` is already Adaptive).
- Killing fewer a step in a nuke (4 in place of 14); taking the hit flash off a frozen crowd (55 ms either way).
- Fetching no sounds ahead for memory; streaming the lobby in round the spawn (it opened later).
- **The aim's ray without the map's unseen edge walls**: 8 us a cast on the PC, a few casts a frame (`rtx-ray3`); what it costs is its 1,000 studs.
- **2026-12-30**: one connection for all the per-frame hooks (`p5-hooks`); the menus' cards baked as one picture (+1.3 +- 1.0, and the outline lost; `p34`, `p36`); the shop theatre moved 15 or 10 times a second (0.7 to 2.1; an animated rig not written on a frame is drawn off its place: it blinks; `p40`, `p41`); the upgrade pod's bob and sway
  written only past half a px (+0.2 +- 0.2, `p44`); the cave's stud pictures (nothing on the A13, `p42`; about 4 ms on a Radeon 610M).
- **2026-12-30, the evening**: other players' casts with 0.4 of their floor, spikes, bricks and particles (`p93`, `p94`: gone with the order swapped); far bodies stepped a cluster at a time, or never (`p97-home`, 0.0 and 0.4); damage numbers sized in whole pixels, the crosshair and the numbers off (`p101-ui`);
  Bull Rush's pieces built ahead (`p91-ahead`); the menus not built behind the player (first opens 100 to 260 ms longer). `BossController`'s 1 ms with no boss is the next boss being built, over by wave 20.
- **The upgrade pod's scripts are 2.6 ms while it stands** and no one step of them stands out (vases 0.9, dome 0.6, words 0.4; `p45`).
- **Rigs destroyed and parked by the group, a home at a time**, to rebuild fewer clusters (`updateInvalidatedFastClusters`): 12 pairs of blocks, +0.3 ms (+- 2) (`p147`, `p150`, `p151`).
- **The crowd's drawing loop, made to do less** (600 alive, 50 written a frame): animated bodies past 25 studs every other frame +0.9 ms (+- 1.1), clips on half as many -0.6 (+- 1.2), held bodies one frame in 6 for 3 +1.1 (+- 0.7), only past 60 studs 0.0 (`p152`, `p153`).
- **The HUD in the empty arena is not what a frame waits for**: every screen off +1.8 ms (+- 1.5) (`p161-floor`). In a fight it is: 6.3 ms (+- 0.6) with 150 bodies (`p163-quickgui`).
- **NUKE ALL's card held still while it asks**: +0.5 ms (+- 0.4) against a control of +0.1 (`p204-nuke2`); **the weapon pad's arrow**: -0.1 (+- 0.2) (`p188-arrow`); every small gesture of `UiClock` together +1.8 (+- 0.7) (`p198-uis`).

## Freezes that are not ours: do not chase

- **2.5 to 5 s, most often ~3.6 s, about 50 to 60 s after the app starts, in whatever case is on**: Roblox's Android app. It
  reads the phone every 15 s (`rbx.perfdata` in logcat) and the fourth reading sometimes stops all of its threads (5 of 14
  starts; `tools/phone/threads.py`). Leave that frame out. A player on such a phone gets it too, at most once a start.
- **200 to 330 ms, once, none of our labels in it**: Roblox's `Dynamic Flag Reloader`. Only one that comes back in the same
  place is ours.
- **Any longest frame of a `--catch` run**: the recording being written.

## Traps of measuring

- **Heat**: 41 degrees of skin reads 20% slower than 36. Start cool (`COOL`), compare runs of like heat.
- **0 script errors is not a pass**: read what the case reached (`Note.Reached`), its pictures, and the place version. A
  lesson owed by the test account held the Lobby through a whole run (2026-12-29).
- A case first after a join has the loading in it; right after a publish a join can land on the last version's server.
- `Breath` does nothing in Studio (vide is strict there): only a published place shows it.
- A funnel on Roblox set to one day shows one hour of it (Analytics.md).
- **Two runs of one Lobby build read 49.7 and 63.9 ms** (`p38`, `p46`): one had its shut screens built during the wait, the other as it walked. Read `Kept.*` in the labels before comparing, and trust turns within one stand over two runs.
- **Quick turns (0.7 s) are not for the map**: its geometry is not built again in that time. Nor for anything that writes a rig every other frame. An upgrade pod may land in an "empty" case: +5 ms.

## Open

- **What the automatic graphics drop gives a fight: 4.5 ms (+- 1.1), two steps down, 60 bodies** (`p12-quick`; with 255 nothing was shown, `p1-quality`). It is judged all match since 2026-12-30.
- Longest frames of 0.2 to 0.7 s: Classes, Admin, Orders, Mutation and Settings opening, the shop's bundle presses, the
  index's fifth tab scrolling, SAVE NOTICE.
- The upgrade pod's fall (256 ms), a squad's four loaners running out (547 ms, once), the tutorial's photo (~235 ms).
- NUKE ALL over 600. The brackets on the HUD (some 50 strokes) are drawn live.
- The Heartbeat after wave 20 (off for players): the client's grid bakes, 768 rays a frame.
- **The Lobby's shut screens built behind the player**: `Kept.GoOn` and `Kept.InTurn` 7 to 15 ms a frame for some 75 s of walking (`p24`, `p46`): the dearest thing left there. Try a smaller slice on a phone, against how long a screen opened early takes.
