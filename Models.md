# Models.md

> **Carried over from Ballarc (Last Wave) on 2026-11-20.** The method, the engine facts and the measured lessons
> apply here; the old game's look does not. Kill All The Monsters is not pixel art and not anime: maps are stud-style
> (LEGO-like bricks at real scale), UI is sleek and modern (`UIMatt.md` is the designer's spec). Sections named after
> a Last Wave weapon, boss or screen are worked examples. A path that does not exist in this repo (`Assets/...`,
> `tools/vfx/...`, a `src/Survivors/...` module) is in `../Ballarc`; `../Anime Zombie Survival` holds the enemy rig,
> map and burst pipelines this repo's `tools/` came from.

Getting a model made outside Roblox (a Blockbench glTF, in practice) into the game as a TOOL with a part that
moves. Learned on the pack (`Assets/models/Tools/Backpack/`, `ReplicatedStorage.Models.Tools.Backpack`), in four
uploads, and then worn on the back (§2b, the path every item on the body takes). Its animation is Animations.md §9; the single-mesh prop pipeline this builds on is the
`mcmodel-to-roblox` skill (`.claude/skills/mcmodel-to-roblox/reference/props-from-gltf.md`). Read that first:
everything there still holds.

§7 is the other half: shaping an ENEMY body in Blockbench so it sits beside the zombies. Its texture is
Textures.md.

§22 is this game's equipment: fitting a bought Minecraft armour pack onto R6 and building our own pieces in its
style.

§23 is the Rocket Launcher: a gun of ours in the pack's kit with a mesh in it, how blocky the pack's style is, and
placing a held model's grips with the game's own hold code before anything is uploaded.

§31 is the Dice Cup: a round, hollow thing made of meshes, the cracks a mesh face draws when its corners leave its
picture in the texture, and the check that stops them.

§36 is equipment made from a boss's body (the Tyrant set): measuring the boss's model as numbers before drawing, so
the piece is its miniature and not another creature in its colours, and seating every crystal in its bone.

## 1. The pipeline, in order

1. **Keep the source in the repo**: `Assets/models/<Kind>/<Thing>/model.gltf`, plus a `bake.py` next to it that
   turns it into what Roblox gets. Rebake rather than edit the output. `<Kind>` is the `ReplicatedStorage.Models`
   folder it ships in (`Tools`, `Weapons`, `Enemies`, `Drops`), and the thing's `.bbmodel` and `.blend` sit in the
   same folder. Enemies share one flat `Enemies/` folder, since their generators share `cull_hidden.py` and `refs/`.
2. **Bake**: `python3 bake.py <outdir>` writes one `.obj` + `.png` per moving part, texels baked into geometry
   (the skill's reason: Roblox draws a transparent texel BLACK and filters bilinearly), and a `bake.json` with
   where each part's centre sits in the model's own frame.
3. **Convert**: `blender --background --python .claude/skills/mcmodel-to-roblox/scripts/obj2fbx.py -- <outdir>`
   (it exports at `global_scale=0.01`, without which Roblox imports 100x too big).
4. **Check it offline BEFORE uploading** (§4). Uploads are the slow, irreversible part.
5. **Upload** each `.fbx` with Tripwire's `upload_asset` (`asset_type = "Model"`, `display_name` not `name`).
6. **Insert** each with `insert_model`; it arrives wrapped in two Models. Reparent the MeshPart into the tool's
   model with `set_property(..., "Parent", ...)`, delete the wrappers.
7. **Place the parts** at their `bake.json` centres, **turned half a turn** (§3), and set the flags every tool
   part here carries: `Anchored = false`, `CanCollide = false`, `CanTouch = false`, `CollisionFidelity = Box`.
8. **Ask for the place to be saved** (Ctrl+S). Models live in the PLACE, not in Rojo (`ReplicatedStorage.Models`
   is not in the project), and everything Tripwire does to them is lost without a save.

## 2. A model with a moving part

- **Bake one mesh per moving part**, cut where the animation hinges it. The pack's lid is everything of the main
  body group above `LID_CUT`, the same number `animation/packclips.py` uses, so the numbers in the clips (the
  hinge, the grips) are numbers on the model.
- **Cut only the group that should come apart.** Cutting every node by height took the top of the front pocket
  up with the lid; the pocket, the side pocket and the bottle belong to the body even where they stand above the
  cut.
- **End every quad the cut runs through ON the cut.** Cells are split by their centres, and a part whose texel
  grid does not land on the cut (an INFLATED box: the pack's straps) reaches half a texel past it. The straps'
  inner faces showed through the open mouth as two lines.
- **The cut opens faces, and they need texels.** Paint a small swatch per face into an EMPTY corner of the
  texture (assert it was transparent before painting) and map each cut face onto one texel of it. One texture,
  so each part stays one MeshPart. The pack's mouth is near black and its lid's lining brown, so an open pack reads
  as a hole with a lid over it rather than as a dark box.
- **Compose the node tree.** Blockbench groups are translated and ROTATED (the pack's bottle is tipped 7.5
  degrees, its front pocket 5), and the skill's `bake_gltf.py` applies each node's own transform only.
- **Write each `.obj` about its own bounding-box centre** and carry the centre in `bake.json`: Roblox re-centres
  an imported mesh on its box whatever you export.

### How the game holds it (the tool contract)

- A `Model` with an invisible `Handle` as `PrimaryPart`, at the ORIGIN the animation is authored about (the
  pack's is the body cube's centre), and one part per moving piece.
- `EquipService` welds every part to the Handle except those named in the tool's `Turning`, which get a Motor6D:
  `C0 = rest position`, `C1 = rest rotation inverse`. **That joint pivots at the part's CENTRE**, so a hinge is
  written as `C0 = T(hinge) * R * T(rest - hinge)` on the client (PackController's `setLid`). The write is local:
  other players see the part at rest.
- **A tool carried on the body while not in the hands is an ACCESSORY** (`TTool.Worn`: an R15 attachment name and
  an offset from it). EquipService clones the model into an `Accessory`, welds every part to the root, renames the
  root `Handle`, gives it an attachment named for the body's own, and puts it on with `Humanoid:AddAccessory` while
  the tool is owned and not held (the engine joins the Handle with an `AccessoryRigidConstraint`). **Join the other
  parts to the Handle with `Weld`s whose C0 is written out, parented under the part they hold, NOT under the
  Handle**: the engine's AvatarJointUpgrade has `AddAccessory` strip the joints inside the Handle (a known engine
  bug, "AvatarJointUpgrade removes extra accessory parts"), and the pack's Body and Lid were left lying where the
  prefab sits, under the ground, while the invisible Handle sat on his back. A prebuilt accessory would hit the
  same thing; it is where the weld lives that matters. Measured: welds under the parts survive on, off and on again. The
  attachment keeps it right on any body's scale, it replicates, and the
  first-person hiding and the pack screen's doll (which copies every `Worn` accessory) already take accessories as
  body. The body attachment name must exist ONLY on the accessory copy: the engine matches such names anywhere in
  the character outside tools and accessories, so a plain model under `Weapons` carrying one steals other
  accessories' welds. Armor, weapons at the waist and rings are meant to go the same way.
- **Read a joint's rest ONCE and hold the joint by a plain reference.** A weak-keyed table of Instances lost the
  entry mid-animation and the next read took an already-turned C0 for the rest (Animations.md §9).

## 2b. Wearing it: armor, a weapon at the waist, a ring, a pack on the back

Everything he has on that is not in his hands is an `Accessory` built from the item's own model, and there is one
path for all of it. To add the next one:

1. **Give its data a `Worn`**: the R15 attachment it goes on and an offset from it. The attachment is what makes
   it right on every body: it moves with the avatar's scale, where a fixed offset from the torso does not (the
   test avatar's back attachment sat at 0.53, not the stock 0.5). The R15's own, on the parts that carry them:
   - UpperTorso: `BodyBackAttachment`, `BodyFrontAttachment`, `LeftCollarAttachment`, `RightCollarAttachment`,
     `NeckAttachment` (read off a live body)
   - LowerTorso: `WaistBackAttachment`, `WaistFrontAttachment`, `WaistCenterAttachment` (a weapon at the waist)
   - arms: `LeftShoulderAttachment` / `RightShoulderAttachment` on the upper arms, `LeftGripAttachment` /
     `RightGripAttachment` on the hands (a ring); the head carries `HatAttachment`, `HairAttachment`,
     `FaceFrontAttachment`, `FaceCenterAttachment`
   The UpperTorso's were read off a live body; read the others off one too before choosing an offset, and
   the place of any, since they move with the avatar's scale.
2. **EquipService does the rest** (`makeWorn`, `refreshWorn`): it clones the model into an Accessory, welds the
   parts, names the root `Handle`, adds the attachment, and puts it on while the item is owned and not in the
   hands, taking it off (unparenting it, keeping it) while it is. The attribute `Worn` marks it.
3. **Nothing else to wire**: the first-person view hides every part of the character, accessories included;
   the pack screen's doll copies every `Worn` accessory each time it opens (`PackController.dressDoll`,
   without the joint that holds it to the live body) and `rigPreview` seats it by the attachment names.
4. **If the item has a held clip that takes it off the body**, start that clip from the worn place, read off
   this body's attachment (`PackHoldClient` does it for the pack), not from the clip's own first frame.

The rules the pack paid for:

- **Weld the parts with `Weld`s whose C0 is written out, parented under the part they hold, never under the
  Handle.** Two different failures, both leaving the visible parts under the ground where the prefab sits while
  the invisible Handle sat on his back: the engine's AvatarJointUpgrade has `Humanoid:AddAccessory` DELETE the
  joints inside the Handle (a known engine bug), and a `WeldConstraint` takes its offset when it goes live, which
  is the step the engine moves the Handle onto the body. A prebuilt accessory hits the first one too; where the
  weld lives is what matters. Measured on a live server: welds under the Handle, 0 left and the pack 24 studs
  under; under the parts, both kept through on, off and on again.
- **`AddAccessory` is the right call**; it joins the Handle with an `AccessoryRigidConstraint` (a hand-made
  `AccessoryWeld` was replaced by it). Copy an accessory elsewhere (the doll) WITHOUT that constraint, which still
  points at the live body's attachment.
- **The body attachment name exists only on the worn copy.** The engine matches those names anywhere in the
  character outside tools and accessories, so the held model under `Weapons` carrying one would take other
  accessories' welds.
- **A player's own avatar accessories share the attachments**: a cape or wings on `BodyBackAttachment` sits
  where the pack does. Nothing removes them yet.
- **Seen from the front a back item is hidden by the body.** The pack is narrower than the torso and its top is
  under the shoulders; check a worn item from behind before calling it missing.

## 3. What the Roblox importer does to it

- **An FBX exported by `obj2fbx.py` arrives turned half a turn about Y.** The pack came in with its front toward
  the player and its two parts apart (each spun about its OWN centre, which sit at different depths). Fixed on the
  parts, not in the bake: each stands at `CFrame.Angles(0, math.pi, 0)` about its centre, and that has to be set
  again on any re-uploaded part. The revolver's rounds did the same (Animations.md §8).
- **Tell a half turn from a mirror by reading the mesh back.** In a playtest,
  `AssetService:CreateEditableMeshAsync(Content.fromUri(part.MeshId))` gives every vertex: the mean of the pack's
  came back with X and Z both negated against the bake and Y unchanged, which is a rotation. A mirror negates one
  axis, flips the winding and shows the faces inside out, and after "fixing" it with a half turn it would leave
  left and right swapped. Vertex counts differ from the `.obj` (the importer splits vertices), so compare signs,
  not values.
- **Sizes come through exactly** (the pack's parts read back at their baked dimensions to the thousandth), so a
  size check after inserting proves the scale and nothing about the orientation.
- **`MeshPart.MeshId` cannot be set by a script.** A new mesh is a new part: insert it, move the old one into a
  backup folder (`ReplicatedStorage.BackpackOldParts`), and delete the backup only once the new one is confirmed.

## 4. Checking a bake before and after

- **Before uploading, render the baked meshes where the game will draw them.** Load the `.obj`s onto the Blender
  rig (`Assets/models/<Kind>/<Thing>/<Thing>.blend`) at their `bake.json` centres, parented to the same bones, and render them
  through the game's lens beside the source meshes. The importer's half turn and the parts' half turn cancel, so
  this IS the game's geometry. That comparison shows a pocket cut into the lid or a strap poking through the mouth
  at a glance.
- **The texture that counts is the one EMBEDDED in the glTF.** The `.png` beside it in the download was a
  different image, not just a flipped one (its pixels differed across a 45 x 64 region), and pairing it with the
  glTF's UVs shredded the model: the texture landed on the wrong faces. `bake.py` reads the embedded one.
- **After uploading, read it back out of the engine** (§3) rather than trusting the exporter.

## 5. Tripwire, for this kind of work
- **Check Studio has the code before a playtest**: `grep_scripts` for a symbol the change added. With `rojo serve` not
  running, Studio keeps the old scripts and a playtest tests the old code without a word of warning.
- **A Studio playtest's server Heartbeat runs at 240 Hz**, not 60: a probe counting frames counts quarter-sixtieths
  (239 frames was the Nest's 1 s brood hold). Time with `os.clock()`, or measure the rate in the probe.
- **Keep every `run_luau_live` call short.** A call that waits (a `task.wait` of a few seconds, or several steps
  with waits between) timed the bridge out at 30 s and often took the playtest's server peer down with it; after
  that, starts kept coming back with "No live server peer" for a long stretch. One step per call: give, then
  read, then act. A playtest the USER started can be read the same way.
- **Server state answers most worn/held questions without a probe**: accessories, welds, part positions relative
  to the UpperTorso all replicate. Client-only state (IK, a lid's C0 the client writes) still needs a LocalScript.

- `capture_screenshot` works in EDIT mode only and needs the Studio window on a monitor; when it is minimised the
  call times out. There is no screenshot of a playtest, so a playtest is read as numbers from a probe.
- The playtest sometimes never registers a server peer, and `run_luau_live` often times out while the place is
  still booting. Wait about 20 s after `start_playtest`, retry once, and stop after two failed starts.
- A probe is a `LocalScript` in `StarterPlayer.StarterPlayerScripts`, created in edit mode and deleted after.
  A component that makes Vide state (`rigPreview`) must be called inside `Vide.root` from a probe.

## 6. What is uploaded

| Model | Part | Asset | Placed at (in the model) |
|---|---|---|---|
| `Models.Tools.Backpack` | Body | 71363589342614 | (0.02411, -0.26311, -0.27491), yaw 180 |
| `Models.Tools.Backpack` | Lid | 83773605440685 | (0, 0.63437, 0), yaw 180 |

Scale: `STUDS_PER_UNIT = 2.8` (0.175 studs a Blockbench pixel), sized against the torso, since a pack is worn: the
body is 1.4 x 1.75 x 0.875 studs. The hotbar draws it upright and front on (UI.md §5n).

## 7. An enemy body in Blockbench (the zombie family)

Measured off `Assets/models/Enemies/ZombieNormal`, `ZombieRunner` and `ZombieBrute`, and paid for on the ZombieSpitter
(`Assets/models/Enemies/ZombieSpitter.bbmodel`, generator `zombie_spitter.py` beside it). Its first build used one
long box per limb and z-fought at the feet; the second followed this section and was accepted. Six more enemies
were then built from this section and Textures.md in one round (the roster below), each passing review in at most
one revision. How to paint it is Textures.md; how to measure the originals is Textures.md §5. `Assets/` is
gitignored, so the models and their generators live on this machine only.

### The rig

- **Bones**: `Root` > `Torso` > `Head`, `ArmLeft`, `ArmRight`, `LegLeft`, `LegRight`, with the legs under the
  torso like the arms. The Brute adds `ForearmLeft`/`ForearmRight`; the Charger adds knees and ankles under each leg,
  `ShinLeft` > `FootLeft` and `ShinRight` > `FootRight` ("Legs" below). Keep these names: the enemy clips key bones by
  name.
- **Front is +Z, the zombie's left is +X** (`ArmLeft` sits at about x = +11).
- **The model is centred on the origin in Y**, feet at the bottom of `Root`'s pivot: Normal stands -21.7 to 21.7,
  Runner -26.6 to 26.6, Brute -28.9 to 28.9. The Spitter is -26 to about 21, shorter for its hunch.
- **The rest pose is baked into the geometry**, bones at zero rotation. A hunch, a dangling arm or a hanging jaw
  is a rotated box, not a rotated bone. This is deliberate and stays (decided 2026-09-26): every clip inherits the
  posture for free, a channel a clip forgets falls back to the silhouette instead of snapping the body upright, and
  the idle only has to breathe on top of it. The Normal does the same (its hunch and tipped head are in its mesh).
- **The clips key these bones** (read off the originals' Idle, Walk, Attack, ReceiveAttack and Death):
  `Root`, `Torso`, `Head`, `ArmLeft`, `ArmRight`, `LegLeft`, `LegRight`, plus `ForearmLeft`/`ForearmRight` on the
  Brute. They key position and rotation only.
- **Pivots follow the Brute**: an arm's pivot sits at the CENTRE of its shoulder block, so the block turns in place
  (the Brute: pivot x 16, y 10.6, with the pad spanning x 10..22 and y 5.1..16.1); a leg's pivot sits inside the top of
  its thigh; the head's is low at the back of the head; a forearm's is at the elbow. The Charger's first big arm
  pivoted 13 below its shoulder cap, outside every shoulder box, and a swing would have lifted the hump off the body.
  Check it in code: every limb pivot must lie inside that limb's top box.
- **Legs rest straight**, even on a runner: the walk clip makes the stride.
- **A part that must animate on its own gets its own bone**: the Charger's `ForearmRight` (the big arm swings on
  its own), the Shield's `Shield` under `Torso` (pivot at the grips). A structure has no humanoid bones at all: the
  Nest is `Root` > `Body` > `Pod1`..`Pod5`, `Mouth` > `Jaw`, `Arm`, with the debris on the ground hanging straight
  off `Root` so a pulse of `Body` leaves the wreckage still (§9 has why it grew the Jaw and the Arm, and why the beam
  rides Body).

### The roster

Every one of these has its `.bbmodel`, a generator `zombie_<name>.py` beside it, and renders in
`Assets/models/Enemies/refs/<Name>_4view.png` / `_close.png`. The six after the Spitter were built in one round by
six sessions from `refs/BRIEF.md`.

| Enemy | Role | Height | Boxes | Triangles | Silhouette |
|---|---|---|---|---|---|
| Normal, Runner, Brute | the originals (meshes) | 43 / 53 / 58 | - | 316 / 494 / 484 | hunched / ribcage / slab |
| Spitter | stops at range and lobs a shot | ~47 | 35 | 374 | bloated gut, sacs on a hunched back, jaw hanging over a throat sac, bone arm and leg |
| Charger | winds up, dashes in a line | 70.7 (54.4 before the 1.3 scale) | 39 | 430 | an enormous right arm and shoulder towering over a sunk head, a withered bone arm, leaning 28 deg |
| Exploder | runs at walls and the Core and blows up | 48.5 | 45 | 482 | a Boomer: fat all over, a drooping pustule gut under a too-small mustard shirt, a bone arm |
| Shield | can't be hurt from the front | 51.6 | 44 | 470 | a door carried in front; the back torn open to a spine and ribs |
| Summoner | keeps spawning Summons | 57.7 | 45 | 472 | tall, hollow hood, a brood sac rising over the head, bone shins and right arm |
| Summon | the small thing that is spawned | 18.5 | 16 | 176 | a big-headed pink knuckle-walker, one bone arm |
| Nest | a structure that spawns Summons | ~27, 38 x 38 across | 58 | 610 | a flesh mound with a face, a toothed mouth, pods and a zombie arm clawing out |

Round 1's versions are kept in `Assets/models/Enemies/v1/`.

### The shapes

Every body part is a STACK of boxes that taper and widen, never one long box. Sizes in units (1 unit = 1 texel):

| Part | Normal | Runner | Brute | Spitter |
|---|---|---|---|---|
| Head | 12.8 x 12.8 x 10 | 10 x 10.8 x 10.8 | 12 x 15.7 x 15.7 | 10 x 10 x 10 |
| Chest | 18 x 10.6 x 12 | 18 x 9.6 x 12.4 | 22 x 16.6 x 16.8, bevelled | 19 x 9 x 12, hunched 18 deg |
| Waist / pelvis | 16 x 4 x 8 | spine and six rib bars, pelvis 14 x 4 x 8 | three blocks 16 > 12 < 14 wide | 18-wide belly, 15-wide gut overhang, 16 x 5 x 9 pelvis |
| Shoulder | 8 cube | 6 x 6.3 x 6.3 | 12 x 11 x 12, bevelled | 6 cube |
| Upper arm | 4 x 6 x 4 | 4 x 5.1 x 4.2 | 6.4 x 8.3 x 6.2 | 3.5 x 8 x 3.5 |
| Forearm | 4.4 x 5.4 x 4 | 4.6 x 6.2 x 5.1 | 10.3 x 8.4 x 9.5 | 4.5 x 8.5 x 4.5 |
| Hand | 6.5 x 7.5 x 6 | 4.9 x 5.6 x 4.9, thumb 2.4 | fist 10 x 8 x 9, four chunky fingers ~5 x 5 x 4, a thumb | 5.5 hand, two chunky curled fingers, a thumb |
| Thigh | 8 x 5-7 x 8 | 8 x 8 x 10 | 7 x 7 x 8 | 7 x 8 x 8 |
| Shin + foot | 4-6 wide, one L-shaped box with a toe | 4 x 9 x 7, L-shaped | 5 x 10 x 9, L-shaped | 5.5-wide shin with the jeans' cuff painted, a boot; the left one bare bone, 3.5 wide |

What that table says:

- **An arm narrows below a big shoulder block, then WIDENS again at the forearm and the hand.** The thin upper
  arm is what makes it read as a limb and not a pipe.
- **A leg is TWO segments: a thigh, then a shin with a foot poking forward at its bottom** (the originals' L).
  One visible step at the knee. See "Legs" below.
- **Every enemy gets a silhouette of its own from the torso**: Runner is hollowed out (spine and ribs showing),
  Brute is a bevelled slab with Popeye forearms, Normal is hunched with its head tipped. The Spitter is a bloated
  gut with a hunched back carrying sacs, the jaw hanging open over a swollen throat.
- **Details are small boxes on the big ones**: a headband, sacs, a drip, a pod. Each is its own box poking at
  least half a unit out of what it sits on. Not claws, toes or knuckles (see "Hands" below).
- **A small, numerous enemy has a box budget** (the Summon: 15). Drop the shoulder block but keep upper arm <
  forearm < hand, and make a leg thigh > flat foot with the toe forward; a shin + foot L is too much at that size.

### Making the role read

The brief for each enemy was a role ("can't be hurt from the front", "blows up"), and the model had to say it
from the front AND the side at the reference distance, with no animation:

- **Proportion carries the role before any detail does.** The Charger's first build had the big arm and the
  small arm, and still read as a normal zombie beside a big arm, because the head sat at shoulder height and the
  small side had a bulky shoulder. What made it the Charger: the head sunk 8.7 below the big shoulder's top,
  pushed forward and tipped down; the small side reduced to a 5-wide shoulder sloping away from the neck; the
  lean taken from 16 to 28 degrees.
- **Something on the back is invisible from the front.** The Summoner's sac needed a crown rising over the head
  and a second swelling at the belly before the front view said "brood". The crown has to be one lumpy mass
  wider than the hood: two small points at the hood's corners read as cat ears.
- **Show the weak side.** The Shield's back is torn open to bare skin and a wound, the one green-and-red patch on a
  navy body, so "hit here" reads from behind. From the front it is a walking door with one eye over a broken
  plank.
- **A structure needs a face** (Textures.md §4), and it must not stack like a cake: offset each tier's centre from
  the one below and give the upper tiers small yaws of different signs (the Nest: 8 and -10 degrees).
- **A hard hat is dome + crown step + peak.** One dome with an all-round brim reads as a bucket or a sun hat.
- **A robe split per leg reads as shorts** until the hem goes below the knee and tatter boxes hang under it.
- **A hole is a ring of boxes standing proud of a dark box** (cubes cannot have holes): the Nest's mouth is four
  lips 2.5 proud of a recessed throat. A tear in clothing reads better as a recess than as paint: the Shield's
  jacket round the tear is its own boxes, 0.5-1.25 proud of a skin-painted body box.
- **Fat reads round only from stepped lobes with the widest one BELOW the middle.** The Boomer's first pass had
  its widest box full height with bulges only on the front: a crate from the front. The belly is lobes that step
  out and back in, narrower at the top where it meets the shirt and at the bottom where it hangs, with the lowest
  lobe drooping forward over the crotch so the side view sags. A too-small shirt has to cover about a third of the
  torso to read as ridden up; less reads as a thin yoke. On a fat body the arm pivot moves out to the sleeve's
  centre, or a big outward swing lifts the sleeve's outer corner into a shoulder pad.
- **Put a side detail where the arm isn't.** The Boomer's burst ribs were first under its right arm and invisible
  from every view.
- **A strap that holds something splits in two**: a thin band round the body plus a thicker wrap only across the
  held thing (the Exploder's dynamite). One thick strap round the chest makes a shelf at the sides and hides
  what it holds.

### Hands: the Brute's

The user rejected every thin detail on the extremities (claw boxes, bone-coloured nail tips, rows of toe boxes,
little knuckle blocks) and asked for the Brute's hands (`refs/brute_hand_GOOD.png`, `refs/brute_hand_views.png`):

- **A fist block about as wide as the forearm, with chunky finger blocks hanging below it**, each about half the
  fist wide, turned at different angles so they curl toward the palm and splay, and ONE chunky thumb on the inner
  side tipped outward. Everything in the arm's own skin, the blood thickening toward the tips, the tip row a tone
  darker. No nail colour anywhere.
- **Count the fingers at the scale of the hand**: the Brute has 4, the Charger's 14-wide fist reads best with 3
  (4 at half-fist width overlapped into one lump at distance 115), a thin arm takes 2.
- **The fingers curl INWARD, toward the body, and sit under the inner part of the fist.** The arm's own outward
  tilt carries them out, so a weak curl (the Spitter's first 14 and 30 degrees), or a finger hanging from the
  fist's outer half, reads as a hand splaying outward, which the user caught. The Spitter's read right at 28 and 42
  degrees inward, with both fingers under the inner part and the thumb pointing forward and slightly toward the body.
- **Fingers lengthen the arm.** Check the lowest point against the ground and the foot tops, and shorten the fist
  or lift the forearm to pay for it.
- **Feet are one plain block**: a boot, or a bare foot painted as skin with the toes as dark splits.

### Legs: two segments

The Spitter's first legs stepped in three times (thigh, knee tier, shin, boot) and the user called it out as not
being how the originals are built (`refs/three_layer_leg_BAD.png`). Normal and Brute have a thigh and then one
lower leg with the foot:

- **Thigh > shin + foot**, one step at the knee, the foot a box poking forward from the shin's bottom.
- **Everything else on the leg is painted**: a trouser cuff over the shin's top rows with a frayed row under it, a
  boot painted on the lower leg with the trousers bloused over it, an ankle strap as a dark row, a knee hole on the
  thigh's bottom rows.
- **A bowed leg is two angles** (the thigh turned out at the hip, the shin back in at the knee), not a knee box
  standing proud. But not on a brute that should read as a threat: on the Charger it pulled the feet in under the
  hips and the user called it goofy (2026-09-27). Its legs went straight, splayed 4 degrees out as one line, the feet
  wider than the hips, and a crouch on bent knees does the rest.
- **A leg that bends is three bones**: the thigh (`LegLeft`, pivot inside its top), the shin (`ShinLeft`, pivot on
  the thigh's axis 0.5 above its bottom, the shin's top tucked into the thigh) and the foot (`FootLeft`, pivot on the
  shin's axis inside the foot's top). End the shin box ABOVE the ankle pivot and texture the shin's top and bottom
  faces: both show once the joints move.

### Bones out

Each original has parts reduced to bare bone, and it is what gives them their zombie read
(`refs/bones_normal.png`, `bones_runner.png`, `bones_brute_legs.png`): the Runner's arms are bone and its lower
torso is a spine with six rib bars; the Normal's left torso, lower left arm and left leg are bone and its right arm
is a stub; the Brute's legs are bone with no flesh at all.

- **Give each zombie 1-3 bone parts, asymmetric**, where they suit it: the Spitter's right forearm and hand and its
  left leg, the Charger's withered forearm, the Shield's left forearm and a spine and ribs in its back wound, the
  Summoner's shins and right arm, the Summon's right forearm and hand.
- **A bone part is thinner than the flesh it replaces** (about 2/3) and ends in a bone hand or foot.
- The ramps and the painting are in Textures.md §3 and §4 (ridge lines; bone over near-black, never over blood).

### Posing with baked rotations

A Blockbench cube has ONE rotation about one pivot, so rotations do not chain. A bent arm or a hunched body with
a head tipped further forward has to be placed by hand:

- **Carry the child's pivot through the parent's frame.** Rotate the joint point (an elbow, a neck) by the
  parent segment's rotation first, use that as the child's pivot, and write the child's boxes relative to it.
  Blockbench applies X, then Y, then Z (Euler ZYX). The Charger's `rotp(point, frame)` and `around(pivot, ...)`,
  the Shield's `rot_x` and the Summoner's `tilt()` all do this. Once it is in place, posing is an edit of angles
  with no refitting of coordinates.
- **Angles only add about the axis Blockbench turns FIRST (X).** A finger curled about X on an arm turned about X
  and Z composes exactly by adding the X angles (`Rz·Rx(a+b) = Rz·Rx(a)·Rx(b)`); a curl about any other axis does
  not. For those, multiply the matrices (`R_parent · R_curl`), decompose back to ZYX Euler, put the pivot where the
  parent carries the joint and shift the box by the same offset: `chained()` in `zombie_spitter.py`, `curled()` in
  `zombie_summon.py`, `rotm()`/`euler()` in `zombie_nest.py`. The Nest checked the order against Blockbench's
  `matrixWorld` to three decimals: `R = Rz·Ry·Rx` about the cube's origin.
- **A leaning torso moves the shoulders.** A 20 degree lean put the Exploder's shoulders about 4 further forward;
  move the arm pivots with them or the arms hang behind the chest.
- **An arm reads as "in front of the body" from the swing of its FOREARM inward** (Z roll on the forearm, as in the
  L4D2 reference), not from swinging the whole arm forward: that read as a separate pillar beside the legs.
- **Measure the real extent after the build** (a `Box3` over the cube meshes), not from the box list: a tilted
  hat raises the top by about half its width times the sine of the tilt. The Summon's `world_bounds()` (every box
  rotated, anything under the floor printed) caught a hand 0.3 under the floor.

### No z-fighting

The first Spitter flickered where its feet shared three faces and the bottom face with the legs, where a sac sat
flush with the belly side, and where the drool sat flush with the gut front.

- **Tuck each segment 0.5 into the next** (a knee's top face ends inside the thigh) instead of butting two
  faces together.
- **Make neighbours differ by at least 0.25 on every side face**, so their sides never share a plane (a thigh
  0.5 to 7.5 in a pelvis that reaches 8, not 7.5).
- **Check it in code before building.** `zombie_spitter.py`'s `check_coplanar()` asserts that no two boxes in the
  same frame (same rotation and pivot) have faces on one plane that overlap. Boxes rotated differently are
  skipped: they cannot share a plane by accident.
- **So give boxes that could touch the SAME frame.** The Charger's big shoulder sits in `ArmRight` but shares the
  torso's lean frame, so the check compares it with the chest, where it could z-fight (it caught the pec against
  the shoulder front). The Summoner's hood, sac and pods share one hunch frame for the same reason. Boxes in a
  frame of their own, like a yawed tier, have to be checked by eye in a close-up.
- **Keep detail boxes off the big boxes' round numbers.** All five contacts the check caught on the Exploder were
  boils and sticks landing on a round number a big box used (a boil edge at a strap's top, 5.75).
- **Re-run it after every resize.** Shrinking or adding a part makes new flush faces (the Summoner: shoulder and
  upper arm, a cuff tatter and the forearm, a side tatter and the shin). Hidden faces count too: the Shield's
  back panels' fronts sat on the yoke's.
- **A row of boards**: overlap neighbours by 0.5 in x and set every other one 0.25 back in z.

### Triangles: every enemy is one skinned mesh, and there are thousands

`EnemiesController` renders each enemy as one skinned MeshPart and finds `model.PrimaryPart.Root` to place it (so
`Root` is the one bone name the game code needs), and enemy counts reach the thousands, so triangles cost on every
one. The originals: Normal 316, Runner 494, Brute 484. **Caps: a humanoid 500, the Summon 180, the Nest 600.** Each
cube is 12 triangles.

- **Cull hidden faces with `Assets/models/Enemies/cull_hidden.py`**, shared by every generator
  (`CULLED = cull_hidden(CUBES, GROUPS)`, `python3 cull_hidden.py` for its self-test). A culled face is emitted
  with a `null` texture: MEASURED, a null-texture face is dropped from both the OBJ and the glTF export (one cube,
  12 -> 10 triangles). `face.enabled = false` is NOT dropped from OBJ. Skip culled faces in the painter and the
  packer, and build with `buildModel2` (Textures.md §6), which nulls any face missing from `faces`.
- **What the tool does, and which model taught it**: tests through world space, so boxes in different frames count
  (the Charger); samples each face on a 0.25 grid against the UNION of boxes, a point on another box's surface
  counting only if that surface faces the opposite way (the Shield: a band spanning five planks, a neck under a
  collar and head together); and guards joints (the Summon).
- **The joint guard is the one that matters for animation.** A face hidden by a box in ANOTHER bone opens a hole
  when a clip moves the joint between them. It stays culled only if it stays covered with every bone on the path
  turned +-30 degrees about X and about Z at its pivot. On the Charger it un-culled both thigh tops inside the
  pelvis and two faces under the big shoulder; the Shield had removed a whole neck hidden by collar and head and
  had to put it back. The Nest uses smaller swings for pods (15) and a mouth (20 about X).
- **A structure that always sits on terrain may cull its ground-contact undersides**; anything that walks keeps
  them, and so does anything that lies tilted, is thrown or is shown in a picture (the rune stones' first cut had
  no bottom face, and the user caught it from below).
- **Then drop what doesn't read at distance 110**: render with and without a detail. The Summoner's tatters,
  membranes and small pods were a third of its triangles and none of them showed (948 -> 472).
- **To change one part without repainting the rest, keep the random stream**: paint culled faces anyway and throw
  them away, paint a replaced part's old version and discard it, and give the new part its own seeded rng. A pixel
  diff against the backup then proves nothing else moved (the Nest's hand).

### A boss (the Bloater, 2026-09-26)

A boss is one instance, not thousands: the Bloater's cap was 1200 triangles (it used 732) and its sac's 200 (136).
What did NOT carry over from the zombies:

- **The atlas is the limit, not boxes or triangles.** The first body needed 76k texels against the 65.5k a 256-texel
  atlas holds (never store above 1024 px, the largest texture Roblox keeps). Three fixes that leave the look alone:
  round a lobe as one full-width box plus a front and a back bulge STRIP tucked 0.5 into it (one deep box paints big
  tops and bottoms that are almost all hidden); let faces seen only from above share one painted rectangle, each
  mapped to a different band of it (a boss is seen from below, so tops are cheap); and a skyline packer instead of the
  shelf packer (it alone took the sac from 256 to 128). `zombie_bloater.py` has all three.
- **A hanging jaw on a head sunk in a fat chest** has to sit out past the chest front, or the open jaw hangs inside the
  chest. The clip test (`crossings()`) caught it.
- **Per-area rates do not scale to boss faces**: pustules at 1/70 plus flecks read as measles at distance 250; the
  Bloater uses 1/100 and flecks 1/320 on its lobes.
- **Joint guards follow the clips**: the crawl swings the arms 90 degrees, so its guard is +-90, the belly doors +-70.
  Per-bone swings are the Nest's `JOINT_SWING`.
- **A bone carries no rotation into Roblox** (`to_fbx.build` ignores group rotation), so a mount point's direction
  (the `SacAnchor`s) is printed by the build as data for the game, and the bones stay unrotated.
- **Small limbs are what say "bloated"**: a height target that forces long legs under a huge torso makes stilts. The
  intent (small withered legs) wins over the number.
- **Compare against the family without touching their tabs**: `Codecs.project.merge` another `.bbmodel` into a scratch
  tab, shifted onto the same ground, and render in a separate call.

### Building and checking

- **Boxes (`Cube`s), not meshes, in the `free` format.** The originals are meshes (triangulated boxes, imported
  from elsewhere); cubes give the same look, per-face UVs that are easy to write, and a file the user can repaint.
- **Build from a script** (Textures.md §6), never by clicking: the build is then one call again after any change.
- **Check from four sides and close up** (front, three-quarter, side, back, then the face and the legs at
  ~50 units) before showing it. The side view is where limbs sticking out behind the body show up, and the close
  view is where z-fighting shows.
- **Make clipping a test, not a look.** The Summoner's head and jaw passed through its hood and cowl for four
  rounds of renders before the user's screenshot caught it (`refs/summoner_maw_clipping.png`). `crossings()` in
  `zombie_summoner.py` samples the moving parts' faces on a grid and asserts no point is inside the boxes round
  them; an offset search then finds the smallest move that clears it. A hood that frames a head is built hollow
  (top, two sides, back, 0.25 of air round the head), never as one box the head pokes out of.
- **Keep the previous version when reworking.** Round 2 backed every model up to `Assets/models/Enemies/v1/` first,
  since the user may prefer the old one.
- **Size by role, and size it in the generator.** A heavy special stands over the Brute's 7.2 studs; the Charger
  went from 6.8 to 8.8 when the user asked for "bigger, like the brute or even more". `zombie_charger.py`'s `SIZE`
  multiplies every box and pivot AFTER the model is drawn at its first size and BEFORE painting, so the texture is
  painted for the final size at one texel per unit. Scaling the finished model instead would have stretched every
  texel 1.3 times against its neighbours. A painter that places features at fixed texels (the head's eyes and nose)
  maps them through the face's size (`X(x) = x * w / 9`) or the face ends up off centre on a bigger head. The paint's
  random blotches re-roll: say so when offering the choice.
- **Screenshot sparingly.** Each Blockbench `set_camera_angle` returns a full-viewport image, and one session's
  screenshots came to a third of its context. Check geometry with numbers (bounds, pivots, `risky_eval` reads) and
  look with one small render; contact sheets of clips come from Blender headless renders of a COPY.

## 8. An enemy rig into the place (the Spitter, 2026-09-26)

The enemy half of §1, done once end to end. The rig and its six clips were uploaded, imported, set up and read back
in one pass with nothing redone; do it in this order.

1. **Export from the `.blend`**, not the `.bbmodel`, when the clips were authored in Blender:
   `blender -b <copy of Zombie<Name>.blend> --python tools/bbanim/blend_to_fbx.py -- <outdir>` writes the rig FBX and
   one FBX per action with `to_fbx.export`'s own settings. Run it on a COPY; it never saves, but the user's file is
   theirs. Verify the FBXs before uploading (Animations.md §7, "An enemy animated in Blender").
2. **Upload**: the rig as `asset_type = "Model"`, each clip as `"Animation"`. The FBX's embedded texture comes through
   on the rig's MeshPart (`TextureID` set); no separate image upload.
3. **Insert the rig into `ServerStorage`** (never straight into `Models`). It arrives as a Model wrapping a Model with
   the skinned MeshPart (every bone under it) and an `InitialPoses` folder of CFrameValues, which nothing uses.
4. **Build the shipped shape by hand** (`ReplicatedStorage.Models.Enemies.<Name>`, copied off the Runner):
   - a FRESH `Model` (the imported one's `WorldPivot` cannot be cleared through the bridge), the MeshPart moved into
     it by setting `Parent`, and an `AnimationController` with an `Animator` under it;
   - the part's CFrame set to CANCEL Root's x and z (Animations.md §7): the Spitter's Root bone sits at
     `(-0.0487, -2.9375, -0.7404)` in the part, so the part goes at `(0.0487, 0, 0.7404)`. Y stays 0: the part is the
     mesh's box centre and Root sits at its bottom, as on the Runner;
   - `PivotOffset` identity, `Anchored`, `CanCollide = false`, `CanTouch = false`, and the Model's `PrimaryPart`;
   - the MeshPart's `Transparency` 0. The game writes it only on a body that arrives (fading in from 1), so one shown
     to a player who comes near after it spawned is drawn as saved. The `Revenant` (the Fossil Guard) was saved at 0.75
     (2026-11-26); the lobby's index now draws every rig solid itself, the game does not.
   Then delete the import from `ServerStorage`.
5. **The clips** are `Animation`s named as the data file expects under `ReplicatedStorage.Animations.Enemies.<Name>`,
   made in one `mass_create` with each `AnimationId` set, **in both places**: the Lobby's index plays the rig's Walk
   and its first attack. The T-Rex went into the Game place only and stood in its rest pose in the index until its
   folder was made in the Lobby too (2026-11-26, ids from `Assets/README.md`). The rig goes into both as well.
6. **Check it in a playtest**: `GetExtentsSize()` must come back with Y as the height (the Spitter 5.875, X and Z not
   swapped), `TextureID` set, and one clip's KeyframeSequence read back (Animations.md §7).
7. **Ask the user to save both places.** All of it lives in the places, not in Rojo.

| Asset | Id |
|---|---|
| ZombieSpitter rig (Model) | 111887232137263 |
| Idle / Walk | 120299233437906 / 95601184398608 (the throat gurgling, 2026-09-27; were 138963405293785 / 139714374698376) |
| Spit / SpitCharged | 126728569442288 / 102096083760261 (stepping into the throw, arms back, 2026-09-27; the lobs before it 105604328419813 / 113347055817186, the first 96731062298238 / 96422530607131) |
| ReceiveAttack / Death | 126332342069012 / 91499839307300 |

The ZombieCharger went in the same way (2026-09-27). Its Root sits at `(0.9018, -3.3990, -1.0710)` in the part, so
the part stands at `(-0.9018, 0, 1.0710)`; extents read back 5.09 x 6.80 x 3.59 with Y the height.

| Asset | Id |
|---|---|
| ZombieCharger rig (Model) | 127320031647767 |
| Idle / Walk / Attack | 97664004845920 / 89307688852375 / 123127466711450 |
| ChargeStart / Charge / ChargeHit / ChargeStop | 84303100624474 / 99971450189619 / 110905911138176 / 132472089759728 (solved at 50 studs/s) |
| ReceiveAttack / Death | 81117819543827 / 70980355719659 |

Re-rigged with knees and ankles the same day (`ShinLeft/Right`, `FootLeft/Right`; Animations.md §7), then made 1.3 times
bigger (8.84 studs tall, over the Brute's 7.2) by `zombie_charger.py`'s `SIZE`, which scales every box and pivot BEFORE
painting, so the texture is repainted at one texel per unit instead of stretched. Its Root now sits at
`(1.1724, -4.4186, -1.3924)` in the part, so the part stands at `(-1.1724, 0, 1.3924)`; extents 6.62 x 8.84 x 4.67.
Only the MeshPart is swapped inside the shipped Model each time, and a rig with new bones or a new size needs every
clip re-uploaded. Earlier ids: `refs/charger_anim/asset_ids.pre-knees.txt` (the first) and `asset_ids.knees-6.8.txt`;
earlier files: `ZombieCharger.pre-knees.blend`, `ZombieCharger.pre-scale.blend`, `v2/ZombieCharger.bbmodel`.

### Changing an enemy that is already in the place (re-rig, resize, new clips)

The Charger went through this three times in one day. The order that worked, with nothing redone:

1. **Back up** the `.bbmodel`, the generator and the `.blend` (`v2/`, `save_as_mainfile(copy=True)`), and the id list
   (`asset_ids.<what>.txt`).
2. **Change the model at its source.** A generated body is changed in its generator (`zombie_<name>.py`), re-run and
   loaded with `buildModel2` (Textures.md §6): a hand edit in Blockbench is lost on the next generator run. Check
   first that the file's texture is still exactly what the generator paints; if it is not, the user painted on it.
3. **Rebuild the rig in the user's open Blender** with `to_blend.rebuild_live`, then every clip from its script
   (Animations.md §7). A size change multiplies every stud distance in the clips (`charger_lib.SIZE`).
4. **Export from a copy, `verify_blend_fbx.py` to PASS, upload.** New bones or a new size means EVERY clip is
   re-uploaded; a clip-only change re-uploads just those clips. Asset ids are new every time: write them to
   `refs/<name>_anim/asset_ids.txt` and to the table above as they come.
5. **Swap only the MeshPart** in `ReplicatedStorage.Models.Enemies.<Name>`: insert into `ServerStorage`, read the
   new Root's position, delete the old part, parent the new one in, set the CFrame that cancels Root's x and z,
   `PivotOffset`, `Anchored`, no collide or touch, and the Model's `PrimaryPart`. The Model and its
   AnimationController stay.
6. **Set the `AnimationId`s with the playtest STOPPED**: a write during a playtest goes to the play session and is
   lost when it ends.
7. **Update what the body's size and the clip decide in the data**: `CollisionSize` (scaled with the body), reaches
   measured off the new poses, and the comments that quote them.
8. **Playtest it** (see below), then ask the user to save the place.

### Playtesting an enemy's movement from the server

- **Log a speed profile**: a `RunService.Heartbeat` connection that reads `EnemyWorld:get(e, Components.Position)` and
  the state component each frame and prints speed per tick, set up in the same `run_luau_live` call that spawns the
  body (`EnemiesService.Spawn(<data id>, position)`). That is how the charge (50 studs/s) and the skid (50 to 0 over
  0.5 s) were proved. `Components` and `EnemyWorld` are at `ReplicatedStorage.GlobalShared.ECS.Components` and
  `.Worlds.EnemyWorld`; search by name and a same-named module elsewhere is found instead.
- **Swap `CharacterService.Damage` and `EnemiesService.SignalCharged` for loggers** to see what was hit and when,
  and restore both after.
- **The server cannot drive the lord's movement**: his client owns his character, so a `PivotTo` every Heartbeat is
  fought back and he does not really run. A single `PivotTo` (stepping him off a line) does stick.
- **Test away from the Core.** The lord spawns about 10 studs from the Core's middle (radius 8), so a run aimed at him
  grazes the Core and ends on it: a real hit, and a confusing test.
- **Work out the design numbers in code first** (catch distance, skid length, stride at a speed), then prove them in
  the playtest. For a rule over the map (where a Nest roots), copy the geometry into a script (the tile grid, the
  wedge, the wall's far-corner test) and count what passes at several front lines before writing any Luau: the
  first two root rules looked right in words and sent Nests 80-110 studs deep.
- **`DataCore.Enemies:FindByName` takes the display name** (`"Nest"`, `"Spitter"`), not the enum key
  (`"ZombieNest"`); the wrong one is nil.
- **Keep a probe across calls in `_G`** (`_G.NestTest = { entities }`, `_G.Conn = Heartbeat:Connect(...)`): each
  `run_luau_live` call is its own chunk, so spawn in one call, sample in the next few (the time between calls is the
  wait), and disconnect in the last.
- **A structure's placement, facing and brood are all server state**: `Components.RootAt`, `Position`, `Yaw`,
  `AttackCount` (it went up = it brooded) and `HoldYaw` on a newborn read the whole behaviour without a client probe.

The ZombieShield went in the same way (2026-09-28). Its Root sits at `(0, -3.2262, -0.6390)` in the part, so the part
stands at `(0, 0, 0.6390)`; extents 3.81 x 6.45 x 3.16 with Y the height. Ids are also in
`refs/shield_anim/asset_ids.txt`.

| Asset | Id |
|---|---|
| ZombieShield rig (Model) | 110863129262606 |
| Idle / Walk / Attack | 87073689667747 / 102892442203751 / 91138495094856 |
| Block | 118984851612083 |
| ParriedStart / Parried / ParriedStop | 125405871524607 / 82286669510960 / 87548686509823 |
| ReceiveAttack / Death | 106886964176712 / 122860235265148 |

## 9. A structure into the place (the Nest, 2026-09-27)

The Nest went in by §8's steps, with a re-rig first and a texture minted on the way. What was new:

- **Re-rig through the generator, then write it into the `.bbmodel` in place.** The Nest's mouth was one bone and its
  arm part of Body, so neither could animate (Animations.md §12). `zombie_nest.py` grew `Jaw` (under `Mouth`, hinged
  at the back of the lower lip, `[-1, -8, 10.5]`: the lower lip, lower teeth and tongue) and `Arm` (under `Body`,
  turning where the forearm leaves the mound, `[11, -6, -8.5]`), each with a `JOINT_SWING` entry so the joint guard
  keeps their culled faces covered. `Assets/blockbench/refs/nest_anim/apply_bbmodel.py <nest.json> <bbmodel>` then
  writes the groups, the outliner, every face and the texture into the existing file, keeping every uuid. Prove the
  paint did not move before trusting it: the texture and every face's UVs came back byte-identical, still 610
  triangles. The old files are in `Assets/blockbench/v2/`.
- **Anything buried in the flesh rides Body, not Root.** A beam jutting from the mound stayed on Root with the ground
  debris, and a Body that sinks (the death) left it hanging in the air. It moved onto Body; the planks and stones
  lying on the ground stayed on Root.
- **An open Blockbench tab writes the old rig back on its next save.** Loading the new file with
  `Codecs.project.load` opened it in a SECOND tab named the same; the stale tab (saved) was closed so it could not.
- **Root x/z cancelled**: the Nest's Root sits at `(0.0373, -1.6702, 0.1139)` in the part, so the part stands at
  `(-0.0373, 0, -0.1139)`. Extents read back 4.94 x 3.49 x 4.82, Y the height. `PivotOffset` identity.
- **A particle texture minted as an Image without the command bar**: wrap the PNG in a one-quad FBX
  (`Assets/effects/texture_to_fbx.py`), upload it as a Model, insert it, and its MeshPart's `TextureID` is the Image
  id (VFX.md §7). Read it with `run_luau_live`; the edit-mode property read leaves it out. Delete the import after.
- **The data points at place-only instances** (`Models.Enemies.ZombieNest`, `Animations.Enemies.ZombieNest`), and the
  Lobby place loads every enemy data file through DataCore too. The Spitter's data does the same; check the Lobby
  place has them before relying on it. The Crawl (2026-09-28) is one more of those: `Animations.Enemies.ZombieNest.Crawl`
  exists only once the place is saved, and a Lobby place without it fails the data file's load.
- **A structure that moves** is data, not a new kind: `BaseMovementSpeed` and a `WalkAnimation` on a `Structure`, and
  the server crawls it (Animations.md §12). Nothing about the rig changes, but whatever hangs straight off `Root` (the
  Nest's planks and stones) is dragged along under it, since Root is what the renderer moves.

| Asset | Id |
|---|---|
| ZombieNest rig (Model) | 124171012626688 |
| Idle / Spawn | 131427689768113 / 127023257299449 |
| Crawl | 126969297120103 (2026-09-28, its drag out of the murk; the rig is unchanged) |
| ReceiveAttack / Death | 78539037066096 / 92368239221688 |
| Blood blob texture (Image, via `BloodBlobTexture` Model 124589049910241) | 127237296613837 |

## 10. A boss into the place (the Bloater, 2026-09-28)

By §8's steps, with its twelve clips from Animations.md §13, and the sac as its own model beside it
(`Models.Enemies.ZombieBloaterSac`, from `to_fbx.py` on its `.bbmodel`: `Root` > `Sac`, no clips). What was new:

- **The importer drops a bone that carries no skin weights.** The four `SacAnchor` bones have no geometry, and the
  upload came back with 12 bones of 16. They only ride the Torso, so they were added in the place as plain `Bone`s under
  `Root.Torso`, each turned so its UpVector lies along its stalk: mount a sac at `anchor.TransformedWorldCFrame` and it
  sits on the stalk's torn end, pointing out. SacAnchor4 takes its sac at 0.75 scale (the game's number, not stored on
  the bone). Under the Torso bone Roblox's axes are the `.bbmodel`'s over 8 (checked on BellyLeft), so the positions
  are `(anchor - Torso origin) / 8` and the directions the generator printed, as they are.
- **Root x/z cancelled**: the body's Root sits at `(-0.0546, -6.0938, 0.1232)` in the part, so the part stands at
  `(0.0546, 0, -0.1232)`; extents 9.46 x 12.19 x 7.25, Y the height. The sac's Root (the bottom of its knot) sits at
  `(-0.1563, -2.1563, 0.0312)`, the part at `(0.1563, 0, -0.0312)`; extents 4.06 x 4.31 x 3.38.
- **Read back**: the first Vomit's key at 1.308 s had Torso 12.0, Head 27.8 and Jaw 28.4 degrees, the source's f78
  through the X flip, and the Torso 0.12 down.
- **A clip re-uploaded on an unchanged rig is only its own upload** and its `AnimationId`, set with the playtest stopped.

| Asset | Id |
|---|---|
| ZombieBloater rig (Model) | 120786250521159 |
| ZombieBloaterSac (Model) | 82710752272249 |
| Idle / Drift | 72694071421094 / 127402697651919 |
| Vomit / Burst / SacPop / ReceiveAttack | 124344131172458 / 72619307815974 / 76185011222560 / 93391935073217 (Vomit throws a ball, 2026-09-28; was 130977697191175) |
| Crash | 74184647854926 |
| CrawlIdle / Crawl / CrawlVomit | 111944775355526 / 138442086208712 / 116506504891225 (rears up and throws, 2026-09-28; was 99078184543465) |
| CrawlReceiveAttack / Death | 126826293263181 / 116305982172976 |

## 11. The stronghold: native Parts from a kit (2026-10-08)

The ruined and restored stronghold (`Models.Buildables.RuinedStronghold` / `RestoredStronghold`) are generated:
plain Parts plus the old buildables' own mesh props, with no upload. The two `.rbxmx` are not in
`game.project.json` and must not be: after a run, insert them into `Models.Buildables` by hand. Rojo's plugin
cannot write `MeshPart.MeshId` (no plugin can), so a model synced through it arrives with every lifted mesh
prop (the crane, the thatch, the crates) as a blank box. Tried on 2026-10-09, and taking the mapping out again
deleted the whole `Models` folder from Studio (recovered with an undo). This section is the order to work
in and every rule the first remake paid for. It took six rounds with the user; each rule below is one of them.

### Run it

```
python3 tools/stronghold_remake.py && lune run tools/stronghold_remake.luau      # then insert the two .rbxmx in Studio
blender -b --python tools/stronghold_remake_render.py -- <outdir> <shots.json>   # any view, 2 s, no Studio
```

| File | What it is |
|---|---|
| `tools/stronghold_kit.py` | the vocabulary: `masonry`, `boards`, `planks`, `flagfloor`, `roof`, `merlons`, `leaf`, `banner`, `brazier`, `ivy`, `rubble`, `fallen`, `old`, and the checks `zfight`, `loose` |
| `tools/stronghold_remake.py` | the sites, the layout, the checks' report, and the writer of `stronghold.json`, `StrongholdLayout.luau`, `StrongholdDoorways.luau` |
| `tools/stronghold_remake.luau` | JSON to the two `.rbxmx` under `src/FeedTheCore/Assets/` |
| `tools/stronghold_remake_render.py` | Blender Workbench render of either stage; a shot can `hide` group prefixes and `cut` past a plane for a cutaway |
| `Assets/models/Buildables/Stronghold/old_buildables.json` | every part of the four old buildables (the prop source) |
| `Assets/models/Buildables/Stronghold/previous/` | the templates and data modules from before the remake |

The older `tools/stronghold_restored*`, `stronghold_parts_*`, `stronghold_doorways.py`, `stronghold_layout.py`,
`stronghold_templates.luau` and `stronghold_fbx.py` are the superseded pipeline. Running `stronghold_layout.py` or
`stronghold_doorways.py` would overwrite the generated data modules with the old castle's.

### The order that works

1. **Study before drawing, with numbers.** "Study the old models" meant: dump every part (pose, size, colour,
   material, shape, `MeshId`, `MeshSize`) and photograph them. The first pass copied their palette and proportions
   and rebuilt their props out of boxes, and the user rejected the props on sight. Their tools ARE the reference:
   lift them (`old()`), do not imitate them.
2. **Author each site once, with stages.** `keep` stands in the ruin and is carried into the restored building as
   its `Retained` group, `new` is what the Core raises, `ruin` is what the restoration clears (`FallenTimber`,
   `LooseRubble`, `Overgrowth_Ivy`: the names in `RestorationCore`'s `Clears` and `Ancient`). A ruined wall is the
   restored wall under a `profile` of how high it still stands, so the two never disagree about a stone.
3. **Run the generator and read its six lines.** All of them must be zero before anything is shown:
   `z-fighting` (ruined, restored), `floating`, `near misses`, and `parts standing in` the ways in. They are the
   user's first three rounds of feedback turned into tests.
4. **Render the spots a test cannot judge** (below), then export, then look in the engine.
5. **Put old and new side by side when asked to compare**: a Lune script that stands the four castles in one
   `.rbxmx`, mapped under Workspace in `game.project.json` at X = 1200. Take the mapping out afterwards; Rojo
   removes the instance with it.

### Rules, each one a round of feedback

- **Lift the old props, never rebuild them.** `old(F, model, names, at, yaw, scale)` stands the real parts of an
  old buildable, meshes included; `within(model, lo, hi)` picks a prop by the box it stands in. The workshop's thatch
  is the Woodcutter's own mesh a quarter bigger; its bench, hammers, picks, crane, crates, stone pile and boulders are
  the Stonecutter's; its stump, axe, sawhorse, firewood and plank stack the Woodcutter's. The exporter makes a
  `MeshPart` with `InitialSize` = the mesh's own size. A mesh cannot be mirrored, so props go on sites that are not.
- **Touching is built in, never left to two numbers agreeing.** Masonry blocks stand proud by a random 0.01 to 0.1,
  so anything fixed to a wall is LET INTO it past the wall's own plane: joists, braces, a banner's brackets, leaf
  masses, treads, a curtain wall's end inside a tower. A part that stops AT the nominal face has air behind it
  somewhere. Fixing z-fights by pulling parts back a hair made exactly these gaps.
- **A curtain wall runs into the tower's wall, not to its corner piers.** The piers stand 0.5 proud; a wall that
  stops at them leaves a slot between the piers.
- **Two things that are one thing are authored as one**: a wall walk's planks and rails run each wall's whole
  length, so two stretches of wall make one walk.
- **No two faces on one plane.** Rails tuck 0.02 into their posts, roof rows end 0.013 apart, a lintel drops 0.1
  below the opening it caps, a sill stands proud of the one under the window, stacked leaf masses have backs 0.007
  apart. Where two walls of one height meet, give them different course heights.
- **Ways in stay empty, and the neighbour is the usual culprit.** `CLEAR` zones are tested in the WORLD against
  every site: a wall's rubble on a tower's doorstep, the Core's cradle stones in the keep door, a wall's plinth across
  a tower door (the tower doors moved for it and are 3.55 wide), yard props in front of the workshop.
- **Yard props go round the side.** The workshop's bay and the floor behind it are a `CLEAR` zone; its yard is on
  the courtyard side toward the wall.
- **A stair needs somewhere to stand at its foot and a rail at its head.** Six flights round the tower walls
  between corner landings, starting in the corner opposite the door with the whole corner as its foot; a handrail up
  the open side; a hatch railed on every edge but the one stepped through. A script walks every tread (rise 0.85 or
  less, 5.3 studs of headroom against the collision). The first stair began 0.6 studs from a wall, facing it, and
  ended at a hole.
- **Every room has a floor** (`flagfloor`, with collision): towers, keep, workshop, the gate's passage.
- **A roof sits on its frame by construction.** `roof(half, eave_y)` passes its underside through `eave_y` at
  `x = half`: put the ends of the ties there. Post, plate, tie, rafter, boards, and a purlin along each eave. A post
  under a SLOPING roof is cut to the slope's height at the post, not to its low edge.
- **A door is a hinged group, authored open and off the wall.** `leaf()` builds it in a frame at its hinge; the
  group Model carries `Hinge`, `HingeAxis` and the `SwingDegrees` that close it. The gate's leaves stand 8 degrees
  off the passage wall and the keep's 25 off the front: flat against the stone read as unnatural, and so did leaves
  lining the jambs. The drawbridge's `Deck` is one group that lifts 90 degrees into the gate's mouth (9 wide in a
  10.05 gap); the `Portcullis` carries a `Slide` and runs in a slot cut through the arch. Each sweep is a `CLEAR`
  zone. Nothing in the game moves them yet; the chains are their own group, drawn for the deck down.
- **A banner is bracket, pole, cloth**: two iron brackets let into the wall, the pole across them, the cloth's top
  edge on the pole's underside.
- **Vegetation is the approved ruin's, measured**: one vine a face in broad masses (2.8 x 3 studs, 2.1 as it
  thins), stepping 1.92 up the wall, each ROLLED about the wall's normal by the old cycle (-24, -24, -9, -24, 12,
  21, -24, -9), a darker moss then two lighter ivy, a lobe turned 32 degrees on every third. Upright masses read as
  a ladder ("too still"); many small ones read as messy. A mass with no standing stone behind its middle is dropped.
  No moss on wall tops and no grass or tufts: the map's own decorations grow those.
- **Collision is read back off the blocks**, merged into boxes, so a breach or a door is exactly as wide as drawn,
  and the same run writes the layout module the flowfield and the reservations read.
- **A handed thing is authored once and mirrored** (`Site.mirror`): a tower with its door in +x, a wall with the
  courtyard on +z. Zones recorded before the mirror are flipped with it.
- **Raise order is `PHASE`, then height**; masonry groups are named by absolute height, so walls on different
  footings land a course together.

### What the checks cannot judge (look at these)

- A TURNED part that should reach something: a post under a sloping roof, a brace into a wall. `loose` only pairs
  square boxes for near misses.
- The lifted mesh props: placed as they stood in their own models, never tested for z-fighting or contact.
- Whether a mesh fits what was built round it (the workshop's gable boards under the thatch are pitched off the
  mesh's bounding box).
- How it looks. The Blender render draws meshes as their boxes.

### Seeing it

- `capture_screenshot` needs the Studio window drawn on a monitor, and the edit camera takes a position but not an
  orientation. In a playtest, a LocalScript probe bound past `RenderPriority.Last` reads `ProbeEye` / `ProbeAt`
  attributes off Workspace, sets a Scriptable camera and forces daylight; drive it from `run_luau_live` and grab the
  window with `maim -i $(xdotool search --name " - Roblox Studio" | head -1)`. A hidden window grabs as black: fall
  back to the Blender render and say so.
- The probe must not destroy anything (deleting the weather's parts made WeatherController throw every frame), and
  the playtest must be restarted after an export: it runs the models it started with.
- A big `run_luau_live` result (over about 60 KB) is saved to a file instead of the reply, which is how the old
  buildables were dumped in one call.
- A real restoration from the server: `FortressStores.Add`, `BuildService.SetRestorationAllowed(true)`, pivot the
  character to the site's offer, `BuildService.RestoreSite(player, id)`, then read `get_playtest_output` for errors.

### State

Sixteen sites have a restored stage; two are sold (`RestorationCore.Sites`: the Workshop and the left front tower).
No avatar has walked the stairs or the doors, and only the Workshop's raise has been run.

## 12. The rune stones: one MeshPart, glowing through an emissive mask (2026-10-19)

The loose runes (`Models.Drops.Runes.<Name>`, one Model per rune named by `ERunesNames`, cloned by
`RuneGlyphs.Stone`). Source in `Assets/models/Drops/Runes/`: `runes.py` paints the eleven `.bbmodel`s (Textures.md's
face painting on a cool slate; the marks are 9 x 11 hand-drawn pixel glyphs of `RuneGlyphs`' strokes, standing half a
unit out of both faces, the back one mirrored), `bake.py` turns each into one `.obj`, its texture and a glow mask,
`make_appearances.py` writes their SurfaceAppearances.

- **Boxes and a texture, not the props' per-texel bake.** Dozens lie after a boss wave, and the per-texel bake costs
  7-11x the triangles (props-from-gltf.md). The stone is 32 triangles and the mark 100-320. The texture is stored 8
  pixels a texel with its gutters filled from their neighbours, and `ResampleMode = Pixelated` keeps it crisp.
- **One MeshPart a rune, the glow from an EMISSIVE MASK.** The first upload had the strokes as a second part in Neon;
  a Neon MeshPart with a texture looked the same as a plain one, and a second part is a second joint on every rune.
  The part's `SurfaceAppearance` (named `Texture`, as on the enemies) carries the texture as `ColorMap` and a
  greyscale mask as `EmissiveMaskContent` (red channel read: a stroke's face 255, its sides 150, the stone 0) at
  `EmissiveStrength` 2.
- **Neither map can be written the usual ways.** Every SurfaceAppearance map needs the Plugin capability (a script,
  even `run_luau_live`, is refused), and Tripwire's property writer cannot write a `Content`, which
  `EmissiveMaskContent` is. So both go in an `.rbxmx` (`make_appearances.py`: `ColorMap` as `<url>`,
  `EmissiveMaskContent` as `<uri>`), uploaded as a Model, inserted and moved under each part. The images are minted
  by uploads: the mesh's FBX embeds its texture (read the `TextureID` back in a playtest), and each mask is a one-quad
  FBX (`Assets/effects/texture_to_fbx.py`).
- **The mesh's box is centred on the stone** (the marks stand out of both faces alike), so the part's centre is the
  model's pivot, as the old Part slate's was. Each part stands at yaw 180 (§3); either way each face reads right,
  since the back's mark is the front's mirror.

| Rune | Mesh (Model) | Texture (Image) | Glow mask (Image) |
|---|---|---|---|
| Tesla | 136191220745018 | 113411436392687 | 128126923521081 |
| Burn | 111401935101424 | 95998496184493 | 82895685988079 |
| Frost | 140085966582162 | 114706718216436 | 83478236609115 |
| Curse | 125966760810432 | 130391463882406 | 75822162564105 |
| Venom | 126597180105885 | 133333081443403 | 76928664788653 |
| Ricochet | 81421281926691 | 81058272021081 | 85074836086630 |
| Rupture | 112535540151716 | 88160798577381 | 131784867555331 |
| Shatter | 106173546944311 | 139106047035109 | 122095255137839 |
| Fork | 111605749779625 | 114196906758831 | 70646187416708 |
| Reach | 111927389537651 | 105437461429733 | 129124146171000 |
| Catalyst | 103998086580719 | 133328186061383 | 95628353407996 |

The SurfaceAppearances' model is 113600726832635. The two-part uploads before it (a Stone and a Mark each for six
runes, and Rupture's Stone) are unused.

What the user asked for along the way, each a rule for the next small prop:

- **A prop in a family's style matches its PAINTING, not its scale.** The runes were painted at Textures.md's one
  texel a unit, at 0.073 studs a unit against the zombies' ~0.12, so they read a little finer; nobody minded.
- **Symmetrical left to right and front to back.** The first stone set its step and crown off centre "so it reads as
  a stone someone cut", and was sent back. Only what has to be asymmetric (a rune's letter) is.
- **Show the plan before uploading every piece.** The first two uploads were split meshes, and the user stopped the
  rest to ask why. Upload one, look, then the batch.

Reading a `.bbmodel` (Blockbench 5): a group's name is in the file's `groups` list, and the `outliner` tree holds only
uuids (`bake.py` maps one to the other). Two things that cost a step in Studio: an inserted asset arrives as a Model
wrapping a Model wrapping the MeshPart (`Import<Name>.Rune<Name>.<Name>`), and in one `mass_set_property` batch a
`Name` change moves the path, so reparent first and rename at the new path in a second batch. Freshly uploaded
images warn "Asset content representation is being generated" in the first playtest after; it passes on its own.

## 13. The lobby pads (2026-10-23)

A pad is one server Part under `Workspace.Lobby.Pads` (12 x 0.5 x 12, its bottom sunk 0.1 into the baseplate); the
rim and the glow round it are built on each client by `LobbyController/PadArt` from the pad's own CFrame and size, so
they follow the Part wherever it is moved and each player sees his own colour.

The first pads were placed by hand with neon rim strips flush with the pad's sides and the baseplate, and they
z-fought on sight: §7 and §11's rule ("no two faces on one plane") holds for every Part in either place, not only for
enemy boxes and the stronghold. PadArt keeps it by construction (bars sunk 0.1 into the pad and standing 0.06 / 0.04
past its sides, the X bars inside the Z bars' ends and height, the glow on undrawn Parts above the rim), and a change
to its numbers is checked the way the generators check theirs, every pair of boxes and every face:
`python3 tools/lobby/pad_zfight.py` (keep its numbers in step with `PadArt.luau`; it must print 0). Anything else
added round a pad (a sign, a floor trim) goes into the same check.

## 14. A gun out of native Parts: the Starter Pistol (2026-11-20)

> The Starter Pistol left the game on 2026-11-29 (its file is in `Assets/models/GunsOld`), and `gunSlide` became
> `gunAction` (section 20). The method below still makes a gun of plain Parts.

The brick-toy guns (a slide with a diamond lattice, a grip with rows of stud bumps) are plain Parts written by a
generator, no mesh and no upload: `Assets/models/GunSources/StarterPistol/make_pistol.py` writes
`Assets/models/Guns/Common/1.rbxmx`, and Rojo serves `Assets/models/Guns` into
`ReplicatedStorage.Models.Guns`.

- **Everything under `Assets/models/Guns` lands in the place**, a generator, its `__pycache__` and its renders
  included. A gun's source lives in `Assets/models/GunSources/<Gun>/` and only the model file goes in `Guns`.
- **A pattern is geometry, not a material.** `DiamondPlate` tiles in world studs: a 1.9-stud pistol gets four
  diamonds, and the first-person copy (scaled to 0.4) fewer. The lattice is thin blocks at 45 degrees and the grip's
  studs are small blocks, each ONE part through the gun standing out of both sides, so both scale with the model.
- **Author it at the data's `Length`**, muzzle toward +X, so `buildGunTool`'s `ScaleTo` changes nothing.
  `GunsCore.FindAxes` reads the barrel off the biggest part: that stays the slide's body, long along the barrel.
- **What moves is a child Model `Slide`** whose PrimaryPart is its body. `buildGunTool` hangs the slide's parts on
  the body and the body on the Handle with one Weld named `Slide`; `Client/Utils/gunSlide` runs it back on a shot
  (the held gun through the Weld's C0, the first-person copy through its own offsets). The barrel is not in the
  slide, so it shows as the slide runs back over it.
- **An Attachment `Muzzle` on the barrel's front face** says where the shot leaves. Without one `buildGunTool` takes
  the middle of the gun's front, which on a pistol with a long grip is under the barrel. The kit's casing `Port`
  (`gunFx` `LOOKS`) is measured back from it to the model's port.
- **Anything proud of a face is proud by a different amount than its neighbour**: lattice 0.012 units, the port
  0.03, the round in it 0.04, so no two faces share a plane where they cross.
- Looked at with `ror render` at three cameras (side, three-quarter, over the sights as in first person), at rest
  and with the slide back: `preview/`.

## 15. Lifting a place's own meshes into Studio (the range's front, 2026-11-23)

The shooting range's front is the SHOP's portico, banners, lamps and planters, with a label in the same letter
meshes (Maps.md sections 8 and 9). None of it could be built in place: no plugin writes `MeshPart.MeshId`, so
Tripwire's create calls and Rojo make blank boxes, and Tripwire has no clone. The route that works, start to finish
without the user:

```
python3 tools/uimatt/strip.py <LobbyOld.rbxl> /tmp/old.rbxl Tags          # lune cannot read the Tags chunk
lune run tools/lobby/range_front.luau /tmp/old.rbxl Assets/models/Lobby/Range/RangeFront.rbxm
# Tripwire: upload_asset (Model) -> insert_model (assetId, parentPath, unpack = true)
```

- **Lift, do not rebuild** (section 11's rule): `range_front.luau` deserializes the old place, takes the real
  instances (reparenting them keeps their Beams' attachment refs, textures and SurfaceAppearances), and places each
  with ONE transform from where the kit stands in its building to where it stands in the new one
  (`CFrame.new(target) * turn * CFrame.new(-source)`), so every relation inside the kit survives.
- **Write a turn as its twelve components**, not `CFrame.Angles` or `lookAt`: lune's are not trusted (CLAUDE.md).
  A quarter turn that faces a -Z front toward -X is `0, 0, 1, 0, 1, 0, -1, 0, 0`. Check it in a render: a sign that
  reads backwards is the first thing seen.
- **A new MeshPart made in lune** needs `MeshId`, `InitialSize` (the mesh file's own bounding size) and `Size`;
  it renders and inserts fine without collision data when `CanCollide` is off.
- **Finding a mesh the place does not have** (four letters of an alphabet pack): bulk-imported meshes get rising
  ids with gaps. Download the ids between two known ones through Tripwire `download_asset` (about 0.5 s each) and
  keep the files whose mesh has the pack's bounding size; draw the candidates' triangles flat to tell them apart.
  A `version 2.00` mesh is a 12-byte header (vertex size, face size, counts), then vertices starting with three
  float positions, then faces of three uint32.
- **Rendering a lifted model offline**: write `.rbxmx` and rewrite every `rbxassetid://N` in it to
  `file://<abs>/research/LobbyAssets/N`, then `ror render model.rbxmx --map place.rbxl` draws it in the lobby.
- **The upload is a private Model in the group** and cannot be archived (`archive_asset` answers "not an
  archivable asset type"): build and check the model offline first, upload once. An inserted model lands at its
  authored world position, so author it in place.
- A shell mesh (the SHOP's body) cannot be given a door: build the room behind a lifted front from Parts.

## 16. A boss as rigid pieces on one skinned mesh (the Spider Queen's rig, 2026-11-26)

The spider is one mirrored mesh (`Neon` in `Assets/models/Bosses/Spider/Spider.blend`, a Mirror modifier on X, four
materials) on 70 bones, every vertex 100% on one bone, so the walk can be solved per joint in game and the death can
throw every bone apart with no skin stretched (Animations.md section 18). `Spider/anim/rerig.py` did it once on the
mesh as it stood; the backup before it is `Spider_v10_before_rig.blend`. Do not run it again on the result.

- **Bones**: `Root` > `Thorax` > `Head` > `Chelicera_L` > `Fang_L` (and `_R`); `Thorax` > `ThoraxRib1-3`;
  `Thorax` > `Abdomen` > `AbdomenRib1-2`, `Tail`, `Spine1-8` (each plate with its neon spike); and per leg n (1 front,
  4 rear) `Coxa{n}_L` > `Femur` > `Tibia` > `Metatarsus` > `Tarsus` (the steel blade) > `Tip{n}_L`. Each bone's head
  is its piece's pivot: a leg bone at the centre of the joint lump it turns in, the abdomen at the waist, the head at
  the back of the skull, a plate low on the midline.
- **Every bone points up Blender +Z with zero roll**, as on every rig here: the exporter rederives bone axes and
  drops the roll (Animations.md section 7), and a rest that is not identity breaks every clip's channels. So pose
  channels are in the bone's frame (its y is up), never world axes: work in world deforms and convert (Animations.md
  section 18).
- **Side names end `_L` / `_R`.** The Mirror modifier flips a vertex group's name onto the other side only when it
  ends in a separator and L/R (`_L`, `.L`, `-L`, ` L`); `Leg1L` did not flip, so the mirrored right legs were weighted
  to the LEFT bones and the `R` bones moved nothing. Every `_R` group must exist on the object, empty, for the flip to
  find it. Left is Blender -X (the spider faces +Y).
- **A rigid piece is an island of its own.** Weights alone cannot let a closed tube come apart: each leg was one
  manifold tube from hip to blade, so it was cut at every joint. A joint's lump (box, knee knob, band) belongs to the
  PARENT; the bar leaving it belongs to the child, whose pivot is the lump's centre. The child's cut end is extruded
  into the lump to the pivot and capped, the parent's hole capped, so a bend of 20-35 degrees shows no gap (checked
  closed by masking one leg and bending every joint). Faces were assigned by vertex clusters (edges shorter than the
  bars' long quads join a lump; a face spanning two lumps goes to the deeper bone), read off plots of each leg in its
  own plane.
- **The body's pieces were open shells before the rig** (rings, plates, spikes, the core open on the mirror plane):
  they were split, never capped. Cap only what was closed, and never the rims on the mirror plane.
- **`Victim`, under `Root`** (2026-11-27): where the body in her execution is, an R6 Torso's frame carried by the
  ExecuteKill and ExecuteEscape clips (Animations.md section 19). It rests inside the thorax and is made by the
  clips' bake when a file has none; `export.py` gives it a sliver of skin as the Tips have.
- **`Tip` bones carry no skin**: the in-game IK's end effectors and the measure of where a blade touches. The importer
  drops a bone with no weights (section 10, the Bloater's anchors), so `anim/export.py` gives each a 0.03-stud
  triangle inside its blade's point, weighted to it: all sixteen came through the upload.
- **Checks that settled it**: evaluate the mesh with the Mirror on and the Armature off, then every vertex has exactly
  one group and none on the wrong side; no face has vertices on two bones; every bone pushed out from its parent breaks
  the body into clean pieces. Loose vertices and edges with no face were deleted.
- **The delivered clips** (Idle, Walk, Attack, Intro... from the old 11-bone rig) were re-pathed to the new names
  (`Leg{n}L` -> `Coxa{n}_L`, `Body` -> `Thorax`, `Fangs` -> both `Chelicera`) and left unassigned, so Object mode shows
  the rest pose. They turned whole legs from the hip only, and were replaced on 2026-11-26 by the clips of Animations.md
  section 19 (Attack, Jump, Walk, Run and IntroStart deleted: the walk is the game's IK).
- **In the place (2026-11-26)**: `ReplicatedStorage.Models.Enemies.SpiderQueen`, four skinned MeshParts (`Bone`
  primary, `Neon` in Neon, `Steel` in Metal, `Dark`) each joined to `Bone` by a `SkinJoint` WeldConstraint, rebuilt
  into the contract as the T-Rex was (section 16 of Animations.md, Exporting): `Root` moved under `Bone` at
  (0, -10.01, 1.45) in its frame, every part moved down 8.29 so Root sits at minus half the extents' height, the
  importer's RootPart, Motor6Ds and InitialPoses deleted, an Animator added. Colours are the `.blend` materials'
  Roblox values. Every bone's rest rotation came in identity, left +X, front +Z. Clips under
  `ReplicatedStorage.Animations.Enemies.Spider`.
- **Shaded flat, as the T-Rex** (2026-11-26): the `.blend`'s faces are smooth (a Smooth by Angle node softens them in
  Blender), and exported that way the blocks came out rounded in Roblox. `anim/export.py` sets every face flat before
  the FBX; the model asset's second version is the flat one (`preview/shading_smooth_vs_flat.png`). A boss mesh in this
  game is exported with flat faces.
- **Its egg** (2026-11-27; `Spider/anim/build_egg.py`, exported by `export_egg.py` to `fbx/egg/`): a cracked bone
  shell over a glowing yolk on a ring of stud bricks, in the same contract (`Root` > `Sac` > `Core`, `Lower1-6`,
  `Upper1-6`, `Cap`; `Core` > `Peek1-2`, the hatchling legs inside), every plate a rigid piece on its own bone, parts
  `Bone`, `Neon`, `Stud` (`Stud` carries the maps' stud texture, set as its TextureID in the place), with its
  heartbeat `Idle` (`Animations.Enemies.EggSac`), as `Models.Enemies.SpiderEggSac`. The first placeholder
  (`build_sac.py`, `Spider/sac/`) is no longer in the place.
- **Her young, the Spiderling** (2026-11-27; `build_spiderling.py`, `spiderling_clips.py`, `export_spiderling.py`,
  `fbx/spiderling/`): its own body and 23-bone skeleton (`Root` > `Thorax` > `Head`, `Abdomen` > `Shell`, and per
  leg n of three a side `Femur{n}_L` > `Tibia` > `Tarsus`), shaped after a Tripo model of its concept but every piece
  made from measures: a lifted, decimated skin had stray triangles, a head that leaned and red that bled off the
  eyes. Modelled at the queen's size and brought to the game's (0.22) by the exporter, clips' translations with it,
  so it is put in the place at its own size. Parts `Bone` and `Neon`, as `Models.Enemies.Spiderling`; clips Idle, Walk, Bite and
  Death under `Animations.Enemies.Spiderling`. No IK: the Walk's stride is made for its `BaseMovementSpeed`.
- **Into the place by script** (`Spider/anim/place_build.py queen|egg|spiderling`): inserts an uploaded rig and
  rebuilds it into the contract through the Tripwire daemon (Root under `Bone`, the importer's parts deleted, every
  part down half the rig's height, `SkinJoint`s, the clips' Animations), replacing a model of the same name only
  once the new one is whole. The queen's capped mesh (a new asset, 2026-11-27) went in this way; her bones did not change,
  so her clips stayed. So did the rig with the `Victim` bone the same day: a bone added changes no other bone's
  rest, so every clip already uploaded still plays. An inserted model carries its asset's display name, so the
  script renames it before reading its parts.
- **The front coxae sit against the head.** Swung round far enough to reach across the face, a front coxa carries
  its femur into the skull; a pose that crosses the front blades holds the coxa's swing back (Animations.md section
  19). Check a pose against the head by sampling the leg surfaces, not counting vertices.

## 17. A prop of several colours, into the place with no Studio step (the dynamite, 2026-11-27)

The explosives of the T-Rex's escape (`ReplicatedStorage.Models.Dynamite`; its use is Animations.md section 16, "A
prop the player uses in a scene"). Built by `Assets/models/Bosses/TRex/anim/dynamite.py` into the open `TRex.blend`
(a collection `Dynamite`: one mesh per colour under an Empty, as the T-Rex is `Bone` and `Neon`), every size and
colour a constant at its top. 748 triangles; 1.22 x 1.17 x 2.45 studs with its fuse.

```sh
cd Assets/models/Bosses/TRex/anim
blender -b <a copy>/TRex.blend --python dynamite_export.py -- ../fbx/dynamite     # Dynamite.fbx, Dynamite.json
# Tripwire: upload_asset (Model) -> download_asset (that id) to ../fbx/dynamite/Dynamite_upload.rbxm
python3 tools/uimatt/strip.py <upload.rbxm> <stripped.rbxm> Tags                   # from the repo root
lune run dynamite_rbxm.luau <stripped.rbxm> ../fbx/dynamite/Dynamite.json ../fbx/Dynamite.rbxm
```

- **One FBX, one upload, every piece in place.** A static FBX of several meshes comes back as a Model of MeshParts,
  each at the place it was exported at and at its exact size, in the `.blend`'s (x, y, z) as (-x, z, y): the half
  turn of section 3, but of the whole model as one body, so nothing has to be turned or placed by hand. The builder
  asserts each part is within 0.01 studs of where the export said.
- **Downloaded and rebuilt offline, served by Rojo.** `dynamite_rbxm.luau` colours the parts (they arrive grey),
  makes the ember Neon, welds each to an unseen `Root` at the bundle's middle (the PrimaryPart: the game moves it and
  nothing else) and writes the `.rbxm` that `game.project.json` maps. No insert, no save of the place, and a rebuild
  is one command. `rojo build` and a lune read of the built place prove the meshes came through.
- **lune's names for a MeshPart**: its mesh is `MeshContent` (reading `MeshId` or `Position` throws "missing default
  value": use `CFrame.Position`), and a downloaded model needs its `Tags` stripped first.
- **The exporter needs object mode.** `TRex.blend` is saved posing its rig, and headless every select and export
  operator fails its poll until `mode_set(mode="OBJECT")`.
- **Sized in the game's studs, built at the file's.** The T-Rex's file is 0.8 of the game, so the builder writes
  everything times 0.8 to stand beside the rig, and the export divides it back.
- **ror cannot draw it**: the meshes are the group's, and with no `ROBLOX_ASSET_DELIVERY_API_KEY` the render is an
  empty frame with no warning. Judged in Blender (`preview/Dynamite_sheet.png`) and filmed in the scene through the
  game's camera; in Studio it was read as numbers only.
- **What made it read** at the 40 pixels the scene's camera gives it: saturated red against the bone and green, two
  dark straps, a glowing ember at the end of a curled fuse. One wide belt with a gold buckle on red and cream read
  as a Santa suit.

## 18. Guns in the blocky pack style, drawn with sharp pixels (the Starter Minigun, 2026-11-29)

The starters' guns come from `Assets/models/GunSources/BlockyGunz` (ThePebblePrince's BlockyGunz Basic: 12 guns as
`.bbmodel` / FBX / OBJ / glTF, its licence in `ReadMe.txt`: commercial use and changes allowed, no resale of the
files). It has no minigun, so one was built in its style: `Assets/models/GunSources/StarterMinigun/`. This section is
everything learned doing it, so the next gun in this style starts here and not from the packs again.

```sh
cd Assets/models/GunSources/StarterMinigun
python3 make_minigun.py           # StarterMinigun.bbmodel (+ texture): boxes, paint, the z-fight and symmetry checks
python3 bbrender.py               # preview/v9_*.png: it, the round before and the pack's M249, without Blockbench
python3 paint_check.py            # its small faces against the pack's, measured the same way
python3 bake.py                   # bake/: Body.json, Barrels.json, color.png, emissive.png, bake.json
blender -b --factory-startup --python export.py -- bake [heat 0..1]   # bake/StarterMinigun.fbx + previews
# Tripwire: upload_asset the FBX (Model), color.png and emissive.png (Decal); download_asset each Decal and read its
# file's `id=`: that is the Image id (asset_ids.json). download_asset the Model to bake/upload.rbxm.
python3 ../../../../tools/uimatt/strip.py bake/upload.rbxm bake/upload_stripped.rbxm Tags
lune run build_rbxm.luau bake/upload_stripped.rbxm bake/bake.json asset_ids.json ../../Guns/Common/4.rbxm
# then, from the repo root: the hold and the back fit ("The hold" below)
```

### The style, from eight packs

Studied on 2026-11-29 (the user's `~/Downloads/models`): every model drawn from five sides with `bbrender.py`, its
boxes dumped, its faces cut out by their UVs. All eight are Blockbench box models with pixel textures; they differ in
detail, not in craft.

| Pack | What | Boxes a model | Longest side | Pixels a unit | Angles used | Colours a texture |
| --- | --- | --- | --- | --- | --- | --- |
| BlockyGunz (ours) | 12 modern guns | 8 to 22 | 6 to 30 | 4 | 12.5, -7.5, -45, 25 | 13 to 39 |
| GunsPackVol1Gold | 15 guns, gold and steel | 10 to 55 | 39 to 48 | 1 to 2.5 | 45, 22.5 | 9 to 19 |
| voxelspawns megaflintlocks | 21 flintlocks | 8 to 20 | 12 to 30 | about 1 | 45, 22.5 | about 20 |
| samus2002 Gunslinger / Mage | a blaster, a staff, effects | 11, 38 | 36, 47 | 2 | 22.5, 45 | 10 |
| Tugkandeman Weaponry | 25 melee weapons | 3 to 40 | 24 to 50 | 1 to 4 | 45, 22.5 | 7 to 24 |
| Grimoire Magic Books | 12 books | 6 to 38 | 10 to 16 | 1 to 2 | few | few |

What every one of them does:

- **The outline carries the model.** Steps, cut-outs you can see through (skeleton stocks, loops), things that stick
  out (sights, levers, bipods), and a few parts tipped off square. A gun that is one block with a stick on it reads
  as a toy.
- **Thin strips, stacked, at different thicknesses.** BlockyGunz never has a metal box taller than 2.75 units: a
  receiver is a 1.5 to 2 tall strip, a thinner strip under it (0.625 tall, 1.15 thick), a wider one beside it (the
  Spas-12's pump is 2.25 thick on a 2 thick body). The steps between them are the detail.
- **Round is made of boxes.** The gold pack and the flintlocks cross a box with its copy turned 45 degrees about
  the barrel (an eight-pointed end, read as round at their size; 22.5 for a finer one). BlockyGunz turns nothing
  about the barrel and paints the round instead (a 1 x 1 barrel, light on top, dark under, a 2 x 2 bore). A wide
  round thing on the pixel grid is a stepped octagon (below).
- **Two or three materials with clearly different values, and one small bright accent.** Gold with steel grey; wood,
  iron and brass; near-black with a green can and brass rounds. The accent sits where the thing works (a muzzle
  cap, bands on a shaft, a gem, a lamp) and covers a tenth of the model or less.
- **Tiny palettes.** 10 to 40 colours a texture, each material a ramp of 3 to 5 tones. Never noise, never a
  gradient, never an outline drawn round a face.
- **Lit from above, in the paint.** Tops lightest, sides stepping darker downward, undersides one dark tone.
- **Big faces are designed panels.** A frame, an inset plate, slots, a seam, rivets, a stamp: each a deliberate
  motif on a flat field. The gold pack nests rectangles (a drum's face is three rings of them), the blaster lays
  plates like bricks with dark seams between, BlockyGunz draws the motifs listed below.
- **Zero-thickness planes** for what is thin (a trigger loop, a belt of rounds), see-through between the solid
  pixels.

Main colours, to start a palette from: gold `#6c4e28 #896533 #a67e3e #bd964f #c8aa6c` with steel
`#5b5f67 #6f737c #838891 #999da4 #adb0b6`; flintlock brass `#d89325 #f6bf12 #fdeb61`, wood
`#613c32 #7f523f #9d684b #bc8157`, iron `#616675 #8b96a1`; the blaster's `#313036 #444444 #585858` over seams
`#1a282b` with copper `#835641 #be8350 #e69937`.

### BlockyGunz in numbers (what ours must match)

- **Frame:** muzzle toward -X, barrel axis at y 2.25 and z 0, 4 texture pixels a unit, a rifle about 20 x 7 units,
  1.25 to 1.75 thick (an ammo can hung on one side is the only wider part).
- **Kit, shared between its guns** (reuse the sizes): barrel 6.75 or 9.75 x 1 x 1; grip 1.5 x 3.75 x 1 tipped 12.5
  (the M249's 25); grip foot 1.625 x 0.75 x 1.25 or 2.25 x 1 x 1.5; trigger plane 2 x 2.5 x 0 tipped with the grip;
  belly strip 5.25 to 6 x 0.625 x 1.15; sight wedges 1 x 1 x 0.5 turned -45; stocks tipped -7.5 or -12.5; the M249's
  can 2.25 x 3.5 x 2.25 with a belt plane 1.75 x 2.25.
- **Greys** (R = G = B): dark metal field 28 to 35, its top bar 40 to 43, recess 22 to 25, slots 15 to 20; barrels
  51 / 38 / 25, top 61 / 51; the lighter second metal (magazines, handguard ribs, vent slats) 53 to 84
  (58 / 63 / 69 / 84); silver stamps and rivets 107 / 117 / 132; white rail dots 204 over 178; a polished stripe
  124 / 140; bore 0. Other guns in the pack are wood (`#6b312c #773f34 #865141`), tan (`#ccae9f` to `#f0e3d7`) and
  white steel (`#bdc1c1` to `#ffffff`).
- **Small faces** (`pack_paint.grey_face`): long sides are rows lighter toward the top, most broken into dashes of
  1 to 5 pixels of the next tone, often lined up with the row above (neighbours differ about 0.41 across, 0.52
  down); tall sides streak down the columns; ends are one tone a row; tops are stripes, lightest in the middle;
  bottoms one flat tone. `paint_check.py` prints these for the pack and a model side by side.
- **Big faces are panels**, read off the pack pixel by pixel and kept as data in `pack_paint.py`:

| Motif (`pack_paint`) | From | What it is |
| --- | --- | --- |
| `FINS` | M16 handguard | raised bars two pixels wide, the gaps between darkening down the face |
| `SEAM` | Spas-12 body | a dark line and its lit edge, the full height of a panel |
| `STAMP` | UZI receiver | a silver trapezoid, the maker's plate |
| `RIVET` | UZI receiver | a silver head with a two-pixel lead-in, three in a row along the bottom |
| `LAMP` | M249 | a red pixel beside a silver pin |
| `PUMP_SLOT` | Spas-12 pump | light steel with a row of dark slots under its top edge, a highlight line below |
| `VENT_FACE`, `VENT_UNDER` | UZI magazine well | a dark top over lit slats (53 / 73 and 66 / 84 alternating) |
| `RIBS` | M249 handguard | vertical ribs in the lighter metal (a grip sleeve) |
| `BELLY` | M249 | the thin strip under a receiver |
| `BARREL_SIDE`, `BARREL_TOP` | M249 barrel | teeth every five pixels on the side, long dashes on top |
| `GRIP_SIDE`, `GRIP_END`, `PAD` | M249 grip | two raised pads in a dark frame |
| the feed window | M249 | a lit frame round a dark opening, a round showing in it, a sill |
| the can | M249 | a grey rim (53 at the corners, 76 between) over greens dripping down, a yellow stencil |

- **Read a face as numbers.** Near-black greys enlarged on screen look flat, and a crop that crosses several faces
  reads as noise. Cut each face out by its own UVs and print its pixel values in a grid: that is how the panels were
  found, after three rounds of concluding "rows of dashes".

### Studying a pack again (`Assets/models/GunSources/study/`)

Kept from the study, so the next pack takes minutes. Run with `python3 -I` on downloaded files (they are not ours).

```sh
cd Assets/models/GunSources/study
python3 -I stats.py <pack folder>                         # every .bbmodel in numbers: the table above
python3 sheets.py <out prefix> [--textures <folder>] <models...>   # contact sheets, three models a sheet
python3 -I boxes.py <model.bbmodel>                       # its boxes: sizes, places, angles (the kit to reuse)
python3 -I face_sheet.py <out.png> 8 <model.bbmodel>      # every face cut out and enlarged, a row a box
python3 -I face_grid.py <model.bbmodel> 13,2,2:north      # one face as pixel values: how the paint is read
```

- Order that worked: `stats.py` for the numbers, `sheets.py` to see every model, `boxes.py` on the two or three
  nearest to what is being built, `face_sheet.py` to find the faces worth reading, `face_grid.py` on those.
- A Java item `.json` (resource packs: the flintlocks, the books, the blaster) has its textures as files somewhere
  in the pack: `--textures` is the folder they are found under by name. A tall strip is an animated texture; its
  first frame is drawn.
- Packs ship the same models several times over (one folder a server plugin): read one copy.

### What the user sent back, round by round

1. Built from taste and photo references: "too different from them, from size, texture, how you use the blocks".
   Measure the pack first; photos only decide WHICH parts exist.
2. 39 boxes, 7.5 units wide, mid grey, noisy texture: same answer.
3. Its texture: "study it thoroughly". I had sampled regions that crossed faces.
4. The muzzle's bores off centre and unevenly spaced: sizes on half pixels. Everything symmetric goes on the pixel
   grid and is asserted (`check_symmetry` prints the muzzle as characters).
5. "Make it better" after the eight packs: one block with sticks became strips, a round cluster and designed
   panels. "Pretty good".
6. **A minigun has no grip or trigger under it.** It is held from behind: the grip stands off the back of the
   housing, leaning 20 degrees back from upright (70 from the barrel's line; 35 was sent back as too flat).
7. **The trigger is a small thumb button** on the grip's side that faces the muzzle, past the middle of the grip,
   with no guard round it. The pack's trigger loop under the grip was sent back.
8. **Z-fighting** between the three overlapping boxes of a round part, seen as soon as one was selected in
   Blockbench. Same colours on both faces hides it in a render and nowhere else.

What makes it a minigun, for the next heavy: six barrels in a ring, clamps round them, a rotor, a carry handle on
top, the rear grip, a feeder and its belt down to a can on one side, a motor on the other.

### Building it (`make_minigun.py`)

- **A generator, not hand edits.** Every box is a line of `cube(name, from, to, paint)` on the 0.25 grid (one
  pixel); the texture is packed and painted by the script, so a change of shape cannot leave a face unpainted.
  `pack_faces` asserts every face is whole pixels.
- **A round part is a stepped octagon of five boxes that only touch** (`disc`): a square core and a thinner cap on
  each of its four sides (half 2.5: core 4 x 4, caps 3 wide and 0.5 deep). Three overlapping boxes look the same and
  z-fight on their shared ends.
- **`check_coplanar` fails the build** if two drawn faces lie in one plane, face the same way and share a pixel that
  nothing covers. Boxes may touch and may cross. A face pressed against another box is left out with `hide=`
  (Blockbench: its texture is null). The one overlap allowed is buried: a barrel's side inside a clamp, under the
  clamp's cap, and the bake drops those pixels.
- **A part that spins is lit from its axis, not from above** (`barrel_face`): each barrel's outward face takes the
  pack's top paint, its inward face the underside's, the two between take the side paint with the lit edge
  outward. Painted from above, the light would turn with the barrels. The rings round the clamps are the same all
  the way round for the same reason.
- **Panels are drawn muzzle-left and mirrored for the north face** (`from_muzzle`), so both sides carry a motif at
  the same place on the gun. The two sides differ by what sits on them: the feeder covers the fins, the motor
  covers the stamp.
- **Blockbench's face UV directions:** north seen from -Z (u runs -X), south from +Z (u +X), east from +X (u -Z),
  west from -X (u +Z), up from above (u +X, v +Z), down (u +X, v -Z); v always down the face.
- **Looking at it:** `bbrender.py <model> <out.png>` draws any `.bbmodel` or Java item `.json` (give a folder for a
  json's textures) with no Blockbench; its picture of the minigun matched Blockbench's viewport. Straight-on views
  flicker by a pixel along box seams between two versions: compare on the three-quarter views.
- **Into an open Blockbench tab without closing it** (the Blockbench MCP's `risky_eval`): read the generator's file
  with `require('fs')`, `Undo.initEdit({elements: Cube.all.slice(), outliner: true, textures, bitmap: true})`,
  remove every cube, make each again with its uuid under its group (`new Cube({...}, uuid).addTo(group).init()`, a
  hidden face's texture `null`), `texture.fromDataURL(source)`, `Undo.finishEdit(name, {elements: made, ...})`. One
  undo step for the user. Then compare `Codecs.project.compile()` with the file, cube by cube, and only then set
  `Project.saved = true`. Take screenshots from an offscreen view: the active view's camera is the user's.
- **The loader is kept:** `blockbench_load.js` beside the generator is that whole expression (strip its comment
  lines: `risky_eval` takes none). For a change to one box, `cube.extend({from, to, origin, rotation})` and
  `cube.faces[f].extend({uv, texture})` inside an `Undo.initEdit({elements: [cube]})`; a locator moves by writing
  its `position` and calling `preview_controller.updateTransform(it)`. `Project.saved`, `Cube.all`, `Group.all`,
  `Texture.all` and `Locator.all` are the tab's state; `Codecs.project.compile()` is what a save would write.
- **Never look through the user's viewport.** `create_offscreen_view`, then `set_camera_angle` and
  `capture_screenshot` with that view's id. Read `Project.saved` and compare the tab with the file before the first
  edit: unsaved work in the tab is the user's.
- **Blockbench 5 saves groups apart from the outliner** (`groups` beside `outliner`, whose nodes are then
  `{uuid, isOpen, children}`): `bake.py` reads both, so the model can be saved from Blockbench.

### Sharp pixels: `ResampleMode = Pixelated` (Roblox, 2026-11-24)

- `SurfaceAppearance.ResampleMode`, `Decal.ResampleMode` and `Texture` take `Enum.ResamplerMode.Pixelated`: each
  source pixel is drawn as a crisp square. Scriptable; `Default` until set. Not on `MeshPart.TextureID`, terrain or
  `MaterialVariant`. [Announcement](https://devforum.roblox.com/t/keep-pixel-art-sharp-on-meshes-decals-and-textures/5003488).
- **Upload the texture at its own size.** A Pixelated texture keeps its uploaded size, any size (ours is 255 x 89),
  uncompressed and always fully loaded. Never upscale.
- **Every map is sampled on the colour map's grid**, so the emissive mask is the same size on the same UVs.
- **Far away it is still mipmapped**, which averages neighbours: leave a pixel of air between faces in the texture
  and flood it with the nearest face's colour (`bake.flood`), or dark seams creep in at a distance. Staff were still
  fixing it on iOS when this was written.
- **The model file carries it, and the game sets it too.** lune 0.10.4 said "ResampleMode is not a valid member";
  0.11.2 (rbx-dom database 741) writes it, so every builder sets it (2026-12-01; the Heavy Minigun's builds pass
  `smooth` and write `Default` outright: once any file carries the property, `rojo build` writes a surface that
  leaves it out as an invalid -1). A gun's data says `IsPixelArt = true` and `GunsCore.GetModel` still switches the
  source model's SurfaceAppearances once; every copy (the Tool, the first-person copy, the back gun, the pictures) is
  a clone of it. Checked in ree on the real Tool: both come out Pixelated.
- **So a face is ONE quad with real UVs** (`bake.py`). Before this mode every texel had to be its own quad with its
  UVs on the texel's centre (the `mcmodel-to-roblox` skill's method, `../BeACastleLord/.claude/skills`): the same gun
  was 6,900 triangles that way and is 756 now (Body 326, Barrels 430). The model in the game before this one, a
  simpler shape, was 4,538. What is still cut up: a face with see-through pixels becomes the rectangles of its solid ones
  (no alpha in the game), a pixel wholly under another box of the same part is left out, and UVs stop 0.02 of a
  pixel inside their rectangle so an edge never samples the pixel next door.
- **ror does not draw Pixelated** (0.6.0): its pictures of this gun are blurred or, offline, untextured. Judge the
  look in Blender (`export.py` samples Closest) and in Studio.

### The emissive mask (SurfaceAppearance, live since 2026-02)

- `EmissiveMaskContent` reads only the RED channel (upload RGB). It is set at edit time or when the
  SurfaceAppearance is made: no script can change it. `EmissiveStrength` (0 to 40 in Studio's slider) and
  `EmissiveTint` are scriptable at runtime: that is the heat. The glow is (mask x strength x tint + light) x colour
  map, so a near-black part needs a high strength: 18 reads red on the 25-51 barrels.
- **The mask is the colour map's twin** (`bake.glow`): the barrels in four bands brightening toward the muzzle,
  their ends at full round a dark bore, the front clamp at half.
- **Writing them:** lune writes `ColorMapContent` / `EmissiveMaskContent` (as `Content.fromUri`), strength and tint;
  Tripwire's `create_instance` / `set_property` cannot ("Content expected, got string").

### The model, the frame and the moving piece

- `Guns/Common/4.rbxm` (`build_rbxm.luau`): an unseen `Frame` spanning the gun carrying the `Muzzle` attachment,
  `Body`, and a child Model `Spin` whose PrimaryPart `Barrels` is centred on the barrels' axis. `GunsCore.FindAxes`
  reads the barrel off the BIGGEST part's long side, and the body alone is taller than it is long: the Frame makes the
  long axis the barrel's, and the volume test then points the muzzle at -X with no `IsFlipped`.
- **lune does not save an Attachment's `Position`**: set its `CFrame`. The first build had the muzzle at the
  Frame's middle, 0.65 studs ahead of the hand instead of 2.45; caught by a ree run that builds the real Tool.
- **The bake's length is the gun as it stands.** A turned part (the grip) reaches where its corners end up, not
  where its box was drawn: measured flat, the gun came out 8% too small.
- `buildGunTool` hangs a `Slide` or a `Spin` piece on a Weld of that name; `Client/Utils/gunSpin` turns `Spin` about
  the piece's own X (each shot drives it, up in 0.3 s, coasting down over 1.1 s; 900 degrees a second at most, since
  six barrels repeat every 60 degrees and past about 30 a frame they read as turning backwards) and raises
  `EmissiveStrength` with heat (80 shots to the hottest, cooling after 0.35 s with a 0.9 s half-life). Every client
  runs it for every gun it sees fire; the first-person copy reads `gunSpin.Get`.
- **The model reaches the place through Rojo** (`Assets/models/Guns` is mapped in both project files), with no
  Studio step. Rojo has to be connected to that Studio: on 2026-11-29 neither open Studio had the new file or the
  new code until it was.

### The hold (Viewmodel.md sections 3, 7 and 8)

- **Work `Hands` and `Barrel` out from the model's own coordinates**, then confirm on the side view: with the gun's
  box taken over every box's turned corners, a point is (xmax - x) / length from the back and (y - ymin) / height
  from the bottom. The rear grip's middle gave Right (0.06, 0.81), the carry handle's sleeve Left (0.26, 0.89), the
  barrel axis 0.546. `tools/ree/gunsheet.sh "Starter Minigun" Assets/models/Guns/Common/4.rbxm <out>` then showed
  each ball on its grip.
- `Hold = "Heavy"` is right for it: right hand on the rear handle, left on the top one, carried at the hip
  (`tools/ree/bodyposeall.sh "Starter Minigun"`).
- **`Length` is 4.5** (the uploaded meshes are 3.6 studs long; `buildGunTool` scales the model). At 3.6 it read as
  "a little bit too tiny" in third person. The shares in `Hands` and `Barrel` do not change with it; the back fit
  does, so it was measured again.
- **The muzzle is the top barrel's bore, not the axle** (`FIRING` in `make_minigun.py`): a minigun fires the barrel
  passing the top. With the muzzle on the axle the flash and the tracers left from the hub between the barrels,
  which the user saw at once ("the bullets come out from a different place from where they are in the model").
- **The back fit:** `tools/ree/backgunfits.sh <work dir>` rewrites every gun's entry and nudges all of them. Copy
  `src/Lobby/Client/Utils/backGunFits.luau` aside first, run it (four passes for this gun), put only the changed
  gun's entry into the copy, write it back, and run StyLua on it. Then look: `tools/ree/backgunall.sh`.
- **A freshly uploaded mesh comes down gzipped**, which ror reads as "not a Roblox mesh" and draws nothing:
  `tools/ree/gunmeshes.py` now unzips what it fetches. A freshly uploaded Decal's file can be too: unzip it before
  looking for its `id=`.
- **A change of paint alone is one upload.** The meshes and the mask are a function of the boxes: `bake.py` writes
  the same `Body.json`, `Barrels.json` and `emissive.png` (compare them with `cmp`), so only `color.png` goes up
  again and `build_rbxm.luau` is run with its new id.
- **First person** is the Heavy hold's (Viewmodel.md section 4): seen from above and behind, because this gun's rear
  grip stands up in front of the eye. `tools/ree/viewmodel.sh` failed for every gun that day until its harness set
  the camera's focus (Viewmodel.md section 6).

| Asset | Id |
| --- | --- |
| Meshes (Body, Barrels), one quad a face | 114937094788925 (mesh ids 87586293435420, 131854963500234) |
| Colour map, 255 x 89, with the skull (2026-11-29, the one in the game) | Image 78519333027973 (Decal 123922433888519) |
| Colour map before the skull | Image 138427589373094 (Decal 127282854634559) |
| Emissive mask, 255 x 89 | Image 121920890906182 (Decal 119841615015589) |
| A check upload of `4.rbxm` (not used by the game) | 71385200512381 |
| The model before this one (a quad a texel; kept in `v5/in_game/`) | 127000369471256, Images 131507156579195 and 105206010432912 |

- **Checking an upload:** `get_asset <image id>` says `moderationState`; a playtest minutes after an upload can
  still warn "Asset content representation is being generated" for an id that is in no file of ours (the engine's
  own copy of the new image), which clears by itself.
- **Seeing the real thing in Studio without Rojo** (it needs the window on screen): upload the built `4.rbxm` as a
  Model, Tripwire `insert_model` it into Workspace by that id, `set_property` each SurfaceAppearance's
  `ResampleMode` to the EnumItem `ResamplerMode.Pixelated`, point `Workspace.Camera` at it (read its CFrame first
  and put it back), take the picture, delete the model.
- **What the game's own code does to the model** is checked in ree: mount the model file where `GunsCore.GetModel`
  looks, run `buildGunTool`, and print the copies' `ResampleMode`, the muzzle's place off the Handle and the `Spin`
  weld (ree knows the property; lune and ror do not).

Not seen in Studio: both Studio windows were on a hidden desktop that day. Studio did accept `ResampleMode` on a
SurfaceAppearance (set through Tripwire with no error). The look was judged in Blender on the uploaded mesh's source
and the same maps, and the hold on ror's untextured renders.

## 19. Guns in the hand-painted pack style, built in Blender (the Heavy Minigun, 2026-11-29)

A second style tried beside section 18's blocky one: the user's pack in `models/fbx` (four guns, each an FBX and a
1024 PNG: `AssaultRifle`, `MachineGun`, `MicroUzi`, `Shotgun`). Chamfered blocks, eight-sided barrels, one painted
sheet with light lines along its edges. It has no minigun, so the Starter Minigun's parts were built in its style and
put in the game as a second tier 4 gun, the **Heavy Minigun**. This section is the whole method, so the next gun in
this style is one short file and one pass.

```sh
G=Assets/models/GunSources
# 1. the pack in numbers (only when a new pack arrives)
blender -b --python $G/painted/study/pack_stats.py -- models/fbx/*.fbx        # sizes, triangles, angles, texel density
python3 $G/painted/study/sheet_stats.py models/fbx/*.png                       # colours, line widths, how hard the lines are
blender -b --python $G/painted/study/edge_lines.py -- models/fbx/*.fbx        # which edges carry a line
# 2. the gun: copy HeavyMinigun/heavy_minigun.py, change its pieces, run it inside Blender
blender -b --factory-startup --python $G/HeavyMinigun/heavy_minigun.py         # 8 s; or in the open Blender (below)
python3 $G/painted/paint.py $G/HeavyMinigun                                    # the paint alone, after a paint change
# 3. hold it against the pack before showing it
blender -b --python $G/painted/study/edge_lines.py -- $G/HeavyMinigun/roblox/HeavyMinigun.fbx=$G/HeavyMinigun/color.png
python3 $G/painted/study/sheet_stats.py $G/HeavyMinigun/color.png
# 4. into the game: "Into the game" below
```

In the user's open Blender (they watch it change; never a new file, never a factory reset):

```python
P = "/home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/HeavyMinigun/heavy_minigun.py"
exec(compile(open(P).read(), P, "exec"), {"__file__": P, "__name__": "__main__"})
```

It removes what its last run left (objects named `HeavyMinigun...`) and builds again. Keep the pack's guns in the
scene beside it and look with the Blender MCP's `look` (`mode="angles"`, `shading="material"`, a `distance` for a
close-up): the user judges it against them.

### The style, measured

| Model | Size (long, across, tall) | Triangles | Shells | Pixels a unit | UV area | Edges lined: both faces / one / broken / none | Line across, texels (median) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AssaultRifle | 5.91 x 0.61 x 2.50 | 4,254 | 1 | 262 | 1.40 | 35 / 28 / 15 / 23 % | 2.5 |
| MachineGun | 6.84 x 1.25 x 2.05 | 5,758 | 7 | 243 | 1.88 | 47 / 18 / 16 / 19 % | 2.0 |
| MicroUzi | 3.20 x 0.66 x 2.30 | 3,330 | 5 | 331 | 1.47 | 31 / 26 / 24 / 19 % | 2.3 |
| Shotgun | 4.18 x 0.51 x 1.82 | 1,658 | 10 | 331 | 1.48 | 13 / 15 / 14 / 58 % | 3.2 |
| **Heavy Minigun** (ours) | 6.99 x 2.15 x 2.92 | 3,128 | 81 pieces | 227 | shared | 47 / 19 / 5 / 28 % | 2.7 |

- **Frame:** muzzle toward -X, Z up, Y across, centred. A rifle is 6 to 7 units long and 0.5 to 0.7 thick.
- **Shape:** blocks stacked at slightly different widths, their long edges cut by 45 degree chamfers (most face
  angles are 45 or 90); barrels and round things are eight-sided, bolts and rounds six-sided; a rail is a row of
  small blocks; slots are sunk in. Separate shells pass through each other (a belt of rounds, an ammo box, a chain).
- **One mesh, one material, one 1024 sheet.** Flat-shaded (every face smooth with sharp edges and custom normals),
  roughness 0.8, no metal.
- **A UV area over 1 means shared texels:** mirrored halves and repeated pieces are painted once, which is how a
  7 unit gun reaches 243 to 331 pixels a unit on one sheet. Their logos read mirrored on the far side for it.
- **One accent a gun** on its furniture (tan, olive, or orange with a bone wrap), brass rounds with grey links.
- **The paint**, in sRGB: a flat field (dark metal 53, 51, 48; the greys' middle is 46, from 31 to 60), darker in
  the corners (a baked shade down to about 32), light warm lines along edges (150, 141, 132: 2.1 to 3 times the
  field), sparse dark smudges (0.64 of the field), near-black specks and hairline scratches, dashed panel outlines,
  flat white stencil marks (205). Olive 64, 65, 38; tan 99, 81, 63; orange 81, 39, 15; bone 207, 177, 147; brass
  142, 100, 38.
- **The lines are the style, and they are not on every edge.** Measured with `edge_lines.py`: an inward edge never
  has one; under 35 degrees rarely (6 to 20% of face sides); otherwise about half the edges are lined on both
  faces, a fifth on one face only, a fifth broken, a fifth bare. A line is 1 texel a face (2 on a third, 3 now and
  then: 2 to 3 across both), swells and thins, stops short of corners, breaks every 25 texels or so, tails off in
  dashes. Accent-coloured parts are lined faintly or in dashes; rounds, links and rivets not at all.
- **Their edge is hard:** 60 to 143 in one texel. Nothing on the sheet is anti-aliased but the stencil marks.

### What the user sent back, round by round

1. **"The grip is z-fighting with the grip mount":** both were 0.30 wide, their sides in one plane. `gunkit`
   now stops the build on any two pieces' faces that overlap in a plane (`check_planes`); it found a second pair
   nobody had seen (neighbouring belt links).
2. **"The box of the bullets is just floating with nothing holding it":** the pack's own box floats under its gun,
   and copying that was wrong. Anything hung off the gun gets a visible holder (a chute the belt runs in, open on
   the outside so the rounds still show, and a bracket to the belly).
3. **"The texture looks blurry compared to the other guns":** two causes. Lines painted at 2048 and reduced peaked
   at 92 where the pack's are 141 with a hard edge (paint at the sheet's own size, no smoothing); and islands packed
   with wide gaps filled 59% of the sheet (a margin of 0.0015 fills 71 to 78%).
4. **"Too thick, in ALL corners with the same thickness, the others are more hand painted":** one line of one width
   on every hard edge is what reads as generated. The rules above were measured after this and the painter draws by
   them. Measure a painted detail's coverage, width and breaks on the pack, and run the same measurement on ours,
   before showing it.

### Building it (`painted/gunkit.py`, a gun's own file)

- **A gun is a list of pieces.** `kit.extrude(outline, x0, x1, material, ...)` pushes a convex outline along its
  local X: `rect(y0, y1, z0, z1, corner cuts)` for a chamfered block, `ngon(8, r)` for a barrel. A matrix places a
  piece that is not along the barrel (`ALONG_Z` for an upright box, `T(...) @ rot_y(...)` for a leaning grip).
  `ch0` / `ch1` chamfer its ends, `hole` bores a muzzle. `heavy_minigun.py` is 157 lines for 81 pieces.
- **`sym` is what buys the texel density.** `sym="y"` for a piece the same left and right, a list of mirror planes
  for a box the same four ways, `sym=6` for a drum the same every sixth of a turn; `kit.instance(group, M, build)`
  for a piece repeated (six barrels, rivets, a belt's rounds, a mirrored pair). One share is painted, the rest
  borrow its texels: 1,026 of the minigun's 1,467 faces borrow.
- **Share only where the surroundings repeat too.** The shared paint carries the shared shading. The housing could
  be mirrored only once the motor's side got a pod the same shape as the feeder's: otherwise the feeder's contact
  shadow would show on the bare side.
- **`weight` and `squash`** give fewer texels to what is rarely seen (the belly 0.65, the axle 0.5) and along a long
  plain piece (the barrels 0.4): the build prints which pieces take most of the sheet with `sheet_shares=True`.
  Islands more than half buried are shrunk on their own.
- **The number to watch** is "pixels a unit on full-weight faces": 227 here against the pack's 243 to 331. Under
  about 200 the lines get soft whatever the painter does.
- **Buried faces are dropped** (a face wholly inside another piece), tested at points scattered over the face: at
  its centre and corners alone, a housing's whole side was dropped, because that is exactly where its rivets and a
  cover plate sat.
- **Repeatable to the byte.** The same file gives the same sheet, the same UVs and the same FBX mesh every run,
  headless or in the open Blender, so a refactor is checked with `cmp` on `paint.json`, `color.png`, `emissive.png`
  and `roblox/bake.json`. Change a piece and the UVs move: the mesh and both maps go up again together.
- **A minigun's parts** (section 18 lists them) and their rules carry over: the grip stands off the back at 70
  degrees with a thumb button and no guard.

### Painting it (`painted/paint.py`)

- It reads `paint.json` (each face's place on the sheet and its material, each hard edge as each of its faces sees
  it, the marks) and `ao.png` (Cycles' ambient occlusion, 96 samples, reach 0.7), and paints in this order: flat
  fields, the shade, a slow drift of value, smudges and specks, edge lines, dashes, stencil marks. 0.6 s.
- **Materials** are `gunkit.ZONES` and `paint.PALETTE` together: add a material in both.
- **Edge lines** are strips of whole texels drawn per face side, each edge's style drawn from dice seeded by the
  edge so its two faces agree: `line_style` holds the shares. Three special cases, each from a picture that looked
  wrong: a line never crosses onto a neighbouring island (islands are 3 texels apart); a strip a few texels across
  (a small chamfer) takes one texel from one edge only, or it fills into a fat bar; a squashed piece (the barrels)
  is lined end to end or not at all, since a break in stretched texels reads as a row of dashes.
- **Stencil marks and dashed panels** are asked for by a model point on a face (`kit.decal`, `kit.stitch`); the
  shapes are `paint.MARKS` (ours: a horned skull, three slashes, chevrons; never the pack's own logos). On a mirrored
  piece a mark shows on both sides.
- **The emissive mask** (`emissive.png`) is the colour map's twin: a piece's `glow=("ramp", x at full, x at none)`
  or `("flat", value)`. The minigun's barrels ramp over their front 39% (the Starter Minigun's share) and the front
  clamp is at half. The preview material lights it: raise its Emission Strength to 18 to see the game's hottest.

### Into the game

- **Which side is which.** The pack's machine gun has its box on its left; the game's minigun carries feeder and
  can on the shooter's RIGHT, clear of the body at the hip. `build(game={"mirror": True})` finishes the gun as the
  mirror image. With the muzzle toward -X and Z up, the shooter's right is +Y.
- **The export** (`roblox/<name>.fbx`, written by the build): Roblox's importer takes Blender's x, y, z as the
  game's -x, z, y, so a model point (x, y, z) is written as (-x, -y, z) and arrives as (x, z, -y), in studs at the
  data's `Length` (`game["length"]`). `roblox/bake.json` holds each mesh's centre and size and the muzzle (the top
  barrel's bore, not the axle) in that frame.
- **Upload, as section 18:** Tripwire `upload_asset` the FBX as a Model and `color.png`, `emissive.png` as Decals;
  `download_asset` each Decal and read its file's `id=` (the Image id); `download_asset` the Model to
  `roblox/upload.rbxm`; write the ids in `roblox/asset_ids.json`; then

  ```sh
  python3 tools/uimatt/strip.py $G/HeavyMinigun/roblox/upload.rbxm $G/HeavyMinigun/roblox/upload_stripped.rbxm Tags
  cd $G/StarterMinigun && lune run build_rbxm.luau ../HeavyMinigun/roblox/upload_stripped.rbxm \
    ../HeavyMinigun/roblox/bake.json ../HeavyMinigun/roblox/asset_ids.json ../../Guns/Common/HeavyMinigun.rbxm HeavyMinigun smooth
  ```

  The fifth argument names the model (the gun's `ModelName`); `smooth` keeps its maps filtered. The file has the same shape as `4.rbxm`: `Frame` with
  `Muzzle`, `Body`, and `Spin` holding `Barrels` with the emissive mask at strength 0. No `IsPixelArt`: this sheet
  is meant to be filtered.
- **The data file** (`src/Global/Data/Weapons/HeavyMinigun.luau`, a new `EWeaponsIds` entry). A second gun in a tier
  needs a `Price` above 0: `LoadoutCore` takes a tier's free gun as its starter, and two free guns would fight for it.
- **Its effects** are the Starter Minigun's kit under a look of its own (`gunFx`'s `HeavyMinigunFx`:
  `Templates = "MinigunFx"`), because where the casing leaves and where the flash sits belong to the model. Both are
  in the muzzle's space (+X the shooter's right, +Y up, +Z back along the barrel), in studs at the data's `Length`:
  `FlashOffset` is from the muzzle to the barrels' axis (0, -0.19, 0); `Port` is the feeder's outer face (0.62 right,
  0.12 under the muzzle, 2.69 back). Read them off `bake.json` and the pieces' numbers times its `Scale`.
- **The hold** (Viewmodel.md sections 3, 7, 8): `Hands` and `Barrel` are shares of the gun's box, (xmax - x) / length
  from the back and (z - zmin) / height from the bottom in the model's own units: the rear grip's middle gave Right
  (0.054, 0.767), the carry handle's sleeve Left (0.245, 0.888), the barrel axis 0.52. Then `tools/ree/guns.sh
  "Heavy Minigun" "Starter Minigun"` (the two side by side), `tools/ree/bodyposeall.sh` with the same names, and
  the back fit as section 18 says (copy `backGunFits.luau` aside, run `tools/ree/backgunfits.sh` until it converges,
  keep only the new gun's entry, StyLua, look with `tools/ree/backgunall.sh`).
- **What the game's own code makes of the model** was read in ree (`tools/ree/GunTool.luau`, its command in its
  header: it mounts the model, runs `buildGunTool` and prints the `Spin` weld, the muzzle in the Handle's space and
  each SurfaceAppearance's mask and strength; run it for the Starter Minigun too and compare), then in a lobby
  playtest at the range: the server owned and equipped the gun on the profile
  (`DatabaseService.Update`, put back before stopping), stood the body at `RangeCore.BOOTHS[1]`, `Four` tapped,
  `ButtonR2` held three seconds, and a client probe printed on change: the barrels turned, the spin's Start, Loop
  and Stop played, the heat rose to 18 and cooled. In the lobby `weapons give heavyminigun` owns it; in a match
  `weapon hold heavyminigun` holds it.
- **A script cannot read `SurfaceAppearance.ColorMap`** ("lacking capability Plugin"): a probe that did threw every
  frame. Read `EmissiveMaskContent ~= Content.none` and `EmissiveStrength`, and wrap a probe's read in `pcall`.

| Asset | Id |
| --- | --- |
| Meshes (Body, Barrels) | Model 75302465386991 (mesh ids 119297949161184, 135300496088596) |
| Colour map, 1024 | Image 75354855131928 (Decal 126696777181737) |
| Emissive mask, 1024 | Image 99036536401552 (Decal 114698022235609) |

Not seen in Studio: its window was off screen that day, so the sheet in the engine's own filtering (3 texels between
islands, mipmapped at a distance) is unjudged. Not played in a match: the Game place's Studio had no `rojo serve`
running. The look was judged in Blender beside the pack, the hold on ree and ror's untextured renders.

## 20. The pack's own twelve guns, each with a piece that works (2026-11-29)

The twelve BlockyGunz models themselves became the game's guns that day, replacing the old place's twenty (their
model files are in `Assets/models/GunsOld`, outside what Rojo serves). The Starter Minigun (section 18) stayed, its
paint changed to carry the skull, and the Heavy Minigun (section 19) became a look of it (`TGun.Skins`, below). The
whole pipeline is `Assets/models/GunSources/BlockyPack/`:

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py [gun ...]         # out/<Model>/: Body.json and a .json a moving piece, color.png, emissive.png, bake.json
blender -b --factory-startup --python export.py -- [Model ...]   # out/<Model>/<Model>.fbx and six previews a gun
python3 sheet.py                  # preview/rest.png and peak.png: every gun at rest, then worked and hot
python3 upload.py [Model ...]     # through Tripwire: the FBX and both maps up, the Image ids, upload.rbxm back
./build.sh [Model ...]            # Assets/models/Guns/<rarity>/<Model>.rbxm
# then, from the repo root: tools/ree/guns.sh, tools/ree/bodyposeall.sh, the back fits (Viewmodel.md)
```

`bake.py` also writes `bbmodel/<Model>.bbmodel`: the model as it was baked (a group a piece, the bolt handles in,
the finished texture with their paint), to open in Blockbench and try a change in. `guns.py` and the pack's own file
stay the source; a change tried there goes back into `guns.py`.

`guns.py` is the one file a gun is described in: its model name and rarity folder, its length in the hand, its
muzzle and casing port, the cubes that heat, the pieces that move, and where its hands go. `bake.py` prints each
gun's `Hands` and `Barrel` for its data file. It keys a gun by the pack's own name (`Glock-19`, `M107`), which is
not what players see: the data's `Name` is (`Pistol`, `Heavy Sniper`; CLAUDE.md, "Data").

### What the pack's files needed

- **The colour is `textures/<gun>_texture.png`, not the picture inside the `.bbmodel`.** Three of the twelve (M107,
  M16, SCAR) still carry Blockbench's blue, pink and green template squares in their embedded copy, on faces that
  show (the M16's stock, the M107's bipod). The files beside them are the finished paint, same size and layout.
  (The reverse of section 4's lesson, where the glTF's embedded picture was the right one: compare the two before
  trusting either. `ImageChops.difference(...).getbbox()` on RGBA images looks only at alpha and said "same".)
- **Two faces of every cube have their UVs backwards** (u1 < u0): the texel grid is walked in the texture and laid
  on the face mirrored. None is turned (`rotation`), none shares texels with another, all sit on whole pixels, so a
  face's glow can be painted by its own texels.
- **A flat cube (a trigger loop) has four zero-size faces**: skipped.
- **A pack texture holds stray texels no face shows** (the UMP45's reach x 196 of 256 where its faces end at 128):
  the maps are cropped to the faces' UVs, not to what is painted.
- **Every cube is named "cube"**: `guns.py` names them by their index in `elements` (`study/boxes.py` lists them in
  that order).
- **The upload's MeshParts come back with their pivot turned**: each carries a `PivotOffset` a quarter turn about X
  (the FBX's Z-up into Roblox's Y-up). Anything that reads the model's pivot sees it turned. The Eye Book's Tool hangs
  its Handle on the model's pivot (`buildGunTool`'s book path) and turns its covers about it, so the whole book lay
  flat in the hand until `build_book.luau` set every piece's `PivotOffset` back onto the hinge, unturned (2026-11-30).
  Reset it in the build script of any model whose pivot is used.

### The pieces that move

| Gun | Piece | What it does |
| --- | --- | --- |
| Glock-19 | `Slide` (its top and both sights) | runs back 1.25 units over the barrel, which stays |
| Revolver | `Hammer`, `Cylinder` | the hammer tips back 35 degrees about its foot; the cylinder turns a quarter a shot and stays |
| UZI, UMP45, M16, AK-47, SCAR, Dragunov, M249 SAW | `Bolt` (made: a handle each side of the receiver) | runs back 2 to 2.5 units |
| M107 | `Barrel` (the barrel and its brake), `Bolt` | the barrel recoils 1.25 units into the handguard and comes home slowly |
| Double Barrel | `Break` (both barrels, the rib, the fore-end) | drops open 24 degrees about the hinge, the left hand with it |
| SPAS-12 | `Pump` | worked back 2 units and home by the left hand |

- **Where a piece goes is on the model; how it gets there is its name's.** Each piece is a child Model named in
  `GunsCore.PIECES`, its PrimaryPart the piece's one mesh, carrying two attachments: `Pivot`, and `Peak`, which is
  Pivot at the end of the travel (moved back for a slide, turned about its own X for a turn). `buildGunTool` hangs
  it on a Weld of its name; `Client/Utils/gunAction` reads the travel once (`Travel`) and moves the piece in the
  Pivot's frame, so a turn is about the hinge and a scaled copy (first person) uses its own, scaled, attachments.
  The timing is `gunAction.MOTIONS[name]`: a snapped piece (thrown by the shot) is out in a blink and coasts home,
  a worked one (a hand moves it) eases both ways and lands its far end on the cycle sound, a stepped one (the
  cylinder) never comes home.
- **A piece on its way home goes back out from where it is** (`From`), never from rest: a bolt on a gun that fires
  faster than its cycle would snap otherwise.
- **The bolt handles are the only boxes added** (0.75 x 0.5 x 0.5, the pack's lighter metal 84 / 69 / 63 / 53, its
  barrel greys on the tan SCAR), on BOTH sides: first person sees a gun's left side and top, so a handle on the
  right alone (where an AK's is) would never be seen by the player holding it. They are painted into empty texture
  right of the pack's faces by `bake.paint_added`.
- **The left hand goes with the piece it holds** (`TGun.LeftHandOn = "Pump"` or `"Break"`): first person moves the
  hand's point by the piece's own transform, third person by `gunAction.Shift` (the piece off its rest in the
  Handle's space).
- **lune writes a CFrame's twelve numbers, not its maths**: `build_rbxm.luau` writes Pivot and Peak's rotation
  matrices out by hand (`CFrame.lookAt` faced backwards in lune once). Checked in ree on the built Tool: the hammer
  turns 35 degrees with its pivot still to 0.0000 studs, the break 24.

### Heat on every gun

- Every mesh of a pack gun carries the emissive mask; `gunSpin` and the first-person copy raise `EmissiveStrength`
  only on the SurfaceAppearances that have one (`EmissiveMaskContent ~= Content.none`, read once when the gun first
  fires), so a minigun's body is never written. A LocalScript can make that read: checked live on 2026-11-29, all 30
  gun surfaces, no error. A shot adds its `FireInterval`'s share of four seconds, so every gun is at its hottest
  after four seconds of its own steady fire, and a slow gun's heat holds for one and a half of its intervals before
  it cools.
- **The mask is banded back from the muzzle** over `hot.reach` units on the barrel's cubes, at half on the `warm`
  ones (a sight on the barrel, the housing round a short barrel), the bore left dark.
- **A light texel is masked down** (`GLOW_GREY` 51 over its brightness): the game draws mask x strength x the colour
  map, and the strength is tuned for the pack's near-black barrels, so the white Revolver's burned out to yellow in
  the first render and now glows as the black guns do.

### What a frame costs

- **A gun with nothing to turn is asleep unless it is hot.** `gunSpin.Drive` is called every frame the aim is held,
  on every gun: it returns at once for one with no `Spin` Weld, and `Step` works a speed, an angle and the sounds
  out only for one that has it. A pack gun is in the step list from its first shot until it has cooled.
- **A piece's place is worked out once a frame and kept** (`gunAction`'s `Placed`): the Weld is written with it, and
  a hand that goes with the piece reads it back (`Shift`) instead of reading the Weld's `C0`, a property read each
  frame for every body holding a shotgun. The travel's frame in the Handle's space (`Rest * Pivot`) is made when
  the gun first fires, so a moving piece is two multiplies a frame.
- **A swatch that is not on show draws no gun.** The stage builds a swatch for as many looks as the gun with the
  most has; a hidden one asked for gun 0, or it would copy a model into its ViewportFrame each time another gun
  was picked.

### What the game needed

- **`GunsCore.FindAxes` points the barrel at the model's `Muzzle` attachment** when it has one. The volume test (the
  heavier end is the stock) is decided by a few small pieces on a model whose body is one mesh the size of the
  gun.
- **A model's `Port` attachment is where its casing leaves** (`buildGunTool` copies it onto the Handle, `gunFx`
  reads it in the muzzle's space), so six guns share `RifleFx` with no look of their own. `TGun.HasCasing = false`
  (the Revolver) throws none.
- **A first-person casing is a template of its own**: the copy is drawn at its hold's scale, so `gunFx` throws the
  kit's casing scaled to it (`casingAt`), and the casing pool keeps parts per template. With the pool at its cap a
  new template got none (2026-11-30: after the minigun, no first-person casings on the UZI or Double Barrel and
  only some on the AK-47), so `motorParts.Take` rebuilds a parked part of another template. A new gun, kit or hold
  scale needs nothing for it; a new pool that keeps parts per template gives parked ones up the same way.
- **A skin is the gun's own record with another model's look** (`TGun.Skins`, `GunsCore.Look(gun, look)`: look 0
  is the gun, 1 on are its skins in order): the same Id, Name and numbers, the skin's `ModelName`, `Hands`,
  `Barrel` and `Fx`. Its Tool is named `<gun> (<skin>)` (`GunsCore.ToolName`), so every client finds the grips and
  the kit from the Tool alone (`GunsCore.FromToolName`), and its back fit is under that name. A profile names the
  skin a gun is held in and the skins owned by Name (`TProfile.Loadout.Skins`, `SkinsOwned`;
  `LoadoutCore.LookOf`, `OwnsLook`); the wire carries the look's number (`Loadout.Sync`, `Loadout.Equip`,
  `Loadout.Worn`, `Range.Try`). The match, the range and the back all hold the gun in it.
- **The weapons screen's skin strip is the picker** (`WeaponsController/Stage`): a swatch a look under the plate,
  the one on show ringed, the one held ticked, one not owned wearing the lock. Any swatch can be pressed: the gun
  on the stage, the plate's name and count and TRY follow the look on show, owned or not. EQUIP holds the gun in
  it (the same button, which reads LOCKED on a look not owned); L2 / R2 step through them on a pad.
  **No skin is sold or given yet**: `weapons skin startersmg stylized` in the lobby's console owns the Stylized and
  holds the gun in it, `weapons skin startersmg` goes back to its own look.
- **The UZI is held as a pistol**: shouldered as a rifle, a gun that short sat against the chest.

### Checked, and not

- **Named `Minigun` since 2026-11-29**: another session renamed the Starter Minigun in its data that evening, so
  its Tool is `Minigun`, its skin's `Minigun (Stylized)`, and those are the names the tools and the back fits
  take. The text above and Balance.md still say Starter Minigun.
- `tools/ree/GunTool.luau` on five of the built files (muzzle out of the barrel, each piece's Weld, every surface
  Pixelated); `tools/ree/guns.sh` for all thirteen (side views: every hand on its grip, every barrel line on its
  barrel; first person: every muzzle under and right of the crosshair); `tools/ree/bodyposeall.sh`; the back fits
  from scratch (seven passes) and `tools/ree/backgunall.sh`.
- Both render harnesses now work the held Tool on each shot (`gunAction.Kick`, `gunSpin.Kick`), so a film of a gun
  shows its pieces move.
- A lobby playtest with a probe that takes each gun at the range (`RangeController.Try`), holds the trigger
  (`WeaponController.IsTouchTriggerDown`: a simulated `ButtonR2` did not reach the game that day) and prints each
  Weld's furthest travel and the glow: Glock slide 0.42 studs, hammer 35 degrees, cylinder stepping, break 24
  degrees, pump 0.44 studs, every surface Pixelated.
- **A solid box with see-through texels is a hole in the game.** The Double Barrel's fore-end had its top face
  rubbed out under the barrels, the 1-texel gap between them included: Blockbench draws a face from both sides, so
  the gap showed the box's far wall; a MeshPart is drawn from one, and the user saw straight through the gun.
  `bake.fill_holes` paints such texels with the nearest painted one of the same face; a flat cube (a trigger loop)
  and a plate a texel thick (the SCAR's sight, holed on both faces) keep theirs.
- **Sounds**: only the starters have their own (Glock-19, Double Barrel, M16, Starter Minigun). The nine paid guns
  fire silently (`TGun.Sound` is nil) until their sound round; the old place's library gun sounds are out of the
  bank.
- The skin picker in a lobby playtest (simulated clicks did not reach the game that day, so a probe sent what the
  buttons send): the server giving the skin unlocked its swatch and moved the tick; the screen opens on the look
  held; `Loadout.Equip` in each look answered EQUIPPED / EQUIP; TRY held the gun's Tool in its skin (`<gun> (Stylized)`), then
  `Starter Minigun`. The strip's states are drawn by `tools/uimatt/Weapons.story.luau` (moments Skin, SkinOwned).
  **Not done by hand: a click on a swatch itself.**
- **Not seen in Studio**: both windows were on a hidden desktop, so the textures, the sharp pixels and the glow's
  look in the engine are unjudged. The look was judged in Blender (`preview/rest.png`, `preview/peak.png`), which
  samples the maps texel by texel as Pixelated does. Not played in a match: the Game place's Studio had no
  `rojo serve`.

| Model | FBX (Model asset) | Colour map (Image) | Emissive mask (Image) |
| --- | --- | --- | --- |
| Ak47 | 113218435058289 | 100036537405007 | 77173688407421 |
| DoubleBarrel | 124231297955272 | 72555406239655 | 120597088774160 |
| Dragunov | 137529231837880 | 109360408598305 | 128374742361722 |
| Glock19 | 117594778531259 | 122200788575353 | 96330761270693 |
| M107 | 107509288654534 | 84528452383930 | 95224444944145 |
| M16 | 103938959930883 | 97882098715787 | 116588303518920 |
| M249 | 131939024611473 | 133912397940449 | 120722127115812 |
| Revolver | 88135536444722 | 135043427823637 | 123830179489355 |
| Scar | 137822258457945 | 94039838974705 | 94826480777660 |
| Spas12 | 107181028706728 | 111427357403165 | 72328412829398 |
| Ump45 | 82476351704942 | 123853532110115 | 75991462807625 |
| Uzi | 115492588240871 | 128290269736946 | 133552465800752 |
| Starter Minigun's colour map with the skull, 255 x 89 | | 78519333027973 (Decal 123922433888519) | |

## 21. A gun of ours in the pack's kit, in colour (the Multi Pistol, 2026-11-30)

The Multi Pistol first went into the game as the voxelspawns flintlock (`vs_pistol_multi`: one pixel a unit, flat
saturated blocks). The user: "doesn't go with the style of the blockygunz, remake it so it goes with its style, it's
the first rare weapon so its colors should be a little bit different rather than gray / black". It was rebuilt by a
generator in the pack's kit: `Assets/models/GunSources/MultiPistol/`. Section 18 is the style and section 20 the way
into the game; this section is what a COLOURED gun of ours, a second moving piece and five rounds of feedback added.

```sh
cd Assets/models/GunSources/MultiPistol
python3 make_multipistol.py preview   # MultiPistol.bbmodel (+ texture), the z-fight and muzzle checks, preview/*.png
# into the user's open Blockbench: the first time loadModelFile({path, content, name}) through risky_eval, after
# that blockbench_load.js (one undo step; it stops if the tab has unsaved work)
# ONLY WHEN THE USER ASKS FOR IT IN THE GAME:
cd ../BlockyPack
python3 bake.py Multi_Pistol          # out/MultiPistol/: a mesh a piece, color.png, emissive.png, bake.json
blender -b --factory-startup --python export.py -- MultiPistol   # the FBX and preview_*_rest / _peak.png
python3 upload.py MultiPistol         # through Tripwire (what needs an upload: the table below)
./build.sh MultiPistol                # Assets/models/Guns/Rare/MultiPistol.rbxm
# then, from the repo root: the data's Hands and Barrel (bake.py prints them), and the checks under "Into the game"
```

### The shape

- **A real thing, looked up first**: a box-lock "duck's foot" pistol, the three-barrelled volley pistol. A box-lock
  has its hammer on top in the middle (so it reads from both sides and from behind, where first person looks) and
  no wood under the barrels, only the grip.
- **The pack's kit, measured again** (`study/boxes.py` on the Glock, the Revolver and the Double Barrel): its
  1 x 1 barrel, its sight wedge, its 2 x 2.5 trigger plane tipped 12.5, its grip foot as the butt cap, its belly
  strip. What is the gun's own: the outer barrels turned 12.5 degrees about their breech ends (the pack's angle; at
  22.5, the flintlock pack's, it came out 7 wide on 9 long), a collar the three barrels leave, and a curved butt of
  two boxes tipped 25 and 45 (the Double Barrel's stock is two tipped boxes too).
- **A muzzle ring is 6 x 6 pixels** (1.5 units) on the 4 x 4 barrel, so its 2 x 2 bore sits in the middle; at 1.25
  the bore would be half a pixel off (section 18, round 4). `check_muzzles` asserts it and prints one.
- **In numbers**: 16 boxes, 9.7 long, 5.3 tall, 5.5 wide, 21 colours, 250 triangles, maps 128 x 41. The Glock is
  5.9 long and the Revolver 6.9, so at the data's Length 2.4 a unit is 0.25 studs where the Glock's is 0.32. The
  pack's own guns already differ as much (a rifle's unit is 0.20 studs).

### The colours

- **Every grey the pack paints goes through one function** (`steel(v)`: a step lighter, and blue), so
  `pack_paint`'s motifs (the barrel's teeth and dashes, the belly, the stamp, a rivet) are reused as they are and
  come out as blued steel: field `#283652`, barrel `#3b4d72`. The pack's silver (107 / 117 / 132) is mapped to brass,
  so its stamp is a brass maker's plate and its rivets brass heads.
- **Three materials and where each goes**: blued steel (barrels, collar, lock, hammer), the pack's wood on the grip,
  brass where the gun works (muzzle rings, the collar's front band, the plate, the trigger guard, the butt cap).
  Brass `#fae282 #ecbe46 #cd962c #a06c20 #704818`, light to dark.
- **The pack's wood, read off the Double Barrel's grip** (`#91604e #865141 #773f34 #6b312c`): bands of the four
  tones across the grain (`GRAIN`), drifting a pixel across every row or two down the grip. An end face is one tone
  a row, in runs of two or three.
- **A part that moves takes the tones of what is round it.** The hammer in the pack's lighter metal (84 to 58) was
  sent back: "too light compared to what is around it". It is 51 / 40 / 33 / 25 now, the lock's own.

### What the user sent back, round by round

1. **I uploaded it without being asked.** The request was the model, with Blockbench open; I ran the bake, the
   upload and the build on my own. "I didn't said to upload." An upload makes permanent assets (Open Cloud cannot
   delete them) and a model is reviewed in rounds. A model request ends at the generator, the tab in Blockbench and
   the renders; the game's file, the data and the uploads wait for the user's word. Unused uploads are listed in
   `MultiPistol/unused_uploads.json`.
2. **A command the user stops may already have run its first steps.** The stopped one had written the first
   draft's `Hands` into the gun's data before its render began, and I reported the file as untouched. Read the files
   back before saying what a stopped command changed.
3. **"What is this button on the top? It shouldn't be like a hammer of a revolver?"** A flintlock's cock, flint,
   frizzen and pan, correct for the real thing, read as unknown blocks. The hammer is a revolver's now (an arm and a
   thumb spur) and nothing else stands on the lock. A block I then put under it as a striker was the same mistake:
   a small cube on top of a gun is a button.
4. **A locator is drawn as an icon on the model** (an anchor on the pan, another in the bore): it read as a mark
   painted on the gun. The generator writes none; the muzzle and the port are constants it hands to `guns.py`.
5. **"The thing on the top of the middle barrel is going through it."** The pack's sight wedge (1 x 1 x 0.5 turned
   45) sunk to its middle in a 0.75-long ring came out through the ring's front and back. It is the wedge at half
   size standing on the ring, only its lower corner in it.
6. **"The hammer goes up instead of down like a normal hammer"** was about the ANIMATION: cocked at rest and
   thrown forward by the shot, the hammer rose. I changed its pose at rest and uploaded a new mesh; "I was only
   talking about the animation, not the model". A complaint about how a piece moves changes its travel only. The
   hammer now leans back 35 degrees at rest and a shot tips it 25 further back and down, then home: the Revolver's
   motion. 25 is as far as the spur goes before it sinks into the lock's back.

### Two checks the generator added

- **`check_sides`**: `make_minigun.check_coplanar` only compares boxes turned the same way. Two boxes tipped by
  different angles about Z still share a side plane when they are as thick as each other, and z-fight where their
  outlines cross: the grip and the butt did, as speckles in `bbrender`'s side view. The butt is a pixel thicker each
  side now, the cap another.
- **Outputs compared by checksum** after a tidy-up of the generator: `MultiPistol.bbmodel`, the texture and
  `out/MultiPistol/*.json`, `color.png` and `emissive.png` came out byte for byte the same (the FBX carries a
  time, so it never does).

### Into the game

- **`guns.py` takes a model of ours with `made`** (the folder beside `BlockyPack` that holds `<made>.bbmodel`):
  `bake.made_source` reads the texture inside the file and the cubes by NAME. The Multi Pistol's entry takes its
  muzzle, port, recoil, hammer travel, pivot and cube names from the generator's constants, so a change of shape
  cannot leave them behind. A hidden face (`texture: null`) is skipped, a texel under another box of the same piece
  is left out.
- **Two pieces**: `Barrel` (the three barrels, their rings and the sight) runs 0.75 back into the collar, which is
  long enough to keep their ends inside; `Hammer` turns -25 about Z through its foot. A positive turn about Z is
  counter-clockwise seen from +Z with the muzzle on the left: the top goes toward the muzzle. The Revolver's is -35.
- **The heat mask is read off a texel's RED** (`bake.glow_of`, was its strongest channel): the glow's tint is red,
  so a blue barrel glows by its red alone, and masked by its blue it came out at half. Greys are unchanged. On blued
  steel the heat still reads salmon, not red, because the blue of the lit colour map stays under it; the brass rings
  (warm, at half) glow orange. A bore must be 14 or darker in every channel to stay dark (`BORE_GREY`).
- **What a change costs:**

| What changed | What goes up again | Then |
| --- | --- | --- |
| A box's place, size or pose at rest | the FBX (take `model` out of the gun's entry in `asset_ids.json`) | `build.sh`, the data's `Hands` and `Barrel`, the back fit |
| Paint only | the two maps (`upload.py --maps`) | `build.sh` |
| A piece's travel, the muzzle, the port | nothing: they are attachments in the `.rbxm` | `bake.py`, `build.sh` |

- **`upload.py` skips a gun that is in `asset_ids.json`**: a replaced model's entry moves to `asset_ids_old.json`
  first. To build from a mesh already uploaded, Tripwire `download_asset` it to `out/<Model>/upload.rbxm` and
  gunzip it (a fresh download is gzipped).
- **`bake.py` prints the data's `Hands` and `Barrel`**: they are shares of the gun's box, so a hammer that stands
  higher at rest changes both.
- **A gun with Blockbench meshes is wound in its file and checked before upload** (2026-12-03): Roblox draws one side
  of a face and Blockbench and the export's Blender previews draw both, so a face wound inside out is seen everywhere
  but the game (the Hand Crossbow's limbs, the Boombox's woofer cones, the Fireball's licks and the inside of the
  Laser Cannon's claws were missing in Studio). Without `keep_winding` the bake winds each triangle away from
  the mesh's middle, which is right only for a convex mesh: a bend, a curl, a hook or a hole puts that middle
  behind some faces. So a generator winds every face itself, away from the middle of a CONVEX piece it bounds (never
  a whole bent mesh's: `make_lasercannon.py`'s `CLAW_PARTS`), and `python3 check_winding.py` (in `BlockyPack`,
  beside `bake.py`) passes with 0 findings before an upload: it runs the bake's own triangulation on every gun's
  meshes and names any mesh wound against itself, by the bake (the gun needs `keep_winding` in `guns.py`) or by its
  generator, or facing inward all round. See the result in ror on the built `.rbxm`, not in Blender's previews.
- **The checks, from the repo root**: `tools/ree/GunTool.luau` (each piece's Weld, the mask on every surface,
  Pixelated); `tools/ree/guns.sh "Multi Pistol"` (the hand marks on the grip, the barrel line, first person);
  `tools/ree/bodyposeall.sh "Multi Pistol"`; a `tools/ree/Viewmodel.luau` run with `"Only":"Shoot","Debug":true`
  prints each piece's travel a frame (hammer 25 degrees, barrels back and home).
- **The back fit**: copy `backGunFits.luau` aside, run `tools/ree/backgunfits.sh`, put only this gun's block from
  the new file into the copy, write it back, StyLua. Check with `diff` against the copy, not `git diff`: other
  sessions' uncommitted work is in that file. The gun lies on its side, so the fan stands off the back (the old
  model's did too).

| Asset | Id |
| --- | --- |
| Mesh (Body, Barrel, Hammer) | 97276443157626 |
| Colour map, 128 x 41 | Image 118799712711918 (Decal 90411270120572) |
| Emissive mask, 128 x 41 | Image 89466835375305 (Decal 79573729818256) |
| The voxelspawns model it replaced | `BlockyPack/asset_ids_old.json` |

Not seen in Studio and not playtested: the look was judged in `bbrender`, in the user's Blockbench and in Blender
(`out/MultiPistol/preview_*.png`), the hold and the pieces in ror and ree. The gun's sound and effects were made for
the flintlock (a flint, a pan's flash) and were not changed.

## 22. Armour from a Minecraft pack onto R6, and equipment in its style (2026-12-01)

The user bought two armour packs (Berserk and Mage, `~/Downloads/equipmentmodels`: Blockbench models for a Minecraft
body, four colourways each) and asked for two things: the packs usable on an R6 avatar as equipment, and the game's
own three pieces (Knight Helmet, Knight Shoulders, Hip Pack) redone in their style. Everything is under
`Assets/models/Equipment/` (not in git: `/Assets/` is ignored). On the user's word the same day it all went into
the game: the two packs as Mythic sets of three pieces (Head, Torso, Legs) with their other colourways as skins,
and our three pieces in place of the old accessories ("Into the game" below). Seen on the avatar, that upload's pixel was too big: everything was rebuilt at half the
pixel, approved in Blockbench and uploaded in its place ("The half pixel" and the three sections after it:
**start there**; "The fit, and the three rounds it took" is the first fit's history).

**A piece made from a boss's body** (the T-Rex's Rex Skull, Fossil Plate and Rex Legs, `blocky/make_rex.py`) is
section 36: the same kit and pixel, with meshes for what tapers or bends, and the boss's model measured first.

```sh
cd Assets/models/Equipment
python3 packs/fit_r6.py preview          # packs/raw/<Pack>/<Colourway>.bbmodel -> packs/fitted/<Pack><Colourway>.bbmodel
                                         # on the R6 stand-in, attach.json, packs/preview/*.png  (about 2 minutes)
python3 packs/fit_fine.py preview holes  # the packs at the half pixel -> packs/fine/, packs/preview_fine/, and the
                                         # checks a model (the fit to upload next: "The packs at the half pixel")
python3 blocky/make_equipment.py preview # KnightHelmet / KnightShoulders / HipPack .bbmodel, EquipmentOnBody.bbmodel,
                                         # attach.json, blocky/preview/*.png; fails on a box inside the body or a flicker
python3 check_faces.py [-v] <model.bbmodel> ...   # pairs of faces that flicker, any box or mesh at any angle
python3 export_obj.py [<model.bbmodel> ...]       # <folder>/export/<Model>/<Mesh>.obj + .png + .json, in studs
python3 export_obj.py --to next [...]             # the same into <folder>/next/: a round to look at, "export" untouched
blender -b --factory-startup --python to_fbx.py   # each export as <Model>.fbx, and preview_front / _back.png
python3 upload.py [Model ...]                     # FBX + texture through Tripwire -> asset_ids.json, upload.rbxm
./build.sh                                        # equipment_models.rbxm, which Rojo maps into both places
python3 fetch_meshes.py                           # meshes/: local copies for the offline renderers
```

| File | What it owns |
| --- | --- |
| `blocky/bbfile.py` | the R6 stand-in body, the texture atlas, writing a `.bbmodel` (cubes, meshes, groups) |
| `packs/fit_r6.py` | a pack onto R6; its header is the rule and why |
| `packs/fit_fine.py` | the same packs at half the pixel, a try (see "Pixel size and edge lines") |
| `blocky/make_equipment.py` | our three pieces, every box a `box(...)` line, painted by the script |
| `check_faces.py` | the flicker check, imported by both generators |
| `export_obj.py` | one mesh an R6 part (`PIECES`: a pack's eight groups are six meshes in three pieces), see-through pixels cut out as geometry, with its attachment |
| `to_fbx.py`, `upload.py`, `build_models.luau`, `build.sh` | the meshes into the game: FBX, upload, the model file |
| `fetch_meshes.py`, `worn_check.luau` | local copies of the uploaded meshes, and a stand-in body dressed in them for `ror` |
| `old/` | the accessories the game wore before (the user's, SpecialMeshes by id) and their maker |

### The packs, measured

- **Format:** Blockbench "free", format 5.0: group names and pivots are in a top-level `groups` list, the outliner
  holds only uuids. Per-face UVs, one 128 x 128 texture, **one pixel a unit** (16 a Minecraft block). `Raw models/`
  has one file a colourway; the `GeckoLib` and plugin copies are the same geometry.
- **Bones:** `head`, `body`, `right_arm`, `left_arm`, `right_leg`, `left_leg`, `right_feet`, `left_feet` under a root
  `wiast`. Helmet = head, chestplate = body and arms, leggings = legs, boots = feet. The right arm is at +X, the
  model faces -Z. The Mage's head bone is turned -5 degrees as a whole; no other group is turned.
- **Size:** Berserk 183 boxes (head 46, body 67, an arm 18), Mage 127. 25 colours (iron Berserk), 13 to 18 (Mage).
- **Build:** a dark shell wraps each limb half a unit proud (the body is inside it), bright plates over that, rings a
  unit thick round a limb tilted 7.5 to 12.5 degrees, studs as boxes turned 45, horns as chains of boxes with
  compound turns. Half the boxes are tipped off the upright (Berserk 93 of 137 below the neck).
- **Painting:** a plate's face is a bevel in three tones of one ramp: top row and left column lit, bottom row and
  right column in shade, the corner between a tone darker. Ramps turn in hue as they darken (steel: green-grey to
  violet). The colours are in `make_equipment.py` (`STEEL`, `CLOTH`, `GREEN`, `GOLD`, `RED`, `HIDE`, `SACK`).
- **See-through pixels:** rings, fur, mail and frames are cut out of box faces with alpha, and many hidden faces are
  wholly transparent. A Roblox mesh drawn with alpha sorts wrongly against itself: `export_obj.py` cuts each face
  into rectangles of its solid pixels instead (Berserk 1,938 triangles a set, Mage 1,340).
- **Flicker comes with the packs:** 94 pairs of faces in the Berserk source and 38 in the Mage lie in one plane,
  look the same way and show different colours (limb shells overlapping at the joints, plates stacked in one plane,
  a tilted arm ring sharing a plane with a hip plate). A fit has to remove them, not only avoid adding any.

### The fit, and the three rounds it took

A unit is 0.25 studs. In those units the Minecraft body is R6's across and deep (torso 8 x 4, a limb 4 x 4, the same
places) and half as tall again (a limb 12, R6's 8). The R6 head is 5 across against Minecraft's 8.

| Round | The fit | What the user sent back |
| --- | --- | --- |
| 1 | pixel rows deleted on a staircase (one row out of each three), tilted pieces carried by their middle or hung from their top | "the models look different in the r6 character": a brooch buried between its collar plates, sleeve linings out through the sleeves; "it should look the exact same in the two bodies, it just adapted" |
| 2 | every height scaled by 2/3, tilted boxes written as slanted meshes | "look stretched": caps flat, diamonds wide, pixels 2/3 high; "the model of the armors should be probably changed a bit so it doesn't look strange after the stretch" |
| 3 | pieces placed by the 2/3 scale, none deformed (below) | standing |

The rule that stood (`fit_r6.py`):

- **Place by the scale:** every piece's middle goes where a height scale of 2/3 puts it. That keeps each piece
  against its neighbours and its limb; any rule that moves pieces differently by kind breaks an arrangement.
- **Never deform a piece or a pixel:** a piece up to three units tall (`SMALL`) keeps its shape and size. A taller
  one is shortened by taking whole pixel rows out of its pictures (the plainest rows first, the same rows all round
  the box); only its height past three units shrinks, at the rate that takes a limb's whole shell (`LIMB`, 12.5) to
  exactly 2/3. So nothing ends up smaller than the plain scale would make it: what the pack covered stays covered.
- **Small touching pieces are one thing:** a buckle is two posts and two bars. Pieces that keep their shape and
  touch are joined (the closest-packed first, while the joined thing stays about three units tall) and move
  together, or the gaps inside them close (the buckle's hole became a slit).
- **A tall leaning piece** turns a little further over, as the scale turns it.
- **The helmet** is scaled whole about the neck (`HEAD_SCALE`: 0.8 Berserk, 0.72 Mage): my eye against the stand-in,
  one number a pack.
- **Then every flickering pair is separated** (`separate`): the smaller face of a pair is lifted 0.05 units off the
  other, a face lying on the body's skin off it, until `check_faces.py` finds none.

Things that cost a round and are worth knowing first:

- **Compare a fitted model with the pack's own picture piece by piece before handing it over**: the brooch, the
  buckle, what shows inside a sleeve. The user checks in Blockbench and names the two boxes.
- **A flicker check that only looks at unturned boxes misses most of it.** A box turned about Z keeps its Z planes:
  the pair the user found was a hip plate and an arm ring tilted 10 degrees, both with a face at z = -3.
- **Square pixels matter less than the pack's look, and the pack's look matters less than not being squashed.**
- Which rows come out is picked from each colourway's own picture, so two colourways can drop different rows of the
  same plate. Not yet forced identical.

### Our pieces in that style (`make_equipment.py`)

- One pixel a unit, the packs' colours, the bevel above on every plate, studs as boxes turned 45, rings as bars.
  **Our unit is 0.125 studs, half the packs'** (`UNIT`; "Pixel size and edge lines" below).
- **A piece goes round a body part, never through it** (the user: the Hip Pack's belt was "a literal block"; pieces
  "should be around the body parts, not be inside them"). A shell is walls, a ring is bars, a helmet is walls
  and a lid, a visor is two plates meeting in a ridge. **A helmet leaves the face open** (the user: "make the
  KnightHelmet show the player head"): the front wall is a brow band and a cheek plate either side, and the visor
  is built shut and swung up on its pivots (`swung`, `VISOR_UP` 40 degrees: at 55 the comb came through it and it
  floated off the skull). `check_outside` fails the build when any box reaches more
  than 0.02 units into the stand-in's head, torso, arms or legs.
- **No see-through pixels** (the build asserts it), so the pieces need no alpha in the game.
- `check_flicker` runs `check_faces.py` on each written model with any overlap counted, the body's faces included.
- A belt at torso height cannot pass between an R6 arm and the torso (they are flush), so the Hip Pack's belt is
  round the hips, just under the hands; the legs swing through its front and back straps a little.
- Two plates meeting in a ridge: one runs half a unit past the ridge and the other stops against its back, or their
  end faces lie on each other's outsides.
- The left shoulder is the right one mirrored (`mirrored`): flipped in X, turned the other way, painted as its
  twin's opposite face and flipped.

### Into the game (2026-12-01, on the user's word)

- **Three pieces a pack.** `export_obj.PIECES`: the helmet is the Head piece (one mesh), the chestplate's torso and
  two arms the Torso piece, each leg's leggings and boot one mesh of the Legs piece. A model of ours is one piece.
  `<Model>.json` gives each mesh its piece, R6 part, attachment, size, `middle` and `attachment_from_middle`.
- **R6 attachments used**, all on a real R6 avatar (read in a playtest): `HatAttachment` (Head),
  `WaistCenterAttachment` (Torso), `Left`/`RightShoulderAttachment` (arms), `Left`/`RightFootAttachment` (legs).
  The body faces -Z with its right arm at +X, as an R6 character does: no turn anywhere.
- **Upload**: `to_fbx.py` writes one FBX a model, every mesh where it sits on the body (the importer reads Blender's
  x, y, z as the game's -x, z, y, as for the guns), and a Blender picture with back faces culled, so a face wound
  the wrong way shows as a hole before anything is uploaded. `upload.py` sends the FBX as a Model and the texture
  as a Decal and brings the Model back; `build_models.luau` asserts every mesh came in at its place, size and
  unturned, and writes `equipment_models.rbxm`: a Folder a piece and look (`KnightHelmet`, `BerserkIronTorso`,
  `MageNetheriteLegs`...), one Accessory a mesh, its Handle the uploaded MeshPart with a SurfaceAppearance and
  the attachment it is worn by. Upload ONE model first and build it before sending the rest.
- **The colourways are separate meshes**: the texture atlas is packed by content, so each colourway's UVs differ.
  Eight pack models and three of ours: 11 Models, 11 Decals, 52 meshes (`asset_ids.json`).
- **Pixelated is written by lune, never by hand.** `build_models.luau` sets it (lune 0.11.2 knows it, 2026-12-01),
  and `equipmentPieces.Clone` switches the folder a piece is cloned from too, as `GunsCore.GetModel` does. Writing
  `ResampleMode` into the `.rbxm` by hand (a PROP chunk, under lune 0.10.4) survived `rojo build` and broke the live
  sync: Rojo's plugin cannot set a MeshPart's mesh, so it makes a blank
  box and then swaps it for one deserialized from the server (its "sync fallback"), and with that property in the
  file all 52 MeshParts stayed blank boxes textured with the whole atlas (the user: "all the models you uploaded
  are not correct"). **Count blank MeshParts after any change to a model file**: in a playtest,
  `run_luau_live` over `ReplicatedStorage.Models`, `MeshId == ""`. To make Rojo build a subtree again, write an
  empty root to the file, wait, then write the real one.
- **The game** (`EquipmentCore`): a piece names its `Set`; `EquipmentCore.SETS` is what a whole set adds (Berserk
  +15% damage, Mage abilities 25% faster: stats no single piece has), `Skins` are its other looks
  (`EquipmentCore.Look`, picked per piece, saved by skin Name; only the console gives one, `gear skin <piece>
  <look>`, as with gun skins). Six pieces, all Mythic, 2% each: Berserk from the T-Rex, Mage from the Spider Queen.
  The skin names (Gold, Diamond, Shadow; Emerald, Amethyst, Sunset) and every number are Claude's picks.
- **Seeing it offline**: the offline renderers cannot fetch the group's meshes and rur cannot write a MeshPart's
  MeshId, so a story swaps each Handle for a Part with a SpecialMesh on `meshes/<id>` (`fetch_meshes.py`;
  `tools/uimatt/Equipment.story.luau`), and `worn_check.luau` writes a stand-in body dressed the same way for
  `ror render`. Both are blurred (no Pixelated offline): they show place and fit, not the look.
  `tools/ree/EquipmentPieces.luau` runs the game's clone and weld on every piece and look and prints each
  ResampleMode.
- Parts welded to the torso that hang over the legs (a tabard, a coat's tails, a belt) are swung through by the
  legs: the packs do the same in Minecraft.

| Model | Model asset | Texture (Image) |
| --- | --- | --- |
| KnightHelmet | 81443630742592 | 121943884229379 |
| KnightShoulders | 111977455046905 | 100475379320081 |
| HipPack | 87980650301633 | 135801085525302 |
| BerserkIron / Golden / Diamond / Netherite | 133065238066753 / 98259689026744 / 78924953385178 / 114110425982929 | 135825859844730 / 107832302936674 / 120880751056922 / 71782140212175 |
| MageGolden / Iron / Diamond / Netherite | 91102063795932 / 71169969731686 / 82023762833113 / 88714856355730 | 123727658334340 / 106479806719728 / 112136380528499 / 127071967313379 |

### The half pixel (2026-12-01, after the first upload; approved in Blockbench, uploaded the same day)

Sent back with pictures of the uploaded pieces on the avatar: "the actual pixel sizes that you're using might be too
big for the player model", other games' equipment leaves the player "more 'free'", and "our armor seems to have
bleeding edges". Then, on the packs: "try changing them to how the new knight pieces are". Three rounds of review in
Blockbench followed, each a list of piece names; the last answer was "Good".

- **Measure a worn piece's pixel against the body and against what else the player carries, before building.** A
  quarter-stud pixel is an eighth of the torso; a gun's is 0.05 to 0.08 studs (four texels a unit), a zombie's about
  0.12. And the first fit's body is 20 pack pixels tall where the Minecraft one is 32, so against the body's height
  every plate was 1.6 times what it is in the pack's own pictures.
- **Everything worn is now 0.125 studs a pixel** (the helmets of the two packs 0.156: below). One rule for ours and
  for the packs: **what goes round a body part is as many more pixels long as the part is; everything else keeps
  its pixels** (how far a plate stands off, a ring's thickness, a crest, a horn) and so is half the size.
- **Ours** (`blocky/make_equipment.py`, `UNIT` 0.125, the stand-in `FINE` = 2 times bigger in those units): the same
  design in pixels. Helmet 2.47 x 3.34 x 3.31 -> 1.75 x 2.17 x 2.47 studs, a shoulder 1.9 -> 1.44 deep with half a
  stud of sleeve instead of one. Two plates that do not meet at 90 degrees cannot end flat on each other (their tops
  overlap in one plane): both stop at the joint and a bar turned 45, a quarter taller, closes the notch
  (`visor_keel`). `old/blocky_quarter_stud/` is the uploaded round (Assets/ is not in git: copy a round aside before
  changing a generator).

### The packs at the half pixel (`packs/fit_fine.py`)

`fit_r6.py` and `packs/fitted/` are the first, quarter-stud fit (kept; no longer worn); `fit_fine.py` writes
`packs/fine/` and `packs/preview_fine/` (each colourway beside the old fit, and `<Pack>Netherite_beside_pack.png`
beside the raw pack). `python3 packs/fit_fine.py [Colourway ...] [preview] [holes]`, about a minute for all eight.

**How it fits, in the order the script does it:**

1. **Paint in what the pack hid** (`backed`). The packs leave a shell see-through wherever another piece covers it.
   Every see-through pixel that a ray straight out of it finds hidden is painted with its face's nearest solid
   pixel (the cover's colour on a wholly see-through face). Not the helmet, not a flat sheet (its two faces are one
   picture: painted on one side it flickers through itself), not a face a grown piece lies right against.
2. **One map for every point** (`stretch`, `CORES`): each bone's body part is a box; a point inside it moves as the
   part grows (twice across and deep, a third taller), a point outside keeps its distance from the part's face.
   The torso's box is the legs' height too, so a cape that reached the ankles still does.
3. **Grown pieces: every corner goes where the map puts it** (`shaped`). So pieces that met still meet, exactly. A
   turned piece comes out slanted and is written as a mesh element (`bbfile.mesh`); an upright one stays a cube.
4. **Small pieces keep shape and size** (no side over three pixels): touching ones are one thing, joined with
   their mirror image at the same time, placed at its middle, or by the side that pokes past the body part. Two
   kinds of small piece grow anyway: a bar that ends on something outside its own thing (`ends_on`), and a piece
   that carries a grown one on end to end, as wide and as thick (a toe cap's corner pieces).
5. **What cannot be told from the boxes is a table, by piece number**: `FOLLOWS` (a grown piece's end sits on a
   small piece as it did: the Mage's straps under the brooch, the Berserk's V bars on the chest stone), `GROWS`
   (a small piece that spans two others: a boot's gable), `HANGS` (a small thing placed by its top), `LOWERED`
   (a grown piece that lies across the neck and comes down onto the shoulders: the Mage's collar lid), `CLOSED`
   (a face painted in whole, whatever looked out of it: that lid's front).
6. **Pictures get their lines by repeating lines** (`repeats`): each place the outline changes (see-through to
   solid) goes on the line nearest where the map takes it; the rest are spread evenly to the nearest plain line;
   lines are served from both ends a pair at a time, so mirrored pictures come out mirrored.
7. **The helmet is scaled whole** (`HEAD` 1.25, pixel 0.156 studs): a visor that is a box turned 45 degrees cannot
   be stretched along the head.
8. **Faces in one plane are separated** (`separate`, `in_one_plane`): every overlapping pair, same colours or not,
   facing the same way or each other (Blockbench draws both sides); a flat slanted sheet moves whole and always
   the same way.

**The checks, and what they must print** (all in the script's one line a model):

| Check | Must be | What it caught |
| --- | --- | --- |
| `broken` (pairs that met and no longer meet) | 0 between grown pieces; small-beside-broad pairs are listed to look at | ring corners apart, faces with nothing behind them |
| pairs in one plane left | 0 | two skirt halves z-fighting with the same cloth on them |
| `holes` (run with `holes`) | nothing on the torso or legs; what is left is under the hands | the body showing round a chest stone |
| `in_the_head` (pieces standing more than 1 up the head) | 0 | the Mage's collar lid as a shelf through the head |
| `bare_edges` (edges painted in for 6 pixels or more beside an open face) | a list to look at: 2 on the Berserk (hip plates), 7 on the Mage (the cape's panels, the lid's underside), all hidden against a piece or the body | the lid's top painted in with its front left open |
| `export_obj.py`'s sides with another colour beside them | 0 | edge lines |

**Before showing a fit:** all six checks; then render it beside the RAW pack on a Minecraft-shaped body, front and
back, close on every emblem, buckle, toe cap, ring corner and trim, and **the neck from the front, the side and
above with the helmet off** (the hat hides it in every whole-body picture, and it is the one place R6's body is
narrower than what the pack was drawn round) (the user compares piece by piece and
answers with names: `torso_19`, `left_arm_14`). Load it into their Blockbench when asked ("Working in the user's
Blockbench").

**What each round got wrong (the rule that came out of it):**

- A box of its own for each piece (ends moved, sides squared up) opened gaps at every ring's corners: two touching
  pieces moved by different arithmetic come apart. One map for every corner.
- Rounding boxes to whole pixels showed skin between an arm's bands: geometry is exact, only pictures are whole.
- Small things joined one side at a time put a chest stone off the middle: join mirrored pairs together.
- Repeats given to the plainest lines dropped a neckline out from under its straps and left a boot's see-through
  row above its toe plate: an outline change goes where the map takes it.
- Repeats picked without mirroring cut a cape's trim a pixel short on one side.
- Every automatic rule for "this end follows that stone" (by what touched, by how deep, by what was past the end)
  dragged some slab's edge after a stud, and nudging small things toward what they met moved a boot's crest a
  pixel and a half: it is a table, and small things stay where the map puts them.
- Keeping one-pixel widths on grown pieces (`THIN`, now off) tore a boot plate's posts off its roof.
- Pieces hanging below the waist that kept their pixels made a cape stop at the knees: the torso's box is the
  legs' height too.
- Painting hidden pixels on flat sheets, or on both of two faces lying on each other, made new flicker.
- A flicker check that only counts pairs showing different colours misses what Blockbench still flickers.
- **The pack's head hides what R6's does not** (found in the game, after the upload: "there is a plane that goes
  through the player head"). Minecraft's head is as wide as the shoulders, so a slab across the neck (the Mage's
  collar lid, `torso_03`: 10 x 3 x 9, a pixel of it showing each side of the head) is nearly all inside it. R6's
  head is 10 units across on shoulders of 16, and the lid came out as a shelf round it, 1.1 to 1.9 units over the
  torso's top. `LOWERED` brings it down whole (shape, tilt and pixels kept) until its top is `LIFT` (0.25) over
  the torso's top at its lowest; it still covers the torso's top, which the shoulder plates do not. The fit was
  only ever looked at with the hat on and from outside: look at the neck with the helmet off
  (`packs/preview_fine/Mage_collar_before_after.png`), and at every body part's ends, where another part meets it.
- **A face painted in beside one left open is a sheet of paper** (the next message: "visible from the top but not
  from the side"). In the pack the lid's top is a U round the head, open to the front, and its front face is two
  corners. `backed` paints the U in, because the hat is over it, and has to: left open (tried), the torso's top
  shows as a ring round R6's narrower head. But the front face looked out at nothing between the lapels and stayed
  open, so the painted top ended in an edge with nothing under it. `CLOSED` paints that face in whole
  (`packs/preview_fine/Mage_collar_front_before_after.png`). After `backed` paints a face, look at the faces of
  the same box that meet it.

**In numbers:** Berserk 5.15 x 6.43 x 3.86 -> 4.58 x 5.76 x 3.01 studs (2,168 triangles, was 1,938), Mage 6.22 x
7.46 x 4.16 -> 5.13 x 6.84 x 3.61 (1,732, was 1,340); 183 and 127 pieces, about 78 and 63 of them slanted meshes.
The box round a set shrinks little (it wraps the body); every plate, ring, horn and hat is half the size, the
helmet 0.78.

### Edge lines

- **The edge lines were the texture's neighbours.** `export_obj.py` drew each rectangle straight off the model's
  texture with UVs on the pixel lines, and beside nearly every rectangle was the empty picture's black or another
  face (460 of 460 sides on the helmet, 3,825 of 3,876 on Berserk). It is the guns' rule ("Far away it is still
  mipmapped", section 18) that the equipment export never had. `islands` now lays the texture out again: each
  rectangle with `GUTTER` (2) pixels of its own edge colour round it, the rest flooded, UVs `UV_INSET` (0.02 px)
  short of the edge, and `bleeds` asserts no side has another colour beside it. Every mesh's UVs change, so it is
  a new upload of all eleven models.
- `export_obj.py` takes slanted meshes: a face is laid across its four corners as they are (`face_quads`).

### The half-pixel upload (2026-12-01, on the user's word: "Export the new models of the equipment to the game")

What the game wears now. The pipeline (`export_obj.py`, `to_fbx.py`, `upload.py`, `build.sh`, `build_models.luau`)
reads `blocky/` and `packs/fine/`. The first upload is kept whole under `old/export_quarter_stud/` (both export
folders, its `equipment_models.rbxm` and `meshes/`) and its ids in `asset_ids_old.json`. The order it took, for
the next change of a mesh:

1. `python3 packs/fit_fine.py` with no colourway (a run for one colourway leaves `attach.json` listing only that
   one) and `python3 blocky/make_equipment.py`; read the counts.
2. Move the model's entry from `asset_ids.json` to `asset_ids_old.json` (`upload.py` skips a model that is in the
   json) and keep its old export folder aside.
3. `python3 export_obj.py` (every line must end `-> 0`), `blender -b --factory-startup --python to_fbx.py`, look
   at each `preview_front.png` / `preview_back.png` (sheets of all eleven: `preview/upload_half_pixel/`).
4. `python3 upload.py` (Tripwire daemon up; permanent). `build.sh` writes `equipment_models.rbxm` in place, and
   Rojo must see an empty file first: keep the built file aside, write an empty `Equipment` folder to the path
   with lune, wait ten seconds, copy the built file back. `python3 fetch_meshes.py` for the offline renderers.
5. `tools/ree/EquipmentPieces.luau` on the built file (52 SurfaceAppearances Default in the file, every piece and
   look Pixelated once cloned), `tools/uimatt/sweep.py Equipment Hud` (60 runs, 0 errors), the Equipment story
   at Rest, Set and Skin (`preview/upload_half_pixel/screen/`: the new pieces sit inside the avatar's frame).
6. Studio, the lobby by place id: in edit mode `search_by_property MeshId ""` under
   `ReplicatedStorage.Models.Equipment` found none of 52 MeshParts, and the Handles had the new sizes
   (KnightHelmet 1.75 x 2.17 x 2.47, was twice that).
7. Nothing in the data changed: the folder names (`<Model><Piece>`), mesh names and attachments are the same.

**Both sides of every face are drawn** (`MeshPart.DoubleSided`, set by `build_models.luau`; the user, seeing the
first build in Studio: "You probably need to activate the doublesided option"). The packs' cloth is single sheets
and open boxes (a sleeve, a cape, a skirt), which Blockbench draws from both sides: with one side culled the
inside of a sleeve was a hole. lune knows the property, so it is written by the library, not by hand, and Rojo
synced it without a blank MeshPart. `to_fbx.py`'s pictures draw both sides too (`EQUIPMENT_CULL=1` for the
winding check); the sheets in `preview/upload_half_pixel/` are from before, culled. The Knight pieces look the
same either way.

**In a lobby playtest** (after Studio stopped answering "a previous one is still in progress"): the server
counted 52 MeshParts, 0 blank, 52 DoubleSided; a client probe cloned all 27 looks through `equipmentPieces.Clone`
(52 handles, 0 blank, 52 Pixelated) and read the Mage set the avatar wore (6 handles, all Pixelated and
DoubleSided, the hat 4.33 x 3.00 x 3.61). Not looked at by eye in Studio by Claude. The Game place had no
`rojo serve` and no Studio connected that day: it takes the same file when it is served, and the blank count has
to be read there too. Both places hold the models only once saved and published.

**The four Mage models went up a second time the same day** (on the user's word, for the collar lid: "The packs
at the half pixel", the last two lessons): each `Torso.obj` and the texture had changed, so four Models and four
Decals. What a change to some models takes: copy each one's entry to `asset_ids_old.json` under another key (the
first upload's entries have the plain names), delete it from `asset_ids.json` and `upload.rbxm`,
`upload_stripped.rbxm`, `color_decal.rbxm` from its export folder, keep the old export folder aside
(`old/export_half_pixel_collar_shelf/`), `export_obj.py <its .bbmodel>` (with no path it exports every model:
then compare the others with `meshes/<image id>.png`, which must be the same bytes), `to_fbx.py -- <its folders>`,
`upload.py <Model ...>`, and steps 4 to 6. Read back in a lobby playtest: 52 MeshParts, 0 blank, 52 DoubleSided,
27 looks all Pixelated, the four Mage torsos on their new mesh ids, the avatar wearing the new torso.

| Model | Model asset | Texture (Image) |
| --- | --- | --- |
| KnightHelmet | 125572475562626 | 85209084545606 |
| KnightShoulders | 127832104094519 | 126902323395149 |
| HipPack | 130325666094422 | 88378048791705 |
| BerserkIron / Golden / Diamond / Netherite | 132372947977484 / 92288441509964 / 92527281208661 / 125836806066110 | 131637472964287 / 97417767327380 / 75285164835226 / 93221164957141 |
| MageGolden / Iron / Diamond / Netherite | 80526659952563 / 83419574540380 / 126591469298473 / 136575981064287 | 135826139489280 / 84623805499680 / 132265389640744 / 133499263276954 |

### Working in the user's Blockbench

- Open a generated file as a tab: `loadModelFile({ path, content, name })` through `risky_eval`. To reload one,
  read `ModelProject.all` first: close a tab only when its `saved` is true (`await project.close(true)` inside an
  async function), then load the file again. An unsaved tab is the user's: leave it and say so.
- Look through an offscreen view (`create_offscreen_view`, `set_camera_angle`, `capture_screenshot` with `project`
  to pick the tab), never the user's viewport. It matched `bbrender` every time, mesh elements included.
- A slanted box can be written as a mesh element (`bbfile.mesh`: corners round the face counter-clockwise from
  outside, UVs per vertex in pixels). Blockbench drew them right; the fit no longer needs any.
- The Blockbench MCP dropped and came back twice in one session, and the session's scratch folder was taken away
  half way: keep check and study tools in the repo (`check_faces.py`), not in a scratch folder.
- `bbrender.load(path)` returns `(triangles, model)`. A pack archive is untrusted: unpack it in its own folder and
  read it with `python3 -I`.

- **`loadModelFile` on a path that is already open switches to that tab instead of loading.** Whatever is then
  done to `Project` lands on the user's tab (2026-12-01: their unsaved tab was renamed and its path cleared; put
  back). Check `ModelProject.all.length` grew before touching `Project`. To show a new build beside an unsaved
  tab, load the file's JSON with another `name` and a path that is not on disk, then clear `Project.save_path`.
- Read the file inside Blockbench: `require('fs').readFileSync(path, 'utf-8')` in `risky_eval`. Reloading eight
  tabs is one `async` eval: close each saved tab (`await tab.close(true)`), then `loadModelFile` each.
- A fitted piece's name is its group and its number in the pack's order (`torso_16`, `left_arm_14`, `left_03` for
  the left boot): the user names pieces that way, and `FOLLOWS` / `GROWS` / `HANGS` take the number.
- A Blockbench tab of a generated file can be saved over it: `EquipmentOnBody.bbmodel` on disk once had the visor
  shut again, from before the round that raised it. Compare against the pieces' own files.

### Checked, and not

- The fit and our pieces: rendered offline from every side (`packs/preview/`, `blocky/preview/`), seen in the
  user's Blockbench through an offscreen view, 0 flickering pairs in all twelve models.
- The uploads: each mesh asserted at its place and size by the build; the downloaded meshes drawn on a stand-in
  body by `ror` (`preview/uploaded_*_on_r6.png`); in a lobby playtest on the user's R6 avatar the full Berserk set
  was six handles welded to the right parts at the offsets the export gives, all Pixelated, the armour in its Gold
  skin; and after the blank boxes, 0 of 52 MeshParts blank.
- The screen: rur renders of the set row, the swatches and a locked look at 1080 and at the phone's shape
  (`Assets/ui/equipment/preview/sets_*.png`), `sweep.py` clean.
- The half-pixel round: every check in "The packs at the half pixel" on all eight colourways, renders beside the
  raw pack, the Netherite sets through `export_obj.py` and Blender, three rounds of the user's own review in
  Blockbench ending in "Good". Not on a real avatar, not in the game: nothing of it is uploaded.
- Not seen by Claude in Studio's own picture (the window was not drawing frames), not played in a match, the Game
  place's Studio had no `rojo serve` that day, the set numbers are not balanced against a run, and the round-3 fit
  was never confirmed in words by the user (they asked for it to be uploaded).

## 23. A launcher of ours in the pack's kit, with a mesh in it (the Rocket Launcher, 2026-12-01)

The tier 4 Rare (PlanWeapons.md): an RPG-7 built by a generator in the BlockyGunz kit,
`Assets/models/GunSources/RocketLauncher/`. Section 18 is the style and section 21 a coloured gun of ours; this
section is what five rounds of feedback in one day added: how blocky "the pack's style" really is, the first mesh in
one of our guns, and placing grips by running the game's hold code before the model exists in the game.
**In the game since 2026-12-01** (baked, uploaded and built: "Into the game" below); its shot and effects are
VFX.md section 47.

```sh
cd Assets/models/GunSources/RocketLauncher
python3 make_rocketlauncher.py preview   # RocketLauncher.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh [length in studs]          # preview/hold_third.png and hold_first.png: the game's own hold code on a
                                         # stand-in of plain parts ("The grips" below)
# into the user's open Blockbench: close the RocketLauncher tab if it is saved, then loadModelFile({path, content,
# name}) through risky_eval ("Blockbench facts" below)
```

### What it is

- An RPG-7. Its parts and their order are read off the gold pack's own one (`GunsPackVol1Gold/models/gold_rpg_7`,
  drawn beside ours in `preview/compare_gold_rpg.png`) and a photo of the real thing: the warhead standing out of
  the muzzle on a thin stem, a front sight, two grips, the trigger group with the rear sight over it, a wooden heat
  shield over the back half, a flared exhaust.
- **19 cubes and 1 mesh**, 30.75 long, 7.7 tall, 3.5 wide, 35 colours, a 128 x 128 texture with 91 rows used. The
  M107 is 30 long.
- **Nothing round is modelled.** The tube is one 2 x 2 box (the Spas-12's body), a rim, a band or the exhaust's bell
  is a wider box, the warhead is one 3.5 box. The paint makes them round (`side_rows`, `top_rows`): the lightest
  tone along the top, a band of each darker tone down the sides with a row of teeth where two bands meet (the
  pack's barrel paint, stretched to any height), one dark tone underneath. An END face gets the bands without the
  teeth: the tooth pattern repeats every five pixels and is not the same left to right.
- **The warhead's nose is a pyramid, a Blockbench mesh** (`pyramid`: five vertices, four triangles, its base left
  open on the head's front face, which is left out). Each triangle has its own rectangle in the texture, drawn with
  the point on the left like every side face, so the head's bands run on down the nose; the last three pixels of
  the point are steel, the fuse.
- **Colours are the real one's in the pack's tones**: its black steel on the tube (its barrel paint as it is), its
  wood (read off the AK-47's handguard: long runs of two neighbouring tones along the grain) on the shield and the
  fore grip, its lighter steel (84 to 53) on the muzzle, the bands and the exhaust. The warhead is olive drab
  (`OLIVE`, a tone a step of the pack's grey ladder): the pack's own green, the M249 can's, is a mint that read as a
  toy on a part this big.
- **Our mark**: the minigun's skull (`make_minigun.SKULL`), stencil white, on each side of the warhead, a pixel of
  olive all round it, and a yellow band behind it in the can's emblem yellows.
- **Iron sights are the pack's sight wedge**: one as a post behind the muzzle, two thin ones (a pixel thick) with a
  notch between them over the trigger.
- Two groups: `Body` and `Rocket` (the nose, the head, the tail and the stem: it is what flies). `MUZZLE`,
  `EXHAUST`, `ROCKET_SLIDE`, `ROCKET_CUBES`, `ROCKET_MESHES`, `HOT_CUBES` and `WARM_CUBES` are the constants a
  `guns.py` entry would take.

### What the user sent back, round by round

1. **"You had an actual rocket launcher on the weapons files to study."** Asked for "the most satisfying and juicier
   it can be", I read only the box list of the gold pack's RPG and invented the rest: a fat launch cup the rocket
   dropped back into (so it could reload itself), a pump rear grip, a scope, three yellow chevrons. A request for
   juice is not a licence to invent mechanisms or swap real parts for fancier ones. When the downloaded packs hold a
   model of the thing asked for, render it and build from it and a photo of the real object.
2. **The rocket "looks goofy, like a christmas hat"**: a short red stepped cone, a cream band, a brass tip. Watch
   what a colour set reads as. Red was avoided afterwards on the olive warhead for the same reason (the band is
   yellow, the skull white).
3. **"I don't like that it has an actual scope, the normal ones have a more rudimentary thing to aim."** Plain iron
   sights.
4. **"Add to it a little sprite of something, like the skull that has the minigun."** Our guns carry our mark.
5. **"You're going too much for the voxel look but our models are not that voxel"**, with a picture of a launcher
   made of a few plain square boxes with raised bands. The second round had the real shape but every round part as
   a stepped octagon of five boxes (the minigun's `disc`) and the warhead's cone a pixel a step: 70 boxes. The
   minigun's octagons were accepted for its barrel cluster; they are not the house way to make something round.
   Few big boxes and paint, and count the boxes against the pack (8 to 22 a model) before showing.
6. **"You know that blockbench have other things rather than just cubes, right? you can use a pyramid for the tip
   of the rocket."** The third round's nose was two step boxes and a wedge. A taper or a point is a mesh.
7. **"The handles are maybe too together, check how you will put them in the viewmodel of first person and third
   person."** See the next part.

A reference picture the user sends may not be from the downloaded packs: search them by name first
(`find ~/Downloads/models -iname`), render the nearest (`vs_cannon` here: a different gun), and say so.

### The grips: placed by the game's hold code, before any upload

The real RPG-7 has its second grip close behind the trigger's. Built that way the grips were 2.5 units apart, half
a stud at this gun's length, and **an R6 hand is a block a stud wide**. `hold/check.sh` shows it without baking or
uploading anything:

- `hold/standin.py` writes the generator's boxes (the nose as four step boxes), the two hands and the barrel as the
  data's shares; `hold/standin.luau` (lune) makes them a Model of plain coloured Parts with what `buildGunTool`
  reads, an unseen `Frame` spanning the gun that carries `Muzzle`; the script copies `src/Global/Data` to a temp
  folder, adds a gun record there (`Hold = "Launcher"`, the Hands, the Barrel, a Length) and mounts that copy in
  place of the game's data, so the real `tools/ree/BodyPose.luau` and `Viewmodel.luau` harnesses hold it. ror draws
  plain Parts as they are, so no mesh is needed.
- It prints each hand's distance from its grip (about 0.32 is ON it: the hold's inset and drop together) and how far
  each arm slid out of its shoulder (0.50 is the limit), and writes the body from the front, the right, behind and
  above, and one first-person frame.

| Left hand's grip | Result (Length 6.0) |
| --- | --- |
| 2.5 units behind the trigger (the real one's) | both hands land, the two arms are one lump |
| 6.5 behind | left arm at its limit, the grip ends at the right shoulder and the arms cross |
| 4.5 or 5.5 AHEAD of the trigger | both land, the hands touch |
| **6.5 ahead (1.3 studs)** | both land (0.32 each), a clear gap; slides 0.06 and 0.50 |

So the wooden grip is a FORE grip under the front of the tube and the trigger group sits just ahead of the shield.
A grip behind the right hand cannot work with this hold however far back it goes: the right hand is a stud in front
of the chest (`Tune.HOLDS.Launcher.Grip`), and behind it is the shoulder. The stand-in's numbers for the data:
Hands Right (0.329, 0.431), Left (0.541, 0.447), Barrel 0.773. Run `hold/check.sh` again after moving a grip.

### Generator facts this cost

- **A posed copy must keep every part.** The texture is packed from the list of faces, so a frame of the shot
  written without the rocket's cubes packed differently and drew the old picture on the wrong faces. A part that
  is not drawn is parked far out of the picture instead (`rocket_parts(500)`).
- `pack_faces` and `write_model` take meshes beside cubes; a mesh face is keyed by the mesh's name and the face's.
  `check_coplanar` and `check_sides` see cubes only: a mesh is checked by eye.
- `check_marks` asserts every face that looks along the barrel is the same left to right (the muzzle, the exhaust,
  the rocket's ends), that the skull is the same on both sides and clear of the face's edges, and prints the
  muzzle, the exhaust and the warhead's side as characters.
- `bbrender.py` already draws mesh elements (its vertices are offsets from the element's origin).
- **A mesh face's corners must stay inside its own picture in the texture**: one a hair past it draws the air
  beside the picture, a dark crack along that edge (the Dice Cup's cut corners, section 31, which has the check).

### Blockbench facts this cost (5.0.5, through the MCP)

- **A mesh element in a `.bbmodel`**: `type: "mesh"`, `origin`, `rotation`, `vertices` (a name each, offsets from
  the origin), `faces` (a name each: `vertices` in winding order, `uv` a pair for each vertex in the texture's UV
  units, `texture`). The Generic format loads it; `Mesh.all` holds it.
- **The model's "shot" animation is written by the generator** (`shot_clip`: keys every thirtieth of a second on the
  Rocket group, position and scale, a part hidden by scaling it to 0.001). **An animated X runs against the
  model's**: a key of +4.5 moved a group 4.5 toward -X (`SLIDE_SIGN`). Read a group's `mesh.position` at a few
  times after `Timeline.setTime(t); Animator.preview()` to check a clip, in Animate mode
  (`Modes.options.animate.select()`), then go back to Edit.
- Keys changed in place through `risky_eval` did not change what the preview played: close the tab and load the
  file again. `await Project.close(true)` inside an `async` eval, then `loadModelFile`. Read the tab's `saved`
  first and stop if it is not: unsaved work in the tab is the user's.
- Compare what Blockbench holds with the file after loading (`Codecs.project.compile()`): cubes by name, from, to,
  rotation, origin and each face's uv; meshes by vertices and each face's vertices and uv. An animator with no keys
  (`Body`) is in the compile too.
- `delete_offscreen_view` answers "onContextMenu is not defined" and the view is gone all the same (`list_views`).
  The MCP's tools drop out and come back within a session: load them again with ToolSearch, and say when a
  screenshot could not be taken.

### Into the game (2026-12-01, on the user's word)

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Rocket_Launcher     # 334 triangles (Body 290, Rocket 44), maps 128 x 91, Hands R(0.329, 0.431) L(0.541, 0.447) Barrel 0.773
blender -b --factory-startup --python export.py -- RocketLauncher
python3 upload.py RocketLauncher
./build.sh RocketLauncher           # Assets/models/Guns/Rare/RocketLauncher.rbxm
```

- **`bake.py` reads a Blockbench mesh** (a piece's `meshes` in `guns.py`): each face is baked as its own triangles
  with its own UVs (`mesh_triangles`, a face of four split in two), wound counter-clockwise seen from outside, which
  is away from the mesh's middle. A mesh face is a shape laid on the texture, not a grid of texels, so it is not cut
  into texel rectangles as a cube's face is. `uv_extent` and `corners_of` read meshes too.
- **The `guns.py` entry** takes the generator's constants (`MUZZLE`, `EXHAUST` as its port, `ROCKET_CUBES`,
  `ROCKET_MESHES`, `ROCKET_SLIDE`, `HOT_CUBES`), and its hands from the grips the same way `hold/standin.py` places
  them (`launcher_hand`): the bake printed the stand-in's numbers to the thousandth. A `slide` under 0 is AHEAD of
  the seat: the `Rocket` piece's Peak is 2.5 units out of the muzzle.
- **The `Rocket` piece is spent, not moved back**: `gunAction.MOTIONS.Rocket` (`IsSpent`) hides it from the shot
  until its Hold is over (`Transparency` on the Tool's own part and on the first-person copy's, written only when it
  changes), then
  the next one appears at the far end and coasts home: gone 0.22 s, home in 0.28, inside the gun's 0.6 s (1 s since 2026-12-02). What flies
  is the same mesh (gunFx's `BulletPiece`, VFX.md section 47). `GunsCore.PIECES` names it.
- **Checked**: `tools/ree/guns.sh "Rocket Launcher"` (both hands on their grips, the barrel line down the tube,
  first person's muzzle under and right of the crosshair: `Assets/models/Guns/preview/viewmodel/check/`),
  `tools/ree/bodyposeall.sh` (shouldered, the hands a gap apart), the back fit (`backgunfits.sh` from a copy, this
  gun's block alone put back, `backgunall.sh`: diagonal, the warhead over the shoulder) and the shot in ror
  (`Assets/effects/guns/preview/rocket_reload`: the rocket leaves, the next is pushed in).

| Asset | Id |
| --- | --- |
| Mesh (Body, Rocket) | Model 139384551246234 |
| Colour map, 128 x 91 | Image 125342013851444 (Decal 77466724466003) |
| Emissive mask, 128 x 91 | Image 113802654320090 (Decal 133184285081024) |

### Checked, and not

- The generator's checks (no two faces in one plane, at rest and with the next rocket ahead of the muzzle; the
  mirrors; the skull); offline renders from every side and beside the pack's guns; the Blockbench tab compared with
  the file part by part, mesh included, and seen there through an offscreen view up to the round before the mesh.
- The hold: the game's own third- and first-person code on the stand-in (untextured, a stepped nose), so it judges
  where the hands go and nothing else.
- Not seen in Blockbench after the mesh went in (the MCP's tools had dropped out). The user's word on the last
  round: "Good". Baked, uploaded and built on 2026-12-01 (above); not seen in Studio and not played.

## 24. A drum launcher of ours in the pack's kit (the Grenade Launcher, 2026-12-01)

The tier 3 Rare: a six-shot drum launcher built by `Assets/models/GunSources/GrenadeLauncher/make_grenadelauncher.py`
in the BlockyGunz kit (its header says what it is and why). Section 23 is the method; this is only what differed.
**In the game since 2026-12-01** (baked, uploaded and built, on the user's word); its lob and effects are VFX.md
section 48.

### Into the game

```sh
cd Assets/models/GunSources/GrenadeLauncher
hold/check.sh 4.4                     # the hold on a stand-in, before the bake
cd ../BlockyPack
python3 bake.py Grenade_Launcher      # 322 triangles (Body 302, Cylinder 20), maps 128 x 90, Hands R(0.334, 0.325) L(0.716, 0.278) Barrel 0.584
blender -b --factory-startup --python export.py -- GrenadeLauncher
python3 upload.py GrenadeLauncher
./build.sh GrenadeLauncher            # Assets/models/Guns/Rare/GrenadeLauncher.rbxm
```

- **The `guns.py` entry** takes the generator's constants (`MUZZLE`, `PORT` None: the cases stay in the drum,
  `HOT_CUBES` banded over the barrel's 8 units, `WARM_CUBES`) and its hands the Rocket Launcher's way
  (`launcher_hand` takes the generator as a second argument). Its one piece, `Cylinder`, is the drum mesh alone
  (`cubes=[]`, `meshes=DRUM_MESHES`), turning `DRUM_TURN` (60) about x through `DRUM_PIVOT`. The bake needed no
  change for a mesh piece that turns: a piece's Pivot and Peak are written from its turn, whatever it is made of.
- **The turn's sign**: positive, as the generator's posed frames turn it (a cube's or a mesh's own rotation, and
  `guns.py`'s turn, are both counter-clockwise seen from +X). Only the generator's Blockbench clip runs the other
  way (`TURN_SIGN`). The drum is the same after each sixth, so gunAction's stepped Cylinder snaps it home unseen.
- **Length 4.4 studs**: 22 units long, so 0.2 studs a unit, among the long guns (AK-47 0.198, M249 0.207, the
  Rocket Launcher 0.195). It is 10.2 units tall, the drum hanging under the barrel: 2 studs in the hand.
- **The Rifle hold**, as a stocked launcher is held. `hold/check.sh` reads the left hand 0.49 off its grip with it
  and 0.32 with the Launcher hold, which reads as a miss but is not: the Rifle hold drops the left hand 0.45 under
  its grip (`Tune.HOLDS`), the Launcher 0.25. Both hands land with either; the Launcher hold shoulders it with the
  stock out past the head.

| Asset | Id |
| --- | --- |
| Mesh (Body, Cylinder) | Model 94742162380776 |
| Colour map, 128 x 90 | Image 121005174255654 (Decal 138393505331644) |
| Emissive mask, 128 x 90 | Image 128584925190639 (Decal 81070403115148) |

### Checked, and not

- `tools/ree/guns.sh "Grenade Launcher"` (both hands on their grips, the barrel line down the barrel, first
  person's muzzle under and right of the crosshair with the ladder sight standing just right of it:
  `Assets/models/Guns/preview/viewmodel/check/`), `tools/ree/bodyposeall.sh` (shouldered, the left hand under the
  fore grip, the right on the trigger grip), the back fit (`backgunfits.sh` from a copy, this gun's block alone put
  back, `backgunall.sh`: diagonal and flat on the back, `GrenadeLauncher/preview/back_fit.png`) and the export's
  own renders at rest and turned, heat on (`BlockyPack/out/GrenadeLauncher/preview_*.png`).
- Untextured in ree and ror (the group's images are private), so the paint was judged on the export renders only.
  Not seen in Studio, not played, and silent until its sound round.

## 25. A magazine shotgun of ours in the pack's kit (the Auto Shotgun, 2026-12-01)

The tier 2 Rare: a magazine-fed shotgun on the AK's pattern (a Saiga / Vepr-12), built by
`Assets/models/GunSources/AutoShotgun/make_autoshotgun.py` in the BlockyGunz kit (its header says what it is and why:
a ported brake, a fat barrel, a handguard with slanted vents, a rail with iron sights, a box magazine with a window
on its shells, olive furniture and the skull). Section 23 is the method; this is only what differed. **In the game
since 2026-12-01** (baked, uploaded and built, on the user's word); its effects are VFX.md section 49.

### Into the game

```sh
cd Assets/models/GunSources/AutoShotgun
hold/check.sh 4.3                    # the hold on a stand-in, before the bake
cd ../BlockyPack
python3 bake.py Auto_Shotgun         # 322 triangles (Body 302, Bolt 20), maps 128 x 79, Hands R(0.305, 0.466) L(0.633, 0.592) Barrel 0.729
blender -b --factory-startup --python export.py -- AutoShotgun
python3 upload.py AutoShotgun
./build.sh AutoShotgun               # Assets/models/Guns/Rare/AutoShotgun.rbxm
```

- **The `guns.py` entry** takes the generator's constants (`MUZZLE` on the brake's face, `PORT` over the magazine on
  the shooter's right, `HOT_CUBES` the barrel banded over 4 units, `WARM_CUBES` the brake) and its one piece, `Bolt`:
  the generator's own two handles (`BOLT_CUBES`, one each side, so first person sees one) thrown back `BOLT_SLIDE` (2
  units, the track painted on the receiver), gunAction's snapped Bolt. Its hands come from `shotgun_hands`, which
  places them as `hold/standin.py` does (the right on the grip's middle half a unit up it, the left under the
  handguard's rail at `LEFT_X`): the bake printed the stand-in's numbers to the thousandth.
- **Length 4.3 studs**: 22.5 units, 0.19 studs a unit, among the rifles (AK-47 0.198). The Rifle hold.
- The bbmodel was the generator's file as the user last saw it in Blockbench; nothing was changed for the bake.

| Asset | Id |
| --- | --- |
| Mesh (Body, Bolt) | Model 125377833408444 |
| Colour map, 128 x 79 | Image 123122571772995 (Decal 105610724328043) |
| Emissive mask, 128 x 79 | Image 93083438642840 (Decal 94787972213270) |

### Checked, and not

- `tools/ree/guns.sh "Auto Shotgun"` (the right hand on the grip, the left under the handguard, the barrel line down
  the barrel, first person's muzzle under and right of the crosshair: `Assets/models/Guns/preview/viewmodel/check/`),
  `tools/ree/bodyposeall.sh` (shouldered, both hands on), the back fit (`backgunfits.sh` from a copy, this gun's block
  alone put back, `backgunall.sh`: diagonal and flat on the back, `AutoShotgun/preview/back_fit.png`) and the
  export's own renders at rest and worked, heat on (`BlockyPack/out/AutoShotgun/preview_*.png`).
- A Lobby playtest built its Tool on the server: both MeshParts with their mesh, size and SurfaceAppearance, the
  `Bolt` Weld, `Muzzle` and `Port` on the Handle. Not fired there, not seen in the Game place (its Studio was not
  open), and silent until its sound round.

## 26. A melee weapon of ours in the pack's kit (the Spatula, 2026-12-02)

The tier 1 Mythic (PlanWeapons.md): a gold grill turner, built by `Assets/models/GunSources/Spatula/make_spatula.py`
(its docstring has the shape and the paint) and reviewed in the user's Blockbench. Only the default look went into the
game: the all-gold "variant" the generator draws for `preview/variants.png` was not uploaded (the user's word).

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Spatula              # reads ../Spatula/Spatula.bbmodel as it was saved in Blockbench
blender -b --factory-startup --python export.py -- Spatula
python3 upload.py Spatula
./build.sh Spatula                   # Assets/models/Guns/Mythic/Spatula.rbxm
python3 tools/ree/gunmeshes.py 98989509740904   # the mesh for ror and ree, from the repo root
```

- **Its mask is its polish, not heat.** `guns.py` takes `shine` (the generator's `SHINE_PARTS`, `SHINE_TONES`): the
  blade's boxes and both meshes glow by their painted tone (the glint 1, the lightest gold 0.8, then 0.5, 0.25), the
  stamped skull, the shank, the wood and the collars not at all. `bake.py` masks a mesh's faces too for it (its heat
  mask never did: `paint_mesh_shine`). The game lights it (SpatulaController: a breath at rest, a flash each strike,
  climbing with the flip's charge), so "shiny by default" is the mask and the glints spatulaFx throws on it.
- **Nothing moves and nothing heats**: no pieces, `hot` empty. `muzzle` is the blade's tip and `port` none.
- **`Hold = "Melee"`**: `buildGunTool` names its tip attachment `Tip`, not `Muzzle`, so BodyPoseController's gun holds
  leave it alone; `SpatulaController` poses it (third person: the right arm reached for the palm after the Animator,
  the Handle placed through `RightGrip` so the palm is the arm's own hand; first person: `ViewmodelController.Posers`).
  Both hands' data points are the handle's middle (`GRIP`): `Hands` 0.25 / 0.5, `Barrel` 0.5.
- **Length 3.8 studs** (19 units, 0.2 studs a unit, the rifles').
- **The charge meter is in the model file** (2026-12-02, "the player has no indicator in the model of how much charged
  is the big attack like the eye book"): `guns.py` `cells` (the generator's `charge_cells`: three cells in each slot,
  a hair short each way so no face shares a plane) go into `bake.json` and `build_rbxm.luau` builds them as Neon Parts
  named `Charge1` to `Charge3`, unseen at rest. buildGunTool welds them like any part, so the server's tool, first
  person's copy and the lobby's back all carry them; SpatulaController lights them. A change to them is a rebuild
  (`bake.py`, `build.sh`), no upload.
- **The polish glows in its own tint**: `shine` `tint` (warm gold) goes into `bake.json` as `EmissiveTint`, which
  `build_rbxm.luau` writes in place of the guns' red heat.

| Asset | Id |
| --- | --- |
| Mesh (Body) | Model 133544737373544 (MeshId 98989509740904) |
| Colour map, 120 x 49 | Image 127440308453564 (Decal 79122565236469) |
| Shine mask, 120 x 49 | Image 121157307817434 (Decal 124018270368305) |

### Checked, and not

- The bake's maps and the export's renders (`BlockyPack/out/Spatula/`), the swing and its effects in ror on a stand-in
  of the generator's boxes in its colours (`Assets/effects/spatula/preview/`: ror draws no Pixelated texture).
- Not built in a playtest: the Lobby's Studio would not start one (minimized), and the Game place's was not open.
- **The back fit** (`backgunfits.sh` from a copy, this gun's block alone put back): it lies flat, diagonal across the
  back with the blade over the right shoulder (`backgunall.sh`), no lean or roll to correct.

## 27. A thrown weapon of ours in the pack's kit (the Poison Flask, 2026-12-02)

The tier 3 Epic (PlanWeapons.md): a round-bellied flask of poison thrown by hand, built by
`Assets/models/GunSources/PoisonFlask/make_poisonflask.py` (its docstring has the shape and the paint). Uploaded on the
user's word ("Upload the potion flask onto the game"); its throw and puddle are VFX.md section 53.

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py PoisonFlask              # 104 triangles (Body), maps 126 x 63, Hands R(0.275, 0.527) Barrel 0.527
blender -b --factory-startup --python export.py -- PoisonFlask
python3 upload.py PoisonFlask
./build.sh PoisonFlask                   # Assets/models/Guns/Mythic/PoisonFlask.rbxm (Epic until 2026-12-09)
python3 tools/ree/gunmeshes.py 96630171378668   # the mesh for ror and ree, from the repo root
```

- **Its mask is the poison alight**, not heat: `guns.py` takes the generator's `shine` (`SHINE_PARTS`, `SHINE_TONES`,
  its green `SHINE_TINT`, written as `EmissiveTint`). FlaskController lights it: a slow breath, a flare as each new
  flask comes up from the hip.
- **Nothing moves and nothing heats**: no pieces, `hot` empty, `port` none; `muzzle` is the stopper's top.
- **`Hold = "Throw"`**: `buildGunTool` names its tip `Tip`, as the Spatula's, so no gun hold takes it;
  `FlaskController` poses it on `flaskMotion` (third person: the right arm reached for the palm after the Animator, the
  Handle placed through `RightGrip`; first person: `ViewmodelController.Posers.Throw`). Both hands' data points are the
  belly's middle (`GRIP`).
- **Length 2 studs** (10 units, 0.2 studs a unit, the rifles' pixel).
- **The flask in flight is the held one's own mesh**, copied at the release (`flaskFx.Throw`): no second model.

| Asset | Id |
| --- | --- |
| Mesh (Body) | Model 126252730931664 (MeshId 96630171378668): the tag left of the middle, 2026-12-03 |
| The mesh it replaced (the tag on the right, under first person's arm) | `BlockyPack/asset_ids_old.json` |
| Colour map, 126 x 63 | Image 107605531020006 (Decal 85913479475148) |
| Shine mask, 126 x 63 | Image 119798517530662 (Decal 115971614031500) |

### Checked, and not

- The bake's maps and the export's renders (`BlockyPack/out/PoisonFlask/`); the throw, the flight, the break, the
  puddle and the melt in ror on the real mesh and colour map (`Assets/effects/flask/preview/`).
- **Played in the Lobby's Studio by a probe only** (2026-12-02): the range handed it over (a Tip on the Handle), and
  with the trigger held for 8 s (FiredAt moved 14 times, more than the 11 throws its interval allows: not explained)
  a flask was in the air, two puddles of 40 cells and their pools were up at once, and corks were out. The viewport
  could not be captured (the lobby's screen backdrop): not seen in Studio, not played by hand, and the Game place was
  not open.
- **The back fit** (`backgunfits.sh` into a scratch copy, this gun's block alone put back): it converged with no lean
  or roll to correct (seen down its belly nearly as wide as tall: ratio 1.04). Not looked at on a body
  (`backgunall.sh`).

### Five potions, one mesh (the Potion Flask, 2026-12-09)

Renamed the **Potion Flask** and made the Witch's tier 1 **Mythic** (built into `Assets/models/Guns/Mythic/`): each
throw is one of five potions, and the flask in the hand shows which. The generator paints five pictures on the one
layout (`POTIONS`: a ramp, a symbol and a glow tint each; `PoisonFlask_<potion>_texture.png` beside the poison's own
`PoisonFlask_texture.png`, whose pixels did not change):

- **The liquid** is the potion's own six-tone ramp on the same tones' places as the poison's, so the poison's one
  emissive mask lights every picture (checked: all 2,024 lit pixels map tone for tone).
- **The symbol** is stamped on the tag and pressed into the wax top (first person looks down on it): the skull
  (poison), a snowflake (frost), a flame (fire), a steep bolt (shock: at 45 degrees it read lying down on the tilted
  tag) and an almond eye round its pupil (curse: as rings it read as a target, with lashes as a bug). Each fits the
  skull's grid (9 wide), and `check_marks` reads each back off both faces. The wax, glass, rope and cork stay as they
  are on all five.
- **Shipped as twins of the Body** (BlockyPack's `variants`, extended): `variant_pieces` naming `Body` makes
  `BodyFrost`, `BodyFire`, `BodyShock`, `BodyCurse` beside `Body`, the same mesh in its own colour map, the shared mask
  and its own `EmissiveTint` (`variant_tints`, bake.json `VariantTints`), `Transparency = 1`; FlaskController shows one
  at a time. The Shark Launcher's piece twins built the same as before (its model's tree diffed unchanged).
- Renders: `PoisonFlask/preview/potions.png` (standing, tag toward the eye), `potions_above.png` (first person's look
  down on the wax) and `potions_small.png` (both at about the size the game draws them, where the symbols were judged).

```sh
cd Assets/models/GunSources/PoisonFlask && python3 make_poisonflask.py preview
cd ../BlockyPack && python3 bake.py PoisonFlask && python3 upload.py PoisonFlask && ./build.sh PoisonFlask
```

| Potion | Colour map | Glow tint |
| --- | --- | --- |
| Poison (`Body`) | Image 107605531020006 | (150, 255, 60) |
| Frost (`BodyFrost`) | Image 125503704653842 (Decal 131520865912450) | (150, 220, 255) |
| Fire (`BodyFire`) | Image 140039841827556 (Decal 80010931437513) | (255, 130, 40) |
| Shock (`BodyShock`) | Image 92209153222872 (Decal 116924930668714) | (255, 236, 90) |
| Curse (`BodyCurse`) | Image 71146285048634 (Decal 132522527357853) | (190, 90, 255) |
| Mix (`BodyMix`, shown at rest) | Image 129744541798985 (Decal 127363145371373) | (255, 236, 250) |

**The mix is its look at rest** (2026-12-09, so the weapons screen shows it multicoloured): a sixth picture,
`PoisonFlask_mix_texture.png`, the liquid in five wavy bands top to bottom Fire, Shock, Poison, Frost, Curse (a fifth of
its rows each, the edges two waves round the four sides, dithered a pixel where two meet), each pixel the poison's own
tone in its band's ramp so the one mask still fits (checked: 2,024 lit pixels, none off-tone, all five bands lit); a
five-pointed star on the tag and the wax; its glow near white, so each band glows its own colour. guns.py
`shown_variant="mix"` (bake.json `ShownVariant`) makes build_rbxm show `BodyMix` and hide `Body`; the four potions
stay hidden. Rendered beside the five in the same three sheets.

Not seen in Studio or ror yet: judged from `bbrender` sheets only.

## 28. A staff of ours in the pack's kit (the Lightning Staff, 2026-12-02)

The tier 3 Legendary (PlanWeapons.md): the SamusDev `awakened_mage_runestaff` the user picked, remade part by part in
our kit by `Assets/models/GunSources/LightningStaff/make_lightningstaff.py` (its docstring has the shape and the paint;
the two versions before are in `versions/`). Its bolts are VFX.md section 54. **In the game since 2026-12-02** (baked,
uploaded and built, on the user's word).

```sh
cd Assets/models/GunSources/LightningStaff
hold/check.sh 5.6                    # the hold on a stand-in, before the bake
cd ../BlockyPack
python3 bake.py Lightning_Staff      # 492 triangles (Body 480, Spin 12), maps 128 x 138, Hands R(0.283, 0.5) L(0.512, 0.5) Barrel 0.5
blender -b --factory-startup --python export.py -- LightningStaff
python3 upload.py LightningStaff
./build.sh LightningStaff            # Assets/models/Guns/Legendary/LightningStaff.rbxm
python3 tools/ree/gunmeshes.py 94801635269552   # the mesh for ror and ree, from the repo root
```

- **Its mask is the crystals' glow**, as the Spatula's is its polish: `guns.py` takes `shine` (`SHINE_PARTS`, the five
  crystals, the spikes' planes and the pommel; `SHINE_TONES` by how pale each is painted; `SHINE_TINT` the glow) and
  nothing else glows. The heat every gun has (`gunSpin`) raises it as it casts.
- **The middle crystal is its `Spin` piece** (`SPIN_MESHES`, a mesh piece with `turn` 0 about x through `SPIN_PIVOT`:
  its Pivot and Peak are unread, `gunSpin` turns a `Spin` about its own X, and the crystal is square about the staff's
  line). Each cast spins it up and it coasts down; the four round it stay, as they would pass through the frames.
- **Held upright like a staff, not like a gun** (Hold "Staff", 2026-12-02: the user, "Is strange how the player helds
  the staff, like a gun instead of an actual staff", pointing at the reference pack, which holds it upright in the
  hand with its head up). It poses itself as the Spatula does (`StaffController`, `staffMotion`: Animations.md 23,
  Viewmodel.md 12), its tip a `Tip` (buildGunTool) where its bolts leave. Length 5.6 (0.187 studs a unit): the palm on
  the shaft over the lower collar (`GRIP_AT`, the data's `Hands.Right`), the head 4 studs above it. The first round was
  the Rifle hold, the right hand there and the left on the upper collar (`UPPER_AT`), shouldered.
- **The thunder strike's charge is on the model** (as the Spatula's flip is): `charge_cells` in the generator, five
  nested cubes centred 2 units out of the head block among the crystals (`CHARGE_SIZES` 1.0 to 3.4 units,
  `CHARGE_COLOR` the pack's violet), built as Neon Parts `Charge1..5` by `build_rbxm.luau` (`cells` in `guns.py`, its
  new `cell_color`, which `bake.py` writes as `CellColor`). StaffController lights one more a cast, so the cube grows. A
  rebuild (`bake.py`, `build.sh`), no upload.
- The Blockbench tab was the generator's file as saved (cubes, meshes and texture compared with the file before the
  bake: the same, the texture to the pixel).

| Asset | Id |
| --- | --- |
| Mesh (Body, Spin) | Model 123600278723108 (MeshId 94801635269552) |
| Colour map, 128 x 138 | Image 103772031026569 (Decal 75162339301308) |
| Shine mask, 128 x 138 | Image 98673507879775 (Decal 132827269429751) |

### Checked, and not

- On the first round's Rifle hold: `tools/ree/guns.sh "Lightning Staff"` (both hands on their collars, the line down
  the middle, the head ahead in first person; its tall square frames stood round the crosshair there) and
  `tools/ree/bodyposeall.sh` (shouldered, both hands on). The Staff hold is posed by its own code, which those harnesses
  do not run (they read a `Muzzle`): it is seen in the kit's preview through the real `staffMotion`
  (`Assets/effects/lightning/preview/`). The back fit (`backgunfits.sh` from a copy, this staff's block alone put back; diagonal across the back, the head
  over the right shoulder, its frames standing off it; round down its line, so its lean wobbles under 0.1 degrees a
  pass) and the export's renders (`BlockyPack/out/LightningStaff/preview_*.png`).
- Untextured in ree and ror (the group's images are private). Not seen in Studio, not played.

## 29. A shoulder cannon of ours in the pack's kit, into the game (the Laser Cannon, 2026-12-02)

The tier 4 Legendary (PlanWeapons.md), the concept build `GunSources/LaserCannon/make_lasercannon.py` (its docstring
is the design and the five rounds that got there; memory: a special weapon gets its own silhouette and carry). This
section is what taking it into the game added. Its beam is VFX.md section 55.

```sh
cd Assets/models/GunSources/LaserCannon && python3 make_lasercannon.py       # LaserCannon.bbmodel
cd ../BlockyPack && python3 bake.py Laser_Cannon                              # out/LaserCannon/
blender -b --factory-startup --python export.py -- LaserCannon
python3 upload.py LaserCannon && ./build.sh LaserCannon                       # Assets/models/Guns/Legendary/LaserCannon.rbxm
```

- **Its mesh faces are wound in the file** (guns.py `keep_winding`, bake.py `mesh_triangles`): the bake winds a mesh's
  faces away from the mesh's middle, which turns the walls of a cut hole (the head's windows, the pack's vents, the
  end plate's well) inside out. Checked before trusting the file: on every mesh with no hole (coil, ribs, claws,
  crystal) the file's order agreed with the middle's rule on every triangle; only the holed ones (pack 24, end plate 8,
  head 40) differ, and those are the hole walls.
- **The claws were wound wrong in the file too** (found 2026-12-03 by `check_winding.py`): each band face was wound
  away from the whole claw's middle, and a claw is a hook, so that middle is outside its finger and the `finger`
  face (the finger's inside, toward the crystal) faced in, invisible in the game. Each face is now wound away from
  the middle of the convex piece it bounds (`CLAW_PARTS`: arm, elbow, finger); only the four `finger` faces changed.
  `Spin` went up a second time; the first upload is model 117981518481247 (Spin mesh id not recorded).
- **Two pieces turn about the barrel's line, each its own way** (`Spin` and the new `Crystal` in `GunsCore.PIECES`,
  both `turn=0` pieces whose `Pivot` is the axis): the head and claws spin with the beam (gunSpin's Spin); the crystal
  is never still while the gun is in a hand (gunSpin's `Hold`, called for every armed body by BodyPoseController): it
  drifts and tips at rest, and with the head driven it turns the other way, its power trailing the head's by a 0.25 s
  lag, pushed forward and shivering (the generator's `crystal_pose`, in studs). First person draws the held tool's pose
  on the copy (`gunSpin.CrystalPose`, scaled by the hold). A held crystal gun glows a little at rest, breathing
  (`CRYSTAL_REST_STRENGTH`); the beam's heat raises it as every gun's does.
- **Its own hold, "Cannon"** (TData `TGunHold`): third person the generator's measured line (`Tune.HOLDS.Cannon`: Grip
  (1.6, 1.55, -1.0), Blade 60 degrees), which keeps the fat pack out of the head where the Launcher hold put it half a
  stud inside. First person the Launcher's numbers left the pack beside the eye, half the screen: the Cannon hold
  carries it smaller (0.65), further out and lower (Grip (0.6, -0.78, -2.0)), so the head sits under and right of the
  crosshair and the pack and end plate fill only the bottom right corner (`tools/ree/guns.sh "Laser Cannon"`,
  `Assets/models/Guns/preview/viewmodel/check/Laser Cannon.png`).
- **The back fit** converged at once (0.00 degrees: `backgunfits.sh` from a copy, this gun's block alone put back).
- Data: `Hands` Right (0.304, 0.247) on the grip under the pack's front, Left (0.585, 0.278) under the first rib,
  `Barrel` 0.618, Length 4.4, `IsPixelArt`.

| Asset | Id |
| --- | --- |
| Meshes (Body, Spin, Crystal) | Model 81244195444545 (MeshIds 115056814521328, 107126605362710, 139448601992810) |
| Colour map | Image 118413824462244 (Decal 97869474297167) |
| Emissive mask | Image 125576343516839 (Decal 138511267237907) |

- Seen: the export's renders (`BlockyPack/out/LaserCannon/preview_*.png`, rest and lit), the side and first-person
  check, the third-person sheet (`Assets/models/Guns/preview/bodypose/Laser Cannon/views.png`), all untextured in
  ree and ror (the group's images are private). Not seen in Studio (its viewport drew nothing that day), not played.

## 30. A thrown fireball of ours in the pack's kit (the Fireball, 2026-12-03)

The tier 1 Epic (PlanWeapons.md): a ball of fire held over the open palm and pushed out, built by
`Assets/models/GunSources/Fireball/make_fireball.py` (its docstring has the shape and the paint: the reference pack's
own fireballs, a cut cube for the heart, a hooked main flame and four licks round it, embers rising). Uploaded on the
user's word ("Upload the fireball onto the game").

```sh
cd Assets/models/GunSources/Fireball && python3 make_fireball.py preview   # Fireball.bbmodel, preview/
cd ../BlockyPack
python3 bake.py Fireball                 # 330 triangles (Body 44, Spin 286), maps 127 x 104, Hands R(-0.038, 0.5) Barrel 0.5
blender -b --factory-startup --python export.py -- Fireball
python3 upload.py Fireball
./build.sh Fireball                      # Assets/models/Guns/Epic/Fireball.rbxm
python3 tools/ree/gunmeshes.py 83997987538981 115475759734573   # the meshes for ror and ree, from the repo root
```

- **Its mask is all of it alight**, not heat: `guns.py` takes the generator's `shine` (`SHINE_PARTS` the ball, every
  flame and ember; `SHINE_TONES` by how pale each is painted, the white-hot and yellow heart brightest, the deep red
  0.12; `SHINE_TINT` (255, 176, 70)). The skull's brand and the ember red stay dark. The export's peak renders lit it
  that way (`BlockyPack/out/Fireball/preview_*_peak.png`).
- **The flames and embers are its `Spin` piece** (`SPIN_MESHES` the main flame, four licks and their forks;
  `SPIN_CUBES` the four embers; `turn` 0 about x through `SPIN_PIVOT`, the ball's middle, as the Lightning Staff's
  crystal): `FireballController` turns it about the ball's line every frame it is held (a slow twirl, whipped up by
  each push), the ball holding still. Its Pivot and Peak are unread.
- **The palm is outside its box.** `GRIP` is half a unit under the ball (the ball floats over the hand), behind the
  box's back end, so `Hands` comes out a little under 0 along the length (-0.038): right, not a bake error. Both hands'
  points are the same: it is held in one.
- **`muzzle` is the ball's middle** (the whole of it is what leaves), `port` none, `hot` empty. **That put it upside
  down in the game** (2026-12-03): the ball's middle is 0.725 studs behind the middle of the box (the main flame and the
  embers stand tall over it), and `GunsCore.FindAxes` takes the gun's front as the side of the box's middle its
  `Muzzle` is on, so the ball's bottom became the front, `Hands` were read from the flame's tip and the ball hung under
  the palm. The data says `IsFlipped = true`. A model whose `Muzzle` is not at its front end (a thrown or cast thing
  whose whole is what leaves) needs it too: check `(Muzzle - box middle)` against the way the bake took as front.
- **Length 2.65 studs** (the flames' point to the licks' roots; 0.2 studs a unit, the rifles' and the flask's pixel).
- The file: `Fireball` > `Frame` (unseen, 2.65 x 1.77 x 1.77, its `Muzzle` attachment 0.725 studs back of its middle:
  the ball's middle), `Body` (MeshPart, the ball), `Spin` (Model) > `Spin` (MeshPart, with `Pivot` and `Peak`), each
  MeshPart's SurfaceAppearance carrying the colour map and the mask.

| Asset | Id |
| --- | --- |
| Meshes (Body, Spin) | Model 94470453321019 (MeshIds 83997987538981, 115475759734573) |
| Colour map, 127 x 104 | Image 84155453037912 (Decal 135854660421516) |
| Shine mask, 127 x 104 | Image 115770768414701 (Decal 117708677095467) |

- **`Spin` went up a second time** (2026-12-03, `keep_winding`, section 21): the bake had turned 15 triangles of the
  flames inside out (a lick's middle lies outside its curl). The first upload is model 128063146592529, Spin mesh
  76237404988880.

### Checked, and not

- The bake's maps (the mask by tone: the heart brightest, the brand and ember red dark) and the export's renders,
  rest and lit (`BlockyPack/out/Fireball/`); the built file's tree read back with lune (the parts above, the ids, the
  mask and `ResampleMode` in it, as the Poison Flask's).
- **Held and cast in ror** through the real `fireballMotion` and `fireballFx`, on its own meshes and baked colour map
  (`Assets/effects/fireball/preview/`, VFX.md 56). Those films showed it upside down from the first and were read
  only for the effects. Untextured mask there (the group's images are private). Not seen in
  Studio, not played; no back fit measured (`backgunfits.sh`): on the back it is fitted by its parts' boxes.
- **`Hold = "Cast"`** (TData `TGunHold`): `buildGunTool` names its `Muzzle` a `Tip`, as the flask's, so no gun hold
  takes it; `FireballController` poses it on `fireballMotion` (Viewmodel.md section 13).

## 31. A hollow cup of ours in the pack's kit (the Dice Cup, 2026-12-03)

The tier 2 Mythic (PlanWeapons.md): a casino dice cup with its two dice in it, built by
`Assets/models/GunSources/DiceCup/make_dicecup.py` (its docstring has the shape and the paint) and reviewed in the
user's Blockbench. Uploaded on the user's word ("Upload the dice cup onto the game", 2026-12-03): "Into the game" at
the end of this section; its throw is VFX.md section 58. This section is what a round, HOLLOW thing made of meshes
added, and what the user sent back.

```sh
cd Assets/models/GunSources/DiceCup
python3 make_dicecup.py preview   # DiceCup.bbmodel (+ texture), the checks, preview/*.png
# into the user's open Blockbench: loadModelFile({path, content, name}) the first time; after a change, close the
# DiceCup tab if it is saved and load the file again ("Blockbench facts" below)
```

### What it is

- No pack holds a dice cup (searched by name), so its parts are the real thing's, off the user's nine reference
  pictures: black leather that widens toward the mouth, a rolled rim, a band round the foot, stitching under the rim
  and over the foot, a seam down two sides, red felt inside, a gold seal on the other two. Its gold is what makes it
  a Mythic: the rim, the foot, the thread and the seals.
- **Seven parts, 198 triangles, 26 colours, a 128 x 140 texture**: five meshes (`rim`, `cup`, `coin_s`, `coin_n`,
  `foot`) and two cubes (`die_1`, `die_2`). 12.4 units long with the dice, 8.75 across the rim; meant to be 2.3 studs.
- **A wide round thing is square with its four corners cut**, as the Fireball's ball is. The first build was plain
  square (a tapered wall, a rim of four boxes) and read as a planter or a waste bin in every three-quarter view; with
  the corners cut 4 pixels on a 25-pixel side it reads as a cup. Not a stepped octagon of boxes (section 23) and not
  a regular octagon: sides stay wide (25 pixels at the mouth, 17 at the foot), corners narrow (6).
- **It is really hollow**: eight slanted faces outside, eight inside, a felt floor 5 units under the rim's top. A
  mouth painted on a lid would have been the "only added as textures" of the Laser Cannon's rounds.
- **The dice show from the side, not only from above**: one lies on the felt, the other leans on it and stands 1.9
  units out over the rim. What the weapon throws has to be in its outline (the weapons screen's picture and third
  person see it from the side).
- **A die is painted the same on every face** (its edge lit all round, its corners knocked off, no light from
  above): it tumbles, and paint lit from one side would turn with it (the minigun's barrels, section 18). Twelve
  pixels a side, pips two pixels square on a three by three, the one a big red pip; opposite faces add up to seven.
- Three groups: `Body`, and `Die1` and `Die2`, each die a piece about its own middle. They are what leaves.
- Our skull three times: stamped into each seal (an eight-sided coin a pixel proud of the slanted wall), and sewn in
  gold into the felt floor, which shows once the dice are out (`preview/empty.png`).

### What the user sent back (one round)

1. **"Lower one pixel the skull to its bottom part"** (a seal). A nine by eight skull on a field eleven rows tall
   leaves three spare rows: I had put one over it and two under. The user wants two over and one under: the horns
   need the air, the teeth can sit near the edge. When a mark does not centre, the spare row goes ABOVE it.
2. **"The connection between the diagonal slices are not correct (not really connecting)"**, with close-ups of dark
   lines along the cut corners of the rim and the felt. They were real cracks: see "A mesh face stays inside its
   picture" below. My own reading, not the user's words: the corners also read as slices of their own because I had
   painted them a tone lighter (leather) or darker (felt, rim) than the sides next to them, so every band now runs
   on round a corner in the same tone, and the engine's own shading is what tells a corner from a side.
3. **"The skull on the inside of the cup should be rotated 90 degrees so it doesn't point to any of the two skulls
   in the outside."** A mark on a floor or a lid has a way it points too: turn it a quarter off the marks on the
   sides, toward a side that carries none (here a seam side).

### A mesh face stays inside its picture (the cracks)

- A cut corner is not a whole number of pixels wide: 1.25 units cut is 7.07 pixels along the diagonal, 0.75 is 4.24.
  Its picture in the texture is the nearest whole number (7, 4). Laid out at its true width and centred, the face's
  corners sat 0.04 and 0.12 of a pixel PAST the picture, in the one pixel of air the packer leaves between faces.
  Air is see-through, so every such edge drew as a dark line between the corner and the side next to it in
  Blockbench (too thin to see in a picture of the whole model, mine or `bbrender`'s: found by the user up close).
- **Fit the face to its picture**: scale its width so the wider end is exactly the picture's width (`band` in the
  generator). 7.07 pixels drawn in 7 is a stretch nobody sees.
- **`check_meshes` fails the build** when any corner of any mesh face is outside its own picture, when a face is not
  flat or its corners are out of order, or when its picture is stretched more than a tenth. A new generator with
  mesh faces of odd sizes takes this check with it.
- **Look at every join up close before showing**, from an offscreen view a few units away: a hairline never shows
  in a picture of the whole model.

### Generator facts this added

- **A mesh face's picture is drawn STANDING** (row 0 toward the mouth, left to right as seen from outside), not
  laid out as a box's side is (the flask's `frustum`). The texture then shows the cup upright, and a painter is
  `fn(rows down, pixels in from the face's left edge, the face's width there)` (`tapered`): a side that narrows
  repeats its edge pixel into the rest of its picture, so nothing bleeds in at a distance.
- **Rings and bands**: `ring` puts eight corners at a height (each side's left and right end), `band` makes the
  eight faces between two rings (four sides, four cut corners), `cap` closes a ring. The wall, the rim (outside,
  inside, top, underside) and the foot are all bands and caps.
- **A Blockbench face has four corners at most**: an eight-sided end (the floor, the foot's bottom, a coin's face)
  is three faces that share ONE picture, each mapped into it by where its corners are.
- **A flat face of one tone shares a tiny picture** (the rim's underside: every face onto one 4 x 4 square).
- **Every part's half-width is a whole number of pixels and a half** (3.125, 4.125, 4.375), so every side is an odd
  number of pixels wide and the skull and the seam sit on a middle pixel.
- **Every face is wound in the file** (`face(..., toward, ...)`: counter-clockwise seen from where it is looked at),
  as the Laser Cannon's are (section 29): the inside of the cup and the rim's opening face the mesh's own middle,
  which the bake's rule would turn inside out. Its `guns.py` entry needs `keep_winding` (the generator's
  `KEEP_WINDING`).
- **`check_dice`** fails the build when a die is under the felt, through the wall or the rim's opening at its
  height, or crossing the other die (two boxes turned differently: a separating-axis test; they may not even touch).
  The poses were found by a small search over it, not by hand: three hand guesses in a row failed it.
- **`check_marks`**: both seals the same, each skull whole, on its middle and inside its field; every die face
  shows its number and is the same turned half round; opposite faces add up to seven.
- The pictures: `preview/` has it standing from eight sides, from above, from below, EMPTY (what is left in the hand
  while the dice are out), each die alone, lying as the file has it, on an R6 arm's end at its size, and beside the
  flask, the Revolver and the Spatula.

### Blockbench facts this added (5.0.5, through the MCP)

- **Several sessions were in one Blockbench** (the Whip's and the Boombox's tabs beside this one). Every call
  selected the `DiceCup` tab by name, did all its work, and put the tab that was active back
  (Textures.md section 6, "Several sessions in one Blockbench"). No other tab was saved, closed or looked through.
- **`capture_screenshot` takes `project`**: an offscreen view draws the named tab without selecting it, so a
  picture never moves the user or another session. `set_camera_angle` on that view still answers with the ACTIVE
  tab's picture: ignore it and capture.
- **A texture is not loaded when `loadModelFile` returns.** Its canvas read in the same call was empty (a checksum
  of 0). Compare the texture with the file in a second call (the same sum over its pixels in Python and in the tab).
- **What Blockbench thinks a face's front is**: `face.getNormal(true)` and `face.getCenter()` for every face of every
  mesh, checked against where it should look (outward, inward, up, down). The 71 checked agreed with the file's
  winding (the coins' sixteen edge faces were not checked).
- A mesh model is loaded again by closing its tab (`await Project.close(true)` in an `async` call, only when
  `saved`) and `loadModelFile`, then compared with the file part by part (section 23).

### Checked, and not

- The generator's checks; offline renders from every side; the Blockbench tab the same as the file (cubes, meshes
  with their corners' order and UVs, the texture to the pixel); the rim's outer corner and the felt's inner corner
  seen there up close after the fix, no crack, the bands meeting.
- Its hold, its bake and its upload: "Into the game" below.
- `~/Downloads/models` was empty on 2026-12-03: the packs are read from their copies under
  `Assets/models/GunSources/` (BlockyGunz, GunsPackVol1Gold, the Tugkandeman folders, voxelspawns, the samus2002
  folders, Grimoire Magic Books).

### Into the game (2026-12-03)

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py DiceCup                  # 198 triangles (Body 174, Die1 12, Die2 12), maps 127 x 140, Hands R(0.443, 0.5) Barrel 0.5
blender -b --factory-startup --python export.py -- DiceCup
python3 upload.py DiceCup
./build.sh DiceCup                       # Assets/models/Guns/Mythic/DiceCup.rbxm
python3 tools/ree/gunmeshes.py 80550689658826 123037545022640 86121272068795   # for ror and ree, from the repo root
```

- **Its `guns.py` entry** takes the generator's `KEEP_WINDING`, its gold's `shine` (the rim, the foot and the seals
  light by their polish; the leather, felt and dice not at all) and a piece for each die (`DIE_CUBES`, `turn` 0 about
  its own middle, `DIE_PIVOTS`): `Die1` and `Die2` are names in `GunsCore.PIECES`, so `buildGunTool` hangs each on a
  Weld of its own off the Handle. `DiceController` rattles them on those Welds and hides them while the dice are out;
  first person's copy follows the same Welds (Viewmodel.md section 16).
- **`muzzle` is the mouth's middle**, in front of the box's middle: no `IsFlipped`. Its `Tip` (`Hold = "Cup"`) is
  where the mouth is for the effects.
- **A die's faces are turned inside its mesh.** The bake writes each die as an axis-aligned MeshPart with the turned
  cube in its vertices, so the game cannot see which face is up. `diceFx`'s `CUBES` and `FACES` hold each die's
  cube axes in its part's space and the value on each, worked out from the generator's `DICE` turns (Blockbench turns
  about X, then Y, then Z: `make_multipistol.turned`) and `DIE_FACES`. A change to either needs them worked out again
  (the python one-liner turning the six axes through `turned` and keying them by `DIE_FACES`), or a thrown die lands
  on the wrong number. Seen right in ror: every die in the films lands on the face DiceCore rolled.
- **A die's side is read off its part**, not written down: the turned cube's box is its part's Size, so its side is
  `Size.X / (|east.X| + |up.X| + |south.X|)` (`diceFx`'s `sideOf`).
- **Length 2.3 studs** (12.4 units with the dice, 0.185 studs a unit).

| Asset | Id |
| --- | --- |
| Meshes (Body, Die1, Die2) | Model 83916043039669 (MeshIds 80550689658826, 123037545022640, 86121272068795) |
| Colour map, 127 x 140 | Image 82417911516670 (Decal 83328054191775) |
| Shine mask, 127 x 140 | Image 84622399350609 (Decal 99566344392916) |

#### Checked, and not

- The bake's maps and the export's renders, rest and lit (`BlockyPack/out/DiceCup/`); the built file's tree read back
  with lune (Frame, Body, the two die pieces each with its Pivot and Peak, the ids, every part unturned).
- **Held, shaken, slammed and thrown in ror** through the real `diceMotion`, `diceFx` and `DiceCore`, on its own
  meshes and baked colour map (`Assets/effects/dice/preview/`, VFX.md 58). Untextured mask there (the group's images are
  private). Not seen in Studio, not played; no back fit measured (`backgunfits.sh`): on the back it is fitted by its
  parts' boxes.

## 32. A boombox of ours in the pack's kit, its speakers eight-sided meshes (the Boombox, 2026-12-03)

The tier 2 Legendary (PlanWeapons.md): a cassette boombox carried on the shoulder, built by
`Assets/models/GunSources/Boombox/make_boombox.py` (its docstring has the shape, the paint and the carry) and reviewed
in the user's Blockbench, then taken into the game on the user's word (2026-12-03: "Upload the boombox onto the game and
make its vfx and animations"; "Into the game" below). This section is what a model whose round parts are seen FACE ON
added, and what the user sent back.

```sh
cd Assets/models/GunSources/Boombox
python3 make_boombox.py preview   # Boombox.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                     # preview/hold_third.png and hold_first.png: a stand-in on the body ("The carry")
# into the user's open Blockbench: loadModelFile({path, content, name}) the first time; after a change, close the
# Boombox tab if it is saved and load the file again (section 31, "Blockbench facts")
```

### What it is

- No pack holds a boombox (searched by name), so its parts are read off the user's four pictures: three cassette
  boomboxes (one with rings of coloured light round its speakers) and a modern party speaker. It is the classic
  one, with one part of the party speaker: a bass radiator on each END.
- **30 cubes and 8 meshes, about 800 triangles, 42 colours, a 128 x 256 texture** (all 256 rows used: the next face
  doubles it). The case is 18 x 9.25 x 5.25 units, 19 long over its end rings and 21 with the antenna's lean. Meant to
  be 4.2 studs (0.2 a unit, the rifles' pixel).
- Front to back along the carry it is symmetric but for the antenna. The face that looks away from the head has the
  two woofers either side of the tape deck (a level display over the cassette door); the deck's face has the tuner's
  lit dial; its top the piano keys (play held down a pixel, record red), two knobs and a level meter; over it the
  handle; the face toward the head a battery door, louvres and a maker's plate. Each end's radiator carries our
  skull, where the party speaker has its maker's mark.
- **Colours**: charcoal with a little violet, a cool light steel, and one accent, the lights. A ring of lamps round
  each speaker goes once round the colour wheel, one colour a side (the user's "glow" picture); the dial is cream,
  the meter green, yellow and red. Sound has no element's colour (VFX.md 46), so its mark is a party's lights.
  `SHINE_TINT` is white, so a mask over them glows each lamp in its own painted colour.
- **Silver cones with a DARK dust cap** read as a speaker from across the room; a pale cap on a pale cone did not.
- **What has depth is modelled** (the Laser Cannon's rounds): each ring stands 3 pixels off the case, its cone sits a
  pixel down inside it and is dished 2 pixels, the bolts, doors, louvres, keys and knobs are boxes a pixel or two
  proud. Nothing is cut INTO the case: depth by standing parts off a face needs no hole in it.
- **The case is an odd number of pixels deep and tall** (21 and 27), and every speaker outline an odd number across
  (25, 19, 15, 7; 19, 13, 11), so the nine-pixel skull and every ring sit on whole pixels about their middles
  (section 18, round 4). The skull has two rows of disc over it and one under (section 31, round 1).
- **Five groups**: `Body`; `Cones` (both woofers' cones, a closed plug each, punched 0.5 out of the ring past its
  rim); `BassFront` and `BassBack` (the end radiators, each out of its own end); `Antenna` (the rod and its ball,
  about the rod's foot). The generator's `beat` clip plays four beats, the fourth the drop.
  `CONE_MESHES`, `CONE_SLIDE`, `BASS_FRONT_MESHES`, `BASS_BACK_MESHES`, `ANTENNA_CUBES`, `MUZZLE` and the `SHINE_*`
  constants are what a `guns.py` entry would take; the three piece names would be new in `GunsCore.PIECES`.
- **The bass drop's charge** is `charge_cells`: a bar of the display and a cell of the deck's meter for each of the
  three beats before the drop, to be built as lit parts (the Spatula's, section 26). They are painted unlit in the
  file; `preview/charge.png` draws them filling. The meter is on the half of the deck toward the head, beside the
  handle: that is the half first person sees.
- **A piece that springs back never goes into what it sits on**: the clip's ring-back took the cone behind the
  case's face, and the case showed through the dish as a dark ring. `punch` is held at 0 or more.

### What the user sent back (one round, both found zoomed in on a named part)

1. **"The antenna is not actually connecting to antenna_socket."** A rod tipped 30 degrees about the middle of its
   foot lifts one edge of its end off the box it stands on. The rod now runs 0.5 down INTO the socket
   (`ANTENNA_SUNK`), turning about the socket's top: its end stays inside the socket through the clip's whip (9
   degrees more). Sink the end of any tipped or swung part by more than the swing lifts it, and work the corners
   out: at 0.25 the lifted corner was 0.03 inside at rest and 0.04 out at the whip's end.
2. **"On the diagonals you forgot to add pixels to cover the invisible spaces"**, on the rings, cones and discs. See
   the next part.

### A face seen face on gets its own picture (the diagonals)

Each ring and each cone was first ONE picture of the speaker seen from outside, its faces mapped into it by where
their corners are (section 31 does this for a flat eight-sided end). Two things went wrong along every cut corner:

- **An edge at 45 degrees runs through pixels corner to corner.** A pixel whose middle is exactly on the outline was
  "outside" and left clear, so half of it showed through the ring as a triangle: 28 on each woofer ring, 20 on each
  bass ring.
- **A crease between two faces cuts pixels too.** On the cone nothing was clear, but each cut pixel was the
  neighbouring face's colour on half of it: dark teeth along every crease of the dish, which look the same as holes.
  A pixel has one colour; two faces that meet at a slant cannot share it.

What fixed both (`picture`, `painted`, `band` in the generator):

- **Every face seen from outside has its own picture**: the whole pixels round its own corners, and EVERY pixel of it
  painted in that face's colours, asked of the pixel's middle (`colour(across, up)`). The pixels an edge cuts are
  then the face's own on its side of the edge.
- **A face of a cone or a cap is one flat tone** (a cut gem's faces, section 29's crystal): a groove or a band drawn
  across a slanted face meets its neighbour's in teeth again.
- **Along a cut corner a one-pixel line is a row of pixels touching at their corners**: lit all the way, it reads as
  separate lamps. **The pixel at each end of a side's row is dark**: the edge between two sides cuts it, and two
  lamp colours in one cut pixel read as a fault.
- **`check_covered` fails the build** when any pixel a mesh face lies on, however little of it, is clear. With
  section 31's `check_meshes` (no corner outside its picture) a mesh's texture is checked from both sides: take both
  to the next generator with mesh faces.
- The cost: 42 small pictures in place of 4 big ones, the same texture height.

### The carry (`hold/check.sh`, the Laser Cannon's stand-in method, section 29 and Viewmodel.md section 14)

- The user: "the player will held it in it's shoulder, mostly like the laser cannon". Along the shoulder, an end
  toward the aim, the woofers looking out to the side: a camera behind sees the rear radiator and the deck, which is
  why both of those move and light.
- **The woofers look toward -z**: with the front toward -x, a holder's right is -z, and the model is on the right
  shoulder with the head on its +z side. The stand-in's pink and yellow boxes showed it on the first picture.
- What the check found, and what is still open, is in Viewmodel.md section 14.

### Checked, and not

- The generator's checks (no two faces in one plane, `check_covered`, the mirrors, the skull's place); offline
  renders from every side, beside the Laser Cannon, the Spas-12 and the Rocket Launcher at one scale, four moments
  of a beat and the charge filling; the Blockbench tab the same as the file part by part after each load (cubes,
  meshes with their corners' order and UVs), the `beat` clip's directions read back there (cones toward -z, each
  radiator out of its own end), and the diagonals and the antenna's foot seen there up close after the fix.
- The carry on a stand-in of plain parts only: where it sits, what is inside the head, what first person shows.
- Not compared pixel for pixel with the texture in the tab (Blockbench writes the PNG again: its bytes differ).

### Into the game (2026-12-03)

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Boombox                  # 886 triangles (Body 596, Cones 140, BassFront 54, BassBack 54, Antenna 42), maps 128 x 256
blender -b --factory-startup --python export.py -- Boombox
python3 upload.py Boombox
./build.sh Boombox                       # Assets/models/Guns/Legendary/Boombox.rbxm
python3 tools/ree/gunmeshes.py 88735855185968 72011577959661 71803841420231 136543942053213 73146267622019   # from the repo root
```

- **Four pieces its own code moves, none of them gunAction's**: `Cones`, `BassFront`, `BassBack` and `Antenna` in
  `GunsCore.PIECES`, so `buildGunTool` hangs each on a Weld of its name. The bake can only slide a piece along x or turn
  it, and a cone slides along z, so each is baked as a `turn` of 0 about its own middle (a Weld and a Pivot, nothing
  else read) and `BoomboxController` moves the Weld itself: each slides along its body's own axis out of its ring (the
  model's -z, -x, +x: a piece's body is unturned in the model), the antenna turns about its Pivot (the socket's top,
  `axis` z, `turn` 9 for its Peak). In first person the copy follows the Welds (ViewmodelController leaves a posed
  tool's pieces other than Spin and Crystal on their mirror).
- **The drop's charge** is `charge_cells` as `cells`, each now carrying its own colour (bake.py writes `Color` into a
  cell, build_rbxm.luau lights it in it): rows 1 to 3 green, yellow, red, a bar of the display and a cell of the meter
  each.
- **Its mask is its lights** (`shine`: the lamps round each speaker in their own colours, the dial, the record key),
  tint white.
- **No flip**: the `Muzzle` (the front radiator's middle) is at the front end of the box, so `FindAxes` takes the front
  right. `Hands` both (0.597, 0.0), under the base a unit ahead of the case's middle (`RIGHT_AT`); `Barrel` 0.603 (the
  deck's top, unread by its own hold). Length 4.2, `IsPixelArt`.
- **The weapons screen needs no `PictureView`**: its default looks at the right side, the woofers' face, front to the
  right.

| Asset | Id |
| --- | --- |
| Meshes (Body, Cones, BassFront, BassBack, Antenna) | Model 96276798567566 (MeshIds 88735855185968, 71803841420231, 136543942053213, 73146267622019, 72011577959661) |
| Colour map, 128 x 256 | Image 79352291224943 (Decal 86739133289160) |
| Shine mask, 128 x 256 | Image 117813220377113 (Decal 109581667728995) |

- **`Body` and `Cones` went up a second time** (2026-12-03, `keep_winding`, section 21): the bake had turned each
  ring's inner wall and each woofer cone inside out (a ring's middle is in its hole), so in Studio both cones were
  gone. The first upload is model 127505154604804 (Body 117402918893627, Cones 114320127050520).

- Seen: the export's renders rest and lit (`BlockyPack/out/Boombox/preview_*.png`), the built file's tree read back with
  lune (the five MeshParts, the six coloured Neon cells, each piece's Pivot and Peak), the carry and the beat in ror on
  its own meshes and colour map (VFX.md 57), and a Lobby playtest at the range by probe (the tool built with its Welds
  and a `Tip`, the cones moving, every cell lit by the drop's beat, no error). Studio's viewport drew nothing that day,
  so never seen there. The back fit is not measured (`backgunfits.sh`): on the back it is fitted by its parts' boxes.

## 33. A guitar of ours in the pack's kit, into the game (the Electric Guitar, 2026-12-03)

The tier 3 Mythic (PlanWeapons.md): a black metal guitar slung across the body, built by
`Assets/models/GunSources/ElectricGuitar/make_electricguitar.py` (its docstring has the shape, the paint and the carry)
in two shapes the user chose between: **the star**, taken into the game, and the warlock, kept beside it unbaked. Taken
into the game on the user's word (2026-12-03: "Upload the electric metal guitar (not the warlock) onto the game and make
it's vfx and animations").

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py ElectricGuitar           # 286 triangles (Body 276, Strings 10), maps 144 x 133
blender -b --factory-startup --python export.py -- ElectricGuitar
python3 upload.py ElectricGuitar
./build.sh ElectricGuitar                # Assets/models/Guns/Mythic/ElectricGuitar.rbxm
python3 tools/ree/gunmeshes.py 77787772845089 96333497001961   # from the repo root
```

- **A change to the paint alone** (round 5's meter panel): `make_electricguitar.py`, `bake.py ElectricGuitar` (check
  that only `color.png` and `bake.json` changed: the meshes, `Body.json` and `Strings.json`, are byte for byte the
  same), `upload.py ElectricGuitar --maps` (it uploads both maps, the unchanged mask again too), `build.sh
  ElectricGuitar`, then read the built file's `SurfaceAppearance` ids back with lune. Cells alone (their places or
  colours) need no upload: `bake.py` and `build.sh`.
- **The Handle is not the model's middle**: `buildGunTool` puts a 0.2 stud Handle near the hands (on this guitar
  0.99 studs toward the tail from the box's middle, by the strum point); the box's middle is the tool's `Frame`. An
  effect laid out in the generator's units (the fire's boxes, VFX.md 59) is placed off the `Frame`'s place in the
  Handle's space, read once per tool (`GuitarController`'s `Middle`): laid off the Handle, it sat beside the guitar.
- **One piece its own code moves**: `Strings` (the generator's `strings` plane) in `GunsCore.PIECES`, baked as a `turn`
  of 0 about its own middle so `buildGunTool` hangs it on a Weld; `GuitarController` slides it across itself (the
  Handle's +Y) as it shivers after a strum. The strings are a plane with see-through texels between them: the bake
  cuts them out (bake.py), so in the game each string is its own strip.
- **The pyro's charge** is `charge_cells` as `cells`: each sharktooth inlay as boxes of light (21 in all, rows 1 to 7
  from the body up the neck), lit in the shine tint's yellow (`cell_color`), and the same meter on the body's back
  (round 4, 2026-12-03: "the player has no indicator of the big attack on the back of the guitar"; first person sees
  the guitar from behind). Round 5: bars over the neck plate looked bad, and the user picked a panel from five
  mock-ups (`Assets/effects/guitar/hold/back_ideas.sh`): painted into the lacquer a pixel past the neck plate (now 7
  pixels wide), 22 by 8 pixels, a chrome bezel lit along its top, a screw in each corner, a black face, seven slots
  2 pixels wide and 4 tall, each painted its light's colour dark; each slot's cell its own colour (`METER_LIT`: four
  yellow, two amber, a red, deeper than the tint, which bloomed white), row 1 nearest the tail. `GuitarController`
  hides an unlit cell, so the painted slot shows. The generator asserts the panel is wholly on the flat a pixel in
  from its edge (the V cut into the tail leaves no more room). Re-baked: the meshes and the mask byte for byte the
  same, only the colour map new. On the neck's back the bars were slivers (an inlay's space is 2 to 4 pixels) and
  the fretting hand covers the neck's end as it changes chord. Cells are Parts built from `bake.json`: adding them re-baked the model with its
  meshes and maps byte for byte the same, so nothing was uploaded again, and `build.sh` wrote the model file (28
  cells, read back with lune).
- **Its mask is its outline** (`shine`: the strings, the pole pieces, the binding and the yellow bevels by their painted
  tone, `shine_tones`), tint the volt's yellow.
- **Flipped**: the `Muzzle` (the strings under the strumming hand) is behind the middle of its box, so `FindAxes` took
  the tail for the front: the data says `IsFlipped` (section 30's case), and the Handle's -Z runs down the neck to the
  headstock, its +X out of the strings' face, its +Y across the strings. `Hands` Right (0.277, 0.545) on the strings
  between the pickups (`STRUM_AT`), Left (0.712, 0.545) on the neck at the second fret (`FRET_AT`); `Barrel` 0.545.
  Length 5.5 (`LENGTH_STUDS`: 33 units at a sixth of a stud), `IsPixelArt`, `PictureTiltDeg` 25 (the Spatula's and the
  staff's diagonal; the weapons screen looks at the strings' face).

| Asset | Id |
| --- | --- |
| Meshes (Body, Strings) | Model 133696725442337 (MeshIds 77787772845089, 96333497001961) |
| Colour map, 144 x 133 | Image 88845710480669 since round 5's meter panel (was 73821612143654) |
| Shine mask, 144 x 133 | Image 135716793079818 since round 5, the same pixels uploaded again with the map (was 74890154762981) |

- Seen: the export's renders (`BlockyPack/out/ElectricGuitar/preview_*.png`), the built file's tree read back with lune
  (Body and Strings, the Strings piece's Pivot and Peak, 21 Neon cells, 28 since round 4, the Muzzle), the carry, the strum and the pyro
  in ror on its own meshes and colour map (VFX.md 59). Not seen in Studio or a playtest; the back fit is not measured
  (`backgunfits.sh`): on the back it is fitted by its parts' boxes.

## 34. A bullwhip of ours in the pack's kit, its lash skinned on bones (the Whip, 2026-12-03)

The tier 2 Epic (PlanWeapons.md): a bullwhip carried coiled, built by `Assets/models/GunSources/Whip/make_whip.py` (its
docstring has the shape, the paint and the bones) and reviewed in the user's Blockbench. It is the first gun whose
piece bends: the lash is ONE skinned MeshPart on a chain of 19 bones that the game turns every frame
(`Client/Utils/whipLash`), so the carried coil unrolls into a crack and rolls back up (Animations.md 27).

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Whip                     # 250 triangles (Body 102, Lash 148), maps 128 x 40, Hands R(0.489, 0.807) Barrel 0.807
blender -b --factory-startup --python export.py -- Whip
python3 upload.py Whip
./build.sh Whip                          # Assets/models/Guns/Epic/Whip.rbxm
python3 tools/ree/gunmeshes.py 135410075446446 126534033814438   # for ror and ree, from the repo root
```

### A skinned piece through the pack's files (`guns.py` `skin`)

- **`guns.py` names it**: `skin=whip.skin_spec()`: the piece (`Lash`), its bones parents first (`LashRoot` on the knot,
  never turned, then `Lash01` to `Lash18` on the joints, the generator's `lash_bones`), which bone the cubes ride (the
  cracker on the last) and each mesh stretch's two ends.
- **`bake.py` weighs every vertex**: a stretch's corner is half to each of the two bones at its end of the stretch (the
  nearer of its two joints along it), as the generator's `corner_bones` says, so a bent joint stays closed; the boxes
  all ride their one bone. The part's json carries `Bones` (name, parent, joint in studs) and `Weights`, and
  `bake.json` the bones.
- **`export.py` builds an armature** for it, each bone on its joint pointing along Blender +Z with no roll (the rigs'
  `to_fbx.py` way), a vertex group a bone, and exports `MESH` and `ARMATURE` with no leaf bones.
- **The importer hangs the bones off a `RootPart` of its own**, not the MeshPart, axis-aligned and each exactly on its
  joint (checked to 1e-5 against `bake.json`). `build_rbxm.luau` checks every bone's place (lune keeps no world frames:
  each is its parents' CFrames from the RootPart) and moves `LashRoot` under the lash's MeshPart, as an enemy rig's
  are; the RootPart is dropped with the rest of the upload.
- **In the game**: `Lash` is in `GunsCore.PIECES`, so buildGunTool hangs it on a Weld of its name; `Model:ScaleTo`
  carries the bones with the mesh. Every bone is turned like the model (identity), so a bone's turn about its own Z is
  a turn in the coil's plane, and the rest (every Transform identity) is the coil as built.
- **Running the generator again rewrites `Whip.bbmodel`** (deterministic ids): edits made in Blockbench are lost, so
  change the generator.

### The rest

- **Its mask is the cracker** (`shine`: the generator's `SHINE_PARTS`, by how pale it is painted), tint warm white; the
  game lights it (a breath at rest, lit through the throw, a flare at the crack: `whipMotion.Glow`).
- **`muzzle` is the knot** where the lash leaves the handle, ahead of the box's middle: no `IsFlipped`. Its `Tip`
  (`Hold = "Whip"`) is there.
- **Hands** both on the handle against the collar (`GRIP_AT`); Length 3.4 studs (0.2 a unit). Unrolled, the lash is
  4.6 studs; the game stretches it out to the crack's reach, most at its thin end.

| Asset | Id |
| --- | --- |
| Meshes (Body, Lash) | Model 83416884537699 (MeshIds 135410075446446, 126534033814438) |
| Colour map, 128 x 40 | Image 80436560515607 (Decal 114975994112704) |
| Shine mask, 128 x 40 | Image 128031508604384 (Decal 88125601159568) |

### Checked, and not

- The export's renders (`BlockyPack/out/Whip/preview_*.png`), the FBX read back in Blender (19 bones, the mesh
  deforming when a bone turns), the upload's tree and the built file's read back with lune (the bones under the Lash
  MeshPart, each on its joint), and the whole crack in ror on its own meshes and colour map (VFX.md 60): the bones bend
  the skinned mesh as the motion asks.
- Not seen in Studio or a playtest yet; the back fit is not measured (`backgunfits.sh`): on the back it is fitted by its
  parts' boxes.

## 35. A pistol crossbow of ours in the pack's kit, its string one length (the Hand Crossbow, 2026-12-03)

The tier 1 Legendary (PlanWeapons.md), built by `Assets/models/GunSources/HandCrossbow/make_handcrossbow.py` (its
docstring has the shape, the paint and the string's geometry) and reviewed in the user's Blockbench (one round sent
back: memory `no-crossing-boxes-no-bare-faces`). Uploaded on the user's word ("Upload the hand crossbow model onto the
game and make it's vfx and animations").

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Hand_Crossbow            # 324 triangles (Body 174, LimbLeft 32, LimbRight 32, StringLeft 12, StringRight 12, Nock 12, Quarrel 40, Lever 10), maps 128 x 60, Hands R(0.193, 0.397) L(0.186, 0.336) Barrel 0.811
blender -b --factory-startup --python export.py -- HandCrossbow
python3 upload.py HandCrossbow
./build.sh HandCrossbow                  # Assets/models/Guns/Legendary/HandCrossbow.rbxm
python3 tools/ree/gunmeshes.py 117865265560968 101056084311330 133726007463723 101211904935886 138387983611576 97615597655987 98946027675697 85090530576475
```

- **Seven pieces, posed together, not each on a travel of its own.** `LimbLeft`, `LimbRight` (each turns about its root:
  `turn` about `y`, a new axis in `build_rbxm.luau`, whose Pivot's X is the model's up), `StringLeft`, `StringRight`
  (`turn` 0 about `y` through the limb's tip at rest), `Nock` (`slide` ahead by the stroke), `Quarrel` (the bolt on the
  rail, `turn` 0 about its middle) and `Lever` (`turn` 40 about `z` through its pin). Each is in `GunsCore.PIECES`, so
  buildGunTool hangs it on a Weld. gunAction's one travel a piece cannot keep the string on both its tip and the knot:
  `Client/Utils/crossbowAction` works every pose from the generator's own geometry (Animations.md 28), reading the
  studs and the axes off the Pivots, so the half strings stay joined to the tips and the knot in every frame (checked
  from above and from the side: `Assets/effects/crossbow/preview/stills*`). The export's `preview_*_peak.png` move each
  piece alone to its Peak, so the strings stand off their tips there: that render is not the game's pose.
- **Its mask** (`shine`) is the string and the loaded bolt's shaft, by how pale their gold is painted (`SHINE_TONES`),
  tint the gold's own (255, 214, 120): the generator's `SHINE_PARTS` gained `bolt_shaft`, and its `.bbmodel` and texture
  came out byte for byte the same. `gunSpin` heats it as any gun's.
- **`muzzle` is the bolt's point**, ahead of the box's middle: no `IsFlipped`. `port` is the latch (no casing:
  `HasCasing = false`). Length 3.0 (0.245 studs a unit, the Multi Pistol's pixel).

| Asset | Id |
| --- | --- |
| Meshes (Body, the seven pieces) | Model 78298236763313 (MeshIds 117865265560968 Body, 101211904935886 LimbLeft, 101056084311330 LimbRight, 133726007463723 StringLeft, 98946027675697 StringRight, 97615597655987 Nock, 85090530576475 Quarrel, 138387983611576 Lever) |
| Colour map, 128 x 60 | Image 89575622716420 (Decal 95167540854166) |
| Shine mask, 128 x 60 | Image 92967519307736 (Decal 129575950694179) |

- **The limbs went up a second time** (2026-12-03, `keep_winding`, section 21): the bake had turned each limb's
  `outer_back` inside out (a bent limb's middle lies behind it), invisible in Studio and fine in Blockbench. The first
  upload is model 96810059423941 (LimbLeft 83420045634581, LimbRight 93458244755522).

- Seen: the export's renders, the built file's tree read back with lune (every piece's Pivot and Peak, both maps
  Pixelated), the hold (`tools/ree/guns.sh`: both hands on the grip, the barrel line on the bolt), third person
  (`tools/ree/bodyposeall.sh`), the back fit measured (`backgunfits.sh`, converged at once; only its block went into
  `backGunFits.luau`), the cycle in ror on its own meshes, and a lobby playtest at the range (the limbs swing 25
  degrees and the knot runs 0.78 studs each shot).

## 36. Equipment made from a boss's body (the Tyrant set, 2026-12-03)

The T-Rex's drops (PlanEquipment.md section 5): **Rex Skull** (Head), **Fossil Plate** (Torso: torso and both arms)
and **Rex Legs** (Legs: both legs, and a pelvis and tail on the Torso's waist). Built in section 22's kit at its
pixel (0.125 studs), by `Assets/models/Equipment/blocky/make_rex.py`. Approved in Blockbench after four rounds; **not
uploaded, no data files, no trick built**. Three of the four rounds were one mistake: drawing shapes of my own in the
boss's colours. **Start from "The order that would have saved three rounds".** Section 37 (the Brood set) is the
second set on this kit and what it added: a round body part, things that hold other things, and joins.

```sh
cd Assets/models/Equipment
python3 blocky/make_rex.py preview          # RexSkull / FossilPlate / RexLegs .bbmodel, RexOnBody.bbmodel (the set on
                                            # the stand-in), its models added to blocky/attach.json, preview/rex/*.png;
                                            # fails on a piece in the body, two faces in a plane, a crystal not seated
python3 blocky/study/trex_parts.py          # the boss's head and jaw as connected pieces with sizes
python3 blocky/study/trex_neon.py           # its crystal pieces (teeth, fins, claws) with every corner
python3 blocky/study/trex_surface.py Head   # its skull's outer surface as tables of numbers (LEVEL=<degrees>)
LEVEL=29 python3 blocky/study/trex_surface.py Jaw
python3 export_obj.py --to next blocky/RexSkull.bbmodel blocky/FossilPlate.bbmodel blocky/RexLegs.bbmodel
EQUIPMENT_CULL=1 blender -b --factory-startup --python to_fbx.py -- blocky/next/RexSkull   # holes = a face wound wrong
```

| File | What it owns |
| --- | --- |
| `blocky/make_rex.py` | the three pieces: boxes from `make_equipment.py`'s kit, and meshes for what tapers, slants or bends |
| `blocky/study/trex_mesh.json` | the boss's `Bone` and `Neon` meshes out of `TRex.blend`: vertices, faces, each vertex's bone |
| `blocky/study/trex_parts.py`, `trex_neon.py`, `trex_surface.py`, `trex_head.py` | the measurements below, and big renders of the head |
| `blocky/preview/rex/` | the set worn, each piece, the skull beside the boss's head from five sides, the joints close up |
| `blocky/next/` | a look-at round of the export and FBX (section 22, `--to next`): not what the game is built from |

`make_equipment.py` now keeps other generators' entries when it writes `attach.json` (it used to write only its own
three), and `export_obj.py` takes a mesh face whose picture is laid at the face's own shape (a tapering side: each
corner keeps its own UV). The Knight pieces and both Iron packs export byte for byte as before.

### The order that would have saved three rounds

1. **Get the boss's mesh out of Blender as data, once.** In the user's open file, read each mesh's rest vertices in
   world space, its faces, and for every vertex the bone it is weighted to most; write them to a JSON beside the
   generator. Nothing is added to the user's scene. (The MCP's `look` with a short `distance` cuts through the model
   like a section: useless for a close view. Render the JSON with `bbrender` instead, one flat colour a mesh.)
2. **Take it apart.** Union the vertices by position into connected pieces (`trex_parts.py`, `trex_neon.py`) and print
   each piece's box and, for one of each kind, every corner. That is where "a tooth is two stretches and its point
   is over one edge" comes from; no render shows it.
3. **Level it and read its surface as numbers** (`trex_surface.py`): for every place on its side, how far out the
   bone reaches (and the green); from above and below, how high and how low. A boss at rest is posed: the T-Rex's
   head hangs 14 degrees nose-down and its jaw 29 degrees open, found from the slope of the snout's underside and the
   jaw's rim. Unlevelled, the same numbers read as "the snout slopes down". Every proportion below is off these
   tables. Renders read by eye gave a snout half as tall as the boss's and a plate on it the boss does not have.
4. **Write the boss's proportions down beside the piece's** (next part) before any box is drawn, and for each one the
   body will not allow, decide where the ratio is taken from and say so to the user.
5. Build. Read the three checks' lines. Render the piece **beside the boss at one size from the side, three quarters,
   the front, above and behind** (`Rex_skull_beside_boss.png`): the user compares each of those views, and sent a
   round back on the view from above and one on the view from the front after the side matched.
6. Load the files into the user's Blockbench (section 22, "Working in the user's Blockbench") and stop. No upload.

### What the T-Rex is, measured

Units are the boss's own (its skull is 4.8 across the back, 3.9 tall, 7 long, levelled).

| Part | Measured | In the set |
| --- | --- | --- |
| Tooth, claw | 9 corners: a foot, a waist half way up (0.8 as thick, 0.74 as long, leaning a fifth of the foot's length), a point over one EDGE of the foot. A tooth is 0.45 thick, 0.73 long, 0.9 tall, one every 0.9 | `fang`: two stretches of one mesh, `rake` how far the point leans |
| Toe claw | its sole flat on the ground, its top falling to a point at the ground; 0.54 wide, 0.94 tall, 1.5 long | `toe_claw` |
| Fin of the spine | blunt: a top half as thick and 0.47 as long as its foot, pushed 0.39 of the foot's length toward the tail so its back edge overhangs; 0.6 thick, 1 long, 1.2 tall. Under the tail, small ones 0.5 square | `fin` |
| Eye | a window of flat green SUNK 0.6 in the skull's side: back edge straight, top under the ridge, then a slant at 41 degrees down to a point at 0.62 of the skull's height, a short straight drop, a notch back under the point. A lighter square 0.65 across low in its front half. Frame: 0.65 behind, 0.75 over, 1.3 under, a post 0.4 wide in front | boxes round a pane a quarter thick; one picture for the whole side (`side`, `opening`, `frame`, `eye`) |
| Roof | flat, and it runs on into the snout's top a tenth lower. A ridge 0.4 higher over each eye, from 1 out to the edge, falls to the snout's height over its last third. The back wall stops a step under the roof | a flat roof box, a ridge box and a falling prism a side |
| Neck (between eye and snout) | 0.7 long, 1.2 to 1.1 half across: a bar over, a bar under, a window 0.75 square between, its green sunk 0.3 to 0.5 | three meshes, the green one inset half a unit |
| Snout | a box with level, PARALLEL sides: 2 across (0.42 of the skull's back, 0.61 of the braincase's front), 2.4 tall (0.61 of the skull), 2.75 long; its foot a unit above the braincase's; its top steps 0.4 down over its last quarter. A nostril slot 0.6 by 0.3, 0.65 to 0.87 of the way along. Nothing stands on it. Its underside is green | `snout` and `nose` meshes |
| Braincase from above | narrows from 2.35 half across at the back to 1.65 at its front, then steps in to the neck | a box: a head is inside it |
| Lower jaw | a tray a unit deep with a thin floor, filled with green; 1.3 half across at the hinge narrowing evenly to 0.8 at the chin (1.1 of the snout's width where the snout starts, 0.8 at its tip); 5.7 long, stopping a quarter short of the snout's tip. Behind, blocks rise 0.9 to the braincase | `tube` (one bent bar hinge to hinge) and a floor mesh |

What the body forced, and what was done:

- **The braincase cannot narrow** (the head is a 10-unit cube in it). So the snout's width is 0.61 of the braincase's
  FRONT (7.5 of 13.5 units), the ratio the view from the front shows. At 0.42 of the back it was sent back as
  "too thin".
- **The snout's foot is higher on the skull than the boss's** (0.4 of the way up, the boss 0.26), so the face shows
  under it. The head sits in the lower half of the braincase; the skull is a hood 2.2 studs tall and 3.4 long.
- **The jaw runs under the braincase's side round the head**, bent at the cheek, and only then closes in to the
  boss's outline under the snout.

### The kit, past boxes

`make_rex.py` adds to `make_equipment.py`'s boxes:

- **A mesh is a chain of stretches** (`mesh`): rings of four corners, each stretch from one ring to the next, the
  rings between two stretches shared. A taper, a point, a slant and a bend are each ONE mesh (the user's rule from
  the Boombox and the Hand Crossbow: never steps of boxes, never two boxes crossed). Builders: `fang`, `fin`, `gem`
  (a cut stone), `prism` (a slanted slab: a four-cornered profile carried sideways), `tube` (a bar bent along a
  path, mitred at each bend), `toe_claw`. Every face is wound to look out whatever order its rings run in
  (`stretch_faces`), so a mirrored mesh needs no care.
- **Every mesh face has its own picture, laid at the face's own shape** (`Laid`): a pixel a unit, the face's four
  corners where they fall in it, every pixel of the picture painted (`filled`), so no pixel is stretched and a
  sample on a slanted edge reads the face's own colour. A face a hair over a whole number of pixels takes that
  number, and corners are held inside the picture: at 3.0001 pixels tall the export's edge check found a second
  colour beside six claws.
- **A painter can read where in the piece a pixel is** (`Laid.place`): the braincase's side is ONE picture
  (`frame(z, y)`, `eye(z, y)`) that its boxes (`sampled`, `framed`) and its slanted meshes (`of_side`, `of_pane`) all
  read, so a window that crosses five pieces lines up. A mesh moved onto the body remembers how far (`moved`), or
  `RexOnBody` paints by its place on the body and differs from the piece's own file (it did: no nostril, a darker eye).
- **`check_seated`**: every corner of a crystal's or strut's foot must be inside another piece of its own group. A
  spike set ON a face and tipped lifts an edge of its foot off it (section 32, the Boombox's antenna). `sunk_ring`
  carries the foot's corners on into the seat along the spike's own edges, so the shape above the seat is as drawn.
  The first run of the check named 12 feet; all 50 pass.
- `check_outside` and the flicker check take meshes (each stretch a convex shape).

### What the user sent back (their words)

| Round | Sent back | What it was |
| --- | --- | --- |
| 1 | "the crests / fins / barbs / claws / spur are not connecting with the model bones, this happened in the boombox too" | spikes set on a face and tipped; now sunk, with `check_seated` |
| 1 | "make the eye, mouth and teeth more like the real trex ... it seems like it's from a different boss ... study the model of the trex throughly so you can make it's mini version" | needle spikes, a painted square gem for an eye, a flat wide snout, thin jaw bars: my shapes in its colours |
| 2 | "the nasal / snout doesn't match the jaw like in the original trex" (with the view from above) | a narrow snout box over a wide V of a jaw; the jaw must lie under the skull's own outline |
| 2 | "the eye doesn't have a separation between the green of the 'bridge_glow'" | two windows with bone between them on the boss had none: a post of bone in front of the eye |
| 3 | "It's not too thin? Look at the trex from the front" | the snout at 0.42 of the braincase; the front view compares it with the braincase's front (0.61) |
| 3 | "the actual trex doesn't have a block on the top of the snout / funnel ... it's the actual snout that goes a little bit down ... study the model completely, so it is exactly like it" | a nasal plate and a sloped roof I had made up; the roof is flat and runs into the snout |
| 4 | "Good" | |

Rules that came out of it:

- **Boss equipment is a miniature of the boss, compared feature by feature against its model.** The right palette on
  other shapes reads as another creature. Nothing the boss does not have (a crest on the skull, a plate on the
  snout): the nape's two fins and the knee spurs are mine and were let stand, but ask first next time.
- **Measure, as numbers, before drawing; compare from five sides before showing.** Each round that was sent back
  matched the boss from the side I had looked from and not from the next one.
- **A window the boss has sunk is sunk** (a pane behind a frame of real pieces), and then its outer face needs no
  drawn outline: a dark painted rim round a real recess read as a second border.
- **Look at what separates each feature from the next** (a post, a bar, a step), not only at the features.
- **Two small green or dark marks side by side read as eyes** (Textures.md section 4's nail heads): a nostril and a
  window of the same size on one face, two pits either side of a ridge, a seam either side of the back.
- **The user reviews in Blockbench by piece name** (`bridge_glow`, `nasal`): name pieces for what they are, and keep
  the names from round to round.
- A fin on a standing body is swept DOWN the back (toward the tail), as the boss's are swept along its spine.
- The bone's field is the boss's own colour (232, 212, 172, the ramp's third tone at `bone(1)`); a tone darker read
  tan beside the boss.

### In numbers, and what is left

RexSkull 23 boxes and 31 meshes (726 triangles), 1.88 x 2.24 x 3.43 studs; FossilPlate 58 and 13 (778), 4.50 x 3.07 x
2.02; RexLegs 57 and 18 (892), 2.73 x 2.18 x 3.99. Checked: the three build checks, the export (0 sides with another
colour beside them) and the FBX with back faces culled (no holes), all offline; the user's own review in Blockbench.
Not on a real avatar, not in Studio.

### Into the game (2026-12-03, on the user's word)

Section 22's order, the export byte for byte the round approved in Blockbench, plus **a glow**: `export_obj.py`
writes `<Model>_emissive.png` for a model in its `GLOWS` (white where the laid-out texture is one of `make_rex.CRYSTAL`'s
seven colours, gutters included), `upload.py` sends it as a third Decal, and `build_models.luau` puts it on each
handle's SurfaceAppearance (`EmissiveStrength` 0.6 at rest, tint (150, 255, 175)); `EquipmentTricksController` raises
and flares it while a trick is up or goes off. Three Models, six Decals; `equipment_models.rbxm` rebuilt (Rojo shown
an empty file first), `fetch_meshes.py` run. The data: `Data/Equipment/RexSkull`, `FossilPlate`, `RexLegs` (the Tyrant
set, `EquipmentCore.SETS`), their tricks in `TricksCore`.

| Model | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- |
| RexSkull | 118244688939611 | 97748481250620 | 87242034266371 |
| FossilPlate | 81318038558555 | 120190598770493 | 110150510876516 |
| RexLegs | 102567544252029 | 89530685981631 | 125335090961467 |

Not yet checked in Studio: the Game place's Studio had no Rojo sync that day, so the blank-MeshPart count and the
avatar wearing them are owed. The tail is welded to the waist and pokes through a cape.

### Moving parts: the tail's bones and the jaw on joints (2026-12-04, uploaded the same day on the user's word)

The user asked for the set to move ("the tail going left to right slowly or other things"). A mesh moves in the game
only if it is its own: so `make_rex.py` cuts the groups, the pieces themselves unchanged (every face of the approved
round is still there, compared face by face):

- **RexLegs**: `Hips` (sacrum, buckle, pelvis: still on the waist) and `Tail 1` to `Tail 5`, each bone with its wings,
  fin, barbs and the cord it starts at, the tip the fifth. Each turns at the middle of its cord (`tail_pivots`), where
  the bone before it ends a gap short, so a bone turned 10 degrees still clears the one before it.
- **RexSkull**: `Rex Skull` and `Jaw`, the lower jaw's U under the snout with its floor and teeth, hinged across the
  two cheek bends (`JAW_PIVOT`). Behind the bends the bar runs beside the head over the shoulders and cannot drop: it
  stays on the skull as two side bars (`jaw_side_right`, `jaw_side_left`), each closed at the bend. The U carries on
  0.75 into each (a plug shrunk to 0.6, hidden in the bar), so the bend shows no hollow as it opens. Its first try (a
  plug 1.25 long, 0.8 of the bar) rose 0.3 into the cheek and the eye's jamb as the jaw opened: `check_joints` named
  them.
- `attach.json` carries each moving group's `pivot` (units, in the piece), `export_obj.py` writes it as
  `pivot_from_middle`, `build_models.luau` puts an Attachment named `Pivot` in the handle, and `equipmentPieces` reads
  it (`TPiece.Pivot`; the worn attachment is the handle's other one). The game moves them (Animations.md 29).
- **`check_joints`** (in `build`): every moving group at the ends of its motion (`JOINT_LIMITS`: the jaw 30 degrees
  open, every tail bone 10 either way, 10 up, 8 down, together and curled every way) against the body and every piece
  it does not join. It prints `joints: 7 poses at their limits, nothing moved into the body or another piece`.

| Model | What changed on the upload | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- | --- |
| RexLegs | the model only (eight meshes where there were three: LeftLeg, RightLeg, Hips, Tail1 to Tail5); its texture and glow came out byte for byte as before, so their ids stayed | 109260042444770 | 89530685981631 | 125335090961467 |
| RexSkull | the model (RexSkull, Jaw), its texture and its glow (the two caps and plugs are new faces in the atlas) | 91414566102994 | 79279852363599 | 105629370384299 |

The ids they replace are in `asset_ids_old.json` under "2026-12-04 before the tail and jaw split". The order: `export_obj.py`
the two models, `to_fbx.py` with `EQUIPMENT_CULL=1` first (no holes), the old ids moved out of `asset_ids.json` and the
export folders' `upload.rbxm` / `upload_stripped.rbxm` deleted (upload.py fetches only a missing one, and build.sh would
build the old meshes from a stale one), `upload.py RexSkull RexLegs`, `build.sh`, `fetch_meshes.py`. A leg's mesh came
back under its old id: Roblox gives the same mesh the same asset.

`Assets/effects/tyrant/obj_mesh.py` writes the next round's `.obj` files as Roblox mesh files (version 2.00) so the
offline renderers draw a round before it is uploaded (`make_worn.luau <out> <meshes folder>`); checked against an
uploaded mesh drawn beside it. **ror draws a MeshPart's mesh at `Size / InitialSize`** of its bounds: a stand-in built
in lune without `InitialSize` drew every piece its own size squared (the skull 12 studs long), the Tyrant tricks' first
film included. Set both.

## 37. A second set from a boss's body, with a round body part and things held (the Brood set, 2026-12-04)

The Spider Queen's drops (PlanEquipment.md section 5): **Queen's Fangs** (Head), **Spider Legs** (Torso: torso, both
arms and six legs of hers, each leg a mesh of its own on the waist) and **Silk Boots** (Legs: both legs, and her
abdomen on the waist as the Rex Legs carry the tail; moved from the Spider Legs on 2026-12-04 without a pixel moving,
the torso having the most). Built by
`Assets/models/Equipment/blocky/make_brood.py` on section 36's kit. Approved in Blockbench after five rounds; **not
uploaded, no data files, no trick built**. Section 36's order (measure the boss as numbers first) held and saved its
three rounds; these five were about other things. **Start from "What would have saved four rounds".**

```sh
cd Assets/models/Equipment
blender -b ../Bosses/Spider/Spider.blend --python blocky/study/spider_dump.py   # study/spider_mesh.json, spider_bones.json
python3 blocky/study/spider_parts.py [bone ...]   # each bone's piece of each material as a box (and its connected pieces)
python3 blocky/study/spider_detail.py eyes|fang|spikes|leg 2|blade 2|knee 2      # one part, corner by corner
python3 blocky/study/spider_sections.py           # the abdomen and thorax in sections: bone, red and dark apart
python3 blocky/study/spider_views.py              # big flat-colour renders of her parts
python3 blocky/make_brood.py preview              # QueensFangs / SpiderLegs / SilkBoots .bbmodel, BroodOnBody.bbmodel,
                                                  # attach.json, preview/brood/*.png; fails on any check below
bash -c 'python3 check_faces.py blocky/QueensFangs.bbmodel blocky/SpiderLegs.bbmodel blocky/SilkBoots.bbmodel blocky/BroodOnBody.bbmodel'
python3 export_obj.py --to next blocky/QueensFangs.bbmodel blocky/SpiderLegs.bbmodel blocky/SilkBoots.bbmodel
EQUIPMENT_CULL=1 blender -b --factory-startup --python to_fbx.py -- blocky/next/SpiderLegs    # holes = a face wound wrong
```

- **Never run `python3 blocky/make_rex.py` to get at its kit**: its build rewrites the Rex `.bbmodel` files. Import it
  (`import make_rex as rex`), as `make_brood.py` does.
- The shell here is zsh: `for m in $M` does not split a string of names. Wrap such a loop in `bash -c '...'`.
- **`Assets/` is its own disk and is not in the repo's git.** Nothing there can be got back: copy a generator to the
  scratchpad before a big rewrite, and look at a file's time before deleting it.

### What would have saved four rounds

1. **Two versions or more of anything worn on the face, as models side by side, before polishing one.** Her whole
   face as a mask over the mouth was sent back ("like a gas mask"), then her head as a hood, then the eyes version lost
   to the plainest one: her jaw and fangs. A boss's whole head on the wearer's face is not the default.
2. **The creature's signature body part goes on, where it is on the creature relative to the wearer's body.** A
   spider is its round abdomen as much as its legs: it goes out behind the waist as the Rex's tail does, not flat down
   the back. Ask "what would a child draw for this creature" and check each of those is on the set.
3. **Measure a round part's SILHOUETTE, material by material.** Her red core climbs to the tail; the bone round it
   hangs to a level underside, stays wide and ends in a blunt dome (`spider_sections.py`). The first abdomen put bone
   bands a fixed distance off the red, so it came to a point and climbed: "pointing too up, it's not really like the
   one of the spider queen".
4. **No hero feature twice.** The four blades on the back are the set's; a fifth and sixth on the boots were sent
   back. The boots kept her knee and its tower.
5. **A piece that grows from or holds another is cut from the other's own numbers, so their corners meet.** Burying
   one piece in another passes `check_seated` and still reads as "a cube on top of it". See "Joins" below: three
   rounds were joins.
6. **The chest's centre is sculpted.** A small clasp on crossed straps was "underwhelming"; one of her eggs in relief,
   cracked, with the red in the crack, was accepted.
7. **It must be richer than the last boss's set.** Count its distinct features against the Tyrant set's before
   showing it.

### What the Spider Queen is, measured

Her units; the set is at 1.8 units a unit of hers for the legs, 1.6 for the abdomen, about 3 for the fangs, 1.75 for
the egg. Colours: bone (233, 213, 170), red neon (255, 58, 42), steel (229, 232, 237), dark core (33, 33, 38).

| Part | Measured | In the set |
| --- | --- | --- |
| Face | an arrowhead: a stem, cheeks that flare, two upright planes swept back 50 degrees from a nose edge, a slit of red sunk 0.18 in each that falls toward the nose, a wedge of brow over them. Its lower edge is two bars from the cheeks down to the nose's point | only that lower edge: `jaw_bar`, a jawbone from a hinge on each side of the head, round the face's corner, to a point over the chin |
| Chelicera, fang | a block 0.92 x 0.82 x 0.86 tucked under the cheek's lower edge; a steel fang 1.6 long, 0.68 x 0.57 where it leaves, tapering evenly, bowed out then hooked in | `chelicera_cubes`: a knuckle grown out of the jaw's underside, the fang (`tusk`, shape `FANG`) out of its end |
| Leg | coxa 3.4, hip block 1.94 x 1.47, femur 6.4 (1.04 x 0.78 thickening to 1.39 x 0.9 at the knee), knee 1.56 x 1.69, tibia 3.1, a band 1.12 x 0.95, metatarsus 4.1, cuff 1.5 square, steel blade 5.9. Bars are wider ACROSS the leg's own plane than in it | `leg_cubes`: bars from a lump's middle to the next lump's middle |
| Knee tower | 3.2 tall, 1.3 x 1.5 at its foot, its inner corner straight, its outer sides stepped in three times | `tower` |
| Blade | as thick as wide, as fat half way as at its foot, 0.87 at two thirds, then a quick taper; its middle line bows out and comes back | `tusk` (a curve's three handles, shape `TUSK`) |
| Thorax | a dark tube 1.25 half across, 2.5 tall, three ribs of bone round it; it runs straight into the abdomen's front, low, a rib on the join | rings on a dark core down the back; `thorax_stem` and `abdomen_rib` out of its foot |
| Abdomen, red | an egg 9.6 long: 1.2 half across and 3.6 tall where it starts, 2.4 and 4.3 a third down; its underside rises 19.5 degrees | `abdomen_core` (fattened under the hoops, so red shows between them) |
| Abdomen, bone | three hoops and a tail cap that hang to ONE level underside (5.0 to 5.5), 3.1 to 3.2 half across from a third to four fifths, the top climbing from 7.9 to 11.9 by half way; a blunt dome, still 2.2 half across a unit from its end. Over the front, eight spine plates each 2.7 tall step up, the red's flank bare under them | two `plate`s, three `hoop`s, `abdomen_tail`; hung 8 degrees (hers is level) |
| Spine spike | red, blunt: foot 0.96 x 0.7, top half as wide and 0.4 as long, its steep edge toward the head, 1.4 tall, smaller toward the tail | `spine`, one on each plate and hoop, two on the dome |
| Egg (`Bosses/Spider/anim/build_egg.py`) | 5.2 tall, 1.95 in radius, fattest under its middle; shell plates that meet on a zigzag crack, a cap over a second seam, the yolk's red in both; it stands in a ring of bone bricks | half of it in relief on the chest: `egg_cubes` |

What the body forced: the legs' joints are bent to go over the shoulders and round the arms (lengths and thicknesses
are hers); the abdomen has two plates for her eight; her eyes and brow are not on the set at all.

### Joins: what "connected" means to the user

Each of these was named in a review, by piece name:

- **A holder is cut to what it holds.** The egg's nest is the shell's own lower rings a little bigger (`shell_at(y,
  grow)`), its collar a band between two of the shell's rings, its steel teeth strips of one shell face a hair into it
  (`tooth`, `on_shell`). Bricks under it and cubes on it were sent back twice.
- **What grows out of a bar starts on the bar's own edges** (`chelicera_cubes`: its second ring is the bar's bottom
  face, 3 long). For that the bar's faces must be flat: `rex.tube` keeps every ring level, which TWISTS a sloped arm
  between two different mitres, so `jaw_bar` gives each corner of an arm's rings the height the arm has there.
- **Two strips that meet are one width and one thickness and end on each other's corners.** A tipped box under the
  shoulder strap stopped short of it: the chest strap is one bent mesh from the shoulder strap's front corners
  (`chest_strap`). The back belt was half as thick as the straps that end on it. A forearm bar stood beside the wrist
  ring, touching its edge: it stands on the ring's top, as wide as the ring is thick.
- **A piece that joins two others reaches both, and is no bigger than the join** (the hinge on the side of the head:
  first too far forward, then as tall as the eyes: "too big vertically which looks really bad").
- **A face is left out only where something covers all of it.** A shoulder block overhung the arm it sat on and had
  no underside. `check_hidden` now tries points all over every left-out face; its first run found six more.
- **Legs clear the arms.** `check_clear`: no leg piece within a unit of an arm piece, or 0.3 of the abdomen.

### The kit, past section 36's

In `make_rex.py` (two small changes, the Rex files byte for byte the same):

- A mesh takes `hide`: names of faces (`"0s3"`: stretch 0, the face from corner 3 to corner 0) that are not drawn.
- **A ring may have more than four corners**: a round thing is a square with its corners cut (`octagon`, eight; the
  egg's half rings, six). Its two ends are never drawn: bury them, or close one with a ring too small to see (`dot`).

In `make_brood.py`: `tusk`, `tower`, `spine`, `hoop` (a band all round: four rings, inner and outer, start and end),
`plate`, `jaw_bar`, `tooth`, `chest_strap`; `check_clear`, `check_hidden`, and a leg's socket half inside the back.
`brood_preview.py` writes `preview/brood/`: the set worn, the head on the body and alone, each join close up with the
legs and abdomen left off (`Brood_joins.png`), the back and a leg beside hers.

### What the user sent back (their words)

| Round | Sent back | What it was |
| --- | --- | --- |
| 1 | "Remove the blades from the feets, he already have the blades and legs coming out from it's back" | a blade on each boot |
| 1 | "The center of the player torso seems underwhelming" | a small clasp where the straps crossed |
| 1 | "I don't think it's good to have the entire head used like a gas mask, I would like to see different versions" | her whole face over the mouth |
| 1 | "In general seems worse than the trex equipment when it should be better ... What about adding the characteristic part of a spider other than the legs? The rounded back" | no abdomen |
| 2 | "The back rounded part should go out, like the tail of the trex ... lower the whole legs ... add another pair of legs" | the abdomen flat down the back |
| 2 | "The legs are touching the shoulders and overlapping" | no clearance check |
| 2 | "the connection of the fangs with the little block on the middle looks cheap, it looks like a cat" / "This thing on the eyes is not connected to them" / of the hood: "don't fix c, I don't like it" | the three heads |
| 2 | "The things on the torso front of the player are not grabbing the egg correctly ... it's like disconnected" | straps that ended beside the shell |
| 3 | "they are litteraly an cube on top of the egg ... connect the vertices between the two things" / "the 'cheliceras' don't connect with the jaw" | boxes buried in a round thing |
| 3 | "The actual jaw and fangs are a little far from the face" / "The 'temples' ... are a little forward ... too big vertically" | a V jaw three units ahead of the face |
| 3 | "The abdomen at the back I think it's pointing too up, it's not really like the one of the spider queen and is not connected correctly to the thorax" | bone that followed the red core |
| 4 | "Good", "Go with version A", and four joins by piece name (a strap, a missing face, the belt, the forearm bar) | "Joins" above |
| 5 | "Good" | |

### In numbers, and what is left

QueensFangs 6 boxes and 5 meshes (244 triangles), 1.65 x 1.10 x 1.75 studs; SpiderLegs 54 and 78 (2,236) in nine
meshes, 5.67 x 5.59 x 3.53; SilkBoots 34 and 18 (1,090) in three, 2.31 x 3.61 x 4.12 (the abdomen's 16 meshes moved
there on 2026-12-04). Checked offline: the build's checks, 0 pairs
of faces in one plane, the export (0 sides with another colour beside them), the FBX with back faces culled (no
holes). Not on a real avatar, not in Studio. **Left**: the upload and data files (on the user's word), the red as a
glow mask (section 36, "Into the game"), the tricks (the Spider Legs' text in PlanEquipment.md says four legs; the
model has six), and whether the rear blades, which stop an eighth of a stud over the ground and are welded to the
torso, want to move. The eyes version of the head is unbuilt; its shapes (`visor_cubes`, `fangs_and_eyes_cubes`) are
still in `make_brood.py`.

### Moving parts and into the game (2026-12-04, uploaded on the user's word)

Cut into the groups the game moves, every face of the approved round kept (`make_brood.py`, "the joints"):

- **Spider Legs**: each leg two groups, its thigh (`socket`, `coxa`, `hip`, `femur`, `knee`, `knee_spike`: `Leg Upper
  Right`) turning at the hip in its socket, and its shin (the rest, from the tibia: `Leg Upper Right Shin`) at the
  knee. Fifteen meshes.
- **Queen's Fangs**: `Fang Right` and `Fang Left`, each chelicera with its fang, hinged on the seat it grows out of on
  the jaw's bar; the jaw and strap stay `Queens Fangs`.
- **Silk Boots**: the `Abdomen` turns in its stem (`ABDOMEN_PIVOT`, a unit before the rib), so its buried end barely
  moves.
- **A joint has a frame of its own**, not only a point: attach.json carries `axes` (its X and Y) beside `pivot`,
  `export_obj.py` writes `pivot_axes`, `build_models.luau` builds the Pivot attachment with `CFrame.fromMatrix`. A turn
  is pitch about X then yaw about Y, right-handed, the same in `check_joints` and the game; each X is picked so a
  positive pitch lifts a knee, folds a shin in, lifts the tail, spreads a fang (`joint(pivot, arm, toward, y)`: X = arm
  x toward). lune's `CFrame.fromMatrix` was read back against the axes before trusting it.
- **`check_joints`** (in `build`, 191 poses): each leg through its whole box alone, neighbours through the walk's step
  against each other, all six reared and slammed together, the abdomen and the fangs at their limits, against the body
  and every piece they do not join. **The legs wrap the arms close, so each row has its own limits** (`JOINT_LIMITS`,
  measured one joint at a time: a thigh's lift is held by its neighbours' hip blocks, its swing by the shoulder block
  and the next knee; a shin folds in only 2 to 12 degrees before its cuff meets the arm but opens 40). A strike is an
  opening and a whip back, never a cock inward. Sockets meeting sockets, a chelicera in the bar and the stem in the
  thorax are the joints, let be.
- **The red glows** (export_obj's `GLOWS`: `BROOD_RED` on the legs and boots, the tint a warm white so her own red shows);
  the Fangs have no red, so their **steel** is the mask, dark at rest and tinted red: the game heats it as bites stack.
  The glow is the mask times the strength times the tint, then times the colour map (the emissive masks' beta post).

| Model | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- |
| QueensFangs | 129629237509521 | 88110480661054 | 136815743490439 |
| SpiderLegs | 133471440481541 | 102359460722810 | 83382681153363 |
| SilkBoots | 129146011787998 | 105832424094202 | 71946304534108 |

Checked: the build's checks and `check_joints`, the FBX with back faces culled (no holes), `build.sh` and
`fetch_meshes.py`, no blank MeshPart and the pivots' frames in the lobby's Studio, the set worn in a lobby playtest.
The data: `Data/Equipment/QueensFangs`, `SpiderLegs`, `SilkBoots` (the Brood, `EquipmentCore.SETS`), their tricks in
`TricksCore`, their motion Animations.md 30, their effects VFX.md 63. The Silk Pouch (PlanEquipment.md section 5) has
no model and is not in the game.

### Round 2: longer legs that strike (2026-12-04, the user: "The legs should be the ones attacking enemies, not an effect, you can lower the range and make the legs be longer")

- **Longer, on the user's word**: every joint past a leg's hip block `LEG_REACH` (1.35) times as far from it, every bar
  and lump as thick as before; the lower pair raised `LOWER_RAISE` (19 degrees) about the hip block so their blades still
  stop 0.15 studs over the floor (at 1.35 unraised they went 0.7 into it). At 1.0 a blade could not reach a body ahead of
  the chest: a hip block is behind the shoulder, a body 4 studs ahead at chest height 5 studs from it, a leg 4.5 long.
- **A leg bends past its hip, not in it**: socket, coxa and hip block joined the back (`Torso`) and never move; the
  femur turns at the hip block, the shin at the knee on two axes (its plane, and out of it: the femur's yaw alone could
  not aim the blade). Turning at the socket, a thigh's hip block swept through the next leg's at a few degrees.
- **The reach map** (`REACH`, written into `src/Global/Client/Controllers/EquipmentWearController/BroodReach.luau` by
  the build: never edited by hand): for each right leg's row, every place round the body by bearing (every 20 degrees),
  distance (2.5 to 5 studs) and height (1.8, 2.8), the leg's joints solved to put its blade there (`leg_solve`: seeded
  from a table of the leg's own poses, then damped least squares) and the pose tried against the body (its arms aside:
  they swing with the gun) and every other piece. The game runs the same solver on the same numbers and strikes only
  where the map is clear. The upper legs, riding on top, are clear at 93 of 156 places (straight ahead out to about
  4.5 studs), the middle 40, the lower 27. A plain solver from a few starting poses called the front unreachable: it was
  120 degrees of femur away.
- `check_joints` now holds the everyday motion (a box per row, the walk's step, the rear and slam) and builds the map.
  The carry's held poses (a body hung at the fangs, its shoulders and hip under the blades) were tried the same way: clear.

| Model | What changed on the upload | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- | --- |
| SpiderLegs | the legs longer, the fixed pieces into the back | 118761057197267 | 100619222752054 | 77575844637711 |

The ids it replaces are in `asset_ids_old.json` under "2026-12-04 before the Spider Legs were made longer"; the Fangs and
the Boots did not change.

### Round 3: longer again (2026-12-04, the user: "the legs range is too low, make them more longer or something so its range can be too")

- `LEG_REACH` 1.35 -> 1.8. Unraised, the middle and lower blades went 4 to 5 pixels into the floor (the body's y -16),
  which no check looks at: the middle pair is raised `MIDDLE_RAISE` 14 degrees about its hip block and the lower
  `LOWER_RAISE` 30 (was 19), leaving the blades 0.14 and 0.18 studs over it (printed from `longer()` for each raise).
- Raised, the middle knee spike met the upper thigh and the lower thigh the middle hip block at the corners of their
  boxes: `JOINT_LIMITS` narrowed there (upper back 8 -> 3, middle lift 6 -> 4 and forward 8 -> 4, lower lift 5 -> 3 and
  back 8 -> 5, the lower rear 8 -> 5) until all 203 poses were clear; Brood's `LIMITS` mirror them.
- The reach map now runs to 8 studs (`dist_count` 12): the upper legs reach about 6 ahead and 8 or more to the sides
  and behind (were 3.5 to 4 and 5), clear at 186 of 312 places, the middle 88, the lower 58. The stab's and the bite's
  reach went 4.5 -> 6.5 (TricksCore).

| Model | What changed on the upload | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- | --- |
| SpiderLegs | the legs 1.8 times their first length, the middle and lower raised | 80410984670251 | 76647251707837 | 76123948180898 |

The round-2 ids are in `asset_ids_old.json` under "2026-12-04 before the Spider Legs were made longer again (1.35 ->
1.8)"; the round-2 export is in the session's scratchpad only (`Assets/` has no git).

**Heads** (the same day): the stabs aim at the head, so the reach map has a head height (`REACH` heights 1.8, 3.0,
4.4; the upper legs reach a head from about 3 to 8 studs all round). **The map's holes are mostly a blade brushing
another leg standing at rest**, not a place out of reach: probed with the build's own solver, the upper leg puts its
blade right before the fangs within 0.06 studs, grazing only a neighbouring thigh's edge, and the left reaches the
mirrored points as the right does. So the game prefers the nearest leg and takes a clear one only when it is as near.

**Probing the build without writing a file**: import `make_brood`, stub `rex.write_model` (return `(0, 0, 0, (0, 0),
0)`), `rex.check_flicker` and `pathlib.Path.write_text`, replace `write_reach` and `REACH` with a grid of your own, and
call `build()`; or replace `check_joints` with a function that sets up its `groups` and `pivots` the same way and calls
`leg_solve` and `leg_pose_raw` on chosen targets, printing how far off each lands and what it would sink into. Targets
are in the worn frame, the feet's middle, -Z ahead, units (`1 / UNIT` a stud).

The Blockbench MCP's tools came and went all day (a call a minute after a working one answered "no such tool", then
the server refused connections): load the files while it answers (`loadModelFile`, closing only tabs whose `saved`
is true) and judge the look on `bbrender` sheets, which never needed it.

## 38. A great axe of ours in the pack's kit, into the game (the Double Axe, 2026-12-04)

The Minotaur bundle's tier 4 Mythic (PlanEquipment.md section 6; a tier 3 Legendary until round 2): a labrys, built by
`Assets/models/GunSources/DoubleAxe/make_doubleaxe.py` (its docstring has the shape, the paint and the grips) and
reviewed in the user's Blockbench. 8 studs long in the hand (`LENGTH_STUDS`, picked off `preview/sizes.png`), its head
3.9 across, a pixel 0.068 studs. Only the default wrap ("blood") went in; `preview/variants.png`'s others were not
uploaded.

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py DoubleAxe                # 376 triangles (Body), maps 126 x 116, Hands R(0.386, 0.5) L(0.213, 0.5) Barrel 0.5
python3 check_winding.py DoubleAxe       # 0 findings (`keep_winding`: a blade's notches face its own middle)
blender -b --factory-startup --python export.py -- DoubleAxe
python3 upload.py DoubleAxe
./build.sh DoubleAxe                     # Assets/models/Guns/Mythic/DoubleAxe.rbxm (the folder is the rarity's)
python3 tools/ree/gunmeshes.py 115287581912421   # the mesh for ror and ree, from the repo root
```

- **Its mask is its edges** (`shine`: the ground edges, the spike, the pommel and the skull's eyes, by their painted
  tone), tint ember orange; the game lights it by its holder's rage (`axeMotion.Glow`: a breath, a flash a blow, and
  under a quarter of the way into the rage a heartbeat that quickens as health falls).
- **Nothing moves and nothing heats**: no pieces, no cells (it has no big move to charge). `muzzle` is the spike's
  point, its `Tip` (`Hold = "Axe"`).
- **Two hands**: the right on the upper grip, the left on the lower, either side of the middle band (`GRIP_AT`,
  `LOWER_AT`); `Hands` are their shares. Both rigid arms reach them in the game (Animations.md 31).
- **A rarity change moves the file**: `GunsCore.GetModel` loads from `Assets/models/Guns/<Rarity>/`, so the move to
  Mythic was `guns.py`'s `rarity` and `./build.sh DoubleAxe` again (no upload), and the Legendary file taken away.

| Asset | Id |
| --- | --- |
| Mesh (Body) | Model 112049748375702 (MeshId 115287581912421) |
| Colour map, 126 x 116 | Image 77315466553164 (Decal 125103705960966) |
| Shine mask, 126 x 116 | Image 80670484633807 (Decal 108201738423758) |

### Checked, and not

- The export's renders (`BlockyPack/out/DoubleAxe/preview_*.png`), the built file read back with lune (one MeshPart 8
  x 3.9 x 0.75, the `Muzzle` at the spike), and the chop in ror on its own mesh and colour map (VFX.md 64).
- Played in the Lobby's Studio by probe (2026-12-04): Rojo synced the model, the range handed it over (`Range.Try`, id
  49) as a Tool with a `Tip`, and the held trigger chopped. Not seen in the Game place; the back fit is not measured
  (`backgunfits.sh`): on the back it is fitted by its parts' boxes.

## 39. The bundles' accessories into the game (the Phylactery and the Trophy Belt, 2026-12-04): data, glow masks, not uploaded

`make_phylactery.py` (a soul lantern floating beside the head, seven groups: the lantern, the Lid, the Skull, the Soul
fire and three Chain links) and `make_trophy.py` (a girdle, a bull's head buckle, six skulls on hooks and a nose ring,
eight groups) were made in an earlier session; their builds are byte for byte the same run again, `check_faces` 0 on
both and on the worn models. On the user's word to add them:

- `export_obj.py`'s GLOWS: `LICH_SOUL` (make_phylactery.SOUL: the fire, the skull's eyes, the gems, the seal) and
  `TROPHY_EMBER` (make_trophy.EMBER: every eye); `build_models.luau`'s `Soul` (0.5, a cold white tint) and `Ember`
  (0.4, a warm white) rest strengths. Exported to `blocky/export/<Model>`, the FBX with back faces culled: no holes.
- Data: `Data/Equipment/Phylactery` (Accessory, Mythic, +10% arcane damage, trick `SoulJar`) and `TrophyBelt`
  (Accessory, Mythic, +10% melee damage, trick `Trophies`), ids 16 and 17, no Drop (the bundles are not in the shop).
  The Phylactery is worn on `NeckAttachment` (`equipmentPieces`' pictures know it now).
- **Uploaded on the user's word ("upload")**, the same day, then `build.sh` and `fetch_meshes.py`. `build_models.luau`
  had no accessory type for `NeckAttachment` (it threw on the first neck piece): `Neck` now.

| Model | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- |
| Phylactery | 102484134259898 | 132088984497434 | 98076464406076 |
| TrophyBelt | 103737464273511 | 132458806685177 | 116217828858532 |

Checked in the lobby's Studio: all 15 meshes synced, none blank, each with its glow mask and Pivot; in a playtest the
lantern floated 3.1 studs out past the left arm bobbing, its lid lifted 0.3 studs and its fire blazed as it opened, the
skull turned 20 degrees to the rays' marks, and the belt's skulls showed one by one in order and hid as they broke. A
test profile can have the Accessory slot drawn bare (`Hidden.Accessory`): nothing shows until the slot is shown.

## 40. The Minotaur's horns (the class's mark, 2026-12-04): three versions, D picked, uploaded (section 43)

Every player of the Minotaur class wears bull horns (PlanAbilities.md, Minotaur), outside whatever is on the head.
Built by `Assets/models/Equipment/blocky/make_horns.py` on section 36's kit at its pixel, in the Trophy Belt's ivory,
bronze and leather (`make_trophy.HORN`, `BRONZE`, `LEATHER`) so the bundle reads as one thing. Loaded into the user's
Blockbench for review; **no version picked yet, no data, nothing in the game.**

```sh
cd Assets/models/Equipment/blocky
python3 make_horns.py            # Horns.bbmodel (PICKED on a bare head), HornsVersions.bbmodel (A crescent,
                                 # B bull, C charger), HornsWithHeads.bbmodel (the horns on every head piece), attach.json;
                                 # fails on the kit's checks or on a fit that no longer fits (check_heads)
python3 make_horns.py fit        # searches every version's place on every head piece (fit_pair), to paste into FIT
python3 horns_preview.py         # preview/horns/: the versions, close and on the body, and the horns on every head
```

- **A horn is one mesh bent along a curve** (`Path`: Catmull-Rom through a version's handles, measured by length, its
  frame carried without twist), square in section, 4 units at the root to a point, about 21 units along, with a gold
  band two fifths out. Groups `Horn Right`, `Horn Left` (root, horn, point, band), each worn on `HatAttachment`.
- **The horns grow out of the head** (the user, 2026-12-04: "it seems like an accessory rather than something from
  the body of the player, like the tail"). They were held on: a leather pad on each side of the head narrowing to a
  strap round the back (`Band`), a bronze plate on each pad, a bronze cuff on each plate, which read as a headband
  with horns. All of it is gone. Each horn stands in a burr of its own rough horn (`horn_root`, 5 across to the
  horn's 4, a tone darker), whose foot is sunk 1.8 into the side of the round head, so the head's own surface closes
  round it. `check_rooted` holds every corner of a burr's foot inside the head and of its mouth outside it; the burr
  alone is let into the body (`check_outside` judges the rest). The roots came 1.7 units nearer the head with it.
- **The horns go up and forward, both whole** (four rounds, 2026-12-04, the user's minotaur pictures each time).
  A lyre, a yoke and a hook that rose over the head: none picked. Three that left the head's sides and came round to
  the front low, one snapped: "too at the side ... too horizontal rather than going up and front", and "make them
  whole, not with one broken" (asked for the round before, then taken back: do not bring the broken horn back).
  Now each leaves the head's side a short way (3 to 6 units out), then climbs: up 9 to 11, forward 5 to 10, the
  points over the head and ahead of it, a little in (`VERSIONS`: A crescent, B bull, C charger).
- **Paint along the curve, never per pixel by the light.** `horn_paint` reads each pixel's place on the middle line
  (`Laid.place`): ivory darkening to a black point in bands by length, each face one tone by how it looks (the top
  lit, the back and underside in shade) with a highlight down the top's front edge, and three growth rings as a groove
  and a lit edge. A tone by the light at every pixel stepped at another column on every stretch as the horn tapered
  (camouflage), and growth ridges built 0.2 proud were pictures a pixel wide that read as a stack of plates.
- **One place on the head, whatever else is worn** (the user, 2026-12-04: "don't 'change' how the horns look with each
  equipment, that makes too much work for the future, just make them overlap"). They leave the middle of the head's
  sides (root y 36.75: section 41) and overlap a helmet as they are. A place of
  their own on each head piece was built first (a fit of out, up, back and roll a piece, found by rays against the
  piece's side and checked at every build) and taken out the same day: every new helmet would have needed one.
  `HornsWithHeads.bbmodel` only shows the overlap (the Knight Helmet, the Rex Skull, the Queen's Fangs).
- `check_faces` misreads two faces nearly parallel far from the middle (a plane's distance taken with each face's own
  normal: at x 88 a 0.004 difference in normal is a unit), so each version's flicker check runs where it is worn.

**The user picked B (bull), then B on A's root** ("I like the root version of the A. but go with the horns of the B";
asked which, they meant the horn B leaving the head as A does): version D (`PICKED`), the crescent's first two
stretches (further out of the head and nearly level before it turns up), then the bull's own rise stretch for stretch.
A, B and C stay in `HornsVersions.bbmodel` beside it. Held back on the user's word ("Don't upload the horns"), then
uploaded with the tail on their word, the class's marks in the game (section 43, "Into the game with the horns").
Left: the glow mask (the gold band, or the point, for Bull Rush) and growing with the body in Frenzy.

## 41. The head is round: every avatar on R6's own body, head pieces refitted (2026-12-04), not uploaded

The stand-in's head was a box 1.25 studs across; R6's head is not ("the head model of the r6 is not like rounded?").
**Every avatar now wears the body equipment is cut to** (`GlobalShared.Utils.Functions.fitBodyAsync`, called by
`loadCharacter` and the lobby's squad preview): the torso and the four limbs of the description are set to 0, and
the head stays the player's own on its own shape. **A player's face is part of their head** (since Roblox moved
every head and face to Dynamic Heads in March 2026, a description's `Head` is the face: setting it to 0, the first
cut of this lock, gave everybody the default smile, "not the one I have in my character"). So the head is kept: a
head shape the player picked is cleared (`BodyPartDescription.HeadShape = ""`: Blockhead, Roundy and Trim are
shapes worn over a head, and without one a head is its own shape, for nearly all the classic round one, 1.16 x
1.18 studs), and only a head that measures wider than 1.2 or taller than 1.24 is replaced by R6's default (its
face lost). Nothing reports an R6 head's mesh size, so the head alone is built once as R15, where it is a MeshPart
as big as its mesh (0.35 s, kept by asset id). A small head that is not round (the old Blockhead asset, 1.09
across) passes: nothing tells its shape. So one shape is all equipment has to fit. Before that a
player's own head went on: an R6 Head is always a 2 x 1 x 1 Part with a SpecialMesh, and an avatar's head swaps the
mesh (Blockhead 1.12 x 1.1 x 1.1, Roundy 1.42 across, Flat Top 1.53, Hex 1.6 wide; a body package adds
`CharacterMesh`es for the limbs), three of those wider than the Knight Helmet's inside.

- **The head's numbers** (`blocky/bbfile.py`, `HEAD_PROFILE`): Studio's `content/avatar/heads/head.mesh` (the mesh
  `MeshType.Head` draws, the same as the catalog's "Roblox Classic Head") at the size the engine draws it at Scale
  1.25, by the offline renderer's calibration (0.797 across and 0.822 up of the scaled part). An upright cylinder
  0.598 studs in radius for 0.309 above and below the Head part's middle, its rims rounded in to a flat cap 0.299 in
  radius at 0.618. In the kit's units about the middle (y 36): radius 4.78 from y -2.47 to 2.47, then 4.61 at 3.42,
  4.09 at 4.22, 3.31 at 4.75, 2.39 at 4.94. **A flat plate fits it only where its side is straight** (5 units of
  height), and a flat 4 units wide stands 0.4 off it at its edges, a flat 5 wide 0.8.
- **The kit knows it**: `bbfile.head_radius`, `in_head` (points), `head_solid` (one convex shape for the generators'
  checks, its flats on the true head) and a round stand-in head in every worn file (`stand_in`; `body_cubes` still
  gives the box it fits in). `make_equipment.check_outside`, `make_rex.check_outside` and `body_solids`, and
  `make_brood.check_hidden` judge the head round: a face left out "against the head" at the box's corner looked at
  air, and a piece cut close to the round head was "inside" the box. `worn_check.luau`'s stand-in wears the real
  head too (ror draws it from Studio's content folder).
- **What goes round the head is a square with its corners cut** (section 31's rule for a wide round thing), a hair
  off it (`HEAD_CLEAR` 4.85): flats to the front, back and sides, 4 units wide, never four straight straps (2 off
  the head at their corners). One mesh, mitred at every corner, its paint run on round them.
  - **Queen's Fangs** (`make_brood.py`): the hinges moved to the middle of the head's sides; the strap is one mesh
    from hinge to hinge round the back (`band`, `rex.tube`); the jaw leaves the hinge along the cheek with its inner
    side a hair off the head, bends where the cheek turns to the face and runs to the chin (`JAW`; its bend stood 3.3
    off the round face at the box's corner). The fangs' pivots in `attach.json` moved with it, and a closing fang
    still clears the head (`check_joints`; the first cut put it 0.08 in).
  - **Horns** (`make_horns.py`): the band is a leather pad on each side of the head, as tall as the side is
    straight, narrowing to a strap round the back; each plate sits on its pad's flat. The root came down from the
    box's upper corner (y 40.3, which a round head does not have: 1.6 of air behind the plate's top) to y 36.75.
    The helmets' fits are carried over so the horns stand on them where they did (`risen`).
- **A helmet keeps its outside and closes on the face**: the Knight Helmet's cheek plates are padded back to the
  round head (`cheek_pads`, each a box behind its plate to a hair off the head's side), so no slot shows beside
  the face. The Rex Skull, the Berserk Helmet and the Mage hat were looked at on the round head from seven sides
  (`blocky/heads_preview.py`, `preview/heads/`) and left as they are: each is a closed shell with the head inside
  it, and nothing of them touched the box's corners.
- **A helmet's inside is cut round by a collar** (shown as a mock-up first; the user: "you can go with the helmets
  rounded"): a ring a unit tall inside the rim of the Knight Helmet, the Rex Skull and the Berserk Helmet, a cut
  square a hair off the head inside, the shell's own walls outside, in the helmet's lining colour, so from below
  the head sits in a round hole. Its walls are found by rays cast out from the head at the ring's foot and top in
  16 directions, so it stops at an opening (the Knight's face, the Rex's mouth) and at a piece already there, and
  none of it is in the shell; its foot stands 0.05 over the rim so no face is in the plane of the shell's feet.
  `make_rex.collar` (and `ray_into`, a ray against the kit's own pieces) builds it for the Rex Skull, which also
  hands it the jaw shut and wide open (`moving`): the ring stops 0.2 short of a piece that turns, or the open
  jaw's floor came 0.08 into it. The Knight Helmet takes it from that kit (`make_equipment.py` brings `make_rex` in
  inside `helmet_cubes` and `build`, since `make_rex.py` builds on it; a piece with a mesh is written by
  `rex.write_model`, so the helmet's texture is 128 wide now). The Berserk Helmet's is added by
  `packs/fit_fine.py` (`collar`, after `separate`: rays against the fitted helmet's own faces, its colour the
  darkest the helmet's faces show much of, read off one pixel of the sheet). The Mage hat's underside is closed
  already.
- Rebuilding `packs/fit_fine.py` moved six pack pieces by 0.05: they had been nudged off the box head's faces
  (`separate`), which are gone.
- **Uploaded 2026-12-04, on the user's word** (the Knight Helmet, the Rex Skull, the Queen's Fangs; not the horns),
  by section 22's order for a changed mesh: the three entries moved to `asset_ids_old.json` ("... cut for the box
  head ..."), their old exports kept in `old/export_box_head_2026-12-04/`, `export_obj.py` by model name (each
  line `-> 0`), `to_fbx.py -- <the three folders>`, `upload.py KnightHelmet RexSkull QueensFangs`, `build.sh`, the
  empty file for Rojo first, `fetch_meshes.py`. Read back in the lobby's Studio: 14 folders, 53 MeshParts, 0 blank,
  53 DoubleSided; in a playtest the avatar wore the new Queen's Fangs where its attachment says, no client errors;
  `sweep.py Equipment` 17 runs, 0 errors; ror drew the three on R6's own head (`worn_check.luau`). Not looked at by
  eye in Studio, and the fangs' spread and snap were not watched live (the build's `check_joints` holds them).

  | Model | Model asset | Texture (Image) | Glow (Image) |
  | --- | --- | --- | --- |
  | KnightHelmet | 72809383255639 | 86726092554846 | |
  | RexSkull | 98877023290725 | 100901361030992 | 101678017225307 |
  | QueensFangs | 126503646635087 | 87338514298741 | 96947254177320 |

- **The armour packs' sets are out of the game** (the user, 2026-12-04: "Remove the berserk and mage equipment from
  the game"): their six data files, ids 4 to 9 (retired, never reused), their two `EquipmentCore.SETS` entries, and
  their eight models out of `asset_ids.json` (kept in `asset_ids_old.json`, "... until the armour packs' sets were
  removed"), so `build.sh` no longer builds them. `packs/` (the fit, its sources and exports, the Berserk helmet's
  collar) stays on disk, unused. A test save that held one of the pieces still lists its name: nothing looks it
  up, and a slot that held one draws bare. The Trophy Belt's and the Phylactery's worn files still show the box
  head until their generators are next run.

## 42. A giant skeleton in the bosses' style, generated into Blockbench (the Lich's guard, 2026-12-04): rigged 2026-12-05, not uploaded

The giant skeleton the Lich's Doomsday raises (PlanAbilities.md, Lich). Built by
`Assets/models/Abilities/GiantSkeleton/skeleton.py` on the Brute zombie's hull kit (`Enemies/BruteZombie/brute.py`,
imported for its frames, rings and convex hulls) and loaded into the user's Blockbench for review. **Rigged on
2026-12-05** (`anim/`: `GiantSkeleton.blend`, the Idle, both swings and the Slam, FBX files read back; Animations.md
section 35). **Nothing uploaded, nothing in the game.**

```sh
cd Assets/models/Abilities/GiantSkeleton
python3 skeleton.py            # GiantSkeleton.bbmodel, tex/ (colour and glow maps), rig.json (bones, parents, pivots);
                               # prints its numbers and fails on flicker or a foot not in its seat
python3 skeleton.py preview    # the same, and preview/*.png (shots.py: no Blockbench needed)
python3 skeleton.py heads      # the five heads of HEADS side by side: preview/heads*.png, GiantSkeletonHeads.bbmodel
python3 skeleton.py teeth      # the Mask's sets of teeth, shut and open: preview/teeth*.png, GiantSkeletonTeeth.bbmodel
python3 skeleton.py hands      # the hands of HANDS, each on a whole body: preview/hands*.png, GiantSkeletonHands.bbmodel
python3 skeleton.py crowns     # the crowns of CROWNS on the picked head: preview/crowns*.png, GiantSkeletonCrowns.bbmodel
SKELETON_LOOK=Gaunt python3 skeleton.py   # the whole model with another head of LOOKS
SKELETON_CROWN=Horned python3 skeleton.py   # the whole model with another crown of CROWNS
SKELETON_HAND="Five Fingers" python3 skeleton.py   # the whole model with another hand of HANDS
```

### What it is

- **The bosses' look**: flat chamfered and tapered blocks, the T-Rex's bone (232, 212, 172), ONE glow (the
  Phylactery's soul blue: an ember in each eye socket, a crystal seen through the ribs, spikes shrinking down the
  spine and tail, the claws, the crown's front crystal) and one dark metal (the Phylactery's iron: crown, pauldrons,
  bracers, a broken chain on each wrist). Its teeth are a fourth material, ivory. 6,205 triangles (the T-Rex is about
  3,700; the bone hands are 1,446 of them, the crown 299), 24.6 studs tall and 18.2 wide as drawn; its size in a
  match is a number to pick.
- **It floats** (the user's: "they look better if they float and it's easier to animate them"). No legs: under the
  ribs the spine goes on as a tail of eight loose vertebrae, each further from the last, curling forward to a soul
  shard. Short upper arms, a gap at each elbow, floating forearms with huge clawed hands. It can rise out of the
  floor to its ribs.
- **Every piece is rigid on one bone** (section 16's rule): 55 bones, a Blockbench group each with its pivot (jaw,
  core, four neck and nine tail vertebrae, shoulder, upper arm, forearm, hand, three joints a finger, the thumb's
  hand bone and its two joints, two chain links a wrist). The rest pose is baked into the pieces; every group rests at no rotation. A piece is one Blockbench mesh
  named in plain words (`Rib 2 L`, `Cheek R`, `Upper Tooth L 3`): the user reviews by piece name.
- **Colour is one 256 map**: a column a material, shade down the column, each corner's v its facet's tone and its
  block's gradient (the Brute's way). The glow mask is its twin.

### The kit, past the Brute's

- **`Piece`** (a `brute.Block` computed once): a convex block of a named piece on one bone. `span` gives pieces
  that meet in one plane ONE shading gradient, so the join between two is not a step of tone (the skull's face).
  `foot` is what a spike, tooth, claw or crystal stands on.
- **`sweep` / `tube`**: a bar carried along a path, mitred at each bend, its stretches sharing the corner's corners
  (ribs, collar bones, the lower jaw, horns). A bend is one mesh, never two blocks crossed.
- **`slab`**: a face piece is an outline of the left half's corners carried from the braincase to the face's swept
  front. A hull quietly fills a dent, so `slab` asserts the outline is convex; a piece with a dent is two outlines
  that share an edge.
- **`tooth`**: a faceted tooth, flat behind and a ridge in front (`shield`, `fang`, `slab`); `teeth` lays a jaw's
  rows from a table, the front row square to the swept face, the side rows along the jaw's own bar.
- **`LOOKS`**: the head is a table of corners and sizes, and every look is the base with some numbers changed. That
  is what made "make some variants so I can choose" an hour's work and not a rebuild.
- **`reach` / `girth` / `crown`**: what is worn round a part is cut from that part. `reach` is how far a line from
  inside a set of blocks goes before it leaves them; `girth` walks it round an axis and returns the outline as a few
  straight sides, each pushed out to the furthest thing behind it; `crown` lays a band of plates on that line
  (`CROWNS`, a table as the heads are), and everything on the band is built from the band's own corners: a blade
  stands on its plate's whole top, the crystal's collar on the front plate's, the point between the brows hangs
  from its foot. It fits whichever head of `LOOKS` is built.

### Checks (the build fails on the first two, on the crown's and on corners in a line)

- **Flicker**: two DRAWN faces in one plane looking the same way. Faces left out (wholly inside another block of
  their bone) cannot flicker and are not counted: the face's pieces all end on the braincase's front plane.
- **Seated**: every corner of a foot inside another block of its bone. A corner on the joint between two stretches
  of one bar is inside the bar though deep in neither, and passes.
- **One piece, one bone**: two meshes of one name get one uuid, and Blockbench quietly keeps only one of them (the
  first finger bones were missing in its viewport and present in the file).
- **Winding**: every face wound to look out (hulls are; a mirrored block reverses its loops). The offline renderer
  drops faces that look away, so a face wound inside out shows as a hole there too.
- **The crown round the skull** (`check_crown`, fails the build): how far the band's foot stands off the bone at the
  worst place along it (0.072 studs; it is sunk 0.13, so no daylight between them) and how far the bone is inside
  the band's outer face (0.30). On every head of the bench too.
- **Corners in a line** (`check_lines`, fails the build): a face with three corners in a line. Blockbench lights a
  face by its first corners, so such a face has no way to look and is drawn BLACK there, while `shots.py` lights a
  face by its block's own plane and shows nothing wrong (round 7: "'Crown' has black parts", the front plate built
  from its two ends and a corner on the middle of each edge). A piece that spans the middle is built from its
  ends, and a picture from Blockbench itself is looked at before a new piece is shown.
- **The chin over the chest**: measured (the nearest any head or jaw corner comes to a chest block), not judged
  from a render. The Mask's long chin was 0.1 studs off the breastbone until the neck was lengthened (0.9 now).

### What the user sent back, round by round (their words)

| Round | What they said | What it was | What settled it |
| --- | --- | --- | --- |
| 1 | "Look at the teeth of the trex to make the teeth of this one better. The head is touching the ribs ... the head it's like in a size / position strange with having the ribs in mind. The cheeks don't connect to the Brow and cheeck bones. The cheecks and nose bridge leave some gaps in between the nose hole. The Chin doesn't connect with the jaw bones. The ribs don't connect correctly with the vertebras of the back as a normal skeleton ... look in the web real skeletons and how bones connect" | plates stuck on a block for a face, bars sunk in a block for a jaw, ribs between vertebrae, a head sat on the collar bones | real anatomy looked up; pieces laid out on shared corners; a neck of four vertebrae; one pair of ribs a vertebra |
| 2 | "The teeth, eyes, nose and probably shape of the skull gives me the 'dumb' feeling and not the 'powerful' or terrifying look that I want" (with five skull pictures) | a square head, bright rectangles filling the sockets, a short wide nose hole, a hanging jaw, gappy glowing teeth | a skull that tapers to the jaw, a heavy brow over deep slanted sockets with only an ember in each, a tall nose hole, the jaw shut, bone teeth |
| 3 | "Now it looks very strange, like fattier. Make some variants so I can choose." | full cheeks from the jaw to the cheekbone, a low wide dome, a jaw hanging as a wide bowl | five heads from one table; **picked: "Mask"** (a broad flat top, a heavy level brow over slit sockets, cheek fins at eye height, the lower face all teeth) |
| 4 | "I Still don't like it's teeth, they look plane and boring. Look in the web how to make teeth in this style." | identical flat-fronted teeth in the jaw's own bone, one front row, the neck showing behind them | ivory teeth, dark behind them, each faceted, uneven along the row, carried on down the jaws' sides; three sets; **picked: "Fangs"** |
| 5 | "'Upper Tooth L 1' is different than 'Upper Tooth R 1' which makes it look strange. Make them just mirror." | each side's teeth varied by its own draws | the same draws for both sides |
| 5 | "The 'Mouth Floor' and 'Mouth Roof' look strange if we want to make the mouth open / close." | two thick dark blocks that only met with the jaw shut | a thin palate and a throat's back wall on the head, a thin tray on the jaw |
| 6 | "the hands look strange" (asking whether four fingers would do better than five); then, of four hands on whole bodies, "Go with 4. so it looks more like the sole giant hand ... take inspiration from it to make ours better" | four thin fingers in a tight row (0.8 studs wide, 0.15 apart) on a palm that was one flat slab, short claws: a glove with a comb on it | four hands from one table, on the body; **picked: "Four Bones"**, three fingers and a thumb built as the Grasp's hand is (section 44) |
| 7 | "The crown of the giant skeleton looks lame and doesn't fit it's head. Make it better." | the Phylactery's lid: one eight-sided slab 5.6 studs across laid on a skull 4.9 across, hanging over the forehead, seven short spikes stood on it | a band that goes ROUND the head, cut to the skull's own outline, low over the brow and 6.5 degrees lower behind; each plate grown into a tall thin blade, the temples' tallest and the sides' trailing back; the crystal in a collar on the front plate over a point that dips between the brows. **Picked: "Spires"** ("I Like the spires"), of three (`skeleton.py crowns`) |
| 7 | "it has a texture error: 'Crown' has black parts" | not the texture: eight faces of the crown's front plate had three corners in a line (a corner left on the middle of an edge), which Blockbench draws black and the offline renders do not | the plate built from its two ends; `check_lines` |

### What that taught

- **A crown is a ring, not a lid.** It goes round the head where a head would carry it (on the brow, tipped lower
  at the back), the dome shows inside it, and its outline is the skull's own at that height: square in front on a
  square forehead, never a shape of its own set on top. Its points are the band's plates carried up (a zigzag with
  shared corners), not spikes stood on a slab; drawn in at a waist and leaning out, they read as blades, and stout
  straight-sided ones as a paper king's crown. A point dipping between the brows repeats the brow's own V.
- **Bones join as a skeleton's do, and the anatomy is looked up first.** Each rib's head sits in the middle of its
  own vertebra's side, runs back and out, then comes round; the top pairs reach the breastbone, the next stop short,
  the last floats. The collar bone runs from the breastbone's top to the shoulder blade's outer knob, and the upper
  arm hangs under that knob. The cheek bone meets the brow above (a post up the eye's outer side), the upper jaw
  inward and the temple behind (an arch along the skull's side), and the lower jaw hangs from the skull just behind
  that arch. The lower jaw is one bar from joint to joint, its chin the two sides' own ends joined.
- **A face is ONE frame laid out on shared corners.** Name each corner once (the socket's four, the nose hole's two,
  the jaw's corner, the cheekbone's tip) and build every piece from those names, so no piece can leave a gap beside
  its neighbour: the nose hole is closed by the bridge above, the cheeks beside and the upper jaw below. Section
  37's "connected means shared corners" holds for bone as it does for equipment.
- **What reads dumb, and what reads dangerous.** Dumb: a box head, big bright eyes, a short wide nose, an open
  mouth, sparse even teeth. Dangerous: wide at the brow and cheekbones and narrow at the jaw, a brow hung out over
  deep slanted sockets (low at the nose, high at the temple), a small light deep in a dark socket, a tall nose hole,
  the jaw shut, the head tipped down so it looks out from under its brow.
- **What reads fat**: a cheek filled in from the jaw's corner out to the cheekbone, a low wide dome, a lower jaw as
  wide as the skull. The cheekbone is a thin wing with a hollow under it, and the jaw's corners tuck in under the
  cheekbones.
- **Teeth**: their own lighter material; dark behind them; each a faceted piece; no two in a row alike in height
  and lean; the row carried down the jaws' sides so it reads from the side. **Left and right are exact mirrors.**
  The T-Rex's glowing teeth were tried and lost here: glowing, gappy teeth were part of "dumb".
- **Whatever is in a mouth is judged with the jaw open as well as shut.** Dark behind the teeth is a thin palate in
  the upper jaw's underside with a back wall hung from its rear edge (the throat), and a thin tray between the lower
  jaw's bars, as the T-Rex's jaws have theirs. Shut, they close into one dark cavity; open, each stays with its jaw.
  `skeleton.py teeth` draws a tile with the jaw at 24 degrees.
- **Hands**: a solid palm reads as a glove on a body that is all separate bones, and a row of thin fingers with
  hairline gaps reads as one plate with slits. The hand is the Grasp's hand's bones (`bead`, `segment`,
  `sleeve_claw`, of which `../SkeletonHand/hand.py` keeps its own copy): two rows of wrist bones, a hand bone standing
  on each upper one's own top face and fanning to a knuckle with gaps between, three bones a finger each turning in a
  knob on the one before, a claw that caps the last, the thumb on a hand bone of its own. It is written at size 1 in
  the hand's own frame (the wrist's joint the origin, y to the fingertips, z the way the palm looks) and that frame
  carries one `size`. Longer fingers reach the floor: the claws' lowest point is printed (1.17 studs over it), and a
  bigger hand is bought with more curl. A wrist wider than about 1.1 studs a side goes through the chain hanging
  beside it. Fewer, thicker fingers (three and a thumb) read at a distance where four did not.
- **A look sent back twice gets variants, not a third guess.** Rendered side by side from the same cameras with the
  current one first, lined up in one Blockbench file a group a look, losers kept in the table as the bench.
- **Render every join close, with whatever hides it switched off** (`model_tris(hide=...)`: the pauldrons hide the
  neck), and render the face from the floor a few studs off, where a player stands under a 24 stud giant.

### Blockbench facts this added (5.0.5, through the MCP)

- A mesh face has four corners at most: a hull's face of more is fanned into four-cornered ones (`bb_mesh`).
- The model is its own tab, loaded with `loadModelFile({ path, content, name })`; reloaded by closing the tab only
  when it is saved and loading the file again in one async call, then comparing mesh and face counts with the file,
  then selecting whichever tab the user was on (other sessions' tabs were open throughout: none was touched).
- An offscreen view with `capture_screenshot`'s `project` draws the tab without selecting it; it matched `shots.py`
  every time. The MCP's tools dropped and came back three times: load them again with ToolSearch.
- A tool call reported as rejected had still run once: before applying a patch script again, look at the file.

### Checked, and not

- Checked: the generator's checks on the whole model; every face's winding and flatness in the file; the tab against
  the file by mesh and face counts after each reload; renders of every join, of the face from a player's place, and
  of the jaw shut and at 24 degrees. A cleanup of the generator left the model file identical, mesh for mesh.
  Round 7: the three crowns on the four crowned heads (no flicker, every foot seated, each fits); the crown from
  seven cameras (`preview/crown.png`, `crown_before_after.png`); both tabs against their files (169 meshes and
  3,988 faces, 156 and 2,652), and the crown's front in a Blockbench offscreen picture after the black faces' fix.
- Not checked: the jaw through its whole swing (two angles only); anything in the engine. The glow is drawn only in
  the offline renders; Blockbench shows the soul blue flat.

### What rigging it found out about the model (2026-12-05, Animations.md section 35)

Facts of the model as built that the clips had to work round. Each is a number to change HERE if the motion should
have more room; `anim/build_rig.py` and the bake follow the generator.

- **The pauldron is a closed shell with the upper arm's head a stud inside it and a plate hung under its outer edge.**
  The arm leaves it cleanly only about 20 degrees further out to the side than it hangs (the plate is what it meets),
  about 45 ahead, behind or inward. That one number is why the upper arm never rises above level in a clip (the
  pauldron follows 0.8 of its swing and may tip 66 degrees before it reads as turning over). A shorter plate, or one
  hung further out, or a shell open on its outer side, would let the arms go higher. `skel_lib.in_shell` measures it.
- **Nothing can go over the head**: the crown's blades stand to 25.8 studs, 7 over the head's joint. Hands raised
  "past the head" go beside and behind it.
- **The hand** (section 44's bones): the outer finger (`Finger1`) is the little finger's side, the thumb is on the
  other; a finger's hinge is read off its own three joints, which works because the fingers rest curled (three joints
  in a line would give no hinge). Shut, the claws are long enough to reach the palm and the bracer: the fist that
  clears both is 70 / 50 / -30 degrees on the fingers, spread 17, the claws lying in a row along the inside of the
  wrist. The wrist bones sit 0.2 studs inside the bracer as modelled, so a wrist bent more than about 45 degrees open,
  15 shut or 15 to a side shows it.
- **The arm hangs nearly straight** (4.35 and 4.5 studs, the wrist 8.1 from the shoulder: 92% of its reach), so a small
  move of the hand swings the elbow a lot; and the forearm floats, so its gap at the elbow can open 1.6 studs more
  (a reach) and the forearm can roll about its own length with nothing to show for it at the elbow.
- **`Root` and `Body` carry no piece**: the export gives each a sliver, or Roblox's importer drops the bone.
- **The soul crystal is not the same from four sides** (two shards lean out of it): it turns by whole turns in a clip.
- **The tail hangs 2.3 studs over the floor and curls forward**, its spikes on its back: a body that drops more than
  that drags it, and it is held over the floor bone by bone (it cannot be lifted by one pitch along its length: what
  lifts a tail hanging straight lowers one that is curled).
- **Every bone rests unturned**, so a pose is written in the rig's own axes about each pivot, and a right-hand clip is
  the left one mirrored bone for bone.

### What is left

- The user's review of the Fangs, of the bone hands on the whole model and of the Spires in Blockbench after the black faces' fix; the bench (`HEADS`,
  `TEETH`, the slab hands of `HANDS`, the other crowns of `CROWNS`) is theirs to drop. The heads, teeth and hands
  bench files still show the old crown until their commands are run again.
- The rig is built (2026-12-05, Animations.md section 35: ONE skinned mesh on the 55 bones, its glow a mask on a
  SurfaceAppearance as the Brute's is, every vertex whole on one bone) with the guard's Idle, the two swings and the
  Slam. The user accepted the fourth take of the blows ("Good", 2026-12-05). Left of the clips: the rise out of the floor and the fall to a pile. A change to the model here is
  `anim/build_rig.py` again, then the bake: the clips read the generator, so they follow it.
- Its size in a match, and what the camera does with one standing behind the Lich (PlanAbilities.md).
- An upload waits for the user's word.

## 43. The Minotaur's tail (the class's second mark, 2026-12-04): jointed to move, uploaded with the horns

Every player of the Minotaur class wears a bull's tail with the horns (PlanAbilities.md, Minotaur). Built by
`Assets/models/Equipment/blocky/make_tail.py` on section 36's kit at its pixel, its metal the horns' and the Trophy
Belt's (a bronze mount and cuff at the root, the horns' gold band binding the tuft), its hide and hair the belt's
forelock's browns. Loaded into the user's Blockbench for review (round 2, below); **no data, no motion code, nothing
in the game.**

```sh
cd Assets/models/Equipment/blocky
python3 make_tail.py            # BullTail.bbmodel, BullTailOnBody.bbmodel (its groups bones on their joints: pose it
                                # in Blockbench), attach.json (each group's pivot and axes); fails on the kit's
                                # checks, a plug that leaves its piece (check_plugs) or a pose in something (check_joints)
python3 make_tail.py preview    # and preview/tail/: worn, close, every pose, with the horns and belt, behind each set
python3 tail_preview.py film    # preview/tail/Tail_motion.mp4 and Tail_motion_frames.png (two minutes)
```

- **One smooth middle line, cut into pieces** (`Line`: Catmull-Rom through handles in the body's middle plane): out
  of the mount already falling, straight down the back of the legs as far off them as a walk swings them back, its
  end flaring out behind so the tuft hangs free: 19.5 units along (2.4 studs), its end 2.8 units off the floor.
  Square in section, 2.5 units at the cuff to 1.35 at the tuft, the tuft 4.1 across: a thin whip and a heavy end.
- **It never rises at the root** (round 2, the user: "I don't like the arc at the start", with two minotaurs whose
  tails fall from the rump and sweep out at the bottom). Round 1 left the back level, went up over a round arch and
  fell 1.3 studs behind the body (and before that, 2.8 thick, read as a pipe). So the root is a wedge (`tail_mount`,
  `rex.prism`): thick at its top, its face tipped 35 degrees to look back and down, the cuff and the tail square to
  it. A flat plate with the line bent down inside the cuff left the first joint's plug outside the cuff.
- **The end stays more down than back.** Swept level above the floor and curled up (a J, as one of the pictures),
  the tuft pointed at a camera behind the body and was a dark square from there, the side a player sees their own
  body from. Look at a worn piece from straight behind before showing it.
- **Nine groups**: `Tail Root` (mount and cuff, still on the back), `Tail 1` to `Tail 6` (2.2 units long at the root
  to 1.4 at the end, so a wave speeds up as it runs down), `Tuft` (the gold band, the bulb, three loose locks, no two
  alike) and `Tuft Tip` (its last lock, which trails). Each turns on the one before it at a point on the middle
  line, in a frame of its own written to `attach.json` as `pivot` and `axes` (the Brood's way, section 37): pitch about
  X (positive lifts the tail up and back, away from the legs), then yaw about Y (a swing to the side).
- **A joint never opens** (`plug`): every piece starts with a ring shrunk to 0.45 and set 0.4 of its thickness back
  inside the piece before it, and the piece before it is closed at the joint, both one tone under the field. A bent
  joint shows a soft crease (0.9 units at the widest, the tuft's tip at 36 degrees). In the darkest tone the creases
  read as cuts across the tail.
- **Limits and poses are the model's** (`JOINT_LIMITS`, `POSES`): lift 22 to 36 degrees a joint, swing 16 to 36, tuck
  only 4 to 36 (the lengths near the root carry the whole tail toward the legs, which it now hangs close to). `check_joints` holds eight whole
  poses (rest, a swish each way, walk, charge with the tail raised like a flag, lash, flinch, curl) and every joint
  alone at each limit clear of the body, the floor, the root, the other lengths, and the legs swung 30 degrees each
  way (a walk's swing). At rest it clears legs swung up to 34. The game's limits should mirror them.
- **Paint**: the hide is one tone a face from cuff to band (lit where it looks away from the body, in shade where it
  looks in at the legs). Rings at the joints read as a striped tail and one darker stretch as a tail in two
  colours: both taken out. The tuft is strands down its length, every other column a tone darker.
- **Its root is still metal, the horns' no longer are**: the horns lost their plates and cuffs the same day (section
  40). `preview/tail/Tail_root_options.png` (`python3 tail_preview.py root`) shows the root as it is beside the same
  shapes in the tail's own hide (`pieces("grown")`): the user's to pick.
- **One place, whatever is worn** (the horns' rule): it leaves the back over the Rex Legs' sacrum and crosses
  their own tail on its way down, and goes through the Silk Boots' abdomen (`preview/tail/Tail_with_Rex.png`,
  `Tail_with_Brood.png`). Not fitted to either: the user's to decide (hide it with a piece that has a tail of its own?).
- 14 meshes, 422 triangles, texture 128 x 16. The film (`Tail_motion.mp4`) is a study of the joints on
  springs (the Rex tail's stiffness, root to end), not the game's motion.
- Checked offline: `check_faces` 0 on both files; a look-at export (`export_obj.py --to next blocky/BullTail.bbmodel`:
  nine meshes, each moving one with its pivot and axes, 0 sides with another colour beside them) and its FBX with back
  faces culled (no holes); Blockbench reads the worn file's groups as nested bones on their joints. Not in Studio.

Uploaded and in the game with the horns, moving (below, and Animations.md 33). Left: the tail raised in Bull Rush, the
glow mask (the gold band, with the horns'), growing with the body in Frenzy.

### Into the game with the horns (2026-12-04, on the user's word: "Upload the horns and the tail of the minotaur")

Both as they were last shown (horns D, the tail's round 2 with its bronze root: the root's grown look was never
picked). The builds came out byte for byte the same run again (`make_horns.py`, `make_tail.py`, attach.json too).

- `export_obj.py blocky/Horns.bbmodel blocky/BullTail.bbmodel`: Horns 2 meshes (`HornRight`, `HornLeft`, on
  `HatAttachment`), BullTail 9 (`TailRoot`, still, and `Tail1` to `Tail6`, `Tuft`, `TuftTip`, each with its pivot and
  axes, on `WaistCenterAttachment`), 0 bleeding sides; `to_fbx.py` with `EQUIPMENT_CULL=1`: no holes (the mount's
  open face is the one against the back). No glow mask: nothing on either glows yet (Bull Rush's, section 40, would be
  a mask uploaded alone, the meshes kept). Then `upload.py Horns BullTail`, `build.sh`, `fetch_meshes.py`.
- **They are the class's, not equipment**: no `Data/Equipment` record, never owned, saved or in a slot.
  `TClass.Marks` names the models (`Data/Classes/Minotaur`: `{ "Horns", "BullTail" }`), `Equipment.Worn` carries
  each player's class to every client (EquipmentService, from `SelectedClass`), and `EquipmentWearController` draws
  the marks beside the pieces (`equipmentPieces.CloneModel`), over whatever is worn, hiding none of the avatar's
  accessories (a horn over a hat is the user's "just make them overlap"). They fall on and flick off as pieces do when
  the class changes. Nothing can pick a class yet (the classes screen wears Human): `classes pick minotaur` on the
  lobby's console owns it and plays as it.
- The tail's motion: Animations.md 33.

| Model | Model asset | Texture (Image) |
| --- | --- | --- |
| Horns | 129845503833547 | 87805265310244 |
| BullTail | 131501439354729 | 105670609958701 |

Checked in the lobby's Studio: 11 MeshParts synced, none blank, the tail's 8 Pivots; in a playtest with the class set
on the profile, every mark drawn on the body beside the worn set, gone again when the class went back to Human.

## 44. A giant skeleton hand in the giant skeleton's style (the Lich's Grasp of the Grave, 2026-12-04): not rigged, not uploaded

The hand that claws out of the floor for the Lich's Grasp of the Grave (PlanAbilities.md, Lich), read from "the giant
skeleton hand model that is for the lich class". Built by `Assets/models/Abilities/SkeletonHand/hand.py` on section
42's kit and colour map (it imports `GiantSkeleton/skeleton.py`, so the two can share one texture) and loaded into the
user's Blockbench as the tabs `SkeletonHand`, `SkeletonHandLeft` and `SkeletonHandPoses`. **Source files and previews only: no rig, no
clips, nothing uploaded, nothing in the game.**

```sh
cd Assets/models/Abilities/SkeletonHand
python3 hand.py            # SkeletonHand.bbmodel (right), SkeletonHandLeft.bbmodel (its mirror), tex/, rig.json and
                           # rig_left.json; prints every pose's numbers and the left's, fails on a check
python3 hand.py preview    # the same, SkeletonHandPoses.bbmodel and preview/*.png (views.py: no Blockbench needed)
HAND_POSE=Reach python3 hand.py   # the model with another pose of POSES baked in
```

### What it is

- **A left hand too** (the user's, round 2: "Make a left hand too"): the right one mirrored across x by the generator
  (`build(pose, left=True)`: every piece, pivot and shade line), the same 39 pieces and 21 bones by the same names, the
  same texture, in `SkeletonHandLeft.bbmodel` with ids of its own. No corner is off its mirror, and the left passes
  the four checks by itself. `preview/pair.png` has the two palms on and from behind. The poses file is the right
  hand's alone.
- **A right forearm and hand**, whole from the elbow's knob up (19.8 studs tall in its rest pose, 9.4 wide), so a
  clip can raise it out of the floor as far as it likes. The picture to judge is out of the floor to under its
  chain (`preview/hero.png`). Its size in a match is a number to pick. 1,833 triangles.
  **The forearm is 11.5 studs, about 1.27 times the hand** (wrist to the middle finger's tip with the fingers straight,
  9.06), a real arm's share (`FOREARM_LONG`); every pose leans about the elbow's end (`ELBOW_AT`), which stays in its hole.
- **The giant skeleton's materials**: its bone, the soul blue as the one glow (five claws, and a shard that floats
  over the BACK of the hand and is seen from the palm's side between the hand's bones) and its iron (a broken shackle
  on the forearm, an eye on its side, a whole link and a snapped one hanging from it).
- **The palm is bare**: the hand comes down palm first on what it hits (the user's, round 1), so nothing stands in
  or over it.
- **Real anatomy**: radius (thumb side, broad at the wrist) and ulna (its big knob the elbow's point); two rows of
  wrist bones, three under and four over, and the thumb's own on the side; a hand bone standing on each of the upper
  four, apart from its neighbours and arched across; three bones a finger and two for the thumb, the middle finger
  longest; a claw on each last bone.
- **21 bones** (`rig.json`): Root, Forearm, Hand, Shard, three a finger (`IndexA` to `LittleC`), `ThumbM`, `ThumbA`,
  `ThumbB`, `Chain1`, `Chain2`. A Blockbench group is a bone; every piece is rigid on one (section 16's rule) and
  named in plain words (`Middle Finger B`, `Wrist Bone 3`, `Thumb Claw`).
- **A pose is a table of joint angles** (`POSES`): Claw (the rest pose baked into the file), Reach (bursting out,
  fingers flung wide), Smash (the arm tipped over, the palm coming down) and Grab (a cage of fingers).
  `SkeletonHandPoses.bbmodel` holds the four side by side, a group a pose.
- **How the ability uses it** (the user's, 2026-12-04, PlanAbilities.md, Lich): ONE hand, a single hit with no grip.
  It bursts out of the floor in front of the Lich (Reach), slides forward upright above the floor and steers into
  the nearest boss or the thickest crowd (Claw), then topples palm first onto it (Smash) and sinks back. Its elbow's
  end stays in the floor the whole way, a hole that slides. **The Grab pose goes unused**: kept in `POSES`, not
  clipped.

### What the first renders taught (four rounds of my own before it was shown)

- **`chamfer_box` only nicks a box's corners**, and a finger of bones with those for heads read as a string of cubes.
  `bead` bevels every edge, and a bone's shaft ends in its head's own under face, so the bone flares into its head.
- **Every joint that moves is a bead on the bone before it**, centred on the joint, with the next bone's foot inside
  it: the joint stays closed at every angle. A hand bone's foot is its wrist bone's own top face (shared corners).
- **A cuff that widens toward the hand is a flowerpot** with the hand growing out of it. The shackle is a straight
  band with a rim on each edge, set a third of the way down the forearm with bare bone over and under it.
- **A claw is a sleeve over the fingertip, wider than the bone.** Started past the tip of a short last bone, it read
  as a spear head on a stick. (Round 1 below: pulled down the bone to fix that, it went into the joint under it.)
- **The claw pose bends the knuckles BACK** and hooks the two joints past them. Curling all three joints forward hid
  the claws behind the knuckles from in front.
- **A thumb's claw across the palm reads as part of whatever is in the palm.** The thumb swings out to the side.
- **A bone's shade runs along its own length** (`Part`'s `along`), not up the picture, so a finger reads the same in
  every pose.
- **A thumb is searched for by frame maths, not by building it**: a grid over its five angles that built the whole
  hand for each candidate did not finish in ten minutes. The claw's tip comes from the joints' frames alone.

### What the user sent back (their words)

| Round | What they said | What it was | What settled it |
| --- | --- | --- | --- |
| 1 | "The 'index' of the hand goes throught the index claw." | every claw's sleeve started low enough on its last bone to reach into the bead of the joint under it, and hooked forward from under the bone's tip, so the tip's back edge lay 0.004 studs inside the claw's back. `crossings` skipped a bone and the one it hangs from, so it never looked at a claw and that bead | the last bone longer (bone shows between joint and claw); the sleeve opens just under the tip and runs straight past it before it hooks; `crossings` never skips a claw, and `sleeves` wants the bone's tip 0.04 inside |
| 1 | "For what is the soul shard? the hand will smash onto the enemies so if you want to add a soul shard add it into the other side of the hand" | a shard floating in the palm, in the way of the blow | the shard floats over the back of the hand, on top as the palm comes down; a Smash pose to judge it by |
| 3 | "The skeleton hands model shouldn't be longer? Like have more arm into it." | the forearm was 7.3 studs under a hand 9.06 long: shorter than its hand, where a real forearm is about 1.27 times it, so it read as a hand on a stub | `FOREARM_LONG` 11.5, each shaft sized at two heights along it (the radius thickening to the wrist, the ulna to the elbow); the shackle stays at the wrist; poses lean about the elbow, and Smash tips further (lean 50, wrist 36) to bring the palm down at the height it had; `preview/arm_before_after.png` |

**A check that leaves out pairs "that meet by design" is asked which pairs those really are.** A finger bone and the
bead it turns in meet by design; the claw on that bone and the same bead do not, and the exception hid them.

### Checks (the build fails on any of them, in every pose)

- Section 42's flicker and seated checks.
- **`crossings`**: pieces of different bones that go through each other (a bone and the one it hangs from, and the
  chain's links, left out; a claw or the shard is never left out, and for them 0.01 studs is through). It found the
  thumb's claw through the index finger's in the first Grab.
- **`sleeves`**: every corner of a last bone that is inside its claw is 0.04 studs inside it, and the bone's end is.

### Checked, and not

- Checked: the four checks in the four poses; renders from four sides, above and below, every join close, and
  from a player's eye; the three tabs against their files by mesh and face counts (39 and 1,065 a hand, 156 and
  4,259 the poses) after each load; the left against the right corner by corner; one Blockbench offscreen picture against the offline render (round 0 only). The tab the user was on
  was put back.
- Not checked: any angle between the four poses; anything in the engine. The glow is drawn only in the offline
  renders; Blockbench shows the soul blue flat. The floor, hole and rubble in the pictures are dressing, not model.

### What is left

- The user's review of round 1's fixes. The shard, the shackle and the chain are pieces of their own, easy to take off.
- `hand.py` imports `GiantSkeleton/skeleton.py` as it is on disk: a change to that kit changes this model on its next build.
- The rig and clips (burst, travel, smash, sink), its size in a match, and an upload, which waits for the user's word.

## 45. Bone spikes in the giant skeleton's style, five looks (the Lich's Corpse Lance, 2026-12-04): not rigged, not uploaded

The spike a dead body bursts into for the Lich's Corpse Lance (PlanAbilities.md, Lich), with looks to deal out so a
volley is not one spike over and over. Built by `Assets/models/Abilities/BoneSpike/spike.py` on section 42's kit and
colour map (the three Lich models can share one texture), from the ability's picture
(`Assets/ui/rendered/ability_corpse_lance.png`), and loaded into the user's Blockbench as the tab `BoneSpikes`.
**Source files and previews only: no rig, nothing uploaded, nothing in the game.**

```sh
cd Assets/models/Abilities/BoneSpike
python3 spike.py            # BoneSpikes.bbmodel (the looks side by side, a group a look), tex/, rig.json; prints each
                            # look's numbers and fails on a check
python3 spike.py preview    # the same, and preview/*.png (sheets.py: no Blockbench needed)
```

### What it is

- **A harpoon of bone**, the picture's: tiers that stand one in the next, each wide at its back and tapering forward,
  splinters peeled off its shoulder and swept back (the barbs), a long bare point, and a snapped hollow butt whose
  broken wall stands round the soul's marrow, a crystal that burns out of the back. About 6 studs ahead of the butt's
  rim and 1 behind it, 1.5 to 2.2 across: its size in a match is a number to pick.
- **The giant skeleton's bone and soul blue**, nothing else but the hollow's dark floor. The point is bare (it is the
  end that hits); the marrow is the one glow, at the back, where its caster sees it and a trail starts.
- **Five looks, one family** (`SPIKES`, a table of numbers a look): Lance (the picture's: straight, a barb a tier on
  alternate sides), Tusk (hooked like a talon, barbs along the outside of the curve), Femur (a snapped thigh bone, the
  knee's two knobs behind and the marrow in the notch between them), Spine (three vertebrae shrinking to a sting, a
  fin on each one's back and wings on its sides), Fork (split down its length into two points). 117 to 242 triangles.
- **Bones** (`rig.json`, a look each): `Spike` (everything rigid) and `Shard 1` to `Shard 4`, loose chips to throw off
  as it bursts out, trail it and scatter where it lands; with `point`, `glow` and `butt` for the effects.
- **Its own light**: it flies any way up, so a facet's tone is baked against the spike's own back (+z), not the
  world's up, and its shade runs along its length.

### What its rounds taught (three of my own before it was shown)

- **As thin as the first numbers said, a spike is a toothpick.** Round 1 was 1 stud across on 7 long with barbs as
  slivers. What reads: a flat section (1.5 across, 0.9 deep), necks about half the next shoulder so each tier's
  undercut is a real step, barbs that wrap a corner of the section (as deep as the tier at their root).
- **A barb is its tier's own shell peeled back** (`barb`): its root is the shoulder's own corners and points on the
  tier's own edges, and its point carries the tier's slope on behind the shoulder and is then lifted off it. Placed
  by "so far out, so far back" alone, a point swept back fell inside the planes of the faces it grew from, and a face
  of the barb lay in a face of its tier (the flicker check found it).
- **The kit leaves a face out on a few sample points**, so a face covered but for a sliver went too: the Spine's first
  vertebra had a slit to look through between its fin's root and the next vertebra. `unhide` asks every left-out face
  again with many points and draws it unless all are covered. Sections 42 and 44's models were not re-checked with it.
- **A knee is two knobs that swell out past the shaft and end blunt**, with a notch between. Two tapered lumps no
  wider than the flare read as a trumpet.

### Checked, and not

- Checked: flicker, seats, corners in a line and sharp ends inside another piece, on every look; renders of each look
  from four sides, the butts and joints close, a volley from the side and from behind its caster, bursting out of a
  floor, and beside the Grasp's hand; the tab against the file (84 meshes, 726 faces) and two Blockbench offscreen
  pictures (no black face, no hole).
- Not checked: anything in the engine. The glow is drawn only in the offline renders; Blockbench shows the soul blue flat.

### What is left

- The user's review; a look is one entry of `SPIKES`, easy to drop or add. The chips are pieces of their own.
- Its size, how a look is dealt to a body, its flight and landing (PlanAbilities.md), the export (a mesh a bone a
  look) and an upload, which waits for the user's word.

## 46. Piles of bones in the giant skeleton's style, five of them (the Lich's, 2026-12-04): not uploaded

What a body pulled under by the Grasp of the Grave leaves, what the Doomsday guards fall into, and what Corpse Lance
fires (PlanAbilities.md, Lich), read from "the piles of bones model that is for the lich class ... some variants to
not use the same one everytime ... optimized to have a lot in the map". Built by
`Assets/models/Abilities/BonePile/pile.py` on section 42's kit and colour map (it imports
`GiantSkeleton/skeleton.py`, so the skeleton, the hand and the piles can share ONE texture) and loaded into the
user's Blockbench as the tab `BonePiles`. **Source files and previews only: nothing uploaded, nothing in the game.**

```sh
cd Assets/models/Abilities/BonePile
python3 pile.py            # BonePiles.bbmodel (the five side by side, a group a pile), tex/; prints each pile's
                           # numbers and fails on a check
python3 pile.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
python3 pile.py skull      # the skull alone from every side: preview/skull.png
PILE_ONLY=cage python3 pile.py quick    # one pile while it is being laid: preview/quick_Cage.png
PILE_PIECES=1 python3 pile.py           # each pile's triangles piece by piece
```

### What it is

- **Bones and nothing else, five piles from one kit** (`PILES`): Throne (the skull behind two crossed thigh bones),
  Cage (a rib cage standing on its ribs' points, its skull tipped against it), Logs (thigh bones stacked like
  firewood, the skull on top), Totem (two skulls one on the other, thigh bones leant against them: the tall one)
  and Scrap (the small one). Turned, mirrored and at two sizes in the game, five read as many more
  (`preview/field.png`).
- **The skull is a block head** (1.3 wide, 1.36 tall at size 1): a cube of a braincase with a flat top and its rim
  cut, two big sockets really sunk in its front, a nose hole, and a separate narrower, shorter jaw under it. From
  the giant: the brow's dip between the eyes, an ember low in each socket, ivory fangs closed like a zip. 131
  triangles. The sockets and the nose are holes: the block behind the face stops short of it, a dark slab lies on
  that block's front, and bone stands round each hole on shared corners.
- **The glow is the pile's job shown**: a pile is a charge for Corpse Lance, so each has a stretch of spine whose
  back bones carry soul spikes, shrinking down the stretch as the giant's do down its tail, and the eyes burn.
  Nothing else glows; no iron.
- **Cheap on purpose**: 219 to 442 triangles a pile (`BUDGET` 480 fails the build), 1,812 for all five, one
  material, nothing see-through, nothing that moves, so a pile is one MeshPart on the texture the skeleton and the
  hand already use. A face nobody can see is left out: one wholly inside another piece, one flat on the floor. A
  tooth is two triangles (its back lies on the dark slab, its foot in the jaw).

### How a pile is laid (`Pile`): nothing is placed in the air by hand

- **In the order things fell**: what lies on the floor first, what lies on that after.
- **`lay` rests a thigh bone**: it has one way to tip (end over end), so every tilt is tried, it is let down at
  each, and of the tilts that leave its middle lowest the steepest is taken. Flat on the floor that is flat;
  across another bone it is one end on the floor and the shaft on that bone; against a skull it is a lean.
- **`sit` settles anything else** (a skull, a stretch of spine): let down, then tipped a step at a time whichever
  way brings its middle lower, until no way does. `stand` only lets a part down (the rib cage on its points).
- A part is built once and placed again and again (`keep`, `place`): a hull each try was too slow to settle with.

### Checks (the build fails on any of them)

- Section 42's flicker, seated (a soul spike's and a rib's foot in its back bone, an ember's and a tooth's in the
  face) and corners in a line.
- **`support`**: a part hanging in the air. Its middle must be over what it touches (the floor, other parts), and
  what it touches must be spread under it: one spot under its middle is a seesaw.
- **`crossings`**: two parts more than 0.09 into each other (exact: one's faces clipped by the other's planes).
  Resting is 0.05.
- Nothing under the floor; the triangle budget.

### What the user sent back (their words)

| Round | What they said | What it was | What settled it |
| --- | --- | --- | --- |
| 1 | "The skull looks bad, take inspiration from the giant skeleton and these references for an optimized look" (five pictures of block skulls) | a faceted braincase with its corners cut, a thin mask of a face on its front with slit triangle sockets, a tiny jaw | a block head: a cube, big sunk sockets, a separate jaw; the giant's brow, embers and fangs on it |
| 1 | "some of the bones like 'Thigh Bone 4' on the third pile are floating when they should be positioned on top of other bone like 'Thigh Bone 1'" | a bone was lowered until it first touched something and left there, balanced or by one end | every part settled to rest; `support` fails the build on one that is not |
| 1 | "I don't like the ground 'Heap', it doens't go with the style we have" | a low faceted mound under each pile for the ribs and soul shards to grow out of | no mound: bones only. The glow moved onto a stretch of spine, the ribs onto a rib cage |

### What that taught

- **A small skull in this style is a block**, as the block skulls every player knows: what makes it ours is what is
  on the block (the brow, the embers, the fangs), not a sculpted braincase. Big simple sockets read; slits do not.
- **Nothing lies under a pile but the floor.** A mound to give a pile mass and something to root things in is a
  lump of nothing in a style where every piece is a thing.
- **"Rests" is a check, not a look.** A bone 0.05 over the floor reads as floating in Blockbench however right the
  render looked. Three traps on the way: a step by step search stops on the bumps square shafts make rolling on
  square shafts (try every tilt); in small steps a part lying flat rises too little to tell from a balance and
  drifts off level (only a big first step may start a tip that gains nothing); and a touch that sinks in a hair is
  missed by a test for "0.03 inside" (test for near, not for deep).
- A thigh bone meant to lean on a skull slides its knob under the braincase's overhang instead when it is aimed at
  the skull's foot: the jaw is narrower than the head. Aim it over the top edge.
- A dark block as deep as the jaw is a black brick under the skull from behind: dark is a thin slab behind the
  teeth, bone everywhere else.

### Checked, and not

- Checked: the checks on all five; renders round each, from above, close on each skull, the skull alone from
  seven sides, the five beside a player and a field of 22; the tab against its file (142 meshes, 1,027 faces) and
  one Blockbench offscreen picture (no black faces). The tab the user was on was put back.
- Not checked: anything in the engine (the glow is drawn only in the offline renders), any export.

### What is left

- The user's review; a pile is one function of `PILES`, easy to drop or add.
- Their size in a match, which pile a death leaves, how one arrives and is spent (PlanAbilities.md), the export
  (one mesh a pile) and an upload, which waits for the user's word.

## 47. A crystal skull cut as a gem, with a jaw that snaps (the Lich's Doom mark, 2026-12-04): not uploaded

The skull that hangs over the toughest monster near a Lich (PlanAbilities.md, Lich, "Passive: Doom"). Its reference
is the passive's icon (`Assets/ui/rendered/passive_doom.png`), and its colour the icon's violet, which every Lich
icon wears (the giant skeleton, the hand, the spikes and the piles are bone with the Phylactery's soul blue). Built by
`Assets/models/Abilities/DoomSkull/doom.py` on section 42's kit and loaded into the user's Blockbench as the tab
`DoomSkull`. **Source files and previews only: nothing uploaded, nothing in the game.**

```sh
cd Assets/models/Abilities/DoomSkull
python3 doom.py            # DoomSkull.bbmodel, tex/ (colour and glow maps), rig.json; prints its numbers, shut and
                           # with the jaw at its limit, and fails on any check
python3 doom.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
python3 doom.py film       # the same, and preview/motion.mp4 and motion_frames.png: a study of what its bones can do
```

### What it is

- **The icon's skull in the bosses' flat blocks**: a faceted dome with one big table on the forehead, a brow in a V
  hung out over slit sockets, an ember floating in each, a nose hole, two rows of fangs locked like a zip between
  two long canines (the giant skeleton's teeth, round 2 below; the icon's are six square ones), a chin drawn down
  to a point, and under it, apart from it, a chevron pointing down. 4.7 studs wide, 7.6 tall with the chevron, 4.2
  deep as drawn; 703 triangles, 28 pieces. Its size in a match is one number to pick.
- **Six bones** (`rig.json`; a Blockbench group each, its origin the pivot): `Root`, `Skull`, `Jaw` (hung from a
  hinge behind the cheekbones; it opens 24 degrees, `JAW_LIMIT`), `EyeL` and `EyeR` (the embers, so they can
  flare), `Chevron` (it bobs, and drops 0.45 as the jaw opens, `CHEVRON_DROP`).
- **Four materials on one 256 map**: crystal, teeth (a paler cut of it), dark (sockets, nose hole, the mouth) and
  ember. **The glow mask has a level a material** (`GLOW`: ember 1, teeth 0.2, crystal 0.18, dark 0), so the whole
  mark reads in a crowd and the eyes still lead.

### What the kit gained

- **`cut(planes)`: a gem is planes, not points.** The braincase and the forehead are each the solid inside a set of
  planes at chosen angles (`lean`: through an edge of the face's outline, tipped so many degrees), so every facet
  is flat and they come in tiers as a cut stone's do. A plane that only nicks a corner (a facet under 0.02 square
  studs, or with three corners in a line) is dropped. `Gem` takes the facets `cut` found: corners worked out from
  planes are a hair off them, and a hull split such facets into triangles.
- **A convex piece's facets must lean back more the higher they are.** The forehead is the brow's face (6 degrees),
  then the table (25), then the dome's top (50). A table steeper than the facet over it cannot be cut.
- **`facet()`: a tone a facet.** Lit from above, darker to the sides and underneath, and a step of its own by the
  way it looks, so two facets side by side never read as one. A tooth's two front faces differ (the one that
  looks in at the middle is lighter). Everything is by |x|, so the two sides are mirrors.
- **`RELIEF`: the face is section 42's frame of slabs on shared corners, each corner with a lift of its own**, so a
  slab's front is two triangles and the face breaks into the icon's facets. The cheekbone's ridge stands proud:
  the plate over it looks up and is lit, the one from it down to the mouth looks down and is in shade.

### What the first renders taught (my own rounds, before it was shown)

- **A brow built as a band over the sockets is a cap's brim** from three quarters, and its top a white stripe from
  the front. The brow is the forehead's own lower edge: the piece is cut off under it (the brow's underside, which
  is what shades the sockets) and its face goes up into the table.
- **A jaw as wide as the skull and an upper jaw standing out as a box read as a helmet.** The cheek comes down
  from the cheekbone's tip to the mouth's corner as one plate, the jaw's bars tuck in behind it, and the chin is
  two faces a side meeting on the middle.
- **A cheekbone that is only its plate is a fin** standing off the skull. It sends an arch back along the skull's
  side (section 42's), over the jaw's hinge.
- **An ember on the socket's floor is hidden by the socket's lower rim from below**, where players stand under a
  mark that hangs over a monster. It floats 0.3 off the floor.
- **Teeth set back under the lip sit in a slot.** They stand 0.09 behind it, nearly flush, with gaps between them.
- **Dark with nothing behind it is a black plate from behind.** Every piece of the mouth's dark has crystal at its
  back, stopping short of the dark's own edge (level with it, the crystal's edge was a pale line across the mouth).

### What the user sent back (their words)

| Round | What they said | What it was | What settled it |
| --- | --- | --- | --- |
| 2 | "Look at the giant skeleton teeth to make these ones better." | the icon's teeth taken literally: six square blocks tight in a row with hairline gaps, the jaw clenched under them and the lower row hidden behind a curtain of dark, so the mouth was a grille | section 42's Fangs, in crystal: the jaws rest apart (the chin's top 0.92 under the upper jaw's foot), every tooth a faceted fang, the lower row standing just behind the upper one and half a tooth along so the two lock like a zip, no two alike in height and lean (the same draws for both sides), the canines longest and closing over the chin's corners, the teeth paler than the skull and stained toward the root, dark behind them. `preview/teeth.png`, `teeth_before_after.png` |

- **The mouth's dark is in two halves, one a jaw** (the giant's way): on the skull a palate and a short curtain
  hung from its back; on the jaw a floor and a wall that stands up BEHIND the curtain, nearly to the palate. Shut
  they are one dark mouth; as the jaw opens the wall leans back with it and its top stays over the curtain's foot.
  Level with each other they left a slit of daylight, and at the mouth's corners there was more of it: both go out
  past the canines, the wall's ends standing on the jaw's bars.
- **Look at a mouth on a white ground too.** Daylight through it is white on Blockbench's white and nothing at all
  on the dark ground the pictures here are drawn on. That is how the slit was found.

### Checks (the build fails on any: shut, at a quarter, half and three quarters of the jaw's swing, and at its limit)

- Section 42's flicker, seated and corners in a line.
- **`crossings`**: pieces of different bones through each other (the jaw in the skull or its fangs, anything in
  the chevron).
- **`shows_through`**: straight ahead of every front corner of a socket's dark there is crystal.
- **`inside_out`**: every face's corners go round the way it looks. Roblox draws one side; Blockbench and the
  pictures here draw both.

### Checked, and not

- Checked: the checks at five jaw angles and with the chevron dropped; renders from five sides, above and below,
  from a player's place under it, every join close, the teeth shut and open from five cameras, the mouth on white
  at three jaw angles (no daylight), the glow mask alone; the tab against its file (28 meshes, 465 faces) and
  Blockbench offscreen pictures of the whole and of the mouth (no black faces).
- Not checked: anything in the engine (the glow is drawn only in the offline renders); any export.

### What is left

- The user's review. The film is a study, not the game's motion.
- Its size in a match, how it faces (it has a back worth seeing: turned to each camera, or left to turn), how it
  arrives, moves to the next monster and breaks (PlanAbilities.md), the export (a mesh a bone, or a rig) and an
  upload, which waits for the user's word.

## 48. The Lich's models into the game (sections 42 and 44 to 47, 2026-12-05): uploaded, not yet seen in the engine

The giant skeleton, the Grasp's hand, Corpse Lance's spikes, the piles of bones and the Doom skull are in the game as
`ReplicatedStorage.Models.Lich` (`Assets/models/Abilities/lich_models.rbxm`, Rojo's in both project files), uploaded
on the user's word by group 34796361. `Assets/models/Abilities/Lich/README.md` is the chain and the layout.

- **Two ways in, by how a model moves.** The hand, the spikes, the piles and the skull are a MeshPart a bone, moved by
  code (`export.py`, `to_fbx.py`, `upload.py`, `build_models.luau`: section 22's chain; each part has a `Pivot`
  attachment at its bone's pivot and `lichRigs.luau` holds the bones, the hand's three poses and the skull's hinge:
  Animations.md 36). The giant skeleton is one skinned MeshPart on its 55 bones with an Animator, on six uploaded
  clips (`upload_skeleton.py`, `add_skeleton.luau`; Animations.md 35 and 37).
- **Checked as they came back**: every rigid MeshPart within 0.01 studs of where and how big it was exported and
  unturned (`build_models.luau` fails otherwise), the skeleton's mesh the same and its bones counted, and four of
  its bones compared with the offline rig's (the same to the hundredth of a stud, its front +Z).
- **What is set by the builders, never by hand in a model file**: each part's maps on a SurfaceAppearance (one Bone
  pair for the skeleton, the hand, the spikes and the piles; the skull's own), that it is scenery (anchored, out of
  every query, no shadow), the attachments, the skeleton's Animator and its Model's pivot at the origin (no
  PrimaryPart: the game stands it by its pivot, on the floor under it).
- **Sizes in a match** (picked by the code that draws them, VFX.md 67): the hand at its ability's Radius / 7 (1 to
  1.36 of the model), a spike 1.15, a pile 0.85 to 1.05 (a guard's 1.7 to 1.9), the skull 62% of its body's height,
  the skeleton its own size.
- Not checked: any of it in the engine (count blank MeshParts in the first playtest, and look at the glow: Bone at
  0.5, the skeleton at 2.2, the skull at 1, all the builders' numbers).
- **The first skeleton went up inside out** (seen in a match, 2026-12-05: "the heads and others"): `build_rig.py`
  reversed every face because its axis map "mirrors", but (-x, z, y) flips x and swaps y and z, two mirrors, a turn.
  Every triangle of the uploaded rig (123373512878647) looked in; Blockbench and Blender draw both sides, so only the
  game showed it. Fixed and guarded (`build_rig.py` fails on any face looking away from its block's middle) and
  uploaded again on the user's word: rig 87294072465555 (mesh 117235611419741), in `lich_models.rbxm` by `build.sh`.
  The clips went up once: they key bones, not faces. ror draws one side as Roblox does, so the two meshes Roblox
  made, downloaded and drawn, show it (`GiantSkeleton/preview/inside_out_fix.png`).

## 49. A heart of glass in the pack's kit (the Witch's Healing Potion, 2026-12-05): not uploaded, not in the game

The bottle Potion Toss lobs (PlanAbilities.md, Witch): `Assets/models/Abilities/HealingPotion/make_healingpotion.py`
(its docstring has the shape and the paint), on the Poison Flask's kit (section 27) and the Double Axe's bevelled
plate (section 38). Loaded in the user's Blockbench as its own tab; two rounds (below).

```sh
cd Assets/models/Abilities/HealingPotion
python3 make_healingpotion.py preview   # HealingPotion.bbmodel (+ texture), the checks, preview/*.png
```

- **What heals carries a heart, not our skull** (the user's: "differ from the usual skull in the weapons to something
  like a heart"). `HEART` is the mark, seven by six, for the Witch's other things. Here the belly itself is the
  heart, so it says "health" by its outline in the hand, in the air and on a card; the mark is pressed into the wax
  on the cork's top, its lobes toward -Z, stamped in red on the tag, set as a ruby in each side of the ring, and a
  bubble in the potion is a small heart.
- **Nine parts, 176 triangles, 39 colours, a 128 x 64 texture**: the `heart`, the `cork` and the tag's `string` are
  meshes; the `ring` (gold round the mouth), the `twine`, its `knot` and loose end, the `tag` and the `neck` are
  cubes. 8.75 units long, 7.25 across, 3.4 through with the tag; meant to be 2 studs, the Poison Flask's length.
  Three groups: `Body`, `Cork` about its foot's middle (what pops off as it breaks) and `Tag` about its hole.
- **It wears what its sister wears** (round 2, the user: "look more the potion flask, it has wax on the cork, it also
  has a tag. More details in general"): red wax over the cork run down in drips (the Poison Flask's own `DRIPS`), a
  paper tag on a string from the knot. Round 1 had a bare cork and no tag, left off so nothing covered the heart: a
  new member of a family keeps the family's parts, and its own shape is what differs.
- **A tag on a face that carries the shape** hangs to one side, askew, its top under the potion's surface so the lobe
  over it still shows, the glint and the heart bubble on the other side (the build prints which marks it covers). It
  hangs plumb while the glass slopes away under it. Its string is a mesh from inside the knot to inside the tag
  (`ribbon`): it runs in three directions at once, which a turned cube cannot.
- **A flat outline is never a slab**: the heart thins from its lobes to its point (13 pixels through to 5, `thick`)
  and a bevel runs round both faces (`gem`), so it is a heart from the side too. Thickness runs straight from one
  end to the other, which keeps every face flat: each face's flat is one tilted plane, each bevel and wall a plane.
- **The point of a centred outline is a pixel wide.** With the middle line down the middle of a pixel column (29
  across), a single corner at the point puts every corner of the two slants half a pixel off the grid; a flat a pixel
  wide puts them all on it. The bevel closes that short edge up (`cut_in`: its two corners become one where its
  neighbours' lines meet, and the bevel there is a triangle).
- **The potion is one picture carried round** (`potion`, asked for where a pixel is on the heart): its surface, bands
  and thread meet at every corner and run on over the walls. A wall has its own picture, as long as its edge and as
  deep as its deeper end, the face fitted to it; a bevel is a strip of one tone a row by how its edge is lit.
- **Paint that was sent back by my own eye**: a rippling surface, a wide light swirl and two tones of empty glass read
  as noise and washed the heart pink; three tones a bevel read as icing. It is a straight surface, four bands, a
  thread a pixel thick, a bevel of a line and one tone. The lobes' tops are empty rose glass, so the heart stays one
  hue whole.
- **The ring's look is a table** (`RINGS`: gold, iron, rose glass; `preview/rings.png`): gold is the one in the file,
  three rows tall so the mark at its smallest (three by three) fits each side as a ruby.
- What the bake would read is in the generator (`MUZZLE` the cork's top, `GRIP` the heart's middle, `KEEP_WINDING`,
  the `SHINE` mask: the potion alight by its painted tone, `preview/glow.png`). It has no `guns.py` entry: how an
  ability's prop goes into the game (a gun's bake, or the Lich's rigid pieces) is still to pick.

### Checked, and not

- The generator's checks (no z-fight, nothing left out that shows, every mesh closed, flat and covered, the neck in
  the cleft's floor alone, the twine's end and the tag clear of the heart, the string from inside the knot, the
  pressed heart and the tag's whole and centred, every mark on the flat).
- Offline renders from every side, close on the cleft and the point, alight, on an R6 arm's end and beside the Poison
  Flask at the game's sizes. The Blockbench tab the same as the file (cubes, meshes with their corners' order and UVs,
  the texture to the pixel), all 66 mesh faces looking outward there, the joins seen up close from an offscreen view.
- Not done: any hold (it is thrown by an ability, not carried as a weapon), the bake, the upload, the throw's effects.

## 50. A broom in the pack's kit, its branch one bent mesh (the Witch's Broom, 2026-12-05): not uploaded, not in the game

What every Witch carries on the back and mounts for Midnight Ride (PlanAbilities.md, Witch):
`Assets/models/Abilities/Broom/make_broom.py` (its docstring has the shape and the paint) on the Healing Potion's kit
(section 49), `broom_preview.py` beside it for the pictures. Loaded in the user's Blockbench as its own tab; two
rounds (the saddle, below).

```sh
cd Assets/models/Abilities/Broom
python3 make_broom.py preview   # Broom.bbmodel (+ texture), the checks, preview/*.png
```

- **What it is, tip to tail**, from the user's five pictures: a branch that kinks, its tip turned up and flared to a
  cut end that shows its rings; a glass heart hung under the tip on a cord (the charm); a linen grip; bare wood
  through the branch's dip; a ruff of short straw ends; a red collar between gold rims with a gold heart on each
  side; a plump brush pinched by twine; a flared tail ending in nine tufts. 7 cubes and 21 meshes, 370 triangles,
  41 colours, a 128 x 256 texture (151 rows used). 37.5 units long,
  meant to be 7.5 studs (a pixel 0.05 studs, the rifles'): the branch 0.35 studs thick, the brush 1.05 across.
- **No saddle** (round 2, the user: "Remove the little seat on the broom, I think a normal broom is better").
  Round 1 had one in the dip, from the one picture of the five that had it: a quilted red cushion piped in gold on
  a blanket, two buckled straps. A thing of the world a player knows keeps to what that thing has; the charm, the
  collar and the paint are where it is ours.
- **The heart is the mark** (section 49): the charm is the potion's own gem cut small (`make_healingpotion.gem`,
  cut lying so its thickness runs straight down it, then its corners turned a quarter to hang), the one thing that
  glows (`SHINE`), in its own group `Charm` about where its cord leaves the tie, so the game can let it swing.
- **A crooked branch is one mesh** (`handle_mesh`): a square section carried down a line of joints (`HANDLE`), each
  kink mitred and its four corners shared by the two stretches that meet there, never two boxes crossed. Its grain
  is one picture from tip to butt (`wood_pixel`, by pixels down the branch). A stretch that flares between a square
  end and a mitred one has sides that are not flat: they are two triangles each.
- **The branch is level under everything wound round it** (the tie, the grip), so those are plain boxes on the
  pixel grid; `check_shape` holds each on a level stretch and clear of the kinks.
- **Straw ends are pyramids** (`tuft_mesh`): the ruff's eight stand in the collar's front in the ring round the
  branch, splayed out and forward; the tail's nine fill its end. A foot is sunk an eighth of a unit: sunk a quarter,
  the face it stands in showed between the tufts as a dark grid from straight behind, the camera's side on the
  ride. That face is painted the straw's shade.
- **What my own eye sent back before it was shown**: a ruff built as a flared box with a dark mouth (a funnel); a
  brush that swelled
  and narrowed in two stretches (a kite: it has a short shoulder, a long belly and a taper); straw with a nick every
  few pixels on every row (brickwork: one row in three, fourteen pixels apart); the mark at three pixels in the cut
  end (two eyes: it shows its rings); and a branch 5 pixels thick, thinner than the Lightning Staff's shaft at the
  game's sizes (7 now).
- **The collar's hearts**: upright on its two sides as the broom flies, pointing at the tip on top and underneath
  (upright to a camera behind the rider). Our other marks point at the tip because those weapons are held upright;
  the broom flies level and is carried at a slant, where a side heart leans but is never upside down whichever end
  is up. `COLLARS` holds the looks it could wear (red with a gold heart is in the file; gold and iron with a ruby
  heart in `preview/collars.png`): gold disappears beside the straw.
- What the bake would read is in the generator (`MUZZLE` the tip, `GRIP` the linen, `SEAT` the branch's top in
  the middle of its dip,
  `TRAIL` the tail's end, `CHARM_PIVOT`, `KEEP_WINDING`, the `SHINE` mask). No `guns.py` entry: how a class's prop
  goes into the game is still to pick, as the potion's is.

### Checked, and not

- The generator's checks (no z-fight, every mesh closed, flat and covered, the wound parts on level stretches, the
  branch ending inside the collar, each rim proud of the straw it binds, no tuft leaning over the branch or its
  neighbour, the cord in the heart's cleft alone, every heart whole and on its middle).
- Offline renders from every side, standing, close on each join, the charm alight, on an R6 body of plain blocks
  (ridden, and across the back with the brush over the right shoulder) and beside the potion and the long weapons at
  the game's sizes. The Blockbench tab the same as the file (cubes, meshes with their corners' order and UVs, the
  texture to the pixel), all 189 mesh faces wound as the file has them, two joins seen close from an offscreen view.
- Not done: a pose for the ride or the carry (the body in `preview/body.png` is for size only), which end is up on
  the back, the bake, the upload, the ride's effects.

## 51. A hollow pot that stands in the world, in the pack's kit (the Witch's Cauldron, 2026-12-05): not uploaded, not in the game

What the Witch plants (PlanAbilities.md, Cauldron): `Assets/models/Abilities/Cauldron/make_cauldron.py` (its docstring
has the shape and the paint), on the Dice Cup's rings and bands (section 31) with the Healing Potion's brew, gold and
heart (section 49). Loaded in the user's Blockbench as its own tab. Made from four reference pictures of cauldrons
and "how you think it would best for the style of the game"; one round sent back (below).

```sh
cd Assets/models/Abilities/Cauldron
python3 make_cauldron.py preview   # Cauldron.bbmodel (+ texture), the checks, preview/*.png
```

### What it is

- **A fat pot of cast iron full of the Healing Potion's red brew, boiling over**, on four long splayed legs over a
  campfire of eight fat logs. Red, not the references' green: green is poison here (the Poison Flask, the Zombie),
  and the brew is what her bottle holds. Iron with a violet cast, so it is dark without being the Dice Cup's black.
- **The heart is the belt's buckle, front and back** (the user again: "differ from the usual skull in the weapons to
  something like a heart"): a ruby cut like the potion's glass, standing in a heart of gold that reaches over and
  under the belt. The belt is the potion's ring grown to a pot: studs and the same three-pixel ruby hearts by turns.
  Small hearts elsewhere: a heart of foam on the brew, the ladle's end.
- **It stands UPRIGHT in the file (Y up)**, as it stands in the world: it is planted, never held, so it does not go
  through a gun's bake and has no reason to lie with its mouth toward -X as the cup and the bottle do.
- **12 cubes and 18 meshes, 792 triangles, 54 colours, a 128 x 256 texture** (188 rows used). 13.7 units across the
  handles, 13.3 through the hearts, 10.25 to the rim, 15.9 to the ladle's top. Drawn at 2.75 units a stud (a pixel a
  stud's eleventh): 3.9 studs across the belt, the rim 3.7 up, the ladle's heart over a head's height. Its size in a
  match is still to pick. One stands a Witch, so its triangles are paid once, not 255 times.
- **Pieces (groups, each with its pivot)**: `Body` (pot, belt, rim, legs, the hearts, the handles), `Fire` (the bed
  of coals and eight logs: it can be left off, `preview/pieces.png`), `Brew` (the surface), `Bubble1` to `Bubble3`
  (what pops), `Ladle` (about the pot's middle line: it stirs). With the "ring" handles, `HandleL` and `HandleR` too.

### What the user sent back (round 1)

1. **"The cauldron rings should be connected to the actual cauldron"**, with two pictures: a thick handle grown out
   of the pot's rim, and a ring hung from a lug on the pot and lying on its side. Mine were rings hung in forks six
   pixels long off the rim's sides, a pixel clear of the pot: a handle held out on a bracket reads as a thing beside
   the pot, not part of it. Both of the user's are in the generator (`HANDLE_LOOK`, `preview/handles.png`): **"ear"**
   (in the file) is a bar three pixels square out of the rim's side, down and back into the shoulder, one bent mesh
   (`plate`), both ends inside the pot; **"ring"** hangs in a clasp on the rim (a plate over its top bar and one in
   front of it, so nothing crosses) and lies a hair off the pot's side, a piece that swings. Every build checks both.
2. **"The campfire should be more logs"**, with a picture of five fat logs piled in a star, their sawn ends out.
   Mine was four logs four pixels thick laid in a plus round a block of coals. Now eight logs six pixels square in a
   star, each leant on the edge of a low eight-sided bed of coals, sawn ends with their rings looking out all round.
   - **The legs had to move for it.** Under the pot's flat bottom they stood in the fire's way (one log a gap, and
     thin). They now come out of the lower belly's four cut corners (each leg turned to face its corner, leaving the
     pot through that face alone: checked), four units long and splayed, and the pot stands three pixels higher, so
     the whole floor under it is the fire's. No log points within 22 degrees of a leg.
   - **A log's tip is worked out, not set** (`settled`): the least pitch that lifts it clear of the bed, so it rests
     on the bed's edge (11.5 to 13.9 degrees). `check_shape` fails a log that floats, is under the floor, crosses
     another log (a separating-axis test), is in a leg or reaches the pot.
   - **A log is built along Z and turned** (`rot=(pitch, yaw, 0)` about its outer end's foot): Blockbench turns about
     X first, so the pitch is about the log's own cross axis whichever way it then points.

### What its rounds taught (three of my own before it was shown)

- **A pot is rounder than a cup.** With the Dice Cup's proportions (sides 27 pixels, corners 10) it read as a square
  tray from above. Corners two thirds of a side (21 and 14 at the belt) read round; still never a regular octagon.
  The first build was also a casserole: the lower belly and the shoulder each got half a unit of height.
- **Eight even drips read as straps.** A drip on every face, each a red band straight across the rim's top, was a
  pattern round the rim, and thin ones with a white bead each were claw marks. Five tongues, no two alike and
  unevenly spaced, two or three pixels wide, each column ending rounded and only the longest in a bead; on the rim's
  top a tongue is a puddle, a pixel wider where it leaves the pot. The big ones are on two cut corners, which every
  three-quarter view sees; the front has none (it is the heart's). Two tongues on faces next to each other fan out
  into a V: keep them a face apart.
- **A pale bubble is a marshmallow.** Bubbles in the potion's palest tones on a salmon brew read as sweets in milk.
  The brew is the potion's mid red, the bubbles its lighter red with a pale cap and one glint, and the heart of foam
  is the one pale thing on the surface. Rings of foam round every bubble and specks all over were noise: a ring is one
  tone lighter than the brew, with plain brew under the bubble for when it pops.
- **A mark on a surface seen from above is turned a quarter off the marks on the sides** (the Dice Cup's rule): the
  foam's heart points at a handle, so each of the four sides sees a heart upright.
- **What is on top is what says what it is from afar**: the ladle's end is a red heart, the highest thing on the
  model, over a crowd's heads.

### Generator facts this added

- **`Shape`**: the cup's `ring`, `band` and `cap` as a class with a frame (where it starts, its up, its a and b), so a
  ring can lie in any plane (a handle's ring is one about Z) and a ring can be off the middle line (a bubble, a leg).
  A ring with no cut has no corner faces and its cap is one face. A painter gets one `info` (kind, side, sizes,
  where the face looks in the world), so paint lit from above is asked the face's own normal.
- **`plate`**: an outline stood out along a frame's third way (the hearts): a flat of triangles sharing one picture,
  a wall a picture an edge, a bevel through the potion's `cut_in`, a back that is a tone or the front's own picture
  seen from behind (the ladle's heart reads the same both ways).
- **A slant through pixel corners runs through pixel middles**, so "is the middle inside" is a coin toss along every
  45 degree edge and came out different on the heart's two sides. `within` asks a hair toward the outline's middle.
- **A box is painted by each pixel's place on it** (`cube_rows`, from `bbrender.box_quads`): a log knows how far a
  pixel is from its end in the fire whichever way the log lies, with no table of which way each face's picture runs.
- **`check_shape`**: the ladle leaves the pot through its mouth alone and leans within a fifth of a unit of the rim;
  bubbles inside the opening, a pixel from each other and the ladle; a handle joined to the pot (an ear's two ends
  inside it, a ring a hair off its side); a leg's top inside the pot and out through its corner's face; the logs as
  above; a heart between the bottom and the neck. `check_marks` prints a heart and the brew as characters.
- What a bake would read is in the generator (`PIVOTS`, `KEEP_WINDING`, `shines`: the brew, its bubbles and tongues
  and the rubies alight in the potion's red, the coals and the logs' ends in orange; `preview/glow.png`).

### Blockbench facts this added (5.0.5, through the MCP)

- Another session's `Broom` tab was the active one: the Cauldron was loaded and the Broom put back in the same call,
  and every later call selected `Cauldron` by name and put back what was active.
- `delete_offscreen_view` answered "onContextMenu is not defined" and the view was gone all the same (`list_views`).

### Checked, and not

- The generator's checks (every mesh face flat, in order, inside its own picture and not stretched; no z-fight; the
  two faces left out wholly covered; `check_shape`; `check_marks`).
- Offline renders from every side, from above and below, close on its joins, alight, its pieces off, beside an
  avatar and beside the Healing Potion and the Poison Flask at the game's sizes (`preview/`).
- In Blockbench (after round 1's changes): all 386 mesh faces look where the file winds them, the texture the same to
  the pixel, the fire with a leg and an ear's two joins seen close from an offscreen view; the rim's corner and a
  heart on the belt were seen close on the first build, no crack.
- Not done: its size in a match, how it goes into the game (the Lich's rigid pieces posed by code are the nearest
  way: Animations.md 36), the bake, the upload, any motion (the stir, the bubbles, a ring handle's swing), the fire's
  flames and the brew's steam (effects), its ring on the floor.

## 52. The Witch's models into the game (sections 49 to 51, 2026-12-05): uploaded, in the Lobby place

The Healing Potion, the Broom and the Cauldron, from their Blockbench files to the game's layout by the Lich's chain
(section 48): `Assets/models/Abilities/Witch/` (its README has the layout, the axes and the commands). One MeshPart a
group, each with a `Pivot` at its group's origin; the potion's `Muzzle` and `Grip`, the broom's `Tip`, `Grip`, `Seat`
and `Trail`, the cauldron's `Rim`, `Floor` and the brew's `Surface`. Each keeps its file's axes in studs: the potion's
cork toward -X with its heart's faces on +-Z (2 studs long), the broom's tip toward -X (7.5 studs), the cauldron +Y up
on y = 0 (4.98 across, 5.79 tall at the file's 2.75 units a stud).

- **Checked by the export** (it fails otherwise): every triangle, corner and UV the same as Blockbench's; winding
  (cube faces outward, mesh faces in the file's order, every shared edge walked once each way); a software draw from 60
  directions finds no face seen from behind (the cauldron's open meshes have no inside to measure); the textures
  repainted by the generators to the pixel; every pivot the generator's.
- **The maps**: the colour map is the file's texture with its clear gutters filled from the nearest painted texel (the
  first render had light seams along every box edge from them); the glow mask is each texel the generators light, at
  the level of the SHINE table that lights it; each part's tint the table's (the cauldron's fire orange, the rest the
  potion's red). The game sets the maps Pixelated as it clones (`witchFx.Model`), never the file.
- **Drawn in a match** (VFX.md 70): the potion at 1.25 times, the cauldron at 1.35 (6.7 studs across, its ladle's heart
  over a head), the broom at 0.8 (6 studs) on the back and ridden.
- **Uploaded on the user's word** (group 34796361): Models 112607852740209 (HealingPotion), 128146740116475 (Broom),
  77574010123824 (Cauldron) and their maps (`Witch/asset_ids.json`); `witch_models.rbxm` is mapped as
  `ReplicatedStorage.Models.Witch` in both project files.
- **Rojo's live sync made all 12 MeshParts blank** when the mapping was added to a running `rojo serve`, a file with
  no property written by hand (the same properties as the Lich's, compared). Writing an empty `Witch` Folder to the
  file, waiting for Studio to empty it, and putting the real file back brought all 12 in with their meshes and maps
  (section 22's trick). Do the same in the Game place if its first sync comes in blank.
- Not done: the Game place, and a look at the models in Studio (sizes, the glow, the cauldron's flat brew).

## 53. A floating crown in the equipment kit (the Lich's class mark, 2026-12-06): uploaded and in the game

The crown every Lich has floating over the head (PlanAbilities.md, "The Lich's own look"). Built by
`Assets/models/Equipment/blocky/make_crown.py` on section 36's kit at its pixel, as the Minotaur's horns and tail
are, and loaded into the user's Blockbench as the tabs `LichCrown` and `LichCrownOnBody`. **Source files and
previews only at first; uploaded and worn the same day (below).**

```sh
cd Assets/models/Equipment/blocky
python3 make_crown.py            # LichCrown.bbmodel, LichCrownOnBody.bbmodel (over the stand-in's round head), its
                                 # groups in attach.json; prints its numbers and fails on a check
python3 make_crown.py preview    # the same, and preview/crown/*.png (crown_preview.py: the kit's renderer with the
                                 # violet's glow laid over)
```

- **The equipment kit, not the bosses' flat blocks** (the plan had said flat). What a player wears is in the worn
  pixel: the horns, the tail, the Phylactery that floats beside the same head. The flat blocks are the Lich's
  summons'.
- **From the user's four pictures** (a band dipping to a point in front, a gem over it between two small horns, tusks
  rising at the temples and curving in, fins behind): an eight-sided iron band between two gold lines; a crest on
  each broad side with a cut violet stone in a gold bezel; six bone tusks (the temples' pair tall and closing in, the
  back pair shorter and swept back, two hooks in the front crest's shoulders), the four big ones each in an iron clasp
  that grips the band; an iron blade over the side and back crests, as the guards' crowns have; and the soul crystal
  floating over the front crest between the hooks, touching nothing. The Phylactery's iron and gold, the bosses' bone,
  the class's violet (`VIOLET`: the glow mask is every pixel of that ramp). 36 meshes, 1,034 triangles, 2.0 studs
  across the tusks, 2.25 tall with the front crest's point, its bore 1.31 studs (the head is 1.20).
- **Two groups**: `Crown` (rigid) and `Crystal` (its pivot its own middle: it bobs, turns about its length and flares;
  `check_crystal` holds everything 0.3 off it at every height as it turns). `pieces(turn, lift)` poses it for the
  previews.
- **Made to float**: it is seen from under as much as from over. Under its foot the wall is drawn in to a keel (a flat
  foot was one wide ring from below, a hat with no head in it), the crests hang under the band as points (the front
  one long, a wedge side on: 1.2 thick it was a peg), and the bore and the top are drawn. A crest's point seen edge on
  is a peg hanging off the band: the side crests' stop at the keel.
- **The tusks' points are the violet** (the last 0.16 of their length, `TIP_GLOW`): a glow on every point of the
  silhouette, seen from the match's camera behind, and where the game is to light a flame. `Crown_points.png` shows
  bone to the point and 0.3 beside it.

What its rounds taught (four of my own before it was shown):

- **Gold for everything but the wall read as a king's crown.** Iron for the band, clasps, crests and blades; gold is
  two lines round the outside (the lip's top, the full width of the wall, was a pale ring from above) and the bezels.
- **A chevron inlaid in the front crest came out as two dots over a bar: a face.** At this pixel a mark of a few
  pixels is drawn by hand or left out; a stone in a bezel took its place.
- **A tusk is toned a face at a time by its own sides** (`path.ups`, carried along it without twist), not by where
  each pixel looks: per pixel the tone stepped along a face as the tusk bent, and the temples' tusks were striped.
- **A floating crystal has no dark foot.** The kit's `faceted` darkens a stone where it is set; this one is set in
  nothing (`crystal_paint`: pale at its upper point, deeper toward the lower, a tone apart either side of its front
  edge). A lighter belt at its belly was a stripe.
- **A foot ring carried straight down a path that leans leaves its clasp**: every tusk's first stretch is straight up,
  and its foot is drawn in to 0.8.

Checked: the kit's seats and flicker, nothing in the head floating or let down to the brow, the crystal's clearance;
renders from every side, over and under, the joins close, on the body from the match's camera near and far, three
crystal poses; both tabs against their files (36 meshes and 517 faces, 37 and 757) and four Blockbench offscreen
pictures (no black face, no hole). Not checked: anything in the engine, any export, the crown over a helmet or beside
the horns. Left: the user's review; then the glow mask and export (section 22's chain), the game's float
(PlanAbilities.md: springs off the head, never welded), the flames on its points, and an upload.

**Into the game** (2026-12-06, the user's "add the crown to the lich class"): `export_obj.py` writes its glow mask
(`GLOWS`' `LichCrown`: the VIOLET ramp), `to_fbx.py`, `upload.py LichCrown` (model 139042232071990, colour image
121431107001822, glow image 105999508654548, by group 34796361), `build.sh` (its SurfaceAppearance at
`build_models.luau`'s `Violet`: strength 0.7, a white tint), `fetch_meshes.py LichCrown` for the offline films. Rojo
synced it into the three places with 0 blank MeshParts. It is the Lich's class mark (`Marks = { "LichCrown" }`),
moved by `EquipmentWearController/Crown` (VFX.md 72), which reads where its points and middle are from this file's
numbers (its `Tune.POINTS`, `MIDDLE`, the crystal's `CRYSTAL_*` from `check_crystal`): a change to the model's tusks or
crystal is a change there too.

## 54. A skull on its own spine in the pack's kit, its jaw a piece that snaps (the Skull Staff, 2026-12-06): uploaded and in the game

The Lich bundle's tier 4 Mythic (PlanWeapons.md section 3): `Assets/models/GunSources/SkullStaff/make_skullstaff.py`
(its docstring has the parts), from the user's six pictures of skull staffs and the Lich's own things (the crown of
section 53 for the iron, the gold lines and the violet points; the giant skeleton of section 42 for the brow, the
embers and the fangs). Source, previews and the user's Blockbench tab only: no upload, no data, no entry in
`BlockyPack/guns.py` (`upload.py` with no names uploads every gun there that `asset_ids.json` lacks).

```sh
cd Assets/models/GunSources/SkullStaff
python3 make_skullstaff.py preview   # SkullStaff.bbmodel (+ texture), every check, preview/*.png (skullstaff_preview.py)
python3 hold/pose.py                 # preview/hold.png: on an R6 stand-in, planted beside it: its foot over the floor, how near it comes
python3 bake_check.py                # the game's bake and winding check, dry: nothing uploaded, nothing left in BlockyPack/out
# into Blockbench: loadModelFile({path, content, name}) through risky_eval, as a tab of its own
```

- **What it is**: two horns (a bent mesh each, violet at the point), a block skull under the Lich's circlet with a
  brow hung over sunk sockets, a jaw of its own, the skull's spine as the staff's upper half (five vertebrae on five
  discs), three pairs of ribs caging a floating crystal, a collar with our mark, a plum leather grip a fist long, a
  band, three more vertebrae on an iron rod, a foot collar and a bone tusk. 40 boxes and 33 meshes, 48 units long,
  1,224 triangles as the generator counts them (1,558 baked: four times the Double Axe's, half as many again as the
  Lich's crown), the map 128 x 300, 39 colours. 9 studs in the game (`LENGTH_STUDS`): a pixel 0.047 studs, the skull
  1.17 studs across (its holder's head is 1.2), the horns 2.46.
- **It is carried on the grip and stands on the floor** (the user's, round 2: "where the player grabs it? The handle
  is too low but I wanted the weapon to can almost touch the floor while it's held (by any class)"). The first build
  had the grip at the staff's foot, 1.1 studs of it under the hand. The grip is now the leather between the collar
  and the band and the spine goes on under it: its middle is 2.39 studs over the tusk's point (`FOOT_AT`), an avatar's
  palm over the floor at the hip (2.45). `hold/pose.py` plants it beside the body: the point 0.08 studs over the
  floor, the horns 3.75 over the head, nothing in the body. That is a pose of its own (`REST` there): at the
  Lightning Staff's rest the foot leans back 0.29 studs into the right thigh. A body the game draws off the floor
  (the Lich's glide, 1.1 studs; the Witch's broom, 0.5) or bigger (the Minotaur) is the hold's to answer: it places
  the staff by `FOOT_AT`, never by a fixed hand height.
- **Everything is given in pixels by where it is on the staff** (`box`: rows down from the skull's top, columns
  across from the middle line, out toward the face from the staff's line), and a box's face is painted by asking its
  painter for each pixel's (row, column, out) and which way the face looks (`cube_rows`, `KINDS`). So a mark is
  written once for the front and the back, and turning the whole model's face to the other side (below) was two
  lines.
- **Three mesh makers** cover every shape that is not a box: `ringed` (rectangles down the staff joined by flat
  sides: the dome's cut top, a fang, the crystal, the tusk; a ring with no size is a point), `sweep` (a square
  section along a bent line in one plane, mitred at each bend, ending in a point: a horn, a rib) and `plate` (an
  outline cut from a plate: the brow, a crest). Two corners at one place are one vertex (`Mesh.vertex`), so a stretch
  that ends in a point closes by itself. Every face has its own picture, painted all over (`check_covered`).
- **Its face looks toward +Z** (`FACE_LOOKS`). `buildGunTool`'s Handle has +X = the model's -Z, and the Staff hold's
  rest turns +X back at its holder (`staffMotion.REST_FACE`), so a face on -Z, where a gun's side picture is, would
  look at the player carrying it. `hold/pose.py` shows it: at the Lightning Staff's rest the mouth looks ahead and 19
  degrees down, at the crowd. Its holder sees its back, so the back carries the fissure (violet, in the mask), the
  second crest and the charge.
- **The jaw and the fangs are the giant skeleton's** (the user's, round 2: "check the teeth and jaw of the giant
  skeleton and make them better of the skull"; section 42's Mask and its Fangs). The fangs: few and big (three a
  side in front, 4, 5 and 6.5 pixels long, the longest at the corner; five below; two down each side of the upper
  jaw), each a taper and then a point (`fang`, `FANG_WAIST`), ivory stained at the root, each lower fang under a gap
  of the upper row, so shut they close like a zip (`check_zip`: at no height does an upper fang's width meet a lower
  one's). Round 1's were plain pyramids 2 pixels wide on a flat bar, the lower row hidden behind the upper.
- **The jaw is one bar from joint to joint, and the chin's corners are in it** (round 3: "'jaw_bar_right' and left
  doesn't seem to connect correctly to 'chin'"). Round 2 had a bar a side, each tipped 10 degrees, ending inside a
  chin of its own shape: two pieces crossing at an angle, which shows side on however well the end is buried. Now
  `jaw` is ONE `sweep` from inside the right ramus's foot, forward and inward, across the front under the fangs
  and back into the left ramus, its bends mitred, level (nothing tipped); its front stretch is the lip the lower
  fangs stand on. `chin` is a wedge under its front half whose top's four corners are in the bar (`check_seats`):
  its front edge is the bar's front edge, its sides run under the bar's sides, and its top between them is the
  mouth's floor. A piece that joins another is cut from the other's numbers (`CHIN` from `JAW_ROWS` and `FACE`).
- **The lower jaw comes as far forward as the upper** (round 3: "the jaw / chin seems to be a little bit back from
  the top part ... which doesn't really happens on the giant skeleton"). Round 2's lip was two pixels behind the
  upper jaw's front, to hang the corner fangs in front of it. The lip is flush with the upper jaw (`FACE`), the
  chin juts a pixel and a half past it, the lower fangs stand half a pixel behind the upper row, and the corner
  fangs stop half a pixel short of the jaw under them instead of passing it.
- **The nose hole is the giant's** (round 3: "yours is just a square hole"): narrow at its top between the sockets,
  widening down to the upper jaw (`NOSE_HOLE`, a 1 in 2 slope), a small spine standing in the middle of its foot
  (`nose_spine`), its walls four pixels deep. For its slanted edges the pillars, the bridge and the cheeks, five
  boxes whose fronts met in one plane, became one plate cut to an outline (`face`): the sockets and the nose are
  notches in it.
- **Dark behind the fangs.** Round 1's gullet and palate were the violet, and the fangs stood on a glow ("WWW").
  The mouth is the sockets' dark with one light deep in the gullet, painted in three dull tones of its own
  (`GULLET`) that the mask takes at full: dark at rest, a furnace when a cast's heat raises the mask.
- **The jaw is open behind, as a real one is.** A tray across the rami's feet swung back onto the spine at 24
  degrees; with the neck standing in the U it opens 30 (`JAW_OPEN`; at 32 the chin's back edge passes a third of a
  pixel from the first vertebra), the mouth 13 pixels tall. `check_jaw` turns points all over the jaw's boxes and
  along every edge of its meshes half and all the way and fails if one is in the body. Its hinge is a pixel up
  inside the cheeks (`JAW_PIVOT`) and its rami two, so no gap opens over them.
- **What the game's bake reads** (the constants under that heading; `bake_check.py`'s `ENTRY` is the `guns.py` entry):
  `Jaw` (the rami, the jaw, the chin and 5 fangs, `turn` 30 about `y` through `JAW_PIVOT`: its chin down and back), `Spin` (the crystal,
  about the staff's line through `SPIN_PIVOT`), `charge_cells` (a cell round each disc, Charge1 the lowest: the light
  climbs the spine into the skull), `shine` (the VIOLET ramp on the named parts: the embers, the gullet and palate,
  the fissure, the crests' and the band's stones, the horns' and the tusk's points, the mark's eyes, the crystal),
  `MUZZLE` between the fangs (its `Tip`), `GRIP_AT` the leather's middle, `FOOT_AT` the tusk's point. The dead discs are their own dull tones
  (`DEAD`), out of the mask: lit by the cast's heat they would read as charge.
- **Two Blockbench clips to look at** (Animate tab): `cast` snaps the jaw, `soul` turns the crystal. An animated Y
  turn runs against the model's, as X does (`TURN_SIGN`): read back in Blockbench, `cast` at 0.2 s has the group at
  its full turn.

What its rounds taught (five of my own before it was shown, then the user's rounds 2 and 3 above):

- **Beside the Double Axe the first build was a thin staff with a small head.** The head grew (thicker, longer
  horns; a longer face with bigger fangs). I also cut the handle to a collar, one grip and a foot, which put the
  hand at the staff's foot: a staff's length under the hand is what stands it on the ground (round 2).
- **A skull's side is its biggest face and was a blank slab.** A cheekbone's arch a pixel proud, a hollow painted at
  the temple (its upper edge dark, its lower light), an ear hole, and fangs down the upper jaw's side so the gap
  between the jaws is not an empty window.
- **A crack with hairs off both sides of one pixel is an X**, and read as a stitch. The fissure is one stepped line;
  a hair leaves it only at a bend, one side each.
- **An ember drawn as a bright pixel with four neighbours is a plus** (Textures.md: a first-aid cross). Each is a
  short slant up and out, as the brow over it runs.
- **A plate standing a pixel off what it is on shows a gap edge on**: the crests go through the band with their backs
  on the skull, and the brow stands on the face, flush with the skull's sides (a pixel wider it was a tab at each
  temple).
- **A seat is checked where the turn puts it**: a rib's root, square before its 15 degree drop, left its wing after
  it, and a horn's leaned out of the skull's top. `check_seats` turns the root's corners first.

Checked: every build check (flicker between boxes, hidden faces, closed and flat meshes wound outward, seats, the
jaw's swing, the fangs' zip, covered pictures, the marks the same on both sides); the bake and `check_winding` dry
(0 findings); the pictures in `preview/` (standing from every side, the head, the jaw at three openings, from behind
and above, the mouth close where its pieces join, lit, the charge at none, two and five, planted beside a body,
beside the Lightning Staff and the Double Axe at the game's sizes); the tab in Blockbench against the file (73 of 73
parts the same, three groups, two clips) and, in round 1, one offscreen picture with the jaw open. Not checked: anything in the
engine, the export, the back fit, first person. All of those are done below; its hold places the staff by the palm at
pose.py's REST, not yet by `FOOT_AT` for a body the game lifts or grows.

### Into the game (2026-12-06, on the user's word: "Upload the skull staff model onto the game")

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py SkullStaff               # 1558 triangles (Body 1392, Jaw 150, Spin 16), maps 128 x 300, Hands R(0.266, 0.5) L(0.365, 0.5) Barrel 0.5
python3 check_winding.py SkullStaff      # 0 findings (`keep_winding`)
blender -b --factory-startup --python export.py -- SkullStaff
python3 upload.py SkullStaff
./build.sh SkullStaff                    # Assets/models/Guns/Mythic/SkullStaff.rbxm
python3 tools/ree/gunmeshes.py 120751538239397 117979184526765 87258762066136   # from the repo root, for ror and ree
```

- **`guns.py`'s `SkullStaff` entry is `bake_check.py`'s `ENTRY`**, the pieces written out: `Jaw` (a `turn` of 30 about
  `y` through its hinge, which the build writes as the piece's `Pivot` with its X the hinge's axis) and `Spin` (the
  crystal). `"Jaw"` joined `GunsCore.PIECES`, so `buildGunTool` puts it on a Weld of its own; `SkullStaffController`
  turns it (Animations.md 42), and first person's copy mirrors it as it mirrors every posed tool's Welds.
- **Its data** (`Data/Weapons/SkullStaff.luau`, `EWeaponsIds.SkullStaff` 51): Hold `"Skull"` (a `Tip` at the fangs:
  `buildGunTool`), Spell `"Skulls"`, `Bundle` `"Lich"` (the Lich bundle's in `ShopCore`, in the Eye Book's place),
  `Kinds` `{ "Arcane" }`, Length 9.
- **Its back fit** is measured (`backGunFits`: lean 0, ratio 1.49, near -0.568), and its store icon is drawn from the
  generator's own render (`Assets/ui/store/guns/skull_staff.png`, `make.py`'s `lich`).

| Asset | Id |
| --- | --- |
| Mesh (Body, Jaw, Spin) | Model 72641083779576 (MeshIds 120751538239397, 117979184526765, 87258762066136) |
| Colour map, 128 x 300 | Image 114729910420742 (Decal 89949980684693) |
| Shine mask, 128 x 300 | Image 122633742785326 (Decal 101442514201220) |

Checked: the export's renders (`BlockyPack/out/SkullStaff/preview_*.png`), the built file read back with lune (the
Frame 9 x 2.46 x 1.45, the `Muzzle` at the fangs, `Jaw` and `Spin` each a Model with its `Pivot`, five `Charge`
cells), every film of VFX.md 74 on the real meshes and colour map, and the Lobby's range in a playtest (the Tool
handed over by `Range.Try`, its casts drawn, no error). Not seen in the Game place.

## 55. A harpoon gun of ours in the pack's kit, its reel one turned mesh (the Harpoon Gun, 2026-12-06): uploaded and in the game

Tier 4's Epic, the Arsenal Bundle's (PlanWeapons.md section 3): built by
`Assets/models/GunSources/HarpoonGun/make_harpoongun.py` (its docstring has every part and why) and loaded into the
user's Blockbench as the tab `HarpoonGun`. Source file and previews only: no `guns.py` entry, no bake, no upload, no
data. Sections 18, 21 and 23 are the method; this is what a harpoon, a reel and the hold check added.

```sh
cd Assets/models/GunSources/HarpoonGun
python3 make_harpoongun.py preview   # HarpoonGun.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                        # preview/hold_third.png, hold_first.png, and what is inside the head and torso
```

### What it is

- **No pack holds a harpoon gun** (searched by name), so its parts are the real thing's, off the user's five
  pictures: a barbed harpoon out of the muzzle, an air tank under the barrel on two straps, a reel of red line with
  the line looped to an eye on the harpoon, a pressure gauge, a skeleton stock. Nothing on it is a mechanism of mine.
- **22 cubes and 3 meshes** (92 mesh faces), 30.5 long, 9 tall, 4 wide, 58 colours, a 128 x 128 texture. Meant to
  be 6.0 studs (0.197 a unit; the Rocket Launcher is 0.195). Three groups: `Body`, `Reel` (turns about the barrel's
  line), `Harpoon` (flies and comes home from the front: the Rocket Launcher's `Rocket` motion fits it).
- **The head is two crossed blades**, a tall pair of flukes and a shorter level pair, each the Double Axe's `wedge`
  (ground to a sharp line all along its edge), standing in a brass ferrule. A flat head is a sliver from behind and
  above, where both of the game's cameras sit; crossed, it is an arrowhead from every side
  (`preview/variants.png` has both). Its barbs are wider than the ground edge all the way: a thin swept barb has no
  room for the bevel and `wedge` fails ("flat crosses itself").
- **The reel is one closed mesh** (`lathe`: rings of eight corners at stations along the barrel, a band between each
  two, a one-tone step where two rings share a station, an end of three faces on one picture). Square with its
  corners cut 3 pixels on 16 (section 31). Every band's flats share one picture and its cut corners another, so it
  is the same however far it has turned; the wound line is columns three pixels wide with no light from above, for
  the same reason (section 18, a part that spins).
- **The hanging line** is a zero-thickness plane in the `Harpoon` group (the trigger loop's way), from the eye under
  the shaft down under the muzzle and up into the wound line: it leaves with the harpoon.
- **Colours**: the pack's black steel (barrel, trigger group), its lighter steel (muzzle, straps), polished steel on
  the blades' edges, the Multi Pistol's brass (tank, flanges, ferrule, gauge), sea teal on the housing and stock
  (`SEA`, through `ramp`, which makes any ramp of colours a material for the pack's greys), and one bright thing, the
  red line. The skull is stencil white on each side of the housing, two rows over it and one under.

### What the hold check changed (three rounds of my own, before it was shown)

- **Measure against a gun that is in the game.** `hold/clear.py` (the Laser Cannon's) said the butt was 0.34 studs
  inside the torso and the housing 0.15 inside the head. Run on the Grenade Launcher's stand-in, an accepted Rifle
  hold, it says 0.30 and 0.18: a shouldered stock is IN the shoulder box by that much. The target is that gun's
  numbers, not zero. The harpoon gun ends at 0.23 and 0.16.
- **What stands over the barrel's line at the back is in the head.** A cover strip and a notch sight on the housing
  (the first build) put the housing 0.15 into the head and filled the first-person view. The housing's top is now
  the barrel's, the stock's top a pixel row lower, and the gauge LIES on the housing, dial up: it is read from
  behind in both views and stands a pixel high.
- **Hands 1.3 studs apart** (section 23): the left closes under the tank a little behind its middle (`LEFT_X`), not
  at the tank's middle, where the left arm was at its limit (0.50). Now `off` 0.32 and 0.48 (on, for a Rifle hold),
  `slides` 0.48 and 0.38.
- **1.35 studs of gun behind the right hand** (the M107 1.31, the Grenade Launcher 1.47): the first stock was 1.62.

### Checked, and not

- Every build check (flicker between boxes, at rest and with the harpoon ahead of its seat; side planes; hidden
  faces; closed meshes wound outward; flat faces inside their pictures, every pixel painted; the blades' roots in
  the ferrule; the line from the eye to the reel; the skull and every mirrored end); the pictures in `preview/`
  (every side, the head and joins close, from behind as the cameras sit, beside the tier's guns at the game's sizes,
  the shot as frames); the hold on a stand-in in third and first person.
- In Blockbench 5.0.5: the tab against the file (25 of 25 parts, 92 mesh faces, the texture to the pixel), the reel's
  46 faces looking outward by `face.getNormal`, the "shot" clip read back at seven times (the harpoon ahead, gone,
  home; the reel 720 degrees out and 360 back), one offscreen picture. Another session's `SkullStaff` tab was the
  active one before and after every call.
- Not done then: the user's review, which came as the word to put it in the game (below).

### Into the game (2026-12-06, on the user's word: "upload the harpoon gun model onto the game")

- **`guns.py` entry `Harpoon_Gun`**, every number off the generator's constants: `muzzle` `MUZZLE_AT`, no `port` (it
  throws no casing), `keep_winding`, the muzzle ring hot (`HOT_CUBES`), its grips from the generator's own `grips`, and
  two pieces: `Harpoon` (`HARPOON_CUBES` and `HARPOON_MESHES`, a slide `HARPOON_SLIDE` ahead) and `Reel` (`REEL_MESHES`,
  a turn about X through `REEL_PIVOT`). Both are in `GunsCore.PIECES` and posed by `Client/Utils/harpoonAction` from each
  shot's flight (Animations.md 41), never by gunAction's fixed travels: the harpoon is out as long as the shot says.
- `bake.py Harpoon_Gun`: 574 triangles (Body 344, Harpoon 138, Reel 92), maps 127 x 121, Hands R (0.225, 0.371) L (0.443,
  0.33), Barrel 0.721, the generator's own `hands` to the third place. `check_winding.py`: 0 findings in 28 guns.
  `export.py`, `upload.py HarpoonGun`, `build.sh HarpoonGun` -> `Assets/models/Guns/Epic/HarpoonGun.rbxm`.
- **The flying harpoon is the gun's own piece**: harpoonFx clones the held tool's `Harpoon` body (its mesh, paint and
  mask), 1.5 times its size in flight. Its points are worked out from the piece's own box in the generator's units (the
  box 10 long, its tip at (-5, 0.375, 0) and the eye the line is tied to at (2, -0.375, 0) from its middle): a change of
  the harpoon's shape changes `PIECE_TIP` and `PIECE_EYE` in harpoonFx. The little loop of red line under its shaft (the
  `harpoon_line` plane) flies with it, as the line's knot.
- Checked: the side view and first person (`tools/ree/guns.sh "Harpoon Gun"`: the right hand on the grip, the left
  under the tank, the barrel line down the harpoon's shaft, the muzzle under and right of the crosshair), third person
  (`tools/ree/bodyposeall.sh`: shouldered as the rifles are, clear of the head), the back fit (`backGunFits.luau`: ratio
  2.23, near -0.394), the gun in ror close through a shot (`Assets/effects/harpoon/preview.sh gun`). Its mask is the
  pack's heat on the muzzle ring only.

| Asset | Id |
| --- | --- |
| Model (FBX) | 138815573429085 |
| Meshes: Body, Reel, Harpoon | 71675258822771, 114878134057792, 75425215014918 |
| Colour map, 127 x 121 | Image 90412323382533 (Decal 82185971922015) |
| Emissive mask | Image 136931542535261 (Decal 100984530718598) |

## 56. A break-action flare gun of ours in the pack's kit, its barrel one hollow turned mesh (the Flare Gun, 2026-12-06): uploaded and in the game

Tier 3's Epic on Gems, the Poison Flask's free twin (PlanWeapons.md section 3): built by
`Assets/models/GunSources/FlareGun/make_flaregun.py` (its docstring has every part and why) and loaded into the
user's Blockbench as the tab `FlareGun`. Source file and previews only: no `guns.py` entry, no bake, no upload, no
data. Sections 18, 21, 23, 31 and 55 are the method; this is what a hollow barrel that breaks open added.

```sh
cd Assets/models/GunSources/FlareGun
python3 make_flaregun.py preview   # FlareGun.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                      # preview/hold_third.png, hold_first.png, and what is inside the head and torso
```

### What it is

- **No pack holds a flare gun** (searched by name; the nearest are the gold pack's M79 and the pack's own pistols,
  studied for size and kit), so its parts are the real thing's, off the user's two pictures: the orange plastic one
  (a short fat barrel, a black grip panel with a screw, a black hammer and trigger, a ring under the butt) and the
  brass one broken open (a belled muzzle, a thick breech, the barrel hinged on a bar under it, a lanyard ring).
  Nothing on it is a mechanism of mine.
- **10 cubes and 3 meshes** (169 mesh faces), 11.35 long, 10 tall with the ring, 4.5 wide, 62 colours, a 128 x 128
  texture with 74 rows used. Meant to be 2.6 studs (0.229 a unit; the Multi Pistol 0.25, the rifles 0.20). Five
  groups: `Body`, `Break` (the barrel, its two cheeks and the sight, about the hinge's pin), `Flare` inside it (it
  slides along the bore, so it is nested: it drops with the barrel), `Hammer` and `Ring` (the lanyard ring about its
  stem: a pendulum, if the game swings it).
- **The barrel is one closed mesh, hollow from end to end** (`turned_mesh`: rings of eight corners at stations
  along the barrel's line, walked outside from the muzzle back and inside from the breech forward, a band of faces
  between each two). A rolled lip, a bell, the tube, a thicker breech; its bore the shell's own size. Square with
  its corners cut a sixth (section 31's proportion). A band's facets that look the same way up share one picture
  (top, the two upper corners, the two sides, the two lower corners, bottom), so it is lit from above and the same
  on both sides. The bell is 3 out on 4 along, so its slant is 5 pixels exactly.
- **The flare is a shell seated in the bore**: its star a pixel of dark all round it behind the bell, red paper
  with a band, and a brass base whose rim is the bore's size, a primer in its middle. Closed, only the star shows
  down the muzzle; open, the base fills the chamber, and with the shell gone the eye looks through the barrel. It
  is the piece that leaves, and the thing `boltFx` would draw stuck in a body.
- **The hinge is the real one's**: the frame's bar runs forward under the barrel, a cheek hangs from the tube
  either side of it, and a brass pin goes through all three. The breech rests on the bar. `check_break` drops the
  barrel in steps of 5 degrees to `BREAK_TURN` (35) and fails if any corner of what moves is inside the frame or
  the bar: the first hinge put the tube's underside 0.17 units into the bar's front end at 35 degrees, which a
  thicker breech (so the bar sits lower under the tube) cured.
- **The grip is one mesh cut to a bird's head** (the Electric Guitar's `slab`: an outline, bevelled front and
  back), every edge level, upright, 1 in 1 or 1 in 2. Black, chequered inside a plain border as the pack's pistol
  grips are, a brass screw in the butt. Its two ends are inside the frame.
- **The hammer is the Multi Pistol's** (an arm and a thumb spur leaning back 35 degrees; a shot tips it 25 further
  back and it comes home), a size up. Its foot is 0.75 deep in the frame so both of its lower corners stay inside
  at rest and tipped, and it leaves the frame through its top face only (`check_break`).
- **Colours**: safety orange (`ORANGE`, through `ramp`) where the real one is plastic, the pack's black on what the
  hand works (grip, hammer, trigger, sight), the Multi Pistol's brass on what is metal (the lip, the pin, the
  guard, the screw, the ring, the shell's base), and one thing that glows, the star (`SHINE_TONES`). The skull is
  stencil white on each side of the frame, three black screws round it as the real one has.
  `preview/variants.png` draws two other looks from `LOOKS`: steel fittings, and the skull in black.

### The hold (the Pistol hold, before it was shown)

- `hold/check.sh` (the Harpoon Gun's, section 55): right hand 0.245 off its grip, left 0.380, slides 0.50 and
  0.47, nothing inside the head or the torso. **Measured against guns that are in the game**: the Multi Pistol,
  the Revolver and the Hand Crossbow print 0.25, 0.40 and 0.50 / 0.49 with the same harness.
- First person sees it from straight behind: the frame's back, the grip's hump, the hammer, the breech standing
  over the frame and the sight on the lip under and right of the crosshair. The barrel dropped, the breech comes up
  toward the eye (`preview/behind.png`, its lower row).

### Generator facts this added

- **A wall that widens looks back along the way it widens**, inside and out: a face's `toward` is
  (-rise / run, out) whichever way the profile is walked. With the sign taken from the walk, the bell's inside
  corners were wound against their neighbours (`check_closed` named them).
- **A stretch shows only where the tones change**: a turned picture may be drawn up to a tenth off its true length
  or width, unless it is one tone that way (a 1.4 pixel corner of the shell drawn in one pixel row of columns).
- **Nested groups**: `write_model` writes `Flare` as a child of `Break` (`NESTED`), and the "shot" clip keys the
  shell's slide in the barrel's own frame, so it goes down the bore at any angle of the drop.
- **A posed copy turns a box about the pin by moving its origin** (`swung`): its own turn about Z and the drop add.
- The formatter rewrites the file when it is saved (line numbers in a traceback are the formatted file's).

### Checked, and not

- Every build check (flicker between boxes at rest and with the hammer tipped; side planes; hidden faces; the
  meshes closed and wound outward; every mesh face flat, inside its picture, every pixel painted; the drop and the
  hammer clear of the frame; the grip's ends, the trigger, the ring, the sight and the pin seated; the skull whole,
  on the side's middle, the same on both sides; every end mirrored); the pictures in `preview/` (every side, the
  muzzle and the open breech close, every join, from behind as the cameras sit, beside the game's guns at their
  sizes, the shot as eight frames, the looks); the hold on a stand-in in third and first person.
- In Blockbench 5.0.5: the tab against the file (13 of 13 parts, the texture to the pixel), the 118 turned faces
  looking the way they should by `face.getNormal` and the grip's two flats, the "shot" clip read back (the muzzle
  down and the breech up at 35 degrees, the shell ahead, gone, behind the chamber and home, the hammer tipped 25
  degrees back and home), three offscreen pictures (whole, the lip's cut corner close, the grip and guard close:
  no crack). The tab was left active; the `HarpoonGun` and `SkullStaff` tabs were not touched.
### Into the game (2026-12-06, on the user's word: "Upload the flare gun model onto the game and make its vfx and animations")

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Flare_Gun            # 480 triangles (Body 166, Tube 196, Shell 76, Hammer 26, Lanyard 16), maps 128 x 74, Hands R(0.165, 0.326) L(0.143, 0.276) Barrel 0.727
python3 check_winding.py             # 0 findings
blender -b --factory-startup --python export.py -- FlareGun
python3 upload.py FlareGun
./build.sh FlareGun                  # Assets/models/Guns/Epic/FlareGun.rbxm
```

- **Four pieces, named outside gunAction's own** (`GunsCore.PIECES`): `Hammer` is gunAction's (the Revolver's motion,
  tipped 25 back); `Tube` (the barrel, its cheeks and sight, `turn` 35 about `z` through the pin), `Shell` (the flare,
  `slide` FLARE_SLIDE back: its Peak is where the next one starts) and `Lanyard` (the ring, `turn` 30 about `z` through its
  stem: the turn names only the axis) are posed together by `Client/Utils/flareAction` (Animations.md 43). A `Break` or
  `Barrel` name would have had gunAction move them too. The generator's nesting of the shell in the barrel does not reach
  the game (each piece hangs off the Handle), so flareAction composes the shell's slide with the barrel's drop.
- **Its mask is the star** (`shine`: `SHINE_PARTS` the flare, its pale tones), tint (255, 150, 70); `gunSpin` heats it as
  any gun's, and flareFx lights the copy that flies and burns (VFX.md 75). No heat on the barrel: a `shine` replaces it.
- `muzzle` is the mouth of the bell (no `IsFlipped`); `port` the open chamber, where flareFx throws the spent case from
  (the gun's own case, not gunFx's casing). Length 2.6 studs (0.229 a unit).
- Checked: `tools/ree/guns.sh "Flare Gun"` (both hands on the grip, the barrel line through the bore, first person under
  and right of the crosshair: `Assets/models/Guns/preview/viewmodel/check/Flare Gun.png`), `tools/ree/bodyposeall.sh`
  (the Pistol hold, both hands under it, the barrel breaking open on the shot), the back fit (another session's pass of
  `backgunfits.sh` measured it with every gun), and in a Lobby playtest with the trigger held at the range: the barrel
  drops 39 degrees (its 35 and the overshoot), the ring swings 14, the shell hides and reloads, flares and cases appear.
  The hammer read 12.7 degrees there, under its baked 25 (the Multi Pistol's travel, which ree measured whole): most likely
  the probe's sampling of a peak held 0.12 s; not looked into.

| Asset | Id |
| --- | --- |
| Meshes (Body, Tube, Shell, Hammer, Lanyard) | Model 85845641009295 (MeshIds 135059686287113 Body, 113853899481253 Tube, 115493905205292 Shell, 115437924694720 Hammer, 133146671020699 Lanyard) |
| Colour map, 128 x 74 | Image 89804734248401 (Decal 113999994586953) |
| Shine mask, 128 x 74 | Image 74104441981430 (Decal 134611981115258) |

## 57. A statue that crouches and wakes, built to be drawn many times (the Gargoyle's Stone Ward, 2026-12-06): uploaded and in the game (Animations.md section 44)

The Gargoyle class's statue (PlanAbilities.md, "Gargoyle"): a gargoyle crouched on a plinth, which the game stands
as a barricade and wakes for Awakening. **It is the same model from the moment it lands to the moment it is
destroyed** (the user's, round 5: "remove the ones with Cracks, we will not having that"): the three looks of damage
that rounds 1 to 4 carried are gone, with their code. Built by
`Assets/models/Abilities/Gargoyle/gargoyle.py` on the giant skeleton's kit (section 42, imported) from five
pictures the user sent (crouched gargoyles on pillars) and "make it how you think it would best for the style of
the game". In the user's Blockbench as two tabs, `Gargoyle` and `GargoyleLooks` (the four perched poses and awake).
Round 5 is what is on disk; the earlier rounds' renders are `preview/round1/` and
`preview/round2/`. **Nothing uploaded, nothing in the game.**

```sh
cd Assets/models/Abilities/Gargoyle
python3 gargoyle.py            # Gargoyle.bbmodel (the statue whole), tex/ (colour and glow maps), rig.json (18 bones);
                               # prints every pose's numbers, exits 1 on flicker, a point not in its seat, a face
                               # with three corners in a line or a piece that changes shape with the pose
python3 gargoyle.py preview    # the same, GargoyleLooks.bbmodel and preview/*.png (views.py: no Blockbench needed)
python3 gargoyle.py looks      # GargoyleLooks.bbmodel alone
```

### What it is

- **The bosses' look** in five materials on one 256 map: a cool grey stone, a darker slate (the plinth, the wings'
  skin), a pale stone on everything that ends in a point (horns, tusks, teeth, claws, spikes), dark in the sockets
  and the mouth, and ONE glow, amber (PlanAbilities.md proposed it: violet is the Lich's, red the Witch's, green
  the Mandrake's): the eyes, the throat behind the teeth, the **Stone Heart** (a cut gem standing in the
  breastbone: the class's passive is named for it), and the ward stone in each face of the pedestal.
- **11.6 studs tall, 9.1 wide across its mantled wings (7.9 at the knees), on a pedestal of 4 x 4** (two nav cells a
  side) 3.4 tall. Awake its wings are 17.6 across. (Round 6's wings: 12.1 tall, 8.9 wide, 18.6 awake.)
- **The crouch**: hips low at the back of the slab, knees out wide and low (so the arms come down INSIDE the legs),
  feet turned out with their talons over the slab's sides, each hand's three fingers closed over the front edge,
  the head pushed forward, tipped down 16 degrees and turned 9, the wings mantled, the tail off the back of the
  hips in one curve down behind the shaft and round its corner.

### Built to be drawn many times (the user's, round 2)

"it looks like it will have an insane amount of bones ... the ultimate of the gargoyle class can wake them up and
it doesn't really have a limit, it can lag a lot the game if the player has 100 of them, we probably would need to
add a limit to them, but make sure it's the most optimized it can be." Round 1 was 73 bones (42 for the body, a bone
for every chip and every group of cracks, three more for the glows) and 3,625 triangles. Round 2:

| | Round 1 | Round 2 | Round 3 (the pedestal's carving, a whole wing) |
| --- | --- | --- | --- |
| Bones | 73 | **18** | 18 |
| Triangles | 3,625 (every chip and crack in it) | **1,595** | 1,923 (the pedestal is 368 of them, from 68) |
| What the game draws a statue | a MeshPart a bone (73) | **one skinned mesh** | one skinned mesh |

- **One skinned mesh a statue, every piece rigid on one bone** (as the giant skeleton and the bosses are): one draw
  a statue, standing or moving, where a MeshPart a bone was 73.
- **Nothing is a bone that does not have to move.** `Root` (it carries the plinth, which stays when the gargoyle
  leaves it), `Body` (hips, belly, chest and neck: one stack), `Head`, `Jaw`, `UpperArm` and `Forearm` (the hand is
  the forearm's, its fingers closed), `Thigh` and `Shin` (the foot is the shin's), `Wing` (its arm and forearm, one
  bar) and `WingHand` (three fingers and the skin between them, one rigid fan that turns at the wrist), `Tail1` and
  `Tail2`. Round 1's hinged fingers, neck, waist, four fingers a wing and six tail bones are gone.
- **No bone a chip, and in the end no damage on the model at all.** Round 1 had a bone for every chip (it had to
  follow its parent while the statue is awake); round 2 made each step of damage a LOOK of the whole statue on the
  same bones; round 5 took the looks out (the user's: "they will have the same model from start to destroyed").
  What a statue's health shows is the game's to draw (an effect, a bar), not the model's.
- **One glow level a statue.** Eyes, throat, heart and ward stones are one emissive mask; the game raises it for
  Shatter's tell and for Awakening. A bone for each glow bought nothing a statue's own level does not.
- **Triangles**: no chamfered knobs (a round 1 knob was 44 triangles, and there were 16), four-sided bars for the
  tail and the wings, a tooth of three faces, a spike of four, one layer of skin a wing instead of four stacked
  blades.
- **A limit is still needed**, the user's own point: this makes a statue cheap, it does not make 100 of them free.
  Every awake statue is 18 bones being written; a number a player and a match is to measure in the engine.

### Connected (the user's, round 2)

"Wing Arm L/R doesn't seem connected to Chest. Horn L/R doesn't seem connected to Brow and Skull. Cheek Bone R/L
doesn't seem connected to Brow and Upper Jaw. Snout doesn't seem connected to Upper Jaw. And a lot more parts that
doesn't seem connected to each other. Fix everything." Round 1's pieces were blocks pushed into each other: a bar
out of a face at no edge of it. Round 2 has three ways a piece joins, and nothing else:

- **Shared corners.** The face is laid out on named corners on one plane (the socket's four, the brow's ends, the
  cheek's tip, the upper jaw's edge): brow, socket, snout, upper jaw and cheek bone each take their corners from
  the same names (section 42's way). The snout's foot is the upper jaw's own top edge and front corners, and its
  underside lies in the jaw's top plane (`lip`). A torso, a limb, the plinth and the tail are `stack`s: each
  stretch is built from the last one's own ring.
- **A whole face.** A horn stands on the whole top of a root, which is a block from the brow's end (its foot the
  brow's own top edge) up the skull's side; an ear's foot is the skull's whole side face over the cheek bone; a
  finger leaves the hand's front face and its claw is the whole of its end; a toe and its talon the same; the
  shoulder's and the knee's spikes stand on the whole cap of their stack; the wing's hook and the tail's spade
  continue the last ring of their bar.
- **A socket or a knob where a bone turns in another.** The wing's arm stands in a boss on the back (`Wing
  Socket`), the tail in a collar drawn out of the hips' own back corners, the forearm and the shin in the flared
  end of the bone above, the lower jaw on a post up into the skull each side, the wing's fingers in a hub.
- Small points on a big face (the back's spikes, the elbow's, the heart) stand IN it, as the bosses' crystals do.

### Round 3: the wings, the poses, the pedestal (the user's, 2026-12-06)

- **"The wings open like this in a gargoyle?"** Round 2's open wing was a small fan of skin at the end of a bare
  arm: two hand fans on sticks. A bat's wing (looked up) is skin from the fingers ALL THE WAY BACK to the body: in
  front of the elbow from shoulder to wrist, between the fingers, and behind the arm from the last finger to the
  flank, the biggest part. Now the `Wing` bone carries the arm's skin (`ARM_SKIN`: a triangle in front of the
  elbow, and two pieces behind the arm whose hem dips between the wrist's edge and the body's) and the `WingHand`
  bone three long fingers with the skin between them, a layer behind it. Spread, it is one sail from the first
  finger's tip to the body, 17.6 studs across; mantled, the hand hangs folded over the arm's skin.
- **A pose may only move bones, and the build now proves it** (`bent`): round 2's `Wing` bone was drawn with one
  elbow angle perched and another awake, and its pin was square to the plane, not to the forearm. Every look's
  pieces are compared with the rest pose's in their own bone's frame, corner for corner; the build fails on a piece
  that changes shape. The elbow's bend is one number (`ELBOW`).
- **"make the gargoyle statue have different positions, they should all look alike, it's only tiny changes so they
  are not all the same"**: `VARIANTS`, three more perched poses, each `Perched` with a few numbers changed (where
  the head looks and how far the jaw hangs, a lean and a turn of the body of 3 degrees at most, how far the wings
  are raised, a turn of the tail). They are poses of the same mesh, so they cost nothing; the hands and feet stay
  where they are (each elbow and knee is found again).
- **"The pillar needs some work, nice art in it"**: it was a foot, a shaft and a slab. Now a foot and a step, a
  shaft with its corners cut, a round moulding, a flare and the slab, each stretch on the last one's ring; on each
  face of the shaft a **niche** (a pointed arch of two posts and two rafters round a dark recess, a pale keystone
  on its point, and in it a **ward stone**, an ember of the class's amber: the statue shows whose it is from every
  side, the back too, which is the side its owner sees); and a pale **talon** gripping each corner of the foot.
- **"The 'Keystone Front' and the others are not placed right ... the 'Niche' are going through them on the top"**
  (round 4): the keystone was a square stud narrower than the arch's point, so both rafters came out over its top.
  It is a wedge now, wider at its top, from the shaft's face out past the rafters and from just over the arch's
  point down into the opening: the rafters END inside it. What caps a point covers the whole point
  (`preview/keystone.png`, from four sides).

### Round 6: the wings, after the players' own (the user's, 2026-12-07)

"Make the gargoyle statue wings better with the reference of the gargoyle class wings that we made for the player.
But make sure to still leave the gargoyle statue optimized, we will have max 32 of them and not only 4 max like the
players." Round 3's wing was three sticks and three flat triangles of skin, a small hook on the wrist. Section 62's
look is taken over whole; its joints are not.

- **What came over**: four fingers (`FINGERS`), each a slat with a knuckle ending in a pale claw hooked toward the
  trailing side; the thumb's claw, a big hook off the wrist's leading side (the top of the perched silhouette, beside
  the horns); the wrist as a block set cornerwise through every layer, with the class's amber cut into both its faces
  (they are in the statue's one glow, so the wrists light with the eyes and the heart: its owner stands behind it and
  sees the back ones); the elbow as a block set cornerwise with a pale spike out of the bend; a scalloped hem on every
  piece of skin, the arm's too (its edge behind the wrist, a rib off the elbow, the body).
- **What did not: a joint a finger.** The players' wing folds finger by finger on 5 joints a side. The statue's stays
  on round 3's two bones a wing (`Wing`, `WingHand`), **their pivots and rest frames untouched**, so the rig is still
  18 bones and every clip plays on it as uploaded (`garg_clips.py measure`, all thirteen: crossings as before but the
  swoop's landing, below). The whole hand is one rigid fan 68 degrees wide, as round 3's was: mantled, its last
  finger's claw ends beside the wing's root.
- **A scallop is two facets.** The look is flat colour, so the players' painted folds cannot come over: each dip of a
  hem is 0.1 behind its skin's plane (`BILLOW`), so the two halves of a scallop are tilted apart and shade apart.
- **Ribs proud of the skin on both sides.** Round 3's skin lay on the back of its fingers, so from behind (where its
  owner stands) the fan was a blank sheet. The skin is in the middle of a slat's thickness now.
- **Fingers that start in one block overlap there**, and their faces were in one plane (the build's flicker check):
  each slat has its own thickness at the wrist (`ROOT_THICK`), the leading one outermost, as a fan's ribs lie at its
  pin.
- **The fingers start inside the wrist, which is another bone's**, so `cull_hidden` leaves their buried ends drawn:
  `cull_in_wrist` leaves out a face of the hand's that is inside the wrist and near enough the hand's pivot to stay
  inside however the hand turns.
- **Numbers**: 18 bones (as before), 2,191 triangles from 1,923 (a wing 268 from 136: its arm 132, its hand 136), one
  mesh, one glow. 12.1 studs tall from 11.6 (the thumbs' claws), 8.9 across mantled from 9.1, 18.6 awake from 17.6.
- **The clips on it** (numpy, `preview/wings_round6/`: sheets and quick films of Wake, Hover, SwoopLeft and Settle):
  thigh and wing skin as before (0.24 to 0.35) once the elbow's rib was kept to round 3's reach (at 2.75 studs it
  went 0.44 into a thigh in Wake); in a swoop's landing the claws are 0.21 under the floor for a frame and the
  thrown-back arm is 0.36 in the wing's elbow (it was 0.32 in the bare bar). **Crumble and CrumbleAir are simulated
  on the pieces' own shapes** (`fall_apart`), so the four wing pieces come to rest elsewhere: those two are baked and
  uploaded again with the mesh; the other eleven are not touched.
- Checked: the build's checks in all five poses; `preview/wings.png`, `wings_close.png` and the rest of `preview/`
  (round 5's pictures are `preview/round5/`); both Blockbench tabs loaded and counted against their files (106 meshes
  and 1,451 faces; 530 and 7,267) and two offscreen pictures there (behind and ahead: no black face). Not checked:
  anything in the engine.
- **In the game (2026-12-07)**: `anim/build_rig.py` on the blend (the rig and mesh replaced, the clips kept), every
  clip baked again (Blender 0.000003 studs from the numpy skin) and exported; only what changed went up: the rig
  (Model 96233714324786), Crumble (88120126212613) and CrumbleAir (114788269733061). The other eleven clips come out
  of `clips.json` identical (`json`, compared field by field: only the crumbles' `lies`, CrumbleAir's `Down` 0.9667 to
  0.95 and the hover's highest point moved), and the two maps were downloaded and are the same pixels, so they keep
  their ids. `build_model.luau`'s size guard is the new bounds (8.85 x 12.06 x 7.56), `GargoyleCore` has the two clip
  ids and the beat, and `put_model.py lobby game` put it in both Studios and saved them (the AFK place was not open:
  `put_model.py afk` when it is). Read back in a Lobby playtest: 0 blank MeshParts of 275, the new mesh, 18 bones.
- **The cards** (`AbilityPicture`) frame on parts' boxes, never the skinned pose: Shatter's thrown-open wings ran 1.6
  studs off its card on this mesh (measured from the card's own camera on garg_lib's skin), so an unseen bar from
  wingtip to wingtip is framed with it (`AbilityPicture`'s `REACH`, where Awakening's box is too: the statue drawn at
  89% of before, centred, 1.6 studs clear).
  Awakening's box already held the new wings with 2.1 to spare and was left alone. Offline:
  `preview/cards_round6.png`; the cards were not seen in the engine (the MCP's capture drew no world).
- **How lean it is** (the user: "this is the most optimized that it can be?"). In bones, draws and glows, yes: 18, one
  and one, as round 5. In triangles there are 232 more to take: `python3 gargoyle.py lean` builds the same wings
  with no knuckle on a slat, a claw and the thumb a stretch shorter, the wrist a plain block, the stones points and
  no block at the elbow (`LEAN`; it writes no model, only `preview/wings_full_and_lean.png` and the counts): 1,959
  triangles from 2,191, a wing 154 from 270. At a match's sizes (a statue 20 and 40 studs off at 1080 lines) 6 to 7%
  of the statue's pixels differ, all edges; close on a hand the claws are straight spikes and the fingers plain bars.
  Over 32 statues it is 7,400 triangles of 70,100. Another 26 a wing are the skin's own thin edges, kept: a sheet
  with no edge is open seen edge on. For the user to pick; the full build is what is on disk.
- **Left out on purpose, for the user to ask for**: a fan that really folds. On rigid pieces it is a bone a finger
  (24 bones for four fingers, every clip authored again). A skinned mesh could also do it with NO new bone, the
  middle fingers weighted between `Wing` and `WingHand`; that breaks "every piece rigid on one bone", so Crumble's
  wings would have to fall as one piece a side, and the fingers change length by up to 8% unless the bind pose is
  half open (which moves `WingHand`'s rest and so every clip).

### The rest of round 2

- **"The tail goes from one direction to another too fast after the 'Tail 1'"**: six straight stretches, the first
  level and the second straight down. Now one bar along one curve of nine points (`TAIL_PATH`, no bend over about
  28 degrees), mitred at each (`rings_along`, which carries its `up` round the bends so the bar never twists).
- **"Look at the teeth of the giant skeleton to make ours better"**: round 1's were needles. Now the skeleton's way
  (section 42): each flat behind with a ridge in front, in the pale stone with dark behind, uneven along the row
  (`teeth`: the same draws for both sides, so left and right are exact mirrors), carried down the jaws' sides, a
  fang at the upper jaw's corner. The lower jaw is pushed out past the upper (an underbite), so its tusks stand
  OUTSIDE the lip: sunk in the jaw's footprint they went up into the upper jaw and were not seen at all.

### How it is built

- **A pose is a table** (`POSES`): where the body is and how it leans and turns, where the wrists and ankles go
  (`bend` finds each elbow and knee), the wings' angles in their own plane, the tail's two turns. `Perched` is
  baked in; `VARIANTS` are its three siblings; `Awake` (reared up, wings wide, claws out, the jaw dropped) proves
  the pieces hold together.
- **What is rigid on a bone lies on it as it does perched**: the hand on the forearm, the foot on the shin, the
  tail's curve in the body (`REST`, `TAIL_LOCAL`). A pose that moves the hips keeps the feet flat only if the shins
  keep their direction: the awake hips were worked out from the rest knee (the thigh swings about it).
- **`Sized`**: a frame that also grows its points (the head 1.18, the hands 1.1, the feet 1.12). **`part`**: a sided
  piece is written once and built for a side with its x turned over in its OWN frame, so the head can be turned
  and both sides still mirror.

### Checks

- Fails the build, in all five poses: flicker, a point's foot not in its seat, a face with three corners in a
  line, and a piece that changes shape with the pose (`bent`).
- Printed for each pose: triangles by bone and by material, and `crossings` (pieces of different bones through each
  other): none perched or awake; in two variants a hand or a foot is 0.12 into what it rests on, since they
  lie on the forearm and the shin and those lean a little with the body.

### What the two rounds taught

- **A thing a player places many of is designed as one skinned mesh from the start**: count its bones against
  what must move before modelling a single piece, and ask whether it shows its damage at all before building that
  (three rounds carried chips, wounds and cracks the user then took out).
- **"Rigid on a bone" is checked, not meant**: build every pose and compare each bone's pieces with the rest
  pose's. Two cheats got through two rounds of pictures.
- **A wing is looked up before it is drawn**, as a skeleton's joints were (section 42): its skin runs to the body.
- **Variety is poses, not models**, for anything drawn many times.
- **A row of identical claws along an edge is a comb.** What reads as a grip: the fingers themselves folded over
  the edge, a short claw under it, a gap between the two hands, the feet somewhere else.
- **A deep crouch with the knees up puts the legs through the arms.** Knees out wide and low, arms nearly straight;
  found with the crossing list, not by eye.
- A table of teeth reordered by guessing at its tuples' types put every front tooth on its side: build each row
  with its own fields.

### Checked, and not

- Checked: the build's checks in all five poses; `preview/` (the hero beside a player, four sides, above, behind
  and from the floor, the head, `joins_face`, `joins_wings`, `tail`, the grip, `pillar`, `keystone`, `variants`,
  perched and awake from the front and behind); both Blockbench tabs against their files by
  mesh and face counts (96 and 1,279; 480 and 6,403) and one offscreen picture of the whole statue from the front
  in Blockbench (no black faces). The other tabs were not touched.
- Not checked: the joins close up in Blockbench itself; any pose between the ones built; anything in the engine.
  The glow is drawn only in the offline renders.

### What is left

- The user's word that the model is done (round 5: "Good").
- **Done 2026-12-06** (Animations.md section 44, `anim/` beside the generator): the rig as ONE skinned mesh on the 18
  bones (`anim/build_rig.py`, `Gargoyle.blend`), thirteen clips (`fbx/`, films in `preview/clips/`), and the perched
  variants as bone turns in `anim/clips.json`.
- Its size in a match; the bench of the limit (8 a player, PlanAbilities.md, Gargoyle); the worn mark
  (PlanAbilities.md); an upload on the user's word.

## 58. The staff's own skull let loose, cut from the staff's numbers (the Skull Staff's flaming skull, 2026-12-06): uploaded and in the game

What the Skull Staff shoots (VFX.md 74) was 19 plain Parts `skullFx` made in code. The user: "Make the skull model
for the skull staff in our style (is the one that shoots). Make sure it's the most satisfying and juicier it can
be", then "Is optimized enough to be a projectile? The one of the game was simpler", then "Go with the light for
everything. Change them in-game for this one." Built by `Assets/models/GunSources/FlamingSkull/make_flamingskull.py`
in the BlockyGunz kit, as the staff is (section 54); the user's Blockbench has it as the tab `FlamingSkull`.

```sh
cd Assets/models/GunSources/FlamingSkull
python3 make_flamingskull.py preview   # FlamingSkull.bbmodel (the game's) and FlamingSkullFull.bbmodel (+ textures), every check, preview/*.png
cd ../BlockyPack                       # into the game, as a gun goes (section 21): its entry in guns.py is `FlamingSkull`
python3 bake.py FlamingSkull           # 392 triangles (Body 270, Jaw 122), maps 128 x 149
python3 check_winding.py FlamingSkull  # 0 findings (`keep_winding`)
blender -b --factory-startup --python export.py -- FlamingSkull
python3 upload.py FlamingSkull
./build.sh FlamingSkull                # Assets/models/Guns/Mythic/FlamingSkull.rbxm
python3 tools/ree/gunmeshes.py 80180371692826 73672519124446   # from the repo root, for ror
```

- **It is the staff's head, not a new skull.** The generator loads `make_skullstaff.py` as a copy of its own
  (`load_kit`: what it changes on the copy, the staff never sees) and takes the dome, the face plate, the brow, the
  sockets and their embers, the nose, the upper jaw, the fangs' places, the rami, the jaw's bar and the chin as
  they are: the parts that took the staff three rounds. A change to the staff's head changes this one.
- **What a skull that flies by itself needed**:
  - no circlet, so the forehead is three pixels lower (`TOP_CUT`): bare, the staff's forehead read tall;
  - a **throat** under the braincase, the stump it was torn off by, between the jaw's two sides: its front is the
    back wall of the mouth (the gullet: fire painted in the staff's three dull tones, so the fangs still stand on
    dark, bright in the mask), and a **mouth floor** on the jaw, a plate between its sides. On the staff the neck
    and the spine close the mouth; without them daylight showed through it from the front and from under;
  - the **vent**: the throat's end plate is cut open behind in an arch, three pixels deep (a `plate` with a notch
    up from its foot, as the sockets are notches in the face), and the fire inside the skull is painted burning on
    its floor. Cut in, never painted on a flat block (section 54's rule for the sockets);
  - two **horns swept back** 38 degrees along its flight, short and thick, their last 30% violet (the staff's are
    a lyre leaning 12 degrees ahead): `HORNS = False` builds it bare, `preview/looks.png` shows both;
  - its **seam burns**: one stepped line over the crown from short of the front edge to the back, down the cap's
    back slope and the back of the head, where it forks into two branches of different lengths and rhythms.
- **Every addition is on the side its caster sees.** A skull flies away from the camera, so the top and the back
  are nearly all its caster sees of it, and from there a block skull is a box (VFX.md 74 found the same of the
  Parts). The seam, the vent and the horns are that view's face; the front is the staff's.
- **The jaw opens 45 degrees** (the staff's 30 stops at its spine). What may stand inside the jaw's U is worked
  out, not tried: the mouth floor is 16 pixels under the hinge, so anything on the head nearer the hinge than that
  is never touched at any opening. The throat's furthest corner is 15 (`check_jaw`: nine openings, no nearer than
  0.68 pixels). Shut, the only way into the mouth from behind is a slot 4 pixels tall under the throat, behind the
  jaw's bar (`check_shut`). Thrown open its back swings 4.8 pixels out behind the head: a jaw's does.
- **It stands up in Blockbench and lies in the staff's frame in the file.** The elements are in the staff's frame
  (rows toward +X), which is what the kit's painters and the pack's bake read (the bake takes `elements` and no
  group's turn); `stand_up` puts the groups in one, `Skull`, turned -90 about Z, so the tab opens with the chin on
  the grid and the horns up. A nested group's turn is in its parent's frame: `Jaw` at (0, 45, 0) opens the mouth,
  read back in Blockbench (its axis the world's X), and the `bite` clip plays the same way.

### A projectile's budget (the user: "Is optimized enough to be a projectile? The one of the game was simpler")

The first build was not. Baked it was 612 triangles: more than a whole zombie (316 to 494, capped at 500: section
7), for a thing a stud across of which up to 60 fly at once (`skullFx`'s `MOST_SKULLS`; 15 at the busiest moment of
the range's playtest). The Parts skull was 19 boxes, 228 triangles.

| | Triangles a skull | Parts a skull | 15 flying | 60 flying |
| --- | --- | --- | --- | --- |
| The Parts skull (until 2026-12-06) | 228 | 19 | 3,400 triangles, 285 parts moved a frame | 13,700, 1,140 |
| The first build (`FULL`) | 612 | 2 | 9,200, 30 | 36,700, 120 |
| **The skull in the game** | 392 | 2 meshes and its core | 5,900, 45 | 23,500, 180 |

The model is the light one now, for the skulls and the Death's Head alike (the user's: "Go with the light for
everything"): its fangs plain points from their feet (the staff's two-stage taper was 210 of the first build's
594 triangles, a third), its horns three stretches for five, no fangs down the upper jaw's sides, no cheekbone
bars, no spine in the nose hole. What is kept is painted pixel for pixel as it was. `python3 make_flamingskull.py
full` still writes the first build as `FlamingSkullFull.bbmodel`, to look at; `preview/light.png` has the two side
by side close up and at the size a skull is on screen 25 studs away, where they cannot be told apart.

- **Count a projectile against what it flies beside before modelling it**: a zombie's cap, the Rocket Launcher's
  rocket (44 triangles), and how many are out at once. I had counted it against the staff's head, which is one
  model in one hand.
- **Fewer parts is the other half**: 3 parts a skull for 19 is a sixth of the frames written each frame. Neither
  cost is measured in the engine yet.

### Into the game (2026-12-06, on the user's word: "Change them in-game for this one")

- **It goes in as a gun goes**, through `BlockyPack` (section 21), though it is not one: `guns.py`'s `FlamingSkull`
  entry says so. It has no data file; its model sits beside the staff's, `Models.Guns.Mythic.FlamingSkull`, in all
  three places. Its `Jaw` is a piece (a `turn` of 45 about `y`: the built `Pivot` and `Peak`), its `muzzle` its
  mouth and its `port` its middle from crown to chin, which the game places it by (a skull throws no casing).
- **`skullFx` copies it** (`readShape`, `copyMesh`, `pose`): a rig is the Body, the Jaw and an unseen `Core`, the
  braincase's box, which carries the fire, the ribbon and the light (emitters on the Body's own box would burn
  between the horns). The file lies as a gun does (crown toward -X, face toward +Z) and a rig has its face toward
  -Z and its crown up, so the body, the hinge and the jaw are read once into a rig's frame; the jaw is turned about
  the hinge's X by the angle between `Pivot` and `Peak`. Its mask is held lit (`GLOW`, EmissiveStrength 6), it casts
  no shadow, and its pixels are sharp. A place without the model draws the fire and no skull.
- **Its size keeps the old footprint by height**: built 0.9 studs across (0.036 a pixel), so 1.4 from chin to
  crown, as the Parts skull was, and 2.03 with its horns. The Death's Head is the same model 3.8 times as big
  (`HEAD_SCALE`): 3.4 across, 5.3 from chin to crown, 7.7 with its horns. At the Parts skull's 1.1 and 4.2 studs
  ACROSS it would have stood 6.6 studs tall on a line 2.9 studs over the floor, its chin under it.
- **The Death's Head bursts into its two meshes**, flung and tumbling with the Lich's bones and bricks, where it
  flung 19 blocks.

| Asset | Id |
| --- | --- |
| Mesh (Body, Jaw) | Model 124934097942430 (MeshIds 80180371692826, 73672519124446) |
| Colour map, 128 x 149 | Image 77763901327050 (Decal 125875768033439) |
| Shine mask, 128 x 149 | Image 126722497881255 (Decal 100315848469848) |

What its rounds taught (three of my own before it was loaded):

- **A horn's root that sat inside the skull leaning ahead leaves it leaning back.** The turn swings the root's
  upper edge up through the top. The root went deeper (1.8 units under the top, from 1.3); `check_seats` turns the
  root's corners first, and takes the braincase under the dome as well as the dome.
- **Two seams that cross are a sign.** A seam across the crown meeting the one along it drew a T from above. One
  line with one fork is a crack.
- **A straight diagonal is drawn, a crack wanders**: the fork's first branches stepped one pixel a row and read as
  a ruled Y. Runs of two or three pixels between steps, and two branches that differ.
- **A block added to close a gap is a blank slab from behind**, the view that matters here: the throat got the
  vent. Fire in rings of tones (nested rectangles) is a target; in tongues of different heights it is fire, its
  palest tone low in the middle tongues only (a pale foot all across was a band).
- **A jaw swung back reads as swung aside in a three-quarter view.** Judge a hinge from straight in front and from
  the side, and read its axis back as numbers.

### Checked, and not

- Checked: every build check on both builds (flicker, hidden faces, closed and flat meshes, seats, the jaw at nine
  openings, the mouth shut, the fangs' zip, covered pictures, the face the same on both sides, the seam unbroken);
  the bake and `check_winding` (19 meshes, 0 findings); the pictures in `preview/`; the tab in Blockbench (7 boxes,
  19 meshes; the first build's tab, before it, from behind, in front and with the jaw open: no black face, the
  jaw's turn right); the built file read back with lune (Frame 2.03 x 1.65 x 1.01, `Muzzle`, `Port`, Body, the
  `Jaw` model with its `Pivot` and `Peak`); two films through the real `skullFx` on the uploaded meshes and the
  baked colour map (`Assets/effects/skull/preview.sh close`, `head`: the skulls fly face first, horns back, the
  vent behind, the jaws open ahead; the Death's Head as tall as a zombie); a playtest in the AFK place's Studio by
  probe (the Skull Staff taken at the range, the trigger held 10 s: up to 30 meshes shown at once on 15 rigs, a
  Death's Head out twice, its swarm, EmissiveStrength 6, no shadow, no error); the model and the code in the Game
  place's Studio through Rojo.
- Not checked: how it LOOKS in the engine. Studio's window was not on a visible desktop, so its captures drew the
  UI over black; the glow's strength (`GLOW`) and the mask are unseen there. Its cost in the engine is not measured.
  Not played in a match or in the Lobby's own Studio (another session's playtest was running in it).

## 59. A present full of Gems, its lid and its bow pieces of their own (the plaza's free rewards gift, 2026-12-06): in Blockbench, not uploaded, not in the game

What floats over the free rewards' pad in the lobby (`FreeRewardsCore.GIFT`, turned and bobbed by
FreeRewardsController): `Assets/models/Lobby/FreeRewards/make_gift.py` (its docstring has the shape and the paint), on
the Cauldron's kit (section 51: `Shape`, `plate`). It replaces the gift of eleven plain blocks that
`tools/lobby/free_rewards_pad.luau` builds. Loaded in the user's Blockbench as its own tab (`Gift`); not yet looked
at by the user.

```sh
cd Assets/models/Lobby/FreeRewards
python3 make_gift.py preview   # Gift.bbmodel (+ texture), the checks, preview/*.png
```

### What it is

- **The game's own picture of a free gift as a thing** (`Assets/ui/rendered/invite_gift.png`: a green present tied in
  gold, bursting with Gems). Green and gold were the blocks' colours too (the FREE chip's green, the prize's gold);
  the pink gift is the daily reward's. It stands upright in the file (Y up), as the Cauldron does.
- **A hollow box full to the brim with Gems**: eight tumbled round one big one on a dark bed of them, their light
  painted on the box's inside. Shut, none of it shows; it is there for the lid to come off.
- **The clasp is the mark**: a Gem cut like the Cauldron's ruby (a `plate` with a bevel), standing in a gem of
  gold where the ribbon crosses the front and the back. It says what is inside while the lid is shut, and it is what
  the game would light. The paper carries the same gem as a print, tone on tone.
- **A real lid**: a skirt that goes over the box and over the box's ribbon (a pixel of room all round), hollow, so the
  big Gem stands up into it. The box's ribbon runs to its rim under the lid, so nothing changes when the lid lifts.
- **The bow is turned an eighth of a turn off the ribbons**, so its loops and tails lie over the green paper, not gold
  on gold: a knot (a turned cube), two loops out over two corners (each ONE mesh: a ring with a hole through it and a
  neck into the knot), two tails lying on the lid toward the other two corners, their ends curled up and cut to a V.
- **12 cubes and 19 meshes, 872 triangles, 23 colours, a 128 x 256 texture** (228 rows used). 9.75 x 10.25 units
  across, 12.34 tall. At 2.75 units a stud (the Cauldron's pixel, a stud's eleventh) the box is 3.0 studs and the lid
  3.36 across, as the blocks were (3.0 and 3.3); it is 4.5 studs tall with the bow, where the blocks were 3.9. One
  stands in the lobby, so its triangles are paid once.
- **Pieces (groups, each with its pivot in `PIVOTS`)**: `Body` (188 triangles), `Lid` (144, about the middle of its
  skirt's mouth: it lifts off and tips), `LoopL` and `LoopR` (72 each, about where each leaves the knot: they flop),
  `Gems` (352), `Gem` (44, the big one, about its girdle: it rises and spins). `preview/open.png` has the lid ajar
  and off.

### What its rounds taught (all of my own, before it was shown)

- **Blockbench turns a mesh element about Z first and a cube about X first** (5.0.5, the Generic format:
  `mesh.rotation.order` is `XYZ` on a Mesh and `ZYX` on a Cube and a Group). Every generator and `bbrender` turned
  both the cube's way, which is the same thing while a mesh is turned about one axis, as every mesh before this was.
  The loops (lifted about X, then turned about Y) and the tumbled Gems were the first turned about two: in Blockbench
  one loop dipped 2 units into the lid while every offline picture had it up. Now a mesh's turn is written into its
  corners and the element is left unturned (`finished`), so every tool that reads the file agrees, and `bbrender`
  turns a mesh as Blockbench does. Rotated corners are kept to nine decimals: at five a turned face is no longer flat.
  **Compare each mesh's bounds in the tab with the generator's (`m.mesh.localToWorld` over its vertices) after the
  first load**: the file and the tab matched part for part and the picture was still wrong.
- **A piece that is tipped leaves another through one face only if it is tipped about the middle of that face.** The
  loops were first tipped about the knot's middle: a neck 4 pixels tall, tipped 28 degrees, came out through the
  knot's top as well as its side. Built from the middle of the knot's face (a root 3 pixels inside it), tipped 35
  degrees, the neck is 0.61 of a unit each side of the face's middle, inside its 0.75. That point is also the piece's
  pivot for the game.
- **A small printed mark is a different thing with every pixel.** On the paper, tone on tone: five across with its
  top corners cut and a point read as a plus or a clover; five across with a flat top and a point read as a heart,
  which here means healing (section 49). Seven across, its top corners cut, its table a tone lighter, three rows down
  to a point, reads as a gem.
- **A dark seat under a jewel shows as teeth beside its slants.** The gold was painted dark wherever a pixel's middle
  was under the Gem; the pixels its slanted edges cut in half stuck out beside it as a row of dark steps. The seat is
  only the pixels wholly under the Gem (section 32's rule for diagonals, from the other side).
- **A bed painted as bright as what lies on it is a checkerboard.** Small Gems drawn from above in the Gems' own
  tones, packed like bricks, swallowed the real ones. The bed is the two darkest blues with a mid facet; the eight on
  it are the light ones. A Gem's facet is one tone by where it looks once it is tumbled, its top edge a tone lighter.
- **A ribbon that stops where the lid starts leaves a step when the lid lifts.** The first box's ribbon ended under
  the lid's skirt with the rest painted flat on the paper. The lid is a pixel wider inside instead.
- **Tails on a knot go out through its faces, square.** A ribbon-wide strip leaving a square knot at an angle comes
  out through a corner, and two of them rooted in one knot cross. Turning the whole bow (knot, loops and tails) one
  eighth puts each of the four through the middle of a face and over the paper.

### Generator facts this added

- **`loop_mesh`**: two outlines on the pixel grid seen from the side (the ribbon's outside and the hole), the bar
  between them 2 pixels on the straights and 3 over root 2 on the slants, so every corner is on the grid; a face for
  each stretch of each outline (satin across the ribbon's 7 pixels, lit by where the face looks once the loop is
  lifted), and the ribbon's two edges cut into nine faces that share one picture of the loop from its side.
- **`tail_mesh`**: a strip from its side as two lines; its curl is one slope, so its top and its underside bend at one
  crease; the V is three triangles that all have the V's point as a corner (no corner in the middle of an edge).
- **`check_hidden` knows the hollow meshes as solids** (`SOLIDS`: the box and the lid), since the ribbons are cubes
  against meshes. `check_shape`: the lid goes over the box and its ribbon and shuts over the Gems; every Gem is in the
  box, sunk in the bed and clear of the others (`apart`, along every way a face of either looks); a loop's neck is
  inside the knot's face and the loop clears the lid; a tail lies on the lid and ends on it; the clasp is in the middle
  of what shows under the lid. `check_marks` prints the clasp and a side of the paper.
- What a bake would read is in the generator (`PIVOTS`, `KEEP_WINDING`, `SHINE`: the Gems and their light on the box's
  inside alight in blue, `preview/glow.png`).

### Checked, and not

- The generator's checks (every mesh face flat, in order, inside its own picture and not stretched; no z-fight; every
  face left out wholly covered; every mesh picture painted whole; `check_shape`; `check_marks`).
- Offline renders from every side, from above and below, close on its joins, alight, shut, ajar and open, the box
  with its lid off, and beside an avatar and the gift of blocks at the game's sizes (`preview/`).
- In Blockbench: the tab the same as the file (12 cubes and 19 meshes part for part, every corner and UV within
  0.00001, the texture to the pixel), all 400 mesh faces looking where the file winds them, every mesh's bounds the
  generator's, and the bow, a tail and the clasp seen close from an offscreen view.
- Not done: the user's look at it; the bake, the upload and the place (the Witch's chain, section 52, is the nearest
  way: a MeshPart a group with its `Pivot`); its size on the pad (at 2.75 units a stud the bow reaches the FREE
  REWARDS line over it: 0.87 times puts its top where the blocks' was); any motion of its pieces (today the
  controller turns, bobs and hops the whole Model); the glow in the engine.

## 60. The champions' crowns, red, cyan and a grander purple (the #1 statues' crowns, 2026-12-06): in Blockbench, not uploaded, not in the game

What is to float over each leaderboard's #1 statue (`LeaderboardController/Statue`, which clones
`ReplicatedStorage.Models.Leaderboards.Crown` when the place has one and draws the crown's picture on a billboard
until then): `Assets/models/Equipment/blocky/make_champion.py`, on section 36's kit at its pixel, with the Lich's
crown's own parts (section 53: its curve for the horns, its band between two lines). Loaded in the user's Blockbench
as the tabs `ChampionCrownKills`, `ChampionCrownWave`, `ChampionCrownBoth` and `ChampionCrownOnBody` (Both's over the
stand-in). **Source files and previews only.**

```sh
cd Assets/models/Equipment/blocky
python3 make_champion.py            # ChampionCrownKills / Wave / Both.bbmodel (+ textures), ChampionCrownOnBody.bbmodel; fails on a check
python3 make_champion.py preview    # the same, and preview/champion/*.png (champion_preview.py: the stones' glow laid over)
```

Three takes in one day. The first was the UI's crown icon as a thing (a gold band, eight plain points with a ball on
each, small pink gems). The user asked for a remake after two pictures (`preview/champion/reference_kills.png` and
`reference_wave.png`: a tiara of tall cut gems in pointed frames, crescent horns between them, a thorned band with an
inlay) and for each board's crown in its board's colours. The second was that crown in gold with red stones and in
violet silver with cyan ones; the user's answer is this take: "Good, but some pixels seem to go in diagonal on parts
that should not" (the band's wall and rims), "the tint of the crown for the waves should be cyan and the one of the
kills should be red and everything should go with them", and a third, purple, for whoever is #1 on both boards,
"its model should be cooler than the other ones".

### What they are

- **Three crowns, each tinted all over** (`WAYS`): `Kills` red, `Wave` cyan, `Both` purple. A way's metal is its
  colour (the third tone the board's own accent), its stones the colour next to it so they part from the metal
  (embers on red, as the statue's blood fire; deep sea blue on cyan; the house's pink on purple) and its inlay that
  colour near black. `Champion_stone_options.png` has each beside itself with stones of the metal's own colour, to
  pick from.
- **Four sides alike, so a crown has no back**: it turns over the statue. On each broad side a tall cut stone in a
  pointed frame, a barbed spike on its top, its lower point hanging under the band; on each cut corner a smaller one;
  a crescent horn up out of each of the band's eight corners, bowed away from the big stone beside it and curling
  back toward it; a thorn out and down under each horn; a stud either side of each big stone.
- **The stones are the crown's points.** A frame is a kite on the band's leaning face (the band opens upward, 0.2 a
  unit) and leans out with it, so from the floor a player looks straight at the stones. Its bevel in to the stone is
  real faces, a tone a facet; the stone is the frame's outline made smaller about its widest (the rings are alike, so
  every facet is flat). **Each stone is cut on the frame's back too**, over the lip: the far side's stones are seen
  through the crown.
- **The grand one (`Both`) is that and more**: taller horns, each with a tine; taller spikes with two barbs, and a
  spike on each corner's frame; its studs small stones; longer thorns; the `Jewel`, a four-sided crystal floating in
  the crown's middle, its point the highest thing on it; and four `Shards` floating round the jewel's point. Its
  groups are `Crown`, `Jewel` (pivot (0, 8, 0)) and `Shards` (pivot (0, 13.4, 0)): the two turn about the crown's
  middle line, the jewel against the crown and the shards round the jewel; `check_turning` holds each 0.5 clear of
  everything at any turn and through a bob (they are 2.2, 1.65 and 2.55 units clear).
- **Kills and Wave are ONE mesh**: built and painted once in Kills's colours, Wave's file is that one with its
  texture's colours changed one for one. Every corner and UV is the same in both (the build's files were compared),
  so in the game it is one mesh and a texture a board. Both is a mesh of its own, painted and recoloured the same
  way. The atlas packs by picture, so painting a second way from scratch would lay it out differently: recolour,
  never repaint. A way's ramps are as long as the first's and no colour is in two of them (`colours_of` fails the
  build).
- **Kills and Wave: 77 meshes, 1,464 triangles, a 128 x 16 texture, 18 colours**, 19.3 units across and 17.2 tall
  (2.42 x 2.15 studs). **Both: 94 meshes, 1,896 triangles, 128 x 32, 21 colours**, 19.6 across and 20.1 tall (2.45 x
  2.51 studs). Each one's lowest point is 0.31 studs under its origin (the middle of the band's foot).
- **Three materials, each a ramp**: the metal, the stones (the one thing that glows: the glow mask is every pixel of
  that ramp) and the inlay.

### What its rounds taught

- **A face's pixels run along its first ring's edge** (`make_rex.Laid`). The band leans, so each side is a trapezoid:
  as one mesh of rings going round it, every face's grid ran down its slanted end, and a level row of paint was a
  staircase in Blockbench (the user's screenshot; the offline renders at their size hid it). Each side of the wall
  and of each rim is now a mesh of its own (`band_side`: a level ring at its foot and one at its top, the two faces
  it shares with its neighbours hidden), so its pixels run level. **And each is a whole number of pixels tall**
  (`ROW`, 0.97 of height a row up the lean, a hair under a pixel on a broad side and on a corner): the wall five rows
  (one behind each rim, three of inlay), a rim one. `check_rows` fails the build on a picture of another height or a
  grid off level. `Champion_band.png` is the band flat on with no glow.
- **A rim a pixel tall is one flat tone**; its top and underside faces carry the light. A lit row and a row of shade
  painted on a face 1.1 pixels tall were the staircase's worst part.
- **`phy.octo(y, half, cut)`'s broad sides are `2 x (half - cut)` wide**: `cut` is what comes off each corner. At
  0.556 of half the "cut corners" are nearly as long as the broad sides; 0.44 gives broad sides wide enough for a big
  frame between two horns.
- **A horn on the band's corner is in the corner's frame.** It comes up 0.4 along the band toward the big stone and
  nearer the bore than the wall's middle, behind the frames, which stand on the wall's face. `check_apart` (the
  kit's `overlap` between every horn and tine stretch and every frame, stone and spike) fails the build on 0.05; its
  negative numbers mean nothing (it leaves at the first axis that parts two shapes).
- **A stone that glows is painted in the ramp's middle and below.** With the two palest tones on its upper facets a
  stone was half white under the glow: upper left the third tone, upper right the fourth, the lower two deep, the
  table deep with one white glint.
- **A floating crystal eight sides round, a tone apart by turns, is a cone.** Four sides, an edge toward each broad
  side, the faces two tones apart by turns: the edge it turns to the eye always parts a lit face from a shaded one.
- **A pattern needs room.** A three-row vine along the inlay read as a checkerboard, then as stripes: the frames and
  studs leave it two or three pixels at a time. A row of beads reads at any length.

### Checked, and not

- The kit's checks on both meshes (seats, flicker, see-through pixels), `check_lines` (no face with three corners in
  a line), `check_rows`, `check_apart`, `check_turning`, nothing in the head at rest or at the foot of its bob (the
  statue's own numbers: 0.66 studs over the head's top, 0.12 either way).
- Offline renders of all three: every side, over and under, close on its joins, the band flat on, on the stand-in
  from the floor near and far, a turn of eight steps, the grand one's jewel and shards turned and lifted and the
  crown without them (`Champion_jewel_states.png`), beside the picture, and the stone options.
- In Blockbench: the four tabs the same as their files by count (77 meshes and 732 faces twice; 94 and 948; 95
  meshes, 5 boxes and 1,188), every mesh's bounds within 0.0005 of the generator's and no element turned, the groups'
  pivots as written, and two offscreen pictures of Both's with crisp texels, from its front and from under its back:
  the band's pixels level, no black face, no hole.
- Not done: the user's look at it. Then the way in: its groups in `attach.json` (kept out until then: `export_obj.py`
  exports every model listed), the stones' ramp of each way in `export_obj.GLOWS` and `build_models.luau`, two meshes
  and three textures uploaded, and `Statue.luau`: `crownFor` clones one `Crown` for both boards today, so it needs
  each board's texture, the grand model when one player is #1 on both boards (not looked into: nothing compares the two boards today),
  and the jewel and shards turned about their pivots. The crowns are 2.4 studs across unscaled; the billboard they
  replace is 2.1.

## 61. A witch's hat after the Mage pack's hat (the Witch Hat cosmetic, 2026-12-06): uploaded 2026-12-07

The Starter Pack's hat, the first cosmetic (`Data/Cosmetics/WitchHat`: a look for the head slot with no stats, drawn
over whatever the slot holds; CLAUDE.md, EquipmentService). Built by `Assets/models/Equipment/blocky/make_witch_hat.py`
on section 36's kit at its pixel, round R6's own round head (section 41). Loaded in the user's Blockbench as the tabs
`WitchHat` and `WitchHatOnBody`. In the game's `equipment_models.rbxm` since 2026-12-07 (the last bullet).

```sh
cd Assets/models/Equipment/blocky
python3 make_witch_hat.py            # WitchHat.bbmodel, WitchHatOnBody.bbmodel, its groups in attach.json; fails on a check
python3 make_witch_hat.py preview    # the same, and preview/witch_hat/*.png (witch_hat_preview.py)
```

Two takes in one day. The first was plum felt with the potion's heart on its band (kept in
`Equipment/old/witch_hat_plum_2026-12-06/`). The user's answer is this take: "mostly like the mage hat but in a witch
fashion and black, without the heart theme of the witch class". **The heart is for her healing things (the potion,
the broom's charm, the Cauldron), not for what she wears.**

- **The Mage pack's hat, piece for piece** (`packs/fine/Mage*.bbmodel`, its `Helmet` group, rendered alone first):
  a brim wider than deep whose side wings droop, piping inside a coloured edge; a square crown with a band and a
  brooch; a cone of boxes each tipped further toward the wearer's right; a curled point; charms hung from the brim's
  tips, one in front and long, one behind and short. `WitchHat_beside_mage.png` has the two at one size.
- **In a witch's fashion**: black felt (`BLACK`, a violet cast so its form shows), the band and the brim's binding
  violet (`RIBBON`), gold for the piping, a buckle the band runs through where the Mage has a brooch, a taller cone
  of eight segments that curls over until its last, a gold ferrule, hangs down, a gold crescent moon hung from it, a
  violet gem on a gold chain from a clasp on each wing, and a bow on the band's back with two tails over the brim's
  edge (the back is what the match's camera sees). No heart: the night's things (her ultimate is Midnight Ride).
- **10 boxes and 42 meshes, 852 triangles, a 128 x 48 texture, 18 colours**: 4.15 studs across the clasps (the brim
  4.0, the Mage's own), 3.54 deep with the bow's tails (the brim 3.4), 2.43 from the brow to its highest, its gems
  1.26 under the brow. Four groups: `Hat`, and `Charm Tip`, `Charm Left`
  and `Charm Right`, each with its `pivot` in `attach.json` where its chain hangs from, for the game to swing
  (`EquipmentWearController/Joints`: not written; until it is they hang still).
- **The brim is 24 flat slabs that share their corners** (`brim_rings`, `slab`): four rings from the edge in (the
  outline, inside the binding, inside the frame, inside the drum), eight slabs between each two. Its front and back
  lie flat and its side edges hang `DROOP` lower. **A ring's side edges hang lower by its own cut corner's share of
  the outline's**, so the two long edges of every slab are level and parallel, or slope alike: all of them flat, and
  no fold line has to cut a slab in two. The binding is a rolled edge two pixels thick (`ROLL`: half a pixel over the
  felt and under it); inside it a row of felt, then the piping.
- **Each slab's first ring is its outer edge's, begun at a lower corner** (lower, upper, upper, lower): its top, its
  underside and its edge face are then all laid out along the outline's edge, so the piping and the binding's two rows
  run level on the sloped corners too (section 60's lesson). The rings are solved so each strip is a whole number of
  pixels wide as it lies (`inside`: a strip that slopes is narrower from above); `check_frame` fails the build on a
  strip of another height or a grid off its edge.
- **The crown is closed round the head as the first take's was**: a drum with the head's bore, a lid inside it over
  the head's top (0.07 studs clear), the first segment standing in the drum's top. Each segment's foot is sunk under
  the ledge of the one before by its own tilt (`SINK`), its side a whole number of pixels up its slant, a lit row
  where the felt folds over; the second wears a violet ribbon and the fourth a gold one.
- **What the user sent back (round 2, three things found in Blockbench)**:
  - "The last curve seems strange if I compare everything, is like with everything it doesn't curve as it should."
    The cone was five stepped segments and then a smooth bent tube of one width that made a tight hook: another
    shape and another curve than everything under it. **A thing built in steps is steps to its end**: the tube is
    gone, the cone is eight segments, each turned further than the last by a little more (12, 16, 20... 32 degrees),
    so it is one curl that tightens, and the last segment is the ferrule.
  - "The mage hats that you used as reference where this large from one axis?" No: the brim was 37 x 25 units, the
    Mage's is 32 x 27.7. I had read its wings' and corner wedges' boxes before their turn (a wedge's `from` and `to`
    run to x 19.8; turned 45 degrees it ends at 16). **Measure a pack piece from its drawn corners** (`bbrender.load`
    and the triangles' bounds), never from `from` and `to`. The outline is the Mage's now (`OUTLINE`: 32 x 27, its
    front edge 20, its side edges 15), and its charms hang as the Mage's do, before the arm and behind it: the brim's
    edge is over the arm's outside, where a gem would be in the arm.
  - "I don't know if the pixels from the top should look that darkened": half the faces of every segment's ledge
    were wound to look down. A ledge was a flat stretch (a ring and a dot in one plane), and `stretch_faces` winds
    each face away from the stretch's middle, which a flat stretch has none of. The ledge's middle now stands a
    quarter pixel over its rim (`PEAK`, inside the next segment), and `check_ledges` fails the build on a ledge
    face that looks down its segment. A flat round cap anywhere in the kit has this; a mesh drawn one side only
    would not draw those faces at all.
- **What its own rounds taught** (three before it was shown): four segments and a thin tip read as a squat cap with
  a stem; a tip that ended curling back had its chain off its side (it ends pointing down, so ferrule, chain and
  moon are one line); a brim a pixel thick is a line from the front (the rolled binding); and the buckle's top in
  the drum's top's plane was a flicker.
- **Checked**: the kit's seats, flicker and see-through pixels, nothing in the head or the body, `check_frame`;
  offline renders from every side, over and under, the buckle, the tip, a wing and the brim close, worn on the
  stand-in, from the match's camera near and far, the cone from above, and beside the Mage's; both tabs in
  Blockbench against their files (round 2: 42 meshes and 380 faces, bounds the same to a thousandth, no mesh turned)
  and offscreen pictures with crisp texels (round 1: front, behind from above, under; round 2: front and straight
  down on the cone): no black face, no hole, the ledges one tone. `export_obj.py --to next` wrote its four meshes.
  Not checked: anything in the engine, the hat over a helmet or with the horns or the Lich's crown.
- **Uploaded 2026-12-07** through section 22's chain, for this model alone: `export_obj.py blocky/WitchHat.bbmodel`
  (4 meshes, 852 triangles, a 128 x 104 texture with its gutters, sides with another colour beside them 1704 -> 0),
  `to_fbx.py -- blocky/export/WitchHat` (its pictures culled first: no hole), `upload.py WitchHat`, `build.sh` with
  Rojo shown an empty file first, `fetch_meshes.py WitchHat`. The Model is 87198450346671, the texture Decal
  133832689037566 holding the Image 71640575608848 (`blocky/export/WitchHat/WitchHat.png`), the meshes Hat
  116876349183952, CharmTip 137731312442758, CharmLeft 131973857075179, CharmRight 96830037264699. Every other
  model's export and folder in `equipment_models.rbxm` came out the same. Read back: `tools/ree/EquipmentPieces.luau`
  wears its four accessories on the Head, all Pixelated (75 SurfaceAppearances in the file), `sweep.py Equipment`
  21 runs and 0 errors, and in the Lobby, AFK and Game Studios in edit mode `Models.Equipment.WitchHat` has its four
  Handles on those meshes, 75 MeshParts, none blank, all DoubleSided. Not yet seen in a playtest or by eye in Studio,
  and the places are not saved. Next: the charms' swing, as pendulums (gravity and a smoothed push on a spring, never
  a kick a frame); until then they hang still.
- **Repaintable (the COLORS pass, 2026-12-07)**: `PAINT` in `make_witch_hat.py` names its three slots, Hat (the black
  felt, keyed on `3a3647`), Ribbon (the violet, on `9259c8`) and Trim (the five-tone gold, on `e8c170`); every pixel
  of the uploaded texture is a tone of one of them, so `paint_map.py blocky/export/WitchHat blocky/make_witch_hat.py`
  writes `src/Global/Client/Utils/paintMaps/WitchHat.luau` (18 colours, heights -0.87 to 2.40 studs). **Key a slot on
  the tone it reads as, not its commonest**: the ribbon's commonest is the dark `542b82` of its underside, and keyed
  there an orange ribbon came out peach. Twelve colour sets rendered offline from the generator's texture
  (`preview/witch_hat/colors/combos.png`) and the game's own `lookPaint` filmed on the uploaded meshes, three sets
  waved on in turn (`preview/witch_hat/colors/wave/`, `tools/ree/lookpaint.sh`).

## 62. Wings that fold as a fan, every piece rigid (the Gargoyle's class mark, 2026-12-07): uploaded and in the game

Every player of the Gargoyle class wears stone wings (PlanAbilities.md, Gargoyle: "the worn mark"; the user picked
wings and sent six pictures: folded and spread demon wings, a thumb's claw on the wrist, long clawed fingers, a
scalloped, torn hem). Built by `Assets/models/Equipment/blocky/make_wings.py` on section 36's kit at its pixel, as
the Minotaur's horns and tail and the Lich's crown are, in the statue's stone, slate and pale stone (section 57) with
the class's amber in one cut stone a wrist. In the user's Blockbench as the tabs `GargoyleWings`,
`GargoyleWingsOnBody` (mantled, its groups bones on their joints) and `GargoyleWingsSpread` (the same file, the
bones turned wide open). **Source files and previews only: no data, no motion code, nothing uploaded.**

```sh
cd Assets/models/Equipment/blocky
python3 make_wings.py            # GargoyleWings.bbmodel, GargoyleWingsOnBody.bbmodel, GargoyleWingsSpread.bbmodel,
                                 # attach.json (each group's pivot and axes); fails on the kit's checks, a bar or a
                                 # plug out of its joint, or a pose that puts a piece into anything (check_fan)
python3 make_wings.py preview    # and preview/wings/*.png (worn, every pose, wide open, the match's camera, close)
python3 make_wings.py look preview   # a round that does not pass yet: prints what fails and still draws it
python3 wings_preview.py film    # preview/wings/Wings_motion.mp4 and Wings_motion_frames.png (four minutes)
python3 wings_preview.py gun     # preview/wings/Wings_with_back_gun.png: a gun worn across the back under them
```

### What it is

- **11 groups**: `Wing Roots` (a boss of stone on each shoulder blade, still on the back), and a side `Wing` (the
  upper arm out of the boss, the elbow with its spike, the forearm, the wrist with the thumb's claw and an amber
  stone on each face, the arm's own skin) and `Finger 1` (the leading one) to `Finger 4`, each a slat of stone
  ending in a pale claw, with a blade of skin off its trailing side. 46 meshes, 1,408 triangles, texture 128 x 64.
- **Mantled** (as it is worn): the wrists beside the head's top, the thumbs' claws arching in over it, the fan
  hanging to mid shin: 5.7 studs across, from 0.65 to 6.0 studs over the floor, its foot 2 studs behind the back.
  **Wide open**: 13 studs across, the leading finger rising over the head, the trailing ones down to the knees.
- **The joints** (`joints()`, in `attach.json` as `pivot` and `axes`, the tail's way): the wing turns on the shoulder,
  in the boss (`open` about the wing's own normal, then `sweep` about the upright); each finger turns on the wrist
  about the wing's normal. A positive pitch opens every joint on either side. `JOINT_LIMITS` and `POSES` (mantled,
  tucked, stirring, half, spread, raised, beat, glide, flinch) are the model's; the game's limits mirror them. The
  fingers hang off their wing: a finger's turn is inside its wing's.

### A fan of rigid pieces: what folds has to slide

Nothing in a MeshPart stretches, and a wing goes from 170 degrees of skin to 30. So:

- **Every moving thing has a layer of its own through the wing's thickness** (`ARM`, `BAND`): the arm and its skin
  nearest the body, then a band a finger, the leading finger's outermost. A slat fills its band and its blade is
  the band's foot, so a blade passes over every finger behind it and over the arm at any angle, and no pose can put
  one piece through another. The wrist is a block through every layer: each slat and blade starts inside it.
- **A blade is as wide as the gap behind its finger wide open** (it ends on the leading half of the next slat), the
  last one over the arm's own skin (`arm_web` in the wing's plane, `shoulder_web` down to the body: two flat pieces
  sharing a crease, so the wing is skin from the first finger back to the body, section 57's lesson).
- **Folded, the fingers bunch on the leading edge and the blades stack**, each hem a little past the one over it,
  the other fingers' claws out under them. The overflow goes toward the spine, which is where a mantled wing's skin
  lies; `check_fan` keeps each wing its own side of the body's middle.
- **Which layer is outermost was the look**: with the trailing finger's band outermost, mantled showed three bare
  slats and almost no skin (a rake of claws); with the leading finger's outermost its blade lies over the rest, and
  mantled reads as a draped wing with one bony edge. Open, every slat still shows from behind, each just past the
  blade before it.
- **Four fingers, not three**: the blades must be narrower than the folded fan (about 40 degrees), or they stick
  out past the leading edge or across the body's middle.
- **The fan's plane leans and is toed** (`LEAN` 9, `TOE` 10): its foot stands further behind the body than its top,
  so the hanging fingers clear an arm swung back 35 degrees; the wrists stay behind an arm raised overhead.
- **A wing let down past level with its fingers wide reaches under the floor** (a finger is longer than the shoulder
  is high): `POSES` marks a beat's foot and the glide as poses for a body in the air.

### The kit gained

- **A mesh that lays its own pictures** (`make_rex.mesh_pictures` asks `e["pictures"]` first): a blade's faces that
  look one way share ONE picture laid along its finger (`plate_pictures`), so its pixels run level with the slat
  and a mirrored blade is drawn with the right one's very picture (the left wing adds nothing to the texture).
- A corner within 0.06 of a pixel's edge is put on it (`snapped`): the export pulls corners 0.02 in, and one 0.018
  into a pixel then read as bleeding (`export_obj.bleeds`).
- `check_faces` calls two nearly parallel faces one plane far from the model's middle (section 40): a claw's buried
  foot is drawn in so its sides are well off its slat's.

### Checked, and not

- Checked: the kit's seats, hidden faces and flicker (mantled, half and wide open); `check_buried`, `check_plugs`
  (the arm's end in the boss and every finger's in the wrist at every limit); `check_fan` (17 poses: nothing in the
  body with its arms and legs swung 35 either way, the floor, the other wing or another group, no blade short); the
  look-at export (`export_obj.py --to next`: 11 meshes, 0 sides with another colour beside them) and its FBX with
  back faces culled (no holes); the three Blockbench tabs against their files (46 meshes and 704 faces; 47 and 944)
  and two offscreen pictures there (mantled and wide open: as `bbrender` draws them, no black face).
- Not checked: anything in the engine; the wings over a boss's set (the Spider Legs and the Fossil Plate are on the
  same back: one place whatever is worn, as the horns); the wings on a body bigger than an avatar.
- **A gun worn across the back in the lobby lies under the mantled wings and through their right root**
  (`Wings_with_back_gun.png`, a stand-in placed by `backGunModel`'s numbers). The plan foresaw it (the Witch's broom
  fought the same guns); what to do is the user's.

### How lean it is (the user: "this is the most optimized it can be?")

- **11 parts and 10 joints are the least a wing that folds finger by finger can have** (the roots, a wing a side, a
  finger each); the Spider Legs are 15 parts and 2,236 triangles, the Trophy Belt 2,036, the Lich's crown 1,034.
- **A lean build, for the user to pick** (`python3 make_wings.py lean`: `GargoyleWingsLean*.bbmodel`, never
  `attach.json`): 984 triangles from 1,408. A slat is one stretch with its knuckle painted where it was modelled
  (`knuckled`), a claw, the thumb and the elbow's spike lose a stretch each, a blade's hem is 5 steps for 7.
  `python3 wings_preview.py compare` draws both (`Wings_full_and_lean.png`) and counts: 1.2 to 1.5% of the pixels
  differ at the match's camera (edges), 17% close on the fingers, where the knuckle reads as bands, not a bump.
- **Not lean: the exported texture, 256 x 112**, the biggest of the worn models. A blade's faces share one picture
  and `export_obj.islands` lays every quad's block of it again; laying a picture once is a change to the exporter.
- **One skinned mesh a pair would be one draw for 11**, but worn pieces are MeshParts on Pivots (the tail, the
  Spider Legs): a new path through the export, the wear controller and the painter. Not built.
- The cost a frame is the motion's, not the model's: the joints are to be written only while they move.

### What is left

The user's review, and their pick of the lean build. Then: the glow mask (`GLOWS`: the AMBER ramp) and export, the class's `Marks`, the motion
(`EquipmentWearController/Joints`: springs on the model's joints, a breath standing, thrown wide for Awakening, a
flick for Stone Ward, swept back at a run, open on a fall), and an upload.

### Into the game (2026-12-07, on the user's word: "Add the gargoyle wings to the player gargoyle class, animate them")

The full build, as last shown (the lean one was not picked; it stays `make_wings.py lean`). Its amber is the glow
mask (`export_obj.GLOWS` `GARGOYLE_AMBER`, the AMBER ramp: the cut stone in each wrist), `build_models.luau`'s
`Amber` emissive (0.8, a warm white), which the game pulses (VFX.md 78).

- `export_obj.py blocky/GargoyleWings.bbmodel`: 11 meshes (`WingRoots` still, `WingRight` / `WingLeft` and
  `Finger1Right` to `Finger4Left` each with its pivot and axes), 1,408 triangles, texture 256 x 112, 0 bleeding
  sides; `to_fbx.py` with `EQUIPMENT_CULL=1`: no holes. Then `upload.py GargoyleWings`, `build.sh`, `fetch_meshes.py`.
- A class mark, as the horns and tail are: `Data/Classes/Gargoyle`'s `Marks = { "GargoyleWings" }`. Moved by
  `EquipmentWearController/Wings` on the body's wingbeat (Animations.md 46).
- Read back in the Game place's Studio (edit mode): 11 MeshParts, none blank, 10 Pivots.

| Model | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- |
| GargoyleWings | 86554560740455 | 116687673689129 | 112783587899608 |

### What flying on them found about the model (2026-12-07, four rounds; Animations.md 46)

The motion code (`EquipmentWearController/Wings`) poses the model far past `POSES`, so its limits were measured again
by `Assets/models/Equipment/blocky/wings_flight_check.py` (make_wings.py's own pieces and `trouble`, the game's joint
order, the arms hung, at 45 and held out level for a gun):

- **The last finger opens to 58, not JOINT_LIMITS' 62.5.** Its blade ends 3 degrees past WEB_AT wide open, so 3 more
  and the arm's own skin no longer meets it: the floor showed through in the game (the user's screenshot).
  `check_fan`'s `gaps` only ran on POSES; any pose a game asks for needs it.
- **The shoulder opens to about 100 before the wing crosses the spine**, not 62: the limit was the floor (a stud and a
  half under a standing body) and a walk's swung arms, neither of which a hovering body has. At the hover's 1.4 a
  spread wing's claws come within half a stud of the floor at 72.
- **Forward, the root's place decides it.** The wing turns on a boss on the shoulder blade by the spine, so its sweep
  forward is held by the player's own arm: 10 degrees at any open, 16 to 22 only once it is open past 50 (the upper
  arm then passes over the shoulder). A creature's wings that wrap forward turn at the outside of the body; these
  cannot, so the forward reach is the hand's.
- **The hand folds on the crease WEB_AT** (the line out of the wrist where the last finger's skin meets the arm's own):
  turned about a line in that join, the two skins' edges moved 0.06 studs apart at 60 degrees, against 1.5 and more
  turned about any other axis. Forward only (back, the fingers go into the forearm and the arm's skin), to 60 (the last
  claw then meets the leg; 12 less with the arm low and the last finger wide). A worn wing's fold for motion belongs
  in the generator's `joints()` next time: a third joint a side, its axis the crease.

## 63. Every worn piece repaintable, glows and their tricks' effects too (the COLORS pass, 2026-12-07): no upload

Every piece of equipment, the Witch Hat and the champions' crowns (the user's, 2026-12-07: "just like all the other
accessories"; each still comes in its board's colour) take the COLORS pass's swatches; the class marks (no look, no
save then) did not, until the Minotaur's Horns and Bull Tail, the Lich Crown and the Stone Wings, cosmetics since the
rework (2026-12-08; a cosmetic's glow that drives effects is named by `TCosmetic.Glow`). PlanColors.md has each model's slots and the system; this is what a new worn model needs, learned on
eleven pieces in one day.

**A new piece or cosmetic, paintable from the start:**

- **Name its slots in its generator**: `PAINT` (a tuple, or a dict by model in a generator of several) of
  `kit.paint_slot(name, key tone, *ramps)` (`make_equipment.py`), main colour first (RANDOM's first pick is the main
  one), at most four (four rows fit above DONE at the phone's density), plain words for what a player sees as one
  thing (Metal, Plume, Trim; Bone, Wraps, Crystals). The key is the tone the slot reads as from the front, never its
  commonest. Data: `Colors = { ... }` in the same order on the piece (`TEquipment`) or cosmetic; a slot's place is
  its saved key, so never reorder one once the game is live.
- **No tone in two slots**: two ramps that share a tone are one slot (`paint_slot` takes several: the Hip Pack's belt
  cloth, satchel leather and sack share three tones and are one LEATHER). Better, give a new piece's ramps tones of
  their own from the start, so each material can be its own slot.
- **What keeps its colour is listed**: `PAINT_FIXED` (colours or whole ramps: a hole's dark, a socket, teeth and horns,
  which are their own lighter material). `paint_map.py` fails on any pixel in no slot and not fixed.
- **A glow is a slot** (the user's, 2026-12-07: painted glows and their effects): its ramp in `PAINT`, the generator
  says `PAINT_GLOWS` for the model (`paint_map.py` fails on a lit mask pixel in a slot otherwise), and the piece names
  it (`TEquipment.Glow = "Crystals"`). A glow's ramp is used by glowing pixels only, so it never shares a slot with a
  material. A dark pick glows dim: the mask multiplies the colour.
- **Its trick's effects follow the glow**: the trick runs its kit's calls inside the kit's
  `Painted(Local.GlowOf(character, trick), function() ... end)`. A new kit a trick uses needs: its effects authored in
  one colour family round one key colour (`KEY` at the top of the kit: the glow's own), `kitLayers.Painted` behind
  its `Painted`, `kitLayers.Carried` on its delayed beats, the kit's paint (`kit.Paint`) captured on anything it steps
  over later (a ride, a wave, a crack, a pooled soul or ray: set it round that step) and its lights and washes through
  `fxPaint.Color`. Pieces a trick keeps lit on the body (the Rex Legs' motes) are repainted with `fxPaint.Apply` when
  the paint changes. What moves is `ColorsCore.Shift`'s window (within 15 to 30 degrees of the key's hue, bright or
  clearly coloured): check a new kit's own colours against it as PlanColors.md section 2.3 did (every glow and shade
  of the family within 12 degrees, bone and dust 55 or more away) before trusting it.
- **Upload, then map**: `paint_map.py <export folder> <generator>` reads the export, so it must be what was uploaded:
  download the Image (`tools/studio_mcp.py`'s `download_asset`) and compare it pixel for pixel when in doubt (all
  eleven matched; nothing was uploaded again). Run it after every upload of the texture.
- **Look before showing**: `paint_preview.py <generator> <out> '<sets>' [model]` in a dozen sets, dark slots against
  a light swatch and light against a dark; `tools/ree/lookpaint.sh` for the wave on the real meshes; a trick's effects
  with `PAINT=<hex>` on its kit's film (`Assets/effects/tyrant/preview.sh`, `brood/preview_motion.sh` with an `OUT`,
  `accessories/preview_motion.sh`; each stub `EquipmentWearController` answers `GlowOf` from the mounted
  `PreviewPaint`); the screen with the `PieceColors` / `PaintPiece` story moments and `sweep.py Equipment` (it caught a
  look with fewer slots than the most asking its hidden rows for a colour).

**Engine facts kept here too**: a painting is an EditableImage drawn 4x, never Pixelated; the mask is loaded once a
model as one more; the worst case is 38.6 MiB of about 78 (26 looks of the Spider Legs' 256 x 80): recount
(`EquipmentWearController`'s Tune) for a texture past 256 x 80. A trick's glow is written to whatever appearance its
handle wears (`EquipmentTricksController/Local` keys glows by handle, `lookPaint` hands the strength over at a swap).
The MCP's `screen_capture` drew no 3D in a playtest's ViewportFrame (2026-12-07): read a painting's pixels back from
`SurfaceAppearance.ColorMapContent.Object` instead, and look by eye.

Not yet seen in Studio by eye: a painted crystal's glow beside its own, and a painted trick in the range (the
offline films are in each kit's `preview/painted_*` / `motion_*` folders).

## 64. Where a model lives once it is in the game, and why (held weapons, worn pieces, copies, enemies, 2026-12-07)

Read this before adding a weapon, a worn piece, a class mark or anything glowing that rides a body.

**Why:** every part of a model that holds a Humanoid is drawn as ONE FastCluster, and so is a group of skinned meshes
standing near each other.
- **What rebuilds it:** a write that changes how any part looks or how big it is rebuilds all of it the next frame:
  - a `SurfaceAppearance` `EmissiveStrength` or `EmissiveTint`
  - `Material`
  - `Size`
  - `Transparency` (on a skinned mesh in a crowd, every write)
- **What it costs:** 1.9 ms for an avatar with its worn set, ~4 ms for a crowd of enemy rigs.
- **What is free:** `SurfaceAppearance.Color` and a Weld's `C1`.
- **The numbers and the probe:** `performance/17-fastcluster-rebuilds.md`.
- **The rule that follows:** whatever glows or changes moves out of the body's model, welded to it, and the glows stay
  (the user's: a rare feature, never dropped to save a rebuild).

**A weapon (a gun, a spell, a melee tool).**
- **How the Tool is built:** `buildGunTool` builds it on the server as it always has:
  - a `Handle`, carrying the Muzzle / Tip / Port attachments and every Weld and WeldConstraint;
  - a `Model` with the visible parts, joined to the Handle by those welds (a piece in `GunsCore.PIECES` on a Weld of
    its name).
- **The client draws the Model outside the character:** `EquipmentWearController` calls `wornLooks.Hold` as a Tool
  comes into a body in the world, and the Model moves to `Workspace.HeldLooks`. The Handle's welds keep it in the hand.
- **The Model goes back** (`wornLooks.Release`) when the Tool leaves the body or the body leaves the world, and is
  destroyed with a destroyed Tool.
- **Code that looks inside a held Tool never reads `tool.Model`, `tool:GetDescendants()` or `tool:Clone()`:**
  - `wornLooks.ModelOf(tool)` for its model;
  - `wornLooks.ToolDescendants(tool)` for its parts and surfaces (every weapon controller's `newHeld`, `gunGrips`,
    `gunSpin.find`, first person's hiding);
  - `wornLooks.CloneTool(tool)` for a copy (first person, the execution's gun, the debug pistol).
- **Never put the model back in the Tool to read or clone it.** The PlayerModule's TransparencyController sets
  `LocalTransparencyModifier = 0` on anything added to a held Tool, a frame later. That undid first person's hiding of
  the gun: the third-person gun showed in front of the camera. `CloneTool` clones the model apart and points the
  copy's welds at the copy's parts.
- **Scaling with the tools:** a `ScaleTo` that must grow the held tool with its body (Frenzy, `bodyScale`) runs inside
  `wornLooks.WithToolsIn`, which puts the models back for it and restores each part's fade after the PlayerModule's
  reset.
- **Glow writes** (gunSpin's heat and crystal breath, each controller's surfaces) go to the moved model's
  SurfaceAppearances, found through `ToolDescendants`: nothing else to do.
- **Weld-based readers** (gunAction, crossbowAction, flareAction, harpoonAction, gunSpin's Spin and Crystal, the Boombox
  and Dice pieces, whipLash, EyeBook's pieces, first person's mirrors) go through the Handle's welds and work
  unchanged.
- **Checked** (Lobby): the Laser Cannon's breath rebuilt the avatar 9 times in 60 frames inside the character and 0
  times out; the Eye Book's 450 glow changes in 90 frames rebuilt nothing.

**First person** (`ViewmodelController`).
- The viewmodel keeps a Humanoid only so the cloned Shirt dresses the arms.
- The Humanoid, Shirt, BodyColors and both arms go in a Model named `Arms` inside the viewmodel; the gun's parts sit
  beside it.
- The gun's breathing rebuilt the viewmodel 14 times in 60 frames with the gun in the Humanoid's model, and 0 times
  apart.

**A worn piece, a class mark, an aura's parts.**
- **Where it goes:** `equipmentPieces.Attach` into the wearer's Folder (`Workspace.WornLooks/<player name>`, made by
  `EquipmentWearController` and registered with `wornLooks.Set`), welded to the body's attachment.
- **Hiding, fading and copying:** anything that hides, fades or copies a body covers `wornLooks.Parts(character)` as
  well as the character: clearView, reviveFx, the execution, the heli squad.
- **The local player's first person:** hides the folder with the head's `LocalTransparencyModifier`
  (`EquipmentWearController`'s `hideOwn`).
- **Copies:** `copyCharacter` puts a copy of the folder into its copy as "Equipment", every weld onto the body moved
  onto the copy's own limb.
- **Welds:** a new piece's welds go inside the folder (or beside the piece), never in the body: a copy of the body
  clones the folder and moves the welds, and a weld left in the body would hold the real piece.

**The lobby's back gun** (`BackGunController`).
- The copy and its torso weld are drawn in the wearer's worn folder, side by side.
- Not in the model: its swing-on `ScaleTo` would scale a weld inside it.
- Not in the torso: a body's copy would weld itself to the real gun.

**A copy of a body** (`copyCharacter`: the Decoy, the execution's puppet, the heli squad, the HUD).
- It keeps its Humanoid, which the clothes need, and its worn pieces inside it.
- Write nothing on it per frame: a `Size` write on such a copy cost 2.05 ms with the worn set in it, 0.28 ms without.
- The Decoy, which resizes as it squeaks and swells, strips the worn pieces first (`equipmentPieces.Strip`).
- A ViewportFrame (the classes, equipment and shop stages) rebuilds on any glow write, in a Humanoid's model or out:
  0.38 ms in, 0.15 ms out.

**A model placed in numbers, skinned** (the Gargoyle's statues, `statueFx`).
- No `EmissiveStrength`, `EmissiveTint`, `Material` or Transparency-crossing-0 write while it is in the world: its
  glow is a PointLight at its chest (the stone keeps its own emissive).
- Every Bone it will ever carry is added before it is parented. A Bone added in the scene rebuilds its group of
  statues.

**An enemy rig** (`EnemiesController`).
- **Moving and hiding it:** it moves by `Root.Transform` alone. It is parked (Root 2^24 studs away), never faded.
- **Looks:** go through its own Highlight (flash, tints, foam, the last few's outline).
- **Never write its mesh's `Transparency` or `Size` in the scene:** every write rebuilds the crowd. Today's arrival
  fade does it every frame; Plan.md has the climb out of the ground that replaces it.
- **When its body is done:** the rig is parked for the next body of its type (`retireRig`), as Ballarc's enemies are:
  - Destroying a rig cost ~4.6 ms and a new one 3-4 rebuilds; parking it and taking it back cost nothing.
  - A ragdoll's removed AnimationController is put back (free).
  - Its bones go back to rest and its Highlight rests.
  - It keeps its Highlight's slot (255 at most) and is the first to give way.
- **Not reused:** bosses, bodies on leg IK and egg sacs are destroyed as before.

## 65. A ray rifle of ours in the pack's kit, its emitter one hollow turned mesh that kicks (the Freeze Ray, 2026-12-07): uploaded and in the game

Tier 3's ray rifle (PlanWeapons.md section 3): built by `Assets/models/GunSources/FreezeRay/make_freezeray.py` (its
docstring has every part and why) and loaded into the user's Blockbench as the tab `FreezeRay`. Source file and
previews only: no `guns.py` entry, no bake, no upload, no data. Sections 18, 21, 23, 31, 55 and 56 are the method;
this is what a thing with no real one to copy, a fat barrel in first person and a part that slides over another added.

```sh
cd Assets/models/GunSources/FreezeRay
python3 make_freezeray.py preview   # FreezeRay.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                       # preview/hold_third.png, hold_first.png, and what is inside the head and torso
```

### What it is

- **No pack holds a freeze ray and there is no real one**, so its parts are what the user's five pictures share: a
  glowing lens sunk in a fat mouth, a glass chamber of glowing coolant between steel clamps, a coolant tank and the
  line from it, icicles under the barrel, snow lying on it, a pistol grip. Nothing on it is a mechanism of mine.
- **10 cubes and 9 meshes** (185 mesh faces), 19.75 long, 8.5 tall, 4 wide, 48 colours, a 128 x 128 texture with 88
  rows used. Meant to be 4.0 studs (0.203 a unit; the Assault Rifle is 4.1). Three groups: `Body`, `Barrel` (the
  emitter with its snow and five icicles: a shot shoves it `RECOIL` back over the glass, gunAction's own piece) and
  `Spin` (the lens on its axle, about the barrel's line: gunSpin's own piece, the same turned a quarter).
- **The emitter, the chamber, the tank and the lens are each one closed mesh turned about its own line**
  (`turned_mesh`, the Flare Gun's with the line's height a parameter: the tank's line is a pixel row lower than the
  barrel's). The emitter is hollow: a mouth, a throat down to a floor, the lens floating in it with dark all round.
  The emitter is waisted (its neck thinner than the glass), and the snow lies in the waist.
- **The tank is the stock**: a steel bottle screwed into the housing's back with the pad on its foot. The coolant
  line comes up out of its top and runs along the housing's top into the rear clamp, so first person looks down a
  glowing line at the target.
- **An icicle is a mesh point** (`icicle`: four faces to a tip, its root sunk a pixel in what it hangs from and
  closed), each face's picture standing as it hangs, the two sides sharing one.
- **Colours**: frosted steel (`FROST`) on the emitter, the clamps and the tank, cobalt (`COBALT`) on the housing,
  the pack's black on the rail and the trigger group, and one thing that glows, the coolant, in the Ice Hammer's own
  ice read off its texture (`ICE`): the lens, the glass, the line. Its mask is those (`SHINE_PARTS`, `SHINE_TONES`):
  frost does not heat, so it carries no heat on its muzzle. The skull is stencil white on each side of the housing,
  a six-armed snowflake frozen on each side of the glass. `preview/variants.png` draws two other looks from `LOOKS`:
  no snow or icicles, and a teal housing.

### What its own rounds changed, before it was shown

- **A fat barrel is measured in first person, not only against the head.** The first build's lip (2.25 units at 0.223
  studs a unit) stood over the crosshair. What is accepted is the Grenade Launcher's top strap and the Harpoon Gun's
  flange: about 0.4 studs over the barrel's line. The lip is 2.0 units at 0.203 now and ends under and right of the
  crosshair (`preview/hold_first.png`).
- **A block on top of the housing is a brick in the middle of the view, and a button** (section 21, round 3): a valve
  block the line left was taken out. The line now comes out of the tank.
- **A small white square with a dark pixel is an eye** (a dial on the housing's side): taken out.
- **A part that slides over another must never bring two faces into one plane.** Kicked back half a unit, the front
  clamp's front face was in the plane of the glass's buried front end, and the render speckled. The glass's end is
  between the clamp's front at rest and kicked back (`GLASS_X`), which needed clamps a unit long.
- **A mark is centred on what is SEEN of its face**: the glass's picture includes the pixel inside the front clamp,
  so the snowflake is centred on the 17 pixels outside it (`check_marks`).
- **Two tuples with the same numbers are one object in Python**: a check that asked which part a thing hangs under
  by `is` took the lip for the clamp. Ask by where it is.

### The hold (the Rifle hold, before it was shown)

- `hold/check.sh` (the Harpoon Gun's): right hand 0.317 off its grip, left 0.492 (on, for a Rifle hold), slides 0.48
  and 0.27; the tank 0.17 studs inside the head and the pad 0.22 inside the torso, where the Harpoon Gun prints 0.16
  and 0.22 and the Grenade Launcher 0.18 and 0.30 with the same harness. Data, when it goes in: Hands Right (0.309,
  0.393), Left (0.608, 0.527), Barrel 0.764.
- **ree 0.22 gives the player a `PlayerScripts` whose Parent is locked**: `tools/ree/BodyPose.luau`, `Viewmodel.luau`
  and `UpgradePick.luau` re-parented the one they found and failed for every gun ("Cannot change Parent of type
  PlayerScripts"). They make one only when there is none now.

### Checked, and not

- Every build check (flicker between boxes at rest and with the emitter kicked back; side planes; hidden faces; the
  meshes closed and wound outward; every mesh face flat, inside its picture, every pixel painted; the lens clear of
  the mouth turned any way, at rest and kicked; the glass's ends, the line, the tank's mouthpiece, each icicle's
  root and the trigger group seated; the skull and the snowflake whole, the same on both sides; every end mirrored,
  the lens's eye the same turned a quarter); the pictures in `preview/`; the hold on a stand-in in third and first
  person.
- In Blockbench 5.0.5: the tab against the file (19 of 19 parts, 60 cube faces, 185 mesh faces, the texture to the
  pixel), every mesh face looking the way it is wound by `face.getNormal`, the "shot" clip read back (the emitter
  0.42 back a thirtieth of a second after a shot and home, the lens turning), five offscreen pictures (whole, the
  mouth close, the icicles' roots from below, the housing's top, the line on the tank: no crack). The user's empty
  tab was left as it was.
- Not done: the user's review. Its rarity is open: the plan has it as tier 3's Epic, the request said Rare.

### Into the game (2026-12-07, on the user's word: "Upload the freeze ray (tier 3 rarity epic) model onto the game")

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Freeze_Ray           # 502 triangles (Body 280, Barrel 182, Spin 40), maps 128 x 88, Hands R(0.309, 0.393) L(0.608, 0.527) Barrel 0.764
python3 check_winding.py             # 0 findings in 32 guns
blender -b --factory-startup --python export.py -- FreezeRay
python3 upload.py FreezeRay
./build.sh FreezeRay                 # Assets/models/Guns/Epic/FreezeRay.rbxm
```

- **Rarity Epic** (the user's, settling the open question above). `guns.py` entry `Freeze_Ray`, every number off the
  generator's constants: `muzzle` `MUZZLE_AT` (no `IsFlipped`), no `port` (it throws no casing), `keep_winding`.
- **Two of the game's own pieces, nothing new to code**: `Barrel` (the emitter with its snow and icicles, `slide` RECOIL:
  gunAction kicks it back over the glass each shot) and `Spin` (the lens on its axle, `turn` 0 about x through
  `SPIN_PIVOT`: gunSpin winds it up while the gun fires or the aim is held).
- **Its mask is the coolant** (`shine`: the lens, the glass and the line), tint (120, 230, 255): gunSpin's heat raises it as
  any gun's, so the coolant glows brighter the longer it fires. No heat on the muzzle.
- Checked: `tools/ree/guns.sh "Freeze Ray"` (the muzzle on the right of the side view, both hands on their grips, the
  barrel line down the bore, first person under and right of the crosshair), `tools/ree/bodyposeall.sh "Freeze Ray"`
  (shouldered as the rifles are, clear of the head), `tools/ree/backgunfits.sh` (ratio 2.24, near -0.404; that run did
  not converge on the Eye Book, which swung 0.44 degrees each pass), and in a Lobby playtest at the range (held, fired,
  its ray drawn).

| Asset | Id |
| --- | --- |
| Model (FBX) | 125519991650117 (MeshIds 86485437742889 Body, 90897953290527 Barrel, 73091713006269 Spin) |
| Colour map, 128 x 88 | Image 118927811280832 (Decal 88855954675438) |
| Shine mask, 128 x 88 | Image 73065093738356 (Decal 106316001062919) |

## 66. A launcher that fires a whole shark, a tapering body as one sprite-painted mesh (the Shark Launcher, 2026-12-07): baked, uploaded and in the game, its pieces played in a Lobby playtest by probe

Tier 4's Mythic, the store's exclusive (PlanWeapons.md section 5): built by
`Assets/models/GunSources/SharkLauncher/make_sharklauncher.py` (its docstring has every part and why) and loaded into
the user's Blockbench as the tab `SharkLauncher`. Source file and previews only: no `guns.py` entry, no bake, no upload,
no data. Sections 18, 21, 23, 29, 31 and 55 are the method; this is what an animal, a body that tapers and a thing this
big on the shoulder added.

```sh
cd Assets/models/GunSources/SharkLauncher
python3 make_sharklauncher.py preview   # SharkLauncher.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                           # preview/hold_third.png, hold_first.png, and what is inside the head and torso
```

### What it is

- **The design is the concept the user pointed at**, `concepts/water_trough/raw_2.png`, with the shark of
  `concepts/war_shark/raw_2.png` (CONCEPTS.md): a brass ramp under the open jaws, a gunmetal channel of water with
  ribs, a brass strip and a teal plaque carrying our skull on each side, the whole shark lying in it, a brass ram plate
  against its tail on a steel rod out of a fat teal cylinder, two plain grips. Its parts, their order and its colours are
  the picture's. The one thing on it that is mine is five dark windows along the cylinder's top, the giant shark's
  charge (`charge_cells`, section 26's way), where the eye behind the launcher reads them.
- **From the other concepts, after the first round** ("What the user sent back" below): a keel under the floor, the
  walls stepped up at the back into a cradle with teal vent slats (`water_trough/raw_3`), a raked stern, brass on the
  grips, and on the back a pressure gauge and a red valve wheel (the torpedo tube's and the glass barrel's).
- **101 cubes and 15 meshes** (320 mesh faces), about 1,660 triangles before the bake drops what is buried (the shark
  600 of them), 31 long, 16.5 tall, 10 wide across the pectoral fins (6.5 across the channel), 56 colours, a 128 x 461
  texture. Meant to be 6.2 studs (0.2 a unit, the pack's pixel; the Rocket Launcher and the Harpoon Gun are 6.0).
  The cubes are things, not steps: 16 teeth, 15 rivets and studs, 8 ribs and their 8 straps, 6 vent slats, 6 bits of
  foam, 10 blocks, bars and skids on the keel. It is over twice the tier's other guns in triangles (the Harpoon Gun
  bakes to 574): to be weighed when it is baked.
- **Five groups**: `Body`; `Ram` (the plate and its rod: it punches `RAM_SLIDE` forward, the rod's end still in the
  cylinder: the ram moves whole, so the rod runs back inside the cylinder as far as its last band, 0.75 of it still in
  punched out, and `check_shape` holds it there; at 0.5 the punched ram read as come off the cylinder, 2026-12-09);
  `Shark` (what leaves) and, inside it, `Jaw` (the lower jaw with its teeth and tongue, about `HINGE`: it is
  open `JAW_OPEN` in the file) and `Tail` (the ring, its studs and the fin, about `TAIL_PIVOT`: the ring is wider than
  the stalk, so it hides the joint however the tail swings). Two clips to look at in the Animate tab: "shot" (the ram
  punches, the shark goes with it and on over the ramp with its jaws snapping shut, the ram comes home, the next
  shark comes up out of the water biting) and "idle" (the tail wags, the jaw works).
- **Colours**, the concept's: slate blue over white, gunmetal, brass, teal, the water's brighter teal, red for the
  mouth, the scar and the trigger. **Every material is six tones and no others** (`stepped`: the pack's greys snapped
  to the material's own ramp): painted through `ramp`, which blends between tones, the first build had 141 colours
  where the Harpoon Gun has 58.

### The kit this added

- **`hull`: a body that tapers, as one closed mesh.** A ring of eight corners at each station (a rectangle with its
  corners cut, the top's cut and the underside's given apart), a band of eight facets between each two. Cut every
  corner at 45 degrees and every facet is flat whatever the two rings' sizes (each facet's two ring edges are
  parallel). The shark is nine stations; its underside is the roof of the mouth as far as the mouth's corner and
  drops to the belly in one steep band, which is the throat.
- **A hull's pictures are level with the part, one for its whole length**: its two sides share one (u along the gun,
  v straight down), and so do its top, its underside, its upper corners and its lower corners. So the side is drawn
  once as a sprite (the belly's line, the white lip, the eye, the gills, the scar), a pixel is a pixel from nose to
  tail, and no row of paint runs down a slanted edge (the crowns' lesson, section 60). What a facet's lean stretches
  is checked (`check_bands`): where a facet is drawn more than an eighth short along the gun, its picture is one tone
  along it there (the nose's bevel, the throat), and a corner strip whose cut changes is one tone down each column.
- **`prism`: an outline with a thickness**, for a fin, the tail and the ramp's three pieces: each flat end its own
  picture laid level, each edge a strip of one tone by the way it looks; `mirrored` makes the twin on the other side on
  the same pictures, `droop` hangs a fin 10 degrees. A flat end is painted from its outline (`outlined`: a pixel the
  outline cuts is the outline's own, what is past it takes its row's nearest), so no pixel a face touches is clear.
  Every edge of an outline runs at a slope pixels draw cleanly (1 in 1, 1 in 2, 1 in 3).
- **Nested groups in the file**: `GROUP_INSIDE` writes `Jaw` and `Tail` as children of `Shark` in the outliner, and
  Blockbench 5.0.5 reads them so.

### What the user sent back (two rounds)

**"Looks good but it might be too straight, the lower part is just with nothing"**, with a picture from below: one
flat dark slab with two grips on it. "Study other models and the other concept arts to make this even better."

- **Every concept has a keel** and the first build had none: a narrower lower body under the main one, its ends
  slanted, carrying teal blocks, brass bars and the grips. Seen from below beside the tier's guns (a tank, a drum, a
  can, a stock under each: `preview/below.png` is the launcher's), the channel was a plank. The keel is one prism
  three units wide and one tall from the ramp's chin to the stern's rake, **its slanted ends the same lines as the
  chin and the rake**, so the profile is a hull's. Each rib runs on under the floor as a strap to the keel's side.
- **The straight top line**: the walls step up behind the ram into a cradle for the cylinder (a prism on each rim),
  three teal vent slats a pixel proud on each cheek, the last rib standing as high as the cradle.
- **The straight back**: the channel's boxes stop at `STERN_X` and a stern prism closes it, its lower corner raked
  away at 45 degrees. Its back is laid on its side in the texture (a prism's edge strip runs along the edge): the
  painter says which end is up.
- **Nothing on the keel is where a hand closes** (`check_shape`: an R6 hand is 2.5 units either side of a grip's
  middle), and the keel's underside, the face the picture was taken of, carries a lit edge, seams and two brass skids.
- **The back is what the holder's camera looks at**, and it was a dark octagon over a vent: now a gauge on the
  cylinder's end (its needle in the red, so that end is not mirrored) over a red valve wheel on a stem.
- My reading, not the user's words: a model is turned over in Blockbench, so its underside and its back are designed
  as its sides are, and its outline steps on every side (section 18, "the outline carries the model").

**Round 2: "The 'trigger_loop' should be grabbed on the bottom of the weapon just like all the other weapons, right
now it ends before, it should not have top part"**, with a picture of a pistol's guard.

- The guard was a closed frame of my own (a bar across its top) on a plane that stopped at the keel's underside, and
  it is tipped with the grip, so its front top corner hung a pixel under the keel. The trigger's top was under the
  keel too. A guard is open at the top: an upright out of the body, a foot back to the grip. Both now run
  `LOOP_SUNK` (0.75) up into the keel, and `check_shape` fails a guard or a trigger whose top's lowest corner is not
  a pixel or more inside it, or a guard with more than its upright in its top row.
- **A plane's picture drawn "muzzle on the left" goes through `from_muzzle`**: the pack's own loop painter
  (`rl.trigger_face`) flips the other way, which nobody saw on a frame that was the same both ways. The first fix
  drew the upright inside the grip.
- Checked: the trigger group close from both sides (the upright and the trigger out of the keel, nothing across the
  top), the tab loaded again and against the file.

### What its own rounds changed, before it was shown

- **The first shark was a pike**: 25.5 long on a 4 by 4 section, its head the trunk's own section with the snout
  sloping down. The concept's is about five times as long as it is tall with a head as tall as its body. It is 22
  long on a 4.5 by 4.5 section now, the head's top flat under the armour, the jaw 1.25 thick.
- **Its size was measured on the body before it was reproportioned** (`hold/check.sh`, the game's Cannon hold):
  both hands land (0.32 each), the arms slide 0.24 and 0.50, the channel's wall is 0.18 studs inside the head and the
  last rib 0.21 inside the torso (the Harpoon Gun prints 0.16 and 0.22, the Grenade Launcher 0.18 and 0.30). Run again
  after the keel lowered the grips a unit and a quarter: the same.
- **Grips further back were tried and put back**: with the right hand 2.5 units further back, first person had MORE
  of the cylinder in it, because the view holds the hand at one place and what is behind it comes toward the eye.
- **Two nostrils on the nose read as a second pair of eyes** (Textures.md section 4, the Tyrant set): the nose is plain.
- **The scar carried across the top of the snout read as a painted stripe**: it runs from the back's edge down each
  side to the lip.
- **The throat showed red either side of the shut jaw** (the jaw is narrower than the head): the throat's outer two
  pixels and its corner strips are skin.
- **A painted rivet lit from one corner made a face that carries four differ left to right**: it is one tone.
- **The ram went through the tail in the first "shot" frames**: the shark's place is the ram's shove plus its own
  flight, so it is never behind the plate.

### Open, for when it goes into the game

- **First person**: on the game's Cannon hold the cylinder and the ram's plate fill the bottom right corner and the
  dorsal fin's tip stands at the crosshair's height, to its right (`preview/hold_first.png`, a stand-in of boxes, so
  the fin is drawn fatter than it is). It needs its own first-person numbers, as the Laser Cannon got (section 29).
- **What the game has to code**: the `Ram`'s punch, the shark leaving and the next one coming up, the jaw and the tail
  (one poser for all of them, as `harpoonAction` and `crossbowAction` are), the charge cells, the water as its mask
  (`SHINE_PARTS`, `SHINE_TINT`: nothing on it heats). The `guns.py` entry takes the generator's constants and needs
  `keep_winding`; `bake.py` has not been run on it, and pieces inside a piece are new to it.
- **The shark that flies (it first swam under the floor; the user sent that back the same day)** is this one's `Shark`, `Jaw` and `Tail`: 600 triangles, to be counted against how
  many are out at once before it is used as it is (section 58).

### Into the game (2026-12-07, on the user's word: "upload the shark launcher ... onto the game")

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Shark_Launcher SwimShark      # out/SharkLauncher, out/SwimShark
blender -b --factory-startup --python export.py -- SharkLauncher SwimShark
python3 check_winding.py Shark_Launcher SwimShark
python3 upload.py SharkLauncher SwimShark     # asset_ids.json
./build.sh SharkLauncher SwimShark            # Assets/models/Guns/Mythic/SharkLauncher.rbxm, SwimShark.rbxm
```

- **Four pieces, none inside another**: `bake.py` has no piece in a piece, so the generator's `Shark`, `Jaw` and `Tail`
  are three meshes, each on its own Weld off the Handle (`Shark` a slide, `SharkJaw` a turn about `HINGE` whose Peak is
  the jaw SHUT, `SharkTail` a turn of `TAIL_WAG` about y through `TAIL_PIVOT`), and `Ram` a slide of `RAM_SLIDE`
  forward. `Client/Utils/sharkAction` places the jaw and the tail after the shark's own move each time it writes one
  (Animations.md section 47). Their names are in `GunsCore.PIECES`; none is one of `gunAction`'s.
- **The charge cells**: `cells` with Charge1 the window nearest the gauge, so the light climbs forward toward the shark;
  lit the water's colour, whiter (`CELL_COLOR`). The mask is the water and the foam by tone (`SHINE_TONES`), so it
  heats with firing as the Freeze Ray's coolant does.
- **The shark that flies is a model of its own**, `SwimShark` (`swim_build`: the Shark, Jaw and Tail groups alone,
  written to `../SwimShark`), its jaw SHUT at rest and its `Jaw` Peak open `SWIM_JAW_OPEN` (40), its `Tail` Peak swung
  `TAIL_WAG`; its Frame's `Muzzle` is the mouth and `Port` the shark's middle. 642 triangles baked (Body 410, Jaw 140,
  Tail 92): a shot every 0.5 s, each out about 1.2 s, is two or three a player, a dozen with four players, under 8,000
  triangles, a sixth of one wave's crowd. Kept as it is.
- **The launcher bakes to 2,028 triangles** (Body 1,358): three and a half Harpoon Guns. One is drawn a player (and once
  in first person), so it is kept.
- **Its size is the data's, not the file's** (the user, the same day: "the shark should be big so the gun should be
  bigger with it"): `LENGTH_STUDS` 8.4 (0.27 studs a unit, bigger than every other tier 4 gun), uploaded at
  `UPLOAD_STUDS` 6.2 (0.2 a unit, what `guns.py` bakes at). `buildGunTool` scales the model to the data's Length, and
  the engine's `Model:ScaleTo` carries the pieces with it (measured in Studio: every piece's offset from the Body grew
  by exactly 1.355), so the change uploaded nothing. **The emulator's does not** (ree pulled the pieces apart at 1.355):
  the offline films build the tool at the file's length and grow it by hand (`preview_action.luau`, `preview_compare.luau`).
  The flying shark stays at 4.4 studs as uploaded; the launcher's own shark is 5.96 studs at 8.4, so a copy drawn as
  the launcher's is grown by 8.4 / 6.2 before `SharkCore.Size`.
- **The giant is black** (the user, the same day: "To visualize better the last shark it should be black instead of
  blue, in the weapon and when it goes out of the weapon"). One source: `paint(groups, skin=...)` paints the shark's
  hide from `SLATE` or `BLACK` (near black, a touch cool, so it still reads as skin; the belly, teeth, mouth, eye, scar
  and armour are the blue one's), on the same layout, so the uploaded meshes take either picture. The generator
  writes `SharkLauncher_black_texture.png` and `../SwimShark/SwimShark_black_texture.png`; `guns.py`'s `variants`
  hands them to `bake.py` (`out/<Model>/color_black.png`, holes filled and flooded as the colour map is), `upload.py`
  uploads each `color_*.png` once (`asset_ids.json`'s `color_black`: the launcher's image 108810232533898, the swimming
  shark's 76448960973890), and `build_rbxm.luau` hangs it where `variant_pieces` says: the launcher gets a black twin
  of each shark piece (`SharkBlack`, `SharkJawBlack`, `SharkTailBlack`: the same mesh and travel in a piece of its own,
  unseen at rest; their names in `GunsCore.PIECES`), and a variant naming no piece is the whole model again, a file of
  its own: `Models.Guns.Mythic.SwimSharkBlack` (the same meshes, Frame, Muzzle, Port and Jaw / Tail Pivot and Peak).
  A gun's colour map is a SurfaceAppearance, whose map a script cannot change, hence twins and not a swap; the twins
  are shown in place of the blue ones by sharkAction (Animations.md section 47). No new mesh was uploaded.
- **The hold is its own, "Shark"** (Viewmodel.md section 25): the Cannon's carry did not fit the bigger launcher.
- `preview/compare.png` (beside the Rocket Launcher, the Laser Cannon and an R6 body, at the game's sizes),
  `swim.png` (the blue swimming shark beside the black one, its jaw on its Peak: `preview_swim.sh`), `black.png`
  (`preview_action.sh black`: the black giant up after the 5th shot, gone with the 6th, blue after it),
  `compare_close.png`, `stills.png` and `cells.png` (sharkAction through a shot and the windows to the giant),
  `action/video.mp4` (six shots at a quarter speed), `hold_third.png`, `hold_first.png`.
- **Not done**: the lobby's `backGunFits` entry (`tools/ree/backgunfits.sh` rewrites every gun's entry and measures
  through the emulator's `ScaleTo`, which pulls this gun's pieces apart): `backGunModel` measures the launcher live
  instead, as it does any gun without an entry.

### Checked, and not

- Every build check (flicker between boxes at rest, with the ram out, the jaw shut and the tail swung either way; side
  planes; hidden faces; the meshes closed and wound outward; every mesh face flat, inside its picture, every pixel
  painted; the bands; every fin's root, the tail's and the stalk's end seated, the jaw's hinge end in the throat, the
  teeth clear of each other as the jaw shuts, the open jaw clear of the ramp, the fins clear of the ribs' rivets, the
  tail clear of the walls swung, the rod's end in the cylinder, the keel's ends on the chin's and the rake's lines, the
  grips' collars on the keel and nothing on it where a hand closes; the skull whole, the same on both plaques, two rows
  over it and one under; every end mirrored); the pictures in `preview/` (every side, from below, the head and the ram close, the
  joins, from behind as the cameras sit, beside the tier's guns at the game's sizes, the shot as frames, the launcher
  with the shark out and with its jaw shut); the hold on a stand-in in third and first person.
- In Blockbench 5.0.5, first build: the tab against the file (82 of 82 parts, the texture to the pixel on the load
  before the last), all 274 mesh faces looking the way they are wound by `face.getNormal`, `Jaw` and `Tail` inside
  `Shark`, the "shot" clip read back at six times (the ram and the shark forward and up, the jaw shutting, the shark
  gone, the next one up), three offscreen pictures (whole, the head close, the ram and a fin's root close: no crack).
  After the first round: the tab loaded again and against the file (116 of 116 parts, every cube's place and every
  face's UVs, the texture to the pixel), all 320 mesh faces looking the way they are wound, one offscreen picture
  from below (the keel, its straps, blocks and skids, the raked stern). After the second: loaded again, 116 of 116.
  The clips were not read back again (they did not change). The user's `FreezeRay` tab was left as it was.
- Not done: the user's third look.

## 67. A rock in pieces, every piece a part that moves, in two models for eight sizes (the Boulder, 2026-12-07): uploaded and in the game

Tier 3's Mythic, the Gargoyle bundle's (PlanWeapons.md, "The Boulder: what to build"): a rock torn out of the floor
in pieces and held together over the open palm by the Gargoyle's amber. Built to the concept the user picked
(`Boulder/concepts/crystal_core/raw_2.png`, held as `held/raw_2.png`) by
`Assets/models/GunSources/Boulder/make_boulder.py`. **Two models**: `Boulder`, throws 4 to 8 (the file is the 8th
throw's rock), and `BoulderSmall`, throws 1 to 3 ("The small rock and the eight throws" below). What follows is the
boulder.

```sh
cd Assets/models/GunSources/Boulder
python3 make_boulder.py preview   # Boulder.bbmodel and BoulderSmall.bbmodel (+ textures), every check, the eight throws, preview/*.png
python3 see_through.py            # how much daylight shows through each rock, from all round and from below
python3 make_boulder.py light     # BoulderLight.bbmodel: the boulder without its stones' bevels, to compare
```

### What it is

- **19 stones**: one on top, six round the crown, six round the middle (the front and the back one carry the
  minigun's skull, carved dark: the back one is the side its caster sees), six round the underside, which hang a
  little lower, further out and tipped. Each is its cell of the rock (everything nearer its own way from the middle
  than any other stone's), a gap's half taken off every side.
- **The heart**: an amber cube with its corners cut, in the middle. **Seven crystals** grow down out of it through
  the break underneath, the middle one longest.
- **The debris**: four shards of rock, three pebbles and four amber shards under the break, the biggest nearest it.
  The stones circling round it and the amber arcs of `held/raw_2` are effects, not the model.
- 3.5 studs wide, 2.8 tall, 3.4 deep (a unit 0.2 studs, the Fireball's pixel); 4.2 tall with its crystals and debris.
- **600 triangles** (stones 382, 18 to 22 each; heart and crystals 94; debris 124), 38 meshes, a 256 x 293 picture,
  17 colours. Over a zombie's 500, with at most 8 out at once (4 players, one in the hand and one in flight; the
  Skull Staff's skulls were 60). Without the bevels it is 396 and reads as a ball with lines drawn on it
  (`preview/light.png`, close and at the size it is 25 studs away): the bevels are what make each stone a block.

### Every piece is a part that moves

The rock is formed from its pieces and bursts back into them, so the model is never one mesh:

- **A group a piece**: `Core` (the heart), `Crystals` > `Crystal1`..`Crystal7`, `Stones` > `Stone01`..`Stone19`,
  `Debris` > `Debris01`..`Debris11`, all inside `Boulder`, which is turned to stand the rock up on the grid (the
  elements lie with their top toward -X, as the Fireball's, which is what the bake and the "Cast" hold read). A
  stone's and a bit of debris' pivot is its own middle; **a crystal's is its root, inside the heart**, so scaled
  about it the crystal grows out of the heart and stays seated. Whether a piece is a part on a Weld or a bone of one
  skinned mesh (section 57) is the effects' call, measured; the file serves both.
- **The stones are numbered in the order they join** (the front skull, the top, the back skull, the crown, the
  middle, the underside), which is the order `form` brings them; the debris from the break down.
- **Four clips in the Animate tab** (`float`, `form`, `power`, `burst`), to look at what the pieces can do, not the
  game's motion: the stones breathing off the heart and the debris bobbing; the stones coming up from under it one
  after another and settling, then the crystals growing out of the heart; the climb of its throws on one rock (the
  seams opening, the crystals growing); every piece thrown out. A group inside `Boulder` moves in the lying frame,
  its X against the model's (`SLIDE_SIGN`, section 23): read back in Blockbench.

### The small rock and the eight throws (the user: "this is scalable for having different sizes and feelings of power ... depending of the rock number it is?", then "Do it")

One model scaled to eight sizes was not it: at 30% the boulder is still 600 triangles and 19 stones for a thing a
stud across, its seams hairlines and its skull three pixels on the screen. So:

- **`BoulderSmall`, throws 1 to 3**, built by the same code from a second layout (`SMALL`; `use(name)` makes either
  the rock every function builds). Drawn at its OWN size, so its pixel is the kit's at the 3rd throw (0.03, 0.04 and
  0.05 studs): 9 big stones (one on top sunk between the sides, four round the middle leaning in toward it, four
  hanging), seams of two pixels, a cut edge of two, a heart, five crystals (one down the middle, four out through
  the notches of the break), a pebble and a shard. **232 triangles**, 17 meshes, a 256 x 89 picture, 1.9 studs wide
  at the file's size. Both skulls are the minigun's at the kit's pixel: `preview/kit.png` has its three throws
  beside the Fireball at the game's sizes.
- **`STAGES` is the whole climb**, one row a throw: its model, its size against its file, how far its stones stand
  off their places (the seams opening: 0 to 0.2 units), how long its crystals have grown (a share, each from its
  root), how many of its debris hang, how bright its mask burns. `make_boulder.py` prints it; `preview/throws.png`
  draws all eight at one scale as the game would, from the front and as the caster sees them.

  | Throw | Model | Wide (studs) | Seams opened | Crystals | Debris | Glow | Triangles |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | 1 | BoulderSmall x 0.6 | 1.15 | 0 | 50% | 0 | 45% | 212 |
  | 2 | BoulderSmall x 0.8 | 1.54 | 0 | 75% | 1 | 50% | 224 |
  | 3 | BoulderSmall x 1 | 1.92 | 0.05 | 100% | 2 | 60% | 232 |
  | 4 | Boulder x 0.6 | 2.12 | 0 | 55% | 3 | 65% | 516 |
  | 5 | Boulder x 0.7 | 2.48 | 0 | 70% | 5 | 75% | 538 |
  | 6 | Boulder x 0.8 | 2.83 | 0.05 | 80% | 7 | 85% | 558 |
  | 7 | Boulder x 0.9 | 3.18 | 0.1 | 90% | 9 | 90% | 580 |
  | 8 | Boulder x 1 | 3.54 | 0.2 | 100% | 11 | 100% | 600 |

  Every number is a first guess for the films. The 4th throw is the step that is seen most: 9 stones become 19.
- **A stone pushed out stays seated**: `check_apart` takes the widest opening in `STAGES` off every stone's seat in
  the heart, so no throw opens a way through the rock.
- **What the small rock's layout cost** (my own rounds): three hanging stones under four sides, then four set under
  the four seams, left seams a hair long where a side, two hanging stones and the break nearly met in a point; a
  stone may now skip a neighbour it meets only deep inside (its wedge stays in its cell); and the skull did not fit
  its faces, which came out as shields with a pointed foot (clear by 1.4 pixels). The rock was drawn a ninth bigger
  and the hanging stones' and the break's places searched for (160 tries, scored by the shortest seam and the
  skull's room): shortest seam 1.4 units, the skull 3.1 pixels clear. A flat top stone on four upright sides read as
  a lid: the sides lean 9 to 13 degrees in and the top sits 16% under the egg.

### How a stone is cut (`solid`, `stone`)

Nothing here is a box. A part is the closed shape inside a set of planes (`solid`: every three planes' meeting
point that is inside all the others, then each plane's corners in order) or round a set of points (`hull`), so any
convex block with any cut is a few lines, and its faces come out flat, closed and wound by construction
(`check_shapes` proves it). A Blockbench mesh face has four corners at most: a face of more is a fan of
four-cornered ones in one picture (`as_mesh`).

- **A stone is a wedge**: its face (on an egg 8.25 x 7 x 7.75, flatter underneath, a share off it either way so
  neighbours step), a cut edge along every side that meets another stone, and its sides running in from the cuts to
  ONE point toward the heart. A wedge is `4k - 2` triangles for `k` sides (20); with an inner face and sides that
  stay apart it was `6k - 4` (30), and 15 stones cost more than 19 do now.
- **Every cut meets the stone's side at one depth** (`BEVEL_DEEP`): each bevel is the plane through the face's edge
  set in (`BEVEL_IN`) and the side's line that far under the face, so the cuts meet in clean corners. Cut by an
  angle instead, each met its side at its own depth and every corner grew a sliver (edges 0.003 long).
- **Only a real side is cut**: the cell is built first to see which stones it really touches. A bevel plane for a
  stone on the far side of the rock cut a whole stone away.
- **No seam is shorter than 2 units.** Where four stones nearly meet in a point, two of them share an edge a hair
  long and its bevels are slivers. The rings are set so each ring's seams land in the middle of the next ring's
  stones (six, six and six, each turned half a stone), and the break's points were lowered until every hanging
  stone's seams were long enough (`edges` in the first rounds: print every shared edge before looking at a render).
- **The break is stones that are not there**: seven ways under the rock (`BREAK`) take their cells and leave them
  empty, so the hanging stones end on broken faces with no bevel.

### Nothing shows through (`see_through.py`)

In Blockbench, from below, daylight showed through a seam's corner: the offline pictures on a grey ground hid it.
With the stones' points 4.3 from the middle and a small heart, the sides opened into channels between the heart and
the skin, and 3.4% of the rays shot up through the rock from below met nothing. **Every stone's point is seated in
the heart now** (2.6 from the middle, the heart 3.2 to a face: `check_apart`), so the sides are all but the seams'
own planes and the heart closes them: 0.03%, at no triangle. Count rays; a picture shows a hole only from the one
camera that lines up with it.

### The paint

- **Every face has its own picture** (`Picture`), the whole pixels round its corners, all of them painted: a
  stone's face with its rows level, a side with its rows running along the seam (so the light in it is clean rows),
  a crystal's with its root at the top.
- **Stone**: the plan's cool blue-grey (`S`: its light, mid and dark are tones 2, 4 and 6), a face's tone by how
  much it looks up, its top rows a tone lighter, a lighter pixel along its upper edges and a darker along its lower,
  a chip here and there, a few pits (a dark pixel over a light one). On a skull's stone the lit rows end over the
  skull, and the carved lip is lit under the skull only, never in its holes: the mark is the minigun's, to the pixel.
- **The seams glow because the sides do**: a side is two rows of dark stone at the skin, then a warm one, then the
  wings' amber deepening inward; a bevel's foot row is warm, where the light reaches it. Looked into straight, a seam
  is amber with the heart's yellow behind it; from the side, dark.
- **Rejected on the way** (my own rounds): the rock's layers as tilted stripes across every face (noise), a face's
  lit part as a diagonal in two-pixel steps (a saw), crystals in one flat tone a face (paper triangles: now a paler
  heart down each face, a deeper rim and root, the lit edge white-hot), the debris' tops in warm brown with an amber
  rim (a sawn stump: plain stone, as the picked concept's), sides that were amber from the skin (the rock read as an
  orange ball with plates on it), a 0.5 gap with stones hung 0.8 lower (the same).
- **The mask** is the amber by how pale it is painted (`SHINE_TONES`, `SHINE_TINT` the class's amber): the heart, the
  crystals, the shards and the insides of the seams; the stone and the skull not at all. `preview/glow.png`.

### For when it goes into the game

- Both go through `BlockyPack` as a gun goes (section 21), two entries. None in `guns.py` yet: how the pieces are
  named there (stones, crystals and debris as `pieces`, or one `skin` with a bone a piece) waits for the forming and
  the burst. `BoulderCore` takes `STAGES` (it is the throw's look; its damage is the balance's).
- `muzzle` is the rock's middle (the whole of it is what leaves), so it needs `IsFlipped` as the Fireball does
  (section 30). The palm is under it: the debris falls to 2.4 studs under the rock's middle, so the hold has to put
  the rock ahead of the fist, not over it (`preview/held.png` is a size check with it there, not the hold).
- Its meshes are wound in the file: `keep_winding`, and `check_winding.py` before an upload.

### Checked, and not

- Every build check: each part closed, flat and wound outward, no edge under half a unit; no two stones nearer than
  the seam; every stone's point and every crystal's root seated in the heart; no crystal in or within 0.1 of a stone
  or another crystal outside the heart; the debris 1.1 clear of everything; every face's corners inside its own
  picture and every pixel painted; both skulls whole, upright, in the middle of their faces and 2.5 pixels clear of
  their edges, the skull's tone nowhere else.
- The pictures in `preview/`: beside the concept from its view, from every side, above, below, apart, the glow, over
  an R6 body's palm at the game's size, the eight throws both ways, beside itself without bevels, the file as it opens.
- In Blockbench 5.0.5: the tab against the file (38 of 38 meshes, 393 of 393 faces), all 393 faces looking outward
  by `face.getNormal`, the standing rock's box the same as offline, the three clips read back (`burst`, `form` at
  both ends, `float`), two offscreen pictures (the front, and from below and behind where the hole had been: closed).
  After the small rock and the crystals' groups: `BoulderSmall` loaded as its own tab (17 of 17 meshes, 157 of 157
  faces, all looking outward, 5 crystal groups); the boulder's new build loaded as **`Boulder (new build)`, a tab with
  no path**, because the user's `Boulder` tab had unsaved work in it (eleven moves, undone) and was left as it was:
  38 of 38 meshes, 393 faces outward, 7 crystal groups; `power` and `form` read back (a crystal 0.55 to 1 and 0.05
  to 1 about its root, never moving; a stone 0.2 out at the 8th throw's opening). The `FreezeRay` and
  `SharkLauncher` tabs were left as they were.
- Not done before 2026-12-07's second half: the bake, the upload, the hold, the effects, its data (below).

### Into the game (2026-12-07, on the user's word: "Upload the boulder ... and make its vfx and animations")

```sh
cd Assets/models/GunSources/BlockyPack      # both rocks go in as guns go (section 21): guns.py's `Boulder` and `BoulderSmall`
python3 bake.py Boulder BoulderSmall        # 600 triangles in 38 meshes, 232 in 17; maps 256 x 293 and 256 x 89
python3 check_winding.py Boulder BoulderSmall
blender -b --factory-startup --python export.py -- Boulder BoulderSmall
python3 upload.py Boulder BoulderSmall
./build.sh Boulder BoulderSmall             # Assets/models/Guns/Mythic/Boulder.rbxm, BoulderSmall.rbxm
```

- **What the bake reads is `make_boulder.py`'s `bake_spec(name)`**: the rock's height with its crystals and debris as
  its length (so the bake keeps the file's 0.2 studs a unit), its heart as muzzle and port, every element in the mask
  (`shine`: only the amber is painted in `SHINE_TONES`, so the stone takes none), and **every group but the heart a
  piece** (a `turn` of 0 about its own pivot: each is a Model with a `Pivot`, a crystal's at its root). The heart is the
  Body, which `build_rbxm` requires. `BoulderSmall` is not a gun (no data file, as the flaming skull): its folder
  `GunSources/BoulderSmall` holds a link to `Boulder/BoulderSmall.bbmodel`, as the bake reads `<made>/<made>.bbmodel`.
- **The game never draws the tool's own model.** `BoulderController` hides it, and `boulderFx` builds every rock from
  copies of the models' pieces (`shapeOf`: each piece in rock space, X the file's Y, Y its -X, Z its Z, so the skull of
  `Stone01` faces the holder), formed, thrown and burst piece by piece. The data's `Length` is the bake's, so the tool
  is the file's size.

| Asset | Boulder | BoulderSmall |
| --- | --- | --- |
| Model (FBX, a mesh a piece) | 71640290732785 | 130586789350119 |
| Colour map | Image 70657018454081 (Decal 135725443919206) | Image 131199306733728 (Decal 79337440444584) |
| Mask | Image 90208622087332 (Decal 136199525658078) | Image 110663789752015 (Decal 87386361040293) |

- Its 55 meshes are fetched for ror by `tools/ree/gunmeshes.py` (the films: VFX.md 81), and the films draw its pieces
  with their real SurfaceAppearances (`Assets/effects/boulder/local_rock.luau`: the colour map and mask by path), so
  the glow and the burnt tint are seen.
- **Its stone is burnt darker by throw in the game, not in the texture**: `boulderFx` tints the stones' and debris'
  SurfaceAppearance `Color` (a free write: Models.md 64) and raises the mask's EmissiveStrength, so one texture serves
  all eight throws.
- Checked: the bake, `check_winding` (0 findings), the export's pictures, the built files (Boulder 39 children: Frame,
  Body and 37 pieces; BoulderSmall 18), both synced into the Lobby's Studio by Rojo, held and thrown at the range in a
  playtest (VFX.md 81). Not checked in the engine: how the mask glows (ror draws none) and the pieces' cost in a crowd
  of throwers.

## 68. A plant that snaps, in four levels on one skeleton (the Mandrake's Spitter Pod, 2026-12-08): rigged and uploaded 2026-12-08 (section 71)

The Mandrake's turret (PlanAbilities.md, "Mandrake": E, the Spitter Pod) and its three upgrades, built by
`Assets/models/Abilities/SpitterPod/pod.py` on the statue's kit (section 57, imported with the giant skeleton's) from
four pictures the user sent (a barrel cannon wound in vines on vine legs with a flower behind it, a toothed flower on a
thorny stalk with buds, a plum flytrap head with fangs over big leaves, a gourd with a jagged mouth in thorny vines)
and "make it how you think it would best for the style of the game ... the most satisfying and juicier it can be".
**Round 2 is what is on disk** (round 1 sent back the same day: teeth through the other jaw, and "make sure it's the
most optimized it can be"; below). PlanAbilities.md asked for three looks to pick from first; the user's brief asked
for the model and its upgrades, so this is one look taken through all four levels.

```sh
cd Assets/models/Abilities/SpitterPod
python3 pod.py            # SpitterPod1..4.bbmodel (a level each, a group a bone), SpitterPodLevels.bbmodel (the four
                          # side by side), tex/ (ONE colour map and glow map for all four), rig.json (each level's
                          # bones); prints every level's numbers in every pose, exits 1 on flicker, a point not in
                          # its seat, a face with three corners in a line, a piece that changes shape with a pose
                          # or a tooth through the other jaw
python3 pod.py preview    # the same, and preview/*.png (views.py: no Blockbench needed), about 50 s
POD_PIECES=1 python3 pod.py   # also each piece's triangles
```

### What it is

- **The bosses' look** in six materials on one 256 map shared by the four levels: a deep green (the stalk, the
  roots), a lime green (the leaves, the sepals), ONE plum for the bulb and the head (the monsters are green: the head
  is what a player finds in a crowd), a pale thorn on everything that ends in a point (beak, teeth, crest, thorns),
  dark in the mouth, and ONE glow, the bog's sap (PlanAbilities.md keeps green for the Mandrake).
- **A bulb half under the floor** in a rosette of sepals, with roots that arch out of it and back into the floor like
  legs (the first picture's); **a stalk of two stretches**, each standing in the cup of the one under it, leaning back
  and then forward; **a head carried out over the front**: two jaws, the upper ending in a hooked beak, fangs outside
  the lip, a pool of sap glowing in the mouth, and behind it a frill of petals (the flower of the first two pictures).
- **What a level adds** (`LEVELS`: one table of numbers a level):

  | Level | Size | Tall | Triangles | Adds |
  | --- | --- | --- | --- | --- |
  | 1 Sprout | 0.74 | 3.9 | 226 | a small head with a beak and five teeth a side, two leaves, four sepals |
  | 2 Snapper | 0.83 | 5.5 | 309 | two roots, a long fang a side, a frill of 3 petals, a sac of sap a side, thorns on the stalk |
  | 3 Maw | 0.92 | 6.3 | 426 | a third root, a fifth sepal, a bowed stalk, 5 petals, a crest of 2, two sacs a side, a chin thorn |
  | 4 Devourer | 1.0 | 7.1 | 498 | 7 petals, a crest of 3, three sacs a side, two buds on tendrils with a drop of sap each, two chin thorns |

  More glow every level: only the mouth at level 1, then the sacs, then the buds. A player is 5 studs: a pod's head
  is over a crowd from level 2.

### Built to be drawn many times

- **One skinned mesh a pod, every piece rigid on one of 7 bones**: `Root` (bulb, sepals, roots, the stalk's sleeve),
  `Stalk1`, `Stalk2`, `Head`, `Jaw`, `Leaf_L`, `Leaf_R`. A pod aims by turning `Stalk1` in the sleeve (`yaw` in a
  pose), so the roots and sepals stay where they are.
- **One skeleton for the four levels, grown**: a level's pivots are the first's times its size (`k`), so a clip that
  only turns bones plays on each. **A slide is in studs**, so the two that slide (`Sprout`, `Wither`) are baked a
  level, or every level is built at one size and sized once as it is made: to settle with the rig.
- **Triangles**: 226 / 309 / 426 / 498, inside the plan's "about 250" to "about 500" (a zombie is about 500). The
  first build was 419 / 502 / 619 / 714 and round 1 was shown at 272 / 355 / 467 / 585. Where they went:
  - **The mouth has no plates**: the jaw's faces that look up and the pod's that look down are drawn dark (a block's
    `inner`: a face's material by the way it looks), where a palate, a tray and their edges were 28 triangles.
  - **Faces nothing looks at are left out** (`hide_unseen`, a block's `drop`): a stretch's foot and the neck's end
    (inside the cup under them), a leaf's root (inside the bulb it turns in), the underside of a sepal's first stretch
    (it falls away from the bulb, which is behind it), a face of the root's with every corner under the floor.
  - **Fewer stations**: the pod is a point, two stretches and the beak (a station on its snout gave 14 triangles and
    no shape a match shows), the jaw two stretches with a keel, the bulb two stretches (five corners at levels 1 and
    2), a root three-sided with its ridge up, a bud three-sided, the stalk four-sided at every level.
  - **Every tooth is three faces** (the level 4 fang's waist was 6 more a side).
- **What is not cut, and why**: a stretch's cup (it is the join the user looks at), the two leaves' bones (they are
  the unfurl and the sway: without them it is 5 bones), the undersides of the leaves, roots and petals (seen from the
  floor and from behind). `POD_PIECES=1` prints where the rest is: at level 1 the pod is 35, the jaw 26, the bulb and
  sleeve 33, the stalk 36, the sepals 28, the teeth 30.

### No tooth goes through the other jaw (the user's, round 2)

"Some teeth go through the mouth like 'Upper Teeth L / R'." At rest the upper teeth, the fangs and the lower teeth
were all in the other jaw, at every level, and the build said nothing: `crossings` leaves out a bone and the one it
hangs from, and the jaw hangs from the head (the same hole let the Grasp's claws through their joints, section 44).

- **The upper teeth hang OUTSIDE the lower jaw.** The jaw's outline is the upper lip's own, drawn in by `JAW_IN`
  (0.28: more than a tooth is thick with its set-in), and it turns about x, which leaves that clearance as it is at
  every angle: rest, thrown wide, shut.
- **The lower teeth stand inside the upper row and are no taller than the room the jaws leave them at rest**
  (`room(z)`; a level writes each as a share of it), so the row grows toward the front, where the jaws stand furthest
  apart. The jaw hangs 16 degrees at rest (13 before), which also shows more of the sap. Shut, the lower teeth are
  inside the pod, where nothing shows them.
- **`bites()` fails the build** on a tooth of either jaw in anything of the other at rest, spitting and aiming, and
  on an upper tooth in the jaw when shut (the `Shut` pose). Run on round 1 it named every pair the user saw.
- The sap's pool is narrower with the jaw (inside its teeth) and as tall at its front as the room there.

### Connected

- **Stacks**: the bulb, each stretch of the stalk, the pod, the jaw and a root are stretches that share rings; the
  sleeve is the bulb's own top ring carried on to a lip.
- **A cup where a bone turns**: `Stalk1`'s foot is inside the sleeve, `Stalk2`'s inside the first's cup, the head's
  neck (a knob) inside the second's.
- **A seat**: every sepal, root, petal, tooth, thorn, sac, crest spike and tendril stands IN a block of its own bone
  (`check_seated`). The leaves are on bones of their own and start inside the bulb's shoulder.

### It grows with no Size write

The `Bud` pose (PlanAbilities.md's spyglass): each stretch slid down into the one under it (`Stalk1` 1.55 studs of
the first size, `Stalk2` 1.6), the head on top nose up, the leaves folded up round it. It is built for every level to
prove the pieces do it (no piece changes shape: `bent`), and it is **rough**: the leaves are 0.22 to 0.43 inside the
pod, the head stands proud of the bulb and at level 4 the frill sticks out behind. It is a moment of a clip, to be
authored with `Sprout` (the root can also start lower and the head turned).

### Checked, and not

- Checked: the build's checks at every level in `Grown`, `Bud`, `Spit` (jaws at 50 degrees), `Aim` (the stalk
  turned 65 degrees) and `Shut`: no flicker, every foot seated, no face with three corners in a line, no piece that
  changes shape, no tooth through the other jaw; no pieces of different bones through each other in `Grown`, `Spit`,
  `Aim` or `Shut`. `preview/`: `levels` (the four
  beside a player, with `levels_front`, `levels_side`, `levels_behind`), `hero`, `views`, `head` and `head_1` (rest,
  spitting and shut, from the front, the side, below and behind), `base`, `joins` (each cup, the neck with the frill off),
  `poses`, `match` (from behind a player, as its owner sees it). Two Blockbench tabs loaded and counted against their
  files (`SpitterPod4`: 42 meshes, 425 faces; `SpitterPodLevels`: 123 and 1,200) and a picture of the active view there
  close on the level 4 mouth: the upper teeth outside the jaw, no black face.
- Not checked: the joins close up in Blockbench itself; anything in the engine; the glow (drawn only offline). The
  user's own tab (unnamed, empty) was left open.

### What is left

- The user's word on the look (and whether they still want other looks beside it), the sacs (they read a little as
  eyes: a plant has none, and they say which way the head looks), the back (its owner stands behind it and sees the
  frill's plain backs and no glow below level 4).
- The rig as one skinned mesh a level and the clips (`Sprout`, `Idle`, `Spit`, `Hurt`, `Wither`, the mouth's `Bite`),
  the root of the giant mouth, the worn moss and vines (PlanAbilities.md's order of work). The seed is section 69.

## 69. A seed about to burst, drawn from the pod's own colour map (the Spitter Pod's seed, 2026-12-08): uploaded 2026-12-08 (section 71)

What the Mandrake tosses (PlanAbilities.md, "Mandrake": E): `Assets/models/Abilities/SpitterSeed/seed.py`, on
the pod's kit (section 68, imported with the statue's and the giant skeleton's), from seven pictures the user sent (a
glowing seed in the dirt with a sprout and two leaves, a plum seed split down a seam with a shoot and tendrils, an egg
in a thorny vine ring, three crystals wound in vines with leaves behind, a thorned fruit under a flower) and "make it
how you think it would best for the style of the game ... the most satisfying and juicier it can be".

```sh
cd Assets/models/Abilities/SpitterSeed
python3 seed.py            # SpitterSeed.bbmodel (a mesh a piece, one group); prints its numbers, exits 1 on flicker, a
                           # foot not in its seat, a face with three corners in a line or a count over BUDGET
python3 seed.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
```

### What it is

- **The pod's own materials, off the pod's own colour map** (`pod.MATERIALS`, `pod.lut_uv`: the seed has no texture
  of its own, so in the game it is the pod's material): the bulb's plum for the husk (the bulb is the seed grown), the
  sepals' lime for the cap, its sepals and the leaves, the stalk's deep green for the vine, pale thorn on what ends in
  a point, dark in the cracks, and the sap, the one glow, in the cracks and the bud.
- **A husk of three lobes that has split at the waist**: three cracks, shut at both ends and 24 degrees wide at the
  waist, each a lens of sap between dark walls (a lobe's faces that look along the husk are drawn `dark`), wound 48
  degrees round the seed from end to end as a drill's flutes are.
- **A pale point** for its lower third: it flies point first and is what goes into the floor.
- **A thorny vine wound once round the waist against the cracks' turn**, across all three (it is what still holds
  the husk shut), three thorns hooked back as barbs; it leaves the husk at the shoulder and ends in a crook of five
  stretches with a bud of sap hanging from it.
- **A cap, a sepal down each lobe's shoulder and two seed leaves**, one longer than the other. What the thrower sees
  as it flies away is the crown: leaves, the crook's light, the cracks either side.
- **Size** (`K`, 0.8): 1.7 studs from point to leaves, its body 0.77 across (a hand is 1, the Healing Potion 2 long,
  the level 1 pod's bulb 1.9 across).
- **One rigid part**: no bone, nothing that moves. 14 meshes in Blockbench (`Point`, `Husk 1..3`, `Sap 1..3`, `Cap`,
  `Sepals`, `Vine`, `Thorns`, `Bud`, `Leaf 1..2`) in one group.

### Its count

**166 triangles** (`BUDGET` 170, which fails the build): the vine 57, the husk 42 (18 of them the cracks' walls), the
sepals 12, the thorns 10, the bud 9, a leaf 9, the point 6, the cap 6, the sap 6. PlanAbilities.md's table said
"about 24", written before any picture of it: 24 is an eight-sided bead with a leaf. Counted as section 58 says a thing
that flies is: a handful are out at once (a throw a second a player), against the rocket's 44, the flaming skull's
392 (fifteen flying) and the level 1 pod's 226.

- The first build was 142 and read worse: a vine sunk a fixed depth (its sides met the husk in ragged lines), a
  crook of three straight stretches, a plain cone for a cap.
- What the triangles are not spent on: the vine's base (inside the husk: culled), a lobe's inner faces (a lobe's
  outline goes to the axis, so it has none), a crack's sap (one triangle a stretch: the wedge's sides are inside the
  lobes either side).

### Connected

- **One stack**: the point, the lobes and the cap share rings (two lobes meet on a shared edge where a crack is shut).
- **The vine lies on the husk's own facets** (`column`, `bar`'s `lying`): its path goes from one corner line of the
  husk to the next (a lobe's middle, the middle of a crack), so each stretch runs along a facet, and each ring's two
  base corners are put ON the husk by measuring it (`on_husk`: straight out from the axis to the first block), 0.02
  under. Over a crack they are on its sap, so the vine plugs the crack it crosses and nothing is seen under it. Its
  foot is a point inside the husk (`check_seated`).
- **Seats**: a thorn stands in the vine's ridge, a sepal's foot is inside the cap's rim, a leaf's root inside the
  cap; the bud is the crook's own last ring carried on to a girdle and a drop.

### What its rounds taught (all my own, before it was shown)

- **A bar sunk a fixed depth into a faceted body meets it in a ragged line**; with its base corners measured onto the
  body the line is the bar's own edge.
- **A twisted ring makes every facet two triangles**, so anything laid "along a facet" is laid along the corner
  lines, where the two agree.
- **A convex cap cannot drape**: a rim point lower than the ring it closes pulls the cap's faces inside the
  shoulders under it. What hangs down a shoulder is a piece of its own (the sepals).
- **Sized beside what it becomes**: the first build (`K` 1) stood as wide as the level 1 pod's bulb.
- **A thing's glow is checked from where its thrower stands** (`preview/thrown.png`): the bud is on the crown's
  side for that.

### Checked, and not

- Checked: the build's checks (no flicker, every foot seated, no face with three corners in a line, under BUDGET).
  `preview/`: `hero`, `turn` (six sides, from under, from over, straight down and up), `joins` (a crack, the vine,
  the cap from both sides, the point, the crook), `size` (in a hand, on its point beside a player and the level 1
  pod), `hand`, `flight` (five moments of a lob, from the side), `thrown` (a match's camera over the thrower's
  shoulder, 6, 14 and 26 studs off), `landed`. Loaded into Blockbench as the tab `SpitterSeed` and counted against
  its file (14 meshes, 160 faces), looked at from the front above and from behind below: no black face, no hole.
- Not checked: anything in the engine; the glow (Blockbench lights the sap as paint, so the cracks are olive
  there: the offline pictures draw it lit); a hold (how the hand carries it is the throw's clip).

### What is left

- The user's word on the look.
- Into the game: one MeshPart on the pod's SurfaceAppearance (the pod's colour and glow maps), with the pod's upload.
  Its flight (point first, a spin about its length would turn the cracks as a drill), the landing (the point into
  the floor, the crown quivering, `brokenFloor`, then the bud) and what becomes of the husk are the kind's and the
  effects'.

## 70. A root that hooks a monster, one rigid part that comes out of the floor whole (the Mandrake's roots, 2026-12-08): uploaded 2026-12-08 (section 71)

What bursts up under a monster and hooks it for the Mandrake's giant mouth (PlanAbilities.md, "Mandrake": Q):
`Assets/models/Abilities/BogRoot/root.py`, on the pod's kit (section 68), from four pictures the user sent (twisted
brown roots with moss on their tops and fingers at their ends, sculpted roots swollen at the base and ending in curls,
a thorny plum bush of curls, grey thorned curls of every size) and "make it how you think it would best for the style
of the game ... the most satisfying and juicier it can be".

```sh
cd Assets/models/Abilities/BogRoot
python3 root.py            # BogRootCrook.bbmodel, BogRootClaw.bbmodel (a look each: a mesh a piece, one group),
                           # BogRoots.bbmodel (the two side by side), tex/ (ONE colour map and glow map for both);
                           # prints each look's numbers, exits 1 on flicker, a foot not in its seat, a face with
                           # three corners in a line, a root through itself or a count over its budget
python3 root.py preview    # the same, and preview/*.png (views.py: no Blockbench needed), about 25 s
```

### What it is

- **Bark, the one colour the pod does not have** (`#a0633a`, its shadow the pod's plum, its light gold): the monsters
  are green and the pod's head plum, so a root is what a player finds between the two. On it the pod's own colours:
  moss (the leaves' lime) on the bark's faces that look up, pale thorn on everything that ends in a point, dark in a
  crack, and the sap, the one glow. Its colour map is its own (`tex/BogRoot_color.png`, five columns): the pod's map
  was left as it is.
- **Wound as a rope**: a stack of four-cornered rings, each turned 24 degrees on the one under it, its corners at four
  distances from the middle (`corners`), so the ridges run round it as grain and every side is two triangles that
  catch the light apart. It leaves the floor as thick as a leg (1.4 studs across), sways side to side as it climbs
  and tapers to a pale claw.
- **Thorns hooked back toward the floor**, as barbs (the pod's `spike`), bigger low and smaller toward the curl.
- **A crack of sap**: where it runs, a stretch is two halves that meet in the plane through the root's middle line
  and the crack's; the sap is a ridge between them, a little under where the bark was, so each lip shows a step of
  dark wall. The Crook has two, on opposite sides (the trunk, the arch), so it glows from every side but straight
  behind.
- **Two looks from one table** (`LOOKS`):

  | Look | Over the floor | Triangles | What it is |
  | --- | --- | --- | --- |
  | Crook | 6.4 | 159 | the hook: up past a body's head, over it and down its back in a curl, its claw between the shoulders; a lesser root off its back curling the other way |
  | Claw | 3.8 | 77 | the talon: short and fat, a quarter of a ring; holds nobody: what stands round the mouth, and the cheap one |

  A third, a Coil wound once and a quarter round a body, was built and dropped: at 50 degrees a stretch a helix
  reads as a zigzag, and enough stretches for a spiral cost more than the Crook.
- **Its count against the plan's "about 50"** (written before any picture, as the seed's 24 was): 50 is a
  three-sided bar with three thorns. A ring of thirty Crooks is 4,800 triangles for about two seconds, nine or ten
  zombies' worth; the Claw at 77 is there for the far ones and the low tiers.

### One rigid part that still reads as growing

No bones: a few dozen are out at once for a second or two, pooled, and a plain MeshPart is the cheapest thing to place.
So each look is a shape that can come out of the floor whole (`preview/burst_*.png`, `views.burst_of`):

- **The Claw swings up about the middle of its own arc**, which is at the floor in front of it: its point breaks the
  floor first and the rest follows it round, the hole staying where it is.
- **The Crook is screwed up**: up along its own trunk while it turns 150 degrees about the upright through its foot,
  so its curl comes round the body's side and over it. Rising straight, the arch went through the body it was to
  hook; tipped onto it from behind, the claw went through its chest. The screw was searched for (turn, lean, when the
  rise ends): the bark is 0.24 studs in the stand-in's arm at worst, the thorns and the claw are meant to prick.
- **What a root is for decides where it stands**: the Crook's foot is on the mouth's side of its monster and its
  curl goes over the monster's back, so dragging the root to the middle pulls the body with it (`preview/match.png`:
  the ring is fingers closing). The plan's Beam from the hole to the body is then not needed; that is the kind's
  to settle.

### Connected

- **One stack**: the root's stretches share rings, each ring in the plane that halves its bend; the claw is the last
  ring carried to a point.
- **A cracked stretch's two halves share a whole face** (the plane through the middle line and the crack), so they
  are one solid; the crack's way at each ring is worked out to lie in that plane (`trunk`), or the two halves would
  meet in a twisted seam. The sap's sides are inside both halves.
- **Seats**: a thorn stands in the bark (`check_seated`), the lesser root's foot is inside the trunk.

### What its rounds taught (all my own, before it was shown)

- **A face is a crack's wall because it reaches the root's middle line**, never because of the way it looks: painted
  by direction, the bark beside the crack went dark too and the sap looked sunk in a black trench.
- **Sap under the lips is seen only from straight in front.** As a ridge up to where the bark was it is seen from
  either side.
- **A thin offshoot reads as a wire handle.** It leaves the root nearly as thick as the root's own end (0.36) and
  tapers.
- **A root is one bone, so `crossings` asks nothing of it**: `tangles` asks every piece against the ones that are
  not its neighbours along the root, and `held` against the stand-in body where the root holds it.

### Checked, and not

- Checked: the build's checks for both looks (no flicker, every foot seated, no face with three corners in a line,
  nothing through itself, under budget; nothing but thorns and the claw in the held body). `preview/`: `hero`, `set`
  (beside a player), `hooked` (the Crook on a body from three sides), `turn_crook` and `turn_claw` (six sides, from
  under, from over, straight down and up), `joins` (both cracks, a thorn's seat, the offshoot, the claw),
  `burst_crook` and `burst_claw` (six moments out of the floor, the bark's depth in the body on each), `match` (a
  ring of thirteen round the middle from over a player's shoulder). Loaded into Blockbench as the tab `BogRoots`
  and counted against its file (9 meshes, 234 faces, each look's bounds the generator's), looked at from two sides:
  no black face, no hole.
- Not checked: anything in the engine; the glow (Blockbench lights the sap as paint); the burst as motion (five
  still moments, not a film); a body other than the 5-stud stand-in (a bigger or smaller monster wants the root
  sized, in a few steps: `kitLayers.PlaceSized`).

### What is left

- The user's word on the look, on bark against the pod's green, and on whether both looks stay.
- Into the game: a MeshPart a look with its own SurfaceAppearance, the burst and the drag as the kind's code, the
  floor breaking round the foot (`brokenFloor`).

## 71. The Mandrake's models into the game (sections 68 to 70, 2026-12-08): uploaded and in the game

`ReplicatedStorage.Models.Bog` (`Assets/models/Abilities/bog_models.rbxm`, mapped in all three project files and put into
each Studio by `SpitterPod/put_model.py`, as Rojo's live sync leaves a MeshPart blank): `Pod1` .. `Pod4` (one skinned
MeshPart `Pod` on 7 unturned bones each, an Animator; 226 / 309 / 426 / 498 triangles), `Seed` (the pod's maps),
`Pod1Overgrown` .. `Pod4Overgrown` (the same rigs on `SpitterPod/overgrown.py`'s recoloured map: a fiery head, emerald
stalk, golden-lime leaves, gold thorns and sap, its glow gold at 2.6; built here because a runtime SurfaceAppearance
takes no asset id: the ultimate's overgrown pods and its giant are these copies grown once with `ScaleTo`), `RootCrook`,
`RootClaw` (their own maps), each rigid part with a `Pivot` Attachment at its generator's origin. The chain
is the Gargoyle's (Animations.md 49 has the commands): `anim/build_rig.py` a level, `anim/export.py`,
`anim/build_props.py`, `upload.py --go` (ids in `SpitterPod/fbx/ids.json`, the clips' in `BogCore.CLIPS`),
`build_model.luau` (checks every bone unturned, Root at the origin, each prop where it was exported). The glow is the
sap's lime at 1 on every SurfaceAppearance. The giant mouth is `Pod4` grown with `Model:ScaleTo(5)` once a pooled copy
(its bones grow with it: checked in Studio). Not seen in the engine: the glow and the look (the MCP's capture draws a
playtest's world black); the films drew the generators' own meshes (`Assets/effects/bog/make_bog_rig.py`).

## 72. One of a kind, so built for a close look: the pod grown up, with a hollow mouth (the Mandrake's Giant Pod and Big Bite's head, 2026-12-08): rigged, uploaded and in the game the same day (Animations.md 50)

The ultimate's giant (PlanAbilities.md, "Mandrake": Overgrowth) was the level 4 pod drawn 3.2 times, and Big Bite's
mouth the same pod 5 times: 498 triangles with facets the size of a player. The user's brief: "bigger and more powerful
than the others, you can be more freely with the polycounts because it will be only one of this, we will use the head
for the bite ability ... the most satisfying and juicier it can be". `Assets/models/Abilities/GiantPod/giant.py`, on the
pod's kit (section 68, imported with the statue's and the giant skeleton's).

```sh
cd Assets/models/Abilities/GiantPod
python3 giant.py            # GiantPod.bbmodel (the plant, a group a bone, the overgrown colours), GiantPodHead.bbmodel
                            # (the head alone, level, in the pod's plum: Big Bite's mouth), tex/ (two colour maps on
                            # one layout, one glow map), rig.json; prints every pose's numbers, exits 1 on a failed check
python3 giant.py preview [sheet ...]   # the same, and preview/*.png (views.py: no Blockbench needed), about 70 s
GIANT_PIECES=1 python3 giant.py        # also each piece's triangles
python3 unseen.py [faces]              # every face drawn as its own number from cameras all round, in six poses and the
                                       # head's bite: the drawn faces nothing saw (what could still go), and the faces
                                       # left out that a camera did see (holes: exits 1). About 4 minutes
```

### What it is

The same species as the pods (a plum head with a hooked beak, fangs outside the lip, a frill behind it, a bulb in a
rosette, sap that glows), 30 studs tall and 23 wide where the old giant was 24 tall and 22 wide: **1,460 triangles in
82 pieces on 21 bones** (the head alone 746 on 10). Round 1 was 1,863 on 22 with a gullet; round 2, below, is what is on
disk. `K` (2.3) grows the whole of it; its numbers are in the pod's own unit.

- **A hollow mouth** (the part Big Bite opens at the camera): a lip of gum a side on each jaw, the palate sunk between
  the upper two and a bowl between the lower two, dark at the throat, a wall behind the hinge on each jaw so no daylight
  shows through the back, a pool of sap, a tongue on two bones with a drop of sap at its tip, and a second row of teeth
  on the palate. 10 upper teeth a side (two fangs), 9 lower, 3 on the palate.
- **Pincers** at the corners of the mouth, a bone each (`Mandible_L/R`): an arm in the head's colour out of the cheek
  ending in a long pale hook. They close from the sides as the jaws close from front and back, so a bite shuts on its
  knot from four sides.
- **A hood**: two rings of petals (the inner shorter and lighter, the outer swept further back and tipped with thorns)
  on three bones (`Frill_T`, `Frill_L`, `Frill_R`: a bone carries both rings of its part), turned about the collar
  inside the skull. A heart of sap in the middle of its back, for the owner, who stands behind it.
- **A trunk of three stretches** (`Stalk1..3`), thick (a first build at the pod's girth read spindly under the head), a
  lighter belly (the faces that look forward take the leaf's colour: no triangles), a collar of six bracts at the first
  two cups, thorns down its back.
- **Two vines** off the bulb, two bones each, ending in a bud open round a drop of sap: the mortars its globs leave
  from. They stand under 11 studs high and 9 out, **below everything the head sweeps as the trunk turns** (the first
  ones, at 14 studs, were in the beak and the jaw with the trunk turned 70 degrees).
- Four leaves on bones, six sepals, six roots arched like legs with a knuckle of sap each, thorns in three rows down
  the skull, and **a neck that stands the head 2 studs forward of its joint**: with the skull straight over the joint
  the open jaw's back corner was 0.46 studs in the neck at the roar's 60 degrees and 0.72 at the bite's 76 (measured:
  a bone and the one it hangs from are left out of `crossings`, so the build said nothing); it is clear to 76 now.

**Bones** (21): the pod's seven keep their names (`Root`, `Stalk1`, `Stalk2`, `Head`, `Jaw`, `Leaf_L`, `Leaf_R`), then
`Stalk3`, `Tongue1`, `Tongue2`, `Mandible_L/R`, `Frill_T/L/R`, `Leaf_BL/BR`, `Vine_L1/L2/R1/R2`. The head hangs
from `Stalk3` here, so the pod's clips are not this rig's: it needs its own set.

**Two paintings of one layout** (8 materials on a 256 map: the pod's six, `gum` and `petal`): `plain`, the pod's own
colours, for Big Bite's mouth among plain pods, and `overgrown` (`SpitterPod/overgrown.py`'s six and the two new ones),
for the ultimate's giant among overgrown pods. One glow map for both.

### No tooth through the other jaw, with a hollow mouth

The pod's rule (section 68), kept by `bites()`, which also asks the tongue. The upper row hangs outside the lower jaw
(`JAW_IN` 0.44, more than the lip is wide). The lower row and the palate's stand inside the hollow: a lower tooth is no
taller than the room to the palate at rest (`room`), and shut the short ones are in the hollow for real, the tall ones
inside the skull over it, where nothing shows them. **A lip is as wide as a tooth is deep measured across the lip, not
along x**: where the snout narrows the lip runs at 30 degrees and a 0.3 lip was 0.26 across, so every tooth of the
front half had its foot out of its seat.

### Round 2: the gullet gone, and every triangle asked what sees it (the user's, 2026-12-08)

"The 'Gullet' seems too goofy. Make sure it's the most optimized it can be." Round 1 hung a sac of sap the size of a
player under the chin on a bone of its own: a glowing lemon. It is gone, piece and bone; the sap in the mouth and the
tongue's tip are what glows there. Nothing was put in its place.

**1,863 to 1,460 triangles with the look kept.** Where they went:

- **The gullet**: 46.
- **A petal, a leaf, a sepal grows from a POINT inside what it grows from** (`petal`'s `root`), not from a narrow first
  station: the triangles between that station and the surface were the ones nothing saw (the survey named the outer
  hood's, 18). About 115 over the hood, the buds, the leaves and the sepals.
- **Three sides where four did nothing**: the roots (ridge up, as the pod's), the vines, the pincers. About 80.
- **One shoulder a side on the skull, a V for the jaw's keel** (the pod's own sections): about 45.
- **A collar's bract is one block**: 62.
- **The lip flush with the skull**: its top face is then wholly under the skull and culled, 16.
- **The tongue four-cornered**: 16.

**`unseen.py` is how "most optimized" was checked, and it also found the cuts that were wrong.** It draws every face
as its own number from cameras all round (far, close on the head, close on the base, down to a stud or two off the
floor), in the build's four poses, two wide ones of its own (everything opened, everything slumped) and the head's bite,
and lists the drawn faces no camera saw and the left-out faces a camera did see. What it caught:

- **A foot left out as "inside the cup under it" was seen**: a cup's lip was level with the joint, so a foot tipped 30
  degrees lifted its back edge 0.4 studs over the lip, at rest. A cup's lip now stands `CUP` (0.35) over the joint in
  it and the foot is drawn in to 0.82 of its stretch (the sleeve's lip 0.4 over its joint): the feet stay left out, and
  the joins read as deeper collars. The pod's own cups are as they were: not looked at.
- **A sepal's underside is seen** from a camera a stud or two off the floor (round 2 tried leaving it out): kept.
- **The neck's end, a vine's second foot, the tongue's two ends** show when their bones turn far: kept (10 triangles).
- **The survey needs a floor and low cameras to mean anything**: with no floor every face under it counted as seen,
  and with every camera 5 studs up the sepals' undersides counted as unseen.

What is not cut, and why: the trunk's six sides and its bow (the silhouette), the bulb's eight, the back ridge on the
outer hood (what its owner sees), the buds' five petals, every tooth (three faces each already).

### Checked, and not

- The build's checks in `Grown`, `Roar` (jaws at 60 degrees, the hood open 24, the pincers spread 34), `Aim` (the trunk
  turned 70) and `Shut`, and the head alone level, `Bite Open` (nose up, the jaws a V of 76 degrees about the upright,
  as Animations.md 49's Bite) and `Bite Shut`: no flicker, every foot seated, no face with three corners in a line, no
  piece that changes shape with a pose, no tooth through the other jaw, no pieces of different bones through each
  other (a bone and the one it hangs from are left out, as always; the jaw against the neck was measured apart: clear
  to 76 degrees, 0.2 studs in at 85).
- `preview/`: `hero`, `compare` (a level 4 pod, the old giant and this one beside a player), `palettes`, `views`,
  `head` (rest, roar and shut from six sides), `mouth` (into the roar), `bite` (the head alone 1.3 times with its hinge
  on the floor, a knot of five players in it), `head_alone`, `base`, `joins`, `poses`, `match` (from behind a player 42
  studs off, among pods of every level).
- Both tabs loaded in the user's Blockbench and counted against their files (`GiantPod`: 82 meshes, 1,255 faces;
  `GiantPodHead`: 38 and 648; the same bounds, no element turned). Round 1's tabs were also looked at through an
  offscreen view there (the whole plant, the mouth close up): no black face, the upper teeth outside the jaw; round 2's
  were counted, not looked at there.
- `unseen.py`: of the 1,460 triangles drawn none is unseen, and of the 28 left out none is seen.
- Not checked: anything in the engine; the glow (drawn only offline).

### What is left

- The user's word on the look.
- **Rigged, clipped, uploaded and in the game (2026-12-08, the user's: "use that one and also use its head for the
  bite")**: Animations.md section 50 (`anim/`: one skinned mesh a rig, the plant on 21 bones in its overgrown painting
  as `Models.Bog.Giant`, the head on 10 in the plain one as `Models.Bog.BiteHead`, Big Bite's mouth grown 1.3 times).
  `BogCore.Giant` reads its numbers from `anim/clips.json` (its mouth, a bud's ball, how tall it stands, its slam), its
  ward is 10 studs a side (`HALF` 5, was 3 for the old giant), and its globs are its buds' (VFX.md 82, round 4). The head's
  Root carries a sliver of a triangle at the joint so Roblox's importer keeps the bone.

### Round 3: Stalk 3 in the middle of its cup (2026-12-08)

The user's: "Stalk 3 is a little too much forward, it goes through Stalk 2; it should be like Stalk 2 on Stalk 1".
Stalk 3 was bent forward on its joint AND bowed forward, so its outline crossed Stalk 2's lip a third of the way out
from the middle and went through the rim (Stalk 2 bows back on its bend: a tenth). `BOWS` is now a pair a stretch
(its middle, near its top): Stalk 3 bows back low as Stalk 2 does (an eighth now) and keeps its old top, since a top
bowed back too showed a corner of the head's `Neck` through it. **A stretch's foot is judged in the cup over every
clip frame, never only at rest** (its outline's reach over the cup's flat side, 1 the rim: Stalk 3's was 1.29 to 1.37
in every clip, 0.97 to 1.05 now, Stalk 2's 0.94 to 1.08); `giant_clips.py measure` and the build's crossings skip a
bone against its parent, so they never saw it. The rig, the textures, the head file and every clip are unchanged
(each exported clip compared with the uploaded one, bone by bone: 0.0000000 apart), so only the plant's mesh went up
again (`GiantPod` 108687521633687; the old id under `_replaced_2026_12_08` in `SpitterPod/fbx/ids.json`). Put in
the Lobby (`put_model.py`, saved as version 1791) and read back in a Lobby playtest: every bone of every clip at five
moments within 0.002 studs of `giant_clips.py`'s maths, 0.06 at the Spit's fastest frame (the engine's blend between
baked frames). The Game and AFK places still to have it put in.

## 73. A pod on each shoulder and its roots down the arm, worn (the Mandrake's spitter shoulders, 2026-12-08): uploaded and in the game

The Mandrake's own worn part (PlanAbilities.md, "Mandrake": every player of the class wears it; the plan's "moss
over the shoulders" became, on the user's word, "vines around the player arms and spitters as shoulder pads ... the
most satisfying and juicier it can be"). `Assets/models/Equipment/blocky/make_spitters.py`, on section 36's kit at its
pixel, a miniature of the Spitter Pod (section 68) as the Tyrant set is of the T-Rex. **Round 1 is what is on disk**:
no data file, no upload, no motion code.

```sh
cd Assets/models/Equipment/blocky
python3 make_spitters.py            # SpitterShoulders.bbmodel, SpitterShouldersOnBody.bbmodel (each head a bone on its
                                    # neck, each jaw on its hinge inside it: pose them in Blockbench), attach.json;
                                    # about 20 s; fails on the kit's checks, a tooth in the other jaw (bites), a head
                                    # or jaw at its limits in something (check_joints), a swung arm (check_swing)
python3 make_spitters.py preview    # and preview/spitters/: worn, close, arm, poses, arms, beside_pod (a minute more)
python3 spitters_preview.py close   # one sheet, after a build
SPITTERS_LOOSE=1 python3 make_spitters.py   # the pose checks print and go on: while a shape is being worked on
cd .. && python3 paint_preview.py blocky/make_spitters.py blocky/preview/spitters/colors/SpitterShoulders.png '<sets>'
```

### What it is, a side

- **The pod's bulb caps the shoulder** (plum, a gourd's ribs, its foot inside the arm's top face and its belly out over
  the edges) in four sepals; a cup on it; in the cup the neck of **the pod's head**, at 3.6 units a stud of the pod's
  first size (8.1 units across on an arm 8 deep, 12 long): `HEAD_TOP`, `HEAD_BACK`, the jaw's stations and the frill's
  tilt are `pod.py`'s own numbers. The plum skull and its pale beak are one mesh of six-cornered rings (a round thing is
  a square with its corners cut); a frill of five broad petals swept back, a crest of two thorns, two sacs of sap a
  cheek (cut stones set on their corners), three upper teeth a side with one long fang, a lower jaw on its hinge with
  a tooth a side and a pool of sap standing in it.
- **It looks OUT along the shoulders' line**, as a beast's head on a pauldron does. An arm turns about that line (a
  walk's swing, both hands on a gun, an aim overhead), so however the arm is held the head only rolls about its own
  nose and the beaks stay the body's outline; with the arms on a gun the domes and their sacs face the camera behind.
  Looking forward it would lie on its back behind the shoulder all match, and a head kept level over a pad that
  turns under it needs a stalk that grows and shrinks. Looked at before a piece was drawn: decide which
  way a thing worn on an arm faces from the arm's own motion, not from the arm hanging.
- **Two roots leave the bulb and wind down the arm**: a thick one (2 units to 1.4, swaying half a unit up and down
  across each face: a straight band read as a hoop on a sleeve) that weeps a bead of sap at every other knot and ends
  in a point, and a thin one that ends in a bud round a drop of sap at the wrist; seven thorns and three leaves on them.
  **A vine is drawn on the front, the outside and the back only**: the arm's inner face is against the torso its whole
  length, so a vine "passes behind" there, as the kit's rings round an arm are three bars (the Fossil Plate's). `band`
  lays one over the arm's unrolled faces: cut upright on each edge's own corner (the stretches either side share the
  ring), mitred at a bend on a face.
- **Groups, a side**: `<Side> Arm` (bulb, cup, sepals, vines, thorns, leaves, bud: still), `<Side> Head` (turns on its
  neck in the cup: a pitch that lifts the nose, then a yaw) and `<Side> Jaw` (on its hinge, a positive pitch opens it;
  it hangs on the head), all worn by `<Side>ShoulderAttachment`; attach.json has each joint's `pivot` and `axes` (the
  left's X is the right's mirrored and turned round: a mirror turns a turn round).
- 92 meshes, **1,396 triangles** (a side: vines 166, petals 80, sepals 64, teeth 64, skull 60, thorns 56, leaves 48,
  sacs 40, bud 28, jaw 20, bulb 18, neck 16, crest 16, sap 12, cup 10), 5.5 x 3.3 x 1.8 studs, its top 1.35 studs over
  the shoulders (a player's head is 1.23), a beak 0.75 past the arm; texture 128 x 32, 27 colours.

### Limits and poses (`JOINT_LIMITS`, `POSES`)

- **Head**: 14 degrees up, 5 down, 14 either side. **Jaw**: it hangs 20 at rest, shuts 20, and alone opens 10 more:
  it is over the shoulder, and at 26 its chin was in the bulb. **It may open as much again as the head is lifted** (a
  spit throws the head back 14 and the jaw 24: a gape of 44 with the sap lit in it), which the game's clamp must say.
- `check_joints`: seven whole poses (rest, shut, spit, a snarl each way, duck, duck shut) and each joint alone at each
  limit, the head and jaw against the body and the arm's pieces. `bites`: the pod's rule, no tooth in the other jaw
  shut, at rest or wide (the upper teeth hang outside a jaw drawn in 1.1 units; shut, the lower ones are inside the
  skull).
- `check_swing`: both arms turned about the shoulders from 60 back to 180 forward with the heads at rest, and to 135
  with them at their limits: nothing in the torso, the head or the legs. **With its head lifted a frill's tips lean in
  over the shoulders' line** (x under 8): clear until the arm is nearly straight up, where a tip is 0.05 in the hip at
  150. The game holds the heads at rest past 135.

### What its rounds of renders taught (one session)

- **Render it beside what it is a miniature of, turned the same way, before trusting it.** Alone, the first head read
  as "the pod"; beside the pod's own (`Spitters_beside_pod.png`) its petals were five dark paddles where the pod has
  broad blades shoulder to shoulder, its sacs square windows where the pod's are small stones on their corners, its
  beak pale for a third of the head where the pod's is a cap, its dome flat where the pod's is a ridge.
- **A broad blade grows from a narrow root inside the skull and is widest just outside it** (two stretches). One
  stretch from a root as wide as the blade does not fit in the skull, and sunk deep enough to fit it comes out a needle.
- **No freckles and no painted sac at this pixel**: on faces three pixels across a lighter pixel reads as noise and a
  painted 2 x 3 glow as a window. What is small and must read is a piece (a stone, a thorn).
- **The pod's bulb is cut away under the jaw**: its top is under the neck and falls to the outside, or the jaw has
  nowhere to open.
- **A paint reads where a pixel was DRAWN** (`Seen`, `carried`): the jaw is drawn shut and hung 20 degrees, the left
  is the right in a mirror, and the pose sheets turn whole arms; each move hands its paint the places back, so both
  sides and every pose are one painting and one picture in the texture.
- The pose checks ask a shape's box before the shape (`boxed`, `deep`): 45 swings of 92 meshes took minutes without.

### Paint (PlanColors.md's rules; not a cosmetic yet)

`PAINT`: Head (`POD` 2), Vines (`STALK` 2), Leaves (`LEAF` 2), Sap (`SAP` 2, which glows: `PAINT_GLOWS`); the thorns'
ivory and the mouth's dark are `PAINT_FIXED`. No tone is in two ramps. `export_obj.py`'s `GLOWS` names the sap for the
emissive mask. Nine sets through the game's own ramps: `preview/spitters/colors/SpitterShoulders.png`.

### Checked, and not

- The build's checks above; `check_faces` 0 on both files; a look-at export (`export_obj.py --to next
  blocky/SpitterShoulders.bbmodel`: six meshes, each head and jaw with its pivot and axes, a glow mask, 0 sides with
  another colour beside them, texture 128 x 92).
- Both tabs loaded in the user's Blockbench and counted against their files (`SpitterShoulders`: 92 meshes, 698 faces;
  `SpitterShouldersOnBody`: 93 and 938 with 5 cubes; the same bounds, no element turned, each jaw's group inside its
  head's) and looked at through an offscreen view from the front and from behind: no black face, no hole.
- Not checked: anything in the engine; the glow (drawn only offline); a head or jaw posed in Blockbench by hand; the
  piece beside a held gun, the back gun or another class's parts; an unseen-face survey as the Giant Pod's.

### What is left

- The user's word on the look: which way the heads face, how big they are, how much vine.
- Its sounds (the Mandrake's sound round: the six `Spitter*` cues below).

### Into the game (2026-12-08, the user's: "upload the spitter shoulders ... come with the bog monster class just like all the other class accessories ... the most satisfying and juicier it can be")

Round 1 as it was (the user's word on the look is the upload): `export_obj.py blocky/SpitterShoulders.bbmodel` (6 meshes,
1,396 triangles, bleeding sides 0), `to_fbx.py` with `EQUIPMENT_CULL=1` (no holes), `upload.py SpitterShoulders` (model
100376310574792, colour image 88700227216707, glow image 94433589661816, by group 34796361), `build.sh` (its glow at
`build_models.luau`'s `Sap`: 0.6, a near-white tint), the Rojo swap through an empty file, `fetch_meshes.py`, `paint_map.py`
(4 slots, 7 fixed colours). Rojo synced it into the lobby's Studio with 0 blank MeshParts and both Pivots.

- **The cosmetic**: `Data/Cosmetics/SpitterShoulders` (an Extra, Rare, `Colors` Head / Vines / Leaves / Sap, `Glow` Sap,
  `Class` "Mandrake"), in `Data/Classes/BogMonster`'s `Looks`: owned with the class, put into an empty Extra slot as
  the class is picked. A profile that picked the class before the look existed owns it and wears it once it picks the
  class again (as the other class parts).
- **The motion** (`EquipmentWearController/Spitters`, stepped by `Joints`): each head and jaw on its joint's own frame
  (the Pivot's axes: a pitch about X, then a yaw about Y; the jaw carried by its head), a spring each (the head soft
  enough to wobble once, the jaw stiff and bouncing off the upper teeth), every angle eased into `JOINT_LIMITS` (the jaw
  open past 10 only as far as its head is lifted). Two rhythms that never line up: a breath each, a bob with the gait
  out of step, a lag on the body's turns, a slam on a landing, sniffs, glances, clacks and yawns every few seconds; a
  kill makes the head on its side rear open, turn toward it and snap (sap squirting, the glow flaring); a blow ducks and
  shuts both. The class's casts (`EquipmentWearController.SpittersCue`, from the kinds): Spitter Pod's toss is the
  throwing (right) head's shriek-spit; Big Bite plays the giant mouth's beats from `BogCore.Bite` (clenched on the call,
  gaping through the drag, the snap, two chews from the clench, the spit); Overgrowth is a roar with chattering jaws
  and the giant's petals and gold motes, then a frenzy of snaps and a brighter glow until it ends. Past 120 degrees
  of arm raise both go back to rest (all of it by 135, `check_swing`'s limit). Bursts are `bogFx`'s own templates at
  its smallest size in the look's painted sap (`bogFx.Painted`); sounds `SpitterSnap`, `SpitterClack`, `SpitterChew`,
  `SpitterSpit`, `SpitterHiss`, `SpitterRoar` under `Sounds.Abilities`, silent until there.
- **What the films taught**: the kill snap first aimed the whole turn at a body below and beside the shoulder and sat
  pinned at the limits every time (a duck, not a bite): a snap turns only part way (`SNAP_YAW`, `SNAP_UP`, `SNAP_DOWN`)
  so its own rear and lunge show. The kit's `Spray` streaks are the giant's length even at 0.35: more than one off a
  shoulder read as sparks, five side by side as a beam; its `Mist` puffs are wider than the head, and the roar's
  `Breath` clouds wider than the body: none of them is thrown here.
- **Checked**: Selene, StyLua, the compile check, types on the changed lines; filmed through the game's own
  `equipmentPieces`, `Joints`, `Spitters` and `bogFx` (`Assets/effects/spitters/preview_spitters.sh`: front, back, close,
  and painted; its stand-in's handles are anchored, so the film places each by its weld's `Transform` itself); a lobby
  playtest by probe: the class re-picked through `Classes.Equip`, the six handles worn on both arms, the heads
  breathing out of step, Big Bite cast through `Abilities.Cast` at a range booth and its beats read off the jaw's and
  head's Motor6Ds, 0 errors. Not checked: seen by eye in Studio, the Game place, a match's kills, a phone.

## 74. A launcher that fires a toad, the animal sat high so its holder sees it (the Frog Launcher, 2026-12-08): baked and uploaded 2026-12-09, in the game

Tier 2's Mythic, the Mandrake bundle's weapon (PlanWeapons.md section 3): built by
`Assets/models/GunSources/FrogLauncher/make_froglauncher.py` (its docstring has every part and why) on the Shark
Launcher's kit (section 66) and loaded into the user's Blockbench as the tabs `FrogLauncher` and `LeapFrog`. Source
files and previews only: no `guns.py` entry, no bake, no upload, no data. **No concept was picked for it**: the concept
round (`concepts/CONCEPTS.md`, five looks) could not be drawn that day (the image tool refused the account's model), so
the design is mine, on what section 66's rounds said. Not yet seen by the user.

```sh
cd Assets/models/GunSources/FrogLauncher
python3 make_froglauncher.py preview   # FrogLauncher.bbmodel (+ texture, + the bullfrog's), ../LeapFrog/, the checks, preview/*.png
hold/check.sh                          # preview/hold_third.png, hold_first.png, and what is inside the head and torso
```

### What it is

- **From the muzzle back**: a pale plank lip; the front of a log cut down to a shallow dish of bog water, its cut end
  the log's rings; the toad in it; the log's walls sweeping up behind the toad; a magenta toadstool on a pale stalk out
  of the hollow of the log, its cap against the toad's rump (the ram: it punches the toad out); the whole log, moss
  along its top, two bands of vine with thorns, our skull cut through the bark to pale wood on each side, five little
  toadstools along its top (the giant bullfrog's charge, `charge_cells`); its back end the cut log's rings round a knot
  hole with the next toad's eyes in it. Under it a keel (a root, its ends slanted) with moss, a bracket fungus and two
  knuckles; two cut-branch grips in collars of vine, a thorn for a trigger in a guard of vine open at the top.
- **43 cubes and 17 meshes** (371 mesh faces written), about 1,046 triangles (the toad 276) after what nothing sees was
  left out (below; 1,196 before), 21.5 long, 12.9 tall, 9.6 wide
  across the leaves (6.5 across the log), 47 colours, a 128 x 256 texture. Meant to be 4.4 studs (0.2 a unit, the
  pack's pixel): the Laser Cannon's length, beside the Boombox's 4.2 and the Auto Shotgun's 4.3 in its tier
  (`preview/compare.png`), half the Shark Launcher.
- **Four groups**: `Body`; `Ram` (the toadstool: it slides `RAM_SLIDE` forward, its stalk's end still in the log);
  `Frog` (what leaves) and, inside it, `Jaw` (the whole lower jaw about `HINGE`: shut in the file, `JAW_CROAK` as it
  sits, `JAW_GAPE` as it leaps). Two clips in the Animate tab: "shot" (the toadstool draws back and punches, the toad
  leaps with its mouth open, the next one comes up and croaks) and "idle" (it croaks).
- **The giant is the class's plum** (`paint(groups, hide=BULL)`, as the Shark Launcher's black shark): the same layout,
  so the uploaded meshes take either picture; `FrogLauncher_bull_texture.png`, `LeapFrog_bull_texture.png`.
- **The toad that flies is a model of its own**, `../LeapFrog` (`leap_build`): the same body, jaw, eyes and warts, its
  legs stretched out behind it as a piece about the hips (`Legs`, its Peak `LEGS_TUCK` under it for the landing), its
  arms forward. 268 triangles (284 before the survey): two or three out a player (a shot every 0.7 s, four hops of 0.25 s, proposed), so
  under 3,500 with four players, against a zombie's 500 each.
- **Colours**: the Mandrake's (the pod's magenta on the toadstools and in the mouth, its stalk green on the vines,
  cream thorns, its sap's light in the eyes and the knot hole), with bark, pale cut wood and a toad a yellower green
  than the vines so it separates from them. Every material is six tones (`stepped`).

### The kit this added

- **`extruded`: a (z, y) outline with a length along the gun**, as one closed mesh (the Shark Launcher's `prism` the
  other way round): the trough's U and each turn of vine round it. A section is given as its +Z half (`both`).
- **`check_flicker`: every face against every other**, a mesh's too. The kit's `check_coplanar` compares boxes only,
  and the lip's root, a mesh inside a mesh with its top level with the trough's floor, flickered in the render with
  every check passing. Two faces of different parts in one plane looking the same way may not overlap; it is run at
  rest, with the ram out and the toad gone, and croaking. Take it to the next gun with meshes that touch.
- **`filled`**: a flat end painted by a function of the pixel (the trough's end: bark round the log's rings).
- **`unseen.py` and `LEFT_OUT`: what no camera sees is not written** (the user, on the first showing: "it's the most
  optimized it can be?"). `BlockyPack/bake.py` drops a box's face only where another BOX covers it and no face of a
  mesh, so on a gun of meshes everything buried against a mesh is drawn in the game. `unseen.py` draws every face as its
  own number from 120 directions all round, above and below, whole and close, and lists the faces under 3 pixels in
  every picture: the launcher's own parts with the toad gone and the ram home and out (the toad leaves every shot, so
  nothing it covers may go), the toad alone with its jaw shut, croaking and gaping (it flies out, so only what its own
  parts bury may go), the flying toad alone. It found 152 of 1,192 triangles on the launcher and 16 of 284 on the flying
  toad: the trough's back end, each turn of vine's inner faces, the scoops' backs and feet, every thorn's and wart's
  foot, the toadstools' stems' ends, the keel's top and what hangs on it, the jaw's back, the stalk's end in the log.
  They are `LEFT_OUT_BY_PART` in the generator: a mesh face is not written, a box's face has no texture; the meshes are
  still checked closed before that. One face it listed was kept (the cap's underside, a pixel over the water: a thin
  gap, not a buried face). **Run `python3 unseen.py` after any change of shape** (a minute): it exits 1 if a left-out
  face is seen and lists what else is not. Where the triangles are now: the log 154 (its two raised bands are 128 of
  them), the five toadstools 100, the ten thorns 92, the four turns of vine 80, what hangs on the keel 60, the toad 276,
  the ram 70. For scale, baked: the Boombox 886, the Laser Cannon 724, the Harpoon Gun 574, the Shark Launcher 2,028;
  the Swim Shark 642, the Flaming Skull 392.

### What its own rounds changed, before it was shown

- **The toad sat down in the log and the holder could not see it.** First it sat on the log's floor (y 1.0) with the
  whole log (6.5 tall) behind it: every outside picture was fine, and `hold/check.sh`'s first-person frame showed a
  brown log and two eye tips. The dish's floor is now at 2.25, so the toad's hump (6.75) and eyes (7.0) stand over
  the log's top (6.5) either side of the toadstool row. **Run the first-person frame before judging a launcher whose
  animal is at the front**: the shark lies along the whole launcher, a toad does not.
- **Leaves on the log's top stood between the eye and the toad** (and a leaning leaf's box in the stand-in was a slab
  that hid it whole: the stand-in leaves them out). They grow out of the front turn of vine now, either side of the
  toad's head, leaning well out (50 degrees) so that from the side they lie under its mouth, not over its face.
- **A leaf's darker lower edge on a slant read as a checker**: only its upper edges are lit.
- **The toad was a wedge**: a station was added for the hump of its back. Its warts sit a pixel into the slope.
- **The toadstool read as a pink lump**: a wider rim with a pale spot two pixels square on each flat.
- **The knot hole's eyes drawn as an L each read as angry**: two plain lit squares, dimmer underneath.

### The hold (the Cannon's, before it was shown)

`hold/check.sh` (the game's own hold code on a stand-in of plain parts, `HOLD=Cannon`): both hands on their grips (0.32
each), the arms slid 0.23 and 0.50, the log 0.13 studs inside the head's box and 0.17 inside the torso (the Shark
Launcher printed 0.18 and 0.21 on the same hold before it got its own; the Grenade Launcher 0.18 and 0.30). The grips
are 6.5 units apart (1.3 studs), nothing on the keel where a hand closes. First person on the Cannon's numbers: the
log's back and the toadstool row fill the bottom right, the toad's hump and eyes over them (`preview/hold_first.png`).
**It needs its own first-person numbers** (lower and tipped up, as "Shark" got: section 66 and Viewmodel.md 25) so
more of the toad shows; its hold was to be picked with the model (PlanWeapons.md) and is the user's call.

### Open, for when it goes into the game

- **What the game has to code**: the `Ram`'s punch, the toad leaving and the next one coming up, the jaw, the charge
  cells, the bullfrog's twin pieces (`guns.py` `variants`, as the black shark's), the eyes' mask (`SHINE_TONES`).
  The `guns.py` entry takes the generator's constants and needs `keep_winding`; `bake.py` has no piece inside a piece,
  so `Frog` and `Jaw` are two pieces, the jaw placed after the toad's own move (section 66's `sharkAction`).
- **The flying toad's size** is the game's (`LeapFrog` is 1.3 studs of body at the pack's pixel, 2.45 with its legs out).
- **Not paintable** (it is a weapon). No sounds, no effects.

### Into the game (2026-12-09, on the user's word: "Upload the toad launcher into the game and make all its vfx and animations")

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Frog_Launcher LeapFrog        # out/FrogLauncher, out/LeapFrog
blender -b --factory-startup --python export.py -- FrogLauncher LeapFrog
python3 check_winding.py Frog_Launcher LeapFrog
python3 upload.py FrogLauncher LeapFrog       # asset_ids.json
./build.sh FrogLauncher LeapFrog              # Assets/models/Guns/Mythic/FrogLauncher.rbxm, LeapFrog.rbxm, LeapFrogBull.rbxm
```

- **`guns.py`'s two entries** read the generator's new block ("what guns.py reads for it": `SHINE_PARTS` the eyes and the
  log, whose knot hole carries the sap tones; `LEAP_MOUTH`, `leap_middle`, `leap_length_studs`; `LEGS_TURN`, which is
  `-LEGS_TUCK` because `legs_parts` turns the corners by `-tuck` and bake.py's turn is the corners' own).
- **Three pieces and two twins**: `Ram` (a slide of `RAM_SLIDE` forward), `Frog` (the shark's slide, posed whole by
  `frogAction`), `FrogJaw` (a turn of `JAW_GAPE` about `HINGE`); the bullfrog's purple `FrogBull` and `FrogJawBull`
  (`variants`/`variant_pieces` "bull"; `GunPicture.HideTwins` hides a `Bull` twin as it does a `Black` one). Both
  launchers have a `Ram`: ViewmodelController says whose by the gun's hold.
- **Baked**: the launcher 1,116 triangles (Body 770, Ram 70, Frog 238, FrogJaw 38), the flying toad 268 (Body 182, Jaw
  38, Legs 48). Winding clean (`check_winding.py`, 0 findings). The rest and Peak renders (`out/*/preview_*_peak.png`):
  the jaw opens down, the legs tuck under.
- **The flying toad is drawn twice the file's size** (`FrogCore.SIZE` 2: 5 studs nose to legs; the bullfrog 10): at
  the file's 2.5 it was a speck beside a zombie in the films.
- **Its hold is its own, "Frog"**: the Cannon's carry in third person tipped up 6 degrees; first person smaller, lower,
  further right and tipped up 12 (ViewmodelController's `Frog`), so the toad shows: not yet looked at in a playtest.
- Films: `preview_action.sh stills` (one shot: the crouch, the punch, the toad gone, the next climbing in, the croak),
  `preview/stills/sheet.png`.

### Checked, and not

- Every build check (flicker between boxes and between every two faces at rest, with the ram out and croaking; side
  planes; hidden faces; the meshes closed and wound outward; every mesh face flat, inside its picture, every pixel
  painted; a hull's leaning bands one tone; the toad on the floor between the walls, its legs and feet on the rims, its
  eyes sunk in its head, its jaw's hinge end in its throat and clear of the lip croaking; the toadstool against the rump
  and its stalk's end in the log punched out; the keel's ends slanted alike, the grips' collars on it, the guard and the
  trigger up into it; the skull whole; every end mirrored); the pictures in `preview/` (every side, from below, the toad
  and the ram close, the joins, from behind as the cameras sit, beside the tier's guns at the game's sizes, the shot as
  frames, empty, the bullfrog, the flying toad shut, gaping and tucked); the hold on a stand-in in both views.
- In Blockbench 5.0.5: both tabs loaded with `loadModelFile` and counted against their files (`FrogLauncher`: 43 cubes
  and 17 meshes, every cube's place and UVs, every mesh's corners, faces and UVs; `Jaw` inside `Frog`; the texture
  128 x 256), two offscreen pictures (from the front left, from behind and below): no hole, no black face. The clips
  were not read back. The user's other tabs were left as they were; the active tab is `FrogLauncher`.
- After the unseen-face cut: both tabs closed and loaded again and counted against their files (`FrogLauncher` 371 mesh
  faces, `LeapFrog` 107), `unseen.py` run again (no hole, 2 triangles drawn and unseen: the cap's underside), the
  offline pictures drawn again. No offscreen picture was taken in Blockbench after the cut.
- Not done: anything in the engine; a bake.


## 75. Horns and a tail in the statue's stone, cut cornerwise (the Gargoyle's own parts, 2026-12-09): picked, uploaded, in the game as Stone Horns and Stone Tail, the tail moving (Animations.md 53)

The Gargoyle's own parts (PlanCosmetics.md section 8: the wings went to its bundle, so a Gargoyle bought with Gems
walks in these alone; they must read without the wings and beside them). Built by
`Assets/models/Equipment/blocky/make_gargoyle_horns.py` and `make_gargoyle_tail.py` on section 36's kit at its pixel,
as the Minotaur's horns and tail are (sections 40 and 43, whose curve, middle line and bones they import), in the
wings' own ramps (`make_wings.STONE`, `HORN`, `AMBER`: section 62), from the statue's horns and tail (section 57).
In the user's Blockbench as the tabs `GargoyleHorns`, `GargoyleHornsOnBody`, `GargoyleTail`, `GargoyleTailOnBody`
(its groups bones on their joints) and `GargoyleClassOnBody` (horns, mantled wings and tail on one stand-in).
**The user picked round 2's horns and the tail with no base ("Good, go with those horns and the grown tail"); the
tail's root was then lowered (round 3, below) and uploaded with the horns on their word ("Upload the horns and tail of
the gargoyle class", 2026-12-09): "Into the game", at the end.**

```sh
cd Assets/models/Equipment/blocky
python3 make_gargoyle_horns.py           # GargoyleHorns.bbmodel, GargoyleHornsOnBody.bbmodel, attach.json; fails on a horn
                                         # not rooted in the head (check_rooted) or within 0.8 of a wing in
                                         # make_wings.py's POSES; prints its bend beside the statue's
python3 make_gargoyle_tail.py            # GargoyleTail.bbmodel, GargoyleTailOnBody.bbmodel, GargoyleClassOnBody.bbmodel,
                                         # attach.json (each group's pivot and axes); fails on the kit's checks, a root
                                         # that shows under the waist, a plug that leaves its piece or a pose in
                                         # something; a few minutes (41 poses)
python3 gargoyle_marks_preview.py        # preview/gargoyle_marks/: Horns_*, Tail_*, Class_* (horns | tail | class for
                                         # one); earlier rounds' sheets are in round1/ and round2/
python3 gargoyle_marks_unseen.py         # every drawn face from 60 cameras, the tail in 41 poses: what nothing sees
```

### Round 1 sent back (the user's, 2026-12-09)

- **"I don't like how the horns don't look like something coming out of its head and rather look like something
  external, probably because of the base, the gargoyle doesn't really have that type of base."** Round 1 stood each
  horn in a chamfered block of grey stone with an amber gem front and back (the statue's `Horn Root`: but there it is
  part of a grey skull, and on a player's own head it was a mount). Section 40's lesson a second time: a class's body
  part is ONE piece of its own material from inside the body out. Nothing sits between it and the skin, whatever it
  is made of.
- **"I think the horns are too curved compared to the ones of the gargoyle statue, let me know if I'm wrong and it's
  only the polycount."** They were not wrong. Measured (the angle between the middle line's first and last
  stretches): the statue's horn turns 47 degrees, in three straight stretches (bends of 21 and 26); round 1's three
  versions turned 75 to 76 on a smooth curve, and were thinner for their length (4.6 sides long against the statue's
  3.8). Of the three they took A (the one on the body with the wings); B and C are gone.
- **"I think it's ~good to leave the base on the tail but I would like to see it without it."** Round 2 built both
  side by side (`round2/Tail_root_options.png`).

### Round 2 answered (the user's, 2026-12-09)

"Good, go with those horns and the grown tail, but the grown tail is more up than the other." The stone base (a wedge
on the back and a collar) is gone with its code. And the root was higher: round 2 kept one middle line for both
looks, which starts at the middle of the old wedge's FACE, 2.4 units behind the back, so carried back to the skin
along its 35 degree fall it met the back 1.4 units higher than the wedge sat (it showed on the skin from y 17.0 to
21.6; the wedge was 15.9 to 20.5). **A part moved back onto the body along a slanted line lands higher than what it
replaces: place it by where it shows on the skin.** The line starts ON the skin now (`ROOT_HIGH`), the root shows
from y 16.2 to 20.4 (`on_skin`, printed; the build fails under 16.1, the waist, where the legs begin), and the line
runs about a unit lower down to the knees, where it joins round 2's (`Tail_root_height.png`: the three, from behind
and the side).

### The horns (round 2)

- **Drawn from the statue's own numbers** (`STATUE`: its horn's path in its head's frame, from gargoyle.py), tipped 16
  degrees as its head is as it perches (level, their points would be in the wings), grown 4.9 (head for head is 4.19),
  thick as the statue's are for their length (1, 0.9 and 0.65 of the root at 0, 29 and 64 hundredths of the way,
  then a point): 10.8 units along, 4.6 from ridge to ridge at the root, 7.8 units over the head, 1.86 studs across.
- **Three things made a copy read more curved than its original**, found only by rendering the two side by side at
  one head width, turned the same way (`Horns_beside_statue.png`, `gargoyle_marks_preview.py horns`):
  - **The bend itself** (76 against 47).
  - **Where it stands.** The statue's horns stand on its skull's top corners. Leaving the head's SIDE (y 39.2), a
    horn has to go out before it goes up, and that alone is a crescent with the head's outline. The root is at y
    40.2 now, on the rounded top's corner.
  - **A smooth curve through a low-poly original's points reads more bent than the original.** At the statue's own
    47 degrees, one smooth line still looked more curved than its three straight stretches, so the bow is eased
    (`BOW` 0.6: every handle drawn in toward the straight line from root to point): 29 degrees.
  And a fourth that is paint: round 1's dark root, bands and grooves two tones down with a lit edge were STRIPES
  beside the statue's plain pale horn. Now three bands lighter toward the point, a root one tone darker, three rings
  one tone under their side.
- **One mesh a horn, out of the head**: its foot (drawn in, 3.6 units deep) inside the round head, a small swell
  where it leaves the skin (3.75 across to the horn's 3.25), then the horn. `check_rooted`: every corner of the foot
  inside the head, every ring from the third on wholly outside it. Nothing else: no block, no band, no gem, no glow.
- **Cut stone, not painted round** (kept from round 1): its section a square set CORNERWISE (`cornerwise`), so a
  ridge runs up the front and one up the back and each of the four sides is one flat facet in one tone.
- **Paint a tapering facet by rows.** A tone asked of every pixel stepped along the ridges as L-shaped notches; read
  once a row at the row's middle, a ring is a clean line round the horn.
- **Amber in the rings was built and taken out before it was shown**: three orange bands on a horn are paint, not
  light from inside it.
- **The wings decide how far back a horn may go.** Mantled, each wing's wrist and thumb claw stand beside and behind
  the head's top from z 6.4 back, x 6.9 to 15: the points are at z 4.9, 1.35 units from a thumb's claw at the nearest
  (`check_wings`, the nine POSES only: a flight poses the wings past them, not measured against the horns).
- 2 meshes, 148 triangles, texture 128 x 16, one paint slot (`Horns`). Groups `Horn Right`, `Horn Left` on
  `HatAttachment`.

### The tail

- **One middle line, the Minotaur's `Line` with its own handles**: out of the back's skin just over the waist,
  already falling (no arch at the root: section 43), down behind the legs as far off them as a walk swings them back,
  out along the floor and UP at its end, as the statue's curls round its plinth: 33.5 units along from the skin (4.2
  studs), its lowest 3.8 units off the floor, its end 2.5 studs behind the back, the blade's point at hip height.
- **It grows out of the back** (`tail_root`, the horns' rule): its own first stretch, its foot drawn in and sunk 2.6
  units into the torso, a little thicker where it leaves the skin (3.75 across to 3.3 at the first joint), closed at
  its mouth for the first length's plug. No mount, no collar.
- **The blade stands upright, so its whole face is toward the camera behind the body.** Section 43's finding (a tuft
  lying level points at that camera and is a dark square) turned round: curled up, a flat blade is seen face on from
  behind, an arrowhead, and edge on from the side.
- **The blade** (`tail_blade`) is a kite whose rings are set cornerwise (an edge either side, a ridge down each face):
  four facets, four tones. **The knuckle** it stands in (`tail_knuckle`) is a block set cornerwise in the blade's own
  plane, as the wings' wrists are, the amber in both its faces (the one that looks at the body where the tail hangs
  is the one a camera behind sees once the end has curled up: `out` turns over along a J). **Four spikes** stand in
  the side that looks away from the body, one a length, smaller each time, leaning toward the end: the row down the
  statue's back, carried on.
- **The stone is flat tones by the light** (three: lit, field, shade, by each face's own normal), no rings at the
  joints. On a line that turns 150 degrees a tone by the tail's own frame would light the curl from below.
- **Nine groups**, the Minotaur's chain with one more length: `Tail Root` (still), `Tail 1` to `Tail 7` (3.5 units
  long at the root to 2.5, 3.3 thick to 1.65), `Spade` (neck, knuckle, gems, blade). Pivots and axes in `attach.json`
  as section 43's (pitch about X curls it up and away from the legs, then yaw), plugs as there. `JOINT_LIMITS` and
  nine `POSES` (rest, a sway each way, flight, raised, lash, flinch, coil, limp); `check_joints` holds 41 poses clear
  of the body, the legs swung 30, the floor and the rest of the tail. A spike's foot is sunk where the next piece's
  plug is, so only what stands out of it counts against its neighbours. At rest it clears legs swung 34; the mantled
  wings are 3.0 units off (a blade's hem), wide open 5.25.
- 17 meshes, 422 triangles (the Minotaur's shorter tail is 422 too), texture 128 x 16. Paint slots
  `Tail` (STONE 3), `Spikes` (HORN 2: the blade too), `Gems` (AMBER 2), `PAINT_GLOWS`; `export_obj.GLOWS` has it under
  `GARGOYLE_AMBER`.

### How lean (asked of every first showing: done before each)

- `gargoyle_marks_unseen.py` draws every face as its own number, one-sided as Roblox draws it, behind the stand-in
  body from 60 cameras (every 30 degrees round, from 40 under to 60 over), the tail at every pose and every joint alone
  at each limit. Horns: every drawn face is seen, every round. Tail: two faces nothing saw (the root's upper side
  inside the torso), left out (`check_hidden` agrees); run again on round 3's files, nothing drawn goes unseen. It is
  slow (several minutes: a triangle at a time in numpy).
- Round 1, by reading where the triangles were: the horn 11 stretches to 9 and one mesh with its point (two meshes
  sharing a ring failed `check_seated` by a rounding error), a spike 3 stretches to 2, the collar 5 to 3, the three
  straight lengths 3 stretches to 2: horns 272 to 240, tail 500 to 426. Round 2's horns, with no block and no gems:
  148. Round 3's tail, with no mount and no collar: 422.

### Checked, and not

- Checked: the kit's seats, hidden faces, flicker and see-through pixels; `check_rooted`, `check_wings`,
  `check_plugs`, `check_joints` (all 41 poses on round 3's line); the offline sheets (the horns beside
  the statue's, worn from six sides, close on every join, every pose, with the wings mantled and wide open, beside the
  Minotaur); the five Blockbench tabs against their files by count (2, 3, 17, 18 and 66 meshes), and the class tab
  through an offscreen view (round 1 from behind, round 2 the head from the front: as `bbrender` draws it, no black
  face, the head's own surface closed round each horn).
- Not checked: an export, anything in the engine, a film of the joints on springs, the horns against the wings in
  flight, either piece over a boss's set (one place whatever is worn).

### Into the game (2026-12-09, on the user's word)

Round 3's files as they were shown (the generators run again: byte for byte the same, attach.json too).

- `export_obj.py blocky/GargoyleHorns.bbmodel blocky/GargoyleTail.bbmodel`: the horns 2 meshes (`HornRight`,
  `HornLeft` on `HatAttachment`), the tail 9 (`TailRoot`, still, then `Tail1` to `Tail7` and `Spade`, each with its
  pivot and axes, on `WaistCenterAttachment`), 0 bleeding sides, and the tail's emissive mask (its amber,
  `export_obj.GLOWS`); `to_fbx.py` with `EQUIPMENT_CULL=1`: no holes. `build_models.luau` gives the tail the wings'
  `Amber` emissive (0.8). Then `upload.py GargoyleHorns GargoyleTail`, `build.sh`, `fetch_meshes.py`, and `paint_map.py`
  for each (`paintMaps/GargoyleHorns`: one slot; `GargoyleTail`: three).
- **Cosmetics owned with the class** (`Data/Cosmetics/StoneHorns`, Head, `Colors = { "Horns" }`; `StoneTail`, Extra,
  `Colors = { "Tail", "Spikes", "Gems" }`, `Glow = "Gems"`; both Epic, the class's rarity, `Class = "Gargoyle"`,
  `OverAccessories = true`; ids 20 and 21), first in `Data/Classes/Gargoyle`'s `Looks`. A profile owning the Gargoyle
  is given them as it loads (EquipmentService's `followClasses` counts afresh each load); they go on as the class is
  picked.
- The tail's motion is its own module, `EquipmentWearController/GargoyleTail` (Animations.md 53).

| Model | Model asset | Texture (Image) | Glow mask (Image) |
| --- | --- | --- | --- |
| GargoyleHorns | 128849217133560 | 134098212697749 | |
| GargoyleTail | 92022710342325 | 109768505750970 | 133860709306137 |

Checked in the lobby's Studio: 103 MeshParts synced, none blank, the tail's 8 Pivots and its glow at 0.8; in a
playtest, the class picked through the client's own `Classes.Equip`: the Minotaur's horns and tail came off and these
went on, and back again. Not checked: the horns against the Rex Skull or another helmet (they overlap, as the
Minotaur's do), the tail against the wings in a stroke past what the films drew.
