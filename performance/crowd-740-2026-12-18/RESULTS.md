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

## The phone (Galaxy A13, 2026-12-20)

The benchmark's `flash/` cases (`src/Game/Client/Bench/FlashCrowd.luau`, `Cases.luau`), started from the admin panel's
BENCHMARK card in a solo match, read with `bench.py phone flash-phone2 --dumps` (run
`performance/bench/runs/2026-12-20_0206-phone-flash-phone2.json`, dumps `performance/phone/mp/2026-12-20_02*-flash-*`).
Graphics level 1 (Automatic), 31-32 C, the lean mummy (Models.md 120). Frame lengths in ms; a dump was taken in every
phase, so the max and p99 carry its hitch: read P50.

| Case, phase | P50 | Mean | Render CPU | GPU | Triangles | Case's own Luau |
| --- | --- | --- | --- | --- | --- | --- |
| own 255, rest | 51.1 | 55.2 | 35.3 | 37.9 | 122k | 1.3 |
| own 255, hit30 | 51.9 | 56.1 | 42.4 | 43.1 | 204k | 1.7 |
| swap 740, rest | 63.8 | 83.6 | 71.8 | 73.8 | 419k | 5.4 |
| swap 740, swap 0.5 + hit30 | 125.5 | 139.4 | 130.1 | 114.6 | 479k | 6.7 |
| swap 740, swap 5 + hit30 | 56.7 | 75.3 | 63.9 | 68.5 | 521k | 5.8 |
| swap 740, rest again | 58.1 | 73.2 | 57.2 | 56.1 | 495k | 5.4 |
| pool 740, rest | 82.7 | 86.6 | 43.9 | 42.2 | 128k | 28.6 |
| pool 740, hit30 | 94.5 | 99.5 | 53.4 | 62.8 | 297k | 32.8 |

- **The swap holds on the phone**: 5 swaps a frame cost nothing seen (that phase is no slower than rest). The
  swap 0.5 phase's 125 ms is assets loading in the same seconds (`AssetCacheRead` 40-50 ms on two workers, the GPU
  waited on in `queuePresent` 59 ms, `Id_Transparent` 23 ms), not the swaps.
- **What 740 costs is the triangles**: ~2.5-3.5x today's drawn, the GPU 38 -> 56-74 ms, the median frame 51 -> 58-64
  ms (about 19.5 -> 16-17 fps). The phone is GPU-bound here; fewer triangles a far body (LOD) is the lever.
- **Pool (SAMM's way, a Humanoid model each, moved by its part) is the worst**: moving 740 parts in Humanoid models
  costs 29-35 ms a frame of Luau and engine, and its bodies come in drawn only over seconds (128k -> 356k).
  Moved by their Root bone instead (the first phone run), most of them were never drawn.
- The match is slow before any crowd: ~51 ms at rest with 255, the physics step 11-19 ms in every case.

Faults the first phone run found in the bench (fixed): Roblox on Android cuts a printed line at ~1,000 bytes (the
runner now sends pieces, `tools/bench` joins them); a dump 2 s after a case began caught the 740 rigs being built (now
1 s into every phase); the phone has no console key (the admin panel's BENCHMARK card runs `bench`).

**Third run, with RenderFidelity Performance** (`flash/swap 740 perf`: the same swap of `Models.Bench.Mummy4Perf`, a
copy of Mummy4 at Performance; run `performance/bench/runs/2026-12-20_*-phone-flash-phone3.json`, 31.6 C):

| Case, phase | P50 | Mean | Render CPU | GPU | Triangles |
| --- | --- | --- | --- | --- | --- |
| own (154 bodies), rest | 43.9 | 46.6 | 33.9 | 31.9 | 106k |
| swap 740, swap 5 + hit30 | 51.0 | 61.7 | 42.3 | 49.3 | 487k |
| swap 740, rest again | 52.9 | 59.8 | 41.7 | 50.0 | 469k |
| swap 740 Performance, rest | 52.0 | 55.2 | 38.0 | 45.4 | 418k |
| swap 740 Performance, swap 5 + hit30 | 53.5 | 56.9 | 39.2 | 47.4 | 486k |
| swap 740 Performance, rest again | 53.7 | 63.1 | 47.7 | 55.1 | 469k |
| pool 740, rest | 79.3 | 82.9 | 41.2 | 40.3 | 121k |

- **RenderFidelity Performance changes nothing**: the same triangles phase for phase (418k, 486k, 469k), the frame
  within the runs' noise. A lean skinned mesh of ~560 triangles is drawn whole whatever its fidelity; fewer triangles a
  far body has to come from the mesh itself, or from fewer bodies drawn.
- **The "own 255" case held 154 bodies**: the place already had 101 Highlights before the crowd was built (the game's
  parked rigs keep theirs), so own was 154 and swap's near set 154. 586 more bodies cost ~8-10 ms of median frame
  (~44 -> 51-54), the GPU 32 -> 45-55 ms: ~530 triangles a body drawn, as the lean mummy has.
- The first phase after a case's build runs slower (assets and the GC settling): compare the later phases.

## The server at 740 (2026-12-20)

`tools/lune/sim.luau` (now `BODIES=740`) and `tools/lune/swarm.luau <repo> - 740 stand mummy`, run by `ree lune` (native
code, closer to the server's `--!native` than plain lune):

| What | 255 | 740 |
| --- | --- | --- |
| `enemiesUpdate` a 10 Hz tick, the sim's strip (every body packed on one strip: the worst density) | 3.49 ms | 18.08 ms |
| `enemiesUpdate` a tick, the swarm round one standing player (a fight's shape) | 6.8 ms | 11.1 ms |
| A position packet with every body in view (deltas) | 1,576 B | 4,494 B |

- **The crowd update grows with density, not count**: each body asks its neighbours within ~6 studs, so a strip three
  times as full costs ~5x; round a player the extra bodies stand in the outer rings and it costs 1.6x. ~+4% of a server
  core at 10 Hz in a fight.
- **The stream**: 4.5 KB a tick is ~45 KB/s with the whole crowd in view, near what Roblox lets a player receive. The
  packer already sends only what is in the camera's cone and render distance, and far bodies less often
  (`EnemyPacker.PackFiltered`), so a real view is less; measure a client's `DataReceiveKbps` in a 740 playtest before
  shipping.
- Ids and the packet's counts are 16-bit: 740 fits.

## Built: the game at 740 (2026-12-20)

`EnemiesCore.MAX_ALIVE` 740, `MainConfig.json`'s `Enemies.MaxAlive` 740 (uploaded), `EnemiesController`'s `Swap`: a
plain rig a type beside the one with its Highlight, the bodies drawn within a radius rescaled to the free slots wearing
Highlights, up to 4 swaps a frame, releases first, only bodies at rest. Studio, `horde 740` over a kept playtest:

| Moment | In view with a Highlight | In view plain | Out of view / spare with one | Highlights in the place | Received |
| --- | --- | --- | --- | --- | --- |
| First version (near by distance only) | 57 | 125 | 175 | 232 | 6-8 KB/s |
| Near = drawn and within the radius | 155-208 | 10-402 | 15-41 | 179-220 | 10-26 KB/s (26 with 580 in view) |

- Out of view a body is parked far away and kept its rig: the first version gave 175 slots to bodies nobody saw. A body
  counts as near only while drawn now.
- Spare Highlight rigs a type 12 -> 4: 12 held 131 slots idle in a crowd of a dozen types.
- 740 alive on the server, Studio ~200-230 fps (capped at 240), no errors.

## Not measured yet

- **Highlights on parked rigs**: 101 were in the place before the crowd. Whether a parked rig's Highlight takes one of
  the engine's 255 (the near set's size depends on it).
- **The server and the rest of the game at 740**: movement, the crowd simulations, events making room, the network
  stream (ids are already u16), corpses (each holds a Highlight today), clips (the animated set stays 100).

## Method

`crowd.client.luau`, run by `run.py` into a playtest's Client (the 2026-12-12 harness's driver pauses spawns and clears
the game's crowd first). It clones `Mummy4` rigs, stands them in a fan 14-164 studs before the camera, walks each in a
small circle by `Root.Transform` every frame, plays the Walk clip on the nearest 100, and captures 180 frames with LibMP
per phase after 90 frames' warm-up. `look_<phase>` holds a phase 40 s with no capture, for a screenshot. Studio's window
was on screen; the machine's load was 1-7 (other sessions), so the rounds differ by up to ~1 ms and only the gaps
inside a round are trusted. Raw lines: `raw-r<round><variant>.txt`.
