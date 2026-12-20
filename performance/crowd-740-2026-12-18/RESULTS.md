# 740 bodies with the hit flash kept (2026-12-18)

**Question.** The user wants Survive a Million Monkeys' crowd (~740 alive, measured off their videos) without losing the
Highlight hit flash. The engine draws at most 255 Highlights, so either a Highlight is moved between bodies (a re-aim)
or only some bodies carry one. Which way costs least?

**Answer: the user's plan (B).** 740 plain rigs, plus 200 rigs that own a bound Highlight, worn by the 200 nearest
bodies. A swap moves a Highlight rig onto a body by its `Root.Transform` and parks the body's plain rig. **Swaps rebuild
nothing** (0 FastCluster rebuilds at 5 swaps a frame) and cost 0.04 ms of Luau a frame. At rest it costs what 740 plain
rigs do: the 200 extra rigs and Highlights are lost in the noise.

Re-aiming a pooled Highlight is cheap only on a body that is its own FastCluster (C: a Humanoid each, SAMM's way; D: a
rig alone at its home): 0 rebuilds. But 740 clusters cost about 1.8 ms (C) to 2.4 ms (D) a frame at rest. On rigs
sharing homes of 16 (E), every re-aim rebuilds a home, and the frame doubles.

## Results (PC, Studio, Game place, profiler on: compare, never quote the ms as the game's)

CPU frame time a frame over 176-180 frames, three rounds on two matches (r1, r2, r3). Each variant's own `rest` rows
are its spread.

| Variant | Bodies | Rest, mean | Hit / swap phase, mean | Rebuilds when hit | Luau of the phase |
| --- | --- | --- | --- | --- | --- |
| A: today (255, each owning a Highlight) | 255 | 4.85-5.88 | 30 hits a frame: 4.83-5.68 | 0 | 0.07 ms |
| **B: the user's swap** (740 plain + 200 Highlight rigs) | 740 | **5.69-6.25** | 5 swaps + 30 hits a frame: **5.75-6.37** | **0** | 0.04 ms |
| C: SAMM's (a Humanoid each, pool of 64 re-aimed) | 740 | 7.37-7.66 | 30 hits a frame: 7.93-8.61 | 0 | 0.16 ms |
| D: a home per rig (pool of 64 re-aimed) | 740 | 8.09-9.14 | 30 hits a frame: 7.84-8.38 | 0 | 0.15 ms |
| E: homes of 16 (pool of 64 re-aimed) | 740 | 5.73-6.11 | 3 hits a frame: 12.14; 30: 12.00-13.61 | **2.0 a frame, ~2.5 ms each** | 0.16 ms |

- **B's swap** at half a swap a frame (r1) and at 5 a frame (r1-r3): 0 rebuilds. Consistent with
  performance/17: a parked rig moved in and out by `Root.Transform` (2^24 studs) rebuilds nothing.
- **C and D at rest:** the per-cluster work grows with 740 clusters: `Fill tiled casters` 0.16 -> ~0.6 ms,
  `SceneUpdater::performUpdateCoordinateFrame` -> 0.4-0.5 ms, `updateRenderQueue` +0.15-0.2 ms (the same timers that
  grew at 250 clusters on 2026-12-12).
- **E:** both 3 and 30 hits a frame read exactly 2.0 rebuilds a frame, so the engine seems to rebuild at most about two
  invalidated clusters a frame and queue the rest: on a shared cluster a flash could also show late. Doc 13's +16 ms
  per re-aim was this case with one cluster of 2,400 slimes.
- The flashes were seen drawn in C and D (white silhouettes in the crowd), not only counted.
- The probe's own movement loop (740 `Root.Transform` writes a frame) is ~0.45-0.5 ms in every 740 variant, against
  ~0.16 ms at 255.

## Not measured yet

- **The phone (Galaxy A13).** The variants A, B and C are the benchmark's `flash/` cases
  (`src/Game/Client/Bench/FlashCrowd.luau`, `Cases.luau`): after a publish, a solo run on the phone, the console's
  `bench flash/`, and `python3 tools/bench/bench.py phone <label> --dumps` here. The crowd's build line prints as
  `[flash]` in `adb logcat`. Checked in Studio through `bench.py studio game flash-studio --only=flash/ --hidden --fast`
  (the world not drawn): engine CPU a frame 3.2 (own 255), 3.7 (swap 740), 5.0 ms (pool 740), the same order.
- **The GPU.** The four 740 variants draw the same bodies. B adds 200 enabled Highlights at FillTransparency 1 (doc 13:
  240 render for ~0.05 ms), triangles ~3x today's at the cap.
- **The server and the rest of the game at 740**: movement, the crowd simulations, events making room, the network
  stream (ids are already u16), corpses (each holds a Highlight today), clips (the animated set stays 100).

## Method

`crowd.client.luau`, run by `run.py` into a playtest's Client (the 2026-12-12 harness's driver pauses spawns and clears
the game's crowd first). It clones `Mummy4` rigs, stands them in a fan 14-164 studs before the camera, walks each in a
small circle by `Root.Transform` every frame, plays the Walk clip on the nearest 100, and captures 180 frames with LibMP
per phase after 90 frames' warm-up. `look_<phase>` holds a phase 40 s with no capture, for a screenshot. Studio's window
was on screen; the machine's load was 1-7 (other sessions), so the rounds differ by up to ~1 ms and only the gaps
inside a round are trusted. Raw lines: `raw-r<round><variant>.txt`.
