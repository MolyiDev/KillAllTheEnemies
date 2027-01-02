# CLAUDE.md

## Project Overview

**Kill All The Monsters** is a co-op Roblox wave-survival shooter. The loop follows Roblox's *Survive a Million
Monkeys* (counted waves, run cash spent on upgrades, a class picked in the lobby) with **many more enemy types**; the
number alive capped at 600 (below). Players queue on a pad in the **Lobby** place and are teleported
together into the **Game** place to survive escalating waves. Luau on `jecs` (ECS), `Ignis` (loader and lifecycles),
`Signal`, `Butler`, `Blink` (network codegen), `vide` for UI; packages via Wally.

The look is **not anime**: stud-style maps (LEGO-like bricks at real scale), a sleek modern UI, and **every model
pixelated** (its texture painted in sharp pixels, sampled `Pixelated` in the game) **in the one house style** (Models.md, "The house style": any new model or
texture, unless the user asks for another), **its pixels connected round every corner** (Models.md 135), at **one pixel
size: 8 a stud as the game draws it** for what stands in the world, the packs' 20 for what is held (Models.md 90). The
designer's UI spec is `UI Matt.rbxl`, inventoried in `UIMatt.md`. **No blood, gore, wounds or severed parts, in anything drawn, painted or
named** (`ContentRating.md`: what the game tells Roblox's questionnaire, and the look that keeps it true). `Plan.md` is the status and what is still to do.
**`Architecture.md` has each system's detail** (weapons, classes, equipment and paint, bosses, the lobby's rooms, the
AFK world, Studio probes): read its section before changing that system. **`Bravo.md` is who the squad's four are** (the
user's, written in stone): read it before posing, voicing or staging one of them. **"Scene N" is a scene of the tutorial's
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

| | Place id (served by Rojo) | Test copy (served too) | Old place (read only) |
| --- | --- | --- | --- |
| Lobby (`lobby.project.json`) | 105859632802526 (the start place) | 98738088429658 | none: published over (`LobbyOld.rbxl`) |
| Game (`game.project.json`) | 113327793187086 | 131663110055306 | 104435679031452 |
| AFK (`afk.project.json`) | 74888852793140 | 122709818965099 | none |

The live places and the old one are in universe **10768635421**, the test copies in the private **10793605229** (its
own saves and configs; no badge, pass or product of its own, and everybody in it gets the console), both owned by group
**34796361**. Audio and animations play only in games their
owner owns: anything uploaded by the earlier games' group (35115431) or a user needs each universe granted use of it
(`tools/asset_owner.py`: our new uploads are the user's, and get it by themselves). The old Game
place holds an earlier version of this game: read its code and instances through the Studio MCP to see what to keep or
improve; never serve Rojo into it or teleport to it. The earlier lobby is in `LobbyOld.rbxl` and its place's version
history; 97384805316642 is a spare. The ids live in the project files (`servePlaceIds`, old ones in a comment) and in
`EPlaceIds`.

## Rules by area: read the file before working there

This file is loaded in every session, so it holds only what every session needs. **Each area's rules are in
`.claude/rules/`, as binding as this file.** Claude Code loads one by itself when a file it covers is opened with the
Read tool, but not when it is read through the shell and not for other agents: **before the first change (or answer) in
an area, read its file whole** unless it is already in the conversation.

| Working on | Read |
| --- | --- |
| any Luau: speed, syntax, module layout, where code goes, trusting the client, names | `.claude/rules/luau.md` |
| which headless check to run after a change under `src` | `.claude/rules/checks.md` |
| saves, purchases, live configs and switches, Blink networks, console commands, data files, gun names, shards | `.claude/rules/data.md` |
| the run: rounds, pods, upgrades, events, missions, weapons, relics, chests, pads, the stall, avatars | `.claude/rules/run.md` |
| abilities, classes, equipment, cosmetics, paint | `.claude/rules/abilities.md` |
| enemies, bosses, navigation, the crowd, warnings | `.claude/rules/enemies.md` |
| anything a client draws or does per frame: effects, particles, lights, sounds in the world, worn and held things | `.claude/rules/drawing.md` |
| any screen, the HUD, prompts, words, phone and controller | `.claude/rules/ui.md` |
| the lobby, its map, the black market, titles, the AFK world | `.claude/rules/lobby.md` |
| an arena map | `.claude/rules/maps.md` |
| a model, a rig, a worn piece, an animation clip | `.claude/rules/models.md` |
| rendering or filming offline (ror, ree, rur), measuring a reference | `.claude/rules/offline.md` |
| badges, passes, products, benches, the phone, the old places | `.claude/rules/tooling.md` |

**Keeping it small:** a new rule for one area goes in that area's file, and a system's detail in `Architecture.md`; only
what every session needs comes here. This file stays under 40,000 characters.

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
- **Network:** `blink/generate.sh` regenerates the three networks (`Network`, `NetworkMeta`, `NetworkClasses`) into `src/Global/{Client,Server}/Network.luau`,
  `NetworkMeta.luau` and `src/Global/Types/NetworkTypes.luau` / `NetworkMetaTypes.luau`, strips `--!native` from the
  server files (it blows the native code budget) and prints each network's highest reliable event index.
- **Packages:** `wally install` (into `Packages/`, gitignored). **Build:** `rojo build game.project.json -o game.rbxl`
  (and `lobby`); the project files are JSONC (Rojo 7.6).
- **Studio without Rojo:** `tools/studio_push.py <project> <place> [roots]` builds a project's script trees in a place's
  Studio (never while Rojo is connected); `tools/studio_copy.py <from> <to> <path> <parent> ...` copies instances
  between two places' Studios. Places by name in `tools/studio_mcp.py`'s `PLACES`.
- **Publishing to test:** `python3 tools/publish_test.py [lobby game afk]` sends the live places' latest saves to the test
  universe (save in Studio first) and can reach no other. The same key could publish to the live game: never without
  the user's yes.
- **The live game is changed only by the user's own hand:** its key is locked behind their sudo password (`tools/live_key.py`), so
  what publishes, uploads settings, restarts or sells there runs as `ask-terminal '<command>'`, in the background, once they
  said yes, never behind a `timeout`: its password question waits for them for ever; never look for a way round it. `.env`'s key reaches the test universe and assets. A hook
  (`~/.claude/hooks/ask-before-live.py`) also asks them before live changes, save writes, force pushes and big deletes, and
  refuses a subagent's: refused = left undone and reported.
- **Configs:** `python3 tools/configs/upload.py [Key ...]` publishes `MainConfig.json` to the universe's Experience
  Configs (test first, then live; `--only test` or `--only prod` for one; live takes the password), with `ROBLOX_CONFIGS_API_KEY_TEST`
  from `.env` (`universe:read`, `universe:write`). A new key also needs an `EConfigKeys` entry
  and an observer. `--off` / `--on <Kind> "<Name>"`, `--live` and `--names` are the live switches.
- **Sounds:** any new one is made as Sounds.md 8, "How a new sound is made here": read the move, measure, score what is
  seen, two or three named versions on the review page, ship what was reviewed. An enemy's are `Sounds.Enemies.<Type>`
  (`TEnemy.Sounds`, `TEnemyAttack.Sound` for an attack of its own), its blow's landing `TEnemyAttack.BlowSound`.
- **Assets:** the source of every sound, image, animation, effect and model lives under `Assets/` (its own disk, outside
  the repo's git; `Assets/README.md`). **A new one is owned by the user's account (MolyiEZ, 702304787) and the group and both
  games are let use it**: `tools/asset_owner.py`, which every uploader goes through (a script of its own sends with `CREATOR`
  and calls `share()`); older ones stay the group's. **Upload without asking** when the work needs the
  asset; ask first only for what costs Robux (a video: 2,000 Robux). An upload is permanent, so a take still being
  reviewed is judged from its offline renders.
- **Everything else** (badges and products, headless checks, benches, the phone, maps, offline renders, models): the
  table above. Nothing that costs Robux or creates a badge, pass or product runs without the user's yes.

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

### Persistence, live configs, networking and data

`.claude/rules/data.md`. What must never be missed:

- Saves are written only through `DatabaseService.Update(player, mutate)`; nothing saves on a grant but what was paid
  for with Robux (`SaveAsync`). A write that moves Gems or shards names its source. A key that changes meaning needs a
  migration.
- Whatever sells, deals, drops, spawns or takes an id from a client asks `SwitchesCore.IsOn` beside `Enabled`.
- Game traffic is Blink's, never plain RemoteEvents; an event takes one listener in a place; 256 events a network.
- Every server `.On` handler checks the claim from the sender's own entity, never trusting a player, amount, damage or
  result from the client.
- A server command takes its runner's run off the leaderboards. A gun's `Name` is a save key and plain words.

### The run (Game place)

```
Lobby pad -> token in MemoryStore -> TeleportToPrivateServer (Game place)
  -> MatchService: read token, place its map (arenaMap), wait for the party / profile / characters / ArenaCore.Bake,
     BeginRun kits
  -> RoundService: Preparing (countdown, no votes) -> Fighting (metered spawns; the boss on every 20th wave and no
     other, WayCore keeping the way there short; to wave 20 a wave's last quarter, and SKIP WAVE's vote or auto-skip, start the next
     countdown with the wave still open)
     -> each wave pays once, when it and every wave before it are cleared
  -> EnemyMovementService (10 Hz) -> enemiesUpdate (targets by NavService path cost) -> EnemyPacker -> AOI-culled stream
  -> EnemyAttacksService: telegraphs + resolution of Explode / Slam / Shockwave
  -> WeaponService (guns), DefenseService (abilities' wards), EconomyService (Gold, Gems)
  -> everybody down -> MatchEnded -> lobby (Studio: restart)
```

Who owns what, and each system's rules: `.claude/rules/run.md`; abilities, equipment and looks:
`.claude/rules/abilities.md`. **Services decide, Controllers show.** One thing at a time: an event never runs with a
boss nor with the upgrade pod. The ground warning is the hitbox.

### Enemies and navigation

This is the part that makes the game: `.claude/rules/enemies.md` before any change. The cap is 600 alive and the engine
draws at most 255 Highlights, so **nothing but the enemies' hit flash may use a Highlight**; never write an enemy mesh's
`Transparency`, `Size` or emissive; nothing may raycast or overlap-query an enemy (`EnemiesCore.EnemiesSpatialHash`).

### What a client draws (graphics quality)

`.claude/rules/drawing.md`. New distances and counts read `GraphicsQualityController`'s `Scale()`, never a settings row;
every particle burst goes through `fxBudget.Emit`; a glow that moves never lives inside a Humanoid's model or on a
skinned mesh; a drawn thing is written only when it changes; every per-frame hook carries a `frameLabel`; a cue is
reached only through `SoundsCore`.

### The lobby

`.claude/rules/lobby.md`. The lobby has no `Workspace.Arena`; after any change to its world run the audit on the Lobby
and the AFK place.

### The AFK world (AFK place)

The lobby's code in a place of its own; `.claude/rules/lobby.md`.

### UI and the top bar

`.claude/rules/ui.md`. UI is `vide`, every screen built from the shared parts (`Components`, `ScreenMotion`, `TabBar`,
`Heading`, `DetailParts`, `StatParts`, `Timer`), never a copy of its own; gestures are timed on `UiClock`; nothing that
grows sits on the default top-left anchor; the look is baked, so a change to it is baked again; every change is also
rendered at the phone's shape.

## Code: performance, syntax, layout, systems, names

`.claude/rules/luau.md`, before writing or moving any Luau. The ones broken most easily: `if then else` expressions,
never `condition and a or b`; guard clauses first, one line each; never Instance attributes; a main chunk holds at most
200 locals; no allocation, closure or cross-module helper inside a hot loop; requires at the top, one a line, never in a
cycle; a new feature joins the system that owns its data before it gets a Service or Controller of its own; comments say
why, not what.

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
