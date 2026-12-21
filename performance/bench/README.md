# The benchmark of everything

One run measures every screen, gun, ability, look, trick, enemy, boss move, event, mission and place of a place, one
after another, on the device it runs on. Started 2026-12-17.

## Running it

| Command | What it does |
| --- | --- |
| `python3 tools/bench/bench.py studio game\|lobby <label>` | A whole place in a playtest of its own, the MicroProfiler read for every phase (~45-60 min). `--fast`: without it (~25-35 min). `--only=screen/Shop,boss/`: the cases whose names hold a word. `--keep`: leave the playtest up |
| `... --hidden` | Lets Studio's window be off the screen: what the scripts and the UI cost is right, the world is not drawn |
| the console's `bench [words]`, or the admin panel's BENCHMARK card (a phone has no console key), then `python3 tools/bench/bench.py phone <label> [--dumps]` | The same cases on the phone, read off `adb logcat` (long lines come in pieces it joins; it logs the skin's heat a case, saves after each and takes a dropped log up again); `--dumps` also fetches a MicroProfiler dump 1 s into every phase (`tools/phone/mp.py`). A word after `-` leaves out what holds it (`-flash,-admin`) |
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

## Traps

- **Studio's window on a hidden desktop draws the UI and no world** (0, or a frozen number of, draw calls). The tool
  stops then, unless `--hidden`.
- **240 fps hides work**: rank by the engine's CPU time (`report` does), not by the frame's length.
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
