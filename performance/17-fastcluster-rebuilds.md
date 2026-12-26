# FastCluster rebuilds: what makes a body redraw from scratch (2026-12-07)

**Question.** The Gargoyle's Shatter lagged, and the MicroProfiler showed `updateInvalidatedFastClusters` /
`FastCluster::updateGeometry`. What invalidates a cluster, what does it cost, and which of the game's writes did it?

**Answer.**
- **What is one cluster:**
  - A model holding a **Humanoid** (switched off or not) is one FastCluster.
  - So is a group of **skinned meshes** standing near each other: three statues, or a crowd of enemy rigs.
- **What rebuilds it:** a write that changes how any part of it is shaded or shaped rebuilds all of it, on the frame
  after the write.
- **What it costs:** what is in the cluster.

| Cluster | One rebuild |
| --- | --- |
| A lone glowing mesh | 0.43 ms |
| A bare avatar | 0.23-0.46 ms |
| An avatar with a full worn set | 1.9 ms |
| Three statues | 1.4 ms |
| 60 enemy rigs | ~4 ms |

- **What it changed:**
  - The game's moving glows (worn pieces, held weapons, first person's gun, the back gun, the statues) now live
    outside any Humanoid's model.
  - Enemy rigs are parked and reused instead of destroyed.

Probe: [`scripts/fastcluster-probe.luau`](scripts/fastcluster-probe.luau). The reasoning and each fix are in VFX.md
section 76.

---

## Method

LibMP (`require("@rbx/LibMP")`, Studio's own MicroProfiler from Luau) is run in a playtest's Client through the
Studio MCP's `execute_luau`:
- Every `FastCluster::updateGeometry` exit is counted per frame.
- 12 writes of the property under test are made, one every 10 frames.
- A write that rebuilds shows a rebuild a fixed one or two frames after each write: 12 of 12.

Each rule below cost a wrong reading first:

- **Run it in a `task.spawn` and print tagged lines.** A client `execute_luau` that yields at all loses its answer
  ("Target is not reachable"). Read the lines back with calls that never wait (`LogService:GetLogHistory()`).
- **The Studio window must be drawing the scene.** Hidden or behind another window, Studio prepares one frame in four
  (no `SceneUpdater::UpdatePrepare`), and nothing is rebuilt or counted. Edit mode draws no world.
- **Window the capture by the frames asked for, from the end.** Take the last `frames + 12` the profiler kept,
  counted back from `GetFrameIdMax()`. A window that ended on the profiler's own last frames read 3 of 12 where the
  truth was 12 of 12.
- **Raise the profiler's memory, and keep it small.**
  - In the Game place a fight logs so many timers a frame that the default buffer kept 2 of 240 frames. Every window
    read 0, with the window in front and focused.
  - `SetMemTargetMB(1500)` hoarded frames until the place ran at 7 fps.
  - `SetMemTargetMB(300)` kept every frame, with the profiler switched off between windows.
  - Check `GetFrameIdMin()` against the window's first frame.
- **Start with a control.**
  - A glow write on a mesh in a fresh Model holding a Humanoid must read about 12 of 12. Run it before trusting a 0.
  - The surface must have an emissive mask (`EmissiveMaskContent`).
- **Clear the scene of steady writers.** Take worn pieces off (their folder's Parent nil) or anything else glowing
  in a Humanoid's model, or their rebuilds every frame drown the write under test.
- **Reading a capture stalls Studio, the server included.** A server script driving a test counts `Heartbeat`s, never
  seconds. Its milliseconds are inflated too: with the profiler capturing a fight, the place ran at 18-20 fps against
  150-240 without. Trust counts and ratios, not a fight's milliseconds.
- **An uncached jecs query is spent after its first loop.** A probe script that kills or reads bodies from one query
  object kills nothing the second time: build the query each time, or `:cached()` it.
- **Know who else is in the Studio.** Another session can stop or restart the playtest under you (`ListAgents`).
- **ror, ree and rur do not emulate FastCluster rebuilds.**

## Glow (`SurfaceAppearance.EmissiveStrength` / `EmissiveTint`), 12 writes each

| Where the glowing mesh is | Rebuilds |
| --- | --- |
| Loose in a Folder, or in a plain Model | 0 |
| Welded to another part in a Folder | 0 |
| In a Model rigged with a Motor6D, or with an AnimationController and Animator | 0 |
| In a Model holding a Humanoid, anchored, no joints | **12** |
| In the player's character, welded (the avatar with its worn set) | **12**, 1.9 ms each |
| Same, the Humanoid's state machine off, or Ballarc's ControllerManager setup | **12** |
| **Welded to the character, parented in a Workspace Folder** | **0** |
| A held Tool's model in the character (the Laser Cannon's breath) | **9 of 10** writes, 0.23 ms each |
| The same model moved to `Workspace.HeldLooks`, still on the Handle's Welds | **0** |
| First person's gun inside the viewmodel's Humanoid model | **14** for 13 writes |
| The gun beside a nested `Arms` Model that holds the Humanoid | **0** |
| An avatar copy in a ViewportFrame's WorldModel, the glowing piece inside it | 12, 0.38 ms each |
| The same piece beside the copy, in the WorldModel | **12**, 0.15 ms each: a viewport rebuilds anyway |

Free in the character: `SurfaceAppearance.Color` and a Weld's `C1` (how worn tails, jaws and fingers move).

Without a Humanoid, Roblox draws no classic Shirt, Pants or face on an R6 body (seen in Studio), so removing it is not
an option for a player's body. Moving what glows out of the model is.

## Size, 12 writes each (an avatar copy anchored in the Workspace)

| Write | Rebuilds |
| --- | --- |
| `Size` of its Torso, the worn set copied in (copyCharacter's "Equipment") | 12, **2.05 ms** each |
| `Size` of a worn piece inside it | 12, 2.05 ms each |
| `Size` of its Torso, the worn set moved beside it | 12, 0.28 ms each |
| `Size` of the worn piece beside it | **0** |

**A machine of rigid MeshParts (2026-12-16)**, Game place, the Client, each built by its own module and anchored 40
studs in front of the camera, 12 writes each:

| Write | Rebuilds | The write itself |
| --- | --- | --- |
| Drop pod (`dropPodRig`, 24 MeshParts on Welds and Motor6Ds), `Model:ScaleTo` 1 <-> 0.5 | **0** | ~490 us |
| The same pod's Heart moved (every part rides it) | 0 | ~40 us |
| Gem drill (`gemDrillPieces`), `ScaleTo` 1 <-> 0.5 | 1 (a stray, at no write) | ~290 us |
| Control: the drop pod with a Humanoid put in its Model, `ScaleTo` | **13** | 7.5 ms of rebuilds in all |

- A machine outside any Humanoid's model resizes without a rebuild, but `ScaleTo` is 7-12x a move of the whole thing.
- So what flies off into the sky shrinks by distance instead (`Client/Utils/skyExit`): pushed along the camera's line
  through its middle, drawn the same on the screen for the price of the move its climb makes anyway.

## An enemy crowd: 60 Walker rigs walking, Game place, 12 actions 10 frames apart

| Action on one rig | Rebuilds | Each |
| --- | --- | --- |
| `:Destroy()` | 13 | ~4.6 ms |
| A new clone parented (a spawn) | 43 | 3-4 a spawn |
| Root.Transform parked 2^24 studs away, its tracks `Stop(0)` | 1 | (the window's stray: a quiet crowd read 1) |
| Root.Transform put back, its walk played | 0 | |
| Highlight `FillTransparency` 1 -> 0, `Enabled` false | 0 | |
| AnimationController destroyed, or a new one with an Animator added | 0 | |
| **Mesh `Transparency` 0 -> 1, 1 -> 0.5, 0.5 -> 0** | **12, 15, 12** | ~3-4 ms |

- **Transparency on a skinned mesh in a crowd rebuilds on every write**, not only when crossing 0. Doc 06 had it as
  15-19 us a crossing, measured on a lone mesh. An arrival's fade rebuilds the crowd every frame it runs.
- **An Animator whose tracks were all stopped with fade 0 writes no bone**: a bone set by hand stayed set 5 frames on.

**What was done with it** (`EnemiesController`, `retireRig` / `parkRig` / `evictParked`):
- A rig done with its body is parked and taken back by the next body of its type, as Ballarc's enemies are.
- Checked: 60 killed, then 60 spawned, made **0 new rigs**, with no errors and the bodies whole and upright. Windows of
  132 frames with bodies dying and none arriving read 0 rebuilds.
- A parked rig keeps its Highlight, so it holds one of the 255 slots and gives way first.

- **Why one rig's write rebuilt the whole crowd (2026-12-12, [ingame-2026-12-12](ingame-2026-12-12/RESULTS.md))**:
  skinned meshes are clustered by where their part is anchored, and every rig was anchored at the origin. A rig 1024
  studs from the others rebuilt in 0.13 ms; in a Model or Folder of its own at the same spot it still rebuilt all.
  Rigs now stand at homes 1024 studs apart, 16 a home.

## A rebuild of 45 to 180 ms in the cave: jointed parts in no Model (2026-12-24, 25)

- One `Skeleton::buildSkeleton` a rebuild, about once a second: 22 to 33 ms in the cave's missions, 96 to 180 ms from the Red or the Spider Queen's
  fight on, more as the run goes on, still with her gone and with nobody moving (`runs/2026-12-25_0138-game-safe-cave.json`: `idle/stand` 173 ms).
- **It was `motorParts`' pieces, by how many there are in the world, parked ones too**: each pool had them loose in a Folder. **In one Model a pool
  (inside its Folder) they rebuild in 1 ms.** The drill's landing played over and over in one playtest (`mission clear`, `nextwave`, `mission drill`)
  with about 1,460 pieces, the same ones moved between the two live, the longest `buildSkeleton`:

  | Loose in their Folders | In Models |
  | --- | --- |
  | 45, 45, 48, 52 ms | one a pool: 0, 0, 1 ms; 48 pieces each: 1 ms; 48 each with a Humanoid: 1, 1 ms |

- **The rule: jointed parts (Motor6D) that stand in the world by the hundred are in a Model, never straight in a Folder or Workspace.**
- No help, tried first: the bases in homes of 64, 1024 studs apart; the parked pieces apart; both, set while out of the world; the parked ones at
  `Transparency` 1. Only being out of the world did.
- **Only read it with `SceneDrawcallCount` moving**: a hidden window repeats one number and rebuilds nothing, which reads as a cure.

## Moving and hiding a skinned mesh (2026-12-17)

Game place, the Client in a running match (a quiet window read 3 rebuilds in 60 frames: the match's own), six
`Mummy2` rigs anchored side by side 30 studs in front of the camera, 12 writes on one, 10 frames apart:

| Write | Rebuilds |
| --- | --- |
| Control: mesh `Transparency` 0 <-> 0.5 | 17 (12 on the writes) |
| The model's `PivotTo`, 1 stud across | **2: noise** |
| The model's `PivotTo`, 30 studs down and back | 11, half of them on the writes |
| Mesh `LocalTransparencyModifier` 0 <-> 0.5, and 0 <-> 1 | **14 and 14: every write, as Transparency** |

- **A skinned mesh moved a little each frame rebuilds nothing** (a Lich guard gliding, a statue sinking): no need to
  drive such a prop by its root bone. A jump of tens of studs may rebuild, so parking a prop far away for reuse
  costs about what cloning a new one does.
- **`LocalTransparencyModifier` is no way round it**: a scene camera fading enemies out of its shot rebuilt each home
  every frame of the fade. `clearView` now fades enemies in 4 steps (rigid pieces stay smooth).
- **The window must be in front**: two earlier runs with Studio hidden read 0 everywhere, the control too.

## A fight, Game place (the T-Rex, ~160 bodies, the Gargoyle's abilities)

- No glow, colour or tint write rebuilt anything.
- Every rebuild came with bodies arriving: their fade, and new rigs while the parked ones ran out.
- With the crowd standing and nothing arriving: 0 in windows of 132 frames.

## What each finding changed (the rules are in CLAUDE.md)

- **Worn pieces, class marks, auras' parts, the lobby's back gun:** drawn in `Workspace.WornLooks/<player>`
  (`GlobalClient/Utils/wornLooks`), welded to the body.
- **A held Tool's model:** drawn in `Workspace.HeldLooks`, on the Handle's own Welds (`wornLooks.Hold`); the Tool and
  Handle stay in the hand.
- **First person:** the Humanoid holds only the arms, in an `Arms` Model.
- **Statues:** their glow is a PointLight. Every Bone is added before parenting.
- **Enemy rigs:** parked and reused. The arrival's fade is to be replaced by a climb out of the ground (Plan.md).
- **The lobby's stage copy (2026-12-08):** the classes, equipment and cosmetics screens' avatar copy kept its worn
  pieces in an `Equipment` folder inside the copy, so inside its Humanoid's model. The Phylactery's flame flickers by
  writing its `Handle.Size` every frame, and that rebuilt the whole dressed copy every frame the screen was up: 123
  of 132 frames, ~2.2 ms each. Moved beside the copy live: 131 to 9 rebuilds in 132 frames, the pieces still welded.
  The folder now lives beside the copy (`classAvatar.WornFolder`, the copy's `wornLooks` folder): 0 rebuilds in 132
  frames, on the classes tab and with a second class's copy waiting hidden (control, the folder put back: 33).
- **Left as measured:**
  - The ViewportFrame stages (0.38 ms a glow write while a screen is up).
  - The Decoy's resizes (~0.3 ms: it strips the worn pieces first and keeps the Humanoid for the clothes).
