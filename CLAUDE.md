# CLAUDE.md

## Project Overview

**Kill All The Monsters** is a co-op Roblox wave-survival shooter. The loop follows Roblox's *Survive a Million
Monkeys* (counted waves, run cash spent on weapon / ability / defense upgrades, barricades and turrets, a class picked
in the lobby) with **many more enemy types**; the number alive stays capped at about 255 (below). Players queue on a
pad in the **Lobby** place and are teleported together into the **Game** place to survive escalating waves. Luau on
`jecs` (ECS), `Ignis` (loader and lifecycles), `Signal`, `Butler`, `Blink` (network codegen), `vide` for UI; packages
via Wally.

The look is **not anime and not pixel art**: stud-style maps (LEGO-like bricks at real scale), a sleek modern UI. The
designer's UI spec is `UI Matt.rbxl`, inventoried in `UIMatt.md`. `Plan.md` is the status and the deviations still to
make from the code this started from.

Three reference games in `../`, each still worth reading:

- **Anime Zombie Survival** (`../Anime Zombie Survival`): the code this repo started from (2026-11-20). Lobby pads,
  match and rounds, run Gold, defenses, the first / third-person camera (zoom, shoulder lock), and above all **the
  enemies**: a layered nav grid baked from the map, one flowfield per player, so a crowd finds its way through stairs,
  decks and walls.
- **Ballarc** (public name Last Wave, `../Ballarc`): the most polished and studied. Source of the asset pipeline docs
  (`Animations.md`, `Models.md`, `VFX.md`, `Sounds.md`, `Textures.md`, `UI.md`, `Maps.md`), TopbarPlus, live configs
  and the Meta network.
- **BeACastleLord** (`../BeACastleLord`): enemy bodies and rigs (R6-shaped skinned meshes, hit-flash, blocky player
  body).

`performance/` holds the measurements behind engine-level decisions: read `performance/README.md` and
`performance/15-luau-idioms.md` before changing a rule below. `performance/09`-`14` (skinned ceiling, packing many
bodies per mesh, tint vs Highlight flash) are why the enemy flash is a Highlight and why that caps the crowd.

### Places

| | Place id (served by Rojo) | Old place (read only) |
| --- | --- | --- |
| Lobby (`lobby.project.json`) | 105859632802526 (the start place) | none: published over (`LobbyOld.rbxl`) |
| Game (`game.project.json`) | 113327793187086 | 104435679031452 |
| AFK (`afk.project.json`) | 74888852793140 | none |

All five are in universe **10768635421**, owned by group **34796361**. Audio and animations play only in games their
owner owns: anything uploaded by the earlier games' group (35115431) or a user needs this universe granted use of it
(Open Cloud's asset permissions, through the Studio MCP's `open_cloud_invoke`) or a re-upload by 34796361. The old Game
place holds an earlier version of this game: read its code and instances through the Studio MCP to see what to keep or
improve; never serve Rojo into it or teleport to it. The earlier lobby is in `LobbyOld.rbxl` and its place's version
history; 97384805316642 is a spare. The ids live in the project files (`servePlaceIds`, old ones in a comment) and in
`EPlaceIds`.

## Tooling

- **Formatter:** StyLua (`stylua.toml`, 120 columns). `stylua --check src` must pass.
- **Linter:** Selene (`selene.toml`, Roblox std). Excludes the generated network files, `src/PlayerModule` and the
  vendored TopbarPlus. `selene src` passes with zero warnings; keep it that way.
- **Types:** `luau-lsp analyze` with a `rojo sourcemap` and the Roblox definitions. Package types (`jecs.*`,
  `Ignis.*`) stay unresolved until `wally-package-types` runs: noise, not errors. It is not on PATH here: the binary is
  `~/.local/share/nvim/mason/packages/luau-lsp/luau-lsp`, the definitions
  `~/.local/share/nvim/luau-lsp/globalTypes.PluginSecurity.d.luau`, and the sourcemap the place's own
  (`rojo sourcemap game.project.json|lobby.project.json -o <scratch>`). The whole tree reports hundreds of errors, so read
  only the lines you changed (`git diff -U0` gives them). Known noise on every file: `for _ in x or {}` ("Cannot call a
  value ... in union"), a data file's "Expected this to be exactly 'TGun'", `DebuffsCore.IDS.X` / `NAMES` keys, a set
  of `if c then true else nil`, a `local x = t.F; if not x then x = ... end` read as maybe-nil. **What it catches that
  Selene cannot**: a `Tune.X` read with no `X` in `Tune` (2026-12-07: a rewrite of freezeFx's shot dropped
  `STREAK_LIFE` and the streaks' trails were given nil); a loop over a `Tune` table needs its type cast
  (`:: { [string]: number }`) or its keys read as unknown.
- **Network:** `blink/generate.sh` regenerates both networks (`blink/.blink` hot gameplay, `blink/Meta.blink` cold
  menu / profile / lobby / config) into `src/Global/{Client,Server}/Network.luau`, `NetworkMeta.luau` and
  `src/Global/Types/NetworkTypes.luau` / `NetworkMetaTypes.luau`, strips `--!native` from the server files (it blows
  the native code budget) and prints each network's highest reliable event index.
- **Packages:** `wally install` (into `Packages/`, gitignored).
- **Studio without Rojo:** `tools/studio_push.py <project> <place> [roots]` builds a project's script trees in a place's
  Studio from the sourcemap (Rojo pairs them by name once it connects; never run it while Rojo is connected), and
  `tools/studio_copy.py <from> <to> <path> <parent> ...` copies instances between two places' Studios
  (SerializationService, base64 through the script). Places by name in `tools/studio_mcp.py`'s `PLACES`.
- **Configs:** `python3 tools/configs/upload.py [Key ...]` publishes `MainConfig.json` to the universe's Experience
  Configs (no test universe yet; add it first in `UNIVERSES` when there is one). Key from `ROBLOX_CONFIGS_API_KEY_PROD`
  (or `ROBLOX_CONFIGS_API_KEY`) in `.env`, with `universe:read` and `universe:write`. A new config key also needs an
  `EConfigKeys` entry and an observer, or it publishes and does nothing.
- **Build:** `rojo build game.project.json -o game.rbxl`, `rojo build lobby.project.json -o lobby.rbxl`. The project
  files are JSONC (Rojo 7.6 reads comments).
- **Headless checks:** `lune run tools/lune/compile.luau src` (the 200-local limit Selene cannot see);
  `lune run tools/lune/sim.luau "$PWD"` (rounds, nav graph and flowfields on a synthetic map with a deck, a stair and a
  wall, 255 enemies through the real `enemiesUpdate`, the packer round trip, the ground warnings' footprints; it
  loads the Shared Cores with no engine, so one that makes an engine object at load, `RaycastParams.new()`, breaks
  it: make it on first use);
  `tools/lune/ragdoll.luau` (death ragdoll); `tools/lune/coins.luau` (kill coins' flight);
  `lune run tools/lune/guns.luau "$PWD"` (how fast each weapon ladder step kills, one body at a distance and a crowd of
  each round's mix, and each gun's damage a second into a boss, where no paid gun may fall under its tier's free one:
  run it after changing a ladder gun, since damage a second does not show a step down);
  `lune run tools/lune/one_gun.luau "$PWD" "<Gun Name>" [Field=value ...]` (one gun's score as guns.luau works it out,
  in two seconds: tune a gun with it, then run guns.luau once for the table; its scores match guns.luau's exactly);
  `lune run tools/lune/aim.luau "$PWD" "<Gun Name>"` (how many bodies a shot goes into, aimed plain and lined up, on
  flat ground, slopes, a deck and stairs: run it after changing how a shot is aimed);
  `lune run tools/lune/run.luau "$PWD" [players] [last wave]` (a whole run: each wave's seconds, the wave each gun
  step is bought on, each boss's fight against the way to it, the blows a player stands: run it after changing
  `RoundCore`, enemy or boss health, a starter gun or `GunsCore.LADDER_PRICES`; with `none <Class> <level>
  <pro|normal|noob>` a class's abilities are played by a bot of that skill, `tools/lune/classes.luau`: run the grid
  after changing an ability's numbers or a kind, Balance.md section 15). `Balance.md` is the method and the
  numbers to keep, section 9 the order of work for a rebalance.
- **Performance benches:** `performance/optimization-2026-11-26/harness/` runs the game's own modules in ree
  (`mounts.sh` for server code, `runfx.sh` for client utils, an older copy stood in through `Context.StandIn` for a
  before / after) and prices them with `Context.WorkSeconds()`. ree runs no GC, so judge allocation-bound work by
  `--profile alloc`, not its clock; rur's `benchmark.json` heartbeat times story Luau, and its layout timing only
  ranks. The Studio ones (`studio_*_bench.py`) drove a playtest through the retired Tripwire daemon with a 230-body
  crowd: port them to `tools/studio_mcp.py` before running them again. **What a write costs the renderer** (a
  FastCluster rebuild: glow, Material, Size, Transparency, a part or bone added or removed) is counted frame by frame
  in a playtest with `performance/scripts/fastcluster-probe.luau` (LibMP through `execute_luau`): its header lists
  the traps (the window drawing, the profiler's memory at 300 MB, a control write first); `performance/17` has every
  number.
- **Maps:** built in Studio, saved with the Game place under `ServerStorage.Maps` (a Model per `MapsCore` name:
  `PirateCove`, `GrassLands`), never mapped in Rojo. Optional `Blockers` (invisible walls round the play area: never
  floor; the nav grid covers only their footprint) and `Backdrop` (scenery moved out of the arena before the bake: the
  sea, far islands). No spawn parts: enemies drop in around the players. `Maps.md` has the look and the rule that
  matters most: **no player may stand where enemies cannot follow**.
- **The lobby's world:** `Workspace.Lobby.Map` (plaza, buildings, shooting range) is built in Studio and saved with the
  Lobby place. `tools/lobby/` reads, renders and rebuilds it offline: `preview.py dump` / `render` (the live place
  through a playtest, drawn by `ror`), `range.py` and `range_push.py` (the range's hall, generated and pushed through
  Studio's MCP server), `range_front.luau` (its front, the SHOP's own pieces lifted from the old Lobby file). `leaderboards.py` and `leaderboards_push.py`
  build the leaderboards room's boards, signs and plinths (Maps.md section 11). `dressing_room.py` and `dressing_room.luau` build the show rooms
  the classes screen's camera (the dressing room, Maps.md section 12) and the weapons screen's (the armoury, its
  `armoury` layout, section 13) go to, models Rojo maps into both lobby places; `Lobby/Client/Utils/showRoom` owns
  their camera, cut and lights, one room at a time. Lighting
  is in `lobby.project.json` (the old Lobby place's values); Sky instances are in the place. Read `Maps.md` section 9
  before changing anything there: the order of work, the plaza's kit with numbers, and what the user rejected and why.
- **The old places, offline:** `research/OldGame` and `research/OldLobby` (gitignored) dump the user's saved copies
  (`GameOld.rbxl`, `LobbyOld.rbxl` in Vinegar's `Documents/KillAllTheMonsters`): every script as a file at its instance
  path, `_tree.txt`, and `_assets.txt` (every sound, mesh, texture and particle id with its instance path, from
  `tools/oldplaces/assets.luau`). Grep them instead of reading scripts one at a time through the Studio MCP; regenerate
  with `tools/oldplaces/dump.luau` (command in its header). `research/Review-*.md` review what to port.
- **Assets:** the source of every sound, image, animation, effect and model the game uses lives under `Assets/`
  (listed in `Assets/README.md`), to be uploaded by group 34796361. Anything new or ported goes there too. **Upload
  without asking** when the work needs the asset in the game (the user's, 2026-12-05); ask first only for what costs
  Robux (a video: 2,000 Robux). An upload is permanent (Open Cloud cannot delete one), so a take still being reviewed
  is judged from its offline renders, not uploaded to be looked at.
- **Enemy rigs:** `tools/rig/` builds R6 enemy rigs into `Assets/models/Enemies/` (gitignored); Models.md sections
  7-8 for the contract and the upload. The scripts still paint the anime zombie: the stud look is a new paint pass.
- **A creature in the bosses' flat style, generated into Blockbench** (`Assets/models/Abilities/GiantSkeleton/`,
  the Lich's giant skeleton: `skeleton.py` on the Brute zombie's hull kit, a mesh a piece and a group a bone, flat
  colour from one map; `shots.py` renders it with no Blockbench). Bones join as a real skeleton's do (look the
  anatomy up first) and pieces that join are built from shared corners; a face is one frame laid out on named
  corners. A head or a set of teeth sent back twice is answered with several looks from one table of numbers
  (`skeleton.py heads`, `teeth`), side by side and in one Blockbench tab, the current one first. A face is judged
  from the floor where a player stands, a mouth with the jaw open as well as shut; teeth are their own lighter
  material with dark behind them, uneven along the row, the two sides exact mirrors. Models.md section 42. Its rig and
  clips are `anim/` beside it (the clips are numpy functions of time on the generator's own blocks; `skel_clips.py
  measure` before a film, `sheet` for poses with no Blender): Animations.md section 35.
- **A model a player places many of** (`Assets/models/Abilities/Gargoyle/`, the Gargoyle's Stone Ward statue:
  `gargoyle.py` on the giant skeleton's kit, `views.py` its pictures) is designed as ONE skinned mesh before a piece
  is modelled: a bone only for what must move (18: the hand is the forearm's, a wing two bones, its fan rigid), no
  bone for a chip or a glow, and no looks of damage unless the user asks for them (the statue's were built and taken
  out: it is one model from start to destroyed); one glow level a model. **Pieces are connected**: two that meet share corners (a face laid out on named corners, a
  limb a stack of rings), or one stands on a whole face of the other (a horn on its root's whole top), or a bone's
  end is in a socket or knob of the one before; a bar out of a face at no edge of it was sent back ("doesn't seem
  connected"). A pose is a table of places, each elbow and knee found from them; **variety is poses of the one mesh**
  (`VARIANTS`), never more models; the build fails on a piece that changes shape between poses (`bent`: "rigid on
  a bone" is checked, not meant) and prints the pieces of different bones that go through each other. A wing's
  skin runs from its fingers back to the body (look the real thing up first). Models.md section 57. Its rig and
  clips are `anim/` beside it (`garg_clips.py measure` before a film, `sheet` for poses with no Blender; a clip is
  written about the plinth or about a point on the floor the game moves, and starts and ends on PERCHED or HOVER;
  every flying clip reads one `flap`, a curve a joint as the player's wings, and `beats` prints the flap and gust
  times `GargoyleCore.FLAPS` / `GUSTS` must then be given again): a
  body that stands on something is put where its legs can hold it (`seat`), a hand hooked over an edge keeps its
  turn (`Limb.pin`), and a body that is not its own mirror image is mirrored as a state and solved again.
  Animations.md section 44.
- **A placed model with levels** (`Assets/models/Abilities/SpitterPod/`, the Mandrake's Spitter Pod: `pod.py` on
  the statue's kit, `views.py` its pictures) is one table of numbers a level (`LEVELS`) on ONE skeleton grown a level,
  one colour map for all of them, and its triangles are printed a level and a piece (`POD_PIECES=1`) before a picture
  is shown: the first build was 419 to 714 where the plan said 250 to 500 (226 to 498 now). A mouth's dark is its jaws'
  own inner faces (a block's `inner`), never plates, and faces nothing looks at are left out (`drop`). **A jaw's teeth
  are checked against the other jaw** (`bites`: rest, wide and shut): `crossings` skips a bone and its parent, and the
  jaw hangs from the head. The upper teeth hang outside a lower jaw drawn in from the lip; the lower ones are no taller
  than the room the jaws leave at rest. Models.md section 68.
- **A model there is one of** (`Assets/models/Abilities/GiantPod/`, the Mandrake's giant and Big Bite's head:
  `giant.py` on the pod's kit) spends its triangles where the camera is put: a mouth that opens at the camera is
  hollow (lips of gum round a sunk palate and bowl, a wall behind the hinge, a tongue, a second row of teeth), never
  two dark plates. What stands beside a head that turns is put below everything the head sweeps, checked with the
  trunk turned (`Aim`); a lip is as wide as a tooth is deep measured across the lip. **A loose budget is still
  asked for the most optimized model** (round 2): `unseen.py` draws every face as its own number from cameras all
  round, down to a stud off the floor, in wide poses, and lists the drawn faces nothing saw and the left-out faces
  something did (a foot "inside its cup" lifted out of it at rest: a cup's lip stands over its joint); a petal or a
  leaf grows from a point inside what it grows from. Models.md section 72.
- **A creature's blow** (a slam, a swing: Animations.md section 35, "Before authoring a creature's blow", four
  rounds on the giant skeleton): look up how the real move is done before authoring it; write the wind-up in the
  body's (chest's) frame and the blow in the world's, and read the wrist and elbow from the shoulder in the chest's
  frame before any render (a hand placed in the world under a body that turns away ends up in front of the chest);
  the hands go up and back past the head, body then elbow then forearm then wrist; a hammer blow lands on the little
  finger's side of the fist; a limb never spins about its own length (the forearm takes the hand's roll); the other
  limb does one plain job; two fists land apart. **What is worn on a limb goes with it, short of turning over, and
  the limb is kept to what it covers** (a pauldron: 0.8 of the arm's swing, the upper arm no higher than level). A
  jump of studs in one frame is a direction or a shortest turn worked out from something passing through zero.
- **Seeing effects and UI offline:** `ror` (model or effect to PNGs and MP4), `ree` (Luau against an emulated engine)
  and `rur-native` (Roblox UI), in `~/.local/bin`, docs in `~/.local/share/roblox-tools/`. Point `ROR_ROBLOX_CONTENT`
  (ror, ree) **and** `RUR_ROBLOX_CONTENT` (rur) at Vinegar's Studio `content` folder, or built-in fonts and textures
  silently draw nothing (rur's ViewportFrames read the first: without it a viewport draws nothing at all). Group-owned
  images 403: swap ids for local PNG paths, or set `ROBLOX_ASSET_DELIVERY_API_KEY`. Never hand them a `.ROBLOSECURITY`
  cookie or `ROR_STUDIO_COOKIE=1`. Workflow: VFX.md section 25. ror does not draw `ResampleMode = Pixelated` (pixel art
  guns come out blurred or untextured): judge those in Blender and in Studio. ror draws a MeshPart's mesh at
  `Size / InitialSize` of its bounds: a MeshPart built in lune sets both, or every piece comes out its own size squared.
  ror draws a SurfaceAppearance's colour map and emissive mask from `file://` paths, and its `Color` tint: a model
  whose glow or tint matters is filmed with them (`Assets/effects/boulder/local_rock.luau`), never as a bare
  `TextureID` copy, which draws neither (the Boulder's glow and burnt stone were unseen for four rounds).
  A round not yet uploaded is drawn from its `.obj` files written as Roblox meshes
  (`Assets/effects/tyrant/obj_mesh.py`). A kit's burst templates are `Enabled = false`: a copy run on its `Rate` sets
  it. A film's own `print`s are in its `record/events.json`, never its log. **A body that travels is filmed with the
  camera carried with it, as a player's is**: film once printing where it is each frame, write `--camera-track` keys
  from that and film again (`Assets/effects/gargoyle/preview_flight.sh follow`, `flight_track.py`); a fixed camera
  watched the flight leave the picture. **Whatever a reach is drawn as (a ring, a shock), film it from straight above with the dealt reach drawn on and
  count the lit pixels along the axes** (VFX.md 62): a template's own numbers were off by a third, and a square ring
  round a round reach puts its corners on the reach.
- **Blockbench models offline:** `Assets/models/GunSources/StarterMinigun/bbrender.py` draws any `.bbmodel` or Java
  item `.json` with no Blockbench; `Assets/models/GunSources/study/` measures a pack (boxes, sizes, a face as pixel
  values, contact sheets). The Blockbench MCP edits the user's open tab (`blockbench_load.js` beside the minigun
  loads a generated file into it as one undo step). Models.md section 18 is the whole method. **Blockbench turns
  a mesh element about Z first and a cube about X first**: a generator writes a mesh's turn into its corners and
  leaves the element unturned, and compares each mesh's bounds in the tab with its own after the first load (Models.md
  section 59, the plaza's gift: a loop that was up in every offline picture dipped into the lid in Blockbench).
- **The pack's guns into the game:** `Assets/models/GunSources/BlockyPack/` (`guns.py` describes each gun, then
  `bake.py`, `export.py` in Blender, `upload.py` through Open Cloud, `build.sh`): Models.md section 20. A gun of
  ours built in the pack's kit goes through the same files (`made` in `guns.py`; its generator in its own folder,
  `GunSources/MultiPistol/`): Models.md section 21, with what each kind of change has to upload again. **The
  pack's style is few plain boxes** (8 to 22 a model), round things painted round and a taper or a point a
  Blockbench mesh, never steps of boxes; a model of the thing in `~/Downloads/models` is studied first; and a held
  model's grips are placed by running the game's hold code on a stand-in of plain parts before it is shown
  (`GunSources/RocketLauncher/hold/check.sh`): Models.md section 23, Viewmodel.md section 10. A wide round thing
  is square with its corners cut, a mesh face's corners never leave its own picture in the texture (a hair past
  it is a dark crack along that edge), bands of paint run on round a cut corner in one tone, and every join is
  looked at up close before it is shown: Models.md section 31 (the Dice Cup). **A Blockbench mesh's faces are wound
  by its generator** (each away from the middle of a convex piece it bounds) and `BlockyPack/check_winding.py`
  passes before an upload (it names a gun that needs `keep_winding`): Roblox draws one side of a face, Blockbench and
  Blender's previews both, so a face wound inside out is missing only in the game (Models.md section 21).
- **Equipment models** (`Assets/models/Equipment/`): `packs/fit_fine.py` fits a bought Minecraft armour pack
  (Berserk, Mage) onto R6 at 0.125 studs a pixel (the style and pixel everything is built in; the two sets themselves
  were taken out of the game on 2026-12-04, their sources kept; `packs/fit_r6.py` is the first, quarter-stud fit), `blocky/make_equipment.py` builds our own pieces in that style at the same pixel,
  `check_faces.py` finds faces that flicker, `export_obj.py` writes one mesh a body part with its attachment and a
  texture with gutters, then `to_fbx.py` (Blender), `upload.py` (Open Cloud) and `build.sh` make
  `equipment_models.rbxm`, which Rojo maps into both places. The rules the user set: a worn piece's pixel is
  measured against the body and the guns before building; what goes round a body part grows with it and everything
  else keeps its pixels; pieces that met in the pack still meet; no flicker (any two faces in one plane); the body
  never shows where the pack hid it; a piece goes round a body part and never through it (the head too: look at
  the neck with the helmet off). **The head is round** (R6's own, which every avatar wears: `bbfile.HEAD_PROFILE`,
  a cylinder 4.78 units in radius with rounded rims, never the box it fits in): what goes round it is a square with
  its corners cut, a flat plate sits only where its side is straight, and a helmet's openings close on it
  (Models.md section 41; `blocky/heads_preview.py` shows every head piece on it). The fit prints a count
  for each of those: read them before showing anything. **Never write a property into a model
  file by hand** (`ResampleMode` in the `.rbxm` left every MeshPart Rojo synced a blank box): after any change to a
  model file, count blank MeshParts in a playtest. Models.md section 22 is the method and the rounds it took.
  **Equipment made from a boss's body** (`blocky/make_rex.py`, the T-Rex's Tyrant set) is a miniature of the boss,
  compared with its model feature by feature: its right colours on shapes of our own were sent back three times.
  Before drawing, take the boss's mesh out of Blender as data and read its parts and its surface as numbers
  (`blocky/study/`, levelled by its rest pose); add nothing the boss does not have; what tapers, slants or bends
  is one mesh; every crystal stands IN its bone (`check_seated` fails the build); and the piece is rendered beside
  the boss at one size from the side, the front, above and behind before it is shown. Models.md section 36.
  **A piece that moves** (a tail, a jaw) is its own group in the generator with a `pivot` in `attach.json`, which
  becomes a `Pivot` attachment in its handle that `EquipmentWearController/Joints` turns. `check_joints` poses every
  moving group at its limits against the body and the set (a hood tight on the head cannot turn on it at all: move
  the head instead, BodyPoseController), and an upload of a split piece deletes the export's stale `upload.rbxm`
  first (Models.md 36, "Moving parts"). Anything worn round a body (a shield bubble) is sized from the body posed every
  way the game poses it (`blocky/study/shield_fit.py`).
  The second set (`blocky/make_brood.py`, the Spider Queen's Brood set) added: the creature's signature body part
  goes on, where it is on the creature (a spider's abdomen out behind the waist), its silhouette measured in
  sections material by material; anything on the face is shown as two or more versions first, never the boss's
  whole head as a mask; no hero feature twice (blades on the back, none on the boots); **a piece that grows from
  or holds another is cut from the other's own numbers so their corners meet** (a block set on a round thing is "a
  cube on top of it" however deep it is buried), two strips that meet share width, thickness and corners, and a
  face is left out only where something covers all of it (`check_hidden` fails the build). Import `make_rex.py`,
  never run it for its kit: its build rewrites the Rex files. `Assets/` is its own disk, outside the repo's git.
  Models.md section 37.
  **A worn thing that folds** (`blocky/make_wings.py`, the Gargoyle's wings) is a fan of rigid pieces, each moving
  piece in a layer of its own through the thickness, so a blade of skin slides over the fingers behind it and no
  pose puts one piece through another; which layer is outermost decides how it looks folded (the leading finger's:
  a draped wing; the trailing one's was a rake of bare claws), and the build poses every joint at its limits
  against the body with its arms and legs swung (`check_fan`). Models.md section 62. **Code that moves it past its
  POSES is measured again** (`blocky/wings_flight_check.py`: the arms held for a gun too): no skin may part (two
  screenshots of the floor through the Gargoyle's wings), so a hand folds out of its plane only on the crease the two
  skins share, and a finger opens only as far as its blade still reaches the next skin.
  **A thing worn on an arm** (`blocky/make_spitters.py`, the Mandrake's spitter shoulders: round 1, uploaded, moved
  by `EquipmentWearController/Spitters`) is designed from how the arm moves, not from the arm hanging: an arm turns about the shoulders' line
  and is on a gun all match, so a head on a shoulder looks out along that line and only rolls; the arm's inner face
  is against the torso, so a vine or a ring is drawn on the front, the outside and the back; and the build swings
  the arms from 60 back to 180 forward against the torso, the head and the legs (`check_swing`). A miniature is
  rendered beside what it copies, turned the same way, before it is trusted. Models.md section 73.
- **A reference animation the user sends** (a `.blend`, `.fbx` or `.glb`) is rendered frame by frame from every side
  and above (`tools/reference/render_motion.py`, Blender with `-Y`) and studied through one beat before anything is
  keyed: from above is where a sweep forward shows (Animations.md 46).
- **Hand-painted guns, built in Blender** (the pack in `models/fbx`): a gun is one short file of pieces on
  `Assets/models/GunSources/painted/gunkit.py` (unwrap with shared texels, bake, `paint.py` for the colour map and
  the emissive mask, the upload files), run inside the user's open Blender; `painted/study/` measures a pack and a
  finished gun the same way (texel density, how hard the lines are, which edges carry one). Models.md section 19 is
  the whole method and what the user sent back; `GunSources/HeavyMinigun/` is the example.
- **A reference clip's camera shake:** `python3 tools/clipshake.py <clip> <start s> <seconds> [crop]` prints the
  whole-frame shift between frames for every fifth of a second. Measure the reference before tuning ours.
- **A reference game's effects** (a Unity export, `../Guns N Goblins`): `python3 -I tools/unity/psdump.py <Assets>
  <prefab or folder>` prints every particle system as numbers. Ideas taken from one are filmed before and after
  first (`Assets/effects/gng`, VFX.md section 50): the user picks from films.

## Architecture

### Places and trees

| Rojo tree | Lobby place | Game place |
| --- | --- | --- |
| `ReplicatedFirst.GlobalFirstShared` / `.FirstShared` | `src/Global/FirstShared` / `src/Lobby/FirstShared` | same / `src/Game/FirstShared` |
| `ReplicatedStorage.GlobalShared` | `src/Global/Shared` | same |
| `ReplicatedStorage.Types` / `.Data` | `src/Global/Types` / `src/Global/Data` | same |
| `ReplicatedStorage.Shared` | `src/Lobby/Shared` | `src/Game/Shared` |
| `ServerScriptService.GlobalServer` | `src/Global/Server` | same |
| `ServerScriptService.Server` | `src/Lobby/Server` | `src/Game/Server` |
| `StarterPlayerScripts.GlobalClient` | `src/Global/Client` | same |
| `StarterPlayerScripts.Client` | `src/Lobby/Client` | `src/Game/Client` |

The AFK place (`afk.project.json`) maps exactly the lobby's trees (`src/Lobby`) and lighting: it is the lobby running
as the AFK world on a copy of the lobby's map. Change the two project files together.

Each entry script (`init.server.luau` / `init.client.luau`) loads its place's Services or Controllers, the global
ones, `GlobalShared.Core`, `GlobalShared.Modding` and `Shared.Core` through `Ignis.LoadDescendants`, then ignites.

One Game place plays every map: Models under `ServerStorage.Maps`, named as in `MapsCore`. The first arrival's
teleport data picks one and `arenaMap` moves it to `Workspace.Arena` once, before any character spawns.

### ECS and lifecycles

`src/Global/Shared/ECS`: `World` (players, characters) and `EnemyWorld` (enemies, both sides). `References/` maps a
Player, a character Model or a network InstanceId to its entity. Character and enemy ids come from separate
`IdGenerator`s; id 0 is "nobody" on the wire. `PlayerEvents` / `CharacterEvents` (`src/Global/Shared/Modding`) create
the entities and fire `OnPlayerConnected`, `OnPlayerDisconnected`, `OnCharacterAdded`, `OnCharacterRemoving`, and on
the client `OnSelfCharacterAdded` / `OnSelfCharacterRemoving`; `DatabaseService` fires `OnDataLoaded`. Use them; never
hand-wire `Players` connections. Types: `Types/Events/TPlayerEvents` / `TCharacterEvents`.

`CharacterEvents` fires the character hooks only after waiting for the Humanoid, HumanoidRootPart, the Humanoid's
Animator and the Head, and stores the first three on the entity (`Components.Humanoid`, `.HumanoidRootPart`,
`.Animator`); `TCharacter` types all four. Never `WaitForChild` or `FindFirstChild` them again:

- In a character hook, index what it hands you: `character.Humanoid.Animator`, `character.HumanoidRootPart`.
- Needed later on the client: keep it from `OnSelfCharacterAdded` in a module local, clear it in
  `OnSelfCharacterRemoving` (`CameraController`'s `selfRoot`); don't search `LocalPlayer.Character`.
- Anywhere else (a server poll, a check by player): read them off the character entity
  (`getCharacterEntityFromPlayer`, then `World:get`). No entity = not finished loading: treat it as absent. Health is
  `Components.CurrentHealth`, never `Humanoid.Health` (see CharacterService).

### Persistence

`DatabaseService`: one session-locked DocumentService document per player (`TProfile`), with the open / steal / kick
flow. The cache is deep-frozen: write through `DatabaseService.Update(player, mutate)`. **Nothing saves on a grant**:
DocumentService writes the cache on its own autosave (150 s) and when the document closes (the player leaving, the
server shutting down). Never add a save of our own: Roblox takes one write a key every 6 s and queues the rest, and a
save per grant fills that queue. `PurchasesService` is the one `ProcessReceipt`: a product's grant and its receipt id
are one write to the cache, so a retried receipt is never granted twice. `ProfileSyncService` mirrors the HUD's part
of the profile (`Profile.Sync`, Meta network) to `ProfileController`. Run Gold and abilities are never
saved. **Once the game is live, every schema change needs a migration.** The store is `KillAllTheMonsters_Live` /
`_Studio` (`getStoreName`). The old places save in this universe through ProfileStore under `"Profiles"`: a different
store this game never opens (carrying old saves over would be a deliberate migration).

### Live configs

`ConfigsCore.Observe(EConfigKeys.X, callback)` on both sides: ConfigService is server-only, so the server reads it and
`ConfigsService` sends the values to clients (Meta network). `MainConfig.json` is the source of every key's value. The
callback gets nil when the key is not set, so every observer keeps its own default (see `EnemiesService`'s
`Enemies.MaxAlive`, which can only lower the cap).

### The run (Game place)

```
Lobby pad -> token in MemoryStore -> TeleportToPrivateServer (Game place)
  -> MatchService: read token, place its map (arenaMap), wait for the party / profile / characters / ArenaCore.Bake,
     BeginRun kits
  -> RoundService: Preparing (countdown, no votes) -> Fighting (metered spawns, boss every 15th; SKIP WAVE vote
     or auto-skip -> the next countdown, the skipped wave still open)
     -> each wave pays once, when it and every wave before it are cleared
  -> EnemyMovementService (10 Hz) -> enemiesUpdate (targets by NavService path cost) -> EnemyPacker -> AOI-culled stream
  -> EnemyAttacksService: telegraphs + resolution of Explode / Slam / Shockwave
  -> WeaponService (guns), DefenseService (abilities' wards), EconomyService (Gold, Gems)
  -> everybody down -> MatchEnded -> lobby (Studio: restart)
```

- **MatchService**: arrival (handshake via `GlobalServer.Utils.JoinData`), run setup and teardown, the wipe, revive
  offers after a clear (`EProducts.Revive`).
- **RoundService** + **RoundCore**: wave sizes, scales, the boss, rewards (Gold, Gems, XP %, records per map and party
  category) paid once per clear; kill Gold on each kill with its coin picture (`Economy.Coins`), a jackpot now and
  then (`RoundCore.JACKPOT_*`: several kills' Gold thrown as a fountain).
- **BossService**'s executions (PlanBosses.md): a player any enemy's blow kills while a boss is up is not burst.
  The boss claims the body (`CharacterService.Claim`: a revive of them meanwhile is the scene's to answer, and the wipe waits), goes to
  it, plays its scene, and settles the ending a little before the clips' trigger: a revive asked for by then is the
  escape. **The body is awake meanwhile**: thrown clear first when the boss's own blow killed it at arm's length
  (onto floor the boss can walk a straight line to), it goes down on its front and crawls away, where
  `BossesCore.CrawlDistance` says it is on both sides; a boss with a snare (`TEnemyExecution.Snare`, the Spider
  Queen) nets it from where it stands and hauls it in on a line instead of going to it. Every client plays it in
  `BossController/Execution` on a copy of the body, carried by the rig's `Victim` bone from the scene's start; the
  player being finished watches from before their body, looking back at the boss, then through
  `BossesCore.EXECUTION_SHOTS` on `Client/Utils/cameraPath`, and the whole match slows on the scene's beats
  (`BossesCore.EXECUTION_SLOW`, the match's TimeScale through `TimeService.SlowMotion`, so every player sees it).
  Scene cameras are picked from rendered variants first: `Assets/models/Bosses/execution_variants.py` replays the
  ror recording through any camera with the game's shakes (Animations.md section 21).
  `CharacterService.OnCharacterDied` carries the enemy whose blow it was and fires BEFORE the health that downs
  the body is sent, so a listener's word reaches clients first; anything that must run after every listener (the
  wipe check) is deferred. Console: `execute`, then `revive` before the bite.
- **A scene's camera sees past what stands in it** (`Client/Utils/clearView`, stepped by the intro and the
  execution): for that client only, enemies, other avatars, the arena's smaller pieces and the crater a body was
  killed in are faded out of the shot, and the eye comes in front of a wall (`BossesCore.IsViewWall`) or the
  scene's floor. It writes `LocalTransparencyModifier`, never `Transparency`, which other code owns. The server
  picks the place first (`BossesCore.ShotsBlocked`: an intro's stage, the side a boss stands on for an execution).
  Effect pieces live outside `Workspace.Arena` and no query finds them: one big enough to stand in a shot is listed
  to it the way `brokenFloor.Standing` lists its slabs. A new scene camera steps a view of its own.
- **CharacterService**: ECS health (the Humanoid only mirrors it), the hurt window (after a blow, 0.35 s in which only
  a harder one lands, for what it is over the hardest so far: a crowd costs its hardest blow a window, and a scratch
  never shields a body from a boss's), regeneration, no auto-respawn,
  avatars loaded by `GlobalServer.Utils.loadCharacter` (R6 from the place's avatar type, on the body equipment is cut
  to: `fitBodyAsync` sets the description's torso and limbs to 0 and keeps the player's own head, **which is their
  face**, on its own round shape, replacing only one that measures bigger than the round head; never set `Head` to
  0 for everybody or strip the rest of the description), and the InstanceId handshake
  (announced, acknowledged by every client, then registered).
- **EnemiesService**: spawn / damage / kill / remove, `DamageMultiple` / `KillMultiple` (one event per volley per
  player), immunity, the stagger, the boss bar. Events go only to the body's AOI subscribers.
- **AOIService**: per-player area-of-interest subscriptions and camera state. A client only ever holds rows and rigs
  for enemies it has been shown.
- **EnemyAttacksService** + **TelegraphCore**: every non-melee enemy attack. The ground warning is the hitbox (a
  Circle, Ring, Cone or Line over its FOOTPRINT: the nav nodes flooded from the floor under its centre through
  step-sized links, so it runs up a stair but never onto a deck over it, off a ledge or through a wall). Both sides
  flood the same grid, so `TelegraphController` draws exactly what hits. How a warning looks is
  `GlobalClient/Utils/floorWarning`, which a player's own aim on the floor (the Ghost Axe's rectangle, Frenzy's
  landing) draws with too, in its class's colour: a new player warning is a `floorWarning.NewFlat`, never a look of
  its own.
- **WeaponService** + **GunsCore**: guns (`Data/Weapons`: the BlockyGunz pack's twelve and the Starter Minigun; models
  in `ReplicatedStorage.Models.Guns` from `Assets/models/Guns`). A gun is a Tool built from its model
  (`GlobalServer.Utils.buildGunTool`). The client sends only its aim point and whether the aim is held
  (`Weapons.Fire`; held, the cone is `GunsCore.SpreadDeg`'s focused one); the server shoots from the
  character's head with its own seed and spread, tests the arena and the enemies' aim shapes (`GunsCore.RayCylinder`
  over the spatial hash; no rewind yet, `GunsCore.Tune.LAG_PAD` instead) and pays one `DamageMultiple` per damage
  figure. Bullets can go on through bodies (`TGun.Pierce`; a body a pellet pulverizes costs it no pierce,
  `GunsCore.Tune.OVERKILL_PIERCE_KEEP`) and a shot can shove survivors (`TGun.Knockback`,
  `EnemyMovementService.Push`). A trigger pull is a crit now and then (`GunsCore.Tune.CRIT_*`: double damage, its
  flag on `Enemies.DamagedMultiple` / `KilledMultiple`, drawn as `enemyImpacts`' Crit and a Crit number). **A shot is a line from the head, not the camera's**: the point under the crosshair,
  shot from the head, climbs over the bodies behind or digs into the floor, so every gun's shot is lined up on the
  client (`GunsCore.LineUp`: still into the aimed body, through as many as its pierce allows, past floors and ledges,
  judged with the server's pad), and tracers are the head's line drawn from the muzzle. Client: `WeaponController`
  (trigger, tracers, flash, sound, kick; holding a gun, the body faces the aim with the cursor free too; the focus
  while the right mouse button or L2 is held, which everything else reads: Viewmodel.md section 9),
  `BodyPoseController` (every R6 body's sprung lean, legs turned toward the walk, a backwards walk clip when
  backpedalling, an armed body's arms and torso on its aim; others' aim relayed by `Weapons.Aims` from the camera sync),
  `ViewmodelController` (first person; `Viewmodel.md` is how to add or fix a gun's hold and measure it for the back).
  A model's child Models named in `GunsCore.PIECES` each move on a Weld of their own: `Spin` turns while the gun
  fires (and, cold, while its holder focuses: `Client/Utils/gunSpin`, the Starter Minigun), the others work on each
  shot (`Client/Utils/gunAction`: a slide, a bolt, a hammer, a revolver's cylinder, a pump, a break-action's
  barrels, a recoiling barrel), going where the piece's own `Pivot` and `Peak` attachments say, the left hand with
  a piece it holds (`TGun.LeftHandOn`). **Every gun heats**: `gunSpin` raises the emissive mask on the front of its
  barrel the longer it fires. A gun whose texture is pixel art at its own size says `IsPixelArt` and is drawn with
  crisp texels (`GunsCore.GetModel` sets `ResampleMode = Pixelated` on the model every copy is cloned from). A
  model says where its shot leaves and its casing with `Muzzle` and `Port` attachments. A new gun model follows
  Models.md section 20 (a pack gun: one entry in `GunSources/BlockyPack/guns.py`), sections 18 and 21 (a new gun
  built in the pack's style, grey or in colour) or section 19 (the hand-painted pack, built in Blender). A second gun in a loadout tier needs a
  `Price` above 0 (the free one is the tier's starter). **A skin** is the gun's own record with another model's
  look (`TGun.Skins`, `GunsCore.Look`; owned and picked per player in `TProfile.Loadout.SkinsOwned` and `Skins`,
  on the weapons screen's skin strip): the Heavy Minigun is the Starter Minigun's "Stylized"; its Tool is named
  `<gun> (<skin>)` so clients find its grips and kit (`GunsCore.FromToolName`), and its own `FlashOffset` and
  `CasingPort` say where its flash sits and its casing leaves. **A gun's effects are worked out from its data**
  (`gunFx.KitFor`, VFX.md 46): its colour is how it fires, its size its bullet's damage; never pick a look for one. Every gun's shot is
  its `TGun.Sound` bag under `Sounds.Guns`; a spell plays none of it: its own controller plays its sounds
  (`EyeBookController` and `eyeBookFx`, `Sounds.Guns.EyeBook`). A player's area blow is dealt a little past and ahead
  of what is drawn, never short of it (the Boombox's `BoomboxCore.Tune.GRACE`, VFX.md 30). A spell's aim passes over a body an eye already up
  will burst on (`WeaponController`'s `spellPoint`; the balance tool aims the same, Balance.md section 3), and a
  tool that poses itself (the book, the Spatula) is drawn in first person by `ViewmodelController` through its hold's
  Poser (`Posers`), never a view of its own (Viewmodel.md sections 4 and 11).
  **A shot that bursts where it lands goes where its burst does most** (`AreaAimCore`, the user's, 2026-12-05: "the
  most smart aim it can be"): every gun with a `SplashRadius` but the Boombox and the Eye Book, and Potion Toss, is
  sent at the body near the crosshair whose burst reaches the most bodies, counted where the shot really bursts: a
  straight one on the first body in its way, a lobbed gun's along its own flight (`GunsCore.Lob`: the grenade's and the
  flask's are all but straight, so one sent over the front row burst on it and reached 6 of the 9 it was counted for), the body under the crosshair kept in the burst, a spot nearer the aim winning
  a tie (`tools/lune/areaaim.luau`). A heal never moves off a teammate the crosshair is on.
  A gun whose shot flies (`TGun.ProjectileSpeed`, the Rocket Launcher) is dealt where it stops when it gets there,
  on the beat its clients' `gunFx` lands it; a kit with a `Blast` throws what it kills out of it (`Client/Utils/blasts`).
  A bolt that sticks (`TGun.Stick`, the Hand Crossbow) is a shot that flies and joins its shooter's stack in the body
  it stops in; the stack blows a fuse after its first bolt (`CrossbowCore`), every client counting the same bolts
  (`Client/Utils/boltFx`); its seven pieces are posed together by `Client/Utils/crossbowAction` (Animations.md 28).
  A flying shot with no blast (the Flare Gun) sticks in the body it stops in and is dealt to it; its Burn mark's `Catch`
  and `Spread` make the fire travel (DebuffsService: lit before the blow, so a body the blow kills passes it on, caught
  by bodies pressed against a burning one each tick, always the same fire with the time it has left), each catch and
  pass told as a `DebuffBurst` of Burn and drawn by `Client/Utils/flareFx`; its barrel, shell and ring are posed by
  `Client/Utils/flareAction` (Animations.md 43); its sounds are `Client/Utils/flareSounds` on flareFx's hooks (flareFx plays
  none), the shot and its cycle the data's `Sound` and `CycleSound`.
  A shot that charges (`TGun.Charge`, the Freeze Ray) fires as its charge ends: WeaponController begins it while the
  trigger is held and the shot is that close to allowed, fizzles it if let go, and tells the server (`Weapons.Charge`, a
  cosmetic relay to `Weapons.Charging`) so everybody draws it; its rate is still `FireInterval`.
  A shot whose marks chill (the Freeze Ray) is drawn as a ray by `Client/Utils/freezeFx` (VFX.md 79), which also draws
  every chilled body as far frozen as it is (the level rides `Debuffed`), its ice case once frozen through, and its
  shatter: a body killed frozen through comes apart (EnemiesController and RangeController ask `freezeFx.IsFrozen`).
  Its sounds are `Client/Utils/freezeSounds` on freezeFx's hooks (freezeFx plays none): the charge rides the gun and
  is cut where freezeFx ends the charge (`OnChargeEnd`: the shot, the fizzle), the shot is the data's `Sound`.
  A harpoon (`TGun.Spell` "Harpoon", the Harpoon Gun) is the one spell carried in a gun hold (it kicks as a rifle):
  every body on its line takes the shot as the tip reaches it and the first few that live are carried on the shaft
  (`EnemyMovementService.Carry`; every client draws them on it through `Bodies.Drive`) to where it stops, where it
  slams; every client is told the line's bodies (`Weapons.Harpooned`) and times the flight from `HarpoonCore`
  (`HarpoonController`, `harpoonFx`, the gun's pieces `harpoonAction`, its sounds `harpoonSounds` on harpoonFx's
  hooks: harpoonFx plays none). One is out at a time: the trigger
  (`WeaponController.SpellReady`) and the server both wait for it to be home (`HarpoonCore.HomeAfter`). A carried body
  moves up to `enemiesUpdate`'s `CARRIED_SPEED_CAP` (150), not a walk's 50.
  A shark (`TGun.Spell` "Shark", the Shark Launcher) is a flight every side traces itself from the shot
  (`SharkCore.Run` over its own arena, from `Weapons.Sharked`'s head and aim): a little up out of the muzzle, slowing,
  growing as it flies and biting harder the bigger it is (`SharkCore.Growth`, `Power`), then one smooth arc down nose
  first into the ground, its nose on the curve's eased heading (`SharkCore.At`: never a pitch
  in a step), timed by `SharkCore.Flown` (stopped by a wall, its nose goes on into the wall's face, `TRun.WallAt`, and
  its water bursts off the wall too; its bite is still dealt on the floor under it); it bites what it flies through as it gets there and its dive bites and throws
  a shockwave on `SharkCore`'s beat, then it is gone under the ground; its smart aim weighs spots as one that comes
  down on its spot.
  A toad (`TGun.Spell` "Frog", the Frog Launcher) hops: the server plans every shot's landings from its bodies
  (`FrogCore.Plan`: four, each on a body it has not landed on, further from its shooter, where the splash reaches the
  most) and tells every client (`Weapons.Frogged`), which draws it onto each body as it draws that body
  (`FrogController`, `frogFx`); the shooter's own leaves on a plan of its own and takes the server's when it comes. The
  launcher's toad, toadstool ram and charge are `Client/Utils/frogAction`; its sounds `frogSounds`, silent until its
  bank ships.
  A rock (`TGun.Spell` "Boulder", the Boulder) is a throw bigger than the last up to the 8th (`BoulderCore.STAGES`),
  going through its stage's first bodies and bursting in the next; its rock is drawn by `Client/Utils/boulderFx` from
  the model's own pieces (formed out of stones torn from the floor, thrown, burst back into them) with the Gargoyle's kit,
  floating over the open hand on a spring of its own (`boulderMotion`). **A timed press** is its own: the first press that
  goes down while the rock forms is judged by the client (`BoulderCore.Judge`; `WeaponController.Press`, `OnPress`):
  inside the window the rock rushes whole and is thrown `SNAP_SECONDS` later, bigger, its `Weapons.Fire` flag saying so
  (a held trigger never does), and the server judges that throw again from when it took the last (the ping falls out);
  a spell's `Weapons.Shot` flag carries the server's word on it.
  A lobbed one (`TGun.Lob`, the Grenade Launcher) comes down on the aim on an arc `GunsCore.Lob` traces on every side
  with that side's own cast: a body stops it, the arena bounces it once, then it blows (VFX.md 48).
  Its sounds are data too: `TGun.FlightSound` rides the shot until it lands and `BlastSound` plays where it lands
  (`gunFx`), and `CycleDelay` times a `CycleSound` whose piece lands at another moment than the pump's.
  A gun that fires no bullet names its spell (`TGun.Spell`): its shots are dealt by `WeaponService/Spells/<name>`
  (one module a `TGunSpell`, the Eye Book's `Eye`, the Spatula's swing `Smack`), drawn by the caster its controller
  puts in `WeaponController.SpellCasters`, and every other gun is data alone. A melee weapon (Hold "Melee", the
  Spatula) has a `Tip`, not a Muzzle, and poses itself (`SpatulaController`, `ViewmodelController.Posers`); the bodies
  it kills fly the server's flights through `Client/Utils/launches` (Models.md 26, VFX.md 52).
  **A melee weapon's first person shows what third person does**, where each move goes (the middle, a side, up) and
  how far (a swing may leave the view; never shrink one to keep the weapon on screen), but is keyed on the screen on
  the swing's own clock, never the body's pose seen from the eye (the Double Axe's `axeMotion` `VIEW_KEYS`: Viewmodel.md
  section 20). When first person "looks strange", compare it with third person move by move before restyling. A pose
  for rigid R6 arms is searched for numerically before it is keyed (`GunSources/DoubleAxe/hold/slam_plan.py`,
  Animations.md 31).
  Console: `weapon hold <name>` swaps the weapon.
- **AbilityService** + **AbilitiesCore**: classes (`Data/Classes`, two abilities and an ultimate each, listed from
  `Data/Abilities`; everybody is Human until a class is picked, `TProfile.SelectedClass`). The client sends a slot and
  its aim (`Abilities.Cast`); cooldowns, the ultimate's meter (kills, never time) and every effect are the server's.
  **What a cast does is its kind's**: one module a `TAbilityKind` in `AbilityService/Kinds` and one in
  `AbilityController/Kinds` (the contracts are each folder's `Types.luau`), so any class or a mode dealing abilities
  at random plays any ability from its data. A new ability with new behaviour is a `TAbilityKind`, a module on each
  side and its line in both `KINDS` tables (and its family in `GlobalClient/Utils/warmAssets`, which fetches a class's models, clips, kits and sounds as it becomes someone's, and every player's guns: a clip played before it is fetched stands still for about a second; PreloadAsync skips a SurfaceAppearance and may drop what is not in the scene, so each model also gets a copy put in the scene, parked); one that only changes numbers is a data file. A Decoy is a lure
  (`EnemyMovementService.SetLure`: a target with its own flowfield that bodies in its reach prefer to any player);
  foam holds a body and makes it `Components.Brittle`; the Orbital Cannon lands where aimed, then goes after the
  nearest boss in its reach or the thickest crowd at a capped speed, and overkills what it touches. Client:
  `AbilityController` and its kinds over `Utils/decoyFx`, `foamFx`, `orbitalFx`. Console: `ult` fills the meter.
  **Every ability aims at what is under the crosshair** (`Local.AimPoint`, the guns' rule), a charge's steering too
  (Bull Rush steered by the camera's forward until 2026-12-05). The aim point is where the crosshair's ray meets the arena, never a body (it goes
  through them): a kind that picks a body aimed at sends the point on the body the crosshair is on instead
  (`WeaponController.AimOnBody`, through the kind's `AimAt`), never the first body along the head's line (a camera above
  sees past the one in front: Potion Toss). **A move that carries the body or grows toward its
  blow holds the lens wider through it and closes it on the blow** (`fovPunch.Hold(key, degrees, seconds)`, let go
  with 0: Bull Rush's charge, the Ghost Axe's jumps, Frenzy's leap), never a punch that widens on the landing.
  **The Minotaur's** (PlanAbilities.md, VFX.md 66; numbers in `Shared/Core/BullRushCore`, `GhostAxeCore`,
  `FrenzyCore`): Bull Rush carries a heap ahead of the charger (`EnemyMovementService.Carry`; every client draws it
  on the horns through `EnemiesController.Drive`) and dumps it with a roar's shockwave (at once, skidding, when
  pressed again: a kind's `Recast`), or slams it against a wall found ahead along its real heading as it closes, a
  step over the floor (`BullRushCore.WallAhead`: a counter is a wall, a stair is not), never once it has stuck: the
  caster's client claims it a round trip plus the slam's flight ahead (`BullRushWall`, with its seconds to contact),
  the server grants it when it finds the wall too and says when it lands (`BullRushEnded`'s last value), and the
  caster's client throws the slam so it lands just before its body meets the wall (0.03 s at 0 and 200 ms of ping,
  measured);
  the Ghost Axe grows in three jumps and comes down on a second press (a kind's `Recast`; its client asks for the
  press itself after the last jump, `Wants`); Frenzy's body is grown by every client itself
  (`GlobalClient/Utils/bodyScale`) and it boosts the other abilities through the leaf `AbilityService/Empower`,
  which no kind reads another for. **An ultimate makes weapons stronger only by adding to its caster's passives**
  (`TEmpower.Passives`: Frenzy's Damage and Area), which whatever sums passives in the place adds in (the match's
  `Utils/passives`, the range's shots) and every client shapes with too (`wornEquipment.SetBoosts`): never a number
  of its own on a weapon. A class passive that does something is a kind too (`TClassPassive.Kind`, `Passives/` on
  both sides). A kind that runs the local body writes `AbilityController/Steer`, and **the body faces where it is
  run, never the aim** (`Steer.Face`, read by CameraController before the crosshair; `BodyPoseController.Ahead` for
  the torso, head and gun on every client).
  **The Lich's** (PlanAbilities.md, VFX.md 67; numbers in `Shared/Core/LichCore`): every Lich glides instead of
  walking (`BodyPoseController/Glide`, switched on by the Doom passive's client for every body whose Movement look is
  Glide, the Lich bundle's: a pose only, read off the
  root's motion; Animations.md 40; its soul fire is the Lich Aura, an aura cosmetic the Lich bundle gives, worn by
  whoever picks it) under a crown floating over the head (the Lich Crown, a head look the class comes with, `EquipmentWearController/Crown`:
  it rides the root, all in the root's space: the hat point read down the joints, a small trail and lean from the
  body's eased velocity, never a chase through the world, which lagged and snapped; the Lich's kinds and passive call
  `EquipmentWearController.CrownCue`, and every kill's soul flies into it; VFX.md 72); the Doom passive holds a curse on
  the toughest body near its Lich (`DebuffsService.HoldCurse`: set, never stacked) and the Doomed are a leaf
  (`AbilityService/Doomed`); Corpse Lance's spikes come up out of a crater in the floor over the crowd's heads and
  dive through their bodies into the floor (another crater); it fires from piles of bones only (`AbilityService/
  Corpses`; where a body merely died is not kept: nothing is drawn there) and fills a cast to its least out of the
  floor round its Lich (**an ability always does something when pressed**), each spike dealt as it lands; the Grasp
  of the Grave's hand is moved by the server and steered as it slides, never turned standing (`LichCore.GraspSteer`,
  shared with its film: a crowd nearer than its palm lands is ploughed past and come back round onto in an arc; **a
  thing that hunts is seen to travel**: work its reach out against where its targets usually stand), hurts and
  shoves what its forearm ploughs through, topples onto its crowd as it slides on, one motion that never stops
  (`LichCore.GraspSlid`), and pulls what its palm kills under on each client (`Client/Utils/sinks`, read by
  EnemiesController as `blasts` is); the marked body dies into a pile of bones (two for a Grasp's kill); Doomsday's two guards rise either side
  of their Lich, out of the ray's way, then hunt on their own once each is up (`LichCore.GuardGoes`; the server moves
  them: `DoomsdayGuardsMoved`), never into another guard or the burning ray nor onto another's crowd while there is
  another, and strike for it (`LichCore.BLOWS`); they cannot be hurt, flinch when an
  enemy's warned blow lands on them (`doomsdayFx.Struck`) and die one after another at the end (`LichCore.GuardEnd`,
  Animations.md 38), its ray is aimed by its caster's
  client (`Wants`, which asks again while it burns: it is steered as a heavy thing, `LichCore.RaySteer`, its far part
  bending after its near part, `LichCore.RayPoint`), burns a wall as the Laser Cannon's beam does, runs level to the first wall and has no warning on the floor: its charge is its warning
  (`Client/Utils/doomRayFx`: magic circles, a ball filling with streaks, then the Laser Cannon's ribbons), and it
  empowers one kind only (`TEmpower.Kinds`). Drawn by `Client/Utils/lichFx` and the modules over it; **its models are rigs of rigid pieces posed by code** (`lichFx.NewRig`, `lichRigs`: Animations.md
  36) but the giant skeleton, one skinned mesh on clips (`LichCore.GUARD_CLIPS`); all of them are
  `Models.Lich` (`Assets/models/Abilities/Lich/build.sh`).
  **The Witch's** (PlanAbilities.md, VFX.md 70; numbers in `Shared/Core/WitchCore`): **heals reach players only
  through the field** (`TField.Standing`, `HealthOf`, `Heal`: the match's CharacterService, the range's own health),
  never a downed one. Potion Toss lobs the Healing Potion onto a teammate's chest (or the Witch's own when she aims at her feet, a hurt
  structure under the crosshair, or with none of those a monster near it: players first), following them, its splash
  healing every player and structure round where it smashes by how near (`WitchCore.SplashHeal`) and burning the
  monsters there (its ribbon rides a carrier that does not tumble); the Cauldron falls, boils, heals its ring (players and structures) and spits monsters out past it. **Structures are healed through
  `AbilityService/Structures`** (the Gargoyle's statues through `Statues.Heal`, which keeps their drawn wear, and the
  Mandrake's pods through `Pods.Heal`), never by a kind reaching into DefenseService. **A body
  whose Movement look is Broom Ride rides the Broom all the time, drawn only** (the Witch bundle's; the user's,
  2026-12-05: a broom on the back fought the guns carried there): her body walks, jumps and is hit as any other, and every client seats it astride
  (`BodyPoseController.Seat`: the thighs lifted on the hips' C0, the walk taken off the legs' Transform) and carries
  it in the broom's hover (`BodyPoseController.SeatOf` = `rideFx.SeatPose`: a lift, a bob, a bank into turns and a
  pitch into climbs about the seat, worked out once a frame for the body and the broom alike, the seated body's only
  lean; with it an idle of the body's own and, holding nothing, both hands on the stick through `Aim.Grip`), its legs
  and the broom still turned toward the walk as legs on foot are (a turn reads exactly as on foot), its steps hushed
  (`FootstepsController.Hush`) and **replaced by the broom's own sound**: a hover loop whose Volume and PlaybackSpeed
  follow her speed (silent standing) and no cue on a turn (its swoosh was taken out, 2026-12-09), played by
  `Kinds/MidnightRide` off `rideFx.Motion` (the user's "the broom has no steps": never a cue a footstep); a jump is a
  hop of the broom. A kind's loop (the Cauldron's bubbling while it stands, the ride's flight) is
  `AbilityController/Cues.Loop`, stopped by `Cues.FadeOut`, never cut: Sounds.md, the Witch class. Her body going down throws the
  broom (`rideFx.Throw`: it tumbles, clatters and lies there) and her next body, once shown, calls it back
  (`rideFx.Wear` with the player as its owner, from her class's ultimate kind). Midnight Ride is that broom climbing,
  flown by its caster's client (`Steer` and the root's climb, steered toward the camera's look by
  `WitchCore.Steer`), and empowers Potion Toss alone; a heal pops the potion's heart over the head (`witchFx.Heart`, a
  BillboardGui of squares). Drawn by `Client/Utils/witchFx` and `potionFx`, `cauldronFx`, `rideFx`; its models are
  `Models.Witch` (`Assets/models/Abilities/Witch`, its README).
  **The Gargoyle's** (PlanAbilities.md; numbers in `Shared/Core/GargoyleCore`): its statues are a leaf
  (`AbilityService/Statues`), drawn by `Client/Utils/statueFx` over `gargoyleFx`. **Every Gargoyle flies on its worn
  wings**, drawn only (a stud over the floor, as the Lich glides): a winged `Glide` runs one clock for the body and the
  wings (`BodyPoseController/Wingbeat`, read by `EquipmentWearController/Wings` through `WingbeatOf`; never still: the
  stroke comes forward round the body with the hand folded on its crease, as an upright bat's; each joint on a curve
  of its own round the beat, the hand and each finger later than the one before, the two wings never quite in step
  and no beat the same as the last), switched on by `Passives/StoneHeart`'s client for every body whose Movement look is Wing Flight (the Gargoyle bundle's), each beat and change of motion a `BodyPoseController.GlideCued` cue voiced with the statue's own wing sounds
  and drawn by `Client/Utils/wingsFx`. **A stroke's sound and dust are on its way down**: a cue for the sound, told
  by its attack before the DRAWN wings are fastest (Flap, a hard stroke's Surge), another for what is seen as the
  stroke ends (Gust, read off a stand-in on the arm's own spring: what is drawn lags the clock that drives it by an
  amount that changes), never one cue as the stroke is told to begin, and none while a cast holds the wings
  (Animations.md 46, VFX.md 78). After changing the stroke: `PROBE=1 PROBE_EVERY=0.016 preview_flight.sh back`, then
  `Assets/effects/gargoyle/flight_cues.py` (each cue against the drawn arm) and
  `Assets/models/Equipment/blocky/wings_flight_check.py film` (every drawn pose against the body, arms, legs, floor). **A player ability's reach is drawn on the floor only
  where its player cannot tell where it will land** (the Ghost Axe's fixed reach, Frenzy's steered leap: the user's,
  2026-12-05), as an enemy's warning is, through the one warning code (`Client/Utils/floorWarning`), never for what
  finds its own target in plain sight (the Lich's hand, the guards' blows), and **a blow's ring and marks are the house look's squares** (a `Ring` and `Print`
  template a kit, never a ring or a line of solid Beam: VFX.md 66's third round). That verdict was the Minotaur's: the Double Axe's
  crack line and blades of light are solid Beams the user likes and they stay (VFX.md 68); never restyle a piece nobody
  complained about.
  **The Mandrake's** (PlanAbilities.md; numbers in `Shared/Core/BogCore`): its pods are a leaf
  (`AbilityService/Pods`): each a ward of the field's, so monsters route round and bite it and a Witch heals it
  (`Structures`), spitting thorns dealt where they land, every thorn of a frame one Field.Damage an owner and damage and
  every spit one unreliable `PodsSpat`; Spitter Pod aimed at one of your own feeds it a level (a kind's `Price`, the
  Gold the server charges instead of the slot's own, on both sides). Drawn by `Client/Utils/podFx` (pooled rigs a level,
  clips only on the nearest, the stalk's aim and the bulb's rise on the bones' rest frames: Animations.md 49), Big Bite
  by `biteFx` (roots dragging bodies through `Bodies.Drive`, the Giant Pod's head as the jaws), both over `bogFx`
  (VFX.md 82). The ultimate is the Giant Pod, a model of its own (Animations.md 50): its buds fill balls of sap on the
  server's glob timing (every client works it out, so a ball is full as the word comes) and throw them, the mouth only
  spits. **A clip that keys some bones only goes up as a KeyframeSequence cut to them**
  (`GiantPod/anim/vine_only.luau`): Roblox's FBX importer gives every bone a pose at weight 1, which holds the rest. **A pod is never destroyed while its level's pool has room**: parked and reused, as enemy rigs are;
  an overgrown look or the ultimate's giant is another parked rig (`Pod<level>Overgrown`, grown once), never a Size,
  map or glow write on a standing one. **A pod spits only the way its stalk faces**: the server waits for its turn to a
  new body (`BogCore.TurnSeconds`) and every client turns it on the same timing.
  **The server never scales a body that is moving** (`GlobalServer/Utils/bodySize` is for a body as it loads or
  changes class): `Model:ScaleTo` there writes every part's place from the server's stale copy and pulls the
  client's own body back to it (Frenzy's leap never left the floor, 2026-12-05).
  **A body can be bigger than an avatar** (`TClass.BodySize`, an ultimate): anything a client hangs on a body or
  poses it with reads the root's size (`Size.Y / 2`), as BodyPoseController, EquipmentWearController and every
  weapon controller do (`GlobalClient/Utils/bodyFit`: a motion stays keyed for an avatar and its frames are grown as
  they are written; what is measured off a held tool is kept at the tool's unit size, and a Weld's rest is written
  back at the tool's size now; first person's copy is always the tool's own size); a stud offset written for an
  avatar's own size is wrong on it (Animations.md 34).
- **DefenseService**: the wards abilities stand (`TField.PlaceWard`: the Gargoyle's statues, the Mandrake's
  pods), held and placed on the nav grid; a ward blocks its nodes and is the barricade field's target, bitten and
  blasted as a barricade. There are no placed defenses of their own (no data kind: removed 2026-12-09).
- **EquipmentService** (global) + **EquipmentCore**: pieces kept for good (`Data/Equipment`, `TProfile.Equipment` by
  Name; an `EarlyUnlock` piece is everybody's), one per slot. A match reads what the
  worn ones add (`StatOf`: max health in CharacterService, armor on each blow, kill Gold in RoundService, damage in
  EnemiesService, ability haste in AbilityService and, for the client's own count, `GlobalClient.Utils.wornEquipment`);
  **EquipmentDropsService** rolls a boss's pieces for every player as it dies. **A set** (`TEquipment.Set`,
  `EquipmentCore.SETS`: the bosses' Tyrant and Brood) adds its own stats, or ties its pieces' tricks together, once
  one of its pieces is in every slot. **What is drawn is apart from what counts** (the cosmetics rework,
  PlanCosmetics.md, built 2026-12-08): ten look slots by body place (`EquipmentCore.LOOK_SLOTS`: HEAD and EXTRAS three
  each, TORSO, LEGS, AURA, MOVEMENT), each drawing an owned look of its place (`TLook`: a piece's own look, the
  Accessory's in an Extra, or a **cosmetic**, `Data/Cosmetics`, `TCosmetic.Place`), saved by Name in
  `TEquipmentSave.Looks`; a slot never set draws the piece it follows (`EquipmentCore.FOLLOWS`), so a new player sees
  what they wear, and equipping a piece puts its look where the old piece's was drawn or into an empty slot. **A class's
  own parts are cosmetics owned with the class** (`TCosmetic.Class`: the Minotaur's Horns and Bull Tail, the Lich
  Crown, the Witch Hat, the Spitter Shoulders, given by EquipmentService as a class is owned); **its movement is its
  bundle's** (Glide, Wing Flight with the Stone Wings, Broom Ride: PlanCosmetics.md section 8), and whether a look hides
  the avatar's own accessories is `TCosmetic.OverAccessories`, and what a class comes with (`TClass.Looks`, an aura too) goes into empty slots as it is picked and leaves as
  another is, while still on (`EquipmentCore.ChangeClass`); **how a body moves is its Movement look**
  (`EquipmentWearController.MovementOf`, read by the Doom and Stone Heart passives' clients and the Midnight Ride kind),
  and an ability borrows its part for the cast (a Gargoyle with no wings is lent them by `WingsCue`, a Witch riding no
  broom one for the ride; the Lich's crown cues need a crown worn). A whole look travels as one `EquipmentCore.TDress`
  (`PackDress`: a look Id a slot, then each look's paint and ADJUST), the locker's every change sent as `Equipment.Dress`
  and checked by `CanWear`; `Equipment.Looks` answers with what is owned, worn, painted and saved as outfits.
  **Every look can be repainted** (the COLORS pass, `ColorsCore`; PlanColors.md has each model's slots):
  `TCosmetic.Colors` or a piece's `TEquipment.Colors` names its colour slots, each painted its own colour, any colour or
  **a two-stop gradient** (`ColorsCore.TPaint`: Top, Bottom, Middle, Blend; saved as a code a slot,
  `ColorsCore.Encode`, 9 bytes on the wire), the gradient mixed in OKLab by each pixel's height over its slot's own
  height range. **ADJUST** moves a Head or Extra look (`EquipmentCore.ADJUSTS`, the weld's C0 past its attachment and
  its size; `equipmentPieces.Attach`), saved by look. Up to nine **outfits** (`TEquipmentSave.Outfits`, never the class): one slot free, the rest bought one
  at a time with one developer product (`EProducts.OutfitSlot`, `TEquipmentSave.OutfitSlots`, granted by
  EquipmentService after the dialog closes).
  **An aura is a cosmetic of its own slot** (`TCosmetic.Aura`: the Lich's through `doomFx`, a champion's through
  `championAura`, both put on by `EquipmentWearController`), `TCosmetic.Picture` its card's picture, as it has no model
  (the screen's avatar wears it in the dressing room, `EquipmentWearController.StageAura`; a story's viewport draws no
  particles). A bundle's cosmetic goes on into an empty slot of its place as it is given (`EquipmentService.GiveCosmetic`),
  and a cosmetic added to a bundle reaches those who got it before as they load (`ShopService`). **An aura has no
  texture: each of its slots is one colour family of its kit**, keyed on the family's own colour and moved by `fxPaint`
  (`GlobalClient/Utils/auraPaint`; a colour goes with the family whose hue is nearest; a gradient fades the family's
  particles over their life), and a card whose picture is the aura's own colour shows a white copy tinted by the first
  slot (`TCosmetic.PaintPicture`, `Assets/ui/rendered/white_copy.py`: the Lich Aura; the champions' emblems stay as they
  are). **No two auras may differ only in colour** (a player repaints any of them): each has its own
  shapes, motion and beat (`championAura.BEATS`, VFX.md 77), and a new one is filmed beside the rest in one paint. A glow keeps its colour (its ramp in the generator's `PAINT_FIXED`) unless the
  generator says `PAINT_GLOWS` for the model (the Rex crystals, the Brood neon and fangs, the soul fire: they glow in
  the picked colour); paint_map.py fails on a glowing pixel in a slot otherwise. **A trick's effects follow its piece's
  painted glow** (`TEquipment.Glow`, `EquipmentWearController.GlowOf`): the trick calls its kit inside the kit's
  `Painted(color, run)`, which hands out separately pooled copies recoloured by `fxPaint` (`ColorsCore.Shift`: only the
  kit's own colour family moves), so a boss's own effects are never painted; anything a kit runs on after a call
  (rides, waves, delayed beats) keeps the paint it started with. A cosmetic's glow does the same through
  `TCosmetic.Glow` (`EquipmentCore.GlowOf`: the Lich Crown's fire, the Stone Wings' motes). A glow written by code
  (a trick's, the crown's breath, the wings' pulse) looks the handle's appearance up at each write, so a repaint
  carries it on. **A new worn piece or cosmetic is made paintable from its generator on** (`PAINT` with
  `kit.paint_slot`, `PAINT_FIXED`, `PAINT_GLOWS`, then `paint_map.py` after its upload): Models.md section 63 is the
  checklist. Every client repaints the texture itself (`GlobalClient/Utils/lookPaint`, a
  SurfaceAppearance on an EditableImage: Roblox builds one from nothing else) from the model's paint map
  (`Utils/paintMaps/<Model>`, every pixel a tone of one slot's ramp, written by `Assets/models/Equipment/paint_map.py`
  from the uploaded texture: run it after every upload of a paintable model's texture), so its own colours are exact
  and a colour is a whole ramp worked out in OKLab (`ColorsCore.Ramp`). A new paintable model names its slots in its
  generator (`PAINT`: a ramp a slot, keyed on the tone the slot reads as, never its commonest) with no tone shared
  between slots. **Never Pixelated on an appearance built on an EditableImage**: the engine then samples a tiny copy
  of it and the whole hat came out one flat colour (2026-12-07); a painting is drawn 4x, a texel a block, sampled
  smoothly (`lookPaint`'s SCALE), and ree / ror do not show the fault. A runtime SurfaceAppearance takes only
  EditableImage content for every map (an asset id or a read-only DataModel copy is refused), so a glowing model's
  emissive mask is loaded once as an editable image (`paint_map.py` records its id) and every painting of it shares it;
  it stays a SurfaceAppearance, the only thing that glows. **A client's editable images share about 78 MiB** (measured
  2026-12-07): `EquipmentWearController`'s paint pass paints only the nearest looks (16 x the graphics scale, the local
  player's first) at 4x within 40 studs and 2x past it, the rest in their own colours; an outfit card's picture is
  painted at 1x (`lookPaint.THUMB_SCALE`). Needs "Allow Mesh / Image APIs" on in the
  experience's settings; filmed offline by `tools/ree/lookpaint.sh`. Every client draws everybody's looks (`EquipmentWearController`: accessories in `Models.Equipment`, a
  Folder a model, each Handle a MeshPart welded by the attachment it names, which R6 bodies carry; a piece
  can be several, one a limb; `equipmentPieces.Clone` draws them Pixelated); a class's own part hides none of the
  avatar's accessories (`EquipmentCore.Covers`). A mesh with a `Pivot` moves on the
  body (`EquipmentWearController/Joints`: the Rex Legs' tail bones and the Rex Skull's jaw, springs the body's motion
  and the tricks drive; Animations.md 29; its `Brood`: the Spider Legs' six two-piece legs, the abdomen and the fangs,
  each Pivot in its joint's own frame, Animations.md 30; its `Phylactery` and `Trophies`: the floating lantern, its
  lid, skull, fire and chain, and the belt's six skulls, Animations.md 32). **A piece that floats off the body rides
  the root, never the Torso**, and trails it round an arc (where the body is and which way it faces on two springs,
  its lag eased, never clamped): 3 studs out, every clip and lean of the Torso and a hard clamp on a run shook it
  (measured: the second difference of its world position read at the last render step); it carries ADJUST's move
  (`TPiece.Adjust`). A tell for "about to fire"
  never runs on a state shown out of play (a jar drawn full in the lobby trembled all the time). Lobby screen: the
  classes screen's EQUIPMENT tab (pieces, WEARING) and COSMETICS tab, **the locker** (`EquipmentController/Locker`,
  PlanCosmetics.md section 4: a rail by body place, one panel with the place's slots, ITEMS | COLORS | ADJUST, a foot
  slab, OUTFITS, UNDO | REDO | RANDOM | RESET | FRONT under the avatar, which stays turned as the hand leaves it there
  until FRONT), over one stage. Every change in the locker is worn on
  the avatar at once and sent whole; a paint past a look's own colours without the pass is tried on, never sent, and the
  foot sells the pass. The stage and the classes page each dress a bare copy of the avatar through
  `Lobby/Client/Utils/classAvatar` (a class's size, then `PutOn` a dress, `Move` its movement), so a change on one page
  shows on the other: a stage never copies the live body's worn pieces, which a screen opened
  before the change kept; another class shown on CLASSES wears the look with what it comes with put on. **The copy
  stands in the dressing room** (`Lobby/Client/Utils/dressingRoom`, Maps.md
  section 12): while the classes screen is up the camera is taken behind a cut into a room only that client has, far
  from the plaza, and the page on show stands its copy on the pedestal (`avatarTurntable.BuildInRoom`); the player's
  body stays where it stood; on COSMETICS the camera eases over so the avatar stands between the rail and the panel
  (`dressingRoom.SetCenter`). The room is lit in the shown thing's rarity, the avatar drops in as it comes up and hops
  on in a puff when another class replaces it or a whole look changes (UNDO, RANDOM, an outfit). A place without the
  room (a story) draws the copy in a ViewportFrame. Every tab stands one rig, the equipment page's copy of the
  class worn, kept for the whole visit (`EquipmentController.StageCopy`), so a tab change moves nothing; only another
  class shown on CLASSES gets a copy of its own, stepping on in a puff (`dressingRoom.Stand`), the one off the disc
  waiting on it hidden (`hiddenBodies`). Console: `gear give <piece|all>` / `gear clear` / `gear cosmetic <cosmetic|all>`.

### Enemies and navigation

This is the part that makes the game: keep its rules when the enemies change.

- **The cap is 255 alive, and it stays** (`EnemiesCore.MAX_ALIVE`): every living body carries its own hit-flash
  Highlight, and the engine draws at most 255 Highlights. **Nothing else may use a Highlight.** The game grows by
  enemy TYPES (behaviours, attacks, elites, bosses) and by health / damage / mix per wave, never by more bodies.
  Reserves are unparented clones (their Highlights take no slot).
- **A rig done with its body is parked and reused, never destroyed while it can be** (`EnemiesController`'s
  `retireRig`, as Ballarc's enemies are): in the scene, the crowd's skinned meshes are drawn as shared FastClusters,
  and destroying one rig or parenting a new one rebuilds its cluster (measured 2026-12-07, 60 rigs: ~4.6 ms a
  destroy, 3-4 rebuilds a new rig), where parking it (Root far away, clips stopped at once, bones at rest, Highlight
  resting) and taking it back for the next body of its type rebuilt nothing. A parked rig keeps its Highlight, so it
  holds one of the 255 slots and is the first to give way (`evictParked`). Bosses, bodies on leg IK and egg sacs are
  destroyed as before. **Never write an enemy mesh's `Transparency` or `Size`** in the scene: every write rebuilds
  the crowd's cluster, a step that stays above 0 as well (the arrival's fade does, every frame of it: Plan.md has the
  climb out of the ground that replaces it); a look changes through its Highlight.
- **The rig** is an R6 shape as ONE skinned MeshPart (`TData.TEnemyModel`, Models.md section 7): bones `Root` >
  `Torso` > `Head` > `Hair` / arms / legs; Root.Transform carries the world CFrame. **Every body is drawn up to the cap
  at once, so every triangle is paid that many times**; enemies cast no shadow. Clips are a shared set
  (`TEnemy.AnimationSet`), rotations only so they play at any size; each attack clip lands its blow at
  `EnemiesCore.ATTACK_CLIP_IMPACT` and is sped to the attack's Delay.
- **Clip switches are blended, never crossfaded or left to run out** (`GlobalClient.Utils.inertialBlend`, Animations.md
  section 17): a one-shot that runs out drops its pose in one frame and the engine's fade is linear. A fade asked of
  `EnemiesController` becomes a blend, every one-shot is watched to its end, and a hand-over the camera holds on (an
  intro's end) is authored into the clip instead.
- **A kill ragdolls** on the client (`GlobalClient/Utils/ragdoll`, which the lobby range's dummies use too), colliding with the floor only (raycasts at
  `Workspace.Arena`), then sinks and is destroyed; `MAX_CORPSES` caps them. A corpse keeps its own Highlight, the
  kill's flash fading into ash (`stepCorpseHighlight`), the first to give way at the cap: a rig's texture is a
  `TextureID`, so nothing else can tint it. An **overkill** (a blow worth 4x max health, decided by
  `EnemiesService`) bursts instead, its head thrown highest (`enemyImpacts`' `throwHead`). **Nothing may raycast or overlap-query an enemy**: ask
  `EnemiesCore.EnemiesSpatialHash`.
- **A boss is a giant under fire**: no flinch, no last-few outline and only a faint tint a blow; each bullet's light
  and sound land where it goes in (`EnemyImpacts.EmitBossHit`, from the client's own bullets), and the body reacts at
  each quarter of its health (`BossController.hurt`) and falls in slow motion (`TimeService.SlowMotion`). VFX.md 41.
- **A boss never spins on idle feet** (2026-11-28, "looks pretty cheap"): it goes the way it faces (`enemiesUpdate`,
  never crabbing down the field's way with its face lagging), and a turn of 50 degrees or more where it stands is
  stepped on its turn clips (`BossesCore.TURNS`, `BossService.beginSpotTurn`, `EBossMoves.Turn`), Root yawed along
  the clip's own curve on both sides; the side is picked by room for its head and tail (`turnWay`). A turn on the
  spot is smooth: a skid's judder (ChargeTurn) is not a model for it. Animations.md section 16 has the clip method.
- **Every boss warning is a dodge for a player who looks and a hit for one who doesn't**, measured, not felt: a 22
  stud/s player reacting in 0.3 s with 0.1 s of ping clears the worst spot near death, and one standing or strafing
  on is hit (a move that cannot catch either leads its target: `TEnemyAttack.Lead`). Wind-ups never go faster than
  `TEnemyBoss.WindupTempoMin`; the late fight grows by cooldowns. A run's warning is drawn as far and wide as it hits.
  PlanBosses.md, "Every warning is a dodge", has the method and the T-Rex's numbers. One exception, the user's: the
  web the Spider Queen throws from her line is in the air by its distance (`BossesCore.WebDelay`), so a player
  standing near her has next to no warning; still measured, per distance (`tools/lune/boss.luau`).
- **ArenaCore** bakes `Workspace.Arena` into a LAYERED nav grid (up to 4 floors per 2-stud cell: decks, bridges and the
  ground under them) by raycasting once per match, then links floors (step up 2.5, drop 8, no corner cutting). A floor
  too high to step onto below head height is a wall. `Blockers`, `Caps` and any part players cannot collide with are
  not floor.
- **NavService** floods one flowfield per living character plus one for all barricades (Dial's algorithm, at most one
  flood a frame). "Nearest" is path cost, so a player on a deck reached by stairs is as far as the stairs make them.
  `enemiesUpdate` steers down the field, refuses any step onto no standable floor, and goes straight when point-blank
  on the same level.
- `Enemies.Positions` carries an `EnemyPacker` buffer, reliable and whole (an unreliable event's ~1,000-byte payload
  limit would force chunking): a 9-byte absolute record or a 6-byte delta from the last position sent, at most 2,299
  bytes at 255. Both ends keep that last position per id (the server's per-player `sentQ` in `AOIService`, the
  client's `netBase`), written only by the stream; a body with no send time (`sentAt`) goes absolute, so anything that
  forgets a body for a player must clear its `sentAt`. Bodies far from a player's camera are sent less often (every
  tick within 160 studs, the farthest a client animates, 0.15 s to 240, 0.35 s past it), bosses always every tick
  (`OutEveryTick`).
- **Only the nearest bodies animate** (`EnemiesController`): within an animation distance and the nearest
  `maxAnimated` of those (the radius shrinks past the cap), the rest hold their mesh's rest pose (`holdStill` blends
  them out) and play no attack clip; one past the distance is drawn on each packet's spot and skipped between packets.
  Bosses and driven bodies always animate and are seen to 400 studs. Every playing track is Animator work each frame
  (218 bodies, 420 tracks: 0.34 ms on a PC, ~20x on a phone): never start a looping clip on a body outside the set.
- **A body with no packet for a second is parked and every clip on it stopped**, unless the client is driving it
  (`EnemiesController.Drive`). A boss the server takes out of the stream for a move (`Tags.Submerged`: under the
  floor, in the air) gets no packet meanwhile, so its driver holds it where the move ends until the stream is back
  (the Spider's `LAND_HOLD`): let go on the landing, a leap of a second or more lost its landing clip.

### What a client draws (graphics quality)

There is no graphics setting of our own: `GraphicsQualityController` (global) turns the player's Roblox graphics level
into a tier (levels 1-3 Low, 4-6 Medium, 7-10 High; Automatic is High on a PC, Medium on a phone, one tier down if the
place cannot hold 45 fps over its first 20 s) and a `Scale` (0.4 at level 1 to 1.6 at 10, 1 on Automatic). The norm
is the device's (PC / phone) and the slider moves it. New distances and counts a client spends on (bodies drawn or
animated, numbers, effects) read `Scale()` and follow `OnChanged`; never a settings row for them.

- **An effect that follows a held tool rides its Handle** (`Client/Utils/heldRide`: a part on a Weld, attachments on
  a welded carrier; the host `ViewmodelController.GetHandlePart()` in first person), never placed in the world from a
  Handle read at PreRender: the body's lean, the aim's turn and first person's copy move it later in the frame, and
  RunService connections fire last-connected-first, so connecting later never meant running later. Never on the tool
  itself (first person's copy is its clone). VFX.md section 6.
- **A glow that moves never lives inside a Humanoid's model or on a skinned mesh** (VFX.md 76, measured 2026-12-07):
  every part of a model holding a Humanoid (switched off or not) is one FastCluster, as is a skinned mesh's, and
  a `SurfaceAppearance` `EmissiveStrength` or `EmissiveTint` write (or `Material`, `Size`, or `Transparency` crossing
  0) rebuilds all of it (1.9 ms an avatar with a worn set, every frame it changes); `SurfaceAppearance.Color` and a
  Weld's `C1` are free. Worn pieces, class marks and the lobby's back gun are drawn outside the character
  (`GlobalClient/Utils/wornLooks`: welded to the body, in `Workspace.WornLooks`), and so is a held Tool's model
  (`wornLooks.Hold`, in `Workspace.HeldLooks`, on the Handle's Welds; the Tool and Handle stay in the hand). So
  anything that hides, fades or copies a body covers `wornLooks.Parts` too (a scene keeping a body out of view while
  a copy stands in for it calls `GlobalClient/Utils/hiddenBodies`: everything welded to it, its emitters and lights
  switched off, `fxBudget` throwing nothing off it, no glide cues), and `copyCharacter` puts the worn ones
  back in a copy as its "Equipment" folder; anything that looks into a held Tool asks `wornLooks.ModelOf`,
  `ToolDescendants` or `CloneTool`, never `tool.Model` or `tool:Clone()`, and never puts the model back in the Tool
  to do it (the PlayerModule then shows it, undoing first person's hiding; `WithToolsIn` is the one way, for a
  `ScaleTo`). First person's Humanoid holds only its arms (`Arms`), beside the gun. A ViewportFrame rebuilds on any
  glow write, in a Humanoid's model or not (cheaper outside). The glows are kept (the user's: a rare feature): never
  drop one to save the rebuild. Models.md section 64 is where each kind of model lives and why; performance/17 the
  numbers.
- **Every particle burst goes through `fxBudget.Emit(emitter, count, at?)`**, never `emitter:Emit`: scaled by tier,
  thinned with distance from the camera's focus (none behind it), and spent from one estimate of live burst particles.
  Ground warnings (`telegraphFx`) stay out: a warning is the hitbox. VFX.md section 5 has the numbers.
- **An emitter moved and fired twice in one frame draws only one of the bursts, and ror and ree draw both**: no
  preview shows it (four feet landing together ticked under one, 2026-11-27). A boss kit throws its templates through
  `Client/Utils/kitLayers` (`Place`: a fresh copy a burst a frame; never keep what it returns); anything else that
  can throw one template from two places in a frame takes its copies in turn (`gunFx`, `enemyImpacts`).
- **A joint that moves every frame is moved by a Motor6D's `Transform`, never its `C0` or `C1`.**
  - A `C0`/`C1` write solves the whole assembly again: 4.7 us on a dressed body of 51 parts, against 0.23 us for
    `Transform` (performance/18).
  - Worn pieces' joints are Motor6Ds (`equipmentPieces.Move`), their `C1` at rest.
  - A body pose's `C0` is written only when it has moved.
- **A drawn thing is written only when it changes, and sized from a small set**: a row of Beams or Attachments that
  does not move is laid once, not each frame of its life (the Double Axe's slash and fissure, VFX.md 64: each write is
  an engine call), and `kitLayers.PlaceSized` keeps a copy of a template for every size it is asked for, so a size
  worked out from a moving number (a holder's health) makes copies without end: round it to a few steps.
- **A thing of many parts (a rock of 38 pieces) rides one part of it**: every piece on a Weld to its heart, its C0
  written only when its place in the thing changes, and only the heart placed each frame (on a held tool's Handle, or
  anchored and moved in flight). A whole Boulder costs one write a frame where it cost 38 (`boulderFx`'s `setOffset`);
  a piece let go is anchored where its heart and offset put it. A piece made anchored never follows its Weld: unanchor
  it when it is taken for a hold.
- **The floor a blow breaks** is `Client/Utils/brokenFloor` (stud chunks of the floor in its colour: a crater, left
  open on a side by its `shape`, or single slabs along a crack): reach for it when a finisher hits the floor, and for
  the rarity's bar film the weapon beside its tier's best first (VFX.md 64).
- **A thing far over the play is scenery, not a burst** (a storm's clouds, VFX.md 67): `fxBudget` thins or drops
  what is far from the camera's focus, so it is fed with the focus as its place (`lichFx.Feed`'s last argument), and
  its emitters sit in a box that stands by itself (`lichFx.Stand`), never welded to a far part.
- **The sweep over every kit** (a deep tone among the bright, ramps that end dark, staged beats, sparks that jump and
  hang, something left after): PlanVfx.md is the order of work and what the user has already said, VFX.md 68 the study
  behind it. Each kit is filmed before and after first (`Assets/effects/vfxpacks/film` is the Double Axe's,
  `vfxpacks/sweep/pair.sh` any kit's). A beat that waits is `delay=` in the template, or a call on
  `Client/Utils/fxLater` stepped by the kit's frame, never `task.delay`. **A streak (VelocityParallel) flies thick and
  glowing and is gone before it settles or turns to point down** (the generator's `emitter()` fits every one; what
  hangs is square pixels): VFX.md 69.
- A new boss's effects: VFX.md section 44 is the order of work and what the user expects (the last boss's weight,
  nothing appearing in one frame, no Neon lines on the floor), section 43 the Spider Queen's kit to start from.
- An explosion carries the shared glow (`kit.afterglow`, `rays`, `streaks`, `pops`, `glints` in
  `Assets/effects/pistol`): VFX.md section 51 has the layers, how to size them to a blast and how to check them. A
  preview whose log says `yielded` or `script error` drew nothing: fix the preview before judging the effect.
- The tier also switches the place's own Lighting (Medium: SunRays, DepthOfField off; Low: Bloom, shadows off).
- The measurements behind all of it, the harnesses to re-run, and how far ree / rur / ror match Studio:
  `performance/optimization-2026-11-26/RESULTS.md`.

### The lobby

`LobbyService`: pads under `Workspace.Lobby.Pads`, numbered by name order. The first player on an empty pad (walked
on, or put there by PLAY) is its host and picks size, map and access in the party menu; the rest join until it is
full, when the countdown drops to `PadsCore.FULL_COUNTDOWN_SECONDS`. A player on a pad is anchored there until EXIT.
The pads' rim and glow are built on each client (`LobbyController/PadArt`).

The lobby has no `Workspace.Arena`, and `sightCast` with no params casts at the arena, so in the lobby it finds
nothing: a client that needs the lobby's floor or walls (an effect landing, a lash lying on the floor, a wall a crack
stops at) casts with params including `Workspace.Lobby`, as `stepFx` and `WhipController` do (the range's own code,
both sides, uses `RangeCore.SightParams`).

**The leaderboards** (`LeaderboardService`, global; `LeaderboardController`; `LeaderboardsCore`): MOST KILLS and
HIGHEST WAVE, each ALL TIME, WEEKLY and DAILY, one OrderedDataStore a board and period (Studio writes its own); MOST
KILLS is the most own kills in one run, never a total. The Game place posts a run's kills as they land and the wave a
player who started the run reached as it is saved (`MatchService`), written every minute, on leaving and on close; the
lobby posts the all-time figures from the profile (the best run's kills and the best wave of its records) as it
loads. The lobby reads one board every 15 s in turn
(GetSortedAsync is 5 a minute and 2 a player) and sends it only when it changed. Drawn in the LEADERBOARDS room on its
boards, title bands and plinths (Maps.md section 11, UI.md "the leaderboards"). Each board's #1 of all time is a
statue of their own avatar the server builds (`LeaderboardService/Statues`: R15 with its layered clothing, never the
match's R6 body; built on a client it lost its clothes),
posed by every client on its board's keyed loop in its board's aura (`LeaderboardController/Pose` and `Aura`,
Animations.md 45, VFX.md 77) under its board's crown (`LeaderboardController/Crown`: `make_champion.py`'s crowns,
uploaded as equipment, `Models.Equipment.ChampionCrown<Kills|Wave|Both>`). A player #1 of all time on both boards also
stands in the room's middle (`Boards.Both`: the server stands it, every client reads its plaque off both boards) in the
purple crown and aura, on its own nonchalant loop. **A board's #1 wears its crown and its aura** (a head cosmetic and
an aura cosmetic with `TCosmetic.Leaderboard`: the red Kills Crown and Kills Aura for any MOST KILLS board, the blue
Wave ones for any HIGHEST WAVE one, the purple Grand ones for one of each at once):
the lobby gives both as it reads them #1 (`EquipmentService.HoldCosmetic`, each worn as it is new, the crown's receipt
played by `ShopController` off `Leaderboards.Crowned`) and takes both back, the slot's look left empty, once its
boards say otherwise and `LeaderboardsCore.CROWN_HOLD_SECONDS` (a day) have passed since a lobby last saw them #1
(`TEquipmentSave.CosmeticsHeldUntil`). A champion's aura is drawn by `GlobalClient/Utils/championAura` in both places
(fed by `EquipmentWearController`; the kit `Effects.LeaderboardFx` is in every place).
Console: `crown kills|wave|clear`.

**The range's dummies are the match's zombies** (2026-12-04, the user: a grab "works bad, probably because those
zombies are not really skinned meshes"): each is drawn as the stand-in monster's skinned rig (`RangeController/Rigs`:
`RangeCore.STAND_IN`'s model and clips, Idle while the range is drawn, its Attack for a biter's swing), each on the
place's `Stand` (all a `Range.Targets` model holds: the old part zombies were taken out on 2026-12-07, as raycasts at
the lobby took their green for debris), shot by the stand-in's own shape, and a kill ragdolls with a match corpse's numbers (`GlobalClient/Utils/ragdoll`), the dummy
dropping back onto its stand as a match zombie arrives. A trick that works on bodies is tried there as it plays in a
match. The dummies have the stand-in's health (`RangeCore.HEALTH`, 33): every gun past tier 1 kills one a shot, so
anything that builds over several hits (a chill to frozen through, a shock to its strike) never shows there; judge
those in a film on the data's numbers or in a match. The rigs face their own +Z (as `EnemiesController`'s `buildTarget` has it) and their Idle keys Root: placed by
their feet's frame, turned half round, and a fall starts from the frame last placed, never Root's Transform.

**The SHOP's theatre** (`TheatreController`, Maps.md section 14): the SHOP room is a glass case where a featured
offer this player does not own plays its scene in the world, with the game's own effects, sounds and zombies, all
coming in through hatches in its ceiling (a class bundle's through the shop card's own scene code, `Show.InWorld` on a
scene of its own for the case that ends as the card's does; the Shark Launcher's `TheatreController/SharkShow`). Its
three surfaces (`TheatreController/Screens`: the marquee and the back wall's niche on the offer's own card face, and
the hologram on the glass) switch, buy and turn the sound on, which is off until asked: every theatre sound goes
through its `isHeard`, the shark's through `SharkShow.SetHeard`. The glass frosts between shows; a show runs only while
the camera is near (nothing of it runs while a screen's show room has the camera), and what it throws (bricks, corpses) stays behind the glass (`thrownPieces.Rooms`,
`Zombies`' `TKit.Room`), its bricks landing silent while the sound is off (`thrownPieces.TRoom.IsHushed`). A beat's
effects-module callback is routed by its negative caster id (`Show/Routes`) and never reaches the lobby kinds' own
handlers (their sounds and shakes).

**A gun or class Gems do not buy opens its offer card** (`ShopController.ShowOffer` / `ShowPlus`, `ShopController/Popup`:
the shop's own card for its bundle, or the Plus card of a gun Roblox Plus members claim free, `TGun.IsPlus`), over the
screen up, with its price under it and EXIT going back one step: UI.md, "The offer card". Plus membership is
`Player.HasRobloxSubscription` (ShopService, `Shop.Plus`), never `MembershipType`.

The lobby's screens (classes, weapons, index, quests, daily, settings, codes, shop) are one up at a time: opening one
from over another goes through `LobbyController`'s `swapTo` (the screen up leaves, then the new one comes in), and a
new screen joins `isPlayerScreenUp` and `closeScreens`. UI.md, "A screen's life", has the rest.

**The free rewards** (`FreeRewardsCore`, `FreeRewardsService`, `FreeRewardsController`): like, favorite, notifications
and the group each pay Gems once, and all four the SCAR, which no other way gives (`TGun.IsFreeReward`: its weapons
slab reads FREE REWARD and opens the screen). Roblox lets a game check only the group (on the server, from a fresh list
of groups: `IsInGroupAsync` keeps its first answer). The like is done as other games do it: its first press is written
down (`FreeRewardsCore.LIKE_ASKED_KEY`) and its claim opens only in a later visit (leave, like, come back); the
favorite and notifications are Roblox's own prompts answering on the client. Opened by the plaza's gift
(`Workspace.Lobby.Map.Extra.FreeRewards`, a pressed prompt, built by `tools/lobby/free_rewards_pad.luau` in the lobby
and the AFK place) through `swapTo`. The gift is `Assets/models/Lobby/FreeRewards/Gift.bbmodel` (`make_gift.py`;
`export.py`, `to_fbx.py`, `upload.py` beside it, the Witch's chain), a MeshPart a piece: the controller turns and bobs
it and, while the screen is up, opens it in the generator's `OPEN` pose (a Blockbench turn is about X first). Story: `tools/uimatt/FreeRewards.story.luau`, renders `Assets/ui/freerewards/preview/`.

### The AFK world (AFK place)

The lobby's code in a place of its own (`AfkCore.IsAfkWorld`), so everything the lobby has works there: the range's
guns, abilities and dummies, every screen, the pads, the player list and head tags. On top, only there: `AfkService`
pays every player with a loaded profile Gems and XP each interval (`AfkCore.DEFAULTS`, the live `Afk` config key;
Premium doubles the Gems), and `AfkController` draws the AFK panel under the HUD's top row (`Panel`: the session's clock
and totals, a bar to the next payout, LOBBY) and flies each payout into the HUD's Gems counter and level plate as a
code's do (held back by `HeldGems` / `HeldXp`, which `LobbyController` adds in). A client with no input for
`AfkCore.REJOIN_IDLE_SECONDS` (19 minutes: Roblox kicks at 20) asks `Afk.Rejoin`, and the server moves it to another
server of the AFK world with the session's time and totals in its teleport data (display only, capped). The plaza's
AFK keeper (`Workspace.Lobby.Map.Extra.AFKWorld`, its Custom-style prompt `Travel`, its words set in each place) takes
a player there from the lobby and back; its prompt is drawn in the house look by `PromptController`. Results are never
shown there (no elevator: `ResultsService` leaves the run for the lobby). Its map is its own (Maps.md section 10):
made by `tools/afk/layout.py` from a copy of the lobby's kept in `ServerStorage.AfkWorldSource`, the pads standing
round the plaza with their ships, invisible walls round it all; lit as the lobby is. The beds left in the air float
on a force (`AfkController/Levitation`: a client-only bob on the server's clock over a field of light). The panel's story is
`tools/uimatt/Afk.story.luau`, its renders `Assets/ui/afk/preview/`.

### UI and the top bar

UI is `vide` (`src/Global/Client/UI`: `Theme`, `Components`, `ConsoleUI`; the HUD in
`src/Game/Client/Controllers/HudController`). The current HUD is a placeholder; the real one follows `UIMatt.md`.
`UI.md` is Ballarc's UI method (benches, motion, juice): its lessons apply, its pixel look does not.

- Every icon is a rendered picture drawn as `Components.Picture(EIcons.X, ...)` (only Robux stays a flat glyph);
  `EIcons` is generated by `Assets/ui/rendered/build.py`; `UI.md` "Icons" has the rules.
- **Every screen is built from the shared parts, never a copy of its own** (UI.md, "One look, one gesture"):
  `UI/ScreenMotion` (open and shut: panels drop in top to bottom, titles slide in from the left, a panel's content one
  short wave of rows, grids a diagonal wave, EXIT with the first panel, everything lifting out together), `UI/TabBar`
  (every tab bar; the daily screen's header is the model), `UI/Heading` (rules, window / panel / section titles, gold
  info words), `UI/DetailParts` (a details panel's ?, cost block, SHOW / HIDE, slab words), `UI/StatParts` (every
  stat: a row over a level bar, a bonus on its band, a stat that levels through `LevelRow`). A new look is a change to
  the shared part, made once for every screen: matching numbers screen by screen drifted for six rounds in one day.
  Before showing a UI change, compare it across screens (`tools/uimatt/compare.py rest` and `film`) and run
  `tools/uimatt/sweep.py`.
- Every button, card and plate is the gloss look, built only in `Components` (`Slab` for words on colour, `Card` for a
  picture, `DarkPlate` for anything not picked, `Panel` for a window): a light is an inner `UIStroke` on the face
  (`Components.RimLight`), never an extra frame. UI.md, "Buttons and cards, the gloss look", has the recipe and every
  round sent back; check a change on `tools/uimatt/Buttons.story.luau` at `--scale 4`.
- **An edge or a thin line is drawn in whole screen px, never as frames**: below 1080 a UIScale makes a 1-3 px frame
  a fraction of a px, and Roblox snaps each frame edge alone (rules gone under the party screen's titles, a Gems
  tile's edge 2 px on one side and 0 on another, 2026-11-30). An edge is `Components.Border` over a frame painted the
  face's colour, never an edge frame with the face inset in it; a 1-3 px line is `Components.Hairline` (never inside
  an AutomaticSize frame); a thickness worked out from the scale goes in a float through `UI/PixelSnap`, never an
  Offset (a whole number). Check with `tools/uimatt/pixels.py`: UI.md, "Lines and borders in whole pixels".
- Corner brackets stand one distance off everything (`Components.Brackets`, never a number per screen), a picked piece
  closes its own brackets into an outline, and two pieces stand far enough apart for the worst case (a press with the
  hand on one): `UI.md`, "Brackets, picked and side by side", is the check every new piece passes.
- **A phone draws the UI at about 0.3 and grows every label** (Roblox's Text Size setting follows the phone's font
  size): `TextSizeController` caps each PlayerGui label at `TextSize x` its UIScales, a text measure asks for
  `size - TextSizeBoost()`, a full-screen overlay sets `ScreenInsets = None` (never `IgnoreGuiInset` alone), and the
  top bar's icons keep their size, so a piece in the top band must clear them at phone scale. A button never takes the
  finger from the thumbstick (`TouchPassController`: touch passes through, a tap still activates), so a touch reaches
  `UserInputService` unprocessed and a listener acting on the world at a touch checks for a button at the point first. Render a UI change at
  the phone's density too (`--viewport 2400x1080 --scale 0.566`): `UI.md`, "Phones".
- **One bigger layout for PC and phone, held to the user's phone and Survive a Million Monkeys' screenshots** (`ui/`,
  `ui/SAMM/`): no word under 20 px at 1080, a word never touching its stroke, every lobby panel under Roblox's top bar,
  pieces clear of the thumbstick, jump and fire buttons, neighbours aligned. Measure (`tools/uimatt/phone_measure.py`)
  and frame (`tools/uimatt/phone_frame.py`) every UI change at the phone's shape before showing it: `UI.md`, "Phones,
  round 2". On a laptop or monitor (`GuiService.ViewportDisplaySize` Medium, no touch) a HUD draws that layout at
  `Theme.DESK_SCALE` (0.8) through `Theme.HudScale`, only smaller; what stays big on a PC takes `Theme.FitScale` (the
  upgrade picks, the lobby's entrance).
- **Every UI gesture is timed on `UiClock`** (`GlobalClient.UI.UiClock`), never `os.clock()`: stamps and clock
  sources read `UiClock.Now()`, and a clock that runs only while something moves is `UiClock.Motion(clock)`
  (`stir(untilAt)`), never `if now < motionUntil then clock(now) end`. A clock stopped by the frame's time leaves its
  last write short of the gesture's end when one frame outlasts the window: a phone's 3 s hitch at a match's start drew
  the fire button at nothing all match (2026-11-30). Real time (a countdown from server seconds, an expiry, a dialog's
  wait, input repeat) stays on `os.clock()` and is never compared with UI time; another system's `os.clock()` stamp
  drawn on a UI clock goes through `UiClock.FromOs`. Check a gesture under a 1.5 s freeze: UI.md, "UI time is
  `UiClock`".
- **vide: never `:Destroy()` in a `vide.cleanup` what that branch returns** (a `switch`, `show` or `derive` child):
  vide unparents it after the cleanup and throws on its locked Parent, leaving the child list half updated. Destroy a
  frame later (`task.defer(piece.Destroy, piece)`). Two derives off one answer can disagree for one pass inside a
  `vide.batch`: read the newer one with a fallback. `python3 tools/uimatt/sweep.py` runs every story's every Moment
  and lists the errors: run it after a UI change, and give a story every source its screen gained. UI.md, "Engine
  facts found here".
- A purchase or upgrade press is never dropped while the last one's Gems fly: ask at once, price it past the presses
  still asked, one stamp a level (`LevelStars`; UI.md, "Levels bought").
- A world point drawn on the screen (a lock-on mark) is projected in a `BindToRenderStep` after the camera's
  (`Enum.RenderPriority.Camera.Value + 2`), through the camera the frame is drawn with, never at PreRender.
- **A ProximityPrompt is drawn in the house look**, never Roblox's: its Style is Custom in Studio and the system that
  answers it asks `PromptController.Draw(name, picture?)` (global), which shows `UI/WorldPrompt` while Roblox shows the prompt.
  It is a ScreenGui placed over the part, so no always-on-top billboard (a head tag) covers it. UI.md, the keeper's
  prompt.
- **A write anywhere in a ScreenGui lays out every visible element in it again**, the same value excepted
  (performance/runui-2026-11-09: ~1.15 us an element on a PC, the phone's biggest UI cost). So the HUD is three
  ScreenGuis by how often they are written (`HudController`'s `hudRoot`: calm `Hud`, `HudLive` for Wave, Items and
  Down, `HudTop` for flights, banners and screens): a piece that moves every frame goes in `HudLive`, never in `Hud`.
  An idle loop gets its own clock (`state.Breath`, not `state.Now`), a spring that can go back to 0 is a
  `Hand.Spring` (a bare vide spring heading to 0 never settles), a number label rewritten most frames has
  `AutoLocalize = false`, and a ScreenGui with nothing showing is switched off. Check a UI change's cost with the
  census probe (`performance/optimization-2026-11-26/harness/studio-hud-census.client.luau`) and its look with rur
  pixel diffs of `tools/uimatt` stories.
- **A panel that is not drawn reads a clock that does not run** (`EquipmentController/Parts.WhileOn`): every gesture
  worked out from a screen's shared clock against its stamps re-runs on a hidden panel too (`Visible = false` skips
  layout, not the script or the writes), and a UIScale it writes makes `TextSizeController` and `PixelSnap` rewrite
  every label and stroke under it. The classes screen's tab switches dealt the hidden locker and every body place's
  grid in again, about half of their hitch (performance/18).
- **A class bundle's show on the shop's hero card** (`ShopController/Stage/Show`) is one scene run live in a
  ViewportFrame (the game's look, free: of the effects only their parts, laid by each kind's own exported code into
  the viewport's world, or for a class whose look is mostly parts by fresh copies of its own effects modules pointed at
  the viewport, `LichCard`, `GargoyleCard`, `BogCard`, `WitchCard`) and filmed offline with the effects for a video (2,000 Robux an upload: not the default);
  the same beats play in the SHOP theatre's case (`<Class>Case.luau`). UI.md, "the shop's bundle shows", has the order
  of work, the user's rules from the Minotaur's eight rounds and the Lich's two (the game's own pieces, measured frame
  by frame before showing, subjects on the picture's side, an animated ending, **no zombie ever standing waiting**,
  crowds staged by when their blow lands, one hit-stop a blow, smoothness measured with `smooth.py`, staging faults
  with `staging.py`: a hero never idle while its summons work, every summon with its own crowd, no crowd walking off) and
  the engine facts; `Assets/ui/shop/show/README.md` the tools.
- `GlobalShared.TopbarPlus` is a vendored TopbarPlus v3 with local changes (Butler instead of Janitor, a `PixelSkin`
  feature that is Ballarc's look, its own pad feature off): update it by hand, never from Wally.
- **The controller** (UI.md, "Kill All The Monsters: controller support"): `GamepadController` owns the pad's
  selection, B / LB-RB stacks, menus, rumble and the key stickers; `UI/PadMarker` draws the selection as the UI's own
  brackets made thick, replacing the button's set. A new window is one `GamepadController.Screen` call (where the
  selection lands, B, its tabs, its own pad keys); a new button a pad should reach needs nothing if it uses
  `Hand.Track`. A window whose every other button has a key is walked in its list alone (`List`), and key pictures
  stay inside their panel (UI.md, controller support, round 2). `CanvasPosition` is screen px under a UIScale: read
  and write it through `Scrollbar.Units`. Never put the selection on something the player did not open: while one is
  set, the engine moves it with the left stick and A, and the body stops.

### Networking

Two Blink networks, each with its own **256-event id space** (ids are one byte; the 257th generates without an error
and breaks at runtime): `blink/.blink` for hot gameplay (both places), `blink/Meta.blink` for cold domains
(`Configs`, `Profile`, `Lobby`, `Console`), required as `GlobalClient.NetworkMeta` / `GlobalServer.NetworkMeta`. Domain
files live in `blink/Client` and `blink/Server`, each imported by one network, never both. Single-value payloads are
written bare (`data: boolean`): `(boolean)` does not parse. Blink comments are `--`, not `//`. Never use plain
RemoteEvents for game traffic.

The conch console (`GlobalCommandsService`, `ConsoleController`, `ConsoleUI`) opens on backquote for a player given a
role by their rank in group 34796361 (today only Admin 254 and Owner 255 reach a role), and for everybody in Studio
and the test places; `Commands.md` lists every command. The Game place's server commands (`pause`, `wave`, `win`,
`enemy spawn|clear`, `nav`, ...) are in `Server/Services/CommandsService`, the lobby's in its own, the ones both places
share (`gear`, `kick`, `plus`, `policy`, `imacheater`, ...) in `GlobalCommandsService`, and the camera's (`camera`,
`zoom`, `freelook`) in `CameraController`; their argument types are `Types/CommandTypes`, which both sides require.
**A server command takes its runner's run off the leaderboards** (`GlobalServer/Utils/runCheats`, marked by
`Conch.on_command_run`): no kills or wave posted, no record, trophy or NEW BEST, until `imacheater` lets them through.
A command that cannot change a score goes in `GlobalCommandsService`'s `UNMARKED`; one that saves or ends the run
inside its own callback (`win`, `wave`) marks first itself, as the hook runs after it. **No console benches**: effects
are judged on offline films (VFX.md section 1).

### Data

`src/Global/Data/<Kind>/*.luau`: a typed local (`local data: TData.TEnemy = {...}`) returned frozen, so the analyzer
checks it against `TData`. Registered by `DataCore` (`Enemies`, `Weapons`, ...: `ById` / `All` / `Every`). Ids in
`src/Global/Types/Enums/Data`, never reused. **Every record but an ability says `Enabled`** (an ability goes with its
class): `false` keeps it from players and `DataCore`'s `All` holds only enabled records, so anything players are
listed, sold, dealt, dropped or given reads `All` (or a list built from it: `LoadoutCore.ByTier`, `EquipmentCore.All`
and `Looks`), and a server handler that takes an id checks `Enabled` (buy, equip, try, place). `Every` and `ById` hold
the disabled too, for the console (`weapon hold freezeray`) and for lookups of what something already holds (a saved name, a
Tool's name). A loadout tier holding a disabled gun holds its starter (`LoadoutCore.EquippedOf`). Content waiting for
a date is added with `Enabled = false` and switched on then (the Freeze Ray, until Christmas). Enemies name their models (`ModelName`) rather than holding
them, so data loads before the art is in the place.

**A gun's `Name` is plain words a kid reads at a glance** (the user's rule, 2026-11-30, after Survive a Million
Monkeys' list): what it is (`Pistol`, `SMG`, `Pump Shotgun`, `Assault Rifle`, `Sniper`, `Heavy Sniper`, `Machine
Gun`), or a real name only when players already know it (`AK-47`, `SCAR`, `UZI`, `Revolver`); never a model number
(`M107`, `UMP45`, `SPAS-12`). The name says what kind of gun it is, so the weapons screen shows no type word: it shows
what the bullets do instead (UI.md, "the weapons screen's trait tags"). The `Name` is also the save key
(`TProfile.Loadout`) and what `ShopCore`, `DailyRewardsCore`, `backGunFits` and `weapon hold <name>` look a gun up by: a
rename changes them all, and a migration once the game is live. The EWeaponsIds keys, file names and `ModelName` keep
the pack's names. A gun only the daily rewards give says `IsDailyPrize` (the Rocket Launcher, week 1's day 7), one only
a bundle gives says `Bundle`: neither is sold for Gems or featured (Balance.md sections 2 and 10).

## Performance Rules

Measured in this engine, not assumed. Harness, full tables, and where these rules disagree with
[luau.org/performance](https://luau.org/performance): [performance/15-luau-idioms.md](performance/15-luau-idioms.md).
Read it before changing a rule here.

### Loops and tables

- Prefer `for _, v in t do` (8-35% faster than `for i = 1, #t do`; `pairs` / `ipairs` within noise). Numeric loops
  only when the index is needed for more than reading `t[i]`, or for a range. Don't hoist `#t` into a local: the bound
  is evaluated once anyway, so it only adds a `MOVE`.
- Known count: `local t = table.create(n)` then `t[i] = v` (1.6-2.3x faster than `t[#t + 1] = v`). Unknown count:
  carry a counter (`c += 1; t[c] = v`) instead of recomputing `#t`. `t[#t + 1] = v` vs `table.insert(t, v)` is 1-9%, not
  where the time goes.
- `table.create(n)` or `table.clear(t)` reuse both beat a fresh `{}` by 1.3-1.9x and equal each other; prefer reuse
  when a table is at hand (no garbage at all).
- Use early returns to minimize nesting.
- Never loop over a table literal that may hold a nil (`for _, x in { a, b, c } do`): a nil in an array cuts it short,
  so the entries after it can be skipped (the Cauldron's fire and steam were never let go once its fall's rider was
  nil). Test each one.

### Calls

- No helper from **another ModuleScript** inside a hot loop: ~15ns a call the compiler cannot optimize past a
  `require` (10k calls a frame = 0.15ms). A **same**-module helper costs nothing measurable, so this is no reason to
  inline by hand. Move the helper into the module, or hoist it to a local outside the loop (`local lerp = Tools.Lerp`,
  20-25% on its own).
- Call builtins directly, not as methods: `string.byte(s, i)` is 2.2-4.1x faster than `s:byte(i)` (the method form
  loses the fastcall). Localizing the builtin makes no difference.
- Hoist Instance property reads out of loops: `workspace.Gravity` ~40ns a read vs ~3ns cached, 15x. Every property read
  is a C++ reflection call, an order of magnitude over any Luau table or global access.
- Localize Roblox mutable globals (`game`, `workspace`, `script`, `plugin`, `shared`) only when a loop reads them tens
  of thousands of times (~0.7ns a read). Never localize non-mutable globals (`math`, `table`, `string`, `Vector3`,
  etc.): `GETIMPORT` resolves them at load, so localizing only adds a `MOVE`.
- Never use `getfenv`, `setfenv` or `loadstring`: they destroy the safe flag for the whole script, disable `GETIMPORT`
  for all globals and switch off inlining for the whole module.

### Objects and closures

- Constructors: `table.clone(STUB)` of a **metatable-free** module-level stub instead of a fresh table (1.4-2.6x faster
  on median, far steadier under GC). A stub carrying a metatable clones 1.5-2.4x slower.
- Needing a metatable: `setmetatable(table.clone(STUB), MT)`, same cost as the bare clone, ~2x cheaper than cloning a
  stub that carries it.
- Metatable OOP over closure OOP for objects made many times (e.g. ECS entities): closures copy methods into every
  instance, metatables share one table.
- `__index` straight at a table, one level deep, ideally the metatable itself: a three-deep chain costs ~2x, an
  `__index` **function** ~2-3x. Call `obj:Method()`, not `obj.Method(obj)` (1.1-1.5x).
- Read static fields off the class (`Class.Static`), not an instance (`obj.Static`): ~3x through `__index`.
- Never capture a local declared **inside** a hot loop, above all a mutable one (3.0-3.5x and 4.9-6.8x a plain call).
  A closure capturing nothing or only immutable module-scope locals is cached by the compiler (1.6x): no need to avoid
  it. In factories pass captured values as parameters (`self`) so Luau emits `DUPCLOSURE` (one shared function)
  instead of `NEWCLOSURE` (one per call).
- Pre-bind a table field to a local before a loop only when the loop reads it **multiple times** (`local originX =
  grid.OriginX`); a single read gains nothing and adds a `MOVE`.

### Math and directives

- Keep positions and directions as `Vector3`, not three numbers: one vector op beats three scalar ops by 2.1-3.3x, and
  building a `Vector3` in a loop is free (values, not heap allocations).
- `--!native` on parallel Actor scripts and math-heavy utility modules: 1.4-4.2x on code that stays in Luau
  (arithmetic, calls, tables), nothing on allocation-bound code, and **slower** Instance property reads and
  cross-module calls, so keep it off services whose hot loop is mostly engine calls.
- `--!optimize 2` does nothing here (already level 2): harmless where it sits, not an optimization to add.
- `task.wait()` over `wait()`.

## Logic & Syntax

- Assign with `if then else` expressions, not `and or`: `local value = if condition then a else b`, never
  `condition and a or b` (fails if `a` is false or nil).
- Test truthiness directly (`if isRunning then`, `if not isRunning then`); never `== true` / `== false` **in a
  condition**. `x ~= nil` where nil is the actual question (an optional value, or one that may legitimately be
  `false`); `x ~= false` for a default-true field (`if data.HasFoliage ~= false then`), which truthiness gets wrong. As
  a *value*, `params.Centered == true` is fine: the normal way to get a real boolean from a maybe-nil field.
- Invert and leave early: guard clauses at the top, one line each (`if not entity then return end`), so the body sits
  at one indent level. StyLua keeps them on one line (`collapse_simple_statement = "ConditionalOnly"`), Selene allows
  them (`one_line_if = "allow"`).
- Constant keys with a dot: `ESoundsIds.ClickHud`, not `ESoundsIds["ClickHud"]` (readability only: same bytecode and
  speed, `performance/15-luau-idioms.md` §10). Brackets for variable keys (`Lookup[EFoo.Bar]`).
- Never use Instance attributes (`SetAttribute`, `GetAttribute`, `GetAttributeChangedSignal`). Tuning lives in code,
  keyed by name where it must be per-instance (`MapsCore.MAPS`).
- `type()` for Luau types (`"string"`, `"number"`, `"table"`), `typeof()` for Roblox ones (`"Vector3"`, `"Instance"`),
  so the kind being tested is obvious at the call.
- A `Name` enum's value that is saved (a profile key) is a saved key: changing it renames it in every save, so it needs
  a `DatabaseService` migration; renaming the enum's key breaks every require (never do that).

## Module Layout

Every file opens in the same order, so anything can be found by where it sits:

1. The file header comment: what the module owns, in a line or two (rules below).
2. Services via `game:GetService("...")`; never `game.Workspace` and friends.
3. Packages (`ReplicatedStorage.Packages.*`), then project modules (Network, sibling Services/Controllers, Cores, ECS,
   Utils), then Types. One `require` per line, all at the top. Only two stay in the body: the dynamic one
   (`require(data.Module)`, the module a data table names) and the lazy one behind `RunService:IsStudio()`, which must
   not load in production.
4. Derived locals off the above (`Network.Server.Gifts`, `Players.LocalPlayer`, `Workspace.CurrentCamera`).
5. The module table, then its constants and module-level state (`Tune`, caches, connections).
6. The functions in three bands, then the `return`:
   1. **Public API** (`function Module.X`): what other systems call, what a reader opens the file for.
   2. **Internals** (`local function`): each above its first user, which Lua requires anyway (above its definition the
      name is a nil global that fails only when that line runs; `selene src` reports it as `undefined_variable`, so run
      it after moving a function). A helper a public function needs sits just above it; one only the lifecycles use
      goes last, just above them.
   3. **Wiring**: Ignis lifecycles (`OnStart`, `OnPlayerConnected`, `OnCharacterAdded`, ...), network listeners
      (`.On(...)`) and signal connections, which can call anything above.

   No forward declarations to get the API above its helpers (`local foo` at the top, defined below): a second list of
   names to keep in sync, and a missed `local` makes a global without an error. State built out of local functions (a
   table of callbacks) is an internal, not state. A big file in banner sections (`EnemiesController`) keeps them
   inside the bands: state sections, then function sections, grouped by topic. Class modules (`SpatialHash`, `Grid`)
   have no wiring and are sectioned per table. A `.client` / `.server` script is not reordered: its top-level
   statements run in file order.

Functions repeat that shape: guard clauses, argument defaults, locals, main logic. Return only when there is something
to return.

- A function reads in steps: one blank line between steps (load, rebuild a table, connect), none inside one, however
  short the function. Two blocks doing different things are two steps. Never two blank lines (StyLua collapses them),
  and not between every line: the guard clauses are one block, and so is a run of locals read together.
- A loop is a step of its own:
  - Its inputs and accumulators are the paragraph above it, with a blank line between. A single setup line stays
    attached: the `table.clear` directly above the loop that refills that table.
  - What comes after is the next step (the `return` of what it worked out, publishing a list it built, a guard on what
    it counted, the append a check-loop allowed). Only what closes the loop stays attached: `table.clear` of what it
    emptied, `debug.profileend`, releasing the lists it used.
  - A `return` after any block is its own step, with a blank line before it.
- No blank line between a local and the `if` that tests or builds it (`local bounds = ...` then `if not bounds`), nor
  between a get-or-create `if` and the line using what it made (`subs[player] = true`), nor inside a small block (an
  `if` branch, a short callback) or a tight loop body whose filters and work are one step.
- Past four or five parameters, take one table (positional mismatch gets likely). Except hot paths (`Grid`,
  `SpatialHash`, packers), where the allocation costs more than the risk.
- Comments say **why**, not what, next to the code they explain. One earns its place by stopping a mistake: an engine
  quirk ("the PlayerModule restores RotationType, so it is set every frame"), a rule a future edit could break, or a
  fact the code cannot show (a project setting, another system's behaviour). Delete what the code already says: a
  stale comment is worse than none.
- **The file header is short**: what the module owns, plus only the rules binding the whole file and facts from
  outside it. A reason for one function goes on that function. No implementation walkthrough, no list of what the
  file does not do, no design rationale.
- **Comments do not name the reference games** (Anime Zombie Survival, Ballarc, BeACastleLord): origin is history the
  reader cannot follow. Write the reason itself ("a kill that does not flash reads as a miss"), cite a measurement by
  its file under `performance/`, never list what was left out of the original. Name one only where the reader has to
  go there: an asset it owns or holds (group-owned clips, uploaded image ids, a model to insert from its place) or a
  vendored file.
- **A module's main chunk holds at most 200 locals** (Luau's register limit). Past it the file fails to load ("Out of
  local registers") and so does every module requiring it: one new `require` can take down every dependent
  controller. Near the limit, group tuning constants into frozen tables (`Tune`) keyed by constant name; never merge
  two unrelated locals into one.

## Systems

A system is a Service (server) or a Controller (client), registered with Ignis. **Services decide, Controllers
show.** A Service owns state and rules; a Controller owns input, camera, UI and presentation, asks a Service for
changes and never decides an outcome.

### Where new code goes

A module sits in the folder of what it **is** (Services, Controllers, Core, Utils), not the feature it serves. Then
take the first that fits:

1. **Part of a feature that already has a system:** add it there. Grep for whoever owns the data or the lifecycle (a
   global Service in `src/Global/Server/Services/` often does) before adding a peer.
2. **Tuning numbers:** constants in the owning module (`Tune`), or a frozen table in `Shared/Utils` if both sides read
   them. A number to change without a release goes in `MainConfig.json` behind an `EConfigKeys` key.
3. **Stateless helper:** a plain module beside its one user, or `Shared/Utils` once two systems need it.
4. **A new system**, only with all three: state others change only through its functions, its own lifetime
   (per-player setup and cleanup, timers, connections), and its own client requests.

A system whose functions are about two unrelated things, or whose tables other systems keep reaching into, is two
systems.

### Splitting a system across files

A system that grows a second concern gets a folder: `FooService/init.luau` is still one ModuleScript to Rojo, so no
`require` changes. Split by responsibility (lookup, validation and mutation, networking, presentation), not line count.

- `init.luau` is the only file Ignis sees: lifecycles, Blink listeners and state; it routes each request to a child.
- Children are plain modules: no lifecycles, connections or module-level state; they take what they need as
  arguments. They may require pure siblings and a shared `Types.luau`, never `init.luau`, never in a cycle.

**A kind module is the one exception** (`AbilityService/Kinds`, `AbilityController/Kinds`, `WeaponService/Spells`):
the code behind one value of a data field (`TAbility.Kind`, `TGun.Spell`), picked by `init.luau` from a table of them
and answering a contract in the folder's `Types.luau`. It owns its own state (what of its kind is out) and listens to
its own network events and the signals only it needs; `init.luau` still owns every Ignis lifecycle and the frame step,
and hands them on through the contract (`Step`, `Clear`, `PlayerLeft`). A kind never requires `init.luau` or another
kind; what kinds share goes in a leaf beside them (`AbilityController/Local`, `Cues`).

This is the rule for new splits. The 1000-line Controllers already in the tree (`EnemiesController`) are not a bug to
fix in passing.

### Dependencies

- Point one way. If B requires A, A never requires B, at the top or lazily. Shared **state** goes in a leaf module both
  require; a **trigger** becomes a signal on A that B subscribes to (reuse an existing one first; never a signal with a
  single subscriber).
- Per-player and per-character setup and cleanup go through the Ignis lifecycles (`OnPlayerConnected`,
  `OnPlayerDisconnected`, `OnCharacterAdded`, `OnDataLoaded`, ...), not hand-wired `Players` connections.

### Trusting the client

Blink checks the **types** a client sends, not the **claim**. Every server `.On` handler starts from the sender's own
character entity and guards, one line each, that the request is possible now: has a character, holds the weapon, is
not downed, is in range, owns the thing, can pay. A handler that checks nothing says why in a comment (a cosmetic
relay, like `PlayerSync.CameraSync`).

- Never take a player, a currency amount, a damage figure or a result from the client. Take the intent (`slot`,
  `abilityId`, `choice`) and work the rest out on the server.
- Check a document's cache for nil in every handler, and never hold one across a yield: the player may have left and
  the document closed meanwhile.

## Naming Conventions

- **Folders/Modules/Classes/Functions:** `PascalCase`. **Variables:** `camelCase`. **Constants:** `CONSTANT_CASE`.
- **Types:** `TPascalCase` (`TBulletState`). **Enums:** `EPascalCase` (`EGameState`).
- **Booleans:** prefix `is`, `has`, `can` or `should`. **Async:** suffix `Async`.
- **Acronyms** as words (`HttpService`, not `HTTPService`). **Units** in the name (`speedStuds`, `timeoutMs`, `yawDeg`).
- Name things for what they are, not how they are used: `Catalog`, not `ShopHelper`.
- No abbreviations beyond the universal ones (`id`, `ui`, `dt`, `vfx`, `hrp`).
- **Files:** components/classes `PascalCase.luau`; utils `kebab-case.luau` or `camelCase.luau`.

## Before Calling It Done

No automated tests: a change is checked by reasoning, the linters, the headless checks, and playing it.

- Be able to say why the change is correct and where it would break. Passing the linters is not that: Selene cannot
  tell a spring that settles from one that flies off.
- Work numbers out in code, not in the reply (tuning values, ratios, unit conversions). `lune run file.luau` runs
  plain Luau and `require("@lune/roblox")` gives it `Vector3`, so a formula can be pasted straight from the module.
  Measured, not assumed.
- Run the linters from Tooling, and `tools/lune/sim.luau` after touching rounds, navigation, enemies or the packer.
- Lune's `@lune/roblox` CFrame is not the engine's (`CFrame.lookAt` faced backwards there, 2026-11-11): check vector
  maths in lune, orientation maths in a playtest (`execute_luau` on the `Server` does plain maths).
- Compile a big file you added a local to (`tools/lune/compile.luau`): Selene does not see the 200-local limit.
- **Look at it offline with `ror`, `ree` and `rur-native` on your own, without being asked** (Tooling, "Seeing effects
  and UI offline"); the user has had to ask in session after session. Anything seen gets rendered before it is
  reported: an effect or model with `ror render` / `ror video` (read the frames), UI with `rur-native render`, client
  Luau that runs without a server (a bench, a per-frame loop, an effect module) with `ree run`, and a sound that voices
  a move on a ror video of that move with the sound laid on (Sounds.md, "A boss or giant creature"). When Studio cannot
  playtest: render, judge, fix, then hand over; never stop at "waiting for Studio". Keep renders the user is shown
  beside the sources, in the kit's `preview/` under `Assets/` (e.g. `Assets/effects/pistol/preview/`), not in a
  scratch folder.
- Check a lifecycle or an order of events by logging it on both sides: wrap each hook on the module table (callers
  look the field up at call time, so the wrapper runs) and read the sequence back.
- **Nothing sounds on load.** A cue tied to a change never fires on a value's first read (a screen built at startup,
  a `-math.huge` stamp that reads as finished), and a cosmetic replicated per player (`Worn`) sets its first word
  straight on, silently: the character is in before the profile. After adding either, run the load probe (Sounds.md,
  "Nothing sounds on load").
- A throwaway probe goes in `StarterPlayer.StarterPlayerScripts` and is deleted once its output has appeared (deleted
  straight after the playtest starts, it is gone before the playtest copies the place and never runs). **Say so if one
  was running when the user was watching.** A probe needing `Network` requires it by the `StarterPlayer` path the game
  uses, and a controller by the `PlayerScripts` path, or it gets a second copy. A probe requiring a client module
  waits for `PlayerScripts:WaitForChild("GlobalClient")` first: a module loaded early can fail to find
  `GlobalClient`, the failed load is cached, and the controllers requiring it fail too. Code run through the MCP's
  `execute_luau` gets its own copy of every module it requires, whatever the path: the game's own step never reaches
  it (lightningFx's strands drew and never aged, 2026-12-03), so such a probe drives that copy itself. Its `_G` is not
  the game's either. A server probe that must read or wrap the game's own modules (a profile, a service's function) is
  a `Script` parented into `ServerScriptService` of the running playtest with its `Source` set (it requires the same
  copies), triggered from `execute_luau` through a BindableEvent in `ServerStorage`, printing tagged lines; it lives
  only in the playtest. Instance reads and network fires work from `execute_luau` as they are.
- **Test a trick or a move through the path a player takes, not the console's shortcut**: `trick stomp`
  (`EquipmentTricksService.Force`) skips the landing's guards, and a probe on it passed while every real jump-stomp
  was thrown away (2026-12-04). In the lobby the tricks play only inside the range (`RangeCore.IsInside`), the
  console's too: stand the body at a booth first; the range's lane dummies all stand 27 studs or more from a booth.
  A piece put on through the client's `Equipment.Equip` can still be drawn as something else: what is drawn is the
  look slots' (`TEquipmentSave.Looks`), and other sessions' playtests save their own looks to the same Studio
  profile. Read them from the profile first and dress the slot through `Equipment.Dress` (2026-12-04: the Phylactery
  "worn" and nothing drawn, twice).
- Another Claude session may be using the same Studio (2026-11-27: a balance session's probe had stubbed
  `CharacterService.Kill` in the playtest this one was reading, and two runs did nothing with no error). A playtest
  that behaves as the code cannot: `ListAgents`, ask, and start a fresh one. Say so to the others before stubbing a
  service in a playtest, and never rewrite a whole file another session is in: edit your own lines only.
- **Studio is driven through its built-in MCP server** (`Roblox_Studio`: `studio-mcp` in `~/.local/bin` runs Studio's
  own `StudioMCP.exe` under system Wine; Tripwire is retired). Scripts use `tools/studio_mcp.py` (`Studio(place_id)`,
  `.luau(code, "Edit" | "Server" | "Client")`) and, for asset downloads and uploads, its Open Cloud calls with
  `ROBLOX_OPEN_CLOUD_KEY` from `.env`. Several Studios can be connected at once (this game's Lobby and Game, the old
  places), all possibly titled "Place1": `list_roblox_studios` names each with its `(placeId: N)`, and every call takes
  that Studio's `studio_id` (Places table). Never edit an old place. **An effects snippet**
  (`Assets/effects/*/*_effects.luau`, which builds templates under `ReplicatedStorage.Effects`) goes in through it,
  never pasted into the command bar by the user: `python3 tools/studio_mcp.py run game|lobby <snippet> ... --save`
  runs each in that place's Edit DataModel and saves the place.
- **Nothing per frame happens on the client at all** (no ability step, a class's look never drawn, no error each
  frame) = the client never ignited: one module of `script.Controllers` failed to load, `Ignis.LoadDescendants` threw
  and `Ignis.Ignite()` was never reached, so no controller's `OnStart` ran. Read the output's first lines for "already
  registered" (2026-12-05: a lobby screen required GlobalClient Utils by the `StarterPlayer` path, which pulled in
  GraphicsQualityController a second time). Client code requires a controller, or a Util that requires one, by the
  `PlayerScripts` path only.
- A pad that reaches the scripts but never moves or jumps the body = `StarterPlayer.CreateDefaultPlayerModule` left on
  in the saved place (Roblox injects its own PlayerModule beside ours; Rojo did not apply the project's false). Only a
  client probe can read it; the user turns it off and saves.
- Rojo can stop syncing without a word (it did twice on 2026-11-26), and each place has its own `rojo serve` (`pgrep -a
  rojo`: on 2026-11-29 only the lobby's ran, and the Game place's Studio was a day stale): before a playtest that checks
  a change, look for a line of it in Studio (`script_grep`), and push the files with
  `performance/optimization-2026-11-26/harness/studio_sync.py <repo files>` (compares with disk; edit mode only). Never
  create a new module by hand in Studio: Rojo adds its own copy once it syncs, and two modules of one name break Ignis
  ("already registered") and every controller requiring them. Never push files another session is editing.
- Playtests start and stop with `start_stop_play`; check `get_studio_state` after a start before trusting it (under
  Tripwire a start could answer `started` when Studio refused, "a previous one is still in progress"). A console
  command a probe runs in the first seconds can do nothing without an error (`boss` before the run is ready): do it
  from the server with `execute_luau` on the `Server` (Animations.md section 19, "Reading a clip back in a playtest").
  A stop can run past the tool's two minutes and answer "Request timeout" having stopped (2026-12-07): read
  `get_studio_state` before stopping again.
- Under Tripwire (not yet checked with the built-in server): no playtest started while Studio was minimized, and on a
  HIDDEN desktop (2026-11-29) playtests, server Luau and simulated input worked but pictures did not (`studio-shot` says
  "not on screen"). Ask the user to bring Studio up, and delete any probe you created meanwhile. The windows are titled
  "Kill All The Monsters - Roblox Studio" (the lobby) and "Game - Roblox Studio".
- **Input can be played into a playtest** (`user_keyboard_input`, `user_mouse_input`; found under Tripwire's
  equivalents, so recheck the list below): press and release by KeyCode name,
  pad keys included (`ButtonR2` is the trigger, `ButtonL2` the aim, `Four` the range's fourth gun), except the ones
  Roblox keeps for its menus: `ButtonA`, `ButtonB` and the d-pad answer "permanently bound to a CoreGUI core action"
  (`ButtonL1` / `ButtonR1` open the lobby's screens). A simulated mouse click is pressed and let go inside one frame,
  too short to fire a shot but enough for a button's `Activated`. A touch cannot be played: touch behaviour is judged
  on a phone. To hold a gun in the lobby: from
  the server, put the root at a booth (`RangeCore.BOOTHS[1]`, `CFrame.lookAlong(Vector3.new(48.5, 3, -20.5),
  Vector3.xAxis)`), wait two seconds for the range to hand the loadout over, then tap a slot key. Read the client
  with a probe that prints on change (Viewmodel.md section 9 has what it printed). **When simulated input does not
  arrive** (2026-11-29: no key, pad button or click reached the game all evening, with no error), have the probe do
  what the input does: `RangeController.Try(gunId, look)` takes a gun at the range,
  `WeaponController.IsTouchTriggerDown = true` holds the trigger, `GuiService.SelectedObject = <a card>` picks a
  card as the pad's selection does, and a button's request is sent through the network module required by its
  `StarterPlayer` path. Say that the press itself was not made. From `execute_luau` the controllers are a copy, so the
  request is what works: `Network.Client.Range.Try.Fire(gunId, 0)` (the `StarterPlayer` path) stood the body at a
  booth with that gun (2026-12-03). A `keyDown` with no `keyUp` in the same call holds a key across later calls (the
  trigger held while a probe reads).
- **A probe reads the world mid-frame**: a body's parts are moved in the simulation step (an arm posed at
  PreSimulation), bones and effects in PreRender, and a probe's `task.wait` resumes after both, so it pairs this
  frame's parts with last frame's bones, a pair never drawn (2026-12-03: it put a whip's lash 4.8 studs under a floor
  it never went through). Read what is drawn: a part's CFrame recorded at PreRender, composed with the bones'
  `CFrame * Transform` read at Heartbeat (Animations.md 27).
- **A probe that keeps a maximum counts what came before it.** One that tracked the hottest glow across a gun swap
  read 18 where the heat rule gave 12 (2026-11-29): count the cause too (shots, off `WeaponController.FiredAt`)
  and read the value at named moments, before trusting or doubting the game.
- An error thrown every frame fills the output the same way (a new effect's step, 2026-11-28): `get_console_output` has
  no cursor, so tag a probe's lines and keep only the new ones, and stop the playtest at the first such error instead of
  waiting out the scene. A probe wraps its read in `pcall` and stops at its first failure: one that read
  `SurfaceAppearance.ColorMap` ("lacking capability Plugin") threw 543 times in a few seconds (2026-11-29). The tagged
  lines are read back whole, filtered and counted, with `execute_luau` on the `Client`: `LogService:GetLogHistory()`
  (each entry's `message` and `messageType`: count the errors in the same call).
- What the Studio MCP creates or sets in a place (an Animation and its id, a model, effect templates) is saved by me,
  without asking (`save_place`: a new place version, never a publish), once the change is in; Studio refuses during a
  playtest (`Busy`), so stop the one I started first. Keep it re-creatable by a script (`place_build.py clips` for
  the executions' clips) and say which places were saved. The Studio connected at the end of a task may not be the one it started on: `list_roblox_studios`
  again before a last playtest.
- A probe prints on change, with a cap, never every frame: one line every 0.2 s filled a whole output read. A cap
  is spent by whatever prints first: one of 60 lines ran out on the hover's own beats as the keys it was there to
  watch arrived (2026-12-07); cap high and filter in the reader, or count only the events asked about. A server
  call made in the first seconds of a playtest can quietly do nothing (a boss that would not arrive): read its result
  and retry. `execute_luau` runs on Studio's main thread and freezes it until it yields: keep waits short and yield
  (`task.wait()`) in long work. `studio-shot` needs the Studio window on a visible desktop; when it is not, render the
  clip and the camera offline and say it was not seen. The MCP's `screen_capture` of a running playtest has drawn the
  UI over a black world (2026-12-03): judge the look offline then.
- **The test profile is shared too**: another session's playtest can leave its class picked (`SelectedClass` is saved
  as the playtest closes). Before measuring a class's look, read `EquipmentWearController.ClassOf` in the probe
  (2026-12-05: a Witch's legs measured as the Lich's glide); to switch it, a server Script in the playtest sets it
  through `DatabaseService.Update` and `ClassesService.SyncEquipped`, and the sessions are told.
- **Other sessions use the same Studio.** Before a playtest or a live probe, `get_studio_state`: a playtest already
  running is somebody else's run, so wait for it. A `_G` value gone or a small `time()` between two calls means the
  server was restarted under you: stop, do not install the probe again over their run. Tell the busy sessions on this
  repo (`ListAgents`, `SendMessage`) what you patch, wrap a function and call through instead of stubbing it (a
  stubbed `CharacterService.Kill` made another session's `execute` test do nothing, 2026-11-27), and stop the playtest
  you started.
- **A probe script that reads or kills bodies builds its jecs query each time** (or `:cached()`): an uncached query
  object is spent after its first loop, and a fight test's kill loop killed 6 bodies in 2,400 frames (2026-12-07).
- A server probe of the fight (2026-11-27): a hand of cards owed holds the match's time (`TimeCore.IsPaused`), and
  `EnemiesService.ClearAll` clears the open waves, so the rounds run on and deal more hands: `RoundService.Stop()`,
  `UpgradesService.ResetRun()`, then spawn. Log blows by wrapping `CharacterService.Damage` (health before and after:
  a blow the hurt window took reads 0). A blow dealt before the run begins leaves its window on the old clock
  (`TimeCore.Reset` starts it again at 0): test once `RoundService.Round` is 1 or more.
- Say what was actually verified: linted, run headless, rendered in ror / rur, played in Studio, or reasoned only.
  "Not playtested" is a fine answer; leaving it out is not.
