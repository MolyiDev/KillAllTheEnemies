# The benchmark of everything

One run measures every screen, gun, ability, look, trick, enemy, boss move, event, mission and place of a place, one
after another, on the device it runs on. Started 2026-12-17.

## Running it

| Command | What it does |
| --- | --- |
| `python3 tools/bench/bench.py studio game\|lobby <label>` | A whole place in a playtest of its own, the MicroProfiler read for every phase (~45-60 min). `--fast`: without it (~25-35 min). `--only=screen/Shop,boss/`: the cases whose names hold a word. `--keep`: leave the playtest up |
| `... --hidden` | Lets Studio's window be off the screen: what the scripts and the UI cost is right, the world is not drawn |
| the console's `bench [words]` on a phone, then `python3 tools/bench/bench.py phone <label> [--dumps]` | The same cases on the phone, read off `adb logcat`; `--dumps` also fetches a MicroProfiler dump a case (`tools/phone/mp.py`). Not tried on the phone yet: the build with `bench` in it has to be published first |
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
