# In-game optimization, 2026-12-12: the crowd's FastCluster and the calm HUD

The user saw under 60 fps in a match on a good PC. Measured in the Game place's Studio (F5, one player, god mode),
Studio's own MicroProfiler read through LibMP, Studio drawing on screen. Every harness is in `harness/`.

**Verdict.** The drops came from the enemy crowd being one FastCluster. Every rig was anchored at the origin, so the
engine grouped all 255 skinned meshes into one cluster, and every arrival (its fade writes the mesh's Transparency
each frame for 0.5 s), every new rig parented and every rig destroyed rebuilt all of them: **8-9 ms a rebuild, in up to
a third of the frames of a fight**. Each rig is now anchored at a home 1024 studs from the other homes, 16 rigs a home,
and a change rebuilds only its home (~0.9 ms). Nothing looks different.

## Kept

| Change | Where | Before | After | How it was checked |
| --- | --- | --- | --- | --- |
| Rigs anchored at homes 1024 studs apart, 16 a home, Root.Transform shifted to match | `EnemiesController` (`homeRig`, `rootShifts`) | rebuilds 199-303 ms over 212 frames (8.7 ms each); p99 14.7-18.7 ms | 23 ms over 212 frames (~0.9 ms each); p99 6.3-10 ms | `bench` (255 bodies, 12 killed and 12 arriving a second), A/B by `RIGS_PER_HOME` (1000 puts every rig in one home, the old single cluster) |
| The same, a wave opening (255 bodies arriving at once into an empty arena) | | p99 14.3 / 18.5 ms, the crowd rebuilt every frame of the fades | p99 10.5 / 11.0 ms (the clones, 5 a frame by design); 17.8 ms of rebuilds in the whole burst | `burst` |
| Every enemy template but the bosses drawn `RenderFidelity = Precise` | the Game place's `ReplicatedStorage.Models.Enemies` (saved, version 1507; `harness/set-precise.edit.luau`) | Automatic | Precise | a homed mesh stands far from the camera, where Automatic picks its coarsest level; ~500 triangles each, so Precise costs nothing. A game script cannot write it (`lacking capability PluginOrOpenCloud`) |
| The ability column moved from the calm `Hud` root to `HudLive` | `HudController`, `Hud.story` | the calm root (~190 elements) laid out again every frame the ultimate was ready or the charge bar pulsed | `Hud` written in 0 of 120 frames; drawing it costs 0.08 ms | `ucen` census; rur render of `Hud.story` before / after: 6,498 pixels differ by at most 2 of 255 (rounding) |

Visual checks in Studio: the crowd draws where it stands, textured, ragdolls fall, arrivals drop in, a Spider Queen
fight with 255 bodies around runs at 6.8 ms mean, p99 8.8 ms.

## What a rig's cluster is (measured, 255 rigs standing, one write every 10 frames, 12 writes)

| Write on one live rig | Rebuild each |
| --- | --- |
| Mesh `Transparency`, the rig anchored at the origin with every other | 6.8-8.6 ms |
| The same, its MeshPart 16 or 64 studs off | 7.1 ms |
| The same, 256 studs off | 0.12-0.62 ms |
| The same, 1024 or 5000 studs off | 0.12-0.21 ms |
| The same, the rig in a Model or Folder of its own beside the others (same spot) | 6.7 ms (no split) |
| A new rig parented at the origin / 5000 studs off | 6.8 / 0.15 ms |

- **Skinned meshes are clustered by where their part is anchored**, not by where their bones draw them, nor by their
  parent. Rigs within ~256 studs of each other share one cluster.
- **One rig a home was dearer at rest**: 250 clusters made the engine's per-cluster work grow (`Fill tiled casters`
  0.09 -> 0.30 ms, `performUpdateCoordinateFrame` 0.08 -> 0.23 ms a frame). 16 a home kept both at the single
  cluster's level, with rebuilds of ~0.9 ms.
- Parked, disabled ParticleEmitters cost nothing: unparenting the 577 parked under Terrain changed no effect timer.
- Coins (each a part with two Trails and an emitter, up to 90, moved by one `BulkMoveTo`) cost less than this
  machine's run-to-run noise: a run with none was not faster.

## The frame now (Studio, 255 bodies, 12 killed and 12 arriving a second, ~7 ms)

| Main thread | ms a frame |
| --- | --- |
| UI drawing (`Pass2d`, `Prepare2dWindow`, `fillGuiVertices`, layouts, the UI pass) | ~2.1 |
| of which `HudLive` (ability column, items, Gold counter, wave plate, event panels) | 1.0 |
| Client Luau (`Script_Client` ~1.0, `UiClock` ~0.3) | ~1.5 |
| Lighting (`ShadowMapSystem::updatePerform` 0.39) | ~0.45 |
| Render (`RenderView`, `Present`) | ~0.8 |

The GPU took 2.0 ms at Studio's 1717 x 806 viewport (about 5 ms at 1440p, 12 at 4K).

Client Luau by entry (script profiler): EnemiesController's step ~0.7 ms a frame, UI (vide) ~0.15, HUD ~0.15, coins
~0.2, weapons ~0.1, damage numbers ~0.1.

## Round 2 (same day): the live HUD split, small Luau costs

| Change | Where | Before | After | How it was checked |
| --- | --- | --- | --- | --- |
| `HudLive` split: the items, the ability cards, the ultimate (card, charge bar, CHARGE NOW) and the Gold counter each in a root of their own; `HudLive` keeps the wave, the event panels and Down | `HudController`, `Shop.Abilities` (two frames), `AbilityColumn.Build` (returns the cards and the ultimate's pieces apart; the range draws both), `Hud.story` | any animating piece laid out all ~230 elements | each lays out its own: items 43, ultimate 37, Gold 31, wave 62 only when it changes; the ability cards (~50) calm | `ucen`; in-game screenshot; the pad's item lookup now `FirstIn("HudItems")` |
| The local character's entity cached, looked up again only once it is gone | `CharacterController.GetLocalCharacterId` | the damage numbers walked the players and built a jecs query every frame | one `World:contains` | reasoned: `WorldRef:Nuke` deletes the entity with its character |
| A health bar's spent chips and gone flash read no clock (peeked at untracked) | `BarJuice.Chips`, `BarJuice.Lights` | every chip of every past blow re-evaluated every frame (4.3 ms a second of the UI clock) | only flying chips and a live flash | `Hud.story` Hurt filmed in rur: the chips fly off the cut and the bar flashes as before |

The UI's 2D cost read 2.0 ms against 2.1 before the split: the readings move by 0.1 ms, and ~1.5 ms of it is the fixed
2D pass over everything shown. The split matters most where layout is dearest (a phone).

Looked at and left alone, with why:
- Native codegen (`--!native`) on `inertialBlend`, `coinFlight`, `thrownPieces`, `GunsCore`: a few hundredths of a ms
  a frame at most, under this machine's noise, and `GunsCore` also runs on the server (native budget).
- The aim assist's pass (`WeaponController.gatherAim`, ~0.08 ms a frame over 255 bodies): already one pass, projecting
  inline instead of an engine call per body.
- Hidden panels whose closures still run on the UI clock (the event panels, the rest panel, the helicopter's and
  cutscene's overlays): ~5 ms a second together, ~0.03 ms a frame.
- With the trigger held into the crowd the frame was ~9.9 ms here: the shots' particles (~0.9 ms across the emitter
  timers) and more kills, so more arrivals and home rebuilds (~0.45 ms).

For the user to decide (they change a look):
- An arrival's fade still rebuilds its home each frame for 0.5 s: ~0.1 ms a frame in a steady fight, 17.8 ms over a
  whole 255-body wave opening. The climb out of the ground (Plan.md) would take it to 0; it needs a clip authored for
  it (MonsterR6's `Spawn` comes from a reference pack, starts in a T-pose and moves the root).

## Method and traps (each cost a wrong reading)

- **The Studio window must be on screen.** On a hidden desktop Studio drew one frame in five (`Prepare` n 0.2 a frame)
  and every capture was meaningless. `bspc desktop -f <id>` showed it on the second monitor.
- **The machine must be quiet.** A Blender render on 19 cores doubled every timer at once; check `uptime` before a
  timing run. Even quiet, a frame's mean wanders by 1-1.5 ms between runs of the same code: compare targeted timers,
  rebuild totals and p99, never two means alone.
- **A game script cannot write `RenderFidelity`**; `execute_luau` can (it runs with plugin rights), so a probe there
  that writes it proves nothing about the game.
- **The script profiler's JSON**: a node's `NodeIds[i]` is reached by calling `FunctionIds[i]`; the function is on the
  edge to the child, not the node. Reading `FunctionIds[1]` as the node's own function put the time on the wrong
  functions.
- **The log history keeps a few hundred lines**: a long capture is kept in a StringValue
  (`ReplicatedStorage.PerfResult<tag>`, client side) and read back.
- **Wave spawns do not keep a crowd full** against 12 kills a second (29 bodies drawn in one run): the bench pauses
  the waves and kills and spawns itself (`cycle`).

## The harness

`harness/run.py` drives the Game Studio through `tools/studio_mcp.py` (a playtest must be running):

| Command | What it does |
| --- | --- |
| `bench <tag>` | the driver parented, god, M249, 255 bodies, 12 killed and 12 arriving a second, then `prof` and `reb` |
| `burst <tag>` | the arena emptied, then a capture while 255 bodies arrive (`KIND=reb` for rebuilds) |
| `prof <tag> [frames] [top]` | `profile.client.luau`: self and inclusive ms a frame per timer and thread; `ROOTS=a,b` adds their children |
| `reb <tag> [frames]` | `rebuilds.client.luau`: FastCluster rebuilds frame by frame beside what happened to the rigs |
| `exp <tag> <action>` | `cluster-exp.client.luau`: one write on a rig, 12 times, and the rebuilds it cost |
| `sprof <tag> [s]` | `scripts.client.luau`: ScriptProfilerService, self time per function and per entry point |
| `ucen <tag> [frames]` | `uicensus.client.luau`: per GUI root (HudLive per piece) its shown elements and frames written |
| `do "<command>"` | the driver (`driver.server.luau`): `god`, `hold <gun>`, `crowd n min max`, `cycle rate s`, `churn rate s`, `wave n`, `boss <name>`, `clear` |

`compare.py <tag> ...` prints the render timers of several captures side by side. `emitters-exp.client.luau` and
`uiroots-exp.client.luau` are the two one-off experiments above. Raw captures are the `raw-*.txt` files.
