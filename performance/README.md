# Rendering performance investigation

Everything measured in Roblox Studio on **2026-08-06**, in the `Game` place, against the real `Roach` / `Slug`
rigs and a purpose-built skinned `Test` / `Skeleton` mesh.

**Verdict: keep the current architecture.** Bugs authored as Parts wearing SpecialMeshes, driven by writing
`Motor6D.Transform`, beat every alternative tested on the axes that decide this game. The decisive one is the
vacuum stretch: it is nearly free today and effectively impossible on a skinned mesh.

---

## Contents

| File | What is in it |
| --- | --- |
| [METHODOLOGY.md](METHODOLOGY.md) | How the harness works, and **every measurement trap hit along the way**. Read before trusting or extending any of this. |
| [01-billboards-vs-motor6d.md](01-billboards-vs-motor6d.md) | BillboardGui-on-Attachment vs Motor6D + Part |
| [02-bone-vs-motor6d.md](02-bone-vs-motor6d.md) | `Bone.Transform` (Ballarc's scheme) vs `Motor6D.Transform` |
| [03-meshpart-on-motor6d-cliff.md](03-meshpart-on-motor6d-cliff.md) | The MeshPart-in-a-Motor6D-assembly collapse, and what it is *not* |
| [04-specialmesh-vs-meshpart.md](04-specialmesh-vs-meshpart.md) | Does Part+SpecialMesh hit that cliff? (No.) |
| [05-animation.md](05-animation.md) | Procedural `BugGait` vs a per-entity `AnimationTrack` |
| [06-color-transparency-fastcluster.md](06-color-transparency-fastcluster.md) | `SurfaceAppearance.Color`, `Part.Color`, `Part.Transparency` vs Roblox's FastCluster claims |
| [07-scale-size-and-the-vacuum-stretch.md](07-scale-size-and-the-vacuum-stretch.md) | `MeshPart.Size`, `Model:ScaleTo`, `SpecialMesh.Scale`+`Offset` |
| [08-spawn-despawn.md](08-spawn-despawn.md) | Pooling cost: skinned mesh vs Part rig |
| [09-skinned-ceiling.md](09-skinned-ceiling.md) | Where skinned meshes actually stop working, and why the earlier answer was wrong |
| [10-bonegrid-many-per-mesh.md](10-bonegrid-many-per-mesh.md) | Packing 100 entities into one skinned mesh - moves the ceiling ~4-8x |
| [11-packing-sweet-spot.md](11-packing-sweet-spot.md) | **How many per mesh? 25-50, not 100** - corrects doc 10 |
| [12-bugpack-animation.md](12-bugpack-animation.md) | Animating packed bugs: engine Animator vs bone writes in code |
| [13-damage-flash-tint-vs-highlight.md](13-damage-flash-tint-vs-highlight.md) | The white damage flash: `SurfaceAppearance.Color` vs five ways of driving a `Highlight` |
| [14-enemy-spawn-with-highlight.md](14-enemy-spawn-with-highlight.md) | What it costs to spawn and despawn enemies that carry a `Highlight`, and how many fit in one frame |
| [17-fastcluster-rebuilds.md](17-fastcluster-rebuilds.md) | **What rebuilds a body's FastCluster, measured in this game (2026-12-07)**: glow inside a Humanoid's model (avatars, held tools, first person) vs outside it, ViewportFrames, size writes on copies, and an enemy crowd's destroy / spawn / park / Transparency costs; the LibMP probe's method and every trap. Why worn and held models live outside the character and enemy rigs are reused |
| [18-hidden-ui-gestures.md](18-hidden-ui-gestures.md) | **Hidden UI that keeps animating (2026-12-08)**: the classes screen's tab switches dealt every hidden panel in again on the shared clock, and each UIScale write re-capped every label and re-snapped every stroke under it. A clock per drawn thing (`Parts.WhileOn`) halves the hitch; the script profiler's method. Round 2: joint `C0`/`C1` writes solve the whole body assembly (4.7 us vs 0.23 for a Motor6D's `Transform`), so worn pieces move by `Transform` (joints 309 -> 48 ms in 4 s); jabby only in Studio; scrollbars no longer force layouts |
| [19-actors.md](19-actors.md) | **Actors (Parallel Luau), measured on the PC and the phone (2026-12-21)**: the frame waits for parallel work, so only cutting a job shortens it and several Actors make a cut job finish sooner; what is handed back is copied, so a worker writes its result itself. Twelve looks painted at once on the phone: 4.4 s -> 1.1 s. How to build one here, and what makes a good job for one |
| [20-phone-findings.md](20-phone-findings.md) | **What the phone's rounds of 2026-12-25 to 12-29 found**: what a frame goes on, what helped and by how much, what did not, the freezes that are Roblox's, the traps, what is open. Start here for the phone |
| [bench/LOOP.md](bench/LOOP.md) | The diary of those rounds, run by run |
| [ingame-2026-12-12/](ingame-2026-12-12/RESULTS.md) | **Under 60 fps in a match (2026-12-12)**: every enemy rig was anchored at the origin, so the engine made the whole crowd one FastCluster and every arrival's fade, new rig or destroyed rig rebuilt all 255 (8-9 ms, a third of a fight's frames). Skinned meshes are clustered by where their part is anchored; rigs now stand at homes 1024 studs apart, 16 a home (~0.9 ms a rebuild, p99 18.7 -> ~9 ms). The calm HUD root no longer holds the ability column. The LibMP / script-profiler harness that found it, and the frame as it stands |
| [crowd-740-2026-12-18/](crowd-740-2026-12-18/RESULTS.md) | **740 bodies with the hit flash kept (2026-12-18)**: the user's plan (200 rigs owning a Highlight worn by the nearest bodies, swapped by `Root.Transform`) rebuilds nothing at 5 swaps a frame and costs what 740 plain rigs do; re-aiming a pooled Highlight is free only on a body that is its own cluster (a Humanoid each, or a rig alone), whose 740 clusters cost ~2 ms a frame at rest, and on shared homes rebuilds ~2 homes a frame (frame doubled). On the phone (2026-12-20) the swap holds too; what 740 costs there is the GPU drawing ~3x the triangles (median frame 51 -> 58-64 ms) |
| [load-2026-12-13/](load-2026-12-13/RESULTS.md) | **Joining a run (2026-12-13)**: the join sends 721 KB of instance data, but **every Sound in the DataModel fetches its audio on its own**, so all 2,397 under ReplicatedStorage (~36 min of audio) download at every join and are let go again as the engine needs room; so every Sound now ships with no `SoundId` and `SoundsCore` fills it in as it is warmed, looked up or played (2,397 -> 566 at the join, Studio's Sounds memory 556 -> 165 MB). `warmAssets` holds only what comes next (held and next ladder step, the events in play, the next boss). The join probe |
| [16-shell-ripple-mechanism.md](16-shell-ripple-mechanism.md) | The Core shell's impact ripple: a panel lattice on `Motor6D` vs `EditableMesh` vertex displacement, at four resolutions. **Every EditableMesh limit worth knowing is here** |
| [15-luau-idioms.md](15-luau-idioms.md) | **Not a rendering investigation.** Every Luau performance rule in `CLAUDE.md`, checked against [luau.org/performance](https://luau.org/performance) and then measured. Two rules were wrong |
| [optimization-2026-11-26/](optimization-2026-11-26/RESULTS.md) | **The in-game optimization loop, measured offline** (ree, rur, ror) with every harness: a boss no longer widens the crowd's collision queries, shots skip bodies off their line and pierce in one pass, sparks stretch through a mesh, the HUD's breathing has its own clock, springs back to 0 settle. Round 2 ports Ballarc's crowd tricks: animation distance and cap (Animator step 0.34 -> 0.25 ms in Studio at ~230 bodies) and far send tiers (-75% stream bytes for a crowd away from the camera). Round 3 splits the HUD into three ScreenGuis (-64% of its relayout, rur pixel-identical) and scales the animation limits with the graphics level; round 4 delta-encodes positions (-33% bytes among a crowd, -83% away from it). Also the tools' blind spots found on the way, a Studio census of UI writes, and the maps' part counts |
| [bench/](bench/README.md) | **The benchmark of everything (2026-12-17)**: every screen, gun, ability, enemy, boss move, event and place in one run, on a PC or a phone, its cases taken from the game's own lists. Its first finds: screens rebuilt on every open and fades that moved their content back and forth (the shop's open 147 -> 31 ms, its shut 71 -> 27) |
| [assets/](assets/) | The `BoneGrid100` skinned mesh and the Blender script that generates it |
| [scripts/](scripts/) | Archival copies of every benchmark LocalScript, as run |

---

## Bone vs Motor6D, side by side

### Per-frame operations

| Operation | Motor6D + Part rig | Bone + skinned mesh | Winner |
| --- | --- | --- | --- |
| Position + rotation (raw write) | `Motor6D.Transform` 86ns | `Bone.Transform` 79ns | Bone, marginally |
| Position + rotation (frame @4800) | 6.09ms median | 4.59ms median | **Bone** |
| Colour | +4.8-6.6ms per 9000 parts (~0.6us each), bounded | free (-0.6ms at 2400) | **Bone** |
| Transparency, staying transparent | free at 4500 parts, **~1000ms stall** at 9000 | free (-0.65ms at 2400) | **Bone** |
| Transparency, crossing 0 | same threshold cliff | +34.6ms at 2400 (~15-19us each), bounded; **in a crowd every write rebuilds it, ~3-4 ms (doc 17)** | **Bone** |
| Uniform scale (`Model:ScaleTo`, 40) | +1.5ms engine (~73us/model) | **+42.9ms**, full rebuild | **Motor6D** |
| Size (`Part.Size` / `MeshPart.Size`) | via ScaleTo, ~73us/model | **~43ms fixed**, for even one write | **Motor6D** |
| Non-uniform deform (the vacuum stretch) | +0.05ms for 40 | **not possible** | **Motor6D**, decisively |
| Skeletal animation | ~1.3us/entity, on the Luau thread | ~0.14us/entity, **zero Luau** | **Bone** |

### Per-entity structure and lifecycle

| Property | Motor6D + Part rig | Bone + skinned mesh | Winner |
| --- | --- | --- | --- |
| Instances per entity | 12 (slug) / 27 (13-part roach) | 3 | Bone |
| Render cost @2400 entities | 19.14ms (6-part slug) | 4.06ms | **Bone** |
| Spawn cost | ~3.8-4.6ms each | ~1.4-1.7ms each | **Bone** |
| Despawn tail @2400 | 2562ms excess, 2322ms worst frame | 666ms excess, 522ms worst | **Bone** |
| Demonstrated ceiling | stable at 4800 (162 FPS); **limit never found** | **~4800.** Clean to 4800 (5.60ms med, 6.80ms p95); tail breaks at 6000 (p95 212ms); median breaks at 7200 (44.77ms) | **Motor6D**, with a caveat - see below |
| Engine spatial queries | **work** - `Part1.CFrame` tracks the Transform | **broken** - MeshPart stays at origin | **Motor6D** |
| Per-limb control (colour, alpha, deform) | yes, per part | no, one value per entity | **Motor6D** |

Bones win most individual rows and lose the two that decide the architecture. Note that the two biggest bone
wins - render cost per entity and churn - are really **part-count** wins, not mechanism wins: one skinned animal
is 1 part where a roach is 13.

### On the "demonstrated ceiling" row

This row is **asymmetric evidence**, not a measured comparison. What was actually established:

- **Skinned has a real ceiling, and it was bisected in [09](09-skinned-ceiling.md): ~4800.** Clean to 4800
  (median 5.60ms, p95 6.80ms), tail breaks at 6000 (median still 6.68ms but p95 **212.73ms**), median breaks at
  7200 (44.77ms), uniformly dead at 8400 (226ms). The mechanism was not identified, but the stall duration is
  constant (240-253ms) across counts while its *frequency* climbs, which looks like a fixed-cost operation
  recurring more often rather than work growing with entity count.
  - An earlier draft said "collapses between 4800 and 7200" based on a 164ms median at 7200. That number was
    inflated by build contamination - 7200 skeletons is ~10s of build CPU against a 2s settle. With a proper
    settle it is 44.77ms. The ceiling was real but placed too high.
- **Motor6D's ceiling is unknown.** It was stable at 4800 entities (162 FPS, median 6.09ms, p95 7.15ms) and was
  never pushed higher. "Motor6D wins" here means only "the skinned path has a demonstrated limit and this one
  does not, within what was tested".

**Do not read this row as "Part rigs have smoother frame times".** An earlier draft of this file claimed skinned
scenes threw worse outlier frames (244-618ms) at 2400-4800. Those maxima are real but they are **not**
skinned-specific:

- On p95 at 4800 the bone is *better* than Part+SpecialMesh (9.25 / 9.80ms vs 12.01 / 11.90ms).
- Part rigs hitch just as hard - the slug move-only control threw a **1607ms** worst frame, and Part+SpecialMesh
  threw 923ms and 890ms in pass 2 of the same run where it showed 14ms in pass 1.

Those are build and teardown churn leaking past the settle window (METHODOLOGY trap 6), and both paths do it.
Judge tail behaviour by p95, not by the `worst` column.

---

## Decisions this supports

1. **Do not migrate bugs to skinned MeshParts.** The vacuum stretch is +0.05ms today for a 40-bug grip and
   ~43ms on a skinned rig, where the only lever is `MeshPart.Size` and it triggers a near-fixed rebuild.
2. **Keep authoring bugs as Parts wearing SpecialMeshes, not MeshParts.** A MeshPart inside an unanchored
   Motor6D assembly falls off a cliff at scale (2.5-16 FPS, p95 frame times of 1.2-1.6 **seconds**). Part rigs
   do not. The `CLAUDE.md` note about this is load-bearing for a second reason beyond the deform.
3. **Keep parking bugs at `FAR_AWAY_CFRAME` instead of fading them.** `Part.Transparency` on Part rigs is free
   at 4500 parts and costs ~1000ms stalls at 9000. The comment in `BugsController` justifies parking on
   instruction count; the real reason is far stronger.
4. **Keep `ObjectPooler`.** One skinned mesh costs ~1.4ms to spawn and one slug rig ~3.8ms - a third to a whole
   frame per bug at 240fps. Pooling is a requirement, not an optimisation.
5. **Billboards are not an upgrade.** ~1.8x more non-script frame time per entity than a Motor6D part, despite
   a cheaper update loop in raw Luau.

## Open threads

- **`CollisionFidelity` is the leading unconfirmed hypothesis** for both the MeshPart-on-Motor6D cliff and the
  `MeshPart.Size` rebuild. A LocalScript cannot write it (needs Plugin capability), so it was never tested.
  To close it: set `CollisionFidelity = Box` on the template in edit mode, re-run
  [03](03-meshpart-on-motor6d-cliff.md) and [07](07-scale-size-and-the-vacuum-stretch.md), then set it back.
- **`BugGait`'s header argument against AnimationTracks is wrong on cost.** A per-entity Animator costs
  ~0.14us/entity and zero Luau time; the LUT costs ~1.3us/entity on the Luau thread. The conclusion (keep the
  LUT) still holds because a skinned mesh loses the stretch - but the stated reasoning does not match measurement.
- **A repro case for Roblox exists** for the remaining `Part.Transparency` rebuild time; staff explicitly asked
  for one. See [06](06-color-transparency-fastcluster.md).
