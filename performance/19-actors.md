# Actors (Parallel Luau): what they do to a frame, and when they pay (2026-12-21)

**Question.** A phone took 27 to 58 ms to paint one worn look (`lookPaint`, an EditableImage), and a lobby repaints many
at once. Does an Actor take that off the frame?

**Answer.**
- **The frame waits for its parallel work.** One long job in one Actor holds the frame as long as on the main thread.
  Roblox says so too: "Even in parallel, long computations can block execution of other scripts and cause lag"
  ([Parallel Luau, Best practices](https://create.roblox.com/docs/scripting/multithreading)). `SendMessage` is asynchronous
  for its sender, not for the frame.
- **Cutting a job keeps the frame short; several Actors make a cut job finish sooner.** One Actor with a cut job gains
  nothing over the main thread with the same cut.
- **What crosses to another VM is copied**, both ways, on the main thread. Hand back little (an enemy's packed record is
  some 30 bytes) or nothing: send the Actor the object and let it write there after `task.synchronize()`.
- **A PC hides the gain.** The same change was worth nothing on the PC and 4x on the phone: decide on the phone.

## A 60 ms job, handing nothing back (PC, a Studio playtest, frames ~4 ms at rest, median of 8)

| Where it ran | Longest frame | Done after |
| --- | --- | --- |
| nothing running | 5.5 ms | |
| Main thread, at once | 62.8 ms | 63 ms |
| One Actor, at once | 62.7 ms | 63 ms |
| Six Actors, a sixth each, at once | 12.9 ms | 13 ms |
| Main thread, 2 ms a frame | 6.1 ms | 125 ms |
| One Actor, 2 ms a frame | 6.2 ms | 126 ms |
| Six Actors, a sixth each, 2 ms a frame each | 6.3 ms | **23 ms** |

## Twelve paintings asked for at once (1.25 MiB each at 4x, or less)

| How | PC: longest frame, all on after | Galaxy A13: all on after |
| --- | --- | --- |
| At once, as it was | 27-29 ms, the same frame | not run (one was 27-58 ms) |
| Main thread, 2 ms a frame | 5.5-6 ms, 61-64 ms | 4.32-4.41 s |
| Six Actors, pixels handed back | 11-13 ms, 75 ms | not run |
| **Six Actors, each writing its band into the image (ships)** | 6-7 ms, 63-68 ms | **1.04-1.19 s** |

The phone was hot (39.2 to 39.4 C skin, throttled, ~42 to 47 ms a frame at rest). Its longest frames while painting were
110, 79 and 60 ms over three rounds, 59 to 68 at rest; the first round reads each model's paint map (likely, not traced).

## What the calls cost (PC)

| Call | Cost |
| --- | --- |
| Starting an Actor (clone, `Enabled`, parent), its script requiring one small module | 0.6-1.0 ms, no frame past the usual |
| `Actor:SendMessage` with a 7 KB and a 12 KB buffer | 0.004 ms |
| `BindableEvent:Fire` from the main VM with a 221 KB buffer | 0.08 ms |
| `WritePixelsBuffer`, 1024 x 320 | 0.07 ms |
| `CreateEditableImage`, 1024 x 320 | 0.42 ms (1 to 2 on the phone) |

24 bands of 221 KB coming back in one frame made it a 12 ms one, far past 24 x 0.08: the cost of what is received was not
measured apart from the rest.

## How to build one here (`GlobalClient/Utils/paintWorker` is the example)

- A folder with `init.meta.json` (`{ "className": "Actor" }`) and a `.client.luau` that is off (`Worker.meta.json`,
  `"Enabled": false`): the owner clones it, connects its event, then turns the copy on. The copies must stand under
  PlayerScripts: a LocalScript under StarterPlayer never runs.
- `require` everything before the first `task.desynchronize()` (it errors in parallel). Each Actor's VM holds its own copy
  of every module it requires, so a worker requires little and never a module with state of its own.
- **One slice a frame for a worker, however many jobs wait**, and one for the main thread's part: a slice that starts again
  with each job is no limit (twelve jobs took six slices in one frame, and one job alone never showed it).
- Reserve big buffers inside the slice, in parallel, not as the message arrives.
- The main thread keeps doing the work until every worker has said it listens: a message sent before `BindToMessage` is
  not to be counted on.
- Thread safety is in each member's docs page. Tagged Unsafe, so serial only: Instance writes, `BulkMoveTo`, `PivotTo`,
  `Clone`, `ParticleEmitter:Emit`, `EditableImage:WritePixelsBuffer`, `CreateEditableImage`. Read but not written: a part's
  `CFrame`, a joint's or bone's `Transform`. Safe: `Raycast`, `Spherecast`, `GetPartBoundsInBox`,
  `WorldToViewportPoint`, `SendMessage`, `BindableEvent:Fire` (the worker fires it serial, with its write).

## What makes a good job for one

1. Pure maths over buffers or tables (no Instance writes, no ECS reads the main thread is changing).
2. Milliseconds of it on the device that hurts, at the moment it hurts.
3. Little to send and less to hand back.
4. A result that may come a frame late, or a job that splits evenly over several Actors in the same frame.

## Where else in the game (a sweep of the code, 2026-12-21)

**No other job asks for a new set of Actors**, in the match's server and client, the global and lobby client, or the
one-off loads. What is dear there is engine calls that must stay serial, and the
maths left over is small or happens once. What the sweep found instead, best first; the sizes marked * are offline timings on
the PC or worked out from them, not measured on a phone:

| Work | It cost | What was done (2026-12-21) |
| --- | --- | --- |
| Smart aim of a lobbed splash gun: every body near the aim had its whole lob traced against every body (`AreaAimCore`) | On the phone the Grenade Launcher's P95 frame was 235 ms, the worst of the guns (the Double Axe's 136); this is a part of it, not all | Each lob meets only the bodies its upright plane goes through, and one ray looks 4 steps of the arena ahead. In lune at 40 / 255 / 740 bodies: 6.2 -> 3.1, 55.9 -> 16.6, 106.9 -> 24.1 ms a shot *, about half the rays, the same pick in all 510 shots tried (walls and bounces included) |
| A flowfield flood (`NavService`), whole in one frame, up to 8 a second for a player on the move | 5.8-6.6 ms each, the server's worst frames (`bench/runs/2026-12-20_0924-game-hq2.json`, Studio) | 2 ms of a frame for all of them (3.5 while more than two are due), into a spare buffer shown when done. The same as a whole flood in 320 of 320, walls put up midway included. It is one wavefront, so Actors cannot split it; they could take whole floods if four moving players still need more |
| The nav grid (`ArenaCore.Bake`, `Build`): 4,096 rays a frame, then every link in one | 88 ms for Fossil Dig's links * | Rests by time through both: 10 ms a frame on the server, 12 on a client under the loading screen, 4 once it lifts; a client leaves out the reversed links only floods use |
| First read of a paint map and the glow masks (`lookPaint`) | at most ~31 ms a model on the phone (58 less 27) | Native and in the slice; masks take turns. 23 models new at once on the PC: longest frame 8.8 ms (77 before the masks took turns) |
| Pictures of painted looks at 4x (`UI/GunPicture`), and the locker's paint wave redrawn whole each frame | 27 ms each on the phone | Pictures at 2x on a phone's screen; the wave draws only the heights it passed. Both still at once on the main thread |
| Long single frames nobody has explained: a rest's pods and stall, the Crusher, the first worn looks | 660-750 ms, once each, phone hot | Open: a MicroProfiler dump of each (`bench.py phone --dumps`), as no label of ours covers them |

None of these is measured on the phone yet. In a match on the PC (`bench/runs/2026-12-21_1618-game-fixes.json`): the
Grenade Launcher's longest frame 10.3 ms, the worst slice of a flood 1.4 ms at 255 bodies. That run's Crusher froze for 819
ms with other work loading the PC and for 25 at most when run again: its freeze is not the event's own code. The phone's are
caught with `bench.py phone <label> --catch`, which fetches the profiler as a frame of 200 ms or more has just passed.

**The crowd's update stays on the main thread** (`enemiesUpdate`, 740 bodies: 1.7 ms a tick by ree's estimate, no Studio
number yet). Each body reads what the ones before it wrote in the same tick (the hash, who aims at whom, the crowd's
heat), so workers would change behaviour tuned by measurement. Ballarc's enemies are in Actors because it had 1,500 to 3,000
of them (20 to 51 ms a tick serial) that neither route by flowfield nor queue; there the same work cost 3x the CPU cut into
jobs.

Runs: `bench/runs/2026-12-21_*paint*.json`. Probe: `scripts/actors-probe.py`. The painting itself: `bench/README.md`.
