# The benchmark of everything

One run measures every screen, gun, ability, look, trick, enemy, boss move, event, mission and place of a place, one
after another, on the device it runs on. Started 2026-12-17.

## Running it

| Command | What it does |
| --- | --- |
| `python3 tools/bench/bench.py studio game\|lobby <label>` | A whole place in a playtest of its own, the MicroProfiler read for every phase (~45-60 min). `--fast`: without it (~25-35 min). `--only=screen/Shop,boss/`: the cases whose names hold a word. `--keep`: leave the playtest up |
| `... --hidden` | Lets Studio's window be off the screen: what the scripts and the UI cost is right, the world is not drawn |
| the console's `bench [words]`, or the admin panel's BENCHMARK card (a phone has no console key), then `python3 tools/bench/bench.py phone <label> [--dumps]` | The same cases on the phone, read off `adb logcat` (long lines come in pieces it joins; it logs the skin's heat a case, saves after each and takes a dropped log up again); `--dumps` also fetches a MicroProfiler dump 1 s into every phase (`tools/phone/mp.py`). A word after `-` leaves out what holds it (`-flash,-admin`); one after `>` starts there (`>boss`), for a run the phone cut short |
| `tools/phone/start_bench.sh lobby\|game "<words>" <picture>` | Fills in the BENCHMARK card on a phone over USB, so nobody touches it |
| `bench.py report <run>` / `case <run> <name>` / `compare <before> <after> [ms]` | The heaviest, the longest frames and what was left behind / one case with its timers / what moved |

Runs are in `runs/` (the 2026-12-17 ones below).

## How it finds its cases

- `src/Global/Client/Bench`: `Common` (screens, guns, abilities, looks, tricks), `Runner` (runs and reports), `Meter`
  (frame lengths, the engine's `Stats`, each `frameLabel`'s cost), `Kit` (what a case presses). `src/Game/Client/Bench`
  and `src/Lobby/Client/Bench` hold each place's `Cases`. Nothing of it loads until a bench starts.
- From `DataCore` and the console's words (`CommandTypes`): a new gun, class, ability, enemy, boss, boss move, look, event
  or abuse kind is in the next run by itself. **A new screen gives its `Bench`** in its `GamepadController.Screen` call;
  one without is named in the output. A new mission needs its console word, as it does for the console.
- A case sets itself up with the console's commands. `BenchService` puts a class and looks on the runner's save for it
  and puts back what was there as the bench ends or the player leaves.

- **What it covers since 2026-12-22** beside those lists. Both places: the place with nothing on (`idle/stand`,
  `place/spawn`) again every 14 cases, so a phone's slowing as it heats is told from a dear case (`report` prints it),
  and the game's memory a phase. Match: 600 bodies (740 before 2026-12-25), waves 5, 20 and 45 as they come, first person, each debuff, every
  relic at once, the stall, a potion taken off its table (`PotionTaken` in the note) and
  its Mythic Chest, every potion drunk (`drink/`, a new one by itself), the weapon pad, the siege's prize, the toasts and
  reveals, the arrival,
  the wipe and its REVIVE, and `tutorial/whole`, one phase a scene or beat. Lobby: each offer's card, the hero's films, a
  receipt, the trial's question, the weapons' COLORS, WELCOME BACK, the gift's toast, a donation's rain, a spin, the
  daily gun, the index's and achievements' reveals, the theatre, a visit to the black market, the party's invite list,
  and `tutorial/lobby` (the run's results, then GOOBER's gifts).
- **What costs a few ms is asked by quick turns** (2026-12-30): `quick/` (255 bodies, fired at), `quick60/` (60) and `quick/settled` (the Lobby) take one thing out and put it back every 0.7 s, some 30 pairs in 42 s, and say what it costs
  and how sure that is (`tools/bench/turns.py <label>`, about +-1 ms on the A13; `turns/`, four pairs of 3 s, is good for 5 to 10). `quick60/hook <label>` holds one of our per-frame hooks still, the engine's share with it. Never the
  first case after a join, and `quick60/nothing` says what the measuring reads by itself. **Not for the map** (`quick/map`): its geometry is not built again within 0.7 s, and it reads as nothing (2026-12-30).
- **`settled/`**: the Lobby's spots once its shut screens are built (a minute and a half after the join); `place/` is its first minutes.
- **A match's bench is of the map it is on** (2026-12-24): only that map's enemies, bosses and missions are in it. The
  Spider Cave is what a phone that joins the Game place gets; the Fossil Dig has the tutorial, the tomb's family, the
  dinosaurs, the three T-Rexes and his story. `ofmap` asks for what differs by the map alone, and `@` and a map goes
  there first: `bench @fossildig,ofmap` takes the runner to a fresh run on it and starts there by itself (`MatchService`'s
  `goToMap`); in Studio, `--map=FossilDig`. A full bench is one on the cave, then that.
- **What came with the cave** (2026-12-24): the map's places (`place/`), its crystals broken over a crowd and grown back
  (`crystals/map`), each event's card (`card/`), the T-Rex's story (`story/`), the missions' own turns (the drill
  fuelled and broken down, the T-Rex's ambushes and armor; `StagesCame` in the note), a boss's execution, and the
  stall's relic, card, ability and dice bought as a player does. An enemy comes in no larger number than a wave leaves
  alive (`MostAlive`; 4 for a body as big as the Long Neck): not to be compared with older runs of 30.
- **What came with the missions' story** (2026-12-24, evening): Rescue Bravo whole (`mission/bravo`: each of the four freed by three pieces of the
  key, then the four in a fight), each mission's run from its opening scene to its first wave (`start/`: the console's `restart <mission>`, which also
  starts one not in the game yet; its scene is made cold there, where a join has it fetched under its loading screen), the sunset (`light/sunset`), a
  boss's shield held to its end (the Red Queen's eggs and swings), a boss met again once its story is told (`intro again`, `die again`; `ScenesPlayed`
  in the note), the two new tricks, the PAUSED card, and in the lobby a mission for sale and unlocking (`party/unlock`), a party's invite, the free
  trial's and a friend's receipts and the shop's gift list. Then, the same night: the Crystal T-Rex shot from whole plates (`armor shot`: a piece
  of the boss bar cracks at half and flies apart), Rescue Bravo's hug (`story/BravoHug`), each trooper's own scene out of
  their crystal (`Reyes: out` and on in `mission/bravo`), its rest, the four seeing a teammate off (`see-off`: sent to the runner alone, who is the one
  leaving) and the way home (its end), and
  the emote wheel (`emote/wheel`), an emote won in the lobby and the locker's EMOTES page (`show/emote toast`, `show/locker emotes`), and
  every emote (`emote/`, a dance for one round of it, given for the bench and taken back by `BenchService`). **Written, not run yet.** A pair's emote is shown whole
  with a copy of the player (`EmotesController.ShowPair`); the see-off as those who stay watch it needs a second player.
- **`bench.py unheard <run> ...`**: a Studio run counts every word the server sends (`Events` in its file), and this names those no run had: what no
  case brings about. Ask it after a feature is added, with both maps' runs and the lobby's.
- Something that goes on by itself is a case made with `Kit.Through` (a phase lasts until the next stage is reached). A
  card only the server sends is a line in `BenchService`'s `SHOWS`: sent to the runner alone, giving nothing.
- `tutorial/whole` starts the run over, twice. `tutorial/lobby` takes the UZI and the Decoy's levels off the save as the
  console's `tutorial on` does; `BenchService` puts them back after the case, as the bench ends, or as the player leaves.
- Not covered: other players' bodies, and what costs or gives for real (purchases, claims).

## One long frame taken apart (`hitch.py`, 2026-12-24)

`python3 tools/bench/hitch.py game <label> --map=FossilDig "12:mission trex" "22:boss crystaltrex"`: types each command, watches its seconds, and writes
down every frame over 11 ms with its timers and what came into the world just before it. bench.py's profile is the last second of a phase, so a scene's
first frame is never in it. Traps:

- The profiler has a frame some frames late, and a gap can be Studio's or the PC's own (`SwapChainPresent` 10 ms and more, `IO::Request`): believe a frame only
  when its timers add up, twice.
- The probe's own reading shows as `Script_Unknown` on a worker (50 to 260 ms): it waits 1.5 s after one before the next step.
- A console word is not how a player gets there: `mission trex` and the ambush come in one frame, where a real run knows its mission from the join. Judge the
  second ambush (`mission crack`, `mission next`), or the second play of a scene.

### The T-Rex's scenes and fight (2026-12-24, Studio on the PC, `runs/*hitch*`, `rexhitch-before`, `rexclean`)

| The longest frame, ms | Before | After |
| --- | --- | --- |
| His entrance begins, all of it made ahead (a real run) | 58 | 19 to 24 |
| His entrance ends | 49 | 16 to 24 |
| The HUD back after it | 21 | under 11 |
| An ambush once his things are built | 27 | 11 |
| The next scene fetched after one (its pictures all at once) | 23 | under 11 |
| His dive / his tail over the bench | 19 / 12 | 8 / 10 |

- **What it was**: his crystals, slabs and rubble built in the frame he burst out; a scene's 400 parts destroyed, the next scene read (its data is 150 KB)
  and fetched, and the light given back, all in its last frame; every root of the HUD moved in and out of a CanvasGroup in one frame each way; and
  `Workspace:GetDescendants()` before an ending, to clear its sparks.
- **His glow**: each write of it rebuilds his body (4.5 ms here), 85 of them in his entrance. Below High it now moves in steps of 0.4 at most every 0.4 s
  (about 25). Not seen on a phone yet.
- A scene played cold from the console still builds itself in its first frame (40 to 60 ms): no run does that.
- His execution reads 18 one run and 51 the next, his death 5 to 24 frames over 16: `Prepare` and `SwapChainPresent`, Studio waiting for the graphics card, which
  idle frames have too. A PC busy with other sessions' builds (a load of 30) made 150 long frames of nothing: look at the load first.
- Not measured on the phone.

## Traps

- **Look at what else runs on the phone before a run that is compared** (`adb shell 'ps -A -o ARGS | grep ^logcat'`, 2026-12-26): a
  script that is killed leaves its `adb logcat` running, on the phone too (25 of them after a night of chains, each reading
  every line), and a recorder beside the run (`tools/phone/threads.py`) takes half a core: together 10 to 25% on every frame.
- **A freeze of 2.5 to 5 s about 60 s after the app starts is Roblox's own** (2026-12-26): its Android app reads the phone every
  15 s (`rbx.perfdata`), and after the fourth reading every thread of the client sometimes sleeps (5 starts of 14, never
  after another). It lands on whatever case is on then, a lobby run's first or second: that `Max` says nothing.
- **A phone nobody touches spoils its own bench, twice** (2026-12-22). Samsung's Game Booster locks the touch screen after
  3 minutes and holds the game to 15 fps, then to 5 ten minutes later (every phase reads a flat 65 or 200 ms, with the
  scripts' and the GPU's times unchanged); Roblox drops the player at 20 (code 278), and the client goes on running cases
  with no server. `bench.py phone` touches the screen over USB, and stops with the word to go on from on either.

- After a lobby bench, rejoin before judging the lobby by eye: the cards shown for nothing (the daily gun) stay as shown,
  and the Gems counter holds back Gems that were never given.
- The index pays what its pages owe as they are looked at, once: a lobby bench collects it, as opening the index does.
- A screen that never came up reads as one that costs nothing: a case gives `IsUp`, and `report` says so when it never was.

- **Studio's window on a hidden desktop draws the UI and no world** (0, or a frozen number of, draw calls). The tool
  stops then, unless `--hidden`.
- **240 fps hides work**: rank by the engine's CPU time (`report` does), not by the frame's length.
- **A phase that was one long freeze read as no frames and 0 ms** until 2026-12-22 night (ORDERS and its ACHIEVEMENTS
  tab, 1.3-1.6 s each, went unseen in the runs before): "0 of 0" frames in an older run means that. `Meter` counts the
  frame under way as the phase ends now.
- A hitch is the frame BEFORE the one that sees it, and the profiler has it a few frames later still. The first version
  skipped the frames after each snapshot and lost every screen's opening: the shop's 147 ms read as 31.
- Studio plugins show up in a frame (`Script_ParticleEditor`, 22 ms when emitters arrive). The profile leaves their own
  timers out; a `--fast` run cannot tell, so profile a burst of long frames before believing it.
- `LocalizationService::attemptLocalization`, ~30 us a label that enters the PlayerGui in Studio, is in none of the 25
  phone dumps of 2026-12-13. It may be Studio's alone: read it on the phone as a screen opens before acting on it.
- A probe script that destroys itself takes its `task.defer`red threads with it, the game's called from it included.

## 2026-12-17: the lobby's screens

The lobby's frame is healthy (about 4.4 ms of CPU and 1.2 of GPU at the spawn). What was wrong were single long frames.
Longest frame, ms, in Studio on the user's PC:

| Screen | First open | Open again | Shut |
| --- | --- | --- | --- |
| Shop | 168 -> 47 * | 147 -> 31 | 71 -> 27 |
| Mutation Lab | 132 -> 59 * | 131 -> 20 | 54 -> 23 |
| Index | 48 -> 42 | 44 -> 11 | 61 -> 12 |
| Classes | 132 -> 72 | 81 -> 23 | 73 -> 15 |
| Settings | 26 -> 13 | 23 -> 14 | 29 -> 18 |
| Level rewards | 22 -> 13 | 49 -> 37 | 30 -> 16 |

\* measured with Studio off the screen (no world drawn), so a little kind: to take again.

What did it:

1. **Screens built again on every open** (shop 6,400 objects, lab 5,300, index 2,000) and destroyed in one frame as they
   shut. `UI/Kept` builds once and keeps them; `Kept.Soon` builds what is out of sight a piece a step after the open.
   Cost: those ~14,000 objects stay in memory once opened (not measured on a phone yet).
2. **`Components.FadeGroup` moved its content there and back** each time a screen's state and its clock disagreed for a
   moment, as one opens or shuts. It now settles once a frame. Every screen and HUD piece that fades gains.
3. **The classes screen's one fade held all its pages**: 17,692 objects moved for the 1,300 on show. A group a page now.
4. **`TextSizeController` climbed every label's parents anew**, 41,000 engine calls as the shop shut. Chains are shared
   within a burst.

Checked: the shop (Featured, Gems, Gamepasses), the lab and the index seen reopened in a playtest; `sweep.py` 584 runs,
no errors. Not looked at by eye: the classes screen's close, and every other FadeGroup.

## 2026-12-17: the match (179 cases, Studio off the screen, so no drawing)

No case failed. Scripts and UI hold up: idle 1.8 ms of CPU, 255 bodies 2.4, the heaviest mission or boss 4.9.

Long frames still to explain, each needing a run with the profiler and the window on show (a plugin may be behind some):
Spiderlings 197 ms, Skull Staff 121, Cauldron 112, Big Bite 84, Midnight Ride 83, the Slammer 74, Frenzy's first cast
72, the Spider Queen's intro 69, the Crusher's arrival 58.

Not measured: what the match's world costs to draw; anything on the phone.

## The phone, the whole Game place (2026-12-20)

Galaxy A13, graphics level 1, run `runs/2026-12-20_0647-phone-game-full3.json` (150 cases, the admin panel's tabs left
out). **The phone was hot the whole run (41.7 -> 44.4 C skin, throttled)**: read it for the order of costs, not their
size. Medians of each group's phase P50 (ms a frame), the GPU's and the render CPU's:

| Group | P50 | GPU | Render CPU | Triangles |
| --- | --- | --- | --- | --- |
| idle | 38.6 | 23.1 | 29.9 | 22k |
| screen | 41.4 | 26.8 | 32.8 | 26k |
| event, mission, boss, run | 38-43 | 24-32 | 37-39 | 23-30k |
| enemy (5 of a type) | 51.6 | 34.1 | 37.2 | 71k |
| crowd (60-255) | 54.9 | 35.4 | 42.1 | 118k |
| gun (in a crowd of 90) | 58.5 | 47.0 | 46.6 | 229k |
| ability (in the crowd) | 61.2 | 51.8 | 54.5 | 250k |
| look (in the crowd) | 66.4 | 56.3 | 67.2 | 263k |
| trick (in the crowd) | 76.0 | 76.2 | 73.4 | 290k |
| abuse | 105.5 | 52.0 | 69.1 | 172k |

Our code, mean ms a frame over every phase: `UiClock` 2.45, `WeaponController` 2.31, `EnemiesController` 2.02,
`WeaponPadController` 1.07, `AbilityController` 1.04, `MissionsController` 0.94 (no mission in the run),
`BodyPoseController1` 0.79, `PodController` 0.74 (no pod most of it), `EyeBookController` 1.0 (the Eye Book left in
hand by the gun cases). Standing idle with nothing on: WeaponPad 0.56, Missions 0.88, Pod 0.59, UiClock 1.48.

The first full run (`2026-12-20_0228-phone-game-full1.json`) is spoiled: the pool case crashed (no Highlight room)
and everything after it was measured with its dead crowd still drawn; the phone froze at case 153.

## Editable images: the memory limit and what painting costs (2026-12-21)

The lobby's `paint/` cases (`Common.Paint`): `paint/budget` fills editable images until the client refuses one,
`paint/look` times `lookPaint.Paint` on the Spider Legs' texture (256 x 80, glowing; a gun's is about 128 x 128).

| | PC (Studio) | Galaxy A13 (level 1, 38.9 C skin, throttled) |
| --- | --- | --- |
| Limit | 80 MiB, then nil with no error | the same 80 MiB, the game stayed open |
| Paint at 4x, first time / again | 4.7 / 3.2 ms | 58 / 27 ms (the first's longest frame 218 ms: paint map and glow mask too) |
| Paint at 2x | 1.6-1.7 ms | 17-19 ms |

**Since then (same day)** a painting for a body in the world is built by six Actors (`paintWorker`), 2 ms of each frame at
most on every thread, one finished a frame (`lookPaint`'s `SLICE`, `build`), its pixel loops native (`paintPixels`; Roblox
compiles native code on Android clients); a picture's is still built at once. `paint/look` notes how long a painting was
in the building (`lookPaint.LastBuildMs`), `paint/crowd` how long twelve looks asked for at once took to be on.

**Twelve paintings at 4x asked for at once, PC playtest** (a frame with nothing going on is ~4 ms):

| | Longest frame | All on after |
| --- | --- | --- |
| As it was: at once | 27-29 ms | the same frame |
| A slice a painting (a bug: each new one had 2 ms more) | 11-13 ms | 28-38 ms |
| A slice a frame, on the main thread | 5.5-6 ms | 61-64 ms |
| A slice a frame, six Actors, pixels sent back to the main thread | 11-13 ms | 75 ms |
| **A slice a frame, six Actors, each writing its own band into the image (what ships)** | 6-7 ms (8 before a band's pixels were reserved in its slice) | 63-68 ms |

**What an Actor hands back is copied**, and a painting is 1.25 MiB: the 12 ms frames were those the pixels of four arrived
in. An Actor can be sent the EditableImage itself and write into it once serial, so only "done" comes back
(`paintWorker`). A PC gains nothing by them (its pixels are 1.1 ms a painting).

**The phone decides it** (Galaxy A13, level 1, 39.2 C skin, ~42 ms a frame with nothing going on;
`runs/2026-12-21_1216-phone-paint-actors.json`), the same twelve, two runs each:

| | All on after | Longest frame |
| --- | --- | --- |
| A slice a frame, on the main thread | 4.41, 4.32 s | 82, 84 ms |
| A slice a frame, six Actors writing the image | **1.70, 0.98 s** | 112, 171 ms |

So the Actors ship. A painting's pixels are 21-24 ms there, its image 1 to 2, its colours 1 to 2. The longest frames are
of the whole 8 s phase, not of the painting: a trace on the PC (five rounds) held no frame past 7.6 ms while twelve were
painted, and its one long cluster (17-22 ms) came 2.6 s after they were on. `paint/crowd` now notes both apart
(`Painting`, `After`).

**As it shipped, on the phone** (39.4 C skin, ~47 ms a frame at rest, its longest at rest 59-68;
`runs/2026-12-21_1240-phone-paint-shipped.json`), three rounds of the twelve: all on after 1.19, 1.15 and 1.04 s, the
longest frame while painting 110, 79 and 60 ms. By the third round painting shows in no frame, and in the second by
little. The first's long one is likely the first time three of the models are painted (their paint maps read in one go and
their glow masks made): both are spread over frames since, not measured there yet.

**The frame waits for parallel work** (create.roblox.com/docs/scripting/multithreading, Best practices). A 60 ms job that
hands nothing back: the longest frame 62.7 ms on the main thread, 61.8 in one Actor, 12.8 split over six; cut into 2 ms a
frame it held none past 6.3 ms anywhere, and was done after 125 ms on the main thread, 126 in one Actor, 23 over six. So
cutting a job keeps the frame short, and Actors make a cut job finish sooner.

The filling images were on nothing: what 80 MiB of paintings drawn in a match does to the phone's memory is not measured.
Runs: `runs/2026-12-21_1106-lobby-paint-budget.json`, `runs/2026-12-21_1119-phone-paint-budget.json`.

## The phone, the whole Lobby (2026-12-22)

Galaxy A13, graphics level 1, 39.6-41.0 C skin (hot from the start, steady), `runs/2026-12-22_2047-phone-phone-lobby-clean.json`:
257 cases, no error, none skipped, every screen really opened. The spawn read 66 ms at first, then 45-62 ms the whole
run: no slowing as it went on. (`runs/spoiled-2026-12-22` is the first try, capped by the phone: never read it.)

| Group | P50 (ms a frame) | Longest frame | GPU |
| --- | --- | --- | --- |
| place | 53 | 260 | 37 |
| screen | 57 | 1,060 | 39 |
| offer | 70 | 460 | 54 |
| gun, ability, look, trick | 43-47 | 348 | 27-31 |

**What stands out is freezes, not the steady rate:** 63 phases in 50 cases held a frame of 200 ms or more. The longest
(ms): the index's reveals turning a page 1,500; the index's tabs 1,060 / 688 / 665; opening the Mutation Lab 896, the
Black Market 783 (and 859 the second time), the Index 718, LEVEL REWARDS 692 (the second time), the Shop 607, CHARACTER
472, WEAPONS 370; the market taking the player in 564; the TITLES page scrolled 557 (and 167 ms a frame as it scrolls,
the slowest thing in the lobby). The shop runs at 120 ms a frame while it opens and scrolls.
Our own hooks, mean ms a frame: `UiClock` 2.9, `TheatreController` 2.0 (also behind open screens), `RangeController` 1.0.

Loading, no recording attached: ready 11.0-11.6 s after the screen began (four joins), as on 2026-12-21. The UI's images
were never in by the time the wait ran out.

Fixed after it (measured on the phone below, "The fixes on the phone"): the index's, weapons', lab's, market's and rewards' cards built
in turn (`Kept.InTurn`), the market's screen kept, the titles' rows drawn only by the window, the theatre held behind a
blurred lobby, and the Lich's crown thrown out of the world below 25 fps (`springStep`; no error, so no bench sees it).

## The phone, the whole match (2026-12-22)

The same phone, 38.9-40.6 C, `runs/*-phone-phone-game-clean.json`: 219 cases over about an hour, no error, none skipped,
no slowing (idle 28-35 ms all along). P50 by group, ms a frame: idle 33, event and mission 34, enemy 34, boss 41, crowd 45,
look 52, gun 54, ability 61, **tutorial 73**. 740 bodies: 79 standing round, 99 running, 95 firing.

- **The tutorial ran at 12-14 fps throughout, 7 at the stand.** 19-27 ms of each frame was `TutorialController`, 80% of it
  (probed in Studio) `meteorPieces.Step`: every one of its 52 crystals had its glow, wobble, hum and ~35 shine Textures
  worked out every frame, seen or not. One at rest out of view is not stepped now, and the shine climbs only near the
  camera: 0.05-0.3 ms a frame in Studio held at 20 fps on the Low tier, where 40 fps on High had read 1.4-2 before. Not
  measured on the phone yet. The rest of its frame is unexplained: `CameraController` 4-8 ms in scenes. (Stopping the
  shine alone changed nothing on a PC: measure the parts before fixing one.)
- **Its scenes played in slow motion under 30 fps, and its last (13, the dig and results) never came**: `CameraController`
  told a scripted scene of 1/30 s a frame at most, and the server ends the escape at 39 s. `Script(step, nil, true)` steps
  a scene that keeps its own time through all of a slow frame; at 14 fps in Studio every scene now lasts what it does at
  240. The case says so when the last scene is not reached. Both on the phone since: below.
- Freezes of 200 ms or more: the tutorial's start 1,088, its scenes 1 and 12 619 and 459, a nuke on 740 bodies 407, the
  Spider Queen's intro 360, the T-Rex's 254, sent back from the rest 245.
- Frenzy: `EquipmentWearController` 25 ms and `AbilityController` 15-18 ms a frame through its cast; not looked into.

## The fixes on the phone (2026-12-22, night; Lobby 3195, match 2826)

The same phone, 37.9-39.2 C. `runs/*-phone-lobby-fixed.json` (115 cases, no error) against `*-phone-lobby-clean.json`,
`runs/*-phone-game-fixed.json` against `*-tutorial-cool-old-build.json`. Longest frame, ms:

| | Before | After |
| --- | --- | --- |
| The index's reveals, a page turned | 1,500 | 149 |
| The index's tabs | 1,060 / 688 / 665 | 139 / 130 / 210 |
| The Black Market, first open / again | 783 / 859 | 309 / 83 |
| The market taking the player in / its restock | 564 / 374 | 185 / 124 |
| The Mutation Lab / LEVEL REWARDS again | 896 / 692 | 321 / 201 |
| TITLES scrolled (and its mean) | 557 (219) | 125 (87) |
| The tutorial's scene 12 | 406 | 109 |

**The tutorial: 73-91 ms a frame -> 26-51 (the stand 152 -> 98), every scene at its real length (scene 1 36 s -> 15), its
ending reached.** `TutorialController` 19-28 ms a frame -> 0.7-10.6.

Fixed after those runs, in Studio only (longest frame there, `runs/*-lobby-openings*.json`, `*-game-freezes*.json`):

- **The Shop's first open, 79 -> 29 ms**: built ahead once the loading screen has lifted, first in line (`Kept.Show`'s
  `isAhead`, `Kept.LaterInTurn`), and again while shut when its prices come (they came after it was built, so it was built
  again in the frame it opened). Its bundle's 3D show starts 0.12 s after its card, for the offers too.
- **CHARACTER's first open, 87 -> 38**: `GamepadController` walked the gui's 16,000 objects at every open with no pad in use;
  the class's panel was built in that frame (`ShownClass` follows the class worn until the first open).
- **ORDERS' ACHIEVEMENTS tab**: 1,028 ms on the phone, its cards built in turn now; 36 in Studio.
- **A nuke on 740, 57 -> 30**: `EnemiesController` destroys 6 rigs a frame, the rest put far away first.
- **Frenzy**: worn pieces are grown in place (`equipmentPieces.Readjust`), not cloned again every 5% of the growth:
  `EquipmentWearController` 0.55 -> 0.14 ms a frame of the cast. What is left is `ScaleTo` on the body (`bodyScale`).
- **The tutorial's scene 1** (359 ms on the phone): Bravo's four were built in one frame under its black, one a frame now.
- What is left of the boss intros is not ours: `BossIntroController.begin` is 5 ms on a PC, and the phone's profiler starts
  too late to show the rest (`--catch` missed every freeze: they are in a phase's first frames). `MaxLabels` in a run now
  names what our hooks cost in each phase's longest frame.
- The chat is off until the loading screen lifts, and under a teleport's cover.

How the first two were found: `ScriptProfilerService` around a bench case names the function (Studio's MicroProfiler shows
the bench's own thread, `Script_NetworkMeta`, for all a case starts).

## The second round on the phone (2026-12-23; Lobby 3202, match 2836)

`runs/*-phone-lobby-second.json` (105 cases) and `*-phone-game-second.json` (740 bodies, Frenzy, both bosses, the whole
tutorial), 34-39 C, no error. Longest frame, ms, against the build before (the nuke and the bosses: against
`*-phone-game-clean.json`, two builds before):

| | Before | After |
| --- | --- | --- |
| ORDERS' ACHIEVEMENTS tab | 1,028 | 320 |
| The Shop, first open | 588 | 294 |
| CHARACTER, first open | 438 | 416 (what is left is not a hook of ours) |
| A nuke on 740 | 407 | 268 |
| Frenzy's cast (mean) | 153 (89) | 133 (71) |
| The Spider Queen's intro / the T-Rex's | 360 / 254 | 80 / 71 (nothing of ours changed them: one run, after the crowd had been drawn) |
| **Standing in the lobby just after joining** | 167 | **994** |
| The tutorial's load / scene 1 / the stand | 1,008 / 359 / 171 | 1,174 / 749 / 412 |

- **The lobby's 994 was the line of shut screens** (`Kept`): the Shop's cards going first pushed WEAPONS, DAILY and the
  locker's whole pages, always built there, to where the player walks. A thrown-away Shop's cards also kept their turns
  (4 s of nothing). Now a piece leaves the line with its screen, small ones share a turn, and the heavy screens are given
  in parts (`Kept.Later` inside them, their cards `Kept.InTurn`): the longest 60 -> 18 ms on a PC (about 12 times that
  on this phone). Left whole: DAILY's shell 17, the class's ABILITIES panel 15.
- **Scene 1 was the crystal field**: all 38 crystals built in the network event that starts it (46 ms on a PC), and the
  station opened in the same frame (26, still whole). No hook of ours runs then, so `MaxLabels` cannot name it. Bravo's
  four are built at once now, the rest 2 ms a frame. Buried ones were also moved every frame until the meteor
  (`meteorPieces.Step`): placed once now. In Studio the event 49 -> 7 ms and `Field.Step` half of what it was
  (`runs/*-game-tutorial-field.json`: the whole tutorial, no error). One frame of 102 ms is left in scene 1 there, none of
  it in our hooks. Neither fix is on the phone yet.
- The stand's 412 has 48 ms of `BossIntroController` in it; the rest is not a hook of ours, and it was 171 the run before.

## The AFK place on the phone, its first run (2026-12-23; version 533)

`runs/*-phone-afk.json`, 38-39 C: 142 cases (places, screens, offers, looks), no error, none skipped. Lighter than the
lobby: P50 35 ms a frame standing in it, 39 in its screens and looks, no slowing. Its long frames are the lobby's own
first opens, on the build before the fixes above (Shop 617, the lab 505, CHARACTER 461, Index 424), and one of 924
standing at the spawn, once in ten.
