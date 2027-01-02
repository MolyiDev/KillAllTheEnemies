---
paths:
  - "Assets/models/**"
  - "Assets/animations/**"
  - "tools/rig/**"
  - "tools/models/**"
  - "Models.md"
  - "Textures.md"
  - "Animations.md"
---

# Models, rigs, equipment pieces, clips

- **NO BLOOD, WOUNDS, RAW FLESH OR SEVERED PARTS on any model, texture, icon or concept prompt** (`ContentRating.md`, Textures.md's top): a torn end is a clean cut or a dark hollow with something in it, a head as a prop is a mask.
- **THE HOUSE STYLE: every new model and texture is in it unless the user asks for another** (Models.md, "The house style"; settled 2026-12-22 with the 64 of round 5): open its
  sheets first. A kind's section gives its numbers, joints and hold, never an older look; an R6 horde enemy alone is painted calmer.
- **EVERY NEW MODEL'S PIXELS CONNECT ROUND ITS CORNERS** (Models.md 135; the user, 2026-12-23: "always"): shape, then ONE pixel grid shared by the faces that meet, then the paint on it, so a band, ring,
  liquid or edge line runs on over every edge at one height. Never a picture or a grid of its own a face, and never finished paint moved onto a grid. kit5 does it (`Relics/laid.py`); another kit uses
  `laid.make_class` or `Equipment/connect.py`'s way. Before showing: `tools/models/connected.py` (`ragged`, `jumps`), `bands.py` (a ring that stops at a corner), `bent.py` (a column that leans left then right on a side that narrows: 0), then each band and edge line followed by eye, close, from six sides.
- **NO LINE, SHADOW OR PATTERN IS GIVEN UP FOR IT** (Models.md 135; five mends sent back on 2026-12-24): a line that comes out as teeth along a slanted edge means the FACE is laid wrong. Lay the face (135's table says how for each kind), on its own flat; never leave the
  line out, "let the facets' tones mark the edge", switch `p.shade()` off, spread a shadow to whole rows, cut a cell pattern to a stripe, or move a border onto the bevel. **Any repaint is compared with the ORIGINAL, mark by mark**: `tools/models/marks.py <original> <now> --sheet out.png`,
  each patch looked at. A count of teeth or of detail alone passed every one of those five. Brief for makers: `Assets/models/REPAINT_BRIEF.md`.
- **A MODEL ROJO SERVES IS CHANGED IN ITS FILE, never only in the place** (every `$path` outside `src` in the three project files: `Guns/`, `Abilities/*_models.rbxm`,
  `equipment_models.rbxm`...). A part changed in Studio alone looks right until that place is opened again: Rojo then puts the file's ids back (2026-12-27: 158 gun and ability parts, minutes before a save).
  The file, then what its builder reads (its `ids.json`, its `upload.rbxm`), then the places. Mesh, map and texture pack ids: `Assets/models/margins/served.py`; `rojo build` and a search for the old ids says if any is left.
- **NO FACE IS SEEN THROUGH** (the user, 2026-12-31: "some triangles see-through around the eye ... make sure this doesn't happen in any of the models"): `python3 tools/models/seethrough.py <model>.bbmodel --sheet out.png` (3 s; a worn piece on its body, a moving one in
  its poses too) before every showing and every upload: 0, or each spot named. It finds the first face the eye meets being a back, which no other check does.
- **NO BLEEDING EDGES: every island of every texture, glow maps too, has 2 pixels of margin in its own colour, and no pixel is left clear** (Textures.md, "Bleeding edges", read before a texture is laid out; the user, 2026-12-27). Before any upload:
  `python3 tools/models/margins.py <model.fbx> <colour.png> [glow.png]` (or a `.bbmodel`) says ok, or `--mend <folder>` makes it so, last, after every other step. A gun that can be painted: `--most 256`, and its paint map and `Seams` written again.
- **Models** (each kind's section is the method: read it first). Enemy rigs: `tools/rig/`, Models.md 7-8; **a
  horde enemy is R6's parts at R6's size, square-edged with the round head as eight flats of four pixels and soft normals (the lean pass, Models.md 120), sculpted where its design has a
  thing (a brow and jaws on the head, cloth proud of the flesh, a hole with what is in it), the paint restrained, no
  spikes or claws** (Models.md 92, whose method comes first, and Textures.md 4, "An R6 horde enemy": never
  a body of its own, never bare boxes or a face of paint alone, never limbs thinned to fit under cloth; **350 to 370
  triangles, one budget for all** (Models.md 141: read it before any enemy)). A new one starts from `Assets/models/Enemies/Zombie/zombie.py`, whose head, jaw, torso, arms and legs
  swap (`DESIGNS`); **"variants" asked for are whole different designs, each finished as if it ships**; before one
  is shown: every build check, `cross`, `unseen.py`, the FBX read back, and each new piece seen in Blockbench from
  over and under it (it and the game draw one side of a face, the offline renders both). **How its pieces MEET is
  judged piece by piece in Blockbench** (Models.md 93, "Before building the next one", from the mummy, whose folder
  is the newest kit to copy: a loose end, a knot, a beard is its source's own mesh carried on at its thickness, never
  a block of its own; a band or a collar goes all round the part at its full width; nothing passes through anything;
  few named pieces), and **"the most optimized" is three lists, not the camera survey alone** (93, step 10: a face
  under half a pixel is triangles for nothing). Blockbench:
  `Assets/models/GunSources/StarterMinigun/bbrender.py` draws a `.bbmodel` offline, the Blockbench MCP edits the user's
  open tab (`blockbench_load.js`), Models.md 18; **Blockbench turns a mesh about Z first and a cube about X first**
  (compare each mesh's bounds in the tab after the first load, Models.md 59). Guns: `GunSources/BlockyPack/`
  (Models.md 20-21; **a gun made after a real one: its shape AND proportions from a photo of it, never made taller, its WIDTH the bought gun's (seen in first person), flat sides, one small bevel, no part a sliver out of another (`tools/models/seams.py`: 0), every fitting whole on one flat (`tools/models/seated.py`: nothing under 0), no two bodies biting into each other (`tools/models/overlaps.py`: every line a joint you can name), every block bevelled, no part ending inside a painted hole (`tools/models/finish.py`: 0), the pack's few colours, the SCAR its example: Models.md 142 and `GunSources/PackRemade/README.md` first**; an invented one: few plain boxes, a taper a mesh, never steps of boxes; grips placed by running the hold code on
  a stand-in first, Models.md 23; **`check_winding.py` passes before an upload**: Roblox draws one side of a face, the
  previews both); hand-painted guns on `GunSources/painted/gunkit.py` (Models.md 19). Equipment
  (`Assets/models/Equipment/`, 0.125 studs a pixel; Models.md 22, 36, 37, 41, 62, 73): **the head is round**
  (`bbfile.HEAD_PROFILE`), a piece goes round a body part, never through it, no flicker, a boss's miniature is measured
  from its mesh, the fit prints a count for each rule (read them first); **never write a property into a model file by
  hand** (`ResampleMode` left every MeshPart a blank box: count blank MeshParts in a playtest after any change; **make the texture packs
  before the build with `tools/models/make_packs.py`, put many files with one save with `tools/models/put.py`, and run `tools/models/texture_packs.py` after (`wear_packs.luau` writes packs into built files, `texture_packs.py --mend` mends what is built in Studio)**: Roblox refuses a big batch and only the live game shows it); import
  `make_rex.py`, never run it for its kit. Generated creatures and placed models (Models.md 42, 57, 68, 72, 77):
  **pieces are connected**, **variety is poses of the one mesh**, **a loose budget still asks for the most optimized
  model**, **a fitting (hinge, lug, pin) is modelled as what it is, never a plain box**, and **a face open to the air
  is never left out** (the user turns the model over in Blockbench: only what is wholly inside another part goes).
  **A painted model's pixel is measured, never taken from its docstring** (`tools/pixel_density.py`, with the scale
  the game draws it at: a `ScaleTo`, a `CollisionSize` it is grown to): 8 a stud in the game, never finer because the
  model is big (Models.md 90).
  **A relic or a prop seen close**: Models.md 131's list first (`Relics/kit5.py`): the bosses' paint with no bare face, every
  tooth, claw and spike the house's (never a bare pyramid), a tooth out from under a lip that hangs over it with its root inside the mouth, what grows out of a body built into it, one model at a time with a
  maker of its own. References: `round5/` of `Relics`, `Potions` and `TraderRobot/goods`; **never those folders' older files**.
  **An R6 enemy's clips** (a horde type's Idle, Walk, blows, Spawn): Animations.md 55's "Before authoring" list first,
  then its legs from section 56's table (`Assets/animations/R6Reference/legs.py`): **a walk's leg hangs ahead of and
  behind the hip, straight, never aimed from its foot at its hip**; curves pass through their keys, no two parts of a
  body on one number, no rule that switches in a frame. The kit is `Assets/models/Enemies/Mummy/anim_kit.py`.
  **A move of the players' R15 body** (renders only until the user says otherwise; Animations.md 84 and 85, the kit `Assets/models/PlayerBody/r15/`): never a run, walk, idle or jump (each player's own pack plays those). A port of an R6 move keeps
  its CHARACTER first: `bull.py` lays what fists, feet, chest and head range over beside R6's, before the joints are made good. Then `snaps.py` (no joint's speed changes over 12 degrees from one frame to the next; the user goes through it frame by
  frame), `inside.py` (nothing in anything), and a stride of both bodies in one picture. A leg is solved a whole stride at once and blended as joint angles, never a foot chased a frame at a time.
  **A gun held on the R15 body**: Animations.md 86 (the pose: `hold.py`) and 87 (how it MOVES: `gunlayer.py`, a layer over the player's own run, measured beside people with `motion.py`). A hold is never shown as a still pose alone: standing, firing, running, stopping, sideways.
  **A boss's clip** (Animations.md 88, the table first): the whole body does what the hands do, one idea a move; a force pushes him ONE way; nothing moves before the blow lands; a hand that
  travels has a wind-up, a curve and a hit; no hand in a body over 0.5 studs (`inside.py`); what lies on a floor is solved against that floor. A rough of the body alone before any final.
  **A creature's blow**: look the real move up first (Animations.md 35, "Before authoring a creature's blow"). A
  reference animation the user sends is rendered from every side and above first (`tools/reference/render_motion.py`,
  Animations.md 46).
