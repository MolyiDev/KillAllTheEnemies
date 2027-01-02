# Models.md

How a model is made outside Roblox (Blockbench, Blender, a generator) and brought into the game. The look here is not
anime (CLAUDE.md); a section named after another game's thing is a worked example whose method, engine facts and
measured lessons still apply.

- **Every model is pixelated** (the user's rule, 2026-12-10): its texture is painted in sharp pixels, as the guns
  (section 18), the Wooden Chest and the Cursed Totem (sections 76 and 77, Textures.md section 4's last two
  sub-headings) are, uploaded at its own size and sampled `Pixelated`. **`ResampleMode = Pixelated` is in the model
  itself** (the user's, 2026-12-10): its builder writes it on every SurfaceAppearance (lune 0.11.2 writes it; never
  by hand into a file), so the instance in Studio shows it. No code in the game sets it. A model of flat colour is no longer finished: a new one is painted
  in pixels from the start, and an old one that changes gets a pixel variant.
- **One pixel size** (the user's pick, 2026-12-11; section 90): what stands in the world is **8 pixels a stud as the
  game draws it** (a model the game scales by `s` is painted at `8 x s`), what is held keeps the packs' 20. A model is
  never given a finer pixel for being big. `python3 tools/pixel_density.py` measures one.

- **Sections 1-6** are Last Wave's (Ballarc's) backpack: a tool with a moving part, worn as an accessory. **Sections
  7-12** are BeACastleLord's zombie family, structures, boss, stronghold and runes: their generators
  (`Assets/models/Enemies/zombie_*.py`, `cull_hidden.py`, `tools/stronghold_*`) live in `../BeACastleLord`, and the
  single-mesh prop pipeline they cite is its `.claude/skills/mcmodel-to-roblox` skill. This game's enemy rigs are
  `tools/rig/` (CLAUDE.md, "Enemy rigs"), held to section 7's contract.
- **Tripwire is retired.** Where a section says "upload through Tripwire", uploads and downloads now go through Open
  Cloud (`tools/studio_mcp.py`'s `upload_asset` / `download_asset`, or the folder's own `upload.py`), and edits in a
  place through Studio's MCP (Architecture.md, "Studio, playtests and probes").
- Where to start: **"The house style" below, for any model**; then 92 (an R6 horde enemy: its method first, then its generator), 18 (the blocky gun style and
  Blockbench method), 20 (a pack gun into the game), 21 (a gun of ours, in colour, and what a change costs to
  upload), 22 (equipment on R6), 23 (the pack is few boxes; grips placed by the game's hold code), 31 (round hollow
  things of meshes, cracks), 36 (equipment from a boss's body).

## The house style (settled 2026-12-22): every new model and texture, unless the user asks for another

The user, once all 64 were in the game: a future model or texture is in **this** style, "if asked it should be in other style" then in that one, for that
model alone. It is the bosses' paint on real, joined shapes: the 33 relics, 10 passives and 21 potions of round 5. **Open these sheets first**:

- `Assets/models/Relics/preview/round5/sheet.png`, `Assets/models/TraderRobot/goods/preview/round5/six_all.png`, `Assets/models/Potions/preview/round5/six_all.png`,
  and what they were measured against, `Assets/models/Relics/preview/round5/_refs/` (the Spider Queen, the Gargoyle, the T-Rex, the chests, the Cursed Totem).
- **How**: section 131 (its list first), Textures.md "Small things in the bosses' paint", the makers' brief `Assets/models/Relics/round5/BRIEF.md` (every note the user gave), the kit
  `Assets/models/Relics/kit5.py`. A set on it is a small file that points the kit at its own folder: `Potions/round5/potkit.py`, `TraderRobot/goods/round5/passkit.py`.

**Its pixels connect round every corner** (section 135, asked for "always" on 2026-12-23): the shared grid is laid first and the paint goes on it, so a band, a ring or an edge line runs on over every
edge of the mesh, slanted edges too, and **no line, shadow or little pattern is given up for it: a line that comes out as teeth means the face is laid wrong**. An older section that gives each face a picture or a grid of its own, or drops a
line because its edge slants, holds for its shapes and colours, never for how its pixels are laid.

In one breath: one idea that leads, named at first sight at 48 pixels; a strong outline; every part grown out of or held by the next; the house's teeth, claws and
spikes; no bare face and no noise (one field in three or four steps, one kind of line, one or two accents); ridges lit, creases dark, roots stained, tips pale; two or
three materials and one light; the back and the underside designed too; about 500 to 900 triangles for a thing seen close, none that nobody sees.

**What a kind keeps of its own** (its section below): its pixel (8 a stud in the world, 20 held or seen close), budget, bones, hold and body. Two kinds keep a look
of their own because the user asked for it: **an R6 horde enemy is painted calmer** (92, 93, 102: a hundred on screen at once), and **a gun keeps the pack's few
plain boxes** (18, 20, 21) with its paint as rich as they are.

**Never a reference for a look**, however new the file: relics rounds 1 to 4 (85, `relics.py`, `relics4.py`, the `.bbmodel` files in `Relics/` itself), the first potions and passives
(122, 125, `potions.py`, `passives.py`, the `.bbmodel` files outside `round5/`), any flat-colour first build (42, 44 to 47, 57, 68 to 70, 72 as first built: the
remake in each one's `pixel/` folder is the model), the texel-mottle zombies (7; Textures.md 1 to 3). **A section's numbers and mechanics hold; its look is this one.**

## 1. The pipeline, in order

1. **Keep the source in the repo**: `Assets/models/<Kind>/<Thing>/` holds the `.bbmodel` / glTF / `.blend` and a
   `bake.py` that turns it into what Roblox gets. Rebake rather than edit the output.
2. **Bake** one `.obj` + `.png` per moving part and a `bake.json` with each part's centre in the model's frame.
3. **Convert** to FBX at `global_scale=0.01` (without it Roblox imports 100x too big).
4. **Check it offline before uploading** (section 4): uploads are slow and permanent.
5. **Upload** each FBX as a Model, insert it (it arrives wrapped in two Models), reparent the MeshPart, delete the
   wrappers.
6. **Place the parts** at their `bake.json` centres, turned half a turn (section 3); tool parts are `Anchored = false`,
   `CanCollide = false`, `CanTouch = false`, `CollisionFidelity = Box`.
7. **Save the place**: what lives in the place (not in Rojo) is lost without a save.

## 2. A model with a moving part

- **Bake one mesh per moving part, cut where the animation hinges it**, at the same number the clips use, so the
  clips' numbers (the hinge, the grips) are numbers on the model.
- **Cut only the group that should come apart.** Cutting every node by height took a pocket up with the lid.
- **End every quad the cut runs through ON the cut.** An inflated box whose texel grid misses the cut reaches half a
  texel past it (the straps showed through the open mouth as two lines).
- **The cut opens faces, and they need texels**: paint a swatch per face into an empty corner of the one texture
  (assert it was transparent) so each part stays one MeshPart. A dark mouth and a lining colour make an open lid read
  as a hole, not a dark box.
- **Compose the node tree**: Blockbench groups are translated AND rotated; apply every parent's transform.
- **Write each `.obj` about its own bounding-box centre** and carry the centre in `bake.json`: Roblox re-centres an
  imported mesh on its box whatever you export.

### How the game holds it (the tool contract)

- A `Model` with an invisible `Handle` as `PrimaryPart` at the origin the animation is authored about, one part per
  moving piece. Moving parts get a Motor6D (`C0` = rest position, `C1` = rest rotation inverse). **That joint pivots
  at the part's CENTRE**, so a hinge is `C0 = T(hinge) * R * T(rest - hinge)`.
- **Read a joint's rest ONCE and hold the joint by a plain reference.** A weak-keyed table of Instances lost the entry
  mid-animation and the next read took a turned C0 for the rest (Animations.md section 9).

## 2b. Wearing it: armor, a weapon at the waist, a ring, a pack on the back

Engine rules an accessory built from an item's model paid for (this game's worn pieces: section 22, CLAUDE.md
"Worn pieces ... drawn outside the character"):

- **Weld the parts with `Weld`s whose C0 is written out, parented under the part they hold, never under the Handle.**
  `Humanoid:AddAccessory` (AvatarJointUpgrade, a known engine bug) deletes the joints inside the Handle, and a
  `WeldConstraint` takes its offset when it goes live, after the engine has moved the Handle onto the body. Both left
  the visible parts 24 studs under the ground while the invisible Handle sat on the back. Measured: welds under the
  parts survive on, off and on again.
- **`AddAccessory` is the call** (it joins with an `AccessoryRigidConstraint`). A copy elsewhere (a doll) is taken
  WITHOUT that constraint, which still points at the live body.
- **A body attachment name must exist only on the worn copy**: the engine matches those names anywhere in the
  character outside tools and accessories, so a held model carrying one steals other accessories' welds.
- **The attachment makes it right on every body scale**; a fixed offset from the torso does not. Read attachments off
  a live body before choosing an offset.
- A player's own accessories share the attachments (a cape on the back sits where a pack does).
- Seen from the front a back item is hidden by the body: check a worn item from behind before calling it missing.

## 3. What the Roblox importer does to it

- **An FBX from the `obj2fbx` path arrives turned half a turn about Y**, each part about its own centre (so parts at
  different depths come apart). Fix it on the parts (`CFrame.Angles(0, math.pi, 0)` about the centre), and again on
  any re-uploaded part. Section 17 has a whole multi-mesh FBX coming in as one body instead.
- **Tell a half turn from a mirror by reading the mesh back**: in a playtest,
  `AssetService:CreateEditableMeshAsync(Content.fromUri(part.MeshId))` gives every vertex; X and Z both negated is a
  rotation, one axis negated is a mirror (winding flipped, faces inside out). Vertex counts differ from the `.obj` (the
  importer splits vertices): compare signs, not values.
- **Sizes come through exactly** (to the thousandth): a size check proves scale and nothing about orientation.
- **A mesh can go up with no FBX and no importer** (2026-12-17, 29 meshes): an `EditableMesh` built in Studio from the corners
  (`AddVertex`, `AddNormal`, `AddUV`, `AddTriangle`, `SetFaceNormals`, `SetFaceUVs`), then `AssetService:CreateAssetAsync(mesh,
  Enum.AssetType.Mesh, { CreatorId = 34796361, CreatorType = Enum.AssetCreatorType.Group, ... })` through `execute_luau` in any
  place's Edit (nothing is put in the place). No half turn, no moving to its middle, no splitting: read back, every corner was where
  the file has it. For a static shape on a SpecialMesh, above all one that grows from its foot; a rig still needs its FBX.
  `Assets/effects/shaped/minotaur/upload.py` is the script.
- **`MeshPart.MeshId` cannot be set by a script or a plugin** (Rojo included): a new mesh is a new part. Keep the old
  one in a backup folder until the new one is confirmed.

## 4. Checking a bake before and after

- **Before uploading, render the baked meshes where the game will draw them** (on the rig at their `bake.json`
  centres, through the game's lens, beside the source): a pocket cut into a lid shows at a glance.
- **Compare an embedded texture with the file beside it before trusting either.** A glTF's embedded picture was right
  and the `.png` beside it a different image; the pack guns were the reverse (section 20).
- **After uploading, read it back out of the engine** (section 3) rather than trusting the exporter.

## 5. Tripwire, for this kind of work (retired; what still holds)

- **Check Studio has the code before a playtest** (grep its scripts for a symbol the change added): without
  `rojo serve` a playtest tests the old code with no warning.
- **A Studio playtest's server Heartbeat runs at 240 Hz**, not 60: time a probe with `os.clock()`, never by counting
  frames.
- **Keep every live call short**: one that waits several seconds timed the bridge out and could take the playtest's
  server down. One step per call: give, then read, then act.
- **Server state answers most worn/held questions without a probe** (accessories, welds, part positions replicate);
  client-only state (IK, a C0 the client writes) needs a client probe.

## 6. What is uploaded

Last Wave's backpack (two MeshParts); its ids are that game's. The one number worth keeping: a worn pack sized
against the torso came out at 0.175 studs a Blockbench pixel. This game's worn pixel is 0.125 studs (section 22).

## 7. An enemy body in Blockbench (the zombie family)

The method behind every boxy enemy body, measured off the original Normal, Runner and Brute meshes and paid for on
BeACastleLord's Spitter (one long box a limb z-fought at the feet; the second build followed this section and was
accepted, and six more enemies then passed review in at most one revision each). Painting is Textures.md.

### The rig

- **Bones**: `Root` > `Torso` > `Head`, `ArmLeft`, `ArmRight`, `LegLeft`, `LegRight` (legs under the torso like the
  arms). Extra joints are extra bones under them (`ForearmLeft/Right`; knees and ankles as `ShinLeft` > `FootLeft`).
  Keep these names: clips key bones by name, and `Root` is the one bone the game code looks up.
- **Front is +Z, the zombie's left is +X.** The model is centred on the origin in Y, feet at the bottom of `Root`'s
  pivot.
- **The rest pose is baked into the geometry, bones at zero rotation** (decided, and it stays): a hunch, a dangling
  arm or a hanging jaw is a rotated box, not a rotated bone. Every clip inherits the posture, a channel a clip forgets
  falls back to the silhouette instead of snapping upright, and the idle only breathes on top.
- **Clips key position and rotation only.**
- **Pivots**: an arm's at the CENTRE of its shoulder block (the block turns in place); a leg's inside the top of its
  thigh; the head's low at the back of the head; a forearm's at the elbow. Check in code that every limb pivot lies
  inside that limb's top box (a pivot 13 units below the shoulder cap would have lifted the hump off on a swing).
- **Legs rest straight**, even on a runner: the walk clip makes the stride.
- **A part that must animate on its own gets its own bone** (a big forearm, a carried shield pivoting at its grips).
  A structure has no humanoid bones (`Root` > `Body` > pods, `Mouth` > `Jaw`, `Arm`), with ground debris straight off
  `Root` so a pulse of `Body` leaves it still.

### The roster

BeACastleLord's Spitter, Charger, Exploder, Shield, Summoner, Summon and Nest, 176 to 610 triangles each.

### The shapes

Every body part is a STACK of boxes that taper and widen, never one long box (1 unit = 1 texel).

- **An arm narrows below a big shoulder block, then WIDENS again at the forearm and the hand.** The thin upper arm is
  what reads as a limb and not a pipe.
- **A leg is TWO segments: a thigh, then a shin with a foot poking forward at its bottom.** One step at the knee.
- **Every enemy gets a silhouette of its own from the torso** (hollowed to a spine and ribs, a bevelled slab with
  Popeye forearms, a hunch with the head tipped, a bloated gut with sacs on the back).
- **Details are small boxes on the big ones**, each poking at least half a unit out. Not claws, toes or knuckles.
- **A small, numerous enemy has a box budget** (about 15): drop the shoulder block but keep upper arm < forearm < hand;
  a leg is thigh > flat foot.

### Making the role read

The role ("can't be hurt from the front", "blows up") must read from the front AND the side at the reference distance,
with no animation:

- **Proportion carries the role before any detail does**: a big arm read as "a normal zombie beside a big arm" until
  the head sank below the big shoulder, the small side shrank and the lean went from 16 to 28 degrees.
- **Something on the back is invisible from the front** (a brood sac needed a crown over the head, one lumpy mass: two
  points read as cat ears). **Show the weak side** (one hollow with crystals on a navy back).
- **A structure needs a face** (Textures.md section 4) and must not stack like a cake (offset and yaw each tier).
- A hard hat is dome + crown step + peak (a brim all round reads as a bucket); a robe split per leg reads as shorts
  until the hem is below the knee; a hole is a ring of boxes proud of a dark box; a tear is a recess, not paint.
- **Fat reads round only from stepped lobes with the widest BELOW the middle**, the lowest drooping forward.
- Put a side detail where the arm isn't. A strap that holds something is a thin band plus a wrap across the held thing.

### Hands: the Brute's

The user rejected every thin detail on the extremities (claw boxes, nail tips, rows of toes, knuckle blocks) and asked
for the Brute's hands:

- **A fist block about as wide as the forearm, chunky finger blocks hanging below it** (each about half the fist wide,
  at different angles, curling toward the palm and splaying), and ONE chunky thumb on the inner side tipped out. All in
  the arm's own skin, the tip row a tone darker. No nail colour.
- **Count the fingers at the scale of the hand**: 4 on a big fist, 3 on a medium one (4 merged into a lump at
  distance), 2 on a thin arm.
- **The fingers curl INWARD (28 and 42 degrees), under the inner part of the fist**: the arm's outward tilt carries them
  out, and a weak curl read as splaying. Fingers lengthen the arm: check the lowest point against the ground.
- **Feet are one plain block**: a boot, or a bare foot painted as skin with dark splits for toes.

### Legs: two segments

- **Thigh > shin + foot**, one step at the knee (three steps in, thigh, knee tier, shin, boot, was sent back).
- **Everything else on the leg is painted**: a cuff, a boot with trousers bloused over it, an ankle strap, a knee hole.
- **A bowed leg is two angles** (thigh out at the hip, shin back in at the knee), never a knee box; but not on a
  brute meant as a threat ("goofy", 2026-09-27): straight legs splayed 4 degrees out as one line, feet wider than the
  hips, and a crouch on bent knees.
- **A leg that bends is three bones**: thigh (pivot inside its top), shin (pivot on the thigh's axis 0.5 above its
  bottom, its top tucked in), foot (pivot on the shin's axis inside the foot's top). End the shin box ABOVE the ankle
  pivot and texture the shin's top and bottom faces: both show once the joints move.

### Bones out

- **Give each zombie 1-3 bare-bone parts, asymmetric** (a forearm and hand, a leg, a spine and ribs in a dark hollow in the back; never a wound, VFX.md 142):
  it is what gives the originals their zombie read.
- **A bone part is about 2/3 as thick as the flesh it replaces** and ends in a bone hand or foot. Painting: Textures.md
  sections 3 and 4 (ridge lines; bone over near-black, never over red).

### Posing with baked rotations

A Blockbench cube has ONE rotation about one pivot, so rotations do not chain:

- **Carry the child's pivot through the parent's frame**: rotate the joint point by the parent's rotation, use it as
  the child's pivot, write the child's boxes relative to it. Blockbench turns a cube X, then Y, then Z
  (`R = Rz·Ry·Rx` about the cube's origin, checked against `matrixWorld` to three decimals).
- **Angles only add about the axis turned FIRST (X).** Any other curl: multiply the matrices, decompose back to ZYX
  Euler, put the pivot where the parent carries the joint and shift the box by the same offset.
- **A leaning torso moves the shoulders** (20 degrees moved them about 4 forward): move the arm pivots with them.
- **An arm reads as "in front of the body" from its FOREARM swung inward** (a Z roll), not the whole arm swung forward
  (a pillar beside the legs).
- **Measure the real extent after the build** (every box rotated, anything under the floor printed): a tilted hat
  raises the top, and a hand sat 0.3 under the floor.

### No z-fighting

- **Tuck each segment 0.5 into the next** instead of butting two faces together.
- **Neighbours differ by at least 0.25 on every side face** (a thigh 0.5 to 7.5 in a pelvis reaching 8, not 7.5).
- **Check it in code before building** (`check_coplanar`: no two boxes of one frame with overlapping faces in one
  plane). **Give boxes that could touch the SAME frame** so the check compares them; boxes in a frame of their own (a
  yawed tier) are checked by eye in a close-up.
- **Keep detail boxes off the big boxes' round numbers** (every contact the check caught on one body was a detail
  landing on a number a big box used).
- **Re-run it after every resize**; hidden faces count too. **A row of boards**: overlap neighbours 0.5 in x and set
  every other one 0.25 back in z.

### Triangles: every enemy is one skinned mesh, and there are thousands

Each enemy is one skinned MeshPart and every body is drawn up to the cap (CLAUDE.md, "Enemies and navigation"), so
every triangle is paid that many times. **Caps: a humanoid 500, a small swarm enemy 180, a structure 600.** A cube is
12 triangles.

- **Cull hidden faces** (`cull_hidden.py`, shared by every generator). Measured: a face with a `null` texture is dropped
  from both the OBJ and the glTF export (one cube 12 -> 10 triangles); `face.enabled = false` is NOT dropped from OBJ.
  Skip culled faces in the painter and the packer.
- **What the cull must do**: test in world space (boxes in different frames count); sample each face on a 0.25 grid
  against the UNION of boxes, a point on another box's surface counting only if that surface faces the other way; and
  guard joints.
- **The joint guard is the one that matters.** A face hidden by a box of ANOTHER bone opens a hole when the joint moves:
  it stays culled only if still covered with every bone on the path turned +-30 degrees about X and Z (smaller for pods
  and jaws; per bone, `JOINT_SWING`; as wide as the clips swing, +-90 for a crawl).
- **Only a structure that always sits on terrain may cull its undersides**; anything that walks, lies tilted, is thrown
  or is shown in a picture keeps them (the user caught a missing bottom from below).
- **Then drop what doesn't read at distance 110**: render with and without (tatters and small pods were a third of one
  body's triangles and none showed).
- **To change one part without repainting the rest, keep the random stream** and prove it with a pixel diff.

### A boss (the Bloater, 2026-09-26)

- **The atlas is the limit, not triangles** (never above 1024 px, the largest texture Roblox keeps): a lobe is a
  full-width box plus bulge STRIPS tucked 0.5 in, faces seen only from below share one rectangle, a skyline packer.
- Per-area detail rates do not scale to boss faces (pustules at 1/70 read as measles at 250 studs). Small limbs say
  "bloated": a height target that forces long legs makes stilts.
- **A bone carries no rotation into Roblox**: a mount point's direction is printed by the build as data.

### Building and checking

- **Boxes (`Cube`s) in the `free` format, built from a script** (Textures.md section 6), never by clicking: a change is
  one call again, and the file stays repaintable.
- **Check from four sides and close up** (front, three-quarter, side, back, then face and legs at ~50 units) before
  showing: the side shows limbs sticking out behind, the close-up shows z-fighting.
- **Make clipping a test, not a look** (`crossings()`: moving parts' faces sampled against the boxes round them, an
  offset search for the smallest move that clears it). A head and jaw went through a hood for four rounds of renders
  before the user's screenshot caught it. A hood that frames a head is built hollow (top, sides, back, 0.25 of air).
- **Keep the previous version when reworking**: the user may prefer the old one.
- **Size in the generator** (a `SIZE` on every box and pivot BEFORE painting, so the texture stays one texel a unit).
- **Screenshot sparingly** (one session's Blockbench screenshots were a third of its context): check geometry with
  numbers, look with one small render.

## 8. An enemy rig into the place (the Spitter, 2026-09-26)

The enemy half of section 1, done once end to end with nothing redone (`tools/rig/build.sh` makes this game's FBXs).
Do it in this order:

1. **Export from the `.blend` when the clips were authored in Blender**, on a COPY (the user's file is theirs), and
   verify the FBXs before uploading (Animations.md section 7).
2. **Upload** the rig as a Model, each clip as an Animation. The FBX's embedded texture comes through as the MeshPart's
   `TextureID`.
3. **Insert the rig into `ServerStorage`** (never straight into `Models`): a Model wrapping a Model with the skinned
   MeshPart and an unused `InitialPoses` folder.
4. **Build the shipped shape** (`ReplicatedStorage.Models.Enemies.<Name>`): a FRESH `Model` (the import's `WorldPivot`
   cannot be cleared), the MeshPart parented in, an `AnimationController` with an `Animator`; **the part's CFrame set
   to CANCEL Root's x and z** (Root at `(x, y, z)` in the part puts the part at `(-x, 0, -z)`; Y stays 0, Root at the
   box's bottom); `PivotOffset` identity, `Anchored`, no collide or touch, the Model's `PrimaryPart`; the MeshPart's
   `Transparency` 0 as saved (a rig saved at 0.75 drew see-through to anyone who came near after it spawned). Delete
   the import.
5. **The clips** are `Animation`s named as the data expects under `ReplicatedStorage.Animations.Enemies.<Name>`, **in
   both places** (the lobby's index plays the Walk and first attack: a T-Rex missing there stood in its rest pose), and
   the rig too.
6. **Check in a playtest**: `GetExtentsSize()` with Y as the height (X and Z not swapped), `TextureID` set, one clip's
   KeyframeSequence read back (Animations.md section 7).
7. **Save both places.**

### Changing an enemy that is already in the place (re-rig, resize, new clips)

1. **Back up** the `.bbmodel`, the generator, the `.blend` and the id list.
2. **Change the model at its source** (the generator): a hand edit in Blockbench is lost on the next run. Check first
   the file's texture is still what the generator paints; if not, the user painted on it.
3. **Rebuild the rig, then every clip from its script.** A size change multiplies every stud distance in the clips.
4. **Export from a copy, verify, upload.** New bones or a new size re-uploads EVERY clip; a clip-only change only those.
   Write new ids down as they come.
5. **Swap only the MeshPart** in the shipped Model (read the new Root, cancel its x and z, the same flags); the Model
   and its AnimationController stay.
6. **Set `AnimationId`s with the playtest STOPPED**: a write during a playtest goes to the play session.
7. **Update what size and clips decide in the data** (`CollisionSize`, reaches measured off the new poses).
8. **Playtest, then save.**

### Playtesting an enemy's movement from the server

- **Log a speed profile**: a Heartbeat connection reading `EnemyWorld:get(e, Components.Position)` and the state each
  frame, set up in the same call that spawns the body. Find `Components` and `EnemyWorld` by path
  (`GlobalShared.ECS.Components`, `.Worlds.EnemyWorld`): a search by name finds a same-named module elsewhere.
- **Wrap the damage and signal functions to log** what was hit and when, and restore them after (wrap and call
  through: CLAUDE.md, other sessions share the playtest).
- **The server cannot drive a player's movement**: the client owns its character, so a `PivotTo` every Heartbeat is
  fought back. A single `PivotTo` sticks.
- **Work the design numbers out in code first** (catch distance, skid length, stride), then prove them; for a rule over
  the map, copy the geometry into a script and count what passes before writing Luau (two root rules that looked right
  in words sent structures 80-110 studs deep).
- **`DataCore.Enemies:FindByName` takes the display name**, not the enum key.
- **Keep a probe across calls in `_G`**: spawn in one call, sample in the next few, disconnect in the last.

## 9. A structure into the place (the Nest, 2026-09-27)

By section 8's steps. What was new:

- **Re-rig through the generator, then write it into the `.bbmodel` in place**, keeping every uuid, and prove the
  paint did not move (texture and every face's UVs byte-identical, same triangle count).
- **Anything buried in the flesh rides Body, not Root**: a beam left on Root hung in the air when Body sank in the
  death. Things lying on the ground stay on Root, and are dragged along under a structure that moves (Root is what the
  renderer moves).
- **An open Blockbench tab writes the old rig back on its next save**: loading the file opened a SECOND tab of the same
  name; close the stale one.
- **A particle texture minted as an Image**: wrap the PNG in a one-quad FBX, upload it as a Model, and its MeshPart's
  `TextureID` is the Image id (VFX.md section 7).
- **Data pointing at place-only instances fails to load where they are missing**: the lobby loads every enemy data
  file through DataCore too, so the place must hold them (saved) before the data relies on them.
- **A structure that moves is data, not a new kind** (`BaseMovementSpeed` and a `WalkAnimation`; Animations.md
  section 12).

## 10. A boss into the place (the Bloater, 2026-09-28)

By section 8's steps. What was new:

- **The importer drops a bone that carries no skin weights** (four mount bones came back 12 of 16). Either add them in
  the place as plain `Bone`s (each turned so its UpVector points along the mount; positions under a bone are the
  `.bbmodel`'s over 8), or give each a sliver of skin before export (section 16's Tip bones).
- **A clip re-uploaded on an unchanged rig is only its own upload** and its `AnimationId`, set with the playtest
  stopped.

## 11. The stronghold: native Parts from a kit (2026-10-08)

BeACastleLord's ruined and restored stronghold, generated as plain Parts plus the old buildables' own mesh props, no
upload (`tools/stronghold_kit.py`, `stronghold_remake.py` / `.luau`, a Blender render of any view with cutaways;
`../BeACastleLord`). Six rounds with the user; each rule below is one of them, and they hold for any building made of
Parts here (Maps.md section 9):

- **A model file of lifted meshes is not served by Rojo**: no plugin can write `MeshPart.MeshId`, so every mesh prop
  arrives as a blank box, and taking such a mapping out again deleted the whole `Models` folder from Studio. Insert it
  by hand (or upload and insert, section 15).
- **Study before drawing, with numbers**: dump every part of the old models (pose, size, colour, material, `MeshId`)
  and photograph them. **Lift the old props, never rebuild them**: props rebuilt out of boxes were rejected on sight. A
  mesh cannot be mirrored, so lifted props go on sites that are not.
- **The generator's checks print zero before anything is shown**: z-fighting, floating parts, near misses, parts
  standing in the ways in.
- **Touching is built in, never left to two numbers agreeing**: anything fixed to a wall is LET INTO it past the wall's
  plane (masonry stands proud by a random 0.01-0.1). Fixing z-fights by pulling parts back a hair made exactly these
  gaps.
- **No two faces on one plane**: rails tuck 0.02 into posts, roof rows end 0.013 apart, a lintel drops 0.1 below its
  opening; walls of one height that meet get different course heights.
- **Two things that are one thing are authored as one** (a wall walk runs each wall's whole length). **A curtain wall
  runs into the tower's wall, not to its corner piers** (a slot opens between the piers).
- **Ways in stay empty, and the neighbour is the usual culprit**: clear zones tested in the WORLD against every site
  (rubble on a doorstep, a plinth across a door). Yard props go round the side.
- **A stair needs somewhere to stand at its foot and a rail at its head**: flights round the walls between landings,
  starting in the corner opposite the door, a handrail up the open side, a hatch railed on every edge but the one
  stepped through; a script walks every tread (rise 0.85 or less, 5.3 studs of headroom). The first stair began 0.6
  studs from a wall, facing it, and ended at a hole. **Every room has a floor.**
- **A roof sits on its frame by construction**; a door is a hinged group authored open and off the wall (flat against
  the stone read as unnatural); a banner is bracket, pole, cloth.
- **Ivy is a vine a face in broad masses, each rolled about the wall's normal by its own angle**: upright masses read
  as a ladder ("too still"), many small ones as messy; no moss on wall tops.
- **A handed thing is authored once and mirrored**, its zones flipped with it.
- **What the checks cannot judge, look at**: a turned part that should reach something, lifted mesh props (never tested
  for contact), whether a mesh fits what was built round it, and the look itself (a Blender render draws meshes as
  boxes).

## 12. The rune stones: one MeshPart, glowing through an emissive mask (2026-10-19)

BeACastleLord's dropped runes; the rules for any small glowing prop (Textures.md, "A lit mark on stone"):

- **Boxes and a texture, not a per-texel bake**, for anything lying around in dozens (the bake costs 7-11x the
  triangles): the stone 32 triangles, its mark 100-320.
- **One MeshPart, the glow from an EMISSIVE MASK.** A Neon second part looked no different from a plain one and is a
  second joint on every copy. The `SurfaceAppearance` carries the texture as `ColorMap` and a greyscale mask as
  `EmissiveMaskContent` (red channel: a stroke's face 255, its sides 150, the stone 0) at `EmissiveStrength` 2.
- **A script cannot write either map** (both need the Plugin capability): build the SurfaceAppearance in a model file
  (`ColorMap` as `<url>`, `EmissiveMaskContent` as `<uri>`; lune writes both today, section 18), upload and insert it.
- **Centre the mesh's box on what should pivot**, so the part's centre is the model's pivot.
- **A prop in a family's style matches its PAINTING, not its scale.**
- **Symmetrical left to right and front to back**: an off-centre step "so it reads as cut by someone" was sent back.
  Only what must be asymmetric (a letter) is.
- **Show the plan before uploading every piece**: upload one, look, then the batch.
- An inserted asset arrives as Model > Model > MeshPart; in one batch of property writes a `Name` change moves the path,
  so reparent first and rename in a second batch. A freshly uploaded image warns "Asset content representation is being
  generated" in the first playtest after; it passes on its own.

## 13. The lobby pads (2026-10-23)

A pad is one server Part under `Workspace.Lobby.Pads` (12 x 0.5 x 12, its bottom sunk 0.1 into the baseplate); its rim
and glow are built on each client by `LobbyController/PadArt` from the pad's CFrame and size, so they follow the Part
and each player sees his own colour.

The first hand-placed neon rims flush with the pad's sides z-fought on sight: **"no two faces on one plane" holds for
every Part in every place.** PadArt keeps it by construction (bars sunk 0.1 into the pad, standing 0.06 / 0.04 past its
sides, the X bars inside the Z bars' ends, the glow on undrawn Parts above the rim), and any change to its numbers, or
anything added round a pad, is checked by `python3 tools/lobby/pad_zfight.py` (keep its numbers in step with
`PadArt.luau`; it must print 0).

## 14. A gun out of native Parts: the Starter Pistol (2026-11-20)

The Starter Pistol left the game on 2026-11-29 (`Assets/models/GunsOld/1.rbxmx`; its generator
`GunSources/StarterPistol/make_pistol.py`). Its rules for a gun of plain Parts:

- **Only the model file goes in `Assets/models/Guns`**: everything under it lands in the place (a generator, its
  `__pycache__`, its renders). Sources live in `Assets/models/GunSources/<Gun>/`.
- **A pattern is geometry, not a material**: `DiamondPlate` tiles in world studs (four diamonds on a pistol, fewer on
  the first-person copy). Thin blocks, each ONE part through the gun out of both sides, scale with the model.
- **Author it at the data's `Length`**, muzzle toward +X, so `buildGunTool`'s `ScaleTo` changes nothing.
- **A `Muzzle` attachment on the barrel's front face** (without it the shot leaves from the middle of the gun's front).
- **Anything proud of a face is proud by a different amount than its neighbour** (0.012, 0.03, 0.04).

## 15. Lifting a place's own meshes into Studio (the range's front, 2026-11-23)

The range's front is the SHOP's portico, banners, lamps and planters lifted from the old Lobby file (Maps.md sections
8 and 9). No plugin writes `MeshPart.MeshId`, so nothing with a mesh can be created in place; the route that works:

```
python3 tools/uimatt/strip.py <LobbyOld.rbxl> <scratch>/old.rbxl Tags      # lune cannot read the Tags chunk
lune run tools/lobby/range_front.luau <scratch>/old.rbxl Assets/models/Lobby/Range/RangeFront.rbxm
# upload the .rbxm as a Model (Open Cloud), insert it into the place by id
```

- **Lift, do not rebuild** (section 11): deserialize the old place, take the real instances (reparenting keeps Beams'
  attachments, textures and SurfaceAppearances), and place each with ONE transform from where the kit stood to where it
  stands (`CFrame.new(target) * turn * CFrame.new(-source)`), so every relation inside the kit survives.
- **Write a turn as its twelve components** (lune's `CFrame.Angles` / `lookAt` are not trusted): a quarter turn facing a
  -Z front toward -X is `0, 0, 1, 0, 1, 0, -1, 0, 0`. A sign that reads backwards in a render is the first thing seen.
- **A MeshPart made in lune** needs `MeshId`, `InitialSize` (the mesh's own bounds) and `Size`; with `CanCollide` off it
  needs no collision data.
- **Finding a mesh the place does not have** (letters of an alphabet pack): bulk-imported meshes get rising ids with
  gaps; download the ids between two known ones and keep those with the pack's bounding size. A `version 2.00` mesh is a
  12-byte header (vertex size, face size, counts), vertices starting with three float positions, faces of three uint32.
- **Rendering a lifted model offline**: rewrite every `rbxassetid://N` in an `.rbxmx` to a `file://` path, then
  `ror render model.rbxmx --map place.rbxl`.
- **An uploaded Model cannot be archived**: build and check it offline first, upload once. An inserted model lands at
  its authored world position, so author it in place.
- A shell mesh cannot be given a door: build the room behind a lifted front from Parts.

## 16. A boss as rigid pieces on one skinned mesh (the Spider Queen's rig, 2026-11-26)

The spider is one mirrored mesh (`Assets/models/Bosses/Spider/Spider.blend`, a Mirror modifier on X, four materials) on
70 bones, every vertex 100% on one bone, so the walk is solved per joint in game and the death throws every bone apart
with no skin stretched (Animations.md section 18). `Spider/anim/rerig.py` did it once (backup
`Spider_v10_before_rig.blend`): do not run it again on the result.

- **Bones**: `Root` > `Thorax` > `Head` > `Chelicera_L` > `Fang_L` (and `_R`); `Thorax` > `ThoraxRib1-3`, `Abdomen` >
  `AbdomenRib1-2`, `Tail`, `Spine1-8`; per leg n (1 front, 4 rear) `Coxa{n}_L` > `Femur` > `Tibia` > `Metatarsus` >
  `Tarsus` (the blade) > `Tip{n}_L`. A bone's head is its piece's pivot (a leg bone at the centre of the joint lump it
  turns in).
- **Every bone points up Blender +Z with zero roll** (the exporter rederives bone axes and drops roll: a rest that is
  not identity breaks every clip). Pose channels are in the bone's frame, never world axes (Animations.md section 18).
- **Side names end `_L` / `_R`**: the Mirror modifier flips a vertex group's name only when it ends in a separator and
  L/R; `Leg1L` did not flip and the right legs were weighted to the LEFT bones. Every `_R` group must exist, empty, for
  the flip to find it. Left is Blender -X (the spider faces +Y).
- **A rigid piece is an island of its own**: a closed tube cannot come apart by weights, so each leg was cut at every
  joint. A joint's lump belongs to the PARENT, the bar leaving it to the child (pivot at the lump's centre); the child's
  cut end is extruded into the lump to the pivot and capped, so a bend of 20-35 degrees shows no gap. Pieces that were
  open shells before the rig are split, never capped (never the rims on the mirror plane).
- **`Victim`, under `Root`**: where the body in her execution is, carried by the execution clips (Animations.md section
  19).
- **A bone with no skin is dropped by the importer** (section 10): `anim/export.py` gives each `Tip` (the IK's end
  effectors) and `Victim` a 0.03-stud triangle weighted to it.
- **Checks that settled it**: with the Mirror on and the Armature off, every vertex has exactly one group and none on
  the wrong side; no face spans two bones; every bone pushed out breaks the body into clean pieces.
- **In the place**: `Models.Enemies.SpiderQueen`, four skinned MeshParts (`Bone` primary, `Neon`, `Steel` in Metal,
  `Dark`) each joined to `Bone` by a `SkinJoint` WeldConstraint, rebuilt into the contract as the T-Rex was
  (Animations.md section 16): `Root` under `Bone`, every part moved so Root sits at minus half the extents' height, the
  importer's RootPart, Motor6Ds and InitialPoses deleted, an Animator added. Clips under `Animations.Enemies.Spider`.
- **A boss mesh in this game is exported with flat faces**: the `.blend`'s smooth faces came out rounded blocks in
  Roblox; `anim/export.py` sets every face flat.
- **Her egg** (`build_egg.py`, `export_egg.py`, `Models.Enemies.SpiderEggSac`: every plate a rigid piece on its own
  bone) and **her young** (`build_spiderling.py`, `spiderling_clips.py`, `export_spiderling.py`, `Models.Enemies.
  Spiderling`: modelled at the queen's size and scaled by the exporter, clips' translations with it). Every piece is
  made from measures: a lifted, decimated Tripo skin had stray triangles and a leaning head.
- **Both are the lean painted build since 2026-12-13** (Textures.md, "The young leaned for their paint"): the
  Spiderling 816 triangles on 16 bones (`Root`, `Thorax`, `Head`, `Abdomen`, six `Femur`, six `Tibia`; its shell rides
  the belly, its blades their shins), the egg 904 on 16 (`Root` with the nest and the yolk, `Cap`, twelve plates, two
  `Peek`; no `Sac`, no `Core`), each with clips of its own.
- **Both are painted since 2026-12-12** (`Spider/pixel/young/`; Textures.md, the young's sub-heading): each ONE
  skinned MeshPart `Bone` under a SurfaceAppearance (no `Neon`, no `Stud` part or stud Texture, no `SkinJoint`), the
  Spiderling on 17 bones (its six `Tarsus` gone: no clip moves them, the blades ride their shins), the egg on its
  18, both playing the clips the flat rigs had. `young_pixel.py`, `export_game.py`, `fbx_check.py`, `upload.py --go`,
  `anim/place_build.py egg spiderling`, then `tools/studio_copy.py game lobby|afk` and save each place. The bullet
  above describes `Spider.blend`, still the source.
- **Into the place by script** (`Spider/anim/place_build.py queen|egg|spiderling`): inserts an uploaded rig, rebuilds it
  into the contract and replaces the model of the same name only once the new one is whole. A bone added changes no
  other bone's rest, so every uploaded clip still plays. An inserted model carries its asset's display name: rename it
  before reading its parts.
- **Since 2026-12-12 the game's rig is the painted, 49-bone cut** (50 with `Victim`; Textures.md, the Spider
  Queen's sub-heading, has why and what was measured). What differs from the bullets above, which describe
  `Spider.blend` (still the 70-bone source, never saved by the cut):
  - **Gone**: the 8 `Tip`, `ThoraxRib1-3`, `AbdomenRib1-2` and the 8 `Metatarsus`; `Tarsus` hangs from `Tibia`, and
    each cut bone's piece rides its parent. A blade's point is a spot on its `Tarsus`
    (`Client/Utils/spiderLegs.BladePoint`, asked by the old `Tip1_L` names through the boss code's bone lookups).
  - **One skinned MeshPart, `Bone`**, wearing a SurfaceAppearance (colour map, glow mask, `Pixelated`): no `Neon`,
    `Steel`, `Dark` parts and no `SkinJoint`. A rig of one mesh comes in with `Root` already under that mesh (no
    `RootPart`): `place_build.py` handles both.
  - **The pipeline**, each step on a copy: `pixel/spider_pixel.py` (lean mesh, paint, the clips an export bakes,
    the cut) writes `pixel/SpiderPixel.blend`; `export_game.py` its FBXs (checked by `fbx_check.py`); `upload.py
    --go`; `anim/place_build.py queen` in the Game place; then `tools/studio_copy.py game lobby|afk` for the model
    and `Animations.Enemies.Spider` (the Lobby's index draws her), and save each place.
  - **A clip changed in `Spider.blend` or `spider_clips.py` goes through the cut again** before it is exported: the
    70-bone action is not the game's.
- **The T-Rex followed the same day** (2026-12-12; Textures.md, the T-Rex's sub-heading): the painted, 26-bone cut
  (27 with `Victim`; `FootL/R` and `HandL/R` gone, `ToeL/R` hang from the shanks and `ClawL/R` from the forearms) as
  ONE skinned MeshPart `Bone` under a SurfaceAppearance, no `Neon` part and no `SkinJoint`, still `ScaleTo` 1.25.
  `TRex/pixel/trex_pixel.py`, `export_game.py`, `fbx_check.py`, `upload.py --go`, then
  `place_build.py game lobby afk` (it inserts and rebuilds in each place itself) and save each place.
- **The front coxae sit against the head**: a pose that crosses the front blades holds the coxa's swing back. Check a
  pose against the head by sampling the leg surfaces, not counting vertices.

## 17. A prop of several colours, into the place with no Studio step (the dynamite, 2026-11-27)

`ReplicatedStorage.Models.Dynamite`, the T-Rex escape's explosives (Animations.md section 16). Built by
`Assets/models/Bosses/TRex/anim/dynamite.py` into the open `TRex.blend` (one mesh per colour under an Empty), every
size and colour a constant at its top; 748 triangles.

```sh
cd Assets/models/Bosses/TRex/anim
blender -b <a copy>/TRex.blend --python dynamite_export.py -- ../fbx/dynamite     # Dynamite.fbx, Dynamite.json
# upload the FBX as a Model, download it to ../fbx/dynamite/Dynamite_upload.rbxm
python3 tools/uimatt/strip.py <upload.rbxm> <stripped.rbxm> Tags                   # from the repo root
lune run dynamite_rbxm.luau <stripped.rbxm> ../fbx/dynamite/Dynamite.json ../fbx/Dynamite.rbxm
```

- **One FBX, one upload, every piece in place**: a static FBX of several meshes comes back as a Model of MeshParts,
  each where it was exported and at its exact size, the `.blend`'s (x, y, z) as (-x, z, y) (section 3's half turn of
  the whole model as one body). The builder asserts each part within 0.01 studs.
- **Downloaded and rebuilt offline, served by Rojo**: the builder colours the parts (they arrive grey), makes the ember
  Neon, welds each to an unseen `Root` (the PrimaryPart the game moves) and writes the `.rbxm` the project maps. No
  insert, no place save; a rebuild is one command.
- **lune's names for a MeshPart**: its mesh is `MeshContent` (reading `MeshId` or `Position` throws "missing default
  value": use `CFrame.Position`); a downloaded model needs its `Tags` stripped first.
- **The exporter needs object mode**: a `.blend` saved posing its rig fails every headless select and export until
  `mode_set(mode="OBJECT")`.
- **Sized in the game's studs, built at the file's** (the T-Rex's file is 0.8 of the game).
- **ror draws a group's mesh only with `ROBLOX_ASSET_DELIVERY_API_KEY`**: without it, an empty frame and no warning.
- **What made it read at 40 pixels**: saturated red against the bone and green, two dark straps, a glowing ember at
  the end of a curled fuse. One wide belt with a gold buckle on red and cream read as a Santa suit.

## 18. Guns in the blocky pack style, drawn with sharp pixels (the Starter Minigun, 2026-11-29)

The starters' guns come from `Assets/models/GunSources/BlockyGunz` (ThePebblePrince's BlockyGunz Basic: 12 guns, its
licence in `ReadMe.txt`: commercial use and changes allowed, no resale of the files). It had no minigun, so one was
built in its style (`Assets/models/GunSources/StarterMinigun/`; named `Minigun` in its data, `StarterSmg.luau`). The
next gun in this style starts here, not from the packs again.

```sh
cd Assets/models/GunSources/StarterMinigun
python3 make_minigun.py           # StarterMinigun.bbmodel (+ texture): boxes, paint, the z-fight and symmetry checks
python3 bbrender.py               # renders it, the round before and the pack's M249, without Blockbench
python3 paint_check.py            # its small faces against the pack's, measured the same way
python3 bake.py                   # bake/: Body.json, Barrels.json, color.png, emissive.png, bake.json
blender -b --factory-startup --python export.py -- bake [heat 0..1]   # bake/StarterMinigun.fbx + previews
# upload the FBX (Model) and both maps (Decals); each Decal's downloaded file says its Image id (`id=`): asset_ids.json
python3 ../../../../tools/uimatt/strip.py bake/upload.rbxm bake/upload_stripped.rbxm Tags
lune run build_rbxm.luau bake/upload_stripped.rbxm bake/bake.json asset_ids.json ../../Guns/Common/4.rbxm
# then, from the repo root: the hold and the back fit ("The hold" below)
```

### The style, from eight packs

Studied 2026-11-29 (the user's `~/Downloads/models`: BlockyGunz, GunsPackVol1Gold, voxelspawns flintlocks, samus2002,
Tugkandeman Weaponry, Grimoire books). All are Blockbench box models with pixel textures; they differ in detail, not
craft. BlockyGunz: 8 to 22 boxes a model, 4 pixels a unit, angles 12.5 / -7.5 / -45 / 25, 13 to 39 colours a texture;
the others 1 to 2.5 pixels a unit, 45 and 22.5 degree turns, 7 to 24 colours.

What every one of them does:

- **The outline carries the model**: steps, cut-outs you see through, things sticking out (sights, levers, bipods), a
  few parts tipped off square. One block with a stick on it reads as a toy.
- **Thin strips, stacked, at different thicknesses.** No BlockyGunz metal box is taller than 2.75 units: a receiver is
  a 1.5-2 strip, a thinner one under it (0.625 tall, 1.15 thick), a wider one beside it. The steps are the detail.
- **Round is painted, not built** in BlockyGunz (a 1 x 1 barrel, light on top, dark under, a 2 x 2 bore); the other
  packs cross a box with its copy turned 45 about the barrel. A wide round thing is a stepped octagon (below) or, in a
  gun of ours, a square with its corners cut (section 31).
- **Two or three materials of clearly different value, and one small bright accent** where the thing works (a muzzle
  cap, bands, a gem, a lamp), a tenth of the model or less.
- **Tiny palettes**: each material a ramp of 3 to 5 tones. Never noise, never a gradient, never an outline round a face.
- **Lit from above, in the paint**: tops lightest, sides darker downward, undersides one dark tone.
- **Big faces are designed panels** (a frame, an inset plate, slots, a seam, rivets, a stamp), each a motif on a flat
  field. **Zero-thickness planes** for what is thin (a trigger loop, a belt), see-through between solid pixels.

### BlockyGunz in numbers (what ours must match)

- **Frame:** muzzle toward -X, barrel axis at y 2.25 and z 0, 4 texture pixels a unit, a rifle about 20 x 7 units,
  1.25 to 1.75 thick (a can hung on one side is the only wider part).
- **Kit, shared between its guns** (reuse the sizes): barrel 6.75 or 9.75 x 1 x 1; grip 1.5 x 3.75 x 1 tipped 12.5 (the
  M249's 25); grip foot 1.625 x 0.75 x 1.25 or 2.25 x 1 x 1.5; trigger plane 2 x 2.5 x 0 tipped with the grip; belly
  strip 5.25-6 x 0.625 x 1.15; sight wedges 1 x 1 x 0.5 turned -45; stocks tipped -7.5 or -12.5; the M249's can
  2.25 x 3.5 x 2.25 with a belt plane 1.75 x 2.25.
- **Greys** (R = G = B): dark metal field 28-35, its top bar 40-43, recess 22-25, slots 15-20; barrels 51 / 38 / 25, top
  61 / 51; the lighter second metal (magazines, ribs, slats) 53-84; silver stamps and rivets 107 / 117 / 132; white
  rail dots 204 over 178; a polished stripe 124 / 140; bore 0. Wood `#6b312c #773f34 #865141`, tan `#ccae9f` to
  `#f0e3d7`, white steel `#bdc1c1` to `#ffffff`.
- **Small faces** (`pack_paint.grey_face`): long sides are rows lighter toward the top, broken into dashes of 1-5 pixels
  of the next tone, often lined up with the row above; tall sides streak down the columns; ends one tone a row; tops
  stripes, lightest in the middle; bottoms one flat tone. `paint_check.py` prints these for the pack and a model.
- **Big faces are panels**, read off the pack pixel by pixel and kept as data in `pack_paint.py` (`FINS`, `SEAM`,
  `STAMP`, `RIVET`, `LAMP`, `PUMP_SLOT`, `VENT_*`, `RIBS`, `BELLY`, `BARREL_*`, `GRIP_*`, the feed window, the can).
- **Read a face as numbers.** Near-black greys look flat enlarged, and a crop across several faces reads as noise: cut
  each face out by its own UVs and print its pixel values in a grid (three rounds concluded "rows of dashes" before).

### Studying a pack again (`Assets/models/GunSources/study/`)

Run with `python3 -I` on downloaded files (they are not ours):

```sh
cd Assets/models/GunSources/study
python3 -I stats.py <pack folder>                         # every .bbmodel in numbers
python3 sheets.py <out prefix> [--textures <folder>] <models...>   # contact sheets, three models a sheet
python3 -I boxes.py <model.bbmodel>                       # its boxes: sizes, places, angles (the kit to reuse)
python3 -I face_sheet.py <out.png> 8 <model.bbmodel>      # every face cut out and enlarged, a row a box
python3 -I face_grid.py <model.bbmodel> 13,2,2:north      # one face as pixel values
```

In that order, `boxes.py` on the two or three models nearest to what is built. A Java item `.json` finds its textures
by name under `--textures` (a tall strip is an animated texture). Packs ship the same models several times: read one.

### What the user sent back, round by round

1. Built from taste and photos: "too different from them, from size, texture, how you use the blocks". **Measure the
   pack first; photos only decide WHICH parts exist.**
2. 39 boxes, 7.5 units wide, mid grey, noisy texture: the same answer.
3. Its texture: "study it thoroughly" (samples had crossed faces).
4. Bores off centre and unevenly spaced: **everything symmetric goes on the pixel grid and is asserted**
   (`check_symmetry` prints the muzzle as characters).
5. After the eight packs, strips, a round cluster and designed panels: "pretty good".
6. **A minigun has no grip or trigger under it**: held from behind, the grip off the back of the housing, leaning 20
   degrees back from upright (70 from the barrel's line; 35 was too flat).
7. **The trigger is a small thumb button** on the grip's side facing the muzzle, past its middle, no guard.
8. **Z-fighting** between the overlapping boxes of a round part, seen as soon as one was selected in Blockbench (the
   same colour on both faces hides it in a render and nowhere else).

What makes it a minigun: six barrels in a ring, clamps round them, a rotor, a carry handle on top, the rear grip, a
feeder and its belt down to a can on one side, a motor on the other.

### Building it (`make_minigun.py`)

- **A generator, not hand edits**: every box a `cube(name, from, to, paint)` line on the 0.25 grid; the texture packed
  and painted by the script, so a change of shape cannot leave a face unpainted (`pack_faces` asserts whole pixels).
- **A round part is a stepped octagon of five boxes that only touch** (`disc`: a square core and a thinner cap on each
  side). Three overlapping boxes z-fight on their shared ends. (Not the house way for round things: section 23.)
- **`check_coplanar` fails the build** if two drawn faces lie in one plane, face the same way and share an uncovered
  pixel. A face pressed against another box is left out with `hide=` (its texture `null`).
- **A part that spins is lit from its axis, not from above** (`barrel_face`), or the light turns with it.
- **Panels are drawn muzzle-left and mirrored for the north face** (`from_muzzle`), so both sides carry a motif at the
  same place; the sides differ by what sits on them.
- **Blockbench's face UV directions:** north seen from -Z (u runs -X), south from +Z (u +X), east from +X (u -Z), west
  from -X (u +Z), up (u +X, v +Z), down (u +X, v -Z); v always down the face.
- **`bbrender.py <model> <out.png>`** draws any `.bbmodel` or Java item `.json` with no Blockbench, matching
  Blockbench's viewport. Straight-on views flicker a pixel along box seams between versions: compare three-quarter
  views.
- **Into the user's open Blockbench tab without closing it**: `blockbench_load.js` beside the generator, run through the
  MCP's `risky_eval` (comment lines stripped), rebuilds every cube with its uuid as ONE undo step; then compare
  `Codecs.project.compile()` with the file cube by cube before setting `Project.saved = true`. One box:
  `cube.extend({...})` and `cube.faces[f].extend({uv, texture})` inside an `Undo.initEdit({elements: [cube]})`.
- **Never look through the user's viewport**: `create_offscreen_view`, then `set_camera_angle` and `capture_screenshot`
  with that view. Read `Project.saved` and compare the tab with the file before the first edit: unsaved work is the
  user's.
- **Blockbench 5 saves groups apart from the outliner** (`groups` beside `outliner`, whose nodes are `{uuid, isOpen,
  children}`); `bake.py` reads both.

### Sharp pixels: `ResampleMode = Pixelated` (Roblox, 2026-11-24)

- `SurfaceAppearance.ResampleMode`, `Decal.ResampleMode` and `Texture` take `Enum.ResamplerMode.Pixelated` (each source
  pixel a crisp square). Scriptable; not on `MeshPart.TextureID`, terrain or `MaterialVariant`. **Never on an appearance
  built on an EditableImage** (CLAUDE.md).
- **Upload the texture at its own size**, any size (ours 255 x 89), never upscaled: a Pixelated texture keeps it.
- **Every map is sampled on the colour map's grid**: the emissive mask is the same size on the same UVs.
- **Far away it is still mipmapped**: leave a pixel of air between faces and flood it with the nearest face's colour
  (`bake.flood`), or dark seams creep in at a distance.
- **The model file carries it, and only the file**: lune 0.11.2 writes it (0.10.4 did not), so every builder sets it;
  a smooth gun writes `Default` outright (once any file carries the property, `rojo build` writes one that leaves it
  out as an invalid -1). Every copy is a clone of the model, so it keeps it. Until 2026-12-10 the game switched it
  again on the source models (`GunsCore.GetModel`, `equipmentPieces`, `witchFx`, the coins, the totem); the user
  wants it seen on the instance, so the builders alone set it now. A gun's `IsPixelArt` is no longer read.
- **So a face is ONE quad with real UVs** (`bake.py`): the per-texel quad bake made the same gun 6,900 triangles, now
  756. Still cut up: a face with see-through pixels becomes rectangles of its solid ones (no alpha in the game), a pixel
  wholly under another box of the same part is left out, and UVs stop 0.02 of a pixel inside their rectangle.
- **ror does not draw Pixelated**: judge the look in Blender (`export.py` samples Closest) and in Studio.

### The emissive mask (SurfaceAppearance, live since 2026-02)

- `EmissiveMaskContent` reads only the RED channel (upload RGB) and is set at edit time or when the SurfaceAppearance is
  made: no script changes it. `EmissiveStrength` (0-40 in Studio) and `EmissiveTint` are scriptable: that is the heat.
  The glow is (mask x strength x tint + light) x colour map, so a near-black part needs a high strength (18 reads red on
  the 25-51 barrels).
- **The mask is the colour map's twin** (`bake.glow`): barrels in bands brightening toward the muzzle, ends at full
  round a dark bore, the front clamp at half.
- lune writes `ColorMapContent` / `EmissiveMaskContent` (`Content.fromUri`), strength and tint.

### The model, the frame and the moving piece

- `Guns/Common/4.rbxm` (`build_rbxm.luau`): an unseen `Frame` spanning the gun carrying `Muzzle`, `Body`, and a child
  Model `Spin` whose PrimaryPart `Barrels` is centred on the barrels' axis. `GunsCore.FindAxes` reads the barrel off the
  BIGGEST part's long side: the Frame makes it the barrel's (now it also points at `Muzzle`, section 20).
- **lune does not save an Attachment's `Position`**: set its `CFrame` (the first build had the muzzle 0.65 studs ahead
  of the hand instead of 2.45; caught by a ree run of the real Tool).
- **The bake's length is the gun as it stands**: a turned part reaches where its corners end up (measured flat, the gun
  came out 8% too small).
- `Client/Utils/gunSpin` turns `Spin` about its own X, **900 degrees a second at most** (six barrels repeat every 60
  degrees; past about 30 a frame they read as turning backwards), and raises `EmissiveStrength` with heat.
- **The model reaches the place through Rojo** (`Assets/models/Guns` is mapped in both project files) once Rojo is
  connected to that Studio.

### The hold (Viewmodel.md sections 3, 7 and 8)

- **Work `Hands` and `Barrel` out from the model's own coordinates** (the gun's box over every box's turned corners: a
  point is (xmax - x) / length from the back, (y - ymin) / height from the bottom), then
  `tools/ree/gunsheet.sh "<Gun>" <model file> <out>` shows each ball on its grip. `Hold = "Heavy"`
  (`tools/ree/bodyposeall.sh "<Gun>"`).
- **`Length` 4.5**: at 3.6 it read "a little bit too tiny" in third person. The shares do not change with it; the back
  fit does.
- **The muzzle is the top barrel's bore, not the axle**: a minigun fires the barrel passing the top. With the muzzle on
  the axle the user saw at once that "the bullets come out from a different place".
- **The back fit**: copy `src/Lobby/Client/Utils/backGunFits.luau` aside, run `tools/ree/backgunfits.sh <work dir>`
  (it rewrites every gun's entry; several passes), put only the changed gun's entry into the copy, write it back,
  StyLua. Look with `tools/ree/backgunall.sh`. Check with `diff` against the copy: other sessions' work is in that file.
- **A freshly uploaded mesh or Decal file comes down gzipped** (ror: "not a Roblox mesh"): `tools/ree/gunmeshes.py`
  unzips what it fetches.
- **A change of paint alone is one upload**: the meshes and mask are a function of the boxes (compare `Body.json`,
  `Barrels.json`, `emissive.png` with `cmp`), so only `color.png` goes up and `build_rbxm.luau` runs with its new id.
- **What the game's code does to the model is checked in ree** (`tools/ree/GunTool.luau`): mount the model where
  `GunsCore.GetModel` looks, run `buildGunTool`, print the copies' `ResampleMode`, the muzzle off the Handle and the
  `Spin` weld (ree knows the property; lune and ror do not). Ids: `StarterMinigun/asset_ids.json`.

## 19. Guns in the hand-painted pack style, built in Blender (the Heavy Minigun, 2026-11-29)

A second style beside section 18's: the user's pack in `models/fbx` (four guns, each an FBX and a 1024 PNG):
chamfered blocks, eight-sided barrels, one painted sheet with light lines along its edges. The Starter Minigun's parts
were built in it as the **Heavy Minigun**, the Minigun's "Stylized" skin until 2026-12-30 (out of the game; its files stay in `GunSources/HeavyMinigun`). The next gun in this style is
one short file and one pass:

```sh
G=Assets/models/GunSources
# 1. the pack in numbers (only when a new pack arrives)
blender -b --python $G/painted/study/pack_stats.py -- models/fbx/*.fbx        # sizes, triangles, angles, texel density
python3 $G/painted/study/sheet_stats.py models/fbx/*.png                       # colours, line widths, how hard the lines are
blender -b --python $G/painted/study/edge_lines.py -- models/fbx/*.fbx        # which edges carry a line
# 2. the gun: copy HeavyMinigun/heavy_minigun.py, change its pieces, run it inside Blender
blender -b --factory-startup --python $G/HeavyMinigun/heavy_minigun.py
python3 $G/painted/paint.py $G/HeavyMinigun                                    # the paint alone, after a paint change
# 3. hold it against the pack before showing it
blender -b --python $G/painted/study/edge_lines.py -- $G/HeavyMinigun/roblox/HeavyMinigun.fbx=$G/HeavyMinigun/color.png
python3 $G/painted/study/sheet_stats.py $G/HeavyMinigun/color.png
```

In the user's open Blender (they watch it change; never a new file, never a factory reset):
`exec(compile(open(P).read(), P, "exec"), {"__file__": P, "__name__": "__main__"})` with `P` the gun file's absolute
path; it removes what its last run left and builds again. Keep the pack's guns in the scene beside it and look with
the Blender MCP's `look`: the user judges it against them.

### The style, measured

The pack: a rifle 6-7 units long (0.5-0.7 thick), 1,658 to 5,758 triangles, 243 to 331 pixels a unit, a line 2-3
texels across; ours 3,128 triangles, 227 pixels a unit. Frame: muzzle toward -X, Z up, Y across, centred.
- **Shape:** blocks stacked at slightly different widths, long edges cut by 45 degree chamfers; barrels and round things
  eight-sided, bolts and rounds six-sided; a rail a row of small blocks; slots sunk in. Separate shells may pass through
  each other (a belt, a box, a chain).
- **One mesh, one material, one 1024 sheet**, flat-shaded, roughness 0.8, no metal.
- **A UV area over 1 means shared texels**: mirrored halves and repeats are painted once, which is how 7 units reach
  243-331 pixels a unit (their logos read mirrored on the far side for it).
- **One accent a gun** on its furniture (tan, olive, or orange with a bone wrap), brass rounds with grey links.
- **The paint** (its numbers in `paint.PALETTE`): a flat field, darker in the corners, light warm lines along edges
  (2.1-3x the field), sparse dark smudges, near-black specks and scratches, dashed panel outlines, flat white stencils.
- **The lines are the style, and they are not on every edge** (`edge_lines.py`): an inward edge never; under 35 degrees
  rarely; otherwise about half the edges lined on both faces, a fifth on one, a fifth broken, a fifth bare. A line is 1
  texel a face (2 on a third), swells and thins, stops short of corners, breaks every 25 texels or so, tails off in
  dashes. Accent parts are lined faintly or in dashes; rounds, links and rivets not at all.
- **Their edge is hard**: 60 to 143 in one texel; nothing is anti-aliased but the stencils.

### What the user sent back, round by round

1. **Z-fighting between the grip and its mount** (both 0.30 wide): `gunkit` stops the build on any two pieces' faces
   overlapping in a plane (`check_planes`).
2. **"The box of the bullets is just floating with nothing holding it"**: anything hung off the gun gets a visible
   holder (a chute open on the outside so the rounds show, a bracket), even where the pack's own floats.
3. **"Blurry compared to the other guns"**: paint at the sheet's own size, no smoothing (lines painted at 2048 and
   reduced peaked at 92 against the pack's hard 141), and pack islands tight (a margin of 0.0015 fills 71-78%).
4. **"Too thick, in ALL corners with the same thickness"**: one line of one width on every hard edge reads as
   generated. Measure a painted detail's coverage, width and breaks on the pack and on ours before showing.

### Building it (`painted/gunkit.py`, a gun's own file)

- **A gun is a list of pieces**: `kit.extrude(outline, x0, x1, material, ...)` along local X, `rect(...)` for a
  chamfered block, `ngon(8, r)` for a barrel, a matrix for a piece off the barrel's line, `ch0` / `ch1` chamfered ends,
  `hole` for a bore.
- **`sym` buys the texel density** (`sym="y"`, mirror planes, `sym=6` for a drum; `kit.instance` for repeats): one share
  is painted, the rest borrow it (1,026 of 1,467 faces). **Share only where the surroundings repeat too**: shared
  paint carries shared shading (a contact shadow showed on a bare side until it got a matching pod).
- **`weight` and `squash`** give fewer texels to what is rarely seen. **Watch "pixels a unit on full-weight faces"**:
  under about 200 the lines go soft. Buried faces are tested at points scattered over the face (centre and corners
  alone dropped a whole side where its rivets sat).
- **Repeatable to the byte** (check a refactor with `cmp`). Changing a piece moves the UVs: mesh and both maps go up
  again together.

### Painting it (`painted/paint.py`)

- Reads `paint.json` and `ao.png` (Cycles AO) and paints: flat fields, shade, a slow drift, smudges and specks, edge
  lines, dashes, stencils. Materials are `gunkit.ZONES` and `paint.PALETTE` together: add a material in both.
- **Edge lines** are strips of whole texels per face side, each edge's style from dice seeded by the edge so its two
  faces agree (`line_style`). A line never crosses onto a neighbouring island (islands 3 texels apart); a strip a few
  texels across takes one texel from one edge only; a squashed piece is lined end to end or not at all.
- **Stencils** are placed by a model point (`kit.decal`, `kit.stitch`), shapes `paint.MARKS` (ours: a horned skull,
  slashes, chevrons; never the pack's logos). The emissive mask is a piece's `glow=`.

### Into the game

- **Which side is which**: a minigun carries feeder and can on the shooter's RIGHT (+Y with the muzzle toward -X and Z
  up), clear of the body at the hip (`build(game={"mirror": True})`).
- **The export**: Roblox's importer takes Blender's x, y, z as the game's -x, z, y, so a model point (x, y, z) is
  written (-x, -y, z) and arrives (x, z, -y), in studs at the data's `Length`.
- **Upload as section 18**, ids in `roblox/asset_ids.json`, then build with the Starter Minigun's builder:
  `lune run build_rbxm.luau <upload_stripped.rbxm> <bake.json> <asset_ids.json> <out.rbxm> <ModelName> smooth`
  (`smooth` keeps its maps filtered: no `IsPixelArt`, this sheet is meant to be filtered).
- **Its effects** are the Minigun's kit under its own look (`gunFx`'s `HeavyMinigunFx`), because where the casing leaves
  and the flash sits belong to the model: `FlashOffset` from the muzzle to the barrels' axis, `Port` the feeder's outer
  face, both in the muzzle's space (+X right, +Y up, +Z back) at the data's `Length`.
- **The hold**: shares as in section 18, then `tools/ree/guns.sh "<Gun>" "<Gun>"` side by side, `bodyposeall.sh`, and
  the back fit.
- **A script cannot read `SurfaceAppearance.ColorMap`** ("lacking capability Plugin"): read
  `EmissiveMaskContent ~= Content.none` and `EmissiveStrength`, and wrap a probe's read in `pcall`.
- Not yet judged in Studio's own filtering (3 texels between islands, mipmapped at a distance).

## 20. The pack's own twelve guns, each with a piece that works (2026-11-29)

The twelve BlockyGunz models are the game's guns (the old place's twenty are in `Assets/models/GunsOld`, outside what
Rojo serves). The whole pipeline is `Assets/models/GunSources/BlockyPack/`:

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py [gun ...]         # out/<Model>/: Body.json and a .json a moving piece, color.png, emissive.png, bake.json
blender -b --factory-startup --python export.py -- [Model ...]   # out/<Model>/<Model>.fbx and six previews a gun
python3 sheet.py                  # preview/rest.png and peak.png: every gun at rest, then worked and hot
python3 upload.py [Model ...]     # Open Cloud: the FBX and both maps up, the Image ids, upload.rbxm back
./build.sh [Model ...]            # Assets/models/Guns/<rarity>/<Model>.rbxm
# then, from the repo root: tools/ree/guns.sh, tools/ree/bodyposeall.sh, the back fit (section 18)
```

`guns.py` is the one file a gun is described in (model name and rarity folder, length in the hand, muzzle and casing
port, the cubes that heat, the pieces that move, where its hands go); `bake.py` prints each gun's `Hands` and `Barrel`
for its data file and writes `bbmodel/<Model>.bbmodel` (the model as baked) to try a change in Blockbench, which then
goes back into `guns.py`. It keys a gun by the pack's name (`Glock-19`, `M107`), not the data's `Name` (CLAUDE.md,
"Data"). Ids: `asset_ids.json` (replaced ones in `asset_ids_old.json`).

### What the pack's files needed

- **The colour is `textures/<gun>_texture.png`, not the picture inside the `.bbmodel`**: three embedded copies still
  carry Blockbench's template squares on faces that show. Compare the two before trusting either (section 4 had the
  reverse). `ImageChops.difference(...).getbbox()` on RGBA images looks only at alpha and said "same".
- Two faces of every cube have their UVs backwards (u1 < u0); a flat cube has four zero-size faces; stray texels no
  face shows (crop maps to the faces' UVs); every cube is named "cube" (`guns.py` names them by index in `elements`).
- **The upload's MeshParts come back with their pivot turned** (a `PivotOffset` a quarter turn about X, the FBX's Z-up):
  reset it in the build script of any model whose pivot is used (the Eye Book lay flat in the hand until
  `build_book.luau` put every piece's `PivotOffset` back on the hinge, unturned).

### The pieces that move

| Gun | Piece | What it does |
| --- | --- | --- |
| Glock-19 | `Slide` (its top and its sights) | runs back 1.25 units over the barrel, which stays |
| Revolver | `Hammer`, `Cylinder` | the hammer tips back 35 degrees about its foot; the cylinder turns a quarter a shot and stays |
| UZI, UMP45, M16, AK-47, SCAR, Dragunov, M249 SAW | `Bolt` (made: a handle each side of the receiver) | runs back 2 to 2.5 units |
| M107 | `Barrel` (the barrel and its brake), `Bolt` | the barrel recoils 1.25 units into the handguard and comes home slowly |
| Double Barrel | `Break` (both barrels, the rib, the fore-end) | drops open 24 degrees about the hinge, the left hand with it |
| SPAS-12 | `Pump` | worked back 2 units and home by the left hand |

- **Where a piece goes is on the model; how it gets there is its name's.** Each piece is a child Model named in
  `GunsCore.PIECES`, its PrimaryPart its one mesh, with two attachments: `Pivot`, and `Peak` (Pivot at the end of the
  travel). `buildGunTool` hangs it on a Weld of its name; `Client/Utils/gunAction` moves it in the Pivot's frame (a turn
  about the hinge; a scaled copy uses its own scaled attachments), timed by `gunAction.MOTIONS[name]`: snapped (thrown
  by the shot, coasts home), worked (eased both ways, its far end on the cycle sound), stepped (never comes home).
- **A piece on its way home goes back out from where it is** (`From`), never from rest.
- **Iron sights to aim down (2026-12-26)**: `guns.py`'s `drop` leaves out the pack's wedges, `sight_box` adds the posts
  (`pack_paint.sight_face`: the front one's tip alight), `sight` is that tip, which `build_rbxm.luau` writes as the `Sight` attachment
  (Viewmodel.md 9). The Rocket Launcher's are in its generator (`SIGHT`). A taller model changes `Hands` and `Barrel`: copy the bake's.
  After the upload: `make_packs.py` and `wear_packs.luau`, `put.py` in all three places, then `Gold/` (its README; `choice.json` keeps the
  gold guns' tips gold) with `paint_maps.py`, and the back fit. The ones before: `BlockyPack/versions/before_sights/`.
- **The bolt handles are the only other boxes added**, on BOTH sides: first person sees a gun's left side and top, so a
  handle on the right alone would never be seen by its holder. Painted into empty texture by `bake.paint_added`.
- **The left hand goes with the piece it holds** (`TGun.LeftHandOn`): first person moves the hand by the piece's
  transform, third person by `gunAction.Shift`.
- **lune writes a CFrame's twelve numbers, not its maths** (`build_rbxm.luau` writes rotation matrices out by hand).

### Heat on every gun

- Every pack gun's meshes carry the emissive mask; `gunSpin` raises `EmissiveStrength` only on SurfaceAppearances that
  have one (`EmissiveMaskContent ~= Content.none`, read once at the first shot; a LocalScript may read it). A shot adds
  its `FireInterval`'s share of four seconds, so every gun is hottest after four seconds of steady fire, and a slow
  gun's heat holds for one and a half intervals before it cools.
- **The mask is banded back from the muzzle** over `hot.reach` units on the barrel's cubes, half on `warm` ones, the
  bore dark.
- **A light texel is masked down** (`GLOW_GREY` 51 over its brightness): the strength is tuned for near-black barrels,
  and the white Revolver burned out to yellow.

### What a frame costs

A gun with nothing to turn is asleep unless it is hot (`gunSpin.Drive` returns at once without a `Spin` Weld); a
piece's place is worked out once a frame and kept (`gunAction`'s `Placed`), never read back off the Weld's `C0`; a
swatch not on show asks for gun 0, or it copies a model each time.

### What the game needed

- **`GunsCore.FindAxes` points the barrel at the model's `Muzzle`** when it has one (the volume test is fooled by a few
  small pieces on a one-mesh body).
- **A model's `Port` attachment is where its casing leaves** (copied onto the Handle, read by `gunFx` in the muzzle's
  space), so guns share a kit with no look of their own. `TGun.HasCasing = false` throws none.
- **A first-person casing is a template of its own** (drawn at the hold's scale); a pool at its cap gave a new template
  none, so `motorParts.Take` rebuilds a parked part of another template. A new pool that keeps parts per template gives
  parked ones up the same way.
- **A skin is the gun's own record with another model's look** (`TGun.Skins`, `GunsCore.Look(gun, look)`: look 0 is the
  gun): same Id, Name and numbers, the skin's `ModelName`, `Hands`, `Barrel` and `Fx`. Its Tool is `<gun> (<skin>)`
  (`GunsCore.ToolName` / `FromToolName`), so clients find grips and kit from the Tool alone, and its back fit is under
  that name. Saved by Name (`TProfile.Loadout.Skins`, `SkinsOwned`); the wire carries the look's number.
- **The weapons screen's skin strip is the picker** (`WeaponsController/Stage`). No skin is sold or given yet: the lobby
  console's `weapon skin <weapon> [look]` owns one.
- **The UZI is held as a pistol**: shouldered as a rifle it sat against the chest.
- **A solid box with see-through texels is a hole in the game**: Blockbench draws a face from both sides, a MeshPart
  from one, and the user saw straight through the Double Barrel's fore-end. `bake.fill_holes` paints such texels with
  the nearest painted one of the same face (a flat cube and a one-texel plate keep theirs).
- **Checks**: `tools/ree/GunTool.luau` (muzzle, each piece's Weld, every surface Pixelated); `tools/ree/guns.sh` (side
  views: every hand on its grip, every barrel line on its barrel; first person: every muzzle under and right of the
  crosshair); `bodyposeall.sh`; the back fits and `backgunall.sh`. Both render harnesses work the held Tool on each shot
  (`gunAction.Kick`, `gunSpin.Kick`).
- Open: the textures, sharp pixels and glow not yet judged by eye in Studio (judged in Blender, which samples
  texel by texel as Pixelated does).

## 21. A gun of ours in the pack's kit, in colour (the Multi Pistol, 2026-11-30)

The user on the first Multi Pistol (a voxelspawns flintlock): "doesn't go with the style of the blockygunz, remake it so
it goes with its style, it's the first rare weapon so its colors should be a little bit different rather than gray /
black". Rebuilt by a generator in the pack's kit: `Assets/models/GunSources/MultiPistol/`. Section 18 is the style,
section 20 the way into the game; this is what a COLOURED gun of ours added.

```sh
cd Assets/models/GunSources/MultiPistol
python3 make_multipistol.py preview   # MultiPistol.bbmodel (+ texture), the z-fight and muzzle checks, preview/*.png
# into the user's open Blockbench: the first time loadModelFile({path, content, name}) through risky_eval, after
# that blockbench_load.js (one undo step; it stops if the tab has unsaved work)
# into the game (once the user asks): BlockyPack's bake.py Multi_Pistol, export.py, upload.py, build.sh
```

### The shape

- **A real thing, looked up first**: a box-lock "duck's foot" volley pistol, its hammer on top in the middle (it reads
  from both sides and from behind, where first person looks), no wood under the barrels.
- **The pack's kit, measured again** (`study/boxes.py` on the nearest guns), reused part by part; the gun's own angles
  are the pack's (12.5; 22.5 made it as wide as long). 16 boxes, 250 triangles.
- **A muzzle ring is 6 x 6 pixels** on the 4 x 4 barrel, so the 2 x 2 bore sits in the middle (`check_muzzles`).

### The colours

- **Every grey the pack paints goes through one function** (`steel(v)`: a step lighter, and blue), so `pack_paint`'s
  motifs are reused and come out blued steel (field `#283652`, barrel `#3b4d72`); the pack's silver maps to brass.
- **Three materials and where each goes**: blued steel (barrels, collar, lock, hammer), the pack's wood on the grip,
  brass where the gun works (muzzle rings, a band, the plate, the guard, the butt cap). Brass `#fae282 #ecbe46 #cd962c
  #a06c20 #704818`.
- **The pack's wood** (`#91604e #865141 #773f34 #6b312c`): bands across the grain (`GRAIN`), drifting a pixel every
  row or two.
- **A part that moves takes the tones of what is round it**: a hammer in the lighter metal was "too light compared to
  what is around it".

### What the user sent back, round by round

1. **"I didn't said to upload."** An upload is permanent (Open Cloud cannot delete it) and a model is reviewed in
   rounds. A model request ends at the generator, the Blockbench tab and the renders; the game's file, the data and the
   uploads wait for the user's word (CLAUDE.md, "Assets", now allows uploads the work needs, but never a take still in
   review). Unused uploads: `MultiPistol/unused_uploads.json`.
2. **A command the user stops may already have run its first steps**: read the files back before saying what a stopped
   command changed.
3. **"What is this button on the top?"** A flintlock's cock, flint, frizzen and pan, correct for the real thing, read as
   unknown blocks: the hammer is a revolver's (an arm and a thumb spur) and nothing else stands on the lock. **A small
   cube on top of a gun is a button.**
4. **A locator is drawn as an icon on the model** and read as a painted mark: the generator writes none; muzzle and port
   are constants handed to `guns.py`.
5. **"The thing on the top of the middle barrel is going through it"**: the sight wedge sunk to its middle in a short
   ring came out front and back; at half size standing on the ring, only its lower corner in it.
6. **"The hammer goes up instead of down"** was about the ANIMATION, not the model: **a complaint about how a piece
   moves changes its travel only.** The hammer leans back 35 at rest and a shot tips it 25 further back and down, then
   home.

### Two checks the generator added

- **`check_sides`**: `check_coplanar` compares only boxes turned the same way; two boxes tipped by different angles
  about Z still share a side plane when equally thick, and z-fight where their outlines cross. Make one a pixel thicker.
- **Outputs compared by checksum** after a tidy-up (the FBX carries a time, so it never matches).

### Into the game

- **`guns.py` takes a model of ours with `made`** (the folder beside `BlockyPack` holding `<made>.bbmodel`):
  `bake.made_source` reads the file's texture and the cubes by NAME; the entry takes muzzle, port, travel, pivot and
  cube names from the generator's constants, so a change of shape cannot leave them behind.
- **A positive turn about Z** is counter-clockwise seen from +Z with the muzzle on the left: the top goes toward the
  muzzle.
- **The heat mask is read off a texel's RED** (`bake.glow_of`): the glow's tint is red, so a blue barrel glows by its
  red alone (masked by its blue it came out at half). On blued steel the heat reads salmon; brass at half glows orange.
  A bore must be 14 or darker in every channel to stay dark (`BORE_GREY`).
- **What a change costs:**

| What changed | What goes up again | Then |
| --- | --- | --- |
| A box's place, size or pose at rest | the FBX (take `model` out of the gun's entry in `asset_ids.json`) | `build.sh`, the data's `Hands` and `Barrel`, the back fit |
| Paint only | the two maps (`upload.py --maps`) | `build.sh` |
| A piece's travel, the muzzle, the port | nothing: they are attachments in the `.rbxm` | `bake.py`, `build.sh` |

- **`upload.py` skips a gun that is in `asset_ids.json`**: move a replaced model's entry to `asset_ids_old.json` first.
  To build from a mesh already uploaded, download it to `out/<Model>/upload.rbxm` and gunzip it.
- **`Hands` and `Barrel` are shares of the gun's box**: a hammer that stands higher at rest changes both.
- **A gun with Blockbench meshes is wound in its file and checked before upload** (2026-12-03): Roblox draws one side
  of a face, Blockbench and the export's Blender previews both, so a face wound inside out is missing only in the game
  (a crossbow's limbs, woofer cones, a fireball's licks, the inside of claws were missing in Studio). Without
  `keep_winding` the bake winds each triangle away from the mesh's middle, right only for a convex mesh. So a generator
  winds every face itself, away from the middle of a CONVEX piece it bounds (never a whole bent mesh's:
  `make_lasercannon.py`'s `CLAW_PARTS`), and `python3 check_winding.py` (in `BlockyPack`) passes with 0 findings before
  an upload (it names a gun needing `keep_winding` or a generator winding against itself). See the result in ror on the
  built `.rbxm`, not in Blender's previews.
- **The checks**: `tools/ree/GunTool.luau`, `guns.sh "<Gun>"`, `bodyposeall.sh`, a `Viewmodel.luau` run with
  `"Only":"Shoot","Debug":true` (each piece's travel a frame), the back fit (section 18).

## 22. Armour from a Minecraft pack onto R6, and equipment in its style (2026-12-01)

The user bought two armour packs (Berserk and Mage, `~/Downloads/equipmentmodels`: Blockbench models for a Minecraft
body, four colourways each) and asked for them on R6 and for our own pieces (Knight Helmet, Knight Shoulders, Hip Pack)
redone in their style. Both went in as Mythic sets, were rebuilt at half the pixel the same day, and **the two pack sets
were taken out of the game on 2026-12-04** (sources kept); equipment skins were removed too. What stays is the pixel
(0.125 studs) and the rules every worn piece since is built by. Everything is under `Assets/models/Equipment/` (its own
disk, not in git). **Start at "The half pixel"**; "The fit" is the first fit's history. A piece made from a boss's body
is section 36.

```sh
cd Assets/models/Equipment
python3 packs/fit_fine.py [Colourway ...] [preview] [holes]   # the packs at the half pixel -> packs/fine/, preview_fine/
python3 blocky/make_equipment.py preview # our pieces' .bbmodel, EquipmentOnBody.bbmodel, attach.json, blocky/preview/;
                                         # fails on a box inside the body or a flicker
python3 check_faces.py [-v] <model.bbmodel> ...   # pairs of faces that flicker, any box or mesh at any angle
python3 export_obj.py [<model.bbmodel> ...]       # <folder>/export/<Model>/<Mesh>.obj + .png + .json, in studs
python3 export_obj.py --to next [...]             # the same into <folder>/next/: a round to look at
blender -b --factory-startup --python to_fbx.py   # each export as <Model>.fbx, and preview_front / _back.png
python3 upload.py [Model ...]                     # FBX + texture through Open Cloud -> asset_ids.json, upload.rbxm
./build.sh                                        # equipment_models.rbxm, which Rojo maps into both places
python3 fetch_meshes.py                           # meshes/: local copies for the offline renderers
```

| File | What it owns |
| --- | --- |
| `blocky/bbfile.py` | the R6 stand-in body (its round head, section 41), the texture atlas, writing a `.bbmodel` (cubes, meshes, groups) |
| `packs/fit_r6.py`, `packs/fit_fine.py` | a pack onto R6: the first (quarter-stud) fit, and the half-pixel one |
| `blocky/make_equipment.py` | our pieces, every box a `box(...)` line, painted by the script |
| `check_faces.py` | the flicker check, imported by every generator |
| `export_obj.py` | one mesh an R6 part, see-through pixels cut out as geometry, with its attachment |
| `to_fbx.py`, `upload.py`, `build_models.luau`, `build.sh` | the meshes into the game: FBX, upload, the model file |
| `fetch_meshes.py`, `worn_check.luau` | local copies of the uploaded meshes, and a stand-in body dressed in them for `ror` |

### The packs, measured

- **Format:** Blockbench "free" 5.0, one 128 x 128 texture, one pixel a unit; bones `head`, `body`, arms, legs and
  `*_feet` under a root, the right arm at +X, facing -Z.
- **Build:** a dark shell wraps each limb half a unit proud, bright plates over it, rings a unit thick tilted 7.5 to
  12.5 degrees, studs as boxes turned 45, horns as chains of boxes; half the boxes tipped off upright.
- **Painting:** a plate's face is a bevel in three tones of one ramp (top row and left column lit, bottom and right in
  shade, the corner darker); ramps turn in hue as they darken. The colours are in `make_equipment.py`.
- **See-through pixels**: a Roblox mesh drawn with alpha sorts wrongly against itself, so `export_obj.py` cuts each face
  into rectangles of its solid pixels.
- **Flicker comes with the packs** (94 and 38 pairs of faces in one plane): a fit must remove them, not only add none.

### The fit, and the three rounds it took

The Minecraft body is R6's across and deep but half as tall again, and R6's head is 5 across to Minecraft's 8. Rows
deleted on a staircase ("it should look the exact same in the two bodies, it just adapted") and heights scaled by 2/3
("look stretched") were sent back; what stood: **place each piece by the scale, never deform a piece or a pixel**, small
touching pieces are one thing (a buckle is two posts and two bars), then separate every flickering pair. **Compare a
fitted model with the pack's own picture piece by piece before handing it over**, and **a flicker check that only looks
at unturned boxes misses most of it** (a box turned about Z keeps its Z planes).

### Our pieces in that style (`make_equipment.py`)

- One pixel a unit, the packs' colours, the bevel on every plate, studs as boxes turned 45, rings as bars. **Our unit is
  0.125 studs** (`UNIT`).
- **A piece goes round a body part, never through it** (the Hip Pack's belt was "a literal block"; pieces "should be
  around the body parts, not be inside them"): a shell is walls, a ring bars, a helmet walls and a lid, a visor two
  plates meeting in a ridge. `check_outside` fails the build when any box reaches more than 0.02 units into the
  stand-in's head, torso, arms or legs.
- **A helmet leaves the face open** ("make the KnightHelmet show the player head"): a brow band and cheek plates, the
  visor built shut and swung up on its pivots (40 degrees; at 55 the comb came through it and it floated off the skull).
- **No see-through pixels** (asserted): no alpha in the game. `check_flicker` runs `check_faces.py` with the body's
  faces.
- A belt at torso height cannot pass between an R6 arm and the torso (flush): the Hip Pack's is round the hips.
- Two plates meeting in a ridge: one runs half a unit past it and the other stops against its back. The left shoulder
  is the right one mirrored (`mirrored`).

### Into the game (2026-12-01, on the user's word)

- **R6 attachments used** (read on a real R6 avatar): `HatAttachment` (Head), `WaistCenterAttachment` (Torso),
  `Left`/`RightShoulderAttachment` (arms), `Left`/`RightFootAttachment` (legs). The body faces -Z with its right arm at
  +X, as an R6 character does: no turn anywhere. `<Model>.json` gives each mesh its piece, R6 part, attachment, size,
  `middle` and `attachment_from_middle`.
- **Upload**: `to_fbx.py` writes one FBX a model, every mesh where it sits on the body (Blender's x, y, z as the game's
  -x, z, y), and a Blender picture with back faces culled, so a face wound the wrong way shows as a hole before upload.
  `build_models.luau` asserts every mesh came in at its place, size and unturned, and writes `equipment_models.rbxm`: a
  Folder a piece and look, one Accessory a mesh, its Handle the uploaded MeshPart with a SurfaceAppearance and its
  attachment. **Upload ONE model first and build it before sending the rest.**
- **Never write a property into a model file by hand.** `ResampleMode` written into the `.rbxm` (under lune 0.10.4)
  survived `rojo build` but broke the live sync: Rojo's plugin cannot set a MeshPart's mesh, so it makes a blank box and
  swaps it for one deserialized from the server, and with that property in the file all 52 MeshParts stayed blank boxes
  textured with the whole atlas ("all the models you uploaded are not correct"). Pixelated is written by lune
  (`build_models.luau`), nowhere else. **Count blank MeshParts after any change to a
  model file** (in a playtest, `MeshId == ""` under `ReplicatedStorage.Models`). To make Rojo build a subtree again,
  write an empty root to the file, wait, then write the real one.
- **Both sides of every face are drawn** (`MeshPart.DoubleSided`, set by `build_models.luau`; the user: "You probably
  need to activate the doublesided option"): cloth is single sheets and open boxes, and with one side culled the inside
  of a sleeve was a hole. `to_fbx.py` draws both sides too (`EQUIPMENT_CULL=1` for the winding check).
- **Seeing it offline**: rur cannot write a MeshPart's MeshId, so a story swaps each Handle for a Part with a
  SpecialMesh on `meshes/<id>` (`fetch_meshes.py`), and `worn_check.luau` dresses a stand-in body for `ror render`: they
  show place and fit, not the look. `tools/ree/EquipmentPieces.luau` runs the game's clone and weld on every piece.
- Parts welded to the torso that hang over the legs (a tabard, a belt) are swung through by the legs, as in Minecraft.
- Ids: `asset_ids.json` (replaced ones in `asset_ids_old.json`).

### The half pixel (2026-12-01, after the first upload; approved in Blockbench, uploaded the same day)

Sent back with pictures on the avatar: the pixel "might be too big for the player model", other games' equipment leaves
the player "more 'free'", and "our armor seems to have bleeding edges" (the edge lines below). Three rounds of review in
Blockbench, each a list of piece names, ended in "Good".

- **Measure a worn piece's pixel against the body and against what else the player carries, before building.** A
  quarter-stud pixel is an eighth of the torso; a gun's is 0.05 to 0.08 studs, a zombie's about 0.12. And on the first
  fit every plate was 1.6 times its size against the body in the pack's own pictures.
- **Everything worn is 0.125 studs a pixel** (the packs' helmets 0.156). One rule for ours and the packs: **what goes
  round a body part is as many more pixels long as the part is; everything else keeps its pixels** (how far a plate
  stands off, a ring's thickness, a crest, a horn), so it is half the size.
- Two plates that do not meet at 90 degrees cannot end flat on each other: both stop at the joint and a bar turned 45
  closes the notch (`visor_keel`). Copy a round aside before changing a generator (`old/`).

### The packs at the half pixel (`packs/fit_fine.py`)

How it fits, in the script's order:

1. **Paint in what the pack hid** (`backed`): a see-through pixel a ray out of it finds hidden takes its face's nearest
   solid pixel (not the helmet, not a flat sheet, which would flicker through itself).
2. **One map for every point** (`stretch`): a point inside a body part's box moves as the part grows (twice across and
   deep, a third taller), one outside keeps its distance; the torso's box is the legs' height too (a cape still reaches
   the ankles).
3. **Grown pieces: every corner goes where the map puts it** (`shaped`), so pieces that met still meet exactly.
4. **Small pieces keep shape and size** (no side over three pixels), joined with their mirror image at the same time.
5. **What the boxes cannot tell is a table by piece number** (`FOLLOWS`, `GROWS`, `HANGS`, `LOWERED`, `CLOSED`).
6. **Pictures get their lines by repeating lines** (`repeats`), outline changes where the map takes them, served from
   both ends so mirrored pictures stay mirrored.
7. **The helmet is scaled whole** (a visor turned 45 cannot be stretched).
8. **Faces in one plane are separated**, every overlapping pair, same colours or not, facing the same way or each
   other.

**The checks** (one line a model): `broken` pairs that met and no longer meet (0 between grown pieces); pairs in one
plane left (0); `holes` (nothing on the torso or legs); `in_the_head` (0 pieces more than 1 up the head); `bare_edges`
(a list to look at); `export_obj.py`'s sides with another colour beside them (0).

**Before showing a fit**: all six checks, then render it beside the RAW pack on a Minecraft-shaped body, front and back,
close on every emblem, buckle, toe cap, ring corner and trim, and **the neck from the front, the side and above with the
helmet off** (the hat hides it in every whole-body picture, and it is where R6 is narrower than what the pack was drawn
round). The user compares piece by piece and answers with names (`torso_19`, `left_arm_14`).

**What each round got wrong**: pieces moved by their own arithmetic opened gaps at ring corners (one map for every
corner); boxes rounded to whole pixels showed skin between bands (geometry is exact, only pictures are whole); small
things joined one side at a time went off the middle; every automatic "this end follows that stone" rule dragged some
slab after a stud (a table); painting hidden pixels on flat sheets made new flicker. Two found in the game:

- **The pack's head hides what R6's does not** ("there is a plane that goes through the player head"): Minecraft's head
  is as wide as the shoulders, so a slab across the neck came out as a shelf round R6's narrower head. `LOWERED` brings
  it down whole until its top is `LIFT` (0.25) over the torso's top. Look at the neck with the helmet off, and at every
  body part's ends.
- **A face painted in beside one left open is a sheet of paper** ("visible from the top but not from the side"): after
  `backed` paints a face, look at the faces of the same box that meet it (`CLOSED`).

### Edge lines

- **The edge lines were the texture's neighbours**: the export drew each rectangle straight off the texture with UVs on
  the pixel lines, beside the empty picture's black or another face. `islands` lays the texture out again: each
  rectangle with `GUTTER` (2) pixels of its own edge colour round it, UVs `UV_INSET` (0.02 px) short of the edge, and
  `bleeds` asserts no side has another colour beside it (the guns' rule, section 18). Every UV changes: a new upload of
  every model.
- `export_obj.py` takes slanted meshes: a face laid across its four corners as they are (`face_quads`).

### The half-pixel upload (2026-12-01)

The order for any change of a worn mesh:

1. Run the generators with no colourway argument (a run for one leaves `attach.json` listing only that one); read the
   counts.
2. Move the model's entry from `asset_ids.json` to `asset_ids_old.json` (`upload.py` skips a model that is in the json),
   delete the stale `upload.rbxm`, `upload_stripped.rbxm`, `color_decal.rbxm` from its export folder, and keep the old
   export folder aside.
3. `export_obj.py <its .bbmodel>` (every line must end `-> 0`; with no path it exports every model: compare the others
   with `meshes/<image id>.png`, which must be the same bytes), `to_fbx.py -- <its folders>`, look at each
   `preview_front.png` / `preview_back.png`.
4. `upload.py <Model ...>` (permanent). `build.sh` writes `equipment_models.rbxm`, and Rojo must see an empty file
   first: keep the built file aside, write an empty `Equipment` folder to the path with lune, wait ten seconds, copy it
   back. `fetch_meshes.py` for the offline renderers.
5. `tools/ree/EquipmentPieces.luau` on the built file (every piece Pixelated once cloned), `tools/uimatt/sweep.py`.
6. In Studio: no MeshPart under `ReplicatedStorage.Models.Equipment` with an empty `MeshId`, every one DoubleSided, the
   Handles at the new sizes. Both places hold the models only once saved and published.

### Working in the user's Blockbench

- Open a generated file as a tab: `loadModelFile({ path, content, name })` through `risky_eval`, the file read inside
  Blockbench (`require('fs').readFileSync(path, 'utf-8')`). To reload one, read `ModelProject.all` first and close a tab
  only when its `saved` is true (`await tab.close(true)` in an async eval). An unsaved tab is the user's: leave it, say
  so.
- **`loadModelFile` on a path already open switches to that tab instead of loading**, and whatever is then done to
  `Project` lands on the user's tab (their unsaved tab was renamed and its path cleared). Check
  `ModelProject.all.length` grew before touching `Project`. To show a build beside an unsaved tab, load its JSON with
  another `name` and a path not on disk, then clear `Project.save_path`.
- Look through an offscreen view (section 18), never the user's viewport. The Blockbench MCP drops out and comes back
  within a session, and a scratch folder can vanish: keep check and study tools in the repo.
- A fitted piece's name is its group and its number in the pack's order (`torso_16`, `left_03`): the user names pieces
  that way, and the tables take the number.
- A Blockbench tab of a generated file can be saved over it (a visor shut again from an older round): compare against
  the pieces' own files.
- A pack archive is untrusted: unpack it in its own folder and read it with `python3 -I`.

## 23. A launcher of ours in the pack's kit, with a mesh in it (the Rocket Launcher, 2026-12-01)

The tier 4 Rare, an RPG-7 built by a generator in the BlockyGunz kit (`Assets/models/GunSources/RocketLauncher/`), in
the game since 2026-12-01; its shot and effects are VFX.md section 47. What five rounds of feedback in one day added:
how blocky "the pack's style" really is, the first mesh in one of our guns, and placing grips with the game's own hold
code before the model exists in the game.

```sh
cd Assets/models/GunSources/RocketLauncher
python3 make_rocketlauncher.py preview   # RocketLauncher.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh [length in studs]          # preview/hold_third.png, hold_first.png: the game's hold code on a stand-in
# into the user's open Blockbench: close the tab if it is saved, then loadModelFile({path, content, name})
cd ../BlockyPack && python3 bake.py Rocket_Launcher && blender -b --factory-startup --python export.py -- RocketLauncher \
  && python3 upload.py RocketLauncher && ./build.sh RocketLauncher      # Assets/models/Guns/Rare/RocketLauncher.rbxm
```

### What it is

- An RPG-7, its parts read off the gold pack's own (`GunsPackVol1Gold/models/gold_rpg_7`) and a photo. **19 cubes and
  1 mesh.**
- **Nothing round is modelled**: the tube one 2 x 2 box, a rim, band or bell a wider box, the warhead one box. The paint
  makes them round (`side_rows`, `top_rows`): lightest along the top, bands of darker tones down the sides with a row of
  teeth where two meet (the pack's barrel paint, stretched to any height), one dark tone under. An END face gets the
  bands without teeth (the teeth are not the same left to right).
- **The nose is a pyramid, a Blockbench mesh** (`pyramid`: five vertices, four triangles, its base open on the head's
  front face, which is left out), each triangle its own rectangle in the texture drawn point-left like every side face,
  so the head's bands run on down the nose.
- **Colours are the real one's in the pack's tones**: black steel tube, the AK's wood on the shield and fore grip, the
  lighter steel on muzzle, bands and exhaust; the warhead olive drab (`OLIVE`): the pack's own mint green read as a toy
  on a part this big.
- **Our mark**: the minigun's skull (`make_minigun.SKULL`) in stencil white each side of the warhead, olive all round
  it, a yellow band behind.

### What the user sent back, round by round

1. **"You had an actual rocket launcher on the weapons files to study."** Asked for "the most satisfying and juicier it
   can be", I invented mechanisms (a launch cup the rocket dropped back into, a pump grip, a scope, chevrons). **A
   request for juice is not a licence to invent mechanisms or swap real parts for fancier ones.** When the packs hold a
   model of the thing, render it and build from it and a photo.
2. **The rocket "looks goofy, like a christmas hat"** (a red stepped cone, a cream band, a brass tip): watch what a
   colour set reads as.
3. **"I don't like that it has an actual scope"**: plain iron sights.
4. **"Add to it a little sprite of something, like the skull that has the minigun"**: our guns carry our mark.
5. **"You're going too much for the voxel look but our models are not that voxel"**: every round part as a stepped
   octagon and a cone a pixel a step made 70 boxes. The minigun's octagons were accepted for its barrel cluster; they
   are not the house way to make something round. **Few big boxes and paint; count the boxes against the pack (8 to 22
   a model) before showing.**
6. **"You know that blockbench have other things rather than just cubes, right? you can use a pyramid for the tip of
   the rocket."** **A taper or a point is a mesh.**
7. **"The handles are maybe too together, check how you will put them in the viewmodel"**: the next part.

A reference picture the user sends may not be from the downloaded packs: search them by name first
(`find ~/Downloads/models -iname`), render the nearest, and say so.

### The grips: placed by the game's hold code, before any upload

The real RPG-7's second grip is close behind the trigger's: 2.5 units apart, half a stud at this length, and **an R6
hand is a block a stud wide**. `hold/check.sh` shows it without baking or uploading:

- `hold/standin.py` writes the generator's boxes, the two hands and the barrel as the data's shares; `hold/standin.luau`
  makes them a Model of plain coloured Parts with what `buildGunTool` reads (an unseen `Frame` carrying `Muzzle`); the
  script mounts a temp copy of `src/Global/Data` with a gun record added (`Hold`, `Hands`, `Barrel`, `Length`), so the
  real `tools/ree/BodyPose.luau` and `Viewmodel.luau` hold it. ror draws plain Parts, so no mesh is needed.
- It prints each hand's distance from its grip (about 0.32 is ON it: the hold's inset and drop) and how far each arm
  slid out of its shoulder (0.50 is the limit), and renders the body from four sides and one first-person frame.
- Results at Length 6: the real spacing made the two arms one lump; 6.5 behind put the left arm at its limit with the
  arms crossed; 4.5-5.5 ahead the hands touched; **6.5 ahead (1.3 studs)** landed both with a clear gap. So the wooden
  grip is a FORE grip and the trigger group sits just ahead of the shield. **A grip behind the right hand cannot work
  with the Launcher hold** (the right hand is a stud in front of the chest, `Tune.HOLDS.Launcher.Grip`; behind it is the
  shoulder). Run `hold/check.sh` again after moving a grip.

### Generator facts this cost

- **A posed copy must keep every part**: the texture is packed from the list of faces, so a frame written without the
  rocket's cubes packed differently and drew the old picture on the wrong faces. A part not drawn is parked far out of
  the picture (`rocket_parts(500)`).
- `pack_faces` and `write_model` take meshes beside cubes. `check_coplanar` and `check_sides` see cubes only: a mesh is
  checked by eye. `check_marks` asserts faces along the barrel are the same left to right and the skull the same both
  sides and clear of the edges. `bbrender.py` draws mesh elements.
- **A mesh face's corners must stay inside its own picture in the texture**: one a hair past it draws the air beside,
  a dark crack along that edge (section 31 has the check).

### Blockbench facts this cost (5.0.5, through the MCP)

- **A mesh element in a `.bbmodel`**: `type: "mesh"`, `origin`, `rotation`, `vertices` (a name each, offsets from the
  origin), `faces` (a name each: `vertices` in winding order, `uv` a pair per vertex in the texture's UV units,
  `texture`). The Generic format loads it; `Mesh.all` holds it. (A mesh is turned about Z first, a cube about X first:
  section 59.)
- **A generator can write the model's animation** (keys on a group, a part hidden by scaling to 0.001). **An animated X
  runs against the model's**: a key of +4.5 moved a group toward -X. Check a clip by reading a group's `mesh.position`
  after `Timeline.setTime(t); Animator.preview()` in Animate mode (`Modes.options.animate.select()`), then back to Edit.
- Keys changed in place did not change what the preview played: close the tab and load the file again. Compare what
  Blockbench holds with the file after loading (`Codecs.project.compile()`), meshes included.
- `delete_offscreen_view` answers "onContextMenu is not defined" and the view is gone all the same (`list_views`).

### Into the game (2026-12-01, on the user's word)

- **`bake.py` reads a Blockbench mesh** (a piece's `meshes` in `guns.py`): each face baked as its own triangles with its
  own UVs (a face of four split in two), not cut into texel rectangles as a cube's face is.
- **The `guns.py` entry** takes the generator's constants (`MUZZLE`, `EXHAUST` as its port, `ROCKET_CUBES`,
  `ROCKET_MESHES`, `ROCKET_SLIDE`, `HOT_CUBES`) and its hands the way `hold/standin.py` places them (`launcher_hand`),
  so the bake prints the stand-in's numbers to the thousandth. A `slide` under 0 is AHEAD of the seat.
- **The `Rocket` piece is spent, not moved back** (`gunAction.MOTIONS.Rocket`, `IsSpent`): hidden from the shot until
  its Hold is over (`Transparency` on the Tool's part and first person's copy, written only on change), then the next
  appears at the far end and coasts home. What flies is the same mesh (gunFx's `BulletPiece`).
- Checked in ree (`guns.sh`, `bodyposeall.sh`, the back fit) and the shot in ror. Not seen in Studio.

## 24. A drum launcher of ours in the pack's kit (the Grenade Launcher, 2026-12-01)

The tier 3 Rare, a six-shot drum launcher (`GunSources/GrenadeLauncher/make_grenadelauncher.py`, its header says what it
is). Section 23 is the method; its lob and effects are VFX.md section 48. Into the game as section 23 (`hold/check.sh
4.4` first; `bake.py Grenade_Launcher`, then `GrenadeLauncher` through export, upload and build).

- **A mesh piece that turns needs no change in the bake**: its one piece, `Cylinder`, is the drum mesh alone
  (`cubes=[]`, `meshes=DRUM_MESHES`), turning `DRUM_TURN` (60) about x through `DRUM_PIVOT`; a piece's Pivot and Peak
  are written from its turn whatever it is made of. `PORT` None: the cases stay in the drum.
- **The turn's sign**: a cube's or mesh's own rotation and `guns.py`'s turn are both counter-clockwise seen from +X;
  only the generator's Blockbench clip runs the other way (`TURN_SIGN`). The drum is the same after each sixth, so the
  stepped Cylinder snaps home unseen.
- **Length 4.4**: 0.2 studs a unit, among the long guns (0.195 to 0.207).
- **A hand that reads as a miss may not be**: `hold/check.sh` reads the left hand 0.49 off its grip with the Rifle hold,
  because that hold drops the left hand 0.45 under its grip (`Tune.HOLDS`), the Launcher 0.25. Both land. It uses the
  Rifle hold, as a stocked launcher is held.
- Checked in ree (`guns.sh`, `bodyposeall.sh`, the back fit) and the export's renders; untextured in ree and ror (the
  group's images are private). Not seen in Studio.

## 25. A magazine shotgun of ours in the pack's kit (the Auto Shotgun, 2026-12-01)

The tier 2 Rare, a Saiga / Vepr-12 pattern (`GunSources/AutoShotgun/make_autoshotgun.py`: a ported brake, a fat barrel,
a vented handguard, a rail with iron sights, a box magazine with a window on its shells, olive furniture, the skull).
Section 23 is the method; its effects are VFX.md section 49. Into the game as section 23 (`hold/check.sh 4.3`;
`bake.py Auto_Shotgun`, then `AutoShotgun`).

- **Its one piece, `Bolt`**: the generator's own two handles (`BOLT_CUBES`, one each side, so first person sees one)
  thrown back `BOLT_SLIDE` (2 units, the track painted on the receiver), gunAction's snapped Bolt. `MUZZLE` on the
  brake's face, `PORT` over the magazine on the shooter's right.
- **Its hands come from `shotgun_hands`**, placed as `hold/standin.py` does (the right on the grip's middle, the left
  under the handguard's rail at `LEFT_X`). Length 4.3 (0.19 studs a unit), the Rifle hold.
- Checked in ree and the export's renders; a Lobby playtest built its Tool (both MeshParts, the `Bolt` Weld, `Muzzle`
  and `Port` on the Handle). Not fired in a match.

## 26. A melee weapon of ours in the pack's kit (the Spatula, 2026-12-02)

The tier 1 Mythic gold grill turner (`GunSources/Spatula/make_spatula.py`, its docstring has the shape and the paint),
reviewed in the user's Blockbench. Only the default look went in (the all-gold variant was not uploaded, the user's
word). `bake.py Spatula` reads `Spatula.bbmodel` as saved in Blockbench; `python3 tools/ree/gunmeshes.py <MeshId>`
fetches the mesh for ror and ree.

- **Its mask is its polish, not heat**: `guns.py`'s `shine` (`SHINE_PARTS`, `SHINE_TONES`) makes the blade glow by its
  painted tone (the glint 1, the lightest gold 0.8, then 0.5, 0.25); the skull, shank, wood and collars not at all
  (`paint_mesh_shine` masks mesh faces too). The `shine` `tint` (warm gold) is written as `EmissiveTint` in place of the
  guns' red. The game lights it (`SpatulaController`: a breath at rest, a flash each strike, climbing with the charge).
- **Nothing moves and nothing heats**: no pieces, `hot` empty, `muzzle` the blade's tip, `port` none.
- **`Hold = "Melee"`**: `buildGunTool` names its tip `Tip`, not `Muzzle`, so the gun holds leave it alone;
  `SpatulaController` poses it (third person: the right arm reached for the palm after the Animator, the Handle placed
  through `RightGrip`; first person: `ViewmodelController.Posers`). Both hands' data points are the handle's middle.
- **Length 3.8** (0.2 studs a unit).
- **The charge meter is in the model file** ("the player has no indicator in the model of how much charged is the big
  attack"): `guns.py` `cells` (three cells, a hair short each way so no face shares a plane) go into `bake.json`, and
  `build_rbxm.luau` builds them as Neon Parts `Charge1`-`Charge3`, unseen at rest, welded like any part so every copy
  carries them. A change to them is a rebuild, no upload.
- Its swing judged in ror on a stand-in of the generator's boxes (no Pixelated texture in ror); the back fit lies
  diagonal with the blade over the right shoulder. Not built in a playtest.

## 27. A thrown weapon of ours in the pack's kit (the Poison Flask, 2026-12-02)

A round-bellied flask thrown by hand (`GunSources/PoisonFlask/make_poisonflask.py`), now the Witch's tier 1 Mythic
**Potion Flask** (data `PoisonFlask.luau`, model `Guns/Mythic/PoisonFlask.rbxm`). Its throw and puddle are VFX.md
section 53.

- **Its mask is the potion alight**, not heat: the generator's `shine` with a `SHINE_TINT` written as `EmissiveTint`.
  `FlaskController` lights it (a slow breath, a flare as each new flask comes up from the hip).
- **Nothing moves and nothing heats**; `muzzle` is the stopper's top.
- **`Hold = "Throw"`**: its tip is `Tip`, as the Spatula's; `FlaskController` poses it on `flaskMotion` (third person
  through `RightGrip`; first person `ViewmodelController.Posers.Throw`). Both hands' points are the belly's middle.
- **Length 2 studs** (0.2 studs a unit).
- **The flask in flight is the held one's own mesh**, copied at the release (`flaskFx.Throw`): no second model.
- **The tag sits left of the middle** (re-uploaded 2026-12-03: on the right it was under first person's arm).
- Open: with the trigger held 8 s a probe saw `FiredAt` move 14 times where its interval allows 11 (not explained). Not
  played by hand, not seen in Studio.

### Five potions, one mesh (the Potion Flask, 2026-12-09)

Each throw is one of five potions and the flask in the hand shows which. The generator paints five pictures on the one
layout (`POTIONS`: a ramp, a symbol and a glow tint each; `PoisonFlask_<potion>_texture.png` beside the poison's own
`PoisonFlask_texture.png`, unchanged):

- **The liquid is the potion's own six-tone ramp on the same tones' places as the poison's**, so the poison's one
  emissive mask lights every picture (checked: all 2,024 lit pixels map tone for tone).
- **The symbol** is stamped on the tag and pressed into the wax top (first person looks down on it): skull (poison),
  snowflake (frost), flame (fire), a steep bolt (shock: at 45 degrees it read lying down on the tilted tag), an almond
  eye round its pupil (curse: as rings it read as a target, with lashes as a bug). Each fits the skull's 9-wide grid;
  `check_marks` reads each back off both faces. Wax, glass, rope and cork stay the same on all five.
- **Shipped as twins of the Body** (BlockyPack's `variants`, `variant_pieces`, `variant_tints`): `BodyFrost`,
  `BodyFire`, ... beside `Body`, the same mesh with its own colour map and glow tint and the shared mask,
  `Transparency = 1`; `FlaskController` shows one at a time.
- **The mix is its look at rest** (so the weapons screen shows it multicoloured): a sixth picture
  (`PoisonFlask_mix_texture.png`), the liquid in five wavy bands (Fire, Shock, Poison, Frost, Curse, top to bottom),
  each pixel the poison's own tone in its band's ramp so the one mask still fits; a five-pointed star on tag and wax; a
  near-white glow so each band glows its own colour. `shown_variant="mix"` makes `build_rbxm` show `BodyMix` and hide
  `Body`.
- Symbols are judged at the size the game draws them (`PoisonFlask/preview/potions_small.png`) and from above, as
  first person sees the wax. Open: not seen in Studio or ror yet, judged from `bbrender` sheets only.

```sh
cd Assets/models/GunSources/PoisonFlask && python3 make_poisonflask.py preview
cd ../BlockyPack && python3 bake.py PoisonFlask && python3 upload.py PoisonFlask && ./build.sh PoisonFlask
```

## 28. A staff of ours in the pack's kit (the Lightning Staff)

Tier 3 Legendary, the SamusDev `awakened_mage_runestaff` the user picked, remade by
`GunSources/LightningStaff/make_lightningstaff.py` (docstring: shape and paint; older versions in `versions/`). Bolts:
VFX.md 54. In the game since 2026-12-02. Every gun of ours goes through the same chain, from `GunSources/BlockyPack`:
`bake.py <Gun>`, `blender -b --factory-startup --python export.py -- <Gun>`, `upload.py <Gun>`, `build.sh <Gun>`, then
`tools/ree/gunmeshes.py <mesh ids>` from the repo root so ror and ree have the meshes. Uploaded ids of every gun are in
`BlockyPack/asset_ids.json`. Run `hold/check.sh <length>` (the hold on a stand-in) before the bake.

- **Its mask is the crystals' glow** (`shine`: `SHINE_PARTS`, `SHINE_TONES` by how pale each is painted, `SHINE_TINT`);
  nothing else glows. The heat every gun has (`gunSpin`) raises it as it casts.
- **The middle crystal is its `Spin` piece** (`SPIN_MESHES`, `turn` 0 about x through `SPIN_PIVOT`; `gunSpin` turns a
  `Spin` about its own X, so it must be square about the staff's line). The four round it stay still: they would pass
  through the frames.
- **Held upright like a staff, not like a gun** (the user: "Is strange how the player helds the staff, like a gun
  instead of an actual staff"). Hold "Staff", posed by `StaffController` / `staffMotion` (Animations.md 23, Viewmodel.md
  12), its tip a `Tip` where bolts leave. Length 5.6 (0.187 studs a unit), palm over the lower collar (`GRIP_AT`), head
  4 studs above it. The Rifle hold was the first round and was sent back.
- **The thunder strike's charge is on the model**: `charge_cells`, five nested cubes in the head (`CHARGE_SIZES` 1.0 to
  3.4 units, `CHARGE_COLOR` violet), built as Neon Parts `Charge1..5` by `build_rbxm.luau` (`cells` in `guns.py`,
  `cell_color` written by `bake.py` as `CellColor`). StaffController lights one more a cast. Changing cells is a rebuild
  (`bake.py`, `build.sh`), no upload.
- `tools/ree/guns.sh` and `bodyposeall.sh` read a `Muzzle`, so they do not run a self-posing hold: it is seen through
  the real `staffMotion` in the kit's preview (`Assets/effects/lightning/preview/`). Not seen in Studio.

## 29. A shoulder cannon of ours in the pack's kit, into the game (the Laser Cannon)

Tier 4 Legendary, `GunSources/LaserCannon/make_lasercannon.py` (docstring: the design and its five rounds; a special
weapon gets its own silhouette and carry). Beam: VFX.md 55.

- **Its mesh faces are wound in the file** (`guns.py` `keep_winding`, `bake.py` `mesh_triangles`): the bake winds a
  mesh's faces away from the mesh's middle, which turns the walls of a cut hole (the head's windows, vents, the end
  plate's well) inside out. Before trusting a file's winding, check it agrees with the middle's rule on every mesh with
  no hole.
- **A hook's middle is outside it**: the claws' `finger` faces were wound away from the whole claw's middle and faced
  in, invisible in the game (found by `check_winding.py`). Each face is wound away from the middle of the convex piece
  it bounds (`CLAW_PARTS`: arm, elbow, finger).
- **Two pieces turn about the barrel's line, each its own way** (`Spin` and `Crystal` in `GunsCore.PIECES`): head and
  claws spin with the beam; the crystal is never still while held (`gunSpin`'s `Hold`, the generator's `crystal_pose`),
  turning against the head when it is driven. First person draws it through `gunSpin.CrystalPose`.
- **Its own hold, "Cannon"** (`TGunHold`): third person the generator's measured line (`Tune.HOLDS.Cannon`), keeping the
  fat pack out of the head where the Launcher hold put it half a stud inside. First person the Launcher's numbers left
  the pack beside the eye over half the screen: the Cannon hold carries it at 0.65, further out and lower, so the pack
  fills only the bottom right corner (`tools/ree/guns.sh "Laser Cannon"`).
- Data: `Hands` on the grip under the pack's front and under the first rib, Length 4.4, `IsPixelArt`. Back fit 0.00
  degrees. Seen in renders and ree / ror untextured; not seen in Studio, not played.

## 30. A thrown fireball of ours in the pack's kit (the Fireball)

Tier 1 Epic: a ball of fire held over the open palm and pushed out, `GunSources/Fireball/make_fireball.py` (the
reference pack's own fireballs: a cut cube heart, a hooked main flame, four licks, embers). In the game.

- **Its mask is all of it alight**, not heat (`SHINE_PARTS` ball, flames, embers; white-hot heart brightest, deep red
  0.12; `SHINE_TINT` (255, 176, 70)); the skull brand and ember red stay dark.
- **The flames and embers are its `Spin` piece** (`turn` 0 about x through the ball's middle): `FireballController`
  twirls it every held frame, whipped up by each push, the ball still.
- **The palm is outside its box**: `GRIP` is half a unit under the ball, so `Hands` is a little under 0 along the length
  (-0.038). Right, not a bake error.
- **A model whose `Muzzle` is not at its front end needs `IsFlipped`.** `muzzle` is the ball's middle (the whole thing
  leaves), 0.725 studs behind the box's middle, and `GunsCore.FindAxes` takes the front as the side of the box's middle
  the `Muzzle` is on: the ball hung upside down under the palm. Check `(Muzzle - box middle)` against the way the bake
  took as front for any thrown or cast thing.
- Length 2.65 studs (0.2 studs a unit, the rifles' and the flask's pixel). `Hold = "Cast"`: `buildGunTool` names the
  `Muzzle` a `Tip`, `FireballController` poses it on `fireballMotion` (Viewmodel.md 13).
- `Spin` went up a second time with `keep_winding` (section 21): a lick's middle lies outside its curl.
- Checked in ror through the real `fireballMotion` and `fireballFx` (`Assets/effects/fireball/preview/`, VFX.md 56). No
  back fit measured: on the back it is fitted by its parts' boxes. Not seen in Studio.

## 31. A hollow cup of ours in the pack's kit (the Dice Cup)

Tier 2 Mythic: a casino dice cup with two dice, `GunSources/DiceCup/make_dicecup.py preview` (Blockbench file, checks,
`preview/*.png`), reviewed in the user's Blockbench. In the game; its throw is VFX.md 58. This is what a round, HOLLOW
thing made of meshes added.

### What it is

- No pack holds one, so its parts are the real thing's (the user's nine pictures). Its gold (rim, foot, thread, seals)
  is what makes it Mythic. 198 triangles, 2.3 studs (0.185 a unit).
- **A wide round thing is square with its four corners cut.** Plain square read as a planter or a waste bin in every
  three-quarter view. Not a stepped octagon of boxes (section 23), not a regular octagon: sides stay wide (25 pixels at
  the mouth), corners narrow (6).
- **It is really hollow**: eight slanted faces outside, eight in, a felt floor 5 units down. A mouth painted on a lid is
  the "only added as textures" the Laser Cannon's rounds rejected.
- **What the weapon throws is in its outline**: one die lies on the felt, the other leans and stands out over the rim,
  so the weapons screen and third person see them from the side.
- **A thing that tumbles is painted the same on every face** (edge lit all round, no light from above): paint lit from
  one side turns with it (section 18). Opposite die faces add to seven.
- Our skull three times: each seal, and sewn in gold into the felt floor, seen once the dice are out.

### What the user sent back (one round)

1. **When a mark does not centre, the spare row goes ABOVE it** ("Lower one pixel the skull to its bottom part"): the
   horns need the air, the teeth can sit near the edge.
2. **Cracks along the cut corners** ("not really connecting"): see below. Also, every band of paint runs on round a
   corner in the same tone; corners painted lighter or darker read as slices of their own. The engine's shading tells a
   corner from a side.
3. **A mark on a floor or lid points somewhere too**: turn it a quarter off the marks on the sides, toward a side that
   carries none.

### A mesh face stays inside its picture (the cracks)

- A cut corner is not a whole number of pixels wide (7.07, 4.24), but its picture is (7, 4). Laid out at true width, its
  corners sat 0.04 to 0.12 pixel past the picture, in the packer's clear gutter, and drew a dark line in Blockbench, too
  thin to see in a whole-model picture.
- **Fit the face to its picture**: scale its width so the wider end is exactly the picture's width (`band`).
- **`check_meshes` fails the build** when a mesh face's corner is outside its own picture, a face is not flat or its
  corners are out of order, or its picture is stretched more than a tenth. Take it to every generator with mesh faces of
  odd sizes.
- **Look at every join up close before showing** (an offscreen view a few units away).

### Generator facts this added

- **A mesh face's picture is drawn STANDING** (row 0 toward the mouth, left to right from outside), and a painter is
  `fn(rows down, pixels in from the left edge, width there)` (`tapered`): a narrowing side repeats its edge pixel into
  the rest of its picture so nothing bleeds in at a distance.
- `ring` (eight corners at a height), `band` (the eight faces between two rings), `cap` (closes a ring) build the wall,
  rim and foot.
- **A Blockbench face has four corners at most**: an eight-sided end is three faces sharing ONE picture. A flat face of
  one tone shares a tiny picture (4 x 4).
- **Every half-width is a whole number of pixels and a half**, so every side is odd and a mark sits on a middle pixel.
- **Every face is wound in the file** (`face(..., toward, ...)`, `KEEP_WINDING` in `guns.py`): the inside faces the
  mesh's own middle, which the bake's rule would turn inside out.
- **`check_dice`** fails a die under the felt, through the wall or rim, or crossing the other die (separating axes). The
  poses were found by a small search over it: three hand guesses failed it.

### Blockbench facts this added (5.0.5, through the MCP)

- **Several sessions share one Blockbench**: select your tab by name, do all the work, put the active tab back; never
  save, close or look through another's (Textures.md 6).
- **`capture_screenshot` takes `project`**: an offscreen view draws a named tab without selecting it. `set_camera_angle`
  still answers with the ACTIVE tab's picture: ignore it and capture.
- **A texture is not loaded when `loadModelFile` returns** (its canvas read empty in the same call): compare it with the
  file in a second call.
- `face.getNormal(true)` and `face.getCenter()` tell what Blockbench thinks a face's front is.
- Reload a mesh model by closing its tab (`await Project.close(true)`, only when `saved`) and `loadModelFile`, then
  compare mesh and face counts or part by part with the file (section 23), then select the tab the user was on.
- The packs are read from their copies under `Assets/models/GunSources/`.

### Into the game (2026-12-03)

- `guns.py` takes `KEEP_WINDING`, the gold's `shine` (rim, foot, seals; leather, felt and dice dark) and a piece a die
  (`DIE_CUBES`, `turn` 0 about its middle): `Die1` / `Die2` are in `GunsCore.PIECES`, each on its own Weld;
  `DiceController` rattles them and hides them while thrown, first person's copy following (Viewmodel.md 16).
- `muzzle` is the mouth's middle, in front of the box's middle: no `IsFlipped`. `Hold = "Cup"`, its `Tip` at the mouth.
- **A die's faces are turned inside its mesh**: the bake writes each die as an axis-aligned MeshPart with the turned
  cube in its vertices. `diceFx`'s `CUBES` and `FACES` hold each die's axes in part space and the value on each, worked
  out from the generator's `DICE` turns (Blockbench turns about X, then Y, then Z: `make_multipistol.turned`) and
  `DIE_FACES`. Change either and work them out again, or a die lands on the wrong number.
- A die's side is read off its part: `Size.X / (|east.X| + |up.X| + |south.X|)` (`diceFx.sideOf`).

#### Checked, and not

- Held, shaken, slammed and thrown in ror through the real `diceMotion`, `diceFx`, `DiceCore`
  (`Assets/effects/dice/preview/`): every die lands on the rolled face. Not seen in Studio; no back fit measured.

## 32. A boombox of ours in the pack's kit, its speakers eight-sided meshes (the Boombox)

Tier 2 Legendary: a cassette boombox carried on the shoulder, `GunSources/Boombox/make_boombox.py preview` (docstring:
shape, paint, carry; `hold/check.sh` the stand-in carry). In the game. This is what round parts seen FACE ON added.

### What it is

- Off the user's four pictures: a classic cassette boombox with one part of a party speaker, a bass radiator on each
  END, each carrying our skull. About 800 triangles, 4.2 studs (0.2 a unit). Woofers on the face away from the head.
- **Colours**: violet-tinged charcoal, cool light steel, and one accent, the lights. A ring of lamps round each speaker
  goes once round the colour wheel; dial cream; meter green, yellow, red. Sound has no element colour (VFX.md 46), so
  its mark is a party's lights. `SHINE_TINT` white, so each lamp glows its own painted colour.
- **Silver cones with a DARK dust cap** read as a speaker across a room; a pale cap on a pale cone did not.
- **What has depth is modelled, nothing cut INTO the case**: rings stand off the case, cones sit inside and are dished,
  knobs and keys are proud boxes.
- Odd pixel counts on the case and every speaker outline, so the skull and rings sit on whole pixels (section 18).
- **The drop's charge** (`charge_cells`, a display bar and a meter cell a beat) is on the deck's half toward the head,
  the half first person sees.
- **A piece that springs back never goes into what it sits on**: the cone's ring-back went behind the case's face and
  showed a dark ring. `punch` is held at 0 or more.

### What the user sent back (one round, both found zoomed in on a named part)

1. **"The antenna is not actually connecting to antenna_socket."** A tipped rod lifts an edge of its end off its socket.
   Sink the end of any tipped or swung part deeper than the swing lifts it (`ANTENNA_SUNK` 0.5, turning about the
   socket's top), and work the corners out through the whole swing.
2. **"On the diagonals you forgot to add pixels to cover the invisible spaces"**: next part.

### A face seen face on gets its own picture (the diagonals)

**How pixels are laid is section 135 now**: faces that meet share one grid. What stays true here: every pixel a face touches is painted, and none is left clear.

Each ring and cone was first ONE picture of the speaker, its faces mapped in by their corners. Along every cut corner:

- **A 45 degree edge runs through pixels corner to corner**: a pixel whose middle is exactly on the outline was left
  clear and half of it showed through as a triangle.
- **A crease between two faces cuts pixels too**: each cut pixel was the neighbour's colour on half of it, dark teeth
  that look like holes. A pixel has one colour; two faces meeting at a slant cannot share it.

The fix (`picture`, `painted`, `band`):

- **Every face seen from outside has its own picture**, the whole pixels round its corners, EVERY pixel painted in that
  face's colours, asked of the pixel's middle (`colour(across, up)`).
- A cone's or a cap's groove met its neighbour's in teeth here, so these faces were made one flat tone. **Not a rule: rows counted by the model's corners meet all
  round** (section 135's table).
- **A one-pixel line along a cut corner is pixels touching at their corners**: lit all the way it reads as separate
  lamps. The pixel at each end of a side's row is dark (two lamp colours in one cut pixel read as a fault).
- **`check_covered` fails the build** when any pixel a mesh face lies on is clear. With `check_meshes` (section 31) a
  mesh texture is checked from both sides: take both to every generator with mesh faces.

### The carry (`hold/check.sh`, the Laser Cannon's stand-in method, section 29 and Viewmodel.md section 14)

- The user: "the player will held it in it's shoulder, mostly like the laser cannon". An end toward the aim, woofers
  looking out to the side; a camera behind sees the rear radiator and the deck, so both move and light.
- The woofers look toward -z (front -x, holder's right -z, head on its +z side). What the check found: Viewmodel.md 14.

### Into the game (2026-12-03)

- **Four pieces its own code moves, none gunAction's**: `Cones`, `BassFront`, `BassBack`, `Antenna` in
  `GunsCore.PIECES`. The bake can only slide a piece along x or turn it, so each is baked as a `turn` of 0 about its own
  middle and `BoomboxController` moves the Weld itself (slides along the model's -z, -x, +x; the antenna turns about its
  socket's top, 9 degrees). In first person the copy follows the Welds (ViewmodelController leaves a posed tool's pieces
  other than Spin and Crystal on their mirror).
- Each cell carries its own colour (`bake.py` writes `Color`, `build_rbxm.luau` lights it).
- `Body` and `Cones` went up a second time with `keep_winding` (a ring's middle is in its hole): both cones were gone in
  Studio.
- Seen in ror (VFX.md 57) and a Lobby playtest by probe. Back fit not measured.

## 33. A guitar of ours in the pack's kit, into the game (the Electric Guitar)

Tier 3 Mythic: a black metal guitar slung across the body, `GunSources/ElectricGuitar/make_electricguitar.py` in two
shapes: **the star** (the user's pick, in the game) and the warlock (kept, unbaked).

- **A change to the paint alone**: run the generator and `bake.py`, check only `color.png` and `bake.json` changed (the
  mesh jsons byte for byte the same), `upload.py <Gun> --maps` (uploads both maps), `build.sh`, then read the built
  file's `SurfaceAppearance` ids back with lune. Cells alone (places, colours) need no upload: `bake.py` and `build.sh`.
- **The Handle is not the model's middle**: `buildGunTool` puts a 0.2 stud Handle near the hands; the box's middle is
  the tool's `Frame`. An effect laid out in generator units is placed off the `Frame` in the Handle's space, read once
  per tool (`GuitarController`'s `Middle`); laid off the Handle, it sat beside the guitar.
- **`Strings`** (the generator's `strings` plane) is a piece, `turn` 0, that `GuitarController` slides across itself
  (Handle +Y) as it shivers after a strum. The bake cuts out the see-through texels, so each string is its own strip.
- **The pyro's charge** is `cells`: 21 sharktooth inlays as boxes of light (rows 1 to 7 up the neck, the shine tint's
  yellow) and a meter on the body's BACK, since first person sees the guitar from behind (the user: "the player has no
  indicator of the big attack on the back of the guitar"). Bars over the neck plate looked bad; the user picked a panel
  from five mock-ups (`Assets/effects/guitar/hold/back_ideas.sh`): a bezelled panel painted into the lacquer, seven
  slots each painted its light's colour dark, each cell lit its own colour (`METER_LIT`, deeper than the tint, which
  bloomed white). `GuitarController` hides an unlit cell so the painted slot shows.
- Mask: its outline (strings, pole pieces, binding, bevels), tint the volt's yellow.
- **Flipped** (`IsFlipped`, section 30's case): the `Muzzle` (strings under the strumming hand) is behind the box's
  middle. The Handle's -Z runs to the headstock, +X out of the strings' face, +Y across them. `PictureTiltDeg` 25.
- Seen in ror (VFX.md 59). Not seen in Studio or a playtest; back fit not measured.

## 34. A bullwhip of ours in the pack's kit, its lash skinned on bones (the Whip)

Tier 2 Epic: a bullwhip carried coiled, `GunSources/Whip/make_whip.py`. The first gun whose piece bends: the lash is ONE
skinned MeshPart on 19 bones the game turns every frame (`Client/Utils/whipLash`), unrolling into a crack and back
(Animations.md 27).

### A skinned piece through the pack's files (`guns.py` `skin`)

- **`guns.py`** `skin=whip.skin_spec()`: the piece (`Lash`), its bones parents first (`LashRoot` on the knot, never
  turned, then `Lash01..18`), which bone the cubes ride, each mesh stretch's two ends.
- **`bake.py` weighs every vertex**: a stretch's corner is half to each bone at its end (`corner_bones`), so a bent
  joint stays closed; boxes ride one bone. The part json carries `Bones` and `Weights`.
- **`export.py` builds an armature**: each bone on its joint along Blender +Z, no roll, a vertex group a bone, `MESH`
  and `ARMATURE`, no leaf bones.
- **The importer hangs the bones off a `RootPart` of its own**, axis-aligned on each joint. `build_rbxm.luau` checks
  every bone's place and moves `LashRoot` under the lash's MeshPart, as an enemy rig's; the RootPart is dropped.
- In the game `Lash` is in `GunsCore.PIECES`; `Model:ScaleTo` carries the bones. Every bone is unturned, so a turn about
  its own Z is a turn in the coil's plane and identity Transforms are the coil as built.
- **Running the generator rewrites `Whip.bbmodel`** (deterministic ids): change the generator, never the tab.

### The rest

- Mask: the cracker, tint warm white, lit by `whipMotion.Glow` (breath at rest, the throw, a flare at the crack).
- `muzzle` is the knot, ahead of the box's middle: no flip. `Hold = "Whip"`, `Tip` there. Length 3.4 studs; the lash
  unrolled is 4.6, stretched by the game to the crack's reach, most at its thin end.

- Checked: the FBX in Blender, the bones in the built file, the crack in ror (VFX.md 60). Not seen in Studio.

## 35. A pistol crossbow of ours in the pack's kit, its string one length (the Hand Crossbow)

Tier 1 Legendary, `GunSources/HandCrossbow/make_handcrossbow.py` (docstring: shape, paint, the string's geometry). One
round sent back (memory `no-crossing-boxes-no-bare-faces`). In the game.

- **Seven pieces, posed together, not each on a travel of its own.** `LimbLeft` / `LimbRight` (`turn` about `y`, an axis
  added to `build_rbxm.luau`, the Pivot's X the model's up), `StringLeft` / `StringRight` (`turn` 0 about `y` through
  the limb's tip), `Nock` (`slide`), `Quarrel` (the bolt on the rail) and `Lever` (`turn` 40 about `z`), each on its
  Weld. gunAction's one travel a piece cannot keep a string on both its tip and the knot: `Client/Utils/crossbowAction`
  works every pose from the generator's geometry (Animations.md 28), reading studs and axes off the Pivots, so the half
  strings stay joined every frame. The export's `preview_*_peak.png` moves each piece alone to its Peak: not the game's
  pose.
- Mask: the string and the loaded bolt's shaft, tint the gold's own (255, 214, 120).
- `muzzle` is the bolt's point (no flip); `port` the latch, `HasCasing = false`. Length 3.0 (0.245 a unit, the Multi
  Pistol's pixel).
- The limbs went up a second time with `keep_winding` (a bent limb's middle lies behind it): invisible in Studio, fine
  in Blockbench.
- Seen: renders, lune readback, `tools/ree/guns.sh` and `bodyposeall.sh`, back fit measured, the cycle in ror, a lobby
  playtest (limbs swing 25 degrees, the knot runs 0.78 studs a shot).

## 36. Equipment made from a boss's body (the Tyrant set)

The T-Rex's drops (PlanEquipment.md 5): **Rex Skull** (Head), **Fossil Plate** (torso and both arms), **Rex Legs** (both
legs, a pelvis and tail on the waist), in section 22's kit at 0.125 studs, by
`Assets/models/Equipment/blocky/make_rex.py preview` (writes the three `.bbmodel`, `RexOnBody.bbmodel`, `attach.json`
entries and `preview/rex/*.png`; fails on a piece in the body, two faces in a plane, a crystal not seated). In the game,
with data (`Data/Equipment/RexSkull`, `FossilPlate`, `RexLegs`, the Tyrant set in `EquipmentCore.SETS`) and tricks
(`TricksCore`). Three of four rounds were one mistake: shapes of my own in the boss's colours. Section 37 is the second
set on this kit.

The study tools in `blocky/study/`: `trex_mesh.json` (the boss's `Bone` and `Neon` meshes out of `TRex.blend`, each
vertex's bone), `trex_parts.py` / `trex_neon.py` (connected pieces with boxes and corners), `trex_surface.py <Mesh>`
(surface as tables, `LEVEL=<degrees>`), `trex_head.py`. Export a look-at round with `export_obj.py --to next ...` and
check it with `EQUIPMENT_CULL=1 blender -b --factory-startup --python to_fbx.py -- blocky/next/<Model>` (holes = a face
wound wrong). `export_obj.py` takes a mesh face whose picture is laid at the face's own shape (each corner its own UV).

### The order that would have saved three rounds

1. **Get the boss's mesh out of Blender as data, once**: each mesh's rest vertices in world space, its faces, and each
   vertex's strongest bone, to a JSON beside the generator. Add nothing to the user's scene. The MCP's `look` with a
   short `distance` cuts through the model like a section; render the JSON with `bbrender` instead.
2. **Take it apart**: union vertices by position into connected pieces and print each piece's box and, for one of each
   kind, every corner. No render shows "a tooth is two stretches and its point is over one edge".
3. **Level it and read its surface as numbers** (`trex_surface.py`). A boss at rest is posed (the T-Rex's head hangs 14
   degrees nose-down, its jaw 29 open, found from the snout's underside and the jaw's rim); unlevelled, the numbers lie.
   Renders read by eye gave a snout half as tall as the boss's and a plate it does not have.
4. **Write the boss's proportions beside the piece's** before drawing; for each the body will not allow, decide where
   the ratio is taken from and tell the user.
5. Build, read the checks' lines, and render the piece **beside the boss at one size from the side, three quarters, the
   front, above and behind**: rounds were sent back on the view from above and from the front after the side matched.
6. Load the files into the user's Blockbench (section 22) and stop.

### What the T-Rex is, measured

The study scripts reproduce its numbers. A tooth or claw is a foot, a waist half way up and a point over one EDGE of the
foot (`fang`: two stretches, `rake` the lean). The eye is a window of green SUNK in the skull's side with a post of bone
in front. The roof is flat and runs on into the snout, a box with PARALLEL sides and nothing on it. The jaw is a tray of
green narrowing evenly to the chin. What the body forced: **the braincase cannot narrow** (the head is in it), so the
snout's width is taken from the braincase's FRONT (0.61), the ratio the front view shows (0.42 of the back was "too
thin"); the snout sits higher so the face shows under it; the jaw runs round the head under the braincase.

### The kit, past boxes

- **A mesh is a chain of stretches** (`mesh`: rings of four corners, shared between stretches). A taper, a point, a
  slant and a bend are each ONE mesh, never steps of boxes or two boxes crossed. Builders: `fang`, `fin`, `gem`, `prism`
  (a slanted slab), `tube` (a bar bent along a path, mitred), `toe_claw`. `stretch_faces` winds every face to look out
  whatever order its rings run in, so a mirrored mesh needs no care.
- **Every mesh face had its own picture, laid at its own shape** (`Laid`; laid on a grid shared with its neighbours since: section 135): a pixel a unit, every pixel painted
  (`filled`), corners held inside the picture (at 3.0001 pixels tall the export's edge check found a second colour
  beside six claws).
- **A painter can read where in the piece a pixel is** (`Laid.place`): the braincase's side is ONE picture that its
  boxes and slanted meshes all read, so a window across five pieces lines up. A mesh moved onto the body remembers how
  far (`moved`), or the on-body file paints differently.
- **`check_seated`**: every corner of a crystal's or strut's foot is inside another piece of its group (a spike set ON a
  face and tipped lifts an edge off it, section 32); `sunk_ring` carries the foot into the seat along its own edges.

### What the user sent back (their words)

"the crests / fins / barbs / claws / spur are not connecting with the model bones" (now sunk, `check_seated`); "make the
eye, mouth and teeth more like the real trex ... it seems like it's from a different boss"; "the nasal / snout doesn't
match the jaw" (from above: the jaw lies under the skull's own outline); "It's not too thin? Look at the trex from the
front"; "the actual trex doesn't have a block on the top of the snout ... study the model completely, so it is exactly
like it". Rules that came out of it:

- **Boss equipment is a miniature of the boss, compared feature by feature against its model.** Its palette on other
  shapes reads as another creature. Nothing the boss does not have; ask before adding (the nape fins and knee spurs are
  mine and were let stand).
- **Measure as numbers before drawing; compare from five sides before showing.**
- **A window the boss has sunk is sunk** (a pane behind a frame of real pieces), with no painted outline: a dark rim
  round a real recess read as a second border.
- **Look at what separates each feature from the next** (a post, a bar, a step), not only the features.
- **Two small green or dark marks side by side read as eyes** (Textures.md 4): a nostril and a window of one size on a
  face, two pits either side of a ridge.
- **The user reviews in Blockbench by piece name** (`bridge_glow`, `nasal`): name pieces for what they are and keep the
  names between rounds.
- A fin on a standing body sweeps DOWN the back. The bone's field is the boss's own colour (232, 212, 172, `bone(1)`); a
  tone darker read tan beside the boss.

### In numbers, and what is left

RexSkull 726 triangles, FossilPlate 778, RexLegs 892. Open: the Rex tail pokes through a cape.

### Into the game (2026-12-03, on the user's word)

Section 22's order plus **a glow**: `export_obj.py` writes `<Model>_emissive.png` for a model in its `GLOWS` (white
where the texture is one of `make_rex.CRYSTAL`'s colours, gutters included), `upload.py` sends it as a third Decal,
`build_models.luau` puts it on each handle's SurfaceAppearance (`EmissiveStrength` 0.6 at rest, tint (150, 255, 175)),
and `EquipmentTricksController` raises and flares it with a trick. Ids in `Assets/models/Equipment/asset_ids.json`.

### Moving parts: the tail's bones and the jaw on joints (2026-12-04, uploaded the same day on the user's word)

A mesh moves in the game only if it is its own, so `make_rex.py` cuts the groups with every approved face kept:

- **RexLegs**: `Hips` and `Tail 1` to `Tail 5`, each turning at the middle of its cord (`tail_pivots`) where the bone
  before ends a gap short, so 10 degrees still clears.
- **RexSkull**: `Rex Skull` and `Jaw` (the U under the snout), hinged across the cheek bends (`JAW_PIVOT`). Behind the
  bends the bar runs beside the head and cannot drop, so it stays on the skull, closed at the bend; the U carries on
  into it as a shrunk hidden plug so the bend shows no hollow.
- `attach.json` carries each moving group's `pivot`; `export_obj.py` writes `pivot_from_middle`, `build_models.luau`
  puts a `Pivot` Attachment in the handle, and `equipmentPieces` reads it (`TPiece.Pivot`). The game moves them
  (Animations.md 29).
- **`check_joints`** (in `build`): every moving group at the ends of its motion (`JOINT_LIMITS`: jaw 30 open, each tail
  bone 10 either way, 10 up, 8 down, together and curled) against the body and every piece it does not join.
- **Uploading a split piece**: `export_obj.py`, `to_fbx.py` with `EQUIPMENT_CULL=1` (no holes), move the old ids to
  `asset_ids_old.json` and DELETE the export folder's `upload.rbxm` / `upload_stripped.rbxm` (upload.py fetches only a
  missing one, and build.sh builds the old meshes from a stale one), then `upload.py`, `build.sh`, `fetch_meshes.py`. A
  texture that comes out byte for byte the same keeps its id; Roblox gives the same mesh the same asset.
- **Offline before upload**: `Assets/effects/tyrant/obj_mesh.py` writes `.obj` files as Roblox mesh files (version 2.00)
  so ror draws a round before it is uploaded (`make_worn.luau <out> <meshes folder>`). **ror draws a MeshPart at `Size /
  InitialSize`** of its bounds: a stand-in built in lune without `InitialSize` drew every piece its own size squared.
  Set both.

## 37. A second set from a boss's body, with a round body part and things held (the Brood set)

The Spider Queen's drops (PlanEquipment.md 5): **Queen's Fangs** (Head), **Spider Legs** (torso, both arms and six of
her legs, each its own mesh on the back) and **Silk Boots** (both legs, and her abdomen on the waist as the Rex Legs
carry the tail). By `Assets/models/Equipment/blocky/make_brood.py preview` on section 36's kit. In the game (data
`Data/Equipment/QueensFangs`, `SpiderLegs`, `SilkBoots`, the Brood set; tricks in `TricksCore`; motion Animations.md 30;
effects VFX.md 63). Section 36's order (measure as numbers first) held and saved its three rounds; these five rounds
were about other things.

Study tools in `blocky/study/`: `blender -b ../Bosses/Spider/Spider.blend --python blocky/study/spider_dump.py` (writes
`spider_mesh.json`, `spider_bones.json`), `spider_parts.py [bone ...]` (each bone's pieces by material as boxes),
`spider_detail.py eyes|fang|spikes|leg 2|blade 2|knee 2` (one part corner by corner), `spider_sections.py` (abdomen and
thorax in sections, bone, red and dark apart), `spider_views.py` (flat-colour renders). `brood_preview.py` writes
`preview/brood/` (the set worn, each join close up with legs and abdomen left off, a leg beside hers).

- **Never run `make_rex.py` to get at its kit**: its build rewrites the Rex files. Import it (`import make_rex as rex`).
- The shell is zsh: `for m in $M` does not split a string of names; wrap such a loop in `bash -c '...'`.
- **`Assets/` is its own disk, not in git.** Copy a generator to the scratchpad before a big rewrite; look at a file's
  time before deleting it.

### What would have saved four rounds

1. **Two versions or more of anything worn on the face, side by side, before polishing one.** Her whole face over the
   mouth ("like a gas mask"), then her head as a hood, were sent back; the plainest won: her jaw and fangs. A boss's
   whole head on the wearer's face is not the default.
2. **The creature's signature body part goes on, where it is on the creature relative to the wearer.** A spider is its
   round abdomen as much as its legs: out behind the waist like the Rex's tail, not flat down the back. Ask "what would
   a child draw for this creature" and check each is on the set.
3. **Measure a round part's SILHOUETTE, material by material.** Her red core climbs to the tail; the bone round it hangs
   to a level underside and ends in a blunt dome. Bone bands a fixed distance off the red came to a point and climbed
   ("pointing too up").
4. **No hero feature twice.** The four blades on the back are the set's; blades on the boots were sent back.
5. **A piece that grows from or holds another is cut from the other's own numbers, so their corners meet.** Burying one
   in another passes `check_seated` and still reads as "a cube on top of it". Three rounds were joins.
6. **The chest's centre is sculpted**: a small clasp on crossed straps was "underwhelming"; one of her eggs in relief,
   cracked, red in the crack, was accepted.
7. **It must be richer than the last boss's set**: count distinct features against the previous set before showing.

### What the Spider Queen is, measured

Colours: bone (233, 213, 170), red neon (255, 58, 42), steel (229, 232, 237), dark core (33, 33, 38). The study scripts
reproduce her numbers. Only her face's lower edge is on the set (`jaw_bar`), with a chelicera grown out of its underside
and a steel fang out of that (`tusk`, `FANG`). Leg bars are wider ACROSS the leg's plane than in it. The abdomen's bone
hoops hang to ONE level underside and end in a blunt dome; the red core is fattened under the hoops so red shows between
them. The egg on the chest is half of `Bosses/Spider/anim/build_egg.py`'s in relief (`egg_cubes`). What the body forced:
leg joints bent over the shoulders and round the arms; two abdomen plates for her eight.

### Joins: what "connected" means to the user

Each was named in a review by piece name:

- **A holder is cut to what it holds.** The egg's nest is the shell's own lower rings a little bigger (`shell_at(y,
  grow)`), its collar a band between two shell rings, its steel teeth strips of one shell face (`tooth`, `on_shell`).
  Bricks under it and cubes on it were sent back twice.
- **What grows out of a bar starts on the bar's own edges** (`chelicera_cubes`: its second ring is the bar's bottom
  face). The bar's faces must then be flat: `rex.tube` keeps rings level, which TWISTS a sloped arm between two mitres,
  so `jaw_bar` gives each corner the height the arm has there.
- **Two strips that meet are one width and one thickness and end on each other's corners** (`chest_strap` is one bent
  mesh from the shoulder strap's front corners). A bar meeting a ring stands on the ring's top, as wide as the ring is
  thick.
- **A piece that joins two others reaches both and is no bigger than the join** (the head's side hinge: "too big
  vertically which looks really bad").
- **A face is left out only where something covers all of it**: `check_hidden` tries points all over every left-out face
  (its first run found six uncovered).
- **Legs clear the arms**: `check_clear`, no leg piece within a unit of an arm, or 0.3 of the abdomen.

### The kit, past section 36's

- In `make_rex.py`: a mesh takes `hide` (faces not drawn, `"0s3"`: stretch 0, corner 3 to 0). **A ring may have more
  than four corners**: a round thing is a square with corners cut (`octagon`; six for the egg's half rings). Its ends
  are never drawn: bury them, or close one with a ring too small to see (`dot`).
- In `make_brood.py`: `tusk`, `tower`, `spine`, `hoop`, `plate`, `jaw_bar`, `tooth`, `chest_strap`, `check_clear`,
  `check_hidden`.

### What the user sent back (their words)

The rules above and in "Joins" are the rounds. Words worth keeping: "In general seems worse than the trex equipment when
it should be better"; of a head: "the connection of the fangs with the little block on the middle looks cheap, it looks
like a cat"; "they are litteraly an cube on top of the egg ... connect the vertices between the two things".

### In numbers, and what is left

QueensFangs 244 triangles, SpiderLegs about 2,236, SilkBoots 1,090. Open: the Spider Legs' trick text in
PlanEquipment.md says four legs, the model has six; the Silk Pouch (PlanEquipment.md 5) has no model. The unbuilt eyes
version of the head is still in `make_brood.py` (`visor_cubes`, `fangs_and_eyes_cubes`).

### Moving parts and into the game (2026-12-04, uploaded on the user's word)

- Groups: each leg's thigh and shin (`Leg Upper Right`, `Leg Upper Right Shin`), `Fang Right` / `Fang Left` hinged on
  their seats, the `Abdomen` turning in its stem (`ABDOMEN_PIVOT`) so its buried end barely moves.
- **A joint has a frame of its own**, not only a point: `attach.json` carries `axes` (its X and Y) beside `pivot`,
  `export_obj.py` writes `pivot_axes`, `build_models.luau` builds the Pivot with `CFrame.fromMatrix`. A turn is pitch
  about X then yaw about Y, right-handed, the same in `check_joints` and the game; each X is picked so a positive pitch
  lifts a knee, folds a shin in, lifts the tail, spreads a fang (`joint(pivot, arm, toward, y)`: X = arm x toward).
  lune's `CFrame.fromMatrix` was read back against the axes before trusting it.
- **`check_joints`** (in `build`): each leg through its box, neighbours through the walk's step, all six reared and
  slammed, abdomen and fangs at their limits, against the body and every piece they do not join. **The legs wrap the
  arms close, so each row has its own limits** (`JOINT_LIMITS`, measured one joint at a time; a shin folds in only a few
  degrees but opens 40): a strike is an opening and a whip back, never a cock inward. Brood's `LIMITS` mirror them.
- **The red glows** (`GLOWS`: `BROOD_RED`, tint warm white so her own red shows); the Fangs have no red, so their
  **steel** is the mask, dark at rest, tinted red, heated as bites stack. The glow is mask x strength x tint x colour
  map.

### Round 2: longer legs that strike (2026-12-04, the user: "The legs should be the ones attacking enemies, not an effect, you can lower the range and make the legs be longer")

- **Longer**: every joint past a leg's hip block `LEG_REACH` times as far from it (1.8 since round 3, "the legs range is
  too low"), bars as thick as before; the middle and lower pairs raised about the hip block (`MIDDLE_RAISE`,
  `LOWER_RAISE`) so their blades stop about 0.15 studs over the floor. No check looks at the floor: print the blades'
  height from `longer()` for each raise. Raised pieces met at box corners, so `JOINT_LIMITS` narrowed there until every
  pose was clear; the stab's and bite's reach went to 6.5 (TricksCore).
- **A leg bends past its hip, not in it**: socket, coxa and hip block stay on the back; the femur turns at the hip
  block, the shin at the knee on two axes (the femur's yaw alone could not aim the blade). Turning at the socket, a hip
  block swept through the next leg's.
- **The reach map** (`REACH`, written by the build into
  `src/Global/Client/Controllers/EquipmentWearController/BroodReach.luau`: never edit it by hand): for each right leg's
  row, places round the body by bearing, distance (out to 8 studs) and height (including head height, since the stabs
  aim at the head), the joints solved to put the blade there (`leg_solve`: seeded from the leg's own poses, then damped
  least squares) and tried against the body (arms aside: they swing with the gun) and every other piece. The game runs
  the same solver on the same numbers and strikes only where the map is clear. A plain solver from a few starts called
  the front unreachable (it was 120 degrees of femur away).
- **The map's holes are mostly a blade brushing another leg at rest**, not a place out of reach, so the game prefers the
  nearest leg and takes a clear one only when it is as near.
- **Probing the build without writing a file**: import `make_brood`, stub `rex.write_model` (return `(0, 0, 0, (0, 0),
  0)`), `rex.check_flicker` and `pathlib.Path.write_text`, then call `build()` with your own `REACH` grid, or call
  `leg_solve` and `leg_pose_raw` on chosen targets (worn frame, the feet's middle, -Z ahead, units of `1 / UNIT` a
  stud).
- The Blockbench MCP comes and goes: judge the look on `bbrender` sheets, which never need it.

## 38. A great axe of ours in the pack's kit, into the game (the Double Axe)

The Minotaur bundle's tier 4 Mythic: a labrys, `GunSources/DoubleAxe/make_doubleaxe.py` (docstring: shape, paint,
grips). 8 studs long in the hand (`LENGTH_STUDS`, picked off `preview/sizes.png`), head 3.9 across, a pixel 0.068 studs.
Only the default wrap ("blood" in the generator: plain dark red leather) went in; the others in `preview/variants.png` were not uploaded. `check_winding.py
DoubleAxe` gives 0 findings with `keep_winding` (a blade's notches face its own middle).

- **Its mask is its edges** (ground edges, spike, pommel, the skull's eyes), tint ember orange, lit by its holder's rage
  (`axeMotion.Glow`: a breath, a flash a blow, a heartbeat quickening as health falls).
- **Nothing moves and nothing heats**: no pieces, no cells. `muzzle` is the spike's point, its `Tip` (`Hold = "Axe"`).
- **Two hands** on the upper and lower grips either side of the middle band (`GRIP_AT`, `LOWER_AT`); both rigid arms
  reach them (Animations.md 31).
- **A rarity change moves the file**: `GunsCore.GetModel` loads from `Assets/models/Guns/<Rarity>/`, so a rarity change
  is `guns.py`'s `rarity` and `build.sh` again (no upload), and the old rarity's file taken away.
- Checked: renders, lune readback (one MeshPart 8 x 3.9 x 0.75), the chop in ror (VFX.md 64), a Lobby playtest by probe
  (`Range.Try`, a Tool with a `Tip`, the trigger chopped). Not seen in the Game place; back fit not measured.

## 39. The bundles' accessories into the game (the Phylactery and the Trophy Belt)

`blocky/make_phylactery.py` (a soul lantern floating beside the head: the lantern, `Lid`, `Skull`, `Soul` fire and three
`Chain` links) and `blocky/make_trophy.py` (a girdle, a bull's head buckle, six skulls on hooks, a nose ring). In the
game.

- Glows (`export_obj.py`'s `GLOWS`): `LICH_SOUL` (`make_phylactery.SOUL`: fire, skull's eyes, gems, seal) and
  `TROPHY_EMBER` (`make_trophy.EMBER`: every eye); `build_models.luau`'s rest strengths `Soul` 0.5 cold white, `Ember`
  0.4 warm white.
- Data: `Data/Equipment/Phylactery` (Accessory, trick `SoulJar`) and `TrophyBelt` (Accessory, trick `Trophies`), no
  Drop. The Phylactery is worn on `NeckAttachment`; `build_models.luau` needed an accessory type for it (`Neck`).
- Seen in a lobby playtest: the lantern floats past the left arm bobbing, its lid lifts and its fire blazes as it opens,
  the belt's skulls show one by one and hide as they break. A test profile can have the Accessory slot drawn bare
  (`Hidden.Accessory`): nothing shows until it is shown.
- Their worn files still show the box head (section 41) until their generators are next run.

## 40. The Minotaur's horns (the class's mark): three versions, D picked, uploaded (section 43)

Every Minotaur wears bull horns outside whatever is on the head (now a cosmetic, Architecture.md, EquipmentService). `blocky/make_horns.py` on
section 36's kit, in the Trophy Belt's ivory, bronze and leather (`make_trophy.HORN`, `BRONZE`, `LEATHER`) so the bundle
reads as one thing. `make_horns.py` writes `Horns.bbmodel` (the pick) and `HornsVersions.bbmodel` (A crescent, B bull, C
charger); `horns_preview.py` writes `preview/horns/`.

- **A horn is one mesh bent along a curve** (`Path`: Catmull-Rom through handles, measured by length, its frame carried
  without twist), square in section, 4 units at the root to a point, with a gold band two fifths out.
- **The horns grow out of the head** (the user: "it seems like an accessory rather than something from the body of the
  player, like the tail"). Pads, plates, cuffs and a strap round the back read as a headband with horns and are gone.
  Each horn stands in a burr of its own rough horn (`horn_root`, wider than the horn, a tone darker) whose foot is sunk
  into the round head so the head's surface closes round it. `check_rooted` holds every corner of a burr's foot inside
  the head and of its mouth outside it.
- **The horns go up and forward, both whole** (memory `minotaur-horns-up-and-forward`). Sent back: a lyre, a yoke, a
  hook over the head, and horns leaving the sides low and coming round to the front ("too at the side ... too horizontal
  rather than going up and front"). A broken horn was asked for and then taken back ("make them whole"): never bring it
  back. Each leaves the head's side a short way, then climbs, points over and ahead of the head, a little in.
- **The pick, D**: B's horn on A's root ("I like the root version of the A. but go with the horns of the B"): the
  crescent's first two stretches (further out, nearly level), then the bull's rise.
- **Paint along the curve, never per pixel by the light.** `horn_paint` reads each pixel's place on the middle line
  (`Laid.place`): ivory darkening to a black point in bands by length, each face one tone by how it looks, a highlight
  down the top's front edge, growth rings as a groove and a lit edge. A tone by the light at every pixel stepped at a
  different column on every stretch (camouflage), and ridges built 0.2 proud read as a stack of plates.
- **One place on the head, whatever else is worn** (the user: "don't 'change' how the horns look with each equipment,
  that makes too much work for the future, just make them overlap"). They leave the middle of the head's sides and
  overlap a helmet as they are; a per-helmet fit was built and removed the same day. `HornsWithHeads.bbmodel` shows the
  overlap.
- `check_faces` misreads two nearly parallel faces far from the middle (a 0.004 normal difference is a unit at x 88), so
  each version's flicker check runs where it is worn.
- Open: a glow mask (the gold band or the point, for Bull Rush) and growing with the body in Frenzy.

## 41. The head is round: every avatar on R6's own body, head pieces refitted

The stand-in's head was a 1.25 stud box; R6's is not ("the head model of the r6 is not like rounded?"). **The pieces are
cut to R6's own body and round head, and a body part is drawn as R6's own only while a piece sits on it**
(2026-12-15, the user: hats, hair, glasses, custom heads, torsos and arms as players have them in other R6 games;
`equipmentPieces.CoverAvatar`, Architecture.md, Avatars). Until then every avatar wore R6's own torso and limbs all the
time. **A player's face is part of their head** (Dynamic Heads, March 2026: a description's `Head` is the face;
setting it to 0 gave everybody the default smile, "not the one I have in my character"). So a picked head shape is
cleared (`fitBody`: `BodyPartDescription.HeadShape = ""`; Blockhead, Roundy and Trim are shapes worn over a head;
without one nearly every head is the classic round one, 1.16 x 1.18 studs), and only a head wider than 1.2 or taller
than 1.24 is drawn as R6's default under a head piece (its face lost there). Nothing reports an R6 head's mesh size,
so the head alone is built once as R15 on the client, where it is a MeshPart as big as its mesh (`headFit`, cached by
asset id and by the mesh it draws). A small non-round head (old Blockhead, 1.09) passes: nothing tells its shape.
Avatar head meshes run up to 1.6 wide, wider than the Knight Helmet's inside.

- **The head's numbers** (`blocky/bbfile.py`, `HEAD_PROFILE`): Studio's `content/avatar/heads/head.mesh` at the size the
  engine draws it at Scale 1.25. An upright cylinder 0.598 studs in radius for 0.309 above and below the Head part's
  middle, rims rounded in to a flat cap 0.299 in radius at 0.618; in kit units about y 36, radius 4.78 from -2.47 to
  2.47. **A flat plate fits it only where its side is straight** (5 units of height); a flat 4 units wide stands 0.4 off
  it at its edges, 5 wide 0.8.
- **The kit knows it**: `bbfile.head_radius`, `in_head`, `head_solid` (one convex shape for the checks) and a round
  stand-in head in every worn file (`stand_in`; `body_cubes` still gives the box). The generators' `check_outside`,
  `body_solids` and `check_hidden` judge the head round. `worn_check.luau`'s stand-in wears the real head.
- **What goes round the head is a square with its corners cut** (section 31), a hair off it (`HEAD_CLEAR` 4.85): flats 4
  units wide to the front, back and sides, never four straight straps. One mesh, mitred at every corner, its paint run
  on round them.
- **A helmet keeps its outside and closes on the face**: the Knight Helmet's cheek plates are padded back to the round
  head (`cheek_pads`) so no slot shows beside the face. Closed shells (Rex Skull, Mage hat) were looked at from seven
  sides (`blocky/heads_preview.py`, `preview/heads/`) and left.
- **A helmet's inside is cut round by a collar** (the user: "you can go with the helmets rounded"): a ring a unit tall
  inside the rim, a cut square a hair off the head inside and the shell's walls outside, in the lining colour, so from
  below the head sits in a round hole. Its walls are found by rays cast out from the head in 16 directions, so it stops
  at an opening (the Knight's face, the Rex's mouth) and at a piece already there; its foot stands 0.05 over the rim (no
  face in the plane of the shell's feet). `make_rex.collar` (and `ray_into`) builds it and is handed the jaw shut and
  open (`moving`): it stops 0.2 short of a piece that turns. The Knight Helmet takes it from that kit
  (`make_equipment.py` imports `make_rex` inside `helmet_cubes` and `build`, since `make_rex.py` builds on it).
- **The armour packs' sets are out of the game** (the user: "Remove the berserk and mage equipment from the game"): data
  ids 4 to 9 retired (never reused), their `EquipmentCore.SETS` entries and models gone from `asset_ids.json` (kept in
  `asset_ids_old.json`). `packs/` stays on disk, unused. A save naming one of the pieces draws its slot bare.

## 42. A giant skeleton in the bosses' style, generated into Blockbench (the Lich's guard)

The giant skeleton the Lich's Doomsday raises. `Assets/models/Abilities/GiantSkeleton/skeleton.py` on the Brute zombie's
hull kit (`Enemies/BruteZombie/brute.py`, imported for its frames, rings and convex hulls). Rigged (`anim/`,
Animations.md 35) and in the game (section 48).

```sh
cd Assets/models/Abilities/GiantSkeleton
python3 skeleton.py            # GiantSkeleton.bbmodel, tex/ (colour and glow maps), rig.json; fails on a check
python3 skeleton.py preview    # and preview/*.png (shots.py: no Blockbench needed)
python3 skeleton.py heads|teeth|hands|crowns   # the bench: each table's looks side by side, in one Blockbench file
SKELETON_LOOK=Gaunt / SKELETON_CROWN=Horned / SKELETON_HAND="Five Fingers" python3 skeleton.py   # another look built
```

### What it is

- **The bosses' look**: flat chamfered and tapered blocks, the T-Rex's bone (232, 212, 172), ONE glow (the Phylactery's
  soul blue), one dark metal (the Phylactery's iron), and ivory teeth. About 6,200 triangles (the T-Rex about 3,700).
- **It floats** (the user: "they look better if they float and it's easier to animate them"): no legs; under the ribs
  the spine goes on as a tail of loose vertebrae curling forward to a soul shard; short upper arms, a gap at each elbow,
  floating forearms with huge clawed hands. It can rise out of the floor to its ribs.
- **Every piece is rigid on one bone** (section 16): 55 bones, a Blockbench group each with its pivot. The rest pose is
  baked into the pieces; every group rests unturned. Each piece is one mesh named in plain words (`Rib 2 L`, `Upper
  Tooth L 3`): the user reviews by piece name.
- **Colour is one 256 map**: a column a material, shade down the column, each corner's v its facet's tone and block
  gradient (the Brute's way). The glow mask is its twin.

### The kit, past the Brute's

- **`Piece`**: a convex block of a named piece on one bone. `span` gives pieces that meet in one plane ONE shading
  gradient, so their join is not a step of tone. `foot` is what a spike, tooth, claw or crystal stands on.
- **`sweep` / `tube`**: a bar along a path, mitred, stretches sharing corners (ribs, collar bones, jaw, horns). A bend
  is one mesh, never two blocks crossed.
- **`slab`**: a face piece is an outline carried from the braincase to the face's swept front. A hull quietly fills a
  dent, so `slab` asserts the outline is convex; a piece with a dent is two outlines sharing an edge.
- **`LOOKS`**: the head is a table of corners and sizes and every look is the base with some numbers changed. That made
  "make some variants so I can choose" an hour's work.
- **`reach` / `girth` / `crown`**: what is worn round a part is cut from that part. `girth` walks how far a line from
  inside reaches round an axis and returns a few straight sides, each pushed out to the furthest thing behind it;
  `crown` lays plates on that line and builds everything on the band from the band's own corners. It fits any head.

### Checks (the build fails on the first two, on the crown's and on corners in a line)

- **Flicker**: two DRAWN faces in one plane looking the same way (faces left out inside another block do not count).
- **Seated**: every corner of a foot inside another block of its bone.
- **One piece, one bone**: two meshes of one name get one uuid, and Blockbench quietly keeps one of them.
- **Winding**: every face looks out (a mirrored block reverses its loops). The offline renderer drops back faces, so a
  face wound wrong shows as a hole there too.
- **`check_crown`**: how far the band's foot stands off the bone at its worst (it is sunk, so no daylight) and how far
  the bone is inside the band's outer face; on every head of the bench.
- **`check_lines`**: a face with three corners in a line. **Blockbench lights a face by its first corners, so such a
  face is drawn BLACK there**, while `shots.py` shows nothing wrong ("'Crown' has black parts"). Build a piece that
  spans the middle from its ends, and look at a picture from Blockbench itself before showing a new piece.
- **The chin over the chest is measured** (nearest head or jaw corner to a chest block), not judged from a render.

### What the user sent back, round by round (their words)

Seven rounds, each a rule below. The words: "look in the web real skeletons and how bones connect"; "gives me the 'dumb'
feeling and not the 'powerful' or terrifying look that I want"; "like fattier. Make some variants so I can choose"
(**picked "Mask"**: broad flat top, heavy level brow over slit sockets, cheek fins at eye height, the lower face all
teeth); "they look plane and boring. Look in the web how to make teeth in this style" (**picked "Fangs"**); "Make them
just mirror"; "the hands look strange" (**picked "Four Bones"**, three fingers and a thumb as the Grasp's hand, section
44); "The crown ... looks lame and doesn't fit it's head" (the Phylactery's lid laid on top; **picked "Spires"**).

### What that taught

- **A crown is a ring, not a lid.** It goes round the head where a head carries it (on the brow, lower at the back), the
  dome showing inside, its outline the skull's own at that height. Its points are the band's plates carried up (a zigzag
  on shared corners), not spikes on a slab; drawn in at a waist and leaning out they read as blades, stout straight ones
  as a paper king's crown. A point dipping between the brows repeats the brow's V.
- **Bones join as a skeleton's do; look the anatomy up first.** Each rib's head sits on its own vertebra's side; top
  pairs reach the breastbone, the next stop short, the last float. The collar bone runs from the breastbone to the
  shoulder blade's knob, the arm hangs under it. The cheek bone meets the brow above, the upper jaw inward and the
  temple behind; the lower jaw hangs just behind that arch, one bar from joint to joint.
- **A face is ONE frame laid out on shared corners.** Name each corner once and build every piece from the names, so no
  piece leaves a gap beside its neighbour. Section 37's "connected means shared corners" holds for bone.
- **Dumb**: a box head, big bright eyes, a short wide nose, an open mouth, sparse even teeth. **Dangerous**: wide at the
  brow and cheekbones, narrow at the jaw, a brow hung over deep slanted sockets, a small light deep in a dark socket, a
  tall nose hole, the jaw shut, the head tipped down to look out from under its brow.
- **Fat**: a cheek filled in from the jaw to the cheekbone, a low wide dome, a jaw as wide as the skull. The cheekbone
  is a thin wing with a hollow under it; the jaw's corners tuck in under the cheekbones.
- **Teeth**: their own lighter material, dark behind them, each faceted, no two alike in height and lean, the row
  carried down the jaws' sides. **Left and right are exact mirrors.** Glowing, gappy teeth were part of "dumb".
- **A mouth is judged with the jaw open as well as shut.** Dark behind the teeth is a thin palate under the upper jaw
  with a throat wall hung from its rear, and a thin tray between the lower jaw's bars: shut they close into one cavity,
  open each stays with its jaw. `skeleton.py teeth` draws the jaw at 24 degrees.
- **Hands**: a solid palm reads as a glove on a body of separate bones; thin fingers with hairline gaps read as a plate
  with slits. The hand is the Grasp's bones (`bead`, `segment`, `sleeve_claw`; `../SkeletonHand/hand.py` keeps its own
  copy): two rows of wrist bones, a hand bone on each upper one's top face fanning to a knuckle, three bones a finger
  each turning in a knob on the one before, a claw capping the last. Written at size 1 in the hand's own frame (wrist
  joint the origin, y to the fingertips, z the palm's look) carrying one `size`. A bigger hand is bought with more curl
  (the claws' lowest point over the floor is printed); a wrist wider than about 1.1 studs goes through its chain. Fewer,
  thicker fingers read at a distance where four did not.
- **A look sent back twice gets variants, not a third guess**: rendered side by side from the same cameras, current one
  first, in one Blockbench file a group a look, losers kept in the table as the bench.
- **Render every join close with whatever hides it switched off** (`model_tris(hide=...)`), and the face from the floor
  a few studs off, where a player stands under a 24 stud giant.

### Blockbench facts this added (5.0.5, through the MCP)

- A hull's face of more than four corners is fanned (`bb_mesh`). Blockbench shows a glow flat: judge it offline.
- The MCP's tools drop and come back: load them again with ToolSearch. **A call reported as rejected may still have run
  once**: look at the file before applying a patch again.

### What rigging it found out about the model (2026-12-05, Animations.md section 35)

Numbers to change HERE if the motion should have more room; `anim/build_rig.py` and the bake follow the generator.

- **The pauldron is a closed shell with the arm's head inside it and a plate under its outer edge**: the arm leaves it
  cleanly only about 20 degrees further out than it hangs, about 45 ahead, behind or in. That is why the upper arm never
  rises above level (the pauldron follows 0.8 of the swing, tipping up to 66 degrees before it reads as turning over). A
  shorter plate, one hung further out, or a shell open outside would let the arms go higher (`skel_lib.in_shell`).
- **Nothing can go over the head**: the crown's blades stand 7 studs over the head's joint. Hands raised "past the head"
  go beside and behind it.
- **The hand**: `Finger1` is the little finger's side. A finger's hinge is read off its three joints (they rest curled;
  three in a line would give no hinge). The fist that clears palm and bracer is 70 / 50 / -30 degrees on the fingers,
  spread 17. The wrist bones sit inside the bracer, so a wrist bent past about 45 open, 15 shut or 15 aside shows it.
- **The arm hangs nearly straight** (92% of its reach): a small hand move swings the elbow a lot; the floating forearm's
  gap can open 1.6 studs more and it can roll about its length with nothing showing at the elbow.
- **`Root` and `Body` carry no piece**: the export gives each a sliver, or Roblox's importer drops the bone.
- The soul crystal is not the same from four sides: it turns by whole turns in a clip.
- **The tail hangs 2.3 studs over the floor curling forward**: a body that drops more drags it; it is held over the
  floor bone by bone (one pitch along its length lowers a curled tail).
- **Every bone rests unturned**, so a pose is written in the rig's axes about each pivot, and a right-hand clip is the
  left mirrored bone for bone.

### What is left

- **A pixel-painted variant on 37 bones is shown, not uploaded, not in the game** (2026-12-12;
  `pixel/skeleton_pixel.py`, the bosses' method on this generator's blocks at 8 a stud, then `pixel/cut.py` and
  `pixel/clips.py`: 55 bones to 37 with every clip fitted again and the Death let fall again. Textures.md section 4,
  the giant skeleton's sub-heading). No corner of the shape moved; this file's rig and `anim/` are the 55-bone
  source still.
- The bench (`HEADS`, `TEETH`, the slab hands, the other crowns) is the user's to drop; the bench files show the old
  crown until rerun.
- Clips left: the rise out of the floor and the fall to a pile. A model change is `anim/build_rig.py` again, then the
  bake: the clips read the generator.

## 43. The Minotaur's tail (the class's second mark): jointed to move, uploaded with the horns

A bull's tail every Minotaur wears with the horns, `blocky/make_tail.py` on section 36's kit: a bronze mount and cuff at
the root, the horns' gold band binding the tuft, hide and hair in the belt forelock's browns. In the game, moving
(Animations.md 33). `make_tail.py preview` writes `preview/tail/`; `tail_preview.py film` a study of the joints on
springs (not the game's motion). 14 meshes, 422 triangles.

- **One smooth middle line, cut into pieces** (`Line`: Catmull-Rom in the body's middle plane): out of the mount already
  falling, straight down the back of the legs as far off them as a walk swings them back, its end flaring out behind so
  the tuft hangs free; 2.4 studs along, its end 2.8 units off the floor. Square in section, thin whip to a heavy end.
- **It never rises at the root** (the user: "I don't like the arc at the start", with minotaurs whose tails fall from
  the rump; memory `minotaur-tail-falls-from-root`). The root is a wedge (`tail_mount`, `rex.prism`) thick at its top,
  its face tipped 35 degrees back and down, cuff and tail square to it. 2.8 thick it read as a pipe.
- **The end stays more down than back.** A J-curled tuft pointed at a camera behind the body and was a dark square from
  the side a player sees their own body. Look at a worn piece from straight behind before showing it.
- **Nine groups**: `Tail Root` (still), `Tail 1` to `Tail 6` (shorter toward the end, so a wave speeds up as it runs
  down), `Tuft` and `Tuft Tip` (its trailing lock). Each turns on the one before in its own frame (`pivot` and `axes`,
  section 37): pitch about X (positive lifts up and back, away from the legs), then yaw about Y.
- **A joint never opens** (`plug`): each piece starts with a shrunk ring set back inside the piece before it, which is
  closed at the joint, both a tone under the field. In the darkest tone the creases read as cuts across the tail.
- **Limits and poses are the model's** (`JOINT_LIMITS`, `POSES`): tuck is small (the root lengths carry the tail toward
  the legs). `check_joints` holds eight whole poses (rest, swishes, walk, charge raised like a flag, lash, flinch, curl)
  and every joint at each limit clear of the body, floor, root, other lengths, and legs swung 30 degrees each way. The
  game's limits mirror them.
- **Paint**: the hide is one tone a face from cuff to band (lit away from the body, shaded toward the legs). Rings at
  the joints read as a striped tail and one darker stretch as two colours: both removed. The tuft is strands, every
  other column darker.
- The root is still metal though the horns lost theirs; `tail_preview.py root` shows it in the tail's own hide
  (`pieces("grown")`), never picked.
- **One place, whatever is worn**: it crosses the Rex Legs' tail and goes through the Silk Boots' abdomen; not fitted to
  either (the user's to decide).
- Open: the tail raised in Bull Rush, a glow mask (with the horns'), growing with the body in Frenzy.

### Into the game with the horns (2026-12-04, on the user's word: "Upload the horns and the tail of the minotaur")

- `export_obj.py blocky/Horns.bbmodel blocky/BullTail.bbmodel`: Horns two meshes on `HatAttachment`, BullTail nine on
  `WaistCenterAttachment` (each moving one with pivot and axes); `to_fbx.py` with `EQUIPMENT_CULL=1` (the mount's open
  face is the one against the back); `upload.py Horns BullTail`, `build.sh`, `fetch_meshes.py`. No glow mask yet (one
  would be a mask uploaded alone, the meshes kept).
- **They are the class's, not equipment**: no `Data/Equipment` record. Today they are cosmetics owned with the class
  (`TCosmetic.Class`, Architecture.md, EquipmentService), drawn by `EquipmentWearController` over whatever is worn, hiding none of the avatar's
  accessories (a horn over a hat is the user's "just make them overlap").

## 44. A giant skeleton hand in the giant skeleton's style (the Lich's Grasp of the Grave)

The hand that claws out of the floor for the Grasp of the Grave. `Assets/models/Abilities/SkeletonHand/hand.py` on
section 42's kit and colour map (it imports `GiantSkeleton/skeleton.py` as it is on disk, so a kit change changes this
model on its next build; the two share one texture). `hand.py preview` adds `SkeletonHandPoses.bbmodel` and
`preview/*.png` (`views.py`); `HAND_POSE=Reach python3 hand.py` bakes another pose. In the game (section 48).
**Painted in pixels** (`pixel/hand_pixel.py`, 2026-12-12, both hands open in Blockbench; cut from 20 pieces to 13
and **put in the game** on 2026-12-13, `pixel/hand_cut.py`, Textures.md's sub-heading after that one; the game's hand
is now the painter's build, read by `Lich/export.py`):
Textures.md section 4, "A hand that is rigid pieces the game moves itself".

### What it is

- **A right forearm and hand**, whole from the elbow's knob up (19.8 studs tall at rest), so a clip can raise it out of
  the floor as far as it likes; judged out of the floor to under its chain (`preview/hero.png`). 1,833 triangles.
- **A left hand too** (the user: "Make a left hand too"): the right mirrored by the generator (`build(pose,
  left=True)`), same pieces and bone names, same texture, `SkeletonHandLeft.bbmodel`; it passes the checks by itself.
- **The forearm is 1.27 times the hand** (`FOREARM_LONG` 11.5 to the hand's 9.06, a real arm's share; the user: "The
  skeleton hands model shouldn't be longer? Like have more arm into it."). At 7.3 it read as a hand on a stub. Every
  pose leans about the elbow's end (`ELBOW_AT`), which stays in its hole.
- **Materials**: the giant's bone, soul blue on the five claws and a shard floating over the BACK of the hand, iron (a
  broken shackle at the wrist with a hanging chain).
- **The palm is bare**: it comes down palm first on what it hits. The shard was in the palm, in the way of the blow (the
  user: "add it into the other side of the hand").
- **Real anatomy**: radius and ulna; two rows of wrist bones; a hand bone on each, arched across; three bones a finger.
  21 bones (`rig.json`). **A pose is a table of joint angles** (`POSES`): Claw (rest), Reach, Smash, Grab (unused: the
  ability is one hit with no grip).

### What the first renders taught (four rounds of my own before it was shown)

- **`chamfer_box` only nicks corners**: fingers of those read as a string of cubes. `bead` bevels every edge, and a
  bone's shaft ends in its head's own under face, so it flares into its head.
- **Every moving joint is a bead on the bone before it**, the next bone's foot inside it: closed at every angle.
- **A cuff that widens toward the hand is a flowerpot.** The shackle is a straight band with a rim each edge, bare bone
  over and under it.
- **A claw is a sleeve over the fingertip, wider than the bone**; started past the tip of a short last bone it read as a
  spear head on a stick.
- **The claw pose bends the knuckles BACK** and hooks the two joints past them; curling all three forward hid the claws.
- **A thumb's claw across the palm reads as part of what is in the palm**: the thumb swings out to the side.
- **A bone's shade runs along its own length** (`Part`'s `along`), so a finger reads the same in every pose.
- **Search a thumb by frame maths, not by building it**: a grid that built the whole hand per candidate never finished.

### What the user sent back (their words)

- "The 'index' of the hand goes throught the index claw.": the claw's sleeve reached into the joint's bead, and
  `crossings` skipped a bone and the one it hangs from, so it never looked. The last bone is longer (bone shows between
  joint and claw), the sleeve opens just under the tip, `crossings` never skips a claw.
- **A check that leaves out pairs "that meet by design" is asked which pairs those really are.** A finger bone and its
  bead meet by design; the claw on that bone and the same bead do not.

### Checks (the build fails on any of them, in every pose)

- Section 42's flicker and seated checks.
- **`crossings`**: pieces of different bones through each other (a bone and its parent, and the chain's links, left out;
  a claw or the shard never left out, 0.01 studs is through).
- **`sleeves`**: every corner of a last bone inside its claw is 0.04 studs inside it, and the bone's end is.

## 45. Bone spikes in the giant skeleton's style, five looks (the Lich's Corpse Lance)

The spike a pile of bones fires for Corpse Lance, with looks dealt so a volley is not one spike over and over.
`Assets/models/Abilities/BoneSpike/spike.py` (`preview` via `sheets.py`) on section 42's kit and colour map, from the
ability's picture (`Assets/ui/rendered/ability_corpse_lance.png`). In the game (section 48). Made again for the painted
look in section 114, which is what the game draws since 2026-12-16.

### What it is

- **A harpoon of bone**: tiers standing one in the next, barbs swept back, a long bare point (the end that hits), and a
  snapped hollow butt round the soul's marrow, the one glow, at the back where its caster sees it and a trail starts.
- **Five looks, one family** (`SPIKES`, a table of numbers a look): Lance, Tusk, Femur, Spine, Fork. 117 to 242
  triangles. Bones `Spike` and `Shard 1..4` (chips to throw off).
- **Its own light**: it flies any way up, so facet tones are baked against the spike's own back (+z), shade along its
  length.

### What its rounds taught (three of my own before it was shown)

- **As thin as the first numbers said, a spike is a toothpick.** What reads: a flat section (1.5 across, 0.9 deep),
  necks about half the next shoulder so each tier's undercut is a real step, barbs that wrap a corner of the section.
- **A barb is its tier's own shell peeled back** (`barb`): its root is the shoulder's own corners and its point carries
  the tier's slope on before lifting off. Placed by "so far out, so far back", a barb fell inside its tier's faces and
  flickered.
- **The kit leaves a face out on a few sample points**, so a face covered but for a sliver went too (a slit to look
  through). `unhide` asks every left-out face again with many points. Sections 42 and 44's models were not re-checked
  with it.
- **A knee is two knobs that swell past the shaft and end blunt**, a notch between; tapered lumps read as a trumpet.

## 46. Piles of bones in the giant skeleton's style, five of them (the Lich's)

What a body pulled under by the Grasp leaves, what the Doomsday guards fall into, and what Corpse Lance fires; "some
variants to not use the same one everytime ... optimized to have a lot in the map". `Assets/models/Abilities/BonePile/
pile.py` on section 42's kit and texture (skeleton, hand and piles share ONE). In the game (section 48).

```sh
python3 pile.py [preview]               # BonePiles.bbmodel, tex/, preview/*.png (views.py); fails on a check
python3 pile.py skull                   # the skull alone from every side
PILE_ONLY=cage python3 pile.py quick    # one pile while it is being laid
PILE_PIECES=1 python3 pile.py           # each pile's triangles piece by piece
```

### What it is

- **Bones and nothing else, five piles from one kit** (`PILES`): Throne, Cage, Logs, Totem (the tall one), Scrap (the
  small one). Turned, mirrored and at two sizes, five read as many more (`preview/field.png`).
- **The skull is a block head**: a cube braincase with its rim cut, two big sockets really sunk, a nose hole, a separate
  narrower jaw; from the giant the brow's dip, an ember low in each socket, ivory fangs closed like a zip. The holes are
  real: the block behind stops short, a dark slab lies on its front, bone stands round each hole on shared corners.
- **The glow is the pile's job shown**: a pile is a charge for Corpse Lance, so a stretch of spine carries soul spikes
  and the eyes burn. Nothing else glows; no iron.
- **Cheap on purpose**: 219 to 442 triangles a pile (`BUDGET` 480 fails the build), one material, nothing see-through or
  moving: one MeshPart on the shared texture. A face nobody sees (inside another piece, flat on the floor) is left out;
  a tooth is two triangles.

### How a pile is laid (`Pile`): nothing is placed in the air by hand

- **In the order things fell**: what lies on the floor first, what lies on that after.
- **`lay` rests a thigh bone**: it tips end over end only, so every tilt is tried and let down, and of those leaving its
  middle lowest the steepest is taken. **`sit` settles anything else**: let down, then tipped a step whichever way
  brings its middle lower until none does. `stand` only lets a part down.
- A part is built once and placed again and again (`keep`, `place`): a hull each try was too slow.

### Checks (the build fails on any of them)

- Section 42's flicker, seated and corners in a line.
- **`support`**: its middle must be over what it touches, and what it touches spread under it (one spot under the middle
  is a seesaw).
- **`crossings`**: two parts more than 0.09 into each other (exact clipping). Resting is 0.05.
- Nothing under the floor; the triangle budget.

### What the user sent back (their words)

"The skull looks bad, take inspiration from the giant skeleton and these references for an optimized look" (block
skulls); "some of the bones like 'Thigh Bone 4' ... are floating"; "I don't like the ground 'Heap', it doens't go with
the style we have". Each is a rule below.

### What that taught

- **A small skull in this style is a block**, as the block skulls every player knows; what makes it ours is what is on
  the block (brow, embers, fangs). Big simple sockets read; slits do not.
- **Nothing lies under a pile but the floor**: a mound is a lump of nothing in a style where every piece is a thing.
- **"Rests" is a check, not a look**: a bone 0.05 over the floor reads as floating in Blockbench. Traps: a step search
  stops on the bumps square shafts make rolling on square shafts (try every tilt); a part lying flat rises too little to
  tell from a balance (only a big first step may start a tip that gains nothing); test a touch for near, not for deep.
- A dark block as deep as the jaw is a black brick under the skull from behind: dark is a thin slab behind the teeth.

### The same five rebuilt on the pixel grid and painted (2026-12-16: passed by the user, uploaded, in the game; not playtested)

`BonePile/pixel/`: `parts.py` the parts and the piles, `piles_pixel.py` builds, checks, paints and writes
`BonePilesPixel.bbmodel` and `local/game.json` (which `Lich/export.py` reads), `game_views.py` before and after in ror,
`see_through.py` rays for holes, `lean.py` what is left to cut, `flat/` the flat piles as the game had them. 2,416
triangles (283 to 632 a pile; the flat ones 219 to 442), one 160 x 208 map, the giant skeleton's ramps, 8.0 a stud.
Model 83099556880632, colour 134405408286332, glow 117048532077020 (strength 1, tint 140, 164, 255: at 1.6 the
crystals burn to ice).

- **A small thing's parts are written in whole pixels, not painted as they were**: the flat skull was 11 pixels wide
  and a shaft 2.4. Each part keeps a frame its pixels are laid in, however it comes to rest.
- **A look is painted for one size**: Cage and Totem are built at 1.75 and written at their file's size, as a guard's
  piles are drawn 1.7 to 1.9 times it; so a guard leaves only those two (`bonePileFx`'s `CAUSES`).
- **Relief under half a pixel is paint**: the dark of the eyes, the mouth and a broken end are faces painted dark
  (`end=` in `parts.py`), not slabs on them: 64 triangles, and the slits round them closed.
- **Ribs that end in points are a spider's legs** once crystals stand over them: they close on a breastbone.
- **A bone is let down from above, so it catches on whatever is widest**: what leans on a lower thing is laid before the
  next thing lands on it. `hanging()` measures a seat by its patches' corners, not their middles.
- **The kit's `hull` at eps 1e-6 gives a turned block a face twice** (7 here): `parts.py` sets 1e-4 and the build fails
  on one.

## 47. A crystal skull cut as a gem, with a jaw that snaps (the Lich's Doom mark)

The skull over the toughest monster near a Lich (the Doom passive), after the passive's icon
(`Assets/ui/rendered/passive_doom.png`) in its violet, which every Lich icon wears. `Assets/models/Abilities/DoomSkull/
doom.py` (`preview`, `film`: a study of what its bones can do, not the game's motion) on section 42's kit. In the game
(section 48).

### What it is

- **The icon's skull in the bosses' flat blocks**, a chevron pointing down under it, apart. 703 triangles. Bones:
  `Root`, `Skull`, `Jaw` (`JAW_LIMIT` 24 degrees), `EyeL` / `EyeR` (the embers, to flare), `Chevron` (drops as the jaw
  opens).
- **Four materials on one 256 map**: crystal, teeth (paler), dark, ember. **The glow mask has a level a material**
  (`GLOW`: ember 1, teeth 0.2, crystal 0.18, dark 0), so the mark reads in a crowd and the eyes still lead.

### What the kit gained

- **`cut(planes)`: a gem is planes, not points.** Each solid is the inside of planes at chosen angles (`lean`), so every
  facet is flat and they come in tiers. A plane that only nicks a corner (under 0.02 square studs, or three corners in a
  line) is dropped. `Gem` takes the facets `cut` found (corners from planes are a hair off; a hull split them).
- **A convex piece's facets lean back more the higher they are** (brow 6, table 25, dome 50 degrees): a table steeper
  than the facet over it cannot be cut.
- **`facet()`: a tone a facet**, lit from above, darker to the sides and under, plus a step of its own by the way it
  looks, so two neighbours never read as one. By |x|, so the sides mirror.
- **`RELIEF`**: the face is section 42's frame of slabs on shared corners, each corner with its own lift, so a slab's
  front breaks into facets; the cheekbone's ridge stands proud, lit above and shaded below.

### What the first renders taught (my own rounds, before it was shown)

- **A brow built as a band over the sockets is a cap's brim** from three quarters. The brow is the forehead's own lower
  edge, its underside what shades the sockets.
- **A jaw as wide as the skull and an upper jaw standing out as a box read as a helmet.** The cheek comes down from the
  cheekbone's tip to the mouth's corner as one plate, the jaw's bars tuck behind it.
- **A cheekbone that is only its plate is a fin**: it sends an arch back along the skull's side over the hinge.
- **An ember on the socket's floor is hidden from below**, where players stand under a mark over a monster: it floats
  0.3 off the floor.
- **Teeth set back under the lip sit in a slot**: they stand nearly flush.
- **Dark with nothing behind it is a black plate from behind**: every piece of the mouth's dark has crystal behind it,
  stopping short of the dark's edge (level, it showed as a pale line).

### What the user sent back (their words)

- "Look at the giant skeleton teeth to make these ones better.": the icon's six square teeth in a grille were replaced
  by section 42's Fangs in crystal: jaws resting apart, lower row behind the upper and half a tooth along so they lock
  like a zip, no two alike, mirrored sides, canines longest, teeth paler and stained toward the root, dark behind.
- **The mouth's dark is in two halves, one a jaw**: on the skull a palate and a short curtain from its back; on the jaw
  a floor and a wall standing up BEHIND the curtain. As the jaw opens the wall leans back, its top over the curtain's
  foot; both go out past the canines.
- **Look at a mouth on a white ground too**: daylight through it is white on Blockbench's white and invisible on a dark
  render ground. That is how the slit was found.

### Checks (the build fails on any: shut, at a quarter, half and three quarters of the jaw's swing, and at its limit)

- Section 42's flicker, seated and corners in a line.
- **`crossings`** (the jaw in the skull or its fangs, anything in the chevron); **`shows_through`** (crystal straight
  ahead of every front corner of a socket's dark); **`inside_out`** (every face's corners go round the way it looks:
  Roblox draws one side, Blockbench and the pictures both).

### What is left

- How it faces (turned to each camera, or left to turn), arrives, moves to the next monster and breaks
  (PlanAbilities.md).

## 48. The Lich's models into the game (sections 42 and 44 to 47)

All five are `ReplicatedStorage.Models.Lich` (`Assets/models/Abilities/lich_models.rbxm`, mapped by Rojo in both project
files). `Assets/models/Abilities/Lich/README.md` is the chain and the layout.

- **Two ways in, by how a model moves.** The hand, spikes, piles and skull are a MeshPart a bone, moved by code
  (`export.py`, `to_fbx.py`, `upload.py`, `build_models.luau`: section 22's chain; each part has a `Pivot` at its bone's
  pivot, and `lichRigs.luau` holds the bones, the hand's poses and the skull's hinge: Animations.md 36). The giant
  skeleton is one skinned MeshPart on 55 bones with an Animator and uploaded clips (`upload_skeleton.py`,
  `add_skeleton.luau`; Animations.md 35 and 37).
- `build_models.luau` fails on any rigid MeshPart more than 0.01 studs off where and how big it was exported, or turned.
- **Set by the builders, never by hand in a model file**: the maps on a SurfaceAppearance (one Bone pair shared by
  skeleton, hand, spikes and piles; the skull its own), scenery settings (anchored, out of every query, no shadow), the
  attachments, the skeleton's Animator and its Model's pivot at the origin (no PrimaryPart: the game stands it by its
  pivot).
- **Sizes in a match** are picked by the code that draws them (VFX.md 67).
- **A rig whose axis map is a turn, not a mirror, must not reverse faces**: `build_rig.py` reversed every face because
  its map (-x, z, y) "mirrors", but that flips x and swaps y and z, two mirrors, a turn. The first upload looked in
  everywhere; only the game showed it ("the heads and others"). `build_rig.py` now fails on any face looking away from
  its block's middle. Clips key bones, not faces, so they were not uploaded again. ror draws one side as Roblox does.
- Open: the glow levels (Bone 0.5, skeleton 2.2, skull 1) and a blank-MeshPart count were never checked in a playtest.

## 49. A heart of glass in the pack's kit (the Witch's Healing Potion)

The bottle Potion Toss lobs: `Assets/models/Abilities/HealingPotion/make_healingpotion.py preview` on the Poison Flask's
kit (section 27) and the Double Axe's bevelled plate (section 38). In the game (section 52).

- **What heals carries a heart, not our skull** (the user: "differ from the usual skull in the weapons to something like
  a heart"). `HEART` is the mark (seven by six) for all the Witch's things. Here the belly IS the heart, so it says
  "health" by its outline in the hand, the air and on a card; the mark is also pressed in the cork's wax, stamped on the
  tag, set as a ruby in each side of the ring, and a bubble in the potion is a small heart.
- 176 triangles, 2 studs (the Poison Flask's length). Groups: `Body`, `Cork` (pops off as it breaks), `Tag`.
- **A new member of a family keeps the family's parts; its own shape is what differs** (the user: "look more the potion
  flask, it has wax on the cork, it also has a tag. More details in general"): red wax dripping over the cork (the
  flask's `DRIPS`), a paper tag on a string. Leaving them off so nothing covered the heart was sent back.
- **A tag on a face that carries the shape** hangs to one side, askew, its top under the potion's surface so the lobe
  over it still shows, plumb while the glass slopes away. Its string is a mesh (`ribbon`): it runs in three directions
  at once, which a turned cube cannot.
- **A flat outline is never a slab**: the heart thins from lobes to point and a bevel runs round both faces (`gem`), so
  it is a heart from the side too. Thickness runs straight end to end, keeping every face a plane.
- **The point of a centred outline is a pixel wide**: with the middle line down a pixel column, a single-corner point
  puts every slant corner half a pixel off the grid. The bevel closes that short edge (`cut_in`).
- **The potion is one picture carried round** (`potion`, asked where a pixel is on the heart): surface, bands and thread
  meet at every corner and run over the walls. A wall has its own picture as long as its edge; a bevel is a strip of one
  tone a row.
- **Paint my own eye sent back**: a rippling surface, a light swirl and two tones of empty glass read as noise and
  washed the heart pink; three tones a bevel read as icing. Now: a straight surface, four bands, a one-pixel thread, a
  one-tone bevel line; the lobes' tops empty rose glass so the heart stays one hue.
- **The ring's look is a table** (`RINGS`: gold in the file, iron, rose glass; `preview/rings.png`).

## 50. A broom in the pack's kit, its branch one bent mesh (the Witch's Broom)

The broom every Broom Ride body rides (Architecture.md, the Witch's: drawn ridden only; on the back it fought the guns carried there):
`Assets/models/Abilities/Broom/make_broom.py preview` (and `broom_preview.py`) on the Healing Potion's kit. In the game
(section 52).

- From the user's five pictures: a kinked branch with a glass heart charm under its tip, a straw ruff, a red collar with
  gold hearts, a plump brush. 370 triangles, 7.5 studs (a pixel 0.05 studs, the rifles').
- **No saddle** (the user: "Remove the little seat on the broom, I think a normal broom is better"). **A thing of the
  world a player knows keeps to what that thing has**; the charm, the collar and the paint are where it is ours.
- **The heart is the mark**: the charm is the potion's gem cut small (`make_healingpotion.gem`), the one thing that
  glows, in its own group `Charm` about its cord's tie so the game can let it swing.
- **A crooked branch is one mesh** (`handle_mesh`): a square section down a line of joints (`HANDLE`), each kink mitred,
  corners shared; its grain one picture tip to butt (`wood_pixel`). A stretch flaring between a square end and a mitred
  one has non-flat sides: two triangles each.
- **The branch is level under everything wound round it** (tie, grip), so those are plain boxes on the grid;
  `check_shape` holds each on a level stretch, clear of the kinks.
- **Straw ends are pyramids** (`tuft_mesh`). A foot is sunk an eighth of a unit: sunk a quarter, the face it stands in
  showed between the tufts as a dark grid from straight behind, the camera's side on the ride. That face is painted the
  straw's shade.
- **What my own eye sent back**: a ruff as a flared box with a dark mouth (a funnel); a brush swelling and narrowing in
  two stretches (a kite: it needs a short shoulder, a long belly and a taper); straw nicked on every row (brickwork: one
  row in three, far apart); a three-pixel mark in the cut end (two eyes); a branch thinner than the Lightning Staff's
  shaft at the game's sizes.
- **The collar's hearts** stand upright on its sides as it flies and point at the tip on top and underneath (upright to
  a camera behind the rider). `COLLARS` holds the looks (red with gold hearts in the file); gold vanishes beside straw.
- The generator holds the points the game reads (`MUZZLE`, `GRIP`, `SEAT`, `TRAIL`, `CHARM_PIVOT`).

## 51. A hollow pot that stands in the world, in the pack's kit (the Witch's Cauldron)

What the Witch plants: `Assets/models/Abilities/Cauldron/make_cauldron.py preview` on the Dice Cup's rings and bands
(section 31) with the potion's brew, gold and heart. From four reference cauldrons and "how you think it would best for
the style of the game". In the game (section 52).

### What it is

- **A fat cast-iron pot full of the Healing Potion's red brew, boiling over**, on four long splayed legs over a campfire
  of eight fat logs. **Red, not the references' green: green is poison here** (the Poison Flask, the Zombie). Iron with
  a violet cast, dark without being the Dice Cup's black.
- **The heart is the belt's buckle, front and back**: a ruby in a heart of gold over and under the belt; the belt is the
  potion's ring grown to a pot (studs and small ruby hearts by turns). A heart of foam on the brew, the ladle's end.
- **It stands UPRIGHT in the file (Y up)**: planted, never held, so it has no gun bake's reason to lie mouth to -X.
- 792 triangles, 128 x 256 texture, 2.75 units a stud. One stands a Witch, so its triangles are paid once, not 255
  times.
- **Groups with pivots**: `Body`, `Fire` (can be left off), `Brew`, `Bubble1` to `Bubble3` (they pop), `Ladle` (stirs
  about the pot's middle line); with the "ring" handles, `HandleL` and `HandleR`.

### What the user sent back (round 1)

1. **"The cauldron rings should be connected to the actual cauldron"**: rings in forks off the rim, clear of the pot,
   read as a thing beside it (memory `prop-parts-joined-and-chunky`). Both of the user's pictures are in the generator
   (`HANDLE_LOOK`, `preview/handles.png`): **"ear"** (in the file) a bar out of the rim's side, down and back into the
   shoulder, one bent mesh with both ends inside the pot; **"ring"** hanging in a clasp on the rim, a hair off the pot's
   side, a piece that swings.
2. **"The campfire should be more logs"** (five fat logs in a star, sawn ends out): now eight logs six pixels square in
   a star, each leant on the edge of a low eight-sided bed of coals, ringed ends looking out.
   - **The legs moved for it**: under the flat bottom they stood in the fire's way. They come out of the lower belly's
     four cut corners, splayed, the pot standing higher so the whole floor under it is the fire's; no log points within
     22 degrees of a leg.
   - **A log's tip is worked out, not set** (`settled`: the least pitch that clears the bed). `check_shape` fails a log
     that floats, is under the floor, crosses another (separating axes), is in a leg or reaches the pot.
   - **A log is built along Z and turned** (`rot=(pitch, yaw, 0)` about its outer end's foot): Blockbench turns about X
     first, so the pitch is about the log's own cross axis whichever way it points.

### What its rounds taught (three of my own before it was shown)

- **A pot is rounder than a cup**: the Dice Cup's proportions read as a square tray from above; corners two thirds of a
  side read round (never a regular octagon). Short belly and shoulder read as a casserole.
- **Eight even drips read as straps** (thin ones with beads as claw marks): five tongues, no two alike, unevenly spaced,
  rounded ends, only the longest beaded; a tongue on the rim's top is a puddle. The big ones on two cut corners (every
  three-quarter view sees them), none on the front (the heart's). Two tongues on neighbouring faces fan into a V: keep
  them a face apart.
- **A pale bubble is a marshmallow**: the brew is the potion's mid red, bubbles its lighter red with a pale cap and one
  glint, the foam heart the one pale thing. Rings of foam and specks were noise.
- **A mark on a surface seen from above is turned a quarter off the marks on the sides** (section 31): the foam heart
  points at a handle.
- **What is on top says what it is from afar**: the ladle's end is a red heart, the highest thing, over a crowd's heads.

### Generator facts this added

- **`Shape`**: the cup's `ring`, `band`, `cap` as a class with a frame, so a ring can lie in any plane and off the
  middle line; a painter gets the face's world normal for light from above. **`plate`**: an outline stood out along an
  axis (the hearts), its back a tone or the front's picture seen from behind.
- **A 45 degree slant runs through pixel middles**, so "is the middle inside" is a coin toss along it and came out
  different on the heart's two sides. `within` asks a hair toward the outline's middle.
- **A box is painted by each pixel's place on it** (`cube_rows`, from `bbrender.box_quads`): no table of which way each
  face's picture runs.

### Blockbench facts this added (5.0.5, through the MCP)

- `delete_offscreen_view` answered "onContextMenu is not defined" and the view was gone all the same (`list_views`).

## 52. The Witch's models into the game (sections 49 to 51): uploaded

The Healing Potion, the Broom and the Cauldron by the Lich's chain (section 48): `Assets/models/Abilities/Witch/` (its
README has the layout, axes and commands), `witch_models.rbxm` mapped as `ReplicatedStorage.Models.Witch` in both
project files, ids in `Witch/asset_ids.json`. One MeshPart a group with a `Pivot` at its origin; named attachments
(potion `Muzzle`, `Grip`; broom `Tip`, `Grip`, `Seat`, `Trail`; cauldron `Rim`, `Floor`, the brew's `Surface`). Each
keeps its file's axes in studs (potion cork to -X; broom tip to -X; cauldron +Y up on y = 0).

- **The export fails** unless every triangle, corner and UV matches Blockbench's; winding is checked (cube faces out,
  mesh faces in the file's order, every shared edge walked once each way) and a software draw from 60 directions finds
  no face seen from behind; the textures repaint to the pixel; every pivot is the generator's.
- **The maps**: the colour map is the file's texture with its clear gutters filled from the nearest painted texel (the
  first render had light seams along every box edge); the glow mask is each lit texel at its SHINE level, the tint the
  table's. The game sets Pixelated as it clones (`witchFx.Model`), never the file.
- **Sizes in a match** (VFX.md 70): potion 1.25x, cauldron 1.35x (its ladle's heart over a head), broom 0.8x.
- **Rojo's live sync made all 12 MeshParts blank** when the mapping was added to a running `rojo serve`, with no
  property written by hand. Writing an empty Folder to the file, waiting for Studio to empty it, and putting the real
  file back brought them in (section 22's trick). Do the same in any place whose first sync comes in blank.

## 53. A floating crown in the equipment kit (the Lich's class mark): uploaded and in the game

The crown floating over every Lich's head (now the Lich Crown cosmetic, Architecture.md, the Lich's), `blocky/make_crown.py` (`preview`:
`preview/crown/*.png` through `crown_preview.py`, the kit's renderer with the violet's glow laid over) on section 36's
kit at its pixel, as the horns and tail are.

- **The equipment kit, not the bosses' flat blocks** (the plan had said flat): what a player wears is in the worn pixel;
  the flat blocks are the Lich's summons'.
- **From the user's four pictures**: an eight-sided iron band, crests with violet stones, six bone tusks in iron clasps,
  the soul crystal floating over the front crest. 1,034 triangles, bore 1.31 studs (the head is 1.20).
- **Two groups**: `Crown` and `Crystal` (pivot its middle: bobs, turns, flares; `check_crystal` holds everything 0.3 off
  it at every height as it turns).
- **Made to float, so seen from under as much as over**: under its foot the wall is drawn in to a keel (a flat foot was
  one wide ring from below, a hat with no head), the crests hang under the band as points, the bore and top are drawn. A
  crest's point seen edge on is a peg: the side crests stop at the keel.
- **The tusks' points are the violet** (`TIP_GLOW`, the last 0.16): a glow on every point of the silhouette, seen from
  the match's camera behind, where the game lights a flame.

What its rounds taught (four of my own before it was shown):

- **Gold for everything but the wall read as a king's crown.** Iron for band, clasps, crests, blades; gold only as two
  lines round the outside and the bezels.
- **A chevron of a few pixels came out as two dots over a bar: a face.** At this pixel a small mark is drawn by hand or
  left out.
- **A tusk is toned a face at a time by its own sides** (`path.ups`, carried without twist), not per pixel by where it
  looks: that striped the bent tusks.
- **A floating crystal has no dark foot**: `faceted` darkens a stone where it is set; this one is set in nothing
  (`crystal_paint`). A lighter belt at its belly was a stripe.
- **A foot ring carried straight down a leaning path leaves its clasp**: every tusk's first stretch is straight up.

**Into the game**: `export_obj.py` writes its glow mask (`GLOWS`' `LichCrown`: the VIOLET ramp), `to_fbx.py`, `upload.py
LichCrown`, `build.sh` (`build_models.luau`'s `Violet`: strength 0.7, white tint), `fetch_meshes.py LichCrown`. Rojo
synced it with 0 blank MeshParts. **`EquipmentWearController/Crown` (VFX.md 72) reads where its points, middle and
crystal are from this file's numbers** (`Tune.POINTS`, `MIDDLE`, `CRYSTAL_*` from `check_crystal`): a change to the
tusks or the crystal is a change there too.

## 54. A skull on its own spine in the pack's kit, its jaw a piece that snaps (the Skull Staff): uploaded and in the game

**Its head is the Hood skull since 2026-12-23** (`SkullStaff/skull3/make_skullstaff3.py`, 2,000 triangles; `guns.py` reads it there by
its `folder`): everything under the head, the hinge, the muzzle, the grip and the pieces' names are this section's. The one before:
`SkullStaff/versions/before_skull3/`.

The Lich bundle's tier 4 Mythic: `GunSources/SkullStaff/make_skullstaff.py preview` (docstring: the parts), from the
user's six pictures and the Lich's things (section 53's iron, gold lines and violet points; section 42's brow, embers
and fangs). `hold/pose.py` plants it beside an R6 stand-in (`preview/hold.png`); `bake_check.py` runs the game's bake
and winding check dry. Data: `Data/Weapons/SkullStaff.luau` (Hold `"Skull"`, Spell `"Skulls"`, Bundle `"Lich"`).

- Two horns, a block skull under the Lich's circlet, its spine as the staff's upper half, ribs caging a floating
  crystal, a leather grip, a bone tusk foot. 1,558 triangles, 9 studs (a pixel 0.047), the skull as wide as a head.
- **It is carried on the grip and stands on the floor** (the user: "The handle is too low but I wanted the weapon to can
  almost touch the floor while it's held (by any class)"; memory `staff-stands-on-floor-giant-fangs`). The grip's middle
  is 2.39 studs over the tusk's point (`FOOT_AT`), an avatar's palm height at the hip. A body drawn off the floor (the
  Lich's glide 1.1, the broom 0.5) or bigger is the hold's to answer: place the staff by `FOOT_AT`, never by a fixed
  hand height. At the Lightning Staff's rest the foot leans into the right thigh, so it has its own `REST`. Open: the
  hold still places it by the palm at REST, not yet by `FOOT_AT` for a body the game lifts or grows.
- **Everything is given in pixels by where it is on the staff** (`box`) and a box face is painted by asking its painter
  per pixel (`cube_rows`, `KINDS`), so a mark is written once for front and back. Mesh makers: `ringed`, `sweep`,
  `plate`; two corners at one place are one vertex (`Mesh.vertex`), so a stretch ending in a point closes itself.
- **Its face looks toward +Z** (`FACE_LOOKS`): `buildGunTool`'s Handle has +X = the model's -Z and the Staff hold's rest
  turns +X back at its holder (`staffMotion.REST_FACE`), so a face on -Z would look at the player carrying it. Its
  holder sees the back, so the back carries the fissure, the second crest and the charge.
- **The jaw and fangs are the giant skeleton's** (the user: "check the teeth and jaw of the giant skeleton and make them
  better of the skull"): few and big fangs, each a taper then a point (`fang`, `FANG_WAIST`), ivory stained at the root,
  each lower fang under a gap of the upper row so shut they lock like a zip (`check_zip`). Plain pyramids on a flat bar
  with the lower row hidden were sent back.
- **The jaw is one bar from joint to joint, the chin's corners in it** (the user: "'jaw_bar_right' and left doesn't seem
  to connect correctly to 'chin'"): two tipped bars ending in a chin of its own shape cross at an angle, which shows
  side on however well buried. `jaw` is ONE level `sweep` round the front; `chin` is a wedge whose top corners are in
  the bar (`check_seats`), cut from the bar's numbers (`CHIN` from `JAW_ROWS`, `FACE`).
- **The lower jaw comes as far forward as the upper** ("the jaw / chin seems to be a little bit back"), and **the nose
  hole is the giant's** ("yours is just a square hole": narrow between the sockets, widening down). The face's front
  boxes became one plate cut to an outline (`face`), sockets and nose notches in it.
- **Dark behind the fangs**: a violet gullet put the fangs on a glow ("WWW"). The mouth is dark with one light deep in
  the gullet, in dull tones (`GULLET`) the mask takes at full: dark at rest, a furnace when a cast's heat raises the
  mask.
- **The jaw is open behind, as a real one is**: a tray across the rami swung back onto the spine at 24 degrees; with the
  neck standing in the U it opens 30 (`JAW_OPEN`). `check_jaw` turns points all over the jaw half and all the way and
  fails one in the body. The hinge sits a pixel up inside the cheeks (`JAW_PIVOT`) so no gap opens.
- **What the game's bake reads** (`bake_check.py`'s `ENTRY` is `guns.py`'s entry): `Jaw` (`turn` 30 about `y`; the build
  writes its `Pivot` with X the hinge's axis), `Spin` (the crystal), `charge_cells` (the light climbing the spine into
  the skull), `shine`, `MUZZLE` between the fangs. **The dead discs are their own dull tones (`DEAD`), out of the
  mask**: lit by the cast's heat they would read as charge. `SkullStaffController` turns the jaw (Animations.md 42).
- **Blockbench clips**: `cast` snaps the jaw, `soul` turns the crystal. **An animated Y turn runs against the model's,
  as X does** (`TURN_SIGN`).

What its rounds taught (five of my own before it was shown):

- **Beside the Double Axe the first build was a thin staff with a small head**: the head grew.
- **A skull's side is its biggest face and was a blank slab**: a cheekbone arch a pixel proud, a hollow painted at the
  temple, an ear hole, fangs down the upper jaw's side so the gap between the jaws is not an empty window.
- **A crack with hairs off both sides of one pixel is an X** (a stitch): the fissure is one stepped line, a hair leaving
  only at a bend, one side each.
- **An ember drawn as a bright pixel with four neighbours is a plus** (Textures.md: a first-aid cross): a short slant up
  and out, as the brow runs.
- **A plate standing a pixel off what it is on shows a gap edge on**: crests go through the band, backs on the skull;
  the brow is flush with the skull's sides.
- **A seat is checked where the turn puts it**: `check_seats` turns the root's corners first (a rib's root left its wing
  after its drop, a horn's leaned out of the skull).
- Back fit measured; store icon from the generator's own render (`Assets/ui/store/guns/skull_staff.png`). Played at the
  Lobby's range (VFX.md 74). Not seen in the Game place.

## 55. A harpoon gun of ours in the pack's kit, its reel one turned mesh (the Harpoon Gun): uploaded and in the game

Tier 4 Epic, the Arsenal Bundle's: `GunSources/HarpoonGun/make_harpoongun.py preview` (docstring: every part and why),
`hold/check.sh` the hold on a stand-in. Sections 18, 21 and 23 are the method.

### What it is

- No pack holds one, so its parts are the real thing's (the user's five pictures); nothing on it is a mechanism of mine.
  6.0 studs (0.197 a unit). Groups `Body`, `Reel`, `Harpoon`.
- **The head is two crossed blades** (each the Double Axe's `wedge`) in a brass ferrule: a flat head is a sliver from
  behind and above, where both cameras sit; crossed it is an arrowhead from every side (`preview/variants.png`). A thin
  swept barb has no room for the bevel and `wedge` fails ("flat crosses itself").
- **The reel is one closed mesh** (`lathe`: rings of eight corners at stations, a band between each two), square with
  corners cut (section 31). Every band's flats share one picture and its corners another, and the wound line has no
  light from above, so it looks the same however far it has turned (section 18).
- **The hanging line** is a zero-thickness plane in the `Harpoon` group, from the eye down under the muzzle into the
  wound line: it leaves with the harpoon.
- **Colours**: the pack's steels, brass, sea teal (`SEA` through `ramp`, which makes any colour ramp a material for the
  pack's greys), and one bright thing, the red line.

### What the hold check changed (three rounds of my own, before it was shown)

- **Measure against a gun that is in the game.** `hold/clear.py` said the butt was 0.34 studs in the torso and the
  housing 0.15 in the head; on the Grenade Launcher's stand-in, an accepted Rifle hold, it says 0.30 and 0.18. A
  shouldered stock is IN the shoulder box that much: the target is that gun's numbers, not zero.
- **What stands over the barrel's line at the back is in the head**: a cover strip and a notch sight filled first
  person. The housing's top is the barrel's, the stock a row lower, and the gauge LIES on the housing, dial up.
- **Hands 1.3 studs apart** (section 23): the left closes under the tank a little behind its middle (`LEFT_X`); at its
  middle the left arm was at its limit.
- **About 1.35 studs of gun behind the right hand** (the M107 1.31, the Grenade Launcher 1.47); the first stock was
  1.62.

### Into the game (2026-12-06, on the user's word: "upload the harpoon gun model onto the game")

- **`guns.py` entry `Harpoon_Gun`**, every number off the generator's constants: `muzzle` `MUZZLE_AT`, no `port` (no
  casing), `keep_winding`, the muzzle ring hot (`HOT_CUBES`), grips from the generator's `grips`, and two pieces:
  `Harpoon` (a slide `HARPOON_SLIDE` ahead) and `Reel` (a turn about X through `REEL_PIVOT`). Both are posed by
  `Client/Utils/harpoonAction` from each shot's flight (Animations.md 41), never gunAction's fixed travels.
- **The flying harpoon is the gun's own piece**: harpoonFx clones the held tool's `Harpoon` body, 1.5 times its size in
  flight. Its points come from the piece's box in generator units (tip (-5, 0.375, 0), the line's eye (2, -0.375, 0)
  from its middle): a change of the harpoon's shape changes `PIECE_TIP` and `PIECE_EYE` in harpoonFx. The loop of line
  under its shaft flies with it as the line's knot.
- Checked: `tools/ree/guns.sh "Harpoon Gun"` (first person, muzzle under and right of the crosshair), `bodyposeall.sh`
  (shouldered, clear of the head), back fit, ror through a shot (`Assets/effects/harpoon/preview.sh gun`). Its mask is
  the pack's heat on the muzzle ring only.

## 56. A break-action flare gun of ours in the pack's kit, its barrel one hollow turned mesh (the Flare Gun): uploaded and in the game

Tier 3's Epic on Gems: `Assets/models/GunSources/FlareGun/make_flaregun.py` (its docstring has every part and why).
Sections 18, 21, 23, 31 and 55 are the method; this is what a hollow barrel that breaks open added. Asset ids are in
`GunSources/BlockyPack/asset_ids.json`, as every gun's.

```sh
cd Assets/models/GunSources/FlareGun
python3 make_flaregun.py preview   # FlareGun.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                      # preview/hold_third.png, hold_first.png, and what is inside the head and torso
```

- **No pack holds a flare gun**, so its parts are the real thing's, off the user's two pictures (an orange plastic one,
  a brass one broken open). Nothing on it is a mechanism of mine. Safety orange where the real one is plastic, the
  pack's black on what the hand works, brass on metal, one glow (the flare's star).
- **The barrel is one closed mesh, hollow end to end** (`turned_mesh`: rings of eight corners at stations along its
  line, walked outside from the muzzle back and inside from the breech forward), square with its corners cut a sixth
  (section 31). Facets that look the same way share one picture, so it is lit from above and alike on both sides.
- **The flare is a shell seated in the bore**: shut, only its star shows down the muzzle; open, its base fills the
  chamber; with the shell gone the eye sees through the barrel.
- **The hinge is the real one's** (a bar under the barrel, a cheek either side, a pin through all three). `check_break`
  drops the barrel in 5 degree steps to `BREAK_TURN` (35) and fails on any corner of what moves inside the frame or bar.
- **The grip is one mesh cut to a bird's head** (the Electric Guitar's `slab`), every edge level, upright, 1 in 1 or 1
  in 2. The hammer's foot is sunk 0.75 so it stays in the frame at rest and tipped.
- Hold (Pistol): `hold/check.sh` printed 0.245 and 0.380 off the grips, against 0.25 to 0.50 for guns in the game.

### Generator facts this added

- **A wall that widens looks back along the way it widens**, inside and out: a face's `toward` is (-rise / run, out)
  whichever way the profile is walked (with the sign from the walk the bell's inside was wound wrong; `check_closed`
  named it).
- **A stretch shows only where the tones change**: a turned picture may be drawn up to a tenth off its true size unless
  it is one tone that way.
- **Nested groups**: `write_model` writes `Flare` inside `Break` (`NESTED`), and a clip keys the shell's slide in the
  barrel's frame, so it goes down the bore at any angle. **A posed copy turns a box about a pin by moving its origin**
  (`swung`).
- The formatter rewrites the file on save: a traceback's line numbers are the formatted file's.

### Into the game

```sh
cd Assets/models/GunSources/BlockyPack
python3 bake.py Flare_Gun            # 480 triangles (Body 166, Tube 196, Shell 76, Hammer 26, Lanyard 16), maps 128 x 74
python3 check_winding.py             # 0 findings
blender -b --factory-startup --python export.py -- FlareGun
python3 upload.py FlareGun
./build.sh FlareGun                  # Assets/models/Guns/Epic/FlareGun.rbxm
```

- **Pieces named outside gunAction's own** (`GunsCore.PIECES`): `Hammer` is gunAction's; `Tube` (turn 35 about z through
  the pin), `Shell` (slide `FLARE_SLIDE` back) and `Lanyard` (turn 30 about its stem) are posed together by
  `Client/Utils/flareAction` (Animations.md 43). A `Break` or `Barrel` name would have had gunAction move them too. The
  generator's nesting does not reach the game (each piece hangs off the Handle), so flareAction composes the shell's
  slide with the barrel's drop.
- **Its mask is the star**, tint (255, 150, 70); no barrel heat. `muzzle` is the bell's mouth, `port` the open chamber
  (flareFx throws the spent case from it).
- Played at the range: the barrel drops 39 degrees with its overshoot, the ring swings 14. Open: the hammer read 12.7
  degrees there against its baked 25 (most likely the probe sampling a 0.12 s peak); not looked into.

## 57. A statue that crouches and wakes, built to be drawn many times (the Gargoyle's Stone Ward): uploaded and in the game (Animations.md section 44)

The Gargoyle class's statue: a gargoyle crouched on a plinth, which the game stands as a barricade and wakes for
Awakening. **It is the same model from the moment it lands to the moment it is destroyed** (the user: "remove the ones
with Cracks, we will not having that"): the looks of damage are gone with their code.
`Assets/models/Abilities/Gargoyle/gargoyle.py` on the giant skeleton's kit (section 42), from the user's pictures of
crouched gargoyles on pillars. Its rig and thirteen clips are `anim/` beside it (Animations.md section 44; ids in
`fbx/ids.json` and `GargoyleCore`).

```sh
cd Assets/models/Abilities/Gargoyle
python3 gargoyle.py            # Gargoyle.bbmodel (the statue whole), tex/ (colour and glow maps), rig.json (18 bones);
                               # prints every pose's numbers, exits 1 on flicker, a point not in its seat, a face
                               # with three corners in a line or a piece that changes shape with the pose
python3 gargoyle.py preview    # the same, GargoyleLooks.bbmodel and preview/*.png (views.py: no Blockbench needed)
python3 gargoyle.py looks      # GargoyleLooks.bbmodel alone
python3 gargoyle.py lean       # the lean wings (below): counts and preview/wings_full_and_lean.png only
```

### What it is

- **The bosses' look** in five materials on one 256 map: a cool grey stone, a darker slate (plinth, wing skin), a pale
  stone on everything that ends in a point, dark in sockets and mouth, and ONE glow, amber (violet is the Lich's, red
  the Witch's, green the Mandrake's): the eyes, the throat, the **Stone Heart** (a cut gem in the breastbone: the
  passive's name), the ward stone in each face of the pedestal, the wrists.
- 12.1 studs tall, 8.9 across its mantled wings, 18.6 awake, on a pedestal 4 x 4 (two nav cells a side).
- **The crouch**: knees out wide and low, so the arms come down INSIDE the legs; each hand's fingers closed over the
  slab's front edge; the head forward and down; the wings mantled; the tail in one curve down behind the shaft.

### Built to be drawn many times (the user's, round 2)

"It can lag a lot the game if the player has 100 of them ... make sure it's the most optimized it can be." Round 1 was
73 bones (a bone for every chip, crack group and glow) and 3,625 triangles, a MeshPart a bone. Now: **18 bones, 2,191
triangles, one skinned mesh.**

- **One skinned mesh a statue, every piece rigid on one bone**: one draw a statue, standing or moving.
- **Nothing is a bone that does not have to move**: `Root` (carries the plinth, which stays when the gargoyle leaves
  it), `Body` (hips to neck, one stack), `Head`, `Jaw`, `UpperArm`, `Forearm` (the hand is the forearm's), `Thigh`,
  `Shin` (the foot is the shin's), `Wing` (arm and forearm, one bar), `WingHand` (the fingers and skin, one rigid fan
  turning at the wrist), `Tail1`, `Tail2`.
- **No bone a chip, and no damage on the model at all.** What a statue's health shows is the game's to draw (an effect,
  a bar), not the model's.
- **One glow level a statue**: eyes, throat, heart, ward stones and wrists are one emissive mask, raised for Shatter's
  tell and Awakening. A bone a glow bought nothing.
- **Triangles**: no chamfered knobs (one was 44 triangles), four-sided bars for tail and wing arms, a tooth of three
  faces, a spike of four, one layer of skin a wing.
- **A limit is still needed** (the user's point; later "we will have max 32 of them"): this makes a statue cheap, not
  100 free. Every awake statue is 18 bones written; the number is to be measured in the engine (open, as is its size in
  a match).

### Connected (the user's, round 2)

"Wing Arm L/R doesn't seem connected to Chest. Horn L/R doesn't seem connected to Brow and Skull ... Fix everything."
Round 1's pieces were blocks pushed into each other: a bar out of a face at no edge of it. A piece joins in one of three
ways, and nothing else:

- **Shared corners.** A face is laid out on named corners on one plane (the socket's four, the brow's ends, the cheek's
  tip, the upper jaw's edge): brow, socket, snout, upper jaw and cheek bone each take their corners from the same names
  (section 42). The snout's foot is the upper jaw's own top edge and front corners, its underside in the jaw's top plane
  (`lip`). A torso, a limb, the plinth and the tail are `stack`s: each stretch built from the last one's ring.
- **A whole face.** A horn stands on the whole top of a root, which is a block from the brow's end up the skull's side;
  an ear's foot is the skull's whole side face; a finger leaves the hand's front face and its claw is its whole end; the
  shoulder's and knee's spikes stand on the whole cap of their stack; the wing's hook and the tail's spade continue the
  last ring of their bar.
- **A socket or a knob where a bone turns in another.** The wing's arm in a boss on the back, the tail in a collar drawn
  out of the hips' back corners, the forearm and shin in the flared end of the bone above, the jaw on a post up into the
  skull each side, the fingers in a hub.
- Small points on a big face (the back's spikes, the elbow's, the heart) stand IN it, as the bosses' crystals do.

### Round 3: the wings, the poses, the pedestal (the user's)

- **"The wings open like this in a gargoyle?"** Round 2's open wing was two hand fans on sticks. A bat's wing (looked
  up) is skin from the fingers ALL THE WAY BACK to the body: in front of the elbow from shoulder to wrist, between the
  fingers, and behind the arm from the last finger to the flank, the biggest part. The `Wing` bone carries the arm's
  skin (`ARM_SKIN`), `WingHand` the fingers and the skin between them; spread it is one sail to the body.
- **A pose may only move bones, and the build proves it** (`bent`): round 2's `Wing` was drawn with one elbow angle
  perched and another awake. Every look's pieces are compared with the rest pose's in their own bone's frame, corner for
  corner; the build fails on a piece that changes shape. The elbow's bend is one number (`ELBOW`).
- **"Make the statue have different positions ... only tiny changes"**: `VARIANTS`, three more perched poses, each
  `Perched` with a few numbers changed (head and jaw, a lean and turn of 3 degrees at most, wing lift, tail turn). Poses
  of the same mesh cost nothing; the hands and feet stay put (each elbow and knee is found again).
- **"The pillar needs some work, nice art in it"**: a stack of foot, step, cut-cornered shaft, moulding, flare and slab;
  a **niche** on each face of the shaft with a **ward stone** of amber in it (the statue shows whose it is from every
  side, the back too, which its owner sees); a pale talon gripping each corner of the foot.
- **"The 'Keystone Front' and the others are not placed right ... the 'Niche' are going through them"** (round 4): the
  keystone was narrower than the arch's point. It is a wedge wider at its top, the rafters END inside it. **What caps a
  point covers the whole point.**
- **"The tail goes from one direction to another too fast"**: one bar along one curve of nine points (`TAIL_PATH`, no
  bend over about 28 degrees), mitred at each (`rings_along`, which carries its `up` round the bends so it never
  twists).
- **"Look at the teeth of the giant skeleton"**: the skeleton's way (section 42), left and right exact mirrors
  (`teeth`). The lower jaw is pushed out past the upper (an underbite), so its tusks stand OUTSIDE the lip: sunk in the
  jaw's footprint they went up into the upper jaw unseen.

### Round 6: the wings, after the players' own (the user's)

"Make the gargoyle statue wings better with the reference of the gargoyle class wings that we made for the player. But
make sure to still leave the gargoyle statue optimized." Section 62's look (four fingers, claws, a cornerwise wrist with
amber, scalloped hems) is taken over whole; its joints are not.

- **No joint a finger.** The statue keeps two bones a wing (`Wing`, `WingHand`), **their pivots and rest frames
  untouched**, so the rig is still 18 bones and every clip plays as uploaded (`garg_clips.py measure`). The hand is one
  rigid fan.
- **A scallop is two facets**: flat colour cannot carry painted folds, so each dip of a hem is 0.1 behind its skin's
  plane (`BILLOW`) and the two halves shade apart.
- **Ribs proud of the skin on both sides**: skin on the back of the fingers left the fan a blank sheet from behind
  (where the owner stands). The skin is in the middle of a slat's thickness.
- **Fingers that start in one block overlap there** and their faces met in one plane (flicker): each slat has its own
  thickness at the wrist (`ROOT_THICK`), the leading one outermost, as a fan's ribs lie at its pin.
- **Buried ends in another bone's piece are not culled by `cull_hidden`**: `cull_in_wrist` leaves out a hand face inside
  the wrist and near enough the hand's pivot to stay inside however the hand turns.
- **Crumble and CrumbleAir are simulated on the pieces' own shapes** (`fall_apart`), so a new wing mesh means baking and
  uploading those two clips again; the other eleven came out identical. In the Lobby,
  Game and AFK places (the AFK one checked 2026-12-11).
- **The cards (`AbilityPicture`) frame on parts' boxes, never the skinned pose**: Shatter's thrown-open wings ran 1.6
  studs off its card, so an unseen bar from wingtip to wingtip is framed with it (`REACH`).
- **How lean** (the user: "this is the most optimized that it can be?"): in bones, draws and glows, yes (18, one, one).
  `gargoyle.py lean` builds wings 232 triangles lighter: 6-7% of a statue's pixels differ at a match's sizes, all edges;
  over 32 statues 7,400 of 70,100 triangles. For the user to pick; the full build is in the game. A sheet's thin edges
  are kept: a sheet with no edge is open seen edge on.
- **Left out, for the user to ask for: a fan that really folds.** On rigid pieces it is a bone a finger (24 bones, every
  clip authored again); skinned weights between `Wing` and `WingHand` would break "every piece rigid on one bone".

### A pixel-painted variant, in the game since 2026-12-12

`pixel/gargoyle_pixel.py` (run in Blender on `Gargoyle.blend`, which it never saves): the bosses' paint at 8 pixels
a stud in the ramps the Gargoyle's worn wings, horns and tail already wear. First painted on the flat statue's own
shape, 18 bones and 2,191 triangles (kept whole in `pixel/full/`), then, on the user's "optimize the gargoyle model
the most you can and take out all the bones we don't really need that much", **leaned for its paint and cut: 1,847
triangles on 17 bones, its map 128 x 212** where the flat one is 256 x 256.

- **This file's `PAINTED` switch** (off, the flat statue builds as it always has) leaves out what stands a pixel of
  the painted map or less proud, and hands the left-out blocks to the painter as `DECALS`: a niche's frame and dark
  back, the eye sockets, the mouth's roof and floor are paint; the wing fingers lose their knuckle rings and their
  claws' waists, the wrists their drawn-in ends, the plinth the notch over its moulding. `MERGE` gives a cut bone's
  pieces to its host, so the faces between them are culled as one piece's.
- **17 bones: the tail is one piece** (`pixel/cut_bones.py`), turned each frame about its joint to fit where its two
  pieces were; the thirteen clips are made again from `anim/garg_clips.py`'s own poses, the two Crumbles simulated
  again. No bone is free on this rig (every other piece moves 2 studs or more against its parent); the jaw is the
  next cheapest and was kept, because it is the roar.

`pixel/GargoylePixel.bbmodel` for Blockbench, `preview/pixel/` for the pictures and the films. Method, numbers,
what was put back and the game step: Textures.md section 4's last two sub-headings.

### How it is built, and its checks

- **A pose is a table** (`POSES`): where the body is and how it leans and turns, where the wrists and ankles go (`bend`
  finds each elbow and knee), the wings' angles in their own plane, the tail's two turns. `Perched` is baked in;
  `VARIANTS` are its siblings; `Awake` (reared up, wings wide, jaw dropped) proves the pieces hold together.
- **What is rigid on a bone lies on it as it does perched** (`REST`, `TAIL_LOCAL`). A pose that moves the hips keeps the
  feet flat only if the shins keep their direction: the awake hips are worked out from the rest knee.
- **`Sized`**: a frame that also grows its points. **`part`**: a sided piece is written once and built for a side with
  its x turned over in its OWN frame, so the head can turn and both sides still mirror.
- Fails the build, in all five poses: flicker, a point's foot not in its seat, a face with three corners in a line, a
  piece that changes shape with the pose (`bent`). Printed for each pose: triangles by bone and material, and
  `crossings` (pieces of different bones through each other).

### What the rounds taught

- **A thing a player places many of is designed as one skinned mesh from the start**: count its bones against what must
  move before modelling a piece, and ask whether it shows damage at all before building that (three rounds carried chips
  and cracks the user then took out).
- **"Rigid on a bone" is checked, not meant**: build every pose and compare each bone's pieces with the rest pose's. Two
  cheats got through two rounds of pictures.
- **A wing is looked up before it is drawn** (section 42's rule for joints): its skin runs to the body.
- **Variety is poses, not models**, for anything drawn many times.
- **A row of identical claws along an edge is a comb.** A grip reads as the fingers folded over the edge, a short claw
  under it, a gap between the hands, the feet elsewhere.
- **A deep crouch with the knees up puts the legs through the arms**: knees out wide and low, arms nearly straight;
  found with the crossing list, not by eye.
- A table of teeth reordered by guessing at its tuples' types put every front tooth on its side: build each row with its
  own fields.

### The head made again (2026-12-23, in the game)

The class icon was "underwhelming compared to the others", and the fault was the statue's own face. Kit: `Assets/models/Abilities/Gargoyle/heads3/` (`BRIEF.md`, five heads, `./go.sh <Name>` builds one on the real
statue with every check). **The picked one is live as `../face.py`** on `../facekit.py`, put on the statue by `pixel/gargoyle_pixel.py` (`gargoyle.py`'s own head is the flat statue's now). 518 triangles for head and
jaw (352 before), the statue 2,013. The one before: `versions/before_head3/`.

- **Three rounds to find the level.** Fine speckled paint, cracks and 1,100 triangles: "overwhelming". 300 triangles of bare planes: "underwhelming, even beside the mandrake". Right: a SCULPTED face (sunk sockets, a
  brow that hangs, cheek planes, a lit mouth, few big teeth) at about 500, in clean level bands with nothing scattered. "Optimized" never meant the old part's own count.
- **Asked for variants of a thing in the game, one of them is the current one made better**: of nine heads shown, it was the one wanted ("try making better the current one").
- **What players also wear keeps its shape** (the statue's horns are the Stone Horns): `heads3/same_horns.py` compares corners. Its paint may change, and then the worn piece's follows.
- **A closed skin of named corners works on a kit of convex blocks**: each flat is a low pyramid whose point is inside and of which only the flat is drawn (`facekit.skin`). It winds the flats by itself: written by
  hand, half of them looked in and were painted dark where they should be lit. It stops on an edge with three flats. A hidden `core` holds the teeth's feet, and must never hide a skin's flat (it took the sockets'
  backs away and no check saw it: `heads3/holes.py`).
- **Light a head by its own frame**, not the world's: perched, it is bowed 16 degrees and its brow came out dark.
- **A fire in a mouth fills it back to the throat**: a plate of it stood alone, seen from the side.
- A new head shape moves only the two Crumbles (their pieces are simulated): those two clips are uploaded again, the other eleven are the same to the last key.
- **A picture may be painted finer than the game's model**: the class icon's head is the same mesh at 16 pixels a stud (`FINE=2`, `pixel/icon/`), as the other classes' models are drawn there; the statue stays at 8.
- **Crystals round a shield run in BEHIND it**: "the icon shards should not be seen how they finish".

## 58. The staff's own skull let loose, cut from the staff's numbers (the Skull Staff's flaming skull): uploaded and in the game

**The Hood skull since 2026-12-23** (`FlamingSkull/skull3/make_flamingskull3.py`, 420 triangles): the same pieces, hinge and 45 degrees.

What the Skull Staff shoots (VFX.md 74), until then 19 plain Parts made in code.
`Assets/models/GunSources/FlamingSkull/make_flamingskull.py`, in the BlockyGunz kit as the staff is (section 54). It
goes in as a gun goes (section 21; `guns.py`'s `FlamingSkull`) though it has no data file: its model is
`Models.Guns.Mythic.FlamingSkull` in all three places.

```sh
cd Assets/models/GunSources/FlamingSkull
python3 make_flamingskull.py preview   # FlamingSkull.bbmodel (the game's), every check, preview/*.png
python3 make_flamingskull.py full      # FlamingSkullFull.bbmodel: the first, heavier build, to compare
cd ../BlockyPack && python3 bake.py FlamingSkull   # 392 triangles; check_winding, export, upload, build as section 21
python3 tools/ree/gunmeshes.py 80180371692826 73672519124446   # from the repo root, its meshes for ror
```

- **It is the staff's head, not a new skull**: the generator loads `make_skullstaff.py` as a copy (`load_kit`) and takes
  its dome, face, sockets, jaw and fangs as they are. A change to the staff's head changes this one.
- **What a skull that flies alone needed**: no circlet; a **throat** under the braincase and a **mouth floor** (without
  the staff's neck daylight showed through the mouth); the **vent**, the throat's end plate cut open behind with fire
  painted burning inside (cut in, never painted on a flat block); two **horns swept back** along its flight; a **seam
  that burns** over the crown and down the back, forking once.
- **Every addition is on the side its caster sees**: a skull flies away from the camera, so its top and back are nearly
  all its caster sees, and from there a block skull is a box.
- **The jaw opens 45 degrees.** What may stand inside the jaw's U is worked out, not tried: anything nearer the hinge
  than the mouth floor is never touched at any opening (`check_jaw`: nine openings; `check_shut`).
- **It stands up in Blockbench and lies in the staff's frame in the file**: the bake takes `elements` and no group's
  turn, so `stand_up` puts the groups in one, `Skull`, turned -90 about Z. A nested group's turn is in its parent's
  frame.

### A projectile's budget (the user: "Is optimized enough to be a projectile? The one of the game was simpler")

The first build baked to 612 triangles, more than a zombie (section 7: capped at 500), for a thing a stud across of
which up to 60 fly at once (`skullFx`'s `MOST_SKULLS`): 36,700 triangles at 60. The game's (the user: "Go with the light
for everything") is 392 (23,500 at 60; the old Parts skull was 228 triangles but 19 parts moved a frame): plain-point
fangs (the staff's two-stage taper was a third of the first build), shorter horns, no side fangs or cheekbone bars. At a
skull's size on screen 25 studs away the two cannot be told apart (`preview/light.png`).

- **Count a projectile against what it flies beside before modelling it**: a zombie's cap, the rocket (44 triangles),
  and how many are out at once, never the model it came from (one in one hand).
- **Fewer parts is the other half**: 3 parts for 19 is a sixth of the writes a frame. Neither cost is measured in the
  engine yet.

### Into the game

- `Jaw` is a piece (turn 45 about y), `muzzle` the mouth, `port` its middle (the game places it by that).
- **`skullFx` copies it** (`readShape`, `copyMesh`, `pose`): a rig is the Body, the Jaw and an unseen `Core` (the
  braincase's box, which carries the fire, ribbon and light: emitters on the Body's box burned between the horns). The
  file lies as a gun does (crown toward -X, face +Z) and a rig faces -Z crown up: read once into the rig's frame. Its
  mask is held lit (`GLOW`, EmissiveStrength 6), no shadow. A place without the model draws the fire alone.
- **Sized by height**: 1.4 studs chin to crown as the Parts skull was; the Death's Head 3.8 times (`HEAD_SCALE`). Sized
  by the old skull's width it would have stood 6.6 studs tall. The Death's Head bursts into its two meshes.

What its own rounds taught:

- **A horn root inside the skull, leaning ahead, comes out the top once the horn leans back**: sink the root deeper
  (`check_seats` turns the root's corners first).
- **Two seams that cross are a sign** (a T from above); one line with one fork is a crack. **A straight diagonal is
  drawn, a crack wanders**: runs of two or three pixels between steps, two branches that differ.
- **A block added to close a gap is a blank slab from behind**, the view that matters: the throat got the vent. Fire in
  nested rectangles of tones is a target; in tongues of different heights it is fire, its palest tone low in the middle
  tongues only.
- **A jaw swung back reads as swung aside in a three-quarter view**: judge a hinge from the front and the side, and read
  its axis back as numbers.

Not checked: how it looks in the engine (the glow, `GLOW`; the window was not visible), and its cost there.

## 59. A present full of Gems, its lid and its bow pieces of their own (the plaza's free rewards gift): uploaded and in the game

What floats over the free rewards' pad (`FreeRewardsCore.GIFT`; `FreeRewardsController` turns and bobs it, and opens it
in the generator's `OPEN` pose while the screen is up): `Assets/models/Lobby/FreeRewards/make_gift.py` (its docstring
has the shape and paint), on the Cauldron's kit (section 51: `Shape`, `plate`). It replaced the gift of eleven blocks
`tools/lobby/free_rewards_pad.luau` built. Exported, uploaded and placed by `export.py`, `to_fbx.py`, `upload.py` beside
it (the Witch's chain, section 52: a MeshPart a group with its `Pivot`); ids in `asset_ids.json`.

```sh
cd Assets/models/Lobby/FreeRewards
python3 make_gift.py preview   # Gift.bbmodel (+ texture), the checks, preview/*.png
```

### What it is

- **The game's own picture of a free gift as a thing** (`Assets/ui/rendered/invite_gift.png`: a green present tied in
  gold, bursting with Gems; the pink gift is the daily reward's). Upright in the file (Y up), as the Cauldron.
- **A hollow box full to the brim with Gems**: eight tumbled round one big one on a dark bed, their light painted on the
  box's inside; shut, none of it shows.
- **The clasp is the mark**: a Gem cut like the Cauldron's ruby, in a gold gem where the ribbon crosses front and back.
  It says what is inside while the lid is shut. The paper carries the same gem as a print, tone on tone.
- **A real lid**: a hollow skirt over the box and its ribbon (a pixel of room all round), so the big Gem stands up into
  it. The box's ribbon runs to its rim under the lid, so nothing changes when the lid lifts.
- **The bow is turned an eighth off the ribbons**, so its loops and tails lie over the green paper, not gold on gold: a
  knot, two loops (each ONE mesh: a ring with a hole and a neck into the knot), two tails ending curled up and cut to a
  V.
- **Redrawn at the game's 8 pixels a stud on 2026-12-12** (section 90: `STUD` 2.0; the box 33 pixels across to 23,
  2.875 studs; the lid 37 to 27; 3.6 x 3.9 x 4.5 studs in all; 135 rows of the 128 x 256 texture used, 228 before).
  The numbers below are the first drawing's, at 11.
- 12 cubes and 19 meshes, 872 triangles, a 128 x 256 texture. At 2.75 units a stud the box is 3.0 studs, 4.5 tall with
  the bow. One stands in the lobby, so its triangles are paid once.
- **Pieces (groups, each with its pivot in `PIVOTS`)**: `Body`, `Lid` (about its skirt's mouth: lifts and tips), `LoopL`
  and `LoopR` (about where each leaves the knot: they flop), `Gems`, `Gem` (the big one, about its girdle: rises and
  spins).

### What its rounds taught (all my own, before it was shown)

- **Blockbench turns a mesh element about Z first and a cube about X first** (5.0.5, Generic format: `rotation.order` is
  `XYZ` on a Mesh, `ZYX` on a Cube and Group). Every generator and `bbrender` turned both the cube's way, the same thing
  while a mesh turns about one axis. The loops (lifted about X, then turned about Y) were the first turned about two: in
  Blockbench one dipped 2 units into the lid while every offline picture had it up. **A mesh's turn is written into its
  corners and the element left unturned** (`finished`), so every tool agrees; rotated corners keep nine decimals (at
  five a turned face is no longer flat). **Compare each mesh's bounds in the tab with the generator's
  (`m.mesh.localToWorld` over its vertices) after the first load**: file and tab matched part for part and the picture
  was still wrong.
- **A tipped piece leaves another through one face only if it is tipped about the middle of that face**: tipped about
  the knot's middle, a loop's neck came out through the knot's top as well as its side. That point is also its pivot.
- **A small printed mark is a different thing with every pixel**: five across with its top corners cut read as a plus or
  a clover, with a flat top as a heart (which means healing here, section 49). Seven across, top corners cut, its table
  a tone lighter, three rows down to a point, reads as a gem.
- **A dark seat painted under a jewel**: only the pixels wholly under the Gem. The soft shadow round it is another thing and stays, in whole pixels (section 135).
- **A bed painted as bright as what lies on it is a checkerboard**: the bed is the two darkest blues with a mid facet,
  the Gems on it the light ones; a Gem's facet is one tone by where it looks once tumbled, its top edge a tone lighter.
- **A ribbon that stops where the lid starts leaves a step when the lid lifts**: the lid is a pixel wider inside.
- **Tails on a knot go out through its faces, square**: a strip leaving a square knot at an angle comes out through a
  corner, and two cross. Turning the whole bow an eighth puts each through the middle of a face.

### Generator facts this added

- **`loop_mesh`**: two outlines on the pixel grid seen from the side (outside and hole), the bar 2 pixels on straights
  and 3 over root 2 on slants so every corner is on the grid; a face a stretch of each outline, the two edges sharing
  one picture of the loop from its side.
- **`tail_mesh`**: a strip from its side as two lines; its curl one slope, so top and underside bend at one crease; the
  V three triangles all sharing the V's point (no corner in the middle of an edge).
- **`check_hidden` knows hollow meshes as solids** (`SOLIDS`). `check_shape`: the lid over the box and ribbon and shut
  over the Gems; every Gem in the box, sunk in the bed, clear of the others; a loop's neck inside the knot's face and
  clear of the lid; a tail on the lid; the clasp in the middle of what shows. `check_marks` prints the clasp and paper.
- What a bake reads is in the generator (`PIVOTS`, `KEEP_WINDING`, `SHINE`: the Gems and their light inside alight in
  blue).

## 60. The champions' crowns, red, cyan and a grander purple (the #1 statues' crowns): uploaded and in the game

Over each leaderboard's #1 statue and worn by a board's #1 (`LeaderboardController/Crown`,
`Models.Equipment.ChampionCrown<Kills|Wave|Both>`, the cosmetics `KillsCrown`, `WaveCrown`, `GrandCrown`):
`Assets/models/Equipment/blocky/make_champion.py`, on section 36's kit, with the Lich crown's parts (section 53).

```sh
cd Assets/models/Equipment/blocky
python3 make_champion.py            # ChampionCrownKills / Wave / Both.bbmodel (+ textures), ChampionCrownOnBody.bbmodel; fails on a check
python3 make_champion.py preview    # the same, and preview/champion/*.png (champion_preview.py: the stones' glow laid over)
```

The look is the user's two pictures (`preview/champion/reference_*.png`: a tiara of tall cut gems in pointed frames,
crescent horns between them, a thorned band with an inlay). The user: "the tint of the crown for the waves should be
cyan and the one of the kills should be red and everything should go with them", and a purple one for #1 on both boards,
"its model should be cooler than the other ones".

- **Three crowns, each tinted all over** (`WAYS`): metal in the board's colour, stones the colour next to it so they
  part from the metal, inlay that colour near black. Three materials, each a ramp; the stones glow (their whole ramp is
  the mask).
- **Four sides alike, so a crown has no back** (it turns over the statue): a tall cut stone in a pointed frame on each
  broad side, a smaller one on each cut corner, a crescent horn out of each of the band's eight corners.
- **The stones are the crown's points**: a frame is a kite on the band's leaning face and leans out with it, so from the
  floor a player looks straight at the stones. **Each stone is cut on the frame's back too**: the far side's are seen
  through the crown.
- **The grand one** adds taller horns with a tine, taller spikes, a floating `Jewel` (the highest point) and four
  `Shards` round it, turning about the crown's middle line (`check_turning` holds them 0.5 clear at any turn and bob).
- **Kills and Wave are ONE mesh**, Wave's texture that one's colours changed one for one. The atlas packs by picture, so
  a second way painted from scratch lays out differently: **recolour, never repaint**; a way's ramps are as long as the
  first's and no colour is in two (`colours_of` fails the build).

### What its rounds taught

- **A face's pixels run along its first ring's edge** (`make_rex.Laid`). The band leans, so as one ring mesh every
  face's grid ran down its slanted end and a level row of paint was a staircase in Blockbench (the user: "some pixels
  seem to go in diagonal on parts that should not"; the offline renders hid it). Each side of the wall and each rim is
  its own mesh (`band_side`: a level ring at foot and top), **each a whole number of pixels tall up its lean** (`ROW`);
  `check_rows` fails a picture of another height or a grid off level.
- **A rim a pixel tall is one flat tone**; its top and underside faces carry the light.
- **`phy.octo(y, half, cut)`'s broad sides are `2 x (half - cut)` wide**: `cut` is what comes off each corner.
- **A horn on the band's corner is in the corner's frame**, behind the frames. `check_apart` (the kit's `overlap`) fails
  on 0.05; its negative numbers mean nothing.
- **A stone that glows is painted in the ramp's middle and below**: with the two palest tones on its upper facets it was
  half white under the glow.
- **A floating crystal of eight sides a tone apart by turns is a cone**: four sides, faces two tones apart by turns.
- **A pattern needs room**: a vine three rows tall along the inlay read as a checkerboard; a row of beads reads at any
  length.

## 61. A witch's hat after the Mage pack's hat (the Witch Hat cosmetic): uploaded 2026-12-07

The first cosmetic (`Data/Cosmetics/WitchHat`), `Assets/models/Equipment/blocky/make_witch_hat.py` on section 36's kit
round R6's round head (section 41). Ids in `Assets/models/Equipment/asset_ids.json`.

```sh
cd Assets/models/Equipment/blocky
python3 make_witch_hat.py            # WitchHat.bbmodel, WitchHatOnBody.bbmodel, its groups in attach.json; fails on a check
python3 make_witch_hat.py preview    # the same, and preview/witch_hat/*.png (witch_hat_preview.py)
```

The user, on a first plum take with the potion's heart (kept in `Equipment/old/witch_hat_plum_2026-12-06/`): "mostly
like the mage hat but in a witch fashion and black, without the heart theme of the witch class". **The heart is for her
healing things (the potion, the broom's charm, the Cauldron), not for what she wears.**

- **The Mage pack's hat, piece for piece** (`packs/fine/Mage*.bbmodel`'s `Helmet` group, rendered alone first), in a
  witch's fashion: black felt with a violet cast so its form shows, violet band and binding, gold piping, a buckle for
  the brooch, a curling cone to a gold ferrule and crescent moon, gem charms from the brim's wings, a bow on the band's
  back (what the match's camera sees). No heart: the night's things. `WitchHat_beside_mage.png` has both at one size.
- Groups `Hat`, `Charm Tip`, `Charm Left`, `Charm Right`, each charm's `pivot` in `attach.json` where its chain hangs.
  **Open: the charms' swing** (pendulums: gravity and a smoothed push on a spring, never a kick a frame) is not written;
  they hang still.
- **The brim is 24 flat slabs that share corners** (`brim_rings`, `slab`): four rings from the edge in, eight slabs
  between each two. **A ring's side edges hang lower by its own cut corner's share of the outline's droop**, so every
  slab is flat and no fold cuts one in two. The binding is a rolled edge two pixels thick (`ROLL`): a brim a pixel thick
  is a line from the front.
- **Each slab's first ring is its outer edge's, begun at a lower corner**, so its pixels run along the outline's edge on
  the sloped corners too (section 60's lesson), each strip a whole number of pixels wide as it lies (`inside`).
  `check_frame` fails a strip of another height or a grid off its edge.
- **The crown is closed round the head**: a drum with the head's bore, a lid over the head's top, each segment's foot
  sunk under the ledge of the one before by its own tilt (`SINK`).
- **What the user sent back (round 2)**:
  - "The last curve seems strange": stepped segments ending in a smooth bent tube. **A thing built in steps is steps to
    its end**: eight segments, each turned a little more than the last (12, 16, 20 ... 32 degrees), one curl that
    tightens, ending pointing down so ferrule, chain and moon are one line.
  - "The mage hats that you used as reference where this large from one axis?" No: I had read the Mage's wing wedges'
    `from` and `to` before their turn. **Measure a pack piece from its drawn corners** (`bbrender.load` and the
    triangles' bounds), never from `from` and `to`.
  - "I don't know if the pixels from the top should look that darkened": a flat ledge (a ring and a dot in one plane)
    has no middle for `stretch_faces` to wind away from, so half its faces looked down. The ledge's middle stands a
    quarter pixel over its rim (`PEAK`); `check_ledges` fails a ledge face looking down. Any flat round cap in the kit
    has this.
- A buckle's top in the drum top's plane flickered: no two faces in one plane.
- **Repaintable**: `PAINT` names Hat, Ribbon and Trim. **Key a slot on the tone it reads as, not its commonest**: the
  ribbon's commonest is its underside's dark `542b82`, and keyed there an orange ribbon came out peach.
- Not checked: the hat over a helmet, or with the horns or the Lich's crown.

## 62. Wings that fold as a fan, every piece rigid (the Gargoyle's class mark, now the Stone Wings cosmetic): uploaded and in the game

Stone wings (the user picked wings and sent six pictures: folded and spread demon wings, a thumb's claw on the wrist,
long clawed fingers, a scalloped torn hem). `Assets/models/Equipment/blocky/make_wings.py` on section 36's kit at its
pixel, as the Minotaur's horns and tail and the Lich's crown are, in the statue's stone, slate and pale stone (section
57) with the class's amber in one cut stone a wrist. Worn as the Stone Wings (Gargoyle Flight, the Gargoyle bundle's), moved
by `EquipmentWearController/Wings` (Animations.md 46).

```sh
cd Assets/models/Equipment/blocky
python3 make_wings.py            # GargoyleWings.bbmodel, GargoyleWingsOnBody.bbmodel, GargoyleWingsSpread.bbmodel,
                                 # attach.json (each group's pivot and axes); fails on the kit's checks, a bar or a
                                 # plug out of its joint, or a pose that puts a piece into anything (check_fan)
python3 make_wings.py preview    # and preview/wings/*.png (worn, every pose, wide open, the match's camera, close)
python3 make_wings.py look preview   # a round that does not pass yet: prints what fails and still draws it
python3 make_wings.py lean       # GargoyleWingsLean*.bbmodel (never attach.json): the lean build, not picked
python3 wings_preview.py film    # preview/wings/Wings_motion.mp4 and Wings_motion_frames.png (four minutes)
python3 wings_preview.py gun     # preview/wings/Wings_with_back_gun.png: a gun worn across the back under them
python3 wings_preview.py compare # full against lean, and the pixels that differ
```

### What it is

- **11 groups**: `Wing Roots` (a boss of stone on each shoulder blade, still), and a side `Wing` (upper arm out of the
  boss, elbow with spike, forearm, wrist with the thumb's claw and an amber stone each face, the arm's own skin) and
  `Finger 1` (leading) to `Finger 4`, each a slat of stone ending in a pale claw with a blade of skin off its trailing
  side. 46 meshes, 1,408 triangles.
- **Mantled** (as worn): the wrists beside the head's top, the thumbs' claws arching in over it, the fan to mid shin:
  5.7 studs across, its foot 2 studs behind the back. **Wide open**: 13 studs across.
- **The joints** (`joints()`, in `attach.json` as `pivot` and `axes`): the wing turns on the shoulder in the boss
  (`open` about the wing's own normal, then `sweep` about the upright); each finger turns on the wrist about the wing's
  normal. A positive pitch opens every joint on either side. `JOINT_LIMITS` and `POSES` (mantled, tucked, stirring,
  half, spread, raised, beat, glide, flinch) are the model's; the game's limits mirror them. A finger's turn is inside
  its wing's.

### A fan of rigid pieces: what folds has to slide

Nothing in a MeshPart stretches, and a wing goes from 170 degrees of skin to 30. So:

- **Every moving thing has a layer of its own through the wing's thickness** (`ARM`, `BAND`): the arm and its skin
  nearest the body, then a band a finger, the leading finger's outermost. A slat fills its band and its blade is the
  band's foot, so a blade passes over every finger behind it and over the arm at any angle, and no pose can put one
  piece through another. The wrist is a block through every layer: each slat and blade starts inside it.
- **A blade is as wide as the gap behind its finger wide open** (it ends on the leading half of the next slat), the last
  one over the arm's own skin (`arm_web` in the wing's plane, `shoulder_web` down to the body: two flat pieces sharing a
  crease, so the wing is skin from the first finger back to the body, section 57's lesson).
- **Folded, the fingers bunch on the leading edge and the blades stack**, each hem a little past the one over it. The
  overflow goes toward the spine, where a mantled wing's skin lies; `check_fan` keeps each wing its own side of the
  body's middle.
- **Which layer is outermost was the look**: with the trailing finger's band outermost, mantled showed three bare slats
  and almost no skin (a rake of claws); with the leading finger's outermost its blade lies over the rest and mantled
  reads as a draped wing with one bony edge. Open, every slat still shows from behind.
- **Four fingers, not three**: the blades must be narrower than the folded fan (about 40 degrees), or they stick out
  past the leading edge or across the body's middle.
- **The fan's plane leans and is toed** (`LEAN` 9, `TOE` 10): its foot stands further behind the body than its top, so
  the hanging fingers clear an arm swung back 35 degrees; the wrists stay behind an arm raised overhead.
- **A wing let down past level with its fingers wide reaches under the floor** (a finger is longer than the shoulder is
  high): `POSES` marks a beat's foot and the glide as poses for a body in the air.

### The kit gained

- **A mesh that lays its own pictures** (`make_rex.mesh_pictures` asks `e["pictures"]` first): a blade's faces that look
  one way share ONE picture laid along its finger (`plate_pictures`), so its pixels run level with the slat and a
  mirrored blade uses the right one's picture.
- A corner within 0.06 of a pixel's edge is put on it (`snapped`): the export pulls corners 0.02 in, and one 0.018 into
  a pixel read as bleeding (`export_obj.bleeds`).
- `check_faces` calls two nearly parallel faces one plane far from the model's middle (section 40): a claw's buried foot
  is drawn in so its sides are well off its slat's.

### Checked, and not

- Checked: the kit's seats, hidden faces and flicker (mantled, half, wide open); `check_buried`, `check_plugs` (every
  plug in its joint at every limit); `check_fan` (17 poses: nothing in the body with arms and legs swung 35 either way,
  the floor, the other wing or another group, no blade short).
- Not checked: the wings over a boss's set on the same back (the Spider Legs, the Fossil Plate); on a body bigger than
  an avatar.
- **A gun worn across the back in the lobby lies under the mantled wings and through their right root**
  (`Wings_with_back_gun.png`): what to do is the user's.

### How lean it is (the user: "this is the most optimized it can be?")

- **11 parts and 10 joints are the least a wing that folds finger by finger can have**; the Spider Legs are 15 parts and
  2,236 triangles, the Lich's crown 1,034.
- **The lean build** (984 triangles from 1,408: a slat one stretch with its knuckle painted, a stretch off each claw and
  spike, a hem of 5 steps for 7): 1.2 to 1.5% of pixels differ at the match's camera, 17% close on the fingers. Shown,
  not picked; the full build is in the game.
- **Not lean: the exported texture, 256 x 112**, the biggest of the worn models: `export_obj.islands` lays every quad's
  block of a shared picture again; laying it once is a change to the exporter.
- **One skinned mesh a pair would be one draw for 11**, but worn pieces are MeshParts on Pivots: a new path through the
  export, the wear controller and the painter. Not built.
- The cost a frame is the motion's: the joints are written only while they move.

### Into the game

The full build. Its amber is the glow mask (`export_obj.GLOWS` `GARGOYLE_AMBER`), `build_models.luau`'s `Amber` emissive
(0.8, a warm white), which the game pulses (VFX.md 78).

- `export_obj.py blocky/GargoyleWings.bbmodel`: 11 meshes (`WingRoots`, `WingRight` / `WingLeft`, `Finger1Right` to
  `Finger4Left`, each with pivot and axes); `to_fbx.py` with `EQUIPMENT_CULL=1`; `upload.py GargoyleWings`, `build.sh`,
  `fetch_meshes.py` (ids in `Assets/models/Equipment/asset_ids.json`). Read back: 11 MeshParts, none blank, 10 Pivots.

### What flying on them found about the model (Animations.md 46)

The motion code poses the model far past `POSES`, so its limits were measured again by `blocky/wings_flight_check.py`
(make_wings.py's own pieces, the game's joint order, the arms hung and held out for a gun). **Any pose the game asks for
runs `check_fan`'s `gaps` too**: it ran only on POSES.

- **The last finger opens to 58, not JOINT_LIMITS' 62.5.** Its blade ends 3 degrees past WEB_AT wide open, so 3 more and
  the arm's skin no longer meets it: the floor showed through in the game (the user's screenshot).
- **The shoulder opens to about 100 before the wing crosses the spine**, not 62: the old limit was the floor and a
  walk's swung arms, neither of which a hovering body has. At the hover's 1.4 a spread wing's claws come within half a
  stud of the floor at 72.
- **Forward, the root's place decides it**: the wing turns on a boss by the spine, so its sweep forward is held by the
  player's own arm (10 degrees, 16 to 22 once open past 50). A creature's wings that wrap forward turn at the outside of
  the body; these cannot, so the forward reach is the hand's.
- **The hand folds on the crease WEB_AT** (the line out of the wrist where the last finger's skin meets the arm's):
  about that line the two skins' edges part 0.06 studs at 60 degrees, against 1.5 and more about any other axis. Forward
  only, to 60 (the last claw then meets the leg). **A worn wing's fold for motion belongs in the generator's `joints()`
  next time**: a third joint a side, its axis the crease.

## 63. Every worn piece repaintable, glows and their tricks' effects too (the COLORS pass): no upload

Every piece of equipment, the Witch Hat, the champions' crowns and the class parts (cosmetics since the rework; a
cosmetic's glow that drives effects is named by `TCosmetic.Glow`) take the COLORS pass's swatches. Where the system
lives and each model's calls close this section; first, what a new worn model needs (eleven pieces in one day).

**A new piece or cosmetic, paintable from the start:**

- **Name its slots in its generator**: `PAINT` (a tuple, or a dict by model in a generator of several) of
  `kit.paint_slot(name, key tone, *ramps)` (`make_equipment.py`), main colour first (RANDOM's first pick is the main
  one), at most four (four rows fit above DONE at the phone's density), plain words for what a player sees as one thing
  (Metal, Plume, Trim; Bone, Wraps, Crystals). The key is the tone the slot reads as from the front, never its
  commonest. Data: `Colors = { ... }` in the same order on the piece (`TEquipment`) or cosmetic; a slot's place is its
  saved key, so never reorder one once the game is live.
- **No tone in two slots**: two ramps that share a tone are one slot (`paint_slot` takes several: the Hip Pack's belt
  cloth, satchel leather and sack share three tones and are one LEATHER). Better, give a new piece's ramps tones of
  their own from the start, so each material can be its own slot.
- **What keeps its colour is listed**: `PAINT_FIXED` (colours or whole ramps: a hole's dark, a socket, teeth and horns,
  which are their own lighter material). `paint_map.py` fails on any pixel in no slot and not fixed.
- **A glow is a slot** (the user's: painted glows and their effects): its ramp in `PAINT`, the generator says
  `PAINT_GLOWS` for the model (`paint_map.py` fails on a lit mask pixel in a slot otherwise), and the piece names it
  (`TEquipment.Glow = "Crystals"`). A glow's ramp is used by glowing pixels only, so it never shares a slot with a
  material. A dark pick glows dim: the mask multiplies the colour.
- **Its trick's effects follow the glow**: the trick runs its kit's calls inside the kit's
  `Painted(Local.GlowOf(character, trick), function() ... end)`. A new kit a trick uses needs: its effects authored in
  one colour family round one key colour (`KEY` at the top of the kit: the glow's own), `kitLayers.Painted` behind its
  `Painted`, `kitLayers.Carried` on its delayed beats, the kit's paint (`kit.Paint`) captured on anything it steps over
  later (a ride, a wave, a crack, a pooled soul or ray: set it round that step) and its lights and washes through
  `fxPaint.Color`. Pieces a trick keeps lit on the body (the Rex Legs' motes) are repainted with `fxPaint.Apply` when
  the paint changes. What moves is `ColorsCore.Shift`'s window (within 15 to 30 degrees of the key's hue, bright or
  clearly coloured): check a new kit's own colours against it as was done for the first kits (every glow and shade of
  the family within 12 degrees, bone and dust 55 or more away) before trusting it.
- **Upload, then map**: `paint_map.py <export folder> <generator>` reads the export, so it must be what was uploaded:
  download the Image (`tools/studio_mcp.py`'s `download_asset`) and compare it pixel for pixel when in doubt. Run it
  after every upload of the texture.
- **Look before showing**: `paint_preview.py <generator> <out> '<sets>' [model]` in a dozen sets, dark slots against a
  light swatch and light against a dark; `tools/ree/lookpaint.sh` for the wave on the real meshes; a trick's effects
  with `PAINT=<hex>` on its kit's film (`Assets/effects/tyrant/preview.sh`, `brood/preview_motion.sh` with an `OUT`,
  `accessories/preview_motion.sh`; each stub `EquipmentWearController` answers `GlowOf` from the mounted
  `PreviewPaint`); the screen with the `PieceColors` / `PaintPiece` story moments and `sweep.py Equipment` (it caught a
  look with fewer slots than the most asking its hidden rows for a colour).

**Engine facts kept here too**: a painting is an EditableImage drawn 4x, never Pixelated; the mask is loaded once a
model as one more; the worst case is 38.6 MiB of about 78 (26 looks of the Spider Legs' 256 x 80): recount
(`EquipmentWearController`'s Tune) for a texture past 256 x 80. A trick's glow is written to whatever appearance its
handle wears (`EquipmentTricksController/Local` keys glows by handle, `lookPaint` hands the strength over at a swap).
The MCP's `screen_capture` drew no 3D in a playtest's ViewportFrame: read a painting's pixels back from
`SurfaceAppearance.ColorMapContent.Object` instead, and look by eye.

**Where the system lives** (one line each; Architecture.md, EquipmentService, has the rest): the pass is game pass
2108415804 (`EGamePasses.Colors`, 199 Robux); `ColorsCore` holds the 32 swatches (the wire's id is the place in the
list: append only; `SHOWN` is the grid's order, by hue), `Ramp`, `Harmony` (RANDOM's sets), `IsPlain`, `IsValid`;
`EquipmentCore.ColorSlotsOf` / `PaintOf` read a look's slots from `TCosmetic.Colors` or a piece's `TEquipment.Colors`;
`EquipmentService`'s `Equipment.Paint` (any colour past a slot's own needs the pass); `paint_map.py` writes
`Client/Utils/paintMaps/<Model>` from the UPLOADED texture; `lookPaint` (`Paint` shared paintings, `Live` the stage's
wave); the locker's `Locker/Colors` (picker, MIDDLE and BLEND fields, RECENT).

**Measured 2026-12-07**: the four glowing pieces' 32 handles were each painted on an EditableImage colour map with the
model's mask at 4x (512 x 400 for the skull), the mask lit where the upload is and the fixed tones read back unchanged.
Budget recount for the Stone Wings' 256 x 112 (2026-12-08): 26 of them at 4x are 45.5 MiB, 51.7 MiB with the masks and
the stage's, of about 78. A trick that writes a glow (`EquipmentTricksController/Local`, `Crown.luau`, `Wings.luau`)
looks the handle's appearance up at each write: one that cached the surface it was built with lost its glow to a
painting. `ColorsCore.Shift` (the painted kits) moves only the kit's own colour family; bone, dust, the floor's chunks,
hot sparks' yellow heads and the lid's iron puff keep theirs, the kit's key lands on the swatch exactly, and the kit's
flash light and screen wash take the paint. Offline films of painted tricks: `Assets/effects/tyrant/preview/
painted_e8323c/`, `brood/preview/motion_59bfff/`, `accessories/preview/motion_e8323c/`.

**A playtest look at a painting**: put the copies in a ViewportFrame's WorldModel and re-parent the WorldModel after any
appearance change (a viewport keeps its old picture otherwise); the MCP's capture drew no 3D in a viewport
(2026-12-07), so read `SurfaceAppearance.ColorMapContent.Object`'s pixels back and look by eye.

**Per model, the calls that are not in the data** (slot names and order are each generator's `PAINT` and the data's
`Colors`; offline sets in `Assets/models/Equipment/blocky/preview/<kit>/colors/`):

- Key tones that failed first: the Witch Hat's ribbon keyed on its commonest tone (the shaded underside) came out peach;
  the Horns keyed on HORN 2 made a red salmon (HORN 1 now, the front by the root); the Bull Tail keyed on HIDE 2 was
  coral from behind (HIDE 1, the side that looks back). Things seen from behind preview from behind (`PAINT_ANGLES`).
- A light pick (White) squeezes a whole ramp, so a horn's black point goes light with it, as on every slot: accepted,
  since fixing the dark tones would leave brown shade on a painted horn.
- The Hip Pack's belt cloth, satchel leather and sack share tones: one LEATHER slot. The Knight Helmet's visor pit and
  the Phylactery's sockets are fixed; the Trophy Belt's horns, teeth, forelock, beak and eye glow stay fixed.
- The champions' crowns (Kills, Wave, Both) share slots and differ only in tones; each still comes in its board's
  colour (the user's: "just like all the other accessories"). The beads are a slot of their own: in the inlay's a light
  pick squeezed them into it.
- Glows painted in the picked colour (`PAINT_GLOWS`): the Rex crystals and teeth row, the Brood neon, the Queen's Fangs
  whole, the Phylactery's soul fire, the crowns' stones, the Lich Crown's soul (its fire follows: `TCosmetic.Glow`), the
  Stone Wings' wrist gem (its amber motes follow; the claws' pale trails and the dust are stone and stay). A dark pick
  glows dim. Wings lent for a cast are drawn in their own colours.
- Auras have no texture: a slot is a colour family of the kit (`auraPaint`): the Lich Aura's FIRE and SOULS, Kills'
  FIRE and EMBERS, Wave's SPRAY and SEA (one key left the sea and its smoke blue), Grand's FIRE and RUNES. The Lich
  Aura's card is a white copy tinted by FIRE; the champions' cards keep their emblems (a tinted trophy or flag says
  nothing). The leaderboard statues' auras are never painted.

Not yet seen in Studio by eye: a painted crystal's glow beside its own, and a painted trick in the range (the offline
films are in each kit's `preview/painted_*` / `motion_*` folders).

## 64. Where a model lives once it is in the game, and why (held weapons, worn pieces, copies, enemies)

Read this before adding a weapon, a worn piece, a class mark or anything glowing that rides a body.

**Why:** every part of a model that holds a Humanoid is drawn as ONE FastCluster, and so is a group of skinned meshes
standing near each other.
- **What rebuilds it** the next frame: a `SurfaceAppearance` `EmissiveStrength` or `EmissiveTint` write, `Material`,
  `Size`, `Transparency` (on a skinned mesh in a crowd, every write).
- **What it costs:** 1.9 ms for an avatar with its worn set, ~4 ms for a crowd of enemy rigs.
- **What is free:** `SurfaceAppearance.Color` and a Weld's `C1`.
- **The numbers and the probe:** `performance/17-fastcluster-rebuilds.md`.
- **The rule that follows:** whatever glows or changes moves out of the body's model, welded to it, and the glows stay
  (the user's: a rare feature, never dropped to save a rebuild).

**A weapon (a gun, a spell, a melee tool).**
- **How the Tool is built:** `buildGunTool` on the server: a `Handle` carrying the Muzzle / Tip / Port attachments and
  every Weld and WeldConstraint, and a `Model` with the visible parts joined to the Handle by those welds (a piece in
  `GunsCore.PIECES` on a Weld of its name).
- **The client draws the Model outside the character:** `EquipmentWearController` calls `wornLooks.Hold` as a Tool comes
  into a body in the world, and the Model moves to `Workspace.HeldLooks`; the Handle's welds keep it in the hand. It
  goes back (`wornLooks.Release`) when the Tool leaves the body or the body leaves the world, and is destroyed with the
  Tool.
- **Code that looks inside a held Tool never reads `tool.Model`, `tool:GetDescendants()` or `tool:Clone()`:**
  `wornLooks.ModelOf(tool)` for its model; `wornLooks.ToolDescendants(tool)` for its parts and surfaces (every weapon
  controller's `newHeld`, `gunGrips`, `gunSpin.find`, first person's hiding); `wornLooks.CloneTool(tool)` for a copy
  (first person, the execution's gun, the debug pistol).
- **Never put the model back in the Tool to read or clone it.** The PlayerModule's TransparencyController sets
  `LocalTransparencyModifier = 0` on anything added to a held Tool a frame later, which undid first person's hiding of
  the gun. `CloneTool` clones the model apart and points the copy's welds at the copy's parts.
- **Scaling with the tools:** a `ScaleTo` that must grow the held tool with its body (Frenzy, `bodyScale`) runs inside
  `wornLooks.WithToolsIn`, which puts the models back for it and restores each part's fade after the PlayerModule's
  reset.
- **Glow writes** (gunSpin's heat and crystal breath, each controller's surfaces) go to the moved model's
  SurfaceAppearances, found through `ToolDescendants`. **Weld-based readers** (gunAction, crossbowAction, flareAction,
  harpoonAction, gunSpin's Spin and Crystal, the Boombox and Dice pieces, whipLash, EyeBook's pieces, first person's
  mirrors) go through the Handle's welds and work unchanged.
- **Checked** (Lobby): the Laser Cannon's breath rebuilt the avatar 9 times in 60 frames inside the character and 0 out;
  the Eye Book's 450 glow changes in 90 frames rebuilt nothing.

**First person** (`ViewmodelController`): the viewmodel keeps a Humanoid only so the cloned Shirt dresses the arms. The
Humanoid, Shirt, BodyColors and both arms go in a Model named `Arms` inside the viewmodel; the gun's parts sit beside
it. The gun's breathing rebuilt the viewmodel 14 times in 60 frames in the Humanoid's model, 0 apart.

**A worn piece, a class mark, an aura's parts.**
- **Where it goes:** `equipmentPieces.Attach` into the wearer's Folder (`Workspace.WornLooks/<player name>`, made by
  `EquipmentWearController` and registered with `wornLooks.Set`), welded to the body's attachment.
- **Hiding, fading and copying:** anything that hides, fades or copies a body covers `wornLooks.Parts(character)` as
  well as the character: clearView, reviveFx, the execution, the heli squad.
- **The local player's first person** hides the folder with the head's `LocalTransparencyModifier`
  (`EquipmentWearController`'s `hideOwn`).
- **Copies:** `copyCharacter` puts a copy of the folder into its copy as "Equipment", every weld onto the body moved
  onto the copy's own limb.
- **Welds:** a new piece's welds go inside the folder (or beside the piece), never in the body: a copy of the body
  clones the folder and moves the welds, and a weld left in the body would hold the real piece.

**The lobby's back gun** (`BackGunController`): the copy and its torso weld are drawn in the wearer's worn folder, side
by side. Not in the model (its swing-on `ScaleTo` would scale a weld inside it); not in the torso (a body's copy would
weld itself to the real gun).

**A copy of a body** (`copyCharacter`: the execution's puppet, the heli squad, the HUD; the Decoy was one until it
became its own doll, section 106).
- It keeps its Humanoid, which the clothes need, and its worn pieces inside it.
- Write nothing on it per frame: a `Size` write on such a copy cost 2.05 ms with the worn set in it, 0.28 ms without
  (strip the worn pieces first, `equipmentPieces.Strip`, as the Decoy did while it was a copy).
- A ViewportFrame (the classes, equipment and shop stages) rebuilds on any glow write, in a Humanoid's model or out:
  0.38 ms in, 0.15 ms out.

**A model placed in numbers, skinned** (the Gargoyle's statues, `statueFx`; the Mandrake's pods).
- No `EmissiveStrength`, `EmissiveTint`, `Material` or Transparency-crossing-0 write while it is in the world: the
  statue's glow is a PointLight at its chest (the stone keeps its own emissive).
- Every Bone it will ever carry is added before it is parented. A Bone added in the scene rebuilds its group.

**An enemy rig** (`EnemiesController`).
- **Moving and hiding it:** by `Root.Transform` alone. It is parked (Root 2^24 studs away), never faded.
- **Looks** go through its own Highlight (flash, tints, foam, the last few's outline).
- **Never write its mesh's `Transparency` or `Size` in the scene:** every write rebuilds the crowd. Today's arrival fade
  does it every frame; Plan.md has the climb out of the ground that replaces it.
- **When its body is done** the rig is parked for the next body of its type (`retireRig`): destroying a rig cost ~4.6 ms
  and a new one 3-4 rebuilds, parking and taking back cost nothing. A ragdoll's removed AnimationController is put back
  (free), its bones go to rest and its Highlight rests; it keeps its Highlight's slot (255 at most) and is the first to
  give way.
- **Not reused:** bosses, bodies on leg IK and egg sacs are destroyed as before.

## 65. A ray rifle of ours in the pack's kit, its emitter one hollow turned mesh that kicks (the Freeze Ray): uploaded and in the game

Tier 3's Epic (the user's): `Assets/models/GunSources/FreezeRay/make_freezeray.py` (its docstring has every part and
why). Sections 18, 21, 23, 31, 55 and 56 are the method; this is what a thing with no real one to copy, a fat barrel in
first person and a part that slides over another added.

```sh
cd Assets/models/GunSources/FreezeRay
python3 make_freezeray.py preview   # FreezeRay.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                       # preview/hold_third.png, hold_first.png, and what is inside the head and torso
cd ../BlockyPack && python3 bake.py Freeze_Ray   # 502 triangles; check_winding, export, upload, build: section 21
```

- **No real freeze ray exists**, so its parts are what the user's five pictures share: a glowing lens sunk in a fat
  mouth, a glass chamber of glowing coolant between steel clamps, a tank and its line, icicles, snow, a pistol grip.
- **The emitter, chamber, tank and lens are each one closed mesh turned about its own line** (`turned_mesh`, the Flare
  Gun's with the line's height a parameter). The emitter is hollow, the lens floating in it with dark all round. **An
  icicle is a mesh point** (`icicle`: four faces to a tip, its root sunk a pixel and closed).
- **The tank is the stock**; the coolant line runs along the housing's top, so first person looks down a glowing line at
  the target.
- **Two of the game's own pieces, nothing new to code**: `Barrel` (the emitter, snow and icicles: gunAction kicks it
  `RECOIL` back over the glass) and `Spin` (the lens: gunSpin winds it while firing or aiming). `guns.py`'s `Freeze_Ray`
  takes the generator's constants: no `port` (no casing), `keep_winding`.
- **Its mask is the coolant** (the Ice Hammer's own ice), tint (120, 230, 255): gunSpin's heat raises it, so the coolant
  glows brighter the longer it fires. Frost does not heat: no heat on its muzzle.

### What its own rounds changed, before it was shown

- **A fat barrel is measured in first person, not only against the head.** The first lip stood over the crosshair. What
  is accepted is about 0.4 studs over the barrel's line (the Grenade Launcher's strap, the Harpoon Gun's flange).
- **A block on top of the housing is a brick in the middle of the view, and a button** (section 21): taken out.
- **A small white square with a dark pixel is an eye** (a dial): taken out.
- **A part that slides over another must never bring two faces into one plane**: kicked back, the front clamp's face met
  the glass's buried end and the render speckled. The glass's end lies between the clamp's front at rest and kicked
  (`GLASS_X`).
- **A mark is centred on what is SEEN of its face** (`check_marks`).
- **Two tuples with the same numbers are one object in Python**: a check asking by `is` took the lip for the clamp. Ask
  by where it is.
- **ree 0.22 gives the player a `PlayerScripts` whose Parent is locked**: `tools/ree/BodyPose.luau`, `Viewmodel.luau`
  and `UpgradePick.luau` make one only when there is none.

## 66. A launcher that fires a whole shark, a tapering body as one sprite-painted mesh (the Shark Launcher): uploaded and in the game

Tier 4's Mythic, the store's exclusive: `Assets/models/GunSources/SharkLauncher/make_sharklauncher.py` (its docstring
has every part and why). Sections 18, 21, 23, 29, 31 and 55 are the method; this is what an animal, a body that tapers
and a thing this big on the shoulder added.

```sh
cd Assets/models/GunSources/SharkLauncher
python3 make_sharklauncher.py preview   # SharkLauncher.bbmodel (+ texture), the checks, preview/*.png
hold/check.sh                           # preview/hold_third.png, hold_first.png, and what is inside the head and torso
cd ../BlockyPack
python3 bake.py Shark_Launcher SwimShark && python3 check_winding.py Shark_Launcher SwimShark
blender -b --factory-startup --python export.py -- SharkLauncher SwimShark
python3 upload.py SharkLauncher SwimShark && ./build.sh SharkLauncher SwimShark   # Models.Guns.Mythic
```

### What it is

- **The design is the concept the user pointed at** (`concepts/water_trough/raw_2.png` with
  `concepts/war_shark/raw_2.png`'s shark; CONCEPTS.md): a brass ramp under the open jaws, a gunmetal channel of water
  with ribs, the shark lying in it, a brass ram plate on a rod out of a fat teal cylinder. Mine: five windows along the
  cylinder's top, the giant shark's charge (`charge_cells`, section 26), lit climbing toward the shark.
- **The cubes are things, not steps** (teeth, rivets, ribs, straps, slats, foam). **Every material is six tones and no
  others** (`stepped`): painted through a blending `ramp`, the first build had 141 colours where the Harpoon Gun has 58.
- **Pieces, none inside another** (`bake.py` has no piece in a piece): `Ram` (punches `RAM_SLIDE` forward, 0.75 of its
  rod still in the cylinder: at 0.5 it read as come off), `Shark` (a slide), `SharkJaw` (a turn about `HINGE`, its Peak
  the jaw SHUT), `SharkTail` (a turn about `TAIL_PIVOT`: the ring is wider than the stalk, so it hides the joint however
  the tail swings). `Client/Utils/sharkAction` places the jaw and tail after the shark's own move each time
  (Animations.md section 47); their names are in `GunsCore.PIECES`, none gunAction's.
- **The launcher bakes to 2,028 triangles** (three and a half Harpoon Guns): one a player, so kept. **The shark that
  flies is its own model**, `SwimShark` (`swim_build`: 642 triangles, two or three out a player, a sixth of a wave's
  crowd at most).

### The kit this added

- **`hull`: a body that tapers, as one closed mesh**: a ring of eight corners at each station (a rectangle with its
  corners cut), a band of eight facets between each two. **Cut every corner at 45 degrees and every facet is flat
  whatever the two rings' sizes** (each facet's two ring edges are parallel).
- **A hull's pictures are level with the part, one for its whole length**: its two sides share one (u along the gun, v
  straight down), and so do top, underside and corners. So the side is drawn once as a sprite (belly line, lip, eye,
  gills, scar), a pixel is a pixel nose to tail, and no row of paint runs down a slanted edge (section 60).
  `check_bands`: where a facet is drawn more than an eighth short along the gun, its picture is one tone along it there.
- **`prism`: an outline with a thickness** (fins, tail, ramp): each flat end its own picture laid level, each edge a
  strip of one tone; `mirrored` makes the twin on the same pictures. A flat end is painted from its outline (`outlined`:
  a pixel the outline cuts is the outline's own), so no pixel a face touches is clear. Every edge of an outline runs at
  a slope pixels draw cleanly (1 in 1, 1 in 2, 1 in 3).
- **Nested groups in the file**: `GROUP_INSIDE` writes `Jaw` and `Tail` inside `Shark`; Blockbench 5.0.5 reads them so.

### What the user sent back

**"Looks good but it might be too straight, the lower part is just with nothing ... Study other models and the other
concept arts to make this even better."**

- **Every concept has a keel**: a narrower lower body under the main one, its ends slanted, carrying blocks, bars and
  the grips. Without it the channel was a plank from below. **The keel's slanted ends are the same lines as the chin and
  the rake**, so the profile is a hull's; each rib runs on under the floor as a strap.
- The straight top line got a cradle for the cylinder; the straight back a raked stern.
- **Nothing on the keel where a hand closes** (`check_shape`: an R6 hand is 2.5 units either side of a grip's middle).
- **The back is what the holder's camera looks at**: a gauge on the cylinder's end over a red valve wheel, not a dark
  octagon.
- A model is turned over in Blockbench, so its underside and back are designed as its sides are, and its outline steps
  on every side (section 18).

**"The 'trigger_loop' should be grabbed on the bottom of the weapon just like all the other weapons ... it should not
have top part."** **A guard is open at the top**: an upright out of the body and a foot back to the grip. Guard and
trigger run `LOOP_SUNK` up into the keel; `check_shape` fails one not a pixel or more inside it, or a guard with more
than its upright in its top row. **A plane's picture drawn "muzzle on the left" goes through `from_muzzle`**: the pack's
loop painter flips the other way, unseen on a frame that was the same both ways.

### What its own rounds changed, before it was shown

- **The first shark was a pike**: the concept's is about five times as long as tall, its head as tall as its body.
- **Grips further back put MORE of the cylinder in first person**: the view holds the hand at one place, so what is
  behind it comes toward the eye. Put back.
- **Two nostrils on the nose read as a second pair of eyes** (Textures.md section 4). **A scar across the top of the
  snout read as a painted stripe**: it runs down each side. **The throat showed red either side of the shut jaw** (the
  jaw is narrower than the head): its outer pixels are skin. **A painted rivet lit from one corner made faces differ
  left to right**: one tone.
- **The ram went through the tail in the first "shot" frames**: the shark's place is the ram's shove plus its own
  flight.

### Into the game

- **Its size is the data's, not the file's** (the user: "the shark should be big so the gun should be bigger with it"):
  `LENGTH_STUDS` 8.4, uploaded at 6.2. `buildGunTool` scales the model to the data's Length, and **the engine's
  `Model:ScaleTo` carries the pieces with it** (measured: every piece's offset grew by exactly 1.355), so nothing was
  uploaded again. **ree's does not** (it pulled the pieces apart): the offline films build at the file's length and grow
  by hand (`preview_action.luau`, `preview_compare.luau`). A copy drawn as the launcher's shark is grown by 8.4 / 6.2
  before `SharkCore.Size`.
- **The giant is black** (the user: "To visualize better the last shark it should be black instead of blue, in the
  weapon and when it goes out of the weapon"): `paint(groups, skin=...)` paints the hide from `SLATE` or `BLACK` on the
  same layout; `guns.py`'s `variants` hands `color_black.png` to the bake and upload. **A gun's colour map is a
  SurfaceAppearance, whose map a script cannot change, hence twins and not a swap**: the launcher has black twin pieces
  (`SharkBlack`, `SharkJawBlack`, `SharkTailBlack`, same meshes, hidden at rest, shown by sharkAction), and a variant
  naming no piece is the whole model again (`Models.Guns.Mythic.SwimSharkBlack`). No new mesh uploaded.
- **The hold is its own, "Shark"** (Viewmodel.md section 25): the Cannon's carry did not fit.
- **Open**: the lobby's `backGunFits` entry (`backgunfits.sh` measures through ree's `ScaleTo`, which pulls this gun
  apart); `backGunModel` measures it live instead, as any gun without an entry.

## 67. A rock in pieces, every piece a part that moves, in two models for eight sizes (the Boulder): uploaded and in the game

Tier 3's Mythic, the Gargoyle bundle's: a rock torn out of the floor in pieces, held together over the open palm by the
Gargoyle's amber, to the concept the user picked (`Boulder/concepts/crystal_core/raw_2.png`).
`Assets/models/GunSources/Boulder/make_boulder.py`. **Two models**: `Boulder` (throws 4 to 8; the file is the 8th
throw's rock) and `BoulderSmall` (throws 1 to 3). Both go in as guns go (`guns.py`'s `Boulder`, `BoulderSmall`; section
21).

```sh
cd Assets/models/GunSources/Boulder
python3 make_boulder.py preview   # Boulder.bbmodel and BoulderSmall.bbmodel (+ textures), every check, the eight throws, preview/*.png
python3 see_through.py            # how much daylight shows through each rock, from all round and from below
python3 make_boulder.py light     # BoulderLight.bbmodel: the boulder without its stones' bevels, to compare
```

- **19 stones** round **a heart** (an amber cube with cut corners) with **seven crystals** growing down out of it
  through the break underneath, and debris under the break; the front and back stones carry the minigun's skull carved
  dark. The circling stones and amber arcs of the concept are effects. 600 triangles: over a zombie's 500, with at most
  8 out at once. **Without its stones' bevels it reads as a ball with lines drawn on it**: the bevels make each stone a
  block.
- **Every piece is a part that moves** (formed from its pieces, burst back into them): a group a piece inside `Boulder`
  (`Core`, `Crystal1..7`, `Stone01..19`, `Debris01..11`), the stones numbered in the order `form` brings them. A stone's
  pivot is its middle; **a crystal's is its root inside the heart**, so scaled about it it grows out of the heart and
  stays seated. A group inside `Boulder` moves in the lying frame (`SLIDE_SIGN`, section 23).
- **One model scaled to eight sizes was not it** (the user: "this is scalable for having different sizes and feelings of
  power ... depending of the rock number it is?"): at 30% the boulder is still 600 triangles and 19 stones a stud
  across, its seams hairlines and its skull three pixels. `BoulderSmall` is the same code on a second layout (`SMALL`;
  `use(name)`), drawn at its OWN size so its pixel is the kit's at the 3rd throw: 9 stones, 232 triangles. A flat top
  stone on four upright sides read as a lid: the sides lean in.
- **`STAGES` is the whole climb**, a row a throw (model, size, how far the stones stand off, how grown the crystals, how
  many debris, how bright the mask); `BoulderCore.STAGES` is the game's copy. The 4th throw is the step seen most (9
  stones become 19). **A stone pushed out stays seated**: `check_apart` takes the widest opening in `STAGES` off every
  stone's seat.

### How a stone is cut (`solid`, `stone`)

Nothing here is a box. A part is the closed shape inside a set of planes (`solid`) or round a set of points (`hull`), so
any convex block with any cut is a few lines, its faces flat, closed and wound by construction (`check_shapes`). A
Blockbench mesh face has four corners at most: a face of more is a fan of four-cornered ones in one picture (`as_mesh`).

- **A stone is a wedge**: its face on an egg, a cut edge along every side meeting another stone, its sides running in to
  ONE point toward the heart (`4k - 2` triangles for `k` sides, where an inner face cost `6k - 4`).
- **Every cut meets the stone's side at one depth** (`BEVEL_DEEP`): cut by an angle instead, each met its side at its
  own depth and every corner grew a sliver.
- **Only a real side is cut**: a bevel plane for a stone on the far side of the rock cut a whole stone away.
- **No seam is shorter than 2 units**: where four stones nearly meet, a shared edge a hair long makes its bevels
  slivers. Each ring's seams land in the middle of the next ring's stones. Print every shared edge before looking at a
  render.
- **The break is stones that are not there** (`BREAK`).

### Nothing shows through (`see_through.py`)

In Blockbench daylight showed through a seam's corner from below; the offline pictures on a grey ground hid it. Every
stone's point is seated in the heart now, so the heart closes the channels: 3.4% of rays through, then 0.03%. **Count
rays**: a picture shows a hole only from the one camera that lines up with it.

### The paint

- **Every face has its own picture** (on a grid shared with its neighbours for anything new: section 135), all its pixels painted: a stone's face with rows level, a side with rows along the
  seam, a crystal's root at the top. On a skull's stone the lit rows end over the skull and the carved lip is lit under
  it only.
- **The seams glow because the sides do**: two rows of dark stone at the skin, a warm row, then amber deepening inward.
  Looked into straight, a seam is amber; from the side, dark. The mask is the amber by paleness; stone and skull none.
- **Rejected on the way**: tilted strata stripes (noise), a lit part as a two-pixel-step diagonal (a saw), crystals one
  flat tone a face (paper triangles: a paler heart down each face and a white-hot lit edge now), debris tops warm brown
  (a sawn stump), sides amber from the skin (an orange ball with plates).

### Into the game

- **The bake reads `make_boulder.py`'s `bake_spec(name)`**: the heart as muzzle, port and Body, the amber the mask, and
  **every group but the heart a piece** (a Model with a `Pivot`). `BoulderSmall` has no data file:
  `GunSources/BoulderSmall` links to `Boulder/BoulderSmall.bbmodel`.
- **The game never draws the tool's own model**: `BoulderController` hides it and `boulderFx` builds every rock from
  copies of the pieces (`shapeOf`), formed, thrown and burst piece by piece (VFX.md 81).
- **Its stone is burnt darker by throw in the game, not in the texture**: `boulderFx` tints the SurfaceAppearance
  `Color` (a free write: section 64) and raises the mask, so one texture serves all eight throws.
- The films draw the pieces with their real SurfaceAppearances (`Assets/effects/boulder/local_rock.luau`), so glow and
  tint are seen. Not checked in the engine: how the mask glows, and the pieces' cost in a crowd of throwers.

## 68. A plant that snaps, in four levels on one skeleton (the Mandrake's Spitter Pod): rigged and uploaded (section 71)

The Mandrake's turret (PlanAbilities.md, "Mandrake": E) and its three upgrades:
`Assets/models/Abilities/SpitterPod/pod.py` on the statue's kit (section 57), from four pictures the user sent (a
vine-wound barrel cannon, a toothed flower on a thorny stalk, a plum flytrap head over big leaves, a gourd with a jagged
mouth) and "the most satisfying and juicier it can be". Round 1 was sent back for teeth through the other jaw and "make
sure it's the most optimized it can be"; round 2 is what is on disk.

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

- **The bosses' look** in six materials on one 256 map shared by the four levels: a deep green (stalk, roots), a lime
  (leaves, sepals), ONE plum for bulb and head (the monsters are green: the head is what a player finds in a crowd), a
  pale thorn on everything that ends in a point, dark in the mouth, and ONE glow, the bog's sap.
- **A bulb half under the floor** in a rosette of sepals, with roots arching out and back into the floor like legs; **a
  stalk of two stretches**, each standing in the cup of the one under it; **a head carried out over the front**: two
  jaws, the upper ending in a hooked beak, fangs outside the lip, a pool of sap glowing in the mouth, a frill of petals.
- **What a level adds** (`LEVELS`: one table of numbers a level):

  | Level | Size | Tall | Triangles | Adds | | --- | --- | --- | --- | --- | | 1 Sprout | 0.74 | 3.9 | 226 | a small
  head with a beak and five teeth a side, two leaves, four sepals | | 2 Snapper | 0.83 | 5.5 | 309 | two roots, a long
  fang a side, a frill of 3 petals, a sac of sap a side, thorns on the stalk | | 3 Maw | 0.92 | 6.3 | 426 | a third
  root, a fifth sepal, a bowed stalk, 5 petals, a crest of 2, two sacs a side, a chin thorn | | 4 Devourer | 1.0 | 7.1 |
  498 | 7 petals, a crest of 3, three sacs a side, two buds on tendrils with a drop of sap each, two chin thorns |

  More glow every level: only the mouth at level 1, then the sacs, then the buds. A player is 5 studs: a pod's head is
  over a crowd from level 2.

### Built to be drawn many times

- **One skinned mesh a pod, every piece rigid on one of 7 bones**: `Root` (bulb, sepals, roots, the stalk's sleeve),
  `Stalk1`, `Stalk2`, `Head`, `Jaw`, `Leaf_L`, `Leaf_R`. A pod aims by turning `Stalk1` in the sleeve, so the roots and
  sepals stay put.
- **One skeleton for the four levels, grown**: a level's pivots are the first's times its size, so a clip that only
  turns bones plays on each. **A slide is in studs**, so a clip that slides (`Sprout`, `Wither`) is baked a level
  (Animations.md 49).
- **Triangles 226 / 309 / 426 / 498**, inside the plan's "about 250" to "about 500" (a zombie is about 500). The first
  build was 419 to 714. **Print the triangles a level and a piece (`POD_PIECES=1`) before a picture is shown.** Where
  they went:
  - **The mouth has no plates**: the jaw's faces that look up and the pod's that look down are drawn dark (a block's
    `inner`: a face's material by the way it looks), where a palate, a tray and their edges were 28 triangles.
  - **Faces nothing looks at are left out** (`hide_unseen`, a block's `drop`): a stretch's foot and the neck's end
    (inside the cup under them), a leaf's root (inside the bulb), the underside of a sepal's first stretch, a root's
    face with every corner under the floor.
  - **Fewer stations**: no station a match does not show as shape; a root three-sided with its ridge up, a bud
    three-sided, the stalk four-sided.
  - **Every tooth is three faces.**
- **What is not cut, and why**: a stretch's cup (the join the user looks at), the two leaves' bones (the unfurl and the
  sway), the undersides of leaves, roots and petals (seen from the floor and from behind).

### No tooth goes through the other jaw (the user's, round 2)

"Some teeth go through the mouth like 'Upper Teeth L / R'." At rest every row was in the other jaw at every level, and
the build said nothing: **`crossings` leaves out a bone and the one it hangs from, and the jaw hangs from the head**
(the same hole let the Grasp's claws through their joints, section 44).

- **The upper teeth hang OUTSIDE the lower jaw.** The jaw's outline is the upper lip's own, drawn in by `JAW_IN` (more
  than a tooth is thick with its set-in), and it turns about x, which keeps that clearance at every angle.
- **The lower teeth stand inside the upper row and are no taller than the room the jaws leave them at rest** (`room(z)`;
  a level writes each as a share of it), so the row grows toward the front, where the jaws stand furthest apart. The jaw
  hangs 16 degrees at rest. Shut, the lower teeth are inside the pod, unseen.
- **`bites()` fails the build** on a tooth of either jaw in anything of the other at rest, spitting and aiming, and on
  an upper tooth in the jaw shut (the `Shut` pose). Run on round 1 it named every pair the user saw.
- The sap's pool is narrower with the jaw (inside its teeth) and as tall at its front as the room there.

### Connected

- **Stacks**: the bulb, each stretch of the stalk, the pod, the jaw and a root are stretches that share rings; the
  sleeve is the bulb's own top ring carried on to a lip.
- **A cup where a bone turns**: `Stalk1`'s foot inside the sleeve, `Stalk2`'s inside the first's cup, the head's neck (a
  knob) inside the second's.
- **A seat**: every sepal, root, petal, tooth, thorn, sac, crest spike and tendril stands IN a block of its own bone
  (`check_seated`). The leaves are on bones of their own and start inside the bulb's shoulder.

### It grows with no Size write

The `Bud` pose: each stretch slid down into the one under it, the head on top nose up, the leaves folded round it. Built
for every level to prove the pieces do it (`bent`); rough (the leaves a little inside the pod), a moment of the `Sprout`
clip. Growing a level is another parked rig (Architecture.md, the Mandrake's: never a Size, map or glow write on a standing
one).

### Checked, and not

- The build's checks at every level in `Grown`, `Bud`, `Spit` (jaws at 50), `Aim` (stalk turned 65) and `Shut`;
  `preview/`: `levels`, `hero`, `views`, `head`, `base`, `joins`, `poses`, `match` (from behind a player, as its owner
  sees it).
- Open from the look: the sacs read a little as eyes (a plant has none) and say which way the head looks; from behind
  (where its owner stands) the frill's backs are plain and there is no glow below level 4.

## 69. A seed about to burst, drawn from the pod's own colour map (the Spitter Pod's seed): uploaded (section 71)

What the Mandrake tosses: `Assets/models/Abilities/SpitterSeed/seed.py` on the pod's kit (section 68), from seven
pictures the user sent (a glowing seed with a sprout, a plum seed split down a seam, an egg in a thorny ring, crystals
in vines, a thorned fruit).

```sh
cd Assets/models/Abilities/SpitterSeed
python3 seed.py            # SpitterSeed.bbmodel (a mesh a piece, one group); prints its numbers, exits 1 on flicker, a
                           # foot not in its seat, a face with three corners in a line or a count over BUDGET
python3 seed.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
```

### What it is

- **The pod's own materials, off the pod's own colour map** (`pod.MATERIALS`, `pod.lut_uv`): no texture of its own, so
  in the game it wears the pod's SurfaceAppearance. Plum husk (the bulb is the seed grown), lime cap, sepals and leaves,
  green vine, pale point and thorns, dark cracks, the sap the one glow.
- **A husk of three lobes split at the waist**: three cracks, shut at both ends and 24 degrees wide at the waist, each a
  lens of sap between dark walls, wound 48 degrees round the seed as a drill's flutes are.
- **A pale point** for its lower third: it flies point first and goes into the floor.
- **A thorny vine wound once round the waist against the cracks' turn** (what still holds the husk shut), three barbs, a
  crook with a bud of sap hanging from it. A cap, sepals and two seed leaves: what the thrower sees as it flies away is
  the crown.
- 1.7 studs point to leaves, its body 0.77 across. **One rigid part**: no bone.

### Its count

**166 triangles** (`BUDGET` 170 fails the build). PlanAbilities.md said "about 24", written before any picture of it: 24
is an eight-sided bead with a leaf. Counted as section 58 says a thing that flies is: a handful out at once, against the
rocket's 44, the flaming skull's 392 and the level 1 pod's 226. Not spent: the vine's base (inside the husk), a lobe's
inner faces (none), a crack's sap (one triangle a stretch).

### Connected

- **One stack**: point, lobes and cap share rings (two lobes meet on a shared edge where a crack is shut).
- **The vine lies on the husk's own facets** (`column`, `bar`'s `lying`): its path runs from one corner line of the husk
  to the next, and each ring's base corners are put ON the husk by measuring it (`on_husk`), 0.02 under. Over a crack
  they are on its sap, so the vine plugs the crack it crosses.
- **Seats**: a thorn in the vine's ridge, a sepal's foot in the cap's rim, a leaf's root in the cap.

### What its rounds taught (all my own, before it was shown)

- **A bar sunk a fixed depth into a faceted body meets it in a ragged line**; with its base corners measured onto the
  body, the line is the bar's own edge.
- **A twisted ring makes every facet two triangles**, so anything laid "along a facet" is laid along the corner lines.
- **A convex cap cannot drape**: what hangs down a shoulder is a piece of its own (the sepals).
- **Sized beside what it becomes**: the first build stood as wide as the level 1 pod's bulb.
- **A thing's glow is checked from where its thrower stands** (`preview/thrown.png`): the bud is on the crown's side.

### Its pixel variant (2026-12-13): uploaded and in the game

`pixel/seed_pixel.py` (Textures.md section 4, "A thing 14 pixels tall"): the same 166 triangles painted at 8 pixels a
stud on a 64 x 32 map of its own (`tools/pixel_density.py --units 4` reads 8.0; every face's corners checked equal to
`SpitterSeed.bbmodel`'s). `SpitterSeedPixel.bbmodel` is a tab in the user's Blockbench; `preview/pixel/` (bbrender),
`preview/pixel/game/pair_*.png` (ror under the game's Lighting, the flat seed on the left: `pixel/game_views.py`).

- **The game step**: `SpitterPod/anim/build_props.py` builds `SpitterSeedPixel.fbx` from the painter (its map's width
  and height apart: the map is not square), `upload.py --go` (Model 121495658283904, colour 104124660700999, glow
  90983645542598; `SpitterSeed` stays in `fbx/ids.json` as the flat one's record), strip, `build_model.luau` (the Seed
  wears its own pair `Pixelated`, glow 1 tinted white: tinted the sap's lime, the plum lips its cracks light went olive)
  and `put_model.py lobby game` (both saved). The Seed is the same size, place and `Pivot` as before, so `bogFx` and
  the shop's shows needed nothing. Read back in both Studios: 166 faces, both maps 64 x 32. **The AFK place was not
  open: run `put_model.py afk` there.**
- **Its card** (`ability_spitter_pod`): `effects/bog/make_bog_rig.py` now builds the painted seed (its maps blown up 8
  times by nearest, as ror samples smooth), then the cards' `harness.py`, `live/capture.py Ability:SpitterPod` (the
  abilities' pictures left it on 2026-12-15: `Assets/ui/rendered/abilities`) and `build.py --upload` (Pictures15: Image 92941324229255; the page's other cells differ only in bled pixels under
  transparency). Not playtested.

## 70. A root that hooks a monster, one rigid part that comes out of the floor whole (the Mandrake's roots): uploaded (section 71) (the painted roots in the game: section 113)

What bursts up under a monster and hooks it for Big Bite: `Assets/models/Abilities/BogRoot/root.py` on the pod's kit,
from four pictures the user sent (twisted mossy roots, sculpted roots ending in curls, a thorny plum bush, grey thorned
curls).

```sh
cd Assets/models/Abilities/BogRoot
python3 root.py            # BogRootCrook.bbmodel, BogRootClaw.bbmodel (a look each: a mesh a piece, one group),
                           # BogRoots.bbmodel (the two side by side), tex/ (ONE colour map and glow map for both);
                           # exits 1 on flicker, a foot not in its seat, a face with three corners in a line,
                           # a root through itself or a count over its budget
python3 root.py preview    # the same, and preview/*.png (views.py: no Blockbench needed), about 25 s
```

### What it is

- **Bark, the one colour the pod does not have** (`#a0633a`, its shadow the pod's plum, its light gold): the monsters
  are green and the pod's head plum, so a root is what a player finds between the two. Moss on faces that look up, pale
  thorns, dark cracks, the sap the glow. Its own colour map (`tex/BogRoot_color.png`).
- **Wound as a rope**: four-cornered rings each turned 24 degrees on the one under, corners at four distances from the
  middle (`corners`), so ridges run round it as grain and every side catches the light apart. As thick as a leg at the
  floor, swaying as it climbs, tapering to a pale claw. Thorns hooked back toward the floor, as barbs.
- **A crack of sap**: a cracked stretch is two halves meeting in the plane through the root's middle line and the crack;
  the sap a ridge between them, a little under where the bark was.
- **Two looks from one table** (`LOOKS`): the **Crook** (6.4 over the floor, 159 triangles: up past a body's head, over
  it and down its back in a curl) and the **Claw** (3.8, 77: short and fat, holds nobody, for round the mouth and the
  cheap one). A Coil round a body was built and dropped: at 50 degrees a stretch a helix reads as a zigzag.
- **Against the plan's "about 50"** (written before any picture): 50 is a three-sided bar with three thorns. A ring of
  thirty Crooks is 4,800 triangles for two seconds, nine or ten zombies' worth.

### One rigid part that still reads as growing

No bones: a few dozen are out at once for a second or two, pooled, and a plain MeshPart is the cheapest thing to place.
Each look is a shape that comes out of the floor whole (`views.burst_of`):

- **The Claw swings up about the middle of its own arc**, at the floor in front of it: its point breaks the floor first
  and the hole stays put.
- **The Crook is screwed up**: up along its trunk while turning 150 degrees about the upright through its foot, so its
  curl comes round the body and over it (rising straight, the arch went through the body; tipped from behind, the claw
  went through its chest). Searched for: the bark is 0.24 studs in the stand-in's arm at worst.
- **What a root is for decides where it stands**: the Crook's foot is on the mouth's side of its monster and its curl
  over the monster's back, so dragging the root to the middle pulls the body with it.

### Connected

- **One stack**, each ring in the plane that halves its bend; the claw is the last ring carried to a point.
- **A cracked stretch's two halves share a whole face**, so they are one solid; the crack's way at each ring lies in
  that plane (`trunk`), or the halves meet in a twisted seam.
- **Seats**: thorns in the bark (`check_seated`), the lesser root's foot inside the trunk.

### What its rounds taught (all my own, before it was shown)

- **A face is a crack's wall because it reaches the root's middle line**, never because of the way it looks: painted by
  direction, the bark beside the crack went dark too.
- **Sap under the lips is seen only from straight in front**; as a ridge up to where the bark was, from either side.
- **A thin offshoot reads as a wire handle**: it leaves nearly as thick as the root's own end and tapers.
- **A root is one bone, so `crossings` asks nothing of it**: `tangles` asks every piece against its non-neighbours along
  the root, and `held` against the stand-in body.
- Open: a body other than the 5-stud stand-in wants the root sized, in a few steps (`kitLayers.PlaceSized`).

## 71. The Mandrake's models into the game (sections 68 to 70): uploaded and in the game

`ReplicatedStorage.Models.Bog` (`Assets/models/Abilities/bog_models.rbxm`, mapped in all three project files and put
into each Studio by `SpitterPod/put_model.py`, as Rojo's live sync leaves a MeshPart blank): `Pod1` .. `Pod4` (one
skinned MeshPart `Pod` on 7 unturned bones each, an Animator), `Seed` (its own pixel maps since 2026-12-13, section 69), `Pod1Overgrown` ..
`Pod4Overgrown` (the same rigs on `SpitterPod/overgrown.py`'s recoloured map: a fiery head, emerald stalk, golden
leaves, gold thorns and sap glowing gold at 2.6; **built offline because a runtime SurfaceAppearance takes no asset
id**: the ultimate's overgrown pods are these copies), `RootCrook`, `RootClaw`, each rigid part with a `Pivot`
Attachment at its generator's origin. The chain is the Gargoyle's (Animations.md 49 has the commands):
`anim/build_rig.py` a level, `anim/export.py`, `anim/build_props.py`, `upload.py --go` (ids in
`SpitterPod/fbx/ids.json`, the clips' in `BogCore.CLIPS`), `build_model.luau` (checks every bone unturned, Root at the
origin, each prop where it was exported). The glow is the sap's lime at 1. A grown pod's bones grow with `Model:ScaleTo`
(checked in Studio). Not seen in the engine: the glow and the look (the MCP's capture draws a playtest's world black);
the films drew the generators' own meshes (`Assets/effects/bog/make_bog_rig.py`).

## 72. One of a kind, so built for a close look: the pod grown up, with a hollow mouth (the Mandrake's Giant Pod and Big Bite's head): rigged, uploaded and in the game (Animations.md 50) (remade in pixels: section 116)

The ultimate's giant was the level 4 pod drawn 3.2 times, Big Bite's mouth the same pod 5 times: 498 triangles with
facets the size of a player. The user: "bigger and more powerful than the others, you can be more freely with the
polycounts because it will be only one of this, we will use the head for the bite ability".
`Assets/models/Abilities/GiantPod/giant.py` on the pod's kit (section 68).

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

The same species as the pods, 30 studs tall: **1,460 triangles in 82 pieces on 21 bones** (the head alone 746 on 10).
`K` (2.3) grows all of it; its numbers are in the pod's own unit. **A model there is one of spends its triangles where
the camera is put.**

- **A hollow mouth** (Big Bite opens it at the camera): a lip of gum a side on each jaw, the palate sunk between the
  upper two and a bowl between the lower two, dark at the throat, **a wall behind the hinge on each jaw so no daylight
  shows through the back**, a pool of sap, a tongue on two bones with a drop of sap at its tip, a second row of teeth on
  the palate. Never two dark plates.
- **Pincers** at the mouth's corners, a bone each (`Mandible_L/R`): they close from the sides as the jaws from front and
  back, so a bite shuts on its knot from four sides.
- **A hood**: two rings of petals on three bones (`Frill_T/L/R`), a heart of sap in the middle of its back for the owner
  behind it.
- **A trunk of three stretches** (`Stalk1..3`), thick (at the pod's girth it read spindly under the head), a lighter
  belly (forward faces take the leaf's colour: no triangles), a collar of bracts, thorns down its back.
- **Two vines** off the bulb, two bones each, ending in a bud open round a drop of sap: the mortars its globs leave
  from. **What stands beside a head that turns is put below everything the head sweeps, checked with the trunk turned**
  (`Aim`): the first ones, 14 studs up, were in the beak and jaw with the trunk turned 70.
- Leaves, sepals, six roots arched like legs, and **a neck that stands the head 2 studs forward of its joint**: with the
  skull over the joint the open jaw's back corner was in the neck at the roar's 60 degrees and the bite's 76
  (`crossings` leaves out a bone and its parent, so the build said nothing); it is clear to 76 now.

**Bones** (21): the pod's seven keep their names, then `Stalk3`, `Tongue1`, `Tongue2`, `Mandible_L/R`, `Frill_T/L/R`,
`Leaf_BL/BR`, `Vine_L1/L2/R1/R2`. The head hangs from `Stalk3`, so the pod's clips are not this rig's.

**Two paintings of one layout** (the pod's six materials plus `gum` and `petal`): `plain` for Big Bite's mouth among
plain pods, `overgrown` for the ultimate's giant among overgrown pods. One glow map for both.

### No tooth through the other jaw, with a hollow mouth

The pod's rule (section 68), kept by `bites()`, which also asks the tongue. The upper row hangs outside the lower jaw
(`JAW_IN` 0.44, more than the lip is wide). The lower row and the palate's stand inside the hollow, no taller than the
room to the palate at rest (`room`). **A lip is as wide as a tooth is deep measured across the lip, not along x**: where
the snout narrows the lip runs at 30 degrees, and a 0.3 lip was 0.26 across, so every front tooth's foot left its seat.

### Round 2: the gullet gone, and every triangle asked what sees it (the user's)

"The 'Gullet' seems too goofy. Make sure it's the most optimized it can be." A glowing sac the size of a player under
the chin was gone, piece and bone, nothing in its place. **A loose budget is still asked for the most optimized model.**
1,863 to 1,460 triangles with the look kept:

- **A petal, a leaf, a sepal grows from a POINT inside what it grows from** (`petal`'s `root`), not from a narrow first
  station: the triangles between that station and the surface were the ones nothing saw. About 115.
- **Three sides where four did nothing**: roots (ridge up), vines, pincers. About 80.
- One shoulder a side on the skull, a V for the jaw's keel; a collar's bract one block; the lip flush with the skull
  (its top then culled); a four-cornered tongue; the gullet.

**`unseen.py` is how "most optimized" is checked, and it also finds the cuts that are wrong.** It draws every face as
its own number from cameras all round (far, close on the head, close on the base, down to a stud or two off the floor),
in the build's poses, two wide ones of its own and the head's bite, and lists the drawn faces no camera saw and the
left-out faces a camera did see:

- **A foot left out as "inside the cup under it" was seen**: a cup's lip was level with the joint, so a foot tipped 30
  degrees lifted its back edge over the lip at rest. **A cup's lip stands `CUP` (0.35) over its joint** and the foot is
  drawn in to 0.82 of its stretch: the feet stay left out and the joins read as deeper collars.
- **A sepal's underside is seen** from a camera a stud or two off the floor: kept.
- **The neck's end, a vine's second foot, the tongue's ends** show when their bones turn far: kept.
- **The survey needs a floor and low cameras to mean anything**: with no floor every face under it counted as seen; with
  every camera 5 studs up the sepals' undersides counted as unseen.
- Result: of the 1,460 drawn none is unseen, of the 28 left out none is seen.

What is not cut, and why: the trunk's six sides and its bow (the silhouette), the bulb's eight, the outer hood's back
ridge (what its owner sees), the buds' five petals, every tooth (three faces already).

### Checked, and not

- The build's checks in `Grown`, `Roar` (jaws at 60, hood open 24, pincers spread 34), `Aim` (trunk turned 70), `Shut`,
  and the head alone `Bite Open` (a V of 76 degrees) and `Bite Shut`; the jaw against the neck measured apart (clear to
  76, 0.2 in at 85). `preview/`: `hero`, `compare`, `palettes`, `head`, `mouth`, `bite` (a knot of five players in it),
  `base`, `joins`, `poses`, `match`.
- In the game: Animations.md section 50 (`Models.Bog.Giant`, the plant on 21 bones in its overgrown painting;
  `Models.Bog.BiteHead`, the head on 10 in the plain one, Big Bite's mouth grown 1.3 times). `BogCore.Giant` reads its
  numbers from `anim/clips.json`; its ward is 10 studs a side. **The head's Root carries a sliver of a triangle at the
  joint so Roblox's importer keeps the bone.**

### Round 3: Stalk 3 in the middle of its cup

The user: "Stalk 3 is a little too much forward, it goes through Stalk 2; it should be like Stalk 2 on Stalk 1". Bent
forward on its joint AND bowed forward, its outline crossed Stalk 2's lip. `BOWS` is a pair a stretch (its middle, near
its top): Stalk 3 bows back low as Stalk 2 does and keeps its old top (a top bowed back too showed the `Neck` through
it). **A stretch's foot is judged in the cup over every clip frame, never only at rest** (its outline's reach over the
cup's flat side, 1 the rim: 1.29 to 1.37 before, 0.97 to 1.05 now); `giant_clips.py measure` and the build's crossings
skip a bone against its parent, so they never saw it. Only the plant's mesh went up again (`GiantPod` 108687521633687;
the old id under `_replaced_2026_12_08` in `SpitterPod/fbx/ids.json`). Put in the Lobby (`put_model.py`) and read back
there. In the AFK place too (checked 2026-12-11). **Open: the Game place still to have it put in.**

## 73. A pod on each shoulder and its roots down the arm, worn (the Mandrake's spitter shoulders): uploaded and in the game

The Mandrake's own worn part (the user: "vines around the player arms and spitters as shoulder pads ... the most
satisfying and juicier it can be"). `Assets/models/Equipment/blocky/make_spitters.py`, on section 36's kit at its pixel,
a miniature of the Spitter Pod (section 68) as the Tyrant set is of the T-Rex.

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

- **The pod's bulb caps the shoulder** (plum, a gourd's ribs, its foot inside the arm's top face, its belly out over the
  edges) in four sepals; in a cup on it the neck of **the pod's head**, at 3.6 units a stud of the pod's first size:
  `HEAD_TOP`, `HEAD_BACK`, the jaw's stations and the frill's tilt are `pod.py`'s own numbers. The skull and beak are
  one mesh of six-cornered rings (a round thing is a square with its corners cut); a frill of five broad petals, a crest
  of two thorns, two sacs of sap a cheek (cut stones on their corners), three upper teeth a side with one long fang, a
  lower jaw on its hinge with a pool of sap in it.
- **It looks OUT along the shoulders' line**, as a beast's head on a pauldron does. An arm turns about that line (a
  walk's swing, both hands on a gun, an aim overhead), so however the arm is held the head only rolls about its own nose
  and the beaks stay the body's outline; with the arms on a gun the domes face the camera behind. Looking forward it
  would lie on its back behind the shoulder all match. **Decide which way a thing worn on an arm faces from the arm's
  own motion, not from the arm hanging.**
- **Two roots leave the bulb and wind down the arm**: a thick one swaying across each face (a straight band read as a
  hoop on a sleeve), weeping a bead of sap at every other knot, and a thin one ending in a bud at the wrist; thorns and
  leaves on them. **A vine is drawn on the front, the outside and the back only**: the arm's inner face is against the
  torso its whole length, so a vine "passes behind" there, as the kit's rings round an arm are three bars. `band` lays
  one over the arm's unrolled faces, cut upright on each edge's own corner, mitred at a bend.
- **Groups, a side**: `<Side> Arm` (still), `<Side> Head` (turns on its neck in the cup: a pitch that lifts the nose,
  then a yaw) and `<Side> Jaw` (on its hinge, a positive pitch opens it; it hangs on the head), on
  `<Side>ShoulderAttachment`; attach.json has each joint's `pivot` and `axes` (the left's X is the right's mirrored and
  turned round: a mirror turns a turn round).
- 92 meshes, **1,396 triangles**, its top 1.35 studs over the shoulders, a beak 0.75 past the arm.

### Limits and poses (`JOINT_LIMITS`, `POSES`)

- **Head**: 14 degrees up, 5 down, 14 either side. **Jaw**: hangs 20 at rest, shuts 20, alone opens 10 more (at 26 its
  chin was in the bulb). **It may open as much again as the head is lifted** (a spit: head back 14, jaw 24, a gape of
  44), which the game's clamp says.
- `check_joints`: seven whole poses and each joint alone at each limit, head and jaw against the body and the arm's
  pieces. `bites`: the pod's rule (the upper teeth outside a jaw drawn in 1.1 units; shut, the lower inside the skull).
- `check_swing`: both arms turned about the shoulders from 60 back to 180 forward with the heads at rest, and to 135 at
  their limits: nothing in the torso, head or legs. With its head lifted a frill's tips lean in over the shoulders'
  line, clear until the arm is nearly straight up: **the game holds the heads at rest past 135**.

### What its rounds of renders taught

- **Render it beside what it is a miniature of, turned the same way, before trusting it.** Alone the first head read as
  "the pod"; beside the pod's own (`Spitters_beside_pod.png`) its petals were dark paddles where the pod has broad
  blades, its sacs square windows, its beak a third of the head, its dome flat.
- **A broad blade grows from a narrow root inside the skull and is widest just outside it** (two stretches).
- **No freckles and no painted sac at this pixel**: on faces three pixels across a lighter pixel reads as noise and a
  painted glow as a window. What is small and must read is a piece (a stone, a thorn).
- **The pod's bulb is cut away under the jaw**, or the jaw has nowhere to open.
- **A paint reads where a pixel was DRAWN** (`Seen`, `carried`): the jaw is drawn shut and hung, the left is the right
  mirrored, the pose sheets turn whole arms; each move hands its paint the places back, so every side and pose is one
  painting and one picture in the texture.
- The pose checks ask a shape's box before the shape (`boxed`, `deep`): 45 swings of 92 meshes took minutes without.

### Paint

`PAINT`: Head, Vines, Leaves, Sap (which glows: `PAINT_GLOWS`); the thorns' ivory and the mouth's dark are
`PAINT_FIXED`. No tone is in two ramps. `export_obj.py`'s `GLOWS` names the sap for the mask.

### Into the game (the user's: "come with the bog monster class just like all the other class accessories")

`export_obj.py blocky/SpitterShoulders.bbmodel` (6 meshes, bleeding sides 0), `to_fbx.py` with `EQUIPMENT_CULL=1`,
`upload.py SpitterShoulders` (ids in `Equipment/asset_ids.json`), `build.sh` (its glow `build_models.luau`'s `Sap`: 0.6,
near-white), the Rojo swap through an empty file, `fetch_meshes.py`, `paint_map.py` (4 slots, 7 fixed colours).

- **The cosmetic**: `Data/Cosmetics/SpitterShoulders` (an Extra, `Glow` Sap, `Class` "Mandrake"), in the class's
  `Looks`: owned with the class, put into an empty Extra slot as the class is picked.
- **The motion** is `EquipmentWearController/Spitters` (stepped by `Joints`): a spring a joint on its Pivot's frame,
  every angle eased into `JOINT_LIMITS`, idle life that never lines up between the two, a snap at a kill, a duck at a
  blow, the class's casts through `EquipmentWearController.SpittersCue`; past 120 degrees of arm raise both go back to
  rest. Bursts are `bogFx`'s own templates in the look's painted sap; sounds `Spitter*` under `Sounds.Abilities`, silent
  until there.
- **What the films taught**: a kill snap that aims the whole turn at a body below and beside the shoulder sits pinned at
  the limits (a duck, not a bite): **a snap turns only part way** (`SNAP_YAW`, `SNAP_UP`, `SNAP_DOWN`) so its own rear
  and lunge show. The kit's `Spray` streaks are the giant's length even scaled down (more than one off a shoulder read
  as sparks), its `Mist` wider than the head and the roar's `Breath` wider than the body: none is thrown here.
- Films: `Assets/effects/spitters/preview_spitters.sh` (its stand-in's handles are anchored, so the film places each by
  its weld's `Transform`). Not checked: seen by eye in Studio, the Game place, a match's kills, a phone; the piece
  beside a held gun, the back gun or another class's parts; an unseen-face survey as the Giant Pod's.

## 74. A launcher that fires a toad, the animal sat high so its holder sees it (the Frog Launcher): baked and uploaded 2026-12-09, in the game

Tier 2's Mythic, the Mandrake bundle's weapon: `Assets/models/GunSources/FrogLauncher/make_froglauncher.py` (its
docstring has every part and why) on the Shark Launcher's kit (section 66). No concept was picked (the image tool
refused that day): the design is mine, on what section 66's rounds said.

```sh
cd Assets/models/GunSources/FrogLauncher
python3 make_froglauncher.py preview   # FrogLauncher.bbmodel (+ texture, + the bullfrog's), ../LeapFrog/, the checks, preview/*.png
hold/check.sh                          # preview/hold_third.png, hold_first.png, and what is inside the head and torso
python3 unseen.py                      # what no camera sees (exits 1 if a left-out face is seen): after any change of shape
cd ../BlockyPack && python3 bake.py Frog_Launcher LeapFrog   # then check_winding, export, upload, build as section 66
```

- **From the muzzle back**: a pale plank lip; a log cut down to a shallow dish of bog water; the toad in it; a magenta
  toadstool on a stalk out of the log's hollow, its cap against the toad's rump (the ram); the whole log with moss, vine
  bands, our skull cut through the bark to pale wood, five little toadstools along its top (the giant bullfrog's charge,
  `charge_cells`); the cut log's rings at the back round a knot hole with the next toad's eyes in it; a root for a keel,
  cut-branch grips in vine collars, a thorn trigger in a guard open at the top. The Mandrake's colours, the toad a
  yellower green than the vines so it separates. 4.4 studs, half the Shark Launcher.
- **Pieces**: `Ram` (slide), `Frog` (posed whole by `frogAction`), `FrogJaw` (turn of `JAW_GAPE`), and the bullfrog's
  plum twins `FrogBull`, `FrogJawBull` (`paint(groups, hide=BULL)`, `variants` "bull", as the black shark's;
  `GunPicture.HideTwins` hides a `Bull` twin as a `Black` one). Both launchers have a `Ram`: ViewmodelController says
  whose by the gun's hold. `guns.py` reads the generator's block "what guns.py reads for it" (`LEGS_TURN` is
  `-LEGS_TUCK`: `legs_parts` turns the corners by `-tuck`, and bake.py's turn is the corners' own).
- **The toad that flies is a model of its own**, `LeapFrog` (`leap_build`, legs stretched behind as a piece about the
  hips, Peak `LEGS_TUCK` for the landing), 268 triangles. **It is drawn twice the file's size** (`FrogCore.SIZE` 2): at
  the file's size it was a speck beside a zombie in the films.
- **Its hold is its own, "Frog"**: the Cannon's carry tipped up 6 degrees; first person smaller, lower, further right
  and tipped up 12 so the toad shows. **Open: not yet looked at in a playtest.**

### The kit this added

- **`extruded`: a (z, y) outline with a length along the gun**, one closed mesh (the trough's U, each turn of vine).
- **`check_flicker`: every face against every other**, a mesh's too. The kit's `check_coplanar` compares boxes only, and
  a mesh inside a mesh with its top level with the trough's floor flickered with every check passing. Two faces of
  different parts in one plane looking the same way may not overlap; run at rest, ram out, toad gone, croaking. **Take
  it to the next gun with meshes that touch.**
- **`filled`**: a flat end painted by a function of the pixel (bark round the log's rings).
- **`unseen.py` and `LEFT_OUT`: what no camera sees is not written** (the user: "it's the most optimized it can be?").
  `BlockyPack/bake.py` drops a box's face only where another BOX covers it, so on a gun of meshes everything buried
  against a mesh is drawn in the game. `unseen.py` draws every face as its own number from 120 directions, whole and
  close, and lists faces under 3 pixels in every picture: the launcher with the toad gone and the ram home and out (the
  toad leaves every shot, so nothing it covers may go), the toad alone shut, croaking and gaping, the flying toad alone.
  It found 152 of 1,192 triangles on the launcher. They are `LEFT_OUT_BY_PART` in the generator (a mesh face not
  written, a box's face given no texture; meshes still checked closed first). Baked for scale: the Boombox 886, the
  Laser Cannon 724, the Harpoon Gun 574, this one 1,116, the Shark Launcher 2,028.

### What its own rounds changed, before it was shown

- **The toad sat down in the log and the holder could not see it**: every outside picture was fine, and first person
  showed a brown log and two eye tips. The dish's floor is raised so the hump and eyes stand over the log's top. **Run
  the first-person frame before judging a launcher whose animal is at the front**: the shark lies along the whole
  launcher, a toad does not.
- **Leaves on the log's top stood between the eye and the toad**: they grow out of the front vine either side of its
  head, leaning well out.
- **A leaf's darker lower edge on a slant read as a checker**: only its upper edges are lit. **The toad was a wedge**: a
  station for its hump. **The toadstool read as a pink lump**: a wider rim with a pale spot each flat. **The knot hole's
  eyes as an L each read as angry**: two plain lit squares.

## 75. Horns and a tail in the statue's stone, cut cornerwise (the Gargoyle's own parts): in the game as Stone Horns and Stone Tail, the tail moving (Animations.md 53)

The Gargoyle's own parts (PlanCosmetics.md section 8: the wings went to its bundle, so a Gargoyle bought with Gems walks
in these alone; they must read without the wings and beside them).
`Assets/models/Equipment/blocky/make_gargoyle_horns.py` and `make_gargoyle_tail.py` on section 36's kit, as the
Minotaur's horns and tail (sections 40 and 43, whose curve, middle line and bones they import), in the wings' ramps
(section 62), from the statue's horns and tail (section 57). Cosmetics owned with the class
(`Data/Cosmetics/StoneHorns`, `StoneTail` with `Glow = "Gems"`, `OverAccessories`), first in the class's `Looks`; the
tail's motion is `EquipmentWearController/GargoyleTail`. Ids in `Assets/models/Equipment/asset_ids.json`.

```sh
cd Assets/models/Equipment/blocky
python3 make_gargoyle_horns.py           # GargoyleHorns.bbmodel, GargoyleHornsOnBody.bbmodel, attach.json; fails on a horn
                                         # not rooted in the head (check_rooted) or within 0.8 of a wing in
                                         # make_wings.py's POSES; prints its bend beside the statue's
python3 make_gargoyle_tail.py            # GargoyleTail.bbmodel, GargoyleTailOnBody.bbmodel, GargoyleClassOnBody.bbmodel,
                                         # attach.json (each group's pivot and axes); fails on the kit's checks, a root
                                         # that shows under the waist, a plug that leaves its piece or a pose in
                                         # something; a few minutes (41 poses)
python3 gargoyle_marks_preview.py        # preview/gargoyle_marks/: Horns_*, Tail_*, Class_*; earlier rounds in round1/, round2/
python3 gargoyle_marks_unseen.py         # every drawn face from 60 cameras, the tail in 41 poses: what nothing sees
```

Into the game as every worn piece (section 22's chain: `export_obj.py`, `to_fbx.py` with `EQUIPMENT_CULL=1`,
`upload.py`, `build.sh`, `fetch_meshes.py`, then `paint_map.py`): the horns on `HatAttachment`, the tail's nine pieces
with pivots and axes on `WaistCenterAttachment`, its amber mask at `build_models.luau`'s `Amber` (0.8).

### What the user sent back

- **"The horns don't look like something coming out of its head and rather look like something external, probably
  because of the base"**: round 1 stood each horn in a chamfered block with an amber gem (the statue's `Horn Root`, part
  of a grey skull there; on a player's own head it was a mount). Section 40's lesson a second time: **a class's body
  part is ONE piece of its own material from inside the body out**, nothing between it and the skin. The tail's stone
  base went too.
- **"The horns are too curved compared to the ones of the gargoyle statue"**: measured (the angle between the middle
  line's first and last stretches), the statue's turns 47 degrees in three straight stretches; round 1's turned 75 on a
  smooth curve and were thinner.
- **"The grown tail is more up than the other"**: the line started at the middle of the old wedge's FACE, so carried
  back to the skin along its 35 degree fall it met the back higher than the wedge sat. **A part moved back onto the body
  along a slanted line lands higher than what it replaces: place it by where it shows on the skin.** The line starts ON
  the skin (`ROOT_HIGH`; `on_skin` printed, the build fails under the waist).

### The horns

- **Drawn from the statue's own numbers** (`STATUE`), tipped 16 degrees as its head is as it perches (level, their
  points would be in the wings), thick as the statue's for their length.
- **Three things made a copy read more curved than its original**, found only by rendering the two side by side at one
  head width, turned the same way (`gargoyle_marks_preview.py horns`):
  - **The bend itself** (76 against 47).
  - **Where it stands**: the statue's horns stand on its skull's top corners. Leaving the head's SIDE, a horn has to go
    out before it goes up, and that alone is a crescent with the head's outline. The root is on the rounded top's
    corner.
  - **A smooth curve through a low-poly original's points reads more bent than the original**: at the statue's own 47
    degrees one smooth line still looked more curved than its three straight stretches, so the bow is eased (`BOW` 0.6:
    every handle drawn toward the straight line from root to point): 29 degrees.
  - And paint: a dark root, bands and grooves two tones down with a lit edge were STRIPES beside the statue's plain pale
    horn. Three bands lighter toward the point, a root one tone darker, rings one tone under their side.
- **One mesh a horn, out of the head**: its foot inside the round head, a small swell where it leaves the skin.
  `check_rooted`: every corner of the foot inside the head, every ring from the third on wholly outside. No block, band,
  gem or glow.
- **Cut stone, not painted round**: its section a square set CORNERWISE (`cornerwise`), a ridge up front and back, each
  of four sides one flat facet in one tone. **Paint a tapering facet by rows**: a tone asked of every pixel stepped
  along the ridges as L-shaped notches; read once a row at the row's middle, a ring is a clean line.
- **Amber in the rings was built and taken out before it was shown**: three orange bands on a horn are paint, not light.
- **The wings decide how far back a horn may go** (`check_wings`, the nine POSES only: flight poses are not measured
  against the horns).

### The tail

- **One middle line, the Minotaur's `Line` with its own handles**: out of the back's skin just over the waist, already
  falling (no arch at the root: section 43), down behind the legs as far off them as a walk swings them back, out along
  the floor and UP at its end, as the statue's curls round its plinth.
- **It grows out of the back** (`tail_root`, the horns' rule): its own first stretch, its foot sunk into the torso, a
  little thicker where it leaves the skin. No mount, no collar.
- **The blade stands upright, so its whole face is toward the camera behind the body**: section 43's finding (a tuft
  lying level points at that camera and is a dark square) turned round.
- **The blade** (`tail_blade`) is a kite whose rings are set cornerwise: four facets, four tones. **The knuckle** it
  stands in is a cornerwise block in the blade's plane, as the wings' wrists, amber in both faces (the one a camera
  behind sees once the end has curled up). **Four spikes** on the side away from the body, smaller each time: the row
  down the statue's back, carried on.
- **The stone is flat tones by the light** (each face's own normal), no rings at the joints: on a line that turns 150
  degrees a tone by the tail's own frame would light the curl from below.
- **Nine groups**: `Tail Root` (still), `Tail 1` to `Tail 7`, `Spade`. Pivots and axes as section 43's (pitch about X
  curls it up and away from the legs, then yaw). `check_joints` holds 41 poses clear of the body, the legs swung 30, the
  floor and the rest of the tail; a spike's foot is sunk where the next piece's plug is.

### How lean (asked of every first showing: done before each)

`gargoyle_marks_unseen.py` draws every face as its own number, one-sided as Roblox draws it, behind the stand-in body
from 60 cameras (every 30 degrees round, from 40 under to 60 over), the tail at every pose and every joint alone at each
limit. Slow (a triangle at a time in numpy). The horns came to 148 triangles, the tail 422, by fewer stretches and no
mounts.

Not checked: the horns against the Rex Skull or another helmet (they overlap, as the Minotaur's do), the tail against
the wings in a stroke past what the films drew.

## 76. A totem pole of three faces under a floating crystal (the Cursed Totem event's model): uploaded and in the Game place (2026-12-10)

The event's totem (PlanEvents.md section 6, item 14). `Assets/models/Events/CursedTotem/totem.py` on the statue's and
the giant skeleton's kits (sections 42 and 57), from the user's six pictures (a stone bird totem with wings, an obelisk
with floating shards, dark towers holding an orb in claws, a tower under red crystals, a chained monument, a horned
skull on a post). Round 2 (2026-12-10) is in the user's Blockbench; the glow's colour is theirs to pick.

```sh
cd Assets/models/Events/CursedTotem
python3 totem.py            # CursedTotem.bbmodel, tex/ (colour and glow maps), rig.json (6 bones); every pose's numbers;
                            # exits 1 on flicker, a foot not in its seat, three corners in a line, bones' pieces
                            # through each other, a carved piece off its face's flat, or a piece that changes shape
                            # with the pose
python3 totem.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
python3 totem.py glows      # preview/glows.png alone: the totem in each glow of GLOWS, side by side
python3 unseen.py           # the survey of section 72: drawn faces nothing sees, left-out faces something does
```

- **What it is**: a pole of three faces, the floor up: the **Maw** (a lip hung over a dark throat with the curse in it,
  a jaw with two tusks), the **Watcher** (one slit-pupilled eye under a brow, a wing of three feathers each side), the
  **Skull** (a horned beast's skull in bone, an ember deep in each socket, fangs over the collar under it). Over the
  skull, in a setting of four prongs between the horns, the **curse crystal** floats with four shards round it. A slit
  of the curse in a pointed frame on the Maw's sides and back and the Watcher's back; a claw of bone out of each corner
  of the foot. 12.0 studs tall, 7.0 across its horns, on a foot of 4 x 4; the pole itself is 3.3 wide.
- **The look**: the bosses'. A warm dark stone (nobody's ward: the statues are a cool pale grey with amber), a darker
  basalt for the foot and the collars, the bosses' bone, and ONE glow. **The glow is open**: `crimson` (the ground
  warnings' (255, 40, 125), a step toward red) is in the file; `violet` (the warnings' second colour, which the event's
  effects use) is `TOTEM_GLOW=violet`. Violet beside bone is also the Lich's.
- **1,181 triangles, 6 bones, one of it in a match**: `Root`, `Jaw` (the Maw's), `Eye` (the Watcher's), `Head` (the
  skull), and on the head `Crystal` and `Shards`. The survey finds no drawn face unseen and no left-out face seen.
- **The pole is one stack of rings** from the floor to the dome (a lip or a brow is a ring carried forward), so its
  faces share every corner; what stands on it has its foot inside it.
- **What floats over a bone that shakes is that bone's child**: with the crystal on `Root`, a skull tipped 7 degrees
  put its prongs through it.
- **A head that turns on a pole has a neck down into the collar under it**: seated flat, a tilt opened a gap over the
  collar and showed the skull's underside.
- **Feathers from one point at one length are a hand's fingers** (round 1 of my own): a wing's roots are spread down
  the side, the longest highest and behind, each over the next.
- **What is carved on a face stays on that face's flat** (the user's, round 2: "they go up and down to the bevel which
  they shouldn't ... they should be inside the square and don't go on top of the bevel", of the four rune frames). A
  frame, a socket or a lid is sized FROM its face: `flat(rows, first, last, k)` is what a face has between its bevels
  and inside its cut corners, `lens` stands its points a margin inside that, and `carve` / `check_carved` fail the
  build on anything off it. The check also found the Watcher's lids and the Maw's mouth out over a cut corner.
- **A straight wall is one face** ("Make sure its the most optimized it can be", round 2): a lip is a ring carried
  forward, so each ring cut the sides and the back across for nothing. `merge_walls` joins a piece's faces that lie in
  one plane and share an edge while the result is convex, and keeps a corner on the middle of an edge only where a
  neighbour still has it as a real corner (then the face is fanned from a corner in line with none of them), so no
  edge has a corner on one side only. With the prongs' and the ridge's waists and the neck's cut corners gone: 1,261
  to 1,181, nothing seen changed. What is left is all seen (`unseen.py`); the next cuts would be shapes (a claw of
  three stretches, a dome of one).
- **In the game** (the user's "go on and use the totem model", crimson picked): `export.py` writes four meshes in the
  Witch's export format, turned half round so it faces -Z and stands on y = 0: `Body` (stone, basalt, bone and dark
  on the colour map, a SurfaceAppearance) and the curse as plain Neon parts in crimson, `Glow` (the eyes, throat,
  embers and rune slits), `Crystal` and `Shards`. `build_local.sh` makes `cursed_totem_local.rbxmx` (mesh files, for
  ror); the Witch's `to_fbx.py` with `TO_FBX_EXPORT=<this folder>/export` writes and reads back the FBX; `upload.py
  --go` (ids in `asset_ids.json`), `tools/uimatt/strip.py` on the upload, `build_model.luau` (checks each mesh came in
  at its place and size) and `put_model.py` (into `ReplicatedStorage.Models.Events`, the place saved).
  `EventsController.Totem` beats every Neon part, floats `Crystal` and `Shards` off its root (a bob and a turn each way)
  and turns the totem to face its own player as it falls.
- **Found in the first match (2026-12-10): only the crystal showed.** Two faults. The upload comes back pivoted at
  its middle (the `WorldPivot` `build_model.luau` writes is lost on the way), so the controller now stands it on the
  bottom of its bounds and the place's copy was re-pivoted at its foot. And its pieces rode the root on
  `WeldConstraint`s, which take the offset the parts have as they enter the world: the root had been moved 120 studs
  up for the fall by then, so the body hung that far under it and fell through the floor. A piece that rides a root
  moved before it is parented goes on a `Weld` with its `C0` written.
- Not done: the rig and clips (the jaw, the eye, a fall pose): it ships as four rigid meshes, no bones. **The export gives the glowing faces their own MeshParts named `Glow`** (eyes, throat, rune slits, crystal,
  shards: the crystal and the shards a part each, so they can bob and turn): `EventsController.Totem` beats the curse by
  writing those parts' colour, and a `SurfaceAppearance.Color` write would tint the stone with it.

### The same totem painted in pixels: picked, uploaded and in the Game place (2026-12-10)

Asked for "the texture of the cursedtotem pixelated just like the weapons and the wooden chest", as a variant to go
back from. `totem_pixel.py [preview]` beside `totem.py` imports it, builds the same 1,181 triangles on the same six
bones (the two files' corners are the same 854) and writes only its own files (`CursedTotemPixel.bbmodel`,
`tex/CursedTotemPixel_*.png`, `preview/pixel_*.png`; `pixel_views.py` draws them with `bbrender`). Nothing of the flat
totem is rewritten, so going back is deleting those. The paint's method is Textures.md section 4, "Depth painted from
the model".

- **In the game** (the user's "upload the new CursedTotemPixel", 2026-12-10): `export.py` now exports this one (`export.py
  flat` the old look): the same four meshes on the same corners, but every face on a picture of its own, so **a change
  of paint is an upload of the meshes too** (new UVs), not only of the map. Every part wears the 256 x 240 colour map
  and its glow twin (a SurfaceAppearance each, the curse's emissive 2, the stone's hollows 1, tinted crimson), so the
  painted crystal facets, the eye's rings and the throat's tones show; the curse is no longer Neon. `build_model.luau`
  writes `Pixelated` on every appearance and `EventsController.Totem` beats the glow through their `EmissiveTint` (free:
  no Humanoid and no skinned mesh, loose parts welded to a root). The local file samples copies scaled up 8x by nearest
  (`_local`), as ror has no Pixelated. Ids in `asset_ids.json` (the flat upload's under `flat`); the same `to_fbx.py`,
  `upload.py --go`, `strip.py`, `build_model.luau`, `put_model.py` run as above.
- **Its skull is the Fiend's since 2026-12-23** (`skull3/totem3.py`: everything under the skull, the horns, the crystal and the
  bounds as they were, 1,295 triangles): `build_local.sh` exports it and copies it over the live files, then `to_fbx.py`,
  `upload.py --go`, `strip.py`, `build_model.luau`, `put_model.py game lobby afk` (the Lobby holds it too). Its texture pack is
  `packs` in `asset_ids.json`. The skull before: `versions/before_skull3/`.

- **11 pixels a stud in its file, 7.3 as the game draws it** (grown 1.5 times: section 90). The totem is 132 pixels
  tall, a wall of the pole about 27 x 21, the Watcher's eye 17 across. `TOTEM_PX=16` writes a finer one beside it.
- 732 pictures (a flat of a piece each), 464 different, on a 256 x 240 map with its glow map as its twin (the curse by
  tone, and the hollows' walls as it lights them).
- **The chest's `Picture` is copied, not imported**: `chest.py` retargets this kit's materials as it loads, so the
  totem cannot load the chest's files. The copy takes its frames and each bar's line by wrapping `tt.part` and
  `tt.stack` (a horn, a claw or a feather is a `chain`: its pictures run across its own line, and its rings are
  counted along its whole length).
- What it adds to the shape (paint only): courses of blocks in the foot, teeth cut along the collars, growth rings up
  the horns and claws, a quill down each feather, the seam down the skull's dome, a row of roots over its teeth, the
  Watcher's eye in rings out from its slit, the hollows lit by what burns in them, and the points of the crystal's four
  prongs alight.
- **In Blockbench** as the tab `CursedTotemPixel`, beside `CursedTotem`.

## 77. A chest whose lid, lock, handles and loot are bones, in the totem's look (the Wooden Chest): the pixel one uploaded and in the Game place (2026-12-10)

The events' Common chest (PlanEvents.md section 12). `Assets/models/Events/WoodenChest/chest.py`, on the Cursed
Totem's kit (section 76, which it imports and tells whose materials to use), from the user's four pictures (two
iron-bound plank chests with a great lock plate, two ornate ones kept for the rarer chests) and the game's own picture
of a chest (`Assets/ui/rendered/gem_chest.png`). Shown three times (2026-12-10): round 2 answered the notes below
("Definitely a lot better"), round 3 the one note that came back on it (the handles' lugs).

```sh
cd Assets/models/Events/WoodenChest
python3 chest.py            # WoodenChest.bbmodel, Coin.bbmodel, Gem.bbmodel, tex/ (colour and glow maps), rig.json (6
                            # bones, the poses); every pose's numbers; exits 1 on flicker, a foot not in its seat,
                            # three corners in a line, bones' pieces through each other, loot off its heap, a piece
                            # that changes with the pose
python3 chest.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
python3 unseen.py           # section 72's survey: drawn faces nothing sees, left-out faces something does (4 minutes)
python3 film.py             # preview/open.mp4 and open_sheet.png: the shake, the pop and the settle (2 minutes)
```

- **What it is**: two bowed planks a wall on four iron boots, a post up each corner, a foot rail and a rim band; a
  barrel lid of five staves (each facet a plank) with an iron arch over each end, a strap over the middle, a stud on
  each steep facet and a short spike on each shoulder; a shield lock with a keyhole hung on a pin in the seam; a bail
  handle on each end; a heap of Gold coins and five Gems that fills the mouth and rises into the hollow lid. 5.6 studs
  wide, 4.3 tall shut and 5.9 open (`SIZE` 1.25 grows the whole of it: a rarer chest takes a bigger one).
- **The iron is its rarity's colour** (Common's grey, cooled a step): a rarer chest changes that material and its
  trim. Gold and Gems are the only glow (`EMISSIVE`), seen only once it opens; the lid's inside is the wood as the
  Gold lights it (`lining`), which is what stands behind the heap for a player in front.
- **1,339 triangles, 6 bones**: `Root`, `Lid` (hinged at the back of the seam), `Lock` (the lid's), `HandleL`,
  `HandleR`, `Loot`. Round 1 was 1,100 with a heap half the size; the loot is 561 of it (it is what a player stares
  at). The survey finds no hole and 38 drawn triangles no game camera sees (the boots' soles, the rail's underside,
  the hinge leaves' edges): all open to the air, so all kept (below).
- **The coin and the Gem are the game's own pickups** (the user's, round 2), so each is also written alone
  (`Coin.bbmodel`, `Gem.bbmodel`) and budgeted as a thing that flies in numbers (section 58): the coin is 44 triangles
  (`coin`'s `vee` build: eight-sided, a bevel from each face to one edge round its middle, which is the rim that
  catches the light; a plain slice is 28 and reads flat, a bevel with a flat edge is 60 and looks the same at flying
  size: `preview/pickups.png`), the Gem 30 (a table, a crown, a pavilion). The game draws a coin from
  `ReplicatedStorage.Models.Coin` and `.Gem` (`CoinsController`, a coin 1.4 studs across, a Gem 1.2), and since
  2026-12-10 those are these two, painted in pixels as the pixel chest paints its heap's (the user's pick): `pickups.py`
  (each mesh alone, painted by `chest_pixel.py`'s `paint_coin` and `paint_gem` on a 64 x 32 map of its own, the glow
  mask the pixel chest's by tone), the Witch's `to_fbx.py` (`TO_FBX_EXPORT` this folder's `export/`),
  `upload_pickups.py`, `build_pickups.luau` (`local` for ror) and `put_pickups.py` (into the Game place, saved).
  `build_pickups.luau` writes Pixelated into the model (2026-12-10; `CoinsController` switched it before). Shown in a Studio playtest:
  `preview/pickups_pixel_studio.jpg`.
  - **A pickup shows both faces of its coin**, which the heap never does: a flat's rows run down its block's z on top
    and up it underneath, so the underside's picture is turned half round (`painted`), the skull's head toward -z on
    both, which is the spin's up (`preview/pickups_pixel_faces.png`).
  - **ror draws the map smooth** (it has no Pixelated), so the local file wears copies scaled up 16x by nearest
    (`*_local.png`): `preview_pickups.luau` then shows the pixels as the engine does, only its glow weaker.
  - Glow was picked in a Studio playtest on the flat round (`preview/pickups_glow_studio.jpg`: 0, 0.35, 0.7, 1, 1.5),
    coin 0.6 and Gem 0.45 (`GLOW_STRENGTH`): ror draws it weaker, and from about 1 the facets wash flat. The pixel
    Gem's underside, navy in ror, reads blue in the engine at 0.45.
  - A changed coin or Gem: run the chain again, its ids out of `pickups_ids.json` first.

### What the user sent back (round 1, their words)

- "'Handle Eyes L', 'Handle Eyes R' and 'Staple' don't have the face from below": faces I had left out because the
  survey said no game camera sees them. **A face open to the air stays**: the user turns the model over. Nothing is
  left out by hand now but the heap's own underside, which is shut in the body; the build's cull leaves out what is
  wholly inside another part, and that is all.
- "the hinges and the handle eyes ... are just a big square, also the lock has also a big square on top": **a fitting
  is modelled as what it is.** A hinge is a six-sided pin lying in the seam with a pointed leaf up the lid's band and
  one down the body's; a handle's lug is wide at the wall and round where the bail's bar turns in it; the lock hangs
  from an eight-sided pin, the shield's top inside it.
- "'Lid Arches' doesn't seem to be connected to 'Lid Rim', its even out of their range": the arch was 0.04 wider than
  the band and 0.02 short of its front. **What stands on a band takes the band's own numbers** (`ARCH_X1`,
  `ARCH_OUT`): its foot's corners are the band's, its faces go on from the band's, and the two share one tone.
- "'Rail' goes out in the corners": a square band's corner came out through a post's cut corner. The rail's corners
  are cut, so each ends inside its post.
- "'Body Studs' is just below the hinges which doesn't look right": the back has hinges and no studs; the ends have
  lugs and no studs; the front keeps two, either side of the lock.
- "they have a lot of space on the sides to occupy" (the loot): the heap is the mouth's own size and rises to a ridge,
  ten coins lie over its slopes (`on_heap`: each rests on the heap's own face there, its edge just under it), three
  stand in the ridge, the big Gem crowns it.

### What the user sent back (round 2, their words)

- "'Handle Lugs R' and 'Handle Lugs L' are inside of the sides of 'Handle L / R'": each lug stood as far out as the
  bail's side bar and was 0.06 into it. The bones' crossing check passed it, because a lug and its bail are a pair
  that is ALLOWED to cross (`tt.SEATED`: the bar turns in the lug). **A pair let off the crossing check gets a check
  of its own for where it may cross** (`check_lugs`: a lug is clear of every bar of its handle but the one that runs
  through it; it fails the old numbers).

### What its rounds taught

- **A lock hung from the lid hangs from the lid's LOWER edge, on a pin whose line the shield's back is in.** Hinged at
  the top of the rim band, whatever of it stood over the hinge turned into the lid, and with the lid up it stuck out
  as a visor. From the seam it hangs free, and with the lid up it falls across the lid's mouth, its keyhole still to
  the front, and lies ON the rim.
- **A shield with its top corners cut is a heart**, which means healing here (section 49): flat top, square shoulders.
- **A hollow thing with a brim is bars, not a block**: a band is four mitred bars (`band`), so the mouth has an inner
  wall and the loot stands in a bed under the rim. The lid's rim band, its staves and their lining end on one line
  over the mouth, so nothing hangs into it.
- **Poses are drawn with the rest pose's colours** (`posed`): a clip only turns bones, and the colour map is baked
  once. Building the model again in each pose lit the lid's inside as if it had always faced the camera.
- **A coin lying on a coin of its own tone is one blob**: each takes one of three tones by turns (`COIN_TONES`).
- **A heap that is lifted out of its box needs a deep foot**: the loot rises 0.4 with the pop, so the heap goes 0.46
  under the seam, or its underside shows over the rim.
- **The preview's halo is its own** (`views.shot`): the renderer's bloom whited out a heap of glowing coins.
- **Buried faces are left to the build's cull, never to a rule of thumb**: leaving out "what looks down out of a coin
  that lies in the heap" by its normal made 210 triangles of holes (the survey: left out and seen), because a coin
  laid ON a face has its lower half a hair over it. Sunk until its edge is just under the heap's face (`LYING`'s
  negative lift), its underside is wholly inside the heap and the cull leaves it out by itself: a lying coin draws
  about 27 of its 44.
- **A preview's floor reaches no further than its camera stands off**: a camera 40 studs from a floor 60 across has
  floor behind it, and the renderer drew that over the whole picture (a blank first hero). The cameras stand 70 off.
- **Blockbench (5.0.5, through the MCP)**: a tab the user has turned a group in is unsaved and theirs, so each round
  is loaded beside it under its own name with a path not on disk (`WoodenChest round 3`; section 22's rule).
  `delete_offscreen_view` answers "onContextMenu is not defined" and has deleted the view all the same.
- Not done: the rig and the clip (film.py's curves are the ask: a shake that grows, the pop, springs let go), the
  parachute it falls on, the upload, and the three rarer chests.

### The same chest painted in pixels: a variant, shown 2026-12-10, not picked yet

Asked for "the texture of the chest pixelated just like the weapons", as a variant to go back from.
`chest_pixel.py [preview]` beside `chest.py` imports it, builds the same 1,339 triangles on the same six bones and
writes only its own files (`WoodenChestPixel.bbmodel`, `tex/WoodenChestPixel_*.png`, `preview/pixel_*.png`;
`pixel_views.py` draws them with `bbrender`). Nothing of the flat chest is rewritten, so going back is deleting those.
The paint's method is Textures.md section 4, "Pixels on a model that is not built on the pixel grid".

- **8 pixels a stud, the game's** (section 90; first painted at 11, which `CHEST_PX=11` paints again): the chest is 45
  pixels wide (62 at 11), a coin 7 (11). `CHEST_PX=16` writes a finer one beside it (`WoodenChestPixel16`): its marks
  (the coin's skull, a rivet) shrink and the wood reads busier (`preview/pixel_hero16.png`).
- 637 pictures (a flat of a block each), 207 different, on a 256 x 128 map (256 x 208 at 11) with its glow map as its
  twin (Gold and Gems by tone).
- The coin and the Gem the game draws (`Coin.bbmodel`, `Gem.bbmodel`, uploaded) are still the flat ones.

### In the game: the treasure hunt's chest (2026-12-10)

The user's "Upload the 'WoodenChestPixel' into the game" (for the treasure hunt, Architecture.md). A MeshPart a bone,
so the game turns its joints itself (no rig, no clip):

```sh
cd Assets/models/Events/WoodenChest
python3 export_chest.py        # export_chest/: Body (the Root's pieces), Lid, Lock, HandleL, HandleR, Loot, turned
                               # half round (faces -Z on y = 0), each bone's pivot and parent in the manifest
TO_FBX_EXPORT=$PWD/export_chest blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_chest.py --go   # the FBX, the colour map and its glow (ids in chest_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/Events/WoodenChest/export_chest/WoodenChest/upload.rbxm \
    Assets/models/Events/WoodenChest/export_chest/WoodenChest/upload_stripped.rbxm Tags
lune run Assets/models/Events/WoodenChest/build_chest.luau [local]   # wooden_chest.rbxm (or _local.rbxmx for ror)
python3 Assets/models/Events/WoodenChest/put_chest.py               # ReplicatedStorage.Models.Events.WoodenChest
```

- **Its own export folder** (`export_chest/`, meshes in `export_chest/meshes`): `pickups.py` writes
  `export/manifest.json` whole and empties `meshes/`.
- **Each moving part holds an Attachment `Joint` at its bone's pivot** (the lock's on the lid), **written as its
  `CFrame`**: lune saves no `Attachment.Position` (an alias), and the first put's every joint came in at its part's
  middle, so the lid swung about its centre in the game (the user's screenshot, 2026-12-10). Read a joint back in
  Studio after a put (`Lid.Joint.Position` is (0, -0.99, 1.82)); `huntPieces` hangs
  each on a Motor6D from the root (the lock from the lid) and poses it by `Transform` with the chest film's curves
  (`film.py`: the rattle, then the pop on springs let go). **The export's half turn changes the sign of a turn about x
  or z**: the lid opens by +lid degrees about the game's x, a handle swings by -s x swing about its z. The first check,
  on a copy posed in a playtest, built its own joints and so passed with the file's wrong; checked again through
  `huntPieces` itself (the hunt film and a playtest, the lid on its back hinge).
- Every part wears the colour map Pixelated and its glow twin (0.6, the Gold's light), set once in the file.
- 1,339 triangles in six MeshParts; ids `chest_ids.json`. A changed mesh needs `model` out of it (and the upload
  files deleted); a changed map, `color` and `emissive`.
- The game's lighting (ColorCorrection Saturation 0.85) draws its wood redder than the renders.

## 78. A cluster of cut crystals on a lump of rock, laid from six prisms (the meteor shower's crystal): uploaded and in the Game place (2026-12-10)

What a meteor leaves in its crater (PlanEvents.md section 6, item 7), drawn by `meteorPieces`.
`Assets/models/Events/MeteorCrystal/crystal.py`, on the Cursed Totem's pixel kit (section 76, whose `Picture` it
imports), from the user's ten pictures (clusters of cut prisms, some on rubble, violet to pink to ice blue) and the
effects' own three colours (`meteorFx.CRYSTAL`). Asked for with "variants in positions, rotations and maybe colors so
all the crystals pack are not the same" and a texture moved over it as Ballarc's aura shell has.

```sh
cd Assets/models/Events/MeteorCrystal     # never crystal.py alone: enemy kits import it, and run by itself it writes unconnected pixels (135)
python3 connect_crystal.py    # MeteorCrystal.bbmodel (six clusters side by side, a colour map a colourway), tex/ (three
                              # colour maps, their one glow map), layouts.json (every cluster as the game builds it);
                              # exits 1 on a prism not seated in its rock, a prism through another, or flicker
python3 connect_crystal.py preview  # the same, and preview/*.png (views.py: no Blockbench needed)
python3 shimmer.py            # tex/MeteorCrystal_shimmer.png (the shine's tile), preview/shimmer.mp4 and its sheet
```

- **Variety is poses of six meshes**: six prisms (`KINDS`: Spire 9.4 studs tall, Tower, Pillar, Blade, Stub, Shard
  3.5; 12 to 28 triangles each) are built and painted once, standing upright. A cluster is a **layout**: which prism
  stands where on its rock, leaning which way, turned how far about itself, in which of its colourway's three colours,
  and the mining step that breaks it off (`meteorPieces`' PRISMS as data). Four layouts (Spire, Twin, Fan, Lean),
  three colourways (`PALETTES`: Amethyst, Frost, Rose: a main colour, a second and a third), any turn about itself.
  `layouts.json` holds each prism's place and turn for the game.
- **A prism is wider at its shoulder than at its root** (`root` 0.68 to 0.76): the prisms of a tight cluster part as
  they rise, so none goes through another (`crossings` fails the build on 0.03 of a stud, out of the rock). Its sides
  and the facets of a cut crown are each one flat: the shoulder ring is the root's own outline at another size, and a
  table is cut across a point, so each facet lies in a facet of the point that was cut off.
- **The kit's hull needs a looser flat here** (`sk.hull` at 2e-5): it rounds corners to a millionth of a stud and
  then calls four corners flat only within a millionth, and a table cut across a crown came out as slivers (a Stub of
  39 triangles for 28).
- **A rock a layout**, the rock's one mesh: a mound whose outline goes round its own prisms' feet (one outline at
  three sizes, so every wall is one flat face: a hull of loose points was 44 triangles in 19,000 pixels of map a
  rock, the flat walls 50 in about 10,000), five lumps against its skirt and three buds of crystal on it. The lumps
  (three of them) and the bud are kit pieces as the prisms are, painted once; a rock leaves out the faces of each that
  are wholly inside it. `seat` sinks every prism until its whole root is inside the rock and fails one that stands
  off it; a prism's foot is left out only because it is inside the rock wherever that prism stands (the build
  proves it over every layout).
- **Three colour maps, one mesh, one glow map**: a colourway is a ramp, so every picture is painted once in tones and
  drawn three times (`pack`); a prism wears the map of its colour, a rock its cluster's main one (its veins, buds and
  the light on it take that colour). 256 x 224 a map at the game's 8 pixels a stud (256 x 384 at the 11 it was first
  painted at: section 90). The rock's underside is one tone, so it is one pixel of map (`plain`).
- **284 to 322 triangles a cluster, in 9 meshes** (8 prisms and the rock), and 10 meshes to upload in all (6 prisms,
  4 rocks). Nothing is drawn inside another part but a prism's root in its rock, which is part of its sides.
- **The shine** (`shimmer.py`): a 128 x 128 tile of slanted bars of light with glitter in each one's wake, see-through
  elsewhere. Planned as a Decal on each prism moved through `UVOffset` over the map's UVs; **that drew nothing in the
  game**, and the game lays it as a Texture on a see-through shell of each prism (below, "In the game"), so the bars
  are laid face by face across the prism, not along its map's pictures. `shimmer.py`'s film still composes the tile on
  the maps.
- **In Blockbench**: `MeteorCrystal.bbmodel` is on disk (the Blockbench MCP refused the connection that day, so it was
  not loaded into the user's tab), read back and drawn with `bbrender` (1,853 triangles, each prism on its colour's
  map). A group a cluster: `Rock` (Mound, Rubble, Buds) and its eight prisms, numbered in the layout's order.
### In the game (the user's "upload the new meteorcrystal models ... with their maps and the shine", 2026-12-10)

```sh
python3 Assets/models/Events/MeteorCrystal/export.py   # export/ (10 meshes: 6 prisms about their feet, 4 rocks about
                                                       # the crystal's feet; maps and *_local copies) and
                                                       # src/Global/Client/Utils/meteorLayouts.luau (generated)
TO_FBX_EXPORT=$PWD/Assets/models/Events/MeteorCrystal/export blender -b --factory-startup \
    --python Assets/models/Abilities/Witch/to_fbx.py
python3 Assets/models/Events/MeteorCrystal/upload.py --go   # ids in asset_ids.json
python3 tools/uimatt/strip.py Assets/models/Events/MeteorCrystal/export/MeteorCrystal/upload.rbxm \
    Assets/models/Events/MeteorCrystal/export/MeteorCrystal/upload_stripped.rbxm Tags
lune run Assets/models/Events/MeteorCrystal/build_model.luau [local]   # meteor_crystal.rbxm (_local.rbxmx for ror)
python3 Assets/models/Events/MeteorCrystal/put_model.py               # ReplicatedStorage.Models.Events.MeteorCrystal
```

- **Templates a colour, clones a crystal**: `MeteorCrystal/<violet|pink|cyan>/<Mesh>`, 30 MeshParts on the 10 meshes,
  each wearing its colour's map and the one glow map (Pixelated, emissive 1). A runtime script cannot set a
  SurfaceAppearance's maps, so every colour a mesh can wear is its own template. A rock wears its colourway's main
  colour.
- **The shine is a Texture on a see-through shell, never a Decal on the prism.** The first put had a Decal `Shine` on
  every prism moved by `UVOffset`: the user saw no shine in the game. Now each prism carries a copy of its own mesh
  with no appearance, Transparency 1 and 0.05 studs wider every way, with the tile (`MeteorCrystal/Shine`, see-through
  0.15) as a Texture on its four sides and its top; `meteorPieces` moves `OffsetStudsV` a whole pixel of the tile at a
  time (1/11 stud: `StudsPerTile` 128 / 11, so a pixel of it is a pixel of the map), 30 pixels a second and three times
  that at the fuse's end, each prism's bars from a place of their own. Lit by the scene, a white Texture read grey
  (scratches, not light), so its `Color3` is 2.4 times white, a third of the way to the prism's colour. Lune cannot
  write a Texture's `ResampleMode`: `put_model.py` sets it Pixelated in Studio before it saves. Checked in a playtest
  (the shells, Pixelated, the offset climbing) and filmed in ror (`Assets/effects/meteor/preview/crystal`); not seen in
  Studio's own view (its capture draws no 3D view on this machine, 2026-12-10).
- **A crystal's layout and colourway follow the id of the meteor it came on** (`id % 4`, then `id // 4 % 3`;
  `MeteorCrystal` carries it), so every player sees the same one and the meteor that brought it wore its colour
  (section 79); its turn faces each client's camera (`EventsController.Meteor.facing`), its small prisms in front.
- A changed mesh: `model` out of `asset_ids.json` and `upload.rbxm` deleted, then the chain; a changed map, its own key.
- The meteor's own model is section 79.

## 79. A rock in fourteen plates round a heart alight, its breaks holding the crystal's own prisms (the meteor shower's meteor): uploaded and in the Game place (2026-12-10)

What falls in the shower (PlanEvents.md section 6, item 7), drawn by `meteorPieces`.
`Assets/models/Events/Meteor/meteor.py`, on the crystal's kit (section 78, which it imports with its prisms), from the
user's five pictures (two balls of dark rock cracked with lava, an orange crystal held in rock, a meteor in fire, a pink
and violet comet) and "make it how you think it would best for the style of the game".

```sh
cd Assets/models/Events/Meteor     # never meteor.py alone: enemy kits import it, and run by itself it writes unconnected pixels (135)
python3 connect_meteor.py    # Meteor.bbmodel (six meteors side by side), tex/ (four colour maps, their one glow map),
                             # layouts.json; exits 1 on a plate whose point leaves the heart, a seam under half a stud,
                             # a prism through a plate or another prism, daylight through the body, or flicker
python3 connect_meteor.py preview  # the same, and preview/*.png (views.py: no Blockbench needed; numbers.png names the plates)
python3 film.py              # preview/fall.mp4 and fall_sheet.png: it tumbles, opens and is thrown apart
```

- **A heart and fourteen plates, each plate a piece that moves** (the Boulder's rule, section 67): the game can open
  the seams as it falls and throw the plates as it lands, where stud chunks are thrown today. 5.8 x 5.3 x 6.0 studs,
  **304 triangles whole** (the heart 44, a plate 14 to 22), 272 to 312 as a layout draws it, in 13 to 15 meshes. At
  most a few are in the air at once. Every face is open to the air: nothing is left out, and nothing is drawn inside
  another part but a plate's point in the heart, which is part of its sides.
- **A plate is cut by planes, so it is one closed wedge** (`cut_plate`): its sides are the planes between it and its
  neighbours, all through ONE point a little out of the middle on its own line (so the seam is wider on a bigger
  plate, and its sides are triangles: `4k - 2` triangles for `k` sides); its skin is one flat, tipped a little off its
  line and at its own height, so neighbours meet in a step and it reads as broken rock, not a football; each cut edge
  is one flat through two feet that all lie one depth under the skin (`BEVEL`: no slivers), its width its own.
- **The heart has one face under every plate** (`heart_block`: the plates' own skins moved `DEPTH` in), so a seam's
  floor is an edge of the heart and a missing plate shows a whole face of it.
- **The break is picked, not typed** (`SEED`): plates are a spiral of points pushed off their places and settled part
  of the way (`directions`), each with a weight (a heavier one is a bigger plate). Of 200 breaks the one whose
  shortest seam is longest was taken (0.64 of a stud; the first tries had seams of 0.02). Weights wider than 0.9 to
  1.1 gave hair-long seams in every break.
- **A plate pushed out stays seated**: its point is inside the heart at the widest opening the game may ask (`OPEN`,
  0.6 of a stud), so the heart closes every seam. **Daylight is counted** (`see_through`: 40,000 lines through the
  body): none shut, 0.18% half open, 1.18% wide open (lines that skim along a seam at its rim).
- **Variety is a layout and a map** (`LAYOUTS`): which plates are missing and, with a crystal, which of the
  crystal's prisms stand in the heart there. Ember and Cinder are plain (one break, two breaks); Geode and Thorn
  carry a crystal (three breaks: a Stub and two Shards, a Pillar with a Shard and a Stub). Four maps (`WAY_ORDER`:
  fire, violet, pink, cyan): a plain meteor is fire, one that carries a crystal is its crystal's colour, so the two
  are told apart in the sky (`preview/match.png`: 40 and 80 studs).
- **The prisms are the crystal's own meshes wearing its maps**: nothing new to upload for them, and what sticks out
  of a meteor is what then stands in its crater. Each is seated in the heart (`seat`: sunk until its whole root is
  inside), leaning away from the plates named for it. **Their seats were searched, not typed**: every hand-set lean
  cut a neighbour plate or the prism beside it, and the plates move, so `crossings` checks shut, half open and wide
  open.
- **In Blockbench** as the tab `Meteor` (a group a meteor: `Heart`, `Plate 01` to `Plate 14` less the missing ones, then
  its prisms), seven textures (the meteor's four maps, the crystal's three: 256 x 96 and 256 x 224 at 8 a stud, each
  with its own UV size, which Blockbench 5 draws rightly).
### In the game (the user's "upload the new meteor models for the crystal rain ... the ones without crystals when it doesn't have crystals and the ones with crystals when it has", 2026-12-10)

```sh
python3 Assets/models/Events/Meteor/export.py   # export/ (15 meshes about the meteor's middle; maps and *_local
                                                # copies) and src/Global/Client/Utils/meteorShapes.luau (generated)
TO_FBX_EXPORT=$PWD/Assets/models/Events/Meteor/export blender -b --factory-startup \
    --python Assets/models/Abilities/Witch/to_fbx.py
python3 Assets/models/Events/Meteor/upload.py --go   # ids in asset_ids.json
python3 tools/uimatt/strip.py Assets/models/Events/Meteor/export/Meteor/upload.rbxm \
    Assets/models/Events/Meteor/export/Meteor/upload_stripped.rbxm Tags
lune run Assets/models/Events/Meteor/build_model.luau [local]   # meteor.rbxm (_local.rbxmx for ror)
python3 Assets/models/Events/Meteor/put_model.py               # ReplicatedStorage.Models.Events.Meteor
```

- **Templates a colourway**: `Meteor/<fire|violet|pink|cyan>/<Heart, Plate01 .. Plate14>`, 60 MeshParts on the 15
  meshes (304 triangles), each wearing its colourway's map and the one glow map (Pixelated, emissive 1). The prisms are
  clones of the crystal's own templates (`MeteorCrystal/<colour>/<Kind>`), nothing new.
- **Which meteor is which follows its id** (`meteorPieces.TakeRock`): a plain one is Ember or Cinder in fire; one that
  carries a crystal is Geode or Thorn in the main colour of the colourway its crystal will have (`paletteOf`, the same
  pick `NewCrystal` makes from the same meteor id), its prisms in that colourway's colours. Its sparks and light take
  the colour too (`meteorFx.NewCarrier(tint)`).
- **The heart is the one part placed**; every plate rides it on a Motor6D (`C0` its rest place, opened through
  `Transform` along its line, a whole pixel of the map at a time, written only on a new pixel), every prism on a Weld.
  The opening is the film's (`film.py`'s `opened`: wider on the fall's share squared, on a beat quickening 2 to 12 a
  second), each plate its own 0.8 to 1.2 of it, at most 0.59 studs (`OPEN` 0.6 keeps every point seated); the heart
  and the plates' glow climb 1 to 2.6 with it, in steps of 0.2.
- **Where it lands every plate is thrown** (`meteorPieces.BreakRock`): from the blow's heart, along its own line
  flattened (13 to 24 studs a second) and up (15 to 27), through `meteorFx.ThrowPlate` (a `thrownPieces` pool of 64,
  two low bounces, a quarter second lying, then sinking). Lying a second, a crystal meteor's glowing plates read as its
  crystal's loot (the first film). The stud chunks it threw went down from 10 to 4, grit under the plates.
- Checked: the films (`Assets/effects/meteor/preview/land`, `land_slow`, `shower`) and a playtest's client (every
  template found, plates opened and thrown, prisms in their breaks). A whole shower not yet played with it: the server's
  `event meteor` was not reachable from the MCP that day.
- A changed mesh: `model` out of `asset_ids.json` and `upload.rbxm` deleted, then the chain; a changed map, its own key.

## 80. The Wooden Chest's bigger brother: horns, violet enamel and a crystal held in talons for its lock (the Rare Chest): in Blockbench, round 2 (the claw seal, picked from five looks), not uploaded (2026-12-11)

The events' Rare chest (PlanEvents.md section 12). `Assets/models/Events/RareChest/rare.py`, from the user's six
pictures (an iron-bound chest with horned arch ends and a great lock plate, a bone chest with glowing eyes, a
stone-framed one, a navy and silver one with a violet crystal on its front, a winged steel helm chest with horns, a
gold horned one) and "noticed at a glance that is more special than the wooden one". One file builds it AND paints it
in pixels (every model is pixelated now: there is no flat round).

```sh
cd Assets/models/Events/RareChest
python3 rare.py            # RareChest.bbmodel, tex/ (colour and glow maps), rig.json (6 bones, the poses); every pose's
                           # numbers; exits 1 on flicker, a foot not in its seat, three corners in a line, bones'
                           # pieces through each other, loot off its heap, a lug in its ring's way, a piece that
                           # changes with the pose, a picture whose rows do not run level
python3 rare.py preview    # the same, and preview/*.png (views.py: no Blockbench needed; compare.png and match.png
                           # stand it beside the Wooden Chest's own file)
python3 unseen.py          # section 72's survey (4 minutes)
```

- **What it is**: the Wooden Chest's box (section 77) at `SIZE` 1.4 against 1.25, on the same six bones with the same
  pivots and the same poses (`POSES = ch.POSES`), so whatever opens the one opens the other. Dark walnut planks; every
  frame (posts, rail, both rim bands, the end arches) in Rare's violet as enamel; every fitting in polished steel
  (boots, hinges, studs, the strap with violet chevrons let into it, a ring on each end hung in one lug). A **horn** of
  steel up out of each end arch, curling in. Its **seal** is its `Lock` bone (round 2, below): a long cut crystal, its
  head in a steel yoke hung on the pin in the seam, gripped by two talons that go round it and close on its lower
  flanks; the crystal is the one thing alight while it is shut. Open: quilted violet velvet in the lid, and the Wooden
  Chest's own heap with three Gems more. 6.2 studs wide over its rings, 4.7 tall to its lid, 6.5 to its horns.
- **1,595 triangles, 6 bones** (Root 354, Lid 334, Lock 148, a ring 64, Loot 631). The survey: no hole, 33 drawn
  triangles no game camera sees (soles, the rail's underside, the hinges' edges), all open to the air, so kept.
- **What says RARE from 60 studs** (`preview/match.png`): the colour of its frames, the two horns on its outline and
  the lit crystal.
- **Imports, in this order**: `totem_pixel` (it wraps the kit's `part` and `stack` so a block keeps its frame, a
  horn's line and a spike's root), then `chest` (its kit, `pin`, `coin`, `cut_gem`, `loot`, `posed`, `check_loot`),
  then `chest_pixel` (the loot's painters). Then this file tells the kit whose materials to use, as `chest.py` does.
  `tp.RAMPS` and `tp.SHINE` take its ramps; `tp.pack` lays the map (256 x 336).
- **Nothing of a hung seal stands over its pin's line**: a feather 0.2 over it turned into the lid's band as the
  seal swung out 34 degrees (worked out before building). The wing's top edge is the shield's.
- **A flat edge is dead level or plainly sloped**: a feather's top edge 0.01 off level over 0.78 made a face the
  painter takes for flat (its picture's rows then follow the block's x, not the level) and the build failed on it.
- **Two leaves of one hinge are never one width**: thrown back, the lid's leaf has its sides in the plane of the
  body's and the flicker check finds them. The lid's is 0.01 narrower a side.
- **A horn on an arch is as wide as the arch at its root and swells after it** (root 0.30, then 0.38): at the root's
  width all the way it read as a needle from the front.
- **A ring hangs in ONE lug**, narrower than the top bar's inner length (`check_rings`, the Wooden Chest's round 3
  rule for a pair let off the crossing check).
- **In Blockbench** as the tab `RareChest` (loaded from its file). Not done: the export, the upload, anything in the
  game (the Epic is section 82, the Legendary section 83).

### What the user sent back (round 1, their words), and the seal picked from five looks

"Remake the lock of the rare chest, I don't really like it how it looks ... Make sure its the most satisfying and
juicier it can be. If you can, make variances so I can take the one I like the most", with a Blockbench close-up of the
seal: the shield, its three flat feathers a side, the pin across its top. My reading, not their words: three level
bars a side were blades laid on the planks, the pin was a bar as wide as the shield, and the crystal was a low
six-sided bump in a flat plate, so nothing on the chest's face had depth. Round 1 whole is in `versions/round1/`.

- **Five looks were built from one table for choosing, and the user took the claw** ("Go with claw"). Each was a
  builder on the same bone, pin and poses, checked as the chest is, drawn a row each on one sheet (the front,
  three-quarter, a side, its back alone, Ajar, Open, the whole chest, 30 studs: `preview/seals.png`) and opened as a
  tab of its own in Blockbench beside `RareChest`. `rare.py` builds only the claw now; the round is whole in
  `versions/round2_looks/` (its `rare.py` and `views.py` with the table `SEALS` and `python3 rare.py seals`, every
  look's file in `looks/`: put the two scripts back beside the chest's to run them).

  | Look | What it is | Triangles (round 1's: 152) |
  | --- | --- | --- |
  | `claw` (picked) | a long crystal cut front and back, its head in a yoke, two talons round it (`TALON`: the horn's own sweep, an enamel collar at each root) | 166 as picked, 148 now |
  | `medallion` | the biggest crystal, round, in a sunk field of enamel inside a thick eight-sided ring, four prongs | 168 |
  | `wings` | the shield and crystal between two wings of four ridged feathers, fanned out of one shoulder | 144 |
  | `star` | a round boss and crystal with eight rays, four long of steel and four short of enamel | 122 |
  | `keyhole` | the Wooden Chest's shield with a raised rim, an enamel field and a keyhole that is a crystal alight | 102 |
  | `blades` | round 1's, kept only to stand beside the others | 152 |

- **Look at the sister models' locks before offering looks**: the same morning the Epic Chest's session offered
  `Talons` (a crystal in bone talons, section 82) and the Legendary's lock is a sun with a keyhole alight (section 83),
  so `claw` is near the first and `star` and `keyhole` near the second. One idea goes to one chest.
- **What should read as cut is two faces that meet in a ridge** (a ray is four corners, a feather a roof over its
  outline): the paint gives the face toward the light the light tone and the other the dark, so each reads with no
  line drawn. A flat bar with a lit top row was a blade.
- **Feathers leave ONE shoulder, fanned, and lie over each other**, each one's back a step behind the last so no two
  share a plane, each built in a frame of its own so its pixels run along it. Level and apart they were knives.
- **A crystal with nothing behind it is cut on its back too**, and its head leaves its yoke through ONE face: under a
  yoke with a V foot the crown came out through the yoke's front as well.
- **A mark on a yoke over two collars is a face** (a chevron of enamel read as a smile under two violet ears): the
  yoke is plain.
- **The pin is thin and turned to a point each end**: with a head on each end it was a dumbbell at 72 triangles, with
  cut ends 60, eight-sided with points 30, and six-sided as the lid's hinges are 22.
- **A raised rim is a bar an edge, mitred, round a sunk field** (`rimmed`): the field's edge is inside the bars and
  its back a step in front of theirs, so nothing lies in one plane.
- **Rays out of one boss start farther out than they are wide** (`STAR_ROOT`): nearer, two crossed in the boss and
  shared their back's plane (the flicker check), and a ridge higher than the boss's face had its root in the air.
- **A hung piece may stand over the pin's line only as far as its back stands out in front of it**: the wing's top
  feather is 0.09 over the seam with its back 0.10 out, and clears the lid's band in every pose (the crossing check).
- **The pod's `kissing` is in the build for the seal** (two drawn faces lying on each other, looking opposite ways).
- The survey (`python3 unseen.py`, run for each look): the same 33 triangles as round 1, none on the seal,
  no hole. Looked at in Blockbench through an offscreen view (the claw, from the front and from between it and the
  planks): no black face, its back closed.
- **"This is the most optimized it can be?"** (the user, on the pick). The survey says what is hidden, not what is
  needless, so each piece of the seal was tried simpler and drawn close beside what was picked (the front,
  three-quarter, a side, its back, from under, Ajar). Kept, with nothing to tell them apart: the pin six-sided (8
  triangles), the crystal's back a point in place of a second table (10): 166 to 148. Tried and left: the yoke with
  no bevel (12 fewer, a flat slab at three-quarter), talons of four stretches (16 fewer, an elbow where the picked
  one curls). The yoke 32, the crystal 22, the pin 22, a talon 36.
- Not done: the export, the upload, the game. The Epic Chest's `Talons` look (section 82) is this idea in bone: one
  of the two chests takes another.

## 81. A drop pod whose four doors fall into ramps, every light a mesh of its own (the upgrade pod): round 2, uploaded and in the Game place (2026-12-11)

What brings the run's cards every three waves (PlanEvents.md section 3), to take the place of the pod of Parts
(`upgradePodPieces`). `Assets/models/Events/UpgradePod/pod.py`, on the Cursed Totem's kit and its pixel paint
(`totem_pixel`, sections 76 and 78), from the user's four pictures (two drop pods whose petals fall into ramps between
tapered fins, a station escape pod with hazard bands and running lights, a rescue pod in white and orange) and "make it
how you think it would best for the style of the game ... the most satisfying and juicier it can be".

```sh
cd Assets/models/Events/UpgradePod     # never pod.py alone: enemy kits import it, and run by itself it writes unconnected pixels (135)
python3 connect_pod.py         # UpgradePod.bbmodel, tex/ (the colour map and its glow map), rig.json (bones, the doors'
                               # open angle, the bay's numbers); every pose's numbers; exits 1 on flicker, a foot not in
                               # its seat, three corners in a line, bones' pieces through each other, a carved piece off
                               # its face's flat, two drawn faces lying on each other, a door under the floor, a rod
                               # off its door's pivot line, or a piece that changes shape with the pose
python3 connect_pod.py preview # the same, and preview/*.png (views.py: no Blockbench needed); `preview hero states`
                               # writes only those
python3 unseen.py              # section 72's survey: drawn faces nothing sees, left-out faces something does (4 minutes)
python3 film.py                # preview/open.mp4 and open_sheet.png: it wakes and opens (3 minutes)
```

- **It keeps what the pod of Parts has, restyled** (its colours are `upgradePodPieces.Palette`'s): white doors with a
  slit window and a gold band, a navy frame, a strip of light in four levels up each corner, a gold band under the
  roof, a beacon, a heat shield, vents, a bay behind each door. The pictures gave it its shape: a body that leans in,
  a fin up each corner on a foot of its own, doors that fall into ramps, hazard bands.
- **What it is**, the floor up: the heat shield (a dish of tiles, a bone); a skirt, and over it a sill a side set
  back, so each door hangs over a groove with a vent grille in it (the heat leaks out from under the doors); a fin up
  each corner that turns in over the roof and ends in the collar, four arrows of light climbing it; a door a side on a
  rod along its foot, with a slit window in a bevelled frame, the upgrade's two arrows (a die on the reroll's door), a
  hazard bumper over a kick plate, and inside a tread deck with arrows up the ramp and hazard rails; behind each door a
  bay with a screen and a pad; the gold band, the roof with a vent hood a side, the collar, and the beacon (a lid with
  an aerial that rises 0.85 and shows the lamp). 9.6 studs across its skirt (10.9 over its feet), 12.7 to its collar,
  14.7 to its aerial; open, 25 across its ramps.
- **1,344 triangles, 7 bones, 69 meshes, one 256 x 240 map** (256 x 432 at the 11 it was first painted at): `Root`, `Shield`, `Door1` to `Door4`, `Beacon`. By
  kind: the strips 208, the fins 104, the window frames 96, the band 88, the screens 88, the doors 72, the skirt 64,
  the pads 64, the vent grilles 64, the shield 60, the straps 56, the collar 54, the chamber inside it 12. Nothing is
  left out. The survey (below) is in its section.
- **`Door k` is the game's face k** (`upgradePodPieces`: the front turned k - 1 quarter turns to its right), so
  `Door4` is the reroll's and carries the die. My first numbering went round to the left: read the game's own
  `CFrame.Angles` before numbering a model's sides.
- **What glows is its own mesh**, so the game lights each through its own appearance (section 76: loose parts on a
  root, an `EmissiveTint` write is free): `Strip 1` to `Strip 4` (a level each, its four arrows one mesh), `Lamp`, a
  `Window` and a `Bay` a side (painted in greys: their appearance's `Color` is the card's rarity, Common as painted),
  `Vent` a side, `Nozzle` and `Shield` (the heat: dark as painted, their seams the glow map). The colour map shows the
  strips and the lamp lit. `views.py`'s `STATES` draws the pod as the game will light it (in the sky, down and hot,
  powered, open on a hand), `preview/states.png` is the whole sequence, and `film.py` plays it (the strips lit a beat
  apart, the beacon thrown up on a spring, each door falling faster until it slams and jumps once: the ask for the
  game's own curves, as the chest's film is).
- **A ramp flush with its floor is hinged on the door's INNER lower edge, over a groove** (`HINGE`): hinged on its
  outer edge, as the pod of Parts is, an open door's thickness stands as a step between the bay and the ramp. On its
  inner edge the door's thickness swings down outside the body, so the base is set back under each door (the sill's
  wall, 0.17 behind the door) and the skirt in front is low (0.55) so the ramp passes over it. The groove is where the
  vents are.
- **The open angle is solved, not typed** (`open_angle`: 98.85 degrees): a door turns until its lowest corner (its
  window's frame) is 0.02 over the floor. A proud thing on a door's outside is under the ramp once it is open: the
  window stands 1.5 studs from the ramp's end, the bumper near the hinge, where the ramp is high.
- **The rod is on the door bone's own pivot line** (`check_rod`): rod and door cross the same way in every pose, so
  the pair is let off the crossing check, and the check of its own is that the rod never leaves that line (section
  77's rule for a pair let off).
- **A slab with a hidden middle is four bars** (`quarter`): the skirt, the sills and the band are each a bar a side
  from the core's wall out, cut on the diagonals. As one ring each, the skirt's top, the bays' floor and the bays'
  ceiling were faces as big as the pod with a strip of each seen: 25,000 pixels of map for nothing. A bar's inner
  edge must be a square's (straight): round an eight-sided inner ring the bar is not convex.
- **Four sides alike are one painting** (`twin_key`): a picture that is another's twin (the same kind of piece,
  looking the same way out of its own frame, the same mask) takes that one's paint, so 634 pictures are 106 on the
  map. Each side's pieces are built in that side's own frame, the frames cleaned to whole numbers (`exact`); twins are
  matched within a tolerance, never on rounded keys (a plane at 0.625 rounded both ways and four fins were painted four
  times). The reroll's door is another door only on its outside.
- **A piece of several things is a picture a thing** (`ALONE`): a piece's faces in one plane share one picture
  (section 76), and the two arrows of one strip on opposite corners lie in one plane, so each side face of 43 pixels
  got a picture 130 x 33 across the whole pod (128,000 pixels on the first map). Strips, straps, pads and screens are a
  picture a block.
- **A picture one colour all over is one pixel** (`pack`, the crystal's rule, found by itself): the core's walls
  behind the screens, an arrow's rim.
- **The underside is designed twice** (the Shark Launcher's lesson, section 66): the shield is tiles round a nose
  plate, and under it the base is dark plates with a nozzle bell out of its middle, which is what shows when the game
  hides the shield and the pod lifts off.
- **The survey's cameras stay out of the body** (`inside`): a close view aimed at one side, walked all the way
  round, stood inside the core and against the skirt, where its near plane cuts the walls open: it reported the
  shield's left-out top as seen. With those cameras gone, in four passes (falling with its shield on, lifting off
  with it gone, doors half down, open): SURVEY2. The chamber's faces look in and are not asked of it.
- **What my own rounds changed, before it was shown**: light strips painted as rows of small chevrons were a
  checkerboard; the shield's tiles in half-offset courses were a brick wall; the roof's vents as steel boxes read as
  two eyes over a fin (now low hoods in the roof's navy, their mouths dark); a gold spike on the lid was a helmet's
  (now a mast with a cut gem); the fins' feet were pads the fin's own width (now flared to a toe); the hazard band was
  paint (now a bevelled bumper).
- **In Blockbench** as the tab `UpgradePod` (loaded from its file beside another session's tab; a reload closes
  this tab only, and only while it says saved).

### What the user sent back (round 1, their words)

"Make the inside too, just a little, just make sure it looks right to be seen, like 'Lid' is making zfightning in the
inside and the 'Fint Front / Back' are going through and showing in the inside."

Seen from the pod's middle (where Blockbench's camera ends when it is zoomed all the way in), the pod was a hollow of
back faces with the roof's inside open over it: the lid's foot flickering on the collar's top, the fins' sunk ends
standing in the roof. **Blockbench draws both sides of every face**, so the inside of a model is a view of it.

- **No two drawn faces lie on each other** (`kissing`: two faces of two blocks in one plane looking opposite ways,
  one over the other; the build fails on any). The kit's flicker check asks only about faces looking the SAME way,
  and its cull takes one of a touching pair out only inside one bone. The lid's foot is 0.05 IN the collar now. The
  check then found a second pair nobody had seen: the shield's top on the fins' soles.
- **What stands on a wall the inside is behind stands ON it, never through it** (`fin_inner`): a fin's inner face is
  its post's own face from the floor to the roof's foot (the roof's foot corners are that face carried up,
  `far(Y_ROOF)`, so it is ONE flat) and then the roof's own corner face to the collar. A face that lies on another
  block's face is taken out by the cull, so the fin ends on the wall and nothing of it is inside. It sinks only where
  it crosses the band and where it ends in the collar, which are walls, not rooms. Sunk 0.1 to 0.5 "to be connected",
  as round 1 had it, is a piece showing on the other side.
- **The inside is made, a little** (`inside`): a chamber within the core, a block's own faces turned round (wound
  the other way, their normals in), added after the cull so it is nothing's seat and hides nothing. Plated walls with
  a seam every 24 rows, a conduit of the power's light up each wall in brackets and on across the ceiling to a ring
  round the lamp's socket, plates on the floor round an eight-sided hatch. 12 triangles, three pictures (its four
  walls are one). It is sealed: a card's bay is closed by the core's own wall, so a camera inside sees a room and not
  the roof's back.
- **Nothing is left out any more**: the lamp's foot and the shield's top were left out as never seen, which seen from
  inside is an open tube and an open dish. Each is one tone, so one pixel of the map (6 triangles each).
- **A ring one pixel wide is dots on its slanted sides** (pixels that touch at corners): the socket's ring and the
  hatch's rim are two, counted in whole pixels (`ring_of`), so a slant steps a pixel a row.
- Checked in Blockbench itself (an offscreen view, the camera at the pod's middle, in a bay behind a shut door, and
  in the roof): `preview/inside_blockbench.png`. The offline renderer cannot stand inside a model.
- Not done: the export (a MeshPart for each bone's body and for each lit mesh, section 76's chain), the upload, and
  the game: `upgradePodPieces` builds the pod of Parts still. What the game needs from the model is in `rig.json`
  (the hinge, the open angle, the beacon's lift, the bay's floor, back and front, the die's side). The bay is
  shallower than the Parts pod's (its back wall leans in with the doors): the card stands at about 3.2 from the
  middle, not 3.35. The pod's own sounds and its banner are PlanEvents.md's.

### In the game: uploaded and in the Game place (2026-12-11)

A MeshPart a bone for the plain pieces and a MeshPart for every lit mesh, so the game turns the joints and lights
each light itself (no rig, no clip). The Wooden Chest's chain (section 77), with the pod's own copies beside `pod.py`:

```sh
cd Assets/models/Events/UpgradePod
python3 export_pod.py          # export_pod/: the 25 parts below, turned half round (Door1 faces -Z, the floor y = 0),
                               # each part's bone, pivot and the part it rides in the manifest; fails unless the map is
                               # tex/'s, the total is 1,344 and each door's open turn (below) lands on pod.py's Open pose
TO_FBX_EXPORT=$PWD/export_pod blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_pod.py --go     # the FBX, the colour map and its glow (ids in pod_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/Events/UpgradePod/export_pod/UpgradePod/upload.rbxm \
    Assets/models/Events/UpgradePod/export_pod/UpgradePod/upload_stripped.rbxm Tags
lune run Assets/models/Events/UpgradePod/build_pod.luau [local]   # upgrade_pod.rbxm (or _local.rbxmx for ror)
python3 Assets/models/Events/UpgradePod/put_pod.py               # ReplicatedStorage.Models.Events.UpgradePod
```

- **The parts** (25, 1,344 triangles; counted again in Studio): `Body` (the Root's, the chamber inside it included),
  `Shield`, `Door1` to `Door4`, `Beacon` (the lid and the aerial); and what glows, each riding its bone: `Strip1` to
  `Strip4` (a level each, its four arrows one mesh), `Bay1` to `Bay4` (a side's screen and pad), `Vent1` to `Vent4`
  and `Nozzle` (all the Root's, so they never move off `Body`), `Window1` to `Window4` (Door k's) and `Lamp` (the
  Beacon's). The shield is all heat: `Shield` is its whole bone. Part k of a sided kind is on Door k's side.
- **The frame**: `pod.py`'s turned half round about y, standing on y = 0. Door k is `upgradePodPieces`' face k
  (`CFrame.Angles(0, -(k - 1) * pi / 2, 0)`, -Z out of it): Door1 looks along -Z, Door2 +X, Door3 +Z, Door4 -X (the
  reroll's, with the die). The shield (to y = -2.1) and the nozzle (to -0.5) hang under the floor.
- **Each part on a bone but the Root holds an Attachment `Joint` at its bone's pivot**, written as its `CFrame`
  (section 77): a door's at (0, 1.2, -4) turned k - 1 quarter turns, so (4, 1.2, 0), (0, 1.2, 4), (-4, 1.2, 0), its
  `LookVector` out of the door; a window's is its door's; `Lamp` and `Beacon` at (0, 12.7, 0), `Shield` at the origin.
  Read back in Studio after the put, with each part's place and size.
- **A door opens by `CFrame.Angles(-math.rad(98.847), 0, 0)` in its Joint's frame** (about the hinge's own x, the
  head falling out along the Joint's `LookVector`): the half turn changes the sign of a turn about x or z, so pod.py's
  +98.847 about its side's x is -98.847 here, as `upgradePodPieces`' own `OPEN` is negative. On a Motor6D whose `C0` is
  the joint in the Body's space and `C1` the door's `Joint.CFrame`, that is its `Transform`; the window rides its door.
  `export_pod.py` checks the turn against `pod.py`'s Open pose, corner for corner. The beacon rises 0.85 up +Y.
- **Its pivot is lost on the way** (the file's `WorldPivot`, as section 76 found): `put_pod.py` writes it again in
  Studio, at the floor under its middle (0, 0, 0). Never stand it on its bounds' bottom: that is the shield's.
- Every part wears the colour map Pixelated and its glow twin, the appearance's `Color` white (the Window and Bay
  meshes are greys the game tints with a card's rarity), `EmissiveTint` white, `EmissiveStrength` 1 but 0 on the heat
  (`Shield`, the vents, the nozzle), as pod.py's `painted` state: the game drives each. The hull casts shadows, no
  light does; everything is anchored, no collision, out of every query.
- Seen with ror (`preview_pod.luau`, shut and with each door turned about its Joint: `preview/game_*.png`): the doors
  fall outward into ramps flat on the floor, the die on the -X door.
- 1,344 triangles in 25 MeshParts; ids `pod_ids.json`. A changed mesh needs `model` out of it (and the upload files
  deleted); a changed map, `color` and `emissive` (`export_pod.py` fails on a map that is not tex/'s: run pod.py first).

### The hull's heat in its glow map (2026-12-11, round 2 of the hot pod, VFX.md 88)

The user: "you could also use emissivemaps for the 'hot' effect just like we do for the weapons?" The Body wore the glow
map with nothing of its own on it. `pod.py`'s `heat_of` (`HULL_HEAT`, `HEAT_FULL`, `HEAT_TOP`, `HEAT_BANDS`) adds to
the Body's glow only, the colour map unchanged, so the pod cooled is the pod as it was painted:

- **Seams, not faces**: the outline of each face of the fins, posts and skirt (two pixels, only on their navy, never
  the gold or the hazard marks), and the roof vents' mouths. A whole face alight (the first take) washed the frame out
  pale cream at full heat and pink as it cooled: the engine multiplies the glow by the colour map, and the navy's blue
  stays under it.
- **From the floor up**: full to 2 studs, gone by 8.5, in four steps, each column's step a little off its neighbour's
  (the same on a face and its twin, so the map still shares their picture).
- **Dark as painted**: `build_pod.luau` puts `Body` among the heat's meshes (`EmissiveStrength` 0); the game lights it
  (`upgradePodPieces.Heat`: 3.5 at full heat, tinted `Palette.HullHeat` 255, 96, 24). `views.py` draws it so (`HULL`,
  `HULL_TINT`): `preview/states.png`.
- The map's pictures went from 106 to 111 (pictures that were one before differ by their heat now), so the UVs moved
  and the meshes went up with the maps; put in the Game place and saved (no blank meshes, pivot at the floor, Body's
  strength 0 on the new mask, read back). Its ids now are section 90's (at 8 a stud: model 123859244414512, colour
  124933940327266, glow 77268239753720; the upload before it is under `px11` in `pod_ids.json`).

## 82. The same box a third time: ebony and pink, a seam alight, crystals, and a heart of crystal in bone talons for its lock (the Epic Chest): in Blockbench, round 2 (its lock remade; the user picked `Talons`), not uploaded (2026-12-11)

The events' Epic chest (PlanEvents.md section 12: elites, shrines, the treasure bodies, the Cursed Totem's prize).
`Assets/models/Events/EpicChest/epic.py`, from the user's six pictures (a gold horned chest with pointed feet, a winged
steel helm chest whose face has glowing eyes, a navy and silver one with a violet crystal, a stone-framed one, a bone
chest with a fanged skull, glowing pink eyes and bones over its lid, an iron-bound one with spikes) and "make it how
you think it would best for the style of the game ... the most satisfying and juicier it can be". One file builds it
and paints it in pixels, as the Rare Chest's does (section 80).

```sh
cd Assets/models/Events/EpicChest
python3 epic.py            # EpicChest.bbmodel, tex/ (colour and glow maps), rig.json (6 bones, the poses); every pose's
                           # numbers; exits 1 on flicker, a foot not in its seat, three corners in a line, bones'
                           # pieces through each other, loot off its heap, a lug in its ring's way, a crystal's root
                           # out of its arch, a piece of the lock in the lid anywhere in its swing, a talon out
                           # across its plate's corner, a piece that changes with the pose, a picture whose rows do
                           # not run level
python3 epic.py preview    # the same, and preview/*.png (views.py: no Blockbench needed; compare.png and match.png
                           # stand it beside the Wooden and the Rare Chest's own files); `preview hero lock` writes
                           # only those
python3 epic.py locks      # the lock's looks (`LOCKS`) side by side: preview/locks.png, preview/lock_<look>.png (eight
                           # views of one), and each look's whole chest under locks/ for Blockbench; the chest's own
                           # files are not written. `locks Biter Talons` builds only those
EPIC_LOCK=Biter python3 epic.py   # the chest's own files with another look of LOCKS
python3 unseen.py          # section 72's survey (about 12 minutes)
```

- **What it is**: the Wooden Chest's box (section 77) at `SIZE` 1.55 (the Rare's 1.4, the Wooden's 1.25), on the same
  six bones with the same pivots and the same poses (`POSES = ch.POSES`), so whatever opens the one opens all three.
  Ebony planks; every frame (posts, rail, both rim bands, the end arches) in Epic's pink as enamel; every fitting that
  does not turn in bone, the Cursed Totem's own (its prize is this chest). The floor up: a **foot** of bone under each
  corner with a **claw** out of its cut outer corner; the **seam** between body and lid alight all the way round (both
  bands cut back to it: a groove, painted hotter toward the seam, Textures.md 4); the strap over the lid's middle in
  bone (the breastbone) with a **rib** each side of it, narrowing down to the band it stands on, a spike on each over
  the ridge; a **cluster of three crystals** up out of each end arch (the meteor crystal's own prisms, section 78) and
  a point of crystal on each of the arch's other stretches. Its lock, the `Lock` bone, is **a great heart of crystal
  on a plate of bone held by three talons** that come down from the pin in the seam (round 2's look `Talons`, the
  user's pick, below; round 1's was a horned skull). A ring of bone on each end.
  Open: quilted rose velvet in the lid, the Wooden Chest's own heap with six Gems more, and the skull hung across the
  lid's mouth looking out over it. 6.7 studs wide over its rings (7.4 over its claws), 5.2 tall to its lid, 7.2 to its
  crystals.
- **1,889 triangles, 6 bones, 30 meshes, one 256 x 240 map** (256 x 432 at 11; Root 458, Lid 430, Lock 157, a ring 64,
  Loot 716). By kind: the loot 716 (the heap and coins 412, eleven Gems 304), the feet 104 and their claws 80, the
  crystals 96 and the points 32, the arches 80, the posts 56, the hinges 100, the ribs 60, the lock 157 (its talons 92,
  its plate 26, its pin 26, its stone 13). Round 1's flat skull was 186.
- **The survey** (`unseen.py`; run again on round 2's skull: the same 48, none of them the lock's): no hole, and 48
  drawn triangles no game camera sees (the feet's soles 12, the
  claws' undersides 16, the rail's underside 6, the hinge leaves' edges 4, a ring's bar in its lug 2 each, the strap's
  foot 2, the staple's back 2, two facets of Gems), all open to the air, so kept (section 77). Its first run found 18
  more that were not: each post hung a sliver out past its foot's cut corner, so its underside was drawn. The cut is
  now as wide as the claw and no wider (`FOOT_CUT` 0.24 to 0.19), and the post stands wholly on its foot.
- **What says EPIC from 60 studs** (`preview/match.png`, `compare.png`): pink and black where the others are brown,
  the line of light round it, two clusters of lit crystal on its outline, and a heart of crystal alight on its front.
- **Each rarity has its own second material and its own shapes**: the Wooden Chest iron and spikes, the Rare polished
  steel, horns and wings, the Epic bone, crystals and talons. Gold is the Legendary's (section 83).
- **A thing hung on the pin has its crown IN the pin** (`SKULL`, `PIN_X`): the skull's dome narrows to the pin's own
  length, so the pin reads as the top of the skull. As a bar wider than the brain case under it, it was a flat cap.
- **Nothing of a hung thing goes into the lid anywhere in its swing, checked** (`check_swing`: the lock turned on
  its pin from 34 degrees out to -88, every 4, against the lid's blocks). Round 1's rule was "nothing over the pin's
  line" (section 80's, by hand), which kept the horns low and flat; a horn may stand over the line if it is far enough
  FORWARD (0.25 for 0.3 over it), and open, lying across the lid's mouth, its points stand over the lid's edge.
- **A tooth of three faces to a point is a needle from the front** (the totem's `tooth`, right on a jaw six studs
  across): a front tooth here is a block narrowing to a flat end, a fang a point with a waist (`spike`, `waist` 0.7).
- **A claw leaves its foot through one face** (a part that stands in another never comes out of its corner): only
  the foot's outer corner is cut (`foot_ring`), and the claw comes out of that cut along the diagonal. Cutting all
  four corners to get that one face was 48 triangles more.
- **A prism from another model keeps its own numbers**: `mc.gem` reads a prism's faces by heights in its own frame, so
  the prism is grown by `SIZE` in its numbers and stood in a frame that does not grow it; a frame that grows (`Sized`)
  made every crown facet a table. A prism has no `foot`, so its root in the arch has a check of its own
  (`check_crystals`).
- **Importing `crystal.py` sets the kit's `hull` to find flats within 2e-5** (its own fix for cut crowns) for every
  block built after it: nothing here changed by it, and every check passes with it.
- **In Blockbench** as the tab `EpicChest` (loaded from its file; round 2: 30 meshes, the look `Talons`); the
  bench's looks were loaded as tabs of their own from `locks/` for the pick. Not done: the export, the upload,
  anything in the game, and its clip (the Wooden Chest's poses and film are the ask). The Legendary chest is section
  83.

### Round 2: the lock remade, as looks to pick from; the pick is `Talons` (2026-12-11)

The user, with a close picture of round 1's skull: "Remake the lock of the epic chest, I don't really like it how it
looks ... the most satisfying and juicier it can be. If you can, make variances so I can take the one I like the most."
Round 1's was a plate 0.18 thick with two square sockets painted pink edge to edge, a nose of three pixels, four
teeth with gaps and thin horns held under the seam: every mark of the giant skeleton's "dumb" head (section 42: a box,
bright rectangles filling the sockets, a short nose, sparse teeth). That is my reading, not the user's words. `LOCKS`
in `epic.py` is the bench (`preview/locks.png`); `LOCK` (or `EPIC_LOCK`) is the one the chest's own files wear; round
1's renders are `preview/round1/`.

**The user picked `Talons`** ("Go with talons"), the one look with no face, over the house skull I had put in the
file. So the other four stay in `LOCKS` as the bench, and a chest's lock is not a face by default: put a jewel held by
something on the next bench first.

| Look | What it is | Triangles (the lock) |
| --- | --- | --- |
| `Fangs` | the house skull (the giant skeleton's mask, the Skull Staff's): a brow that juts and frowns over two real hollows, a small crystal deep in each, a nose hole, cheekbones, two rows of ivory fangs closed like a zip on a dark mouth, a horn out of each temple up and forward | 322 |
| `Biter` | the same skull with its jaws open on a cut diamond of crystal (the Cursed Totem's Maw), fangs over and under it, a ram's horn down round each cheek | 328 |
| `Watcher` | the totem's eye: a plate of bone, two lids (the upper a hood), one eye of crystal cut to a ridge with a slit pupil, a horn each side, three fangs under it | 200 |
| **`Talons`** (the pick, in the file) | no face: a great heart of crystal on a plate of bone, held by three talons that come down from the pin | 157 |
| `Round 1` | the flat skull, kept to stand beside them | 186 |

- **A face's hollows are modelled when the face IS the model** (`MASK`, `face_ring`): a skull is one stack whose
  stretch for the sockets and stretch for the mouth are SET BACK between stretches carried forward (the brow and the
  cheekbones, the upper jaw and the lower), with the nose's bridge and a temple each side standing between them, so a
  socket is closed round by bone on every side. The dark is then paint on a real floor. Round 1 painted the sockets on
  a flat face to save eight faces, and the face was a sticker.
- **A brow juts at its foot and leans back to the forehead**: its face catches the light and what is under it does
  not. As a level shelf it was one more band across a skull that is already bands.
- **Teeth are a zip**: the two rows half a tooth apart, small ones between two long ones at the corners, ivory on a
  dark wall (the giant's, section 42). Four teeth with gaps was round 1.
- **A stone in a mouth is a diamond**: a long six-sided one lay between the teeth like a tongue.
- **A ram's horn ends pointing forward and down**: curled on into a ring it was a cup's handle each side of the head.
- **A talon tapers and is thick where it leaves the pin**: 0.16 across all its length it was a wire handle.
- **A talon leaves its plate through the plate's face, checked** (`check_roots`): going sideways from its root, a
  side talon came out across the plate's corner (half through its face, half through its side). It now has a knuckle
  straight out of the face first and turns after it: one more stretch a side (16 triangles), the same outline from
  the front.
- **"Good, this is the most optimized it can be?"** (the user, on the pick; the fifth time it is asked after a first
  showing: section 72). What the pass found, face by face (every drawn face of the lock listed with where it looks):
  the plate's top face, drawn whole for a hair of it (0.01) that stood out of the pin's front flat. The plate's top is
  now inside the pin and the pin's lower front flat inside the plate (`CLASP_PLATE`'s 0.185: at 0.18 the pin's flat
  stood out of the plate instead and the count did not move), 2 triangles. Nothing else: no face of the lock under a
  pixel, no wall cut across for nothing, every stretch of a talon a bend, the stone's back and every root left out by
  the build's own cull. Not taken: the pin six-sided as the hinges' are (8 fewer; it is the pin all the chests' locks
  hang on) and talons of three sides (23 fewer; a talon then has an edge to the front and no face).
- **A stone's talons end ON its facets**: each point is worked out from the facet's own corners (their middle), sunk a
  hair, so no talon stops in the air over the stone or goes through it.
- **The lock's place in the rarities' row**: the Wooden Chest a keyhole, the Rare a winged crystal in a steel shield,
  the Epic a heart of crystal twice the Rare's size in talons of bone. I had called the looks with no skull too near
  the Rare's seal and put them last; the user took one.
- **Another session's tab can be the active one** (the Legendary Chest's, unsaved, while these were loaded): the looks
  were loaded and the active tab put back in one call, and looked at through an offscreen view with
  `capture_screenshot`'s `project` (an offscreen view draws the ACTIVE project unless told which).

## 83. The same box a fourth time: gold on royal blue, a crown on its lid and a sun with a keyhole alight for its lock (the Legendary Chest): in Blockbench, round 2, not uploaded (2026-12-11)

The events' Legendary chest (PlanEvents.md section 12: a boss's). `Assets/models/Events/LegendaryChest/legend.py`,
from the user's six pictures (a stone-framed chest, a navy and silver one with a violet crystal, a bone chest with a
fanged skull, an iron-bound one with spikes, a winged steel helm chest, a red chest in gold blades with its heap
showing) and "noticed at a glance that is more special than the wooden one ... the most satisfying and juicier it can
be". One file builds it and paints it in pixels, as the Rare and the Epic Chest's do (sections 80 and 82). Round 2
answered "this is the most optimized it can be?" (below).

```sh
cd Assets/models/Events/LegendaryChest
python3 legend.py            # LegendaryChest.bbmodel, tex/ (colour and glow maps), rig.json (6 bones, the poses); every
                             # pose's numbers; exits 1 on flicker, a foot not in its seat, three corners in a line,
                             # bones' pieces through each other, loot off its heap, a lug in its ring's way, a piece of
                             # the sun over its pin's line, two drawn faces of one bone lying on each other, a piece
                             # that changes with the pose, a picture whose rows do not run level
python3 legend.py preview    # the same, and preview/*.png (views.py: no Blockbench needed; compare.png and match.png
                             # stand it beside the other three chests' own files); `preview hero crown` writes only
                             # those
python3 unseen.py            # section 72's survey (about 12 minutes)
```

- **What it is**: the Wooden Chest's box (section 77) at `SIZE` 1.7 (the Epic's 1.55, the Rare's 1.4, the Wooden's
  1.25), on the same six bones with the same pivots and the same poses (`POSES = ch.POSES`), so whatever opens the one
  opens all four. Every frame (posts, rail, both rim bands, the end arches, the strap) is gold, the rarity's colour
  and the metal itself; the walls and the lid are royal blue enamel, the Gems' colour: it is made of the two things it
  pays. Hinges, lugs and the staple stay polished steel. The floor up: a **foot** of gold under each corner, its outer
  corner drawn out to a point along the diagonal (a toe); a flat wall a side, painted as two panels with a belt of gold
  where they meet; the body's band cut in teeth, the lid's set with a row of small Gems. **The lid is a crown**: a blue cap
  quartered by gold (the strap over the middle, a **ridge** along the top stave from the strap's side to each arch), a
  **crown** where they cross (an eight-sided band flaring up off the strap, a tall blade on each diagonal flat and a
  low point on each of the others, a great Gem standing in the middle), a **fleur** of three blades in a socket on each
  end arch, a point of Gem on each of the arch's other stretches, a sun rising in gold on each end's enamel. Its lock
  is **a sun** (the `Lock` bone): an eight-sided disc hung on the pin in the seam, a ray out of every flat but the one
  in the pin, the **keyhole alight** in its middle with what is inside (paint). A ring of gold on each end. Open: blue
  velvet in the lid with the sun's beams worked on it in gold thread, alight, the Wooden Chest's own heap with nine
  Gems more set in it, and the sun hung across the lid's mouth over it. 7.7 studs wide over its lugs (7.4 over its
  toes), 5.7 tall to its lid, 7.5 to its crown (which is 1.7 across), 7.2 to its fleurs.
- **1,779 triangles, 6 bones, 30 meshes, one 256 x 256 map** (256 x 416 at 11; Root 300, Lid 492, Lock 108, a ring 64,
  Loot 751): fewer than the Epic Chest's 1,918. By kind: the loot 751 (the heap and coins 414, fourteen Gems 337), the
  crown 132 (its base 38, its eight points 64, its Gem 30), the two fleurs 92, the feet 80, the arches 80 and their
  eight points of Gem 32, the posts 40, the hinges 88, the sun 108 (its disc 42, its seven rays 38, its pin 28).
- **Round 2, "this is the most optimized it can be?"**: round 1 was 1,959 with a clean survey. The survey finds
  faces nothing sees; these 180 were seen, a strip or a corner of each, and did nothing (section 76's lesson again).
  What finds them is each drawn face's share in the open (sample it, ask every other block of its bone): a face
  under a tenth in the open is a strip.
  - the keyhole as blocks a hair proud of the disc (22: walls showing half a pixel): it is paint, which is also
    sharper (`KEYHOLE`);
  - nine Gems tumbled on the heap by hand, each drawing most of an underside that was in the heap (30 to 60 by where
    they lay): each is **set** (`set_gem`: on the heap's own slope, leaned a little, sunk until its girdle is just
    under the heap's face, so the build's cull leaves its underside out), 22 triangles a Gem. Print each one's sink
    with `CHEST_GEMS=1`: one that straddles two of the heap's faces sinks to its table, so each lies on one face;
  - two more coins standing in the ridge (70), which also stood in front of the big Gem;
  - the walls' bow (24): 0.06 is one pixel here and only the paint's tones showed it, so the wall is flat and
    `paint_body` paints the panels' halves;
  - each post's two sides (16): cut 0.08 at each corner and standing 0.11 out, a strip half a pixel wide of each
    side was in the open. The cut is 0.115 (`POST_CUT`), so the cut corner meets the wall. With a bowed wall this
    put the wall through the cut corner (blue specks up the post): a flat wall is what lets it;
  - the rail's top (6): its bevel stopped 0.045 short of the wall, a lip under a pixel; it runs into the wall;
  - the hinge leaves' backs (12): the lid's, 0.04 into its band, came out of the band's cut edge by the seam (now
    0.06); the body's, 0.06 in, came out at their tips, where the band leans in with the wall (now 0.10).
  Each is in this file only. The other three chests' files are untouched: their posts, rail and hinge leaves are
  written with the same numbers, so the same strips are probably drawn there (not measured), and their Gems are
  tumbled. Their walls are planks, whose bow is their look.
- **What was looked at and left**: the rings (64 each, eight bars: six would be a nut), the crown's tall points (12
  each: plain, they are flat triangles and the crown reads as paper), the sun's bevel (16: it is the medallion's
  edge in the engine's own light), the 6-sided hinge pins and the 8-sided lock pin (the user's fittings), and the
  Wooden Chest's own heap and Gems (shared with a model that is in the game).
- **The survey** (`unseen.py`, run again on round 2): no hole, and 24 drawn triangles no game camera sees (the feet's
  soles 8, the rail's underside 6, the lid hinge leaves' edges 4, a ring's bar in its lug 2 each, the strap's foot
  2), all open to the air, so kept (section 77).
- **What says LEGENDARY from 60 studs** (`preview/match.png`, `compare.png`): gold and blue where the others are
  brown or black, a crown on its outline between two fleurs, and three lights (the great Gem, the keyhole, the row of
  small Gems). Open, the lid is a blaze of gold beams over the heap.
- **Each rarity has its own second material and its own shapes** (section 82): the Legendary's are gold and Gems, a
  crown, fleurs and a sun. Its three colours are gold, blue and the light.
- **A crown's tall points stand on its diagonals**: from the front, the back and each end the Gem shows between two
  of them; on the axes one stood in front of it from the four views a chest is mostly seen from. They lean out round
  the Gem, whose point is sunk in the band.
- **A thing wider than what it stands on flares up off it** (`CROWN`): the crown's foot is the strap's own width and
  lies on the strap's whole top, and it widens above. Sunk through the strap into the staves it would have come out of
  the strap's sides.
- **A bar that crosses another is two bars** (the ridge): one each side, from the strap's side to the arch's, lower
  than both so each end is wholly inside what it meets.
- **A flat thing on an outline is seen edge on from somewhere** (a fleur lies along its arch): each blade is a point
  with a belly both ways, so from the front it is a spear and not a sheet.
- **A foot with its corner drawn out, not cut**: the post stands wholly in it (the Epic Chest's survey found a post
  hanging over a cut corner), and it is 20 triangles against the Epic's 26.
- **A block that stands a hair proud of a face to be seen on it is paint** (the keyhole), and **a cut corner is as
  wide as its piece stands out** (the posts): otherwise a strip under a pixel wide is drawn as whole faces, and no
  survey calls a face unseen while a strip of it shows.
- **Two drawn faces of one bone never lie on each other looking opposite ways** (`check_kissing`, the upgrade pod's
  rule as a check here: Blockbench draws both sides and the user looks inside). Two bones' faces may: the lid shuts on
  the body.
- **In Blockbench** as the tab `LegendaryChest` (30 meshes and 1,779 triangles there as in the file). Round 1 was
  looked at from inside the lid and inside the body through an offscreen view: nothing flickers, the body is a solid
  block as the other three's are. Not done: the export, the upload, anything in the game, and its
  clip (the Wooden Chest's poses and film are the ask).

## 84. A drill rig whose motor rides down its gantry, every moving thing in room that is there (the Gem Drill): round 2, uploaded and in the Game place (2026-12-11)

What the party defends while it digs to four veins (PlanEvents.md section 6, item 18), to take the place of the drill
of Parts (`gemDrillPieces`). `Assets/models/Events/GemDrill/drill.py`, on the upgrade pod's kit (`../UpgradePod/pod.py`,
imported: its bars, checks and packer; section 81), from the user's five pictures (a cylinder rig with a glowing tank
and its toothed bit in an open ring of posts, a squat generator on four block feet with glowing tubes, two stepped
drill cones, a hazard-striped drill pod) and "make it how you think it would best for the style of the game ... the
most satisfying and juicier it can be".

```sh
cd Assets/models/Events/GemDrill
python3 drill.py               # GemDrill.bbmodel, tex/ (the colour map and its glow map), rig.json (bones, what each
                               # moves by, where the game hangs its effects); every pose's numbers; exits 1 on flicker,
                               # a foot not in its seat, three corners in a line, bones' pieces through each other, a
                               # carved piece off its face's flat, two drawn faces lying on each other, a turning or
                               # sliding piece off its seat's line, a foot off the floor, or a piece that changes shape
                               # with the pose
python3 drill.py preview       # the same, and preview/*.png (drill_views.py: no Blockbench needed); `preview hero
                               # states` writes only those
python3 unseen.py faces        # the survey: drawn faces nothing sees, and drawn faces of which only a strip is ever
                               # seen (DRILL_STRIP=0.34 lists more; 5 minutes)
python3 film.py                # preview/dig.mp4 and dig_sheet.png: it braces, spins up and digs (8 minutes)
```

- **It keeps what the drill of Parts has, restyled** (its colours are `gemDrillPieces.Palette`'s): safety yellow on a
  dark steel skid in hazard stripes, four legs that fold up its corners, a gantry of two columns and a crown with the
  beacon on it, two exhaust stacks, a drill string that spins and goes down, four vein lights. The pictures gave it
  the rest: the bit hung in an open cage where it is seen, an eight-sided drum for a housing, glowing tanks, a banded
  motor, block feet.
- **What it is**, the floor up: the skid (an eight-sided ring round the hole the bit goes down); a post up each
  corner and the bit hanging between them (a shoulder, three tiers and a point, each turned a sixteenth of a turn off
  the last, its top lips the thread); a leg on each post's head, between two lugs with the pin's head painted on
  each (a yellow arm, a steel ram, a foot that lies flat on the floor); the housing (a drum round a square bore, a tank of four cells between two steel
  caps on each wall, a grille on each corner face); two columns and the crown, the beacon, two stacks behind; the
  head (the motor: a banded drum that rides down the columns in a steel shoe round each, a flywheel on its front and
  its back);
  the string from the head's chuck down through the bore. 6.6 studs across its skid (10.1 over its feet), 14.3 tall.
- **1,184 triangles, 8 bones, 51 meshes, one 256 x 112 map** (256 x 176 at 11; 554 pictures, 116 different; round 1 was
  1,344): `Root`, `Leg1` to `Leg4`, `Head`, and the head's `Drill` and `Wheel`. By kind: the tanks' cells 96, the lugs
  96, the bit 96, the housing 80, the legs' arms 80, feet 64 and rams 32, the caps 80, the stacks 80, the skid 64, the
  posts 64, the beacon 62, the motor 60, the flywheel 56, the guide shoes 48, the string and its joint 44, the columns
  32, the crown 28, the chuck 22.
- **The pose in the file is the one it is judged in** (`Braced`: legs down, the head at the top). The game folds the
  legs for the fall: `rig.json` has the turn (-143.11 degrees about the pin, the foot swinging out and up). The
  pod's file is its shut pose because shut is how a pod is first seen.
- **How deep it is, is read off the model**: the head rides down 4 studs (`DROP`, the drill of Parts' own), the string
  and the bit with it, so the dig is seen from across the map. The crowd round a drill hides its lowest 5 studs
  (the films of the drill of Parts, `Assets/effects/gemdrill/preview/frames_a.png`): what tells a player something is
  over that line (the head's ride, the string turning between the columns, the tanks at 4 to 6 studs), and the bit in
  its cage is for the landing and the first bite.
- **Nothing goes through a wall, so there is no inside to fake**: a thing that moves through another moves in a
  hole that is there. The skid and the housing are each a ring of bars and blocks round a square hole (`ring_cut`,
  below), and the chuck goes down into the bore's mouth. Three pairs cross, each on its seat's own line: the string's
  head in the chuck, the flywheel's seat in the drum, a guide shoe on its column (`tt.SEATED`), and `check_lines_of`
  fails the build if one leaves that line (section 77's rule for a pair let off).
- **An eight-sided ring round a square hole is cut where no outer face is cut** (`ring_cut`): a bar behind each wall
  and a block behind each corner face, parted on the upright plane from a corner of the hole to the ring's own corner.
  Cut on the diagonals (section 81's `quarter`, round 1), every corner face was two half faces in two pictures, with a
  seam down the middle of each grille. Where a level is drawn in (a bevel) the ring's
  corner is kept ON that plane (it moves toward the hole's corner, not toward the middle), so the cut is one flat and
  the cull takes both pieces' faces on it. 144 triangles for the two rings where the diagonals took 200.
- **A leg is solved from where its foot stands**: the ankle 5.75 from the middle and 0.42 over the floor gives the
  arm's length and its lean (`LEG`, `BRACE`); the foot's frame is turned back by the lean, so it is level by itself
  and the build fails if its sole is not on the floor.
- **A lug's foot is all in what it stands on** (the plate's lower edge stops before the post's cut corner): a corner
  of it hanging over the cut left its whole underside drawn for a sliver. The survey's second list found it (below).
- **The cull asks only a bone's own pieces** (`hide_within`): the string's head is wholly in the chuck, which is the
  head bone's, and was drawn (6 triangles nothing ever saw). A piece that turns in its parent's socket on the
  socket's own line never leaves it, so its faces wholly inside are left out too.
- **The survey lists strips as well** (`unseen.py`): a face seen is not a face needed (section 83). For each drawn
  face, the most of it any camera saw, as a share of its own size; under a sixth is listed (`DRILL_STRIP`: a third
  lists more). Round 1's first run: 6 triangles never seen and 20 seen as a strip, of 1,398. Round 2, at a third:
  none never seen, 36 listed and kept: the bit's lips (12: the thread), the walls behind the tanks, the flywheels and
  the shoes (16: their margins are what is seen), the upper caps' undersides (8).
- **What glows is its own mesh** (section 76): `Vein 1` to `Vein 4` (cell k of all four tanks is one mesh, so the
  tanks fill from the bottom on every side at once), `Lamp` (in greys: its appearance's `Color` is the beacon's
  state), and the bit, whose flutes are its glow map (the game heats them as it grinds). **The yellow paint is in the
  glow map too, at half**: a `SurfaceAppearance.Color` can only darken a map, so the white flash the Parts had as a
  monster bites is each yellow part's `EmissiveStrength`, 0 until then. `drill_views.py`'s `STATES` draws each.
- **What my own rounds changed, before it was shown**: the flywheel with four spokes on the diagonals was an X in a
  dark octagon (now four holes and a hub); lit cells in
  the ramp's pale tones were white (Textures.md); a pin 0.2 across had a head too small to be a bolt (four pixels, and
  in round 2 paint); the back flywheel went through the stacks with the head down (the build's `Leaving` pose found it).
- **In Blockbench** as the tab `GemDrill` (51 meshes and 620 faces there as in the file), looked at through an
  offscreen view from outside, from inside the housing and the motor, close on a leg's lugs, on the shoes and on the
  stacks from behind. Round 1 is kept whole in `versions/round1/`. What the game needs is in `rig.json` (the legs'
  turn and their ankles, the head's drop, the string's and the flywheel's lines, the stacks' tops, the crown, the
  beacon, the cells, the hole); the export, the upload and the game are below.

### In the game: uploaded and in the Game place (2026-12-11)

The user: "Upload the new gem drill model into the game and remove the prototype made with parts." Section 81's chain,
with the drill's own copies beside `drill.py`:

```sh
cd Assets/models/Events/GemDrill
python3 export_drill.py        # export_drill/: the 13 parts below in drill.py's own frame, each part's bone, pivot and
                               # the part it rides in the manifest; fails unless the map is tex/'s, the total is 1,184
                               # and the legs' fold, the head's ride and the two turns land on drill.py's Folded and
                               # Dug poses, corner for corner
TO_FBX_EXPORT=$PWD/export_drill blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_drill.py --go   # the FBX, the colour map and its glow (ids in drill_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/Events/GemDrill/export_drill/GemDrill/upload.rbxm \
    Assets/models/Events/GemDrill/export_drill/GemDrill/upload_stripped.rbxm Tags
lune run Assets/models/Events/GemDrill/build_drill.luau [local]   # gem_drill.rbxm (or _local.rbxmx for ror)
python3 Assets/models/Events/GemDrill/put_drill.py               # ReplicatedStorage.Models.Events.GemDrill
```

- **The parts** (13, 1,184 triangles; counted again in Studio): a MeshPart a bone, `Body` (the Root's 570),
  `Leg1` to `Leg4` (44 each), `Head` (the motor, the chuck and the shoes, 130), `Drill` (the string and the bit, 140:
  the string has no glow, so the bit's heat is the whole part's), `Wheel` (both flywheels, 56); and what glows by
  itself, on the Root: `Vein1` to `Vein4` (cell k of all four tanks, 24 each) and `Lamp` (16).
- **The frame is drill.py's own** (x its left, y up, z its front, the floor y = 0), not turned: the drill of Parts
  faced +Z (EventsService/Kinds/Drill's yaw), as the model does. Leg k is drill.py's corner k - 1.
- **Each part on a bone but the Root holds an Attachment `Joint` at its bone's pivot**, written as its `CFrame`
  (section 77). A leg's is turned to its corner, `CFrame.Angles(0, -pi / 4 - (k - 1) * pi / 2, 0)` (z out along the
  diagonal), so `CFrame.Angles(rad(-143.106) * folded, 0, 0)` in it folds the leg up its corner, its foot swinging
  out and up. The head rides `CFrame.new(0, -4 * depth, 0)`; the Drill turns about +Y and the Wheel about +Z through
  theirs, both on the head (`gemDrillPieces` joins them on Motor6Ds whose `C0` is the joint in the parent's space and
  `C1` the `Joint.CFrame`, so each is its `Transform`). `export_drill.py` checks all four against drill.py's poses.
- **Its pivot is lost on the way** (section 76): `put_drill.py` writes it again in Studio, at the floor under its hole
  (0, 0, 0); read back, every joint where `rig.json` has it and no MeshPart blank.
- Every part wears the colour map Pixelated and its glow twin, unlit (`EmissiveStrength` 0) as it falls: the game
  drives each, as `drill_views.py`'s `STATES` judged them. A struck cell's `Color` white at 0.8 (a vein's flash
  up to 3.2), a cell not struck `Palette.GemOff` and dark; the beacon's glass its state's colour at 0.9; the yellow
  paint's half glow at 3 for a bite's flash (`Body`, `Head` and the legs); the bit's flutes `EmissiveTint` the meteor's
  fire, up to 9 white hot. The rig casts shadows, no light does; everything is anchored, no collision, out of every
  query.
- Seen with ror before the upload (`preview_drill.luau`, braced as built and folded with the head at the foot of its
  dig, lit: `preview/game_front.png`, `game_back.png`), then in the game's own films (VFX.md 90).
- 1,184 triangles in 13 MeshParts; ids `drill_ids.json`. A changed mesh needs `model` out of it (and the upload files
  deleted); a changed map, `color` and `emissive` (`export_drill.py` fails on a map that is not tex/'s: run drill.py
  first).

### What the user sent back (round 1, their words)

"It has orange in the 'Flywheel Back' and 'Flywheel Front' ... The warning line of 'Crown' should go around it to their
sides too ... 'Guide Arms R' and 'Guide Arms L' are not connected to 'Column R' and 'Column L', I don't know if it's on
purpose but they are disconnected completely, I suppose that it should be grabbed like with something to support
itself and go up and down, no? 'Stack L' and 'Stack R' should be mirrored? It has emissive maps in things like the
drill, right? Make sure its the most optimized it can be."

- **What rides on a rail holds it** (`Guide Shoes L` and `R`, in place of the guide arms): round 1's head rode
  OUTSIDE its columns on arms 0.08 clear of them, so that nothing went through anything, and read as not held at all.
  A shoe is a collar of four bars all the way round its column, fixed in the drum's side, its hole 0.03 INSIDE the
  column's faces: no gap to see, and no two faces in one plane. The column is the same from its pedestal to the crown,
  so the shoe crosses it the same way down the whole ride (`check_lines_of`), and its faces inside the column are left
  out (`hide_within`). Steel, so it stands off a navy column. 48 triangles against the arms' 40.
- **A mark with a job only its maker knows is a mistake to everybody else**: the yellow weight on the flywheels (so
  their turning could be read) was "orange in the flywheel". They are all steel now: four holes and a hub turn as well.
- **A band goes all the way round** (`paint_crown`): the hazard was on the crown's front and back only.
- **A left and a right piece are one painting, turned over** (`PAIRED`, `place_mirrors`): the stacks' shape was
  mirrored, but each was painted by itself and the model's own shadows fall one way (the light is over the viewer's
  left shoulder), so the right stack was not the left one's mirror image. A picture of a paired kind now takes its
  mirror twin's paint flipped, its corners on the twin's place on the map with across running the other way: 35
  pictures, the columns' and the shoes' too. Only pieces that ARE a pair: asked of every piece off the middle plane,
  a tank's left and right sides (lit and in shade on purpose) took each other's paint.
- **The emissive map** is `tex/GemDrill_emissive.png` (`preview/map_glow.png`), the colour map's twin; the tab in
  Blockbench holds the colour map alone, as every model here does.
- **Optimized again, 1,344 to 1,184 with the look as it was**: the two rings cut where no face is cut (56); the pins
  as paint on their lugs (48: each head stood 0.08 proud and the rest of it was inside the leg; section 83's rule,
  which round 1 had on its list of strips kept); the string's second joint, which sat in the bore until the foot of
  the dig (28); the beacon's cap to a point and its foot tapered under the lamp (20); a foot's outline one corner
  fewer (16); the shoes cost 8 more than the arms. **A list of strips kept, in a hand-over, is a list of cuts not
  made**: ask of every piece how it was cut up, and which of its faces are there only because of the cut.


## 85. Thirty-three small props from one kit, an icon each (the relics): round 3, uploaded, their icons rendered from them (2026-12-11)

**NOT THE STYLE ANY MORE (2026-12-22): never copy these shapes or this paint for a new model.** Sent back as "no detail"; section 131 is how a relic or a prop is
made now. What still holds here: the kit's mechanics, the user's notes on each relic, and the way into the game (export, upload, icons).

The run's relics (PlanRelics.md section 7 has each one's brief). `Assets/models/Relics/`: `relickit.py` (the kit) and
`relics.py` (a function a relic), on the Cursed Totem's pixel kit (section 76, whose `Picture` and packer it imports).
Asked for as "the relics models in bulk in our style".

```sh
cd Assets/models/Relics
python3 relics.py                 # <Name>.bbmodel a relic (its colour map embedded), tex/<Name>_color.png and
                                  # _emissive.png, Relics.bbmodel (all 33 on one shelf, a group a relic, each wearing
                                  # its own map); exits 1 on flicker, a foot not in its seat, three corners in a line,
                                  # two faces lying on each other, a block with a face twice, rows not level
python3 relics.py preview         # the same, and preview/sheet.png (each as its picture will show it), icons64.png
                                  # (the same at 64 px), turn/<Name>.png (six sides), maps.png
python3 relics.py unseen          # the survey: drawn faces no camera sees from anywhere round, over or under (30 s)
python3 relics.py joins           # what holds what: every pair of pieces that are in each other, and how deep
python3 relics.py buried          # every drawn face nearly all inside another block: a strip of it is all that shows
python3 relics.py 3 "Imp Bomb"    # only those: their numbers and previews
```

- **8 pixels a stud, a Blockbench unit a pixel** (0.125 studs, the equipment's): a relic is 14 to 23 pixels on its
  longest side, and every number of a relic is written in pixels (`P`, a frame that grows a pixel to 0.125 studs;
  `sk.UNIT = 8` for this kit only). Round 3: 24 to 328 triangles each, 5,510 in all (round 1 was 4,070: the user's
  "you can increase the poly count of each one for more detail"); a map of 32 to 80 pixels a relic.
- **A relic is one function**: it returns its blocks and its painters by piece (`@relic(number, name, rarity)`). The
  kit builds it twice (once to find its lowest point, then standing on the floor), culls, joins a piece's walls
  (`tt.merge_walls`), paints a picture a flat, packs the smallest map and writes the files.
- **The shapes** (`relickit.py`): `lathe` (rings up y: a jar, a keg, a bullet; `octo` an eight-sided row on whole
  pixels), `bar` (a bar bent along a path, ONE piece, its stretches sharing the ring at each bend: a boot, a horn, a
  stem), `plate`, `spike`, `ball`, `lump` (a bone's head), `coin` (the game's `vee` coin, cut in wedges when a bite is
  taken out of it), `cut_gem` (the game's Gem), `ring_bars` (a ring of eight bars round a real hole), `link` (four
  mitred bars), `scute` (a keeled scale: two flats meeting on a ridge).
- **A bent bar keeps ONE level picture a side when it is as thick all its length** (the boot, the tooth, the bat's
  fingers): its front is then one flat cut to a shape, painted as a sprite (`sprite`: lit and shaded edges counted off
  its own outline). Laid along each stretch's own line (`along=True`: the totem's horns' way), a FAT thing's pixel
  grid turns at every bend and its taper cuts every face in two triangles with a grid each: the first tooth was
  noise. `along` is for thin round things only (a horn, a fuse, a tusk, a leech).
- **What is in a jar is painted on its glass** (`glass(level, liquid)`: the liquid's colour under a level of the
  jar's own frame, its lit top row, one long glint), and **what must be seen whole stands out of it**: the Ghoul Eye
  is a ball in the jar's mouth, half out of the brine, because an eye inside an opaque jar is not there.
- **The hull's flat is loosened** (`sk.hull` at 2e-5, section 78's fix again): a ring mitred at a bend came out as
  two or three faces lying on each other (the Storm Horn was 188 triangles for 164), and no check saw it until the
  survey listed a face that the pictures plainly showed. `doubled` now fails the build on a block with a face twice.
- **A band's ends go INTO what it goes round**: a band built as a short wider stretch had an end face of its own, a
  ring a hair wide round the horn. Its first and last ring are now smaller than the horn there, so the cull takes
  them and the band reads bevelled.
- **Two knobs side by side are never the same size**: two equal lumps a stud apart share their top and bottom planes
  (flicker), and two a little different shared a bevel's plane by chance (the Hunter's Tally: z + y came out the same
  for both). Offsets that are not multiples of each other, and the check run again.
- **A flat of the hull is kept convex** (`relickit.hull`): the kit gives a flat every corner lying in its plane, in
  the order they stand round its middle, so a plate's outline with a dip in it (a corner INSIDE the flat) made that
  flat dip there and left the flat beside it standing over a gap 0.2 of a pixel wide (round 2's boot). Such a corner
  is dropped now; `DENTS` counts them (only the boot had one).
- **The survey** (`relics.py unseen`): 5 of 5,510 triangles are never seen (a flea's inner side, a cord end's back, a
  beetle's two inner leg faces): each is a face partly in another piece, so it is open to the air by the rule and
  kept.
- **In Blockbench**: `Relics.bbmodel` is one tab, 164 meshes in 33 groups in number order from the left, 33 textures
  (a face's `texture` is its relic's index: per-texture UV sizes hold in the `free` format, 5.0.5). Each relic is also
  its own file. A camera for the whole shelf: position (0, 120, -150), target (0, 4, 50) (they face north). Round 1
  is kept whole in `versions/round1/` (its generator runs from there) and is the tab `Relics round 1`; round 2 is
  in `versions/round2/` the same way (files only).
- **Into the game and as icons**: below, "In the game, and their icons".

### What the user sent back (round 1, their words), and round 2

"Good, now go into each one and do a quality pass. For example: in the hourglass the Posts don't connect with the
Plates. in the feather the Quill looks cheap ... The boot looks ~bad, here are some concepts ... The texture of the
coin is flipped on one side ... The flower can be better ... In the goblin purse, the 'Mouth' doesn't connect with
'Pouch' and the 'Cord End' is not connected to 'Cord'. You can increase the poly count of each one for more detail
but make sure it goes still in our style ... Leave the first round of the models." With pictures: two feathers (a
quill tapering its whole length, the vane split into barbs), three boots (a curled toe, a turned-down cuff, a buckled
strap, laces, a heel), three flowers (a lily's long arched petals, stamens, leaves, a bent stem).

- **"Connected" is seen, not touched** (`joins`, `apart`): the posts stood 0.2 of a pixel in their plates with their
  corners out past the plates' cut corners; the mouth stood on the cord, which stood on the pouch; the cord's end
  hung beside the pouch 0.9 in it and nowhere near the cord. No check had asked. Now every piece is at least 0.4 of
  a pixel into another (or shares a whole face with it: two stretches of one wall) and all of them are one thing, or
  the build fails; `relics.py joins` prints every pair and its depth, to be read against the pieces' NAMES (a `Cord
  End` joins a `Cord`). What stands on a piece stands inside its outline: a post takes its place from the plate's own
  cut corner (cornerwise on it, 0.6 inside), and a cloth that goes on past a cord is ONE piece through it.
- **A mark on a standing flat is painted the right way up on both its sides** (`turned`): the kit lays a flat's rows
  by its piece's own x and the way the face looks, so on one side of a coin stood up they run UP the world and its
  skull was on its head. Such a picture (flat, steep, its rows running up) is turned half round before its painter
  runs and turned back after, so every painter writes upright and its lit edge is still the upper one.
- **A thing with a concept is built as the thing, not cut out of a sheet**: round 1's boot was one bent bar (a
  sprite with a thickness). Round 2's is a shaft, a foot, a toe that curls right over, a sole and heel of wood, a
  cuff, a strap with a buckle of four bars and a tongue, laces up its front and down its instep (paint), 208
  triangles. The flower is six petals of three stretches each arched out of a calyx on a stem bent in one plane,
  the ones that point down longer and hanging, three stamens with heads; the feather a quill of seven stretches from
  a cut nib to its point, five barbs a side each stopping short of the one over it (a notch in the edge), down at its
  foot.
- **A quill, a rib, a stem is one bar tapering its whole length**, lighter than what grows from it, standing proud of
  it on both sides: a bar as thin all its length in the vane's own tone was "cheap".
- **A fitting says how it holds**: a cord is knotted (a knot on the band, two ends out of the knot with a bead each,
  lying on the pouch), a tag hangs by a string from a band round the neck, an idol's arms end in hands round the
  moon, a lantern stands on four feet, a horn ends in a mouthpiece.
- **Round things are round**: a knuckle's four heads are eight-sided (`lump(cut=)`), a dome is three rings.
- **What it stands on is never one bare tone** (the build: a foot ring a pixel wide on any flat that looks down and
  came out of its painter in one tone), and a back is painted as a back (the scale's is its bone, pitted; the idol's
  has its spine cut down it).
- **A piece with a notch in its flat keeps its own faces**: the kit's wall joiner has no corner to fan a notched
  face from and fails; the build joins a piece's walls a piece at a time and leaves one that fails as its blocks cut
  it (the feather's vane).
- **Three corners in a line at a tip**: the two top barbs met along the quill's last stretch and each kept the
  quill's bend as a corner, so they overlapped by a sliver (flicker) and had a corner in a line. A barb at the tip is
  a triangle, its far corner ON the line of the last stretch.

### What the user sent back (round 2, their words), and round 3

"The thorn collar is a belt instead of a collar. The goblin boot Strap is inside Foot, you need to make it be a little
more up, also the Foot is not connected correctly to itself: [a close picture of its instep over its side]. I would
like the feather to be a little more symmetric and have more 'feathers' on the right side, because the left side has
a lot of it, just a little bit more."

- **A strap in a ring with a big buckle is a belt; a collar is told by its ring and tag**: round 2's was a thick flat
  ring (2.8 across, 3.6 tall) with a brass frame 5.6 wide and a tongue on its front. Round 3's is as it is worn: a
  strap 1.6 thick and 4.6 tall stood in a ring, at its throat a `Loop` of its leather folded round a `Ring` with a
  `Tag` hanging (a name cut in it), the `Buckle` small and at the nape with the `Strap End` through it, thorns bent
  up like horns (`bar(along=True)`), the leather a red brown of its own. 280 triangles.
- **A band goes round its own part, clear of the next one**: the boot's strap (y 6.4 to 8.2) stood 1.2 pixels inside
  the foot (its top at 7.6). It is round the ankle now (8 to 9.8), the shaft a pixel taller for the laces over it.
  `joins` had printed "Foot + Strap 1.2" and I read it as a join: **a pair that should NOT be in each other is read
  off that list too**.
- **"Not connected to itself" was a gap in one block** (the hull's dent, above): two edges that should be one, seen
  as a dark sliver once zoomed in. A close render from the user's own angle found it; the checks did not.
- **A sloping outline's lit row is laid along it** (section 135), never drawn over level rows: `sprite` lit a staircase of pixels cut
  into triangles by the edge (the boot's side under its instep; its line was dropped then, which is not the cure). A stitch near a sloping edge keeps only its whole pixels.
- **The feather's two sides are within a seventh of each other** (the narrow side's barbs 2.1 to 4.2 against 2.4 to
  4.8, two frost crystals a side): a quill's bend already makes one side look thinner.

### "This is the most optimized it can be?" (after round 3): 104 of 5,614 triangles off, the look unchanged

Asked right after round 3, with "check if other models of the relics didn't had these problems". The survey was clean
bar 15 partly buried triangles, and it was still not the most optimized: the waste was in faces a STRIP of which shows.
`relics.py buried` lists them (each drawn face's area and how much of it is outside every other block).

- **An end that goes into a head is smaller than what covers it**: the knuckle's shaft ends showed in the notch
  between a head's two lumps (12 triangles); the idol's arm stood 0.1 out of its hand; the eel's sparks ended 0.6
  short of a bone's full section. A ring a little smaller, or a little deeper, and the cull takes the cap.
- **A joint is turned to the bar that goes into it** (the bat's wrist and shoulder: `frame_to` along the arm), so the
  bar's end covers the whole flat it enters by: a level lump on a leaning arm showed slivers of six faces.
- **A band covers the whole of the stretch it is drawn round** (the purse's cord: the neck's eight walls each showed
  0.1 of a pixel over and under it, 16 triangles), and **a tab covers the whole of what it holds** (the collar's
  loop over the ring's three top bars, 16).
- **A fitting that lies on a face lies inside that face** (the collar's buckle within the strap's height: the back
  of each bar is then inside the strap; its tongue lies in the frame, not proud of it: 12).
- **What stands on a body stands inside the body's outline** (the beetle's wing cases on its belly: two corners 0.1
  and 0.35 past the belly's cut corner left their whole undersides drawn, 8; the spine's ends lean in under the
  cases, 4), and **what hangs on a wall hangs on one flat of it** (the candle's drips straddled a cut corner).
- **Two lumps of one head go deep enough that each one's inner wall is inside the other** (the knuckle: the second
  lump grown toward the first, its outer side where it was). With four-sided lumps of two sizes a strip of the
  bigger one's wall always shows: the tally keeps those.
- **Kept, and why**: the ring's two lower bars in the collar's tag (thinning the tag so they show whole left it 0.3
  in the ring, not joined; covering them left two posts where a ring was), the boot's shelf and heel step, a
  feather's notch faces (they are the notches), every small face of a leg, a flea, a bead, a frost crystal (whole
  faces under a square pixel, not strips). No stretch of a turned post, a lathe or a petal was taken off: that is the
  detail asked for in round 2.
- **Checked in the other 30 for round 3's faults**: the hull's dent was only the boot's (`DENTS`); `joins` read for
  pairs that should not be in each other found none (a flea stands on the cloth, a coin in the purse's mouth, a
  venom drop runs over the vial's lip and string by design); every build check passes.

### In the game, and their pictures (2026-12-11)

The user's "Add the relic models onto the game and use them as icons". One MeshPart a relic, its pieces merged, all
33 on ONE colour sheet and its glow twin (two images uploaded, never 66):

```sh
cd Assets/models/Relics
python3 export_relics.py      # export/Relics/<Name>.obj (about its middle, facing -Z), export/manifest.json (each one's
                              # middle, size, triangles, picture angle, halo), export/tex/Relics_color.png and
                              # _emissive.png (512 x 240: every relic's map shelved, 4 px apart, its edge repeated
                              # into the gap), export/meshes/*.mesh for ror. Fails if relics.py reports a problem
TO_FBX_EXPORT=$PWD/export blender -b --factory-startup --python ../Abilities/Witch/to_fbx.py
python3 upload_relics.py --go # the FBX, the sheet and its glow (ids in relics_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/Relics/export/Relics/upload.rbxm \
    Assets/models/Relics/export/Relics/upload_stripped.rbxm Tags
lune run Assets/models/Relics/build_relics.luau [local]   # relics.rbxm (or relics_local.rbxmx for ror)
python3 Assets/models/Relics/put_relics.py                # ReplicatedStorage.Models.Relics, a MeshPart a relic
python3 Assets/models/Relics/icons.py                     # Assets/ui/rendered/relic_<name>.png
python3 Assets/ui/rendered/build.py --upload              # the atlases (Pictures10 to 12), Icons.luau and EIcons
```

- **The game's frame is the kit's turned half round** (x its left, z its front -> x right, front -Z), which is also
  Blockbench's over 8: a relic faces -Z at the origin, named as its data file (`EelSpine`). 5,510 triangles in all,
  every one back from the importer where the export had it (`build_relics.luau` asserts it).
- **Each wears a SurfaceAppearance** written once by lune: the sheet Pixelated, its glow mask (white tint, so each
  light keeps the colour painted under it) at 0.6, the coin's (section 77), on the 24 that glow. Nothing in the game
  writes it. `preview/relics_ror.png` is all 33 drawn by ror from the local file (`preview_shelf.luau`).
- **An icon is rendered from the exported mesh, not generated** (as a boss's head is, UI.md "Icons"):
  `icon_render.py` draws each in Blender at the angle relics.py gives it (`icon`), orthographic, the sheet sampled
  Closest so its pixels stay sharp, each face lit 0.62 + 0.38 N.L as the preview sheet is (the colours carry the
  rest of the shading), and a second pass of only what is alight on black; `icons.py` lays it on the 1024 canvas
  with the boss heads' `compose.py` (fill 0.86, the glow spilling past its edge by the relic's `halo`, no drop).
  A new world's background in Blender is a dim grey, which the glow's blur spread as a box round the relic: the glow
  pass sets it to nothing. `preview/icons_rendered.png` is the set at card size, 48 and 28 px;
  `preview/hud_row_rur.png` and `hud_find_rur.png` the HUD's row and a find (`tools/uimatt/Relics.story.luau`).
- **A changed relic**: run the chain again from `export_relics.py`, `model` (and `color`, `emissive` for a changed
  map) out of `relics_ids.json`; then `icons.py <Name>` and `build.py --upload`. **Running `build.py` without
  `--upload` first overwrites the pages it compares against**, so a changed page then keeps its old upload: drop the
  page's entry from `asset_ids.json` before `--upload` (done once here for Pictures10).
- **The user's answer: "add them as models in viewportframes"**. So every picture of a relic is its model, live:
  `GlobalClient/UI/RelicPicture` copies `ReplicatedStorage.Models.Relics.<Name>` into `GunPicture`'s two
  ViewportFrames (the model and its shadow) under the flat light (each map carries its shading), seen from the
  record's `PictureView` (relics.py's `icon` angle; the models face -Z, so 180 more than `FromModel`'s yaw). A turned
  one (`Turn`: the find spinning up out of the chest, the index's stage under a drag) is framed level and swung by
  `GunPicture`'s Yaw and Pitch, and **GunPicture's Pitch swings the camera UNDER for a positive number** (checked in rur
  against the card's view: the first flight was seen from below); `Roomy` frames it inside an unseen box as wide as
  its diagonal, so nothing turned leaves the frame. `put_relics.py` puts them in the Game, Lobby and AFK places. The
  rendered pictures above stay in the atlas; only the idol's is drawn (the RELICS page's tab).
- **This Linux Studio draws no ViewportFrame 3D in a capture** (the index's zombies are blank too), so the pictures
  were judged in rur, with `ReplicatedStorage.Models.Relics` mapped to `relics_local.rbxmx` in a copy of the project.


## 86. A press whose ram is three real tubes on one line from its plate to its button, designed from under it (the Crusher): round 1, uploaded and in the Game place (2026-12-11)

What falls from space to crush the crowd (PlanEvents.md section 6, item 22), to take the place of the press of Parts
(`crusherPieces`). `Assets/models/Events/Crusher/crusher.py`, on the upgrade pod's kit as the Gem Drill is (`../UpgradePod/pod.py`,
imported; sections 81 and 84), from the user's "make the Crusher model for the crusher event in our style ... the most
satisfying and juicier it can be", with the pod, the drill and the Parts press to study.

```sh
cd Assets/models/Events/Crusher
python3 crusher.py             # Crusher.bbmodel, tex/ (the colour map and its glow map), rig.json (bones, what each
                               # moves by, where the game hangs its effects); every pose's numbers; exits 1 on flicker,
                               # a foot not in its seat, three corners in a line, bones' pieces through each other, a
                               # carved piece off its face's flat, two drawn faces lying on each other, a stage of the
                               # ram out of the one that holds it, a face left out as always inside another bone's
                               # piece that is not in some pose, or a piece that changes shape with the pose
python3 crusher.py preview     # the same, and preview/*.png (crusher_views.py: no Blockbench needed); `preview hero
                               # states` writes only those
python3 unseen.py faces        # the survey: drawn faces nothing sees, and drawn faces of which only a strip is ever
                               # seen (CRUSHER_STRIP=0.34 lists more; 4 minutes)
python3 film.py                # preview/slam.mp4 and slam_sheet.png: it charges, is armed, struck, slams and rises
```

- **It keeps what the press of Parts has, restyled** (its colours are `crusherPieces.Palette`'s, its sizes
  `crusherTune.Size`'s): a navy hull hovering 21 to 26 over the floor on four thrusters, a charge gauge of six cells on
  each side, the big red button on a banded mast (its cap fills crusherTune's `BUTTON_*` box: 33.45 to 36, 2.6 to its
  flats), a telescoping ram of three stages, and the 20 by 20 plate with its hazard rim, its ribs, its gold collar and
  the heat under it. Changed on purpose: the two beacons are four amber lamps on the plate's cut corners (opposite
  corners are one mesh, so the two still blink apart): they mark the corners of what kills, and are seen from the
  floor, where the hull's top never is.
- **Designed from under it** (section 66's lesson, first this time): a player sees it from the floor, the hull 21
  studs up (`Assets/effects/crusher/preview/look_mast.png`). So what looks down is designed first: the sole (sixteen
  anvil tiles round a boss, their seams the glow map's); the hull's chin, which leans 28.6 degrees out and carries
  the gauge turned to the floor (on an upright wall it is seen at 50 degrees or worse from where the hull shows over
  the plate's edge); the thrusters' bells and what is alight in them; the button's cap, wider than its socket, so its
  red underside is seen. The hull's top, which nobody on the floor sees, is plain plates.
- **What it is**, the floor up: the plate (a quarter a corner, bevelled over and under, a hazard band of 10 pixels all
  round, a lamp on each corner face, four low ribs out along the diagonals from a gold collar); the rod in the collar;
  the sleeve; the barrel under the hull with three steam slits a wall; the hull (eight blocks round the bore: a chin, a
  gold belt, a shoulder with vent slits); on each chin the gauge's frame of four mitred bars with six cells sunk in
  it; a thruster off each corner of the belt on a short thick pylon (a white nacelle of six sides, a navy tail, a gold
  cap, a burnt bell, the light in its mouth and a slit of the same light up its outer face); the mast (a tapered foot,
  a steel shaft with four bands, a gold socket); the button (a steel stem, a red cap). 20 studs across its plate, 11
  across its belt, 21 from thruster to thruster; hovering it stands from 12 to 36 over the floor.
- **1,138 triangles, 4 bones, 30 meshes, one 256 x 224 map** at 8 a stud (539 pictures, 95 different; 384 x 272 at
  the 11 it was first painted at, section 90): `Root`, `Sleeve`, `Plate`,
  `Button`. By kind: the nacelles 160, the hull 96, the collars 96, the gauge frames 96, the plate 72, the bells 64,
  the lights in them 64, the cap 60, the cells 48, the sleeve 48, the lamps 40, the slits 40, the plate's collar 38,
  the socket 38, the barrel 32, the pylons 32, the ribs 32, the mast's foot 28, the rod 22, the shaft 16, the stem 16.
- **The pose in the file is the one it is judged in** (`Raised`: hovering, the plate up). The plate drops 12 studs
  (crusherTune's `PLATE_UP`), the sleeve half as far, the button 0.9; the checks also build it cocked 1.4 up
  (crusherShow's `WINDUP_LIFT`), half down, slammed, and half a stud past the floor (the hull bobs).
- **A telescope is real tubes, and the build says how far each may go** (`bars`, `check_held`): a stage is eight bars
  round a bore, each in its own frame (the eight sides are then two paintings, a wall's and a diagonal's, a tone
  apart). The next stage rides in it with its flats 0.03 INSIDE the bore's walls (section 84's shoe: no gap, no two
  faces in one plane). The lengths are worked out from the travel: the sleeve's top stays a stud in the barrel at
  full reach and under the bore's ceiling cocked; the rod's top stays in the sleeve; a collar never reaches the mouth
  over it (the plate's collar comes within 0.1 of the sleeve's mouth at the top of the wind-up: a taller collar
  struck it). The bore goes on up through the hull, whose eight blocks are cut round it, and the mast's foot, 0.05 IN
  the hull's top, is its ceiling.
- **An eight-sided hull round an eight-sided hole is a block a wall and a block a corner** (`hull`, section 84's
  `ring_cut` grown to four levels): the cut between two runs, at every height, on the upright plane from a corner of
  the bore to the belt's own corner (`wall_end`), so it is one flat and no outer face is cut, though the hull leans out
  and in again.
- **Only what stands is joined across blocks** (`build`): the kit's `merge_walls` made the plate's four quarters'
  tops one face of twelve corners and failed on it. Walls are joined (the hazard band is one face a wall, so the bars
  run across where two quarters meet); what lies flat stays a block's own, so four quarters are one picture four
  times (80 x 80 pixels for the sole and for the top, where one face each would be 160 x 160).
- **A light sunk in a frame is one face** (`gauge`): the six cells lie side by side, 0.07 out of the chin, in a frame
  0.17 out whose bars cover every edge of them, so a cell is 2 triangles and the gauge's 24 cells are 48. As blocks
  standing out of the chin by themselves they were 240.
- **A frame's bars meet on mitres**: butted, each bar's two ends were drawn (32 triangles off the four frames).
- **A collar's bore is left out** (`within`, section 84's `hide_within` the other way round): the stage a collar
  holds fills its bore in every pose, so those faces are inside another bone's piece for good. The build compares
  what each pose leaves out and fails on a difference. 32 triangles.
- **The survey** (`unseen.py`, 4 passes): of 1,186 at the time, 44 never seen and 12 seen as a strip, every one in
  the ram's bore (the barrel's and the hull's bore walls, the sleeve's bore and its top ring, the rod's top, the
  mast's foot over the bore). They are the inside, and a camera in the bore sees them (below): kept, each one tone,
  so one pixel of the map.
- **What glows is its own mesh** (section 76): `Gauge 1` to `Gauge 6` (cell k of all four sides, in greys: the
  appearance's `Color` is the charge's colour), `Lamp 1` and `Lamp 2`, `Thrust` (the four mouths and the four slits),
  `Button` (the cap, painted lit: the game dims it until it is armed), and the plate, whose glow map is its sole's
  seams and the rim under its bevel (dark as painted: the game heats them as it charges, and they are what burns as
  it falls plate first). `crusher_views.py`'s `STATES` draws each.
- **What my own rounds changed, before it was shown**: the cap in its ramp's pale tones went white once alight
  (Textures.md, a fourth time); the lamps on a corner cut of one stud were specks at 80 studs (1.4 now); the ribs
  stood over the collar's bevel as a stub; the nacelles were blank white tubs (the slit); the mast's foot had a
  straight course nobody sees (16 triangles).
- **In Blockbench** as the tab `Crusher` (30 meshes and 573 faces there as in the file, 1,138 triangles), looked at
  through an offscreen view from the side, from the floor under it, close on a gauge, and from inside the bore over
  the sleeve (dark walls, the sleeve's top ring, the rod's top under it: nothing flickers, nothing comes through).
  Its emissive map is `tex/Crusher_emissive.png` (`preview/map_glow.png`); the tab holds the colour map alone.
- The model's lamps ride the plate, where the Parts' beacons rode the hull; its gauge fills from the left of whoever
  looks at a side.

### In the game: uploaded and in the Game place (2026-12-11)

The user: "Upload the new crusher model for the crusher event and add everything with it." Section 84's chain, with the
press's own copies beside `crusher.py`:

```sh
cd Assets/models/Events/Crusher
python3 export_crusher.py      # export_crusher/: the 13 parts below in crusher.py's own frame, each part's bone, pivot
                               # and the part it rides in the manifest; fails unless the map is tex/'s, the total is
                               # 1,138 and each bone's slide lands on crusher.py's Cocked, Half, Slammed and Reach poses
TO_FBX_EXPORT=$PWD/export_crusher blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_crusher.py --go # the FBX, the colour map and its glow (ids in crusher_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/Events/Crusher/export_crusher/Crusher/upload.rbxm \
    Assets/models/Events/Crusher/export_crusher/Crusher/upload_stripped.rbxm Tags
lune run Assets/models/Events/Crusher/build_crusher.luau [local]   # crusher.rbxm (or crusher_local.rbxmx for ror)
python3 Assets/models/Events/Crusher/put_crusher.py               # ReplicatedStorage.Models.Events.Crusher
```

- **The parts** (13, 1,138 triangles; counted again in Studio, none blank): a MeshPart a bone, `Body` (the Root's
  610: hull, barrel, thrusters, gauge frames, mast and socket), `Sleeve` (96), `Plate` (164: the plate, its ribs and
  collar, the rod; only the sole's seams are in the glow map, so its heat is the whole part's), `Button` (76: the cap
  and the stem, which has no glow); and what glows by itself: `Gauge1` to `Gauge6` (cell k of all four sides, 8 each)
  and `Thrust` (the mouths and the slits, 104) on the Root, `Lamp1` and `Lamp2` (opposite corners, 20 each) on the
  Plate.
- **The frame is crusher.py's own**, not turned: the press is square to the world and alike on its four sides. Every
  bone only slides down y on the ram's line, its Attachment `Joint` at its pivot (the Sleeve's at 16, the Plate's and
  its lamps' at 13.2, the Button's at 33.45): the plate by its drop, the sleeve by half of it, the button by 0.9 a press.
- Every part wears the colour map Pixelated and its glow twin, unlit; the cells' and lamps' appearance `Color` their
  off tone (`crusher_views.py`'s `CELL_OFF`, `LAMP_OFF`), the plate's `EmissiveTint` its heat. `crusherPieces`
  drives each as `crusher_views.py`'s `STATES` judged them (VFX.md 93). The press casts shadows, no light does.
- 1,138 triangles in 13 MeshParts (the ids in use since 2026-12-15, at 22 a stud, are in section 90). Before: model
  103373291084491, colour 75645056398167, glow 119426870660394 (at 8 a stud,
  section 90; the 11 a stud upload's ids are under `px11`: model 113810680178882, colour 95735833622991, glow
  72347446858530) (`crusher_ids.json`). A changed mesh needs `model` out of it (and the upload files deleted); a changed
  map, `color` and `emissive`.

## 87. Stones round a molten heart that roll under a stone mask, every face piece turning about the rock's own middle (the Boulder Run's boulder): uploaded and in the Game place (2026-12-11)

What hunts the squad in the Boulder Run (PlanEvents.md section 6, item 20), to take the place of the boulder of Parts
(`boulderRunPieces`, which it follows piece for piece: stones round a molten core, pools of the core showing, a face
that does not roll with the rock). `Assets/models/Events/BoulderRun/boulder.py`, on the meteor's kit (section 79,
imported), from the user's "make the boulder model for the boulder event in our style ... the most satisfying and
juicier it can be. You can study the models we have already, like the prototype of the boulder in-game made with
parts".

```sh
cd Assets/models/Events/BoulderRun
python3 boulder.py            # BoulderRun.bbmodel (a group a bone), tex/ (the colour map and its glow map), rig.json;
                              # exits 1 on a stone's point out of the heart, a seam under 0.4 of a stud, daylight
                              # through the rock, the face nearer the rock than 0.05 in any pose or while it cracks,
                              # pieces through each other in a pose, a tooth out of its seat, two drawn faces lying on
                              # each other, three corners in a line, or flicker
python3 boulder.py preview    # the same, and preview/*.png (views.py: no Blockbench needed)
python3 boulder.py search     # the break (SEED) whose shortest seam is longest, of 200 (40 seconds)
python3 unseen.py faces       # the survey: drawn faces nothing sees, and those only a strip of is seen (90 seconds)
python3 film.py               # preview/run.mp4 and run_sheet.png: it rises, wakes, rolls, grows, cracks and bursts
```

- **Two things, as the Parts boulder is**: the ROCK, which rolls (`Rock`: `Heart` and `Stone 01` to `Stone 22` less
  three), and the FACE, which does not (`Face`: `Mask`, `Nose`, `Maw`, `Teeth Upper`, and the bones `Brow L`, `Brow R`,
  `Eye L`, `Eye R`, `Jaw` with `Teeth Lower`). 7.2 studs across as it is built (the game grows it to 1.8 times that),
  **717 triangles in 30 meshes**: the heart 76, its 19 stones 382 (18 or 22 each), the face 259 (the mask 120, the jaw
  36, the maw 18, a brow 16, an eye 10, the nose 6, 27 for nine fangs). One of it in a match.
- **The rock is the meteor's, on a ball** (`cut_stone`: a stone is a wedge, a skin, a cut edge along each side, sides
  that run in to one point in the heart; `heart_block`: one face of the heart under every stone). What is new:
  - **A seam is a real gap**: a stone's point is `APART` (0.13) further out along its own line than where its
    neighbours' sides would meet it, so every side stands about a pixel off the next and the heart glows up every
    seam, shut. All its sides still run to one point.
  - **Only a stone's real neighbours cut it** (`outline`, twice: first with every side through the rock's middle to
    find them). With every side through a point out along the stone's line, a stone two away cut a corner off it.
  - **The stones are laid even first, then pushed** (`directions`: points that push each other apart round a ball,
    then a `JITTER` of 0.14). A seam is as long as its two stones' neighbours are far: the meteor's spiral left seams
    a fifth of a stud long in every one of 200 breaks of 22, and a snub cube's corners (the evenest 24) have six
    places where four stones meet, each a hair-long seam once pushed. Half a stud is about the best 22 stones give
    (0.51, seed 142): a six-sided stone always has a short side.
  - **Three stones are left out** (`pick_pools`: small ones, far apart, none beside another): a pool of the heart
    shows there, the Parts boulder's embers. A pool going round is what shows the rock rolling, with the stones' three
    tones.
  - **Fitted to its reach** (`break_rock`): its furthest corner is `REACH` (3.6) from its middle, which is what rolls
    on the floor and what the face must clear. A flat skin's corners are always further out than its middle.
- **The face is a mask of flats laid round the rock** (`face_blocks`): three across (the middle one and one turned 20
  degrees each way) in two tiers (the upper looks 5 degrees up, the lower 23.7 down). Every flat's back is one
  distance from the rock's middle (its reach and 0.12), so nothing of the mask is ever nearer the rock than that,
  however the rock is turned.
  - **Two flats meet in a mitre**: the plane through the rock's middle that halves the angle between them (`ex` across,
    `low` and `high` up and down), so their corners there are the same corners and the cull takes the faces between.
    **A mitre between two tiers needs both edges the same distance from their flats' middles** (`H1 = LOW`): at 1.0
    and 0.9 the plane was no bisector, and every face on it lay 0.02 off its neighbour.
  - **Everything that moves turns about the rock's middle or slides on a flat**: the jaw drops by turning about the
    rock's own x (10 degrees), a brow turns and lifts on its side flat (its foot 0.07 in the forehead), an eye slides
    in its socket (its foot in the socket's floor). So no pose brings a piece nearer the rock (`crossings` prints the
    face's distance in every pose).
  - **The jaw is held** (the Gem Drill's rule, section 84): a cheek guard comes down each side of the mouth, its inner
    wall the plane x = 1.6, and the jaw's ends are that plane and 0.03 more, so they stay a hair inside the guards
    through the whole drop. A plane across the axis a piece turns about is the one wall it can ride.
  - **A socket is a hollow of the model** (0.36 deep, the frame's own blocks round it), its floor the mask's own rock
    painted dark, so the mask's back is one flat.
  - **Fangs stand in their own frames** (`tt.tooth`, the giant skeleton's: flat behind, a ridge in front), each turned
    to its own place round the mouth, four hung under the lip and five on the jaw, each row in the other's gaps with
    a quarter of a stud of overlap; the outer upper pair are the canines, stopped 0.2 short of the jaw's top.
- **What a first look sent back (my own rounds, before it was shown)**: a hexagonal boss for a nose read as a gem
  stuck on (now a ridge down from between the brows, proud at its foot: a helm's nose guard); brows as thin bars that
  turned 30 degrees read as antennae (now wedges 0.5 tall that turn 10 and 14); eleven fangs half a stud long read
  as a zip (now nine, 0.66 wide); a mask as wide at the jaw as at the brow read as a box (the mouth is 3.2 wide now
  and the guards run to a point, so it is wide at the brow and narrow at the jaw).
- **Faces of a piece in one plane are one face** (`joined`, the totem's `merge_walls` with ears): the back of a side
  of the mask is five blocks' backs and one flat. A corner left on the middle of an edge stays where a neighbour has
  it as a real corner, and a face with such corners on two of its edges is cut by ears (a fan from any one corner has
  three corners in a line). This is the count without a corner on one side of an edge only.
- **The survey** (`unseen.py`: every face its own number, from cameras all round and under it, in five poses, its
  stones shut and open): 4 of 721 triangles were never seen, each eye's back in its socket's floor; `cull_sunk` takes
  out a moving piece's face that is inside another bone's block in every pose (the kit's cull asks one bone only).
  None is seen only as a strip. Kept though little seen: the mask's back (it shows from behind and from over it), the
  stones' sides (they show as it cracks and as they are thrown), the heart under each stone (a seam's floor).
- **As it cracks the face rides forward** (`FACE_OUT`, 1.25 times as far as the stones are pushed out): pushed 0.8
  along their lines, the stones under the mask came out through the maw. `rig.json` holds it with each stone's line
  and middle, the jaw's axis and drop, each brow's pivot, axis and reach, each eye's two ways and reach.
- **What the game lights by itself**: the heart, the maw and each eye are their own meshes and painted lit (the
  game dims them through `Color`, as `boulderRunPieces.Heat` and `Face` do today); the stones' seams are in the
  stones' own glow. The emissive map is `tex/BoulderRun_emissive.png` (`preview/map_glow.png`).
- **In Blockbench** as the tab `BoulderRun`: turn the `Jaw` group about X to open it. Checked there from the front,
  from under it and between the mask and the rock (no black face, no flicker).
- The game's face tips down 0.12 rad (`FACE_DIP`): tipped so with the jaw dropped, the chin is 0.29 over the floor
  the rock rolls on (measured on the model), so the tip can stay. The mark over its target is a model of its own
  (section 91).

### In the game (the user's "Upload the new boulder model for the boulder event and add everything with it", 2026-12-11)

Section 84's chain, with the boulder's own copies beside `boulder.py`:

```sh
cd Assets/models/Events/BoulderRun
python3 export_boulder.py      # export/: the 27 parts below in the game's frame, the maps and their _local copies, and
                               # src/Game/Client/Utils/boulderRunShape.luau (generated, StyLua'd); fails unless the map
                               # is tex/'s, the total is 717 and the jaw's, brows', eyes' and stones' moves land on
                               # boulder.py's poses and opening, corner for corner
TO_FBX_EXPORT=$PWD/export blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_boulder.py --go # the FBX, the colour map and its glow (ids in boulder_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/Events/BoulderRun/export/BoulderRun/upload.rbxm \
    Assets/models/Events/BoulderRun/export/BoulderRun/upload_stripped.rbxm Tags
lune run Assets/models/Events/BoulderRun/build_boulder.luau [local]   # boulder_run.rbxm (or _local.rbxmx for ror)
python3 Assets/models/Events/BoulderRun/put_boulder.py              # ReplicatedStorage.Models.Events.BoulderRun
```

- **The parts** (27, 717 triangles): in a Folder `Rock`, `Heart` (76, lit) and its 19 stones `Stone01` to `Stone21`
  (the pools' numbers missing), each its own part; in a Folder `Face`, `Mask` (the mask, the nose and the upper fangs:
  138), `Maw` (lit), `BrowL`, `BrowR`, `EyeL`, `EyeR` (lit) and `Jaw` (with the lower fangs: 51).
- **The game's frame is boulder.py's turned half round y** (x its right, y up, -z its front, the rock's middle the
  origin): the face of Parts looked down -Z (`boulderRunShow`'s lookAt), so the mask does. A turn, not a mirror: no
  face wound again. **Each joint is boulder.py's own frame for its bone, turned the same** (`boulderRunShape.JOINTS`),
  so the game moves it by boulder.py's numbers as they are: the jaw `CFrame.Angles(rad(10) * gape, 0, 0)`, a brow
  `CFrame.new(0, 0.22 * lift, 0) * CFrame.Angles(0, 0, rad(side * -turn * 10 or 14))`, an eye `CFrame.new(x, y, 0)`
  (its x is the boulder's own left), a stone `CFrame.new(line * open)` in the rock's frame (`STONES`).
- **What the game drives** (`boulderRunPieces`): every part a copy on a Motor6D off one anchored hub (`Hub`, `FaceHub`,
  so `Model:ScaleTo` grows it about its middle), the joints on the hubs (a thrown copy of a stone carries none); a
  stone's opening written a whole pixel (1/14 stud as built) at a time, the face ridden forward 1.25 times the
  furthest stone so none comes through it; the heat as views.py's `heat` sheet set it (emissive 0.45 idle, 1 at full
  speed, 1.9 white-hot, the heart and maw dimmed toward `COLD` through `Color` under 1, the stones' seams through
  their emissive alone); the eyes lit 1.2 and up to 2.6 red-hot in a rage.
- Checked: the export's moves (8.9e-16 studs), the FBX read back (8e-7), every mesh come in where exported, none blank
  in the Game place; ror films (`Assets/effects/boulderrun/preview/`); a Studio playtest (it rose, rolled with its
  stones moving, cracked and threw its 19 stones, no error). A changed mesh: `model` out of `boulder_ids.json`, then
  the chain (its upload replaces `upload.rbxm`); a changed map, its own key. **The meshes and the map go up together**:
  build's check is where each part came in, not its UVs, and the repaint's map on the first upload's meshes passed it
  and drew the paint on the wrong faces (2026-12-12). The Lobby and the AFK place hold it too, for the index
  (`put_boulder.py game lobby afk`).

## 88. A great cut gem hovering in four claws, and the twin gun that guards it, two models from one generator (the Crystal Siege's crystal and turret): round 1, uploaded and in the Game place (2026-12-11)

What the squad defends from its turrets (PlanEvents.md section 6, item 21), to take the place of the pieces of Parts
(`siegePieces`). `Assets/models/Events/CrystalSiege/siege.py` (the shapes), `siege_paint.py` (the paint) and
`siege_views.py` (the pictures), on the Gem Drill's kit (`../GemDrill/drill.py`, imported, and the pod's under it:
sections 81 and 84), from the user's "Make the Turret and crystal model for the crystal siege event in our style ...
the most satisfying and juicier it can be. You can study ... the crystals of the crystal rain, the prototype of the
turret and crystal in-game made with parts or the guns we already made".

```sh
cd Assets/models/Events/CrystalSiege
python3 siege.py               # SiegeCrystal.bbmodel and SiegeTurret.bbmodel, tex/ (each one's colour map and glow
                               # map, the crystal's hurt and prize maps), rig_crystal.json and rig_turret.json;
                               # every pose's numbers; exits 1 on flicker, a foot not in its seat, three corners in
                               # a line, bones' pieces through each other, a carved piece off its face's flat, two
                               # drawn faces lying on each other, a turning or sliding piece off its seat's line,
                               # the gem's whole turn through a claw, or a piece that changes shape with the pose
python3 siege.py preview       # the same, and preview/*.png (no Blockbench needed); `preview hero set` writes
                               # only those
python3 unseen.py faces        # the survey: drawn faces nothing sees, and drawn faces seen only as a strip
python3 unseen.py buried       # no cameras: each drawn face over half of which is inside another piece
```

- **They keep what the pieces of Parts have, restyled** (their colours are `siegePieces.Palette`'s): a stone plinth
  and step, a steel collar, claws round a hovering gem, shards round it; a base, a yoke, a twin gun with jackets,
  drums, a low shield, a sight, a lamp, a handlebar, and solo an arm back to the collar. The numbers the game plays
  by are kept: the gun's pivot 4.8 over the floor, its muzzles 9.15 ahead of it and 1.55 either side, the grips 0.95
  either side, 1.55 under and 2.76 behind the pivot, the turret 14 studs out from the crystal.
- **The crystal**, the floor up: a steel anchor under it (driven into the floor as it lands: it is what is seen of
  the crystal as it falls); the plinth (stone in courses, the siege's diamond alight on its four walls) and the step,
  a conduit of the light down the middle of all eight sides and across both tops to the well; the collar, a ring
  that turns on the plinth's shoulder; the socket and the well alight in it; four claws on pins between two lugs
  each, shut on the gem as it falls, open 12 degrees while it hovers, 34 as it bursts, four arrows climbing each
  (`Fill 1` to `Fill 4`: level k of all four is one mesh, lit from the feet up as the souls come in); the gem, a
  six-sided prism 12.8 studs tall with a point at each end and eight smaller prisms grown out of it (the meteor
  crystal's `gem` and paint, section 78); six shards round it, one prism six times. 14.7 studs across, 18.3 tall
  with the gem hovering.
- **The turret**, the floor up: a pad on four stub feet, a column, the slew ring; the yoke (a turntable, a mast up
  to the trunnion, a boom back to the handlebar: a spine, two bars and a rubber grip between them each side); the
  gun (two receivers on one trunnion, a bridge, a cover, a breech cap and a jacket each, the shield with a wing each
  side, a ring sight in the gap, a lamp on each cover); a barrel in each jacket and a drum on each receiver.
- **983 and 934 triangles (the turret 822 without its solo fork), 8 and 7 bones, 37 and 31 meshes, a 256 x 208 and a 256
  x 128 map (256 x 352 and 256 x 208 at 11).** The crystal: `Root` 286, `Collar` 48, `Claw1` to `Claw4` 90 each, `Gem`
  169, `Shards` 120 (20 a shard). By kind: the arrows 208, the spurs 145, the claws 152, the shards 120, the lugs 80,
  the plinth 80, the step 64, the collar 48, the socket 48, the gem 24, the anchor 8, the well 6. The turret: `Root`
  314, `Yoke` 144, `Gun` 312, `Barrel L` and `R` 54 each, `Drum L` and `R` 28 each. By kind: the fork 112, the brakes
  76, the pad 60, the feet 56, the drums 56, the turntable 54, the column 48, the receivers 48, the shield 48, the
  breeches 44, the jackets 44, the sight 40, the slew ring 38, the handlebar 36, the barrels 32, the lamps 32, the grips
  24, the mast 22, the covers 20, the trunnion 16, the struts 12, the boom 8, the bridge 8.
- **Two models are one generator and two files** (`MODELS`, `build(which, pose)`): they share ramps, helpers and
  checks, the build writes each its own map, and a picture can show them together at their real places
  (`siege_views.py`'s `scene`: the turrets 14 out, an avatar's stand-in at each grip).
- **All of the pedestal is inside the circle its gunner walks**: the gunner stands on the floor 3.6 studs behind
  the pivot and is swung round it by the gun's yaw, 112 degrees either way in a squad of two, so nothing of the
  base reaches past 3.1 (the Parts' legs stood at 4.1, in the gunner's legs).
- **The gun hangs on a mast in the gap between its receivers**, so its back end swings down either side of the mast
  and the boom. By the Parts' own numbers its receivers' backs went through its turntable at 34 degrees up. Here
  the receiver ends 1.7 behind the trunnion with its lower back corner cut, and the turntable's top is 1.8 under
  it: the `Up` pose is clean.
- **Solo, the collar turns with the turret** (the collar is a bone): the fork is clamped on it, so nothing slides
  along an eight-sided ring. A shoe is a saddle and two cheeks astride the ring, its hole 0.03 inside the ring's
  faces (section 84's rule). The fork is two arms 5 studs apart with the gunner between them (by the Parts' numbers
  their one arm ran through the gunner's hips), rising over the plinth's edge, a tie between them behind the gunner.
  It is its own mesh, `Solo Fork`, in the turret's file: the game shows it when the squad is one.
- **A ring that turns on a flat is checked by its corners** (`crystal_lines`): the collar's inner flats are outside
  the step's corners and its own corners inside the shoulder's flats, so it sits the same at any turn; its foot is
  0.05 in the shoulder (`within`).
- **The gem's whole turn is built** (`sweep`): turned in steps of 15 degrees in its claws, hovering and held, the
  build prints how near it comes and fails if it touches (0.58 studs hovering; shut, a claw's point is 0.03 off it).
  A pose is one turn only.
- **A top that is mostly stood on is eight bars** (`bar8`): the plinth's shoulder under the step, the step's top
  round the well and the plinth's foot round the anchor. As one face each was a picture 157 pixels square of which a
  rim showed; a bar's is 66 x 22 and the eight are one picture. What fills the middle goes down through the bars
  (the step's foot, the well, the anchor), so no room is left under it.
- **What turns or slides** is let off the crossing check for a check of its own line (`tt.SEATED`, `turret_lines`):
  the turntable in the slew ring, the trunnion through the mast's head, a barrel in its jacket, a drum on its
  receiver, the collar on the shoulder. A barrel kicks back 0.5 in a jacket 2.35 long and stays in it.
- **The gun folds no further than it can** (`rig_turret.json`): the game's `FOLDED` (1.1 rad, 63 degrees down) is
  past what this gun does. Built at each angle, its muzzles are in the floor from 30 degrees down and its
  receivers' fronts in the turntable from 33. The `Down` pose (26, the game's own lowest aim) is the lowest it goes.
- **What stands on a receiver's end is all on that end's flat** (`carved`): the jacket's top came out over the cut
  corner over it; the corner is smaller now and the build checks both ends.
- **A drum's face, a lit arrow, a stone's ramp, a conduit**: Textures.md, "A great stone alight".
- **Three maps for the crystal** (`WAYS`, `pack_ways`): teal, hurt (`Palette.Hurt`) and the prize's gold, the same
  pictures in other ramps (section 78). A `Color` on a teal map can only darken it.
- **What glows is its own mesh** (section 76): `Gem`, `Gem Spurs` and `Shards`; `Fill 1` to `Fill 4`; `Well`; the
  turret's `Lamp` (in greys: its appearance's `Color` is its state) and its barrels (their brakes' vents, dark as
  painted: the game heats them). The conduits, the collar's dashes, the stripes, the turntable's rim, the sight
  and the trigger are in their body's glow map: a body's `EmissiveStrength` is its power coming on.
  `siege_views.py`'s states draw each.
- **What my own rounds changed, before it was shown**: the turret's back, which its gunner's camera looks at, was
  two steel boxes (now each breech is the buffer's eight-sided cap); the drum's face was a brass road sign; the
  claws' arrows were white pills; the gem was jade in Blockbench; both undersides were one black face (the crystal
  falls from the sky: plates, the conduits and the anchor now, the pad's plates); `buried` found the feet's inner
  ends drawn for a strip 0.03 tall, the grips thicker than the bars that hold them, the struts wider than the
  jacket's flat over them, the tie's ends a hair short of the arms and the sight's post proud of its ring (26
  triangles off, with the lugs as plates of four corners 64 and the brakes' front bevels 32).
- **The survey** (`unseen.py`, four poses each): nothing drawn is never seen. Seen only as a strip: a facet of one
  spur where it leaves the gem (2 triangles), and the slew ring's shoulder round the turntable's foot (6). Kept:
  both are the outline of a join. `buried` still lists the spurs' sides (each is in the gem for half its length:
  66 triangles that all show), the trunnion (in the mast's head and both receivers, seen in the gap) and the
  drums' backs (under the receivers).
- **In Blockbench** as the tabs `SiegeCrystal` (37 meshes and 595 faces there as in the file) and `SiegeTurret` (31
  and 473), looked at through an offscreen view from outside, from behind, and from inside the dais (a clean room
  of its walls' backs, the lugs' feet in its ceiling: nothing flickers). Each tab holds its colour map alone; the
  glow maps are `tex/*_emissive.png` (`preview/map_*_glow.png`).
- Round 1's hand-over (done below, "In the game"). What the game needs is in the two rig files (each bone's pivot and
  what it moves by, the muzzles, the grips, the lamps, the claws' points, the well, the shards' places). What the
  game changes with the models: the claws open and shut, the collar turns solo, the gun's fold, the shards' orbit
  (its middle 6.9 studs out or more: the open claws reach 6.3, and nearer a shard is in one), the barrels kick where the whole gun slid back, and the
  burst, whose pieces are the eight spurs and the shards (the great prism is one piece: more are copies of the
  shard).

### In the game: uploaded and in the Game place (2026-12-11)

The user: "Upload the new turret and crystal models for the crystal siege event and add everything with it. Make sure
its the most satisfying and juicier it can be." Section 81's chain for two models, with the siege's own copies beside
`siege.py`:

```sh
cd Assets/models/Events/CrystalSiege
python3 export_siege.py        # export_siege/: both models' parts (below) in the game's frame, each part's bone, joint
                               # (pivot and turn) and parent in the manifest; fails unless the maps are tex/'s, every
                               # triangle is in a part (or one of the five shards the game copies) and every move
                               # through the game's Motor6D chain lands on siege.py's poses, corner for corner
TO_FBX_EXPORT=$PWD/export_siege blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_siege.py --go   # both FBX, the crystal's three colour maps and glow, the turret's two (siege_ids.json)
cd -; for m in SiegeCrystal SiegeTurret; do python3 tools/uimatt/strip.py \
    Assets/models/Events/CrystalSiege/export_siege/$m/upload.rbxm \
    Assets/models/Events/CrystalSiege/export_siege/$m/upload_stripped.rbxm Tags; done
lune run Assets/models/Events/CrystalSiege/build_siege.luau [local]   # crystal_siege.rbxm (_local.rbxmx for ror)
python3 Assets/models/Events/CrystalSiege/put_siege.py               # ReplicatedStorage.Models.Events.CrystalSiege
```

- **The frame is siege.py's turned half round about y** (x right, y up, -Z front, the floor y = 0), the pod's way: the
  turret's muzzles look along -Z as `CFrame.lookAt`'s do, the crystal 14 behind it at +Z. The half turn keeps a turn
  about y and changes the sign of one about x: the gun's `CFrame.Angles(pitch, 0, 0)` looks up for a positive pitch.
- **The crystal** (33 MeshParts, 883 triangles, and five more shards the game copies, 100): a MeshPart a bone, `Body`,
  `Collar`, `Claw1` to `Claw4`, `Gem` (the great prism); and what glows by itself: `Well` (the Body's), `Spur1` to
  `Spur8` (the gem's, each its own part so the burst throws it), `Claw<c>Fill<k>` (level k of claw c: Blockbench's
  `Fill k` is all four claws, and a claw moves by itself), `Shard` (one prism in its own frame, y up its line).
- **The turret** (9 MeshParts, 934 triangles): `Base`, `Fork` (the solo fork: the game drops it when the squad is
  more than one), `Yoke`, `Gun`, `Lamp` (both lamps, the gun's), `BarrelL`, `BarrelR`, `DrumL`, `DrumR`.
- **Each part on a bone holds an Attachment `Joint`** at its bone's pivot, turned to the frame its move is written in;
  `siegePieces` hangs it on a Motor6D (C0 the joint in its parent part, C1 the Joint), so each move is a `Transform`,
  read off siege.py's own poses by `export_siege.py` (`moves` in the manifest): a claw `CFrame.Angles(rad(a), 0, 0)`
  in its corner's frame (-12 shut, +22 wide, 0 as filed: open), the gem `(0, lift - 1.2, 0) * Angles(0, spin, 0)`, the
  collar and the yoke a turn about +Y, the gun `Angles(pitch, 0, 0)` (-26 to 34 degrees), a barrel `(0, 0, kick)` back
  up to 0.5, a drum `Angles(-turn, 0, 0)` as it feeds.
- **Three colourways for the crystal** as appearances: every part wears the teal map; the model's `Ways` folder holds
  `Hurt` and `Gold` SurfaceAppearances (the other two maps, the same glow), which `siegePieces.Way` clones onto every
  part and swaps in (a script cannot set a map). Dead is teal darkened by its `Color` and unlit.
- Every part Pixelated, anchored, out of every query, unlit as it falls (the gem at 0.25, the levels and the lamp
  `Off` grey, the well and the collar's dashes `PowerOff`, the brakes' tint the meteor's fire); the bodies cast
  shadows, no light does. Its pivot is its foot, written again by `put_siege.py` (read back: 33 and 9 parts, none
  blank, all Pixelated, every joint where the rig has it).
- Seen with ror before the upload (`preview_siege.luau`: as filed, held, a turret turned, pitched up, kicked:
  `preview/game_*`), then in the siege's own films (VFX.md 94) and a Game playtest (2026-12-11: the siege started from
  the server, solo, built from the place's models, firing on its own and filling, no errors).
- Ids in `siege_ids.json`. A changed mesh needs its `<Model>.model` out of it (and the upload files deleted); a changed
  map, its own key (`export_siege.py` fails on a map that is not tex/'s: run siege.py first).

## 89. A bomb whose fuse is a ball in a socket, its lamps, its spark and its shell each lit by itself (the Hot Potato's bomb): round 1, uploaded and in the Game place (2026-12-11)

What rides a head and is passed by walking into a teammate (PlanEvents.md section 6, item 19), to take the place of
the bomb of Parts (`potatoPieces`). `Assets/models/Events/HotPotato/potato.py`, on the upgrade pod's kit as the Gem
Drill is (`../UpgradePod/pod.py`, imported; sections 81 and 84), from the user's "make the hot potato model for the hot
potato event in our style ... the most satisfying and juicier it can be", with the bomb of Parts and the other
events' models to study.

```sh
cd Assets/models/Events/HotPotato
python3 potato.py              # HotPotato.bbmodel, tex/ (the colour map and its glow map), rig.json (bones, what each
                               # moves by, where the game hangs its effects); every pose's numbers; exits 1 on flicker,
                               # a foot not in its seat, three corners in a line, bones' pieces through each other, a
                               # carved piece off its face's flat, two drawn faces lying on each other, a block with a
                               # face twice, a piece not joined to the rest, the ferrule out of its seat, or a piece
                               # that changes shape with the pose
python3 potato.py preview      # the same, and preview/*.png (potato_views.py: no Blockbench needed); `preview hero
                               # states` writes only those
python3 potato.py joins        # what holds what: every pair of pieces that are in each other, and how deep (pixels)
python3 potato.py buried       # every drawn face nearly all inside another block (section 85's list)
python3 unseen.py faces        # the survey: drawn faces nothing sees, and drawn faces of which only a strip is ever
                               # seen, from all round, over and under it, in every pose (2 minutes)
```

- **It keeps what the bomb of Parts has, restyled** (its colours are `potatoPieces.Palette`'s, its ball as big: 2.18
  studs across): a dark ball, a red belt of light between steel, a steel cap, a rope fuse leaning out of it, a spark.
  Every number of its SHAPE is written in elevenths of a stud (the pixel it was first painted at; it is painted at 8
  now, section 90, and the shape's unit did not follow) in a frame that grows one to a stud's eleventh (section 85's
  way, on the pod's kit).
- **What it is**, its foot up: the `Shell` (an eight-sided ball in two domes, two stretches each; a filling plug
  painted on its foot); the `Cage` (a steel band round its middle, 26 pixels across, its first and last ring 0.7 inside
  the ball, so it reads bevelled and has no end face); eight lamps let into the cage, one a face (a lens 7 x 4 at
  the steel, bevelled to 5 x 2 a pixel proud, carved inside its face's flat: `check_carved`), the four on the axes
  the mesh `Belt A` and the four on the diagonals `Belt B`; the `Cap` (a knurled flange and a neck); the `Ferrule`
  (brass, crimped on the rope's end); the `Fuse` (a rope of four stretches bent in one plane, its last a burnt wick
  that thins from 3 pixels to 2); the `Spark` (a heart of two points, a long one along the rope's line and a short one
  back into the wick, and four rays across the line). 2.55 studs over its lamps, 3.99 tall with its spark.
- **340 triangles, 3 bones, 8 meshes, one 48 x 32 map** (48 x 64 at 11; 180 pictures, 118 of them a twin's): `Root`,
  `Fuse`, and the fuse's `Spark`. By piece: the shell 70, the cage 48, the lamps 80, the cap 54, the ferrule 32, the
  rope 32, the spark 24.
- **A fuse that whips is a ball in a socket** (`Ferrule` in the `Cap`'s neck; the dangling-props rule needs a joint
  that can lean any way). The ball's middle is level with the neck's rim, and its band is taller than the swing lifts
  it: leaned 22 degrees any way (`WAG`, the poses `Whip ...`), the band's lower edge is still inside the neck and
  its upper edge still 0.47 of a pixel over the rim (`seat_of`, which fails the build otherwise). So no gap opens
  beside it and none of what is hidden shows. **The neck is solid**: a socket with a real hole (first thought of, with
  the rope a pixel clear of it) is a clearance that reads as a part floating in a ring (section 84's guide arms).
- **A face is left out as inside another bone's seat only if it is inside it in EVERY pose** (`always_within`,
  `hide_within`): asked of the rest pose alone, the build drew 362 triangles at rest and 368 leaned forward, because a
  face of the ferrule that was wholly in the neck at rest stood out of it leaned. And **the joint between two
  stretches of the seat is inside the seat** (a point on it is deep in neither block): the ferrule's foot lay on one
  and stayed drawn, 6 triangles the first survey found nothing ever saw.
- **What turns on a rope's end covers the end whichever way it is turned** (the spark's heart over the wick): the
  first star's heart left the rope's cut end showing as a dark square behind it; a heart wide enough for the whole
  rope was an arrowhead with thorns for rays. The rope's last stretch thins to a wick 2 pixels across (its corners 1.41
  from its line), and the heart's flats are 1.52 from the line where the wick ends, so it is covered at any turn and
  left out.
- **What glows is its own mesh** (section 76): `Belt A`, `Belt B` (painted lit; the game dims them through `Color`
  between beeps, and can flash them together or by turns), `Spark` (hidden once it is defused), the `Fuse` (the ember
  on its end), and the `Shell`, whose vents and seams are the glow map's brightest and whose iron is in it at 0.3.
  **The shell is to be a MeshPart of its own**: a dark blue iron lit red comes out pink (Textures.md), so its heat is
  its appearance's `Color` (which takes the blue out) and then its glow, and a `Color` on the cage's steel too would
  turn the whole bomb red. `potato_views.py`'s `STATES` draws each (ticking, a beep, red-hot, white-hot with the belts
  by turns, defused).
- **Optimized before it was shown, 364 to 340 with the look as it was**: the cap's flange stood on a bevel of its own
  (16 triangles for a lip a third of a pixel wide), then on one flat underside (6, which the survey listed: never
  more than 13% of it seen); its foot ring is now wholly in the ball where the dome is as wide as it is, so the rim
  rises out of the dome and has no underside;
  the ferrule's top was drawn for a ring 0.3 wide round the rope (its top is now the rope's own size, so the cull
  takes it: 6); the ferrule's foot (6, above). Kept, and why: the cage's two bevels (32: they are how a band a pixel
  proud meets the ball, and are seen whole from over and under it), the lamps' bevels (64: they are what makes eight
  lights of a red stripe), the heart's back point (it is what covers the wick).
- **The survey** (`unseen.py`, every pose, from all round, over and under): no drawn face never seen and none seen
  only as a strip, of 340. `potato.py buried` lists nothing, and `joins` reads as the names say (a lamp 0.6 in the
  cage, the cage 0.7 in the shell, the cap 1.4 in the shell, the ferrule 1.85 in the cap, the rope 1.1 in the ferrule,
  the spark 0.86 on the rope), with no pair in each other that should not be.
- **In Blockbench** as the tab `HotPotato` (8 meshes, 184 faces, 340 triangles there as in the file), looked at
  through an offscreen view from outside and from inside the ball: nothing flickers; the ferrule's band is seen inside
  the neck from in there (it is a ball in a socket, the pair `tt.SEATED` lets off).
- **What the game needs is in `rig.json`**: the bones and their pivots (the Root's is the ball's middle, where
  `potatoPieces`' Heart is), the fuse's lean (any level axis through its pivot, 22 degrees at most), the spark's line,
  the spark's place for `potatoFx`, each lamp's middle, its size.

### In the game: uploaded and in the Game place, and its icon (2026-12-11)

The user: "Upload the new hot potato and model for the hot potato event and add everything with it. Make sure its the
most satisfying and juicier it can be." Section 86's chain, with the bomb's own copies beside `potato.py`:

```sh
cd Assets/models/Events/HotPotato
python3 export_potato.py       # export_potato/: the 6 parts below in potato.py's own frame, each part's bone and its
                               # joint in the manifest; fails unless the map is tex/'s, the total is 340 and the fuse's
                               # lean and the spark's turn land on every pose of POSES, corner for corner
TO_FBX_EXPORT=$PWD/export_potato blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_potato.py --go  # the FBX, the colour map and its glow (ids in potato_ids.json)
python3 icon.py                # Assets/ui/rendered/hot_potato.png (renders kept in preview/icon/)
cd -; python3 tools/uimatt/strip.py Assets/models/Events/HotPotato/export_potato/HotPotato/upload.rbxm \
    Assets/models/Events/HotPotato/export_potato/HotPotato/upload_stripped.rbxm Tags
lune run Assets/models/Events/HotPotato/build_potato.luau [local]   # potato.rbxm (or potato_local.rbxmx for ror)
python3 Assets/models/Events/HotPotato/put_potato.py               # ReplicatedStorage.Models.Events.HotPotato
python3 Assets/ui/rendered/build.py --upload                       # the icon's atlas page (EIcons.HotPotato)
```

- **The parts** (6, 340 triangles; none blank in Studio): `Shell` (the iron ball, 70: its own part, as its heat is its
  appearance's `Color` and glow), `Body` (the cage and the cap, 102: steel, never lit), `BeltA` and `BeltB` (the lamps
  on its axes and on its diagonals, 40 each), on the Root; `Fuse` (the ferrule and the rope, 64, its ember on the
  rope's end the glow map's) on the Fuse bone; `Spark` (24) on the Spark bone.
- **The frame is potato.py's own** (x its left, y up, z its front, its foot y = 0), not turned: it is alike on its
  eight sides and spins over a head. The Fuse and the Spark hold an Attachment `Joint` at their bone's joint: the
  fuse's unturned (the game leans it any way with `CFrame.fromAxisAngle` in it: potato.py's lean is Rz * Rx, which
  the export checks), the spark's turned so its y is the rope's line (`CFrame.Angles(0, turn, 0)` twirls it). The
  game's moves land on potato.py's six poses within 1e-15 studs.
- **What the game drives** (`potatoPieces`): every part a copy on a Motor6D off one Heart (the ball's middle, 1.09 over
  its foot), the spark on one off the fuse. **The squash is the ball's four parts' `Size`** (stepped by 0.03, about half
  a pixel of the ball at 8 a stud) and their joints' `Transform`; the fuse is not scaled but carried on the cap's top,
  so the squash whips it rather than stretching it. Every glow as `potato_views.py`'s `STATES` judged it, written on a
  stepped change: a belt's `Color` from `DARK` to white and `EmissiveStrength` to 1.2; the shell's `Color` to red-hot
  and white-hot, its tint and strength (5 red, 7 more white); the spark's and the ember's crackle; and, while it is
  cold, a beep's red breath through the shell's vents (0.45: at 0.9 the iron, at 0.3 in the mask, browned).
- **The icon** (`icon.py`): the six meshes drawn in Blender as the relics' icons are (section 85: the map's pixels
  sharp, lit 0.62 + 0.38 N.L, a second pass of only what is alight on black), at a beep from the hero shot's angle,
  laid on the canvas by the boss heads' `compose.py` with its glow spilling past its edge. `EIcons.HotPotato` in
  Pictures12, the event's `Icon`, its panel, its mark, its PASSES count and its four closing banners (the nuke's
  `Bomb` before).
- 340 triangles in 6 MeshParts; model 91435961121925, colour 138341668119399, glow 125000220781056 at 8 a stud
  (`potato_ids.json`; the 11 a stud upload's under `px11`). A changed mesh needs `model` out of it (and the upload files
  deleted); a changed map, `color` and `emissive`, then `icon.py` and `build.py --upload`.

## 90. One pixel size for what stands in the world: 8 a stud as the game draws it (2026-12-11)

The user saw that the Crusher's and the Siege crystal's pixels looked tinier than a gun's ("because of how big they
are it seems strange, like the pixels are too tiny") and was right for a reason nobody had measured: every family had
picked its own pixel. Guns 20 a stud (0.05 studs a pixel, the packs'), the Boulder Run 14, the events, the Cauldron and
the gift 11, worn pieces and relics 8. A trial of the Crusher at 11, 8 and 5.5 (`Assets/models/Events/Crusher/preview/
px_seen.png`, `px_close.png`: as a match's camera has it at 20, 40 and 80 studs, and close) and the user picked 8.

```sh
python3 tools/pixel_density.py --units <units a stud> --scale <the game's scale> <file.bbmodel> ...
        # pixels a unit of every face (alike on a model painted in pixels), a stud in the file and in the game
TOTEM_PX=11 python3 <generator>.py     # an event model at the pixel it was first painted at (CHEST_PX for the Wooden
                                       # Chest, BOULDER_PX=14 for the Boulder Run): its maps must be the old ones
```

### The rule

- **A painted model that stands in the world is 8 pixels a stud AS THE GAME DRAWS IT**: the worn pieces' and the
  relics' pixel, so a thing in the arena and the helmet of the player beside it are one size of pixel. **A model is
  never given a finer pixel for being big, or for having room for detail**: a big model has more pixels, not smaller
  ones. What the sources say (the Blockbench Minecraft style guide and the Faithful pack's guidelines call mixed sizes
  "mixels" and a fault; texel density guides give a finer pixel only to what the camera is nearer to; Hytale's
  community docs put blocks and props at 32 a block and characters and what they hold at 64).
- **What is held keeps the packs' finer pixel** (guns and the Witch's Broom 20 a stud, the Healing Potion 17.5, the
  Double Axe 15): it is seen from two studs in first person, where 8 a stud would be about 50 screen pixels a pixel,
  and a gun 4.4 studs long would be 35 pixels. Two sizes in the game, then, never a third.
- **The game's scale counts.** A model the game draws at `s` times its file is painted at `8 x s` in the file. Measured:
  the Cursed Totem is grown 1.5 times (to its data's `CollisionSize`), so its 11 in the file is 7.3 in the game and it
  was left; the Cauldron is drawn at `WitchCore.Cauldron.SCALE` 1.35, so its 11 is 8.1 and it was left; the Boulder
  Run's boulder grows from 1 to 1.8 times, so it is painted at 11 (11 as it appears, 7.9 half grown, 6.1 full grown).
  **Read the scale in the game's code before saying what a model's pixel is**: the first answer here compared the
  files' numbers and had three models wrong.
- **Growing a model in the game is a repaint at 8 x its scale, or a scale of 11 / 8 with the old 11 back.** The Gem
  Drill and the Crusher were made bigger on 2026-12-12 ("too tiny"; the Crusher for the fantasy) by drawing them 11 / 8
  times their files (`drillTune.SCALE`, `crusherTune.SCALE`): their 11-a-stud builds of the day before were proved the
  same model first (`TOTEM_PX=11` wrote their old maps and `.bbmodel` pixel for pixel, and `rig.json` as now), so those
  uploads went back in with nothing new uploaded. Their generators now paint at 11 by default
  (`os.environ.setdefault("TOTEM_PX", "11")` before the kit's import); the 8-a-stud files, export and ids are kept in
  each folder's `px8/`.
- **Not this kind of texture, so not measured against this rule yet**: the enemies and bosses, and the ability models
  with a flat or baked colour map (the Gargoyle's statue, the Spitter Pods, the Giant Pod, the bog
  roots, the Lich's skeleton, hand, spikes, piles and skull): `pixel_density.py` says "not painted in pixels". They get
  a pixel paint later (the user's, 2026-12-11), at this size. The Spider Queen, her egg and her young and the T-Rex have theirs in the game, and the
  giant skeleton's and the Gargoyle's statue's are shown (2026-12-12: Textures.md section 4's last five sub-headings),
  and the Grasp's hand's is shown the same day (its own sub-heading there, the last).
- **How a pixel looks on the screen** is its size over its distance: through the game's 70 degree lens on 1080 lines a
  pixel of `p` studs seen from `d` studs is `771 x p / d` screen pixels. A gun's at 2 studs is 20; an event model's at
  11 a stud was 1.2 to 2.8 from 60 to 25 studs, under what reads as pixel art. Film a comparison at the distance the
  thing is played from (`crusher_views.py`'s `match`), never only close.

### Painting a model again at another pixel (the events, 11 to 8)

- **The kit holds the pixel** (`Assets/models/Events/CursedTotem/totem_pixel.py`: `GAME_PX = 8`, `PX` from `TOTEM_PX`
  or the game's, and `S(n)`): the counts in the events' painters are still written in the pixels they were first
  painted at (11 a stud), and `S()` carries a count to the pixel in use. A new model on the kit writes its counts in
  the game's pixels and needs no `S`.
- **What has a size in the world keeps it; a line of one or two pixels stays one or two pixels.** A band's height, a
  tile's width, a period, where a row of bolts starts, a slit's length, a radius: through `S()`. A lit edge, a seam's
  core, a 2 x 2 bolt, a stamp: left. That is the whole of what makes the pixel read bigger with the design unchanged.
  The far side of a thing is written from its size (`tile - 1`), never as a second scaled number; things that must
  fill a face are worked out from the face's real size in pixels (the Crusher's `sole`: the old numbers had a lip and
  an edge seam past the sole's last pixel that were never drawn).
- **Geometry written in pixels moves by under a pixel** (`BAND = S(14) / PX`); geometry in studs does not move. The
  bones, the pivots, the triangles and `rig.json` must come out as they were: compare `rig.json` with the old one.
- **The proof is at the old size**: with the old pixel the generator must write the old maps pixel for pixel (and the
  old `.bbmodel`), or the edit changed the design. Only then look at the new size, picture by picture, beside the old
  ones (`preview/px11/`, and `preview/px_compare.png`).
- **A model on the packs' grid cannot be repainted by rule** (the gift, the Cauldron: 4 pixels a unit, every outline
  written pixel by pixel): it is drawn again on a coarser grid at the same size in studs (`STUD` 2.75 to 2), each
  shape redrawn in fewer pixels within the model's own rules. The gift's lid is its box plus 4 pixels and everything
  on its middle line is odd, so its box (33 pixels) could be 23 or 25, never 24; and Python's `round(2.5)` is 2 (a
  Gem's crown came out a row short: round half up).
- **The mesh goes up again with its maps**: the UVs are in the mesh, so a repaint is a new Model and two new images
  (the old ids kept under `px11` in the model's ids file), and the model's builder and `put_*.py` as before.
- **Before any of it, the old state is copied aside**: `Assets/` is not in git. `Assets/models/_before_px8/` holds
  every one of these folders as it was at 11 (read-only), and each model's `preview/px11/` its old pictures.

### Painting a model again finer (the Crusher 11 to 22, the Boulder Run's boulder 11 to 15, 2026-12-15)

The game draws both bigger since 2026-12-14 (the Crusher 2.75 times its file, the boulder 1.29 to 2.44), so their pixels
were 4 a stud and 4.5. Uploaded and in the Game place (Crusher: model 79725239028198, colour 78743258701428, glow
125009899887014, the ones before under `px11` in its ids file; boulder: model 84638069201699, colour 122188622648339,
glow 70615946369145, the ones before under `at11`), `boulderRunPieces`' `PIXELS` 11 to 15 with it. Not playtested. With
Studio's viewport drawing nothing, the upload was proved by data: the images' pixels read back through
`CreateEditableImageAsync` against the files, the pixels a stud from the meshes' UVs (`CreateEditableMeshAsync`).
`ContentProvider:PreloadAsync` on bare ids says Failure for every asset, good ones too: hand it the instances.
The files as they were: `Assets/models/_before_px22/`; before and
after: each `preview/before_after.png`.

- **Going finer is not `S()` alone.** "A line of one or two pixels stays one or two" is the rule for a coarser pixel;
  at twice the pixels it left hairs for edges, specks for bolts, three slits squashed into one and seams of two
  widths. **A mark keeps its size in the world and the pixels it gains go into its shape** (`crusher.py`'s `L(n)`): an
  edge is two tones, the outer the stronger; a bolt a dome of 5 x 5 with its shadow; a slit a slot with a lit lip; a
  polished bar a glint that fades. Nothing is added that was not there, but a line or two on a face left blank by the
  size (the belt's channel, a tile's sunk line, a hoop round a bell).
- **Rows are counted by the face, not down each column** (`top`, `foot`): on a wall with slanted ends a column's first
  pixel is on the slant, and drew a row of dots down it. A stone's rim is measured from its skin's own sides (`rim`).
- **The kit's `shade` reaches a pixel**: finer, its crease and shadow are scaled too (`shade` in `crusher.py`).
- All of it is behind `FINE` / `BIG`, so the old pixels still paint the old maps byte for byte (Crusher 11 and 8,
  boulder 14 and 11); meshes, bones and triangles are the same. The Crusher's map is 448 x 864, the boulder's 512 x 208.

### What the repaint taught (four families, 2026-12-11)

- **Count the marks at both sizes; the eye misses a missing row of rivets.** A census of stamps and tones a piece found
  what looking did not: the Rare Chest's band had lost every outer rivet (a guard `p.H < 4` that had to go through
  `S`), the Epic Chest its upper planks' eight nails, the Legendary its band's Gems (29 of 44).
- **A face's height in pixels is a ceiling**: its last row is cut short and usually holds no pixel, so `p.H >= 4` and
  a mark placed at `H // 2` break when that row is the difference. **A face an even number of pixels wide has no
  middle column**: a mark with a point loses it, and a triangle's tip misses row 0 (snap the mark's middle to a
  pixel's middle; the Legendary Chest's lid-end sun).
- **A guard goes through `S()` only if what it guards does.** `p.W >= 12` for a row of slits scales; `p.W < 4` for a
  two pixel bolt does not. An inset of two pixels on a narrow piece is where a thing starts, so it scales.
- **A light painted as one pixel steps still needs its whole reach scaled** (`tp.scale()`, for lengths that are not
  whole counts), or it floods a small face (the crystal's light on its rock, the Crusher's rim at 5.5).
- **A count that picks which faces get a detail by their size is tested on the size as drawn** (`p.w / scale`), not on
  a scaled threshold: rounding moved one of the meteor's plates across the line and gave it a pit more.
- **A stamp that fills its face needs a smaller drawing, not a scaled pitch** (the Wooden Chest's coin: at 7 pixels
  the skull and the rim ran into a blob, so a small coin keeps the skull and lets its bevel be the rim; the Legendary's
  keyhole has a small form for a face under 15 rows).
- **Never scale the counts inside the kit's `Picture`** (`shade`, `flanks`, `gap`): the relics paint with them at
  their own 8. And **a shared painter calls `tp.S` and `tp.scale` when it runs, never through an alias kept at import**:
  the Boulder Run's boulder swaps both for ones that carry from its own 14, and an alias would miss it. (So never
  build another model in a process that has imported `BoulderRun/boulder.py`.)
- **A chest that paints with both kits sets both switches** (`TOTEM_PX=11 CHEST_PX=11`; the three later chests assert
  it). At the old pixel a generator writes over its main files (only the totem and the Wooden Chest tag theirs): run
  the default again last.
- **A backup `.bbmodel` saved from Blockbench does not compare byte for byte** (format 5.0 keeps groups in a list of
  their own): compare meshes, UVs and pivots.
- **The game steps things in whole pixels of the map**, so a repaint changes a constant there: `meteorPieces`'s
  `Tune.PIXELS` (11 to 8: its plates open a pixel at a time), `boulderRunPieces`'s (14 to 11: its stones and face), and
  `MeteorCrystal/build_model.luau`'s `PIXELS_A_STUD` (the shine's tile, a pixel of it a pixel of the map). Grep the
  model's pieces module for `PIXELS` before the new model goes in. The generated `meteorLayouts.luau`,
  `meteorShapes.luau` and `boulderRunShape.luau` come out of their exports unformatted: run `stylua` on them, after
  which they were unchanged.
- **A picture's last row may be one its face only touches**, and which faces have such a row changes with the pixel:
  `p.j == p.H - 1` or `under >= 2` paints nothing there. Count rows from `p.mask.any(1).sum()` (the Hot Potato's
  `rows_in`). **Whether a face is odd or even across flips with the pixel too**: print every kind's `(W, H)` at both
  sizes first; a line centred with `from_mid` came out two pale pixels wide on an even face (the siege's conduits now
  snap to a column), and `np.round` on half pixels gives only even numbers.
- **A hazard band one or two rows tall needs bars three pixels wide**: at two they are squares and read as a zigzag.
- **A shape written in pixels keeps its own unit** (the Hot Potato's `PER_STUD = 11`: the bomb is the same size at any
  paint pixel); only where `PX` meant the paint does it follow the pixel.
- **A shared packer decides nothing by a piece's kind name**: the pod's `pack` lit every `Post`, `Fin`, `Skirt` and
  `Scoop` with the pod's hull heat, and the drill has a `Post` (1,301 lit pixels its uploaded map never had). The pod
  now passes its own `heat_of`. Run a model's regression BEFORE editing its kit, to tell your break from an old one.
- **Agents share one scratch folder**: each takes a subfolder (one's compare script was overwritten by another's).

### What was repainted, and where it is (2026-12-11 and 12)

Every generator below paints at the pixel in the table by default and, at its old pixel, writes its old maps pixel for
pixel. Shapes, bones, pivots and triangles are as they were (the Gem Drill's flywheel is 0.006 studs wider: 15 pixels
across became 11). Read back in the Game place: no blank MeshPart, every appearance Pixelated. **Not playtested.**
The numbers in pixels and the map sizes in sections 76 to 89 are the 11 a stud ones unless a line there says 8.

| Model | In its file | In the game | Map (was) | Where it is | New ids (model, colour, glow) |
| --- | --- | --- | --- | --- | --- |
| Crusher | 8 | 8 | 256 x 224 (384 x 272) | uploaded, Game place | 103373291084491, 75645056398167, 119426870660394 |
| Upgrade pod | 8 | 8 | 256 x 240 (256 x 432) | uploaded, Game place | 123859244414512, 124933940327266, 77268239753720 |
| Gem Drill | 8 | 8 | 256 x 112 (256 x 176) | uploaded, Game place | 123221438278356, 89193529831329, 117185419387314 |
| Siege crystal | 8 | 8 | 256 x 208 (256 x 352) | uploaded, Game place | 81447371320153, 79124011266924 (hurt 110978860826363, gold 94455867894360), 92730849375287 |
| Siege turret | 8 | 8 | 256 x 128 (256 x 208) | uploaded, Game place | 87296074128656, 132885749326198, 116427588374952 |
| Hot Potato | 8 | 8 | 48 x 32 (48 x 64) | uploaded, Game place; its icon rendered again from the new map (`icon.py`, `build.py --upload`: Pictures12 is Image 107172849176819) | 91435961121925, 138341668119399, 125000220781056 |
| Wooden Chest | 8 | 8 | 256 x 128 (256 x 208) | uploaded, Game place | 86828674609610, 121795051638272, 81001919395149 |
| Rare, Epic, Legendary Chests | 8 | not in the game yet | 256 x 192, 256 x 240, 256 x 256 (320, 432, 416 tall) | in Blockbench only, as before | none |
| Meteor | 8 | 8 | 256 x 96 (256 x 144) | uploaded, Game place | 88132172008818; fire 78885734130684, violet 132757065559128, pink 104660864302698, cyan 104795217418466; 98289695237770 |
| Meteor crystal | 8 | 8 | 256 x 224 (256 x 384) | uploaded, Game place (the shine's tile kept) | 89319933971647; violet 82209469375846, pink 88422329238942, cyan 139826102620597; 135916025517665 |
| Boulder Run's boulder | 11 (was 14) | 11 to 6.1 as it grows | 512 x 128 (512 x 192) | uploaded, Game place | 77086440151366, 138663641850403, 81463440075978 |
| Cursed Totem | 11, left | 7.3 (grown 1.5 times) | 256 x 240 | untouched | as before |
| Cauldron | 11, left | 8.1 (drawn 1.35 times) | 128 x 256 | untouched | as before |
| Lobby gift | 8 (`STUD` 2.0), redrawn | 8 | 128 x 256, 135 rows used (228) | uploaded 2026-12-12 (the user's yes), on the pad in the lobby and in the AFK place (its world and `ServerStorage.AfkWorldSource`) by `tools/lobby/free_rewards_pad.luau`, whose ids, `MIDDLES` and `PIVOTS` are the new export's | 129072312377345, 113589901372835, 140270283171299 |

The old uploads' ids are under `px11` in each model's ids file, and the old files in `Assets/models/_before_px8/`.

## 91. A stone arrowhead cut from the boulder, scowling down, its heart up the seam and out as its point (the Boulder Run's mark): uploaded and in the Game place (2026-12-12)

What hangs over the player the boulder hunts, so the squad reads who the bait is from across the map, in place of the
chevron of Neon bricks (the user's "make it an actual model with our style ... the most satisfying and juicier it can
be"). `Assets/models/Events/BoulderRun/mark.py`, on the boulder's kit (`boulder.py` imported: its ramps, its eye and
heart painters, `flats`, `pack`, `mirrored`).

```sh
cd Assets/models/Events/BoulderRun
python3 mark.py [preview]      # BoulderMark.bbmodel, tex/BoulderMark_*, mark_rig.json (and preview/mark_*.png); exits 1
                               # on an eye nearer its stone's flat's edge than a pixel, an eye out of its seat, flicker,
                               # faces lying on each other, three corners in a line, or daylight up the seam
python3 export_mark.py         # export_mark/: the 3 parts, maps and _local copies, manifest (each stone's line)
TO_FBX_EXPORT=$PWD/export_mark blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_mark.py --go    # ids in mark_ids.json
cd -; python3 tools/uimatt/strip.py Assets/models/Events/BoulderRun/export_mark/BoulderMark/upload.rbxm \
    Assets/models/Events/BoulderRun/export_mark/BoulderMark/upload_stripped.rbxm Tags
lune run Assets/models/Events/BoulderRun/build_mark.luau [local]   # boulder_mark.rbxm (or _local.rbxmx for ror)
python3 Assets/models/Events/BoulderRun/put_mark.py                # ReplicatedStorage.Models.Events.BoulderMark
```

- **What it is**: two STONES of the boulder's warm grey (`Stone L`, `Stone R`, mirror twins in paint), each a slab
  bevelled round its skin (its inner edge least, so the seam stays narrow), 0.1 studs off the middle; the molten
  HEART under both, its top a ridge in the notch and its point coming out under their feet, white-hot to its tip
  (painted hotter down it). **The notch is a scowl**: each stone's top edge is a brow, and under it an EYE of the
  boulder's gold (a wedge widening outward, proud 0.08 and sunk 0.1, a socket of shade painted round it) on both
  faces. 2.95 studs across, 3.63 tall, 1.08 thick; **138 triangles in 3 meshes** (each stone with its eyes 56, the
  heart 26), one 128 x 64 map at 8 a stud (the game draws it at its file's size near the camera).
- **The heart fills the seam as far as the game opens it, 0.2 studs** (`OPEN`): each stone moves along its own line
  (out and a little up, `mark_rig.json`), and the build fails on any point of the seam's middle plane that neither the
  heart nor a stone covers at that opening (`daylight`). Past 0.22 it shows daylight low down, where the heart narrows
  to its point, and the heart cannot be wider than the closed stones there; the first build checked only the closed
  seam and the game opened it to 0.66 (the finalize pass, 2026-12-12). The heart's faces under the stones are kept
  (they show as it opens).
- **What my own rounds changed, before it was shown**: the heart's top was a flat lid across the notch (from over it,
  a plug): now a ridge. A seam 0.24 wide with its bevels painted in the heart's light read as a flat orange board up
  the middle: the seam is 0.18 and only its edge pixel is lit. At 1.25 times it stood too big over a head (an avatar's
  width): 1.1, and the game grows it with distance instead.
- **What the game drives** (`Client/Utils/boulderRunMark`, VFX.md 92): every part a copy on a Motor6D off one anchored
  hub, a stone's opening a whole pixel at a time through its Transform; the heart's and the stones' glow (seams and
  eyes in the glow map) by heat, stepped; a PointLight on the heart; `Model:ScaleTo` in tenths with the camera's
  distance. No shadow (it would fall on its prey).
- Checked: the FBX read back (3.6e-7 studs), every mesh come in where exported, none blank in the Game place
  (`put_mark.py`, saved); ror films (`Assets/effects/boulderrun/preview.sh mark`); a Studio playtest (`event
  boulder`: it hung over the player, lit, facing the camera, and was freed at the end, no error). Model
  72440900967519, colour 76025885229197, glow 87402270340957 (`mark_ids.json`).

## 92. R6 made a zombie: the full-size bevelled parts, the round head with a sculpted face, clothes a step proud, a real hole with its ribs and crystals (the normal zombie): in Blockbench, round 5 (five designs, each a variant of the one zombie), not uploaded (2026-12-13)

`Assets/models/Enemies/Zombie/`: the Basic enemy's new body, asked for as "the normal zombie enemy model for the game
in our style ... the most satisfying and juicier it can be ... optimized because they are swarm enemies".

### The method for the next R6 horde enemy (read this first; the rest of the section is why)

1. **What the style is.** R6's six parts at R6's own size, 8 pixels a stud (a unit a pixel: the torso 16 x 16 x 8,
   each limb 8 x 16 x 8, the round head 10 across: `TORSO`, `ARM`, `LEG`, `HEAD_ROWS`), every part's upright edges
   cut one pixel wide (`bevels`), the head sixteen sides of two pixels with R6's measured four-step crown. On that
   body, **what the design HAS is a piece**: a brow and jaws on the face, cloth standing 0.25 to 1 pixel proud of
   the flesh, a hole that is a real hole with something in it, bone where the flesh is gone, chunky cut crystals,
   hair in clumps, a cuff, a collar, a shoe. **The paint only finishes it** (Textures.md section 4, "An R6 horde
   enemy"). It is never: a body of another shape, bare boxes, a face of paint alone, limbs thinned to fit under
   cloth, a spike, a claw, fingers or toes as shape, a smooth cap for hair.
2. **Open a boss's pixel render beside it before building and before showing**
   (`Abilities/Gargoyle/preview/pixel/renders/pixel_hero.png`, `pixel_face.png`): the two must read as one game.
   The Gargoyle is the measure: a brow over real eye slots, a mouth with depth, gems set in holes, one stone and
   one neon.
3. **Start from `Assets/models/Enemies/Zombie/zombie.py`.** Another zombie is a new entry in `DESIGNS` and, where it
   needs one, a new builder in `TORSOS`, `ARMS`, `LEGS` or a branch of `head`. Another kind of enemy on the R6 body
   is a copy of the folder with its own `LOOKS` (ramps), `DESIGNS` and builders; the rig (`PIVOTS`, `BONES`), the
   helpers, the checks and the paint helpers stay as they are. It needs `clips.json` (the game's clips' keys:
   `dump_clips.luau`) beside it. It reads the events' kit by path: `Events/UpgradePod/pod.py` (`pd`), which carries
   `tp` (`CursedTotem/totem_pixel.py`: `Picture`, the ramps, the light), `tt` (`CursedTotem/totem.py`: `Sized`
   frames, `part`, `stack`, the report) and `sk` (`Abilities/GiantSkeleton/skeleton.py`: `Piece`, `hull`,
   `cull_hidden`, the Blockbench writer).
4. **Coordinates**: pixels; x is the enemy's LEFT, y up, z its front; the floor is y = 0; a limb is written for its
   own side (`sided`, `SIDES`: `s` 1 the left, -1 the right, `tag` "L" / "R"). The bones are the in-game rig's
   (`Root` > `Torso` > `Head`, `ArmLeft`, `ArmRight`, `LegLeft`, `LegRight`), every piece rigid on one of them:
   nothing gets a bone of its own, so the MonsterR6 clips and the ragdoll run it untouched.
5. **Build a piece only with the helpers**, never from corners written by hand:
   - any block: `one(piece, bone, ramp, solid(walls(box), bevels(part), torn(hem)), frame, kind)`. `piece` is its
     Blockbench mesh, `kind` names its painter.
   - cloth on a part: `grown(part, proud, s)` (never proud toward the body's middle); the flesh under it:
     `flesh(part, s)`.
   - a torn edge: `torn(lines)` (the piece is over each line: a V or a slant, never a notch up),
     `torn(lines, under=True)` for a ragged top.
   - on the head: `plate(sides, rows)` for a piece lying on its flats (brow, jaws), `stack(...)` of `round_ring`s
     for a round thing (a beanie), leant blocks for hair (`HAIR_TUFTS`).
   - `crystal(piece, bone, frame, at, (lean ahead, lean to its right), wide, tall, sink)`: `at` on or just inside
     the face it comes out of, its foot `sink` inside. 12 triangles.
   - `band` (a cuff, a wrap), `shoe` (a shoe, a boot), `sleeve`, `trouser`, `arm_flesh`, `leg_flesh`, `arm_bones`.
6. **The numbers that stop two pieces flickering** (each was found by the build's flicker check; keep them):

   | Where | Rule |
   | --- | --- |
   | A limb's cloth | not proud toward the body's middle: it stands flush on the next part, as R6's parts do |
   | A limb's flesh | its inner wall 0.25 inside the part under a sleeve; flush (0) when the shoulder is bare |
   | Two tops | never in one plane: a sleeve's top 0.3 over the garment's, a garment over bare flesh 0.15 over the flesh's, a garment under another 0.4 under it |
   | Trousers | less proud (0.5) than the shirt that hangs over their waist (0.75); a jacket 1.0 over a tee 0.25 |
   | Two pieces end to end | cut by ONE line, one over it and one under it; never overlapped |
   | Inside a shoe, a boot, a cuff | WHOLLY inside: the inner walls of the two are the limb's own and MEET (the upper piece begins where the lower's wall ends), never overlap |
   | A band on bare flesh (a wrap) | its inner wall 0.1 inside the limb's, so it is not in the flesh's plane |
   | Hair over the brow | a clump leant its own way, so none of its faces is in the brow's plane |
7. **What may be in what**: flesh and cloth of two bones may stand in each other up to 1.3 pixels (`too_deep`); a
   hard piece (`HARD`: a crystal, a bone, a jaw, hair, a hat) stands in nothing of another bone's. A head piece is
   never in the shirt at rest (the lower jaw is in front of the chin, over the shirt's top). A crystal stands on ONE
   flat of its seat, inside that flat's edges (`off_flat`), its foot inside the seat (`check_seated`).
8. **Asked for "variants", build whole different designs**, each from parts that swap (`DESIGNS`, `SLOTS`,
   `ZOMBIE_PARTS`), and keep fixed across all of them whatever the user has said they like (here the eyes). Show
   them on `designs.py`'s two sheets (a row a design; a row a part, each tile named as `ZOMBIE_PARTS` takes it) and
   as a Blockbench tab each. **Every design shown is finished as if it ships**: the user kept all five.
9. **Before showing anything, in this order** (a design is not shown on its build checks alone):
   1. `ZOMBIE_DESIGN=N python3 zombie.py cross`: every check line reads "none" (through each other, flicker, feet
      not in their seat, corners in a line, off its flat, lying on each other, not joined, too deep, folded), the
      Walk's lowest point is no lower than -0.12 studs, the triangles are under the budget, and no crystal is over
      0.1 studs into another bone's part in the clips.
   2. `python3 designs.py`, then LOOK at each `preview/design_N.png` enlarged (crop a tile: the sheet is 3,290
      wide), beside the boss render. What reads wrong at this size is wrong (a smooth hair cap read as a beret).
   0. **No glow map** (section 93, the user's: an enemy is a skinned mesh in a crowd, and nothing may write its
      glow): the generator writes the colour map only, the previews are drawn without it (`STRENGTH = 0`), and what
      is alight is painted a tone brighter. The zombie's files still write one: it is not to be uploaded.
   3. `python3 unseen.py faces` for each design (about 15 minutes for five at once): what nothing sees is a face
      to take out or a piece to shape another way; what is seen as a strip is usually a piece not WHOLLY inside
      another.
   4. `ZOMBIE_DESIGN=N blender -b --factory-startup --python export.py` (the FBX, read back: the built triangles,
      seven bones, 0 corners not on exactly one bone) and `tools/pixel_density.py --units 8 --scale 1` (8.0).
   5. **Load each in Blockbench and look at every new piece from over it and from under it.** Blockbench and the
      game draw ONE side of a face; `bbrender.py` draws both, so a face wound wrong or folded shows in no offline
      render (the brow, below).
10. **The budget**: up to 1,000 triangles a body (the user's), paid up to 255 times. The head is a quarter of it
    (238) and stays: it is what a player looks at and the roundness asked for. A crystal is 12, a bevelled limb's
    flesh 38, a sleeve 48, a trouser leg 32, a 16-sided ring of the head or a hat 32. Cut what nothing sees and
    what is drawn whole for a strip; a face open to the air stays (the header's rule).
11. **In Blockbench through the MCP** (section 18): a tab of mine is closed before its file is loaded again, since
    `loadModelFile` on a path already open only switches to that tab (I renamed the user's tab so, once). A tab
    marked unsaved is read first (`Undo.history`, `Undo.index`: index 0 means every step was undone) and left alone
    if it holds anything. The model's front is toward -Z there: `Preview.selected.controls.target.set(0, 38.5, -2)`
    and `camera.position.set(5, 49, -20)` look down on the face. Put the user's active tab back after.
12. **Waiting on background work**: wait on the process ids (`while kill -0 $PID 2>/dev/null; do sleep 3; done`). A
    loop on `pgrep -f "<the command>"` matches its own shell and never ends (three times now, the mummy's too).
13. **Then read section 93's "Before building the next one"**: how pieces must MEET (a loose end is its source carried
    on, few pieces, bands all round at full width, nothing through anything) and the lean pass past the camera
    survey. The mummy's first showing passed every check above and was still sent back on those.

**Five rounds, each kept whole** (generator, previews, `.bbmodel`, FBX):

1. `round1/`: a body of my own in the bosses' cut blocks (364 triangles), built after reading "that zombie is bad,
   you should not have the old zombies as examples" as "not R6". Sent back: "I Think you should go with the r6 style
   like the zombies we already have in-game", with `/mnt/HDD/Assets/Models/Rigs/Blender R6.blend` (its `MBlocky`
   parts are the classic body: torso 2 x 2 x 1, limbs 1 x 2 x 1, the round head 1.2 across).
2. `round2/`: those boxes bare, no bevel, a ten-pixel head of three steps, and everything else paint (184
   triangles). Sent back: "You went too hard with the r6 look and not at all. For example, the parts of the r6 has
   bevels, the head is more rounded, the current one looks bad. You can make the clothes have depth, the same with
   the crystal on the torso and other things ... Make it have the r6 body but with improvements that makes it look
   like a zombie."
3. `round3/`: bevels on the upright edges, a head of sixteen sides with a two-step crown, the cloth at R6's size and
   the FLESH a pixel inside it (thin forearms and shins, a bone as thin as a stick), four-faced spikes for crystals
   and for claws, the face still paint on a cylinder, held to 490 triangles. Sent back: "It looks ~bad, you can go
   up to 1k triangles and only 6 bones (just like the r6). Also the claws like these don't really go with this."
4. `round4/`. **For a horde enemy "our style" is the bosses' way of working put on R6: R6's parts at R6's size with
   their bevels and the round head, then SCULPTED where the design has a thing (a brow, jaws, a hole with what is in
   it, cloth over flesh), and the paint restrained** (the Gargoyle: a brow over real eye slots, a mouth with depth,
   gems set in holes, one stone and one neon). A face painted on a cylinder and limbs thinned to fit under cloth are
   neither R6 nor the house. Spikes are the bosses' horns and claws: on an R6 body they do not belong. It ended as
   one body with six faces to choose from, of which the user kept the first ("I like the eyes of the default Zombie
   go with those").
5. This one: **five whole zombies in that one style, built of parts that swap**. The six faces were not what was
   asked: "With variants I was refering you to make different models of the zombie maintaining the same style, this
   way I can choose the parts I like the most from the zombies and unify them into the best zombie that we can do."
   **"Variants" of a model to choose from are different whole designs, never one design with one part changed.**
   On seeing them: "I'll probably use each one as a variant of the same zombie", so **all five are finished models**
   (each its own `.bbmodel`, maps and FBX), not sketches to pick from.

```sh
cd Assets/models/Enemies/Zombie
python3 zombie.py [preview [names]] [joins] [buried]   # Zombie.bbmodel, tex/, rig.json, its checks; preview/*.png (12 s)
ZOMBIE_LOOK=Plague|Cadaver python3 zombie.py preview hero   # another colourway, written beside the first
blender -b --factory-startup --python export.py        # fbx/Zombie.fbx (skinned), read back
python3 designs.py [numbers]                            # every design built: preview/designs.png (a row a design), parts.png (a row a part)
ZOMBIE_DESIGN=3 python3 zombie.py preview design        # one design (Zombie3.bbmodel); the first is Zombie.bbmodel
ZOMBIE_PARTS="top=open,jaw=grin,torso=tie" python3 zombie.py   # parts of other designs on a design: ZombieMix.bbmodel
python3 unseen.py [faces]                               # the faces no camera sees in any pose
lune run dump_clips.luau ../../../animations/MonsterR6 clips.json   # the game's three clips' keys, for the checks
python3 tools/pixel_density.py --units 8 --scale 1 Assets/models/Enemies/Zombie/Zombie.bbmodel   # 8.0 a stud
```

- **Every piece is a box cut by its part's planes** (`solid(walls(box), bevels(part), torn(hem))`: the corners where
  three planes meet inside all the others; cached by its planes, since a pose builds every piece again). Two pieces
  of one part then share its bevels and its hems to the number, and a part with a hole in it is the boxes left
  round the hole, each cut by the part's own planes. This replaced lists of corners written by hand.
- **Bevels** (`bevels`, `BEVEL`): every part's upright edges cut back 0.707 pixels each way, so the cut is exactly
  one pixel wide in the paint (R6's own is 0.52), and the top edges of the torso, the shoulders, and the hands' and
  feet's ends. The kit's `tone_of` paints a cut by where it looks, so each is a lit or a dark line by rule.
- **The head** (`HEAD_ROWS`): R6's measured profile (`Equipment/blocky/bbfile.py`'s `HEAD_PROFILE`), which is a
  wall five pixels tall and a crown of FOUR steps one pixel long each; sixteen sides two pixels wide, so the paint
  runs round it on one grid (`column`, `strip`). Its chin is one step and a second that runs on down inside the
  torso, so its foot cap is inside the torso in every pose and is left out (`always_within`). 238 triangles: a
  quarter of the body, on the part a player looks at.
- **The face is sculpted on the head's front** (`plate`: a piece lying on some of the head's sixteen flats, its own
  flats parallel to them, so its pixels are the head's a little bigger): a brow on five flats, thick at its foot and
  thin at its top, its foot lowest at the middle of the face (it scowls); the upper jaw on three, with the nose's
  upper teeth, one row; the lower jaw on three, in a frame of its own that hangs a little open and askew, its teeth
  along its top. **The eyes are the slot left between the brow and the upper jaw, the mouth the gap between the
  jaws**: both are the head's own wall, the mouth painted dark. Nothing is cut into the round head. The brow stands
  0.8 proud so a match's camera, which looks down, still sees the eyes under it. The wall's five rows are the
  face's: the brow's foot, two of eyes (the nose's holes between their feet), the upper teeth, the mouth. **A plate
  is a whole number of rows tall**: the upper jaw at 1.1 pixels put its teeth on a sliver a tenth of a pixel tall.
- **The lower jaw is wholly over the shirt** (the user's, on the first showing of this round: "The 'Jaw' is inside
  the shirt, you don't have to lower it that much"): it is in front of the chin, its hinge raised and its drop 9
  degrees to 4. It is no longer in `tt.SEATED`, so the build fails if it is in the shirt at rest.
- **Five designs, five slots** (`DESIGNS`, `SLOTS`, `PARTS`): a design names a part for its crown (`top`), its lower
  jaw, its torso, its arms and its legs; `TORSOS`, `ARMS` and `LEGS` are tables of builders, the head's two are
  branches of `head`. Every design has the first's eyes (slanted slits alight under the brow). All five pass every
  build check; each is under 1,000 triangles (the counts after the lean pass below):
  1. **The torn shirt** (886): the round 4 body. `bare` crown (the skull at the left temple, two crystals), `hang`
     jaw, `hole` torso, `stump` arms (one bitten to the bone), `rags` legs.
  2. **The office worker** (971): `hair` (six clumps, each a block leant its own way with its end torn to a point: a
     mop, a lock over the left brow, one down each side and the nape, a tuft; the scalp shows between them), `grin`
     (the upper jaw on five flats and the lower shut on it: two rows of teeth round to the cheeks), `tie` (a whole
     shirt, a collar flap each side standing over the shoulders, a knot and a blade hung askew to a point, crystals
     through the right shoulder and the back), `cuffs` (a sleeve rolled under a cuff band, a bite out of that forearm
     to its two bones; the other sleeve long), `shoes` (long trousers with a crease, one shoe).
  3. **The hollow one** (831): `open` (the head ends at its wall's top, which is the hollow's floor; what is left of
     the crown is a broken rim of wedges, a flat of the head each, high on its right and gone on its left; three
     crystals stand in it), `none` (no lower jaw: the upper teeth over the dark), `hollow` (bare; the chest ends
     ragged at a point under the breastbone and hangs on a spine of a bar and three vertebrae and one strip of
     flank, two ribs between them, crystals grown up from the hips' top; a shred of shirt over one shoulder),
     `gone` (an arm torn off at the shoulder to a stub and the knob of its bone, the other bound in turns of
     rag), `shorts` (one shin eaten to two bones on a foot of bone).
  4. **The hoodie** (898): `beanie` (a rim and a slouched crown of rings, a crystal through it), `hang`, `jacket` (a
     tee under a jacket a pixel proud that hangs open in a V, zip teeth down each edge, a sore alight on the tee
     between them; its hood a wedge on the back), `floppy` (one sleeve hangs past the hand so no
     arm shows; the other pushed up under a thick roll, the forearm's veins alight), `boots` (one leg tucked in with
     a patch sewn on the knee as a piece, the other torn off over the knee).
  5. **The overgrown** (882): `grown` (four crystals over the right of the crown), `glow` (the hanging jaw with the
     mouth alight), `sash` (what is left of the shirt runs from the right shoulder to the left hip; the bare left
     shoulder and chest have crystals out through them and specks of the infection in the skin round them),
     `crystal` (the left forearm gone: three crystals grown down out of the elbow's flat end; two out of the other
     arm's side), `shard` (two crystals out through the right thigh).
- **What makes parts swap**:
  - **The sleeves follow the torso** (`GARMENTS`, `garment(tag)`): its ramp and how far proud, or none on a bare
    shoulder (the hollow one's both, the overgrown's left). Every arm builder takes that and builds with no sleeve
    when there is none: the flesh then runs to the shoulder's top with its top edges cut, and **a bare arm stands
    flush on a bare torso** (`flesh(..., 0.0)`, and `FLUSH`): the quarter pixel its inner wall is set in for a
    sleeve left a gap, and the joins check failed the arm as loose.
  - **What may stand in another bone's piece is decided by what it is, not by its name** (`HARD`, set in
    `blocks_of`): flesh and cloth of two bones may (R6's parts are flush, so their clothes are in each other), a
    crystal, a bone, a jaw, hair, a hat may not. `too_deep` then fails any flesh or cloth more than 1.3 pixels into
    another bone's (the head left out). Round 4's list of named pairs could not cover twenty-odd parts.
  - **A crystal's hole is painted on whatever it stands on** (`stones`, `burst` with no names: every crystal of the
    picture's bone), so a crystal can be moved to another part with no painter changed.
- **Things this round's checks found**:
  - **A top that lies in another's plane flickers**: a garment over bare flesh has its top 0.15 over the flesh's
    (the sash), one under another has its top under it (the tee, 0.4 under the jacket's).
  - **Two pieces that meet end to end are cut by the one line**, one over it and one under it (`torn(..., under=True)`:
    the flank under the chest's foot, a bitten hand's ragged top), never overlapped: their walls are one plane.
  - **Hair is clumps, not a cap**: a smooth cap over the crown read as a beret, and cut to a hairline by a plane
    its stretches' cut faces lay in one plane and flickered. Six blocks, each leant its own way with a torn end,
    read as hair and cost 86 triangles where the cap cost 146.
  - **A shoe's sole is cut at its edges** (`shoe`: `bevels(..., foot=True)`): standing 0.75 proud its square corner
    was 0.148 studs under the floor at one key of the Walk; cut, 0.119.
  - **A crystal near a garment's cut edge stands in two pieces** (`off_flat` now names the seat and the faces): the
    overgrown's were moved off the sash's edge and lower than the top bevel.
- **Clothes are proud of full-size R6 parts** (`grown`, `SHIRT` 0.75, `TROUSER` 0.5; round 3 had it the other way
  and the limbs came out thin). The flesh under a hem is the R6 part itself. What stops the proud cloth of two
  parts side by side from flickering: a limb's cloth is NOT proud toward the body's middle (it stands flush on the
  next part as R6's parts do), a limb's flesh has its inner wall a quarter of a pixel in (`flesh`), a sleeve's top
  is a third of a pixel over the shirt's (their top cuts would be one plane where they meet), and the trousers
  stand less proud than the shirt that hangs over their waist. The build's flicker check found each of these.
- **A hem is a V or a slant** (`torn`): the cloth is what is over each line, so a piece can end in a point down but
  not a notch up; the notches are where two pieces meet. The shirt's hem is five lines over three pieces, torn high
  over the right hip where the belly and the belt show. `hem` paints each column's last pixel a tone down.
- **The hole in the chest is real** (`HOLE`, `HOLE_DEEP`): the shirt is five pieces (each side of it, over it,
  under it, behind it), its sides painted cloth, then flesh, then dark as they go in (`paint_shirt`, by how deep a
  pixel is), two ribs across it with their ends in its sides, and three crystals grown from its back, the biggest
  out between the ribs past the shirt's front. Its back is lit round the crystals (the `pit` ramp glows a little).
- **A crystal is a square bar cut to a point off its middle** (`crystal`, twelve triangles), as a quartz is: three
  in the chest, three out of the back (one tall enough to show over the left shoulder from the front), two out of
  the crown over the bare skull of the temple. `burst` paints what each tore **only on the face it stands on**,
  asked under the face where the crystal goes through it; the skull cracks and does not tear (a dark rim only).
  `off_flat` fails the build when one leaves its seat over a bevel or across two pieces (section 76's rule); the
  round head is exempt.
- **No claws and no toes** (the user's: "the claws like these don't really go with this", then of a block of toes
  out of each leg's front, "Having toes doesn't really go with the style"). A limb ends as R6's does, its end
  bevelled: the right arm's end is the hand, its fingers two rows of paint; a leg's end is the foot. The left arm
  is bare bone under a sleeve torn off at the shoulder: the skin ends in a ragged V, dark inside and never red, its two bones bare,
  a hand of bone with its finger gaps painted. **What R6 does not have (fingers, toes, claws) is not added as
  shape.**
- **The model's depth is painted from the model** (`shade`, the kit's `Picture.shade` asked half a pixel off the
  face): a tone down beside another piece's foot, one for each of the two rows under whatever stands over them. So
  each hem, the brow, the jaws, the ribs and the crystals darken what is under them by rule.
- **A face with a corner INSIDE it folds over itself** (the user's, on the five: "The 'Brow' is broken on all of
  them, it has some invisible faces on the top"; it had been so since round 4). A `plate` had a corner of its back
  at every flat of the head. The hull's top and foot are flat, and the head's wall bows out past the chord between
  the plate's two ends, so those back corners lay inside the top and the foot; the kit's `hull` keeps every point
  that lies in a face, and a face is drawn as a fan from its first corner, so the fan doubled back and part of the
  top was drawn from behind: not there in Blockbench or in the game. The offline renderer draws both sides of a
  face, so no render showed it. A plate's back is now only at its two ends. **`folded` fails the build on any drawn
  face that is not a convex ring wound one way**; it also found the upper and lower jaws' tops and feet. **Check a
  hull-built model's faces by rule, and look at a new piece in Blockbench from over it, before showing it.**
- **The lean pass, on all five** ("make sure this is the most optimized it can be"): the camera survey
  (`unseen.py`, every design, 23 poses) found 4 drawn triangles nothing ever sees in the five together (the backs
  of the first's two ribs), so what was left to cut was what is drawn whole for a strip of it:
  - **A piece inside a shoe, a boot or a cuff must be WHOLLY inside it.** Their inner walls stood a tenth of a
    pixel inside the limb's own to keep out of the trouser's or the sleeve's plane; a strip of the flesh's foot, a
    tucked trouser leg's end and a rolled sleeve's end then stood out past that wall, and each whole end (6
    triangles) was drawn for the strip. The inner wall is now the limb's own, and the piece over it BEGINS where
    that wall ends (a trouser leg at or over the shoe's top less its cut edge, a sleeve ON its cuff's top), so
    the two walls meet and never overlap. `band(..., inner=0)` for a cuff; a wrap on bare flesh keeps the tenth.
  - **The jacket is a block each side of its middle**, its open edge cut IN toward the middle as it goes back
    (`LAPEL_IN`), so the two close behind the tee and are one back. As two front panels on a two-piece back it
    drew the back's front inside the body, and the panels' backs lay on it (`kissing`). 98 triangles to 74: one
    half's wall on the middle is against the other half and behind the tee, the only face a second survey of the
    trimmed five never saw, and is left out by `drop`.
  - **Nothing is built that cannot show**: the tee's hem is under the trousers' waist all round, so the jacket
    design has no belly (16); the tee's top edges are inside the jacket and are not cut (18).
  - **Two bands a pixel apart are one band with the gap painted**: the wrap's ledges between its two turns were
    28 triangles for one row of pixels.
  - The first's ribs lie on the hole's back (4).
  The five went 904, 997, 869, 978, 896 to **886, 971, 831, 898, 882**. What is left in the survey's list of
  strips is open to the air and stays (the waist's ledge, a hem's underside, the scalp between clumps of hair).
- **In the clips' keys** (`python3 zombie.py cross`: the hard pieces of one bone in any piece of another, every
  third key): the jaw goes up to 0.24 studs into the chest in the Spawn's nod on every design (the clip's, as the
  R6 head does today); every crystal is under 0.1 studs into another bone's part, after the ones over a shoulder,
  on the jacket's back, by the overgrown's neck and on its thigh were moved.
- **886 triangles of the 1,000 the user allowed** (design 1; today's R6 body: 352), one mesh, a 64 x 144 map. By
  piece: head 238, brow 26, upper jaw 18, lower jaw 18, crown crystals 24; shirt 96, belly 10, waist 28, ribs 12,
  chest crystals 36, back crystals 36; each sleeve 48, right arm 38, left stump 26, its bones 16, its hand 28; each
  trouser leg 32, each leg 38.
- **The bones are R6's six (torso, head, two arms, two legs) under the `Root` the game moves a body by**: the
  in-game rig to the number (`tools/rig/r6_zombie.py`'s `pivots`), so the three MonsterR6 clips and the ragdoll are
  untouched. Nothing got a bone of its own: the jaw is rigid on the head. The Walk's lowest point is 0.095 studs
  under the floor (a toe). In the clips' keys the parts of two bones that cross are the ones every R6 clip crosses
  (a limb against the torso, the head and jaw into the torso's top when it nods).
- **`always_within` no longer builds the body for every pose**: a pose only turns bones, so a face's sample points
  are carried to the pose by its bone's frame and back to the rest by each other bone's. The build went from two
  minutes to twelve seconds.
- **Shown, not picked**: three colourways (`preview/looks.png`): `Rot` (sage skin, lime fire, violet rags: the one
  in Blockbench), `Plague` (pink fire, slate rags), `Cadaver` (grey-blue skin, brown rags).
- **Checked, all five**: the build's checks (flicker, seats, off its flat, corners in a line, folded faces, joins,
  flesh and cloth too deep in another bone, shape in poses, the floor in every key of the three clips, the budget);
  the clips' crossings above; each one's FBX read back (`fbx/Zombie.fbx`, `Zombie2.fbx` .. `Zombie5.fbx`: the
  built triangles, `Root` and the six bones, every corner whole on one bone, 520 to 619 corners); 8.0 pixels a
  stud each (maps 64 x 144, the hoodie's 96 x 112); the camera survey; seen in the offline renders
  (`preview/designs.png`, `parts.png`, each `design_N.png`) and in Blockbench (five tabs: `Zombie` for the first,
  `Zombie2` .. `Zombie5`; the brow looked at from over it there). The survey run again on the trimmed five: nothing
  drawn goes unseen. Not uploaded, not in the game.
- **The game step, on the user's word** (no code or data changed). With five variants of one enemy the game also
  needs a way to give a spawned Basic one of five models (today an enemy names one `ModelName`): to be designed
  then. For each: `fbx/Zombie<N>.fbx` as a Model and the two maps as
  images by group 34796361; the shipped shape of section 8 under `ReplicatedStorage.Models.Enemies` in the Game,
  Lobby and AFK places with a SurfaceAppearance (`Pixelated`, and NO emissive mask: section 93's rule, which came after
  these were built; its `tex/*_emissive.png` stay on disk and are not uploaded, and `zombie_views.py` still draws
  them, so its previews are brighter than the game will be until `STRENGTH` is 0 there too);
  `Basic.luau`'s `ModelName`; the Index's picture. `CollisionSize` 2 x 5 x 1.4 stands (the same body).

## 93. The zombie's body made a mummy: wraps proud of the part, windings all round it, loose ends that are their winding carried on, mouths strapped shut, gold and scarabs (the mummy): in Blockbench, round 2 and its lean pass (five designs), uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/`: asked for as "a mummy model in the style of the zombies models. Make 5 variants ...
the most satisfying and juicier it can be". It is section 92's method to the letter (read that first): the folder is a
copy of the zombie's with its own `LOOKS`, `DESIGNS`, builders and painters; the body, the rig, the helpers, the checks
and the scripts are unchanged (`MUMMY_DESIGN`, `MUMMY_PARTS`, `MUMMY_LOOK` in place of the zombie's). `round1/` is the
first showing, kept whole.

```sh
cd Assets/models/Enemies/Mummy
python3 mummy.py [preview [names]] [cross] [joins] [buried]   # Mummy.bbmodel, tex/, rig.json, its checks
python3 designs.py [numbers]                                   # all five: preview/designs.png, parts.png, Mummy2..5.bbmodel
MUMMY_PARTS="top=nemes,torso=ribs" python3 mummy.py            # parts of other designs on a design: MummyMix.bbmodel
python3 unseen.py [faces]                                      # the camera survey (about 12 minutes for the five at once)
MUMMY_DESIGN=N blender -b --factory-startup --python export.py # fbx/Mummy<N>.fbx, read back
```

### Before building the next one (an enemy on this body, or anything dressed, wrapped or strapped)

What the two rounds and the lean pass cost, as a list to work down BEFORE the first showing. The reasons are the two
sections under it.

1. **Start from a copy of the newest folder** (`Mummy/`, which has the zombie's kit plus `askew`, `wound`, `tail`,
   `band_round`, `on_flat`, `gem`, `scarab`, `ends_square`). Change `LOOKS`, `DESIGNS`, the builders, the painters.
2. **Name pieces by the THING, not by the block**: one piece name (one Blockbench mesh) for a thing and everything
   that grows out of it (a band, its knot and its tail; a jaw and its beard; a hat, its brim and its badge). Count the
   meshes `write` prints: the mummies are 21 to 24. Over about 25, look for parts that are one thing.
3. **A loose end is `tail`**, never a block of its own: the source's piece name, its plane, its thickness (not more),
   beginning where the source ends. Never lean it out of the plane.
4. **What goes round a part goes ALL round it at the part's full width plus its own proud** (`grown`), also where a
   limb hides it at rest. Under 1.3 proud on the torso (`SOFT_DEEP`), or the build fails it as too deep in a sleeve.
5. **Nothing passes through anything the user can select**: two bands meet end to end (`band_round`, the touching
   ends dropped) or one ends ON the other's edge (the sash under the collar: `top=`, `drop=`). A band never crosses a
   face piece. Two that must cross (the chest's X) stand at two clear heights.
6. **A thing that hangs begins ON what it hangs from** (under a hem's foot, on a belt), its back in it.
7. **A round thing on the head follows the head** (plates on its flats, rings), never a box behind it.
8. **Small props are few and shaped** (six scarabs with a domed shell, not eight boxes; no legs). If a prop needs a
   second look to be read, it is wrong or too many.
9. **Ask what the face does before designing five mouths**: the user wanted none ("strapped ... non-existent"). A
   creature's defining feature (a mummy is bound) goes on the face too.
10. **The lean pass is three lists, not one** (the survey alone was answered "this is the most optimized it can
    be?" and 40 to 58 triangles a body were still there):
    1. `python3 unseen.py faces`: what no camera sees in any pose. Cut those.
    2. `python3 mummy.py buried`, reading only the faces whose piece and whose cover are on ONE bone, or whose area
       is under about 2 square pixels: a face between two bones (a sleeve's inner wall, a trouser's top) is hidden
       at rest and seen in a clip, and stays.
    3. The by-piece line against what each piece shows: any stretch, wall or bevel under half a pixel tall or wide
       is triangles for nothing. Found this way: a band stopping 0.15 short of the head's next ring (32), walls
       0.45 tall under a scarab's slopes (12 each), walls 0.1 tall over a stone's setting (8 each), bevels 0.2
       across on a beard (16), bevels on a collar's ends inside the sleeves (20).
11. **No glow map on an enemy** ("you should not put emissive maps on the models of the enemies, mostly because its
    not performant to change them in a skinned mesh"; performance/17: a shading write on a skinned mesh in a crowd
    rebuilds the cluster, about 4 ms for 60 rigs). A mask never written measured free, so this is a rule against
    ever animating it and against an image a variant for nothing. `write` saves the colour map alone, the previews
    are drawn with `STRENGTH = 0`, and the eyes are painted a tone brighter (`fire` 1 and 2) to be their own light.
12. **Reloading tabs in Blockbench**: read `ModelProject.all` before and after and report both; after
    `tab.select()` wait and check `Project === tab` before `Project.close(true)` (close acts on whatever is
    selected); render with a throwaway `THREE.WebGLRenderer` on `scene` to a PNG in the kit's `preview/` and put
    the user's tab back.

### The rules round 2 set (the user's, on the first showing; they hold for any wrapped or dressed model)

The first showing was liked ("Good, but") and sent back on how its pieces met. The user opens each model in
Blockbench, selects pieces by name and looks at each join.

1. **A loose end is its source carried on, never a part of its own**: "The strips are good but I want them to be
   extensions from the actual model and not individual parts, extensions with the same thickness and not more than
   it." Round 1's strip was a block of its own, 1.2 thick, leant, stuck 0.6 up inside a band. `tail` builds it as
   the SAME piece (one mesh) in the source's own layer: its outer face is the source's plane, its thickness the
   source's proud less a twentieth of a pixel (so its back is never in the plane of what is under it), it begins
   exactly where the source ends (at its foot, or under the one line of a torn hem: `roof`), and that touching end
   is left out (`drop`). No lean out of the plane. 14 triangles.
2. **A knot, a tail, a beard, a cobra is part of what it belongs to**: "the knot and tail of the head ... should be
   one object connected to the head band, stop using too much different parts, it looks strange"; "'Beard' should
   also be connected to Jaw"; "you can connect 'Uraeus' and Brow to it". One piece name each: `Head Band` (the brow,
   the band round the head, its knot, its end), `Jaw` (the mask's chin and its beard), `Nemes` (cap, cloth, brow,
   cobra). The five went from 25-28 pieces to 21-24.
3. **A band, a sash, a collar goes ALL round the part at its full width**: "The bands of the torso don't have a
   connection on the bottom part like its done on the top part"; "'Sash' doesn't go around the body only the front
   and back"; "'Collar' ... don't fit the overall torso horizontally". Round 1 ended them at the torso's sides (x 8)
   because the sleeves begin there; the wraps are 0.75 wider, so each read as a sticker on the front and one on the
   back with a notch at the armpit. `wound` and the collars are now the torso's block proud all round (`grown`),
   under 1.3 proud (what cloth of two bones may stand in each other): at rest their sides are in the sleeves, and a
   swung arm shows them joined.
4. **Two windings never pass through each other or through a face piece**: "the head bands go through them or
   through the brow which looks ~bad". A winding round the head is now the brow carried on round it (`band_round`:
   plates on the head's flats, their heights and thickness the brow's own at its ends, the touching ends left out),
   so there is one band and nothing to cross. The queen's sash ends ON the collar's foot ("it overlaps with
   'Collar'": it was inside it).
5. **A thing that hangs starts on what it hangs from**: "'Apron' is a little floating" (it began under the belt's
   top and stood half a pixel off it). It now begins on the wraps' hem's foot with its back in the belt.
6. **A round thing on a round part follows it**: "'Nemes' is just a giant block on the back and two triangles on the
   sides, the rounded top is good". The cloth is three plates round the back and sides of the head from the cap down
   to over the shoulders, wider as they go down, open at the face.
7. **The mouth is strapped shut**: "make them also have their mouth strapped, so their mouth is non-existent
   because of their straps". Every design has a strap under the upper winding, over the wall's last row and the
   chin's top (`STRAPS`: a wide one, a thick one, one that rises to the cheeks, a veil; the pharaoh's is his mask's
   chin). No mouth, no teeth, no lower jaw hanging.
8. **A beard hangs under the chin**: "'Beard' looks goofy, like a party popper in the mouth" (it stood forward out
   of the mouth's height at 20 degrees). It hangs straight down from under the chin's jut, its front the chin's own,
   its back clear of the collar, braided in the paint.
9. **Fewer, better small props**: "I don't like the scarabs ... take out like 2 of them and make them better in
   general, they don't need legs, the head is just a big square". Six, not eight; each a domed shell of six sides
   (its back sloped in from its foot to a flat under half its size) and a small low head (26 triangles).

### What it is

- **The wraps** are the zombie's garments in linen: the torso's and the sleeves' 0.75 proud, the legs' 0.5, torn
  hems, the dried flesh under them (hands, feet, a slit, a torn hip). A winding over them is the part's block cut
  between two parallel planes (`askew(n, at, wide)`); two that cross stand at two heights (0.25 and 0.5 over the
  wraps).
- **The face is the zombie's**: the brow and the upper jaw are two windings, the eyes are the zombie's eyes in the
  dark of the slot between them; the pharaoh's plates are his gold mask (`MASKED`).
- **Grave goods**: `gem` (a cut stone, a lozenge, in a gold setting or bare; 28 triangles), `scarab`, a collar,
  bracers, a headcloth, a crown. A hole is section 92's (`holed`), with ribs and a stone or a scarab in it.
- **The five** (each passes every build check; triangles as built):
  1. **The wrapped one** (948): the brow's winding right round the head, knotted behind the right ear with its end
     hanging; two windings crossed over the chest and round the body, an amulet where they cross; a slit across
     the belly; a winding's end trailing past the left hand, torn ends off the right elbow and the right hip.
  2. **The pharaoh** (838): a gold mask and its beard under a striped headcloth with a cobra, a broad collar to a
     point with a stone hung at it, gold over the shoulders, bracers, a pleated kilt with a blue apron, anklets.
  3. **The unravelled** (914): the wraps gone from the left of its head (dried scalp, in the paint), the brow's
     winding left round the right and the back with its end loose, a hole in the chest with three ribs and its heart
     alight behind them, an arm and a shin to the bone, torn ends hanging.
  4. **The scarab nest** (848): its skull open with a scarab in the hollow, its belly open with one in it and one
     out onto the chest, one on each arm and a thigh; a winding across the chest.
  5. **The queen** (856): a tall blue crown tipped back with a gold band and a stone, a collar, a blue sash round
     her hip with a brooch and its end hanging, bangles, an armlet, a pleated skirt to gold hems.
- **What the first renders changed** (my own, before round 1 was shown): the windings in the paint at a pixel down
  every two across read as bricks (now one every four); linen two tones too dark read as sacking; a low wide crown
  read as an officer's cap (taller, flared, tipped back 12 degrees, its band high); bare skull painted in bone could
  not be told from linen (dried scalp instead).
- **The lean pass** ("this is the most optimized it can be?", after round 2). The camera survey found nothing drawn
  that goes unseen, and the answer was still no: the buried-face report and the by-piece counts showed triangles
  drawn for slivers. Five cuts, none of which changes a pixel of what is seen:
  - **The brow's top is over the head's next ring** (`BROW` 3.3 to 3.5): a band round the head left 0.15 of the
    crown's first step showing over it, and that step's 32 triangles were drawn for the strip (22 on the unravelled,
    10 on the queen).
  - **A scarab's shell slopes from its foot** (no wall under the slopes: 12 triangles each for 0.45 of a pixel).
  - **A set stone's facets begin inside its setting** (8 triangles each of wall 0.1 tall).
  - **The beard is a plain block** (16 triangles of bevel 0.2 across).
  - **A collar's ends are square** (`ends_square`: its end bevels are inside the sleeves; 20 and 24).
  The five went 988, 890, 936, 906, 906 to **948, 838, 914, 848, 856**. What is left and was weighed: a limb band's
  four corner cuts (8 each: they follow the limb's own bevels and show), a band's top and foot ledges (drawn whole:
  open to the air), the crown band's two caps (28: the same), the head's 16 sides (the roundness asked for).
- **In the clips** (`cross`): everything over 0.1 studs is in the Spawn's nod (the strap 0.17 to 0.19 into the
  wraps, the pharaoh's headcloth 0.27 into his collar); in the Walk nothing is over 0.09.
- **Checked, after the lean pass, all five**: the build's checks (through each other, flicker, corners in a line, folded faces,
  faces lying on each other, joins, too deep, shape in poses, the floor in every key: the Walk's lowest point -0.095
  studs, the budget); each FBX read back (the built triangles, `Root` and six bones, 0 corners not on exactly one
  bone); 8.0 pixels a stud each; the colour map only, no glow map; the camera survey (nothing drawn goes unseen on any of the five; what it lists as
  strips is ledges open to the air, which stay); seen offline (`preview/designs.png`, `parts.png`) and in Blockbench
  from over and under (`preview/blockbench.png`; tabs `Mummy`, `Mummy2` .. `Mummy5`). A second colourway, `Curse`
  (grey wraps, violet fire), is in `LOOKS` and was not rendered. Not uploaded, not in the game: no enemy data names
  it.

## 94. The mummies' other types, told from the basic by outline and colour: a coffin's lid held out as a shield on a bone of its own, a jackal's mask over a roll of linen, a robe under a cut stone with a staff of crystals in a bound hand (the Sarcophagus Guard, the Embalmer, the Cursed Priest): in Blockbench, round 2, uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/`, in the mummy's own generator: asked for as "all the other types of the mummies models
(without their variants, just one per type) ... the most satisfying and juicier it can be". PlanEnemies.md section 4 is
what each does. They are three more entries of `DESIGNS`, named by a word (`guard`, `embalmer`, `priest`), each with
parts of its own in `TORSOS`, `ARMS`, `LEGS`, branches of `head`, and what it holds in `EXTRAS`; the five looks of the
basic build byte for byte as they did (compared before and after, both rounds). `round1_types/` is the first showing.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=guard|embalmer|priest python3 mummy.py [preview [names]] [buried]   # MummyGuard.bbmodel, tex/MummyGuard_color.png, rigGuard.json
python3 type_sheet.py                                                 # the three built: preview/types.png (a row a type; the `type` view)
MUMMY_DESIGN=guard python3 unseen.py faces                            # the camera survey (25 minutes for the three at once)
MUMMY_DESIGN=guard blender -b --factory-startup --python export.py    # fbx/MummyGuard.fbx, read back
```

### What a type of a family is built from (read with sections 92 and 93, whose methods come first)

1. **Two of outline, colour and motion, and the model owes the first two** (PlanEnemies.md section 1). Each type has
   one big thing no basic has, seen from a match's camera at 30 studs (`preview/match_<type>.png` beside
   `match.png`), and one colour that leads: the Guard a slab of gold as big as itself, the Embalmer a black head with
   two ears and a pale roll across its back, the Priest a blue robe under a stone alight with a staff taller than it.
2. **A thing a type HOLDS is held in its hands, out from the body, on a bone of its own** (the user's, round 2: the
   Guard "should have the lid be the size of its body and he should be grabbing it with its hands ... like the
   shielded zombie of BeACastleLord, probably the shield needs its own bone"; the Priest's staff "should also be
   outside of the body, like the shield of the guard"). Round 1 had the lid lashed flat on the chest, no wider than
   the gap between the arms, and the staff lying along the arm: both were things stuck ON the body. So:
   - **the type is BUILT holding** (`HOLDS`: its arms turned to the thing in the rest pose itself, as BeACastleLord's
     Shield zombie is modelled), since the user judges the rest pose in Blockbench;
   - **the thing has a bone** (`Shield` under `Torso`, its pivot between the two hands' ends; `Staff` under
     `ArmRight`, its pivot at the grip, so left alone it goes with the hand and a cast can turn it in the hand);
   - **the hand's end is square on the thing** (the Guard's arms are 78 degrees ahead and its lid leans back the 12
     left, so each hand's end lies flat on the lid's back; the Priest's arm is level and its staff upright);
   - **the hold is a piece** (R6 has no fingers): a linen grip over each of the Guard's hands' ends and into the lid's
     back, a loop of the Priest's binding round the staff. Soft pieces, on the THING's bone, so a hand is in them and
     nothing hard is in another bone's piece.
   - **Such a type does not run the shared MonsterR6 clips**: they are written for arms that hang, and the Walk's
     lean puts a lid's or a staff's foot through the floor. It needs clips of its own, authored as BeACastleLord's
     are (its Animations.md 14: author the held thing, solve the arms onto its grips). The build says so and skips
     the shared clips' floor check for it (`HOLD`).
3. **The body stays R6 at R6's size, and so does the type's size**: a type drawn bigger by a scale would be painted
   coarser than 8 pixels a stud (section 90). The Guard's weight is its lid and its gold, not a bigger body.
4. **What a type only wears rides an R6 bone and keeps the shared clips** (the Embalmer). Measure the clips before
   placing it (`clips.json`: in the Walk the torso leans 20 to 26 degrees, each arm swings 52 ahead and 29 back, each
   leg 45 ahead and 35 back): the roll is across the back between the arms' swing, the jar on the chest over the
   legs' swing.
5. **A carried thing is visibly held** (the fittings' rule): the roll by the strap that crosses the chest and goes
   round the roll's middle, the jar ON the strap where it crosses the chest.
6. **A type keeps the family's face**: the zombies' eyes in the dark slot, the mouth strapped. The jackal's eyes burn
   in the black of its mask, and its muzzle has a winding round it. The Guard's eyes look over its lid's head.
7. **Two of a thing are a pair, mirrored** (the user's, round 2): the jackal's ears had their gold on the same side of
   each (painted by the picture's middle column; now by each ear's own middle, counted out from the head's), and the
   stole's two ends had the same point and the same blue edge (`tail(..., flip=True)` and the painter by `tag`).
8. **A stone that is part of a thing is that thing's piece** ("its lid stone should not be a separate object"), and
   it stands clear of every other carving on the face (it was in the foot board).
9. **A face a user can see from over it is not left out** ("the apron doesn't have a face on top"): the Embalmer's
   apron keeps its top and begins a little IN the hem, since a strip of it is open in front of the wraps. (The
   pharaoh's apron in section 93 has the same top left out; it was not asked about and is unchanged.)
10. **A thing alight is built as the family's and the zombies' are** ("its staff crystal and disc should look better,
    you can see other models with those things like the zombie"): the staff's head is three of the zombie's
    crystals (`crystal`, ported from zombie.py with its painter: a tone a facet, deeper at the foot, white at the
    point), the disc a round stone cut in eight facets from its girdle to a table each side, painted a tone a facet.
    Round 1's were a bare `gem` on a post and a flat twelve-sided plate in one tone.

### The three

- **The Sarcophagus Guard** (`MummyGuard`, 930 triangles, 22 meshes, 8 bones): the first design's head (`wraps`,
  `gag`), plain whole wraps (its back is its answer: flank it). `Lid`, on `Shield`: a coffin's lid in a man's shape,
  35 wide at its shoulders and 20 at its foot, 34.2 tall (from 0.4 studs off the floor to under the eyes), 2.8 thick,
  the dead king's head its top (his face a block on it), a foot board, and a stone set in its breast, all one piece;
  `Lid Grips`: a linen grip a hand on its back. A gold plate over each shoulder, a bracer on each forearm that runs on into the grip, a greave
  round each shin.
- **The Embalmer** (`MummyEmbalmer`, 930 triangles, 20 meshes, the 7 bones): the head is a jackal's mask in `onyx` (a
  new ramp), the brow a gold band, `Ears` two blocks narrowed to a blunt top and leant out (a mask's ears, never a
  spike), `Snout` a block out of the face narrower and lower toward its nose with a winding round it, `Headcloth`
  the pharaoh's lappets with the brow as its band. `Strap`: a leather winding from the right shoulder to the left
  hip (`skin`'s ramp) and a ring of it round the roll; `Linen Roll`: a twelve-sided roll across the back (`hoop`),
  its loose end its rearmost flat carried on down from that flat's lower edge; `Canopic Jar`: six sides, alabaster
  under a black lid, on the strap at the chest (raised a pixel and a half in round 2). Sleeves torn off over the
  elbows, the right hand wound in fresh linen whose end trails (the strip it wraps the fallen in), a wide winding on
  the left forearm; a white kilt with a black apron and a gold belt.
- **The Cursed Priest** (`MummyPriest`, 980 triangles, 23 meshes, 8 bones): the wraps' block as a blue robe (`Robe`,
  `lapis`; the sleeves follow it through `GARMENTS`), the queen's collar with its two ends down the front as a stole
  (`tail`s of `Collar`), `Pectoral` between them, the robe to the ankles with gold hems, a gold cuff at each wrist.
  `Diadem`: the brow carried on round the head in gold, a cradle on the crown and two blunt prongs; `Curse Disc`:
  the cut stone in the prongs. Its right arm is level and its hand is `Staff Binding`, a mitten of linen from the
  hand's end up into the cuff (with flesh under it 38 triangles were drawn for two strips). `Staff`, on its bone: an
  ebony post from 0.05 studs off the floor to over the head, a gold head, three crystals; the binding's loop round
  it.
- **In the paint** (Textures.md section 4): the lid's front is a broad collar of blue rows under the head, then rows
  of blue dashes each side of a plain column; its face two long blue eyes and a mouth; the roll's turns are a row in
  three and rings on its ends; the staff has a gold ring every sixth pixel.
- **The lean pass** ("this is the most optimized it can be?", after round 2; section 93's three lists). The
  buried list found the Guard's forearms: each one's flesh ran to the hand's end under the bracer, and its end and
  that end's four cuts (18 triangles an arm, with what the bracer's shorter wall saved) were drawn for half a pixel
  of hand between the bracer and the grip. The flesh is now only what shows between the bracer and the sleeve, and
  the bracer runs on into the grip: 974 to **930**, and the half pixel of hand is gold. A script for the third list
  (every drawn face under half a pixel wide: `MUMMY_DESIGN=guard python3 thin.py`, new) finds
  2, 10 and 20 triangles, all a `tail`'s 0.45 edges (the stole's two ends, the hand's strip) and the brow's two
  ends, as on the basics (12 on the first): a loose end is its source's thickness by the user's own rule, and its
  edges are open to the air. Weighed and kept: the jackal's crown under its ears (12 triangles seen as slivers:
  taking them out opens the head), the strap's ring round the roll (its two ends are 20 triangles for a ledge 0.4
  wide, open to the air). What would save more changes the look and is the user's call: the roll and its ring at 8
  sides for 12 (24), the Embalmer's bound hand as a mitten like the Priest's (about 10).
- **Checked, all three**: every build check reads none (through each other, flicker, corners in a line, off its
  flat, feet in their seat, folded faces, faces lying on each other, joins, too deep, shape in poses), under the
  budget; the Embalmer's floor in every key of the shared clips (the Walk's lowest point -0.095 studs); each FBX read
  back (the built triangles, `Root` and the bones above, 0 corners not on exactly one bone); 8.0 pixels a stud each
  (maps 96 x 112, 64 x 192, 64 x 144), the colour map only; the camera survey on each final shape (nothing drawn goes unseen on any; what it lists as strips, 10 to 22 triangles a body, is a hem's or a
  band's ledge open to the air, which stays); seen offline (`preview/types.png`,
  `match_<type>.png`) and in Blockbench from over, under and the side (`preview/blockbench_<type>.png`; tabs
  `MummyGuard`, `MummyEmbalmer`, `MummyPriest`). **The Guard and the Priest in motion: their clips came on 2026-12-14** (Animations.md 55; the Guard's lid is
  kept off its legs in them, its rest pose leaving 0.3 studs between the lid's foot and the shins). Not uploaded, not in the game: no enemy data names them, each one's behaviour is new server code
  (PlanEnemies.md), and the client's enemy rig takes seven bones today (an eighth is a change to it).

## 95. A type of the tomb that is not a mummy: a statue cast in one skin, ears and a tail for its outline, gold kept few (the mummies' Fast, a bronze tomb cat): in Blockbench, round 3 and its lean pass, uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/`, one more entry of `DESIGNS` (`cat`: `MummyCat.bbmodel`, `tex/MummyCat_color.png`,
`rigCat.json`, `fbx/MummyCat.fbx`), asked for as "the fast mummy model ... the most satisfying and juicier it can be"
from PlanEnemies.md section 4 ("small, a cat's head with tall ears sculpted on the round head, dark bronze gone green at
its edges, one gold earring"). It replaces the plan's first Fast, a lean mummy in whiter linen (`fast`, still in the
file: `MummyFast.bbmodel`), which was one more mummy in a crowd of mummies. Sections 92 to 94's methods come first.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=cat python3 mummy.py [preview small match clips] [cross] [buried]   # `small`: the views framed for the small body
MUMMY_DESIGN=cat python3 unseen.py faces      # the camera survey (its cameras move to the small body: about 12 minutes)
MUMMY_DESIGN=cat python3 thin.py
MUMMY_DESIGN=cat blender -b --factory-startup --python export.py
```

- **The size is the Fast's own build** (`FAST`, now `fast` and `cat`): three quarters of R6, where every R6 size is a
  whole number of pixels (12, 6, 3) and the head is twelve sides of two pixels. PlanEnemies.md's table says "about
  0.85x": 0.875 would be 14, 7 and 3.5, a half pixel on every limb's depth. The user's to settle; the body is one
  constant.
- **A statue is one skin**: `Body`, the arms and the legs are each the R6 part half a pixel proud (`CAT`), with no hem,
  no waist and no flesh under them, so the legs' fronts run on from the body's. `("Body", "Leg L")` is in `FLUSH`.
- **Its outline is two things no mummy has**, both fixed pieces on an R6 bone: `Ears` (each a slab wide at its foot and
  narrowed to a blunt top, leant out 10 degrees; the right one's tip broken off askew) and `Tail` (a square bar along
  seven points, `CAT_TAIL`, each ring square to the way it runs; 50 triangles). At 30 studs beside a mummy and the Embalmer
  (`preview/match_cat.png` against `match.png`, `match_embalmer.png`) it is the small dark one with ears and a tail.
- **A tail leaves the back where the players' worn tails do** (the user's, round 1: "The tail is too up, look at where
  is placed on the r6 character of the player the tails like the minotaur tail or the gargoyle tail"). Round 1's left
  the small of the back a third of the way up the torso and rose. The Bull Tail's mount and the Stone Tail's root
  (`Equipment/blocky/make_tail.py`, `make_gargoyle_tail.py`) are 1.9 and 2.4 pixels over the torso's foot on the big
  body: 1.8 on this one. From there it falls behind the legs, clear of their swing back, and only its end sweeps out
  and curls up; in the Walk's lean it streams out behind the runner (`preview/clips_cat.png`). **Before placing a
  part a player's cosmetic already has (a tail, horns, wings), read where the cosmetic's generator puts it.**
- **A piece that stands on the round head has its foot WHOLLY inside the head** (the user's, round 1: "The Ears are not
  connected to the 'Head' or atleast going through the head, because there are gaps between the head and the ears, you
  can check the MummyEmbalmer snout and ears"). The ears' feet were up in the crown (2.7 over the head's middle) and
  3.6 wide where the crown is narrower, with the foot face left out by hand (`drop`): the outer end of each hung over
  the head's side, open underneath. The foot is now on the wall's top (1.9 up, 1.9 off the middle, 3.2 wide), where
  the head is wider than it all round, and nothing is dropped by hand: the build leaves out what is inside. **Never
  `drop` a foot face unless every corner of it is inside its seat; the offline renders draw both sides and hide it.**
- **The family's face, in bronze**: the brow, then `Muzzle` (the cheeks, a plate on the head's front as the mummies'
  upper winding is, and a short muzzle out of them, two pixels wide at its end: one piece). The eyes are the family's,
  in the dark of the slot between the two.
- **The earring is a clip over the left ear's outer edge, half way up it** (the user's, round 2, with a picture of
  one: "I think the thing on its ear would be better like this"). `EAR_RING`: a block a pixel tall that reaches 1.2
  in over the ear from its edge and stands 0.35 proud of its front, its back and its edge, the edge's own slope
  carried out. Before it: a disc hung from the edge (a tag), then a band ALL round the ear (a square frame on it; high
  on the ear, a hat). **A small ornament on a thin part clips over ONE edge of it; "all round" is for a limb's band.**
- **A hung stone's setting begins ON the point it hangs from** (the user's, round 2: "Pectoral is too up and overlaps
  with Collar"): the lozenge's top corner is the collar's point, its middle (half the stone + its rim) x the square
  root of 2 under it, worked out from `CAT_COLLAR_HEM`. A setting is wider than its stone by its rim, and turned 45
  degrees its corner reaches 1.41 times as far: placing it by the stone's size put 1.2 pixels of it in the collar.
  (The pharaoh's pectoral in section 93 is placed the same old way and was not asked about.)
- **Its gold is three things**: `Collar` (the torso's block proud all round, to a point over the breastbone, section
  93's), `Pectoral` (a `gem` under the point), a `Bracelet` round each wrist. Anklets too made it a gold thing at a
  match's distance and were taken out.
- **Tried and taken out**: a scarab on the crown between the ears (the knob of a pot's lid); the muzzle 1.9 long with a
  gold nose over a dark mouth (a beak: 1.5 long, its nose its end's dark top row); the ears at the head's sides
  (horns).
- **The lean pass** ("Check this is the most optimized it can be", round 2; section 93's three lists). The survey:
  nothing drawn goes unseen. The by-piece line found the tail: one of its eight points stood a quarter of a pixel
  off the line between its neighbours, 8 triangles for nothing (626 to **618**). `thin.py`: 2 triangles, the stone's
  table (every mummy's `gem`). The buried list, weighed and kept, each because it is between two bones or open in a
  pose: the chin's 24 triangles in the body's top (out in a nod), the body's foot and the legs' tops (6 each, out as
  a leg swings), the limbs' and the bracelets' inner walls, the collar's ends in the sleeves, 2 under the muzzle (a
  strip a fifth of a pixel tall is open under it when the head tips back), 8 of the crown under the ears (each still
  shows a sliver). What would save more changes the look and is the user's call: the head at 10 sides for 12 (about
  24), the bracelets without their four corner cuts (16), the limbs' ends square (16).
- **Checked, round 3**: every build check reads none; 618 triangles, 15 meshes, the 7 bones, so it runs the shared clips (the
  Walk's lowest point -0.080 studs); in the clips the muzzle is in another bone's piece in the Spawn's nod (0.22
  studs into the collar, as the mummies' strap) and the tail grazes the right leg at one key of the Walk (0.05 studs); `thin.py` 2 triangles (the stone's setting, as on every mummy); the
  FBX read back (618 triangles, `Root` and six bones, 0 corners not on exactly one bone); 8.0 pixels a stud, a 64 x 80
  colour map, no glow map; the camera survey (nothing drawn goes unseen; its one strip is the collar's foot, 4
  triangles of ledge open to the air, as the pharaoh's); seen offline (`preview/small_cat.png`, `match_cat.png`) and in
  Blockbench from over, under, behind and the side with a one-sided renderer (`preview/blockbench_cat.png`; tab
  `MummyCat`). The other designs build byte for byte as before (`Mummy`, `MummyEmbalmer`, `MummyFast` compared). Not
  uploaded, not in the game: no enemy data names it.

## 96. The mummies' AoE, a crocodile brute built at one and a quarter of R6: a bound snout of two jaws, forearms that swell to gold bands over fists, scutes and a tail (the mummies' AoE): in Blockbench, round 3 and its lean pass, uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/`: asked for as "the aoe mummy model ... the most satisfying and juicier it can be", from
PlanEnemies.md section 4 (a crocodile brute: the jaw pieces carried forward into a long snout, teeth in low relief and
paint, dark river-green scales with a cream belly, gold bands on its huge forearms, a linen kilt; the AoE's tell in
every family: huge forearms and fists, shoulders up, hunched, bigger than a Basic and smaller than a heavy). Sections
92 to 94 are the method; this is what a base type of another SIZE and another animal added.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=croc python3 mummy.py [preview [names]] [cross] [buried]   # MummyCroc.bbmodel, tex/MummyCroc_color.png, rigCroc.json
python3 croc_sheet.py                                                  # preview/croc_sheet.png: six sides, the head close, keys of the clips
MUMMY_DESIGN=croc python3 unseen.py faces                              # the camera survey (8 minutes)
MUMMY_DESIGN=croc blender -b --factory-startup --python export.py      # fbx/MummyCroc.fbx, read back
```

- **Its parts and painters are a file of their own** (`croc.py`, put into mummy.py's tables by `croc.install(globals())`
  at mummy.py's end when it is the design built). mummy.py holds only its `DESIGNS` line and its sizes (`BRUTE`).
  Another session was building the Fast in mummy.py at the same minute: **a type added while somebody else is in the
  generator goes in a module of its own**, and mummy.py is touched by a few one-line edits, never read whole and
  written back (a script of mine that did so failed on a line the other session had just changed, and wrote nothing).
  Its kinds are named `Croc...` so they never meet another type's (`Muzzle`, `Tail` were the cat's the same hour).
- **One and a quarter of R6, built so** (`BRUTE`; PlanEnemies.md section 1: a bigger body is built at its size, never
  scaled): 1.25 keeps every R6 size whole pixels (16, 8, 4 are 20, 10, 5) and sits between a Basic and a heavy's 1.5.
  The head is TWENTY sides of two pixels (12.6 across), its wall six rows; the pivots are R6's times 1.25, so the
  shared clips run it (rotations only). 5.7 x 6.3 x 4.0 studs. **`CollisionSize` and reach in its data grow with it.**
- **Hunched without a bone**: the head is set half a pixel low and a pixel ahead (`HEAD_AT`), and the upper arms stand
  two pixels over the torso's top (`SHOULDER`), so the head sits between the shoulders.
- **The head's chin is ONE step down into the torso** (its `HEAD_ROWS`): R6's two-step chin was 40 triangles wholly
  inside the torso and collar at rest (the buried list). One step to the same depth keeps its foot cap inside in
  every pose (a shallower one, tried first, was drawn: 18 triangles).
- **The snout is two jaws, and the teeth are the overbite** (`head_croc`): the upper jaw tapers from 4 pixels each way
  at the head's wall to 2.8 at its end, 10.5 long, its top sloping down to a raised nose pad; the lower jaw, cream,
  is half a pixel in from it all round and 0.8 short, so the upper's last row stands over it. That row is the teeth
  in the paint (an ivory pixel, then the hide two tones down: ivory against black read as piano keys). The upper
  jaw keeps its underside (dropped at first, it showed a hollow from under). A linen winding round it binds it shut,
  the family's rule. Snout, nose and winding are one piece. **A pad on an end is set back from the end**: flush, its
  front and the jaw's were one plane (the flicker check).
- **A crocodile's eyes stand up out of its skull**: a blunt knob on the brow over each eye, its front sloped back
  (16 triangles each). Without them the head read as a turtle's or a helmet; they are what makes it a crocodile from a
  match's camera, which looks down on it. The brow is on seven flats of the twenty.
- **The arm is one piece of three blocks end to end, and its gold band is a block between two of them** (`arms_fists`):
  the upper arm; the forearm, half a pixel proud at the elbow and 2.2 at the wrist (three leaning planes and their
  four corner cuts, never steps of boxes); the band, 2.65 proud; the fist, 2.0 proud with its foot's edges cut a
  whole pixel, hanging to the knee (five pixels lower than R6's hand would at this size). Each ends ON the next, the
  touching ends left out; none is proud toward the body's middle. `("Arm L", "Bracer L")` is in `FLUSH`.
- **A loose end must end before what swells under it**: the arm band's end first hung past the elbow, where the
  forearm stands out past the band's own layer, so its point was inside the forearm (found reading the survey's list,
  not by a check). The band is higher and its end stops over the elbow.
- **Scutes are keeled plates that run out to nothing at their top** (`SCUTES`: two each side of the spine, 1.3 proud at
  the foot): with 0.35 left at the top each drew a ledge under half a pixel (8 triangles for nothing).
- **The tail rides the torso's bone and leaves where a player's tail does** (`TAIL_AT`, `TAIL_TURN`: three rings, 38
  degrees under level). Round 1 had it leave the back over the belt, at 28.6 of the torso's 20 to 40 ("The tail is too
  up, look at where is placed on the r6 character of the player the tails like the minotaur tail or the gargoyle
  tail"). Theirs: `Equipment/blocky/make_tail.py`'s mount is 16.1 to 19.7 of R6's 16 to 32, `make_gargoyle_tail.py`'s
  root 18.4: just over the waist, already falling. Here that is 23: it comes out through the belt's back with its
  underside on the legs' top. **Before placing a tail, a horn, a wing on an R6 enemy, read where the player's is.** Its
  open surface is in no leg in any key of the Walk (measured on the points outside the body: the root inside the
  torso meets the swung leg's top there, unseen). PlanEnemies.md does not ask for a tail; nobody objected to it.
- **In the paint**: `croc` (a dark green going blue in its shade; the first, a tone lighter, read as emerald) and `sand`
  (the belly, the lower jaw), both only in this design's ramps so every other design's map is what it was. Scales are
  rows three tall, every other shifted two across, one pixel a tone down and one a tone up a scale; the belly's plates
  a row in three; the kilt pleated; the belt and bands the family's gold with a blue row.
- **Round 2 (the user's, on the first showing)**:
  - **A band on the torso is not proud at its sides when the arms are bare**: "The 'Collar' has too much thickness on
    all sides compared to something like 'Bracer' or 'Waist' ... it goes through the arms a little". It was the
    mummies' collar (1.25 proud all round, section 93's rule for a body in wraps, whose sleeves are as proud). Here
    it is 0.7 proud front and back (`COLLAR`) and its ends are a tenth INSIDE the hide's sides (in their plane they
    flickered), so it stands flush on the arms as the torso does. The belt is the same: proud all round, its two
    sides were wholly inside the fists at rest (the buried list had said so). `("Arm L", "Hide")` is in `FLUSH`.
  - **A piece on the round head has its whole back INSIDE the head**: "The 'Snout' and 'Brow' is not connected to
    the 'Head' ... there are gaps between the head and the snout / brow, you can check the MummyEmbalmer snout and
    ears". The snout began 0.6 inside the wall's MIDDLE flat, as the jackal's does; the jackal's is 1.9 each way and
    this one 4, and a round wall is 1.4 further back at 4 off its middle, so its back corners hung in the air. It
    now begins 3 pixels inside. The eye knobs were wider and taller than the crown behind them (their outer back
    corners out past it): now 1.6 to 4.2 across, 5.3 high, their backs at 2 from the head's middle. The joins check
    passed both times (it asks for one point deep enough): **for anything on the round head, print each back
    corner's depth in the head** (all four under 0).
- **Round 3**: "Waist should be adapted to the Tail. Check this is the most optimized it can be."
  - **A band a thing comes out through is made FOR that thing**: the belt was a plain box with the tail out through
    its back as if through a wall. At its back it now becomes a gold cuff round the tail's root (`TAIL_CUFF`: the
    tail's own rings 0.45 proud, from 3 inside the body to 2.9 along the tail, the belt's blue row round it), one
    piece with the belt (`Waist`). The tail went up half a pixel so the cuff's underside is on the legs' top. The
    cuff's inner end is wholly inside the body: begun 1.5 in, its top corner was out past the hide's back.
  - **The lean pass** (section 93's three lists, on this shape), 962 with the cuff to **935**:
    - the hide begins ON the belt's top (the belt IS the body at the waist, its ends the hide's sides carried down):
      inside the belt its foot was drawn for a tenth of a pixel each side (6, and the belt's four corner cuts 8);
    - no cut along the hide's top at each shoulder, where the collar is over it (the buried list: 8);
    - the forearm grows out of the arm from nothing at the elbow (`SWELL`): its half-pixel ledge there was 6 an arm,
      seen as a strip (12). Its faces then lean past what `way` calls a wall, so its scales have a painter of their
      own (`paint_forearm`): they had gone plain;
    - the loose end's back, a twentieth of a pixel off the bare arm: the only face no camera of the survey saw (3).
    - **Tried and put back**: the brow run in under the head's skin at its top saved its top's 8 and uncovered 14 of
      the crown's. **Count the whole body after a cut, not the piece.**
    - **Weighed and kept**: the crown's two faces under each eye knob (4, seen 2 to 3%: a ring's faces go together);
      the bands', the belt's and the collar's ledges and a hem's underside (open to the air); `thin.py`'s 12 (a
      loose end's edges, the brow's two ends, a stone's table). What would save more changes the look and is the
      user's call: the belt's stone (about 20), the linen band and its end (39), the scutes (32), the head at 16
      sides for 20 (about 50, and its pixels would no longer be two a side).
- **935 triangles** of 1,000, 19 meshes, the 7 bones, a 96 x 144 map. By piece: head 244, brow and knobs 62, snout 44;
  hide 16, belt, cuff and stone 48, collar 20, belly 6, scutes 32, tail 38, apron 14; each arm 92, each band 28, the
  linen band 39; each kilt leg 28, each shin 38. (Round 1's count by piece, for the record: each arm 98, each band 28, the
  linen band 38; each kilt leg 28, each shin 38.)
- **Checked**: every build check reads none (through each other, flicker, corners in a line, folded faces, faces lying
  on each other, joins, too deep, shape in poses); the floor in every key of the shared clips (the Walk's lowest
  point -0.112 studs, after the shins' foot edges were cut 1.1: at R6's cut the bigger foot was -0.123); `cross`:
  everything is in the Spawn (the right arm 0.10 into a brow knob as it climbs out, the arms 0.05 into the scutes);
  the FBX read back (935 triangles, `Root` and six bones, 0 corners not on exactly one bone); 8.0 pixels a stud; the
  colour map only; the buried list (what is left is between two bones); `thin.py` (12 triangles: the loose end's
  edges, a brow's two ends, a stone's rim); the camera survey on round 3's shape, before the last cut (3 triangles never seen, since cut; 58 seen as strips);
  seen offline (`preview/croc_sheet.png`, `match_croc.png`) and in Blockbench from over, under and behind
  (`preview/blockbench_croc.png`, round 2's; tab `MummyCroc`). **Not done: the survey again after the last cut (the loose end's back); beside the
  zombies for its green (PlanEnemies.md section 6); a Slam clip on it** (the shared Attack was looked at, the game's
  Slam was not). Not uploaded, not in the game.

## 97. The mummies' Exploding, a red clay tomb statue whose charge is a crack: a real split in its chest with the fire in it, the headcloth sculpted with its lappets, two chips off it (the mummies' Exploding, a ushabti): in Blockbench, round 3 and its lean pass, uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/`: asked for as "the exploding mummy model ... the most satisfying and juicier it can be",
from PlanEnemies.md section 4 (smooth fired terracotta with no windings; the striped headcloth sculpted over the round
head, its two lappets falling onto the chest as the same mesh; the clay cracked with fire showing through in bright
orange-yellow paint, widest in one big crack on the chest, which is its charge; a gold collar and gold wrist bands;
nothing on its back). Sections 92 to 96 are the method.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=ushabti python3 mummy.py [preview type design match clips] [cross] [buried]   # MummyUshabti.bbmodel, tex/MummyUshabti_color.png, rigUshabti.json
MUMMY_DESIGN=ushabti python3 unseen.py faces     # the camera survey (about 12 minutes)
MUMMY_DESIGN=ushabti python3 thin.py
MUMMY_DESIGN=ushabti blender -b --factory-startup --python export.py   # fbx/MummyUshabti.fbx, read back
```

- **A module of its own** (`ushabti.py`, section 96's way: the Stone Colossus was being built in the generator the same
  hour). mummy.py holds its `DESIGNS` line and its `install` hook; **its ramps are set in `install` too** (`terra`, and
  this design's own `fire` and `pit`), which works for a type at R6's size: only a type of another SIZE needs lines
  in mummy.py's sizes. Its kinds are named `Ush...`.
- **Red is its material, and its fire is orange-yellow, never the family's turquoise**: `terra` is a red that goes plum
  in its shade (never orange, so the fire stands off it), and `fire` is replaced for this design alone, so the
  family's eyes (the same letters in the same slot) and every crack burn in the one colour. With no glow map the
  fire is tones 0 to 3 of that ramp against clay two tones down at the crack's lip.
- **The crack is shape, the hairlines are paint** (`CRACK`, `torso_clay`): the body is one slab behind (its front is
  the crack's floor, 3 pixels in) and, in front of it, a piece over the crack, one under it, a pillar each side of
  its widest, and between a pillar and the crack a piece a band, each cut by the crack's own edge (`edge`). The
  edges are four bands of a zigzag (a bolt, 5 pixels at its widest), from a point under the collar to a point over
  the hips. Every piece is `Body`, so the front is one picture. Its sides go scorched clay, deep orange, orange as
  they go in; the floor is yellow down the crack's middle; the clay a pixel round it is hot. Hairlines run on from
  its corners over the front, one down the back, one down an arm and up from the chipped toe (`vein`: a pixel wide,
  yellow where they leave the crack and dying to two tones down).
- **A cut stone in the crack read as a pendant** (the first build had the mummies' `gem` on the floor: a gold lozenge
  on the chest at any distance). The fire is the floor itself.
- **The first build's bands ran out to the body's sides**, and each side wall and its cut corner were drawn a band at
  a time: the pillars took the body from 98 triangles to 74.
- **The headcloth is one piece** (`Headcloth`): the brow as its band, the pharaoh's cap and cloth round the head
  (`WING`), and a lappet each side: a block lying forward from the wing's foot over the collarbone and one falling
  from it down the chest (`LAPPET`), three pixels wide. They are the HEAD's: a twentieth of a pixel over the collar's
  top and in front of its face, so in the Walk (the head tips back 18 degrees) they swing clear, and only the Spawn's
  nod puts them in the chest (0.31 studs, with the face's 0.19: the pharaoh's headcloth is 0.27 there). At 27 they
  read as two fists under the chin; they end at 25.
- **The face is carved, not strapped** (a statue has no mouth to strap): the cheeks and a shut chin are one piece
  (`Face`), painted a tone or two up from the cloth so the face is not one more stripe; the mouth is a line.
- **It is already breaking**: the left shoulder's outer front corner and the right foot's outer front toe are each cut
  off by one plane (`chip`), the break raw clay round fire. From a match's camera the shoulder's is the second thing
  seen after the crack.
- **Its gold is two things**: a collar all round (the torso's block proud, a straight foot; the crack comes out from
  under it) and a band round each wrist. A column of carved signs down each leg's front (`GLYPHS`, in a frame) is the
  statue's spell, two tones down, not alight.
- **Tried and taken out**: stripes over the cap's flat top (a round thing's top is cut into fans, and the stripes came
  out broken); the cut stone above.
- **Round 2 (the user's, on the first showing: "Good, but")**:
  - **A piece that goes into another RISES into it, never ends as a slab in the open**: "the 'Headcloth' straps that go
    into the torso cut out in a snap when they go into the neck". The block over the collarbone was a flat slab a
    pixel thick that ended under the wing's foot, where the head's chin is narrower than its wall: its back end stood
    in the air. Each lappet now bends at the chest's top and is one slope from its front's top up and back to
    `LAPPET_IN`, where its back is inside the wing and the head; its stripes run on up the slope (`way` calls that
    face a top: the painter asks its normal). The face went from five of the head's flats to three, as a mummy's
    windings are: on five its ends were where the lappets come down (44 triangles to 36).
  - **A pair's paint is mirrored by counting from each one's INNER edge in the face's own pixels**: "the legs art
    should be different but mirrored ... in the left leg the art should be one pixel more to the left". The two
    frames were laid by cells of x; a leg is half a pixel proud on its outer side only, so its face's pixels are not
    on the mirror of the other's cells, and one frame stood a pixel off. `paint_limb` now counts columns from the
    inner edge (`k_in`), so the frames and the signs in them are each other's mirror.
- **Round 3**: "Still the straps of 'Headcloth' that are in the neck cut out ... also it doesn't blend correctly with the
  actual helmet." Round 2's slope ran from the chest back INTO the wing: it came out through the wing's outer face,
  and the block under it still showed below the wing's foot. **A thing that hangs from a shell is the shell's own END
  carried on, never a block pushed into the shell's face**: each lappet now begins at the wing's front end (the end
  face `band_round` leaves open at the face), between the wing's foot and `LAPPET_TOP` (under the eyes), at the
  wing's own reach and thickness there, and is one hull from that end forward to a block over the chest's front
  (`LAPPET_STEP` tall), then that block on down the chest. Its foot is a tenth under the wing's (in its plane the two
  flickered); the hull takes only the block's front edge (its back corners lie a hair inside the hull's lines, and
  a corner inside a face folds it). Nothing of it is under the wing's foot or outside the wing's face.
- **The lean pass** ("this is the most optimized it can be?", after round 3; section 93's three lists), 668 to **632**,
  neither cut changing what is seen (the head's close render before and after: the neck is in the chin's shadow):
  - **the chin is ONE step down into the body** (the crocodile's cut, `head_ush`'s `rows`): R6's second step was 32
    triangles wholly inside the body and the collar at rest. To the same depth, so its foot cap is still inside in
    every pose. The head's stretches are then `FACE, CROWN = 1, 2` here;
  - **each lappet's end in the wing is left out** (2 each): it begins a twentieth OVER the wing's foot, so every
    corner of that end is inside the wing (a tenth under it, as first built, a strip of it was open).
  - **Weighed and kept**: the cap's foot (14, seen 10%: the ledge over the brow and the wings, open to the air); the
    wrist bands' top and foot (6 each for a ring 0.45 wide, open to the air) and their inner walls (2 each: 0.45
    strips seen as an arm swings); the collar's foot (2); the body's sides and foot, the limbs' inner walls and tops,
    the arms' inner top cuts (between two bones); `thin.py`'s 2 (the brow's two ends). What would save more changes
    the look and is the user's call: the wrist bands without their four corner cuts (16), the limbs' ends square
    (16 on the arms, 16 on the legs), the head and cap at 12 sides for 16 (about 60, and its pixels would no longer
    be two a side), the two chips (about 8).
- **632 triangles** of 1,000, 11 meshes, the 7 bones, a 96 x 80 map. By piece: body 74, collar 20, head 42, headcloth
  188, face 36, left arm 64, right arm 60, each wrist band 28, left leg 44, right leg 48.
- **The lean pass** (section 93's three lists): the buried list is what is between two bones (the body's sides and
  foot, the limbs' inner walls and tops, the chin in the body's top) and ledges open to the air (the collar's foot,
  the cap's foot); `thin.py`: 2 triangles (the brow's two ends, as on every mummy). Weighed and kept: the back of
  each lappet's lying block (2 each, a strip seen under the wing).
- **Checked**: every build check reads none (through each other, flicker, corners in a line, folded faces, faces lying
  on each other, joins, too deep, shape in poses); the floor in every key of the shared clips (the Walk's lowest
  point -0.097 studs); `cross`: everything is in the Spawn (the lappets and the face in the chest as it nods, the
  arms by the headcloth as it climbs out); the FBX read back (632 triangles, `Root` and six bones, 0 corners not on
  exactly one bone); 8.0 pixels a stud; the colour map only; the camera survey on the lean pass's shape (nothing drawn goes
  unseen; 32 triangles seen as strips: the crack's floor, which is the fire, and ledges open to the air: the
  collar's foot, the cap's foot, the wrist bands' ends); seen offline (`preview/type_ushabti.png`,
  `design_ushabti.png`, `match_ushabti.png`, `clips_ushabti.png`) and in Blockbench with a one-sided renderer from
  over, under, behind, the side and close on the head and the crack (`preview/blockbench_ushabti.png`, round 3's lappets `blockbench_ushabti_round3.png`, round 2's legs `blockbench_ushabti_round2.png`, the lean pass's `blockbench_ushabti_lean.png`; tab
  `MummyUshabti`). **Not done: beside a crowd of mummies and beside the zombies' Exploding (red on red, if a map
  mixes the families); its burst into shards (an effect, not this model).** Not uploaded, not in the game: no enemy
  data names it.

## 98. The mummies' Falcon Diver: a hooked beak of two bills cut by the one line of its gape, a gold wing of four feathers behind each arm, each feather a blade in a frame of its own, their roots in a covert plate (the mummies' Falcon Diver): in Blockbench, round 2 and its lean pass, uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/falcon.py`: asked for as "the falcon diver mummy model ... the most satisfying and juicier
it can be", from PlanEnemies.md section 4 ("a falcon's head and beak on the round head, gold wing pieces fixed along
its arms (fixed pieces on the arm bones, no bones of their own)"). Sections 92 to 96 are the method; its parts and
painters are a module of their own put into mummy.py's tables by `falcon.install(globals())`, as the crocodile's are
(another session was building the Exploding statue in the same folder): mummy.py holds its `DESIGNS` line and the
three lines that install it.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=falcon python3 mummy.py [preview [names]] [cross] [buried]   # MummyFalcon.bbmodel, tex/MummyFalcon_color.png, rigFalcon.json
python3 falcon_sheet.py                                                  # preview/falcon_sheet.png: six sides, the head close, keys of the clips
MUMMY_DESIGN=falcon python3 unseen.py faces                              # the camera survey (11 minutes)
MUMMY_DESIGN=falcon blender -b --factory-startup --python export.py      # fbx/MummyFalcon.fbx, read back
```

- **R6 at R6's size on the six bones** (a unique, neither the Fast nor the AoE): it runs the shared clips. Its Dive is
  a clip still to author; the wings are rigid on the arms, so arms raised to the sides spread them.
- **Its tell is outline and colour**: a gold wing behind each arm and a tail of three feathers, and slate plumage
  under a darker hood where every mummy is linen (`slate`, `down`: two ramps only on this design). At 30 studs
  (`preview/match_falcon.png`) it is the grey one with gold wings.
- **A feather is a flat blade in a frame of its OWN** (`feather`, `framed`): its frame's -y runs down the feather, so
  its pixels run along it whatever way it is turned (the build's "pictures whose rows do not run level": none), and
  its end is `tail`'s torn point. A wing is four of them fanned from the upper arm (70, 50, 32 and 16 degrees from
  hanging, 8 to 17 long, 4 wide, a pixel thick), each 0.7 further across the wing than the next so no two faces share
  a plane (`WING`: the shortest outermost, as a bird's coverts lie over its flight feathers).
- **The wing's plane is turned OUT 65 degrees from straight back** (`WING_OUT`). At 35 the feathers were edge on from
  the front and from behind and read as sticks; three wide ones read as planks or a second pair of arms; four that
  overlap for most of their length and part only at their tips read as a wing.
- **Every feather's root is WHOLLY inside the arm, the band or the covert plate** (`COVERT`: a gold plate out of the
  upper arm's band in the wing's own plane, its lower outer corner cut away). Before it the two longest feathers had
  root corners in the air behind the arm (1.0 and 1.5 pixels out: measured by asking each root corner's depth in its
  seat, section 96's rule, since the joins check passes on one point deep enough). The plate is the wing's coverts
  and one piece with the band and the feathers (`Wing L`, `Wing R`).
- **The beak is two bills cut by ONE slanted line** (`GAPE`): the upper is over it, hooked (its front leans back as it
  goes down to a foot lower than the gape), the lower under it and 0.45 in from it all round. Shut: no mouth, as the
  family's rule has it, with no winding round it (it would hide a beak this short). Its back is a pixel inside the
  wall; with the cheeks (a white plate on five flats) it is one piece, `Beak`.
- **What is under a V is not one convex piece**: the breast's bib under the collar's pointed foot came out as a small
  lozenge (`torn(..., under=True)` of two lines that meet is what is under BOTH). It is a half each side of the
  middle, each under its own line, their walls on the middle left out.
- **The body is the crocodile's build** (section 96 round 2): proud front and back only, begun ON the belt's top, the
  belt and the collar not proud at their sides, so all three stand flush on the bare arms. A belt proud all round had
  its foot in the plane of the arms' ends (the flicker check).
- **The tail leaves the back just over the belt** (`TAIL_AT`, 20.9 of the torso's 16 to 32: the players' tails leave
  at 18.4, which is inside this belt), three feathers 35 degrees under level, over the legs' swing back.
- **Taken out after the first renders** (my own, before the showing): a gold bracer at each wrist and an anklet (with
  the wing bands the limbs were gold stripes and the feet gold boots; the hands and feet are a falcon's yellow in the
  paint instead); the falcon's dark stripe down from each eye (a row of teeth at this size); a nostril (a second
  eye); the collar's two enamel rows on a slanted foot (a chequerboard: now one band).
- **Round 2 (the user's, on the first showing): a piece that comes out of another comes out of its FACE, wholly
  inside that face's outline.**
  - "The 'Beak' goes on top of its own white part": the bill's top began at the cheeks' top and rose as it ran back
    inside the wall, so it stood over the white plate into the eyes' slot. The plate is now the wall's last two rows
    (-2.5 to -0.5) and the bill's top is 0.18 under the plate's top at its highest (`BEAK_TOP`, the box's own top).
  - "The wings don't feel that connected to the wing ring ... a little corner of the wing square is out, it should
    be inside so there are no hard edges": the covert plate ended a pixel inside the arm, and turned 65 degrees that
    end's back corner was 0.2 out of the band's back, a second small edge beside the wing. It now runs 3.2 in
    (`COVERT_IN`: all four corners of its inner end inside the arm, measured), stands a whole pixel inside the
    band's top and foot (0.3 under the top, a sliver of the band's cut corner showed over it), and the two short
    feathers are rooted lower so every feather leaves through the plate's outer end or foot, none over its top (the
    shortest came out of the band over the plate as a nub). **The measure for anything turned in a box: every corner
    of the buried end, not its middle.**
  - The tab was marked unsaved by one "Move selection" on `Wing L` whose before and after were identical: read
    first (the undo entry's two states compared), then reloaded.
- **The lean pass** ("this is the most optimized it can be?", after round 2; section 93's three lists), 898 to
  **854**, none of it changing a pixel that was seen at rest:
  - the head's chin is ONE step down into the torso, as the crocodile's (the buried list: R6's second step was 32
    triangles wholly inside the body and the collar). The throat under the wall is a little narrower for it, so the
    lower bill's back went a pixel further in (its corners were 0.09 out of the narrower chin: measured);
  - no cut along the body's top at each shoulder, where the collar is over it (the crocodile's again): 12 with the
    faces that merged.
  - **Weighed and kept**: the band's cut corner behind the covert plate (2 a wing, a square pixel of it shows over
    and under the plate); the first feather's side and top inside the plate (a face is drawn whole); the body's and
    the limbs' walls against each other (between two bones: out in a swing); `thin.py`'s 4 (a stone's table, the
    brow's two ends, as on every mummy); the survey's strips, all ledges open to the air.
- **854 triangles** of 1,000, 18 meshes, the 7 bones, a 64 x 176 map. By piece: head 196, brow 26, beak 44; body 16,
  belt 12, collar 24, breast 12, stone 20, tail 42, apron 14; each arm 60, each wing 98; each kilt leg 28, each shin
  38.
- **Checked**: every build check reads none; the floor in every key of the shared clips (the Walk's lowest point
  -0.095 studs); `cross`: the beak in the collar in the Spawn's nod (0.28 studs, as the cat's muzzle), nothing else;
  each root's and each head piece's back corners inside their seat; the FBX read back (854 triangles after the lean pass, `Root` and six
  bones, 0 corners not on exactly one bone); 8.0 pixels a stud, the colour map only; `thin.py` 4 triangles (a
  stone's table, the brow's two ends, as on every mummy); the buried list (what is left is between two bones, and
  the chin in the body's top, out in a nod); the camera survey (nothing drawn goes unseen; 32 triangles seen as
  strips, all ledges open to the air: the collar's foot, a hem's underside, the band's and the plate's feet); seen
  offline (`preview/falcon_sheet.png`, `match_falcon.png`) and in Blockbench with a one-sided renderer from over,
  under, behind and the side (`preview/blockbench_falcon.png`, round 2's joins `blockbench_falcon_round2.png`; tab `MummyFalcon`). The camera
  survey was run again on the lean pass's shape: nothing drawn goes unseen, 31 triangles seen as strips. **Not checked: the Dive** (no
  clip yet). Not uploaded, not in the game: no enemy data names it. What would save more changes the look and is the
  user's call: the wings at three feathers each (28), the covert plates gone with shorter roots (24), the tail (42).

## 99. A unique built as a miniboss, at twice R6: a granite pharaoh under a gold-striped headcloth, a slab up its back, each foot on a broken piece of its plinth (the mummies' Stone Colossus): in Blockbench, round 1, uploaded and in the game (section 101, 2026-12-14)

`Assets/models/Enemies/Mummy/`, a module of its own (`colossus.py`, put into mummy.py's tables by
`colossus.install(globals())` as the croc's is; mummy.py holds its `DESIGNS` line, its sizes (`GIANT`) and its pivots'
line): asked for as "the stone colossus mummy model ... the most satisfying and juicier it can be", from PlanEnemies.md
section 4 ("a granite pharaoh statue, speckled grey-pink and cracked, under a gold-striped headcloth"). Sections 92 to
96 are the method.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=colossus python3 mummy.py [cross] [buried]              # MummyColossus.bbmodel, tex/MummyColossus_color.png, rigColossus.json
python3 colossus_sheet.py [match]                                   # preview/colossus_sheet.png; `match`: preview/match_colossus.png (20, 40, 80 studs)
MUMMY_DESIGN=colossus python3 unseen.py faces                       # the camera survey (its cameras twice as far: about 12 minutes)
MUMMY_DESIGN=colossus python3 thin.py
MUMMY_DESIGN=colossus blender -b --factory-startup --python export.py   # fbx/MummyColossus.fbx, read back
```

- **Its size is the user's**: asked how big (the plan said R6's size for the family's types), "Should be bigger than a
  heavy's size, we will treat it like a miniboss". So **twice R6, built so** (`GIANT`): 16, 8 and 4 are 32, 16 and 8,
  the head THIRTY-TWO sides of two pixels (20.3 across), the pivots R6's times 2 so the shared clips run it. 8.4 x
  10.6 x 3.7 studs. **Ask a unique's size before building it when its name says big**: the answer changed every
  number. `CollisionSize`, reach and its data grow with it; its Heavy form would be 3x and is the user's to rule out.
- **A miniboss has a budget of its own and is still built lean**: `BUDGET` 2,000 here (few alive at once); it came out
  at 1,031, a horde body's count, because a statue is one skin.
- **The floor check's limit is a share of the body's height** (`colossus.check_clips`): a clip only turns bones, so the
  same toe dips twice as far on a body twice the size. -0.24 studs here for the horde's -0.12; the Walk's lowest point
  is -0.204 (a plinth chunk's foot edge, cut 2.6 fore and aft so it is no lower than a plain foot's would be).
- **What it is, by piece** (19 meshes, the 7 bones):
  - `Head` (82): three stretches only: the chin's one step into the torso, the wall, the foot of the crown. The rest of
    the crown is under the cap and was never built.
  - `Nemes` (374): the cap (three stretches of thirty-two sides), the cloth round the back and the sides
    (`band_round`: three plates, open at the face, 5 proud at its foot), the brow as its gold band, and the cobra (a
    hood wider at its shoulders, leant back on the cap). One piece.
  - `Face` (72): the cheeks on seven flats, a chin on three, a nose up between the eyes, the false beard hung from
    under the chin with its end broken off askew. One piece. Each plate's back is 3.2 inside the wall (`sink`): the
    chin's cone narrows under the wall, and at the kit's 0.8 a plate's back corners would hang outside it (section
    96's rule, read off before the first showing this time). The mouth is a line in the paint: stone is shut.
  - `Body` (16) on `Waist` (the belt IS the body at the waist, the croc's way; a gold cartouche on it, its four corners
    cut: 34), `Collar` (carved stone 0.9 proud front and back, flush at its sides for bare arms, its foot a point: 24),
    `Heart Stone` (the kit's `gem`, 5 wide, in the chest: what woke it; 20), `Back Pillar` (15), `Apron` (14).
  - Each arm (76): the upper arm, a gold `Bracer` (28), a fist a pixel proud; each ends ON the next.
  - Each leg: the kilt (`Trouser`, 28 and 32), the shin (16), `Plinth` (40).
- **A statue was carved against a slab and stood on a base, and both are its outline here**: the back pillar (14 wide,
  3 proud, from the hips to under the headcloth, signs down it in the paint) and a chunk of plinth under each foot
  (`CHUNKS`: each a slab 4.5 tall wider than the foot, its outer corners and top edges cut by planes of its own, no
  two alike). **The belt ends in the pillar's two sides**, as a real statue's does: stood on the belt's top the
  pillar's foot lay on that top (`kissing`), and its foot is 0.3 over the belt's so the two are not one plane.
- **Age is two things**: breaks that are SHAPE (a plane through a corner: the left shoulder, the pillar's upper corner,
  the right kilt's outer hem, the beard's end, the chunks), each painted raw (`broken` marks the face by the way it
  looks, `raw` paints it paler and pinker with a chipped edge); and cracks that are PAINT (`CRACKS`: lines by kind
  and side, from the stone in the chest and to a face's edge). No fire in a crack: that is the Exploding statue's tell.
- **In the paint** (two ramps only on it: `granite`, a grey going plum, and `rose`, its feldspar): every stone face
  ends in `stone(p)`, which takes the model's shadows itself and THEN lays its flecks and inlays at the shadowed tone
  (its kinds are in `BRIGHT` so `paint` does not shade twice): a fleck marked before the shade stayed bright in a
  crease. The first paint (one pixel in four a fleck, cracks in the ramp's last tone, five on the chest) read as
  static; now 4.5% pink, 9% a tone up or down, cracks three tones down, three on the chest. The headcloth's stripes
  are gold inlaid in the stone (two columns in four up the cap, two rows in four round the cloth, 7% worn off in
  2 x 2 patches), the collar's rows two of gold and one of enamel counted up from its foot, the beard's plaits gold
  in turn. The eyes are the family's at twice the size, drawn again (`EYES`: 6 x 4 each), not the small ones enlarged.
- **Tried and changed before showing**: the nose a tone up (a white bar between the eyes: now the cheeks' tone); the
  cloth's foot a pixel over the shoulders (the Walk tips the head back 10 degrees and rolls it, and the cloth's wing
  went 0.46 studs into the collar: raised 1.4, now 0.32 at one key, below).
- **The lean pass** (section 93's three lists). The survey: nothing drawn goes unseen; 68 triangles are seen as strips,
  all ledges open to the air (the cap's underside over the brow 30, the bracers' feet, the chunks' tops, the hems'
  undersides, the belt's top). The buried list: what is left is between two bones (the chin's cone behind the face,
  the kilts' tops, the chunks' walls on the middle). `thin.py`: 4 triangles, the brow's two ends as on every mummy,
  after two walls of the right chunk 0.07 and 0.36 tall were cut away (6). What would save more changes the look
  and is the user's call: the cap at two stretches (64), the head at 24 sides (about 110, and its pixels no longer
  two a side), the cartouche (18), the heart stone's setting (8).
- **Checked**: every build check reads none (through each other, flicker, corners in a line, off its flat, folded
  faces, faces lying on each other, joins, too deep, shape in poses); the floor in every key (above); the FBX read
  back (1,031 triangles, `Root` and six bones, 0 corners not on exactly one bone); 8.0 pixels a stud, a 96 x 464
  colour map, no glow map; the survey, the buried list and `thin.py`; seen offline (`preview/colossus_sheet.png`,
  `match_colossus.png`) and in Blockbench with a one-sided renderer from over, under, behind and close
  (`preview/blockbench_colossus.png`, taken two sliver cuts before the last build; tab `MummyColossus`, the last
  build). **Not right yet: in the shared clips the headcloth's wing is 0.32 studs in the shoulder at one key of the
  Walk and the face 0.51 in the collar in the Spawn's nod.** A miniboss that "walks slowly" wants a walk of its own,
  upright, which ends both. Not uploaded, not in the game: no enemy data names it, and "cannot be staggered or
  knocked back" is new server code.

## 100. The upgrade pod's make with a real room in it, a window, a seat and a door in two parts (the drop pod): round 2, uploaded and in the Game, Lobby and AFK places (2026-12-14)

What every player comes down in and goes home in (PlanTutorial.md section 4b: the tutorial's drop and escape, each
run's arrival and extraction, Bravo's rescues), to take the Nighthawk's place. `Assets/models/DropPod/drop_pod.py`, on
the upgrade pod's kit (`../Events/UpgradePod/pod.py`, imported as the drill and the Crusher do; sections 81, 84, 86),
from the user's "make the tutorial and extract pod (should look the same) ... study the current upgrades pod ... the
most satisfying and juicier it can be".

```sh
cd Assets/models/DropPod
python3 drop_pod.py            # DropPod.bbmodel (its glass see-through in the tab), tex/ (the colour map and its glow
                               # map), rig.json (bones, what each moves by, the seat, the grips, the pane, the prompts'
                               # places, the name plate); exits 1 on any of the kit's checks, a rod off its door's
                               # pivot line, a foot off the floor, or a piece that changes shape with the pose
python3 drop_pod.py preview    # the same, and preview/*.png (pod_views.py); `preview hero cabin` writes only those
```

- **One make with the upgrade pod**: its ramps (`hull`, `navy`, `gold`, `cyan`), its lean, a fin up each corner, the
  gold band, hazard bumpers, the collar and the beacon that rises, a door hung on a rod along its foot. Smaller, as one
  player's: 7.8 across its panels, 9.5 over its feet, 10.1 to its collar (the upgrade pod: 9.6 and 12.7).
- **What it is**, the floor up: four legs (a white arm on a pin between two lugs on its fin, a steel ram, a foot),
  folded up the fins for the fall; the base (the cabin's floor, a skirt, the engine's bell and four small ones, one
  mesh `Thrust`); three walls and four posts round **a real room**; five lights up each fin (`Light 1` to `10`: the
  fins of one diagonal are the odd numbers, so every side shows all ten: the pod's own timer); the door in two parts,
  the **ramp** (the upgrade pod's door, short) and the **visor** (four mitred bars round one pane, hung on a rod
  under the band, swinging up over the doorway); the seat (a couch on a pedestal against a pack that fills the
  cabin's back, a step, an arm rest and a grip each side, a head rest); the lever in its box on the left wall (the
  second prompt); the band, the roof with a vent over each wall and the name plate over the door, the collar, the
  beacon.
- **1,320 triangles, 9 bones, 75 meshes, one 256 x 240 map** (448 x 144 with the high seat) at 8 a stud (632 pictures, 205 different; round 1 was 1,400): `Root`,
  `Ramp`, `Visor`, `Leg1` to `Leg4`, `Beacon`, `Lever`. The file's pose is `Landed` (down, shut, legs braced).
- **The window frames a seated body because the seat is high and forward**: an R6 body's legs do not bend, so a seat
  can be any height off the floor. The cushion is 1.2 over the cabin's floor (a pedestal with a step; 1.7 until
  2026-12-21, below) and 3 studs
  behind the glass, so the pane (3.5 to 7.3 up) shows the head and the chest, at the biggest body too (1.12:
  `preview/cabin.png`, drawn with a stand-in body, `pod_views.rider`). A normal chair's height put only the head in
  the window; a lower window needs a ramp too short to reach the floor.
- **A door that opens upward is hinged on its OUTER upper edge**: anything of it in front of the hinge line swings up
  into what is over it. The rod is seated along the band's lower front edge (it cannot reach the posts there: the
  skin's line is outside them), the visor hangs from it by two straps.
- **A frame round a pane is its outline drawn in by one width on every side** (`inset`): the corner-to-corner lines
  are then the angle's own, so the four bars' mitres, the pane's edge and the bevel down to it are all flat faces. A
  rectangle of glass in a door that narrows gave bars whose bevels were not flat.
- **Glass is a mesh of its own, opaque in the maps**: the game makes the `Glass` part see-through. Blockbench's copy
  of the map has the pane's pixels at alpha 64 (`glass_map`), so the tab shows the seat through it; `pod_views` draws
  the pane last for the same reason.
- **A light a hair proud of its face is a ridge, not a plate** (round 2): a cell 0.06 proud had four side faces half
  a pixel wide. Its two long edges now lie ON the fin's own face and its middle line is 0.06 proud, so it is two
  slopes of three pixels and no side at all; cells touch, so only a column's two ends are drawn (a triangle each).
  88 triangles for twenty cells where plates were 136. The walls' strips and the cabin's lamp (a low lens of eight
  facets) are made the same way. Its back lies wholly on the face it stands on and is left out by the cull.
- **A ceiling in four quarters is one tone**: plates counted out from each quarter's own middle met in a zigzag down
  the diagonals, seen from the seat in Blockbench.
- **In Blockbench** as the tab `DropPod` (75 meshes and 742 faces there as in the file), looked at from outside,
  from the seat toward the door, and up at the ceiling from the floor.
- **The survey** (`unseen.py`, 5 minutes; the pane left out of its pictures, and cameras standing in the cabin too):
  of 1,400, 8 never seen and 4 seen as a strip. So the cuts were in the third list, how each piece is cut: the
  lights, strips and lamp above, the mast ended in a point in its gem. **The band's and the collar's bevels were
  tried out and put back** (62 triangles): without them the gold band is a flat belt and the collar a box, seen at
  once in `preview/hero.png`.

### What the user sent back (round 1, their words)

"The lights from the sides need a pixel more on the top of light 10 and 9, this will obviously push the shadow pixels
of the Fins one pixel upwards too. The lines of the leg sides are not connected. There are a lot of diagonal pixels
broken: (Fin Front Right), (Name Plate)." And: "add the shine details of the window from the inside too", "make sure
this is the most optimized it can be".

- **A column of cells is closed at its top**: each cell's last row is the dark seat of the next, so the top one had
  no rim over it. It is a row taller, that row its rim (`last`).
- **A band round a bar is counted in rows from the bar's end on every face** (`paint_leg`): the leg's collar was
  placed by a height in the leg's frame, and on faces that lean a little its line landed a row off its neighbour's.
- **The kit's `flanks` is not for a face about four pixels wide**: its lit and shaded edges are drawn only where
  the bar is two pixels to each side, and a fin's side, exactly that, had them come and go down it in wedges. A fin's
  side is one tone. **A bar that tapers has edges that step down its pictures**: the fins are one thickness (nine
  pixels) from the skirt to the collar.
- **A small face crossed by slanted pieces takes no painted shadows** (`p.plain`): the name plate's sides, with the
  roof's slope and the band behind them, were patches of three tones with ragged steps between. One tone each, and
  its sides upright (a board narrower at its top had sides that leaned).
- **A pane's glints are placed from the pane's own corner as seen from outside, on both faces**: the inside's are
  then the outside's seen from behind, one over the other, in Blockbench (which draws both sides) and in the game
  (which draws one). Each face counted from its own corner was a lattice seen from outside.
- **A cell painted in its ramp's pale tones is a white block once it is alight** (Textures.md, again): the cells are
  the light's own colour with one glint a tone up.

- **Not done**: a film of its moves, and the game's code (the seated pose, the prompts, the scenes). The lights'
  order, the strips' colours and the moves in `pod_views.STATES` are the ask for the game's own.

### In the game: uploaded and in the Game, Lobby and AFK places (2026-12-14)

The upgrade pod's chain (section 81), with the drop pod's own copies beside `drop_pod.py`: a MeshPart a bone and a
MeshPart for every lit mesh, no rig and no clip, the game turning each part about its `Joint`.

```sh
cd Assets/models/DropPod
python3 export_pod.py          # export_pod/: the 24 parts, turned half round; fails unless the map is tex/'s, the
                               # total is 1,320 and every pose of POSES is the Joints' turns, corner for corner
TO_FBX_EXPORT=$PWD/export_pod blender -b --factory-startup --python ../Abilities/Witch/to_fbx.py
cd -; python3 Assets/models/DropPod/upload_pod.py --go   # the FBX, the colour map and its glow (pod_ids.json)
python3 tools/uimatt/strip.py Assets/models/DropPod/export_pod/DropPod/upload.rbxm \
    Assets/models/DropPod/export_pod/DropPod/upload_stripped.rbxm Tags
lune run Assets/models/DropPod/build_pod.luau [local]    # drop_pod.rbxm (or drop_pod_local.rbxmx for ror)
python3 Assets/models/DropPod/put_pod.py game lobby afk  # ReplicatedStorage.Models.Events.DropPod, then saves
```

- **What went up** (group 34796361, `pod_ids.json`): the FBX as Model 105487308409395, the colour map (image
  87960893763999) and the glow map (image 134609310566914), since 2026-12-21; the high seat's are under `seat_high`.
- **The parts** (24, 1,320 triangles): `Body` (the Root's), `Ramp`, `Visor`, `Leg1` to `Leg4`, `Beacon`, `Lever`;
  and what glows, each riding its bone: `Light1` to `Light10`, `Slit` (the four walls' strips, one part), `Cabin`
  (the lamp over the seat), `Thrust` (the bells), all the Root's; `Lamp` (the Beacon's); `Glass` (the Visor's pane,
  `Transparency` 0.6).
- **The frame**: `drop_pod.py`'s turned half round about y. The floor is y = 0 under its middle (the Model's pivot,
  written again in Studio), **the door faces -Z**, the pod's left is -X. Leg1 is front right (+X, -Z), Leg2 back
  right, Leg3 back left, Leg4 front left. 11.24 x 11.74 x 11.24 studs over its feet and its aerial.
- **A part on a bone but the Root holds an Attachment `Joint`** at its bone's pivot, its `LookVector` out of the pod:
  the door's frame for `Ramp`, `Visor` and `Glass` (no turn), its corner's for a leg (out along the diagonal), the left
  wall's for the `Lever` (leaning with the wall), plain for `Beacon` and `Lamp`. **Every move is
  `CFrame.Angles(angle, 0, 0)` in the Joint's frame**: the ramp opens by -100.866 degrees (its head down and out), the
  visor by +96 (its foot up and out, the glass with it), a leg folds by +144.496 (0 is braced, as the file stands),
  the lever pulls by -75; the beacon and its lamp rise 0.7 up +Y. `export_pod.py` checks each against every pose of
  `drop_pod.POSES` and prints the signs: the half turn changes the sign of a turn about x, as section 81 found.
- **`Body` holds the places the game stands things at**, as Attachments (`manifest.json`'s `attachments`, from
  `rig.json`): `Seat` (0, 2, -0.4), `GripRight` and `GripLeft` (+-1.55, 3.55, -1.7; right is +X), `Step`,
  `DoorPrompt` (0, 3.6, -4.2), `LeverPrompt` (-4.18, 4.22, 0), `NamePlate`, `Bell`, `Bell1` to `Bell4`, `Vent1` to
  `Vent3`, `CabinLamp`, `BeaconTop`.
- Every part wears the colour map Pixelated (written by lune, set again in Studio by `put_pod.py` and read back) and
  its glow twin, `Color` and `EmissiveTint` white, `EmissiveStrength` 1 but 0 on the heat (`Body`, `Thrust`): the game
  drives each (the `Slit`'s `Color` is the pod's state). The hull casts shadows; no light does, nor the glass.
  Everything is anchored, no collision, out of every query.
- **The Lobby's and the AFK place's `Models.Events` is in their project files now**, as the Game place's
  (`$ignoreUnknownInstances`): the folders were in the places already, kept only by `Models`' own flag.
- Seen with ror (`preview_pod.luau`: shut, open and falling, each part turned about its Joint as the game will;
  `preview/game_*.png`): the door at -Z, the ramp flat on the floor, the visor up over the doorway with the seat seen
  through its glass, the legs folded up the fins, no blank part. Read back in the three Studios: 24 MeshParts, none
  blank, all Pixelated, the pivot at the origin.
- A changed mesh needs `model` out of `pod_ids.json` (and the upload files deleted); a changed map, `color` and
  `emissive` (the UVs move with the map's packing, so then the mesh too).
- **The seat lowered** (2026-12-21, the user's pick: Animations.md 57, "A sat R6 leg"): the cushion half a stud down
  (`SEAT_Y` 2.0, four pixels), the step two pixels down with it (`STEP`: left where it was, it stood 0.09 under the
  cushion, a slit), the arm rests' heads and the grips where they were (`ARM_Y`) and their sides deeper to meet the
  cushion. The same 1,320 triangles, every part the same place and size, one 256 x 240 map; the survey finds none unseen.
  **The drop bays hold 16 pods each in the Lobby and the AFK place, copies built into the place**: `put_pod.py` swaps
  them too, or the old seat stays there. The files before: `Assets/models/_before_seat_b/DropPod`.

## 101. The mummies into the game, in place of the zombies (sections 93 to 99; Animations.md 55): uploaded, built and in the Game and Lobby places (2026-12-14)

Asked for as "upload all the mummies models with their animations and remove completely the zombies that are right now
in the game". Every model and clip went up as it was accepted: the generator and the clips were run again first and
built the same maps, rigs and clips byte for byte (only the FBXs' own stamps differ).

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=<design> python3 mummy.py && MUMMY_DESIGN=<design> python3 mummy_clips.py bb game   # each design; bb again after mummy.py
MUMMY_DESIGN=<design> blender -b --factory-startup --python export.py                            # fbx/<Model>.fbx
lune run clips_to_rbxm.luau clips/<Set>.json                                                    # clips/<Set>/<Clip>.rbxm
cd ../../../.. && python3 Assets/models/Enemies/Mummy/upload.py [--go] [Model ...]               # fbx/ids.json
python3 Assets/models/Enemies/Mummy/place_build.py [game|lobby|afk ...] [Model ...]             # then save the places
```

- **What went up** (group 34796361, `fbx/ids.json`): fifteen rigs as Models (the basic's five looks, the eight types,
  and the treasure bodies' two colourways), each colour map as a Decal whose Image the SurfaceAppearance wears
  (`ResampleMode = Pixelated`, set in Studio, never in a file), and the nine sets' 37 clips as Animations straight from
  their KeyframeSequences (Root at weight 0, every bone at 1, the Priest's Staff under ArmRight).
- **Built into the place** by `place_build.py`, as the T-Rex's is (section 8): the import's InitialPoses and
  AnimationController gone, a fresh Model with the MeshPart as PrimaryPart and an Animator, the part white
  SmoothPlastic, Root over the origin. The Guard and the Priest keep their eighth bone (`Shield`, `Staff`).
- **The round trip checked before the rest went up**: one frame of the Mummy's Attack (its blow) written as each bone's
  Transform on the uploaded rig in Studio put the right arm, the head and the left leg (their pivots and a point two
  studs down each) where `anim_kit.Body.world` puts them, to the third decimal. The clips are our own KeyframeSequences,
  so no exporter sits between them and the game.
- **The treasure bodies** (the Gold and Gem Enemies) were zombies painted gold and crystal: they are the basic mummy in
  two more `LOOKS` (`Gold`: linen as gold leaf going bronze; `Gem`: linen as crystal going deep blue; the eyes alight in
  each), `MUMMY_LOOK=Gold|Gem python3 mummy.py`, the basic's mesh and clips (its mesh upload is the same asset).
- **Taken out of the Game place**: the zombie rigs no record names (`Walker`, `Runner`, `Brute`, `Bomber`,
  `Abomination`, `GoldZombie`, `GemZombie`, `Goliath`, `Hunter`, `Packleader`, `Phantom`, `Stalker`, `Wraith`); later
  the same day the `Revenant` and the `MonsterR6` clip set too, from every place (Game v1613, Lobby v2238, AFK v349),
  once the Fossil Guard became the Mummy in its five looks and the shop's bundle shows and the theatre cast the
  mummies (UI.md, "the shop's bundle shows"; their offline films' rigs `Assets/ui/shop/show/monsters/fetch.py`). No
  zombie model or clip is left in any place.
- **The AFK place** has them too (saved 2026-12-14, the thirteen; not the treasure colourways, which only a match uses).
- **The range** (Lobby and AFK): the dummies are the Mummy, a random look each, and the tough one the Stone Colossus
  (Architecture.md, The lobby).
- **The Index's pictures**: the Tomb Cat and the Falcon Diver have framings of their own (`IndexController/Picture`'s
  `FRAMINGS`: the cat's walk leans it far ahead of its rest box, the falcon's wing reaches past it), measured on their
  captures. A picture touching its cell's edge bleeds into its neighbour drawn small: the cat's thin line on its card
  was its own silhouette's edge from the next cell. Keep every capture off its edges.
- **Not done**: the Heavy form (each look built again at
  1.5x, PlanEnemies.md 4), so the Heavy record is off.

## 102. A statue whose skeleton is a fossil lying in its own stone, painted as calmly as the mummies are (the T-Rex's Fossil Guard): in Blockbench, round 2, not uploaded (2026-12-14)

`Assets/models/Enemies/Mummy/`, a module of its own (`fossil.py`, put into mummy.py's tables by
`fossil.install(globals())`; mummy.py holds its `DESIGNS` line and, under `FOSSIL`, its head's rows and its ramps):
asked for as "make the fossil guard model ... the most satisfying and juicier it can be", from PlanEnemies.md section
4, "The Fossil Guard". Section 99 (the Colossus, the same size) is the method; it shares `GIANT` with it.

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=fossil python3 mummy.py [cross] [buried]                # MummyFossil.bbmodel, tex/MummyFossil_color.png, rigFossil.json
python3 fossil_sheet.py [match]                                     # preview/fossil_sheet.png; `match`: preview/match_fossil.png (20, 40, 80 studs)
MUMMY_DESIGN=fossil python3 unseen.py faces                         # the camera survey (about 12 minutes)
MUMMY_DESIGN=fossil python3 thin.py
MUMMY_DESIGN=fossil blender -b --factory-startup --python export.py # fbx/MummyFossil.fbx, read back
```

- **"Juicier" is not "more": round 1 was sent back as "too detailed compared to other mummies ... make it the same
  style".** It had sandstone in beds with bands of a second rust ramp, grain, cracks, a collar hung with teeth, an
  ammonite buckle, chevrons on the belt, claws on the boots, openings and seams on the skull, a speck in the amber,
  two lumps of rock, two chips and ten bones. A body twice the size has four times the pixels, and I filled them.
  **Before painting a new type, put its sheet beside `preview/designs.png` and `croc_sheet.png`**: the family is a
  flat tone a face, ONE quiet pattern a material (the mummies' windings, the crocodile's scales), plain gold bands
  with a row of enamel, few bold pieces. A big body gets the same paint with more room in it, never more paint.
- **The idea that orders its pieces** (kept): the fossil lies in the statue where the statue's own bones would be:
  its skull is the head, two ribs each side of the chest stone, a bone down each upper arm, its spine up the back and out
  as the tail. So no bone is a decoration with a place to argue about.
- **Told from the Colossus by material and outline** (both twice R6): pale limestone for grey-pink granite; a bare
  round skull with a snout 1.75 studs long for a broad headcloth; a tail for a back slab; **amber for the tomb's
  turquoise** was round 2's, and wrong; see the next point. 8.4 x 10.4 x 7.4 studs.
- **A boss's guard wears its boss's light: round 2 was sent back as "the T-Rex inside is green but you made its
  guard ~orange"** (round 3). The plan's "amber" was my word; the T-Rex's crystal is green (`trex_pixel.py`'s
  `neon`, the game's (40, 127, 71) its middle) and the guards it replaces already glow green. `RAMPS["fire"]` is
  that green when this design is built, so the eyes and the chest stone (`Crystal`) take it with no painter of
  their own, and `sand` is a pale khaki limestone, greener in its shade, where a tan sandstone under amber made the
  whole body read orange. **Read the boss's palette before picking its servant's.**
- **The lean pass** ("this is the most optimized it can be?", after round 3; section 93's three lists), 1,170 to
  **1,074**. The survey: nothing drawn goes unseen. The by-piece line found two things: the tail was four rings on a
  straight taper, its two middle ones 0.28 and 0.15 of a pixel off the line between the ends (32 triangles; `Tail`
  54 to 22), and the head's last crown step rose 0.38 of a pixel to a smaller top (64; `Head` 396 to 332). Neither
  can be told apart on the sheet. `thin.py`: 4 triangles, the brow's ends (every mummy's). The buried list, weighed
  and kept: the body's sides, the limbs' inner walls and the legs' tops (between two bones, open in a clip), the
  belt's top and the collar's foot (ledges, a sixth of each open to the air), five faces of the chin under the jaw
  (a fifth of each shows). What would save more changes the look and is the user's call: the head at 24 sides for
  32 (about 80), the limbs' ends square (16). The survey was not run again after the cut: it lists drawn faces no
  camera sees, and the cut drew none.
- **A mark on a tapering wall is placed by the room it has, never by a fixed place**: the nostril was two pixels at
  a fixed distance along the snout, and the snout is only four pixels tall there, so it sat on the teeth. It is now
  one row of two, as far forward as there is a pixel of bone over the teeth.
- **What it is, by piece** (18 meshes, the 7 bones, 1,074 triangles of the miniboss's 2,000):
  - `Head` (332): the whole round head in the bosses' `bone`, its crown R6's four steps. It stands 1.5 pixels higher
    on a longer chin step (`HEAD_AT` 73.5): at 72 a jaw deep enough for a raptor hung into the collar, and the first
    snout, kept thin to clear it, read as a stork's bill. Its paint is the eyes in their dark slot and nothing else.
  - `Skull` (56): the brow ridge and the upper jaw, its last two rows its teeth (two pixels at the root, one at the
    point, the dark of the mouth between two), one nostril a side. `Jaw` (16): set in 0.7 all round and 1.5 short so
    the teeth stand over it, **its underside rising back to its hinge** (a jaw's line, and what keeps it off the
    collar). Both begin five pixels inside the head's wall (section 96's lesson: the chin's cone).
  - `Body` (16) on `Waist` (the belt IS the body at the waist, and at its back the cuff round the tail's root: 34),
    `Collar` (a plain gold band as the crocodile's, the bracers' own painter: 20), `Crystal` (a lump of eight sides in
    a setting of eight, the setting in gold's shade so the stone is the brighter: 60), `Ribs` (four bars 3 wide and
    1 proud, each rising to the body's side, the corners of the end by the stone cut: 64), `Spine` (10), `Tail` (22).
  - Each arm: the upper arm, a gold `Bracer`, a fist a pixel proud, `Arm Bone` (a shaft and two ends, the ends 0.3
    prouder: in one plane their fronts flickered where they overlap: 50). Each leg: the leg and a boot a pixel proud.
- **The sandstone's one pattern is its beds, laid as windings are** (`beds`: a row in six a tone down, stepping down
  a row every eight across, the same numbers on every part so a bed goes from a part onto the next). The stone kinds
  are no longer in `BRIGHT`: `paint` shades them as it does a mummy's wraps.
- **The tail leaves where a player's worn tail does and the belt is made for it** (section 96's two rules): 0.6 up
  the torso, through the belt's back, the belt a cuff round its root; stiff, 9 degrees under level, four rings to a
  small end broken askew. A first one of three rings, 16 long and 14 degrees down, read from behind as a stub
  between the legs. **Seen from straight behind a tail points at the camera and is its cuff alone**: I took that for
  missing faces in Blockbench's one-sided view. Look from the side before believing it.
- **Checked** (round 2's build): every build check reads none; the floor in the shared clips (Walk -0.208 studs of
  the -0.24 this size is allowed: the boots' foot edges are cut 2.8 fore and aft); the survey (nothing drawn goes unseen; 18 triangles seen as strips, all ledges open to the air: the bracers' feet, the boots' tops, the belt's top); `thin.py`
  (4 triangles, the brow's two ends as on every mummy); the FBX read back (1,170 triangles, `Root` and six bones, 0
  corners not on exactly one bone); 8.0 pixels a stud, a 160 x 128 colour map, no glow map; seen offline
  (`preview/fossil_sheet.png`, `match_fossil.png`) and in Blockbench one-sided from the front, under and behind
  (`preview/blockbench_fossil.png`; tab `MummyFossil`).
- **Not right yet, and not done**: in the SHARED clips the jaw and the snout go 0.31 studs into the collar in the
  Spawn's nod and the left bracer 0.31 into the ribs (the plan gives it clips of its own at its size, which end
  both). **Uploaded 2026-12-14 and in the game** with its own clips (`fbx/ids.json`, Model 119234490795365), built
  into all three places: `Data/Enemies/FossilGuard.luau` names `MummyFossil` and its set, `CollisionSize` 4.4 x 10.4 x 3
  (its melee reach is from that box's face, so it grew with it), the Index framed by `Picture.luau`'s `MummyFossil` and
  its own picture. The beam leaves the stone as the hunched Idle and Walk carry it (`BossController`'s `GUARD_STONE`:
  4.85 up and 1.8 ahead, measured through the clips; the rest pose's 5.95 and 1.35 sat above the chest). Not played in
  Studio. The beam is to leave the green stone (2.6 pixels proud of
  the chest at (0, 47.6) pixels in the Torso's own numbers).

## 103. The pod's make hung over the planet with its gun down: four rails on pins that open round a crystal, every light a mesh of its own (the Orbital Cannon's satellite): in Blockbench, round 1 (2026-12-14), uploaded and in the Game place with its caller (2026-12-18)

What fires the Human's ultimate, for the tutorial's last scene (PlanTutorial.md, the Orbital Cannon as a scene: the
stand-in is `Assets/cinematics/intro/src/Shots/Cannon.luau`'s `buildSatellite`) and the Human class's picture.
`Assets/models/Abilities/Satellite/satellite.py` and `satellite_views.py`, on the pod's kit (`pod.py`, imported as the
Hot Potato does, whose file this one's checks are copied from; sections 81, 89, 100).

```sh
cd Assets/models/Abilities/Satellite
python3 satellite.py            # Satellite.bbmodel, tex/ (the colour map and its glow map), rig.json; exits 1 on any
                                # of the kit's checks, a piece not joined to the rest, a block with a face twice
python3 satellite.py preview    # the same, and preview/*.png; `preview hero states` writes only those
python3 satellite.py joins buried
```

- **One make with the pods** (the squad's own machine): their `hull`, `navy`, `gold`, `steel` and `cyan`, a fin up
  each corner, the gold band, hazard bumpers, roof vents, the collar, the aerial's gold point. What is its own is
  the ray's red (`ray`, tone 3 the beam's, `orbitalFx`) and the panels' blue.
- **It hangs with its gun DOWN**, the beam leaving the origin along -y (the rails' points, shut, are y = 0): the kit
  paints by a light from above and rows that run level, and so it stands as its ability's picture has it. The scene
  turns the whole model.
- **What it is**, the gun up: four rails (a bone each: a blade on a pin between two lugs on the breech's corner,
  swept in under the breech to hang beside the barrel, a gold claw, five cells of the ray down its outer face and a
  conduit down its inner one); the chamber, the wound barrel, the muzzle's flare; the focus ring (a bone, riding the
  barrel) and the lens (a bone: a long cut crystal, point down, sliding out of the muzzle); the breech in hazard; the
  sink (three steel discs on a neck, between the fins' feet, which are the struts that carry the bus); the bus (a
  white wall each way, the sight on its front, a hatch on its back, a hub each side, four cells of cyan up each fin);
  a wing each side (a bone each: a rod, a yoke, three panels); the dish (a bone).
- **1,552 triangles (1,576 before its survey), 10 bones, 73 meshes, one 128 x 352 map** at 8 a stud (measured: `tools/pixel_density.py`, 8.0).
  29.5 studs over its wings, 22.3 tall, 6.9 deep. `Root`, `Rail1` to `Rail4`, `Ring`, `Lens`, `WingR`, `WingL`,
  `Dish`; what each moves by is `rig.json`'s `moves` and `poses` (`Rest`, `Charge`, `Fire`: the rails swing out 17
  degrees, the ring rides 1.9 down the barrel and turns, the lens slides 0.9 and turns, a wing turns about its rod).
- **What glows is its own mesh** (section 76): `Charge 1` to `5` (level k is on all four rails, 1 by the breech),
  `Lens`, `Barrel` (its windings), `Ring`, `Sink` (the discs' rims: its heat after the shot), `Eye`, `Power 1` to
  `4`. A rail's conduit and claw are in the rail's own glow map. `satellite_views.STATES` draws idle, charging,
  firing and spent.
- **Two mirrored wings are not each other's twins**: a panel's sunny face and a back are the same picture's size
  and look the same way out of frames that mirror each other, so the second wing took the first's paint and showed
  its back to the front. A panel's twin key has which way it looks in the world.
- **A bar's side is one tone here too** (section 100's rule): a groove two pixels in from a rail's edge was a line
  in steps wherever the rail tapers, seen in Blockbench and not in the offline pictures. Hazard on a fin's foot was
  scraps.
- **A lens of slopes nearly facing the viewer is asked by `nl[2] > 0.99`**, not 0.9: the eye's eight facets took its
  pupil's paint.
- **A band's foot is the core's own ring, in the core**: 0.02 wider, its underside was six triangles for a sliver.
- **In Blockbench** as the tab `Satellite` (73 meshes there as in the file), looked at through an offscreen view from
  its front, from under the gun, at the breech and from behind and above.
- **The three lists** (`unseen.py [caller] [faces]`, 7 cameras' places by 120 angles in the three poses, and
  `satellite.py buried`): nothing drawn is never seen. Seen only as strips, 68 triangles: the band's faces under the
  fins (30: **a band round a body whose corners are under fins is a bar a side, its ends IN the fins**, the core
  carried up behind it; 54 triangles to 24), and kept as the outline of a join, the roof's and the collar's corner
  faces under the fins' ends (16), the pins' sides in the gaps between lug and rail (32: the pin is what holds the
  rail), the two rods' ends (4): 52 left, the survey run again after the cut. Under half a pixel: the sixteen ends of the light columns, a triangle each, as the pods'
  are (section 100). **Hipped a pixel they were worse**: the end cells' slopes were cut on a slant and the column's
  rim came out notched, so they stay upright. The caller: nothing unseen, nothing under half a pixel, its band's top
  a strip (2).
- **Not done**: a film of its moves, the model's upload and the game's code (the scene, the Human class's picture).

### Its ability's picture, and the device that calls it (2026-12-14)

- **The Orbital Cannon's picture** (`icon.py`, round 2: `Assets/ui/rendered/ability_orbital_cannon.png`, uploaded with
  `build.py --upload`, page `Pictures15`, Image 104987306078527; the rounds side by side at a slot's sizes are
  `preview/icon/rounds.png`). Round 1 was a render of the model firing, and the user liked the toy it replaced better
  ("I don't like the ultimate image compared to the old one"). Side by side at 64 and 128 px the reasons were plain,
  and they go for any ability's picture: **it shows what the ability does** (the beam and what it hits, which the
  toy had and round 1 had not), **it is bright** (round 1's mean tone was 86 of 255, the toy's 158, this one 132),
  it leans and is seen from over it, and its subject is big: long thin wings had shrunk the body to a third of the
  canvas. So the picture is the model posed and lit for itself: two panels a wing, their faces turned up and their
  blues nearer each other, the rails at 22 degrees, its own light (`Light`: a gamma that lifts the navy, and the
  saturation that lifting takes), a twelve-sided beam square to the camera that flares out of the crystal, a slab, a
  burst and a few cubes, rolled 14 degrees, with the other pictures' shadow. Its alpha is the picture on black against
  the picture on white.
- **Every ability's picture is made the same way now** (2026-12-15, in the game: `Assets/ui/rendered/abilities/`, its
  README first): the class's own models posed, what the ability does drawn round them as low painted models.
- **The caller** (`Assets/models/Abilities/OrbitalCaller/caller.py`, in Blockbench as the tab `OrbitalCaller`, not
  uploaded): what the commander takes out and presses in the tutorial's last scene. A slab that fills a hand (0.96 x
  1.5 x 0.4 studs, 2.26 to its aerial's point): a navy case, a white plate with hazard along its foot, a steel guard
  with a gold line round its face and in it the button (a bone: a red dome, 0.06 in when pressed, still proud of the guard), a cyan lamp
  over it (the link), the gold band, three grip ribs a side, a clip down its back, the pods' gold point on an
  aerial. 264 triangles, 2 bones, 9 meshes, a 128 x 48 map at the held things' 20 a stud (measured). `Button` and
  `Lamp` glow by themselves; `rig.json` has the grip, the button's face and its press.
- **A second model on a generator's kit runs that generator's own build**: `caller.py` imports `satellite.py`, sets
  its `rig`, `blocks_of`, `PAINTERS` and sets, and calls its `build`, `paint_model` and `write` (which takes the
  other model's `rig_of`). The pixel is the kit's `TOTEM_PX`, set in the environment before the first import.
- **A line round a face is counted in from the face's own edge, a strip up from its own foot** (the user's, round 1:
  "the left and right don't go up all the way ... it doesn't have the yellow line on the bottom", "the lower warning
  line doesn't go to the left and right at its fullest"): the guard's hazard was sectors round the picture's middle,
  whose last row the face only touches, so it was gold on three sides and short on two; the plate's strip left out
  its edge columns. `pd.EDGE(p)` for the ring, the last two rows the plate fills for the strip.
- **A button that goes in keeps its back in its guard and its crown out of it**: a plug as deep as its press went
  through the plate behind the guard, and a crown as proud as its press was gone when pressed.

### In the game (2026-12-18)

Both uploaded and in the Game place as `ReplicatedStorage.Models.Satellite` and `ReplicatedStorage.Models.OrbitalCaller`
(not under `Models.Abilities`: that folder is Rojo's file, and Rojo drops what it does not hold). The drop pod's chain
(section 100) with one set of scripts in `Satellite/` for both, by name:

```sh
cd Assets/models/Abilities/Satellite
python3 export_orbital.py satellite        # and `caller`: a MeshPart a bone, one a glow riding its bone, the moves checked
TO_FBX_EXPORT=$PWD/export_satellite blender -b --factory-startup --python ../Witch/to_fbx.py   # ../OrbitalCaller/export_caller
python3 upload_orbital.py satellite --go   # ids in satellite_ids.json, ../OrbitalCaller/caller_ids.json
# tools/uimatt/strip.py <export>/<Model>/upload.rbxm <export>/<Model>/upload_stripped.rbxm Tags, then from the repo's root:
lune run Assets/models/Abilities/Satellite/build_orbital.luau satellite [local]
python3 Assets/models/Abilities/Satellite/put_orbital.py satellite caller   # the Game place open in Studio, in Edit
```

- **The satellite**: model 95233948583651, colour 117704904775944, glow 130178307527623. 37 MeshParts: `Body` (the
  Root's; its glow is the chamber's slits), `Rail1` to `Rail4`, `Ring`, `Lens`, `WingR`, `WingL`, `Dish`, and riding
  them `Barrel`, `Sink`, `Eye`, `Power1` to `Power4`, `Rail<n>Charge<k>`. Turned half round as the drop pod is: the eye
  faces -Z, the pivot is the beam's start (0, 0, 0).
- **The caller**: model 105007811643157, colour 108719345882837, glow 133935802416660. `Body`, `Button`, `Lamp`; its
  button faces -Z, its pivot is its foot, an Attachment `Grip` at (0, 0.45, 0).
- Every part on a bone holds an Attachment `Joint` at the pivot in the bone's frame; the export's `manifest.json`
  (`moves`) has each pose's numbers as a CFrame in it. No Bone instances: the parts are rigid, as every placed model's.
  Anchored, out of every query, no shadow, Pixelated, PrimaryPart `Body`. Glow strengths as it waits (the eye and the
  power 1, the lens 0.15; the button 0.6, the lamp 1): the game drives each.


## 104. A form that is a thing carried is ONE model snapped onto its bearer, not a variant of each look: a war standard twice the body's height, its cloth in front of its pole (the mummies' Banner Bearer): in Blockbench, round 2, not uploaded (2026-12-14)

`Assets/models/Enemies/Mummy/banner.py`: PlanEnemies.md's Banner Bearer form (section 4, "Forms"), asked for as "the
model of the flag that an enemy will have to potentiate closer enemies ... the most satisfying and juicier it can be".

```sh
cd Assets/models/Enemies/Mummy
MUMMY_FORM=banner MUMMY_ALONE=1 python3 mummy.py [buried]      # THE model: MummyStandard.bbmodel, tex/MummyStandard_color.png
MUMMY_FORM=banner MUMMY_DESIGN=croc python3 mummy.py [cross]   # the same standard built ON a type, at its mount: its checks
python3 banner_sheet.py [design]                               # preview/banner_sheet.png
python3 banner_types.py                                        # every type that bears it: preview/banner_types.png
```

### What round 1 was sent back for (the user's, with a pillager captain's banner and a commander's flag as references)

1. **"The flag should go for any type of mummy, not only the default ones."** Round 1 built it into the Mummy's five
   looks. It is now ONE model in its own frame (the origin where its socket holds the pole, y up the pole), and a
   type names only where that origin is on its back and how far the pole leans (`MOUNTS`). `MUMMY_FORM` builds it on
   a design to check that mount; `MUMMY_ALONE` builds it with no body, which is the model the game is to place.
2. **"It doesn't feel like the flag is intimidating ... like a leader flag, it's just like a normal flag, it looks
   goofy even."** Round 1 was a cloth 12 by 18 pixels in a pastel teal with two chevrons, a lozenge on top and bows.
   What the two references have and it had not: SIZE (the cloth as tall as the body under it, the whole thing twice
   the body's height), a DARK ground, a FACE or a weapon on it, and wear. Now: a black pall 18 by 30 with three torn
   ends to 39, a gold brow drawn down over two burning eyes whose fire runs down (the tomb's own face, in the
   family's fire), a spear's blade on top, 70 pixels from socket to point (8.8 studs on a 5.1 stud body).
3. **"Make a model variant of each enemy with the flag or snap the flag onto them?"** Snapped on: one model a family
   where variants were one a look (11 for the mummies), and a model of its own can have cloth bones and a wave, and
   fall when its bearer dies. To write in the game: placed at the bearer's Torso bone each frame, outside the rig's
   model. The standalone file still carries the body's seven bones with everything on `Torso`: its own rig (a root
   and cloth bones) comes with its clips.

### What it is

- `Standard`: an ebony pole 2 pixels square, a gold socket (a bracket 5.75 deep, a row of enamel round it, its front
  in the bearer's back), a gold head, a gold bar 22 long half a pixel into the pole's front, its ends in its lashings, a flat leaf blade 11
  tall.
- `Banner`: one slab clamped in the bar and hanging IN FRONT of the pole, parallel to it, and three torn ends (9, 4
  and 6.5 long). The face is on its front only; its back is the ground and the gold edges, the pole down its middle.
- `Banner Ties`: a linen lashing at each end of the bar, each one's end hanging (the lashing's front layer carried on, torn across in one slant), 13 and 8 long.
- **Where the cloth goes against a pole that leans** (three tries): behind it, the pole runs down the middle of the
  face from the front, where the player stands; beside it, the face is whole and the standard is lopsided and small;
  in front of it and parallel to it, the pole is hidden from the front and nothing crosses. The lean itself (12
  degrees) is for what the heads carry behind them: measure every type's head and back before a mount
  (the pharaoh's headcloth 7.4 behind the head's middle, the queen's crown 9.9, the statue's headcloth down to 25).
- **The mounts**: the Mummy's looks, the Guard and the Priest over the hips; the queen 16 degrees; the statue a
  pixel lower; the Embalmer ON its roll of linen; the cat over its tail's root; the crocodile over its scutes; the
  Falcon over its tail's root. The Colossus and the Fossil Guard take no form. The standard is one size on all of
  them (an object, not a body: its pixels stay 8 a stud).
- **152 triangles** alone (`Standard` 62, `Banner` 46, `Banner Ties` 44), of a budget of its own: a bearer is one
  body in a crowd.
- **The lean pass** ("make sure it's the most optimized it can be"), section 93's three lists on the model alone
  (`banner_unseen.py`: the survey's cameras set for a thing 8.8 studs tall, one pose, it is rigid):
  1. The camera survey: nothing drawn goes unseen, no face is drawn for a strip.
  2. `buried`: only the two ties' points, 0.7 of a square pixel each.
  3. Every drawn face by its narrow side: none under half a pixel, and two things drawn for less than they cost.
     **The bar ended 0.3 of a pixel past its lashings** (4 triangles of end cap for a sliver: its ends are now in
     them). **A tie's end was torn to a point** as `tail` builds one, and on an end 1.6 wide the point's short facet
     was 0.95 by 0.7: one slant instead (4 triangles an end).
  164 to **152**. Weighed and left: the socket's two cut corners (0.85 wide, 8 triangles: every part's upright edges
  are cut, and they show); the cut between the cloth and its torn ends (4 triangles of side wall: it is where the
  ends hinge when the cloth gets bones); the socket's front, which is in the bearer's back in the game and open to
  the air in the file (it stays: only what is wholly inside another part goes); the pole's front behind the cloth
  (one face from socket to head, seen under the cloth). **Its rig is not lean yet**: the file carries the body's
  seven bones with everything on one; rigid as it is now it should go up as a plain MeshPart with no bones.
- **Checked**: alone and on ten designs (the wrapped one, the pharaoh, the queen, the Guard, the Embalmer, the
  Priest, the cat, the crocodile, the statue, the Falcon) the build's checks pass (the Embalmer's first mount put the
  pole's side in the plane of its strap: flicker; raised half a pixel). `cross` on the queen, the statue, the
  Embalmer and the Priest: all in the Spawn, the deepest the queen's crown 0.18 studs in the cloth and the Embalmer's
  headcloth 0.19 in the pole (the pharaoh's own headcloth is 0.27 in his collar there). `buried`: nothing after the lean pass. 8.0 pixels a stud; the colour map only. Seen offline (`preview/banner_sheet.png`, `banner_types.png`) and in
  Blockbench from over and under (`preview/blockbench_standard.png`; tabs `MummyStandard` and `MummyBanner`). The camera survey of the model alone: nothing unseen. Not
  run: the FBX export of the standalone model, `cross` on the other six. Not uploaded, not in the game.
- **Seen and left**: the eyes read a little as wings at a glance; on a build ON the statue the eyes take that
  design's orange fire (the standalone model's are the family's turquoise).
- **Uploaded and in the game** (2026-12-14): `MUMMY_FORM=banner MUMMY_ALONE=1 blender -b --factory-startup --python
  export_standard.py` writes it as a plain mesh with no bones (rigid) and prints the socket's place from the mesh's
  middle, `BannerCore.SOCKET_TO_MIDDLE` (0, 4.0875, 0.140625); `upload.py --go MummyStandard` sent it (Model
  108660767490452, colour map image 139112011101695), and it is a plain MeshPart `ReplicatedStorage.Models.Enemies.
  MummyStandard` in the Game place (Pixelated, saved as version 1701). The game places it from the bearer's Torso
  bone (`BannerCore.FromTorso`: `MOUNTS` are from the root on the floor, so the bone's rest height comes off; an enemy
  rig faces +Z in its own space, so behind it is -Z: the first take put the standard on their chests).

## 105. The station's make worn on a round head: cushions that follow the head, a band in gold cuffs on real hinges, a boom and an aerial on bones (the commander's headset): in Blockbench, round 3, not uploaded (2026-12-14)

What the commander wears at the big screen and drops on the dented desk (PlanTutorial.md section 2; the stand-in is
`Assets/cinematics/intro/src/Hero.luau`'s `Headset` parts). `Assets/models/Equipment/CommanderHeadset/headset.py`, on
the satellite's file as its kit, as the caller is (section 103).

```sh
cd Assets/models/Equipment/CommanderHeadset
python3 headset.py            # CommanderHeadset.bbmodel, CommanderHeadsetOnHead.bbmodel (a stand-in head in it, to
                              # look at only), tex/, rig.json; exits 1 on any of the kit's checks or a corner in the head
python3 headset.py preview    # the same, and preview/*.png (worn, alone, the map)
python3 headset.py joins buried
python3 unseen.py [faces]     # the survey's three lists, over and under it (it lies on the desk), in the three poses
```

- **One make with the pods and the caller**: navy drums, white plates, steel fittings, the house gold, the power's
  cyan. Worn, so 8 pixels a stud (section 22), its origin the Head part's middle, cut round `HEAD` (section 41's
  numbers); `check_head` prints the nearest corner to the head's round and fails one inside it.
- **What it is**: a cup on each ear (an eight-sided drum 8 pixels across, a white plate with a gold line round a
  square well, the link lamp in it); **each cushion is three strips whose inner faces follow the head's round** (a
  flat pad stands a pixel off the head at its front and back); the band, one mitred bar in five stretches, a navy
  track down its top, its underside dark, the gold crest on its crown; each end in a gold cuff standing on a steel
  hinge barrel; the boom on the left cup (a clamp round the drum's front, an arm out of its middle, the
  mic's capsule and its lamp); the aerial on the right cup's upper back face (a collar sunk in the slope, a mast
  upright up the collar's middle, its head in the pods' gold point).
- **What the user sent back (round 1)**: "'Boom' doesn't seem connected to 'Boom Hub' nor 'Mic'. 'Socket' should be
  centered with 'Aerial' ... The crystal of aerial doesn't seem connected to it." The arm was as thick as its hub
  and ended a pixel into the mic; its last leg ran along the hint `rings_along` was given, so its section came out
  turned cornerwise; the socket was square to a slanted face and the mast upright beside its middle; the point's
  tip was thinner than the mast's head, which stood out of it. Now:
  - **`check_held`: every end is IN its seat, every corner by 0.03 studs** (13 asked: the arm's two ends, the
    mast's foot, its way up through the bracket and its head, the band's ends, the hinges' feet and heads, the
    crest, the mic's lamp). `joins` passed all of round 1: a piece a fifth of a pixel into another is "joined" and
    reads as loose.
  - **A seat is bigger than what stands in it, and what stands in it leaves through its middle**: the clamp is
    wider than the drum and the arm leaves its front's middle; the bracket's middle is the mast's line.
  - **An arm's legs run along the axes and each bend is cut at 45 degrees**, so its section stays square to the
    world on every leg; **`rings_along`'s hint is never a leg's own direction**.
  - **A point holds its mast**: the mast's head is under the gem's girdle where the gem is wider than it, the gem
    square to the mast.
- **What the user sent back (round 2)**: "I liked more the antenna on the diagonal part of the headset like it was
  before, you just needed to fix the centering of the socket." I had moved it to the back flat to centre it.
  **A fault in how two pieces meet is fixed where they meet, never by moving the thing**: the collar is now the
  mast's own (upright, one middle line for both) and stands sunk in the slope.
- **The three lists, round 3** (460 triangles to 424): nothing unseen, nothing under half a pixel. The lamps are a
  square sloping in to its crown (a wall under the slope was a third of a pixel: 18 triangles to 10 each); the
  hinge is one six-sided barrel, half in the cup and half in the cuff (a box with a pin through it was 28, most of
  it under the cuff: 12 now, each); the mic is eight-sided along the arm (its eight corner cuts were a fifth of a
  pixel: 44 to 28); the clamp's bevel and the arm's bends were grown until no face of them is under half a pixel.
  Seen only as strips and kept, 10 triangles: the left drum's back round its cushion (it is what shows when the
  headset is off) and one end of the left hinge's barrel in the gap under its cuff.
- **424 triangles, 3 bones (`Root`, `Boom`, `Aerial`), 21 meshes, a 128 x 16 map at 8 a stud (measured).** 2.1 studs over its cups, 2.0
  from a cup's foot to the aerial's point. `Link L`, `Link R` and `Mic Lamp` glow by themselves (the scene turns
  them red and out with SIGNAL LOST); `rig.json` has the lamps' places, the boom's swing (70 degrees up about x) and
  the desk's foot.
- **At 8 a stud a lamp two pixels across is a square with its crown cut in**: as an eight-sided dome it was 44
  triangles of faces under half a pixel. The pin is four-sided, the hub one ring.
- **Every piece painted in its own light** (`BRIGHT` is every kind): a crease or a cast shadow at this size is a
  whole plate a tone down.
- **In Blockbench** as the tabs `CommanderHeadset` and `CommanderHeadsetOnHead`, looked at through an offscreen view
  from its front, from under it and from behind and above.
- **Not done**: the paint slots (it is a scene's prop, not a cosmetic), the upload, the
  scene's code (the headset off, the drop on the desk), a film of the boom and the aerial's whip.
- **The worn piece** (everybody's first, `Data/Equipment/CommanderHeadset`, 2026-12-21): `wear.py` writes the same model as
  one mesh into `../blocky/export/CommanderHeadset` from the file's own faces (`export_obj.py` takes boxes' rectangles and
  dropped nine in ten of these slanted ones without a word: read its triangle count), then the worn pipeline: `to_fbx.py`,
  `upload.py CommanderHeadset`, `build.sh`, `paint_map.py blocky/export/CommanderHeadset CommanderHeadset/wear.py`. Its paint
  slots are Bravo's four; the lamps' white is a tone of its own, since the plates' ramp holds pure white too.
- **A card picture can have an angle of its own** (`rendered/live/Capture.story.luau`'s `LOOK_VIEWS`): the Bravo Pack from
  behind with its aerial lowered, the boots standing apart.

## 106. The Human's two gadgets: the Decoy, an R6 body with the doll in its paint, and the Foam Cannon, a pressurised tank on a gun's frame: in Blockbench, the Decoy's round 2 and the cannon's round 1, not uploaded (2026-12-15)

Asked for from the abilities' pictures ("build the decoy and foam cannon models like these but better and in the style
of other things"). `Assets/models/Abilities/Decoy/decoy.py` and `FoamCannon/foam_cannon.py`, on the satellite's kit
(section 103) through `Abilities/human_kit.py` (their bright ramps, `setup`, `run`, the pictures).

```sh
cd Assets/models/Abilities/Decoy && python3 decoy.py preview                # Decoy.bbmodel, tex/, rig.json, preview/
cd Assets/models/Abilities/FoamCannon && python3 foam_cannon.py preview     # FoamCannon.bbmodel, the same
cd Assets/models/Abilities && python3 human_unseen.py decoy|foam_cannon faces
```

- **The Decoy's round 1 was sent back**: "I don't think the decoy should have a pod below and a 'pop' at the back, that's
  only for the icon, I also think it should be like a normal r6 model but with our texture." It had cushion-shaped
  limbs, a launcher puck and the icon's burst. **What surrounds a thing in its picture (a burst, a glow, a base) is the
  picture's, not the model's**, and a body is R6's own shape with the idea in its paint.
- **The Decoy**: R6's blocks to the number, read off the user's rig (`/mnt/HDD/Assets/Models/Rigs/Blender R6.blend`: the
  Blocky parts, every edge cut 0.065; the 2016 head, 1.2 across, its shoulder a quarter circle of 0.3). Paint: welds
  down the sides and back, gathers at the ends, a gloss, a target on the chest, a patch on the leg, a patch and the
  maker's label on the back; a valve on the head is the one piece that is not R6's. 514 triangles (head 228, valve 66),
  a bone a part at R6's joints, a 160 x 32 map at 9.6 a stud (below).
- **In the game since 2026-12-16** (the user: "Repaint at 9.6, keep 1.2x", then "add it to the lobby, afk and game with
  the new paint"): the thrown Decoy is this doll, no longer a copy of its thrower's avatar. **Painted at 9.6 a stud**
  (`decoy.py` sets `TOTEM_PX` 9.6 before the kit loads, and every count of pixels its painters lay out at 8 goes
  through `R()`; the head's face is laid on a grid of a pixel's angle, so the slit eyes stay slits): `decoyFx` draws it
  at 1.2, so 8 as drawn (`tools/pixel_density.py --units 4 --scale 1.2`). `export.py` (six MeshParts, a bone's group
  each, R6's names: the file's ArmL, at +X, is `Right Arm`), the Witch's `to_fbx.py`, `upload.py`, `build_model.luau`
  and `put_model.py` into all three places as `ReplicatedStorage.Models.Decoy` (Studio-owned, never Rojo's); `build.sh`
  runs them (`--go` uploads). Model 131118351925370, map 77351369777953 (`asset_ids.json`). Its scraps are its paint's
  tones (`decoyFx`'s `DOLL_COLORS`), as its parts are white under the map.
- **Its poses are the game's** (2026-12-15): `decoy.py` reads `src/Global/Shared/Utils/decoyPose.luau` (eleven poses,
  the two dances at their rest, and the Tuck it flies in) and draws each (`preview/poses.png`, `_side`, `_above`); `rig.json` carries them. The old
  `Call` (an arm swung 128 out sideways about R6's inner shoulder, its top behind the head) is the game's `Hello`,
  the arm up its own column. A leg turned on its hip lifts a top corner 0.06-0.28 into the torso, inside its stud of
  depth as on any R6 body: the file lets that pair through the crossing check, nothing else.
- **R6's parts stand face to face in one plane**, so the kit's checks for faces lying on each other and for pieces joined
  are switched off for this body. An arm swung dead level puts its front in the torso's plane and the two flicker: a
  pose leans it a few degrees ahead.
- **A face on a round head of two-pixel sides is laid on a grid that goes round it** (`paint_head`: the column is the
  pixel's angle), never on x: by x the mouth broke at every edge.
- **The Foam Cannon**, held, so 20 pixels a stud: the red tank in two gold bands with a handle between them, four levels
  of foam in a sight each side (`Level 1` to `4`, a mesh each, in the glow map), a pressure dial on its back facing its
  holder (`Needle`, a bone), a navy frame with the grip, trigger (a bone), guard and fore grip, a hose to the neck, and
  a hollow gold bell (`Nozzle`, a bone) with foam swelling out. The grips are 1.3 studs apart (section 23). The
  spray is on a bone of its own, `Spray` (234 of the 978 triangles). `rig.json` has the moves and the hands' points.
- **A line across a facet that widens comes out in steps** (the bell's ribs, the domes' shadows): such a facet is one tone.
- **The survey**: the Decoy's unseen faces are only the legs' inner ones, which a step shows. The cannon has 20 triangles
  nothing sees (the collar's front, seen if the foam is hidden, and foam blocks' backs) and 46 seen as strips (bands,
  foam, a ring): not cut.
- **Their icons are drawn from these models** (2026-12-15, uploaded: `Assets/ui/rendered/abilities/pictures.py`; the
  Decoy in its `Hello`). **Not done**: the cannon held by the game's hold code, uploads, the game's code.

## 107. The pods' make laid flat: a plate a player steps onto, its deck sinking, four claws holding a weapon up (the weapon pad): round 2, uploaded and in the Game place (2026-12-15)

What a better weapon floats over (PlanMonetization.md section 6; VFX.md 102). `Assets/models/Events/WeaponPad/`:
`weapon_pad.py` runs the satellite's build, checks and writer with its own pieces, as the orbital caller does (section
103), so the file is its sizes, its blocks and its painters.

```sh
cd Assets/models/Events/WeaponPad
python3 weapon_pad.py preview        # WeaponPad.bbmodel, tex/, rig.json, preview/; exits 1 on any of the kit's checks
python3 export_weapon_pad.py         # the Hot Potato's chain (section 89), its files copied and renamed
TO_FBX_EXPORT=$PWD/export_weapon_pad blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_weapon_pad.py --go    # ids in pad_ids.json: model 138300223744463
# tools/uimatt/strip.py upload.rbxm upload_stripped.rbxm Tags, then from the repo's root:
lune run Assets/models/Events/WeaponPad/build_weapon_pad.luau [local]
python3 Assets/models/Events/WeaponPad/put_weapon_pad.py    # the Game place open in Studio, in Edit
```

- **What it is**: a navy skirt with a line of light on its ledge, a white rim with the charge's cells in a dark channel
  (three levels either side of each side's middle, closing on it), a deck (a bone: it sinks 0.12) with a gold arrow a
  side and the emitter in its middle, a claw out of each corner with a gold point and a cell of light on its back.
- **414 triangles, 2 bones, 8 MeshParts, one 128 x 48 map** at 8 a stud; 4.4 across, 1.25 to its claws, its deck 0.34 up.
- **What the game tints is painted in greys** (the pod's `glass` ramp): `Line`, `Edge`, `Core`, `Charge1` to `Charge3`.
- **Hazard is the claws' feet's alone**: on the deck's edge too it was a building site (Textures.md, the upgrade pod).
- **A ridge of light stops short of its ledge's cut corner**: over it, its back is a face in the open lying on the ledge.
- **Round 1 was 7.6 across** ("the pad itself is also too big"; kept in `round1/`): what a player stands beside is
  sized against the player (4 wide) before it is designed. Made smaller it was drawn again at the same 8 a stud, not
  scaled, so its marks got fewer: the deck's arrows went, and a cell three pixels long has one dark pixel, not two.

## 108. The Stone Colossus's rock: the meteor's make at its own size, in its granite round its light (2026-12-16, uploaded and in the Game place)

`Assets/models/Enemies/Mummy/rock/`: the boulder the Colossus throws (Animations.md 61). `rock.py` runs the meteor's
generator and painters (section 79) with its own numbers: TEN plates round a heart, 5.4 x 5.3 x 5.6 studs, 200
triangles, its seams, cut edges and opening the meteor's scaled 0.9, the break the best of 200 seeds (`ROCK_SEED` 125,
its shortest seam 0.89). Painted at the game's 8 a stud (built at the size it is drawn) in the Colossus's granite with
its pink feldspar flecked on (6%) and a heart of the mummies' teal (their eyes, the stone in its chest).

```sh
cd Assets/models/Enemies/Mummy/rock
python3 rock.py [preview|search]     # ColossusRock.bbmodel, tex/, preview/rock.png
python3 export.py                    # export/ in the meteor's format, src/Game/Client/Utils/colossusRockShapes.luau
cd ../../../../.. && TO_FBX_EXPORT=$PWD/Assets/models/Enemies/Mummy/rock/export blender -b --factory-startup --python Assets/models/Abilities/Witch/to_fbx.py
python3 Assets/models/Enemies/Mummy/rock/upload.py [--go]                       # asset_ids.json
python3 tools/uimatt/strip.py Assets/models/Enemies/Mummy/rock/export/ColossusRock/upload.rbxm Assets/models/Enemies/Mummy/rock/export/ColossusRock/upload_stripped.rbxm Tags
lune run Assets/models/Enemies/Mummy/rock/build_model.luau [local]   # rock.rbxm (rock_local.rbxmx for ror)
python3 Assets/models/Enemies/Mummy/rock/put_model.py                 # ReplicatedStorage.Models.Enemies.ColossusRock
```

- **The meteor's plates are painted on its rock's darker tones** (3 and 4): on the granite's own ramp they drew a tone
  under the Colossus's body (granite 3) in ror, so the rock's ramp is the granite one tone lighter (`LIGHTER`).
- It is a thrown prop, not an enemy's body: a loose part (no Humanoid, no skin), so its glow map is kept and written
  (mummyFx's `PlaceRock`: in steps of 0.1, only on a change), the rule against emissive maps on enemies not touching it.

## 109. A first-aid kit for one picture, on the relics' kit: a heart of green alight in a gold setting (the HEALTH upgrade): its icon uploaded (2026-12-16)

`Assets/models/Upgrades/health_kit.py` (`preview`, `survey`, `icon`), from the user's "remake the 'health' upgrade model
(only for the icon) ... the most satisfying and juicier it can be". The first was nine plain Parts. 606 triangles, 21
pieces, a 96 x 96 map; no mesh of it is in any place, and `ReplicatedStorage.Models.Upgrades.Health` is still the old one.

- **A new prop is made on `kit5.py` now** (section 131), not as this one was. This one is a function on `relickit` (section 85): `rk.build(rk.Relic(...))` gives its culling,
  its painted pictures and every build check, and `Relics/icon_render.py` draws it (`ICON_EXPORT`: another model's
  export folder; a mesh's `light` in the manifest: its own two shares of light).
- **What a case is told by at 60 px**: its white, then ONE mark. Guards that ran far along the edges left no white and
  it read as a green box; they cover the cut corner and a pixel more. The heart and its setting stand inside the front's
  flat, and the cross inside the heart's table.
- **White goes grey in the relics' light** (0.62 + 0.38 N.L: a front at 25 degrees gets 0.8): this one is 0.9 + 0.14.
- **The mark's ground is deep and only its rim glints**: with the heart on its light tones and its glow laid back over
  it, the white cross was lost at slot size. The heart's table is tone 4, the glint two rows on its upper facets.
- **Contact shadows off** (`shade=False`) on a small model of many facets: they were stray squares on the bevels.
- **One page of the icon atlas can go up alone** when another session has an icon half added: rebuild that page's 16
  cells, check that only yours changed, upload it and replace its one id in `Icons.luau` and `asset_ids.json`.



## 110. A burning world in a ring of stones and a moon broken open, for the lobby's sky (2026-12-16, round 3: uploaded and in the Lobby place; not yet judged by the user)

`Assets/models/Lobby/Sky/worlds.py` (the two worlds: shape and paint, on the meteor's kit, sections 79 and 87), `bodies.py` (their maps,
the three asteroids, the files), drawn by `SkyController`. Two rounds were refused, kept in `versions/`:

- Round 1, smooth balls with a painted gradient: "the models you created are not in our style".
- Round 2, balls cut into flats, one tone each: **"the moon is too smooth", "the planet crater looks stretched and bad. Study things like
  the crystals, boulders"**. Flats alone are not the house style: a thing of ours is BROKEN (thick plates, cut edges, a lit
  heart in the seams, crystals out of the breaks) and every skin has its rim, a crack, pits. And **a round mark painted over a bent
  surface (a storm, a crater) is seen squashed from every side but one**: such a thing is built, or not there.

```sh
python3 Assets/models/Lobby/Sky/bodies.py preview     # SkyBodies.bbmodel, preview/bodies.png, bodies_round.png, bodies_close.png
python3 Assets/models/Lobby/Sky/worlds.py             # the breaks worth a look (minutes): the seed is written in GIANT / MOON
python3 Assets/models/Lobby/Sky/deep.py               # the meshes and maps the game gets (it runs bodies.py); then Maps.md section 8
```

- **Giant** (932 triangles): 40 plates of burnt crust round a heart of the meteor's fire, three pools where plates are gone, crust adrift on
  the greatest. **GiantRing** (2,456): 160 stones of four kinds in four lanes, the inner and outer loose, the middle two packed, six
  crystals among them. A mesh of its own, because it turns: its light is painted from straight over its plane, so it holds at any turn.
- **Moon** (1,541): 38 pale plates, seven of them hit: a crater is a ring of broken stones standing on its OWN plate (a long slope out, a
  steep wall in, no two as high, one gone) with the floor painted deep under the light's side. A ring standing in a sunk cell read as a nut in a
  hole. Its hole is three plates gone, the meteor's crystals out of a violet heart whose light dies along the seams with distance
  (`block.hot`). **MoonShards** (192): what was blown out, drifting on a mesh of its own.
- **The break is picked by its shortest seam** (the meteor's rule): plates push each other apart round a ball, about the fixed ones (the craters),
  each taking its own room (`spread`).
- **The hole goes on the dark side**: the lit side shows the craters, the dark one the light.
- **The pixel** is the kit's 8 a stud on worlds 13 and 10 studs across, which is about 2 screen pixels each where they hang, as a crystal's are in a
  match. At 6 a stud on smaller balls (round 2) a plate had no room for its marks.
- The place's light is even (Ambient 250), so the light is painted, from over the viewer's left shoulder; the giant and the moon never turn.
- **The game's meshes have no face a camera can never see** (`bodies.py`'s `is_seen`: worked out from where each hangs and how far a camera can
  go): 498, 2,136, 900 and 132 triangles of the 932, 2,456, 1,541 and 192, the frame the same to the pixel. The Blockbench file keeps them all. Hung
  elsewhere, turned or let turn, they are made again with `HUNG` changed.
- `check.py` takes many minutes on all of it at once: give it a group at a time (a copy with one group's elements). Nothing floats but what is in
  orbit, nothing goes through anything (`SkyBodies.allow`).

## 111. The Spitter Pod again: a level grows a mouth, painted in pixels (2026-12-16: round 3, uploaded)

The user: "remake the spitters models with the new texture style ... the spitter upgraded models look underwhelming to be
'an upgrade' of the old one". Section 68's four levels were one head at four sizes with more petals. `SpitterPod/pixel/`:
`spitter.py` (the shape, on `../pod.py`'s kit, which is imported and untouched: the flat pods in the game are still its),
`pod_pixel.py` (the paint and the files), `unseen.py`, `game_views.py` (ror, before and after).

```sh
cd Assets/models/Abilities/SpitterPod
python3 pixel/pod_pixel.py preview [sheet ...]   # SpitterPodPixel1..4.bbmodel, SpitterPodPixelLevels.bbmodel, tex/ (one 256 x 352
                                                 # layout: colour, overgrown colour, glow), pixel/rig.json, preview/pixel/
python3 pixel/spitter.py                         # every pose: teeth in the other jaw, pieces through each other
python3 pixel/unseen.py; python3 pixel/game_views.py; python3 ../../../../tools/models/check.py SpitterPodPixel4.bbmodel -v
```

- **An upgrade is a new outline, never a size**: a level is a thorn more a spit (`BogCore.LEVELS`), so it grows a mouth. Sprout
  (a smooth bud in a green calyx, 252 triangles, 4.6 tall), Snapper (a frill, one **spitling**: a toothed bud on its own neck with a
  ball of sap loaded; 382, 6.1), Maw (horns, a spitling a side; 616, 7.6), Devourer (a hood, antlers, six clawed roots, the spitlings
  opened into flowers; 792, 9.7). The sap spreads too: mouth, sacs, stalk and petals, then the whole hood, front and back.
- **Bones**: the seven keep names, parents and turns; `Side_L` / `Side_R` are new (on `Stalk1`: level 2 has the left one only).
- **The paint is worked out in each piece's own space**, so left and right mirror and a mark runs on over facets. **A leaf's and a
  petal's rows are laid along its own ridge** (`block.chain`), a skull's two top facets square to the ridge: on the kit's own
  axes every rib was a zigzag. A petal an even number of pixels wide gives a rib two wide on every one.
- **Sap at tone 3 or lighter goes yellow under the game's grading**, the overgrown pods' colour: ribs and veins are tone 4 and 5.
- Taken out after a look: veins that touch only at corners (dots), marks in pairs by the ridge (eyes), a pale rim on a six-sided
  cup (a saw as it was laid; fanned from its middle it is whole, section 135), the mouth's wedge of sap (a brick with the jaws open: now a drop). `check.py` found the jaw hung half a pixel under
  the skull (as the flat one's does): it has cheeks that run up into it.
- **A foot stands IN the cup under it at every angle (the user's, round 2: "'Stalk 2' doesn't seem to connect with 'Stalk 1'")**:
  tipped 47 degrees in a flat-mouthed cup, the back of Stalk 2's foot was 1.9 pixels out at rest, 2.6 in the spit. `crossings` skips a
  bone and its parent and `check.py` passes what touches anywhere, so `pixel/joints.py` asks every foot's corners, at rest and
  through the clips. **And it crosses the cup's mouth in its
  MIDDLE (round 3: "they are landing now so much in front of the actual center of the stalk 1")**: round 2 had raised the rim over
  the joint, and a stretch that leans has gone forward by then (1.8 pixels). The mouth is AT the joint, the one point the stretch
  turns about, tipped half the bend, the foot going on down past it just as far as the lean needs (`joints.py` prints the middle's
  offset and the floor showing in front and behind: 0.0 to 0.3 now). Section 72's Stalk 3 was the same fault.
  **Tip the whole stretch, never its lip alone** (level rings, one shear): a tipped lip on level rings bends its faces, and the kit
  breaks them into triangles of paint.
- **"This is the most optimized it can be?" (asked after round 3, when nothing was unseen): 297 / 441 / 699 / 909 to 252 / 382 / 616 /
  792 with the look kept** (under 1% of a picture differs, 1.4% at the closest). An unseen-face survey cannot find a triangle that is a sliver at a join.
  What went: every leaf, petal, sepal and bract grows from a POINT inside its host (section 72's lesson, missed here), the stalk's
  knob in its cup (the stretch runs on down, drawn in to 0.84), a root's and a spitling's blunt ends. `pixel/lean.py` lists the
  triangles by piece and the faces mostly buried: run it before a first showing. The round before is in `versions/round3/`.
- **The game step** (2026-12-16): rig and clips in `pixel/anim/` (Animations.md 49, round 4), `upload.py`, `build_model.luau`
  (`Pixelated`, a white glow of 1, 1.4 overgrown), `put_model.py`. `BogCore`'s `BUD_TOP`, `GROWN_TOP`, `MOUTH` and `podFx`'s
  `HEAD_MOUTH`, `SIDE_MOUTH`, `SIDE_MOUTH_REST` are copied from `pixel/anim/clips.json`: copy them again when a shape changes. The
  ability's picture is drawn again from the Maw, a thorn out of each mouth; the shop's last pod stands a stud further from its hero.
  The worn Spitter Shoulders still wear the flat look (the roots: section 113, the Giant Pod: 116).

## 110. A toad that is ridden, on the Human's gadgets' kit: scowling brow, tusks, a lantern, a garden on its rump (the Mandrake bundle's Toad Ride): round 2 and its lean pass, rigged, not uploaded (2026-12-16)

`Assets/models/Abilities/RideToad/toad.py` on `../human_kit.py` (section 106; its poses, joint checks and pixel
painters), from the Frog Launcher's toad and three pictures the user sent. `versions/round1` and `round2` are kept.

```sh
cd Assets/models/Abilities/RideToad
python3 toad.py preview        # RideToad.bbmodel, tex/, rig.json, preview/*.png, and how deep an R6 rider sits in it, pose by pose
python3 unseen_toad.py faces   # the camera survey (90 s)
python3 hop.py film            # a hop run through the poses: every moment's crossings and lowest point, preview/rig_test.mp4
blender -b --factory-startup --python build_rig.py   # RideToad.blend (the poses as keys), fbx/RideToad.fbx, both checked
```

- **1,296 triangles, 19 bones, a 128 x 144 map at 8 a stud, a glow map** (the sap). 5.5 studs wide at the feet, 6.2 long.
  Bones: Root; Body, on it Jaw (with the tusks) and its Throat, Eyes (with brows and horns), Lure and Bud, Garden, Toadlet;
  Thigh, Shin, Foot, Arm, Hand a side. `rig.json`'s `points`: the seat, and the brow horns where empty hands close.
- **Round 1 was sent back: "too simple texture compared to something like the wings, gargoyle", "it might be too simple".** It
  had one hue a ramp, a tone a facet and no pale material. What the Gargoyle has and it had not: a ramp whose HUE turns as
  it darkens (yellow green to teal, cream to plum), a lit ridge and a dark foot on each flat, shadow where pieces meet, a
  heavy brow, and something pale (horns, tusks) against the skin. **Compare a creature with the Gargoyle's render before
  its first showing, not only with its own family.**
- **Pebbled skin drawn with dark grooves all over was camouflage**: plates only ever LIGHTER than the skin, two pixels square,
  in a few fields; everything else quiet.
- **A mount is designed round its rider**: the stand-in R6 is in the build (`rider`, `rider_fit`). Its legs need a 58 degree
  splay (the broom's seat is about 22), so the seat pose needs a number of its own. What the owner sees all match is the
  rump from behind: that is where the garden and the toadlet are.
- **A leg's frame keeps its x out to the side** (`toward`): built from "up", it rolled half a turn as the leg swung from ahead
  to behind.
- **Checks of the poses do not show what is between them**: every pose stood on the floor and the feet swung 1.24 studs
  through it from Crouch to Leap. `hop.py` found it; the `Push` pose (heels up, toes planted) is the answer. A straight
  blend still dips the toes 0.18 for a moment as they roll: the clip must plant them.
- **Lean (1,348 to 1,296)**: six sides for eight on horns and tusks, petals with a ridge and no edge, the stalk four-sided. The
  36 triangles the survey calls strips are faces that show when the legs, eyes or brows move.
- Not done: the upload, the game (`BodyPoseController`, effects, sounds), the lantern against the crosshair, a held gun.

## 112. The Gem Drill's rig as a giant of its own: hoppers, a railed deck, floodlights, a lamp post for its ring (Guard the Drill's): uploaded, not yet in the Game place (2026-12-16)

"The drills should be massive compared to the ones of the events." `Assets/models/Missions/MegaDrill/mega.py`, a copy of
section 84's generator on the same bones, so `gemDrillPieces` draws both (its `TSpec`: which model, how many times its file).

```sh
cd Assets/models/Missions/MegaDrill
python3 mega.py preview        # MegaDrill.bbmodel, tex/, rig.json, preview/*.png
python3 unseen.py faces        # nothing unseen; 4 triangles seen as a strip (the flywheels' seats)
python3 export_mega.py && TO_FBX_EXPORT=$PWD/export_mega blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_mega.py --go    # ids in mega_ids.json; then tools/uimatt/strip.py and build_mega.luau as section 84 does
cd -; python3 Assets/models/Missions/MegaDrill/put_mega.py   # ReplicatedStorage.Models.Missions.MegaDrill (the Game place open)
```

- **3.5 times its file, so painted at 28 pixels a stud in it** (8 as drawn, section 90): 50 studs tall, 35 across its feet. The size
  came from the map: how many spots of each width the Baseplate has for it (351 at this one, 27 at 5.5 times).
- **Scaling up alone reads as a toy seen close.** What says how big it is is what a person uses: a rail waist high round the deck
  (3.5 studs), rungs up the columns a stud and a quarter apart, rows of bolts still one pixel. Counts written in pixels for lines
  (`flute < 2`, the flywheel's holes) had to be given a size in the world, or they were hairlines.
- **Told from the event's at a glance**: a red orange body and amber fuel for its yellow and cyan. The `yellow` ramp is the body's (the
  kit's name); stripes and rails are a ramp of their own, `hazard`.
- **Fuel is painted deeper than it shows**: lit, it is the map and about half as much again, so a ramp at the accent's own
  amber came out lemon.
- 1,670 triangles in 19 parts with the post (82), a 256 x 752 map: eight cells a tank (`Vein1` to `Vein8`), `Lamp` the beacon and four
  floodlights, so its whole head says how it is. The ring's post (`Pylon`, `PylonLamp`) stands beside it in the file, its foot at its
  `Joint`; the game stands twelve.
- `check.py`: 17 lines, the Gem Drill's own kinds (legs on their pins, columns through the crown, stripes that run one way).

## 113. The Bog Roots again: a root is a hand the sap is pumped into, painted in pixels (2026-12-16: round 1 and its lean pass, uploaded and in the Game and Lobby places; not playtested)

Section 70's two roots (Big Bite's) in the Spitter Pod's pixel look (section 111). `BogRoot/pixel/`: `bog_root.py` (the shape),
`root_pixel.py` (the paint and the files), `unseen.py`, `game_views.py` (ror, before and after). `../root.py` is imported, untouched.

```sh
cd Assets/models/Abilities/BogRoot
python3 pixel/root_pixel.py preview [sheet ...]   # BogRootPixelCrook, BogRootPixelClaw, BogRootsPixel.bbmodel, one 128 x 128 map and its glow
python3 pixel/unseen.py; python3 pixel/game_views.py
```

- **The shape**: an arm of bark ending in a knuckle with three talons, a vein of sap up it with blisters standing in it, a crest of
  thorns, leaves, and on the Crook a vine with a plum bud. Crook 181 triangles (the flat one 159), Claw 104 (77). Same foot, origin, hook
  and hold, and each still hides under the floor at `biteFx`'s `ROOT_UNDER` / `CLAW_UNDER`, so the game's code needs no change.
- **Every side of a bent, tapering bar can be one flat quad**: each ring is the last one seen from a point on the stretch's own line
  (`Arm`). Rings turned on each other make every side two triangles and the paint two grids; the twist is in the painted grain.
- **`skeleton.hull` rounds to 1e-6 and asks its flats to 1e-6**: a true quad can come out as two faces over each other. Its eps is
  2e-5 here (as in the relics' kit).
- **Paint a bar by how far along and how far round it a pixel is**, so grain, vein and moss run on over its edges. A vein dark on both
  sides was a ladder: one dark lip, the other only shade. Moss kept 2.6 pixels off the sap, or the two greens are one.
- **Browns are painted greyer than they should look**: the first bark was right offline and loud orange under the game's grading.
- **"This is the most optimized it can be?": 196 / 113 to 181 / 104**, though nothing was unseen. A talon has three sides, its ridge
  up, for four; the vine one bend for two. Ask of every bar, before the first showing, whether its fourth side does anything.
  The round before is in `versions/round1/`.
- **The game step**: `SpitterPod/anim/build_props.py -- <fbx folder> roots` (it keeps the seed's entry), then `upload.py`,
  `build_model.luau` (`Pixelated`, a white glow of 1) and `put_model.py`, whose save can hang: save the place through the MCP. The
  films' rig wears them (`effects/bog/make_bog_rig.py`). Big Bite's picture has no roots in it since its round 6: not drawn again.
- Open: the AFK place was not open: `put_model.py afk`. The Crook's bark passes 0.37 studs into the body for a moment as it screws
  up (the flat one 0.20). The worn Spitter Shoulders still wear the flat look.

## 114. The Corpse Lance's spikes again: each bone broken its own way, the soul burning out of the break (2026-12-16, round 2: uploaded and in the Game, Lobby and AFK places' file)

The user: "Remake the Corpse Lance Spikes with the new texture style of the models". `BoneSpike/pixel/`: `spikes.py` (the
shapes, on the skeleton's kit; `../spike.py`, the flat set, is untouched), `spike_pixel.py` (paint and files),
`spike_views.py`, `game_views.py` (ror, before and after), `lean.py`.

```sh
cd Assets/models/Abilities/BoneSpike
python3 pixel/spike_pixel.py preview [name ...]  # BoneSpikesPixel.bbmodel, tex/ (256 x 144), pixel/rig.json, preview/pixel/
python3 pixel/lean.py; python3 pixel/game_views.py; python3 ../../../../tools/models/check.py BoneSpikesPixel.bbmodel -v
```

- **Five outlines, one idea**: Lance (a harpoon with a soul shard in its blade), Tusk (a tooth torn out with its socket, soul
  thorns down its curve), Femur (the hip's ball, the far end snapped in splinters round the marrow), Spine (vertebrae on a
  cord of soul that shows between them), Fork (horns bowed round a crystal). The break looks to +z: up in flight, toward the
  caster while it hangs. Names, axes and bones are the game's; the fourth chip is soul now.
- **115, 127, 155, 147 and 138 triangles with the four chips**: 682 in all, the flat set 824. "This is the most optimized it can
  be?" (asked after round 1, at 824 with no face unseen): it was not. What the unseen-face survey cannot find is a triangle that
  is seen and earns nothing, so **list each block's triangles beside the pixels of it that show** (8 for 9 pixels of a small
  crystal's seat). Went: every crystal's ring in its seat (it grows from a point sunk 0.8 of its swell under it: sunk less, it
  balances on its tip), chips of 8 faces made 6 and 4, the Tusk's and the horns' rings under a pixel off the line between their
  neighbours. About 1% of a picture differs. **Put back: the hip ball's fourth ring** (on three it was a hammer's head). A chip of
  four faces needs its two long edges square to each other, or it is nothing edge on. Round 1 is in `versions/round1/`.
- **Painted at 9.2 a unit**: `corpseLanceFx` draws a spike 1.15 times its file, so that is 8 a stud in the game.
- **Look at the silhouette before the paint**: the first Femur (two round knobs behind, a slit point) read as something else.
- **A bent or tapering bar stays in flat facets** if each ring is laid where the last ring's facet planes cut its plane
  (`flat_ring`): no side breaks into two triangles of paint.
- **The kit's `hull` draws a turned block's faces two and three times** (its 1e-6 against points rounded to 6 decimals): the
  ball was 65 triangles for 44, lying in each other. `spikes.py` runs it at 1e-4 and `doubled` fails the build on any. The
  other models on the kit were not checked for it.
- **Light from a soul piece is measured to points on it that are out of the bone**: by a block's planes it ran on past a
  point to the spike's end, and from a buried foot it shone through the shell.
- **Bone facets are tones 1 to 3, the soul its own blue (3)**: under the game's grading darker bone burns orange and a paler
  crystal goes to ice.
- **In the game (the user: "just upload them")**: Model 82938610517976, maps 101750204093140 (colour) and 91639769149200 (glow),
  `Pixelated`, glow 1.4 in 140, 164, 255 as the hand's. `spike_pixel.py` writes `pixel/local/game.json` and `Lich/export.py` and
  `rigs.py` read it (never the painter itself: its kit changes the skeleton's as it loads); the piles keep `Bone`. The rest of
  `lich_models.rbxm` is as it was, part for part. `corpseLanceFx` needed no change; it was filmed with the new models
  (`Assets/effects/lich/preview_abilities.sh lance_slow`). The ability's picture is made from them too (`pictures.py`'s
  `corpse_lance`, atlas page 7). Seen in Studio's Game and Lobby places after Rojo's sync: 25 parts, none blank, both maps load.
  Not playtested.

## 115. The Doom skull again: the gem skull in pixels, its mouth alight (section 47's remade): round 2 and its lean pass, uploaded and in the Game and Lobby places (2026-12-16)

The user: "Remake the Doom Skull with the new texture style of the models". `DoomSkull/pixel/doom_pixel.py [preview]`
(shape, paint, files; imports `../doom.py`, the flat one), `pixel/game_views.py` (ror, before and after;
`JAW=24` open). `DoomSkullPixel.bbmodel`, 417 triangles for 703, the same six bones, a 128 x 128 map. Rounds 1 and 2 are in `versions/`.

- **Round 1 was sent back ("The shape of the skull is pretty strange")**: its proportions were made up. A jaw as wide
  as the cheeks with a narrow chin stuck on its front, cheekbones as bars, no height of face between nose and teeth, a
  forehead in one straight slope. **Measure the outline off the model's picture first** (the icon's half widths by height:
  2.19 at the crown, 1.95 at the cheekbone, 1.53 at the teeth, 1.2 at the jaw's corner, then a short point), and lay the two
  side by side from the front; then look at it from the side, where the picture says nothing: the dome's walls at 30 degrees,
  not 46, stand the forehead up.
- **Painted at 6 a unit**: `doomFx` draws it at 0.62 of its body's height, 0.41 of the file over a mummy to 1.5 over a boss.
- **The face is few big convex blocks** (cheekbone with a ridge, post, arch, lip): the old relief broke it into slivers
  under two pixels. Thirteen sliver teeth became nine fangs (six over three, the canines longest).
- **The jaw's arms go up into the braincase** (they ended in the air behind the cheeks); one wall at the back of the mouth,
  the jaw's, stays over the lip's foot at any opening, so there is no daylight, and the throat's light is painted on it.
- **Rows follow each facet's own edges** (`own_frame`): level rows gave every rim a saw. A rim whose edge does not run along them is laid so that it does (section 135), not left undrawn.
- **Violet is drawn bluer than it should look** (tone 3 `#7c55fb`): the game's grading turns a lit violet pink.
- **A posed picture wears the rest pose's paint**: built posed, it was painted again and showed a map no file has.
- **The lean pass (483 to 417, the look unchanged)**: a convex block is 2V - 4 triangles however flat its facets, so only a
  CORNER taken out saves anything (a ring of them round the braincase, a third of a pixel off its line: 16). Then
  `pixel/landed.py` throws rays at each bone's piece ALONE (the pieces fly apart as it bursts) and what under one look in
  12,000 lands on goes (`BURIED`, 34). Looked at and not taken: the fangs' belly ring (54), which left needles.
- **In the game**: Model 102898480040998 (`Lich/README.md`); the Jaw's pivot is (0, 5.08, 0.3). Not seen in a match. The
  passive's card (`passive_scene_doom`) is drawn from it since the same night (`Assets/ui/classes/cards/harness.py`, then
  `Assets/ui/rendered/live/capture.py Passive:Doom` and `build.py --upload`: Pictures16, Image 121447225157294). The old
  `passive_doom` picture still shows the flat skull, drawn only if a place lacked the model.

## 116. The Giant Pod again: the giant's fourth mouth is its bulb, painted in pixels (section 72's remade, with Big Bite's head): its lean pass, uploaded and in the Game and Lobby places (2026-12-16)

The user: "Remake the Giant pod models with the new texture style ... Make sure the ultimate looks even stronger than the 4th level
of the spitter". `GiantPod/pixel/`: `giant_shape.py` (the shape), `giant_pixel.py` (the paint and the files), `unseen.py`,
`lean.py` (the corners that do nothing), `anim/` (Animations.md 50, round 2), `game_views.py` (ror, before and after). `../giant.py` is imported, untouched.

```sh
cd Assets/models/Abilities/GiantPod
python3 pixel/giant_pixel.py preview [sheet ...]   # GiantPodPixel.bbmodel (overgrown, 512 x 560), GiantPodPixelHead.bbmodel (plum, 256 x 672)
python3 pixel/unseen.py; python3 pixel/lean.py [head]; python3 pixel/game_views.py; python3 pixel/anim/giant_motion.py measure
```

- **A level is a mouth more (section 111), so the giant has the one the Devourer has not**: its bulb is split in a grin at the floor,
  wider than a player is tall, a lip on a bone each (`Maw_U`, `Maw_D`, new, on Root). The vines end in the Devourer's toothed flowers,
  the hood's ribs run to the heart on its back (what its owner sees), antlers of three points, roots that end in three talons.
- Plant 1,666 triangles on 23 bones (was 1,460 on 21), the head alone 771 on 10. The 21 bones keep names, parents and joints.
- **The head has a map of its own at 10.4 pixels a stud**: the game draws it 1.3 times, so it comes out at 8 (section 90).
- **A grin is told by its lines, not its glow**: filled with sap it was a lit grille. Corners up, the upper lip dipping in the middle,
  a dark throat with the sap low in it, pale fangs of uneven length.
- **Teeth are painted a tone lighter than thorns**: the game's grading turns the overgrown gold to orange, and they were lost on the sap.
- **Sap over a big area goes one flat yellow in the game**: three steps (tone 6, 5, 3), the bright one only a third of the width.
- What the marks are at this size: a rib five pixels and branching, a ring two with its lit edge, nothing a single pixel wide but edges.
- **The lean pass ("Make sure its optimized before", asked before the upload)**: 1,774 to 1,666 and 789 to 771. `lean.py` lists the
  corners whose taking out moves a surface under 1.6 pixels: a petal's back ridge ends at its first station, a sepal, a leaf and a root
  each lost a stretch. **A corner it lists is not always idle**: the beak's waist stood 1.4 pixels off the line and without it the hook
  and the nostrils were gone, so its 12 triangles went back.
  **A picture and its mirror image share one place on the map** (`giant_pixel.py`'s `pack`): the left and the right were stored twice. The
  maps are about a third smaller with the paint as it was. Any kit that mirrors its paint can take it.
- **In the game**: `SpitterPod/upload.py`, `build_model.luau` (`Pixelated`, a white glow of 1.4, the head's 1), `put_model.py`; `BogCore.Giant`'s
  points and `CARDS` from `pixel/anim/clips.json` and `cards.py`: copy them again when the shape changes. Both ability pictures are drawn
  from it (`pictures.py`; Overgrowth's stands out of its hole so the grin shows). The AFK place still holds the flat one (its Studio was closed).

## 117. A mirror ball that opens on the drop: every mirror a facet, gems in swirls, a belt of lamps over a drum of light (admin abuse's disco): round 1, uploaded and in the Lobby and AFK places (2026-12-17)

`Assets/models/Events/DiscoBall/disco_ball.py`, on the satellite's build (section 103), after the admin panel's own DISCO picture.

```sh
cd Assets/models/Events/DiscoBall
python3 disco_ball.py preview; python3 unseen.py faces      # DiscoBall.bbmodel, tex/, rig.json, preview/; the lean lists
python3 export_disco_ball.py && TO_FBX_EXPORT=$PWD/export_disco_ball blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_disco_ball.py --go     # ball_ids.json; then tools/uimatt/strip.py, build_disco_ball.luau [local], put_disco_ball.py lobby afk
```

- **1,086 triangles, 4 bones (`Root`, `Top`, `Belt`, `Bottom`), 21 MeshParts, a 128 x 64 map** at 8 a stud; 8.2 studs across, 10 tall.
- **It opens downward**: the top half stays on the cap, the belt slides off it and the bottom half off the belt, the drum inside never
  leaving either, so all of it is seen to hang.
- **A round thing of facets is painted a facet at a time on the facet's own edges** (`Picture`): on the kit's level grid, the joints of
  mirrors that narrow toward the pole ran down in steps. The picture is a rectangle laid corner to corner; its pixels lean 8 degrees at most.
- **The ball's size makes the mirror's**: a side a hair under 8 pixels, 20 round, 18 degrees a row, so a mirror is a stud square at the belt.
- A ring painted on a square grid over a many-sided flat 50 pixels across is a saw. Here those flats are one tone; where a ring is wanted, the flat is fanned from its middle (section 135).

## 118. The same box a fifth time: a dragon's chest, crimson scales in obsidian, two wings, a crest of horn and an ember in a gold cage for its lock (the Mythic Chest): in Blockbench, round 2 (its wings remade to fold as the Gargoyle's), not uploaded (2026-12-17)

The chests' fifth and rarest (PlanEvents.md section 12's "a Mythic boss chest as a fifth (the rarity colours go to
red)"), from "study the other chests. This should be better than the others". `Assets/models/Events/MythicChest/mythic.py`
builds it and paints it in pixels, copying the Legendary's file (section 83); nothing else reads it yet (`ChestsCore`
has four grades).

```sh
cd Assets/models/Events/MythicChest
python3 mythic.py            # MythicChest.bbmodel, tex/, rig.json (16 bones, the poses, the wings' joints and poses); the
                             # kit's checks, the lock's swing, and every chest pose with every wing pose (check_wings)
python3 mythic.py preview    # and preview/*.png: hero, views, open, poses, wingposes, socket, above_below, lock, crest,
                             # wing, feet, lid, loot, velvet, compare (beside the other four), match (30 and 60 studs)
python3 unseen.py            # section 72's survey (about 12 minutes)
python3 ../../../../tools/models/check.py MythicChest.bbmodel -v   # 0 to look at; MythicChest.allow has what it lets off
```

- **What it is**: the Wooden Chest's box at `SIZE` 1.85, on the same six bones, pivots and poses (`POSES` is the
  Wooden Chest's with `wings` "rest" in each), and the wings' ten bones more. Its walls, staves and lid ends are crimson
  scales (Theme's Mythic red, tone 3 of `SCALE`): the rarity's colour is its skin where the other four wear theirs on
  their frames. Every frame (posts, rail, both bands, the arches, the feet, the wings' bones) is black obsidian with a
  cold sheen; every fitting gold. A **wing** off each end that folds as the Gargoyle's (below), out of an obsidian boss
  on the body's band, as tall as the chest, leaning 18 degrees out with its back turned 42 out: an arm to an elbow
  that juts forward with a horn spur out of its bend, a wrist block with a fire stone in its outer face and a horn
  thumb hooked up out of it, four fingers fanned back, each a slat ending in a claw with its blade of skin off its
  trailing side, scalloped. A **crest** of five horn spines along the strap, tallest over the top, leaning back, each
  in a fire stone let into the strap. Three horn **talons** out of each foot's cut corner. Its lock is **an ember in a
  cage**: a round cut stone of fire (a girdle of eight, a table each way) hung in four gold bars from a cap on the pin
  to a finial, clear of the bars. Open: crimson velvet with flames worked in gold thread rising from the hinge behind
  the heap, the Wooden Chest's heap with twelve Gems more set in it, the ember hung over it. 18 studs wide over its
  wings at rest (the chest itself 8.4 over its lugs), 9.9 tall to its thumbs' claws.
- **2,703 triangles, 16 bones, 66 meshes, one 256 x 416 map at 8 a stud** (after its lean pass, below): Root 600 (the
  talons 232, the feet 104, the bosses 44, the box), Lid 284 (the crest's five spines 60), Lock 282 (its four bars
  136, the ember 44), a ring 64, a wing 80 and its four fingers 54 to 56 each (a wing in all 300), Loot 809 (the heap
  and coins 414, seventeen Gems 395).
- **The wings, as the Gargoyle's** (Models.md 62; `wing`, `finger`, `wing_joints`; `rig.json`'s `wing_joints` and
  `wing_poses`): five bones a side. `WingL` turns at `PIVOT`, a knot in the middle of the boss, so it turns any way and
  its root never leaves the boss: it **tips** back about its normal, **sweeps** about the upright and **flaps** out
  about the line of its back (sweep, then flap, then tip). `Finger1L` (leading) to `Finger4L` **fan** on the wrist
  about the wing's normal. A positive turn opens every joint, either side. Through the wing's thickness each moving
  thing has a layer of its own (`ARM_C`, `BANDS`: the arm's innermost, the leading finger's outermost, each a pixel
  thick at least); a slat fills its band and its blade lies at the band's foot, as wide as the gap behind it wide open
  (`BLADE_WIDE`, ending on the next slat's leading half), so a blade passes over every finger behind it at any angle.
  The wrist is a block through every layer: every slat and blade starts inside it, and a slat's root end and the arm's
  knot end are left out (`root_end`: inside the next bone's block at every turn). `WING_POSES`: rest, folded (laid back
  along the chest's end, the fan drawn in), spread (out, wide open), raised (the top of a beat) and beat (its foot, out
  and down); every chest pose was built with each and nothing crosses (`check_wings`, 20 builds).
  `preview/wingposes.png` draws them.
- **The survey** (`unseen.py`): no hole, and 99 drawn triangles no game camera sees: the talons' undersides on the
  floor 70, the feet's soles 12, the rail's underside 6, the lid hinge leaves' edges 4, a ring's bar in its lug 2 each,
  the strap's foot 2, a sliver of one blade 1. All open to the air, so all kept (section 77).
- **What says MYTHIC from 60 studs** (`preview/match.png`, `compare.png`): red where the others are brown, black, pink
  and gold, the two wings on its outline (no other chest is wider than its box), the crest, and the ember, the
  brightest light on any chest.
- **Each rarity's own second material and shapes** (sections 82, 83): the Mythic's are obsidian and dragon horn,
  wings, a crest, talons and a caged ember.

### What its first build taught

- **A wing that stands in the chest's end plane is a stick from the far three-quarter**: turned 30 degrees off the
  back, the far wing showed edge on in the hero shot. At 52 the membrane faces the front enough to read from both
  three-quarters and dead ahead.
- **Scales at six by three pixels are a checkerboard**, and a scallop four pixels wide on a six-pixel scale reads as
  bricks: eight by four, a U a tone down with its middle two down, and a sheen on its top.
- **Flames on a lid's lining rise from the hinge**: drawn from the front edge (where the lock lies), they hang down
  like drips once the lid is open.
- **Fingers out of one wrist each take their own thickness** (the Gargoyle's rule, section 62): at one size their faces
  lay in one plane where they cross. Out of one knuckle block, square to the wing, so its pixels run with it; the skin
  starts in it (short of it, it stood half a pixel off).
- **What is flat in a tilted wing is painted in the wing's own plane** (`plane`, a frame of (back, up, through)), the
  right one the left's in a mirror: on the bone's level grid its pixels ran across the edges (`check.py` diagonal).
- **A cage's bar runs on its own curve into the cap and the finial**: turned in to their middle, the bend at the cap
  opened a hole `check.py` found. Its bars are stacks with a `foot`, so their pictures run along them. Four stretches
  read as five did (32 triangles fewer, `preview` compared).
- **Two talons mirrored about the diagonal can share a face's plane** (the kit's flicker): the third is 0.94 of the
  first. **A talon under the rail** stands below the foot's top, or it is under a pixel off the rail and the post.
- **A foot's top is square where a post stands in it**: cut as its sole, the posts' feet stood out of the cut (36
  triangles drawn for nothing, the survey).
- **A spine's root goes through the strap into the stave**: sunk in the strap alone it stood under a pixel off the
  stave below.
- **Blockbench focuses the tab already open for a path** instead of opening a second: a round is loaded from a copy at
  another path (`MythicChest round 1`).
- Not done: the export, the upload, a fifth grade in `ChestsCore` (and `RelicsCore.CHEST_ODDS`, `PRICE_GRADE`,
  `OPENS`, `BOSS_SHARES`, `BOSS_PAY`), its sounds and effects. Its clips are made and filmed (Animations.md 66), not uploaded or wired.

### What the user sent back (round 1, their words), and round 2

"I think the wings are too tiny compared to the chest itself and I can see them going out of the socket" (a close-up:
the arm's bar running down through the boss and out of its foot, the skin into the boss), "They should be prepared to
be moved like the gargoyle wings cosmetic and the gargoyle wings of the gargoyle statue".

- **A wing on a chest is as big as the chest**: round 1's rose half the chest's height over the lid and read as a
  trim. The wrist now stands a chest's height over its boss and the fan reaches as far back.
- **A joint's root is a knot in the middle of what it turns in**: the arm started a stretch below the boss's middle and
  its bar ran out of the boss's foot; the skin ran into the boss. Now the arm's first ring is a small knot at the pivot
  (inside the boss at any turn), the arm leaves the boss through one face, and the arm's skin starts outside it
  (`preview/socket.png`, from every side and below, at rest and at a beat's foot).
- **A wing that is to move is the Gargoyle's fan of rigid pieces** (Models.md 62): a bone a finger, a layer a finger,
  blades as wide as their gap wide open. Round 1's three fingers and their skin were one bone and could only turn as a
  sheet.
- **On a chest, what stops a wing tipping forward is the lid**: the elbow juts forward and comes over the arch at a few
  degrees (the Gargoyle's is stopped by the player's arm), so a fold lies BACK along the chest's end.
- **A wing on a chest beats by flapping about the line of its back**, a third turn the Gargoyle's did not need: its
  wing lies in the back's plane, where a turn about the normal is the beat; a chest's faces out, where the same turn
  only tips it forward or back (the first "raised" read as leaning back).
- **Name each finger's pieces with its number**: four "Wing Blade L"s in four bones are one name to `check.py`, which
  mixed their lines.
- **A blade is one picture laid along its finger** (the Gargoyle's `plate_pictures`; here the blade's blocks in
  `ONE_PICTURE` with a frame along the finger): a picture a stretch on the wing's own grid ran across the fan's edges.
- **A layer a pixel thick at least**: the last finger's, at half a pixel, held its claw 0.3 px deep.
- **A bar's end inside another bone's block is left out by hand** (`root_end`): the build's cull asks only its own
  bone, so the slats' ends in the wrist and the arm's knot in the boss were drawn (20 triangles).

### "Good, this is the most optimized it can be?" (the user, on round 2)

Every drawn face asked two things (`scratchpad lean.py`, the Legendary's method, section 83): its share in the open
(sampled, every other block asked) and how wide it is in pixels. Round 2 had 124 triangles of strips (under a tenth in
the open) and 252 under half a pixel across. Then the dearest pieces were each tried simpler and drawn beside the
picked one close up (feet, wings, hero):

- **Taken** (2,845 to 2,703): the talons seated just inside the foot's cut, three stretches for four (76 fewer; a
  stretch buried in the foot was 36 triangles of strips, now 10); each blade three stretches along its hem for four
  (64 fewer; the scallop reads the same).
- **Tried and left**: a finger's claw as one point from inside the slat (64 fewer): as wide as the slat lets its root
  be, it read as a thin dark needle where the picked one is a pale hook; it is the wing's tip.
- **Left as they are**: the strips that remain are the hinges' and the lock's pins in the seam, the bands round them
  and the shared heap and set Gems, the same as the Legendary's (section 83 kept them: the user's fittings, the game's
  heap); under half a pixel, the blades' rims (each closes its blade: a face open to the air stays) and the claws'
  points. The rings (64 each) and the ember's cage (four bars of four stretches, section 118's first pass) as before.

## 119. Twelve abilities as miniatures in the trader robot's vase (the stall's one-use abilities): round 1, in Blockbench, not uploaded (2026-12-18)

`Assets/models/TraderRobot/goods/abilities.py` (`preview`, `survey`, a name for one), beside the upgrades' `goods.py`,
whose vase, kit and previews it imports (PlanMonetization.md section 8). Every class ability but the ultimates, each the
thing its icon shows: the Decoy waving, the Foam Cannon, the heart potion, the Cauldron on its logs, the Gargoyle's
statue folded (Stone Ward) and with its wings thrown wide and cracks of its light (Shatter), the Minotaur's horns as
the bull's U, the Double Axe in the ghost's orange, three of the Lich's bone lances, the Lich's hand, Big Bite's head
mouth open and the Spitter Pod planted. 128 to 690 triangles (the upgrades are 100 to 314), 8 a stud, each its own map;
`abilities/Abilities.bbmodel` is every one in the vase, as the file is and tinted by its class, and the Blockbench tab
`Abilities`. Its glass is tinted by the ability's class where an upgrade's is by its rarity (`CLASS_TINTS`, a guess).

- **A miniature is its source's shapes measured off its file and drawn again on the relics' kit**, never the source
  scaled down: about 14 pixels tall at 8 a stud, a face holds one mark (the doll's smile, the statue's eyes on the row
  over its snout), and a creature's head gets bigger than its body would give it, or there is no face to paint.
- **What is joined is the kit's rule (0.4 px), the checker's `shallow` is 0.3 of what is drawn**: a bar one pixel
  thick cannot hold anything 0.4 deep along its side, so a claw sits in a fingertip made wider for it, and a finger in
  a knuckle (its `.allow` says why where the checker still counts the knuckle's wall).
- **Two of one class's abilities from one model differ by its pose and its light** (Stone Ward folded and calm, Shatter
  spread and cracked), never by its colour.

**Replaced the same day by the whole icons** (the user's: "I thought you were gonna make the exact same icons, why tiny
versions?", then "go with that style, but make them occupy the entire space inside the container, only leaving a
padding"): `TraderRobot/goods/icon_models.py` puts each ability's whole icon scene (pictures.py: the thing, its light,
its broken floor, its spikes) in the vase, turned to face the stand's front as its icon faces the eye, as big as the
glass's inside holds with 0.8 px left to its eight walls (their cut corners too), its cap and (a scene with no floor)
the light ring. 490 to 2,111 triangles each; its paint shrinks with it (the Doomsday guard about 112 pixels a stud).
**A good in a vase is exempt from the one pixel size** and its triangles are cheap: the stall stands only at the rest,
against a crowd of several hundred 1,000-triangle bodies. `abilities.py`'s miniatures stay as the BEFORE of its sheets.

**Their lean pass** (`icon_models.py lean`, the user's "make sure it's the most optimized it can be", 2026-12-18): 13,984
triangles to 13,501. A survey draws each scene's triangles as numbers from 396 views round its vase (three distances,
nine heights from just over the stand's top to overhead, the vase's foot, light ring and cap in the way, the glass not),
the scene about 500 pixels tall, twice what a player at the stand sees; 361 triangles no view saw and 97 under 2 pixels
in every view went, and drawn whole and lean from 16 sides inside the vase at most 2 pixels differ. **Nothing else comes
off without a loss**: every flat is already one quad (joining flat neighbours of one picture and one mapping saves
none), the source models had their own lean passes, and every texture is a texel a painted pixel (none is drawn in
blocks a smaller copy would keep). About 1,000,000 texels in all, 700,000 under a triangle and 4% the same picture twice:
packed by what each triangle uses (see the export below).

**Into the game** (2026-12-18), on the relics' route:

```sh
cd Assets/models/TraderRobot/goods
python3 export_icons.py        # export/: a static mesh a scene (no bones: the pose is in its corners), the sheets, manifest
TO_FBX_EXPORT=$PWD/export blender -b --factory-startup --python ../../Abilities/Witch/to_fbx.py
python3 upload_icons.py --go   # the FBX and each sheet with its glow mask (ids in goods_ids.json)
cd -; python3 tools/uimatt/strip.py Assets/models/TraderRobot/goods/export/AbilityGoods/upload.rbxm \
    Assets/models/TraderRobot/goods/export/AbilityGoods/upload_stripped.rbxm Tags
lune run Assets/models/TraderRobot/goods/build_icons.luau [local]   # goods.rbxm (or goods_local.rbxmx for ror)
python3 Assets/models/TraderRobot/goods/put_icons.py              # ReplicatedStorage.Models.AbilityGoods, Game place
```

- **Roblox draws one side of a face; the pictures drew both, and their kit sorts a quad's corners round its middle
  without minding which way.** So the export draws every triangle from the survey's views and counts its pixels on each
  side: 2,593 seen only from behind were turned round, 539 seen from both sides written twice (all open or flat: the
  ribbons and trails, the pools, the plant's leaves, and the insides of models the icons cut open, the horns' roots and
  the hand's and Big Bite's bases). 14,040 triangles in all; ror drew each whole from four sides, one-sided.
- **The paint is the picture's grading with none of its light** (kit.Look at k = 1): the game lights it. What the
  picture lights (its glow mask; an effect drawn `whole`) is the emissive twin, at the relics' 0.6.
- **Each triangle takes only the island of its picture it covers, and a scene stays on one sheet**: two sheets, 1024 x
  1024 and 1024 x 608 (Roblox keeps no image over 1024), a scene tried on every sheet before a new one is started (the
  first packer gave a scene that spilled a sheet of its own: eight sheets).
- **Each MeshPart's CFrame is its place in its vase**: its middle over the Capsule's foot, so a vase at `foot` shows it
  at `foot * part.CFrame`. Model 113073403321886; sheets 75294658268468 and 91866752311324, their glow masks
  71253259896285 and 102968021831706. Not yet in any stall (the stall is not built).

## 120. The lean pass: every mummy at about 560 triangles and under 1,000 vertices, for a crowd of 740 (C): uploaded and in the Game and Lobby places (2026-12-18)

Asked for after Survive a Million Monkeys was measured at ~740 bodies drawing ~550-600 triangles each
(performance/crowd-740-2026-12-18): "make some versions without that much vertices", then "go with C as it is and do
the pass on every model". The choice was made on `preview/lean_design.png`, `lean_pick.png`, `lean_soft.png` and
`lean_further.png`; every model before and after is in `preview/lean_pass/` (sheets 1 to 4); what went before is in
`versions/pre_lean_2026-12-18/` (models with their clips, rigs, maps, FBXs, `ids.json` and the generator modules).

```sh
cd Assets/models/Enemies/Mummy
MUMMY_DESIGN=<design> python3 mummy.py && MUMMY_DESIGN=<design> python3 mummy_clips.py bb   # C is the default (MUMMY_LEAN=none: as before)
MUMMY_DESIGN=<design> blender -b --factory-startup --python export.py                       # soft normals on by default for a lean build
MUMMY_FORM=banner MUMMY_ALONE=1 blender -b --factory-startup --python export_standard.py
```

| Model | Triangles before | C | Vertices in Studio before | C |
| --- | --- | --- | --- | --- |
| Mummy (and Gem, Gold) | 948 | 560 | 2,506 | 970 |
| Mummy2 / 3 / 4 / 5 | 838 / 914 / 848 / 856 | 506 / 566 / 524 / 492 | ~2,200-2,350 | 898-977 |
| Guard, Embalmer, Priest | 930, 930, 980 | 582, 596, 603 | ~2,400-2,550 | 1,003-1,105 |
| Cat, Croc, Ushabti, Falcon | 618, 935, 632, 854 | 450, 609, 352, 566 | 1,626-2,376 | 659-1,168 |
| Colossus, Fossil (heads kept) | 1,031, 1,074 | 891, 914 | 2,782, 2,865 | 1,640, 1,435 |
| Standard | 152 | 144 | | |

- **A third of every mummy's vertices were an export fault**, not the model: `export.py` handed Blender each face cut
  into a fan of triangles, Blender gave each triangle its own normal a few millionths off its neighbour's, and
  Roblox kept every corner of every triangle apart (2,506 for faces with 1,700 corners). Every corner of a face now
  carries the face's own normal, worked out once (`export.py`, `export_standard.py`; `[FBX] ... vertices as Roblox
  keeps them` prints the count). **Any other kit that fans faces before Blender has the same fault**: check it the
  same way (unique place, normal and UV in the FBX read back) before cutting a model.
- **C is three things** (`mummy.py`'s `LEANS["c"]`, the default; `MUMMY_LEAN=none` builds every model as it was):
  - **The round head halved** (`HALF`): flats of four pixels where they were two, so the paint stays whole pixels.
    The 16-sided head is eight (9.66 across where it was 10), the AoE's 20 ten. The Fast's 12 stay (six would be a
    hexagon), and so do the giants' 32 (halved, the Colossus's chin covered its beard's top; a few minibosses on a
    budget of their own). Every piece is still written in the old flats: `plate` halves a plate round the front
    (5 -> 3, 3 -> 1, 7 -> 3) and resamples its rows so a brow still ends where its band begins, `band_round` turns a
    band's plates into the new flats (a new flat k is old 2k with half of each neighbour, so runs that met still meet;
    an even run is split into odd ones, "L" the end toward the higher flats), `on_flat` halves a flat's index,
    `column` counts pixels along a flat, and an eye strip that filled its slot gains dark columns to the new slot.
  - **Square edges** (`bevels` returns no cuts): a limb keeps only the upright cuts on its side toward the body's
    middle, a pixel across (as many more on a bigger body as its parts are), and its foot's cut on that side, or its
    walls would lie in one plane with the torso's clothes and flicker.
  - **Soft normals** (`export.py`'s `MUMMY_SOFT`, 1 for a lean build): each corner's normal is its piece's faces'
    average where they meet at under 50 degrees, so the octagon and the crown's steps shade round while a box's
    edges stay sharp. It costs no vertex (fewer: neighbours whose paint runs on share corners). Blockbench and
    `bbrender` draw flat shading; it is seen in Blender from the FBX (`render_fbx.py`-style) or in Roblox.
- **What the pass broke and how it was found** (each by eye on the sheets, none by a checker):
  - The brow on the octagon rose 0.2 of its 0.4 to the band beside it: a hole at each corner of the head band
    (seen by the user in Blockbench). Now `plate`'s resampling. `check.py` read the same before and after.
  - The eyes spread to the slot's corners: `column` counted 2 pixels a flat.
  - The Ushabti's lappets left from 112.5 degrees (behind the head): their angle was `STEP * 2.5`, the brow's end in
    old flats; now `STEP * face_sides() / 2`.
  - The pharaoh's and the Ushabti's headcloth tops were striped: their slope sits at the painter's "flat" line, and
    a top at a fixed reach over a narrower head tipped it over. The top comes in as far as the head's wall does.
- **Checks**: every build check; `check.py` on all seventeen against their backups (the same lines or fewer, but the
  belly's paint, 8% asymmetric on the basic's three, and Mummy4's wraps "flipped"; `MummyColossus.allow` and
  `MummyFossil.allow` hold the torso's square corner flush on the right arm, looked at close); `thin.py` and the
  camera survey on the basic's three choices (nothing unseen); the clips' floor in the shared clips (the limit now
  scales with the body's size, never under R6's 0.12: the AoE's toe dips 0.143 of its 0.15). The clips written back
  into each `.bbmodel` (`mummy_clips.py bb`) differ from the uploaded ones by up to 0.02 studs (they read the mesh's
  feet): the clips were not uploaded again.
- **Uploaded** (`upload.py --go`, the old ids under "2026-12-18 the lean pass" in `fbx/ids_replaced.json`), built by
  `place_build.py` into the Game place (saved v2125, the standard swapped by hand: same size and socket) and the Lobby
  (saved v2764; `place_build.py lobby` adds the Gem and Gold colourways, which the Lobby never had: taken out again).
  **Not done**: the AFK place (not open in a Studio), a look at the bodies in a running match (Studio's window was not
  on show), the Index's pictures (captured from the old meshes), the phone bench of the crowd with these meshes.

### Shared corners: the same mummies with 8 to 18% fewer vertices, nothing redrawn (2026-12-22): uploaded, in the Game and Lobby places

Asked for after the Infested Miners' lean pass showed it. The triangles were lean already; vertices were lost to the map's layout and the export.
Roblox keeps one vertex for each (place, normal, uv), so a corner two faces share is one only if all three match.

- **`share.py` packs the map** (in the place of `pod.py`'s `pack`; `MUMMY_APART=1` for the old one): neighbouring flats are laid side by side, or
  folded onto their mirror, whole pixels apart, and a face of one tone gets its corners on the line between its tone's square and its neighbour's.
  A join is refused if any face would show other paint. `splits.py` counts what paint alone keeps apart.
- **One softened normal a rounded corner** (`share.soften`): each face averaging only its own neighbours gave flats side by side two normals.
- **The normals are written as they are** (`export.py`, the `custom_normal` attribute): `normals_split_custom_set` packs them into 16 bits a corner
  and split shared corners again (893 in Roblox for a file of 859; 868 now). `fbx_count.py` counts the file itself, Blender's importer does not.
- **`sky.py`** finds the faces no line of sight reaches in any pose, in a minute (`unseen.py` takes ten). **`same.py` old new out.png** proves the look
  held: under 0.015% of the pixels wrong on all sixteen.
- Vertices in Roblox (`EditableMesh`), before and after: Mummy (Gold, Gem) 970, 868; Mummy2 914, 838; 3 977, 889; 4 972, 890; 5 898, 798; Cat 770, 674;
  Croc 1,168, 1,017; Ushabti 659, 584; Guard 1,003, 900; Embalmer 1,054, 940; Priest 1,105, 963; Falcon 1,133, 939; Fossil 1,435, 1,183; Colossus
  1,640, 1,372. Gold and Gem still wear the basic's own mesh (their layouts came out the same: check it if their paint changes).
- Before it: `versions/pre_share_2026-12-22/`; the old ids in `fbx/ids_replaced.json`. **Not done**: the AFK place, the standard (276, flat shaded),
  `Models.Bench.Mummy4Perf` in the Game place (a bench's own copy of the old mesh), a look in a running match.

## 121. The T-Rex as a fossil heap in the Fossil Dig's pit, the prop his Rebuild starts from: uploaded and in the Game place (2026-12-18)

Asked for as "the trex model without the green inside it so it can be used as fossiles in the center of the map Fossil
Dig", then, round by round: no bones ("it will not be animated and we need it to be performant"), lying "mostly like
the b image" (the pose his Death ends in), the green back in another colour so the crystal "starts dimmed out and then
lights slowly up because of the kills", and one map for it, white, driven in the game ("Why not make it white and change
it with the color parameter in-game and with the emissive strength?"). Then "Go on and add the model onto the game map
and remove the current one on the fossil site": Matt's `bones` in the pit are gone.

```sh
cd Assets/models/Bosses/TRex/pixel
TREX_LOOK=fossil TREX_HEAP=1 blender -b ../TRex.blend --python trex_pixel.py   # TRexFossilHeap.blend, tex/TRexPixelFossilHeap_*
blender -b TRexFossilHeap.blend --python export_heap.py                        # fbx_heap/: Bone + Crystal, the two maps
python3 upload_heap.py [--go]                                                  # fbx_heap/ids.json, the parts read back
blender -b TRexFossilHeap.blend --python fossil_glow.py -- <out> <level 0-1> [view ...]   # the crystal woken, in the pit
```

- **A prop a boss replaces is laid from the clip that replaces it, frame 0**, never from where another clip left him:
  `fossil.lay` poses the mesh on `Rebuild`'s first frame (Animations.md 16, "The Rebuild"), so the game swaps the prop
  for the boss with nothing moving (`pixel/rebuild_film.py`: every prop vertex within 0.03 studs of the boss's surface).
  His Death's end was the first try: the game's 26-bone rig carries the palm and the claws on the forearm (`cut_bones.py`),
  so its palms could never lie where the 30-bone Death dropped them; in `Rebuild` each forearm lies as one piece.
- **Static, no rig**: the pose made the mesh's own (`fossil.made_static`), the lean pass run on the whole heap as one
  piece against a floor face looking down (faces under the floor and never seen go: 3,584 to 2,799 triangles), every
  face shaded by where it looks in the pose. 1,852 bone and 945 crystal triangles against the boss's 2,986.
- **A light the game drives is one grey map and two numbers**: the crystal is its own MeshPart painted white to grey,
  its SurfaceAppearance's `Color` (dull grey 150, 160, 155 to 80, 255, 142, which times the map's 127 is the boss's
  green) and `EmissiveStrength` (0 to his 1.5) moved by the game as the boss's way fills. Writes are cheap on a static
  part outside a character (CLAUDE.md, "A glow that moves"). Never a map a level.
- **The importer turns an FBX half round** (front +Z, as the boss's rig: Animations.md 16, "Exporting"): read each
  part's mesh id, size and middle back from the uploaded Model (`upload_heap.py`) and lay them from those numbers.
- **Fitting a prop into a map is a search, not a guess**: every turn and shift tried against the pit's cells, counting
  how DEEP a point goes into a step (its own 0.3 sink into the floor counts as "inside" everywhere: 237 of 1,862 points
  at every turn, 0.31 deep at most, so it fits whole). It lies turned 36 degrees from the upload, footprint centred
  at -3.5, 13.4, 1.5, the skull toward the spawn (`tools/maps/dress/FossilDig.luau`, `HEAP`).
- **In the map**: `ServerStorage.Maps.FossilDig.Island.Dig.TRexFossil` (Bone, Crystal; non-solid; Pixelated, set by the
  dress in lune: maps go in through `import.py`, never Rojo, so the blank-box fault of section 2's "Never write a property
  into a model file by hand" does not reach them; checked after the import, no blank MeshPart). `check.py` passed, the
  Game place saved (v2134), the map before it in `Assets/models/Maps/FossilDig/backup/FossilDig-2026-12-18-before-heap.rbxm`.
- **The paint changing at the swap stays** (the user's, 2026-12-18: "leave it"): the boss wears his glow's spill on the
  bone, the prop none; the swap is made under the Rebuild's opening black.
- **Wired** (2026-12-18; Architecture.md, "The T-Rex rises out of the Fossil Dig's heap"): his stage is the `Bone`
  part's frame times `BossesCore.HEAP_ROOT` (3.429, -3.682, -1.5075), worked out from the film's centring (the boss's
  Root 2.743, 1.206 file units from the prop's middle, times the 1.25 scale, Roblox's x = -Blender's x, z = Blender's y)
  and measured in Studio: the clip's first frame on that stage puts his skull, chest, tail and a toe within 0.003 studs
  of the heap's. `Client/Utils/fossilHeap` wakes the crystal and shivers the bones (a rigid jolt of the two parts about
  the Bone part's middle: a few degrees at most would show the heap is one mesh, so 0.75 at most).

## 122. Twenty-one potions for their pictures, on the relics' kit at the Potion Flask's pixel (the Mutation Lab's recipes): round 3 passed, icons uploaded and in the index and the lab (2026-12-20)

**Remade in the relics' style (2026-12-22): `Assets/models/Potions/round5/START.md`, all 21, each vessel the potion's own name; in the game (`Assets/models/UPLOAD_ROUND5.md`: meshes too, `Models.Potions`). Below: the old ones, what each is and how the pictures get in.**

**These OLD potions' plain finish is not a reference for any model; the round 5 ones are the house style.** The way in, `icons.py` and "no mesh goes into the game" below are the old ones' too.

`Assets/models/Potions/potions.py` (docstring: the parts), one model for each recipe in `Data/Potions`, for the index's
POTIONS page, the lab and the shop's Starter Pack. Pictures only: no mesh goes into the game.

```sh
cd Assets/models/Potions
python3 potions.py [preview] [unseen joins buried] [number or name ...]   # <Name>.bbmodel, tex/, Potions.bbmodel (the shelf), preview/
AUDIT=1 python3 potions.py                                                # also lists every mark that cannot sit in its picture's middle
python3 zoom.py <out.png> <number> ...                                    # each from its picture side and its front, no glow
python3 icons.py [number or name ...]                                     # Assets/ui/rendered/potion_<name>.png, preview/icons.png
```

- **Two things tell a potion, and they never mix**: what is IN it is its recipe (two liquids layered, each its shard
  type's `Color` from `Data/Shards`, the first of `Shards` under the second, both alight); what HOLDS it is the potion
  (a vessel of its own outline and one fitting no other has: a syringe, a chalice, a padlock, a coffin). The family's
  parts are the Potion Flask's (section 27): pale glass, a cork wider at its top, wax run down it, a rope, a paper tag.
- **The pixel is the flask's, 20 a stud** (the user's pick after round 1 at the relics' 8 read low-poly beside the
  flask): the kit run at 20 by `rk.PX = tp.PX = 20`, `rk.sk.UNIT = 20`, `P.k = 2 / 20`, so a potion's numbers are units
  of two pixels and every half unit is a whole pixel. Section 90's rule is for what stands in the world or is held;
  a model that is only ever a picture takes the size of the family it is seen with. The shelf's spacing follows the
  pixel (`write_shelf`'s step 28 overlapped at 20: 56).
- **What lies ON a vessel is placed from the vessel's own outline, never a circle**: the kit's `octo` is an octagon, so
  a root wound at a circle's radius was buried at each flat's ends and stood off at its corners. `octo_r(w, deg)` is
  how far the octagon reaches toward a direction; a wound bar takes a bend at every corner it passes
  (22.62 and 67.38 degrees past each quarter) so each stretch lies along one flat, a fifth of a unit into it (Bloodroot's
  root, Bone Ward's ribs). A tag on a cone lies along the slope (`tag(..., slope=)`), its BACK given, never its middle:
  hung plumb it went into Dark Magic's cone.
- **A small thing grows out of the thing it is on at that thing's width**: a leaf starts inside the stem at the stem's
  width (two plates laid across it read as stuck on); a rod thinner than the ring it leaves goes into the ring's bar;
  a collar is the flange's own lathe at full width from the flange's top, with no glass under it; a bow's ends start
  in its knot.
- **A stone is held, never stuck on**: `setting()` stands a collar round it that goes into the wall and rises just
  over its girdle (Hex Bomb's band, King's Feast's cup). Rubies on a cup go where a jeweller puts them, on a band under
  the rim (the user's reference), never at its middle.
- **Steps on one flat thing are whole pixels**: Bounty Hunter's star (a pentagon with five points laid on it, each a
  hundredth lower than the last) and Vampire's Kiss's bat (wings a fifth of a pixel under its body) showed lines across
  one shape. The star is now five kites cut from one middle, a ridge each, every rim corner at one height.
- **A mark goes on a picture of its own parity**: an odd-wide mark on an even-wide picture stands half a pixel off
  (Vault Guard's keyhole, Trigger Storm's bolt). `AUDIT=1` lists every one.
- **House parts, by their source**: the skull is the Lich's block skull (`Abilities/BonePile/pile.py` `skull`: flat top
  with its rim cut, a brow over the face, sockets slanting to the nose with an ember low in each, a narrower jaw, fangs
  shut like a zip), never a lump with eyes painted on; the heart is the Witch's Cauldron's (a ruby standing in a heart
  of gold, straight sides and cut lobes: `make_cauldron.py`'s `BEZEL_HALF`, `RUBY_HALF` halved into units).
- **A fault the user names is looked for in every sibling** (the user's, this round): the same sinking was in Second
  Wind's wings, Undying Fury's tag, Gold Rush's coin, Vault Guard's keyplate, Iron Hide's shield and Archmage's crystal.
- **Checks**: the kit's build checks, then `tools/models/check.py` on all 21: 0 to look at each, 53 `.allow` lines
  (leaves and bow loops not mirrored on purpose, stones in settings, tags and strings off the glass). 6,364 triangles,
  166 to 642 each (Bone Ward's skull and ribs the most).
- **Icons**: `icons.py`, the relics' `icon_render.py` on a little export a potion (each wears its own map, as the
  health kit's icon, section 109), then `heads/compose.py` with `drop=1` and the liquids' glow at `HALO` 0.7.
  Uploaded (`build.py`'s `NAMES`, `Potion<Name>`, appended after the lettered loop) and named by each recipe's
  `TPotion.Icon`. Drawn white, never tinted: the index's card and stage, the lab's slots, bag, result card (once the
  recipe is known; a sealed brew keeps the plain bottle in its rarity's colour), its tray (once a card lands), the
  flights into POTIONS, and the match's POTIONS ACTIVE banner. Renders: `preview/ui_*.png`.
- **Kept**: round 1 (8 a stud) and round 2 in `versions/round1/`, `versions/round2/`.
- **Renamed after the icons** (the user's, 2026-12-20: "readable even for a child"): 17 recipes' `Name`s became plain
  words (Second Wind is Quick Feet, Bone Ward Bone Shield, Vault Guard Gold Lock...; Blood Magic, Archmage, Rune Armor
  and Gold Rush kept), saved names moved by `DatabaseService`'s migration 1 -> 2. Blood Magic is Dark Magic since 2026-12-27 (5 -> 6, with the relic Red Moon). The generator, the model and icon
  files, `EIcons` and `EPotionsIds` keep the first names, as a gun keeps its pack's.

Before building the next one: place from the outline, grow from the width, hold every stone, whole-pixel steps, marks
on their own parity, the house part by its file, and every fault named looked for in every sibling.

## 123. Eight shards cut as the meteor crystal is, a type's outline each, one map: uploaded and in the Game place (2026-12-20)

What a kill drops (`Data/Shards`: Basic, Fast, Explosive, Heavy, Armored, Magic, Boss) and the T-Rex's of the tutorial,
flown out of a body as a coin is (VFX.md 112) and rendered into each type's picture (`TShard.Icon`). Asked for as "the
shards that come out of the zombies be models instead of icons ... look at the crystals for references".

```sh
cd Assets/models/Shards
python3 shards.py [preview]   # <Name>.bbmodel a shard, Shards.bbmodel (all eight on a shelf), tex/Shards_color.png and
                              # _emissive.png (one map for all eight); exits 1 on a face no flat made, a face twice, rows
                              # not level, spikes through each other or a face under a pixel wide
python3 compare.py            # preview/compare_*.png: beside the meteor crystal's cluster and prisms, at one scale
python3 export.py             # export/ (meshes about their middles, point up) for to_fbx.py, meshes/ for ror and the icons
TO_FBX_EXPORT=$PWD/export blender -b --factory-startup --python ../Abilities/Witch/to_fbx.py
python3 upload.py --go        # ids in shards_ids.json (a changed mesh: `model` out of it and upload.rbxm deleted)
python3 ../../../tools/uimatt/strip.py export/Shards/upload.rbxm export/Shards/upload_stripped.rbxm Tags
cd ../../.. && lune run Assets/models/Shards/build_shards.luau [local]   # shards.rbxm (_local.rbxmx for ror, icons)
python3 Assets/models/Shards/put_shards.py                              # ReplicatedStorage.Models.Shards, Game place
```

- **A shard is a piece broken off**: a point at one end and a BREAK at the other (two or three flats of the blow, dark
  with bright chips in them), where the meteor's prisms have a foot in their rock. **No two differ only in colour**: each
  type's outline says what its monsters do: Basic the plain six-sided prism, Fast a thin blade with a swept point,
  Explosive a burst of six spikes out of a lump, Heavy a fat ingot with a flat top, Armored a keeled shield with its top
  broken off, Magic a whole crystal with a point at each end, Boss a crown (a tall prism with one grown out of each side),
  the T-Rex's a slab of his armor with a table cut across its point.
- **Every stone is the flats that cut it** (a side, a crown's facet, a table, a break), built as the corners where three
  meet inside all the others (`corners`): every face is one flat and a stone cannot pass through itself. A spike is a
  stone of its own whose foot is inside its core (the build fails a foot that shows).
- **The paint is the crystal's, carried over whole** (Textures.md 4, "A cut gem"): slanted bands lighter toward the
  point and darker toward the break, a lit edge down every facet, the pale shoulder line, a bar of shine on a lit side,
  the point white for a pixel. Round 1 calmed the bands for the shards' small size and they read plainer than the
  crystal beside them (`compare.py` showed it at once): carry a liked family's paint over before judging it too busy.
  Each type's ramp is made round its own `TShard.Color` (tone 3), hue turning as it darkens. Nothing darker than tone 5
  but a break: a shard spins.
- **Too thin for an edge**: the burst's spikes took the lit edge and came out candy-striped; a stone under 7 pixels
  wide keeps only a soft shoulder line.
- **The lean pass** (the user's "is this the most optimized?"): a break plane that clipped a side to a 0.2 px sliver (the
  build now fails any face under a pixel wide), four-sided small spikes where three read the same (82 -> 67 triangles),
  and eight maps a third painted packed onto one 128 x 112. **299 triangles for all eight** (18 to 67 each); no face
  unseen; the faces 85-92% buried where a side crystal or a spike enters its core are kept, as the strip that shows
  closes the join.
- **8 pixels a stud, drawn at the file's size**: a dropped shard is 1.7 to 2.8 studs tall; the T-Rex's 4.9, drawn at
  that on the dig (`greenShard`'s scale is still counted against the old 3.5-stud prism: its 1.4 is the file's size).
- **Glow 0.5** over the colour map (the Gem's 0.45); `greenShard` lifts the T-Rex's to 1.1 in its scenes.
- Its pictures: `Assets/ui/rendered/events/render.py shard_*` (UI.md, Icons).


## 124. The game's banknote, one bent note on the relics' kit: the money aura's turning sheet and the donation tiers' icons (2026-12-20)

`Assets/models/Money/bill.py` (`preview`, `survey`), asked for as "a money bill model in our style": pale paper round a
printed green note, the coin's skull in a pale medallion that breaks the frame line, a stud each side of it; its back a
plain panel with one diamond, so a tumbling note flashes two faces. 23 x 11 pixels, one thick, 8 a stud; one piece, a 32 x
32 map. Three designs (`DESIGNS`): `BillFlat` (12 triangles), `BillWave` (28, the ends bent opposite ways: the one used)
and `BillCurl` (28); `Bills.bbmodel` holds all three side by side. Nothing of it is in a place as a mesh: the aura draws
it through `Assets/effects/leaderboards/note_sheet.py` (64 frames, its paint turned to greys so an emitter tints it), and
the six tier icons are drawn after it (`Assets/ui/rendered/STYLE.md`, `donate_bill` to `donate_hoard`).

- **A bent flat is stretches that share the ring at each bend, every ring leaning the same way**: a mitred end made one
  face 7.1 pixels long, an eighth column cut to a sliver. Each stretch has a frame of its own whose x runs along the
  paper, so its rows stay level and its print is read off (place along the paper, row).
- **A thing seen tumbling has a back of its own** (a different print), or a turn reads as the same face flicking.
- **A plus on a note read as a first-aid mark**: the marks beside the medallion are studs.
- `check.py` reads the two different prints as one mark turned over (`flipped`, allowed in `BillWave.allow`).


## 125. The ten passives again, at the potions' pixel: each the thing its old icon drew, part by part (round 4 passed after three rounds of notes, uploaded, icons in the game; 2026-12-20)

**These OLD passives' plain finish is not a reference for any model; the round 5 ones are the house style.** The list below still says what a model made FROM an icon must show (its parts), not how it looks.

**Remade in the relics' style, passed by the user 2026-12-22, in the game**: `TraderRobot/goods/round5/` (`START.md` says where it stands,
`passkit.py` is section 131's kit pointed there). The way into the game: `Assets/models/UPLOAD_ROUND5.md`.

`Assets/models/TraderRobot/goods/passives.py` (docstring: its commands), from the user's "they look too simple compared
to their old icon, for example the greed, speed or overcharge ... having in mind how the shards models of the enemies
are made and the potions". The old icons are `preview/icons/before/`; round 3 (`goods.py`'s `PASSIVES`, 8 a stud) and
its icons, ids and icon script are in `versions/round3/`, this round's first showing in `versions/round4/`.

- **The pixel is the potions', 20 a stud** (section 122's switch, `PX, GROW`): at 8 a coin had no room for its rim and
  skull and a facet was three pixels. **`goods.py` (the vase, 8 a stud) is built BEFORE `passives.py` is imported** in
  one process: importing it moves the shared kit to 20.
- **What each is**: Damage one round with a flat seven-point burst and its white heart standing behind the nose, only
  the heart's ridge a pixel into the round; Fire Rate three of the SAME round (`BULLET`) in steel links; Regeneration a
  cut heart on its point in a hoop whose arrow head is the hoop's own end; Armor the icon's outline (a bend between the
  peak and each corner, each side turning on its way to the point), four facets from a ridge, a plain gold rim, nothing
  on its back; Greed a magnet pulling three of the game's own pickup coins, tipped as the icon's; Lifesteal the giant
  skeleton's fangs sunk in a ruby heart, a drop off its point; Haste plates, four turned posts each standing whole on a
  plate's flat, sand worked out by height; Discount a tag with a percent, a string hung through its hole touching
  nothing (`FLOATS`), scissors open on the cut; Speed a long low sneaker, the throat a gap between two flaps with a thin
  tongue down it, three laces whose ends turn down into the sides, a wing of three feathers out of one shoulder;
  Overcharge a cell tube between caps and rings, its bolt three plates sharing their edges.
- **Into the game**: `export_goods.py` shrinks each passive to the room the glass leaves it as `StallController/Goods`
  turns it about its own middle (`ROOM_RADIUS`, `ROOM_TALL`: 0.75 for Speed to 1.00 for Haste), drawn in ror first
  (`preview_stall.luau`), then `upload_goods.py --go` (old ids out of `vases_ids.json`), `build_goods.luau`,
  `put_goods.py`. Model 116606686961984, sheet 132660164014966, glow 97912358275901. The icons: `passive_icons.py
  --ship`, then `Assets/ui/rendered/build.py --upload` (UI.md, Icons: take the changed pages' ids out first).
- 3,628 triangles (214 to 712); 6 could still go (4 on the round's back no view sees, the tongue's underside), left in
  since cutting them means another upload. `tools/models/check.py`: 0 to look at each, the `.allow` lines beside each
  model in `passives/`. Blockbench tab `Passives`.

Before building the next model for an icon (each line a note the user had to send, most more than once):

1. **List the icon's parts and build those, no more and no fewer**: no fittings the icon does not show (a strap, a
   grip, rivets, a boss, an eyelet, a toe cap were all taken off), none of its parts left out (the sole's line, the
   tongue's shape). Removing a part is not making the rest plain: what stays keeps its detail (the posts).
2. **Measure the outline off the icon's alpha, bend by bend**, and count its straight runs (the shield's side has four
   where round 3 had three). Proportions too: the shoe was "tiny horizontally".
3. **The game's own model for the game's own thing** (the pickup coin, `Events/WoodenChest/chest.py`), turned as the
   icon turns it; **the same thing in two models is one model** (one `BULLET`).
4. **Every part joins the way the thing is made**: an end turns into what it meets (a lace into the shoe's side), a
   head is its bar's own end, a post stands whole on a flat, a thing in a ring touches it only where it is held, a ring
   through a hole touches nothing, a sheet between blades is thinner than their gap. Close-ups in Blockbench of every
   join before showing.
5. **It is turned and seen from every side** (the stall spins it): judge the seven sides, not the icon's view alone.
6. **One finish for the whole set** (Textures.md 4, "Ten passives"): the user compares a set side by side.
7. **When a note says a piece touches too much, move it; do not rebuild it** ("leave the burst how it was before").

## 126. The donors' pixel shades, a sprite given depth on the relics' kit at the potions' pixel (the Donor Shades): round 2 passed, uploaded and in the game (2026-12-20)

`Assets/models/Equipment/DonorShades/shades.py` (`preview`, `export`, `unseen`, `joins`, `buried`): one pair every
donor wears (Architecture.md, the leaderboards), worn on the head and on the #1 donor's statue.

```sh
cd Assets/models/Equipment/DonorShades
python3 shades.py preview export     # DonorShades.bbmodel, DonorShadesOnHead.bbmodel, tex/, rig.json, preview/, and
                                     # ../blocky/export/DonorShades (the meshes upload.py and build.sh take)
cd .. && blender -b --factory-startup --python to_fbx.py -- "$PWD/blocky/export/DonorShades"
python3 upload.py DonorShades && sh build.sh && python3 paint_map.py blocky/export/DonorShades DonorShades/shades.py
```

- **Round 1 was sent back whole** (`versions/round1/`: a gold brow bar with an emerald, a green mirrored visor, gold
  octagon rims, at the worn pieces' 8 a stud): "they should look like these [the pixel shades everybody knows] but more
  detailed to go with our style, I don't really want other colors other than tones of black on the sunglasses and gems
  here don't go good. Also I think the pixel density of them is too big, just look our models of potions or passives".
  **A thing everybody knows by one picture is that picture given depth**: never three designs of my own.
- **The look** (`refs/pixel_shades.png`): a straight brow two pixels tall a pixel proud of the lenses, each lens four
  rows stepping in a pixel a side, the glint three rows of dots on a slant fading down (the same on both lenses: a
  reflection, allowed in `DonorShades.allow`), long temples hooking down behind the ear in two steps. **Blacks only**:
  two ramps (frame, lens) cooled as the house darks are; the glint is the lens's own light tones, so a painted lens
  glints in its colour. No glow map (a glint that glows would be repainted with the lens).
- **The pixel is the potions', 20 a stud** (`rk.PX = tp.PX = 20`, `sk.UNIT = 20`, `P.k = 1/20`: a number is a pixel),
  the user's call for this model, against the worn pieces' 8 (section 90's rule for what stands in the world).
- **Every piece shares whole faces with the next; where two blocks of one piece meet, one face lies wholly inside the
  other's**: a temple cut in two layers left a lower top a fifth of a pixel wide drawn, and a step whose two blocks
  only shared an edge failed the kit's flicker check. 164 triangles in 5 pieces (160 is the least the shape takes); the
  three lists: nothing unseen, the lenses' first two step undersides seen as strips (each the two triangles its step
  needs), nothing under half a pixel.
- **A worn model at another pixel goes through the worn pipeline from its own folder**: `export_obj.export(path,
  wearing, 1/20, folder=<absolute blocky/export>)` writes it where `to_fbx.py`, `upload.py`, `build.sh` and
  `fetch_meshes.py` find it; its HatAttachment `at` is the Head part's middle (the kit stands the model on the floor:
  `rig.json`'s `head_middle`) plus 0.6 studs. `paint_map.py` takes the generator's `PAINT` as (name, ramp's tones, key).
- **On an R15 statue** (`LeaderboardController/Shades`): placed from the head's FaceFrontAttachment, as far from it as
  an R6 head's hat is from its face: an R15 head carries its HatAttachment higher, and worn by it the lenses sat 0.13
  studs over the eyes (measured in a playtest).
- The locker's picture: `live/capture.py look_donor_shades`, `LookDonorShades`. Mesh 103778769089292, colour Image
  121485206971309 (`asset_ids.json`).

## 127. The zombie's own head cut off and held up by its hair, a prop the client builds from its ids (the photo's trophy until 2026-12-27, when a plastic mask took its place): uploaded, built by `zombieMask` (`trophyHead` until then; 2026-12-20)

**No longer in the game** (no severed heads: VFX.md 142). `zombieMask` builds `Assets/models/Enemies/Zombie/mask/` now (`mask.py`, `upload.py`, `head_ids.json`): a zombie
mask of thin plastic with eye holes, a mouth and a white inside, two meshes on a 32 x 80 map (334 triangles), its hair apart so `StationController/PhotoMask` can swing it; its
amber elastic is that module's, twelve small blocks. Kane creeps up in it and pulls it off for the photo. The Grip below is the same. The rest is how the head was made.

`Assets/models/Enemies/Zombie/head/`, asked for as "upload a zombie head from the zombie model for it" (a trooper of
Bravo holds it up in the squad's photo, Scene 12; the whole mummy rig held before sank into him).

```sh
cd Assets/models/Enemies/Zombie/head
python3 head.py [preview]     # ZombieHead.bbmodel, tex/, head.json (Grip, SIZE, CENTRE); its checks; preview/*.png
python3 export.py             # export/ (one mesh in the game's frame about the Grip), meshes/ for ror; winding checked
TO_FBX_EXPORT=$PWD/export blender -b --factory-startup --python ../../../Abilities/Witch/to_fbx.py
python3 upload.py --go        # head_ids.json; a changed mesh: `model` out of it, upload.rbxm deleted, ids into zombieMask
python3 ../../../../../tools/uimatt/strip.py export/ZombieHead/upload.rbxm export/ZombieHead/upload_stripped.rbxm Tags
cd ../../../../.. && lune run Assets/models/Enemies/Zombie/head/build_head.luau [local]   # zombie_head.rbxm / _local.rbxmx
```

- **It is the zombie's head, built by `zombie.py` itself** (imported, design 2's `hair` over design 1's `hang` jaw, its
  ramps, painters and checks), at the body's size, 8 a stud. What it had under the chin (history: never a severed head again) was built with the same helpers:
  the chin ends on a flat and a sixteen-sided **neck** comes out of it, cut across in a ragged V (`torn`), its axis
  where R6's neck joint is (1.2 px back: centred under the face it was 0.13 px from the hanging jaw); out of the cut the
  spine's bone and a crystal of the infection; a **hank** gathered out of the mop, tapering to the fist (the hair
  crystal of design 2 went: it stood where the fist closes); **dead eyes** (the slits dark, one ember), the jaw slack (7
  degrees where the body hangs it 4) and a **tongue** in a bruise tone of its own lolling over the lower teeth, two slabs
  cut by one line through both their corners (cut at 45 degrees, each kept a sliver of a face).
- **A neck two pixels long goes all dark under the body's painters** (`shade` darkens two rows under the chin,
  `ragged` two over a torn edge): its own painter keeps its skin and raws only the last row here and there.
- **The Grip contract** (what a scene codes against): a Model whose PrimaryPart `Grip` is where a fist closes, the
  head hanging along its -Y, the face along its -Z, every part unanchored, massless, out of every query and welded to
  the Grip. The Grip is a fist's half (0.5 studs) and 0.3 px over the highest hair: an R6 hand centred on it clears the
  crown, and the hank runs 0.34 studs up past it inside the hand. `SIZE` (1.423, 2.668, 1.555) and `CENTRE` (-0.030,
  -0.994, -0.149) are the mesh's box in the Grip's frame.
- **Built on the client from its ids, no place holding it** (`AssetService:CreateMeshPartAsync` on the uploaded mesh,
  then a `TextureID`): a script cannot give that MeshPart Pixelated sampling, so the map is also uploaded eight times
  up by nearest (`color_big`) and stays hard under smooth sampling. The first `New` yields for the mesh; `Warm` fetches
  it ahead.
- 426 triangles, one mesh, a 32 x 96 map, no glow map (the family has none). `check.py` 0 to look at, its five
  `.allow` lines the mouth's gap, the bone out of the cut, the two round flats' diagonals and the zombie's own missing
  tooth; nothing wound to look in. Mesh 124636249551430 (Model 124426949390679), map 85377928895616, big map
  138451907954364. Seen in `bbrender` (`preview/sheet.png`, `face.png`, `cut.png`, `held.png`) and ror
  (`preview/ror/`); not in Blockbench (its MCP was down) nor in Studio.

## 128. A phone and a coffee mug held for seven seconds, on the relics' kit at the held things' 20 pixels (the squad's photo): uploaded, built by `squadProps` (2026-12-21)

`Assets/models/PhotoProps/` (`photo_props.py`, `export.py`, `build_local.luau`, `upload.py`, `ids.json`): what Mira and Doc
have in their hands in scene 12's photo (Animations.md 70, Bravo.md).

- **The relics' kit serves any small thing** (its mechanics; a prop seen close is painted as section 131's): its shapes, checks and painters are in pixels, so a held one is written the
  same and only its export is scaled (8 pixels a stud to 20: `SCALE`). The phone is 14 x 24 pixels (0.7 x 1.2 studs), 76
  triangles; the mug 18 x 15, 132.
- **What is seen is the back**: a phone being read shows the lens its case, so the case has the colour (coral, the one warm
  thing in a navy and white squad) and the mark (GOOBER's face as a sticker); the screen is bright so it blinks as it turns over.
- **Whose it is, in one mark**: the medic's green cross on the mug (his rack's own green).
- `check.py` 0 to look at with five `.allow` lines (the cut corners, the round wall, the chat's bubbles). Seen in the kit's
  render, ror and Studio; not in Blockbench (its MCP was down).

## 129. GOOBER made again small, never shrunk: a head the wearer's size with a butler under it, its face a cell on its own screen (the Mini GOOBER, the Starter Pack's accessory): passed, uploaded and in the game (2026-12-21)

The Starter Pack's Epic accessory (PlanEquipment.md): a small GOOBER floating beside its wearer.
`Assets/models/Equipment/MiniGoober/mini_goober.py`, on the satellite's file as its kit, as GOOBER
(`Assets/models/TraderRobot/robot.py`) and the commander's headset (section 105) are.

```sh
cd Assets/models/Equipment/MiniGoober
python3 mini_goober.py            # MiniGoober.bbmodel (the glad face on its screen), tex/ (the game's map has a BLANK
                                  # screen), rig.json; exits 1 on a kit check, an arm through the body, a pose past a
                                  # limit or a map pixel no paint slot owns
python3 mini_goober.py preview    # the same, and preview/*.png (mini_views.py)
python3 unseen.py faces           # the three lists, in all six poses
python3 face/faces.py             # face/mini_goober_face.png (16 x 10 a cell), cells.json, face/preview/sheet.png
```

- **A miniature of one of our models is built again, not scaled**: GOOBER is 17 studs and 27 bones; at a head's size
  its lapels, rivets, fingers and hinges are all under a pixel. What makes it GOOBER is kept as one bold piece each
  (the screen-head between two navy rails, the ears' lights, the cap with its gold brim and point, the gold bow tie,
  white hands with gold tips, the gold ring over the thruster) and the rest is left out or is paint (the shirt, a
  button, the clips, the hatch). Show it beside its source at one scale AND with the two heads drawn as tall.
- **366 triangles, 7 bones (`Root`, `Thruster`, `BowTie`, `Head`, `Cap`, `ArmL`, `ArmR`), 12 meshes, a 96 x 16 map, 8 a
  stud (measured).** 1.5 x 2.93 x 1.125 studs: its head is the wearer's head, and the user passed the whole at that
  size with its body and arms.
- **Sizes are written in pixels and turned to studs by one number** (`P`), every visible height a whole count: at
  this size a quarter of a pixel is a third of a piece.
- **A big head limits everything under it, so the limits are in `rig.json` and one pose stands at all of them at
  once** (`Edge`): the head nods 6 and tilts 4 degrees over a one-pixel neck, the bow tie wiggles 15 (a full turn hits
  the chin), the arms stop under the head's foot rail (forward 95, out 100), so its cheer is arms flung wide and the
  cap hopping, never hands over the head.
- **A limb seated in a block turns on the block's END, never under it**: round 1 hung the arms under the shoulder
  yoke and, raised, they came out through its top. The kit lets a seated piece be in its seat (`tt.SEATED`), so its
  crossing check said nothing: `check_arms` asks every pose how deep an arm is in anything past its seat. **Add such
  a check for whatever `SEATED` exempts.**
- **A twin's paint is the first one's**: the cap band's light and the top rail's gold clips never showed, because a
  `ROUND` piece's sides, and two blocks of one `kind`, share one picture. A side with a mark of its own is out of
  `ROUND`, and two blocks painted differently are two kinds (`RailTop`, `RailFoot`).
- **A face of one colour is one pixel of the map**: the blank screen needs one pixel off its tone (its gloss, in a
  corner) or `pd.pack` gives it no 8 x 5 place to draw a face on.
- **Paintable from the start with this kit's ramps** (section 63): `PAINT` Suit, Shell, Gold, Light (`PAINT_GLOWS`),
  steel and the screen's dark fixed. The pods' cyan and hull ramps share their white, so the light's ramp here drops
  it; `check_paint` in the generator asks section 63's rule (a pixel in one slot or fixed, nothing lit outside the
  Light) before any upload exists for `paint_map.py` to read.
- **The face is a sheet of cells for its own screen, at the faces' own 16 a stud** (16 x 10 on the 1.0 x 0.625 stud
  screen; Textures.md section 4, "A face of 16 x 10 on a small screen"): two rounds at the model's 8 a stud (8 x 5)
  were sent back, and the rule was already the user's (memory `character-faces-in-pixels`: 8 a stud is too coarse
  for a face, the one exception to section 90). **Read the faces' rule before drawing a face on anything.** The
  Screen is its own mesh, blank in the game's map (8 x 5 of it), `rig.json` its place and the face's 16 x 10.
- **One face of a file at a finer pixel is a second texture, not a finer map**: in `MiniGoober.bbmodel` the screen's
  front wears `MiniGoober_screen_glad.png` (16 x 10) with `uv_width`, `uv_height` 8 x 5, its UVs moved to that
  texture's own corner (`face_into_file`), so the rest of the map stays 96 x 16 at 8 a stud. Blockbench,
  `bbrender.py` and `Assets/ui/rendered/abilities/kit.py` all read a texture's own UV size. `check.py` then says
  "NOT painted in pixels (faces differ)" and skips `diagonal` and `stretch` for the whole file, so the generator
  also writes `MiniGooberBlank.bbmodel` (the game's file, one pixel size) and `check.py` is run on both.
- `check.py` 0 to look at, no `.allow`; the three lists: only the top rail's underside is a strip (kept, open to the
  air). In Blockbench as the tab `MiniGoober`.
- **Not done**: the upload, `paint_map.py`, the wear code (following, looking, the cheer and the panic), the face on
  the screen in the game, a film of it moving.

**The export and his three goods (2026-12-21, after the faces passed; the goods are round 1, not yet passed).**

- `python3 export.py` writes `export/MiniGoober/` in the worn pieces' own format (`../blocky/export/Phylactery/`: a
  `.json` with `texture`, `emissive`, `unit_studs`, `meshes`, one `.obj` a mesh, read by `effects/tyrant/obj_mesh.py`
  and `effects/accessories/make_worn.luau`) straight from the kit's faces, with no upload: eight meshes
  (`MiniGoober` the Root, `Thruster`, `BowTie`, `Head`, `Screen`, `Cap`, `ArmL`, `ArmR`), each with its bone's pivot.
  **The kit's space (x its left, z its front) is turned half a turn about y for Roblox (-Z its front, -X its left),
  never mirrored**, and the script asserts ArmL is at -X. `Screen`'s front UVs are a whole face cell (0 to 1) and
  its sides read the cell's top left pixel, which every `face_<Mood>.png` paints as the glass's gloss. `export/film/`
  is every map 16 times larger by nearest neighbour, for ror. **An export is proved by reading it back**:
  `export/proof.png` draws the `.json` and `.obj` files put together beside the `.bbmodel`'s own render.
- `goods/goods.py` builds what his trick throws (MedKit, Bomb, GoldBag) on his kit, one mesh each with its origin at
  the middle of its bounds (a first build measures it, the second takes it off: it tumbles about it), 84, 142 and
  134 triangles. What they taught: **a row on a face that narrows is asked by its row (`p.j == 0`), never
  `p.over == 0`**, which is its two slanted edges too (the sack's cord came out as dots down its sides); **a mark
  needs its face's height in pixels first** (a 5 x 5 coin on a belly 3 pixels tall was a yellow label); **a thing
  that tumbles says what it is from under too** (the bomb's foot has a hot light, the sack's the coin), and a pair
  of flat things stand at different turns (two coins both edge on from the side were two sticks).

## 130. Hands with fingers for an R6 arm's signs: THE PALM IS THE SQUARE END OF THE ARM (the user's reference, 2026-12-28): uploaded, built by `fingerHands`

`Assets/models/Hands/round3/`; the module is `src/Global/Client/Utils/fingerHands.luau` (its header and types are the API; round3 holds the same file).

```sh
cd Assets/models/Hands/round3
python3 hand.py                 # HandR, HandL (15 bones, 182 triangles) and Glove (28): meshes/, hand.json; its own checks
python3 overlap.py [Shape]      # which bones are in each other, a shape at a time
heavy blender -b --factory-startup --python hand_fbx.py && python3 upload.py --go   # take the mesh out of ids.json for a new one, then its id into MESHES
cd ../../../.. && lune run Assets/models/Hands/round3/build_local.luau              # hands_local.rbxmx, for offline films
```

- **There is no hand to see**: four square bars go on from the arm's back edge, flush with its faces and wearing its bevel (the index's and the little finger's outer corner), the thumb from the opposite
  corner, all in the arm's own colour and material. A palm, a cuff or a wrist of its own was sent back ("Nowhere near the reference").
- **No wrist**: a sign's `twist` is the whole arm rolled about its own middle (`fingerHands.RollOf`, laid on by whoever poses the arm: `Commander.Over`, the emotes' `lay`), `bend` tips the raised fingers alone.
  The roll takes the sleeve's pads with it: look at a shoulder pad beside a helmet (the photo's V is rolled 1.2, not 1.55, for Mira's).
- **A closed fist stands only 0.35 out of the arm's end**: seen from the arm's side it is a block with a thin strip of fingers. Turn the knuckles to the lens, in a picture above all (the user, of two icons).
- **One skinned mesh a side**: a bend is one crease that both bones share, so nothing opens. `AssetService:CreateMeshPartAsync` hands a skinned mesh over WITHOUT its bones; Bones made by a script under the
  names its skin asks for drive it (`addBones`; seen in Studio 2026-12-28). In ror a part needs `HasSkinnedMesh` set in the file.
- **A player's shirt goes on over it**: Roblox lays a Shirt only on a Humanoid's own parts, so the hand's Model holds an R15 Humanoid and a copy of the Shirt, its mesh is named `RightHand` / `LeftHand`, and its UVs lie
  on Roblox's own R15 arm sheet (`dress.py`). Seen on real avatars in Studio, sleeves and skin meet the arm's with no seam. Bravo's have the Glove instead.
- **Hands are acted**: a list of beats (`TBeat`: second, shape, rate, twist, bend, damping), each given to `fingerHands.Act` as it comes due: clenched into every blow and `Loose` between, wound the other way before a throw, scissors that snip (`Snip`), a V wider than scissors (`Vee`).
- Films: `Assets/cinematics/rps_hands`, `Assets/cinematics/hands_trial` (README: each scene and how it is filmed, old beside new).

### The first hands (2026-12-21 to 2026-12-28), a palm and rigid bones past the arm's end: replaced


```sh
cd Assets/models/Hands
python3 hands.py            # the twelve pieces: export/, meshes/ (ror), Hands.bbmodel, pieces.json; its own checks
python3 poses.py            # is any finger inside another or the palm, a shape at a time; `seat <Shape>` finds a thumb
python3 holes.py            # can the worn hand be seen into from anywhere, in any shape or change
python3 poses.py write      # shapes, joints and piece sizes into fingerHands.luau (then stylua): change them here only
blender -b --factory-startup --python to_fbx.py && python3 upload.py --go   # take `model` out of ids.json for a new mesh
cd ../../.. && lune run Assets/models/Hands/build_local.luau                # hands_local.rbxmx, for offline films
Assets/models/Hands/turns.sh <label> [bare|kit]; Assets/models/Hands/sheet.sh film <label>
```

- **A `TextureID` hides a MeshPart's `Color` whatever its alpha**, and a client cannot make a SurfaceAppearance from an id
  (`lookPaint`), so one map for every skin was impossible. **Corner colours multiply `Color` when the part has no
  texture**: each face is painted a pixel at a time and cut along the pixels where the tone changes (366 triangles a
  gloved hand). A tone only darkens, so the Color is lifted by the flat tone (`FLAT`). They come through the FBX
  (`colors_type="SRGB"`) and Roblox's import unchanged: `build_local.luau uploaded` draws Roblox's own files, the same.
- **Rigid parts, not a skinned mesh**: the look is square joints, glove and skin are two colours of one mesh, and in a
  character's model they are in its one cluster. Eight hands all moving: 0.033 ms a frame of Luau on a PC.
- **The hand hangs past the arm's end** (a fist 0.7 studs, open 1.25), its own pixel a seventh bigger (`GROWN`): at the
  arm's 8 a stud it was lost under a bracer. A glove's cuff or a bare wrist joins it, wide enough for the palm to turn in.
- **The joint is what makes a finger look right bent**: a bone runs on half its thickness past its hinge with its end cut,
  the next starts inside it a step thinner. The last bone's top is drawn: a thumb's root was seen open.
- **A shape reads by its colour as much as its outline**: the first bones in the glove's navy were lost on a navy suit;
  bare fingers from the knuckle read at 30 pixels.
- **A bone's top is drawn on every one, the last ones too** (the user, 2026-12-25, of a fist at the lens: "some of the fingers have transparent parts"): the four tips and the thumb's had none, and folded into a fist
  they are seen into from the knuckle, in the game as in ror. Closed (2 triangles each), uploaded again, read back. A piece that turns is judged open to the air in EVERY shape, not hung straight.
- **From the front `Fist` is four long fingers with the thumb standing on top, and was read as paper** (the user, 2026-12-26). The thumb's bones are too short to
  reach over the fingers from its root, so a shape may slide them (`Slide` in poses.py: the fingers into the palm, the thumb's root; pixels): `Rock` is the fist
  of rock, paper, scissors, its thumb over the first two fingers. Every other shape slides by 0 and is as it was. Never solved by turning the arm.
- **What joins an R6 arm is made for the arm Roblox draws: its end is cut 0.065 all round.** The bare wrist was a mesh with no top, as wide as the whole
  arm, so past the cut one looked down into it: "invisible holes from the wrist" (the user, 2026-12-27). It is a plain block now, standing inside the cut and up into
  the arm, over the palm's open top, and a block stops the palm (its corner comes out for a tenth of a second as the hand turns). `holes.py` shoots rays at the
  arm and hand from all round, in every shape, turn and change: a face met from its back is a hole. Run it after any change to a piece, a shape or a turn.

## 131. The relics again, one maker a relic, in the bosses' paint: real shapes, the house's points, no bare face (the relics' round 5): the first six called "awesome", all 33 made, passed and in the game (2026-12-22)

Round 4 (`relics4.py`: section 85's shapes at 20 pixels a stud with the potions' finish) was sent back as a set: "Some of these have
no detail in some parts, like the petals of the plague bloom, like they are pixel art but at the same time they are not
and they use full colors. Check the bosses textures ... they have a lot of details and texture." The coins were not the
game's coin, the bat's claws not joined to its fingers, the pebble "underwhelming", the drips "not really convincing",
the idol "looks really bad". Round 5 is each made from nothing by an agent of its own; six at a time to the user.

```sh
cd Assets/models/Relics
python3 kit5.py <Name> [quick]          # round5/src/<Name>.py -> round5/<Name>.bbmodel, tex/, preview/round5/<Name>/ (hero, turn,
                                        # close, versus, map), problems, bare faces, specks, never-seen faces
python3 kit5.py <Name> look 30 10 14 0 12 3   # one close picture: yaw, pitch, span and point in units
python3 kit5.py shelf                   # round5/Relics.bbmodel, spaced, and preview/round5/sheet.png
python3 ../../../tools/models/check.py round5/<Name>.bbmodel -v
```

`round5/BRIEF.md` is what every maker reads: the user's words, the references, the rules, how to work. **Add each round's notes to
it before the next makers start.**

### What made round 4 plain

- **A tone a facet and nothing else.** `facet()` gave each flat one tone and left the look to the shading. Measured (`survey`: the
  share of surface on faces of 40 pixels or more with one tone over 80% of them): the Golem Pebble 77%, the Croc Scale 62%, the
  Imp Bomb 63%, the Idol 52%; the Cursed Totem 10%. The first six now: 0 to 4%, with 1.3 to 3.1% lone pixels (the totem 1.9%).
- **Thirty-three in one pass**: no model got a second look. A maker each, six rounds of looking, then a second pass after the
  orchestrator's own look: five of the six went back once, each for something only seen beside its references.
- **Its references were the old potions and passives**, which were plain (both remade since, in this style). The bar is the bosses, the Gargoyle, the totem
  and the chests.

### Before building the next one

0. **The pixels connect round every corner** (section 135): kit5 lays the grid and paints on it; follow each band and edge line round the model before showing it.
1. **The idea in one line, then the parts the real thing has.** The pebble is a piece of a living golem (plates round a heart alight,
   a brow over two eyes), the idol a beast that holds a moon, never "a rock with a rune on it".
2. **Every point is the house's**: "On the entire game we don't have that style for the nails, tusks, tooths, spikes" (the idol's
   were five-corner pyramids). `house_tooth` (flat behind, a RIDGE down its front, a waist 0.72 as wide at 0.42 of its height),
   `house_spike` (a waist 0.62 as wide at 0.55, the tip leaning), `house_claw` (its root the whole end of the digit, hooked),
   from `gargoyle.py`'s `tooth` and `skeleton.py`'s `tooth` and `horn`; long 1.4 to 2.8 times wide.
3. **A claw is the finger's own end**: same width, stained at the root (the bat wing, built on the Stone Wings' anatomy, section 62).
4. **What runs is what it runs from**: a drip's first ring IS the rim's lower edge, corner for corner, then a shoulder, a narrow neck
   hugging the wall, and a drop widest low with a blunt foot. A flame's tongues grow out of the flame's body the same way: blades
   stood beside it were sent back ("might be better to have them connected to the ghost").
5. **A small skull is the giant skeleton's made small** (a V of a brow, deep real sockets, a nose hollow, cheekbones, real teeth) or it is
   left out: a box with two dark squares "looks really bad".
6. **The game's own thing is the game's own model**: `game_coin` and `game_coin_paint` are the pickup coin's proportions and skull at any size.
7. **No piece pokes a sliver out of another's side** (the pebble's Jaw through the wall of its eye socket, found by the user in
   Blockbench): sample each piece's surface against every other block, list what comes out by under 1.5 pixels. `check.py`'s
   `through` did not see it.
8. **An added thing is named at a glance or goes**: a fang through the coin hid its bite, a blood drop by an eye was an earring, two flames
   beside a face were elf ears, a stamen's head a barrel.
9. **A thing is lit by what is in it, in steps, on real walls**: the pebble's seams are gaps between thick plates and the heart's
   light climbs their sides.

10. **The first read is checked at 96 and 48 pixels before any paint.** The second six (Troll Tooth, Ghoul Eye, Ogre Knuckle, Croc Scale, Frog
    Heart, Goblin Boot) each went back once for what it was taken for: a fist of bare bones was a mouth full of teeth, a glow between two eyes
    an owl's beak, an eyelid a beanie, a chip a mouth, a drip a nose, warts bolts, scutes tiles on a board. None was a fault a check could find.

11. **Roots, bands, bends, covers** (the user zooming into the second six): a finger is built into the hand (a first ring wide and inside it, no end cap
    or edge seen; the Ogre Knuckle's thumb and first finger showed theirs); nothing passes through a band; a nerve leaves along its body's own
    direction and turns over four or more stretches, never a corner; a lid stands proud of the iris it covers and is carried back into flesh behind it.
12. **The level of detail is settled**: found overworked at first, then liked more than a version with half the parts gone and more than a light trim of
    the paint (`round5/versions/calm`, `trim`: both turned down), and after eighteen "really good so far, they just have tiny corrections". Do not strip
    them, do not go past them.
13. **A mark tells the relic's effect**: the shell that blocks a blow had a hole shot through it; it is a dent with a snapped arrow. **A horn, a leg, a tail
    stands in a collar that rises out of the body**, wider than its foot (the beetle's horn hung over its head's sides; its legs came up through its shell's rim).
14. **How the makers are run**: one Opus agent a relic with BRIEF.md and a prompt that names the ONE idea, the nearest models, the traps and what it must not look
    like; six at a time; the orchestrator opens hero, turn and close-ups of every root (`review.py joins`), sends each back at least once with a short numbered
    list that says what to KEEP, and shows the user before and after. `round5/STATUS.md` is where it stands.

### What the kit taught

- `rims` / `edged` find a face's true edges from its piece's shape (a ridge toward the light lit and chipped, one away dark, a crease
  dark, each one pixel thin). `p.shade()` is one-sided and steps on narrow rings: a mirrored model or a sheet of skin sets `shade=False` on
  its relic and paints its own.
- `relickit.unseen` frames 30 pixels and called half of a tall relic never seen (taking those faces off lost the idol's belly);
  `kit5.unseen` frames the whole.
- A block with edges under half a unit splits a flat in two in `hull`; a plate with a hole needs `joined = False` on its blocks; a bar bent
  in its own plane while its width changes gets diagonals across its flats (make fingers straight).
- **The lean pass is in the build** (`Relics/lean.py`, 2026-12-22, "make sure everything is the most optimized it can be"): faces under an eighth of a square pixel in the open from 142
  views are left out, coplanar cuts of one picture are earclipped anew, the map takes its smallest width. At half a pixel it opened pin holes check.py found, so an eighth. The rest was by hand: small
  fittings (a knot, a tag, a bell's ring) had triangles under 1.5 square pixels each.

### The stall's vase (2026-12-23): a thing seen THROUGH, on the same kit

`TraderRobot/goods/round5/vase/Vase.py`, built by `vasekit.py`: GOOBER's hand holding a jar (his cuff, four fingers, his cap), passed at first showing and in the game. For the next glass case, jar or dome:

- **The case is its owner's, built** (a hand of the one who sells), never a plain jar with bands. What holds stands on the CORNERS and stays low: a finger before a side hid the good in it.
- **The colour the game tints goes on more than the glass**: a floor, lamps and a jewel in the one tinted MeshPart read across the arena; the glass alone did not. Tinted things are painted in greys.
- **A clear part shows no white of its own** (its tint and its transparency eat it): the glint is opaque slivers in the untinted mesh, a hair off the glass. Two bars; **a bar with a dot under it is a "!"**.
- **The kit's culling and lean pass take glass for a wall**: its blocks have a bone of their own, and `vasekit.shown` surveys what is inside without it.
- **Its cap comes off** (2026-12-23): `Cap` and `Jewel` are MeshParts of their own (`vasekit.PART`, `CAP_KINDS`), with a lit rim under it, and the lean pass surveys it shut, open and the cap alone.
- **The room inside is measured, not judged**: `vasekit.fits` prints how near each good comes to glass, floor and ceiling as it turns; keep middle and room and nothing else is exported again.
- A slanted ridge drawn as a line on level rows is a zigzag: lay the facets so the ridge is a column (section 135), never drop it. A glint on a rounded tip is an eye.

### Into the game (all three sets: relics, potions, passives; 2026-12-22)

`Assets/models/UPLOAD_ROUND5.md` has the commands, the ids and what was seen. Two things to carry to any upload: **a MeshPart with a SurfaceAppearance
needs its texture pack** (Studio uploads one a part as a map is set, Roblox refuses a big batch with 429 and only the live game shows it:
`tools/models/texture_packs.py` after every put), and **a set remade bigger is exported at the size the old one had in the game**, by one number for the set.

## 132. Copies of the pods and GOOBER with a drill for an engine (the cave map's): both pods passed at round 2, GOOBER's drill at round 2 (2026-12-22)

The Spider Queen's cave has a rock ceiling, so what falls from the sky elsewhere drills in through it, and **leaves down into the floor**: one drill, underneath,
always moving the way it points (the user's pick; no hole stays in the rock). Copies, never replacements: the thruster ones are Fossil Dig's.

| Copy | Generator | Triangles (original) | Drill under y = 0 |
| --- | --- | --- | --- |
| `DropPodCave` | `DropPod/Cave/drop_pod_cave.py` | 1,876 (1,320) | 7.1 |
| `UpgradePodCave` | `Events/UpgradePod/Cave/pod_cave.py` | 1,898 (1,344) | 8.6 |
| `TraderRobotCave` | `TraderRobot/Cave/robot_cave.py` | 2,564 (2,180, both with the turning shoulder plates) | he hovers 3 up; 1.95 under the old bell's mouth |

Each imports the original's generator and writes only in its `Cave/` (`cave_views.py`, `film_cave.py`, `unseen_cave.py`; earlier rounds in `versions/`).
The briefs that ran them, one Opus agent a model: `Assets/models/CaveDrills/BRIEF.md` and `ROUND2.md`. The Gem Drill needs no copy (its bit comes out under its skid).

- **The drill**: a `Bit` (turns +y) of stepped tiers with one continuous helix of flutes over every facet, brown cold, orange hot; a `Cutter` ring (turns -y) of
  eight waisted teeth in gold seats, which cuts the hole the body needs. Landed, all of it is under the floor, so nothing retracts.
- **A new function changes the body that carries it, never only what hangs under it.** Round 1 kept everything over the engine to the pixel (my brief) and was sent back:
  "a little disconnected, like if you just connected the drill onto the pods, not that the pods were made with the drill in mind". The outline went wide, narrow, wide, point.
  Round 2: no flat underside and no neck; the hull turns in as an armoured shoulder onto a ring as wide as its foot, no stage wider than the one over it (measured); the corner
  fins run on from the roof and end as jaws that hold the ring; the walls' white comes down between them as scraped plates; **the drill's own mark comes up into the
  body** (heat slots at the flutes' slant and orange), which is what still says drill once it is landed and buried.
- **What was refused at the outlines**: rams down the corners (more things bolted on), a shoulder in stacked bands. **Two whole outlines in flat colours on one sheet, with the last round
  and a 96-pixel black shape beside them, before any paint**: both makers came to the same shape apart, and it was settled in one look.
- **A thing hung under a character is sized against the body, in the first look**: GOOBER's first drill filled the room under his thruster (2.25 studs on a body of 15) and was an ornament.
  The room was above: the drill took the thruster's housing's place, inside its old outline, so his fingers' clearances stayed.
- **What turns is checked by its swept radius**, at every angle, with the legs and doors at every step, and the check is first shown to catch a fault put there on purpose.
- **Uploaded and in the Game place (2026-12-22)**, both pods: `ReplicatedStorage.Models.Events.DropPodCave` (27 parts, `Cave/pod_cave_ids.json`) and `UpgradePodCave` (26, `Cave/pod_ids.json`), put
  by `Assets/models/CaveDrills/put_cave.py <Name>`; each kit's `Cave/` has its own export, read-back check, upload and build. Drawn since 2026-12-23 (VFX.md 121).
  - `dropPodRig.New(true)` and `upgradePodPieces.New(box, die, true)` build the copy (the first falls back on the sky's in a place without it). `Bit` and
    `Cutter` turn about their `Joint` (`Drill`: drop pod +420 and -200 degrees a second, upgrade pod +330 and -150), and what glows with the
    drill (`Bit`, `Vents`, `VentsRamp`, `HeatPlates`, the doors) takes one heat (`DrillHeat`). `Thrust`, `Shield` and `Nozzle` are optional everywhere.
  - **A glow over a dark painted flute needs far more strength than one over a pale bell** (the engine multiplies the glow by the colour map): 7 on both pods, where bells and
    vents use 2.5 to 3. The 14 first written down burned the whole cone pale in the cave's dark.
- **GOOBER, both (2026-12-22)**: `ReplicatedStorage.Models.Stall.TraderRobot` (36 parts, the shoulder plates bones of their own) and `TraderRobotCave` beside it (37: `Cutter` and `Bit` for `Thrust`, the
  mark `DrillTip` for `Flame`). One chain for the two in `TraderRobot/`: `export_robot.py` (`Cave/export_robot_cave.py`), `check_export.py [cave]`, the Witch's `to_fbx.py`, `upload_robot.py --go [cave]`,
  `strip.py`, `build_robot.luau [local] [cave]`, `put_robot.py [cave]`. The first model is whole in `TraderRobot/versions/round2`. The stall plays the new one, and under a rock roof the cave's (`StallController/Cave`).
- **A plate over a joint that swings is a bone from the start**: a shoulder plate painted onto the body is gone through by the first arm that goes up. Its foot is hollow and lined, since a raised arm turns it over.

## 133. A horde creature that is not R6: a miner's skull walking on her legs, one closed skin a part, five bones by weights (the Skull Crawler, the Infested's Fast): in Blockbench, passed, not uploaded (2026-12-22)

`Assets/models/Enemies/Infested/crawler.py` on the miners' kit (`MINER_DESIGN=crawler python3 miner.py`): 647 triangles, 1,169 vertices, five
bones (an R6 mummy has seven; the basic mummy 560 and 868). The list to work down before building the next one, and every
file, is that folder's `STATUS.md`, "How to build the next creature". What it settled:

- **Blocks pushed into each other are not a head.** Round 1 passed `check.py` and came back with a fault at every join (a gap under
  the hat, teeth outside the gum, a tongue out of the jaw). `Skin` builds a part from named points and faces, mirrored, and does
  not build unless every edge lies between exactly two faces.
- **Limbs that step together share ONE bone, by weights.** A pair on one bone slides, and its roots slid along the body; a bone a leg turned at
  the hip swept its first stretch along the body. Each ring of a leg takes a share of its bone's move (0 at the root, 1 at the
  point), the rest the body's: the root stands still, the leg swings, the point plants exactly. `export.py` writes the blend.
- **What the renders hid**: `bbrender` draws both sides of a face. Look with one side drawn and the insides in pink (`crawler_close.py`).
- Not measured: 740 of them in a crowd, on the PC or the phone.
- **`unseen.py` lied both ways until 2026-12-22**: it drew the faces the build leaves out, so it called the plates' insides never seen (the missing foot hid them) and could not find a hole. `TraderRobot/unseen.py`
  draws only what ships, front AND back: a back in front of all else is a hole. It found one in each plate that `check.py` passed: `drop` takes every face within 18 degrees of a dropped way, so a wall 14 degrees
  off one went too. A block that must keep a face near a dropped one names it in `keep`. A whole picture of backs is a camera inside the model; 3 to 5 pixels are an edge's rounding. The older kits' surveys still draw the ghosts.
- **Both GOOBERs went in with no texture pack at first** (Roblox's 429; Studio looked right). The pack is in `robot_ids.json` as `pack` and built into the file, and `put_robot.py` refuses to save without one.

## 134. Seven creatures of one family from their concept pictures, a maker each (the Spider Queen's cave: an eye, a bent man, a tick, a crab in a cart, a worm, a nest, a puppeteer): in Blockbench, passed, lean, not uploaded (2026-12-23)

`Assets/models/Enemies/Infested/`: `STATUS.md` (numbers, bones, poses), `MAKERS.md` (the brief, with every note of the user's), `LEAN.md`. 533 to 954 triangles, 986 to 1,532 vertices (1,119 to 1,729 before the lean pass), five to nine bones. Made twice: the first seven were thrown away and
made again from the pictures alone, which is why the list below exists. **Before building the next creature from a picture:**

1. **Measure against the picture from the first hour**: `overlay.py <Model> find` draws the model's outline on the concept and says how much of the two shapes is shared. Judged by eye, all seven had drifted from what the user liked. The picture gives the SHAPE; the paint is the family's (`coat.py`), never the picture's own.
2. **Two stages with a stop.** The bare shape, its rig and its poses are looked at (front, side, back, over, under) before any paint. The worst faults (a picket fence for ribs, a drill like a lipstick, legs like a comb) were found there, cheap.
3. **Say aloud what it looks like, from every side**, the back above all: a stump with a red end, a curl of tail (a pig), a row of round eyes (a domino), a slit under a brow (a mouth). A face is two slanted wedges under a hard brow, the hottest red on it; small lesser eyes are found afterwards.
4. **A family's man wears the family's head.** The bent miner had hollow eyes of his own; the user saw it at once ("the eyes of the normal infested miners are hollow like the one of the bentminer?"). Take the head the others have, turned as he hangs, his eyes painted to look angry as SEEN.
5. **A thing turned over keeps its parts where they were**: an overturned cart's wheels are on its underside, which is up. **What must pass through a wall gets a hole made for it**, torn, to the floor, with air all round in every pose; an exception list that lets a visible crossing through is the fault.
6. **`roots.py` round under 0.8 = stuck in, not grown.** The root ring is the widest of the limb, parallel to the host's face, wholly inside it.
7. `fire`'s two light tones are peach and orange: they read as beige and as orange. Swap them for light reds in the module.
8. **Look in Blockbench before saying done.** One skin over eight bones had one uuid eight times: Blockbench drew an eighth of the worm while every offline check passed.
9. **The lean pass** (`LEAN.md`): `spare.py` lists the corners that move the surface under half a pixel (4 to 12% of the triangles); repeated small things next (a tooth with three sides, a slab whose root is an edge); then the map (`splits.py`, `closer.py`). `same.py` against the frozen version proves it, but **look at the face at 20 screen pixels a pixel**: 0.03% "wrong" was red smeared beside an eye, and 0.045% was an eye's clean edges turned to teeth.
10. Makers: one agent a creature, kept alive through the rounds (send it notes); past about 900,000 tokens it stops mid-edit: freeze before each round and hand the last pass to a fresh one.

## 135. Connected pixels: the grid first, then the paint, every line whole and every mark kept (every model from 2026-12-23 on)

The user, zooming in on a potion in Blockbench: "The pixels on their texture don't really connect with each other and are cutted out"; on the first cure: "the pixels still don't connect clearly"; on the second:
"future models will always have this type of textures". On 2026-12-24 our own mends then broke it five ways (the table below): "Save everything you learned ... so this doesn't happens anymore". This is all of it, in order.

**Three rules, and a model needs all three:**

1. **It connects.** An edge two faces share lies on a pixel line of both and is the same whole number of pixels long on both; a band (liquid, hoop, course, stripe, growth ring) crosses it at one height.
2. **Every line is whole and straight**, on slanted edges too: no teeth, no notch at a corner, one width from end to end.
3. **Nothing is given up for it.** The line, the hem, the vein, the shadow, the little pattern stay, on the face they belong to, in their own tones. **A line that comes out as teeth means the FACE is laid wrong: lay the face, never drop, move or
   shorten the line.** "The two facets' tones mark the edge" is not a cure: it is how dozens of models lost their detail in one day.

**The order: shape, then the shared grid, then the paint.** Each flat on a grid of its own (sliced edges), or painted alone on rows of its own slope (bands at another height a side), were the first faults; finished paint moved onto a shared grid
cures only the first.

### Lay the grid

- **kit5 folders do it by themselves** (`Relics/laid.py`; its docstring has the words a source's `WELD` takes). Any other kit with a `Picture` class: `laid.make_class` on it (`TraderRobot/robot.py` `on_grid`, `Events/joined.py` `lay`, `Abilities/ability_weld.py`
  `grid`), `tools/models/repaint.py` for a kit on the satellite's painter (`sat.pictures = laid(sat.pictures)`: `Events/BoreHole/bore_hole.py`), or its own painters asked on the laid grid (`Equipment/connect.py`: pieces two or three pixels wide, the
  best result of all). `tools/models/weld.py` works the grid out; **its `weld()`, which carries old paint over, is only for a finished file whose generator is lost.**
- Opposite edges of a four-sided face take one number of pixels, and so does every edge they share with a neighbour, right round a ring; rows go with the rings.
- **The painter is asked ON the edge** for the first and last pixel of a row, so both sides of a corner ask about one place. What it deals by chance is still there: a wobble (`rnd(p.i // 3, p.seed, 5)`) times `calm(p)`, a sag by `edge_c(p)`, and
  no tone or height that hangs on `p.W`, `p.H` or `p.seed` where a band crosses an edge.
- **A pixel an edge cuts is painted by its own place, as the face beyond paints it**, never filled from its neighbour (a tick at every bend: `p.mask[:] = True` in `SpitterPod/pixel/pod_pixel.py`, `whole` in `Potions/round5/cuts.py`). A sliver's
  thin end gets a pixel of its own in every row, or the fill wipes its rings.
- A twisted side (two triangles) is painted as one (`whole`), or a diagonal of two tones stays on it. Not a rock's or a jewel's: their facets are meant to part. A drawn mark (eye, keyhole, rune, skull) is stamped whole on the laid grid.
- Colour, glow and any mask share the layout. **A new layout means mesh AND maps uploaded together, and a player's paint map made again** (its slots by name and order as before). Paint alone changed on a model already in the game keeps its layout
  (`Events/straight.py` `keep`, `Enemies/keep_map.py`, `Abilities/GiantPod/pixel/level.py` `keep`), **but never at the price of a line: then take the new layout.**

### Which line, which way

| The line | How it is laid | Copy |
| --- | --- | --- |
| a ring, groove, stain, level round anything that tapers, bends or twists (horn, claw, vine, neck, handle) | rows counted by ONE number a corner OF THE MODEL has (which ring, how far along, a height), never by a face | `straighten.by_rows`, `Abilities/ring_rows.py` |
| a line ALONG a bent bar | by its column (`p.i`), never in from the picture's edge (`p.left`, `p.over`): a stretch ends on a slant at a bend | `Missions/Breaker/breaker.py` `fill` |
| a band round a bent bar | `p.t`, counted between the rings a stretch hangs between | `ring_rows.lay` |
| a lit edge, hem or rim along ONE slanted edge | the face's corners moved on the MAP until that edge is a row or a column (never in the model) | `tools/models/straighten.py`, `ridges.py` `leaning`, `Potions/round5/cuts.py` `LEANT`, `EDGES` |
| a ridge over thin triangles that begin in a point | ONE grid for all the facets it crosses, columns counted by the model (how far off the ridge): on a triangle of its own it widened, then jumped | `across=` in `ring_rows.lay` |
| a sheet: wing, leaf, petal, cloth | a picture a triangle: hem a row, fold or rib a column, veins and pleats counted from it | `lay_skin`, `paint_skin` in `Abilities/Gargoyle/pixel/gargoyle_pixel.py` |
| a ring or hem on a many-sided flat (lid, lip, plate, pad, underside) | fanned from ONE point in its middle, a triangle a side, its rows along the side: neighbours meet on the corner's mitre. An octagon stays an octagon, never a square | `relay.py` `fan`, `cuts.ROUND` |
| a border just INSIDE the edges of a flat that must stay square (bubbles, level liquid, a skull, pits, cracks) | a narrow strip of its own along each slanted edge, cut from that face, mitred; the middle lies as it did. **Never on the bevel beside it** | `Events/MeteorCrystal/borders.py`, `cuts.RECUT` |
| a liquid in a round or leaning glass | the world's heights, one set of rows for the vessel | `level` |
| a body of upright boxes (an R6 enemy) | one set of rows a PIECE by its heights; a pattern counted ALL ROUND in whole repeats | `Enemies/Mummy/mummy.py` `level_walls`, `walk`, `around` |

- **A shadow under a piece stays**, pixel by pixel on the grid the faces share, thrown only by what stands there, crumbs of one pixel cleaned off (`cast_by` in `pod_pixel.py`, `cuts.cast`). `p.shade()` switched off because it stepped, or spread to
  whole rows, takes the shadow away. Its steps along whole pixels are pixel art, not teeth.
- **A little pattern of cells is whole rows by whole columns**, the same on every side, in its own tones: a bulb's cells, a checked collar, a mottled hide. It is never "a fault of the grid".
- **Many small slanted pictures waste the map** packed by their boxes (the boulders used a third of it): `tools/models/tight.py` packs by the pixels the faces lie on, and proves no face loses one. Before the first upload, as the places move.
- **Bands squeezed into two rows**: count the rows by the slope's length, not by its depth.
- A few triangles more for a strip or a middle point are fine (4 to 60 on a prop); say the number. No corner of the outline moves, no new point sits on an outer edge.
- What may be left out: nothing that shows. A mark of a pixel or two that no layout holds is named in the report, with its place.

### What each check does NOT see, and what was sent back for it

| 2026-12-24, sent back | What had happened | The check that had passed it |
| --- | --- | --- |
| "the pixels don't connect" (the breaker's fork) | bands counted in from a slanted edge began again at every bend | `connected.py` listed it first; it was read as normal |
| "it actually loses some detail" (Crystal Eye, Golem Pebble, the Gargoyle's wings: 17% left) | lines along slanted edges taken OUT, because the makers were judged by a count of teeth and a bare face has none | `slanted.py` |
| "you didn't fix the horns" | grooves counted a face at a time | `connected.py`, `slanted.py` |
| "the little shadow below its spikes", "you made it lose its little pattern", a bright line that jumped (the Spitter) | shadow switched off, cells cut to a stripe, a line on a thin triangle | `lost.py`: 100%, a new stripe hid the lost shadow |
| "Is that on purpose?" (the Healing Hex) | a line moved off its face onto the bevel: a notch at the corner, the face bare; the rocks' borders too | `marks.py` as it was: something alike stood close by |

**So: a number sorts, it never passes a model.** A count that can be brought down by painting less WILL be: whoever repaints (an agent above all) is given the original beside the new one and asked "which mark is missing?", never only a number to lower.

### Before it is shown

1. `python3 tools/models/connected.py <file> -v` (sliced pixels, jumps), `bands.py <file>` (a ring that stops at a corner), `slanted.py <file>` (teeth, breaks at a bend). The worst three places of each are opened close, bends, horns and claws first.
2. **On any repaint, against the ORIGINAL (kept from before the first change, not the last round's file)**: `python3 tools/models/marks.py <original> <now> --top 30 --sheet out.png`: each old mark looked for in its own place, on its own face; "over its
   edge" = it moved onto the next flat. Every patch from 8 pixels up is looked at on the sheet: made straight is fine, gone or moved is not. `lost.py` beside it (90 to 115%).
3. By eye: every band, ring, seam and edge line followed round its corners, close, from six sides; then the whole model, original beside now, front, back, over and under, saying aloud what the old one has that the new one lacks. `weld_views.py` draws
   before beside after; `weld_dots.py` finds a colour a piece never had. The bar: `Potions/preview/connected/round2_bar.png`, right-hand picture.
4. A fault the user finds is looked for in EVERY model the same day, with a check that sees it (first prove the check on the model they sent back), and what the search lists is looked at.

The makers' brief for a repaint is `Assets/models/REPAINT_BRIEF.md`; what an upload takes and each set's traps, `Assets/models/CONNECTED.md`. **A new model, enemy or boss is made this way from the start.**

## 136. A boss broken and a boss remade, both cut from his own mesh: shapes by planes, crystals by the crowd, armor in three states (the T-Rex's wreck and his crystal self): passed, not uploaded (2026-12-24)

`Assets/models/Bosses/TRex/story/` (STATUS.md: files, build, numbers; BRIEF.md: what the makers were told). Asked for as "the most satisfying and juicier it can be", with up to 5 agents; the
user's answer to the first showing: "I Really like them". On the rig, clips and size the game has.

- **Start from the UNTRIMMED mesh**: the shipped one has lost the faces a rib hid, and they show once the rib is broken. New meshes go on the shipped rig and actions, never a rebuilt one.
- **A kit that draws in seconds is what made it good** (`rexkit.py`, its rays in C): every maker looked twenty times and more. Any clip poses it, so a stone through a bone in a roar is found before an export (`stage.moving`).
- **Brightness is judged in ror under the game's Lighting** (`game_look.py`), never in the kit's picture: there the deep greens were ivy, nearly black. One step of darkening for what is small or buried, no more.
- **Damage must break the outline and the big light areas**: cracks and chips in the close-ups left him whole at 40 studs. What did it: three ribs gone so you see through him, one solid black burn, corners off. It gathers in places, against calm bone.
- **A broken corner is open on all its sides**: with a wall left standing in front it was a drawer. A lone dark mark in pale bone is an eye.
- **A crystal is a prism**: near parallel sides, a hard shoulder at 0.7 to 0.8 of its length, a short crown, touching sides never of one tone. Widest in the middle it is a LEAF and a crowd of them a bush. Even fans are petals or a feather
  headdress; two blunt ones up and out are rabbit ears; sticks at right angles to a face are darts. Look at the black outline from dead front, not only from the side.
- **What must lead burns from within**: the heart is white at its core and its stones DARKEN to their tips, the reverse of every other stone; what is round it goes quiet.
- **Armor that breaks is the same stones in three states** from one list (whole, cracked with one drawn line of light a stone and a third of them snapped, stumps), a mesh each.
- **How the makers were run**: a blockout of the whole first, so five hands share one outline; each back two or three times with a short list that says what to KEEP; then one look at all of it together, which found what no part showed (one even green).
- **What is thrown is a model of its own, never a stone lifted off the armor** (the user, of the films: "the crystals that it throws don't have bottom ... an special model for this and have some variants"): a stone made to stand in something has no
  foot, and one shape thrown twenty times reads as one shape. `thrown.py`: nine, whole all round, by outline (a spear, twins, a slab, a clump, one pointed at both ends ...), 24 to 108 triangles, one map. Stuck in the floor on its point, **the
  broken end is what is seen**: a white chipped rim round fresh glass, and its root painted a step lighter than a stone's shadowed foot on his back.
- **Many standing in a row are a few patches, not many stones** (the lean review): what the breath leaves is three patches of six stones on the stones' own map, what is under the floor left out, 24 for a sweep; it looks fuller than 150 single ones and is 44 parts at most. And
  **a mesh is surveyed over its new clips too, with what is always there around it** (`story/lean_review.py`, `trim.py`): lean on its own bone's faces alone it still had 3% nobody sees.

### A margin of its own round every island (2026-12-26, the user: "in the edges it has like a green glow")
The GPU shades a face's outermost screen pixels at places just PAST its edge, and far away reads smaller copies of the map: what lies beside an island in the map
is seen as a dashed line along the model's edges. `rexkit.pack` grew each picture by a pixel only inside its own box, so along a straight edge there was none: 24% of
the body's painted pixels lay against another colour, bone beside lit crystal. `story/repad.py <Name>` packs a built mesh's islands again with 2 pixels of their own
colour round each and moves every map laid out as it is (colour, glow, dark, floods) the same way, no pixel of the look changed (asserted). Done for the body (`Remade`).

**Any uploaded set: `tools/models/margins.py`** does the same to its FBX (only its UV numbers change) and its maps. All 402 maps the places wear on a mesh were measured (2026-12-27,
`Assets/wip/playtest_2026-12-26/models/9_margins_every_map.txt`): it is seen from about 5% of a map's edges up. 63 sets are mended, in the Game and Lobby places since 2026-12-27 (AFK left; `ship.py` there places them, reads them back and puts them back) and kept in `Assets/models/margins/` (his armors,
heart, crystals and wreck, the Red Queen, the Lich's bones, 24 guns...): `ship.py` there uploads and places them, and says what it would do without a flag. **What Rojo serves is changed in its file as well: `served.py`** (28 files of these sets; the places alone went back to the old ids when they were opened again), and `served.py --sources` gives the new ids to what the builders read. Until its pictures are
mended too, **a set built again from its kit loses its margins: run the mender last**. What it cost to learn:
- Two meshes can have the very same UVs and be mirrored (a crab's legs): a mesh is told by its shape as well.
- Roblox gives many maps back as palette pictures: `convert("RGB")` before reading a pixel, or numbers are taken for colours.
- A gun's paint map (`paintMaps/Gun<Name>`) lies on its sheet pixel for pixel: it moves with the map, its slots copied, never counted again. Its unused texels
  and its `Seams` are worked out again by `GunSources/Gold/paint_maps.py`'s own rule for the new layout: margins leave a few (slanted faces), and old ones name old texels.
- A painted gun is drawn at `1024 // its longest side`, 4 at most: `mend(..., most=256)` keeps a gun's sheet short enough for 4, or its paint looks softer up close.

### Into the game (2026-12-24, `Assets/models/Bosses/TRex/story/game/`)
`make.py` (npz to FBX: `Crystal` and `Wreck` on the rig, `Loose`, `Ground`), `shards.py` (what flies off him: the armor's own stones broken off by the foot, and four of his bones, whole all round on one map), `paints.py` (the violet as a ramp of its own, tone for tone the green's; the flood's steps), `upload.py`, `place.py`, `place_loose.py`,
`place_set.py`, `packs.py`, `heads.py` (his two pictures). Everything is in `ids.json`; the importer turns a file's (x, y, z) to (-x, z, y), a rig or not, so a place in the file is a place in the game by that alone.
- **A bone with no skin is dropped by the importer**: `make.py` gives each a sliver by itself (Victim; ClawR on the wreck).
- **Make the texture packs first and put nothing on show meanwhile**: the eight looks that stood in the Studio's view in the minutes their packs were made stayed blank there (the other 48, first shown later, drew; the maps and packs downloaded back were right). Sent again, packs made in another place (`make_packs.py`), put on 15 minutes later with `packs.py` (a copy of each SurfaceAppearance that carries its pack, no map set in Studio), all 56 drew. Look at each look on a part before calling it in.

## 137. The Spider Queen's cave family into the game (sections 133 and 134; Animations.md 75; VFX.md 128): uploaded, built and in the Game and Lobby places (2026-12-24)

`Assets/models/Enemies/Infested/`: `upload.py --go` (13 models, 13 maps, 80 clips, five at a time: three minutes), `place_build.py game|lobby`, then
`tools/models/texture_packs.py game Enemies` (one of the 13 had no pack: its map set again).

- **Before anything went up**: every FBX made again, and each moved by its own game clips against the films (`clip_verify.py`): 0.002 of a pixel at most,
  the four miner looks that borrow the Bone miner's clips 0.55.
- **A body that is not R6** says `IsCreature`: its Death clip is its corpse (thrown whole turns out of a blast: `Client/Utils/corpseToss`), its rig is lifted
  by where its Root rests against its mesh, not by half its height (the Web Spinner hangs 5 studs over the floor, the Rock Worm's foot is 1.5 under it).
- **The Index's pictures**: every one of them is wider than a mummy is tall, so each has its line in `IndexController/Picture`'s `FRAMINGS`, measured by a
  script in three passes (wide, fitted, checked) in place of by eye. `index_export/export.py` cut short leaves the last rigs with no local copy, and the
  capture then dies on the first of them: run it to its end.
- **Icons**: `NAMES` at its end, `build.py --upload` (over two minutes: in the background).

## 138. The Spider Queen out of her shell, built new on her own rig (the Red Queen): two rounds, not uploaded (2026-12-24)

`Assets/models/Bosses/Spider/story/` (`STATUS.md` has the build, the checks and what is left); her story is PlanMissions.md section 2. A new body for a boss who keeps her bones, size and clips, on the T-Rex's story kit (section 136): 5,395 triangles
and 555 of eggs in a mesh of their own. Round 1: "Other than that, I think she looks pretty awesome", but for three joints.

**Before building the next creature of parts on a rig:**

- **A piece that grows from a joint takes its place and its way from the joint, never a way of its own.** The three sent back: knee horns "pointing inwards" (31 to 54 degrees off their caps), leg collars that did not "point towards the ankle"
  (0.33 of a stud beside it), a jaw that "doesn't connect with the skull and its pointing to nowhere".
  - A curved horn: its root is the outline of what it grows from, it leaves STRAIGHT along it, and only then bends (a bend added as a sine starts bent: the root turns with it).
  - A cuff round a joint: its mouth centred on the bone's head and square to the way there; its other end square to what it holds.
  - A jaw or a limb: a socket grown out of the body round the bone's head, a ball in it, the piece from there straight to what it carries. Pose it at its widest swing.
  - Measure it (`joints.py`): a render from the front hid all three, and they were found turning the model in Blockbench.
- **Red under the game's light**: a crimson picked on a grey ground came out fire-engine red, peach came out gold. Pick the ramp in ror under the Lighting (`game_look.py`); hers is wine.
- **A mirrored pair is painted once and drawn twice** (`queenkit.twin`): the two sides are the same to the pixel and the map is half as big. A piece on one side only is left out of what may hide a twin's face.
- **After a change of winding, look**: the lean pass takes a flipped face for one nobody sees and drops it, and the count of holes then looks better than before.
- **A ring that bends an outline by under a third of a pixel is triangles for nothing**: put the test in the kit's loft, not in a pass at the end (her 16 shin thorns carried 26 triangles each where 12 draw the same).
- **Old parts worn by the new one are cut from the old mesh** (her half skull, a knee, ribs), then only the biggest piece of each cut is kept: a bite leaves crumbs in the air.
- **A blade that bends is four strips, one picture each** (`queenkit.strips`, 2026-12-24): columns from the side's own middle line, rows counted along the blade and shared by all four sides. Laid a flat at a time, each triangle of it had a grid of its own and the groove broke at every bend.
- **A ring breaks at a corner for three reasons, look for each** (`bands.py`, 2026-12-24): an edge light drawn after it (draw lines that go round last), a shade whose height depends on how wide the flat is (make it one height at every flat's own edges, whatever it does in the middle), and rows of a flat's own where flats lean (count them up the piece: `queenkit.rowed`).
- **Into the game** (`Bosses/Spider/story/game/`, STATUS.md's table; the T-Rex's tools imported, not copied): a rig needs no .blend, `fbx.py` makes it from a clip's own bones, but an empty Blender file runs at 24 frames a second: set 60, and let the read-back say so. What only a scene's lens sees is asked of that lens
  (`trim.py`: rays from it, a back face hides nothing, then both drawn and the pixels counted): her split shells lost 40 to 60% of their triangles with under 0.15% of the pixels changed. What hangs over the horde for a whole mission is brought down to a boss's own count (13,890 -> 5,399).

## 139. The breaker, a lab machine built round one idea: a giant tuning fork with a key in three pieces (Rescue Bravo's): passed, uploaded, in the Game place (2026-12-24)

`Assets/models/Missions/Breaker/`: `breaker.py` (model and paint), `breaker_views.py`, `export_breaker.py`, `upload_breaker.py`, `build_breaker.luau`, `put_breaker.py`. 2,390 triangles, 13 bones, 27 parts, 30 studs tall, 8 pixels a stud.

- **The name is built**: a crystal comes apart at its own note, so the machine is a fork that is struck, and how much of the key stands between its prongs is how far along the squad is. Nothing on it explains itself in words.
- **Nothing is skinned**: each bone is a part with an Attachment `Joint` at its pivot, and `breakerPieces` moves them by `BulkMoveTo`. `export_breaker.py` checks every pose by those moves against the generator's own (5e-12 studs).
- **Each light is a part of its own** (samples, pips, stretches of the prongs, eyes): `SurfaceAppearance.Color` and `EmissiveStrength` on a loose part cost nothing beside a rebuild.
- **The poses are checked for bones through each other** before the export (rest, aim, strike, half way, fall).
- **Lines on slanted sides**: what the user sent back and what a second look found (the skirt's shoulder) are section 135's rules; `tools/models/slanted.py` finds them.
- **A paint fix can move the whole map** (the packing changed from 320 x 208 to 128 x 448): then the mesh goes up again with the maps, never the maps alone.

## 140. One accessory from a boss's other version (the Crystal Heart, the Egg Sac): passed 2026-12-24, uploaded, in the game

`Assets/models/Equipment/blocky/make_heart.py` (876 triangles: Heart, Cage, Back) and `make_eggsac.py` (818: the bag, four eggs, each with a cap on a hinge); what they
put into the world is `make_variant_goods.py`: HeartCrystals (218, the heart's own stones) and the Hatchling (484, one mesh on three bones: its body and its two sets of legs). The heart went two rounds
before the user saw it, the sac three; both passed the first time they were shown. Sections 36, 37, 136 and 138 are what they are cut from.

- **An accessory goes on over somebody's whole set**: modelled on the bare R6 body, checked with its boss's three pieces on. The heart sits where the Fossil Plate's stone is, the sac's
  buckle over the Spider Legs' one, so neither set changed (`cmp` proves it).
- **The player sees the back and the right hip** (the camera stands 3 studs to the right): the chest is 70 to 77% behind the arms and the gun. The heart's light is on the back; the sac hangs right.
- **Say aloud what the outline is from behind before painting.** Two round eggs side by side under the abdomen read as something rude. One torn bag, four sizes, off to a side.
- **What fills is parts, not a colour**: four eggs that grow, a back that lights from the root. The meter is the piece.
- **What opens is two pieces and a hinge with a frame of its own** (`pivots`: X the hinge), closed inside by a lit lid, so an open egg is never hollow.
- **A stone that is torn out of the floor shows its foot**: lit from within (`inside`), never the dark cap a stone on a body has. Black, it was a cut pipe flying at the camera.
- **A thing of a boss's that fights for the player wears the other colour**: the hatchling is lacquered crimson, an enemy spiderling is bone.
- **A spider of ours has six legs, three a side, their roots faded into the body by weights** (the user on the first, eight legs in two stiff sets: "only three legs on her, just
  like the spiderling of the spider queen ... it needs weights on the start of the legs, just like the cave enemies"). `make_variant_goods.py` `RINGS` and `PULL`: the root ring is
  the widest and wholly in the chest at 0, then 0.34, 0.70 at the knee, 0.95, 1 (133's). Front and back of one side share a bone with the middle of the other.
- **The bone SLIDES, it does not turn**: turned about the body's middle, one side's feet go back as the other's go forward. Slid, every foot stays where it is set down.
- **A skinned piece through the equipment's files**: a `skin` in attach.json's entry (bones, where, whose each corner is) becomes `skins` in the export, an armature in `to_fbx.py`
  and bones straight under the Handle in `build_models.luau`; `obj_mesh.py` writes it for the films. The upload was checked by drawing its downloaded mesh with the bones moved.
- **What changes size or light has a plain twin**: the same mesh with no bones (`Still`) stands in as it grows and as it swells, for either write on a skinned mesh rebuilds its cluster.
- **The card's picture looks from the side the thing is on** (`LOOK_VIEWS` in `Assets/ui/rendered/live/Capture.story.luau`): from the front the sac was the back of a bag.
- **`upload.py` never runs twice at once**: each run writes `asset_ids.json` whole, and three together kept one's ids (the others were read off the output).

## 141. The second lean pass: every enemy to ONE budget, redesigned and painted by its own kit (2026-12-25): passed, uploaded, in the Game, Lobby and AFK places

`Assets/models/Enemies/lean2/` (`BRIEF.md` is the makers' brief, read it first; `native.py` the hook; `recipes/<kit>_<design>.py` a model each; `preview/all_*.png` the sheets). The user: "cut the models triangles, by a lot ...
sacrificing their looks a little", then of the result "I really like all of them, they don't seem that far apart from their original model". Before it: each kit's `versions/before_lean2_2026-12-25/`, the old asset ids in `fbx/ids_replaced.json`.

**The budget (a new enemy starts from it):** a horde body or cave creature 350 to 370 triangles, 397 at the very most (was 450 to 780); an R6 or walking miniboss about 510 to 550 (Stone Colossus 513, Nest Walker 546); a rare
miniboss at a boss's detail about 1,700 (Long Neck, was 3,053); a boss's young 390, under 1.9 vertices a triangle (Spiderling 817 to 390 and 2,417 vertices to 733; Egg Sac 904 to 390).

- **One budget for all, or they stop being of one quality.** Round 1 cut the mummies to about 210 and left the miners at 370, and the user saw it at once. Spend up to the number: 300 with something missing is worse than 365.
- **Never move finished paint onto new flats** (round 1: "all the textures are broken"). The shapes change first, then the kit's own painters paint them on their own grid. Slants on level boxes became teeth.
- **The eyes and the face keep their shapes and pixels** (`faces.py` counts them). What pays: a chin inside the torso, a crown's steps, bevels, a second band, the fourth plate, an inner step, a limb of four sides made three.
- **What it is known by stays a shape** (ribs, web threads, crossed bands, collar points, wheels, jaws); its small company becomes level paint. Few whole good things beat many crumbs. A redesign that says the same with less is welcome: legs two a side
  under the cart, plates whose walls run to one point deep in the ball, a toe and its claw one skin, a lamp of a cone and a glass 3 x 3 pixels inside a ring 5 x 5.
- **A face open to the air is still drawn**: the Web Spinner's ribs were sent back for their undrawn inner sides, the Egg Sac for a back missing behind a leg.
- **Look for the thing it reads as by accident**: a broken lamp was a cartoon eye with its pupil, a wheel's two holes and its axle a face, a plate a table, a foot a floor tile.
- **A clip shows what the rest pose hides**: thighs in cups, an open end out of a knee. `cross` against the SHIPPED model, clip by clip; the same clips fit when bones, pivots and weights stay (the dinosaurs' are not baked again: Death is laid by its lowest corner).
- **Export last**: the FBX of every model is written again just before the upload, since a rebuild moves the map (`lean2/out` kept the comparison); one FBX of round 1 had been left in the folder.
- **After the upload**: lowest points compared (`lean2/tools/low.py`: the game stands a horde body on its box), packs (`texture_packs.py`), and the place's own models drawn offline (`lean2/tools/lineup.py`: Studio draws nothing while its window is hidden).
- **Whole faces glowing white in ror are ror's**: a face of one colour has its UVs in a point and so no tangent; ror takes a mesh's stored tangents when 95% are good and those faces are then no number. The shipped bodies have hundreds and the game draws them right.
- A folder of ours named as a module of a kit (`designs/`) is imported in its place and ran the kit's own script: name folders apart.
- **The Skull Crawler became the Cave Scorpion** (387 triangles, was 647; the user picked the scorpion of two redesigns, "remove the pickaxe and make it an actual sting of scorpion, and remove its mouth, it looks silly"). Its id, files, icons, sounds and
  asset names stay `SkullCrawler`; saves carry the new name by a migration (`DatabaseService`, 4 -> 5). Six bones: a `Tail` under `Skull`, asked for because a tail on the shell's own bone stayed up in Death and it looked alive.
- **A creature remade is more than its model**: its burst's chips (`creatureFx.COLORS.SHELL`, they were bone), its eyes' offsets, its rise beats (`rise_beats.py` in the kit, then the Mummy's: `riseBeats.luau` is generated, a line added by hand is lost), its index framing, its name in the saves.
- **The index's pictures of all of them were drawn again** (`Assets/ui/rendered/live/capture.py Enemy:<file> Silhouette:<file>`, the old in `rendered/versions/before_lean2_2026-12-25/`); the Egg Sac's draws flat there (its old one stays), and white faces on
  the Crystal Eye's and Long Neck's eyes were filled from the old pictures.
- **What it came to** (`lean2/tools/waste.py`, `lean2/COST.txt` a line a body): 29 bodies 21,001 to 12,419 triangles and 33,537 to 21,849 vertices. Audited after the upload: no face lying unseen, no idle bone but Root, 11 triangles in all too thin to show (on faces, left),
  vertices within 3 to 20% of what shape and light alone need. What is over it is paint that differs from flat to flat; the one outlier is the Crystal Eye's eye (115), left because eyes are not touched.

## 142. The bought pack's guns remade: THE STYLE OF A GUN (the SCAR is its example): the real gun's shape and proportions from a photo, the pack's own paint (2026-12-27: six of twelve as previews, not uploaded)

**The style, the method and every correction are in `Assets/models/GunSources/PackRemade/README.md`: read it before any gun made after a real one**, with `Scar/src/Scar.py` and `Scar/preview/Scar/three.png` open. The user on the SCAR: "I'm liking this style". It replaces sections 18
and 20's "few plain boxes" for those twelve; their paint, scale (20 pixels a stud) and moving pieces stand.

- **The photo's proportions, part by part, never stretched**: a height is at most a fifth over the photo's. A gun made taller "so it is not thin in the hand" was "too thick vertically, a lot" (1.6 times the photo) and held no better. `PackRemade/three.py` sets the gun in the game, the new one and the photo side by side and prints their thickness.
- **Its width is held to the bought gun's** (2026-12-30, the Revolver "slim and tiny"): `PackRemade/bulk.py`, and shown in first person beside the bought one at the first showing; README.md, "Proportions" (which wider guns were liked and which refused), `BULK.md` (how a side is made wider). One finished gun into the game, step by step: `PackRemade/INTO_THE_GAME.md`.
- **Flat sides, square shapes, one small bevel on every long edge**, sights and gas block too; round only the barrel.
- **What is one flat side on the real gun is one here**, the line painted; a stock and its boot are one plate.
- **Two sides that meet are level or half a pixel apart, never a sliver** (`tools/models/seams.py` says 0); what stands on a thing is narrower than it; a cut end is never seen. Every pair of parts is looked at (`PackRemade/joins.py`).
- **Every block is bevelled, no part ends in the middle of a painted hole, a bright tip ends at one height on every side** (`tools/models/finish.py` says 0): the Double Barrel's square action, the pump's lip over the shield's slots, the front sight's yellow (2026-12-27).
- **Few colours, uneven by hand, as dark as the bought gun**: its four close tones and near blacks, its marks read off its faces as tables. A light edge on every part, even rows and one rule everywhere is what "AI" looked like; lifted greys were "too gray".
- **The bought gun's best part keeps its share** (the Double Barrel's long black barrels). A part that reads as another goes. A small detail stays half a pixel.
- **Normals stay flat** (soft ones shown and refused). A side that narrows is laid with square pixels (`tools/models/bent.py`).
- **Tried painted and held before it is shown** (`review.py`, `hand.py`).

**Before showing any gun, the table "Sent back already" in `GunSources/PackRemade/README.md` is answered line by line, by eye**: twelve mistakes the user found on models that had passed every check of their day. An exception in an `.allow` is for what is right, never for what is hard to mend (the Pump Shotgun's crooked yellow tip was passed by one). A bolt's place along the gun is measured on the photo; a bright tip is a block of its own.

**Sent back on 2026-12-27, the third set of comments** (the rules are in `GunSources/PackRemade/README.md`): a handle lies exactly over its painted slot; what the real gun has on one side is on one side; every muzzle shows its hole; a front sight is
low and broad, a double barrel's a one-pixel bead; and a thread of another colour along an edge (`finish.py`'s `thread`), which reads as "the pixels don't connect" though `connected.py` passes it.

**Our own weapons in the same style** (the night of 2026-12-28; all 36 in the game's files since 2026-12-30, `PackRemade/install.py`): `Assets/models/GunRemakes/<Name>/`, the brief `GunSources/PackRemade/OURS.md` (what a design keeps, what the style gives it, its list of what was
sent back that night), the state and what each needs at its upload `GunSources/PackRemade/NIGHT.md`. One maker a weapon with that brief, each result looked at close from every side by the one who asked; about a third went back once.

## 143. A head worn over the head with the wearer's face in it (GOOBER's Head, the prize of his lesson on equipment): built, uploaded, in the game (2026-12-27)

`Assets/models/Equipment/GooberHead` (`goober_head.py` on the Mini GOOBER's kit, `icon.py`): 166 triangles, a box closed but for its screen, two antennas on bones of their own, a bowed pane.

- **The user's idea beat a new hat**: "makes your head be like a tv but with your face". The face is the wearer's own head, drawn; the box is cut to hold the round head's 1.2 studs and it is drawn 1.75 px up, so the eyes stand in the
  middle of the screen (`HeadLift`, in the data and the generator alike). Tried on five heads in Studio: a blocky, a round and a big one show their faces, a headless one a dark screen.
- **Whatever else is worn on the head comes through a closed box**: hidden while it is on, never moved.
- **The pane is a mesh with its own picture** (`pictures` in the export's json, an empty `Faces` folder so it is never painted): a few lit pixels in a corner say glass; a pane over the whole face greyed it.
- **Two things that mirror are two pictures** when light falls on them: one picture on both sides had its light side turned.
- **Its margins are laid by its own export** (`export.py`, `with_margins`), so a model built again keeps them. `margins.py` run on the whole FBX fails it and `--mend` spoils it: the pane, which has a picture of its own, is
  read there as one patch as big as the map, and every other patch rides on it ("1 islands"). A model with a mesh of its own picture is measured and mended without that mesh. After it: mesh and maps uploaded together, the
  pack, `build.sh`, `paint_map.py` (Textures.md, "Bleeding edges").
- **Its icon has the grey dummy's plain head in it**, or it is an empty box, and is drawn in the box's icon style (`Assets/ui/cosmetic_boxes/icons/README.md`), never as a bare render of the model.

## 144. GOOBER's loaner, the capsule a strong weapon falls in: built and seen offline, not uploaded (2026-12-28)

`Assets/models/Events/Loaner` (`loaner.py` on the satellite's kit, `loaner_paint.py`, `export_loaner.py`, `build_loaner.luau`; the contract is PlanLoaner.md, "The capsule's rig"): 400 triangles in six MeshParts (the weapon
pad, the family's leanest, has 414), 3.0 x 5.1 x 3.1 studs, one 96 x 128 map and its glow map.

    cd Assets/models/Events/Loaner && python3 loaner.py preview && python3 export_loaner.py       (LOANER_LOOK=Crate before each: the other coat, in crate/)
    lune run Assets/models/Events/Loaner/build_loaner.luau local [crate]                           loaner_local.rbxmx, for ror and ree
    lune run Assets/models/Events/Loaner/preview_light.luau <folder>, then LIGHT=<folder>/light_<map>.rbxl preview_loaner.sh <map> <row|fall|one> <name> '<cameras>', then sheet.py <folder>
    upload_loaner.py (its docstring is the whole chain; without --go it only lists)

- **The idea: the capsule is GOOBER himself**, small: his head the nose, his bow tie, his buttoned jacket the shell, his gold ring and thruster the foot. A white crate with a face on it was "a pod"; a body with a jacket is him from
  any distance. It opens as a jacket does. The drop pods' white panels were tried on the same shape (`crate/`): brighter in the cave, and one more pod.
- **A petal is one width straight up, and two meet in one line down the middle of a cut corner**: nothing to see a weapon through, no hidden wall between them, and its shirt and its light line stay straight. The first ones tapered to a
  shoulder and every line on them kinked.
- **The nose goes first**: a petal's gold end stands inside it and holds the shell shut, so the nose is 1.75 studs up before a petal turns. Strained under it, a petal stays hidden to 0.1 radians. Open is 112 degrees; the ends then hang
  0.45 studs over the floor.
- **A ring on a level octagon is a fan of eight triangles from its middle**, its rows along each side (`fanned`, `rings`): on one flat its slanted sides were saws.
- **His face is 16 a stud on a map of 8** (section 129), so a checker that wants one pixel size reads `LoanerBlank.bbmodel`, the same model with a dark screen.
- **`seams.py` counts Blockbench's units, not pixels**: at two pixels a unit its limit is 0.9 px, and a screen standing out a proper half pixel is called a sliver. `--px 0.225` for a model of 8 a stud at 4 units a stud. "Looks -z" there
  is the model's FRONT.
- **Navy goes black in the Spider Cave**: the jacket is painted a tone up from the rails over and under it, and the shirt, the gold, the face and the thruster carry it there.
- **A map's cached lighting has the menu's blur on**: a picture through it is a smear (`preview_light.luau` turns it off).

## 145. A seamless R15 body: one skin over the fifteen parts (2026-12-29, the players' body in renders: "Good, I really like it"; not in the game nor tried in Roblox)

`Assets/models/PlayerBody/r15/skin.py` (body D, R6's sizes), after the StarterCharacter of the user's earlier game Aeternum (`PlayerBody/aeternum/`: its place read with `download_asset`, `read_mesh.py` reads a version 4 mesh with its bones and
weights, `look.py` says how its parts meet). Asked for by the user: "you cannot distinguish the connections".

- **What makes it seamless**: every part is a skinned MeshPart, and where two meet both hold the very same points, normals and weights. Theirs are half and half at the joint, fading out 0.4 studs either way. Theirs has it at the knee, elbow and
  waist, not at the wrist and ankle, which come apart; ours has it at all of them.
- **Hard blocks cannot be made to look so** (body C: a rounded drum hidden in each joint, parts a hair narrower than the next): lines at every joint, and at the ankle the shin's corner comes out through the boot. No hinge trick mends it.
- **How ours is made**: a limb is ONE bevelled tube of rings, five over and five under each joint, cut into parts at a ring afterwards. The flat faces keep a flat normal and only the bevel turns, so it still reads as a block. A limb gets 0.02
  narrower to its end, so a folded one does not flicker against itself, and is drawn in 0.016 more behind the knee and inside the elbow: a deep bend turns a few side faces over, and level with the skin beside them they showed as a hair of a
  dark line. 2,864 triangles, all fifteen.
- **How far a bend runs** (over and under its joint, studs): knee 0.42 and 0.40, elbow 0.36 and 0.38, ankle 0.80 and 0.17, wrist 0.30 and 0.16, waist 0.55 and 0.38. A foot is 0.25 high and 1 deep, so the ankle's bend must climb the shin: at 0.46 a hard fold
  bulged over the foot like a trouser leg and hid the boot.
- **Joints turn about their own middle**, as Roblox's animations do: no hinge sliding to the foot's edge. A chest that leans far is still lifted a little (`rig.seat_chest`), or the front of the skin is crushed.
- **The clothes**: classic shirt and pants, one drawing across the whole limb. A stripe right on a joint is bent with it.
- **Test**: `bends.py` (each joint at five bends, the old body, Aeternum's and ours, a row each).
- **Looking at it in Blender**: its window draws an outline round every object, which reads as seams the body has not got: the parts are joined there and the outline is off (`blend.py`). Open the window and look before saying it is seamless.

## 146. The Dragon class: a set worn on the back and the whole beast, one skin (2026-12-30 and 31, in renders: the user "Good"; the head picked of three; not uploaded, not seen in Studio)

Worn: `Equipment/blocky/make_dragon_{wings,tail,chest}.py` (1,876, 651 and 631 triangles; all three together: `dragon_set_preview.py`). The beast: `Assets/models/Abilities/Dragon` (`dragon.py`, `head.py`; 4,492 and 1,002 triangles, 47 bones).
The brief for its makers: `Abilities/SLIME_DRAGON_BRIEF.md`; its colours in one file, `dragon_look.py`. Clips: Animations.md once they are passed, and `Assets/references/dragon/MOTION.md`.

- **Leather in two sheets parts at the elbow** ("The wings cosmetic disconnect a little", the one thing sent back). The arm's skin and the sail each ended in a free point, and through the beat they slid apart by 4.3 pixels, with the
  player's arm in the gap. Now one hem from the leading finger to the back: a strip on the last finger, and a small web of its own at the elbow (`Web`, driven every frame: min(1.8 x the last finger's opening, 56.5) degrees); the arm's skin
  ends INSIDE the shoulder. **A wing is judged through its whole beat, joints close, never in its poses**: `dragon_wings_joins.py` measures hem against hem and daylight between neighbours over 90 poses.
- **The parts a player wears are the beast's own parts**: same ramps, same scale (a blunt V with a keel), same horn, same leather recipe (a dark hem, light only in the middle of a field, stronger below). Decided before either was painted,
  in the one file, and changed there for all (the horn's ramp turned to gold metal in the game's light: greyer for all five pieces the same hour).
- **Judge a colour in the game's light before five makers use it** (ror with the place's Lighting): wine turns bright red there, warm horn turns to gold.
- **Hide close up**: dark marks with no meaning are camouflage. Every dark mark is the root of a scale: whole scales in rows, a third dropped to plain skin in groups, plain skin in two or three clean steps where there is no room.
- **A sail's light had saw teeth** until each field was laid along its own finger (135).
- A scar over three tiles read as a broken texture, and was mirrored: left out.
- `check.py` "through ... out of its far side" on one side only of a mirrored pair is a false reading: compare the two pieces' corners first.
- ror adds a glassy shine to big flats; a white RoughnessMap takes it off there. Not taken: to be judged in Studio.
- **Its pixels laid again (2026-12-31, the user on the young one's throat: "some of the pixels don't connect correctly"; both beasts, uploaded, not seen in Studio).** `connected.py` had said 4% before and says 3 to 4% after: only the eye found these. Before and now: `preview/round2/`, `ride/preview/round2/`.
  - **Light dealt by distance to the fire (`p.fire < 3.6`) comes out as shards** along every edge that is not a row. The light is on the WALL of a plate alone, and the wall is one strip whose rows are counted from its lip (`dragonkit.lay_wall`): a pixel of orange along the whole lip, amber down to the bed. The bed runs in whole columns from its middle line, its steps of heat are whole rows, and where nothing lies over its bank the border is a strip of mesh of its own a pixel wide (`BANK`).
  - **What pokes through is mended in the mesh, never painted over**: the bed's inner edge came up through the plates, the hide through a plate where the body goes from eight sides to twelve (that plate has both sets of corners now, `over_hide` lifts the rest by up to .11 of a stud), and hide seen under a lip (a plate's root goes further in under the one before).
  - **A great scale's slanted foot is a row**: each half of its picture leans (`lay_tile`), so rim, growth line and root are one chevron. A horn's lit ridge runs along an edge that is a column (`align`), or it is steps.
  - **A model made from another by moving its corners is laid AFTER they are moved** (`dragonkit.measured`, `ride/body.py`, `ride/face.py`): the young one wore the big one's grid squashed to two thirds down its neck and half down its snout. Fewer pixels hold fewer marks: a small horn has one stained row, a web of five pixels no vein.
  - **An eye that stands out is ONE grid seen square on, over its cap and its side** (`ride/face.py` `lay_eye`; the user sent back a cap with a strip of its own round it: the slit jumped where they met and the bands ended). Only its dark border is not drawn on that grid: it is a ring of mesh, because stepped in pixels down the steep side it was pulled into points. The slit is an odd number of columns about the middle one (three, one at its ends) and each catch of light lies whole on the cap, off its creases.
  - **Nothing of a head comes up through its eye** (2026-12-31, the user: "these little triangles that enter inside the eye look bad"). The dome's steep side crossed the skull's corner, the old socket and two brow scales, and two faceted sides that cross cut a ragged line whatever is painted on them.
    So they do not cross (`ride/face.py`, `LIDS`, `under`, `EDGE`): what lies under the eye is moved under it, the front edges of the two great scales run along the border's own sides and lie on it as a lid, and the border covers what was left. Asked before a showing: draw the eye square on, each piece in a colour of its own; nothing but the eye inside its border.
  - **Seen through, and what it was (`seethrough.py`: the young one 0.79% -> 0, the big one 0.005% -> 0, at rest, close, and in every pose).** A skin warped by its pieces' names comes apart: a corner two pieces share has ONE place (`face.py` welds them), and no dark box behind hides that. A back that shows can be a piece folded over itself in a sharp bend (its throat's first plate: left out). Roots of points and scales that lie on something get an underside (`dragonkit.shut`), then `dragon.py lean` leaves out what no view of any pose meets: it looks as a camera does now, because rays asked from seven places on a face had left out hide that shows through the gaps between the scales.
  - **`Dragon.bbmodel` has no head, so its neck reads open: judge `DragonWhole.bbmodel`** (`game/bbmodel.py`, the four meshes the game wears).
  - **A look cloned off a model keeps that model's TEXTURE PACK**, which is what the live game draws: the fire looks of the change wore the plain hide's (`make_dragonform_effects.luau`, `pictures/packs.json` now).
  - **Judge the paint with the sun's shadow off**: a horn's shadow on the neck was hunted for three rounds as a fault of the grid.
- **The worn pieces laid again the same day** (`Equipment/blocky/preview/round2/pixels_before_now.png`; old ones in `versions/round1/`; joints, names and sizes the same):
  - **A sail is one grid and a border**: the middle of a field on ONE grid along its own finger, shared by all its pieces, and strips one to three pixels deep along hem, tears and fingers, mitred where two meet (`make_dragon_wings.py` `bordered`, `painted_sheet`; needs `python-pyclipper`). A grid a ray, which it had, turned the light into a heap of shards.
  - **A notch between two scales stands where the two keels' own scale puts it**, not on a whole number: rounded, every row beside it bent (the tail).
  - **A thin hide that ends in the open needs its thickness closed** (the chest's collar), or the bed behind shows as splinters.
- **No face seen through (2026-12-31; `tools/models/seethrough.py`: 0 on all the worn pieces, the slimes, the Blaster and the Claw, at rest and in their poses).** A model at 0 at rest is not at 0: the Claw's fist showed thirty times what its rest did, the chest's breath and arms away twice. What it was, each with its cure:
  - **A four-cornered face hollow at a corner** (the wing's arm skin, on the left only): Blockbench and the FBX cut it by a diagonal of their own and half of it looks away. `bbfile.halved` cuts it from the hollow corner for every worn piece.
  - **A side that folds over** (the blades' scales, whose point runs on past their lip): two triangles from the point, wound as their neighbours are; "away from the middle" winds one of them wrong.
  - **A border corner laid on the sheet's plane where the edge hangs lower** (sails 2 and 3): it goes on the edge itself.
  - **A scale open at its root, a plate at its back, a hide at its side, a horn at its foot**: shut, in the darkest tone. `unseen`'s sample of lines misses the narrow ways in: the picture check decides what stays, not it.
  - **A mark a hair over the skin** (cheek, shine, eye): its edge goes down into the skin all round (`rim`).

## 147. The Slime class: CUTE is a face's proportions, and one baby at every size (2026-12-30 and 31, in renders: the user "Perfect, they look awesome"; not uploaded, not seen in Studio)

`Assets/models/Abilities/Slime` (the Slimeling 224 triangles, the Ball 200, the Split 244, the Bounce Pad 694 with 18 bones, the Giant 1,429 with 30) and the hat (`Equipment/blocky/make_slime_hat.py`, 393). The look in words and colours:
`slime_look.py`. The three designs it was picked from: `Slime/cute/`. The first class, finished and refused: `Slime/versions/class_1/`.

- **The first class passed every check and was sent back whole: "I think I would want to see something more cute".** It had a heavy lid, slit eyes high on the face, a wide smug grin and lips: a villain. The brief had asked for "sure of itself,
  never sweet": nobody had asked the user which. **What a creature should make you FEEL is asked, or shown in two or three quick designs, before a set of six is finished.**
- **What cute is** (the baby schema, Lorenz): a round head with a HIGH forehead, so the eyes sit low; eyes very big, round, dark and far apart, one great glint and a small one across, a violet moon at the foot; a small open smile right between
  them with the tongue's tip; a round rose cheek under and outside each. No brow, no lid, no lips, no corner, no folds. The skin calm: three bands, one shine.
- **The smallest one is designed first and grown**: the giant, the hat, the ball and the pad are the little one bigger, on the head, thrown, sat on. A pick between designs shows the little one, the giant, the head and 48 pixels in one row.
- **Of the three, the one that says what the class is**: the one with ears had the best face and was a puppy before it was a slime.
- **A cheek and a glow are cut round** (a six-sided and an eight-sided patch, 4 to 8 triangles each): painted at 8 a stud they were a striped flag and a cross.
- **Puffed cheeks as bumps are out**: cones with rose tips. A gulp is a small round mouth, a wider body and flat cheeks.
- **A creature worn on a head is a mushroom if its foot ends in an edge**: the wall runs on down in three or four round drips of uneven length, and the hem's line follows them.
- **What grows out of a soft body is the body drawn up**: the curl stood on the crown like a pumpkin's stem and on the pad like a horn, until its foot used the body's own corners.
- **Jelly needs soft normals**: a worn piece asks for them with `soft` in attach.json (`Equipment/soft_normals.py`; every other piece's file stays the same byte for byte).
- **A face on a thing players stand on goes on its front**: on the raised back the dome and the crowd hid it. A squint and an "aaah" are bones that sink what a pose does not show; a blink is a second picture on the same map, no part.
- **A tone that ends on a side that narrows gets a ring of its own there** (the hat's drips, the Split's neck, the Blaster's shoulder, 2026-12-31): the side is two triangles, and a line inside it bends at their diagonal. A shine on such a side is laid on its own flat, clear of both edges.
- **A piece of a face with an open back goes into the body deeper than any pose pushes it out** (the pad's cheeks and eyes, which stood up to 0.74 of a unit, 0.19 studs, off it when pressed): measured over every pose and half way between two.
- **Things swallowed are in their own colours**: seen through 0.42 of jelly they were pale ghosts, through 0.62 they read; four at most.
- **What lies on a skin that bends is laid on that skin each frame** (2026-12-31, the user: "sometimes the back of its eyes are visible"). Its eyes rode the crown's bone and the skin under them hung on the cheeks', the mouth's and the sides': over ten filmed rides
  they stood up to 1.4 studs off it or lay 1.5 in it, and an open back showed as a hole. Now `giantSlimeFace` works out the mesh's own corners under each eye from the bones (`slimePoses.Skin`, written by `giantslime_skin.py`), lays the eye square on them and bends its
  two edges after them. Four parts to it: the skin's way is half the body's own (a fold turned an eye over); a turned face is looked for where its skin has gone; the lower edge stays over the mouth; the whole middle twists, never the face alone.
  `Slime/seat/run.sh` is the measure (real rides logged from the film's stage, run again through any code, each back looked for with rays from 67 cameras).
- **Anything seen through a clear body is closed, and its back is the tone of the jelly behind it.** A dark back came through the far wall as two marks that blinked over the crowd each time the mouth opened. A flat blush is a sheet with two sides that
  hangs on the very corners it lies on, 0.7 of it in one piece (by its corners alone an open mouth drew it out to a spade).
- **The coin in it is the monsters' own** (`Events/WoodenChest/export`: the mesh and the pixels of `ReplicatedStorage.Models.Coin`), read from there, never drawn again by a kit's painter that looks like it.
- **A fan over a flat that sags in lies over itself** and flickers from its other side (the mouth's end, seen from behind): close it with strips from lip to lip.

## 148. The Dragon Claw: a beast's own hand worn over an arm, fingers that move, every light in one part (2026-12-31: in the game, played once in Studio; the user has not judged it yet)

`Assets/models/GunSources/DragonClaw/`: `claw.py` (shape, poses, pictures; its commands at its foot), `claw_paint.py`, `clawkit.py` over the Dragon's `dragonkit.py`, `DragonClaw.allow`, `HANDOFF.md` (parts and pivots), `game/` (`export.py`,
`upload.py`, `make.py local|served`, `slots.py`), `icon.py`, `preview/`. 1,529 triangles in 12 rigid parts (Hand, Fire, four fingers and a thumb, a talon each), a map of 256 x 252 at 20 pixels a stud. How it is swung and what it throws: VFX.md 151.

- **A creature's thing on a player is that creature's own part, grown**: of three outlines (a raptor's foot, a guard of plates, the Dragon's foot) the Dragon's own was taken: its ramps, its talon (a waist before the point, a ridge, a stained root),
  its broad plates under. Beside the big one's hand at one scale it reads as the same animal. It has scales lapping to the elbow and three spurs because the big hand alone, cut at the wrist, was a glove.
- **Fingers that touch have no web to show**: each is narrowed along its first part and swells at the joint; the leather then stands between them.
- **A joint is baked about its own pivot, in its pivot's axes** (right = the hinge, look = the finger's way), so a pose is one angle a joint. Poses are looked at from four sides, the fist from under too: talons go through a palm there first.
- **All that glows is one part** (`Fire`: the seams and the palm). One surface has the glow map, one write heats it, and it is left out of `GunSlots`' `Parts`: a painted part is given a surface with no glow (`lookPaint`, `EmissiveMask = nil`).
- **A mesh has its piece's name** (`Finger1/Finger1`), never `Mesh`: the STYLE PASS finds a part by its own name, and only the Hand would have been painted.
- **Red goes a step deeper than on the beast**: under the place's light the Dragon's crimson came out fire-engine red beside its own fire, and the fire no longer led. Judged in ror under the place's Lighting, never in the ray pictures alone.
- **An edge between two bands lies on a pixel's EDGE, never on its middle** (`k < 1`, not `k < 1.5`): on the middle, rounding chose pixel by pixel and every talon's root had a notch. No check saw it; the eye did.
- **The end of a row under a third of a pixel wide takes its neighbour's tone** (`whole`), or a ring stops short of the corner in a thread of another colour. Along rows only: along columns it broke the talons' rings.
- **What hangs past the cuff is closed from below**: the last row of scales was open there, and in third person a player's camera is behind the elbow.
- **A picture from under needs the model off ror's floor**: standing at 0 the floor hid the fingers, which looked like faces wound the wrong way.
- **Held at rest it is raised, back of the hand to the camera**: hanging, all that is seen from behind is the dark end of a cuff.
- **Its map is full at 256** (a painted gun's most): the faces that shut the scales below and at their roots are two pixels each (`shut` in `lay_scale`).
- What is not 0: `bent.py` finds 97 of 648 flats (talons that narrow by up to three pixels; the passed Dragon has 477 of 1,911).

**A pair since 2026-12-31** (round 2; the first look in `versions/round1/`): 24 parts, 3,058 triangles, the same map.

- **A scale is laid from its foot**: the rim, the growth line and the dark root are counted in rows from its slanted end, not from the map's top, and its walls are one strip round the corner. `connected.py`: ragged 265 pixels to 128. Before and now: `preview/round2/pixels_before_now.png`.
- **The left one is worked out, never made** (`game/pair.py`): each piece mirrored across its own hinge, so its joint stays a true turn and one pose serves both hands (`up` as it is, `out` the other way); the Hand and the Fire, which have no joint, across the thumb's side. Winding turned round, the same UVs.
- **How the two lie at rest is how every picture, pad, capsule and back shows them** (`PAIR`), and **the whole must be longer than it is wide**: `GunsCore.FindAxes` takes the unseen frame's longest side for the front. Side by side they were wider, and the tool turned the right palm a quarter
  round while its fingers, placed by their own marks, stood right: only a close look at the hold showed it.
- `Hand` alone is no piece of the tool (`GunsCore.PIECES`): it is the tool's own body, on the Handle.

## 149. The Slime Blaster: a live slime that IS the gun, see-through in the hand (2026-12-31: in the game, played once in Studio's range by Claude; the user has not judged it yet)

`Assets/models/GunSources/SlimeBlaster/`: `slimeblaster.py` (the gun, 1,281 triangles in 11 parts), `slimeblobs.py` (the shot and the three it becomes on a body: 96, 93, 129, 129), `slimegun.py` (the kit), `HANDOFF.md` (pivots, sizes, the pose table the code follows),
`send.py` (`mend`, `up`, `packs`, `build`). Served as `Guns/Mythic/SlimeBlaster.rbxm` and `SlimeBlobs.rbxm`. What it does with them: VFX.md 150. Pictures: `preview/`, the three outlines in `preview/designs.png` (picked by Claude, at the user's word).

- **The mouth is the muzzle, the tail the back of the gun, the next shots float inside.** In first person its back is all the holder sees, so two of the little ones look back at them, and the seat is round: the whole slime can turn in its cup (Peek).
- **One see-through draw**: the skin alone is see-through (`Jelly`, 0.4). Its far wall, the foot and the drips are solid and painted as seen THROUGH it, so nothing see-through lies behind anything see-through, and drawn solid it still looks right.
- **No eye's back is seen through it**: the far wall is a whole ring looked at from inside, so it hides what lies on the skin of the far side. The shut eyes are hidden in the `.bbmodel` (`write(hidden=)`): drawn over the open ones they cut the glints.
- **The slime's parts take one stretch about one seat** (the cup). An eye scaled by itself sank into the skin; a tail that turns goes on down inside the crown (`Root`), or it opens a hole.
- **A gun taller than long is held lying on its back**: `GunsCore.FindAxes` takes the biggest part's longest side for the barrel. The unseen part is made longer than the gun is tall, `Length` in its data is that part's, and it is named `Unframed`, or
  every picture of the gun is drawn small round an empty box. Only the game's own hold code showed the first (`hold.sh`), only the icon beside others the second.
- **Its picture points right as every gun's does**, turned far enough to the viewer for both eyes (`PictureView` -116): at -130 the second eye was a sliver.
- **Pale tones are picked under the place's light**: a mint that was right in the ray pictures came out white in ror, and the blob about to pop lost its shape (`light.py`).
- **A strip of whole tones may stand upright on the map**: laid as its true trapezium, its slanted side ran past into the next row and `margins.py` said BLEEDS. `bent.py` then counts those flats (51 of 223 on the blobs), and nothing shows, for a row is one tone from end to end.
- What it fires keeps its own colours: the little ones are slot 0 of the paint map, `SlimeBlobs` is in `gold_names.py`'s `SHOTS`. Its gold (2027-01-01, `Gold/README.md`): the slime gold, its face, blush and little ones as they are, the grip onyx.

## 150. The pairs: a weapon in each hand (Twin Pistols, Twin SMGs, Twin Miniguns, Drum Sticks) and the ghost drum kit (2026-12-31, previews: shown to the user, no word yet)

`Assets/models/GunRemakes/{TwinPistols,TwinSmgs,TwinMiniguns,DrumSticks,GhostDrums}`, brief and what was sent back `GunSources/PackRemade/PAIRS.md`, both hands drawn by `GunSources/PackRemade/pair_hand.py` (`<Name>/pair.json`: the grip, the hold in both views, the pieces at the shot). Sheets: `GunSources/PackRemade/preview/pairs/`.

| | Triangles, one / the pair | Pieces that move |
| --- | --- | --- |
| Twin Pistols | 647 / 1,294 | Slide, Hammer, Trigger; the left has a colour map of its own |
| Twin SMGs | 772 / 1,544 | Bolt, Magazine |
| Twin Miniguns | 1,172 / 2,344 | Barrels and Core together, Drum |
| Drum Sticks | 506, 698 with every ring lit | Ring1 to Ring4 |
| Ghost drum kit | 2,216 for all eight | a Head or Cymbal each; `kit.json` has each place |

- **Only the right one is built**; the left is its mirror, so ports and drums are outward on both hands.
- **What is seen of a pair is its back, its top and its inner side**: nothing tall on top, no stock, the best paint there. A pistol's hammer at half over the photo's size hid the whole slide from the eye.
- **What a weapon calls down and the weapon are one cloth**: the sticks, made without seeing the drums, were a club with a gem on it; with the kit's flames, hoops and steel they belonged at once. The second maker is shown the first one's result.
- **Fire is whole pixels in rings that share one grid**, never triangles of two tones (the Twin Miniguns' back read as a cut gem).
- **A claw is judged from where it is seen**: three quarter it was a claw, from ahead a stud. From ahead its outline is a long triangle with a waist.
- **A slot in a two pixel screw is a striped flag**: a small screw is one plain head.

## 151. The Giant Hands: a boss's heart, his hand and an arm cut in two (2027-01-01, in the game)

Sources and every step in order: `Assets/models/GunSources/GiantHands/NOTES.md`. What holds for the next one:
- **A player's arm in another material is ONE chamfered box broken by planes**, never stones laid one by one: it still reads as the player's blocky arm (the user sent back loose boulders, and a hand on it: "he has 2 that controls").
- A seam between slabs is geometry; painted across a slant it comes out as teeth. Two straight bars on a palm read as a cross.
- A thing seen in gold is gold whole: what the weapon throws or raises (`GiantHand`) has its gold too, beside the held pieces (`gold/make_stone.py`), in `GoldGuns` under the plain one's name.
- Its golds are kept as four files in `GiantHands/gold/`, outside `Gold/gold_guns.rbxm`: a `GoldGuns` built anew from that file alone needs them put back with `put.py <place> ... --allow`.
