# CLAUDE.md

## Project Overview

**Kill All The Monsters** is a co-op Roblox wave-survival shooter. The loop follows Roblox's *Survive a Million
Monkeys* (counted waves, run cash spent on upgrades, a class picked in the lobby) with **many more enemy types**; the
number alive capped at 740, as Survive a Million Monkeys holds (below). Players queue on a pad in the **Lobby** place and are teleported
together into the **Game** place to survive escalating waves. Luau on `jecs` (ECS), `Ignis` (loader and lifecycles),
`Signal`, `Butler`, `Blink` (network codegen), `vide` for UI; packages via Wally.

The look is **not anime**: stud-style maps (LEGO-like bricks at real scale), a sleek modern UI, and **every model
pixelated** (its texture painted in sharp pixels, sampled `Pixelated` in the game; Models.md's header), at **one pixel
size: 8 a stud as the game draws it** for what stands in the world, the packs' 20 for what is held (Models.md 90). The
designer's UI spec is `UI Matt.rbxl`, inventoried in `UIMatt.md`. `Plan.md` is the status and what is still to do.
**`Architecture.md` has each system's detail** (weapons, classes, equipment and paint, bosses, the lobby's rooms, the
AFK world, Studio probes): read its section before changing that system. **"Scene N" is a scene of the tutorial's
cinematic**, numbered in `PlanTutorial.md`'s "The scenes, numbered" (its edges, its files; the number is shown in the
corner while it plays in Studio).

Three reference games in `../`, each still worth reading: **Anime Zombie Survival** (`../Anime Zombie Survival`, the
code this repo started from on 2026-11-20: lobby pads, match and rounds, run Gold, the camera, and above all **the
enemies**: a layered nav grid baked from the map, one flowfield per player); **Ballarc** (public name Last Wave,
`../Ballarc`, the most polished: source of the asset pipeline docs (`Animations.md`, `Models.md`, `VFX.md`, `Sounds.md`,
`Textures.md`, `UI.md`, `Maps.md`), TopbarPlus, live configs and the Meta network); **BeACastleLord**
(`../BeACastleLord`: enemy bodies and rigs, hit-flash, blocky player body).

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
- **Types:** `luau-lsp analyze` (binary `~/.local/share/nvim/mason/packages/luau-lsp/luau-lsp`, definitions
  `~/.local/share/nvim/luau-lsp/globalTypes.PluginSecurity.d.luau`, sourcemap from `rojo sourcemap
  game.project.json|lobby.project.json -o <scratch>`). The tree reports hundreds of errors: read only the lines you
  changed (`git diff -U0`). Noise: package types (`jecs.*`, `Ignis.*`, until `wally-package-types` runs), `for _ in x or
  {}`, a data file's "Expected this to be exactly 'TGun'", `DebuffsCore.IDS.X` / `NAMES` keys, `if c then true else
  nil`, a `local x = t.F; if not x then x = ... end` read as maybe-nil. **It catches what Selene cannot**: a `Tune.X`
  read with no `X` in `Tune` (a rewrite dropped `STREAK_LIFE` and trails got nil); a loop over a `Tune` table needs its
  type cast (`:: { [string]: number }`).
- **Network:** `blink/generate.sh` regenerates both networks into `src/Global/{Client,Server}/Network.luau`,
  `NetworkMeta.luau` and `src/Global/Types/NetworkTypes.luau` / `NetworkMetaTypes.luau`, strips `--!native` from the
  server files (it blows the native code budget) and prints each network's highest reliable event index.
- **Packages:** `wally install` (into `Packages/`, gitignored). **Build:** `rojo build game.project.json -o game.rbxl`
  (and `lobby`); the project files are JSONC (Rojo 7.6).
- **Studio without Rojo:** `tools/studio_push.py <project> <place> [roots]` builds a project's script trees in a place's
  Studio (never while Rojo is connected); `tools/studio_copy.py <from> <to> <path> <parent> ...` copies instances
  between two places' Studios. Places by name in `tools/studio_mcp.py`'s `PLACES`.
- **Configs:** `python3 tools/configs/upload.py [Key ...]` publishes `MainConfig.json` to the universe's Experience
  Configs (no test universe yet: add it first in `UNIVERSES`), with `ROBLOX_CONFIGS_API_KEY_PROD` (or
  `ROBLOX_CONFIGS_API_KEY`) from `.env` (`universe:read`, `universe:write`). A new key also needs an `EConfigKeys` entry
  and an observer. `--off` / `--on <Kind> "<Name>"`, `--live` and `--names` are the live switches.
- **Badges, passes and bundles:** `tools/badges/publish.py` and `tools/shop/create_bundles.py`, dry runs until `--create`,
  and `--create` only on the user's yes; `tools/shop/update_icons.py [--update]` sets the store pictures from
  `Assets/ui/store/make.py`'s icons; `tools/shop/create_run_products.py [--create --reprice]` the run's products priced
  in `RunProductsCore` (revives, doublings, HEAL ALL, NUKE). A bundle's new price:
  ShopCore first, then `--reprice <Bundle>`.
- **Headless checks** (`lune run <file> "$PWD"`): `tools/lune/compile.luau src` (the 200-local limit Selene cannot see);
  `tools/lune/sim.luau` (rounds, nav graph and flowfields on a synthetic map, 255 enemies through the real
  `enemiesUpdate`, the packer, the warnings' footprints; it loads the Shared Cores with no engine, so a Core that makes
  an engine object at load, `RaycastParams.new()`, breaks it: make it on first use); `tools/lune/ragdoll.luau`,
  `coins.luau`; `tools/lune/guns.luau` after changing a ladder gun (no paid gun may fall under its tier's free one into
  a boss), `one_gun.luau "<Gun>" [Field=a/b ...]` to tune one in seconds, `early.luau` (a last-tier gun runs over waves 1 to 3: a
  pad sells one on wave 1); `economy.luau` after changing anything that pays or costs Gems (Balance.md section 18); `relics.luau` after changing a
  relic (19); `aim.luau "<Gun>"` after changing how a shot
  is aimed; `siege.luau` after changing the Crystal Siege's rush, health or layout (Balance.md section 9);
  `levels.luau` after changing what a weapon's or ability's level costs (Gems, and shards for the last two) or who takes it;
  `blackmarket.luau` after changing a weapon's price, rarity or gate, a shard drop or `BlackMarketCore` (Balance.md
  section 16); `lair.luau` after changing when the market's queen plays what (`BlackMarketController/Lair`); `run.luau [players] [last wave]` after changing `RoundCore`, enemy or boss health, a starter gun or
  `GunsCore.LADDER_PRICES`, the boss's way, the pod's or the events' timing (`PACE`, `SKIP=1` set how fast the player
  is: bosses, pods and events come by time too), and with `TIME=0 ... none <Class> <level> <pro|normal|noob>` after
  changing an ability (Balance.md section 15); `purchases.luau` after changing a product's handler, a gift's path or how the profile is saved (crashes and
  outages on the real services); `analytics.luau` after changing a funnel or a write that moves Gems or shards;
  `switches.luau` after adding anything that gives something out; `trials.luau` after changing a free trial (`TrialsCore`, `freeTrials`); `unlocks.luau` after changing what opens a difficulty or how a wave is cleared; `bundles.luau` after changing a class bundle's contents
  or words; `achievements.luau` after changing an achievement or what it counts; `megadrill.luau` after changing the drill mission. `Balance.md` is the method and the numbers to keep, section 9 the order of a rebalance. After changing
  the crowd's contact, steering or tactics: `swarm.luau` (spacing, readability and surround: run `stand`, `side`,
  `run`, `heavy` and `errand`, a crowd from one side above all; `FLOW=1 KILL=4` with `stand`, `side`, `run` and
  `kite`, against `FLOW=0`, over three `SEED`s, for the bodies taken under; `DIRECTOR=1` against `HEALTH=1` with
  `kite mix`, `KITE_SPEED=16`, `MEASURE=120`, for the pacing), `passby.luau` (blows on a player running
  past, by difficulty and speed) and `warnings.luau` (warned attacks on a moving player).
- **The benchmark of everything** (`performance/bench/README.md`): `python3 tools/bench/bench.py studio game|lobby <label>
  [--only=word,word] [--fast]` runs every screen, gun, ability, look, trick, enemy, boss move, event, mission and place
  one after another in a playtest, with the MicroProfiler read for each; the console's `bench` runs the same on a
  phone, read by `bench.py phone <label>`; `report`, `case` and `compare` read a run. Its cases come from `DataCore`, the
  console's words and every `GamepadController.Screen`'s `Bench` field, so **a new screen gives its `Bench` (how it is
  opened, what else is pressed on it)** and everything else joins by itself. Studio's window must be on show. A change
  that could cost frames is run through its cases before and after.
- **Performance benches:** `performance/optimization-2026-11-26/harness/` runs the game's modules in ree (`mounts.sh`
  server code, `runfx.sh` client utils, `Context.StandIn` for a before / after, priced by `Context.WorkSeconds()`). ree
  runs no GC: judge allocation-bound work by `--profile alloc`. The `studio_*_bench.py` ones were written for the
  retired Tripwire daemon: port them to `tools/studio_mcp.py` first. **What a write costs the renderer** (a FastCluster
  rebuild) is counted with `performance/scripts/fastcluster-probe.luau` (its header lists the traps); `performance/17`.
- **On the phone** (the user's Android over USB, any Roblox game, ours or another of the genre): `tools/phone/bench.py
  <s> <label>` (real frame times, clocks, temperatures, threads), `mp.py <label> [frames]` (the MicroProfiler dump
  over USB in seconds), `mpread.py <dump> [--under=TIMER] [--parents=TIMER]` (any dump summed per timer, through
  LibMP), `restart.py` (every server onto the latest publish). With the settings' MEGA DEBUG on (staff only), the client prints
  `[perf]` counts to `adb logcat`. `performance/phone/README.md` opens with where the work stands and what is next,
  then the setup and the traps: a frame rounds up to the next refresh, Studio at 240 fps understates per-event work.
- **Maps:** built in Studio, saved with the Game place under `ServerStorage.Maps` (a Model per `MapsCore.LIST` name),
  never mapped in Rojo; optional `Blockers` (invisible walls: never floor) and `Backdrop` (scenery moved out before the
  bake); no spawn parts. `Maps.md`; the rule that matters most: **no player may stand where enemies cannot follow**.
  **A new arena map, or a change to one, follows Maps.md section 18**: dressed in code (`tools/maps/dress/<Map>.luau`),
  `python3 tools/maps/check.py <sent.rbxl> <Map> <out>` passed and its pictures looked at before the user sees it, then
  `import.py` and `live.py` (walked, never teleported). The map stays calm: routes first, no prop nobody asked for.
- **The lobby's world:** `Workspace.Lobby.Map`, built in Studio and saved with the Lobby place; `tools/lobby/` reads,
  renders and rebuilds it offline (`preview.py dump` / `render`, the range's, the leaderboards room's and the show
  rooms' generators). Read `Maps.md` section 9 before changing anything there, and after any change run the audit
  on the Lobby and the AFK place (`tools/lobby/audit.py lobby|afk`, Maps.md 16: slits onto the planet, glows past
  their plates, lines short of their corners, arrows off their floors; the user finds the rest by eye).
- **The old places, offline:** `research/OldGame` and `research/OldLobby` (gitignored) dump the user's saved copies
  (`GameOld.rbxl`, `LobbyOld.rbxl` in Vinegar's `Documents/KillAllTheMonsters`: every script as a file, `_tree.txt`,
  `_assets.txt`): grep them instead of reading scripts through the Studio MCP; regenerate with
  `tools/oldplaces/dump.luau`. `research/Review-*.md` review what to port.
- **Sounds:** any new one is made as Sounds.md 8, "How a new sound is made here": read the move, measure, score what is
  seen, two or three named versions on the review page, ship what was reviewed. An enemy's are `Sounds.Enemies.<Type>`
  (`TEnemy.Sounds`, `TEnemyAttack.Sound` for an attack of its own), its blow's landing `TEnemyAttack.BlowSound`.
- **Assets:** the source of every sound, image, animation, effect and model lives under `Assets/` (its own disk, outside
  the repo's git; `Assets/README.md`), uploaded by group 34796361. **Upload without asking** when the work needs the
  asset; ask first only for what costs Robux (a video: 2,000 Robux). An upload is permanent, so a take still being
  reviewed is judged from its offline renders.
- **Seeing effects and UI offline:** `ror` (model or effect to PNGs and MP4), `ree` (Luau against an emulated engine)
  and `rur-native` (Roblox UI), in `~/.local/bin`, docs in `~/.local/share/roblox-tools/`; workflow VFX.md section 25.
  - Point `ROR_ROBLOX_CONTENT` (ror, ree) **and** `RUR_ROBLOX_CONTENT` (rur) at Vinegar's Studio `content` folder, or
    built-in fonts and textures (and a rur ViewportFrame) silently draw nothing. Group-owned images 403: swap ids for
    local PNGs or set `ROBLOX_ASSET_DELIVERY_API_KEY`. Never hand them a `.ROBLOSECURITY` cookie or
    `ROR_STUDIO_COOKIE=1`.
  - ror does not draw `ResampleMode = Pixelated` (judge pixel art in Blender and Studio); it draws a MeshPart at `Size /
    InitialSize` of its bounds (set both in lune); it draws a SurfaceAppearance's maps from `file://` paths and its
    `Color`: film a model whose glow or tint matters with them (`Assets/effects/boulder/local_rock.luau`), never a bare
    `TextureID` copy. A round not yet uploaded is drawn from its `.obj` files (`Assets/effects/tyrant/obj_mesh.py`). A
    kit's burst templates are `Enabled = false`; a film's `print`s are in its `record/events.json`.
  - **A film's BEFORE is frozen the day the new one goes in** (`git show HEAD:<file>`, kept beside the film): taken from `src`
    it is the new code, and looks right (VFX.md 25).
  - **A body that travels is filmed with the camera carried with it** (`--camera-track` keys from a first film:
    `Assets/effects/gargoyle/preview_flight.sh follow`). **A drawn reach is filmed from straight above with the dealt
    reach drawn on, counting lit pixels along the axes** (VFX.md 62: a template's own numbers were off by a third).
- **Models** (each kind's section is the method: read it first). Enemy rigs: `tools/rig/`, Models.md 7-8; **a
  horde enemy is R6's parts at R6's size, square-edged with the round head as eight flats of four pixels and soft normals (the lean pass, Models.md 120), sculpted where its design has a
  thing (a brow and jaws on the head, cloth proud of the flesh, a hole with what is in it), the paint restrained, no
  spikes or claws** (Models.md 92, whose method comes first, and Textures.md 4, "An R6 horde enemy": never
  a body of its own, never bare boxes or a face of paint alone, never limbs thinned to fit under cloth; up to 1,000
  triangles). A new one starts from `Assets/models/Enemies/Zombie/zombie.py`, whose head, jaw, torso, arms and legs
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
  (Models.md 20-21; **few plain boxes**, a taper a mesh, never steps of boxes; grips placed by running the hold code on
  a stand-in first, Models.md 23; **`check_winding.py` passes before an upload**: Roblox draws one side of a face, the
  previews both); hand-painted guns on `GunSources/painted/gunkit.py` (Models.md 19). Equipment
  (`Assets/models/Equipment/`, 0.125 studs a pixel; Models.md 22, 36, 37, 41, 62, 73): **the head is round**
  (`bbfile.HEAD_PROFILE`), a piece goes round a body part, never through it, no flicker, a boss's miniature is measured
  from its mesh, the fit prints a count for each rule (read them first); **never write a property into a model file by
  hand** (`ResampleMode` left every MeshPart a blank box: count blank MeshParts in a playtest after any change); import
  `make_rex.py`, never run it for its kit. Generated creatures and placed models (Models.md 42, 57, 68, 72, 77):
  **pieces are connected**, **variety is poses of the one mesh**, **a loose budget still asks for the most optimized
  model**, **a fitting (hinge, lug, pin) is modelled as what it is, never a plain box**, and **a face open to the air
  is never left out** (the user turns the model over in Blockbench: only what is wholly inside another part goes).
  **A painted model's pixel is measured, never taken from its docstring** (`tools/pixel_density.py`, with the scale
  the game draws it at: a `ScaleTo`, a `CollisionSize` it is grown to): 8 a stud in the game, never finer because the
  model is big (Models.md 90).
  **An R6 enemy's clips** (a horde type's Idle, Walk, blows, Spawn): Animations.md 55's "Before authoring" list first,
  then its legs from section 56's table (`Assets/animations/R6Reference/legs.py`): **a walk's leg hangs ahead of and
  behind the hip, straight, never aimed from its foot at its hip**; curves pass through their keys, no two parts of a
  body on one number, no rule that switches in a frame. The kit is `Assets/models/Enemies/Mummy/anim_kit.py`.
  **A creature's blow**: look the real move up first (Animations.md 35, "Before authoring a creature's blow"). A
  reference animation the user sends is rendered from every side and above first (`tools/reference/render_motion.py`,
  Animations.md 46).
- **References:** `python3 tools/clipshake.py <clip> <start s> <seconds> [crop]` prints a reference clip's camera
  shake (measure it before tuning ours); `python3 -I tools/unity/psdump.py <Assets> <prefab or folder>` prints a Unity
  game's particle systems (`../Guns N Goblins`); ideas taken from one are filmed before and after first (VFX.md 50).

## Architecture

Each system's detail is in `Architecture.md` under the same heading.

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
**A player connected is not a player watching**: a pre-roll ad may cover the join while the client runs behind it, so
anything that starts for them (a run, a late joiner's body, a timer, a scene) waits on `GlobalShared.Utils.playerPresence`
on the server, and on `LoadingGate.OnLifted` on the client (UI.md, The loading screen).

`CharacterEvents` fires the character hooks only after waiting for the Humanoid, HumanoidRootPart, the Humanoid's
Animator and the Head, and stores the first three on the entity (`Components.Humanoid`, `.HumanoidRootPart`,
`.Animator`); `TCharacter` types all four. Never `WaitForChild` or `FindFirstChild` them again:

- In a character hook, index what it hands you: `character.Humanoid.Animator`, `character.HumanoidRootPart`.
- Needed later on the client: keep it from `OnSelfCharacterAdded` in a module local, clear it in
  `OnSelfCharacterRemoving` (`CameraController`'s `selfRoot`); don't search `LocalPlayer.Character`.
- Anywhere else (a server poll, a check by player): read them off the character entity
  (`getCharacterEntityFromPlayer`, then `World:get`). No entity = not finished loading: treat it as absent. Health is
  `Components.CurrentHealth`, never `Humanoid.Health`.

### Persistence

`DatabaseService`: one session-locked DocumentService document per player (`TProfile`), with the open / steal / kick
flow. The cache is deep-frozen: write through `DatabaseService.Update(player, mutate)`. **Nothing saves on a grant**:
DocumentService writes the cache on its own autosave (150 s) and when the document closes (the player leaving, the
server shutting down). **The one exception is what was paid for with Robux**: `DatabaseService.SaveAsync` (a receipt, a
gift's pick, a gift sent or taken; one at a time a player, 6 s apart, shared by whoever asks meanwhile). Never call it for
anything else. `PurchasesService` is the one `ProcessReceipt`: a product's grant and its receipt id are one write to the
cache, so the player has it at once and a retried receipt is never granted twice, and Roblox is told only once that write
is in the DataStore. **Roblox never refunds a receipt we decline**: a handler returns false only for what a later try can
grant. **A write that moves Gems or shards names its source** (`AnalyticsEventsService.SetSource(profile,
EEconomySources.X, item?)` inside the `Update`), as `EconomyService.AddGold` and `TrySpendGold` take one: without it the
dashboard says `Unknown`. `ProfileSyncService` mirrors the HUD's part
of the profile (`Profile.Sync`, Meta network) to `ProfileController`. Run Gold and abilities are never saved. **A
damaged save is repaired, never refused** (a backup kept in it, the player told, an error logged; `savebackup` puts it
back), and a key added to `DEFAULT` is filled in as a save loads; **once the game is live, a key that changes meaning or
shape needs a migration**, wrapped in `guarded`, and a new optional key a line in `OPTIONAL_TYPES`. The store is `KillAllTheMonsters_Live` / `_Studio`
(`getStoreName`). **A key of one player's data is `userKey.Of(userId)`** (`User_<id>`, its write
returning the id as UpdateAsync's second value) with a line in `tools/rtbf/templates.py`, so a deletion request needs no
hand work. The old places save in this universe through ProfileStore under `"Profiles"`: a different store this
game never opens (carrying old saves over would be a deliberate migration).

### Live configs

`ConfigsCore.Observe(EConfigKeys.X, callback)` on both sides: ConfigService is server-only, so the server reads it and
`ConfigsService` sends the values to clients (Meta network). `MainConfig.json` is the source of every key's value. The
callback gets nil when the key is not set, so every observer keeps its own default (see `EnemiesService`'s
`Enemies.MaxAlive`, which can only lower the cap).

**Turning something off live** is the `Disabled` key (Architecture.md, "Turning something off live";
`tools/configs/upload.py --off <Kind> "<Name>"`). **Whatever sells, deals, drops, spawns or takes an id from a client asks
`SwitchesCore.IsOn` beside `Enabled`**, a screen through `UI/Switched`; what a player already carries asks `IsHeldOn`.
Never filter `DataCore.All` (the titles count it) or a save's own reading with it. A receipt is always granted.

**`Analytics.md` is every event and the question it answers**: ask before adding one; names, never ids; three fields at
most. A console command silences the analytics of the whole squad's run (`imacheater` lifts it).

### The run (Game place)

```
Lobby pad -> token in MemoryStore -> TeleportToPrivateServer (Game place)
  -> MatchService: read token, place its map (arenaMap), wait for the party / profile / characters / ArenaCore.Bake,
     BeginRun kits
  -> RoundService: Preparing (countdown, no votes) -> Fighting (metered spawns; the boss as its way fills, from kills
     and time, in whatever wave is on; SKIP WAVE vote or auto-skip -> the next countdown, the skipped wave still open)
     -> each wave pays once, when it and every wave before it are cleared
  -> EnemyMovementService (10 Hz) -> enemiesUpdate (targets by NavService path cost) -> EnemyPacker -> AOI-culled stream
  -> EnemyAttacksService: telegraphs + resolution of Explode / Slam / Shockwave
  -> WeaponService (guns), DefenseService (abilities' wards), EconomyService (Gold, Gems)
  -> everybody down -> MatchEnded -> lobby (Studio: restart)
```

Who owns what (Architecture.md, The run, has each one's detail):

- **PodService** + **PodCore** (the drop pods: everybody comes down in a pod of their own as a run starts, and at
  the rest after a boss a pod falls by each player; **sitting in it is extracting, leaving it is the run going on**,
  never a button: `RestService` asks, `PodController` draws; PlanTutorial.md 4b). Every body in a pod is a copy
  playing a `podClips` clip with its root held in the seat (`PodController/Riders`); the pod is `dropPodRig`
  (global, the lobby's too) moved by `dropPodShow`.
- **MatchService** (arrival, setup, the wipe, revives), **RoundService** + **RoundCore** (waves, the boss, rewards paid
  once per clear, kill Gold), **BossService** (executions: a player killed while a boss is up is finished in a scene
  every client plays; PlanBosses.md). A scene camera sees past what stands in it (`Client/Utils/clearView`, which
  writes `LocalTransparencyModifier`, never `Transparency`); a new scene camera steps a view of its own.
- **PauseService**: the host's Roblox menu holds the match (`TimeCore.IsMenuPaused`, apart from the console's pause);
  `PauseController` greys the world and shows PAUSED. Anybody else's menu holds nothing.
- **UpgradesService**: two hands of three cards owed every 5 waves' kills or 2 minutes of waves, whichever first, brought
  by the upgrade pod (`UpgradesCore.WAVES_PER_POD`, `POD_EVERY_SECONDS`, `HANDS_PER_POD`) and picked at its faces with a held prompt; **the game never stops for a pick** (no
  pause, no held countdown, no untouchable picker). `Client/Utils/upgradePodShow` draws the pod (VFX.md 88).
- **EventsService**: the run's events (PlanEvents.md), one at a time: the treasure bodies (`TEnemy.Treasure`, the Gold
  and Gem Zombies: they flee through `TTick.Flees`, spill their loot as hurt, split a jackpot by damage or dig out) and
  the Cursed Totem (`EventsService/Kinds/Totem`: falls into a crater and raises stronger monsters; breaking it pays a
  prize split by damage, by the event, never by its kill), the treasure hunt (`EventsService/Kinds/Hunt`: dirt mounds
  scattered over the map, dug only from near, `TEnemy.HitReach`, a Wooden Chest under one a player), the meteor
  shower (`EventsService/Kinds/Meteor`: warned meteors, a few leaving a crystal mined from near for Gold and Gems before
  its fuse bursts it), the Gem Drill (`EventsService/Kinds/Drill`: a ward the crowd is drawn to bite, paying every
  player at each vein it digs to) and the Hot Potato (`EventsService/Kinds/Potato`: a bomb over a head, passed by
  walking into a teammate, killing its holder, never the last one up, and the monsters round them); each one a kind (`EventsService/Kinds`, drawn by `EventsController/Kinds`) and on the
  boss's bar in its place (the hunt and the shower each on a panel of its own kept up the whole event,
  `HudController/HuntPanel`, `MeteorPanel` and `DrillPanel`, all built by `EventPanel`), so **an event never runs with a boss** (none starts in
  a boss's wave, and a boss whose way fills while one runs waits for it to end, its prize or failure's show included: `Settles`, `RoundService.HoldBossArrival`) **nor with the upgrade pod** (one thing at a time: none starts with one out or due, a pod waits for one, and
  neither comes for 12 s after the other ends). The Crusher (`EventsService/Kinds/Crusher`) is shot through a prop body whose only aim piece is high on it
  (`TEnemy.AimPieces`), immune until armed. **HudController's main chunk is at Luau's 200-local limit**: it reaches
  every event panel through `HudController/EventPanels`; a new panel goes there and keeps its sync in its own module. **A `Tags.Cursed` body pays nothing**: `EnemiesService` leaves it out of
  `OnEnemyDied`, `OnEnemyKilled` and a volley's kill count, as it does a kill taken (`EnemiesService.AddKillTaker`: the
  Crystal Siege takes every kill while it stands and pays it at its end), so a new kill reward hangs on those or checks
  the tag.
- **CharacterService**: ECS health (the Humanoid only mirrors it), the hurt window, regeneration, no auto-respawn,
  avatars (`GlobalServer.Utils.loadCharacter`: R6, the player's own avatar whole, packages and head, **which is their
  face**; never set `Head` to 0 for everybody or strip the rest of the description: a client draws a part as R6's own
  only while a worn piece sits on it, `equipmentPieces.CoverAvatar`). `OnCharacterDied` fires before the downing health
  is sent; what must run after every listener is deferred.
- **EnemiesService** (spawn, damage, kill, batched per volley, events only to AOI subscribers), **AOIService** (a client
  only holds enemies it has been shown), **EnemyAttacksService** + **TelegraphCore** (**the ground warning is the
  hitbox**, flooded over the nav grid on both sides, so `TelegraphController` draws exactly what hits).
- **WeaponService** + **GunsCore**: the client sends only its aim point and whether the aim is held; the server shoots
  from the head with its own seed. **A shot is a line from the head, not the camera's** (`GunsCore.LineUp`). A gun that
  fires no bullet names its spell (`TGun.Spell`, `WeaponService/Spells`); every other gun is data alone. **A gun's
  effects are worked out from its data** (`gunFx.KitFor`, VFX.md 46: colour is how it fires, size its bullet's
  damage): never pick a look for one. **A shot that bursts where it lands goes where its burst does most**
  (`AreaAimCore`); a heal never moves off a teammate the crosshair is on. A player's area blow is dealt a little past
  what is drawn, never short (VFX.md 30). **A melee weapon's first person shows what third person does**, keyed on the
  swing's own clock (Viewmodel.md 20); when first person "looks strange", compare it with third person move by move.
- **RelicsService** + **RelicsCore**: the run's relics (PlanRelics.md), copies stacking; their `Stats` reach every
  reader through the one passive sum (`Utils/relicsHeld`, the client's `wornEquipment.SetRelics`), their `Kind`s act
  through hooks called for holders only (`RelicsService.Hit` from weapons and abilities, never a relic's own blow).
- **MissionsService**: what the run is for (PlanMissions.md), a kind a mission, its stages coming on later waves. **It is
  apart from the events** (the user's, 2026-12-16): events, the upgrade pod and bosses come on top of a stage as in any
  run, so whatever is set down on the map holds its floor (`mapRoom.Hold`; `IsClear` asks it) and a stage eases off under
  a boss and through a rest. **The pods and the stall come after every boss, done or not** (the user's, 2026-12-20): a
  pod taken home before it is done leaves the mission's prize behind, and the pod's EXTRACT tip says so first
  (`MissionsService.IsUndone`). A stage never ends but by being done. **Its progress comes from kills, and what is not killing brings monsters of its own that keep coming**: one
  monster kept alive must never make a mission safe.
- **ChestsService** + **ChestsCore**: the chests that are no event's (PlanEvents.md section 12): one for sale turns up
  on the map every so often under a stream of light (`Client/Utils/chestBeam`), each player's price their own; a boss
  leaves each player a chest by their share of its damage. **A chest's rarity is never written on a screen**: its
  model, light and sounds tell it. **Every chest's opening throws the crowd at once and stands a ward**
  (`ChestsService.Ward`, an event's chest too): an open dome no monster enters and no blow crosses inward, while the
  opener's shots go out; never a sealed dome round a chest.
- **WeaponPadService** + **WeaponPadCore**: one pad a player, at the nearest of the map's points to them, selling a
  last-tier weapon for the run alone, at its top level, **always dearer and measured stronger than theirs at the level they have it**
  (`WeaponPadCore.POWER`: copy `guns.luau`'s two scores into it after changing a last-tier gun or the waves' health;
  `tools/lune/pads.luau` fails on an old one).
- **StallService** + **StallCore**: the trader robot's stall at every rest (PlanMonetization.md section 8), where the map
  places it (its `Stall` folder, pivots only) or on open floor by the squad: relics, upgrade cards and one-use abilities
  for run Gold, every player buying their own copies; the dice, the shredder and the Mythic Chest (Robux, a paid random
  item). Its one-use abilities go to the hotbar, a slot an ability after the gun's (copies stack in it), ten slots in
  all (`AbilityService.GiveCharge`, `CHARGED_SLOT`).
  GOOBER and the chest play their uploaded clips on the stall's clock (`StallController/Rig`, `Clips` written by
  `Assets/models/TraderRobot/anim/game_clips.py`), and **the chest's goods are timed on both sides from
  `StallCore.Chest`**: change those numbers with its clips.
- **AbilityService** + **AbilitiesCore**: classes; cooldowns, the ultimate's meter (kills, never time) and every effect
  are the server's. **DefenseService**: the wards abilities stand (statues, pods), bitten as barricades (no placed
  defenses of their own since 2026-12-09).
- **EquipmentService** + **EquipmentCore** (global): pieces kept for good, sets, and **looks drawn apart from what
  counts** (look slots, cosmetics, a class's parts and movement as cosmetics, paint, outfits; PlanCosmetics.md).
  **EquipmentDropsService** rolls a boss's pieces.

**Abilities** (Architecture.md, AbilityService, has each class):

- **What a cast does is its kind's**: a `TAbilityKind` module in `AbilityService/Kinds` and one in
  `AbilityController/Kinds` (contracts in each folder's `Types.luau`), a line in both `KINDS` tables and its family in
  `GlobalClient/Utils/warmAssets`, **with every model its effects clone** (one left out draws nothing on its first
  cast: the Decoy flew invisible). One that only changes numbers is a data file.
- **Every ability aims at what is under the crosshair** (`Local.AimPoint`, the guns' rule), a charge's steering too:
  the point where the crosshair's ray meets the arena, or the point on the body the crosshair is on
  (`WeaponController.AimOnBody`), never the first body along the head's line.
- **An ability always does something when pressed**, and **a thing that hunts is seen to travel**, steered while it
  moves, never turned standing.
- **A move that carries the body or grows toward its blow holds the lens wider through it and closes it on the blow**
  (`fovPunch.Hold(key, degrees, seconds)`, let go with 0), never a punch that widens on the landing.
- **An ultimate makes weapons stronger only by adding to its caster's passives** (`TEmpower.Passives`, summed by the
  match's `Utils/passives` and the range, shaped by `wornEquipment.SetBoosts`): never a number of its own on a weapon.
- **The body faces where a kind runs it, never the aim** (`AbilityController/Steer`, `Steer.Face`;
  `BodyPoseController.Ahead`).
- **Heals reach players only through the field** (`TField.Standing`, `HealthOf`, `Heal`), never a downed one;
  **structures are healed through `AbilityService/Structures`** (`Statues.Heal`, which keeps their drawn wear,
  `Pods.Heal`), never by a kind reaching into DefenseService.
- **A player ability's reach is drawn on the floor only where its player cannot tell where it will land**, through
  `Client/Utils/floorWarning` (`floorWarning.NewFlat`, in its class's colour). **A blow's ring and marks are the house
  look's squares** (a `Ring` and `Print` template, never a ring or line of solid Beam: VFX.md 66), but the Double Axe's
  solid Beams stay (VFX.md 68): **never restyle a piece nobody complained about**.
- **The server never scales a body that is moving** (`GlobalServer/Utils/bodySize` is for a body as it loads or changes
  class): `Model:ScaleTo` there pulls the client's body back to the server's stale copy.
- **A body can be bigger than an avatar** (`TClass.BodySize`): what a client hangs on a body or poses it with reads the
  root's size (`Size.Y / 2`) through `GlobalClient/Utils/bodyFit` (Animations.md 34).
- **A clip that keys some bones only goes up as a KeyframeSequence cut to them** (`GiantPod/anim/vine_only.luau`):
  Roblox's FBX importer gives every bone a pose at weight 1, which holds the rest.

**Equipment and looks** (Architecture.md, EquipmentService): a new worn piece says its `Material` (how it sounds going
on); **a new worn piece or cosmetic is made paintable from its generator on** (Models.md section 63, then `Assets/models/Equipment/paint_map.py` after every upload of its texture);
**a trick's effects follow its piece's painted glow** (a boss's own are never painted); **no two auras may differ only
in colour** (VFX.md 77); **a piece that floats off the body rides the root, never the Torso**, on eased springs, never
clamped.

### Enemies and navigation

This is the part that makes the game: keep its rules when the enemies change. Architecture.md has the numbers.

- **The cap is 740 alive** (`EnemiesCore.MAX_ALIVE`, the user's, 2026-12-20) **and the engine draws at most 255
  Highlights**, every parented one counted (a corpse's, a parked rig's, a disabled one): so only the bodies nearest the
  camera wear a rig with its hit-flash Highlight bound in, the rest a plain rig of their type, and a body crossing the
  line takes the other kind of rig by its Root alone (`EnemiesController`'s `Swap`, never a Highlight re-aimed or
  added: performance/crowd-740-2026-12-18). A far body shows no flash, glow or outline until it comes near.
  **Nothing else may use a Highlight.** Reserves are unparented clones (their Highlights take no slot). **The skip
  waits for a wave to finish spawning**, and a boss's wave goes on pouring in through its fight (`RoundService`).
- **An enemy's model has no emissive map** (the user's, 2026-12-13: a write to `EmissiveStrength` or `EmissiveTint`
  on a skinned mesh in a crowd rebuilds its whole cluster, performance/17, so a glow there can never move, and a
  map nothing may write is an image a variant for nothing). What is "alight" on an enemy (eyes, a stone, a crystal)
  is its bright tones in the colour map; a hit is its Highlight. A generator writes no `_emissive.png` for one.
- **A rig done with its body is parked and reused, never destroyed while it can be** (`EnemiesController`'s
  `retireRig`): destroying or parenting a rig rebuilds its FastCluster. **Never write an enemy mesh's
  `Transparency` or `Size`** in the scene (every write rebuilds it): a look changes through its Highlight.
- **Skinned meshes anchored near each other are one FastCluster**, whatever their bones draw: every rig is anchored at
  a home 1024 studs from the others, 16 a home (`homeRig`), and **every `Root.Transform` written adds the rig's
  `rootShifts` entry, every one read takes it off**. All 255 at the origin rebuilt together, 8-9 ms a change
  (performance/ingame-2026-12-12).
- **The rig** is an R6 shape as ONE skinned MeshPart (Models.md section 7), Root.Transform carrying the world CFrame.
  **Every body is drawn up to the cap at once, so every triangle is paid that many times**; enemies cast no shadow.
  Clips are a shared set, rotations only so they play at any size; each attack clip lands its blow at
  `EnemiesCore.ATTACK_CLIP_IMPACT` and is sped to the attack's Delay.
- **Clip switches are blended, never crossfaded or left to run out** (`GlobalClient.Utils.inertialBlend`, Animations.md
  17): a one-shot that runs out drops its pose in one frame. A hand-over the camera holds on is authored into the clip.
- **A kill ragdolls** on the client, its corpse keeping its own Highlight. **Nothing may raycast or overlap-query an
  enemy**: ask `EnemiesCore.EnemiesSpatialHash`.
- **A boss is a giant under fire** (VFX.md 41), **never spins on idle feet** (Animations.md 16), and **every boss
  warning is a dodge for a player who looks and a hit for one who doesn't**, measured, not felt (PlanBosses.md).
- **ArenaCore** bakes `Workspace.Arena` into a LAYERED nav grid once per match; **NavService** floods one flowfield per
  living character plus one for all barricades, "nearest" being path cost.
- **The crowd stays spaced and surrounds** (the user's, 2026-12-14; Architecture.md, "The crowd's spacing" and on):
  only the QUEUE behind the ring round a target keeps `CROWD_GAP` and waits (a stream through a gap pushes as ever),
  a body stuck behind the queue goes round it, and the crowd walks each field's `CrowdDist` (the floor the crowd
  stands stalled on costs more), while bosses, unstoppable and errand bodies and every other reader keep `Dist`. **Every
  prediction of a player is in seconds of their smoothed run along its arc, never studs** (`CharacterRuns`,
  `CharacterTurns`); how clever the crowd is comes from the run's difficulty (`Utils/crowdTactics`, console `tactics`).
  **A body stuck out of the fight goes under and comes up again, the same body** (the user's, 2026-12-14;
  `Utils/crowdFlow`, RoundService): far behind the crowd, no nearer for 4 s, on a side much fuller than another; its
  health and all kept, never a kill or a spawn. A type that climbs out of the floor goes back under with its set's
  `Burrow` clip (`TEnemy.BurrowSeconds`) or a plain sink past the animated radius. **The run is paced a player at a
  time, by how they play, never by what they spend** (`Utils/director`; difficulty or deaths tied to spending deceive
  the player: PlanMonetization.md section 1): build-up, peak and rest change what comes at a player and how cleverly
  the crowd round them hunts, never a body's numbers, and its mercy only thickens the last of the health bar. Offers
  may follow spending (PlanMonetization.md).
- `Enemies.Positions` is an `EnemyPacker` buffer of absolute records or deltas from the last position sent, kept per id
  on both ends: **anything that forgets a body for a player must clear its `sentAt`**.
- **Only the nearest bodies animate** (~20x dearer on a phone): **never start a looping clip on a body outside the
  set**.

### What a client draws (graphics quality)

There is no graphics setting of our own: `GraphicsQualityController` (global) turns the player's Roblox graphics level
into a tier (levels 1-3 Low, 4-6 Medium, 7-10 High; Automatic is High on a PC, Medium on a phone, one tier down if the
place cannot hold 45 fps over its first 20 s) and a `Scale` (0.4 at level 1 to 1.6 at 10, 1 on Automatic). The norm
is the device's (PC / phone) and the slider moves it. New distances and counts a client spends on (bodies drawn or
animated, numbers, effects) read `Scale()` and follow `OnChanged`; never a settings row for them. The tier also
switches the place's Lighting (Medium: SunRays, DepthOfField off; Low: Bloom, shadows off).

- **Every loose pixel is a studded voxel** (VFX.md 105): an emitter built in code with the `block` sprite calls
  `voxels.Dress(emitter)` (`GlobalClient/Utils/voxels`) beside its Texture, and a kit's generator does it through
  `pistol/voxel.py`, the same rule (change both). What lies on the floor, a streak and a flash's heart stay flat.
- **Solid pieces an effect stands are thinned by hand**: `fxBudget.Share()` of them below High, and one distance check before
  the floor is looked for under each (`minotaurFx.IsNear`, `SpikeShare`): `fxBudget.Emit` covers particles alone.
- **An effect that follows a held tool rides its Handle** (`Client/Utils/heldRide`: a part on a Weld, attachments on a
  welded carrier; in first person the host is `ViewmodelController.GetHandlePart()`), never placed in the world from a
  Handle read at PreRender: the body's lean, the aim's turn and first person's copy move it later in the frame, and
  RunService connections fire last-connected-first. Never on the tool itself (first person's copy is its clone). VFX.md
  section 6.
- **A glow that moves never lives inside a Humanoid's model or on a skinned mesh** (VFX.md 76, performance/17): each is
  one FastCluster, and an `EmissiveStrength` / `EmissiveTint` write (or `Material`, `Size`, `Transparency` crossing 0)
  rebuilds all of it (1.9 ms a dressed avatar, every frame it changes); `SurfaceAppearance.Color` and a Weld's `C1` are
  free. Worn pieces, class marks and held Tools' models are drawn outside the character
  (`GlobalClient/Utils/wornLooks`), so **anything that hides, fades or copies a body covers `wornLooks.Parts` too**, and
  anything that looks into a held Tool asks `wornLooks.ModelOf` / `ToolDescendants` / `CloneTool`, never `tool.Model` or
  `tool:Clone()` (Architecture.md, What a client draws). The glows are kept: never drop one to save the rebuild.
- **A Sound under `ReplicatedStorage.Sounds` comes with no `SoundId`** (a Sound in the DataModel fetches its audio on
  its own: every client downloaded all 2,397 at the join, performance/load-2026-12-13): `SoundsCore` fills it in from
  `GlobalShared.Utils.soundIds` as it is warmed, looked up or played, so a cue is reached only through `SoundsCore`, and
  `warmAssets` fetches only what comes next (the held and next ladder gun, the events in play, the next boss).
- **Every client per-frame hook carries its own MicroProfiler label**: `RunService.X:Connect(frameLabel("Name", fn))`
  (`GlobalClient/Utils/frameLabel`), or a phone's dump shows all our code as one `Script_Client`.
- **UI gestures step at `UiClock`'s rate** (`SetRate`, set by tier: 24 a second below High, slower with a low frame
  rate, never under 8; 60 on High): a new UI clock is a `UiClock.Motion`, never a PreRender of its own writing a
  ScreenGui every frame; the HUD's whole update runs on its steps (`UiClock.HasStepped`). **`UiClock` is required by
  `StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock` everywhere**: each require path is a copy of its own at
  run time, and the rate `GraphicsQualityController` once set on its own copy stepped nothing else (performance/phone,
  round 13).
- **A stream of world cues plays on kept voices** (`SoundsCore`: a Crowd clip's one-shots, `crowdVoice`; pools for
  what fires many times a frame), never a Sound cloned and played each time: on a phone each fresh clone loads its
  audio again, and the engine's sound step went 5-6 ms -> 0.4 ms (performance/phone). Below High the Crowd bus is held
  to a few voices at once (`SetCrowdVoices`).
- **Every particle burst goes through `fxBudget.Emit(emitter, count, at?)`**, never `emitter:Emit`: scaled by tier,
  thinned with distance from the camera's focus (none behind it), spent from one estimate of live burst particles.
  Ground warnings (`telegraphFx`) stay out: a warning is the hitbox. VFX.md section 5.
- **An emitter moved and fired twice in one frame draws only one of the bursts**, and ror and ree draw both: a boss kit
  throws through `Client/Utils/kitLayers` (`Place`), anything else takes its copies in turn.
- **A joint that moves every frame is moved by a Motor6D's `Transform`, never its `C0` or `C1`**: a `C0`/`C1` write
  solves the whole assembly again (4.7 us on a dressed body of 51 parts, against 0.23 us; performance/18). Worn pieces'
  joints are Motor6Ds (`equipmentPieces.Move`), their `C1` at rest; a body pose's `C0` is written only when it moved.
- **A drawn thing is written only when it changes, and sized from a small set**: a row of Beams or Attachments that does
  not move is laid once (each write is an engine call), and `kitLayers.PlaceSized` keeps a copy for every size asked,
  so a size from a moving number makes copies without end: round it to a few steps. **"Has it changed" is asked of a
  number you kept, never of the property**: it holds fewer digits, so `part.Transparency ~= 0.04` is true for ever.
- **A thing of many parts rides one part of it**: every piece on a Weld to its heart, only the heart placed each frame
  (the Boulder: one write a frame where it cost 38).
- **Never `Pixelated` on an appearance built on an EditableImage**: the engine then samples a tiny copy and the whole
  hat came out one flat colour; a painting is drawn 4x and sampled smoothly (`lookPaint`'s SCALE), and ree / ror do not
  show the fault. **A client's editable images share about 78 MiB** (measured 2026-12-07): spend them on the nearest.
- **Effects** (VFX.md): a finisher that hits the floor breaks it with `Client/Utils/brokenFloor` (64); a thing far over
  the play is scenery fed to `fxBudget` with the camera's focus as its place (`lichFx.Feed`, `lichFx.Stand`: 67); every
  kit follows the sweep's look (a deep tone among the bright, ramps that end dark, staged beats, sparks that hang:
  VFX.md 68 and 69), filmed before and after (`Assets/effects/vfxpacks/sweep/pair.sh`); a beat that waits is
  `delay=` in the template or `Client/Utils/fxLater`, never `task.delay`; **a streak flies thick and glowing and is gone
  before it settles or points down** (69); a new boss's kit follows section 44 (no Neon lines on the floor), an
  explosion the shared glow layers (51). **Fire is the house fire** (`GlobalClient/Utils/houseFire`: square pixels
  cooling while solid, an unlit twin, soot), never a coloured puff or soft glow, and every emitter of the `puff` sprite
  takes its 2x2 sheet (`houseFire.Sheet`; VFX.md 101). **A light is a soft glow, never a full disc** (86): a PointLight that stays
  peaks at 0.35 with every pulse and flash added in, a flash at 0.8, Range at least 12; past it the light washes its
  own model's paint flat. A preview whose log says `yielded` or `script error` drew nothing.
- The measurements behind all of it, the harnesses to re-run, and how far ree / rur / ror match Studio:
  `performance/optimization-2026-11-26/RESULTS.md`.

### The lobby

`LobbyService` owns the pads and sits each party member in a drop pod of the pad's bay (`PadsCore.PODS`), posed by their
place's clip (`PadsCore.POSES`), which the server plays; the party is picked on the **mission map**
(`MissionMapController`: the view is cut in the dark to a copy of the planet, never flown there; `LobbyController/Party` is the
screen over it); the bays are built into the place (`Workspace.Lobby.DropBays`, `tools/lobby/drop_bays.py`,
Maps.md 15) and `DropBayController` draws their pods and plays the launch
(`PadsCore.LAUNCH_SECONDS`, the pods falling through their hatches before the teleport). Architecture.md, The lobby,
has the rest (the sky: `SkyController`, never a second Sky, SunRays or Atmosphere; leaderboards and champions' crowns, the range's
dummies, the SHOP's theatre, the offer card, ORDERS, the free rewards).

- **The lobby has no `Workspace.Arena`**, and `sightCast` with no params casts at the arena: a client that needs the
  lobby's floor or walls casts with params including `Workspace.Lobby` (`stepFx`, `WhipController`,
  `RangeCore.SightParams`).
- **The black market** (`BlackMarketCore`, `BlackMarketService`, `BlackMarketController`, `LairCore`; Architecture.md,
  The black market): its stock is worked out from the clock on every side and never sent; the place holds the cave's
  rock (`tools/lobby/black_market.py`, Maps.md 17) and each client draws the Queen, her cocoons and the mist in the
  door at `LairCore`'s places, so the generator and `LairCore` change together. **A visit never waits on the
  server**: a body that walks into the mist is hers on its own client the frame it is out of sight (the server told
  after, `Enter`), the way out starts on the press (`Leave`), and a market weapon's slab calls the body in under her
  mist over the screen (`Visit`); she holds them while the screen is up (`BlackMarketController/Visit`; the server's
  `Grab` and `Let`), no prompt, and the camera hides every swap of the body for its copy.
- The lobby's screens are one up at a time: opening one over another goes through `LobbyController`'s `swapTo`, and a
  new screen joins `isPlayerScreenUp` and `closeScreens` (UI.md, "A screen's life").
- **Titles are worked out from the profile, never granted** (`TitlesCore.ProgressOf`: a new title is owned at once
  by whoever already met it), and **every title is drawn through `GlobalClient/UI/TitleText`** on a clock its owner
  writes only while it is seen. **`LobbyController`'s main chunk is at the 200-local limit**: a lobby piece that
  needs its state requires it (as `TitleToastController` does), never the other way.

### The AFK world (AFK place)

The lobby's code in a place of its own (`AfkCore.IsAfkWorld`) that pays Gems and XP each interval and moves an idle
player to another server before Roblox's 20-minute kick. Architecture.md, The AFK world.

### UI and the top bar

UI is `vide` (`src/Global/Client/UI`: `Theme`, `Components`, `ConsoleUI`; the HUD in
`src/Game/Client/Controllers/HudController`, following `UIMatt.md`). `UI.md` is the UI method (benches, motion, juice):
its lessons apply, its pixel look does not. `GlobalShared.TopbarPlus` is vendored with local changes: update it by hand,
never from Wally.

- Every icon is a rendered picture drawn as `Components.Picture(EIcons.X, ...)` (only Robux stays a flat glyph);
  `EIcons` is generated by `Assets/ui/rendered/build.py` (UI.md, "Icons").
- **Every screen is built from the shared parts, never a copy of its own** (UI.md, "One look, one gesture"):
  `UI/ScreenMotion` (open and shut), `UI/TabBar` (every tab bar), `UI/Heading` (rules and titles), `UI/DetailParts` (a
  details panel's pieces), `UI/StatParts` (every stat). A new look is a change to the shared part, made once for every
  screen: matching numbers screen by screen drifted for six rounds in one day. Before showing a UI change, compare it
  across screens (`tools/uimatt/compare.py rest` and `film`) and run `tools/uimatt/sweep.py`.
- Every button, card and plate is the gloss look, built only in `Components` (`Slab` for words on colour, `Card` for a
  picture, `DarkPlate` for anything not picked, `Panel` for a window): a light is an inner `UIStroke` on the face
  (`Components.RimLight`), never an extra frame. UI.md, "Buttons and cards, the gloss look"; check on
  `tools/uimatt/Buttons.story.luau` at `--scale 4`.
- **The gloss faces are drawn baked** (`UI/Baked`, `UI/BakedLooks`): one 9-slice picture per look on one atlas page,
  where the live face is ~18 objects (performance/phone, round 10). A look with no picture is drawn live and Studio
  prints `[BAKE-MISS] <key>@<height>`. **After changing the look's code (Components' `Look`, `GLOSS`, a face's
  layers) or adding a colour or field, bake again** (`tools/uibake/bake.py harvest`, `add <Studio log>`, `build
  --upload`): a stale picture shows the old look with no error. Check with `bake.py compare <Story>` (UI.md, "Baked
  faces").
- **Nothing that grows sits on the default top-left anchor**: a `UIScale` (a punch, pop, swell) or a function `Size`
  grows its frame from its `AnchorPoint`, so on (0, 0) it grows right and down, and the user reads that as a piece made
  without care. Anchor it at its middle (or left / right middle when aligned that way) and place it by that point, at
  the same rest. Top-left only where the corner is the point (a bar fill from its left edge, a root filling its
  parent); a list-placed piece scales a child anchored in its slot. **Run `tools/uimatt/anchors.py` after any UI change**:
  it lists every piece with a UIScale and no AnchorPoint (UI.md, "Motion in this style").
- **An edge or a thin line is drawn in whole screen px, never as frames**: below 1080 a UIScale makes a 1-3 px frame a
  fraction of a px, and Roblox snaps each frame edge alone. An edge is `Components.Border` over a frame painted the
  face's colour; a 1-3 px line is `Components.Hairline` (never inside an AutomaticSize frame); a thickness worked out
  from the scale goes in a float through `UI/PixelSnap`. Check with `tools/uimatt/pixels.py` (UI.md, "Lines and borders
  in whole pixels").
- Corner brackets stand one distance off everything (`Components.Brackets`), a picked piece closes its own brackets into
  an outline, and two pieces stand far enough apart for a press with the hand on one (UI.md, "Brackets, picked and side
  by side").
- **A phone draws the UI at about 0.3 and grows every label** (Roblox's Text Size setting follows the phone's font
  size): `TextSizeController` caps each PlayerGui label at `TextSize x` its UIScales, a text measure asks for
  `size - TextSizeBoost()`, a full-screen overlay sets `ScreenInsets = None` (never `IgnoreGuiInset` alone), and the top
  bar's icons keep their size, so a piece in the top band must clear them at phone scale. A button never takes the
  finger from the thumbstick (`TouchPassController`: a touch landing on one in the stick's area is handed to the stick
  once it moves; a tap still activates). Render a UI change at the phone's density too
  (`--viewport 2400x1080 --scale 0.566`): UI.md, "Phones".
- **One bigger layout for PC and phone**, held to the user's phone and Survive a Million Monkeys' screenshots (`ui/`,
  `ui/SAMM/`): no word under 20 px at 1080, a word never touching its stroke, every lobby panel under Roblox's top bar,
  pieces clear of the thumbstick, jump and fire buttons. Measure and frame every UI change at the phone's shape
  (`tools/uimatt/phone_measure.py`, `phone_frame.py`; UI.md, "Phones, round 2"). On a desk screen
  (`GuiService.ViewportDisplaySize` Medium, no touch) a HUD draws it at `Theme.DESK_SCALE` (0.8) through
  `Theme.HudScale`; what stays big takes `Theme.FitScale`.
- **Words are translated** (UI.md, "Words in every language"): fixed words on a label are Roblox's (AutoLocalize on);
  a sentence built with a count or a name is one `Translate.F("WAVE {wave}", ...)` template and words the code measures
  or cuts into letters go through `Translate.T` first (`UI/Translate`), each on a label with AutoLocalize off, as are
  numbers alone (damage numbers), names, codes and staff tools. Every word holds one 40% longer:
  `python3 tools/uimatt/textfit.py <Story>` after a UI change, `UI/TextFit` for a fixed box.
- **A screen's sound is asked for by what happens** (`GlobalClient/Utils/uiSounds`: stamped, a number up, a reward by
  rarity, a card dealt), the same on every screen, never another screen's cue by its path; flying Gems and XP are heard
  from `UI/GemPayout` itself, and a press with a button has its click already (Sounds.md 8).
- **Every UI gesture is timed on `UiClock`** (`GlobalClient.UI.UiClock`), never `os.clock()`: stamps read
  `UiClock.Now()`, and a clock that runs only while something moves is `UiClock.Motion(clock)` (`stir(untilAt)`), never
  `if now < motionUntil then clock(now) end` (a phone's 3 s hitch drew the fire button at nothing all match). Real time
  (a countdown from server seconds, an expiry, a dialog's wait, input repeat) stays on `os.clock()` and is never
  compared with UI time; another system's `os.clock()` stamp goes through `UiClock.FromOs`. Check a gesture under a
  1.5 s freeze (UI.md, "UI time is `UiClock`").
- **vide: never `:Destroy()` in a `vide.cleanup` what that branch returns** (a `switch`, `show` or `derive` child): vide
  unparents it after the cleanup and throws on its locked Parent. Destroy a frame later
  (`task.defer(piece.Destroy, piece)`). Two derives off one answer can disagree for one pass inside a `vide.batch`: read
  the newer one with a fallback. `python3 tools/uimatt/sweep.py` runs every story's every Moment and lists the errors:
  run it after a UI change, and give a story every source its screen gained (UI.md, "Engine facts found here").
- A purchase or upgrade press is never dropped while the last one's Gems fly: ask at once, price it past the presses
  still asked, one stamp a level (`LevelStars`; UI.md, "Levels bought").
- A world point drawn on the screen (a lock-on mark) is projected in a `BindToRenderStep` after the camera's
  (`Enum.RenderPriority.Camera.Value + 2`), through the camera the frame is drawn with, never at PreRender.
- **A ProximityPrompt is drawn in the house look**, never Roblox's: Style Custom in Studio, and the system that answers
  it asks `PromptController.Draw(name, picture?, placement?)`, which shows `UI/WorldPrompt`: a ScreenGui under the
  thing the prompt is for (`WorldPrompt.TPlacement`: its middle and half height), centred on it and kept inside the
  screen, so first person still shows it.
- **Only what is in view as a screen opens comes in** (`Scrollbar.Seen`, UI.md "A screen's life"): a piece out of its
  scroll's window then stands at rest and reads no clock, the test inside its clock derive (vide runs a derive on every
  tick of what it reads, read or not).
- **A big screen keeps what it built** (`UI/Kept`, performance/bench): rebuilt on every open, the shop was one 140 ms frame
  in and two of 60 out on a PC. `Kept.Show` builds at the first open, `Kept.Soon` puts off what is out of sight then, and
  what an open decides anew (where the scroll starts, which cards deal in) is worked out in an effect on `IsOpen`, never
  as the content is built. **A fade moves its whole content in the tree** (`Components.FadeGroup`), so it holds only what is
  on show: the classes screen's close took the locker's 16,000 hidden objects along.
- **A write anywhere in a ScreenGui lays out every visible element in it again**, the same value excepted
  (performance/runui-2026-11-09: ~1.15 us an element on a PC, the phone's biggest UI cost). So the HUD's ScreenGuis
  are split by how often they are written (`HudController`'s `hudRoot`: calm `Hud`; `HudLive` for the wave and Down;
  `HudEvents` for the event panels; `HudItems`, `HudAbilities`, `HudUltimate` and `HudGold`, each animating on its
  own condition; `HudTop` for flights, banners and screens): a piece that moves every frame never goes in `Hud`, and
  one that animates on a condition of its own gets a root of its own (performance/ingame-2026-12-12). An idle loop gets
  its own clock (`state.Breath`, not `state.Now`), a spring that can go back to 0 is a `Hand.Spring` (a bare vide spring
  heading to 0 never settles), a number label rewritten most frames has `AutoLocalize = false`, and a ScreenGui with
  nothing showing is switched off. Check a change's cost with the census probe
  (`performance/optimization-2026-11-26/harness/studio-hud-census.client.luau`).
- **A panel that is not drawn reads a clock that does not run** (`EquipmentController/Parts.WhileOn`): `Visible = false`
  skips layout, not the script or the writes, and a UIScale it writes makes `TextSizeController` and `PixelSnap`
  rewrite every label under it (performance/18).
- **The controller** (UI.md, "Kill All The Monsters: controller support"): a new window is one
  `GamepadController.Screen` call; a button using `Hand.Track` needs nothing more. **Never put the selection on
  something the player did not open**: while one is set, the engine moves it with the left stick and A, and the body
  stops.
- A class bundle's show on the shop's card and in the theatre: Architecture.md, UI and the top bar; UI.md, "the shop's
  bundle shows" (**no zombie ever standing waiting**, a hero never idle).

### Networking

Two Blink networks, each with its own **256-event id space** (ids are one byte; the 257th generates without an error
and breaks at runtime): `blink/.blink` for hot gameplay (both places), `blink/Meta.blink` for cold domains (`Configs`,
`Profile`, `Lobby`, `Console`), required as `GlobalClient.NetworkMeta` / `GlobalServer.NetworkMeta`. Domain files live
in `blink/Client` and `blink/Server`, each imported by one network, never both. Single-value payloads are written bare
(`data: boolean`): `(boolean)` does not parse. Blink comments are `--`, not `//`. Never use plain RemoteEvents for game
traffic. **An event takes one listener in a place**: a second `.On` replaces the first without a word (the rest's cards
stayed up once `PodController` took `Rest.Choice`). One system listens and passes it on as a signal
(`MatchController.OnMatchStarted`, `RestController.OnChoice`).

The conch console (`GlobalCommandsService`, `ConsoleController`, `ConsoleUI`) opens on backquote for a player given a
role by their rank in group 34796361 (today only Admin 254 and Owner 255), and for everybody in Studio and the test
places; `Commands.md` lists every command. Server commands are the Game place's `Server/Services/CommandsService`, the
lobby's own and the shared `GlobalCommandsService`; the camera's are in `CameraController`; argument types in
`Types/CommandTypes`. **A server command takes its runner's run off the leaderboards**
(`GlobalServer/Utils/runCheats`, marked by `Conch.on_command_run`) until `imacheater` lets it through. A command that
cannot change a score goes in `GlobalCommandsService`'s `UNMARKED`; one that saves or ends the run inside its own
callback (`win`, `wave`) marks first itself, as the hook runs after it. **No console benches**: effects are judged on
offline films (VFX.md section 1).
**The admin panel presses the same commands** (`AdminCore` lists them, `AdminController` and `UI/AdminUI` draw them,
`AdminService` checks and runs them; Architecture.md, The admin panel): a command reads its runner and logs through
`GlobalServer/Utils/commandContext`, never conch, or the panel cannot run it or read its answer; one that can be aimed at
somebody ends in `CommandTypes.whoOrYou()` and finds them with `commandTargets.Of` (a gift that is kept: `commandSaves.Write`),
and one that did nothing logs an `error` saying why. A new command worth pressing gets a line in `AdminCore`.

### Data

`src/Global/Data/<Kind>/*.luau`: a typed local (`local data: TData.TEnemy = {...}`) returned frozen, so the analyzer
checks it against `TData`. Registered by `DataCore` (`Enemies`, `Weapons`, ...: `ById` / `All` / `Every`). Ids in
`src/Global/Types/Enums/Data`, never reused. **Every record but an ability says `Enabled`** (an ability goes with its
class): `false` keeps it from players, and `DataCore`'s `All` holds only enabled records, so anything players are
listed, sold, dealt, dropped or given reads `All` (or a list built from it: `LoadoutCore.ByTier`, `EquipmentCore.All`
and `Looks`), and a server handler that takes an id checks `Enabled` (buy, equip, try, place). `Every` and `ById` hold
the disabled too, for the console and for lookups of what something already holds (a saved name, a Tool's name). A
loadout tier holding a disabled gun holds its starter (`LoadoutCore.EquippedOf`). Content waiting for a date is added
with `Enabled = false` and switched on then (the Freeze Ray, until Christmas). Enemies name their models (`ModelName`)
rather than holding them, so data loads before the art is in the place.

**Shards are a type, never an enemy's own** (the user's, 2026-12-15): `TEnemy.Shard` names one of the seven in
`Data/Shards` (Basic, Fast, Explosive, Heavy, Armored, Magic, Boss) by what the enemy does, so a new enemy or boss adds no
shard, potion or price. What anything costs in shards is `ShardsCore`'s (the market, and the last two levels of a weapon
or an ability: a new gun or class needs its types there). **Every Epic, Legendary and Mythic weapon Gems sold is sold only at the black market**
(`TGun.IsBlackMarket`): for shards in a cocoon, or for Robux any time (`BlackMarketCore.ROBUX`).

**A gun's `Name` is plain words a kid reads at a glance** (the user's rule, after Survive a Million Monkeys' list): what
it is (`Pistol`, `SMG`, `Pump Shotgun`, `Assault Rifle`, `Sniper`, `Heavy Sniper`, `Machine Gun`), or a real name only
when players already know it (`AK-47`, `SCAR`, `UZI`, `Revolver`); never a model number (`M107`, `UMP45`, `SPAS-12`).
The weapons screen shows no type word, only what the bullets do (UI.md, "the weapons screen's trait tags"). The `Name`
is also the save key (`TProfile.Loadout`) and what `ShopCore`, `DailyRewardsCore`, `backGunFits` and `weapon hold
<name>` look a gun up by: a rename changes them all, and a migration once the game is live. The EWeaponsIds keys, file
names and `ModelName` keep the pack's names. A gun only the daily rewards give says `IsDailyPrize`, one only a bundle
gives says `Bundle`: neither is sold for Gems or featured (Balance.md sections 2 and 10).

## Performance Rules

Measured in this engine, not assumed. Harness, full tables, and where these rules disagree with
[luau.org/performance](https://luau.org/performance): [performance/15-luau-idioms.md](performance/15-luau-idioms.md).
Read it before changing a rule here.

### Loops and tables

- Prefer `for _, v in t do` (8-35% faster than `for i = 1, #t do`; `pairs` / `ipairs` within noise). Numeric loops
  only when the index is needed for more than reading `t[i]`, or for a range. Don't hoist `#t` into a local: the bound
  is evaluated once anyway.
- Known count: `local t = table.create(n)` then `t[i] = v` (1.6-2.3x faster than `t[#t + 1] = v`). Unknown count:
  carry a counter (`c += 1; t[c] = v`) instead of recomputing `#t`. `t[#t + 1] = v` vs `table.insert` is 1-9%.
- `table.create(n)` or `table.clear(t)` reuse both beat a fresh `{}` by 1.3-1.9x; prefer reuse when a table is at hand.
- Use early returns to minimize nesting.
- Never loop over a table literal that may hold a nil (`for _, x in { a, b, c } do`): a nil cuts the array short and
  the entries after it are skipped (the Cauldron's fire and steam were never let go once its fall's rider was nil).

### Calls

- No helper from **another ModuleScript** inside a hot loop: ~15ns a call the compiler cannot optimize past a
  `require` (10k calls a frame = 0.15ms). A **same**-module helper costs nothing measurable. Move the helper into the
  module, or hoist it to a local outside the loop (`local lerp = Tools.Lerp`, 20-25% on its own).
- Call builtins directly, not as methods: `string.byte(s, i)` is 2.2-4.1x faster than `s:byte(i)` (the method form
  loses the fastcall). Localizing the builtin makes no difference.
- Hoist Instance property reads out of loops: `workspace.Gravity` ~40ns a read vs ~3ns cached. Every property read is a
  C++ reflection call, an order of magnitude over any Luau table or global access.
- Localize Roblox mutable globals (`game`, `workspace`, `script`, `plugin`, `shared`) only when a loop reads them tens
  of thousands of times (~0.7ns a read). Never localize non-mutable globals (`math`, `table`, `string`, `Vector3`):
  `GETIMPORT` resolves them at load, so localizing only adds a `MOVE`.
- Never use `getfenv`, `setfenv` or `loadstring`: they destroy the safe flag for the whole script, disable `GETIMPORT`
  for all globals and switch off inlining for the whole module.

### Objects and closures

- Constructors: `table.clone(STUB)` of a **metatable-free** module-level stub instead of a fresh table (1.4-2.6x
  faster, far steadier under GC); needing a metatable, `setmetatable(table.clone(STUB), MT)` (a stub carrying the
  metatable clones 1.5-2.4x slower).
- Metatable OOP over closure OOP for objects made many times (e.g. ECS entities): closures copy methods into every
  instance, metatables share one table.
- `__index` straight at a table, one level deep, ideally the metatable itself: a three-deep chain costs ~2x, an
  `__index` **function** ~2-3x. Call `obj:Method()`, not `obj.Method(obj)` (1.1-1.5x). Read static fields off the class
  (`Class.Static`), not an instance (~3x through `__index`).
- Never capture a local declared **inside** a hot loop, above all a mutable one (3.0-3.5x and 4.9-6.8x a plain call).
  A closure capturing nothing or only immutable module-scope locals is cached by the compiler: no need to avoid it. In
  factories pass captured values as parameters (`self`) so Luau emits `DUPCLOSURE` (one shared function) instead of
  `NEWCLOSURE` (one per call).
- Pre-bind a table field to a local before a loop only when the loop reads it **multiple times**
  (`local originX = grid.OriginX`); a single read gains nothing.

### Math and directives

- Keep positions and directions as `Vector3`, not three numbers: one vector op beats three scalar ops by 2.1-3.3x, and
  building a `Vector3` in a loop is free (values, not heap allocations).
- `--!native` on parallel Actor scripts and math-heavy utility modules: 1.4-4.2x on code that stays in Luau, nothing on
  allocation-bound code, and **slower** Instance property reads and cross-module calls, so keep it off services whose
  hot loop is mostly engine calls.
- `--!optimize 2` does nothing here (already level 2). `task.wait()` over `wait()`.

## Logic & Syntax

- Assign with `if then else` expressions, not `and or`: `local value = if condition then a else b`, never
  `condition and a or b` (fails if `a` is false or nil).
- Test truthiness directly (`if isRunning then`); never `== true` / `== false` **in a condition**. `x ~= nil` where nil
  is the actual question (an optional value, or one that may legitimately be `false`); `x ~= false` for a default-true
  field (`if data.HasFoliage ~= false then`). As a *value*, `params.Centered == true` is fine: the normal way to get a
  real boolean from a maybe-nil field.
- Invert and leave early: guard clauses at the top, one line each (`if not entity then return end`), so the body sits
  at one indent level (StyLua `collapse_simple_statement = "ConditionalOnly"`, Selene `one_line_if = "allow"`).
- Constant keys with a dot: `ESoundsIds.ClickHud`, not `ESoundsIds["ClickHud"]`. Brackets for variable keys.
- Never use Instance attributes (`SetAttribute`, `GetAttribute`, `GetAttributeChangedSignal`). Tuning lives in code,
  keyed by name where it must be per-instance (`MapsCore.MAPS`).
- `type()` for Luau types (`"string"`, `"table"`), `typeof()` for Roblox ones (`"Vector3"`, `"Instance"`).
- A `Name` enum's value that is saved (a profile key) is a saved key: changing it renames it in every save, so it needs
  a `DatabaseService` migration; renaming the enum's key breaks every require (never do that).

## Module Layout

Every file opens in the same order, so anything can be found by where it sits:

1. The file header comment: what the module owns, in a line or two (rules below).
2. Services via `game:GetService("...")`; never `game.Workspace` and friends.
3. Packages (`ReplicatedStorage.Packages.*`), then project modules (Network, sibling Services/Controllers, Cores, ECS,
   Utils), then Types. One `require` per line, all at the top. Only two stay in the body: the dynamic one
   (`require(data.Module)`) and the lazy one behind `RunService:IsStudio()`, which must not load in production.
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
   table of callbacks) is an internal, not state. A big file in banner sections (`EnemiesController`) keeps them inside
   the bands. Class modules (`SpatialHash`, `Grid`) have no wiring and are sectioned per table. A `.client` / `.server`
   script is not reordered: its top-level statements run in file order.

Functions repeat that shape: guard clauses, argument defaults, locals, main logic. Return only when there is something
to return.

- A function reads in steps: one blank line between steps (load, rebuild a table, connect), none inside one. Never two
  blank lines, and not between every line: the guard clauses are one block, and so is a run of locals read together.
- A loop is a step of its own: its inputs and accumulators are the paragraph above it (a single setup line, the
  `table.clear` of the table it refills, stays attached); what comes after is the next step, except what closes the loop
  (`table.clear` of what it emptied, `debug.profileend`, releasing its lists). A `return` after any block has a blank
  line before it.
- No blank line between a local and the `if` that tests or builds it, nor between a get-or-create `if` and the line
  using what it made, nor inside a small block or a tight loop body whose filters and work are one step.
- Past four or five parameters, take one table. Except hot paths (`Grid`, `SpatialHash`, packers), where the allocation
  costs more than the risk.
- Comments say **why**, not what, next to the code they explain. One earns its place by stopping a mistake: an engine
  quirk, a rule a future edit could break, or a fact the code cannot show. Delete what the code already says: a stale
  comment is worse than none.
- **The file header is short**: what the module owns, plus only the rules binding the whole file and facts from outside
  it. No implementation walkthrough, no list of what the file does not do, no design rationale.
- **Comments do not name the reference games** (Anime Zombie Survival, Ballarc, BeACastleLord): write the reason itself,
  cite a measurement by its file under `performance/`. Name one only where the reader has to go there (an asset it owns
  or holds, a model to insert from its place, a vendored file).
- **A module's main chunk holds at most 200 locals** (Luau's register limit). Past it the file fails to load ("Out of
  local registers") and so does every module requiring it. Near the limit, group tuning constants into frozen tables
  (`Tune`); never merge two unrelated locals into one.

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

**A kind module is the one exception** (`AbilityService/Kinds`, `AbilityController/Kinds`, `WeaponService/Spells`,
`EventsService/Kinds`, `EventsController/Kinds`): the code behind one value of a data field (`TAbility.Kind`,
`TGun.Spell`) or one member of a family (each of the run's events), picked by `init.luau` from a table of them
and answering a contract in the folder's `Types.luau`. It owns its own state and listens to its own network events and
the signals only it needs; `init.luau` still owns every Ignis lifecycle and the frame step, and hands them on through
the contract (`Step`, `Clear`, `PlayerLeft`). A kind never requires `init.luau` or another kind; what kinds share goes
in a leaf beside them (`AbilityController/Local`, `Cues`, `EventsService/Shares`). **A family of things is kinds under
one system, never a Service or Controller each**: the Services and Controllers folders hold only systems (Architecture.md,
"Where a kind lives").

This is the rule for new splits. The 1000-line Controllers already in the tree (`EnemiesController`) are not a bug to
fix in passing.

### Dependencies

- Point one way. If B requires A, A never requires B, at the top or lazily. Shared **state** goes in a leaf module both
  require; a **trigger** becomes a signal on A that B subscribes to (reuse an existing one first; never a signal with a
  single subscriber).
- Per-player and per-character setup and cleanup go through the Ignis lifecycles, not hand-wired `Players` connections.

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
- Work numbers out in code, not in the reply (tuning values, ratios, unit conversions): `lune run file.luau` runs plain
  Luau and `require("@lune/roblox")` gives it `Vector3`, so a formula can be pasted straight from the module.
- Run the linters from Tooling, and `tools/lune/sim.luau` after touching rounds, navigation, enemies or the packer.
  Compile a big file you added a local to (`tools/lune/compile.luau`).
- Lune's `@lune/roblox` CFrame is not the engine's (`CFrame.lookAt` faced backwards there): check vector maths in lune,
  orientation maths in a playtest (`execute_luau` on the `Server` does plain maths).
- **Look at it offline with `ror`, `ree` and `rur-native` on your own, without being asked** (Tooling, "Seeing effects
  and UI offline"); the user has had to ask in session after session. An effect or model with `ror render` / `ror
  video` (read the frames), UI with `rur-native render`, client Luau that runs without a server with `ree run`, and a
  sound that voices a move on a ror video of that move with the sound laid on (Sounds.md, "A boss or giant creature").
  When Studio cannot playtest: render, judge, fix, then hand over; never stop at "waiting for Studio". Keep renders the
  user is shown beside the sources, in the kit's `preview/` under `Assets/`, not in a scratch folder.
- Check a lifecycle or an order of events by logging it on both sides: wrap each hook on the module table (callers look
  the field up at call time, so the wrapper runs) and read the sequence back.
- **Nothing sounds on load.** A cue tied to a change never fires on a value's first read, and a cosmetic replicated per
  player sets its first word straight on, silently (the character is in before the profile). After adding either, run
  the load probe (Sounds.md, "Nothing sounds on load").
- **Test a trick or a move through the path a player takes, not the console's shortcut**: `trick stomp`
  (`EquipmentTricksService.Force`) skipped the
  landing's guards, and a probe on it passed while every real jump-stomp was thrown away.
- **Studio** is driven through its built-in MCP server (`tools/studio_mcp.py`); Architecture.md, "Studio, playtests and
  probes", has the lore (input, probes, reading mid-frame, the shared profile). The short rules:
  - Another session may be using the same Studio and profile: `get_studio_state` before a playtest (one running is
    somebody else's: wait), tell the others (`ListAgents`, `SendMessage`) before patching a service in a playtest, wrap
    and call through instead of stubbing, stop the playtest you started, and never rewrite a whole file another session
    is in.
  - Rojo can stop syncing without a word and each place has its own `rojo serve`: look for a line of your change in
    Studio (`script_grep`) before a playtest that checks it. Never create a new module by hand in Studio: Rojo adds its
    own copy, and two modules of one name break Ignis ("already registered").
  - **Nothing per frame happens on the client at all** = the client never ignited: one module failed to load and
    `Ignis.Ignite()` was never reached. Read the output's first lines for "already registered" (a screen required
    GlobalClient Utils by the `StarterPlayer` path and loaded a controller twice). Client code requires a controller, or
    a Util that requires one, by the `PlayerScripts` path only.
  - A throwaway probe goes in `StarterPlayer.StarterPlayerScripts`, prints on change with a high cap, is deleted once
    its output has appeared, and **say so if one was running when the user was watching**. `execute_luau` gets its own
    copy of every module it requires.
  - What the MCP creates or sets in a place is saved without asking (`save_place`, never a publish), after stopping
    your playtest; keep it re-creatable by a script and say which places were saved.
- Say what was actually verified: linted, run headless, rendered in ror / rur, played in Studio, or reasoned only.
  "Not playtested" is a fine answer; leaving it out is not.
